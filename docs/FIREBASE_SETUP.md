# Local Configuration (`.env`) — Gemini API Key & Pure Firebase Cloud Sync

Mulingo is **100% offline-first**: all learner profiles, daily streaks, XP, gems, badges, imported songs, and composed melodies are saved locally to `user://mulingo_save.json` and work with zero internet or API keys.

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
| `GEMINI_API_KEY` | Optional | Google AI Studio / Gemini API key, read at runtime via `LocalSecrets.get_gemini_api_key()`. Unlocks **`✨ AI Scan (Gemini)`** multimodal sheet-music photo scanning in `SheetMusicImportDialog`. |
| `GEMINI_MODEL` | Optional | Active Gemini API model identifier (defaults to **`gemini-3.8-flash`**; `gemini-3.5-flash-lite` is also supported. Deprecated `1.x`/`2.0`/`2.5` model IDs are automatically upgraded via `LocalSecrets.normalize_gemini_model()`). |
| `FIREBASE_API_KEY` / `FIREBASE_PROJECT_ID` / `FIREBASE_APP_ID` | Optional | Shared Firebase **Web API Key**, **Project ID**, and optional **App ID** used as fallback across all platforms. |
| `FIREBASE_<PLATFORM>_API_KEY` / `FIREBASE_<PLATFORM>_PROJECT_ID` / `FIREBASE_<PLATFORM>_APP_ID` | Optional | Per-platform Firebase overrides for `ANDROID`, `WINDOWS`, `LINUX`, `MACOS`, `WEB`, or `IOS` — override just the API key/App ID or point a platform to a completely separate Firebase project (e.g., staging vs. production)! |

> **Optional Separate Per-Platform Files (`.env.<platform>`):** If you prefer separate files per platform instead of keeping all platform keys in `.env`, create gitignored `.env.android`, `.env.windows`, `.env.linux`, `.env.macos`, or `.env.web` files with standard `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, and `FIREBASE_APP_ID`. Each export preset in `export_presets.cfg` bundles **only its own** `.env.<platform>` file (for example, `make apk` bundles `.env,.env.android`, while `make win64` bundles `.env,.env.windows`).

> **Google Sign-In Only — Zero Google Cloud Console OAuth Setup Required:** Mulingo authenticates **exclusively with Google Sign-In** directly through the **Firebase Authentication REST API** (`accounts:createAuthUri` → `accounts:signInWithIdp`). There is **no Email/Password** or Anonymous sign-in, and you do **not** need to manually configure a Google Cloud OAuth client, `google_client_id`, or `google_client_secret` — Firebase handles Google OAuth internally using only your Firebase `FIREBASE_API_KEY` and `FIREBASE_PROJECT_ID`!

### How Builds & Runtime Read `.env`
- **APK, Win64 & Linux Builds (`make apk`, `make win64`, `make linux`):** `export_presets.cfg` bundles `.env` + the target platform's `.env.<platform>` (plus legacy `secrets.json`) and prints **redacted** per-platform status lines (raw secret values are never echoed). When absent, builds produce a clean offline-default binary.
- **Precedence (`scripts/core/local_secrets.gd`):**
  1. **OS environment variables** (`FIREBASE_<PLATFORM>_*` → `FIREBASE_*`, `GEMINI_*`) — highest priority, ideal for CI or shell overrides.
  2. **On-device override (`user://.env.<platform>` → `user://.env`** → legacy `user://secrets.json`) — lets you update keys on a tablet/desktop without rebuilding.
  3. **Bundled local file (`res://.env.<platform>` → `res://.env`** → legacy `res://secrets.json`) — read directly in Godot Editor or from a locally built APK/EXE/binary.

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

---

## 3. Modular Firestore v2 Schema (Zero Hardcoded Instrument Columns)

Mulingo stores family progress at the stable document path:

```text
users/{uid}/mulingo/save_v1
```

Keeping the `save_v1` document path ensures existing v1 family accounts upgrade seamlessly to schema v2 on their next sync with **zero data loss** and **zero Firestore Security Rules changes** (the `match /users/{uid}/mulingo/{docId}` rule above already covers every future schema update).

### Top-Level Firestore REST Fields (`CloudSync.build_firestore_document`)
| Field | Firestore Type | Purpose |
| :--- | :--- | :--- |
| `schema_version` | `integerValue` | Local & cloud save version (`"2"`, matching `AppState.SAVE_VERSION`). |
| `updated_at` | `integerValue` | Unix timestamp (seconds) of the latest sync write. |
| `registered_instruments` | `arrayValue` (`stringValue[]`) | Union of all instrument IDs currently registered in `InstrumentRegistry` plus every instrument ID found across saved profiles (including custom/future modules). |
| `instrument_summaries` | `mapValue` | Dynamic map keyed by arbitrary `<instrument_id>` (zero hardcoded columns), aggregating `{ xp, sessions, lessons }` (`integerValue`) across all family profiles for quick console inspection or dashboards. |
| `payload_json` | `stringValue` | Full lossless JSON snapshot of `AppState.data`, parsed cleanly by `CloudSync.parse_firestore_document()` for both v1 and v2 documents. |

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
Inside `user://mulingo_save.json` (and `payload_json`), every profile stores a dynamic `instrument_progress` map keyed by any `instrument_id: String` (alongside legacy flat fields for 100% backward compatibility with v1 clients):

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
- **Automatic v1 → v2 Backfill:** When `AppState._migrate_profiles()` loads a v1 save, it sets `version = 2`, creates `instrument_progress`, and idempotently backfills legacy `instruments_played`, `completed_lessons`, `xp`, and `note_mastery` without deleting or breaking any legacy fields.
- **Zero Migrations or Rule Changes:** Adding a new `InstrumentModule` (e.g., Saxophone, Erhu, Harp, Banjo) requires no database migration, no hardcoded column list in `CloudSync`, and no updates to Firestore Security Rules — its `instrument_id` automatically appears under `registered_instruments`, `instrument_summaries.<instrument_id>`, and each profile's `instrument_progress.<instrument_id>`.
- **Forward-Compatible Conflict-Free Merge:** `CloudSync.merge_save_data()` merges `instrument_progress` across the **union** of all local and remote instrument IDs — including unknown or future instrument IDs not yet installed on an older device — preserving every entry with max `xp` and `sessions`, latest `last_played_date`, per-lesson best `stars`/`best_accuracy`/`completions`, per-MIDI max `hits`/`misses`, and newest-date-wins `custom_settings` merging.
