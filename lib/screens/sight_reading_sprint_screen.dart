// 60-Second Sight-Reading Sprint & Weak-Notes Focus Trainer.
//
// Enforces Mulingo's 3-Tier Instrument Notation Policy (AGENTS.md §4A):
//   - Set-Pitch Instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet):
//       classic black-ink StaffWidget ONLY (NEVER a pitch bar!).
//   - Variable-Pitch Bowed Strings (Violin, Cello):
//       classic black-ink StaffWidget + sleek thin PitchMeterWidget.
//   - Singing (Voice):
//       VocalPitchLaneWidget + thin PitchMeterWidget + Target/Heard display (NO staff!).
//
// Supports 4 seamless answer inputs:
//   1. Chunky 7-letter Note Pad (+ Flat / Natural / Sharp modifier) OR the
//      interactive instrument underneath (Piano keys, Guitar/Ukulele neck,
//      Violin/Cello fingerboard, Flute keys, Dizi holes, Trumpet valves).
//   2. Native USB / Bluetooth MIDI keyboard (`MidiInputEngine.noteStream`).
//   3. Live microphone pitch detection (`MicPitchEngine.pitchStream`).
//   4. PC keyboard shortcuts (A..G letters, [ / ] accidentals, Space to hear,
//      Enter to blow wind/brass).
//
// Every answer is recorded to BOTH `AppState.recordNoteAttempt` (per-note
// mastery) AND `AppState.recordSkillAttempt` (Spaced-Repetition memory).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/exercise_generator.dart';
import '../dsp/acoustic_coach.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

/// 60-second Sight-Reading Sprint & Weak-Notes Focus drill.
class SightReadingSprintScreen extends StatefulWidget {
  const SightReadingSprintScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.onCelebrationRequested,
  });

  final MulingoRouter router;

  /// Fired after a strong finished run (shell can show confetti).
  final VoidCallback? onCelebrationRequested;

  static const double sprintDurationSec = 60.0;
  static const int weakDrillCount = 12;
  static const double smallMobileBreakpoint = 560.0;
  static const double narrowBreakpoint = 640.0;
  static const List<String> noteLetters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  static const Map<String, int> letterToPc = {
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };

  /// Treble / Bass staff memory aid for a missed note.
  static String noteMnemonic(int midi, String clef) {
    final useBass = clef == 'bass' || (clef == 'grand' && midi < 60);
    if (useBass) {
      switch (midi) {
        case 36:
          return '2 ledger lines below Bass staff — Open C string on Cello (C2)!';
        case 38:
          return 'Just below the 1st ledger line under Bass staff (D2).';
        case 40:
          return '1st ledger line below Bass staff (E2).';
        case 41:
          return 'Space right below Bass Line 1 (G2) -> F2.';
        case 43:
          return 'Bass Line 1 (Good Boys Do Fine Always -> G).';
        case 45:
          return 'Bass Space 1 (All Cows Eat Grass -> A).';
        case 47:
          return 'Bass Line 2 (Good Boys Do Fine Always -> B).';
        case 48:
          return 'Bass Space 2 (All Cows Eat Grass -> C).';
        case 50:
          return 'Bass Line 3 (Good Boys Do Fine Always -> D).';
        case 52:
          return 'Bass Space 3 (All Cows Eat Grass -> E).';
        case 53:
          return 'Bass Line 4 (between the Bass clef dots -> F).';
        case 55:
          return 'Bass Space 4 (All Cows Eat Grass -> G).';
        case 57:
          return 'Bass Line 5 (top line -> A).';
        case 59:
          return 'Just above the top Bass line -> B3.';
        case 60:
          return 'Middle C sits on the 1st ledger line above the Bass staff (C4)!';
        default:
          return 'Count from F3 (line 4 between the Bass dots)!';
      }
    }
    switch (midi) {
      case 52:
        return '3 ledger lines below Treble staff (written E3)!';
      case 53:
        return 'Below the 2nd ledger line under Treble staff (written F3).';
      case 55:
        return 'Space right below the 2nd ledger line under Treble staff (G3)!';
      case 57:
        return '2nd ledger line below Treble staff (A3)!';
      case 58:
        return 'Space right below Middle C ledger line with a flat (Bb3)!';
      case 59:
        return 'Space right below the Middle C ledger line (B3)!';
      case 60:
        return 'Middle C sits on its own ledger line below Treble!';
      case 62:
        return 'D4 hangs just below the bottom Treble line (E4).';
      case 64:
        return 'Treble Line 1 (Every Good Boy Does Fine -> E).';
      case 65:
        return 'Treble Space 1 (F-A-C-E -> F).';
      case 67:
        return 'Treble Line 2 (G-clef swirl -> G).';
      case 69:
        return 'Treble Space 2 (F-A-C-E -> A).';
      case 71:
        return 'Treble Line 3 (Every Good Boy Does Fine -> B).';
      case 72:
        return 'Treble Space 3 (F-A-C-E -> C).';
      case 73:
        return 'Treble Space 3 (C5) raised a half step -> C♯5 / D♭5!';
      case 74:
        return 'Treble Line 4 (Every Good Boy Does Fine -> D).';
      case 76:
        return 'Treble Space 4 (F-A-C-E -> E).';
      case 77:
        return 'Treble Line 5 (Every Good Boy Does Fine -> F).';
      case 78:
        return 'Treble Line 5 (F5) raised a half step -> F♯5 / G♭5!';
      case 79:
        return 'G5 sits right on top of the 5th Treble line!';
      case 81:
        return 'A5 sits on the 1st ledger line above Treble!';
      case 83:
        return 'B5 sits right above the 1st ledger line (A5) above Treble!';
      case 84:
        return 'C6 sits on the 2nd ledger line above Treble!';
      case 85:
        return '2nd ledger line above Treble (C6) raised a half step -> C♯6!';
      case 86:
        return 'D6 sits right on top of the 2nd ledger line (C6) above Treble!';
      default:
        return 'Use Treble spaces F-A-C-E and lines E-G-B-D-F!';
    }
  }

  /// Label of the "show instrument underneath" toggle for [inst].
  static String instrumentToggleLabel(String inst) {
    switch (inst) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        return 'Piano Keys';
      case MusicTheory.instrumentGuitar:
        return 'Guitar Neck';
      case MusicTheory.instrumentUkulele:
        return 'Ukulele Neck';
      case MusicTheory.instrumentViolin:
        return 'Violin Board';
      case MusicTheory.instrumentCello:
        return 'Cello Board';
      case MusicTheory.instrumentOtamatone:
        return 'Otamatone';
      case MusicTheory.instrumentFlute:
        return 'Flute Keys';
      case MusicTheory.instrumentDizi:
        return 'Dizi Holes';
      case MusicTheory.instrumentTrumpet:
        return 'Trumpet Valves';
      default:
        return 'Instrument';
    }
  }

  @override
  State<SightReadingSprintScreen> createState() => SightReadingSprintScreenState();
}

class _SummaryPill {
  const _SummaryPill(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;
}

/// Public state so hubs can call [stopSprint] / [refresh] via a GlobalKey.
class SightReadingSprintScreenState extends State<SightReadingSprintScreen> {
  static const Color _missTint = Color(0xFFFCEEEA);
  static const Color _missFlash = Color(0xFFFDF3EF);
  static const Duration _tick = Duration(milliseconds: 100);

  /// Best sprint score per instrument for the active app session.
  static final Map<String, int> _bestScores = {};

  // Session state
  String _mode = 'sprint'; // 'sprint' | 'weak'
  bool _isRunning = false;
  double _timeRemaining = SightReadingSprintScreen.sprintDurationSec;
  double _elapsedSec = 0.0;
  List<Map<String, dynamic>> _cards = [];
  int _cardIdx = 0;
  int _score = 0;
  int _attempts = 0;
  int _streak = 0;
  int _bestStreak = 0;
  final Map<int, int> _missedCounts = {};
  int _accidentalMod = 0; // -1 flat, 0 natural, +1 sharp
  bool _useInstrumentInput = false;
  bool _micEnabled = false;
  double _micHoldSec = 0.0;
  double _micCooldown = 0.0;
  String _flashKind = ''; // 'hit' | 'miss' | ''
  String _builtInstrument = '';
  String _lastVocalRangeSig = '';
  int _currentTargetMidi = 60;
  double _lastWidth = 1280.0;
  bool _tickerEnabled = true;

  // Feedback banner
  String _feedbackText =
      'Press START SPRINT (or tap a note) — answer with Note Pad, A–G keys, USB/BT MIDI, or Mic!';
  Color _feedbackBg = UITheme.bgSubtle;
  Color _feedbackBorder = UITheme.borderHairline;
  Color _feedbackFg = UITheme.textMuted;

  // Summary banner
  bool _summaryVisible = false;
  String _summaryTitle = '60s Sprint Complete!';
  bool _summaryNewBest = false;
  List<_SummaryPill> _summaryPills = const [];
  String _summaryWeakText = '';

  // Controllers & keys
  final PitchMeterController _pitchCtrl = PitchMeterController(instrumentId: MusicTheory.instrumentViolin);
  final VocalPitchLaneController _laneCtrl = VocalPitchLaneController(allowOctaveEquiv: true);
  final ToneCoachController _toneCtrl = ToneCoachController();
  final ValueNotifier<String> _heardText = ValueNotifier<String>('HEARD: --');
  final ValueNotifier<Map<String, dynamic>> _bowedLive =
      ValueNotifier<Map<String, dynamic>>(const {'midi_float': -1.0, 'detected': false});
  final GlobalKey<PianoWidgetState> _pianoKey = GlobalKey<PianoWidgetState>();
  final GlobalKey<WindFingeringWidgetState> _windKey = GlobalKey<WindFingeringWidgetState>();
  final GlobalKey<TrumpetValveWidgetState> _trumpetKey = GlobalKey<TrumpetValveWidgetState>();

  Timer? _loopTimer;
  Timer? _flashTimer;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  StreamSubscription<MidiNoteEvent>? _midiSub;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _laneCtrl.onAllCompleted = _onVocalLaneLocked;
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    _midiSub = MidiInputEngine.instance.noteStream.listen(_onMidiNote);
    MidiInputEngine.instance.addListener(_onMidiDevicesChanged);
    AppState.instance.addListener(_onAppStateChanged);
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    _rebuildForInstrument(AppState.instance.activeInstrument);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.of(context);
  }

  @override
  void dispose() {
    _loopTimer?.cancel();
    _flashTimer?.cancel();
    _micSub?.cancel();
    _midiSub?.cancel();
    MidiInputEngine.instance.removeListener(_onMidiDevicesChanged);
    AppState.instance.removeListener(_onAppStateChanged);
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    if (_micEnabled) {
      _micEnabled = false;
      MicPitchEngine.instance.stopListening();
    }
    _laneCtrl.onAllCompleted = null;
    _pitchCtrl.dispose();
    _laneCtrl.dispose();
    _toneCtrl.dispose();
    _heardText.dispose();
    _bowedLive.dispose();
    super.dispose();
  }

  String _vocalRangeSig() {
    final app = AppState.instance;
    final pr = app.getPersonalVocalRange();
    return '${app.vocalRangeId}:${pr['calibrated']}:${pr['low']}:${pr['high']}:${pr['comfortable_home']}';
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final isVoice = _module(_inst).notationMode == MusicTheory.notationPitchBarOnly;
    if (AppState.instance.activeInstrument != _builtInstrument ||
        (isVoice && _vocalRangeSig() != _lastVocalRangeSig)) {
      refresh();
    }
  }

  void _onMidiDevicesChanged() {
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  String get mode => _mode;
  bool get isRunning => _isRunning;
  int get score => _score;
  int get streak => _streak;
  int get attempts => _attempts;
  int get currentTargetMidi => _currentTargetMidi;
  double get timeRemaining => _timeRemaining;
  bool get isSummaryVisible => _summaryVisible;
  String get feedbackText => _feedbackText;
  String get masteredPillText => 'Mastered: ${_masteredCount()}';

  bool get isUsingInstrumentInput => _useInstrumentInput && _supportsInstrumentUnderneath(_inst);

  void setUseInstrumentInput(bool enabled) {
    setState(() => _useInstrumentInput = enabled && _supportsInstrumentUnderneath(_inst));
  }

  /// Re-reads the active instrument from AppState (rebuilding notation if it changed).
  void refresh() {
    if (!mounted) return;
    final inst = _inst;
    final isVoice = _module(inst).notationMode == MusicTheory.notationPitchBarOnly;
    if (inst != _builtInstrument || (isVoice && _vocalRangeSig() != _lastVocalRangeSig)) {
      if (_isRunning) stopSprint();
      setState(() => _rebuildForInstrument(inst));
    } else {
      setState(() {});
    }
  }

  void startSprint([String mode = 'sprint']) {
    final inst = _inst;
    final isVoice = _module(inst).notationMode == MusicTheory.notationPitchBarOnly;
    setState(() {
      _mode = mode == 'weak' ? 'weak' : 'sprint';
      if (inst != _builtInstrument || (isVoice && _vocalRangeSig() != _lastVocalRangeSig)) {
        _rebuildForInstrument(inst);
      }
      _isRunning = true;
      _timeRemaining = SightReadingSprintScreen.sprintDurationSec;
      _elapsedSec = 0.0;
      _score = 0;
      _attempts = 0;
      _streak = 0;
      _bestStreak = 0;
      _missedCounts.clear();
      _accidentalMod = 0;
      _micHoldSec = 0.0;
      _micCooldown = 0.0;
      _clearFlash();

      final weak = AppState.instance.getWeakNotes(inst, limit: 6);
      final count = _mode == 'weak' ? SightReadingSprintScreen.weakDrillCount : 24;
      _cards = _fitCardsForInstrument(
          inst, ExerciseGenerator.generateSightReadingSprint(inst, weakMidis: weak, count: count));
      _cardIdx = 0;
      _summaryVisible = false;
      _displayCurrentCard();

      if (isVoice && !_micEnabled) {
        _micEnabled = true;
        MicPitchEngine.instance.startListening(instrumentId: inst);
      }

      if (_mode == 'weak') {
        _setFeedback(
          isVoice
              ? 'Weak Notes Focus — sing each target pitch steadily into your mic!'
              : 'Weak Notes Focus — take your time and build rock-solid recognition!',
          UITheme.skyTint,
          UITheme.blue,
          UITheme.blueShadow,
        );
      } else {
        _setFeedback(
          isVoice
              ? 'Sing Fast! Match each target pitch with your voice (or tap Simulate Pitch in a quiet room)!'
              : 'Go! Read each black-ink note as fast as you can — tap, press A–G, or play MIDI!',
          UITheme.sageTint,
          UITheme.green,
          UITheme.greenShadow,
        );
      }
    });
    _loopTimer?.cancel();
    _loopTimer = Timer.periodic(_tick, (_) => _onLoopTick(_tick.inMicroseconds / 1e6));
    AudioEngine.instance.playSfx('tap');
  }

  void stopSprint() {
    _loopTimer?.cancel();
    _loopTimer = null;
    if (!mounted) {
      _isRunning = false;
      return;
    }
    setState(() {
      _isRunning = false;
      _clearFlash();
      _micHoldSec = 0.0;
      if (_micEnabled) {
        _micEnabled = false;
        MicPitchEngine.instance.stopListening();
      }
    });
  }

  /// Submits a Note-Pad letter answer (applies the current accidental modifier).
  void submitLetterAnswer(String letter) => _submitLetterAnswer(letter);

  /// Grades a played MIDI note (piano key / MIDI keyboard / mic lock).
  void submitMidiAnswer(int midi, {bool fromMidi = false}) {
    if (!_isRunning) startSprint(_mode);
    _gradeMidiAnswer(midi, fromMidi);
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  String get _inst => AppState.instance.activeInstrument;

  InstrumentModule _module(String inst) => InstrumentRegistry.getModule(inst);

  bool _supportsInstrumentUnderneath(String inst) =>
      _module(inst).notationMode != MusicTheory.notationPitchBarOnly;

  int _masteredCount() => AppState.instance.getMasteredNoteCount(instrumentId: _inst);

  bool get _isSmallMobile => _lastWidth < SightReadingSprintScreen.smallMobileBreakpoint;

  bool get _isVoice => _module(_inst).notationMode == MusicTheory.notationPitchBarOnly;

  List<Map<String, dynamic>> _fitCardsForInstrument(String inst, List<Map<String, dynamic>> raw) {
    if (_module(inst).notationMode != MusicTheory.notationPitchBarOnly) return raw;
    final rng = ExerciseGenerator.getComfortRange(
      MusicTheory.instrumentVoice,
      vocalRangeId: AppState.instance.vocalRangeId,
    );
    return [
      for (final card in raw)
        () {
          final copy = Map<String, dynamic>.from(card);
          var m = (copy['target_midi'] as num?)?.toInt() ?? rng.min;
          while (m < rng.min) {
            m += 12;
          }
          while (m > rng.max) {
            m -= 12;
          }
          copy['target_midi'] = m.clamp(rng.min, rng.max);
          return copy;
        }(),
    ];
  }

  int _vocalTonicMidi() {
    final pr = AppState.instance.getPersonalVocalRange();
    if (pr['calibrated'] == true) {
      return (pr['comfortable_home'] as num?)?.toInt() ?? 60;
    }
    return (MusicTheory.getVocalRange(AppState.instance.vocalRangeId)['home_midi'] as num?)
            ?.toInt() ??
        60;
  }

  void _rebuildForInstrument(String inst) {
    _builtInstrument = inst;
    _lastVocalRangeSig = _vocalRangeSig();
    final mod = _module(inst);
    if (!_supportsInstrumentUnderneath(inst)) _useInstrumentInput = false;
    final tonic = mod.notationMode == MusicTheory.notationPitchBarOnly ? _vocalTonicMidi() : 60;
    _pitchCtrl.preferFlats = mod.preferFlats;
    _pitchCtrl.tonicMidi = tonic;
    _laneCtrl.tonicMidi = tonic;
    _pitchCtrl.setTargetMidi(_currentTargetMidi, instrumentId: inst);
    _toneCtrl.reset();
    _heardText.value = 'HEARD: --';
    _bowedLive.value = const {'midi_float': -1.0, 'detected': false};
    _preparePreviewQueue(inst);
    _displayCurrentCard();
  }

  void _preparePreviewQueue(String inst) {
    final weak = AppState.instance.getWeakNotes(inst, limit: 6);
    _cards = _fitCardsForInstrument(
      inst,
      ExerciseGenerator.generateSightReadingSprint(
        inst,
        weakMidis: weak,
        count: SightReadingSprintScreen.weakDrillCount,
      ),
    );
    _cardIdx = 0;
  }

  Map<String, dynamic> _currentCard() {
    final inst = _inst;
    if (_cards.isEmpty) _preparePreviewQueue(inst);
    if (_cardIdx >= _cards.length) {
      final weak = AppState.instance.getWeakNotes(inst, limit: 6);
      _cards.addAll(_fitCardsForInstrument(
          inst, ExerciseGenerator.generateSightReadingSprint(inst, weakMidis: weak, count: 16)));
    }
    return _cards[_cardIdx];
  }

  void _displayCurrentCard() {
    final card = _currentCard();
    final midi = (card['target_midi'] as num?)?.toInt() ?? 60;
    _currentTargetMidi = midi;
    final tonic = _module(_inst).notationMode == MusicTheory.notationPitchBarOnly
        ? _vocalTonicMidi()
        : 60;
    _pitchCtrl.tonicMidi = tonic;
    _laneCtrl.tonicMidi = tonic;
    _pitchCtrl.setTargetMidi(midi, instrumentId: _inst);
    _laneCtrl.configureTargets([midi], holdSec: 0.35);
  }

  void _clearFlash() {
    _flashTimer?.cancel();
    _flashTimer = null;
    _flashKind = '';
  }

  void _triggerStageFlash(String kind) {
    _flashKind = kind;
    _flashTimer?.cancel();
    _flashTimer = Timer(Duration(milliseconds: kind == 'hit' ? 280 : 360), () {
      if (!mounted) return;
      setState(() => _flashKind = '');
    });
  }

  void _setFeedback(String text, Color bg, Color border, Color fg) {
    _feedbackText = text;
    _feedbackBg = bg;
    _feedbackBorder = border;
    _feedbackFg = fg;
  }

  void _onLoopTick(double dt) {
    if (!mounted || !_isRunning) return;
    if (_micCooldown > 0.0) _micCooldown = math.max(0.0, _micCooldown - dt);
    _elapsedSec += dt;
    if (_mode == 'sprint') {
      final prevSecs = _timeRemaining.ceil();
      _timeRemaining = math.max(0.0, _timeRemaining - dt);
      if (_timeRemaining <= 0.0) {
        _finishSprint();
        return;
      }
      if (_timeRemaining.ceil() != prevSecs) setState(() {});
    }
  }

  // ---------------------------------------------------------------------------
  // Input handlers
  // ---------------------------------------------------------------------------

  bool _onKeyEvent(KeyEvent event) {
    if (!mounted || !_isRunning || !_tickerEnabled) return false;
    if (event is! KeyDownEvent) return false;
    final kb = HardwareKeyboard.instance;
    if (kb.isControlPressed || kb.isAltPressed || kb.isMetaPressed) return false;
    final focusWidget = FocusManager.instance.primaryFocus?.context?.widget;
    if (focusWidget is EditableText) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final Map<LogicalKeyboardKey, String> letters = {
      LogicalKeyboardKey.keyC: 'C',
      LogicalKeyboardKey.keyD: 'D',
      LogicalKeyboardKey.keyE: 'E',
      LogicalKeyboardKey.keyF: 'F',
      LogicalKeyboardKey.keyG: 'G',
      LogicalKeyboardKey.keyA: 'A',
      LogicalKeyboardKey.keyB: 'B',
      LogicalKeyboardKey.keyZ: 'C',
      LogicalKeyboardKey.keyX: 'D',
      LogicalKeyboardKey.keyV: 'F',
      LogicalKeyboardKey.keyN: 'A',
      LogicalKeyboardKey.keyM: 'B',
    };
    final letter = letters[key];
    if (letter != null) {
      _submitLetterAnswer(letter);
      return true;
    }
    if (key == LogicalKeyboardKey.bracketLeft || key == LogicalKeyboardKey.minus) {
      _setAccidentalMod(_accidentalMod != -1 ? -1 : 0);
      return true;
    }
    if (key == LogicalKeyboardKey.bracketRight || key == LogicalKeyboardKey.equal) {
      _setAccidentalMod(_accidentalMod != 1 ? 1 : 0);
      return true;
    }
    if (key == LogicalKeyboardKey.space) {
      _playCurrentTargetNote();
      return true;
    }
    if ((key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) && isUsingInstrumentInput) {
      final wind = _windKey.currentState;
      if (wind != null) {
        wind.blowAndCheck();
        return true;
      }
      final trumpet = _trumpetKey.currentState;
      if (trumpet != null) {
        trumpet.blowCurrent();
        return true;
      }
    }
    return false;
  }

  void _onLetterButtonPressed(String letter) {
    if (!_isRunning) startSprint(_mode);
    _submitLetterAnswer(letter);
  }

  void _submitLetterAnswer(String letter) {
    final basePc = SightReadingSprintScreen.letterToPc[letter];
    if (!_isRunning || basePc == null) return;
    final ansPc = MusicTheory.posMod(basePc + _accidentalMod, 12);
    final accLabel = _accidentalMod > 0 ? '♯' : (_accidentalMod < 0 ? '♭' : '');
    final display = '$letter$accLabel';
    _accidentalMod = 0;
    final targetMidi = (_currentCard()['target_midi'] as num?)?.toInt() ?? 60;
    final hit = ansPc == MusicTheory.posMod(targetMidi, 12);
    _applyGradeResult(hit, display, '');
  }

  void _onPianoKeyPressed(int midi) {
    if (!_isRunning) startSprint(_mode);
    _gradeMidiAnswer(midi, false);
  }

  void _onFretboardNoteTapped(int stringIdx, int fret, int midi) {
    if (!_isRunning) startSprint(_mode);
    _gradeMidiAnswer(midi, false);
  }

  void _onWindFingeringSubmitted(bool matched, Map<String, dynamic> detail) {
    if (!_isRunning) startSprint(_mode);
    final hint = (detail['hint_label'] ?? '').toString();
    if (matched) {
      _applyGradeResult(true, hint, hint.isNotEmpty ? '  ·  $hint' : '');
      return;
    }
    String wrong;
    if (_inst == MusicTheory.instrumentDizi &&
        detail['holes_match'] == true &&
        detail['register_match'] == false) {
      final needOb = detail['target_overblow'] == true;
      wrong = 'wrong breath (holes matched — try ${needOb ? 'Overblow High' : 'Gentle Mid'}!)';
    } else {
      wrong = 'that fingering (try $hint)';
    }
    _applyGradeResult(false, wrong, '');
  }

  void _onTrumpetBlown(int midi, List<bool> valves) {
    final trumpet = _trumpetKey.currentState;
    if (trumpet == null) return;
    if (!_isRunning) startSprint(_mode);
    final matched = trumpet.matchesTarget();
    final combo = (MusicTheory.trumpetValves(_currentTargetMidi)['combo'] ?? 'OPEN').toString();
    if (matched) {
      _applyGradeResult(true, combo, '  ·  $combo');
    } else {
      _applyGradeResult(false, 'those valves (try $combo)', '');
    }
  }

  void _onMidiNote(MidiNoteEvent ev) {
    if (!ev.isNoteOn || !mounted || !_isRunning || !_tickerEnabled) return;
    final timbre = _module(_inst).timbre;
    AudioEngine.instance.playNote(
      ev.midi,
      duration: 0.35,
      timbre: timbre,
      volume: ev.normalizedVelocity.clamp(0.35, 1.0).toDouble(),
    );
    _pianoKey.currentState?.flashNote(ev.midi, seconds: 0.25);
    _gradeMidiAnswer(ev.midi, true);
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || !_micEnabled || !_tickerEnabled) return;
    final inst = _inst;
    final mode = _module(inst).notationMode;
    final detected = info['detected'] == true;
    if (mode != MusicTheory.notationStaffOnly) _pitchCtrl.feedPitch(info);
    if (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello) {
      _bowedLive.value = {
        'midi_float': (info['midi_float'] as num?)?.toDouble() ?? -1.0,
        'detected': detected,
      };
    }
    if (mode != MusicTheory.notationPitchBarOnly) {
      final hist = (info['acoustic_history'] as List?) ?? const [];
      _toneCtrl.feedAdvice(ToneCoachAdvice.fromMap(AcousticCoach.evaluate(inst, _currentTargetMidi, info, hist)));
    }
    final isVoice = mode == MusicTheory.notationPitchBarOnly;
    if (isVoice) {
      _laneCtrl.feedPitch(info, MicPitchEngine.analysisInterval);
      _heardText.value = detected ? 'HEARD: ${info['full_name'] ?? '--'}' : 'HEARD: --';
    }

    if (!_isRunning || _micCooldown > 0.0) return;
    // VocalPitchLaneController handles its own hold lock via onAllCompleted.
    if (isVoice) return;

    const dt = MicPitchEngine.analysisInterval;
    if (!detected) {
      _micHoldSec = math.max(0.0, _micHoldSec - dt * 0.6);
      return;
    }
    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final matched = MusicTheory.pitchMatchesTarget(
      midiF,
      _currentTargetMidi,
      toleranceCents: 42.0,
      allowOctaveEquiv: true,
    );
    if (matched) {
      _micHoldSec += dt;
      if (_micHoldSec >= 0.22) {
        _micHoldSec = 0.0;
        _micCooldown = 0.45;
        _gradeMidiAnswer(_currentTargetMidi, false);
      }
    } else {
      _micHoldSec = math.max(0.0, _micHoldSec - dt * 0.4);
    }
  }

  void _onVocalLaneLocked() {
    if (!mounted || !_isRunning) return;
    _micCooldown = 0.45;
    // Defer so we never mutate the lane controller inside its own notify cycle.
    scheduleMicrotask(() {
      if (mounted && _isRunning) _gradeMidiAnswer(_currentTargetMidi, false);
    });
  }

  // ---------------------------------------------------------------------------
  // Grading
  // ---------------------------------------------------------------------------

  void _gradeMidiAnswer(int playedMidi, bool fromMidi) {
    if (!_isRunning) return;
    final card = _currentCard();
    final mod = _module(_inst);
    final clef = (card['clef'] ?? mod.sprintClef).toString();
    final targetMidi = (card['target_midi'] as num?)?.toInt() ?? 60;
    final isGrandStaff = clef == 'grand' || mod.supportsGrandStaff;
    final requireExactOctave = isGrandStaff && (isUsingInstrumentInput || fromMidi);
    final samePc = MusicTheory.posMod(playedMidi, 12) == MusicTheory.posMod(targetMidi, 12);
    final hit = requireExactOctave ? playedMidi == targetMidi : (playedMidi == targetMidi || samePc);
    final octaveNote = (hit && playedMidi != targetMidi && fromMidi) ? ' (octave match)' : '';
    final givenLabel = (!hit && requireExactOctave && samePc)
        ? '${MusicTheory.midiToFullName(playedMidi)} (wrong octave)'
        : MusicTheory.midiToFullName(playedMidi);
    _applyGradeResult(hit, givenLabel, octaveNote);
  }

  void _applyGradeResult(bool hit, String givenLabel, String extraTag) {
    if (!_isRunning) return;
    final inst = _inst;
    final mod = _module(inst);
    final card = _currentCard();
    final targetMidi = (card['target_midi'] as num?)?.toInt() ?? 60;
    final clef = (card['clef'] ?? mod.sprintClef).toString();
    final timbre = (card['timbre'] ?? mod.timbre).toString();
    final fullName = MusicTheory.midiToFullName(targetMidi, preferFlats: mod.preferFlats);
    final solfege = mod.notationMode == MusicTheory.notationPitchBarOnly
        ? MusicTheory.midiToMovableSolfege(targetMidi, _vocalTonicMidi())
        : MusicTheory.midiToSolfege(targetMidi);

    _attempts += 1;
    AppState.instance.recordNoteAttempt(targetMidi, hit, instrumentId: inst);
    // Every Sight-Reading answer also strengthens the learner's Spaced Repetition memory.
    AppState.instance.recordSkillAttempt(
      'note_$targetMidi',
      'note',
      fullName,
      hit,
      meta: {'midi': targetMidi},
      instrumentId: inst,
    );

    if (hit) {
      _score += 1;
      _streak += 1;
      _bestStreak = math.max(_bestStreak, _streak);
      if (_micEnabled) MicPitchEngine.instance.suppressForMs(400);
      AudioEngine.instance.playNote(targetMidi, duration: 0.32, timbre: timbre, volume: 0.78);
      AudioEngine.instance.playSfx('correct');
      _triggerStageFlash('hit');
      final combo = _streak >= 2 ? '  ·  x$_streak Streak!' : '';
      _setFeedback(
        'Nice! $fullName ($solfege)$extraTag$combo',
        UITheme.sageTint,
        UITheme.green,
        UITheme.greenShadow,
      );
    } else {
      _streak = 0;
      _missedCounts[targetMidi] = (_missedCounts[targetMidi] ?? 0) + 1;
      AudioEngine.instance.playSfx('wrong');
      _triggerStageFlash('miss');
      final String mnem;
      if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        final vr = ExerciseGenerator.getComfortRange(
          MusicTheory.instrumentVoice,
          vocalRangeId: AppState.instance.vocalRangeId,
        );
        final mid = (vr.min + vr.max) * 0.5;
        mnem = targetMidi >= mid
            ? 'Lift your soft palate with steady warm air to center $fullName ($solfege)!'
            : 'Relax your throat and support from your belly to ground $fullName ($solfege)!';
      } else {
        mnem = SightReadingSprintScreen.noteMnemonic(targetMidi + mod.writtenStaffMidiOffset, clef);
      }
      _setFeedback(
        'Not $givenLabel — that was $fullName ($solfege). $mnem',
        _missTint,
        UITheme.orange,
        UITheme.orangeShadow,
      );
    }

    _cardIdx += 1;
    if (_mode == 'weak' && _cardIdx >= SightReadingSprintScreen.weakDrillCount) {
      _finishSprint();
      return;
    }
    if (mounted) setState(_displayCurrentCard);
  }

  void _finishSprint() {
    _loopTimer?.cancel();
    _loopTimer = null;
    final inst = _inst;
    final acc = _score / math.max(1, _attempts);
    final mins = math.max(0.1, _elapsedSec / 60.0);
    final npm = _score / mins;
    final xpEarned = (12 + _score * 2 + (acc * 18.0).round()).clamp(15, 70);
    final gemsEarned = acc >= 0.85 ? 12 : 8;

    final prevBest = _bestScores[inst] ?? 0;
    final isNewBest = _mode == 'sprint' && _score > prevBest && _score > 0;
    if (_mode == 'sprint' && _score > prevBest) _bestScores[inst] = _score;

    _isRunning = false;
    if (_attempts > 0) {
      AppState.instance.recordSessionComplete(
        sessionId: 'sight_read_sprint_$inst',
        isDailyPitch: false,
        accuracy: acc,
        xpEarned: xpEarned,
        gemsEarned: gemsEarned,
        instrumentUsed: inst,
      );
    }
    if (_micEnabled) {
      _micEnabled = false;
      MicPitchEngine.instance.stopListening();
    }

    final pills = <_SummaryPill>[
      _SummaryPill('Score: $_score / $_attempts', UITheme.sageTint, UITheme.greenShadow),
      _SummaryPill('Accuracy: ${(acc * 100).round()}%', UITheme.skyTint, UITheme.blueShadow),
      _SummaryPill('Speed: ${npm.round()} /min', UITheme.purpleTint, UITheme.purpleShadow),
      if (_bestStreak >= 2) _SummaryPill('Best Streak: x$_bestStreak', UITheme.orangeTint, UITheme.orangeShadow),
      if (_attempts > 0) _SummaryPill('+$xpEarned XP', UITheme.yellow, UITheme.textDark),
    ];

    String weakText;
    final weakList = <String>[];
    if (_missedCounts.isNotEmpty) {
      final pairs = _missedCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      for (final e in pairs.take(5)) {
        weakList.add(MusicTheory.midiToFullName(e.key));
      }
      weakText = "Weakest Notes Detected: ${weakList.join(' · ')} — tap 'Drill Weak Notes' to master them!";
    } else {
      for (final m in AppState.instance.getWeakNotes(inst, limit: 4)) {
        weakList.add(MusicTheory.midiToFullName(m));
      }
      weakText = 'Clean run! Suggested next focus notes: ${weakList.join(' · ')}';
    }

    if (mounted) {
      setState(() {
        _clearFlash();
        _summaryTitle = _mode == 'sprint' ? '60s Sprint Complete!' : 'Weak Notes Drill Complete!';
        _summaryNewBest = isNewBest;
        _summaryPills = pills;
        _summaryWeakText = weakText;
        _summaryVisible = true;
      });
    }

    if (_attempts > 0 && (acc >= 0.70 || _score >= 5)) {
      AudioEngine.instance.playSfx('fanfare');
      widget.onCelebrationRequested?.call();
    }
  }

  // ---------------------------------------------------------------------------
  // UI interaction handlers
  // ---------------------------------------------------------------------------

  void _selectSprintMode(String modeId) {
    if (_mode == modeId && !_isRunning) return;
    if (_isRunning) stopSprint();
    setState(() {
      _mode = modeId == 'weak' ? 'weak' : 'sprint';
      _summaryVisible = false;
    });
    AudioEngine.instance.playSfx('tap');
  }

  void _onStartStopPressed() {
    if (_isRunning) {
      stopSprint();
    } else {
      startSprint(_mode);
    }
  }

  void _playCurrentTargetNote() {
    if (_micEnabled) MicPitchEngine.instance.suppressForMs(800);
    AudioEngine.instance.playNote(_currentTargetMidi, duration: 0.75, timbre: _module(_inst).timbre, volume: 0.85);
  }

  void _simulateVoicePitch() {
    if (!_isRunning) startSprint(_mode);
    final midi = _currentTargetMidi;
    MicPitchEngine.instance.suppressForMs(650);
    final sim = {
      'active': true,
      'detected': true,
      'midi_float': midi.toDouble(),
      'full_name': MusicTheory.midiToFullName(midi),
      'cents': 0.0,
      'rms': 0.12,
    };
    _laneCtrl.feedPitch(sim, 0.05);
    _pitchCtrl.feedPitch(sim);
    _heardText.value = 'HEARD: ${MusicTheory.midiToFullName(midi)}';
    _gradeMidiAnswer(midi, false);
  }

  void _toggleMicListen() {
    setState(() => _micEnabled = !_micEnabled);
    if (_micEnabled) {
      MicPitchEngine.instance.clearSuppression();
      MicPitchEngine.instance.startListening(instrumentId: _inst);
    } else {
      MicPitchEngine.instance.stopListening();
      _toneCtrl.reset();
      _heardText.value = 'HEARD: --';
    }
  }

  void _toggleInstrumentInput() {
    setState(() => _useInstrumentInput = !_useInstrumentInput);
    AudioEngine.instance.playSfx('tap');
  }

  void _setAccidentalMod(int val) {
    setState(() => _accidentalMod = val.clamp(-1, 1));
    AudioEngine.instance.playSfx('tap');
  }

  void _toggleDiziBreath() {
    final wind = _windKey.currentState;
    if (wind == null) return;
    wind.setUserOverblow(!wind.userOverblow);
    setState(() {});
    AudioEngine.instance.playSfx('tap');
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  bool get _isCompactActive => _isRunning && _isSmallMobile;

  @override
  Widget build(BuildContext context) {
    _tickerEnabled = TickerMode.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenW = MediaQuery.sizeOf(context).width;
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : screenW;
        _lastWidth = math.min(maxW, screenW);
        final small = _isSmallMobile;
        final compactActive = _isCompactActive;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(0, compactActive ? 0 : 4, 0, compactActive ? 8 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (compactActive) _buildCompactActiveHeader() else _buildHeaderCard(),
              SizedBox(height: compactActive ? 6 : (small ? 8 : 12)),
              _buildStageCard(),
            ],
          ),
        );
      },
    );
  }

  ({String timerText, String speedText, Color timerBg, Color timerFg}) _timerMetrics() {
    Color tBg = UITheme.bgSubtle;
    Color tFg = UITheme.textDark;
    String timerText;
    String speedText;
    if (_mode == 'sprint') {
      final secs = _timeRemaining.ceil();
      timerText = '${secs}s';
      if (_isRunning && secs <= 6) {
        tBg = UITheme.red;
        tFg = Colors.white;
      } else if (_isRunning && secs <= 15) {
        tBg = UITheme.orange;
        tFg = Colors.white;
      } else if (_isRunning) {
        tBg = UITheme.goldTint;
        tFg = UITheme.orangeShadow;
      }
      final npm = _elapsedSec > 1.0 ? _score / math.max(0.15, _elapsedSec / 60.0) : 0.0;
      speedText = '${npm.round()} /min';
    } else {
      const total = SightReadingSprintScreen.weakDrillCount;
      final shown = _summaryVisible ? total : math.min(total, _cardIdx + (_isRunning ? 1 : 0));
      timerText = 'Card ${math.max(1, shown)} / $total';
      tBg = UITheme.skyTint;
      tFg = UITheme.blueShadow;
      final accPct = _attempts > 0 ? (_score / math.max(1, _attempts) * 100).round() : 100;
      speedText = 'Acc: $accPct%';
    }
    return (timerText: timerText, speedText: speedText, timerBg: tBg, timerFg: tFg);
  }

  Widget _buildCompactActiveHeader() {
    final m = _timerMetrics();
    const pillPad = EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    return StorybookCard(
      key: const Key('sprint_compact_header'),
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StorybookPill(
                    key: const Key('sprint_timer_pill'),
                    text: m.timerText,
                    backgroundColor: m.timerBg,
                    textColor: m.timerFg,
                    fontSize: 14,
                    padding: pillPad,
                  ),
                  const SizedBox(width: 6),
                  StorybookPill(
                    key: const Key('sprint_score_pill'),
                    text: 'Score: $_score',
                    backgroundColor: UITheme.sageTint,
                    textColor: UITheme.greenShadow,
                    fontSize: 14,
                    padding: pillPad,
                  ),
                  if (_streak >= 2) ...[
                    const SizedBox(width: 6),
                    StorybookPill(
                      key: const Key('sprint_streak_pill'),
                      text: 'x$_streak!',
                      backgroundColor: UITheme.orange,
                      textColor: Colors.white,
                      fontSize: 13,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          StorybookButton(
            key: const Key('sprint_start_btn'),
            label: 'STOP',
            onPressed: _onStartStopPressed,
            fillColor: UITheme.red,
            shadowColor: UITheme.redShadow,
            fontSize: 14,
            radius: 12,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          ),
        ],
      ),
    );
  }

  EdgeInsets get _cardPadding => _isSmallMobile
      ? const EdgeInsets.all(10)
      : const EdgeInsets.symmetric(horizontal: 18, vertical: 16);

  Widget _buildHeaderCard() {
    final small = _isSmallMobile;
    final narrow = _lastWidth < SightReadingSprintScreen.narrowBreakpoint;
    final inst = _inst;
    final mod = _module(inst);
    final best = _bestScores[inst] ?? 0;
    final weak = AppState.instance.getWeakNotes(inst, limit: 4);
    final weakNames = [for (final m in weak) MusicTheory.midiToFullName(m, preferFlats: mod.preferFlats)];
    final midi = MidiInputEngine.instance;
    final hdrPillFs = small ? 13.0 : 12.0;

    final titleRow = Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Sight-Reading Sprint',
          key: const Key('sprint_title'),
          style: UITheme.displayStyle(size: 21),
        ),
        if (_isVoice)
          fitPill(const StorybookPill(
            key: Key('sprint_voice_mode_pill'),
            text: 'Pitch Sprint (Sing Fast!)',
            backgroundColor: UITheme.roseTint,
            textColor: UITheme.roseShadow,
            fontSize: 12,
          )),
        _buildModeTray(),
      ],
    );

    final startBtn = StorybookButton(
      key: const Key('sprint_start_btn'),
      label: _isRunning ? 'STOP' : (_mode == 'sprint' ? 'START SPRINT' : 'START DRILL'),
      onPressed: _onStartStopPressed,
      fillColor: _isRunning ? UITheme.red : UITheme.green,
      shadowColor: _isRunning ? UITheme.redShadow : UITheme.greenShadow,
      fontSize: small ? 17 : 15,
      height: small ? 54 : 46,
      expand: narrow,
    );

    String midiLabel = 'MIDI Connected';
    if (midi.isConnected && midi.deviceName.isNotEmpty) {
      var dname = midi.deviceName;
      if (dname.length > 18) dname = '${dname.substring(0, 17).trim()}…';
      midiLabel = 'MIDI: $dname';
    }

    return StorybookCard(
      radius: small ? 18 : 20,
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow) ...[
            titleRow,
            const SizedBox(height: 10),
            startBtn,
          ] else
            Row(
              children: [
                Expanded(child: titleRow),
                const SizedBox(width: 12),
                ConstrainedBox(constraints: const BoxConstraints(minWidth: 158), child: startBtn),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              fitPill(StorybookPill(
                key: const Key('sprint_best_pill'),
                text: 'Best: $best',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.yellowShadow,
                fontSize: hdrPillFs,
              )),
              fitPill(StorybookPill(
                key: const Key('sprint_focus_pill'),
                text: 'Focus: ${weakNames.isNotEmpty ? weakNames.join(' · ') : 'All Clear'}',
                backgroundColor: UITheme.orangeTint,
                textColor: UITheme.orangeShadow,
                fontSize: hdrPillFs,
              )),
              if (midi.isConnected)
                fitPill(StorybookPill(
                  key: const Key('sprint_midi_pill'),
                  text: midiLabel,
                  backgroundColor: UITheme.skyTint,
                  textColor: UITheme.blueShadow,
                  fontSize: hdrPillFs,
                )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeTray() {
    final small = _isSmallMobile;
    Widget modeBtn(String id, String label, Color color) => StorybookSegmentedButton(
          key: Key('sprint_mode_$id'),
          label: label,
          active: _mode == id,
          onPressed: () => _selectSprintMode(id),
          accent: color,
          fontSize: small ? 15 : 13,
          height: small ? 46 : 34,
          expand: small,
        );

    return storybookSegmentedTray(
      radius: 13,
      expand: small,
      children: [
        modeBtn('sprint', '60s Sprint', UITheme.orange),
        modeBtn('weak', small ? 'Weak Notes' : 'Weak Notes Focus', UITheme.teal),
      ],
    );
  }

  Widget _buildStageCard() {
    final small = _isSmallMobile;
    final compactActive = _isCompactActive;
    final narrow = _lastWidth < SightReadingSprintScreen.narrowBreakpoint;
    Color bg = UITheme.bgSurface;
    Color border = UITheme.borderHairline;
    if (_flashKind == 'hit') {
      bg = UITheme.sageTint;
      border = UITheme.green;
    } else if (_flashKind == 'miss') {
      bg = _missFlash;
      border = UITheme.orange;
    }

    if (compactActive) {
      return StorybookCard(
        key: const Key('sprint_stage_card'),
        color: bg,
        borderColor: border,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildProgressBar(height: 6),
            const SizedBox(height: 6),
            _buildCompactActiveToolsRow(),
            const SizedBox(height: 6),
            _buildNotationSlot(),
            const SizedBox(height: 6),
            _buildFeedbackPanel(compact: true),
            if (_summaryVisible) ...[
              const SizedBox(height: 6),
              _buildSummaryCard(),
            ] else ...[
              const SizedBox(height: 6),
              _buildInputBox(),
            ],
          ],
        ),
      );
    }

    final metrics = _buildMetricsWrap();
    final tools = _buildToolsWrap();

    return StorybookCard(
      key: const Key('sprint_stage_card'),
      color: bg,
      borderColor: border,
      radius: small ? 18 : 20,
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow) ...[
            metrics,
            const SizedBox(height: 8),
            tools,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: metrics),
                const SizedBox(width: 8),
                tools,
              ],
            ),
          const SizedBox(height: 10),
          _buildProgressBar(),
          const SizedBox(height: 10),
          _buildNotationSlot(),
          const SizedBox(height: 10),
          _buildFeedbackPanel(),
          if (_summaryVisible) ...[
            const SizedBox(height: 10),
            _buildSummaryCard(),
          ] else ...[
            const SizedBox(height: 10),
            _buildInputBox(),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricsWrap() {
    final small = _isSmallMobile;
    final statFs = small ? 15.0 : 13.0;
    final m = _timerMetrics();

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        fitPill(StorybookPill(
          key: const Key('sprint_timer_pill'),
          text: m.timerText,
          backgroundColor: m.timerBg,
          textColor: m.timerFg,
          fontSize: small ? 15 : 14,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        )),
        fitPill(StorybookPill(
          key: const Key('sprint_score_pill'),
          text: 'Score: $_score',
          backgroundColor: UITheme.sageTint,
          textColor: UITheme.greenShadow,
          fontSize: statFs,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        )),
        fitPill(StorybookPill(
          key: const Key('sprint_mastered_pill'),
          text: masteredPillText,
          backgroundColor: UITheme.purpleTint,
          textColor: UITheme.purpleShadow,
          fontSize: statFs,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        )),
        fitPill(StorybookPill(
          key: const Key('sprint_speed_pill'),
          text: m.speedText,
          backgroundColor: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: statFs,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        )),
        if (_streak >= 2)
          fitPill(StorybookPill(
            key: const Key('sprint_streak_pill'),
            text: 'x$_streak!',
            backgroundColor: UITheme.orange,
            textColor: Colors.white,
            fontSize: statFs,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          )),
      ],
    );
  }

  Widget _buildInputModeToggle({
    required String inst,
    required double height,
    required double fontSize,
    required bool compact,
  }) {
    final showInst = _useInstrumentInput;
    final instLabel = SightReadingSprintScreen.instrumentToggleLabel(inst);

    Widget seg({
      required Key subtreeKey,
      required Key? toggleKey,
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) {
      final fg = active ? Colors.white : UITheme.textMuted;
      return KeyedSubtree(
        key: subtreeKey,
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(26.0, height - 8)),
            child: Ink(
              decoration: BoxDecoration(
                color: active ? UITheme.purple : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: active
                    ? const Border(bottom: BorderSide(color: UITheme.purpleShadow, width: 2))
                    : null,
              ),
              child: InkWell(
                key: toggleKey,
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 11, vertical: 2),
                  child: Center(
                    widthFactor: compact ? null : 1.0,
                    heightFactor: 1.0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: UITheme.displayStyle(
                          size: fontSize,
                          color: fg,
                          weight: active ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final noteTab = seg(
      subtreeKey: const Key('sprint_input_notepad'),
      toggleKey: showInst ? const Key('sprint_instrument_toggle') : null,
      label: 'Note Pad',
      active: !showInst,
      onTap: () {
        if (_useInstrumentInput) _toggleInstrumentInput();
      },
    );
    final instTab = seg(
      subtreeKey: const Key('sprint_input_instrument'),
      toggleKey: !showInst ? const Key('sprint_instrument_toggle') : null,
      label: instLabel,
      active: showInst,
      onTap: () {
        if (!_useInstrumentInput) _toggleInstrumentInput();
      },
    );

    return Container(
      key: const Key('sprint_input_segmented'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE4D5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UITheme.borderHairline, width: 1),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (compact) Expanded(child: noteTab) else Flexible(child: noteTab),
          const SizedBox(width: 3),
          if (compact) Expanded(child: instTab) else Flexible(child: instTab),
        ],
      ),
    );
  }

  Widget _buildCompactActiveToolsRow() {
    final inst = _inst;
    final canUseInst = _supportsInstrumentUnderneath(inst);
    const h = 36.0;
    const fs = 13.0;
    const pad = EdgeInsets.symmetric(horizontal: 9, vertical: 4);
    final hearBtn = StorybookSoftButton(
      key: const Key('sprint_hear_btn'),
      label: 'Hear',
      onPressed: _playCurrentTargetNote,
      tintBg: UITheme.skyTint,
      textColor: UITheme.blueShadow,
      fontSize: fs,
      radius: 10,
      height: h,
      padding: pad,
    );
    final micBtn = _micEnabled
        ? StorybookButton(
            key: const Key('sprint_mic_btn'),
            label: 'Mic ON',
            onPressed: _toggleMicListen,
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: fs,
            radius: 10,
            height: h,
            padding: pad,
          )
        : StorybookSoftButton(
            key: const Key('sprint_mic_btn'),
            label: 'Mic',
            onPressed: _toggleMicListen,
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
            fontSize: fs,
            radius: 10,
            height: h,
            padding: pad,
          );
    return Row(
      children: [
        hearBtn,
        const SizedBox(width: 6),
        micBtn,
        if (canUseInst) ...[
          const SizedBox(width: 6),
          Expanded(
            child: _buildInputModeToggle(inst: inst, height: h, fontSize: 12.5, compact: true),
          ),
        ],
      ],
    );
  }

  Widget _buildToolsWrap() {
    final small = _isSmallMobile;
    final fs = small ? 14.0 : 13.0;
    final h = small ? 44.0 : 36.0;
    final pad = EdgeInsets.symmetric(horizontal: small ? 10 : 14, vertical: 6);
    final inst = _inst;
    final canUseInst = _supportsInstrumentUnderneath(inst);

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StorybookSoftButton(
          key: const Key('sprint_hear_btn'),
          label: 'Hear Note',
          onPressed: _playCurrentTargetNote,
          tintBg: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: fs,
          radius: 12,
          height: h,
          padding: pad,
        ),
        if (_micEnabled)
          StorybookButton(
            key: const Key('sprint_mic_btn'),
            label: 'Mic: ON',
            onPressed: _toggleMicListen,
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: fs,
            radius: 12,
            height: h,
            padding: pad,
          )
        else
          StorybookSoftButton(
            key: const Key('sprint_mic_btn'),
            label: 'Mic: OFF',
            onPressed: _toggleMicListen,
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
            fontSize: fs,
            radius: 12,
            height: h,
            padding: pad,
          ),
        if (canUseInst)
          _buildInputModeToggle(inst: inst, height: h, fontSize: fs, compact: small),
      ],
    );
  }

  Widget _buildProgressBar({double height = 8}) {
    double value;
    Color color;
    if (_mode == 'sprint') {
      value = _timeRemaining / SightReadingSprintScreen.sprintDurationSec;
      color = (_isRunning && _timeRemaining.ceil() <= 10) ? UITheme.red : UITheme.orange;
    } else {
      const total = SightReadingSprintScreen.weakDrillCount;
      value = _summaryVisible ? 1.0 : (_isRunning ? math.min(_cardIdx, total) / total : 0.0);
      color = UITheme.teal;
    }
    return StorybookProgressBar(
      key: const Key('sprint_progress_bar'),
      value: value.clamp(0.0, 1.0).toDouble(),
      fillColor: color,
      height: height,
    );
  }

  Widget _buildNotationSlot() {
    final inst = _inst;
    final mod = _module(inst);
    final notationMode = mod.notationMode;
    final small = _isSmallMobile;

    if (notationMode == MusicTheory.notationPitchBarOnly) {
      // Singing (Voice) ONLY: Target/Heard display + Vocal Pitch Lane + thin pitch bar. NO staff!
      final midi = _currentTargetMidi;
      return Column(
        key: const Key('sprint_voice_notation'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: small ? 10 : 14, vertical: 8),
            decoration: BoxDecoration(
              color: UITheme.roseTint,
              borderRadius: BorderRadius.circular(small ? 12 : 14),
              border: Border.all(color: UITheme.rose, width: 1),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'NOTE: ${MusicTheory.midiToFullName(midi)} (${MusicTheory.midiToMovableSolfege(midi, _vocalTonicMidi())})',
                  key: const Key('sprint_voice_target'),
                  style: UITheme.displayStyle(size: 17, color: UITheme.roseShadow),
                ),
                ValueListenableBuilder<String>(
                  valueListenable: _heardText,
                  builder: (context, text, _) => Text(
                    text,
                    style: UITheme.bodyStyle(size: 15, color: UITheme.textMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MicStatusPill(
            key: const Key('sprint_voice_mic_status'),
            instrumentId: MusicTheory.instrumentVoice,
            compact: small,
            onlyWhenAttentionNeeded: true,
          ),
          VocalPitchLaneWidget(controller: _laneCtrl, height: _isCompactActive ? 148 : (small ? 200 : 168)),
          const SizedBox(height: 8),
          PitchMeterWidget(controller: _pitchCtrl, thinMode: true),
        ],
      );
    }

    final card = _currentCard();
    final clef = (card['clef'] ?? mod.sprintClef).toString();
    final keySig = (card['key_signature'] ?? (inst == MusicTheory.instrumentDizi ? 'D' : 'C')).toString();
    final preferFlats = card['prefer_flats'] == true || mod.preferFlats;
    final isThin = notationMode == MusicTheory.notationStaffAndThinPitch;
    final compactActive = _isCompactActive;
    final staffH = compactActive
        ? (isThin ? 124.0 : (clef == 'grand' || mod.supportsGrandStaff ? 132.0 : 124.0))
        : (isThin ? 126.0 : (clef == 'grand' || mod.supportsGrandStaff ? 174.0 : 138.0));

    return Column(
      key: const Key('sprint_staff_notation'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        staffPaperFrame(
          padding: EdgeInsets.symmetric(horizontal: compactActive ? 4 : 6, vertical: compactActive ? 2 : 4),
          child: StaffWidget(
            key: const Key('sprint_staff'),
            midis: [_currentTargetMidi],
            durations: const [1.0],
            clef: clef,
            keySignature: keySig,
            preferFlats: preferFlats,
            displayOctaveShift: mod.writtenStaffMidiOffset,
            colorNotes: false,
            showNoteNames: false,
            highlightIndex: 0,
            completedCount: 0,
            height: staffH,
          ),
        ),
        if (isThin) ...[
          // Violin & Cello: sleek thin pitch bar (spoiler-free!) alongside black-ink staff!
          SizedBox(height: compactActive ? 4 : 8),
          PitchMeterWidget(controller: _pitchCtrl, thinMode: true, hideTargetName: true),
        ],
        if (_micEnabled) ...[
          SizedBox(height: compactActive ? 4 : 8),
          MicStatusPill(
            key: const Key('sprint_mic_status_pill'),
            instrumentId: inst,
            holdProgress: (_micHoldSec / 0.22).clamp(0.0, 1.0),
            preferFlats: preferFlats,
            compact: small,
          ),
          // Tone Coach tip while the mic listens (for both set-pitch and bowed strings).
          SizedBox(height: compactActive ? 4 : 8),
          ToneCoachPill(controller: _toneCtrl, autoHideWhenGood: true, compact: small),
        ],
      ],
    );
  }

  Widget _buildFeedbackPanel({bool compact = false}) {
    return Container(
      key: const Key('sprint_feedback'),
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 4 : 8),
      decoration: BoxDecoration(
        color: _feedbackBg,
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
        border: Border.all(color: _feedbackBorder, width: 1),
      ),
      child: Text(
        _feedbackText,
        textAlign: TextAlign.center,
        maxLines: compact ? 1 : null,
        overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
        style: UITheme.bodyStyle(size: compact ? 13 : (_isSmallMobile ? 15 : 14), color: _feedbackFg),
      ),
    );
  }

  Widget _buildSummaryCard() {
    final small = _isSmallMobile;
    return StorybookCard(
      key: const Key('sprint_summary_card'),
      color: UITheme.goldTint,
      borderColor: UITheme.yellow,
      radius: 18,
      elevated: false,
      padding: EdgeInsets.all(small ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_summaryTitle, style: UITheme.displayStyle(size: 20)),
              if (_summaryNewBest)
                fitPill(const StorybookPill(
                  key: Key('sprint_new_best_pill'),
                  text: 'NEW BEST!',
                  backgroundColor: UITheme.orange,
                  fontSize: 12,
                )),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final p in _summaryPills)
                fitPill(StorybookPill(text: p.text, backgroundColor: p.bg, textColor: p.fg, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          Text(_summaryWeakText, style: UITheme.bodyStyle(size: 14)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 150),
                child: StorybookButton(
                  key: const Key('sprint_drill_weak_btn'),
                  label: 'Drill Weak Notes',
                  onPressed: () => startSprint('weak'),
                  fillColor: UITheme.teal,
                  shadowColor: UITheme.tealShadow,
                  fontSize: small ? 15 : 14,
                  height: small ? 48 : 44,
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 138),
                child: StorybookButton(
                  key: const Key('sprint_play_again_btn'),
                  label: 'Play Again',
                  onPressed: () => startSprint('sprint'),
                  fillColor: UITheme.green,
                  shadowColor: UITheme.greenShadow,
                  fontSize: small ? 15 : 14,
                  height: small ? 48 : 44,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInputBox() {
    if (_isVoice) {
      return KeyedSubtree(
        key: const Key('sprint_input_box'),
        child: _buildVoiceInput(),
      );
    }
    final showInst = isUsingInstrumentInput;
    return KeyedSubtree(
      key: const Key('sprint_input_box'),
      child: showInst ? _buildInstrumentInput() : _buildNotePad(),
    );
  }

  Widget _buildVoiceInput() {
    final small = _isSmallMobile;
    return Column(
      key: const Key('sprint_voice_input'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StorybookButton(
          key: const Key('sprint_voice_simulate'),
          label: 'Quiet Room: Simulate Pitch',
          onPressed: _simulateVoicePitch,
          fillColor: UITheme.rose,
          shadowColor: UITheme.roseShadow,
          fontSize: small ? 16 : 15,
          height: small ? 52 : 48,
          expand: true,
        ),
        const SizedBox(height: 10),
        Text(
          'Sing into your mic above, or tap the note pad in a quiet room:',
          textAlign: TextAlign.center,
          style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
        ),
        const SizedBox(height: 6),
        _buildNotePad(),
      ],
    );
  }

  Widget _buildNotePad() {
    final small = _isSmallMobile;
    final compactActive = _isCompactActive;
    final accFs = compactActive ? 13.0 : (small ? 15.0 : 13.0);
    final accH = compactActive ? 36.0 : (small ? 46.0 : 36.0);
    final suffix = _accidentalMod > 0 ? '♯' : (_accidentalMod < 0 ? '♭' : '');
    final columns = _lastWidth >= 500.0 ? 7 : 4;
    final gap = small ? 6.0 : 8.0;

    Widget accBtn(int val, String label, Color accent, {bool expand = false}) {
      final btn = StorybookSegmentedButton(
        key: Key('sprint_acc_$val'),
        label: label,
        active: _accidentalMod == val,
        onPressed: () => _setAccidentalMod(val),
        accent: accent,
        fontSize: accFs,
        height: accH,
        expand: expand,
      );
      return expand ? btn : ConstrainedBox(constraints: const BoxConstraints(minWidth: 86), child: btn);
    }

    Widget noteBtn(String letter) => StorybookOutlineButton(
          key: Key('sprint_note_$letter'),
          label: '$letter$suffix',
          onPressed: () => _onLetterButtonPressed(letter),
          borderColor: UITheme.borderSoft,
          textColor: UITheme.textDark,
          fontSize: small ? 18 : 19,
          height: small ? 54 : 52,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          expand: true,
        );

    final Widget accRow = compactActive
        ? Row(
            children: [
              Expanded(child: accBtn(-1, '♭ Flat', UITheme.blue, expand: true)),
              const SizedBox(width: 6),
              Expanded(child: accBtn(0, 'Natural', UITheme.green, expand: true)),
              const SizedBox(width: 6),
              Expanded(child: accBtn(1, '♯ Sharp', UITheme.red, expand: true)),
            ],
          )
        : Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              accBtn(-1, '♭ Flat', UITheme.blue),
              accBtn(0, 'Natural', UITheme.green),
              accBtn(1, '♯ Sharp', UITheme.red),
            ],
          );

    return Column(
      key: const Key('sprint_note_pad'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        accRow,
        SizedBox(height: compactActive ? 6 : 8),
        storybookGrid(
          [for (final letter in SightReadingSprintScreen.noteLetters) noteBtn(letter)],
          columns,
          hGap: gap,
          vGap: gap,
        ),
      ],
    );
  }

  Widget _buildInstrumentInput() {
    final inst = _inst;
    final small = _isSmallMobile;
    final midi = _currentTargetMidi;
    final ctrlFs = small ? 15.0 : 13.0;
    final ctrlH = small ? 46.0 : 40.0;
    final blowFs = small ? 15.0 : 14.0;
    final blowH = small ? 48.0 : 42.0;

    switch (inst) {
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        final isUke = inst == MusicTheory.instrumentUkulele;
        return buildFrettedBoard(
          key: Key(isUke ? 'sprint_ukulele' : 'sprint_guitar'),
          instrumentId: inst,
          mode: FretboardMode.stringFind,
          startFret: 1,
          numFrets: isUke ? 7 : 8,
          title: '',
          onStringFretTapped: _onFretboardNoteTapped,
          height: 214,
        );
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return ValueListenableBuilder<Map<String, dynamic>>(
          valueListenable: _bowedLive,
          builder: (context, live, _) => BowedStringWidget(
            key: const Key('sprint_bowed'),
            instrumentId: inst,
            targetMidi: midi,
            liveMidiFloat: (live['midi_float'] as num?)?.toDouble() ?? -1.0,
            liveDetected: live['detected'] == true,
            sightReadMode: true,
            showFingerTapes: true,
            onNoteTapped: _onPianoKeyPressed,
            height: 232,
          ),
        );
      case MusicTheory.instrumentOtamatone:
        return ValueListenableBuilder<Map<String, dynamic>>(
          valueListenable: _bowedLive,
          builder: (context, live, _) => OtamatoneWidget(
            key: const Key('sprint_otamatone'),
            targetMidi: midi,
            liveMidiFloat: (live['midi_float'] as num?)?.toDouble() ?? -1.0,
            liveDetected: live['detected'] == true,
            sightReadMode: true,
            showNoteGuides: false,
            showOctaveSwitch: false,
            onNoteTapped: _onPianoKeyPressed,
            height: 162,
          ),
        );
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        final isDizi = inst == MusicTheory.instrumentDizi;
        final overblow = _windKey.currentState?.userOverblow ?? false;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindFingeringWidget(
              key: _windKey,
              instrumentId: inst,
              targetMidi: midi,
              interactiveMode: true,
              showFingering: false,
              onFingeringChanged: () {
                if (mounted) setState(() {});
              },
              onFingeringSubmitted: _onWindFingeringSubmitted,
              height: 158,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                if (isDizi)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 168),
                    child: overblow
                        ? StorybookButton(
                            key: const Key('sprint_dizi_breath'),
                            label: 'Breath: Overblow (High)',
                            onPressed: _toggleDiziBreath,
                            fillColor: UITheme.orange,
                            shadowColor: UITheme.orangeShadow,
                            fontSize: ctrlFs,
                            radius: 12,
                            height: ctrlH,
                          )
                        : StorybookSoftButton(
                            key: const Key('sprint_dizi_breath'),
                            label: 'Breath: Gentle (Mid)',
                            onPressed: _toggleDiziBreath,
                            tintBg: UITheme.skyTint,
                            textColor: UITheme.blueShadow,
                            fontSize: ctrlFs,
                            radius: 12,
                            height: ctrlH,
                          ),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 118),
                  child: StorybookSoftButton(
                    key: const Key('sprint_wind_clear'),
                    label: isDizi ? 'Clear Holes' : 'Clear Keys',
                    onPressed: () {
                      _windKey.currentState?.clearUserFingering();
                      setState(() {});
                    },
                    tintBg: UITheme.bgSubtle,
                    textColor: UITheme.textDark,
                    fontSize: ctrlFs,
                    radius: 12,
                    height: ctrlH,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 168),
                  child: StorybookButton(
                    key: const Key('sprint_wind_blow'),
                    label: 'BLOW & CHECK',
                    onPressed: () {
                      if (!_isRunning) startSprint(_mode);
                      _windKey.currentState?.blowAndCheck();
                    },
                    fillColor: UITheme.green,
                    shadowColor: UITheme.greenShadow,
                    fontSize: blowFs,
                    height: blowH,
                  ),
                ),
              ],
            ),
          ],
        );
      case MusicTheory.instrumentTrumpet:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.center,
              child: fitPill(const StorybookPill(
                key: Key('sprint_trumpet_concert_pill'),
                text: 'Concert Pitch (Bb Trumpet)',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.orangeShadow,
                fontSize: 12,
              )),
            ),
            const SizedBox(height: 6),
            TrumpetValveWidget(
              key: _trumpetKey,
              targetMidi: midi,
              mode: TrumpetValveWidget.modeInteractive,
              showGuide: false,
              hideTargetName: true,
              autoPlayAudio: false,
              onNoteBlown: _onTrumpetBlown,
              height: 168,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 130),
                  child: StorybookSoftButton(
                    key: const Key('sprint_trumpet_clear'),
                    label: 'Release Valves',
                    onPressed: () => _trumpetKey.currentState?.clearValves(),
                    tintBg: UITheme.bgSubtle,
                    textColor: UITheme.textDark,
                    fontSize: ctrlFs,
                    radius: 12,
                    height: ctrlH,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 204),
                  child: StorybookButton(
                    key: const Key('sprint_trumpet_blow'),
                    label: 'BLOW TRUMPET & CHECK',
                    onPressed: () {
                      if (!_isRunning) startSprint(_mode);
                      _trumpetKey.currentState?.blowCurrent();
                    },
                    fillColor: UITheme.green,
                    shadowColor: UITheme.greenShadow,
                    fontSize: blowFs,
                    height: blowH,
                  ),
                ),
              ],
            ),
          ],
        );
      default:
        final mod = _module(inst);
        final cardClef = (_currentCard()['clef'] ?? mod.sprintClef).toString();
        final isGrand = cardClef == 'grand' || mod.supportsGrandStaff;
        int lo = math.min(48, midi);
        int hi = math.max(79, midi);
        if (!isGrand && _lastWidth < SightReadingSprintScreen.narrowBreakpoint && midi >= 60) {
          lo = 60;
          hi = math.max(79, midi);
        }
        return PianoWidget(
          key: _pianoKey,
          startMidi: lo,
          endMidi: hi,
          colorKeys: AppState.instance.shouldUseColorNotes,
          showLabels: AppState.instance.cueStage == AppState.cueStageGuided,
          keyboardInputEnabled: false,
          timbre: mod.timbre,
          onNotePressed: _onPianoKeyPressed,
          height: _isCompactActive ? 132 : 136,
        );
    }
  }
}
