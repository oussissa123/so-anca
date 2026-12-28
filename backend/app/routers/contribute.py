"""Tâches, contributions, avis, signalements, synchronisation hors-ligne (§ 3.2 à 3.4, § 11)."""

import uuid

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..constants import DOMAINS
from ..db import get_db
from ..deps import active_user, validator
from ..errors import ApiError
from ..ids import utcnow
from ..models import Assignment, ControlItem, DuplicateGroup, Report, SourceSentence, SyncReceipt, User
from ..schemas import (
    CheckIn,
    DuplicateCheckIn,
    ReportIn,
    ReviewIn,
    SkipIn,
    SplitIn,
    SyncIn,
    TextIn,
    TranslationIn,
)
from ..services import checks, contributions, distribution, duplicates, reliability, workflow
from ..services.text import split_sentences

router = APIRouter(tags=["contributions"])


@router.get("/tasks/translate")
def tasks_translate(
    dir: str = Query("fra-ses", pattern="^(fra-ses|ses-fra)$"),
    domain: str | None = None,
    n: int = Query(10, ge=1, le=50),
    campaign_id: uuid.UUID | None = None,
    user: User = Depends(active_user),
    db: Session = Depends(get_db),
):
    if domain and domain not in DOMAINS:
        raise ApiError(422, "invalid_domain")
    out = distribution.translate_batch(db, user, dir, domain or None, n, campaign_id)
    db.commit()
    return out


@router.get("/tasks/review")
def tasks_review(n: int = Query(10, ge=1, le=50), user: User = Depends(validator), db: Session = Depends(get_db)):
    out = distribution.review_batch(db, user, n)
    db.commit()
    return out


# --- Traitements unitaires (partagés par les points d'API directs et /sync) ---------------


def do_translation(db: Session, user: User, body: dict, cid: uuid.UUID) -> dict:
    data = TranslationIn.model_validate({**body, "id": str(cid)})
    return contributions.submit_translation(
        db,
        user,
        contribution_id=cid,
        task_id=data.task_id,
        text=data.text,
        source_sentence_id=data.source_sentence_id,
        typing_ms=data.typing_ms,
        created_at=data.created_at,
    )


def do_text(db: Session, user: User, body: dict, cid: uuid.UUID) -> dict:
    data = TextIn.model_validate({**body, "id": str(cid)})
    return contributions.submit_text(db, user, data.model_dump(mode="json"))


def do_skip(db: Session, user: User, body: dict, cid: uuid.UUID) -> dict:
    data = SkipIn.model_validate(body)
    a = db.get(Assignment, data.task_id)
    if a is None or a.user_id != user.id:
        raise ApiError(404, "task_not_found")
    if a.status == "reserved":
        a.status = "skipped"
    return {"status": "accepted", "id": str(cid)}


def do_review(db: Session, user: User, body: dict, cid: uuid.UUID) -> dict:
    if not user.has_role("validator", "linguist"):
        raise ApiError(403, "forbidden", "Rôle validateur requis.")
    data = ReviewIn.model_validate({**body, "id": str(cid)})
    a = db.get(Assignment, data.task_id)
    if a is None or a.user_id != user.id:
        raise ApiError(404, "task_not_found")
    if a.item_type == "review_control":
        item = db.get(ControlItem, a.item_id)
        a.status = "done"
        if item and data.decision != "dont_know":
            reliability.record_control(db, user, item, data.decision, context="review")
            reliability.recompute(db, user.id)
        return {"status": "accepted", "id": str(cid)}
    if a.item_type == "dup_group":
        if data.decision != "duplicates":
            raise ApiError(422, "invalid_decision")
        group = db.get(DuplicateGroup, a.item_id)
        if group is None:
            raise ApiError(404, "task_not_found")
        res = duplicates.resolve_group(db, user, group, data.keep or [])
        a.status = "done"
        out = {"status": "accepted", "id": str(cid), "group_status": res["status"]}
        if res["status"] != "resolved" or "kept" not in res:
            out["conflict"] = True  # groupe déjà départagé, fusionné ou dissous entre-temps
        return out
    if data.decision == "duplicates":
        raise ApiError(422, "invalid_decision")
    if a.item_type not in ("pair", "sentence"):
        raise ApiError(422, "not_a_review_task")
    t = workflow.load_target(db, a.item_type, a.item_id)
    review = workflow.submit_review(
        db,
        user,
        t,
        review_id=cid,
        decision=data.decision,
        reason=data.reason,
        comment=data.comment,
        edits=data.edits,
        perceived_variety=data.perceived_variety,
        duration_ms=data.duration_ms,
    )
    a.status = "done"
    out = {"status": "accepted", "id": str(cid), "target_status": t.status}
    if not review.counted:
        out["conflict"] = True  # § 11.6 : enregistré mais non compté
    return out


def do_report(db: Session, user: User, body: dict, cid: uuid.UUID) -> dict:
    data = ReportIn.model_validate(body)
    target_type, target_id = data.target_type, data.target_id
    if data.task_id:
        a = db.get(Assignment, data.task_id)
        if a is None or a.user_id != user.id:
            raise ApiError(404, "task_not_found")
        a.status = "reported"
        if a.item_type in ("source",):
            target_type, target_id = "source", a.item_id
        elif a.item_type in ("control", "entry", "review_control"):
            item = db.get(ControlItem, a.item_id)
            target_type, target_id = "source", item.source_sentence_id if item else a.item_id
        else:
            target_type, target_id = a.item_type, a.item_id
    if not target_type or not target_id:
        raise ApiError(422, "target_required")
    db.add(
        Report(
            id=cid,
            user_id=user.id,
            target_type=target_type,
            target_id=target_id,
            reason=data.reason,
            comment=data.comment,
        )
    )
    if target_type == "source":
        src = db.get(SourceSentence, target_id)
        if src:
            src.report_count += 1
            if src.report_count >= 3:
                src.active = False  # retrait automatique en attendant la modération
    return {"status": "accepted", "id": str(cid)}


HANDLERS = {"translation": do_translation, "text": do_text, "skip": do_skip, "review": do_review, "report": do_report}


def process(db: Session, user: User, kind: str, cid: uuid.UUID, body: dict) -> dict:
    """Idempotent (§ 11.4) : un UUID déjà reçu renvoie le statut enregistré."""
    receipt = db.get(SyncReceipt, cid)
    if receipt is not None:
        if receipt.user_id != user.id:
            return {"id": str(cid), "status": "conflict", "reason": "id_collision"}
        return {**receipt.result, "duplicate": True}
    try:
        with db.begin_nested():
            result = HANDLERS[kind](db, user, body, cid)
    except ApiError as e:
        if e.status >= 500:
            raise
        result = {
            "id": str(cid),
            "status": "rejected_auto" if e.code in ("daily_cap", "copy_ack_required", "empty") else "conflict",
            "reason": e.code,
            "detail": e.detail,
        }
        if e.code in ("account_suspended", "forbidden"):
            result["status"] = "conflict"
    except Exception as e:  # validation pydantic, etc.
        result = {"id": str(cid), "status": "conflict", "reason": "invalid_payload", "detail": str(e)[:300]}
    result.setdefault("id", str(cid))
    if not (result["status"] == "rejected_auto" and result.get("reason") == "daily_cap"):
        db.add(SyncReceipt(id=cid, user_id=user.id, kind=kind, status=result["status"], result=result))
    return result


@router.post("/contributions/translations")
def post_translation(body: TranslationIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    contributions.ensure_active(user)
    res = process(db, user, "translation", body.id, body.model_dump(mode="json"))
    db.commit()
    if res.get("reason") == "daily_cap":
        raise ApiError(429, "daily_cap", res.get("detail", ""))
    return res


@router.post("/contributions/texts")
def post_text(body: TextIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    res = process(db, user, "text", body.id, body.model_dump(mode="json"))
    db.commit()
    if res.get("status") == "conflict" or res.get("reason") in ("daily_cap", "copy_ack_required"):
        raise ApiError(
            422 if res.get("reason") != "daily_cap" else 429, res.get("reason") or "conflict", res.get("detail", "")
        )
    return res


@router.post("/contributions/skip")
def post_skip(body: SkipIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    res = process(db, user, "skip", body.id or uuid.uuid4(), body.model_dump(mode="json"))
    db.commit()
    return res


@router.post("/reviews")
def post_review(body: ReviewIn, user: User = Depends(validator), db: Session = Depends(get_db)):
    res = process(db, user, "review", body.id, body.model_dump(mode="json"))
    db.commit()
    if res.get("status") == "conflict" and res.get("reason") not in (None,):
        if res["reason"] == "own_contribution":
            raise ApiError(403, "own_contribution", res.get("detail", ""))
        if res["reason"] in (
            "reason_required",
            "edit_required",
            "invalid_decision",
            "invalid_payload",
            "keep_required",
        ):
            raise ApiError(422, res["reason"], res.get("detail", ""))
    return res


@router.post("/reports")
def post_report(body: ReportIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    res = process(db, user, "report", body.id or uuid.uuid4(), body.model_dump(mode="json"))
    db.commit()
    return res


@router.post("/sync")
def sync(body: SyncIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    """Envoi groupé hors-ligne par paquets de 50 (§ 11.3 à 11.6)."""
    results = [process(db, user, item.type, item.id, item.payload) for item in body.items]
    db.commit()
    return {"results": results, "server_time": utcnow().isoformat() + "Z"}


# --- Aide à la saisie ----------------------------------------------------------------------


@router.post("/tools/check")
def tool_check(body: CheckIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    """Vérifications en direct (F-CLA-02/03), identiques à celles appliquées à l'envoi."""
    res = checks.basic_checks(db, body.text, body.lang, source_text=body.source)
    out = {"normalized": res.normalized, "blocking": res.blocking, "warnings": res.warnings, "flags": res.flags}
    if body.source and not res.blocking:
        ses, fra = (res.normalized, body.source) if body.lang == "ses" else (body.source, res.normalized)
        if f := checks.length_ratio_flag(db, ses, fra):
            out["warnings"].append(f)
    return out


@router.post("/tools/duplicates")
def tool_duplicates(body: DuplicateCheckIn, user: User = Depends(active_user), db: Session = Depends(get_db)):
    """Avant l'envoi : textes proches déjà en base (validés ou non) et sort prévu de la contribution."""
    sides = {k: v for k, v in (("ses", body.ses), ("fra", body.fra)) if v and v.strip()}
    if body.task_id:
        a = db.get(Assignment, body.task_id)
        if a is None or a.user_id != user.id:
            raise ApiError(404, "task_not_found")
        if a.item_type != "source":
            # phrase de contrôle : rien à comparer, sans révéler sa nature
            return duplicates.assessment_view(duplicates.Assessment(*duplicates.thresholds(db)))
        src = db.get(SourceSentence, a.item_id)
        target = "ses" if src and src.lang == "fra" else "fra"
        sides = {k: v for k, v in sides.items() if k == target}
    exclude = {body.exclude_id} if body.exclude_id else set()
    return duplicates.assessment_view(duplicates.assess(db, sides, exclude=exclude))


@router.post("/tools/split")
def tool_split(body: SplitIn, user: User = Depends(active_user)):
    return {"sentences": split_sentences(body.text)}
