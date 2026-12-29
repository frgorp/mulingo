#!/usr/bin/env bash
# Build (unless SKIP_BUILD=1) and upload Mulingo's Android APK to Firebase App Distribution.
#
# Usage:
#   make distribute                                  # Build release (prod) APK & distribute
#   make distribute-debug                            # Build debug APK & distribute
#   SKIP_BUILD=1 make distribute                     # Upload existing builds/android/Mulingo.apk
#   TESTER_GROUPS="family" NOTES="Dizi update" make distribute
#   DRY_RUN=1 make distribute                        # Validate config & print command without uploading
#   ./tools/distribute_firebase.sh --login           # Authenticate Firebase CLI
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}"

MODE="distribute"
DRY_RUN="${DRY_RUN:-0}"
SKIP_BUILD="${SKIP_BUILD:-0}"
RELEASE="${RELEASE:-1}"
APK_PATH="${APK:-${OUT_APK:-builds/android/Mulingo.apk}}"

for arg in "$@"; do
  case "${arg}" in
    --login)
      MODE="login"
      ;;
    --dry-run|--check)
      DRY_RUN=1
      ;;
    --skip-build)
      SKIP_BUILD=1
      ;;
    --release)
      RELEASE=1
      ;;
    --debug)
      RELEASE=0
      ;;
    --help|-h)
      cat <<'EOF'
Usage: tools/distribute_firebase.sh [options]

Options:
  --login        Run interactive `firebase login` (global `firebase` or `npx firebase-tools`)
  --dry-run      Validate .env / Firebase App ID and print upload command without uploading
  --skip-build   Upload existing APK without rebuilding
  --release      Build release (prod) APK before uploading (default)
  --debug        Build debug APK (RELEASE=0) before uploading

Environment overrides:
  FIREBASE_ANDROID_APP_ID   Firebase Android App ID (1:<num>:android:<hex>) from .env or shell
  TESTER_GROUPS             Tester group alias(es), comma-separated (overrides FIREBASE_DISTRIBUTION_GROUPS)
  TESTERS                   Tester email(s), comma-separated (overrides FIREBASE_DISTRIBUTION_TESTERS)
  NOTES                     Release notes text (overrides FIREBASE_DISTRIBUTION_RELEASE_NOTES / git log)
  APK / OUT_APK             APK path (default: builds/android/Mulingo.apk)
  SKIP_BUILD=1              Skip building APK before uploading
  DRY_RUN=1                 Validate & print command without uploading
EOF
      exit 0
      ;;
    *)
      printf '[mulingo] Unknown option: %s (see --help)\n' "${arg}" >&2
      exit 1
      ;;
  esac
done

# Safe .env loader: parses KEY=VALUE lines without executing shell code and never
# overwrites variables already exported in the caller's environment.
load_dotenv_file() {
  local file="$1"
  [ -f "${file}" ] || return 0
  while IFS= read -r raw_line || [ -n "${raw_line}" ]; do
    local line="${raw_line%$'\r'}"
    # Skip blank lines and comments
    [[ "${line}" =~ ^[[:space:]]*$ ]] && continue
    [[ "${line}" =~ ^[[:space:]]*# ]] && continue
    # Strip optional leading "export "
    line="${line#export }"
    [[ "${line}" == *"="* ]] || continue
    local key="${line%%=*}"
    local val="${line#*=}"
    # Trim whitespace around key
    key="$(printf '%s' "${key}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    [[ "${key}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    # Trim surrounding whitespace & matching quotes from val
    val="$(printf '%s' "${val}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [[ "${val}" == \"*\" && "${val}" == *\" && ${#val} -ge 2 ]]; then
      val="${val:1:${#val}-2}"
    elif [[ "${val}" == \'*\' && "${val}" == *\' && ${#val} -ge 2 ]]; then
      val="${val:1:${#val}-2}"
    fi
    # Only set if unset or empty in current environment (preserves OS env & higher-precedence files)
    if [ -z "${!key:-}" ]; then
      export "${key}=${val}"
    fi
  done < "${file}"
}

# Precedence: OS env vars > .env.android > .env
load_dotenv_file "${ROOT_DIR}/.env.android"
load_dotenv_file "${ROOT_DIR}/.env"

# Resolve Firebase CLI (prefer globally installed `firebase`, fallback to `npx --yes firebase-tools`)
FIREBASE_CMD=()
if command -v firebase >/dev/null 2>&1; then
  FIREBASE_CMD=(firebase)
elif command -v npx >/dev/null 2>&1; then
  FIREBASE_CMD=(npx --yes firebase-tools)
else
  printf '[mulingo] ERROR: Neither `firebase` CLI nor `npx` (Node.js) was found on PATH.\n' >&2
  printf '          Install Node.js or run: npm install -g firebase-tools\n' >&2
  exit 1
fi

if [ "${MODE}" = "login" ]; then
  printf '[mulingo] Signing into Firebase CLI (%s)...\n' "${FIREBASE_CMD[*]}"
  exec "${FIREBASE_CMD[@]}" login
fi

# Resolve Firebase Android App ID
APP_ID="${FIREBASE_ANDROID_APP_ID:-${FIREBASE_APP_ID:-}}"
if [ -z "${APP_ID}" ]; then
  printf '[mulingo] ERROR: FIREBASE_ANDROID_APP_ID is not set.\n' >&2
  printf '  1. Run `make initenv` (if you have not created .env yet).\n' >&2
  printf '  2. In Firebase Console -> Project Settings -> Your apps -> Add Android app (package: com.mulingo.app).\n' >&2
  printf '  3. Copy the Android App ID (1:<number>:android:<hex>) into FIREBASE_ANDROID_APP_ID in .env.\n' >&2
  printf '  See docs/FIREBASE_SETUP.md (Section 4) for full instructions.\n' >&2
  exit 1
fi

if [[ "${APP_ID}" != *":android:"* ]]; then
  printf '[mulingo] ERROR: FIREBASE_ANDROID_APP_ID does not look like an Android App ID (expected "1:...:android:...").\n' >&2
  printf '          Make sure you copied the Android app ID (not a Web app ID) from Firebase Console -> Project Settings.\n' >&2
  exit 1
fi

# Resolve tester groups / testers / release notes (note: avoid Bash built-in $GROUPS!)
DIST_GROUPS="${TESTER_GROUPS:-${FIREBASE_DISTRIBUTION_GROUPS:-all-testers}}"
DIST_TESTERS="${TESTERS:-${FIREBASE_DISTRIBUTION_TESTERS:-}}"
DIST_NOTES="${NOTES:-${FIREBASE_DISTRIBUTION_RELEASE_NOTES:-}}"
if [ -z "${DIST_NOTES}" ]; then
  if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    DIST_NOTES="$(git log -1 --pretty='format:Mulingo (%h): %s')"
  else
    DIST_NOTES="Mulingo Android build ($(date +%Y-%m-%d))"
  fi
fi

# Build APK unless skipped or dry-run
if [ "${DRY_RUN}" != "1" ] && [ "${SKIP_BUILD}" != "1" ]; then
  printf '[mulingo] Building Android APK (%s) before Firebase distribution...\n' "$([ "${RELEASE}" = "1" ] && echo "release" || echo "debug")"
  chmod +x "${ROOT_DIR}/tools/build_apk.sh"
  RELEASE="${RELEASE}" OUT_APK="${APK_PATH}" "${ROOT_DIR}/tools/build_apk.sh"
fi

if [ "${DRY_RUN}" != "1" ] && [ ! -s "${APK_PATH}" ]; then
  printf '[mulingo] ERROR: APK not found or empty at %s. Run without SKIP_BUILD=1 or run `make apk` first.\n' "${APK_PATH}" >&2
  exit 1
fi

ARGS=(appdistribution:distribute "${APK_PATH}" --app "${APP_ID}" --release-notes "${DIST_NOTES}")
if [ -n "${DIST_GROUPS}" ]; then
  ARGS+=(--groups "${DIST_GROUPS}")
fi
if [ -n "${DIST_TESTERS}" ]; then
  ARGS+=(--testers "${DIST_TESTERS}")
fi

# Compute monotonic git-based version display (matches tools/build_apk.sh)
COMMIT_COUNT="1"
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  COMMIT_COUNT="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
fi
BASE_VER="$(sed -n 's/^version:[[:space:]]*\([0-9]*\.[0-9]*\).*/\1/p' "${ROOT_DIR}/pubspec.yaml" 2>/dev/null | head -n 1 || true)"
BASE_VER="${BASE_VER:-2.0}"
DIST_VER_CODE="${VERSION_CODE:-${COMMIT_COUNT}}"
DIST_VER_NAME="${VERSION_NAME:-${BASE_VER}.${DIST_VER_CODE}}"

# Print redacted summary (never expose raw tokens or full app IDs if sensitive)
APP_ID_MASKED="${APP_ID:0:8}...${APP_ID: -6}"
printf '[mulingo] Firebase App Distribution summary:\n'
printf '  CLI:           %s\n' "${FIREBASE_CMD[*]}"
printf '  Build Mode:    %s\n' "$([ "${RELEASE}" = "1" ] && echo "release (prod)" || echo "debug")"
printf '  APK:           %s\n' "${APK_PATH}"
printf '  Version:       %s (code %s)\n' "${DIST_VER_NAME}" "${DIST_VER_CODE}"
printf '  Android App:   %s\n' "${APP_ID_MASKED}"
printf '  Groups:        %s\n' "${DIST_GROUPS:-(none — will upload to Firebase Console only)}"
printf '  Testers:       %s\n' "${DIST_TESTERS:-(none)}"
printf '  Release Notes: %s\n' "${DIST_NOTES}"

if [ "${DRY_RUN}" = "1" ]; then
  printf '[mulingo] DRY_RUN=1 — skipping upload.\n'
  exit 0
fi

printf '[mulingo] Uploading APK to Firebase App Distribution...\n'
"${FIREBASE_CMD[@]}" "${ARGS[@]}"
printf '[mulingo] Distribution complete! Check Firebase Console -> App Distribution.\n'
