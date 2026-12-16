#!/usr/bin/env bash
# Exécuté SUR le serveur de recette par la CI (job « deploy-recette »).
# Usage : printf '%s' "$GHCR_TOKEN" | GHCR_USER=<acteur> ./deploy.sh <répertoire de l'application>
# Le jeton GHCR (GITHUB_TOKEN du job, valable le temps du job) est lu sur l'entrée standard.
set -euo pipefail

APP_DIR="${1:?usage: deploy.sh APP_DIR}"
cd "$APP_DIR"

compose() { docker compose --env-file .env -f docker-compose.yml "$@"; }

# 1. Authentification au registre le temps du pull uniquement
if [ ! -t 0 ]; then
  token="$(cat)"
  if [ -n "$token" ]; then
    printf '%s' "$token" | docker login ghcr.io -u "${GHCR_USER:?}" --password-stdin >/dev/null
    trap 'docker logout ghcr.io >/dev/null 2>&1 || true' EXIT
  fi
fi

# 2. Validation de la configuration puis récupération des images
compose config --quiet
compose pull --quiet

# 3. Redémarrage (les migrations Alembic sont jouées au démarrage du conteneur api)
compose up -d --remove-orphans

# 4. Contrôle de santé de l'API (≈ 2 min max)
echo "Attente de l'API…"
for _ in $(seq 1 40); do
  if compose exec -T api python -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:8000/api/v1/health')" 2>/dev/null; then
    echo "API en bonne santé."
    compose ps
    docker image prune -f >/dev/null
    exit 0
  fi
  sleep 3
done

echo "ÉCHEC : l'API ne répond pas après le déploiement." >&2
compose ps >&2
compose logs --tail=80 api >&2
exit 1
