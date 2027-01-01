import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../screens/screen_helpers.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../state/app_state.dart';
import 'mascot_widget.dart';
import 'mic_status_pill.dart';
import 'nav_icon_widget.dart';
import 'vocal_pitch_lane_widget.dart';

/// Guided 4-step interactive Koriko storybook **Vocal Range Finder**.
///
/// Supports both **Live Mic** pitch tracking (`VocalPitchLaneWidget` +
/// `MicStatusPill(onlyWhenAttentionNeeded: true)`) and **Quiet Room**
/// audition/tap mode, strictly obeying the 3-Tier Instrument Notation Policy
/// (**ZERO `StaffWidget`** anywhere) and the zero-idle-ticker invariant.
///
/// Steps:
/// 1. Easy Home Hum (natural speaking/humming pitch, 1.2s steady hold or Quiet Room chips)
/// 2. Gentle Low Note Walk-Down (step lower + 0.6s auto-capture or Quiet Room walk down to C2)
/// 3. Comfortable High Note Walk-Up (step higher + 0.6s auto-capture or Quiet Room walk up to C6)
/// 4. Range Summary & Fine-Tune (Voice Type classification, Koriko Range Bar,
///    `Play My Range`, `-1`/`+1` semitone adjusters, `Save & Apply`)
class VocalRangeFinderDialog extends StatefulWidget {
  const VocalRangeFinderDialog({
    super.key,
    this.initialQuietMode = false,
    this.initialLowMidi,
    this.initialHighMidi,
    this.initialHomeMidi,
  });

  final bool initialQuietMode;
  final int? initialLowMidi;
  final int? initialHighMidi;
  final int? initialHomeMidi;

  /// Opens the 4-step guided modal and returns the saved
  /// `AppState.instance.getPersonalVocalRange()` map on "Save & Apply", or
  /// `null` if cancelled.
  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    bool initialQuietMode = false,
    int? initialLowMidi,
    int? initialHighMidi,
    int? initialHomeMidi,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color.fromRGBO(46, 36, 31, 0.56),
      builder: (_) => VocalRangeFinderDialog(
        initialQuietMode: initialQuietMode,
        initialLowMidi: initialLowMidi,
        initialHighMidi: initialHighMidi,
        initialHomeMidi: initialHomeMidi,
      ),
    );
  }

  @override
  State<VocalRangeFinderDialog> createState() => VocalRangeFinderDialogState();
}

class VocalRangeFinderDialogState extends State<VocalRangeFinderDialog> {
  static const int minMidiBound = 36; // C2
  static const int maxQuietWalkHigh = 84; // C6
  static const int maxFineTuneLow = 84;
  static const int maxFineTuneHigh = 96;
  static const int minSpanSemis = 5;
  static const double homeHoldSec = 1.2;
  static const double edgeHoldSec = 0.6;
  static const double _homeStableTolSemis = 1.2;
  static const double _edgeStableTolSemis = 0.85;

  /// White-key audition chips for Step 1 Quiet Room (A2..E4).
  static const List<int> quietHomeChips = [
    45, 47, 48, 50, 52, 53, 55, 57, 59, 60, 62, 64,
  ];

  final VocalPitchLaneController _lane = VocalPitchLaneController();
  final ScrollController _scroll = ScrollController();
  final Stopwatch _clock = Stopwatch()..start();
  StreamSubscription<Map<String, dynamic>>? _pitchSub;
  int _lastPitchMs = 0;

  int _step = 1;
  bool _quietMode = false;

  late int _homeMidi;
  late int _lowMidi;
  late int _highMidi;
  late int _walkMidi;
  late int _bestLowMidi;
  late int _bestHighMidi;

  bool _homeCaptured = false;
  bool _lowCaptured = false;
  bool _highCaptured = false;

  // Step 1 steady-hold capture state
  final List<double> _homeSamples = [];
  double _homeAnchor = -1.0;
  double _homeHoldAccum = 0.0;

  // Step 2 & Step 3 edge-note capture state
  final List<double> _edgeSamples = [];
  int _edgeCandidateMidi = -1;
  double _edgeHoldAccum = 0.0;

  // Live heard readout for immediate visual feedback
  int _heardMidi = -1;
  String _stepHint = '';

  // Audio track pre-caching state (Play My Range)
  bool _isPreparingAudio = false;
  int _audioPrepToken = 0;
  double? _audioLoadProgress;
  String _audioLoadDetail = '';

  // ---------------------------------------------------------------------------
  // Public test & inspection hooks
  // ---------------------------------------------------------------------------

  int get currentStep => _step;
  int get lowMidi => _lowMidi;
  int get highMidi => _highMidi;
  int get homeMidi => _homeMidi;
  bool get quietMode => _quietMode;
  bool get isPreparingAudio => _isPreparingAudio;

  /// Feeds one synthetic pitch frame directly into the active step (bypasses
  /// audio suppression so deterministic widget tests run instantly).
  void feedPitchForTest(Map<String, dynamic> info, [double dt = 0.05]) {
    if (!mounted || _quietMode || _step >= 4) return;
    _handlePitchFrame(info, dt);
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    final pr = AppState.instance.getPersonalVocalRange();
    final calibrated = pr['calibrated'] == true;
    _quietMode = widget.initialQuietMode;

    final rawHome = widget.initialHomeMidi ??
        (pr['comfortable_home'] as num?)?.toInt() ??
        60;
    _homeMidi = rawHome.clamp(minMidiBound, maxQuietWalkHigh);

    final rawLow = widget.initialLowMidi ??
        (calibrated ? (pr['low'] as num?)?.toInt() : null) ??
        (_homeMidi - 5);
    _lowMidi = rawLow.clamp(minMidiBound, maxFineTuneLow);

    final rawHigh = widget.initialHighMidi ??
        (calibrated ? (pr['high'] as num?)?.toInt() : null) ??
        (_homeMidi + 7);
    _highMidi = rawHigh.clamp(_lowMidi + minSpanSemis, maxFineTuneHigh);

    _walkMidi = (_homeMidi - 2).clamp(minMidiBound, _homeMidi);
    _bestLowMidi = _homeMidi;
    _bestHighMidi = _homeMidi;

    _pitchSub = MicPitchEngine.instance.pitchStream.listen(_onPitchUpdated);
    if (AudioEngine.instance.isAvailable) {
      unawaited(AudioEngine.instance.preparePlayback(timbres: const ['voice']));
    }
    _configureLaneForStep(1);
    if (!_quietMode) {
      _startMic();
    }
  }

  @override
  void dispose() {
    _audioPrepToken++;
    AudioEngine.instance.stopTrack();
    _pitchSub?.cancel();
    _pitchSub = null;
    _stopMic(clearLane: false);
    _lane.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _isPreparingAudio;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    AudioEngine.instance.stopTrack();
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  void _startMic() {
    _lastPitchMs = 0;
    MicPitchEngine.instance.clearSuppression();
    unawaited(
      MicPitchEngine.instance.startListening(
        instrumentId: MusicTheory.instrumentVoice,
      ),
    );
  }

  void _stopMic({bool clearLane = true}) {
    unawaited(MicPitchEngine.instance.stopListening());
    if (clearLane) _lane.clearTrail();
  }

  void _configureLaneForStep(int step) {
    if (step == 1) {
      _lane.tonicMidi = _homeMidi;
      _lane.configureTargets(const [45, 72], holdSec: 0.5, freeTuner: true);
    } else if (step == 2) {
      final loTarget = math.max(minMidiBound, _walkMidi - 4);
      final hiTarget = math.min(maxQuietWalkHigh, _homeMidi + 3);
      _lane.tonicMidi = _homeMidi;
      _lane.configureTargets([loTarget, hiTarget], holdSec: edgeHoldSec, freeTuner: true);
    } else if (step == 3) {
      final loTarget = math.max(minMidiBound, _homeMidi - 3);
      final hiTarget = math.min(maxQuietWalkHigh, _walkMidi + 6);
      _lane.tonicMidi = _homeMidi;
      _lane.configureTargets([loTarget, hiTarget], holdSec: edgeHoldSec, freeTuner: true);
    } else {
      _lane.clearTrail();
    }
  }

  // ---------------------------------------------------------------------------
  // Pitch processing
  // ---------------------------------------------------------------------------

  static double _median(List<double> values) {
    if (values.isEmpty) return -1.0;
    final s = List<double>.from(values)..sort();
    return s[s.length ~/ 2];
  }

  double _nextStreamDt() {
    final now = _clock.elapsedMilliseconds;
    var dt = 0.05;
    if (_lastPitchMs > 0) {
      dt = ((now - _lastPitchMs) / 1000.0).clamp(0.01, 0.12).toDouble();
    }
    _lastPitchMs = now;
    return dt;
  }

  void _onPitchUpdated(Map<String, dynamic> info) {
    if (!mounted || _quietMode || _step >= 4) return;
    if (MicPitchEngine.instance.isSuppressed) return;
    _handlePitchFrame(info, _nextStreamDt());
  }

  void _handlePitchFrame(Map<String, dynamic> info, double dt) {
    final stepDt = dt.clamp(0.005, 0.25).toDouble();
    _lane.feedPitch(info, stepDt);

    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final detected = info['detected'] == true && midiF >= 36.0 && midiF <= 96.0;

    if (detected) {
      _heardMidi = midiF.round();
    }

    if (_step == 1) {
      _processStep1(detected, midiF, stepDt);
    } else if (_step == 2) {
      _processStep2(detected, midiF, stepDt);
    } else if (_step == 3) {
      _processStep3(detected, midiF, stepDt);
    }

    if (mounted) setState(() {});
  }

  void _processStep1(bool detected, double midiF, double dt) {
    if (!detected) {
      _homeHoldAccum = math.max(0.0, _homeHoldAccum - dt * 0.5);
      return;
    }
    if (_homeSamples.isEmpty || (midiF - _homeAnchor).abs() <= _homeStableTolSemis) {
      _homeSamples.add(midiF);
      _homeAnchor = _median(_homeSamples);
      _homeHoldAccum += dt;
    } else {
      _homeSamples
        ..clear()
        ..add(midiF);
      _homeAnchor = midiF;
      _homeHoldAccum = dt;
    }
    final pct = (_homeHoldAccum / homeHoldSec * 100.0).round().clamp(0, 100);
    _stepHint =
        'Hearing ${MusicTheory.midiToFullName(_homeAnchor.round())} — hold steady ($pct%)';

    if (_homeHoldAccum >= homeHoldSec - 1e-6) {
      _homeMidi = _homeAnchor.round().clamp(38, 80);
      _homeCaptured = true;
      _lowMidi = _homeMidi;
      _highMidi = _homeMidi;
      _bestLowMidi = _homeMidi;
      _bestHighMidi = _homeMidi;
      AudioEngine.instance.playSfx('correct');
      _goToStep(2);
    }
  }

  void _processStep2(bool detected, double midiF, double dt) {
    if (!detected) {
      _edgeHoldAccum = math.max(0.0, _edgeHoldAccum - dt * 0.6);
      return;
    }
    if (midiF > _homeMidi + 1.0) {
      _stepHint =
          'Sing below your home note ${MusicTheory.midiToFullName(_homeMidi)} — glide gently down!';
      return;
    }
    final rounded = midiF.round().clamp(minMidiBound, _homeMidi);
    if (_edgeCandidateMidi < 0 || (midiF - _edgeCandidateMidi).abs() <= _edgeStableTolSemis) {
      if (_edgeCandidateMidi < 0) _edgeCandidateMidi = rounded;
      _edgeSamples.add(midiF);
      _edgeHoldAccum += dt;
    } else {
      _edgeCandidateMidi = rounded;
      _edgeSamples
        ..clear()
        ..add(midiF);
      _edgeHoldAccum = dt;
    }

    final pct = (_edgeHoldAccum / edgeHoldSec * 100.0).round().clamp(0, 100);
    _stepHint = 'Holding ${MusicTheory.midiToFullName(rounded)}... ($pct%)';

    if (_edgeHoldAccum >= edgeHoldSec - 1e-6) {
      final locked = _median(_edgeSamples).round().clamp(minMidiBound, _homeMidi);
      if (!_lowCaptured || locked < _bestLowMidi) {
        _bestLowMidi = locked;
        _lowMidi = locked;
        _lowCaptured = true;
        _walkMidi = (locked - 1).clamp(minMidiBound, _homeMidi);
        AudioEngine.instance.playSfx('tap');
        _stepHint =
            'Captured low ${MusicTheory.midiToFullName(locked)}! Step lower or confirm when comfy.';
      } else {
        _stepHint =
            'Lowest so far: ${MusicTheory.midiToFullName(_bestLowMidi)} — try stepping lower or confirm!';
      }
      _edgeHoldAccum = 0.0;
      _edgeSamples.clear();
      _edgeCandidateMidi = -1;
    }
  }

  void _processStep3(bool detected, double midiF, double dt) {
    if (!detected) {
      _edgeHoldAccum = math.max(0.0, _edgeHoldAccum - dt * 0.6);
      return;
    }
    if (midiF < _homeMidi - 1.0) {
      _stepHint =
          'Sing above your home note ${MusicTheory.midiToFullName(_homeMidi)} — float gently up!';
      return;
    }
    final rounded = midiF.round().clamp(_homeMidi, maxFineTuneHigh);
    if (_edgeCandidateMidi < 0 || (midiF - _edgeCandidateMidi).abs() <= _edgeStableTolSemis) {
      if (_edgeCandidateMidi < 0) _edgeCandidateMidi = rounded;
      _edgeSamples.add(midiF);
      _edgeHoldAccum += dt;
    } else {
      _edgeCandidateMidi = rounded;
      _edgeSamples
        ..clear()
        ..add(midiF);
      _edgeHoldAccum = dt;
    }

    final pct = (_edgeHoldAccum / edgeHoldSec * 100.0).round().clamp(0, 100);
    _stepHint = 'Holding ${MusicTheory.midiToFullName(rounded)}... ($pct%)';

    if (_edgeHoldAccum >= edgeHoldSec - 1e-6) {
      final locked = _median(_edgeSamples).round().clamp(_homeMidi, maxFineTuneHigh);
      if (!_highCaptured || locked > _bestHighMidi) {
        _bestHighMidi = locked;
        _highMidi = locked;
        _highCaptured = true;
        _walkMidi = (locked + 1).clamp(_homeMidi, maxQuietWalkHigh);
        AudioEngine.instance.playSfx('tap');
        _stepHint =
            'Captured high ${MusicTheory.midiToFullName(locked)}! Step higher or confirm when comfy.';
      } else {
        _stepHint =
            'Highest so far: ${MusicTheory.midiToFullName(_bestHighMidi)} — try stepping higher or confirm!';
      }
      _edgeHoldAccum = 0.0;
      _edgeSamples.clear();
      _edgeCandidateMidi = -1;
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation & actions
  // ---------------------------------------------------------------------------

  void _resetEdgeCapture() {
    _edgeSamples.clear();
    _edgeCandidateMidi = -1;
    _edgeHoldAccum = 0.0;
    _heardMidi = -1;
    _stepHint = '';
  }

  void _goToStep(int nextStep) {
    _cancelAudioPrep(notify: false);
    _step = nextStep.clamp(1, 4);
    _resetEdgeCapture();
    if (_step == 1) {
      _homeSamples.clear();
      _homeAnchor = -1.0;
      _homeHoldAccum = 0.0;
      _configureLaneForStep(1);
      if (!_quietMode) _startMic();
    } else if (_step == 2) {
      _walkMidi = (_homeMidi - 2).clamp(minMidiBound, _homeMidi);
      if (!_lowCaptured) {
        _bestLowMidi = _homeMidi;
      }
      _configureLaneForStep(2);
      if (!_quietMode) _startMic();
    } else if (_step == 3) {
      _walkMidi = (_homeMidi + 2).clamp(_homeMidi, maxQuietWalkHigh);
      if (!_highCaptured) {
        _bestHighMidi = _homeMidi;
      }
      _configureLaneForStep(3);
      if (!_quietMode) _startMic();
    } else if (_step == 4) {
      _lowMidi = _lowMidi.clamp(minMidiBound, maxFineTuneLow);
      _highMidi = _highMidi.clamp(_lowMidi + minSpanSemis, maxFineTuneHigh);
      _homeMidi = _homeMidi.clamp(_lowMidi, _highMidi);
      _stopMic();
      AudioEngine.instance.playSfx('correct');
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (mounted) setState(() {});
  }

  void _toggleQuietMode() {
    final nextQuiet = !_quietMode;
    AudioEngine.instance.playSfx('tap');
    setState(() {
      _quietMode = nextQuiet;
      _resetEdgeCapture();
      _homeSamples.clear();
      _homeAnchor = -1.0;
      _homeHoldAccum = 0.0;
    });
    if (nextQuiet) {
      _stopMic();
    } else if (_step < 4) {
      _configureLaneForStep(_step);
      _startMic();
    }
  }

  void _selectQuietHome(int midi) {
    final m = midi.clamp(minMidiBound, maxQuietWalkHigh);
    AudioEngine.instance.playNote(m, duration: 0.6, timbre: 'voice', volume: 0.84);
    setState(() {
      _homeMidi = m;
      _homeCaptured = true;
      _bestLowMidi = m;
      _bestHighMidi = m;
      _lowMidi = m;
      _highMidi = m;
      _lowCaptured = false;
      _highCaptured = false;
      _stepHint =
          'Home note set to ${MusicTheory.midiToFullName(m)} (${MusicTheory.midiToSolfege(m)})';
    });
  }

  void _playGuideTone(int midi) {
    if (!_quietMode) {
      MicPitchEngine.instance.suppressForMs(650);
    }
    AudioEngine.instance.playNote(midi, duration: 0.62, timbre: 'voice', volume: 0.85);
  }

  void _stepLower() {
    final next = (_walkMidi - 1).clamp(minMidiBound, _homeMidi);
    _playGuideTone(next);
    setState(() {
      _walkMidi = next;
      if (_quietMode) {
        _bestLowMidi = next;
        _lowMidi = next;
        _lowCaptured = true;
        _stepHint =
            'Auditioning ${MusicTheory.midiToFullName(next)} — tap Step Lower ▼ until it feels too low!';
      } else {
        _stepHint =
            'Guide tone: ${MusicTheory.midiToFullName(next)} — sing it comfortably for 0.6s!';
      }
    });
  }

  void _stepLowBackUp() {
    final next = (_walkMidi + 1).clamp(minMidiBound, _homeMidi);
    _playGuideTone(next);
    setState(() {
      _walkMidi = next;
      if (_quietMode) {
        _bestLowMidi = next;
        _lowMidi = next;
        _lowCaptured = true;
        _stepHint = 'Stepped back up to ${MusicTheory.midiToFullName(next)}.';
      }
    });
  }

  void _confirmLowest() {
    final resolvedLow = (_lowCaptured ? _bestLowMidi : math.min(_walkMidi, _homeMidi))
        .clamp(minMidiBound, maxFineTuneLow);
    _lowMidi = resolvedLow;
    _bestLowMidi = resolvedLow;
    _lowCaptured = true;
    AudioEngine.instance.playSfx('tap');
    _goToStep(3);
  }

  void _stepHigher() {
    final next = (_walkMidi + 1).clamp(_homeMidi, maxQuietWalkHigh);
    _playGuideTone(next);
    setState(() {
      _walkMidi = next;
      if (_quietMode) {
        _bestHighMidi = next;
        _highMidi = next;
        _highCaptured = true;
        _stepHint =
            'Auditioning ${MusicTheory.midiToFullName(next)} — tap Step Higher ▲ until it feels stretched!';
      } else {
        _stepHint =
            'Guide tone: ${MusicTheory.midiToFullName(next)} — sing it comfortably for 0.6s!';
      }
    });
  }

  void _stepHighBackDown() {
    final next = (_walkMidi - 1).clamp(_homeMidi, maxQuietWalkHigh);
    _playGuideTone(next);
    setState(() {
      _walkMidi = next;
      if (_quietMode) {
        _bestHighMidi = next;
        _highMidi = next;
        _highCaptured = true;
        _stepHint = 'Stepped back down to ${MusicTheory.midiToFullName(next)}.';
      }
    });
  }

  void _confirmHighest() {
    final candidateHigh = _highCaptured ? _bestHighMidi : math.max(_walkMidi, _homeMidi);
    _highMidi = candidateHigh.clamp(_lowMidi + minSpanSemis, maxFineTuneHigh);
    _bestHighMidi = _highMidi;
    _highCaptured = true;
    _homeMidi = _homeMidi.clamp(_lowMidi, _highMidi);
    AudioEngine.instance.playSfx('tap');
    _goToStep(4);
  }

  void _adjustLow(int delta) {
    final maxAllowedLow = math.min(maxFineTuneLow, _highMidi - minSpanSemis);
    final next = (_lowMidi + delta).clamp(minMidiBound, maxAllowedLow);
    if (next == _lowMidi) return;
    _cancelAudioPrep(notify: false);
    AudioEngine.instance.playNote(next, duration: 0.48, timbre: 'voice', volume: 0.84);
    setState(() {
      _lowMidi = next;
      _homeMidi = _homeMidi.clamp(_lowMidi, _highMidi);
    });
  }

  void _adjustHigh(int delta) {
    final next = (_highMidi + delta).clamp(_lowMidi + minSpanSemis, maxFineTuneHigh);
    if (next == _highMidi) return;
    _cancelAudioPrep(notify: false);
    AudioEngine.instance.playNote(next, duration: 0.48, timbre: 'voice', volume: 0.84);
    setState(() {
      _highMidi = next;
      _homeMidi = _homeMidi.clamp(_lowMidi, _highMidi);
    });
  }

  AudioTrackSpec _buildRangePreviewSpec() {
    const stepSec = 0.42;
    const noteDur = 0.44;
    final notes = VocalCoachAnalyzer.buildRangePreviewNotes(_lowMidi, _homeMidi, _highMidi);
    final events = <AudioTrackEvent>[
      for (var i = 0; i < notes.length; i++)
        if (notes[i] >= 21 && notes[i] <= 108)
          AudioTrackEvent(
            startSec: i * stepSec,
            durationSec: noteDur,
            midi: notes[i],
            timbre: 'voice',
            volume: 0.85,
          ),
    ];
    final totalDur = notes.isEmpty ? 0.5 : (notes.length - 1) * stepSec + noteDur + 0.15;
    return AudioTrackSpec(
      events: events,
      durationSec: math.max(0.5, totalDur),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _playMyRange() {
    final engine = AudioEngine.instance;
    final spec = _buildRangePreviewSpec();
    if (engine.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      unawaited(engine.playPreparedTrack(spec));
      return;
    }
    final token = ++_audioPrepToken;
    engine.stopTrack();
    setState(() {
      _isPreparingAudio = true;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    unawaited(_prepareAndPlayRange(spec, token));
  }

  Future<void> _prepareAndPlayRange(AudioTrackSpec spec, int token) async {
    final engine = AudioEngine.instance;
    final ok = await engine.prepareTrack(
      spec,
      interactiveTimbres: const ['voice'],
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
    setState(() {
      _isPreparingAudio = false;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    if (!ok) return;
    unawaited(engine.playPreparedTrack(spec));
  }

  void _retest() {
    _cancelAudioPrep(notify: false);
    AudioEngine.instance.playSfx('tap');
    _homeCaptured = false;
    _lowCaptured = false;
    _highCaptured = false;
    _goToStep(1);
  }

  void _cancel() {
    _cancelAudioPrep(notify: false);
    _stopMic();
    AudioEngine.instance.playSfx('tap');
    Navigator.of(context).pop(null);
  }

  void _saveAndApply() {
    _cancelAudioPrep(notify: false);
    _stopMic();
    final info = MusicTheory.classifyVocalRange(
      _lowMidi,
      _highMidi,
      comfortableHome: _homeMidi,
    );
    AppState.instance.setPersonalVocalRange(
      _lowMidi,
      _highMidi,
      comfortableHome: _homeMidi,
      voiceType: info['voice_type'] as String,
    );
    AudioEngine.instance.playSfx('correct');
    Navigator.of(context).pop(AppState.instance.getPersonalVocalRange());
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final compact = mq.size.width < 520.0;
    final veryNarrow = mq.size.width < 400.0;

    return Dialog(
      key: const Key('vocal_range_finder_dialog'),
      backgroundColor: UITheme.bgMain,
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 24,
        vertical: compact ? 12 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 20 : 24),
        side: const BorderSide(color: UITheme.borderSoft, width: 1.6),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 660,
          maxHeight: (mq.size.height * 0.90).clamp(380.0, 720.0),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 12 : 20,
            compact ? 12 : 16,
            compact ? 12 : 20,
            compact ? 12 : 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(compact, veryNarrow),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  key: const Key('range_finder_scroll'),
                  controller: _scroll,
                  child: _buildStepBody(compact, veryNarrow),
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: UITheme.borderHairline),
              const SizedBox(height: 10),
              _buildFooter(compact, veryNarrow),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool compact, bool veryNarrow) {
    final stepRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StorybookPill(
          key: const Key('range_finder_step_pill'),
          text: 'Step $_step of 4',
          backgroundColor: _step == 4 ? UITheme.green : UITheme.rose,
          fontSize: compact ? 12 : 13,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 9 : 12,
            vertical: compact ? 5 : 6,
          ),
        ),
        if (!veryNarrow) ...[
          const SizedBox(width: 8),
          for (var i = 1; i <= 4; i++) ...[
            if (i > 1) const SizedBox(width: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: i == _step ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i < _step
                    ? UITheme.green
                    : (i == _step ? UITheme.rose : UITheme.borderSoft),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ],
      ],
    );

    final quietBtn = StorybookSoftButton(
      key: const Key('range_finder_quiet_toggle'),
      label: _quietMode ? 'Quiet Room' : 'Live Mic',
      tintBg: _quietMode ? UITheme.skyTint : UITheme.sageTint,
      textColor: _quietMode ? UITheme.blueShadow : UITheme.greenShadow,
      fontSize: compact ? 12 : 13,
      radius: 999,
      height: compact ? 36 : 38,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: 5,
      ),
      leading: NavIconWidget(
        _quietMode ? 'mute' : 'mic',
        size: 14,
        color: _quietMode ? UITheme.blueShadow : UITheme.greenShadow,
      ),
      onPressed: _toggleQuietMode,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: stepRow,
          ),
        ),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: veryNarrow ? 132 : 184),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: quietBtn,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: compact ? 36 : 38,
          height: compact ? 36 : 38,
          child: StorybookSoftButton(
            key: const Key('range_finder_close_btn'),
            label: '',
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
            radius: 12,
            height: compact ? 36 : 38,
            padding: EdgeInsets.zero,
            leading: const NavIconWidget('close', size: 15, color: UITheme.textMuted),
            onPressed: _cancel,
          ),
        ),
      ],
    );
  }

  Widget _buildStepBody(bool compact, bool veryNarrow) {
    switch (_step) {
      case 1:
        return _buildStep1(compact);
      case 2:
        return _buildStep2(compact);
      case 3:
        return _buildStep3(compact);
      default:
        return _buildStep4(compact, veryNarrow);
    }
  }

  Widget _stepIntro({
    required String title,
    required String subtitle,
    required bool compact,
    String mascotMood = 'idle',
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MascotWidget(
          mood: mascotMood,
          size: compact ? 48 : 58,
          tappable: false,
        ),
        SizedBox(width: compact ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: UITheme.displayStyle(size: compact ? 18.5 : 21)),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: UITheme.bodyStyle(
                  size: compact ? 13.5 : 14,
                  color: UITheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1 — Easy Home Hum
  // ---------------------------------------------------------------------------

  Widget _buildStep1(bool compact) {
    final holdFrac = (_homeHoldAccum / homeHoldSec).clamp(0.0, 1.0);
    return Column(
      key: const Key('range_finder_step1'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepIntro(
          title: 'Easy Home Hum',
          subtitle: _quietMode
              ? 'Tap the middle note that feels closest to your relaxed speaking or humming voice.'
              : 'Relax your shoulders and hum a gentle "Mmmm" at your natural speaking pitch for 1.2s.',
          compact: compact,
        ),
        const SizedBox(height: 12),
        if (!_quietMode) ...[
          MicStatusPill(
            key: const Key('range_finder_mic_status'),
            instrumentId: MusicTheory.instrumentVoice,
            compact: compact,
            onlyWhenAttentionNeeded: true,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: VocalPitchLaneWidget(
              key: const Key('range_finder_lane'),
              controller: _lane,
              height: compact ? 164 : 182,
            ),
          ),
          const SizedBox(height: 10),
          StorybookCard(
            color: UITheme.bgSurface,
            radius: 16,
            elevated: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _stepHint.isNotEmpty
                            ? _stepHint
                            : 'Hum a relaxed "Mmmm" — hold steady to lock your home pitch!',
                        style: UITheme.bodyBoldStyle(
                          size: compact ? 13 : 13.5,
                          color: holdFrac > 0.05 ? UITheme.greenShadow : UITheme.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StorybookPill(
                      text: _heardMidi >= 36
                          ? MusicTheory.midiToFullName(_heardMidi)
                          : '${(holdFrac * 100).round()}%',
                      backgroundColor: holdFrac > 0.05 ? UITheme.sageTint : UITheme.bgSubtle,
                      textColor: holdFrac > 0.05 ? UITheme.greenShadow : UITheme.textMuted,
                      fontSize: 12.5,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                StorybookProgressBar(
                  key: const Key('range_finder_hold_bar'),
                  value: holdFrac,
                  fillColor: UITheme.green,
                  height: 12,
                ),
              ],
            ),
          ),
        ] else ...[
          StorybookCard(
            color: UITheme.bgSurface,
            radius: 16,
            elevated: false,
            padding: EdgeInsets.all(compact ? 12 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tap a note to hear it & pick your home pitch:',
                        style: UITheme.bodyBoldStyle(size: compact ? 13.5 : 14),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StorybookPill(
                      key: const Key('range_finder_home_selected_pill'),
                      text: _homeCaptured
                          ? 'Home: ${MusicTheory.midiToFullName(_homeMidi)} ✓'
                          : 'Home: ${MusicTheory.midiToFullName(_homeMidi)}',
                      backgroundColor: _homeCaptured ? UITheme.sageTint : UITheme.roseTint,
                      textColor: _homeCaptured ? UITheme.greenShadow : UITheme.roseShadow,
                      fontSize: 12.5,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in quietHomeChips)
                      StorybookSegmentedButton(
                        key: Key('range_finder_home_chip_$m'),
                        label: MusicTheory.midiToFullName(m),
                        active: _homeMidi == m,
                        accent: UITheme.rose,
                        fontSize: compact ? 13.5 : 14,
                        height: compact ? 42 : 44,
                        onPressed: () => _selectQuietHome(m),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 2 — Gentle Low Note Walk-Down
  // ---------------------------------------------------------------------------

  Widget _buildStep2(bool compact) {
    final holdFrac = (_edgeHoldAccum / edgeHoldSec).clamp(0.0, 1.0);
    final lowestDisplay = _lowCaptured ? _bestLowMidi : _walkMidi;
    final atFloor = _walkMidi <= minMidiBound;

    return Column(
      key: const Key('range_finder_step2'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepIntro(
          title: 'Gentle Low Note Walk-Down',
          subtitle: _quietMode
              ? 'Step down from ${MusicTheory.midiToFullName(_homeMidi)} and stop at the lowest note that still feels rich and easy.'
              : 'Tap Step Lower ▼ for a guide tone and hum down easily — stop before your voice feels breathy or gravelly.',
          compact: compact,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            StorybookPill(
              text: 'Home: ${MusicTheory.midiToFullName(_homeMidi)}',
              backgroundColor: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: 12.5,
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: StorybookPill(
                key: const Key('range_finder_best_low_pill'),
                text: _lowCaptured
                    ? 'Lowest Captured: ${MusicTheory.midiToFullName(_bestLowMidi)}'
                    : 'Guide Note: ${MusicTheory.midiToFullName(_walkMidi)}',
                backgroundColor: _lowCaptured ? UITheme.sageTint : UITheme.roseTint,
                textColor: _lowCaptured ? UITheme.greenShadow : UITheme.roseShadow,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_quietMode) ...[
          MicStatusPill(
            key: const Key('range_finder_mic_status'),
            instrumentId: MusicTheory.instrumentVoice,
            compact: compact,
            onlyWhenAttentionNeeded: true,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: VocalPitchLaneWidget(
              key: const Key('range_finder_lane'),
              controller: _lane,
              height: compact ? 156 : 172,
            ),
          ),
          const SizedBox(height: 8),
          StorybookProgressBar(
            key: const Key('range_finder_hold_bar'),
            value: holdFrac,
            fillColor: UITheme.green,
            height: 10,
          ),
        ] else ...[
          _quietWalkCard(
            midi: lowestDisplay,
            subtitle: 'Current Lowest Note (floor C2)',
            accent: UITheme.blue,
            tint: UITheme.skyTint,
            compact: compact,
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            StorybookButton(
              key: const Key('range_finder_step_lower_btn'),
              label: 'Step Lower ▼',
              fillColor: UITheme.blue,
              shadowColor: UITheme.blueShadow,
              fontSize: compact ? 14 : 15,
              height: compact ? 44 : 46,
              onPressed: atFloor ? null : _stepLower,
            ),
            StorybookSoftButton(
              key: const Key('range_finder_replay_walk_btn'),
              label: 'Hear ${MusicTheory.midiToFullName(_walkMidi)}',
              tintBg: UITheme.goldTint,
              textColor: UITheme.orangeShadow,
              fontSize: compact ? 13.5 : 14,
              height: compact ? 44 : 46,
              leading: const NavIconWidget('play', size: 15, color: UITheme.orangeShadow),
              onPressed: () => _playGuideTone(_walkMidi),
            ),
            if (_walkMidi < _homeMidi)
              StorybookSoftButton(
                key: const Key('range_finder_step_up_undo_btn'),
                label: 'Back Up ▲',
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textMuted,
                fontSize: compact ? 13.5 : 14,
                height: compact ? 44 : 46,
                onPressed: _stepLowBackUp,
              ),
          ],
        ),
        if (_stepHint.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _stepHint,
            textAlign: TextAlign.center,
            style: UITheme.bodyBoldStyle(size: 13, color: UITheme.blueShadow),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 3 — Comfortable High Note Walk-Up
  // ---------------------------------------------------------------------------

  Widget _buildStep3(bool compact) {
    final holdFrac = (_edgeHoldAccum / edgeHoldSec).clamp(0.0, 1.0);
    final highestDisplay = _highCaptured ? _bestHighMidi : _walkMidi;
    final atCeiling = _walkMidi >= maxQuietWalkHigh;

    return Column(
      key: const Key('range_finder_step3'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepIntro(
          title: 'Comfortable High Note Walk-Up',
          subtitle: _quietMode
              ? 'Step up from ${MusicTheory.midiToFullName(_homeMidi)} and stop at the highest note that feels light and unstrained.'
              : 'Tap Step Higher ▲ and sing lightly up — keep your throat relaxed and stop before straining.',
          compact: compact,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            StorybookPill(
              text: 'Lowest: ${MusicTheory.midiToFullName(_lowMidi)}',
              backgroundColor: UITheme.sageTint,
              textColor: UITheme.greenShadow,
              fontSize: 12.5,
            ),
            StorybookPill(
              text: 'Home: ${MusicTheory.midiToFullName(_homeMidi)}',
              backgroundColor: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: 12.5,
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: StorybookPill(
                key: const Key('range_finder_best_high_pill'),
                text: _highCaptured
                    ? 'Highest Captured: ${MusicTheory.midiToFullName(_bestHighMidi)}'
                    : 'Guide Note: ${MusicTheory.midiToFullName(_walkMidi)}',
                backgroundColor: _highCaptured ? UITheme.goldTint : UITheme.roseTint,
                textColor: _highCaptured ? UITheme.orangeShadow : UITheme.roseShadow,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_quietMode) ...[
          MicStatusPill(
            key: const Key('range_finder_mic_status'),
            instrumentId: MusicTheory.instrumentVoice,
            compact: compact,
            onlyWhenAttentionNeeded: true,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: VocalPitchLaneWidget(
              key: const Key('range_finder_lane'),
              controller: _lane,
              height: compact ? 156 : 172,
            ),
          ),
          const SizedBox(height: 8),
          StorybookProgressBar(
            key: const Key('range_finder_hold_bar'),
            value: holdFrac,
            fillColor: UITheme.green,
            height: 10,
          ),
        ] else ...[
          _quietWalkCard(
            midi: highestDisplay,
            subtitle: 'Current Highest Note (ceiling C6)',
            accent: UITheme.purple,
            tint: UITheme.purpleTint,
            compact: compact,
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            StorybookButton(
              key: const Key('range_finder_step_higher_btn'),
              label: 'Step Higher ▲',
              fillColor: UITheme.purple,
              shadowColor: UITheme.purpleShadow,
              fontSize: compact ? 14 : 15,
              height: compact ? 44 : 46,
              onPressed: atCeiling ? null : _stepHigher,
            ),
            StorybookSoftButton(
              key: const Key('range_finder_replay_walk_btn'),
              label: 'Hear ${MusicTheory.midiToFullName(_walkMidi)}',
              tintBg: UITheme.goldTint,
              textColor: UITheme.orangeShadow,
              fontSize: compact ? 13.5 : 14,
              height: compact ? 44 : 46,
              leading: const NavIconWidget('play', size: 15, color: UITheme.orangeShadow),
              onPressed: () => _playGuideTone(_walkMidi),
            ),
            if (_walkMidi > _homeMidi)
              StorybookSoftButton(
                key: const Key('range_finder_step_down_undo_btn'),
                label: 'Back Down ▼',
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textMuted,
                fontSize: compact ? 13.5 : 14,
                height: compact ? 44 : 46,
                onPressed: _stepHighBackDown,
              ),
          ],
        ),
        if (_stepHint.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _stepHint,
            textAlign: TextAlign.center,
            style: UITheme.bodyBoldStyle(size: 13, color: UITheme.purpleShadow),
          ),
        ],
      ],
    );
  }

  Widget _quietWalkCard({
    required int midi,
    required String subtitle,
    required Color accent,
    required Color tint,
    required bool compact,
  }) {
    final full = MusicTheory.midiToFullName(midi);
    final solf = MusicTheory.midiToMovableSolfege(midi, _homeMidi);
    final hz = MusicTheory.midiToFreq(midi).toStringAsFixed(1);
    return StorybookCard(
      color: tint,
      borderColor: accent,
      radius: 18,
      elevated: false,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 12 : 16),
      child: Column(
        children: [
          Text(
            subtitle,
            style: UITheme.bodyBoldStyle(size: 12.5, color: UITheme.darken(accent, 0.2)),
          ),
          const SizedBox(height: 4),
          Text(
            '$full · $solf',
            style: UITheme.displayStyle(
              size: compact ? 28 : 32,
              color: UITheme.textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$hz Hz',
            style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 4 — Range Summary & Fine-Tune
  // ---------------------------------------------------------------------------

  Widget _buildStep4(bool compact, bool veryNarrow) {
    final info = MusicTheory.classifyVocalRange(
      _lowMidi,
      _highMidi,
      comfortableHome: _homeMidi,
    );
    final voiceLabel = (info['voice_type_label'] ?? 'Voice').toString();
    final desc = (info['desc'] ?? '').toString();
    final spanSemis = (info['semitone_span'] as num?)?.toInt() ?? (_highMidi - _lowMidi);
    final spanOct = (info['octave_span'] as num?)?.toDouble() ?? (spanSemis / 12.0);
    final comfortLow = (info['comfort_low'] as num?)?.toInt() ?? _lowMidi;
    final comfortHigh = (info['comfort_high'] as num?)?.toInt() ?? _highMidi;
    final bridgeLow = (info['bridge_low'] as num?)?.toInt() ?? _homeMidi;
    final bridgeHigh = (info['bridge_high'] as num?)?.toInt() ?? _highMidi;
    final home = (info['comfortable_home'] as num?)?.toInt() ?? _homeMidi;

    final maxAllowedLow = math.min(maxFineTuneLow, _highMidi - minSpanSemis);

    Widget tuneBox({
      required String title,
      required int midi,
      required Key minusKey,
      required Key plusKey,
      required VoidCallback? onMinus,
      required VoidCallback? onPlus,
      required Color accent,
    }) {
      return StorybookCard(
        color: UITheme.bgSurface,
        borderColor: UITheme.borderHairline,
        radius: 14,
        elevated: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          children: [
            Text(
              title,
              style: UITheme.bodyBoldStyle(size: 12, color: UITheme.textMuted),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 40,
                  child: StorybookSoftButton(
                    key: minusKey,
                    label: '-1',
                    tintBg: UITheme.bgSubtle,
                    textColor: UITheme.textDark,
                    fontSize: 13.5,
                    radius: 10,
                    height: 36,
                    padding: EdgeInsets.zero,
                    onPressed: onMinus,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      MusicTheory.midiToFullName(midi),
                      style: UITheme.displayStyle(
                        size: 18,
                        color: UITheme.darken(accent, 0.16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 40,
                  child: StorybookSoftButton(
                    key: plusKey,
                    label: '+1',
                    tintBg: UITheme.bgSubtle,
                    textColor: UITheme.textDark,
                    fontSize: 13.5,
                    radius: 10,
                    height: 36,
                    padding: EdgeInsets.zero,
                    onPressed: onPlus,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final lowTune = tuneBox(
      title: 'Lowest Note',
      midi: _lowMidi,
      minusKey: const Key('range_finder_low_minus'),
      plusKey: const Key('range_finder_low_plus'),
      onMinus: _lowMidi <= minMidiBound ? null : () => _adjustLow(-1),
      onPlus: _lowMidi >= maxAllowedLow ? null : () => _adjustLow(1),
      accent: UITheme.blue,
    );
    final highTune = tuneBox(
      title: 'Highest Note',
      midi: _highMidi,
      minusKey: const Key('range_finder_high_minus'),
      plusKey: const Key('range_finder_high_plus'),
      onMinus: _highMidi <= _lowMidi + minSpanSemis ? null : () => _adjustHigh(-1),
      onPlus: _highMidi >= maxFineTuneHigh ? null : () => _adjustHigh(1),
      accent: UITheme.purple,
    );

    return Column(
      key: const Key('range_finder_step4'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StorybookCard(
          color: UITheme.roseTint,
          borderColor: UITheme.rose,
          radius: 18,
          elevated: false,
          padding: EdgeInsets.all(compact ? 12 : 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MascotWidget(
                mood: 'happy',
                size: compact ? 52 : 64,
                tappable: false,
              ),
              SizedBox(width: compact ? 10 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StorybookPill(
                          key: const Key('range_finder_voice_type_pill'),
                          text: voiceLabel,
                          backgroundColor: UITheme.rose,
                          fontSize: compact ? 13 : 14,
                        ),
                        Text(
                          '${MusicTheory.midiToFullName(_lowMidi)} – ${MusicTheory.midiToFullName(_highMidi)}',
                          key: const Key('range_finder_note_range'),
                          style: UITheme.displayStyle(size: compact ? 19 : 22),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${spanOct.toStringAsFixed(1)} octaves · $spanSemis semitones',
                      key: const Key('range_finder_span_text'),
                      style: UITheme.bodyBoldStyle(
                        size: compact ? 13.5 : 14,
                        color: UITheme.roseShadow,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      desc,
                      style: UITheme.bodyStyle(
                        size: compact ? 12.5 : 13,
                        color: UITheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Custom-painted Koriko Range Bar
        StorybookCard(
          color: UITheme.bgCard,
          borderColor: UITheme.borderSoft,
          radius: 16,
          elevated: false,
          padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 10, compact ? 10 : 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                key: const Key('range_finder_range_bar'),
                height: compact ? 84 : 92,
                child: CustomPaint(
                  painter: _VocalRangeBarPainter(
                    lowMidi: _lowMidi,
                    highMidi: _highMidi,
                    comfortLow: comfortLow,
                    comfortHigh: comfortHigh,
                    bridgeLow: bridgeLow,
                    bridgeHigh: bridgeHigh,
                    homeMidi: home,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  _legendDot(UITheme.rose, 'Your Range'),
                  _legendDot(UITheme.green, 'Comfort Core'),
                  _legendDot(UITheme.yellow, 'Chest-to-Head Bridge'),
                  _legendDot(UITheme.blue, 'Home (${MusicTheory.midiToFullName(home)})'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        StorybookSoftButton(
          key: const Key('range_finder_play_btn'),
          label: _isPreparingAudio
              ? 'Loading…'
              : 'Play My Range (${MusicTheory.midiToFullName(_lowMidi)} → ${MusicTheory.midiToFullName(home)} → ${MusicTheory.midiToFullName(_highMidi)})',
          tintBg: UITheme.goldTint,
          textColor: UITheme.orangeShadow,
          fontSize: compact ? 13.5 : 14,
          height: 44,
          leading: const NavIconWidget('play', size: 16, color: UITheme.orangeShadow),
          expand: true,
          onPressed: _isPreparingAudio ? null : _playMyRange,
        ),
        if (_isPreparingAudio) ...[
          const SizedBox(height: 8),
          Center(
            child: audioLoadingBanner(
              label: 'Caching range preview…',
              progress: _audioLoadProgress,
              detail: _audioLoadDetail,
              onCancel: _cancelAudioPrep,
              compact: true,
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (veryNarrow) ...[
          lowTune,
          const SizedBox(height: 8),
          highTune,
        ] else
          Row(
            children: [
              Expanded(child: lowTune),
              const SizedBox(width: 10),
              Expanded(child: highTune),
            ],
          ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: UITheme.bodyBoldStyle(size: 11.5, color: UITheme.textMuted)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Pinned footer CTAs
  // ---------------------------------------------------------------------------

  Widget _buildFooter(bool compact, bool veryNarrow) {
    final btnH = compact ? 46.0 : 46.0;
    final fs = compact ? 14.5 : 15.0;

    if (_step == 1) {
      final candidateHome = (!_quietMode && _homeAnchor >= 36.0)
          ? _homeAnchor.round().clamp(38, 80)
          : _homeMidi;
      return Row(
        children: [
          StorybookOutlineButton(
            label: 'Cancel',
            textColor: UITheme.textMuted,
            fontSize: compact ? 13.5 : 14,
            height: btnH,
            radius: 14,
            onPressed: _cancel,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StorybookButton(
              key: const Key('range_finder_next_btn'),
              label: _quietMode
                  ? 'Next: Find Low Note →'
                  : 'Use ${MusicTheory.midiToFullName(candidateHome)} & Continue →',
              fillColor: UITheme.green,
              shadowColor: UITheme.greenShadow,
              fontSize: fs,
              height: btnH,
              expand: true,
              onPressed: () {
                _homeMidi = candidateHome;
                _homeCaptured = true;
                _lowMidi = candidateHome;
                _highMidi = candidateHome;
                _bestLowMidi = candidateHome;
                _bestHighMidi = candidateHome;
                AudioEngine.instance.playSfx('tap');
                _goToStep(2);
              },
            ),
          ),
        ],
      );
    }

    if (_step == 2) {
      return Row(
        children: [
          StorybookOutlineButton(
            key: const Key('range_finder_back_btn'),
            label: '← Back',
            textColor: UITheme.textMuted,
            fontSize: compact ? 13.5 : 14,
            height: btnH,
            radius: 14,
            onPressed: () => _goToStep(1),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StorybookButton(
              key: const Key('range_finder_confirm_low_btn'),
              label: "That's My Lowest ✓",
              fillColor: UITheme.green,
              shadowColor: UITheme.greenShadow,
              fontSize: fs,
              height: btnH,
              expand: true,
              onPressed: _confirmLowest,
            ),
          ),
        ],
      );
    }

    if (_step == 3) {
      return Row(
        children: [
          StorybookOutlineButton(
            key: const Key('range_finder_back_btn'),
            label: '← Back',
            textColor: UITheme.textMuted,
            fontSize: compact ? 13.5 : 14,
            height: btnH,
            radius: 14,
            onPressed: () => _goToStep(2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StorybookButton(
              key: const Key('range_finder_confirm_high_btn'),
              label: "That's My Highest ✓",
              fillColor: UITheme.green,
              shadowColor: UITheme.greenShadow,
              fontSize: fs,
              height: btnH,
              expand: true,
              onPressed: _confirmHighest,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        StorybookOutlineButton(
          key: const Key('range_finder_retest_btn'),
          label: 'Retest',
          textColor: UITheme.textMuted,
          fontSize: compact ? 13.5 : 14,
          height: btnH,
          radius: 14,
          onPressed: _retest,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StorybookButton(
            key: const Key('range_finder_save_btn'),
            label: 'Save & Apply',
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: compact ? 15 : 16,
            height: btnH,
            expand: true,
            onPressed: _saveAndApply,
          ),
        ),
      ],
    );
  }
}

/// Custom-painted Koriko parchment Vocal Range Bar showing:
/// - Piano octave anchor backdrop (C2–C6+)
/// - Singer's Full Range (`lowMidi..highMidi`) in dusty storybook rose
/// - Comfort Core (`comfortLow..comfortHigh`) in meadow sage green
/// - Chest-to-Head Bridge Zone (`bridgeLow..bridgeHigh`) in sunlit honey gold
/// - Comfortable Home marker diamond in seaside sky blue
class _VocalRangeBarPainter extends CustomPainter {
  _VocalRangeBarPainter({
    required this.lowMidi,
    required this.highMidi,
    required this.comfortLow,
    required this.comfortHigh,
    required this.bridgeLow,
    required this.bridgeHigh,
    required this.homeMidi,
  });

  final int lowMidi;
  final int highMidi;
  final int comfortLow;
  final int comfortHigh;
  final int bridgeLow;
  final int bridgeHigh;
  final int homeMidi;

  @override
  void paint(Canvas canvas, Size size) {
    final minScale = math.min(36, lowMidi - 2).toDouble();
    final maxScale = math.max(84, highMidi + 2).toDouble();
    final spanScale = math.max(12.0, maxScale - minScale);

    const padX = 14.0;
    final barW = math.max(40.0, size.width - padX * 2);
    final trackTop = 26.0;
    const trackH = 26.0;
    final trackRect = Rect.fromLTWH(padX, trackTop, barW, trackH);

    double xFor(double midi) =>
        padX + ((midi - minScale) / spanScale).clamp(0.0, 1.0) * barW;

    // 1. Warm parchment track backdrop
    final trackRRect = RRect.fromRectAndRadius(trackRect, const Radius.circular(13));
    canvas.drawRRect(trackRRect, Paint()..color = UITheme.bgSubtle);
    canvas.drawRRect(
      trackRRect,
      Paint()
        ..color = UITheme.borderSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 2. Subtle octave tick marks (C2, C3, C4, C5, C6, C7)
    final tickPaint = Paint()
      ..color = UITheme.borderSoft
      ..strokeWidth = 1.0;
    for (var m = 36; m <= 96; m += 12) {
      if (m < minScale || m > maxScale) continue;
      final tx = xFor(m.toDouble());
      canvas.drawLine(
        Offset(tx, trackRect.top + 3),
        Offset(tx, trackRect.bottom - 3),
        tickPaint,
      );
      CanvasText.paintInRect(
        canvas,
        MusicTheory.midiToFullName(m),
        Rect.fromCenter(center: Offset(tx, trackRect.bottom + 14), width: 34, height: 16),
        size: 10.5,
        color: UITheme.textMuted,
        weight: FontWeight.w700,
      );
    }

    // 3. Full personal range capsule (Rose)
    final xLow = xFor(lowMidi.toDouble());
    final xHigh = math.max(xLow + 14.0, xFor(highMidi.toDouble()));
    final fullRect = Rect.fromLTRB(xLow, trackTop + 2, xHigh, trackTop + trackH - 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fullRect, const Radius.circular(11)),
      Paint()..color = UITheme.rose.withValues(alpha: 0.88),
    );

    // 4. Comfort Core band (Sage Green)
    final xCL = xFor(comfortLow.toDouble());
    final xCH = math.max(xCL + 8.0, xFor(comfortHigh.toDouble()));
    final comfortRect = Rect.fromLTRB(xCL, trackTop + 5, xCH, trackTop + trackH - 5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(comfortRect, const Radius.circular(8)),
      Paint()..color = UITheme.green,
    );

    // 5. Chest-to-Head Bridge Zone (Sunlit Honey Gold)
    final xBL = xFor(bridgeLow.toDouble());
    final xBH = math.max(xBL + 6.0, xFor(bridgeHigh.toDouble()));
    final bridgeRect = Rect.fromLTRB(xBL, trackTop + 5, xBH, trackTop + trackH - 5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bridgeRect, const Radius.circular(7)),
      Paint()..color = UITheme.yellow,
    );

    // 6. Home Note marker diamond (Koriko Sky Blue)
    final xHome = xFor(homeMidi.toDouble());
    final cy = trackRect.center.dy;
    const r = 8.0;
    final diamond = Path()
      ..moveTo(xHome, cy - r)
      ..lineTo(xHome + r, cy)
      ..lineTo(xHome, cy + r)
      ..lineTo(xHome - r, cy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = UITheme.blue);
    canvas.drawPath(
      diamond,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 7. Crisp top endpoint note badges (Low & High)
    final loLbl = MusicTheory.midiToFullName(lowMidi);
    final hiLbl = MusicTheory.midiToFullName(highMidi);
    final loCenterX = xLow.clamp(22.0, size.width - 54.0);
    final hiCenterX = math.max(loCenterX + 38.0, xHigh).clamp(22.0, size.width - 22.0);
    CanvasText.paintInRect(
      canvas,
      loLbl,
      Rect.fromCenter(center: Offset(loCenterX, 11), width: 42, height: 18),
      size: 12,
      color: UITheme.roseShadow,
      display: true,
    );
    CanvasText.paintInRect(
      canvas,
      hiLbl,
      Rect.fromCenter(center: Offset(hiCenterX, 11), width: 42, height: 18),
      size: 12,
      color: UITheme.roseShadow,
      display: true,
    );
  }

  @override
  bool shouldRepaint(covariant _VocalRangeBarPainter old) =>
      old.lowMidi != lowMidi ||
      old.highMidi != highMidi ||
      old.comfortLow != comfortLow ||
      old.comfortHigh != comfortHigh ||
      old.bridgeLow != bridgeLow ||
      old.bridgeHigh != bridgeHigh ||
      old.homeMidi != homeMidi;
}
