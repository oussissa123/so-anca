"""Motivation des bénévoles (F-MOT-01 à F-MOT-04) : statistiques, séries, badges, classements."""

import uuid
from collections import Counter, defaultdict
from datetime import date, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..constants import BADGES, DOMAINS, OPEN_STATES, ST_AUTO_REJECTED, ST_REJECTED, VALIDATED_STATES
from ..ids import iso, utcnow
from ..models import BadgeAward, Campaign, CampaignMember, ControlResult, Pair, Review, Sentence, User
from . import notifications

POINTS_VALIDATED = 10
POINTS_REVIEW = 2


def award(db: Session, user_id: uuid.UUID, code: str) -> bool:
    if code not in BADGES:
        return False
    exists = db.scalar(select(BadgeAward.id).where(BadgeAward.user_id == user_id, BadgeAward.badge_code == code))
    if exists:
        return False
    db.add(BadgeAward(user_id=user_id, badge_code=code))
    db.flush()
    b = BADGES[code]
    notifications.notify(db, user_id, "badge", f"Nouveau badge : {b['label']}", b["desc"], badge=code)
    return True


def _contributions(db: Session, user_id: uuid.UUID):
    pairs = list(db.scalars(select(Pair).where(Pair.created_by == user_id)))
    monos = list(db.scalars(select(Sentence).where(Sentence.created_by == user_id, Sentence.in_pair.is_(False))))
    return pairs, monos


def active_days(db: Session, user_id: uuid.UUID) -> set[date]:
    days: set[date] = set()
    for model in (Pair, Sentence):
        q = select(model.created_at).where(model.created_by == user_id)
        days |= {d.date() for (d,) in db.execute(q)}
    days |= {d.date() for (d,) in db.execute(select(Review.created_at).where(Review.reviewer_id == user_id))}
    return days


def streak(days: set[date], today: date | None = None) -> int:
    today = today or utcnow().date()
    cur = today if today in days else today - timedelta(days=1)
    n = 0
    while cur in days:
        n += 1
        cur -= timedelta(days=1)
    return n


def best_streak(days: set[date]) -> int:
    best = run = 0
    prev = None
    for d in sorted(days):
        run = run + 1 if prev and d - prev == timedelta(days=1) else 1
        best = max(best, run)
        prev = d
    return best


def total_validated(db: Session) -> int:
    pairs = db.scalar(select(func.count()).select_from(Pair).where(Pair.status.in_(VALIDATED_STATES))) or 0
    monos = (
        db.scalar(
            select(func.count())
            .select_from(Sentence)
            .where(Sentence.in_pair.is_(False), Sentence.status.in_(VALIDATED_STATES))
        )
        or 0
    )
    return pairs + monos


def user_stats(db: Session, user: User) -> dict:
    pairs, monos = _contributions(db, user.id)
    items = pairs + monos
    by_status = Counter(i.status for i in items)
    validated = sum(by_status[s] for s in VALIDATED_STATES)
    rejected = by_status[ST_REJECTED] + by_status[ST_AUTO_REJECTED]
    pending = sum(by_status[s] for s in OPEN_STATES)
    reasons = Counter(i.reject_reason for i in items if i.status in (ST_REJECTED, ST_AUTO_REJECTED) and i.reject_reason)
    by_domain = Counter(i.domain or "autre" for i in items if i.status in VALIDATED_STATES)
    reviews = (
        db.scalar(
            select(func.count()).select_from(Review).where(Review.reviewer_id == user.id, Review.canceled.is_(False))
        )
        or 0
    )
    controls = db.scalar(select(func.count()).select_from(ControlResult).where(ControlResult.user_id == user.id)) or 0
    total = total_validated(db)
    days = active_days(db, user.id)
    today = utcnow().date()
    week_start = today - timedelta(days=today.weekday())
    last7 = [(today - timedelta(days=i)) for i in range(6, -1, -1)]
    per_day = Counter(i.created_at.date() for i in items if i.created_at.date() >= last7[0])
    today_count = per_day.get(today, 0)
    badges = {b.badge_code: b.awarded_at for b in db.scalars(select(BadgeAward).where(BadgeAward.user_id == user.id))}
    return {
        "sent": len(items),
        "pending": pending,
        "validated": validated,
        "rejected": rejected,
        "rejected_reasons": dict(reasons),
        "pairs": len(pairs),
        "mono": len(monos),
        "reviews": reviews,
        "controls": controls,
        "reliability": round(user.reliability, 3),
        "corpus_share": round(validated / total, 5) if total else 0.0,
        "corpus_total": total,
        "streak": streak(days, today),
        "best_streak": best_streak(days),
        "active_days": len(days),
        "today": today_count,
        "this_week": sum(1 for i in items if i.created_at.date() >= week_start),
        "last7": [{"date": d.isoformat(), "count": per_day.get(d, 0)} for d in last7],
        "by_domain": dict(by_domain),
        "points": validated * POINTS_VALIDATED + reviews * POINTS_REVIEW,
        "badges": [
            {"code": code, **meta, "awarded_at": iso(badges.get(code)), "earned": code in badges}
            for code, meta in BADGES.items()
        ],
    }


def check_badges(db: Session, user_id: uuid.UUID) -> list[str]:
    user = db.get(User, user_id)
    if user is None:
        return []
    pairs, monos = _contributions(db, user_id)
    validated = [i for i in pairs + monos if i.status in VALIDATED_STATES]
    n = len(validated)
    earned = []
    for threshold, code in [
        (1, "first_step"),
        (10, "vol_10"),
        (50, "vol_50"),
        (100, "vol_100"),
        (500, "vol_500"),
        (1000, "vol_1000"),
    ]:
        if n >= threshold and award(db, user_id, code):
            earned.append(code)
    by_domain = Counter(i.domain for i in validated if i.domain)
    for d in DOMAINS:
        if by_domain.get(d, 0) >= 50 and award(db, user_id, f"domain_{d}"):
            earned.append(f"domain_{d}")
    controls = db.scalar(select(func.count()).select_from(ControlResult).where(ControlResult.user_id == user_id)) or 0
    if controls >= 30 and user.reliability >= 0.9 and award(db, user_id, "reliable"):
        earned.append("reliable")
    reviews = (
        db.scalar(
            select(func.count()).select_from(Review).where(Review.reviewer_id == user_id, Review.canceled.is_(False))
        )
        or 0
    )
    if reviews >= 100 and award(db, user_id, "reviewer_100"):
        earned.append("reviewer_100")
    s = streak(active_days(db, user_id))
    for threshold, code in [(7, "streak_7"), (30, "streak_30")]:
        if s >= threshold and award(db, user_id, code):
            earned.append(code)
    if "validator" in (user.roles or []) and award(db, user_id, "validator"):
        earned.append("validator")
    return earned


def _points_by_user(
    db: Session, since: datetime | None, until: datetime | None = None, users: set | None = None
) -> dict:
    pts: dict[uuid.UUID, dict] = defaultdict(lambda: {"validated": 0, "reviews": 0})
    for model in (Pair, Sentence):
        q = select(model.created_by, func.count()).where(
            model.status.in_(VALIDATED_STATES), model.created_by.is_not(None)
        )
        if model is Sentence:
            q = q.where(Sentence.in_pair.is_(False))
        if since:
            q = q.where(model.validated_at >= since)
        if until:
            q = q.where(model.validated_at < until)
        for uid, c in db.execute(q.group_by(model.created_by)):
            pts[uid]["validated"] += c
    q = select(Review.reviewer_id, func.count()).where(Review.canceled.is_(False), Review.counted.is_(True))
    if since:
        q = q.where(Review.created_at >= since)
    if until:
        q = q.where(Review.created_at < until)
    for uid, c in db.execute(q.group_by(Review.reviewer_id)):
        pts[uid]["reviews"] += c
    if users is not None:
        pts = {k: v for k, v in pts.items() if k in users}
    return pts


def leaderboard(db: Session, period: str = "week", limit: int = 50, me: User | None = None) -> dict:
    now = utcnow()
    since = None
    if period == "week":
        start = (now - timedelta(days=now.weekday())).replace(hour=0, minute=0, second=0, microsecond=0)
        since = start
    pts = _points_by_user(db, since)
    users = {u.id: u for u in db.scalars(select(User).where(User.id.in_(list(pts.keys()))))} if pts else {}
    rows = []
    for uid, p in pts.items():
        u = users.get(uid)
        if u is None or u.status in ("deleted", "system"):
            continue
        rows.append(
            {
                "user_id": str(uid),
                "pseudonym": u.pseudonym,
                "validated": p["validated"],
                "reviews": p["reviews"],
                "points": p["validated"] * POINTS_VALIDATED + p["reviews"] * POINTS_REVIEW,
            }
        )
    rows.sort(key=lambda r: (-r["points"], r["pseudonym"]))
    for i, r in enumerate(rows, 1):
        r["rank"] = i
    mine = next((r for r in rows if me and r["user_id"] == str(me.id)), None)
    for r in rows:
        r.pop("user_id")
    if mine:
        mine = {k: v for k, v in mine.items() if k != "user_id"}
    return {"period": period, "since": iso(since), "rows": rows[:limit], "me": mine}


def campaign_progress(db: Session, c: Campaign) -> dict:
    members = list(db.scalars(select(CampaignMember).where(CampaignMember.campaign_id == c.id)))
    ids = {m.user_id for m in members}
    pts = _points_by_user(db, c.starts_at, c.ends_at, ids) if ids else {}
    tagged = 0
    for model in (Pair,):
        tagged = (
            db.scalar(
                select(func.count())
                .select_from(model)
                .where(model.campaign_id == c.id, model.status.in_(VALIDATED_STATES))
            )
            or 0
        )
    member_validated = sum(p["validated"] for p in pts.values())
    progress = max(tagged, member_validated)
    groups: dict[str, dict] = defaultdict(lambda: {"members": 0, "validated": 0, "reviews": 0})
    for m in members:
        g = m.group_name or "—"
        groups[g]["members"] += 1
        p = pts.get(m.user_id, {"validated": 0, "reviews": 0})
        groups[g]["validated"] += p["validated"]
        groups[g]["reviews"] += p["reviews"]
    group_rows = sorted(
        (
            {"group": g, **v, "points": v["validated"] * POINTS_VALIDATED + v["reviews"] * POINTS_REVIEW}
            for g, v in groups.items()
        ),
        key=lambda r: -r["points"],
    )
    for i, r in enumerate(group_rows, 1):
        r["rank"] = i
    users = {u.id: u.pseudonym for u in db.scalars(select(User).where(User.id.in_(list(ids))))} if ids else {}
    top = sorted(
        (
            {
                "pseudonym": users.get(uid, "?"),
                "validated": p["validated"],
                "points": p["validated"] * POINTS_VALIDATED + p["reviews"] * POINTS_REVIEW,
            }
            for uid, p in pts.items()
        ),
        key=lambda r: -r["points"],
    )[:20]
    return {
        "members": len(members),
        "validated": progress,
        "goal": c.goal_count,
        "ratio": round(min(1.0, progress / c.goal_count), 4) if c.goal_count else 0,
        "groups": group_rows,
        "top": top,
        "goal_reached_at": iso(c.goal_reached_at),
    }


def check_campaign_goals(db: Session, user_id: uuid.UUID) -> None:
    now = utcnow()
    q = (
        select(Campaign)
        .join(CampaignMember, CampaignMember.campaign_id == Campaign.id)
        .where(CampaignMember.user_id == user_id, Campaign.active.is_(True), Campaign.goal_reached_at.is_(None))
    )
    for c in db.scalars(q):
        if c.ends_at and c.ends_at < now:
            continue
        prog = campaign_progress(db, c)
        if prog["validated"] >= c.goal_count:
            c.goal_reached_at = now
            for m in db.scalars(select(CampaignMember).where(CampaignMember.campaign_id == c.id)):
                notifications.notify(
                    db,
                    m.user_id,
                    "goal",
                    "Objectif collectif atteint !",
                    f"La campagne « {c.name} » a atteint son objectif de {c.goal_count} contributions validées.",
                    campaign_id=c.id,
                )
