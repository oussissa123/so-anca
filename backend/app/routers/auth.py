"""Authentification par code à usage unique envoyé par e-mail (F-INS-01, SEC-02) et back-office mot de passe + TOTP (SEC-03)."""

import uuid
from datetime import timedelta

from fastapi import APIRouter, Depends, Request
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..constants import BACKOFFICE_ROLES
from ..db import get_db
from ..errors import ApiError
from ..ids import utcnow, uuid7
from ..models import Device, ModerationFlag, OtpChallenge, RefreshToken, User
from ..schemas import BackofficeLogin, OtpRequest, OtpVerify, RefreshIn
from ..security import (
    create_access_token,
    decrypt_email,
    email_hash,
    encrypt_email,
    new_otp_code,
    new_refresh_token,
    normalize_email,
    otp_code_hash,
    sha256,
    verify_password,
    verify_totp,
)
from ..services import audit, mailer

router = APIRouter(prefix="/auth", tags=["auth"])


def _ip(request: Request) -> str:
    fwd = request.headers.get("x-forwarded-for")
    return (fwd.split(",")[0].strip() if fwd else (request.client.host if request.client else "?"))[:64]


def issue_tokens(
    db: Session, user: User, device_id: str | None = None, family: uuid.UUID | None = None, scope: str = "app"
) -> dict:
    s = get_settings()
    access, ttl = create_access_token(user.id, list(user.roles or []), scope)
    raw = new_refresh_token()
    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=sha256(raw),
            family_id=family or uuid7(),
            device_id=device_id,
            expires_at=utcnow() + timedelta(days=s.refresh_token_days),
        )
    )
    return {"access_token": access, "token_type": "bearer", "expires_in": ttl, "refresh_token": raw, "scope": scope}


@router.post("/otp/request")
def otp_request(body: OtpRequest, request: Request, db: Session = Depends(get_db)):
    s = get_settings()
    try:
        email = normalize_email(body.email)
    except ValueError:
        raise ApiError(422, "invalid_email", "Adresse e-mail invalide.") from None
    eh = email_hash(email)
    ip = _ip(request)
    since = utcnow() - timedelta(seconds=s.otp_window_seconds)
    by_email = (
        db.scalar(
            select(func.count())
            .select_from(OtpChallenge)
            .where(OtpChallenge.email_hash == eh, OtpChallenge.created_at >= since)
        )
        or 0
    )
    by_ip = (
        db.scalar(
            select(func.count())
            .select_from(OtpChallenge)
            .where(OtpChallenge.ip == ip, OtpChallenge.created_at >= since)
        )
        or 0
    )
    if by_email >= s.otp_max_per_email or by_ip >= s.otp_max_per_ip:
        raise ApiError(
            429,
            "too_many_requests",
            "Trop de demandes. Réessayez dans quelques minutes.",
            retry_after=s.otp_window_seconds,
        )
    code = new_otp_code()
    ch = OtpChallenge(
        id=uuid7(),
        email_hash=eh,
        email_enc=encrypt_email(email),
        code_hash="",
        ip=ip,
        expires_at=utcnow() + timedelta(seconds=s.otp_ttl_seconds),
    )
    ch.code_hash = otp_code_hash(ch.id, code)
    db.add(ch)
    db.commit()
    if not mailer.send_otp(email, code):
        raise ApiError(502, "email_failed", "L'envoi de l'e-mail a échoué. Réessayez.")
    out = {
        "challenge_id": str(ch.id),
        "expires_in": s.otp_ttl_seconds,
        "is_new": db.scalar(select(User.id).where(User.email == email)) is None,
    }
    if s.otp_debug_return_code and not s.is_prod:
        out["dev_code"] = code
    return out


@router.post("/otp/verify")
def otp_verify(body: OtpVerify, request: Request, db: Session = Depends(get_db)):
    s = get_settings()
    ch = db.get(OtpChallenge, body.challenge_id)
    if ch is None or ch.consumed_at is not None:
        raise ApiError(400, "invalid_challenge", "Code expiré, demandez-en un nouveau.")
    if ch.expires_at < utcnow():
        raise ApiError(400, "code_expired", "Code expiré, demandez-en un nouveau.")
    if ch.attempts >= s.otp_max_attempts:
        raise ApiError(429, "too_many_attempts", "Trop d'essais. Demandez un nouveau code.")
    ch.attempts += 1
    if otp_code_hash(ch.id, body.code) != ch.code_hash:
        db.commit()
        raise ApiError(400, "wrong_code", "Code incorrect.", attempts_left=s.otp_max_attempts - ch.attempts)
    ch.consumed_at = utcnow()
    email = decrypt_email(ch.email_enc)
    ch.email_enc = ""  # minimisation : le défi ne garde pas l'adresse
    user = db.scalar(select(User).where(User.email == email))
    is_new = user is None
    if user is None:
        user = User(pseudonym=f"tmp-{uuid7().hex[-10:]}", email=email, roles=["contributor"])
        db.add(user)
        db.flush()
    if user.status == "deleted":
        raise ApiError(403, "account_deleted")
    if body.device_id:
        # SEC-11 : détection des comptes multiples sur un même appareil
        others = (
            db.scalar(
                select(func.count(func.distinct(Device.user_id))).where(
                    Device.device_id == body.device_id, Device.user_id != user.id
                )
            )
            or 0
        )
        if others >= 1:
            db.add(ModerationFlag(user_id=user.id, kind="multi_account", detail={"other_accounts": others}))
        dev = db.scalar(select(Device).where(Device.user_id == user.id, Device.device_id == body.device_id))
        if dev is None:
            db.add(Device(user_id=user.id, device_id=body.device_id, platform=body.platform))
        else:
            dev.last_seen = utcnow()
    tokens = issue_tokens(db, user, body.device_id)
    db.commit()
    return {**tokens, "is_new": is_new, "user_id": str(user.id), "profile_done": user.profile_done}


@router.post("/refresh")
def refresh(body: RefreshIn, db: Session = Depends(get_db)):
    """Rotation du jeton de rafraîchissement ; une réutilisation révoque toute la famille."""
    tok = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == sha256(body.refresh_token)))
    if tok is None:
        raise ApiError(401, "invalid_refresh")
    if tok.revoked_at is not None:
        for t in db.scalars(
            select(RefreshToken).where(RefreshToken.family_id == tok.family_id, RefreshToken.revoked_at.is_(None))
        ):
            t.revoked_at = utcnow()
        db.commit()
        raise ApiError(401, "refresh_reused", "Session révoquée, reconnectez-vous.")
    if tok.expires_at < utcnow():
        raise ApiError(401, "refresh_expired")
    user = db.get(User, tok.user_id)
    if user is None or user.status == "deleted":
        raise ApiError(401, "unknown_user")
    tok.revoked_at = utcnow()
    scope = "backoffice" if (user.password_hash and tok.device_id == "backoffice") else "app"
    out = issue_tokens(db, user, tok.device_id, tok.family_id, scope)
    db.commit()
    return out


@router.post("/logout")
def logout(body: RefreshIn, db: Session = Depends(get_db)):
    tok = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == sha256(body.refresh_token)))
    if tok:
        for t in db.scalars(
            select(RefreshToken).where(RefreshToken.family_id == tok.family_id, RefreshToken.revoked_at.is_(None))
        ):
            t.revoked_at = utcnow()
        db.commit()
    return {"ok": True}


backoffice_router = APIRouter(prefix="/admin/auth", tags=["admin"])


@backoffice_router.post("/login")
def backoffice_login(body: BackofficeLogin, request: Request, db: Session = Depends(get_db)):
    s = get_settings()
    if s.backoffice_ip_allowlist:
        ip = _ip(request)
        if ip not in {x.strip() for x in s.backoffice_ip_allowlist.split(",")}:
            raise ApiError(403, "ip_not_allowed")
    user = db.scalar(select(User).where(or_(User.pseudonym == body.login, User.email == body.login.strip().lower())))
    if user is None or not verify_password(body.password, user.password_hash):
        raise ApiError(401, "bad_credentials", "Identifiant ou mot de passe incorrect.")
    if not (set(user.roles or []) & BACKOFFICE_ROLES):
        raise ApiError(403, "forbidden", "Accès réservé à l'équipe projet.")
    if user.status != "active":
        raise ApiError(403, "account_suspended")
    if s.backoffice_totp_required:
        if not body.totp:
            raise ApiError(401, "totp_required", "Code TOTP requis.")
        if not verify_totp(user.totp_secret, body.totp):
            raise ApiError(401, "bad_totp", "Code TOTP incorrect.")
    tokens = issue_tokens(db, user, "backoffice", scope="backoffice")
    audit.log(db, user.id, "backoffice.login", f"user:{user.id}")
    db.commit()
    return {**tokens, "user": {"id": str(user.id), "pseudonym": user.pseudonym, "roles": user.roles}}
