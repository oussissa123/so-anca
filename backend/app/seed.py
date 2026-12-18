"""Jeu de données FICTIF pour l'environnement dev (§ 6.3).

Les chaînes « sonray » générées ici sont factices (assemblages de syllabes) : elles servent uniquement
à peupler les écrans et les tableaux de bord. Elles doivent être remplacées par des données réelles
fournies et validées par les linguistes du projet.
"""

import random
import uuid
from datetime import timedelta

from sqlalchemy import select

from .db import Base, SessionLocal, engine
from .ids import utcnow
from .models import Campaign, CampaignMember, ControlItem, GlossaryEntry, LegalDocument, Pair, SourceSentence, User
from .security import encrypt_phone, hash_password, normalize_phone, phone_hash
from .services import contributions, distribution, workflow
from .services.text import normalize

DEV_TOTP = {"admin": "JBSWY3DPEHPK3PXP", "linguiste": "KRSXG5CTMVRXEZLU", "moderateur": "MFRGGZDFMZTWQ2LK"}
DEV_PASSWORD = "Gao-senni-2026!"

FRENCH = {
    "vie_quotidienne": [
        "Je veux aller au marché ce matin.",
        "Où as-tu mis les clés de la maison ?",
        "Ma mère prépare le repas du soir.",
        "Les enfants jouent devant la porte.",
        "Il fait très chaud aujourd'hui.",
        "Viens boire du thé avec nous.",
        "Le mariage aura lieu samedi prochain.",
        "Combien coûte ce pagne ?",
        "Nous avons rendu visite à nos voisins.",
        "La pirogue traverse le fleuve chaque matin.",
        "Mon frère est revenu de Bamako hier.",
        "Il faut aller chercher de l'eau au puits.",
    ],
    "sante": [
        "L'enfant a de la fièvre depuis deux jours.",
        "Il faut se laver les mains avant de manger.",
        "Le centre de santé ouvre à huit heures.",
        "Dormez sous une moustiquaire chaque nuit.",
        "La sage-femme est arrivée au village.",
        "Buvez beaucoup d'eau quand il fait chaud.",
        "Ma grand-mère a mal aux genoux.",
        "Le vaccin protège les enfants contre la rougeole.",
        "Ce médicament se prend deux fois par jour.",
        "Il tousse beaucoup la nuit.",
    ],
    "agriculture_elevage": [
        "Les pluies ont commencé tôt cette année.",
        "Le riz pousse bien près du fleuve.",
        "Les chèvres sont parties au pâturage.",
        "Il faut vendre deux moutons avant la fête.",
        "Le mil est presque mûr.",
        "Les criquets ont mangé une partie de la récolte.",
        "Le berger conduit le troupeau vers le puits.",
        "Nous allons labourer le champ demain.",
        "La vache a donné beaucoup de lait.",
        "Les semences sont arrivées à la coopérative.",
    ],
    "education": [
        "L'école reprend lundi prochain.",
        "Ma fille sait lire et écrire.",
        "Le maître explique la leçon au tableau.",
        "Les élèves apprennent leurs leçons le soir.",
        "Il a réussi son examen.",
        "Les cahiers sont dans le sac.",
        "Nous apprenons à écrire notre langue.",
        "La bibliothèque est ouverte le mercredi.",
        "Mon fils veut devenir médecin.",
        "Les cours d'alphabétisation commencent après la récolte.",
    ],
    "administration": [
        "Il faut faire une copie de l'acte de naissance.",
        "La mairie est fermée le dimanche.",
        "Apportez votre carte d'identité.",
        "Le chef de village a convoqué une réunion.",
        "Les élections auront lieu le mois prochain.",
        "Remplissez ce formulaire, s'il vous plaît.",
        "Le préfet visitera la commune demain.",
        "La déclaration doit être faite avant la fin du mois.",
        "Où se trouve le bureau de l'état civil ?",
        "Le recensement commence la semaine prochaine.",
    ],
    "actualite": [
        "La radio annonce de fortes pluies pour demain.",
        "Le pont sera réparé avant la saison des pluies.",
        "Une nouvelle route relie Gao à Ansongo.",
        "Le festival de musique commence ce soir.",
        "Le prix du riz a augmenté cette semaine.",
        "L'équipe locale a gagné le match.",
        "Une campagne de vaccination débute lundi.",
        "Le niveau du fleuve monte rapidement.",
        "Les commerçants se sont réunis au grand marché.",
        "Un nouveau centre de santé a ouvert à Bourem.",
    ],
}

TEMPLATES = {
    "vie_quotidienne": (
        ["Mon voisin", "Ma tante", "Le vieux pêcheur", "La commerçante", "Notre famille", "Le jeune berger"],
        [
            "prépare le thé",
            "achète du poisson",
            "reçoit des invités",
            "répare la porte",
            "va chercher du bois",
            "raconte une histoire",
        ],
        ["le soir.", "au marché.", "après la prière.", "avant la nuit.", "chaque vendredi.", "près du fleuve."],
    ),
    "sante": (
        ["L'infirmier", "La mère de l'enfant", "Le guérisseur", "Mon oncle", "La sage-femme", "Le pharmacien"],
        [
            "conseille de boire de l'eau propre",
            "donne les médicaments",
            "parle de la vaccination",
            "soigne une blessure",
            "explique les symptômes du paludisme",
            "prend la température",
        ],
        ["au centre de santé.", "ce matin.", "devant la famille.", "pendant la visite.", "à la radio.", "au village."],
    ),
    "agriculture_elevage": (
        [
            "Le cultivateur",
            "La coopérative",
            "Le jeune éleveur",
            "Les femmes du village",
            "Mon grand-père",
            "Le vétérinaire",
        ],
        [
            "sème le riz",
            "vend les moutons",
            "arrose le jardin",
            "garde les chameaux",
            "récolte les oignons",
            "vaccine les vaches",
        ],
        [
            "au bord du fleuve.",
            "avant les pluies.",
            "au marché de bétail.",
            "cette saison.",
            "avec ses fils.",
            "tôt le matin.",
        ],
    ),
    "education": (
        ["Le maître", "L'élève", "La directrice", "Mon petit frère", "Les étudiants", "Le formateur"],
        [
            "lit un conte",
            "écrit au tableau",
            "apprend l'alphabet",
            "révise ses leçons",
            "pose une question",
            "corrige les cahiers",
        ],
        ["en classe.", "à la maison.", "pendant la récréation.", "le soir.", "avant l'examen.", "à la bibliothèque."],
    ),
    "administration": (
        ["Le maire", "Le secrétaire", "Le chef de quartier", "L'agent recenseur", "La greffière", "Le conseiller"],
        [
            "délivre un certificat",
            "reçoit les habitants",
            "annonce une réunion",
            "vérifie les papiers",
            "enregistre les naissances",
            "signe le document",
        ],
        ["à la mairie.", "lundi prochain.", "devant tout le monde.", "au bureau.", "cette semaine.", "avant midi."],
    ),
    "actualite": (
        [
            "Le journaliste",
            "La radio locale",
            "Le gouvernement",
            "Les commerçants",
            "L'équipe de football",
            "Les jeunes de Gao",
        ],
        [
            "annonce une bonne nouvelle",
            "parle de la crue du fleuve",
            "prépare le festival",
            "discute des prix",
            "fête sa victoire",
            "organisent un nettoyage",
        ],
        ["aujourd'hui.", "depuis hier.", "dans toute la région.", "ce week-end.", "au stade.", "en ville."],
    ),
}


def generated_sources(rng: random.Random, per_domain: int = 50) -> dict[str, list[str]]:
    out = {}
    for d, (subj, verb, comp) in TEMPLATES.items():
        combos = [f"{a} {b} {c}" for a in subj for b in verb for c in comp]
        rng.shuffle(combos)
        out[d] = combos[:per_domain]
    return out


SYLL = [
    "ay",
    "ni",
    "a",
    "ga",
    "koy",
    "boro",
    "ɲaa",
    "ŋa",
    "kaa",
    "fu",
    "hari",
    "ize",
    "ber",
    "haw",
    "nda",
    "se",
    "ka",
    "di",
    "yer",
    "ɲa",
    "bon",
    "dumi",
    "tondi",
    "wayna",
    "kuuru",
    "hiijay",
    "goy",
    "hõ",
    "alman",
    "fari",
    "yaa",
    "mo",
]


def fake_ses(rng: random.Random, words: int | None = None) -> str:
    n = words or rng.randint(3, 8)
    s = " ".join(rng.choice(SYLL) + (rng.choice(SYLL) if rng.random() < 0.3 else "") for _ in range(n))
    return s[0].upper() + s[1:] + "."


LEGAL = {
    "terms": (
        "Conditions d'utilisation",
        """Gao senni firiji est un projet bénévole de collecte de phrases en sonray (songhay de Gao) et en français, destiné à créer un traducteur automatique ouvert.

1. Participation. La participation est libre, gratuite et bénévole. Aucune rémunération n'est versée.
2. Comportement. Vous vous engagez à n'envoyer que des textes dont vous êtes l'auteur·rice ou issus de la tradition orale, sans recopier de texte publié, sans propos injurieux ni données personnelles.
3. Qualité. Les contributions sont relues par d'autres bénévoles. Des phrases de contrôle permettent de mesurer la fiabilité.
4. Compte. Vous pouvez à tout moment supprimer votre compte depuis l'application.
5. Limites. Un plafond quotidien de contributions s'applique pour préserver la qualité.""",
    ),
    "license": (
        "Licence CC BY 4.0 des contributions",
        """En envoyant une contribution, vous acceptez qu'elle soit publiée sous licence Creative Commons Attribution 4.0 International (CC BY 4.0).

Cela signifie que chacun peut réutiliser, modifier et redistribuer le corpus, y compris à des fins commerciales, à condition de citer le projet. Si vous l'acceptez, votre pseudonyme figurera dans la liste des contributeurs du corpus publié.

Les contributions validées restent sous licence même après la suppression de votre compte ; elles sont alors rattachées à un pseudonyme anonymisé.""",
    ),
    "privacy": (
        "Politique de données",
        """Nous collectons uniquement : votre pseudonyme, votre adresse e-mail (pour la connexion), votre numéro de téléphone (chiffré, non vérifié), votre région et les informations de profil que vous déclarez.

- Votre numéro n'est jamais affiché ni partagé ; il est chiffré au repos.
- Dans les corpus publiés, vous apparaissez sous un identifiant non réversible, jamais sous votre pseudonyme ni votre numéro.
- Vous pouvez consulter, corriger, exporter vos données et supprimer votre compte depuis l'application.
- Le traitement est conforme à la loi malienne n° 2013-015 et, pour les personnes résidant dans l'Union européenne, au RGPD.""",
    ),
    "guide": (
        "Guide orthographique",
        """Règles d'écriture (version provisoire — point ouvert n° 1, à fixer avec les linguistes)

1. Écrivez comme vous parlez à Gao, sans mots français.
2. Utilisez les lettres spéciales : ɲ (comme dans « gn »), ŋ (comme dans « ng » de « parking »). La barre au-dessus du clavier les propose.
3. Une phrase par ligne ; commencez par une majuscule et terminez par un point.
4. N'écrivez ni nom complet, ni numéro de téléphone, ni adresse.
5. En cas de doute, passez la phrase : mieux vaut passer que deviner.
6. N'utilisez jamais de traducteur automatique.""",
    ),
    "faq": (
        "Questions fréquentes",
        """Est-ce que je suis payé·e ? Non, toutes les contributions sont bénévoles.

Que deviennent mes phrases ? Elles sont relues par d'autres bénévoles puis intégrées à un corpus ouvert qui servira à entraîner un traducteur sonray–français.

Puis-je contribuer sans internet ? Oui, sur mobile : téléchargez des lots de phrases, travaillez hors connexion, l'envoi se fait au retour du réseau.

Comment devenir validateur·rice ? Après 100 contributions validées et un score de fiabilité d'au moins 0,80.""",
    ),
}


def run(reset: bool = False) -> None:
    if reset:
        Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    db = SessionLocal()
    rng = random.Random(42)
    try:
        if db.scalar(select(User.id).where(User.pseudonym == "admin")):
            print("Jeu de données déjà présent.")
            return
        for doc_type, (title, body) in LEGAL.items():
            db.add(LegalDocument(doc_type=doc_type, version="1.0", lang="fr", title=title, body=body))
            db.add(
                LegalDocument(
                    doc_type=doc_type,
                    version="1.0",
                    lang="ses",
                    title=title,
                    body="[Traduction en sonray à fournir par l'équipe linguistique — point ouvert n° 5]\n\n" + body,
                )
            )
        staff = {}
        for name, roles in (
            ("admin", ["admin", "contributor"]),
            ("linguiste", ["linguist", "validator", "contributor"]),
            ("moderateur", ["moderator", "contributor"]),
        ):
            u = User(
                pseudonym=name,
                email=f"{name}@exemple.org",
                roles=roles,
                password_hash=hash_password(DEV_PASSWORD),
                totp_secret=DEV_TOTP[name],
                profile_done=True,
                entry_test_done=True,
                reliability=1.0,
                variety="gao",
                region="Gao",
                country="ML",
                native_lang="ses",
                lang_levels={"fra": 5, "ses": 5},
            )
            db.add(u)
            staff[name] = u
        db.flush()

        camp = Campaign(
            name="Semaine du sonray — Université de Gao",
            description="Objectif collectif : 500 phrases validées en un mois avec les étudiant·e·s.",
            partner="Université de Gao (fictif)",
            partner_kind="universite",
            referral_code="GAO2026",
            goal_count=500,
            starts_at=utcnow() - timedelta(days=20),
            ends_at=utcnow() + timedelta(days=10),
        )
        camp2 = Campaign(
            name="Radio Koyma — santé",
            description="Phrases du domaine de la santé pour les émissions de prévention.",
            partner="Radio (fictif)",
            partner_kind="radio",
            domain="sante",
            referral_code="RADIO",
            goal_count=200,
            starts_at=utcnow() - timedelta(days=5),
        )
        db.add_all([camp, camp2])
        db.flush()

        extra = generated_sources(rng)
        for domain, sentences in FRENCH.items():
            for i, text in enumerate(sentences + extra[domain]):
                db.add(
                    SourceSentence(
                        lang="fra",
                        text=text,
                        text_normalized=normalize(text, "fra"),
                        domain=domain,
                        origin="manual",
                        license="CC-BY-4.0",
                        priority=rng.randint(0, 3),
                        target_count=1,
                        campaign_id=camp2.id if domain == "sante" and i < 4 else None,
                    )
                )
        # Phrases de contrôle (réponses factices) : test d'entrée, contrôles en tâche, contrôles de validation
        for i in range(14):
            fr = f"Phrase de contrôle numéro {i + 1}, à traduire."
            src = SourceSentence(
                lang="fra",
                text=fr,
                text_normalized=fr,
                domain=rng.choice(list(FRENCH)),
                origin="control",
                is_control=True,
                active=False,
            )
            db.add(src)
            db.flush()
            db.add(
                ControlItem(
                    kind="translate",
                    source_sentence_id=src.id,
                    expected_answers=[fake_ses(rng, 4)],
                    tolerance=0.35,
                    entry_test=i < 10,
                    created_by=staff["linguiste"].id,
                )
            )
        for i in range(6):
            fr = rng.choice(FRENCH["vie_quotidienne"])
            src = SourceSentence(
                lang="fra",
                text=fr,
                text_normalized=fr,
                domain="vie_quotidienne",
                origin="control",
                is_control=True,
                active=False,
            )
            db.add(src)
            db.flush()
            db.add(
                ControlItem(
                    kind="review",
                    source_sentence_id=src.id,
                    shown_translation=("Le marché est grand." if i % 2 else fake_ses(rng)),
                    expected_decision=("reject" if i % 2 else "validate"),
                    created_by=staff["linguiste"].id,
                )
            )
        gloss = [
            ("habu", "marché", "vie_quotidienne"),
            ("hari", "eau", "vie_quotidienne"),
            ("izo", "enfant", "vie_quotidienne"),
            ("fu", "maison", "vie_quotidienne"),
            ("doktoro", "médecin", "sante"),
            ("safari", "médicament", "sante"),
            ("hayni", "mil", "agriculture_elevage"),
            ("haw", "vache", "agriculture_elevage"),
            ("lekkol", "école", "education"),
            ("gaŋ", "fleuve", "actualite"),
        ]
        for ses, fra, dom in gloss:
            db.add(
                GlossaryEntry(
                    ses_term=ses,
                    fra_term=fra,
                    domain=dom,
                    note="Entrée d'exemple (jeu fictif) — à valider par un linguiste",
                    validated_by=staff["linguiste"].id,
                )
            )
        db.flush()

        # Contributeurs fictifs et activité sur 30 jours
        regions = ["Gao", "Bourem", "Ansongo", "Ménaka", "Tombouctou", "Bamako", "Niamey", "Paris"]
        people = []
        for i, pseudo in enumerate(
            [
                "awa.gao",
                "moussa_b",
                "fanta-k",
                "ibrahim.t",
                "aissata",
                "hamadou",
                "mariam.s",
                "oumar_g",
                "kadia",
                "sekou.d",
                "zeinabou",
                "boubacar",
                "hawa_m",
                "yacouba",
                "ramata",
            ]
        ):
            phone = normalize_phone(f"7000{i:04d}", "ML")
            u = User(
                pseudonym=pseudo,
                email=f"{pseudo.replace('_', '.')}@exemple.org",
                phone_hash=phone_hash(phone),
                phone_enc=encrypt_phone(phone),
                phone_country="ML",
                native_lang="ses" if i % 5 else "khq",
                origin={"country": "ML", "region": "Gao", "cercle": "Gao"} if i % 2 else {},
                roles=["contributor"] + (["validator"] if i < 6 else []),
                variety="gao" if i % 5 else "tombouctou",
                region=rng.choice(regions),
                country="ML" if i % 4 else "FR",
                lang_levels={"fra": rng.randint(3, 5), "ses": rng.randint(3, 5)},
                profile_done=True,
                entry_test_done=True,
                reliability=round(rng.uniform(0.72, 0.97), 3),
                credit_opt_in=i % 3 != 0,
                created_at=utcnow() - timedelta(days=rng.randint(5, 50)),
            )
            db.add(u)
            people.append(u)
        db.flush()
        for u in people[:9]:
            db.add(
                CampaignMember(
                    campaign_id=camp.id, user_id=u.id, group_name=rng.choice(["Licence 1", "Licence 2", "Master"])
                )
            )
        db.flush()

        validators = [u for u in people if "validator" in u.roles] + [staff["linguiste"]]
        from .ids import uuid7

        for u in people:
            for _ in range(rng.randint(3, 9)):
                batch = distribution.translate_batch(db, u, "fra-ses", None, 1)
                if not batch["tasks"]:
                    break
                task = batch["tasks"][0]
                res = contributions.submit_translation(
                    db,
                    u,
                    contribution_id=uuid7(),
                    task_id=task["task_id"],
                    text=fake_ses(rng),
                    typing_ms=rng.randint(6000, 40000),
                )
                pair = db.get(Pair, uuid.UUID(res["id"])) if res["status"] == "accepted" else None
                days_ago = rng.randint(0, 28)
                if pair is not None:
                    pair.created_at = pair.ses.created_at = utcnow() - timedelta(
                        days=days_ago, hours=rng.randint(0, 20)
                    )
                    if rng.random() < 0.75:
                        decision = "validate" if rng.random() < 0.85 else "reject"
                        for v in rng.sample([x for x in validators if x.id != u.id], 2):
                            workflow.submit_review(
                                db,
                                v,
                                pair,
                                review_id=uuid7(),
                                decision=decision,
                                reason="spelling" if decision == "reject" else None,
                                duration_ms=rng.randint(4000, 20000),
                            )
                        if pair.validated_at:
                            pair.validated_at = pair.created_at + timedelta(days=1)
            if rng.random() < 0.6:
                contributions.submit_text(
                    db,
                    u,
                    {
                        "id": str(uuid7()),
                        "genre": rng.choice(["conte", "proverbe", "dialogue"]),
                        "domain": rng.choice(list(FRENCH)),
                        "authorship": "oral_tradition",
                        "copy_ack": True,
                        "title": "Texte d'exemple (fictif)",
                        "sentences": [{"ses": fake_ses(rng)} for _ in range(rng.randint(2, 4))],
                    },
                )
        # Profils de démonstration cohérents : les 6 premiers restent validateurs
        for u in people[:6]:
            if "validator" not in u.roles:
                u.roles = [*u.roles, "validator"]
            u.reliability = max(u.reliability, 0.85)
            u.status = "active"
        db.commit()
        print("Jeu de données fictif créé.")
        print(f"  Back-office : admin / linguiste / moderateur — mot de passe {DEV_PASSWORD}")
        print(f"  Secrets TOTP de dev : {DEV_TOTP}")
        print("  Contributeur de test : awa.gao@exemple.org (validatrice) — code de connexion renvoyé en dev")
    finally:
        db.close()


if __name__ == "__main__":
    import sys

    run(reset="--reset" in sys.argv)
