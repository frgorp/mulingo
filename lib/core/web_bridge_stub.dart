/// Non-web stub for [web_bridge.dart].
bool get webKvSupported => false;

String? webKvGet(String key) => null;

bool webKvSet(String key, String value) => false;

bool webKvRemove(String key) => false;

Future<Map<String, dynamic>?> webFirebaseSignIn({
  required String apiKey,
  required String projectId,
  required String authDomain,
}) async =>
    null;

Future<Map<String, dynamic>?> webFirebaseConsumeRedirectResult({
  required String apiKey,
  required String projectId,
  required String authDomain,
}) async =>
    null;

Future<void> webFirebaseSignOut() async {}

Future<void> webSetWakeLock(bool enabled) async {}
