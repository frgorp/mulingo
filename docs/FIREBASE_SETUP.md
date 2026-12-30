# Local Configuration (`.env`) — Gemini API Key & Pure Firebase Cloud Sync

Mulingo is **100% offline-first**: all learner profiles, daily streaks, XP, gems, badges, imported songs, and composed melodies are saved locally (`mulingo_save.json` in app support storage) and work with zero internet or API keys.

When you want to configure a **Gemini API key** (unlocking optional **`✨ AI Scan (Gemini)`** multimodal Sheet Music Photo OMR alongside the always-working offline OMR scanner) and/or **Pure Firebase Family Cloud Sync** (free Spark plan — **zero Google Cloud Console setup required!**), **all local secrets live in ONE gitignored `.env` file** at the repo root (just like Penpal). Mulingo also includes 1-tap **Offline Save Backup & Restore** (clipboard JSON export + conflict-free merge) right inside **Profile → Cloud Sync** so you can move progress between devices even without Firebase.

---

## 1. Create Your Local `.env` (`make initenv` — Never Committed!)

```bash
make initenv
# (or: cp .env.example .env)
```

`.env` (along with `.env*.local` and legacy `secrets.json`) is listed in `.gitignore`, so your credentials will **never** be committed to Git.

```dotenv
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
GEMINI_MODEL=gemini-3.8-flash

# Shared Firebase defaults (fallback for any platform without an override below)
FIREBASE_API_KEY=YOUR_SHARED_FIREBASE_WEB_API_KEY
FIREBASE_PROJECT_ID=YOUR_SHARED_FIREBASE_PROJECT_ID
FIREBASE_APP_ID=

# Optional per-platform Firebase setups (override any subset or use separate Firebase apps/projects!)
FIREBASE_ANDROID_API_KEY=
FIREBASE_ANDROID_PROJECT_ID=
FIREBASE_ANDROID_APP_ID=

FIREBASE_WINDOWS_API_KEY=
FIREBASE_WINDOWS_PROJECT_ID=
FIREBASE_WINDOWS_APP_ID=

FIREBASE_LINUX_API_KEY=
FIREBASE_LINUX_PROJECT_ID=
FIREBASE_LINUX_APP_ID=

FIREBASE_MACOS_API_KEY=
FIREBASE_MACOS_PROJECT_ID=
FIREBASE_MACOS_APP_ID=

FIREBASE_WEB_API_KEY=
FIREBASE_WEB_PROJECT_ID=
FIREBASE_WEB_APP_ID=
```

### Variable Reference (`.env`)
| Variable | Required? | Purpose |
| :--- | :---: | :--- |
| `GEMINI_API_KEY` | Optional | Google AI Studio / Gemini API key, read at runtime via `LocalSecrets.getGeminiApiKey()`. Unlocks **`✨ AI Scan (Gemini)`** multimodal sheet-music photo scanning in `SheetMusicImportDialog`. |
| `GEMINI_MODEL` | Optional | Active Gemini API model identifier (defaults to **`gemini-3.8-flash`**; `gemini-3.5-flash-lite` is also supported. Deprecated `1.x`/`2.0`/`2.5` model IDs are automatically upgraded via `LocalSecrets.normalizeGeminiModel()`). |
| `FIREBASE_API_KEY` / `FIREBASE_PROJECT_ID` / `FIREBASE_APP_ID` | Optional | Shared Firebase **Web API Key**, **Project ID**, and optional **App ID** used as fallback across all platforms. |
| `FIREBASE_<PLATFORM>_API_KEY` / `FIREBASE_<PLATFORM>_PROJECT_ID` / `FIREBASE_<PLATFORM>_APP_ID` | Optional | Per-platform Firebase overrides for `ANDROID`, `WINDOWS`, `LINUX`, `MACOS`, `WEB`, or `IOS` — override just the API key/App ID or point a platform to a completely separate Firebase project (e.g., staging vs. production)! |

> **Optional Separate Per-Platform Files (`.env.<platform>`):** If you prefer separate files per platform instead of keeping all platform keys in `.env`, create gitignored `.env.android`, `.env.windows`, `.env.linux`, `.env.macos`, or `.env.web` files with standard `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, and `FIREBASE_APP_ID`. `tools/build_apk.sh` reads `.env` + `.env.android` and passes keys via `--dart-define`.

> **Google Sign-In Only — Zero Google Cloud Console OAuth Setup Required:** Mulingo authenticates **exclusively with Google Sign-In** directly through the **Firebase Authentication REST API** (`accounts:createAuthUri` → `accounts:signInWithIdp`). There is **no Email/Password** or Anonymous sign-in, and you do **not** need to manually configure a Google Cloud OAuth client, `google_client_id`, or `google_client_secret` — Firebase handles Google OAuth internally using only your Firebase `FIREBASE_API_KEY` and `FIREBASE_PROJECT_ID`!

### How Builds & Runtime Read `.env`
- **APK Builds (`make apk` / `make apk-release`):** `tools/build_apk.sh` reads `.env` + `.env.android` and forwards configured keys via `--dart-define` without echoing raw secret values. When absent, builds produce a clean offline-default binary.
- **Precedence (`lib/services/local_secrets.dart`):**
  1. **OS environment variables** (`Platform.environment`: `FIREBASE_<PLATFORM>_*` → `FIREBASE_*`, `GEMINI_*`) — highest priority, ideal for CI or shell overrides.
  2. **Local / app-support `.env.<platform>` → `.env`** (plus legacy `secrets.json`) — lets you update keys locally without rebuilding.
  3. **Compile-time `--dart-define`** — injected automatically when building Android APKs with `make apk`.

---

## 2. Optional: Set Up a Free Firebase Project for Family Cloud Sync (Pure Firebase Google Sign-In!)
1. Go to [console.firebase.google.com](https://console.firebase.google.com/) and create a project (e.g., `mulingo-family`).
2. Under **Build → Authentication**, click **Get started** to initialize Authentication for the project, then under **Sign-in method**, enable **Google** *(select a project support email and click **Save** — leave Email/Password and Anonymous disabled!)*.
   - Verify `localhost` is listed under **Authentication → Settings → Authorized domains** *(Firebase includes `localhost` by default!)*.
   - **Troubleshooting `CONFIGURATION_NOT_FOUND`:** If Sign-In returns `CONFIGURATION_NOT_FOUND`, it means Firebase Authentication has not been initialized yet (**Build → Authentication → Get started**), Google Sign-In hasn't been enabled + saved, or `FIREBASE_API_KEY` in `.env` does not match the project's **Web API Key** (**Project Settings → General → Web API Key**).
3. Under **Build → Firestore Database**, create a database in production mode and add this rule so each Google account can only read/write its own family save:
   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /users/{uid}/mulingo/{docId} {
         allow read, write: if request.auth != null && request.auth.uid == uid;
       }
     }
   }
   ```
4. Run `make initenv` and copy **Web API Key** (`FIREBASE_API_KEY`) and **Project ID** (`FIREBASE_PROJECT_ID`) from **Project Settings → General** into your gitignored `.env` (or per-platform `FIREBASE_ANDROID_*` / `FIREBASE_WINDOWS_*` / `FIREBASE_LINUX_*` / `FIREBASE_MACOS_*` overrides).
5. Open Mulingo → tap your profile button → **Family Cloud Sync (Google via Firebase)** → tap **Sign in with Google**. Mulingo opens a local `http://localhost:<port>/login` bridge page running Firebase's own Web Auth SDK (`signInWithPopup` → Firebase's auto-authorized `https://<project_id>.firebaseapp.com/__/auth/handler` URI, with automatic redirect fallback), so there is **zero `redirect_uri_mismatch`** and **zero Google Cloud Console OAuth setup**. All learner profiles merge conflict-free across devices!

### Android Google Sign-In Configuration
To enable Google Sign-In on your Android build (`make apk` / `make distribute`):
1. **Add your APK's SHA-1 fingerprint in Firebase Console:**
   - In **Firebase Console → Project Settings → Your apps → Android (`com.mulingo.app`) → Add fingerprint**, paste your keystore's `SHA-1` and save.
2. **Provide the Firebase Web Client ID in `.env` (or `google-services.json`):**
   - Copy the **Web client ID** (`*.apps.googleusercontent.com`) from **Firebase Console → Authentication → Sign-in method → Google → Web SDK configuration** into `FIREBASE_GOOGLE_WEB_CLIENT_ID=` in your `.env`.
3. Rebuild & deploy with `make apk` (or `make distribute`)!

---

## 3. Modular Firestore v2 Schema (Zero Hardcoded Instrument Columns)

Mulingo stores family progress at the stable document path:

```text
users/{uid}/mulingo/save_v1
```

Keeping the `save_v1` document path ensures existing v1 family accounts upgrade seamlessly to schema v2 on their next sync with **zero data loss** and **zero Firestore Security Rules changes** (the `match /users/{uid}/mulingo/{docId}` rule above already covers every future schema update).

### Top-Level Firestore REST Fields (`CloudSync.buildFirestoreDocument`)
| Field | Firestore Type | Purpose |
| :--- | :--- | :--- |
| `schema_version` | `integerValue` | Local & cloud save version (`"2"`, matching `AppState.saveVersion`). |
| `updated_at` | `integerValue` | Unix timestamp (seconds) of the latest sync write. |
| `registered_instruments` | `arrayValue` (`stringValue[]`) | Union of all instrument IDs currently registered in `InstrumentRegistry` plus every instrument ID found across saved profiles (including custom/future modules). |
| `instrument_summaries` | `mapValue` | Dynamic map keyed by arbitrary `<instrument_id>` (zero hardcoded columns), aggregating `{ xp, sessions, lessons }` (`integerValue`) across all family profiles for quick console inspection or dashboards. |
| `payload_json` | `stringValue` | Full lossless JSON snapshot of `AppState.data`, parsed cleanly by `CloudSync.parseFirestoreDocument()` for both v1 and v2 documents. |

Example Firestore document layout:

```json
{
  "fields": {
    "schema_version": { "integerValue": "2" },
    "updated_at": { "integerValue": "1798512000" },
    "registered_instruments": {
      "arrayValue": {
        "values": [
          { "stringValue": "piano" },
          { "stringValue": "violin" },
          { "stringValue": "saxophone" }
        ]
      }
    },
    "instrument_summaries": {
      "mapValue": {
        "fields": {
          "piano": {
            "mapValue": {
              "fields": {
                "xp": { "integerValue": "240" },
                "sessions": { "integerValue": "6" },
                "lessons": { "integerValue": "5" }
              }
            }
          },
          "saxophone": {
            "mapValue": {
              "fields": {
                "xp": { "integerValue": "90" },
                "sessions": { "integerValue": "2" },
                "lessons": { "integerValue": "2" }
              }
            }
          }
        }
      }
    },
    "payload_json": { "stringValue": "{\"version\":2,\"active_profile_id\":\"...\",\"profiles\":[...]}" }
  }
}
```

### Per-Profile `instrument_progress.<instrument_id>` Structure
Inside local `mulingo_save.json` (and `payload_json`), every profile stores a dynamic `instrument_progress` map keyed by any `instrument_id: String` (alongside legacy flat fields for 100% backward compatibility with v1 clients):

```json
"instrument_progress": {
  "<instrument_id>": {
    "xp": 90,
    "sessions": 2,
    "last_played_date": "2026-12-28",
    "completed_lessons": {
      "saxophone_core_notes": {
        "stars": 3,
        "best_accuracy": 0.96,
        "completions": 1
      }
    },
    "note_mastery": {
      "65": { "hits": 5, "misses": 1 }
    },
    "custom_settings": {
      "transposition_key": "Eb"
    }
  }
}
```

### How Newly Added Instruments Sync Automatically
- **Automatic v1 → v2 Backfill:** When `AppState` migrates a v1 save, it sets `version = 2`, creates `instrument_progress`, and idempotently backfills legacy `instruments_played`, `completed_lessons`, `xp`, and `note_mastery` without deleting or breaking any legacy fields.
- **Zero Migrations or Rule Changes:** Adding a new `InstrumentModule` (e.g., Saxophone, Erhu, Harp, Banjo) requires no database migration, no hardcoded column list in `CloudSync`, and no updates to Firestore Security Rules — its `instrument_id` automatically appears under `registered_instruments`, `instrument_summaries.<instrument_id>`, and each profile's `instrument_progress.<instrument_id>`.
- **Forward-Compatible Conflict-Free Merge:** `CloudSync.mergeSaveData()` merges `instrument_progress` across the **union** of all local and remote instrument IDs — including unknown or future instrument IDs not yet installed on an older device — preserving every entry with max `xp` and `sessions`, latest `last_played_date`, per-lesson best `stars`/`best_accuracy`/`completions`, per-MIDI max `hits`/`misses`, and newest-date-wins `custom_settings` merging.

---

## 4. Android APK Distribution via Firebase App Distribution (`make distribute`)

You can build and push Mulingo's Android APK directly to testers' phones/tablets via **Firebase App Distribution** with a single command (`make distribute`).

### One-Time Setup
1. **Register the Android App in Firebase Console:**
   - Open **Project Settings → General → Your apps → Add app → Android**.
   - Enter Android package name: **`com.mulingo.app`** (matches `android/app/build.gradle.kts`).
   - Copy the generated **App ID** (looks like `1:123456789012:android:abcdef1234567890`).
2. **Add the Android App ID to your gitignored `.env`:**
   ```dotenv
   FIREBASE_ANDROID_APP_ID=1:123456789012:android:abcdef1234567890
   # Optional defaults (can be overridden per run with TESTER_GROUPS=... TESTERS=... NOTES=...)
   FIREBASE_DISTRIBUTION_GROUPS=all-testers
   FIREBASE_DISTRIBUTION_TESTERS=
   FIREBASE_DISTRIBUTION_RELEASE_NOTES=
   ```
3. **Enable App Distribution in Firebase Console:**
   - Go to **Release & Monitor → App Distribution → Get started**.
   - Under **Testers & Groups**, create a group (e.g., `testers` or `family`) and invite tester emails.
4. **Sign into the Firebase CLI once:**
   ```bash
   make firebase-login
   ```
   *(Uses a globally installed `firebase` CLI if present, or automatically falls back to `npx --yes firebase-tools` via Node.js.)*

### Distributing New Builds
```bash
# Build release (prod) APK (builds/android/Mulingo.apk) & upload to Firebase App Distribution
make distribute

# Build debug APK & upload (if you need debug tooling on device)
make distribute-debug

# Override groups, testers, or release notes on the fly (defaults to latest git commit):
TESTER_GROUPS="family,testers" NOTES="Added interactive Dizi sight-reading!" make distribute

# Upload an already-built APK without rebuilding:
SKIP_BUILD=1 make distribute

# Validate .env & preview the upload summary without uploading:
DRY_RUN=1 make distribute
```

> **Automatic Monotonic Versioning:** `make apk` and `make distribute` pass `--build-number` from the monotonic git commit count (`git rev-list --count HEAD`) and `--build-name` as `<major>.<minor>.<commit_count>` to `flutter build apk` — so every new commit uploads as a strictly newer build in Firebase App Distribution without dirtying tracked build files! You can still override either value anytime via `VERSION_CODE=...` or `VERSION_NAME=...`.

---

## 5. GitHub Pages Web Hosting & Hybrid Storage (`.github/workflows/pages.yml`)

Mulingo's Flutter Web build uses **hybrid persistence**:
- **Zero-login guest play:** Progress (`mulingo_save_v2`), imported sheets, compositions, and custom karaoke charts automatically persist locally in browser `window.localStorage`.
- **Optional Google Sign-In + Firestore Sync:** Signing in via **Profile → Sign in with Google** opens Firebase Auth's Google popup (with automatic redirect fallback on popup-blocked mobile browsers), merges local + cloud progress conflict-free, and auto-syncs in the background.

### One-Time GitHub Pages Setup
1. In GitHub, open **Settings → Pages → Source** and choose **GitHub Actions**.
2. In **Settings → Secrets and variables → Actions** (Variables or Secrets), add your public Firebase Web config:
   - `FIREBASE_WEB_API_KEY` (or `FIREBASE_API_KEY`)
   - `FIREBASE_WEB_PROJECT_ID` (or `FIREBASE_PROJECT_ID`)
   - `FIREBASE_WEB_APP_ID` (optional)
   - `FIREBASE_WEB_AUTH_DOMAIN` (optional; defaults to `<project_id>.firebaseapp.com`)
3. In **Firebase Console → Authentication → Settings → Authorized domains**, click **Add domain** and add `<your-github-username>.github.io`.
4. **Never add `GEMINI_API_KEY` to public web builds** — `.github/workflows/pages.yml` and `make web` explicitly omit it. Learners who want `✨ AI Scan (Gemini)` can paste their own key in **Profile → Settings** or inside **Import Sheet → Enter My Gemini Key** (stored only in their browser's `localStorage`).


