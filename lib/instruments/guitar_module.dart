import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// `AcousticCoach.SILENCE_RMS_GATE` (scripts/core/acoustic_coach.gd).
const double _silenceRmsGate = 0.015;

/// Self-contained 6-string Acoustic Guitar instrument plugin module
/// (port of `guitar_module.gd`).
/// Set-pitch fretted chord instrument:
///   - 3-tier notation policy: [MusicTheory.notationStaffOnly] (NEVER renders a pitch bar)
///   - Chord instrument + Capo transposition support
///   - Karplus-Strong plucked acoustic string synthesis + fret-buzz / finger-squeeze coaching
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

  /// Guitar chord library (`MusicTheory.guitarChords`).
  Map<String, Map<String, dynamic>> get chordCatalog =>
      MusicTheory.guitarChords;

  /// Godot-parity alias of [chordCatalog].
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

  /// Godot-parity variant accepting raw MIDI ints and/or note-event maps
  /// (`{'midi': int, 'is_rest': bool}`), exactly like `get_songbook_shift`.
  int songbookShiftFromEvents(List<dynamic> rawNotes) {
    var hi = 0;
    for (final rawN in rawNotes) {
      if (rawN is Map) {
        if ((rawN['is_rest'] as bool? ?? false) ||
            (rawN['midi'] as num? ?? -1).toInt() < 0) {
          continue;
        }
        hi = math.max(hi, (rawN['midi'] as num).toInt());
      } else if (rawN is int) {
        if (rawN >= 0) {
          hi = math.max(hi, rawN);
        }
      }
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
  // 5. PROCEDURAL AUDIO SYNTHESIS (Karplus-Strong Plucked Acoustic String)
  // ===========================================================================

  @override
  void initVoice(
      Map<String, dynamic> voice, double freq, double mixRate, math.Random rng) {
    final safeFreq = math.max(20.0, freq);
    final period = math.max(8, (mixRate / safeFreq).round());
    final buf = Float32List(period);
    var prev = 0.0;
    const bright = 0.55;
    for (var i = 0; i < period; i++) {
      final r = rng.nextDouble() * 2.0 - 1.0;
      prev = bright * r + (1.0 - bright) * prev;
      buf[i] = prev;
    }
    voice['ks_buf'] = buf;
    voice['ks_idx'] = 0;
    voice['ks_len'] = period;
    voice['ks_decay'] = (0.9965 - (safeFreq / 45000.0)).clamp(0.980, 0.997);
  }

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    if (!voice.containsKey('ks_buf')) {
      initVoice(voice, (voice['freq'] as num? ?? 220.0).toDouble(),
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
  String getBasicsLessonTitle() => 'Open Strings & Pitch';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_guitar',
      'title': 'Guitar Lab: Fretboard & Chord Combos',
      'subtitle':
          'Learn the 6 strings, strum open chords, and practice real chord switches!',
      'color': UITheme.orange,
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'guitar_strings',
          'title': 'Meet the 6 Strings',
          'subtitle': 'Elephants And Donkeys Grow Big Ears (E-A-D-G-B-e).',
          'xp': 30,
          'gems': 12,
          'icon': '6ST',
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
          'subtitle': 'Master D, Am, E, and A chords by sight and ear!',
          'xp': 45,
          'gems': 20,
          'icon': 'G-D',
          'generator': 'guitar_chords_2',
        },
        {
          'id': 'guitar_chord_combos',
          'title': 'Guitar Chord Combinations',
          'subtitle':
              'Switch smoothly between Em–C–G–C, G–D–Em–C & C–G–Am–F!',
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
        return _genGuitarChords(const ['Em', 'C', 'G']);
      case 'guitar_chords_2':
        return _genGuitarChords(const ['D', 'Am', 'E', 'A']);
      case 'guitar_chord_combos':
        return _genChordCombos();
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

  Map<String, dynamic> _makeGuitarStringEx(int stringIdx, String prompt) {
    return {
      'type': 'guitar_string_find',
      'prompt': prompt,
      'hint':
          'Strings go from thickest on the left (E - A - D - G - B - e) to thinnest on the right!',
      'target_string': stringIdx,
      'target_fret': 0,
      'timbre': 'guitar',
    };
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
    return [
      _makeGuitarStringEx(0, 'Pluck String 6 — Low E (thickest string)!'),
      _makeGuitarStringEx(1, 'Pluck String 5 — A string!'),
      _makeGuitarStringEx(2, 'Pluck String 4 — D string!'),
      _makeGuitarStringEx(3, 'Pluck String 3 — G string!'),
      _makeGuitarStringEx(4, 'Pluck String 2 — B string!'),
      _makeGuitarStringEx(5, 'Pluck String 1 — High e (thinnest string)!'),
    ];
  }

  List<Map<String, dynamic>> _genGuitarChords(List<String> symbols) {
    final exs = <Map<String, dynamic>>[];
    for (var i = 0; i < symbols.length; i++) {
      exs.add(_makeGuitarChordEx(symbols[i], i < 2));
    }
    final quizSym = symbols[0];
    final choices = <String>[];
    for (final sym in symbols) {
      choices.add('${MusicTheory.guitarChords[sym]!['name']}');
    }
    if (choices.length < 3) {
      choices.add('D Major');
    }
    exs.add({
      'type': 'multiple_choice',
      'prompt':
          'Look at this Guitar Chord Diagram and hear it strummed! Which chord is it?',
      'hint': '${MusicTheory.guitarChords[quizSym]!['hint']}',
      'guitar_diagram': quizSym,
      'audio_guitar_chord': quizSym,
      'timbre': 'guitar',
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
        'instrument_id': MusicTheory.instrumentGuitar,
        'progression_id': pid,
        'prompt': 'Chord Combo: Play ${prog['name']} in order!',
        'hint': '${prog['tip_guitar']}',
        'chords': List<dynamic>.from(prog['chords'] as List),
        'bpm': 72,
        'timbre': 'guitar',
      });
    }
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
        'Spanish Flamenco Guitar Scale (E Phrygian Dominant: E – F – G# – A – B – C – D – E)!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
      _makeScalePlayEx(
        MusicTheory.getWorldScaleMidis('blues_scale',
            rootOverride: 40, includeDescending: false),
        'Guitar Blues Scale on Low E String (E – G – A – Bb Blue Note – B – D – E)!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
      _makeScalePlayEx(
        MusicTheory.getWorldScaleMidis('japanese_hirajoshi',
            rootOverride: 50, includeDescending: false),
        'Japanese Hirajoshi on Guitar (D string up the neck)!',
        'minor',
        startFret: 1,
        numFrets: 5,
      ),
    ];
  }
}
