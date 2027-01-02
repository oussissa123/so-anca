"""Distribution des tâches (F-TRA-04/05/07, F-VAL-03/05, § 11.1) et glossaire (F-TRA-06)."""

import random
import re
import uuid
from datetime import timedelta

from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.orm import Session

from ..constants import ST_IN_REVIEW
from ..ids import iso, utcnow, uuid7
from ..models import (
    Assignment,
    Campaign,
    ControlItem,
    DuplicateGroup,
    GlossaryEntry,
    Pair,
    Review,
    Sentence,
    SourceSentence,
    User,
)
from . import duplicates, settings_store
from .workflow import editable_sides, version_authors


def expire_assignments(db: Session) -> int:
    """Réservations expirées (7 jours) : remises en circulation."""
    res = db.execute(
        update(Assignment)
        .where(Assignment.status == "reserved", Assignment.expires_at < utcnow())
        .values(status="expired")
    )
    return res.rowcount or 0


def glossary_matches(db: Session, text: str, lang: str) -> list[dict]:
    words = {w.lower() for w in re.findall(r"[\wɲŋšžƝŊŠŽ'’-]+", text)}
    if not words:
        return []
    col = GlossaryEntry.fra_term if lang == "fra" else GlossaryEntry.ses_term
    out = []
    low = text.lower()
    for g in db.scalars(select(GlossaryEntry)):
        term = (g.fra_term if lang == "fra" else g.ses_term).lower()
        if term and re.search(r"(?<![\w])" + re.escape(term) + r"(?![\w])", low):
            out.append(
                {
                    "term": g.fra_term if lang == "fra" else g.ses_term,
                    "translation": g.ses_term if lang == "fra" else g.fra_term,
                    "note": g.note,
                    "domain": g.domain,
                }
            )
    del col
    return out


def _control_rate(db: Session, campaign: Campaign | None) -> float:
    if campaign and "control_rate" in (campaign.params or {}):
        return float(campaign.params["control_rate"])
    return float(settings_store.get(db, "control_rate"))


def translate_batch(
    db: Session, user: User, direction: str, domain: str | None, n: int, campaign_id: uuid.UUID | None = None
) -> dict:
    expire_assignments(db)
    src_lang = "fra" if direction == "fra-ses" else "ses"
    days = settings_store.get(db, "assignment_days")
    expires = utcnow() + timedelta(days=days)
    batch_id = uuid7()
    campaign = db.get(Campaign, campaign_id) if campaign_id else None
    rate = _control_rate(db, campaign)

    seen_sources = select(Assignment.item_id).where(Assignment.user_id == user.id, Assignment.item_type == "source")
    authored = select(Pair.source_sentence_id).where(Pair.created_by == user.id, Pair.source_sentence_id.is_not(None))
    reserved = (
        select(func.count())
        .select_from(Assignment)
        .where(
            Assignment.item_type == "source", Assignment.item_id == SourceSentence.id, Assignment.status == "reserved"
        )
        .correlate(SourceSentence)
        .scalar_subquery()
    )
    q = select(SourceSentence).where(
        SourceSentence.active.is_(True),
        SourceSentence.is_control.is_(False),
        SourceSentence.lang == src_lang,
        SourceSentence.id.not_in(seen_sources),
        SourceSentence.id.not_in(authored),
        SourceSentence.completed_count + reserved < SourceSentence.target_count,
    )
    if src_lang == "ses":
        # ne jamais proposer à quelqu'un sa propre phrase monolingue
        own = select(Sentence.id).where(Sentence.created_by == user.id)
        q = q.where(or_(SourceSentence.mono_sentence_id.is_(None), SourceSentence.mono_sentence_id.not_in(own)))
    if domain:
        q = q.where(SourceSentence.domain == domain)
    if campaign_id:
        q = q.where(SourceSentence.campaign_id == campaign_id)
    else:
        active_campaigns = select(Campaign.id).where(Campaign.active.is_(True))
        q = q.where(or_(SourceSentence.campaign_id.is_(None), SourceSentence.campaign_id.in_(active_campaigns)))
    q = q.order_by(SourceSentence.priority.desc(), SourceSentence.created_at).limit(n)
    sources = list(db.scalars(q))

    seen_controls = select(Assignment.item_id).where(Assignment.user_id == user.id, Assignment.item_type == "control")
    controls = list(
        db.scalars(
            select(ControlItem)
            .join(SourceSentence, SourceSentence.id == ControlItem.source_sentence_id)
            .where(
                ControlItem.kind == "translate",
                ControlItem.active.is_(True),
                ControlItem.entry_test.is_(False),
                SourceSentence.lang == src_lang,
                ControlItem.id.not_in(seen_controls),
            )
            .limit(n)
        )
    )
    tasks = []
    rng = random.Random()
    for s in sources:
        if controls and rng.random() < rate:
            c = controls.pop()
            tasks.append(("control", c.id, c.source))
        tasks.append(("source", s.id, s))
    tasks = tasks[:n]
    out = []
    for item_type, item_id, src in tasks:
        a = Assignment(user_id=user.id, item_type=item_type, item_id=item_id, batch_id=batch_id, expires_at=expires)
        db.add(a)
        db.flush()
        out.append(
            {
                "task_id": str(a.id),
                "kind": "translate",
                "direction": direction,
                "source": {"text": src.text, "lang": src.lang, "domain": src.domain},
                "glossary": glossary_matches(db, src.text, src.lang),
                "expires_at": iso(expires),
            }
        )
    return {"batch_id": str(batch_id), "tasks": out}


def review_batch(db: Session, user: User, n: int) -> dict:
    expire_assignments(db)
    days = settings_store.get(db, "assignment_days")
    need = settings_store.get(db, "reviews_to_decide")
    expires = utcnow() + timedelta(days=days)
    batch_id = uuid7()
    out: list[dict] = []
    candidates: list[tuple[str, object]] = []

    # Groupes de doublons : un seul validateur à la fois, jamais l'un des auteurs
    taken = select(Assignment.item_id).where(Assignment.item_type == "dup_group", Assignment.status == "reserved")
    for g in db.scalars(
        select(DuplicateGroup)
        .where(DuplicateGroup.status == "open", DuplicateGroup.id.not_in(taken))
        .order_by(DuplicateGroup.created_at)
        .limit(n * 2)
    ):
        if len(out) >= max(1, n // 2):
            break
        if len(duplicates.members(db, g.id)) < 2 or user.id in duplicates.group_authors(db, g.id):
            continue
        a = Assignment(user_id=user.id, item_type="dup_group", item_id=g.id, batch_id=batch_id, expires_at=expires)
        db.add(a)
        db.flush()
        out.append(duplicates.group_payload(db, a, g, expires))

    for model, ttype in ((Pair, "pair"), (Sentence, "sentence")):
        reviewed = (
            select(Review.id)
            .where(
                Review.reviewer_id == user.id,
                Review.target_type == ttype,
                Review.target_id == model.id,
                Review.target_revision == model.revision,
                Review.canceled.is_(False),
            )
            .correlate(model)
            .exists()
        )
        mine_reserved = select(Assignment.item_id).where(
            Assignment.user_id == user.id, Assignment.item_type == ttype, Assignment.status == "reserved"
        )
        q = select(model).where(
            model.status == ST_IN_REVIEW,
            model.dup_group_id.is_(None),  # un doublon présumé est d'abord départagé avec ses sosies
            or_(model.created_by.is_(None), model.created_by != user.id),
            ~reviewed,
            model.id.not_in(mine_reserved),
        )
        if model is Sentence:
            q = q.where(Sentence.in_pair.is_(False))
        q = q.order_by(model.created_at).limit(n * 4)
        for t in db.scalars(q):
            candidates.append((ttype, t))
    candidates.sort(key=lambda c: c[1].created_at)

    for ttype, t in candidates:
        if len(out) >= n:
            break
        if user.id in version_authors(t):
            continue
        current = (
            db.scalar(
                select(func.count())
                .select_from(Review)
                .where(
                    Review.target_type == ttype,
                    Review.target_id == t.id,
                    Review.target_revision == t.revision,
                    Review.canceled.is_(False),
                    Review.counted.is_(True),
                )
            )
            or 0
        )
        reserved = (
            db.scalar(
                select(func.count())
                .select_from(Assignment)
                .where(and_(Assignment.item_type == ttype, Assignment.item_id == t.id, Assignment.status == "reserved"))
            )
            or 0
        )
        if current + reserved >= need + 1:  # légère sur-réservation tolérée pour le hors-ligne
            continue
        a = Assignment(user_id=user.id, item_type=ttype, item_id=t.id, batch_id=batch_id, expires_at=expires)
        db.add(a)
        db.flush()
        out.append(review_payload(a, ttype, t, expires))

    # Phrases de contrôle dans la file de validation (F-VAL-05)
    rate = float(settings_store.get(db, "control_rate"))
    seen = select(Assignment.item_id).where(Assignment.user_id == user.id, Assignment.item_type == "review_control")
    controls = list(
        db.scalars(
            select(ControlItem)
            .where(ControlItem.kind == "review", ControlItem.active.is_(True), ControlItem.id.not_in(seen))
            .limit(n)
        )
    )
    rng = random.Random()
    final: list[dict] = []
    for task in out:
        if controls and rng.random() < rate:
            final.append(_control_review_task(db, user, controls.pop(), batch_id, expires))
        final.append(task)
    if not out and controls and rng.random() < rate:
        final.append(_control_review_task(db, user, controls.pop(), batch_id, expires))
    return {"batch_id": str(batch_id), "tasks": final[:n]}


def review_payload(a: Assignment, ttype: str, t, expires) -> dict:
    if ttype == "pair":
        return {
            "task_id": str(a.id),
            "kind": "review",
            "target_type": "pair",
            "origin_lang": t.origin_lang,
            "source_kind": t.source_kind,
            "ses": t.ses.current_text,
            "fra": t.fra.current_text,
            "editable": editable_sides(t),
            "domain": t.domain,
            "declared_variety": t.ses.variety,
            "flags": t.flags or [],
            "expires_at": iso(expires),
        }
    return {
        "task_id": str(a.id),
        "kind": "review",
        "target_type": "sentence",
        "origin_lang": "ses",
        "source_kind": t.source_kind,
        "ses": t.current_text,
        "fra": None,
        "editable": ["ses"],
        "domain": t.domain,
        "declared_variety": t.variety,
        "flags": t.flags or [],
        "expires_at": iso(expires),
    }


def _control_review_task(db: Session, user: User, c: ControlItem, batch_id, expires) -> dict:
    a = Assignment(user_id=user.id, item_type="review_control", item_id=c.id, batch_id=batch_id, expires_at=expires)
    db.add(a)
    db.flush()
    src = c.source
    ses, fra = (c.shown_translation, src.text) if src.lang == "fra" else (src.text, c.shown_translation)
    return {
        "task_id": str(a.id),
        "kind": "review",
        "target_type": "pair",
        "origin_lang": src.lang,
        "source_kind": "guided_translation",
        "ses": ses,
        "fra": fra,
        "editable": ["ses"] if src.lang == "fra" else ["fra"],
        "domain": src.domain,
        "declared_variety": "gao",
        "flags": [],
        "expires_at": iso(expires),
    }


def entry_test(db: Session, user: User) -> list[dict]:
    """Test d'entrée (F-INS-07) : phrases de contrôle marquées « test d'entrée »."""
    size = settings_store.get(db, "entry_test_size")
    items = list(db.scalars(select(ControlItem).where(ControlItem.entry_test.is_(True), ControlItem.active.is_(True))))
    random.shuffle(items)
    items = items[:size]
    expires = utcnow() + timedelta(days=1)
    batch_id = uuid7()
    out = []
    for c in items:
        a = Assignment(user_id=user.id, item_type="entry", item_id=c.id, batch_id=batch_id, expires_at=expires)
        db.add(a)
        db.flush()
        out.append(
            {
                "task_id": str(a.id),
                "kind": c.kind,
                "source": {"text": c.source.text, "lang": c.source.lang, "domain": c.source.domain},
                "shown_translation": c.shown_translation,
                "glossary": glossary_matches(db, c.source.text, c.source.lang),
            }
        )
    return out
