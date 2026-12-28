# Offline-First Firebase Cloud Sync & Google Sign-In Setup

Mulingo is **100% offline-first**: all kid profiles, daily streaks, XP, gems, badges, and composed melodies are saved locally to `user://mulingo_save.json` and work with zero internet or account setup.

When you want to sync your family's profiles across tablets and desktop computers using a **Google Account** on Firebase's free **Spark** plan:

## 1. Create a Free Firebase Project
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

## 2. Configure `firebase_config.json`
1. Copy `firebase_config.example.json` to `firebase_config.json` (ignored by git — never commit secrets!) or place it in Godot's `user://firebase_config.json`.
2. Fill in:
   - `api_key`: From **Project Settings → Web API Key**.
   - `project_id`: Your Firebase Project ID.
   - `google_client_id` (and `google_client_secret` for Desktop OAuth): Create a **Desktop App** OAuth Client ID in Google Cloud Console → **APIs & Services → Credentials** for the same project.

## 3. Sign In Inside Mulingo
1. Open Mulingo → tap your profile button in the top-left HUD bar.
2. In the **Family Cloud Sync (Google + Firebase)** card, tap **Sign in with Google**.
3. On Desktop, your system browser opens Google Sign-In and redirects back to Mulingo automatically via PKCE localhost callback. All kid profiles under that parent Google account merge conflict-free across devices!
