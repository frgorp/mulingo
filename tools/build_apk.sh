#!/usr/bin/env bash
# Turnkey Flutter Android APK builder for Mulingo.
# - Uses system `flutter` if on PATH, or auto-bootstraps Flutter 3.50.4 into ~/.cache/mulingo-toolchain/flutter.
# - Safely forwards gitignored .env / .env.android keys via --dart-define (never logs secrets).
# - Outputs a ready-to-sideload APK at builds/android/Mulingo.apk (or $OUT_APK).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}"

TOOLCHAIN_DIR="${MULINGO_TOOLCHAIN_DIR:-${HOME}/.cache/mulingo-toolchain}"
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.4}"
FLUTTER_DIR="${TOOLCHAIN_DIR}/flutter"
OUT_APK="${OUT_APK:-builds/android/Mulingo.apk}"
RELEASE="${RELEASE:-0}"

resolve_flutter() {
  if [ -n "${FLUTTER_BIN:-}" ] && [ -x "${FLUTTER_BIN}" ]; then
    echo "${FLUTTER_BIN}"
    return 0
  fi
  if [ -x "${FLUTTER_DIR}/bin/flutter" ]; then
    echo "${FLUTTER_DIR}/bin/flutter"
    return 0
  fi
  if command -v flutter >/dev/null 2>&1; then
    command -v flutter
    return 0
  fi

  local os_name
  os_name="$(uname -s | tr '[:upper:]' '[:lower:]')"
  local arch_name
  arch_name="$(uname -m)"
  local url=""
  if [ "${os_name}" = "linux" ]; then
    url="https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  elif [ "${os_name}" = "darwin" ]; then
    if [ "${arch_name}" = "arm64" ]; then
      url="https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_${FLUTTER_VERSION}-stable.zip"
    else
      url="https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_${FLUTTER_VERSION}-stable.zip"
    fi
  else
    printf '[mulingo] ERROR: Please install Flutter SDK on PATH for %s.\n' "${os_name}" >&2
    exit 1
  fi

  mkdir -p "${TOOLCHAIN_DIR}"
  local tmp_arc="${TOOLCHAIN_DIR}/flutter_download.tmp"
  printf '[mulingo] Downloading Flutter %s into %s...\n' "${FLUTTER_VERSION}" "${TOOLCHAIN_DIR}" >&2
  curl -fL --progress-bar "${url}" -o "${tmp_arc}"
  if [[ "${url}" == *.tar.xz ]]; then
    tar -xJf "${tmp_arc}" -C "${TOOLCHAIN_DIR}"
  else
    unzip -q "${tmp_arc}" -d "${TOOLCHAIN_DIR}"
  fi
  rm -f "${tmp_arc}"
  echo "${FLUTTER_DIR}/bin/flutter"
}

if [ "${1:-}" = "--print-flutter" ]; then
  resolve_flutter
  exit 0
fi

FLUTTER="$(resolve_flutter)"
export PATH="$(dirname "${FLUTTER}"):${PATH}"

# Collect optional --dart-define flags from .env and .env.android (OS env takes precedence)
DART_DEFINES=()
ALLOWED_KEYS=(
  GEMINI_API_KEY
  GEMINI_MODEL
  FIREBASE_API_KEY
  FIREBASE_PROJECT_ID
  FIREBASE_APP_ID
  FIREBASE_AUTH_DOMAIN
  FIREBASE_GOOGLE_WEB_CLIENT_ID
  FIREBASE_ANDROID_API_KEY
  FIREBASE_ANDROID_PROJECT_ID
  FIREBASE_ANDROID_APP_ID
  FIREBASE_ANDROID_AUTH_DOMAIN
)

load_env_file() {
  local f="$1"
  [ -f "${f}" ] || return 0
  while IFS= read -r raw || [ -n "${raw}" ]; do
    local line="${raw%$'\r'}"
    [[ "${line}" =~ ^[[:space:]]*$ ]] && continue
    [[ "${line}" =~ ^[[:space:]]*# ]] && continue
    line="${line#export }"
    [[ "${line}" == *"="* ]] || continue
    local k="${line%%=*}"
    local v="${line#*=}"
    k="$(printf '%s' "${k}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    v="$(printf '%s' "${v}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [[ "${v}" == \"*\" && "${v}" == *\" && ${#v} -ge 2 ]]; then
      v="${v:1:${#v}-2}"
    elif [[ "${v}" == \'*\' && "${v}" == *\' && ${#v} -ge 2 ]]; then
      v="${v:1:${#v}-2}"
    fi
    if [ -z "${!k:-}" ] && [ -n "${v}" ]; then
      export "${k}=${v}"
    fi
  done < "${f}"
}

load_env_file "${ROOT_DIR}/.env.android"
load_env_file "${ROOT_DIR}/.env"

for k in "${ALLOWED_KEYS[@]}"; do
  if [ -n "${!k:-}" ]; then
    DART_DEFINES+=(--dart-define="${k}=${!k}")
  fi
done

COMMIT_COUNT="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
BUILD_NUMBER="${VERSION_CODE:-${COMMIT_COUNT}}"
BUILD_NAME="${VERSION_NAME:-2.0.${BUILD_NUMBER}}"

printf '[mulingo] Flutter: %s\n' "$("${FLUTTER}" --version | head -n 1)"
printf '[mulingo] Config:  Gemini=%s | Firebase=%s | Version=%s (%s)\n' \
  "$([ -n "${GEMINI_API_KEY:-}" ] && echo "configured" || echo "off")" \
  "$([ -n "${FIREBASE_ANDROID_API_KEY:-${FIREBASE_API_KEY:-}}" ] && echo "configured" || echo "offline-only")" \
  "${BUILD_NAME}" "${BUILD_NUMBER}"

"${FLUTTER}" pub get

BUILD_MODE="--debug"
BUILT_APK="build/app/outputs/flutter-apk/app-debug.apk"
if [ "${RELEASE}" = "1" ]; then
  BUILD_MODE="--release"
  BUILT_APK="build/app/outputs/flutter-apk/app-release.apk"
fi

"${FLUTTER}" build apk "${BUILD_MODE}" \
  --build-name="${BUILD_NAME}" \
  --build-number="${BUILD_NUMBER}" \
  "${DART_DEFINES[@]}"

mkdir -p "$(dirname "${OUT_APK}")"
cp -f "${BUILT_APK}" "${OUT_APK}"
printf '\n[mulingo] Android APK ready: %s (%s)\n' "${OUT_APK}" "$(du -h "${OUT_APK}" | awk '{print $1}')"
