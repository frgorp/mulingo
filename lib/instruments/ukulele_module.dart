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
  int songbookShift(List<dynamic> rawNotes) => 0;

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
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'ukulele_strings',
          'title': 'Meet the 4 Strings (G-C-E-A)',
          'subtitle': 'Good Cats Eat Apples — pluck all 4 ukulele strings!',
          'xp': 30,
          'gems': 12,
          'icon': 'GCE',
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
          'subtitle': 'Master G, G7, Dm, and A chords by sight and ear!',
          'xp': 45,
          'gems': 20,
          'icon': 'G7',
          'generator': 'ukulele_chords_2',
        },
        {
          'id': 'ukulele_chord_combos',
          'title': 'Ukulele Chord Combinations',
          'subtitle': 'Practice real song progressions (C–Am–F–C & C–G–Am–F)!',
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
        return _genUkuleleChords(const ['C', 'Am', 'F']);
      case 'ukulele_chords_2':
        return _genUkuleleChords(const ['G', 'G7', 'Dm', 'A']);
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
    return [
      _makeUkuleleStringEx(0, 'Pluck String 4 — Top G string (Good)!'),
      _makeUkuleleStringEx(1, 'Pluck String 3 — Thickest C string (Cats)!'),
      _makeUkuleleStringEx(2, 'Pluck String 2 — E string (Eat)!'),
      _makeUkuleleStringEx(3, 'Pluck String 1 — High A string (Apples)!'),
    ];
  }

  List<Map<String, dynamic>> _genUkuleleChords(List<String> symbols) {
    final exs = <Map<String, dynamic>>[];
    for (var i = 0; i < symbols.length; i++) {
      exs.add(_makeUkuleleChordEx(symbols[i], i < 2));
    }
    final quizSym = symbols[0];
    final choices = <String>[];
    for (final sym in symbols) {
      choices.add('${MusicTheory.ukuleleChords[sym]!['name']}');
    }
    if (choices.length < 3) {
      choices.add('G Major');
    }
    exs.add({
      'type': 'multiple_choice',
      'prompt':
          'Look at this Ukulele Chord Diagram and hear it strummed! Which chord is it?',
      'hint': '${MusicTheory.ukuleleChords[quizSym]!['hint']}',
      'ukulele_diagram': quizSym,
      'audio_ukulele_chord': quizSym,
      'timbre': 'ukulele',
      'choices': choices,
      'correct_index': 0,
    });
    return exs;
  }
}
