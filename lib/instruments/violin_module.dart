import 'dart:math' as math;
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
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    // Keep Bass-clef songs (like Bach Cello Prelude) above Violin's open G3 (55).
    return lo < 55 ? 12 : 0;
  }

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
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'twinkle_starlight',
        'title': 'Milestone Song: Twinkle, Twinkle, Little Star',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'violin_open_strings',
          'title': 'String Crossings & Low-2nd Finger',
          'subtitle':
              'Float smoothly across G–D–A–E strings & tuck Low-2nd finger for F♮ and C♮!',
          'xp': 35,
          'gems': 15,
          'icon': 'XNG',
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
        final crossingTeach = <String, dynamic>{
          'title': 'Smooth String Crossings & Low-2nd Finger',
          'body':
              'Guide every string change by floating your right elbow smoothly between G, D, A, and E string levels — keep your wrist relaxed! To play natural F4 (D string) or natural C5 (A string), tuck Finger 2 snugly right beside Finger 1 (Low-2nd finger).',
          'clef': 'treble',
          'midis': <int>[62, 64, 65, 69, 71, 72],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'violin',
        };
        final vEx0 = makeBowedExercise(
          [55, 62, 69, 62, 69, 76],
          'String Crossings: Float your bow arm smoothly G3 -> D4 -> A4 -> D4 -> A4 -> E5!',
          false,
          68,
        );
        vEx0['teach_card'] = crossingTeach;
        return [
          vEx0,
          makeBowedExercise(
            [62, 64, 65, 67, 65, 64, 62],
            'D-String Low-2nd Finger: Tuck F♮4 close to E4 (D – E – F♮ – G – F♮ – E – D)!',
            false,
            70,
          ),
          makeBowedExercise(
            [69, 71, 72, 74, 72, 71, 69],
            'A-String Low-2nd Finger: Tuck C♮5 close to B4 (A – B – C♮ – D – C♮ – B – A)!',
            true,
            72,
          ),
        ];
      case 'violin_first_pos':
        final firstPosTeach = <String, dynamic>{
          'title': '1st Position Suzuki Finger Tapes (D Major)',
          'body':
              'In D Major (2♯: F# & C#), Finger 1 lands on the 1st tape (whole step), High-2nd finger stretches a whole step to the 2nd tape (F# / C#), and Finger 3 sits snugly a half-step beside Finger 2!',
          'clef': 'treble',
          'midis': <int>[62, 64, 66, 67, 69],
          'key_signature': 'D',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'violin',
        };
        final fp0 = makeBowedExercise(
          [62, 64, 66, 67],
          'Violin D String (1st Position): D – E – F# – G!',
          false,
          72,
          keySignature: 'D',
        );
        fp0['teach_card'] = firstPosTeach;
        return [
          fp0,
          makeBowedExercise(
            [69, 71, 73, 74],
            'Violin A String (1st Position): A – B – C# – D!',
            false,
            72,
            keySignature: 'D',
          ),
          makeBowedExercise(
            [62, 64, 66, 67, 69],
            'Climb cleanly across to open A: D – E – F# – G – A!',
            true,
            76,
            keySignature: 'D',
          ),
        ];
      case 'violin_play_along':
        return [
          makeBowedExercise(
            [62, 62, 69, 69, 71, 71, 69],
            'Violin Play-Along: Twinkle (Part 1) — try Metronome mode!',
            true,
            78,
            keySignature: 'D',
          ),
          makeBowedExercise(
            [67, 67, 66, 66, 64, 64, 62],
            'Violin Play-Along: Twinkle (Part 2) — watch F# & E intonation!',
            true,
            78,
            keySignature: 'D',
          ),
          makeBowedExercise(
            [66, 66, 67, 69, 69, 67, 66, 64, 62, 62, 64, 66, 64, 62, 62],
            'Violin Play-Along: Ode to Joy in D Major (resolving cleanly home to D4)!',
            true,
            80,
            keySignature: 'D',
          ),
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
