// Full-screen distraction-free lesson runner.
//
// Supports every ExerciseGenerator exercise type (multiple choice, piano find /
// chord build, guitar & ukulele string find / chord build, chord progressions,
// scales, play-from-staff phrases, bowed play-along, winds & brass, rhythm tap,
// compose, mic pitch / melody / vocal siren glide and echo play), Teach-First
// micro-cards, the strict 3-Tier Notation Policy, mistake re-queue, SRS skill
// tracking and the post-lesson LessonSummaryView.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/fingering_guide.dart';
import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/composition_evaluator.dart';
import '../data/curriculum.dart';
import '../data/exercise_generator.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/fingering_guide_strip.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/lesson_summary_view.dart';
import '../widgets/lesson_teach_card.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/melody_composer_widget.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/nav_icon_widget.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/rhythm_pad_widget.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/ukulele_fretboard_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'screen_helpers.dart';

class LessonSessionScreen extends StatefulWidget {
  const LessonSessionScreen({
    super.key,
    required this.lesson,
    this.instrumentId,
    this.exercisesOverride,
    this.isDailyPitch = false,
    this.isSmartReview = false,
    this.onExit,
    this.onNextLesson,
  });

  /// Curriculum lesson map (`id`, `title`, `xp`, `gems`, `generator`, ...).
  /// For Daily Pitch an optional `mode` (`mixed` / `ear` / `mic`) is honored.
  final Map<String, dynamic> lesson;

  /// Instrument to practice on (defaults to `AppState.instance.activeInstrument`).
  final String? instrumentId;

  /// Explicit exercise queue (skips the ExerciseGenerator).
  final List<Map<String, dynamic>>? exercisesOverride;
  final bool isDailyPitch;
  final bool isSmartReview;

  /// Close (X) or summary "Back to Path".
  final VoidCallback? onExit;

  /// Summary "NEXT LESSON →". When null, the next lesson starts in place.
  final void Function(Map<String, dynamic> nextLesson)? onNextLesson;

  static const int maxHearts = 5;
  static const double smallMobileBreakpoint = 560.0;
  static const Duration chordAutoAdvance = Duration(milliseconds: 220);
  static const double phraseBeatBpm = 76.0;
  static const double phraseMicOnsetLagSec = 0.32;

  /// Classifies an onset (in beats, 0 = first downbeat after the count-in).
  static String classifyBeatTiming(double beatPos, [double subdivision = 1.0]) {
    final sub = math.max(0.25, subdivision);
    final tol = math.min(0.22, sub * 0.4);
    if (beatPos < -tol) return 'early';
    final nearest = (beatPos / sub).roundToDouble() * sub;
    final err = beatPos - nearest;
    if (err.abs() <= tol) return 'on_beat';
    return err < 0.0 ? 'early' : 'late';
  }

  /// Formats internal chord keys (`G_inv` -> `G/B`, `F_inv` -> `F/C`) cleanly.
  static String formatChordSymbol(String sym) {
    final s = sym.trim();
    if (s.isEmpty) return s;
    final entry = MusicTheory.pianoChords[s];
    if (entry != null && entry['symbol'] != null) {
      return entry['symbol'].toString();
    }
    return s;
  }

  /// Standard piano finger numbers: 1-3-5 root/2nd-inv triads, 1-2-5 1st-inv
  /// triads (e.g. G/B: B3–D4–G4), 1-2-3-5 4-note chords.
  static Map<int, Object> fingerHintsForChord(List<int> midis) {
    final notes = midis.toSet().toList()..sort();
    List<String> pattern;
    if (notes.length == 3) {
      final lowStep = notes[1] - notes[0];
      final highStep = notes[2] - notes[1];
      pattern = (lowStep <= 4 && highStep >= 5) ? ['1', '2', '5'] : ['1', '3', '5'];
    } else {
      pattern = switch (notes.length) {
        4 => ['1', '2', '3', '5'],
        2 => ['1', '5'],
        _ => <String>[],
      };
    }
    return {for (var i = 0; i < math.min(pattern.length, notes.length); i++) notes[i]: pattern[i]};
  }

  /// Right-hand thumb-under scale fingering.
  static Map<int, Object> fingerHintsForScale(List<int> midis) {
    final asc = <int>[];
    for (final m in midis) {
      if (asc.isNotEmpty && m <= asc.last) break;
      asc.add(m);
    }
    final pattern = switch (asc.length) {
      8 => ['1', '2', '3', '1', '2', '3', '4', '5'],
      15 => ['1', '2', '3', '1', '2', '3', '4', '1', '2', '3', '1', '2', '3', '4', '5'],
      5 => ['1', '2', '3', '4', '5'],
      _ => <String>[],
    };
    return {for (var i = 0; i < math.min(pattern.length, asc.length); i++) asc[i]: pattern[i]};
  }

  /// Pitch-class set equality (octave-agnostic chord match). When
  /// [requireBassInversion] is true (e.g. slash inversions like `G/B`, `F/C`),
  /// also requires the lowest pressed note to match the target bass pitch class.
  static bool pianoMatchesChord(
    Iterable<int> selected,
    Iterable<int> target, {
    bool requireBassInversion = false,
  }) {
    final selList = selected.toList();
    final tgtList = target.toList();
    final t = {for (final m in tgtList) MusicTheory.posMod(m, 12)};
    final u = {for (final m in selList) MusicTheory.posMod(m, 12)};
    if (t.length != u.length || !t.containsAll(u)) return false;
    if (requireBassInversion && selList.isNotEmpty && tgtList.isNotEmpty) {
      final lowestSel = selList.reduce(math.min);
      final lowestTgt = tgtList.reduce(math.min);
      if (MusicTheory.posMod(lowestSel, 12) != MusicTheory.posMod(lowestTgt, 12)) {
        return false;
      }
    }
    return true;
  }

  /// String indices whose fretted finger stays planted between [prevSym] and [nextSym]
  /// (requires both the fret AND the assigned finger number to match!).
  static List<int> anchorStringsBetween(String instrumentId, String prevSym, String nextSym) {
    final table =
        instrumentId == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
    if (!table.containsKey(prevSym) || !table.containsKey(nextSym) || prevSym == nextSym) {
      return const <int>[];
    }
    final pf = (table[prevSym]!['frets'] as List).cast<int>();
    final nf = (table[nextSym]!['frets'] as List).cast<int>();
    final pFingers = (table[prevSym]!['fingers'] as List?)?.cast<int>() ?? const <int>[];
    final nFingers = (table[nextSym]!['fingers'] as List?)?.cast<int>() ?? const <int>[];
    final len = math.min(math.min(pf.length, nf.length), math.min(pFingers.length, nFingers.length));
    final out = <int>[];
    for (var s = 0; s < len; s++) {
      if (pf[s] > 0 && pf[s] == nf[s] && pFingers[s] > 0 && pFingers[s] == nFingers[s]) {
        out.add(s);
      }
    }
    return out;
  }

  /// Guitar & Ukulele anchor-finger tip between two chords.
  static String anchorTipText(String instrumentId, String prevSym, String nextSym) {
    final table =
        instrumentId == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
    if (!table.containsKey(prevSym) || !table.containsKey(nextSym) || prevSym == nextSym) return '';
    final pf = (table[prevSym]!['frets'] as List).cast<int>();
    final anchors = anchorStringsBetween(instrumentId, prevSym, nextSym);
    final parts = [for (final s in anchors) 'String ${pf.length - s} Fret ${pf[s]}'];
    if (parts.isEmpty) {
      return 'Switch Tip: Lift all fingers together and land the $nextSym shape as one unit ($prevSym → $nextSym)!';
    }
    return 'Anchor Tip: Keep ${parts.join(' & ')} planted from $prevSym → $nextSym!';
  }

  @override
  State<LessonSessionScreen> createState() => LessonSessionScreenState();
}

class LessonSessionScreenState extends State<LessonSessionScreen> {
  // --- Session ---------------------------------------------------------------
  String _sessionId = '';
  String _sessionTitle = '';
  String _instrumentId = MusicTheory.instrumentPiano;
  bool _isDailyPitch = false;
  bool _isSmartReview = false;
  int _unitIndex = -1;
  bool _showFingeringGuide = true;
  bool _showVirtualInstrument = false;
  int _baseXp = 35;
  int _baseGems = 15;
  List<Map<String, dynamic>> _exercises = [];
  int _exIndex = 0;
  int _hearts = LessonSessionScreen.maxHearts;
  int _correctCount = 0;
  int _attemptsCount = 0;
  int _combo = 0;
  final Set<int> _teachShownFor = {};
  bool _showingTeachCard = false;
  final List<Map<String, dynamic>> _missedExercises = [];
  final Set<int> _missedIdx = {};
  bool _inMistakeReview = false;
  final List<Map<String, dynamic>> _sessionSkills = [];
  Map<String, dynamic>? _summaryParams;

  // --- Per-exercise ------------------------------------------------------------
  int _exToken = 0;
  bool _answered = false;
  bool _feedbackVisible = false;
  bool _feedbackCorrect = true;
  String _feedbackTitle = '';
  String _feedbackDetail = '';
  String _mood = 'thinking';
  bool _hintVisible = false;
  String _hintText = '';
  int _mcqPicked = -1;
  int _highlightString = -1;

  List<int> _pianoSelected = [];
  List<int> _pianoGuides = [];
  List<int> _hlCorrect = [];
  List<int> _hlWrong = [];
  Map<int, Object> _fingerHints = const {};

  bool _hasChordSlots = false;
  bool _chordSlotsClear = false;
  bool _chordShowSlotNames = true;
  List<int> _chordTargetPcs = [];
  List<int> _chordTargetMidis = [];
  final Set<int> _chordLockedPcs = {};
  bool _chordAutoPending = false;
  bool _chordMicActive = false;
  int _chordMicHoldPc = -1;
  double _chordMicHold = 0.0;

  List<String> _comboChords = [];
  int _comboStep = 0;
  List<int>? _comboFrets;
  double _comboBpm = 72;
  bool _comboMetroOn = false;
  double _comboMetroAccum = 0.0;
  int _comboBeatIdx = 0;

  List<int> _scaleNotes = [];
  int _scaleStep = 0;
  bool _scaleMultiOct = false;

  bool _phraseActive = false;
  String _phraseInst = MusicTheory.instrumentPiano;
  List<int> _phraseNotes = [];
  List<double> _phraseDurs = [];
  int _phraseStep = 0;
  double _phraseMicHold = 0.0;
  bool _phraseExactOct = false;
  String _phraseStatus = '';
  bool _phraseBeatOn = false;
  bool _phraseBeatRunning = false;
  double _phraseBeatPos = -4.0;
  int _phraseBeatLastTick = -99;
  int _phraseTimingHits = 0;
  int _phraseTimingTotal = 0;
  String _phraseChip = 'Count-In';
  Color _phraseChipFg = UITheme.textMuted;
  Color _phraseChipBg = UITheme.bgSubtle;
  int _laneOffset = 0;

  bool _bowedActive = false;
  String _bowedInst = MusicTheory.instrumentViolin;
  List<int> _bowedNotes = [];
  List<Map<String, num>> _bowedStats = [];
  int _bowedStep = 0;
  double _bowedHold = 0.0;
  bool _bowedMetroOn = false;
  double _bowedBpm = 72;
  bool _bowedMetroRunning = false;
  double _bowedMetroBeat = -4.0;
  int _bowedLastTick = -99;
  String _bowedMetroLbl = '';

  bool _wbActive = false;
  String _wbInst = MusicTheory.instrumentFlute;
  List<int> _wbNotes = [];
  int _wbStep = 0;
  double _wbHold = 0.0;
  bool _diziOverblow = false;

  bool _echoActive = false;
  String _echoInst = MusicTheory.instrumentPiano;
  List<int> _echoNotes = [];
  int _echoStep = 0;
  int _echoMistakes = 0;
  double _echoMicHold = 0.0;
  bool _echoExactOct = false;
  bool _echoFirstShown = false;
  bool _echoRevealed = false;

  bool _quietMode = false;
  bool _usingFallback = false;
  int _fallbackStep = 0;
  List<int> _micTargets = [];
  List<int> _glideTargets = [];

  bool get quietModeEnabled => _quietMode;

  int _srMicTarget = -1;
  double _srMicHold = 0.0;
  String _srKind = '';

  double _liveMidiF = -1.0;
  bool _liveDetected = false;
  int _keyAnchorRoot = -1;
  int _micIgnoreUntilMs = 0;
  int _anchorMuteUntilMs = 0;
  List<int> _composeSteps = List<int>.filled(8, -1);

  // --- Controllers ---------------------------------------------------------------
  final PitchMeterController _meter = PitchMeterController();
  final VocalPitchLaneController _lane = VocalPitchLaneController();
  final ToneCoachController _tone = ToneCoachController();
  bool _hasMeter = false;
  bool _hasLane = false;
  bool _hasTone = false;

  GlobalKey<FrettedBoardState> _fretKey = GlobalKey<FrettedBoardState>();
  GlobalKey<WindFingeringWidgetState> _windKey = GlobalKey<WindFingeringWidgetState>();
  GlobalKey<TrumpetValveWidgetState> _trumpetKey = GlobalKey<TrumpetValveWidgetState>();
  GlobalKey<RhythmPadWidgetState> _rhythmKey = GlobalKey<RhythmPadWidgetState>();

  final List<Timer> _timers = [];
  Timer? _ticker;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  StreamSubscription<MidiNoteEvent>? _midiSub;
  final Stopwatch _clock = Stopwatch()..start();
  final FocusNode _focusNode = FocusNode(debugLabel: 'lesson_session');

  // ---------------------------------------------------------------------------
  // Public inspection API (tests / shell)
  // ---------------------------------------------------------------------------
  int get exerciseIndex => _exIndex;
  int get exerciseCount => _exercises.length;
  int get unitIndex => _unitIndex;
  bool get showFingeringGuide => _showFingeringGuide;
  bool get effectiveShowFingering => _effectiveShowFingering;
  bool get showVirtualInstrument => _showVirtualInstrument;
  int get hearts => _hearts;
  int get correctCount => _correctCount;
  int get attemptsCount => _attemptsCount;
  bool get isShowingTeachCard => _showingTeachCard;
  bool get isInMistakeReview => _inMistakeReview;
  bool get isShowingSummary => _summaryParams != null;
  bool get isAnswered => _answered;
  bool get isPreparingAudio => _preparingPromptAudio;
  bool get isKeyAnchorVisible => _isKeyAnchorExercise(_currentType);
  int get keyAnchorRoot => _keyAnchorRoot;
  bool get isPhraseBeatGuideOn => _phraseBeatOn;
  bool get isPhraseBeatRunning => _phraseBeatRunning;
  int get phraseOnBeatPercent =>
      _phraseTimingTotal <= 0 ? 0 : (100.0 * _phraseTimingHits / _phraseTimingTotal).round();
  List<Map<String, dynamic>> get sessionSkills => [for (final s in _sessionSkills) Map<String, dynamic>.from(s)];
  List<Map<String, dynamic>> get exercises => List.unmodifiable(_exercises);
  Map<String, dynamic> get currentExercise =>
      _exIndex < _exercises.length ? _exercises[_exIndex] : const <String, dynamic>{};
  String get currentExerciseType => _currentType;
  VocalPitchLaneController get vocalLaneController => _lane;
  PitchMeterController get pitchMeterController => _meter;

  String get _currentType => (currentExercise['type'] ?? 'multiple_choice').toString();
  int get _nowMs => _clock.elapsedMilliseconds;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    _midiSub = MidiInputEngine.instance.noteStream.listen((e) {
      if (e.isNoteOn) _onMidiNoteOn(e.midi, e.normalizedVelocity);
    });
    _lane.onTargetLocked = _onLaneTargetLocked;
    _lane.onAllCompleted = _onLaneAllCompleted;
    _initSessionFromWidget();
  }

  @override
  void dispose() {
    _audioPrepToken++;
    _cancelTimers();
    _ticker?.cancel();
    _micSub?.cancel();
    _midiSub?.cancel();
    _lane.onTargetLocked = null;
    _lane.onAllCompleted = null;
    AudioEngine.instance.stopTrack();
    unawaited(MicPitchEngine.instance.stopListening());
    _meter.dispose();
    _lane.dispose();
    _tone.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _cancelPreviewHighlight();
  }

  Timer? _previewSyncTimer;
  List<({double delaySec, int idx, int midi, String chord})> _previewSteps = const [];
  double _previewEndDelaySec = 0.0;
  double _previewFallbackSec = 0.0;
  int _previewAppliedIdx = -1;
  bool _previewActive = false;
  int _previewStepIdx = -1;
  int _previewMidi = -1;
  String _previewChord = '';

  /// True while a "Hear Piece" preview is actively highlighting fingerings.
  bool get isPreviewingFingering =>
      _previewActive || _previewStepIdx >= 0 || _previewMidi >= 0 || _previewChord.isNotEmpty;

  /// Active MIDI note currently highlighted by "Hear Piece" (or -1 when idle).
  int get previewHighlightMidi => _previewMidi;

  /// Active step index highlighted by "Hear Piece" (or -1 when idle).
  int get previewHighlightStep => _previewStepIdx;

  void _cancelPreviewHighlight({bool rebuild = false}) {
    _previewSyncTimer?.cancel();
    _previewSyncTimer = null;
    _previewSteps = const [];
    _previewEndDelaySec = 0.0;
    _previewFallbackSec = 0.0;
    _previewAppliedIdx = -1;
    final had = isPreviewingFingering;
    _previewActive = false;
    _previewStepIdx = -1;
    _previewMidi = -1;
    _previewChord = '';
    if (rebuild && had && mounted) setState(() {});
  }

  void _schedulePreviewSteps(
    List<({double delaySec, int idx, int midi, String chord})> steps,
    double endDelaySec,
  ) {
    _cancelPreviewHighlight();
    if (steps.isEmpty) return;
    final token = _exToken;
    _previewSteps = steps;
    _previewEndDelaySec = math.max(0.12, endDelaySec);
    _previewFallbackSec = 0.0;
    _previewAppliedIdx = -1;
    _previewActive = true;

    void syncVisual() {
      if (!mounted || token != _exToken || _answered || !_previewActive) {
        _cancelPreviewHighlight(rebuild: true);
        return;
      }
      final audioSec = AudioEngine.instance.activeTrackPositionSec ?? _previewFallbackSec;
      final visualSec = audioSec - AudioEngine.instance.outputLatencySec;
      if (visualSec >= _previewEndDelaySec) {
        _cancelPreviewHighlight(rebuild: true);
        if (_hasMeter) {
          final restore = _currentRestoreTargetMidi();
          if (restore >= 0) _meter.setTargetMidi(restore, instrumentId: _instrumentId);
        }
        return;
      }
      var match = -1;
      for (var i = 0; i < _previewSteps.length; i++) {
        if (_previewSteps[i].delaySec <= visualSec + 1e-4) {
          match = i;
        } else {
          break;
        }
      }
      if (match != _previewAppliedIdx) {
        _previewAppliedIdx = match;
        if (match >= 0) {
          final s = _previewSteps[match];
          if (_hasMeter && s.midi >= 0) {
            _meter.setTargetMidi(s.midi, instrumentId: _instrumentId);
          }
          setState(() {
            _previewStepIdx = s.idx;
            _previewMidi = s.midi;
            _previewChord = s.chord;
          });
        }
      }
    }

    syncVisual();
    if (!_previewActive) return;
    _previewSyncTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      _previewFallbackSec += 0.03;
      syncVisual();
    });
  }

  int _currentRestoreTargetMidi() {
    switch (_currentType) {
      case 'staff_play_phrase':
        return _phraseStep < _phraseNotes.length ? _phraseNotes[_phraseStep] : -1;
      case 'scale_play':
        return _scaleStep < _scaleNotes.length ? _scaleNotes[_scaleStep] : -1;
      case 'bowed_play_along':
        return _bowedStep < _bowedNotes.length ? _bowedNotes[_bowedStep] : -1;
      case 'wind_brass_play':
        return _wbStep < _wbNotes.length ? _wbNotes[_wbStep] : -1;
      default:
        return -1;
    }
  }

  void _later(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) fn();
    });
    _timers.add(t);
  }

  void _initSessionFromWidget() {
    final lesson = widget.lesson;
    final inst = widget.instrumentId ?? AppState.instance.activeInstrument;
    final vr = AppState.instance.vocalRangeId;
    List<Map<String, dynamic>> exs;
    String sid;
    String title;
    int xp;
    int gems;
    bool daily = widget.isDailyPitch;
    if (widget.isDailyPitch) {
      final mode = (lesson['mode'] ?? 'mixed').toString();
      exs = widget.exercisesOverride ??
          ExerciseGenerator.generateDailyPitch(mode: mode, instrumentId: inst, vocalRangeId: vr);
      sid = (lesson['id'] ?? 'daily_pitch_$mode').toString();
      title = (lesson['title'] ?? 'Daily Pitch Training (${capitalizeFirst(mode)})').toString();
      xp = _i(lesson['xp'], mode == 'mic' ? 55 : (mode == 'mixed' ? 50 : 45));
      gems = _i(lesson['gems'], 20);
    } else if (widget.isSmartReview) {
      exs = widget.exercisesOverride ??
          ExerciseGenerator.generateSmartReviewSession(inst, vocalRangeId: vr, count: 5);
      sid = (lesson['id'] ?? 'smart_review_$inst').toString();
      title = (lesson['title'] ?? 'Smart Review').toString();
      xp = _i(lesson['xp'], 35);
      gems = _i(lesson['gems'], 15);
    } else {
      exs = widget.exercisesOverride ?? ExerciseGenerator.generateForLesson(lesson, inst, vr);
      sid = (lesson['id'] ?? 'lesson').toString();
      title = (lesson['title'] ?? 'Lesson').toString();
      xp = _i(lesson['xp'], 35);
      gems = _i(lesson['gems'], 15);
    }
    final int resolvedUnitIndex = (daily || widget.isSmartReview)
        ? -1
        : (lesson['unit_idx'] is num
            ? (lesson['unit_idx'] as num).toInt()
            : Curriculum.findLessonUnitIndex(sid, inst));
    startSession(
      sessionId: sid,
      title: title,
      exercises: exs,
      isDailyPitch: daily,
      isSmartReview: widget.isSmartReview,
      unitIndex: resolvedUnitIndex,
      xpReward: xp,
      gemsReward: gems,
      instrumentId: inst,
      rebuild: false,
    );
  }

  /// Initializes and launches a lesson or drill session.
  void startSession({
    required String sessionId,
    required String title,
    required List<Map<String, dynamic>> exercises,
    bool isDailyPitch = false,
    bool isSmartReview = false,
    int? unitIndex,
    int xpReward = 35,
    int gemsReward = 15,
    String? instrumentId,
    bool rebuild = true,
  }) {
    void apply() {
      _sessionId = sessionId;
      _sessionTitle = title;
      _exercises = [for (final e in exercises) deepCopyMap(e)];
      _isDailyPitch = isDailyPitch;
      _isSmartReview = isSmartReview;
      _baseXp = xpReward;
      _baseGems = gemsReward;
      _instrumentId = instrumentId ?? AppState.instance.activeInstrument;
      _unitIndex = (isDailyPitch || isSmartReview)
          ? -1
          : (unitIndex ?? Curriculum.findLessonUnitIndex(sessionId, _instrumentId));
      if (AudioEngine.instance.isAvailable) {
        unawaited(AudioEngine.instance.preparePlayback(
          timbres: [InstrumentRegistry.getModule(_instrumentId).timbre, 'piano'],
          includeClick: true,
        ));
      }
      _quietMode = false;
      _usingFallback = false;
      _showVirtualInstrument = false;
      _exIndex = 0;
      _hearts = LessonSessionScreen.maxHearts;
      _correctCount = 0;
      _attemptsCount = 0;
      _combo = 0;
      _teachShownFor.clear();
      _showingTeachCard = false;
      _missedExercises.clear();
      _missedIdx.clear();
      _inMistakeReview = false;
      _sessionSkills.clear();
      _summaryParams = null;
      _showExercise();
    }

    if (rebuild) {
      setState(apply);
    } else {
      apply();
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static int _i(dynamic v, [int d = 0]) => v is num ? v.toInt() : (int.tryParse('$v') ?? d);
  static double _d(dynamic v, [double d = 0.0]) => v is num ? v.toDouble() : (double.tryParse('$v') ?? d);
  static List<int> _ints(dynamic v) => v is List ? [for (final x in v) if (x is num) x.toInt()] : <int>[];
  static String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();

  static String _fn(int midi, {bool preferFlats = false}) =>
      MusicTheory.midiToFullName(midi, preferFlats: preferFlats);

  static bool _isSlashInversion(String sym) => LessonSessionScreen.formatChordSymbol(sym).contains('/');

  bool _preferFlatsFor(Map<String, dynamic> ex, String inst, [String? keySig, List<int>? scaleNotes]) {
    if (ex['prefer_flats'] is bool) return ex['prefer_flats'] as bool;
    final ks = keySig ?? _s(ex['key_signature'], 'C');
    if (ks.isNotEmpty && ks != 'C') {
      final info = MusicTheory.getKeySignatureInfo(ks);
      if (info['prefer_flats'] == true) return true;
    }
    if (scaleNotes != null && scaleNotes.isNotEmpty) {
      final sid = _s(ex['scale_id']);
      final rootPc = MusicTheory.posMod(scaleNotes.first, 12);
      if (sid == 'minor' && const {0, 2, 5, 7, 10}.contains(rootPc)) return true;
      if (sid == 'major' && const {1, 3, 5, 8, 10}.contains(rootPc)) return true;
    }
    return InstrumentRegistry.getModule(inst).preferFlats;
  }

  int? _tonicMidiFor(Map<String, dynamic> ex) {
    if (ex['tonic_midi'] is num) return _i(ex['tonic_midi']);
    if (ex['home_midi'] is num) return _i(ex['home_midi']);
    return null;
  }

  static int _neededNumFrets(
    String inst,
    List<int> midis, {
    int startFret = 1,
    int minFrets = 4,
  }) {
    final opens = inst == MusicTheory.instrumentUkulele
        ? MusicTheory.ukuleleOpenMidi
        : MusicTheory.guitarOpenMidi;
    var maxEnd = startFret + minFrets - 1;
    for (final m in midis) {
      if (m < 0 || opens.contains(m)) continue;
      int? bestFret;
      for (final o in opens) {
        final f = m - o;
        if (f >= startFret && (bestFret == null || f < bestFret)) {
          bestFret = f;
        }
      }
      if (bestFret != null && bestFret > maxEnd) maxEnd = bestFret;
    }
    return (maxEnd - startFret + 1).clamp(3, 12);
  }

  bool _isKeyboardInst(String id) =>
      id == MusicTheory.instrumentPiano || id == MusicTheory.instrumentTheory;

  bool _pianoMicRequested() =>
      AppState.instance.practiceInputMode == AppState.practiceModeMic || _hideCues;

  static double _stepHold(double cur, bool matched) =>
      matched ? cur + 0.05 : math.max(0.0, cur - 0.015);

  static (int, int) _chordPianoRange(List<int> notes) {
    final lo = notes.isEmpty ? 60 : notes.reduce(math.min);
    final hi = notes.isEmpty ? 72 : notes.reduce(math.max);
    final ps = math.min(60, lo - lo % 12);
    return (ps, math.max(ps + 16, hi + 2));
  }

  bool _shouldColorStaff(Map<String, dynamic> ex) {
    if (ex['force_black_ink'] == true) return false;
    return AppState.instance.shouldUseColorNotes;
  }

  bool get _hideCues => AppState.instance.hideVisualCues;
  int get _cueStage => AppState.instance.cueStage;
  bool get _guided => _cueStage == AppState.cueStageGuided;
  bool get _isVoice =>
      MusicTheory.getNotationMode(_instrumentId) == MusicTheory.notationPitchBarOnly;
  bool get _effectiveShowFingering => _showFingeringGuide || isPreviewingFingering;

  bool _isAcousticMicFirst(String inst) {
    if (inst == MusicTheory.instrumentVoice ||
        inst == MusicTheory.instrumentOtamatone) {
      return false;
    }
    return InstrumentRegistry.getModule(inst).usesMicByDefault;
  }

  bool _shouldCollapseVirtualByDefault(String inst) {
    if (inst == MusicTheory.instrumentVoice) return false;
    if (_isAcousticMicFirst(inst)) return true;
    return AppState.instance.practiceInputMode != AppState.practiceModeTouch;
  }

  bool _isVirtualInstrumentVisible(String inst) {
    if (_hideCues) return false;
    if (!_shouldCollapseVirtualByDefault(inst)) return true;
    return _showVirtualInstrument;
  }

  bool _isBlindOrNonFingeringExercise(Map<String, dynamic> ex) {
    final type = _s(ex['type'], 'multiple_choice');
    if (const {
      'multiple_choice',
      'echo_play',
      'rhythm_tap',
      'compose_melody',
    }.contains(type)) {
      return true;
    }
    if (type == 'piano_find' && ex['ear_only'] == true) return true;
    return false;
  }

  bool _defaultShowFingeringFor(Map<String, dynamic> ex) {
    if (_hideCues || _cueStage == AppState.cueStageBridge) return false;
    final exInst = _s(ex['instrument_id'], _instrumentId);
    if (_isVoice ||
        MusicTheory.getNotationMode(exInst) == MusicTheory.notationPitchBarOnly) {
      return false;
    }
    if (_isBlindOrNonFingeringExercise(ex)) return false;
    if (_isDailyPitch || _isSmartReview) return false;
    if (FingeringGuide.isEarlyUnit(_unitIndex)) {
      return ex['show_guide'] != false;
    }
    if (_unitIndex >= 2) {
      return false;
    }
    // Ad-hoc exercises (_unitIndex == -1, e.g. unit tests without curriculum lesson ID):
    if (ex['force_black_ink'] == true || ex['show_guide'] == false) return false;
    return true;
  }

  bool _canToggleFingeringGuide(Map<String, dynamic> ex) {
    if (_hideCues || _isVoice) return false;
    final exInst = _s(ex['instrument_id'], _instrumentId);
    if (MusicTheory.getNotationMode(exInst) == MusicTheory.notationPitchBarOnly) {
      return false;
    }
    if (_isBlindOrNonFingeringExercise(ex)) return false;
    return const {
      'staff_play_phrase',
      'piano_find',
      'piano_chord_build',
      'guitar_string_find',
      'ukulele_string_find',
      'guitar_chord_build',
      'ukulele_chord_build',
      'chord_progression',
      'scale_play',
      'bowed_play_along',
      'wind_brass_play',
      'mic_pitch_match',
      'mic_melody_sing',
    }.contains(_s(ex['type']));
  }

  Map<int, Object> _pianoFingerHintsForNotes(
    List<int> notes,
    Map<String, dynamic> ex,
    String inst,
  ) {
    final scaleHints = LessonSessionScreen.fingerHintsForScale(notes);
    if (scaleHints.isNotEmpty) return scaleHints;
    final pf = _preferFlatsFor(ex, inst, null, notes);
    final specs = FingeringGuide.resolveSequence(notes, inst, preferFlats: pf);
    return {
      for (final s in specs)
        if (s.pianoFinger != null) s.midi: '${s.pianoFinger}',
    };
  }

  void _toggleFingeringGuide() {
    setState(() {
      _showFingeringGuide = !_showFingeringGuide;
      _syncGuideDependentExerciseState();
    });
    AudioEngine.instance.playSfx('tap');
  }

  void _syncGuideDependentExerciseState() {
    if (_exIndex >= _exercises.length) return;
    final ex = _exercises[_exIndex];
    final type = _s(ex['type']);
    final show = _showFingeringGuide;
    switch (type) {
      case 'piano_find':
        final earOnly = ex['ear_only'] == true;
        _pianoGuides = (!earOnly && show) ? [_i(ex['target_midi'], 60)] : [];
      case 'piano_chord_build':
        final targets = _ints(ex['target_midis']);
        _chordShowSlotNames = show;
        _pianoGuides = show ? List.of(targets) : [];
        _fingerHints = show ? LessonSessionScreen.fingerHintsForChord(targets) : const {};
      case 'guitar_chord_build':
      case 'ukulele_chord_build':
        _chordShowSlotNames = show;
      case 'chord_progression':
        final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
        _chordShowSlotNames = show;
        if (_isKeyboardInst(inst) && _comboStep < _comboChords.length) {
          final t = _pianoChordMidis(_comboChords[_comboStep]);
          _pianoGuides = show ? List.of(t) : [];
          _fingerHints = show ? LessonSessionScreen.fingerHintsForChord(t) : const {};
        }
      case 'scale_play':
        final inst = _s(ex['instrument_id'], _instrumentId);
        final cur = _scaleStep < _scaleNotes.length
            ? _scaleNotes[_scaleStep]
            : (_scaleNotes.isNotEmpty ? _scaleNotes.last : -1);
        _pianoGuides = (show && cur >= 0) ? [cur] : [];
        if (_isKeyboardInst(inst)) {
          _fingerHints = show ? _pianoFingerHintsForNotes(_scaleNotes, ex, inst) : const {};
        }
      case 'staff_play_phrase':
        if (_isKeyboardInst(_phraseInst)) {
          _fingerHints = show ? _pianoFingerHintsForNotes(_phraseNotes, ex, _phraseInst) : const {};
        }
    }
  }

  bool _exerciseUsesMic(String type) {
    if (type == 'staff_play_phrase') {
      return !_isKeyboardInst(_phraseInst) || _pianoMicRequested();
    }
    if (type == 'echo_play') {
      return !_isKeyboardInst(_echoInst) || _pianoMicRequested();
    }
    return type == 'mic_pitch_match' ||
        type == 'mic_melody_sing' ||
        type == 'mic_vocal_glide' ||
        type == 'bowed_play_along' ||
        type == 'wind_brass_play' ||
        _chordMicActive ||
        _srMicTarget >= 0;
  }

  void _setQuietMode(bool enabled, {bool rebuild = true}) {
    void apply() {
      _quietMode = enabled;
      _usingFallback = enabled;
      _tone.reset();
      if (enabled) {
        _stopMic();
      } else if (!_answered && _exerciseUsesMic(_currentType)) {
        _startMic();
      }
    }

    if (rebuild && mounted) {
      setState(apply);
    } else {
      apply();
    }
  }

  void _startMic([String? inst]) {
    if (_quietMode || _usingFallback) return;
    unawaited(MicPitchEngine.instance.startListening(instrumentId: inst ?? _instrumentId));
  }

  /// Stops any playing prompt demo, clears self-listening suppression, and
  /// ensures the live microphone is actively listening right now.
  void _skipPromptAndListenNow([String? inst]) {
    _cancelAudioPrep(notify: false);
    _cancelPreviewHighlight();
    AudioEngine.instance.stopAll(notify: false);
    _micIgnoreUntilMs = 0;
    _anchorMuteUntilMs = 0;
    MicPitchEngine.instance.clearSuppression();
    if (_quietMode || _usingFallback) {
      _setQuietMode(false, rebuild: false);
    }
    unawaited(MicPitchEngine.instance.startListening(instrumentId: inst ?? _instrumentId));
    if (mounted) setState(() {});
  }

  void _stopMic() => teardownLiveAudio(stopMic: true);

  void _showHint(String txt) {
    _hintText = txt;
    _hintVisible = true;
  }

  // ---------------------------------------------------------------------------
  // Exercise flow
  // ---------------------------------------------------------------------------

  void _resetExerciseState() {
    _cancelTimers();
    _audioPrepToken++;
    AudioEngine.instance.stopAll(notify: false);
    _exToken++;
    _preparingPromptAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _answered = false;
    _feedbackVisible = false;
    _hintVisible = false;
    _mcqPicked = -1;
    _highlightString = -1;
    _pianoSelected = [];
    _pianoGuides = [];
    _hlCorrect = [];
    _hlWrong = [];
    _fingerHints = const {};
    _hasChordSlots = false;
    _chordSlotsClear = false;
    _chordShowSlotNames = true;
    _chordTargetPcs = [];
    _chordTargetMidis = [];
    _chordLockedPcs.clear();
    _chordAutoPending = false;
    _chordMicActive = false;
    _chordMicHoldPc = -1;
    _chordMicHold = 0.0;
    _comboChords = [];
    _comboStep = 0;
    _comboFrets = null;
    _comboMetroOn = false;
    _scaleNotes = [];
    _scaleStep = 0;
    _phraseActive = false;
    _phraseNotes = [];
    _phraseDurs = [];
    _phraseStep = 0;
    _phraseMicHold = 0.0;
    _phraseStatus = '';
    _phraseBeatRunning = false;
    _phraseTimingHits = 0;
    _phraseTimingTotal = 0;
    _laneOffset = 0;
    _bowedActive = false;
    _bowedMetroRunning = false;
    _wbActive = false;
    _diziOverblow = false;
    _echoActive = false;
    _echoNotes = [];
    _echoStep = 0;
    _echoMistakes = 0;
    _echoFirstShown = false;
    _echoRevealed = false;
    _usingFallback = _quietMode;
    _fallbackStep = 0;
    _micTargets = [];
    _glideTargets = [];
    _srMicTarget = -1;
    _srMicHold = 0.0;
    _srKind = '';
    _liveMidiF = -1.0;
    _liveDetected = false;
    _keyAnchorRoot = -1;
    _micIgnoreUntilMs = 0;
    _hasMeter = false;
    _hasLane = false;
    _hasTone = false;
    _lane
      ..blindMode = false
      ..revealedFirst = false
      ..tonicMidi = null;
    _meter
      ..hideTargetName = false
      ..tonicMidi = null
      ..preferFlats = false;
    _tone.reset();
    _composeSteps = List<int>.filled(8, -1);
    _fretKey = GlobalKey<FrettedBoardState>();
    _windKey = GlobalKey<WindFingeringWidgetState>();
    _trumpetKey = GlobalKey<TrumpetValveWidgetState>();
    _rhythmKey = GlobalKey<RhythmPadWidgetState>();
  }

  void _showExercise() {
    _stopMic();
    _resetExerciseState();

    if (_exIndex >= _exercises.length) {
      if (!_inMistakeReview && _missedExercises.isNotEmpty) {
        _inMistakeReview = true;
        _exercises.addAll(_missedExercises);
        _missedExercises.clear();
      } else {
        _finishSession();
        return;
      }
    }

    final ex = _exercises[_exIndex];
    final tc = ex['teach_card'];
    if (tc is Map && tc.isNotEmpty && !_teachShownFor.contains(_exIndex)) {
      _teachShownFor.add(_exIndex);
      _showingTeachCard = true;
      _mood = 'happy';
      return;
    }
    _showingTeachCard = false;

    final type = _s(ex['type'], 'multiple_choice');
    _showFingeringGuide = _defaultShowFingeringFor(ex);
    _hintText = 'Teacher Tip: ${_s(ex['hint'], 'Listen carefully and have fun!')}';
    _mood = (type.startsWith('mic_') || type == 'bowed_play_along' || type == 'wind_brass_play')
        ? 'singing'
        : 'thinking';
    if (_isKeyAnchorExercise(type)) _keyAnchorRoot = _keyAnchorRootFor(ex, type);

    switch (type) {
      case 'staff_play_phrase':
        _mountStaffPlayPhrase(ex);
      case 'piano_find':
        _mountPianoFind(ex);
      case 'piano_chord_build':
        _mountPianoChordBuild(ex);
      case 'guitar_string_find':
      case 'ukulele_string_find':
        _mountStringFind(ex, type == 'guitar_string_find' ? 'guitar' : 'ukulele');
      case 'guitar_chord_build':
      case 'ukulele_chord_build':
        _mountFrettedChordBuild(ex, type == 'guitar_chord_build' ? 'guitar' : 'ukulele');
      case 'chord_progression':
        _mountChordProgression(ex);
      case 'scale_play':
        _mountScalePlay(ex);
      case 'bowed_play_along':
        _mountBowedPlayAlong(ex);
      case 'wind_brass_play':
        _mountWindBrass(ex);
      case 'mic_pitch_match':
        _mountMicPitch(ex, false);
      case 'mic_melody_sing':
        _mountMicPitch(ex, true);
      case 'mic_vocal_glide':
        _mountVocalGlide(ex);
      case 'echo_play':
        _mountEchoPlay(ex);
      default:
        break;
    }

    if (_hasAudio(ex, type) && type != 'bowed_play_along' && type != 'staff_play_phrase') {
      final token = _exToken;
      _later(const Duration(milliseconds: 220), () {
        if (token == _exToken && !_answered && !_showingTeachCard && _summaryParams == null) {
          _playPromptAudio();
        }
      });
    }
  }

  bool _hasAudio(Map<String, dynamic> ex, String type) =>
      ex.containsKey('audio_note') ||
      ex.containsKey('audio_melody') ||
      ex.containsKey('audio_chord') ||
      ex.containsKey('audio_guitar_chord') ||
      ex.containsKey('audio_ukulele_chord') ||
      const {
        'piano_find', 'piano_chord_build', 'guitar_string_find', 'ukulele_string_find',
        'guitar_chord_build', 'ukulele_chord_build', 'mic_pitch_match',
        'mic_melody_sing', 'mic_vocal_glide', 'bowed_play_along', 'wind_brass_play', 'chord_progression',
        'scale_play', 'staff_play_phrase', 'echo_play',
      }.contains(type);

  static const Set<String> _hearPieceTypes = {
    'staff_play_phrase',
    'bowed_play_along',
    'wind_brass_play',
    'scale_play',
    'chord_progression',
    'mic_melody_sing',
    'mic_vocal_glide',
  };

  static const Set<String> _sightReadToggleTypes = {
    'piano_find', 'piano_chord_build', 'guitar_chord_build', 'ukulele_chord_build', 'chord_progression',
    'scale_play', 'bowed_play_along', 'wind_brass_play', 'staff_play_phrase',
  };

  /// Dismisses the Teach-First card and reveals the interactive exercise.
  void dismissTeachCard() {
    if (!_showingTeachCard) return;
    setState(() {
      _showingTeachCard = false;
      AudioEngine.instance.stopAll(notify: false);
      _teachShownFor.add(_exIndex);
      _showExercise();
    });
  }

  void _exitSession() {
    _audioPrepToken++;
    _preparingPromptAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _cancelTimers();
    _ticker?.cancel();
    _ticker = null;
    _exToken++;
    teardownLiveAudio(stopMic: true, stopAudio: true);
    widget.onExit?.call();
  }

  void _onContinue() {
    setState(() {
      _exIndex++;
      _showExercise();
    });
  }

  /// Grades the active exercise, records SRS/mastery, re-queues misses, and shows feedback.
  void handleAnswer(bool isCorrect, String detail) {
    if (_answered && _feedbackVisible) return;
    _cancelAudioPrep(notify: false);
    _cancelPreviewHighlight();
    AudioEngine.instance.stopTrack();
    _answered = true;
    _attemptsCount++;
    _phraseActive = false;
    _bowedActive = false;
    _bowedMetroRunning = false;
    _wbActive = false;
    _comboMetroOn = false;
    _chordMicActive = false;
    _echoActive = false;
    _phraseBeatRunning = false;
    _tone.reset();
    _stopMic();

    if (_exIndex < _exercises.length) {
      final cur = _exercises[_exIndex];
      _recordSkillConcepts(cur, isCorrect);
      if (_s(cur['type']) != 'staff_play_phrase') {
        if (cur['target_midi'] is num) {
          AppState.instance.recordNoteAttempt(_i(cur['target_midi']), isCorrect, instrumentId: _instrumentId);
        } else if (cur['audio_note'] is num) {
          AppState.instance.recordNoteAttempt(_i(cur['audio_note']), isCorrect, instrumentId: _instrumentId);
        } else if (cur['staff_midis'] is List && (cur['staff_midis'] as List).length == 1) {
          AppState.instance
              .recordNoteAttempt(_ints(cur['staff_midis']).first, isCorrect, instrumentId: _instrumentId);
        }
      }
      if (!isCorrect && !_inMistakeReview && !_missedIdx.contains(_exIndex)) {
        _missedIdx.add(_exIndex);
        final copy = deepCopyMap(cur)..remove('teach_card');
        _missedExercises.add(copy);
      }
    }

    if (isCorrect) {
      _correctCount++;
      _combo++;
      AudioEngine.instance.playSfx('correct');
      _mood = _combo >= 3 ? 'excited' : 'happy';
      _feedbackTitle = _combo >= 2 ? 'AWESOME! +$_combo Combo!' : 'GREAT JOB!';
    } else {
      _combo = 0;
      _hearts = math.max(0, _hearts - 1);
      AudioEngine.instance.playSfx('wrong');
      _mood = 'oops';
      _feedbackTitle = 'Nice Try! Teacher Feedback:';
    }
    _feedbackCorrect = isCorrect;
    _feedbackDetail = detail;
    _feedbackVisible = true;
    if (_hearts == 0) {
      _hearts = 2;
      _feedbackDetail = '$detail  (Pip shared 2 bonus hearts so you can finish strong!)';
    }
    if (mounted) setState(() {});
  }

  void _finishSession() {
    _stopMic();
    AudioEngine.instance.playSfx('fanfare');
    final accuracy = _correctCount / math.max(1, _attemptsCount);
    final bonus = accuracy >= 0.999 ? 15 : 0;
    final totalXp = _baseXp + bonus;
    final outcome = AppState.instance.recordSessionComplete(
      sessionId: _sessionId,
      isDailyPitch: _isDailyPitch,
      accuracy: accuracy,
      xpEarned: totalXp,
      gemsEarned: _baseGems,
      instrumentUsed: _instrumentId,
    );
    _summaryParams = {
      'outcome': outcome,
      'accuracy': accuracy,
      'total_xp': totalXp,
      'base_gems': _baseGems,
      'session_title': _sessionTitle,
      'session_id': _sessionId,
      'instrument_id': _instrumentId,
      'is_daily_pitch': _isDailyPitch,
      'session_skills': sessionSkills,
    };
  }

  void _onSummaryNextLesson(Map<String, dynamic> next) {
    if (widget.onNextLesson != null) {
      widget.onNextLesson!(next);
      return;
    }
    final exs = ExerciseGenerator.generateForLesson(next, _instrumentId, AppState.instance.vocalRangeId);
    startSession(
      sessionId: _s(next['id']),
      title: _s(next['title'], 'Lesson'),
      exercises: exs,
      isDailyPitch: false,
      unitIndex: next['unit_idx'] is num ? (next['unit_idx'] as num).toInt() : null,
      xpReward: _i(next['xp'], 35),
      gemsReward: _i(next['gems'], 15),
      instrumentId: _instrumentId,
    );
  }

  // ---------------------------------------------------------------------------
  // Prompt audio & Key Anchor (Full-Track Pre-Caching + Progress Banner)
  // ---------------------------------------------------------------------------

  bool _preparingPromptAudio = false;
  int _audioPrepToken = 0;
  String _audioLoadLabel = 'Preparing audio…';
  double? _audioLoadProgress;
  String _audioLoadDetail = '';

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _preparingPromptAudio;
    _preparingPromptAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    AudioEngine.instance.stopTrack();
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  static void _addChordTrackEvents(
    List<AudioTrackEvent> events,
    List<int> midis, {
    required double startSec,
    required double durationSec,
    required String timbre,
    double strumStep = 0.0,
    double volume = 0.72,
  }) {
    if (midis.isEmpty) return;
    final vel = volume / math.max(1.0, math.sqrt(midis.length) * 0.65);
    for (var j = 0; j < midis.length; j++) {
      final m = midis[j];
      if (m >= 21 && m <= 108) {
        events.add(AudioTrackEvent(
          startSec: startSec + j * strumStep,
          durationSec: durationSec,
          midi: m,
          timbre: timbre,
          volume: vel,
        ));
      }
    }
  }

  static void _addMelodyTrackEvents(
    List<AudioTrackEvent> events,
    List<int> midis, {
    required double stepSec,
    required String timbre,
    required double noteDuration,
    double startSec = 0.0,
    double volume = 0.85,
  }) {
    for (var i = 0; i < midis.length; i++) {
      final m = midis[i];
      if (m >= 21 && m <= 108) {
        events.add(AudioTrackEvent(
          startSec: startSec + i * stepSec,
          durationSec: noteDuration,
          midi: m,
          timbre: timbre,
          volume: volume,
        ));
      }
    }
  }

  void _addNamedChordTrackEvents(
    List<AudioTrackEvent> events,
    String sym,
    String instOrTimbre, {
    double delaySec = 0.0,
    double duration = 1.05,
  }) {
    List<int> midis;
    String chordTimbre;
    double strumStep;
    if (instOrTimbre == 'guitar') {
      midis = MusicTheory.guitarChordMidis(sym);
      if (midis.isEmpty && sym.trim().isNotEmpty) midis = MusicTheory.chordSymbolToMidis(sym, 3);
      chordTimbre = 'guitar';
      strumStep = 0.026;
    } else if (instOrTimbre == 'ukulele') {
      midis = MusicTheory.ukuleleChordMidis(sym);
      if (midis.isEmpty && sym.trim().isNotEmpty) midis = MusicTheory.chordSymbolToMidis(sym, 4);
      chordTimbre = 'ukulele';
      strumStep = 0.022;
    } else {
      midis = _pianoChordMidis(sym);
      if (midis.isEmpty && sym.trim().isNotEmpty) midis = MusicTheory.chordSymbolToMidis(sym, 4);
      chordTimbre = 'piano';
      strumStep = 0.03;
    }
    _addChordTrackEvents(
      events,
      midis,
      startSec: delaySec,
      durationSec: duration,
      timbre: chordTimbre,
      strumStep: strumStep,
    );
  }

  ({
    AudioTrackSpec spec,
    Set<String> timbres,
    List<({double delaySec, int idx, int midi, String chord})> previewSteps,
    double previewEndSec,
  }) _buildPromptTrackPlan(
    Map<String, dynamic> ex,
    String timbre, {
    required bool highlightFingering,
  }) {
    final type = _s(ex['type']);
    final events = <AudioTrackEvent>[];
    final steps = <({double delaySec, int idx, int midi, String chord})>[];
    var previewEndSec = 0.0;

    if (type == 'staff_play_phrase') {
      var tSec = 0.0;
      const beatSec = 0.48;
      for (var i = 0; i < _phraseNotes.length; i++) {
        final m = _phraseNotes[i];
        final dBeats = (i < _phraseDurs.length && _phraseDurs[i] > 0) ? _phraseDurs[i] : 1.0;
        final stepSec = dBeats * beatSec;
        if (m >= 21 && m <= 108) {
          events.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: math.max(0.18, stepSec * 0.9),
            midi: m,
            timbre: timbre,
            volume: 0.85,
          ));
          if (highlightFingering) {
            steps.add((delaySec: tSec, idx: i, midi: m, chord: ''));
          }
        }
        tSec += stepSec;
      }
      previewEndSec = tSec + 0.15;
    } else if (ex['audio_note'] is num) {
      final m = _i(ex['audio_note']);
      if (m >= 21 && m <= 108) {
        events.add(AudioTrackEvent(startSec: 0.0, durationSec: 1.0, midi: m, timbre: timbre, volume: 0.85));
      }
    } else if (ex['audio_melody'] is List) {
      _addMelodyTrackEvents(events, _ints(ex['audio_melody']), stepSec: 0.55, timbre: timbre, noteDuration: 0.5);
    } else if (ex['audio_chord'] is List) {
      _addChordTrackEvents(events, _ints(ex['audio_chord']),
          startSec: 0.0, durationSec: 1.5, timbre: timbre, strumStep: 0.03);
    } else if (ex['audio_guitar_chord'] != null) {
      _addNamedChordTrackEvents(events, _s(ex['audio_guitar_chord']), 'guitar', duration: 1.8);
    } else if (ex['audio_ukulele_chord'] != null) {
      _addNamedChordTrackEvents(events, _s(ex['audio_ukulele_chord']), 'ukulele', duration: 1.5);
    } else {
      switch (type) {
        case 'piano_find':
          final m = _i(ex['target_midi'], 60);
          if (m >= 21 && m <= 108) {
            events.add(AudioTrackEvent(startSec: 0.0, durationSec: 1.0, midi: m, timbre: 'piano', volume: 0.85));
          }
        case 'piano_chord_build':
          _addChordTrackEvents(events, _ints(ex['target_midis']),
              startSec: 0.0, durationSec: 1.4, timbre: 'piano', strumStep: 0.03);
        case 'guitar_string_find':
          final sIdx = _i(ex['target_string']).clamp(0, MusicTheory.guitarOpenMidi.length - 1);
          events.add(AudioTrackEvent(
            startSec: 0.0,
            durationSec: 1.2,
            midi: MusicTheory.guitarOpenMidi[sIdx],
            timbre: 'guitar',
            volume: 0.85,
          ));
        case 'ukulele_string_find':
          final sIdx = _i(ex['target_string']).clamp(0, MusicTheory.ukuleleOpenMidi.length - 1);
          events.add(AudioTrackEvent(
            startSec: 0.0,
            durationSec: 1.2,
            midi: MusicTheory.ukuleleOpenMidi[sIdx],
            timbre: 'ukulele',
            volume: 0.85,
          ));
        case 'guitar_chord_build':
          _addNamedChordTrackEvents(events, _s(ex['chord_symbol']), 'guitar', duration: 1.8);
        case 'ukulele_chord_build':
          _addNamedChordTrackEvents(events, _s(ex['chord_symbol']), 'ukulele', duration: 1.5);
        case 'chord_progression':
          final inst = _s(ex['instrument_id'], timbre);
          final chordInst = (inst == 'guitar' || timbre == 'guitar')
              ? 'guitar'
              : ((inst == 'ukulele' || timbre == 'ukulele') ? 'ukulele' : 'piano');
          if (_comboStep > 0 && _comboStep < _comboChords.length) {
            final sym = _comboChords[_comboStep];
            _addNamedChordTrackEvents(events, sym, chordInst, duration: 1.45);
            if (highlightFingering) {
              steps.add((delaySec: 0.0, idx: _comboStep, midi: -1, chord: sym));
              previewEndSec = 1.45;
            }
          } else {
            for (var i = 0; i < _comboChords.length; i++) {
              final delay = i * 1.1;
              _addNamedChordTrackEvents(events, _comboChords[i], chordInst, delaySec: delay, duration: 1.05);
              if (highlightFingering) {
                steps.add((delaySec: delay, idx: i, midi: -1, chord: _comboChords[i]));
              }
            }
            previewEndSec = _comboChords.length * 1.1 + 0.15;
          }
        case 'scale_play':
          final notes = _scaleNotes.isNotEmpty ? _scaleNotes : _ints(ex['target_midis']);
          _addMelodyTrackEvents(events, notes, stepSec: 0.34, timbre: timbre, noteDuration: 0.32);
          if (highlightFingering && notes.isNotEmpty) {
            for (var i = 0; i < notes.length; i++) {
              steps.add((delaySec: i * 0.34, idx: i, midi: notes[i], chord: ''));
            }
            previewEndSec = notes.length * 0.34 + 0.15;
          }
        case 'bowed_play_along':
          final notes = _bowedNotes.isNotEmpty ? _bowedNotes : _ints(ex['target_midis']);
          _addMelodyTrackEvents(events, notes, stepSec: 0.48, timbre: timbre, noteDuration: 0.44);
          if (highlightFingering && notes.isNotEmpty) {
            for (var i = 0; i < notes.length; i++) {
              steps.add((delaySec: i * 0.48, idx: i, midi: notes[i], chord: ''));
            }
            previewEndSec = notes.length * 0.48 + 0.15;
          }
        case 'wind_brass_play':
          final notes = _wbNotes.isNotEmpty ? _wbNotes : _ints(ex['target_midis']);
          _addMelodyTrackEvents(events, notes, stepSec: 0.48, timbre: timbre, noteDuration: 0.44);
          if (highlightFingering && notes.isNotEmpty) {
            for (var i = 0; i < notes.length; i++) {
              steps.add((delaySec: i * 0.48, idx: i, midi: notes[i], chord: ''));
            }
            previewEndSec = notes.length * 0.48 + 0.15;
          }
        case 'mic_pitch_match':
          final tm = _i(ex['target_midi'], 60);
          if (tm >= 21 && tm <= 108) {
            events.add(AudioTrackEvent(startSec: 0.0, durationSec: 1.15, midi: tm, timbre: timbre, volume: 0.85));
          }
          if (highlightFingering) {
            steps.add((delaySec: 0.0, idx: 0, midi: tm, chord: ''));
            previewEndSec = 1.15;
          }
        case 'mic_melody_sing':
          final notes = _ints(ex['target_midis']);
          _addMelodyTrackEvents(events, notes, stepSec: 0.58, timbre: timbre, noteDuration: 0.52);
          if (highlightFingering && notes.isNotEmpty) {
            for (var i = 0; i < notes.length; i++) {
              steps.add((delaySec: i * 0.58, idx: i, midi: notes[i], chord: ''));
            }
            previewEndSec = notes.length * 0.58 + 0.15;
          }
        case 'mic_vocal_glide':
          final gs = _i(ex['start_midi'], 60);
          _addMelodyTrackEvents(
            events,
            [gs, _i(ex['peak_midi'], gs + 7), _i(ex['end_midi'], gs)],
            stepSec: 0.52,
            timbre: 'voice',
            noteDuration: 0.48,
          );
        case 'echo_play':
          _addMelodyTrackEvents(events, _echoNotes, stepSec: 0.55, timbre: timbre, noteDuration: 0.5);
      }
    }

    var totalDur = 0.4;
    final usedTimbres = <String>{InstrumentRegistry.getModule(_instrumentId).timbre};
    for (final ev in events) {
      usedTimbres.add(ev.timbre);
      totalDur = math.max(totalDur, ev.startSec + ev.durationSec + 0.12);
    }
    final spec = AudioTrackSpec(
      events: events,
      durationSec: totalDur,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
    return (spec: spec, timbres: usedTimbres, previewSteps: steps, previewEndSec: previewEndSec);
  }

  void _playPromptAudio({bool highlightFingering = false}) {
    if (_exIndex >= _exercises.length) return;
    final ex = _exercises[_exIndex];
    final rawTimbre = _s(ex['timbre']).trim();
    final timbre = rawTimbre.isNotEmpty ? rawTimbre : InstrumentRegistry.getModule(_instrumentId).timbre;
    final plan = _buildPromptTrackPlan(ex, timbre, highlightFingering: highlightFingering);
    if (plan.spec.events.isEmpty) return;

    final engine = AudioEngine.instance;
    if (engine.isTrackPrepared(plan.spec)) {
      _cancelAudioPrep(notify: false);
      _firePreparedPromptTrack(ex, plan, highlightFingering: highlightFingering);
      return;
    }

    final exToken = _exToken;
    final prepToken = ++_audioPrepToken;
    _cancelPreviewHighlight(rebuild: false);
    engine.stopTrack();
    final type = _s(ex['type']);
    final label = _hearPieceTypes.contains(type) ? 'Caching piece audio…' : 'Preparing audio…';
    if (mounted) {
      setState(() {
        _preparingPromptAudio = true;
        _audioLoadLabel = label;
        _audioLoadProgress = null;
        _audioLoadDetail = '';
      });
    }
    unawaited(_prepareAndFirePromptTrack(
      ex: ex,
      plan: plan,
      exToken: exToken,
      prepToken: prepToken,
      highlightFingering: highlightFingering,
    ));
  }

  Future<void> _prepareAndFirePromptTrack({
    required Map<String, dynamic> ex,
    required ({
      AudioTrackSpec spec,
      Set<String> timbres,
      List<({double delaySec, int idx, int midi, String chord})> previewSteps,
      double previewEndSec,
    }) plan,
    required int exToken,
    required int prepToken,
    required bool highlightFingering,
  }) async {
    final ok = await AudioEngine.instance.prepareTrack(
      plan.spec,
      interactiveTimbres: plan.timbres,
      onProgress: (p, stage) {
        if (!mounted || exToken != _exToken || prepToken != _audioPrepToken) return;
        safeSetState(this, () {
          _audioLoadProgress = p;
          _audioLoadDetail = stage;
        });
      },
      isCancelled: () => !mounted || exToken != _exToken || prepToken != _audioPrepToken,
    );
    if (!mounted || exToken != _exToken || prepToken != _audioPrepToken) return;
    setState(() {
      _preparingPromptAudio = false;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    if (!ok || _answered || _showingTeachCard || _summaryParams != null) return;
    _firePreparedPromptTrack(ex, plan, highlightFingering: highlightFingering);
  }

  void _firePreparedPromptTrack(
    Map<String, dynamic> ex,
    ({
      AudioTrackSpec spec,
      Set<String> timbres,
      List<({double delaySec, int idx, int midi, String chord})> previewSteps,
      double previewEndSec,
    }) plan, {
    required bool highlightFingering,
  }) {
    final type = _s(ex['type']);
    _cancelPreviewHighlight();
    _gateMicForPromptAudio(ex, type);
    unawaited(AudioEngine.instance.playPreparedTrack(plan.spec));
    if (highlightFingering && plan.previewSteps.isNotEmpty) {
      _schedulePreviewSteps(plan.previewSteps, plan.previewEndSec);
    }
  }

  /// While the prompt sounds through the speakers, ignore mic frames (no self-hearing).
  void _gateMicForPromptAudio(Map<String, dynamic> ex, String type) {
    var dur = 1.7;
    if (type == 'staff_play_phrase') {
      final totalBeats = _phraseDurs.isEmpty
          ? math.max(1, _phraseNotes.length).toDouble()
          : _phraseDurs.fold<double>(0.0, (a, b) => a + (b > 0 ? b : 1.0));
      dur = totalBeats * 0.48 + 0.65;
    } else if (type == 'wind_brass_play' || type == 'bowed_play_along') {
      dur = math.max(1, _ints(ex['target_midis']).length) * 0.48 + 0.65;
    } else if (type == 'mic_melody_sing') {
      dur = math.max(1, _ints(ex['target_midis']).length) * 0.58 + 0.65;
    } else if (type == 'mic_vocal_glide') {
      dur = 2.2;
    } else if (type == 'chord_progression') {
      final count = _comboStep > 0 ? 1 : math.max(1, _comboChords.length);
      dur = count * 1.1 + 0.6;
    } else if (type == 'scale_play') {
      dur = math.max(1, _ints(ex['target_midis']).length) * 0.34 + 0.65;
    } else if (type == 'echo_play') {
      final melody = ex['audio_melody'] is List ? _ints(ex['audio_melody']) : _echoNotes;
      dur = math.max(1, melody.length) * 0.55 + 0.6;
    } else if (ex['audio_melody'] is List) {
      dur = (ex['audio_melody'] as List).length * 0.55 + 0.6;
    } else if (type == 'guitar_chord_build' ||
        type == 'ukulele_chord_build' ||
        ex.containsKey('audio_guitar_chord') ||
        ex.containsKey('audio_ukulele_chord')) {
      dur = 2.0;
    }
    final ms = (dur * 1000).round();
    _micIgnoreUntilMs = math.max(_micIgnoreUntilMs, _nowMs + ms);
    MicPitchEngine.instance.suppressForMs(ms);
    if (mounted) setState(() {});
  }

  bool _isKeyAnchorExercise(String type) =>
      _instrumentId == MusicTheory.instrumentVoice &&
      const {'mic_pitch_match', 'mic_melody_sing', 'mic_vocal_glide', 'echo_play'}.contains(type);

  int _keyAnchorRootFor(Map<String, dynamic> ex, String type) {
    if (ex['tonic_midi'] is num) return _i(ex['tonic_midi']);
    if (ex['home_midi'] is num) return _i(ex['home_midi']);
    if (type == 'mic_vocal_glide') return _i(ex['start_midi'], 60);
    if (ex['target_midi'] is num) return _i(ex['target_midi']);
    final tm = _ints(ex['target_midis']);
    if (tm.isNotEmpty) return tm.reduce(math.min);
    return 60;
  }

  /// Plays the Do–Mi–Sol–Do tonal cadence (mic is muted while it sounds),
  /// pre-rendering & caching the track first if needed.
  void playKeyAnchor() {
    if (_keyAnchorRoot < 0 || _answered) return;
    final notes = VocalCoachAnalyzer.buildKeyAnchorNotes(_keyAnchorRoot);
    final events = <AudioTrackEvent>[];
    _addMelodyTrackEvents(events, notes, stepSec: 0.22, timbre: 'piano', noteDuration: 0.42);
    if (events.isEmpty) return;
    final spec = AudioTrackSpec(
      events: events,
      durationSec: math.max(0.5, (notes.length - 1) * 0.22 + 0.42 + 0.15),
      mixVolumes: AudioEngine.instance.mixLevels,
    );

    void fire() {
      _anchorMuteUntilMs = _nowMs + 1300;
      _micIgnoreUntilMs = math.max(_micIgnoreUntilMs, _anchorMuteUntilMs);
      MicPitchEngine.instance.suppressForMs(1300);
      unawaited(AudioEngine.instance.playPreparedTrack(spec));
      if (mounted) setState(() {});
    }

    if (AudioEngine.instance.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      fire();
      return;
    }

    final exToken = _exToken;
    final prepToken = ++_audioPrepToken;
    AudioEngine.instance.stopTrack();
    if (mounted) {
      setState(() {
        _preparingPromptAudio = true;
        _audioLoadLabel = 'Caching Key Anchor…';
        _audioLoadProgress = null;
        _audioLoadDetail = '';
      });
    }
    unawaited(() async {
      final ok = await AudioEngine.instance.prepareTrack(
        spec,
        interactiveTimbres: const ['piano', 'voice'],
        onProgress: (p, stage) {
          if (!mounted || exToken != _exToken || prepToken != _audioPrepToken) return;
          safeSetState(this, () {
            _audioLoadProgress = p;
            _audioLoadDetail = stage;
          });
        },
        isCancelled: () => !mounted || exToken != _exToken || prepToken != _audioPrepToken,
      );
      if (!mounted || exToken != _exToken || prepToken != _audioPrepToken) return;
      setState(() {
        _preparingPromptAudio = false;
        _audioLoadProgress = null;
        _audioLoadDetail = '';
      });
      if (!ok || _answered || _showingTeachCard || _summaryParams != null) return;
      fire();
    }());
  }

  void _toggleSightReadingCues() {
    final app = AppState.instance;
    app.setCueStage((app.cueStage + 1) % 3);
    setState(() {
      if (!_answered && !_showingTeachCard && _exIndex < _exercises.length) _showExercise();
    });
  }

  // ---------------------------------------------------------------------------
  // SRS skill tracking
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _skillConceptsFor(Map<String, dynamic> ex) {
    final out = <Map<String, dynamic>>[];
    final type = _s(ex['type']);
    final sc = ex['skill_concept'];
    if (sc is Map) {
      final cid = _s(sc['concept_id'] ?? sc['id']).trim();
      if (cid.isNotEmpty) {
        out.add({
          'id': cid,
          'kind': _s(sc['kind'], 'note'),
          'label': _s(sc['label'], cid),
          'meta': sc['meta'] is Map ? Map<String, dynamic>.from(sc['meta'] as Map) : <String, dynamic>{},
        });
        return out;
      }
    }
    if (type == 'chord_progression') {
      for (final rawSym in (ex['chords'] as List? ?? const [])) {
        final sym = '$rawSym';
        final disp = LessonSessionScreen.formatChordSymbol(sym);
        final pid = 'chord_$sym';
        if (!out.any((e) => e['id'] == pid)) {
          out.add({'id': pid, 'kind': 'chord', 'label': '$disp chord', 'meta': {'chord_symbol': sym}});
        }
      }
      return out;
    }
    if (ex['chord_symbol'] != null) {
      final c = _s(ex['chord_symbol']);
      final disp = LessonSessionScreen.formatChordSymbol(c);
      return [
        {'id': 'chord_$c', 'kind': 'chord', 'label': '$disp chord', 'meta': {'chord_symbol': c}}
      ];
    }
    if (ex['rhythm_symbol'] != null) {
      final r = _s(ex['rhythm_symbol']);
      return [
        {'id': 'rhythm_$r', 'kind': 'rhythm', 'label': 'Rhythm: $r', 'meta': {'rhythm_symbol': r}}
      ];
    }
    if (type == 'mic_vocal_glide') {
      final gs = _i(ex['start_midi'], 60);
      return [
        {'id': 'vocal_$gs', 'kind': 'vocal', 'label': 'Siren from ${_fn(gs)}', 'meta': {'midi': gs}}
      ];
    }
    var single = -1;
    if (ex['target_midi'] is num) {
      single = _i(ex['target_midi']);
    } else if (ex['audio_note'] is num) {
      single = _i(ex['audio_note']);
    } else if (_ints(ex['staff_midis']).length == 1) {
      single = _ints(ex['staff_midis']).first;
    }
    if (single >= 0) {
      if (_instrumentId == MusicTheory.instrumentVoice && type.startsWith('mic_')) {
        return [
          {'id': 'vocal_$single', 'kind': 'vocal', 'label': 'Sing ${_fn(single)}', 'meta': {'midi': single}}
        ];
      }
      return [
        {'id': 'note_$single', 'kind': 'note', 'label': _fn(single), 'meta': {'midi': single}}
      ];
    }
    final multi = _ints(ex['target_midis'] ?? ex['notes']);
    if (multi.length == 1) {
      out.add({'id': 'note_${multi[0]}', 'kind': 'note', 'label': _fn(multi[0]), 'meta': {'midi': multi[0]}});
    } else if (multi.length >= 2) {
      final mids = [for (final m in multi.take(4)) if (m >= 0) m];
      if (mids.length >= 2) {
        out.add({
          'id': 'echo_${mids.join('_')}',
          'kind': 'echo',
          'label': 'Echo: ${mids.map(_fn).join(' ')}',
          'meta': {'midis': mids},
        });
      }
    }
    return out;
  }

  void _recordSkillConcepts(Map<String, dynamic> ex, bool correct) {
    for (final sc in _skillConceptsFor(ex)) {
      final id = _s(sc['id']);
      AppState.instance.recordSkillAttempt(id, _s(sc['kind']), _s(sc['label']), correct,
          meta: Map<String, dynamic>.from(sc['meta'] as Map), instrumentId: _instrumentId);
      _trackSessionSkill(id, _s(sc['kind']), _s(sc['label']), correct);
    }
  }

  void _trackSessionSkill(String cid, String kind, String label, bool correct) {
    if (cid.isEmpty) return;
    var strength = 0.5;
    final ip = AppState.instance.getInstrumentProgress(_instrumentId);
    final sm = ip['skill_memory'];
    if (sm is Map && sm[cid] is Map) {
      strength = _d((sm[cid] as Map)['strength'], 0.5).clamp(0.0, 1.0);
    }
    for (final e in _sessionSkills) {
      if (e['concept_id'] == cid) {
        e['correct'] = correct;
        e['strength'] = strength;
        e['attempts'] = _i(e['attempts'], 1) + 1;
        if (correct) e['hits'] = _i(e['hits']) + 1;
        return;
      }
    }
    _sessionSkills.add({
      'concept_id': cid,
      'kind': kind,
      'label': label,
      'correct': correct,
      'strength': strength,
      'attempts': 1,
      'hits': correct ? 1 : 0,
    });
  }

  // ---------------------------------------------------------------------------
  // Mount helpers (state setup per exercise type)
  // ---------------------------------------------------------------------------

  List<int> _pianoChordMidis(String sym) =>
      _ints(MusicTheory.pianoChords[sym]?['midis']).isNotEmpty ? _ints(MusicTheory.pianoChords[sym]!['midis']) : <int>[];

  void _enableMeter(int targetMidi, {required String inst, required double toleranceCents}) {
    _hasMeter = true;
    _meter
      ..toleranceCents = toleranceCents
      ..setTargetMidi(targetMidi, instrumentId: inst);
  }

  void _mountVoiceLane(
    List<int> targets, {
    required double holdSec,
    required double meterTol,
    String? inst,
    int? tonicMidi,
    bool preferFlats = false,
  }) {
    final who = inst ?? _instrumentId;
    _hasLane = true;
    _hasTone = true;
    _lane.toleranceCents = 55;
    _lane.tonicMidi = tonicMidi;
    _lane.configureTargets(targets, holdSec: holdSec, tonicMidi: tonicMidi);
    _meter
      ..tonicMidi = tonicMidi
      ..preferFlats = preferFlats;
    _enableMeter(targets.first, inst: who, toleranceCents: meterTol);
  }

  void _mountStaffPlayPhrase(Map<String, dynamic> ex) {
    _phraseActive = true;
    _phraseInst = _s(ex['instrument_id'], _instrumentId);
    final rawNotes = ex['notes'] ?? ex['target_midis'] ?? const [];
    final rawDurs = ex['durations'] is List ? ex['durations'] as List : const [];
    final notes = <int>[];
    final durs = <double>[];
    if (rawNotes is List) {
      for (var i = 0; i < rawNotes.length; i++) {
        final nm = _i(rawNotes[i], -1);
        if (nm >= 0) {
          notes.add(nm);
          durs.add(i < rawDurs.length ? _d(rawDurs[i], 1.0) : 1.0);
        }
      }
    }
    if (notes.isEmpty) {
      notes.add(60);
      durs.add(1.0);
    }
    _phraseNotes = notes;
    _phraseDurs = durs;
    _phraseExactOct = notes.reduce(math.max) - notes.reduce(math.min) > 12;
    final nmode = MusicTheory.getNotationMode(_phraseInst);
    final pf = _preferFlatsFor(ex, _phraseInst);
    if (nmode == MusicTheory.notationPitchBarOnly) {
      _mountVoiceLane(_phraseNotes,
          holdSec: 0.50, meterTol: 32, inst: _phraseInst, tonicMidi: _tonicMidiFor(ex), preferFlats: pf);
    } else {
      _hasTone = true;
      if (nmode == MusicTheory.notationStaffAndThinPitch) {
        _meter
          ..preferFlats = pf
          ..hideTargetName = true;
        _enableMeter(_phraseNotes.first, inst: _phraseInst, toleranceCents: 26);
        _phraseStatus = 'Read the highlighted black-ink note and play into your mic — or use the quiet-room tap below!';
      } else {
        _phraseStatus = _hideCues
            ? 'Sight-Read Mode: Instrument hidden! Play the highlighted note via Mic, USB/Bluetooth MIDI, or PC keys (A–L).'
            : 'Read the highlighted black-ink note from the staff and play it below (or via Mic / USB MIDI)!';
      }
      if (_phraseBeatOn) _startPhraseBeat();
    }
    if (_isKeyboardInst(_phraseInst) && _showFingeringGuide) {
      _fingerHints = _pianoFingerHintsForNotes(_phraseNotes, ex, _phraseInst);
    }
    if (!_isKeyboardInst(_phraseInst) || _pianoMicRequested()) {
      _startMic(_phraseInst);
    }
  }

  void _mountPianoFind(Map<String, dynamic> ex) {
    final target = _i(ex['target_midi'], 60);
    final earOnly = ex['ear_only'] == true;
    if (!earOnly && (_hideCues || AppState.instance.practiceInputMode == AppState.practiceModeMic)) {
      _hasTone = true;
      _srMicTarget = target;
      _srKind = 'piano_find';
      _startMic();
    }
    if (!earOnly && _showFingeringGuide) _pianoGuides = [target];
  }

  void _mountStringFind(Map<String, dynamic> ex, String kind) {
    final inst = kind == 'guitar' ? MusicTheory.instrumentGuitar : MusicTheory.instrumentUkulele;
    final opens = kind == 'guitar' ? MusicTheory.guitarOpenMidi : MusicTheory.ukuleleOpenMidi;
    final sIdx = _i(ex['target_string']).clamp(0, opens.length - 1);
    final fret = _i(ex['target_fret'], 0);
    final targetMidi = opens[sIdx] + fret;
    if (_hideCues || AppState.instance.practiceInputMode == AppState.practiceModeMic) {
      _hasTone = true;
      _srMicTarget = targetMidi;
      _srKind = 'string_find';
      _startMic(inst);
    }
  }

  void _setChordSlotTargets(List<int> targetMidis) {
    _chordTargetPcs = [];
    _chordTargetMidis = [];
    _chordLockedPcs.clear();
    _chordMicHoldPc = -1;
    _chordMicHold = 0.0;
    final sorted = List<int>.of(targetMidis)..sort();
    for (final m in sorted) {
      final pc = m % 12;
      if (!_chordTargetPcs.contains(pc)) {
        _chordTargetPcs.add(pc);
        _chordTargetMidis.add(m);
      }
    }
  }

  bool get _chordMicModeEnabled =>
      AppState.instance.practiceInputMode == AppState.practiceModeMic || AppState.instance.hideVisualCues;

  void _mountPianoChordBuild(Map<String, dynamic> ex) {
    final targets = _ints(ex['target_midis']);
    final showGuide = _showFingeringGuide;
    _chordShowSlotNames = showGuide;
    if (showGuide) {
      _pianoGuides = List.of(targets);
      _fingerHints = LessonSessionScreen.fingerHintsForChord(targets);
    }
    _hasChordSlots = true;
    _chordSlotsClear = true;
    _setChordSlotTargets(targets);
    if (_chordMicModeEnabled) _startChordMicCheck();
  }

  void _mountFrettedChordBuild(Map<String, dynamic> ex, String kind) {
    final sym = _s(ex['chord_symbol']);
    _chordShowSlotNames = _showFingeringGuide;
    if (_chordMicModeEnabled) {
      _hasChordSlots = true;
      _setChordSlotTargets(
          kind == 'guitar' ? MusicTheory.guitarChordMidis(sym) : MusicTheory.ukuleleChordMidis(sym));
      _startChordMicCheck();
    }
  }

  void _mountChordProgression(Map<String, dynamic> ex) {
    final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
    final chords = ex['chords'] is List ? [for (final c in ex['chords'] as List) '$c'] : <String>[];
    _comboChords = chords.isEmpty ? ['C', 'G', 'Am', 'F'] : chords;
    _comboStep = 0;
    _comboFrets = null;
    _comboBpm = _d(ex['bpm'], 72);
    _comboMetroOn = false;
    _comboMetroAccum = 0.0;
    _comboBeatIdx = 0;
    _chordShowSlotNames = _showFingeringGuide;
    final first = _comboChords.first;
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      if (_chordMicModeEnabled) {
        _hasChordSlots = true;
        _setChordSlotTargets(inst == MusicTheory.instrumentGuitar
            ? MusicTheory.guitarChordMidis(first)
            : MusicTheory.ukuleleChordMidis(first));
        _startChordMicCheck();
      }
    } else {
      final t = _pianoChordMidis(first);
      if (_showFingeringGuide) {
        _pianoGuides = List.of(t);
        _fingerHints = LessonSessionScreen.fingerHintsForChord(t);
      }
      _hasChordSlots = true;
      _chordSlotsClear = true;
      _setChordSlotTargets(t);
      if (_chordMicModeEnabled) _startChordMicCheck();
    }
  }

  void _startChordMicCheck() {
    _chordMicActive = true;
    _chordMicHoldPc = -1;
    _chordMicHold = 0.0;
    _startMic();
  }

  void _mountScalePlay(Map<String, dynamic> ex) {
    final inst = _s(ex['instrument_id'], _instrumentId);
    _scaleNotes = _ints(ex['target_midis']);
    if (_scaleNotes.isEmpty) _scaleNotes = [60, 62, 64, 65, 67, 69, 71, 72];
    _scaleStep = 0;
    _scaleMultiOct = _scaleNotes.reduce(math.max) - _scaleNotes.reduce(math.min) > 12;
    final isWindOrBrass = inst == MusicTheory.instrumentFlute ||
        inst == MusicTheory.instrumentDizi ||
        inst == MusicTheory.instrumentTrumpet;
    final useMic = _hideCues ||
        isWindOrBrass ||
        _isAcousticMicFirst(inst) ||
        AppState.instance.practiceInputMode == AppState.practiceModeMic;
    if (useMic) {
      if (MusicTheory.usesThinPitchBar(inst)) {
        _meter.preferFlats = _preferFlatsFor(ex, inst, null, _scaleNotes);
        _enableMeter(_scaleNotes.first, inst: inst, toleranceCents: 32);
      }
      _hasTone = true;
      _srMicTarget = _scaleNotes.first;
      _srKind = 'scale_play';
      _startMic(inst);
    }
    if (_showFingeringGuide) {
      _pianoGuides = [_scaleNotes.first];
      if (_isKeyboardInst(inst)) _fingerHints = _pianoFingerHintsForNotes(_scaleNotes, ex, inst);
    }
  }

  void _mountBowedPlayAlong(Map<String, dynamic> ex) {
    _bowedActive = true;
    _bowedInst = _s(ex['instrument_id'], MusicTheory.instrumentViolin);
    _bowedNotes = _ints(ex['target_midis']);
    if (_bowedNotes.isEmpty) _bowedNotes = [62];
    _bowedStats = [for (final _ in _bowedNotes) <String, num>{'hits': 0, 'samples': 0, 'sum_cents': 0.0}];
    _bowedStep = 0;
    _bowedHold = 0.0;
    _bowedMetroOn = ex['metronome_default'] == true;
    _bowedBpm = _d(ex['bpm'], 72);
    _bowedMetroRunning = false;
    _bowedMetroBeat = -4.0;
    _bowedLastTick = -99;
    _bowedMetroLbl = _bowedMetroOn
        ? 'Press START METRONOME for a 4-beat count-in, or play at your own pace!'
        : 'Practice Mode: Play each note cleanly in tune (green zone) — or tap the fingerboard in Quiet Mode!';
    _hasTone = true;
    _meter.preferFlats = _preferFlatsFor(ex, _bowedInst);
    _enableMeter(_bowedNotes.first, inst: _bowedInst, toleranceCents: 22);
    _startMic(_bowedInst);
  }

  void _mountWindBrass(Map<String, dynamic> ex) {
    _wbActive = true;
    _wbInst = _s(ex['instrument_id'], MusicTheory.instrumentFlute);
    _wbNotes = _ints(ex['target_midis']);
    if (_wbNotes.isEmpty) _wbNotes = [74];
    _wbStep = 0;
    _wbHold = 0.0;
    _hasTone = true;
    _startMic(_wbInst);
  }

  void _mountMicPitch(Map<String, dynamic> ex, bool melody) {
    final targets = melody ? _ints(ex['target_midis']) : [_i(ex['target_midi'], 60)];
    _micTargets = targets.isEmpty ? [_i(ex['target_midi'], 60)] : targets;
    final hold = melody ? _d(ex['hold_per_note'], 0.55) : _d(ex['hold_seconds'], 0.72);
    final nmode = MusicTheory.getNotationMode(_instrumentId);
    final tonic = _tonicMidiFor(ex);
    final pf = _preferFlatsFor(ex, _instrumentId);
    _hasLane = true; // headless hold-lock for staff instruments, visible for Singing
    _lane.toleranceCents = nmode == MusicTheory.notationStaffAndThinPitch ? 26 : 55;
    _lane.tonicMidi = tonic;
    _lane.configureTargets(_micTargets, holdSec: hold, tonicMidi: tonic);
    if (nmode != MusicTheory.notationStaffOnly) {
      _meter
        ..tonicMidi = tonic
        ..preferFlats = pf;
      _enableMeter(_micTargets.first,
          inst: _instrumentId, toleranceCents: nmode == MusicTheory.notationPitchBarOnly ? 30 : 26);
    }
    _hasTone = true;
    _startMic();
  }

  void _mountVocalGlide(Map<String, dynamic> ex) {
    final s = _i(ex['start_midi'], 60);
    final p = _i(ex['peak_midi'], s + 7);
    final e = _i(ex['end_midi'], s);
    final tonic = _tonicMidiFor(ex);
    _glideTargets = [s, p, e];
    _hasLane = true;
    _hasTone = true;
    _lane.toleranceCents = 55;
    _lane.tonicMidi = tonic;
    _lane.configureSiren(s, p, e);
    _meter.tonicMidi = tonic;
    _enableMeter(s, inst: MusicTheory.instrumentVoice, toleranceCents: 35);
    _startMic(MusicTheory.instrumentVoice);
  }

  void _mountEchoPlay(Map<String, dynamic> ex) {
    _echoInst = _s(ex['instrument_id'], _instrumentId);
    _echoNotes = _ints(ex['target_midis']);
    if (_echoNotes.isEmpty) _echoNotes = [60, 62, 64];
    _echoActive = true;
    _echoStep = 0;
    _echoMistakes = 0;
    _echoMicHold = 0.0;
    _echoExactOct = ex['exact_octave'] == true;
    final melody = ex['audio_melody'] is List ? _ints(ex['audio_melody']) : _echoNotes;
    final suppressMs = ((0.22 + melody.length * 0.55 + 0.6) * 1000).round();
    _micIgnoreUntilMs = _nowMs + suppressMs;
    final nmode = MusicTheory.getNotationMode(_echoInst);
    final pf = _preferFlatsFor(ex, _echoInst);
    if (nmode == MusicTheory.notationPitchBarOnly) {
      _mountVoiceLane(_echoNotes,
          holdSec: 0.42, meterTol: 32, inst: _echoInst, tonicMidi: _tonicMidiFor(ex), preferFlats: pf);
      _lane
        ..blindMode = true
        ..revealedFirst = false;
      _meter
        ..hideTargetName = true
        ..setTargetMidi(-1, instrumentId: _echoInst);
    } else if (nmode == MusicTheory.notationStaffAndThinPitch) {
      _hasTone = true;
      _meter
        ..preferFlats = pf
        ..hideTargetName = true;
      _enableMeter(-1, inst: _echoInst, toleranceCents: 28);
    } else if (_echoInst == MusicTheory.instrumentFlute ||
        _echoInst == MusicTheory.instrumentDizi ||
        _echoInst == MusicTheory.instrumentTrumpet) {
      _hasTone = true;
    }
    if (!_isKeyboardInst(_echoInst) || _pianoMicRequested()) {
      MicPitchEngine.instance.suppressForMs(suppressMs);
      _startMic(_echoInst);
    }
  }

  // ---------------------------------------------------------------------------
  // Answer logic per type
  // ---------------------------------------------------------------------------

  void _onMcqPick(int idx, Map<String, dynamic> ex) {
    if (_answered) return;
    final choices = ex['choices'] is List ? ex['choices'] as List : const [];
    final correctIdx = _i(ex['correct_index']);
    final correctTxt = correctIdx < choices.length ? '${choices[correctIdx]}' : '';
    setState(() => _mcqPicked = idx);
    if (idx == correctIdx) {
      handleAnswer(true, 'Spot on! The answer is $correctTxt.');
    } else {
      handleAnswer(false, 'Good try! The correct answer was $correctTxt.');
    }
  }

  void _checkPianoFind(int midi, Map<String, dynamic> ex) {
    if (_answered) return;
    final target = _i(ex['target_midi'], 60);
    final earOnly = ex['ear_only'] == true;
    final exact = ex['exact_octave'] == true;
    final requireExact = exact || earOnly;
    final ok = requireExact ? midi == target : (midi == target || midi % 12 == target % 12);
    if (ok) {
      _hlCorrect = [midi];
      handleAnswer(true, "Yes! That's ${_fn(target)} (${MusicTheory.midiToSolfege(target)})!");
    } else {
      _hlWrong = [midi];
      _hlCorrect = [target];
      final wrongLbl = requireExact ? _fn(midi) : MusicTheory.midiToNoteName(midi);
      handleAnswer(false, 'You pressed $wrongLbl — the target note was ${_fn(target)}!');
    }
  }

  List<int> _currentChordInput(Iterable<int> selected) {
    final out = List<int>.of(selected);
    for (var i = 0; i < _chordTargetPcs.length; i++) {
      if (_chordLockedPcs.contains(_chordTargetPcs[i]) && !out.contains(_chordTargetMidis[i])) {
        out.add(_chordTargetMidis[i]);
      }
    }
    return out;
  }

  /// Live chord selection from the piano (touch / multi-touch / PC keys).
  void _onChordSelectionLive(Set<int> sel) {
    if (_answered) return;
    setState(() => _pianoSelected = sel.toList()..sort());
    if (_chordAutoPending || _chordTargetMidis.isEmpty) return;
    final sym = _currentChordSymbol(currentExercise);
    if (LessonSessionScreen.pianoMatchesChord(
      _currentChordInput(_pianoSelected),
      _chordTargetMidis,
      requireBassInversion: _isSlashInversion(sym),
    )) {
      _triggerChordAutoComplete();
    }
  }

  void _clearChordSelection() {
    if (_answered) return;
    setState(() {
      _chordLockedPcs.clear();
      _chordMicHoldPc = -1;
      _chordMicHold = 0.0;
      _pianoSelected = [];
      _hlWrong = [];
    });
    AudioEngine.instance.playSfx('tap');
  }

  String _currentChordSymbol(Map<String, dynamic> ex) {
    if (_s(ex['type']) == 'chord_progression' && _comboStep < _comboChords.length) return _comboChords[_comboStep];
    return _s(ex['chord_symbol']);
  }

  /// Plays the warm chord bloom, lights the keys and auto-credits after ~0.22s.
  void _triggerChordAutoComplete([String source = 'touch']) {
    if (_answered || _chordAutoPending || _exIndex >= _exercises.length) return;
    final ex = _exercises[_exIndex];
    final type = _s(ex['type']);
    final inst = _s(ex['instrument_id'], _instrumentId);
    final sym = _currentChordSymbol(ex);
    _chordAutoPending = true;
    final token = _exToken;
    final stepAt = _comboStep;
    final byMic = source == 'mic';
    final fretted = type == 'guitar_chord_build' ||
        type == 'ukulele_chord_build' ||
        (type == 'chord_progression' &&
            (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele));
    if (fretted) {
      if (!byMic) _fretKey.currentState?.strumCurrent();
    } else {
      setState(() => _hlCorrect = List.of(_chordTargetMidis));
      if (!byMic) AudioEngine.instance.playChord(_chordTargetMidis, duration: 1.3, strumStep: 0.03);
    }
    if (byMic && type == 'chord_progression') _micIgnoreUntilMs = _nowMs + 900;

    _later(LessonSessionScreen.chordAutoAdvance, () {
      if (token != _exToken || _answered) return;
      if (type == 'chord_progression') {
        if (stepAt == _comboStep && _chordAutoPending) _advanceChordCombo(inst);
        return;
      }
      final via = byMic ? ' (heard on your real instrument!)' : '';
      final disp = LessonSessionScreen.formatChordSymbol(sym);
      if (type == 'guitar_chord_build') {
        handleAnswer(true, 'Awesome! You played the $disp guitar chord$via');
      } else if (type == 'ukulele_chord_build') {
        handleAnswer(true, 'Island vibes! You played the $disp ukulele chord$via');
      } else {
        handleAnswer(true, 'Beautiful $disp chord$via! ${_s(ex['hint'])}'.trim());
      }
    });
  }

  void _checkPianoChord(Map<String, dynamic> ex) {
    if (_answered) return;
    final targets = _ints(ex['target_midis']);
    final sym = _s(ex['chord_symbol']);
    final disp = LessonSessionScreen.formatChordSymbol(sym);
    final reqInv = _isSlashInversion(sym);
    final input = _currentChordInput(_pianoSelected);
    AudioEngine.instance.playChord(targets, duration: 1.4, strumStep: 0.03);
    _hlCorrect = List.of(targets);
    if (LessonSessionScreen.pianoMatchesChord(input, targets, requireBassInversion: reqInv)) {
      handleAnswer(true, 'Beautiful $disp chord! ${_s(ex['hint'])}'.trim());
    } else if (reqInv && LessonSessionScreen.pianoMatchesChord(input, targets)) {
      final bassName = targets.isEmpty ? '' : MusicTheory.midiToNoteName(targets.reduce(math.min));
      handleAnswer(false, 'Right chord notes, but put $bassName as the LOWEST key for $disp!');
    } else {
      handleAnswer(false, 'Almost! Look at the green keys for $disp (${_s(ex['hint'])}).');
    }
  }

  void _checkFrettedChord(Map<String, dynamic> ex, String kind, {bool alreadyStrummed = false}) {
    if (_answered) return;
    final sym = _s(ex['chord_symbol']);
    final st = _fretKey.currentState;
    if (st != null && st.matchesChord(sym)) {
      handleAnswer(
          true,
          kind == 'guitar'
              ? 'Awesome strumming! You built the $sym guitar chord!'
              : 'Island vibes! You nailed the $sym ukulele chord!');
      if (!alreadyStrummed) st.strumCurrent();
    } else {
      AudioEngine.instance
          .playChord(kind == 'guitar' ? MusicTheory.guitarChordMidis(sym) : MusicTheory.ukuleleChordMidis(sym),
              duration: 1.6, timbre: kind, strumStep: 0.026);
      handleAnswer(false, "Here's the $sym shape! ${_s(ex['hint'])}".trim());
    }
  }

  void _onFrettedShapeChanged(String inst, [List<int>? frets]) {
    if (_answered || _chordAutoPending || _comboStep >= _comboChords.length) return;
    final sym = _comboChords[_comboStep];
    if (frets != null && _comboFrets != null) {
      final table = inst == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
      final target = (table[sym]?['frets'] as List?)?.cast<int>();
      if (target != null) {
        var tappedMuted = false;
        final sanitized = List<int>.of(frets);
        for (var s = 0; s < math.min(sanitized.length, target.length); s++) {
          if (target[s] < 0 && sanitized[s] != -1) {
            sanitized[s] = -1;
            tappedMuted = true;
          }
        }
        if (tappedMuted) {
          setState(() {
            _comboFrets = sanitized;
            _fretKey = GlobalKey<FrettedBoardState>();
          });
          return;
        }
        _comboFrets = sanitized;
      }
    }
    final st = _fretKey.currentState;
    if (st != null && st.matchesChord(sym)) _triggerChordAutoComplete();
  }

  void _comboCheckAndSwitch(String inst) {
    if (_answered || _comboStep >= _comboChords.length) return;
    final sym = _comboChords[_comboStep];
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final st = _fretKey.currentState;
      if (st != null && st.matchesChord(sym)) {
        st.strumCurrent();
        _advanceChordCombo(inst);
      } else {
        AudioEngine.instance.playSfx('wrong');
        final table = inst == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
        setState(() {
          _mood = 'oops';
          _showHint(inst == MusicTheory.instrumentGuitar
              ? 'Check the orange guide circles for $sym! ${table[sym]?['hint'] ?? ''}'
              : 'Check the glowing teal circles for $sym! ${table[sym]?['hint'] ?? ''}');
        });
      }
    } else {
      final target = _pianoChordMidis(sym);
      final disp = LessonSessionScreen.formatChordSymbol(sym);
      if (LessonSessionScreen.pianoMatchesChord(
        _currentChordInput(_pianoSelected),
        target,
        requireBassInversion: _isSlashInversion(sym),
      )) {
        AudioEngine.instance.playChord(target, duration: 1.3, strumStep: 0.03);
        _advanceChordCombo(inst);
      } else {
        AudioEngine.instance.playSfx('wrong');
        setState(() {
          _mood = 'oops';
          _showHint('Try $disp: ${MusicTheory.pianoChords[sym]?['hint'] ?? ''}');
        });
      }
    }
  }

  void _advanceChordCombo(String inst) {
    final prev = (_comboStep >= 0 && _comboStep < _comboChords.length) ? _comboChords[_comboStep] : '';
    _chordAutoPending = false;
    _comboStep++;
    AudioEngine.instance.playSfx('tap');
    _mood = 'happy';
    if (_comboStep >= _comboChords.length) {
      _comboMetroOn = false;
      _comboFrets = null;
      final seq = _comboChords.map(LessonSessionScreen.formatChordSymbol).join(' -> ');
      handleAnswer(true, 'Smooth chord combination! You nailed $seq!');
      return;
    }
    final next = _comboChords[_comboStep];
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final table = inst == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
      final nextFrets = (table[next]?['frets'] as List?)?.cast<int>();
      final anchors = LessonSessionScreen.anchorStringsBetween(inst, prev, next);
      if (nextFrets != null && anchors.isNotEmpty) {
        final preserved = <int>[
          for (var s = 0; s < nextFrets.length; s++)
            if (nextFrets[s] < 0)
              -1
            else if (anchors.contains(s))
              nextFrets[s]
            else
              0,
        ];
        final alreadyComplete = [
          for (var s = 0; s < nextFrets.length; s++) preserved[s] == nextFrets[s]
        ].every((b) => b);
        _comboFrets = alreadyComplete ? null : preserved;
      } else {
        _comboFrets = null;
      }
      _fretKey = GlobalKey<FrettedBoardState>();
      if (_hasChordSlots) {
        _setChordSlotTargets(inst == MusicTheory.instrumentGuitar
            ? MusicTheory.guitarChordMidis(next)
            : MusicTheory.ukuleleChordMidis(next));
      }
    } else {
      final t = _pianoChordMidis(next);
      _pianoSelected = [];
      _hlCorrect = [];
      _hlWrong = [];
      _pianoGuides = _showFingeringGuide ? List.of(t) : [];
      _fingerHints = _showFingeringGuide ? LessonSessionScreen.fingerHintsForChord(t) : const {};
      _setChordSlotTargets(t);
    }
    if (_chordMicActive) _micIgnoreUntilMs = _nowMs + 1500;
    if (mounted) setState(() {});
  }

  void _onScaleInput(int midi, String inst) {
    if (_answered || _scaleStep >= _scaleNotes.length) return;
    final expected = _scaleNotes[_scaleStep];
    final ok = midi == expected || (!_scaleMultiOct && midi % 12 == expected % 12);
    if (ok) {
      _advanceScaleStep(inst);
    } else {
      setState(() => _hlWrong = [midi]);
      AudioEngine.instance.playSfx('wrong');
    }
  }

  void _advanceScaleStep(String inst) {
    _scaleStep++;
    if (_scaleStep >= _scaleNotes.length) {
      handleAnswer(true, 'Fantastic scale! Every note played cleanly in order!');
      return;
    }
    final next = _scaleNotes[_scaleStep];
    _srMicTarget = _srKind.isNotEmpty ? next : _srMicTarget;
    _srMicHold = 0.0;
    if (_hasMeter) _meter.setTargetMidi(next, instrumentId: inst);
    _hlWrong = [];
    _pianoGuides = _showFingeringGuide ? [next] : [];
    if (mounted) setState(() {});
  }

  void _onPhraseNoteInput(int midi, String source) {
    if (_answered || !_phraseActive || _phraseStep >= _phraseNotes.length) return;
    final target = _phraseNotes[_phraseStep];
    final pf = _preferFlatsFor(currentExercise, _phraseInst);
    final matched = midi == target || (!_phraseExactOct && midi % 12 == target % 12);
    if (matched) {
      if (_phraseBeatRunning) _registerPhraseTiming(source, _phraseStep);
      AppState.instance.recordNoteAttempt(target, true, instrumentId: _instrumentId);
      _hlWrong = [];
      _hlCorrect = [midi];
      if (source != 'tap') AudioEngine.instance.playSfx('tap');
      _mood = 'happy';
      _phraseStep++;
      _phraseMicHold = 0.0;
      if (_phraseStep >= _phraseNotes.length) {
        _phraseActive = false;
        _stopMic();
        if (_phraseBeatOn && _phraseTimingTotal > 0) {
          handleAnswer(true,
              'Great sight-reading! $phraseOnBeatPercent% on beat! You played all ${_phraseNotes.length} notes straight from the staff!');
        } else {
          handleAnswer(true,
              'Sight-reading star! You read and played all ${_phraseNotes.length} notes straight from the staff!');
        }
        return;
      }
      final next = _phraseNotes[_phraseStep];
      _phraseStatus = 'Nice! ${_fn(target, preferFlats: pf)} nailed — now read the next highlighted note!';
      if (_hasMeter) _meter.setTargetMidi(next, instrumentId: _phraseInst);
    } else {
      AppState.instance.recordNoteAttempt(target, false, instrumentId: _instrumentId);
      AudioEngine.instance.playSfx('wrong');
      _mood = 'thinking';
      _hlWrong = [midi];
      _phraseStatus =
          'That was ${MusicTheory.midiToNoteName(midi, preferFlats: pf)} — look closely at the highlighted note on the staff and try again!';
    }
    if (mounted) setState(() {});
  }

  /// Quiet-room tap for the Singing phrase / pitch lane flows.
  void _quietTapPhraseNote() {
    if (_answered || !_phraseActive || _phraseStep >= _phraseNotes.length) return;
    final cur = _phraseNotes[_phraseStep];
    AudioEngine.instance.playNote(cur, duration: 0.7, timbre: 'voice', volume: 0.85);
    AppState.instance.recordNoteAttempt(cur, true, instrumentId: _instrumentId);
    _phraseStep++;
    if (_phraseStep >= _phraseNotes.length) {
      _phraseActive = false;
      _stopMic();
      handleAnswer(true, 'Awesome! You completed all ${_phraseNotes.length} vocal phrase notes!');
      return;
    }
    _laneOffset = _phraseStep;
    _lane.configureTargets(_phraseNotes.sublist(_phraseStep), holdSec: 0.5);
    _meter.setTargetMidi(_phraseNotes[_phraseStep], instrumentId: _phraseInst);
    setState(() {});
  }

  void _onLaneTargetLocked(int rawStep) {
    if (!mounted || _answered) return;
    final type = _currentType;
    final step = rawStep + _laneOffset;
    switch (type) {
      case 'staff_play_phrase':
        if (step >= 0 && step < _phraseNotes.length) {
          AppState.instance.recordNoteAttempt(_phraseNotes[step], true, instrumentId: _instrumentId);
        }
        _phraseStep = step + 1;
        if (_phraseStep < _phraseNotes.length) {
          _meter.setTargetMidi(_phraseNotes[_phraseStep], instrumentId: _phraseInst);
        }
      case 'mic_pitch_match':
      case 'mic_melody_sing':
        if (step + 1 < _micTargets.length) {
          if (_hasMeter) _meter.setTargetMidi(_micTargets[step + 1], instrumentId: _instrumentId);
          _fallbackStep = step + 1;
        }
      case 'mic_vocal_glide':
        if (step + 1 < _glideTargets.length) {
          _meter.setTargetMidi(_glideTargets[step + 1], instrumentId: MusicTheory.instrumentVoice);
        }
      case 'echo_play':
        if (_echoActive && step == _echoStep && step < _echoNotes.length) {
          _echoInput(_echoNotes[step], 'mic');
          return;
        }
    }
    setState(() {});
  }

  void _onLaneAllCompleted() {
    if (!mounted || _answered) return;
    final type = _currentType;
    switch (type) {
      case 'staff_play_phrase':
        _phraseActive = false;
        _stopMic();
        handleAnswer(true, 'Super singing! You matched all ${_phraseNotes.length} phrase notes!');
      case 'mic_pitch_match':
      case 'mic_melody_sing':
        _stopMic();
        handleAnswer(true, 'Pitch Nailed! Your voice/instrument matched right on target!');
      case 'mic_vocal_glide':
        _stopMic();
        final g = _glideTargets;
        handleAnswer(true,
            'Smooth vocal siren! You glided cleanly from ${_fn(g[0])} up to ${_fn(g[1])} and back to ${_fn(g[2])}!');
      default:
        break;
    }
  }

  /// Quiet-room "Simulate Glide" fallback for singing sirens.
  void simulateGlide() {
    if (_answered || _glideTargets.length < 3) return;
    final g = _glideTargets;
    AudioEngine.instance.playMelody(g, stepSec: 0.38, timbre: 'voice', noteDuration: 0.36);
    _stopMic();
    handleAnswer(true, 'Vocal glide practiced! Hum smoothly: ${_fn(g[0])} → ${_fn(g[1])} → ${_fn(g[2])}.');
  }

  /// Quiet-room "Simulate Pitch" fallback for singing pitch / melody exercises.
  void simulatePitch() {
    if (_answered || _micTargets.isEmpty) return;
    AudioEngine.instance.playMelody(_micTargets, stepSec: 0.4, timbre: 'voice', noteDuration: 0.38);
    _stopMic();
    handleAnswer(true, 'Pitch practiced! Hum along: ${_micTargets.map(_fn).join(' → ')}.');
  }

  void _onFallbackPiano(int midi) {
    if (_answered || !_usingFallback || _fallbackStep >= _micTargets.length) return;
    final expected = _micTargets[_fallbackStep];
    if (midi % 12 == expected % 12) {
      _fallbackStep++;
      if (_fallbackStep >= _micTargets.length) {
        handleAnswer(true, 'Awesome pitch match!');
      } else {
        _laneOffset = _fallbackStep;
        _lane.configureTargets(_micTargets.sublist(_fallbackStep), holdSec: 0.55);
        if (_hasMeter) _meter.setTargetMidi(_micTargets[_fallbackStep], instrumentId: _instrumentId);
        setState(() {});
      }
    } else {
      final pf = _preferFlatsFor(currentExercise, _instrumentId);
      final tonic = _tonicMidiFor(currentExercise);
      final sol = tonic != null
          ? MusicTheory.midiToMovableSolfege(expected, tonic)
          : MusicTheory.midiToSolfege(expected);
      handleAnswer(false, 'Close! Look for ${_fn(expected, preferFlats: pf)} ($sol)!');
    }
  }

  void _toggleFallback() => _setQuietMode(!_quietMode);

  // --- Bowed ---
  void _startBowedMetronome() {
    setState(() {
      _bowedStep = 0;
      _bowedHold = 0.0;
      _bowedMetroBeat = -4.0;
      _bowedLastTick = -99;
      for (final st in _bowedStats) {
        st['hits'] = 0;
        st['samples'] = 0;
        st['sum_cents'] = 0.0;
      }
      _bowedMetroRunning = true;
      _syncBowed();
    });
    _ensureTicker();
  }

  void _syncBowed() {
    if (_bowedStep < _bowedNotes.length) {
      _meter.setTargetMidi(_bowedNotes[_bowedStep], instrumentId: _bowedInst);
    }
  }

  void _advanceBowedNote() {
    _bowedStep++;
    _bowedHold = 0.0;
    AudioEngine.instance.playSfx('tap');
    if (_bowedStep >= _bowedNotes.length) {
      _finishBowed();
    } else {
      _syncBowed();
      if (mounted) setState(() {});
    }
  }

  void _finishBowed() {
    _bowedActive = false;
    _bowedMetroRunning = false;
    _stopMic();
    final pf = _preferFlatsFor(currentExercise, _bowedInst);
    var good = 0;
    final tips = <String>[];
    for (var i = 0; i < _bowedNotes.length; i++) {
      final st = _bowedStats[i];
      final samples = st['samples']!.toInt();
      final hits = st['hits']!.toInt();
      final ratio = hits / math.max(1, samples);
      if (samples == 0) {
        tips.add('${_fn(_bowedNotes[i], preferFlats: pf)} (missed)');
      } else if (ratio >= 0.45) {
        good++;
      } else {
        final avg = st['sum_cents']!.toDouble() / samples;
        final dir = avg > 0
            ? 'sharp (+${avg.round()}c — slide finger slightly back)'
            : 'flat (${avg.round()}c — roll finger slightly forward)';
        if (tips.length < 2) tips.add('${_fn(_bowedNotes[i], preferFlats: pf)} tended $dir');
      }
    }
    final passed = good >= math.max(1, (_bowedNotes.length * 0.6).ceil());
    var report = 'Teacher Report: $good/${_bowedNotes.length} notes cleanly in tune!';
    report += tips.isEmpty ? ' Beautiful steady intonation and tone!' : ' Practice focus: ${tips.join('; ')}';
    handleAnswer(passed, report);
  }

  // --- Winds & brass ---
  void _advanceWbNote() {
    _wbStep++;
    _wbHold = 0.0;
    AudioEngine.instance.playSfx('tap');
    if (_wbStep >= _wbNotes.length) {
      _wbActive = false;
      _stopMic();
      handleAnswer(true, 'Superb tone & fingering! You played all ${_wbNotes.length} notes cleanly!');
      return;
    }
    if (mounted) setState(() {});
  }

  // --- Echo ---
  void _echoInput(int midi, String source) {
    if (_answered || !_echoActive || _echoStep >= _echoNotes.length) return;
    final expected = _echoNotes[_echoStep];
    final pf = _preferFlatsFor(currentExercise, _echoInst);
    final ok = midi >= 0 && (midi == expected || (!_echoExactOct && midi % 12 == expected % 12));
    if (ok) {
      _hlWrong = [];
      _pianoGuides = [];
      _echoStep++;
      _echoMicHold = 0.0;
      if (_echoStep >= _echoNotes.length) {
        _echoActive = false;
        handleAnswer(
            true, 'Perfect echo! You played back ${_echoNotes.map((m) => _fn(m, preferFlats: pf)).join(' → ')} by ear!');
        return;
      }
      if (mounted) setState(() {});
      return;
    }
    if (source == 'mic' || source == 'sim') return;
    _echoMistakes++;
    AudioEngine.instance.playSfx('wrong');
    _mood = 'oops';
    if (midi >= 0) _hlWrong = [midi];
    if (_echoMistakes >= 3) {
      _echoActive = false;
      _echoRevealed = true;
      handleAnswer(false,
          'The melody was ${_echoNotes.map((m) => _fn(m, preferFlats: pf)).join(' → ')} — tap Listen and echo it back next time!');
    } else {
      _showHint('Not quite! Tap Listen Again — ${3 - _echoMistakes} tries left before we reveal it.');
      setState(() {});
    }
  }

  void _simulateEcho() {
    if (_answered || !_echoActive || _echoNotes.isEmpty) return;
    final timbre = _s(currentExercise['timbre'], InstrumentRegistry.getModule(_echoInst).timbre);
    final pf = _preferFlatsFor(currentExercise, _echoInst);
    AudioEngine.instance.playMelody(_echoNotes, stepSec: 0.4, timbre: timbre, noteDuration: 0.38);
    _stopMic();
    _echoActive = false;
    _echoStep = _echoNotes.length;
    handleAnswer(
        true, 'Perfect echo! You echoed ${_echoNotes.map((m) => _fn(m, preferFlats: pf)).join(' → ')}!');
  }

  // --- Phrase beat guide ---
  void setPhraseBeatGuide(bool enabled) {
    setState(() {
      _phraseBeatOn = enabled;
      if (enabled && _phraseActive && !_answered) {
        _startPhraseBeat();
      } else if (!enabled) {
        _phraseBeatRunning = false;
      }
    });
  }

  void _startPhraseBeat() {
    _phraseBeatRunning = true;
    _phraseBeatPos = -4.0;
    _phraseBeatLastTick = -99;
    _phraseTimingHits = 0;
    _phraseTimingTotal = 0;
    _setPhraseChip('Count-In', UITheme.textMuted, UITheme.bgSubtle);
    _ensureTicker();
  }

  void _setPhraseChip(String t, Color fg, Color bg) {
    _phraseChip = t;
    _phraseChipFg = fg;
    _phraseChipBg = bg;
  }

  String _registerPhraseTiming(String source, int stepIdx) {
    var bp = _phraseBeatPos;
    if (source == 'mic') bp -= LessonSessionScreen.phraseMicOnsetLagSec * LessonSessionScreen.phraseBeatBpm / 60.0;
    var onset = 0.0;
    for (var j = 0; j < math.min(stepIdx, _phraseDurs.length); j++) {
      onset += _phraseDurs[j];
    }
    final frac = onset - onset.floorToDouble();
    var sub = 1.0;
    if (frac > 0.01 && frac < 0.99) sub = (frac - 0.5).abs() < 0.01 ? 0.5 : 0.25;
    final verdict = LessonSessionScreen.classifyBeatTiming(bp, sub);
    _phraseTimingTotal++;
    switch (verdict) {
      case 'on_beat':
        _phraseTimingHits++;
        _setPhraseChip('ON BEAT!', UITheme.greenShadow, UITheme.sageTint);
      case 'early':
        _setPhraseChip('EARLY', UITheme.blueShadow, UITheme.skyTint);
      default:
        _setPhraseChip('LATE', UITheme.orangeShadow, UITheme.goldTint);
    }
    return verdict;
  }

  // ---------------------------------------------------------------------------
  // Ticker (beat guide / chord metronome / bowed metronome)
  // ---------------------------------------------------------------------------

  void _ensureTicker() {
    if (_ticker != null) return;
    _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) => _onTick(0.05));
  }

  void _onTick(double dt) {
    if (!mounted) return;
    var anyActive = false;
    var dirty = false;
    if (_phraseBeatRunning) {
      if (!_phraseActive || _answered) {
        _phraseBeatRunning = false;
      } else if (!_showingTeachCard) {
        anyActive = true;
        _phraseBeatPos += dt * LessonSessionScreen.phraseBeatBpm / 60.0;
        final tick = _phraseBeatPos.floor();
        if (tick > _phraseBeatLastTick) {
          _phraseBeatLastTick = tick;
          AudioEngine.instance.playClick(accent: tick % 4 == 0);
          if (tick < 0) {
            _setPhraseChip('Count-In ${tick + 5}', UITheme.textMuted, UITheme.bgSubtle);
            dirty = true;
          } else if (tick == 0 && _phraseTimingTotal == 0) {
            _setPhraseChip('Play on the beat!', UITheme.orangeShadow, UITheme.goldTint);
            dirty = true;
          }
        }
      }
    }
    if (_comboMetroOn && !_answered) {
      anyActive = true;
      _comboMetroAccum += dt;
      final beatSec = 60.0 / math.max(40.0, _comboBpm);
      if (_comboMetroAccum >= beatSec) {
        _comboMetroAccum -= beatSec;
        AudioEngine.instance.playClick(accent: _comboBeatIdx % 4 == 0);
        _comboBeatIdx++;
      }
    }
    if (_bowedActive && _bowedMetroRunning && !_answered) {
      anyActive = true;
      _bowedMetroBeat += dt * _bowedBpm / 60.0;
      final tick = _bowedMetroBeat.floor();
      if (tick > _bowedLastTick) {
        _bowedLastTick = tick;
        AudioEngine.instance.playClick(accent: tick % 4 == 0);
        if (tick < 0) {
          _bowedMetroLbl = 'Metronome Count-In: ${tick + 5}...';
        } else {
          final noteIdx = tick ~/ 2;
          if (noteIdx >= _bowedNotes.length) {
            _finishBowed();
          } else {
            if (noteIdx != _bowedStep) {
              _bowedStep = noteIdx;
              _syncBowed();
            }
            final pf = _preferFlatsFor(currentExercise, _bowedInst);
            final noteLbl = _guided ? _fn(_bowedNotes[_bowedStep], preferFlats: pf) : 'Note #${_bowedStep + 1}';
            _bowedMetroLbl =
                'Play $noteLbl (Beat ${(tick % 2) + 1}) — keep the needle in the green!';
          }
        }
        dirty = true;
      }
    }
    if (!anyActive) {
      _ticker?.cancel();
      _ticker = null;
    }
    if (dirty) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Mic + MIDI + PC keys
  // ---------------------------------------------------------------------------

  void _feedTone(String inst, int target, Map<String, dynamic> info) {
    if (!_hasTone || target < 0) return;
    try {
      _tone.feedAdvice(ToneCoachAdvice.fromMap(AcousticCoach.evaluate(inst, target, info)));
    } catch (_) {}
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || _answered || _showingTeachCard || _summaryParams != null) return;
    if (_nowMs < _micIgnoreUntilMs) return;
    if (_anchorMuteUntilMs > 0 && _nowMs < _anchorMuteUntilMs) return;
    final detected = info['detected'] == true;
    final midiF = _d(info['midi_float'], -1.0);

    if (_phraseActive &&
        _phraseStep < _phraseNotes.length &&
        MusicTheory.getNotationMode(_phraseInst) != MusicTheory.notationPitchBarOnly) {
      if (_hasMeter) _meter.feedPitch(info);
      _feedTone(_phraseInst, _phraseNotes[_phraseStep], info);
      if (MusicTheory.usesThinPitchBar(_phraseInst)) {
        setState(() {
          _liveMidiF = midiF;
          _liveDetected = detected;
        });
      }
      if (detected) {
        final target = _phraseNotes[_phraseStep];
        final thin = MusicTheory.usesThinPitchBar(_phraseInst);
        final matched = MusicTheory.pitchMatchesTarget(midiF, target,
            toleranceCents: thin ? 28.0 : 42.0, allowOctaveEquiv: !_phraseExactOct && !thin);
        final prevHold = _phraseMicHold;
        _phraseMicHold = _stepHold(_phraseMicHold, matched);
        if (_phraseMicHold >= 0.25) {
          _phraseMicHold = 0.0;
          _onPhraseNoteInput(target, 'mic');
        } else if ((_phraseMicHold * 20).round() != (prevHold * 20).round()) {
          setState(() {});
        }
      }
      return;
    }

    if (_bowedActive && _bowedStep < _bowedNotes.length) {
      _meter.feedPitch(info);
      _feedTone(_bowedInst, _bowedNotes[_bowedStep], info);
      setState(() {
        _liveMidiF = midiF;
        _liveDetected = detected;
      });
      if (detected) {
        final target = _bowedNotes[_bowedStep];
        final cents = MusicTheory.signedCentsError(midiF, target);
        final inTune = cents.abs() <= 28.0;
        final freePace = !_bowedMetroOn || !_bowedMetroRunning;
        if (freePace || _bowedMetroBeat >= 0.0) {
          final st = _bowedStats[_bowedStep];
          st['samples'] = st['samples']! + 1;
          st['sum_cents'] = st['sum_cents']! + cents;
          if (inTune) st['hits'] = st['hits']! + 1;
        }
        if (freePace) {
          _bowedHold = _stepHold(_bowedHold, inTune);
          if (_bowedHold >= 0.50) _advanceBowedNote();
        }
      }
      return;
    }

    if (_wbActive && _wbStep < _wbNotes.length) {
      _feedTone(_wbInst, _wbNotes[_wbStep], info);
      if (detected) {
        final prevHold = _wbHold;
        _wbHold = _stepHold(
          _wbHold,
          MusicTheory.pitchMatchesTarget(midiF, _wbNotes[_wbStep], toleranceCents: 45.0),
        );
        if (_wbHold >= 0.28) {
          _advanceWbNote();
        } else if ((_wbHold * 20).round() != (prevHold * 20).round()) {
          setState(() {});
        }
      }
      return;
    }

    if (_chordMicActive) {
      _feedChordMic(info);
      return;
    }

    if (_echoActive) {
      _feedEchoMic(info);
      return;
    }

    if (_hasMeter && !_usingFallback) {
      if (_hasLane && _glideTargets.isNotEmpty) {
        final gs = _lane.sirenStage.clamp(0, _glideTargets.length - 1);
        _meter.setTargetMidi(_glideTargets[gs], instrumentId: MusicTheory.instrumentVoice);
      }
      _meter.feedPitch(info);
    }
    if (_hasLane && !_usingFallback) _lane.feedPitch(info, 0.05);
    if (_hasTone && !_usingFallback) {
      if (_hasLane) {
        final t = _lane.activeTargetMidi ?? (_hasMeter ? _meter.targetMidi : -1);
        _feedTone(_instrumentId, t, info);
      } else if (_srMicTarget >= 0 && _srKind.isNotEmpty) {
        _feedTone(_instrumentId, _srMicTarget, info);
      }
    }

    if (_srMicTarget >= 0 && _srKind.isNotEmpty && detected) {
      final exExact = currentExercise['exact_octave'] == true || currentExercise['ear_only'] == true;
      final allowOct = _srKind == 'piano_find' ? !exExact : (_srKind == 'scale_play' ? !_scaleMultiOct : true);
      final prevHold = _srMicHold;
      _srMicHold = _stepHold(
        _srMicHold,
        MusicTheory.pitchMatchesTarget(midiF, _srMicTarget, toleranceCents: 42.0, allowOctaveEquiv: allowOct),
      );
      if (_srMicHold >= 0.25) {
        _srMicHold = 0.0;
        if (_srKind == 'piano_find') {
          final tm = _srMicTarget;
          _srMicTarget = -1;
          handleAnswer(true, 'Sight-reading mastery! You played ${_fn(tm)} right from the staff!');
        } else if (_srKind == 'string_find') {
          final tm = _srMicTarget;
          _srMicTarget = -1;
          handleAnswer(true, 'Nailed it! Your real instrument matched ${_fn(tm)}!');
        } else if (_srKind == 'scale_play') {
          _advanceScaleStep(_s(currentExercise['instrument_id'], _instrumentId));
        }
      } else if ((_srMicHold * 20).round() != (prevHold * 20).round()) {
        setState(() {});
      }
    }
  }

  void _feedChordMic(Map<String, dynamic> info) {
    if (_chordAutoPending || _chordTargetPcs.isEmpty) return;
    if (_nowMs < _micIgnoreUntilMs) return;
    if (info['detected'] != true) {
      _chordMicHold = math.max(0.0, _chordMicHold - 0.02);
      return;
    }
    final mf = _d(info['midi_float'], -1.0);
    if (mf < 0) return;
    final nearest = mf.round();
    if ((mf - nearest).abs() * 100.0 > 40.0) {
      _chordMicHold = math.max(0.0, _chordMicHold - 0.02);
      return;
    }
    final pc = nearest % 12;
    if (!_chordTargetPcs.contains(pc) || _chordLockedPcs.contains(pc)) {
      _chordMicHoldPc = -1;
      _chordMicHold = 0.0;
      return;
    }
    if (pc != _chordMicHoldPc) {
      _chordMicHoldPc = pc;
      _chordMicHold = 0.0;
    }
    _chordMicHold += 0.05;
    if (_chordMicHold >= 0.2) _lockChordPc(pc);
  }

  void _lockChordPc(int pc) {
    if (_chordLockedPcs.contains(pc) || !_chordTargetPcs.contains(pc)) return;
    _chordLockedPcs.add(pc);
    _chordMicHoldPc = -1;
    _chordMicHold = 0.0;
    final rep = _chordTargetMidis[_chordTargetPcs.indexOf(pc)];
    if (!_pianoSelected.contains(rep) && _currentType != 'guitar_chord_build' && _currentType != 'ukulele_chord_build') {
      _pianoSelected = [..._pianoSelected, rep]..sort();
    }
    setState(() {});
    if (_chordLockedPcs.length >= _chordTargetPcs.length) _triggerChordAutoComplete('mic');
  }

  void _feedEchoMic(Map<String, dynamic> info) {
    if (_answered || _echoStep >= _echoNotes.length) return;
    if (_nowMs < _micIgnoreUntilMs) return;
    final expected = _echoNotes[_echoStep];
    if (_hasMeter) _meter.feedPitch(info);
    _feedTone(_echoInst, expected, info);
    if (_hasLane) {
      _lane.feedPitch(info, 0.05);
      return;
    }
    if (MusicTheory.usesThinPitchBar(_echoInst)) {
      setState(() {
        _liveMidiF = _d(info['midi_float'], -1.0);
        _liveDetected = info['detected'] == true;
      });
    }
    if (info['detected'] != true) {
      _echoMicHold = math.max(0.0, _echoMicHold - 0.02);
      return;
    }
    final mf = _d(info['midi_float'], -1.0);
    final thin = MusicTheory.usesThinPitchBar(_echoInst);
    final prevHold = _echoMicHold;
    _echoMicHold = _stepHold(
      _echoMicHold,
      MusicTheory.pitchMatchesTarget(mf, expected,
          toleranceCents: thin ? 28.0 : 42.0, allowOctaveEquiv: !_echoExactOct && !thin),
    );
    if (_echoMicHold >= 0.25) {
      _echoMicHold = 0.0;
      _echoInput(expected, 'mic');
    } else if ((_echoMicHold * 20).round() != (prevHold * 20).round()) {
      setState(() {});
    }
  }

  void _onMidiNoteOn(int midi, double velocity) {
    if (!mounted || _answered || _showingTeachCard || _summaryParams != null) return;
    if (_exIndex >= _exercises.length) return;
    final ex = _exercises[_exIndex];
    final type = _s(ex['type']);
    final timbre = _s(ex['timbre'], 'piano');
    final vel = velocity.clamp(0.35, 1.0).toDouble();
    final ae = AudioEngine.instance;
    switch (type) {
      case 'piano_find':
        ae.playNote(midi, duration: 0.7, volume: vel);
        _checkPianoFind(midi, ex);
      case 'piano_chord_build':
        ae.playNote(midi, duration: 0.7, volume: vel);
        final active = MidiInputEngine.instance.activeMidis;
        setState(() => _pianoSelected = List.of(active));
        final targets = _ints(ex['target_midis']);
        final sym = _s(ex['chord_symbol']);
        final disp = LessonSessionScreen.formatChordSymbol(sym);
        if (LessonSessionScreen.pianoMatchesChord(
          active,
          targets,
          requireBassInversion: _isSlashInversion(sym),
        )) {
          ae.playChord(targets, duration: 1.4, strumStep: 0.03);
          _hlCorrect = List.of(targets);
          handleAnswer(true, 'Beautiful $disp chord via MIDI! ${_s(ex['hint'])}'.trim());
        }
      case 'scale_play':
        ae.playNote(midi, duration: 0.65, timbre: timbre, volume: vel);
        _onScaleInput(midi, _s(ex['instrument_id'], MusicTheory.instrumentPiano));
      case 'chord_progression':
        ae.playNote(midi, duration: 0.65, timbre: timbre, volume: vel);
        if (_comboStep < _comboChords.length) {
          final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
          final sym = _comboChords[_comboStep];
          final active = MidiInputEngine.instance.activeMidis;
          setState(() => _pianoSelected = List.of(active));
          var target = _pianoChordMidis(sym);
          if (target.isEmpty && inst == MusicTheory.instrumentGuitar) target = MusicTheory.guitarChordMidis(sym);
          if (target.isEmpty && inst == MusicTheory.instrumentUkulele) target = MusicTheory.ukuleleChordMidis(sym);
          if (target.isNotEmpty &&
              LessonSessionScreen.pianoMatchesChord(
                active,
                target,
                requireBassInversion: _isSlashInversion(sym),
              )) {
            ae.playChord(target, duration: 1.3, timbre: timbre, strumStep: 0.03);
            _advanceChordCombo(inst);
          }
        }
      case 'staff_play_phrase':
        if (_phraseActive) {
          ae.playNote(midi, duration: 0.65, timbre: timbre, volume: vel);
          _onPhraseNoteInput(midi, 'midi');
        }
      case 'echo_play':
        if (_echoActive) {
          ae.playNote(midi, duration: 0.65, timbre: timbre, volume: vel);
          _echoInput(midi, 'midi');
        }
    }
  }

  bool _pianoVisibleForType(String type) {
    if (_hideCues) {
      if (type == 'piano_find') return currentExercise['ear_only'] == true;
      return false;
    }
    if (type == 'piano_find' && currentExercise['ear_only'] == true) return true;
    return _isVirtualInstrumentVisible(_instrumentId);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_answered || _showingTeachCard || _summaryParams != null || _exIndex >= _exercises.length) {
      return KeyEventResult.ignored;
    }
    final type = _currentType;
    if (_pianoVisibleForType(type)) return KeyEventResult.ignored; // PianoWidget handles PC keys itself
    final midi = PianoWidget.pcKeyMap[event.logicalKey];
    if (midi == null) return KeyEventResult.ignored;
    final ex = currentExercise;
    final timbre = _s(ex['timbre'], 'piano');
    final ae = AudioEngine.instance;
    switch (type) {
      case 'staff_play_phrase':
        if (!_phraseActive) return KeyEventResult.ignored;
        ae.playNote(midi, duration: 0.65, timbre: timbre);
        _onPhraseNoteInput(midi, 'key');
      case 'piano_find':
        ae.playNote(midi, duration: 0.65);
        _checkPianoFind(midi, ex);
      case 'scale_play':
        ae.playNote(midi, duration: 0.65, timbre: timbre);
        _onScaleInput(midi, _s(ex['instrument_id'], MusicTheory.instrumentPiano));
      case 'piano_chord_build':
      case 'chord_progression':
        ae.playNote(midi, duration: 0.65);
        final sel = Set<int>.of(_pianoSelected);
        if (!sel.remove(midi)) sel.add(midi);
        _onChordSelectionLive(sel);
      case 'echo_play':
        if (!_echoActive) return KeyEventResult.ignored;
        ae.playNote(midi, duration: 0.65, timbre: timbre);
        _echoInput(midi, 'key');
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_summaryParams != null) {
      return Material(
        color: UITheme.bgMain,
        child: LessonSummaryView.fromParams(
          _summaryParams!,
          key: ValueKey('summary_$_sessionId'),
          onNextLesson: _onSummaryNextLesson,
          onFinish: _exitSession,
        ),
      );
    }
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth.isFinite ? c.maxWidth : MediaQuery.sizeOf(context).width;
        final isMob = w < UITheme.breakpointMobile;
        final small = w < LessonSessionScreen.smallMobileBreakpoint;
        final hPad = isMob ? 6.0 : 24.0;
        return Material(
          color: UITheme.bgMain,
          child: Focus(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: _onKey,
            child: Column(
              children: [
                _buildTopBar(small, isMob),
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('lesson_body_scroll'),
                    padding: EdgeInsets.fromLTRB(
                        hPad, small ? 6 : (isMob ? 10 : 18), hPad, small ? 10 : (isMob ? 14 : 22)),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1020),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_showingTeachCard) ...[
                              _buildPromptCard(small, isMob),
                              SizedBox(height: small ? 6 : (isMob ? 10 : 16)),
                            ],
                            _buildStageCard(small, isMob, w),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_feedbackVisible) _buildFeedback(small, isMob),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildTopBar(bool small, bool isMob) {
    final total = math.max(1, _exercises.length);
    return Container(
      key: const Key('lesson_top_bar'),
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : (isMob ? 10 : 20), vertical: small ? 6 : 8),
      decoration: const BoxDecoration(
        color: UITheme.bgSurface,
        border: Border(bottom: BorderSide(color: UITheme.borderHairline, width: 2)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: StorybookSoftButton(
                key: const Key('lesson_close_btn'),
                label: '',
                onPressed: _exitSession,
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textMuted,
                radius: 12,
                height: 44,
                padding: EdgeInsets.zero,
                leading: const NavIconWidget('close', size: 20, color: UITheme.textMuted),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StorybookProgressBar(
                key: const Key('lesson_progress_bar'),
                value: _exIndex / total,
                fillColor: _inMistakeReview ? UITheme.orange : UITheme.green,
                height: 16,
              ),
            ),
            if (_combo >= 2) ...[
              const SizedBox(width: 8),
              StorybookPill(text: 'x$_combo!', backgroundColor: UITheme.orange, fontSize: 12),
            ],
            if (_inMistakeReview) ...[
              const SizedBox(width: 8),
              StorybookPill(
                key: const Key('lesson_review_pill'),
                text: small ? 'Review' : 'Quick Review',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.orangeShadow,
                fontSize: 12,
              ),
            ],
            if (_quietMode) ...[
              const SizedBox(width: 8),
              GestureDetector(
                key: const Key('lesson_quiet_pill'),
                onTap: () => _setQuietMode(false),
                child: StorybookPill(
                  text: small ? 'Quiet' : 'Quiet Mode',
                  backgroundColor: UITheme.skyTint,
                  textColor: UITheme.blueShadow,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(width: 8),
            StorybookPill(
              key: const Key('lesson_hearts_pill'),
              text: '♥ $_hearts',
              backgroundColor: const Color(0xFFFCECEC),
              textColor: UITheme.red,
              fontSize: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptCard(bool small, bool isMob) {
    final ex = currentExercise;
    final type = _currentType;
    final teach = _showingTeachCard;
    final prompt = teach ? 'Quick Guide — Look & listen before we practice!' : _s(ex['prompt']);
    final btnH = small ? 38.0 : (isMob ? 46.0 : 44.0);
    final fs = small ? 13.0 : (isMob ? 15.0 : 14.0);
    final btnPad = small
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 10);
    final stage = _cueStage;
    final buttons = <Widget>[];
    if (!teach) {
      if (_hasAudio(ex, type)) {
        buttons.add(StorybookButton(
          key: const Key('listen_again_btn'),
          label: _preparingPromptAudio
              ? 'Loading…'
              : (_hearPieceTypes.contains(type)
                  ? (small ? 'Hear' : 'Hear Piece')
                  : (small ? 'Listen' : 'Listen Again')),
          onPressed: _preparingPromptAudio
              ? null
              : () => _playPromptAudio(highlightFingering: _hearPieceTypes.contains(type)),
          fillColor: _preparingPromptAudio ? UITheme.orange : UITheme.blue,
          shadowColor: _preparingPromptAudio ? UITheme.orangeShadow : UITheme.blueShadow,
          fontSize: fs,
          radius: 12,
          height: btnH,
          padding: btnPad,
        ));
      }
      buttons.add(StorybookSoftButton(
        key: const Key('teacher_tip_btn'),
        label: small ? 'Tip' : 'Teacher Tip',
        onPressed: () => setState(() => _hintVisible = !_hintVisible),
        tintBg: UITheme.goldTint,
        textColor: UITheme.orangeShadow,
        fontSize: fs,
        radius: 12,
        height: btnH,
        padding: btnPad,
      ));
      if (_isKeyAnchorExercise(type)) {
        buttons.add(Tooltip(
          message: "Hear Do – Mi – Sol – Do in this exercise's home key before you sing",
          child: StorybookButton(
            key: const Key('key_anchor_btn'),
            label: small ? 'Key Anchor' : 'Key Anchor',
            onPressed: playKeyAnchor,
            fillColor: UITheme.yellow,
            shadowColor: UITheme.yellowShadow,
            textColor: UITheme.textDark,
            fontSize: fs,
            radius: 12,
            height: btnH,
            padding: btnPad,
          ),
        ));
      }
      if (_sightReadToggleTypes.contains(type) &&
          MusicTheory.getNotationMode(_instrumentId) != MusicTheory.notationPitchBarOnly) {
        buttons.add(buildCueStageButton(
          key: const Key('cue_stage_btn'),
          cueStage: stage,
          onPressed: _toggleSightReadingCues,
          guidedLabel: small ? 'Guided' : 'Cues: Guided',
          bridgeLabel: small ? 'Bridge' : 'Cues: Bridge (Black Ink)',
          sightReadLabel: small ? 'Sight-Read' : 'Sight-Read (Staff Only)',
          bridgeTint: UITheme.skyTint,
          bridgeFg: UITheme.blueShadow,
          guidedTint: UITheme.tintSurface(UITheme.purple),
          guidedFg: UITheme.purpleShadow,
          fontSize: fs,
          radius: 12,
          height: btnH,
          padding: btnPad,
        ));
      }
      if (_canToggleFingeringGuide(ex)) {
        final active = _showFingeringGuide;
        final exInst = _s(ex['instrument_id'], _instrumentId);
        buttons.add(StorybookSoftButton(
          key: const Key('fingering_guide_toggle_btn'),
          label: FingeringGuide.toggleLabelFor(exInst, showing: active, compact: small),
          onPressed: _toggleFingeringGuide,
          tintBg: active ? UITheme.sageTint : UITheme.bgSubtle,
          textColor: active ? UITheme.greenShadow : UITheme.textMuted,
          fontSize: fs,
          radius: 12,
          height: btnH,
          padding: btnPad,
        ));
      }
    }
    if (small) {
      return StorybookCard(
        key: const Key('lesson_prompt_card'),
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                MascotWidget(key: const Key('lesson_mascot'), mood: _mood, size: 42),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(prompt,
                      key: const Key('lesson_prompt_text'),
                      style: UITheme.displayStyle(size: 16.5, height: 1.2)),
                ),
              ],
            ),
            if (buttons.isNotEmpty) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: spacedWidgets(buttons, gap: 6, axis: Axis.horizontal),
                  ),
                ),
              ),
            ],
            if (_hintVisible && !teach) ...[
              const SizedBox(height: 6),
              Text(_hintText,
                  key: const Key('lesson_hint_text'),
                  style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted)),
            ],
          ],
        ),
      );
    }
    return StorybookCard(
      key: const Key('lesson_prompt_card'),
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          MascotWidget(key: const Key('lesson_mascot'), mood: _mood, size: isMob ? 56 : 76),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(prompt,
                    key: const Key('lesson_prompt_text'),
                    style: UITheme.displayStyle(size: isMob ? 19 : 21, height: 1.25)),
                if (buttons.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: buttons),
                ],
                if (_hintVisible && !teach) ...[
                  const SizedBox(height: 8),
                  Text(_hintText,
                      key: const Key('lesson_hint_text'),
                      style: UITheme.bodyStyle(size: 15, color: UITheme.textMuted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStageCard(bool small, bool isMob, double w) {
    final stageChildren = _buildStage(small, isMob, w);
    final children = <Widget>[
      if (_preparingPromptAudio && !_showingTeachCard)
        Center(
          child: audioLoadingBanner(
            label: _audioLoadLabel,
            progress: _audioLoadProgress,
            detail: _audioLoadDetail,
            onCancel: _cancelAudioPrep,
            compact: small,
          ),
        ),
      ...stageChildren,
    ];
    final gap = small ? 6.0 : 14.0;
    return StorybookCard(
      key: const Key('lesson_stage_card'),
      radius: small ? 16 : 20,
      padding: EdgeInsets.fromLTRB(
        small ? 8 : (isMob ? 10 : 22),
        small ? 8 : (isMob ? 12 : 20),
        small ? 8 : (isMob ? 10 : 22),
        small ? 8 : (isMob ? 14 : 22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: spacedWidgets(children, gap: gap),
      ),
    );
  }

  Widget _buildFeedback(bool small, bool isMob) {
    final ok = _feedbackCorrect;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_feedbackTitle,
            key: const Key('feedback_title'),
            style: UITheme.displayStyle(size: isMob ? 19 : 20, color: ok ? UITheme.greenShadow : UITheme.redShadow)),
        const SizedBox(height: 4),
        Text(_feedbackDetail,
            key: const Key('feedback_detail'),
            style: isMob ? UITheme.bodyBoldStyle(size: 18) : UITheme.bodyStyle(size: 15)),
      ],
    );
    final btn = StorybookButton(
      key: const Key('lesson_continue_btn'),
      label: 'CONTINUE',
      onPressed: _onContinue,
      fillColor: ok ? UITheme.green : UITheme.orange,
      shadowColor: ok ? UITheme.greenShadow : UITheme.orangeShadow,
      fontSize: 17,
      height: small ? 56 : 54,
      expand: small,
    );
    return Container(
      key: const Key('lesson_feedback_panel'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: small ? 12 : 24, vertical: small ? 10 : 14),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFEBF4EC) : const Color(0xFFF9EBEB),
        border: Border(top: BorderSide(color: ok ? UITheme.green : UITheme.red, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: small
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [text, const SizedBox(height: 10), btn])
            : Row(children: [
                Expanded(child: text),
                const SizedBox(width: 12),
                ConstrainedBox(constraints: const BoxConstraints(minWidth: 180), child: btn),
              ]),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Stage builders
  // ---------------------------------------------------------------------------

  Widget _label(String txt, {Color color = UITheme.textMuted, double size = 13, Key? key}) =>
      Text(txt, key: key, textAlign: TextAlign.center, style: UITheme.bodyStyle(size: size, color: color));

  Widget _banner(String txt, Color bg, Color fg, {Key? key, double size = 14}) => Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
        child: Text(txt, textAlign: TextAlign.center, style: UITheme.bodyBoldStyle(size: size, color: fg)),
      );

  Widget _slotPill(String text, Color bg, Color fg, {Key? key, double fs = 16}) => Container(
        key: key,
        constraints: const BoxConstraints(minWidth: 58, minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(text, style: UITheme.bodyBoldStyle(size: fs, color: fg)),
        ),
      );

  Widget _toneCoach() => ToneCoachPill(key: const Key('tone_coach_pill'), controller: _tone, autoHideWhenGood: true);

  Widget _micStatusBanner({
    required String inst,
    String targetLabel = '',
    double holdProgress = 0.0,
    bool preferFlats = false,
    bool compact = false,
    bool onlyWhenAttentionNeeded = false,
  }) {
    if (_quietMode || _usingFallback) return const SizedBox.shrink();
    final suppressed = _nowMs < _micIgnoreUntilMs || (_anchorMuteUntilMs > 0 && _nowMs < _anchorMuteUntilMs);
    return MicStatusPill(
      key: const Key('lesson_mic_status_pill'),
      instrumentId: inst,
      targetLabel: targetLabel,
      holdProgress: holdProgress,
      preferFlats: preferFlats,
      compact: compact,
      isSuppressedOverride: suppressed,
      onlyWhenAttentionNeeded: onlyWhenAttentionNeeded,
      onSkipDemo: () => _skipPromptAndListenNow(inst),
      onEnableMic: () => _skipPromptAndListenNow(inst),
    );
  }

  Widget _thinMeter({bool hideTargetName = false}) => PitchMeterWidget(
        key: const Key('thin_pitch_meter'),
        controller: _meter,
        thinMode: true,
        hideTargetName: hideTargetName,
      );

  /// Singing: 54px thin meter on small mobile, full 118px meter on tablet/desktop.
  Widget _voiceMeter(bool small, {bool hideTargetName = false}) => PitchMeterWidget(
        key: const Key('voice_pitch_meter'),
        controller: _meter,
        thinMode: small,
        hideTargetName: hideTargetName,
      );

  Widget _voiceLane(bool small) => VocalPitchLaneWidget(
        key: ValueKey('vocal_lane_$_exToken'),
        controller: _lane,
        height: small ? 220 : 215,
      );

  Widget _quietRoomButton(String label, VoidCallback onPressed, {bool expand = false, double? height}) {
    final h = height ?? (expand ? 50.0 : 44.0);
    final btn = StorybookSoftButton(
      key: const Key('quiet_room_btn'),
      label: label,
      onPressed: () {
        if (!_quietMode) _setQuietMode(true, rebuild: false);
        onPressed();
      },
      tintBg: UITheme.bgSubtle,
      textColor: UITheme.textDark,
      fontSize: expand ? 15 : 13.5,
      height: h,
      expand: expand,
    );
    return expand ? btn : Center(child: btn);
  }

  Widget _stepPillWrap({
    required int count,
    required int step,
    required String Function(int) labelFor,
    required Color activeColor,
    Key Function(int)? keyFor,
    double fontSize = 13,
  }) =>
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < count; i++)
            StorybookPill(
              key: keyFor?.call(i),
              text: labelFor(i),
              backgroundColor: i < step ? UITheme.green : (i == step ? activeColor : const Color(0xFFDCE4F0)),
              textColor: i <= step ? Colors.white : UITheme.textDark,
              fontSize: fontSize,
            ),
        ],
      );

  Widget _blowButton(String label, VoidCallback onPressed,
          {Key? key, double fontSize = 15, double height = 46}) =>
      Center(
        child: StorybookButton(
          key: key,
          label: label,
          onPressed: onPressed,
          fontSize: fontSize,
          height: height,
        ),
      );

  Widget _bowedStaffColumn(Widget staff, {bool hideTargetName = false, bool compact = false}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          staff,
          SizedBox(height: compact ? 6 : 10),
          _thinMeter(hideTargetName: hideTargetName),
          SizedBox(height: compact ? 4 : 10),
          _toneCoach(),
        ],
      );

  Widget _windInteractiveControls(String inst, {Key? blowKey, bool small = false}) => Wrap(
        alignment: WrapAlignment.center,
        spacing: small ? 6 : 8,
        runSpacing: small ? 6 : 8,
        children: [
          if (inst == MusicTheory.instrumentDizi) ...[
            StorybookSoftButton(
              key: const Key('dizi_overblow_btn'),
              label: small
                  ? (_diziOverblow ? 'Overblow' : 'Gentle')
                  : (_diziOverblow ? 'Breath: Overblow (High)' : 'Breath: Gentle (Mid)'),
              onPressed: () {
                setState(() => _diziOverblow = !_diziOverblow);
                _windKey.currentState?.setUserOverblow(_diziOverblow);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: 13,
              height: small ? 42 : 40,
            ),
            StorybookSoftButton(
              key: const Key('dizi_clear_holes_btn'),
              label: small ? 'Clear' : 'Clear Holes',
              onPressed: () {
                setState(() => _diziOverblow = false);
                _windKey.currentState?.clearUserFingering();
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.bgSubtle,
              textColor: UITheme.textDark,
              fontSize: 13,
              height: small ? 42 : 40,
            ),
          ],
          StorybookButton(
            key: blowKey,
            label: 'BLOW & CHECK',
            onPressed: () => _windKey.currentState?.blowAndCheck(),
            fontSize: 14,
            height: small ? 42 : 44,
          ),
        ],
      );

  Widget _frettedChordActions(
    String kind, {
    required Key confirmKey,
    required String confirmLabel,
    required VoidCallback onConfirm,
    double confirmFontSize = 16,
  }) =>
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          StorybookButton(
            key: const Key('strum_btn'),
            label: 'STRUM!',
            onPressed: () => _fretKey.currentState?.strumCurrent(),
            fillColor: kind == 'guitar' ? UITheme.orange : UITheme.teal,
            shadowColor: kind == 'guitar' ? UITheme.orangeShadow : UITheme.tealShadow,
            height: 48,
          ),
          StorybookButton(
            key: confirmKey,
            label: confirmLabel,
            onPressed: onConfirm,
            fontSize: confirmFontSize,
            height: 48,
          ),
        ],
      );

  Widget _virtualInstrumentToggleButton(
    String inst, {
    bool small = false,
    bool expand = false,
    double? height,
  }) {
    final showing = _showVirtualInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final h = height ?? (small ? 40.0 : 42.0);
    return StorybookSoftButton(
      key: const Key('virtual_instrument_toggle_btn'),
      label: FingeringGuide.virtualToggleLabelFor(
        inst,
        showing: showing,
        compact: small,
      ),
      onPressed: () {
        setState(() => _showVirtualInstrument = !_showVirtualInstrument);
        AudioEngine.instance.playSfx('tap');
      },
      tintBg: showing ? UITheme.skyTint : UITheme.tintSurface(mod.color, 0.86),
      textColor: showing ? UITheme.blueShadow : UITheme.darken(mod.color, 0.25),
      fontSize: small ? 13.0 : 13.5,
      radius: 12,
      height: h,
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 14, vertical: 6),
      expand: expand,
    );
  }

  Widget _virtualAndQuietRow({
    required String inst,
    required bool small,
    String? quietLabel,
    VoidCallback? onQuietPressed,
    double? height,
  }) {
    final h = height ?? (small ? 40.0 : 42.0);
    final vBtn = _virtualInstrumentToggleButton(
      inst,
      small: small,
      expand: small && onQuietPressed != null,
      height: h,
    );
    if (onQuietPressed == null) {
      return Center(child: vBtn);
    }
    final qLabel = quietLabel ?? (small ? 'Quiet Room' : 'Quiet Room: Play Note');
    if (small) {
      return Row(
        children: [
          Expanded(child: vBtn),
          const SizedBox(width: 6),
          Expanded(
            child: _quietRoomButton(qLabel, onQuietPressed, expand: true, height: h),
          ),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        vBtn,
        _quietRoomButton(qLabel, onQuietPressed, height: h),
      ],
    );
  }

  List<Widget> _buildStage(bool small, bool isMob, double w) {
    if (_exIndex >= _exercises.length) return const [];
    final ex = _exercises[_exIndex];
    if (_showingTeachCard) {
      final tc = Map<String, dynamic>.from(ex['teach_card'] as Map);
      return [
        LessonTeachCard(
          key: ValueKey('teach_$_exIndex'),
          teachCard: tc,
          exercise: ex,
          instrumentId: _instrumentId,
          colorStaff: _shouldColorStaff(ex),
          showMascot: false,
          wrapInCard: false,
          initialShowFingering: !_hideCues &&
              _cueStage != AppState.cueStageBridge &&
              !_isVoice &&
              !_isDailyPitch &&
              !_isSmartReview &&
              FingeringGuide.isEarlyUnit(_unitIndex),
          showFingeringToggle: !_isVoice && !_hideCues,
          onContinue: dismissTeachCard,
        ),
      ];
    }
    switch (_currentType) {
      case 'multiple_choice':
        return _stageMultipleChoice(ex, small, isMob, w);
      case 'staff_play_phrase':
        return _stagePhrase(ex, small, isMob, w);
      case 'piano_find':
        return _stagePianoFind(ex, isMob);
      case 'piano_chord_build':
        return _stagePianoChord(ex, small, isMob);
      case 'guitar_string_find':
      case 'ukulele_string_find':
        return _stageStringFind(ex, _currentType == 'guitar_string_find' ? 'guitar' : 'ukulele', small);
      case 'guitar_chord_build':
      case 'ukulele_chord_build':
        return _stageFrettedChord(ex, _currentType == 'guitar_chord_build' ? 'guitar' : 'ukulele', small);
      case 'chord_progression':
        return _stageChordProgression(ex, small, isMob);
      case 'scale_play':
        return _stageScale(ex, small, isMob);
      case 'bowed_play_along':
        return _stageBowed(ex, w, small);
      case 'wind_brass_play':
        return _stageWindBrass(ex, small);
      case 'rhythm_tap':
        return _stageRhythm(ex, small);
      case 'mic_pitch_match':
      case 'mic_melody_sing':
        return _stageMicPitch(ex, small);
      case 'mic_vocal_glide':
        return _stageVocalGlide(ex, small);
      case 'compose_melody':
        return _stageCompose(ex, small);
      case 'echo_play':
        return _stageEcho(ex, small, isMob);
      default:
        return [_label('Exercise type "$_currentType" coming soon — tap Continue!')];
    }
  }

  // --- Multiple choice ---
  List<Widget> _stageMultipleChoice(Map<String, dynamic> ex, bool small, bool isMob, double w) {
    final out = <Widget>[];
    final isVoice = MusicTheory.getNotationMode(_instrumentId) == MusicTheory.notationPitchBarOnly;
    final hasStaffData = ex.containsKey('staff_midis') || ex.containsKey('rhythm_symbol');
    // Strict 3-Tier Policy: Singing never shows a staff (rhythm cards are not pitch notation).
    if (hasStaffData && (!isVoice || ex.containsKey('rhythm_symbol'))) {
      final clef = _s(ex['staff_clef'], 'treble');
      final rsym = _s(ex['rhythm_symbol']);
      out.add(StaffWidget(
        key: const Key('mcq_staff'),
        midis: rsym.isEmpty ? _ints(ex['staff_midis']) : const [],
        durations: [for (final d in (ex['durations'] as List? ?? const [])) _d(d, 1.0)],
        clef: clef,
        keySignature: _s(ex['key_signature'], 'C'),
        timeSignature: _s(ex['time_signature']),
        preferFlats: ex['prefer_flats'] == true,
        colorNotes: _shouldColorStaff(ex),
        rhythmSymbol: rsym,
        height: clef == 'grand' ? 184 : (isMob ? 142 : 160),
      ));
    }
    if (ex['guitar_diagram'] != null) {
      out.add(buildFrettedBoard(
        instrumentId: MusicTheory.instrumentGuitar,
        mode: FretboardMode.diagramView,
        targetChord: _s(ex['guitar_diagram']),
        title: 'Tap to Strum!',
        height: 235,
      ));
    }
    if (ex['ukulele_diagram'] != null) {
      out.add(buildFrettedBoard(
        instrumentId: MusicTheory.instrumentUkulele,
        mode: FretboardMode.diagramView,
        targetChord: _s(ex['ukulele_diagram']),
        title: 'Tap to Strum Ukulele!',
        height: 235,
      ));
    }
    final choices = ex['choices'] is List ? [for (final c in ex['choices'] as List) '$c'] : <String>[];
    final correctIdx = _i(ex['correct_index']);
    final cols = choices.length >= 3 && w >= LessonSessionScreen.smallMobileBreakpoint ? 2 : 1;
    final btnH = small ? 54.0 : (isMob ? 58.0 : 68.0);
    Widget choiceBtn(int i) {
      final picked = _mcqPicked == i;
      if (picked) {
        final good = i == correctIdx;
        return StorybookButton(
          key: Key('mcq_choice_$i'),
          label: choices[i],
          onPressed: () {},
          fillColor: good ? UITheme.green : UITheme.red,
          shadowColor: good ? UITheme.greenShadow : UITheme.redShadow,
          fontSize: 17,
          height: btnH,
          expand: true,
        );
      }
      return StorybookOutlineButton(
        key: Key('mcq_choice_$i'),
        label: choices[i],
        onPressed: () => _onMcqPick(i, ex),
        fontSize: 17,
        height: btnH,
        expand: true,
      );
    }

    out.add(KeyedSubtree(
      key: const Key('mcq_grid'),
      child: storybookGrid([for (var i = 0; i < choices.length; i++) choiceBtn(i)], cols, hGap: 12, vGap: 12),
    ));
    return out;
  }

  // --- Piano widget factory ---
  Widget _piano({
    required int start,
    required int end,
    required double height,
    bool multi = false,
    bool labels = true,
    List<int>? guides,
    Map<int, Object>? fingerHints,
    ValueChanged<int>? onPressed,
    ValueChanged<Set<int>>? onSelection,
    Key? key,
  }) {
    return PianoWidget(
      key: key ?? ValueKey('piano_$_exToken'),
      startMidi: start,
      endMidi: end,
      colorKeys: AppState.instance.shouldUseColorNotes,
      showLabels: labels,
      multiSelectMode: multi,
      guideMidis: guides ?? (_effectiveShowFingering ? _pianoGuides : const []),
      selectedMidis: multi ? _pianoSelected : null,
      highlightCorrect: _hlCorrect,
      highlightWrong: _hlWrong,
      fingerHints: fingerHints ?? (_effectiveShowFingering ? _fingerHints : const {}),
      onNotePressed: onPressed,
      onSelectionChanged: onSelection,
      keyboardInputEnabled: true,
      height: height,
    );
  }

  // --- Play-from-staff phrase ---
  List<Widget> _stagePhrase(Map<String, dynamic> ex, bool small, bool isMob, double w) {
    final out = <Widget>[];
    final mod = InstrumentRegistry.getModule(_phraseInst);
    final clef = _s(ex['clef'] ?? ex['staff_clef'], mod.defaultClef);
    final keySig = _s(
      ex['key_signature'],
      _phraseInst == MusicTheory.instrumentDizi
          ? 'D'
          : (_phraseInst == MusicTheory.instrumentTrumpet ? 'Bb' : 'C'),
    );
    final pf = _preferFlatsFor(ex, _phraseInst, keySig);
    final timeSig = _s(ex['time_signature'], '4/4');
    final nmode = MusicTheory.getNotationMode(_phraseInst);
    final noteNo = math.min(_phraseStep + 1, _phraseNotes.length);

    final meta = <Widget>[
      StorybookPill(
        key: const Key('phrase_progress_pill'),
        text: 'Note $noteNo / ${_phraseNotes.length}',
        backgroundColor: UITheme.skyTint,
        textColor: UITheme.blueShadow,
      ),
      if (keySig != 'C' && MusicTheory.keySignatures.containsKey(keySig))
        StorybookPill(
          text: 'Key: ${MusicTheory.keySignatures[keySig]!['label'] ?? keySig}',
          backgroundColor: UITheme.goldTint,
          textColor: UITheme.orangeShadow,
          fontSize: 12,
        ),
      if (nmode != MusicTheory.notationPitchBarOnly) ...[
        Tooltip(
          message: 'Optional metronome pulse — timing feedback never costs hearts!',
          child: _phraseBeatOn
              ? StorybookButton(
                  key: const Key('beat_guide_btn'),
                  label: 'Beat Guide: ON (${LessonSessionScreen.phraseBeatBpm.toInt()} BPM)',
                  onPressed: () => setPhraseBeatGuide(false),
                  fillColor: UITheme.yellow,
                  shadowColor: UITheme.yellowShadow,
                  textColor: UITheme.textDark,
                  fontSize: 14,
                  radius: 14,
                  height: 44,
                )
              : StorybookSoftButton(
                  key: const Key('beat_guide_btn'),
                  label: 'Beat Guide: OFF',
                  onPressed: () => setPhraseBeatGuide(true),
                  tintBg: UITheme.bgSubtle,
                  textColor: UITheme.textMuted,
                  height: 44,
                ),
        ),
        if (_phraseBeatOn)
          StorybookPill(
            key: const Key('beat_timing_chip'),
            text: _phraseChip,
            backgroundColor: _phraseChipBg,
            textColor: _phraseChipFg,
          ),
      ],
    ];
    out.add(Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 6, children: meta));

    final previewing = isPreviewingFingering;
    final activeStep = _previewStepIdx >= 0 ? _previewStepIdx : _phraseStep;
    final showFingering = _effectiveShowFingering;
    final staff = StaffWidget(
      key: const Key('phrase_staff'),
      midis: _phraseNotes,
      durations: _phraseDurs,
      clef: clef,
      keySignature: keySig,
      timeSignature: timeSig,
      preferFlats: pf,
      displayOctaveShift: mod.writtenStaffMidiOffset,
      colorNotes: _shouldColorStaff(ex),
      showNoteNames: showFingering,
      highlightIndex: activeStep < _phraseNotes.length ? activeStep : -1,
      completedCount: _phraseStep,
      height: clef == 'grand' ? 184 : (isMob ? 146 : 166),
    );

    if (nmode == MusicTheory.notationPitchBarOnly) {
      // Tier 3: Singing ONLY -> vocal pitch lane + meter (NO staff!)
      out.add(_voiceLane(small));
      out.add(_micStatusBanner(inst: _phraseInst, compact: small, onlyWhenAttentionNeeded: true));
      out.add(_voiceMeter(small));
      out.add(_toneCoach());
      out.add(_quietRoomButton('Quiet Room: Tap Current Note', _quietTapPhraseNote, expand: true));
      return out;
    }

    final cur = _previewMidi >= 0
        ? _previewMidi
        : (_phraseStep < _phraseNotes.length ? _phraseNotes[_phraseStep] : _phraseNotes.last);
    final showVirtual = _isVirtualInstrumentVisible(_phraseInst);
    void quietPlayPhraseNote() {
      if (_phraseActive && _phraseStep < _phraseNotes.length) {
        final m = _phraseNotes[_phraseStep];
        AudioEngine.instance.playNote(m, duration: 0.75, timbre: _phraseInst, volume: 0.85);
        _onPhraseNoteInput(m, 'tap');
      }
    }

    if (nmode == MusicTheory.notationStaffAndThinPitch) {
      final isOta = _phraseInst == MusicTheory.instrumentOtamatone;
      final left = _bowedStaffColumn(staff, hideTargetName: !showFingering, compact: small);
      if (!showVirtual) {
        out.add(left);
        out.add(_micStatusBanner(
          inst: _phraseInst,
          targetLabel: showFingering ? _fn(cur, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _phraseNotes.length)}',
          holdProgress: (_phraseMicHold / 0.25).clamp(0.0, 1.0),
          preferFlats: pf,
          compact: small,
        ));
        if (showFingering && !_hideCues) {
          out.add(FingeringGuideStrip(
            midis: _phraseNotes,
            activeIndex: activeStep.clamp(0, math.max(0, _phraseNotes.length - 1)),
            instrumentId: _phraseInst,
            preferFlats: pf,
            compact: small,
          ));
        }
        out.add(_label(_phraseStatus, key: const Key('phrase_status')));
        if (!_hideCues) {
          out.add(_virtualAndQuietRow(
            inst: _phraseInst,
            small: small,
            quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Highlighted Note',
            onQuietPressed: quietPlayPhraseNote,
          ));
        } else {
          out.add(_quietRoomButton('Quiet Room: Play Highlighted Note', quietPlayPhraseNote));
        }
        return out;
      }
      final board = isOta
          ? OtamatoneWidget(
              key: ValueKey('phrase_otamatone_$_exToken'),
              targetMidi: cur,
              liveMidiFloat: _liveMidiF,
              liveDetected: _liveDetected,
              showNoteGuides: showFingering,
              sightReadMode: !showFingering,
              onNoteTapped: (m) {
                _cancelPreviewHighlight();
                _onPhraseNoteInput(m, 'tap');
              },
              height: small ? 164 : 182,
            )
          : BowedStringWidget(
              key: ValueKey('phrase_bowed_$_exToken'),
              instrumentId: _phraseInst,
              targetMidi: cur,
              liveMidiFloat: _liveMidiF,
              liveDetected: _liveDetected,
              showFingerTapes: showFingering,
              sightReadMode: !showFingering,
              onNoteTapped: (m) {
                _cancelPreviewHighlight();
                _onPhraseNoteInput(m, 'tap');
              },
              height: small ? 188 : 240,
            );
      if (isOta) {
        out.add(left);
        out.add(board);
      } else {
        out.add(responsiveSplit(
          stacked: w < 720,
          primary: left,
          secondary: board,
          gap: 14,
          primaryFlex: 125,
          secondaryFlex: 85,
          rowAlignment: CrossAxisAlignment.start,
        ));
      }
      out.add(_label(_phraseStatus, key: const Key('phrase_status')));
      if (_shouldCollapseVirtualByDefault(_phraseInst)) {
        out.add(_virtualAndQuietRow(
          inst: _phraseInst,
          small: small,
          quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Highlighted Note',
          onQuietPressed: quietPlayPhraseNote,
        ));
      } else {
        out.add(_quietRoomButton('Quiet Room: Play Highlighted Note', quietPlayPhraseNote));
      }
      return out;
    }

    // Tier 1: set-pitch instruments -> black-ink staff ONLY (no pitch bar!)
    out.add(staff);
    if (!_isKeyboardInst(_phraseInst) || _pianoMicRequested()) {
      out.add(_micStatusBanner(
        inst: _phraseInst,
        targetLabel: showFingering ? _fn(cur, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _phraseNotes.length)}',
        holdProgress: (_phraseMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
    }
    out.add(_toneCoach());
    out.add(_label(_phraseStatus,
        key: const Key('phrase_status'), color: _hideCues ? UITheme.purpleShadow : UITheme.textMuted));
    if (_hideCues) return out;
    final inst = _phraseInst;
    if (!showVirtual) {
      if (showFingering) {
        out.add(FingeringGuideStrip(
          midis: _phraseNotes,
          activeIndex: activeStep.clamp(0, math.max(0, _phraseNotes.length - 1)),
          instrumentId: inst,
          preferFlats: pf,
          compact: small,
        ));
      }
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: _isAcousticMicFirst(inst) ? quietPlayPhraseNote : null,
      ));
      return out;
    }
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final isG = inst == MusicTheory.instrumentGuitar;
      final sf = _i(ex['start_fret'], 1);
      final nf = _neededNumFrets(inst, _phraseNotes, startFret: sf, minFrets: _i(ex['num_frets'], 5));
      out.add(buildFrettedBoard(
        key: ValueKey('phrase_fret_$_exToken'),
        instrumentId: inst,
        mode: FretboardMode.freePlay,
        guideMidi: showFingering && cur >= 0 ? cur : null,
        showStringNames: showFingering,
        startFret: sf,
        numFrets: nf,
        title: isG
            ? 'Read the staff above & tap the matching Guitar fret!'
            : 'Read the staff above & tap the matching Ukulele fret!',
        onStringFretTapped: (s, f, m) {
          _cancelPreviewHighlight();
          _onPhraseNoteInput(m, 'tap');
        },
        height: nf > 7 ? 300 : (nf > 4 ? 265 : 236),
      ));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
    } else if (inst == MusicTheory.instrumentFlute || inst == MusicTheory.instrumentDizi) {
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: inst,
        targetMidi: cur,
        interactiveMode: !previewing,
        showFingering: showFingering,
        onFingeringSubmitted: (matched, detail) {
          if (_answered || !_phraseActive || _phraseStep >= _phraseNotes.length) return;
          final c = _phraseNotes[_phraseStep];
          if (matched) {
            _onPhraseNoteInput(c, 'tap');
          } else {
            AppState.instance.recordNoteAttempt(c, false, instrumentId: _instrumentId);
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'thinking';
              _phraseStatus = 'Check the fingering (${detail['hint_label'] ?? ''}) and tap Blow again!';
            });
          }
        },
        height: small ? 184 : 168,
      ));
      out.add(_windInteractiveControls(inst, blowKey: const Key('blow_check_btn'), small: small));
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayPhraseNote,
      ));
    } else if (inst == MusicTheory.instrumentTrumpet) {
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: previewing ? TrumpetValveWidget.modeDiagram : TrumpetValveWidget.modeInteractive,
        showGuide: showFingering,
        hideTargetName: !showFingering,
        autoPlayAudio: false,
        onNoteBlown: (m, v) {
          if (_answered || !_phraseActive) return;
          final st = _trumpetKey.currentState;
          if (st != null && st.matchesTarget()) {
            AudioEngine.instance.playNote(m, duration: 0.85, timbre: 'trumpet', volume: 0.88);
            _onPhraseNoteInput(m, 'tap');
          } else {
            AppState.instance.recordNoteAttempt(_phraseNotes[_phraseStep], false, instrumentId: _instrumentId);
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'oops';
              _phraseStatus = showFingering
                  ? 'Check the brass valves (${MusicTheory.trumpetValves(_phraseNotes[_phraseStep])['combo']}) and try again!'
                  : 'Not quite — read the note on the staff and try another valve combo!';
            });
          }
        },
        height: small ? 150 : 168,
      ));
      out.add(_blowButton('BLOW TRUMPET & CHECK', () => _trumpetKey.currentState?.blowCurrent(),
          key: const Key('blow_check_btn'), height: small ? 42 : 46));
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayPhraseNote,
      ));
    } else {
      final lo = _phraseNotes.reduce(math.min);
      final hi = _phraseNotes.reduce(math.max);
      var ps = 60;
      var pe = 76;
      if (lo < 60) {
        ps = (lo - lo % 12).clamp(36, 60);
        pe = math.max(ps + 16, hi + 4).clamp(60, 84);
      } else if (hi > 76) {
        pe = (hi + 4).clamp(76, 88);
        ps = (pe - 16).clamp(48, 60);
      }
      final phraseFingers = showFingering
          ? (_fingerHints.isNotEmpty
              ? _fingerHints
              : _pianoFingerHintsForNotes(_phraseNotes, ex, inst))
          : const <int, Object>{};
      out.add(_piano(
        start: ps,
        end: pe,
        height: isMob ? 174 : 212,
        labels: showFingering,
        guides: showFingering && cur >= 0 ? [cur] : const [],
        fingerHints: phraseFingers,
        onPressed: (m) {
          _cancelPreviewHighlight();
          _onPhraseNoteInput(m, 'tap');
        },
      ));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
    }
    return out;
  }

  // --- Piano find ---
  List<Widget> _stagePianoFind(Map<String, dynamic> ex, bool isMob) {
    final target = _i(ex['target_midi'], 60);
    final earOnly = ex['ear_only'] == true;
    final ps = _i(ex['piano_start_midi'], 60);
    final pe = _i(ex['piano_end_midi'], 76);
    final showFingering = !earOnly && _effectiveShowFingering;
    final out = <Widget>[];
    if (_hideCues && !earOnly) {
      final clef = (ps < 60 || target < 60) ? 'grand' : 'treble';
      out.add(StaffWidget(
        key: const Key('sight_read_staff'),
        midis: [target],
        clef: clef,
        colorNotes: false,
        height: clef == 'grand' ? 184 : 156,
      ));
      out.add(_label(
          'Sight-Read Mode: On-screen keyboard hidden! Read the note on the staff and play via Mic, USB/Bluetooth MIDI, or PC keyboard (A–L).',
          color: UITheme.purpleShadow));
      out.add(_micStatusBanner(
        inst: _instrumentId,
        targetLabel: 'Staff Note',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        compact: isMob,
      ));
      out.add(_toneCoach());
      return out;
    }
    if (!earOnly && !_isVirtualInstrumentVisible(_instrumentId)) {
      final clef = (ps < 60 || target < 60) ? 'grand' : 'treble';
      out.add(StaffWidget(
        key: const Key('piano_find_staff'),
        midis: [target],
        clef: clef,
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        height: clef == 'grand' ? 174 : 148,
      ));
      if (AppState.instance.practiceInputMode == AppState.practiceModeMic) {
        out.add(_micStatusBanner(
          inst: _instrumentId,
          targetLabel: showFingering ? _fn(target) : 'Staff Note',
          holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
          compact: isMob,
        ));
      } else {
        out.add(_label('USB / Bluetooth MIDI Ready — play the note on your keyboard!',
            color: UITheme.greenShadow));
      }
      out.add(_toneCoach());
      if (showFingering) {
        out.add(FingeringGuideStrip(
          midis: [target],
          activeIndex: 0,
          instrumentId: _instrumentId,
          compact: isMob,
        ));
      }
      out.add(Center(child: _virtualInstrumentToggleButton(_instrumentId, small: isMob)));
      return out;
    }
    if (!earOnly && AppState.instance.practiceInputMode == AppState.practiceModeMic) {
      out.add(_micStatusBanner(
        inst: _instrumentId,
        targetLabel: showFingering ? _fn(target) : 'Staff Note',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        compact: isMob,
      ));
    }
    out.add(_piano(
      start: ps,
      end: pe,
      height: isMob ? 182 : 230,
      labels: showFingering,
      guides: showFingering ? _pianoGuides : const [],
      onPressed: (m) => _checkPianoFind(m, ex),
    ));
    if (!earOnly && _shouldCollapseVirtualByDefault(_instrumentId)) {
      out.add(Center(child: _virtualInstrumentToggleButton(_instrumentId, small: isMob)));
    }
    return out;
  }

  // --- Chord slot strip ---
  Widget _chordSlotStrip(bool small) {
    final input = _currentChordInput(_pianoSelected);
    final user = {for (final m in input) MusicTheory.posMod(m, 12)};
    final fs = small ? 15.0 : 16.0;
    final pills = <Widget>[];
    for (var i = 0; i < _chordTargetPcs.length; i++) {
      final name = _fn(_chordTargetMidis[i]);
      if (user.contains(_chordTargetPcs[i])) {
        pills.add(_slotPill('$name ✓', UITheme.green, Colors.white, key: Key('chord_slot_$i'), fs: fs));
      } else {
        pills.add(_slotPill(_chordShowSlotNames ? '$name ?' : '?', const Color(0xFFEFE6D4), UITheme.textDark,
            key: Key('chord_slot_$i'), fs: fs));
      }
    }
    final extras = [for (final pc in user) if (!_chordTargetPcs.contains(pc)) MusicTheory.midiToNoteName(60 + pc)];
    if (extras.isNotEmpty) {
      pills.add(_slotPill('Extra: ${extras.join(', ')} ✗', const Color(0xFFF6DADA), UITheme.redShadow, fs: 13));
    } else if (_chordTargetMidis.isNotEmpty && input.isNotEmpty) {
      final sym = _currentChordSymbol(currentExercise);
      if (_isSlashInversion(sym) &&
          LessonSessionScreen.pianoMatchesChord(input, _chordTargetMidis) &&
          !LessonSessionScreen.pianoMatchesChord(input, _chordTargetMidis, requireBassInversion: true)) {
        final bass = MusicTheory.midiToNoteName(_chordTargetMidis.reduce(math.min));
        final disp = LessonSessionScreen.formatChordSymbol(sym);
        pills.add(_slotPill('Put $bass lowest for $disp!', UITheme.goldTint, UITheme.orangeShadow, fs: 13));
      }
    }
    if (_chordSlotsClear) {
      pills.add(Tooltip(
        message: 'Clear all selected keys',
        child: StorybookSoftButton(
          key: const Key('chord_clear_btn'),
          label: 'Clear',
          onPressed: _clearChordSelection,
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          radius: 19,
          height: 38,
        ),
      ));
    }
    return Wrap(
      key: const Key('chord_slot_strip'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: pills,
    );
  }

  Widget _chordMicBanner() => Column(
        key: const Key('chord_mic_banner'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _banner(
            'Real Instrument Mic: Roll/arpeggiate the chord notes one by one (low → high)!',
            UITheme.tintSurface(UITheme.purple),
            UITheme.purpleShadow,
          ),
          const SizedBox(height: 6),
          _micStatusBanner(inst: _instrumentId),
        ],
      );

  // --- Piano chord build ---
  List<Widget> _stagePianoChord(Map<String, dynamic> ex, bool small, bool isMob) {
    final targets = _ints(ex['target_midis']);
    final lo = targets.isEmpty ? 60 : targets.reduce(math.min);
    final (ps, pe) = _chordPianoRange(targets);
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(_instrumentId);
    final out = <Widget>[
      StaffWidget(
        key: const Key('chord_staff'),
        midis: targets,
        clef: lo < 57 ? 'grand' : 'treble',
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        stackedChord: true,
        height: lo < 57 ? 184 : (isMob ? 124 : 148),
      ),
      _chordSlotStrip(small),
      if (_chordMicActive) _chordMicBanner(),
    ];
    if (!_hideCues && !showVirtual) {
      if (showFingering && targets.isNotEmpty) {
        out.add(FingeringGuideStrip(
          midis: targets,
          instrumentId: _instrumentId,
          compact: small,
        ));
      }
      out.add(Center(child: _virtualInstrumentToggleButton(_instrumentId, small: small)));
      return out;
    }
    if (!_hideCues) {
      out.add(_piano(
        start: ps,
        end: pe,
        height: isMob ? 178 : 220,
        multi: true,
        labels: showFingering,
        guides: showFingering ? _pianoGuides : const [],
        fingerHints: showFingering ? _fingerHints : const {},
        onSelection: _onChordSelectionLive,
      ));
    }
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
      StorybookOutlineButton(
        key: const Key('play_my_keys_btn'),
        label: 'Play My Keys',
        onPressed: () {
          if (_pianoSelected.isNotEmpty) {
            AudioEngine.instance.playChord(_pianoSelected, duration: 1.3, strumStep: 0.03);
          }
        },
        borderColor: UITheme.blue,
        textColor: UITheme.blueShadow,
        height: 48,
      ),
      StorybookButton(
        key: const Key('check_chord_btn'),
        label: 'CHECK CHORD',
        onPressed: () => _checkPianoChord(ex),
        height: 48,
      ),
    ]));
    if (!_hideCues && _shouldCollapseVirtualByDefault(_instrumentId)) {
      out.add(Center(child: _virtualInstrumentToggleButton(_instrumentId, small: small)));
    }
    return out;
  }

  // --- String find ---
  List<Widget> _stageStringFind(Map<String, dynamic> ex, String kind, bool small) {
    final target = _i(ex['target_string']);
    final targetFret = _i(ex['target_fret'], 0);
    final inst = kind == 'guitar' ? MusicTheory.instrumentGuitar : MusicTheory.instrumentUkulele;
    final opens = kind == 'guitar' ? MusicTheory.guitarOpenMidi : MusicTheory.ukuleleOpenMidi;
    final targetMidi = opens[target.clamp(0, opens.length - 1)] + targetFret;
    final names = kind == 'guitar' ? MusicTheory.guitarStringNames : MusicTheory.ukuleleStringNames;
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(inst);
    if (!showVirtual) {
      final out = <Widget>[
        StaffWidget(
          key: const Key('string_find_staff'),
          midis: [targetMidi],
          clef: 'treble',
          displayOctaveShift: InstrumentRegistry.getModule(inst).writtenStaffMidiOffset,
          colorNotes: _shouldColorStaff(ex),
          showNoteNames: showFingering,
          height: small ? 124 : 144,
        ),
        if (AppState.instance.practiceInputMode == AppState.practiceModeMic)
          _micStatusBanner(
            inst: inst,
            targetLabel: showFingering ? _fn(targetMidi) : 'Target String',
            holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
            compact: small,
          ),
        _toneCoach(),
        if (showFingering && !_hideCues)
          FingeringGuideStrip(
            midis: [targetMidi],
            activeIndex: 0,
            instrumentId: inst,
            compact: small,
          ),
        if (!_hideCues) Center(child: _virtualInstrumentToggleButton(inst, small: small)),
      ];
      return out;
    }
    void onTap(int s, int f, int m) {
      if (_answered) return;
      setState(() => _highlightString = target);
      final tName = target < names.length ? names[target] : '?';
      final sName = s < names.length ? names[s] : '?';
      if (s == target && f == targetFret) {
        final detail = targetFret == 0
            ? "Nailed it! That's the open $tName string!"
            : "Nailed it! That's the $tName string at Fret $targetFret!";
        handleAnswer(true, detail);
      } else if (s == target && f != targetFret) {
        final want = targetFret == 0 ? 'open (above the nut)' : 'at Fret $targetFret';
        final tapped = f == 0 ? 'open' : 'Fret $f';
        handleAnswer(false, 'Right string ($tName), wrong fret ($tapped) — pluck it $want!');
      } else {
        handleAnswer(false, 'That was the $sName string — the glowing green one is $tName!');
      }
    }

    return [
      if (AppState.instance.practiceInputMode == AppState.practiceModeMic)
        _micStatusBanner(
          inst: inst,
          targetLabel: showFingering ? _fn(targetMidi) : 'Target String',
          holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
          compact: small,
        ),
      buildFrettedBoard(
        key: ValueKey('string_find_$_exToken'),
        instrumentId: inst,
        mode: FretboardMode.stringFind,
        highlightString: _highlightString,
        showStringNames: showFingering,
        title: kind == 'guitar'
            ? 'Tap above the nut to pluck an open string!'
            : 'Tap above the nut to pluck an open ukulele string!',
        onStringFretTapped: onTap,
        height: kind == 'guitar' ? 260 : 255,
      ),
      if (_shouldCollapseVirtualByDefault(inst))
        Center(child: _virtualInstrumentToggleButton(inst, small: small)),
    ];
  }

  Widget _fretted(
    String kind,
    String chord, {
    required bool hideGuide,
    List<int> anchorStrings = const <int>[],
    List<int>? frets,
    ValueChanged<List<int>>? onChanged,
    ValueChanged<List<int>>? onStrummed,
    double height = 260,
  }) {
    final n = kind == 'guitar' ? 6 : 4;
    final anchors = hideGuide ? const <int>{} : anchorStrings.toSet();
    final guides = hideGuide ? List<int>.filled(n, -1) : null;
    if (kind == 'ukulele') {
      return UkuleleFretboardWidget(
        key: _fretKey,
        mode: FretboardMode.chordBuild,
        targetChord: chord,
        frets: frets,
        guideFrets: guides,
        anchorStrings: anchors,
        onFretsChanged: onChanged,
        onStrummed: onStrummed,
        height: height,
      );
    }
    return GuitarFretboardWidget(
      key: _fretKey,
      mode: FretboardMode.chordBuild,
      targetChord: chord,
      frets: frets,
      guideFrets: guides,
      anchorStrings: anchors,
      onFretsChanged: onChanged,
      onStrummed: onStrummed,
      height: height,
    );
  }

  // --- Guitar / Ukulele chord build ---
  List<Widget> _stageFrettedChord(Map<String, dynamic> ex, String kind, bool small) {
    final sym = _s(ex['chord_symbol']);
    final inst = kind == 'guitar' ? MusicTheory.instrumentGuitar : MusicTheory.instrumentUkulele;
    final showGuide = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(inst);
    if (!showVirtual) {
      final chordMidis = kind == 'guitar'
          ? MusicTheory.guitarChordMidis(sym)
          : MusicTheory.ukuleleChordMidis(sym);
      return [
        if (chordMidis.isNotEmpty)
          StaffWidget(
            key: const Key('fretted_chord_staff'),
            midis: chordMidis,
            clef: 'treble',
            displayOctaveShift: InstrumentRegistry.getModule(inst).writtenStaffMidiOffset,
            colorNotes: _shouldColorStaff(ex),
            showNoteNames: showGuide,
            stackedChord: true,
            height: small ? 124 : 144,
          ),
        if (_hasChordSlots) _chordSlotStrip(small),
        if (_chordMicActive) _chordMicBanner(),
        if (showGuide && !_hideCues && chordMidis.isNotEmpty)
          FingeringGuideStrip(
            midis: chordMidis,
            instrumentId: inst,
            compact: small,
          ),
        if (!_hideCues) Center(child: _virtualInstrumentToggleButton(inst, small: small)),
      ];
    }
    return [
      if (_hasChordSlots) _chordSlotStrip(small),
      if (_chordMicActive) _chordMicBanner(),
      _fretted(
        kind,
        sym,
        hideGuide: !showGuide,
        onStrummed: (_) {
          if (_answered) return;
          final st = _fretKey.currentState;
          if (st != null && st.matchesChord(sym)) {
            _checkFrettedChord(ex, kind, alreadyStrummed: true);
          }
        },
        height: kind == 'guitar' ? 265 : 260,
      ),
      _frettedChordActions(kind,
          confirmKey: const Key('check_chord_btn'),
          confirmLabel: 'Strum & Check',
          onConfirm: () => _checkFrettedChord(ex, kind)),
      if (_shouldCollapseVirtualByDefault(inst))
        Center(child: _virtualInstrumentToggleButton(inst, small: small)),
    ];
  }

  // --- Chord progression ---
  List<Widget> _stageChordProgression(Map<String, dynamic> ex, bool small, bool isMob) {
    final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
    final out = <Widget>[];
    final previewing = isPreviewingFingering;
    final activeComboIdx = _previewStepIdx >= 0 ? _previewStepIdx : _comboStep;
    final stepper = <Widget>[];
    for (var i = 0; i < _comboChords.length; i++) {
      final done = i < _comboStep;
      final active = i == activeComboIdx;
      stepper.add(_slotPill(
        LessonSessionScreen.formatChordSymbol(_comboChords[i]),
        active ? UITheme.blue : (done ? UITheme.green : const Color(0xFFCBD5E4)),
        done || active ? Colors.white : UITheme.textDark,
        key: Key('combo_pill_$i'),
        fs: 15,
      ));
      if (i < _comboChords.length - 1) {
        stepper.add(Text('→', style: UITheme.bodyStyle(size: 15, color: UITheme.textMuted)));
      }
    }
    stepper.add(StorybookOutlineButton(
      key: const Key('combo_metronome_btn'),
      label: _comboMetroOn ? 'Metronome: ON (${_comboBpm.toInt()} BPM)' : 'Metronome: OFF',
      onPressed: () {
        setState(() {
          _comboMetroOn = !_comboMetroOn;
          _comboMetroAccum = 0.0;
        });
        if (_comboMetroOn) _ensureTicker();
      },
      borderColor: UITheme.orange,
      textColor: UITheme.orangeShadow,
      fontSize: 14,
      height: 42,
    ));
    out.add(Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: stepper));

    final cur = _previewChord.isNotEmpty
        ? _previewChord
        : (_comboStep < _comboChords.length ? _comboChords[_comboStep] : _comboChords.last);
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(inst);
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final kind = inst == MusicTheory.instrumentGuitar ? 'guitar' : 'ukulele';
      final tip = _comboStep + 1 < _comboChords.length
          ? LessonSessionScreen.anchorTipText(inst, cur, _comboChords[_comboStep + 1])
          : '';
      final anchors = _comboStep + 1 < _comboChords.length
          ? LessonSessionScreen.anchorStringsBetween(inst, cur, _comboChords[_comboStep + 1])
          : const <int>[];
      if (tip.isNotEmpty && showFingering) {
        out.add(_banner(tip, UITheme.goldTint, UITheme.orangeShadow, key: const Key('anchor_tip')));
      }
      if (_hasChordSlots) out.add(_chordSlotStrip(small));
      if (_chordMicActive) out.add(_chordMicBanner());
      if (!showVirtual) {
        final curMidis = kind == 'guitar'
            ? MusicTheory.guitarChordMidis(cur)
            : MusicTheory.ukuleleChordMidis(cur);
        if (showFingering && !_hideCues && curMidis.isNotEmpty) {
          out.add(FingeringGuideStrip(
            midis: curMidis,
            instrumentId: inst,
            compact: small,
          ));
        }
        if (!_hideCues) {
          out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
        }
        return out;
      }
      out.add(_fretted(
        kind,
        cur,
        hideGuide: !showFingering,
        anchorStrings: anchors,
        frets: previewing ? null : _comboFrets,
        onChanged: (frets) {
          _cancelPreviewHighlight();
          _onFrettedShapeChanged(inst, frets);
        },
        height: kind == 'guitar' ? 250 : 245,
      ));
      out.add(_frettedChordActions(kind,
          confirmKey: const Key('combo_next_btn'),
          confirmLabel: 'PLAY CHORD & SWITCH',
          confirmFontSize: 15,
          onConfirm: () {
            _cancelPreviewHighlight();
            _comboCheckAndSwitch(inst);
          }));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
      return out;
    }
    out.add(_chordSlotStrip(small));
    if (_chordMicActive) out.add(_chordMicBanner());
    if (!_hideCues && !showVirtual) {
      final curMidis = _pianoChordMidis(cur);
      if (showFingering && curMidis.isNotEmpty) {
        out.add(FingeringGuideStrip(
          midis: curMidis,
          instrumentId: inst,
          compact: small,
        ));
      }
      out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      return out;
    }
    if (!_hideCues) {
      final allMidis = <int>[
        for (final sym in _comboChords) ..._pianoChordMidis(sym),
      ];
      final (ps, pe) = _chordPianoRange(allMidis);
      out.add(_piano(
        key: ValueKey('piano_${_exToken}_combo'),
        start: ps,
        end: pe,
        height: isMob ? 178 : 215,
        multi: true,
        labels: showFingering,
        guides: previewing && _previewChord.isNotEmpty
            ? _pianoChordMidis(_previewChord)
            : (showFingering ? _pianoGuides : const []),
        fingerHints: showFingering ? _fingerHints : const {},
        onSelection: (sel) {
          _cancelPreviewHighlight();
          _onChordSelectionLive(sel);
        },
      ));
    }
    out.add(Center(
      child: StorybookButton(
        key: const Key('combo_next_btn'),
        label: 'PLAY CHORD & NEXT',
        onPressed: () => _comboCheckAndSwitch(inst),
        height: 48,
      ),
    ));
    if (!_hideCues && _shouldCollapseVirtualByDefault(inst)) {
      out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
    }
    return out;
  }

  // --- Scale ---
  List<Widget> _stageScale(Map<String, dynamic> ex, bool small, bool isMob) {
    final inst = _s(ex['instrument_id'], _instrumentId);
    final mod = InstrumentRegistry.getModule(inst);
    final lo = _scaleNotes.reduce(math.min);
    final hi = _scaleNotes.reduce(math.max);
    var clef = _s(ex['clef'], mod.defaultClef);
    if (mod.supportsGrandStaff) {
      if (lo < 60 && hi >= 62) {
        clef = 'grand';
      } else if (hi < 60) {
        clef = 'bass';
      }
    } else if (clef == 'grand') {
      clef = mod.defaultClef;
    }
    final keySig = _s(
      ex['key_signature'],
      inst == MusicTheory.instrumentDizi
          ? 'D'
          : (inst == MusicTheory.instrumentTrumpet ? 'Bb' : 'C'),
    );
    final pf = _preferFlatsFor(ex, inst, keySig, _scaleNotes);
    final previewing = isPreviewingFingering;
    final activeStep = _previewStepIdx >= 0 ? _previewStepIdx : _scaleStep;
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(inst);
    final staffCap = small ? 8 : 16;
    final winStart = _scaleNotes.length > staffCap ? (activeStep ~/ staffCap) * staffCap : 0;
    final staffNotes = _scaleNotes.sublist(winStart, math.min(_scaleNotes.length, winStart + staffCap));
    final localStep = activeStep - winStart;
    final next = _previewMidi >= 0
        ? _previewMidi
        : (_scaleStep < _scaleNotes.length ? _scaleNotes[_scaleStep] : _scaleNotes.last);
    final out = <Widget>[
      StaffWidget(
        key: const Key('scale_staff'),
        midis: staffNotes,
        clef: clef,
        keySignature: keySig,
        preferFlats: pf,
        displayOctaveShift: mod.writtenStaffMidiOffset,
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        highlightIndex: localStep >= 0 && localStep < staffNotes.length ? localStep : -1,
        completedCount: (_scaleStep - winStart).clamp(0, staffNotes.length),
        height: clef == 'grand' ? (small ? 156 : 174) : (small ? 112 : (_hideCues ? 136 : 124)),
      ),
    ];
    if (small) {
      final stepNo = math.min(_scaleStep + 1, _scaleNotes.length);
      final pillTxt = !showFingering
          ? 'Step $stepNo/${_scaleNotes.length} · Read Staff'
          : 'Step $stepNo/${_scaleNotes.length} · Next: ${_scaleMultiOct ? _fn(next, preferFlats: pf) : MusicTheory.midiToNoteName(next, preferFlats: pf)}';
      out.add(Center(
        child: fitPill(StorybookPill(
          key: const Key('scale_step_summary_pill'),
          text: pillTxt,
          backgroundColor: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: 13.5,
        )),
      ));
    } else {
      out.add(_stepPillWrap(
        count: _scaleNotes.length,
        step: _scaleStep,
        labelFor: (i) => !showFingering
            ? '${i + 1}'
            : (_scaleMultiOct
                ? _fn(_scaleNotes[i], preferFlats: pf)
                : MusicTheory.midiToNoteName(_scaleNotes[i], preferFlats: pf)),
        activeColor: UITheme.blue,
        keyFor: (i) => Key('scale_pill_$i'),
        fontSize: _scaleMultiOct ? 13 : 14,
      ));
    }
    if (_hideCues) {
      if (_hasMeter) out.add(_thinMeter(hideTargetName: true));
      out.add(_micStatusBanner(
        inst: inst,
        targetLabel: 'Note #${math.min(_scaleStep + 1, _scaleNotes.length)}',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(_label(
          'Sight-Reading Mode: Visual instrument hidden! Read the scale on the staff & play your real instrument (Mic) or PC keys!',
          color: UITheme.purpleShadow));
      out.add(_toneCoach());
      return out;
    }
    void quietPlayScaleNote() {
      if (_answered || _scaleStep >= _scaleNotes.length) return;
      AudioEngine.instance.playNote(next, duration: 0.7, timbre: inst);
      _advanceScaleStep(inst);
    }

    if (!showVirtual) {
      if (MusicTheory.usesThinPitchBar(inst)) {
        out.add(_thinMeter(hideTargetName: !showFingering));
      }
      if (_srKind == 'scale_play') {
        out.add(_micStatusBanner(
          inst: inst,
          targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
          holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
          preferFlats: pf,
          compact: small,
        ));
      } else if (AppState.instance.practiceInputMode == AppState.practiceModeMidi) {
        out.add(_label('USB / Bluetooth MIDI Ready — play the scale on your keyboard!',
            color: UITheme.greenShadow));
      }
      out.add(_toneCoach());
      if (showFingering) {
        out.add(FingeringGuideStrip(
          midis: staffNotes,
          activeIndex: localStep.clamp(0, math.max(0, staffNotes.length - 1)),
          instrumentId: inst,
          preferFlats: pf,
          compact: small,
        ));
      }
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: _isAcousticMicFirst(inst) ? quietPlayScaleNote : null,
      ));
      return out;
    }
    final baseSf = _i(ex['start_fret'], 1);
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      if (_srKind == 'scale_play') {
        out.add(_micStatusBanner(
          inst: inst,
          targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
          holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
          preferFlats: pf,
          compact: small,
        ));
      }
      final fullNf = _neededNumFrets(inst, _scaleNotes, startFret: baseSf, minFrets: _i(ex['num_frets'], 4));
      var sf = baseSf;
      var nf = fullNf;
      if (small && fullNf > 5) {
        final cfg = inst == MusicTheory.instrumentUkulele ? FretboardConfig.ukulele : FretboardConfig.guitar;
        final pos = FrettedBoardWidget.findBestGuidePosition(cfg, next, startFret: baseSf, numFrets: fullNf);
        if (pos != null && pos.fret > 0) {
          final maxStart = math.max(baseSf, baseSf + fullNf - 5);
          sf = (pos.fret - 2).clamp(baseSf, maxStart);
        } else {
          sf = baseSf;
        }
        nf = 5;
      }
      out.add(buildFrettedBoard(
        key: ValueKey('scale_fret_$_exToken'),
        instrumentId: inst,
        mode: FretboardMode.freePlay,
        guideMidi: showFingering ? next : null,
        showStringNames: showFingering,
        startFret: sf,
        numFrets: nf,
        title: inst == MusicTheory.instrumentGuitar
            ? (showFingering
                ? 'Tap fret for: ${_fn(next, preferFlats: pf)}'
                : 'Read the staff above & tap the Guitar fret!')
            : (showFingering
                ? 'Tap Ukulele fret for: ${_fn(next, preferFlats: pf)}'
                : 'Read the staff above & tap the Ukulele fret!'),
        onStringFretTapped: (s, f, m) {
          _cancelPreviewHighlight();
          _onScaleInput(m, inst);
        },
        height: small ? (nf > 4 ? 248 : 232) : (nf > 7 ? 310 : (nf > 4 ? 275 : 240)),
      ));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
    } else if (inst == MusicTheory.instrumentFlute || inst == MusicTheory.instrumentDizi) {
      out.add(_micStatusBanner(
        inst: inst,
        targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(_toneCoach());
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: inst,
        targetMidi: next,
        interactiveMode: !previewing,
        showFingering: showFingering,
        onFingeringSubmitted: (matched, detail) {
          if (_answered || _scaleStep >= _scaleNotes.length) return;
          if (matched) {
            _advanceScaleStep(inst);
          } else {
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'thinking';
              _showHint('Check the fingering (${detail['hint_label'] ?? ''}) and tap Blow again!');
            });
          }
        },
        height: small ? 176 : 168,
      ));
      out.add(_windInteractiveControls(inst, blowKey: const Key('blow_check_btn'), small: small));
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayScaleNote,
      ));
    } else if (inst == MusicTheory.instrumentTrumpet) {
      out.add(_micStatusBanner(
        inst: inst,
        targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(_toneCoach());
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: next,
        mode: previewing ? TrumpetValveWidget.modeDiagram : TrumpetValveWidget.modeInteractive,
        showGuide: showFingering,
        hideTargetName: !showFingering,
        autoPlayAudio: false,
        onNoteBlown: (m, v) {
          if (_answered || _scaleStep >= _scaleNotes.length) return;
          final st = _trumpetKey.currentState;
          if (st != null && st.matchesTarget()) {
            AudioEngine.instance.playNote(next, duration: 0.8, timbre: 'trumpet', volume: 0.88);
            _advanceScaleStep(inst);
          } else {
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'oops';
              _showHint('Not quite — read the note on the staff and try another valve combo!');
            });
          }
        },
        height: small ? 150 : 174,
      ));
      out.add(_blowButton('BLOW TRUMPET & CHECK', () => _trumpetKey.currentState?.blowCurrent(),
          key: const Key('blow_check_btn'), height: small ? 42 : 48));
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayScaleNote,
      ));
    } else if (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello) {
      if (_hasMeter) out.add(_thinMeter(hideTargetName: !showFingering));
      out.add(_micStatusBanner(
        inst: inst,
        targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
        holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(BowedStringWidget(
        key: ValueKey('scale_bowed_$_exToken'),
        instrumentId: inst,
        targetMidi: next,
        liveMidiFloat: _liveMidiF,
        liveDetected: _liveDetected,
        showFingerTapes: showFingering,
        sightReadMode: !showFingering,
        onNoteTapped: (m) {
          _cancelPreviewHighlight();
          _onScaleInput(m, inst);
        },
        height: small ? 188 : 240,
      ));
      out.add(_virtualAndQuietRow(
        inst: inst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayScaleNote,
      ));
    } else if (inst == MusicTheory.instrumentOtamatone) {
      if (_hasMeter) out.add(_thinMeter(hideTargetName: !showFingering));
      out.add(OtamatoneWidget(
        key: ValueKey('scale_otamatone_$_exToken'),
        targetMidi: next,
        liveMidiFloat: _liveMidiF,
        liveDetected: _liveDetected,
        showNoteGuides: showFingering,
        sightReadMode: !showFingering,
        onNoteTapped: (m) {
          _cancelPreviewHighlight();
          _onScaleInput(m, inst);
        },
        height: small ? 164 : 182,
      ));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
    } else {
      if (_srKind == 'scale_play') {
        out.add(_micStatusBanner(
          inst: inst,
          targetLabel: showFingering ? _fn(next, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _scaleNotes.length)}',
          holdProgress: (_srMicHold / 0.25).clamp(0.0, 1.0),
          preferFlats: pf,
          compact: small,
        ));
      }
      out.add(_piano(
        start: _i(ex['piano_start_midi'], 60),
        end: _i(ex['piano_end_midi'], 76),
        height: isMob ? 175 : 210,
        labels: showFingering,
        guides: showFingering && next >= 0 ? [next] : const [],
        fingerHints: showFingering ? _fingerHints : const {},
        onPressed: (m) {
          _cancelPreviewHighlight();
          _onScaleInput(m, inst);
        },
      ));
      if (_shouldCollapseVirtualByDefault(inst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(inst, small: small)));
      }
    }
    return out;
  }

  // --- Bowed play-along (Violin / Cello) ---
  List<Widget> _stageBowed(Map<String, dynamic> ex, double w, bool small) {
    final hide = _hideCues;
    final keySig = _s(ex['key_signature'], 'C');
    final pf = _preferFlatsFor(ex, _bowedInst, keySig);
    final activeStep = _previewStepIdx >= 0 ? _previewStepIdx : _bowedStep;
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(_bowedInst);
    final cur = _previewMidi >= 0
        ? _previewMidi
        : (_bowedStep < _bowedNotes.length ? _bowedNotes[_bowedStep] : _bowedNotes.last);
    final out = <Widget>[];
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      StorybookButton(
        key: const Key('bowed_mode_btn'),
        label: _bowedMetroOn ? 'Metronome: ON (${_bowedBpm.toInt()} BPM)' : 'Mode: Wait for Pitch',
        onPressed: () => setState(() {
          _bowedMetroOn = !_bowedMetroOn;
          _bowedMetroRunning = false;
          _bowedMetroLbl = _bowedMetroOn
              ? 'Press START METRONOME for a 4-beat count-in, or play at your own pace!'
              : 'Practice Mode: Play each note cleanly in tune at your own pace!';
        }),
        fillColor: _bowedMetroOn ? UITheme.orange : UITheme.blue,
        shadowColor: _bowedMetroOn ? UITheme.orangeShadow : UITheme.blueShadow,
        fontSize: 14,
        height: small ? 42 : 44,
      ),
      if (_bowedMetroOn) ...[
        StorybookButton(
          key: const Key('bowed_start_metro_btn'),
          label: 'START METRONOME',
          onPressed: _startBowedMetronome,
          fontSize: 14,
          height: small ? 42 : 44,
        ),
        StorybookOutlineButton(
          key: const Key('bowed_bpm_minus_btn'),
          label: '-10 BPM',
          onPressed: () => setState(() => _bowedBpm = math.max(48.0, _bowedBpm - 10)),
          fontSize: 13,
          height: small ? 42 : 44,
        ),
        StorybookOutlineButton(
          key: const Key('bowed_bpm_plus_btn'),
          label: '+10 BPM',
          onPressed: () => setState(() => _bowedBpm = math.min(120.0, _bowedBpm + 10)),
          fontSize: 13,
          height: small ? 42 : 44,
        ),
      ],
    ]));
    if (!small || _bowedMetroOn) {
      out.add(_label(_bowedMetroLbl, size: small ? 12.5 : 14, key: const Key('bowed_metro_lbl')));
    }
    if (small && _bowedNotes.length > 5) {
      final stepNo = math.min(_bowedStep + 1, _bowedNotes.length);
      final nextLbl = !showFingering ? '#$stepNo' : _fn(cur, preferFlats: pf);
      out.add(Center(
        child: fitPill(StorybookPill(
          key: const Key('bowed_step_summary_pill'),
          text: 'Step $stepNo/${_bowedNotes.length} · Next: $nextLbl',
          backgroundColor: _bowedInst == MusicTheory.instrumentViolin
              ? UITheme.tintSurface(UITheme.red)
              : UITheme.tintSurface(UITheme.purple),
          textColor: _bowedInst == MusicTheory.instrumentViolin ? UITheme.redShadow : UITheme.purpleShadow,
          fontSize: 13,
        )),
      ));
    } else {
      out.add(_stepPillWrap(
        count: _bowedNotes.length,
        step: _bowedStep,
        labelFor: (i) => !showFingering ? '#${i + 1}' : _fn(_bowedNotes[i], preferFlats: pf),
        activeColor: _bowedInst == MusicTheory.instrumentViolin ? UITheme.red : UITheme.purple,
      ));
    }
    final clef = _s(ex['clef'], _bowedInst == MusicTheory.instrumentCello ? 'bass' : 'treble');
    final staffCap = small ? 8 : 12;
    final winStart = _bowedNotes.length > staffCap ? (activeStep ~/ staffCap) * staffCap : 0;
    final staffNotes = _bowedNotes.sublist(winStart, math.min(_bowedNotes.length, winStart + staffCap));
    final localStep = activeStep - winStart;
    final left = _bowedStaffColumn(
      StaffWidget(
        key: const Key('bowed_staff'),
        midis: staffNotes,
        clef: clef,
        keySignature: keySig,
        preferFlats: pf,
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        highlightIndex: localStep >= 0 && localStep < staffNotes.length ? localStep : -1,
        completedCount: (_bowedStep - winStart).clamp(0, staffNotes.length),
        height: small ? 116 : (hide ? 172 : 160),
      ),
      hideTargetName: !showFingering,
      compact: small,
    );
    void quietSimulateBowed() {
      if (_answered || !_bowedActive || _bowedStep >= _bowedNotes.length) return;
      AudioEngine.instance.playNote(cur, duration: 0.7, timbre: _bowedInst);
      _bowedStats[_bowedStep]['hits'] = 5;
      _bowedStats[_bowedStep]['samples'] = 5;
      _advanceBowedNote();
    }

    if (!showVirtual) {
      out.add(left);
      out.add(_micStatusBanner(
        inst: _bowedInst,
        targetLabel: showFingering ? _fn(cur, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _bowedNotes.length)}',
        holdProgress: (_bowedHold / 0.50).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      if (showFingering && !hide) {
        out.add(FingeringGuideStrip(
          midis: staffNotes,
          activeIndex: localStep.clamp(0, math.max(0, staffNotes.length - 1)),
          instrumentId: _bowedInst,
          preferFlats: pf,
          compact: small,
        ));
      }
      if (hide) {
        out.add(_quietRoomButton('Quiet Room: Simulate Note', quietSimulateBowed));
      } else {
        out.add(_virtualAndQuietRow(
          inst: _bowedInst,
          small: small,
          quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Note',
          onQuietPressed: quietSimulateBowed,
        ));
      }
      return out;
    }

    final board = BowedStringWidget(
      key: ValueKey('bowed_board_$_exToken'),
      instrumentId: _bowedInst,
      targetMidi: cur,
      liveMidiFloat: _liveMidiF,
      liveDetected: _liveDetected,
      showFingerTapes: showFingering,
      sightReadMode: !showFingering,
      onNoteTapped: (m) {
        _cancelPreviewHighlight();
        if (_answered || !_bowedActive) return;
        if (_bowedStep < _bowedNotes.length) {
          if (m == _bowedNotes[_bowedStep]) {
            _bowedStats[_bowedStep]['hits'] = 5;
            _bowedStats[_bowedStep]['samples'] = 5;
            _advanceBowedNote();
          } else {
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'thinking';
              _bowedMetroLbl = showFingering
                  ? 'That was ${_fn(m, preferFlats: pf)} — aim for ${_fn(_bowedNotes[_bowedStep], preferFlats: pf)}!'
                  : 'That was ${_fn(m, preferFlats: pf)} — read the highlighted note on the staff and try again!';
            });
          }
        }
      },
      height: small ? 188 : 268,
    );
    out.add(responsiveSplit(
      stacked: w < 720,
      primary: left,
      secondary: board,
      gap: 14,
      stackedGap: small ? 6 : 14,
      primaryFlex: 115,
      secondaryFlex: 90,
      rowAlignment: CrossAxisAlignment.start,
    ));
    out.add(_virtualAndQuietRow(
      inst: _bowedInst,
      small: small,
      quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Note',
      onQuietPressed: quietSimulateBowed,
    ));
    return out;
  }

  // --- Winds & brass (set-pitch: staff only, NO pitch bar) ---
  List<Widget> _stageWindBrass(Map<String, dynamic> ex, bool small) {
    final hide = _hideCues;
    final keySig = _s(
      ex['key_signature'],
      _wbInst == MusicTheory.instrumentDizi
          ? 'D'
          : (_wbInst == MusicTheory.instrumentTrumpet ? 'Bb' : 'C'),
    );
    final pf = _preferFlatsFor(ex, _wbInst, keySig);
    final previewing = isPreviewingFingering;
    final activeStep = _previewStepIdx >= 0 ? _previewStepIdx : _wbStep;
    final showFingering = _effectiveShowFingering;
    final showVirtual = _isVirtualInstrumentVisible(_wbInst);
    final cur = _previewMidi >= 0
        ? _previewMidi
        : (_wbStep < _wbNotes.length ? _wbNotes[_wbStep] : _wbNotes.last);
    void quietPlayWbNote() {
      if (_answered || !_wbActive) return;
      AudioEngine.instance.playNote(cur, duration: 0.7, timbre: _wbInst);
      _advanceWbNote();
    }

    final out = <Widget>[
      if (small && _wbNotes.length > 5)
        Center(
          child: fitPill(StorybookPill(
            key: const Key('wb_step_summary_pill'),
            text: 'Step ${math.min(activeStep + 1, _wbNotes.length)}/${_wbNotes.length} · Next: ${!showFingering ? '#${math.min(activeStep + 1, _wbNotes.length)}' : _fn(cur, preferFlats: pf)}',
            backgroundColor: UITheme.skyTint,
            textColor: UITheme.blueShadow,
            fontSize: 13,
          )),
        )
      else
        _stepPillWrap(
          count: _wbNotes.length,
          step: activeStep,
          labelFor: (i) => !showFingering ? '#${i + 1}' : _fn(_wbNotes[i], preferFlats: pf),
          activeColor: UITheme.blue,
        ),
      StaffWidget(
        key: const Key('wb_staff'),
        midis: [cur],
        keySignature: keySig,
        preferFlats: pf,
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        height: small ? 104 : (hide ? 140 : 124),
      ),
      _micStatusBanner(
        inst: _wbInst,
        targetLabel: showFingering ? _fn(cur, preferFlats: pf) : 'Note #${math.min(activeStep + 1, _wbNotes.length)}',
        holdProgress: (_wbHold / 0.28).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ),
      _toneCoach(),
    ];
    if (hide) {
      out.add(_label('Sight-Read Mode: play the note on your real instrument (Mic listening)!',
          color: UITheme.purpleShadow));
      out.add(_quietRoomButton('Quiet Room: Play Note', quietPlayWbNote, height: small ? 40 : 44));
      return out;
    }
    if (!showVirtual) {
      if (showFingering) {
        out.add(FingeringGuideStrip(
          midis: _wbNotes,
          activeIndex: activeStep.clamp(0, math.max(0, _wbNotes.length - 1)),
          instrumentId: _wbInst,
          preferFlats: pf,
          compact: small,
        ));
        final activeSpec = FingeringGuide.resolveNote(cur, _wbInst, preferFlats: pf);
        out.add(_label(activeSpec.detail,
            key: const Key('wb_fingering_detail'), size: small ? 12.5 : 13.5));
      }
      out.add(_virtualAndQuietRow(
        inst: _wbInst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayWbNote,
      ));
      return out;
    }
    if (_wbInst == MusicTheory.instrumentTrumpet) {
      final interactive = !previewing;
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: interactive ? TrumpetValveWidget.modeInteractive : TrumpetValveWidget.modeDiagram,
        showGuide: showFingering,
        hideTargetName: !showFingering,
        autoPlayAudio: false,
        onNoteBlown: (m, v) {
          if (_answered || !_wbActive) return;
          if (interactive) {
            final st = _trumpetKey.currentState;
            if (st != null && st.matchesTarget()) {
              AudioEngine.instance.playNote(cur, duration: 0.85, timbre: 'trumpet', volume: 0.88);
              _advanceWbNote();
            } else {
              AudioEngine.instance.playSfx('wrong');
              setState(() {
                _mood = 'oops';
                _showHint(showFingering
                    ? 'Check the brass valve combo: ${MusicTheory.trumpetValves(cur)['combo']}!'
                    : 'Not quite — read the note on the staff and try another valve combo!');
              });
            }
          } else {
            AudioEngine.instance.playNote(cur, duration: 0.85, timbre: 'trumpet', volume: 0.88);
            _advanceWbNote();
          }
        },
        height: small ? 150 : 174,
      ));
      if (small) {
        out.add(StorybookButton(
          key: const Key('blow_check_btn'),
          label: 'BLOW TRUMPET & CHECK',
          onPressed: () => _trumpetKey.currentState?.blowCurrent(),
          fontSize: 13.5,
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          expand: true,
        ));
        out.add(_virtualAndQuietRow(
          inst: _wbInst,
          small: true,
          quietLabel: 'Quiet Room',
          onQuietPressed: quietPlayWbNote,
          height: 36,
        ));
        return out;
      }
      out.add(_blowButton('BLOW TRUMPET & CHECK', () => _trumpetKey.currentState?.blowCurrent(),
          key: const Key('blow_check_btn'), height: 46));
      out.add(_virtualAndQuietRow(
        inst: _wbInst,
        small: false,
        quietLabel: 'Quiet Room: Play Note',
        onQuietPressed: quietPlayWbNote,
      ));
      return out;
    } else {
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: _wbInst,
        targetMidi: cur,
        interactiveMode: !previewing,
        showFingering: showFingering,
        onFingeringSubmitted: (matched, detail) {
          if (_answered || !_wbActive) return;
          if (matched) {
            _advanceWbNote();
          } else {
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'thinking';
              _showHint('Check the fingering (${detail['hint_label'] ?? ''}) and tap Blow again!');
            });
          }
        },
        height: small ? 176 : 168,
      ));
      if (small && _wbInst == MusicTheory.instrumentDizi) {
        out.add(Row(
          children: [
            Expanded(
              child: StorybookSoftButton(
                key: const Key('dizi_overblow_btn'),
                label: _diziOverblow ? 'Overblow' : 'Gentle',
                onPressed: () {
                  setState(() => _diziOverblow = !_diziOverblow);
                  _windKey.currentState?.setUserOverblow(_diziOverblow);
                  AudioEngine.instance.playSfx('tap');
                },
                tintBg: UITheme.skyTint,
                textColor: UITheme.blueShadow,
                fontSize: 12.5,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                expand: true,
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: StorybookSoftButton(
                key: const Key('dizi_clear_holes_btn'),
                label: 'Clear',
                onPressed: () {
                  setState(() => _diziOverblow = false);
                  _windKey.currentState?.clearUserFingering();
                  AudioEngine.instance.playSfx('tap');
                },
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textDark,
                fontSize: 12.5,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                expand: true,
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _quietRoomButton('Quiet', quietPlayWbNote, expand: true, height: 36),
            ),
          ],
        ));
        out.add(Row(
          children: [
            Expanded(
              flex: 3,
              child: StorybookButton(
                key: const Key('blow_check_btn'),
                label: 'BLOW & CHECK',
                onPressed: () => _windKey.currentState?.blowAndCheck(),
                fontSize: 13.5,
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                expand: true,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _virtualInstrumentToggleButton(_wbInst, small: true, expand: true, height: 38),
            ),
          ],
        ));
        return out;
      }
      if (small && _wbInst == MusicTheory.instrumentFlute) {
        out.add(Row(
          children: [
            Expanded(
              flex: 4,
              child: StorybookButton(
                key: const Key('blow_check_btn'),
                label: 'BLOW & CHECK',
                onPressed: () => _windKey.currentState?.blowAndCheck(),
                fontSize: 13,
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                expand: true,
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              flex: 3,
              child: _virtualInstrumentToggleButton(_wbInst, small: true, expand: true, height: 40),
            ),
            const SizedBox(width: 5),
            Expanded(
              flex: 2,
              child: _quietRoomButton('Quiet', quietPlayWbNote, expand: true, height: 40),
            ),
          ],
        ));
        return out;
      }
      out.add(_windInteractiveControls(_wbInst, blowKey: const Key('blow_check_btn'), small: small));
      out.add(_virtualAndQuietRow(
        inst: _wbInst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Play Note',
        onQuietPressed: quietPlayWbNote,
      ));
      return out;
    }
  }

  // --- Rhythm tap ---
  List<Widget> _stageRhythm(Map<String, dynamic> ex, bool small) {
    final rsym = _s(ex['rhythm_symbol']);
    return [
      if (rsym.isNotEmpty)
        StaffWidget(key: const Key('rhythm_staff'), rhythmSymbol: rsym, colorNotes: _shouldColorStaff(ex), height: 140),
      RhythmPadWidget(
        key: _rhythmKey,
        bpm: _d(ex['bpm'], 84),
        beats: ex['beats'] is List ? [for (final b in ex['beats'] as List) _d(b)] : const [0, 1, 2, 3],
        totalBeats: _d(ex['total_beats'], 4),
        compact: small,
        onPatternFinished: (passed, hits, total) {
          if (_answered) return;
          handleAnswer(
              passed,
              passed
                  ? 'Great groove! You nailed $hits / $total beats!'
                  : 'You hit $hits / $total beats — steady rhythm comes with practice!');
        },
      ),
    ];
  }

  // --- Mic pitch / melody ---
  List<Widget> _stageMicPitch(Map<String, dynamic> ex, bool small) {
    final nmode = MusicTheory.getNotationMode(_instrumentId);
    final mod = InstrumentRegistry.getModule(_instrumentId);
    final keySig = _s(
      ex['key_signature'],
      _instrumentId == MusicTheory.instrumentDizi
          ? 'D'
          : (_instrumentId == MusicTheory.instrumentTrumpet ? 'Bb' : 'C'),
    );
    final pf = _preferFlatsFor(ex, _instrumentId, keySig);
    final out = <Widget>[];
    final remaining = _micTargets.sublist(math.min(_fallbackStep, _micTargets.length - 1));
    final curTarget = remaining.first;
    if (nmode != MusicTheory.notationPitchBarOnly) {
      final showFingering = _effectiveShowFingering;
      final clef = _s(
        ex['clef'],
        mod.supportsGrandStaff && _micTargets.reduce(math.min) < 60 ? 'grand' : mod.defaultClef,
      );
      out.add(StaffWidget(
        key: const Key('mic_staff'),
        midis: remaining,
        clef: clef,
        keySignature: keySig,
        preferFlats: pf,
        displayOctaveShift: mod.writtenStaffMidiOffset,
        colorNotes: _shouldColorStaff(ex),
        showNoteNames: showFingering,
        height: clef == 'grand' ? 174 : 150,
      ));
      if (nmode == MusicTheory.notationStaffAndThinPitch) {
        out.add(_thinMeter(hideTargetName: !showFingering));
        out.add(_micStatusBanner(inst: _instrumentId, compact: small, onlyWhenAttentionNeeded: true));
      } else {
        out.add(_micStatusBanner(
          inst: _instrumentId,
          targetLabel: showFingering ? _fn(curTarget, preferFlats: pf) : 'Note #${_fallbackStep + 1}',
          holdProgress: _lane.holdRequired > 0 ? (_lane.holdProgress / _lane.holdRequired).clamp(0.0, 1.0) : 0.0,
          preferFlats: pf,
          compact: small,
        ));
      }
      if (showFingering && !_hideCues && !_usingFallback) {
        out.add(FingeringGuideStrip(
          midis: remaining,
          activeIndex: 0,
          instrumentId: _instrumentId,
          preferFlats: pf,
          compact: small,
        ));
      }
    } else {
      // Tier 3 Singing: live pitch lane (target note & solfège + voice curve) + meter.
      out.add(_voiceLane(small));
      out.add(_micStatusBanner(inst: _instrumentId, compact: small, onlyWhenAttentionNeeded: true));
      out.add(_voiceMeter(small));
    }
    out.add(_toneCoach());
    if (nmode == MusicTheory.notationPitchBarOnly) {
      if (!_usingFallback) {
        // Single concise Quiet Room CTA for Singing (zero redundant stacked buttons!).
        out.add(StorybookSoftButton(
          key: const Key('fallback_toggle_btn'),
          label: 'Quiet Room Mode (No Mic)',
          onPressed: _toggleFallback,
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          fontSize: 15,
          height: 48,
          expand: true,
        ));
      } else {
        out.add(Row(
          children: [
            Expanded(
              child: _quietRoomButton('Simulate Pitch', simulatePitch, expand: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StorybookSoftButton(
                key: const Key('fallback_toggle_btn'),
                label: 'Live Mic',
                onPressed: _toggleFallback,
                tintBg: UITheme.skyTint,
                textColor: UITheme.blueShadow,
                fontSize: 15,
                height: 50,
                expand: true,
              ),
            ),
          ],
        ));
      }
    } else {
      final fallbackToggleLabel = switch (_instrumentId) {
        MusicTheory.instrumentGuitar => small ? 'Quiet Room: Tap Fretboard' : 'No Mic / Quiet Room? Tap Guitar Fretboard',
        MusicTheory.instrumentUkulele => small ? 'Quiet Room: Tap Ukulele' : 'No Mic / Quiet Room? Tap Ukulele Fretboard',
        MusicTheory.instrumentViolin => small ? 'Quiet Room: Tap Fingerboard' : 'No Mic / Quiet Room? Tap Violin Fingerboard',
        MusicTheory.instrumentCello => small ? 'Quiet Room: Tap Fingerboard' : 'No Mic / Quiet Room? Tap Cello Fingerboard',
        MusicTheory.instrumentFlute => small ? 'Quiet Room: Tap Fingering' : 'No Mic / Quiet Room? Tap Flute Fingering',
        MusicTheory.instrumentDizi => small ? 'Quiet Room: Tap Fingering' : 'No Mic / Quiet Room? Tap Dizi Fingering',
        MusicTheory.instrumentTrumpet => small ? 'Quiet Room: Tap Valves' : 'No Mic / Quiet Room? Tap Trumpet Valves',
        _ => small ? 'Quiet Room: Tap Piano Keys' : 'No Mic / Quiet Room? Tap Piano Keys',
      };
      out.add(StorybookSoftButton(
        key: const Key('fallback_toggle_btn'),
        label: _usingFallback ? 'Back to Live Microphone' : fallbackToggleLabel,
        onPressed: _toggleFallback,
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        fontSize: 15,
        height: 48,
        expand: true,
      ));
    }
    if (_usingFallback) {
      if (_instrumentId == MusicTheory.instrumentGuitar || _instrumentId == MusicTheory.instrumentUkulele) {
        final nf = _neededNumFrets(_instrumentId, _micTargets, startFret: 1, minFrets: 4);
        out.add(buildFrettedBoard(
          key: ValueKey('fallback_fret_$_exToken'),
          instrumentId: _instrumentId,
          mode: FretboardMode.freePlay,
          guideMidi: curTarget,
          startFret: 1,
          numFrets: nf,
          title: 'Tap ${_fn(curTarget, preferFlats: pf)} on the ${mod.displayName}!',
          onStringFretTapped: (s, f, m) => _onFallbackPiano(m),
          height: nf > 7 ? 300 : (nf > 4 ? 265 : 236),
        ));
      } else if (_instrumentId == MusicTheory.instrumentOtamatone) {
        out.add(OtamatoneWidget(
          key: ValueKey('fallback_otamatone_$_exToken'),
          targetMidi: curTarget,
          showNoteGuides: true,
          onNoteTapped: _onFallbackPiano,
          height: 164,
        ));
      } else if (_instrumentId == MusicTheory.instrumentViolin || _instrumentId == MusicTheory.instrumentCello) {
        out.add(BowedStringWidget(
          key: ValueKey('fallback_bowed_$_exToken'),
          instrumentId: _instrumentId,
          targetMidi: curTarget,
          showFingerTapes: true,
          onNoteTapped: _onFallbackPiano,
          height: 240,
        ));
      } else if (_instrumentId == MusicTheory.instrumentFlute || _instrumentId == MusicTheory.instrumentDizi) {
        out.add(WindFingeringWidget(
          key: ValueKey('fallback_wind_$_exToken'),
          instrumentId: _instrumentId,
          targetMidi: curTarget,
          showFingering: true,
          onNotePlayed: _onFallbackPiano,
          height: 160,
        ));
      } else if (_instrumentId == MusicTheory.instrumentTrumpet) {
        out.add(TrumpetValveWidget(
          key: ValueKey('fallback_trumpet_$_exToken'),
          targetMidi: curTarget,
          mode: TrumpetValveWidget.modeDiagram,
          showGuide: true,
          onNoteBlown: (m, v) => _onFallbackPiano(m),
          height: 174,
        ));
      } else {
        final lo = _micTargets.reduce(math.min);
        final hi = _micTargets.reduce(math.max);
        final start = (lo - 2).clamp(36, 64);
        final end = math.max(start + 16, hi + 2).clamp(48, 88);
        out.add(PianoWidget(
          key: ValueKey('fallback_piano_$_exToken'),
          startMidi: start,
          endMidi: end,
          colorKeys: AppState.instance.colorKeysEnabled,
          guideMidis: [curTarget],
          keyboardInputEnabled: true,
          onNotePressed: _onFallbackPiano,
          height: 155,
        ));
      }
    }
    return out;
  }

  // --- Curved Vocal Siren Glide (Singing only: NO staff) ---
  List<Widget> _stageVocalGlide(Map<String, dynamic> ex, bool small) {
    // Tier 3 Singing ONLY: curved siren lane (shows NOTE + solfège) + meter, NO staff.
    return [
      _voiceLane(small),
      _micStatusBanner(inst: MusicTheory.instrumentVoice, compact: small, onlyWhenAttentionNeeded: true),
      _voiceMeter(small),
      _toneCoach(),
      _quietRoomButton('Quiet Room: Simulate Glide', simulateGlide, expand: true),
    ];
  }

  // --- Compose ---
  List<Widget> _stageCompose(Map<String, dynamic> ex, bool small) {
    final cid = _s(ex['challenge_id'], 'happy');
    return [
      MelodyComposerWidget(
        key: ValueKey('composer_$_exToken'),
        steps: _composeSteps,
        challengeId: cid,
        onStepsChanged: (s) => setState(() => _composeSteps = List.of(s)),
        onNoteAudition: (m) => AudioEngine.instance.playNote(m, duration: 0.4),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
        StorybookOutlineButton(
          label: 'Play Melody',
          onPressed: () =>
              AudioEngine.instance.playMelody([for (final m in _composeSteps) m], stepSec: 0.36, noteDuration: 0.32),
          borderColor: UITheme.blue,
          textColor: UITheme.blueShadow,
          height: 48,
        ),
        StorybookButton(
          key: const Key('compose_check_btn'),
          label: 'CHECK MY MELODY',
          onPressed: () {
            if (_answered) return;
            final res = CompositionEvaluator.evaluate(_composeSteps, cid);
            if (res['passed'] == true) {
              handleAnswer(true, '${res['headline'] ?? ''} ${res['feedback'] ?? ''}'.trim());
            } else {
              AudioEngine.instance.playSfx('wrong');
              setState(() {
                _mood = 'thinking';
                _showHint('${res['headline'] ?? ''} — ${res['feedback'] ?? ''}');
              });
            }
          },
          height: 48,
        ),
      ]),
    ];
  }

  // --- Echo play ---
  List<Widget> _stageEcho(Map<String, dynamic> ex, bool small, bool isMob) {
    final out = <Widget>[];
    final timbre = _s(ex['timbre'], InstrumentRegistry.getModule(_echoInst).timbre);
    final melody = ex['audio_melody'] is List ? _ints(ex['audio_melody']) : _echoNotes;
    final nmode = MusicTheory.getNotationMode(_echoInst);
    final pf = _preferFlatsFor(ex, _echoInst);
    final revealFirst = _echoFirstShown && _echoStep == 0;
    final slots = <Widget>[];
    for (var i = 0; i < _echoNotes.length; i++) {
      if (i < _echoStep) {
        slots.add(_slotPill('${_fn(_echoNotes[i], preferFlats: pf)} ✓', UITheme.green, Colors.white,
            key: Key('echo_slot_$i')));
      } else if (_echoRevealed) {
        slots.add(_slotPill(_fn(_echoNotes[i], preferFlats: pf), const Color(0xFFF6DADA), UITheme.redShadow,
            key: Key('echo_slot_$i')));
      } else if (i == 0 && revealFirst) {
        slots.add(_slotPill('${_fn(_echoNotes[0], preferFlats: pf)} ?', UITheme.goldTint, UITheme.orangeShadow,
            key: Key('echo_slot_$i')));
      } else {
        slots.add(_slotPill('?', const Color(0xFFEFE6D4), UITheme.textDark, key: Key('echo_slot_$i')));
      }
    }
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: slots));
    final promptHasListen = !_showingTeachCard && _hasAudio(ex, _currentType);
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
      if (!promptHasListen)
        StorybookOutlineButton(
          key: const Key('echo_replay_btn'),
          label: 'Replay Melody',
          onPressed: () {
            if (_answered) return;
            final ms = ((melody.length * 0.55 + 0.6) * 1000).round();
            _micIgnoreUntilMs = math.max(_micIgnoreUntilMs, _nowMs + ms);
            MicPitchEngine.instance.suppressForMs(ms);
            AudioEngine.instance.playMelody(melody, stepSec: 0.55, timbre: timbre, noteDuration: 0.5);
          },
          borderColor: UITheme.blue,
          textColor: UITheme.blueShadow,
          height: 46,
        ),
      StorybookSoftButton(
        key: const Key('echo_first_btn'),
        label: 'Show 1st Note',
        onPressed: _echoFirstShown
            ? null
            : () {
                if (_answered || _echoNotes.isEmpty) return;
                final fm = _echoNotes.first;
                setState(() {
                  _echoFirstShown = true;
                  if (_echoStep == 0) {
                    _pianoGuides = [fm];
                    if (_hasLane) _lane.revealedFirst = true;
                  }
                });
                _micIgnoreUntilMs = math.max(_micIgnoreUntilMs, _nowMs + 1100);
                MicPitchEngine.instance.suppressForMs(1100);
                AudioEngine.instance.playNote(fm, duration: 0.9, timbre: timbre, volume: 0.85);
              },
        tintBg: UITheme.goldTint,
        textColor: UITheme.orangeShadow,
        fontSize: 15,
        height: 46,
      ),
    ]));
    out.add(_label(
      nmode == MusicTheory.notationPitchBarOnly
          ? 'Listen, then sing it back by ear! (Or use Quiet Room below.)'
          : 'Listen, then play it back by ear! Tap, use MIDI, or play into the Mic.',
      size: 14,
    ));

    final showVirtual = _isVirtualInstrumentVisible(_echoInst);
    if (nmode == MusicTheory.notationPitchBarOnly) {
      out.add(_voiceLane(small));
      out.add(_micStatusBanner(inst: _echoInst, compact: small, onlyWhenAttentionNeeded: true));
      out.add(_voiceMeter(small, hideTargetName: true));
      out.add(_toneCoach());
      out.add(_quietRoomButton('Quiet Room: Simulate Echo', _simulateEcho, expand: true));
    } else if (!showVirtual) {
      if (MusicTheory.usesThinPitchBar(_echoInst)) {
        out.add(_thinMeter(hideTargetName: true));
      }
      if (!_isKeyboardInst(_echoInst) || _pianoMicRequested()) {
        out.add(_micStatusBanner(
          inst: _echoInst,
          targetLabel: revealFirst ? _fn(_echoNotes.first, preferFlats: pf) : 'Echo Note',
          holdProgress: (_echoMicHold / 0.25).clamp(0.0, 1.0),
          preferFlats: pf,
          compact: small,
        ));
      } else if (AppState.instance.practiceInputMode == AppState.practiceModeMidi) {
        out.add(_label('USB / Bluetooth MIDI Ready — echo it back on your keyboard!',
            color: UITheme.greenShadow));
      }
      out.add(_toneCoach());
      if (!_hideCues) {
        out.add(_virtualAndQuietRow(
          inst: _echoInst,
          small: small,
          quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Echo',
          onQuietPressed: _isAcousticMicFirst(_echoInst) ? _simulateEcho : null,
        ));
      }
    } else if (_echoInst == MusicTheory.instrumentGuitar || _echoInst == MusicTheory.instrumentUkulele) {
      out.add(_micStatusBanner(
        inst: _echoInst,
        targetLabel: revealFirst ? _fn(_echoNotes.first, preferFlats: pf) : 'Echo Note',
        holdProgress: (_echoMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      final nf = _neededNumFrets(_echoInst, _echoNotes, startFret: 1, minFrets: 4);
      out.add(buildFrettedBoard(
        key: ValueKey('echo_fret_$_exToken'),
        instrumentId: _echoInst,
        mode: FretboardMode.freePlay,
        guideMidi: revealFirst ? _echoNotes.first : null,
        startFret: 1,
        numFrets: nf,
        title: _echoInst == MusicTheory.instrumentGuitar
            ? 'Echo it back on the fretboard!'
            : 'Echo it back on the ukulele!',
        onStringFretTapped: (s, f, m) => _echoInput(m, 'touch'),
        height: nf > 7 ? 300 : (nf > 4 ? 265 : 240),
      ));
      if (_shouldCollapseVirtualByDefault(_echoInst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(_echoInst, small: small)));
      }
    } else if (nmode == MusicTheory.notationStaffAndThinPitch) {
      if (_echoInst == MusicTheory.instrumentOtamatone) {
        out.add(OtamatoneWidget(
          key: ValueKey('echo_otamatone_$_exToken'),
          targetMidi: revealFirst ? _echoNotes.first : -1,
          liveMidiFloat: _liveMidiF,
          liveDetected: _liveDetected,
          showNoteGuides: revealFirst,
          sightReadMode: !revealFirst,
          onNoteTapped: (m) => _echoInput(m, 'touch'),
          height: isMob ? 158 : 172,
        ));
      } else {
        out.add(BowedStringWidget(
          key: ValueKey('echo_bowed_$_exToken'),
          instrumentId: _echoInst,
          targetMidi: revealFirst ? _echoNotes.first : -1,
          liveMidiFloat: _liveMidiF,
          liveDetected: _liveDetected,
          sightReadMode: !revealFirst,
          onNoteTapped: (m) => _echoInput(m, 'touch'),
          height: isMob ? 210 : 240,
        ));
      }
      out.add(_thinMeter(hideTargetName: true));
      out.add(_toneCoach());
      if (_shouldCollapseVirtualByDefault(_echoInst)) {
        out.add(_virtualAndQuietRow(
          inst: _echoInst,
          small: small,
          quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Echo',
          onQuietPressed: _isAcousticMicFirst(_echoInst) ? _simulateEcho : null,
        ));
      }
    } else if (_echoInst == MusicTheory.instrumentFlute || _echoInst == MusicTheory.instrumentDizi) {
      final cur = _echoStep < _echoNotes.length ? _echoNotes[_echoStep] : _echoNotes.last;
      out.add(_micStatusBanner(
        inst: _echoInst,
        targetLabel: revealFirst ? _fn(_echoNotes.first, preferFlats: pf) : 'Echo Note',
        holdProgress: (_echoMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: _echoInst,
        targetMidi: cur,
        interactiveMode: true,
        showFingering: revealFirst,
        onFingeringSubmitted: (matched, detail) {
          if (!_echoActive || _echoStep >= _echoNotes.length) return;
          _echoInput(matched ? _echoNotes[_echoStep] : _i(detail['user_midi'], -1), 'touch');
        },
        height: 160,
      ));
      out.add(_windInteractiveControls(_echoInst));
      out.add(_toneCoach());
      out.add(_virtualAndQuietRow(
        inst: _echoInst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Echo',
        onQuietPressed: _simulateEcho,
      ));
    } else if (_echoInst == MusicTheory.instrumentTrumpet) {
      final cur = _echoStep < _echoNotes.length ? _echoNotes[_echoStep] : _echoNotes.last;
      out.add(_micStatusBanner(
        inst: _echoInst,
        targetLabel: revealFirst ? _fn(_echoNotes.first, preferFlats: pf) : 'Echo Note',
        holdProgress: (_echoMicHold / 0.25).clamp(0.0, 1.0),
        preferFlats: pf,
        compact: small,
      ));
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: TrumpetValveWidget.modeInteractive,
        showGuide: revealFirst,
        hideTargetName: true,
        autoPlayAudio: false,
        onNoteBlown: (m, v) {
          if (!_echoActive || _echoStep >= _echoNotes.length) return;
          final st = _trumpetKey.currentState;
          if (st != null && st.matchesTarget()) {
            AudioEngine.instance.playNote(_echoNotes[_echoStep], duration: 0.85, timbre: 'trumpet', volume: 0.88);
            _echoInput(_echoNotes[_echoStep], 'touch');
          } else {
            _echoInput(-1, 'touch');
          }
        },
        height: 174,
      ));
      out.add(_blowButton('BLOW TRUMPET & CHECK', () => _trumpetKey.currentState?.blowCurrent()));
      out.add(_toneCoach());
      out.add(_virtualAndQuietRow(
        inst: _echoInst,
        small: small,
        quietLabel: small ? 'Quiet Room' : 'Quiet Room: Simulate Echo',
        onQuietPressed: _simulateEcho,
      ));
    } else {
      final lo = _echoNotes.reduce(math.min);
      final hi = _echoNotes.reduce(math.max);
      var ps = _i(ex['piano_start_midi'], 60);
      var pe = _i(ex['piano_end_midi'], 76);
      if (lo < ps || hi > pe) {
        ps = lo - lo % 12;
        pe = math.max(ps + 16, hi + 2);
      }
      out.add(_piano(
        start: ps,
        end: pe,
        height: isMob ? 178 : 215,
        labels: _guided,
        guides: revealFirst ? [_echoNotes.first] : const [],
        onPressed: (m) => _echoInput(m, 'touch'),
      ));
      if (_shouldCollapseVirtualByDefault(_echoInst)) {
        out.add(Center(child: _virtualInstrumentToggleButton(_echoInst, small: small)));
      }
    }
    return out;
  }
}
