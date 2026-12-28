"""Fiabilité des contributeurs (RG-10 à RG-13) et évaluation des phrases de contrôle."""

import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..constants import ST_AUTO_REJECTED, ST_REJECTED, VALIDATED_STATES
from ..models import ControlItem, ControlResult, Pair, Review, Sentence, User
from . import audit, notifications, settings_store
from .text import edit_ratio, normalize


def score_control(item: ControlItem, answer: str) -> tuple[float, bool]:
    """Compare une réponse aux réponses attendues avec la tolérance (distance d'édition relative)."""
    lang = "ses" if item.source.lang == "fra" else "fra"
    a = normalize(answer, lang).lower().rstrip(".!?… ")
    best = 0.0
    for expected in item.expected_answers or []:
        e = normalize(expected, lang).lower().rstrip(".!?… ")
        best = max(best, 1.0 - edit_ratio(a, e))
    return round(best, 4), best >= 1.0 - item.tolerance


def score_review_control(item: ControlItem, decision: str) -> tuple[float, bool]:
    effective = "validate" if decision in ("validate", "correct") else decision
    ok = effective == item.expected_decision
    return (1.0 if ok else 0.0), ok


def record_control(db: Session, user: User, item: ControlItem, answer: str, context: str = "task") -> ControlResult:
    if item.kind == "review":
        score, passed = score_review_control(item, answer)
    else:
        score, passed = score_control(item, answer)
    res = ControlResult(
        user_id=user.id, control_item_id=item.id, answer=answer, score=score, passed=passed, context=context
    )
    db.add(res)
    db.flush()
    return res


def _evaluations(db: Session, user_id: uuid.UUID, window: int) -> tuple[list[float], list[float]]:
    """Retourne (contrôles, accords) parmi les `window` dernières évaluations, par date."""
    events: list[tuple] = []
    for cr in db.scalars(
        select(ControlResult)
        .where(ControlResult.user_id == user_id)
        .order_by(ControlResult.created_at.desc())
        .limit(window)
    ):
        events.append((cr.created_at, "control", 1.0 if cr.passed else 0.0, 1))
    # Décisions finales sur ses propres contributions
    for model in (Pair, Sentence):
        q = select(model).where(model.created_by == user_id, model.decided_at.is_not(None))
        if model is Sentence:
            q = q.where(Sentence.in_pair.is_(False))
        for t in db.scalars(q.order_by(model.decided_at.desc()).limit(window)):
            if t.status in VALIDATED_STATES:
                events.append((t.decided_at, "agree", 1.0, 1))
            elif t.status == ST_REJECTED:
                weight = 2 if t.reject_reason == "machine_translation" else 1  # pénalité TA confirmée
                events.append((t.decided_at, "agree", 0.0, weight))
    # Accord des avis donnés avec la décision finale
    reviews = db.scalars(
        select(Review)
        .where(Review.reviewer_id == user_id, Review.canceled.is_(False), Review.effective.in_(("validate", "reject")))
        .order_by(Review.created_at.desc())
        .limit(window)
    )
    for r in reviews:
        t = db.get(Pair if r.target_type == "pair" else Sentence, r.target_id)
        if t is None or t.decided_at is None or t.revision != r.target_revision:
            continue
        final = "validate" if t.status in VALIDATED_STATES else ("reject" if t.status == ST_REJECTED else None)
        if final is None:
            continue
        events.append((r.created_at, "agree", 1.0 if r.effective == final else 0.0, 1))
    events.sort(key=lambda e: e[0], reverse=True)
    events = events[:window]
    controls = [v for _, k, v, w in events if k == "control" for _ in range(w)]
    agree = [v for _, k, v, w in events if k == "agree" for _ in range(w)]
    return controls, agree


def compute(db: Session, user_id: uuid.UUID) -> float | None:
    cfg = settings_store.get_all(db)
    controls, agree = _evaluations(db, user_id, cfg["reliability_window"])
    if not controls and not agree:
        return None
    if controls and agree:
        w = cfg["reliability_control_weight"]
        return round(w * (sum(controls) / len(controls)) + (1 - w) * (sum(agree) / len(agree)), 4)
    data = controls or agree
    return round(sum(data) / len(data), 4)


def validated_count(db: Session, user_id: uuid.UUID) -> int:
    pairs = db.scalar(
        select(func.count()).select_from(Pair).where(Pair.created_by == user_id, Pair.status.in_(VALIDATED_STATES))
    )
    monos = db.scalar(
        select(func.count())
        .select_from(Sentence)
        .where(Sentence.created_by == user_id, Sentence.in_pair.is_(False), Sentence.status.in_(VALIDATED_STATES))
    )
    return (pairs or 0) + (monos or 0)


def recompute(db: Session, user_id: uuid.UUID) -> float | None:
    """Recalcule le score et applique RG-11 (rôle validateur) et RG-12/13 (suspension)."""
    from . import workflow

    user = db.get(User, user_id)
    if user is None or user.status in ("deleted", "system"):
        return None
    score = compute(db, user_id)
    if score is None:
        return user.reliability
    user.reliability = score
    cfg = settings_store.get_all(db)
    roles = list(user.roles or [])
    if "validator" not in roles:
        if score >= cfg["validator_grant_score"] and validated_count(db, user_id) >= cfg["validator_min_validated"]:
            roles.append("validator")
            user.roles = roles
            audit.log(db, None, "role.auto_grant", f"user:{user.id}", role="validator", score=score)
            notifications.notify(
                db,
                user.id,
                "role",
                "Vous êtes validateur·rice !",
                "Merci pour la qualité de vos contributions : vous pouvez maintenant valider celles des autres.",
            )
            from . import gamification

            gamification.award(db, user.id, "validator")
    elif score < cfg["validator_revoke_score"] and "admin" not in roles and "linguist" not in roles:
        roles.remove("validator")
        user.roles = roles
        audit.log(db, None, "role.auto_revoke", f"user:{user.id}", role="validator", score=score)
        notifications.notify(
            db,
            user.id,
            "role",
            "Rôle validateur retiré",
            "Votre score de fiabilité est passé sous le seuil. Continuez à contribuer pour le retrouver.",
        )

    n_controls = db.scalar(select(func.count()).select_from(ControlResult).where(ControlResult.user_id == user_id)) or 0
    if user.status == "active" and score < cfg["suspend_score"] and n_controls >= cfg["suspend_min_controls"]:
        user.status = "suspended"
        user.suspended_reason = "low_reliability"
        audit.log(db, None, "user.auto_suspend", f"user:{user.id}", score=score)
        db.flush()
        workflow.cancel_reviews_of(db, user.id)
    db.flush()
    return score


def initial_score_from_entry_test(db: Session, user: User) -> float:
    results = list(
        db.scalars(select(ControlResult).where(ControlResult.user_id == user.id, ControlResult.context == "entry"))
    )
    if not results:
        return user.reliability
    return round(sum(1 for r in results if r.passed) / len(results), 4)


__all__ = ["ST_AUTO_REJECTED", "compute", "recompute", "record_control", "score_control", "validated_count"]
