#!/usr/bin/env bash
# Compila la version web en Render (Static Site). Render no trae Flutter, asi que se
# descarga la misma version que usa el proyecto y se compila en modo release.
#
# La web llama a la API por /api en su propio dominio: Render reenvia esa ruta a la API
# (regla Rewrite del Static Site). Asi la cookie de sesion es del mismo sitio que la pagina.
set -euo pipefail

FLUTTER_VERSION="3.50.1"
FLUTTER_DIR="${HOME}/flutter-${FLUTTER_VERSION}"

if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
  git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git "${FLUTTER_DIR}"
fi
export PATH="${FLUTTER_DIR}/bin:${PATH}"

flutter config --no-analytics --enable-web >/dev/null
flutter --version
flutter pub get
flutter build web --release \
  --dart-define=API_BASE_URL=/api \
  --dart-define=APP_ENV=prod
