import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// `AcousticCoach.SILENCE_RMS_GATE` (scripts/core/acoustic_coach.gd).
const double _silenceRmsGate = 0.015;

/// Self-contained 4-string Hawaiian Koa Ukulele instrument plugin module
/// (port of `ukulele_module.gd`).
/// Set-pitch fretted chord instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Chord instrument + Capo transposition support
///   - Bright Karplus-Strong plucked nylon synthesis + fret-buzz / finger-squeeze coaching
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

  /// Godot-parity alias of [chordCatalog].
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
  // 5. PROCEDURAL AUDIO SYNTHESIS (Karplus-Strong Bright Nylon String)
  // ===========================================================================

  @override
  void initVoice(
      Map<String, dynamic> voice, double freq, double mixRate, math.Random rng) {
    final safeFreq = math.max(20.0, freq);
    final period = math.max(8, (mixRate / safeFreq).round());
    final buf = Float32List(period);
    var prev = 0.0;
    const bright = 0.70;
    for (var i = 0; i < period; i++) {
      final r = rng.nextDouble() * 2.0 - 1.0;
      prev = bright * r + (1.0 - bright) * prev;
      buf[i] = prev;
    }
    voice['ks_buf'] = buf;
    voice['ks_idx'] = 0;
    voice['ks_len'] = period;
    voice['ks_decay'] = (0.9925 - (safeFreq / 45000.0)).clamp(0.980, 0.997);
  }

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    if (!voice.containsKey('ks_buf')) {
      initVoice(voice, (voice['freq'] as num? ?? 440.0).toDouble(),
          1.0 / math.max(1e-6, dt), rng);
    }
    final buf = voice['ks_buf'] as Float32List;
    final kIdx = (voice['ks_idx'] as num).toInt();
    final kLen = (voice['ks_len'] as num).toInt();
    final nextIdx = (kIdx + 1) % kLen;
    final out = buf[kIdx];
    buf[kIdx] =
        0.5 * (out + buf[nextIdx]) * (voice['ks_decay'] as num).toDouble();
    voice['ks_idx'] = nextIdx;
    var rel = 1.0;
    final fadeLen = math.min(0.15, dur * 0.25);
    if (age > dur - fadeLen) {
      rel = math.max(0.0, (dur - age) / math.max(1e-5, fadeLen));
    }
    return out * rel * 1.15;
  }

  // ===========================================================================
  // 6. ACOUSTIC TONE COACH
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final detected = ctx['detected'] as bool? ?? false;
    final midiFloat = (ctx['midi_float'] as num? ?? -1.0).toDouble();
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 0.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    var cents = (ctx['cents'] as num? ?? 0.0).toDouble();
    if (!ctx.containsKey('cents') &&
        detected &&
        targetMidi >= 0 &&
        midiFloat >= 0.0) {
      cents = MusicTheory.signedCentsError(midiFloat, targetMidi);
    }

    if (aperiodicity >= 0.18 && noiseRatio >= 2.0 && rms >= _silenceRmsGate) {
      return InstrumentModule.makeCoachResult(
        'fret_buzz',
        'warn',
        'FRET BUZZ',
        'Hearing string buzz — press firmly right behind the fret wire!',
        UITheme.red,
      );
    }
    if (detected &&
        targetMidi >= 0 &&
        midiFloat >= 0.0 &&
        cents >= 16.0 &&
        cents <= 45.0 &&
        rms >= 0.06) {
      return InstrumentModule.makeCoachResult(
        'pressing_too_hard',
        'hint',
        'LIGHTER FINGER',
        'Pressing a bit too hard (bent sharp) — relax your fretting finger!',
        UITheme.orange,
      );
    }
    return {};
  }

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
        return _genChordCombos();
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

  List<Map<String, dynamic>> _genChordCombos() {
    const progIds = ['two_chord_jam', 'pop_classic', 'campfire', 'minor_story'];
    final exs = <Map<String, dynamic>>[];
    for (final pid in progIds) {
      final prog = MusicTheory.chordProgressions[pid] ??
          MusicTheory.chordProgressions['pop_classic']!;
      exs.add({
        'type': 'chord_progression',
        'instrument_id': MusicTheory.instrumentUkulele,
        'progression_id': pid,
        'prompt': 'Chord Combo: Play ${prog['name']} in order!',
        'hint': '${prog['tip_ukulele']}',
        'chords': List<dynamic>.from(prog['chords'] as List),
        'bpm': 72,
        'timbre': 'ukulele',
      });
    }
    return exs;
  }
}
