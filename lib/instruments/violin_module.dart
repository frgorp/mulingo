import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule plugin for Violin (Treble Clef, Fretless
/// Bowed String).
/// Enforces 3-tier notation policy: [MusicTheory.notationStaffAndThinPitch]
/// (always pairs sheet music with a sleek thin PitchMeterWidget and interactive
/// Suzuki-tape BowedStringWidget).
class ViolinModule extends InstrumentModule {
  const ViolinModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentViolin;

  @override
  String get displayName => 'Violin';

  @override
  String get tagline => 'Intonation tuner, finger tapes & metronome play-along';

  @override
  Color get color => UITheme.red;

  @override
  Color get accentColor => UITheme.redShadow;

  @override
  String get timbre => 'violin';

  @override
  String get category => 'bowed';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffAndThinPitch;

  @override
  String get defaultClef => 'treble';

  @override
  bool get usesMicByDefault => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) => 0;

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(55, 79);

  @override
  MidiRange get sprintRange => const MidiRange(55, 79);

  @override
  List<int> get studioDemoNotes => const [55, 62, 69, 76];

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
          int targetMidi, Map<String, dynamic> ctx) =>
      InstrumentModule.evaluateBowedTechnique(ctx);

  @override
  Map<String, dynamic> getIntonationTip(double centsErr,
          {double tolerance = 20.0}) =>
      InstrumentModule.bowedIntonationTip(centsErr, tolerance: tolerance);

  // ===========================================================================
  // 7. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Violin Open Strings (G-D-A-E)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_violin',
      'title': 'Violin Studio: Intonation & Teacher Play-Along',
      'subtitle':
          'Live pitch meter, Suzuki finger tapes, teacher tips & optional metronome!',
      'color': const Color(0xFFC84B4B),
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'violin_open_strings',
          'title': 'Tune & Bow Open Strings',
          'subtitle':
              'Check your G, D, A, and E strings with live intonation feedback!',
          'xp': 35,
          'gems': 15,
          'icon': 'GDA',
          'generator': 'violin_open_strings',
        },
        {
          'id': 'violin_first_pos',
          'title': '1st Position Finger Tapes',
          'subtitle':
              'Play D–E–F#–G–A with instant sharp/flat teacher feedback!',
          'xp': 45,
          'gems': 18,
          'icon': '1ST',
          'generator': 'violin_first_pos',
        },
        {
          'id': 'violin_play_along',
          'title': 'Twinkle Play-Along (Metronome)',
          'subtitle':
              'Play a real melody in tune — toggle Metronome mode anytime!',
          'xp': 55,
          'gems': 25,
          'icon': 'MET',
          'generator': 'violin_play_along',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'violin_virtuoso': {
        'title': 'Violin Virtuoso',
        'desc': 'Complete a Violin intonation or play-along lesson.',
        'color': const Color(0xFFC84B4B),
        'icon': 'VLN',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('violin_')) {
      return <String>['violin_virtuoso'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'violin_open_strings',
        'violin_first_pos',
        'violin_play_along',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'violin_open_strings':
        const opens = <int>[55, 62, 69, 76];
        return [
          makeBowedExercise(
            [opens[0], opens[1]],
            'Violin Open Strings: Bow ${MusicTheory.midiToFullName(opens[0])} then ${MusicTheory.midiToFullName(opens[1])} right in the green!',
            false,
            68,
          ),
          makeBowedExercise(
            [opens[2], opens[3]],
            'Violin Open Strings: Bow ${MusicTheory.midiToFullName(opens[2])} then ${MusicTheory.midiToFullName(opens[3])} smoothly!',
            false,
            68,
          ),
          makeBowedExercise(
            [opens[0], opens[1], opens[2], opens[3]],
            'All 4 Open Strings in a row! Try toggling Metronome mode!',
            true,
            72,
          ),
        ];
      case 'violin_first_pos':
        return [
          makeBowedExercise([62, 64, 66, 67],
              'Violin D String (1st Position): D – E – F# – G!', false, 72),
          makeBowedExercise([69, 71, 73, 74],
              'Violin A String (1st Position): A – B – C# – D!', false, 72),
          makeBowedExercise([62, 64, 66, 67, 69],
              'Climb cleanly across to open A: D – E – F# – G – A!', true, 76),
        ];
      case 'violin_play_along':
        return [
          makeBowedExercise([62, 62, 69, 69, 71, 71, 69],
              'Violin Play-Along: Twinkle (Part 1) — try Metronome mode!', true, 78),
          makeBowedExercise(
              [67, 67, 66, 66, 64, 64, 62],
              'Violin Play-Along: Twinkle (Part 2) — watch F# & E intonation!',
              true,
              78),
          makeBowedExercise([66, 66, 67, 69, 69, 67, 66, 64],
              'Violin Play-Along: Ode to Joy in D Major!', true, 80),
        ];
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[55, 62, 69, 76];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return scaleId == 'minor' ? 57 : 55;
    }
    return scaleId == 'minor' ? 69 : 62;
  }
}
