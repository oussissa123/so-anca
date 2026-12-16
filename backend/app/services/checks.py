"""Contrôles automatiques à la soumission (§ 4.4) et aide à la saisie (F-CLA-02/03)."""

import re
from dataclasses import dataclass, field
from functools import lru_cache

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..constants import ST_AUTO_REJECTED, ST_CANCELED, ST_REJECTED
from ..models import Pair, Sentence
from . import settings_store
from .text import norm_key, normalize, similarity, word_count

# Mots français fréquents et peu ambigus avec le sonray (les mots courts partagés sont exclus).
FRENCH_WORDS = set(
    [
        "le",
        "les",
        "des",
        "est",
        "une",
        "pour",
        "dans",
        "avec",
        "que",
        "qui",
        "pas",
        "mais",
        "sur",
        "nous",
        "vous",
        "ils",
        "elle",
        "elles",
        "sont",
        "cette",
        "ces",
        "mon",
        "ton",
        "son",
        "mes",
        "tes",
        "ses",
        "notre",
        "votre",
        "leur",
        "leurs",
        "très",
        "aussi",
        "comme",
        "être",
        "avoir",
        "fait",
        "tout",
        "tous",
        "plus",
        "aux",
        "du",
        "au",
        "il",
        "je",
        "tu",
        "par",
        "faire",
        "peut",
        "bien",
        "sans",
        "encore",
        "quand",
        "alors",
        "donc",
        "chez",
        "entre",
        "même",
        "après",
        "avant",
        "depuis",
        "toujours",
        "jamais",
        "rien",
        "quelque",
        "chose",
        "personne",
        "enfant",
        "enfants",
        "maison",
        "travail",
        "aujourd'hui",
        "demain",
        "hier",
        "merci",
        "bonjour",
        "veux",
        "voulez",
        "aller",
        "marché",
        "eau",
        "manger",
        "dire",
        "était",
        "avait",
        "ont",
        "été",
        "une",
        "vais",
        "va",
        "allons",
        "allez",
        "parce",
        "pourquoi",
        "comment",
        "combien",
        "où",
        "ici",
        "voilà",
        "cela",
        "ceci",
        "beaucoup",
        "peu",
        "trop",
        "père",
        "mère",
        "frère",
        "soeur",
        "sœur",
        "homme",
        "femme",
        "jour",
        "nuit",
        "temps",
        "année",
        "ans",
    ]
)

PHONE_RE = re.compile(r"(?<!\d)(?:\+|00)?\d(?:[\s.\-]?\d){7,13}(?!\d)")
EMAIL_RE = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")


@dataclass
class CheckResult:
    normalized: str
    blocking: str | None = None  # motif bloquant → écartée_auto
    flags: list[str] = field(default_factory=list)  # signalements au validateur
    warnings: list[str] = field(default_factory=list)  # avertissements non bloquants (client)


def french_ratio(text: str) -> tuple[int, float]:
    words = [w.strip(".,;:!?…\"'()«»").lower() for w in text.split()]
    words = [w for w in words if w]
    if not words:
        return 0, 0.0
    hits = sum(1 for w in words if w in FRENCH_WORDS)
    return hits, hits / len(words)


@lru_cache
def _fasttext():  # pragma: no cover - modèle facultatif
    path = get_settings().fasttext_model_path
    if not path:
        return None
    try:
        import fasttext  # type: ignore

        return fasttext.load_model(path)
    except Exception:
        return None


def looks_french(text: str) -> bool:
    hits, ratio = french_ratio(text)
    if hits >= 2 and ratio >= 0.5:
        return True
    model = _fasttext()
    if model is not None:  # pragma: no cover
        labels, probs = model.predict(text.replace("\n", " "))
        return labels[0] == "__label__fr" and probs[0] > 0.85 and hits >= 1
    return False


def outside_alphabet(text: str, alphabet: str) -> list[str]:
    allowed = set(alphabet)
    bad = sorted({c for c in text if c.isalpha() and c not in allowed})
    return bad


def has_personal_data(text: str) -> bool:
    return bool(PHONE_RE.search(text) or EMAIL_RE.search(text))


def basic_checks(db: Session, text: str, lang: str, *, source_text: str | None = None) -> CheckResult:
    """Contrôles communs à une phrase saisie (bloquants + signalements)."""
    cfg = settings_store.get_all(db)
    norm = normalize(text, lang)
    res = CheckResult(normalized=norm)
    if not norm:
        res.blocking = "empty"
        return res
    if source_text is not None and normalize(source_text, lang).lower() == norm.lower():
        res.blocking = "identical_to_source"
        return res
    if len(norm) > cfg["max_chars"]:
        res.blocking = "too_long"
        return res
    if word_count(norm) < cfg["min_words"]:
        res.blocking = "too_short"
        return res
    if lang == "ses":
        if looks_french(norm):
            res.blocking = "french_in_ses"
            return res
        bad = outside_alphabet(norm, cfg["reference_alphabet"])
        if bad:
            res.warnings.append("outside_alphabet:" + "".join(bad))
        hits, _ = french_ratio(norm)
        if hits:
            res.warnings.append("french_words")
    if has_personal_data(norm):
        res.flags.append("personal_data")
    return res


def length_ratio_flag(db: Session, ses: str, fra: str) -> str | None:
    lo, hi = settings_store.get(db, "ratio_min"), settings_store.get(db, "ratio_max")
    if not fra:
        return None
    ratio = len(ses) / max(1, len(fra))
    if ratio < lo or ratio > hi:
        return "length_ratio"
    return None


def mt_flag(db: Session, translation: str, mt_output: str | None) -> str | None:
    if not mt_output:
        return None
    if similarity(translation, mt_output) >= settings_store.get(db, "mt_similarity_threshold"):
        return "mt_suspected"
    return None


DEAD = (ST_REJECTED, ST_AUTO_REJECTED, ST_CANCELED)


def is_duplicate_ses(db: Session, text: str, exclude_id=None) -> bool:
    key = norm_key(text, "ses")
    q = select(Sentence.id).where(Sentence.norm_key == key, Sentence.status.not_in(DEAD))
    if exclude_id is not None:
        q = q.where(Sentence.id != exclude_id)
    return db.execute(q.limit(1)).first() is not None


def is_duplicate_pair(db: Session, ses: str, fra: str) -> bool:
    ks, kf = norm_key(ses, "ses"), norm_key(fra, "fra")
    q = (
        select(Pair.id)
        .join(Sentence, Sentence.id == Pair.ses_sentence_id)
        .where(Sentence.norm_key == ks, Pair.status.not_in(DEAD))
    )
    for (pid,) in db.execute(q).all():
        pair = db.get(Pair, pid)
        if pair and pair.fra.norm_key == kf:
            return True
    return False
