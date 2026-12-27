"""Schémas Pydantic des requêtes (contrat OpenAPI 3.1 généré par FastAPI)."""

import re
import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field, field_validator

from .constants import AGE_RANGES, DOMAINS, REJECT_REASONS, REPORT_REASONS, VARIETIES

PSEUDO_RE = re.compile(r"^[A-Za-z0-9_.\-]{3,30}$")


class OtpRequest(BaseModel):
    email: str = Field(min_length=5, max_length=200)


class OtpVerify(BaseModel):
    challenge_id: uuid.UUID
    code: str = Field(pattern=r"^\d{6}$")
    device_id: str | None = Field(default=None, max_length=100)
    platform: str | None = Field(default=None, max_length=20)


class RefreshIn(BaseModel):
    refresh_token: str


class BackofficeLogin(BaseModel):
    login: str  # pseudonyme ou e-mail
    password: str
    totp: str | None = None


def _country_code(v: str | None) -> str | None:
    """Code pays ISO 3166-1 alpha-2 (ML, NE, FR…)."""
    import phonenumbers

    if v is None or v == "":
        return None
    code = v.strip().upper()
    if code not in phonenumbers.SUPPORTED_REGIONS:
        raise ValueError("Pays invalide (code ISO à 2 lettres attendu)")
    return code


class OriginIn(BaseModel):
    """Origine (facultative) : pays, région, département/cercle, commune, village."""

    country: str | None = None
    region: str | None = Field(default=None, max_length=80)
    cercle: str | None = Field(default=None, max_length=80)
    commune: str | None = Field(default=None, max_length=80)
    village: str | None = Field(default=None, max_length=80)

    @field_validator("country")
    @classmethod
    def _country(cls, v):
        return _country_code(v)

    @field_validator("region", "cercle", "commune", "village")
    @classmethod
    def _strip(cls, v):
        return (v or "").strip() or None


class ProfileIn(BaseModel):
    pseudonym: str | None = None
    # Téléphone obligatoire, non vérifié : validé selon le pays choisi (phone_country)
    phone: str | None = Field(default=None, max_length=30)
    phone_country: str | None = None
    variety: Literal["gao", "tombouctou", "zarma", "other"] | None = None
    region: str | None = Field(default=None, max_length=80)
    country: str | None = None  # pays de résidence (ISO alpha-2)
    native_lang: str | None = Field(default=None, max_length=80)
    origin: OriginIn | None = None
    level_fra: int | None = Field(default=None, ge=1, le=5)
    level_ses: int | None = Field(default=None, ge=1, le=5)
    age_range: str | None = None
    credit_opt_in: bool | None = None
    ui_lang: Literal["fr", "ses"] | None = None
    notify_prefs: dict[str, bool] | None = None

    @field_validator("pseudonym")
    @classmethod
    def _pseudo(cls, v):
        if v is not None and not PSEUDO_RE.match(v):
            raise ValueError("Pseudonyme : 3 à 30 caractères (lettres, chiffres, . _ -)")
        return v

    @field_validator("age_range")
    @classmethod
    def _age(cls, v):
        if v is not None and v not in AGE_RANGES:
            raise ValueError("Tranche d'âge invalide")
        return v

    @field_validator("country", "phone_country")
    @classmethod
    def _country(cls, v):
        return _country_code(v)

    @field_validator("native_lang")
    @classmethod
    def _native(cls, v):
        return (v or "").strip() or None


class ConsentIn(BaseModel):
    doc_type: Literal["terms", "license", "privacy"]
    doc_version: str
    lang: Literal["fr", "ses"] = "fr"


class ConsentsIn(BaseModel):
    consents: list[ConsentIn]


class DeviceIn(BaseModel):
    device_id: str = Field(max_length=100)
    platform: str | None = None
    fcm_token: str | None = None


class TranslationIn(BaseModel):
    id: uuid.UUID  # UUID v7 généré côté client (§ 7.2)
    task_id: uuid.UUID | None = None
    source_sentence_id: uuid.UUID | None = None
    text: str = Field(max_length=2000)
    typing_ms: int | None = None
    created_at: datetime | None = None


class TextSentenceIn(BaseModel):
    id: uuid.UUID | None = None
    ses: str = Field(max_length=2000)
    fra: str | None = Field(default=None, max_length=2000)


class TextIn(BaseModel):
    id: uuid.UUID
    title: str | None = Field(default=None, max_length=300)
    genre: str = "autre"
    domain: str | None = None
    authorship: Literal["own_composition", "oral_tradition"] = "own_composition"
    copy_ack: bool = False
    sentences: list[TextSentenceIn] = Field(min_length=1, max_length=200)
    typing_ms: int | None = None
    created_at: datetime | None = None


class ContributionEditIn(BaseModel):
    ses: str | None = Field(default=None, max_length=2000)
    fra: str | None = Field(default=None, max_length=2000)


class DuplicateCheckIn(BaseModel):
    ses: str | None = Field(default=None, max_length=2000)
    fra: str | None = Field(default=None, max_length=2000)
    task_id: uuid.UUID | None = None  # traduction guidée : seul le côté traduit est comparé
    exclude_type: Literal["pair", "mono"] | None = None  # modification : la contribution elle-même
    exclude_id: uuid.UUID | None = None


class SkipIn(BaseModel):
    id: uuid.UUID | None = None
    task_id: uuid.UUID


class ReviewIn(BaseModel):
    id: uuid.UUID
    task_id: uuid.UUID
    decision: Literal["validate", "correct", "reject", "dont_know", "duplicates"]
    reason: str | None = None
    keep: list[uuid.UUID] | None = None  # décision « duplicates » : membres du groupe à garder
    comment: str | None = Field(default=None, max_length=1000)
    edits: dict[str, str] | None = None
    perceived_variety: str | None = None
    duration_ms: int | None = None

    @field_validator("reason")
    @classmethod
    def _reason(cls, v):
        if v is not None and v not in REJECT_REASONS:
            raise ValueError("Motif inconnu")
        return v

    @field_validator("perceived_variety")
    @classmethod
    def _variety(cls, v):
        if v is not None and v not in VARIETIES:
            raise ValueError("Variété inconnue")
        return v


class ReportIn(BaseModel):
    id: uuid.UUID | None = None
    task_id: uuid.UUID | None = None
    target_type: Literal["source", "pair", "sentence"] | None = None
    target_id: uuid.UUID | None = None
    reason: str
    comment: str | None = Field(default=None, max_length=1000)

    @field_validator("reason")
    @classmethod
    def _reason(cls, v):
        if v not in REPORT_REASONS:
            raise ValueError("Motif inconnu")
        return v


class SyncItem(BaseModel):
    id: uuid.UUID
    type: Literal["translation", "text", "review", "report", "skip"]
    payload: dict[str, Any]


class SyncIn(BaseModel):
    items: list[SyncItem] = Field(max_length=50)


class EntryAnswer(BaseModel):
    task_id: uuid.UUID
    answer: str = Field(max_length=2000)


class EntryTestIn(BaseModel):
    answers: list[EntryAnswer]


class JoinCampaignIn(BaseModel):
    code: str
    group_name: str | None = Field(default=None, max_length=100)


class CheckIn(BaseModel):
    text: str = Field(max_length=5000)
    lang: Literal["ses", "fra"] = "ses"
    source: str | None = None


class SplitIn(BaseModel):
    text: str = Field(max_length=50000)


# --- Back-office --------------------------------------------------------------------------


class UserAdminIn(BaseModel):
    roles: list[Literal["contributor", "validator", "linguist", "moderator", "admin"]] | None = None
    status: Literal["active", "suspended"] | None = None
    reason: str | None = None


class StaffIn(BaseModel):
    pseudonym: str
    email: str | None = None
    password: str = Field(min_length=10)
    roles: list[Literal["linguist", "moderator", "admin", "validator", "contributor"]]


class SourceIn(BaseModel):
    lang: Literal["fra", "ses"] = "fra"
    text: str = Field(min_length=1, max_length=300)
    domain: str | None = None
    priority: int = 0
    target_count: int = Field(default=1, ge=1, le=20)
    campaign_id: uuid.UUID | None = None
    license: str | None = None
    mt_output: str | None = None

    @field_validator("domain")
    @classmethod
    def _domain(cls, v):
        if v is not None and v not in DOMAINS:
            raise ValueError("Domaine inconnu")
        return v


class SourcePatch(BaseModel):
    text: str | None = None
    domain: str | None = None
    priority: int | None = None
    target_count: int | None = Field(default=None, ge=1, le=20)
    campaign_id: uuid.UUID | None = None
    active: bool | None = None
    reserved: bool | None = None


class SourceBulk(BaseModel):
    ids: list[uuid.UUID]
    active: bool | None = None
    priority: int | None = None
    domain: str | None = None
    campaign_id: uuid.UUID | None = None


class ControlIn(BaseModel):
    kind: Literal["translate", "review"] = "translate"
    source_lang: Literal["fra", "ses"] = "fra"
    source_text: str = Field(min_length=1, max_length=300)
    domain: str | None = None
    expected_answers: list[str] = []
    tolerance: float = Field(default=0.25, ge=0, le=1)
    shown_translation: str | None = None
    expected_decision: Literal["validate", "reject"] | None = None
    entry_test: bool = False
    active: bool = True


class ControlPatch(BaseModel):
    expected_answers: list[str] | None = None
    tolerance: float | None = Field(default=None, ge=0, le=1)
    shown_translation: str | None = None
    expected_decision: Literal["validate", "reject"] | None = None
    entry_test: bool | None = None
    active: bool | None = None


class GlossaryIn(BaseModel):
    ses_term: str = Field(min_length=1, max_length=200)
    fra_term: str = Field(min_length=1, max_length=200)
    domain: str | None = None
    note: str | None = None


class AuditDecisionIn(BaseModel):
    decision: Literal["validate", "reject", "confirm"]
    reason: str | None = None
    note: str | None = None
    edits: dict[str, str] | None = None
    reserved_test: bool | None = None


class ReportResolveIn(BaseModel):
    status: Literal["resolved", "dismissed"]
    resolution: str | None = None
    deactivate_source: bool = False


class FlagResolveIn(BaseModel):
    status: Literal["resolved", "dismissed"]
    suspend_user: bool = False


class CampaignIn(BaseModel):
    name: str = Field(min_length=2, max_length=200)
    description: str | None = None
    partner: str | None = None
    partner_kind: str | None = None
    domain: str | None = None
    referral_code: str | None = Field(default=None, max_length=20)
    goal_count: int = Field(default=1000, ge=1)
    starts_at: datetime | None = None
    ends_at: datetime | None = None
    params: dict[str, Any] = {}
    active: bool = True


class ExportIn(BaseModel):
    statuses: list[str] | None = None
    varieties: list[str] | None = None
    domains: list[str] | None = None
    types: list[Literal["pair", "mono"]] | None = None
    since: datetime | None = None
    until: datetime | None = None
    corpus_version: str | None = None
    include_test: bool = False
    notes: str | None = None


class SettingsIn(BaseModel):
    values: dict[str, Any]


class LegalIn(BaseModel):
    doc_type: Literal["terms", "license", "privacy", "guide", "faq"]
    version: str = Field(max_length=20)
    lang: Literal["fr", "ses"]
    title: str
    body: str


class MarkTestIn(BaseModel):
    target_type: Literal["pair", "sentence"]
    ids: list[uuid.UUID]
    reserved: bool = True
