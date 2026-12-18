"""connexion par e-mail, téléphone non vérifié, langue natale et origine

Revision ID: 0002
Revises: 0001
Create Date: 2026-12-18

- Le code de connexion est envoyé par e-mail (plus de SMS) : user.email devient l'identifiant (unique, minuscules).
- Le téléphone reste obligatoire mais n'est plus vérifié : il n'est plus unique, on garde son pays (ISO alpha-2).
- Nouveaux champs de profil : langue natale, origine (pays, région, cercle, commune, village).
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0002"
down_revision: str | Sequence[str] | None = "0001"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

JSON = sa.JSON().with_variant(postgresql.JSONB(astext_type=sa.Text()), "postgresql")

COUNTRY_NAMES = {"mali": "ML", "niger": "NE", "france": "FR", "burkina faso": "BF", "algérie": "DZ", "algerie": "DZ"}


def upgrade() -> None:
    bind = op.get_bind()
    is_pg = bind.dialect.name == "postgresql"

    # Défis de connexion : éphémères, on repart d'une table vide
    op.execute("DELETE FROM otp_challenge")
    op.drop_index("ix_otp_challenge_phone_hash", table_name="otp_challenge")
    with op.batch_alter_table("otp_challenge") as b:
        b.alter_column("phone_hash", new_column_name="email_hash", existing_type=sa.String(64), existing_nullable=False)
        b.alter_column("phone_enc", new_column_name="email_enc", existing_type=sa.Text(), existing_nullable=False)
    op.create_index("ix_otp_challenge_email_hash", "otp_challenge", ["email_hash"], unique=False)

    # E-mails normalisés ; en cas de doublon, seul le compte le plus ancien garde l'adresse
    op.execute('UPDATE "user" SET email = lower(trim(email)) WHERE email IS NOT NULL')
    op.execute("UPDATE \"user\" SET email = NULL WHERE email = ''")
    op.execute(
        'UPDATE "user" SET email = NULL WHERE email IS NOT NULL AND id NOT IN '
        '(SELECT min_id FROM (SELECT MIN(CAST(id AS TEXT)) AS min_id FROM "user" WHERE email IS NOT NULL GROUP BY email) t)'
        if not is_pg
        else 'UPDATE "user" u SET email = NULL FROM "user" o '
        "WHERE u.email = o.email AND (o.created_at, o.id) < (u.created_at, u.id)"
    )
    # Pays de résidence : codes ISO alpha-2
    for name, code in COUNTRY_NAMES.items():
        op.execute(
            sa.text('UPDATE "user" SET country = :code WHERE lower(country) = :name').bindparams(code=code, name=name)
        )

    if is_pg:
        op.drop_constraint("user_phone_hash_key", "user", type_="unique")
    with op.batch_alter_table("user") as b:
        b.add_column(sa.Column("phone_country", sa.String(length=2), nullable=True))
        b.add_column(sa.Column("native_lang", sa.String(length=80), nullable=True))
        b.add_column(sa.Column("origin", JSON, nullable=True))
        b.create_index("ix_user_email", ["email"], unique=True)
        b.create_index("ix_user_phone_hash", ["phone_hash"], unique=False)
    op.execute("UPDATE \"user\" SET phone_country = 'ML' WHERE phone_enc IS NOT NULL")
    op.execute("UPDATE \"user\" SET origin = '{}'")
    with op.batch_alter_table("user") as b:
        b.alter_column("origin", existing_type=JSON, nullable=False)


def downgrade() -> None:
    with op.batch_alter_table("user") as b:
        b.drop_index("ix_user_phone_hash")
        b.drop_index("ix_user_email")
        b.drop_column("origin")
        b.drop_column("native_lang")
        b.drop_column("phone_country")
    if op.get_bind().dialect.name == "postgresql":
        op.create_unique_constraint("user_phone_hash_key", "user", ["phone_hash"])
    op.execute("DELETE FROM otp_challenge")
    op.drop_index("ix_otp_challenge_email_hash", table_name="otp_challenge")
    with op.batch_alter_table("otp_challenge") as b:
        b.alter_column("email_hash", new_column_name="phone_hash", existing_type=sa.String(64), existing_nullable=False)
        b.alter_column("email_enc", new_column_name="phone_enc", existing_type=sa.Text(), existing_nullable=False)
    op.create_index("ix_otp_challenge_phone_hash", "otp_challenge", ["phone_hash"], unique=False)
