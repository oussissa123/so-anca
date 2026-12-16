"""Tableaux de bord back-office (F-BO-05) et échantillonnage d'audit (F-BO-04)."""

import random
import time
from collections import Counter, defaultdict
from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..constants import DOMAINS, ST_ARBITRATION, ST_AUTO_REJECTED, ST_IN_REVIEW, ST_REJECTED, TARGETS, VALIDATED_STATES
from ..ids import utcnow
from ..models import AuditItem, ModerationFlag, Pair, Report, Review, Sentence, User
from . import settings_store

_CACHE: dict[str, tuple[float, dict]] = {}
CACHE_SECONDS = 300  # données à jour en moins d'1 h (critère 13.2-6)


def clear_cache() -> None:
    _CACHE.clear()


def overview(db: Session, days: int = 30) -> dict:
    key = f"overview:{days}"
    hit = _CACHE.get(key)
    if hit and time.time() - hit[0] < CACHE_SECONDS:
        return hit[1]
    data = _compute(db, days)
    _CACHE[key] = (time.time(), data)
    return data


def _compute(db: Session, days: int) -> dict:
    now = utcnow()
    start = (now - timedelta(days=days - 1)).replace(hour=0, minute=0, second=0, microsecond=0)
    labels = [(start + timedelta(days=i)).date().isoformat() for i in range(days)]
    series: dict[str, Counter] = defaultdict(Counter)
    for created, kind in db.execute(select(Pair.created_at, Pair.source_kind).where(Pair.created_at >= start)):
        series[
            {"guided_translation": "translations", "free_text": "free_pairs", "import": "imports"}.get(
                kind, "translations"
            )
        ][created.date().isoformat()] += 1
    for created, kind in db.execute(
        select(Sentence.created_at, Sentence.source_kind).where(
            Sentence.created_at >= start, Sentence.in_pair.is_(False), Sentence.lang == "ses"
        )
    ):
        series["imports" if kind == "import" else "mono"][created.date().isoformat()] += 1
    for (created,) in db.execute(select(Review.created_at).where(Review.created_at >= start)):
        series["reviews"][created.date().isoformat()] += 1
    validated_series = Counter()
    for model in (Pair, Sentence):
        q = select(model.validated_at).where(model.validated_at >= start)
        if model is Sentence:
            q = q.where(Sentence.in_pair.is_(False))
        for (v,) in db.execute(q):
            validated_series[v.date().isoformat()] += 1

    pairs_validated = db.scalar(select(func.count()).select_from(Pair).where(Pair.status.in_(VALIDATED_STATES))) or 0
    mono_validated = (
        db.scalar(
            select(func.count(func.distinct(Sentence.norm_key))).where(
                Sentence.lang == "ses", Sentence.status.in_(VALIDATED_STATES)
            )
        )
        or 0
    )

    decided = list(
        db.execute(
            select(Pair.agreement, Pair.status).where(Pair.agreement.is_not(None), Pair.import_batch_id.is_(None))
        )
    )
    decided += list(
        db.execute(
            select(Sentence.agreement, Sentence.status).where(
                Sentence.agreement.is_not(None), Sentence.in_pair.is_(False), Sentence.import_batch_id.is_(None)
            )
        )
    )
    agreement = round(sum(1 for a, _ in decided if a >= 0.999) / len(decided), 4) if decided else None
    n_val = sum(1 for _, s in decided if s in VALIDATED_STATES)
    n_rej = sum(1 for _, s in decided if s == ST_REJECTED)
    auto_rej = (db.scalar(select(func.count()).select_from(Pair).where(Pair.status == ST_AUTO_REJECTED)) or 0) + (
        db.scalar(
            select(func.count())
            .select_from(Sentence)
            .where(Sentence.status == ST_AUTO_REJECTED, Sentence.in_pair.is_(False))
        )
        or 0
    )
    total_contrib = (db.scalar(select(func.count()).select_from(Pair).where(Pair.import_batch_id.is_(None))) or 0) + (
        db.scalar(
            select(func.count())
            .select_from(Sentence)
            .where(Sentence.in_pair.is_(False), Sentence.import_batch_id.is_(None))
        )
        or 0
    )
    reasons = Counter()
    for model in (Pair, Sentence):
        for (r,) in db.execute(
            select(model.reject_reason).where(
                model.status.in_((ST_REJECTED, ST_AUTO_REJECTED)), model.reject_reason.is_not(None)
            )
        ):
            reasons[r] += 1

    coverage = {d: 0 for d in DOMAINS}
    for d, c in db.execute(
        select(Pair.domain, func.count()).where(Pair.status.in_(VALIDATED_STATES)).group_by(Pair.domain)
    ):
        coverage[d or "none"] = coverage.get(d or "none", 0) + c
    mono_cov = {d: 0 for d in DOMAINS}
    for d, c in db.execute(
        select(Sentence.domain, func.count())
        .where(Sentence.status.in_(VALIDATED_STATES), Sentence.lang == "ses", Sentence.in_pair.is_(False))
        .group_by(Sentence.domain)
    ):
        mono_cov[d or "none"] = mono_cov.get(d or "none", 0) + c

    ses_validated = list(
        db.execute(
            select(Sentence.variety, Sentence.perceived_varieties).where(
                Sentence.lang == "ses", Sentence.status.in_(VALIDATED_STATES)
            )
        )
    )
    non_gao = 0
    for variety, perceived in ses_validated:
        perceived = [p for p in (perceived or []) if p]
        effective = Counter(perceived).most_common(1)[0][0] if perceived else (variety or "gao")
        if effective != "gao":
            non_gao += 1
    non_gao_share = round(non_gao / len(ses_validated), 4) if ses_validated else 0.0

    # Contributeurs actifs (30 derniers jours) et rétention par cohorte hebdomadaire
    active_since = now - timedelta(days=30)
    activity: dict = defaultdict(set)
    for model, col in ((Pair, Pair.created_by), (Sentence, Sentence.created_by)):
        for uid, created in db.execute(
            select(col, model.created_at).where(col.is_not(None), model.created_at >= now - timedelta(days=90))
        ):
            activity[uid].add(created.date())
    for uid, created in db.execute(
        select(Review.reviewer_id, Review.created_at).where(Review.created_at >= now - timedelta(days=90))
    ):
        activity[uid].add(created.date())
    active_30 = sum(1 for days_ in activity.values() if any(d >= active_since.date() for d in days_))
    active_7 = sum(1 for days_ in activity.values() if any(d >= (now - timedelta(days=7)).date() for d in days_))
    dau = Counter()
    for days_ in activity.values():
        for d in days_:
            if d >= start.date():
                dau[d.isoformat()] += 1
    cohorts = []
    users = list(
        db.execute(
            select(User.id, User.created_at).where(
                User.created_at >= now - timedelta(weeks=8), User.status != "deleted"
            )
        )
    )
    for w in range(8, 0, -1):
        c_start = (now - timedelta(weeks=w)).date()
        c_end = c_start + timedelta(days=7)
        members = [uid for uid, created in users if c_start <= created.date() < c_end]
        if not members:
            cohorts.append({"week": c_start.isoformat(), "size": 0, "d7": None, "d30": None})
            continue
        d7 = sum(1 for uid in members if any(d >= c_start + timedelta(days=7) for d in activity.get(uid, ())))
        d30 = sum(1 for uid in members if any(d >= c_start + timedelta(days=30) for d in activity.get(uid, ())))
        elapsed = (now.date() - c_start).days
        cohorts.append(
            {
                "week": c_start.isoformat(),
                "size": len(members),
                "d7": round(d7 / len(members), 3) if elapsed >= 7 else None,
                "d30": round(d30 / len(members), 3) if elapsed >= 30 else None,  # pas encore mesurable
            }
        )

    queues = {
        "in_review": (db.scalar(select(func.count()).select_from(Pair).where(Pair.status == ST_IN_REVIEW)) or 0)
        + (
            db.scalar(
                select(func.count())
                .select_from(Sentence)
                .where(Sentence.status == ST_IN_REVIEW, Sentence.in_pair.is_(False))
            )
            or 0
        ),
        "arbitration": (db.scalar(select(func.count()).select_from(Pair).where(Pair.status == ST_ARBITRATION)) or 0)
        + (
            db.scalar(
                select(func.count())
                .select_from(Sentence)
                .where(Sentence.status == ST_ARBITRATION, Sentence.in_pair.is_(False))
            )
            or 0
        ),
        "audit_open": db.scalar(select(func.count()).select_from(AuditItem).where(AuditItem.status == "open")) or 0,
        "reports_open": db.scalar(select(func.count()).select_from(Report).where(Report.status == "open")) or 0,
        "flags_open": db.scalar(select(func.count()).select_from(ModerationFlag).where(ModerationFlag.status == "open"))
        or 0,
    }
    users_total = db.scalar(select(func.count()).select_from(User).where(User.status != "deleted")) or 0
    validators = sum(
        1 for (roles,) in db.execute(select(User.roles).where(User.status == "active")) if "validator" in (roles or [])
    )
    return {
        "generated_at": now.isoformat() + "Z",
        "targets": TARGETS,
        "progress": {
            "pairs_validated": pairs_validated,
            "mono_validated": mono_validated,
            "active_contributors_30d": active_30,
            "active_contributors_7d": active_7,
            "agreement": agreement,
        },
        "volumes": {
            "labels": labels,
            "series": {
                k: [series[k].get(d, 0) for d in labels]
                for k in ("translations", "free_pairs", "mono", "reviews", "imports")
            },
            "validated": [validated_series.get(d, 0) for d in labels],
            "dau": [dau.get(d, 0) for d in labels],
        },
        "quality": {
            "agreement": agreement,
            "rejection_rate": round(n_rej / (n_val + n_rej), 4) if (n_val + n_rej) else None,
            "auto_rejection_rate": round(auto_rej / total_contrib, 4) if total_contrib else None,
            "reject_reasons": dict(reasons),
        },
        "coverage": {"pairs": coverage, "mono": mono_cov},
        "non_gao_share": non_gao_share,
        "retention": cohorts,
        "queues": queues,
        "users": {"total": users_total, "validators": validators},
    }


def weekly_audit_sample(db: Session) -> int:
    """Échantillon aléatoire de 5 % des éléments validés la semaine écoulée."""
    now = utcnow()
    week = f"{now.isocalendar().year}-W{now.isocalendar().week:02d}"
    if db.scalar(select(AuditItem.id).where(AuditItem.kind == "sample", AuditItem.week == week).limit(1)):
        return 0
    since = now - timedelta(days=7)
    rate = settings_store.get(db, "audit_sample_rate")
    candidates = [
        ("pair", pid)
        for (pid,) in db.execute(select(Pair.id).where(Pair.validated_at >= since, Pair.status.in_(VALIDATED_STATES)))
    ]
    candidates += [
        ("sentence", sid)
        for (sid,) in db.execute(
            select(Sentence.id).where(
                Sentence.validated_at >= since, Sentence.in_pair.is_(False), Sentence.status.in_(VALIDATED_STATES)
            )
        )
    ]
    if not candidates:
        return 0
    k = max(1, round(len(candidates) * rate))
    for ttype, tid in random.sample(candidates, min(k, len(candidates))):
        db.add(AuditItem(kind="sample", target_type=ttype, target_id=tid, week=week))
    db.flush()
    return k
