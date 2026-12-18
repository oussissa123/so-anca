"""Envoi du code de connexion par e-mail : bouchon console (dev, tests) ou SMTP."""

import logging
import smtplib
import ssl
from email.message import EmailMessage

from ..config import get_settings

log = logging.getLogger("gsf.mail")
SENT: list[tuple[str, str]] = []  # bouchon : (destinataire, code) envoyés (tests)


def _message(to: str, code: str) -> EmailMessage:
    s = get_settings()
    msg = EmailMessage()
    msg["From"] = s.mail_from
    msg["To"] = to
    msg["Subject"] = f"{code} — votre code de connexion Sonanca"
    msg.set_content(
        f"Bonjour,\n\n"
        f"Votre code de connexion à Gao senni firiji (Sonanca) est : {code}\n"
        f"Il expire dans {s.otp_ttl_seconds // 60} minutes.\n\n"
        "Si vous n'avez pas demandé ce code, ignorez ce message.\n\n"
        "Fo, ni kaa ! — l'équipe Sonanca\n"
    )
    return msg


def send_otp(email: str, code: str) -> bool:
    s = get_settings()
    if s.email_provider == "console":
        SENT.append((email, code))
        log.info("E-mail (console) vers %s…", email[:3])
        return True
    try:  # pragma: no cover - serveur SMTP réel
        msg = _message(email, code)
        if s.smtp_security == "ssl":
            server: smtplib.SMTP = smtplib.SMTP_SSL(
                s.smtp_host, s.smtp_port, timeout=15, context=ssl.create_default_context()
            )
        else:
            server = smtplib.SMTP(s.smtp_host, s.smtp_port, timeout=15)
        with server:
            if s.smtp_security == "starttls":
                server.starttls(context=ssl.create_default_context())
            if s.smtp_user:
                server.login(s.smtp_user, s.smtp_password)
            server.send_message(msg)
        return True
    except (smtplib.SMTPException, OSError) as exc:  # pragma: no cover
        log.error("échec d'envoi de l'e-mail : %s", exc)
        return False
