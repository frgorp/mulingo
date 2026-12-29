# Local Configuration (`secrets.json`) — Gemini API Key & Firebase Cloud Sync

Mulingo is **100% offline-first**: all kid profiles, daily streaks, XP, gems, badges, imported songs, and composed melodies are saved locally to `user://mulingo_save.json` and work with zero internet or API keys.

When you want to configure a **Gemini API key** (for future AI-powered builds/features) and/or **Pure Firebase Family Cloud Sync** (free Spark plan — **zero Google Cloud Console setup required!**), **all local secrets live in ONE gitignored file**: `secrets.json`.

---

## 1. Create Your Local `secrets.json` (Never Committed!)

```bash
cp secrets.example.json secrets.json
```

`secrets.json` is listed in `.gitignore`, so your credentials will **never** be committed to Git.

```json
{
  "gemini_api_key": "YOUR_GEMINI_API_KEY",
  "gemini_model": "gemini-3.8-flash",
  "firebase": {
    "api_key": "YOUR_FIREBASE_WEB_API_KEY",
    "project_id": "YOUR_FIREBASE_PROJECT_ID"
  }
}
```

### Field Reference
| Key | Required? | Purpose |
| :--- | :---: | :--- |
| `gemini_api_key` | Optional | Google AI Studio / Gemini API key, read at runtime via `LocalSecrets.get_gemini_api_key()`. |
| `gemini_model` | Optional | Active Gemini API model identifier (defaults to **`gemini-3.8-flash`**; `gemini-3.5-flash-lite` is also supported. Deprecated `1.x`/`2.0`/`2.5` model IDs are automatically upgraded via `LocalSecrets.normalize_gemini_model()`). |
| `firebase.api_key` | Optional | Firebase **Project Settings → Web API Key** (all that's needed for Firebase Auth REST API!). |
| `firebase.project_id` | Optional | Your Firebase Project ID (e.g., `mulingo-family`). |

> **Zero Google Cloud Console Required:** Mulingo authenticates **100% directly through Firebase Authentication REST API** (Email & Password + optional Anonymous Guest Backup). You do **not** need a Google Cloud OAuth Consent Screen, `google_client_id`, `google_client_secret`, or desktop localhost redirects — the exact same pure Firebase flow works on **Android, Linux, Windows, macOS, and Web**!

### How Builds & Runtime Read `secrets.json`
- **APK & Desktop Builds (`make apk`, `make linux`):** `export_presets.cfg` includes `include_filter="secrets.json"`, so whenever `secrets.json` exists in your local repo root, `make apk` and `make linux` automatically package it into `res://secrets.json` inside your local build (and build a clean offline-default binary when `secrets.json` is absent).
- **Precedence (`scripts/core/local_secrets.gd`):**
  1. **OS environment variables** (`GEMINI_API_KEY` / `GOOGLE_API_KEY`, `GEMINI_MODEL`, `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`) — highest priority, ideal for CI or local shell overrides.
  2. **On-device override (`user://secrets.json`)** — lets you update keys on a tablet/desktop without rebuilding the APK.
  3. **Bundled local file (`res://secrets.json`)** — read directly in Godot Editor or from a locally built APK/binary.

---

## 2. Optional: Set Up a Free Firebase Project for Family Cloud Sync (Pure Firebase!)
1. Go to [console.firebase.google.com](https://console.firebase.google.com/) and create a project (e.g., `mulingo-family`).
2. Under **Build → Authentication → Sign-in method**, enable:
   - **Email/Password** (primary cross-device family account — Sign In, Create Account, Password Reset)
   - **Anonymous** *(optional — enables 1-tap "Guest Backup" that can later be linked to Email/Password without losing progress)*
3. Under **Build → Firestore Database**, create a database in production mode and add this rule so each Firebase user can only read/write their own family save:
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
4. Copy **Web API Key** and **Project ID** from **Project Settings → General** into your gitignored `secrets.json`.
5. Open Mulingo → tap your profile button → **Family Cloud Sync (Firebase)** → enter a parent email & password to **Create Account** or **Sign In** (or tap **Guest Backup**). Works identically on Android tablets and desktop — all kid profiles merge conflict-free across devices!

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
