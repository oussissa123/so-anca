# Gao senni firiji — Système de collecte sonray ↔ français

Implémentation de l'**étape 1** de la [spécification](specification-systeme-collecte.md) : application mobile et web de
collecte (Flutter), back-office (Flutter web) et API (FastAPI) pour constituer un corpus ouvert songhay de Gao
(koyraboro senni, `ses`) ↔ français. Toutes les contributions sont bénévoles (aucun paiement).

```
backend/   API FastAPI · SQLAlchemy 2 · Alembic · Celery · PostgreSQL 16 · Redis · S3 (MinIO)
client/    Flutter 3 : app contributeur (lib/main.dart) + back-office (lib/main_backoffice.dart)
deploy/    Caddyfile (reverse proxy, TLS automatique)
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
| App | `+223 70 00 00 00` (awa.gao, validatrice) | code OTP affiché à l'écran en dev |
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
fournisseur SMS réel (`GSF_SMS_PROVIDER=http`, point ouvert n° 3).

## Tests

```bash
cd backend && uv run pytest --cov            # 75 tests, couverture ≈ 90 % (NF-09 : ≥ 70 %)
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

Le déploiement copie `deploy/recette/docker-compose.yml`, le `Caddyfile` et un `.env` généré depuis les secrets dans
`RECETTE_APP_DIR`, puis fait `docker compose pull && up -d` et vérifie `/api/v1/health`.

Configuration de l'environnement GitHub **`recette`** (Settings → Environments) :

- **Secrets** : `RECETTE_SSH_PRIVATE_KEY`, `RECETTE_SSH_KNOWN_HOSTS` (sortie de `ssh-keyscan -p <port> <hôte>`),
  `POSTGRES_PASSWORD`, `GSF_JWT_SECRET`, `GSF_PHONE_PEPPER`, `GSF_PHONE_KEY_B64`, `GSF_EXPORT_SALT`,
  `MINIO_ROOT_PASSWORD`, facultatifs `GSF_SMS_HTTP_TOKEN`, `GSF_SENTRY_DSN`.
- **Variables** : `RECETTE_SSH_HOST`, `RECETTE_SSH_USER`, `RECETTE_SSH_PORT` (22), `RECETTE_APP_DIR` (`/opt/so-anca`),
  `RECETTE_URL`, `RECETTE_SITE_ADDRESS`, `RECETTE_HTTP_PORT`, `RECETTE_HTTPS_PORT`, `GSF_ENV` (`staging`),
  `GSF_OTP_DEBUG_RETURN_CODE`, `GSF_SMS_PROVIDER`, `MINIO_ROOT_USER`, facultatifs `GSF_SMS_HTTP_URL`,
  `GSF_CORS_ORIGINS`, `GSF_BACKOFFICE_IP_ALLOWLIST` ; au niveau du dépôt, `RECETTE_API_BASE` (URL absolue de l'API
  embarquée dans l'APK).
- **Protection** : « Required reviewers » — c'est ce qui rend le déploiement manuel.

Serveur : Docker + plugin Compose, la clé publique de la CI dans `~/.ssh/authorized_keys` de l'utilisateur de
déploiement, celui-ci membre du groupe `docker` et propriétaire de `RECETTE_APP_DIR`.

## Correspondance avec la spécification

| Exigences | Où |
|---|---|
| F-INS (OTP, pseudonyme, profil, consentement versionné FR/SES, retrait, didacticiel + test d'entrée) | `routers/auth.py`, `routers/me.py`, `features/onboarding/` |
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
| § 9 sécurité (téléphone chiffré AES-256 + haché, JWT 15 min + refresh rotatif, TOTP back-office, RBAC, IP allowlist, anti-multi-comptes) | `security.py`, `deps.py` |

## Points à compléter par l'équipe (non inventés ici)

- **Traductions en sonray** de l'interface (`client/lib/l10n/app_ses.arb`, l'infrastructure FR/SES est en place,
  les clés manquantes s'affichent en français) et des textes légaux (versions `ses` à publier depuis le back-office).
- **Données linguistiques réelles** : le jeu de démonstration (`backend/app/seed.py`) contient des chaînes « sonray »
  factices. Les phrases de contrôle, le glossaire, l'exemple du didacticiel et le guide orthographique doivent être
  fournis et validés par les linguistes (points ouverts n° 1 et 7).
- **Fournisseur SMS** (interface prête : `services/sms.py`), **Firebase** (`GSF_FCM_CREDENTIALS_FILE`),
  modèle fastText facultatif (`GSF_FASTTEXT_MODEL_PATH`), Sentry (`GSF_SENTRY_DSN`).
- Seuils (2 avis, 10 %, 0,80/0,70/0,50…) modifiables en back-office après le pilote (point ouvert n° 6).
