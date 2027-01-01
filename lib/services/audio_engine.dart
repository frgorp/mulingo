import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException, rootBundle;

import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/web_bridge.dart';
import 'audio_track_renderer.dart';

export 'audio_track_renderer.dart'
    show AudioTrackEvent, AudioTrackRenderer, AudioTrackSpec, DecodedAdpcmSample;

/// Top-level Isolate entry point for off-UI-thread procedural WAV synthesis.
Uint8List _synthesizeProceduralWavIsolate(List<dynamic> args) {
  final timbre = args[0] as String;
  final freq = (args[1] as num).toDouble();
  final duration = (args[2] as num).toDouble();
  return AudioTrackRenderer.encodeWav16(
    AudioTrackRenderer.synthesizeTimbre(timbre, freq, duration),
  );
}

/// Top-level Isolate entry point for off-UI-thread tonic drone WAV synthesis.
Uint8List _synthesizeDroneWavIsolate(int midi) {
  return AudioTrackRenderer.encodeWav16(
    AudioTrackRenderer.synthesizeDroneLoop(midi),
  );
}

/// One multisampled OGG root note from `assets/audio/samples/manifest.json`.
class SampleEntry {
  const SampleEntry(this.midi, this.assetPath);

  /// Root MIDI pitch of the recording.
  final int midi;

  /// Flutter asset key, e.g. `assets/audio/samples/piano/piano_60.ogg`.
  final String assetPath;

  /// Companion 4-bit IMA ADPCM asset key for pure-Dart full-track mixing.
  String get adpcmAssetPath => AudioTrackRenderer.adpcmPathForOgg(assetPath);

  /// Path relative to the audioplayers `assets/` cache prefix (for [AssetSource]).
  String get audioCachePath => assetPath.startsWith('assets/') ? assetPath.substring(7) : assetPath;
}

/// Thin adapter over [AudioPlayer] for the dedicated pre-rendered track channel.
/// Exposed `@visibleForTesting` so unit tests can deterministically verify
/// token serialization, post-EOF `seek(0)`, clock arming, and stale-event filtering.
@visibleForTesting
abstract class TrackPlayerDriver {
  Stream<Duration> get onPositionChanged;
  Stream<void> get onPlayerComplete;
  Future<void> setPlayerMode(PlayerMode mode);
  Future<void> setReleaseMode(ReleaseMode mode);
  Future<void> setAudioContext(AudioContext ctx);
  Future<void> setSource(Source source);
  Future<void> setVolume(double volume);
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> resume();
}

class _AudioPlayerTrackDriver implements TrackPlayerDriver {
  _AudioPlayerTrackDriver(this._player);

  final AudioPlayer _player;

  @override
  Stream<Duration> get onPositionChanged => _player.onPositionChanged;
  @override
  Stream<void> get onPlayerComplete => _player.onPlayerComplete;
  @override
  Future<void> setPlayerMode(PlayerMode mode) => _player.setPlayerMode(mode);
  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _player.setReleaseMode(mode);
  @override
  Future<void> setAudioContext(AudioContext ctx) => _player.setAudioContext(ctx);
  @override
  Future<void> setSource(Source source) => _player.setSource(source);
  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> resume() => _player.resume();
}

class _CachedTrack {
  _CachedTrack({
    required this.key,
    required this.wavBytes,
    required this.leadInSec,
    required this.durationSec,
    this.filePath,
  });

  final String key;
  final Uint8List wavBytes;
  final double leadInSec;
  final double durationSec;
  String? filePath;
  bool webDecoded = false;

  int get byteLength => wavBytes.length;
}

/// Hybrid multisampled + pre-rendered full-track + procedural audio engine.
///
///  1. **Pre-rendered full-track WAV playback** ([prepareTrack] / [playPreparedTrack]):
///     pure-Dart background Isolate (or 8 ms chunked Web) mixing of `.adpcm` root samples
///     + procedural drums/bass/clicks into a single mono 16-bit PCM WAV with `80 ms` leading
///     silence, LRU disk/RAM cache (8 tracks / 16 MB), dedicated pre-bound [_trackPlayer]
///     (or shared single-`AudioContext` Web Audio buffer), and hardware-locked playhead clock
///     ([activeTrackPositionSec]).
///  2. **Low-latency interactive playback** ([playNote], [playChord], [playDrum], [playClick]):
///     - Android: pinned `SoundPool` voices with native `[0.5, 2.0]` repitching.
///     - Web: single shared `window.mulingoWebAudio` `AudioContext` with decoded `AudioBuffer`s.
///     - Desktop: async disk-cached WAVs (`DeviceFileSource`) reusing pooled players.
///  3. **Pure-Dart procedural synthesis** ([generateWavBytes], [synthesizeTimbre],
///     [synthesizeDroneLoop]) offloaded off the UI thread during preparation & drone startup.
///
/// 100% safe headless no-op when [testMode] is true or the audio plugin is unavailable:
/// every call still updates state + [eventLog] (so logic is testable) but never throws.
class AudioEngine extends ChangeNotifier {
  AudioEngine._();

  static final AudioEngine instance = AudioEngine._();

  /// When true (auto-detected under `flutter test`), no platform audio is touched.
  static bool testMode = _detectTestMode();

  static bool _detectTestMode() {
    if (kIsWeb) return false;
    return platformEnvironment.containsKey('FLUTTER_TEST');
  }

  static const String manifestAsset = 'assets/audio/samples/manifest.json';
  static const int poolSize = 12;
  static const int lowLatencyPoolSize = 16;
  static const int lowLatencyPrewarmVoices = 10;
  static const int desktopPrewarmVoices = 6;
  static const double soundPoolMinRate = 0.5;
  static const double soundPoolMaxRate = 2.0;
  static const int defaultAndroidSyncOffsetMs = 100;
  static const int maxSyncOffsetMs = 350;
  static const List<int> bassRootMidis = [36, 43, 50];
  static const double _bassRootDurationSec = 1.15;
  static const List<int> otamatoneRootMidis = [55, 62, 69, 76];
  static const double _otamatoneRootDurationSec = 0.72;
  static const int synthSampleRate = AudioTrackRenderer.defaultSampleRate;
  static const int maxEventLog = 256;
  static const int maxSynthCache = 96;
  static const int maxCachedTracks = 8;
  static const int maxTrackCacheBytes = 16 * 1024 * 1024; // 16 MB
  static const double _driftClampSec = 0.025; // ±25 ms gentle drift correction
  static const double droneFadeInSec = 0.45;
  static const double droneFadeOutSec = 0.32;

  static const Set<String> drumKinds = AudioTrackRenderer.drumKinds;
  static const Set<String> _shortProceduralTimbres = {
    'click',
    'kick',
    'snare',
    'hihat',
    'clap',
    'marimba',
    'bass',
    'otamatone',
    'otamatone_wah',
  };

  /// Whether [timbre] uses Android's low-latency SoundPool path when synthesized procedurally.
  static bool isShortProceduralTimbre(String timbre) => _shortProceduralTimbres.contains(timbre);

  static int _nearestRoot(int midi, List<int> roots) {
    var best = roots.first;
    var bestDist = (midi - best).abs();
    for (final r in roots.skip(1)) {
      final d = (midi - r).abs();
      if (d < bestDist) {
        best = r;
        bestDist = d;
      }
    }
    return best;
  }

  /// Nearest canonical bass root in [bassRootMidis] so every bass pitch stays
  /// cleanly within Android SoundPool's `[0.5, 2.0]` native repitch window.
  static int nearestBassRoot(int midi) => _nearestRoot(midi, bassRootMidis);

  /// Nearest canonical Otamatone root in [otamatoneRootMidis] for low-latency repitching.
  static int nearestOtamatoneRoot(int midi) => _nearestRoot(midi, otamatoneRootMidis);

  /// Non-exclusive low-latency AudioContext so simultaneous chord notes, backing
  /// tracks, and drone never steal audio focus from one another, and Bluetooth
  /// headsets stay in high-quality A2DP stereo rather than dropping voices.
  static final AudioContext mixAudioContext = AudioContext(
    android: const AudioContextAndroid(
      isSpeakerphoneOn: false,
      stayAwake: false,
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
      audioMode: AndroidAudioMode.normal,
    ),
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.playAndRecord,
      options: {
        AVAudioSessionOptions.mixWithOthers,
        AVAudioSessionOptions.defaultToSpeaker,
        AVAudioSessionOptions.allowBluetoothA2DP,
      },
    ),
  );

  static bool get _isAndroid {
    if (kIsWeb) return false;
    return platformIsAndroid;
  }

  static bool get _useWebAudio => kIsWeb && WebBridge.audioIsSupported;

  /// Android SoundPool natively resamples pitch (true musical pitch shifting,
  /// unlike Android MediaPlayer.setSpeed which time-stretches at constant pitch)
  /// across `[0.5, 2.0]` (±12 semitones).
  static bool canSoundPoolRepitch(double rate) =>
      rate >= soundPoolMinRate && rate <= soundPoolMaxRate;

  // --- Mix & A/V sync state ---
  bool _muted = false;
  double _musicVolume = 0.85; // backing band: drums, bass
  double _guideVolume = 1.0; // melody / guide tones / drone
  double _sfxVolume = 0.85; // UI SFX + metronome
  int _syncOffsetMs = -1; // -1 = Auto (100 ms Android, 0 ms elsewhere)

  /// Optional test hook to override [effectiveSyncOffsetMs] under `flutter test`.
  @visibleForTesting
  static int? testSyncOffsetMsOverride;

  /// Optional test hook invoked by [preparePlayback] and [prepareTrack] to test
  /// async loading UI, errors, and cancellation.
  @visibleForTesting
  static Future<void> Function()? testPrepareHook;

  /// When true in [testMode], [isTrackPrepared] enforces real LRU track cache
  /// membership even when [testPrepareHook] is `null` (for unit tests).
  @visibleForTesting
  static bool testTrackCacheStrict = false;

  /// Optional controllable native track driver injected under `flutter test`
  /// to exercise the real native track playback state machine without plugins.
  @visibleForTesting
  static TrackPlayerDriver? testTrackPlayerDriver;

  bool get _useTestTrackDriver => testMode && testTrackPlayerDriver != null;
  bool get _trackBackendAvailable => isAvailable || _useTestTrackDriver;

  bool get muted => _muted;
  set muted(bool v) => setMuted(v);

  /// Configured sync offset (`-1` = Auto, or explicit `0..350` ms).
  int get syncOffsetMs => _syncOffsetMs;

  void setSyncOffsetMs(int ms) {
    final clean = ms < 0 ? -1 : ms.clamp(0, maxSyncOffsetMs);
    if (_syncOffsetMs == clean) return;
    _syncOffsetMs = clean;
    notifyListeners();
  }

  /// Active audio-visual delay compensation in milliseconds.
  /// Always `0` in [testMode] unless [testSyncOffsetMsOverride] is explicitly set.
  int get effectiveSyncOffsetMs {
    if (testMode) return (testSyncOffsetMsOverride ?? 0).clamp(0, maxSyncOffsetMs);
    if (_syncOffsetMs >= 0) return _syncOffsetMs.clamp(0, maxSyncOffsetMs);
    return _isAndroid ? defaultAndroidSyncOffsetMs : 0;
  }

  /// Visual playhead delay (in seconds) behind the audio trigger clock so
  /// visuals cross each note at the exact instant sound reaches the user's ears.
  double get outputLatencySec => effectiveSyncOffsetMs / 1000.0;
  double get musicVolume => _musicVolume;
  set musicVolume(double v) {
    _musicVolume = v.clamp(0.0, 1.0).toDouble();
    notifyListeners();
  }

  double get guideVolume => _guideVolume;
  set guideVolume(double v) {
    _guideVolume = v.clamp(0.0, 1.0).toDouble();
    if (_droneActive) _applyDroneVolume(_droneVolume * _guideVolume);
    notifyListeners();
  }

  double get sfxVolume => _sfxVolume;
  set sfxVolume(double v) {
    _sfxVolume = v.clamp(0.0, 1.0).toDouble();
    notifyListeners();
  }

  // --- Sample bank ---
  final Map<String, List<SampleEntry>> _sampleBank = {};
  bool _manifestLoaded = false;
  Future<void>? _initFuture;

  Map<String, List<SampleEntry>> get sampleBank => Map.unmodifiable(_sampleBank);
  int get loadedSampleCount => _sampleBank.values.fold(0, (a, b) => a + b.length);
  bool get isManifestLoaded => _manifestLoaded;

  // --- Platform voices & interactive cache ---
  bool _pluginAvailable = true;
  final List<_PoolVoice> _pool = [];
  int _poolCursor = 0;
  final List<_PoolVoice> _lowLatencyPool = [];
  int _lowLatencyCursor = 0;
  final Map<String, AudioPlayer> _pinnedSamples = {};
  final Map<String, Future<bool>> _pinFutures = {};
  final Set<String> _pinnedReady = {};
  final Set<String> _preparedTimbres = {};
  bool _preparedDrums = false;
  bool _preparedClick = false;
  bool _preparedBass = false;
  bool _voicesWarmed = false;
  bool _sinkWarmed = false;
  final Map<String, String> _tempWavPaths = {};
  final Set<Timer> _timers = {};
  final Map<String, Uint8List> _synthCache = {};

  // --- Full-track pre-rendered LRU cache & dedicated track player ---
  final LinkedHashMap<String, _CachedTrack> _trackCache = LinkedHashMap<String, _CachedTrack>();
  int _trackCacheBytes = 0;
  final Set<String> _preparedTrackKeys = {};
  TrackPlayerDriver? _trackPlayer;
  StreamSubscription<Duration>? _trackPosSub;
  StreamSubscription<void>? _trackCompleteSub;
  String? _boundTrackKey;
  int _trackToken = 0;
  int _trackPlaybackToken = 0;
  bool _trackPlaying = false;
  bool _trackNativePlaying = false;
  bool _trackClockArmed = false;
  AudioTrackSpec? _activeTrackSpec;
  bool _activeTrackLoop = false;
  final Stopwatch _trackClock = Stopwatch();
  double _trackBaseWavSec = 0.0;
  double _trackDriftSec = 0.0;
  bool _trackHasHwPos = false;
  Future<void> _trackOpTail = Future<void>.value();

  /// Number of pre-rendered WAV tracks currently held in the LRU cache.
  @visibleForTesting
  int get cachedTrackCount => _trackCache.length;

  /// Total bytes currently held across the pre-rendered track LRU cache.
  @visibleForTesting
  int get cachedTrackBytes => _trackCacheBytes;

  /// Clears preparation tracking flags and LRU track cache (for tests verifying loading UI).
  @visibleForTesting
  void resetPreparedCacheForTest() {
    _stopTrackInternal(clearBound: true);
    unawaited(_trackPosSub?.cancel());
    unawaited(_trackCompleteSub?.cancel());
    _trackPosSub = null;
    _trackCompleteSub = null;
    _trackPlayer = null;
    _trackNativePlaying = false;
    _trackClockArmed = false;
    _trackPlaybackToken = 0;
    _trackOpTail = Future<void>.value();
    _preparedTimbres.clear();
    _preparedDrums = false;
    _preparedClick = false;
    _preparedBass = false;
    _voicesWarmed = false;
    _sinkWarmed = false;
    _preparedTrackKeys.clear();
    _trackCache.clear();
    _trackCacheBytes = 0;
    _boundTrackKey = null;
  }

  bool get isAvailable => !testMode && _pluginAvailable;

  // --- Drone ---
  bool _droneActive = false;
  int _droneMidi = -1;
  double _droneVolume = 0.24;
  int _droneToken = 0;
  bool _droneOnWebAudio = false;
  AudioPlayer? _dronePlayer;
  Timer? _droneFadeTimer;

  bool get isDroneActive => _droneActive;
  int get droneMidi => _droneActive ? _droneMidi : -1;

  // --- Debug / test event log ---
  final List<Map<String, dynamic>> _eventLog = [];
  int _totalEvents = 0;

  /// Most recent audio events (`{type, midi, timbre, delay, duration, volume, ...}`).
  List<Map<String, dynamic>> get eventLog => List.unmodifiable(_eventLog);
  int get totalEvents => _totalEvents;
  void clearEventLog() => _eventLog.clear();

  void _log(Map<String, dynamic> ev) {
    _totalEvents++;
    _eventLog.add(ev);
    if (_eventLog.length > maxEventLog) _eventLog.removeAt(0);
  }

  // ===========================================================================
  // Init & manifest
  // ===========================================================================

  /// Loads the sample manifest (no-op in [testMode]). Safe to call repeatedly.
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    if (testMode) return;
    if (!_useWebAudio) {
      unawaited(_safe(() => AudioPlayer.global.setAudioContext(mixAudioContext)));
    }
    try {
      final raw = await rootBundle.loadString(manifestAsset);
      loadManifestJson(raw);
    } catch (e) {
      debugPrint('AudioEngine: sample manifest unavailable ($e) — using procedural synth.');
    }
    if (_isAndroid && isAvailable) {
      _prewarmLowLatencyVoices();
      preloadTimbre('piano');
    }
  }

  /// Pre-decodes a timbre's OGG root samples into RAM / SoundPool / Web Audio
  /// so even the first note or chord plays with minimal latency.
  void preloadTimbre(String timbre) {
    if (!isAvailable) return;
    unawaited(preparePlayback(timbres: [timbre]));
  }

  // ===========================================================================
  // Full-track pre-rendering, LRU caching & hardware-synced playback
  // ===========================================================================

  /// Synchronous check whether [spec] is already rendered, cached, and ready
  /// for zero-lag [playPreparedTrack] invocation.
  bool isTrackPrepared(AudioTrackSpec spec) {
    final key = spec.cacheKey;
    if (testMode && !_useTestTrackDriver) {
      if (testPrepareHook == null && !testTrackCacheStrict) return true;
      return _preparedTrackKeys.contains(key);
    }
    if (!_trackBackendAvailable) return true;
    final cached = _trackCache[key];
    if (cached == null) return false;
    if (_useWebAudio && !_useTestTrackDriver) {
      return cached.webDecoded && WebBridge.audioHasBuffer(key);
    }
    return _boundTrackKey == key && (cached.filePath != null || cached.wavBytes.isNotEmpty);
  }

  /// Renders [spec] off the UI thread into a single mono 16-bit PCM WAV with
  /// `leadInSec` silence, writes it to the LRU cache (max 8 tracks / 16 MB),
  /// pre-binds it to the dedicated [_trackPlayer] (or Web Audio `AudioBuffer`),
  /// warms optional interactive timbres/drums/click/bass, and wakes the OS audio sink.
  ///
  /// Returns `false` if cancelled via [isCancelled] or if preparation fails
  /// (never poisoning cached flags on failure or cancellation).
  Future<bool> prepareTrack(
    AudioTrackSpec spec, {
    Iterable<String> interactiveTimbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
    void Function(double progress, String stage)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final cleanInteractive = <String>{
      for (final raw in interactiveTimbres)
        if (raw.trim().isNotEmpty) raw.trim(),
    };
    final needsInteractive =
        cleanInteractive.isNotEmpty || includeDrums || includeClick || includeBass;

    var lastReported = 0.0;
    void report(double p, String stage) {
      if (isCancelled?.call() == true) return;
      final clamped = p.clamp(0.0, 1.0).toDouble();
      final mono = clamped < lastReported ? lastReported : clamped;
      lastReported = mono;
      onProgress?.call(mono, stage);
    }

    if (isCancelled?.call() == true) return false;

    final trackReady = isTrackPrepared(spec);
    final interactiveReady = !needsInteractive ||
        isPlaybackPrepared(
          timbres: cleanInteractive,
          includeDrums: includeDrums,
          includeClick: includeClick,
          includeBass: includeBass,
        );
    if (trackReady && interactiveReady) {
      _touchTrackCache(spec.cacheKey);
      report(1.0, 'Ready');
      return true;
    }

    if (testMode && !_useTestTrackDriver) {
      final hook = testPrepareHook;
      if (hook != null) {
        report(0.10, 'Preparing audio');
        try {
          await hook();
        } catch (e) {
          debugPrint('AudioEngine.prepareTrack testPrepareHook failed: $e');
          return false;
        }
        if (isCancelled?.call() == true) return false;
      }

      if (testTrackCacheStrict) {
        final existing = _touchTrackCache(spec.cacheKey);
        if (existing == null) {
          final wavBytes = await AudioTrackRenderer.renderTrack(
            spec,
            sampleBank: _buildRendererSampleBank(),
            onProgress: (p, st) => report(0.10 + p * 0.85, st),
            isCancelled: isCancelled,
          );
          if (wavBytes == null || isCancelled?.call() == true) return false;
          _putTrackCache(spec, wavBytes);
        }
      }

      if (isCancelled?.call() == true) return false;
      _preparedTrackKeys.add(spec.cacheKey);
      _preparedTimbres.addAll(cleanInteractive);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      report(1.0, 'Ready');
      return true;
    }

    if (!testMode) {
      await init();
      if (isCancelled?.call() == true) return false;
    }
    if (!_trackBackendAvailable) {
      _preparedTrackKeys.add(spec.cacheKey);
      _preparedTimbres.addAll(cleanInteractive);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      report(1.0, 'Ready');
      return true;
    }

    // 1. Render or fetch cached full-track WAV bytes.
    var cached = _touchTrackCache(spec.cacheKey);
    if (cached == null) {
      final wavBytes = await AudioTrackRenderer.renderTrack(
        spec,
        sampleBank: _buildRendererSampleBank(),
        onProgress: (p, st) => report(p * 0.72, st),
        isCancelled: isCancelled,
      );
      if (wavBytes == null || isCancelled?.call() == true) return false;

      String? filePath;
      if (!kIsWeb && !_useTestTrackDriver) {
        filePath = await _writeTrackTempWavAsync(spec.cacheKey, wavBytes);
        if (isCancelled?.call() == true) return false;
      }
      cached = _putTrackCache(spec, wavBytes, filePath: filePath);
    } else {
      report(0.72, 'Using cached track');
    }

    // 2. Decode into Web Audio buffer OR pre-bind dedicated native _trackPlayer.
    report(0.74, 'Buffering track');
    if (_useWebAudio && !_useTestTrackDriver) {
      if (!WebBridge.audioHasBuffer(spec.cacheKey)) {
        final decoded = await WebBridge.audioDecodeBytes(spec.cacheKey, cached.wavBytes);
        if (!decoded || isCancelled?.call() == true) return false;
      }
      cached.webDecoded = true;
    } else {
      final bound = await _bindTrackPlayer(cached);
      if (!bound || isCancelled?.call() == true) return false;
    }
    report(0.86, 'Warming audio');

    // 3. Warm optional interactive banks (for hybrid modes like Tempo Play / Duet).
    if (needsInteractive && isAvailable) {
      final interactiveOk = await _prepareInteractiveAssets(
        timbres: cleanInteractive,
        includeDrums: includeDrums,
        includeClick: includeClick,
        includeBass: includeBass,
        onProgress: (p, st) => report(0.86 + p * 0.10, st),
        isCancelled: isCancelled,
      );
      if (!interactiveOk || isCancelled?.call() == true) return false;
    }

    // 4. Fire 1-time silent sink warmup so OS DAC / Bluetooth A2DP is already awake.
    if (isAvailable) {
      await _warmHardwareSinkOnce();
      if (isCancelled?.call() == true) return false;
    }

    _preparedTrackKeys.add(spec.cacheKey);
    report(1.0, 'Ready');
    return true;
  }

  /// Launches playback of a pre-rendered [AudioTrackSpec] immediately from the
  /// already-bound [_trackPlayer] or cached Web Audio `AudioBuffer`.
  ///
  /// Under [testMode] (without [testTrackPlayerDriver]), logs the track's events
  /// chronologically into [eventLog] so widget/unit tests asserting notes/drums/clicks
  /// stay compatible.
  Future<void> playPreparedTrack(
    AudioTrackSpec spec, {
    bool loop = false,
    double startOffsetSec = 0.0,
  }) async {
    if (_muted) return;
    final wasPlaying = _trackPlaying;
    final token = ++_trackToken;
    _activeTrackSpec = spec;
    _activeTrackLoop = loop;
    _trackPlaying = true;
    _trackClockArmed = false;
    _trackPlaybackToken = 0;
    _trackClock
      ..stop()
      ..reset();
    _trackBaseWavSec = 0.0;
    _trackDriftSec = 0.0;
    _trackHasHwPos = false;

    if (testMode && !_useTestTrackDriver) {
      final sorted = List<AudioTrackEvent>.from(spec.events)
        ..sort((a, b) => a.startSec.compareTo(b.startSec));
      for (final ev in sorted) {
        if (ev.volume <= 0.0005) continue;
        if (ev.kind == 'drum' || drumKinds.contains(ev.timbre)) {
          final gain = ev.volume * _musicVolume;
          if (gain <= 0.001) continue;
          _log({
            'type': 'drum',
            'timbre': ev.timbre,
            'duration': ev.durationSec,
            'volume': gain,
            'delay': ev.startSec,
            'premixed': true,
          });
        } else if (ev.kind == 'click' || ev.timbre == 'click') {
          final gain = ev.volume * _sfxVolume;
          if (gain <= 0.001) continue;
          _log({
            'type': 'click',
            'timbre': 'click',
            'duration': ev.durationSec,
            'volume': gain,
            'delay': ev.startSec,
            'accent': ev.accent || ev.midi == 1 || ev.midi >= 80,
            'premixed': true,
          });
        } else if (ev.midi >= 21 && ev.midi <= 108) {
          final gain = ev.volume * volumeForChannel(channelForTimbre(ev.timbre));
          if (gain <= 0.001) continue;
          final sample = findNearestSample(ev.timbre, ev.midi);
          final rate = sample != null ? playbackRateFor(ev.midi, sample.midi) : 1.0;
          _log({
            'type': 'note',
            'midi': ev.midi,
            'timbre': ev.timbre,
            'duration': ev.durationSec,
            'volume': gain,
            'delay': ev.startSec,
            'sampled': sample != null,
            'rate': rate,
            'premixed': true,
          });
        }
      }
      return;
    }

    if (!_trackBackendAvailable) return;
    var cached = _touchTrackCache(spec.cacheKey);
    if (cached == null) {
      if (wasPlaying) {
        if (_useWebAudio && !_useTestTrackDriver) {
          WebBridge.audioStopTrack();
        } else {
          final existing = _trackPlayer;
          if (existing != null) {
            await _enqueueTrackOp(() async {
              if (token != _trackToken) return;
              await _safeTrack(() async {
                if (_trackNativePlaying || wasPlaying) {
                  await existing.pause();
                  _trackNativePlaying = false;
                }
              });
            });
            if (token != _trackToken) return;
          }
        }
      }
      final ok = await prepareTrack(spec, isCancelled: () => token != _trackToken);
      if (token != _trackToken) return;
      if (!ok) {
        _trackPlaying = false;
        return;
      }
      cached = _touchTrackCache(spec.cacheKey);
      if (cached == null) {
        _trackPlaying = false;
        return;
      }
    }

    final wavStartSec =
        startOffsetSec > 0.001 ? (spec.leadInSec + startOffsetSec) : 0.0;

    if (_useWebAudio && !_useTestTrackDriver) {
      if (!WebBridge.audioHasBuffer(spec.cacheKey)) {
        if (wasPlaying) WebBridge.audioStopTrack();
        final decoded = await WebBridge.audioDecodeBytes(spec.cacheKey, cached.wavBytes);
        if (token != _trackToken) return;
        if (!decoded) {
          _trackPlaying = false;
          return;
        }
        cached.webDecoded = true;
      }
      final started = await WebBridge.audioPlayTrack(
        spec.cacheKey,
        volume: 1.0,
        loop: loop,
        offsetSec: wavStartSec,
        loopStartSec: loop ? spec.leadInSec : 0.0,
      );
      if (token != _trackToken) return;
      if (started) {
        _trackPlaybackToken = token;
        _trackClockArmed = true;
        return;
      }
    }

    final player = _ensureTrackPlayer();
    if (player == null) {
      if (token == _trackToken) _trackPlaying = false;
      return;
    }

    final cachedToPlay = cached;
    await _enqueueTrackOp(() async {
      if (token != _trackToken) return;
      var startedOk = false;
      await _safeTrack(() async {
        if (wasPlaying || _trackNativePlaying) {
          await player.pause();
          _trackNativePlaying = false;
          if (token != _trackToken) return;
        }
        if (_boundTrackKey != spec.cacheKey) {
          final bound = await _bindTrackPlayerUnlocked(cachedToPlay);
          if (token != _trackToken) return;
          if (!bound) return;
        }
        await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
        if (token != _trackToken) return;
        await player.setVolume(1.0);
        if (token != _trackToken) return;
        // Unconditional seek (including Duration.zero when wavStartSec == 0.0)
        // guarantees post-EOF cached replays rewind cleanly before resume().
        final seekMs = (wavStartSec * 1000).round();
        await player.seek(Duration(milliseconds: seekMs));
        if (token != _trackToken) return;
        _trackNativePlaying = true;
        await player.resume();
        if (token != _trackToken) {
          // Superseded or stopped while resume() was in flight — pause cleanly.
          try {
            await player.pause();
          } catch (_) {}
          _trackNativePlaying = false;
          return;
        }
        _trackBaseWavSec = seekMs / 1000.0;
        _trackDriftSec = 0.0;
        _trackHasHwPos = false;
        _trackPlaybackToken = token;
        _trackClock
          ..reset()
          ..start();
        _trackClockArmed = true;
        startedOk = true;
      });
      if (!startedOk && token == _trackToken) {
        _trackPlaying = false;
        _trackNativePlaying = false;
        _trackClockArmed = false;
        _trackPlaybackToken = 0;
      }
    });
  }

  /// Stops active pre-rendered track playback (keeping cached WAV & source ready).
  void stopTrack() => _stopTrackInternal(clearBound: false);

  void _stopTrackInternal({required bool clearBound}) {
    final wasPlaying = _trackPlaying;
    final hadNative = _trackNativePlaying;
    if (!clearBound && !wasPlaying && !hadNative && _activeTrackSpec == null) {
      return;
    }
    final token = ++_trackToken;
    _trackPlaying = false;
    _trackClockArmed = false;
    _trackPlaybackToken = 0;
    _activeTrackSpec = null;
    _activeTrackLoop = false;
    _trackClock
      ..stop()
      ..reset();
    _trackBaseWavSec = 0.0;
    _trackDriftSec = 0.0;
    _trackHasHwPos = false;

    if (testMode && !_useTestTrackDriver) {
      if (clearBound) _boundTrackKey = null;
      return;
    }

    if (_useWebAudio && !_useTestTrackDriver) {
      WebBridge.audioStopTrack();
    }

    final player = _trackPlayer;
    if (player != null && _trackBackendAvailable) {
      if (clearBound) {
        _boundTrackKey = null;
        unawaited(_enqueueTrackOp(() async {
          if (token != _trackToken) return;
          await _safeTrack(() async {
            await player.stop();
            _trackNativePlaying = false;
          });
        }));
      } else if (wasPlaying || hadNative) {
        // Pause + seek(0) keeps MediaPlayer/GStreamer prepared for 0 ms instant replay,
        // serialized under _trackToken so a newer playPreparedTrack() cancels it cleanly.
        unawaited(_enqueueTrackOp(() async {
          if (token != _trackToken) return;
          await _safeTrack(() async {
            try {
              await player.pause();
              _trackNativePlaying = false;
              if (token != _trackToken) return;
              await player.seek(Duration.zero);
            } catch (_) {
              if (token != _trackToken) return;
              _boundTrackKey = null;
              _trackNativePlaying = false;
              await player.stop();
            }
          });
        }));
      }
    } else if (clearBound) {
      _boundTrackKey = null;
    }
  }

  /// Whether a pre-rendered track is currently playing.
  bool get isTrackPlaying {
    if (testMode) return _trackPlaying;
    if (_useWebAudio) return _trackPlaying && WebBridge.audioIsTrackPlaying();
    return _trackPlaying;
  }

  /// Hardware-locked musical playback position in seconds (`rawPos - spec.leadInSec`).
  ///
  /// Smoothly interpolated at 60 fps via monotonic [Stopwatch] with `±25 ms` drift
  /// clamping on native, or sub-ms `audioCtx.currentTime` on Web.
  /// Returns `null` while idle, before the native clock is armed after `seek` +
  /// `resume`, or under [testMode] (without [testTrackPlayerDriver]) so widget test
  /// `Ticker`s drive playhead clocks cleanly.
  double? get activeTrackPositionSec {
    if ((testMode && !_useTestTrackDriver) || !_trackPlaying || _activeTrackSpec == null) {
      return null;
    }
    final spec = _activeTrackSpec!;
    if (_useWebAudio && !_useTestTrackDriver) {
      final raw = WebBridge.audioGetTrackPositionSec();
      if (raw == null) return null;
      return raw - spec.leadInSec;
    }
    if (!_trackClockArmed) return null;
    final raw = _trackBaseWavSec + (_trackClock.elapsedMicroseconds / 1e6) + _trackDriftSec;
    var musical = raw - spec.leadInSec;
    if (_activeTrackLoop && spec.durationSec > 0.05 && musical >= spec.durationSec) {
      musical = musical % spec.durationSec;
    }
    return musical;
  }

  Map<String, List<({int midi, String assetPath})>> _buildRendererSampleBank() {
    final out = <String, List<({int midi, String assetPath})>>{};
    _sampleBank.forEach((timbre, entries) {
      out[timbre] = [
        for (final e in entries) (midi: e.midi, assetPath: e.assetPath),
      ];
    });
    return out;
  }

  _CachedTrack? _touchTrackCache(String key) {
    final entry = _trackCache.remove(key);
    if (entry == null) return null;
    _trackCache[key] = entry;
    return entry;
  }

  _CachedTrack _putTrackCache(AudioTrackSpec spec, Uint8List wavBytes, {String? filePath}) {
    final key = spec.cacheKey;
    final prev = _trackCache.remove(key);
    if (prev != null) {
      _trackCacheBytes -= prev.byteLength;
    }
    final entry = _CachedTrack(
      key: key,
      wavBytes: wavBytes,
      leadInSec: spec.leadInSec,
      durationSec: spec.durationSec,
      filePath: filePath,
    );
    _trackCache[key] = entry;
    _trackCacheBytes += entry.byteLength;

    while (_trackCache.length > maxCachedTracks ||
        (_trackCacheBytes > maxTrackCacheBytes && _trackCache.length > 1)) {
      final oldestKey = _trackCache.keys.first;
      if (oldestKey == key) break;
      final evicted = _trackCache.remove(oldestKey);
      if (evicted != null) {
        _trackCacheBytes -= evicted.byteLength;
        _preparedTrackKeys.remove(oldestKey);
        if (_boundTrackKey == oldestKey) _boundTrackKey = null;
        if (evicted.filePath != null) {
          unawaited(deleteFileAsync(evicted.filePath!));
        }
        if (_useWebAudio) {
          WebBridge.audioEvictBuffer(oldestKey);
        }
      }
    }
    return entry;
  }

  Future<String?> _writeTrackTempWavAsync(String key, Uint8List wavBytes) async {
    if (kIsWeb) return null;
    final tmp = systemTempPath;
    if (tmp.isEmpty) return null;
    final safe = key.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
    final path = '$tmp/mulingo_track_$safe.wav';
    if (await fileExistsAsync(path) && await fileLengthAsync(path) == wavBytes.length) {
      return path;
    }
    final ok = await writeFileBytesAsync(path, wavBytes);
    return ok ? path : null;
  }

  Future<T> _enqueueTrackOp<T>(Future<T> Function() op) {
    final next = _trackOpTail.then((_) => op());
    _trackOpTail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _safeTrack(Future<void> Function() fn) async {
    if (!_trackBackendAvailable) return;
    try {
      await fn();
    } catch (e) {
      if (!testMode && (e is MissingPluginException || e is UnimplementedError)) {
        _disablePlugin(e);
      }
    }
  }

  TrackPlayerDriver? _ensureTrackPlayer() {
    if (!_trackBackendAvailable) return null;
    if (_useTestTrackDriver) {
      final injected = testTrackPlayerDriver!;
      if (!identical(_trackPlayer, injected)) {
        unawaited(_trackPosSub?.cancel());
        unawaited(_trackCompleteSub?.cancel());
        _trackPlayer = injected;
        _boundTrackKey = null;
        _trackPosSub = injected.onPositionChanged.listen(_onTrackPositionTick);
        _trackCompleteSub = injected.onPlayerComplete.listen((_) => _onTrackComplete());
      }
      return _trackPlayer;
    }
    if (_trackPlayer != null) return _trackPlayer;
    try {
      final p = _AudioPlayerTrackDriver(AudioPlayer());
      _trackPlayer = p;
      _trackPosSub = p.onPositionChanged.listen(_onTrackPositionTick);
      _trackCompleteSub = p.onPlayerComplete.listen((_) => _onTrackComplete());
      return p;
    } catch (e) {
      _disablePlugin(e);
      return null;
    }
  }

  void _onTrackComplete() {
    // Ignore stale completions from earlier tokens or emitted while stopped/restarting.
    if (!_trackPlaying || !_trackClockArmed || _trackPlaybackToken != _trackToken) {
      return;
    }
    if (!_activeTrackLoop) {
      _trackPlaying = false;
      _trackNativePlaying = false;
      _trackClockArmed = false;
      _trackPlaybackToken = 0;
      _trackClock.stop();
    }
  }

  void _onTrackPositionTick(Duration pos) {
    if (!_trackPlaying || !_trackClockArmed || _trackPlaybackToken != _trackToken) return;
    final hwSec = pos.inMicroseconds / 1e6;
    final predicted = _trackBaseWavSec + (_trackClock.elapsedMicroseconds / 1e6) + _trackDriftSec;
    final err = hwSec - predicted;
    if (!_trackHasHwPos || err.abs() > 0.25) {
      // Lock cleanly on first hardware callback or large seek/loop wrap.
      _trackDriftSec += err;
      _trackHasHwPos = true;
    } else {
      _trackDriftSec += err.clamp(-_driftClampSec, _driftClampSec);
    }
  }

  Future<bool> _bindTrackPlayer(_CachedTrack cached) {
    return _enqueueTrackOp(() => _bindTrackPlayerUnlocked(cached));
  }

  Future<bool> _bindTrackPlayerUnlocked(_CachedTrack cached) async {
    final p = _ensureTrackPlayer();
    if (p == null) return false;
    var ok = false;
    await _safeTrack(() async {
      await p.setPlayerMode(PlayerMode.mediaPlayer);
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(mixAudioContext);
      await p.stop();
      _trackNativePlaying = false;
      final src = cached.filePath != null
          ? DeviceFileSource(cached.filePath!, mimeType: 'audio/wav')
          : BytesSource(cached.wavBytes, mimeType: 'audio/wav');
      await p.setSource(src);
      _boundTrackKey = cached.key;
      ok = true;
    });
    if (!ok) _boundTrackKey = null;
    return ok;
  }

  Future<void> _warmHardwareSinkOnce() async {
    if (_sinkWarmed || !isAvailable) return;
    if (_useWebAudio) {
      final ok = await WebBridge.audioWarmup();
      if (ok) _sinkWarmed = true;
      return;
    }
    // Play a tiny 20 ms silent WAV once so AudioFlinger / PipeWire / Bluetooth A2DP is awake.
    const key = 'sink_warmup_silent';
    final silentSamples = Float32List((0.02 * synthSampleRate).round());
    final wav = AudioTrackRenderer.encodeWav16FromFloat32(silentSamples);
    final path = await _cachedTempWavPathAsync(key, wav);
    await _safe(() async {
      final voice = _acquireVoice(lowLatency: _isAndroid, preferredSourceKey: key);
      if (voice == null) return;
      await _configureVoice(voice);
      final p = voice.player;
      final src = path != null
          ? DeviceFileSource(path, mimeType: 'audio/wav')
          : BytesSource(wav, mimeType: 'audio/wav');
      await p.setSource(src);
      voice.lastSourceKey = key;
      await p.setVolume(0.0001);
      voice.lastVolume = 0.0001;
      await p.resume();
      await Future<void>.delayed(const Duration(milliseconds: 28));
      await p.stop();
      voice.busy = false;
      voice.playing = false;
      _sinkWarmed = true;
    });
  }

  // ===========================================================================
  // Interactive bank pre-caching (backward-compatible + cache-poisoning fixed)
  // ===========================================================================

  /// Synchronous check whether all requested [timbres], drums, metronome click,
  /// and bass roots are already cached & pinned in RAM so playback can start
  /// immediately without showing a loading toast.
  bool isPlaybackPrepared({
    Iterable<String> timbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
  }) {
    if (testMode) {
      if (testPrepareHook == null) return true;
      for (final raw in timbres) {
        final t = raw.trim();
        if (t.isNotEmpty && !_preparedTimbres.contains(t)) return false;
      }
      if (includeDrums && !_preparedDrums) return false;
      if (includeClick && !_preparedClick) return false;
      if (includeBass && !_preparedBass) return false;
      return true;
    }
    if (!isAvailable) return true;
    if (!_manifestLoaded || !_voicesWarmed) return false;
    for (final raw in timbres) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      if (!_preparedTimbres.contains(t)) return false;
      if (_isAndroid) {
        final entries = _sampleBank[t];
        if (entries != null) {
          for (final e in entries) {
            if (!_pinnedReady.contains(e.audioCachePath)) return false;
          }
        }
      } else if (_useWebAudio) {
        final entries = _sampleBank[t];
        if (entries != null) {
          for (final e in entries) {
            if (!WebBridge.audioHasBuffer(e.audioCachePath)) return false;
          }
        }
      }
    }
    if (includeDrums && !_preparedDrums) return false;
    if (includeClick && !_preparedClick) return false;
    if (includeBass && !_preparedBass) return false;
    return true;
  }

  /// Pre-caches and pins every OGG multisample, procedural WAV (drums/click/bass),
  /// and voice pool slot required for [timbres] BEFORE the visual playhead starts.
  ///
  /// Safe to call repeatedly; already-cached assets finish immediately.
  /// Never marks resources prepared if preparation throws, times out, or is cancelled.
  Future<void> preparePlayback({
    Iterable<String> timbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
    void Function(double progress, String stage)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final cleanTimbres = <String>{
      for (final raw in timbres)
        if (raw.trim().isNotEmpty) raw.trim(),
    };
    if (isCancelled?.call() == true) return;
    if (isPlaybackPrepared(
      timbres: cleanTimbres,
      includeDrums: includeDrums,
      includeClick: includeClick,
      includeBass: includeBass,
    )) {
      onProgress?.call(1.0, 'Ready');
      return;
    }
    if (testMode) {
      final hook = testPrepareHook;
      if (hook != null) {
        onProgress?.call(0.15, 'Preparing audio');
        try {
          await hook();
        } catch (e) {
          // Cache-poisoning fix: never mark prepared when hook fails!
          debugPrint('AudioEngine.preparePlayback testPrepareHook failed: $e');
          return;
        }
        if (isCancelled?.call() == true) return;
      }
      if (isCancelled?.call() == true) return;
      _preparedTimbres.addAll(cleanTimbres);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      onProgress?.call(1.0, 'Ready');
      return;
    }

    await init();
    if (isCancelled?.call() == true) return;
    if (!isAvailable) {
      _preparedTimbres.addAll(cleanTimbres);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      onProgress?.call(1.0, 'Ready');
      return;
    }

    final ok = await _prepareInteractiveAssets(
      timbres: cleanTimbres,
      includeDrums: includeDrums,
      includeClick: includeClick,
      includeBass: includeBass,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
    if (ok && isCancelled?.call() != true) {
      await _warmHardwareSinkOnce();
      if (isCancelled?.call() != true) {
        onProgress?.call(1.0, 'Ready');
      }
    }
  }

  Future<bool> _prepareInteractiveAssets({
    required Set<String> timbres,
    required bool includeDrums,
    required bool includeClick,
    required bool includeBass,
    void Function(double progress, String stage)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (isCancelled?.call() == true) return false;

    var totalUnits = 0;
    var doneUnits = 0;
    void tick(String stage) {
      doneUnits++;
      if (totalUnits > 0 && isCancelled?.call() != true) {
        onProgress?.call((doneUnits / totalUnits).clamp(0.0, 0.96), stage);
      }
    }

    // Plan work units up front for truthful progress reporting.
    if (!_voicesWarmed) totalUnits++;
    for (final t in timbres) {
      if (!_preparedTimbres.contains(t)) totalUnits++;
    }
    if (includeDrums && !_preparedDrums) totalUnits++;
    if (includeClick && !_preparedClick) totalUnits++;
    if (includeBass && !_preparedBass) totalUnits++;
    if (totalUnits == 0) return true;

    var allSucceeded = true;

    // 1. Pre-warm & configure playback voice pool (or Web Audio context).
    if (!_voicesWarmed) {
      if (isCancelled?.call() == true) return false;
      var voicesOk = false;
      try {
        if (_useWebAudio) {
          voicesOk = await WebBridge.audioWarmup().timeout(const Duration(seconds: 4));
        } else if (_isAndroid) {
          _ensureLowLatencyPoolCount(lowLatencyPrewarmVoices);
          final results = await Future.wait([
            for (final v in _lowLatencyPool) _configureVoice(v),
          ]).timeout(const Duration(seconds: 6));
          voicesOk = results.every((r) => r);
        } else {
          _ensureMediaPoolCount(desktopPrewarmVoices);
          final results = await Future.wait([
            for (final v in _pool) _configureVoice(v),
          ]).timeout(const Duration(seconds: 6));
          voicesOk = results.every((r) => r);
        }
      } catch (e) {
        debugPrint('AudioEngine: voice pool warmup failed: $e');
        voicesOk = false;
      }
      if (isCancelled?.call() == true) return false;
      if (voicesOk) {
        _voicesWarmed = true;
      } else {
        allSucceeded = false;
      }
      tick('Warming voices');
    }

    // 2. Pre-decode / cache all OGG multisamples (and Otamatone synth roots) per timbre.
    for (final t in timbres) {
      if (_preparedTimbres.contains(t)) continue;
      if (isCancelled?.call() == true) return false;
      var timbreOk = false;
      try {
        if (t == 'otamatone' || t == 'otamatone_wah') {
          final tasks = <Future<bool>>[];
          for (final variant in const ['otamatone', 'otamatone_wah']) {
            for (final root in otamatoneRootMidis) {
              tasks.add(_prepareProceduralVoice(
                variant,
                MusicTheory.midiToFreq(root),
                _otamatoneRootDurationSec,
              ));
            }
          }
          final results = await Future.wait(tasks).timeout(const Duration(seconds: 8));
          timbreOk = results.every((r) => r);
        } else {
          final entries = _sampleBank[t];
          if (entries == null || entries.isEmpty) {
            timbreOk = true;
          } else {
            final results = await Future.wait([
              for (final entry in entries) _prepareSampleEntry(entry),
            ]).timeout(const Duration(seconds: 8));
            timbreOk = results.every((r) => r);
          }
        }
      } catch (e) {
        debugPrint('AudioEngine: prepare timbre "$t" failed: $e');
        timbreOk = false;
      }
      if (isCancelled?.call() == true) return false;
      if (timbreOk) {
        _preparedTimbres.add(t);
      } else {
        allSucceeded = false;
      }
      tick('Caching $t');
    }

    // 3. Pre-synthesize & cache backing drums off UI thread.
    if (includeDrums && !_preparedDrums) {
      if (isCancelled?.call() == true) return false;
      const drumSpecs = <(String, double, double)>[
        ('kick', 120.0, 0.16),
        ('snare', 210.0, 0.14),
        ('hihat', 7000.0, 0.05),
        ('clap', 1200.0, 0.16),
      ];
      var drumsOk = false;
      try {
        final results = await Future.wait([
          for (final spec in drumSpecs) _prepareProceduralVoice(spec.$1, spec.$2, spec.$3),
        ]).timeout(const Duration(seconds: 8));
        drumsOk = results.every((r) => r);
      } catch (e) {
        debugPrint('AudioEngine: prepare drums failed: $e');
        drumsOk = false;
      }
      if (isCancelled?.call() == true) return false;
      if (drumsOk) {
        _preparedDrums = true;
      } else {
        allSucceeded = false;
      }
      tick('Caching drums');
    }

    // 4. Pre-synthesize & cache accented + regular metronome clicks off UI thread.
    if (includeClick && !_preparedClick) {
      if (isCancelled?.call() == true) return false;
      var clickOk = false;
      try {
        final results = await Future.wait([
          _prepareProceduralVoice('click', 1350.0, 0.055),
          _prepareProceduralVoice('click', 880.0, 0.055),
        ]).timeout(const Duration(seconds: 6));
        clickOk = results.every((r) => r);
      } catch (e) {
        debugPrint('AudioEngine: prepare click failed: $e');
        clickOk = false;
      }
      if (isCancelled?.call() == true) return false;
      if (clickOk) {
        _preparedClick = true;
      } else {
        allSucceeded = false;
      }
      tick('Caching metronome');
    }

    // 5. Pre-synthesize & cache the 3 canonical bass roots (C2, G2, D3) off UI thread.
    if (includeBass && !_preparedBass) {
      if (isCancelled?.call() == true) return false;
      var bassOk = false;
      try {
        final results = await Future.wait([
          for (final root in bassRootMidis)
            _prepareProceduralVoice('bass', MusicTheory.midiToFreq(root), _bassRootDurationSec),
        ]).timeout(const Duration(seconds: 8));
        bassOk = results.every((r) => r);
      } catch (e) {
        debugPrint('AudioEngine: prepare bass failed: $e');
        bassOk = false;
      }
      if (isCancelled?.call() == true) return false;
      if (bassOk) {
        _preparedBass = true;
      } else {
        allSucceeded = false;
      }
      tick('Caching bass');
    }

    return allSucceeded;
  }

  Future<bool> _prepareSampleEntry(SampleEntry entry) async {
    if (_isAndroid) {
      return _ensureSamplePinned(entry.audioCachePath, AssetSource(entry.audioCachePath));
    }
    if (_useWebAudio) {
      if (WebBridge.audioHasBuffer(entry.audioCachePath)) return true;
      try {
        final bd = await rootBundle.load(entry.assetPath);
        final bytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        return await WebBridge.audioDecodeBytes(entry.audioCachePath, bytes);
      } catch (_) {
        return false;
      }
    }
    // Desktop: copy to AudioCache temp file AND verify it loaded cleanly.
    var ok = false;
    await _safe(() async {
      await AudioCache.instance.load(entry.audioCachePath);
      ok = true;
    });
    return ok;
  }

  Future<bool> _prepareProceduralVoice(String timbre, double freq, double duration) async {
    final qDur = _quantizeDuration(timbre, duration);
    final bytes = await _cachedSynthAsync(timbre, freq, qDur);
    final key = _shortWavKey(timbre, freq, qDur);
    if (_useWebAudio) {
      if (WebBridge.audioHasBuffer(key)) return true;
      return WebBridge.audioDecodeBytes(key, bytes);
    }
    if (_isAndroid) {
      if (!_shortProceduralTimbres.contains(timbre)) return true;
      final path = await _cachedTempWavPathAsync(key, bytes);
      if (path == null) return false;
      return _ensureSamplePinned(key, DeviceFileSource(path, mimeType: 'audio/wav'));
    }
    // Desktop: cache temp WAV asynchronously so DeviceFileSource avoids playbin thrash.
    final path = await _cachedTempWavPathAsync(key, bytes);
    return path != null;
  }

  void _ensureLowLatencyPoolCount(int target) {
    if (!_isAndroid || !isAvailable) return;
    while (_lowLatencyPool.length < target && _lowLatencyPool.length < lowLatencyPoolSize) {
      try {
        _lowLatencyPool.add(_PoolVoice(AudioPlayer(), lowLatency: true));
      } catch (e) {
        _disablePlugin(e);
        return;
      }
    }
  }

  void _ensureMediaPoolCount(int target) {
    if (!isAvailable) return;
    while (_pool.length < target && _pool.length < poolSize) {
      try {
        _pool.add(_PoolVoice(AudioPlayer(), lowLatency: false));
      } catch (e) {
        _disablePlugin(e);
        return;
      }
    }
  }

  void _prewarmLowLatencyVoices() {
    if (!_isAndroid || !isAvailable) return;
    _ensureLowLatencyPoolCount(lowLatencyPrewarmVoices);
    for (final v in _lowLatencyPool) {
      unawaited(_configureVoice(v));
    }
  }

  Future<bool> _ensureSamplePinned(String key, Source src) {
    if (_pinnedReady.contains(key)) return Future<bool>.value(true);
    final existing = _pinFutures[key];
    if (existing != null) return existing;
    final future = () async {
      var ok = false;
      await _safe(() async {
        final p = _pinnedSamples[key] ??= AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setAudioContext(mixAudioContext);
        await p.setSource(src);
        _pinnedReady.add(key);
        ok = true;
      });
      if (!ok) _pinFutures.remove(key);
      return ok;
    }();
    _pinFutures[key] = future;
    return future;
  }

  /// Parses a sample manifest (`{timbre: [{midi, path}]}`) into the bank,
  /// stripping any legacy `res://` asset prefix.
  void loadManifestJson(String jsonText) {
    _sampleBank.clear();
    dynamic parsed;
    try {
      parsed = jsonDecode(jsonText);
    } catch (_) {
      parsed = null;
    }
    if (parsed is Map) {
      parsed.forEach((rawTimbre, rawEntries) {
        final timbre = rawTimbre.toString().trim();
        if (timbre.isEmpty || rawEntries is! List) return;
        final entries = <SampleEntry>[];
        for (final item in rawEntries) {
          if (item is! Map) continue;
          final midi = (item['midi'] as num?)?.toInt() ?? -1;
          var path = (item['path'] ?? '').toString().trim();
          if (midi < 0 || path.isEmpty) continue;
          if (path.startsWith('res://')) path = path.substring(6);
          entries.add(SampleEntry(midi, path));
        }
        if (entries.isNotEmpty) {
          entries.sort((a, b) => a.midi.compareTo(b.midi));
          _sampleBank[timbre] = entries;
        }
      });
    }
    _manifestLoaded = _sampleBank.isNotEmpty;
    notifyListeners();
  }

  bool usesSampledAudio(String timbre) => _sampleBank[timbre]?.isNotEmpty ?? false;

  /// Nearest multisample root for [midi] (null when the timbre has no samples).
  SampleEntry? findNearestSample(String timbre, int midi) {
    final entries = _sampleBank[timbre];
    if (entries == null || entries.isEmpty) return null;
    var best = entries.first;
    var bestDist = (midi - best.midi).abs();
    for (final e in entries.skip(1)) {
      final d = (midi - e.midi).abs();
      if (d < bestDist) {
        best = e;
        bestDist = d;
      }
    }
    return best;
  }

  /// Repitch rate for playing [midi] from a sample recorded at [rootMidi] (clamped 0.25..4).
  static double playbackRateFor(int midi, int rootMidi) =>
      math.pow(2.0, (midi - rootMidi) / 12.0).toDouble().clamp(0.25, 4.0);

  // ===========================================================================
  // Mix controls
  // ===========================================================================

  void setMuted(bool value) {
    if (_muted == value) return;
    _muted = value;
    if (_muted) stopAll(notify: false);
    notifyListeners();
  }

  bool toggleMute() {
    setMuted(!_muted);
    return _muted;
  }

  Map<String, double> get mixLevels => {
        'music': _musicVolume,
        'guide': _guideVolume,
        'sfx': _sfxVolume,
      };

  static String channelForTimbre(String timbre) => AudioTrackRenderer.channelForTimbre(timbre);

  double volumeForChannel(String channel) {
    switch (channel) {
      case 'music':
        return _musicVolume;
      case 'sfx':
        return _sfxVolume;
      default:
        return _guideVolume;
    }
  }

  // ===========================================================================
  // Public interactive playback API
  // ===========================================================================

  /// Plays one pitched note ([midi] 21..108) for [duration] seconds.
  void playNote(int midi,
      {double duration = 0.8, String timbre = 'piano', double volume = 0.85, double delay = 0.0}) {
    if (_muted || midi < 21 || midi > 108) return;
    final gain = volume * volumeForChannel(channelForTimbre(timbre));
    if (gain <= 0.001) return;
    final sample = findNearestSample(timbre, midi);
    final rate = sample != null ? playbackRateFor(midi, sample.midi) : 1.0;
    _log({
      'type': 'note',
      'midi': midi,
      'timbre': timbre,
      'duration': duration,
      'volume': gain,
      'delay': delay,
      'sampled': sample != null,
      'rate': rate,
    });
    if (!isAvailable) return;
    _later(delay, () {
      if (_muted) return;
      final rel = _releaseFor(timbre, duration);

      // Web: shared single-AudioContext decoded buffer playback with true repitching.
      if (_useWebAudio) {
        if (sample != null) {
          if (!WebBridge.audioPlayBuffer(
            sample.audioCachePath,
            volume: gain,
            rate: rate,
            durationSec: duration,
            releaseSec: rel,
          )) {
            unawaited(_loadAndPlayWebSample(sample, gain, rate, duration, rel));
          }
          return;
        }
        if (timbre == 'otamatone' || timbre == 'otamatone_wah') {
          final root = nearestOtamatoneRoot(midi);
          final rootFreq = MusicTheory.midiToFreq(root);
          final otaRate = playbackRateFor(midi, root);
          _playProceduralWeb(timbre, rootFreq, _otamatoneRootDurationSec, gain,
              rate: otaRate, durationSec: duration, releaseSec: 0.045);
          return;
        }
        if (timbre == 'bass') {
          final root = nearestBassRoot(midi);
          final rootFreq = MusicTheory.midiToFreq(root);
          final bassRate = playbackRateFor(midi, root);
          _playProceduralWeb('bass', rootFreq, _bassRootDurationSec, gain,
              rate: bassRate, durationSec: duration, releaseSec: 0.05);
          return;
        }
        final qDur = _quantizeDuration(timbre, duration);
        _playProceduralWeb(timbre, MusicTheory.midiToFreq(midi), qDur, gain,
            durationSec: duration, releaseSec: 0.05);
        return;
      }

      if (sample != null && (!_isAndroid || canSoundPoolRepitch(rate))) {
        final src = AssetSource(sample.audioCachePath);
        if (_isAndroid) {
          _playLowLatency(sample.audioCachePath, src, gain, rate, duration, rel);
        } else {
          _playPooled(src, sample.audioCachePath, gain, rate, duration, rel);
        }
      } else if (_isAndroid && (timbre == 'otamatone' || timbre == 'otamatone_wah')) {
        final root = nearestOtamatoneRoot(midi);
        final otaRate = playbackRateFor(midi, root);
        final rootFreq = MusicTheory.midiToFreq(root);
        if (canSoundPoolRepitch(otaRate)) {
          _playShortProceduralNative(
            timbre,
            rootFreq,
            _otamatoneRootDurationSec,
            gain,
            0.045,
            rate: otaRate,
            holdOverrideSec: duration,
          );
        } else {
          _playDesktopOrFallbackProcedural(timbre, MusicTheory.midiToFreq(midi), duration, gain, 0.05);
        }
      } else if (_isAndroid && timbre == 'bass') {
        final root = nearestBassRoot(midi);
        final bassRate = playbackRateFor(midi, root);
        final rootFreq = MusicTheory.midiToFreq(root);
        if (canSoundPoolRepitch(bassRate)) {
          _playShortProceduralNative(
            'bass',
            rootFreq,
            _bassRootDurationSec,
            gain,
            0.05,
            rate: bassRate,
            holdOverrideSec: duration,
          );
        } else {
          _playDesktopOrFallbackProcedural(timbre, MusicTheory.midiToFreq(midi), duration, gain, 0.05);
        }
      } else {
        if (_isAndroid && _shortProceduralTimbres.contains(timbre)) {
          _playShortProceduralNative(
            timbre,
            MusicTheory.midiToFreq(midi),
            _quantizeDuration(timbre, duration),
            gain,
            0.05,
          );
        } else {
          _playDesktopOrFallbackProcedural(timbre, MusicTheory.midiToFreq(midi), duration, gain, 0.05);
        }
      }
    });
  }

  /// Plays [midis] together (or strummed by [strumStep] seconds).
  void playChord(List<int> midis,
      {double duration = 1.4, String timbre = 'piano', double strumStep = 0.0, double volume = 0.72}) {
    if (_muted || midis.isEmpty) return;
    final vel = volume / math.max(1.0, math.sqrt(midis.length) * 0.65);
    for (var i = 0; i < midis.length; i++) {
      playNote(midis[i], duration: duration, timbre: timbre, volume: vel, delay: i * strumStep);
    }
  }

  /// Plays [midis] one after another every [stepSec] seconds.
  void playArpeggio(List<int> midis,
      {double stepSec = 0.22, String timbre = 'piano', double noteDuration = 0.42, double volume = 0.85}) {
    if (_muted) return;
    for (var i = 0; i < midis.length; i++) {
      if (midis[i] > 0) {
        playNote(midis[i], duration: noteDuration, timbre: timbre, volume: volume, delay: i * stepSec);
      }
    }
  }

  /// Plays a sequence of MIDI notes at a slower melody cadence (alias of [playArpeggio]).
  void playMelody(List<int> midis, {double stepSec = 0.48, String timbre = 'piano', double noteDuration = 0.44}) =>
      playArpeggio(midis, stepSec: stepSec, timbre: timbre, noteDuration: noteDuration);

  /// ~1-second Do–Mi–Sol–high Do home-key anchor so the ear locks onto the tonal center.
  void playKeyAnchor(int rootMidi, {String timbre = 'piano'}) {
    final r = rootMidi.clamp(36, 84);
    playArpeggio([r, r + 4, r + 7, r + 12], stepSec: 0.22, timbre: timbre, noteDuration: 0.42);
  }

  void playGuitarChord(String chordSymbol, {double duration = 1.8}) {
    var midis = MusicTheory.guitarChordMidis(chordSymbol);
    if (midis.isEmpty && chordSymbol.trim().isNotEmpty) {
      midis = MusicTheory.chordSymbolToMidis(chordSymbol, 3);
    }
    if (midis.isNotEmpty) playChord(midis, duration: duration, timbre: 'guitar', strumStep: 0.026);
  }

  void playUkuleleChord(String chordSymbol, {double duration = 1.45}) {
    var midis = MusicTheory.ukuleleChordMidis(chordSymbol);
    if (midis.isEmpty && chordSymbol.trim().isNotEmpty) {
      midis = MusicTheory.chordSymbolToMidis(chordSymbol, 4);
    }
    if (midis.isNotEmpty) playChord(midis, duration: duration, timbre: 'ukulele', strumStep: 0.022);
  }

  /// Studio metronome click (higher + louder when [accent]).
  void playClick({bool accent = false, double delay = 0.0}) {
    if (_muted || _sfxVolume <= 0.001) return;
    final freq = accent ? 1350.0 : 880.0;
    final gain = (accent ? 0.75 : 0.5) * _sfxVolume;
    _playProcedural('click', freq, 0.055, gain, delay, extra: {'accent': accent});
  }

  /// Procedural backing drums: `kick`, `snare`, `hihat`, `clap`.
  void playDrum(String kind, {double velocity = 0.8, double delay = 0.0}) {
    if (_muted) return;
    if (!drumKinds.contains(kind)) {
      playClick(delay: delay);
      return;
    }
    final gain = velocity * _musicVolume * (kind == 'hihat' ? 0.55 : 1.0);
    if (gain <= 0.001) return;
    const freqs = {'kick': 120.0, 'snare': 210.0, 'hihat': 7000.0, 'clap': 1200.0};
    const durs = {'kick': 0.16, 'snare': 0.14, 'hihat': 0.05, 'clap': 0.16};
    _playProcedural(kind, freqs[kind]!, durs[kind]!, gain, delay);
  }

  /// UI sound effects: `tap`, `correct`, `wrong`, `fanfare` (alias `levelup`/`badge`), `click`.
  void playSfx(String id) {
    if (_muted) return;
    switch (id) {
      case 'correct':
        playNote(72, duration: 0.16, timbre: 'marimba', volume: 0.75);
        playNote(76, duration: 0.18, timbre: 'marimba', volume: 0.75, delay: 0.09);
        playNote(79, duration: 0.32, timbre: 'marimba', volume: 0.8, delay: 0.18);
      case 'wrong':
        playNote(58, duration: 0.16, timbre: 'piano', volume: 0.6 * _sfxVolume);
        playNote(55, duration: 0.28, timbre: 'piano', volume: 0.6 * _sfxVolume, delay: 0.12);
      case 'fanfare':
      case 'levelup':
      case 'badge':
        const notes = [60, 64, 67, 72, 76, 79];
        for (var i = 0; i < notes.length; i++) {
          playNote(notes[i], duration: 0.45, timbre: 'marimba', volume: 0.75, delay: i * 0.085);
        }
        for (final m in const [72, 76, 79]) {
          playNote(m, duration: 0.9, timbre: 'piano', volume: 0.62 * _sfxVolume, delay: 0.54);
        }
      case 'click':
        playClick();
      default:
        _playProcedural('marimba', 660.0, 0.06, 0.35 * _sfxVolume, 0.0, extra: {'sfx': id});
    }
  }

  // ===========================================================================
  // Warm Tonic Intonation Drone (off-UI-thread synthesis)
  // ===========================================================================

  /// Starts (or retunes to) a sustained warm cello/organ-like tonic pad: root + soft fifth.
  void startDrone(int midi, {double volume = 0.24}) {
    if (_muted || midi < 21 || midi > 108) return;
    _droneVolume = volume.clamp(0.0, 1.0).toDouble();
    final changed = !_droneActive || _droneMidi != midi;
    _droneActive = true;
    _droneMidi = midi;
    if (!changed) return;
    _log({'type': 'drone_start', 'midi': midi, 'volume': _droneVolume});
    notifyListeners();
    if (!isAvailable) return;
    final token = ++_droneToken;
    unawaited(_startDroneAsync(midi, token));
  }

  Future<void> _startDroneAsync(int midi, int token) async {
    final key = 'drone:$midi';
    final cached = _synthCache[key];
    final Uint8List wav;
    if (cached != null) {
      wav = cached;
    } else {
      wav = kIsWeb
          ? generateWavBytes(synthesizeDroneLoop(midi))
          : await compute(_synthesizeDroneWavIsolate, midi);
      if (_synthCache.length >= maxSynthCache) _synthCache.remove(_synthCache.keys.first);
      _synthCache[key] = wav;
    }
    if (token != _droneToken || !_droneActive || _muted) return;

    if (_useWebAudio) {
      final decoded = WebBridge.audioHasBuffer(key) || await WebBridge.audioDecodeBytes(key, wav);
      if (token != _droneToken || !_droneActive || _muted) return;
      if (decoded) {
        _droneOnWebAudio = true;
        await WebBridge.audioPlayDrone(
          key,
          volume: _droneVolume * _guideVolume,
          fadeInSec: droneFadeInSec,
        );
        return;
      }
    }

    _droneOnWebAudio = false;
    final path = await _cachedTempWavPathAsync(key, wav);
    if (token != _droneToken || !_droneActive || _muted) return;

    await _safe(() async {
      final player = _dronePlayer ??= AudioPlayer();
      await player.setAudioContext(mixAudioContext);
      await player.stop();
      if (token != _droneToken || !_droneActive || _muted) return;
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(0.0);
      final src = path != null
          ? DeviceFileSource(path, mimeType: 'audio/wav')
          : BytesSource(wav, mimeType: 'audio/wav');
      await player.setSource(src);
      if (token != _droneToken || !_droneActive || _muted) return;
      await player.resume();
      _fadeDrone(from: 0.0, to: _droneVolume * _guideVolume, seconds: droneFadeInSec);
    });
  }

  /// Fades the drone out smoothly (click-free).
  void stopDrone() {
    if (!_droneActive) return;
    _droneActive = false;
    _droneMidi = -1;
    _droneToken++;
    _log({'type': 'drone_stop'});
    notifyListeners();
    if (!isAvailable) return;
    if (_droneOnWebAudio && _useWebAudio) {
      _droneOnWebAudio = false;
      WebBridge.audioStopDrone(fadeOutSec: droneFadeOutSec);
      return;
    }
    if (_dronePlayer == null) return;
    _fadeDrone(from: _droneVolume * _guideVolume, to: 0.0, seconds: droneFadeOutSec, stopAtEnd: true);
  }

  void _fadeDrone({required double from, required double to, required double seconds, bool stopAtEnd = false}) {
    _droneFadeTimer?.cancel();
    const tickMs = 40;
    final steps = math.max(1, (seconds * 1000 / tickMs).round());
    var i = 0;
    _droneFadeTimer = Timer.periodic(const Duration(milliseconds: tickMs), (t) {
      i++;
      final x = (i / steps).clamp(0.0, 1.0);
      final eased = x * x * (3.0 - 2.0 * x);
      _applyDroneVolume(from + (to - from) * eased);
      if (i >= steps) {
        t.cancel();
        if (stopAtEnd && !_droneActive) unawaited(_safe(() async => _dronePlayer?.stop()));
      }
    });
  }

  void _applyDroneVolume(double v) {
    if (!isAvailable) return;
    final clamped = v.clamp(0.0, 1.0).toDouble();
    if (_droneOnWebAudio && _useWebAudio) {
      WebBridge.audioSetDroneVolume(clamped);
      return;
    }
    final p = _dronePlayer;
    if (p != null) unawaited(_safe(() => p.setVolume(clamped)));
  }

  /// Stops every voice, active pre-rendered track, pending scheduled note, and the drone immediately.
  void stopAll({bool notify = true}) {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _stopTrackInternal(clearBound: false);
    final hadDrone = _droneActive;
    _droneActive = false;
    _droneMidi = -1;
    _droneToken++;
    _droneFadeTimer?.cancel();
    if (isAvailable) {
      if (_useWebAudio) {
        WebBridge.audioStopAllVoices();
        if (_droneOnWebAudio) {
          _droneOnWebAudio = false;
          WebBridge.audioStopDrone(fadeOutSec: 0.0);
        }
      }
      for (final v in _pool) {
        v.token++;
        v.playing = false;
        v.busy = false;
        unawaited(_safe(() => v.player.stop()));
      }
      for (final v in _lowLatencyPool) {
        v.token++;
        v.playing = false;
        v.busy = false;
        unawaited(_safe(() => v.player.stop()));
      }
      final dp = _dronePlayer;
      if (dp != null) unawaited(_safe(() => dp.stop()));
    }
    if (hadDrone) _log({'type': 'drone_stop'});
    if (notify && hadDrone) notifyListeners();
  }

  // ===========================================================================
  // Platform plumbing
  // ===========================================================================

  Future<void> _loadAndPlayWebSample(
    SampleEntry sample,
    double gain,
    double rate,
    double duration,
    double releaseSec,
  ) async {
    final ok = await _prepareSampleEntry(sample);
    if (!ok || _muted) return;
    WebBridge.audioPlayBuffer(
      sample.audioCachePath,
      volume: gain,
      rate: rate,
      durationSec: duration,
      releaseSec: releaseSec,
    );
  }

  void _playProceduralWeb(
    String timbre,
    double freq,
    double synthDuration,
    double gain, {
    double rate = 1.0,
    double? durationSec,
    double releaseSec = 0.04,
  }) {
    final key = _shortWavKey(timbre, freq, synthDuration);
    if (WebBridge.audioPlayBuffer(
      key,
      volume: gain,
      rate: rate,
      durationSec: durationSec ?? 0.0,
      releaseSec: releaseSec,
    )) {
      return;
    }
    unawaited(() async {
      final bytes = await _cachedSynthAsync(timbre, freq, synthDuration);
      final ok = await WebBridge.audioDecodeBytes(key, bytes);
      if (!ok || _muted) return;
      WebBridge.audioPlayBuffer(
        key,
        volume: gain,
        rate: rate,
        durationSec: durationSec ?? 0.0,
        releaseSec: releaseSec,
      );
    }());
  }

  void _playProcedural(String timbre, double freq, double duration, double gain, double delay,
      {Map<String, dynamic>? extra}) {
    _log({
      'type': drumKinds.contains(timbre) ? 'drum' : (timbre == 'click' ? 'click' : 'sfx'),
      'timbre': timbre,
      'freq': freq,
      'duration': duration,
      'volume': gain,
      'delay': delay,
      ...?extra,
    });
    if (!isAvailable) return;
    _later(delay, () {
      if (_muted) return;
      if (_useWebAudio) {
        _playProceduralWeb(timbre, freq, duration, gain, releaseSec: 0.03);
        return;
      }
      if (_isAndroid && _shortProceduralTimbres.contains(timbre)) {
        _playShortProceduralNative(timbre, freq, duration, gain, 0.03);
      } else {
        _playDesktopOrFallbackProcedural(timbre, freq, duration, gain, 0.03);
      }
    });
  }

  void _playShortProceduralNative(
    String timbre,
    double freq,
    double duration,
    double gain,
    double releaseSec, {
    double rate = 1.0,
    double? holdOverrideSec,
  }) {
    final key = _shortWavKey(timbre, freq, duration);
    final holdSec = holdOverrideSec ?? (duration + 0.08);
    final cachedPath = _tempWavPaths[key];
    if (cachedPath != null) {
      _playLowLatency(key, DeviceFileSource(cachedPath, mimeType: 'audio/wav'), gain, rate, holdSec, releaseSec);
      return;
    }
    unawaited(() async {
      final bytes = await _cachedSynthAsync(timbre, freq, duration);
      final path = await _cachedTempWavPathAsync(key, bytes);
      if (_muted) return;
      if (path != null) {
        _playLowLatency(key, DeviceFileSource(path, mimeType: 'audio/wav'), gain, rate, holdSec, releaseSec);
      } else {
        _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, holdSec, releaseSec);
      }
    }());
  }

  void _playDesktopOrFallbackProcedural(
    String timbre,
    double freq,
    double duration,
    double gain,
    double releaseSec,
  ) {
    final qDur = _quantizeDuration(timbre, duration);
    final key = _shortWavKey(timbre, freq, qDur);
    final holdSec = duration + 0.08;
    final cachedPath = _tempWavPaths[key];
    if (cachedPath != null) {
      _playPooled(DeviceFileSource(cachedPath, mimeType: 'audio/wav'), key, gain, 1.0, holdSec, releaseSec);
      return;
    }
    unawaited(() async {
      final bytes = await _cachedSynthAsync(timbre, freq, qDur);
      final path = await _cachedTempWavPathAsync(key, bytes);
      if (_muted) return;
      if (path != null) {
        _playPooled(DeviceFileSource(path, mimeType: 'audio/wav'), key, gain, 1.0, holdSec, releaseSec);
      } else {
        _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, holdSec, releaseSec);
      }
    }());
  }

  double _quantizeDuration(String timbre, double duration) {
    if (drumKinds.contains(timbre) || timbre == 'click') return duration;
    // Bucket to 50 ms increments so desktop/web procedural cache hits consistently.
    final bucketMs = ((math.max(0.05, duration) * 20.0).round() * 50).clamp(50, 4000);
    return bucketMs / 1000.0;
  }

  void _later(double delaySec, void Function() fn) {
    if (delaySec <= 0.001) {
      fn();
      return;
    }
    late final Timer timer;
    timer = Timer(Duration(microseconds: (delaySec * 1e6).round()), () {
      _timers.remove(timer);
      fn();
    });
    _timers.add(timer);
  }

  double _releaseFor(String timbre, double dur) {
    final base = (timbre == 'piano' || timbre == 'guitar' || timbre == 'ukulele') ? 0.13 : 0.095;
    return math.min(base, math.max(0.035, dur * 0.40));
  }

  Future<bool> _configureVoice(_PoolVoice voice) {
    if (voice.configured) return Future<bool>.value(true);
    final existing = voice.configFuture;
    if (existing != null) return existing;
    final f = () async {
      var ok = false;
      await _safe(() async {
        final p = voice.player;
        if (voice.lowLatency) {
          await p.setPlayerMode(PlayerMode.lowLatency);
        }
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setAudioContext(mixAudioContext);
        voice.configured = true;
        ok = true;
      });
      if (!ok) voice.configFuture = null;
      return ok;
    }();
    voice.configFuture = f;
    return f;
  }

  _PoolVoice? _acquireVoice({bool lowLatency = false, String? preferredSourceKey}) {
    if (!_pluginAvailable) return null;
    final list = lowLatency ? _lowLatencyPool : _pool;
    final cap = lowLatency ? lowLatencyPoolSize : poolSize;

    // Prefer an idle voice already bound to the same source (skips setSource IPC).
    if (preferredSourceKey != null) {
      for (final v in list) {
        if (!v.busy && v.lastSourceKey == preferredSourceKey) return v;
      }
    }
    for (final v in list) {
      if (!v.busy) return v;
    }
    try {
      if (list.length < cap) {
        final v = _PoolVoice(AudioPlayer(), lowLatency: lowLatency);
        list.add(v);
        return v;
      }
    } catch (e) {
      _disablePlugin(e);
      return null;
    }
    // Steal the oldest voice round-robin.
    final idx = lowLatency ? (_lowLatencyCursor++ % list.length) : (_poolCursor++ % list.length);
    return list[idx];
  }

  String _shortWavKey(String timbre, double freq, double duration) =>
      'wav:$timbre:${freq.toStringAsFixed(1)}:${duration.toStringAsFixed(3)}';

  Future<String?> _cachedTempWavPathAsync(String key, Uint8List wavBytes) async {
    if (kIsWeb) return null;
    final hit = _tempWavPaths[key];
    if (hit != null) return hit;
    try {
      final tmp = systemTempPath;
      if (tmp.isEmpty) return null;
      final safe = key.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
      final path = '$tmp/mulingo_$safe.wav';
      if (!await fileExistsAsync(path) || await fileLengthAsync(path) != wavBytes.length) {
        if (!await writeFileBytesAsync(path, wavBytes)) return null;
      }
      if (_tempWavPaths.length >= maxSynthCache) {
        _tempWavPaths.remove(_tempWavPaths.keys.first);
      }
      _tempWavPaths[key] = path;
      return path;
    } catch (_) {
      return null;
    }
  }

  void _playLowLatency(
    String sourceKey,
    Source src,
    double gain,
    double rate,
    double holdSec,
    double releaseSec,
  ) {
    final voice = _acquireVoice(lowLatency: true, preferredSourceKey: sourceKey);
    if (voice == null) return;
    final token = ++voice.token;
    final needsStop = voice.busy || voice.playing;
    voice.busy = true;
    voice.playing = true;
    final vol = gain.clamp(0.0, 1.0).toDouble();
    final clampedRate = rate.clamp(soundPoolMinRate, soundPoolMaxRate).toDouble();
    unawaited(_safe(() async {
      await _configureVoice(voice);
      if (voice.token != token) return;
      if (!_pinnedReady.contains(sourceKey)) {
        await _ensureSamplePinned(sourceKey, src);
        if (voice.token != token) return;
      }
      final p = voice.player;
      if (needsStop) {
        await p.stop();
        if (voice.token != token) return;
      }
      if (voice.lastSourceKey != sourceKey) {
        await p.setSource(src);
        voice.lastSourceKey = sourceKey;
        if (voice.token != token) return;
      }
      if ((voice.lastVolume - vol).abs() > 0.002) {
        await p.setVolume(vol);
        voice.lastVolume = vol;
        if (voice.token != token) return;
      }
      if ((voice.lastRate - clampedRate).abs() > 0.0005) {
        await p.setPlaybackRate(clampedRate);
        voice.lastRate = clampedRate;
        if (voice.token != token) return;
      }
      await p.resume();
    }));
    _scheduleNoteOff(voice, token, vol, holdSec, releaseSec);
  }

  void _playPooled(
    Source src,
    String? sourceKey,
    double gain,
    double rate,
    double holdSec,
    double releaseSec,
  ) {
    final voice = _acquireVoice(lowLatency: false, preferredSourceKey: sourceKey);
    if (voice == null) return;
    final token = ++voice.token;
    voice.busy = true;
    final vol = gain.clamp(0.0, 1.0).toDouble();
    unawaited(_safe(() async {
      await _configureVoice(voice);
      if (voice.token != token) return;
      final p = voice.player;
      await p.stop();
      if (voice.token != token) return;
      if (sourceKey == null || voice.lastSourceKey != sourceKey) {
        await p.setSource(src);
        voice.lastSourceKey = sourceKey;
        if (voice.token != token) return;
      }
      if ((voice.lastVolume - vol).abs() > 0.002) {
        await p.setVolume(vol);
        voice.lastVolume = vol;
        if (voice.token != token) return;
      }
      if ((voice.lastRate - rate).abs() > 0.0005) {
        await p.setPlaybackRate(rate);
        voice.lastRate = rate;
        if (voice.token != token) return;
      }
      await p.resume();
    }));
    _scheduleNoteOff(voice, token, vol, holdSec, releaseSec);
  }

  void _scheduleNoteOff(_PoolVoice voice, int token, double vol, double holdSec, double releaseSec) {
    _later(math.max(0.04, holdSec), () {
      if (voice.token != token) return;
      final fadeVol = vol * 0.35;
      voice.lastVolume = fadeVol;
      unawaited(_safe(() => voice.player.setVolume(fadeVol)));
      _later(releaseSec, () {
        if (voice.token != token) return;
        unawaited(_safe(() async {
          await voice.player.stop();
          if (voice.token == token) {
            voice.playing = false;
            voice.busy = false;
          }
        }));
      });
    });
  }

  Future<Uint8List> _cachedSynthAsync(String timbre, double freq, double duration) async {
    final key = '$timbre:${freq.toStringAsFixed(2)}:${duration.toStringAsFixed(3)}';
    final hit = _synthCache[key];
    if (hit != null) return hit;
    final bytes = (kIsWeb || duration <= 0.18)
        ? generateWavBytes(synthesizeTimbre(timbre, freq, duration))
        : await compute(_synthesizeProceduralWavIsolate, <dynamic>[timbre, freq, duration]);
    if (_synthCache.length >= maxSynthCache) _synthCache.remove(_synthCache.keys.first);
    _synthCache[key] = bytes;
    return bytes;
  }

  Future<void> _safe(Future<void> Function() fn) async {
    if (!isAvailable) return;
    try {
      await fn();
    } catch (e) {
      if (e is MissingPluginException || e is UnimplementedError) _disablePlugin(e);
    }
  }

  void _disablePlugin(Object e) {
    if (!_pluginAvailable) return;
    _pluginAvailable = false;
    debugPrint('AudioEngine: audio plugin unavailable ($e) — continuing silently.');
  }

  @override
  void dispose() {
    unawaited(_trackPosSub?.cancel());
    unawaited(_trackCompleteSub?.cancel());
    stopAll(notify: false);
    if (_useWebAudio) WebBridge.audioDispose();
    super.dispose();
  }

  // ===========================================================================
  // Pure-Dart procedural PCM synthesis (delegated to AudioTrackRenderer)
  // ===========================================================================

  /// Wraps mono float samples (-1..1) into a 16-bit PCM RIFF/WAVE file.
  static Uint8List generateWavBytes(List<double> samples, {int sampleRate = synthSampleRate}) =>
      AudioTrackRenderer.encodeWav16(samples, sampleRate: sampleRate);

  /// Renders one procedural synth voice to mono float samples in `[-1, 1]`.
  static Float64List synthesizeTimbre(String timbre, double freq, double duration,
          {int sampleRate = synthSampleRate, int seed = 7}) =>
      AudioTrackRenderer.synthesizeTimbre(timbre, freq, duration,
          sampleRate: sampleRate, seed: seed);

  /// Seamlessly loopable (~3.3 s) warm drone buffer.
  static Float64List synthesizeDroneLoop(int midi, {int sampleRate = synthSampleRate}) =>
      AudioTrackRenderer.synthesizeDroneLoop(midi, sampleRate: sampleRate);
}

class _PoolVoice {
  _PoolVoice(this.player, {this.lowLatency = false});
  final AudioPlayer player;
  final bool lowLatency;
  bool configured = false;
  Future<bool>? configFuture;
  bool busy = false;
  bool playing = false;
  int token = 0;
  String? lastSourceKey;
  double lastRate = 1.0;
  double lastVolume = -1.0;
}
