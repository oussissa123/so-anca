"""Notifications (F-MOT-06) : enregistrées en base + push FCM si configuré."""

import json
import logging
import uuid

from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import Device, Notification, User

log = logging.getLogger("gsf.notifications")

KINDS = {"validated", "rejected", "badge", "campaign", "goal", "role", "account"}


def notify(db: Session, user_id: uuid.UUID, kind: str, title: str, body: str, **data) -> Notification | None:
    user = db.get(User, user_id)
    if user is None or user.status in ("deleted", "system"):
        return None
    prefs = user.notify_prefs or {}
    if prefs.get(kind) is False:
        return None
    n = Notification(user_id=user_id, kind=kind, title=title, body=body, data={k: str(v) for k, v in data.items()})
    db.add(n)
    _push(db, user_id, title, body, n.data)
    return n


def _push(db: Session, user_id: uuid.UUID, title: str, body: str, data: dict) -> None:
    tokens = [d.fcm_token for d in db.query(Device).filter(Device.user_id == user_id, Device.fcm_token.is_not(None))]
    if not tokens:
        return
    creds = get_settings().fcm_credentials_file
    if not creds:
        log.info("push (simulé) vers %d appareil(s) : %s", len(tokens), title)
        return
    try:  # pragma: no cover - dépend d'un compte Firebase
        from google.auth.transport.requests import AuthorizedSession  # type: ignore
        from google.oauth2 import service_account  # type: ignore

        sa = service_account.Credentials.from_service_account_file(
            creds, scopes=["https://www.googleapis.com/auth/firebase.messaging"]
        )
        with open(creds) as fh:
            project = json.load(fh)["project_id"]
        session = AuthorizedSession(sa)
        for token in tokens:
            session.post(
                f"https://fcm.googleapis.com/v1/projects/{project}/messages:send",
                json={"message": {"token": token, "notification": {"title": title, "body": body}, "data": data}},
                timeout=5,
            )
    except Exception as exc:  # pragma: no cover
        log.warning("échec FCM : %s", exc)
