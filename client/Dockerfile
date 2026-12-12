# Application web contributeur (/) et back-office (/admin/) — Flutter web servi par nginx
FROM ghcr.io/cirruslabs/flutter:stable AS build
ARG API_BASE=/api/v1
WORKDIR /src
COPY pubspec.yaml pubspec.lock l10n.yaml ./
RUN flutter pub get
COPY . .
RUN dart run build_runner build --delete-conflicting-outputs \
 && flutter build web --release --dart-define=API_BASE=$API_BASE \
 && flutter build web --release -t lib/main_backoffice.dart -o build/backoffice --base-href /admin/ --dart-define=API_BASE=$API_BASE

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/build/web /usr/share/nginx/html
COPY --from=build /src/build/backoffice /usr/share/nginx/html/admin
