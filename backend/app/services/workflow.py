"""Workflow de validation (§ 4.1, RG-01 à RG-07, RG-13)."""

import uuid
from collections import Counter

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..constants import (
    OPEN_STATES,
    REJECT_REASONS,
    ST_ARBITRATION,
    ST_EXPORTED,
    ST_IN_REVIEW,
    ST_REJECTED,
    ST_VALIDATED,
)
from ..errors import ApiError
from ..ids import utcnow
from ..models import AuditItem, Pair, Review, Sentence, SentenceVersion, SourceSentence, User
from . import duplicates, notifications, settings_store
from .text import edit_ratio, norm_key, normalize

Target = Pair | Sentence


def load_target(db: Session, target_type: str, target_id: uuid.UUID) -> Target:
    model = Pair if target_type == "pair" else Sentence
    obj = db.get(model, target_id)
    if obj is None:
        raise ApiError(404, "target_not_found")
    return obj


def target_sentences(t: Target) -> list[Sentence]:
    return [t.ses, t.fra] if isinstance(t, Pair) else [t]


def editable_sides(t: Target) -> list[str]:
    """Côtés modifiables par un validateur : la traduction pour une traduction guidée, tout sinon."""
    if isinstance(t, Pair):
        if t.source_kind == "guided_translation":
            return ["fra"] if t.origin_lang == "ses" else ["ses"]
        return ["ses", "fra"]
    return [t.lang]


def version_authors(t: Target) -> set[uuid.UUID]:
    authors: set[uuid.UUID] = set()
    for s in target_sentences(t):
        for v in s.versions:
            if v.author_id and v.reason in ("saisie", "correction"):
                authors.add(v.author_id)
    if t.created_by:
        authors.add(t.created_by)
    return authors


def add_version(
    db: Session, sentence: Sentence, text: str, author_id: uuid.UUID | None, reason: str
) -> SentenceVersion:
    v = SentenceVersion(sentence_id=sentence.id, text=text, author_id=author_id, reason=reason)
    db.add(v)
    db.flush()
    sentence.current_version_id = v.id
    db.refresh(sentence, ["versions"])
    return v


def set_status(t: Target, status: str) -> None:
    t.status = status
    if isinstance(t, Pair):
        t.ses.status = status
        t.fra.status = status


def counted_reviews(db: Session, t: Target) -> list[Review]:
    ttype = "pair" if isinstance(t, Pair) else "sentence"
    return list(
        db.scalars(
            select(Review)
            .where(
                Review.target_type == ttype,
                Review.target_id == t.id,
                Review.target_revision == t.revision,
                Review.counted.is_(True),
                Review.canceled.is_(False),
                Review.effective.in_(("validate", "reject")),
            )
            .order_by(Review.created_at)
        )
    )


def evaluate(db: Session, t: Target, *, notify_author: bool = True) -> str:
    """Applique RG-01 à RG-03 sur les avis de la révision courante."""
    if t.status not in OPEN_STATES and t.status not in (ST_VALIDATED, ST_REJECTED):
        return t.status
    need = settings_store.get(db, "reviews_to_decide")
    max_reviews = settings_store.get(db, "reviews_max_before_arbitration")
    reviews = counted_reviews(db, t)
    v = sum(1 for r in reviews if r.effective == "validate")
    r = sum(1 for r in reviews if r.effective == "reject")
    previous = t.status
    if t.status == ST_ARBITRATION:
        return t.status  # RG-05 : seul le linguiste tranche
    if v >= need:
        new = ST_VALIDATED
    elif r >= need:
        new = ST_REJECTED
    elif v + r >= max_reviews:
        new = ST_ARBITRATION
    else:
        new = ST_IN_REVIEW
    if new == previous:
        return new
    _apply_decision(db, t, new, reviews, notify_author=notify_author)
    return new


def _apply_decision(
    db: Session, t: Target, new: str, reviews: list[Review], *, notify_author: bool, by_linguist: bool = False
):
    from . import gamification, reliability

    set_status(t, new)
    now = utcnow()
    total = len(reviews)
    if total:
        majority = max(
            sum(1 for r in reviews if r.effective == "validate"), sum(1 for r in reviews if r.effective == "reject")
        )
        t.agreement = round(majority / total, 3)
    if new == ST_VALIDATED:
        t.validated_at = now
        t.decided_at = now
        t.reject_reason = None
    elif new == ST_REJECTED:
        t.decided_at = now
        reasons = Counter(r.reason for r in reviews if r.effective == "reject" and r.reason)
        if not by_linguist:
            t.reject_reason = reasons.most_common(1)[0][0] if reasons else "other"
        t.validated_at = None
    elif new == ST_ARBITRATION:
        _open_arbitration(db, t)
    else:
        t.validated_at = None
        t.decided_at = None
    if isinstance(t, Pair):
        for s in (t.ses, t.fra):
            s.validated_at, s.decided_at, s.agreement = t.validated_at, t.decided_at, t.agreement
    db.flush()

    if new in (ST_VALIDATED, ST_REJECTED):
        if new == ST_VALIDATED and isinstance(t, Sentence) and t.lang == "ses":
            _mono_to_source(db, t)
        # Fiabilité : auteur et validateurs concernés (RG-06, RG-10)
        users = {t.created_by} | {r.reviewer_id for r in reviews}
        for uid in filter(None, users):
            reliability.recompute(db, uid)
        if t.created_by and notify_author:
            preview = (t.ses.current_text if isinstance(t, Pair) else t.current_text)[:60]
            if new == ST_VALIDATED:
                notifications.notify(
                    db,
                    t.created_by,
                    "validated",
                    "Contribution validée",
                    f"« {preview} » a été validée. Merci !",
                    target_id=t.id,
                )
            else:
                notifications.notify(
                    db,
                    t.created_by,
                    "rejected",
                    "Contribution non retenue",
                    f"« {preview} » : {t.reject_reason}",
                    target_id=t.id,
                    reason=t.reject_reason,
                )
        if t.created_by:
            gamification.check_badges(db, t.created_by)
            gamification.check_campaign_goals(db, t.created_by)


def _open_arbitration(db: Session, t: Target) -> None:
    ttype = "pair" if isinstance(t, Pair) else "sentence"
    exists = db.scalar(
        select(AuditItem.id).where(
            AuditItem.target_id == t.id, AuditItem.kind == "arbitration", AuditItem.status == "open"
        )
    )
    if not exists:
        db.add(AuditItem(kind="arbitration", target_type=ttype, target_id=t.id))


def _mono_to_source(db: Session, s: Sentence) -> None:
    """Une phrase sonray monolingue validée devient phrase source à traduire vers le français."""
    if s.in_pair or not settings_store.get(db, "mono_to_source"):
        return
    exists = db.scalar(select(SourceSentence.id).where(SourceSentence.mono_sentence_id == s.id))
    if exists:
        return
    db.add(
        SourceSentence(
            lang="ses",
            text=s.current_text,
            text_normalized=normalize(s.current_text, "ses"),
            domain=s.domain,
            origin="mono",
            license=s.license,
            mono_sentence_id=s.id,
            target_count=settings_store.get(db, "default_target_count"),
        )
    )


def submit_review(
    db: Session,
    reviewer: User,
    t: Target,
    *,
    review_id: uuid.UUID | None,
    decision: str,
    reason: str | None = None,
    comment: str | None = None,
    edits: dict[str, str] | None = None,
    perceived_variety: str | None = None,
    duration_ms: int | None = None,
) -> Review:
    """F-VAL-01 à F-VAL-06 ; § 11.6 pour les avis tardifs."""
    if decision not in ("validate", "correct", "reject", "dont_know"):
        raise ApiError(422, "invalid_decision")
    if t.created_by == reviewer.id or reviewer.id in version_authors(t):
        raise ApiError(403, "own_contribution", "Un validateur ne peut pas évaluer ses propres contributions.")
    ttype = "pair" if isinstance(t, Pair) else "sentence"
    already = db.scalar(
        select(Review).where(
            Review.target_type == ttype,
            Review.target_id == t.id,
            Review.reviewer_id == reviewer.id,
            Review.target_revision == t.revision,
            Review.canceled.is_(False),
        )
    )
    if already:
        return already
    if decision == "reject" and reason not in REJECT_REASONS:
        raise ApiError(422, "reason_required", "Le motif de rejet est obligatoire.")

    late = t.status not in (ST_IN_REVIEW,)  # déjà tranchée, en arbitrage ou exportée
    main_sentence = (t.ses if editable_sides(t)[0] == "ses" else t.fra) if isinstance(t, Pair) else t
    review = Review(
        id=review_id or uuid.uuid4(),
        target_type=ttype,
        target_id=t.id,
        target_version_id=main_sentence.current_version_id,
        target_revision=t.revision,
        reviewer_id=reviewer.id,
        decision=decision,
        effective=decision,
        reason=reason if decision == "reject" else None,
        comment=comment,
        perceived_variety=perceived_variety,
        duration_ms=duration_ms,
        counted=not late,
    )
    if perceived_variety:
        for s in target_sentences(t):
            if s.lang == "ses":
                s.perceived_varieties = [*(s.perceived_varieties or []), perceived_variety]

    if decision == "correct":
        allowed = editable_sides(t)
        edits = {k: v for k, v in (edits or {}).items() if k in allowed and v is not None}
        if not edits:
            raise ApiError(422, "edit_required", "Le texte corrigé est requis.")
        sentences = {s.lang: s for s in target_sentences(t)}
        before = " ".join(sentences[k].current_text for k in sorted(edits))
        after = " ".join(normalize(edits[k], k) for k in sorted(edits))
        dist = edit_ratio(before, after)
        review.edit_distance = round(dist, 4)
        if dist == 0:
            review.effective = "validate"
        elif late:
            review.effective = "validate" if dist < settings_store.get(db, "minor_edit_threshold") else "reset"
        else:
            last = None
            for lang, text in edits.items():
                s = sentences[lang]
                norm = normalize(text, lang)
                if norm != s.current_text:
                    last = add_version(db, s, norm, reviewer.id, "correction")
                    s.norm_key = norm_key(norm, lang)
                    duplicates.index_sentence(db, s)
            review.edited_version_id = last.id if last else None
            if dist < settings_store.get(db, "minor_edit_threshold"):
                review.effective = "validate"  # RG-01 : correction mineure = avis concordant
            else:
                review.effective = "reset"  # RG-04 : nouvelle version, repart en validation
    elif decision == "dont_know":
        review.effective = "dont_know"

    db.add(review)
    db.flush()

    if late:
        return review
    if review.effective == "reset":
        t.revision += 1
        set_status(t, ST_IN_REVIEW)
        db.flush()
    elif review.effective == "dont_know":
        set_status(t, ST_ARBITRATION)
        _open_arbitration(db, t)
        db.flush()
    else:
        evaluate(db, t)
    return review


def linguist_decide(
    db: Session,
    linguist: User,
    t: Target,
    decision: str,
    *,
    reason: str | None = None,
    edits: dict[str, str] | None = None,
) -> str:
    """RG-05 / RG-06 : décision définitive d'un linguiste (arbitrage ou audit)."""
    if decision not in ("validate", "reject"):
        raise ApiError(422, "invalid_decision")
    if t.status == ST_EXPORTED and decision == "reject":
        pass  # retrait signalé au prochain CHANGELOG
    for lang, text in (edits or {}).items():
        sentences = {s.lang: s for s in target_sentences(t)}
        if lang in sentences and text:
            norm = normalize(text, lang)
            if norm != sentences[lang].current_text:
                add_version(db, sentences[lang], norm, linguist.id, "arbitrage")
                sentences[lang].norm_key = norm_key(norm, lang)
                duplicates.index_sentence(db, sentences[lang])
    for s in target_sentences(t):
        s.linguist_reviewed = True
    t.linguist_reviewed = True
    reviews = counted_reviews(db, t)
    new = ST_VALIDATED if decision == "validate" else ST_REJECTED
    if new == ST_REJECTED:
        t.reject_reason = reason or "other"
    was_exported = t.status == ST_EXPORTED
    if new == ST_VALIDATED and was_exported:
        return t.status
    _apply_decision(db, t, new, reviews, notify_author=True, by_linguist=True)
    return new


def cancel_reviews_of(db: Session, user_id: uuid.UUID) -> int:
    """RG-13 : annule les avis d'un validateur suspendu ; les contributions repassent en validation."""
    reviews = list(db.scalars(select(Review).where(Review.reviewer_id == user_id, Review.canceled.is_(False))))
    touched: dict[tuple[str, uuid.UUID], None] = {}
    for r in reviews:
        r.canceled = True
        touched[(r.target_type, r.target_id)] = None
    db.flush()
    for ttype, tid in touched:
        t = db.get(Pair if ttype == "pair" else Sentence, tid)
        if t is None or t.status in (ST_EXPORTED, ST_ARBITRATION) or t.linguist_reviewed:
            continue
        if t.status in (ST_VALIDATED, ST_REJECTED):
            set_status(t, ST_IN_REVIEW)
            t.validated_at = None
            t.decided_at = None
        evaluate(db, t, notify_author=False)
    return len(reviews)
