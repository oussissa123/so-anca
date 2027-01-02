"""Référentiels fonctionnels (codes stables, libellés côté client via ARB)."""

ROLES = ["contributor", "validator", "linguist", "moderator", "admin"]
BACKOFFICE_ROLES = {"linguist", "moderator", "admin"}

DOMAINS = [
    "vie_quotidienne",
    "sante",
    "agriculture_elevage",
    "education",
    "administration",
    "actualite",
]
DOMAIN_LABELS = {
    "vie_quotidienne": "Vie quotidienne",
    "sante": "Santé",
    "agriculture_elevage": "Agriculture et élevage",
    "education": "Éducation",
    "administration": "Administration",
    "actualite": "Actualité",
}

VARIETIES = ["gao", "tombouctou", "zarma", "other"]
VARIETY_EXPORT = {"gao": "ses-gao", "tombouctou": "ses-tombouctou", "zarma": "dje", "other": "ses-other"}

GENRES = ["dialogue", "recit", "conte", "proverbe", "actualite_locale", "autre"]
AUTHORSHIP = ["own_composition", "oral_tradition"]

AGE_RANGES = ["<18", "18-24", "25-34", "35-49", "50-64", "65+"]

REJECT_REASONS = [
    "bad_translation",
    "not_gao",
    "spelling",
    "french_in_ses",
    "machine_translation",
    "inappropriate",
    "personal_data",
    "other",
]

REPORT_REASONS = ["incomprehensible", "offensive", "erroneous", "other"]

# Cycle de vie (§ 4.1)
ST_SUBMITTED = "submitted"
ST_IN_REVIEW = "in_review"
ST_VALIDATED = "validated"
ST_REJECTED = "rejected"
ST_ARBITRATION = "arbitration"
ST_AUTO_REJECTED = "auto_rejected"
ST_EXPORTED = "exported"
ST_CANCELED = "canceled"  # lot d'import annulé
VALIDATED_STATES = {ST_VALIDATED, ST_EXPORTED}
OPEN_STATES = {ST_SUBMITTED, ST_IN_REVIEW, ST_ARBITRATION}

DECISIONS = ["validate", "correct", "reject", "dont_know"]

LEGAL_DOCS = ["terms", "license", "privacy"]

# Alphabet du sonray de Gao : a b c d e f g h i j k l m n ɲ ŋ o p r s š t u w y z ž
# (pas de q, v, x ; pas de voyelles ouvertes ɛ/ɔ, de voyelles nasales ni d'accents).
SES_LETTERS = "abcdefghijklmnɲŋoprsštuwyzž"

# Caractères spéciaux par défaut (F-CLA-01) : lettres absentes du clavier français — paramétrables en back-office
DEFAULT_SPECIAL_CHARS = ["ɲ", "ŋ", "š", "ž", "Ɲ", "Ŋ", "Š", "Ž"]
DEFAULT_ALPHABET = SES_LETTERS + SES_LETTERS.upper()

BADGES = {
    "first_step": {"label": "Premier pas", "desc": "Première contribution validée"},
    "vol_10": {"label": "Apprenti", "desc": "10 contributions validées"},
    "vol_50": {"label": "Conteur", "desc": "50 contributions validées"},
    "vol_100": {"label": "Griot", "desc": "100 contributions validées"},
    "vol_500": {"label": "Gardien de la langue", "desc": "500 contributions validées"},
    "vol_1000": {"label": "Bibliothèque vivante", "desc": "1 000 contributions validées"},
    "reliable": {"label": "Fiable", "desc": "Fiabilité ≥ 0,90 sur au moins 30 contrôles"},
    "validator": {"label": "Validateur", "desc": "Rôle validateur obtenu"},
    "reviewer_100": {"label": "Œil de lynx", "desc": "100 avis donnés"},
    "streak_7": {"label": "Assidu", "desc": "7 jours actifs d'affilée"},
    "streak_30": {"label": "Infatigable", "desc": "30 jours actifs d'affilée"},
    **{
        f"domain_{d}": {
            "label": f"Expert·e {DOMAIN_LABELS[d]}",
            "desc": f"50 contributions validées en {DOMAIN_LABELS[d].lower()}",
        }
        for d in DOMAINS
    },
}

TARGETS = {"pairs": 50_000, "mono": 100_000, "active_contributors": 300, "agreement": 0.80}
