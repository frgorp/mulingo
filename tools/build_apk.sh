#!/usr/bin/env bash
# Turnkey Android APK builder & local toolchain bootstrapper for Mulingo.
#
# Usage:
#   ./tools/build_apk.sh                        # Build signed debug APK (builds/android/Mulingo.apk)
#   RELEASE=1 KEYSTORE=... KEYSTORE_USER=... \
#     KEYSTORE_PASS=... ./tools/build_apk.sh    # Build signed release APK
#   ./tools/build_apk.sh --print-godot          # Bootstrap/locate Godot 4.3 and print path
#   ./tools/build_apk.sh --ensure-templates [android|linux|win64|all]
#   ./tools/build_apk.sh --env-status [platform] # Print redacted .env status for target platform (android|windows|linux|macos|web)
#
# Environment overrides:
#   GODOT                  Path to a Godot 4.3 executable
#   MULINGO_TOOLCHAIN_DIR  Cache dir for downloaded tools (default: ~/.cache/mulingo-toolchain)
#   ANDROID_HOME / ANDROID_SDK_ROOT  Pre-installed Android SDK directory
#   JAVA_HOME              Pre-installed JDK directory (needs keytool & java)
#   OUT_APK                Output APK path (default: builds/android/Mulingo.apk)
#   RELEASE                Set to 1 to export a release APK instead of debug
#   KEYSTORE / KEYSTORE_USER / KEYSTORE_PASS  Signing keystore overrides

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

GODOT_VERSION="4.3-stable"
GODOT_TEMPLATE_VERSION="4.3.stable"
CACHE_DIR="${MULINGO_TOOLCHAIN_DIR:-$HOME/.cache/mulingo-toolchain}"
RELEASE="${RELEASE:-0}"
ANDROID_BUILD_TOOLS_VERSION="34.0.0"

MODE="apk"
TEMPLATE_KIND="android"
ENV_TARGET_PLATFORM="android"
LOG_FD=1

while [[ $# -gt 0 ]]; do
	case "$1" in
		--print-godot|--ensure-godot)
			MODE="print-godot"
			LOG_FD=2
			shift
			;;
		--ensure-templates)
			MODE="ensure-templates"
			if [[ $# -gt 1 && "$2" != --* ]]; then
				TEMPLATE_KIND="$2"
				shift 2
			else
				TEMPLATE_KIND="all"
				shift
			fi
			;;
		--env-status)
			MODE="env-status"
			if [[ $# -gt 1 && "$2" != --* ]]; then
				ENV_TARGET_PLATFORM="$2"
				shift 2
			else
				ENV_TARGET_PLATFORM="android"
				shift
			fi
			;;
		-h|--help)
			cat <<'EOF'
Usage: tools/build_apk.sh [options]

Options:
  (default)                        Bootstrap toolchain, export & verify Android APK
  --print-godot                    Locate or download Godot 4.3 and print executable path
  --ensure-templates [kind]        Ensure Godot 4.3 export templates (android|linux|win64|all)
  --env-status [platform]          Print redacted .env status for platform (android|windows|linux|macos|web)
  -h, --help                       Show this help message

Environment variables:
  GODOT                            Path to Godot 4.3 binary
  MULINGO_TOOLCHAIN_DIR            Local toolchain cache (default: ~/.cache/mulingo-toolchain)
  ANDROID_HOME / ANDROID_SDK_ROOT  Existing Android SDK directory
  JAVA_HOME                        Existing JDK directory
  OUT_APK                          Output APK path
  RELEASE=1                        Export release APK (requires KEYSTORE, KEYSTORE_USER, KEYSTORE_PASS)
  KEYSTORE / KEYSTORE_USER / KEYSTORE_PASS
EOF
			exit 0
			;;
		*)
			printf '[mulingo] ERROR: Unknown option: %s\n' "$1" >&2
			exit 1
			;;
	esac
done

log() {
	printf '[mulingo] %s\n' "$*" >&"$LOG_FD"
}

die() {
	printf '[mulingo] ERROR: %s\n' "$*" >&2
	exit 1
}

require_cmd() {
	command -v "$1" >/dev/null 2>&1 || die "Required command '$1' not found in PATH."
}

detect_os_arch() {
	OS_NAME="$(uname -s)"
	ARCH_NAME="$(uname -m)"
	case "$OS_NAME" in
		Linux)  HOST_OS="linux" ;;
		Darwin) HOST_OS="macos" ;;
		MINGW*|MSYS*|CYGWIN*) HOST_OS="windows" ;;
		*)      die "Unsupported host OS: $OS_NAME (supported: Linux, macOS, Windows Git Bash/MSYS2)" ;;
	esac
	case "$ARCH_NAME" in
		x86_64|amd64)  HOST_ARCH="x86_64" ;;
		arm64|aarch64) HOST_ARCH="arm64" ;;
		*)             die "Unsupported host architecture: $ARCH_NAME" ;;
	esac
}

resolve_realpath() {
	local target="$1"
	if command -v readlink >/dev/null 2>&1 && readlink -f "$target" >/dev/null 2>&1; then
		readlink -f "$target"
	elif command -v python3 >/dev/null 2>&1; then
		python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$target"
	elif command -v perl >/dev/null 2>&1; then
		perl -MCwd=realpath -e 'print realpath($ARGV[0]), "\n"' "$target"
	else
		printf '%s\n' "$target"
	fi
}

download_file() {
	local url="$1"
	local dest="$2"
	local tmp="${dest}.part"

	mkdir -p "$(dirname "$dest")"
	rm -f "$tmp"
	log "Downloading: $url"

	if command -v curl >/dev/null 2>&1; then
		if [[ -t 2 ]]; then
			curl -fL --retry 3 --connect-timeout 30 --progress-bar -o "$tmp" "$url"
		else
			curl -fsSL --retry 3 --connect-timeout 30 -o "$tmp" "$url"
		fi
	elif command -v wget >/dev/null 2>&1; then
		wget --tries=3 --timeout=30 -O "$tmp" "$url"
	else
		die "Neither 'curl' nor 'wget' is available to download $url"
	fi

	mv -f "$tmp" "$dest"
}

is_godot_43() {
	local bin="$1"
	local ver=""
	[[ -x "$bin" ]] || return 1
	ver="$("$bin" --version 2>/dev/null | head -n 1 || true)"
	[[ "$ver" == 4.3.* ]]
}

ensure_godot() {
	if [[ -n "${GODOT:-}" ]]; then
		[[ -x "$GODOT" ]] || die "GODOT='$GODOT' is not executable."
		GODOT_BIN="$(resolve_realpath "$GODOT")"
		log "Using GODOT override: $GODOT_BIN"
		return 0
	fi

	local candidate=""
	for candidate in godot4 godot; do
		if command -v "$candidate" >/dev/null 2>&1; then
			local path_bin
			path_bin="$(command -v "$candidate")"
			if is_godot_43 "$path_bin"; then
				GODOT_BIN="$(resolve_realpath "$path_bin")"
				log "Using system Godot 4.3: $GODOT_BIN"
				return 0
			fi
		fi
	done

	if [[ "$HOST_OS" == "macos" && -x "/Applications/Godot.app/Contents/MacOS/Godot" ]]; then
		if is_godot_43 "/Applications/Godot.app/Contents/MacOS/Godot"; then
			GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
			log "Using macOS Godot 4.3 app bundle: $GODOT_BIN"
			return 0
		fi
	fi

	local godot_dir="$CACHE_DIR/godot"
	local url=""
	local expected_bin=""

	if [[ "$HOST_OS" == "linux" ]]; then
		if [[ "$HOST_ARCH" == "x86_64" ]]; then
			url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
			expected_bin="$godot_dir/Godot_v${GODOT_VERSION}_linux.x86_64"
		else
			url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.arm64.zip"
			expected_bin="$godot_dir/Godot_v${GODOT_VERSION}_linux.arm64"
		fi
	elif [[ "$HOST_OS" == "windows" ]]; then
		url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_win64.exe.zip"
		expected_bin="$godot_dir/Godot_v${GODOT_VERSION}_win64_console.exe"
	else
		url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_macos.universal.zip"
		expected_bin="$godot_dir/Godot.app/Contents/MacOS/Godot"
	fi

	if [[ -x "$expected_bin" ]]; then
		GODOT_BIN="$expected_bin"
		log "Using cached Godot 4.3: $GODOT_BIN"
		return 0
	fi

	require_cmd unzip
	local archive="$CACHE_DIR/downloads/$(basename "$url")"
	download_file "$url" "$archive"
	mkdir -p "$godot_dir"
	log "Extracting Godot ${GODOT_VERSION} into $godot_dir"
	unzip -qo "$archive" -d "$godot_dir"
	rm -f "$archive"
	chmod +x "$expected_bin"
	[[ -x "$expected_bin" ]] || die "Failed to locate extracted Godot binary at $expected_bin"
	GODOT_BIN="$expected_bin"
	log "Installed Godot 4.3: $GODOT_BIN"
}

resolve_godot_data_dir() {
	if [[ "$HOST_OS" == "macos" ]]; then
		GODOT_DATA_DIR="$HOME/Library/Application Support/Godot"
	elif [[ "$HOST_OS" == "windows" ]]; then
		local appdata_dir="${APPDATA:-$HOME/AppData/Roaming}"
		GODOT_DATA_DIR="$appdata_dir/Godot"
	else
		local base="${XDG_DATA_HOME:-$HOME/.local/share}"
		if mkdir -p "$base/godot/export_templates" 2>/dev/null && [[ -w "$base/godot/export_templates" ]]; then
			GODOT_DATA_DIR="$base/godot"
		else
			export XDG_DATA_HOME="$CACHE_DIR/godot-data"
			mkdir -p "$XDG_DATA_HOME/godot/export_templates"
			GODOT_DATA_DIR="$XDG_DATA_HOME/godot"
		fi
	fi
	TEMPLATE_DIR="$GODOT_DATA_DIR/export_templates/${GODOT_TEMPLATE_VERSION}"
}

templates_present() {
	local kind="$1"
	case "$kind" in
		android)
			if [[ "$RELEASE" == "1" ]]; then
				[[ -f "$TEMPLATE_DIR/android_release.apk" && -f "$TEMPLATE_DIR/android_source.zip" ]]
			else
				[[ -f "$TEMPLATE_DIR/android_debug.apk" && -f "$TEMPLATE_DIR/android_source.zip" ]]
			fi
			;;
		linux)
			[[ -f "$TEMPLATE_DIR/linux_release.x86_64" && -f "$TEMPLATE_DIR/linux_debug.x86_64" ]]
			;;
		win64|windows)
			[[ -f "$TEMPLATE_DIR/windows_release_x86_64.exe" && -f "$TEMPLATE_DIR/windows_debug_x86_64.exe" ]]
			;;
		all|*)
			[[ -f "$TEMPLATE_DIR/android_debug.apk" && -f "$TEMPLATE_DIR/android_release.apk" && -f "$TEMPLATE_DIR/linux_release.x86_64" && -f "$TEMPLATE_DIR/windows_release_x86_64.exe" ]]
			;;
	esac
}

ensure_templates() {
	local kind="${1:-android}"
	resolve_godot_data_dir

	if templates_present "$kind"; then
		log "Using Godot ${GODOT_TEMPLATE_VERSION} export templates: $TEMPLATE_DIR"
		return 0
	fi

	require_cmd unzip
	local url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
	local archive="$CACHE_DIR/downloads/Godot_v${GODOT_VERSION}_export_templates.tpz"
	local extract_tmp="$CACHE_DIR/downloads/templates_extract_$$"

	download_file "$url" "$archive"
	rm -rf "$extract_tmp"
	mkdir -p "$extract_tmp" "$TEMPLATE_DIR"
	log "Extracting Godot ${GODOT_VERSION} export templates into $TEMPLATE_DIR"
	unzip -qo "$archive" -d "$extract_tmp"

	if [[ -d "$extract_tmp/templates" ]]; then
		cp -f "$extract_tmp/templates/"* "$TEMPLATE_DIR/"
	else
		cp -f "$extract_tmp/"* "$TEMPLATE_DIR/"
	fi

	rm -rf "$extract_tmp" "$archive"
	templates_present "$kind" || die "Export templates still missing in $TEMPLATE_DIR after extraction."
	log "Installed Godot ${GODOT_TEMPLATE_VERSION} export templates."
}

find_apksigner_in_sdk() {
	local sdk="$1"
	local found=""
	[[ -d "$sdk/build-tools" ]] || return 1
	found="$(ls -1d "$sdk"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n 1 || true)"
	[[ -n "$found" && -x "$found" ]] || return 1
	printf '%s\n' "$found"
}

ensure_adb_in_sdk() {
	local sdk="$1"
	local adb_path="$sdk/platform-tools/adb"
	[[ -x "$adb_path" ]] && return 0

	mkdir -p "$sdk/platform-tools"
	if command -v adb >/dev/null 2>&1; then
		ln -sf "$(command -v adb)" "$adb_path"
		log "Linked system adb into $adb_path"
	else
		# Godot checks for platform-tools/adb existence during Android export validation,
		# even though headless APK export only invokes apksigner.
		cat > "$adb_path" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
		chmod +x "$adb_path"
		log "Created lightweight platform-tools/adb stub for headless export."
	fi
}

ensure_android_sdk() {
	local candidate=""
	for candidate in \
		"${ANDROID_HOME:-}" \
		"${ANDROID_SDK_ROOT:-}" \
		"$HOME/Android/Sdk" \
		"$HOME/Library/Android/sdk"; do
		[[ -n "$candidate" && -d "$candidate" ]] || continue
		local apksigner_found=""
		apksigner_found="$(find_apksigner_in_sdk "$candidate" || true)"
		if [[ -n "$apksigner_found" && -x "$candidate/platform-tools/adb" ]]; then
			ANDROID_SDK_DIR="$(resolve_realpath "$candidate")"
			APKSIGNER_BIN="$apksigner_found"
			log "Using existing Android SDK: $ANDROID_SDK_DIR"
			return 0
		fi
	done

	ANDROID_SDK_DIR="$CACHE_DIR/android-sdk"
	APKSIGNER_BIN="$(find_apksigner_in_sdk "$ANDROID_SDK_DIR" || true)"

	if [[ -z "$APKSIGNER_BIN" ]]; then
		require_cmd unzip
		local bt_url=""
		if [[ "$HOST_OS" == "linux" ]]; then
			bt_url="https://dl.google.com/android/repository/build-tools_r34-linux.zip"
		else
			bt_url="https://dl.google.com/android/repository/build-tools_r34-macosx.zip"
		fi
		local archive="$CACHE_DIR/downloads/$(basename "$bt_url")"
		local extract_tmp="$CACHE_DIR/downloads/build_tools_extract_$$"
		local target_dir="$ANDROID_SDK_DIR/build-tools/${ANDROID_BUILD_TOOLS_VERSION}"

		download_file "$bt_url" "$archive"
		rm -rf "$extract_tmp" "$target_dir"
		mkdir -p "$extract_tmp" "$(dirname "$target_dir")"
		log "Extracting Android build-tools ${ANDROID_BUILD_TOOLS_VERSION} into $target_dir"
		unzip -qo "$archive" -d "$extract_tmp"

		local src_apksigner=""
		src_apksigner="$(find "$extract_tmp" -maxdepth 3 -type f -name apksigner | head -n 1 || true)"
		[[ -n "$src_apksigner" ]] || die "Could not find 'apksigner' inside $(basename "$bt_url")."
		local src_dir
		src_dir="$(dirname "$src_apksigner")"
		mv "$src_dir" "$target_dir"
		rm -rf "$extract_tmp" "$archive"

		chmod +x "$target_dir/apksigner"
		[[ -f "$target_dir/zipalign" ]] && chmod +x "$target_dir/zipalign"
		APKSIGNER_BIN="$target_dir/apksigner"
		log "Installed Android build-tools: $target_dir"
	else
		log "Using cached Android build-tools: $(dirname "$APKSIGNER_BIN")"
	fi

	ensure_adb_in_sdk "$ANDROID_SDK_DIR"
}

is_gradle_compatible_jdk() {
	local dir="$1"
	[[ -x "$dir/bin/java" && -x "$dir/bin/javac" && -x "$dir/bin/keytool" && -x "$dir/bin/jlink" ]] || return 1
	local maj=""
	maj="$("$dir/bin/java" -version 2>&1 | awk -F'"' '/version/ {split($2,a,"."); print a[1]; exit}')"
	[[ "$maj" == "17" || "$maj" == "21" ]]
}

detect_java_sdk() {
	# Prefer a full JDK 17 or 21 (with javac + jlink) for Godot 4.3 Gradle builds.
	# If the host only has JDK 25+ or a JRE without jlink, auto-cache portable Temurin JDK 17!
	if [[ -n "${JAVA_HOME:-}" ]] && is_gradle_compatible_jdk "$JAVA_HOME"; then
		JAVA_SDK_PATH="$(resolve_realpath "$JAVA_HOME")"
	else
		local jcand=""
		for jcand in \
			"$CACHE_DIR/jdk-17" \
			/usr/lib/jvm/java-17-openjdk-amd64 \
			/usr/lib/jvm/java-17-openjdk-arm64 \
			/usr/lib/jvm/java-21-openjdk-amd64 \
			/usr/lib/jvm/java-21-openjdk-arm64 \
			/usr/lib/jvm/java-1.17.0-openjdk-amd64 \
			/usr/lib/jvm/java-1.21.0-openjdk-amd64; do
			if is_gradle_compatible_jdk "$jcand"; then
				JAVA_SDK_PATH="$(resolve_realpath "$jcand")"
				break
			fi
		done
	fi

	if [[ -z "${JAVA_SDK_PATH:-}" && "$HOST_OS" == "macos" && -x "/usr/libexec/java_home" ]]; then
		local mac_jh=""
		mac_jh="$(/usr/libexec/java_home -v 17 2>/dev/null || /usr/libexec/java_home -v 21 2>/dev/null || true)"
		if [[ -n "$mac_jh" ]] && is_gradle_compatible_jdk "$mac_jh"; then
			JAVA_SDK_PATH="$(resolve_realpath "$mac_jh")"
		fi
	fi

	if [[ -z "${JAVA_SDK_PATH:-}" ]]; then
		local jdk_os="linux"
		[[ "$HOST_OS" == "macos" ]] && jdk_os="mac"
		local jdk_arch="x64"
		[[ "$HOST_ARCH" == "arm64" ]] && jdk_arch="aarch64"
		local jdk_url="https://api.adoptium.net/v3/binary/latest/17/ga/${jdk_os}/${jdk_arch}/jdk/hotspot/normal/eclipse"
		local archive="$CACHE_DIR/downloads/temurin-jdk17-${jdk_os}-${jdk_arch}.tar.gz"
		local tmp_dir="$CACHE_DIR/downloads/jdk17_extract_$$"
		local target_dir="$CACHE_DIR/jdk-17"

		log "No full JDK 17/21 (with javac + jlink) found locally — caching portable Temurin JDK 17 into $target_dir..."
		download_file "$jdk_url" "$archive"
		rm -rf "$tmp_dir" "$target_dir"
		mkdir -p "$tmp_dir"
		tar -xzf "$archive" -C "$tmp_dir"
		local extracted_home=""
		if [[ "$HOST_OS" == "macos" ]]; then
			extracted_home="$(find "$tmp_dir" -maxdepth 3 -type d -name Home | head -n 1 || true)"
		else
			extracted_home="$(find "$tmp_dir" -mindepth 1 -maxdepth 1 -type d | head -n 1 || true)"
		fi
		[[ -n "$extracted_home" ]] && is_gradle_compatible_jdk "$extracted_home" || die "Failed to unpack Temurin JDK 17 from $jdk_url"
		mv "$extracted_home" "$target_dir"
		rm -rf "$tmp_dir" "$archive"
		JAVA_SDK_PATH="$(resolve_realpath "$target_dir")"
	fi

	KEYTOOL_BIN="$JAVA_SDK_PATH/bin/keytool"
	export JAVA_HOME="$JAVA_SDK_PATH"
	export PATH="$JAVA_SDK_PATH/bin:$PATH"
	JAVA_MAJOR="$("$JAVA_SDK_PATH/bin/java" -version 2>&1 | awk -F'"' '/version/ {split($2,a,"."); print a[1]; exit}')"
	JAVA_MAJOR="${JAVA_MAJOR:-17}"
	log "Using Java SDK: $JAVA_SDK_PATH (JDK ${JAVA_MAJOR})"
}

ensure_keystore() {
	if [[ "$RELEASE" == "1" ]]; then
		[[ -n "${KEYSTORE:-}" ]] || die "RELEASE=1 requires KEYSTORE=/path/to/release.keystore"
		[[ -f "$KEYSTORE" ]] || die "Release keystore not found: $KEYSTORE"
		[[ -n "${KEYSTORE_USER:-}" ]] || die "RELEASE=1 requires KEYSTORE_USER=<alias>"
		[[ -n "${KEYSTORE_PASS:-}" ]] || die "RELEASE=1 requires KEYSTORE_PASS=<password>"
		KEYSTORE_PATH="$(resolve_realpath "$KEYSTORE")"
		log "Using release keystore: $KEYSTORE_PATH (alias: $KEYSTORE_USER)"
		return 0
	fi

	KEYSTORE_PATH="${KEYSTORE:-$CACHE_DIR/debug.keystore}"
	KEYSTORE_USER="${KEYSTORE_USER:-androiddebugkey}"
	KEYSTORE_PASS="${KEYSTORE_PASS:-android}"

	if [[ -f "$KEYSTORE_PATH" ]]; then
		log "Using debug keystore: $KEYSTORE_PATH"
		return 0
	fi

	mkdir -p "$(dirname "$KEYSTORE_PATH")"
	log "Generating debug keystore at $KEYSTORE_PATH"
	"$KEYTOOL_BIN" -genkeypair -noprompt \
		-keystore "$KEYSTORE_PATH" \
		-alias "$KEYSTORE_USER" \
		-storepass "$KEYSTORE_PASS" \
		-keypass "$KEYSTORE_PASS" \
		-keyalg RSA \
		-keysize 2048 \
		-validity 10000 \
		-dname "CN=Mulingo Debug,O=Mulingo,C=US"
}

upsert_tres_string() {
	local file="$1"
	local key="$2"
	local value="$3"
	local escaped_val="${value//\\/\\\\}"
	escaped_val="${escaped_val//\"/\\\"}"

	if [[ ! -f "$file" ]]; then
		mkdir -p "$(dirname "$file")"
		printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$file"
	fi

	local tmp="${file}.tmp.$$"
	awk -v k="$key" -v v="$escaped_val" '
		BEGIN { updated = 0 }
		index($0, k " = ") == 1 {
			print k " = \"" v "\""
			updated = 1
			next
		}
		{ print }
		END {
			if (!updated) {
				print k " = \"" v "\""
			}
		}
	' "$file" > "$tmp"
	mv -f "$tmp" "$file"
}

configure_godot_editor_settings() {
	local settings_file=""
	if [[ "$HOST_OS" == "linux" ]]; then
		# Keep an isolated Godot config under CACHE_DIR so we never clobber user settings.
		export XDG_CONFIG_HOME="$CACHE_DIR/godot-config"
		settings_file="$XDG_CONFIG_HOME/godot/editor_settings-4.3.tres"
		mkdir -p "$(dirname "$settings_file")"
		cat > "$settings_file" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "${ANDROID_SDK_DIR}"
export/android/java_sdk_path = "${JAVA_SDK_PATH}"
export/android/debug_keystore = "${KEYSTORE_PATH}"
export/android/debug_keystore_user = "${KEYSTORE_USER}"
export/android/debug_keystore_pass = "${KEYSTORE_PASS}"
export/android/shutdown_adb_on_exit = false
EOF
	else
		settings_file="$HOME/Library/Application Support/Godot/editor_settings-4.3.tres"
		upsert_tres_string "$settings_file" "export/android/android_sdk_path" "$ANDROID_SDK_DIR"
		upsert_tres_string "$settings_file" "export/android/java_sdk_path" "$JAVA_SDK_PATH"
		if [[ "$RELEASE" != "1" ]]; then
			upsert_tres_string "$settings_file" "export/android/debug_keystore" "$KEYSTORE_PATH"
			upsert_tres_string "$settings_file" "export/android/debug_keystore_user" "$KEYSTORE_USER"
			upsert_tres_string "$settings_file" "export/android/debug_keystore_pass" "$KEYSTORE_PASS"
		fi
	fi

	export ANDROID_HOME="$ANDROID_SDK_DIR"
	export ANDROID_SDK_ROOT="$ANDROID_SDK_DIR"

	if [[ "$RELEASE" == "1" ]]; then
		export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE_PATH"
		export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEYSTORE_USER"
		export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEYSTORE_PASS"
	else
		export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEYSTORE_PATH"
		export GODOT_ANDROID_KEYSTORE_DEBUG_USER="$KEYSTORE_USER"
		export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="$KEYSTORE_PASS"
	fi

	log "Configured Godot Android export settings: $settings_file"
}

prepare_android_gradle_build() {
	local build_dir="$REPO_ROOT/android/build"
	local src_zip="$TEMPLATE_DIR/android_source.zip"
	[[ -f "$src_zip" ]] || die "Godot Android Gradle source template missing: $src_zip"

	local marker="$build_dir/.mulingo_template_ver"
	if [[ ! -f "$marker" || "$(cat "$marker" 2>/dev/null || true)" != "${GODOT_TEMPLATE_VERSION}-v4" ]]; then
		log "Extracting Godot ${GODOT_TEMPLATE_VERSION} Android Gradle template into android/build/..."
		rm -rf "$build_dir"
		mkdir -p "$build_dir"
		unzip -qo "$src_zip" -d "$build_dir"
		printf '%s' "${GODOT_TEMPLATE_VERSION}-v4" > "$marker"
	fi
	printf '%s\n' "${GODOT_TEMPLATE_VERSION}" > "$REPO_ROOT/android/.build_version"

	# Always sync our native Android Credential Manager plugin Java source
	local plugin_src="$REPO_ROOT/android/mulingo_auth/src/com/mulingo/auth/MulingoAndroidAuthPlugin.java"
	local plugin_dst="$build_dir/src/com/mulingo/auth/MulingoAndroidAuthPlugin.java"
	[[ -f "$plugin_src" ]] || die "Missing native Android Auth plugin source: $plugin_src"
	mkdir -p "$(dirname "$plugin_dst")"
	cp -f "$plugin_src" "$plugin_dst"

	# Resolve Web Client ID (client_type=3) from gitignored google-services.json or .env
	local web_client_id=""
	local web_client_src=""
	if [[ -f "$REPO_ROOT/google-services.json" ]] && command -v python3 >/dev/null 2>&1; then
		web_client_id="$(python3 - "$REPO_ROOT/google-services.json" <<'PY'
import json, sys
try:
    with open(sys.argv[1], 'r', encoding='utf-8') as f:
        data = json.load(f)
    for cl in data.get('client', []):
        for oc in cl.get('oauth_client', []):
            if oc.get('client_type') == 3 and oc.get('client_id'):
                print(oc['client_id'].strip())
                raise SystemExit(0)
        for oc in cl.get('services', {}).get('appinvite_service', {}).get('other_platform_oauth_client', []):
            if oc.get('client_type') == 3 and oc.get('client_id'):
                print(oc['client_id'].strip())
                raise SystemExit(0)
except Exception:
    pass
PY
)"
		[[ -n "$web_client_id" ]] && web_client_src="google-services.json"
	fi

	if [[ -z "$web_client_id" ]]; then
		local env_wcid="${FIREBASE_ANDROID_GOOGLE_WEB_CLIENT_ID:-${FIREBASE_GOOGLE_WEB_CLIENT_ID:-}}"
		if [[ -z "$env_wcid" && -f "$REPO_ROOT/.env.android" ]]; then
			env_wcid="$(grep -E '^(export )?FIREBASE_(ANDROID_)?GOOGLE_WEB_CLIENT_ID=' "$REPO_ROOT/.env.android" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '"\r'\'' ' || true)"
		fi
		if [[ -z "$env_wcid" && -f "$REPO_ROOT/.env" ]]; then
			env_wcid="$(grep -E '^(export )?FIREBASE_(ANDROID_)?GOOGLE_WEB_CLIENT_ID=' "$REPO_ROOT/.env" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '"\r'\'' ' || true)"
		fi
		if [[ -n "$env_wcid" ]]; then
			web_client_id="$env_wcid"
			web_client_src=".env"
		fi
	fi

	# Resolve monotonic Android versionCode & versionName from git commit count (zero dirty git files!)
	local commit_count="1"
	if command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
		commit_count="$(git -C "$REPO_ROOT" rev-list --count HEAD 2>/dev/null || echo 1)"
	fi
	[[ "$commit_count" =~ ^[0-9]+$ && "$commit_count" -ge 1 ]] || commit_count="1"

	local base_ver="0.1"
	if [[ -f "$REPO_ROOT/export_presets.cfg" ]]; then
		local raw_vn=""
		raw_vn="$(sed -n 's/^version\/name="\([^"]*\)".*/\1/p' "$REPO_ROOT/export_presets.cfg" | head -n 1 || true)"
		if [[ "$raw_vn" =~ ^([0-9]+\.[0-9]+) ]]; then
			base_ver="${BASH_REMATCH[1]}"
		fi
	fi
	APP_VERSION_CODE="${VERSION_CODE:-$commit_count}"
	APP_VERSION_NAME="${VERSION_NAME:-${base_ver}.${APP_VERSION_CODE}}"
	log "[OK]   Android Version:       ${APP_VERSION_NAME} (versionCode ${APP_VERSION_CODE})"

	# Patch Gradle wrapper, config.gradle, build.gradle, and AndroidManifest.xml idempotently
	python3 - "$build_dir" "$JAVA_MAJOR" "$web_client_id" "$APP_VERSION_CODE" "$APP_VERSION_NAME" <<'PY'
import os, re, sys

build_dir, java_major_s, web_client_id, app_ver_code, app_ver_name = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
java_major = int(java_major_s) if java_major_s.isdigit() else 17
use_j21 = java_major >= 21

# 1. Gradle wrapper -> 8.7 (supports JDK 17 and JDK 21)
wp = os.path.join(build_dir, "gradle", "wrapper", "gradle-wrapper.properties")
if os.path.exists(wp):
    txt = open(wp, "r", encoding="utf-8").read()
    txt = re.sub(r"gradle-[0-9.]+-bin\.zip", "gradle-8.7-bin.zip", txt)
    open(wp, "w", encoding="utf-8").write(txt)

# 2. config.gradle -> AGP 8.4.2, Kotlin 1.9.22, minSdk 24, matching Java version
cg = os.path.join(build_dir, "config.gradle")
if os.path.exists(cg):
    txt = open(cg, "r", encoding="utf-8").read()
    txt = txt.replace("androidGradlePlugin: '8.2.0'", "androidGradlePlugin: '8.4.2'")
    txt = txt.replace("kotlinVersion      : '1.9.20'", "kotlinVersion      : '1.9.22'")
    txt = txt.replace("minSdk             : 21", "minSdk             : 24")
    if use_j21:
        txt = txt.replace("JavaVersion.VERSION_17", "JavaVersion.VERSION_21")
    open(cg, "w", encoding="utf-8").write(txt)

# 3. build.gradle -> AndroidX Credential Manager + GoogleID deps, relaxed Java check, mulingo_web_client_id string res
bg = os.path.join(build_dir, "build.gradle")
if os.path.exists(bg):
    txt = open(bg, "r", encoding="utf-8").read()
    dep_marker = "// MULINGO_NATIVE_AUTH_DEPS"
    if dep_marker not in txt:
        deps = """    // MULINGO_NATIVE_AUTH_DEPS
    implementation 'androidx.credentials:credentials:1.3.0'
    implementation 'androidx.credentials:credentials-play-services-auth:1.3.0'
    implementation 'com.google.android.libraries.identity.googleid:googleid:1.1.1'
"""
        txt = txt.replace(
            '    implementation "androidx.core:core-splashscreen:$versions.splashscreenVersion"\n',
            '    implementation "androidx.core:core-splashscreen:$versions.splashscreenVersion"\n' + deps,
            1
        )
    # Inject or update mulingo_web_client_id resValue cleanly
    safe_id = web_client_id.replace("\\", "").replace('"', "").replace("'", "").strip()
    res_line = f'        resValue "string", "mulingo_web_client_id", "{safe_id}" // MULINGO_WEB_CLIENT_ID'
    if "// MULINGO_WEB_CLIENT_ID" in txt:
        txt = re.sub(r'.*// MULINGO_WEB_CLIENT_ID.*', res_line, txt)
    else:
        txt = txt.replace(
            "        applicationId getExportPackageName()\n",
            "        applicationId getExportPackageName()\n" + res_line + "\n",
            1
        )
    # Inject monotonic git-based versionCode / versionName (never dirties tracked export_presets.cfg!)
    vc_line = f'        versionCode {int(app_ver_code)} // MULINGO_VERSION_CODE'
    vn_line = f'        versionName "{app_ver_name}" // MULINGO_VERSION_NAME'
    if "// MULINGO_VERSION_CODE" in txt:
        txt = re.sub(r'.*// MULINGO_VERSION_CODE.*', vc_line, txt)
    else:
        txt = txt.replace("        versionCode getExportVersionCode()", vc_line, 1)
    if "// MULINGO_VERSION_NAME" in txt:
        txt = re.sub(r'.*// MULINGO_VERSION_NAME.*', vn_line, txt)
    else:
        txt = txt.replace("        versionName getExportVersionName()", vn_line, 1)
    # Relax validateJavaVersion to allow JDK 17..21
    txt = txt.replace(
        "if (JavaVersion.current() != versions.javaVersion) {",
        "if (!JavaVersion.current().isCompatibleWith(JavaVersion.VERSION_17)) {"
    )
    open(bg, "w", encoding="utf-8").write(txt)

# 4. AndroidManifest.xml -> Register Godot v2 plugin MulingoAndroidAuth
mf = os.path.join(build_dir, "AndroidManifest.xml")
if os.path.exists(mf):
    txt = open(mf, "r", encoding="utf-8").read()
    meta_marker = 'org.godotengine.plugin.v2.MulingoAndroidAuth'
    if meta_marker not in txt:
        meta = (
            '        <meta-data\n'
            '            android:name="org.godotengine.plugin.v2.MulingoAndroidAuth"\n'
            '            android:value="com.mulingo.auth.MulingoAndroidAuthPlugin" />\n'
        )
        txt = txt.replace("        <activity", meta + "\n        <activity", 1)
        open(mf, "w", encoding="utf-8").write(txt)
PY

	if [[ -n "$web_client_id" ]]; then
		log "[OK]   Native Android Auth:   MulingoAndroidAuth bundled (Web Client ID from ${web_client_src})"
	else
		log "[INFO] Native Android Auth:   MulingoAndroidAuth bundled (drop google-services.json in repo root or set FIREBASE_GOOGLE_WEB_CLIENT_ID in .env)"
	fi
}

verify_apk() {
	local apk="$1"
	[[ -s "$apk" ]] || die "Exported APK is missing or empty: $apk"

	require_cmd unzip
	local entries=""
	entries="$(unzip -Z1 "$apk" 2>/dev/null || unzip -l "$apk")"

	local required=""
	for required in "AndroidManifest.xml" "classes.dex" "lib/arm64-v8a/libgodot_android.so"; do
		grep -Fq "$required" <<<"$entries" || die "APK verification failed: missing required entry '$required'"
	done

	log "Verifying APK cryptographic signature with apksigner..."
	"$APKSIGNER_BIN" verify --verbose "$apk"

	local bytes=""
	bytes="$(wc -c < "$apk" | tr -d '[:space:]')"
	local human=""
	human="$(du -h "$apk" | awk '{print $1}')"
	local rel_path="${apk#"$REPO_ROOT"/}"

	local sha1=""
	sha1="$("$KEYTOOL_BIN" -list -v -keystore "$KEYSTORE_PATH" -storepass "$KEYSTORE_PASS" -alias "$KEYSTORE_USER" 2>/dev/null | sed -n 's/^[[:space:]]*SHA1:[[:space:]]*//p' | head -n 1 || true)"

	printf '\n'
	printf '============================================================\n'
	printf '  Mulingo Android APK Ready!\n'
	printf '  APK Path : %s\n' "$rel_path"
	printf '  Version  : %s (code %s)\n' "${APP_VERSION_NAME:-0.1.1}" "${APP_VERSION_CODE:-1}"
	printf '  APK Size : %s (%s bytes)\n' "$human" "$bytes"
	printf '  Signed   : VERIFIED (apksigner verify passed)\n'
	if [[ -n "$sha1" ]]; then
		printf '  SHA-1    : %s\n' "$sha1"
	fi
	printf '  Sideload : adb install -r %s\n' "$rel_path"
	printf '============================================================\n'
}

# ---------------------------------------------------------------------------
# Gitignored .env loader & per-platform redacted status printer (never echoes secret values)
# Precedence (highest to lowest):
#   1. Already-exported non-empty shell environment variables
#   2. Platform-specific .env.<platform> (optional, e.g. .env.android, .env.windows)
#   3. Shared .env (created via `make initenv`, supports FIREBASE_<PLATFORM>_* overrides)
# ---------------------------------------------------------------------------
GEMINI_KEY_SOURCE=""
FIREBASE_KEY_SOURCE=""
FIREBASE_PROJ_SOURCE=""
FIREBASE_RESOLVED_API_KEY=""
FIREBASE_RESOLVED_PROJECT_ID=""
FIREBASE_RESOLVED_APP_ID=""

trim_ws() {
	local s="$1"
	s="${s#"${s%%[![:space:]]*}"}"
	s="${s%"${s##*[![:space:]]}"}"
	printf '%s' "$s"
}

normalize_env_platform() {
	case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in
		android) echo "android" ;;
		win|win64|windows) echo "windows" ;;
		linux|x11) echo "linux" ;;
		mac|macos|osx|darwin) echo "macos" ;;
		web|html5) echo "web" ;;
		*) echo "android" ;;
	esac
}

parse_dotenv_for_platform() {
	local file_path="$1"
	local source_label="$2"
	local scoped_plat="$3"
	local plat_up="$4"
	local shell_set="$5"
	[[ -f "$file_path" ]] || return 0

	local line="" raw_key="" key="" val=""
	while IFS= read -r line || [[ -n "$line" ]]; do
		line="${line%$'\r'}"
		line="$(trim_ws "$line")"
		[[ -z "$line" || "$line" == \#* ]] && continue
		if [[ "$line" == export[[:space:]]* ]]; then
			line="$(trim_ws "${line#export}")"
		fi
		[[ "$line" == *=* ]] || continue
		raw_key="${line%%=*}"
		val="${line#*=}"
		key="$(trim_ws "$raw_key")"
		val="$(trim_ws "$val")"
		if [[ "$val" == \"*\" && ${#val} -ge 2 ]]; then
			val="${val:1:${#val}-2}"
		elif [[ "$val" == \'*\' && ${#val} -ge 2 ]]; then
			val="${val:1:${#val}-2}"
		elif [[ "$val" == \#* ]]; then
			val=""
		elif [[ "$val" == *" #"* ]]; then
			val="$(trim_ws "${val%% #*}")"
		fi
		[[ -z "$val" ]] && continue
		[[ "$shell_set" == *" $key "* ]] && continue

		case "$key" in
			GEMINI_API_KEY|GOOGLE_API_KEY)
				export "$key=$val"
				GEMINI_KEY_SOURCE="$source_label"
				;;
			GEMINI_MODEL)
				export "$key=$val"
				;;
			FIREBASE_API_KEY)
				if [[ -n "$scoped_plat" || -z "$FIREBASE_RESOLVED_API_KEY" || "$FIREBASE_KEY_SOURCE" == ".env (shared)" ]]; then
					FIREBASE_RESOLVED_API_KEY="$val"
					FIREBASE_KEY_SOURCE="$source_label"
				fi
				;;
			FIREBASE_PROJECT_ID)
				if [[ -n "$scoped_plat" || -z "$FIREBASE_RESOLVED_PROJECT_ID" || "$FIREBASE_PROJ_SOURCE" == ".env (shared)" ]]; then
					FIREBASE_RESOLVED_PROJECT_ID="$val"
					FIREBASE_PROJ_SOURCE="$source_label"
				fi
				;;
			FIREBASE_APP_ID)
				if [[ -n "$scoped_plat" || -z "$FIREBASE_RESOLVED_APP_ID" ]]; then
					FIREBASE_RESOLVED_APP_ID="$val"
				fi
				;;
			*)
				if [[ "$key" == "FIREBASE_${plat_up}_API_KEY" ]]; then
					FIREBASE_RESOLVED_API_KEY="$val"
					FIREBASE_KEY_SOURCE="${source_label} (${plat_up})"
				elif [[ "$key" == "FIREBASE_${plat_up}_PROJECT_ID" ]]; then
					FIREBASE_RESOLVED_PROJECT_ID="$val"
					FIREBASE_PROJ_SOURCE="${source_label} (${plat_up})"
				elif [[ "$key" == "FIREBASE_${plat_up}_APP_ID" ]]; then
					FIREBASE_RESOLVED_APP_ID="$val"
				fi
				;;
		esac
	done < "$file_path"
}

load_local_env_file() {
	local target_plat
	target_plat="$(normalize_env_platform "${1:-android}")"
	local plat_up
	plat_up="$(printf '%s' "$target_plat" | tr '[:lower:]' '[:upper:]')"

	GEMINI_KEY_SOURCE=""
	FIREBASE_KEY_SOURCE=""
	FIREBASE_PROJ_SOURCE=""
	FIREBASE_RESOLVED_API_KEY=""
	FIREBASE_RESOLVED_PROJECT_ID=""
	FIREBASE_RESOLVED_APP_ID=""

	local shell_set=" "
	local k=""
	for k in \
		GEMINI_API_KEY GOOGLE_API_KEY GEMINI_MODEL \
		FIREBASE_API_KEY FIREBASE_PROJECT_ID FIREBASE_APP_ID \
		"FIREBASE_${plat_up}_API_KEY" "FIREBASE_${plat_up}_PROJECT_ID" "FIREBASE_${plat_up}_APP_ID"; do
		if [[ -n "${!k:-}" ]]; then
			shell_set="${shell_set}${k} "
			if [[ "$k" == "GEMINI_API_KEY" || "$k" == "GOOGLE_API_KEY" ]]; then
				GEMINI_KEY_SOURCE="shell env"
			fi
		fi
	done

	parse_dotenv_for_platform "$REPO_ROOT/.env" ".env (shared)" "" "$plat_up" "$shell_set"
	parse_dotenv_for_platform "$REPO_ROOT/.env.${target_plat}" ".env.${target_plat}" "$target_plat" "$plat_up" "$shell_set"

	if [[ -n "${FIREBASE_API_KEY:-}" ]]; then
		FIREBASE_RESOLVED_API_KEY="$FIREBASE_API_KEY"
		FIREBASE_KEY_SOURCE="shell env (shared)"
	fi
	if [[ -n "${FIREBASE_PROJECT_ID:-}" ]]; then
		FIREBASE_RESOLVED_PROJECT_ID="$FIREBASE_PROJECT_ID"
		FIREBASE_PROJ_SOURCE="shell env (shared)"
	fi
	if [[ -n "${FIREBASE_APP_ID:-}" ]]; then
		FIREBASE_RESOLVED_APP_ID="$FIREBASE_APP_ID"
	fi
	local p_api_var="FIREBASE_${plat_up}_API_KEY"
	local p_proj_var="FIREBASE_${plat_up}_PROJECT_ID"
	local p_app_var="FIREBASE_${plat_up}_APP_ID"
	if [[ -n "${!p_api_var:-}" ]]; then
		FIREBASE_RESOLVED_API_KEY="${!p_api_var}"
		FIREBASE_KEY_SOURCE="shell env (${plat_up})"
	fi
	if [[ -n "${!p_proj_var:-}" ]]; then
		FIREBASE_RESOLVED_PROJECT_ID="${!p_proj_var}"
		FIREBASE_PROJ_SOURCE="shell env (${plat_up})"
	fi
	if [[ -n "${!p_app_var:-}" ]]; then
		FIREBASE_RESOLVED_APP_ID="${!p_app_var}"
	fi
}

print_env_config_status() {
	local target_plat
	target_plat="$(normalize_env_platform "${1:-android}")"
	load_local_env_file "$target_plat"

	local bundled=()
	[[ -f "$REPO_ROOT/.env" ]] && bundled+=(".env")
	[[ -f "$REPO_ROOT/.env.${target_plat}" ]] && bundled+=(".env.${target_plat}")
	[[ -f "$REPO_ROOT/secrets.json" ]] && bundled+=("secrets.json")

	if [[ ${#bundled[@]} -gt 0 ]]; then
		log "Bundling gitignored config for ${target_plat}: ${bundled[*]} (values never logged)"
	else
		log "No local .env or .env.${target_plat} found — building offline-default ${target_plat} package (run 'make initenv' to configure keys)"
	fi

	if [[ -n "${GEMINI_API_KEY:-${GOOGLE_API_KEY:-}}" ]]; then
		log "[OK]   Gemini key:            configured (source: ${GEMINI_KEY_SOURCE:-env}, model: ${GEMINI_MODEL:-gemini-3.8-flash})"
	else
		log "[INFO] Gemini key:            not set in .env (optional; run 'make initenv')"
	fi

	if [[ -n "$FIREBASE_RESOLVED_PROJECT_ID" && -n "$FIREBASE_RESOLVED_API_KEY" ]]; then
		log "[OK]   Firebase (${target_plat}): configured (API key: ${FIREBASE_KEY_SOURCE}, project: ${FIREBASE_PROJ_SOURCE})"
	elif [[ -n "$FIREBASE_RESOLVED_PROJECT_ID" || -n "$FIREBASE_RESOLVED_API_KEY" ]]; then
		log "[WARN] Firebase (${target_plat}): partially configured — both API key and project ID are required"
	else
		log "[INFO] Firebase (${target_plat}): not set (optional — offline save active)"
	fi
}

main() {
	detect_os_arch
	mkdir -p "$CACHE_DIR"

	case "$MODE" in
		print-godot)
			ensure_godot
			printf '%s\n' "$GODOT_BIN"
			return 0
			;;
		ensure-templates)
			ensure_templates "$TEMPLATE_KIND"
			return 0
			;;
		env-status)
			print_env_config_status "$ENV_TARGET_PLATFORM"
			return 0
			;;
	esac

	if [[ "$RELEASE" == "1" ]]; then
		[[ -n "${KEYSTORE:-}" ]] || die "RELEASE=1 requires KEYSTORE=/path/to/release.keystore (usage: make apk-release KEYSTORE=... KEYSTORE_USER=... KEYSTORE_PASS=...)"
		[[ -f "$KEYSTORE" ]] || die "Release keystore not found: $KEYSTORE"
		[[ -n "${KEYSTORE_USER:-}" ]] || die "RELEASE=1 requires KEYSTORE_USER=<alias>"
		[[ -n "${KEYSTORE_PASS:-}" ]] || die "RELEASE=1 requires KEYSTORE_PASS=<password>"
	fi

	if [[ -z "${OUT_APK:-}" ]]; then
		if [[ "$RELEASE" == "1" ]]; then
			OUT_APK="$REPO_ROOT/builds/android/Mulingo-release.apk"
		else
			OUT_APK="$REPO_ROOT/builds/android/Mulingo.apk"
		fi
	elif [[ "$OUT_APK" != /* ]]; then
		OUT_APK="$REPO_ROOT/$OUT_APK"
	fi

	ensure_godot
	ensure_templates android
	ensure_android_sdk
	detect_java_sdk
	ensure_keystore
	prepare_android_gradle_build
	configure_godot_editor_settings

	mkdir -p "$(dirname "$OUT_APK")"
	rm -f "$OUT_APK" "${OUT_APK}.idsig"

	log "Importing project resources..."
	"$GODOT_BIN" --headless --path "$REPO_ROOT" --import --quit

	print_env_config_status android

	if [[ "$RELEASE" == "1" ]]; then
		log "Exporting release Android APK -> $OUT_APK"
		"$GODOT_BIN" --headless --path "$REPO_ROOT" --export-release "Android" "$OUT_APK"
	else
		log "Exporting debug Android APK -> $OUT_APK"
		"$GODOT_BIN" --headless --path "$REPO_ROOT" --export-debug "Android" "$OUT_APK"
	fi

	verify_apk "$OUT_APK"
}

main
