#!/usr/bin/env bash
# Génère l'Android App Bundle (AAB) de l'application mobile So anca pour le Play Store.
#
# Usage : scripts/build-aab.sh [--api.url=URL] [--build-name=X.Y.Z] [--build-number=N] [--no-obfuscate]
#
#   --api.url=URL       URL de base de l'API embarquée dans l'app
#                       (défaut : https://api.sonanca.oussissa.com/api/v1)
#   --build-name=X.Y.Z  versionName (défaut : version du pubspec.yaml)
#   --build-number=N    versionCode, à incrémenter à chaque envoi sur le Play Store
#                       (défaut : numéro du pubspec.yaml)
#   --no-obfuscate      désactive l'obfuscation Dart
#
# Signature : client/android/key.properties (non versionné) pointe vers la clé d'envoi du projet,
# rangée dans ~/sensibles/sonanca/ (mots de passe : pass_infos.properties.txt) :
#   storeFile=<chemin absolu, pas de ~>/sensibles/sonanca/sonanca-upload.p12
#   storePassword=…
#   keyAlias=sonanca-upload
#   keyPassword=…
# Sans key.properties, le script (et Gradle, tâche checkReleaseSigning) refuse de construire l'AAB.
set -euo pipefail

DEFAULT_API_URL="https://api.sonanca.oussissa.com/api/v1"
API_URL="$DEFAULT_API_URL"
BUILD_ARGS=()
OBFUSCATE=1

usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; }

for arg in "$@"; do
  case "$arg" in
    --api.url=*|--api-url=*) API_URL="${arg#*=}" ;;
    --build-name=*)          BUILD_ARGS+=("--build-name=${arg#*=}") ;;
    --build-number=*)        BUILD_ARGS+=("--build-number=${arg#*=}") ;;
    --no-obfuscate)          OBFUSCATE=0 ;;
    -h|--help)               usage; exit 0 ;;
    *) echo "Option inconnue : $arg" >&2; usage >&2; exit 2 ;;
  esac
done

# L'URL doit être absolue (l'app mobile n'a pas d'origine web) et sans « / » final
API_URL="${API_URL%/}"
if [[ ! "$API_URL" =~ ^https?://[^/]+ ]]; then
  echo "URL d'API invalide : « $API_URL » (attendu : https://hôte/api/v1)" >&2
  exit 2
fi
[[ "$API_URL" == http://* ]] && echo "⚠ API en HTTP clair : refusée par Android sauf configuration réseau dédiée." >&2

CLIENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../client" && pwd)"
cd "$CLIENT_DIR"

command -v flutter >/dev/null || { echo "flutter introuvable dans le PATH" >&2; exit 1; }
if [ -f android/key.properties ]; then
  echo "Signature : clé release (android/key.properties)"
else
  echo "android/key.properties absent : impossible de signer l'AAB (voir --help)." >&2
  exit 1
fi
echo "API : $API_URL"

flutter pub get
dart run build_runner build --delete-conflicting-outputs

FLAGS=(--release "--dart-define=API_BASE=$API_URL" "${BUILD_ARGS[@]}")
if [ "$OBFUSCATE" = 1 ]; then
  FLAGS+=(--obfuscate --split-debug-info=build/symbols)
fi
flutter build appbundle "${FLAGS[@]}"

AAB="$CLIENT_DIR/build/app/outputs/bundle/release/app-release.aab"
echo
echo "AAB : $AAB ($(du -h "$AAB" | cut -f1))"
[ "$OBFUSCATE" = 1 ] && echo "Symboles de désobfuscation : $CLIENT_DIR/build/symbols (à conserver pour lire les plantages)"
