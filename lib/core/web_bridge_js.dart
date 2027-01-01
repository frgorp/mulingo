import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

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

@JS()
extension type _MulingoWebAudio._(JSObject _) implements JSObject {
  external JSBoolean isSupported();
  external JSPromise<JSBoolean> warmup();
  external JSPromise<JSBoolean> decodeBytes(JSString key, JSUint8Array bytes);
  external JSPromise<JSBoolean> decodeUrl(JSString key, JSString url);
  external JSBoolean hasBuffer(JSString key);
  external void evictBuffer(JSString key);
  external JSBoolean playBuffer(
    JSString key,
    JSNumber volume,
    JSNumber rate,
    JSBoolean loop,
    JSNumber offsetSec,
    JSNumber durationSec,
    JSNumber releaseSec,
  );
  external JSPromise<JSBoolean> playTrack(
    JSString key,
    JSNumber volume,
    JSBoolean loop,
    JSNumber offsetSec,
    JSNumber loopStartSec,
  );
  external void stopTrack();
  external JSNumber getTrackPositionSec();
  external JSBoolean isTrackPlaying();
  external JSPromise<JSBoolean> playDrone(JSString key, JSNumber volume, JSNumber fadeInSec);
  external void setDroneVolume(JSNumber volume);
  external void stopDrone(JSNumber fadeOutSec);
  external void stopAllVoices();
  external void dispose();
}

@JS('window.mulingoWebAudio')
external _MulingoWebAudio? get _jsWebAudio;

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

bool get webAudioIsSupported {
  try {
    return _jsWebAudio?.isSupported().toDart ?? false;
  } catch (_) {
    return false;
  }
}

Future<bool> webAudioWarmup() async {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return (await wa.warmup().toDart).toDart;
  } catch (_) {
    return false;
  }
}

Future<bool> webAudioDecodeBytes(String key, Uint8List bytes) async {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return (await wa.decodeBytes(key.toJS, bytes.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

Future<bool> webAudioDecodeUrl(String key, String url) async {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return (await wa.decodeUrl(key.toJS, url.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

bool webAudioHasBuffer(String key) {
  try {
    return _jsWebAudio?.hasBuffer(key.toJS).toDart ?? false;
  } catch (_) {
    return false;
  }
}

void webAudioEvictBuffer(String key) {
  try {
    _jsWebAudio?.evictBuffer(key.toJS);
  } catch (_) {}
}

bool webAudioPlayBuffer(
  String key, {
  double volume = 0.85,
  double rate = 1.0,
  bool loop = false,
  double offsetSec = 0.0,
  double durationSec = 0.0,
  double releaseSec = 0.06,
}) {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return wa
        .playBuffer(
          key.toJS,
          volume.toJS,
          rate.toJS,
          loop.toJS,
          offsetSec.toJS,
          durationSec.toJS,
          releaseSec.toJS,
        )
        .toDart;
  } catch (_) {
    return false;
  }
}

Future<bool> webAudioPlayTrack(
  String key, {
  double volume = 1.0,
  bool loop = false,
  double offsetSec = 0.0,
  double loopStartSec = 0.0,
}) async {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return (await wa
            .playTrack(
              key.toJS,
              volume.toJS,
              loop.toJS,
              offsetSec.toJS,
              loopStartSec.toJS,
            )
            .toDart)
        .toDart;
  } catch (_) {
    return false;
  }
}

void webAudioStopTrack() {
  try {
    _jsWebAudio?.stopTrack();
  } catch (_) {}
}

double? webAudioGetTrackPositionSec() {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return null;
    final pos = wa.getTrackPositionSec().toDartDouble;
    return pos < 0 ? null : pos;
  } catch (_) {
    return null;
  }
}

bool webAudioIsTrackPlaying() {
  try {
    return _jsWebAudio?.isTrackPlaying().toDart ?? false;
  } catch (_) {
    return false;
  }
}

Future<bool> webAudioPlayDrone(
  String key, {
  double volume = 0.24,
  double fadeInSec = 0.45,
}) async {
  try {
    final wa = _jsWebAudio;
    if (wa == null) return false;
    return (await wa.playDrone(key.toJS, volume.toJS, fadeInSec.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

void webAudioSetDroneVolume(double volume) {
  try {
    _jsWebAudio?.setDroneVolume(volume.toJS);
  } catch (_) {}
}

void webAudioStopDrone({double fadeOutSec = 0.32}) {
  try {
    _jsWebAudio?.stopDrone(fadeOutSec.toJS);
  } catch (_) {}
}

void webAudioStopAllVoices() {
  try {
    _jsWebAudio?.stopAllVoices();
  } catch (_) {}
}

void webAudioDispose() {
  try {
    _jsWebAudio?.dispose();
  } catch (_) {}
}
