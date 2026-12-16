# Application web contributeur (/) et back-office (/admin/) — Flutter web servi par nginx
# Version de Flutter figée (identique à la CI : FLUTTER_VERSION dans .github/workflows/ci.yml)
FROM debian:bookworm-slim AS build
ARG FLUTTER_VERSION=3.47.7
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
  | tar -xJ -C /opt \
 && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}"
RUN flutter config --no-analytics --enable-web && flutter precache --web
ARG API_BASE=/api/v1
WORKDIR /src
COPY pubspec.yaml pubspec.lock l10n.yaml ./
# pub get génère les traductions (flutter: generate: true) : il lui faut les fichiers .arb
COPY lib/l10n/*.arb lib/l10n/
RUN flutter pub get
COPY . .
RUN dart run build_runner build --delete-conflicting-outputs \
 && flutter build web --release --dart-define=API_BASE=$API_BASE \
 && flutter build web --release -t lib/main_backoffice.dart -o build/backoffice --base-href /admin/ --dart-define=API_BASE=$API_BASE

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/build/web /usr/share/nginx/html
COPY --from=build /src/build/backoffice /usr/share/nginx/html/admin
# Même back-office, servi à la racine sur le port 8081 (seule la balise <base> change)
COPY --from=build /src/build/backoffice /usr/share/nginx/backoffice
RUN sed -i 's|<base href="/admin/">|<base href="/">|' /usr/share/nginx/backoffice/index.html \
 && grep -q '<base href="/">' /usr/share/nginx/backoffice/index.html
EXPOSE 80 8081
