import 'dart:convert';
import 'dart:js_interop';

@JS('window.localStorage.getItem')
external JSString? _lsGetItem(JSString key);

@JS('window.localStorage.setItem')
external void _lsSetItem(JSString key, JSString value);

@JS('window.localStorage.removeItem')
external void _lsRemoveItem(JSString key);

@JS('window.mulingoFirebaseSignIn')
external JSPromise<JSString>? _jsFirebaseSignIn(
  JSString apiKey,
  JSString projectId,
  JSString authDomain,
);

@JS('window.mulingoFirebaseConsumeRedirect')
external JSPromise<JSString>? _jsFirebaseConsumeRedirect(
  JSString apiKey,
  JSString projectId,
  JSString authDomain,
);

@JS('window.mulingoFirebaseSignOut')
external JSPromise<JSAny?>? _jsFirebaseSignOut();

@JS('window.mulingoSetWakeLock')
external JSPromise<JSAny?>? _jsSetWakeLock(JSBoolean enabled);

bool get webKvSupported => true;

String? webKvGet(String key) {
  try {
    return _lsGetItem(key.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}

bool webKvSet(String key, String value) {
  try {
    _lsSetItem(key.toJS, value.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

bool webKvRemove(String key) {
  try {
    _lsRemoveItem(key.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

Map<String, dynamic>? _decodeBridgeJson(String raw) {
  if (raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {}
  return null;
}

Future<Map<String, dynamic>?> webFirebaseSignIn({
  required String apiKey,
  required String projectId,
  required String authDomain,
}) async {
  try {
    final promise = _jsFirebaseSignIn(apiKey.toJS, projectId.toJS, authDomain.toJS);
    if (promise == null) {
      return {'error': 'Firebase Web Sign-In bridge is unavailable in web/index.html.'};
    }
    final raw = (await promise.toDart).toDart;
    return _decodeBridgeJson(raw);
  } catch (e) {
    return {'error': '$e'};
  }
}

Future<Map<String, dynamic>?> webFirebaseConsumeRedirectResult({
  required String apiKey,
  required String projectId,
  required String authDomain,
}) async {
  try {
    final promise = _jsFirebaseConsumeRedirect(apiKey.toJS, projectId.toJS, authDomain.toJS);
    if (promise == null) return null;
    final raw = (await promise.toDart).toDart;
    return _decodeBridgeJson(raw);
  } catch (_) {
    return null;
  }
}

Future<void> webFirebaseSignOut() async {
  try {
    final promise = _jsFirebaseSignOut();
    if (promise != null) await promise.toDart;
  } catch (_) {}
}

Future<void> webSetWakeLock(bool enabled) async {
  try {
    final promise = _jsSetWakeLock(enabled.toJS);
    if (promise != null) await promise.toDart;
  } catch (_) {}
}
