import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException, rootBundle;

import '../core/music_theory.dart';

/// One multisampled OGG root note from `assets/audio/samples/manifest.json`.
class SampleEntry {
  const SampleEntry(this.midi, this.assetPath);

  /// Root MIDI pitch of the recording.
  final int midi;

  /// Flutter asset key, e.g. `assets/audio/samples/piano/piano_60.ogg`.
  final String assetPath;

  /// Path relative to the audioplayers `assets/` cache prefix (for [AssetSource]).
  String get audioCachePath => assetPath.startsWith('assets/') ? assetPath.substring(7) : assetPath;
}

/// Hybrid multisampled + procedural audio engine.
///
///  1. Pitched OGG multisamples (9 instruments) played through a pooled set of
///     `audioplayers` [AudioPlayer]s with `setPlaybackRate(2^(semis/12))` repitching.
///  2. A pure-Dart procedural PCM WAV generator ([generateWavBytes] + [synthesizeTimbre])
///     for drums (`kick`, `snare`, `hihat`, `clap`), metronome clicks, marimba SFX, pop bass,
///     the warm Tonic Intonation Drone, and any timbre without bundled samples.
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
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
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
  static const int synthSampleRate = 22050;
  static const int maxEventLog = 256;
  static const int maxSynthCache = 96;
  static const double droneFadeInSec = 0.45;
  static const double droneFadeOutSec = 0.32;

  static const Set<String> drumKinds = {'kick', 'snare', 'hihat', 'clap'};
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
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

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

  /// Optional test hook invoked by [preparePlayback] to test async loading UI & cancellation.
  @visibleForTesting
  static Future<void> Function()? testPrepareHook;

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

  // --- Platform voices ---
  bool _pluginAvailable = true;
  final List<_PoolVoice> _pool = [];
  int _poolCursor = 0;
  final List<_PoolVoice> _lowLatencyPool = [];
  int _lowLatencyCursor = 0;
  final Map<String, AudioPlayer> _pinnedSamples = {};
  final Map<String, Future<void>> _pinFutures = {};
  final Set<String> _pinnedReady = {};
  final Set<String> _preparedTimbres = {};
  bool _preparedDrums = false;
  bool _preparedClick = false;
  bool _preparedBass = false;
  bool _voicesWarmed = false;
  final Map<String, String> _tempWavPaths = {};
  final Set<Timer> _timers = {};
  final Map<String, Uint8List> _synthCache = {};

  /// Clears preparation tracking flags (for widget/unit tests verifying loading UI).
  @visibleForTesting
  void resetPreparedCacheForTest() {
    _preparedTimbres.clear();
    _preparedDrums = false;
    _preparedClick = false;
    _preparedBass = false;
    _voicesWarmed = false;
  }

  bool get isAvailable => !testMode && _pluginAvailable;

  // --- Drone ---
  bool _droneActive = false;
  int _droneMidi = -1;
  double _droneVolume = 0.24;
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
    unawaited(_safe(() => AudioPlayer.global.setAudioContext(mixAudioContext)));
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

  /// Pre-decodes a timbre's OGG root samples into Android's native SoundPool
  /// RAM so even the first note or chord plays with < 5 ms latency and zero
  /// race conditions when multiple chord notes share one root sample.
  void preloadTimbre(String timbre) {
    if (!isAvailable) return;
    unawaited(preparePlayback(timbres: [timbre]));
  }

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
  Future<void> preparePlayback({
    Iterable<String> timbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
  }) async {
    final cleanTimbres = <String>{
      for (final raw in timbres)
        if (raw.trim().isNotEmpty) raw.trim(),
    };
    if (isPlaybackPrepared(
      timbres: cleanTimbres,
      includeDrums: includeDrums,
      includeClick: includeClick,
      includeBass: includeBass,
    )) {
      return;
    }
    if (testMode) {
      final hook = testPrepareHook;
      if (hook != null) await hook();
      _preparedTimbres.addAll(cleanTimbres);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      return;
    }

    await init();
    if (!isAvailable) {
      _preparedTimbres.addAll(cleanTimbres);
      if (includeDrums) _preparedDrums = true;
      if (includeClick) _preparedClick = true;
      if (includeBass) _preparedBass = true;
      _voicesWarmed = true;
      return;
    }

    final tasks = <Future<void>>[];

    // 1. Pre-warm & configure playback voice pool so chords never stall on IPC setup.
    if (!_voicesWarmed) {
      if (_isAndroid) {
        _ensureLowLatencyPoolCount(lowLatencyPrewarmVoices);
        for (final v in _lowLatencyPool) {
          tasks.add(_configureVoice(v));
        }
      } else {
        _ensureMediaPoolCount(desktopPrewarmVoices);
        for (final v in _pool) {
          tasks.add(_configureVoice(v));
        }
      }
    }

    // 2. Pre-decode / cache all OGG multisamples for each requested timbre (plus Otamatone synth roots).
    for (final t in cleanTimbres) {
      if (_preparedTimbres.contains(t)) continue;
      if (t == 'otamatone' || t == 'otamatone_wah') {
        for (final variant in const ['otamatone', 'otamatone_wah']) {
          for (final root in otamatoneRootMidis) {
            tasks.add(_prepareProceduralVoice(variant, MusicTheory.midiToFreq(root), _otamatoneRootDurationSec));
          }
        }
        continue;
      }
      final entries = _sampleBank[t];
      if (entries == null || entries.isEmpty) {
        _preparedTimbres.add(t);
        continue;
      }
      for (final entry in entries) {
        if (_isAndroid) {
          tasks.add(_ensureSamplePinned(entry.audioCachePath, AssetSource(entry.audioCachePath)));
        } else {
          tasks.add(_safe(() async {
            await AudioCache.instance.load(entry.audioCachePath);
          }));
        }
      }
    }

    // 3. Pre-synthesize & pin backing drums.
    if (includeDrums && !_preparedDrums) {
      const drumSpecs = <(String, double, double)>[
        ('kick', 120.0, 0.16),
        ('snare', 210.0, 0.14),
        ('hihat', 7000.0, 0.05),
        ('clap', 1200.0, 0.16),
      ];
      for (final spec in drumSpecs) {
        tasks.add(_prepareProceduralVoice(spec.$1, spec.$2, spec.$3));
      }
    }

    // 4. Pre-synthesize & pin accented + regular metronome clicks.
    if (includeClick && !_preparedClick) {
      tasks.add(_prepareProceduralVoice('click', 1350.0, 0.055));
      tasks.add(_prepareProceduralVoice('click', 880.0, 0.055));
    }

    // 5. Pre-synthesize & pin the 3 canonical bass roots (C2, G2, D3).
    if (includeBass && !_preparedBass) {
      for (final root in bassRootMidis) {
        tasks.add(_prepareProceduralVoice('bass', MusicTheory.midiToFreq(root), _bassRootDurationSec));
      }
    }

    if (tasks.isNotEmpty) {
      try {
        await Future.wait(tasks).timeout(const Duration(seconds: 6));
      } catch (e) {
        debugPrint('AudioEngine.preparePlayback timed out or failed: $e');
      }
    }
    _voicesWarmed = true;
    _preparedTimbres.addAll(cleanTimbres);
    if (includeDrums) _preparedDrums = true;
    if (includeClick) _preparedClick = true;
    if (includeBass) _preparedBass = true;
  }

  Future<void> _prepareProceduralVoice(String timbre, double freq, double duration) async {
    final bytes = _cachedSynth(timbre, freq, duration);
    if (!_isAndroid || !_shortProceduralTimbres.contains(timbre)) return;
    final key = _shortWavKey(timbre, freq, duration);
    final path = _cachedTempWavPath(key, bytes);
    if (path != null) {
      await _ensureSamplePinned(key, DeviceFileSource(path, mimeType: 'audio/wav'));
    }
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

  Future<void> _ensureSamplePinned(String key, Source src) {
    if (_pinnedReady.contains(key)) return Future<void>.value();
    final existing = _pinFutures[key];
    if (existing != null) return existing;
    final future = _safe(() async {
      final p = _pinnedSamples[key] ??= AudioPlayer();
      await p.setPlayerMode(PlayerMode.lowLatency);
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(mixAudioContext);
      await p.setSource(src);
      _pinnedReady.add(key);
    });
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

  static String channelForTimbre(String timbre) {
    if (timbre == 'bass' || drumKinds.contains(timbre)) return 'music';
    if (timbre == 'click' || timbre == 'sfx' || timbre == 'marimba') return 'sfx';
    return 'guide';
  }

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
  // Public playback API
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
      if (sample != null && (!_isAndroid || canSoundPoolRepitch(rate))) {
        final src = AssetSource(sample.audioCachePath);
        if (_isAndroid) {
          _playLowLatency(sample.audioCachePath, src, gain, rate, duration, _releaseFor(timbre, duration));
        } else {
          _playPooled(src, sample.audioCachePath, gain, rate, duration, _releaseFor(timbre, duration));
        }
      } else if (_isAndroid && (timbre == 'otamatone' || timbre == 'otamatone_wah')) {
        final root = nearestOtamatoneRoot(midi);
        final otaRate = playbackRateFor(midi, root);
        final rootFreq = MusicTheory.midiToFreq(root);
        if (canSoundPoolRepitch(otaRate)) {
          final bytes = _cachedSynth(timbre, rootFreq, _otamatoneRootDurationSec);
          _playShortProceduralAndroid(
            timbre,
            rootFreq,
            _otamatoneRootDurationSec,
            bytes,
            gain,
            0.045,
            rate: otaRate,
            holdOverrideSec: duration,
          );
        } else {
          final bytes = _cachedSynth(timbre, MusicTheory.midiToFreq(midi), duration);
          _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, duration + 0.08, 0.05);
        }
      } else if (_isAndroid && timbre == 'bass') {
        final root = nearestBassRoot(midi);
        final bassRate = playbackRateFor(midi, root);
        final rootFreq = MusicTheory.midiToFreq(root);
        if (canSoundPoolRepitch(bassRate)) {
          final bytes = _cachedSynth('bass', rootFreq, _bassRootDurationSec);
          _playShortProceduralAndroid(
            'bass',
            rootFreq,
            _bassRootDurationSec,
            bytes,
            gain,
            0.05,
            rate: bassRate,
            holdOverrideSec: duration,
          );
        } else {
          final bytes = _cachedSynth(timbre, MusicTheory.midiToFreq(midi), duration);
          _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, duration + 0.08, 0.05);
        }
      } else {
        final bytes = _cachedSynth(timbre, MusicTheory.midiToFreq(midi), duration);
        if (_isAndroid && _shortProceduralTimbres.contains(timbre)) {
          _playShortProceduralAndroid(timbre, MusicTheory.midiToFreq(midi), duration, bytes, gain, 0.05);
        } else {
          _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, duration + 0.08, 0.05);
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
  // Warm Tonic Intonation Drone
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
    unawaited(_safe(() async {
      final player = _dronePlayer ??= AudioPlayer();
      await player.setAudioContext(mixAudioContext);
      await player.stop();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(0.0);
      await player.setSource(BytesSource(generateWavBytes(synthesizeDroneLoop(midi)), mimeType: 'audio/wav'));
      await player.resume();
      _fadeDrone(from: 0.0, to: _droneVolume * _guideVolume, seconds: droneFadeInSec);
    }));
  }

  /// Fades the drone out smoothly (click-free).
  void stopDrone() {
    if (!_droneActive) return;
    _droneActive = false;
    _droneMidi = -1;
    _log({'type': 'drone_stop'});
    notifyListeners();
    if (!isAvailable || _dronePlayer == null) return;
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
    final p = _dronePlayer;
    if (p != null) unawaited(_safe(() => p.setVolume(v.clamp(0.0, 1.0).toDouble())));
  }

  /// Stops every voice, pending scheduled note, and the drone immediately.
  void stopAll({bool notify = true}) {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    final hadDrone = _droneActive;
    _droneActive = false;
    _droneMidi = -1;
    _droneFadeTimer?.cancel();
    if (isAvailable) {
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
      final bytes = _cachedSynth(timbre, freq, duration);
      if (_isAndroid && _shortProceduralTimbres.contains(timbre)) {
        _playShortProceduralAndroid(timbre, freq, duration, bytes, gain, 0.03);
      } else {
        _playPooled(BytesSource(bytes, mimeType: 'audio/wav'), null, gain, 1.0, duration + 0.08, 0.03);
      }
    });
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

  Future<void> _configureVoice(_PoolVoice voice) {
    if (voice.configured) return Future<void>.value();
    final existing = voice.configFuture;
    if (existing != null) return existing;
    final f = _safe(() async {
      final p = voice.player;
      if (voice.lowLatency) {
        await p.setPlayerMode(PlayerMode.lowLatency);
      }
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(mixAudioContext);
      voice.configured = true;
    });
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

  void _playShortProceduralAndroid(
    String timbre,
    double freq,
    double duration,
    Uint8List wavBytes,
    double gain,
    double releaseSec, {
    double rate = 1.0,
    double? holdOverrideSec,
  }) {
    final key = _shortWavKey(timbre, freq, duration);
    final path = _cachedTempWavPath(key, wavBytes);
    final holdSec = holdOverrideSec ?? (duration + 0.08);
    if (path != null) {
      _playLowLatency(key, DeviceFileSource(path, mimeType: 'audio/wav'), gain, rate, holdSec, releaseSec);
    } else {
      _playPooled(BytesSource(wavBytes, mimeType: 'audio/wav'), null, gain, 1.0, holdSec, releaseSec);
    }
  }

  String? _cachedTempWavPath(String key, Uint8List wavBytes) {
    final hit = _tempWavPaths[key];
    if (hit != null) return hit;
    try {
      final safe = key.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
      final file = File('${Directory.systemTemp.path}/mulingo_$safe.wav');
      if (!file.existsSync() || file.lengthSync() != wavBytes.length) {
        file.writeAsBytesSync(wavBytes, flush: true);
      }
      if (_tempWavPaths.length >= maxSynthCache) {
        _tempWavPaths.remove(_tempWavPaths.keys.first);
      }
      _tempWavPaths[key] = file.path;
      return file.path;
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
      // Ensure the sample is loaded & pinned in SoundPool before binding this
      // voice so concurrent chord notes never race on an unloaded soundId.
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
      // Always update rate when it differs from the voice's previous note (even back to 1.0).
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
    // Note-off: gentle 2-step release fade, then stop and free the voice once stopped.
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

  Uint8List _cachedSynth(String timbre, double freq, double duration) {
    final key = '$timbre:${freq.toStringAsFixed(2)}:${duration.toStringAsFixed(3)}';
    final hit = _synthCache[key];
    if (hit != null) return hit;
    final bytes = generateWavBytes(synthesizeTimbre(timbre, freq, duration));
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

  // ===========================================================================
  // Pure-Dart procedural PCM synthesis
  // ===========================================================================

  /// Wraps mono float samples (-1..1) into a 16-bit PCM RIFF/WAVE file.
  static Uint8List generateWavBytes(List<double> samples, {int sampleRate = synthSampleRate}) {
    final dataLen = samples.length * 2;
    final bytes = Uint8List(44 + dataLen);
    final bd = ByteData.sublistView(bytes);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes[offset + i] = s.codeUnitAt(i);
      }
    }

    ascii(0, 'RIFF');
    bd.setUint32(4, 36 + dataLen, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little); // PCM fmt chunk size
    bd.setUint16(20, 1, Endian.little); // PCM format
    bd.setUint16(22, 1, Endian.little); // mono
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    bd.setUint16(32, 2, Endian.little); // block align
    bd.setUint16(34, 16, Endian.little); // bits per sample
    ascii(36, 'data');
    bd.setUint32(40, dataLen, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i].clamp(-1.0, 1.0);
      bd.setInt16(44 + i * 2, (s * 32767.0).round(), Endian.little);
    }
    return bytes;
  }

  static double _tanh(double x) {
    if (x > 9.0) return 1.0;
    if (x < -9.0) return -1.0;
    final e = math.exp(2.0 * x);
    return (e - 1.0) / (e + 1.0);
  }

  /// Renders one procedural synth voice to mono float samples in `[-1, 1]`.
  /// Timbres: `marimba`, `bass`, `kick`, `snare`, `hihat`, `clap`, `click`, else a warm
  /// additive keyboard tone (fallback for instruments without samples).
  static Float64List synthesizeTimbre(String timbre, double freq, double duration,
      {int sampleRate = synthSampleRate, int seed = 7}) {
    final dur = math.max(0.03, duration);
    final n = math.max(1, (dur * sampleRate).round());
    final out = Float64List(n);
    final rng = math.Random(seed);
    final dt = 1.0 / sampleRate;
    const twoPi = 2.0 * math.pi;
    var phase = 0.0;
    for (var i = 0; i < n; i++) {
      final age = i * dt;
      double s;
      switch (timbre) {
        case 'marimba':
          final env = math.min(1.0, age / 0.004) * math.exp(-age * 8.5);
          s = (math.sin(phase) * 0.8 + math.sin(phase * 4.0) * 0.22 * math.exp(-age * 18.0)) * env;
          phase += twoPi * freq * dt;
        case 'bass':
          final rel = age > dur - 0.06 ? math.max(0.0, (dur - age) / 0.06) : 1.0;
          final env = math.min(1.0, age / 0.012) * (0.35 + 0.65 * math.exp(-age * 2.2)) * rel;
          s = (math.sin(phase) * 0.78 + math.sin(phase * 2.0) * 0.22 * math.exp(-age * 3.0)) * env * 0.95;
          phase += twoPi * freq * dt;
        case 'kick':
          final drop = 48.0 + 95.0 * math.exp(-age * 28.0);
          s = math.sin(phase) * math.exp(-age * 18.0) * 1.15;
          phase += twoPi * drop * dt;
        case 'snare':
          final noise = rng.nextDouble() * 2.0 - 1.0;
          s = math.sin(phase) * 0.45 * math.exp(-age * 26.0) + noise * 0.65 * math.exp(-age * 20.0);
          phase += twoPi * freq * dt;
        case 'hihat':
          final noise = rng.nextDouble() * 2.0 - 1.0;
          s = (noise * 0.72 + math.sin(phase) * 0.28) * math.exp(-age * 68.0) * 0.65;
          phase += twoPi * 6200.0 * dt;
        case 'clap':
          // Three quick noise bursts (hand-clap flam) + a short room tail.
          final noise = rng.nextDouble() * 2.0 - 1.0;
          var env = 0.0;
          for (final onset in const [0.0, 0.011, 0.023]) {
            if (age >= onset) env = math.max(env, math.exp(-(age - onset) * 140.0));
          }
          env = math.max(env, 0.35 * math.exp(-age * 22.0));
          s = noise * env * 0.85;
        case 'click':
          s = (math.sin(phase) * 0.75 + math.sin(phase * 2.7) * 0.25) * math.exp(-age * 55.0);
          phase += twoPi * freq * dt;
        case 'otamatone':
        case 'otamatone_wah':
          // Iconic reedy Otamatone buzzer with playful vibrato + mouth-opening "wah" formant sweep!
          final wah = timbre == 'otamatone_wah';
          final rel = age > dur - 0.045 ? math.max(0.0, (dur - age) / 0.045) : 1.0;
          final env = math.min(1.0, age / 0.018) * (0.78 + 0.22 * math.exp(-age * 2.0)) * rel;
          final vib = 1.0 + (wah ? 0.016 : 0.010) * math.sin(twoPi * 5.8 * age);
          // Mouth-open swell boosts upper nasal harmonics (2nd-5th) like squeezing the silicon cheeks.
          final mouth = wah
              ? (0.55 + 0.45 * math.sin(math.min(1.0, age / 0.14) * math.pi * 0.5))
              : (0.28 + 0.24 * math.sin(math.min(1.0, age / 0.16) * math.pi * 0.5));
          final buzz = math.sin(phase) * 0.52 +
              math.sin(phase * 2.0) * (0.28 + 0.18 * mouth) +
              math.sin(phase * 3.0) * (0.18 + 0.22 * mouth) +
              math.sin(phase * 4.0) * (0.09 + 0.16 * mouth) +
              math.sin(phase * 5.0) * (0.05 + 0.11 * mouth);
          s = buzz * env * 0.88;
          phase += twoPi * freq * vib * dt;
        default:
          final rel = age > dur - 0.06 ? math.max(0.0, (dur - age) / 0.06) : 1.0;
          final env = math.min(1.0, age / 0.005) * (0.25 + 0.75 * math.exp(-age * 3.2)) * rel;
          s = (math.sin(phase) * 0.7 +
                  math.sin(phase * 2.0) * 0.2 * math.exp(-age * 4.0) +
                  math.sin(phase * 3.0) * 0.08 * math.exp(-age * 6.0)) *
              env;
          phase += twoPi * freq * dt;
      }
      if (phase > twoPi * 64.0) phase -= twoPi * 64.0;
      out[i] = _tanh(s * 1.1) * 0.9;
    }
    // 2 ms anti-click fade at the very end.
    final fade = math.min(n, (0.002 * sampleRate).round());
    for (var i = 0; i < fade; i++) {
      out[n - 1 - i] *= i / fade;
    }
    return out;
  }

  /// Seamlessly loopable (~3.3 s) warm drone buffer: mellow root + soft perfect fifth with a
  /// slow breathing shimmer, using whole-cycle lengths so the loop point is click-free.
  static Float64List synthesizeDroneLoop(int midi, {int sampleRate = synthSampleRate}) {
    final freq = MusicTheory.midiToFreq(midi);
    var rootCycles = (freq * 10.0 / 3.0).round();
    if (rootCycles.isOdd) rootCycles++;
    rootCycles = math.max(2, rootCycles);
    final n = (rootCycles / freq * sampleRate).round();
    final fAdj = rootCycles * sampleRate / n; // exact whole cycles within n samples
    final out = Float64List(n);
    const twoPi = 2.0 * math.pi;
    for (var i = 0; i < n; i++) {
      final p = twoPi * fAdj * i / sampleRate;
      final shimmer = 1.0 + 0.06 * math.sin(twoPi * i / n);
      final root = math.sin(p) * 0.62 + math.sin(p * 2.0) * 0.17 + math.sin(p * 3.0) * 0.06;
      final fifth = math.sin(p * 1.5) * 0.20 + math.sin(p * 3.0) * 0.04;
      out[i] = (root + fifth) * shimmer * 0.82;
    }
    return out;
  }
}

class _PoolVoice {
  _PoolVoice(this.player, {this.lowLatency = false});
  final AudioPlayer player;
  final bool lowLatency;
  bool configured = false;
  Future<void>? configFuture;
  bool busy = false;
  bool playing = false;
  int token = 0;
  String? lastSourceKey;
  double lastRate = 1.0;
  double lastVolume = -1.0;
}
