import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained 4-string Hawaiian Koa Ukulele instrument plugin module.
/// Set-pitch fretted chord instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Chord instrument + Capo transposition support
///   - Fret-buzz & finger-squeeze acoustic tone coaching
class UkuleleModule extends InstrumentModule {
  const UkuleleModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentUkulele;

  @override
  String get displayName => 'Ukulele';

  @override
  String get tagline => '4 strings, easy island chords, combos & scales';

  @override
  Color get color => UITheme.teal;

  @override
  Color get accentColor => UITheme.tealShadow;

  @override
  String get timbre => 'ukulele';

  @override
  String get category => 'chord';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffOnly;

  @override
  String get defaultClef => 'treble';

  @override
  bool get supportsGrandStaff => false;

  @override
  bool get supportsTwoHand => false;

  @override
  bool get isChordInstrument => true;

  @override
  bool get usesMicByDefault => false;

  @override
  bool get supportsCapo => true;

  /// Ukulele chord library (`MusicTheory.ukuleleChords`).
  Map<String, Map<String, dynamic>> get chordCatalog =>
      MusicTheory.ukuleleChords;

  /// Alias of [chordCatalog].
  Map<String, Map<String, dynamic>> getChordCatalog() => chordCatalog;

  Map<String, dynamic> getCapoSuggestion(int targetSemitonesFromC) {
    return MusicTheory.capoSuggestion(
        targetSemitonesFromC, MusicTheory.instrumentUkulele);
  }

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    return lo < 60 ? 12 : 0;
  }

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(60, 74);

  @override
  MidiRange get sprintRange => const MidiRange(60, 76);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes => const [67, 60, 64, 69, 72];

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
          int targetMidi, Map<String, dynamic> ctx) =>
      InstrumentModule.evaluateFrettedTechnique(targetMidi, ctx);

  // ===========================================================================
  // 7. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Ukulele Open Strings (G-C-E-A)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_ukulele',
      'title': 'Ukulele Lab: 4 Strings, Chords & Combos',
      'subtitle':
          'Learn G–C–E–A strings, easy 1-finger chords, and breezy island progressions!',
      'color': UITheme.teal,
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'frere_jacques',
        'title': 'Milestone Song: Frère Jacques (Island Strum)',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'ukulele_strings',
          'title': 'First Fretted Notes (Frets 1–3)',
          'subtitle':
              'Press frets 1–3 on C, E & A strings to play your first fretted ukulele notes!',
          'xp': 30,
          'gems': 12,
          'icon': 'FRT',
          'generator': 'ukulele_strings',
        },
        {
          'id': 'ukulele_chords_1',
          'title': 'Easy 1- & 2-Finger Chords',
          'subtitle': 'Build & strum C, Am, and F Major in seconds!',
          'xp': 40,
          'gems': 18,
          'icon': 'C-F',
          'generator': 'ukulele_chords_1',
        },
        {
          'id': 'ukulele_chords_2',
          'title': 'Island Chord Shapes',
          'subtitle':
              'Master G, G7, Dm, D, Em, and A chords by sight and ear!',
          'xp': 45,
          'gems': 20,
          'icon': 'G7',
          'generator': 'ukulele_chords_2',
        },
        {
          'id': 'ukulele_chord_combos',
          'title': 'Ukulele Chord Combinations',
          'subtitle':
              'Practice real song progressions (C–Am–F–C, C–G–Am–F, G–D–Em–C & Am–Dm–Em–Am)!',
          'xp': 55,
          'gems': 25,
          'icon': 'CMB',
          'generator': 'ukulele_chord_combos',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'ukulele_star': {
        'title': 'Island Strummer',
        'desc': 'Complete a Ukulele track lesson.',
        'color': UITheme.teal,
        'icon': 'UKE',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('ukulele_')) {
      return <String>['ukulele_star'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'ukulele_strings',
        'ukulele_chords_1',
        'ukulele_chords_2',
        'ukulele_chord_combos',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'ukulele_strings':
        return _genUkuleleStrings();
      case 'ukulele_chords_1':
        return _genUkuleleChords(const ['C', 'Am', 'F'],
            includeDiagramTeach: true);
      case 'ukulele_chords_2':
        return _genUkuleleChords(const ['G', 'G7', 'Dm', 'D', 'Em', 'A']);
      case 'ukulele_chord_combos':
        return buildChordCombos();
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[67, 60, 64, 69];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return 60;
    }
    return scaleId == 'minor' ? 69 : 60;
  }

  Map<String, dynamic> _makeUkuleleStringEx(int stringIdx, String prompt) {
    return {
      'type': 'ukulele_string_find',
      'prompt': prompt,
      'hint': 'From left to right: G – C – E – A (Good Cats Eat Apples)!',
      'target_string': stringIdx,
      'target_fret': 0,
      'audio_note': MusicTheory.ukuleleOpenMidi[stringIdx],
      'timbre': 'ukulele',
    };
  }

  Map<String, dynamic> _makeUkuleleScaleEx(List<int> notes, String prompt) {
    return {
      'type': 'scale_play',
      'instrument_id': MusicTheory.instrumentUkulele,
      'scale_id': 'major',
      'prompt': prompt,
      'hint':
          'Press cleanly right behind frets 1, 2, or 3 (Finger 1 -> Fret 1, Finger 2 -> Fret 2, Finger 3 -> Fret 3)!',
      'target_midis': notes,
      'piano_start_midi': 60,
      'piano_end_midi': 76,
      'start_fret': 1,
      'num_frets': 4,
      'timbre': 'ukulele',
    };
  }

  Map<String, dynamic> _makeUkuleleChordEx(String chordSymbol, bool showGuide) {
    final chord = MusicTheory.ukuleleChords[chordSymbol]!;
    return {
      'type': 'ukulele_chord_build',
      'prompt': 'Build & Strum ${chord['name']} ($chordSymbol) on the Ukulele!',
      'hint': '${chord['hint']}',
      'chord_symbol': chordSymbol,
      'show_guide': showGuide,
      'timbre': 'ukulele',
    };
  }

  List<Map<String, dynamic>> _genUkuleleStrings() {
    final frettedTeach = <String, dynamic>{
      'title': 'First Fretted Notes on Ukulele (Frets 1–3)',
      'body':
          'Each fret climbs one half-step! Start from your open C, E, and A strings and press right behind Frets 1–3 to unlock every note of the C Major scale (C4–D4–E4–F4–G4–A4–B4–C5).',
      'clef': 'treble',
      'midis': <int>[60, 62, 64, 65, 67, 69, 71, 72],
      'key_signature': 'C',
      'time_signature': '',
      'rhythm_symbol': '',
      'timbre': 'ukulele',
    };
    final ex0 = _makeUkuleleStringEx(
      1,
      'Anchor Warm-Up: Pluck your open C string (String 3) — home base before fretting!',
    );
    ex0['teach_card'] = frettedTeach;
    return [
      ex0,
      _makeUkuleleScaleEx(
        const [60, 62, 64, 65, 67],
        'C & E Strings (Frets 0–3): Play open C4 -> D4 (C Fret 2) -> open E4 -> F4 (E Fret 1) -> G4 (E Fret 3)!',
      ),
      _makeUkuleleScaleEx(
        const [69, 71, 72, 71, 69],
        'High A String (Frets 0–3): Play open A4 -> B4 (A Fret 2) -> C5 (A Fret 3) -> B4 -> A4!',
      ),
      _makeUkuleleScaleEx(
        const [60, 62, 64, 65, 67, 69, 72],
        'Island Fretboard Melody (Frets 0–3): Connect C4 – D4 – E4 – F4 – G4 – A4 – C5!',
      ),
    ];
  }

  List<Map<String, dynamic>> _genUkuleleChords(
    List<String> symbols, {
    bool includeDiagramTeach = false,
  }) {
    final exs = <Map<String, dynamic>>[];
    for (var i = 0; i < symbols.length; i++) {
      final ex = _makeUkuleleChordEx(symbols[i], true);
      if (i == 0 && includeDiagramTeach) {
        ex['teach_card'] = <String, dynamic>{
          'title': 'How to Read a Ukulele Chord Diagram (O · X · 1–4)',
          'body':
              'Vertical lines show your 4 strings from left to right (G – C – E – A) and horizontal bars are frets. An O above a string means strum it OPEN, an X means MUTE/skip it, and numbered dots show left-hand fingers: 1 = Index, 2 = Middle, 3 = Ring, 4 = Pinky!',
          'clef': 'treble',
          'midis': <int>[60, 64, 67, 72],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'ukulele',
        };
      }
      exs.add(ex);
    }
    final quizSym = symbols[symbols.length > 1 ? 1 : 0];
    final targetName = '${MusicTheory.ukuleleChords[quizSym]!['name']}';
    final rawChoices = <String>[
      for (final sym in symbols) '${MusicTheory.ukuleleChords[sym]!['name']}',
    ];
    if (rawChoices.length < 3) {
      rawChoices.add('G Major');
    }
    var shift = (symbols.length + quizSym.codeUnitAt(0)) % rawChoices.length;
    var rotated = <String>[
      for (var k = 0; k < rawChoices.length; k++)
        rawChoices[(k + shift) % rawChoices.length],
    ];
    if (rotated.length > 1 && rotated.indexOf(targetName) == 0) {
      shift = (shift + 1) % rawChoices.length;
      rotated = <String>[
        for (var k = 0; k < rawChoices.length; k++)
          rawChoices[(k + shift) % rawChoices.length],
      ];
    }
    exs.add({
      'type': 'multiple_choice',
      'prompt':
          'Look at this Ukulele Chord Diagram and hear it strummed! Which chord is it?',
      'hint': '${MusicTheory.ukuleleChords[quizSym]!['hint']}',
      'ukulele_diagram': quizSym,
      'audio_ukulele_chord': quizSym,
      'timbre': 'ukulele',
      'choices': rotated,
      'correct_index': rotated.indexOf(targetName),
    });
    return exs;
  }
}
