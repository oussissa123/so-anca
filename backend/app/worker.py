"""Tâches de fond Celery (contrôles, imports, exports, scores, statistiques)."""

import uuid

from celery import Celery
from celery.schedules import crontab

from .config import get_settings
from .db import SessionLocal

settings = get_settings()
celery_app = Celery("gsf", broker=settings.redis_url, backend=settings.redis_url)
celery_app.conf.update(
    task_always_eager=settings.celery_eager,
    task_eager_propagates=True,
    timezone="UTC",
    beat_schedule={
        "expire-assignments": {"task": "gsf.expire_assignments", "schedule": crontab(minute=0)},
        "weekly-audit-sample": {
            "task": "gsf.weekly_audit_sample",
            "schedule": crontab(hour=2, minute=0, day_of_week=1),
        },
        "recompute-all": {"task": "gsf.recompute_all", "schedule": crontab(hour=3, minute=0)},
        "refresh-dashboard": {"task": "gsf.refresh_dashboard", "schedule": crontab(minute="*/15")},
    },
)


def _session():
    return SessionLocal()


@celery_app.task(name="gsf.run_import")
def run_import(batch_id: str) -> dict:
    from .models import ImportBatch
    from .services import importer

    db = _session()
    try:
        batch = db.get(ImportBatch, uuid.UUID(batch_id))
        try:
            importer.run(db, batch)
            db.commit()
        except Exception as exc:  # pragma: no cover
            db.rollback()
            batch = db.get(ImportBatch, uuid.UUID(batch_id))
            batch.status = "failed"
            batch.errors = [{"line": 0, "error": str(exc)[:300]}]
            db.commit()
        return {"status": batch.status, "imported": batch.imported_count}
    finally:
        db.close()


@celery_app.task(name="gsf.run_export")
def run_export(export_id: str) -> dict:
    from .models import Export
    from .services import exporter

    db = _session()
    try:
        export = db.get(Export, uuid.UUID(export_id))
        try:
            exporter.build(db, export)
            db.commit()
        except Exception as exc:  # pragma: no cover
            db.rollback()
            export = db.get(Export, uuid.UUID(export_id))
            export.status = "failed"
            export.notes = (export.notes or "") + f"\nErreur : {exc}"
            db.commit()
        return {"status": export.status, "version": export.version}
    finally:
        db.close()


@celery_app.task(name="gsf.recompute_reliability")
def recompute_reliability(user_id: str) -> float | None:
    from .services import reliability

    db = _session()
    try:
        score = reliability.recompute(db, uuid.UUID(user_id))
        db.commit()
        return score
    finally:
        db.close()


@celery_app.task(name="gsf.recompute_all")
def recompute_all() -> int:
    from sqlalchemy import select

    from .models import User
    from .services import gamification, reliability

    db = _session()
    try:
        n = 0
        for (uid,) in db.execute(select(User.id).where(User.status == "active")):
            reliability.recompute(db, uid)
            gamification.check_badges(db, uid)
            n += 1
        db.commit()
        return n
    finally:
        db.close()


@celery_app.task(name="gsf.expire_assignments")
def expire_assignments() -> int:
    from .services import distribution

    db = _session()
    try:
        n = distribution.expire_assignments(db)
        db.commit()
        return n
    finally:
        db.close()


@celery_app.task(name="gsf.weekly_audit_sample")
def weekly_audit_sample() -> int:
    from .services import dashboard

    db = _session()
    try:
        n = dashboard.weekly_audit_sample(db)
        db.commit()
        return n
    finally:
        db.close()


@celery_app.task(name="gsf.refresh_dashboard")
def refresh_dashboard() -> bool:
    from .services import dashboard

    db = _session()
    try:
        dashboard.clear_cache()
        dashboard.overview(db)
        return True
    finally:
        db.close()


def dispatch(task, *args) -> None:
    """Envoie une tâche (en ligne si GSF_CELERY_EAGER=1)."""
    if settings.celery_eager:
        task.apply(args=args)
    else:  # pragma: no cover
        task.delay(*args)
