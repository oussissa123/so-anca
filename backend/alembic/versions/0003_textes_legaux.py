"""textes légaux de référence (conditions, licence, données, guide, FAQ)

Revision ID: 0003
Revises: 0002
Create Date: 2026-12-19

Les textes n'étaient créés que par le jeu de démonstration (`app.cli seed`) : en recette et en production,
GET /legal/{type} répondait 404 et les liens « Lire » de l'écran de consentement ne menaient nulle part.
On installe la version 1.0 en français de chaque document absent ; un document déjà publié depuis le
back-office n'est pas touché. Le sonray retombe sur le français (point ouvert n° 5).
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op
from app.ids import utcnow, uuid7
from app.legal_texts import LEGAL, VERSION

revision: str = "0003"
down_revision: str | Sequence[str] | None = "0002"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

legal = sa.table(
    "legal_document",
    sa.column("id", sa.Uuid),
    sa.column("doc_type", sa.String),
    sa.column("version", sa.String),
    sa.column("lang", sa.String),
    sa.column("title", sa.String),
    sa.column("body", sa.Text),
    sa.column("current", sa.Boolean),
    sa.column("created_at", sa.DateTime),
)


def upgrade() -> None:
    bind = op.get_bind()
    for doc_type, (title, body) in LEGAL.items():
        present = bind.scalar(
            sa.select(sa.func.count()).select_from(legal).where(legal.c.doc_type == doc_type, legal.c.lang == "fr")
        )
        if present:
            continue
        bind.execute(
            legal.insert().values(
                id=uuid7(),
                doc_type=doc_type,
                version=VERSION,
                lang="fr",
                title=title,
                body=body,
                current=True,
                created_at=utcnow(),
            )
        )


def downgrade() -> None:
    for doc_type, (title, _) in LEGAL.items():
        op.execute(
            legal.delete().where(
                legal.c.doc_type == doc_type,
                legal.c.version == VERSION,
                legal.c.lang == "fr",
                legal.c.title == title,
            )
        )
