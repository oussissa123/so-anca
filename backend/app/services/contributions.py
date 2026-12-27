"""Création des contributions : traduction guidée (§ 3.2) et saisie libre (§ 3.3), avec contrôles § 4.4."""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import delete, func, select, update
from sqlalchemy.orm import Session

from ..constants import (
    AUTHORSHIP,
    DOMAINS,
    GENRES,
    ST_ARBITRATION,
    ST_AUTO_REJECTED,
    ST_IN_REVIEW,
    ST_REJECTED,
    ST_SUBMITTED,
    ST_VALIDATED,
)
from ..errors import ApiError
from ..ids import utcnow, uuid7
from ..models import (
    Assignment,
    AuditItem,
    ControlItem,
    Document,
    ModerationFlag,
    Pair,
    Report,
    Review,
    Sentence,
    SentenceToken,
    SentenceVersion,
    SourceSentence,
    User,
)
from . import checks, duplicates, reliability, settings_store
from .text import norm_key, normalize


def today_count(db: Session, user_id: uuid.UUID) -> int:
    start = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    pairs = (
        db.scalar(select(func.count()).select_from(Pair).where(Pair.created_by == user_id, Pair.created_at >= start))
        or 0
    )
    monos = (
        db.scalar(
            select(func.count())
            .select_from(Sentence)
            .where(Sentence.created_by == user_id, Sentence.in_pair.is_(False), Sentence.created_at >= start)
        )
        or 0
    )
    return pairs + monos


def ensure_quota(db: Session, user: User, n: int = 1) -> None:
    """RG-20 : plafond quotidien."""
    cap = settings_store.get(db, "daily_cap")
    if today_count(db, user.id) + n > cap:
        raise ApiError(429, "daily_cap", f"Plafond quotidien atteint ({cap} contributions). Revenez demain !", cap=cap)


def ensure_active(user: User) -> None:
    if user.status != "active":
        raise ApiError(403, "account_suspended", "Compte suspendu en attente de revue.")


def _rhythm(db: Session, user: User, typing_ms: int | None, n_sentences: int = 1) -> None:
    """Rythme anormal → signalement modérateur (§ 4.4)."""
    cfg = settings_store.get_all(db)
    if typing_ms is not None and typing_ms < cfg["min_typing_ms_per_sentence"] * n_sentences:
        db.add(
            ModerationFlag(
                user_id=user.id, kind="fast_typing", detail={"typing_ms": typing_ms, "sentences": n_sentences}
            )
        )
    since = utcnow() - timedelta(seconds=cfg["burst_window_s"])
    recent = (
        db.scalar(select(func.count()).select_from(Pair).where(Pair.created_by == user.id, Pair.created_at >= since))
        or 0
    ) + (
        db.scalar(
            select(func.count())
            .select_from(Sentence)
            .where(Sentence.created_by == user.id, Sentence.in_pair.is_(False), Sentence.created_at >= since)
        )
        or 0
    )
    if recent >= cfg["burst_max"]:
        open_flag = db.scalar(
            select(ModerationFlag.id).where(
                ModerationFlag.user_id == user.id, ModerationFlag.kind == "burst", ModerationFlag.created_at >= since
            )
        )
        if not open_flag:
            db.add(
                ModerationFlag(
                    user_id=user.id, kind="burst", detail={"count": recent, "window_s": cfg["burst_window_s"]}
                )
            )


def new_sentence(
    db: Session,
    *,
    text: str,
    lang: str,
    user: User | None,
    status: str,
    domain: str | None,
    document_id=None,
    position: int = 0,
    in_pair: bool = False,
    source_kind: str = "free_text",
    license: str = "CC-BY-4.0",
    import_batch_id=None,
    sentence_id=None,
    created_at: datetime | None = None,
    typing_ms: int | None = None,
    author_id=None,
) -> Sentence:
    """RG-07 : le texte d'origine est conservé ; la normalisation est une version distincte."""
    norm = normalize(text, lang)
    s = Sentence(
        id=sentence_id or uuid7(),
        document_id=document_id,
        position=position,
        lang=lang,
        text_original=text,
        text_normalized=norm,
        norm_key=norm_key(text, lang),
        variety=(user.variety if user and lang == "ses" else None),
        region=(user.region if user else None),
        domain=domain,
        status=status,
        in_pair=in_pair,
        source_kind=source_kind,
        license=license,
        import_batch_id=import_batch_id,
        created_by=user.id if user else None,
        typing_ms=typing_ms,
    )
    if created_at:
        s.created_at = created_at
    db.add(s)
    db.flush()
    author = author_id if author_id is not None else (user.id if user else None)
    v1 = SentenceVersion(sentence_id=s.id, text=text, author_id=author, reason="saisie")
    db.add(v1)
    db.flush()
    current = v1
    if norm != text:
        current = SentenceVersion(sentence_id=s.id, text=norm, author_id=None, reason="normalisation")
        db.add(current)
        db.flush()
    s.current_version_id = current.id
    db.refresh(s, ["versions"])
    duplicates.index_sentence(db, s)
    return s


def _parse_created(value) -> datetime | None:
    if not value:
        return None
    if isinstance(value, datetime):
        return value.replace(tzinfo=None)
    try:
        return datetime.fromisoformat(str(value).replace("Z", "+00:00")).replace(tzinfo=None)
    except ValueError:
        return None


def submit_translation(
    db: Session,
    user: User,
    *,
    contribution_id: uuid.UUID,
    task_id: uuid.UUID | None,
    text: str,
    source_sentence_id: uuid.UUID | None = None,
    typing_ms: int | None = None,
    created_at=None,
) -> dict:
    """Retourne {status: accepted|rejected_auto|conflict, reason?, id}. Idempotence gérée par l'appelant."""
    ensure_active(user)
    if isinstance(task_id, str):
        task_id = uuid.UUID(task_id)
    if isinstance(source_sentence_id, str):
        source_sentence_id = uuid.UUID(source_sentence_id)
    assignment = db.get(Assignment, task_id) if task_id else None
    if assignment and assignment.user_id != user.id:
        raise ApiError(403, "not_your_task")
    conflict = False
    if assignment and (assignment.status != "reserved" or assignment.expires_at < utcnow()):
        conflict = True  # § 11.6 : acceptée quand même si valide

    # Phrase de contrôle : évaluée à l'insu du contributeur (F-TRA-05)
    if assignment and assignment.item_type == "control":
        item = db.get(ControlItem, assignment.item_id)
        assignment.status = "done"
        if item:
            reliability.record_control(db, user, item, text)
            reliability.recompute(db, user.id)
        return {"status": "accepted", "id": str(contribution_id)}

    source_id = assignment.item_id if assignment else source_sentence_id
    source = db.get(SourceSentence, source_id) if source_id else None
    if source is None:
        raise ApiError(404, "source_not_found")
    ensure_quota(db, user)
    target_lang = "ses" if source.lang == "fra" else "fra"
    res = checks.basic_checks(db, text, target_lang, source_text=source.text)
    flags = list(res.flags)
    blocking = res.blocking
    ses_text = res.normalized if target_lang == "ses" else source.text
    fra_text = res.normalized if target_lang == "fra" else source.text
    dup = None
    if not blocking:
        # Seul le côté traduit est comparé : la phrase source est commune à toutes ses traductions
        duplicates.lock(db)
        dup = duplicates.assess(db, {target_lang: res.normalized})
        if dup.blocking:
            blocking = "duplicate"
    if not blocking:
        if f := checks.length_ratio_flag(db, ses_text, fra_text):
            flags.append(f)
        if f := checks.mt_flag(db, res.normalized, source.mt_output):
            flags.append(f)
            db.add(ModerationFlag(user_id=user.id, kind="mt_suspected", detail={"pair_id": str(contribution_id)}))
        _rhythm(db, user, typing_ms)

    status = ST_AUTO_REJECTED if blocking else ST_IN_REVIEW
    created = _parse_created(created_at)
    doc = Document(contributor_id=user.id, kind="guided", domain=source.domain)
    db.add(doc)
    db.flush()
    source_sentence = new_sentence(
        db,
        text=source.text,
        lang=source.lang,
        user=None,
        status=status,
        domain=source.domain,
        document_id=doc.id,
        in_pair=True,
        source_kind="guided_translation",
        license=source.license or "CC-BY-4.0",
    )
    contributed = new_sentence(
        db,
        text=text,
        lang=target_lang,
        user=user,
        status=status,
        domain=source.domain,
        document_id=doc.id,
        position=1,
        in_pair=True,
        source_kind="guided_translation",
        created_at=created,
        typing_ms=typing_ms,
    )
    ses_s, fra_s = (contributed, source_sentence) if target_lang == "ses" else (source_sentence, contributed)
    pair = Pair(
        id=contribution_id,
        ses_sentence_id=ses_s.id,
        fra_sentence_id=fra_s.id,
        source_sentence_id=source.id,
        origin_lang=source.lang,
        domain=source.domain,
        status=status,
        flags=flags,
        reject_reason=blocking,
        source_kind="guided_translation",
        campaign_id=source.campaign_id,
        typing_ms=typing_ms,
        created_by=user.id,
    )
    if created:
        pair.created_at = created
    if blocking:
        pair.decided_at = utcnow()
    db.add(pair)
    db.flush()
    if not blocking:
        source.completed_count += 1
        if dup and dup.to_group:
            duplicates.join_group(db, pair, dup.to_group)
    if assignment:
        assignment.status = "done"
    user.last_active_at = utcnow()
    db.flush()
    out = {
        "status": "rejected_auto" if blocking else ("conflict" if conflict else "accepted"),
        "id": str(pair.id),
        "warnings": res.warnings,
    }
    if conflict and not blocking:
        out["status"] = "accepted"
        out["conflict"] = True
    if blocking:
        out["reason"] = blocking
    if dup and dup.matches:
        out["duplicates"] = duplicates.assessment_view(dup)
    return out


def submit_text(db: Session, user: User, payload: dict) -> dict:
    """Saisie libre : document + phrases (+ traductions facultatives → paires d'origine sonray)."""
    ensure_active(user)
    if not payload.get("copy_ack"):
        raise ApiError(422, "copy_ack_required", "Vous devez certifier ne pas recopier un texte publié.")
    genre = payload.get("genre") or "autre"
    if genre not in GENRES:
        raise ApiError(422, "invalid_genre")
    domain = payload.get("domain")
    if domain and domain not in DOMAINS:
        raise ApiError(422, "invalid_domain")
    authorship = payload.get("authorship") or "own_composition"
    if authorship not in AUTHORSHIP:
        raise ApiError(422, "invalid_authorship")
    sentences = [s for s in payload.get("sentences") or [] if (s.get("ses") or "").strip()]
    if not sentences:
        raise ApiError(422, "empty", "Le texte est vide.")
    ensure_quota(db, user, len(sentences))
    doc_id = uuid.UUID(str(payload["id"])) if payload.get("id") else uuid7()
    if db.get(Document, doc_id):
        raise ApiError(409, "duplicate_document")
    created = _parse_created(payload.get("created_at"))
    doc = Document(
        id=doc_id,
        contributor_id=user.id,
        kind="free",
        genre=genre,
        title=(payload.get("title") or None),
        domain=domain,
        authorship=authorship,
    )
    db.add(doc)
    db.flush()
    typing_ms = payload.get("typing_ms")
    _rhythm(db, user, typing_ms, len(sentences))
    duplicates.lock(db)
    results = []
    seen_keys: set[str] = set()
    for pos, item in enumerate(sentences):
        ses_raw = item["ses"]
        fra_raw = (item.get("fra") or "").strip()
        res = checks.basic_checks(db, ses_raw, "ses")
        blocking = res.blocking
        flags = list(res.flags)
        key = norm_key(ses_raw, "ses")
        if not blocking and key in seen_keys:
            blocking = "duplicate"  # même phrase répétée dans le texte
        seen_keys.add(key)
        fra_res = None
        if fra_raw and not blocking:
            fra_res = checks.basic_checks(db, fra_raw, "fra", source_text=ses_raw)
            if fra_res.blocking:
                blocking = "fra_" + fra_res.blocking
            else:
                flags += fra_res.flags
                if f := checks.length_ratio_flag(db, res.normalized, fra_res.normalized):
                    flags.append(f)
        dup = None
        if not blocking:
            sides = {"ses": res.normalized}
            if fra_res is not None:
                sides["fra"] = fra_res.normalized
            dup = duplicates.assess(db, sides)
            if dup.blocking:
                blocking = "duplicate"
        status = ST_AUTO_REJECTED if blocking else ST_IN_REVIEW
        sid = uuid.UUID(str(item["id"])) if item.get("id") else uuid7()
        ses_s = new_sentence(
            db,
            text=ses_raw,
            lang="ses",
            user=user,
            status=status,
            domain=domain,
            document_id=doc.id,
            position=pos,
            in_pair=bool(fra_raw),
            sentence_id=sid,
            created_at=created,
        )
        ses_s.flags = flags if not fra_raw else []
        if blocking:
            ses_s.reject_reason = blocking
            ses_s.decided_at = utcnow()
        entry = {
            "position": pos,
            "sentence_id": str(ses_s.id),
            "status": "rejected_auto" if blocking else "accepted",
            "warnings": res.warnings,
        }
        if fra_raw:
            fra_s = new_sentence(
                db,
                text=fra_raw,
                lang="fra",
                user=user,
                status=status,
                domain=domain,
                document_id=doc.id,
                position=pos,
                in_pair=True,
                created_at=created,
            )
            pair = Pair(
                ses_sentence_id=ses_s.id,
                fra_sentence_id=fra_s.id,
                origin_lang="ses",
                domain=domain,
                status=status,
                flags=flags,
                reject_reason=blocking,
                source_kind="free_text",
                created_by=user.id,
            )
            if created:
                pair.created_at = created
            if blocking:
                pair.decided_at = utcnow()
            db.add(pair)
            db.flush()
            entry["pair_id"] = str(pair.id)
        if dup and dup.to_group and not blocking:
            duplicates.join_group(db, pair if fra_raw else ses_s, dup.to_group)
            entry["grouped"] = True
        if dup and dup.matches:
            entry["duplicates"] = duplicates.assessment_view(dup)
        if blocking:
            entry["reason"] = blocking
        results.append(entry)
    user.last_active_at = utcnow()
    db.flush()
    accepted = sum(1 for r in results if r["status"] == "accepted")
    return {
        "status": "accepted" if accepted else "rejected_auto",
        "id": str(doc.id),
        "accepted": accepted,
        "rejected": len(results) - accepted,
        "sentences": results,
    }


def import_validated_status(circuit: str) -> str:
    return ST_VALIDATED if circuit == "validated" else ST_IN_REVIEW


# --- Modification et suppression par l'auteur (contribution non validée) ---------------------

EDITABLE_STATES = {ST_SUBMITTED, ST_IN_REVIEW, ST_ARBITRATION, ST_REJECTED, ST_AUTO_REJECTED}


def own_target(db: Session, user: User, ctype: str, cid: uuid.UUID) -> Pair | Sentence:
    """Contribution de l'utilisateur, encore modifiable (ni validée, ni exportée, ni annulée)."""
    obj = db.get(Pair, cid) if ctype == "pair" else db.get(Sentence, cid)
    if obj is None or obj.created_by != user.id or (isinstance(obj, Sentence) and obj.in_pair):
        raise ApiError(404, "not_found")
    if obj.status not in EDITABLE_STATES:
        raise ApiError(409, "not_editable", "Une contribution validée ne peut plus être modifiée ni supprimée.")
    return obj


def author_sides(t: Pair | Sentence) -> list[str]:
    """Côtés modifiables par l'auteur : la traduction pour une traduction guidée, tout sinon."""
    from .workflow import editable_sides

    return editable_sides(t)


def edit_contribution(db: Session, user: User, t: Pair | Sentence, edits: dict[str, str | None]) -> dict:
    """Nouvelle version saisie par l'auteur : contrôles et doublons rejoués, la validation repart de zéro."""
    from .workflow import set_status, target_sentences

    ensure_active(user)
    allowed = author_sides(t)
    edits = {k: (v or "").strip() for k, v in edits.items() if k in allowed and v is not None}
    if not edits:
        raise ApiError(422, "edit_required", "Le texte modifié est requis.")
    sentences = {s.lang: s for s in target_sentences(t)}
    new_texts = {lang: s.current_text for lang, s in sentences.items()}
    flags: list[str] = []
    for lang, raw in edits.items():
        other = next((txt for k, txt in new_texts.items() if k != lang), None)
        res = checks.basic_checks(db, raw, lang, source_text=other if isinstance(t, Pair) else None)
        if res.blocking:
            raise ApiError(422, res.blocking, "Le texte modifié ne passe pas les contrôles.", side=lang)
        new_texts[lang] = res.normalized
        flags += res.flags
    if all(new_texts[lang] == sentences[lang].current_text for lang in edits):
        return {"changed": False}
    duplicates.lock(db)
    compare = {k: v for k, v in new_texts.items() if k in allowed}
    dup = duplicates.assess(db, compare, exclude={t.id})
    duplicates.refuse_if_blocking(dup)

    was_counted = t.status != ST_AUTO_REJECTED
    for lang in edits:
        s = sentences[lang]
        if new_texts[lang] == s.current_text:
            continue
        v = SentenceVersion(sentence_id=s.id, text=new_texts[lang], author_id=user.id, reason="correction")
        db.add(v)
        db.flush()
        s.current_version_id = v.id
        s.norm_key = norm_key(new_texts[lang], lang)
        db.refresh(s, ["versions"])
        duplicates.index_sentence(db, s)
    if isinstance(t, Pair) and (f := checks.length_ratio_flag(db, new_texts["ses"], new_texts["fra"])):
        flags.append(f)
    t.flags = sorted(set(flags))
    t.revision += 1  # les avis de l'ancienne version ne comptent plus
    set_status(t, ST_IN_REVIEW)
    t.reject_reason = None
    t.decided_at = None
    t.validated_at = None
    t.agreement = None
    for s in target_sentences(t):
        s.reject_reason = None
        s.decided_at = None
        s.validated_at = None
    # Arbitrage en cours et réservations de validation : caducs avec la nouvelle version
    ttype = "pair" if isinstance(t, Pair) else "sentence"
    for item in db.scalars(select(AuditItem).where(AuditItem.target_id == t.id, AuditItem.status == "open")):
        item.status = "canceled"
    for a in db.scalars(
        select(Assignment).where(
            Assignment.item_type == ttype, Assignment.item_id == t.id, Assignment.status == "reserved"
        )
    ):
        a.status = "expired"
    if isinstance(t, Pair) and t.source_sentence_id and not was_counted:
        src = db.get(SourceSentence, t.source_sentence_id)
        if src:
            src.completed_count += 1
    duplicates.leave_group(db, t)
    if dup.to_group:
        duplicates.join_group(db, t, dup.to_group)
    user.last_active_at = utcnow()
    db.flush()
    return {"changed": True, "duplicates": duplicates.assessment_view(dup) if dup.matches else None}


def delete_contribution(db: Session, user: User, t: Pair | Sentence) -> None:
    """Suppression définitive d'une contribution non validée (avec ses versions, avis et réservations)."""
    from .workflow import target_sentences

    ttype = "pair" if isinstance(t, Pair) else "sentence"
    duplicates.lock(db)
    duplicates.leave_group(db, t)
    if isinstance(t, Pair) and t.source_sentence_id and t.status != ST_AUTO_REJECTED:
        src = db.get(SourceSentence, t.source_sentence_id)
        if src and src.completed_count > 0:
            src.completed_count -= 1
    sentences = target_sentences(t)
    sentence_ids = [s.id for s in sentences]
    doc_id = sentences[0].document_id
    targets = [t.id, *sentence_ids]
    db.execute(delete(Review).where(Review.target_id.in_(targets)))
    db.execute(delete(Assignment).where(Assignment.item_type == ttype, Assignment.item_id == t.id))
    db.execute(delete(AuditItem).where(AuditItem.target_id.in_(targets)))
    db.execute(delete(Report).where(Report.target_id.in_(targets)))
    if isinstance(t, Pair):
        db.delete(t)
        db.flush()
    db.execute(delete(SentenceToken).where(SentenceToken.sentence_id.in_(sentence_ids)))
    db.execute(update(Sentence).where(Sentence.id.in_(sentence_ids)).values(current_version_id=None))
    db.execute(delete(SentenceVersion).where(SentenceVersion.sentence_id.in_(sentence_ids)))
    db.flush()
    for s in sentences:
        db.expire(s, ["versions"])
        db.delete(s)
    db.flush()
    if doc_id is not None:
        left = db.scalar(select(func.count()).select_from(Sentence).where(Sentence.document_id == doc_id)) or 0
        if not left:
            doc = db.get(Document, doc_id)
            if doc:
                db.delete(doc)
    user.last_active_at = utcnow()
    db.flush()
