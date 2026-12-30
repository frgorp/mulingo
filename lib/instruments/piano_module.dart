import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained Piano instrument plugin module.
/// Set-pitch keyboard instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Supports Grand Staff & Two-Hand (RH / LH / Both) sheet music
///   - Loud-clipping acoustic tone coaching & chord-combo curriculum hooks
class PianoModule extends InstrumentModule {
  const PianoModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentPiano;

  @override
  String get displayName => 'Piano';

  @override
  String get tagline => 'Keys, chord combos, scales & sight reading';

  @override
  Color get color => UITheme.blue;

  @override
  Color get accentColor => UITheme.blueShadow;

  @override
  String get timbre => 'piano';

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
  bool get supportsGrandStaff => true;

  @override
  bool get supportsTwoHand => true;

  @override
  bool get isChordInstrument => false;

  @override
  bool get usesMicByDefault => false;

  @override
  bool get supportsCapo => false;

  /// Piano chord library (`MusicTheory.pianoChords`).
  Map<String, Map<String, dynamic>> get chordCatalog => MusicTheory.pianoChords;

  /// Alias of [chordCatalog].
  Map<String, Map<String, dynamic>> getChordCatalog() => chordCatalog;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) => 0;

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(55, 76);

  @override
  MidiRange get sprintRange => const MidiRange(48, 79);

  @override
  String get sprintClef => 'grand';

  @override
  List<int> get studioDemoNotes =>
      const [48, 52, 55, 60, 62, 64, 65, 67, 69, 71, 72];

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    if (clipRatio >= 0.02) {
      return InstrumentModule.makeCoachResult(
        'too_loud',
        'warn',
        'SOFTER TOUCH',
        'Very loud/clipping — try a lighter touch on the keys!',
        UITheme.orange,
      );
    }
    return {};
  }

  // ===========================================================================
  // 7. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Meet the Notes (C–G)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_piano',
      'title': 'Piano Lab: Keys, Chords & Combos',
      'subtitle':
          'Master keys, build triads, and switch smoothly through chord progressions!',
      'color': UITheme.blue,
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'piano_keys_1',
          'title': 'Black Keys & Sharps/Flats Safari',
          'subtitle':
              'Meet C#/Db, F#/Gb & Bb across the 2- and 3-black-key landmarks!',
          'xp': 30,
          'gems': 12,
          'icon': '#/b',
          'generator': 'piano_keys',
        },
        {
          'id': 'piano_chords_major',
          'title': 'Happy Piano Chords',
          'subtitle': 'Build C, F, and G Major triads on the keys!',
          'xp': 40,
          'gems': 18,
          'icon': 'C-G',
          'generator': 'piano_chords_major',
        },
        {
          'id': 'piano_chords_minor',
          'title': 'Cozy Minor Chords',
          'subtitle': 'Build Am, Dm, and Em and hear Major vs. Minor.',
          'xp': 45,
          'gems': 20,
          'icon': 'Am',
          'generator': 'piano_chords_minor',
        },
        {
          'id': 'piano_chord_combos',
          'title': 'Piano Chord Combinations',
          'subtitle':
              'Practice real song progressions (C–G–Am–F & G–D–Em–C)!',
          'xp': 50,
          'gems': 24,
          'icon': 'CMB',
          'generator': 'piano_chord_combos',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'piano_pro': {
        'title': 'Piano Explorer',
        'desc': 'Complete a Piano track lesson.',
        'color': UITheme.blue,
        'icon': 'PNO',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('piano_') || instrumentUsed == id) {
      return <String>['piano_pro'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'piano_keys',
        'piano_chords_major',
        'piano_chords_minor',
        'piano_chord_combos',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'piano_keys':
        return _genPianoKeys();
      case 'piano_chords_major':
        return _genPianoChords(const ['C', 'F', 'G']);
      case 'piano_chords_minor':
        return _genPianoChords(const ['Am', 'Dm', 'Em', 'C']);
      case 'piano_chord_combos':
        return buildChordCombos();
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[60, 62, 64, 65, 67];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return scaleId == 'minor' ? 57 : 48;
    }
    return scaleId == 'minor' ? 62 : 60;
  }

  Map<String, dynamic> _makePianoFindEx(
    int targetMidi,
    String prompt,
    bool earOnly, {
    int pianoStart = 60,
    int pianoEnd = 76,
    bool exactOctave = false,
    String? hint,
    Map<String, dynamic>? teachCard,
  }) {
    final ex = <String, dynamic>{
      'type': 'piano_find',
      'prompt': prompt,
      'hint': hint ??
          'Look for C3, C4, and C5 landmarks right before each group of 2 black keys!',
      'target_midi': targetMidi,
      'ear_only': earOnly,
      'piano_start_midi': pianoStart,
      'piano_end_midi': pianoEnd,
      'exact_octave': exactOctave,
      'timbre': 'piano',
    };
    if (teachCard != null && teachCard.isNotEmpty) {
      ex['teach_card'] = teachCard;
    }
    return ex;
  }

  List<Map<String, dynamic>> _genPianoKeys() {
    final blackKeysTeach = <String, dynamic>{
      'title': 'Black Keys & Sharps / Flats (♯ / ♭)',
      'body':
          'Black keys come in alternating groups of 2 and 3! Stepping one half-step UP from a white key gives a Sharp (♯, like C# or F#); stepping one half-step DOWN gives a Flat (♭, like Db, Gb, or Bb). Learn them now so chords like D Major (D–F#–A) feel effortless!',
      'clef': 'treble',
      'midis': <int>[61, 63, 66, 68, 70],
      'key_signature': 'C',
      'time_signature': '',
      'rhythm_symbol': '',
      'timbre': 'piano',
    };
    return [
      _makePianoFindEx(
        61,
        'Tap C#4 / Db4 (the LEFT black key in the group of 2)!',
        false,
        hint: 'C#4/Db4 sits one half-step right above Middle C4.',
        teachCard: blackKeysTeach,
      ),
      _makePianoFindEx(
        66,
        'Tap F#4 / Gb4 (the FIRST black key in the group of 3 — star of D Major)!',
        false,
        hint: 'Find the group of 3 black keys right above F4 — tap the leftmost one!',
      ),
      _makePianoFindEx(
        70,
        'Tap Bb4 / A#4 (the RIGHTMOST black key in the group of 3)!',
        false,
        hint: 'Bb4 sits one half-step just below B4 at the right end of the 3 black keys.',
      ),
      _makePianoFindEx(
        63,
        'Tap Eb4 / D#4 (the RIGHT black key in the group of 2)!',
        false,
        hint: 'Eb4/D#4 sits right between D4 and E4 in the 2-black-key pair.',
      ),
      _makePianoFindEx(
        66,
        'Ear Safari: Listen and tap the matching black key on the piano!',
        true,
        hint: 'Listen closely — it is F#4/Gb4, the first key in the group of 3 black keys!',
      ),
    ];
  }

  List<Map<String, dynamic>> _genPianoChords(List<String> symbols) {
    final exs = <Map<String, dynamic>>[];
    for (var i = 0; i < symbols.length; i++) {
      final sym = symbols[i];
      final chord = MusicTheory.pianoChords[sym]!;
      exs.add({
        'type': 'piano_chord_build',
        'prompt': 'Build the ${chord['name']} ($sym) chord on the piano!',
        'hint': '${chord['hint']}',
        'chord_symbol': sym,
        'target_midis': List<int>.from(chord['midis'] as List),
        'show_guide': i < 2,
        'timbre': 'piano',
      });
    }
    final targetSym = symbols[symbols.length > 1 ? 1 : 0];
    final targetChord = MusicTheory.pianoChords[targetSym]!;
    final targetName = '${targetChord['name']}';
    final rawChoices = <String>[
      for (final sym in symbols) '${MusicTheory.pianoChords[sym]!['name']}',
    ];
    if (rawChoices.length < 3) {
      rawChoices.add('A Minor');
    }
    var shift = (symbols.length + targetSym.codeUnitAt(0)) % rawChoices.length;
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
      'prompt': 'Listen to this piano chord! Which chord is it?',
      'hint': 'Tap Listen Again if you want another hear.',
      'audio_chord': List<int>.from(targetChord['midis'] as List),
      'timbre': 'piano',
      'choices': rotated,
      'correct_index': rotated.indexOf(targetName),
    });
    return exs;
  }

  // ===========================================================================
  // 8. STATIC HELPERS (UI stage builders live in the widget layer)
  // ===========================================================================

  /// Standard right-hand chord fingering badges for `PianoWidget.setFingerHints`
  /// (1-3-5 triads, 1-2-3-5 sevenths). Keys are MIDI notes, values finger labels.
  static Map<int, String> chordFingerHints(List<int> midis) {
    final notes = <int>[];
    for (final m in midis) {
      if (!notes.contains(m)) {
        notes.add(m);
      }
    }
    notes.sort();
    var pattern = <String>[];
    if (notes.length == 3) {
      pattern = ['1', '3', '5'];
    } else if (notes.length == 4) {
      pattern = ['1', '2', '3', '5'];
    }
    final out = <int, String>{};
    for (var i = 0; i < math.min(pattern.length, notes.length); i++) {
      out[notes[i]] = pattern[i];
    }
    return out;
  }
}
