import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained Piano instrument plugin module (port of `piano_module.gd`).
/// Set-pitch keyboard instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Supports Grand Staff & Two-Hand (RH / LH / Both) sheet music
///   - Additive hammer-strike procedural synthesis + loud-clipping acoustic coaching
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

  /// Godot-parity alias of [chordCatalog].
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
  // 5. PROCEDURAL AUDIO SYNTHESIS (Additive Hammer Piano)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.008);
    final decay = math.exp(-age * 2.8);
    var release = 1.0;
    if (age > dur - 0.08) {
      release = math.max(0.0, (dur - age) / 0.08);
    }
    final env = attack * (0.25 + 0.75 * decay) * release;
    var s = math.sin(phase) * 0.68;
    s += math.sin(phase * 2.0) * 0.24 * math.exp(-age * 4.5);
    s += math.sin(phase * 3.0) * 0.11 * math.exp(-age * 7.5);
    s += math.sin(phase * 4.0) * 0.05 * math.exp(-age * 11.0);
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * dt, InstrumentModule.tau * 12.0);
    return s * env;
  }

  // ===========================================================================
  // 6. ACOUSTIC TONE COACH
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
          'title': 'White Keys Safari',
          'subtitle': 'Find C, D, E, F, G, A, B across the keyboard.',
          'xp': 30,
          'gems': 12,
          'icon': 'KEY',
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
    if (sessionId.startsWith('piano_')) {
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
        return _genChordCombos();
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
  }) {
    return {
      'type': 'piano_find',
      'prompt': prompt,
      'hint':
          'Look for C3, C4, and C5 landmarks right before each group of 2 black keys!',
      'target_midi': targetMidi,
      'ear_only': earOnly,
      'piano_start_midi': pianoStart,
      'piano_end_midi': pianoEnd,
      'exact_octave': exactOctave,
      'timbre': 'piano',
    };
  }

  List<Map<String, dynamic>> _genPianoKeys() {
    return [
      _makePianoFindEx(
          60, 'Tap C4 (just left of the group of 2 black keys)!', false),
      _makePianoFindEx(
          65, 'Tap F4 (just left of the group of 3 black keys)!', false),
      _makePianoFindEx(69, 'Tap A4 on the piano!', false),
      _makePianoFindEx(71, 'Tap B4 (just right of the 3 black keys)!', false),
      _makePianoFindEx(
          64, 'Ear Test: Listen and tap the matching piano key!', true),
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
    final targetSym = symbols[0];
    final targetChord = MusicTheory.pianoChords[targetSym]!;
    final choices = <String>[];
    for (final sym in symbols) {
      choices.add('${MusicTheory.pianoChords[sym]!['name']}');
    }
    if (choices.length < 3) {
      choices.add('A Minor');
    }
    exs.add({
      'type': 'multiple_choice',
      'prompt': 'Listen to this piano chord! Which chord is it?',
      'hint': 'Tap Listen Again if you want another hear.',
      'audio_chord': List<int>.from(targetChord['midis'] as List),
      'timbre': 'piano',
      'choices': choices,
      'correct_index': 0,
    });
    return exs;
  }

  List<Map<String, dynamic>> _genChordCombos() {
    const progIds = ['two_chord_jam', 'pop_classic', 'campfire', 'minor_story'];
    final exs = <Map<String, dynamic>>[];
    for (final pid in progIds) {
      final prog = MusicTheory.chordProgressions[pid] ??
          MusicTheory.chordProgressions['pop_classic']!;
      exs.add({
        'type': 'chord_progression',
        'instrument_id': MusicTheory.instrumentPiano,
        'progression_id': pid,
        'prompt': 'Chord Combo: Play ${prog['name']} in order!',
        'hint': '${prog['tip_piano']}',
        'chords': List<dynamic>.from(prog['chords'] as List),
        'bpm': 72,
        'timbre': 'piano',
      });
    }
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
