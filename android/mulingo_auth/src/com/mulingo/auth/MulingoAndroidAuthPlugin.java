package com.mulingo.auth;

import android.app.Activity;
import android.content.Context;
import android.graphics.Insets;
import android.os.Build;
import android.os.CancellationSignal;
import android.util.Log;
import android.view.DisplayCutout;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;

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

    /**
     * Returns exact [left, top, right, bottom] physical-pixel overlap between Android's system
     * bars / display cutout and Godot's actual content view. Avoids Godot 4.3's double-counted
     * DisplayServer.get_display_safe_area() bug (#105462) that created a blank white top band
     * when screen/immersive_mode=false already positioned the window below the status bar.
     */
    @UsedByGodot
    public int[] get_window_safe_insets() {
        final int[] zero = new int[]{0, 0, 0, 0};
        final Activity activity = getActivity();
        if (activity == null) {
            return zero;
        }
        try {
            final Window window = activity.getWindow();
            if (window == null) {
                return zero;
            }
            final View decor = window.getDecorView();
            final View content = activity.findViewById(android.R.id.content);
            if (decor == null || content == null) {
                return zero;
            }
            final WindowInsets rootInsets = decor.getRootWindowInsets();
            if (rootInsets == null) {
                return zero;
            }

            int insetL = 0;
            int insetT = 0;
            int insetR = 0;
            int insetB = 0;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Insets bars = rootInsets.getInsetsIgnoringVisibility(
                        WindowInsets.Type.statusBars()
                                | WindowInsets.Type.navigationBars()
                                | WindowInsets.Type.displayCutout()
                );
                insetL = bars.left;
                insetT = bars.top;
                insetR = bars.right;
                insetB = bars.bottom;
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                insetL = rootInsets.getSystemWindowInsetLeft();
                insetT = rootInsets.getSystemWindowInsetTop();
                insetR = rootInsets.getSystemWindowInsetRight();
                insetB = rootInsets.getSystemWindowInsetBottom();
                DisplayCutout cutout = rootInsets.getDisplayCutout();
                if (cutout != null) {
                    insetL = Math.max(insetL, cutout.getSafeInsetLeft());
                    insetT = Math.max(insetT, cutout.getSafeInsetTop());
                    insetR = Math.max(insetR, cutout.getSafeInsetRight());
                    insetB = Math.max(insetB, cutout.getSafeInsetBottom());
                }
            } else {
                insetL = rootInsets.getSystemWindowInsetLeft();
                insetT = rootInsets.getSystemWindowInsetTop();
                insetR = rootInsets.getSystemWindowInsetRight();
                insetB = rootInsets.getSystemWindowInsetBottom();
            }

            int[] decorLoc = new int[2];
            int[] contentLoc = new int[2];
            decor.getLocationOnScreen(decorLoc);
            content.getLocationOnScreen(contentLoc);

            int contentLeftRel = Math.max(0, contentLoc[0] - decorLoc[0]);
            int contentTopRel = Math.max(0, contentLoc[1] - decorLoc[1]);
            int decorW = decor.getWidth();
            int decorH = decor.getHeight();
            int contentW = content.getWidth();
            int contentH = content.getHeight();
            int contentRightGap = (decorW > 0 && contentW > 0)
                    ? Math.max(0, decorW - (contentLeftRel + contentW))
                    : 0;
            int contentBottomGap = (decorH > 0 && contentH > 0)
                    ? Math.max(0, decorH - (contentTopRel + contentH))
                    : 0;

            int overlapL = Math.max(0, insetL - contentLeftRel);
            int overlapT = Math.max(0, insetT - contentTopRel);
            int overlapR = Math.max(0, insetR - contentRightGap);
            int overlapB = Math.max(0, insetB - contentBottomGap);
            return new int[]{overlapL, overlapT, overlapR, overlapB};
        } catch (Throwable t) {
            Log.w(TAG, "get_window_safe_insets fallback", t);
            return zero;
        }
    }

    /**
     * Tints Android's system bars to Mulingo's warm storybook cream (#FFFDF9) with dark icons so
     * the status bar blends cleanly with the top HUD instead of flashing white/black.
     */
    @UsedByGodot
    public void style_system_bars() {
        final Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        activity.runOnUiThread(() -> {
            try {
                final Window window = activity.getWindow();
                if (window == null) {
                    return;
                }
                window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
                window.setStatusBarColor(0xFFFFFDF9);
                window.setNavigationBarColor(0xFFFFFDF9);
                final View decor = window.getDecorView();
                if (decor == null) {
                    return;
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    WindowInsetsController ctrl = window.getInsetsController();
                    if (ctrl != null) {
                        int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                                | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
                        ctrl.setSystemBarsAppearance(mask, mask);
                    }
                } else {
                    @SuppressWarnings("deprecation")
                    int flags = decor.getSystemUiVisibility();
                    @SuppressWarnings("deprecation")
                    int lightStatus = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
                    flags |= lightStatus;
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        @SuppressWarnings("deprecation")
                        int lightNav = View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
                        flags |= lightNav;
                    }
                    @SuppressWarnings("deprecation")
                    int finalFlags = flags;
                    decor.setSystemUiVisibility(finalFlags);
                }
            } catch (Throwable t) {
                Log.w(TAG, "style_system_bars fallback", t);
            }
        });
    }
}
