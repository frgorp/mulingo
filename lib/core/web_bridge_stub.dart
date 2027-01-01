import 'dart:typed_data';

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

bool get webAudioIsSupported => false;

Future<bool> webAudioWarmup() async => false;

Future<bool> webAudioDecodeBytes(String key, Uint8List bytes) async => false;

Future<bool> webAudioDecodeUrl(String key, String url) async => false;

bool webAudioHasBuffer(String key) => false;

void webAudioEvictBuffer(String key) {}

bool webAudioPlayBuffer(
  String key, {
  double volume = 0.85,
  double rate = 1.0,
  bool loop = false,
  double offsetSec = 0.0,
  double durationSec = 0.0,
  double releaseSec = 0.06,
}) =>
    false;

Future<bool> webAudioPlayTrack(
  String key, {
  double volume = 1.0,
  bool loop = false,
  double offsetSec = 0.0,
  double loopStartSec = 0.0,
}) async =>
    false;

void webAudioStopTrack() {}

double? webAudioGetTrackPositionSec() => null;

bool webAudioIsTrackPlaying() => false;

Future<bool> webAudioPlayDrone(
  String key, {
  double volume = 0.24,
  double fadeInSec = 0.45,
}) async =>
    false;

void webAudioSetDroneVolume(double volume) {}

void webAudioStopDrone({double fadeOutSec = 0.32}) {}

void webAudioStopAllVoices() {}

void webAudioDispose() {}
