"""Suppression complète d'un compte (F-INS-06, droit à l'effacement).

Le compte et toutes les données personnelles sont effacés. Les textes produits (phrases, traductions,
corrections, avis — et plus tard les enregistrements audio) restent dans le corpus sous licence, rattachés au
compte « système » : plus aucun lien ne permet de remonter à la personne.
"""

import uuid

from sqlalchemy import delete, update
from sqlalchemy.orm import Session

from ..models import (
    Assignment,
    AuditItem,
    AuditLog,
    BadgeAward,
    CampaignMember,
    Consent,
    ControlItem,
    ControlResult,
    Device,
    Document,
    DuplicateGroup,
    Export,
    GlossaryEntry,
    ImportBatch,
    ModerationFlag,
    Notification,
    OtpChallenge,
    Pair,
    RefreshToken,
    Report,
    Review,
    Sentence,
    SentenceVersion,
    SyncReceipt,
    User,
)
from ..security import email_hash
from . import audit

SYSTEM_USER_ID = uuid.UUID("00000000-0000-7000-8000-000000000001")
SYSTEM_PSEUDONYM = "systeme"

# Colonnes qui rattachent une production (texte, décision…) à son auteur : reprises par le compte système
_REASSIGN = [
    (Sentence, Sentence.created_by),
    (Pair, Pair.created_by),
    (SentenceVersion, SentenceVersion.author_id),
    (Document, Document.contributor_id),
    (Review, Review.reviewer_id),
    (ImportBatch, ImportBatch.created_by),
    (Export, Export.created_by),
    (AuditItem, AuditItem.decided_by),
    (Report, Report.resolved_by),
    (GlossaryEntry, GlossaryEntry.validated_by),
    (ControlItem, ControlItem.created_by),
    (DuplicateGroup, DuplicateGroup.resolved_by),
]
# Données propres à la personne : effacées
_DELETE = [
    (Consent, Consent.user_id),
    (RefreshToken, RefreshToken.user_id),
    (Device, Device.user_id),
    (CampaignMember, CampaignMember.user_id),
    (ControlResult, ControlResult.user_id),
    (Assignment, Assignment.user_id),
    (SyncReceipt, SyncReceipt.user_id),
    (BadgeAward, BadgeAward.user_id),
    (ModerationFlag, ModerationFlag.user_id),
    (Notification, Notification.user_id),
]


def system_user(db: Session) -> User:
    u = db.get(User, SYSTEM_USER_ID)
    if u is None:
        u = User(
            id=SYSTEM_USER_ID,
            pseudonym=SYSTEM_PSEUDONYM,
            roles=[],
            status="system",
            profile_done=True,
            entry_test_done=True,
            reliability=0.5,
        )
        db.add(u)
        db.flush()
    return u


def delete_account(db: Session, user: User, actor_id: uuid.UUID | None = None, reason: str = "user_request") -> None:
    if user.id == SYSTEM_USER_ID:
        raise ValueError("le compte système ne se supprime pas")
    uid = user.id
    system = system_user(db)
    for model, col in _REASSIGN:
        db.execute(
            update(model).where(col == uid).values({col.key: system.id}),
            execution_options={"synchronize_session": False},
        )
    db.execute(
        update(AuditLog).where(AuditLog.actor_id == uid).values(actor_id=None),
        execution_options={"synchronize_session": False},
    )
    db.execute(
        update(Report).where(Report.user_id == uid).values(user_id=None),
        execution_options={"synchronize_session": False},
    )
    for model, col in _DELETE:
        db.execute(delete(model).where(col == uid), execution_options={"synchronize_session": False})
    if user.email:
        db.execute(
            delete(OtpChallenge).where(OtpChallenge.email_hash == email_hash(user.email)),
            execution_options={"synchronize_session": False},
        )
    audit.log(db, actor_id if actor_id != uid else None, "user.delete", f"user:{uid}", reason=reason)
    db.flush()
    db.delete(user)
    db.flush()
    db.expire_all()


def is_system(user_id: uuid.UUID | None) -> bool:
    return user_id == SYSTEM_USER_ID
