"""Sécurité : e-mail et code de connexion, validation et chiffrement du téléphone, JWT, mots de passe, TOTP (§ 9)."""

import base64
import hashlib
import hmac
import os
import re
import secrets
import time
import uuid

import jwt
import phonenumbers
import pyotp
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

from .config import get_settings

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def normalize_email(raw: str) -> str:
    """Adresse e-mail en minuscules, sans espaces ; lève ValueError si elle est mal formée."""
    email = (raw or "").strip().lower()
    if len(email) > 200 or not EMAIL_RE.match(email):
        raise ValueError("invalid_email")
    return email


def email_hash(email: str) -> str:
    """Empreinte HMAC de l'e-mail (limitation de débit des codes sans stocker l'adresse en clair)."""
    s = get_settings()
    return hmac.new(s.phone_pepper.encode(), f"email:{email}".encode(), hashlib.sha256).hexdigest()


def normalize_phone(raw: str, country: str) -> str:
    """Valide un numéro pour le pays choisi (code ISO 3166-1 alpha-2) et le renvoie en E.164.

    Le numéro n'est pas vérifié (pas de SMS) : on s'assure seulement qu'il est plausible pour ce pays
    (indicatif, longueur, plages attribuées). Un numéro saisi au format international doit appartenir au pays choisi.
    """
    region = (country or "").strip().upper()
    if region not in phonenumbers.SUPPORTED_REGIONS:
        raise ValueError("invalid_country")
    try:
        num = phonenumbers.parse(raw or "", region)
    except phonenumbers.NumberParseException:
        raise ValueError("invalid_phone") from None
    if not phonenumbers.is_valid_number_for_region(num, region):
        raise ValueError("invalid_phone")
    return phonenumbers.format_number(num, phonenumbers.PhoneNumberFormat.E164)


def phone_hash(phone: str) -> str:
    s = get_settings()
    return hmac.new(s.phone_pepper.encode(), phone.encode(), hashlib.sha256).hexdigest()


def _aes() -> AESGCM:
    key = base64.b64decode(get_settings().phone_key_b64)
    if len(key) != 32:
        raise RuntimeError("GSF_PHONE_KEY_B64 doit faire 32 octets (AES-256)")
    return AESGCM(key)


def encrypt_phone(phone: str, aad: bytes = b"phone") -> str:
    nonce = os.urandom(12)
    ct = _aes().encrypt(nonce, phone.encode(), aad)
    return base64.b64encode(nonce + ct).decode()


def decrypt_phone(token: str, aad: bytes = b"phone") -> str:
    raw = base64.b64decode(token)
    return _aes().decrypt(raw[:12], raw[12:], aad).decode()


def encrypt_email(email: str) -> str:
    return encrypt_phone(email, b"email")


def decrypt_email(token: str) -> str:
    return decrypt_phone(token, b"email")


def mask_phone(phone: str) -> str:
    return phone[:4] + "•" * max(0, len(phone) - 6) + phone[-2:]


def sha256(s: str) -> str:
    return hashlib.sha256(s.encode()).hexdigest()


def new_otp_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def otp_code_hash(challenge_id: uuid.UUID, code: str) -> str:
    return hmac.new(get_settings().jwt_secret.encode(), f"{challenge_id}:{code}".encode(), hashlib.sha256).hexdigest()


# --- JWT ---------------------------------------------------------------------------------


def create_access_token(user_id: uuid.UUID, roles: list[str], scope: str = "app") -> tuple[str, int]:
    s = get_settings()
    minutes = s.backoffice_token_minutes if scope == "backoffice" else s.access_token_minutes
    now = int(time.time())
    payload = {
        "sub": str(user_id),
        "roles": roles,
        "scope": scope,
        "iat": now,
        "exp": now + minutes * 60,
        "typ": "access",
    }
    return jwt.encode(payload, s.jwt_secret, algorithm="HS256"), minutes * 60


def decode_access_token(token: str) -> dict:
    return jwt.decode(token, get_settings().jwt_secret, algorithms=["HS256"], options={"require": ["exp", "sub"]})


def new_refresh_token() -> str:
    return secrets.token_urlsafe(48)


# --- Mot de passe (scrypt, sans dépendance externe) --------------------------------------


def hash_password(password: str) -> str:
    salt = os.urandom(16)
    dk = hashlib.scrypt(password.encode(), salt=salt, n=2**14, r=8, p=1, dklen=32)
    return "scrypt$" + base64.b64encode(salt).decode() + "$" + base64.b64encode(dk).decode()


def verify_password(password: str, stored: str | None) -> bool:
    if not stored or not stored.startswith("scrypt$"):
        return False
    _, salt_b64, dk_b64 = stored.split("$")
    dk = hashlib.scrypt(password.encode(), salt=base64.b64decode(salt_b64), n=2**14, r=8, p=1, dklen=32)
    return hmac.compare_digest(dk, base64.b64decode(dk_b64))


def new_totp_secret() -> str:
    return pyotp.random_base32()


def verify_totp(secret: str | None, code: str | None) -> bool:
    if not secret or not code:
        return False
    return pyotp.TOTP(secret).verify(code.strip(), valid_window=1)


def export_contributor_id(user_id: uuid.UUID | None) -> str | None:
    """EX-02 : identifiant d'export stable et non réversible (hachage salé)."""
    if user_id is None:
        return None
    h = hmac.new(get_settings().export_salt.encode(), str(user_id).encode(), hashlib.sha256).hexdigest()
    return "c_" + h[:10]
