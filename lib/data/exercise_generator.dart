// Generates structured interactive exercises across all 9 Mulingo instruments:
//   Piano, Guitar, Ukulele, Violin, Cello, Flute, Dizi, Trumpet, Singing
// Supported exercise types:
//   - "multiple_choice", "piano_find", "piano_chord_build", "guitar_string_find",
//     "guitar_chord_build", "rhythm_tap", "mic_pitch_match", "mic_melody_sing",
//     "bowed_play_along" (Violin/Cello teacher intonation + optional metronome!),
//     "chord_progression" (Piano/Guitar chord combinations trainer!),
//     "scale_play" (Major & Minor scales adapted to active instrument!),
//     "echo_play" (Call-and-Response "Play Back What You Hear" — see generateEchoPlayExercise),
//   + Smart Daily Review spaced-repetition sessions (generateSmartReview).
//
// Exercise maps use snake_case schema keys shared across all lesson screens and widgets.

import 'dart:math' as math;

import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../instruments/voice_module.dart';
import '../state/app_state.dart';
import 'composition_evaluator.dart';
import 'curriculum.dart';

typedef _Ex = Map<String, dynamic>;

class ExerciseGenerator {
  ExerciseGenerator._();

  // ===========================================================================
  // Internal helpers
  // ===========================================================================

  static String _fn(int m, {bool preferFlats = false}) =>
      MusicTheory.midiToFullName(m, preferFlats: preferFlats);
  static String _nn(int m, {bool preferFlats = false}) =>
      MusicTheory.midiToNoteName(m, preferFlats: preferFlats);
  static String _sol(int m) => MusicTheory.midiToSolfege(m);
  static String _solM(int m, [int? tonicMidi]) => tonicMidi != null
      ? MusicTheory.midiToMovableSolfege(m, tonicMidi)
      : MusicTheory.midiToSolfege(m);
  static int _clampi(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

  /// Simultaneous 3-note harmony chord ear quizzes use `'piano'` for monophonic
  /// and bowed instruments so learners hear clean polyphonic chords.
  static String _chordQuizTimbre(String timbre) {
    final tmod = InstrumentRegistry.getModuleByTimbre(timbre);
    if (tmod == null) return timbre;
    if (tmod.id == MusicTheory.instrumentPiano || tmod.isChordInstrument) {
      return timbre;
    }
    return 'piano';
  }

  /// Resolves the singer's home tonic MIDI: honors the personal calibrated
  /// vocal range (`comfortable_home`) from [AppState] when available (snapped
  /// cleanly to a white key), falling back to [vocalRangeId].
  static int _resolveVocalHome(String vocalRangeId, {int requiredUpwardSpan = 7}) {
    final pr = _appPersonalVocalRange();
    if (pr['calibrated'] == true) {
      final lo = _toInt(pr['low'], 60);
      final hi = _toInt(pr['high'], lo + 5);
      final prefHome = _toInt(pr['comfortable_home'], lo);
      return MusicTheory.resolveVocalExerciseRoot(
        lo,
        hi,
        comfortableHome: prefHome,
        requiredUpwardSpan: math.min(requiredUpwardSpan, math.max(0, hi - lo)),
      );
    }
    final vrange = MusicTheory.getVocalRange(vocalRangeId);
    return _toInt(vrange['home_midi'], 60);
  }

  /// Returns the calibrated vocal `[low, high]` bounds, or `null` when uncalibrated.
  static MidiRange? _calibratedVocalBounds() {
    final pr = _appPersonalVocalRange();
    if (pr['calibrated'] != true) return null;
    final lo = _toInt(pr['low'], 60);
    final hi = _toInt(pr['high'], lo + 5);
    return MidiRange(math.min(lo, hi), math.max(lo, hi));
  }

  static int _largestConsonantVoiceInterval(int maxSemi) {
    const ordered = <int>[12, 9, 8, 7, 5, 4, 3, 2, 1];
    for (final s in ordered) {
      if (s <= maxSemi) return s;
    }
    return 0;
  }

  /// Attaches `'tonic_midi'` to vocal exercises so Movable-Do pitch lanes and
  /// pitch meters agree with prompt solfège across every vocal range.
  static List<_Ex> _attachVocalTonic(List<_Ex> exs, int home) {
    for (final ex in exs) {
      ex.putIfAbsent('tonic_midi', () => home);
    }
    return exs;
  }

  static List<int> _scale(int root, String scaleId, bool desc, [int octaves = 1]) =>
      MusicTheory.getScaleMidis(root,
          scaleId: scaleId, includeDescending: desc, octaves: octaves);

  static List<int> _world(String sid, [int root = -1, bool desc = false]) =>
      MusicTheory.getWorldScaleMidis(sid,
          rootOverride: root, includeDescending: desc);

  /// Safe clamped sublist slice `[start, end)` that never throws on out-of-range bounds.
  static List<int> _slice(List<int> l, int start, [int? end]) {
    final e = math.min(end ?? l.length, l.length);
    final s = math.min(math.max(0, start), e);
    return l.sublist(s, e);
  }

  /// Capitalizes snake_case identifiers into Title Case ("treble" -> "Treble").
  static String _cap(String s) {
    if (s.isEmpty) return s;
    return s
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }

  static List<String> _rotate(List<String> choices, int shift) {
    final out = <String>[];
    for (var k = 0; k < choices.length; k++) {
      out.add(choices[(k + shift) % choices.length]);
    }
    return out;
  }

  static int _toInt(dynamic v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? double.tryParse(v.trim())?.toInt() ?? fallback;
    if (v is bool) return v ? 1 : 0;
    return fallback;
  }

  static double _toDouble(dynamic v, [double fallback = 0.0]) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  static bool _isValidInt(String s) => RegExp(r'^[+-]?\d+$').hasMatch(s.trim());

  static String _str(dynamic v) => v == null ? '' : v.toString();

  // --- AppState access (guarded so pure unit tests work without initialize()) ---

  static String _appVocalRangeId() {
    try {
      return AppState.instance.vocalRangeId;
    } catch (_) {
      return 'soprano';
    }
  }

  static Map<String, dynamic> _appPersonalVocalRange() {
    try {
      return AppState.instance.getPersonalVocalRange();
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  // ===========================================================================
  // PUBLIC API
  // ===========================================================================

  /// Generates the exercise queue for [lessonId] on [instrumentId].
  ///
  /// The lesson is resolved via `Curriculum.findLesson(lessonId, instrumentId)`;
  /// [generatorId] overrides the lesson's `generator` field. When the lesson
  /// cannot be found and no [generatorId] is given, [lessonId] itself is
  /// treated as the generator id. [rng] is accepted for API symmetry (lesson
  /// generators are deterministic).
  static List<Map<String, dynamic>> generateLesson(
    String lessonId, {
    String instrumentId = 'piano',
    String vocalRangeId = 'soprano',
    String? generatorId,
    math.Random? rng,
  }) {
    Map<String, dynamic> lesson = <String, dynamic>{};
    try {
      lesson = Map<String, dynamic>.from(Curriculum.findLesson(lessonId, instrumentId));
    } catch (_) {
      lesson = <String, dynamic>{};
    }
    final gen = generatorId ??
        (lesson.containsKey('generator') ? _str(lesson['generator']) : lessonId);
    lesson['generator'] = gen;
    return generateForLesson(lesson, instrumentId, vocalRangeId);
  }

  /// Generates the ordered exercise list for a curriculum [lesson] map on [instrumentId].
  static List<Map<String, dynamic>> generateForLesson(
    Map<String, dynamic> lesson,
    String instrumentId, [
    String vocalRangeId = 'soprano',
  ]) {
    final genId = _str(lesson['generator'] ?? 'basics_high_low');
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final isVoice = instrumentId == MusicTheory.instrumentVoice;
    final home = isVoice
        ? _resolveVocalHome(vocalRangeId)
        : _toInt(MusicTheory.getVocalRange(vocalRangeId)['home_midi'], 60);

    List<_Ex> finalize(List<_Ex> exs) =>
        isVoice ? _attachVocalTonic(exs, home) : exs;

    final genMod = InstrumentRegistry.findModuleForGenerator(genId);
    if (genMod != null) {
      final calBounds = isVoice ? _calibratedVocalBounds() : null;
      final modExs = genMod is VoiceModule
          ? genMod.generateLessonExercises(
              genId,
              home,
              lowMidi: calBounds?.min,
              highMidi: calBounds?.max,
            )
          : genMod.generateLessonExercises(genId, home);
      if (modExs.isNotEmpty) return finalize(modExs);
    }

    switch (genId) {
      case 'basics_high_low':
        return finalize(_genHighLow(timbre));
      case 'basics_notes':
        return finalize(_genBasicsNotes(instrumentId, timbre, home));
      case 'basics_first_octave':
        return finalize(_genBasicsFirstOctave(instrumentId, timbre, home));
      case 'basics_simple_melodies':
        return finalize(_genBasicsSimpleMelodies(instrumentId, timbre, home));
      case 'basics_pitch_match':
        return finalize(_genPitchMatchMix(instrumentId, timbre, home));
      case 'ear_echo_play':
        return finalize(_genEarEchoPlay(instrumentId, vocalRangeId));
      case 'world_east_asian':
        return finalize(_genWorldScaleLesson(
            ['chinese_gong', 'japanese_hirajoshi', 'japanese_yo'],
            instrumentId,
            timbre,
            home,
            vocalRangeId));
      case 'world_hijaz_raga':
        return finalize(_genWorldScaleLesson(
            ['indian_bhairav', 'arabic_hijaz', 'spanish_flamenco'],
            instrumentId,
            timbre,
            home,
            vocalRangeId));
      case 'world_blues_celtic':
        return finalize(_genWorldScaleLesson(
            ['blues_scale', 'celtic_dorian', 'indian_yaman'],
            instrumentId,
            timbre,
            home,
            vocalRangeId));
      case 'world_ear_explorer':
        return finalize(_genWorldEarQuiz());
      case 'scales_major_play':
        return finalize(_genScaleLesson('major', instrumentId, home));
      case 'scales_minor_play':
        return finalize(_genScaleLesson('minor', instrumentId, home));
      case 'staff_treble_spaces':
        return finalize(_genStaffNotes([65, 69, 72, 76], 'treble', timbre, {
          'title': 'Meet the Treble Spaces: F – A – C – E',
          'body':
              'The 4 spaces between the Treble staff lines spell F-A-C-E from bottom to top. Tap Listen to hear them climb!',
          'clef': 'treble',
          'midis': <int>[65, 69, 72, 76],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        }));
      case 'staff_treble_lines':
        return finalize(_genStaffNotes([64, 67, 71, 74, 77], 'treble', timbre, {
          'title': 'Meet the Treble Lines: E – G – B – D – F',
          'body':
              'The 5 Treble lines spell Every Good Boy Does Fine from bottom to top. Tap Listen to hear all 5 line notes!',
          'clef': 'treble',
          'midis': <int>[64, 67, 71, 74, 77],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        }));
      case 'staff_play_first_notes':
        return finalize(_genStaffPlayFirstNotes(instrumentId, timbre, home));
      case 'staff_bass_basics':
        return finalize(_genStaffNotes([43, 45, 47, 48, 50, 52, 55], 'bass', timbre, {
          'title': 'Meet the Bass Clef: Low Notes (G – B – D – F – A)',
          'body':
              'The two Bass Clef dots frame the F3 line! Bass lines are G-B-D-F-A (Good Boys Do Fine Always) and spaces are A-C-E-G.',
          'clef': 'bass',
          'midis': <int>[43, 47, 50, 53, 57],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        }));
      case 'staff_keys_accidentals':
        return finalize(_genStaffKeysAccidentals(instrumentId, timbre));
      case 'staff_ledger_lines':
        return finalize(_genStaffLedgerAndGrand(instrumentId, timbre, false));
      case 'multi_oct_range_explorer':
        return finalize(_genMultiOctRangeExplorer(instrumentId, timbre, home));
      case 'multi_oct_2oct_scales':
        return finalize(_genMultiOct2octScales(instrumentId, timbre, home));
      case 'multi_oct_ledger_grand':
        return finalize(_genStaffLedgerAndGrand(instrumentId, timbre, true));
      case 'multi_oct_wide_intervals':
        return finalize(_genWideIntervals(instrumentId, timbre));
      case 'pop_four_chord_formula':
        return finalize(_genPopFourChordFormula(instrumentId, timbre, home));
      case 'pop_grooves_strumming':
        return finalize(_genPopGroovesStrumming(instrumentId));
      case 'pop_color_chords':
        return finalize(_genPopColorChords(instrumentId, timbre, home));
      case 'pop_keys_and_capo':
        return finalize(_genPopKeysAndCapo(instrumentId, timbre));
      case 'rhythm_values':
        return finalize(_genRhythmValues());
      case 'rhythm_rests_ties':
        return finalize(_genRhythmRestsTies());
      case 'rhythm_tap_steady':
        return finalize(_genRhythmTaps(false));
      case 'rhythm_tap_groove':
        return finalize(_genRhythmTaps(true));
      case 'intervals_steps_skips':
        return finalize(_genIntervals([2, 3, 4], timbre));
      case 'intervals_fifths_octaves':
        return finalize(_genIntervals([5, 7, 12, 4], timbre));
      case 'scales_major_minor':
        return finalize(_genMajorMinor(timbre));
      case 'scales_chord_boss':
        return finalize(_genBoss(instrumentId, timbre, home));
      case 'theory_steps_accidentals':
        return finalize(_genTheorySteps(timbre));
      case 'theory_moods_major_minor':
        return finalize(_genTheoryMoods(timbre));
      case 'theory_tension_home':
        return finalize(_genTheoryTension(timbre));
      case 'theory_chords_harmony':
        return finalize(_genTheoryHarmony(timbre));
      case 'compose_happy_sad':
        return finalize(_genComposeHappySad());
      case 'compose_festive_spooky':
        return finalize(_genComposeFestiveSpooky());
      default:
        return finalize(_genHighLow(timbre));
    }
  }

  /// Daily Pitch Training queue. [mode] is "mixed" (default), "ear" or "mic".
  static List<Map<String, dynamic>> generateDailyPitch({
    String mode = 'mixed',
    String instrumentId = 'piano',
    String vocalRangeId = 'soprano',
    math.Random? rng,
  }) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final isBass = mod.defaultClef == 'bass';
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final home = isVoice
        ? _resolveVocalHome(vocalRangeId)
        : _toInt(MusicTheory.getVocalRange(vocalRangeId)['home_midi'], 60);
    final exs = <_Ex>[];

    if (mode == 'ear') {
      if (isVoice) {
        // Relative-ear contour, direction, interval & mood drills (no impossible
        // perfect-pitch single-note quiz without a staff!), strictly inside
        // calibrated vocal bounds when available.
        final cal = _calibratedVocalBounds();
        final vRoot = cal != null
            ? _resolveVocalHome(vocalRangeId, requiredUpwardSpan: math.min(12, cal.span))
            : home;
        final avail = cal != null ? math.max(0, cal.max - vRoot) : 12;
        final hiStep = math.min(7, avail);
        final topHi = math.min(9, avail);
        final lowDrop = math.min(2, math.max(0, topHi - 1));
        final iv3 = _largestConsonantVoiceInterval(math.min(4, avail));
        final iv5 = _largestConsonantVoiceInterval(math.min(7, avail));
        final ivBig = _largestConsonantVoiceInterval(math.min(12, avail));
        exs.add(_makeHighLowEx(vRoot, vRoot + hiStep, 'voice'));
        exs.add(_makeIntervalEx(vRoot, iv3, 'voice'));
        exs.add(_makeHighLowEx(vRoot + topHi, vRoot + lowDrop, 'voice'));
        exs.add(_makeIntervalEx(vRoot, iv5, 'voice'));
        exs.add(_makeMajorMinorEx(vRoot, 'major', 'piano'));
        exs.add(_makeIntervalEx(vRoot, ivBig, 'voice'));
        return _attachVocalTonic(exs, vRoot);
      }
      if (isBass) {
        exs.add(_makeHighLowEx(48, 55, timbre));
        exs.add(_makeEarNoteEx(52, [48, 50, 52, 55], timbre, 'bass'));
        exs.add(_makeIntervalEx(48, 7, timbre, clef: 'bass'));
        exs.add(_makeEarNoteEx(55, [50, 53, 55, 59], timbre, 'bass'));
        exs.add(_makeMajorMinorEx(48, 'major', timbre));
        exs.add(_makeIntervalEx(50, 4, timbre, clef: 'bass'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentDizi) {
        exs.add(_makeHighLowEx(74, 81, 'dizi'));
        exs.add(_makeEarNoteEx(78, [74, 76, 78, 81], 'dizi', 'treble'));
        exs.add(_makeIntervalEx(74, 7, 'dizi'));
        exs.add(_makeEarNoteEx(81, [74, 78, 81, 86], 'dizi', 'treble'));
        exs.add(_makeMajorMinorEx(74, 'major', 'dizi'));
        exs.add(_makeIntervalEx(74, 4, 'dizi'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentTrumpet) {
        exs.add(_makeHighLowEx(58, 65, 'trumpet'));
        exs.add(_makeEarNoteEx(62, [58, 60, 62, 65], 'trumpet', 'treble', true));
        exs.add(_makeIntervalEx(58, 7, 'trumpet', preferFlats: true));
        exs.add(_makeEarNoteEx(65, [58, 62, 65, 70], 'trumpet', 'treble', true));
        exs.add(_makeMajorMinorEx(58, 'major', 'trumpet'));
        exs.add(_makeIntervalEx(60, 4, 'trumpet', preferFlats: true));
        return exs;
      }
      exs.add(_makeHighLowEx(60, 67, timbre));
      exs.add(_makeEarNoteEx(64, [60, 62, 64, 67], timbre));
      exs.add(_makeIntervalEx(60, 7, timbre));
      exs.add(_makeEarNoteEx(67, [62, 65, 67, 71], timbre));
      exs.add(_makeMajorMinorEx(60, 'major', timbre));
      exs.add(_makeIntervalEx(62, 4, timbre));
      return exs;
    }

    if (mode == 'mic') {
      if (instrumentId == MusicTheory.instrumentViolin) {
        exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [62, 64, 66, 67],
            'Daily Violin Intonation: D – E – F# – G!', false, 72,
            keySignature: 'D'));
        exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73, 74],
            'A-String Intonation Check: A – B – C# – D!', true, 76,
            keySignature: 'D'));
        exs.add(_makeMicNoteEx(
            69, 'Tune your Violin A4 (440 Hz) right into the green zone!', 'violin'));
        exs.add(_makeMicNoteEx(62, 'Hold open D4 steady!', 'violin'));
        exs.add(_makeMicNoteEx(66, 'Nail High 2nd finger F#4 on D string!', 'violin'));
        exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [62, 66, 69, 74],
            'D Major Arpeggio Play-Along!', true, 76,
            keySignature: 'D',
            customHint: 'Connect D – F# – A – D cleanly across D and A strings!'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentCello) {
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [43, 45, 47, 48],
            'Daily Cello Intonation: G – A – B – C!', false, 68,
            keySignature: 'G'));
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54, 55],
            'D-String Intonation: D – E – F# – G!', true, 72,
            keySignature: 'G'));
        exs.add(_makeMicNoteEx(57, 'Tune Cello A3 right in the green zone!', 'cello'));
        exs.add(_makeMicNoteEx(50, 'Hold open D3 steady!', 'cello'));
        exs.add(_makeMicNoteEx(
            43, 'Resonant open G2 — check your pitch meter!', 'cello'));
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 52, 55, 60],
            'C Major Arpeggio Play-Along!', true, 72,
            keySignature: 'C',
            customHint: 'Sink warm bow weight cleanly across C3 – E3 – G3 – C4!'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentGuitar) {
        exs.add(_makeMicNoteEx(
            40, 'Tune & pluck open Low E (E2) clearly into your mic!', 'guitar'));
        exs.add(_makeMicNoteEx(
            45, 'Pluck open A (A2) and let the string ring cleanly!', 'guitar'));
        exs.add(_makeMicNoteEx(
            55, 'Pluck open G (G3) clearly into your mic!', 'guitar'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentGuitar, [48, 50, 52, 53, 55],
            'Daily Guitar Warm-Up: C3 – D3 – E3 – F3 – G3!', 'major',
            startFret: 1,
            numFrets: 4,
            customHint: 'Pluck each open-position note cleanly behind frets 0–3!'));
        exs.add(_makeChordProgressionEx(MusicTheory.instrumentGuitar, 'two_chord_jam'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentGuitar, [64, 62, 60, 59, 55],
            'Daily Guitar Melody: Walk smoothly down from High E4 to G3!', 'major',
            startFret: 1,
            numFrets: 4,
            customHint: 'Keep your fingertips curved right behind each fret wire!'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentUkulele) {
        exs.add(_makeMicNoteEx(
            67, 'Tune & pluck open G4 cleanly on your Ukulele!', 'ukulele'));
        exs.add(_makeMicNoteEx(
            60, 'Pluck open C4 clearly into your mic!', 'ukulele'));
        exs.add(_makeMicNoteEx(
            69, 'Pluck bright open A4 and let it ring!', 'ukulele'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 62, 64, 65, 67],
            'Daily Ukulele Warm-Up: C4 – D4 – E4 – F4 – G4!', 'major',
            startFret: 1,
            numFrets: 4,
            customHint: 'Press right behind frets 1–3 for bright island tone!'));
        exs.add(_makeChordProgressionEx(MusicTheory.instrumentUkulele, 'two_chord_jam'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 64, 67, 72],
            'Daily Ukulele Arpeggio: C4 – E4 – G4 – C5!', 'major',
            startFret: 1,
            numFrets: 4,
            customHint: 'Let each note of the C Major arpeggio ring cleanly!'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentFlute) {
        exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [71, 69, 67],
            'Daily Flute Tone Check: B4 – A4 – G4 with warm steady air!',
            keySignature: 'C'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [67, 69, 71, 72, 74],
            'Daily Flute Scale Climb: G4 – A4 – B4 – C5 – D5!',
            keySignature: 'G'));
        exs.add(_makeMicNoteEx(69, 'Hold Concert A4 (440 Hz) steady on Flute!', 'flute'));
        exs.add(_makeMicNoteEx(74, 'Focus your airstream and hold D5 clearly!', 'flute'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [62, 66, 69, 74],
            'Daily Flute D Major Arpeggio (D4 – F#4 – A4 – D5)!',
            keySignature: 'D',
            customHint: 'Adjust air speed smoothly as you leap up into D5!'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [74, 72, 71, 69, 67],
            'Daily Flute Cool-Down: Smooth walk down D5 -> G4!',
            keySignature: 'G'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentDizi) {
        exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [74, 76, 78, 79, 81],
            'Daily Dizi Warm-Up: D5 – E5 – F#5 – G5 – A5!',
            keySignature: 'D'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [69, 71, 73, 74],
            'Daily Dizi Low Seal: A4 (all 6 holes closed) -> B4 -> C#5 -> D5!',
            keySignature: 'D'));
        exs.add(_makeMicNoteEx(74, 'Hold shimmering Dizi tonic D5 (Jianpu 1) steady!', 'dizi'));
        exs.add(_makeMicNoteEx(81, 'Focus your breath cleanly on A5 (Jianpu 5)!', 'dizi'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [74, 76, 78, 81, 83, 86],
            'Daily Dizi Pentatonic Flow (D5 – E5 – F#5 – A5 – B5 – D6)!',
            keySignature: 'D',
            customHint: 'Keep your dimo buzzing brightly as you lift into overblow D6!'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [81, 78, 76, 74],
            'Daily Dizi Resolution: Walk smoothly home A5 -> D5!',
            keySignature: 'D'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentTrumpet) {
        exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 60, 62, 63, 65],
            'Daily Trumpet Warm-Up: Concert Bb3 – C4 – D4 – Eb4 – F4!',
            preferFlats: true,
            keySignature: 'Bb'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 65, 70, 65, 58],
            'Daily Trumpet Open-Valve Lip Slurs: Bb3 – F4 – Bb4 – F4 – Bb3!',
            preferFlats: true,
            keySignature: 'Bb',
            customHint: 'Keep all 3 valves OPEN (0) and change partials with air speed & lip corners!'));
        exs.add(_makeMicNoteEx(
            58, 'Center your Concert Bb3 (Written C4, Open 0)!', 'trumpet',
            preferFlats: true));
        exs.add(_makeMicNoteEx(
            65, 'Hold Concert F4 (Written G4, Open 0) with warm brass air!', 'trumpet',
            preferFlats: true));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 62, 65, 70],
            'Daily Trumpet Bb Major Arpeggio (Bb3 – D4 – F4 – Bb4)!',
            preferFlats: true,
            keySignature: 'Bb',
            customHint: 'Connect each brass arpeggio tone cleanly with steady breath!'));
        exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [65, 63, 62, 60, 58],
            'Daily Trumpet Cool-Down: F4 – Eb4 – D4 – C4 – Bb3!',
            preferFlats: true,
            keySignature: 'Bb'));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentPiano) {
        exs.add(_makeMicNoteEx(
            60, 'Play Middle C4 cleanly on your Piano (or tap Quiet Room)!', 'piano'));
        exs.add(_makeMicNoteEx(64, 'Play E4 steadily into your mic!', 'piano'));
        exs.add(_makeMicNoteEx(67, 'Play G4 clearly!', 'piano'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentPiano, [60, 62, 64, 65, 67],
            'Daily Piano 5-Finger Warm-Up: C4 – D4 – E4 – F4 – G4!', 'major',
            customHint: 'Keep curved, relaxed fingers 1–2–3–4–5 on the white keys!'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentPiano, [67, 65, 64, 62, 60],
            'Daily Piano Walk Home: G4 – F4 – E4 – D4 – C4!', 'major',
            customHint: 'Step evenly down with smooth finger control!'));
        exs.add(_makeScalePlayEx(MusicTheory.instrumentPiano, [60, 64, 67, 72],
            'Daily Piano Major Arpeggio: C4 – E4 – G4 – C5!', 'major',
            customHint: 'Flow smoothly across the bright C Major arpeggio up to C5!'));
        return exs;
      }
      if (!isVoice) {
        final cr = getComfortRange(instrumentId);
        final rootM = _clampi(mod.getScaleRootMidi('major'), cr.min, math.max(cr.min, cr.max - 7));
        final pf = mod.preferFlats;
        exs.add(_makeMicNoteEx(
            rootM, 'Warm up! Play ${_fn(rootM, preferFlats: pf)} cleanly!', timbre,
            preferFlats: pf));
        exs.add(_makeMicNoteEx(
            rootM + 4, 'Match ${_fn(rootM + 4, preferFlats: pf)} cleanly!', timbre,
            preferFlats: pf));
        exs.add(_makeMicNoteEx(
            rootM + 7, 'Climb up to ${_fn(rootM + 7, preferFlats: pf)}!', timbre,
            preferFlats: pf));
        exs.add(_makeScalePlayEx(instrumentId, [rootM, rootM + 2, rootM + 4],
            'Play a 3-note rising warm-up on ${mod.displayName}!', 'major',
            preferFlats: pf,
            customHint: 'Play each note cleanly in order!'));
        exs.add(_makeScalePlayEx(instrumentId, [rootM + 4, rootM + 2, rootM],
            'Walk smoothly back home on ${mod.displayName}!', 'major',
            preferFlats: pf,
            customHint: 'Step down evenly back to your starting note!'));
        exs.add(_makeScalePlayEx(instrumentId, [rootM, rootM + 4, rootM + 7],
            'Play a bright Major Triad arpeggio on ${mod.displayName}!', 'major',
            preferFlats: pf,
            customHint: 'Connect the 3 triad notes smoothly!'));
        return exs;
      }

      // Voice (Singing) mic warm-up with personal vocal range + Movable-Do
      final cal = _calibratedVocalBounds();
      final vRoot = cal != null
          ? _resolveVocalHome(vocalRangeId, requiredUpwardSpan: math.min(7, cal.span))
          : home;
      final int avail = cal != null ? math.max(0, cal.max - vRoot) : 12;
      final int n2 = vRoot + math.min(2, avail);
      final int n4 = vRoot + math.min(4, avail);
      final int n7 = vRoot + math.min(7, avail);
      exs.add(_makeMicNoteEx(vRoot,
          'Warm up! Sing ${_fn(vRoot)} (${_solM(vRoot, vRoot)})', 'voice',
          tonicMidi: vRoot));
      exs.add(_makeMicNoteEx(n4,
          'Match this bright note: ${_fn(n4)} (${_solM(n4, vRoot)})', 'voice',
          tonicMidi: vRoot));
      exs.add(_makeMicNoteEx(n7,
          'Climb up to ${_fn(n7)} (${_solM(n7, vRoot)})!', 'voice',
          tonicMidi: vRoot));
      exs.add(_makeMicMelodyEx([vRoot, n2, n4],
          'Sing Do – Re – Mi along the pitch lane!', 'voice',
          tonicMidi: vRoot));
      exs.add(_makeMicMelodyEx([n4, n2, vRoot],
          'Now glide back down: Mi – Re – Do!', 'voice',
          tonicMidi: vRoot));
      exs.add(_makeMicMelodyEx([vRoot, n4, n7],
          'Sing a bright Major Triad jump (${_solM(vRoot, vRoot)} – ${_solM(n4, vRoot)} – ${_solM(n7, vRoot)})!',
          'voice',
          tonicMidi: vRoot));
      return _attachVocalTonic(exs, vRoot);
    }

    // Mixed Daily Pitch Training — strictly instrument-native range & widgets!
    final voiceCal = isVoice ? _calibratedVocalBounds() : null;
    final voiceRoot = isVoice && voiceCal != null
        ? _resolveVocalHome(vocalRangeId, requiredUpwardSpan: math.min(7, voiceCal.span))
        : home;
    final int voiceAvail = isVoice && voiceCal != null ? math.max(0, voiceCal.max - voiceRoot) : 12;
    if (isBass) {
      exs.add(_makeHighLowEx(50, 45, timbre));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeHighLowEx(76, 71, 'dizi'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeHighLowEx(65, 58, 'trumpet'));
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeHighLowEx(62, 57, 'violin'));
    } else if (isVoice) {
      exs.add(_makeHighLowEx(voiceRoot + math.min(4, voiceAvail), voiceRoot, 'voice'));
    } else {
      exs.add(_makeHighLowEx(67, 62, timbre));
    }

    if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [62, 64, 66, 67],
          'Daily Violin Check: Play D – E – F# – G in tune!', false, 72,
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 50, 52, 53],
          'Daily Cello Check: Play C – D – E – F in tune!', false, 68,
          keySignature: 'C'));
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [67, 69, 71, 72],
          'Daily Flute Check: Play G4 – A4 – B4 – C5 with steady air!',
          keySignature: 'G'));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [74, 76, 78, 79],
          'Daily Dizi Check: Play D5 – E5 – F#5 – G5 clearly!',
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 60, 62, 63],
          'Daily Trumpet Check: Play Concert Bb3 – C4 – D4 – Eb4!',
          preferFlats: true,
          keySignature: 'Bb'));
    } else if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeScalePlayEx(MusicTheory.instrumentGuitar, [48, 50, 52, 53],
          'Daily Guitar Check: Play C3 – D3 – E3 – F3 in open position!', 'major',
          startFret: 1,
          numFrets: 4,
          customHint: 'Pluck each note cleanly behind frets 0–3!'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 62, 64, 65],
          'Daily Ukulele Check: Play C4 – D4 – E4 – F4!', 'major',
          startFret: 1,
          numFrets: 4,
          customHint: 'Press cleanly behind frets 0–3 on C & E strings!'));
    } else if (isVoice) {
      exs.add(_makeMicNoteEx(
          voiceRoot, 'Sing ${_fn(voiceRoot)} (${_solM(voiceRoot, voiceRoot)}) right into the green zone!', 'voice',
          tonicMidi: voiceRoot));
    } else {
      exs.add(_makeMicNoteEx(60, 'Daily Piano Check: Play Middle C4 into your mic!', timbre));
    }

    if (isBass) {
      exs.add(_makeIntervalEx(48, 7, timbre, clef: 'bass'));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeIntervalEx(74, 7, 'dizi'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeIntervalEx(58, 7, 'trumpet', preferFlats: true));
    } else if (isVoice) {
      exs.add(_makeIntervalEx(
          voiceRoot, _largestConsonantVoiceInterval(math.min(7, voiceAvail)), 'voice'));
    } else {
      exs.add(_makeIntervalEx(60, 7, timbre));
    }

    if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentGuitar, 'two_chord_jam'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentUkulele, 'two_chord_jam'));
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      exs.add(_makePianoFindEx(67, 'Listen closely & tap this note on the piano!', true));
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeMajorMinorEx(62, 'major', 'violin'));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeMajorMinorEx(50, 'major', 'cello'));
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [74, 72, 71, 69, 67],
          'Daily Flute Phrase: Step smoothly down D5 – C5 – B4 – A4 – G4!',
          keySignature: 'G'));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [74, 76, 78, 81, 74],
          'Daily Dizi Pentatonic Motif: D5 – E5 – F#5 – A5 – D5!',
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 62, 65, 70],
          'Daily Trumpet Fanfare: Concert Bb3 – D4 – F4 – Bb4!',
          preferFlats: true,
          keySignature: 'Bb'));
    } else if (isVoice) {
      exs.add(_makeMicMelodyEx(
          [voiceRoot, voiceRoot + math.min(2, voiceAvail), voiceRoot + math.min(4, voiceAvail)],
          'Vocal Pitch Lane: Sing Do – Re – Mi!',
          'voice',
          tonicMidi: voiceRoot));
    } else {
      exs.add(_makeMajorMinorEx(60, 'major', timbre));
    }

    exs.add(_makeMajorMinorEx(
        isBass ? 48 : (isVoice ? voiceRoot : (instrumentId == MusicTheory.instrumentTrumpet ? 60 : 65)),
        'minor',
        timbre));

    if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73, 74],
          'Final Daily Violin Check: Play A4 – B4 – C#5 – D5 cleanly in tune!', false, 74,
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54, 55],
          'Final Daily Cello Check: Play D3 – E3 – F#3 – G3 cleanly in tune!', false, 70,
          keySignature: 'G'));
    } else if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeMicNoteEx(55, 'Final Daily Pitch! Pluck open G3 steadily!', 'guitar'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeMicNoteEx(64, 'Final Daily Pitch! Pluck open E4 steadily!', 'ukulele'));
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, [67, 71, 74, 79],
          'Final Daily Flute Arpeggio: G4 – B4 – D5 – G5!',
          keySignature: 'G'));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, [74, 78, 81, 86],
          'Final Daily Dizi Arpeggio: D5 – F#5 – A5 – D6!',
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 65, 70],
          'Final Daily Trumpet Open Slur: Concert Bb3 – F4 – Bb4!',
          preferFlats: true,
          keySignature: 'Bb'));
    } else if (isVoice) {
      final int finalTarget = voiceRoot + math.min(4, voiceAvail);
      exs.add(_makeMicNoteEx(finalTarget,
          'Final Daily Pitch! Hold ${_fn(finalTarget)} (${_solM(finalTarget, voiceRoot)}) steady!', 'voice',
          tonicMidi: voiceRoot));
    } else {
      final cr = getComfortRange(instrumentId);
      final target = instrumentId == MusicTheory.instrumentPiano
          ? 64
          : _clampi(cr.min + (cr.max - cr.min) ~/ 2, cr.min, cr.max);
      exs.add(_makeMicNoteEx(target,
          'Final Daily Pitch! Play ${_fn(target, preferFlats: mod.preferFlats)} steadily!', timbre,
          preferFlats: mod.preferFlats));
    }
    return isVoice ? _attachVocalTonic(exs, voiceRoot) : exs;
  }

  /// 60-Second Sight-Reading Sprint & Weak-Notes Trainer queue.
  static List<Map<String, dynamic>> generateSightReadingSprint(
    String instrumentId, {
    List<dynamic> weakMidis = const [],
    int count = 12,
    math.Random? rng,
  }) {
    final targetCount = math.max(1, count);
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final isVoice = instrumentId == MusicTheory.instrumentVoice;
    final clef = mod.sprintClef;
    final sprintRange = isVoice
        ? getComfortRange(MusicTheory.instrumentVoice)
        : mod.sprintRange;
    final vocalHome = isVoice ? _resolveVocalHome(_appVocalRangeId()) : 60;
    final keySig = instrumentId == MusicTheory.instrumentDizi
        ? 'D'
        : (instrumentId == MusicTheory.instrumentTrumpet ? 'Bb' : 'C');
    final preferFlats = mod.preferFlats || keySig == 'Bb';
    final ksInfo = MusicTheory.getKeySignatureInfo(keySig);
    final ksAcc = (ksInfo['accidentals'] as Map?) ?? const {};

    final loM = math.min(sprintRange.min, sprintRange.max);
    final hiM = math.max(sprintRange.min, sprintRange.max);
    var pool = <int>[];
    for (var m = loM; m <= hiM; m++) {
      final pc = MusicTheory.posMod(m, 12);
      var inKey = false;
      for (var d = 0; d < 7; d++) {
        final letterD = MusicTheory.diatonicLetters[d];
        final sigAlt = _toInt(ksAcc[letterD], 0);
        if (MusicTheory.posMod(MusicTheory.diatonicNaturalPc[d] + sigAlt, 12) == pc) {
          inKey = true;
          break;
        }
      }
      if (inKey) pool.add(m);
    }
    if (pool.isEmpty) pool = [_clampi(loM, 36, 84)];

    // Sanitize weak_midis into unique playable integers
    final cleanWeak = <int>[];
    for (final rawW in weakMidis) {
      final wm = _toInt(rawW, -1);
      if (wm >= 24 && wm <= 108 && !cleanWeak.contains(wm)) cleanWeak.add(wm);
    }

    // Build a fast-paced queue biased toward weak_midis (~60% when available) with no consecutive duplicates
    final r = rng ?? math.Random();
    final selectedMidis = <int>[];
    final selectedWeakFlags = <bool>[];
    var weakCursor = 0;
    var poolCursor = r.nextInt(pool.length);
    var prevMidi = -1;

    for (var i = 0; i < targetCount; i++) {
      var useWeak = cleanWeak.isNotEmpty && (i % 5 != 1 && i % 5 != 3);
      var picked = pool[0];
      if (useWeak) {
        picked = cleanWeak[weakCursor % cleanWeak.length];
        weakCursor += 1;
        if (picked == prevMidi && cleanWeak.length > 1) {
          picked = cleanWeak[weakCursor % cleanWeak.length];
          weakCursor += 1;
        } else if (picked == prevMidi) {
          useWeak = false;
        }
      }
      if (!useWeak) {
        final stepSkip = 1 + r.nextInt(math.max(1, math.min(3, pool.length - 1)));
        poolCursor = (poolCursor + stepSkip) % pool.length;
        picked = pool[poolCursor];
        if (picked == prevMidi && pool.length > 1) {
          poolCursor = (poolCursor + 1) % pool.length;
          picked = pool[poolCursor];
        }
      }
      selectedMidis.add(picked);
      selectedWeakFlags.add(cleanWeak.contains(picked));
      prevMidi = picked;
    }

    final choicePool = keySig == 'Bb'
        ? const ['Bb', 'C', 'D', 'Eb', 'F', 'G', 'A']
        : (keySig == 'D'
            ? const ['D', 'E', 'F#', 'G', 'A', 'B', 'C#']
            : const ['C', 'D', 'E', 'F', 'G', 'A', 'B']);
    final clefTitle = clef == 'grand' ? 'Grand' : _cap(clef);
    final out = <_Ex>[];

    for (var i = 0; i < selectedMidis.length; i++) {
      final m = selectedMidis[i];
      final correctName = _nn(m, preferFlats: preferFlats);
      final choices = <String>[correctName];
      for (final c in choicePool) {
        if (c != correctName && choices.length < 4) choices.add(c);
      }
      final shift = (i + m) % choices.length;
      final rotated = _rotate(choices, shift);
      final solfege = isVoice
          ? _solM(m, vocalHome)
          : (keySig == 'Bb' ? _solM(m, 58) : _sol(m));
      final card = <String, dynamic>{
        'type': 'sight_read_note',
        'prompt': isVoice
            ? 'Pitch Sprint: Sing this note clearly into your mic!'
            : 'Sight-Read Sprint: Name or play this $clefTitle Staff note!',
        'hint': isVoice
            ? 'Hear your home pitch, then lock your voice dot onto the glowing target bar!'
            : "Read the note's line or space position in classic black ink!",
        'target_midi': m,
        'note_name': correctName,
        'full_name': _fn(m, preferFlats: preferFlats),
        'solfege': solfege,
        'clef': clef,
        'staff_clef': clef,
        'staff_midis': <int>[m],
        'key_signature': keySig,
        'prefer_flats': preferFlats,
        'force_black_ink': true,
        'is_weak_review': selectedWeakFlags[i],
        'instrument_id': instrumentId,
        'timbre': timbre,
        'audio_note': m,
        'choices': rotated,
        'correct_index': rotated.indexOf(correctName),
      };
      if (isVoice) card['tonic_midi'] = vocalHome;
      out.add(card);
    }
    return out;
  }

  // ===========================================================================
  // Lesson Generators
  // ===========================================================================

  static List<_Ex> _genHighLow(String timbre) {
    return [
      _makeHighLowEx(60, 69, timbre),
      _makeHighLowEx(71, 60, timbre),
      _makeHighLowEx(58, 65, timbre),
      _makeHighLowEx(67, 62, timbre),
      _makeHighLowEx(60, 72, timbre),
    ];
  }

  static List<int> _basicsPoolFor(InstrumentModule mod, int home) {
    var pool = List<int>.from(mod.getBasicsNotesPool(home));
    if (pool.length < 4) {
      final sr = mod.sprintRange;
      final baseM = _clampi(sr.min, 36, 72);
      pool = [baseM, baseM + 2, baseM + 4, baseM + 5, baseM + 7];
    }
    return pool;
  }

  static _Ex _makeUkuleleStringEx(int stringIdx, String prompt) {
    return <String, dynamic>{
      'type': 'ukulele_string_find',
      'prompt': prompt,
      'hint': 'From left to right: G – C – E – A (Good Cats Eat Apples)! Tap above the nut to pluck open.',
      'target_string': stringIdx,
      'target_fret': 0,
      'audio_note': MusicTheory.ukuleleOpenMidi[stringIdx],
      'timbre': 'ukulele',
    };
  }

  static List<_Ex> _genBasicsNotes(String instrumentId, String timbre, int home) {
    if (instrumentId == MusicTheory.instrumentGuitar) {
      final guitarTeach = <String, dynamic>{
        'title': 'Meet the 6 Guitar Open Strings (E–A–D–G–B–e)',
        'body':
            'Left to right: E – A – D – G – B – e ("Elephants And Donkeys Grow Big Ears"). Tap above the nut to pluck!',
        'clef': 'treble',
        'midis': <int>[40, 45, 50, 55, 59, 64],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'guitar',
      };
      final g0 = _makeGuitarStringEx(0, 'Tap the thickest string: Low E (String 6)!');
      g0['teach_card'] = guitarTeach;
      return [
        g0,
        _makeGuitarStringEx(1, 'Now pluck the open A string (String 5)!'),
        _makeGuitarStringEx(2, 'Pluck the warm open D string (String 4)!'),
        _makeGuitarStringEx(3, 'Pluck the open G string (String 3)!'),
        _makeGuitarStringEx(4, 'Pluck the bright open B string (String 2)!'),
        _makeGuitarStringEx(5, 'Tap the thinnest, highest string: High e (String 1)!'),
      ];
    }
    if (instrumentId == MusicTheory.instrumentViolin) {
      final violinTeach = <String, dynamic>{
        'title': 'Violin Open Strings (G – D – A – E)',
        'body':
            'Your 4 open strings climb G3–D4–A4–E5 ("Good Dogs Always Eat"). Bow straight with zero left-hand fingers!',
        'clef': 'treble',
        'midis': <int>[55, 62, 69, 76],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'violin',
      };
      final v0 = _makeBowedEx(
        MusicTheory.instrumentViolin,
        [62, 69],
        'Your First 2 Open Strings: Warm D4 and bright A4!',
        false,
        64,
        keySignature: 'C',
        customHint:
            'Zero left-hand fingers needed! Draw a calm bow on Open D4, then lower your elbow slightly for Open A4.',
      );
      v0['teach_card'] = violinTeach;
      return [
        v0,
        _makeBowedEx(
          MusicTheory.instrumentViolin,
          [55, 62, 69, 76],
          'Meet All 4 Open Strings: Climb G3 – D4 – A4 – E5!',
          false,
          66,
          keySignature: 'C',
          customHint: 'Open strings only! Float your bow arm smoothly from low G3 up to sparkling E5.',
        ),
        _makeBowedEx(
          MusicTheory.instrumentViolin,
          [76, 69, 62, 55],
          'Walk Down All 4 Open Strings: E5 – A4 – D4 – G3!',
          false,
          66,
          keySignature: 'C',
          customHint: 'Lift your bow arm gently as you cross from bright E5 back down to warm low G3.',
        ),
        _makeBowedEx(
          MusicTheory.instrumentViolin,
          [62, 69, 76, 69, 62],
          'Open-String Wave: D4 – A4 – E5 – A4 – D4!',
          false,
          68,
          keySignature: 'C',
          customHint: 'Listen for ringing open-string resonance inside the green zone on every bow stroke!',
        ),
      ];
    }
    if (instrumentId == MusicTheory.instrumentCello) {
      final celloTeach = <String, dynamic>{
        'title': 'Cello Open Strings (C – G – D – A)',
        'body':
            'In Bass Clef, your 4 open strings climb C2–G2–D3–A3 ("Cats Go Down Alleys"). Sink relaxed arm weight with zero fingers!',
        'clef': 'bass',
        'midis': <int>[36, 43, 50, 57],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'cello',
      };
      final c0 = _makeBowedEx(
        MusicTheory.instrumentCello,
        [50, 57],
        'Your First 2 Open Strings: Warm D3 and singing A3!',
        false,
        62,
        keySignature: 'C',
        customHint:
            'Zero left-hand fingers needed! Draw a straight parallel bow across Open D3 and Open A3.',
      );
      c0['teach_card'] = celloTeach;
      return [
        c0,
        _makeBowedEx(
          MusicTheory.instrumentCello,
          [36, 43, 50, 57],
          'Meet All 4 Open Strings: Climb C2 – G2 – D3 – A3!',
          false,
          64,
          keySignature: 'C',
          customHint: 'Open strings only! Sink warm arm weight into deep C2 and G2, then lighten for D3 and A3.',
        ),
        _makeBowedEx(
          MusicTheory.instrumentCello,
          [57, 50, 43, 36],
          'Walk Down All 4 Open Strings: A3 – D3 – G2 – C2!',
          false,
          64,
          keySignature: 'C',
          customHint: 'Keep your bow straight between bridge and fingerboard all the way home to deep C2.',
        ),
        _makeBowedEx(
          MusicTheory.instrumentCello,
          [43, 50, 57, 50, 43],
          'Open-String Wave: G2 – D3 – A3 – D3 – G2!',
          false,
          66,
          keySignature: 'C',
          customHint: 'Let each open string ring full and steady right in the green zone!',
        ),
      ];
    }
    if (instrumentId == MusicTheory.instrumentUkulele) {
      final ukeTeach = <String, dynamic>{
        'title': 'Ukulele Open Strings (G – C – E – A)',
        'body':
            'Left to right: G4 – C4 – E4 – A4 ("Good Cats Eat Apples")! Tap above the cream nut to pluck each open string.',
        'clef': 'treble',
        'midis': <int>[67, 60, 64, 69],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'ukulele',
      };
      final u0 = _makeUkuleleStringEx(0, 'Pluck your top open G string (String 4 — left side)!');
      u0['teach_card'] = ukeTeach;
      return [
        u0,
        _makeUkuleleStringEx(1, 'Pluck the warm, lowest open C string (String 3)!'),
        _makeUkuleleStringEx(2, 'Pluck the open E string (String 2)!'),
        _makeUkuleleStringEx(3, 'Pluck the bright, highest open A string (String 1 — right side)!'),
      ];
    }
    if (instrumentId == MusicTheory.instrumentFlute) {
      final fluteTeach = <String, dynamic>{
        'title': 'First 3 Flute Notes: B4 – A4 – G4',
        'body':
            'Left hand only (+ Eb pinky)! B4 = T+L1, A4 = T+L1+L2, G4 = T+L1+L2+L3. Blow calm, warm air across the lip plate!',
        'clef': 'treble',
        'midis': <int>[71, 69, 67],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'flute',
      };
      final f0 = _makeWindBrassEx(
        MusicTheory.instrumentFlute,
        [71, 69, 67],
        'First 3 Left-Hand Notes: Step smoothly down B4 – A4 – G4!',
        keySignature: 'C',
        customHint: 'Add one left-hand finger at a time: B4 (T+L1) -> A4 (T+L1+L2) -> G4 (T+L1+L2+L3)!',
      );
      f0['teach_card'] = fluteTeach;
      return [
        f0,
        _makeWindBrassEx(
          MusicTheory.instrumentFlute,
          [67, 69, 71],
          'Lift One Finger at a Time: Climb G4 – A4 – B4!',
          keySignature: 'C',
          customHint: 'Keep your breath steady as you lift L3 (A4) and L2 (B4)!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentFlute,
          [71, 69, 67, 71, 69, 67],
          'First Flute Mini-Tune: Hot Cross Buns (B4 – A4 – G4)!',
          keySignature: 'C',
          customHint: 'Start each B, A, and G cleanly with a gentle "too" tongue tap!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentFlute,
          [71, 69, 67, 69, 71, 71, 71],
          'Left-Hand Finale: Mary Had a Little Lamb (B4 – A4 – G4)!',
          keySignature: 'C',
          customHint: 'Relax your shoulders and keep your left-hand finger pads centered over L1–L3!',
        ),
      ];
    }
    if (instrumentId == MusicTheory.instrumentDizi) {
      final diziTeach = <String, dynamic>{
        'title': 'First 3 Dizi Notes: D5 – E5 – F#5',
        'body':
            'Top 3 holes only! Cover Holes 1–3 for D5 (Do), lift Hole 3 for E5 (Re), and lift Hole 2 for F#5 (Mi) with gentle air.',
        'clef': 'treble',
        'midis': <int>[74, 76, 78],
        'key_signature': 'D',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'dizi',
      };
      final d0 = _makeWindBrassEx(
        MusicTheory.instrumentDizi,
        [74, 76, 78],
        'First 3 Dizi Notes: Climb Do–Re–Mi (D5 – E5 – F#5) with your top 3 holes!',
        keySignature: 'D',
        customHint: 'Seal Holes 1–2–3 for D5, lift Hole 3 for E5, and lift Hole 2 for F#5 with gentle breath!',
      );
      d0['teach_card'] = diziTeach;
      return [
        d0,
        _makeWindBrassEx(
          MusicTheory.instrumentDizi,
          [78, 76, 74],
          'Step Back Home: Descend Mi–Re–Do (F#5 – E5 – D5)!',
          keySignature: 'D',
          customHint: 'Cover each bamboo hole with a flat, relaxed finger pad so no air leaks out!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentDizi,
          [78, 76, 74, 78, 76, 74],
          'First Bamboo Tune: Hot Cross Buns (F#5 – E5 – D5)!',
          keySignature: 'D',
          customHint: 'Let your dimo hum warmly through Mi – Re – Do, Mi – Re – Do!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentDizi,
          [74, 76, 78, 76, 74],
          'Bamboo Breathing Wave: D5 – E5 – F#5 – E5 – D5!',
          keySignature: 'D',
          customHint: 'Connect all 5 notes smoothly on one calm, supported stream of warm air!',
        ),
      ];
    }
    if (instrumentId == MusicTheory.instrumentTrumpet) {
      final trumpetTeach = <String, dynamic>{
        'title': 'First 4 Trumpet Notes: Bb3–C4–D4–F4',
        'body':
            'Bb3 & F4 are OPEN (0 valves) — use faster air for F4! Press Valves 1–3 for C4 and Valves 1–2 for D4.',
        'clef': 'treble',
        'midis': <int>[58, 60, 62, 65],
        'key_signature': 'Bb',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'trumpet',
      };
      final t0 = _makeWindBrassEx(
        MusicTheory.instrumentTrumpet,
        [58, 65],
        'Two Open-Valve Notes: Buzz Concert Bb3 (0) up to Concert F4 (0)!',
        interactiveValves: false,
        preferFlats: true,
        keySignature: 'Bb',
        customHint: 'Zero valves needed! Keep lips relaxed on Bb3, then firm your corners slightly for F4.',
      );
      t0['teach_card'] = trumpetTeach;
      return [
        t0,
        _makeWindBrassEx(
          MusicTheory.instrumentTrumpet,
          [58, 60, 62],
          'First Simple Valves: Climb Bb3 (0) -> C4 (1–3) -> D4 (1–2)!',
          interactiveValves: true,
          preferFlats: true,
          keySignature: 'Bb',
          customHint: 'Open (0) for Bb3, Valves 1–3 for C4, and Valves 1–2 for D4!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentTrumpet,
          [62, 60, 58, 62, 60, 58],
          'First Brass Tune: Hot Cross Buns (D4 – C4 – Bb3)!',
          interactiveValves: true,
          preferFlats: true,
          keySignature: 'Bb',
          customHint: 'Valves 1–2 -> 1–3 -> Open (0) with a crisp "too" tongue start on each note!',
        ),
        _makeWindBrassEx(
          MusicTheory.instrumentTrumpet,
          [58, 60, 62, 65, 62, 60, 58],
          'Beginner Brass Wave: Bb3 – C4 – D4 – F4 – D4 – C4 – Bb3!',
          interactiveValves: true,
          preferFlats: true,
          keySignature: 'Bb',
          customHint: 'Keep steady warm air from Open Bb3 up to Open F4 and back home!',
        ),
      ];
    }
    if (instrumentId == MusicTheory.instrumentVoice) {
      final cal = _calibratedVocalBounds();
      final root = cal != null
          ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(4, cal.span))
          : home;
      final int avail = cal != null ? math.max(0, cal.max - root) : 12;
      final int n0 = root;
      final int n1 = root + math.min(2, avail);
      final int n2 = root + math.min(4, avail);
      final voiceTeach = <String, dynamic>{
        'title': 'Breath, Posture & First Notes',
        'body':
            'Stand tall, drop your shoulders, and take a calm belly breath! Sing smoothly into the green pitch zone.',
        'midis': <int>[n0, n1, n2],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'voice',
      };
      final v0 = _makeMicNoteEx(n0,
          "Sing 'Do' (${_fn(n0)}) — watch the Pitch Meter turn green!", 'voice',
          tonicMidi: root);
      v0['teach_card'] = voiceTeach;
      return [
        v0,
        _makeMicNoteEx(n1, "Now step up and sing 'Re' (${_fn(n1)})!", 'voice',
            tonicMidi: root),
        _makeMicNoteEx(n2, "Sing bright 'Mi' (${_fn(n2)}) — hold it steady!", 'voice',
            tonicMidi: root),
        _makeMicMelodyEx(
            [n0, n1, n2], 'Put them together: Sing Do – Re – Mi!', 'voice',
            tonicMidi: root),
      ];
    }
    if (instrumentId == MusicTheory.instrumentPiano) {
      final pianoTeach = <String, dynamic>{
        'title': 'Meet C – D – E – F – G on Piano',
        'body':
            'Middle C sits left of the 2 black keys, D sits between them, and F sits left of the 3 black keys!',
        'clef': 'treble',
        'midis': <int>[60, 62, 64, 65, 67],
        'key_signature': 'C',
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': 'piano',
      };
      final p0 = _makePianoFindEx(60, 'Find Middle C (Red Do) on the piano!', false);
      p0['teach_card'] = pianoTeach;
      return [
        p0,
        _makePianoFindEx(62, 'Find D (Orange Re) — right between the 2 black keys!', false),
        _makePianoFindEx(64, 'Find E (Yellow Mi) on the keyboard!', false),
        _makePianoFindEx(65, 'Find F (Green Fa) — right before the group of 3 black keys!', false),
        _makePianoFindEx(67, 'Find G (Blue Sol) on the piano!', false),
      ];
    }

    final mod = InstrumentRegistry.getModule(instrumentId);

    // Custom registered InstrumentModule fallback
    final dname = mod.displayName;
    final pool = _basicsPoolFor(mod, home);
    final clef = mod.defaultClef;
    final pf = mod.preferFlats;
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return [
        _makeMicNoteEx(
            pool[0], '$dname: Hold ${_fn(pool[0], preferFlats: pf)} (${_solM(pool[0], pool[0])}) steady!', timbre,
            tonicMidi: pool[0], preferFlats: pf),
        _makeMicNoteEx(
            pool[1], '$dname: Step up to ${_fn(pool[1], preferFlats: pf)} (${_solM(pool[1], pool[0])})!', timbre,
            tonicMidi: pool[0], preferFlats: pf),
        _makeMicNoteEx(
            pool[2], '$dname: Match ${_fn(pool[2], preferFlats: pf)} (${_solM(pool[2], pool[0])})!', timbre,
            tonicMidi: pool[0], preferFlats: pf),
        _makeMicMelodyEx(
            [pool[0], pool[1], pool[2]], '$dname: Play Do – Re – Mi in order!', timbre,
            tonicMidi: pool[0]),
      ];
    }
    return [
      _makeMicNoteEx(
          pool[0], '$dname Basics: Hear & match ${_fn(pool[0], preferFlats: pf)}!', timbre,
          preferFlats: pf),
      _makeMicNoteEx(
          pool[1], '$dname Basics: Play ${_fn(pool[1], preferFlats: pf)} cleanly!', timbre,
          preferFlats: pf),
      _makeMicNoteEx(
          pool[2], '$dname Basics: Match ${_fn(pool[2], preferFlats: pf)}!', timbre,
          preferFlats: pf),
      _makeEarNoteEx(pool[math.min(3, pool.length - 1)],
          _slice(pool, 0, math.min(4, pool.length)), timbre, clef, pf),
    ];
  }

  static int _getFirstOctaveRoot(String instrumentId, int home) {
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        return 60; // C4 - C5
      case MusicTheory.instrumentGuitar:
        return 48; // C3 - C4 (open position frets 0-3)
      case MusicTheory.instrumentUkulele:
        return 60; // C4 - C5 (open position frets 0-3)
      case MusicTheory.instrumentViolin:
        return 62; // D4 - D5 (D & A strings 1st position)
      case MusicTheory.instrumentCello:
        return 48; // C3 - C4 (1st position)
      case MusicTheory.instrumentFlute:
        return 67; // G4 - G5 (comfortable starter register)
      case MusicTheory.instrumentDizi:
        return 74; // D5 - D6 (D-key Dizi home octave)
      case MusicTheory.instrumentTrumpet:
        return 58; // Concert Bb3 - Bb4 (written C4 - C5)
      case MusicTheory.instrumentVoice:
        return home;
      default:
        return InstrumentRegistry.getModule(instrumentId)
            .getScaleRootMidi('major', twoOctave: false);
    }
  }

  static _Ex _makeInstrumentPhraseEx(
    String instrumentId,
    List<int> notes,
    String prompt,
    String timbre, [
    int bpm = 72,
    String? customHint,
    bool? preferFlats,
    String? keySignature,
    int? tonicMidi,
  ]) {
    if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      return _makeBowedEx(instrumentId, notes, prompt, false, bpm,
          customHint: customHint,
          preferFlats: preferFlats,
          keySignature: keySignature);
    }
    if (instrumentId == MusicTheory.instrumentFlute ||
        instrumentId == MusicTheory.instrumentDizi ||
        instrumentId == MusicTheory.instrumentTrumpet) {
      return _makeWindBrassEx(instrumentId, notes, prompt,
          customHint: customHint,
          preferFlats: preferFlats,
          keySignature: keySignature);
    }
    if (instrumentId == MusicTheory.instrumentVoice) {
      return _makeMicMelodyEx(notes, prompt, 'voice', tonicMidi: tonicMidi);
    }
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return _makeMicMelodyEx(notes, prompt, timbre, tonicMidi: tonicMidi);
    }
    return _makeScalePlayEx(instrumentId, notes, prompt, 'major',
        customHint: customHint,
        preferFlats: preferFlats,
        keySignature: keySignature);
  }

  // Unit 1 Lesson 2: Hands-on First Octave Mastery (step-by-step lower 5 -> upper 4 -> full octave up & down!)
  static List<_Ex> _genBasicsFirstOctave(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final dname = mod.displayName;
    final pf = mod.preferFlats;
    final cal = instrumentId == MusicTheory.instrumentVoice ? _calibratedVocalBounds() : null;
    final root = cal != null
        ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(12, cal.span))
        : _getFirstOctaveRoot(instrumentId, home);
    final keySig = _echoKeyForRoot(root);
    final rawAsc = _scale(root, 'major', false);
    final asc = cal != null
        ? [for (final m in rawAsc) if (m >= cal.min && m <= cal.max) m]
        : rawAsc;
    if (asc.length < 8 && cal != null) {
      final safeAsc = asc.length >= 2 ? asc : [cal.min, cal.max];
      final upDown = [...safeAsc, ...safeAsc.reversed.skip(1)];
      final split = math.max(2, (safeAsc.length + 1) ~/ 2);
      final part1 = _slice(safeAsc, 0, split);
      final part2 = _slice(safeAsc, math.max(0, split - 1), safeAsc.length);
      final rLo = _fn(safeAsc.first, preferFlats: pf);
      final rMid = _fn(part1.last, preferFlats: pf);
      final rHi = _fn(safeAsc.last, preferFlats: pf);
      const rangeHint = 'Step smoothly one note at a time across your comfortable vocal range!';
      return [
        _makeInstrumentPhraseEx(instrumentId, part1,
            '$dname Comfort Range (Part 1): Climb from $rLo to $rMid!',
            timbre, 68, rangeHint, pf, keySig, root),
        _makeInstrumentPhraseEx(instrumentId, part2,
            '$dname Comfort Range (Part 2): Climb from $rMid up to $rHi!',
            timbre, 68, rangeHint, pf, keySig, root),
        _makeInstrumentPhraseEx(instrumentId, safeAsc,
            '$dname Full Comfort Scale: Sing all ${safeAsc.length} notes from $rLo to $rHi!',
            timbre, 72, rangeHint, pf, keySig, root),
        _makeInstrumentPhraseEx(instrumentId, upDown,
            '$dname Comfort Range Mastery: Climb Up to $rHi and Walk Back Home to $rLo!',
            timbre, 74, rangeHint, pf, keySig, root),
      ];
    }
    final upDown = _scale(root, 'major', true);
    final lowerFive = _slice(asc, 0, 5);
    final upperFour = _slice(asc, 4, 8);
    final rLo = _fn(asc[0], preferFlats: pf);
    final rMid = _fn(asc[4], preferFlats: pf);
    final rHi = _fn(asc[7], preferFlats: pf);
    final verb = instrumentId == MusicTheory.instrumentVoice ? 'Sing' : 'Play';
    const octHint = 'Step smoothly one note at a time across your first octave!';
    final tonic = instrumentId == MusicTheory.instrumentVoice ? root : home;
    return [
      _makeInstrumentPhraseEx(instrumentId, lowerFive,
          '$dname First Octave (Part 1): Climb the first 5 notes ($rLo -> $rMid)!',
          timbre, 68, octHint, pf, keySig, tonic),
      _makeInstrumentPhraseEx(instrumentId, upperFour,
          '$dname First Octave (Part 2): Climb from $rMid up to high $rHi!',
          timbre, 68, octHint, pf, keySig, tonic),
      _makeInstrumentPhraseEx(instrumentId, asc,
          '$dname Full First Octave: $verb all 8 notes from $rLo to $rHi!',
          timbre, 72, octHint, pf, keySig, tonic),
      _makeInstrumentPhraseEx(instrumentId, upDown,
          '$dname First Octave Mastery: Climb Up to $rHi and Walk Back Home to $rLo!',
          timbre, 74, octHint, pf, keySig, tonic),
    ];
  }

  // Unit 1 Lesson 3: Play Simple Beginner Melodies right inside the instrument's first octave!
  static List<_Ex> _genBasicsSimpleMelodies(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final dname = mod.displayName;
    final pf = mod.preferFlats;
    final cal = instrumentId == MusicTheory.instrumentVoice ? _calibratedVocalBounds() : null;
    final root = cal != null
        ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(9, cal.span))
        : _getFirstOctaveRoot(instrumentId, home);
    final keySig = _echoKeyForRoot(root);
    final rawSc = _scale(root, 'major', false);
    final sc = cal != null
        ? [for (final m in rawSc) if (m >= cal.min && m <= cal.max) m]
        : rawSc;
    int deg(int idx) => sc[idx.clamp(0, sc.length - 1)];
    final tonic = instrumentId == MusicTheory.instrumentVoice ? root : home;
    // Scale degrees: 0=Do, 1=Re, 2=Mi, 3=Fa, 4=Sol, 5=La, 6=Ti, 7=High Do
    final hotCross = [deg(2), deg(1), deg(0), deg(2), deg(1), deg(0)];
    final maryLamb = [deg(2), deg(1), deg(0), deg(1), deg(2), deg(2), deg(2)];
    final hasLa = sc.length > 5;
    final twinkle = hasLa
        ? [deg(0), deg(0), deg(4), deg(4), deg(5), deg(5), deg(4)]
        : [deg(3), deg(3), deg(2), deg(2), deg(1), deg(1), deg(0)];
    final twinkleHint = hasLa
        ? 'Feel the bright Perfect 5th leap from Do up to Sol, then step up to La and back!'
        : 'Walk smoothly down the classic Twinkle answer phrase: Fa – Fa – Mi – Mi – Re – Re – Do!';
    final odeJoy = [deg(2), deg(2), deg(3), deg(4), deg(4), deg(3), deg(2), deg(1), deg(0)];
    return [
      _makeInstrumentPhraseEx(
          instrumentId,
          hotCross,
          '$dname Simple Melody 1: Hot Cross Buns (Mi – Re – Do)!',
          timbre,
          72,
          'Listen to the classic 3-note contour (Mi – Re – Do) and play each note smoothly!',
          pf,
          keySig,
          tonic),
      _makeInstrumentPhraseEx(
          instrumentId,
          maryLamb,
          '$dname Simple Melody 2: Mary Had a Little Lamb!',
          timbre,
          74,
          'Follow the gentle stepwise melody — repeat Mi three times cleanly at the end!',
          pf,
          keySig,
          tonic),
      _makeInstrumentPhraseEx(
          instrumentId,
          twinkle,
          '$dname Simple Melody 3: Twinkle, Twinkle, Little Star!',
          timbre,
          74,
          twinkleHint,
          pf,
          keySig,
          tonic),
      _makeInstrumentPhraseEx(
          instrumentId,
          odeJoy,
          '$dname Simple Melody 4: Ode to Joy (${cal != null && sc.length < 8 ? 'Comfort-Range' : 'First-Octave'} Finale)!',
          timbre,
          76,
          'Step smoothly up from Mi to Sol and walk evenly all the way home to Do!',
          pf,
          keySig,
          tonic),
    ];
  }

  static List<_Ex> _genPitchMatchMix(String instrumentId, String timbre, int home) {
    if (instrumentId == MusicTheory.instrumentViolin) {
      return [
        _makeBowedEx(MusicTheory.instrumentViolin, [62, 64, 66],
            'Play D – E – F# in tune (watch the teacher pitch meter!)', false, 72),
        _makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73],
            'Play A – B – C# on the A string!', false, 72),
        _makeEarNoteEx(69, [62, 66, 69, 74], 'violin'),
      ];
    }
    if (instrumentId == MusicTheory.instrumentCello) {
      return [
        _makeBowedEx(MusicTheory.instrumentCello, [43, 45, 47],
            'Play G – A – B on the G string in tune!', false, 68),
        _makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54],
            'Play D – E – F# on the D string!', false, 68),
        _makeEarNoteEx(50, [43, 47, 50, 55], 'cello'),
      ];
    }
    if (!MusicTheory.instruments.containsKey(instrumentId)) {
      final mod = InstrumentRegistry.getModule(instrumentId);
      final pool = _basicsPoolFor(mod, home);
      final n0 = pool[0];
      final n2 = pool[math.min(2, pool.length - 1)];
      final n4 = pool[math.min(4, pool.length - 1)];
      final clef = mod.defaultClef;
      final customExs = <_Ex>[
        _makeMicNoteEx(n0, 'Play ${_fn(n0)} into your mic!', timbre),
        _makeMicNoteEx(n2, 'Can you match ${_fn(n2)}? Hold it steady!', timbre),
        _makeMicNoteEx(n4, 'Leap up and match ${_fn(n4)}!', timbre),
        _makeEarNoteEx(pool[math.min(3, pool.length - 1)],
            _slice(pool, 0, math.min(4, pool.length)), timbre, clef),
      ];
      if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        customExs.add(_makeMicMelodyEx([n0, n2, n4], 'Match the rising triad pattern!', timbre));
      }
      return customExs;
    }

    if (instrumentId == MusicTheory.instrumentVoice) {
      final cal = _calibratedVocalBounds();
      final vRoot = cal != null
          ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(7, cal.span))
          : home;
      final int avail = cal != null ? math.max(0, cal.max - vRoot) : 12;
      final int n4 = vRoot + math.min(4, avail);
      final int n7 = vRoot + math.min(7, avail);
      final iv = _largestConsonantVoiceInterval(math.min(5, avail));
      return [
        _makeMicNoteEx(vRoot, 'Sing ${_fn(vRoot)} (${_solM(vRoot, vRoot)}) into your mic!', 'voice',
            tonicMidi: vRoot),
        _makeMicNoteEx(n4,
            'Can you match ${_fn(n4)} (${_solM(n4, vRoot)})? Hold it steady!', 'voice',
            tonicMidi: vRoot),
        _makeMicNoteEx(n7,
            'Leap up and match ${_fn(n7)} (${_solM(n7, vRoot)})!', 'voice',
            tonicMidi: vRoot),
        _makeIntervalEx(vRoot, iv, 'voice'),
        _makeMicMelodyEx(
            [vRoot, n4, n7],
            'Sing the rising ${_solM(vRoot, vRoot)} – ${_solM(n4, vRoot)} – ${_solM(n7, vRoot)} pattern!',
            'voice',
            tonicMidi: vRoot),
      ];
    }

    final mod = InstrumentRegistry.getModule(instrumentId);
    final pf = mod.preferFlats;
    final root = _getFirstOctaveRoot(instrumentId, home);
    return [
      _makeMicNoteEx(root, 'Play ${_fn(root, preferFlats: pf)} into your mic!', timbre,
          preferFlats: pf),
      _makeMicNoteEx(root + 4,
          'Can you match ${_fn(root + 4, preferFlats: pf)}? Hold it steady!', timbre,
          preferFlats: pf),
      _makeMicNoteEx(root + 7,
          'Leap up and match ${_fn(root + 7, preferFlats: pf)}!', timbre,
          preferFlats: pf),
      _makeEarNoteEx(root + 5, [root, root + 4, root + 5, root + 9], timbre, mod.defaultClef, pf),
    ];
  }

  // --- Major & Minor Scales Generator (ALL instruments + custom InstrumentModules!) ---

  static List<_Ex> _genScaleLesson(String scaleId, String instrumentId, int home) {
    final scInfo = MusicTheory.scales[scaleId] ?? MusicTheory.scales['major']!;
    final scName = _str(scInfo['name']);
    final formula = _str(scInfo['formula']);
    final isMajor = scaleId == 'major';

    List<_Ex> withMajorTeach(
      List<_Ex> exs, {
      required String title,
      required String body,
      required List<int> midis,
      required String timbre,
      String? clef,
      String keySig = 'C',
    }) {
      if (isMajor && exs.isNotEmpty) {
        exs[0]['teach_card'] = <String, dynamic>{
          'title': title,
          'body': body,
          if (clef != null && clef.isNotEmpty) 'clef': clef,
          'midis': midis,
          'key_signature': keySig,
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        };
      }
      return exs;
    }

    if (instrumentId == MusicTheory.instrumentViolin) {
      final root1 = isMajor ? 62 : 69; // D Major or A Minor
      final root2 = isMajor ? 55 : 62; // G Major or D Minor
      return withMajorTeach(
        [
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(root1, scaleId, false),
              'Violin ${_nn(root1)} ($scName): Play ascending in tune!', false, 72,
              keySignature: isMajor ? 'D' : 'Am'),
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(root1, scaleId, true),
              'Violin ${_nn(root1)} ($scName): Up & Down with Metronome!', true, 76,
              keySignature: isMajor ? 'D' : 'Am'),
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(root2, scaleId, false),
              'Challenge Scale: ${_nn(root2)} $scName!', true, 74,
              preferFlats: !isMajor,
              keySignature: isMajor ? 'G' : 'Dm'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            'Every bright Major scale uses the exact same ladder of Whole (W) and Half (H) steps! On Violin, D Major (2♯: F# & C#) puts your two half-steps snugly between Finger 2 & Finger 3 on both D and A strings.',
        midis: _scale(62, 'major', false),
        timbre: 'violin',
        clef: 'treble',
        keySig: 'D',
      );
    }

    if (instrumentId == MusicTheory.instrumentCello) {
      final cRoot1 = isMajor ? 48 : 45; // C Major or A Minor
      final cRoot2 = isMajor ? 43 : 50; // G Major or D Minor
      return withMajorTeach(
        [
          _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot1, scaleId, false),
              'Cello ${_nn(cRoot1)} ($scName): Bow ascending cleanly!', false, 68,
              keySignature: isMajor ? 'C' : 'Am'),
          _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot1, scaleId, true),
              'Cello ${_nn(cRoot1)} ($scName): Up & Down with Metronome!', true, 72,
              keySignature: isMajor ? 'C' : 'Am'),
          _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot2, scaleId, false),
              'Challenge Scale: ${_nn(cRoot2)} $scName!', true, 70,
              preferFlats: !isMajor,
              keySignature: isMajor ? 'G' : 'Dm'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            'Every bright Major scale follows the same Whole & Half step pattern: W–W–H–W–W–W–H! Hear how the tiny half-steps between E–F and B–C pull the melody smoothly up to the octave.',
        midis: _scale(48, 'major', false),
        timbre: 'cello',
        clef: 'bass',
        keySig: 'C',
      );
    }

    if (instrumentId == MusicTheory.instrumentFlute) {
      final fRoot = isMajor ? 62 : 69; // D Major or A Minor
      final ks = isMajor ? 'D' : 'Am';
      return withMajorTeach(
        [
          _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(fRoot, scaleId, false),
              'Flute ${_nn(fRoot)} $scName ($formula)',
              keySignature: ks),
          _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(fRoot, scaleId, true),
              'Flute ${_nn(fRoot)} $scName Up & Down!',
              keySignature: ks),
          _makeMajorMinorEx(62, scaleId, 'flute'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            'Every Major scale climbs with Whole & Half steps: W–W–H–W–W–W–H! In Flute D Major (2♯: F# & C#), keep your air steady and watch the two bright sharps.',
        midis: _scale(62, 'major', false),
        timbre: 'flute',
        clef: 'treble',
        keySig: 'D',
      );
    }

    if (instrumentId == MusicTheory.instrumentDizi) {
      final dRoot = isMajor ? 74 : 69; // D5 Major or A4 Minor on D-key Dizi
      final ks = isMajor ? 'D' : 'Am';
      return withMajorTeach(
        [
          _makeWindBrassEx(MusicTheory.instrumentDizi, _scale(dRoot, scaleId, false),
              'Dizi ${_nn(dRoot)} $scName ($formula)',
              keySignature: ks),
          _makeWindBrassEx(MusicTheory.instrumentDizi, _world('chinese_gong', 74, true),
              'Bonus: Dizi Chinese Pentatonic Scale (Up & Down)!',
              keySignature: 'D',
              customHint:
                  '${_str(MusicTheory.worldScales['chinese_gong']?['formula'])} — flow gracefully with steady dimo tone!'),
          _makeMajorMinorEx(74, scaleId, 'dizi'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            'Every bright Major scale follows W–W–H–W–W–W–H! On a Key-of-D Dizi, your home D Major scale (D5–D6) uses F# and C# naturally — focus a crisp airstream when lifting into A5 and high D6.',
        midis: _scale(74, 'major', false),
        timbre: 'dizi',
        clef: 'treble',
        keySig: 'D',
      );
    }

    if (instrumentId == MusicTheory.instrumentTrumpet) {
      final tRoot = isMajor ? 58 : 60; // Concert Bb3 Major (Written C4!) or Concert C4 Minor
      final rootLbl = _nn(tRoot, preferFlats: true);
      final ks = isMajor ? 'Bb' : 'Cm';
      return withMajorTeach(
        [
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(tRoot, scaleId, false),
              'Trumpet $rootLbl $scName ($formula)',
              preferFlats: true,
              keySignature: ks),
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(tRoot, scaleId, true),
              'Trumpet $rootLbl $scName Up & Down!',
              preferFlats: true,
              keySignature: ks),
          _makeMajorMinorEx(tRoot, scaleId, 'trumpet'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            "Every Major scale uses Whole & Half steps: W–W–H–W–W–W–H! Concert Bb Major is Trumpet's home scale (Written C Major — zero sharps or flats for your eyes!), starting and ending Open (0).",
        midis: _scale(58, 'major', false),
        timbre: 'trumpet',
        clef: 'treble',
        keySig: 'Bb',
      );
    }

    if (instrumentId == MusicTheory.instrumentVoice) {
      final cal = _calibratedVocalBounds();
      final vRoot = cal != null
          ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(12, cal.span))
          : home;
      final rawAsc = _scale(vRoot, scaleId, false);
      final asc = cal != null
          ? [for (final m in rawAsc) if (m >= cal.min && m <= cal.max) m]
          : rawAsc;
      if (isMajor) {
        if (asc.length >= 8) {
          // Distinct from Unit 1 basics_first_octave: broken thirds, arpeggio leaps & upper cadence!
          final brokenThirds = [asc[0], asc[2], asc[1], asc[3], asc[2], asc[4]];
          final solfegeLeaps = [asc[0], asc[2], asc[4], asc[7], asc[4], asc[2], asc[0]];
          final upperCadence = [asc[4], asc[5], asc[6], asc[7], asc[6], asc[5], asc[4], asc[0]];
          return withMajorTeach(
            [
              _makeMicMelodyEx(brokenThirds,
                  'Major Broken Thirds (${_fn(asc[0])} – ${_fn(asc[4])}): Sing Do – Mi – Re – Fa – Mi – Sol!',
                  'voice',
                  tonicMidi: vRoot),
              _makeMicMelodyEx(solfegeLeaps,
                  'Major Arpeggio & Octave Leap (${_fn(asc[0])} – ${_fn(asc[7])}): Sing Do – Mi – Sol – High Do – Sol – Mi – Do!',
                  'voice',
                  tonicMidi: vRoot),
              _makeMicMelodyEx(upperCadence,
                  'Upper-Scale Cadence (${_fn(asc[4])} → ${_fn(asc[7])} → ${_fn(asc[0])}): Climb Sol – La – Ti – High Do and resolve home to Do!',
                  'voice',
                  tonicMidi: vRoot),
            ],
            title: 'Major Scale Patterns & Broken Thirds ($formula)',
            body:
                'Every bright Major scale follows W–W–H–W–W–W–H (tiny half-steps at Mi–Fa and Ti–Do). Now stretch your ear beyond stepwise scales with buoyant broken thirds and soaring octave leaps!',
            midis: brokenThirds,
            timbre: 'voice',
          );
        }
        int deg(int idx) => asc[idx.clamp(0, asc.length - 1)];
        final brokenThirds = [deg(0), deg(2), deg(1), deg(3), deg(2), deg(4)];
        final top = asc.last;
        final solfegeLeaps = [deg(0), deg(2), top, deg(2), deg(0)];
        final upperCadence = [
          ...asc.sublist(1),
          ...asc.sublist(0, asc.length - 1).reversed,
        ];
        return withMajorTeach(
          [
            _makeMicMelodyEx(brokenThirds,
                'Major Broken Thirds (${_fn(deg(0))} – ${_fn(deg(4))}): Sing Do – Mi – Re – Fa – Mi – Sol!',
                'voice',
                tonicMidi: vRoot),
            _makeMicMelodyEx(solfegeLeaps,
                'Major Arpeggio Bounce (${_fn(deg(0))} – ${_fn(top)}): Sing Do – Mi – ${_solM(top, vRoot)} – Mi – Do!',
                'voice',
                tonicMidi: vRoot),
            _makeMicMelodyEx(upperCadence,
                'Scale Wave Cadence (${_fn(asc.first)} – ${_fn(top)}): Climb cleanly to ${_fn(top)} and resolve home to ${_fn(asc.first)}!',
                'voice',
                tonicMidi: vRoot),
          ],
          title: 'Major Scale Patterns & Broken Thirds ($formula)',
          body:
              'Every bright Major scale follows W–W–H–W–W–W–H (tiny half-steps at Mi–Fa and Ti–Do). Now stretch your ear beyond stepwise scales with buoyant broken thirds and crisp arpeggio leaps!',
          midis: brokenThirds,
          timbre: 'voice',
        );
      }
      if (asc.length >= 8) {
        return [
          _makeMicMelodyEx(
              _slice(asc, 0, 5),
              'Sing the first 5 notes of ${_nn(vRoot)} $scName (${_fn(asc[0])} – ${_fn(asc[4])})!',
              'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(
              _slice(asc, 4, 8),
              'Sing the top half of ${_nn(vRoot)} $scName up to ${_fn(asc[7])}!',
              'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(asc,
              'Full 1-Octave ${_nn(vRoot)} $scName (${_fn(asc.first)} → ${_fn(asc.last)})!',
              'voice',
              tonicMidi: vRoot),
        ];
      }
      final split = math.max(2, (asc.length + 1) ~/ 2);
      return [
        _makeMicMelodyEx(
            _slice(asc, 0, split),
            'Sing the lower half of ${_nn(vRoot)} $scName (${_fn(asc.first)} – ${_fn(asc[split - 1])})!',
            'voice',
            tonicMidi: vRoot),
        _makeMicMelodyEx(
            _slice(asc, math.max(0, split - 1), asc.length),
            'Sing the upper half of ${_nn(vRoot)} $scName up to ${_fn(asc.last)}!',
            'voice',
            tonicMidi: vRoot),
        _makeMicMelodyEx(asc,
            'Full Comfort-Range ${_nn(vRoot)} $scName (${_fn(asc.first)} → ${_fn(asc.last)})!',
            'voice',
            tonicMidi: vRoot),
      ];
    }

    if (instrumentId == MusicTheory.instrumentGuitar) {
      final gRoot = isMajor ? 48 : 52; // C3 Major or E3 Minor
      final gScale = _scale(gRoot, scaleId, false);
      final gRoot2 = isMajor ? 55 : 57; // G3 Major or A3 Minor (A4=69 needs fret 5!)
      final frets = isMajor ? 4 : 5;
      return withMajorTeach(
        [
          _makeScalePlayEx(MusicTheory.instrumentGuitar, gScale,
              'Guitar ${_nn(gRoot)} $scName ($formula)', scaleId,
              startFret: 1, numFrets: frets, keySignature: isMajor ? 'C' : 'Em'),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(gRoot2, scaleId, false),
              'High-String ${_nn(gRoot2)} $scName!', scaleId,
              startFret: 1, numFrets: frets, keySignature: isMajor ? 'G' : 'Am'),
          _makeMajorMinorEx(60, scaleId, 'guitar'),
        ],
        title: 'The Major Scale Formula ($formula)',
        body:
            'Every fret is 1 Half Step (H) and skipping a fret is 1 Whole Step (W)! Follow W–W–H–W–W–W–H across open position to play bright C Major and G Major scales cleanly.',
        midis: _scale(48, 'major', false),
        timbre: 'guitar',
        clef: 'treble',
        keySig: 'C',
      );
    }

    if (instrumentId == MusicTheory.instrumentUkulele) {
      if (isMajor) {
        return withMajorTeach(
          [
            _makeScalePlayEx(MusicTheory.instrumentUkulele, _scale(60, 'major', false),
                'Ukulele C $scName Ascending ($formula)!', 'major',
                startFret: 1, numFrets: 4, keySignature: 'C'),
            _makeScalePlayEx(MusicTheory.instrumentUkulele, _scale(60, 'major', true),
                'Ukulele C $scName Up & Down (Open Position)!', 'major',
                startFret: 1, numFrets: 4, keySignature: 'C'),
            _makeMajorMinorEx(60, 'major', 'ukulele'),
          ],
          title: 'The Major Scale Formula ($formula)',
          body:
              'Every fret climbs 1 Half Step (H) and two frets make 1 Whole Step (W)! Follow W–W–H–W–W–W–H across your C, E, and A strings in open position.',
          midis: _scale(60, 'major', false),
          timbre: 'ukulele',
          clef: 'treble',
          keySig: 'C',
        );
      }
      // Playable open-position C Natural Minor (60..72, frets 0–3) & D Natural Minor (62..74, frets 0–5)!
      return [
        _makeScalePlayEx(MusicTheory.instrumentUkulele, _scale(60, 'minor', false),
            'Ukulele C $scName (Open Position: $formula)!', 'minor',
            startFret: 1, numFrets: 4, preferFlats: true, keySignature: 'Cm'),
        _makeScalePlayEx(MusicTheory.instrumentUkulele, _scale(62, 'minor', false),
            'Ukulele D $scName (Frets 0–5 — watch Bb)!', 'minor',
            startFret: 1, numFrets: 5, preferFlats: true, keySignature: 'Dm'),
        _makeMajorMinorEx(60, 'minor', 'ukulele'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentPiano) {
      if (isMajor) {
        // Drill G Major (1#) & F Major (1b) — distinct from Unit 1 C Major!
        return withMajorTeach(
          [
            _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(67, 'major', false),
                'Play the G $scName ascending (watch F# — $formula)!', 'major',
                keySignature: 'G'),
            _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(67, 'major', true),
                'Now play G $scName Up AND Down!', 'major',
                keySignature: 'G'),
            _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(65, 'major', false),
                'Bonus Key: Play the F $scName (watch Bb — $formula)!', 'major',
                preferFlats: true, keySignature: 'F'),
          ],
          title: 'Major Scales in New Keys: G Major (1♯) & F Major (1♭)',
          body:
              'Every Major scale uses W–W–H–W–W–W–H! Starting on G needs one black key (F#) to keep that bright Major sound; starting on F needs one flat (Bb). Cross your thumb smoothly under Finger 3!',
          midis: _scale(67, 'major', false),
          timbre: 'piano',
          clef: 'treble',
          keySig: 'G',
        );
      }
      // All-white-key A Natural Minor (A4..A5) + D Natural Minor (D4..D5, preferFlats: true)!
      return [
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(69, 'minor', false),
            'Play the A $scName ascending (all white keys — $formula)!', 'minor',
            keySignature: 'Am'),
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(69, 'minor', true),
            'Now play A $scName Up AND Down (all white keys)!', 'minor',
            keySignature: 'Am'),
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(62, 'minor', false),
            'Bonus Key: Play the D $scName (watch Bb — $formula)!', 'minor',
            preferFlats: true, keySignature: 'Dm'),
      ];
    }

    // Custom registered InstrumentModule fallback
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final dname = mod.displayName;
    final pf = mod.preferFlats;
    final cRoot = mod.getScaleRootMidi(scaleId, twoOctave: false);
    final cAsc = _scale(cRoot, scaleId, false);
    final cUd = _scale(cRoot, scaleId, true);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return withMajorTeach(
        [
          _makeMicMelodyEx(_slice(cAsc, 0, 5),
              '$dname: Match the first 5 notes of $scName ($formula)!', timbre,
              tonicMidi: cRoot),
          _makeMicMelodyEx(_slice(cAsc, 4, 8), '$dname: Climb the top half of $scName!', timbre,
              tonicMidi: cRoot),
          _makeMicMelodyEx(cAsc, '$dname: Full 1-Octave $scName!', timbre,
              tonicMidi: cRoot),
        ],
        title: 'The Major Scale Formula ($formula)',
        body: 'Every bright Major scale climbs with Whole & Half steps: $formula.',
        midis: cAsc,
        timbre: timbre,
      );
    }
    return withMajorTeach(
      [
        _makeScalePlayEx(instrumentId, cAsc,
            '$dname ${_nn(cRoot, preferFlats: pf)} $scName ($formula)!', scaleId,
            preferFlats: pf),
        _makeScalePlayEx(instrumentId, cUd,
            '$dname ${_nn(cRoot, preferFlats: pf)} $scName Up & Down!', scaleId,
            preferFlats: pf),
        _makeMajorMinorEx(cRoot, scaleId, timbre),
      ],
      title: 'The Major Scale Formula ($formula)',
      body: 'Every bright Major scale climbs with Whole & Half steps: $formula.',
      midis: cAsc,
      timbre: timbre,
      clef: mod.defaultClef,
    );
  }

  // ===========================================================================
  // Staff / Rhythm / Intervals / Boss
  // ===========================================================================

  static List<_Ex> _genStaffNotes(List<int> midis, String clef, String timbre,
      [Map<String, dynamic> teachCard = const <String, dynamic>{}]) {
    final exs = <_Ex>[];
    const allChoices = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
    for (var i = 0; i < math.min(5, midis.length); i++) {
      final m = midis[i];
      final correct = _nn(m);
      final choices = <String>[correct];
      for (final c in allChoices) {
        if (c != correct && choices.length < 4) choices.add(c);
      }
      final shift = (i + m) % choices.length;
      final rotated = _rotate(choices, shift);
      final correctIdx = rotated.indexOf(correct);
      final hint = clef == 'treble'
          ? 'Treble spaces spell F-A-C-E; lines are E-G-B-D-F.'
          : 'Bass lines are G-B-D-F-A; spaces are A-C-E-G.';
      final ex = <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Which note is shown on the ${_cap(clef)} staff?',
        'hint': hint,
        'staff_clef': clef,
        'staff_midis': <int>[m],
        'key_signature': 'C',
        'force_black_ink': true,
        'audio_note': m,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': correctIdx,
      };
      if (i == 0 && teachCard.isNotEmpty) ex['teach_card'] = teachCard;
      exs.add(ex);
    }
    return exs;
  }

  static _Ex _makeStaffPlayPhraseEx(
    String instrumentId,
    String timbre,
    String clef,
    String keySig,
    String timeSig,
    List<dynamic> notes,
    List<dynamic> durations,
    String prompt,
    String hint, [
    bool preferFlats = false,
    Map<String, dynamic> teachCard = const <String, dynamic>{},
  ]) {
    final cleanNotes = <int>[for (final rawN in notes) _toInt(rawN)];
    final cleanDurs = <double>[];
    for (var i = 0; i < cleanNotes.length; i++) {
      final d = i < durations.length ? _toDouble(durations[i], 1.0) : 1.0;
      cleanDurs.add(d);
    }
    final ex = <String, dynamic>{
      'type': 'staff_play_phrase',
      'prompt': prompt,
      'hint': hint,
      'clef': clef,
      'staff_clef': clef,
      'key_signature': keySig,
      'time_signature': timeSig,
      'prefer_flats': preferFlats,
      'notes': cleanNotes,
      'target_midis': cleanNotes,
      'audio_melody': cleanNotes,
      'durations': cleanDurs,
      'force_black_ink': true,
      'instrument_id': instrumentId,
      'timbre': timbre,
    };
    if (teachCard.isNotEmpty) ex['teach_card'] = teachCard;
    return ex;
  }

  static Map<String, dynamic> _ph(List<int> notes, List<double> durs, String prompt) =>
      <String, dynamic>{'notes': notes, 'durs': durs, 'prompt': prompt};

  static List<_Ex> _genStaffPlayFirstNotes(String instrumentId, String timbre, int home) {
    var clef = 'treble';
    var keySig = 'C';
    var preferFlats = false;
    var introMidis = <int>[60, 62, 64, 65, 67];
    var phrases = <Map<String, dynamic>>[
      _ph([60, 62, 64], [1.0, 1.0, 2.0],
          'Read & play this 3-note ascending staff phrase!'),
      _ph([64, 62, 60], [1.0, 1.0, 2.0],
          'Hot Cross Buns from Black-Ink Staff: Read & play this 3-note descending phrase!'),
      _ph([64, 64, 65, 67], [1.0, 1.0, 1.0, 1.0],
          'Ode to Joy Opening: Read & play this 4-note staff motif!'),
      _ph([67, 65, 64, 62, 60], [0.5, 0.5, 1.0, 1.0, 1.0],
          '5-Note Melody Walk Home: Read & play all 5 staff notes in 4/4 time!'),
    ];
    var teachTitle = 'Read & Play C – D – E – F – G';
    var teachBody =
        'Treble: lines E–G–B–D–F, spaces F–A–C–E; Bass: G–B–D–F–A / A–C–E–G. Notes step Line → Space!';

    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentUkulele:
        break;
      case MusicTheory.instrumentGuitar:
        // Guitar sounds 1 octave lower than written (Treble 8vb): sounding C3–G3
        // [48, 50, 52, 53, 55] renders at written C4–G4 under Treble 8vb, matching Unit 1!
        introMidis = [48, 50, 52, 53, 55];
        phrases = [
          _ph([48, 50, 52], [1.0, 1.0, 2.0],
              'Guitar Staff Reading (Treble 8vb): Read & play C3 – D3 – E3!'),
          _ph([52, 50, 48], [1.0, 1.0, 2.0],
              'Hot Cross Buns on Guitar Staff: Read & play E3 – D3 – C3!'),
          _ph([52, 52, 53, 55], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Opening on Guitar: Read & play E3 – E3 – F3 – G3!'),
          _ph([55, 53, 52, 50, 48], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Guitar Walk Home: Read & play G3 down to C3 in 4/4 time!'),
        ];
        teachTitle = 'Guitar Staff Notes (Written C4–G4, 8vb)';
        teachBody =
            'Guitar reads 1 octave higher (Treble 8vb): open-position C3–G3 sits on C4–G4! Lines: E–G–B–D–F, spaces: F–A–C–E.';
        break;
      case MusicTheory.instrumentCello:
        clef = 'bass';
        introMidis = [48, 50, 52, 53, 55];
        phrases = [
          _ph([48, 50, 52], [1.0, 1.0, 2.0],
              'Bass Staff Play-Along: Read & play this 3-note ascending phrase!'),
          _ph([52, 50, 48], [1.0, 1.0, 2.0],
              'Hot Cross Buns in Bass Clef: Read & play this 3-note descending phrase!'),
          _ph([52, 52, 53, 55], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Opening in Bass Clef: Read & play this 4-note motif!'),
          _ph([55, 53, 52, 50, 48], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Bass Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle = 'Read & Play Your First 5 Bass Staff Notes (C3 – G3)';
        teachBody =
            'Bass lines spell G–B–D–F–A and spaces spell A–C–E–G (the two dots hug F3)! C3 sits in Space 2, D3 on Line 3, then E3, F3, and G3 climb right up.';
        break;
      case MusicTheory.instrumentViolin:
        introMidis = [62, 64, 65, 67, 69];
        phrases = [
          _ph([62, 64, 65], [1.0, 1.0, 2.0],
              'Violin Staff Reading: Read & play this 3-note ascending phrase!'),
          _ph([65, 64, 62], [1.0, 1.0, 2.0],
              'Step Down on D String: Read & play this 3-note descending phrase!'),
          _ph([64, 64, 65, 67], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Violin: Read & play this 4-note staff phrase!'),
          _ph([69, 67, 65, 64, 62], [0.5, 0.5, 1.0, 1.0, 1.0],
              'D-to-A Staff Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle = 'Read & Play Your First 5 Violin Staff Notes (D4 – A4)';
        teachBody =
            'Treble lines spell E–G–B–D–F and spaces spell F–A–C–E! D4 hangs under Line 1, E4 is Line 1, F4 is Space 1, G4 is Line 2, and A4 is Space 2.';
        break;
      case MusicTheory.instrumentFlute:
        introMidis = [67, 69, 71, 72, 74];
        phrases = [
          _ph([67, 69, 71], [1.0, 1.0, 2.0],
              'Flute Staff Reading: Read & play this 3-note ascending phrase!'),
          _ph([71, 69, 67], [1.0, 1.0, 2.0],
              'Hot Cross Buns on Flute: Read & play this 3-note descending phrase!'),
          _ph([71, 71, 72, 74], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Flute: Read & play this 4-note staff phrase!'),
          _ph([74, 72, 71, 69, 67], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Flute Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle = 'Read & Play Your First 5 Flute Staff Notes (G4 – D5)';
        teachBody =
            'Treble lines spell E–G–B–D–F and spaces spell F–A–C–E! G4 sits on Line 2 (where the Treble Clef curls!), A4 is Space 2, B4 is Line 3, C5 is Space 3, and D5 is Line 4.';
        break;
      case MusicTheory.instrumentDizi:
        keySig = 'D';
        introMidis = [74, 76, 78, 79, 81];
        phrases = [
          _ph([74, 76, 78], [1.0, 1.0, 2.0],
              'Dizi Staff Reading (Key of D): Read & play this 3-note ascending phrase!'),
          _ph([78, 76, 74], [1.0, 1.0, 2.0],
              'Step Down on Dizi: Read & play this 3-note descending phrase!'),
          _ph([78, 78, 79, 81], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Dizi: Read & play this 4-note staff phrase!'),
          _ph([81, 79, 78, 76, 74], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Dizi Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle = 'Read & Play Your First 5 Dizi Staff Notes (D5 – A5)';
        teachBody =
            'Treble lines spell E–G–B–D–F and spaces spell F–A–C–E! In Key of D (2♯: F# & C#), D5 is Line 4, E5 is Space 4, F#5 is Line 5, G5 sits on top, and A5 is the 1st ledger line.';
        break;
      case MusicTheory.instrumentTrumpet:
        keySig = 'Bb';
        preferFlats = true;
        introMidis = [58, 60, 62, 63, 65];
        phrases = [
          _ph([58, 60, 62], [1.0, 1.0, 2.0],
              'Trumpet Staff Reading (Key of Bb): Read & play this 3-note ascending phrase!'),
          _ph([62, 60, 58], [1.0, 1.0, 2.0],
              'Hot Cross Buns on Trumpet: Read & play this 3-note descending phrase!'),
          _ph([62, 62, 63, 65], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Trumpet: Read & play this 4-note staff phrase!'),
          _ph([65, 63, 62, 60, 58], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Trumpet Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle = 'Read & Play Your First 5 Trumpet Notes (Bb3 – F4)';
        teachBody =
            'Treble lines spell E–G–B–D–F and spaces spell F–A–C–E! Read each black-ink note in Key of Bb (2♭: Bb & Eb) and match your 3 brass valves + breath.';
        break;
      case MusicTheory.instrumentVoice:
        final sc = _scale(home, 'major', false);
        introMidis = _slice(sc, 0, 5);
        phrases = [
          _ph([sc[0], sc[1], sc[2]], [1.0, 1.0, 2.0],
              'Vocal Pitch Phrase: Sing this 3-note ascending motif!'),
          _ph([sc[2], sc[1], sc[0]], [1.0, 1.0, 2.0],
              'Vocal Pitch Phrase: Sing this 3-note descending motif!'),
          _ph([sc[2], sc[2], sc[3], sc[4]], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Vocal Motif: Sing this 4-note phrase!'),
          _ph([sc[4], sc[3], sc[2], sc[1], sc[0]], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note Vocal Walk Home: Sing all 5 notes cleanly in 4/4 time!'),
        ];
        teachTitle = 'Sing Your First 5 Home-Key Notes (Do – Re – Mi – Fa – Sol)';
        teachBody =
            'Hear each target pitch and guide your glowing voice dot smoothly across every bar!';
        break;
      default:
        final mod = InstrumentRegistry.getModule(instrumentId);
        clef = mod.defaultClef;
        final pf = mod.preferFlats;
        preferFlats = pf;
        final pool = mod.getBasicsNotesPool(home);
        if (pool.length >= 5) {
          introMidis = _slice(pool, 0, 5);
        } else {
          final sr = mod.sprintRange;
          final r0 = _clampi(sr.min, 36, 72);
          introMidis = [r0, r0 + 2, r0 + 4, r0 + 5, r0 + 7];
        }
        final dname = mod.displayName;
        final n0 = introMidis[0];
        final n1 = introMidis[1];
        final n2 = introMidis[2];
        final n3 = introMidis[3];
        final n4 = introMidis[4];
        phrases = [
          _ph([n0, n1, n2], [1.0, 1.0, 2.0],
              '$dname Staff Reading: Read & play this 3-note ascending phrase!'),
          _ph([n2, n1, n0], [1.0, 1.0, 2.0],
              'Step Down on $dname: Read & play this 3-note descending phrase!'),
          _ph([n2, n2, n3, n4], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on $dname: Read & play this 4-note staff phrase!'),
          _ph([n4, n3, n2, n1, n0], [0.5, 0.5, 1.0, 1.0, 1.0],
              '5-Note $dname Walk Home: Read & play all 5 notes in 4/4 time!'),
        ];
        teachTitle =
            'Read & Play Your First 5 $dname Staff Notes (${_fn(n0, preferFlats: pf)} – ${_fn(n4, preferFlats: pf)})';
        teachBody =
            'Read each black-ink note on the ${_cap(clef)} staff from left to right and tap Listen first!';
    }

    final teachCard = <String, dynamic>{
      'title': teachTitle,
      'body': teachBody,
      if (instrumentId != MusicTheory.instrumentVoice)
        'concept': clef == 'bass' ? 'Bass Bridge' : 'Staff Bridge',
      if (instrumentId != MusicTheory.instrumentVoice) 'clef': clef,
      'midis': introMidis,
      'key_signature': keySig,
      'time_signature': '4/4',
      'rhythm_symbol': '',
      'timbre': timbre,
    };

    final exs = <_Ex>[];
    for (var i = 0; i < phrases.length; i++) {
      final ph = phrases[i];
      const hintTxt =
          'Read each black-ink notehead from left to right — tap Listen if you want to hear the tune first!';
      exs.add(_makeStaffPlayPhraseEx(
        instrumentId,
        timbre,
        clef,
        keySig,
        '4/4',
        ph['notes'] as List,
        ph['durs'] as List,
        _str(ph['prompt']),
        hintTxt,
        preferFlats,
        i == 0 ? teachCard : const <String, dynamic>{},
      ));
    }
    return exs;
  }

  static List<_Ex> _genStaffKeysAccidentals(String instrumentId, String timbre) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final clef = isBass ? 'bass' : 'treble';
    var gScaleMidis = <int>[67, 69, 71, 72, 74, 76, 78, 79];
    if (isBass) gScaleMidis = [43, 45, 47, 48, 50, 52, 54, 55];

    final teachCard = <String, dynamic>{
      'title': 'Key Signatures: Sharps (♯), Flats (♭) & Naturals (♮)',
      'body':
          'A Key Signature right next to the clef changes notes for the whole piece! 1 Sharp (♯) = G Major (every F is F#). 1 Flat (♭) = F Major (every B is Bb). A Natural sign (♮) cancels a sharp or flat!',
      'clef': clef,
      'midis': gScaleMidis,
      'key_signature': 'G',
      'time_signature': '4/4',
      'rhythm_symbol': '',
      'timbre': timbre,
    };

    var phraseKey = 'G';
    var phraseFlats = false;
    var phraseNotes = <int>[62, 64, 66, 67];
    var phrasePrompt = 'Play in G Major (1♯): Read D – E – F# – G from the staff!';
    var phraseHint = 'Remember the 1 Sharp in G Major — the note on the F space is played as F#!';
    if (isBass) {
      phraseNotes = [50, 52, 54, 55];
      phrasePrompt = 'Play in G Major (1♯ Bass Clef): Read D3 – E3 – F#3 – G3!';
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      phraseNotes = [74, 76, 78, 79];
      phrasePrompt = 'Play in G Major (1♯ on Dizi): Read D5 – E5 – F#5 – G5!';
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      phraseKey = 'F';
      phraseFlats = true;
      phraseNotes = [65, 67, 69, 70];
      phrasePrompt = 'Play in F Major (1♭ on Trumpet): Read F4 – G4 – A4 – Bb4!';
      phraseHint = 'Watch the 1 Flat in F Major — the note on the B line is played as Bb!';
    }

    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Look at this Key Signature with 1 Sharp (♯ on the F line). Which key is it?',
        'hint': '1 Sharp on F means G Major — every F in the piece automatically becomes F#!',
        'staff_clef': clef,
        'staff_midis': isBass ? <int>[54] : <int>[66],
        'key_signature': 'G',
        'time_signature': '4/4',
        'prefer_flats': false,
        'force_black_ink': true,
        'audio_melody': gScaleMidis,
        'timbre': timbre,
        'choices': <String>[
          'G Major (every F is F#)',
          'C Major (no sharps or flats)',
          'F Major (every B is Bb)',
          'Bb Major (Bb and Eb)',
        ],
        'correct_index': 0,
        'teach_card': teachCard,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'This staff is in F Major (1 Flat ♭ on the B line). What pitch do you play for a note on the B line?',
        'hint': 'The flat in the F Major key signature lowers every B down 1 half-step to Bb!',
        'staff_clef': clef,
        'staff_midis': isBass ? <int>[46] : <int>[70],
        'key_signature': 'F',
        'prefer_flats': true,
        'force_black_ink': true,
        'audio_note': isBass ? 46 : 70,
        'timbre': timbre,
        'choices': <String>['B Natural', 'Bb (B-Flat!)', 'F# (F-Sharp)', 'C Natural'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Many pop, jazz, and brass songs use Bb Major (2 Flats ♭). Which TWO notes are flat in Bb Major?',
        'hint': 'Order of flats starts B – E – A – D, so 2 flats are always Bb and Eb!',
        'staff_clef': clef,
        'staff_midis': isBass ? <int>[46, 51] : <int>[70, 75],
        'key_signature': 'Bb',
        'prefer_flats': true,
        'force_black_ink': true,
        'audio_melody': isBass ? <int>[46, 48, 50, 51, 53] : <int>[70, 72, 74, 75, 77],
        'timbre': timbre,
        'choices': <String>['F# and C#', 'Bb and Eb', 'Ab and Db', 'C# and G#'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'In G Major (1♯ F#), you spot a Natural sign (♮) right before an F note! What does it tell you?',
        'hint': 'A Natural sign (♮) cancels the sharp or flat for the rest of that bar!',
        'staff_clef': clef,
        'staff_midis': isBass ? <int>[54, 53] : <int>[66, 65],
        'key_signature': 'G',
        'prefer_flats': false,
        'force_black_ink': true,
        'audio_melody': isBass ? <int>[54, 53] : <int>[66, 65],
        'timbre': timbre,
        'choices': <String>[
          'Play F Natural (cancels the F#)',
          'Play it an octave higher',
          'Skip the note as a rest',
          'Play F# twice as loud',
        ],
        'correct_index': 0,
      },
      _makeStaffPlayPhraseEx(instrumentId, timbre, clef, phraseKey, '4/4', phraseNotes,
          [1.0, 1.0, 1.0, 2.0], phrasePrompt, phraseHint, phraseFlats),
    ];
  }

  static List<_Ex> _genRhythmValues() {
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many beats does a Quarter Note get in 4/4 time?',
        'hint': 'Think of steady footsteps: 1 - 2 - 3 - 4!',
        'rhythm_symbol': 'quarter',
        'choices': <String>['1 beat', '2 beats', '4 beats', 'Half a beat'],
        'correct_index': 0,
        'teach_card': <String, dynamic>{
          'title': 'Beat Values: Whole, Half, Quarter & Eighth Notes',
          'body':
              'Every note shape tells you how long to hold a beat: Whole = 4 beats, Half = 2 beats, Quarter = 1 beat, and Two Eighth Notes = 1 beat (ti-ti)!',
          'clef': 'treble',
          'midis': <int>[60, 60, 60, 60],
          'key_signature': 'C',
          'time_signature': '4/4',
          'rhythm_symbol': 'quarter',
          'timbre': 'piano',
        },
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many beats does a Half Note hold?',
        'hint': 'A Half Note is hollow with a stem — twice as long as a quarter note!',
        'rhythm_symbol': 'half',
        'choices': <String>['1 beat', '2 beats', '3 beats', '4 beats'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many beats does a Whole Note hold?',
        'hint': 'It fills the WHOLE 4-beat measure!',
        'rhythm_symbol': 'whole',
        'choices': <String>['2 beats', '3 beats', '4 beats', '8 beats'],
        'correct_index': 2,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Two Eighth Notes together equal how many beats?',
        'hint': 'Half + Half = 1 full beat (ti-ti)!',
        'rhythm_symbol': 'eighth_pair',
        'choices': <String>['1 beat', '2 beats', '3 beats', '4 beats'],
        'correct_index': 0,
      },
    ];
  }

  static List<_Ex> _genRhythmRestsTies() {
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'You spot this Quarter Rest in sheet music. How many beats do you stay silent?',
        'hint': "A Quarter Rest equals 1 silent beat — whisper 'Shh!' inside your head!",
        'rhythm_symbol': 'quarter_rest',
        'choices': <String>['1 silent beat', '2 silent beats', '4 silent beats', 'Play twice as fast'],
        'correct_index': 0,
        'teach_card': <String, dynamic>{
          'title': 'Rests, Dotted Notes & Pop Syncopation',
          'body':
              "Silence gives music its groove! A Quarter Rest = 1 silent beat, a Half Rest = 2 silent beats (sits like a hat on line 3), and a Dot adds HALF of a note's beats (Dotted Half = 3 beats)!",
          'clef': 'treble',
          'midis': <int>[60, -1, 64, -1],
          'key_signature': 'C',
          'time_signature': '4/4',
          'rhythm_symbol': 'quarter_rest',
          'timbre': 'piano',
        },
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'This Half Rest sits on top of the middle line like a tiny hat. How many silent beats is it?',
        'hint':
            'Just like a Half Note holds 2 beats of sound, a Half Rest holds 2 beats of silence!',
        'rhythm_symbol': 'half_rest',
        'choices': <String>['1 beat', '2 beats', '3 beats', '4 beats'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'A dot after a note adds HALF its length! How many beats does a Dotted Half Note get?',
        'hint': 'Half Note (2 beats) + Dot (1 beat) = 3 beats — the classic 3/4 waltz rhythm!',
        'rhythm_symbol': 'dotted_half',
        'choices': <String>['2 beats', '3 beats', '4 beats', '1.5 beats'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Look at the three accidental symbols (♯, ♭, ♮). Which symbol CANCELS a sharp or flat?',
        'hint': 'Sharp (♯) raises, Flat (♭) lowers, and Natural (♮) resets the note back to plain!',
        'rhythm_symbol': 'sharp_flat_natural',
        'choices': <String>['Sharp (♯)', 'Flat (♭)', 'Natural (♮)', 'Quarter Rest'],
        'correct_index': 2,
      },
      <String, dynamic>{
        'type': 'rhythm_tap',
        'prompt': 'Pop Rest & Syncopation Groove: Tap 1, (REST on 2!), 2-and, 3, 4!',
        'hint': "Keep Beat 2 completely silent, then bounce right onto the 'and' of 2!",
        'bpm': 86,
        'beats': <double>[0.0, 1.5, 2.0, 3.0],
        'rest_beats': <double>[1.0],
        'total_beats': 4.0,
      },
    ];
  }

  static _Ex _tap(String prompt, String hint, int bpm, List<double> beats) => <String, dynamic>{
        'type': 'rhythm_tap',
        'prompt': prompt,
        'hint': hint,
        'bpm': bpm,
        'beats': beats,
        'total_beats': 4.0,
      };

  static List<_Ex> _genRhythmTaps(bool advanced) {
    if (!advanced) {
      return [
        _tap('Tap 4 steady Quarter Beats in time!',
            'Watch the glowing dots and tap the drum pad on beats 1, 2, 3, 4.', 84,
            [0.0, 1.0, 2.0, 3.0]),
        _tap('Tap two Half Notes (Beat 1 and Beat 3)!',
            'Tap on 1, rest on 2, tap on 3, rest on 4.', 88, [0.0, 2.0]),
        _tap('Tap Quarter – Quarter – Half (Beats 1, 2, 3)!', 'Tap, tap, hold!', 88,
            [0.0, 1.0, 2.0]),
      ];
    }
    return [
      _tap('Tap the Double-Beat Groove: 1, 2, 3-and, 4!', 'Quick double-tap on beat 3!', 86,
          [0.0, 1.0, 2.0, 2.5, 3.0]),
      _tap('Pop Clap Pattern: 1, 2-and, 3, 4!', 'Feel the bounce right after beat 2!', 88,
          [0.0, 1.0, 1.5, 2.0, 3.0]),
      _tap('Rhythm Boss: 1-and, 2, 3-and, 4!', 'Ti-ti, Ta, Ti-ti, Ta!', 84,
          [0.0, 0.5, 1.0, 2.0, 2.5, 3.0]),
    ];
  }

  static List<_Ex> _genIntervals(List<int> semisList, String timbre) {
    final exs = <_Ex>[];
    const roots = [60, 62, 64, 65, 67];
    for (var i = 0; i < semisList.length; i++) {
      exs.add(_makeIntervalEx(roots[i % roots.length], semisList[i], timbre));
    }
    return exs;
  }

  static List<_Ex> _genMajorMinor(String timbre) {
    return [
      _makeMajorMinorEx(60, 'major', timbre),
      _makeMajorMinorEx(62, 'minor', timbre),
      _makeMajorMinorEx(65, 'major', timbre),
      _makeMajorMinorEx(64, 'minor', timbre),
      _makeMajorMinorEx(67, 'major', timbre),
    ];
  }

  static List<_Ex> _genBoss(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final pf = mod.preferFlats;
    final voiceCal = isVoice ? _calibratedVocalBounds() : null;
    final voiceRoot = isVoice && voiceCal != null
        ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(12, voiceCal.span))
        : home;
    final int voiceAvail = isVoice && voiceCal != null ? math.max(0, voiceCal.max - voiceRoot) : 12;

    final exs = <_Ex>[
      _makeMajorMinorEx(isBass ? 48 : (isVoice ? voiceRoot : (pf ? 58 : 60)), 'major', timbre),
      if (isBass)
        _makeIntervalEx(48, 7, timbre, clef: 'bass')
      else if (isVoice)
        _makeIntervalEx(
            voiceRoot, _largestConsonantVoiceInterval(math.min(7, voiceAvail)), 'voice')
      else if (instrumentId == MusicTheory.instrumentTrumpet)
        _makeIntervalEx(58, 7, timbre, preferFlats: true)
      else if (instrumentId == MusicTheory.instrumentDizi)
        _makeIntervalEx(74, 7, timbre)
      else
        _makeIntervalEx(60, 7, timbre),
    ];

    if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentGuitar, 'pop_classic'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentUkulele, 'pop_classic'));
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, _scale(62, 'major', false),
          'Violin Boss: D Major Scale in tune!', true, 78,
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, _scale(48, 'major', false),
          'Cello Boss: C Major Scale in tune!', true, 72,
          keySignature: 'C'));
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentFlute, _scale(62, 'major', false),
          'Flute Boss: D Major Scale Challenge!',
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentDizi, _scale(74, 'major', false),
          'Dizi Boss: D Major Scale Challenge!',
          keySignature: 'D'));
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      exs.add(_makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(58, 'major', false),
          'Trumpet Boss: Bb Major Scale Challenge!',
          preferFlats: true,
          keySignature: 'Bb'));
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      if (voiceAvail >= 12) {
        exs.add(_makeMicMelodyEx(
            [voiceRoot, voiceRoot + 4, voiceRoot + 7, voiceRoot + 12],
            'Singing Boss (${_fn(voiceRoot)} → ${_fn(voiceRoot + 12)}): Full Major Arpeggio to High Do!',
            'voice',
            tonicMidi: voiceRoot));
      } else {
        final int m4 = voiceRoot + math.min(4, voiceAvail);
        final int m7 = voiceRoot + math.min(7, voiceAvail);
        exs.add(_makeMicMelodyEx(
            [voiceRoot, m4, m7, m4, voiceRoot],
            'Singing Boss (${_fn(voiceRoot)} – ${_fn(m7)}): Bright Major Arpeggio Challenge!',
            'voice',
            tonicMidi: voiceRoot));
      }
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentPiano, 'pop_classic'));
    } else {
      final dname = mod.displayName;
      final rootM = mod.getScaleRootMidi('major', twoOctave: false);
      if (isVoice) {
        exs.add(_makeMicMelodyEx([rootM, rootM + 4, rootM + 7, rootM + 12],
            '$dname Boss: Full Major Arpeggio!', timbre,
            tonicMidi: rootM));
      } else {
        exs.add(_makeScalePlayEx(instrumentId, _scale(rootM, 'major', false),
            '$dname Boss: ${_nn(rootM, preferFlats: pf)} Major Scale Challenge!', 'major',
            preferFlats: pf));
      }
    }

    if (isVoice) {
      // Strict 3-Tier Policy: Voice Boss Finale is a vocal siren glide (NO staff!).
      final peakSemi = math.min(12, voiceAvail);
      final peakMidi = voiceRoot + peakSemi;
      final bossGlidePrompt = peakSemi >= 12
          ? 'Vocal Boss Finale: Full Octave Siren Glide (${_fn(voiceRoot)} → ${_fn(peakMidi)} → ${_fn(voiceRoot)})!'
          : 'Vocal Boss Finale: Wide ${MusicTheory.intervalName(peakSemi)} Siren Glide (${_fn(voiceRoot)} → ${_fn(peakMidi)} → ${_fn(voiceRoot)})!';
      final bossGlideHint = peakSemi >= 12
          ? 'Keep your throat relaxed and float smoothly from Do up to High Do and back home to win the Boss Trophy!'
          : 'Keep your throat relaxed and float smoothly from ${_fn(voiceRoot)} up to ${_fn(peakMidi)} and back home to win the Boss Trophy!';
      exs.add(<String, dynamic>{
        'type': 'mic_vocal_glide',
        'prompt': bossGlidePrompt,
        'hint': bossGlideHint,
        'start_midi': voiceRoot,
        'peak_midi': peakMidi,
        'end_midi': voiceRoot,
        'tonic_midi': voiceRoot,
        'timbre': 'voice',
      });
    } else {
      final noteMidi = isBass
          ? 50
          : (instrumentId == MusicTheory.instrumentGuitar ? 60 : 72);
      final staffMidi = noteMidi + mod.writtenStaffMidiOffset;
      exs.add(<String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Read this ${isBass ? 'Bass' : 'Treble'} Clef note to win the Boss Trophy!',
        'hint': 'Count lines and spaces carefully in classic black ink!',
        'staff_clef': isBass ? 'bass' : 'treble',
        'staff_midis': <int>[staffMidi],
        'force_black_ink': true,
        'prefer_flats': pf,
        'audio_note': noteMidi,
        'timbre': timbre,
        'choices': <String>['A', 'C', 'D', 'G'],
        'correct_index': isBass ? 2 : 1,
      });
    }
    return exs;
  }

  // ===========================================================================
  // Exercise Builders
  // ===========================================================================

  static _Ex _makeHighLowEx(int n1, int n2, String timbre) {
    return <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to two notes! Is the SECOND note Higher or Lower?',
      'hint': 'Higher notes sound like birds chirping; lower notes sound like a bear!',
      'audio_melody': <int>[n1, n2],
      'timbre': timbre,
      'choices': <String>['Higher (Going Up!)', 'Lower (Going Down!)'],
      'correct_index': n2 > n1 ? 0 : 1,
    };
  }

  static _Ex _makeEarNoteEx(int targetMidi, List<int> pool, String timbre,
      [String clef = '', bool? preferFlats]) {
    final tmod = InstrumentRegistry.getModuleByTimbre(timbre);
    final pf = preferFlats ?? (tmod?.preferFlats ?? false);
    final isVoice = timbre == 'voice' ||
        (tmod != null && tmod.notationMode == MusicTheory.notationPitchBarOnly);

    // Deduplicate identical MIDI values while preserving order
    final cleanPool = <int>[];
    for (final m in pool) {
      if (!cleanPool.contains(m)) cleanPool.add(m);
    }
    if (!cleanPool.contains(targetMidi)) cleanPool.insert(0, targetMidi);

    // Detect duplicate pitch classes so choices include octave numbers (no duplicate buttons!)
    final seenPcs = <int>{};
    var hasDupPc = false;
    for (final m in cleanPool) {
      if (!seenPcs.add(MusicTheory.posMod(m, 12))) {
        hasDupPc = true;
        break;
      }
    }

    final choices = <String>[];
    var correctIdx = 0;
    for (var i = 0; i < cleanPool.length; i++) {
      final m = cleanPool[i];
      final noteLbl = hasDupPc ? _fn(m, preferFlats: pf) : _nn(m, preferFlats: pf);
      final solLbl = pf ? _solM(m, 58) : _sol(m);
      choices.add('$noteLbl ($solLbl)');
      if (m == targetMidi) correctIdx = i;
    }

    var resolvedClef = clef;
    if (resolvedClef.isEmpty) {
      resolvedClef =
          tmod != null ? tmod.defaultClef : (timbre == 'cello' ? 'bass' : 'treble');
    }
    final staffMidi = targetMidi + (tmod?.writtenStaffMidiOffset ?? 0);
    final ex = <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen carefully! Which note did you hear?',
      'hint': 'Tap Listen Again to compare the pitch.',
      'audio_note': targetMidi,
      'prefer_flats': pf,
      'timbre': timbre,
      'choices': choices,
      'correct_index': correctIdx,
    };
    if (!isVoice) {
      ex['staff_clef'] = resolvedClef;
      ex['staff_midis'] = <int>[staffMidi];
    }
    return ex;
  }

  static String _intervalKidHint(int semitones, String fallback) =>
      MusicTheory.intervals[semitones]?['kid_hint'] ?? fallback;

  static _Ex _makeIntervalEx(
    int root,
    int semitones,
    String timbre, {
    String? clef,
    bool? preferFlats,
  }) {
    final tmod = InstrumentRegistry.getModuleByTimbre(timbre);
    final isVoice = timbre == 'voice' ||
        (tmod != null && tmod.notationMode == MusicTheory.notationPitchBarOnly);
    final pf = preferFlats ?? (tmod?.preferFlats ?? false);
    final resolvedClef =
        clef ?? (tmod?.defaultClef ?? (timbre == 'cello' ? 'bass' : 'treble'));
    final correctName = MusicTheory.intervalName(semitones);
    const allSemis = [2, 3, 4, 5, 7, 12];
    final choices = <String>[correctName];
    for (final s in allSemis) {
      final nm = MusicTheory.intervalName(s);
      if (nm != correctName && choices.length < 4) choices.add(nm);
    }
    final shift = (root + semitones) % choices.length;
    final rotated = _rotate(choices, shift);
    final staffOffset = tmod?.writtenStaffMidiOffset ?? 0;
    final ex = <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this musical jump! What interval is it?',
      'hint': _intervalKidHint(semitones, 'Count how far apart the two notes sound!'),
      'audio_melody': <int>[root, root + semitones],
      'prefer_flats': pf,
      'timbre': timbre,
      'choices': rotated,
      'correct_index': rotated.indexOf(correctName),
    };
    // Strict 3-Tier Policy: strip staff notation on Voice!
    if (!isVoice) {
      ex['staff_clef'] = resolvedClef;
      ex['staff_midis'] = <int>[root + staffOffset, root + semitones + staffOffset];
    }
    return ex;
  }

  static _Ex _makeMajorMinorEx(int root, String quality, String timbre) {
    final midis = <int>[root, root + (quality == 'major' ? 4 : 3), root + 7];
    return <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this chord! Does it sound Major (bright) or Minor (cozy/moody)?',
      'hint':
          'Major chords feel sunny and triumphant; Minor chords feel gentle or mysterious.',
      'audio_chord': midis,
      'timbre': _chordQuizTimbre(timbre),
      'choices': <String>['Major (Bright & Happy)', 'Minor (Cozy & Moody)'],
      'correct_index': quality == 'major' ? 0 : 1,
    };
  }

  static _Ex _makePianoFindEx(int targetMidi, String prompt, bool earOnly,
      [int pianoStart = 60, int pianoEnd = 76, bool exactOctave = false]) {
    return <String, dynamic>{
      'type': 'piano_find',
      'prompt': prompt,
      'hint': 'Look for C3, C4, and C5 landmarks right before each group of 2 black keys!',
      'target_midi': targetMidi,
      'ear_only': earOnly,
      'piano_start_midi': pianoStart,
      'piano_end_midi': pianoEnd,
      'exact_octave': exactOctave,
      'timbre': 'piano',
    };
  }

  static _Ex _makeGuitarStringEx(int stringIdx, String prompt) {
    return <String, dynamic>{
      'type': 'guitar_string_find',
      'prompt': prompt,
      'hint':
          'Strings go from thickest on the left (E - A - D - G - B - e) to thinnest on the right!',
      'target_string': stringIdx,
      'target_fret': 0,
      'timbre': 'guitar',
    };
  }

  static _Ex _makeGuitarChordEx(String chordSymbol, bool showGuide) {
    final chord = MusicTheory.guitarChords[chordSymbol] ?? const <String, dynamic>{};
    return <String, dynamic>{
      'type': 'guitar_chord_build',
      'prompt':
          'Build & Strum ${_str(chord['name'] ?? chordSymbol)} ($chordSymbol) on the Guitar Fretboard!',
      'hint': _str(chord['hint']),
      'chord_symbol': chordSymbol,
      'show_guide': showGuide,
      'timbre': 'guitar',
    };
  }

  static _Ex _makeUkuleleChordEx(String chordSymbol, bool showGuide) {
    final chord = MusicTheory.ukuleleChords[chordSymbol] ?? const <String, dynamic>{};
    return <String, dynamic>{
      'type': 'ukulele_chord_build',
      'prompt': 'Build & Strum ${_str(chord['name'] ?? chordSymbol)} ($chordSymbol) on the Ukulele!',
      'hint': _str(chord['hint']),
      'chord_symbol': chordSymbol,
      'show_guide': showGuide,
      'timbre': 'ukulele',
    };
  }

  static _Ex _makeChordProgressionEx(String instrumentId, String progId) {
    final prog = MusicTheory.chordProgressions[progId] ??
        MusicTheory.chordProgressions['pop_classic']!;
    var tipKey = 'tip_piano';
    var timbre = 'piano';
    if (instrumentId == MusicTheory.instrumentGuitar) {
      tipKey = 'tip_guitar';
      timbre = 'guitar';
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      tipKey = 'tip_ukulele';
      timbre = 'ukulele';
    }
    return <String, dynamic>{
      'type': 'chord_progression',
      'instrument_id': instrumentId,
      'progression_id': progId,
      'prompt': 'Chord Combo: Play ${_str(prog['name'])} in order!',
      'hint': _str(prog[tipKey] ?? prog['tip_piano']),
      'chords': List<String>.from((prog['chords'] as List?) ?? const []),
      'bpm': 72,
      'timbre': timbre,
    };
  }

  static _Ex _makeBowedEx(
    String instrumentId,
    List<int> notes,
    String prompt,
    bool metronomeDefault,
    int bpm, {
    String? customHint,
    bool? preferFlats,
    String? keySignature,
  }) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final pf = preferFlats ?? mod.preferFlats;
    final hint = (customHint != null && customHint.isNotEmpty)
        ? customHint
        : 'Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.';
    final ex = <String, dynamic>{
      'type': 'bowed_play_along',
      'instrument_id': instrumentId,
      'prompt': prompt,
      'hint': hint,
      'target_midis': List<int>.from(notes),
      'clef': instrumentId == MusicTheory.instrumentCello ? 'bass' : 'treble',
      'prefer_flats': pf,
      'metronome_default': metronomeDefault,
      'bpm': bpm,
      'timbre': instrumentId,
    };
    if (keySignature != null && keySignature.isNotEmpty) {
      ex['key_signature'] = keySignature;
    }
    return ex;
  }

  static _Ex _makeScalePlayEx(
    String instrumentId,
    List<int> notes,
    String prompt,
    String scaleId, {
    int startFret = 1,
    int numFrets = 4,
    String? customHint,
    bool? preferFlats,
    String? keySignature,
  }) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final pf = preferFlats ?? mod.preferFlats;
    final scInfo = MusicTheory.scales[scaleId] ?? MusicTheory.scales['major']!;
    final formula = _str(scInfo['formula']);
    final timbre = mod.timbre;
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
    final pStart = _clampi(lo - MusicTheory.posMod(lo, 12), 36, 60);
    final pEnd =
        _clampi(math.max(pStart + 16, hi + (12 - MusicTheory.posMod(hi, 12)) % 12), 60, 84);
    final hint = (customHint != null && customHint.isNotEmpty)
        ? customHint
        : 'Scale step pattern: $formula. Follow each note cleanly across the octaves!';
    final ex = <String, dynamic>{
      'type': 'scale_play',
      'instrument_id': instrumentId,
      'scale_id': scaleId,
      'prompt': prompt,
      'hint': hint,
      'target_midis': List<int>.from(notes),
      'piano_start_midi': pStart,
      'piano_end_midi': pEnd,
      'start_fret': startFret,
      'num_frets': numFrets,
      'prefer_flats': pf,
      'timbre': timbre,
    };
    if (keySignature != null && keySignature.isNotEmpty) {
      ex['key_signature'] = keySignature;
    }
    return ex;
  }

  // ===========================================================================
  // Multi-Octave Progression Generators (2+ Octaves, Ledger Lines, Grand Staff, Compound Intervals)
  // ===========================================================================

  static List<_Ex> _genMultiOctRangeExplorer(String instrumentId, String timbre, int home) {
    switch (instrumentId) {
      case MusicTheory.instrumentViolin:
        return [
          _makeBowedEx(MusicTheory.instrumentViolin, [55, 59, 62, 67, 71, 74, 79],
              'All 4 Strings Crossing: G3 -> B3 -> D4 -> G4 -> B4 -> D5 -> G5 (2 full octaves!)',
              false, 72,
              keySignature: 'G',
              customHint: 'Float your bow arm smoothly across G, D, A & E strings across 2 full octaves!'),
          _makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73, 74, 76, 78, 80, 81],
              'High A & E String Climb: A4 up to high A5!', false, 74,
              keySignature: 'A'),
          _makeBowedEx(MusicTheory.instrumentViolin, [76, 78, 79, 81, 83, 84],
              '3rd Position Peak: Climb up the E string to C6!', false, 70,
              keySignature: 'G',
              customHint: 'Shift lightly into 3rd position on the E string up to sparkling High C6!'),
        ];
      case MusicTheory.instrumentCello:
        return [
          _makeBowedEx(MusicTheory.instrumentCello, [36, 40, 43, 48, 52, 55, 60],
              'All 4 Strings Crossing: C2 -> E2 -> G2 -> C3 -> E3 -> G3 -> C4 (2 full octaves!)',
              false, 66,
              keySignature: 'C',
              customHint: 'Sink warm arm weight into deep C2 and lighten smoothly as you cross up to C4!'),
          _makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54, 55, 57, 59, 60, 62],
              'D & A String Climb: D3 up to D4!', false, 68,
              keySignature: 'G'),
          _makeBowedEx(MusicTheory.instrumentCello, [57, 59, 60, 62, 64, 65],
              '4th Position Intro: Shift up the A string to F4!', false, 64,
              keySignature: 'C',
              customHint: 'Anchor your thumb cleanly at the neck heel as you shift into 4th position!'),
        ];
      case MusicTheory.instrumentGuitar:
        return [
          _makeScalePlayEx(MusicTheory.instrumentGuitar, [40, 45, 50, 55, 59, 64, 67, 69],
              'Across All 6 Strings (E2 -> A4, Frets 0–5): Over 2 octaves!', 'major',
              startFret: 1,
              numFrets: 7,
              customHint: 'Walk across all 6 strings from Low E2 up to A4 (over 2 full octaves)!'),
          _makeScalePlayEx(
              MusicTheory.instrumentGuitar,
              [45, 48, 50, 52, 55, 57, 60, 62, 64, 67, 69],
              'Up-the-Neck Position 5 (Frets 5–8): 2-Octave A Minor Pentatonic!',
              'pentatonic',
              startFret: 5,
              numFrets: 5,
              customHint: 'Position 5 Box (Frets 5–8): 2-Octave A Minor Pentatonic (A – C – D – E – G)!'),
          _makeEarNoteEx(69, [45, 57, 64, 69], 'guitar'),
        ];
      case MusicTheory.instrumentUkulele:
        return [
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 62, 64, 65, 67, 69, 71, 72, 74, 76],
              'Extended Ukulele Climb (C4 -> E5, Frets 0–7)!', 'major',
              startFret: 1, numFrets: 7, keySignature: 'C'),
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [69, 71, 72, 74, 76, 77, 79, 81],
              'High-Neck Ukulele (Frets 5–12): A4 up to high A5!', 'minor',
              startFret: 5, numFrets: 8, keySignature: 'Am'),
          _makeEarNoteEx(76, [64, 69, 72, 76], 'ukulele'),
        ];
      case MusicTheory.instrumentFlute:
        return [
          _makeWindBrassEx(MusicTheory.instrumentFlute, [60, 62, 64, 65, 67, 69, 71, 72],
              'Lower Flute Register (C4 -> C5): Warm, relaxed downward airstream!',
              keySignature: 'C',
              customHint: 'Keep your air slow and warm from Low C4 up to middle C5!'),
          _makeWindBrassEx(MusicTheory.instrumentFlute, [72, 74, 76, 77, 79, 81, 83, 84],
              'Upper Flute Register (C5 -> C6): Focused faster air up to soaring High C6!',
              keySignature: 'C',
              customHint: 'Focus a crisp, faster airstream across the lip plate as you climb to C6!'),
          _makeWindBrassEx(MusicTheory.instrumentFlute, [60, 67, 72, 79, 84, 79, 72, 67, 60],
              'Full 2-Octave Flute Register Bridge (C4 – G4 – C5 – G5 – C6 and back)!',
              keySignature: 'C',
              customHint: 'Adjust air speed cleanly on every octave leap across C4–C6!'),
        ];
      case MusicTheory.instrumentDizi:
        return [
          _makeWindBrassEx(MusicTheory.instrumentDizi, [69, 71, 73, 74, 76, 78, 79, 81],
              'Lower Bamboo Register (A4 -> A5): Gentle breath with full 6-hole seals!',
              keySignature: 'D',
              customHint: 'Seal all 6 holes cleanly for Low Sol (A4) and lift smoothly up to A5!'),
          _makeWindBrassEx(MusicTheory.instrumentDizi, [81, 83, 85, 86, 88, 90, 91, 93],
              'Upper Overblow Register (A5 -> A6): Bright focused bamboo airstream!',
              keySignature: 'D',
              customHint: 'Focus faster air across the blow hole to sing clearly up to High A6!'),
          _makeWindBrassEx(MusicTheory.instrumentDizi, [69, 74, 81, 86, 93, 86, 81, 74, 69],
              'Full 2-Octave Bamboo Dizi Span (A4 – D5 – A5 – D6 – A6 and home)!',
              keySignature: 'D',
              customHint: 'Transition seamlessly between gentle breath and overblow across A4–A6!'),
        ];
      case MusicTheory.instrumentTrumpet:
        return [
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 60, 62, 63, 65, 67, 69, 70],
              'Lower-Middle Bb Trumpet Register (Bb3 -> Bb4): Warm, open brass tone!',
              preferFlats: true,
              keySignature: 'Bb',
              customHint: 'Start relaxed on Open Bb3 (0) and climb smoothly with warm air to Bb4 (0)!'),
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, [65, 67, 69, 70, 72, 74, 75, 77],
              'Upper Brass Register Climb (F4 -> Concert F5): Firm corners & fast air!',
              preferFlats: true,
              keySignature: 'Bb',
              customHint: 'Support every upper note with faster air — keep your lips supple, never jammed!'),
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 65, 70, 74, 77, 74, 70, 65, 58],
              'Extended Bb Trumpet Partial Sweep (Bb3 – F4 – Bb4 – D5 – F5 and back)!',
              preferFlats: true,
              keySignature: 'Bb',
              customHint: 'Feel each brass harmonic partial lock cleanly from Concert Bb3 up to F5!'),
        ];
      case MusicTheory.instrumentVoice:
        final pr = _appPersonalVocalRange();
        final isCal = pr['calibrated'] == true;
        final calLo = isCal ? _toInt(pr['low'], home - 3) : math.max(43, home - 3);
        final calHi = isCal ? _toInt(pr['high'], home + 14) : home + 14;
        final vRoot = isCal
            ? _resolveVocalHome(_appVocalRangeId(),
                requiredUpwardSpan: math.min(12, math.max(0, calHi - calLo)))
            : home;
        final lowStart = isCal
            ? (vRoot - 3 >= calLo ? vRoot - 3 : calLo)
            : (math.max(43, vRoot - 3) >= vRoot ? math.max(36, vRoot - 2) : math.max(43, vRoot - 3));
        final climb = <int>[
          if (lowStart < vRoot) lowStart,
          vRoot,
          for (final d in const [4, 7, 12])
            if (vRoot + d <= calHi) vRoot + d,
        ];
        if (isCal && calHi > climb.last && calHi - climb.last >= 2) {
          climb.add(calHi);
        }
        final peakNote = math.min(vRoot + 14, calHi);
        final peakPhrase = <int>[
          vRoot,
          for (final d in const [4, 7, 12])
            if (vRoot + d <= calHi) vRoot + d,
        ];
        if (peakNote > peakPhrase.last) {
          final beforePeak = peakPhrase.last;
          peakPhrase
            ..add(peakNote)
            ..add(beforePeak);
        } else if (peakPhrase.length >= 2) {
          peakPhrase.add(peakPhrase[peakPhrase.length - 2]);
        }
        final descPhrase = climb.reversed.toList();
        return [
          _makeMicMelodyEx(climb,
              'Register Bridge: Warm low ${_fn(climb.first)} up to high ${_fn(climb.last)}!', 'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(peakPhrase,
              'Extended Head Voice Peak: Reach cleanly up to ${_fn(peakNote)}!', 'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(descPhrase,
              'Smooth Extended Descending Glide (${_fn(descPhrase.first)} → ${_fn(descPhrase.last)})!',
              'voice',
              tonicMidi: vRoot),
        ];
      case MusicTheory.instrumentPiano:
        // Piano: 2-Octave C3-C5 & High C4-C6 exact-octave navigation!
        return [
          _makePianoFindEx(48, 'Find Low C3 (Left-Hand Bass Octave) on the 2-Octave Piano!',
              false, 48, 72, true),
          _makePianoFindEx(60, 'Now jump up to Middle C4!', false, 48, 72, true),
          _makePianoFindEx(72, 'Now leap to High C5 (top of the 2-Octave keyboard)!', false, 48,
              72, true),
          _makePianoFindEx(55, 'Find Bass G3 in the lower octave!', false, 48, 72, true),
          _makePianoFindEx(84, 'High Treble Explorer: Find High C6 (2 octaves above Middle C)!',
              false, 60, 84, true),
        ];
      default:
        final mod = InstrumentRegistry.getModule(instrumentId);
        final pf = mod.preferFlats;
        final sr = mod.sprintRange;
        final lo = _clampi(sr.min, 36, 72);
        final hi = _clampi(sr.max, lo + 7, 86);
        final mid = lo + (hi - lo) ~/ 2;
        final octTop = math.min(hi, lo + 12);
        final dname = mod.displayName;
        final clef = mod.defaultClef;
        if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
          return [
            _makeMicNoteEx(
                lo, '$dname Low Register: Hold ${_fn(lo, preferFlats: pf)} steady!', timbre,
                tonicMidi: lo, preferFlats: pf),
            _makeMicNoteEx(
                mid, '$dname Middle Register: Hold ${_fn(mid, preferFlats: pf)} steady!', timbre,
                tonicMidi: lo, preferFlats: pf),
            _makeMicNoteEx(octTop,
                '$dname Upper Register: Hold ${_fn(octTop, preferFlats: pf)} steady!', timbre,
                tonicMidi: lo, preferFlats: pf),
            _makeMicMelodyEx([lo, lo + 4, lo + 7, octTop],
                '$dname Range Explorer: Climb from ${_fn(lo, preferFlats: pf)} to ${_fn(octTop, preferFlats: pf)}!',
                timbre,
                tonicMidi: lo),
            _makeMicMelodyEx(
                [octTop, lo + 7, lo + 4, lo], '$dname Smooth Descending Glide!', timbre,
                tonicMidi: lo),
          ];
        }
        return [
          _makeScalePlayEx(instrumentId, [lo, lo + 2, lo + 4, lo + 7, octTop],
              '$dname Range Explorer (${_fn(lo, preferFlats: pf)} – ${_fn(hi, preferFlats: pf)}): Climb cleanly!',
              'major',
              preferFlats: pf,
              customHint: 'Connect low, middle, and upper notes smoothly across your range!'),
          _makeMicNoteEx(lo, '$dname Low-Range Target: Match ${_fn(lo, preferFlats: pf)}!', timbre,
              preferFlats: pf),
          _makeMicNoteEx(mid, '$dname Mid-Range Target: Match ${_fn(mid, preferFlats: pf)}!', timbre,
              preferFlats: pf),
          _makeMicNoteEx(
              octTop, '$dname Upper-Range Target: Match ${_fn(octTop, preferFlats: pf)}!', timbre,
              preferFlats: pf),
          _makeEarNoteEx(hi, [lo, lo + 4, mid, hi], timbre, clef, pf),
        ];
    }
  }

  static List<_Ex> _genMultiOct2octScales(String instrumentId, String timbre, int home) {
    switch (instrumentId) {
      case MusicTheory.instrumentViolin:
        return [
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(55, 'major', false, 2),
              'Violin 2-Octave G Major Scale (G3 -> G5 across all 4 strings!)', false, 76,
              keySignature: 'G'),
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(57, 'minor', false, 2),
              'Violin 2-Octave A Natural Minor Scale (A3 -> A5)!', true, 78,
              keySignature: 'Am'),
          _makeBowedEx(MusicTheory.instrumentViolin,
              [55, 59, 62, 67, 71, 74, 79, 74, 71, 67, 62, 59, 55],
              '2-Octave G Major Arpeggio (Up & Down)!', true, 76,
              keySignature: 'G',
              customHint: 'Cross strings smoothly across G – B – D – G – B – D – G and back home!'),
        ];
      case MusicTheory.instrumentCello:
        return [
          _makeBowedEx(MusicTheory.instrumentCello, _scale(36, 'major', false, 2),
              'Cello 2-Octave C Major Scale (C2 -> C4 across all 4 strings!)', false, 70,
              keySignature: 'C'),
          _makeBowedEx(MusicTheory.instrumentCello, _scale(43, 'major', false, 2),
              'Cello 2-Octave G Major Scale (G2 -> G4)!', true, 72,
              keySignature: 'G'),
          _makeBowedEx(MusicTheory.instrumentCello,
              [36, 40, 43, 48, 52, 55, 60, 55, 52, 48, 43, 40, 36],
              '2-Octave C Major Arpeggio (Up & Down)!', true, 70,
              keySignature: 'C',
              customHint: 'Connect the resonant 2-octave C Major arpeggio smoothly across all 4 strings!'),
        ];
      case MusicTheory.instrumentGuitar:
        return [
          _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(40, 'minor', false, 2),
              'Guitar 2-Octave E Natural Minor Scale (E2 -> E4, all 6 strings!)', 'minor',
              startFret: 1, numFrets: 5, keySignature: 'Em'),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(43, 'major', false, 2),
              'Guitar 2-Octave G Major Scale (G2 -> G4, Frets 1–7)!', 'major',
              startFret: 1, numFrets: 7, keySignature: 'G'),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, [40, 43, 47, 52, 55, 59, 64],
              '2-Octave E Minor Arpeggio across all 6 strings!', 'minor',
              startFret: 1,
              numFrets: 5,
              keySignature: 'Em',
              customHint: 'Arpeggio pattern (1 – b3 – 5): Outline E – G – B across 2 octaves!'),
        ];
      case MusicTheory.instrumentUkulele:
        return [
          _makeScalePlayEx(MusicTheory.instrumentUkulele,
              [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79],
              'Extended Ukulele C Major (C4 -> G5, Frets 0–10)!', 'major',
              startFret: 1, numFrets: 10, keySignature: 'C'),
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 64, 67, 72, 76, 79],
              'Extended C Major Arpeggio (1.5 Octaves up the neck)!', 'major',
              startFret: 1,
              numFrets: 10,
              keySignature: 'C',
              customHint: 'Arpeggio pattern (1 – 3 – 5): Climb cleanly up the A string to Fret 10 (G5)!'),
          _makeMajorMinorEx(72, 'major', 'ukulele'),
        ];
      case MusicTheory.instrumentFlute:
        return [
          _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(60, 'major', false, 2),
              'Flute 2-Octave C Major Scale (C4 -> C6)!',
              keySignature: 'C',
              customHint: 'Scale pattern: W–W–H–W–W–W–H. Shift smoothly to faster air at D5!'),
          _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(62, 'major', false, 2),
              'Flute 2-Octave D Major Scale (D4 -> D6 — watch F# & C#)!',
              keySignature: 'D',
              customHint: 'Keep F# and C# bright and accurate across both flute registers!'),
          _makeWindBrassEx(MusicTheory.instrumentFlute, [60, 64, 67, 72, 76, 79, 84],
              'Flute 2-Octave C Major Arpeggio (C4 – E4 – G4 – C5 – E5 – G5 – C6)!',
              keySignature: 'C',
              customHint: 'Keep your airstream unbroken across each soaring arpeggio leap!'),
        ];
      case MusicTheory.instrumentDizi:
        return [
          _makeWindBrassEx(MusicTheory.instrumentDizi, _scale(69, 'minor', false, 2),
              'Dizi 2-Octave A Natural Minor Scale (A4 -> A6)!',
              keySignature: 'Am',
              customHint: 'Begin with all 6 bamboo holes sealed on A4 and transition smoothly into overblow at A5!'),
          _makeWindBrassEx(MusicTheory.instrumentDizi, _scale(74, 'major', false, 1),
              'Dizi Home-Octave D Major Scale (D5 -> D6) with Crisp F# & C#!',
              keySignature: 'D',
              customHint: 'Scale pattern: W–W–H–W–W–W–H in Key of D (2♯)!'),
          _makeWindBrassEx(MusicTheory.instrumentDizi, [69, 74, 78, 81, 86, 90, 93],
              'Dizi Extended Arpeggio Sweep (A4 – D5 – F#5 – A5 – D6 – F#6 – A6)!',
              keySignature: 'D',
              customHint: 'Use focused, agile breath shifts across the wide arpeggio leaps into High A6!'),
        ];
      case MusicTheory.instrumentTrumpet:
        return [
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(53, 'major', false, 2),
              'Trumpet 2-Octave Concert F Major Scale (F3 -> F5)!',
              preferFlats: true,
              keySignature: 'F',
              customHint: 'Start warm on low Concert F3 (Valves 1–3) and climb smoothly with steady air to F5 (Open 0)!'),
          _makeWindBrassEx(MusicTheory.instrumentTrumpet,
              [58, 60, 62, 63, 65, 67, 69, 70, 72, 74, 75, 77],
              'Extended Concert Bb Major Scale (Bb3 -> F5, 1.5 Octaves)!',
              preferFlats: true,
              keySignature: 'Bb',
              customHint: 'Keep Bb and Eb centered in Key of Bb as you climb past Bb4 up to Concert F5!'),
          _makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 62, 65, 70, 74, 77],
              'Extended Concert Bb Major Arpeggio (Bb3 – D4 – F4 – Bb4 – D5 – F5)!',
              preferFlats: true,
              keySignature: 'Bb',
              customHint: 'Support every brass arpeggio leap with firm corners and bright, steady air!'),
        ];
      case MusicTheory.instrumentVoice:
        final pr = _appPersonalVocalRange();
        final isCal = pr['calibrated'] == true;
        final calLo = isCal ? _toInt(pr['low'], home) : home;
        final calHi = isCal ? _toInt(pr['high'], home + 16) : home + 16;
        final vRoot = isCal
            ? _resolveVocalHome(_appVocalRangeId(),
                requiredUpwardSpan: math.min(12, math.max(0, calHi - calLo)))
            : home;
        final maxPeak = isCal ? calHi : (vRoot + 16);
        final sc = <int>[
          for (final m in [..._scale(vRoot, 'major', false, 1), vRoot + 14, vRoot + 16])
            if (m >= calLo && m <= maxPeak) m,
        ];
        final arp = <int>[
          for (final m in [vRoot, vRoot + 4, vRoot + 7, vRoot + 12, vRoot + 16])
            if (m >= calLo && m <= maxPeak) m,
        ];
        if (isCal && arp.length < 5 && vRoot - 5 >= calLo) {
          arp.insert(0, vRoot - 5);
        }
        if (isCal && arp.length < 4 && maxPeak > arp.last) {
          arp.add(maxPeak);
        }
        final desc = <int>[
          for (final m in [
            vRoot + 12,
            vRoot + 11,
            vRoot + 9,
            vRoot + 7,
            vRoot + 5,
            vRoot + 4,
            vRoot + 2,
            vRoot,
          ])
            if (m >= calLo && m <= maxPeak) m,
        ];
        final descTitle = (desc.first - desc.last) >= 12
            ? 'Full Descending Octave Control'
            : 'Smooth Descending Scale Control';
        return [
          _makeMicMelodyEx(arp,
              'Extended Arpeggio Climb (${_fn(arp.first)} → ${_fn(arp.last)})!', 'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(sc,
              'Extended Major Scale (${_fn(sc.first)} → ${_fn(sc.last)})!', 'voice',
              tonicMidi: vRoot),
          _makeMicMelodyEx(desc,
              '$descTitle (${_fn(desc.first)} → ${_fn(desc.last)})!', 'voice',
              tonicMidi: vRoot),
        ];
      case MusicTheory.instrumentPiano:
        // Piano 2-Octave Scales & Arpeggios!
        return [
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(48, 'major', false, 2),
              '2-Octave C Major Scale (C3 -> C5 across Bass & Treble!)', 'major',
              keySignature: 'C'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(55, 'major', false, 2),
              '2-Octave G Major Scale (G3 -> G5 — watch F# in both octaves!)', 'major',
              keySignature: 'G'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, [48, 52, 55, 60, 64, 67, 72],
              '2-Octave C Major Arpeggio (C3–E3–G3–C4–E4–G4–C5)!', 'major',
              keySignature: 'C',
              customHint: 'Arpeggio pattern (1 – 3 – 5): Cross your thumb cleanly under on C4!'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(57, 'minor', false, 2),
              '2-Octave A Natural Minor Scale (A3 -> A5)!', 'minor',
              keySignature: 'Am'),
        ];
      default:
        final mod = InstrumentRegistry.getModule(instrumentId);
        final pf = mod.preferFlats;
        final sr = mod.sprintRange;
        final dname = mod.displayName;
        final majRoot = mod.getScaleRootMidi('major', twoOctave: true);
        final minRoot = mod.getScaleRootMidi('minor', twoOctave: true);
        final majOcts = (sr.max - majRoot) >= 24 ? 2 : 1;
        final minOcts = (sr.max - minRoot) >= 24 ? 2 : 1;
        final majSc = _scale(majRoot, 'major', false, majOcts);
        final minSc = _scale(minRoot, 'minor', false, minOcts);
        final arp = <int>[majRoot, majRoot + 4, majRoot + 7, majRoot + 12];
        if (majRoot + 19 <= sr.max) {
          arp.add(majRoot + 16);
          arp.add(majRoot + 19);
        }
        final minArp = <int>[minRoot, minRoot + 3, minRoot + 7, minRoot + 12];
        if (minRoot + 19 <= sr.max) {
          minArp.add(minRoot + 15);
          minArp.add(minRoot + 19);
        }
        if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
          return [
            _makeMicMelodyEx(majSc, '$dname Extended Major Scale!', timbre, tonicMidi: majRoot),
            _makeMicMelodyEx(arp, '$dname Extended Major Arpeggio!', timbre, tonicMidi: majRoot),
            _makeMicMelodyEx(minSc, '$dname Extended Minor Scale!', timbre, tonicMidi: minRoot),
            _makeMicMelodyEx(minArp, '$dname Extended Minor Arpeggio!', timbre, tonicMidi: minRoot),
          ];
        }
        return [
          _makeScalePlayEx(instrumentId, majSc,
              '$dname ${_nn(majRoot, preferFlats: pf)} Major Scale (${majOcts == 2 ? '2 Octaves' : 'Full Range'})!',
              'major',
              preferFlats: pf),
          _makeScalePlayEx(instrumentId, arp, '$dname Extended Major Arpeggio!', 'major',
              preferFlats: pf,
              customHint: 'Arpeggio pattern (1 – 3 – 5): Outline each chord tone cleanly!'),
          _makeScalePlayEx(instrumentId, minSc,
              '$dname ${_nn(minRoot, preferFlats: pf)} Natural Minor Scale!', 'minor',
              preferFlats: pf),
          _makeScalePlayEx(instrumentId, minArp, '$dname Extended Minor Arpeggio!', 'minor',
              preferFlats: pf,
              customHint: 'Minor arpeggio pattern (1 – b3 – 5): Keep every interval even and clear!'),
        ];
    }
  }

  static List<_Ex> _genStaffLedgerAndGrand(
      String instrumentId, String timbre, bool includeGrand) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final useGrand = includeGrand && mod.supportsGrandStaff;
    final pf = mod.preferFlats;
    final staffOffset = mod.writtenStaffMidiOffset;
    var items = <Map<String, dynamic>>[];

    if (useGrand) {
      // Piano Grand Staff + ledger lines (zero spoiler in Ex 5!)
      items = [
        {
          'midi': 48,
          'clef': 'grand',
          'prompt': 'Grand Staff (2-Octave Reading): Name this Bass-staff note!'
        },
        {
          'midi': 72,
          'clef': 'grand',
          'prompt': 'Grand Staff (2-Octave Reading): Name this high Treble-staff note!'
        },
        {
          'midi': 81,
          'clef': 'grand',
          'prompt':
              'Grand Staff + Ledger Lines: Identify this high note above the Treble staff!'
        },
        {
          'midi': 43,
          'clef': 'grand',
          'prompt':
              'Grand Staff (Low Bass): Name this low note on the bottom line of Bass Clef!'
        },
        {
          'midi': 84,
          'clef': 'grand',
          'prompt':
              'Grand Staff Boss: Identify this soaring note two ledger lines above the Treble staff!'
        },
      ];
    } else if (includeGrand && mod.defaultClef == 'bass') {
      // Cello (Bass Clef ledger lines strictly in C2..G4 = 36..67)
      items = [
        {
          'midi': 36,
          'clef': 'bass',
          'prompt': 'Bass Ledger Lines Below: Identify this deep open-string note 2 ledger lines under Bass Clef!'
        },
        {
          'midi': 40,
          'clef': 'bass',
          'prompt': 'Bass Ledger Line Below: Which low C-string note sits 1 ledger line below Bass Clef?'
        },
        {
          'midi': 60,
          'clef': 'bass',
          'prompt': 'Bass Ledger Line Above: Which bright note sits on the first ledger line above Bass Clef?'
        },
        {
          'midi': 64,
          'clef': 'bass',
          'prompt': 'High Cello Ledger Lines: Identify this 4th-position note 2 ledger lines above Bass Clef!'
        },
        {
          'midi': 67,
          'clef': 'bass',
          'prompt': 'Bass Ledger Boss: Name this soaring note 3 ledger lines above the Bass staff!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentGuitar) {
      // Guitar 8vb (sounding 40..76 -> drawn at +12 on Treble clef: 52..88)
      items = [
        {
          'midi': 45,
          'clef': 'treble',
          'prompt': 'Guitar Treble (8vb) Ledger Lines Below: Name this low note 2 ledger lines under Treble!'
        },
        {
          'midi': 48,
          'clef': 'treble',
          'prompt': 'Guitar Treble (8vb) Ledger Line: Identify this note on the 1st ledger line below Treble!'
        },
        {
          'midi': 67,
          'clef': 'treble',
          'prompt': 'Guitar Upper Treble (8vb): Which note sits right above the top Treble line?'
        },
        {
          'midi': 69,
          'clef': 'treble',
          'prompt': 'Guitar High Ledger Line (8vb): Name this note on the 1st ledger line above Treble!'
        },
        {
          'midi': 72,
          'clef': 'treble',
          'prompt': 'Guitar Ledger Boss (8vb): Identify this high note 2 ledger lines above the Treble staff!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentUkulele) {
      // Ukulele Treble range 60..81
      items = [
        {
          'midi': 60,
          'clef': 'treble',
          'prompt': 'Ukulele Low Ledger Line: Name this open-string note 1 ledger line below Treble!'
        },
        {
          'midi': 62,
          'clef': 'treble',
          'prompt': 'Ukulele Below the Staff: Which note hangs just under the bottom Treble line?'
        },
        {
          'midi': 77,
          'clef': 'treble',
          'prompt': 'Ukulele High Treble: Name this note on the top line of the Treble staff!'
        },
        {
          'midi': 79,
          'clef': 'treble',
          'prompt': 'Ukulele Above the Staff: Which high fret note sits right on top of the Treble staff?'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt': 'Ukulele Ledger Boss: Identify this high note on the 1st ledger line above Treble!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentViolin) {
      // Violin Treble range 55..84
      items = [
        {
          'midi': 55,
          'clef': 'treble',
          'prompt': 'Violin Low G-String Ledger: Identify this note tucked under the 2nd ledger line below Treble!'
        },
        {
          'midi': 57,
          'clef': 'treble',
          'prompt': 'Violin Low Ledger Lines: Which note sits on the 2nd ledger line below Treble?'
        },
        {
          'midi': 60,
          'clef': 'treble',
          'prompt': 'Violin Ledger Line Below: Name this note on the 1st ledger line under Treble!'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt': 'Violin High Ledger Line: Identify this E-string note on the 1st ledger line above Treble!'
        },
        {
          'midi': 84,
          'clef': 'treble',
          'prompt': 'Violin 3rd-Position Boss: Name this soaring note 2 ledger lines above Treble!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentFlute) {
      // Flute Treble range 60..84
      items = [
        {
          'midi': 60,
          'clef': 'treble',
          'prompt': 'Flute Low Ledger Line: Name this footjoint note on the 1st ledger line below Treble!'
        },
        {
          'midi': 62,
          'clef': 'treble',
          'prompt': 'Flute Low Register: Which note sits right below the bottom Treble line?'
        },
        {
          'midi': 79,
          'clef': 'treble',
          'prompt': 'Flute Upper Register: Name this note sitting right above the top Treble line!'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt': 'Flute High Ledger Line: Identify this bright note on the 1st ledger line above Treble!'
        },
        {
          'midi': 84,
          'clef': 'treble',
          'prompt': 'Flute Ledger Boss: Identify this soaring note 2 ledger lines above the Treble staff!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentDizi) {
      // Dizi Treble range 69..93 (upper register ledger lines!)
      items = [
        {
          'midi': 79,
          'clef': 'treble',
          'prompt': 'Dizi Upper Staff: Name this note resting right on top of the Treble staff!'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt': 'Dizi Overblow Ledger Line: Identify this note on the 1st ledger line above Treble!'
        },
        {
          'midi': 83,
          'clef': 'treble',
          'prompt': 'Dizi High Register: Which note sits just above the 1st upper ledger line?'
        },
        {
          'midi': 86,
          'clef': 'treble',
          'prompt': 'Dizi High Overblow: Name this bright note just above the 2nd upper ledger line!'
        },
        {
          'midi': 88,
          'clef': 'treble',
          'prompt': 'Dizi Ledger Boss: Identify this soaring note 3 ledger lines above the Treble staff!'
        },
      ];
    } else if (includeGrand && instrumentId == MusicTheory.instrumentTrumpet) {
      // Trumpet Treble range 52..82
      items = [
        {
          'midi': 55,
          'clef': 'treble',
          'prompt': 'Trumpet Low Ledger Lines: Name this deep brass note tucked under the 2nd ledger line below Treble!'
        },
        {
          'midi': 57,
          'clef': 'treble',
          'prompt': 'Trumpet Low Register: Which note sits on the 2nd ledger line below Treble?'
        },
        {
          'midi': 60,
          'clef': 'treble',
          'prompt': 'Trumpet Ledger Line Below: Identify this note on the 1st ledger line under Treble!'
        },
        {
          'midi': 79,
          'clef': 'treble',
          'prompt': 'Trumpet Upper Register: Name this bright note sitting right above the top Treble line!'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt': 'Trumpet High Ledger Boss: Identify this note on the 1st ledger line above Treble!'
        },
      ];
    } else {
      // Theory Lab 2 (`staff_ledger_lines`) or custom module fallback
      items = [
        {
          'midi': 57,
          'clef': 'treble',
          'prompt':
              'Ledger Lines Below Treble: Which low note sits 2 ledger lines under Treble?'
        },
        {
          'midi': 81,
          'clef': 'treble',
          'prompt':
              'Ledger Lines Above Treble: Which high note sits on the first ledger line above Treble?'
        },
        {
          'midi': 84,
          'clef': 'treble',
          'prompt':
              'High Treble Ledger Line: Identify this soaring note 2 ledger lines above the Treble staff!'
        },
        {
          'midi': 36,
          'clef': 'bass',
          'prompt':
              'Ledger Lines Below Bass: Which deep note sits 2 ledger lines under Bass Clef?'
        },
        {
          'midi': 64,
          'clef': 'bass',
          'prompt': 'Ledger Lines Above Bass: Which note climbs 2 ledger lines above the Bass staff?'
        },
      ];
    }

    const allChoices = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
    final exs = <_Ex>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final m = _toInt(it['midi']);
      final cl = _str(it['clef']);
      final staffM = cl == 'treble' && includeGrand ? m + staffOffset : m;
      final useOctaveChoices = useGrand;
      final correct = useOctaveChoices
          ? _fn(m, preferFlats: pf)
          : _nn(m, preferFlats: pf);
      final choices = <String>[correct];
      final oct = (m / 12.0).floor() - 1;
      for (final c in allChoices) {
        final cand = useOctaveChoices ? '$c$oct' : c;
        if (cand != correct && choices.length < 4) choices.add(cand);
      }
      var shift = (i + 1 + m) % choices.length;
      if (shift == 0 && i.isOdd) shift = 1;
      final rotated = _rotate(choices, shift);
      exs.add(<String, dynamic>{
        'type': 'multiple_choice',
        'prompt': _str(it['prompt']),
        'hint': 'Count step-by-step from the top/bottom staff line onto each ledger line!',
        'staff_clef': cl,
        'staff_midis': <int>[staffM],
        'force_black_ink': true,
        'prefer_flats': pf,
        'audio_note': m,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correct),
      });
    }
    if (useGrand && instrumentId == MusicTheory.instrumentPiano) {
      exs.add(_makeStaffPlayPhraseEx(
        MusicTheory.instrumentPiano,
        'piano',
        'bass',
        'C',
        '4/4',
        [48, 50, 52, 53, 55, 48],
        [1.0, 1.0, 1.0, 1.0, 1.0, 2.0],
        'Hands-On Bass Clef Phrase: Read & play C3 – D3 – E3 – F3 – G3 – C3!',
        'C3 sits in Bass Space 2, D3 on the middle line, then E3, F3, and G3 climb up — play it with your left hand!',
      ));
    }
    return exs;
  }

  static List<_Ex> _genWideIntervals(String instrumentId, String timbre) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final useGrand = mod.supportsGrandStaff;
    final clef = useGrand ? 'grand' : mod.defaultClef;
    final pf = mod.preferFlats;
    final staffOffset = mod.writtenStaffMidiOffset;

    List<List<int>> pairs;
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        pairs = const [
          [55, 9], // Major 6th (G3 -> E4)
          [53, 11], // Major 7th (F3 -> E4)
          [55, 14], // Major 9th (G3 -> A4)
          [48, 16], // Major 10th (C3 -> E4)
          [48, 24], // Double Octave (C3 -> C5)
        ];
      case MusicTheory.instrumentCello:
        pairs = const [
          [43, 9], // G2 -> E3
          [41, 11], // F2 -> E3
          [43, 14], // G2 -> A3
          [36, 16], // C2 -> E3
          [36, 24], // C2 -> C4
        ];
      case MusicTheory.instrumentGuitar:
        pairs = const [
          [43, 9], // G2 -> E3 (written G3 -> E4)
          [48, 11], // C3 -> B3 (written C4 -> B4)
          [45, 14], // A2 -> B3 (written A3 -> B4)
          [43, 16], // G2 -> B3 (written G3 -> B4)
          [40, 24], // E2 -> E4 (written E3 -> E5)
        ];
      case MusicTheory.instrumentUkulele:
        pairs = const [
          [60, 9], // C4 -> A4
          [60, 11], // C4 -> B4
          [60, 14], // C4 -> D5
          [60, 16], // C4 -> E5
          [60, 19], // C4 -> G5 (Perfect 12th — fits Ukulele 60..81!)
        ];
      case MusicTheory.instrumentViolin:
        pairs = const [
          [62, 9], // D4 -> B4
          [60, 11], // C4 -> B4
          [62, 14], // D4 -> E5
          [55, 16], // G3 -> B4
          [55, 24], // G3 -> G5
        ];
      case MusicTheory.instrumentFlute:
        pairs = const [
          [62, 9], // D4 -> B4
          [60, 11], // C4 -> B4
          [62, 14], // D4 -> E5
          [60, 16], // C4 -> E5
          [60, 24], // C4 -> C6
        ];
      case MusicTheory.instrumentDizi:
        pairs = const [
          [74, 9], // D5 -> B5
          [74, 11], // D5 -> C#6
          [74, 14], // D5 -> E6
          [74, 16], // D5 -> F#6
          [69, 24], // A4 -> A6
        ];
      case MusicTheory.instrumentTrumpet:
        pairs = const [
          [58, 9], // Bb3 -> G4
          [58, 11], // Bb3 -> A4
          [58, 14], // Bb3 -> C5
          [58, 16], // Bb3 -> D5
          [53, 24], // F3 -> F5
        ];
      default:
        final sr = mod.sprintRange;
        final lo = sr.min;
        final span = sr.max - sr.min;
        pairs = [
          [lo, math.min(9, span)],
          [lo, math.min(11, span)],
          [lo, math.min(14, span)],
          [lo, math.min(16, span)],
          [lo, span >= 24 ? 24 : (span >= 19 ? 19 : math.min(12, span))],
        ];
    }

    const simpleWidePool = [8, 9, 10, 11, 12];
    const compoundPool = [12, 14, 16, 19, 24];
    final staffLabel = useGrand ? 'Grand Staff' : '${_cap(clef)} Staff';
    final exs = <_Ex>[];
    for (var i = 0; i < pairs.length; i++) {
      final root = pairs[i][0];
      final semi = pairs[i][1];
      final correctName = MusicTheory.intervalName(semi);
      final poolSemis = semi > 12 ? compoundPool : simpleWidePool;
      final choices = <String>[correctName];
      for (final s in poolSemis) {
        final nm = MusicTheory.intervalName(s);
        if (nm != correctName && choices.length < 4) choices.add(nm);
      }
      final shift = (i + 1 + (semi ~/ 2)) % choices.length;
      final rotated = _rotate(choices, shift);
      final ex = <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': isVoice
            ? 'Wide & Compound Interval! Listen closely — what musical leap is this?'
            : 'Wide & Compound Interval! Listen & read the $staffLabel — what jump is this?',
        'hint': _intervalKidHint(
            semi, 'Compare to 1 Octave (12 semitones) or 2 Octaves (24 semitones)!'),
        'audio_melody': <int>[root, root + semi],
        'prefer_flats': pf,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correctName),
      };
      if (!isVoice) {
        ex['staff_clef'] = clef;
        ex['staff_midis'] = <int>[root + staffOffset, root + semi + staffOffset];
      }
      exs.add(ex);
    }
    return exs;
  }

  // ===========================================================================
  // Pop Music Bootcamp Generators (4-Chord Formula, Grooves, 7th/Sus/Inversions, Capo & Transposition)
  // ===========================================================================

  static List<_Ex> _genPopFourChordFormula(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final chordTimbre = _chordQuizTimbre(timbre);

    final voiceCal = isVoice ? _calibratedVocalBounds() : null;
    final voiceRoot = isVoice && voiceCal != null
        ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(9, voiceCal.span))
        : home;
    final int voiceAvail = isVoice && voiceCal != null ? math.max(0, voiceCal.max - voiceRoot) : 12;

    final teachCard = <String, dynamic>{
      'title': 'The 4-Chord Pop Formula: I – V – vi – IV',
      'body':
          'Hundreds of hit pop songs use the same 4-chord recipe! UPPERCASE numbers (I, IV, V) are bright Major chords (C, F, G), while lowercase (vi) is a warm Minor chord (Am).',
      if (!isVoice) 'clef': mod.defaultClef,
      'midis': isBass
          ? <int>[48, 52, 55]
          : (isVoice && voiceCal != null
              ? <int>[
                  voiceRoot,
                  voiceRoot + math.min(4, voiceAvail),
                  voiceRoot + math.min(7, voiceAvail),
                ]
              : <int>[60, 64, 67]),
      'key_signature': 'C',
      'time_signature': '4/4',
      'rhythm_symbol': '',
      'timbre': chordTimbre,
    };

    final exs = <_Ex>[
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "In Pop Music's Nashville Number System, why is 'vi' written in lowercase while 'I', 'IV', and 'V' are UPPERCASE?",
        'hint': 'Look at C, F, G (bright Major) vs. Am (cozy Minor)!',
        'audio_chord': isBass
            ? <int>[57, 60, 64]
            : (isVoice && voiceCal != null
                ? <int>[
                    voiceRoot,
                    voiceRoot + math.min(3, voiceAvail),
                    voiceRoot + math.min(7, voiceAvail),
                  ]
                : <int>[69, 72, 76]),
        'timbre': chordTimbre,
        'choices': <String>[
          'Lowercase means play quieter',
          'Lowercase = Minor chord, UPPERCASE = Major chord!',
          'Lowercase means skip that bar',
        ],
        'correct_index': 1,
        'teach_card': teachCard,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'In the key of C Major, which 4 chords are the famous Pop Chorus progression I – V – vi – IV?',
        'hint': 'Count up C(1), D(2), E(3), F(4), G(5), A(6)!',
        'audio_chord': isBass
            ? <int>[48, 52, 55]
            : (isVoice && voiceCal != null
                ? <int>[
                    voiceRoot,
                    voiceRoot + math.min(4, voiceAvail),
                    voiceRoot + math.min(7, voiceAvail),
                  ]
                : <int>[60, 64, 67]),
        'timbre': chordTimbre,
        'choices': <String>['C – D – E – F', 'Am – Bm – Cm – Dm', 'C – G – Am – F'],
        'correct_index': 2,
      },
    ];
    if (const [
      MusicTheory.instrumentPiano,
      MusicTheory.instrumentGuitar,
      MusicTheory.instrumentUkulele,
    ].contains(instrumentId)) {
      exs.add(_makeChordProgressionEx(instrumentId, 'pop_classic'));
      exs.add(_makeChordProgressionEx(instrumentId, 'campfire'));
      if (instrumentId == MusicTheory.instrumentPiano) {
        exs.add(_makeStaffPlayPhraseEx(
          MusicTheory.instrumentPiano,
          'piano',
          'bass',
          'C',
          '4/4',
          [48, 55, 57, 53, 48],
          [1.0, 1.0, 1.0, 1.0, 2.0],
          'Left-Hand Pop Bassline (Bass Clef): Read & play C3 – G3 – A3 – F3 – C3!',
          'Read the I – V – vi – IV roots in Bass Clef: Space 2 (C3), Space 4 (G3), Top Line (A3), Line 4 (F3), then home to C3!',
        ));
      }
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [72, 71, 69, 65, 67, 72],
          'Pop Chorus Hook on Violin (over I – V – vi – IV)!', true, 92,
          keySignature: 'C',
          customHint: 'Play this catchy pop chorus hook cleanly over C – G – Am – F!'));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 43, 45, 41, 48],
          'Pop Bassline on Cello (C – G – A – F -> C)!', true, 84,
          keySignature: 'C',
          customHint: 'Anchor the pop band with resonant bass roots C3 – G2 – A2 – F2 -> C3!'));
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      final List<int> voiceHook;
      if (voiceAvail >= 9) {
        voiceHook = [voiceRoot + 7, voiceRoot + 7, voiceRoot + 9, voiceRoot + 7, voiceRoot + 4];
      } else if (voiceAvail >= 7) {
        voiceHook = [voiceRoot + 4, voiceRoot + 4, voiceRoot + 7, voiceRoot + 4, voiceRoot + 2];
      } else {
        voiceHook = [
          voiceRoot,
          voiceRoot + math.min(2, voiceAvail),
          voiceRoot + math.min(4, voiceAvail),
          voiceRoot + math.min(2, voiceAvail),
          voiceRoot,
        ];
      }
      exs.add(_makeMicMelodyEx(voiceHook,
          'Sing this catchy Pop Chorus hook (${_fn(voiceHook.first)} – ${_fn(voiceHook[2])})!',
          'voice',
          tonicMidi: voiceRoot));
    } else {
      final dname = mod.displayName;
      final rootM = mod.getScaleRootMidi('major', twoOctave: false);
      final hook = <int>[rootM + 7, rootM + 7, rootM + 9, rootM + 7, rootM + 4];
      final hookKey = _echoKeyForRoot(rootM);
      final hookFlats =
          mod.preferFlats || hookKey == 'Bb' || hookKey == 'F' || hookKey == 'Eb';
      if (isVoice) {
        exs.add(_makeMicMelodyEx(hook, '$dname: Play this catchy Pop Chorus hook!', timbre,
            tonicMidi: rootM));
      } else {
        exs.add(_makeStaffPlayPhraseEx(
          instrumentId,
          timbre,
          mod.defaultClef,
          hookKey,
          '4/4',
          hook,
          [0.5, 0.5, 1.0, 1.0, 1.0],
          'Pop Chorus Hook on $dname (over I – V – vi – IV)!',
          'Read & play this catchy pop hook over the 4-chord progression!',
          hookFlats,
        ));
      }
    }
    return exs;
  }

  static List<_Ex> _genPopGroovesStrumming(String instrumentId) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (mod.supportsCapo) {
      return [
        _tap('Pop Backbeat Pulse: Lock into beats 1, 2, 3, 4 & (the modern pop lift)!',
            'Four steady hits plus a quick upbeat bounce right before the next bar!', 92,
            [0.0, 1.0, 2.0, 3.0, 3.5]),
        _tap('THE ISLAND STRUM (D – D U – U D U): Tap the #1 acoustic pop rhythm!',
            'Notice the sneaky rest on Beat 3 — tap 1, 2-and, (rest 3), and-4-and!', 86,
            [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]),
        _tap('Upbeat Synth-Pop Bounce (1, 2-and, 3, 4-and)!',
            'Feel that bouncy pop chorus energy!', 96, [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]),
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'Why does the Island Strum (D – D U – U D U) sound so groovy in pop songs?',
          'hint': 'Watch what happens on Beat 3!',
          'choices': <String>[
            'It has no tempo',
            'Skipping Beat 3 creates a catchy syncopated bounce!',
            'You only play one note',
          ],
          'correct_index': 1,
        },
      ];
    }

    if (instrumentId == MusicTheory.instrumentPiano) {
      return [
        _tap('Piano Pop Pulse: LH Bass on 1 & 3, RH Comping lifting on 4-and!',
            'Four steady beats plus a bright upbeat push right before the next bar!', 92,
            [0.0, 1.0, 2.0, 3.0, 3.5]),
        _tap('Syncopated Pop Comping Groove (1, 2-and, rest 3, and-4-and)!',
            'Leave Beat 3 open and push your RH chord onto the off-beats for modern pop bounce!',
            86, [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]),
        _tap('Upbeat Pop Piano Bounce (1, 2-and, 3, 4-and)!',
            'Lock left-hand bass with bouncy right-hand pop chords!', 96,
            [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]),
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'What gives a syncopated Pop Piano comping groove its catchy bounce?',
          'hint': 'Notice what happens when your right hand anticipates Beat 3 on the off-beat!',
          'choices': <String>[
            'Playing without any tempo',
            'Holding one note for 16 beats',
            'Anticipating Beat 3 on the off-beat creates a lively syncopated bounce!',
          ],
          'correct_index': 2,
        },
      ];
    }

    if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      final dname = mod.displayName;
      return [
        _tap('$dname Pop Backbeat: Steady bow strokes on 1, 2, 3, 4-and!',
            'Keep a relaxed bow arm and catch the quick upbeat lift on 4-and!', 92,
            [0.0, 1.0, 2.0, 3.0, 3.5]),
        _tap('Syncopated Pop Bowing Groove (1, 2-and, rest 3, and-4-and)!',
            'Float cleanly across Beat 3 and lean gently into the off-beat accents!', 86,
            [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]),
        _tap('Upbeat String Pop Bounce (1, 2-and, 3, 4-and)!',
            'Feel that crisp pop chorus drive on beats 2 and 4!', 96,
            [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]),
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'How do pop string players lock into a syncopated groove?',
          'hint': 'Think about where the catchy rhythmic lift lands between the main beats!',
          'choices': <String>[
            'Ignoring the drummer completely',
            'Putting light accents on off-beats ("and" beats) while keeping a steady pulse!',
            'Playing only slow whole notes',
          ],
          'correct_index': 1,
        },
      ];
    }

    final dname = mod.displayName;
    return [
      _tap('$dname Pop Backbeat Phrasing: Clean articulation on 1, 2, 3, 4-and!',
          'Keep steady air and crisp tonguing with an upbeat lift on 4-and!', 92,
          [0.0, 1.0, 2.0, 3.0, 3.5]),
      _tap('$dname Syncopated Pop Riff (1, 2-and, rest 3, and-4-and)!',
          'Leave Beat 3 cleanly silent and punch the off-beat bounce right in the pocket!', 86,
          [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]),
      _tap('Upbeat Pop Chorus Bounce (1, 2-and, 3, 4-and)!',
          'Feel that tight pop horn & wind section energy!', 96,
          [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]),
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'What gives a syncopated pop horn or wind riff its catchy bounce?',
        'hint': 'Listen to the space left open on Beat 3!',
        'choices': <String>[
          'Holding one long flat note',
          'Never taking a breath',
          'Accenting off-beats ("and" beats) and leaving rhythmic space on Beat 3!',
        ],
        'correct_index': 2,
      },
    ];
  }

  static List<_Ex> _genPopColorChords(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final chordTimbre = _chordQuizTimbre(timbre);

    var colorTeachCard = <String, dynamic>{
      'title': 'Pop Color Chords: 7ths, Add9 & Sus4',
      'body':
          'Adding one extra sparkle note transforms plain triads into dreamy modern pop chords: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), Cadd9, and floating Dsus4!',
      if (!isVoice) 'clef': isBass ? 'bass' : 'treble',
      'midis': isBass ? <int>[41, 45, 48, 52] : <int>[65, 69, 72, 76],
      'key_signature': 'C',
      'time_signature': '4/4',
      'rhythm_symbol': '',
      'timbre': chordTimbre,
    };

    var exs = <_Ex>[];
    if (instrumentId == MusicTheory.instrumentGuitar) {
      colorTeachCard['body'] =
          'Adding one extra sparkle note transforms plain triads into effortless guitar pop shapes: Fmaj7, Cadd9, Em7, and floating Dsus4!';
      exs = [
        _makeGuitarChordEx('Fmaj7', true),
        _makeGuitarChordEx('Cadd9', true),
        _makeGuitarChordEx('Em7', true),
        _makeGuitarChordEx('Dsus4', true),
      ];
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      colorTeachCard['body'] =
          'Unlock dreamy modern pop ukulele color chords: Am7 (0 fingers!), easy 2-finger Em7, sparkly Cadd9, and lush Fmaj7!';
      exs = [
        _makeUkuleleChordEx('Am7', true),
        _makeUkuleleChordEx('Em7', true),
        _makeUkuleleChordEx('Cadd9', true),
        _makeUkuleleChordEx('Fmaj7', true),
      ];
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      colorTeachCard['title'] = 'Pop Piano Color Chords & Smooth Inversions';
      colorTeachCard['body'] =
          'Add lush 7ths (Fmaj7, Am7) and use 1-finger inversions (G/B, F/C) so your hand glides smoothly without jumping across the keyboard!';
      for (final sym in const ['Fmaj7', 'Am7', 'G_inv', 'F_inv']) {
        final ch = MusicTheory.pianoChords[sym];
        if (ch == null) continue;
        final dispSym = _str(ch['symbol']).isNotEmpty ? _str(ch['symbol']) : sym;
        final name = _str(ch['name']);
        final label = name.contains(dispSym) ? name : '$name ($dispSym)';
        exs.add(<String, dynamic>{
          'type': 'piano_chord_build',
          'prompt': 'Pop Piano Voicing: Build $label!',
          'hint': _str(ch['hint']),
          'chord_symbol': dispSym,
          'target_midis': List<int>.from((ch['midis'] as List?) ?? const []),
          'show_guide': true,
          'timbre': 'piano',
        });
      }
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      colorTeachCard['title'] = 'Pop 7th Arpeggios: Fmaj7, Am7 & G7';
      colorTeachCard['body'] =
          'Outline lush 4-note pop chords note by note on Violin: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), and energetic G7 (G–B–D–F)!';
      exs = [
        _makeBowedEx(MusicTheory.instrumentViolin, [65, 69, 72, 76],
            'Pop Fmaj7 Arpeggio on Violin (F – A – C – E)!', false, 76,
            keySignature: 'C',
            customHint: 'Arpeggio (1–3–5–7): Float smoothly across D, A, and E strings!'),
        _makeBowedEx(MusicTheory.instrumentViolin, [69, 72, 76, 79],
            'Pop Am7 Arpeggio on Violin (A – C – E – G)!', false, 76,
            keySignature: 'C',
            customHint: 'Watch Low-2nd finger C5 on A string and G5 on E string!'),
        _makeBowedEx(MusicTheory.instrumentViolin, [67, 71, 74, 77],
            'Pop G7 Tension Arpeggio (G – B – D – F)!', true, 78,
            keySignature: 'C',
            customHint: 'Hear how the 7th note (F5) creates bright pop pull back to C!'),
      ];
    } else if (instrumentId == MusicTheory.instrumentCello) {
      colorTeachCard['title'] = 'Pop 7th Arpeggios on Cello: Fmaj7, Am7 & G7';
      colorTeachCard['body'] =
          'Outline lush 4-note pop chords in Bass Clef: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), and warm G7 (G–B–D–F)!';
      exs = [
        _makeBowedEx(MusicTheory.instrumentCello, [41, 45, 48, 52],
            'Pop Fmaj7 Arpeggio on Cello (F – A – C – E)!', false, 72,
            keySignature: 'C',
            customHint: 'Arpeggio (1–3–5–7): Connect F2 – A2 – C3 – E3 with rich warm tone!'),
        _makeBowedEx(MusicTheory.instrumentCello, [45, 48, 52, 55],
            'Pop Am7 Arpeggio on Cello (A – C – E – G)!', false, 72,
            keySignature: 'C',
            customHint: 'Keep smooth, resonant bow crossings from G string to D string!'),
        _makeBowedEx(MusicTheory.instrumentCello, [43, 47, 50, 53],
            'Pop G7 Arpeggio on Cello (G – B – D – F)!', true, 74,
            keySignature: 'C',
            customHint: 'Feel how the 7th (F3) wants to resolve smoothly home to C!'),
      ];
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      colorTeachCard = <String, dynamic>{
        'title': 'Pop 7th Arpeggios & Melodic Hooks (Flute)',
        'body':
            'Play dreamy 4-note pop 7th arpeggios note by note on Flute: Fmaj7 (F4–A4–C5–E5) and warm Am7 (A4–C5–E5–G5)!',
        'clef': 'treble',
        'midis': <int>[65, 69, 72, 76],
        'key_signature': 'C',
        'time_signature': '4/4',
        'rhythm_symbol': '',
        'timbre': 'flute',
      };
      exs = [
        _makeWindBrassEx(MusicTheory.instrumentFlute, [65, 69, 72, 76],
            'Flute Pop Fmaj7 Arpeggio (F4 – A4 – C5 – E5)!',
            keySignature: 'C',
            customHint: 'Arpeggio (1–3–5–7): Connect F4 – A4 – C5 – E5 with warm, steady breath!'),
        _makeWindBrassEx(MusicTheory.instrumentFlute, [69, 72, 76, 79],
            'Flute Pop Am7 Arpeggio (A4 – C5 – E5 – G5)!',
            keySignature: 'C',
            customHint: 'Focus your airstream gently as you climb into high E5 and G5!'),
        _makeMajorMinorEx(65, 'major', 'flute'),
      ];
    } else if (instrumentId == MusicTheory.instrumentDizi) {
      colorTeachCard = <String, dynamic>{
        'title': 'Pop 7th Arpeggios & Melodic Hooks (Dizi)',
        'body':
            'Play shimmering 4-note pop 7th arpeggios on Key-of-D Bamboo Dizi: Dmaj7 (D5–F#5–A5–C#6) and warm Bm7 (B4–D5–F#5–A5)!',
        'clef': 'treble',
        'midis': <int>[74, 78, 81, 85],
        'key_signature': 'D',
        'time_signature': '4/4',
        'rhythm_symbol': '',
        'timbre': 'dizi',
      };
      exs = [
        _makeWindBrassEx(MusicTheory.instrumentDizi, [74, 78, 81, 85],
            'Dizi Pop Dmaj7 Arpeggio (D5 – F#5 – A5 – C#6)!',
            keySignature: 'D',
            customHint: 'Arpeggio (1–3–5–7): Flow cleanly into overblow for bright A5 and C#6!'),
        _makeWindBrassEx(MusicTheory.instrumentDizi, [71, 74, 78, 81],
            'Dizi Pop Bm7 Arpeggio (B4 – D5 – F#5 – A5)!',
            keySignature: 'D',
            customHint: 'Seal your lower holes cleanly on B4 and climb evenly up to A5!'),
        _makeMajorMinorEx(74, 'major', 'dizi'),
      ];
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      colorTeachCard = <String, dynamic>{
        'title': 'Pop 7th Arpeggios & Horn Hooks (Bb Trumpet)',
        'body':
            'Outline lush modern pop 7th chords in Concert Bb: Bbmaj7 (Bb3–D4–F4–A4) and soulful Cm7 (C4–Eb4–G4–Bb4)!',
        'clef': 'treble',
        'midis': <int>[58, 62, 65, 69],
        'key_signature': 'Bb',
        'prefer_flats': true,
        'time_signature': '4/4',
        'rhythm_symbol': '',
        'timbre': 'trumpet',
      };
      exs = [
        _makeWindBrassEx(MusicTheory.instrumentTrumpet, [58, 62, 65, 69],
            'Trumpet Pop Bbmaj7 Arpeggio (Bb3 – D4 – F4 – A4)!',
            preferFlats: true,
            keySignature: 'Bb',
            customHint: 'Arpeggio (1–3–5–7): Connect Bb3 (0) – D4 (1–2) – F4 (0) – A4 (2) with golden tone!'),
        _makeWindBrassEx(MusicTheory.instrumentTrumpet, [60, 63, 67, 70],
            'Trumpet Pop Cm7 Arpeggio (C4 – Eb4 – G4 – Bb4)!',
            preferFlats: true,
            keySignature: 'Bb',
            customHint: 'Arpeggio (1–b3–5–b7): Keep steady air across C4 – Eb4 – G4 – Bb4!'),
        _makeMajorMinorEx(58, 'major', 'trumpet'),
      ];
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      final voiceCal = _calibratedVocalBounds();
      final vRoot = voiceCal != null
          ? _resolveVocalHome(_appVocalRangeId(), requiredUpwardSpan: math.min(11, voiceCal.span))
          : home;
      final int avail = voiceCal != null ? math.max(0, voiceCal.max - vRoot) : 12;
      final List<int> majArp = avail >= 11
          ? <int>[vRoot, vRoot + 4, vRoot + 7, vRoot + 11]
          : <int>[vRoot, vRoot + math.min(4, avail), vRoot + math.min(7, avail), vRoot + math.min(4, avail)];
      final List<int> minArp = avail >= 10
          ? <int>[vRoot, vRoot + 3, vRoot + 7, vRoot + 10]
          : <int>[vRoot, vRoot + math.min(3, avail), vRoot + math.min(7, avail), vRoot + math.min(3, avail)];
      colorTeachCard['midis'] = majArp;
      exs = [
        _makeMicMelodyEx(
            majArp,
            avail >= 11
                ? 'Sing a dreamy Pop Major 7th Arpeggio (${_fn(majArp.first)} – ${_fn(majArp.last)})!'
                : 'Sing a dreamy Pop Major Color Arpeggio (${_fn(majArp.first)} – ${_fn(majArp[2])})!',
            'voice',
            tonicMidi: vRoot),
        _makeMicMelodyEx(
            minArp,
            avail >= 10
                ? 'Sing a smooth Pop Minor 7th Arpeggio (${_fn(minArp.first)} – ${_fn(minArp.last)})!'
                : 'Sing a smooth Pop Minor Color Arpeggio (${_fn(minArp.first)} – ${_fn(minArp[2])})!',
            'voice',
            tonicMidi: vRoot),
        _makeMajorMinorEx(vRoot, 'major', 'voice'),
      ];
    } else {
      final dname = mod.displayName;
      final pf = mod.preferFlats;
      final sr = mod.sprintRange;
      final rootC = _clampi(mod.getScaleRootMidi('major', twoOctave: false), sr.min,
          math.max(sr.min, sr.max - 11));
      if (isVoice) {
        exs = [
          _makeMicMelodyEx([rootC, rootC + 4, rootC + 7, rootC + 11],
              '$dname: Dreamy Pop Major 7th Arpeggio!', timbre,
              tonicMidi: rootC),
          _makeMicMelodyEx([rootC, rootC + 3, rootC + 7, rootC + 10],
              '$dname: Smooth Pop Minor 7th Arpeggio!', timbre,
              tonicMidi: rootC),
          _makeMajorMinorEx(rootC, 'major', timbre),
        ];
      } else {
        exs = [
          _makeScalePlayEx(instrumentId, [rootC, rootC + 4, rootC + 7, rootC + 11],
              '$dname Pop Major 7th Arpeggio!', 'major',
              preferFlats: pf,
              customHint: 'Arpeggio (1–3–5–7): Outline each sparkling chord tone cleanly!'),
          _makeScalePlayEx(instrumentId, [rootC, rootC + 3, rootC + 7, rootC + 10],
              '$dname Pop Minor 7th Arpeggio!', 'minor',
              preferFlats: pf,
              customHint: 'Minor 7th arpeggio (1–b3–5–b7): Keep every leap smooth and resonant!'),
          _makeMajorMinorEx(rootC, 'major', timbre),
        ];
      }
    }
    if (exs.isNotEmpty) exs[0]['teach_card'] = colorTeachCard;
    return exs;
  }

  static List<_Ex> _genPopKeysAndCapo(String instrumentId, String timbre) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final chordTimbre = _chordQuizTimbre(timbre);

    // Guitar: Capo + Key-of-G shapes (rotated MCQ choices)
    if (instrumentId == MusicTheory.instrumentGuitar) {
      return [
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'A hit pop song is in Key of D Major (2 semitones higher than C). Where do you put a Guitar Capo to play easy Key of C shapes?',
          'hint':
              'Every fret on a guitar raises the pitch by 1 semitone! C -> C# (1) -> D (2)!',
          'audio_melody': <int>[60, 62],
          'timbre': 'guitar',
          'choices': <String>['Capo Fret 5', 'Capo Fret 2', 'Capo Fret 7'],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              "You're playing I – V – vi – IV in Key of G Major instead of C Major. What are the 4 chords now?",
          'hint': 'Count up the G Major scale: G(1), A(2), B(3), C(4), D(5), E(6)!',
          'audio_chord': <int>[67, 71, 74],
          'timbre': 'guitar',
          'choices': <String>['G – A – B – C', 'D – A – Bm – G', 'G – D – Em – C'],
          'correct_index': 2,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'A singer says a pop song is too high for their voice! What should you do?',
          'hint':
              'You can move the entire chord progression to a lower key while keeping the same Roman numerals!',
          'audio_melody': <int>[67, 60],
          'timbre': 'guitar',
          'choices': <String>[
            'Play twice as fast',
            'Transpose the song DOWN to a comfortable key',
            'Only play drum beats',
          ],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'A song is in Bb Major (3 semitones above G). If you put a Guitar Capo on Fret 3, which easy chord shapes do you play?',
          'hint': 'G + 3 frets = G# (1) -> A (2) -> Bb (3)!',
          'audio_chord': <int>[70, 74, 77],
          'timbre': 'guitar',
          'choices': <String>[
            'All barre chords',
            'Only open strings',
            'Easy Key of G shapes (G – D – Em – C)!',
          ],
          'correct_index': 2,
        },
      ];
    }

    // Ukulele: Ukulele Capo + Key-of-C/G shapes (ZERO "Guitar Capo" wording!)
    if (instrumentId == MusicTheory.instrumentUkulele) {
      return [
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'A hit pop song is in Key of D Major (2 semitones higher than C). Where do you clip a Ukulele Capo to play easy Key of C shapes?',
          'hint':
              'Every fret on your Ukulele raises the pitch by 1 semitone: C -> C# (1) -> D (2)!',
          'audio_melody': <int>[60, 62],
          'timbre': 'ukulele',
          'choices': <String>['Capo Fret 5', 'Capo Fret 2', 'Capo Fret 7'],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              "You're playing I – V – vi – IV in Key of G Major instead of C Major on Ukulele. What are the 4 chords now?",
          'hint': 'Count up the G Major scale: G(1), A(2), B(3), C(4), D(5), E(6)!',
          'audio_chord': <int>[67, 71, 74],
          'timbre': 'ukulele',
          'choices': <String>['G – A – B – C', 'D – A – Bm – G', 'G – D – Em – C'],
          'correct_index': 2,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'A singer says a pop song is too high for their voice! What should you do?',
          'hint':
              'Move the song down to a lower key (or lower your Ukulele Capo) while keeping the same Roman numerals!',
          'audio_melody': <int>[67, 60],
          'timbre': 'ukulele',
          'choices': <String>[
            'Play twice as fast',
            'Transpose the song DOWN to a comfortable key',
            'Only strum muted strings',
          ],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'A pop song is in Bb Major (3 semitones above G). If you clip a Ukulele Capo on Fret 3, which breezy chord shapes do you play?',
          'hint': 'G + 3 frets = G# (1) -> A (2) -> Bb (3)!',
          'audio_chord': <int>[70, 74, 77],
          'timbre': 'ukulele',
          'choices': <String>[
            'Only open strings',
            'Easy Key of G shapes (G – D – Em – C)!',
            'Retune down an entire octave',
          ],
          'correct_index': 1,
        },
      ];
    }

    // Trumpet: Concert vs. Written Bb Transposition quizzes (NO Capo/Barre chords!)
    if (instrumentId == MusicTheory.instrumentTrumpet) {
      return [
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'Your pop band jams in Concert Bb Major. Which Written key do you read on a Bb Trumpet?',
          'hint':
              'Bb Trumpet is written 1 whole step (2 semitones) HIGHER than Concert Pitch: Bb + 2 = C!',
          'audio_melody': <int>[58, 62, 65, 70],
          'prefer_flats': true,
          'timbre': 'trumpet',
          'choices': <String>[
            'Written F Major (1♭)',
            'Written C Major (0 sharps or flats!)',
            'Written G Major (1♯)',
          ],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'Your band calls a song in Concert C Major. Reading 1 whole step higher on Bb Trumpet puts you in which Written key?',
          'hint': 'C + 1 whole step (2 semitones) = D Major (2 sharps: F# & C#)!',
          'audio_melody': <int>[60, 62, 64, 67],
          'timbre': 'trumpet',
          'choices': <String>[
            'Written Bb Major (2♭)',
            'Written Eb Major (3♭)',
            'Written D Major (2♯)',
          ],
          'correct_index': 2,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt': 'A singer says a pop song is too high for their voice! What should the band do?',
          'hint':
              'Moving the entire progression down to a lower key keeps the exact same melody & Roman numerals!',
          'audio_melody': <int>[65, 58],
          'prefer_flats': true,
          'timbre': 'trumpet',
          'choices': <String>[
            'Play twice as fast',
            'Transpose the song DOWN to a comfortable key',
            'Play only open-valve notes',
          ],
          'correct_index': 1,
        },
        <String, dynamic>{
          'type': 'multiple_choice',
          'prompt':
              'In Concert Bb Major (a classic horn key!), which 4 chords form the I – V – vi – IV pop progression?',
          'hint': 'Count up Concert Bb Major: Bb(1), C(2), D(3), Eb(4), F(5), G(6)!',
          'audio_chord': <int>[58, 62, 65],
          'prefer_flats': true,
          'timbre': 'piano',
          'choices': <String>[
            'Bb – C – D – Eb',
            'C – G – Am – F',
            'Bb – F – Gm – Eb',
          ],
          'correct_index': 2,
        },
      ];
    }

    // Piano / Violin / Cello / Flute / Dizi (and other non-capo instruments):
    // Key Signature & Transposition quizzes — ZERO Capo or Barre-chord questions!
    // Bass chords shifted -12 for Cello so all pitches stay <= 67!
    final dStep = isBass ? <int>[48, 50] : <int>[60, 62];
    final gChord = isBass ? <int>[55, 59, 62] : <int>[67, 71, 74];
    final downStep = isBass ? <int>[55, 48] : <int>[67, 60];
    final fChord = isBass ? <int>[53, 57, 60] : <int>[65, 69, 72];
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'A hit pop song transposes from Key of C Major UP 2 semitones into Key of D Major. Which sharps belong to D Major?',
        'hint': 'D Major has 2 sharps — F# and C# — so every melody note shifts up 1 whole step!',
        'audio_melody': dStep,
        'timbre': timbre,
        'choices': <String>[
          'No sharps or flats',
          '2 sharps (F# and C#)',
          '2 flats (Bb and Eb)',
        ],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "You're playing I – V – vi – IV in Key of G Major (1♯) instead of C Major. What are the 4 chords now?",
        'hint': 'Count up the G Major scale: G(1), A(2), B(3), C(4), D(5), E(6)!',
        'audio_chord': gChord,
        'timbre': chordTimbre,
        'choices': <String>['G – A – B – C', 'D – A – Bm – G', 'G – D – Em – C'],
        'correct_index': 2,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'A singer says a pop song is too high for their voice! What should you do?',
        'hint':
            'You can move the entire melody and chord progression to a lower key while keeping the same Roman numerals!',
        'audio_melody': downStep,
        'timbre': timbre,
        'choices': <String>[
          'Play twice as fast',
          'Transpose the song DOWN to a comfortable key',
          'Only play drum beats',
        ],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'When transposing a pop melody from Key of C Major into Key of F Major (1♭), which note must be lowered to a flat?',
        'hint': 'F Major has 1 flat in its key signature — every B becomes Bb!',
        'audio_chord': fChord,
        'prefer_flats': true,
        'timbre': chordTimbre,
        'choices': <String>[
          'F becomes Fb',
          'C becomes Cb',
          'B becomes Bb (B-Flat!)',
        ],
        'correct_index': 2,
      },
    ];
  }

  // ===========================================================================
  // World Cultural Scales & Wind/Brass Helper
  // ===========================================================================

  static _Ex _makeWindBrassEx(
    String instrumentId,
    List<int> notes,
    String prompt, {
    bool interactiveValves = false,
    String? customHint,
    bool? preferFlats,
    String? keySignature,
  }) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final pf = preferFlats ?? mod.preferFlats;
    var hint =
        'Match each note cleanly with steady breath/air, or tap the diagram to practice fingerings quietly!';
    if (instrumentId == MusicTheory.instrumentDizi) {
      hint =
          'Follow the 6 bamboo finger holes (● closed, ○ open) and watch for Overblow in the bright upper octave!';
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      hint =
          'Press the matching Brass Valves (1, 2, 3) and match your lip buzz partial — or blow into your mic!';
    }
    if (customHint != null && customHint.isNotEmpty) {
      hint = customHint;
    }
    final ex = <String, dynamic>{
      'type': 'wind_brass_play',
      'instrument_id': instrumentId,
      'prompt': prompt,
      'hint': hint,
      'target_midis': List<int>.from(notes),
      'interactive_valves': interactiveValves,
      'prefer_flats': pf,
      'timbre': mod.timbre,
    };
    if (keySignature != null && keySignature.isNotEmpty) {
      ex['key_signature'] = keySignature;
    }
    return ex;
  }

  static String _worldShortName(Map<String, dynamic> ws) => _str(ws['name']).split(' (')[0];

  static const Set<String> _flatWorldScales = {
    'japanese_hirajoshi',
    'indian_bhairav',
    'arabic_hijaz',
    'blues_scale',
  };

  static String _worldQuizHint(String sid) {
    switch (sid) {
      case 'chinese_gong':
        return 'Listen for a serene, flowing 5-note pentatonic sound with zero tense half-steps!';
      case 'japanese_hirajoshi':
        return 'Listen for haunting half-steps paired with wide, meditative open leaps!';
      case 'japanese_yo':
        return 'Listen for a bright, joyful folk pentatonic tune with breezy minor-3rd leaps!';
      case 'indian_bhairav':
        return 'Listen for two dramatic wide augmented-2nd leaps evoking a peaceful sunrise!';
      case 'indian_yaman':
        return 'Listen for a radiant, floating raised 4th (#4) tone like a starlit evening!';
      case 'arabic_hijaz':
        return 'Listen for an expressive 3-semitone leap right between the 2nd and 3rd scale degrees!';
      case 'spanish_flamenco':
        return 'Listen for a fiery rhythmic cadence pulling tightly down by a half-step to home!';
      case 'blues_scale':
        return 'Listen for the crunchy, soulful flattened 5th (b5) between degrees 4 and 5!';
      case 'celtic_dorian':
        return 'Listen for a spirited minor-flavored dance feel brightened by a raised 6th degree!';
      default:
        return 'Listen closely to the scale steps and characteristic leaps of this tradition!';
    }
  }

  static String _voiceWorldStory(String sid, String fallback) {
    switch (sid) {
      case 'chinese_gong':
        return 'The timeless 5-note foundation of Chinese folk song (like Jasmine Flower)! Zero half-steps make every vocal phrase float serenely.';
      case 'japanese_hirajoshi':
        return 'Classic meditative Japanese scale! Haunting half-steps paired with wide open leaps give vocal lines an atmospheric temple glow.';
      case 'japanese_yo':
        return 'Bright, joyful Japanese festival folk scale — buoyant and airy for expressive singing!';
      case 'indian_bhairav':
        return 'One of the oldest Hindustani classical morning ragas! Its two dramatic augmented-2nd leaps evoke a peaceful dawn.';
      case 'indian_yaman':
        return 'A beloved evening raga! The raised #4 (Tivra Ma) gives vocal lines a radiant, floating starlit beauty.';
      case 'arabic_hijaz':
        return 'Iconic Arabic, Turkish & Mediterranean Maqam! That dramatic 3-semitone leap between degrees 2 and 3 creates unmistakable vocal warmth.';
      case 'spanish_flamenco':
        return 'The fiery heart of Andalusian cante jondo vocal music! Feel the dramatic half-step pull from b2 right down to home.';
      case 'blues_scale':
        return 'Born from African-American Blues & Jazz vocal heritage! Lean expressively into the soulful b5 note.';
      case 'celtic_dorian':
        return 'The spirited sound of Irish & Scottish folk ballads! Its bright raised 6th gives melodies a hopeful, adventurous sparkle.';
      default:
        return fallback;
    }
  }

  static List<_Ex> _genWorldScaleLesson(
    List<String> scaleIds,
    String instrumentId,
    String timbre, [
    int home = 60,
    String vocalRangeId = 'soprano',
  ]) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final vocalRange =
        isVoice ? getComfortRange(instrumentId, vocalRangeId: vocalRangeId) : null;
    final exs = <_Ex>[];

    for (final sid in scaleIds) {
      final ws = MusicTheory.worldScales[sid];
      if (ws == null) continue;
      var rootM = _toInt(ws['root_midi'], 60);

      // Fit rootM cleanly into EVERY instrument's authentic playable range!
      switch (instrumentId) {
        case MusicTheory.instrumentGuitar:
          if (rootM >= 60) rootM -= 12;
        case MusicTheory.instrumentUkulele:
          while (rootM < 60) {
            rootM += 12;
          }
        case MusicTheory.instrumentViolin:
          while (rootM < 55) {
            rootM += 12;
          }
        case MusicTheory.instrumentCello:
          while (rootM + 12 > 62) {
            rootM -= 12;
          }
          while (rootM < 36) {
            rootM += 12;
          }
        case MusicTheory.instrumentFlute:
          while (rootM < 60) {
            rootM += 12;
          }
        case MusicTheory.instrumentDizi:
          while (rootM < 69) {
            rootM += 12;
          }
        case MusicTheory.instrumentTrumpet:
          while (rootM < 58) {
            rootM += 12;
          }
        case MusicTheory.instrumentPiano:
          if (sid == 'spanish_flamenco' && rootM == 52) {
            rootM = 64; // Lift Flamenco E3 to clean Treble E4!
          }
        case MusicTheory.instrumentVoice:
          final vr = vocalRange!;
          rootM = _resolveVocalHome(
            vocalRangeId,
            requiredUpwardSpan: math.min(12, vr.span),
          );
          rootM = _clampi(rootM, vr.min, math.max(vr.min, vr.max - math.min(12, vr.span)));
        default:
          if (isBass) {
            while (rootM + 12 > 62) {
              rootM -= 12;
            }
          }
      }

      // Differentiate Spanish Flamenco (#2 in world_hijaz_raga) from Maqam Hijaz (#1)
      // using an authentic Andalusian cante jondo cadence motif instead of repeating
      // the exact same ascending scale intervals!
      final isFlamencoMotif =
          sid == 'spanish_flamenco' && scaleIds.contains('arabic_hijaz');
      final rawMidis = isFlamencoMotif
          ? <int>[
              rootM + 7,
              rootM + 5,
              rootM + 4,
              rootM + 1,
              rootM + 4,
              rootM + 1,
              rootM,
            ]
          : _world(sid, rootM, false);
      final midis = isVoice && vocalRange != null
          ? [for (final m in rawMidis) if (m >= vocalRange.min && m <= vocalRange.max) m]
          : rawMidis;

      // Avoid root-specific letter formulas like "(E – F – G#...)" when transposed or on Voice.
      var formulaText = _str(ws['formula']);
      if (sid == 'spanish_flamenco' &&
          (isVoice || isFlamencoMotif || MusicTheory.posMod(rootM, 12) != 4)) {
        formulaText = isFlamencoMotif
            ? '5 → 4 → 3 → b2 → 3 → b2 → 1 (Cante Jondo Cadence)'
            : '1 – b2 – 3 – 4 – 5 – b6 – b7 – 8';
      }
      final storyText = isVoice
          ? _voiceWorldStory(sid, _str(ws['story']))
          : _str(ws['story']);
      final titleText = isFlamencoMotif
          ? 'Spanish Flamenco Cante Jondo Cadence'
          : _str(ws['name']);
      final prompt = '${_str(ws['culture'])} — $titleText ($formulaText)!';
      final wsHint = '$formulaText — $storyText';
      final pf = mod.preferFlats || _flatWorldScales.contains(sid);

      if (const [
        MusicTheory.instrumentFlute,
        MusicTheory.instrumentDizi,
        MusicTheory.instrumentTrumpet,
      ].contains(instrumentId)) {
        exs.add(_makeWindBrassEx(instrumentId, midis, prompt,
            interactiveValves: false, customHint: wsHint, preferFlats: pf));
      } else if (instrumentId == MusicTheory.instrumentViolin ||
          instrumentId == MusicTheory.instrumentCello) {
        exs.add(_makeBowedEx(instrumentId, midis, prompt, false, 72,
            customHint: wsHint, preferFlats: pf));
      } else if (isVoice) {
        // Keep the full resolved octave scale (never chop 7–8 note scales at 6!)
        exs.add(_makeMicMelodyEx(midis, prompt, timbre,
            tonicMidi: rootM, customHint: wsHint));
      } else if (instrumentId == MusicTheory.instrumentGuitar ||
          instrumentId == MusicTheory.instrumentUkulele) {
        exs.add(_makeScalePlayEx(instrumentId, midis, prompt, 'minor',
            startFret: 1, numFrets: 7, customHint: wsHint, preferFlats: pf));
      } else {
        exs.add(_makeScalePlayEx(instrumentId, midis, prompt, 'minor',
            customHint: wsHint, preferFlats: pf));
      }
    }

    // Add a real cultural listening reflection question with authentic scale distractors & rotated index!
    final firstSid = scaleIds.first;
    final firstWs = MusicTheory.worldScales[firstSid] ??
        MusicTheory.worldScales['chinese_gong']!;
    final correctChoice = '${_str(firstWs['culture'])} (${_worldShortName(firstWs)})';
    final rawChoices = <String>[correctChoice];
    for (final otherSid in MusicTheory.worldScaleOrder) {
      if (otherSid == firstSid || scaleIds.contains(otherSid)) continue;
      final ows = MusicTheory.worldScales[otherSid];
      if (ows == null) continue;
      final cand = '${_str(ows['culture'])} (${_worldShortName(ows)})';
      if (!rawChoices.contains(cand)) rawChoices.add(cand);
      if (rawChoices.length >= 4) break;
    }
    var shift = (firstSid.codeUnitAt(0) + scaleIds.length) % rawChoices.length;
    if (shift == 0) shift = 1;
    final rotated = _rotate(rawChoices, shift);
    exs.add(<String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this cultural phrase! Which musical tradition does it come from?',
      'hint': _worldQuizHint(firstSid),
      'audio_melody': List<int>.from((firstWs['sample_melody'] as List?) ?? const []),
      'timbre': InstrumentRegistry.getModule(_str(firstWs['signature_inst'])).timbre,
      'choices': rotated,
      'correct_index': rotated.indexOf(correctChoice),
    });
    return exs;
  }

  static List<_Ex> _genWorldEarQuiz() {
    const quizIds = [
      'chinese_gong',
      'japanese_hirajoshi',
      'indian_bhairav',
      'spanish_flamenco',
      'blues_scale',
      'celtic_dorian',
    ];
    final exs = <_Ex>[];
    for (var i = 0; i < quizIds.length; i++) {
      final sid = quizIds[i];
      final ws = MusicTheory.worldScales[sid];
      if (ws == null) continue;
      final correct = '${_str(ws['culture'])} — ${_worldShortName(ws)}';
      final choices = <String>[correct];
      for (final otherId in quizIds) {
        if (otherId != sid && choices.length < 4) {
          final ows = MusicTheory.worldScales[otherId];
          if (ows == null) continue;
          choices.add('${_str(ows['culture'])} — ${_worldShortName(ows)}');
        }
      }
      final shift = (i * 2 + 1) % choices.length;
      final rotated = _rotate(choices, shift);
      exs.add(<String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "World Scales Ear Explorer: Listen to this melody & scale — which culture's scale is it?",
        'hint': _worldQuizHint(sid),
        'audio_melody': List<int>.from((ws['sample_melody'] as List?) ?? const []),
        'staff_clef': 'treble',
        'staff_midis': _world(sid),
        'timbre': InstrumentRegistry.getModule(_str(ws['signature_inst'])).timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correct),
      });
    }
    return exs;
  }

  static _Ex _makeMicNoteEx(
    int targetMidi,
    String prompt,
    String timbre, {
    int? tonicMidi,
    bool? preferFlats,
  }) {
    final tmod = InstrumentRegistry.getModuleByTimbre(timbre);
    final isVoiceTimbre = timbre == 'voice' ||
        (tmod != null && tmod.notationMode == MusicTheory.notationPitchBarOnly);
    final hasPitchMeter = tmod == null
        ? (timbre == 'voice' || timbre == 'violin' || timbre == 'cello')
        : tmod.notationMode != MusicTheory.notationStaffOnly;
    final hint = isVoiceTimbre
        ? 'Tap Listen Again, take a relaxed breath, then sing into your mic! Watch the green zone on the Pitch Meter.'
        : (hasPitchMeter
            ? 'Tap Listen Again, then play into your mic! Watch the green zone on the Pitch Meter.'
            : 'Tap Listen Again, then play the target note clearly into your mic (or tap Quiet Room below)!');
    final ex = <String, dynamic>{
      'type': 'mic_pitch_match',
      'prompt': prompt,
      'hint': hint,
      'target_midi': targetMidi,
      'hold_seconds': 0.72,
      'timbre': timbre,
    };
    if (tonicMidi != null) ex['tonic_midi'] = tonicMidi;
    if (preferFlats != null) ex['prefer_flats'] = preferFlats;
    return ex;
  }

  static _Ex _makeMicMelodyEx(
    List<int> midis,
    String prompt,
    String timbre, {
    int? tonicMidi,
    String? customHint,
  }) {
    final ex = <String, dynamic>{
      'type': 'mic_melody_sing',
      'prompt': prompt,
      'hint': (customHint != null && customHint.isNotEmpty)
          ? customHint
          : 'Listen to the melody first, then sing each glowing pitch bar in order!',
      'target_midis': List<int>.from(midis),
      'hold_per_note': 0.55,
      'timbre': timbre,
    };
    if (tonicMidi != null) ex['tonic_midi'] = tonicMidi;
    return ex;
  }

  // ===========================================================================
  // Dedicated Music Theory & Composition Generators
  // ===========================================================================

  static List<_Ex> _genTheorySteps(String timbre) {
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Listen to C -> C# (the very next key with nothing in between). What size step is that?',
        'hint': 'The smallest distance between two adjacent notes is a Half Step (1 semitone)!',
        'audio_melody': <int>[60, 61],
        'timbre': timbre,
        'choices': <String>[
          'Half Step (1 semitone)',
          'Whole Step (2 semitones)',
          'Octave (12 semitones)',
        ],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'What does a Sharp symbol (#) do to a musical note?',
        'hint': 'Think of stepping onto something sharp — you jump UP slightly!',
        'staff_clef': 'treble',
        'staff_midis': <int>[66],
        'audio_note': 66,
        'timbre': timbre,
        'choices': <String>[
          'Raises it by 1 Half Step',
          'Lowers it by 1 Half Step',
          'Makes it twice as fast',
        ],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'What does a Flat symbol (b) do to a musical note?',
        'hint': 'A flat tire goes DOWN slightly — lower by 1 half step!',
        'audio_melody': <int>[64, 63],
        'timbre': timbre,
        'choices': <String>[
          'Raises it by 1 Half Step',
          'Lowers it by 1 Half Step',
          'Repeats it twice',
        ],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many Half Steps equal 1 Whole Step (like C -> D)?',
        'hint': 'C -> C# (1) -> D (2)!',
        'audio_melody': <int>[60, 62],
        'timbre': timbre,
        'choices': <String>['1 Half Step', '2 Half Steps', '4 Half Steps'],
        'correct_index': 1,
      },
    ];
  }

  static List<_Ex> _genTheoryMoods(String timbre) {
    return [
      _makeMajorMinorEx(60, 'major', timbre),
      _makeMajorMinorEx(60, 'minor', timbre),
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Which single note changes C Major (C–E–G) into C Minor (C–Eb–G) to make it sound sad?',
        'hint':
            'Lowering the middle 3rd note by just 1 half-step changes the entire mood!',
        'audio_chord': <int>[60, 63, 67],
        'timbre': _chordQuizTimbre(timbre),
        'choices': <String>['Lowering the 3rd (E -> Eb)', 'Changing C to D', 'Playing louder'],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'If you want to compose a FESTIVE celebration song, which scale & feel works best?',
        'hint': 'Celebrations love bright Major scales and lively bouncy leaps!',
        'audio_melody': <int>[60, 64, 67, 72],
        'timbre': timbre,
        'choices': <String>[
          'Bright Major scale + bouncy leaps',
          'Slow tiny creeping half-steps',
          'One single repeated note',
        ],
        'correct_index': 0,
      },
    ];
  }

  static List<_Ex> _genTheoryTension(String timbre) {
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "Listen to this scale stop right on B (Ti)... Which note feels like 'Home' to finish it?",
        'hint': 'Ti pulls strongly up by a half-step to High Do (C)!',
        'audio_melody': <int>[60, 62, 64, 65, 67, 69, 71],
        'timbre': timbre,
        'choices': <String>['C (Home / Tonic!)', 'F# (Far away)', 'D#'],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': "In songwriting, what is the 'Tonic' (Do) of a key?",
        'hint':
            'Most melodies feel complete and relaxed when they land back on the Tonic!',
        'audio_note': 60,
        'timbre': timbre,
        'choices': <String>[
          "The 'Home' note the song resolves to",
          'The loudest drum',
          'The fastest tempo',
        ],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Listen to this musical phrase ending on G (Sol) then resolving to C (Do). Which feels more finished?',
        'hint': 'Sol asks a musical question; Do gives the peaceful answer!',
        'audio_melody': <int>[64, 65, 67, 60],
        'timbre': timbre,
        'choices': <String>[
          'Ending on Do (C) feels finished!',
          'Ending on Ti feels finished',
          'Neither note matters',
        ],
        'correct_index': 0,
      },
    ];
  }

  static List<_Ex> _genTheoryHarmony(String timbre) {
    final chordTimbre = _chordQuizTimbre(timbre);
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many notes make a standard triad chord (like C – E – G)?',
        'hint': 'Tri-ad means THREE (like triangle or tricycle)!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': chordTimbre,
        'choices': <String>['2 notes', '3 notes', '5 notes'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': "In the key of C Major, which chord is the 'I' (Home) chord?",
        'hint': 'Chord I is always built right on the home note of the key!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': chordTimbre,
        'choices': <String>['C Major', 'G Major', 'A Minor'],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Why do C -> G -> Am -> F sound so awesome together in hundreds of pop songs?',
        'hint':
            'They all live inside the C Major scale and balance bright Major + warm Minor!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': chordTimbre,
        'choices': <String>[
          'They share the C Major scale & blend Major + Minor!',
          'They are random notes',
          'They only use black keys',
        ],
        'correct_index': 0,
      },
    ];
  }

  static String _challengeTip(String challengeId) {
    return _str(CompositionEvaluator.challenges[challengeId]?['theory_tip']);
  }

  static List<_Ex> _genComposeHappySad() {
    return [
      <String, dynamic>{
        'type': 'compose_melody',
        'challenge_id': 'happy',
        'prompt': 'Composition Challenge 1: Create a HAPPY Melody!',
        'hint': _challengeTip('happy'),
      },
      <String, dynamic>{
        'type': 'compose_melody',
        'challenge_id': 'sad',
        'prompt': 'Composition Challenge 2: Now create a SAD Melody!',
        'hint': _challengeTip('sad'),
      },
      _makeMajorMinorEx(60, 'minor', 'piano'),
    ];
  }

  static List<_Ex> _genComposeFestiveSpooky() {
    return [
      <String, dynamic>{
        'type': 'compose_melody',
        'challenge_id': 'festive',
        'prompt': 'Composition Challenge 1: Create a FESTIVE Celebration Melody!',
        'hint': _challengeTip('festive'),
      },
      <String, dynamic>{
        'type': 'compose_melody',
        'challenge_id': 'spooky',
        'prompt': 'Composition Challenge 2: Create a SPOOKY Mystery Melody!',
        'hint': _challengeTip('spooky'),
      },
      <String, dynamic>{
        'type': 'compose_melody',
        'challenge_id': 'free',
        'prompt': 'Songwriter Finale: Compose ANY original melody you love!',
        'hint': _challengeTip('free'),
      },
    ];
  }

  // ===========================================================================
  // SMART DAILY REVIEW (Spaced Repetition) + CALL-AND-RESPONSE "ECHO PLAY" CARDS
  // ===========================================================================
  // skill_concept schema (passed directly to AppState.recordSkillAttempt):
  //   {"concept_id": String, "kind": "note"|"chord"|"interval"|"rhythm"|"vocal"|"echo",
  //    "label": String, "meta": Map}
  // Concept id conventions: note_<midi>, chord_<symbol>, interval_<semis>, rhythm_<id>,
  //   vocal_<midi>, echo_<m1>_<m2>_...

  static const List<Map<String, dynamic>> reviewRhythmPatterns = [
    {
      'id': 'steady_quarters',
      'prompt': 'Tap 4 steady Quarter Beats in time!',
      'hint': 'Tap on beats 1, 2, 3, 4 — nice and even.',
      'bpm': 84,
      'beats': [0.0, 1.0, 2.0, 3.0],
    },
    {
      'id': 'half_notes',
      'prompt': 'Tap two Half Notes (Beat 1 and Beat 3)!',
      'hint': 'Tap on 1, rest on 2, tap on 3, rest on 4.',
      'bpm': 88,
      'beats': [0.0, 2.0],
    },
    {
      'id': 'quarter_quarter_half',
      'prompt': 'Tap Quarter – Quarter – Half (Beats 1, 2, 3)!',
      'hint': 'Tap, tap, hold!',
      'bpm': 88,
      'beats': [0.0, 1.0, 2.0],
    },
    {
      'id': 'double_beat',
      'prompt': 'Tap the Double-Beat Groove: 1, 2, 3-and, 4!',
      'hint': 'Quick double-tap on beat 3!',
      'bpm': 86,
      'beats': [0.0, 1.0, 2.0, 2.5, 3.0],
    },
    {
      'id': 'pop_clap',
      'prompt': 'Pop Clap Pattern: 1, 2-and, 3, 4!',
      'hint': 'Feel the bounce right after beat 2!',
      'bpm': 88,
      'beats': [0.0, 1.0, 1.5, 2.0, 3.0],
    },
  ];

  /// Comfortable playing/singing window for an instrument (Singing honors the
  /// personal calibrated range from AppState when available).
  static MidiRange getComfortRange(String instrumentId, {String vocalRangeId = ''}) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      var rid = vocalRangeId;
      if (rid.isEmpty) rid = _appVocalRangeId();
      final vr = MusicTheory.getVocalRange(rid);
      var vLo = _toInt(vr['min_midi'], 60);
      var vHi = _toInt(vr['max_midi'], 72);
      final pr = _appPersonalVocalRange();
      if (pr['calibrated'] == true) {
        vLo = _toInt(pr['low'], vLo);
        vHi = _toInt(pr['high'], vHi);
        final loV = math.min(vLo, vHi);
        final hiV = math.max(vLo, vHi);
        return MidiRange(loV, hiV);
      }
      final loV = math.min(vLo, vHi);
      final hiV = math.max(math.max(vLo, vHi), loV + 7);
      return MidiRange(loV, hiV);
    }
    final sr = mod.sprintRange;
    final sLo = math.min(sr.min, sr.max);
    var sHi = math.max(sr.min, sr.max);
    if (sHi - sLo < 7) sHi = sLo + 12;
    return MidiRange(sLo, sHi);
  }

  static int _fitMidiIntoRange(int m, MidiRange rng) {
    var out = m;
    var guard = 0;
    while (out < rng.min && guard < 10) {
      out += 12;
      guard += 1;
    }
    while (out > rng.max && guard < 20) {
      out -= 12;
      guard += 1;
    }
    return _clampi(out, rng.min, rng.max);
  }

  // Shifts a whole phrase by octaves (preserving its contour) into the comfortable window.
  static List<int> _fitPhraseIntoRange(List<int> midis, MidiRange rng) {
    final out = <int>[];
    if (midis.isEmpty) return out;
    var lo = midis[0];
    var hi = midis[0];
    for (final m in midis) {
      lo = math.min(lo, m);
      hi = math.max(hi, m);
    }
    var shift = 0;
    var guard = 0;
    while (lo + shift < rng.min && guard < 10) {
      shift += 12;
      guard += 1;
    }
    while (hi + shift > rng.max && lo + shift - 12 >= rng.min && guard < 20) {
      shift -= 12;
      guard += 1;
    }
    for (final m in midis) {
      var shifted = m + shift;
      if (shifted < rng.min || shifted > rng.max) {
        shifted = _fitMidiIntoRange(shifted, rng);
      }
      out.add(shifted);
    }
    return out;
  }

  static const List<int> _blackPcs = [1, 3, 6, 8, 10];

  static int _diatonicStepBelow(int m) {
    final pc = MusicTheory.posMod(m, 12);
    if (pc == 0 || pc == 5 || _blackPcs.contains(pc)) return m - 1;
    return m - 2;
  }

  static int _diatonicStepAbove(int m) {
    final pc = MusicTheory.posMod(m, 12);
    if (pc == 4 || pc == 11 || _blackPcs.contains(pc)) return m + 1;
    return m + 2;
  }

  static int _reviewRoot(String instrumentId, String vocalRangeId, MidiRange rng) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final hiRoot = math.max(rng.min, rng.max - 7);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      final homeV = _resolveVocalHome(vocalRangeId);
      return _clampi(homeV, rng.min, hiRoot);
    }
    return _clampi(_getFirstOctaveRoot(instrumentId, 60), rng.min, hiRoot);
  }

  static Map<String, dynamic> _makeSkillConcept(String conceptId, String kind, String label,
      [Map<String, dynamic> meta = const <String, dynamic>{}]) {
    return <String, dynamic>{
      'concept_id': conceptId,
      'kind': kind,
      'label': label,
      'meta': deepCopyMap(meta),
    };
  }

  // Guided Curriculum "Ear-to-Instrument Echo" lesson: 4 progressive Call-and-Response cards
  // (2-note step -> 3-note stepwise motif -> 3-note triad arpeggio -> 4-note melody phrase),
  // anchored on the active instrument's comfortable home root (or the singer's vocal range).
  // Card 0 carries a Teach-First micro-card; Voice cards NEVER carry a staff "clef" (3-Tier Policy).
  static List<_Ex> _genEarEchoPlay(String instrumentId, [String vocalRangeId = 'soprano']) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final rng = getComfortRange(instrumentId, vocalRangeId: vocalRangeId);
    final root = _reviewRoot(instrumentId, vocalRangeId, rng);
    final sc = _scale(root, 'major', false);
    while (sc.length < 8) {
      sc.add(root + 12);
    }
    final verb = isVoice ? 'sing' : 'play';
    final where = isVoice ? 'with your voice' : 'on your ${mod.displayName}';

    final plans = <Map<String, dynamic>>[
      {
        'notes': <int>[sc[0], sc[1]],
        'prompt': 'Echo 1: Step Up! Listen to 2 notes, then $verb them back $where!',
        'hint':
            'The 2nd note is one small step HIGHER than the first (Do → Re). Picture a tiny stair going up!',
      },
      {
        'notes': <int>[sc[2], sc[1], sc[0]],
        'prompt': 'Echo 2: Walk Down Home! Listen to 3 stepping notes, then $verb them back!',
        'hint':
            'Three neighbor steps sliding DOWN to home (Mi → Re → Do) — just like Hot Cross Buns!',
      },
      {
        'notes': <int>[sc[0], sc[2], sc[4]],
        'prompt': 'Echo 3: Triad Skips! Listen to 3 notes leaping up, then $verb them back!',
        'hint':
            'These notes SKIP upward (Do → Mi → Sol) — a bright Major triad. Each jump skips one note!',
      },
      {
        'notes': <int>[sc[4], sc[2], sc[1], sc[0]],
        'prompt': 'Echo 4: Melody Phrase! Listen to the 4-note tune, then $verb it back $where!',
        'hint':
            'Starts high, skips down, then steps home (Sol → Mi → Re → Do). Hum it once in your head first!',
      },
    ];

    final out = <_Ex>[];
    for (var i = 0; i < plans.length; i++) {
      final plan = plans[i];
      final pNotes = plan['notes'] as List<int>;
      final ex = _buildEchoPlayEx(
          instrumentId, pNotes, _str(plan['prompt']), _str(plan['hint']), rng);
      ex['echo_stage'] = i;
      // Tonal home (Do) after any octave fitting — used by the Singing "Key Anchor" button.
      final fitted = ex['target_midis'] as List;
      final homeMidi = fitted.isNotEmpty ? root + (_toInt(fitted[0]) - pNotes[0]) : root;
      ex['home_midi'] = homeMidi;
      if (isVoice) {
        ex['tonic_midi'] = homeMidi;
        ex.remove('clef');
      }
      out.add(ex);
    }

    if (out.isNotEmpty) {
      final demo = List<int>.from(out[2]['target_midis'] as List);
      final teach = <String, dynamic>{
        'title': 'Train Your Ear: Listen, Picture the Direction, Then Echo Back!',
        'body':
            'Great musicians copy what they hear! First listen closely, then ask: did the notes go UP, DOWN, or stay the same? Do they STEP to a neighbor or SKIP? Then $verb it right back $where — tap Replay any time!',
        'midis': demo,
        'key_signature': isVoice ? 'C' : _echoKeyForRoot(demo[0]),
        'time_signature': '',
        'rhythm_symbol': '',
        'timbre': timbre,
      };
      if (!isVoice) teach['clef'] = mod.defaultClef;
      out[0]['teach_card'] = teach;
    }
    return out;
  }

  static String _echoKeyForRoot(int rootMidi) {
    const byPc = <int, String>{0: 'C', 7: 'G', 2: 'D', 9: 'A', 5: 'F', 10: 'Bb', 3: 'Eb'};
    final k = byPc[MusicTheory.posMod(rootMidi, 12)] ?? 'C';
    return MusicTheory.keySignatures.containsKey(k) ? k : 'C';
  }

  /// Builds a clean Call-and-Response "Play Back What You Hear" card
  /// (2–4 notes, comfortable range).
  static Map<String, dynamic> generateEchoPlayExercise(
    String instrumentId,
    List<int> midis, {
    String prompt = '',
    String hint = '',
  }) {
    return _buildEchoPlayEx(instrumentId, midis, prompt, hint, getComfortRange(instrumentId));
  }

  static _Ex _buildEchoPlayEx(
      String instrumentId, List<int> midis, String prompt, String hint, MidiRange rng) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;

    final src = <int>[];
    for (final mv in midis) {
      if (mv >= 24 && mv <= 108) src.add(mv);
      if (src.length >= 4) break;
    }
    if (src.isEmpty) src.add(_reviewRoot(instrumentId, _appVocalRangeId(), rng));
    while (src.length < 2) {
      src.add(src[src.length - 1] + 2);
    }
    final notes = _fitPhraseIntoRange(src, rng);

    final idParts = <String>[for (final nm in notes) '$nm'];
    final pf = mod.preferFlats;
    final names = <String>[for (final nm in notes) _fn(nm, preferFlats: pf)];

    var finalPrompt = prompt;
    if (finalPrompt.isEmpty) {
      if (isVoice) {
        finalPrompt =
            'Echo Back! Listen to this ${notes.length}-note phrase, then sing it right back!';
      } else {
        finalPrompt =
            'Echo Back! Listen to this ${notes.length}-note phrase, then play it back on your ${mod.displayName}!';
      }
    }
    var finalHint = hint;
    if (finalHint.isEmpty) {
      finalHint =
          'Hum it once in your head first, then match each note in order. Tap Listen Again any time!';
    }

    return <String, dynamic>{
      'type': 'echo_play',
      'prompt': finalPrompt,
      'hint': finalHint,
      'target_midis': notes,
      'audio_melody': List<int>.from(notes),
      'instrument_id': instrumentId,
      'timbre': timbre,
      'clef': mod.defaultClef,
      'skill_concept': _makeSkillConcept(
        'echo_${idParts.join('_')}',
        'echo',
        'Echo: ${names.join(' – ')}',
        <String, dynamic>{'midis': List<int>.from(notes)},
      ),
    };
  }

  /// Convenience wrapper that pulls due skills and weak notes from [AppState.instance].
  static List<Map<String, dynamic>> generateSmartReviewSession(
    String instrumentId, {
    String vocalRangeId = 'soprano',
    int count = 5,
  }) {
    final targetCount = math.max(1, count);
    var due = <Map<String, dynamic>>[];
    var weak = <int>[];
    try {
      due = AppState.instance.getDueReviewSkills(limit: targetCount, instrumentId: instrumentId);
    } catch (_) {
      due = <Map<String, dynamic>>[];
    }
    try {
      weak = AppState.instance.getWeakNotes(instrumentId, limit: 4);
    } catch (_) {
      weak = <int>[];
    }
    return generateSmartReview(
      dueSkills: due,
      instrumentId: instrumentId,
      vocalRangeId: vocalRangeId,
      count: targetCount,
      weakNotes: weak,
    );
  }

  /// Smart Daily Review: due/rusty SRS concepts first, then weak notes +
  /// ear/echo fundamentals so the session is ALWAYS full & playable (even on
  /// Day 1). Always contains >= 1 "echo_play" card.
  ///
  /// [dueSkills] and [weakNotes] come from [AppState] (`getDueReviewSkills` /
  /// `getWeakNotes`). [rng] is accepted for API symmetry (generation is deterministic).
  static List<Map<String, dynamic>> generateSmartReview({
    required List<Map<String, dynamic>> dueSkills,
    required String instrumentId,
    String vocalRangeId = 'soprano',
    int count = 5,
    List<int> weakNotes = const [],
    math.Random? rng,
  }) {
    final targetCount = math.max(1, count);
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final range = getComfortRange(instrumentId, vocalRangeId: vocalRangeId);
    final root = _reviewRoot(instrumentId, vocalRangeId, range);
    final out = <_Ex>[];
    final usedIds = <String, bool>{};
    var hasEcho = false;
    var echoSeed = -1;

    // 1. Due / rusty concepts from per-instrument skill memory (most urgent first)
    for (final skill in dueSkills) {
      if (out.length >= targetCount) break;
      final ex = _makeReviewExForSkill(skill, instrumentId, timbre, range, root, out.length);
      if (ex.isEmpty) continue;
      final sc = (ex['skill_concept'] as Map?) ?? const {};
      usedIds[_str(sc['concept_id'])] = true;
      if (_str(ex['type']) == 'echo_play') hasEcho = true;
      if (echoSeed < 0 && _str(sc['kind']) == 'note') {
        final meta = sc['meta'];
        echoSeed = _conceptMidi(_str(sc['concept_id']),
            meta is Map ? Map<String, dynamic>.from(meta) : <String, dynamic>{}, -1);
      }
      out.add(ex);
    }

    final weak = List<int>.from(weakNotes);
    if (echoSeed < 0 && weak.isNotEmpty) echoSeed = weak[0];

    // 2. Guarantee at least 1 Call-and-Response Echo card (placed early as a musical warm-up)
    if (!hasEcho) {
      final echoNotes = <int>[];
      if (echoSeed >= 0) {
        final s = _fitMidiIntoRange(echoSeed, range);
        echoNotes.add(s);
        if (s - 4 >= range.min) {
          final sDn = _diatonicStepBelow(s);
          echoNotes.add(sDn);
          echoNotes.add(_diatonicStepBelow(sDn));
        } else {
          final sUp = _diatonicStepAbove(s);
          echoNotes.add(sUp);
          echoNotes.add(_diatonicStepAbove(sUp));
        }
      } else {
        echoNotes.add(root);
        echoNotes.add(root + 2);
        echoNotes.add(root + 4);
      }
      final echoEx = _buildEchoPlayEx(instrumentId, echoNotes, '', '', range);
      _finalizeReviewEx(echoEx, instrumentId, 'Call & Response warm-up');
      usedIds[_str((echoEx['skill_concept'] as Map)['concept_id'])] = true;
      if (out.length >= targetCount) out.removeAt(out.length - 1);
      out.insert(math.min(1, out.length), echoEx);
      hasEcho = true;
    }

    // 3. Day-1 friendly fill: weakest notes from note_mastery (capped so ear/echo variety remains)
    final weakCap = math.max(1, ((targetCount - out.length) / 2.0).ceil());
    var weakAdded = 0;
    for (final wm in weak) {
      if (out.length >= targetCount || weakAdded >= weakCap) break;
      final wCid = 'note_$wm';
      if (usedIds.containsKey(wCid)) continue;
      final wEx = _makeReviewExForSkill(
        <String, dynamic>{
          'concept_id': wCid,
          'kind': 'note',
          'label': _fn(wm),
          'meta': <String, dynamic>{'midi': wm},
        },
        instrumentId,
        timbre,
        range,
        root,
        out.length,
      );
      if (wEx.isEmpty) continue;
      usedIds[wCid] = true;
      out.add(wEx);
      weakAdded += 1;
    }

    // 4. Musical ear & echo fundamentals (cycled safely until the session is full)
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final int avail = math.max(0, range.max - root);
    final int int3 = isVoice ? _largestConsonantVoiceInterval(math.min(4, range.span)) : 4;
    final int int5 = isVoice ? _largestConsonantVoiceInterval(math.min(7, range.span)) : 7;
    final int intBig = isVoice ? _largestConsonantVoiceInterval(math.min(12, range.span)) : 12;
    final int noteMid = (root + math.min(4, avail)).clamp(range.min, range.max).toInt();
    final int noteTop = (root + math.min(7, avail)).clamp(range.min, range.max).toInt();
    final fundamentals = <Map<String, dynamic>>[
      {
        'concept_id': 'interval_$int5',
        'kind': 'interval',
        'label': MusicTheory.intervalName(int5),
        'meta': <String, dynamic>{'semitones': int5, 'root': root},
      },
      {
        'concept_id': 'rhythm_steady_quarters',
        'kind': 'rhythm',
        'label': 'Steady Quarter Beats',
        'meta': <String, dynamic>{'pattern_id': 'steady_quarters'},
      },
      {
        'concept_id': 'echo_fund_arp',
        'kind': 'echo',
        'label': 'Echo: Major Arpeggio',
        'meta': <String, dynamic>{
          'midis': <int>[root, noteMid, noteTop],
        },
      },
      {
        'concept_id': 'note_$noteMid',
        'kind': 'note',
        'label': _fn(noteMid),
        'meta': <String, dynamic>{'midi': noteMid},
      },
      {
        'concept_id': 'interval_$int3',
        'kind': 'interval',
        'label': MusicTheory.intervalName(int3),
        'meta': <String, dynamic>{'semitones': int3, 'root': root},
      },
      {
        'concept_id': 'echo_fund_down',
        'kind': 'echo',
        'label': 'Echo: Mi – Re – Do',
        'meta': <String, dynamic>{
          'midis': <int>[noteMid, (root + math.min(2, avail)).clamp(range.min, range.max).toInt(), root],
        },
      },
      {
        'concept_id': 'note_$noteTop',
        'kind': 'note',
        'label': _fn(noteTop),
        'meta': <String, dynamic>{'midi': noteTop},
      },
      {
        'concept_id': 'interval_$intBig',
        'kind': 'interval',
        'label': MusicTheory.intervalName(intBig),
        'meta': <String, dynamic>{'semitones': intBig, 'root': root},
      },
    ];
    var guard = 0;
    var fIdx = 0;
    while (out.length < targetCount && guard < targetCount * 4 + fundamentals.length) {
      guard += 1;
      final fund = fundamentals[fIdx % fundamentals.length];
      fIdx += 1;
      final fCid = _str(fund['concept_id']);
      if (usedIds.containsKey(fCid) && fIdx <= fundamentals.length) continue;
      // Fundamentals intervals stay ear quizzes (even slot) — dedicated Echo cards already cover call & response
      final fSlot = _str(fund['kind']) == 'interval' ? 0 : out.length;
      final fEx = _makeReviewExForSkill(fund, instrumentId, timbre, range, root, fSlot);
      if (fEx.isEmpty) continue;
      usedIds[fCid] = true;
      out.add(fEx);
    }
    return isVoice ? _attachVocalTonic(out, root) : out;
  }

  static int _conceptMidi(String conceptId, Map<String, dynamic> meta, int fallback) {
    for (final key in const ['midi', 'target_midi', 'note']) {
      if (meta.containsKey(key)) {
        final mv = _toInt(meta[key], -1);
        if (mv >= 24 && mv <= 108) return mv;
      }
    }
    final parts = conceptId.split('_');
    if (parts.length >= 2) {
      final tail = parts[parts.length - 1];
      if (_isValidInt(tail)) {
        final tv = int.parse(tail.trim());
        if (tv >= 24 && tv <= 108) return tv;
      }
    }
    return fallback;
  }

  static int _conceptSemitones(String conceptId, Map<String, dynamic> meta) {
    for (final key in const ['semitones', 'semis', 'interval']) {
      if (meta.containsKey(key) && _isValidInt(_str(meta[key]))) {
        return _clampi(int.parse(_str(meta[key]).trim()), 1, 12);
      }
    }
    if (conceptId.startsWith('interval_')) {
      final tail = conceptId.substring(9);
      if (_isValidInt(tail)) return _clampi(int.parse(tail.trim()), 1, 12);
    }
    return 7;
  }

  static List<int> _conceptMidis(String conceptId, Map<String, dynamic> meta) {
    final out = <int>[];
    final raw = meta['midis'];
    if (raw is List) {
      for (final rawM in raw) {
        final mv = _toInt(rawM, -1);
        if (mv >= 24 && mv <= 108) out.add(mv);
      }
    }
    if (out.isEmpty && conceptId.startsWith('echo_')) {
      for (final part in conceptId.substring(5).split('_')) {
        if (_isValidInt(part)) {
          final pv = int.parse(part.trim());
          if (pv >= 24 && pv <= 108) out.add(pv);
        }
      }
    }
    return out;
  }

  static void _finalizeReviewEx(_Ex ex, String instrumentId, String reason) {
    ex['is_smart_review'] = true;
    ex['review_reason'] = reason;
    // 3-Tier Notation Policy: Singing NEVER shows a sheet music staff — pitch bar only!
    if (InstrumentRegistry.getModule(instrumentId).notationMode ==
        MusicTheory.notationPitchBarOnly) {
      ex.remove('staff_clef');
      ex.remove('staff_midis');
    }
  }

  static _Ex _makeReviewExForSkill(
    Map<String, dynamic> skill,
    String instrumentId,
    String timbre,
    MidiRange rng,
    int root,
    int slot,
  ) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    var kind = _str(skill['kind'] ?? 'note').trim().toLowerCase();
    var cid = _str(skill['concept_id']).trim();
    var label = skill.containsKey('label') ? _str(skill['label']) : cid;
    var meta = <String, dynamic>{};
    final rawMeta = skill['meta'];
    if (rawMeta is Map) meta = deepCopyMap(rawMeta);
    final struggling = _toInt(skill['misses'], 0) > _toInt(skill['hits'], 0);
    var ex = <String, dynamic>{};
    var reason = 'Rusty — time for a quick refresh!';

    switch (kind) {
      case 'note':
        var m = _conceptMidi(cid, meta, -1);
        if (m < 0) return <String, dynamic>{};
        if (isVoice || m < rng.min - 7 || m > rng.max + 7) m = _fitMidiIntoRange(m, rng);
        if (cid.isEmpty) cid = 'note_$m';
        label = _fn(m, preferFlats: mod.preferFlats);
        meta['midi'] = m;
        ex = _makeNoteReviewEx(instrumentId, timbre, m, slot, rng, root);
        break;
      case 'vocal':
        final vm = _fitMidiIntoRange(_conceptMidi(cid, meta, root), rng);
        if (isVoice && meta.containsKey('peak_midi')) {
          final gStart = _fitMidiIntoRange(_toInt(meta['start_midi'] ?? vm, vm), rng);
          final gPeak = _fitMidiIntoRange(_toInt(meta['peak_midi'] ?? vm + 7, vm + 7), rng);
          final gEnd = _fitMidiIntoRange(_toInt(meta['end_midi'] ?? gStart, gStart), rng);
          ex = <String, dynamic>{
            'type': 'mic_vocal_glide',
            'prompt':
                'Smart Review: Siren Glide ${_fn(gStart)} → ${_fn(gPeak)} → ${_fn(gEnd)}!',
            'hint': 'Slide smoothly like a siren — no steps, just one curved line of sound!',
            'start_midi': gStart,
            'peak_midi': gPeak,
            'end_midi': gEnd,
            'tonic_midi': root,
            'timbre': 'voice',
          };
        } else {
          ex = _makeNoteReviewEx(instrumentId, timbre, vm, slot, rng, root);
        }
        if (cid.isEmpty) cid = 'vocal_$vm';
        break;
      case 'chord':
        var sym = _str(meta['chord_symbol'] ?? meta['symbol'] ?? '');
        if (sym.isEmpty && cid.startsWith('chord_')) sym = cid.substring(6);
        if (sym.isEmpty) return <String, dynamic>{};
        if (cid.isEmpty) cid = 'chord_$sym';
        ex = _makeChordReviewEx(instrumentId, timbre, sym, rng, struggling);
        break;
      case 'interval':
        var semis = _conceptSemitones(cid, meta);
        if (isVoice && semis > rng.span) {
          semis = _largestConsonantVoiceInterval(rng.span);
        }
        final iRoot = _fitMidiIntoRange(_toInt(meta['root'] ?? root, root),
            MidiRange(rng.min, math.max(rng.min, rng.max - semis)));
        if (cid.isEmpty) cid = 'interval_$semis';
        if (slot % 2 == 1) {
          final jump = <int>[iRoot, iRoot + semis];
          ex = _buildEchoPlayEx(
            instrumentId,
            jump,
            'Echo the Jump! Listen to this ${MusicTheory.intervalName(semis)}, then ${isVoice ? 'sing' : 'play'} it back!',
            _intervalKidHint(semis, 'Feel how far the second note leaps from the first!'),
            rng,
          );
          if (isVoice) ex['tonic_midi'] = root;
        } else {
          ex = _makeIntervalEx(iRoot, semis, isVoice ? 'voice' : timbre,
              clef: mod.defaultClef, preferFlats: mod.preferFlats);
        }
        break;
      case 'rhythm':
        ex = _makeRhythmReviewEx(cid, meta);
        if (cid.isEmpty) cid = 'rhythm_${_str(ex['pattern_id'] ?? 'steady_quarters')}';
        break;
      case 'echo':
        final eMidis = _conceptMidis(cid, meta);
        if (eMidis.length < 2) {
          eMidis
            ..clear()
            ..add(root)
            ..add((root + 2).clamp(rng.min, rng.max))
            ..add((root + 4).clamp(rng.min, rng.max));
        }
        ex = _buildEchoPlayEx(instrumentId, eMidis, '', '', rng);
        if (isVoice) ex['tonic_midi'] = root;
        reason = 'Call & Response ear training';
        break;
      default:
        final fm = _conceptMidi(cid, meta, -1);
        if (fm < 0) return <String, dynamic>{};
        kind = 'note';
        cid = 'note_$fm';
        ex = _makeNoteReviewEx(
          instrumentId,
          timbre,
          _fitMidiIntoRange(fm, isVoice ? rng : MidiRange(rng.min - 7, rng.max + 7)),
          slot,
          rng,
          root,
        );
    }

    if (ex.isEmpty) return <String, dynamic>{};
    if (struggling) reason = "You missed this recently — let's lock it in!";
    ex['skill_concept'] = _makeSkillConcept(cid, kind, label, meta);
    _finalizeReviewEx(ex, instrumentId, reason);
    return ex;
  }

  static _Ex _makeNoteReviewEx(
    String instrumentId,
    String timbre,
    int m,
    int slot, [
    MidiRange? comfortRange,
    int tonicMidi = 60,
  ]) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final rng = comfortRange ?? getComfortRange(instrumentId);
    final pf = mod.preferFlats;
    final isVoice = mod.notationMode == MusicTheory.notationPitchBarOnly;
    final fullName = _fn(m, preferFlats: pf);
    final solf = isVoice
        ? _solM(m, tonicMidi)
        : (pf ? _solM(m, 58) : _sol(m));
    if (isVoice) {
      final vEx = _makeMicNoteEx(
        m,
        'Smart Review: Sing $fullName ($solf) and hold it steady!',
        instrumentId == MusicTheory.instrumentVoice ? 'voice' : timbre,
        tonicMidi: tonicMidi,
      );
      vEx['hint'] =
          'Hear the target first, then glide your voice dot into the glowing $fullName bar.';
      return vEx;
    }

    var clef = mod.defaultClef;
    if (clef == 'grand' || (mod.supportsTwoHand && clef == 'treble' && m < 57)) {
      clef = m < 60 ? 'bass' : 'treble';
    }
    final keySig = instrumentId == MusicTheory.instrumentDizi
        ? 'D'
        : (pf ? 'Bb' : 'C');

    if (slot % 2 == 1) {
      // Identify the exact note from black-ink staff notation
      final correct = _nn(m, preferFlats: pf);
      final choicePool = pf
          ? const ['Bb', 'C', 'D', 'Eb', 'F', 'G', 'A']
          : const ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
      final choices = <String>[correct];
      for (final c in choicePool) {
        if (c != correct && choices.length < 4) choices.add(c);
      }
      final shift = (slot + m) % choices.length;
      final rotated = _rotate(choices, shift);
      final staffM = m + mod.writtenStaffMidiOffset;
      return <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Smart Review: Which note is this on the ${_cap(clef)} staff?',
        'hint': clef == 'treble'
            ? 'Treble spaces spell F-A-C-E; lines are E-G-B-D-F.'
            : 'Bass lines are G-B-D-F-A; spaces are A-C-E-G.',
        'staff_clef': clef,
        'staff_midis': <int>[staffM],
        'key_signature': keySig,
        'prefer_flats': pf,
        'force_black_ink': true,
        'audio_note': m,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correct),
      };
    }

    // Play the exact rusty note inside a tiny read-from-staff phrase:
    // if m is at or below the instrument's lowest playable note (e.g. Guitar E2=40),
    // step UP instead of dropping below the lowest string/key!
    final candidateBelow = _diatonicStepBelow(m);
    final neighbor = (m <= rng.min || candidateBelow < rng.min)
        ? _diatonicStepAbove(m)
        : candidateBelow;
    return _makeStaffPlayPhraseEx(
      instrumentId,
      timbre,
      clef,
      keySig,
      '4/4',
      [m, neighbor, m],
      [1.0, 1.0, 2.0],
      'Smart Review: Read & play this short phrase from the staff!',
      'The phrase starts and ends on your review note $fullName ($solf) — find it first!',
      pf,
    );
  }

  static _Ex _makeChordReviewEx(
      String instrumentId, String timbre, String sym, MidiRange rng, bool showGuide) {
    if (instrumentId == MusicTheory.instrumentPiano) {
      Map<String, dynamic>? pc = MusicTheory.pianoChords[sym];
      if (pc == null) {
        for (final entry in MusicTheory.pianoChords.values) {
          if (_str(entry['symbol']) == sym) {
            pc = entry;
            break;
          }
        }
      }
      if (pc != null) {
        final dispSym = _str(pc['symbol']).isNotEmpty ? _str(pc['symbol']) : sym;
        final name = _str(pc['name']);
        final label = name.contains(dispSym) ? name : '$name ($dispSym)';
        return <String, dynamic>{
          'type': 'piano_chord_build',
          'prompt': 'Smart Review: Build $label on the piano!',
          'hint': _str(pc['hint']),
          'chord_symbol': dispSym,
          'target_midis': List<int>.from((pc['midis'] as List?) ?? const []),
          'show_guide': showGuide,
          'timbre': 'piano',
        };
      }
    }
    if (instrumentId == MusicTheory.instrumentGuitar && MusicTheory.guitarChords.containsKey(sym)) {
      final gEx = _makeGuitarChordEx(sym, showGuide);
      gEx['prompt'] = 'Smart Review: ${_str(gEx['prompt'])}';
      return gEx;
    }
    if (instrumentId == MusicTheory.instrumentUkulele &&
        MusicTheory.ukuleleChords.containsKey(sym)) {
      final uEx = _makeUkuleleChordEx(sym, showGuide);
      uEx['prompt'] = 'Smart Review: ${_str(uEx['prompt'])}';
      return uEx;
    }

    List<int> rawCh;
    try {
      rawCh = List<int>.from(MusicTheory.chordSymbolToMidis(sym, 4));
    } catch (_) {
      rawCh = <int>[];
    }
    if (rawCh.isEmpty) return <String, dynamic>{};
    final arp = _fitPhraseIntoRange(rawCh, rng);
    final mod = InstrumentRegistry.getModule(instrumentId);
    final aPrompt = 'Smart Review: Play the $sym chord as a rising arpeggio!';
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return _makeMicMelodyEx(arp, 'Smart Review: Sing the $sym chord arpeggio, note by note!',
          instrumentId == MusicTheory.instrumentVoice ? 'voice' : timbre);
    }
    if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      return _makeBowedEx(instrumentId, arp, aPrompt, false, 72);
    }
    if (const [
      MusicTheory.instrumentFlute,
      MusicTheory.instrumentDizi,
      MusicTheory.instrumentTrumpet,
    ].contains(instrumentId)) {
      return _makeWindBrassEx(instrumentId, arp, aPrompt);
    }
    final isMinor = sym.length >= 2 &&
        sym.substring(1).startsWith('m') &&
        !sym.substring(1).startsWith('maj');
    return _makeMajorMinorEx(arp[0], isMinor ? 'minor' : 'major', timbre);
  }

  /// Deterministic djb2 hash over Unicode code points (uint32).
  static int _djb2Hash(String s) {
    var h = 5381;
    for (final c in s.runes) {
      h = (((h << 5) + h) + c) & 0xFFFFFFFF;
    }
    return h;
  }

  static _Ex _makeRhythmReviewEx(String conceptId, Map<String, dynamic> meta) {
    var pat = reviewRhythmPatterns[0];
    var wanted = _str(meta['pattern_id'] ?? '');
    if (wanted.isEmpty && conceptId.startsWith('rhythm_')) wanted = conceptId.substring(7);
    var found = false;
    for (final p in reviewRhythmPatterns) {
      if (_str(p['id']) == wanted) {
        pat = p;
        found = true;
        break;
      }
    }
    if (!found && conceptId.isNotEmpty) {
      pat = reviewRhythmPatterns[
          _djb2Hash(conceptId).abs() % reviewRhythmPatterns.length];
    }
    var beats = pat['beats'] as List;
    final metaBeats = meta['beats'];
    if (metaBeats is List && metaBeats.isNotEmpty) beats = metaBeats;
    return <String, dynamic>{
      'type': 'rhythm_tap',
      'prompt': 'Smart Review: ${_str(pat['prompt'])}',
      'hint': _str(pat['hint']),
      'bpm': _toInt(meta['bpm'] ?? pat['bpm'], 84),
      'beats': <double>[for (final b in beats) _toDouble(b)],
      'total_beats': _toDouble(meta['total_beats'] ?? 4.0, 4.0),
      'pattern_id': _str(pat['id']),
    };
  }
}
