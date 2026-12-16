"""Dépendances FastAPI : utilisateur courant et contrôle d'accès par rôle (SEC-04)."""

import uuid
from collections.abc import Callable

import jwt
from fastapi import Depends, Request
from sqlalchemy.orm import Session

from .config import get_settings
from .db import get_db
from .errors import ApiError
from .ids import utcnow
from .models import User
from .security import decode_access_token


def _token(request: Request) -> str:
    auth = request.headers.get("authorization", "")
    if not auth.lower().startswith("bearer "):
        raise ApiError(401, "unauthorized", "Authentification requise.")
    return auth[7:].strip()


def _load(request: Request, db: Session, scope: str | None = None) -> User:
    try:
        payload = decode_access_token(_token(request))
    except jwt.ExpiredSignatureError:
        raise ApiError(401, "token_expired", "Jeton expiré.") from None
    except jwt.PyJWTError:
        raise ApiError(401, "invalid_token", "Jeton invalide.") from None
    if scope and payload.get("scope") != scope:
        raise ApiError(403, "wrong_scope", "Jeton non valable pour cette interface.")
    user = db.get(User, uuid.UUID(payload["sub"]))
    if user is None or user.status == "deleted":
        raise ApiError(401, "unknown_user")
    request.state.scope = payload.get("scope")
    return user


def current_user(request: Request, db: Session = Depends(get_db)) -> User:
    user = _load(request, db)
    now = utcnow()
    if user.last_active_at is None or (now - user.last_active_at).total_seconds() > 300:
        user.last_active_at = now
        db.commit()
    return user


def active_user(user: User = Depends(current_user)) -> User:
    if user.status != "active":
        raise ApiError(403, "account_suspended", "Compte suspendu en attente de revue humaine.")
    return user


def validator(user: User = Depends(active_user)) -> User:
    if not user.has_role("validator", "linguist"):
        raise ApiError(403, "forbidden", "Rôle validateur requis.")
    return user


def backoffice(*roles: str) -> Callable:
    """Exige un jeton back-office (mot de passe + TOTP) et l'un des rôles donnés (admin passe toujours)."""

    def dep(request: Request, db: Session = Depends(get_db)) -> User:
        allow = get_settings().backoffice_ip_allowlist
        if allow:
            ip = request.client.host if request.client else ""
            if ip not in {x.strip() for x in allow.split(",")}:
                raise ApiError(403, "ip_not_allowed")
        user = _load(request, db, scope="backoffice")
        if user.status != "active":
            raise ApiError(403, "account_suspended")
        if roles and not user.has_role(*roles):
            raise ApiError(403, "forbidden", "Droits insuffisants.")
        return user

    return dep
