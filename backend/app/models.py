"""Modèle de données (§ 7). Types portables PostgreSQL / SQLite (tests)."""

import uuid
from datetime import datetime

from sqlalchemy import (
    JSON,
    Boolean,
    DateTime,
    Float,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base
from .ids import utcnow, uuid7

JSONType = JSON().with_variant(JSONB(), "postgresql")


def pk():
    return mapped_column(Uuid, primary_key=True, default=uuid7)


def created():
    return mapped_column(DateTime, default=utcnow, nullable=False, index=True)


class User(Base):
    __tablename__ = "user"
    id: Mapped[uuid.UUID] = pk()
    pseudonym: Mapped[str] = mapped_column(String(40), unique=True, index=True)
    # Identifiant de connexion (code envoyé par e-mail), en minuscules
    email: Mapped[str | None] = mapped_column(String(200), unique=True, index=True, nullable=True)
    # Téléphone obligatoire mais non vérifié (pas de SMS) : validé pour le pays choisi, chiffré, non unique
    phone_hash: Mapped[str | None] = mapped_column(String(64), index=True, nullable=True)
    phone_enc: Mapped[str | None] = mapped_column(Text, nullable=True)
    phone_country: Mapped[str | None] = mapped_column(String(2), nullable=True)  # ISO 3166-1 alpha-2
    roles: Mapped[list] = mapped_column(JSONType, default=lambda: ["contributor"])
    credit_opt_in: Mapped[bool] = mapped_column(Boolean, default=False)
    variety: Mapped[str | None] = mapped_column(String(20), nullable=True)
    region: Mapped[str | None] = mapped_column(String(80), nullable=True)
    country: Mapped[str | None] = mapped_column(String(80), nullable=True)  # pays de résidence (ISO alpha-2)
    native_lang: Mapped[str | None] = mapped_column(String(80), nullable=True)  # langue natale
    # Origine facultative : {country, region, cercle, commune, village}
    origin: Mapped[dict] = mapped_column(JSONType, default=dict)
    lang_levels: Mapped[dict] = mapped_column(JSONType, default=dict)
    age_range: Mapped[str | None] = mapped_column(String(10), nullable=True)
    ui_lang: Mapped[str] = mapped_column(String(5), default="fr")
    reliability: Mapped[float] = mapped_column(Float, default=0.5)
    status: Mapped[str] = mapped_column(String(20), default="active")  # active|suspended|deleted
    suspended_reason: Mapped[str | None] = mapped_column(String(200), nullable=True)
    profile_done: Mapped[bool] = mapped_column(Boolean, default=False)
    entry_test_done: Mapped[bool] = mapped_column(Boolean, default=False)
    password_hash: Mapped[str | None] = mapped_column(String(300), nullable=True)
    totp_secret: Mapped[str | None] = mapped_column(String(64), nullable=True)
    notify_prefs: Mapped[dict] = mapped_column(JSONType, default=dict)
    created_at: Mapped[datetime] = created()
    last_active_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)

    def has_role(self, *roles: str) -> bool:
        return "admin" in (self.roles or []) or any(r in (self.roles or []) for r in roles)


class Consent(Base):
    __tablename__ = "consent"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    doc_type: Mapped[str] = mapped_column(String(20))
    doc_version: Mapped[str] = mapped_column(String(20))
    lang: Mapped[str] = mapped_column(String(5))
    accepted_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class LegalDocument(Base):
    __tablename__ = "legal_document"
    __table_args__ = (UniqueConstraint("doc_type", "version", "lang"),)
    id: Mapped[uuid.UUID] = pk()
    doc_type: Mapped[str] = mapped_column(String(20))  # terms|license|privacy|guide|faq
    version: Mapped[str] = mapped_column(String(20))
    lang: Mapped[str] = mapped_column(String(5))
    title: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    current: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = created()


class OtpChallenge(Base):
    __tablename__ = "otp_challenge"
    id: Mapped[uuid.UUID] = pk()
    email_hash: Mapped[str] = mapped_column(String(64), index=True)
    code_hash: Mapped[str] = mapped_column(String(64))
    email_enc: Mapped[str] = mapped_column(Text, default="")  # chiffré, recopié sur le compte à la vérification
    ip: Mapped[str] = mapped_column(String(64), index=True)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    expires_at: Mapped[datetime] = mapped_column(DateTime)
    consumed_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = created()


class RefreshToken(Base):
    __tablename__ = "refresh_token"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    family_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    device_id: Mapped[str | None] = mapped_column(String(100), nullable=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = created()


class Device(Base):
    __tablename__ = "device"
    __table_args__ = (UniqueConstraint("user_id", "device_id"),)
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    device_id: Mapped[str] = mapped_column(String(100), index=True)
    platform: Mapped[str | None] = mapped_column(String(20), nullable=True)
    fcm_token: Mapped[str | None] = mapped_column(Text, nullable=True)
    last_seen: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class Campaign(Base):
    __tablename__ = "campaign"
    id: Mapped[uuid.UUID] = pk()
    name: Mapped[str] = mapped_column(String(200))
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    partner: Mapped[str | None] = mapped_column(String(200), nullable=True)
    partner_kind: Mapped[str | None] = mapped_column(String(40), nullable=True)  # universite|association|radio|autre
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True)
    referral_code: Mapped[str] = mapped_column(String(20), unique=True, index=True)
    goal_count: Mapped[int] = mapped_column(Integer, default=1000)
    goal_reached_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    starts_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
    ends_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    params: Mapped[dict] = mapped_column(JSONType, default=dict)  # target_count, control_rate…
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = created()


class CampaignMember(Base):
    __tablename__ = "campaign_member"
    __table_args__ = (UniqueConstraint("campaign_id", "user_id"),)
    id: Mapped[uuid.UUID] = pk()
    campaign_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("campaign.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    group_name: Mapped[str | None] = mapped_column(String(100), nullable=True)
    joined_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class ImportBatch(Base):
    __tablename__ = "import_batch"
    id: Mapped[uuid.UUID] = pk()
    kind: Mapped[str] = mapped_column(String(20))  # mono_ses|parallel|source_fra|source_ses
    filename: Mapped[str] = mapped_column(String(300))
    file_uri: Mapped[str] = mapped_column(String(500))
    source: Mapped[str] = mapped_column(String(300))
    rights_holder: Mapped[str] = mapped_column(String(300))
    agreement_ref: Mapped[str] = mapped_column(String(300))
    agreement_file: Mapped[str] = mapped_column(String(500))
    license: Mapped[str] = mapped_column(String(100))
    circuit: Mapped[str] = mapped_column(String(20), default="review")  # validated|review
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True)
    campaign_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("campaign.id"), nullable=True)
    status: Mapped[str] = mapped_column(String(20), default="pending")  # pending|running|done|failed|canceled
    row_count: Mapped[int] = mapped_column(Integer, default=0)
    imported_count: Mapped[int] = mapped_column(Integer, default=0)
    error_count: Mapped[int] = mapped_column(Integer, default=0)
    errors: Mapped[list] = mapped_column(JSONType, default=list)
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id"))
    created_at: Mapped[datetime] = created()
    finished_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class SourceSentence(Base):
    __tablename__ = "source_sentence"
    id: Mapped[uuid.UUID] = pk()
    lang: Mapped[str] = mapped_column(String(3), index=True)  # fra|ses
    text: Mapped[str] = mapped_column(Text)
    text_normalized: Mapped[str] = mapped_column(Text, index=False)
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True, index=True)
    origin: Mapped[str] = mapped_column(String(20), default="manual")  # manual|import|mono|control
    license: Mapped[str | None] = mapped_column(String(100), nullable=True)
    campaign_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("campaign.id"), nullable=True, index=True)
    import_batch_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("import_batch.id"), nullable=True)
    mono_sentence_id: Mapped[uuid.UUID | None] = mapped_column(Uuid, nullable=True)
    priority: Mapped[int] = mapped_column(Integer, default=0)
    target_count: Mapped[int] = mapped_column(Integer, default=1)
    completed_count: Mapped[int] = mapped_column(Integer, default=0)
    mt_output: Mapped[str | None] = mapped_column(Text, nullable=True)  # sortie d'un traducteur connu
    is_control: Mapped[bool] = mapped_column(Boolean, default=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    report_count: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = created()


class Document(Base):
    __tablename__ = "document"
    id: Mapped[uuid.UUID] = pk()
    contributor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    kind: Mapped[str] = mapped_column(String(20))  # free|import|guided
    genre: Mapped[str | None] = mapped_column(String(40), nullable=True)
    title: Mapped[str | None] = mapped_column(String(300), nullable=True)
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True)
    authorship: Mapped[str | None] = mapped_column(String(30), nullable=True)
    import_batch_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("import_batch.id"), nullable=True)
    created_at: Mapped[datetime] = created()


class Sentence(Base):
    __tablename__ = "sentence"
    id: Mapped[uuid.UUID] = pk()
    document_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("document.id"), nullable=True, index=True)
    position: Mapped[int] = mapped_column(Integer, default=0)
    lang: Mapped[str] = mapped_column(String(3), index=True)
    text_original: Mapped[str] = mapped_column(Text)
    text_normalized: Mapped[str] = mapped_column(Text)
    norm_key: Mapped[str] = mapped_column(String(64), index=True)  # sha256 du texte normalisé (doublons)
    current_version_id: Mapped[uuid.UUID | None] = mapped_column(Uuid, nullable=True)
    variety: Mapped[str | None] = mapped_column(String(20), nullable=True)
    region: Mapped[str | None] = mapped_column(String(80), nullable=True)
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True, index=True)
    status: Mapped[str] = mapped_column(String(20), default="submitted", index=True)
    in_pair: Mapped[bool] = mapped_column(Boolean, default=False)
    revision: Mapped[int] = mapped_column(Integer, default=1)
    flags: Mapped[list] = mapped_column(JSONType, default=list)
    reject_reason: Mapped[str | None] = mapped_column(String(200), nullable=True)
    # Groupe de doublons ouvert (phrase monolingue) : présentée avec ses sosies pour une décision commune
    dup_group_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("duplicate_group.id", ondelete="SET NULL"), nullable=True, index=True
    )
    perceived_varieties: Mapped[list] = mapped_column(JSONType, default=list)
    source_kind: Mapped[str] = mapped_column(String(30), default="free_text")  # free_text|guided_translation|import
    license: Mapped[str] = mapped_column(String(100), default="CC-BY-4.0")
    import_batch_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("import_batch.id"), nullable=True, index=True)
    reserved_test: Mapped[bool] = mapped_column(Boolean, default=False)
    linguist_reviewed: Mapped[bool] = mapped_column(Boolean, default=False)
    agreement: Mapped[float | None] = mapped_column(Float, nullable=True)
    typing_ms: Mapped[int | None] = mapped_column(Integer, nullable=True)
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True, index=True)
    created_at: Mapped[datetime] = created()
    validated_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    decided_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    exported_version: Mapped[str | None] = mapped_column(String(40), nullable=True)

    versions = relationship("SentenceVersion", order_by="SentenceVersion.created_at", lazy="selectin")

    @property
    def current_text(self) -> str:
        if self.current_version_id:
            for v in self.versions:
                if v.id == self.current_version_id:
                    return v.text
        return self.text_normalized


class SentenceToken(Base):
    """Index inversé des mots d'une phrase (texte courant) : recherche des doublons approchés."""

    __tablename__ = "sentence_token"
    __table_args__ = (Index("ix_sentence_token_lang_token", "lang", "token"),)
    sentence_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sentence.id", ondelete="CASCADE"), primary_key=True)
    token: Mapped[str] = mapped_column(String(60), primary_key=True)
    lang: Mapped[str] = mapped_column(String(3))


class DuplicateGroup(Base):
    """Contributions jugées très proches, à départager ensemble par un validateur."""

    __tablename__ = "duplicate_group"
    id: Mapped[uuid.UUID] = pk()
    status: Mapped[str] = mapped_column(String(20), default="open", index=True)  # open|resolved
    resolved_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    kept: Mapped[list] = mapped_column(JSONType, default=list)
    created_at: Mapped[datetime] = created()


class SentenceVersion(Base):
    __tablename__ = "sentence_version"
    id: Mapped[uuid.UUID] = pk()
    sentence_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sentence.id", ondelete="CASCADE"), index=True)
    text: Mapped[str] = mapped_column(Text)
    author_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    reason: Mapped[str] = mapped_column(String(20))  # saisie|normalisation|correction|arbitrage
    created_at: Mapped[datetime] = created()


class Pair(Base):
    __tablename__ = "pair"
    id: Mapped[uuid.UUID] = pk()
    ses_sentence_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sentence.id"), index=True)
    fra_sentence_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sentence.id"), index=True)
    source_sentence_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("source_sentence.id"), nullable=True, index=True
    )
    origin_lang: Mapped[str] = mapped_column(String(3))
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True, index=True)
    status: Mapped[str] = mapped_column(String(20), default="submitted", index=True)
    revision: Mapped[int] = mapped_column(Integer, default=1)
    flags: Mapped[list] = mapped_column(JSONType, default=list)
    reject_reason: Mapped[str | None] = mapped_column(String(200), nullable=True)
    dup_group_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("duplicate_group.id", ondelete="SET NULL"), nullable=True, index=True
    )
    source_kind: Mapped[str] = mapped_column(String(30), default="guided_translation")
    campaign_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("campaign.id"), nullable=True, index=True)
    import_batch_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("import_batch.id"), nullable=True, index=True)
    reserved_test: Mapped[bool] = mapped_column(Boolean, default=False)
    linguist_reviewed: Mapped[bool] = mapped_column(Boolean, default=False)
    agreement: Mapped[float | None] = mapped_column(Float, nullable=True)
    typing_ms: Mapped[int | None] = mapped_column(Integer, nullable=True)
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True, index=True)
    created_at: Mapped[datetime] = created()
    validated_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    decided_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    exported_version: Mapped[str | None] = mapped_column(String(40), nullable=True)

    ses = relationship("Sentence", foreign_keys=[ses_sentence_id], lazy="joined")
    fra = relationship("Sentence", foreign_keys=[fra_sentence_id], lazy="joined")


class Review(Base):
    __tablename__ = "review"
    __table_args__ = (Index("ix_review_target", "target_type", "target_id"),)
    id: Mapped[uuid.UUID] = pk()
    target_type: Mapped[str] = mapped_column(String(10))  # sentence|pair
    target_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    target_version_id: Mapped[uuid.UUID | None] = mapped_column(Uuid, nullable=True)
    target_revision: Mapped[int] = mapped_column(Integer, default=1)
    reviewer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id"), index=True)
    decision: Mapped[str] = mapped_column(String(12))  # validate|correct|reject|dont_know
    effective: Mapped[str] = mapped_column(String(12))  # validate|reject|reset|dont_know
    reason: Mapped[str | None] = mapped_column(String(40), nullable=True)
    comment: Mapped[str | None] = mapped_column(Text, nullable=True)
    edited_version_id: Mapped[uuid.UUID | None] = mapped_column(Uuid, nullable=True)
    edit_distance: Mapped[float | None] = mapped_column(Float, nullable=True)
    perceived_variety: Mapped[str | None] = mapped_column(String(20), nullable=True)
    duration_ms: Mapped[int | None] = mapped_column(Integer, nullable=True)
    counted: Mapped[bool] = mapped_column(Boolean, default=True)  # False : avis tardif (§ 11.6)
    canceled: Mapped[bool] = mapped_column(Boolean, default=False)  # RG-13
    created_at: Mapped[datetime] = created()


class ControlItem(Base):
    __tablename__ = "control_item"
    id: Mapped[uuid.UUID] = pk()
    kind: Mapped[str] = mapped_column(String(10), default="translate")  # translate|review
    source_sentence_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("source_sentence.id"))
    expected_answers: Mapped[list] = mapped_column(JSONType, default=list)
    tolerance: Mapped[float] = mapped_column(Float, default=0.25)  # distance d'édition relative admise
    shown_translation: Mapped[str | None] = mapped_column(Text, nullable=True)  # contrôle de validation
    expected_decision: Mapped[str | None] = mapped_column(String(10), nullable=True)  # validate|reject
    entry_test: Mapped[bool] = mapped_column(Boolean, default=False)  # utilisable au test d'entrée
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    created_at: Mapped[datetime] = created()

    source = relationship("SourceSentence", lazy="joined")


class ControlResult(Base):
    __tablename__ = "control_result"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    control_item_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("control_item.id"))
    answer: Mapped[str] = mapped_column(Text)
    score: Mapped[float] = mapped_column(Float)
    passed: Mapped[bool] = mapped_column(Boolean)
    context: Mapped[str] = mapped_column(String(10), default="task")  # task|review|entry
    created_at: Mapped[datetime] = created()


class Assignment(Base):
    __tablename__ = "assignment"
    __table_args__ = (Index("ix_assign_item", "item_type", "item_id"),)
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    item_type: Mapped[str] = mapped_column(String(20))  # source|control|pair|sentence|review_control
    item_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    batch_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    status: Mapped[str] = mapped_column(String(12), default="reserved")  # reserved|done|skipped|reported|expired
    expires_at: Mapped[datetime] = mapped_column(DateTime)
    created_at: Mapped[datetime] = created()


class SyncReceipt(Base):
    """Idempotence de la synchronisation (§ 11.4) : un UUID client n'est traité qu'une fois."""

    __tablename__ = "sync_receipt"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(20))
    status: Mapped[str] = mapped_column(String(20))
    result: Mapped[dict] = mapped_column(JSONType, default=dict)
    created_at: Mapped[datetime] = created()


class BadgeAward(Base):
    __tablename__ = "badge_award"
    __table_args__ = (UniqueConstraint("user_id", "badge_code"),)
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    badge_code: Mapped[str] = mapped_column(String(40))
    awarded_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class GlossaryEntry(Base):
    __tablename__ = "glossary_entry"
    id: Mapped[uuid.UUID] = pk()
    ses_term: Mapped[str] = mapped_column(String(200), index=True)
    fra_term: Mapped[str] = mapped_column(String(200), index=True)
    domain: Mapped[str | None] = mapped_column(String(40), nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    validated_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    created_at: Mapped[datetime] = created()


class Export(Base):
    __tablename__ = "export"
    id: Mapped[uuid.UUID] = pk()
    version: Mapped[str] = mapped_column(String(40), unique=True)
    filters: Mapped[dict] = mapped_column(JSONType, default=dict)
    counts: Mapped[dict] = mapped_column(JSONType, default=dict)
    checksum: Mapped[str | None] = mapped_column(String(64), nullable=True)
    file_uri: Mapped[str | None] = mapped_column(String(500), nullable=True)
    schema_version: Mapped[str] = mapped_column(String(10), default="1.0")
    status: Mapped[str] = mapped_column(String(20), default="pending")
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id"))
    created_at: Mapped[datetime] = created()


class AuditLog(Base):
    __tablename__ = "audit_log"
    id: Mapped[uuid.UUID] = pk()
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id", ondelete="SET NULL"), nullable=True)
    action: Mapped[str] = mapped_column(String(60), index=True)
    target: Mapped[str | None] = mapped_column(String(200), nullable=True)
    payload: Mapped[dict] = mapped_column(JSONType, default=dict)
    created_at: Mapped[datetime] = created()


class Report(Base):
    __tablename__ = "report"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id", ondelete="SET NULL"), nullable=True)
    target_type: Mapped[str] = mapped_column(String(20))  # source|pair|sentence|user
    target_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    reason: Mapped[str] = mapped_column(String(40))
    comment: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(20), default="open")  # open|resolved|dismissed
    resolution: Mapped[str | None] = mapped_column(Text, nullable=True)
    resolved_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    created_at: Mapped[datetime] = created()


class ModerationFlag(Base):
    """Signalements automatiques destinés aux modérateurs (rythme anormal, multi-comptes…)."""

    __tablename__ = "moderation_flag"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("user.id", ondelete="CASCADE"), nullable=True, index=True
    )
    kind: Mapped[str] = mapped_column(String(30))  # fast_typing|burst|multi_account|mt_suspected
    detail: Mapped[dict] = mapped_column(JSONType, default=dict)
    status: Mapped[str] = mapped_column(String(20), default="open")
    created_at: Mapped[datetime] = created()


class AuditItem(Base):
    """File d'audit linguiste (F-BO-04) : échantillons, arbitrages, signalements."""

    __tablename__ = "audit_item"
    id: Mapped[uuid.UUID] = pk()
    kind: Mapped[str] = mapped_column(String(20))  # sample|arbitration|report
    target_type: Mapped[str] = mapped_column(String(10))
    target_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    week: Mapped[str | None] = mapped_column(String(10), nullable=True)
    status: Mapped[str] = mapped_column(String(20), default="open")
    decision: Mapped[str | None] = mapped_column(String(20), nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    decided_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("user.id"), nullable=True)
    decided_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = created()


class Notification(Base):
    __tablename__ = "notification"
    id: Mapped[uuid.UUID] = pk()
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("user.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(30))
    title: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    data: Mapped[dict] = mapped_column(JSONType, default=dict)
    read_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = created()


class AppSetting(Base):
    __tablename__ = "app_setting"
    key: Mapped[str] = mapped_column(String(60), primary_key=True)
    value: Mapped[dict | list | str | int | float | bool | None] = mapped_column(JSONType)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow, onupdate=utcnow)
