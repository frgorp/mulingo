import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained 6-string Acoustic Guitar instrument plugin module.
/// Set-pitch fretted chord instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Chord instrument + Capo transposition support
///   - Fret-buzz & finger-squeeze acoustic tone coaching
class GuitarModule extends InstrumentModule {
  const GuitarModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentGuitar;

  @override
  String get displayName => 'Guitar';

  @override
  String get tagline => 'Fretboard, chord combos, strumming & scales';

  @override
  Color get color => UITheme.orange;

  @override
  Color get accentColor => UITheme.orangeShadow;

  @override
  String get timbre => 'guitar';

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

  @override
  int get writtenStaffMidiOffset => 12;

  /// Guitar chord library (`MusicTheory.guitarChords`).
  Map<String, Map<String, dynamic>> get chordCatalog =>
      MusicTheory.guitarChords;

  /// Alias of [chordCatalog].
  Map<String, Map<String, dynamic>> getChordCatalog() => chordCatalog;

  Map<String, dynamic> getCapoSuggestion(int targetSemitonesFromC) {
    return MusicTheory.capoSuggestion(
        targetSemitonesFromC, MusicTheory.instrumentGuitar);
  }

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) => songbookShiftFromEvents(rawNotes);

  /// Computes octave shift from raw MIDI ints and/or note-event maps
  /// (`{'midi': int, 'is_rest': bool}`).
  int songbookShiftFromEvents(List<dynamic> rawNotes) {
    var hi = 0;
    for (final m in InstrumentModule.pitchedMidis(rawNotes)) {
      hi = math.max(hi, m);
    }
    return hi > 72 ? -12 : 0;
  }

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(40, 64);

  @override
  MidiRange get sprintRange => const MidiRange(40, 67);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes => const [40, 45, 50, 55, 59, 64];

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
  String getBasicsLessonTitle() => 'Open Strings & Pitch';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_guitar',
      'title': 'Guitar Lab: Fretboard & Chord Combos',
      'subtitle':
          'Learn the 6 strings, strum open chords, and practice real chord switches!',
      'color': UITheme.orange,
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'scarborough_fair',
        'title': 'Milestone Song: Scarborough Fair',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'guitar_strings',
          'title': 'First Fretted Notes (Frets 1–3)',
          'subtitle':
              'Press frets 1–3 on the treble & middle strings to play your first fretted notes!',
          'xp': 30,
          'gems': 12,
          'icon': 'FRT',
          'generator': 'guitar_strings',
        },
        {
          'id': 'guitar_chords_1',
          'title': 'First Open Chords',
          'subtitle': 'Place fingers & strum Em, C, and G Major!',
          'xp': 40,
          'gems': 18,
          'icon': 'Em',
          'generator': 'guitar_chords_1',
        },
        {
          'id': 'guitar_chords_2',
          'title': 'Campfire Chord Shapes',
          'subtitle':
              'Master D, Am, Dm, easy F, E, and A chords by sight and ear!',
          'xp': 45,
          'gems': 20,
          'icon': 'G-D',
          'generator': 'guitar_chords_2',
        },
        {
          'id': 'guitar_chord_combos',
          'title': 'Guitar Chord Combinations',
          'subtitle':
              'Switch smoothly through C–Am–F–C, C–G–Am–F, G–D–Em–C & Am–Dm–Em–Am!',
          'xp': 55,
          'gems': 25,
          'icon': 'CMB',
          'generator': 'guitar_chord_combos',
        },
        {
          'id': 'guitar_flamenco_world',
          'title': 'Flamenco & Blues Guitar Scales',
          'subtitle':
              'Play Spanish Phrygian Dominant & Blues riffs on the fretboard!',
          'xp': 55,
          'gems': 25,
          'icon': 'FLM',
          'generator': 'guitar_flamenco_world',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'guitar_hero': {
        'title': 'Guitar Strummer',
        'desc': 'Complete a Guitar track lesson.',
        'color': UITheme.orange,
        'icon': 'GTR',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('guitar_')) {
      return <String>['guitar_hero'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'guitar_strings',
        'guitar_chords_1',
        'guitar_chords_2',
        'guitar_chord_combos',
        'guitar_flamenco_world',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'guitar_strings':
        return _genGuitarStrings();
      case 'guitar_chords_1':
        return _genGuitarChords(const ['Em', 'C', 'G'],
            includeDiagramTeach: true);
      case 'guitar_chords_2':
        return _genGuitarChords(const ['D', 'Am', 'Dm', 'F', 'E', 'A']);
      case 'guitar_chord_combos':
        return buildChordCombos();
      case 'guitar_flamenco_world':
        return _genGuitarFlamencoWorld();
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[40, 45, 50, 55, 59, 64];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return scaleId == 'minor' ? 40 : 43;
    }
    return scaleId == 'minor' ? 52 : 48;
  }

  Map<String, dynamic> _makeGuitarChordEx(String chordSymbol, bool showGuide) {
    final chord = MusicTheory.guitarChords[chordSymbol]!;
    return {
      'type': 'guitar_chord_build',
      'prompt':
          'Build & Strum ${chord['name']} ($chordSymbol) on the Guitar Fretboard!',
      'hint': '${chord['hint']}',
      'chord_symbol': chordSymbol,
      'show_guide': showGuide,
      'timbre': 'guitar',
    };
  }

  List<Map<String, dynamic>> _genGuitarStrings() {
    final frettedTeach = <String, dynamic>{
      'title': 'Pressing Your First Fretted Notes (Frets 1–3)',
      'body':
          'Each fret raises a string by one half-step! Curve your fingertip right behind the metal fret wire (not on top of it): Finger 1 handles Fret 1, Finger 2 handles Fret 2, and Finger 3 handles Fret 3.',
      'clef': 'treble',
      'midis': <int>[64, 65, 67, 59, 60, 62],
      'key_signature': 'C',
      'time_signature': '',
      'rhythm_symbol': '',
      'timbre': 'guitar',
    };
    final ex0 = _makeScalePlayEx(
      const [64, 65, 67, 65, 64],
      'High e String (Frets 0–3): Play open E4 -> F4 (Fret 1) -> G4 (Fret 3) -> F4 -> E4!',
      'major',
      startFret: 1,
      numFrets: 4,
    );
    ex0['teach_card'] = frettedTeach;
    return [
      ex0,
      _makeScalePlayEx(
        const [59, 60, 62, 60, 59],
        'B String (Frets 0–3): Play open B3 -> C4 (Fret 1) -> D4 (Fret 3) -> C4 -> B3!',
        'major',
        startFret: 1,
        numFrets: 4,
      ),
      _makeScalePlayEx(
        const [50, 52, 53, 55, 57],
        'D & G Strings (Frets 0–3): Climb D3 -> E3 (Fret 2) -> F3 (Fret 3) -> open G3 -> A3 (Fret 2)!',
        'major',
        startFret: 1,
        numFrets: 4,
      ),
      _makeScalePlayEx(
        const [60, 62, 64, 65, 67, 64, 60],
        'First-Position Melody (Frets 0–3): Connect C4 – D4 – E4 – F4 – G4 – E4 – C4 across B & high e!',
        'major',
        startFret: 1,
        numFrets: 4,
      ),
    ];
  }

  List<Map<String, dynamic>> _genGuitarChords(
    List<String> symbols, {
    bool includeDiagramTeach = false,
  }) {
    final exs = <Map<String, dynamic>>[];
    for (var i = 0; i < symbols.length; i++) {
      final ex = _makeGuitarChordEx(symbols[i], true);
      if (i == 0 && includeDiagramTeach) {
        ex['teach_card'] = <String, dynamic>{
          'title': 'How to Read a Guitar Chord Diagram (O · X · 1–4)',
          'body':
              'Vertical lines are your 6 strings from thick low E (left) to thin high e (right), and horizontal bars are frets. An O above a string means strum it OPEN, an X means MUTE/skip it, and numbered dots show left-hand fingers: 1 = Index, 2 = Middle, 3 = Ring, 4 = Pinky!',
          'clef': 'treble',
          'midis': <int>[52, 55, 59, 64],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'guitar',
        };
      }
      exs.add(ex);
    }
    final quizSym = symbols[symbols.length > 1 ? 1 : 0];
    final targetName = '${MusicTheory.guitarChords[quizSym]!['name']}';
    final rawChoices = <String>[
      for (final sym in symbols) '${MusicTheory.guitarChords[sym]!['name']}',
    ];
    if (rawChoices.length < 3) {
      rawChoices.add('D Major');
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
          'Look at this Guitar Chord Diagram and hear it strummed! Which chord is it?',
      'hint': '${MusicTheory.guitarChords[quizSym]!['hint']}',
      'guitar_diagram': quizSym,
      'audio_guitar_chord': quizSym,
      'timbre': 'guitar',
      'choices': rotated,
      'correct_index': rotated.indexOf(targetName),
    });
    return exs;
  }

  Map<String, dynamic> _makeScalePlayEx(
    List<int> notes,
    String prompt,
    String scaleId, {
    int startFret = 1,
    int numFrets = 5,
  }) {
    final formula = '${(MusicTheory.scales[scaleId] ?? MusicTheory.scales['major']!)['formula']}';
    var lo = 60;
    var hi = 76;
    if (notes.isNotEmpty) {
      lo = notes[0];
      hi = notes[0];
      for (final m in notes) {
        lo = math.min(lo, m);
        hi = math.max(hi, m);
      }
    }
    final pStart = (lo - MusicTheory.posMod(lo, 12)).clamp(36, 60);
    final pEnd = math
        .max(pStart + 16, hi + (12 - MusicTheory.posMod(hi, 12)) % 12)
        .clamp(60, 84);
    return {
      'type': 'scale_play',
      'instrument_id': MusicTheory.instrumentGuitar,
      'scale_id': scaleId,
      'prompt': prompt,
      'hint':
          'Scale step pattern: $formula. Follow each note cleanly across the octaves!',
      'target_midis': notes,
      'piano_start_midi': pStart,
      'piano_end_midi': pEnd,
      'start_fret': startFret,
      'num_frets': numFrets,
      'timbre': 'guitar',
    };
  }

  List<Map<String, dynamic>> _genGuitarFlamencoWorld() {
    return [
      _makeScalePlayEx(
        MusicTheory.getWorldScaleMidis('spanish_flamenco',
            rootOverride: 52, includeDescending: false),
        'Spanish Flamenco Guitar Scale in Open Position (Frets 0–5): E – F – G# – A – B – C – D – E!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
      _makeScalePlayEx(
        MusicTheory.getWorldScaleMidis('blues_scale',
            rootOverride: 40, includeDescending: false),
        'Guitar Blues Scale in Open Position (Frets 0–5): E – G – A – Bb Blue Note – B – D – E!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
      _makeScalePlayEx(
        MusicTheory.getWorldScaleMidis('japanese_hirajoshi',
            rootOverride: 50, includeDescending: false),
        'Japanese Hirajoshi Scale on Guitar in Open Position (Frets 0–5): D – E – F – A – Bb – D!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
    ];
  }
}
