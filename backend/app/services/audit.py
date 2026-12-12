"""Journal d'audit des actions sensibles (F-BO-09) — sans données personnelles en clair (SEC-09)."""

import uuid

from sqlalchemy.orm import Session

from ..models import AuditLog


def log(db: Session, actor_id: uuid.UUID | None, action: str, target: str | None = None, **payload) -> None:
    clean = {k: (str(v) if isinstance(v, uuid.UUID) else v) for k, v in payload.items()}
    db.add(AuditLog(actor_id=actor_id, action=action, target=target, payload=clean))
