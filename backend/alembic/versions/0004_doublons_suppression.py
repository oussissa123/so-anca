"""doublons approchés : index des mots, groupes de doublons à départager

Revision ID: 0004
Revises: 0003
Create Date: 2026-12-27

- sentence_token : index inversé des mots du texte courant de chaque phrase (recherche des doublons approchés).
- duplicate_group + pair.dup_group_id / sentence.dup_group_id : contributions très proches présentées
  ensemble à un validateur.
- Les phrases existantes sont indexées. Les seuils (duplicate_warn_threshold, duplicate_block_threshold) ont
  une valeur par défaut dans le code et se règlent dans les paramètres du back-office.
"""

import re
import unicodedata
import uuid
from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0004"
down_revision: str | Sequence[str] | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

JSON = sa.JSON().with_variant(postgresql.JSONB(astext_type=sa.Text()), "postgresql")


def upgrade() -> None:
    op.create_table(
        "duplicate_group",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("status", sa.String(length=20), nullable=False),
        sa.Column("resolved_by", sa.Uuid(), nullable=True),
        sa.Column("resolved_at", sa.DateTime(), nullable=True),
        sa.Column("kept", JSON, nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(["resolved_by"], ["user.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_duplicate_group_status"), "duplicate_group", ["status"], unique=False)
    op.create_index(op.f("ix_duplicate_group_created_at"), "duplicate_group", ["created_at"], unique=False)

    op.create_table(
        "sentence_token",
        sa.Column("sentence_id", sa.Uuid(), nullable=False),
        sa.Column("token", sa.String(length=60), nullable=False),
        sa.Column("lang", sa.String(length=3), nullable=False),
        sa.ForeignKeyConstraint(["sentence_id"], ["sentence.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("sentence_id", "token"),
    )
    op.create_index("ix_sentence_token_lang_token", "sentence_token", ["lang", "token"], unique=False)

    for table in ("pair", "sentence"):
        with op.batch_alter_table(table) as b:
            b.add_column(sa.Column("dup_group_id", sa.Uuid(), nullable=True))
            b.create_index(op.f(f"ix_{table}_dup_group_id"), ["dup_group_id"], unique=False)
            b.create_foreign_key(
                f"fk_{table}_dup_group_id", "duplicate_group", ["dup_group_id"], ["id"], ondelete="SET NULL"
            )

    _index_existing()


def _index_existing() -> None:
    """Indexe le texte courant (dernière version) de chaque phrase existante."""
    from app.services.duplicates import tokens

    bind = op.get_bind()
    rows = bind.execute(
        sa.text(
            "SELECT s.id, s.lang, COALESCE(v.text, s.text_normalized) FROM sentence s "
            "LEFT JOIN sentence_version v ON v.id = s.current_version_id"
        )
    ).fetchall()
    tok = sa.table("sentence_token", sa.column("sentence_id", sa.Uuid), sa.column("token"), sa.column("lang"))
    batch = []
    for sid, lang, text in rows:
        sid = sid if isinstance(sid, uuid.UUID) else uuid.UUID(str(sid))
        for t in tokens(unicodedata.normalize("NFC", re.sub(r"\s+", " ", text or "")), lang):
            batch.append({"sentence_id": sid, "token": t, "lang": lang})
        if len(batch) >= 5000:
            op.bulk_insert(tok, batch)
            batch = []
    if batch:
        op.bulk_insert(tok, batch)


def downgrade() -> None:
    for table in ("pair", "sentence"):
        with op.batch_alter_table(table) as b:
            b.drop_constraint(f"fk_{table}_dup_group_id", type_="foreignkey")
            b.drop_index(op.f(f"ix_{table}_dup_group_id"))
            b.drop_column("dup_group_id")
    op.drop_index("ix_sentence_token_lang_token", table_name="sentence_token")
    op.drop_table("sentence_token")
    op.drop_index(op.f("ix_duplicate_group_created_at"), table_name="duplicate_group")
    op.drop_index(op.f("ix_duplicate_group_status"), table_name="duplicate_group")
    op.drop_table("duplicate_group")
