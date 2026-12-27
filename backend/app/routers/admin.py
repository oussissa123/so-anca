"""Back-office (§ 3.9) : utilisateurs, phrases sources, contrôles, glossaire, audit, imports, campagnes,
exports, tableaux de bord, paramètres, journal d'audit. RBAC vérifié côté serveur (SEC-04)."""

import secrets
import uuid

import pyotp
from fastapi import APIRouter, Depends, File, Form, Query, UploadFile
from fastapi.responses import Response
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..constants import DOMAINS, ST_IN_REVIEW, VALIDATED_STATES
from ..db import get_db
from ..deps import backoffice
from ..errors import ApiError
from ..ids import iso, utcnow
from ..models import (
    AuditItem,
    AuditLog,
    Campaign,
    ControlItem,
    ControlResult,
    Export,
    GlossaryEntry,
    ImportBatch,
    LegalDocument,
    ModerationFlag,
    Pair,
    Report,
    Review,
    Sentence,
    SourceSentence,
    User,
)
from ..schemas import (
    AuditDecisionIn,
    CampaignIn,
    ControlIn,
    ControlPatch,
    ExportIn,
    FlagResolveIn,
    GlossaryIn,
    LegalIn,
    MarkTestIn,
    ReportResolveIn,
    SettingsIn,
    SourceBulk,
    SourceIn,
    SourcePatch,
    StaffIn,
    UserAdminIn,
)
from ..security import decrypt_phone, hash_password, mask_phone, new_totp_secret, normalize_email
from ..services import (
    audit,
    dashboard,
    exporter,
    gamification,
    importer,
    reliability,
    settings_store,
    storage,
    workflow,
)
from ..services.text import normalize
from ..worker import dispatch, run_export, run_import
from .me import anonymize, contribution_view
from .public import campaign_view

router = APIRouter(prefix="/admin", tags=["admin"])

ANY = backoffice()
MOD = backoffice("moderator")
LING = backoffice("linguist")
LING_MOD = backoffice("linguist", "moderator")
ADMIN = backoffice("admin")


def paginate(db: Session, q, model, cursor: str | None, limit: int):
    if cursor:
        q = q.where(model.id < uuid.UUID(cursor))
    rows = list(db.scalars(q.order_by(model.id.desc()).limit(limit + 1)))
    nxt = str(rows[limit - 1].id) if len(rows) > limit else None
    return rows[:limit], nxt


# --- Tableau de bord ----------------------------------------------------------------------


@router.get("/dashboard")
def get_dashboard(
    days: int = Query(30, ge=7, le=180), fresh: bool = False, _: User = Depends(ANY), db: Session = Depends(get_db)
):
    if fresh:
        dashboard.clear_cache()
    return dashboard.overview(db, days)


@router.get("/me")
def admin_me(user: User = Depends(ANY)):
    return {"id": str(user.id), "pseudonym": user.pseudonym, "roles": user.roles, "email": user.email}


# --- Utilisateurs (F-BO-01) ---------------------------------------------------------------


def admin_user_view(db: Session, u: User, detail: bool = False) -> dict:
    out = {
        "id": str(u.id),
        "pseudonym": u.pseudonym,
        "roles": u.roles,
        "status": u.status,
        "suspended_reason": u.suspended_reason,
        "reliability": round(u.reliability, 3),
        "variety": u.variety,
        "region": u.region,
        "country": u.country,
        "native_lang": u.native_lang,
        "created_at": iso(u.created_at),
        "last_active_at": iso(u.last_active_at),
        "has_password": bool(u.password_hash),
    }
    if detail:
        out["phone_masked"] = mask_phone(decrypt_phone(u.phone_enc)) if u.phone_enc else None
        out["phone_country"] = u.phone_country
        out["email"] = u.email
        out["origin"] = u.origin or {}
        out["lang_levels"] = u.lang_levels
        out["age_range"] = u.age_range
        out["credit_opt_in"] = u.credit_opt_in
        out["stats"] = gamification.user_stats(db, u)
        items = []
        for model, kind in ((Pair, "pair"), (Sentence, "mono")):
            q = select(model).where(model.created_by == u.id)
            if model is Sentence:
                q = q.where(Sentence.in_pair.is_(False))
            items += [contribution_view(i, kind) for i in db.scalars(q.order_by(model.created_at.desc()).limit(30))]
        out["contributions"] = sorted(items, key=lambda i: i["created_at"], reverse=True)[:30]
        out["reviews"] = [
            {
                "id": str(r.id),
                "target_type": r.target_type,
                "target_id": str(r.target_id),
                "decision": r.decision,
                "effective": r.effective,
                "reason": r.reason,
                "canceled": r.canceled,
                "created_at": iso(r.created_at),
            }
            for r in db.scalars(
                select(Review).where(Review.reviewer_id == u.id).order_by(Review.created_at.desc()).limit(30)
            )
        ]
        out["controls"] = [
            {"score": c.score, "passed": c.passed, "context": c.context, "created_at": iso(c.created_at)}
            for c in db.scalars(
                select(ControlResult)
                .where(ControlResult.user_id == u.id)
                .order_by(ControlResult.created_at.desc())
                .limit(30)
            )
        ]
        out["flags"] = [
            {"id": str(f.id), "kind": f.kind, "detail": f.detail, "status": f.status, "created_at": iso(f.created_at)}
            for f in db.scalars(
                select(ModerationFlag)
                .where(ModerationFlag.user_id == u.id)
                .order_by(ModerationFlag.created_at.desc())
                .limit(20)
            )
        ]
        out["history"] = [
            {"action": a.action, "payload": a.payload, "created_at": iso(a.created_at)}
            for a in db.scalars(
                select(AuditLog).where(AuditLog.target == f"user:{u.id}").order_by(AuditLog.created_at.desc()).limit(30)
            )
        ]
    return out


@router.get("/users")
def list_users(
    q: str = "",
    role: str | None = None,
    status: str | None = None,
    cursor: str | None = None,
    limit: int = Query(50, le=200),
    _: User = Depends(LING_MOD),
    db: Session = Depends(get_db),
):
    query = select(User).where(~User.pseudonym.like("tmp-%"), User.status != "system")
    if q:
        query = query.where(func.lower(User.pseudonym).like(f"%{q.lower()}%"))
    if status:
        query = query.where(User.status == status)
    rows, nxt = paginate(db, query, User, cursor, limit if not role else 1000)
    if role:
        rows = [u for u in rows if role in (u.roles or [])][:limit]
    total = (
        db.scalar(select(func.count()).select_from(User).where(~User.pseudonym.like("tmp-%"), User.status != "system"))
        or 0
    )
    return {"items": [admin_user_view(db, u) for u in rows], "next_cursor": nxt, "total": total}


@router.get("/users/{user_id}")
def get_user(user_id: uuid.UUID, _: User = Depends(LING_MOD), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None:
        raise ApiError(404, "not_found")
    return admin_user_view(db, u, detail=True)


@router.patch("/users/{user_id}")
def patch_user(user_id: uuid.UUID, body: UserAdminIn, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None:
        raise ApiError(404, "not_found")
    if body.roles is not None:
        if not actor.has_role("admin"):
            raise ApiError(403, "forbidden", "Seul un administrateur gère les rôles.")
        roles = sorted(set(body.roles) | {"contributor"})
        audit.log(db, actor.id, "user.roles", f"user:{u.id}", before=u.roles, after=roles)
        u.roles = roles
    if body.status is not None and body.status != u.status:
        if u.status == "deleted":
            raise ApiError(409, "deleted")
        audit.log(db, actor.id, "user.status", f"user:{u.id}", before=u.status, after=body.status, reason=body.reason)
        u.status = body.status
        u.suspended_reason = body.reason if body.status == "suspended" else None
        if body.status == "suspended":
            workflow.cancel_reviews_of(db, u.id)  # RG-13
    db.commit()
    return admin_user_view(db, u, detail=True)


@router.post("/users/{user_id}/recompute")
def recompute_user(user_id: uuid.UUID, _: User = Depends(LING_MOD), db: Session = Depends(get_db)):
    score = reliability.recompute(db, user_id)
    gamification.check_badges(db, user_id)
    db.commit()
    return {"reliability": score}


@router.delete("/users/{user_id}")
def delete_user(user_id: uuid.UUID, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None:
        raise ApiError(404, "not_found")
    anonymize(db, u, actor.id, reason="admin")
    db.commit()
    return {"ok": True}


@router.post("/staff")
def create_staff(body: StaffIn, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    if db.scalar(select(User.id).where(func.lower(User.pseudonym) == body.pseudonym.lower())):
        raise ApiError(409, "pseudonym_taken")
    email = None
    if body.email and body.email.strip():
        try:
            email = normalize_email(body.email)  # la connexion par code compare l'adresse en minuscules
        except ValueError:
            raise ApiError(422, "invalid_email", "Adresse e-mail invalide.") from None
        if db.scalar(select(User.id).where(User.email == email)):
            raise ApiError(409, "email_taken", "Adresse e-mail déjà utilisée.")
    secret = new_totp_secret()
    u = User(
        pseudonym=body.pseudonym,
        email=email,
        roles=sorted(set(body.roles) | {"contributor"}),
        password_hash=hash_password(body.password),
        totp_secret=secret,
        profile_done=True,
        entry_test_done=True,
        reliability=1.0,
    )
    db.add(u)
    db.flush()
    audit.log(db, actor.id, "staff.create", f"user:{u.id}", roles=u.roles)
    db.commit()
    return {
        "id": str(u.id),
        "totp_secret": secret,
        "totp_uri": pyotp.TOTP(secret).provisioning_uri(name=u.pseudonym, issuer_name="Gao senni firiji"),
    }


@router.post("/users/{user_id}/reset-totp")
def reset_totp(user_id: uuid.UUID, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None or not u.password_hash:
        raise ApiError(404, "not_found")
    u.totp_secret = new_totp_secret()
    audit.log(db, actor.id, "staff.reset_totp", f"user:{u.id}")
    db.commit()
    return {
        "totp_secret": u.totp_secret,
        "totp_uri": pyotp.TOTP(u.totp_secret).provisioning_uri(name=u.pseudonym, issuer_name="Gao senni firiji"),
    }


# --- Phrases sources (F-BO-02) ------------------------------------------------------------


def source_view(s: SourceSentence) -> dict:
    return {
        "id": str(s.id),
        "lang": s.lang,
        "text": s.text,
        "domain": s.domain,
        "origin": s.origin,
        "license": s.license,
        "campaign_id": str(s.campaign_id) if s.campaign_id else None,
        "priority": s.priority,
        "target_count": s.target_count,
        "completed_count": s.completed_count,
        "active": s.active,
        "report_count": s.report_count,
        "mt_output": s.mt_output,
        "created_at": iso(s.created_at),
    }


@router.get("/sources")
def list_sources(
    q: str = "",
    lang: str | None = None,
    domain: str | None = None,
    campaign_id: uuid.UUID | None = None,
    active: bool | None = None,
    reported: bool = False,
    cursor: str | None = None,
    limit: int = Query(50, le=200),
    _: User = Depends(LING_MOD),
    db: Session = Depends(get_db),
):
    query = select(SourceSentence).where(SourceSentence.is_control.is_(False))
    if q:
        query = query.where(func.lower(SourceSentence.text).like(f"%{q.lower()}%"))
    if lang:
        query = query.where(SourceSentence.lang == lang)
    if domain:
        query = query.where(SourceSentence.domain == domain)
    if campaign_id:
        query = query.where(SourceSentence.campaign_id == campaign_id)
    if active is not None:
        query = query.where(SourceSentence.active.is_(active))
    if reported:
        query = query.where(SourceSentence.report_count > 0)
    rows, nxt = paginate(db, query, SourceSentence, cursor, limit)
    total = db.scalar(select(func.count()).select_from(SourceSentence).where(SourceSentence.is_control.is_(False))) or 0
    open_ = (
        db.scalar(
            select(func.count())
            .select_from(SourceSentence)
            .where(
                SourceSentence.is_control.is_(False),
                SourceSentence.active.is_(True),
                SourceSentence.completed_count < SourceSentence.target_count,
            )
        )
        or 0
    )
    return {"items": [source_view(s) for s in rows], "next_cursor": nxt, "total": total, "open": open_}


@router.post("/sources")
def create_source(body: SourceIn, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    text = normalize(body.text, body.lang)
    s = SourceSentence(
        lang=body.lang,
        text=text,
        text_normalized=text,
        domain=body.domain,
        origin="manual",
        license=body.license,
        campaign_id=body.campaign_id,
        priority=body.priority,
        target_count=body.target_count,
        mt_output=body.mt_output,
    )
    db.add(s)
    db.commit()
    return source_view(s)


@router.patch("/sources/{source_id}")
def patch_source(source_id: uuid.UUID, body: SourcePatch, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    s = db.get(SourceSentence, source_id)
    if s is None:
        raise ApiError(404, "not_found")
    data = body.model_dump(exclude_unset=True)
    if "domain" in data and data["domain"] and data["domain"] not in DOMAINS:
        raise ApiError(422, "invalid_domain")
    for k, v in data.items():
        if k == "reserved":
            continue
        if k == "text" and v:
            v = normalize(v, s.lang)
            s.text_normalized = v
        setattr(s, k, v)
    db.commit()
    return source_view(s)


@router.post("/sources/bulk")
def bulk_sources(body: SourceBulk, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    n = 0
    for s in db.scalars(select(SourceSentence).where(SourceSentence.id.in_(body.ids))):
        for k in ("active", "priority", "domain", "campaign_id"):
            v = getattr(body, k)
            if v is not None:
                setattr(s, k, v)
        n += 1
    audit.log(
        db,
        actor.id,
        "sources.bulk",
        None,
        count=n,
        changes=body.model_dump(exclude={"ids"}, exclude_none=True, mode="json"),
    )
    db.commit()
    return {"updated": n}


# --- Phrases de contrôle (F-BO-03) --------------------------------------------------------


def control_view(c: ControlItem) -> dict:
    return {
        "id": str(c.id),
        "kind": c.kind,
        "source_lang": c.source.lang,
        "source_text": c.source.text,
        "domain": c.source.domain,
        "expected_answers": c.expected_answers,
        "tolerance": c.tolerance,
        "shown_translation": c.shown_translation,
        "expected_decision": c.expected_decision,
        "entry_test": c.entry_test,
        "active": c.active,
        "created_at": iso(c.created_at),
    }


@router.get("/controls")
def list_controls(kind: str | None = None, _: User = Depends(LING), db: Session = Depends(get_db)):
    q = select(ControlItem)
    if kind:
        q = q.where(ControlItem.kind == kind)
    rows = list(db.scalars(q.order_by(ControlItem.created_at.desc())))
    stats = {}
    for cid, cnt, avg in db.execute(
        select(ControlResult.control_item_id, func.count(), func.avg(ControlResult.score)).group_by(
            ControlResult.control_item_id
        )
    ):
        stats[cid] = {"answers": cnt, "avg_score": round(avg or 0, 3)}
    return [control_view(c) | stats.get(c.id, {"answers": 0, "avg_score": None}) for c in rows]


@router.post("/controls")
def create_control(body: ControlIn, actor: User = Depends(LING), db: Session = Depends(get_db)):
    if body.kind == "translate" and not body.expected_answers:
        raise ApiError(422, "expected_required", "Au moins une réponse attendue.")
    if body.kind == "review" and (not body.shown_translation or not body.expected_decision):
        raise ApiError(422, "review_fields_required", "Traduction présentée et décision attendue requises.")
    text = normalize(body.source_text, body.source_lang)
    src = SourceSentence(
        lang=body.source_lang,
        text=text,
        text_normalized=text,
        domain=body.domain,
        origin="control",
        is_control=True,
        active=False,
    )
    db.add(src)
    db.flush()
    c = ControlItem(
        kind=body.kind,
        source_sentence_id=src.id,
        expected_answers=body.expected_answers,
        tolerance=body.tolerance,
        shown_translation=body.shown_translation,
        expected_decision=body.expected_decision,
        entry_test=body.entry_test,
        active=body.active,
        created_by=actor.id,
    )
    db.add(c)
    db.commit()
    db.refresh(c)
    return control_view(c)


@router.patch("/controls/{control_id}")
def patch_control(control_id: uuid.UUID, body: ControlPatch, _: User = Depends(LING), db: Session = Depends(get_db)):
    c = db.get(ControlItem, control_id)
    if c is None:
        raise ApiError(404, "not_found")
    for k, v in body.model_dump(exclude_unset=True).items():
        setattr(c, k, v)
    db.commit()
    return control_view(c)


@router.delete("/controls/{control_id}")
def delete_control(control_id: uuid.UUID, _: User = Depends(LING), db: Session = Depends(get_db)):
    c = db.get(ControlItem, control_id)
    if c is None:
        raise ApiError(404, "not_found")
    c.active = False
    db.commit()
    return {"ok": True}


# --- Glossaire (F-BO-03) ------------------------------------------------------------------


def glossary_view(g: GlossaryEntry) -> dict:
    return {
        "id": str(g.id),
        "ses_term": g.ses_term,
        "fra_term": g.fra_term,
        "domain": g.domain,
        "note": g.note,
        "created_at": iso(g.created_at),
    }


@router.get("/glossary")
def admin_glossary(q: str = "", _: User = Depends(LING_MOD), db: Session = Depends(get_db)):
    query = select(GlossaryEntry)
    if q:
        like = f"%{q.lower()}%"
        query = query.where(
            or_(func.lower(GlossaryEntry.fra_term).like(like), func.lower(GlossaryEntry.ses_term).like(like))
        )
    return [glossary_view(g) for g in db.scalars(query.order_by(GlossaryEntry.fra_term))]


@router.post("/glossary")
def create_glossary(body: GlossaryIn, actor: User = Depends(LING), db: Session = Depends(get_db)):
    g = GlossaryEntry(
        ses_term=normalize(body.ses_term, "ses"),
        fra_term=body.fra_term.strip(),
        domain=body.domain,
        note=body.note,
        validated_by=actor.id,
    )
    db.add(g)
    db.commit()
    return glossary_view(g)


@router.patch("/glossary/{entry_id}")
def patch_glossary(entry_id: uuid.UUID, body: GlossaryIn, actor: User = Depends(LING), db: Session = Depends(get_db)):
    g = db.get(GlossaryEntry, entry_id)
    if g is None:
        raise ApiError(404, "not_found")
    g.ses_term, g.fra_term, g.domain, g.note, g.validated_by = (
        normalize(body.ses_term, "ses"),
        body.fra_term.strip(),
        body.domain,
        body.note,
        actor.id,
    )
    db.commit()
    return glossary_view(g)


@router.delete("/glossary/{entry_id}")
def delete_glossary(entry_id: uuid.UUID, _: User = Depends(LING), db: Session = Depends(get_db)):
    g = db.get(GlossaryEntry, entry_id)
    if g:
        db.delete(g)
        db.commit()
    return {"ok": True}


# --- Contributions et traçabilité (NF-10) -------------------------------------------------


def target_detail(db: Session, ttype: str, t) -> dict:
    """Historique complet : versions, avis (avec auteurs, visibles des linguistes), statuts."""
    sentences = workflow.target_sentences(t)
    users = {}

    def name(uid):
        if uid is None:
            return None
        if uid not in users:
            u = db.get(User, uid)
            users[uid] = u.pseudonym if u else "?"
        return users[uid]

    reviews = db.scalars(
        select(Review).where(Review.target_type == ttype, Review.target_id == t.id).order_by(Review.created_at)
    )
    base = contribution_view(t, "pair" if ttype == "pair" else "mono")
    return base | {
        "target_type": ttype,
        "author": name(t.created_by),
        "flags": t.flags or [],
        "agreement": t.agreement,
        "linguist_reviewed": t.linguist_reviewed,
        "reserved_test": t.reserved_test,
        "exported_version": t.exported_version,
        "import_batch_id": str(t.import_batch_id) if t.import_batch_id else None,
        "declared_variety": next((s.variety for s in sentences if s.lang == "ses"), None),
        "perceived_varieties": next((s.perceived_varieties for s in sentences if s.lang == "ses"), []),
        "editable": workflow.editable_sides(t),
        "versions": [
            {
                "lang": s.lang,
                "id": str(v.id),
                "text": v.text,
                "reason": v.reason,
                "author": name(v.author_id),
                "created_at": iso(v.created_at),
                "current": v.id == s.current_version_id,
            }
            for s in sentences
            for v in s.versions
        ],
        "reviews": [
            {
                "id": str(r.id),
                "reviewer": name(r.reviewer_id),
                "decision": r.decision,
                "effective": r.effective,
                "reason": r.reason,
                "comment": r.comment,
                "revision": r.target_revision,
                "edit_distance": r.edit_distance,
                "perceived_variety": r.perceived_variety,
                "counted": r.counted,
                "canceled": r.canceled,
                "duration_ms": r.duration_ms,
                "created_at": iso(r.created_at),
            }
            for r in reviews
        ],
    }


@router.get("/contributions")
def list_contributions(
    type: str = Query("pair", pattern="^(pair|mono)$"),
    status: str | None = None,
    q: str = "",
    domain: str | None = None,
    cursor: str | None = None,
    limit: int = Query(50, le=200),
    _: User = Depends(LING_MOD),
    db: Session = Depends(get_db),
):
    model = Pair if type == "pair" else Sentence
    query = select(model)
    if model is Sentence:
        query = query.where(Sentence.in_pair.is_(False))
    if status:
        query = query.where(model.status.in_(status.split(",")))
    if domain:
        query = query.where(model.domain == domain)
    if q:
        like = f"%{q.lower()}%"
        if model is Pair:
            ses_ids = select(Sentence.id).where(func.lower(Sentence.text_normalized).like(like))
            query = query.where(or_(Pair.ses_sentence_id.in_(ses_ids), Pair.fra_sentence_id.in_(ses_ids)))
        else:
            query = query.where(func.lower(Sentence.text_normalized).like(like))
    rows, nxt = paginate(db, query, model, cursor, limit)
    return {
        "items": [
            contribution_view(r, type) | {"flags": r.flags or [], "reserved_test": r.reserved_test} for r in rows
        ],
        "next_cursor": nxt,
    }


@router.get("/contributions/{ttype}/{target_id}")
def get_contribution(ttype: str, target_id: uuid.UUID, _: User = Depends(LING_MOD), db: Session = Depends(get_db)):
    if ttype not in ("pair", "sentence"):
        raise ApiError(404, "not_found")
    return target_detail(db, ttype, workflow.load_target(db, ttype, target_id))


@router.post("/contributions/mark-test")
def mark_test(body: MarkTestIn, actor: User = Depends(LING), db: Session = Depends(get_db)):
    """EX-04 : marquage des phrases réservées au jeu de test (exclues des exports d'entraînement)."""
    model = Pair if body.target_type == "pair" else Sentence
    n = 0
    for t in db.scalars(select(model).where(model.id.in_(body.ids))):
        t.reserved_test = body.reserved
        if isinstance(t, Pair):
            t.ses.reserved_test = t.fra.reserved_test = body.reserved
        n += 1
    audit.log(db, actor.id, "contributions.mark_test", None, count=n, reserved=body.reserved)
    db.commit()
    return {"updated": n}


# --- File d'audit linguiste (F-BO-04) -----------------------------------------------------


@router.get("/audit")
def audit_queue(
    kind: str | None = None,
    status: str = "open",
    limit: int = Query(30, le=100),
    _: User = Depends(LING),
    db: Session = Depends(get_db),
):
    q = select(AuditItem).where(AuditItem.status == status)
    if kind:
        q = q.where(AuditItem.kind == kind)
    items = []
    for a in db.scalars(q.order_by(AuditItem.created_at).limit(limit)):
        try:
            t = workflow.load_target(db, a.target_type, a.target_id)
        except ApiError:
            continue
        items.append(
            {
                "id": str(a.id),
                "kind": a.kind,
                "week": a.week,
                "status": a.status,
                "decision": a.decision,
                "note": a.note,
                "created_at": iso(a.created_at),
                "target": target_detail(db, a.target_type, t),
            }
        )
    counts = {
        k: c
        for k, c in db.execute(
            select(AuditItem.kind, func.count()).where(AuditItem.status == "open").group_by(AuditItem.kind)
        )
    }
    return {"items": items, "counts": counts}


@router.post("/audit/sample")
def audit_sample(actor: User = Depends(LING), db: Session = Depends(get_db)):
    n = dashboard.weekly_audit_sample(db)
    db.commit()
    return {"sampled": n}


@router.post("/audit/{item_id}/decide")
def audit_decide(item_id: uuid.UUID, body: AuditDecisionIn, actor: User = Depends(LING), db: Session = Depends(get_db)):
    a = db.get(AuditItem, item_id)
    if a is None:
        raise ApiError(404, "not_found")
    t = workflow.load_target(db, a.target_type, a.target_id)
    if body.decision == "confirm":
        for s in workflow.target_sentences(t):
            s.linguist_reviewed = True
        t.linguist_reviewed = True
        if body.edits:
            workflow.linguist_decide(db, actor, t, "validate", edits=body.edits)
    else:
        if body.decision == "reject" and not body.reason:
            raise ApiError(422, "reason_required")
        workflow.linguist_decide(db, actor, t, body.decision, reason=body.reason, edits=body.edits)
    if body.reserved_test is not None:
        t.reserved_test = body.reserved_test
    a.status = "done"
    a.decision = body.decision
    a.note = body.note
    a.decided_by = actor.id
    a.decided_at = utcnow()
    audit.log(
        db,
        actor.id,
        "audit.decide",
        f"{a.target_type}:{a.target_id}",
        decision=body.decision,
        kind=a.kind,
        reason=body.reason,
    )
    db.commit()
    return {"ok": True, "target_status": t.status}


# --- Signalements et alertes de modération ------------------------------------------------


@router.get("/reports")
def list_reports(status: str = "open", _: User = Depends(LING_MOD), db: Session = Depends(get_db)):
    out = []
    for r in db.scalars(select(Report).where(Report.status == status).order_by(Report.created_at.desc()).limit(200)):
        text = None
        if r.target_type == "source":
            s = db.get(SourceSentence, r.target_id)
            text = s.text if s else None
        elif r.target_type in ("pair", "sentence"):
            t = db.get(Pair if r.target_type == "pair" else Sentence, r.target_id)
            if t is not None:
                text = (t.ses.current_text + " — " + t.fra.current_text) if isinstance(t, Pair) else t.current_text
        reporter = db.get(User, r.user_id) if r.user_id else None
        out.append(
            {
                "id": str(r.id),
                "target_type": r.target_type,
                "target_id": str(r.target_id),
                "text": text,
                "reason": r.reason,
                "comment": r.comment,
                "status": r.status,
                "resolution": r.resolution,
                "reporter": reporter.pseudonym if reporter else None,
                "created_at": iso(r.created_at),
            }
        )
    return out


@router.post("/reports/{report_id}/resolve")
def resolve_report(
    report_id: uuid.UUID, body: ReportResolveIn, actor: User = Depends(LING_MOD), db: Session = Depends(get_db)
):
    r = db.get(Report, report_id)
    if r is None:
        raise ApiError(404, "not_found")
    r.status, r.resolution, r.resolved_by = body.status, body.resolution, actor.id
    if r.target_type == "source":
        s = db.get(SourceSentence, r.target_id)
        if s:
            if body.deactivate_source:
                s.active = False
            elif body.status == "dismissed" and not s.is_control:
                s.active = True
                s.report_count = 0
    elif r.target_type in ("pair", "sentence") and body.deactivate_source:
        exists = db.scalar(select(AuditItem.id).where(AuditItem.target_id == r.target_id, AuditItem.status == "open"))
        if not exists:
            db.add(AuditItem(kind="report", target_type=r.target_type, target_id=r.target_id))
    audit.log(db, actor.id, "report.resolve", f"report:{r.id}", status=body.status)
    db.commit()
    return {"ok": True}


@router.get("/flags")
def list_flags(status: str = "open", _: User = Depends(MOD), db: Session = Depends(get_db)):
    out = []
    for f in db.scalars(
        select(ModerationFlag)
        .where(ModerationFlag.status == status)
        .order_by(ModerationFlag.created_at.desc())
        .limit(300)
    ):
        u = db.get(User, f.user_id) if f.user_id else None
        out.append(
            {
                "id": str(f.id),
                "kind": f.kind,
                "detail": f.detail,
                "status": f.status,
                "user_id": str(f.user_id) if f.user_id else None,
                "pseudonym": u.pseudonym if u else None,
                "reliability": round(u.reliability, 3) if u else None,
                "created_at": iso(f.created_at),
            }
        )
    return out


@router.post("/flags/{flag_id}/resolve")
def resolve_flag(flag_id: uuid.UUID, body: FlagResolveIn, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    f = db.get(ModerationFlag, flag_id)
    if f is None:
        raise ApiError(404, "not_found")
    f.status = body.status
    if body.suspend_user and f.user_id:
        u = db.get(User, f.user_id)
        if u and u.status == "active":
            u.status = "suspended"
            u.suspended_reason = f"moderation:{f.kind}"
            workflow.cancel_reviews_of(db, u.id)
            audit.log(db, actor.id, "user.status", f"user:{u.id}", before="active", after="suspended", reason=f.kind)
    db.commit()
    return {"ok": True}


# --- Imports (F-IMP-01 à F-IMP-05) --------------------------------------------------------


def import_view(b: ImportBatch) -> dict:
    return {
        "id": str(b.id),
        "kind": b.kind,
        "filename": b.filename,
        "source": b.source,
        "rights_holder": b.rights_holder,
        "agreement_ref": b.agreement_ref,
        "license": b.license,
        "circuit": b.circuit,
        "domain": b.domain,
        "status": b.status,
        "row_count": b.row_count,
        "imported_count": b.imported_count,
        "error_count": b.error_count,
        "errors": b.errors[:200],
        "created_at": iso(b.created_at),
        "finished_at": iso(b.finished_at),
        "campaign_id": str(b.campaign_id) if b.campaign_id else None,
    }


@router.post("/imports/preview")
async def import_preview(
    kind: str = Form(...), file: UploadFile = File(...), _: User = Depends(ADMIN), db: Session = Depends(get_db)
):
    data = await file.read()
    return importer.preview(db, data, file.filename or "upload.txt", kind)


@router.post("/imports")
async def create_import(
    kind: str = Form(...),
    source: str = Form(...),
    rights_holder: str = Form(...),
    agreement_ref: str = Form(...),
    license: str = Form(...),
    circuit: str = Form("review"),
    domain: str | None = Form(None),
    campaign_id: str | None = Form(None),
    file: UploadFile = File(...),
    agreement_file: UploadFile = File(...),
    actor: User = Depends(ADMIN),
    db: Session = Depends(get_db),
):
    """F-IMP-02 : pas d'import sans provenance complète ni accord écrit joint."""
    if kind not in importer.KINDS:
        raise ApiError(422, "invalid_kind")
    if circuit not in ("validated", "review"):
        raise ApiError(422, "invalid_circuit")
    for label, value in (
        ("source", source),
        ("rights_holder", rights_holder),
        ("agreement_ref", agreement_ref),
        ("license", license),
    ):
        if not value or not value.strip():
            raise ApiError(422, "provenance_required", f"Champ obligatoire : {label}")
    agreement = await agreement_file.read()
    if not agreement:
        raise ApiError(422, "agreement_required", "Le document d'accord écrit est obligatoire.")
    data = await file.read()
    importer.read_rows(data, file.filename or "")  # valide le format
    batch = ImportBatch(
        kind=kind,
        filename=file.filename or "upload",
        file_uri="",
        source=source.strip(),
        rights_holder=rights_holder.strip(),
        agreement_ref=agreement_ref.strip(),
        agreement_file="",
        license=license.strip(),
        circuit=circuit,
        domain=domain or None,
        campaign_id=uuid.UUID(campaign_id) if campaign_id else None,
        created_by=actor.id,
    )
    db.add(batch)
    db.flush()
    batch.file_uri = storage.put(f"imports/{batch.id}/{file.filename}", data)
    batch.agreement_file = storage.put(f"imports/{batch.id}/accord-{agreement_file.filename}", agreement)
    audit.log(
        db, actor.id, "import.create", f"import:{batch.id}", kind=kind, source=source, circuit=circuit, license=license
    )
    db.commit()
    dispatch(run_import, str(batch.id))
    db.refresh(batch)
    return import_view(batch)


@router.get("/imports")
def list_imports(_: User = Depends(ADMIN), db: Session = Depends(get_db)):
    return [import_view(b) for b in db.scalars(select(ImportBatch).order_by(ImportBatch.created_at.desc()).limit(200))]


@router.get("/imports/{batch_id}")
def get_import(batch_id: uuid.UUID, _: User = Depends(ADMIN), db: Session = Depends(get_db)):
    b = db.get(ImportBatch, batch_id)
    if b is None:
        raise ApiError(404, "not_found")
    return import_view(b) | {"errors": b.errors}


@router.post("/imports/{batch_id}/cancel")
def cancel_import(batch_id: uuid.UUID, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    b = db.get(ImportBatch, batch_id)
    if b is None:
        raise ApiError(404, "not_found")
    importer.cancel(db, b, actor.id)
    db.commit()
    return import_view(b)


# --- Campagnes et partenaires (F-BO-06) ---------------------------------------------------


@router.get("/campaigns")
def admin_campaigns(_: User = Depends(ANY), db: Session = Depends(get_db)):
    out = []
    for c in db.scalars(select(Campaign).order_by(Campaign.created_at.desc())):
        v = campaign_view(db, c, full=True)
        v["referral_code"] = c.referral_code
        v["params"] = c.params
        v["sources"] = (
            db.scalar(select(func.count()).select_from(SourceSentence).where(SourceSentence.campaign_id == c.id)) or 0
        )
        out.append(v)
    return out


@router.post("/campaigns")
def create_campaign(body: CampaignIn, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    code = (body.referral_code or secrets.token_hex(3)).upper()
    if db.scalar(select(Campaign.id).where(func.upper(Campaign.referral_code) == code)):
        raise ApiError(409, "code_taken", "Code de parrainage déjà utilisé.")
    c = Campaign(
        name=body.name,
        description=body.description,
        partner=body.partner,
        partner_kind=body.partner_kind,
        domain=body.domain,
        referral_code=code,
        goal_count=body.goal_count,
        starts_at=(body.starts_at or utcnow()).replace(tzinfo=None),
        ends_at=body.ends_at.replace(tzinfo=None) if body.ends_at else None,
        params=body.params,
        active=body.active,
    )
    db.add(c)
    db.flush()
    audit.log(db, actor.id, "campaign.create", f"campaign:{c.id}", name=c.name)
    db.commit()
    from ..services import notifications

    if c.active:
        for (uid,) in db.execute(select(User.id).where(User.status == "active", ~User.pseudonym.like("tmp-%"))):
            notifications.notify(
                db,
                uid,
                "campaign",
                "Nouvelle campagne",
                f"« {c.name} » est ouverte. Rejoignez-la avec le code {c.referral_code} !",
                campaign_id=c.id,
            )
        db.commit()
    return campaign_view(db, c, full=True) | {"referral_code": c.referral_code}


@router.patch("/campaigns/{campaign_id}")
def patch_campaign(campaign_id: uuid.UUID, body: CampaignIn, actor: User = Depends(MOD), db: Session = Depends(get_db)):
    c = db.get(Campaign, campaign_id)
    if c is None:
        raise ApiError(404, "not_found")
    for k in ("name", "description", "partner", "partner_kind", "domain", "goal_count", "params", "active"):
        setattr(c, k, getattr(body, k))
    if body.referral_code:
        c.referral_code = body.referral_code.upper()
    if body.starts_at:
        c.starts_at = body.starts_at.replace(tzinfo=None)
    c.ends_at = body.ends_at.replace(tzinfo=None) if body.ends_at else None
    audit.log(db, actor.id, "campaign.update", f"campaign:{c.id}")
    db.commit()
    return campaign_view(db, c, full=True) | {"referral_code": c.referral_code}


# --- Exports (F-BO-07, § 8) ---------------------------------------------------------------


def export_view(e: Export) -> dict:
    return {
        "id": str(e.id),
        "version": e.version,
        "filters": e.filters,
        "counts": e.counts,
        "checksum": e.checksum,
        "schema_version": e.schema_version,
        "status": e.status,
        "notes": e.notes,
        "created_at": iso(e.created_at),
    }


@router.get("/exports")
def list_exports(_: User = Depends(ADMIN), db: Session = Depends(get_db)):
    return [export_view(e) for e in db.scalars(select(Export).order_by(Export.created_at.desc()))]


@router.post("/exports")
def create_export(body: ExportIn, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    filters = body.model_dump(exclude={"notes"}, exclude_none=True, mode="json")
    e = Export(version=exporter.next_version(db), filters=filters, created_by=actor.id, notes=body.notes)
    db.add(e)
    db.flush()
    audit.log(db, actor.id, "export.create", f"export:{e.id}", version=e.version, filters=filters)
    db.commit()
    dispatch(run_export, str(e.id))
    db.refresh(e)
    return export_view(e)


@router.get("/exports/{export_id}/download")
def download_export(export_id: uuid.UUID, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    e = db.get(Export, export_id)
    if e is None or not e.file_uri:
        raise ApiError(404, "not_found")
    audit.log(db, actor.id, "export.download", f"export:{e.id}")
    db.commit()
    return Response(
        storage.get(e.file_uri),
        media_type="application/zip",
        headers={"Content-Disposition": f'attachment; filename="{e.version}.zip"'},
    )


# --- Paramètres et textes légaux (F-BO-08) ------------------------------------------------


@router.get("/settings")
def get_settings_(_: User = Depends(ANY), db: Session = Depends(get_db)):
    return {"values": settings_store.get_all(db), "defaults": settings_store.DEFAULTS}


@router.put("/settings")
def put_settings(body: SettingsIn, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    unknown = [k for k in body.values if k not in settings_store.DEFAULTS]
    if unknown:
        raise ApiError(422, "unknown_settings", ", ".join(unknown))
    before = settings_store.get_all(db)
    merged = {**before, **body.values}
    for k in ("duplicate_warn_threshold", "duplicate_block_threshold"):
        v = merged[k]
        if isinstance(v, bool) or not isinstance(v, int | float) or not 0 <= v <= 1:
            raise ApiError(422, "invalid_setting", f"{k} : nombre entre 0 et 1 attendu.")
    if merged["duplicate_warn_threshold"] > merged["duplicate_block_threshold"]:
        raise ApiError(422, "invalid_setting", "Le seuil d'alerte doit être inférieur ou égal au seuil de doublon.")
    values = settings_store.set_many(db, body.values)
    audit.log(
        db,
        actor.id,
        "settings.update",
        None,
        changes={k: {"before": before.get(k), "after": v} for k, v in body.values.items() if before.get(k) != v},
    )
    db.commit()
    return {"values": values, "defaults": settings_store.DEFAULTS}


@router.get("/legal")
def list_legal(_: User = Depends(ANY), db: Session = Depends(get_db)):
    return [
        {
            "id": str(d.id),
            "doc_type": d.doc_type,
            "version": d.version,
            "lang": d.lang,
            "title": d.title,
            "body": d.body,
            "current": d.current,
            "created_at": iso(d.created_at),
        }
        for d in db.scalars(select(LegalDocument).order_by(LegalDocument.doc_type, LegalDocument.created_at.desc()))
    ]


@router.post("/legal")
def publish_legal(body: LegalIn, actor: User = Depends(ADMIN), db: Session = Depends(get_db)):
    """Publier une nouvelle version : les utilisateurs devront ré-accepter les documents obligatoires."""
    existing = db.scalar(
        select(LegalDocument).where(
            LegalDocument.doc_type == body.doc_type,
            LegalDocument.version == body.version,
            LegalDocument.lang == body.lang,
        )
    )
    if existing:
        existing.title, existing.body = body.title, body.body
    else:
        for d in db.scalars(
            select(LegalDocument).where(LegalDocument.doc_type == body.doc_type, LegalDocument.lang == body.lang)
        ):
            d.current = False
        db.add(
            LegalDocument(
                doc_type=body.doc_type,
                version=body.version,
                lang=body.lang,
                title=body.title,
                body=body.body,
                current=True,
            )
        )
    if body.doc_type in ("terms", "license", "privacy"):
        versions = dict(settings_store.get(db, "legal_versions"))
        versions[body.doc_type] = body.version
        settings_store.set_many(db, {"legal_versions": versions})
    audit.log(db, actor.id, "legal.publish", f"legal:{body.doc_type}", version=body.version, lang=body.lang)
    db.commit()
    return {"ok": True}


# --- Journal d'audit (F-BO-09) ------------------------------------------------------------


@router.get("/audit-log")
def audit_log(
    action: str | None = None,
    cursor: str | None = None,
    limit: int = Query(100, le=500),
    _: User = Depends(ADMIN),
    db: Session = Depends(get_db),
):
    q = select(AuditLog)
    if action:
        q = q.where(AuditLog.action.like(f"{action}%"))
    rows, nxt = paginate(db, q, AuditLog, cursor, limit)
    names = {}
    out = []
    for a in rows:
        if a.actor_id and a.actor_id not in names:
            u = db.get(User, a.actor_id)
            names[a.actor_id] = u.pseudonym if u else "?"
        out.append(
            {
                "id": str(a.id),
                "actor": names.get(a.actor_id, "système"),
                "action": a.action,
                "target": a.target,
                "payload": a.payload,
                "created_at": iso(a.created_at),
            }
        )
    return {"items": out, "next_cursor": nxt}


@router.get("/stats/queue")
def queue_stats(_: User = Depends(ANY), db: Session = Depends(get_db)):
    return {
        "in_review_pairs": db.scalar(select(func.count()).select_from(Pair).where(Pair.status == ST_IN_REVIEW)) or 0,
        "validated_pairs": db.scalar(select(func.count()).select_from(Pair).where(Pair.status.in_(VALIDATED_STATES)))
        or 0,
    }
