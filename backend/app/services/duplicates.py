"""Détection des doublons approchés (mots communs) et groupes de doublons à départager.

Similarité de deux phrases d'une même langue : part des mots distincts communs,
|A ∩ B| / max(|A|, |B|), entre 0 et 1. Pour une contribution avec traduction, on retient le meilleur
score des deux côtés (sonray et/ou français).

Deux seuils réglables en back-office :
- ``duplicate_warn_threshold`` : les textes proches sont montrés au contributeur avant l'envoi ;
- ``duplicate_block_threshold`` : si le texte proche est déjà validé, l'envoi est refusé ; sinon les
  contributions forment un groupe de doublons, présenté d'un bloc à un validateur qui garde l'une, plusieurs
  ou toutes.

La comparaison porte sur toute la base (validé ou non, hors rejeté/annulé). Vérification et écriture se font
sous un verrou transactionnel (PostgreSQL) pour que deux envois simultanés se voient mutuellement.
"""

import math
import re
import uuid
from dataclasses import dataclass, field

from sqlalchemy import delete, func, or_, select, text, update
from sqlalchemy.orm import Session

from ..constants import ST_AUTO_REJECTED, ST_CANCELED, ST_REJECTED, VALIDATED_STATES
from ..errors import ApiError
from ..ids import iso, utcnow
from ..models import Assignment, DuplicateGroup, Pair, Sentence, SentenceToken, User
from . import notifications, settings_store
from .text import normalize

DEAD = (ST_REJECTED, ST_AUTO_REJECTED, ST_CANCELED)
_WORD = re.compile(r"\w+(?:'\w+)*")
_LOCK_KEY = 0x6753_4644  # « gSFD » : verrou applicatif des écritures de contributions
MAX_CANDIDATES = 300

Target = Pair | Sentence


def tokens(text_: str, lang: str) -> set[str]:
    return {w[:60] for w in _WORD.findall(normalize(text_ or "", lang).lower())}


def similarity(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    return len(a & b) / max(len(a), len(b))


def lock(db: Session) -> None:
    """Sérialise vérification + écriture des contributions jusqu'à la fin de la transaction."""
    if db.get_bind().dialect.name == "postgresql":
        db.execute(text("SELECT pg_advisory_xact_lock(:k)"), {"k": _LOCK_KEY})


def index_sentence(db: Session, s: Sentence) -> None:
    """(Ré)indexe les mots du texte courant d'une phrase."""
    db.execute(delete(SentenceToken).where(SentenceToken.sentence_id == s.id))
    for tok in tokens(s.current_text, s.lang):
        db.add(SentenceToken(sentence_id=s.id, token=tok, lang=s.lang))
    db.flush()


def thresholds(db: Session) -> tuple[float, float]:
    warn = float(settings_store.get(db, "duplicate_warn_threshold"))
    block = float(settings_store.get(db, "duplicate_block_threshold"))
    return warn, max(block, warn)


def target_type(t: Target) -> str:
    return "pair" if isinstance(t, Pair) else "sentence"


@dataclass
class Match:
    target: Target
    score: float

    @property
    def validated(self) -> bool:
        return self.target.status in VALIDATED_STATES


@dataclass
class Assessment:
    warn: float
    block: float
    matches: list[Match] = field(default_factory=list)  # score ≥ warn, du plus proche au moins proche

    @property
    def blocking(self) -> list[Match]:
        """Doublon d'un texte déjà validé : envoi refusé."""
        return [m for m in self.matches if m.score >= self.block and m.validated]

    @property
    def to_group(self) -> list[Match]:
        """Doublon d'un texte encore en cours : groupe à départager."""
        return [m for m in self.matches if m.score >= self.block and not m.validated]


def _candidates(db: Session, toks: set[str], lang: str, warn: float) -> dict[uuid.UUID, int]:
    if not toks:
        return {}
    need = max(1, math.ceil(warn * len(toks) - 1e-9))
    q = (
        select(SentenceToken.sentence_id, func.count())
        .join(Sentence, Sentence.id == SentenceToken.sentence_id)
        .where(SentenceToken.lang == lang, SentenceToken.token.in_(sorted(toks)), Sentence.status.not_in(DEAD))
        .group_by(SentenceToken.sentence_id)
        .having(func.count() >= need)
        .order_by(func.count().desc())
        .limit(MAX_CANDIDATES)
    )
    return {sid: n for sid, n in db.execute(q)}


def assess(
    db: Session,
    sides: dict[str, str],
    *,
    exclude: set[uuid.UUID] | None = None,
) -> Assessment:
    """Cherche les contributions proches. ``sides`` : {"ses": texte, "fra": texte} (un seul côté possible).

    ``exclude`` : identifiants de cibles (paires ou phrases) à ignorer — la contribution elle-même.
    """
    warn, block = thresholds(db)
    out = Assessment(warn=warn, block=block)
    exclude = exclude or set()
    best: dict[tuple[str, uuid.UUID], Match] = {}
    for lang, txt in sides.items():
        if not txt:
            continue
        mine = tokens(txt, lang)
        cands = _candidates(db, mine, lang, warn)
        if not cands:
            continue
        sentences = {s.id: s for s in db.scalars(select(Sentence).where(Sentence.id.in_(list(cands))))}
        paired = [sid for sid, s in sentences.items() if s.in_pair]
        pair_of: dict[uuid.UUID, Pair] = {}
        if paired:
            for p in db.scalars(
                select(Pair).where(
                    or_(Pair.ses_sentence_id.in_(paired), Pair.fra_sentence_id.in_(paired)), Pair.status.not_in(DEAD)
                )
            ):
                pair_of[p.ses_sentence_id] = p
                pair_of[p.fra_sentence_id] = p
        for sid, s in sentences.items():
            score = similarity(mine, tokens(s.current_text, lang))
            if score < warn:
                continue
            t: Target | None = pair_of.get(sid) if s.in_pair else s
            if t is None or t.id in exclude:
                continue
            key = (target_type(t), t.id)
            if key not in best or best[key].score < score:
                best[key] = Match(t, round(score, 3))
    out.matches = sorted(best.values(), key=lambda m: (-m.score, not m.validated))
    return out


def match_view(m: Match) -> dict:
    t = m.target
    is_pair = isinstance(t, Pair)
    return {
        "type": "pair" if is_pair else "mono",
        "id": str(t.id),
        "ses": t.ses.current_text if is_pair else t.current_text,
        "fra": t.fra.current_text if is_pair else None,
        "status": t.status,
        "validated": m.validated,
        "score": m.score,
    }


def assessment_view(a: Assessment, limit: int = 10) -> dict:
    return {
        "warn_threshold": a.warn,
        "block_threshold": a.block,
        "matches": [match_view(m) for m in a.matches[:limit]],
        "blocked": bool(a.blocking),
        "grouped": bool(a.to_group) and not a.blocking,
    }


def refuse_if_blocking(a: Assessment) -> None:
    if a.blocking:
        raise ApiError(
            409,
            "duplicate",
            "Un texte très proche est déjà validé : cette contribution serait un doublon.",
            duplicates=assessment_view(a),
        )


# --- Groupes de doublons --------------------------------------------------------------------


def members(db: Session, group_id: uuid.UUID) -> list[Target]:
    pairs = list(db.scalars(select(Pair).where(Pair.dup_group_id == group_id).order_by(Pair.created_at)))
    monos = list(
        db.scalars(
            select(Sentence)
            .where(Sentence.dup_group_id == group_id, Sentence.in_pair.is_(False))
            .order_by(Sentence.created_at)
        )
    )
    return sorted([*pairs, *monos], key=lambda t: t.created_at)


def join_group(db: Session, t: Target, matches: list[Match]) -> DuplicateGroup | None:
    """Rassemble ``t`` et ses sosies (et les groupes auxquels ils appartiennent déjà) en un seul groupe ouvert."""
    others = [m.target for m in matches if m.target.id != t.id and m.target.status not in VALIDATED_STATES]
    if not others:
        return None
    group_ids = {x.dup_group_id for x in [t, *others] if x.dup_group_id}
    groups = [g for g in (db.get(DuplicateGroup, gid) for gid in group_ids) if g and g.status == "open"]
    group = min(groups, key=lambda g: g.created_at) if groups else None
    if group is None:
        group = DuplicateGroup()
        db.add(group)
        db.flush()
    absorbed = [g for g in groups if g.id != group.id]
    for g in absorbed:
        for m in members(db, g.id):
            m.dup_group_id = group.id
        g.status = "merged"
        g.resolved_at = utcnow()
    for x in [t, *others]:
        x.dup_group_id = group.id
    # Une réservation de validation en cours pour l'ancien groupe n'a plus d'objet
    _expire_group_assignments(db, [group.id, *[g.id for g in absorbed]])
    db.flush()
    return group


def leave_group(db: Session, t: Target) -> None:
    """Retire ``t`` de son groupe ; un groupe réduit à un seul membre est dissous."""
    gid = t.dup_group_id
    if gid is None:
        return
    t.dup_group_id = None
    db.flush()
    rest = members(db, gid)
    if len(rest) <= 1:
        for m in rest:
            m.dup_group_id = None
        g = db.get(DuplicateGroup, gid)
        if g and g.status == "open":
            g.status = "dissolved"
            g.resolved_at = utcnow()
        _expire_group_assignments(db, [gid])
    db.flush()


def _expire_group_assignments(db: Session, group_ids: list[uuid.UUID]) -> None:
    db.execute(
        update(Assignment)
        .where(Assignment.item_type == "dup_group", Assignment.item_id.in_(group_ids), Assignment.status == "reserved")
        .values(status="expired")
    )


def group_authors(db: Session, group_id: uuid.UUID) -> set[uuid.UUID]:
    from .workflow import version_authors

    out: set[uuid.UUID] = set()
    for m in members(db, group_id):
        out |= version_authors(m)
    return out


def group_payload(db: Session, a: Assignment, group: DuplicateGroup, expires) -> dict:
    items = []
    for m in members(db, group.id):
        is_pair = isinstance(m, Pair)
        items.append(
            {
                "type": "pair" if is_pair else "mono",
                "id": str(m.id),
                "ses": m.ses.current_text if is_pair else m.current_text,
                "fra": m.fra.current_text if is_pair else None,
                "origin_lang": m.origin_lang if is_pair else "ses",
                "status": m.status,
                "validated": m.status in VALIDATED_STATES,
                "domain": m.domain,
                "created_at": iso(m.created_at),
            }
        )
    return {
        "task_id": str(a.id),
        "kind": "review",
        "target_type": "duplicates",
        "group_id": str(group.id),
        "members": items,
        "expires_at": iso(expires),
    }


def resolve_group(db: Session, user: User, group: DuplicateGroup, keep: list[uuid.UUID]) -> dict:
    """Décision du validateur : les membres gardés repartent en validation normale, les autres sont rejetés
    comme doublons. Les membres déjà validés sont toujours gardés."""
    from .workflow import set_status

    if group.status != "open":
        return {"status": group.status}
    ms = members(db, group.id)
    if user.id in group_authors(db, group.id):
        raise ApiError(403, "own_contribution", "Un validateur ne peut pas départager ses propres contributions.")
    keep_set = {uuid.UUID(str(k)) for k in keep or []}
    keep_set |= {m.id for m in ms if m.status in VALIDATED_STATES}
    if not keep_set & {m.id for m in ms}:
        raise ApiError(422, "keep_required", "Gardez au moins une des contributions.")
    now = utcnow()
    kept, dropped = [], []
    for m in ms:
        m.dup_group_id = None
        if m.id in keep_set:
            kept.append(str(m.id))
            continue
        dropped.append(str(m.id))
        set_status(m, ST_REJECTED)
        m.reject_reason = "duplicate"
        m.decided_at = now
        m.validated_at = None
        if isinstance(m, Pair):
            for s in (m.ses, m.fra):
                s.decided_at = now
                s.reject_reason = "duplicate"
            if m.source_sentence_id:
                from ..models import SourceSentence

                src = db.get(SourceSentence, m.source_sentence_id)
                if src and src.completed_count > 0:
                    src.completed_count -= 1
        if m.created_by:
            preview = (m.ses.current_text if isinstance(m, Pair) else m.current_text)[:60]
            notifications.notify(
                db,
                m.created_by,
                "rejected",
                "Contribution non retenue",
                f"« {preview} » : doublon d'une autre contribution",
                target_id=m.id,
                reason="duplicate",
            )
    group.status = "resolved"
    group.resolved_by = user.id
    group.resolved_at = now
    group.kept = kept
    db.flush()
    return {"status": "resolved", "kept": kept, "rejected": dropped}
