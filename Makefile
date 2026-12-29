# Mulingo build & verification Makefile
#
# Run `make help` for a summary of available targets.
# Cached toolchains (Godot 4.3, export templates, Android build-tools, debug keystore)
# are stored outside the repo in ~/.cache/mulingo-toolchain (override with MULINGO_TOOLCHAIN_DIR).

SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help
.PHONY: help apk apk-release test linux clean

BUILD_SCRIPT := ./tools/build_apk.sh
LINUX_OUT    := builds/linux/Mulingo.x86_64

help: ## Show available targets
	@printf 'Mulingo Makefile Targets:\n\n'
	@printf '  make apk           Bootstrap local toolchain, build & verify signed debug APK (builds/android/Mulingo.apk)\n'
	@printf '  make apk-release   Build & verify signed release APK (set KEYSTORE, KEYSTORE_USER, KEYSTORE_PASS)\n'
	@printf '  make test          Run the headless automated test suite (res://tests/test_runner.tscn)\n'
	@printf '  make linux         Export standalone Linux/X11 binary (builds/linux/Mulingo.x86_64)\n'
	@printf '  make clean         Remove builds/ (preserves cached toolchains in ~/.cache/mulingo-toolchain)\n'
	@printf '  make help          Print this help summary\n\n'
	@printf 'Optional overrides:\n'
	@printf '  GODOT=/path/to/godot                 Use a specific Godot 4.3 executable\n'
	@printf '  MULINGO_TOOLCHAIN_DIR=/custom/cache  Override local toolchain cache directory\n'
	@printf '  OUT_APK=builds/android/Custom.apk    Override APK output path\n'

apk: ## Build & verify signed debug Android APK
	@chmod +x $(BUILD_SCRIPT)
	@$(BUILD_SCRIPT)

apk-release: ## Build & verify signed release Android APK
	@chmod +x $(BUILD_SCRIPT)
	@RELEASE=1 $(BUILD_SCRIPT)

test: ## Run headless Godot test suite
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	GODOT_BIN="$$($(BUILD_SCRIPT) --print-godot)"; \
	if [[ ! -d .godot ]]; then \
		"$$GODOT_BIN" --headless --path . --import --quit; \
	fi; \
	"$$GODOT_BIN" --headless --path . res://tests/test_runner.tscn

linux: ## Export standalone Linux/X11 binary
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	GODOT_BIN="$$($(BUILD_SCRIPT) --print-godot)"; \
	$(BUILD_SCRIPT) --ensure-templates linux; \
	mkdir -p "$$(dirname "$(LINUX_OUT)")"; \
	"$$GODOT_BIN" --headless --path . --import --quit; \
	"$$GODOT_BIN" --headless --path . --export-release "Linux/X11" "$(LINUX_OUT)"; \
	test -s "$(LINUX_OUT)"; \
	printf '\n[mulingo] Linux export ready: %s (%s)\n' "$(LINUX_OUT)" "$$(du -h "$(LINUX_OUT)" | awk '{print $$1}')"

clean: ## Remove generated builds/ directory (preserves toolchain cache)
	@rm -rf builds
	@printf '[mulingo] Cleaned builds/ (cached toolchains in %s preserved).\n' "$${MULINGO_TOOLCHAIN_DIR:-$$HOME/.cache/mulingo-toolchain}"
