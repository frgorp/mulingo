// Full-screen distraction-free lesson runner
// (1:1 port of `scripts/screens/lesson_session_screen.gd`).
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

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/composition_evaluator.dart';
import '../data/exercise_generator.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/lesson_summary_view.dart';
import '../widgets/lesson_teach_card.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/melody_composer_widget.dart';
import '../widgets/nav_icon_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/rhythm_pad_widget.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/ukulele_fretboard_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/wind_fingering_widget.dart';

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

  /// Standard piano finger numbers: 1-3-5 triads, 1-2-3-5 4-note chords.
  static Map<int, Object> fingerHintsForChord(List<int> midis) {
    final notes = midis.toSet().toList()..sort();
    final pattern = switch (notes.length) {
      3 => ['1', '3', '5'],
      4 => ['1', '2', '3', '5'],
      2 => ['1', '5'],
      _ => <String>[],
    };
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

  /// Pitch-class set equality (octave-agnostic chord match).
  static bool pianoMatchesChord(Iterable<int> selected, Iterable<int> target) {
    final t = {for (final m in target) m % 12};
    final u = {for (final m in selected) m % 12};
    return t.length == u.length && t.containsAll(u);
  }

  /// Guitar & Ukulele anchor-finger tip between two chords.
  static String anchorTipText(String instrumentId, String prevSym, String nextSym) {
    final table =
        instrumentId == MusicTheory.instrumentGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
    if (!table.containsKey(prevSym) || !table.containsKey(nextSym) || prevSym == nextSym) return '';
    final pf = (table[prevSym]!['frets'] as List).cast<int>();
    final nf = (table[nextSym]!['frets'] as List).cast<int>();
    final parts = <String>[];
    for (var s = 0; s < math.min(pf.length, nf.length); s++) {
      if (pf[s] > 0 && pf[s] == nf[s]) parts.add('String ${pf.length - s} Fret ${pf[s]}');
    }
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
  List<int> _chordTargetPcs = [];
  List<int> _chordTargetMidis = [];
  final Set<int> _chordLockedPcs = {};
  bool _chordAutoPending = false;
  bool _chordMicActive = false;
  int _chordMicHoldPc = -1;
  double _chordMicHold = 0.0;

  List<String> _comboChords = [];
  int _comboStep = 0;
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

  bool _usingFallback = false;
  int _fallbackStep = 0;
  List<int> _micTargets = [];
  List<int> _glideTargets = [];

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
  int get hearts => _hearts;
  int get correctCount => _correctCount;
  int get attemptsCount => _attemptsCount;
  bool get isShowingTeachCard => _showingTeachCard;
  bool get isInMistakeReview => _inMistakeReview;
  bool get isShowingSummary => _summaryParams != null;
  bool get isAnswered => _answered;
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
    _cancelTimers();
    _ticker?.cancel();
    _micSub?.cancel();
    _midiSub?.cancel();
    _lane.onTargetLocked = null;
    _lane.onAllCompleted = null;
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
      title = (lesson['title'] ?? 'Daily Pitch Training (${mode[0].toUpperCase()}${mode.substring(1)})').toString();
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
    startSession(
      sessionId: sid,
      title: title,
      exercises: exs,
      isDailyPitch: daily,
      xpReward: xp,
      gemsReward: gems,
      instrumentId: inst,
      rebuild: false,
    );
  }

  /// Godot-parity `start_session(...)`.
  void startSession({
    required String sessionId,
    required String title,
    required List<Map<String, dynamic>> exercises,
    bool isDailyPitch = false,
    int xpReward = 35,
    int gemsReward = 15,
    String? instrumentId,
    bool rebuild = true,
  }) {
    void apply() {
      _sessionId = sessionId;
      _sessionTitle = title;
      _exercises = [for (final e in exercises) _deepCopy(e)];
      _isDailyPitch = isDailyPitch;
      _baseXp = xpReward;
      _baseGems = gemsReward;
      _instrumentId = instrumentId ?? AppState.instance.activeInstrument;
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

  static Map<String, dynamic> _deepCopy(Map m) {
    dynamic copy(dynamic v) {
      if (v is Map) return <String, dynamic>{for (final e in v.entries) e.key.toString(): copy(e.value)};
      if (v is List) return [for (final x in v) copy(x)];
      return v;
    }

    return copy(m) as Map<String, dynamic>;
  }

  static String _fn(int midi) => MusicTheory.midiToFullName(midi);

  bool _shouldColorStaff(Map<String, dynamic> ex) {
    if (ex['force_black_ink'] == true) return false;
    return AppState.instance.shouldUseColorNotes;
  }

  bool get _hideCues => AppState.instance.hideVisualCues;
  int get _cueStage => AppState.instance.cueStage;
  bool get _guided => _cueStage == AppState.cueStageGuided;

  void _startMic([String? inst]) {
    unawaited(MicPitchEngine.instance.startListening(instrumentId: inst ?? _instrumentId));
  }

  void _stopMic() {
    unawaited(MicPitchEngine.instance.stopListening());
  }

  void _showHint(String txt) {
    _hintText = txt;
    _hintVisible = true;
  }

  // ---------------------------------------------------------------------------
  // Exercise flow
  // ---------------------------------------------------------------------------

  void _resetExerciseState() {
    _cancelTimers();
    AudioEngine.instance.stopAll(notify: false);
    _exToken++;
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
    _chordTargetPcs = [];
    _chordTargetMidis = [];
    _chordLockedPcs.clear();
    _chordAutoPending = false;
    _chordMicActive = false;
    _chordMicHoldPc = -1;
    _chordMicHold = 0.0;
    _comboChords = [];
    _comboStep = 0;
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
    _usingFallback = false;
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
        'piano_find', 'piano_chord_build', 'guitar_chord_build', 'ukulele_chord_build', 'mic_pitch_match',
        'mic_melody_sing', 'mic_vocal_glide', 'bowed_play_along', 'wind_brass_play', 'chord_progression',
        'scale_play', 'staff_play_phrase', 'echo_play',
      }.contains(type);

  static const Set<String> _sightReadToggleTypes = {
    'piano_find', 'piano_chord_build', 'guitar_chord_build', 'ukulele_chord_build', 'chord_progression',
    'scale_play', 'bowed_play_along', 'wind_brass_play', 'staff_play_phrase', 'echo_play',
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
    _cancelTimers();
    _ticker?.cancel();
    _ticker = null;
    _exToken++;
    _stopMic();
    AudioEngine.instance.stopAll();
    widget.onExit?.call();
  }

  void _onContinue() {
    setState(() {
      _exIndex++;
      _showExercise();
    });
  }

  /// Godot `_handle_answer`: records SRS/mastery, re-queues misses, shows feedback.
  void handleAnswer(bool isCorrect, String detail) {
    if (_answered && _feedbackVisible) return;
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
        final copy = _deepCopy(cur)..remove('teach_card');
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
      xpReward: _i(next['xp'], 35),
      gemsReward: _i(next['gems'], 15),
      instrumentId: _instrumentId,
    );
  }

  // ---------------------------------------------------------------------------
  // Prompt audio & Key Anchor
  // ---------------------------------------------------------------------------

  void _playPromptAudio() {
    if (_exIndex >= _exercises.length) return;
    final ex = _exercises[_exIndex];
    final timbre = _s(ex['timbre'], 'piano');
    final type = _s(ex['type']);
    _gateMicForPromptAudio(ex, type);
    final ae = AudioEngine.instance;
    if (ex['audio_note'] is num) {
      ae.playNote(_i(ex['audio_note']), duration: 1.0, timbre: timbre);
    } else if (ex['audio_melody'] is List) {
      ae.playMelody(_ints(ex['audio_melody']), stepSec: 0.55, timbre: timbre, noteDuration: 0.5);
    } else if (ex['audio_chord'] is List) {
      ae.playChord(_ints(ex['audio_chord']), duration: 1.5, timbre: timbre, strumStep: 0.03);
    } else if (ex['audio_guitar_chord'] != null) {
      ae.playGuitarChord(_s(ex['audio_guitar_chord']));
    } else if (ex['audio_ukulele_chord'] != null) {
      ae.playUkuleleChord(_s(ex['audio_ukulele_chord']), duration: 1.5);
    } else {
      switch (type) {
        case 'piano_find':
          ae.playNote(_i(ex['target_midi'], 60), duration: 1.0);
        case 'piano_chord_build':
          ae.playChord(_ints(ex['target_midis']), duration: 1.4, strumStep: 0.03);
        case 'guitar_chord_build':
          ae.playGuitarChord(_s(ex['chord_symbol']));
        case 'ukulele_chord_build':
          ae.playUkuleleChord(_s(ex['chord_symbol']), duration: 1.5);
        case 'chord_progression':
          if (_comboStep < _comboChords.length) {
            final sym = _comboChords[_comboStep];
            if (timbre == 'guitar') {
              ae.playGuitarChord(sym, duration: 1.5);
            } else if (timbre == 'ukulele') {
              ae.playUkuleleChord(sym, duration: 1.45);
            } else {
              ae.playChord(_pianoChordMidis(sym), duration: 1.4, strumStep: 0.03);
            }
          }
        case 'scale_play':
          ae.playMelody(_ints(ex['target_midis']), stepSec: 0.34, timbre: timbre, noteDuration: 0.32);
        case 'staff_play_phrase':
          ae.playMelody(_phraseNotes, stepSec: 0.48, timbre: timbre, noteDuration: 0.44);
        case 'bowed_play_along':
        case 'wind_brass_play':
          ae.playMelody(_ints(ex['target_midis']), stepSec: 0.48, timbre: timbre, noteDuration: 0.44);
        case 'mic_pitch_match':
          ae.playNote(_i(ex['target_midi'], 60), duration: 1.15, timbre: 'voice');
        case 'mic_melody_sing':
          ae.playMelody(_ints(ex['target_midis']), stepSec: 0.58, timbre: 'voice', noteDuration: 0.52);
        case 'mic_vocal_glide':
          final gs = _i(ex['start_midi'], 60);
          ae.playMelody([gs, _i(ex['peak_midi'], gs + 7), _i(ex['end_midi'], gs)],
              stepSec: 0.52, timbre: 'voice', noteDuration: 0.48);
        case 'echo_play':
          ae.playMelody(_echoNotes, stepSec: 0.55, timbre: timbre, noteDuration: 0.5);
      }
    }
  }

  /// While the prompt sounds through the speakers, ignore mic frames (no self-hearing).
  void _gateMicForPromptAudio(Map<String, dynamic> ex, String type) {
    var dur = 1.7;
    if (ex['audio_melody'] is List) {
      dur = (ex['audio_melody'] as List).length * 0.55 + 0.6;
    } else if (type == 'echo_play') {
      dur = _echoNotes.length * 0.55 + 0.6;
    } else if (type == 'guitar_chord_build' || type == 'ukulele_chord_build' || ex.containsKey('audio_guitar_chord')) {
      dur = 2.0;
    }
    _micIgnoreUntilMs = _nowMs + (dur * 1000).round();
    MicPitchEngine.instance.suppressForMs((dur * 1000).round());
  }

  bool _isKeyAnchorExercise(String type) =>
      _instrumentId == MusicTheory.instrumentVoice &&
      const {'mic_pitch_match', 'mic_melody_sing', 'mic_vocal_glide', 'echo_play'}.contains(type);

  int _keyAnchorRootFor(Map<String, dynamic> ex, String type) {
    if (ex['home_midi'] is num) return _i(ex['home_midi']);
    if (type == 'mic_vocal_glide') return _i(ex['start_midi'], 60);
    if (ex['target_midi'] is num) return _i(ex['target_midi']);
    final tm = _ints(ex['target_midis']);
    if (tm.isNotEmpty) return tm.reduce(math.min);
    return 60;
  }

  /// Plays the Do–Mi–Sol–Do tonal cadence (mic is muted while it sounds).
  void playKeyAnchor() {
    if (_keyAnchorRoot < 0 || _answered) return;
    _anchorMuteUntilMs = _nowMs + 1300;
    _micIgnoreUntilMs = math.max(_micIgnoreUntilMs, _anchorMuteUntilMs);
    MicPitchEngine.instance.suppressForMs(1300);
    VocalCoachAnalyzer.playTonalAnchor(_keyAnchorRoot);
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
      for (final sym in (ex['chords'] as List? ?? const [])) {
        final pid = 'chord_$sym';
        if (!out.any((e) => e['id'] == pid)) {
          out.add({'id': pid, 'kind': 'chord', 'label': '$sym chord', 'meta': {'chord_symbol': '$sym'}});
        }
      }
      return out;
    }
    if (ex['chord_symbol'] != null) {
      final c = _s(ex['chord_symbol']);
      return [
        {'id': 'chord_$c', 'kind': 'chord', 'label': '$c chord', 'meta': {'chord_symbol': c}}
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
    if (nmode == MusicTheory.notationPitchBarOnly) {
      _hasLane = true;
      _hasMeter = true;
      _hasTone = true;
      _lane.toleranceCents = 55;
      _lane.configureTargets(_phraseNotes, holdSec: 0.50);
      _meter
        ..toleranceCents = 32
        ..setTargetMidi(_phraseNotes.first, instrumentId: _phraseInst);
    } else {
      _hasTone = true;
      if (nmode == MusicTheory.notationStaffAndThinPitch) {
        _hasMeter = true;
        _meter
          ..toleranceCents = 26
          ..setTargetMidi(_phraseNotes.first, instrumentId: _phraseInst);
        _phraseStatus = 'Read the highlighted black-ink note and play into your mic — or use the quiet-room tap below!';
      } else {
        _phraseStatus = _hideCues
            ? 'Sight-Read Mode: Instrument hidden! Play the highlighted note via Mic, USB/Bluetooth MIDI, or PC keys (A–L).'
            : 'Read the highlighted black-ink note from the staff and play it below (or via Mic / USB MIDI)!';
      }
      if (_phraseBeatOn) _startPhraseBeat();
    }
    _startMic(_phraseInst);
  }

  void _mountPianoFind(Map<String, dynamic> ex) {
    final target = _i(ex['target_midi'], 60);
    final earOnly = ex['ear_only'] == true;
    if (_hideCues && !earOnly) {
      _hasTone = true;
      _srMicTarget = target;
      _srKind = 'piano_find';
      _startMic();
    }
    if (!earOnly && _guided) _pianoGuides = [target];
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
    final showGuide = ex['show_guide'] != false && _guided;
    if (showGuide) _pianoGuides = List.of(targets);
    if (_guided) _fingerHints = LessonSessionScreen.fingerHintsForChord(targets);
    _hasChordSlots = true;
    _chordSlotsClear = true;
    _setChordSlotTargets(targets);
    if (_chordMicModeEnabled) _startChordMicCheck();
  }

  void _mountFrettedChordBuild(Map<String, dynamic> ex, String kind) {
    final sym = _s(ex['chord_symbol']);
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
    _comboBpm = _d(ex['bpm'], 72);
    _comboMetroOn = false;
    _comboMetroAccum = 0.0;
    _comboBeatIdx = 0;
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
      if (_guided) {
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
    final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
    _scaleNotes = _ints(ex['target_midis']);
    if (_scaleNotes.isEmpty) _scaleNotes = [60, 62, 64, 65, 67, 69, 71, 72];
    _scaleStep = 0;
    _scaleMultiOct = _scaleNotes.reduce(math.max) - _scaleNotes.reduce(math.min) > 12;
    if (_hideCues) {
      if (MusicTheory.usesThinPitchBar(inst)) {
        _hasMeter = true;
        _meter
          ..toleranceCents = 32
          ..setTargetMidi(_scaleNotes.first, instrumentId: inst);
      }
      _hasTone = true;
      _srMicTarget = _scaleNotes.first;
      _srKind = 'scale_play';
      _startMic(inst);
    }
    if (_guided) {
      _pianoGuides = [_scaleNotes.first];
      if (inst == MusicTheory.instrumentPiano) _fingerHints = LessonSessionScreen.fingerHintsForScale(_scaleNotes);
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
    _hasMeter = true;
    _hasTone = true;
    _meter
      ..toleranceCents = 22
      ..setTargetMidi(_bowedNotes.first, instrumentId: _bowedInst);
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
    _hasLane = true; // headless hold-lock for staff instruments, visible for Singing
    _lane.toleranceCents = 55;
    _lane.configureTargets(_micTargets, holdSec: hold);
    if (nmode == MusicTheory.notationPitchBarOnly) {
      _hasMeter = true;
      _meter
        ..toleranceCents = 30
        ..setTargetMidi(_micTargets.first, instrumentId: _instrumentId);
    } else if (nmode == MusicTheory.notationStaffAndThinPitch) {
      _hasMeter = true;
      _meter
        ..toleranceCents = 26
        ..setTargetMidi(_micTargets.first, instrumentId: _instrumentId);
    }
    _hasTone = true;
    _startMic();
  }

  void _mountVocalGlide(Map<String, dynamic> ex) {
    final s = _i(ex['start_midi'], 60);
    final p = _i(ex['peak_midi'], s + 7);
    final e = _i(ex['end_midi'], s);
    _glideTargets = [s, p, e];
    _hasLane = true;
    _hasMeter = true;
    _hasTone = true;
    _lane.toleranceCents = 55;
    _lane.configureSiren(s, p, e);
    _meter
      ..toleranceCents = 35
      ..setTargetMidi(s, instrumentId: MusicTheory.instrumentVoice);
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
    _micIgnoreUntilMs = _nowMs + ((0.22 + melody.length * 0.55 + 0.6) * 1000).round();
    final nmode = MusicTheory.getNotationMode(_echoInst);
    if (nmode == MusicTheory.notationPitchBarOnly) {
      _hasLane = true;
      _hasMeter = true;
      _hasTone = true;
      _lane.toleranceCents = 55;
      _lane.configureTargets(_echoNotes, holdSec: 0.42);
      _meter
        ..toleranceCents = 32
        ..setTargetMidi(_echoNotes.first, instrumentId: _echoInst);
    } else if (nmode == MusicTheory.notationStaffAndThinPitch) {
      _hasMeter = true;
      _hasTone = true;
      _meter
        ..toleranceCents = 28
        ..setTargetMidi(_echoNotes.first, instrumentId: _echoInst);
    } else if (_echoInst == MusicTheory.instrumentFlute ||
        _echoInst == MusicTheory.instrumentDizi ||
        _echoInst == MusicTheory.instrumentTrumpet) {
      _hasTone = true;
    }
    _startMic(_echoInst);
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
    final ok = midi == target || (!exact && midi % 12 == target % 12 && !earOnly);
    if (ok) {
      _hlCorrect = [midi];
      handleAnswer(true, "Yes! That's ${_fn(target)} (${MusicTheory.midiToSolfege(target)})!");
    } else {
      _hlWrong = [midi];
      _hlCorrect = [target];
      final wrongLbl = exact ? _fn(midi) : MusicTheory.midiToNoteName(midi);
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
    if (LessonSessionScreen.pianoMatchesChord(_currentChordInput(_pianoSelected), _chordTargetMidis)) {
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
      if (type == 'guitar_chord_build') {
        handleAnswer(true, 'Awesome! You played the $sym guitar chord$via');
      } else if (type == 'ukulele_chord_build') {
        handleAnswer(true, 'Island vibes! You played the $sym ukulele chord$via');
      } else {
        handleAnswer(true, 'Beautiful $sym chord$via! ${_s(ex['hint'])}'.trim());
      }
    });
  }

  void _checkPianoChord(Map<String, dynamic> ex) {
    if (_answered) return;
    final targets = _ints(ex['target_midis']);
    final sym = _s(ex['chord_symbol']);
    AudioEngine.instance.playChord(targets, duration: 1.4, strumStep: 0.03);
    _hlCorrect = List.of(targets);
    if (LessonSessionScreen.pianoMatchesChord(_currentChordInput(_pianoSelected), targets)) {
      handleAnswer(true, 'Beautiful $sym chord! ${_s(ex['hint'])}'.trim());
    } else {
      handleAnswer(false, 'Almost! Look at the green keys for $sym (${_s(ex['hint'])}).');
    }
  }

  void _checkFrettedChord(Map<String, dynamic> ex, String kind) {
    if (_answered) return;
    final sym = _s(ex['chord_symbol']);
    final st = _fretKey.currentState;
    if (st != null && st.matchesChord(sym)) {
      st.strumCurrent();
      handleAnswer(
          true,
          kind == 'guitar'
              ? 'Awesome strumming! You built the $sym guitar chord!'
              : 'Island vibes! You nailed the $sym ukulele chord!');
    } else {
      AudioEngine.instance
          .playChord(kind == 'guitar' ? MusicTheory.guitarChordMidis(sym) : MusicTheory.ukuleleChordMidis(sym),
              duration: 1.6, timbre: kind, strumStep: 0.026);
      handleAnswer(false, "Here's the $sym shape! ${_s(ex['hint'])}".trim());
    }
  }

  void _onFrettedShapeChanged(String inst) {
    if (_answered || _chordAutoPending || _comboStep >= _comboChords.length) return;
    final st = _fretKey.currentState;
    if (st != null && st.matchesChord(_comboChords[_comboStep])) _triggerChordAutoComplete();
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
      if (LessonSessionScreen.pianoMatchesChord(_currentChordInput(_pianoSelected), target)) {
        AudioEngine.instance.playChord(target, duration: 1.3, strumStep: 0.03);
        _advanceChordCombo(inst);
      } else {
        AudioEngine.instance.playSfx('wrong');
        setState(() {
          _mood = 'oops';
          _showHint('Try $sym: ${MusicTheory.pianoChords[sym]?['hint'] ?? ''}');
        });
      }
    }
  }

  void _advanceChordCombo(String inst) {
    _chordAutoPending = false;
    _comboStep++;
    AudioEngine.instance.playSfx('tap');
    _mood = 'happy';
    if (_comboStep >= _comboChords.length) {
      _comboMetroOn = false;
      handleAnswer(true, 'Smooth chord combination! You nailed ${_comboChords.join(' -> ')}!');
      return;
    }
    final next = _comboChords[_comboStep];
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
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
      _pianoGuides = _hideCues ? [] : List.of(t);
      _fingerHints = _guided ? LessonSessionScreen.fingerHintsForChord(t) : const {};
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
    if (!_hideCues) _pianoGuides = [next];
    if (mounted) setState(() {});
  }

  void _onPhraseNoteInput(int midi, String source) {
    if (_answered || !_phraseActive || _phraseStep >= _phraseNotes.length) return;
    final target = _phraseNotes[_phraseStep];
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
      _phraseStatus = 'Nice! ${_fn(target)} nailed — now read the next highlighted note!';
      if (_hasMeter) _meter.setTargetMidi(next, instrumentId: _phraseInst);
    } else {
      AppState.instance.recordNoteAttempt(target, false, instrumentId: _instrumentId);
      AudioEngine.instance.playSfx('wrong');
      _mood = 'thinking';
      _hlWrong = [midi];
      _phraseStatus =
          'That was ${MusicTheory.midiToNoteName(midi)} — look closely at the highlighted note on the staff and try again!';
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
          _meter.setTargetMidi(_micTargets[step + 1], instrumentId: _instrumentId);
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
        setState(() {});
      }
    } else {
      handleAnswer(false, 'Close! Look for ${_fn(expected)} (${MusicTheory.midiToSolfege(expected)}) on the keys!');
    }
  }

  void _toggleFallback() {
    setState(() {
      _usingFallback = !_usingFallback;
      _tone.reset();
      if (_usingFallback) {
        _stopMic();
      } else {
        _startMic();
      }
    });
  }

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
    var good = 0;
    final tips = <String>[];
    for (var i = 0; i < _bowedNotes.length; i++) {
      final st = _bowedStats[i];
      final samples = st['samples']!.toInt();
      final hits = st['hits']!.toInt();
      final ratio = hits / math.max(1, samples);
      if (samples == 0) {
        tips.add('${_fn(_bowedNotes[i])} (missed)');
      } else if (ratio >= 0.45) {
        good++;
      } else {
        final avg = st['sum_cents']!.toDouble() / samples;
        final dir = avg > 0
            ? 'sharp (+${avg.round()}c — slide finger slightly back)'
            : 'flat (${avg.round()}c — roll finger slightly forward)';
        if (tips.length < 2) tips.add('${_fn(_bowedNotes[i])} tended $dir');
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
    final ok = midi >= 0 && (midi == expected || (!_echoExactOct && midi % 12 == expected % 12));
    if (ok) {
      _hlWrong = [];
      _pianoGuides = [];
      _echoStep++;
      _echoMicHold = 0.0;
      if (_echoStep >= _echoNotes.length) {
        _echoActive = false;
        handleAnswer(true, 'Perfect echo! You played back ${_echoNotes.map(_fn).join(' → ')} by ear!');
        return;
      }
      if (_hasMeter) _meter.setTargetMidi(_echoNotes[_echoStep], instrumentId: _echoInst);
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
      handleAnswer(false, 'The melody was ${_echoNotes.map(_fn).join(' → ')} — tap Listen and echo it back next time!');
    } else {
      _showHint('Not quite! Listen again (Replay Melody) — ${3 - _echoMistakes} tries left before we reveal it.');
      setState(() {});
    }
  }

  void _simulateEcho() {
    if (_answered || !_echoActive) return;
    while (_echoActive && _echoStep < _echoNotes.length) {
      _echoInput(_echoNotes[_echoStep], 'sim');
    }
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
            _bowedMetroLbl =
                'Play ${_fn(_bowedNotes[_bowedStep])} (Beat ${(tick % 2) + 1}) — keep the needle in the green!';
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
        if (MusicTheory.pitchMatchesTarget(midiF, target,
            toleranceCents: thin ? 28.0 : 38.0, allowOctaveEquiv: !_phraseExactOct && !thin)) {
          _phraseMicHold += 0.05;
          if (_phraseMicHold >= 0.32) {
            _phraseMicHold = 0.0;
            _onPhraseNoteInput(target, 'mic');
          }
        } else {
          _phraseMicHold = math.max(0.0, _phraseMicHold - 0.02);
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
        if (!_bowedMetroOn || (_bowedMetroRunning && _bowedMetroBeat >= 0.0)) {
          final st = _bowedStats[_bowedStep];
          st['samples'] = st['samples']! + 1;
          st['sum_cents'] = st['sum_cents']! + cents;
          if (inTune) st['hits'] = st['hits']! + 1;
        }
        if (!_bowedMetroOn) {
          if (inTune) {
            _bowedHold += 0.05;
            if (_bowedHold >= 0.55) _advanceBowedNote();
          } else {
            _bowedHold = math.max(0.0, _bowedHold - 0.02);
          }
        }
      }
      return;
    }

    if (_wbActive && _wbStep < _wbNotes.length) {
      _feedTone(_wbInst, _wbNotes[_wbStep], info);
      if (detected) {
        if (MusicTheory.pitchMatchesTarget(midiF, _wbNotes[_wbStep], toleranceCents: 34.0)) {
          _wbHold += 0.05;
          if (_wbHold >= 0.45) _advanceWbNote();
        } else {
          _wbHold = math.max(0.0, _wbHold - 0.02);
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
      if (MusicTheory.pitchMatchesTarget(midiF, _srMicTarget, toleranceCents: 38.0, allowOctaveEquiv: true)) {
        _srMicHold += 0.05;
        if (_srMicHold >= 0.35) {
          _srMicHold = 0.0;
          if (_srKind == 'piano_find') {
            final tm = _srMicTarget;
            _srMicTarget = -1;
            handleAnswer(true, 'Sight-reading mastery! You played ${_fn(tm)} right from the staff!');
          } else if (_srKind == 'scale_play') {
            _advanceScaleStep(_instrumentId);
          }
        }
      } else {
        _srMicHold = math.max(0.0, _srMicHold - 0.02);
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
    if (MusicTheory.pitchMatchesTarget(mf, expected,
        toleranceCents: thin ? 28.0 : 38.0, allowOctaveEquiv: !_echoExactOct && !thin)) {
      _echoMicHold += 0.05;
      if (_echoMicHold >= 0.3) {
        _echoMicHold = 0.0;
        _echoInput(expected, 'mic');
      }
    } else {
      _echoMicHold = math.max(0.0, _echoMicHold - 0.02);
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
        if (LessonSessionScreen.pianoMatchesChord(active, targets)) {
          ae.playChord(targets, duration: 1.4, strumStep: 0.03);
          _hlCorrect = List.of(targets);
          handleAnswer(true, 'Beautiful ${_s(ex['chord_symbol'])} chord via MIDI! ${_s(ex['hint'])}'.trim());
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
          if (target.isNotEmpty && LessonSessionScreen.pianoMatchesChord(active, target)) {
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
    return true;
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
                        hPad, small ? 8 : (isMob ? 10 : 18), hPad, small ? 12 : (isMob ? 14 : 22)),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1020),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildPromptCard(small, isMob),
                            SizedBox(height: small ? 8 : (isMob ? 10 : 16)),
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
    final btnH = isMob ? 46.0 : 44.0;
    final fs = isMob ? 15.0 : 14.0;
    final stage = _cueStage;
    final buttons = <Widget>[];
    if (!teach) {
      if (_hasAudio(ex, type)) {
        buttons.add(StorybookButton(
          key: const Key('listen_again_btn'),
          label: 'Listen Again',
          onPressed: _playPromptAudio,
          fillColor: UITheme.blue,
          shadowColor: UITheme.blueShadow,
          fontSize: fs,
          radius: 14,
          height: btnH,
        ));
      }
      buttons.add(StorybookSoftButton(
        key: const Key('teacher_tip_btn'),
        label: 'Teacher Tip',
        onPressed: () => setState(() => _hintVisible = !_hintVisible),
        tintBg: UITheme.goldTint,
        textColor: UITheme.orangeShadow,
        fontSize: fs,
        height: btnH,
      ));
      if (_isKeyAnchorExercise(type)) {
        buttons.add(Tooltip(
          message: "Hear Do – Mi – Sol – Do in this exercise's home key before you sing",
          child: StorybookButton(
            key: const Key('key_anchor_btn'),
            label: 'Key Anchor',
            onPressed: playKeyAnchor,
            fillColor: UITheme.yellow,
            shadowColor: UITheme.yellowShadow,
            textColor: UITheme.textDark,
            fontSize: fs,
            radius: 14,
            height: btnH,
          ),
        ));
      }
      if (_sightReadToggleTypes.contains(type)) {
        if (stage == AppState.cueStageSightRead) {
          buttons.add(StorybookButton(
            key: const Key('cue_stage_btn'),
            label: 'Sight-Read (Staff Only)',
            onPressed: _toggleSightReadingCues,
            fillColor: UITheme.purple,
            shadowColor: UITheme.purpleShadow,
            fontSize: fs,
            radius: 14,
            height: btnH,
          ));
        } else {
          buttons.add(StorybookSoftButton(
            key: const Key('cue_stage_btn'),
            label: stage == AppState.cueStageBridge ? 'Cues: Bridge (Black Ink)' : 'Cues: Guided',
            onPressed: _toggleSightReadingCues,
            tintBg: stage == AppState.cueStageBridge ? UITheme.skyTint : UITheme.tintSurface(UITheme.purple),
            textColor: stage == AppState.cueStageBridge ? UITheme.blueShadow : UITheme.purpleShadow,
            fontSize: fs,
            height: btnH,
          ));
        }
      }
    }
    return StorybookCard(
      key: const Key('lesson_prompt_card'),
      radius: small ? 18 : 20,
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 18, vertical: small ? 8 : 16),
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
    final children = _buildStage(small, isMob, w);
    final gap = small ? 8.0 : 14.0;
    return StorybookCard(
      key: const Key('lesson_stage_card'),
      radius: small ? 18 : 20,
      padding: EdgeInsets.fromLTRB(
        small ? 8 : (isMob ? 10 : 22),
        small ? 10 : (isMob ? 12 : 20),
        small ? 8 : (isMob ? 10 : 22),
        small ? 10 : (isMob ? 14 : 22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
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

  Widget _thinMeter() => PitchMeterWidget(key: const Key('thin_pitch_meter'), controller: _meter, thinMode: true);

  /// Singing: 54px thin meter on small mobile, full 118px meter on tablet/desktop.
  Widget _voiceMeter(bool small) =>
      PitchMeterWidget(key: const Key('voice_pitch_meter'), controller: _meter, thinMode: small);

  Widget _voiceLane(bool small) => VocalPitchLaneWidget(
        key: ValueKey('vocal_lane_$_exToken'),
        controller: _lane,
        height: small ? 220 : 215,
      );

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
        return _stageStringFind(ex, _currentType == 'guitar_string_find' ? 'guitar' : 'ukulele');
      case 'guitar_chord_build':
      case 'ukulele_chord_build':
        return _stageFrettedChord(ex, _currentType == 'guitar_chord_build' ? 'guitar' : 'ukulele', small);
      case 'chord_progression':
        return _stageChordProgression(ex, small, isMob);
      case 'scale_play':
        return _stageScale(ex, isMob);
      case 'bowed_play_along':
        return _stageBowed(ex, w);
      case 'wind_brass_play':
        return _stageWindBrass(ex);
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
      out.add(GuitarFretboardWidget(
        mode: FretboardMode.diagramView,
        targetChord: _s(ex['guitar_diagram']),
        title: 'Tap to Strum!',
        height: 235,
      ));
    }
    if (ex['ukulele_diagram'] != null) {
      out.add(UkuleleFretboardWidget(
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

    final rows = <Widget>[];
    for (var i = 0; i < choices.length; i += cols) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      if (cols == 1) {
        rows.add(choiceBtn(i));
      } else {
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: choiceBtn(i)),
          const SizedBox(width: 12),
          Expanded(child: i + 1 < choices.length ? choiceBtn(i + 1) : const SizedBox.shrink()),
        ]));
      }
    }
    out.add(Column(key: const Key('mcq_grid'), crossAxisAlignment: CrossAxisAlignment.stretch, children: rows));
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
      guideMidis: guides ?? _pianoGuides,
      selectedMidis: multi ? _pianoSelected : null,
      highlightCorrect: _hlCorrect,
      highlightWrong: _hlWrong,
      fingerHints: _fingerHints,
      onNotePressed: onPressed,
      onSelectionChanged: onSelection,
      keyboardInputEnabled: true,
      height: height,
    );
  }

  // --- Play-from-staff phrase ---
  List<Widget> _stagePhrase(Map<String, dynamic> ex, bool small, bool isMob, double w) {
    final out = <Widget>[];
    final clef = _s(ex['clef'] ?? ex['staff_clef'], 'treble');
    final keySig = _s(ex['key_signature'], 'C');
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

    final staff = StaffWidget(
      key: const Key('phrase_staff'),
      midis: _phraseNotes,
      durations: _phraseDurs,
      clef: clef,
      keySignature: keySig,
      timeSignature: timeSig,
      preferFlats: ex['prefer_flats'] == true,
      colorNotes: _shouldColorStaff(ex),
      highlightIndex: _phraseStep < _phraseNotes.length ? _phraseStep : -1,
      completedCount: _phraseStep,
      height: clef == 'grand' ? 184 : (isMob ? 146 : 166),
    );

    if (nmode == MusicTheory.notationPitchBarOnly) {
      // Tier 3: Singing ONLY -> vocal pitch lane + meter (NO staff!)
      out.add(_voiceLane(small));
      out.add(_voiceMeter(small));
      out.add(_toneCoach());
      out.add(StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Tap Current Note',
        onPressed: _quietTapPhraseNote,
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        fontSize: 15,
        height: 50,
        expand: true,
      ));
      return out;
    }

    final cur = _phraseStep < _phraseNotes.length ? _phraseNotes[_phraseStep] : _phraseNotes.last;
    if (nmode == MusicTheory.notationStaffAndThinPitch) {
      final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        staff,
        const SizedBox(height: 10),
        _thinMeter(),
        const SizedBox(height: 10),
        _toneCoach(),
      ]);
      final board = _hideCues
          ? const SizedBox.shrink()
          : BowedStringWidget(
              key: ValueKey('phrase_bowed_$_exToken'),
              instrumentId: _phraseInst,
              targetMidi: cur,
              liveMidiFloat: _liveMidiF,
              liveDetected: _liveDetected,
              showFingerTapes: _guided,
              onNoteTapped: (m) => _onPhraseNoteInput(m, 'tap'),
              height: 240,
            );
      out.add(w < 720
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 14), board])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 125, child: left),
              const SizedBox(width: 14),
              Expanded(flex: 85, child: board),
            ]));
      out.add(_label(_phraseStatus, key: const Key('phrase_status')));
      out.add(Center(
        child: StorybookSoftButton(
          key: const Key('quiet_room_btn'),
          label: 'Quiet Room: Play Highlighted Note',
          onPressed: () {
            if (_phraseActive && _phraseStep < _phraseNotes.length) {
              final m = _phraseNotes[_phraseStep];
              AudioEngine.instance.playNote(m, duration: 0.75, timbre: _phraseInst, volume: 0.85);
              _onPhraseNoteInput(m, 'tap');
            }
          },
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          height: 44,
        ),
      ));
      return out;
    }

    // Tier 1: set-pitch instruments -> black-ink staff ONLY (no pitch bar!)
    out.add(staff);
    out.add(_toneCoach());
    out.add(_label(_phraseStatus,
        key: const Key('phrase_status'), color: _hideCues ? UITheme.purpleShadow : UITheme.textMuted));
    if (_hideCues) return out;
    final inst = _phraseInst;
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final isG = inst == MusicTheory.instrumentGuitar;
      out.add(isG
          ? GuitarFretboardWidget(
              key: ValueKey('phrase_fret_$_exToken'),
              mode: FretboardMode.freePlay,
              startFret: 1,
              numFrets: 5,
              title: 'Read the staff above & tap the matching Guitar fret!',
              onStringFretTapped: (s, f, m) => _onPhraseNoteInput(m, 'tap'),
              height: 236,
            )
          : UkuleleFretboardWidget(
              key: ValueKey('phrase_fret_$_exToken'),
              mode: FretboardMode.freePlay,
              startFret: 1,
              numFrets: 5,
              title: 'Read the staff above & tap the matching Ukulele fret!',
              onStringFretTapped: (s, f, m) => _onPhraseNoteInput(m, 'tap'),
              height: 236,
            ));
    } else if (inst == MusicTheory.instrumentFlute || inst == MusicTheory.instrumentDizi) {
      final interactive = _cueStage == AppState.cueStageBridge;
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: inst,
        targetMidi: cur,
        interactiveMode: interactive,
        showFingering: _guided,
        onNotePlayed: interactive ? null : (m) => _onPhraseNoteInput(m, 'tap'),
        onFingeringSubmitted: interactive
            ? (matched, detail) {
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
              }
            : null,
        height: 158,
      ));
      if (interactive) {
        out.add(Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          if (inst == MusicTheory.instrumentDizi)
            StorybookSoftButton(
              label: _diziOverblow ? 'Breath: Overblow (High)' : 'Breath: Gentle (Mid)',
              onPressed: () {
                setState(() => _diziOverblow = !_diziOverblow);
                _windKey.currentState?.setUserOverblow(_diziOverblow);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: 13,
            ),
          StorybookButton(
            key: const Key('blow_check_btn'),
            label: 'BLOW & CHECK',
            onPressed: () => _windKey.currentState?.blowAndCheck(),
            fontSize: 14,
            height: 44,
          ),
        ]));
      }
    } else if (inst == MusicTheory.instrumentTrumpet) {
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: TrumpetValveWidget.modeInteractive,
        showGuide: _guided,
        onNoteBlown: (m, v) {
          if (_answered || !_phraseActive) return;
          final st = _trumpetKey.currentState;
          if (st != null && st.matchesTarget()) {
            _onPhraseNoteInput(m, 'tap');
          } else {
            AppState.instance.recordNoteAttempt(_phraseNotes[_phraseStep], false, instrumentId: _instrumentId);
            AudioEngine.instance.playSfx('wrong');
            setState(() {
              _mood = 'oops';
              _phraseStatus =
                  'Check the brass valves (${MusicTheory.trumpetValves(_phraseNotes[_phraseStep])['combo']}) and try again!';
            });
          }
        },
        height: 168,
      ));
      out.add(Center(
        child: StorybookButton(
          key: const Key('blow_check_btn'),
          label: 'BLOW TRUMPET & CHECK',
          onPressed: () => _trumpetKey.currentState?.blowCurrent(),
          fontSize: 15,
          height: 46,
        ),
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
      out.add(_piano(
        start: ps,
        end: pe,
        height: isMob ? 174 : 212,
        labels: _guided,
        guides: const [],
        onPressed: (m) => _onPhraseNoteInput(m, 'tap'),
      ));
    }
    return out;
  }

  // --- Piano find ---
  List<Widget> _stagePianoFind(Map<String, dynamic> ex, bool isMob) {
    final target = _i(ex['target_midi'], 60);
    final earOnly = ex['ear_only'] == true;
    final ps = _i(ex['piano_start_midi'], 60);
    final pe = _i(ex['piano_end_midi'], 76);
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
      out.add(_toneCoach());
      return out;
    }
    out.add(_piano(
      start: ps,
      end: pe,
      height: isMob ? 182 : 230,
      labels: !earOnly && _guided,
      onPressed: (m) => _checkPianoFind(m, ex),
    ));
    return out;
  }

  // --- Chord slot strip ---
  Widget _chordSlotStrip(bool small) {
    final user = {for (final m in _currentChordInput(_pianoSelected)) m % 12};
    final fs = small ? 15.0 : 16.0;
    final pills = <Widget>[];
    for (var i = 0; i < _chordTargetPcs.length; i++) {
      final name = _fn(_chordTargetMidis[i]);
      if (user.contains(_chordTargetPcs[i])) {
        pills.add(_slotPill('$name ✓', UITheme.green, Colors.white, key: Key('chord_slot_$i'), fs: fs));
      } else {
        pills.add(_slotPill(_guided ? '$name ?' : '?', const Color(0xFFEFE6D4), UITheme.textDark,
            key: Key('chord_slot_$i'), fs: fs));
      }
    }
    final extras = [for (final pc in user) if (!_chordTargetPcs.contains(pc)) MusicTheory.midiToNoteName(60 + pc)];
    if (extras.isNotEmpty) {
      pills.add(_slotPill('Extra: ${extras.join(', ')} ✗', const Color(0xFFF6DADA), UITheme.redShadow, fs: 13));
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

  Widget _chordMicBanner() => _banner(
        'Real Instrument Mic: Roll/arpeggiate the chord notes one by one (low → high)!',
        UITheme.tintSurface(UITheme.purple),
        UITheme.purpleShadow,
        key: const Key('chord_mic_banner'),
      );

  // --- Piano chord build ---
  List<Widget> _stagePianoChord(Map<String, dynamic> ex, bool small, bool isMob) {
    final targets = _ints(ex['target_midis']);
    final lo = targets.isEmpty ? 60 : targets.reduce(math.min);
    final hi = targets.isEmpty ? 72 : targets.reduce(math.max);
    final ps = math.min(60, lo - lo % 12);
    final pe = math.max(ps + 16, hi + 2);
    return [
      StaffWidget(
        key: const Key('chord_staff'),
        midis: targets,
        clef: lo < 57 ? 'grand' : 'treble',
        colorNotes: _shouldColorStaff(ex),
        height: lo < 57 ? 184 : (isMob ? 124 : 148),
      ),
      _chordSlotStrip(small),
      if (_chordMicActive) _chordMicBanner(),
      if (!_hideCues)
        _piano(
          start: ps,
          end: pe,
          height: isMob ? 178 : 220,
          multi: true,
          labels: _guided,
          onSelection: _onChordSelectionLive,
        ),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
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
      ]),
    ];
  }

  // --- String find ---
  List<Widget> _stageStringFind(Map<String, dynamic> ex, String kind) {
    final target = _i(ex['target_string']);
    final names = kind == 'guitar' ? MusicTheory.guitarStringNames : MusicTheory.ukuleleStringNames;
    void onTap(int s, int f, int m) {
      if (_answered) return;
      setState(() => _highlightString = target);
      final tName = target < names.length ? names[target] : '?';
      final sName = s < names.length ? names[s] : '?';
      if (s == target) {
        handleAnswer(true, "Nailed it! That's the $tName string!");
      } else {
        handleAnswer(false, 'That was the $sName string — the glowing green one is $tName!');
      }
    }

    return [
      kind == 'guitar'
          ? GuitarFretboardWidget(
              key: ValueKey('string_find_$_exToken'),
              mode: FretboardMode.stringFind,
              highlightString: _highlightString,
              title: 'Tap above the nut to pluck an open string!',
              onStringFretTapped: onTap,
              height: 260,
            )
          : UkuleleFretboardWidget(
              key: ValueKey('string_find_$_exToken'),
              mode: FretboardMode.stringFind,
              highlightString: _highlightString,
              title: 'Tap above the nut to pluck an open ukulele string!',
              onStringFretTapped: onTap,
              height: 255,
            ),
    ];
  }

  Widget _fretted(String kind, String chord, {required bool hideGuide, ValueChanged<List<int>>? onChanged, double height = 260}) {
    final n = kind == 'guitar' ? 6 : 4;
    final guide = hideGuide ? List<int>.filled(n, -1) : null;
    return kind == 'guitar'
        ? GuitarFretboardWidget(
            key: _fretKey,
            mode: FretboardMode.chordBuild,
            targetChord: chord,
            guideFrets: guide,
            onFretsChanged: onChanged,
            height: height,
          )
        : UkuleleFretboardWidget(
            key: _fretKey,
            mode: FretboardMode.chordBuild,
            targetChord: chord,
            guideFrets: guide,
            onFretsChanged: onChanged,
            height: height,
          );
  }

  // --- Guitar / Ukulele chord build ---
  List<Widget> _stageFrettedChord(Map<String, dynamic> ex, String kind, bool small) {
    final sym = _s(ex['chord_symbol']);
    final showGuide = ex['show_guide'] != false && !_hideCues;
    return [
      if (_hasChordSlots) _chordSlotStrip(small),
      if (_chordMicActive) _chordMicBanner(),
      _fretted(kind, sym, hideGuide: !showGuide, height: kind == 'guitar' ? 265 : 260),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
        StorybookButton(
          key: const Key('strum_btn'),
          label: 'STRUM!',
          onPressed: () => _fretKey.currentState?.strumCurrent(),
          fillColor: kind == 'guitar' ? UITheme.orange : UITheme.teal,
          shadowColor: kind == 'guitar' ? UITheme.orangeShadow : UITheme.tealShadow,
          height: 48,
        ),
        StorybookButton(
          key: const Key('check_chord_btn'),
          label: 'Strum & Check',
          onPressed: () => _checkFrettedChord(ex, kind),
          height: 48,
        ),
      ]),
    ];
  }

  // --- Chord progression ---
  List<Widget> _stageChordProgression(Map<String, dynamic> ex, bool small, bool isMob) {
    final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
    final out = <Widget>[];
    final stepper = <Widget>[];
    for (var i = 0; i < _comboChords.length; i++) {
      final done = i < _comboStep;
      final active = i == _comboStep;
      stepper.add(_slotPill(
        _comboChords[i],
        done ? UITheme.green : (active ? UITheme.blue : const Color(0xFFCBD5E4)),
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

    final cur = _comboStep < _comboChords.length ? _comboChords[_comboStep] : _comboChords.last;
    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final kind = inst == MusicTheory.instrumentGuitar ? 'guitar' : 'ukulele';
      final tip = _comboStep + 1 < _comboChords.length
          ? LessonSessionScreen.anchorTipText(inst, cur, _comboChords[_comboStep + 1])
          : '';
      if (tip.isNotEmpty) {
        out.add(_banner(tip, UITheme.goldTint, UITheme.orangeShadow, key: const Key('anchor_tip')));
      }
      if (_hasChordSlots) out.add(_chordSlotStrip(small));
      if (_chordMicActive) out.add(_chordMicBanner());
      out.add(_fretted(kind, cur,
          hideGuide: _hideCues, onChanged: (_) => _onFrettedShapeChanged(inst), height: kind == 'guitar' ? 250 : 245));
      out.add(Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 10, children: [
        StorybookButton(
          key: const Key('strum_btn'),
          label: 'STRUM!',
          onPressed: () => _fretKey.currentState?.strumCurrent(),
          fillColor: kind == 'guitar' ? UITheme.orange : UITheme.teal,
          shadowColor: kind == 'guitar' ? UITheme.orangeShadow : UITheme.tealShadow,
          height: 48,
        ),
        StorybookButton(
          key: const Key('combo_next_btn'),
          label: 'PLAY CHORD & SWITCH',
          onPressed: () => _comboCheckAndSwitch(inst),
          fontSize: 15,
          height: 48,
        ),
      ]));
      return out;
    }
    out.add(_chordSlotStrip(small));
    if (_chordMicActive) out.add(_chordMicBanner());
    if (!_hideCues) {
      final t = _pianoChordMidis(cur);
      final lo = t.isEmpty ? 60 : t.reduce(math.min);
      final hi = t.isEmpty ? 72 : t.reduce(math.max);
      final ps = math.min(60, lo - lo % 12);
      out.add(_piano(
        key: ValueKey('piano_${_exToken}_$_comboStep'),
        start: ps,
        end: math.max(ps + 16, hi + 2),
        height: isMob ? 178 : 215,
        multi: true,
        labels: _guided,
        onSelection: _onChordSelectionLive,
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
    return out;
  }

  // --- Scale ---
  List<Widget> _stageScale(Map<String, dynamic> ex, bool isMob) {
    final inst = _s(ex['instrument_id'], MusicTheory.instrumentPiano);
    final lo = _scaleNotes.reduce(math.min);
    final hi = _scaleNotes.reduce(math.max);
    var clef = 'treble';
    if (lo < 60 && hi >= 62) {
      clef = 'grand';
    } else if (hi < 60) {
      clef = 'bass';
    }
    final out = <Widget>[
      StaffWidget(
        key: const Key('scale_staff'),
        midis: _scaleNotes.take(16).toList(),
        clef: clef,
        colorNotes: _shouldColorStaff(ex),
        highlightIndex: _scaleStep < 16 ? _scaleStep : -1,
        completedCount: _scaleStep,
        height: clef == 'grand' ? 174 : (_hideCues ? 136 : 124),
      ),
    ];
    final pills = <Widget>[];
    for (var i = 0; i < _scaleNotes.length; i++) {
      final lbl = _hideCues
          ? '${i + 1}'
          : (_scaleMultiOct ? _fn(_scaleNotes[i]) : MusicTheory.midiToNoteName(_scaleNotes[i]));
      final done = i < _scaleStep;
      final active = i == _scaleStep;
      pills.add(StorybookPill(
        key: Key('scale_pill_$i'),
        text: lbl,
        backgroundColor: done ? UITheme.green : (active ? UITheme.blue : const Color(0xFFDCE4F0)),
        textColor: done || active ? Colors.white : UITheme.textDark,
        fontSize: _scaleMultiOct ? 13 : 14,
      ));
    }
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: pills));
    if (_hideCues) {
      if (_hasMeter) out.add(_thinMeter());
      out.add(_label(
          'Sight-Reading Mode: Visual instrument hidden! Read the scale on the staff & play your real instrument (Mic) or PC keys!',
          color: UITheme.purpleShadow));
      out.add(_toneCoach());
      return out;
    }
    final sf = _i(ex['start_fret'], 1);
    final nf = _i(ex['num_frets'], 4);
    final next = _scaleStep < _scaleNotes.length ? _scaleNotes[_scaleStep] : _scaleNotes.last;
    if (inst == MusicTheory.instrumentGuitar) {
      out.add(GuitarFretboardWidget(
        key: ValueKey('scale_fret_$_exToken'),
        mode: FretboardMode.freePlay,
        startFret: sf,
        numFrets: nf,
        title: 'Tap fret for: ${_fn(next)}',
        onStringFretTapped: (s, f, m) => _onScaleInput(m, inst),
        height: nf > 4 ? 275 : 240,
      ));
    } else if (inst == MusicTheory.instrumentUkulele) {
      out.add(UkuleleFretboardWidget(
        key: ValueKey('scale_fret_$_exToken'),
        mode: FretboardMode.freePlay,
        startFret: sf,
        numFrets: nf,
        title: 'Tap Ukulele fret for: ${_fn(next)}',
        onStringFretTapped: (s, f, m) => _onScaleInput(m, inst),
        height: nf > 4 ? 275 : 240,
      ));
    } else {
      out.add(_piano(
        start: _i(ex['piano_start_midi'], 60),
        end: _i(ex['piano_end_midi'], 76),
        height: isMob ? 175 : 210,
        labels: _guided,
        onPressed: (m) => _onScaleInput(m, inst),
      ));
    }
    return out;
  }

  // --- Bowed play-along (Violin / Cello) ---
  List<Widget> _stageBowed(Map<String, dynamic> ex, double w) {
    final hide = _hideCues;
    final out = <Widget>[];
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      StorybookButton(
        key: const Key('bowed_mode_btn'),
        label: _bowedMetroOn ? 'Metronome: ON (${_bowedBpm.toInt()} BPM)' : 'Mode: Wait for Pitch',
        onPressed: () => setState(() {
          _bowedMetroOn = !_bowedMetroOn;
          _bowedMetroRunning = false;
          _bowedMetroLbl = _bowedMetroOn
              ? 'Press START METRONOME for a 4-beat count-in, then play each note in time!'
              : 'Practice Mode: Play each note cleanly in tune at your own pace!';
        }),
        fillColor: _bowedMetroOn ? UITheme.orange : UITheme.blue,
        shadowColor: _bowedMetroOn ? UITheme.orangeShadow : UITheme.blueShadow,
        fontSize: 14,
        height: 44,
      ),
      if (_bowedMetroOn)
        StorybookButton(
          key: const Key('bowed_start_metro_btn'),
          label: 'START METRONOME',
          onPressed: _startBowedMetronome,
          fontSize: 14,
          height: 44,
        ),
      StorybookOutlineButton(
        label: '-10 BPM',
        onPressed: () => setState(() => _bowedBpm = math.max(48.0, _bowedBpm - 10)),
        fontSize: 13,
        height: 44,
      ),
      StorybookOutlineButton(
        label: '+10 BPM',
        onPressed: () => setState(() => _bowedBpm = math.min(120.0, _bowedBpm + 10)),
        fontSize: 13,
        height: 44,
      ),
    ]));
    out.add(_label(_bowedMetroLbl, size: 14, key: const Key('bowed_metro_lbl')));
    final pills = <Widget>[];
    for (var i = 0; i < _bowedNotes.length; i++) {
      final done = i < _bowedStep;
      final active = i == _bowedStep;
      pills.add(StorybookPill(
        text: hide ? '#${i + 1}' : _fn(_bowedNotes[i]),
        backgroundColor: done
            ? UITheme.green
            : (active
                ? (_bowedInst == MusicTheory.instrumentViolin ? UITheme.red : UITheme.purple)
                : const Color(0xFFDCE4F0)),
        textColor: done || active ? Colors.white : UITheme.textDark,
      ));
    }
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: pills));
    final cur = _bowedStep < _bowedNotes.length ? _bowedNotes[_bowedStep] : _bowedNotes.last;
    final clef = _s(ex['clef'], _bowedInst == MusicTheory.instrumentCello ? 'bass' : 'treble');
    final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StaffWidget(
        key: const Key('bowed_staff'),
        midis: [cur],
        clef: clef,
        colorNotes: _shouldColorStaff(ex),
        height: hide ? 172 : 160,
      ),
      const SizedBox(height: 10),
      _thinMeter(),
      const SizedBox(height: 10),
      _toneCoach(),
    ]);
    final board = hide
        ? const SizedBox.shrink()
        : BowedStringWidget(
            key: ValueKey('bowed_board_$_exToken'),
            instrumentId: _bowedInst,
            targetMidi: cur,
            liveMidiFloat: _liveMidiF,
            liveDetected: _liveDetected,
            onNoteTapped: (m) {
              if (_answered || !_bowedActive) return;
              if (_bowedStep < _bowedNotes.length && m == _bowedNotes[_bowedStep]) {
                _bowedStats[_bowedStep]['hits'] = 5;
                _bowedStats[_bowedStep]['samples'] = 5;
                _advanceBowedNote();
              }
            },
            height: 268,
          );
    out.add(w < 720
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 14), board])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 115, child: left),
            const SizedBox(width: 14),
            Expanded(flex: 90, child: board),
          ]));
    out.add(Center(
      child: StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Simulate Note',
        onPressed: () {
          if (_answered || !_bowedActive || _bowedStep >= _bowedNotes.length) return;
          AudioEngine.instance.playNote(cur, duration: 0.7, timbre: _bowedInst);
          _bowedStats[_bowedStep]['hits'] = 5;
          _bowedStats[_bowedStep]['samples'] = 5;
          _advanceBowedNote();
        },
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        height: 44,
      ),
    ));
    return out;
  }

  // --- Winds & brass (set-pitch: staff only, NO pitch bar) ---
  List<Widget> _stageWindBrass(Map<String, dynamic> ex) {
    final hide = _hideCues;
    final interactiveValves = ex['interactive_valves'] == true;
    final cur = _wbStep < _wbNotes.length ? _wbNotes[_wbStep] : _wbNotes.last;
    final pills = <Widget>[];
    for (var i = 0; i < _wbNotes.length; i++) {
      final done = i < _wbStep;
      final active = i == _wbStep;
      pills.add(StorybookPill(
        text: hide ? '#${i + 1}' : _fn(_wbNotes[i]),
        backgroundColor: done ? UITheme.green : (active ? UITheme.blue : const Color(0xFFDCE4F0)),
        textColor: done || active ? Colors.white : UITheme.textDark,
      ));
    }
    final out = <Widget>[
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: pills),
      StaffWidget(
        key: const Key('wb_staff'),
        midis: [cur],
        colorNotes: _shouldColorStaff(ex),
        height: hide ? 140 : 124,
      ),
      _toneCoach(),
    ];
    if (hide) {
      out.add(_label('Sight-Read Mode: play the note on your real instrument (Mic listening)!',
          color: UITheme.purpleShadow));
    } else if (_wbInst == MusicTheory.instrumentTrumpet) {
      final interactive = interactiveValves;
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: interactive ? TrumpetValveWidget.modeInteractive : TrumpetValveWidget.modeDiagram,
        showGuide: true,
        onNoteBlown: (m, v) {
          if (_answered || !_wbActive) return;
          if (interactive) {
            final st = _trumpetKey.currentState;
            if (st != null && st.matchesTarget()) {
              _advanceWbNote();
            } else {
              AudioEngine.instance.playSfx('wrong');
              setState(() {
                _mood = 'oops';
                _showHint('Check the brass valve combo: ${MusicTheory.trumpetValves(cur)['combo']}!');
              });
            }
          } else {
            _advanceWbNote();
          }
        },
        height: 174,
      ));
      if (interactive) {
        out.add(Center(
          child: StorybookButton(
            key: const Key('blow_check_btn'),
            label: 'BLOW TRUMPET & CHECK',
            onPressed: () => _trumpetKey.currentState?.blowCurrent(),
            fontSize: 15,
            height: 48,
          ),
        ));
      }
    } else {
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: _wbInst,
        targetMidi: cur,
        showFingering: true,
        onNotePlayed: (m) {
          if (_answered || !_wbActive) return;
          _advanceWbNote();
        },
        height: 160,
      ));
    }
    out.add(Center(
      child: StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Play Note',
        onPressed: () {
          if (_answered || !_wbActive) return;
          AudioEngine.instance.playNote(cur, duration: 0.7, timbre: _wbInst);
          _advanceWbNote();
        },
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        height: 44,
      ),
    ));
    return out;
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
    final out = <Widget>[];
    final remaining = _micTargets.sublist(math.min(_fallbackStep, _micTargets.length - 1));
    if (nmode != MusicTheory.notationPitchBarOnly) {
      final clef = _instrumentId == MusicTheory.instrumentCello
          ? 'bass'
          : (_instrumentId == MusicTheory.instrumentPiano && _micTargets.first < 60 ? 'grand' : 'treble');
      out.add(StaffWidget(
        key: const Key('mic_staff'),
        midis: remaining,
        clef: clef,
        colorNotes: _shouldColorStaff(ex),
        height: clef == 'grand' ? 174 : 150,
      ));
      if (nmode == MusicTheory.notationStaffAndThinPitch) {
        out.add(_thinMeter());
      } else {
        out.add(_label(
            'Play ${_fn(_micTargets.first)} on your ${InstrumentRegistry.getModule(_instrumentId).displayName} (Mic listening) or use the Quiet Room keys below!'));
      }
    } else {
      // Tier 3 Singing: live pitch lane (target note & solfège + voice curve) + meter.
      out.add(_voiceLane(small));
      out.add(_voiceMeter(small));
    }
    out.add(_toneCoach());
    if (nmode == MusicTheory.notationPitchBarOnly) {
      out.add(StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Simulate Pitch',
        onPressed: simulatePitch,
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        fontSize: 15,
        height: 50,
        expand: true,
      ));
    }
    out.add(StorybookSoftButton(
      key: const Key('fallback_toggle_btn'),
      label: _usingFallback ? 'Switch Back to Live Microphone' : 'No Mic / Quiet Room? Tap Piano Keys Instead',
      onPressed: _toggleFallback,
      tintBg: UITheme.bgSubtle,
      textColor: UITheme.textDark,
      fontSize: 15,
      height: 50,
      expand: true,
    ));
    if (_usingFallback) {
      final lo = _micTargets.reduce(math.min);
      final start = (lo - 2).clamp(48, 60);
      out.add(PianoWidget(
        key: ValueKey('fallback_piano_$_exToken'),
        startMidi: start,
        endMidi: start + 16,
        colorKeys: AppState.instance.colorKeysEnabled,
        guideMidis: [_micTargets[math.min(_fallbackStep, _micTargets.length - 1)]],
        keyboardInputEnabled: true,
        onNotePressed: _onFallbackPiano,
        height: 155,
      ));
    }
    return out;
  }

  // --- Curved Vocal Siren Glide (Singing only: NO staff) ---
  List<Widget> _stageVocalGlide(Map<String, dynamic> ex, bool small) {
    // Tier 3 Singing ONLY: curved siren lane (shows NOTE + solfège) + meter, NO staff.
    return [
      _voiceLane(small),
      _voiceMeter(small),
      _toneCoach(),
      StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Simulate Glide',
        onPressed: simulateGlide,
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        fontSize: 15,
        height: 50,
        expand: true,
      ),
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
    final slots = <Widget>[];
    for (var i = 0; i < _echoNotes.length; i++) {
      if (i < _echoStep) {
        slots.add(_slotPill('${_fn(_echoNotes[i])} ✓', UITheme.green, Colors.white, key: Key('echo_slot_$i')));
      } else if (_echoRevealed) {
        slots.add(_slotPill(_fn(_echoNotes[i]), const Color(0xFFF6DADA), UITheme.redShadow, key: Key('echo_slot_$i')));
      } else if (i == 0 && _echoFirstShown && _echoStep == 0) {
        slots.add(_slotPill('${_fn(_echoNotes[0])} ?', UITheme.goldTint, UITheme.orangeShadow, key: Key('echo_slot_$i')));
      } else {
        slots.add(_slotPill('?', const Color(0xFFEFE6D4), UITheme.textDark, key: Key('echo_slot_$i')));
      }
    }
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: slots));
    out.add(Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
      StorybookOutlineButton(
        key: const Key('echo_replay_btn'),
        label: 'Replay Melody',
        onPressed: () {
          if (_answered) return;
          _micIgnoreUntilMs = _nowMs + ((melody.length * 0.55 + 0.6) * 1000).round();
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
                  if (_echoStep == 0) _pianoGuides = [fm];
                });
                _micIgnoreUntilMs = _nowMs + 1100;
                AudioEngine.instance.playNote(fm, duration: 0.9, timbre: timbre, volume: 0.85);
              },
        tintBg: UITheme.goldTint,
        textColor: UITheme.orangeShadow,
        fontSize: 15,
        height: 46,
      ),
    ]));
    out.add(_label('Listen, then play it back by ear! Tap, use MIDI, or play/sing into the Mic.', size: 14));

    if (nmode == MusicTheory.notationPitchBarOnly) {
      out.add(_voiceLane(small));
      out.add(_voiceMeter(small));
      out.add(_toneCoach());
      out.add(StorybookSoftButton(
        key: const Key('quiet_room_btn'),
        label: 'Quiet Room: Simulate Echo',
        onPressed: _simulateEcho,
        tintBg: UITheme.bgSubtle,
        textColor: UITheme.textDark,
        fontSize: 15,
        height: 50,
        expand: true,
      ));
    } else if (_echoInst == MusicTheory.instrumentGuitar || _echoInst == MusicTheory.instrumentUkulele) {
      out.add(_echoInst == MusicTheory.instrumentGuitar
          ? GuitarFretboardWidget(
              key: ValueKey('echo_fret_$_exToken'),
              mode: FretboardMode.freePlay,
              startFret: 1,
              numFrets: 4,
              title: 'Echo it back on the fretboard!',
              onStringFretTapped: (s, f, m) => _echoInput(m, 'touch'),
              height: 240,
            )
          : UkuleleFretboardWidget(
              key: ValueKey('echo_fret_$_exToken'),
              mode: FretboardMode.freePlay,
              startFret: 1,
              numFrets: 4,
              title: 'Echo it back on the ukulele!',
              onStringFretTapped: (s, f, m) => _echoInput(m, 'touch'),
              height: 240,
            ));
    } else if (nmode == MusicTheory.notationStaffAndThinPitch) {
      out.add(BowedStringWidget(
        key: ValueKey('echo_bowed_$_exToken'),
        instrumentId: _echoInst,
        targetMidi: _echoNotes.reduce(math.max),
        liveMidiFloat: _liveMidiF,
        liveDetected: _liveDetected,
        sightReadMode: true,
        onNoteTapped: (m) => _echoInput(m, 'touch'),
        height: isMob ? 210 : 240,
      ));
      out.add(_thinMeter());
      out.add(_toneCoach());
    } else if (_echoInst == MusicTheory.instrumentFlute || _echoInst == MusicTheory.instrumentDizi) {
      final cur = _echoStep < _echoNotes.length ? _echoNotes[_echoStep] : _echoNotes.last;
      out.add(WindFingeringWidget(
        key: _windKey,
        instrumentId: _echoInst,
        targetMidi: cur,
        interactiveMode: true,
        showFingering: false,
        onFingeringSubmitted: (matched, detail) {
          if (!_echoActive || _echoStep >= _echoNotes.length) return;
          _echoInput(matched ? _echoNotes[_echoStep] : _i(detail['user_midi'], -1), 'touch');
        },
        height: 160,
      ));
      out.add(Center(
        child: StorybookButton(
          label: 'BLOW & CHECK',
          onPressed: () => _windKey.currentState?.blowAndCheck(),
          fontSize: 14,
          height: 44,
        ),
      ));
      out.add(_toneCoach());
    } else if (_echoInst == MusicTheory.instrumentTrumpet) {
      final cur = _echoStep < _echoNotes.length ? _echoNotes[_echoStep] : _echoNotes.last;
      out.add(TrumpetValveWidget(
        key: _trumpetKey,
        targetMidi: cur,
        mode: TrumpetValveWidget.modeInteractive,
        showGuide: false,
        hideTargetName: true,
        onNoteBlown: (m, v) {
          if (!_echoActive || _echoStep >= _echoNotes.length) return;
          final st = _trumpetKey.currentState;
          _echoInput(st != null && st.matchesTarget() ? _echoNotes[_echoStep] : -1, 'touch');
        },
        height: 174,
      ));
      out.add(Center(
        child: StorybookButton(
          label: 'BLOW TRUMPET & CHECK',
          onPressed: () => _trumpetKey.currentState?.blowCurrent(),
          fontSize: 15,
          height: 46,
        ),
      ));
      out.add(_toneCoach());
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
        onPressed: (m) => _echoInput(m, 'touch'),
      ));
    }
    return out;
  }
}
