import 'web_bridge_stub.dart' if (dart.library.js_interop) 'web_bridge_js.dart' as impl;

/// Cross-platform browser storage (`window.localStorage`) and Firebase Web Auth JS bridge.
///
/// On Web builds, [kvGet]/[kvSet]/[kvRemove] persist directly in `window.localStorage`,
/// and [firebaseWebSignIn]/[firebaseWebConsumeRedirectResult] invoke the Firebase Auth JS
/// helper wired in `web/index.html` (zero backend, popup with redirect fallback).
///
/// On native/test builds, [memoryStoreForTesting] can be attached to exercise the exact
/// web hybrid persistence & BYO-key flows under `flutter test`.
class WebBridge {
  WebBridge._();

  /// Optional test hook: when non-null, overrides [kvGet]/[kvSet]/[kvRemove] and enables
  /// browser-storage code paths during automated unit/widget tests.
  static Map<String, String>? memoryStoreForTesting;

  /// Optional test hook to stub [firebaseWebSignIn] on tests.
  static Future<Map<String, dynamic>?> Function({
    required String apiKey,
    required String projectId,
    required String authDomain,
  })? webSignInOverrideForTesting;

  /// Optional test hook to stub [firebaseWebConsumeRedirectResult] on tests.
  static Future<Map<String, dynamic>?> Function({
    required String apiKey,
    required String projectId,
    required String authDomain,
  })? webRedirectOverrideForTesting;

  /// Optional test hook to observe or override [setWakeLock] in tests.
  static Future<void> Function(bool enabled)? webWakeLockOverrideForTesting;

  static bool get isKvAvailable => memoryStoreForTesting != null || impl.webKvSupported;

  static String? kvGet(String key) {
    final mem = memoryStoreForTesting;
    if (mem != null) return mem[key];
    return impl.webKvGet(key);
  }

  static bool kvSet(String key, String value) {
    final mem = memoryStoreForTesting;
    if (mem != null) {
      mem[key] = value;
      return true;
    }
    return impl.webKvSet(key, value);
  }

  static bool kvRemove(String key) {
    final mem = memoryStoreForTesting;
    if (mem != null) {
      mem.remove(key);
      return true;
    }
    return impl.webKvRemove(key);
  }

  static Future<Map<String, dynamic>?> firebaseWebSignIn({
    required String apiKey,
    required String projectId,
    required String authDomain,
  }) {
    final ov = webSignInOverrideForTesting;
    if (ov != null) {
      return ov(apiKey: apiKey, projectId: projectId, authDomain: authDomain);
    }
    return impl.webFirebaseSignIn(
      apiKey: apiKey,
      projectId: projectId,
      authDomain: authDomain,
    );
  }

  static Future<Map<String, dynamic>?> firebaseWebConsumeRedirectResult({
    required String apiKey,
    required String projectId,
    required String authDomain,
  }) {
    final ov = webRedirectOverrideForTesting;
    if (ov != null) {
      return ov(apiKey: apiKey, projectId: projectId, authDomain: authDomain);
    }
    return impl.webFirebaseConsumeRedirectResult(
      apiKey: apiKey,
      projectId: projectId,
      authDomain: authDomain,
    );
  }

  static Future<void> firebaseWebSignOut() => impl.webFirebaseSignOut();

  static Future<void> setWakeLock(bool enabled) {
    final ov = webWakeLockOverrideForTesting;
    if (ov != null) return ov(enabled);
    return impl.webSetWakeLock(enabled);
  }
}
