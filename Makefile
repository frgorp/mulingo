# Mulingo (Flutter) build, test & verification Makefile
#
# Run `make help` for a summary of available targets.
# Cached Flutter SDK (3.50.4) is stored outside the repo in ~/.cache/mulingo-toolchain
# (override with MULINGO_TOOLCHAIN_DIR or put `flutter` on PATH).

SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help
.PHONY: help initenv env-init test analyze apk apk-release distribute distribution distribute-release distribute-debug firebase-login linux win64 windows web run clean

BUILD_SCRIPT := ./tools/build_apk.sh
DIST_SCRIPT  := ./tools/distribute_firebase.sh
OUT_APK      ?= builds/android/Mulingo.apk

help: ## Show available targets
	@printf 'Mulingo Flutter Makefile Targets:\n\n'
	@printf '  make initenv             Create gitignored .env from .env.example (if missing)\n'
	@printf '  make test                Run `flutter analyze` and the full automated Flutter test suite\n'
	@printf '  make analyze             Run `flutter analyze` static checks\n'
	@printf '  make apk                 Build signed debug Android APK (builds/android/Mulingo.apk)\n'
	@printf '  make apk-release         Build release Android APK (builds/android/Mulingo.apk)\n'
	@printf '  make distribute          Build release (prod) APK & upload to Firebase App Distribution\n'
	@printf '  make distribute-debug    Build debug APK & upload to Firebase App Distribution\n'
	@printf '  make firebase-login      Sign into Firebase CLI (needed once before `make distribute`)\n'
	@printf '  make linux               Build native Linux desktop bundle\n'
	@printf '  make win64               Build native Windows x64 bundle (run on Windows)\n'
	@printf '  make web                 Build Flutter web bundle\n'
	@printf '  make run                 Launch Mulingo locally via `flutter run`\n'
	@printf '  make clean               Remove build/ and builds/ (preserves cached Flutter SDK)\n'
	@printf '  make help                Print this help summary\n'

initenv: ## Create gitignored .env from .env.example (if missing)
	@if [ ! -f .env ]; then \
		cp .env.example .env && printf '[mulingo] Created gitignored .env from .env.example\n'; \
	else \
		printf '[mulingo] .env already exists (left untouched)\n'; \
	fi

env-init: initenv

analyze: ## Run flutter analyze
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	"$$FLUTTER_BIN" analyze

test: ## Run static analysis and full Flutter unit + widget test suite
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	"$$FLUTTER_BIN" analyze && "$$FLUTTER_BIN" test

apk: ## Build Android debug APK (builds/android/Mulingo.apk)
	@chmod +x $(BUILD_SCRIPT)
	@OUT_APK="$(OUT_APK)" $(BUILD_SCRIPT)

apk-release: ## Build Android release APK (builds/android/Mulingo.apk)
	@chmod +x $(BUILD_SCRIPT)
	@RELEASE=1 OUT_APK="$(OUT_APK)" $(BUILD_SCRIPT)

firebase-login: ## Authenticate Firebase CLI for App Distribution
	@chmod +x $(DIST_SCRIPT)
	@$(DIST_SCRIPT) --login

distribute: ## Build release (prod) APK and upload to Firebase App Distribution
	@chmod +x $(DIST_SCRIPT)
	@RELEASE=1 $(DIST_SCRIPT)

distribution: distribute

distribute-release: distribute

distribute-debug: ## Build debug APK and upload to Firebase App Distribution
	@chmod +x $(DIST_SCRIPT)
	@RELEASE=0 $(DIST_SCRIPT)

linux: ## Build native Linux desktop bundle
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	"$$FLUTTER_BIN" build linux --release

win64: ## Build native Windows x64 bundle (run on Windows)
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	"$$FLUTTER_BIN" build windows --release

windows: win64

BASE_HREF    ?= /mulingo/

web: ## Build Flutter web bundle (for GitHub Pages; overrides: BASE_HREF=/)
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	DEFINES=(); \
	for envfile in .env .env.web; do \
		if [ -f "$$envfile" ]; then \
			while IFS= read -r line || [ -n "$$line" ]; do \
				line="$${line#export }"; \
				case "$$line" in \
					FIREBASE_API_KEY=*|FIREBASE_PROJECT_ID=*|FIREBASE_APP_ID=*|FIREBASE_AUTH_DOMAIN=*|FIREBASE_WEB_API_KEY=*|FIREBASE_WEB_PROJECT_ID=*|FIREBASE_WEB_APP_ID=*|FIREBASE_WEB_AUTH_DOMAIN=*) \
						k="$${line%%=*}"; v="$${line#*=}"; v="$${v#\"}"; v="$${v%\"}"; v="$${v#\'}"; v="$${v%\'}"; \
						[ -n "$$v" ] && DEFINES+=("--dart-define=$$k=$$v") ;; \
				esac; \
			done < "$$envfile"; \
		fi; \
	done; \
	"$$FLUTTER_BIN" build web --release --base-href "$(BASE_HREF)" $${DEFINES[@]+"$${DEFINES[@]}"}; \
	touch build/web/.nojekyll

run: ## Run Mulingo interactively
	@set -euo pipefail; \
	chmod +x $(BUILD_SCRIPT); \
	FLUTTER_BIN="$$($(BUILD_SCRIPT) --print-flutter)"; \
	"$$FLUTTER_BIN" run

clean: ## Remove build artifacts (preserves cached toolchains)
	@rm -rf build builds
	@printf '[mulingo] Cleaned build/ and builds/ (cached toolchains in %s preserved).\n' "$${MULINGO_TOOLCHAIN_DIR:-$$HOME/.cache/mulingo-toolchain}"
