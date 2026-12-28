"""Commandes d'exploitation : python -m app.cli <commande>."""

import argparse
import getpass

import pyotp
from sqlalchemy import select

from .db import SessionLocal
from .models import User
from .security import hash_password, new_totp_secret, normalize_email


def create_admin(pseudonym: str, email: str | None) -> None:
    if email:
        try:
            email = normalize_email(email)  # la connexion par code compare l'adresse en minuscules
        except ValueError:
            raise SystemExit("Adresse e-mail invalide.") from None
    password = getpass.getpass("Mot de passe (≥ 12 caractères) : ")
    if len(password) < 12:
        raise SystemExit("Mot de passe trop court.")
    db = SessionLocal()
    try:
        if db.scalar(select(User.id).where(User.pseudonym == pseudonym)):
            raise SystemExit("Pseudonyme déjà utilisé.")
        if email and db.scalar(select(User.id).where(User.email == email)):
            raise SystemExit("Adresse e-mail déjà utilisée.")
        secret = new_totp_secret()
        db.add(
            User(
                pseudonym=pseudonym,
                email=email,
                roles=["admin", "contributor"],
                password_hash=hash_password(password),
                totp_secret=secret,
                profile_done=True,
                entry_test_done=True,
                reliability=1.0,
            )
        )
        db.commit()
        print("Administrateur créé. Enregistrez ce secret TOTP dans votre application d'authentification :")
        print(pyotp.TOTP(secret).provisioning_uri(name=pseudonym, issuer_name="Gao senni firiji"))
    finally:
        db.close()


def main() -> None:
    p = argparse.ArgumentParser(prog="app.cli")
    sub = p.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("create-admin")
    a.add_argument("pseudonym")
    a.add_argument("--email")
    s = sub.add_parser("seed")
    s.add_argument("--reset", action="store_true")
    sub.add_parser("audit-sample")
    args = p.parse_args()
    if args.cmd == "create-admin":
        create_admin(args.pseudonym, args.email)
    elif args.cmd == "seed":
        from . import seed

        seed.run(reset=args.reset)
    elif args.cmd == "audit-sample":
        from .worker import weekly_audit_sample

        print(weekly_audit_sample())


if __name__ == "__main__":
    main()
