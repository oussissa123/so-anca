"""Normalisation, découpage en phrases, distance d'édition."""

import hashlib
import re
import unicodedata

APOSTROPHES = "’‘ʼʻ`´′ʹ"
# Variantes et sosies de ɲ / ŋ rencontrés sur les claviers (§ 4.4)
SES_VARIANTS = {
    "ñ": "ɲ",
    "Ñ": "Ɲ",
    "ɳ": "ɲ",
    "ƞ": "ŋ",
    "Ƞ": "Ŋ",
    "η": "ŋ",
    "Ν": "Ŋ",  # rare : N grec
    "ǹ": "ŋ",
}


def normalize(text: str, lang: str = "ses") -> str:
    """NFC, apostrophes unifiées, variantes de ɲ/ŋ (sonray), espaces normalisés."""
    t = unicodedata.normalize("NFC", text or "")
    for a in APOSTROPHES:
        t = t.replace(a, "'")
    if lang == "ses":
        for src, dst in SES_VARIANTS.items():
            t = t.replace(src, dst)
    t = t.replace(" ", " ").replace(" ", " ").replace("\t", " ")
    t = re.sub(r"[ ]{2,}", " ", t)
    t = re.sub(r" +([,.;:!?…)])", r"\1", t) if lang == "ses" else re.sub(r" +([,.)])", r"\1", t)
    t = re.sub(r"\s*\n\s*", " ", t)
    return t.strip()


def norm_key(text: str, lang: str) -> str:
    """Clé de doublon exact après normalisation (casse et ponctuation finale ignorées)."""
    t = normalize(text, lang).lower()
    t = re.sub(r"[.!?…]+$", "", t).strip()
    return hashlib.sha256(f"{lang}:{t}".encode()).hexdigest()


_SPLIT = re.compile(r"(?<=[.!?…])\s+|\n+")


def split_sentences(text: str) -> list[str]:
    """Découpage automatique (F-SAI-02) sur la ponctuation forte et les retours à la ligne."""
    parts = [p.strip() for p in _SPLIT.split(text or "")]
    return [p for p in parts if p]


def word_count(text: str) -> int:
    return len([w for w in re.split(r"\s+", text.strip()) if re.search(r"\w", w)])


def levenshtein(a: str, b: str) -> int:
    if a == b:
        return 0
    if len(a) < len(b):
        a, b = b, a
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def edit_ratio(a: str, b: str) -> float:
    """Distance d'édition relative (0 = identique, 1 = totalement différent)."""
    a, b = a.strip(), b.strip()
    longest = max(len(a), len(b))
    if longest == 0:
        return 0.0
    return levenshtein(a, b) / longest


def similarity(a: str, b: str) -> float:
    return 1.0 - edit_ratio(normalize(a, "fra").lower(), normalize(b, "fra").lower())
