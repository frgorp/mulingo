#!/usr/bin/env bash
# Turnkey Flutter + mcj Android APK builder for Mulingo.
# - Uses system `flutter` if on PATH, or auto-bootstraps Flutter 3.50.4 into ~/.cache/mulingo-toolchain/flutter.
# - Checks out and builds upstream mcj (https://github.com/frgorp/mcj.git) into .mcj/ for fast zero-Gradle
#   APK packaging (raw ZIP passthrough, AXML version stamping, 16 KiB zipalign, native AOT apksigner).
# - Compiles Dart via `flutter assemble` and repacks the cached native Android shell via `mcj repack`
#   (falls back to `flutter build apk` only when native plugins/manifest/res change or FORCE_GRADLE=1).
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
ABI_FILTER="${ABI:-${MULINGO_ABI:-}}"
FORCE_GRADLE="${FORCE_GRADLE:-0}"

MCJ_REPO="${MCJ_REPO:-https://github.com/frgorp/mcj.git}"
MCJ_REF="${MCJ_REF:-main}"
MCJ_DIR="${MCJ_DIR:-${ROOT_DIR}/.mcj}"
APK_CACHE_DIR="${ROOT_DIR}/.mcj-apk-cache"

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

  local os_name arch_name url=""
  os_name="$(uname -s | tr '[:upper:]' '[:lower:]')"
  arch_name="$(uname -m)"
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

ensure_mcj() {
  if [ -n "${MCJ:-}" ]; then
    if [ ! -x "${MCJ}" ]; then
      printf '[mulingo] ERROR: MCJ binary not found or not executable: %s\n' "${MCJ}" >&2
      exit 1
    fi
    MCJ_BIN="${MCJ}"
    return 0
  fi

  MCJ_BIN="${MCJ_DIR}/build/mcj"
  if [ ! -x "${MCJ_BIN}" ]; then
    if [ ! -d "${MCJ_DIR}/.git" ]; then
      printf '[mulingo] Checking out upstream mcj (%s @ %s) into %s...\n' "${MCJ_REPO}" "${MCJ_REF}" "${MCJ_DIR}"
      git clone --depth 1 --branch "${MCJ_REF}" "${MCJ_REPO}" "${MCJ_DIR}"
    fi
    printf '[mulingo] Building mcj toolchain in %s...\n' "${MCJ_DIR}"
    make -C "${MCJ_DIR}" build
  fi
}

compute_shell_fingerprint() {
  {
    [ -f pubspec.lock ] && sha256sum pubspec.lock
    [ -f android/app/build.gradle.kts ] && sha256sum android/app/build.gradle.kts
    [ -f android/app/src/main/AndroidManifest.xml ] && sha256sum android/app/src/main/AndroidManifest.xml
    [ -f android/app/src/main/kotlin/com/mulingo/mulingo/MainActivity.kt ] && sha256sum android/app/src/main/kotlin/com/mulingo/mulingo/MainActivity.kt
    if [ -d android/app/src/main/res ]; then
      find android/app/src/main/res -type f | sort | xargs -r sha256sum
    fi
  } | sha256sum | awk '{print substr($1, 1, 16)}'
}

if [ "${1:-}" = "--print-flutter" ]; then
  resolve_flutter
  exit 0
fi

FLUTTER="$(resolve_flutter)"
export PATH="$(dirname "${FLUTTER}"):${PATH}"

# Collect optional --dart-define flags from .env and .env.android (OS env takes precedence)
DART_DEFINES=()
DART_DEFINES_B64=()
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
    DART_DEFINES_B64+=("$(printf '%s=%s' "${k}" "${!k}" | base64 | tr -d '\n')")
  fi
done
ASSEMBLE_DEFINE_ARGS=()
if [ "${#DART_DEFINES_B64[@]}" -gt 0 ]; then
  IFS=',' eval 'ASSEMBLE_DART_DEFINES="${DART_DEFINES_B64[*]}"'
  ASSEMBLE_DEFINE_ARGS+=("--DartDefines=${ASSEMBLE_DART_DEFINES}")
fi

COMMIT_COUNT="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
BUILD_NUMBER="${VERSION_CODE:-${COMMIT_COUNT}}"
BUILD_NAME="${VERSION_NAME:-2.0.${BUILD_NUMBER}}"
VARIANT="debug"
if [ "${RELEASE}" = "1" ]; then
  VARIANT="release"
fi

printf '[mulingo] Flutter: %s\n' "$("${FLUTTER}" --version | head -n 1)"
printf '[mulingo] Config:  Variant=%s%s | Gemini=%s | Firebase=%s | Version=%s (%s)\n' \
  "${VARIANT}" \
  "$([ -n "${ABI_FILTER}" ] && printf ' [%s]' "${ABI_FILTER}" || true)" \
  "$([ -n "${GEMINI_API_KEY:-}" ] && echo "configured" || echo "off")" \
  "$([ -n "${FIREBASE_ANDROID_API_KEY:-${FIREBASE_API_KEY:-}}" ] && echo "configured" || echo "offline-only")" \
  "${BUILD_NAME}" "${BUILD_NUMBER}"

ensure_mcj

SHELL_FP="$(compute_shell_fingerprint)"
BASE_SHELL_APK="${APK_CACHE_DIR}/base-${VARIANT}-${SHELL_FP}.apk"

# Seed cached native Android shell from an already-built APK if matching variant exists
if [ "${FORCE_GRADLE}" != "1" ] && [ ! -f "${BASE_SHELL_APK}" ]; then
  if [ "${VARIANT}" = "release" ]; then
    for cand in "build/app/outputs/flutter-apk/app-release.apk" "${OUT_APK}"; do
      if [ -f "${cand}" ] && unzip -l "${cand}" "lib/arm64-v8a/libapp.so" >/dev/null 2>&1; then
        mkdir -p "${APK_CACHE_DIR}"
        cp -f "${cand}" "${BASE_SHELL_APK}"
        printf '[mulingo] Seeded mcj native shell cache (%s) from %s\n' "${VARIANT}" "${cand}"
        break
      fi
    done
  else
    for cand in "build/app/outputs/flutter-apk/app-debug.apk" "${OUT_APK}"; do
      if [ -f "${cand}" ] && unzip -l "${cand}" "assets/flutter_assets/kernel_blob.bin" >/dev/null 2>&1; then
        mkdir -p "${APK_CACHE_DIR}"
        cp -f "${cand}" "${BASE_SHELL_APK}"
        printf '[mulingo] Seeded mcj native shell cache (%s) from %s\n' "${VARIANT}" "${cand}"
        break
      fi
    done
  fi
fi

# Fast zero-Gradle path: flutter assemble (Dart + assets) + mcj repack (16 KiB zipalign + AOT apksigner)
if [ "${FORCE_GRADLE}" != "1" ] && [ -f "${BASE_SHELL_APK}" ]; then
  TMP_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/mulingo-mcj-XXXXXX")"
  trap 'rm -rf "${TMP_STAGE}"' EXIT

  REPACK_ARGS=(
    repack "${BASE_SHELL_APK}"
    -o "${OUT_APK}"
    --version-code "${BUILD_NUMBER}"
    --version-name "${BUILD_NAME}"
    --min-sdk 24
    --no-java-fallback
  )

  if [ "${VARIANT}" = "release" ]; then
    TARGET_ABIS="${ABI_FILTER:-arm64-v8a,armeabi-v7a,x86_64}"
    ASSEMBLE_TARGETS=()
    FLUTTER_PLATFORMS=()
    IFS=',' read -r -a ABI_ARR <<< "${TARGET_ABIS}"
    for abi in "${ABI_ARR[@]}"; do
      abi="$(printf '%s' "${abi}" | tr -d '[:space:]')"
      case "${abi}" in
        arm64-v8a)
          ASSEMBLE_TARGETS+=("android_aot_bundle_release_android-arm64")
          FLUTTER_PLATFORMS+=("android-arm64")
          ;;
        armeabi-v7a)
          ASSEMBLE_TARGETS+=("android_aot_bundle_release_android-arm")
          FLUTTER_PLATFORMS+=("android-arm")
          ;;
        x86_64)
          ASSEMBLE_TARGETS+=("android_aot_bundle_release_android-x64")
          FLUTTER_PLATFORMS+=("android-x64")
          ;;
        *) printf '[mulingo] ERROR: Unsupported ABI "%s"\n' "${abi}" >&2; exit 2 ;;
      esac
    done

    printf '[mulingo] Assembling Dart AOT (%s) via flutter assemble (zero Gradle)...\n' "${TARGET_ABIS}"
    "${FLUTTER}" assemble \
      --no-version-check \
      -dTargetPlatform="${FLUTTER_PLATFORMS[0]}" \
      -dTargetFile=lib/main.dart \
      -dBuildMode=release \
      -dTreeShakeIcons=true \
      ${ASSEMBLE_DEFINE_ARGS[@]+"${ASSEMBLE_DEFINE_ARGS[@]}"} \
      -o "${TMP_STAGE}" \
      "${ASSEMBLE_TARGETS[@]}"

    for abi in "${ABI_ARR[@]}"; do
      abi="$(printf '%s' "${abi}" | tr -d '[:space:]')"
      if [ ! -f "${TMP_STAGE}/${abi}/app.so" ]; then
        printf '[mulingo] ERROR: Expected AOT snapshot %s/%s/app.so not found\n' "${TMP_STAGE}" "${abi}" >&2
        exit 1
      fi
      REPACK_ARGS+=(--replace "lib/${abi}/libapp.so=${TMP_STAGE}/${abi}/app.so:stored")
    done
    if [ -n "${ABI_FILTER}" ]; then
      REPACK_ARGS+=(--abi "${ABI_FILTER}")
    fi
  else
    printf '[mulingo] Assembling Dart kernel & assets via flutter assemble (zero Gradle)...\n'
    "${FLUTTER}" assemble \
      --no-version-check \
      -dTargetPlatform=android-arm64 \
      -dTargetFile=lib/main.dart \
      -dBuildMode=debug \
      ${ASSEMBLE_DEFINE_ARGS[@]+"${ASSEMBLE_DEFINE_ARGS[@]}"} \
      -o "${TMP_STAGE}" \
      debug_android_application
    if [ -n "${ABI_FILTER}" ]; then
      REPACK_ARGS+=(--abi "${ABI_FILTER}")
    fi
  fi

  REPACK_ARGS+=(--replace-dir "assets/flutter_assets=${TMP_STAGE}/flutter_assets")

  printf '[mulingo] Repacking, 16 KiB zipaligning & signing via mcj repack...\n'
  "${MCJ_BIN}" "${REPACK_ARGS[@]}"
  printf '\n[mulingo] Android APK ready (mcj zero-Gradle repack): %s (%s)\n' "${OUT_APK}" "$(du -h "${OUT_APK}" | awk '{print $1}')"
  exit 0
fi

# Fallback: one-time native Android plugin shell build via flutter build apk (Gradle)
printf '[mulingo] Building native Android plugin shell (%s) via flutter build apk (one-time per plugin change)...\n' "${VARIANT}"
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
  ${DART_DEFINES[@]+"${DART_DEFINES[@]}"}

mkdir -p "${APK_CACHE_DIR}"
rm -f "${APK_CACHE_DIR}/base-${VARIANT}-"*.apk
cp -f "${BUILT_APK}" "${BASE_SHELL_APK}"

REPACK_ARGS=(
  repack "${BASE_SHELL_APK}"
  -o "${OUT_APK}"
  --version-code "${BUILD_NUMBER}"
  --version-name "${BUILD_NAME}"
  --min-sdk 24
  --no-java-fallback
)
if [ -n "${ABI_FILTER}" ]; then
  REPACK_ARGS+=(--abi "${ABI_FILTER}")
fi
"${MCJ_BIN}" "${REPACK_ARGS[@]}"
printf '\n[mulingo] Android APK ready: %s (%s)\n' "${OUT_APK}" "$(du -h "${OUT_APK}" | awk '{print $1}')"
