# Mulingo build & verification Makefile
#
# Run `make help` for a summary of available targets.
# Cached toolchains (Godot 4.3, export templates, Android build-tools, debug keystore)
# are stored outside the repo in ~/.cache/mulingo-toolchain (override with MULINGO_TOOLCHAIN_DIR).

SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help
.PHONY: help initenv env-init apk apk-release distribute distribution distribute-release firebase-login test linux win64 windows clean

BUILD_SCRIPT := ./tools/build_apk.sh
DIST_SCRIPT  := ./tools/distribute_firebase.sh
LINUX_OUT    ?= builds/linux/Mulingo.x86_64
WIN64_OUT    ?= $(if $(OUT_WIN64),$(OUT_WIN64),builds/windows/Mulingo.exe)

help: ## Show available targets
	@printf 'Mulingo Makefile Targets:\n\n'
	@printf '  make initenv       Create gitignored .env from .env.example (if missing)\n'
	@printf '  make apk           Bootstrap local toolchain, build & verify signed debug APK (builds/android/Mulingo.apk)\n'
	@printf '  make apk-release   Build & verify signed release APK (set KEYSTORE, KEYSTORE_USER, KEYSTORE_PASS)\n'
	@printf '  make distribute    Build debug APK & upload to Firebase App Distribution (alias: make distribution)\n'
	@printf '  make distribute-release  Build signed release APK & upload to Firebase App Distribution\n'
	@printf '  make firebase-login      Sign into Firebase CLI (needed once before `make distribute`)\n'
	@printf '  make test          Run the headless automated test suite (res://tests/test_runner.tscn)\n'
	@printf '  make linux         Export standalone Linux/X11 binary (builds/linux/Mulingo.x86_64)\n'
	@printf '  make win64         Export standalone native Windows x86_64 executable (builds/windows/Mulingo.exe)\n'
	@printf '  make clean         Remove builds/ (preserves cached toolchains in ~/.cache/mulingo-toolchain)\n'
	@printf '  make help          Print this help summary\n\n'
	@printf 'Optional overrides:\n'
	@printf '  GODOT=/path/to/godot                 Use a specific Godot 4.3 executable\n'
	@printf '  MULINGO_TOOLCHAIN_DIR=/custom/cache  Override local toolchain cache directory\n'
	@printf '  OUT_APK=builds/android/Custom.apk    Override APK output path\n'
	@printf '  OUT_WIN64=builds/windows/Custom.exe  Override Win64 EXE output path\n'
	@printf '  TESTER_GROUPS=testers                Firebase App Distribution tester group(s)\n'
	@printf '  TESTERS=a@b.com,c@d.com              Firebase App Distribution tester email(s)\n'
	@printf '  NOTES="What changed"                 Release notes (defaults to latest git commit)\n'
	@printf '  SKIP_BUILD=1 / DRY_RUN=1             Skip APK rebuild or dry-run `make distribute`\n'

initenv: ## Create gitignored .env from .env.example (if missing)
	@if [ ! -f .env ]; then \
		cp .env.example .env && printf '[mulingo] Created gitignored .env from .env.example\n'; \
	else \
		printf '[mulingo] .env already exists (left untouched)\n'; \
	fi

env-init: initenv

apk: ## Build & verify signed debug Android APK
	@chmod +x $(BUILD_SCRIPT)
	@$(BUILD_SCRIPT)

apk-release: ## Build & verify signed release Android APK
	@chmod +x $(BUILD_SCRIPT)
	@RELEASE=1 $(BUILD_SCRIPT)

firebase-login: ## Authenticate Firebase CLI for App Distribution
	@chmod +x $(DIST_SCRIPT)
	@$(DIST_SCRIPT) --login

distribute: ## Build debug APK and upload to Firebase App Distribution
	@chmod +x $(DIST_SCRIPT)
	@$(DIST_SCRIPT)

distribution: distribute

distribute-release: ## Build signed release APK and upload to Firebase App Distribution
	@chmod +x $(DIST_SCRIPT)
	@RELEASE=1 $(DIST_SCRIPT)

test: ## Run headless Godot test suite
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	GODOT_BIN="$$($(BUILD_SCRIPT) --print-godot)"; \
	"$$GODOT_BIN" --headless --path . --import --quit >/dev/null; \
	"$$GODOT_BIN" --headless --path . res://tests/test_runner.tscn

linux: ## Export standalone Linux/X11 binary
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	GODOT_BIN="$$($(BUILD_SCRIPT) --print-godot)"; \
	$(BUILD_SCRIPT) --ensure-templates linux; \
	$(BUILD_SCRIPT) --env-status linux; \
	mkdir -p "$$(dirname "$(LINUX_OUT)")"; \
	"$$GODOT_BIN" --headless --path . --import --quit; \
	"$$GODOT_BIN" --headless --path . --export-release "Linux/X11" "$(LINUX_OUT)"; \
	test -s "$(LINUX_OUT)"; \
	printf '\n[mulingo] Linux export ready: %s (%s)\n' "$(LINUX_OUT)" "$$(du -h "$(LINUX_OUT)" | awk '{print $$1}')"

win64: ## Export standalone native Windows x86_64 executable (with embedded PCK)
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	GODOT_BIN="$$($(BUILD_SCRIPT) --print-godot)"; \
	$(BUILD_SCRIPT) --ensure-templates win64; \
	$(BUILD_SCRIPT) --env-status windows; \
	mkdir -p "$$(dirname "$(WIN64_OUT)")"; \
	"$$GODOT_BIN" --headless --path . --import --quit; \
	"$$GODOT_BIN" --headless --path . --export-release "Windows Desktop" "$(WIN64_OUT)"; \
	test -s "$(WIN64_OUT)"; \
	MAGIC="$$(LC_ALL=C head -c 2 "$(WIN64_OUT)")"; \
	test "$$MAGIC" = "MZ" || { printf '[mulingo] ERROR: %s does not have a valid Windows PE (MZ) header.\n' "$(WIN64_OUT)" >&2; exit 1; }; \
	printf '\n[mulingo] Win64 native export ready: %s (%s)\n' "$(WIN64_OUT)" "$$(du -h "$(WIN64_OUT)" | awk '{print $$1}')"

windows: win64

clean: ## Remove generated builds/ directory (preserves toolchain cache)
	@rm -rf builds
	@printf '[mulingo] Cleaned builds/ (cached toolchains in %s preserved).\n' "$${MULINGO_TOOLCHAIN_DIR:-$$HOME/.cache/mulingo-toolchain}"
