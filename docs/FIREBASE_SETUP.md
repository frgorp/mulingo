# Local Configuration (`secrets.json`) — Gemini API Key & Firebase Cloud Sync

Mulingo is **100% offline-first**: all kid profiles, daily streaks, XP, gems, badges, imported songs, and composed melodies are saved locally to `user://mulingo_save.json` and work with zero internet or API keys.

When you want to configure a **Gemini API key** (for future AI-powered builds/features) and/or **Google Sign-In + Firebase Cloud Sync** (free Spark plan), **all local secrets live in ONE gitignored file**: `secrets.json`.

---

## 1. Create Your Local `secrets.json` (Never Committed!)

```bash
cp secrets.example.json secrets.json
```

`secrets.json` is listed in `.gitignore`, so your credentials will **never** be committed to Git.

```json
{
  "gemini_api_key": "YOUR_GEMINI_API_KEY",
  "gemini_model": "gemini-2.5-flash",
  "firebase": {
    "api_key": "YOUR_FIREBASE_WEB_API_KEY",
    "project_id": "YOUR_FIREBASE_PROJECT_ID",
    "google_client_id": "YOUR_GOOGLE_OAUTH_DESKTOP_CLIENT_ID",
    "google_client_secret": "YOUR_GOOGLE_OAUTH_DESKTOP_CLIENT_SECRET"
  }
}
```

### Field Reference
| Key | Required? | Purpose |
| :--- | :---: | :--- |
| `gemini_api_key` | Optional | Google AI Studio / Gemini API key, read at runtime via `LocalSecrets.get_gemini_api_key()`. |
| `gemini_model` | Optional | Default Gemini model identifier (defaults to `gemini-2.5-flash`). |
| `firebase.api_key` | Optional | Firebase **Project Settings → Web API Key**. |
| `firebase.project_id` | Optional | Your Firebase Project ID (e.g., `mulingo-family`). |
| `firebase.google_client_id` | Optional | Google Cloud Console **Desktop App** OAuth Client ID (for Desktop PKCE Google Sign-In). |
| `firebase.google_client_secret` | Optional | Desktop OAuth Client Secret (if required by your OAuth client). |

### How Builds & Runtime Read `secrets.json`
- **APK & Desktop Builds (`make apk`, `make linux`):** `export_presets.cfg` includes `include_filter="secrets.json"`, so whenever `secrets.json` exists in your local repo root, `make apk` and `make linux` automatically package it into `res://secrets.json` inside your local build (and build a clean offline-default binary when `secrets.json` is absent).
- **Precedence (`scripts/core/local_secrets.gd`):**
  1. **OS environment variables** (`GEMINI_API_KEY` / `GOOGLE_API_KEY`, `GEMINI_MODEL`, `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_GOOGLE_CLIENT_ID`, `FIREBASE_GOOGLE_CLIENT_SECRET`) — highest priority, ideal for CI or local shell overrides.
  2. **On-device override (`user://secrets.json`)** — lets you update keys on a tablet/desktop without rebuilding the APK.
  3. **Bundled local file (`res://secrets.json`)** — read directly in Godot Editor or from a locally built APK/binary.

---

## 2. Optional: Set Up a Free Firebase Project for Family Cloud Sync
1. Go to [console.firebase.google.com](https://console.firebase.google.com/) and create a project (e.g., `mulingo-family`).
2. Under **Build → Authentication → Sign-in method**, enable **Google**.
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
4. Fill the `"firebase"` object inside your gitignored `secrets.json`.
5. Open Mulingo → tap your profile button in the top-left HUD bar → **Sign in with Google**. On Desktop, your system browser opens Google Sign-In and redirects back to Mulingo automatically via PKCE localhost callback. All kid profiles merge conflict-free across devices!
