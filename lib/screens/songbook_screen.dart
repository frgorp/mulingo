import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/songbook_catalog.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/sheet_music_import_dialog.dart';
import '../widgets/sheet_page_widget.dart';
import '../widgets/song_picker_dialog.dart';
import '../widgets/song_play_along_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/ukulele_fretboard_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

// ==============================================================================
// Global Songbook — 22+ playable songs across 4 levels & 8+ world cultures.
//
// Unified cream storybook stage card: song header + Choose Song / Import /
// Record / PLAY, collapsible secondary practice strip (`⚙ Options ▾` drawer on
// < 560dp phones), Scroll ↔ printed Page View, Two-Hand Piano (Both/RH/LH),
// Wait / Tempo / Step-by-Step (2-bar chunks 70% → 85% → 100%), 4-beat tempo
// Count-In, Speed 50–125%, A–B bar looper, live backing band, 3-stage reading
// cues, singer Key: Auto transposition, Real-Instrument Mic Stand, rhythm
// timing grading (ON BEAT! / EARLY / LATE) & the post-song Trouble-Bars Coach.
//
// Strictly enforces the 3-tier instrument notation policy:
//  - Voice: twilight vocal pitch lane ONLY (no staff) + PitchMeterWidget.
//  - Violin / Cello: sheet music + THIN pitch bar + bowed fingerboard.
//  - Set-pitch instruments: sheet music ONLY (no pitch bar) + instrument.
// ==============================================================================

class SongbookScreen extends StatefulWidget {
  const SongbookScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.pendingSongIdNotifier,
    this.onCelebrate,
  });

  final MulingoRouter router;

  /// When a non-null song id is pushed here the screen loads that song and
  /// resets the notifier back to `null`.
  final ValueNotifier<String?>? pendingSongIdNotifier;

  /// Optional confetti hook (song complete / step-by-step mastered).
  final VoidCallback? onCelebrate;

  static const double smallMobileBreakpoint = 560.0;
  static const List<double> speedSteps = [0.5, 0.65, 0.75, 0.85, 1.0, 1.1, 1.25];

  @override
  State<SongbookScreen> createState() => SongbookScreenState();
}

class SongbookScreenState extends State<SongbookScreen> with SingleTickerProviderStateMixin {
  // --- Constants -----------------------------------------------------------------
  static const double timingOnBeatWindow = 0.18; // beats
  static const double micLatencyCompSec = 0.06;
  static const int trailingChordGraceMs = 180;
  static const int chunkBars = 2;
  static const List<double> chunkSpeedStages = [0.70, 0.85, 1.00];
  static const double chunkPassTarget = 0.85;
  static const double stitchSpeed = 0.85;

  // --- Song / practice state -------------------------------------------------------
  String _songId = 'hot_cross_groove';
  bool _waitMode = true;
  double _speedMult = 1.0;
  bool _bandOn = true;
  bool _countInOn = true;
  int _cueStage = 0;
  bool _hideCues = false;
  String _viewMode = 'scroll';
  String _handMode = 'both';
  bool _userPickedHandMode = false;
  bool _didInitResponsiveHand = false;
  bool _keyAuto = true;
  int _keyShift = 0;
  bool _micStandOn = false;
  bool _showVirtualInst = false;
  bool _bridgePeekFingering = false;
  String _lastPracticeMode = AppState.practiceModeTouch;
  bool _optionsExpanded = false;
  bool _wasNarrow = false;

  /// Optional monotonic millisecond clock override for deterministic tests.
  @visibleForTesting
  int Function()? testNowMs;
  final Set<int> _graceMidis = {};
  int _graceUntilMs = 0;
  Map<String, dynamic>? _graceLhEvent;

  List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> _lhEvents = [];
  String _keySignature = 'C';
  String _timeSignature = '4/4';
  bool _preferFlats = false;
  int _beatsPerBar = 4;

  int _activeIdx = 0;
  int _lhActiveIdx = 0;
  bool _isPlaying = false;
  double _audioBeat = 0.0;
  double _currentBeat = -4.0;
  int _lastTick = -99;
  int _hits = 0;
  int _combo = 0;
  final Stopwatch _clock = Stopwatch()..start();
  int _micCooldownUntilMs = 0;

  int _timingOnBeat = 0;
  int _timingEarly = 0;
  int _timingLate = 0;
  double _timingErrSum = 0.0;
  bool _hitFromMic = false;

  bool _demoPlaying = false;
  bool _preparingAudio = false;
  int _prepToken = 0;
  String _prepLabel = 'Caching song audio…';
  double? _prepProgress;
  String? _prepDetail;
  AudioTrackSpec? _activeTrackSpec;
  double _trackOriginBeat = 0.0;
  double _trackBps = 1.6;
  bool _demoUsesTrack = false;
  bool _tempoUsesTrack = false;
  bool _tempoTrackHasLh = false;
  bool _tempoTrackHasRh = false;
  bool _micStarted = false;
  double _demoBeat = 0.0;
  double _demoEndBeat = 0.0;
  final Set<int> _demoRhTriggered = {};
  final Set<int> _demoLhTriggered = {};

  int _loopStartBar = -1;
  int _loopEndBar = -1;
  int _loopClickStep = 0;
  List<int> _troubleBars = [];
  final Map<int, int> _barErrors = {};

  bool _stepByStepOn = false;
  int _chunkIdx = 0;
  int _chunkSpeedStage = 0;
  int _chunkTotal = 0;
  bool _stitchActive = false;
  int _stitchEndBar = -1;
  int _stitchOfferBar = -1;
  bool _stepComplete = false;
  int _chunkPassWrong = 0;
  double _chunkLastAcc = -1.0;
  String _chunkStatusText = '';

  Map<String, dynamic>? _result;
  String _activeInstBuilt = '';
  String _lastVocalRangeSig = '';
  double _liveMidiFloat = -1.0;
  bool _liveDetected = false;

  // --- Controllers -------------------------------------------------------------------
  final SongPlayAlongController _lane = SongPlayAlongController();
  final PitchMeterController _meter = PitchMeterController();
  final ToneCoachController _tone = ToneCoachController();
  final ValueNotifier<int> _guideTick = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  StreamSubscription<MidiNoteEvent>? _midiSub;
  bool _visible = true;
  double _lastWidth = 1280.0;

  // ===================================================================================
  // Lifecycle
  // ===================================================================================

  @override
  void initState() {
    super.initState();
    final app = AppState.instance;
    _cueStage = app.cueStage;
    _hideCues = _cueStage >= AppState.cueStageSightRead;
    _lastPracticeMode = app.practiceInputMode;
    _micStandOn = _lastPracticeMode == AppState.practiceModeMic ||
        _lastPracticeMode == AppState.practiceModeMidi;
    _selectSong(_songId);
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    _midiSub = MidiInputEngine.instance.noteStream.listen(_onMidiNote);
    app.addListener(_onAppStateChanged);
    widget.pendingSongIdNotifier?.addListener(_onPendingSong);
    final pending = widget.pendingSongIdNotifier?.value;
    if (pending != null && pending.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onPendingSong());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    if (!_didInitResponsiveHand) {
      _didInitResponsiveHand = true;
      final w = MediaQuery.maybeSizeOf(context)?.width ?? 1280.0;
      if (w < SongbookScreen.smallMobileBreakpoint &&
          AppState.instance.practiceInputMode == AppState.practiceModeTouch &&
          !_userPickedHandMode) {
        _handMode = 'rh';
        _lane.handFocus = 'rh';
      }
    }
  }

  @override
  void didUpdateWidget(covariant SongbookScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pendingSongIdNotifier != widget.pendingSongIdNotifier) {
      oldWidget.pendingSongIdNotifier?.removeListener(_onPendingSong);
      widget.pendingSongIdNotifier?.addListener(_onPendingSong);
    }
  }

  @override
  void dispose() {
    _prepToken++;
    AppState.instance.removeListener(_onAppStateChanged);
    widget.pendingSongIdNotifier?.removeListener(_onPendingSong);
    _micSub?.cancel();
    _midiSub?.cancel();
    final wasSounding = _isPlaying || _demoPlaying || AudioEngine.instance.isTrackPlaying;
    final stopMic = _micStarted || MicPitchEngine.instance.isListening;
    _micStarted = false;
    _isPlaying = false;
    _demoPlaying = false;
    _preparingAudio = false;
    _activeTrackSpec = null;
    if (wasSounding || stopMic) {
      teardownLiveAudio(stopMic: stopMic, stopAudio: wasSounding, notifyAudio: false);
    }
    _ticker.dispose();
    _lane.dispose();
    _meter.dispose();
    _tone.dispose();
    _guideTick.dispose();
    super.dispose();
  }

  void _onPendingSong() {
    final n = widget.pendingSongIdNotifier;
    final id = n?.value;
    if (n == null || id == null || id.isEmpty || !mounted) return;
    n.value = null;
    selectSong(id);
  }

  String _vocalRangeSig() {
    final app = AppState.instance;
    final pr = app.getPersonalVocalRange();
    return '${app.vocalRangeId}:${pr['calibrated']}:${pr['low']}:${pr['high']}:${pr['comfortable_home']}';
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final app = AppState.instance;
    final vrChanged = _isVoice && _vocalRangeSig() != _lastVocalRangeSig;
    final modeChanged = app.practiceInputMode != _lastPracticeMode;
    if (app.activeInstrument != _activeInstBuilt ||
        app.cueStage != _cueStage ||
        modeChanged ||
        vrChanged) {
      refresh();
    }
  }

  void _setState(VoidCallback fn) {
    if (!mounted) {
      fn();
      return;
    }
    setState(fn);
  }

  void _bumpGuides() => _guideTick.value++;

  // ===================================================================================
  // Public API (UI + widget tests)
  // ===================================================================================

  String get songId => _songId;
  bool get isPlaying => _isPlaying;
  bool get isDemoPlaying => _demoPlaying;
  bool get isPreparingAudio => _preparingAudio;
  bool get waitMode => _waitMode;
  double get speed => _speedMult;
  bool get bandOn => _bandOn;
  bool get countInEnabled => _countInOn;
  int get cueStage => _cueStage;
  double get audioBeat => _audioBeat;
  double get currentBeat => _currentBeat;
  int get activeIdx => _activeIdx;
  int get lhActiveIdx => _lhActiveIdx;
  int get hits => _hits;
  int get totalMistakes => _barErrors.values.fold(0, (a, b) => a + b);
  int get keyShift => _keyShift;
  bool get keyAuto => _keyAuto;
  bool get isOptionsExpanded => _optionsExpanded;
  List<int> get troubleBars => List.unmodifiable(_troubleBars);
  Map<String, dynamic>? get lastResult => _result;
  SongPlayAlongController get laneController => _lane;
  List<Map<String, dynamic>> get events => _events;
  List<Map<String, dynamic>> get lhEvents => _lhEvents;
  int get loopStartBar => _loopStartBar;
  int get loopEndBar => _loopEndBar;

  String get _inst => AppState.instance.activeInstrument;
  bool get _isVoice => MusicTheory.getNotationMode(_inst) == MusicTheory.notationPitchBarOnly;

  void refresh() {
    final app = AppState.instance;
    final stageChanged = app.cueStage != _cueStage;
    final modeChanged = app.practiceInputMode != _lastPracticeMode;
    final vrChanged = _isVoice && _vocalRangeSig() != _lastVocalRangeSig;
    _setState(() {
      if (modeChanged) {
        _lastPracticeMode = app.practiceInputMode;
        _micStandOn = _lastPracticeMode == AppState.practiceModeMic ||
            _lastPracticeMode == AppState.practiceModeMidi;
        if (_micStandOn) _showVirtualInst = false;
      }
      if (stageChanged) {
        _cueStage = app.cueStage;
        _hideCues = _cueStage >= AppState.cueStageSightRead;
        _bridgePeekFingering = false;
      }
      if (_inst != _activeInstBuilt || vrChanged) {
        _bridgePeekFingering = false;
        stopSong();
        _reloadSongEvents();
      } else if (stageChanged) {
        _syncNotation();
      }
    });
    _syncActiveNoteGuides();
  }

  void selectSong(String id) => _setState(() => _selectSong(id));

  void setViewMode(String mode) {
    final clean = mode.trim().toLowerCase();
    _setState(() => _viewMode = clean == 'page' ? 'page' : 'scroll');
  }

  String get viewMode => _isVoice ? 'scroll' : _viewMode;

  void setHandMode(String mode) {
    final clean = mode.trim().toLowerCase();
    _userPickedHandMode = true;
    _setState(() {
      _handMode = (clean == 'rh' || clean == 'lh' || clean == 'both') ? clean : 'both';
      _syncNotation();
    });
    _syncActiveNoteGuides();
  }

  String get handMode => _handMode;

  void setLoopBars(int startB, int endB) {
    final total = _totalBars();
    if (startB < 0 || endB < 0 || total <= 0) {
      clearLoop();
      return;
    }
    _setState(() {
      _loopStartBar = math.min(startB, endB).clamp(0, total - 1);
      _loopEndBar = math.max(startB, endB).clamp(_loopStartBar, total - 1);
      _loopClickStep = 2;
      _syncNotation();
    });
  }

  void clearLoop() {
    _setState(() {
      _loopStartBar = -1;
      _loopEndBar = -1;
      _loopClickStep = 0;
      _syncNotation();
    });
  }

  void drillBars(int startBar, int endBar, [double speed = 0.75]) {
    if (!_isVoice) setViewMode('page');
    setLoopBars(startBar, endBar);
    _setState(() => _speedMult = speed.clamp(0.5, 1.25));
    startSong();
  }

  void setWaitMode(bool enabled) => _setState(() => _setWaitMode(enabled));

  void setCountInEnabled(bool enabled) => _setState(() => _countInOn = enabled);

  void setSpeed(double speed) => _setState(() => _speedMult = speed.clamp(0.5, 1.25));

  void setKeyAuto(bool enabled) {
    _setState(() {
      _keyAuto = enabled;
      stopSong();
      _reloadSongEvents();
    });
  }

  void setOptionsExpanded(bool expanded) => _setState(() => _optionsExpanded = expanded);

  bool get isMicStandMode =>
      _micStandOn && !_hideCues && MusicTheory.getNotationMode(_inst) != MusicTheory.notationPitchBarOnly;

  bool get isVirtualInstrumentCollapsed => isMicStandMode && !_showVirtualInst;

  void setMicStandMode(bool enabled) => _setState(() => _micStandOn = enabled);

  void setVirtualInstrumentVisible(bool show) => _setState(() => _showVirtualInst = show);

  /// Simulates a played note (touch, MIDI or mic) — handy for tests.
  void playMidi(int midi) => _handlePlayedMidi(midi);

  /// Auditions the notes of one bar (Page View measure tap).
  void playBarPreview(int barIdx) {
    if (_events.isEmpty && _lhEvents.isEmpty) return;
    final total = _totalBars();
    final b = barIdx.clamp(0, math.max(0, total - 1));
    final startBeat = (b * _beatsPerBar).toDouble();
    final endBeat = startBeat + _beatsPerBar;
    final song = SongbookCatalog.getSong(_songId);
    final secPerBeat = 60.0 / math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final tim = InstrumentRegistry.getModule(_inst).timbre;
    void fire(List<Map<String, dynamic>> list, double vol) {
      for (final ev in list) {
        final eb = NotationKit.eventBeat(ev);
        if (eb < startBeat - 0.02 || eb >= endBeat - 0.02 || NotationKit.isRestEvent(ev)) continue;
        final dur = (NotationKit.eventDur(ev) * secPerBeat * 0.9).clamp(0.16, 2.2).toDouble();
        final delay = (eb - startBeat) * secPerBeat;
        _playEventSound(ev, duration: dur, timbre: tim, volume: vol, delay: delay);
      }
    }

    if (_handMode != 'lh' || _lhEvents.isEmpty) fire(_events, 0.82);
    if (_lhEvents.isNotEmpty && _handMode != 'rh') fire(_lhEvents, 0.6);
  }

  // --- Step-by-Step chunking ---------------------------------------------------------

  void setStepByStepMode(bool enabled) {
    _setState(() {
      _stepByStepOn = enabled;
      _stepComplete = false;
      _stitchActive = false;
      _stitchOfferBar = -1;
      _chunkLastAcc = -1.0;
      _chunkStatusText = '';
      if (enabled) {
        _resetStepProgress();
      } else {
        _chunkIdx = 0;
        _chunkSpeedStage = 0;
        _loopStartBar = -1;
        _loopEndBar = -1;
        _loopClickStep = 0;
        _speedMult = 1.0;
        _setWaitMode(true);
      }
    });
  }

  bool get isStepByStepMode => _stepByStepOn;

  Map<String, dynamic> getStepChunkInfo() {
    final b = _chunkBounds(_chunkIdx);
    return {
      'enabled': _stepByStepOn,
      'chunk_idx': _chunkIdx,
      'chunk_total': _chunkTotal,
      'start_bar': b.$1,
      'end_bar': b.$2,
      'speed_stage': _chunkSpeedStage,
      'speed': _speedMult,
      'wait_mode': _waitMode,
      'loop_start_bar': _loopStartBar,
      'loop_end_bar': _loopEndBar,
      'stitch_active': _stitchActive,
      'stitch_end_bar': _stitchActive ? _stitchEndBar : -1,
      'stitch_offer_bar': _stitchOfferBar,
      'complete': _stepComplete,
      'target_accuracy': chunkPassTarget,
      'last_accuracy': _chunkLastAcc,
      'banner_text': _stepBannerText(),
      'status_text': _chunkStatusText,
    };
  }

  void setStepChunk(int idx) {
    if (!_stepByStepOn) return;
    _setState(() {
      if (_chunkTotal <= 0) _chunkTotal = _computeChunkTotal();
      _chunkIdx = idx.clamp(0, math.max(0, _chunkTotal - 1));
      _chunkSpeedStage = 0;
      _stitchActive = false;
      _stepComplete = false;
      _chunkStatusText = '';
      _applyChunkSettings();
    });
  }

  /// Grades a finished chunk pass and ramps speed / advances chunks. Returns
  /// `repeat` | `speed_up` | `next_chunk` | `stitch_done` | `complete` | `off`.
  String completeChunkPass(double accuracy) {
    if (!_stepByStepOn) return 'off';
    final acc = accuracy.clamp(0.0, 1.0).toDouble();
    final pct = (acc * 100.0).round();
    String outcome;
    _chunkLastAcc = acc;
    if (acc < chunkPassTarget - 0.0001) {
      _chunkStatusText = 'Last pass: $pct% — one more time to reach 85%!';
      outcome = 'repeat';
    } else if (_stitchActive) {
      _stitchActive = false;
      _stitchOfferBar = -1;
      _chunkStatusText = 'Stitched! $pct% — back to Chunk ${_chunkIdx + 1}.';
      _applyChunkSettings();
      outcome = 'stitch_done';
    } else if (_chunkSpeedStage < chunkSpeedStages.length - 1) {
      _chunkSpeedStage += 1;
      _chunkStatusText =
          'Last pass: $pct% — speeding up to ${(chunkSpeedStages[_chunkSpeedStage] * 100.0).round()}%!';
      _applyChunkSettings();
      outcome = 'speed_up';
    } else if (_chunkIdx + 1 >= _chunkTotal) {
      _stepComplete = true;
      _stitchOfferBar = -1;
      _chunkStatusText = 'Last pass: $pct% — every chunk learned!';
      _loopStartBar = -1;
      _loopEndBar = -1;
      _loopClickStep = 0;
      _speedMult = 1.0;
      _setWaitMode(false);
      outcome = 'complete';
    } else {
      final finishedEnd = _chunkBounds(_chunkIdx).$2;
      _chunkIdx += 1;
      _chunkSpeedStage = 0;
      _stitchOfferBar = _chunkIdx >= 2 ? finishedEnd : -1;
      _chunkStatusText = 'Chunk mastered at $pct%! On to Chunk ${_chunkIdx + 1}.';
      _applyChunkSettings();
      outcome = 'next_chunk';
    }
    _setState(() {});
    return outcome;
  }

  void startStitchPass() {
    if (!_stepByStepOn || _stitchOfferBar < 1) return;
    _setState(() {
      _stitchActive = true;
      _stitchEndBar = _stitchOfferBar;
      _stepComplete = false;
      _chunkStatusText = 'Stitch pass: play Bars 1–${_stitchEndBar + 1} in one go!';
      _applyChunkSettings();
    });
  }

  int _computeChunkTotal() => math.max(1, (_totalBars() / chunkBars).ceil());

  (int, int) _chunkBounds(int idx) {
    final totalBars = math.max(1, _totalBars());
    final s = (idx * chunkBars).clamp(0, totalBars - 1);
    final e = math.min(s + chunkBars - 1, totalBars - 1);
    return (s, e);
  }

  void _resetStepProgress() {
    _chunkTotal = _computeChunkTotal();
    _chunkIdx = 0;
    _chunkSpeedStage = 0;
    _stitchActive = false;
    _stitchOfferBar = -1;
    _stepComplete = false;
    _applyChunkSettings();
  }

  void _applyChunkSettings() {
    if (!_stepByStepOn || _stepComplete) return;
    final totalBars = math.max(1, _totalBars());
    if (_stitchActive) {
      _loopStartBar = 0;
      _loopEndBar = _stitchEndBar.clamp(0, totalBars - 1);
      _speedMult = stitchSpeed;
      _setWaitMode(false);
    } else {
      final b = _chunkBounds(_chunkIdx);
      _loopStartBar = b.$1;
      _loopEndBar = b.$2;
      final stage = _chunkSpeedStage.clamp(0, chunkSpeedStages.length - 1);
      _speedMult = chunkSpeedStages[stage];
      _setWaitMode(stage == 0);
    }
    _loopClickStep = 2;
    _syncNotation();
  }

  double _computeChunkPassAccuracy() {
    if (!_hasValidLoop) return 0.0;
    final startBeat = (_loopStartBar * _beatsPerBar).toDouble();
    final endBeat = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
    final list = _isLhOnlyFocus ? _lhEvents : _events;
    int notes = 0, hits = 0;
    for (final ev in list) {
      if (NotationKit.isRestEvent(ev)) continue;
      final eb = NotationKit.eventBeat(ev);
      if (eb < startBeat - 0.02 || eb >= endBeat - 0.02) continue;
      notes++;
      if (ev['hit'] == true) hits++;
    }
    if (notes <= 0) return 1.0;
    return (hits / (notes + _chunkPassWrong)).clamp(0.0, 1.0).toDouble();
  }

  void _onLoopPassComplete() {
    if (!_stepByStepOn) {
      _wrapToLoopStart();
      return;
    }
    final outcome = completeChunkPass(_computeChunkPassAccuracy());
    _chunkPassWrong = 0;
    if (outcome == 'complete') {
      stopSong();
      AudioEngine.instance.playSfx('fanfare');
      widget.onCelebrate?.call();
      return;
    }
    if (outcome != 'repeat') AudioEngine.instance.playSfx('tap');
    _wrapToLoopStart(restartTrack: false);
    if (!_waitMode && _hasValidLoop) {
      // Gentle 1-bar count-in before every Tempo pass.
      AudioEngine.instance.stopTrack();
      final playStart = (_loopStartBar * _beatsPerBar).toDouble();
      final endB = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
      final countInBeats = _countInOn ? _beatsPerBar.toDouble() : 0.0;
      final mod = InstrumentRegistry.getModule(_inst);
      final spec = _buildTempoBackingTrackSpec(
        playStart: playStart,
        endBeat: endB,
        countInBeats: countInBeats,
      );
      final song = SongbookCatalog.getSong(_songId);
      final bps = (math.max(45.0, _num(song['bpm'], 96) * _speedMult)) / 60.0;
      final lagBeats = AudioEngine.instance.outputLatencySec * bps;
      _audioBeat = playStart - countInBeats;
      _currentBeat = _audioBeat - lagBeats;
      _lastTick = _audioBeat.floor() - 1;
      _activeTrackSpec = spec;
      _trackOriginBeat = playStart - countInBeats;
      _trackBps = bps;
      _tempoUsesTrack = true;
      _tempoTrackHasLh = _handMode == 'rh' && _bandOn && mod.supportsTwoHand && _lhEvents.isNotEmpty;
      _tempoTrackHasRh = _isLhOnlyFocus && _bandOn;
      _syncNotation();
      if (AudioEngine.instance.isTrackPrepared(spec)) {
        unawaited(AudioEngine.instance.playPreparedTrack(spec));
      } else {
        final token = ++_prepToken;
        _setState(() {
          _preparingAudio = true;
          _prepLabel = 'Caching chunk audio…';
          _prepProgress = 0.0;
          _prepDetail = 'Preparing audio';
        });
        _syncTicker();
        unawaited(AudioEngine.instance
            .prepareTrack(
              spec,
              interactiveTimbres: [mod.timbre],
              includeDrums: _bandOn,
              includeClick: true,
              includeBass: _bandOn,
              onProgress: (p, st) => _onPrepProgress(token, p, st),
              isCancelled: () => !mounted || token != _prepToken,
            )
            .then((ok) {
          if (!mounted || token != _prepToken) return;
          _setState(() {
            _preparingAudio = false;
            _prepProgress = null;
            _prepDetail = null;
          });
          if (!ok || !_isPlaying) return;
          unawaited(AudioEngine.instance.playPreparedTrack(spec));
          _syncTicker();
        }));
      }
    }
    _syncTicker();
  }

  void _stepGoChunk(int delta) {
    if (!_stepByStepOn) return;
    var target = _chunkIdx + delta;
    if (_stepComplete) target = delta < 0 ? _chunkTotal - 1 : 0;
    setStepChunk(target);
    AudioEngine.instance.playSfx('tap');
    if (_isPlaying) startSong();
  }

  String _stepBannerText() {
    if (!_stepByStepOn) return '';
    if (_stepComplete) return 'Step-by-Step · All $_chunkTotal chunks learned! · Tap PLAY for the full song';
    final pct = (_speedMult * 100.0).round();
    if (_stitchActive) return 'Step-by-Step · Stitch Bars 1–${_stitchEndBar + 1} · $pct% Speed · Target ≥85%';
    final b = _chunkBounds(_chunkIdx);
    final barsTxt = b.$1 == b.$2 ? 'Bar ${b.$1 + 1}' : 'Bars ${b.$1 + 1}–${b.$2 + 1}';
    return 'Step-by-Step · Chunk ${_chunkIdx + 1}/${math.max(1, _chunkTotal)} ($barsTxt) · $pct% Speed · Target ≥85%';
  }

  void _setWaitMode(bool enabled) {
    _waitMode = enabled;
    _syncNotation();
  }

  // --- Rhythm timing grading -----------------------------------------------------------

  void _resetTimingStats() {
    _timingOnBeat = 0;
    _timingEarly = 0;
    _timingLate = 0;
    _timingErrSum = 0.0;
  }

  /// |err| <= 0.18 beat = ON BEAT!, negative = EARLY, positive = LATE.
  String gradeHitTiming(double targetBeat) {
    double beatErr = _currentBeat - targetBeat;
    if (_hitFromMic) {
      final song = SongbookCatalog.getSong(_songId);
      final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
      beatErr -= micLatencyCompSec * (bpm / 60.0);
    }
    _timingErrSum += beatErr;
    String label = 'ON BEAT!';
    Color col = UITheme.green;
    if (beatErr.abs() <= timingOnBeatWindow) {
      _timingOnBeat++;
    } else if (beatErr < 0.0) {
      _timingEarly++;
      label = 'EARLY';
      col = UITheme.yellowShadow;
    } else {
      _timingLate++;
      label = 'LATE';
      col = UITheme.orange;
    }
    _lane.triggerTimingFeedback(label, col);
    return label;
  }

  Map<String, dynamic> getTimingSummary() {
    final total = _timingOnBeat + _timingEarly + _timingLate;
    final pct = total > 0 ? _timingOnBeat * 100.0 / total : 0.0;
    final avg = total > 0 ? _timingErrSum / total : 0.0;
    String tip = 'Switch to Tempo mode to measure your rhythm precision!';
    if (total > 0) {
      if (pct >= 80.0) {
        tip = 'Great groove! Rock-steady timing!';
      } else if (_timingEarly > _timingLate || (_timingEarly == _timingLate && avg < 0.0)) {
        tip = 'Slightly early — relax into the snare beat!';
      } else {
        tip = 'Slightly late — anticipate the barline!';
      }
    }
    return {
      'total': total,
      'on_beat': _timingOnBeat,
      'early': _timingEarly,
      'late': _timingLate,
      'on_beat_pct': pct,
      'avg_offset_beats': avg,
      'tip': tip,
    };
  }

  // ===================================================================================
  // Song loading & notation sync
  // ===================================================================================

  static double _num(dynamic v, num fallback) => v is num ? v.toDouble() : fallback.toDouble();

  bool get _hasValidLoop => _loopStartBar >= 0 && _loopEndBar >= _loopStartBar;

  bool get _isLhOnlyFocus =>
      InstrumentRegistry.getModule(_inst).supportsTwoHand && _handMode == 'lh' && _lhEvents.isNotEmpty;

  int _totalBars() {
    final bpb = math.max(2, _beatsPerBar);
    double maxEnd = 0.0;
    for (final ev in _events) {
      maxEnd = math.max(maxEnd, NotationKit.eventBeat(ev) + NotationKit.eventDur(ev));
    }
    for (final ev in _lhEvents) {
      maxEnd = math.max(maxEnd, NotationKit.eventBeat(ev) + NotationKit.eventDur(ev));
    }
    return math.max(1, (math.max(0.001, maxEnd - 0.001) / bpb).ceil());
  }

  int _skipRestsFrom(List<Map<String, dynamic>> list, int start) {
    var idx = math.max(0, start);
    while (idx < list.length && NotationKit.isRestEvent(list[idx])) {
      idx++;
    }
    return idx;
  }

  int _firstPlayableIndexAtBeat(List<Map<String, dynamic>> list, double target) {
    for (var i = 0; i < list.length; i++) {
      final ev = list[i];
      if (NotationKit.isRestEvent(ev)) continue;
      if (NotationKit.eventBeat(ev) >= target - 0.02) return i;
    }
    return list.length;
  }

  void _selectSong(String id) {
    stopSong();
    _songId = id;
    _result = null;
    _loopStartBar = -1;
    _loopEndBar = -1;
    _loopClickStep = 0;
    _troubleBars = [];
    _barErrors.clear();
    _reloadSongEvents();
    if (_stepByStepOn) _resetStepProgress();
  }

  void _reloadSongEvents() {
    final inst = _inst;
    final mod = InstrumentRegistry.getModule(inst);
    final song = SongbookCatalog.getSong(_songId);
    var rh = SongbookCatalog.buildPlayableEvents(_songId, inst);
    var lh = mod.supportsTwoHand ? SongbookCatalog.buildLhEvents(_songId, inst) : <Map<String, dynamic>>[];

    _keyShift = 0;
    if (mod.notationMode == MusicTheory.notationPitchBarOnly && _keyAuto) {
      final range = AppState.instance.getPersonalVocalRange();
      final midis = <int>[
        for (final ev in rh)
          if (!NotationKit.isRestEvent(ev)) NotationKit.eventMidi(ev),
      ];
      _keyShift = VocalCoachAnalyzer.computeOptimalTranspose(
          midis, (range['low'] as num).toInt(), (range['high'] as num).toInt(),
          maxShift: 24);
      if (_keyShift != 0) rh = _transpose(rh, _keyShift);
    }

    _keySignature = '${song['key_signature'] ?? 'C'}';
    _timeSignature = '${song['time_signature'] ?? '4/4'}';
    _beatsPerBar = math.max(2, _num(song['beats_per_bar'], 4).toInt());
    final ks = MusicTheory.getKeySignatureInfo(_keySignature);
    _preferFlats = song['prefer_flats'] == true || ks['prefer_flats'] == true || mod.preferFlats;

    _activeInstBuilt = inst;
    _lastVocalRangeSig = _vocalRangeSig();
    _liveMidiFloat = -1.0;
    _liveDetected = false;
    _meter.setTargetMidi(-1, instrumentId: inst);
    _meter.preferFlats = _preferFlats;
    _meter.toleranceCents = mod.notationMode == MusicTheory.notationPitchBarOnly ? 30 : 22;
    _tone.reset();
    _lane.setInstrument(inst);
    _lane.setSong(
      events: rh,
      lhEvents: lh,
      keySignature: _keySignature,
      timeSignature: _timeSignature,
      beatsPerBar: _beatsPerBar,
      preferFlats: _preferFlats,
      displayOctaveShift: mod.writtenStaffMidiOffset,
      levelNum: _num(song['level'], 1).toInt(),
      cultureText: '${song['culture'] ?? ''}'.split(' /').first,
    );
    _events = _lane.events;
    _lhEvents = _lane.lhEvents;
    for (final ev in [..._events, ..._lhEvents]) {
      ev['hit'] = false;
      ev['hit_midis'] = <int>[];
      ev['missed'] = false;
      ev['guide_played'] = false;
    }
    _clearGraceWindow();
    _activeIdx = _skipRestsFrom(_events, 0);
    _lhActiveIdx = _skipRestsFrom(_lhEvents, 0);
    _hits = 0;
    _combo = 0;
    _currentBeat = 0.0;
    _syncNotation();
    _syncActiveNoteGuides();
  }

  static List<Map<String, dynamic>> _transpose(List<Map<String, dynamic>> list, int shift) {
    return [
      for (final ev in list)
        () {
          final c = Map<String, dynamic>.from(ev);
          if (!NotationKit.isRestEvent(c)) {
            c['midi'] = NotationKit.eventMidi(c) + shift;
            final ms = c['midis'];
            if (ms is List) c['midis'] = [for (final m in ms) m is num && m >= 0 ? m.toInt() + shift : m];
          }
          return c;
        }(),
    ];
  }

  void _syncNotation() {
    final c = _lane;
    final mod = InstrumentRegistry.getModule(_inst);
    c.setCueStage(_cueStage);
    c.colorNotes = _cueStage == AppState.cueStageGuided && AppState.instance.colorKeysEnabled;
    c.keySignature = _keySignature;
    c.timeSignature = _timeSignature;
    c.preferFlats = _preferFlats;
    c.displayOctaveShift = mod.writtenStaffMidiOffset;
    c.beatsPerBar = _beatsPerBar;
    c.handFocus = _handMode;
    c.isRunning = _isPlaying || _demoPlaying;
    c.waitMode = _waitMode && !_demoPlaying;
    c.setStats(hits: _hits, combo: _combo);
    if (_hasValidLoop) {
      c.setLoopBars(_loopStartBar, _loopEndBar);
    } else {
      c.clearLoop();
    }
    c.setPlayhead(_currentBeat, activeIdx: _activeIdx);
  }

  int _currentTargetMidi() {
    if (_isLhOnlyFocus) {
      final l = _skipRestsFrom(_lhEvents, _lhActiveIdx);
      return l < _lhEvents.length ? NotationKit.eventMidi(_lhEvents[l], -1) : -1;
    }
    final r = _skipRestsFrom(_events, _activeIdx);
    return r < _events.length ? NotationKit.eventMidi(_events[r], -1) : -1;
  }

  Map<String, dynamic>? _currentEvent() {
    final idx = _skipRestsFrom(_events, _activeIdx);
    return idx < _events.length ? _events[idx] : null;
  }

  int _nowMs() => testNowMs?.call() ?? _clock.elapsedMilliseconds;

  void _clearGraceWindow() {
    _graceMidis.clear();
    _graceUntilMs = 0;
    _graceLhEvent = null;
  }

  void _recordGraceWindow(Iterable<int> midis, {Map<String, dynamic>? lhEvent}) {
    _graceMidis
      ..clear()
      ..addAll(midis);
    _graceUntilMs = _nowMs() + trailingChordGraceMs;
    _graceLhEvent = lhEvent;
  }

  static List<int> _hitMidisOf(Map<String, dynamic> ev) {
    final raw = ev['hit_midis'];
    if (raw is List<int>) return raw;
    final list = <int>[
      if (raw is List)
        for (final r in raw)
          if (r is num) r.toInt(),
    ];
    ev['hit_midis'] = list;
    return list;
  }

  static List<int> _remainingMidis(Map<String, dynamic> ev) {
    final targets = NotationKit.eventMidis(ev);
    if (targets.length <= 1) return targets;
    final hit = _hitMidisOf(ev);
    final rem = [
      for (final m in targets)
        if (!hit.contains(m)) m,
    ];
    return rem.isEmpty ? targets : rem;
  }

  static bool _midiMatchesTarget(int playedMidi, int targetMidi, {required bool exactOctave}) {
    if (playedMidi == targetMidi) return true;
    if (exactOctave) return false;
    return MusicTheory.posMod(playedMidi, 12) == MusicTheory.posMod(targetMidi, 12);
  }

  static int? _matchUnhitTarget(int playedMidi, Map<String, dynamic> ev, {required bool exactOctave}) {
    final targets = NotationKit.eventMidis(ev);
    final hit = _hitMidisOf(ev);
    for (final t in targets) {
      if (!hit.contains(t) && playedMidi == t) return t;
    }
    if (!exactOctave) {
      for (final t in targets) {
        if (!hit.contains(t) && MusicTheory.posMod(playedMidi, 12) == MusicTheory.posMod(t, 12)) {
          return t;
        }
      }
    }
    return null;
  }

  static bool _matchesAlreadyHit(int playedMidi, Map<String, dynamic> ev, {required bool exactOctave}) {
    final hit = _hitMidisOf(ev);
    for (final t in hit) {
      if (_midiMatchesTarget(playedMidi, t, exactOctave: exactOctave)) return true;
    }
    return false;
  }

  bool _consumeGraceMidi(int midi, {required bool exactOctave}) {
    if (_graceMidis.isEmpty || _nowMs() > _graceUntilMs) return false;
    final ok = _graceMidis.any((m) => _midiMatchesTarget(midi, m, exactOctave: exactOctave));
    if (!ok) return false;
    final lh = _graceLhEvent;
    if (lh != null && lh['hit'] != true) {
      final matched = _matchUnhitTarget(midi, lh, exactOctave: exactOctave);
      if (matched != null) {
        final hit = _hitMidisOf(lh);
        if (!hit.contains(matched)) hit.add(matched);
        final all = NotationKit.eventMidis(lh);
        if (all.every(hit.contains)) lh['hit'] = true;
      }
    }
    return true;
  }

  List<int> _pianoGuides() {
    if (_cueStage != AppState.cueStageGuided && !_demoPlaying) return const [];
    if (_isLhOnlyFocus) {
      final l = _skipRestsFrom(_lhEvents, _lhActiveIdx);
      return l < _lhEvents.length ? _remainingMidis(_lhEvents[l]) : const [];
    }
    final cur = _currentEvent();
    if (cur == null) return const [];
    final guides = [..._remainingMidis(cur)];
    final tb = NotationKit.eventBeat(cur);
    if (_handMode == 'both' && _lhEvents.isNotEmpty) {
      for (final lh in _lhEvents) {
        if (NotationKit.isRestEvent(lh) || (!_demoPlaying && lh['hit'] == true)) continue;
        if ((NotationKit.eventBeat(lh) - tb).abs() < 0.12) {
          for (final m in _remainingMidis(lh)) {
            if (!guides.contains(m)) guides.add(m);
          }
          break;
        }
      }
    }
    return guides;
  }

  void _syncActiveNoteGuides() {
    final tm = _currentTargetMidi();
    _meter.setTargetMidi(tm, instrumentId: _inst);
    _bumpGuides();
  }

  (int, int) _pianoRange() {
    int minM = 999;
    int maxM = -1;
    void scan(List<Map<String, dynamic>> list) {
      for (final ev in list) {
        if (NotationKit.isRestEvent(ev)) continue;
        for (final m in NotationKit.eventMidis(ev)) {
          if (m < minM) minM = m;
          if (m > maxM) maxM = m;
        }
      }
    }

    if (_handMode != 'lh' || _lhEvents.isEmpty) scan(_events);
    if (_handMode != 'rh' && _lhEvents.isNotEmpty) scan(_lhEvents);
    if (minM > maxM) return (48, 76);

    int snapLo(int m) => MusicTheory.isBlackKey(m) ? math.max(24, m - 1) : m;
    int snapHi(int m) => MusicTheory.isBlackKey(m) ? math.min(96, m + 1) : m;

    if (_handMode == 'lh' && _lhEvents.isNotEmpty) {
      final lo = snapLo(math.min(36, minM).clamp(24, 60));
      final hi = snapHi(math.max(_lastWidth >= 760.0 ? 64 : 60, maxM).clamp(lo + 12, 84));
      return (lo, hi);
    }
    final defaultLo = (_handMode == 'both' && _lhEvents.isNotEmpty) ? 43 : 48;
    final lo = snapLo(math.min(defaultLo, minM).clamp(28, 60));
    final hi = snapHi(math.max(76, maxM).clamp(lo + 12, 88));
    return (lo, hi);
  }

  // ===================================================================================
  // Transport & Full-Track Audio Pre-Caching
  // ===================================================================================

  bool _shouldUseMicForPlay() {
    final mod = InstrumentRegistry.getModule(_inst);
    return _hideCues || mod.usesMicByDefault || isMicStandMode;
  }

  void _startMicIfNeeded() {
    if (!_shouldUseMicForPlay()) return;
    _micStarted = true;
    MicPitchEngine.instance.clearSuppression();
    unawaited(MicPitchEngine.instance.startListening(instrumentId: _inst).catchError((_) => false));
  }

  void _onPrepProgress(int token, double progress, String stage) {
    if (!mounted || token != _prepToken) return;
    final prev = _prepProgress;
    if (prev != null && (progress - prev).abs() < 0.01 && stage == _prepDetail) return;
    safeSetState(this, () {
      _prepProgress = progress;
      _prepDetail = stage;
    });
  }

  void _appendEventToTrack(
    List<AudioTrackEvent> out,
    Map<String, dynamic> ev, {
    required double startSec,
    required double durationSec,
    required String timbre,
    required double volume,
    double strumStep = 0.01,
  }) {
    final ms = NotationKit.eventMidis(ev);
    if (ms.isEmpty) return;
    if (ms.length >= 2) {
      final vel = volume / math.max(1.0, math.sqrt(ms.length) * 0.65);
      for (var i = 0; i < ms.length; i++) {
        out.add(AudioTrackEvent(
          startSec: startSec + i * strumStep,
          durationSec: durationSec,
          midi: ms[i],
          timbre: timbre,
          volume: vel,
          kind: 'note',
        ));
      }
    } else {
      out.add(AudioTrackEvent(
        startSec: startSec,
        durationSec: durationSec,
        midi: ms.first,
        timbre: timbre,
        volume: volume,
        kind: 'note',
      ));
    }
  }

  double _maxSongEndBeat() {
    var maxSong = 0.0;
    for (final ev in [..._events, ..._lhEvents]) {
      maxSong = math.max(maxSong, NotationKit.eventBeat(ev) + NotationKit.eventDur(ev));
    }
    return maxSong;
  }

  AudioTrackSpec _buildDemoTrackSpec({required double startBeat, required double endBeat}) {
    final mod = InstrumentRegistry.getModule(_inst);
    final tim = mod.timbre;
    final song = SongbookCatalog.getSong(_songId);
    final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final secPerBeat = 60.0 / bpm;
    final out = <AudioTrackEvent>[];

    void addTrack(
      List<Map<String, dynamic>> list, {
      required double minDur,
      required double maxDur,
      required double volume,
      required double strumStep,
    }) {
      for (final ev in list) {
        if (NotationKit.isRestEvent(ev)) continue;
        final eb = NotationKit.eventBeat(ev);
        if (eb < startBeat - 0.02 || eb >= endBeat - 0.02) continue;
        final startSec = math.max(0.0, (eb - startBeat) * secPerBeat);
        final dur = (NotationKit.eventDur(ev) * secPerBeat * 0.92).clamp(minDur, maxDur).toDouble();
        _appendEventToTrack(
          out,
          ev,
          startSec: startSec,
          durationSec: dur,
          timbre: tim,
          volume: volume,
          strumStep: strumStep,
        );
      }
    }

    if (_handMode != 'lh' || _lhEvents.isEmpty) {
      addTrack(_events, minDur: 0.16, maxDur: 2.2, volume: 0.82, strumStep: 0.01);
    }
    if (mod.supportsTwoHand && _lhEvents.isNotEmpty && _handMode != 'rh') {
      addTrack(_lhEvents, minDur: 0.18, maxDur: 2.4, volume: 0.62, strumStep: 0.012);
    }

    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, (endBeat - startBeat) * secPerBeat),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  AudioTrackSpec _buildTempoBackingTrackSpec({
    required double playStart,
    required double endBeat,
    required double countInBeats,
  }) {
    final mod = InstrumentRegistry.getModule(_inst);
    final tim = mod.timbre;
    final song = SongbookCatalog.getSong(_songId);
    final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final secPerBeat = 60.0 / bpm;
    final bpb = math.max(1, _beatsPerBar);
    final originBeat = playStart - countInBeats;
    final out = <AudioTrackEvent>[];

    // 1. Count-in clicks before playStart.
    if (countInBeats > 0.01) {
      final steps = countInBeats.round();
      for (var s = 0; s < steps; s++) {
        final beat = originBeat + s;
        final rem = math.max(1, (playStart - beat).ceil());
        final accent = rem == 4 || s == 0;
        out.add(AudioTrackEvent(
          startSec: s * secPerBeat,
          durationSec: 0.055,
          timbre: 'click',
          volume: accent ? 0.75 : 0.50,
          kind: 'click',
          accent: accent,
        ));
      }
    }

    // 2. Backing drums + bassline on every beat.
    if (_bandOn) {
      final firstTick = playStart.floor();
      final lastTick = endBeat.ceil();
      var chordCursor = 0;
      for (var tick = firstTick; tick < lastTick; tick++) {
        if (tick < playStart - 0.001) continue;
        final tSec = math.max(0.0, (tick - originBeat) * secPerBeat);
        final beatInBar = MusicTheory.posMod(tick, bpb);
        if (beatInBar == 0) {
          out.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: 0.16,
            timbre: 'kick',
            volume: 0.72,
            kind: 'drum',
          ));
          while (chordCursor + 1 < _events.length &&
              NotationKit.eventBeat(_events[chordCursor + 1]) <= tick + 0.02) {
            chordCursor++;
          }
          if (chordCursor < _events.length) {
            final ch = MusicTheory.chordSymbolToMidis('${_events[chordCursor]['chord'] ?? 'C'}', 3);
            if (ch.isNotEmpty) {
              out.add(AudioTrackEvent(
                startSec: tSec,
                durationSec: 0.9,
                midi: ch.first - 12,
                timbre: 'bass',
                volume: 0.58,
                kind: 'note',
              ));
            }
          }
        } else if (beatInBar == 2 || (bpb == 3 && beatInBar == 1)) {
          out.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: 0.14,
            timbre: 'snare',
            volume: 0.50,
            kind: 'drum',
          ));
        } else {
          out.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: 0.05,
            timbre: 'hihat',
            volume: 0.42 * 0.55,
            kind: 'drum',
          ));
        }
      }

      // 3. Deterministic LH accompaniment when player focuses on RH only.
      if (_handMode == 'rh' && mod.supportsTwoHand && _lhEvents.isNotEmpty) {
        for (final ev in _lhEvents) {
          if (NotationKit.isRestEvent(ev)) continue;
          final lb = NotationKit.eventBeat(ev);
          if (lb < playStart - 0.02 || lb >= endBeat - 0.02) continue;
          final tSec = math.max(0.0, (lb - originBeat) * secPerBeat);
          final dur = (NotationKit.eventDur(ev) * secPerBeat * 0.85).clamp(0.2, 2.0).toDouble();
          _appendEventToTrack(out, ev, startSec: tSec, durationSec: dur, timbre: tim, volume: 0.40);
        }
      }

      // 4. Deterministic RH melody backing when player focuses on LH only.
      if (_isLhOnlyFocus) {
        for (final ev in _events) {
          if (NotationKit.isRestEvent(ev)) continue;
          final eb = NotationKit.eventBeat(ev);
          if (eb < playStart - 0.02 || eb >= endBeat - 0.02) continue;
          final tSec = math.max(0.0, (eb - originBeat) * secPerBeat);
          out.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: 0.35,
            midi: NotationKit.eventMidi(ev),
            timbre: tim,
            volume: 0.36,
            kind: 'note',
          ));
        }
      }
    }

    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, (endBeat - originBeat) * secPerBeat),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareTrackAndLaunch({
    required AudioTrackSpec spec,
    List<String> interactiveTimbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
    bool startMicDuringLoad = false,
    required String label,
    required VoidCallback onReady,
  }) {
    final token = ++_prepToken;
    if (startMicDuringLoad) _startMicIfNeeded();
    final trackReady = AudioEngine.instance.isTrackPrepared(spec);
    final interactiveReady = (interactiveTimbres.isEmpty && !includeDrums && !includeClick && !includeBass) ||
        AudioEngine.instance.isPlaybackPrepared(
          timbres: interactiveTimbres,
          includeDrums: includeDrums,
          includeClick: includeClick,
          includeBass: includeBass,
        );
    if (trackReady && interactiveReady) {
      if (_preparingAudio) {
        _setState(() {
          _preparingAudio = false;
          _prepProgress = null;
          _prepDetail = null;
        });
      }
      onReady();
      return;
    }
    _setState(() {
      _preparingAudio = true;
      _prepLabel = label;
      _prepProgress = 0.0;
      _prepDetail = 'Preparing audio';
    });
    unawaited(AudioEngine.instance
        .prepareTrack(
          spec,
          interactiveTimbres: interactiveTimbres,
          includeDrums: includeDrums,
          includeClick: includeClick,
          includeBass: includeBass,
          onProgress: (p, st) => _onPrepProgress(token, p, st),
          isCancelled: () => !mounted || token != _prepToken,
        )
        .then((ok) {
      if (!mounted || token != _prepToken) return;
      _setState(() {
        _preparingAudio = false;
        _prepProgress = null;
        _prepDetail = null;
      });
      if (!ok) {
        if (startMicDuringLoad && _micStarted) {
          _micStarted = false;
          teardownLiveAudio(stopMic: true);
        }
        return;
      }
      onReady();
    }));
  }

  void _prepareInteractiveAndLaunch({
    required List<String> timbres,
    bool startMicDuringLoad = false,
    required String label,
    required VoidCallback onReady,
  }) {
    final token = ++_prepToken;
    if (startMicDuringLoad) _startMicIfNeeded();
    if (AudioEngine.instance.isPlaybackPrepared(timbres: timbres)) {
      if (_preparingAudio) {
        _setState(() {
          _preparingAudio = false;
          _prepProgress = null;
          _prepDetail = null;
        });
      }
      onReady();
      return;
    }
    _setState(() {
      _preparingAudio = true;
      _prepLabel = label;
      _prepProgress = 0.0;
      _prepDetail = 'Preparing audio';
    });
    unawaited(AudioEngine.instance
        .preparePlayback(
          timbres: timbres,
          onProgress: (p, st) => _onPrepProgress(token, p, st),
          isCancelled: () => !mounted || token != _prepToken,
        )
        .then((_) {
      if (!mounted || token != _prepToken) return;
      _setState(() {
        _preparingAudio = false;
        _prepProgress = null;
        _prepDetail = null;
      });
      onReady();
    }));
  }

  void _cancelPrep() => stopSong();

  void _togglePlay() => (_isPlaying || _preparingAudio) ? stopSong() : startSong();

  void startSong() {
    if (_demoPlaying || _preparingAudio) stopSong();
    if (_stepByStepOn && !_stepComplete) {
      if (_chunkTotal <= 0) _chunkTotal = _computeChunkTotal();
      _applyChunkSettings();
    }
    final mod = InstrumentRegistry.getModule(_inst);
    if (_waitMode) {
      final timbres = <String>{mod.timbre, if (_bandOn) 'piano'}.toList();
      _prepareInteractiveAndLaunch(
        timbres: timbres,
        startMicDuringLoad: true,
        label: 'Caching ${mod.displayName} audio…',
        onReady: () => _startSongNow(tempoSpec: null),
      );
      return;
    }
    final playStart = _hasValidLoop ? (_loopStartBar * _beatsPerBar).toDouble() : 0.0;
    final endBeat = _hasValidLoop
        ? ((_loopEndBar + 1) * _beatsPerBar).toDouble()
        : math.max(playStart + _beatsPerBar * 4.0, _maxSongEndBeat() + 0.8);
    final countInBeats = _countInOn ? 4.0 : 0.0;
    final spec = _buildTempoBackingTrackSpec(
      playStart: playStart,
      endBeat: endBeat,
      countInBeats: countInBeats,
    );
    _prepareTrackAndLaunch(
      spec: spec,
      interactiveTimbres: [mod.timbre],
      includeDrums: _bandOn,
      includeClick: true,
      includeBass: _bandOn,
      startMicDuringLoad: true,
      label: 'Caching ${mod.displayName} track…',
      onReady: () => _startSongNow(tempoSpec: spec, countInBeats: countInBeats),
    );
  }

  void _startSongNow({AudioTrackSpec? tempoSpec, double countInBeats = 0.0}) {
    final mod = InstrumentRegistry.getModule(_inst);
    final song = SongbookCatalog.getSong(_songId);
    final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final bps = bpm / 60.0;
    _setState(() {
      _demoPlaying = false;
      _demoUsesTrack = false;
      _result = null;
      _barErrors.clear();
      _reloadSongEvents();
      _isPlaying = true;
      _hits = 0;
      _combo = 0;
      _resetTimingStats();
      if (_stepByStepOn && !_stepComplete) {
        if (_chunkTotal <= 0) _chunkTotal = _computeChunkTotal();
        _applyChunkSettings();
      }
      _chunkPassWrong = 0;
      final playStart = _hasValidLoop ? (_loopStartBar * _beatsPerBar).toDouble() : 0.0;
      _activeIdx = _firstPlayableIndexAtBeat(_events, playStart);
      _lhActiveIdx = _firstPlayableIndexAtBeat(_lhEvents, playStart);
      final useCountIn = !_waitMode && _countInOn;
      final effectiveCountIn = useCountIn ? (countInBeats > 0.0 ? countInBeats : 4.0) : 0.0;
      final lagBeats = _waitMode ? 0.0 : AudioEngine.instance.outputLatencySec * bps;
      final startB = _waitMode ? _waitTargetBeat(playStart) : playStart - effectiveCountIn;
      _audioBeat = startB;
      _currentBeat = startB - lagBeats;
      _lastTick = _audioBeat.floor() - 1;
      _lane.countInNum = useCountIn ? effectiveCountIn.round().clamp(1, 4) : 0;
      if (!_waitMode && tempoSpec != null) {
        _activeTrackSpec = tempoSpec;
        _trackOriginBeat = startB;
        _trackBps = bps;
        _tempoUsesTrack = true;
        _tempoTrackHasLh = _handMode == 'rh' && _bandOn && mod.supportsTwoHand && _lhEvents.isNotEmpty;
        _tempoTrackHasRh = _isLhOnlyFocus && _bandOn;
      } else {
        _activeTrackSpec = null;
        _tempoUsesTrack = false;
        _tempoTrackHasLh = false;
        _tempoTrackHasRh = false;
      }
      _syncNotation();
      _tone.reset();
    });
    if (!_waitMode && tempoSpec != null) {
      unawaited(AudioEngine.instance.playPreparedTrack(tempoSpec));
    }
    if (!_micStarted) _startMicIfNeeded();
    _syncActiveNoteGuides();
    _syncTicker();
  }

  void stopSong() {
    _prepToken++;
    final wasActive = _isPlaying || _demoPlaying || _preparingAudio;
    final wasSounding = _isPlaying || _demoPlaying || AudioEngine.instance.isTrackPlaying;
    final stopMic = _micStarted || MicPitchEngine.instance.isListening;
    _isPlaying = false;
    _demoPlaying = false;
    _preparingAudio = false;
    _prepProgress = null;
    _prepDetail = null;
    _activeTrackSpec = null;
    _demoUsesTrack = false;
    _tempoUsesTrack = false;
    _tempoTrackHasLh = false;
    _tempoTrackHasRh = false;
    _micStarted = false;
    _liveMidiFloat = -1.0;
    _liveDetected = false;
    _clearGraceWindow();
    _lane.isRunning = false;
    _lane.countInNum = 0;
    _tone.reset();
    AudioEngine.instance.stopTrack();
    teardownLiveAudio(stopMic: stopMic, stopAudio: wasSounding);
    _syncTicker();
    if (mounted && wasActive) setState(() {});
  }

  void _syncTicker() {
    final need = !_preparingAudio && (_demoPlaying || (_isPlaying && !_waitMode));
    if (need && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (!need && _ticker.isActive) {
      _ticker.stop();
    }
  }

  double _waitTargetBeat(double fallback) {
    if (_isLhOnlyFocus) {
      if (_lhActiveIdx < _lhEvents.length) return NotationKit.eventBeat(_lhEvents[_lhActiveIdx]);
    } else if (_activeIdx < _events.length) {
      return NotationKit.eventBeat(_events[_activeIdx]);
    }
    return fallback;
  }

  void _wrapToLoopStart({bool restartTrack = true}) {
    if (!_hasValidLoop) return;
    final startBeat = (_loopStartBar * _beatsPerBar).toDouble();
    final endBeat = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
    for (final ev in [..._events, ..._lhEvents]) {
      final eb = NotationKit.eventBeat(ev);
      if (eb >= startBeat - 0.02 && eb < endBeat + 0.02) {
        ev['hit'] = false;
        ev['hit_midis'] = <int>[];
        ev['missed'] = false;
        ev['guide_played'] = false;
      }
    }
    _clearGraceWindow();
    _activeIdx = _firstPlayableIndexAtBeat(_events, startBeat);
    _lhActiveIdx = _firstPlayableIndexAtBeat(_lhEvents, startBeat);
    final song = SongbookCatalog.getSong(_songId);
    final bps = (math.max(45.0, _num(song['bpm'], 96) * _speedMult)) / 60.0;
    final lagBeats = _waitMode ? 0.0 : AudioEngine.instance.outputLatencySec * bps;
    _audioBeat = _waitMode ? _waitTargetBeat(startBeat) : startBeat;
    _currentBeat = _audioBeat - lagBeats;
    _lastTick = _audioBeat.floor() - 1;
    if (restartTrack && !_waitMode && _tempoUsesTrack && _activeTrackSpec != null) {
      final offsetSec = math.max(0.0, (startBeat - _trackOriginBeat) / math.max(0.5, _trackBps));
      unawaited(AudioEngine.instance.playPreparedTrack(
        _activeTrackSpec!,
        startOffsetSec: offsetSec,
      ));
    }
    _syncNotation();
    _syncActiveNoteGuides();
  }

  void toggleDemo() {
    if (_demoPlaying || _preparingAudio) {
      stopSong();
    } else {
      _playDemo();
    }
  }

  void _playDemo() {
    stopSong();
    if (_events.isEmpty && _lhEvents.isEmpty) return;
    final mod = InstrumentRegistry.getModule(_inst);
    final startB = _hasValidLoop ? (_loopStartBar * _beatsPerBar).toDouble() : 0.0;
    final endB = _hasValidLoop
        ? ((_loopEndBar + 1) * _beatsPerBar).toDouble()
        : math.max(startB + _beatsPerBar * 4.0, _maxSongEndBeat() + 0.4);
    final spec = _buildDemoTrackSpec(startBeat: startB, endBeat: endB);
    _prepareTrackAndLaunch(
      spec: spec,
      label: 'Caching ${mod.displayName} preview…',
      onReady: () => _startDemoNow(spec, startB, endB),
    );
  }

  void _startDemoNow(AudioTrackSpec spec, double startB, double endB) {
    if (_events.isEmpty && _lhEvents.isEmpty) return;
    final song = SongbookCatalog.getSong(_songId);
    final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final bps = bpm / 60.0;
    final lagBeats = AudioEngine.instance.outputLatencySec * bps;
    _setState(() {
      _demoPlaying = true;
      _demoUsesTrack = true;
      _tempoUsesTrack = false;
      _activeTrackSpec = spec;
      _trackOriginBeat = startB;
      _trackBps = bps;
      _audioBeat = startB;
      _demoBeat = startB;
      _demoEndBeat = endB;
      _demoRhTriggered.clear();
      _demoLhTriggered.clear();
      _currentBeat = startB - lagBeats;
      _activeIdx = _firstPlayableIndexAtBeat(_events, startB);
      _lhActiveIdx = _firstPlayableIndexAtBeat(_lhEvents, startB);
      _syncNotation();
    });
    _syncActiveNoteGuides();
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    _syncTicker();
  }

  void _playEventSound(
    Map<String, dynamic> ev, {
    required double duration,
    required String timbre,
    required double volume,
    double strumStep = 0.01,
    double delay = 0.0,
  }) {
    final ms = NotationKit.eventMidis(ev);
    if (ms.isEmpty) return;
    final audio = AudioEngine.instance;
    if (ms.length >= 2) {
      if (delay > 0.0) {
        for (final m in ms) {
          audio.playNote(m, duration: duration, timbre: timbre, volume: volume * 0.7, delay: delay);
        }
      } else {
        audio.playChord(ms, duration: duration, timbre: timbre, strumStep: strumStep);
      }
    } else {
      audio.playNote(ms.first, duration: duration, timbre: timbre, volume: volume, delay: delay);
    }
  }

  void _recordMistake(Map<String, dynamic> ev, int midi, {bool countChunkWrong = false}) {
    _combo = 0;
    if (countChunkWrong) {
      _lane.combo = 0;
      _chunkPassWrong++;
    }
    final bar = _num(ev['bar'], 0).toInt();
    _barErrors[bar] = (_barErrors[bar] ?? 0) + 1;
    AppState.instance.recordNoteAttempt(midi, false);
  }

  void _fireDemoEventsAt(double beatNow) {
    final mod = InstrumentRegistry.getModule(_inst);
    final tim = mod.timbre;
    final song = SongbookCatalog.getSong(_songId);
    final secPerBeat = 60.0 / math.max(45.0, _num(song['bpm'], 96) * _speedMult);

    void triggerTrack(
      List<Map<String, dynamic>> list,
      Set<int> triggered, {
      required double minDur,
      required double maxDur,
      required double volume,
      required double strumStep,
      required bool trackActive,
    }) {
      for (var i = 0; i < list.length; i++) {
        if (triggered.contains(i)) continue;
        final ev = list[i];
        final eb = NotationKit.eventBeat(ev);
        if (eb < _demoBeat - 0.5) {
          triggered.add(i);
          continue;
        }
        if (eb <= beatNow + 0.02) {
          triggered.add(i);
          if (!NotationKit.isRestEvent(ev)) {
            final dur = (NotationKit.eventDur(ev) * secPerBeat * 0.92).clamp(minDur, maxDur).toDouble();
            _playEventSound(ev, duration: dur, timbre: tim, volume: volume, strumStep: strumStep);
          }
        }
      }
    }

    if (_handMode != 'lh' || _lhEvents.isEmpty) {
      triggerTrack(_events, _demoRhTriggered,
          minDur: 0.16, maxDur: 2.2, volume: 0.82, strumStep: 0.01, trackActive: true);
    }
    if (mod.supportsTwoHand && _lhEvents.isNotEmpty && _handMode != 'rh') {
      triggerTrack(_lhEvents, _demoLhTriggered,
          minDur: 0.18, maxDur: 2.4, volume: 0.62, strumStep: 0.012, trackActive: false);
    }
  }

  void _strumCurrentChord({bool fromSwipe = false}) {
    final cur = _currentEvent();
    if (cur == null) return;
    if (!fromSwipe) {
      final ch = '${cur['chord'] ?? 'C'}';
      final inst = _inst;
      final audio = AudioEngine.instance;
      if (inst == MusicTheory.instrumentUkulele) {
        audio.playUkuleleChord(ch, duration: 1.0);
      } else if (inst == MusicTheory.instrumentGuitar) {
        audio.playGuitarChord(ch, duration: 1.0);
      } else {
        audio.playChord(MusicTheory.chordSymbolToMidis(ch, 4),
            duration: 1.0, timbre: InstrumentRegistry.getModule(inst).timbre, strumStep: 0.02);
      }
    }
    _handlePlayedMidi(NotationKit.eventMidi(cur));
  }

  // --- Frame loop (Tempo mode + demo only; Wait mode never ticks) ----------------------

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _lastElapsed = elapsed;
    _process(dt);
    _syncTicker();
  }

  void _process(double delta) {
    final audio = AudioEngine.instance;
    if (_demoPlaying) {
      final song = SongbookCatalog.getSong(_songId);
      final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
      final bps = _demoUsesTrack ? _trackBps : (bpm / 60.0);
      final lagBeats = audio.outputLatencySec * bps;
      final hwPos = _demoUsesTrack ? audio.activeTrackPositionSec : null;
      if (hwPos != null) {
        _audioBeat = _trackOriginBeat + hwPos * _trackBps;
      } else {
        _audioBeat += delta * bps;
      }
      _demoBeat = _audioBeat;
      _currentBeat = _audioBeat - lagBeats;
      if (!_demoUsesTrack) {
        _fireDemoEventsAt(_audioBeat);
      }
      // Track the visual active notehead & instrument fingering using the latency-compensated visual beat.
      final prevActiveIdx = _activeIdx;
      final prevLhIdx = _lhActiveIdx;
      for (var i = 0; i < _events.length; i++) {
        final eb = NotationKit.eventBeat(_events[i]);
        if (eb <= _currentBeat + 0.02) {
          _activeIdx = i;
        } else {
          break;
        }
      }
      for (var i = 0; i < _lhEvents.length; i++) {
        final eb = NotationKit.eventBeat(_lhEvents[i]);
        if (eb <= _currentBeat + 0.02) {
          _lhActiveIdx = i;
        } else {
          break;
        }
      }
      _lane.setPlayhead(_currentBeat, activeIdx: _activeIdx);
      if (_activeIdx != prevActiveIdx || _lhActiveIdx != prevLhIdx) {
        _syncActiveNoteGuides();
      }
      final maxSong = _maxSongEndBeat();
      if (_currentBeat >= math.min(_demoEndBeat, maxSong + 0.4)) {
        audio.stopTrack();
        _setState(() {
          _demoPlaying = false;
          _demoUsesTrack = false;
          _activeTrackSpec = null;
          _currentBeat = _hasValidLoop ? (_loopStartBar * _beatsPerBar).toDouble() : 0.0;
          _audioBeat = _currentBeat;
          _activeIdx = _firstPlayableIndexAtBeat(_events, _currentBeat);
          _lhActiveIdx = _firstPlayableIndexAtBeat(_lhEvents, _currentBeat);
          _syncNotation();
        });
        _syncActiveNoteGuides();
      }
      return;
    }
    if (!_isPlaying || _waitMode) return;

    final song = SongbookCatalog.getSong(_songId);
    final bpm = math.max(45.0, _num(song['bpm'], 96) * _speedMult);
    final bps = _tempoUsesTrack ? _trackBps : (bpm / 60.0);
    final lagBeats = audio.outputLatencySec * bps;
    final bpb = _beatsPerBar;
    final playStart = _hasValidLoop ? (_loopStartBar * bpb).toDouble() : 0.0;
    final hwPos = _tempoUsesTrack ? audio.activeTrackPositionSec : null;
    if (hwPos != null) {
      _audioBeat = _trackOriginBeat + hwPos * _trackBps;
    } else {
      _audioBeat += delta * bps;
    }
    _currentBeat = _audioBeat - lagBeats;

    if (_hasValidLoop) {
      final loopEnd = ((_loopEndBar + 1) * bpb).toDouble();
      if (_currentBeat >= loopEnd) {
        _onLoopPassComplete();
        return;
      }
    }

    // Backing clicks/drums/bass are already pre-mixed into the track WAV when
    // isTrackPlaying is true (zero beat-0 IPC storm & no double-firing).
    final trackAudioActive = _tempoUsesTrack && audio.isTrackPlaying;
    final tick = _audioBeat.floor();
    if (tick > _lastTick) {
      _lastTick = tick;
      if (!trackAudioActive) {
        if (_audioBeat < playStart) {
          final rem = math.max(1, (playStart - _audioBeat).ceil());
          audio.playClick(accent: rem == 4);
        } else if (_bandOn) {
          final beatInBar = MusicTheory.posMod(tick, math.max(1, bpb));
          if (beatInBar == 0) {
            audio.playDrum('kick', velocity: 0.72);
            final int refIdx = _activeIdx.clamp(0, math.max(0, _events.length - 1)).toInt();
            if (refIdx < _events.length) {
              final ch = MusicTheory.chordSymbolToMidis('${_events[refIdx]['chord'] ?? 'C'}', 3);
              if (ch.isNotEmpty) audio.playNote(ch.first - 12, duration: 0.9, timbre: 'bass', volume: 0.58);
            }
          } else if (beatInBar == 2 || (bpb == 3 && beatInBar == 1)) {
            audio.playDrum('snare', velocity: 0.5);
          } else {
            audio.playDrum('hihat', velocity: 0.42);
          }
        }
      }
    }
    _lane.countInNum = _currentBeat < playStart ? (playStart - _currentBeat).ceil().clamp(1, 4) : 0;
    _lane.currentBeat = _currentBeat;
    if (_audioBeat < playStart && _currentBeat < playStart) return;

    final mod = InstrumentRegistry.getModule(_inst);
    final tim = mod.timbre;
    final secPerBeat = 60.0 / math.max(45.0, bpm);
    final lhOnly = _isLhOnlyFocus;
    bool guidesChanged = false;

    if (mod.supportsTwoHand && _lhEvents.isNotEmpty) {
      for (var j = 0; j < _lhEvents.length; j++) {
        final ev = _lhEvents[j];
        final lb = NotationKit.eventBeat(ev);
        if (lb < playStart - 0.02 || NotationKit.isRestEvent(ev)) continue;
        if (ev['guide_played'] != true && _audioBeat >= lb) {
          ev['guide_played'] = true;
          final alreadyInTrack = trackAudioActive && _tempoTrackHasLh;
          if (!alreadyInTrack && ev['hit'] != true && (_handMode == 'both' || _handMode == 'lh' || _bandOn)) {
            final d = (NotationKit.eventDur(ev) * secPerBeat * 0.85).clamp(0.2, 2.0).toDouble();
            _playEventSound(ev, duration: d, timbre: tim, volume: 0.4);
          }
        }
        if (lhOnly && ev['hit'] != true && ev['missed'] != true && _currentBeat > lb + 0.85) {
          ev['missed'] = true;
          _recordMistake(ev, NotationKit.eventMidi(ev, 48));
          if (j == _lhActiveIdx) {
            _lhActiveIdx = _skipRestsFrom(_lhEvents, _lhActiveIdx + 1);
            guidesChanged = true;
          }
        }
      }
    }

    for (var i = 0; i < _events.length; i++) {
      final ev = _events[i];
      final eb = NotationKit.eventBeat(ev);
      if (eb < playStart - 0.02) continue;
      if (NotationKit.isRestEvent(ev)) {
        if (!lhOnly && i == _activeIdx) {
          _activeIdx = _skipRestsFrom(_events, _activeIdx + 1);
          guidesChanged = true;
        }
        continue;
      }
      if (ev['guide_played'] != true && _audioBeat >= eb) {
        ev['guide_played'] = true;
        final alreadyInTrack = trackAudioActive && _tempoTrackHasRh;
        if (!alreadyInTrack && ev['hit'] != true && (!lhOnly || _bandOn)) {
          audio.playNote(NotationKit.eventMidi(ev), duration: 0.35, timbre: tim, volume: lhOnly ? 0.36 : 0.32);
        }
      }
      if (!lhOnly && ev['hit'] != true && ev['missed'] != true && _currentBeat > eb + 0.85) {
        ev['missed'] = true;
        _recordMistake(ev, NotationKit.eventMidi(ev));
        if (i == _activeIdx) {
          _activeIdx = _skipRestsFrom(_events, _activeIdx + 1);
          guidesChanged = true;
        }
      }
    }

    if (guidesChanged) {
      _lane.setStats(combo: _combo);
      _lane.activeIdx = _activeIdx;
      _syncActiveNoteGuides();
    }

    if (_events.isNotEmpty && !(_stepByStepOn && _hasValidLoop)) {
      final last = _events.last;
      if (_currentBeat >= NotationKit.eventBeat(last) + NotationKit.eventDur(last) + 0.8) {
        _finishSong();
      }
    }
  }

  // ===================================================================================
  // Input handling
  // ===================================================================================

  void _onMidiNote(MidiNoteEvent e) {
    if (!mounted || !_visible || !e.isNoteOn) return;
    final tim = InstrumentRegistry.getModule(_inst).timbre;
    AudioEngine.instance.playNote(e.midi, duration: 0.75, timbre: tim, volume: e.normalizedVelocity.clamp(0.35, 1.0));
    if (_isPlaying) _handlePlayedMidi(e.midi);
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || !_visible) return;
    if (!_isPlaying && !MicPitchEngine.instance.isListening) return;
    final tm = _currentTargetMidi();
    _lane.feedLivePitch(info);
    _meter.feedPitch(info);
    final detected = info['detected'] == true;
    final mf = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    if (_inst == MusicTheory.instrumentViolin || _inst == MusicTheory.instrumentCello) {
      if (detected != _liveDetected || (mf - _liveMidiFloat).abs() > 0.02) {
        _liveDetected = detected;
        _liveMidiFloat = mf;
        _bumpGuides();
      }
    }
    if (tm < 0 || !_isPlaying) return;
    final hist = info['acoustic_history'];
    _tone.feedAdvice(ToneCoachAdvice.fromMap(
        AcousticCoach.evaluate(_inst, tm, info, hist is List ? hist : const [])));
    if (!detected || _clock.elapsedMilliseconds < _micCooldownUntilMs) return;
    if (MusicTheory.pitchMatchesTarget(mf, tm, toleranceCents: 44.0, allowOctaveEquiv: true)) {
      _micCooldownUntilMs = _clock.elapsedMilliseconds + 220;
      _hitFromMic = true;
      _handlePlayedMidi(tm);
      _hitFromMic = false;
    }
  }

  void _handlePlayedMidi(int midi) {
    if (!_isPlaying) return;
    final app = AppState.instance;
    final audio = AudioEngine.instance;

    if (_isLhOnlyFocus) {
      _lhActiveIdx = _skipRestsFrom(_lhEvents, _lhActiveIdx);
      if (_lhActiveIdx >= _lhEvents.length) {
        _finishSong();
        return;
      }
      final lhEv = _lhEvents[_lhActiveIdx];
      final targets = NotationKit.eventMidis(lhEv);
      final primary = targets.isNotEmpty ? targets.first : 48;
      final matched = _matchUnhitTarget(midi, lhEv, exactOctave: false);
      if (matched == null) {
        if (_matchesAlreadyHit(midi, lhEv, exactOctave: false)) return;
        if (_consumeGraceMidi(midi, exactOctave: false)) return;
        _recordMistake(lhEv, primary, countChunkWrong: true);
        return;
      }
      final hitList = _hitMidisOf(lhEv);
      if (!hitList.contains(matched)) hitList.add(matched);
      app.recordNoteAttempt(matched, true);
      if (!targets.every(hitList.contains)) {
        _lane.triggerHit();
        _syncActiveNoteGuides();
        return;
      }
      lhEv['hit'] = true;
      _hits++;
      _combo++;
      final lhBeat = NotationKit.eventBeat(lhEv);
      _recordGraceWindow(targets);
      if (!_waitMode) gradeHitTiming(lhBeat);
      if (targets.length >= 2) audio.playChord(targets, duration: 0.65, timbre: 'piano', strumStep: 0.01);
      if (_waitMode && _bandOn) {
        for (final r in _events) {
          if (!NotationKit.isRestEvent(r) && (NotationKit.eventBeat(r) - lhBeat).abs() < 0.12) {
            audio.playNote(NotationKit.eventMidi(r), duration: 0.55, timbre: 'piano', volume: 0.5);
            break;
          }
        }
      }
      _lhActiveIdx = _skipRestsFrom(_lhEvents, _lhActiveIdx + 1);
      final nextLhBeat =
          _lhActiveIdx < _lhEvents.length ? NotationKit.eventBeat(_lhEvents[_lhActiveIdx]) : lhBeat + 1.0;
      if (_hasValidLoop) {
        final loopEnd = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
        if (_lhActiveIdx >= _lhEvents.length || nextLhBeat >= loopEnd - 0.02) {
          _lane.triggerHit();
          _onLoopPassComplete();
          return;
        }
      }
      if (_waitMode) _currentBeat = nextLhBeat;
      _activeIdx = _firstPlayableIndexAtBeat(_events, _currentBeat);
      _lane.setStats(hits: _hits, combo: _combo);
      _lane.setPlayhead(_currentBeat, activeIdx: _activeIdx);
      _lane.triggerHit();
      if (_lhActiveIdx >= _lhEvents.length) {
        _finishSong();
      } else {
        _syncActiveNoteGuides();
      }
      return;
    }

    _activeIdx = _skipRestsFrom(_events, _activeIdx);
    if (_events.isEmpty || _activeIdx >= _events.length) return;
    final target = _events[_activeIdx];
    final rhTargets = NotationKit.eventMidis(target);
    final targetM = rhTargets.isNotEmpty ? rhTargets.first : NotationKit.eventMidi(target);
    final targetBeat = NotationKit.eventBeat(target);
    final mod = InstrumentRegistry.getModule(_inst);
    final timbre = mod.timbre;
    final bool twoHandBoth = mod.supportsTwoHand && _lhEvents.isNotEmpty && _handMode == 'both';
    // Disable cross-register octave-agnostic matching in two-hand Both mode so
    // a bass G2 never falsely skips a treble G4 beat.
    final bool exactOctave = twoHandBoth;

    final int? rhMatched = _matchUnhitTarget(midi, target, exactOctave: exactOctave);
    if (rhMatched == null) {
      if (twoHandBoth) {
        for (final lh in _lhEvents) {
          if (NotationKit.isRestEvent(lh)) continue;
          if ((NotationKit.eventBeat(lh) - targetBeat).abs() >= 0.20) continue;
          if (lh['hit'] != true) {
            final lhMatched = _matchUnhitTarget(midi, lh, exactOctave: exactOctave);
            if (lhMatched != null) {
              final lhHit = _hitMidisOf(lh);
              if (!lhHit.contains(lhMatched)) lhHit.add(lhMatched);
              app.recordNoteAttempt(lhMatched, true);
              if (NotationKit.eventMidis(lh).every(lhHit.contains)) {
                lh['hit'] = true;
              }
              _lane.triggerHit();
              _syncActiveNoteGuides();
              return;
            }
          }
          if (_matchesAlreadyHit(midi, lh, exactOctave: exactOctave)) return;
        }
      }
      if (_matchesAlreadyHit(midi, target, exactOctave: exactOctave)) return;
      if (_consumeGraceMidi(midi, exactOctave: exactOctave)) return;
      _recordMistake(target, targetM, countChunkWrong: true);
      return;
    }

    final rhHit = _hitMidisOf(target);
    if (!rhHit.contains(rhMatched)) rhHit.add(rhMatched);
    app.recordNoteAttempt(rhMatched, true);
    if (!rhTargets.every(rhHit.contains)) {
      _lane.triggerHit();
      _syncActiveNoteGuides();
      return;
    }

    target['hit'] = true;
    _hits++;
    _combo++;
    if (!_waitMode) gradeHitTiming(targetBeat);

    // Record simultaneous RH + LH chord pitches in a 180 ms trailing grace window
    // so human simultaneous hand landings never register as false mistakes.
    final graceMidis = <int>{...rhTargets};
    Map<String, dynamic>? graceLh;
    if (mod.supportsTwoHand && _lhEvents.isNotEmpty && (_handMode == 'both' || _handMode == 'rh')) {
      for (final lh in _lhEvents) {
        if (NotationKit.isRestEvent(lh)) continue;
        if ((NotationKit.eventBeat(lh) - targetBeat).abs() < 0.20) {
          graceMidis.addAll(NotationKit.eventMidis(lh));
          if (lh['hit'] != true && graceLh == null) graceLh = lh;
        }
      }
    }
    _recordGraceWindow(graceMidis, lhEvent: _waitMode ? null : graceLh);

    if (_waitMode) {
      bool soundedLh = false;
      if (mod.supportsTwoHand &&
          _lhEvents.isNotEmpty &&
          (_handMode == 'both' || (_handMode == 'rh' && _bandOn))) {
        for (final lh in _lhEvents) {
          if (NotationKit.isRestEvent(lh)) continue;
          if ((NotationKit.eventBeat(lh) - targetBeat).abs() < 0.12) {
            if (lh['hit'] != true) {
              final unhitLh = _remainingMidis(lh);
              lh['hit'] = true;
              if (unhitLh.length >= 2) {
                audio.playChord(unhitLh, duration: 0.65, timbre: timbre, strumStep: 0.012);
              } else if (unhitLh.length == 1) {
                audio.playNote(unhitLh.first, duration: 0.65, timbre: timbre, volume: 0.55);
              }
            }
            soundedLh = true;
            break;
          }
        }
      }
      if (!soundedLh && _bandOn) {
        audio.playChord(MusicTheory.chordSymbolToMidis('${target['chord'] ?? 'C'}', 3),
            duration: 0.55, timbre: 'piano', strumStep: 0.015);
      }
    }

    _activeIdx = _skipRestsFrom(_events, _activeIdx + 1);

    if (_waitMode && _hasValidLoop) {
      final loopEnd = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
      if (_activeIdx >= _events.length || NotationKit.eventBeat(_events[_activeIdx]) >= loopEnd - 0.02) {
        _lane.setStats(hits: _hits, combo: _combo);
        _lane.triggerHit();
        _onLoopPassComplete();
        return;
      }
    }
    if (_waitMode && _activeIdx < _events.length) _currentBeat = NotationKit.eventBeat(_events[_activeIdx]);

    _lane.setStats(hits: _hits, combo: _combo);
    _lane.setPlayhead(_currentBeat, activeIdx: _activeIdx);
    _lane.triggerHit();

    if (_activeIdx >= _events.length && !(_stepByStepOn && _hasValidLoop)) {
      _finishSong();
    } else {
      _syncActiveNoteGuides();
    }
  }

  // ===================================================================================
  // Song complete + Trouble-Bars Coach
  // ===================================================================================

  List<int> _computeTroubleBars() {
    final entries = _barErrors.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => a.value != b.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    final out = [for (final e in entries.take(2)) e.key]..sort();
    return out;
  }

  int _countPlayable(List<Map<String, dynamic>> list) =>
      math.max(1, list.where((e) => !NotationKit.isRestEvent(e)).length);

  void _finishSong() {
    stopSong();
    AudioEngine.instance.playSfx('fanfare');
    widget.onCelebrate?.call();
    final playable = _countPlayable(_isLhOnlyFocus ? _lhEvents : _events);
    final acc = (_hits / playable).clamp(0.0, 1.0).toDouble();
    final outcome = AppState.instance.recordSessionComplete(
      sessionId: 'songbook_$_songId',
      isDailyPitch: false,
      accuracy: acc,
      xpEarned: 50,
      gemsEarned: 20,
      instrumentUsed: _inst,
    );
    final trouble = _computeTroubleBars();
    int drillStart = -1, drillEnd = -1;
    if (trouble.isNotEmpty) {
      final total = _totalBars();
      drillStart = trouble.first;
      drillEnd = trouble.last;
      if (drillStart == drillEnd && total > 1) {
        if (drillStart + 1 < total) {
          drillEnd = drillStart + 1;
        } else {
          drillStart = math.max(0, drillEnd - 1);
        }
      } else if (drillEnd - drillStart > 3) {
        drillEnd = math.min(total - 1, drillStart + 1);
      }
    }
    final song = SongbookCatalog.getSong(_songId);
    _setState(() {
      _troubleBars = trouble;
      _result = {
        'stars': _num(outcome['stars'], 1).toInt(),
        'title': '${song['title']}',
        'culture': '${song['culture']}',
        'hits': math.min(_hits, playable),
        'total': playable,
        'acc_pct': (acc * 100.0).round(),
        'timing': getTimingSummary(),
        'drill_start': drillStart,
        'drill_end': drillEnd,
      };
    });
  }

  void _pickNextSong() {
    final list = SongbookCatalog.getAllSongs();
    var idx = 0;
    for (var i = 0; i < list.length; i++) {
      if ('${list[i]['id']}' == _songId) {
        idx = (i + 1) % list.length;
        break;
      }
    }
    selectSong('${list[idx]['id']}');
  }

  // ===================================================================================
  // Dialogs & toolbar actions
  // ===================================================================================

  Future<void> _openSongPicker() async {
    stopSong();
    final res = await SongPickerDialog.showSongbook(context, _songId);
    if (!mounted) return;
    if (res is String && res.isNotEmpty) {
      selectSong(res);
    } else if (res is Map && res['action'] == 'import') {
      await _openImporter(SheetMusicImportDialog.tabPhoto);
    }
  }

  Future<void> _openImporter(String tab) async {
    stopSong();
    final song = await SheetMusicImportDialog.show(context, initialTab: tab);
    if (!mounted || song == null) return;
    final id = '${song['id'] ?? ''}';
    if (id.isNotEmpty && SongbookCatalog.getAllSongs().any((s) => '${s['id']}' == id)) {
      selectSong(id);
    } else {
      setState(() {});
    }
  }

  void _onPageBarTapped(int barIdx) {
    final total = _totalBars();
    if (total <= 0) return;
    final b = barIdx.clamp(0, total - 1);
    if (!_isPlaying) playBarPreview(b);
    _setState(() {
      if (_loopStartBar < 0 || _loopClickStep == 0) {
        _loopStartBar = b;
        _loopEndBar = b;
        _loopClickStep = 1;
      } else if (_loopClickStep == 1) {
        if (b < _loopStartBar) {
          _loopEndBar = _loopStartBar;
          _loopStartBar = b;
        } else {
          _loopEndBar = b;
        }
        _loopClickStep = 2;
      } else {
        _loopStartBar = -1;
        _loopEndBar = -1;
        _loopClickStep = 0;
      }
      _syncNotation();
    });
    if (_isPlaying && _hasValidLoop) {
      final ls = (_loopStartBar * _beatsPerBar).toDouble();
      final le = ((_loopEndBar + 1) * _beatsPerBar).toDouble();
      if (_currentBeat < ls || _currentBeat >= le) _wrapToLoopStart();
    }
  }

  void _onLoopBtn() {
    if (_stepByStepOn) {
      setStepByStepMode(false);
      AudioEngine.instance.playSfx('tap');
      return;
    }
    if (_hasValidLoop) {
      clearLoop();
    } else {
      final total = _totalBars();
      final int cur = (math.max(0.0, _currentBeat) / math.max(2, _beatsPerBar)).floor().clamp(0, math.max(0, total - 1)).toInt();
      setLoopBars(cur, math.min(math.max(0, total - 1), cur + 1));
    }
    AudioEngine.instance.playSfx('tap');
  }

  void _onModeBtn() {
    if (_stepByStepOn) {
      setStepByStepMode(false);
    } else if (_waitMode) {
      setWaitMode(false);
    } else {
      setStepByStepMode(true);
    }
    AudioEngine.instance.playSfx('tap');
    if (_isPlaying) startSong();
    _syncTicker();
  }

  void _onSpeedBtn() {
    const steps = SongbookScreen.speedSteps;
    var idx = steps.indexWhere((s) => (s - _speedMult).abs() < 0.01);
    if (idx < 0) idx = steps.indexWhere((s) => s > _speedMult) - 1;
    setSpeed(steps[(idx + 1) % steps.length]);
  }

  void _onCueBtn() {
    final next = (AppState.instance.cueStage + 1) % 3;
    _setState(() {
      _cueStage = next;
      _hideCues = next >= AppState.cueStageSightRead;
      _syncNotation();
    });
    AppState.instance.setCueStage(next);
    _syncActiveNoteGuides();
  }

  // ===================================================================================
  // Build
  // ===================================================================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.hasBoundedWidth ? constraints.maxWidth : 1280.0;
      _lastWidth = w;
      final narrow = w < SongbookScreen.smallMobileBreakpoint;
      if (narrow != _wasNarrow) {
        _wasNarrow = narrow;
        if (narrow) {
          _optionsExpanded = false;
          if (!_userPickedHandMode &&
              AppState.instance.practiceInputMode == AppState.practiceModeTouch &&
              _handMode == 'both') {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _userPickedHandMode) return;
              setState(() {
                _handMode = 'rh';
                _syncNotation();
              });
              _syncActiveNoteGuides();
            });
          }
        }
      }
      final gap = narrow ? 5.0 : 10.0;
      final mod = InstrumentRegistry.getModule(_inst);
      final showMicPill = _isPlaying && (_hideCues || mod.usesMicByDefault || isMicStandMode);
      final curTarget = _currentTargetMidi();
      final showTargetHint = _cueStage == AppState.cueStageGuided && curTarget >= 0;
      final children = <Widget>[
        _buildHeader(w, narrow),
        if (!narrow || _optionsExpanded) _buildOptions(narrow),
        if (_preparingAudio)
          Center(
            child: audioLoadingBanner(
              label: _prepLabel,
              progress: _prepProgress,
              detail: _prepDetail,
              onCancel: _cancelPrep,
              compact: narrow,
            ),
          ),
        if (_stepByStepOn) _buildStepBanner(w, narrow),
        _buildNotation(w, narrow),
        if (showMicPill)
          MicStatusPill(
            key: const Key('songbook_mic_status_pill'),
            instrumentId: _inst,
            targetLabel: showTargetHint
                ? MusicTheory.midiToFullName(curTarget, preferFlats: _preferFlats)
                : '',
            preferFlats: _preferFlats,
            compact: narrow,
            onlyWhenAttentionNeeded: _isVoice,
          ),
        ToneCoachPill(controller: _tone, autoHideWhenGood: true, compact: narrow),
        if (_result != null) _buildResultCard(w),
        if (isMicStandMode) _buildMicStandRow(narrow),
        if (isMicStandMode &&
            !_showVirtualInst &&
            MusicTheory.getNotationMode(_inst) == MusicTheory.notationStaffAndThinPitch)
          PitchMeterWidget(
            key: const Key('songbook_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: _cueStage != AppState.cueStageGuided,
          ),
        if (!isMicStandMode || _showVirtualInst)
          ValueListenableBuilder<int>(
            valueListenable: _guideTick,
            builder: (context, _, __) => _buildInstrumentStage(w, narrow),
          ),
      ];
      return SingleChildScrollView(
        key: const Key('songbook_scroll'),
        padding: EdgeInsets.only(bottom: narrow ? 8 : 12),
        child: StorybookCard(
          radius: narrow ? 18 : 20,
          padding: narrow
              ? const EdgeInsets.fromLTRB(10, 6, 10, 8)
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: spacedWidgets(children, gap: gap),
          ),
        ),
      );
    });
  }

  // --- Header ----------------------------------------------------------------------------

  Widget _buildHeader(double w, bool narrow) {
    final song = SongbookCatalog.getSong(_songId);
    final recName = InstrumentRegistry.getModule('${song['recommended_inst'] ?? MusicTheory.instrumentPiano}').displayName;
    final count = SongbookCatalog.getAllSongs().length;
    final title = narrow
        ? '${song['title']} · Lv ${_num(song['level'], 1).toInt()}'
        : '${song['title']}  —  ${song['culture']} (Lv ${_num(song['level'], 1).toInt()})';
    final meta = narrow
        ? '${song['scale_tag'] ?? ''} · Great on $recName'
        : '${song['scale_tag'] ?? ''}  |  Great on $recName (playable on all '
            '${InstrumentRegistry.getAllIds().length} instruments) — ${song['story'] ?? ''}';
    final bool mobileActive = narrow && (_isPlaying || _demoPlaying);
    final showMeta = !mobileActive && !(narrow && _isVoice);
    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title,
            key: const Key('songbook_title'),
            maxLines: narrow ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: UITheme.displayStyle(size: mobileActive ? 16 : (narrow ? 18 : 19))),
        if (showMeta) ...[
          const SizedBox(height: 2),
          Text(meta,
              maxLines: narrow ? 1 : 3,
              overflow: TextOverflow.ellipsis,
              style: UITheme.bodyStyle(size: narrow ? 13 : 13, color: UITheme.textMuted, height: 1.3)),
        ],
      ],
    );

    final btnH = narrow ? 44.0 : 42.0;
    final playH = mobileActive ? 44.0 : (narrow ? 48.0 : 42.0);
    final choose = StorybookButton(
      key: const Key('songbook_choose'),
      label: narrow ? 'Songs ($count) ▾' : 'Choose Song ($count) ▾',
      onPressed: _openSongPicker,
      fillColor: UITheme.blue,
      shadowColor: UITheme.blueShadow,
      fontSize: narrow ? 15 : 14,
      height: btnH,
      expand: narrow,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    );
    final import = StorybookSoftButton(
      key: const Key('songbook_import'),
      label: '+ Import Sheet',
      onPressed: () => _openImporter(SheetMusicImportDialog.tabPhoto),
      tintBg: UITheme.purpleTint,
      textColor: UITheme.purpleShadow,
      fontSize: 13,
      height: btnH,
    );
    final record = StorybookSoftButton(
      key: const Key('songbook_record'),
      label: '● Record',
      onPressed: () => _openImporter(SheetMusicImportDialog.tabRecord),
      tintBg: UITheme.roseTint,
      textColor: UITheme.roseShadow,
      fontSize: narrow ? 15 : 13,
      height: btnH,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
    final play = StorybookButton(
      key: const Key('songbook_play'),
      label: _isPlaying ? '■ STOP' : (narrow ? '▶ PLAY' : '▶ PLAY SONG'),
      onPressed: _togglePlay,
      fillColor: _isPlaying ? UITheme.red : UITheme.green,
      shadowColor: _isPlaying ? UITheme.redShadow : UITheme.greenShadow,
      fontSize: narrow ? 16 : 14,
      height: playH,
      expand: narrow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    );
    final demo = (_demoPlaying || _preparingAudio)
        ? StorybookButton(
            key: const Key('songbook_demo'),
            label: _preparingAudio ? 'Loading…' : 'Stop Preview',
            onPressed: toggleDemo,
            fillColor: UITheme.orange,
            shadowColor: UITheme.orangeShadow,
            fontSize: narrow ? 14.5 : 14,
            height: playH,
            expand: narrow,
            padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14, vertical: 6),
          )
        : StorybookSoftButton(
            key: const Key('songbook_demo'),
            label: 'Hear Piece',
            onPressed: toggleDemo,
            tintBg: UITheme.goldTint,
            textColor: UITheme.orangeShadow,
            fontSize: narrow ? 14.5 : 14,
            height: playH,
            expand: narrow,
            padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14, vertical: 6),
          );

    if (narrow) {
      final options = StorybookSoftButton(
        key: const Key('songbook_options'),
        label: mobileActive
            ? (_optionsExpanded ? '⚙ ▴' : '⚙ ▾')
            : (_optionsExpanded ? '⚙ Options ▴' : '⚙ Options ▾'),
        onPressed: () {
          setOptionsExpanded(!_optionsExpanded);
          AudioEngine.instance.playSfx('tap');
        },
        tintBg: _optionsExpanded ? UITheme.skyTint : UITheme.bgSubtle,
        textColor: _optionsExpanded ? UITheme.blueShadow : UITheme.textDark,
        fontSize: mobileActive ? 14 : 15,
        height: mobileActive ? 36 : 44,
        padding: EdgeInsets.symmetric(horizontal: mobileActive ? 10 : 12, vertical: 6),
      );
      if (mobileActive) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [Expanded(child: titleCol), const SizedBox(width: 6), options]),
            const SizedBox(height: 5),
            Row(children: [Expanded(child: play), const SizedBox(width: 8), Expanded(child: demo)]),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          titleCol,
          const SizedBox(height: 5),
          Row(children: [Expanded(child: choose), const SizedBox(width: 8), options]),
          const SizedBox(height: 5),
          Row(children: [Expanded(child: play), const SizedBox(width: 8), Expanded(child: demo)]),
        ],
      );
    }

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [choose, import, record, demo, SizedBox(width: 142, child: play)],
    );
    if (w < 820.0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [titleCol, const SizedBox(height: 8), actions],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleCol),
        const SizedBox(width: 10),
        ConstrainedBox(constraints: BoxConstraints(maxWidth: w * 0.62), child: actions),
      ],
    );
  }

  // --- Secondary options strip -----------------------------------------------------------

  Widget _soft(String key, String label, VoidCallback onTap, Color tint, Color fg, bool narrow) {
    return StorybookSoftButton(
      key: Key(key),
      label: label,
      onPressed: onTap,
      tintBg: tint,
      textColor: fg,
      fontSize: narrow ? 15 : 12.5,
      height: narrow ? 46 : 38,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 13 : 9, vertical: 6),
    );
  }

  Widget _buildOptions(bool narrow) {
    final mod = InstrumentRegistry.getModule(_inst);
    final isVoice = _isVoice;
    final btns = <Widget>[];
    if (narrow) {
      btns.add(_soft('songbook_import_drawer', '+ Import Sheet', () => _openImporter(SheetMusicImportDialog.tabPhoto),
          UITheme.purpleTint, UITheme.purpleShadow, narrow));
      btns.add(_soft('songbook_record', '● Record', () => _openImporter(SheetMusicImportDialog.tabRecord),
          UITheme.roseTint, UITheme.roseShadow, narrow));
    }
    if (!isVoice) {
      final page = viewMode == 'page';
      btns.add(_soft('songbook_view', page ? 'View: Page' : 'View: Scroll',
          () => setViewMode(page ? 'scroll' : 'page'),
          page ? UITheme.skyTint : UITheme.bgSubtle, page ? UITheme.blueShadow : UITheme.textDark, narrow));
    }
    if (mod.supportsTwoHand && _lhEvents.isNotEmpty) {
      final label = _handMode == 'rh' ? 'Hands: RH' : (_handMode == 'lh' ? 'Hands: LH' : 'Hands: Both');
      final tint = _handMode == 'rh' ? UITheme.skyTint : (_handMode == 'lh' ? UITheme.sageTint : UITheme.purpleTint);
      final fg = _handMode == 'rh'
          ? UITheme.blueShadow
          : (_handMode == 'lh' ? UITheme.greenShadow : UITheme.purpleShadow);
      btns.add(_soft('songbook_hands', label,
          () => setHandMode(_handMode == 'both' ? 'rh' : (_handMode == 'rh' ? 'lh' : 'both')), tint, fg, narrow));
    }
    final modeLabel = _stepByStepOn ? 'Mode: Step-by-Step' : (_waitMode ? 'Mode: Wait' : 'Mode: Tempo');
    btns.add(_soft(
        'songbook_mode',
        modeLabel,
        _onModeBtn,
        _stepByStepOn ? UITheme.goldTint : (_waitMode ? UITheme.skyTint : UITheme.sageTint),
        _stepByStepOn ? UITheme.orangeShadow : (_waitMode ? UITheme.tealShadow : UITheme.greenShadow),
        narrow));
    btns.add(_soft('songbook_countin', _countInOn ? 'Count-In: ON' : 'Count-In: OFF',
        () => setCountInEnabled(!_countInOn),
        _countInOn ? UITheme.sageTint : UITheme.bgSubtle, _countInOn ? UITheme.greenShadow : UITheme.textMuted, narrow));
    final slow = (_speedMult - 1.0).abs() > 0.04;
    btns.add(_soft('songbook_speed', 'Speed: ${(_speedMult * 100).round()}%', _onSpeedBtn,
        slow ? UITheme.goldTint : UITheme.bgSubtle, slow ? UITheme.orangeShadow : UITheme.textDark, narrow));
    String loopLabel = 'Loop: Off';
    if (_hasValidLoop) {
      loopLabel = _loopStartBar == _loopEndBar
          ? 'Loop: Bar ${_loopStartBar + 1} ✕'
          : 'Loop: Bars ${_loopStartBar + 1}–${_loopEndBar + 1} ✕';
    }
    btns.add(_soft('songbook_loop', loopLabel, _onLoopBtn, _hasValidLoop ? const Color(0xFFEAF4F3) : UITheme.bgSubtle,
        _hasValidLoop ? UITheme.tealShadow : UITheme.textDark, narrow));
    btns.add(_soft('songbook_band', _bandOn ? 'Band: ON' : 'Band: OFF', () => _setState(() => _bandOn = !_bandOn),
        _bandOn ? UITheme.goldTint : UITheme.bgSubtle, _bandOn ? UITheme.orangeShadow : UITheme.textMuted, narrow));
    if (!isVoice) {
      btns.add(buildCueStageButton(
        key: const Key('songbook_cues'),
        cueStage: _cueStage,
        onPressed: _onCueBtn,
        fontSize: narrow ? 15 : 12.5,
        height: narrow ? 46 : 38,
        radius: 12,
        padding: EdgeInsets.symmetric(horizontal: narrow ? 13 : 9, vertical: 6),
      ));
    }
    if (isVoice) {
      final label = _keyAuto
          ? (_keyShift == 0 ? 'Key: Auto' : 'Key: Auto (${_keyShift > 0 ? '+' : ''}$_keyShift)')
          : 'Key: Orig';
      btns.add(_soft('songbook_key', label, () => setKeyAuto(!_keyAuto), _keyAuto ? UITheme.roseTint : UITheme.bgSubtle,
          _keyAuto ? UITheme.roseShadow : UITheme.textDark, narrow));
    }
    if (mod.notationMode != MusicTheory.notationPitchBarOnly && !_hideCues) {
      btns.add(_soft('songbook_micstand', _micStandOn ? 'Mic Stand: ON' : 'Mic Stand: OFF',
          () => setMicStandMode(!_micStandOn),
          _micStandOn ? UITheme.roseTint : UITheme.bgSubtle, _micStandOn ? UITheme.roseShadow : UITheme.textMuted, narrow));
    }
    return Wrap(
      key: const Key('songbook_options_strip'),
      spacing: narrow ? 8 : 5,
      runSpacing: 6,
      children: btns,
    );
  }

  Widget _buildStepBanner(double w, bool narrow) {
    final compact = w < 760.0;
    final bh = narrow ? 44.0 : 36.0;
    final fs = narrow ? 14.0 : 13.0;
    final prevDisabled = !_stepComplete && _chunkIdx <= 0 && !_stitchActive;
    final nextDisabled = _stepComplete || _chunkIdx >= _chunkTotal - 1;
    final showStitch = !_stitchActive && !_stepComplete && _stitchOfferBar >= 1;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_stepBannerText(), style: UITheme.bodyBoldStyle(size: narrow ? 15 : 14)),
        if (_chunkStatusText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(_chunkStatusText,
                style: UITheme.bodyStyle(size: narrow ? 14 : 13, color: UITheme.orangeShadow)),
          ),
      ],
    );
    Widget navBtn(String label, VoidCallback? onTap) => StorybookSoftButton(
          label: label,
          onPressed: onTap,
          tintBg: UITheme.bgSurface,
          textColor: UITheme.orangeShadow,
          fontSize: fs,
          radius: 12,
          height: bh,
        );
    final ctrls = Row(
      mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Flexible(child: navBtn(narrow ? '◀ Prev' : '◀ Prev Chunk', prevDisabled ? null : () => _stepGoChunk(-1))),
        const SizedBox(width: 6),
        Flexible(child: navBtn(narrow ? 'Next ▶' : 'Next Chunk ▶', nextDisabled ? null : () => _stepGoChunk(1))),
        if (showStitch) ...[
          const SizedBox(width: 6),
          Flexible(
            child: StorybookSoftButton(
              label: 'Stitch Bars 1–${_stitchOfferBar + 1}',
              onPressed: () {
                startStitchPass();
                AudioEngine.instance.playSfx('tap');
                if (_isPlaying) startSong();
              },
              tintBg: UITheme.sageTint,
              textColor: UITheme.greenShadow,
              fontSize: fs,
              radius: 12,
              height: bh,
            ),
          ),
        ],
      ],
    );
    return Container(
      key: const Key('songbook_step_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: UITheme.goldTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Color.lerp(UITheme.yellow, UITheme.borderSoft, 0.35)!),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [info, const SizedBox(height: 6), ctrls],
            )
          : Row(children: [Expanded(child: info), const SizedBox(width: 10), ctrls]),
    );
  }

  // --- Notation (strict 3-tier policy) ---------------------------------------------------

  double _laneHeight(bool narrow) {
    if (_isVoice) return narrow ? 220.0 : 176.0;
    final clef = _lane.activeClef;
    final isBowed = _inst == MusicTheory.instrumentViolin || _inst == MusicTheory.instrumentCello;
    var h = clef == 'grand'
        ? (narrow ? 155.0 : 190.0)
        : (narrow ? (isBowed ? 152.0 : 162.0) : 166.0);
    if (isVirtualInstrumentCollapsed) h += narrow ? 76.0 : 96.0;
    return h;
  }

  Widget _buildNotation(double w, bool narrow) {
    final showPage = !_isVoice && _viewMode == 'page';
    if (showPage) {
      final mod = InstrumentRegistry.getModule(_inst);
      return SheetPageWidget(
        key: const Key('songbook_page_view'),
        controller: _lane,
        displayOctaveShift: mod.writtenStaffMidiOffset,
        troubleBars: _troubleBars.toSet(),
        compactSingleSystem: narrow && !isVirtualInstrumentCollapsed && !_hideCues,
        onBarTapped: _onPageBarTapped,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(_isVoice ? 12 : 6),
      child: SongPlayAlongWidget(
        key: const Key('songbook_lane'),
        controller: _lane,
        height: _laneHeight(narrow),
      ),
    );
  }

  Widget _buildMicStandRow(bool narrow) {
    final inst = _inst;
    var noun = 'Fingering';
    if (inst == MusicTheory.instrumentPiano || inst == MusicTheory.instrumentTheory) {
      noun = 'Keys';
    } else if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      noun = 'Fretboard';
    } else if (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello) {
      noun = 'Fingerboard';
    } else if (inst == MusicTheory.instrumentTrumpet) {
      noun = 'Valves';
    }
    final isMidi = _lastPracticeMode == AppState.practiceModeMidi;
    return Row(
      key: const Key('songbook_mic_stand_row'),
      children: [
        Expanded(
          child: Text(
            isMidi
                ? (narrow
                    ? 'MIDI Keyboard · Play from the sheet!'
                    : 'MIDI Keyboard: ready — play straight from the sheet music!')
                : (narrow
                    ? 'Real Instrument Mic · Play from the sheet!'
                    : 'Real Instrument Mic: listening — play straight from the sheet music!'),
            style: UITheme.bodyBoldStyle(size: narrow ? 14 : 13, color: UITheme.roseShadow),
          ),
        ),
        const SizedBox(width: 8),
        StorybookSoftButton(
          key: const Key('songbook_inst_toggle'),
          label: _showVirtualInst ? 'Hide $noun' : 'Show $noun',
          onPressed: () {
            setVirtualInstrumentVisible(!_showVirtualInst);
            AudioEngine.instance.playSfx('tap');
          },
          tintBg: _showVirtualInst ? UITheme.bgSubtle : UITheme.roseTint,
          textColor: _showVirtualInst ? UITheme.textDark : UITheme.roseShadow,
          fontSize: narrow ? 14 : 13,
          radius: 12,
          height: narrow ? 44 : 36,
        ),
      ],
    );
  }

  Widget _centerNote(String text, bool narrow) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(text,
            textAlign: TextAlign.center,
            style: UITheme.bodyBoldStyle(size: narrow ? 14 : 13, color: UITheme.purpleShadow)),
      );

  Widget _buildInstrumentStage(double w, bool narrow) {
    final inst = _inst;
    final nmode = MusicTheory.getNotationMode(inst);
    final guided = _cueStage == AppState.cueStageGuided;
    final showFingering = guided || _demoPlaying;
    final tm = _currentTargetMidi();
    final cur = _currentEvent();
    final sep = narrow ? 5.0 : 8.0;

    if (_hideCues) {
      if (nmode != MusicTheory.notationStaffOnly) {
        final msg = nmode == MusicTheory.notationPitchBarOnly
            ? 'Sing into your mic and match the glowing pitch bar above!'
            : 'Sight-Reading Mode: Read the black-ink sheet music above & watch the thin intonation bar!';
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PitchMeterWidget(
            key: const Key('songbook_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: nmode != MusicTheory.notationPitchBarOnly,
          ),
          SizedBox(height: sep),
          _centerNote(msg, narrow),
        ]);
      }
      return _centerNote(
          'Sight-Reading Mode: Read the black-ink sheet music above and play on your real instrument (Mic), MIDI keyboard, or keys!',
          narrow);
    }

    switch (inst) {
      case MusicTheory.instrumentVoice:
        final thin = narrow;
        final hear = StorybookSoftButton(
          key: const Key('songbook_hear_target'),
          label: 'Hear Target Note',
          onPressed: () {
            final t = _currentTargetMidi();
            if (t >= 0) {
              MicPitchEngine.instance.suppressForMs(800);
              AudioEngine.instance.playNote(t, duration: 0.9, timbre: 'voice', volume: 0.9);
            }
          },
          tintBg: UITheme.purpleTint,
          textColor: UITheme.purpleShadow,
          fontSize: narrow ? 15 : 13,
          height: narrow ? 48 : 44,
          expand: narrow,
        );
        final quiet = StorybookSoftButton(
          key: const Key('songbook_quiet_room'),
          label: 'Quiet Room: Advance Note',
          onPressed: () {
            final t = _currentTargetMidi();
            if (t >= 0) {
              MicPitchEngine.instance.suppressForMs(500);
              AudioEngine.instance.playNote(t, duration: 0.65, timbre: 'voice', volume: 0.85);
              _handlePlayedMidi(t);
            }
          },
          tintBg: UITheme.bgSubtle,
          textColor: narrow ? UITheme.textDark : UITheme.textMuted,
          fontSize: narrow ? 15 : 13,
          height: narrow ? 48 : 44,
          expand: narrow,
        );
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PitchMeterWidget(key: const Key('songbook_meter'), controller: _meter, thinMode: thin),
          SizedBox(height: sep),
          if (narrow) ...[hear, SizedBox(height: sep), quiet] else
            Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [hear, quiet]),
        ]);
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PitchMeterWidget(
            key: const Key('songbook_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: !guided,
          ),
          SizedBox(height: sep),
          BowedStringWidget(
            key: const Key('songbook_bowed'),
            instrumentId: inst,
            targetMidi: tm,
            liveMidiFloat: _liveMidiFloat,
            liveDetected: _liveDetected,
            sightReadMode: !showFingering,
            showFingerTapes: showFingering,
            onNoteTapped: _handlePlayedMidi,
            height: narrow ? 176 : 196,
          ),
        ]);
      case MusicTheory.instrumentOtamatone:
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PitchMeterWidget(
            key: const Key('songbook_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: !showFingering,
          ),
          SizedBox(height: sep),
          OtamatoneWidget(
            key: const Key('songbook_otamatone'),
            targetMidi: tm,
            liveMidiFloat: _liveMidiFloat,
            liveDetected: _liveDetected,
            showNoteGuides: showFingering,
            sightReadMode: !showFingering,
            onNoteTapped: _handlePlayedMidi,
            height: narrow ? 156 : 172,
          ),
        ]);
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        final isUke = inst == MusicTheory.instrumentUkulele;
        final chord = '${cur?['chord'] ?? 'C'}';
        final chordTable = isUke ? MusicTheory.ukuleleChords : MusicTheory.guitarChords;
        final validChord = chordTable.containsKey(chord) ? chord : null;
        int hi = 0;
        for (final ev in _events) {
          if (!NotationKit.isRestEvent(ev)) {
            hi = math.max(hi, NotationKit.eventMidi(ev));
          }
        }
        final dynamicFrets = hi >= 70 ? 8 : 5;
        final label = '${cur?['label'] ?? (tm >= 0 ? MusicTheory.midiToFullName(tm) : '')}';
        final title = showFingering ? 'Next: $label (Chord: $chord)' : 'Chord: $chord';
        final Widget board = isUke
            ? UkuleleFretboardWidget(
                key: const Key('songbook_ukulele'),
                targetChord: validChord,
                guideMidi: showFingering && tm >= 0 ? tm : null,
                title: title,
                showStringNames: showFingering,
                startFret: 1,
                numFrets: dynamicFrets,
                onStringFretTapped: (s, f, midi) => _handlePlayedMidi(midi),
                onStrummed: (_) => _strumCurrentChord(fromSwipe: true),
                autoPlayAudio: true,
                height: 195,
              )
            : GuitarFretboardWidget(
                key: const Key('songbook_guitar'),
                targetChord: validChord,
                guideMidi: showFingering && tm >= 0 ? tm : null,
                title: title,
                showStringNames: showFingering,
                startFret: 1,
                numFrets: dynamicFrets,
                onStringFretTapped: (s, f, midi) => _handlePlayedMidi(midi),
                onStrummed: (_) => _strumCurrentChord(fromSwipe: true),
                autoPlayAudio: true,
                height: 195,
              );
        final side = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Read the sheet music above — pluck any fret or strum the chord!',
                textAlign: TextAlign.center, style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
            const SizedBox(height: 10),
            StorybookButton(
              key: const Key('songbook_strum'),
              label: 'STRUM CURRENT CHORD / ADVANCE',
              onPressed: _strumCurrentChord,
              fillColor: UITheme.orange,
              shadowColor: UITheme.orangeShadow,
              fontSize: 14,
              height: 50,
              expand: true,
            ),
          ],
        );
        return responsiveSplit(
          stacked: w < 720.0,
          primary: board,
          secondary: side,
          gap: 12,
          stackedGap: sep,
          secondaryWidth: 250,
        );
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        final showWindDiagram = showFingering || _bridgePeekFingering;
        if (!showWindDiagram) {
          return Center(
            child: StorybookSoftButton(
              key: const Key('songbook_bridge_fingering_toggle'),
              label: 'Show Fingering',
              onPressed: () {
                _setState(() => _bridgePeekFingering = true);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: narrow ? 14 : 13,
              radius: 12,
              height: narrow ? 42 : 36,
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(240.0, math.min(w, 560.0))),
                child: WindFingeringWidget(
                  key: const Key('songbook_wind'),
                  instrumentId: inst,
                  targetMidi: tm >= 0 ? tm : 74,
                  showFingering: showWindDiagram,
                  onNotePlayed: _handlePlayedMidi,
                  height: 158,
                ),
              ),
            ),
            if (!guided && !_demoPlaying && _bridgePeekFingering) ...[
              const SizedBox(height: 6),
              Center(
                child: StorybookSoftButton(
                  key: const Key('songbook_bridge_fingering_toggle'),
                  label: 'Hide Fingering',
                  onPressed: () {
                    _setState(() => _bridgePeekFingering = false);
                    AudioEngine.instance.playSfx('tap');
                  },
                  tintBg: UITheme.bgSubtle,
                  textColor: UITheme.textMuted,
                  fontSize: narrow ? 13.5 : 12.5,
                  radius: 12,
                  height: narrow ? 38 : 34,
                ),
              ),
            ],
          ],
        );
      case MusicTheory.instrumentTrumpet:
        final showTrumpetDiagram = showFingering || _bridgePeekFingering;
        if (!showTrumpetDiagram) {
          return Center(
            child: StorybookSoftButton(
              key: const Key('songbook_bridge_fingering_toggle'),
              label: 'Show Valves',
              onPressed: () {
                _setState(() => _bridgePeekFingering = true);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: narrow ? 14 : 13,
              radius: 12,
              height: narrow ? 42 : 36,
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(240.0, math.min(w, 560.0))),
                child: TrumpetValveWidget(
                  key: const Key('songbook_trumpet'),
                  targetMidi: tm >= 0 ? tm : 65,
                  showGuide: showTrumpetDiagram,
                  hideTargetName: !showTrumpetDiagram,
                  autoPlayAudio: false,
                  onNoteBlown: (midi, _) {
                    final ok = !_isPlaying ||
                        tm < 0 ||
                        midi == tm ||
                        MusicTheory.posMod(midi, 12) == MusicTheory.posMod(tm, 12);
                    if (ok) {
                      AudioEngine.instance.playNote(midi, duration: 0.75, timbre: 'trumpet', volume: 0.85);
                    }
                    _handlePlayedMidi(midi);
                  },
                  height: 162,
                ),
              ),
            ),
            if (!guided && !_demoPlaying && _bridgePeekFingering) ...[
              const SizedBox(height: 6),
              Center(
                child: StorybookSoftButton(
                  key: const Key('songbook_bridge_fingering_toggle'),
                  label: 'Hide Valves',
                  onPressed: () {
                    _setState(() => _bridgePeekFingering = false);
                    AudioEngine.instance.playSfx('tap');
                  },
                  tintBg: UITheme.bgSubtle,
                  textColor: UITheme.textMuted,
                  fontSize: narrow ? 13.5 : 12.5,
                  radius: 12,
                  height: narrow ? 38 : 34,
                ),
              ),
            ],
          ],
        );
      default:
        final r = _pianoRange();
        return PianoWidget(
          key: const Key('songbook_piano'),
          startMidi: r.$1,
          endMidi: r.$2,
          colorKeys: guided && AppState.instance.colorKeysEnabled,
          showLabels: guided,
          guideMidis: _pianoGuides(),
          keyboardInputEnabled: true,
          onNotePressed: _handlePlayedMidi,
          height: narrow ? 174 : 168,
        );
    }
  }

  // --- Result card -----------------------------------------------------------------------

  Widget _buildResultCard(double w) {
    final r = _result!;
    final stars = (r['stars'] as int).clamp(0, 3);
    final starStr = formatStars(stars, separator: ' ');
    final timing = r['timing'] as Map<String, dynamic>;
    final drillStart = r['drill_start'] as int;
    final drillEnd = r['drill_end'] as int;
    final tPct = (timing['on_beat_pct'] as double).round();
    final tCol = tPct >= 80 ? UITheme.green : (tPct >= 55 ? UITheme.yellowShadow : UITheme.orange);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Song Complete!  $starStr', style: UITheme.displayStyle(size: 19, color: UITheme.greenShadow)),
        const SizedBox(height: 3),
        Text('${r['title']} (${r['culture']})  |  ${r['hits']}/${r['total']} notes (${r['acc_pct']}%)  |  +50 XP',
            style: UITheme.bodyStyle(size: 13)),
        if ((timing['total'] as int) >= 3) ...[
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StorybookPill(
                key: const Key('songbook_rhythm_pill'),
                text: 'Rhythm Precision: $tPct% On Beat',
                backgroundColor: tCol,
                fontSize: 13),
            Text('${timing['tip']}', style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
          ]),
        ],
      ],
    );
    final actions = Wrap(spacing: 8, runSpacing: 6, children: [
      if (drillStart >= 0)
        StorybookSoftButton(
          key: const Key('songbook_drill'),
          label: drillStart == drillEnd
              ? 'Drill Bar ${drillStart + 1} at 75% Speed'
              : 'Drill Bars ${drillStart + 1}–${drillEnd + 1} at 75% Speed',
          onPressed: () => drillBars(drillStart, drillEnd, 0.75),
          tintBg: UITheme.orangeTint,
          textColor: UITheme.orangeShadow,
          fontSize: 13,
          height: 44,
        ),
      StorybookButton(
        key: const Key('songbook_next_song'),
        label: 'NEXT SONG ▶',
        onPressed: _pickNextSong,
        fillColor: UITheme.green,
        shadowColor: UITheme.greenShadow,
        fontSize: 14,
        height: 44,
      ),
    ]);
    final vertical = w < 640.0;
    return StorybookCard(
      key: const Key('songbook_result_card'),
      color: const Color(0xFFFFF9EA),
      borderColor: UITheme.yellow,
      borderWidth: 2,
      radius: 16,
      padding: const EdgeInsets.all(12),
      child: vertical
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              const MascotWidget(mood: 'excited', size: 64, tappable: false),
              const SizedBox(height: 8),
              info,
              const SizedBox(height: 8),
              actions,
            ])
          : Row(children: [
              const MascotWidget(mood: 'excited', size: 64, tappable: false),
              const SizedBox(width: 12),
              Expanded(child: info),
              const SizedBox(width: 12),
              Flexible(child: actions),
            ]),
    );
  }
}
