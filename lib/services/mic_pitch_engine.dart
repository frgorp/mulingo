import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/yin_detector.dart';
import 'dsp_worker.dart';

/// Real-time microphone pitch detection and acoustic feature extraction engine.
///
/// - Real devices: `permission_handler` + `record` (`AudioRecorder.startStream`, PCM16 mono
///   44.1 kHz). Chunks fill a 2048-sample ring buffer; every ~50 ms the latest frame is
///   handed to a persistent background [Isolate] running [YinDetector] + [AcousticCoach],
///   so the UI thread spends ~0 ms on DSP. Busy-worker frames are dropped (never queued).
/// - Tests / headless / quiet rooms: [processPcmSamples] (synchronous DSP),
///   [injectSimulatedPitch], [injectSimulatedAcoustic], and [injectSilence].
/// - [suppressForMs] is the self-listening guard: while a prompt note plays through the
///   speaker, detected frames are published as silent (`suppressed: true`).
class MicPitchEngine extends ChangeNotifier {
  MicPitchEngine._() {
    latestPitch = ValueNotifier<Map<String, dynamic>>(emptyInfo(false));
  }

  static final MicPitchEngine instance = MicPitchEngine._();

  /// When true (auto-detected under `flutter test`), no microphone/plugin is touched.
  static bool testMode = _detectTestMode();

  static bool _detectTestMode() {
    if (kIsWeb) return false;
    return platformEnvironment.containsKey('FLUTTER_TEST');
  }

  static const int bufferSize = 2048;
  static const int micSampleRate = 44100;
  static const double analysisInterval = 0.05; // ~20 updates/sec
  static const int acousticHistoryMax = 6;
  static const double acousticMinRms = AcousticCoach.silenceRmsGate;

  // --- Public state ---
  late final ValueNotifier<Map<String, dynamic>> latestPitch;
  final StreamController<Map<String, dynamic>> _pitchController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get pitchStream => _pitchController.stream;

  bool _listening = false;
  bool get isListening => _listening;

  bool _starting = false;
  bool get isStarting => _starting;

  String _currentInstrument = MusicTheory.instrumentPiano;
  String get currentInstrument => _currentInstrument;
  set currentInstrument(String id) {
    if (id.isEmpty || id == _currentInstrument) return;
    _currentInstrument = id;
    notifyListeners();
  }

  bool _micAvailable = false;
  bool get isMicAvailable => _micAvailable;

  String _lastError = '';
  String get lastError => _lastError;

  // --- Optional test hooks (null in production) ---
  @visibleForTesting
  Future<bool> Function()? testPermissionCheck;

  @visibleForTesting
  Future<Stream<Uint8List>> Function(RecordConfig config)? testStreamFactory;

  @visibleForTesting
  Future<void> Function()? testStopHook;

  // --- Self-listening suppression ---
  final Stopwatch _clock = Stopwatch()..start();
  int _suppressUntilMs = 0;

  bool get isSuppressed => _clock.elapsedMilliseconds < _suppressUntilMs;

  /// Remaining self-listening suppression duration in milliseconds (0 when active).
  int get suppressionRemainingMs => math.max(0, _suppressUntilMs - _clock.elapsedMilliseconds);

  /// Immediately clears any active self-listening suppression.
  void clearSuppression() => suppressForMs(0);

  /// Treats incoming detections as silence for the next [ms] milliseconds (0 clears).
  void suppressForMs(int ms) {
    if (ms <= 0) {
      final was = _suppressUntilMs > 0;
      _suppressUntilMs = 0;
      if (was) notifyListeners();
      return;
    }
    final until = _clock.elapsedMilliseconds + ms;
    if (until > _suppressUntilMs) _suppressUntilMs = until;
    notifyListeners();
  }

  // --- Smoothing / history ---
  final List<double> _medianHistory = [];
  final List<Map<String, dynamic>> _acousticHistory = [];

  // --- Real mic plumbing (serialized start/stop lifecycle) ---
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _micSub;
  bool _hardwareOpen = false;
  Future<void>? _pendingOp;
  final Float64List _ring = Float64List(bufferSize);
  int _ringWrite = 0;
  int _ringFilled = 0;
  int _samplesSinceAnalysis = 0;
  int _oddByte = -1;
  int _listenGen = 0;

  Future<T> _enqueue<T>(Future<T> Function() op) {
    final prev = _pendingOp;
    final completer = Completer<T>();
    late final Future<void> next;
    Future<void> run() async {
      try {
        completer.complete(await op());
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        if (identical(_pendingOp, next)) _pendingOp = null;
      }
    }

    next = prev == null ? run() : prev.then((_) => run());
    _pendingOp = next;
    return completer.future;
  }

  bool get _hasTestHooks =>
      testPermissionCheck != null || testStreamFactory != null || testStopHook != null;

  static String _friendlyError(Object e) {
    final raw = '$e';
    final lower = raw.toLowerCase();
    if (lower.contains('notallowed') || lower.contains('permission') || lower.contains('denied')) {
      return 'Microphone permission denied — tap Enable Mic to allow access.';
    }
    if (lower.contains('notfound') || lower.contains('no audio') || lower.contains('device')) {
      return 'No microphone detected — check your mic connection or use Quiet Room.';
    }
    return 'Microphone unavailable — tap Retry Mic or use Quiet Room.';
  }

  // --- Background isolate worker (synchronous fallback on web) ---
  late final DspWorker _dspWorker = DspWorker(
    analyzeSync: analyzeDsp,
    onFrameResult: _onWorkerResult,
  );

  bool get isWorkerRunning => _dspWorker.isRunning;

  // ===========================================================================
  // Listening lifecycle
  // ===========================================================================

  /// Builds the PCM stream recorder configuration.
  ///
  /// Explicitly sets `androidConfig.manageBluetooth = false` so starting the
  /// mic never forces Bluetooth headsets out of high-quality A2DP stereo into
  /// laggy 8 kHz mono HFP/SCO telephony mode.
  static RecordConfig buildRecordConfig() => const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: micSampleRate,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
        androidConfig: AndroidRecordConfig(
          manageBluetooth: false,
          audioSource: AndroidAudioSource.mic,
          audioManagerMode: AudioManagerMode.modeNormal,
        ),
      );

  /// Starts listening (requests mic permission on real devices). Returns true when a real
  /// microphone stream is running (false in test/headless mode — simulation still works).
  ///
  /// Serializes all hardware `stop` / `startStream` calls on [_opChain] so an earlier
  /// `unawaited(stopListening())` can never asynchronously kill a newly opened stream,
  /// and resets `_listening = false` on permission denial or stream errors so retries
  /// always work cleanly.
  Future<bool> startListening({String instrumentId = ''}) async {
    final instChanged = instrumentId.isNotEmpty && instrumentId != _currentInstrument;
    if (instrumentId.isNotEmpty) _currentInstrument = instrumentId;

    // Already actively streaming on real hardware (or active in headless testMode).
    if (_listening && (_micAvailable || (testMode && !_hasTestHooks))) {
      if (instChanged) notifyListeners();
      return _micAvailable;
    }
    // Already starting in-flight: wait for that attempt rather than opening twice.
    if (_listening && _starting) {
      if (instChanged) notifyListeners();
      await _pendingOp;
      return _micAvailable;
    }

    _listening = true;
    _lastError = '';
    final gen = ++_listenGen;
    _resetBuffers();

    if (testMode && !_hasTestHooks) {
      _starting = false;
      _publish(emptyInfo(true), force: true);
      notifyListeners();
      return false;
    }

    _starting = true;
    _publish(emptyInfo(true), force: true);
    notifyListeners();

    return _enqueue<bool>(() async {
      if (gen != _listenGen || !_listening) {
        if (gen == _listenGen) {
          _starting = false;
          notifyListeners();
        }
        return false;
      }
      try {
        final granted = testPermissionCheck != null
            ? await testPermissionCheck!()
            : await _ensurePermission();
        if (gen != _listenGen || !_listening) {
          if (gen == _listenGen) {
            _starting = false;
            notifyListeners();
          }
          return false;
        }
        if (!granted) {
          _lastError = 'Microphone permission denied — tap Enable Mic to allow access.';
          _listening = false;
          _starting = false;
          _micAvailable = false;
          _publish(emptyInfo(false), force: true);
          notifyListeners();
          return false;
        }

        // Ensure any leftover hardware subscription is cleaned up before opening.
        if (_hardwareOpen || _micSub != null) {
          await _stopHardwareOnly();
        }
        if (gen != _listenGen || !_listening) {
          if (gen == _listenGen) {
            _starting = false;
            notifyListeners();
          }
          return false;
        }

        final Stream<Uint8List> stream;
        if (testStreamFactory != null) {
          stream = await testStreamFactory!(buildRecordConfig());
        } else {
          final recorder = _recorder ??= AudioRecorder();
          stream = await recorder.startStream(buildRecordConfig());
        }
        _hardwareOpen = true;

        if (gen != _listenGen || !_listening) {
          await _stopHardwareOnly();
          if (gen == _listenGen) {
            _starting = false;
            notifyListeners();
          }
          return false;
        }

        _micSub = stream.listen(
          (chunk) {
            if (gen == _listenGen && _listening) _onPcmChunk(chunk);
          },
          onError: (Object e) {
            if (gen != _listenGen) return;
            _lastError = _friendlyError(e);
            _listening = false;
            _starting = false;
            _micAvailable = false;
            _hardwareOpen = false;
            _micSub = null;
            _publish(emptyInfo(false), force: true);
            notifyListeners();
          },
          onDone: () {
            if (gen != _listenGen || !_listening) return;
            _lastError = 'Microphone stream ended — tap Retry Mic to resume.';
            _listening = false;
            _starting = false;
            _micAvailable = false;
            _hardwareOpen = false;
            _micSub = null;
            _publish(emptyInfo(false), force: true);
            notifyListeners();
          },
        );
        _starting = false;
        _micAvailable = true;
        _lastError = '';
        if (!kIsWeb && !testMode) unawaited(_dspWorker.ensureStarted());
        notifyListeners();
        return true;
      } catch (e) {
        if (gen == _listenGen) {
          _lastError = _friendlyError(e);
          _listening = false;
          _starting = false;
          _micAvailable = false;
          _publish(emptyInfo(false), force: true);
          notifyListeners();
        }
        debugPrint('MicPitchEngine: microphone unavailable ($e) — tap/simulated input still works.');
        return false;
      }
    });
  }

  Future<void> _stopHardwareOnly() async {
    final wasOpen = _hardwareOpen;
    _hardwareOpen = false;
    final sub = _micSub;
    _micSub = null;
    if (sub != null) {
      try {
        await sub.cancel();
      } catch (_) {}
    }
    if (!wasOpen) return;
    if (testStopHook != null) {
      try {
        await testStopHook!();
      } catch (_) {}
      return;
    }
    final rec = _recorder;
    if (rec != null && !testMode) {
      try {
        await rec.stop();
      } catch (_) {}
    }
  }

  Future<bool> _ensurePermission() async {
    try {
      final status = await Permission.microphone.request();
      if (status.isGranted || status.isLimited) return true;
      if (status.isPermanentlyDenied || status.isDenied || status.isRestricted) return false;
    } catch (_) {
      // permission_handler is unsupported on Linux/desktop: fall back to the recorder check.
    }
    try {
      return await (_recorder ??= AudioRecorder()).hasPermission();
    } catch (_) {
      return false;
    }
  }

  /// Stops listening, clears self-listening suppression, releases the mic stream
  /// (serialized on [_opChain]), and publishes an inactive empty frame.
  Future<void> stopListening() async {
    final was = _listening || _starting || _micAvailable || _suppressUntilMs > 0;
    _listening = false;
    _starting = false;
    _micAvailable = false;
    _suppressUntilMs = 0;
    _listenGen++;
    _resetBuffers();
    _publish(emptyInfo(false), force: true);
    if (was) notifyListeners();
    if (testMode && !_hasTestHooks && !_hardwareOpen && _micSub == null) return;
    await _enqueue<void>(() async {
      await _stopHardwareOnly();
    });
  }

  void _resetBuffers() {
    _ring.fillRange(0, bufferSize, 0.0);
    _ringWrite = 0;
    _ringFilled = 0;
    _samplesSinceAnalysis = 0;
    _oddByte = -1;
    _medianHistory.clear();
    _acousticHistory.clear();
  }

  /// Clears the 3-frame median smoother + acoustic history (e.g. between exercises).
  void resetSmoothing() {
    _medianHistory.clear();
    _acousticHistory.clear();
  }

  // ===========================================================================
  // PCM ingestion
  // ===========================================================================

  void _onPcmChunk(Uint8List chunk) {
    final hop = (micSampleRate * analysisInterval).round();
    var i = 0;
    // Handle a PCM16 sample split across chunk boundaries.
    if (_oddByte >= 0 && chunk.isNotEmpty) {
      _pushSample(_int16(_oddByte, chunk[0]));
      _oddByte = -1;
      i = 1;
    }
    for (; i + 1 < chunk.length; i += 2) {
      _pushSample(_int16(chunk[i], chunk[i + 1]));
    }
    if (i < chunk.length) _oddByte = chunk[i];

    if (_samplesSinceAnalysis < hop || _ringFilled < bufferSize) return;
    _samplesSinceAnalysis = 0;
    if (_dspWorker.isBusy) return; // drop frame rather than queue latency
    final frame = _linearize();
    if (kIsWeb ||
        !_dspWorker.dispatchFrame(
          gen: _listenGen,
          sampleRate: micSampleRate,
          frame: frame,
          minFreq: _minFreqFor(_currentInstrument),
          maxFreq: _maxFreqFor(_currentInstrument),
        )) {
      processPcmSamples(frame, micSampleRate);
    }
  }

  static double _int16(int lo, int hi) {
    var v = lo | (hi << 8);
    if (v >= 0x8000) v -= 0x10000;
    return v / 32768.0;
  }

  void _pushSample(double s) {
    _ring[_ringWrite] = s;
    _ringWrite = (_ringWrite + 1) % bufferSize;
    if (_ringFilled < bufferSize) _ringFilled++;
    _samplesSinceAnalysis++;
  }

  Float64List _linearize() {
    final out = Float64List(bufferSize);
    final first = bufferSize - _ringWrite;
    out.setRange(0, first, _ring, _ringWrite);
    out.setRange(first, bufferSize, _ring, 0);
    return out;
  }

  static double _minFreqFor(String id) =>
      (id == MusicTheory.instrumentCello || id == MusicTheory.instrumentVoice)
          ? 60.0
          : 70.0;

  static double _maxFreqFor(String id) {
    switch (id) {
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        return 2400.0;
      case MusicTheory.instrumentViolin:
        return 2200.0;
      default:
        return 1250.0;
    }
  }

  // ===========================================================================
  // DSP (shared by isolate + synchronous paths)
  // ===========================================================================

  /// Pure DSP step: YIN + acoustic features. Safe to run inside an isolate.
  static Map<String, dynamic> analyzeDsp(List<double> samples, int sampleRate,
      {double minFreq = 70.0, double maxFreq = 1250.0}) {
    final yin = YinDetector.detectPitch(samples, sampleRate,
        minFreq: minFreq, maxFreq: maxFreq, threshold: 0.18, minRms: 0.008);
    final yinRms = (yin['rms'] as num).toDouble();
    Map<String, dynamic> features = const {};
    if (yin['detected'] == true || yinRms >= acousticMinRms) {
      features = AcousticCoach.analyzeFrame(samples, sampleRate.toDouble(), yin);
    }
    return {'yin': yin, 'features': features};
  }

  /// Synchronously analyses one PCM frame, publishes it (respecting suppression), and returns
  /// the published pitch info.
  Map<String, dynamic> processPcmSamples(List<double> samples, int sampleRate) {
    final dsp = analyzeDsp(samples, sampleRate,
        minFreq: _minFreqFor(_currentInstrument), maxFreq: _maxFreqFor(_currentInstrument));
    final info = _buildInfoFromDsp(
        Map<String, dynamic>.from(dsp['yin'] as Map), Map<String, dynamic>.from(dsp['features'] as Map));
    return _publish(info);
  }

  Map<String, dynamic> _buildInfoFromDsp(Map<String, dynamic> yin, Map<String, dynamic> features) {
    final yinRms = (yin['rms'] as num?)?.toDouble() ?? 0.0;
    if (yin['detected'] != true) {
      _medianHistory.clear();
      final info = emptyInfo(true);
      info['rms'] = yinRms;
      if (yinRms >= acousticMinRms && features.isNotEmpty) {
        _pushAcousticHistory(-1.0, features);
        info['acoustic'] = features;
        info['tone_features'] = features;
      } else {
        _acousticHistory.clear();
      }
      info['acoustic_history'] = _copyHistory();
      return info;
    }

    final rawMidi = MusicTheory.freqToMidiFloat((yin['frequency'] as num).toDouble());
    _medianHistory.add(rawMidi);
    if (_medianHistory.length > 3) _medianHistory.removeAt(0);
    final sorted = List<double>.from(_medianHistory)..sort();
    final smoothMidi = sorted[sorted.length ~/ 2];
    final smoothFreq = MusicTheory.midiToFreq(smoothMidi);
    final note = MusicTheory.freqToNoteInfo(smoothFreq);
    final feat = features.isNotEmpty ? features : AcousticCoach.emptyFeatures();
    _pushAcousticHistory((note['midi_float'] as num).toDouble(), feat);
    return {
      'active': true,
      'detected': true,
      'frequency': smoothFreq,
      'midi_float': note['midi_float'],
      'midi_nearest': note['midi_nearest'],
      'note_name': note['note_name'],
      'full_name': note['full_name'],
      'solfege': note['solfege'],
      'cents': note['cents'],
      'confidence': (yin['confidence'] as num).toDouble(),
      'rms': yinRms,
      'clip_ratio': (yin['clip_ratio'] as num?)?.toDouble() ?? 0.0,
      'acoustic': feat,
      'tone_features': feat,
      'acoustic_history': _copyHistory(),
    };
  }

  // ===========================================================================
  // Simulation helpers (tests, demos, quiet-room fallbacks)
  // ===========================================================================

  /// Publishes a deterministic detected pitch at [freq] Hz.
  Map<String, dynamic> injectSimulatedPitch(double freq, {double rms = 0.12, double confidence = 0.92}) {
    if (freq <= 0.0) return injectSilence();
    final note = MusicTheory.freqToNoteInfo(freq);
    final aper = (1.0 - confidence).clamp(0.0, 1.0).toDouble();
    final features = <String, dynamic>{
      ...AcousticCoach.emptyFeatures(),
      'rms': rms,
      'peak': (rms * 1.45).clamp(0.0, 1.0).toDouble(),
      'zcr': 2.0 * freq,
      'noise_ratio': 1.0,
      'aperiodicity': aper,
      'h1': 0.18,
      'h2': 0.05,
      'h3': 0.02,
      'h4': 0.01,
      'harmonic_brightness': 0.44,
      'octave_ratio': 0.28,
      'valid': true,
    };
    _pushAcousticHistory((note['midi_float'] as num).toDouble(), features);
    return _publish({
      'active': true,
      'detected': true,
      'frequency': freq,
      'midi_float': note['midi_float'],
      'midi_nearest': note['midi_nearest'],
      'note_name': note['note_name'],
      'full_name': note['full_name'],
      'solfege': note['solfege'],
      'cents': note['cents'],
      'confidence': confidence,
      'rms': rms,
      'clip_ratio': 0.0,
      'acoustic': features,
      'tone_features': features,
      'acoustic_history': _copyHistory(),
      'simulated': true,
    });
  }

  /// Publishes a simulated pitch (MIDI float, `< 0` = unpitched noise) with custom acoustic
  /// feature overrides, e.g. `{'rms': 0.3, 'aperiodicity': 0.3}` to trigger a technique tip.
  Map<String, dynamic> injectSimulatedAcoustic(double midiFloat, Map<String, dynamic> overrides) {
    final pitched = midiFloat >= 0.0;
    final rms = (overrides['rms'] as num?)?.toDouble() ?? 0.16;
    final features = <String, dynamic>{
      ...AcousticCoach.emptyFeatures(),
      'rms': rms,
      'peak': (rms * 1.45).clamp(0.0, 1.0).toDouble(),
      'noise_ratio': 1.0,
      'aperiodicity': pitched ? 0.02 : 1.0,
      'h1': pitched ? 0.18 : 0.0,
      'h2': pitched ? 0.05 : 0.0,
      'h3': pitched ? 0.02 : 0.0,
      'h4': pitched ? 0.01 : 0.0,
      'harmonic_brightness': pitched ? 0.44 : 0.0,
      'octave_ratio': pitched ? 0.28 : 0.0,
      'valid': true,
      ...overrides,
    };
    if (!pitched) {
      if (rms >= acousticMinRms) {
        _pushAcousticHistory(-1.0, features);
      } else {
        _acousticHistory.clear();
      }
      final info = emptyInfo(true)
        ..['rms'] = rms
        ..['acoustic'] = features
        ..['tone_features'] = features
        ..['acoustic_history'] = _copyHistory()
        ..['simulated'] = true;
      return _publish(info);
    }
    final freq = MusicTheory.midiToFreq(midiFloat);
    final note = MusicTheory.freqToNoteInfo(freq);
    if ((features['zcr'] as num? ?? 0) <= 0) {
      features['zcr'] = 2.0 * freq * (features['noise_ratio'] as num).toDouble();
    }
    _pushAcousticHistory((note['midi_float'] as num).toDouble(), features);
    return _publish({
      'active': true,
      'detected': true,
      'frequency': freq,
      'midi_float': note['midi_float'],
      'midi_nearest': note['midi_nearest'],
      'note_name': note['note_name'],
      'full_name': note['full_name'],
      'solfege': note['solfege'],
      'cents': note['cents'],
      'confidence': (1.0 - (features['aperiodicity'] as num).toDouble()).clamp(0.0, 1.0).toDouble(),
      'rms': rms,
      'clip_ratio': (features['clip_ratio'] as num?)?.toDouble() ?? 0.0,
      'acoustic': features,
      'tone_features': features,
      'acoustic_history': _copyHistory(),
      'simulated': true,
    });
  }

  /// Publishes a silent (undetected) frame.
  Map<String, dynamic> injectSilence() {
    _medianHistory.clear();
    _acousticHistory.clear();
    return _publish(emptyInfo(_listening)..['simulated'] = true);
  }

  // ===========================================================================
  // Publishing
  // ===========================================================================

  Map<String, dynamic> _publish(Map<String, dynamic> info, {bool force = false}) {
    var out = info;
    if (!force && isSuppressed && info['detected'] == true) {
      out = emptyInfo(info['active'] == true || _listening)
        ..['rms'] = info['rms'] ?? 0.0
        ..['suppressed'] = true;
    }
    latestPitch.value = out;
    if (!_pitchController.isClosed) _pitchController.add(out);
    return out;
  }

  void _pushAcousticHistory(double midiF, Map<String, dynamic> features) {
    _acousticHistory.add({
      'midi_float': midiF,
      'rms': (features['rms'] as num?)?.toDouble() ?? 0.0,
      'aperiodicity': (features['aperiodicity'] as num?)?.toDouble() ?? 0.0,
      'noise_ratio': (features['noise_ratio'] as num?)?.toDouble() ?? 1.0,
    });
    while (_acousticHistory.length > acousticHistoryMax) {
      _acousticHistory.removeAt(0);
    }
  }

  List<Map<String, dynamic>> _copyHistory() => [for (final e in _acousticHistory) Map.of(e)];

  static Map<String, dynamic> emptyInfo(bool active) {
    final ac = AcousticCoach.emptyFeatures();
    return {
      'active': active,
      'detected': false,
      'frequency': 0.0,
      'midi_float': -1.0,
      'midi_nearest': -1,
      'note_name': '',
      'full_name': '',
      'solfege': '',
      'cents': 0.0,
      'confidence': 0.0,
      'rms': 0.0,
      'clip_ratio': 0.0,
      'acoustic': ac,
      'tone_features': ac,
      'acoustic_history': <Map<String, dynamic>>[],
    };
  }

  // ===========================================================================
  // Background isolate
  // ===========================================================================

  /// Runs YIN + acoustic analysis for one frame on the reusable background isolate (falls
  /// back to synchronous DSP on web / when isolates are unavailable). Does not publish.
  Future<Map<String, dynamic>> analyzeInBackground(List<double> samples, int sampleRate,
      {double minFreq = 70.0, double maxFreq = 1250.0}) async {
    if (kIsWeb) return analyzeDsp(samples, sampleRate, minFreq: minFreq, maxFreq: maxFreq);
    return _dspWorker.analyzeOnce(samples, sampleRate, minFreq: minFreq, maxFreq: maxFreq);
  }

  void _onWorkerResult(int gen, Map<String, dynamic> res) {
    if (gen != _listenGen || !_listening) return;
    final info = _buildInfoFromDsp(
      Map<String, dynamic>.from(res['yin'] as Map),
      Map<String, dynamic>.from(res['features'] as Map),
    );
    _publish(info);
  }

  /// Shuts the reusable background isolate down (it restarts lazily on next listen).
  void shutdownWorker() => _dspWorker.shutdown();
}
