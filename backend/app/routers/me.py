"""Profil, consentement, droits des personnes, tableau de bord personnel (§ 3.1, § 3.8, SEC-08)."""

import uuid

from fastapi import APIRouter, Depends, Query
from fastapi.responses import Response
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..constants import OPEN_STATES
from ..db import get_db
from ..deps import active_user, current_user
from ..errors import ApiError
from ..ids import iso, utcnow
from ..models import (
    Assignment,
    CampaignMember,
    Consent,
    ControlItem,
    Device,
    ModerationFlag,
    Notification,
    Pair,
    Review,
    Sentence,
    User,
)
from ..schemas import ConsentsIn, ContributionEditIn, DeviceIn, EntryTestIn, ProfileIn
from ..security import decrypt_phone, encrypt_phone, mask_phone, normalize_phone, phone_hash
from ..services import (
    accounts,
    attestation,
    contributions,
    distribution,
    gamification,
    reliability,
    settings_store,
)

router = APIRouter(tags=["me"])


def user_view(db: Session, u: User) -> dict:
    versions = settings_store.get(db, "legal_versions")
    consents = {
        c.doc_type: c for c in db.scalars(select(Consent).where(Consent.user_id == u.id, Consent.revoked_at.is_(None)))
    }
    consent_ok = all(t in consents and consents[t].doc_version == v for t, v in versions.items())
    phone = None
    if u.phone_enc:
        try:
            phone = mask_phone(decrypt_phone(u.phone_enc))
        except Exception:
            phone = None
    return {
        "id": str(u.id),
        "pseudonym": None if u.pseudonym.startswith("tmp-") else u.pseudonym,
        "phone_masked": phone,
        "phone_country": u.phone_country,
        "email": u.email,
        "roles": u.roles,
        "variety": u.variety,
        "region": u.region,
        "country": u.country,
        "native_lang": u.native_lang,
        "origin": u.origin or {},
        "level_fra": (u.lang_levels or {}).get("fra"),
        "level_ses": (u.lang_levels or {}).get("ses"),
        "age_range": u.age_range,
        "credit_opt_in": u.credit_opt_in,
        "ui_lang": u.ui_lang,
        "reliability": round(u.reliability, 3),
        "status": u.status,
        "profile_done": u.profile_done,
        "consent_ok": consent_ok,
        "entry_test_done": u.entry_test_done,
        "notify_prefs": u.notify_prefs or {},
        "created_at": iso(u.created_at),
        "is_validator": u.has_role("validator", "linguist"),
    }


@router.get("/me")
def get_me(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return user_view(db, user)


@router.get("/pseudonyms/check")
def check_pseudonym(pseudonym: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    from ..schemas import PSEUDO_RE

    if not PSEUDO_RE.match(pseudonym) or pseudonym.lower().startswith(("tmp-", "anonyme-", "admin", "systeme")):
        return {"available": False, "reason": "invalid"}
    taken = db.scalar(select(User.id).where(func.lower(User.pseudonym) == pseudonym.lower(), User.id != user.id))
    return {"available": taken is None, "reason": "taken" if taken else None}


@router.patch("/me")
def patch_me(body: ProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    data = body.model_dump(exclude_unset=True)
    if data.get("pseudonym"):
        p = data["pseudonym"]
        if p.lower().startswith(("tmp-", "anonyme-", "admin", "systeme")):
            raise ApiError(422, "pseudonym_invalid", "Ce pseudonyme n'est pas autorisé.")
        if db.scalar(select(User.id).where(func.lower(User.pseudonym) == p.lower(), User.id != user.id)):
            raise ApiError(409, "pseudonym_taken", "Ce pseudonyme est déjà pris.")
        user.pseudonym = p
    if "phone" in data or "phone_country" in data:
        country = data.get("phone_country") or user.phone_country
        raw = data.get("phone")
        if raw is None and user.phone_enc:
            raw = decrypt_phone(user.phone_enc)
        if not raw or not country:
            raise ApiError(422, "invalid_phone", "Choisissez le pays puis saisissez le numéro de téléphone.")
        try:
            phone = normalize_phone(raw, country)
        except ValueError:
            raise ApiError(422, "invalid_phone", "Numéro de téléphone invalide pour le pays choisi.") from None
        ph = phone_hash(phone)
        if ph != user.phone_hash:
            # SEC-11 : numéro non vérifié, donc non unique ; un numéro partagé est signalé à la modération
            shared = db.scalar(select(func.count()).select_from(User).where(User.phone_hash == ph, User.id != user.id))
            if shared:
                db.add(ModerationFlag(user_id=user.id, kind="shared_phone", detail={"other_accounts": shared}))
        user.phone_hash, user.phone_enc, user.phone_country = ph, encrypt_phone(phone), country
    if "origin" in data:
        user.origin = {k: v for k, v in (data["origin"] or {}).items() if v}
    for key in ("variety", "region", "country", "native_lang", "age_range", "credit_opt_in", "ui_lang", "notify_prefs"):
        if key in data:
            setattr(user, key, data[key])
    levels = dict(user.lang_levels or {})
    if "level_fra" in data:
        levels["fra"] = data["level_fra"]
    if "level_ses" in data:
        levels["ses"] = data["level_ses"]
    user.lang_levels = levels
    if (
        not user.pseudonym.startswith("tmp-")
        and user.variety
        and user.region
        and user.country
        and user.native_lang
        and user.phone_enc
        and levels.get("fra")
        and levels.get("ses")
    ):
        user.profile_done = True
    db.commit()
    return user_view(db, user)


@router.post("/me/consents")
def add_consents(body: ConsentsIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """F-INS-04 : version et horodatage enregistrés pour chaque document accepté."""
    versions = settings_store.get(db, "legal_versions")
    for c in body.consents:
        if versions.get(c.doc_type) != c.doc_version:
            raise ApiError(
                409, "outdated_version", f"Version obsolète de {c.doc_type}.", current=versions.get(c.doc_type)
            )
        db.add(Consent(user_id=user.id, doc_type=c.doc_type, doc_version=c.doc_version, lang=c.lang))
    db.commit()
    return user_view(db, user)


@router.get("/me/consents")
def list_consents(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [
        {
            "doc_type": c.doc_type,
            "doc_version": c.doc_version,
            "lang": c.lang,
            "accepted_at": iso(c.accepted_at),
            "revoked_at": iso(c.revoked_at),
        }
        for c in db.scalars(select(Consent).where(Consent.user_id == user.id).order_by(Consent.accepted_at.desc()))
    ]


def anonymize(db: Session, user: User, actor_id=None, reason: str = "user_request") -> None:
    """F-INS-06 : compte et données personnelles effacés ; les textes produits restent au nom du système."""
    accounts.delete_account(db, user, actor_id, reason=reason)


@router.delete("/me")
def delete_me(user: User = Depends(current_user), db: Session = Depends(get_db)):
    anonymize(db, user)
    db.commit()
    return {"ok": True}


@router.post("/me/consents/revoke")
def revoke_consent(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """Le retrait du consentement entraîne la suppression du compte (F-INS-06)."""
    anonymize(db, user, reason="consent_revoked")
    db.commit()
    return {"ok": True}


@router.get("/me/export")
def export_my_data(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """SEC-08 : export de ses données personnelles et de ses contributions."""
    view = user_view(db, user)
    if user.phone_enc:
        view["phone"] = decrypt_phone(user.phone_enc)
    contributions = []
    for p in db.scalars(select(Pair).where(Pair.created_by == user.id)):
        contributions.append(
            {
                "type": "pair",
                "id": str(p.id),
                "ses": p.ses.current_text,
                "fra": p.fra.current_text,
                "status": p.status,
                "created_at": iso(p.created_at),
            }
        )
    for s in db.scalars(select(Sentence).where(Sentence.created_by == user.id, Sentence.in_pair.is_(False))):
        contributions.append(
            {
                "type": "mono",
                "id": str(s.id),
                "ses": s.current_text,
                "status": s.status,
                "created_at": iso(s.created_at),
            }
        )
    reviews = [
        {
            "id": str(r.id),
            "target_type": r.target_type,
            "decision": r.decision,
            "reason": r.reason,
            "created_at": iso(r.created_at),
        }
        for r in db.scalars(select(Review).where(Review.reviewer_id == user.id))
    ]
    return {
        "profile": view,
        "consents": list_consents(user, db),
        "contributions": contributions,
        "reviews": reviews,
        "exported_at": iso(utcnow()),
    }


@router.post("/me/devices")
def register_device(body: DeviceIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    dev = db.scalar(select(Device).where(Device.user_id == user.id, Device.device_id == body.device_id))
    if dev is None:
        dev = Device(user_id=user.id, device_id=body.device_id)
        db.add(dev)
    dev.platform = body.platform
    dev.fcm_token = body.fcm_token
    dev.last_seen = utcnow()
    db.commit()
    return {"ok": True}


@router.get("/me/stats")
def my_stats(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return gamification.user_stats(db, user)


@router.get("/me/badges")
def my_badges(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return gamification.user_stats(db, user)["badges"]


def contribution_view(item, kind: str) -> dict:
    if kind == "pair":
        return {
            "id": str(item.id),
            "type": "pair",
            "kind": item.source_kind,
            "origin_lang": item.origin_lang,
            "ses": item.ses.current_text,
            "fra": item.fra.current_text,
            "domain": item.domain,
            "status": item.status,
            "reason": item.reject_reason,
            "created_at": iso(item.created_at),
            "validated_at": iso(item.validated_at),
            "revision": item.revision,
            "editable": contributions.author_sides(item) if item.status in contributions.EDITABLE_STATES else [],
            "dup_group": item.dup_group_id is not None,
        }
    return {
        "id": str(item.id),
        "type": "mono",
        "kind": item.source_kind,
        "origin_lang": "ses",
        "ses": item.current_text,
        "fra": None,
        "domain": item.domain,
        "status": item.status,
        "reason": item.reject_reason,
        "created_at": iso(item.created_at),
        "validated_at": iso(item.validated_at),
        "revision": item.revision,
        "editable": ["ses"] if item.status in contributions.EDITABLE_STATES else [],
        "dup_group": item.dup_group_id is not None,
    }


@router.get("/me/contributions")
def my_contributions(
    status: str | None = None,
    cursor: str | None = None,
    limit: int = Query(30, le=100),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Historique paginé par curseur (identifiants UUID v7 triables)."""
    statuses = None
    if status == "pending":
        statuses = list(OPEN_STATES)
    elif status == "validated":
        statuses = ["validated", "exported"]
    elif status == "rejected":
        statuses = ["rejected", "auto_rejected"]
    items = []
    for model, kind in ((Pair, "pair"), (Sentence, "mono")):
        q = select(model).where(model.created_by == user.id)
        if model is Sentence:
            q = q.where(Sentence.in_pair.is_(False))
        if statuses:
            q = q.where(model.status.in_(statuses))
        if cursor:
            q = q.where(model.created_at < _cursor_date(cursor))
        for item in db.scalars(q.order_by(model.created_at.desc()).limit(limit)):
            items.append(contribution_view(item, kind))
    items.sort(key=lambda i: i["created_at"], reverse=True)
    items = items[:limit]
    next_cursor = items[-1]["created_at"] if len(items) == limit else None
    return {"items": items, "next_cursor": next_cursor}


@router.patch("/me/contributions/{ctype}/{cid}")
def edit_my_contribution(
    ctype: str,
    cid: uuid.UUID,
    body: ContributionEditIn,
    user: User = Depends(active_user),
    db: Session = Depends(get_db),
):
    """Modification par l'auteur d'une contribution non validée : elle repart en validation."""
    t = contributions.own_target(db, user, _ctype(ctype), cid)
    res = contributions.edit_contribution(db, user, t, {"ses": body.ses, "fra": body.fra})
    db.commit()
    db.refresh(t)
    return {**contribution_view(t, "pair" if ctype == "pair" else "mono"), "duplicates": res.get("duplicates")}


@router.delete("/me/contributions/{ctype}/{cid}")
def delete_my_contribution(
    ctype: str, cid: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    """Suppression par l'auteur d'une contribution non validée."""
    t = contributions.own_target(db, user, _ctype(ctype), cid)
    contributions.delete_contribution(db, user, t)
    db.commit()
    return {"ok": True}


def _ctype(ctype: str) -> str:
    if ctype not in ("pair", "mono"):
        raise ApiError(404, "not_found")
    return "pair" if ctype == "pair" else "sentence"


def _cursor_date(cursor: str):
    from datetime import datetime

    try:
        return datetime.fromisoformat(cursor.replace("Z", "+00:00")).replace(tzinfo=None)
    except ValueError:
        raise ApiError(422, "invalid_cursor") from None


@router.get("/me/notifications")
def my_notifications(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Notification).where(Notification.user_id == user.id).order_by(Notification.created_at.desc()).limit(100)
    )
    items = [
        {
            "id": str(n.id),
            "kind": n.kind,
            "title": n.title,
            "body": n.body,
            "data": n.data,
            "read": n.read_at is not None,
            "created_at": iso(n.created_at),
        }
        for n in rows
    ]
    return {"items": items, "unread": sum(1 for i in items if not i["read"])}


@router.post("/me/notifications/read")
def read_notifications(user: User = Depends(current_user), db: Session = Depends(get_db)):
    for n in db.scalars(select(Notification).where(Notification.user_id == user.id, Notification.read_at.is_(None))):
        n.read_at = utcnow()
    db.commit()
    return {"ok": True}


@router.post("/me/downloads")
def download_link(kind: str = Query(..., pattern="^(attestation|export)$"), user: User = Depends(active_user)):
    """Lien de téléchargement signé et éphémère (2 min) : ouvrable dans un navigateur sans en-tête d'authentification."""
    import time

    import jwt as pyjwt

    from ..config import get_settings

    token = pyjwt.encode(
        {"sub": str(user.id), "kind": kind, "typ": "download", "exp": int(time.time()) + 120},
        get_settings().jwt_secret,
        algorithm="HS256",
    )
    return {"url": f"/api/v1/downloads/{kind}?t={token}", "expires_in": 120}


@router.get("/downloads/{kind}")
def download(kind: str, t: str, db: Session = Depends(get_db)):
    import jwt as pyjwt

    from ..config import get_settings

    try:
        payload = pyjwt.decode(t, get_settings().jwt_secret, algorithms=["HS256"])
    except pyjwt.PyJWTError:
        raise ApiError(401, "invalid_link", "Lien expiré.") from None
    if payload.get("typ") != "download" or payload.get("kind") != kind:
        raise ApiError(401, "invalid_link")
    user = db.get(User, uuid.UUID(payload["sub"]))
    if user is None or user.status == "deleted":
        raise ApiError(404, "not_found")
    if kind == "attestation":
        pdf = attestation.build(user, gamification.user_stats(db, user))
        return Response(
            pdf,
            media_type="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="attestation-{user.pseudonym}.pdf"'},
        )
    import json

    data = json.dumps(export_my_data(user, db), ensure_ascii=False, indent=2).encode()
    return Response(
        data,
        media_type="application/json",
        headers={"Content-Disposition": f'attachment; filename="mes-donnees-{user.pseudonym}.json"'},
    )


@router.post("/support")
def support(body: dict, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """Formulaire de support (§ 12) : visible des modérateurs avec les signalements."""
    from ..models import Report

    message = str(body.get("message", "")).strip()[:2000]
    if not message:
        raise ApiError(422, "empty")
    db.add(Report(user_id=user.id, target_type="support", target_id=user.id, reason="other", comment=message))
    db.commit()
    return {"ok": True}


@router.get("/me/attestation.pdf")
def my_attestation(user: User = Depends(active_user), db: Session = Depends(get_db)):
    pdf = attestation.build(user, gamification.user_stats(db, user))
    return Response(
        pdf,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="attestation-{user.pseudonym}.pdf"'},
    )


@router.get("/me/campaigns")
def my_campaigns(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return [
        {"campaign_id": str(m.campaign_id), "group_name": m.group_name}
        for m in db.scalars(select(CampaignMember).where(CampaignMember.user_id == user.id))
    ]


# --- Didacticiel : test d'entrée (F-INS-07) ---------------------------------------------


@router.get("/tasks/entry-test")
def get_entry_test(user: User = Depends(active_user), db: Session = Depends(get_db)):
    tasks = distribution.entry_test(db, user)
    db.commit()
    return {"tasks": tasks}


@router.post("/me/entry-test")
def submit_entry_test(body: EntryTestIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    passed = 0
    results = []
    for ans in body.answers:
        a = db.get(Assignment, ans.task_id)
        if a is None or a.user_id != user.id or a.item_type != "entry":
            continue
        item = db.get(ControlItem, a.item_id)
        if item is None:
            continue
        res = reliability.record_control(db, user, item, ans.answer, context="entry")
        a.status = "done"
        passed += int(res.passed)
        expected = item.expected_answers[0] if item.expected_answers else item.expected_decision
        results.append({"task_id": str(a.id), "passed": res.passed, "score": res.score, "expected": expected})
    total = len(results)
    if total:
        user.reliability = reliability.initial_score_from_entry_test(db, user)
    user.entry_test_done = True
    db.commit()
    threshold = settings_store.get(db, "entry_test_pass_score")
    return {
        "total": total,
        "passed": passed,
        "score": round(passed / total, 3) if total else None,
        "success": (passed / total >= threshold) if total else True,
        "results": results,
    }


@router.post("/me/entry-test/skip")
def skip_entry_test(user: User = Depends(active_user), db: Session = Depends(get_db)):
    """S'il n'y a encore aucune phrase de contrôle configurée, le didacticiel peut être terminé sans test."""
    has_items = db.scalar(
        select(ControlItem.id).where(ControlItem.entry_test.is_(True), ControlItem.active.is_(True)).limit(1)
    )
    if has_items:
        raise ApiError(409, "entry_test_required")
    user.entry_test_done = True
    db.commit()
    return user_view(db, user)
