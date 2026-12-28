# Gao senni firiji — Système de collecte sonray ↔ français

Implémentation de l'**étape 1** de la [spécification](specification-systeme-collecte.md) : application mobile et web de
collecte (Flutter), back-office (Flutter web) et API (FastAPI) pour constituer un corpus ouvert songhay de Gao
(koyraboro senni, `ses`) ↔ français. Toutes les contributions sont bénévoles (aucun paiement).

```
backend/   API FastAPI · SQLAlchemy 2 · Alembic · Celery · PostgreSQL 16 · Redis · S3 (MinIO)
client/    Flutter 3 : app contributeur (lib/main.dart) + back-office (lib/main_backoffice.dart)
deploy/    Caddyfile (reverse proxy, TLS automatique)
docs/      charte graphique « soŋayca » (logo, couleurs, typographie)
docker-compose.yml   environnement complet
```

## Démarrage rapide (dev, sans Docker)

```bash
cd backend
uv sync
GSF_DATABASE_URL=sqlite:///./data/dev.db uv run python -m app.cli seed      # jeu FICTIF
GSF_DATABASE_URL=sqlite:///./data/dev.db uv run uvicorn app.main:app --port 8700
```

```bash
cd client
flutter pub get && dart run build_runner build
flutter run -d chrome --dart-define=API_BASE=http://localhost:8700/api/v1                          # app contributeur
flutter run -d chrome -t lib/main_backoffice.dart --dart-define=API_BASE=http://localhost:8700/api/v1  # back-office
flutter run -d <android> --dart-define=API_BASE=http://10.0.2.2:8700/api/v1                       # Android (émulateur)
```

Comptes du jeu de démonstration (fictif) :

| Interface | Identifiant | Secret |
|---|---|---|
| App | `awa.gao@exemple.org` (validatrice) | code de connexion affiché à l'écran en dev |
| Back-office | `admin`, `linguiste`, `moderateur` | mot de passe `Gao-senni-2026!` + TOTP (secrets affichés par `seed`) |

Code TOTP de dev : `uv run python -c "import pyotp;print(pyotp.TOTP('JBSWY3DPEHPK3PXP').now())"`.

## Avec Docker Compose (staging / prod sur VM)

```bash
cp .env.example .env    # remplacer TOUS les secrets
docker compose up -d --build
docker compose exec api python -m app.cli create-admin mon.pseudo --email moi@exemple.org
```

App contributeur sur `/`, back-office sur `/admin/`, API sur `/api/v1` (OpenAPI : `/api/v1/docs`).
En production : `GSF_ENV=prod`, `GSF_OTP_DEBUG_RETURN_CODE=false`, `SITE_ADDRESS=collecte.exemple.org` (TLS Caddy),
envoi réel des codes par e-mail (`GSF_EMAIL_PROVIDER=smtp` + `GSF_SMTP_*`, voir `.env.example`).

### Inscription et connexion

La connexion se fait par **code à usage unique envoyé par e-mail** (pas de SMS, pas de mot de passe). Le profil
demande ensuite : pseudonyme, variété, **téléphone obligatoire mais non vérifié** (pays choisi puis numéro validé
pour ce pays avec libphonenumber, côté app et API ; non unique — un numéro partagé est signalé à la modération),
pays et région de résidence, **langue natale**, niveaux, et une **origine facultative** (pays, région,
département/cercle, commune, village). Les pays sont des codes ISO 3166-1 alpha-2.

### Premiers validateurs (amorçage)

Aucun validateur n'existe d'office en production : le `seed` (validateurs fictifs, `linguiste`…) est réservé au dev.
La garde `validator` accepte les rôles `validator` **ou** `linguist`, et `admin` passe toujours (`User.has_role`).

1. **Admin** — `python -m app.cli create-admin <pseudo> --email <adresse>` (rôles `admin` + `contributor`,
   fiabilité 1.0). L'adresse est mise en minuscules, comme à la connexion par code, et doit être libre.
2. **Linguistes / modérateurs** — créés par l'admin dans le back-office (`POST /admin/staff`, rôles au choix dont
   `linguist` ou `validator` ; même normalisation de l'e-mail). Le linguiste tranche les arbitrages (RG-05) et l'audit hebdomadaire de 5 % (RG-06).
3. **Validateurs de confiance** (facultatif) — l'admin ajoute le rôle `validator` à un contributeur existant
   (`PATCH /admin/users/{id}`, journalisé), par exemple quelques locuteurs connus dès le lancement.
4. **Attribution automatique (RG-11)** — `services/reliability.py` donne le rôle `validator` dès que la fiabilité
   atteint `validator_grant_score` (0,80) **et** que le contributeur a `validator_min_validated` (100)
   contributions validées ; retrait sous `validator_revoke_score` (0,70), sauf admin/linguiste. Seuils réglables
   dans les paramètres du back-office. La fiabilité combine les phrases de contrôle (réponse connue) et l'accord
   avec les décisions finales — décisions prises au départ par le personnel des étapes 1 à 3.

**Comment l'admin (ou un linguiste) valide :**

- **Dans l'app contributeur**, comme un validateur : se connecter avec l'e-mail du compte (code envoyé par e-mail) ;
  le compte existant est retrouvé par son adresse, et l'onglet de vérification (`/tasks/review`) est ouvert car
  `is_validator` est vrai. Ses avis comptent comme ceux d'un validateur ordinaire.
- **Dans le back-office**, en décision définitive : écran *Qualité → File d'audit linguiste* (arbitrages, audit
  5 %, signalements), qui appelle `POST /admin/audit/{id}/decide` (garde `linguist`, l'admin passe).

Lancement conseillé : créer l'admin, puis un ou deux linguistes, éventuellement quelques validateurs de confiance,
et laisser l'attribution automatique prendre le relais.

## Doublons, modification et suppression

**Doublons approchés** (`backend/app/services/duplicates.py`). Deux phrases d'une même langue se ressemblent
selon la part de mots distincts communs, `|A ∩ B| / max(|A|, |B|)` (0 à 1) ; pour une contribution avec
traduction, on garde le meilleur score des deux côtés (sonray et/ou français ; pour une traduction guidée, seul le
côté traduit compare). La recherche passe par un index inversé des mots (`sentence_token`) et porte sur toute la
base, validée ou non (hors rejetée/annulée). Deux seuils dans *Paramètres → Doublons* du back-office :

| Paramètre | Défaut | Effet |
|---|---|---|
| `duplicate_warn_threshold` | 0,70 | les textes proches sont montrés au contributeur avant l'envoi (`POST /tools/duplicates`) |
| `duplicate_block_threshold` | 0,90 | si le texte proche est **validé** : envoi refusé (`auto_rejected`, motif `duplicate`) ; sinon la contribution est acceptée et rejoint un **groupe de doublons** avec ses sosies (groupes fusionnés : 2 membres ou plus) |

Un groupe ouvert sort de la validation normale : il est remis d'un bloc à **un** validateur (jamais l'un des
auteurs), qui coche les contributions à garder (`decision: "duplicates"`, `keep: [...]`). Les autres sont
rejetées comme doublons, les gardées repartent en validation normale. Vérification et écriture sont sérialisées
par un verrou transactionnel PostgreSQL (`pg_advisory_xact_lock`) : deux envois simultanés se voient.

**Modifier / supprimer ses contributions** (historique de l'app et du site) : tant qu'une contribution n'est pas
validée (envoyée, en validation, en arbitrage, rejetée), son auteur peut la modifier (`PATCH
/me/contributions/{pair|mono}/{id}` : contrôles et doublons rejoués, nouvelle version, révision + 1, la
validation repart de zéro) ou la supprimer (`DELETE`, définitif). Traduction guidée : seule la traduction se modifie.

**Suppression du compte** (`DELETE /me`, profil → *Mes données et suppression du compte*, ou par l'admin) : la
ligne du compte et toutes les données personnelles (e-mail, téléphone, profil, consentements, appareils,
jetons, badges, notifications, résultats de contrôle…) sont effacées. Les textes produits (phrases,
traductions, corrections, avis — et plus tard l'audio) restent dans le corpus, rattachés au compte technique
`systeme` (`services/accounts.py`), exclu des classements et de la liste des comptes.

## Charte graphique

Identité « soŋayca » : logo circulaire inspiré de la case ronde sonray (agriculture, élevage, pêche), palette
banco / fleuve / mil / bourgou / sable, titres en Charis Mali. Règles et fichiers : [docs/charte-graphique.md](docs/charte-graphique.md).
Toutes les couleurs passent par `AppColors` (`client/lib/core/theme.dart`), les éléments de marque par
`client/lib/widgets/brand.dart`.

## Tests

```bash
cd backend && uv run pytest --cov            # 90 tests, couverture ≈ 90 % (NF-09 : ≥ 70 %)
GSF_DATABASE_URL=postgresql+psycopg://… uv run pytest   # mêmes tests sur PostgreSQL
cd client && flutter analyze && flutter test   # dont le test de chiffrement de la base locale
```

## CI/CD (GitHub Actions)

`.github/workflows/ci.yml`, déclenché sur push `main`/`develop`, pull request et à la demande :

| Étage | Jobs | Contenu |
|---|---|---|
| 1 · Qualité | `qualite-backend`, `qualite-client`, `qualite-infra` | `ruff check` + `ruff format --check` · `dart format` + `flutter analyze` · hadolint + `docker compose config` |
| 2 · Build | `build-images`, `build-apk` | images `ghcr.io/<dépôt>/api` et `/web` étiquetées par SHA (publiées hors PR) · APK + contrôle NF-02 (< 25 Mo) |
| 3 · Tests unitaires | `tests-backend`, `tests-client` | pytest sur PostgreSQL 16 + `alembic check`, couverture ≥ 70 % · `flutter test` |
| Recette (manuel) | `deploy-recette` | après succès du build, attend l'approbation de l'environnement `recette`, puis SSH par clé → `deploy/recette/deploy.sh` |

Le déploiement copie `deploy/recette/docker-compose.yml` et un `.env` généré depuis les secrets dans
`RECETTE_APP_DIR`, puis fait `docker compose pull && up -d` et vérifie `/api/v1/health`.

### Recette en place

| URL | Service | Port local (127.0.0.1) |
|---|---|---|
| https://sonanca.oussissa.com | app web contributeur (+ `/api/` → API) | 8711 |
| https://backoffice.sonanca.oussissa.com | back-office (+ `/api/` → API) | 8712 |
| https://api.sonanca.oussissa.com | API (app mobile) | 8710 |

Serveur `ovh.oussissa.com` (Ubuntu, Docker + Compose) : le nginx du serveur fait le reverse proxy TLS
(`deploy/recette/nginx/`, certificats Let's Encrypt renouvelés par `certbot.timer`). La CI se connecte avec
l'utilisateur `deploy` (groupe `docker`, sans sudo), dont `~/.ssh/authorized_keys` ne contient que la clé de la CI.

**Connexion en recette** : les codes sont envoyés par e-mail via **Resend** (`smtp.resend.com:587`, STARTTLS,
utilisateur `resend`, expéditeur `Sonanca <no-reply@oussissa.com>` — le domaine `oussissa.com` doit rester
vérifié chez Resend). `GSF_OTP_DEBUG_RETURN_CODE=false` : le code n'est **plus affiché à l'écran**, il faut donc
avoir accès à la boîte mail utilisée. Pour un test d'envoi sans vraie boîte : adresse `delivered@resend.dev`.
Les anciens comptes créés par téléphone ne peuvent plus se connecter (réinscription par e-mail).
Pour réafficher temporairement le code : variable `GSF_OTP_DEBUG_RETURN_CODE=true` puis relancer le job
`deploy-recette` (attention : sans la variable, la CI prend `true` par défaut).

Configuration de l'environnement GitHub **`recette`** (Settings → Environments) :

- **Secrets** : `RECETTE_SSH_PRIVATE_KEY`, `RECETTE_SSH_KNOWN_HOSTS` (sortie de `ssh-keyscan <hôte>`),
  `POSTGRES_PASSWORD`, `GSF_JWT_SECRET`, `GSF_PHONE_PEPPER`, `GSF_PHONE_KEY_B64`, `GSF_EXPORT_SALT`,
  `MINIO_ROOT_PASSWORD`, `GSF_SMTP_PASSWORD` (clé API Resend), facultatif `GSF_SENTRY_DSN`.
- **Variables** : `RECETTE_SSH_HOST`, `RECETTE_SSH_USER`, `RECETTE_SSH_PORT`, `RECETTE_APP_DIR`, `RECETTE_URL`,
  `RECETTE_API_PORT`, `RECETTE_WEB_PORT`, `RECETTE_BACKOFFICE_PORT`, `GSF_ENV`, `GSF_OTP_DEBUG_RETURN_CODE`,
  `GSF_CORS_ORIGINS`, `MINIO_ROOT_USER`, `GSF_EMAIL_PROVIDER` (`smtp`), `GSF_SMTP_HOST`, `GSF_SMTP_PORT`,
  `GSF_SMTP_USER`, `GSF_SMTP_SECURITY`, `GSF_MAIL_FROM`, facultatif `GSF_BACKOFFICE_IP_ALLOWLIST`
  (sans `GSF_EMAIL_PROVIDER`, il passe à `smtp` dès que `GSF_SMTP_HOST` est défini, sinon `console`) ; au niveau du dépôt, `RECETTE_API_BASE` (URL de l'API embarquée dans l'APK de la CI).
- **Protection** : « Required reviewers » — c'est ce qui rend le déploiement manuel.

## Application mobile : AAB pour le Play Store

```bash
./scripts/build-aab.sh                                          # API : https://api.sonanca.oussissa.com/api/v1
./scripts/build-aab.sh --api.url=https://autre.exemple.org/api/v1 --build-name=1.0.1 --build-number=2
```

Signature : `client/android/key.properties` (non versionné), qui pointe vers la clé d'envoi
`sonanca-upload` (PKCS12, conservée hors du dépôt). Sans ce fichier, le script et Gradle (tâche
`checkReleaseSigning`) refusent de construire l'AAB ; l'APK release de la CI reste signé avec la clé de debug.
Activer **Play App Signing** lors du premier envoi.

## Correspondance avec la spécification

| Exigences | Où |
|---|---|
| F-INS (code par e-mail, pseudonyme, profil, consentement versionné FR/SES, retrait, didacticiel + test d'entrée) | `routers/auth.py`, `routers/me.py`, `features/onboarding/` |
| F-TRA (sens, domaines, passer/signaler, N traductions, contrôles ≈ 1/20, glossaire en infobulle, lots de 10 hors-ligne) | `services/distribution.py`, `features/translate/` |
| F-SAI (découpage éditable, traductions facultatives, genre/domaine/origine, déclaration anti-copie) | `services/contributions.py`, `features/freetext/` |
| F-VAL (valider/corriger/rejeter + motif, anonymat, variété perçue, contrôles en file, « je ne sais pas ») | `services/workflow.py`, `features/review/` |
| RG-01 à RG-07 (2 avis, 3ᵉ avis, arbitrage, correction < 10 %, versions immuables) | `services/workflow.py` |
| RG-10 à RG-13 (fiabilité, rôle validateur auto, suspension, annulation des avis) | `services/reliability.py` |
| RG-20, § 4.4 (plafond, NFC, doublons, longueurs, français, TA, données perso, rythme) | `services/checks.py`, `services/contributions.py` |
| F-CLA (barre de caractères paramétrable, avertissements en direct, blocages, guide) | `widgets/sonray_field.dart`, `core/text_tools.dart` |
| F-OFF / § 11 (SQLite chiffré (schéma SQLCipher v4 via SQLite3MultipleCiphers, APK < 25 Mo), outbox UUID v7, réserve 5×10, /sync idempotent par 50, Wi-Fi seul, WorkManager) | `core/local/`, `core/sync/`, `routers/contribute.py` |
| F-MOT (tableau de bord, série, classements, badges, crédits, campagnes/groupes, attestation PDF, notifications) | `services/gamification.py`, `features/home|leaderboard|campaigns/` |
| F-IMP (CSV/TSV/JSONL/TXT, provenance + accord obligatoires, aperçu, tâche de fond, circuit, annulation) | `services/importer.py`, back-office « Imports » |
| F-BO (utilisateurs, sources, contrôles, glossaire, audit 5 %, tableaux de bord, campagnes, exports, paramètres, journal) | `routers/admin.py`, `client/lib/backoffice/` |
| § 8 export JSONL versionné + manifest + CHANGELOG, EX-01 à EX-05 | `services/exporter.py` |
| § 9 sécurité (connexion par code e-mail, téléphone chiffré AES-256 + haché, JWT 15 min + refresh rotatif, TOTP back-office, RBAC, IP allowlist, anti-multi-comptes) | `security.py`, `deps.py` |

## Points à compléter par l'équipe (non inventés ici)

- **Traductions en sonray** de l'interface (`client/lib/l10n/app_ses.arb`, l'infrastructure FR/SES est en place,
  les clés manquantes s'affichent en français) et des textes légaux (versions `ses` à publier depuis le back-office).
- **Données linguistiques réelles** : le jeu de démonstration (`backend/app/seed.py`) contient des chaînes « sonray »
  factices. Les phrases de contrôle, le glossaire, l'exemple du didacticiel et le guide orthographique doivent être
  fournis et validés par les linguistes (points ouverts n° 1 et 7).
- **Serveur SMTP de production** (la recette utilise Resend, voir plus haut), **Firebase** (`GSF_FCM_CREDENTIALS_FILE`),
  modèle fastText facultatif (`GSF_FASTTEXT_MODEL_PATH`), Sentry (`GSF_SENTRY_DSN`).
- Seuils (2 avis, 10 %, 0,80/0,70/0,50…) modifiables en back-office après le pilote (point ouvert n° 6).
