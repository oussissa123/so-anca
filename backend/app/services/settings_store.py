"""Paramètres modifiables en back-office (F-BO-08), avec valeurs par défaut."""

from typing import Any

from sqlalchemy.orm import Session

from ..constants import DEFAULT_ALPHABET, DEFAULT_SPECIAL_CHARS
from ..models import AppSetting

DEFAULTS: dict[str, Any] = {
    # Validation (RG-01 à RG-03, point ouvert 6)
    "reviews_to_decide": 2,
    "reviews_max_before_arbitration": 3,
    "minor_edit_threshold": 0.10,
    # Fiabilité (RG-10 à RG-12)
    "reliability_window": 200,
    "reliability_control_weight": 0.6,
    "validator_min_validated": 100,
    "validator_grant_score": 0.80,
    "validator_revoke_score": 0.70,
    "suspend_score": 0.50,
    "suspend_min_controls": 30,
    # Distribution (F-TRA-04, F-TRA-05, F-VAL-05)
    "control_rate": 0.05,
    "default_target_count": 1,
    "batch_size": 10,
    "assignment_days": 7,
    "entry_test_size": 10,
    "entry_test_pass_score": 0.5,
    "mono_to_source": True,
    # Limites (RG-20)
    "daily_cap": 200,
    # Contrôles automatiques (§ 4.4)
    "max_chars": 300,
    "min_words": 2,
    "ratio_min": 0.4,
    "ratio_max": 2.5,
    "mt_similarity_threshold": 0.9,
    "min_typing_ms_per_sentence": 3000,
    "burst_window_s": 60,
    "burst_max": 15,
    # Doublons approchés (part des mots communs, 0 à 1)
    "duplicate_warn_threshold": 0.7,  # textes proches montrés au contributeur avant l'envoi
    "duplicate_block_threshold": 0.9,  # refus si l'ancien est validé, sinon groupe de doublons à départager
    # Audit (F-BO-04)
    "audit_sample_rate": 0.05,
    # Saisie (F-CLA-01, F-CLA-02)
    "special_chars": DEFAULT_SPECIAL_CHARS,
    "reference_alphabet": DEFAULT_ALPHABET,
    "legal_versions": {"terms": "1.0", "license": "1.0", "privacy": "1.0"},
    "min_app_version": "1.0.0",
    "maintenance_message": "",
}


def get(db: Session, key: str) -> Any:
    row = db.get(AppSetting, key)
    if row is None:
        return DEFAULTS.get(key)
    return row.value


def get_all(db: Session) -> dict[str, Any]:
    values = dict(DEFAULTS)
    for row in db.query(AppSetting).all():
        values[row.key] = row.value
    return values


def set_many(db: Session, values: dict[str, Any]) -> dict[str, Any]:
    for key, value in values.items():
        if key not in DEFAULTS:
            continue
        row = db.get(AppSetting, key)
        if row is None:
            db.add(AppSetting(key=key, value=value))
        else:
            row.value = value
    db.flush()
    return get_all(db)
