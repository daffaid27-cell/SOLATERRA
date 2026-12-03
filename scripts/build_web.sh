#!/usr/bin/env bash
set -euo pipefail

echo "==> Checking Flutter version"
flutter --version

echo "==> Installing Flutter dependencies"
flutter pub get

sanitize_env_value() {
  local val="$1"
  val="${val//$'\r'/}"
  val="${val//$'\n'/}"
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  if [[ ( "$val" == \"*\" && "$val" == *\" ) || ( "$val" == \'*\' && "$val" == *\' ) ]]; then
    val="${val:1:${#val}-2}"
  fi
  printf '%s' "$val"
}

DART_DEFINES=()
if [[ -n "${SUPABASE_URL:-}" ]]; then
  CLEAN_SUPABASE_URL="$(sanitize_env_value "${SUPABASE_URL}")"
  CLEAN_SUPABASE_URL="${CLEAN_SUPABASE_URL%/}"
  if [[ -n "${CLEAN_SUPABASE_URL}" ]]; then
    DART_DEFINES+=("--dart-define=SUPABASE_URL=${CLEAN_SUPABASE_URL}")
  fi
fi
if [[ -n "${SUPABASE_ANON_KEY:-}" ]]; then
  CLEAN_SUPABASE_ANON_KEY="$(sanitize_env_value "${SUPABASE_ANON_KEY}")"
  if [[ -n "${CLEAN_SUPABASE_ANON_KEY}" ]]; then
    DART_DEFINES+=("--dart-define=SUPABASE_ANON_KEY=${CLEAN_SUPABASE_ANON_KEY}")
  fi
fi
if [[ -n "${SOLATERRA_AI_BASE_URL:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLATERRA_AI_BASE_URL=${SOLATERRA_AI_BASE_URL}")
fi
if [[ -n "${SOLACARE_AI_ENDPOINT:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLACARE_AI_ENDPOINT=${SOLACARE_AI_ENDPOINT}")
fi
if [[ -n "${SOLALY_AI_ENDPOINT:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLALY_AI_ENDPOINT=${SOLALY_AI_ENDPOINT}")
fi
if [[ -n "${SOLASEED_AI_ENDPOINT:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLASEED_AI_ENDPOINT=${SOLASEED_AI_ENDPOINT}")
fi
if [[ -n "${SOLASOIL_AI_ENDPOINT:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLASOIL_AI_ENDPOINT=${SOLASOIL_AI_ENDPOINT}")
fi
if [[ -n "${SOLASPACE_AI_ENDPOINT:-}" ]]; then
  DART_DEFINES+=("--dart-define=SOLASPACE_AI_ENDPOINT=${SOLASPACE_AI_ENDPOINT}")
fi

# Terima argumen tambahan (mis. --dart-define dari GitHub Actions) tanpa mencetak nilainya ke log.
if [[ "$#" -gt 0 ]]; then
  DART_DEFINES+=("$@")
fi

echo "==> Building Flutter Web (release) into build/web"
flutter build web --release "${DART_DEFINES[@]}"

echo "==> Verifying build/web output"
if [[ ! -f "build/web/index.html" ]]; then
  echo "ERROR: build/web/index.html not found!" >&2
  exit 1
fi
if [[ ! -f "build/web/main.dart.js" ]]; then
  echo "ERROR: build/web/main.dart.js not found!" >&2
  exit 1
fi

echo "==> Flutter Web production build succeeded."
