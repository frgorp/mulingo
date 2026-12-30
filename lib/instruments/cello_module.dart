import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule plugin for Cello (Bass Clef, Fretless
/// Bowed String).
/// Enforces 3-tier notation policy: [MusicTheory.notationStaffAndThinPitch]
/// (always pairs Bass Clef sheet music with a sleek thin PitchMeterWidget and
/// interactive BowedStringWidget).
class CelloModule extends InstrumentModule {
  const CelloModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentCello;

  @override
  String get displayName => 'Cello';

  @override
  String get tagline => 'Deep strings, intonation coach & bass clef play-along';

  @override
  Color get color => UITheme.purple;

  @override
  Color get accentColor => UITheme.purpleShadow;

  @override
  String get timbre => 'cello';

  @override
  String get category => 'bowed';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffAndThinPitch;

  @override
  String get defaultClef => 'bass';

  @override
  bool get usesMicByDefault => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return -12;
    final lo = midis.reduce(math.min);
    final hi = midis.reduce(math.max);
    // High Treble-register pieces (e.g. Minuet in G F#4..G5, Canon in D F#4..F#5,
    // Greensleeves G4..F5) drop two octaves into resonant Bass-clef range instead
    // of climbing into 3-ledger-line 4th position (G4).
    if (hi > 74 && lo >= 60 && lo - 24 >= 36) {
      return -24;
    }
    // Only transpose Treble-register melodies down an octave; preserve Bass-clef songs.
    return lo >= 52 ? -12 : 0;
  }

  @override
  int get popMelodyShift => -12;

  @override
  MidiRange get duetRange => const MidiRange(36, 59);

  @override
  MidiRange get sprintRange => const MidiRange(36, 60);

  @override
  List<int> get studioDemoNotes => const [36, 43, 50, 57];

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
  String getBasicsLessonTitle() => 'Cello Open Strings (C-G-D-A)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_cello',
      'title': 'Cello Studio: Intonation & Teacher Play-Along',
      'subtitle':
          'Deep C–G–D–A strings, bass clef, finger tapes & optional metronome!',
      'color': const Color(0xFF6D5B8F),
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'bach_cello_prelude',
        'title': 'Milestone Song: Cello Suite No. 1 Prelude (Bach)',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'cello_open_strings',
          'title': 'C-String, G-String & Smooth Bowing',
          'subtitle':
              'Sink warm arm weight into deep C & G strings, cross smoothly & stop your first low notes!',
          'xp': 35,
          'gems': 15,
          'icon': 'C-G',
          'generator': 'cello_open_strings',
        },
        {
          'id': 'cello_first_pos',
          'title': '1st Position Finger Tapes',
          'subtitle':
              'Play G–A–B–C & D–E–F#–G–A with teacher sharp/flat intonation guidance!',
          'xp': 45,
          'gems': 18,
          'icon': '1ST',
          'generator': 'cello_first_pos',
        },
        {
          'id': 'cello_play_along',
          'title': 'Ode to Joy Play-Along (Metronome)',
          'subtitle':
              'Play along in Bass Clef with optional metronome & teacher report!',
          'xp': 55,
          'gems': 25,
          'icon': 'MET',
          'generator': 'cello_play_along',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'cello_champ': {
        'title': 'Cello Champion',
        'desc': 'Complete a Cello intonation or play-along lesson.',
        'color': const Color(0xFF6D5B8F),
        'icon': 'CLO',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('cello_')) {
      return <String>['cello_champ'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'cello_open_strings',
        'cello_first_pos',
        'cello_play_along',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'cello_open_strings':
        final bowingTeach = <String, dynamic>{
          'title': 'Deep C & G Resonance + Smooth Bowing',
          'body':
              'Draw the bow straight and parallel to the bridge while letting relaxed arm weight sink into the thick C and G strings! In Cello 1st Position, fingers 1–2–3–4 sit one half-step apart (use Finger 1 for a whole step, Finger 3 for a major 3rd, and Finger 4 for a 4th).',
          'clef': 'bass',
          'midis': <int>[36, 38, 40, 41, 43],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'cello',
        };
        final cEx0 = makeBowedExercise(
          [36, 43, 36, 43, 50, 43],
          'C & G String Crossings: Sink relaxed arm weight across C2 -> G2 -> C2 -> G2 -> D3 -> G2!',
          false,
          64,
        );
        cEx0['teach_card'] = bowingTeach;
        return [
          cEx0,
          makeBowedExercise(
            [36, 38, 40, 41, 43],
            'Deep C-String Climb: Open C2 -> D2 (F1) -> E2 (F3) -> F2 (F4) -> Open G2!',
            false,
            66,
          ),
          makeBowedExercise(
            [36, 43, 50, 57, 50, 43, 36],
            'Smooth Full-Cello Bowing Wave: Sweep cleanly C2 -> G2 -> D3 -> A3 and back home!',
            true,
            68,
          ),
        ];
      case 'cello_first_pos':
        final celloPosTeach = <String, dynamic>{
          'title': 'Cello 1st Position Frame (G & D Strings)',
          'body':
              'Keep your thumb relaxed behind Finger 2 and spread your fingers evenly a half-step apart: on the G string, F1 = A2, F3 = B2, F4 = C3; on the D string, F1 = E3, F3 = F#3, F4 = G3!',
          'clef': 'bass',
          'midis': <int>[43, 45, 47, 48, 50],
          'key_signature': 'G',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'cello',
        };
        final cf0 = makeBowedExercise(
          [43, 45, 47, 48],
          'Cello G String (1st Position): G – A – B – C!',
          false,
          68,
          keySignature: 'G',
        );
        cf0['teach_card'] = celloPosTeach;
        return [
          cf0,
          makeBowedExercise(
            [50, 52, 54, 55],
            'Cello D String (1st Position): D – E – F# – G!',
            false,
            68,
            keySignature: 'G',
          ),
          makeBowedExercise(
            [50, 52, 54, 55, 57],
            'Climb up to open A string: D – E – F# – G – A!',
            true,
            72,
            keySignature: 'G',
          ),
        ];
      case 'cello_play_along':
        return [
          makeBowedExercise(
            [54, 54, 55, 57, 57, 55, 54, 52],
            'Cello Play-Along: Ode to Joy (Part 1) — turn on Metronome!',
            true,
            76,
            keySignature: 'D',
          ),
          makeBowedExercise(
            [50, 50, 52, 54, 54, 52, 52],
            'Cello Play-Along: Ode to Joy (Part 2) — listen for clean intonation!',
            true,
            76,
            keySignature: 'D',
          ),
          makeBowedExercise(
            [43, 43, 50, 50, 52, 52, 50],
            'Cello Play-Along: Twinkle Theme on G & D strings!',
            true,
            74,
            keySignature: 'G',
          ),
        ];
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[36, 43, 50, 57];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return 36;
    }
    return scaleId == 'minor' ? 45 : 48;
  }
}
