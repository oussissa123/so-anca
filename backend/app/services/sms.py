"""Fournisseur SMS OTP (point ouvert 3) : interface + bouchon console pour dev/tests."""

import logging

import httpx

from ..config import get_settings

log = logging.getLogger("gsf.sms")
SENT: list[tuple[str, str]] = []  # bouchon : messages envoyés (tests)


def send_otp(phone: str, code: str) -> bool:
    s = get_settings()
    text = f"Gao senni firiji : votre code est {code}. Il expire dans 5 minutes."
    if s.sms_provider == "console":
        SENT.append((phone, code))
        log.info("SMS (console) vers %s…%s", phone[:4], phone[-2:])
        return True
    try:  # pragma: no cover - fournisseur réel
        r = httpx.post(
            s.sms_http_url,
            json={"to": phone, "text": text},
            headers={"Authorization": f"Bearer {s.sms_http_token}"},
            timeout=10,
        )
        return r.status_code < 300
    except httpx.HTTPError as exc:  # pragma: no cover
        log.error("échec d'envoi SMS : %s", exc)
        return False
