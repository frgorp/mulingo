package com.mulingo.auth;

import android.app.Activity;
import android.content.Context;
import android.os.Build;
import android.os.CancellationSignal;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/**
 * Native Android Google Sign-In plugin for Mulingo using AndroidX Credential Manager.
 * Displays the native Android Google Account bottom-sheet directly over the app (zero browser
 * tabs, zero localhost callbacks) and emits the Google OIDC ID token to GDScript CloudSync
 * for direct Firebase Auth exchange (accounts:signInWithIdp).
 */
public class MulingoAndroidAuthPlugin extends GodotPlugin {
    private static final String TAG = "MulingoAndroidAuth";
    private final Executor executor = Executors.newSingleThreadExecutor();

    public MulingoAndroidAuthPlugin(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "MulingoAndroidAuth";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("google_id_token_received", String.class, String.class, String.class));
        signals.add(new SignalInfo("auth_failed", String.class, String.class));
        signals.add(new SignalInfo("signed_out"));
        return signals;
    }

    private String resolveWebClientId(String overrideId) {
        if (overrideId != null && !overrideId.trim().isEmpty()) {
            return overrideId.trim();
        }
        Activity activity = getActivity();
        if (activity == null) {
            return "";
        }
        int resId = activity.getResources().getIdentifier(
                "mulingo_web_client_id", "string", activity.getPackageName());
        if (resId == 0) {
            resId = activity.getResources().getIdentifier(
                    "default_web_client_id", "string", activity.getPackageName());
        }
        if (resId != 0) {
            String val = activity.getString(resId);
            if (val != null) {
                return val.trim();
            }
        }
        return "";
    }

    @UsedByGodot
    public boolean is_available() {
        return getActivity() != null && !resolveWebClientId("").isEmpty();
    }

    @UsedByGodot
    public boolean has_bundled_client_id() {
        return !resolveWebClientId("").isEmpty();
    }

    @UsedByGodot
    public void sign_in(final String webClientIdOverride) {
        final Activity activity = getActivity();
        if (activity == null) {
            emitSignal("auth_failed", "NO_ACTIVITY", "Android activity is not ready.");
            return;
        }

        final String serverClientId = resolveWebClientId(webClientIdOverride);
        if (serverClientId.isEmpty()) {
            emitSignal(
                    "auth_failed",
                    "MISSING_WEB_CLIENT_ID",
                    "Add google-services.json (from Firebase Console -> Android app) or set FIREBASE_GOOGLE_WEB_CLIENT_ID in .env, then rebuild APK."
            );
            return;
        }

        activity.runOnUiThread(() -> launchCredentialPicker(activity, serverClientId));
    }

    private void launchCredentialPicker(final Activity activity, final String serverClientId) {
        try {
            CredentialManager credentialManager = CredentialManager.create(activity);

            GetGoogleIdOption googleIdOption = new GetGoogleIdOption.Builder()
                    .setFilterByAuthorizedAccounts(false)
                    .setServerClientId(serverClientId)
                    .setAutoSelectEnabled(false)
                    .build();

            GetCredentialRequest request = new GetCredentialRequest.Builder()
                    .addCredentialOption(googleIdOption)
                    .build();

            credentialManager.getCredentialAsync(
                    activity,
                    request,
                    new CancellationSignal(),
                    executor,
                    new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                        @Override
                        public void onResult(GetCredentialResponse result) {
                            handleCredentialResponse(result);
                        }

                        @Override
                        public void onError(@NonNull GetCredentialException e) {
                            Log.w(TAG, "Native Google Sign-In error: " + e.getClass().getSimpleName() + ": " + e.getMessage());
                            if (e instanceof GetCredentialCancellationException) {
                                emitSignal("auth_failed", "CANCELLED", "Google Sign-In cancelled.");
                            } else if (e instanceof NoCredentialException) {
                                emitSignal(
                                        "auth_failed",
                                        "NO_CREDENTIAL",
                                        "No Google account available or SHA-1 fingerprint not registered in Firebase Console -> Project Settings -> Android app."
                                );
                            } else {
                                String msg = e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName();
                                emitSignal("auth_failed", "CREDENTIAL_ERROR", "Native Google Sign-In failed: " + msg);
                            }
                        }
                    }
            );
        } catch (Throwable t) {
            Log.e(TAG, "Failed to launch Android CredentialManager", t);
            emitSignal("auth_failed", "INIT_ERROR", "Could not start Android Google Sign-In: " + t.getMessage());
        }
    }

    private void handleCredentialResponse(GetCredentialResponse response) {
        try {
            Credential credential = response.getCredential();
            if (credential instanceof CustomCredential
                    && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(credential.getType())) {
                GoogleIdTokenCredential googleCred = GoogleIdTokenCredential.createFrom(credential.getData());
                String idToken = googleCred.getIdToken();
                String email = googleCred.getId() != null ? googleCred.getId() : "";
                String displayName = googleCred.getDisplayName() != null ? googleCred.getDisplayName() : "";
                if (idToken == null || idToken.trim().isEmpty()) {
                    emitSignal("auth_failed", "EMPTY_TOKEN", "Google returned an empty ID token.");
                    return;
                }
                emitSignal("google_id_token_received", idToken, email, displayName);
            } else {
                emitSignal("auth_failed", "UNEXPECTED_CREDENTIAL", "Unexpected credential type: " + credential.getType());
            }
        } catch (Throwable t) {
            Log.e(TAG, "Error handling credential response", t);
            emitSignal("auth_failed", "HANDLE_ERROR", "Error completing native Google Sign-In: " + t.getMessage());
        }
    }

    @UsedByGodot
    public void sign_out() {
        final Activity activity = getActivity();
        if (activity == null) {
            emitSignal("signed_out");
            return;
        }
        try {
            Context ctx = activity.getApplicationContext();
            CredentialManager credentialManager = CredentialManager.create(ctx);
            credentialManager.clearCredentialStateAsync(
                    new ClearCredentialStateRequest(),
                    new CancellationSignal(),
                    executor,
                    new CredentialManagerCallback<Void, ClearCredentialException>() {
                        @Override
                        public void onResult(Void result) {
                            emitSignal("signed_out");
                        }

                        @Override
                        public void onError(@NonNull ClearCredentialException e) {
                            Log.w(TAG, "clearCredentialState error: " + e.getMessage());
                            emitSignal("signed_out");
                        }
                    }
            );
        } catch (Throwable t) {
            Log.w(TAG, "sign_out fallback", t);
            emitSignal("signed_out");
        }
    }
}
