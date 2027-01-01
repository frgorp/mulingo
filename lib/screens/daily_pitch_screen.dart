import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/exercise_generator.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../state/app_state.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/vocal_range_finder_dialog.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

/// Daily Pitch Training Hub:
/// - Daily pitch status + today's Daily XP Goal pill.
/// - 3 training modes (Daily Pitch Mix, Live Mic & Singing, Quiet Ear Training).
/// - Vocal range buckets + 2-step Personal Range Calibration (LOW hum -> HIGH hum,
///   or a smart 10-note estimate) saved via `AppState.setPersonalVocalRange`.
/// - Live "Test My Microphone" pitch lane with Vocal Coach tips, 60s Siren Warm-Up,
///   Play Reference Note and 1-tap Key Anchor (Do–Mi–Sol–Do).
/// - 3-Step Guided Vocal Warm-Up (Siren Glide -> Do–Re–Mi–Re–Do -> Steady Sol Hold)
///   with a Quiet Room "Simulate Step" fallback (+25 XP).
/// - Interval Mnemonics & Chord Quality Ear Lab reference cards (tap to hear).
class DailyPitchScreen extends StatefulWidget {
  const DailyPitchScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.onLaunchDailyPitch,
  });

  final MulingoRouter router;

  /// Optional mode-aware launcher (`mixed` | `mic` | `ear`). When null,
  /// `router.startDailyPitch()` is used.
  final ValueChanged<String>? onLaunchDailyPitch;

  static const double sirenWarmupSeconds = 60.0;
  static const int detectSampleCount = 6;
  static const double calibHoldSec = 1.5;
  static const double calibStepGapSec = 0.6;
  static const double calibStep2TimeoutSec = 14.0;
  static const double calibEarlyStopSilenceSec = 4.0;
  static const int calibEstSpan = 10;
  static const double narrowMobileBreakpoint = 560.0;
  static const int warmupStageCount = 3;
  static const int warmupXp = 25;
  static const int warmupGems = 5;
  static const double warmupHoldSec = 1.5;
  static const double warmupStageGapSec = 0.9;
  static const String warmupSessionId = 'vocal_warmup_3step';

  static double median(List<double> values) {
    if (values.isEmpty) return -1.0;
    final sorted = List<double>.from(values)..sort();
    return sorted[sorted.length ~/ 2];
  }

  /// Pure range math: returns `{low, high, estimated}`.
  static Map<String, dynamic> computeCalibratedRange(double lowMidiF, double highMidiF) {
    final haveLow = lowMidiF > 0.0;
    final haveHigh = highMidiF > 0.0;
    if (!haveLow && !haveHigh) return {'low': -1, 'high': -1, 'estimated': true};
    int lo;
    int hi;
    var estimated = false;
    if (haveLow && haveHigh) {
      lo = math.min(lowMidiF, highMidiF).round();
      hi = math.max(lowMidiF, highMidiF).round();
      if (hi - lo < 5) {
        final center = 0.5 * (lo + hi);
        lo = (center - calibEstSpan * 0.5).round();
        hi = lo + calibEstSpan;
        estimated = true;
      } else if (hi - lo > 24) {
        final c2 = 0.5 * (lo + hi);
        lo = (c2 - 12.0).round();
        hi = lo + 24;
      }
    } else {
      final m = (haveLow ? lowMidiF : highMidiF).round();
      lo = haveLow ? m - 3 : m - 7;
      hi = lo + calibEstSpan;
      estimated = true;
    }
    lo = lo.clamp(36, 84);
    hi = hi.clamp(lo + 5, 96);
    return {'low': lo, 'high': hi, 'estimated': estimated};
  }

  /// Home "Do" keeping the whole warm-up (home .. home+7) inside [lo, hi].
  static int computeWarmupHomeForRange(int lo, int hi) {
    final maxHome = math.max(lo, hi - 7);
    final ideal = (0.5 * (lo + hi) - 3.5).round().clamp(lo, maxHome);
    var best = ideal;
    var bestCDist = 99;
    for (var m = lo; m <= maxHome; m++) {
      final d = (m - ideal).abs();
      if (m % 12 == 0 && d <= 3 && d < bestCDist) {
        best = m;
        bestCDist = d;
      }
    }
    if (bestCDist == 99 && MusicTheory.isBlackKey(best)) {
      if (best - 1 >= lo) {
        best -= 1;
      } else if (best + 1 <= maxHome) {
        best += 1;
      }
    }
    return best.clamp(36, 89);
  }

  static List<int> getWarmupStageTargets(
    int stage,
    int home, {
    int? minMidi,
    int? maxMidi,
  }) {
    final lo = minMidi ?? home;
    final hi = maxMidi != null ? math.max(lo, maxMidi) : home + 12;
    final h = home.clamp(lo, hi);
    int clampNote(int m) => m.clamp(lo, hi);
    if (stage == 1) return [h, clampNote(h + 5), h];
    if (stage == 2) return [h, clampNote(h + 2), clampNote(h + 4), clampNote(h + 2), h];
    if (stage == 3) return [clampNote(h + 7)];
    return const [];
  }

  @override
  State<DailyPitchScreen> createState() => DailyPitchScreenState();
}

class DailyPitchScreenState extends State<DailyPitchScreen> {
  static const Duration _tick = Duration(milliseconds: 50);

  final VocalPitchLaneController _lane = VocalPitchLaneController();
  final VocalCoachAnalyzer _coach = VocalCoachAnalyzer();
  final PitchMeterController _instMeter = PitchMeterController(toleranceCents: 22);
  final ToneCoachController _instTone = ToneCoachController();
  StreamSubscription<Map<String, dynamic>>? _pitchSub;
  Timer? _timer;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastPitchMs = 0;

  String _builtInst = '';
  int _instRefMidi = 60;
  int _instHeardMidi = -1;
  bool _testingMic = false;
  String _micMode = ''; // '', tuner, detect_range, siren_warmup, guided_warmup
  bool _laneVisible = false;
  String _statusText = '';
  Color _statusColor = UITheme.textMuted;

  // Siren
  double _sirenRemaining = 0.0;
  int _sirenCyclesDone = 0;
  double _sirenNextDelay = 0.0;

  // 2-step calibration
  int _calibStep = 0;
  final List<double> _calibLow = [];
  final List<double> _calibHigh = [];
  double _calibVoicedSec = 0.0;
  double _calibStepElapsed = 0.0;
  double _calibSilenceSec = 0.0;
  double _calibLowMidi = -1.0;

  double _coachTick = 0.0;

  // Guided warm-up
  int _warmupStage = 0;
  int _warmupHome = 60;
  double _warmupNextDelay = 0.0;
  int _warmupStagesSung = 0;
  int _warmupLastXp = 0;

  // Ear lab
  int _labRoot = 60;
  String _labLastPlayed = '';

  // Full-track audio pre-caching state
  bool _isPreparingAudio = false;
  int _audioPrepToken = 0;
  String _audioLoadLabel = 'Preparing audio…';
  double? _audioLoadProgress;
  String _audioLoadDetail = '';
  String _audioLoadSection = ''; // 'mic' | 'lab'
  bool _prepStartedMic = false;

  // --- Public getters (tests / hub) ---
  String get micMode => _micMode;
  bool get isTunerVisible => _laneVisible;
  bool get isPreparingAudio => _isPreparingAudio;
  String get statusText => _statusText;
  int get calibrationStep => _calibStep;
  int get warmupStage => _warmupStage;
  int get warmupHome => _warmupHome;
  int get lastWarmupXp => _warmupLastXp;
  bool get isGuidedWarmupActive => _micMode == 'guided_warmup' && _warmupStage > 0;
  String get labLastPlayed => _labLastPlayed;
  VocalPitchLaneController get laneController => _lane;

  String get _activeInst => AppState.instance.activeInstrument;
  bool get _isVoice => MusicTheory.getNotationMode(_activeInst) == MusicTheory.notationPitchBarOnly;

  @override
  void initState() {
    super.initState();
    _builtInst = _activeInst;
    _syncInstrumentRef(resetRef: true);
    _lane.onAllCompleted = _onGlideCompleted;
    _pitchSub = MicPitchEngine.instance.pitchStream.listen(_onPitchUpdated);
    AppState.instance.addListener(_onAppStateChanged);
    _configureIdleLane();
  }

  @override
  void dispose() {
    _audioPrepToken++;
    _timer?.cancel();
    _timer = null;
    _pitchSub?.cancel();
    AppState.instance.removeListener(_onAppStateChanged);
    AudioEngine.instance.stopTrack();
    if (_testingMic || _micMode.isNotEmpty || _prepStartedMic) {
      teardownLiveAudio(stopMic: true);
    }
    _prepStartedMic = false;
    _lane.onAllCompleted = null;
    _lane.dispose();
    _instMeter.dispose();
    _instTone.dispose();
    super.dispose();
  }

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _isPreparingAudio;
    final hadPrepMic = _prepStartedMic;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _audioLoadSection = '';
    _prepStartedMic = false;
    AudioEngine.instance.stopTrack();
    if (hadPrepMic && !_testingMic && _micMode.isEmpty) {
      teardownLiveAudio(stopMic: true);
    }
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  static AudioTrackSpec _buildMelodySpec(
    List<int> midis, {
    required double stepSec,
    required double noteDuration,
    required String timbre,
    double volume = 0.85,
  }) {
    final events = <AudioTrackEvent>[];
    var maxEnd = 0.4;
    for (var i = 0; i < midis.length; i++) {
      final m = midis[i];
      if (m >= 21 && m <= 108) {
        final start = i * stepSec;
        events.add(AudioTrackEvent(
          startSec: start,
          durationSec: noteDuration,
          midi: m,
          timbre: timbre,
          volume: volume,
        ));
        maxEnd = math.max(maxEnd, start + noteDuration + 0.12);
      }
    }
    return AudioTrackSpec(
      events: events,
      durationSec: maxEnd,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareAndRunTrack({
    required AudioTrackSpec spec,
    required String label,
    required String section,
    required Iterable<String> interactiveTimbres,
    bool startMicDuringPrep = false,
    String? micInstrumentId,
    required VoidCallback onReady,
  }) {
    final engine = AudioEngine.instance;
    if (engine.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      onReady();
      return;
    }
    final token = ++_audioPrepToken;
    engine.stopTrack();
    if (startMicDuringPrep) {
      _prepStartedMic = true;
      _startListening(micInstrumentId ?? MusicTheory.instrumentVoice);
    }
    setState(() {
      _isPreparingAudio = true;
      _audioLoadLabel = label;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
      _audioLoadSection = section;
    });
    unawaited(_finishPrepareTrack(
      spec: spec,
      token: token,
      interactiveTimbres: interactiveTimbres,
      startedMic: startMicDuringPrep,
      onReady: onReady,
    ));
  }

  Future<void> _finishPrepareTrack({
    required AudioTrackSpec spec,
    required int token,
    required Iterable<String> interactiveTimbres,
    required bool startedMic,
    required VoidCallback onReady,
  }) async {
    final ok = await AudioEngine.instance.prepareTrack(
      spec,
      interactiveTimbres: interactiveTimbres,
      onProgress: (p, stage) {
        if (!mounted || token != _audioPrepToken) return;
        safeSetState(this, () {
          _audioLoadProgress = p;
          _audioLoadDetail = stage;
        });
      },
      isCancelled: () => !mounted || token != _audioPrepToken,
    );
    if (!mounted || token != _audioPrepToken) return;
    _prepStartedMic = false;
    setState(() {
      _isPreparingAudio = false;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
      _audioLoadSection = '';
    });
    if (!ok) {
      if (startedMic && !_testingMic && _micMode.isEmpty) {
        teardownLiveAudio(stopMic: true);
      }
      return;
    }
    onReady();
  }

  void _syncInstrumentRef({bool resetRef = false}) {
    final inst = _activeInst;
    final mod = InstrumentRegistry.getModule(inst);
    if (resetRef || !mod.studioDemoNotes.contains(_instRefMidi)) {
      _instRefMidi = mod.studioDemoNotes.isNotEmpty ? mod.studioDemoNotes.first : 60;
    }
    _instHeardMidi = -1;
    _instMeter.preferFlats = mod.preferFlats;
    _instMeter.setTargetMidi(_instRefMidi, instrumentId: inst);
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    if (_activeInst != _builtInst) {
      _builtInst = _activeInst;
      stopMicTest();
      _syncInstrumentRef(resetRef: true);
      _statusText = '';
    }
    setState(() {});
  }

  /// Public refresh hook used by PracticeHubScreen.
  void refresh() {
    if (!mounted) return;
    if (_activeInst != _builtInst) {
      _builtInst = _activeInst;
      stopMicTest();
      _syncInstrumentRef(resetRef: true);
      _statusText = '';
    }
    if (_micMode.isEmpty) _configureIdleLane();
    setState(() {});
  }

  void _configureIdleLane() {
    final pr = AppState.instance.getPersonalVocalRange();
    final lo = (pr['low'] as num?)?.toInt() ?? 60;
    final hi = (pr['high'] as num?)?.toInt() ?? 72;
    final home = (pr['comfortable_home'] as num?)?.toInt() ?? lo;
    _lane.tonicMidi = home;
    _lane.configureTargets([lo, hi], holdSec: 0.5, freeTuner: true);
  }

  void _setStatus(String text, Color color) {
    _statusText = text;
    _statusColor = color;
  }

  void _ensureTimer() {
    _timer ??= Timer.periodic(_tick, (_) => _process(_tick.inMilliseconds / 1000.0));
  }

  void _launchMode(String modeId) {
    stopMicTest();
    final cb = widget.onLaunchDailyPitch;
    if (cb != null) {
      cb(modeId);
    } else {
      widget.router.startDailyPitch();
    }
  }

  // ---------------------------------------------------------------------------
  // Mic modes
  // ---------------------------------------------------------------------------

  void stopMicTest() {
    final wasActive = _testingMic || _micMode.isNotEmpty || _prepStartedMic;
    _audioPrepToken++;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _audioLoadSection = '';
    _prepStartedMic = false;
    AudioEngine.instance.stopTrack();
    _testingMic = false;
    _micMode = '';
    _calibStep = 0;
    _calibLow.clear();
    _calibHigh.clear();
    _calibVoicedSec = 0.0;
    _calibStepElapsed = 0.0;
    _calibSilenceSec = 0.0;
    _calibLowMidi = -1.0;
    _lane.clearCoachHint();
    _instTone.reset();
    _instHeardMidi = -1;
    _sirenRemaining = 0.0;
    _sirenNextDelay = 0.0;
    _warmupStage = 0;
    _warmupNextDelay = 0.0;
    _timer?.cancel();
    _timer = null;
    if (wasActive) {
      teardownLiveAudio(stopMic: true);
      _statusText = '';
    }
    _laneVisible = false;
    if (mounted) setState(() {});
  }

  void _startListening([String? instrumentId]) {
    MicPitchEngine.instance.clearSuppression();
    MicPitchEngine.instance.startListening(instrumentId: instrumentId ?? MusicTheory.instrumentVoice);
  }

  void toggleMicTest() {
    if (_micMode == 'tuner') {
      if (_isVoice) {
        _coach.flush();
        final finalSum = _coach.summarize();
        stopMicTest();
        setState(() {
          if (finalSum['valid'] == true) {
            _showCoachTip(finalSum, 'Vocal Coach');
          } else {
            _statusText = '';
          }
        });
      } else {
        stopMicTest();
        setState(() => _statusText = '');
      }
      return;
    }
    stopMicTest();
    _micMode = 'tuner';
    _testingMic = true;
    _lastPitchMs = 0;
    if (_isVoice) {
      _coach.reset();
      _coachTick = 0.0;
      _configureIdleLane();
      _laneVisible = true;
      _setStatus('Live Mic Active — sing or hum any note to see your glowing pitch curve!', UITheme.textMuted);
      _startListening(MusicTheory.instrumentVoice);
    } else {
      final inst = _activeInst;
      final mod = InstrumentRegistry.getModule(inst);
      _instTone.reset();
      _instHeardMidi = -1;
      _instMeter.preferFlats = mod.preferFlats;
      _instMeter.setTargetMidi(_instRefMidi, instrumentId: inst);
      _laneVisible = false;
      _setStatus(
        'Live ${mod.displayName} Mic Active — play ${MusicTheory.midiToFullName(_instRefMidi, preferFlats: mod.preferFlats)} or any note to check pitch & tone!',
        UITheme.textMuted,
      );
      _startListening(inst);
    }
    setState(() {});
  }

  void toggleDetectRange() {
    if (_micMode == 'detect_range') {
      if (_calibStep == 2 || _calibLow.length >= DailyPitchScreen.detectSampleCount) {
        finishRangeCalibration();
      } else {
        stopMicTest();
        setState(() => _statusText = '');
      }
      return;
    }
    stopMicTest();
    _micMode = 'detect_range';
    _testingMic = true;
    _lane.configureTargets(const [46, 72], holdSec: 0.5, freeTuner: true);
    _laneVisible = true;
    _lastPitchMs = 0;
    _setCalibrationStep(1);
    _startListening();
    _ensureTimer();
    setState(() {});
  }

  void _setCalibrationStep(int step) {
    _calibStep = step;
    _calibVoicedSec = 0.0;
    _calibStepElapsed = 0.0;
    _calibSilenceSec = 0.0;
    if (step == 1) {
      _setStatus("Step 1/2: Hum a comfortable LOW note ('Mmmm') for 1.5s...", UITheme.blueShadow);
    } else {
      _setStatus('Step 2/2: Now hum a comfortable HIGH note (1.5s)...', UITheme.purpleShadow);
    }
  }

  /// Quiet-room / test hook: feed one voiced calibration frame.
  void feedCalibrationSample(double midiF, [double dt = 0.05]) {
    if (_micMode != 'detect_range') return;
    _onCalibrationSample(midiF, dt);
    if (mounted) setState(() {});
  }

  void finishRangeCalibration() {
    final lowF = DailyPitchScreen.median(_calibLow);
    final highF = DailyPitchScreen.median(_calibHigh);
    final res = DailyPitchScreen.computeCalibratedRange(lowF, highF);
    stopMicTest();
    if ((res['low'] as int) < 0) {
      setState(() => _setStatus(
          "Didn't catch a hum — tap Auto-Detect My Range and hum 'Mmmm' a bit louder!", UITheme.orangeShadow));
      return;
    }
    final lo = res['low'] as int;
    final hi = res['high'] as int;
    final app = AppState.instance;
    app.setPersonalVocalRange(lo, hi);
    AudioEngine.instance.playSfx('correct');
    final vr = MusicTheory.getVocalRange(app.vocalRangeId);
    MicPitchEngine.instance.suppressForMs(700);
    AudioEngine.instance.playNote(vr['home_midi'] as int, duration: 0.65, timbre: 'voice');
    _configureIdleLane();
    setState(() {
      _setStatus(
        'My Range: ${MusicTheory.midiToFullName(lo)} – ${MusicTheory.midiToFullName(hi)} saved'
        '${res['estimated'] == true ? ' (estimated 10-note span)' : ''}! '
        'Songs & Karaoke now auto-fit your voice (${vr['name']}).',
        UITheme.greenShadow,
      );
    });
  }

  void _onCalibrationSample(double midiF, double dt) {
    if (midiF < 36.0 || midiF > 84.0) return;
    if (_calibStep == 1) {
      _calibLow.add(midiF);
    } else if (_calibStep == 2) {
      if (_calibStepElapsed < DailyPitchScreen.calibStepGapSec || midiF < _calibLowMidi + 1.5) return;
      _calibHigh.add(midiF);
    } else {
      return;
    }
    _calibSilenceSec = 0.0;
    _calibVoicedSec += dt;
    final pct = (_calibVoicedSec / DailyPitchScreen.calibHoldSec * 100.0).round().clamp(0, 100);
    final stepWord = _calibStep == 1 ? 'LOW' : 'HIGH';
    _statusText = 'Step $_calibStep/2: Hearing your $stepWord ${MusicTheory.midiToFullName(midiF.round())} hum... ($pct%)';
    if (_calibVoicedSec >= DailyPitchScreen.calibHoldSec) {
      if (_calibStep == 1) {
        _calibLowMidi = DailyPitchScreen.median(_calibLow);
        AudioEngine.instance.playSfx('tap');
        _setCalibrationStep(2);
      } else {
        finishRangeCalibration();
      }
    }
  }

  /// Quiet-room calibration: pick a comfortable LOW then HIGH note by tapping.
  void setCalibrationNoteManually(int midi) {
    if (_micMode != 'detect_range') return;
    if (_calibStep == 1) {
      _calibLow
        ..clear()
        ..addAll(List<double>.filled(DailyPitchScreen.detectSampleCount, midi.toDouble()));
      _calibLowMidi = midi.toDouble();
      MicPitchEngine.instance.suppressForMs(550);
      AudioEngine.instance.playNote(midi, duration: 0.5, timbre: 'voice');
      setState(() => _setCalibrationStep(2));
    } else if (_calibStep == 2) {
      _calibHigh
        ..clear()
        ..add(midi.toDouble());
      MicPitchEngine.instance.suppressForMs(550);
      AudioEngine.instance.playNote(midi, duration: 0.5, timbre: 'voice');
      finishRangeCalibration();
    }
  }

  void _showCoachTip(Map<String, dynamic> summary, String prefix) {
    final issue = '${summary['issue'] ?? 'steady'}';
    final col = issue == 'steady'
        ? UITheme.greenShadow
        : (issue == 'flat_drift' || issue == 'onset_scoop')
            ? UITheme.blueShadow
            : UITheme.orangeShadow;
    _setStatus('$prefix · ${summary['badge'] ?? ''}: ${summary['tip'] ?? ''}', col);
  }

  int get keyAnchorRoot {
    if (_isVoice) {
      final pr = AppState.instance.getPersonalVocalRange();
      return (pr['comfortable_home'] as num?)?.toInt() ?? 60;
    }
    return _instRefMidi;
  }

  void playKeyAnchor() {
    final root = keyAnchorRoot;
    if (_isVoice) {
      final notes = VocalCoachAnalyzer.buildKeyAnchorNotes(root);
      final spec = _buildMelodySpec(notes, stepSec: 0.22, noteDuration: 0.42, timbre: 'piano');
      _prepareAndRunTrack(
        spec: spec,
        label: 'Caching Key Anchor…',
        section: 'mic',
        interactiveTimbres: const ['piano', 'voice'],
        onReady: () {
          MicPitchEngine.instance.suppressForMs(1150);
          unawaited(AudioEngine.instance.playPreparedTrack(spec));
          if (_micMode.isEmpty && mounted) {
            setState(() => _setStatus(
                  'Key Anchor: ${MusicTheory.midiToFullName(root)} home key (Do–Mi–Sol–Do) — now hum your home Do!',
                  UITheme.yellowShadow,
                ));
          }
        },
      );
    } else {
      final mod = InstrumentRegistry.getModule(_activeInst);
      final notes = [root, root + 4, root + 7, root + 12];
      final rng = ExerciseGenerator.getComfortRange(_activeInst);
      final safeNotes = [for (final n in notes) n <= rng.max ? n : n - 12];
      final spec = _buildMelodySpec(safeNotes, stepSec: 0.24, noteDuration: 0.36, timbre: mod.timbre);
      _prepareAndRunTrack(
        spec: spec,
        label: 'Caching Tuning Anchor…',
        section: 'mic',
        interactiveTimbres: [mod.timbre],
        onReady: () {
          MicPitchEngine.instance.suppressForMs(1150);
          unawaited(AudioEngine.instance.playPreparedTrack(spec));
          if (mounted) {
            setState(() => _setStatus(
                  'Reference Anchor: ${MusicTheory.midiToFullName(root, preferFlats: mod.preferFlats)} on ${mod.displayName}!',
                  UITheme.yellowShadow,
                ));
          }
        },
      );
    }
  }

  void _playReference() {
    if (_isVoice) {
      final pr = AppState.instance.getPersonalVocalRange();
      final home = (pr['comfortable_home'] as num?)?.toInt() ?? 60;
      final spec = _buildMelodySpec([home], stepSec: 0.0, noteDuration: 1.1, timbre: 'voice');
      _prepareAndRunTrack(
        spec: spec,
        label: 'Caching reference note…',
        section: 'mic',
        interactiveTimbres: const ['voice'],
        onReady: () {
          MicPitchEngine.instance.suppressForMs(1150);
          unawaited(AudioEngine.instance.playPreparedTrack(spec));
        },
      );
    } else {
      final mod = InstrumentRegistry.getModule(_activeInst);
      final spec = _buildMelodySpec([_instRefMidi], stepSec: 0.0, noteDuration: 1.1, timbre: mod.timbre, volume: 0.88);
      _prepareAndRunTrack(
        spec: spec,
        label: 'Caching reference note…',
        section: 'mic',
        interactiveTimbres: [mod.timbre],
        onReady: () {
          MicPitchEngine.instance.suppressForMs(1150);
          unawaited(AudioEngine.instance.playPreparedTrack(spec));
        },
      );
    }
  }

  void _pickRange(String rid) {
    final app = AppState.instance;
    if (_micMode == 'detect_range') stopMicTest();
    if (app.getPersonalVocalRange()['calibrated'] == true) app.clearPersonalVocalRange();
    app.setVocalRangeId(rid);
    final rinfo = MusicTheory.vocalRanges[rid]!;
    MicPitchEngine.instance.suppressForMs(650);
    AudioEngine.instance.playNote(rinfo['home_midi'] as int, duration: 0.6, timbre: 'voice');
    if (_micMode == 'siren_warmup') {
      _configureNextSirenGlide();
    } else if (_micMode == 'guided_warmup') {
      _warmupHome = computeWarmupHome();
      _configureWarmupStage();
    } else if (_micMode.isEmpty) {
      _configureIdleLane();
    }
    setState(() {});
  }

  // --- 60s Siren Warm-Up ---

  ({int root, int peak, String spanLabel, AudioTrackSpec spec}) _buildSirenGlidePlan(int cycleIndex) {
    final pr = AppState.instance.getPersonalVocalRange();
    final lo = (pr['low'] as num?)?.toInt() ?? 60;
    final hi = (pr['high'] as num?)?.toInt() ?? 72;
    final home = (pr['comfortable_home'] as num?)?.toInt() ?? lo;
    final maxSpan = math.max(1, hi - lo);
    const intervals = [4, 7, 12];
    final desired = intervals[cycleIndex % intervals.length];
    final span = math.min(desired, maxSpan);
    final root = MusicTheory.resolveVocalExerciseRoot(
      lo,
      hi,
      comfortableHome: home,
      requiredUpwardSpan: span,
    );
    final peak = (root + span).clamp(lo, hi);
    final actualSpan = peak - root;
    final spanLabel = actualSpan >= 12
        ? 'Full Octave'
        : (actualSpan >= 7 ? 'Smooth 5th' : (actualSpan >= 4 ? 'Gentle 3rd' : 'Easy Glide'));
    final spec = _buildMelodySpec([root, peak, root], stepSec: 0.24, noteDuration: 0.22, timbre: 'voice');
    return (root: root, peak: peak, spanLabel: spanLabel, spec: spec);
  }

  void toggleSirenWarmup() {
    if (_micMode == 'siren_warmup') {
      stopMicTest();
      setState(() => _statusText = '');
      return;
    }
    stopMicTest();
    final plan = _buildSirenGlidePlan(0);
    _prepareAndRunTrack(
      spec: plan.spec,
      label: 'Caching Siren Warm-Up…',
      section: 'mic',
      interactiveTimbres: const ['voice'],
      startMicDuringPrep: true,
      micInstrumentId: MusicTheory.instrumentVoice,
      onReady: () {
        _micMode = 'siren_warmup';
        _testingMic = true;
        _sirenRemaining = DailyPitchScreen.sirenWarmupSeconds;
        _sirenCyclesDone = 0;
        _sirenNextDelay = 0.0;
        _laneVisible = true;
        _applySirenGlide(plan);
        _startListening();
        _ensureTimer();
        if (mounted) setState(() {});
      },
    );
  }

  void _applySirenGlide(({int root, int peak, String spanLabel, AudioTrackSpec spec}) plan) {
    _lane.tonicMidi = plan.root;
    _lane.configureSiren(plan.root, plan.peak, plan.root);
    MicPitchEngine.instance.suppressForMs(850);
    unawaited(AudioEngine.instance.playPreparedTrack(plan.spec));
    _setStatus(
      'Siren Warm-Up (${_sirenRemaining.ceil()}s left · $_sirenCyclesDone glides) — ${plan.spanLabel}: '
      '${MusicTheory.midiToFullName(plan.root)} → ${MusicTheory.midiToFullName(plan.peak)} → ${MusicTheory.midiToFullName(plan.root)}',
      UITheme.roseShadow,
    );
  }

  void _configureNextSirenGlide() {
    final plan = _buildSirenGlidePlan(_sirenCyclesDone);
    if (AudioEngine.instance.isTrackPrepared(plan.spec)) {
      _applySirenGlide(plan);
      return;
    }
    _prepareAndRunTrack(
      spec: plan.spec,
      label: 'Caching next siren…',
      section: 'mic',
      interactiveTimbres: const ['voice'],
      onReady: () {
        if (_micMode != 'siren_warmup') return;
        _applySirenGlide(plan);
        if (mounted) setState(() {});
      },
    );
  }

  void _onGlideCompleted() {
    if (!mounted) return;
    if (_micMode == 'guided_warmup') {
      _onWarmupStageCompleted();
      return;
    }
    if (_micMode != 'siren_warmup') return;
    setState(() {
      _sirenCyclesDone += 1;
      _sirenNextDelay = 0.85;
      _setStatus('Nice smooth glide #$_sirenCyclesDone! Next siren starting...', UITheme.greenShadow);
    });
  }

  // --- 3-Step Guided Vocal Warm-Up ---

  int computeWarmupHome() {
    final pr = AppState.instance.getPersonalVocalRange();
    return DailyPitchScreen.computeWarmupHomeForRange(
      (pr['low'] as num?)?.toInt() ?? 60,
      (pr['high'] as num?)?.toInt() ?? 72,
    );
  }

  ({int home, List<int> targets, AudioTrackSpec spec}) _buildWarmupStagePlan(int stage, int home) {
    final pr = AppState.instance.getPersonalVocalRange();
    final lo = (pr['low'] as num?)?.toInt() ?? 60;
    final hi = math.max(lo, (pr['high'] as num?)?.toInt() ?? 72);
    final h = home.clamp(lo, hi);
    final targets = DailyPitchScreen.getWarmupStageTargets(
      stage,
      h,
      minMidi: lo,
      maxMidi: hi,
    );
    final AudioTrackSpec spec;
    if (stage == 1) {
      spec = _buildMelodySpec(targets, stepSec: 0.28, noteDuration: 0.26, timbre: 'voice');
    } else if (stage == 2) {
      spec = _buildMelodySpec(targets, stepSec: 0.36, noteDuration: 0.32, timbre: 'voice');
    } else {
      spec = _buildMelodySpec(
        targets.isEmpty ? [h] : [targets.first],
        stepSec: 0.0,
        noteDuration: 1.1,
        timbre: 'voice',
        volume: 0.7,
      );
    }
    return (home: h, targets: targets, spec: spec);
  }

  void startGuidedWarmup() {
    stopMicTest();
    final home = computeWarmupHome();
    final plan = _buildWarmupStagePlan(1, home);
    _prepareAndRunTrack(
      spec: plan.spec,
      label: 'Caching 3-Step Warm-Up…',
      section: 'mic',
      interactiveTimbres: const ['voice'],
      startMicDuringPrep: true,
      micInstrumentId: MusicTheory.instrumentVoice,
      onReady: () {
        _micMode = 'guided_warmup';
        _testingMic = true;
        _warmupHome = home;
        _warmupNextDelay = 0.0;
        _warmupStagesSung = 0;
        _warmupLastXp = 0;
        _lastPitchMs = 0;
        _laneVisible = true;
        _warmupStage = 1;
        _applyWarmupStage(1, plan);
        _startListening();
        _ensureTimer();
        if (mounted) setState(() {});
      },
    );
  }

  void toggleGuidedWarmup() {
    if (_micMode == 'guided_warmup') {
      stopMicTest();
      setState(() => _statusText = '');
      return;
    }
    startGuidedWarmup();
  }

  /// Quiet Room fallback ("Simulate Step"): completes the current stage instantly.
  void advanceWarmupStageForTest() {
    if (!isGuidedWarmupActive) return;
    if (_warmupNextDelay > 0.0) {
      _warmupNextDelay = 0.0;
      _beginNextWarmupStage();
      setState(() {});
      return;
    }
    AudioEngine.instance.playSfx('tap');
    if (_warmupStage >= DailyPitchScreen.warmupStageCount) {
      _finishGuidedWarmup();
    } else {
      _beginNextWarmupStage();
    }
    if (mounted) setState(() {});
  }

  void _beginNextWarmupStage() {
    _warmupStage = math.min(DailyPitchScreen.warmupStageCount, _warmupStage + 1);
    _configureWarmupStage();
  }

  void _applyWarmupStage(int stage, ({int home, List<int> targets, AudioTrackSpec spec}) plan) {
    final h = plan.home;
    final targets = plan.targets;
    _lane.tonicMidi = h;
    if (stage == 1) {
      final peak = targets[1];
      _lane.configureSiren(h, peak, h);
      MicPitchEngine.instance.suppressForMs(950);
      unawaited(AudioEngine.instance.playPreparedTrack(plan.spec));
      _setStatus(
        "1/3: Siren Glide — slide a smooth 'Woo' ${MusicTheory.midiToFullName(h)} → "
        '${MusicTheory.midiToFullName(peak)} → ${MusicTheory.midiToFullName(h)}',
        UITheme.roseShadow,
      );
    } else if (stage == 2) {
      final peak = targets[2];
      final solfegeSeq = [
        for (final m in targets) MusicTheory.midiToMovableSolfege(m, h),
      ].join('–');
      _lane.configureTargets(targets, holdSec: 0.45);
      MicPitchEngine.instance.suppressForMs(1900);
      unawaited(AudioEngine.instance.playPreparedTrack(plan.spec));
      _setStatus(
        '2/3: 5-Note Solfège Wake-Up — sing $solfegeSeq (${MusicTheory.midiToFullName(h)} → '
        '${MusicTheory.midiToFullName(peak)} → ${MusicTheory.midiToFullName(h)})',
        UITheme.purpleShadow,
      );
    } else {
      final holdMidi = targets.first;
      final holdSolf = MusicTheory.midiToMovableSolfege(holdMidi, h);
      _lane.configureTargets(targets, holdSec: DailyPitchScreen.warmupHoldSec);
      MicPitchEngine.instance.suppressForMs(1150);
      unawaited(AudioEngine.instance.playPreparedTrack(plan.spec));
      _setStatus(
        '3/3: Steady Resonance Hold — hold $holdSolf (${MusicTheory.midiToFullName(holdMidi)}) in the green zone for 1.5s',
        UITheme.greenShadow,
      );
    }
  }

  void _configureWarmupStage() {
    if (_warmupStage <= 0) return;
    final stage = _warmupStage;
    final plan = _buildWarmupStagePlan(stage, _warmupHome);
    if (AudioEngine.instance.isTrackPrepared(plan.spec)) {
      _applyWarmupStage(stage, plan);
      return;
    }
    _prepareAndRunTrack(
      spec: plan.spec,
      label: 'Caching warm-up step $stage/3…',
      section: 'mic',
      interactiveTimbres: const ['voice'],
      onReady: () {
        if (_micMode != 'guided_warmup' || _warmupStage != stage) return;
        _applyWarmupStage(stage, plan);
        if (mounted) setState(() {});
      },
    );
  }

  void _onWarmupStageCompleted() {
    if (!isGuidedWarmupActive || _warmupNextDelay > 0.0) return;
    _warmupStagesSung += 1;
    if (_warmupStage >= DailyPitchScreen.warmupStageCount) {
      _finishGuidedWarmup();
      return;
    }
    _warmupNextDelay = DailyPitchScreen.warmupStageGapSec;
    final pr = AppState.instance.getPersonalVocalRange();
    final lo = (pr['low'] as num?)?.toInt() ?? 60;
    final hi = math.max(lo, (pr['high'] as num?)?.toInt() ?? 72);
    final h = _warmupHome.clamp(lo, hi);
    final nextStage = _warmupStage + 1;
    final nextTargets = DailyPitchScreen.getWarmupStageTargets(
      nextStage,
      h,
      minMidi: lo,
      maxMidi: hi,
    );
    final String nextName;
    if (nextStage == 2) {
      nextName = [
        for (final m in nextTargets) MusicTheory.midiToMovableSolfege(m, h),
      ].join('–');
    } else {
      final holdSolf = MusicTheory.midiToMovableSolfege(nextTargets.first, h);
      nextName = 'Steady $holdSolf Hold';
    }
    setState(() => _setStatus(
        'Step $_warmupStage/3 done — lovely! Next: $nextName...', UITheme.greenShadow));
  }

  void _finishGuidedWarmup() {
    final acc = (_warmupStagesSung / DailyPitchScreen.warmupStageCount).clamp(0.5, 1.0).toDouble();
    stopMicTest();
    AppState.instance.recordSessionComplete(
      sessionId: DailyPitchScreen.warmupSessionId,
      isDailyPitch: false,
      accuracy: acc,
      xpEarned: DailyPitchScreen.warmupXp,
      gemsEarned: DailyPitchScreen.warmupGems,
      instrumentUsed: MusicTheory.instrumentVoice,
    );
    _warmupLastXp = DailyPitchScreen.warmupXp;
    AudioEngine.instance.playSfx('fanfare');
    _configureIdleLane();
    _setStatus(
      '3-Step Vocal Warm-Up complete! +${DailyPitchScreen.warmupXp} XP — your voice is warmed up & ready to sing!',
      UITheme.greenShadow,
    );
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Frame processing (only runs while a timed mic mode is active)
  // ---------------------------------------------------------------------------

  void _process(double delta) {
    if (!mounted) return;
    if (_micMode == 'detect_range') {
      _calibStepElapsed += delta;
      _calibSilenceSec += delta;
      if (_calibStep == 1) {
        if (_calibLow.length >= DailyPitchScreen.detectSampleCount &&
            _calibSilenceSec >= DailyPitchScreen.calibEarlyStopSilenceSec) {
          finishRangeCalibration();
        }
      } else if (_calibStep == 2) {
        final quietDone = _calibStepElapsed > DailyPitchScreen.calibStepGapSec + 1.0 &&
            _calibSilenceSec >= DailyPitchScreen.calibEarlyStopSilenceSec + 1.0;
        if (_calibStepElapsed >= DailyPitchScreen.calibStep2TimeoutSec || quietDone) {
          finishRangeCalibration();
        }
      }
      return;
    }
    if (_micMode == 'guided_warmup') {
      if (_warmupNextDelay > 0.0) {
        _warmupNextDelay = math.max(0.0, _warmupNextDelay - delta);
        if (_warmupNextDelay <= 0.0) {
          setState(_beginNextWarmupStage);
        }
      }
      return;
    }
    if (_micMode != 'siren_warmup') return;
    final prevSecs = _sirenRemaining.ceil();
    _sirenRemaining = math.max(0.0, _sirenRemaining - delta);
    var dirty = _sirenRemaining.ceil() != prevSecs;
    if (_sirenNextDelay > 0.0) {
      _sirenNextDelay = math.max(0.0, _sirenNextDelay - delta);
      if (_sirenNextDelay <= 0.0 && _sirenRemaining > 0.5) {
        _configureNextSirenGlide();
        dirty = true;
      }
    }
    if (_sirenRemaining <= 0.0) {
      final done = _sirenCyclesDone;
      stopMicTest();
      AudioEngine.instance.playSfx('fanfare');
      setState(() => _setStatus(
          '60s Vocal Siren Warm-Up complete! ($done smooth glides) Your voice is warmed up!', UITheme.greenShadow));
      return;
    }
    if (dirty) setState(() {});
  }

  double _pitchFrameDt() {
    final now = _clock.elapsedMilliseconds;
    var dt = 0.05;
    if (_lastPitchMs > 0) dt = ((now - _lastPitchMs) / 1000.0).clamp(0.01, 0.12).toDouble();
    _lastPitchMs = now;
    return dt;
  }

  void _onPitchUpdated(Map<String, dynamic> info) {
    if (!mounted || !_testingMic) return;
    final detected = info['detected'] == true;
    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;

    if (!_isVoice && _micMode == 'tuner') {
      final inst = _activeInst;
      final mod = InstrumentRegistry.getModule(inst);
      final hist = info['acoustic_history'];
      _instTone.feedAdvice(ToneCoachAdvice.fromMap(
          AcousticCoach.evaluate(inst, _instRefMidi, info, hist is List ? hist : const [])));
      if (mod.notationMode == MusicTheory.notationStaffAndThinPitch) {
        _instMeter.feedPitch(info);
      }
      if (detected && midiF >= 0) {
        final heard = midiF.round();
        final name = MusicTheory.midiToFullName(heard, preferFlats: mod.preferFlats);
        final cents = MusicTheory.signedCentsError(midiF, _instRefMidi);
        final inTune = cents.abs() <= 25.0;
        setState(() {
          _instHeardMidi = heard;
          _setStatus(
            'Heard: $name (${MusicTheory.midiToSolfege(heard)})'
            '${inTune ? ' — Right on target!' : ' — Target ${MusicTheory.midiToFullName(_instRefMidi, preferFlats: mod.preferFlats)}'}',
            inTune ? UITheme.greenShadow : UITheme.blueShadow,
          );
        });
      }
      return;
    }

    if (!_laneVisible) return;
    _lane.feedPitch(info, 0.05);
    final dt = _pitchFrameDt();

    if (_micMode == 'detect_range') {
      if (detected) setState(() => _onCalibrationSample(midiF, dt));
      return;
    }
    if (_micMode == 'tuner') {
      _coach.feedFreeSample(detected ? midiF : -1.0, (info['rms'] as num?)?.toDouble() ?? -1.0, dt);
      _coachTick += dt;
      if (_coachTick >= 0.5) {
        _coachTick = 0.0;
        final hint = _coach.getLiveHint();
        final badge = '${hint['badge'] ?? ''}';
        if (badge.isEmpty) {
          _lane.clearCoachHint();
        } else {
          _lane.setCoachHint(badge, hint['color'] is Color ? hint['color'] as Color : Colors.white);
        }
        final summary = _coach.summarize();
        if (summary['valid'] == true) setState(() => _showCoachTip(summary, 'Live Coach'));
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Ear Lab
  // ---------------------------------------------------------------------------

  int _clampedLabRoot(int maxSpan) {
    final inst = _activeInst;
    final rng = ExerciseGenerator.getComfortRange(inst, vocalRangeId: AppState.instance.vocalRangeId);
    var root = _labRoot;
    while (root + maxSpan > rng.max && root - 12 >= rng.min) {
      root -= 12;
    }
    while (root < rng.min && root + 12 + maxSpan <= rng.max) {
      root += 12;
    }
    final maxRoot = math.max(rng.min, rng.max - maxSpan);
    return root.clamp(rng.min, maxRoot);
  }

  void playInterval(int semis) {
    final mod = InstrumentRegistry.getModule(_activeInst);
    final root = _clampedLabRoot(semis);
    final melTimbre = mod.timbre;
    final chordTimbre = (mod.isChordInstrument || mod.supportsTwoHand) ? mod.timbre : 'piano';
    final upper = root + semis;

    // Sequence melodic interval first, then a crisp pause, then the harmonic chord!
    const stepSec = 0.55;
    const noteDur = 0.55;
    const chordStart = stepSec + noteDur + 0.20; // 1.30 s (strictly after melodic notes finish)
    const chordDur = 1.05;
    final chordVel = 0.72 / math.max(1.0, math.sqrt(2.0) * 0.65);

    final events = <AudioTrackEvent>[
      if (root >= 21 && root <= 108)
        AudioTrackEvent(startSec: 0.0, durationSec: noteDur, midi: root, timbre: melTimbre, volume: 0.85),
      if (upper >= 21 && upper <= 108)
        AudioTrackEvent(startSec: stepSec, durationSec: noteDur, midi: upper, timbre: melTimbre, volume: 0.85),
      if (root >= 21 && root <= 108)
        AudioTrackEvent(startSec: chordStart, durationSec: chordDur, midi: root, timbre: chordTimbre, volume: chordVel),
      if (upper >= 21 && upper <= 108)
        AudioTrackEvent(startSec: chordStart, durationSec: chordDur, midi: upper, timbre: chordTimbre, volume: chordVel),
    ];
    final spec = AudioTrackSpec(
      events: events,
      durationSec: chordStart + chordDur + 0.15,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
    setState(() => _labLastPlayed = 'interval:$semis');
    _prepareAndRunTrack(
      spec: spec,
      label: 'Caching interval…',
      section: 'lab',
      interactiveTimbres: {melTimbre, chordTimbre},
      onReady: () => unawaited(AudioEngine.instance.playPreparedTrack(spec)),
    );
  }

  void playChordQuality(String id) {
    final mod = InstrumentRegistry.getModule(_activeInst);
    final entry =
        MusicTheory.chordQualityLab.firstWhere((c) => c['id'] == id, orElse: () => MusicTheory.chordQualityLab.first);
    final semis = (entry['semis'] as List).map((e) => (e as num).toInt()).toList();
    final maxSpan = semis.isEmpty ? 7 : semis.reduce(math.max);
    final chordTimbre = (mod.isChordInstrument || mod.supportsTwoHand) ? mod.timbre : 'piano';
    final root = (mod.isChordInstrument || mod.supportsTwoHand) ? _clampedLabRoot(maxSpan) : _labRoot;
    final midis = [for (final s in semis) root + s];

    // Sequence arpeggio first, then a crisp pause, then the full harmonic chord!
    const arpStep = 0.20;
    const arpDur = 0.45;
    final arpEnd = midis.isEmpty ? 0.0 : (midis.length - 1) * arpStep + arpDur;
    final chordStart = arpEnd + 0.20;
    const chordDur = 1.45;
    final chordVel = 0.72 / math.max(1.0, math.sqrt(math.max(1, midis.length)) * 0.65);

    final events = <AudioTrackEvent>[
      for (var i = 0; i < midis.length; i++)
        if (midis[i] >= 21 && midis[i] <= 108)
          AudioTrackEvent(
            startSec: i * arpStep,
            durationSec: arpDur,
            midi: midis[i],
            timbre: chordTimbre,
            volume: 0.85,
          ),
      for (final m in midis)
        if (m >= 21 && m <= 108)
          AudioTrackEvent(
            startSec: chordStart,
            durationSec: chordDur,
            midi: m,
            timbre: chordTimbre,
            volume: chordVel,
          ),
    ];
    final spec = AudioTrackSpec(
      events: events,
      durationSec: math.max(0.5, chordStart + chordDur + 0.15),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
    setState(() => _labLastPlayed = 'chord:$id');
    _prepareAndRunTrack(
      spec: spec,
      label: 'Caching ${entry['name']} chord…',
      section: 'lab',
      interactiveTimbres: [chordTimbre],
      onReady: () => unawaited(AudioEngine.instance.playPreparedTrack(spec)),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.hasBoundedWidth ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
      final narrow = w < DailyPitchScreen.narrowMobileBreakpoint;
      final gap = narrow ? 12.0 : 14.0;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHero(narrow),
            SizedBox(height: gap),
            _buildModes(w, narrow),
            SizedBox(height: gap),
            _buildMicCard(w, narrow),
            SizedBox(height: gap),
            _buildEarLab(w, narrow),
          ],
        ),
      );
    });
  }

  EdgeInsets _cardPad(bool narrow) =>
      narrow ? const EdgeInsets.all(12) : const EdgeInsets.symmetric(horizontal: 18, vertical: 16);

  Widget _buildHero(bool narrow) {
    final app = AppState.instance;
    final todayXp = app.todayXp;
    final goal = app.dailyXpGoal;
    final goalDone = app.isDailyGoalComplete;
    final doneToday = app.isDailyPitchDoneToday;
    final xpPill = StorybookPill(
      key: const Key('daily_xp_pill'),
      text: 'Today: $todayXp / $goal XP',
      backgroundColor: goalDone ? UITheme.sageTint : UITheme.goldTint,
      textColor: goalDone ? UITheme.greenShadow : UITheme.yellowShadow,
      fontSize: narrow ? 14 : 13,
    );
    final statusPill = StorybookPill(
      key: const Key('daily_status_pill'),
      text: doneToday ? 'Done Today! ✓' : '2 Min Daily Boost',
      backgroundColor: doneToday ? UITheme.sageTint : UITheme.roseTint,
      textColor: doneToday ? UITheme.greenShadow : UITheme.roseShadow,
      fontSize: narrow ? 14 : 13,
    );
    final title = Text(
      'Daily Pitch Training',
      style: UITheme.displayStyle(size: narrow ? 22 : 24),
    );
    final status = Text(
      doneToday
          ? 'Daily Pitch goal completed today! Great job — play a bonus round anytime!'
          : "Today's Daily Pitch Challenge is ready! Sing, play, or train your ear to earn +50 XP!",
      style: UITheme.bodyStyle(size: 15, color: UITheme.textMuted),
    );
    // Rest at idle/happy when no live mic mode is active (0 idle ticker frames).
    final mascot = MascotWidget(
      mood: _testingMic ? 'singing' : (doneToday ? 'happy' : 'idle'),
      size: narrow ? 58 : 72,
    );
    final textCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (narrow) ...[
          title,
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [xpPill, statusPill]),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: title),
              const SizedBox(width: 10),
              Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.end, children: [statusPill, xpPill]),
            ],
          ),
        const SizedBox(height: 6),
        status,
      ],
    );
    return StorybookCard(
      key: const Key('daily_hero_card'),
      color: UITheme.skyTint,
      radius: narrow ? 18 : 20,
      padding: _cardPad(narrow),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: mascot),
              const SizedBox(height: 10),
              textCol,
            ])
          : Row(children: [mascot, const SizedBox(width: 14), Expanded(child: textCol)]),
    );
  }

  static const List<Map<String, dynamic>> _modes = [
    {
      'id': 'mixed',
      'tag': 'RECOMMENDED',
      'tag_bg': UITheme.sageTint,
      'tag_fg': UITheme.greenShadow,
      'title': 'Daily Pitch Mix',
      'desc': 'Ear training + instrument matching + live microphone pitch matching! (6 fun drills, +50 XP)',
      'color': UITheme.green,
      'shadow': UITheme.greenShadow,
      'btn': 'START DAILY MIX',
    },
    {
      'id': 'mic',
      'tag': 'LIVE MIC',
      'tag_bg': UITheme.purpleTint,
      'tag_fg': UITheme.purpleShadow,
      'title': 'Live Mic & Singing Pitch',
      'desc': 'Sing or play notes into your mic along the glowing pitch lane! (+55 XP)',
      'color': UITheme.purple,
      'shadow': UITheme.purpleShadow,
      'btn': 'START MIC CHALLENGE',
    },
    {
      'id': 'ear',
      'tag': 'QUIET ROOM',
      'tag_bg': UITheme.skyTint,
      'tag_fg': UITheme.blueShadow,
      'title': 'Quiet Ear Training',
      'desc': 'High vs. low, intervals, chords & ear recognition — great anywhere! (+45 XP)',
      'color': UITheme.blue,
      'shadow': UITheme.blueShadow,
      'btn': 'START EAR WORKOUT',
    },
  ];

  Widget _buildModes(double w, bool narrow) {
    final wide = w >= 780.0;
    final cards = [for (final m in _modes) _modeCard(m, narrow, fillHeight: wide)];
    if (wide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spacedWidgets(cards, gap: narrow ? 12 : 14),
    );
  }

  Widget _modeCard(Map<String, dynamic> m, bool narrow, {bool fillHeight = false}) {
    final color = m['color'] as Color;
    final id = m['id'] as String;
    var title = m['title'] as String;
    var desc = m['desc'] as String;
    if (_isVoice && id == 'mixed') {
      desc = 'Ear training + vocal pitch echoes + live microphone pitch matching! (6 fun drills, +50 XP)';
    } else if (!_isVoice && id == 'mic') {
      final mod = InstrumentRegistry.getModule(_activeInst);
      title = 'Live Mic & ${mod.displayName} Pitch';
      desc = 'Play ${mod.displayName} notes into your mic for live pitch & tone coaching! (+55 XP)';
    }
    return StorybookCard(
      key: Key('daily_mode_$id'),
      radius: narrow ? 16 : 18,
      padding: _cardPad(narrow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 4, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: StorybookPill(
              text: m['tag'] as String,
              backgroundColor: m['tag_bg'] as Color,
              textColor: m['tag_fg'] as Color,
              fontSize: narrow ? 12 : 11,
            ),
          ),
          const SizedBox(height: 10),
          Text(title, style: UITheme.displayStyle(size: narrow ? 21 : 18)),
          const SizedBox(height: 6),
          Text(desc, style: UITheme.bodyStyle(size: narrow ? 15 : 14, color: UITheme.textMuted)),
          const SizedBox(height: 10),
          if (fillHeight) const Spacer(),
          StorybookButton(
            key: Key('daily_start_$id'),
            label: m['btn'] as String,
            fillColor: color,
            shadowColor: m['shadow'] as Color,
            fontSize: narrow ? 17 : 14,
            height: narrow ? 54 : 48,
            expand: true,
            onPressed: () => _launchMode(id),
          ),
        ],
      ),
    );
  }

  Future<void> _openRangeFinder() async {
    stopMicTest();
    final saved = await VocalRangeFinderDialog.show(context);
    if (!mounted || saved == null) return;
    _configureIdleLane();
    setState(() {
      _setStatus(
        'Saved ${MusicTheory.formatVocalRangeSummary(saved)}! Lessons, Songbook & Karaoke now fit your voice.',
        UITheme.greenShadow,
      );
    });
  }

  Widget _buildMicCard(double w, bool narrow) {
    if (!_isVoice) return _buildInstrumentMicCard(w, narrow);
    final app = AppState.instance;
    final btnH = narrow ? 46.0 : 44.0;
    final fs = narrow ? 14.5 : 14.0;
    final activeRange = app.vocalRangeId;
    final warmupActive = isGuidedWarmupActive;
    final detecting = _micMode == 'detect_range';
    final showActivePanel = _laneVisible || _statusText.isNotEmpty || detecting || warmupActive;

    final startWarmupBtn = StorybookButton(
      key: const Key('daily_guided_warmup'),
      label: warmupActive ? 'Stop Warm-Up ($_warmupStage/3)' : '3-Step Vocal Warm-Up',
      fillColor: warmupActive ? UITheme.red : UITheme.green,
      shadowColor: warmupActive ? UITheme.redShadow : UITheme.greenShadow,
      fontSize: fs,
      height: btnH,
      expand: narrow,
      onPressed: toggleGuidedWarmup,
    );

    final heading = Text('Voice Range & Microphone Check', style: UITheme.displayStyle(size: narrow ? 20 : 19));
    final head = (narrow || warmupActive)
        ? heading
        : Row(children: [
            Expanded(child: heading),
            const SizedBox(width: 10),
            startWarmupBtn,
          ]);

    final detectBtn = detecting
        ? StorybookButton(
            key: const Key('daily_detect_range'),
            label: _calibStep == 2 ? 'Step 2/2: HIGH (Finish)' : 'Step 1/2: LOW (Cancel)',
            fillColor: _calibStep == 2 ? UITheme.purple : UITheme.blue,
            shadowColor: _calibStep == 2 ? UITheme.purpleShadow : UITheme.blueShadow,
            fontSize: fs,
            height: btnH,
            expand: true,
            onPressed: toggleDetectRange,
          )
        : StorybookSoftButton(
            key: const Key('daily_detect_range'),
            label: 'Auto-Detect My Range',
            tintBg: UITheme.skyTint,
            textColor: UITheme.blueShadow,
            fontSize: fs,
            height: (!detecting && w >= 960.0) ? 50.0 : btnH,
            expand: true,
            onPressed: toggleDetectRange,
          );

    // Immediately below card title whenever active: status + quiet-room buttons + live pitch lane.
    final activeWidgets = <Widget>[];
    if (showActivePanel) {
      if (_statusText.isNotEmpty) {
        activeWidgets.add(Text(
          _statusText,
          key: const Key('daily_mic_status'),
          style: UITheme.bodyBoldStyle(size: narrow ? 14.5 : 14, color: _statusColor),
        ));
      }
      if (warmupActive) {
        activeWidgets.add(Row(
          children: [
            Expanded(
              child: StorybookSoftButton(
                key: const Key('daily_warmup_simulate'),
                label: 'Simulate Step',
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textMuted,
                fontSize: narrow ? 14 : 14,
                height: btnH,
                expand: true,
                onPressed: advanceWarmupStageForTest,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: startWarmupBtn),
          ],
        ));
      }
      if (detecting) {
        activeWidgets.add(_buildQuietCalibrationRow(narrow));
        activeWidgets.add(detectBtn);
      }
      if (_laneVisible) {
        activeWidgets.add(MicStatusPill(
          key: const Key('daily_voice_mic_status'),
          instrumentId: MusicTheory.instrumentVoice,
          compact: narrow,
          onlyWhenAttentionNeeded: true,
        ));
        activeWidgets.add(VocalPitchLaneWidget(
          key: const Key('daily_tuner_lane'),
          controller: _lane,
          height: narrow ? 196 : 195,
        ));
      }
    }

    final pr = app.getPersonalVocalRange();
    final calibrated = pr['calibrated'] == true;
    final lo = (pr['low'] as num?)?.toInt() ?? 60;
    final hi = (pr['high'] as num?)?.toInt() ?? 72;
    final voiceTypeLabel = (pr['voice_type_label'] ?? '').toString();
    final octSpan = (pr['octave_span'] as num?)?.toDouble() ?? ((hi - lo) / 12.0);
    final rangeLbl = Text(
      calibrated
          ? 'My Range: ${MusicTheory.midiToFullName(lo)} – ${MusicTheory.midiToFullName(hi)}'
              '${voiceTypeLabel.isNotEmpty ? ' · $voiceTypeLabel' : ''}'
              ' (${octSpan.toStringAsFixed(1)} oct · ${hi - lo} semitones)'
          : 'My Range: not calibrated yet — try the 4-step Vocal Range Finder!',
      key: const Key('daily_range_label'),
      style: UITheme.displayStyle(
        size: narrow ? 15.5 : 15,
        color: calibrated ? UITheme.greenShadow : UITheme.textMuted,
      ),
    );

    final rangeFinderBtn = StorybookButton(
      key: const Key('daily_range_finder_btn'),
      label: calibrated ? 'Vocal Range Finder (Retest)' : 'Vocal Range Finder',
      fillColor: UITheme.rose,
      shadowColor: UITheme.roseShadow,
      fontSize: fs,
      height: btnH,
      expand: true,
      onPressed: _openRangeFinder,
    );

    final compactRangeLabels = w < 760.0;
    final rangeSegFs = w < 400.0 ? 13.5 : (narrow ? 14.0 : 13.5);
    final rangeTray = storybookSegmentedTray(
      key: const Key('daily_range_segmented'),
      padding: const EdgeInsets.all(4),
      gap: 4,
      children: [
        for (final rid in const ['soprano', 'alto', 'low'])
          StorybookSegmentedButton(
            key: Key('daily_range_$rid'),
            label: compactRangeLabels
                ? (rid == 'soprano' ? 'Soprano' : (rid == 'alto' ? 'Alto' : 'Low'))
                : '${MusicTheory.vocalRanges[rid]!['name']} (${MusicTheory.vocalRanges[rid]!['label']})',
            active: rid == activeRange,
            accent: UITheme.purple,
            fontSize: rangeSegFs,
            height: narrow ? 44 : 42,
            expand: true,
            onPressed: () => _pickRange(rid),
          ),
      ],
    );

    final sirenOn = _micMode == 'siren_warmup';
    final tunerOn = _micMode == 'tuner';
    final testBtns = <Widget>[
      StorybookButton(
        key: const Key('daily_siren_warmup'),
        label: sirenOn ? 'Stop Siren (${_sirenRemaining.ceil()}s)' : '60s Siren Warm-Up',
        fillColor: sirenOn ? UITheme.red : UITheme.rose,
        shadowColor: sirenOn ? UITheme.redShadow : UITheme.roseShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: toggleSirenWarmup,
      ),
      StorybookButton(
        key: const Key('daily_mic_test'),
        label: tunerOn ? 'Stop Mic Test' : 'Test My Microphone',
        fillColor: tunerOn ? UITheme.red : UITheme.orange,
        shadowColor: tunerOn ? UITheme.redShadow : UITheme.orangeShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: toggleMicTest,
      ),
      StorybookSoftButton(
        key: const Key('daily_reference_note'),
        label: 'Play Reference Note',
        tintBg: UITheme.purpleTint,
        textColor: UITheme.purpleShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: _playReference,
      ),
      StorybookSoftButton(
        key: const Key('daily_key_anchor'),
        label: 'Key Anchor (Do–Mi–Sol–Do)',
        tintBg: UITheme.goldTint,
        textColor: UITheme.yellowShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: playKeyAnchor,
      ),
    ];
    final testCols = w < 720.0 ? 1 : (w < 960.0 ? 2 : 4);

    return StorybookCard(
      key: const Key('daily_mic_card'),
      radius: narrow ? 16 : 18,
      padding: _cardPad(narrow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          if (_isPreparingAudio && _audioLoadSection == 'mic') ...[
            const SizedBox(height: 8),
            Center(
              child: audioLoadingBanner(
                label: _audioLoadLabel,
                progress: _audioLoadProgress,
                detail: _audioLoadDetail,
                onCancel: _cancelAudioPrep,
                compact: narrow,
              ),
            ),
          ],
          if (activeWidgets.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...spacedWidgets(activeWidgets, gap: 8),
          ],
          const SizedBox(height: 10),
          rangeLbl,
          const SizedBox(height: 8),
          if (!detecting && w >= 960.0) ...[
            Row(
              children: [
                Expanded(flex: 3, child: rangeTray),
                const SizedBox(width: 8),
                Expanded(child: detectBtn),
              ],
            ),
            const SizedBox(height: 8),
            rangeFinderBtn,
          ] else ...[
            rangeTray,
            if (!detecting) ...[
              const SizedBox(height: 8),
              rangeFinderBtn,
              const SizedBox(height: 8),
              detectBtn,
            ],
          ],
          if (narrow && !warmupActive) ...[
            const SizedBox(height: 8),
            startWarmupBtn,
          ],
          const SizedBox(height: 10),
          storybookGrid(testBtns, testCols),
        ],
      ),
    );
  }

  /// Non-voice Live Mic & Instrument Check obeying the 3-Tier Notation Policy:
  /// - Set-pitch instruments: StaffWidget (with displayOctaveShift) + ToneCoachPill (NO pitch bar!)
  /// - Violin / Cello: StaffWidget + ToneCoachPill + sleek thin PitchMeterWidget
  /// - NEVER VocalPitchLaneWidget!
  Widget _buildInstrumentMicCard(double w, bool narrow) {
    final inst = _activeInst;
    final mod = InstrumentRegistry.getModule(inst);
    final isThinPitch = mod.notationMode == MusicTheory.notationStaffAndThinPitch;
    final btnH = narrow ? 48.0 : 44.0;
    final fs = narrow ? 15.0 : 14.0;
    final tunerOn = _micMode == 'tuner';
    final demoNotes = mod.studioDemoNotes.isNotEmpty ? mod.studioDemoNotes : const [60, 62, 64, 67, 72];
    final staffMidi = (tunerOn && _instHeardMidi >= 0) ? _instHeardMidi : _instRefMidi;
    final testCols = w < 720.0 ? 1 : 3;

    final actionBtns = <Widget>[
      StorybookButton(
        key: const Key('daily_mic_test'),
        label: tunerOn ? 'Stop Mic Check' : 'Test My Microphone',
        fillColor: tunerOn ? UITheme.red : mod.color,
        shadowColor: tunerOn ? UITheme.redShadow : mod.accentColor,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: toggleMicTest,
      ),
      StorybookSoftButton(
        key: const Key('daily_reference_note'),
        label: 'Play ${MusicTheory.midiToFullName(_instRefMidi, preferFlats: mod.preferFlats)}',
        tintBg: UITheme.purpleTint,
        textColor: UITheme.purpleShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: _playReference,
      ),
      StorybookSoftButton(
        key: const Key('daily_key_anchor'),
        label: 'Play Tuning Anchor',
        tintBg: UITheme.goldTint,
        textColor: UITheme.yellowShadow,
        fontSize: fs,
        height: btnH,
        expand: true,
        onPressed: playKeyAnchor,
      ),
    ];

    return StorybookCard(
      key: const Key('daily_mic_card'),
      radius: narrow ? 16 : 18,
      padding: _cardPad(narrow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Live Mic & ${mod.displayName} Check',
            style: UITheme.displayStyle(size: narrow ? 20 : 19),
          ),
          const SizedBox(height: 4),
          Text(
            'Pick a reference note on ${mod.displayName}, hear it in authentic timbre, and test your microphone!',
            style: UITheme.bodyStyle(size: narrow ? 14 : 13, color: UITheme.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in demoNotes)
                StorybookSegmentedButton(
                  key: Key('daily_inst_ref_$m'),
                  label: MusicTheory.midiToFullName(m, preferFlats: mod.preferFlats),
                  active: m == _instRefMidi,
                  accent: mod.color,
                  fontSize: 13,
                  height: 40,
                  onPressed: () {
                    setState(() {
                      _instRefMidi = m;
                      _instHeardMidi = -1;
                    });
                    _instMeter.setTargetMidi(m, instrumentId: inst);
                    final spec = _buildMelodySpec([m], stepSec: 0.0, noteDuration: 0.9, timbre: mod.timbre, volume: 0.88);
                    _prepareAndRunTrack(
                      spec: spec,
                      label: 'Caching reference note…',
                      section: 'mic',
                      interactiveTimbres: [mod.timbre],
                      onReady: () {
                        MicPitchEngine.instance.suppressForMs(850);
                        unawaited(AudioEngine.instance.playPreparedTrack(spec));
                      },
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isPreparingAudio && _audioLoadSection == 'mic') ...[
            Center(
              child: audioLoadingBanner(
                label: _audioLoadLabel,
                progress: _audioLoadProgress,
                detail: _audioLoadDetail,
                onCancel: _cancelAudioPrep,
                compact: narrow,
              ),
            ),
            const SizedBox(height: 10),
          ],
          storybookGrid(actionBtns, testCols),
          if (_statusText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _statusText,
              key: const Key('daily_mic_status'),
              style: UITheme.bodyStyle(size: narrow ? 15 : 14, color: _statusColor),
            ),
          ],
          const SizedBox(height: 10),
          staffPaperFrame(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: StaffWidget(
              key: const Key('daily_inst_staff'),
              midis: [staffMidi],
              clef: mod.defaultClef,
              keySignature: inst == MusicTheory.instrumentDizi ? 'D' : 'C',
              preferFlats: mod.preferFlats,
              displayOctaveShift: mod.writtenStaffMidiOffset,
              colorNotes: AppState.instance.colorKeysEnabled,
              showNoteNames: true,
              height: 122,
            ),
          ),
          if (isThinPitch) ...[
            const SizedBox(height: 8),
            PitchMeterWidget(
              key: const Key('daily_thin_meter'),
              controller: _instMeter,
              thinMode: true,
            ),
          ],
          if (tunerOn) ...[
            const SizedBox(height: 8),
            MicStatusPill(
              key: const Key('daily_inst_mic_status'),
              instrumentId: inst,
              targetLabel: MusicTheory.midiToFullName(_instRefMidi, preferFlats: mod.preferFlats),
              preferFlats: mod.preferFlats,
              compact: narrow,
            ),
            const SizedBox(height: 8),
            ToneCoachPill(
              key: const Key('daily_tone_coach'),
              controller: _instTone,
              autoHideWhenGood: false,
              compact: narrow,
            ),
          ],
        ],
      ),
    );
  }

  /// Quiet-room calibration fallback: tap a comfortable note instead of humming.
  Widget _buildQuietCalibrationRow(bool narrow) {
    final low = _calibStep != 2;
    final notes = low ? const [43, 45, 48, 50, 52, 53, 55, 57, 60] : const [62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          low ? 'Quiet room? Tap your comfortable LOW note:' : 'Now tap your comfortable HIGH note:',
          style: UITheme.bodyBoldStyle(size: narrow ? 14 : 13, color: UITheme.textMuted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in notes)
              StorybookSoftButton(
                key: Key('daily_calib_note_$m'),
                label: MusicTheory.midiToFullName(m),
                tintBg: low ? UITheme.skyTint : UITheme.purpleTint,
                textColor: low ? UITheme.blueShadow : UITheme.purpleShadow,
                fontSize: 14,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onPressed: () => setCalibrationNoteManually(m),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildEarLab(double w, bool narrow) {
    final intervalCols = w < 560 ? 1 : (w < 900 ? 2 : 4);
    final chordCols = w < 560 ? 1 : (w < 900 ? 2 : 5);
    final rootChoices = const [48, 55, 60, 67];
    return StorybookCard(
      key: const Key('daily_ear_lab'),
      radius: narrow ? 16 : 18,
      padding: _cardPad(narrow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Interval Mnemonics & Chord Quality Ear Lab', style: UITheme.displayStyle(size: narrow ? 20 : 19)),
          const SizedBox(height: 4),
          Text(
            'Tap any card to hear it — link each sound to a song you already know!',
            style: UITheme.bodyStyle(size: narrow ? 15 : 14, color: UITheme.textMuted),
          ),
          const SizedBox(height: 10),
          if (_isPreparingAudio && _audioLoadSection == 'lab') ...[
            Center(
              child: audioLoadingBanner(
                label: _audioLoadLabel,
                progress: _audioLoadProgress,
                detail: _audioLoadDetail,
                onCancel: _cancelAudioPrep,
                compact: narrow,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Root:', style: UITheme.bodyBoldStyle(size: 14, color: UITheme.textMuted)),
              for (final r in rootChoices)
                StorybookSegmentedButton(
                  key: Key('daily_lab_root_$r'),
                  label: MusicTheory.midiToFullName(r),
                  active: _labRoot == r,
                  accent: UITheme.teal,
                  fontSize: 14,
                  height: 40,
                  onPressed: () => setState(() => _labRoot = r),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Interval Mnemonics', style: UITheme.displayStyle(size: 16, color: UITheme.blueShadow)),
          const SizedBox(height: 8),
          _evenHeightGrid([
            for (final iv in MusicTheory.intervalMnemonics)
              _labCard(
                key: Key('daily_interval_${iv['semis']}'),
                title: '${iv['name']}',
                badge: '+${iv['semis']}',
                line1: '♪ ${iv['song']}',
                line2: '${iv['feel']}',
                accent: UITheme.blue,
                tint: UITheme.skyTint,
                active: _labLastPlayed == 'interval:${iv['semis']}',
                onTap: () => playInterval((iv['semis'] as num).toInt()),
              ),
          ], intervalCols),
          const SizedBox(height: 14),
          Text('Chord Quality Lab', style: UITheme.displayStyle(size: 16, color: UITheme.purpleShadow)),
          const SizedBox(height: 8),
          _evenHeightGrid([
            for (final ch in MusicTheory.chordQualityLab)
              _labCard(
                key: Key('daily_chord_${ch['id']}'),
                title: '${ch['name']}',
                badge: (ch['semis'] as List).join('-'),
                line1: '${ch['feel']}',
                line2: '',
                accent: UITheme.purple,
                tint: UITheme.purpleTint,
                active: _labLastPlayed == 'chord:${ch['id']}',
                onTap: () => playChordQuality(ch['id'] as String),
              ),
          ], chordCols),
        ],
      ),
    );
  }

  /// Equal-height multi-column grid using [IntrinsicHeight] so cards in a row
  /// share crisp, aligned bottom edges on wide displays (e.g. 1440x900).
  Widget _evenHeightGrid(List<Widget> items, int columns) {
    final cols = math.max(1, columns);
    if (cols == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: spacedWidgets(items, gap: 8),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += cols) {
      final cells = <Widget>[];
      for (var c = 0; c < cols; c++) {
        if (c > 0) cells.add(const SizedBox(width: 8));
        final idx = i + c;
        cells.add(Expanded(
          child: idx < items.length ? items[idx] : const SizedBox.shrink(),
        ));
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _labCard({
    required Key key,
    required String title,
    required String badge,
    required String line1,
    required String line2,
    required Color accent,
    required Color tint,
    required bool active,
    required VoidCallback onTap,
  }) {
    return StorybookCard(
      key: key,
      color: active ? tint : UITheme.bgCard,
      borderColor: active ? accent : UITheme.borderHairline,
      borderWidth: active ? 1.6 : 1.2,
      radius: 14,
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(Icons.volume_up_rounded, size: 18, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: UITheme.displayStyle(size: 15)),
              ),
              const SizedBox(width: 6),
              StorybookPill(
                text: badge,
                backgroundColor: tint,
                textColor: accent,
                fontSize: 12,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              ),
            ]),
            if (line1.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(line1, style: UITheme.bodyBoldStyle(size: 14, color: UITheme.textDark)),
            ],
            if (line2.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(line2, style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
            ],
          ],
        ),
      ),
    );
  }
}
