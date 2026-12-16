"""Configuration publique, textes légaux, glossaire, classements, campagnes (§ 10)."""

import uuid

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..constants import (
    AGE_RANGES,
    AUTHORSHIP,
    BADGES,
    DOMAIN_LABELS,
    DOMAINS,
    GENRES,
    REJECT_REASONS,
    REPORT_REASONS,
    VARIETIES,
)
from ..db import get_db
from ..deps import current_user
from ..errors import ApiError
from ..ids import iso, utcnow
from ..models import Campaign, CampaignMember, GlossaryEntry, LegalDocument, User
from ..schemas import JoinCampaignIn
from ..services import gamification, settings_store

router = APIRouter(tags=["public"])


@router.get("/health")
def health(db: Session = Depends(get_db)):
    db.execute(select(1))
    return {"status": "ok", "time": iso(utcnow())}


@router.get("/config")
def config(db: Session = Depends(get_db)):
    """Alphabet, paramètres, versions des textes légaux, version minimale de l'app (§ 11.1, § 12)."""
    cfg = settings_store.get_all(db)
    s = get_settings()
    return {
        "special_chars": cfg["special_chars"],
        "reference_alphabet": cfg["reference_alphabet"],
        "legal_versions": cfg["legal_versions"],
        "min_app_version": cfg["min_app_version"] or s.min_app_version,
        "maintenance_message": cfg["maintenance_message"],
        "limits": {
            "max_chars": cfg["max_chars"],
            "min_words": cfg["min_words"],
            "daily_cap": cfg["daily_cap"],
            "ratio_min": cfg["ratio_min"],
            "ratio_max": cfg["ratio_max"],
            "min_typing_ms": cfg["min_typing_ms_per_sentence"],
        },
        "batch_size": cfg["batch_size"],
        "reserve_batches": 5,
        "domains": [{"code": d, "label": DOMAIN_LABELS[d]} for d in DOMAINS],
        "varieties": VARIETIES,
        "genres": GENRES,
        "authorship": AUTHORSHIP,
        "age_ranges": AGE_RANGES,
        "reject_reasons": REJECT_REASONS,
        "report_reasons": REPORT_REASONS,
        "badges": BADGES,
        "support": {"whatsapp": s.support_whatsapp},
        "french_words": sorted(__import__("app.services.checks", fromlist=["FRENCH_WORDS"]).FRENCH_WORDS),
    }


@router.get("/legal/{doc_type}")
def legal(doc_type: str, lang: str = "fr", db: Session = Depends(get_db)):
    doc = db.scalar(
        select(LegalDocument)
        .where(LegalDocument.doc_type == doc_type, LegalDocument.lang == lang, LegalDocument.current.is_(True))
        .order_by(LegalDocument.created_at.desc())
    )
    if doc is None and lang != "fr":
        doc = db.scalar(
            select(LegalDocument)
            .where(LegalDocument.doc_type == doc_type, LegalDocument.lang == "fr", LegalDocument.current.is_(True))
            .order_by(LegalDocument.created_at.desc())
        )
    if doc is None:
        raise ApiError(404, "not_found")
    return {
        "doc_type": doc.doc_type,
        "version": doc.version,
        "lang": doc.lang,
        "title": doc.title,
        "body": doc.body,
        "requested_lang": lang,
    }


@router.get("/glossary")
def glossary(
    q: str = "",
    domain: str | None = None,
    limit: int = Query(50, le=200),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    query = select(GlossaryEntry)
    if q:
        like = f"%{q.lower()}%"
        query = query.where(
            or_(func.lower(GlossaryEntry.fra_term).like(like), func.lower(GlossaryEntry.ses_term).like(like))
        )
    if domain:
        query = query.where(GlossaryEntry.domain == domain)
    rows = db.scalars(query.order_by(GlossaryEntry.fra_term).limit(limit))
    return [{"id": str(g.id), "ses": g.ses_term, "fra": g.fra_term, "domain": g.domain, "note": g.note} for g in rows]


@router.get("/leaderboard")
def leaderboard(
    period: str = Query("week", pattern="^(week|all)$"),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    return gamification.leaderboard(db, period, me=user)


def campaign_view(db: Session, c: Campaign, user: User | None = None, full: bool = False) -> dict:
    out = {
        "id": str(c.id),
        "name": c.name,
        "description": c.description,
        "partner": c.partner,
        "partner_kind": c.partner_kind,
        "domain": c.domain,
        "goal": c.goal_count,
        "starts_at": iso(c.starts_at),
        "ends_at": iso(c.ends_at),
        "active": c.active,
    }
    prog = gamification.campaign_progress(db, c)
    out["progress"] = {k: prog[k] for k in ("members", "validated", "goal", "ratio", "goal_reached_at")}
    if full:
        out["groups"] = prog["groups"]
        out["top"] = prog["top"]
    if user is not None:
        m = db.scalar(
            select(CampaignMember).where(CampaignMember.campaign_id == c.id, CampaignMember.user_id == user.id)
        )
        out["joined"] = m is not None
        out["my_group"] = m.group_name if m else None
    return out


@router.get("/campaigns")
def campaigns(user: User = Depends(current_user), db: Session = Depends(get_db)):
    now = utcnow()
    rows = db.scalars(
        select(Campaign)
        .where(Campaign.active.is_(True), or_(Campaign.ends_at.is_(None), Campaign.ends_at >= now))
        .order_by(Campaign.starts_at.desc())
    )
    return [campaign_view(db, c, user) for c in rows]


@router.get("/campaigns/{campaign_id}")
def campaign_detail(campaign_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    c = db.get(Campaign, campaign_id)
    if c is None:
        raise ApiError(404, "not_found")
    return campaign_view(db, c, user, full=True)


@router.post("/campaigns/join")
def join_campaign(body: JoinCampaignIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """F-MOT-04 : adhésion par code de parrainage, avec groupe facultatif (classe, antenne…)."""
    c = db.scalar(
        select(Campaign).where(
            func.upper(Campaign.referral_code) == body.code.strip().upper(), Campaign.active.is_(True)
        )
    )
    if c is None:
        raise ApiError(404, "invalid_code", "Code de parrainage inconnu.")
    m = db.scalar(select(CampaignMember).where(CampaignMember.campaign_id == c.id, CampaignMember.user_id == user.id))
    if m is None:
        db.add(CampaignMember(campaign_id=c.id, user_id=user.id, group_name=(body.group_name or None)))
    elif body.group_name:
        m.group_name = body.group_name
    db.commit()
    return campaign_view(db, c, user, full=True)


@router.get("/credits")
def credits(db: Session = Depends(get_db)):
    """F-MOT-03 : pseudonymes des contributeurs qui acceptent d'être crédités."""
    rows = db.scalars(
        select(User.pseudonym).where(User.credit_opt_in.is_(True), User.status == "active").order_by(User.pseudonym)
    )
    return {"contributors": [p for p in rows if not p.startswith("tmp-")]}
