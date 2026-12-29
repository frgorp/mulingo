// Dart port of `scripts/core/exercise_generator.gd`.
//
// Generates structured interactive exercises across all instruments:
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
// Exercise maps intentionally keep the Godot snake_case schema keys so every
// screen/widget port can consume them 1:1.

import 'dart:math' as math;

import '../core/music_theory.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../state/app_state.dart';
import 'composition_evaluator.dart';
import 'curriculum.dart';

typedef _Ex = Map<String, dynamic>;

class ExerciseGenerator {
  ExerciseGenerator._();

  // ===========================================================================
  // Small GDScript-parity helpers
  // ===========================================================================

  static String _fn(int m) => MusicTheory.midiToFullName(m);
  static String _nn(int m) => MusicTheory.midiToNoteName(m);
  static String _sol(int m) => MusicTheory.midiToSolfege(m);
  static int _posmod(int v, int m) => MusicTheory.posMod(v, m);
  static int _clampi(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

  static List<int> _scale(int root, String scaleId, bool desc, [int octaves = 1]) =>
      MusicTheory.getScaleMidis(root,
          scaleId: scaleId, includeDescending: desc, octaves: octaves);

  static List<int> _world(String sid, [int root = -1, bool desc = false]) =>
      MusicTheory.getWorldScaleMidis(sid,
          rootOverride: root, includeDescending: desc);

  /// GDScript `Array.slice(begin, end)` (end clamped, never throws).
  static List<int> _slice(List<int> l, int start, [int? end]) {
    final e = math.min(end ?? l.length, l.length);
    final s = math.min(math.max(0, start), e);
    return l.sublist(s, e);
  }

  /// GDScript `String.capitalize()` for simple lowercase ids ("treble" -> "Treble").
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
  /// generators are deterministic, matching the Godot original).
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

  /// Godot-parity port of `generate_for_lesson(lesson, instrument_id, vocal_range_id)`.
  static List<Map<String, dynamic>> generateForLesson(
    Map<String, dynamic> lesson,
    String instrumentId, [
    String vocalRangeId = 'soprano',
  ]) {
    final genId = _str(lesson['generator'] ?? 'basics_high_low');
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final vrange = MusicTheory.getVocalRange(vocalRangeId);
    final home = _toInt(vrange['home_midi'], 60);

    final genMod = InstrumentRegistry.findModuleForGenerator(genId);
    if (genMod != null) {
      final modExs = genMod.generateLessonExercises(genId, home);
      if (modExs.isNotEmpty) return modExs;
    }

    switch (genId) {
      case 'basics_high_low':
        return _genHighLow(timbre);
      case 'basics_notes':
        return _genBasicsNotes(instrumentId, timbre, home);
      case 'basics_first_octave':
        return _genBasicsFirstOctave(instrumentId, timbre, home);
      case 'basics_simple_melodies':
        return _genBasicsSimpleMelodies(instrumentId, timbre, home);
      case 'basics_pitch_match':
        return _genPitchMatchMix(instrumentId, timbre, home);
      case 'ear_echo_play':
        return _genEarEchoPlay(instrumentId, vocalRangeId);
      case 'world_east_asian':
        return _genWorldScaleLesson(
            ['chinese_gong', 'japanese_hirajoshi', 'japanese_yo'], instrumentId, timbre);
      case 'world_hijaz_raga':
        return _genWorldScaleLesson(
            ['indian_bhairav', 'arabic_hijaz', 'spanish_flamenco'], instrumentId, timbre);
      case 'world_blues_celtic':
        return _genWorldScaleLesson(
            ['blues_scale', 'celtic_dorian', 'indian_yaman'], instrumentId, timbre);
      case 'world_ear_explorer':
        return _genWorldEarQuiz();
      case 'scales_major_play':
        return _genScaleLesson('major', instrumentId, home);
      case 'scales_minor_play':
        return _genScaleLesson('minor', instrumentId, home);
      case 'staff_treble_spaces':
        return _genStaffNotes([65, 69, 72, 76], 'treble', timbre, {
          'title': 'Meet the Treble Spaces: F – A – C – E',
          'body':
              'The 4 spaces between the Treble staff lines spell F-A-C-E from bottom to top. Tap Listen to hear them climb!',
          'clef': 'treble',
          'midis': <int>[65, 69, 72, 76],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        });
      case 'staff_treble_lines':
        return _genStaffNotes([64, 67, 71, 74, 77], 'treble', timbre, {
          'title': 'Meet the Treble Lines: E – G – B – D – F',
          'body':
              'The 5 Treble lines spell Every Good Boy Does Fine from bottom to top. Tap Listen to hear all 5 line notes!',
          'clef': 'treble',
          'midis': <int>[64, 67, 71, 74, 77],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        });
      case 'staff_play_first_notes':
        return _genStaffPlayFirstNotes(instrumentId, timbre, home);
      case 'staff_bass_basics':
        return _genStaffNotes([43, 45, 47, 48, 50, 52, 55], 'bass', timbre, {
          'title': 'Meet the Bass Clef: Low Notes (G – B – D – F – A)',
          'body':
              'The two Bass Clef dots frame the F3 line! Bass lines are G-B-D-F-A (Good Boys Do Fine Always) and spaces are A-C-E-G.',
          'clef': 'bass',
          'midis': <int>[43, 47, 50, 53, 57],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': timbre,
        });
      case 'staff_keys_accidentals':
        return _genStaffKeysAccidentals(instrumentId, timbre);
      case 'staff_ledger_lines':
        return _genStaffLedgerAndGrand(timbre, false);
      case 'multi_oct_range_explorer':
        return _genMultiOctRangeExplorer(instrumentId, timbre, home);
      case 'multi_oct_2oct_scales':
        return _genMultiOct2octScales(instrumentId, timbre, home);
      case 'multi_oct_ledger_grand':
        return _genStaffLedgerAndGrand(timbre, true);
      case 'multi_oct_wide_intervals':
        return _genWideIntervals(timbre);
      case 'pop_four_chord_formula':
        return _genPopFourChordFormula(instrumentId, timbre, home);
      case 'pop_grooves_strumming':
        return _genPopGroovesStrumming();
      case 'pop_color_chords':
        return _genPopColorChords(instrumentId, timbre, home);
      case 'pop_keys_and_capo':
        return _genPopKeysAndCapo(timbre);
      case 'rhythm_values':
        return _genRhythmValues();
      case 'rhythm_rests_ties':
        return _genRhythmRestsTies();
      case 'rhythm_tap_steady':
        return _genRhythmTaps(false);
      case 'rhythm_tap_groove':
        return _genRhythmTaps(true);
      case 'intervals_steps_skips':
        return _genIntervals([2, 3, 4], timbre);
      case 'intervals_fifths_octaves':
        return _genIntervals([5, 7, 12, 4], timbre);
      case 'scales_major_minor':
        return _genMajorMinor(timbre);
      case 'scales_chord_boss':
        return _genBoss(instrumentId, timbre, home);
      case 'theory_steps_accidentals':
        return _genTheorySteps(timbre);
      case 'theory_moods_major_minor':
        return _genTheoryMoods(timbre);
      case 'theory_tension_home':
        return _genTheoryTension(timbre);
      case 'theory_chords_harmony':
        return _genTheoryHarmony(timbre);
      case 'compose_happy_sad':
        return _genComposeHappySad();
      case 'compose_festive_spooky':
        return _genComposeFestiveSpooky();
      default:
        return _genHighLow(timbre);
    }
  }

  /// Daily Pitch Training queue. [mode] is "mixed" (default), "ear" or "mic".
  static List<Map<String, dynamic>> generateDailyPitch({
    String mode = 'mixed',
    String instrumentId = 'piano',
    String vocalRangeId = 'soprano',
    math.Random? rng,
  }) {
    final timbre = InstrumentRegistry.getModule(instrumentId).timbre;
    final vrange = MusicTheory.getVocalRange(vocalRangeId);
    final home = _toInt(vrange['home_midi'], 60);
    final exs = <_Ex>[];

    if (mode == 'ear') {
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
            'Daily Violin Intonation: D – E – F# – G!', false, 72));
        exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73, 74],
            'A-String Intonation Check: A – B – C# – D!', true, 76));
        exs.add(_makeMicNoteEx(
            69, 'Tune your Violin A4 (440 Hz) right into the green zone!', 'violin'));
        exs.add(_makeMicNoteEx(62, 'Hold open D4 steady!', 'violin'));
        exs.add(_makeMicNoteEx(66, 'Nail High 2nd finger F#4 on D string!', 'violin'));
        exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [62, 66, 69, 74],
            'D Major Arpeggio Play-Along!', true, 76));
        return exs;
      }
      if (instrumentId == MusicTheory.instrumentCello) {
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [43, 45, 47, 48],
            'Daily Cello Intonation: G – A – B – C!', false, 68));
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54, 55],
            'D-String Intonation: D – E – F# – G!', true, 72));
        exs.add(_makeMicNoteEx(57, 'Tune Cello A3 right in the green zone!', 'cello'));
        exs.add(_makeMicNoteEx(50, 'Hold open D3 steady!', 'cello'));
        exs.add(_makeMicNoteEx(
            43, 'Resonant open G2 — check your pitch meter!', 'cello'));
        exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 52, 55, 60],
            'C Major Arpeggio Play-Along!', true, 72));
        return exs;
      }

      exs.add(_makeMicNoteEx(
          home, 'Warm up! Sing or play ${_fn(home)} (${_sol(home)})', timbre));
      exs.add(_makeMicNoteEx(home + 4,
          'Match this bright note: ${_fn(home + 4)} (${_sol(home + 4)})', timbre));
      exs.add(_makeMicNoteEx(
          home + 7, 'Climb up to ${_fn(home + 7)} (${_sol(home + 7)})!', timbre));
      exs.add(_makeMicMelodyEx([home, home + 2, home + 4],
          'Sing Do – Re – Mi along the pitch lane!', 'voice'));
      exs.add(_makeMicMelodyEx(
          [home + 4, home + 2, home], 'Now glide back down: Mi – Re – Do!', 'voice'));
      exs.add(_makeMicMelodyEx(
          [home, home + 4, home + 7], 'Sing a bright Major Triad jump!', 'voice'));
      return exs;
    }

    // Mixed Daily Pitch Training
    exs.add(_makeHighLowEx(62, 57, timbre));
    if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [62, 64, 66, 67],
          'Daily Violin Check: Play D – E – F# – G in tune!', false, 72));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 50, 52, 53],
          'Daily Cello Check: Play C – D – E – F in tune!', false, 68));
    } else {
      exs.add(_makeMicNoteEx(home, 'Sing or play this target note into your mic!', timbre));
    }
    exs.add(_makeIntervalEx(60, 7, timbre));
    if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentGuitar, 'two_chord_jam'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentUkulele, 'two_chord_jam'));
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      exs.add(_makePianoFindEx(67, 'Listen closely & tap this note on the piano!', true));
    } else if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeMajorMinorEx(62, 'major', timbre));
    } else {
      exs.add(_makeMicMelodyEx(
          [home, home + 2, home + 4], 'Vocal Pitch Lane: Sing Do – Re – Mi!', 'voice'));
    }
    exs.add(_makeMajorMinorEx(65, 'minor', timbre));
    exs.add(_makeMicNoteEx(
        home + 4, 'Final Daily Pitch! Hold ${_fn(home + 4)} steady!', timbre));
    return exs;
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
    final clef = mod.sprintClef;
    final sprintRange = mod.sprintRange;
    final keySig = instrumentId == MusicTheory.instrumentDizi ? 'D' : 'C';
    const preferFlats = false;
    final ksInfo = MusicTheory.getKeySignatureInfo(keySig);
    final ksAcc = (ksInfo['accidentals'] as Map?) ?? const {};

    final loM = math.min(sprintRange.min, sprintRange.max);
    final hiM = math.max(sprintRange.min, sprintRange.max);
    var pool = <int>[];
    for (var m = loM; m <= hiM; m++) {
      final pc = _posmod(m, 12);
      var inKey = false;
      for (var d = 0; d < 7; d++) {
        final letterD = MusicTheory.diatonicLetters[d];
        final sigAlt = _toInt(ksAcc[letterD], 0);
        if (_posmod(MusicTheory.diatonicNaturalPc[d] + sigAlt, 12) == pc) {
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

    const allLetters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
    final clefTitle = clef == 'grand' ? 'Grand' : _cap(clef);
    final out = <_Ex>[];

    for (var i = 0; i < selectedMidis.length; i++) {
      final m = selectedMidis[i];
      final correctName = _nn(m);
      final choices = <String>[correctName];
      for (final c in allLetters) {
        if (c != correctName && choices.length < 4) choices.add(c);
      }
      final shift = (i + m) % choices.length;
      final rotated = _rotate(choices, shift);
      out.add(<String, dynamic>{
        'type': 'sight_read_note',
        'prompt': 'Sight-Read Sprint: Name or play this $clefTitle Staff note!',
        'hint': "Read the note's line or space position in classic black ink!",
        'target_midi': m,
        'note_name': correctName,
        'full_name': _fn(m),
        'solfege': _sol(m),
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
      });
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

  static List<_Ex> _genBasicsNotes(String instrumentId, String timbre, int home) {
    if (instrumentId == MusicTheory.instrumentGuitar) {
      return [
        _makeGuitarStringEx(0, 'Tap the thickest string: Low E!'),
        _makeGuitarStringEx(1, 'Now pluck the A string (2nd from left)!'),
        _makeGuitarStringEx(2, 'Pluck the warm open D string!'),
        _makeGuitarStringEx(3, 'Pluck the open G string!'),
        _makeGuitarStringEx(5, 'Tap the thinnest, highest string: High e!'),
      ];
    }
    final mod = InstrumentRegistry.getModule(instrumentId);
    const directGenMap = <String, String>{
      MusicTheory.instrumentUkulele: 'ukulele_strings',
      MusicTheory.instrumentViolin: 'violin_open_strings',
      MusicTheory.instrumentCello: 'cello_open_strings',
      MusicTheory.instrumentFlute: 'flute_first_notes',
      MusicTheory.instrumentDizi: 'dizi_open_holes',
      MusicTheory.instrumentTrumpet: 'trumpet_valve_basics',
    };
    if (directGenMap.containsKey(instrumentId)) {
      final delegated = mod.generateLessonExercises(directGenMap[instrumentId]!, home);
      if (delegated.isNotEmpty) return delegated;
    }
    if (instrumentId == MusicTheory.instrumentVoice) {
      return [
        _makeMicNoteEx(home,
            "Sing 'Do' (${_fn(home)}) — watch the Pitch Meter turn green!", 'voice'),
        _makeMicNoteEx(home + 2, "Now step up to 'Re' (${_fn(home + 2)})!", 'voice'),
        _makeMicNoteEx(home + 4, "Bright 'Mi' (${_fn(home + 4)}) — hold it steady!", 'voice'),
        _makeMicMelodyEx(
            [home, home + 2, home + 4], 'Put them together: Sing Do – Re – Mi!', 'voice'),
      ];
    }
    if (instrumentId == MusicTheory.instrumentPiano) {
      return [
        _makePianoFindEx(60, 'Find Middle C (Red Do) on the piano!', false),
        _makePianoFindEx(62, 'Find D (Orange Re) — right between the 2 black keys!', false),
        _makePianoFindEx(64, 'Find E (Yellow Mi) on the keyboard!', false),
        _makePianoFindEx(67, 'Find G (Teal Sol) on the piano!', false),
        _makePianoFindEx(65, 'Mystery Ear Note! Listen and tap the matching key!', true),
      ];
    }

    // Custom registered InstrumentModule fallback
    final dname = mod.displayName;
    final pool = _basicsPoolFor(mod, home);
    final clef = mod.defaultClef;
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return [
        _makeMicNoteEx(pool[0], '$dname: Hold ${_fn(pool[0])} (${_sol(pool[0])}) steady!', timbre),
        _makeMicNoteEx(pool[1], '$dname: Step up to ${_fn(pool[1])} (${_sol(pool[1])})!', timbre),
        _makeMicNoteEx(pool[2], '$dname: Match ${_fn(pool[2])} (${_sol(pool[2])})!', timbre),
        _makeMicMelodyEx(
            [pool[0], pool[1], pool[2]], '$dname: Play Do – Re – Mi in order!', timbre),
      ];
    }
    return [
      _makeMicNoteEx(
          pool[0], '$dname Basics: Hear & match ${_fn(pool[0])} (${_sol(pool[0])})!', timbre),
      _makeMicNoteEx(
          pool[1], '$dname Basics: Play ${_fn(pool[1])} (${_sol(pool[1])}) cleanly!', timbre),
      _makeMicNoteEx(
          pool[2], '$dname Basics: Match ${_fn(pool[2])} (${_sol(pool[2])})!', timbre),
      _makeEarNoteEx(pool[math.min(3, pool.length - 1)],
          _slice(pool, 0, math.min(4, pool.length)), timbre, clef),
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
      String instrumentId, List<int> notes, String prompt, String timbre,
      [int bpm = 72]) {
    if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      return _makeBowedEx(instrumentId, notes, prompt, false, bpm);
    }
    if (instrumentId == MusicTheory.instrumentFlute ||
        instrumentId == MusicTheory.instrumentDizi ||
        instrumentId == MusicTheory.instrumentTrumpet) {
      return _makeWindBrassEx(instrumentId, notes, prompt);
    }
    if (instrumentId == MusicTheory.instrumentVoice) {
      return _makeMicMelodyEx(notes, prompt, 'voice');
    }
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return _makeMicMelodyEx(notes, prompt, timbre);
    }
    return _makeScalePlayEx(instrumentId, notes, prompt, 'major');
  }

  // Unit 1 Lesson 2: Hands-on First Octave Mastery (step-by-step lower 5 -> upper 4 -> full octave up & down!)
  static List<_Ex> _genBasicsFirstOctave(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final dname = mod.displayName;
    final root = _getFirstOctaveRoot(instrumentId, home);
    final asc = _scale(root, 'major', false);
    final upDown = _scale(root, 'major', true);
    final lowerFive = _slice(asc, 0, 5);
    final upperFour = _slice(asc, 4, 8);
    final rLo = _fn(asc[0]);
    final rMid = _fn(asc[4]);
    final rHi = _fn(asc[7]);
    return [
      _makeInstrumentPhraseEx(instrumentId, lowerFive,
          '$dname First Octave (Part 1): Climb the first 5 notes ($rLo -> $rMid)!', timbre, 68),
      _makeInstrumentPhraseEx(instrumentId, upperFour,
          '$dname First Octave (Part 2): Climb from $rMid up to high $rHi!', timbre, 68),
      _makeInstrumentPhraseEx(instrumentId, asc,
          '$dname Full First Octave: Play all 8 notes from $rLo to $rHi!', timbre, 72),
      _makeInstrumentPhraseEx(instrumentId, upDown,
          '$dname First Octave Mastery: Climb Up to $rHi and Walk Back Home to $rLo!', timbre, 74),
    ];
  }

  // Unit 1 Lesson 3: Play Simple Beginner Melodies right inside the instrument's first octave!
  static List<_Ex> _genBasicsSimpleMelodies(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final dname = mod.displayName;
    final root = _getFirstOctaveRoot(instrumentId, home);
    final sc = _scale(root, 'major', false);
    // Scale degrees: 0=Do, 1=Re, 2=Mi, 3=Fa, 4=Sol, 5=La, 6=Ti, 7=High Do
    final hotCross = [sc[2], sc[1], sc[0], sc[2], sc[1], sc[0]];
    final maryLamb = [sc[2], sc[1], sc[0], sc[1], sc[2], sc[2], sc[2]];
    final twinkle = [sc[0], sc[0], sc[4], sc[4], sc[5], sc[5], sc[4]];
    final odeJoy = [sc[2], sc[2], sc[3], sc[4], sc[4], sc[3], sc[2], sc[1], sc[0]];
    return [
      _makeInstrumentPhraseEx(instrumentId, hotCross,
          '$dname Simple Melody 1: Hot Cross Buns (Mi – Re – Do)!', timbre, 72),
      _makeInstrumentPhraseEx(
          instrumentId, maryLamb, '$dname Simple Melody 2: Mary Had a Little Lamb!', timbre, 74),
      _makeInstrumentPhraseEx(instrumentId, twinkle,
          '$dname Simple Melody 3: Twinkle, Twinkle, Little Star!', timbre, 74),
      _makeInstrumentPhraseEx(instrumentId, odeJoy,
          '$dname Simple Melody 4: Ode to Joy (First-Octave Finale)!', timbre, 76),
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

    final exs = <_Ex>[
      _makeMicNoteEx(home, 'Sing or play ${_fn(home)} into your mic!', timbre),
      _makeMicNoteEx(home + 4, 'Can you match ${_fn(home + 4)}? Hold it steady!', timbre),
      _makeMicNoteEx(home + 7, 'Leap up and match ${_fn(home + 7)}!', timbre),
      _makeEarNoteEx(65, [60, 64, 65, 69], timbre),
    ];
    if (instrumentId == MusicTheory.instrumentVoice) {
      exs.add(_makeMicMelodyEx(
          [home, home + 4, home + 7], 'Sing the rising Do – Mi – Sol pattern!', 'voice'));
    }
    return exs;
  }

  // --- Major & Minor Scales Generator (ALL instruments + custom InstrumentModules!) ---

  static List<_Ex> _genScaleLesson(String scaleId, String instrumentId, int home) {
    final scInfo = MusicTheory.scales[scaleId] ?? MusicTheory.scales['major']!;
    final scName = _str(scInfo['name']);
    final formula = _str(scInfo['formula']);
    final isMajor = scaleId == 'major';

    if (instrumentId == MusicTheory.instrumentViolin) {
      final root1 = isMajor ? 62 : 69; // D Major or A Minor
      final root2 = isMajor ? 55 : 62; // G Major or D Minor
      return [
        _makeBowedEx(MusicTheory.instrumentViolin, _scale(root1, scaleId, false),
            'Violin ${_nn(root1)} ($scName): Play ascending in tune!', false, 72),
        _makeBowedEx(MusicTheory.instrumentViolin, _scale(root1, scaleId, true),
            'Violin ${_nn(root1)} ($scName): Up & Down with Metronome!', true, 76),
        _makeBowedEx(MusicTheory.instrumentViolin, _scale(root2, scaleId, false),
            'Challenge Scale: ${_nn(root2)} $scName!', true, 74),
      ];
    }

    if (instrumentId == MusicTheory.instrumentCello) {
      final cRoot1 = isMajor ? 48 : 45; // C Major or A Minor
      final cRoot2 = isMajor ? 43 : 50; // G Major or D Minor
      return [
        _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot1, scaleId, false),
            'Cello ${_nn(cRoot1)} ($scName): Bow ascending cleanly!', false, 68),
        _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot1, scaleId, true),
            'Cello ${_nn(cRoot1)} ($scName): Up & Down with Metronome!', true, 72),
        _makeBowedEx(MusicTheory.instrumentCello, _scale(cRoot2, scaleId, false),
            'Challenge Scale: ${_nn(cRoot2)} $scName!', true, 70),
      ];
    }

    if (instrumentId == MusicTheory.instrumentFlute) {
      final fRoot = isMajor ? 62 : 69; // D Major or A Minor
      return [
        _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(fRoot, scaleId, false),
            'Flute ${_nn(fRoot)} $scName ($formula)'),
        _makeWindBrassEx(MusicTheory.instrumentFlute, _scale(fRoot, scaleId, true),
            'Flute ${_nn(fRoot)} $scName Up & Down!'),
        _makeMajorMinorEx(62, scaleId, 'flute'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentDizi) {
      final dRoot = isMajor ? 74 : 69; // D5 Major or A4 Minor on D-key Dizi
      return [
        _makeWindBrassEx(MusicTheory.instrumentDizi, _scale(dRoot, scaleId, false),
            'Dizi ${_nn(dRoot)} $scName ($formula)'),
        _makeWindBrassEx(MusicTheory.instrumentDizi, _world('chinese_gong', 74, true),
            'Bonus: Dizi Chinese Pentatonic Scale (Up & Down)!'),
        _makeMajorMinorEx(74, scaleId, 'dizi'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentTrumpet) {
      final tRoot = isMajor ? 58 : 60; // Concert Bb3 Major (Written C4!) or Concert C4 Minor
      return [
        _makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(tRoot, scaleId, false),
            'Trumpet ${_nn(tRoot)} $scName ($formula)'),
        _makeWindBrassEx(MusicTheory.instrumentTrumpet, _scale(tRoot, scaleId, true),
            'Trumpet ${_nn(tRoot)} $scName Up & Down!'),
        _makeMajorMinorEx(60, scaleId, 'trumpet'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentVoice) {
      final asc = _scale(home, scaleId, false);
      return [
        _makeMicMelodyEx(
            _slice(asc, 0, 5), 'Sing the first 5 notes of $scName ($formula)!', 'voice'),
        _makeMicMelodyEx(
            _slice(asc, 4, 8), 'Sing the top half of $scName up to the Octave!', 'voice'),
        _makeMicMelodyEx(asc, 'Full 1-Octave $scName Sing-Through!', 'voice'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentGuitar) {
      final gRoot = isMajor ? 48 : 52; // C3 Major or E3 Minor
      final gScale = _scale(gRoot, scaleId, false);
      final gRoot2 = isMajor ? 55 : 57;
      return [
        _makeScalePlayEx(MusicTheory.instrumentGuitar, gScale,
            'Guitar ${_nn(gRoot)} $scName ($formula)', scaleId),
        _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(gRoot2, scaleId, false),
            'High-String ${_nn(gRoot2)} $scName!', scaleId),
        _makeMajorMinorEx(60, scaleId, 'guitar'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentUkulele) {
      final uRoot = isMajor ? 60 : 69; // C4 Major or A4 Minor
      final uScale = _scale(uRoot, scaleId, false);
      return [
        _makeScalePlayEx(MusicTheory.instrumentUkulele, uScale,
            'Ukulele ${_nn(uRoot)} $scName ($formula)!', scaleId),
        _makeScalePlayEx(MusicTheory.instrumentUkulele, _scale(60, scaleId, false),
            'Play ${_nn(60)} $scName on Ukulele frets!', scaleId),
        _makeMajorMinorEx(60, scaleId, 'ukulele'),
      ];
    }

    if (instrumentId == MusicTheory.instrumentPiano) {
      var pRoot1 = isMajor ? 60 : 69; // C Major or A Minor (all white keys first!)
      var pRoot2 = 62; // D Major / D Minor
      if (pRoot1 == 69) {
        pRoot1 = 60; // keep within PianoWidget range C4-E5 using C Minor or D Minor (62)
        if (scaleId == 'minor') {
          pRoot1 = 62; // D Natural Minor (D4..D5) fits C4..E5 cleanly!
          pRoot2 = 64; // E Natural Minor (E4..E5) fits C4..E5 cleanly!
        }
      } else {
        pRoot2 = 62; // D Major (D4..D5)
      }
      return [
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(pRoot1, scaleId, false),
            'Play the ${_nn(pRoot1)} $scName ascending ($formula)!', scaleId),
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(pRoot1, scaleId, true),
            'Now play ${_nn(pRoot1)} $scName Up AND Down!', scaleId),
        _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(pRoot2, scaleId, false),
            'Bonus Key: Play the ${_nn(pRoot2)} $scName!', scaleId),
      ];
    }

    // Custom registered InstrumentModule fallback
    final mod = InstrumentRegistry.getModule(instrumentId);
    final timbre = mod.timbre;
    final dname = mod.displayName;
    final cRoot = mod.getScaleRootMidi(scaleId, twoOctave: false);
    final cAsc = _scale(cRoot, scaleId, false);
    final cUd = _scale(cRoot, scaleId, true);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      return [
        _makeMicMelodyEx(_slice(cAsc, 0, 5),
            '$dname: Match the first 5 notes of $scName ($formula)!', timbre),
        _makeMicMelodyEx(_slice(cAsc, 4, 8), '$dname: Climb the top half of $scName!', timbre),
        _makeMicMelodyEx(cAsc, '$dname: Full 1-Octave $scName!', timbre),
      ];
    }
    return [
      _makeScalePlayEx(
          instrumentId, cAsc, '$dname ${_nn(cRoot)} $scName ($formula)!', scaleId),
      _makeScalePlayEx(instrumentId, cUd, '$dname ${_nn(cRoot)} $scName Up & Down!', scaleId),
      _makeMajorMinorEx(cRoot, scaleId, timbre),
    ];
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
      _ph([60, 62, 64], [1.0, 1.0, 2.0], 'Read & Play from the Staff: Step up C – D – E!'),
      _ph([64, 62, 60], [1.0, 1.0, 2.0], 'Hot Cross Buns from Black-Ink Staff: Play E – D – C!'),
      _ph([64, 64, 65, 67], [1.0, 1.0, 1.0, 1.0], 'Ode to Joy Opening: Read & play E – E – F – G!'),
      _ph([67, 65, 64, 62, 60], [1.0, 1.0, 1.0, 1.0, 2.0],
          '5-Note Melody Walk Home: Read G – F – E – D – C!'),
    ];
    var teachTitle = 'Read & Play Your First 5 Staff Notes (C – D – E – F – G)';
    var teachBody =
        'Watch how notes alternate Line → Space → Line → Space as they climb! Read the black-ink noteheads from left to right and tap Listen first.';

    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        break;
      case MusicTheory.instrumentCello:
        clef = 'bass';
        introMidis = [48, 50, 52, 53, 55];
        phrases = [
          _ph([48, 50, 52], [1.0, 1.0, 2.0], 'Bass Staff Play-Along: Step up C3 – D3 – E3!'),
          _ph([52, 50, 48], [1.0, 1.0, 2.0], 'Hot Cross Buns in Bass Clef: Play E3 – D3 – C3!'),
          _ph([52, 52, 53, 55], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Opening in Bass Clef: E3 – E3 – F3 – G3!'),
          _ph([55, 53, 52, 50, 48], [1.0, 1.0, 1.0, 1.0, 2.0],
              '5-Note Bass Walk Home: G3 – F3 – E3 – D3 – C3!'),
        ];
        teachTitle = 'Read & Play Your First 5 Bass Staff Notes (C3 – G3)';
        teachBody =
            'C3 sits in the 2nd Bass space, D3 on the middle line, then E3, F3, and G3 climb right up! Read the black-ink notes left to right.';
        break;
      case MusicTheory.instrumentViolin:
        introMidis = [62, 64, 65, 67, 69];
        phrases = [
          _ph([62, 64, 65], [1.0, 1.0, 2.0],
              'Violin Staff Reading: Play D4 – E4 – F4 from the staff!'),
          _ph([65, 64, 62], [1.0, 1.0, 2.0], 'Step Down on D String: Read & play F4 – E4 – D4!'),
          _ph([64, 64, 65, 67], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Violin: Read E4 – E4 – F4 – G4!'),
          _ph([69, 67, 65, 64, 62], [1.0, 1.0, 1.0, 1.0, 2.0],
              'D-to-A Staff Walk Home: A4 – G4 – F4 – E4 – D4!'),
        ];
        teachTitle = 'Read & Play Your First 5 Violin Staff Notes (D4 – A4)';
        teachBody =
            'D4 sits right below the bottom line, E4 is Line 1, F4 is Space 1, G4 is Line 2, and A4 is Space 2! Read the black-ink notes left to right.';
        break;
      case MusicTheory.instrumentFlute:
        introMidis = [67, 69, 71, 72, 74];
        phrases = [
          _ph([67, 69, 71], [1.0, 1.0, 2.0], 'Flute Staff Reading: Step up G4 – A4 – B4!'),
          _ph([71, 69, 67], [1.0, 1.0, 2.0], 'Hot Cross Buns on Flute: Read B4 – A4 – G4!'),
          _ph([71, 71, 72, 74], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Flute: Read B4 – B4 – C5 – D5!'),
          _ph([74, 72, 71, 69, 67], [1.0, 1.0, 1.0, 1.0, 2.0],
              '5-Note Flute Walk Home: D5 – C5 – B4 – A4 – G4!'),
        ];
        teachTitle = 'Read & Play Your First 5 Flute Staff Notes (G4 – D5)';
        teachBody =
            'G4 sits on Line 2 (where the Treble Clef curls!), A4 is Space 2, B4 is the middle line, C5 is Space 3, and D5 is Line 4.';
        break;
      case MusicTheory.instrumentDizi:
        keySig = 'D';
        introMidis = [74, 76, 78, 79, 81];
        phrases = [
          _ph([74, 76, 78], [1.0, 1.0, 2.0],
              'Dizi Staff Reading (Key of D): Play D5 – E5 – F#5 (Do–Re–Mi)!'),
          _ph([78, 76, 74], [1.0, 1.0, 2.0],
              'Step Down on Dizi: Read F#5 – E5 – D5 (Mi–Re–Do)!'),
          _ph([78, 78, 79, 81], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Dizi: Read F#5 – F#5 – G5 – A5!'),
          _ph([81, 79, 78, 76, 74], [1.0, 1.0, 1.0, 1.0, 2.0],
              '5-Note Dizi Walk Home: A5 – G5 – F#5 – E5 – D5!'),
        ];
        teachTitle = 'Read & Play Your First 5 Dizi Staff Notes (D5 – A5)';
        teachBody =
            'In Key of D (2 sharps: F# and C#), D5 is Line 4, E5 is Space 4, F#5 is the top line, G5 sits on top, and A5 is the first ledger line!';
        break;
      case MusicTheory.instrumentTrumpet:
        keySig = 'Bb';
        preferFlats = true;
        introMidis = [58, 60, 62, 63, 65];
        phrases = [
          _ph([58, 60, 62], [1.0, 1.0, 2.0],
              'Trumpet Staff Reading (Key of Bb): Play Bb3 – C4 – D4!'),
          _ph([62, 60, 58], [1.0, 1.0, 2.0], 'Hot Cross Buns on Trumpet: Read D4 – C4 – Bb3!'),
          _ph([62, 62, 63, 65], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on Trumpet: Read D4 – D4 – Eb4 – F4!'),
          _ph([65, 63, 62, 60, 58], [1.0, 1.0, 1.0, 1.0, 2.0],
              '5-Note Trumpet Walk Home: F4 – Eb4 – D4 – C4 – Bb3!'),
        ];
        teachTitle = 'Read & Play Your First 5 Trumpet Notes (Bb3 – F4)';
        teachBody =
            'Read each black-ink note on the staff in Key of Bb (2 flats: Bb and Eb) and match your 3 brass valves + breath!';
        break;
      case MusicTheory.instrumentVoice:
        if (home <= 52) {
          clef = 'bass';
          introMidis = [48, 50, 52, 53, 55];
          phrases = [
            _ph([48, 50, 52], [1.0, 1.0, 2.0],
                'Read & Sing from Bass Staff: Do – Re – Mi (C3 – D3 – E3)!'),
            _ph([52, 50, 48], [1.0, 1.0, 2.0], 'Read & Sing Down: Mi – Re – Do (E3 – D3 – C3)!'),
            _ph([52, 52, 53, 55], [1.0, 1.0, 1.0, 1.0],
                'Ode to Joy Singing Motif: E3 – E3 – F3 – G3!'),
            _ph([55, 53, 52, 50, 48], [1.0, 1.0, 1.0, 1.0, 2.0],
                '5-Note Scale Walk Home: Sol – Fa – Mi – Re – Do!'),
          ];
        }
        break;
      default:
        final mod = InstrumentRegistry.getModule(instrumentId);
        clef = mod.defaultClef;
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
              '$dname Staff Reading: Step up ${_fn(n0)} – ${_fn(n1)} – ${_fn(n2)}!'),
          _ph([n2, n1, n0], [1.0, 1.0, 2.0],
              'Step Down on $dname: Read & play ${_fn(n2)} – ${_fn(n1)} – ${_fn(n0)}!'),
          _ph([n2, n2, n3, n4], [1.0, 1.0, 1.0, 1.0],
              'Ode to Joy Motif on $dname: Read ${_fn(n2)} – ${_fn(n2)} – ${_fn(n3)} – ${_fn(n4)}!'),
          _ph([n4, n3, n2, n1, n0], [1.0, 1.0, 1.0, 1.0, 2.0], '5-Note $dname Walk Home!'),
        ];
        teachTitle = 'Read & Play Your First 5 $dname Staff Notes (${_fn(n0)} – ${_fn(n4)})';
        teachBody =
            'Read each black-ink note on the ${_cap(clef)} staff from left to right and tap Listen first!';
    }

    final teachCard = <String, dynamic>{
      'title': teachTitle,
      'body': teachBody,
      'clef': clef,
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
    final exs = <_Ex>[
      _makeMajorMinorEx(60, 'major', timbre),
      _makeIntervalEx(60, 7, timbre),
    ];
    if (instrumentId == MusicTheory.instrumentGuitar) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentGuitar, 'pop_classic'));
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentUkulele, 'pop_classic'));
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, _scale(62, 'major', false),
          'Violin Boss: D Major Scale in tune!', true, 78));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, _scale(48, 'major', false),
          'Cello Boss: C Major Scale in tune!', true, 72));
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      exs.add(_makeMicMelodyEx([home, home + 4, home + 7, home + 12],
          'Singing Boss: Full Major Arpeggio to High Do!', 'voice'));
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      exs.add(_makeChordProgressionEx(MusicTheory.instrumentPiano, 'pop_classic'));
    } else {
      final dname = mod.displayName;
      final rootM = mod.getScaleRootMidi('major', twoOctave: false);
      if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        exs.add(_makeMicMelodyEx([rootM, rootM + 4, rootM + 7, rootM + 12],
            '$dname Boss: Full Major Arpeggio!', timbre));
      } else {
        exs.add(_makeScalePlayEx(instrumentId, _scale(rootM, 'major', false),
            '$dname Boss: ${_nn(rootM)} Major Scale Challenge!', 'major'));
      }
    }

    final isBass = mod.defaultClef == 'bass';
    exs.add(<String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Read this ${isBass ? 'Bass' : 'Treble'} Clef note to win the Boss Trophy!',
      'hint': 'Count lines and spaces carefully!',
      'staff_clef': isBass ? 'bass' : 'treble',
      'staff_midis': <int>[isBass ? 50 : 72],
      'audio_note': isBass ? 50 : 72,
      'timbre': timbre,
      'choices': <String>['A', 'C', 'D', 'G'],
      'correct_index': isBass ? 2 : 1,
    });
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

  static _Ex _makeEarNoteEx(int targetMidi, List<int> pool, String timbre, [String clef = '']) {
    final choices = <String>[];
    var correctIdx = 0;
    for (var i = 0; i < pool.length; i++) {
      final m = pool[i];
      choices.add('${_nn(m)} (${_sol(m)})');
      if (m == targetMidi) correctIdx = i;
    }
    var resolvedClef = clef;
    if (resolvedClef.isEmpty) {
      final tmod = InstrumentRegistry.getModuleByTimbre(timbre);
      resolvedClef =
          tmod != null ? tmod.defaultClef : (timbre == 'cello' ? 'bass' : 'treble');
    }
    return <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen carefully! Which note did you hear?',
      'hint': 'Tap Listen Again to compare the pitch.',
      'audio_note': targetMidi,
      'staff_clef': resolvedClef,
      'staff_midis': <int>[targetMidi],
      'timbre': timbre,
      'choices': choices,
      'correct_index': correctIdx,
    };
  }

  static String _intervalKidHint(int semitones, String fallback) =>
      MusicTheory.intervals[semitones]?['kid_hint'] ?? fallback;

  static _Ex _makeIntervalEx(int root, int semitones, String timbre) {
    final correctName = MusicTheory.intervalName(semitones);
    const allSemis = [2, 3, 4, 5, 7, 12];
    final choices = <String>[correctName];
    for (final s in allSemis) {
      final nm = MusicTheory.intervalName(s);
      if (nm != correctName && choices.length < 4) choices.add(nm);
    }
    final shift = (root + semitones) % choices.length;
    final rotated = _rotate(choices, shift);
    return <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this musical jump! What interval is it?',
      'hint': _intervalKidHint(semitones, 'Count how far apart the two notes sound!'),
      'audio_melody': <int>[root, root + semitones],
      'staff_clef': 'treble',
      'staff_midis': <int>[root, root + semitones],
      'timbre': timbre,
      'choices': rotated,
      'correct_index': rotated.indexOf(correctName),
    };
  }

  static _Ex _makeMajorMinorEx(int root, String quality, String timbre) {
    final midis = <int>[root, root + (quality == 'major' ? 4 : 3), root + 7];
    return <String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this chord! Does it sound Major (bright) or Minor (cozy/moody)?',
      'hint':
          'Major chords feel sunny and triumphant; Minor chords feel gentle or mysterious.',
      'audio_chord': midis,
      'timbre': timbre,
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

  // ignore: unused_element
  static _Ex _makeUkuleleStringEx(int stringIdx, String prompt) {
    return <String, dynamic>{
      'type': 'ukulele_string_find',
      'prompt': prompt,
      'hint': 'From left to right: G – C – E – A (Good Cats Eat Apples)!',
      'target_string': stringIdx,
      'target_fret': 0,
      'timbre': 'ukulele',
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

  static _Ex _makeBowedEx(String instrumentId, List<int> notes, String prompt,
      bool metronomeDefault, int bpm) {
    return <String, dynamic>{
      'type': 'bowed_play_along',
      'instrument_id': instrumentId,
      'prompt': prompt,
      'hint':
          'Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.',
      'target_midis': List<int>.from(notes),
      'clef': instrumentId == MusicTheory.instrumentCello ? 'bass' : 'treble',
      'metronome_default': metronomeDefault,
      'bpm': bpm,
      'timbre': instrumentId,
    };
  }

  static _Ex _makeScalePlayEx(String instrumentId, List<int> notes, String prompt, String scaleId,
      [int startFret = 1, int numFrets = 4]) {
    final scInfo = MusicTheory.scales[scaleId] ?? MusicTheory.scales['major']!;
    final formula = _str(scInfo['formula']);
    final timbre = InstrumentRegistry.getModule(instrumentId).timbre;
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
    final pStart = _clampi(lo - _posmod(lo, 12), 36, 60);
    final pEnd = _clampi(math.max(pStart + 16, hi + (12 - _posmod(hi, 12)) % 12), 60, 84);
    return <String, dynamic>{
      'type': 'scale_play',
      'instrument_id': instrumentId,
      'scale_id': scaleId,
      'prompt': prompt,
      'hint': 'Scale step pattern: $formula. Follow each note cleanly across the octaves!',
      'target_midis': List<int>.from(notes),
      'piano_start_midi': pStart,
      'piano_end_midi': pEnd,
      'start_fret': startFret,
      'num_frets': numFrets,
      'timbre': timbre,
    };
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
              false, 72),
          _makeBowedEx(MusicTheory.instrumentViolin, [69, 71, 73, 74, 76, 78, 80, 81],
              'High A & E String Climb: A4 up to high A5!', false, 74),
          _makeBowedEx(MusicTheory.instrumentViolin, [76, 78, 80, 81, 83, 84],
              '3rd Position Peak: Climb up the E string to C6!', false, 70),
        ];
      case MusicTheory.instrumentCello:
        return [
          _makeBowedEx(MusicTheory.instrumentCello, [36, 40, 43, 48, 52, 55, 60],
              'All 4 Strings Crossing: C2 -> E2 -> G2 -> C3 -> E3 -> G3 -> C4 (2 full octaves!)',
              false, 66),
          _makeBowedEx(MusicTheory.instrumentCello, [50, 52, 54, 55, 57, 59, 60, 62],
              'D & A String Climb: D3 up to D4!', false, 68),
          _makeBowedEx(MusicTheory.instrumentCello, [57, 59, 60, 62, 64, 65],
              '4th Position Intro: Shift up the A string to F4!', false, 64),
        ];
      case MusicTheory.instrumentGuitar:
        return [
          _makeScalePlayEx(MusicTheory.instrumentGuitar, [40, 45, 50, 55, 59, 64, 67, 69],
              'Across All 6 Strings (E2 -> A4, Frets 0–5): Over 2 octaves!', 'major', 1, 7),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, [45, 48, 50, 52, 55, 57, 60, 64, 67, 69],
              'Up-the-Neck Position 5 (Frets 5–8): 2-Octave A Minor Pentatonic!', 'pentatonic',
              5, 5),
          _makeEarNoteEx(69, [45, 57, 64, 69], 'guitar'),
        ];
      case MusicTheory.instrumentUkulele:
        return [
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 62, 64, 65, 67, 69, 71, 72, 74, 76],
              'Extended Ukulele Climb (C4 -> E5, Frets 0–7)!', 'major', 1, 7),
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [69, 71, 72, 74, 76, 77, 79, 81],
              'High-Neck Ukulele (Frets 5–12): A4 up to high A5!', 'minor', 5, 8),
          _makeEarNoteEx(76, [64, 69, 72, 76], 'ukulele'),
        ];
      case MusicTheory.instrumentVoice:
        final lowStart = math.max(48, home - 3);
        return [
          _makeMicMelodyEx([lowStart, home, home + 4, home + 7, home + 12],
              'Register Bridge: Warm low ${_fn(lowStart)} up to high ${_fn(home + 12)}!', 'voice'),
          _makeMicMelodyEx([home, home + 4, home + 7, home + 12, home + 14, home + 12],
              'Extended Head Voice Peak: Reach up to ${_fn(home + 14)}!', 'voice'),
          _makeMicMelodyEx([home + 12, home + 7, home + 4, home, lowStart],
              'Smooth 1.5-Octave Descending Glide!', 'voice'),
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
        final sr = mod.sprintRange;
        final lo = _clampi(sr.min, 36, 72);
        final hi = _clampi(sr.max, lo + 7, 86);
        final mid = lo + (hi - lo) ~/ 2;
        final octTop = math.min(hi, lo + 12);
        final dname = mod.displayName;
        final clef = mod.defaultClef;
        if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
          return [
            _makeMicNoteEx(lo, '$dname Low Register: Hold ${_fn(lo)} steady!', timbre),
            _makeMicNoteEx(mid, '$dname Middle Register: Hold ${_fn(mid)} steady!', timbre),
            _makeMicNoteEx(octTop, '$dname Upper Register: Hold ${_fn(octTop)} steady!', timbre),
            _makeMicMelodyEx([lo, lo + 4, lo + 7, octTop],
                '$dname Range Explorer: Climb from ${_fn(lo)} to ${_fn(octTop)}!', timbre),
            _makeMicMelodyEx(
                [octTop, lo + 7, lo + 4, lo], '$dname Smooth Descending Glide!', timbre),
          ];
        }
        return [
          _makeScalePlayEx(instrumentId, [lo, lo + 2, lo + 4, lo + 7, octTop],
              '$dname Range Explorer (${_fn(lo)} – ${_fn(hi)}): Climb cleanly!', 'major'),
          _makeMicNoteEx(
              lo, '$dname Low-Range Target: Match ${_fn(lo)} (${_sol(lo)})!', timbre),
          _makeMicNoteEx(
              mid, '$dname Mid-Range Target: Match ${_fn(mid)} (${_sol(mid)})!', timbre),
          _makeMicNoteEx(octTop,
              '$dname Upper-Range Target: Match ${_fn(octTop)} (${_sol(octTop)})!', timbre),
          _makeEarNoteEx(hi, [lo, lo + 4, mid, hi], timbre, clef),
        ];
    }
  }

  static List<_Ex> _genMultiOct2octScales(String instrumentId, String timbre, int home) {
    switch (instrumentId) {
      case MusicTheory.instrumentViolin:
        return [
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(55, 'major', false, 2),
              'Violin 2-Octave G Major Scale (G3 -> G5 across all 4 strings!)', false, 76),
          _makeBowedEx(MusicTheory.instrumentViolin, _scale(57, 'minor', false, 2),
              'Violin 2-Octave A Natural Minor Scale (A3 -> A5)!', true, 78),
          _makeBowedEx(MusicTheory.instrumentViolin,
              [55, 59, 62, 67, 71, 74, 79, 74, 71, 67, 62, 59, 55],
              '2-Octave G Major Arpeggio (Up & Down)!', true, 76),
        ];
      case MusicTheory.instrumentCello:
        return [
          _makeBowedEx(MusicTheory.instrumentCello, _scale(36, 'major', false, 2),
              'Cello 2-Octave C Major Scale (C2 -> C4 across all 4 strings!)', false, 70),
          _makeBowedEx(MusicTheory.instrumentCello, _scale(43, 'major', false, 2),
              'Cello 2-Octave G Major Scale (G2 -> G4)!', true, 72),
          _makeBowedEx(MusicTheory.instrumentCello,
              [36, 40, 43, 48, 52, 55, 60, 55, 52, 48, 43, 40, 36],
              '2-Octave C Major Arpeggio (Up & Down)!', true, 70),
        ];
      case MusicTheory.instrumentGuitar:
        return [
          _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(40, 'minor', false, 2),
              'Guitar 2-Octave E Natural Minor Scale (E2 -> E4, all 6 strings!)', 'minor', 1, 5),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, _scale(43, 'major', false, 2),
              'Guitar 2-Octave G Major Scale (G2 -> G4, Frets 1–7)!', 'major', 1, 7),
          _makeScalePlayEx(MusicTheory.instrumentGuitar, [40, 43, 47, 52, 55, 59, 64],
              '2-Octave E Minor Arpeggio across all 6 strings!', 'minor', 1, 5),
        ];
      case MusicTheory.instrumentUkulele:
        return [
          _makeScalePlayEx(MusicTheory.instrumentUkulele,
              [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79],
              'Extended Ukulele C Major (C4 -> G5, Frets 0–10)!', 'major', 1, 9),
          _makeScalePlayEx(MusicTheory.instrumentUkulele, [60, 64, 67, 72, 76, 79],
              'Extended C Major Arpeggio (1.5 Octaves up the neck)!', 'major', 1, 9),
          _makeMajorMinorEx(72, 'major', 'ukulele'),
        ];
      case MusicTheory.instrumentVoice:
        final sc = _scale(home, 'major', false, 1);
        sc.add(home + 14);
        sc.add(home + 16);
        return [
          _makeMicMelodyEx([home, home + 4, home + 7, home + 12, home + 16],
              'Extended Arpeggio Climb (1.3 Octaves: Do-Mi-Sol-Do-Mi)!', 'voice'),
          _makeMicMelodyEx(sc, 'Extended Major Scale Past the Octave!', 'voice'),
          _makeMicMelodyEx(
              [home + 12, home + 11, home + 9, home + 7, home + 5, home + 4, home + 2, home],
              'Full Descending Octave Control!', 'voice'),
        ];
      case MusicTheory.instrumentPiano:
        // Piano 2-Octave Scales & Arpeggios!
        return [
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(48, 'major', false, 2),
              '2-Octave C Major Scale (C3 -> C5 across Bass & Treble!)', 'major'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(55, 'major', false, 2),
              '2-Octave G Major Scale (G3 -> G5 — watch F# in both octaves!)', 'major'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, [48, 52, 55, 60, 64, 67, 72],
              '2-Octave C Major Arpeggio (C3–E3–G3–C4–E4–G4–C5)!', 'major'),
          _makeScalePlayEx(MusicTheory.instrumentPiano, _scale(57, 'minor', false, 2),
              '2-Octave A Natural Minor Scale (A3 -> A5)!', 'minor'),
        ];
      default:
        final mod = InstrumentRegistry.getModule(instrumentId);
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
            _makeMicMelodyEx(majSc, '$dname Extended Major Scale!', timbre),
            _makeMicMelodyEx(arp, '$dname Extended Major Arpeggio!', timbre),
            _makeMicMelodyEx(minSc, '$dname Extended Minor Scale!', timbre),
            _makeMicMelodyEx(minArp, '$dname Extended Minor Arpeggio!', timbre),
          ];
        }
        return [
          _makeScalePlayEx(instrumentId, majSc,
              '$dname ${_nn(majRoot)} Major Scale (${majOcts == 2 ? '2 Octaves' : 'Full Range'})!',
              'major'),
          _makeScalePlayEx(instrumentId, arp, '$dname Extended Major Arpeggio!', 'major'),
          _makeScalePlayEx(
              instrumentId, minSc, '$dname ${_nn(minRoot)} Natural Minor Scale!', 'minor'),
          _makeScalePlayEx(instrumentId, minArp, '$dname Extended Minor Arpeggio!', 'minor'),
        ];
    }
  }

  static List<_Ex> _genStaffLedgerAndGrand(String timbre, bool includeGrand) {
    var items = <Map<String, dynamic>>[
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
            'High Treble Ledger Line: Identify this soaring note (2 octaves above Middle C)!'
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
        'prompt': 'Ledger Lines Above Bass: Which note climbs above the Bass staff?'
      },
    ];
    if (includeGrand) {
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
          'prompt': 'Grand Staff Boss: Spot High C6 two octaves above Middle C!'
        },
      ];
    }

    const allChoices = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
    final exs = <_Ex>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final m = _toInt(it['midi']);
      final cl = _str(it['clef']);
      final correct = includeGrand ? _fn(m) : _nn(m);
      final choices = <String>[correct];
      final oct = (m / 12.0).floor() - 1;
      for (final c in allChoices) {
        final cand = includeGrand ? '$c$oct' : c;
        if (cand != correct && choices.length < 4) choices.add(cand);
      }
      final shift = (i + m) % choices.length;
      final rotated = _rotate(choices, shift);
      exs.add(<String, dynamic>{
        'type': 'multiple_choice',
        'prompt': _str(it['prompt']),
        'hint': 'Count step-by-step from the top/bottom staff line onto each ledger line!',
        'staff_clef': cl,
        'staff_midis': <int>[m],
        'force_black_ink': true,
        'audio_note': m,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correct),
      });
    }
    return exs;
  }

  static List<_Ex> _genWideIntervals(String timbre) {
    const pairs = <List<int>>[
      [55, 9], // Major 6th (G3 -> E4)
      [53, 11], // Major 7th (F3 -> E4)
      [55, 14], // Major 9th (G3 -> A4)
      [48, 16], // Major 10th (C3 -> E4)
      [48, 24], // Double Octave (C3 -> C5!)
    ];
    const poolSemis = [8, 9, 10, 11, 12, 14, 16, 19, 24];
    final exs = <_Ex>[];
    for (var i = 0; i < pairs.length; i++) {
      final root = pairs[i][0];
      final semi = pairs[i][1];
      final correctName = MusicTheory.intervalName(semi);
      final choices = <String>[correctName];
      for (final s in poolSemis) {
        final nm = MusicTheory.intervalName(s);
        if (nm != correctName && choices.length < 4) choices.add(nm);
      }
      final shift = (root + semi) % choices.length;
      final rotated = _rotate(choices, shift);
      exs.add(<String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'Wide & Compound Interval! Listen & read the Grand Staff — what jump is this?',
        'hint': _intervalKidHint(
            semi, 'Compare to 1 Octave (12 semitones) or 2 Octaves (24 semitones)!'),
        'audio_melody': <int>[root, root + semi],
        'staff_clef': 'grand',
        'staff_midis': <int>[root, root + semi],
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correctName),
      });
    }
    return exs;
  }

  // ===========================================================================
  // Pop Music Bootcamp Generators (4-Chord Formula, Grooves, 7th/Sus/Inversions, Capo & Transposition)
  // ===========================================================================

  static List<_Ex> _genPopFourChordFormula(String instrumentId, String timbre, int home) {
    final exs = <_Ex>[
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "In Pop Music's Nashville Number System, why is 'vi' written in lowercase while 'I', 'IV', and 'V' are UPPERCASE?",
        'hint': 'Look at C, F, G (bright Major) vs. Am (cozy Minor)!',
        'audio_chord': <int>[69, 72, 76],
        'timbre': timbre,
        'choices': <String>[
          'Lowercase = Minor chord, UPPERCASE = Major chord!',
          'Lowercase means play quieter',
          'Lowercase means skip that bar',
        ],
        'correct_index': 0,
        'teach_card': <String, dynamic>{
          'title': 'The 4-Chord Pop Formula: I – V – vi – IV',
          'body':
              'Hundreds of hit pop songs use the same 4-chord recipe! UPPERCASE numbers (I, IV, V) are bright Major chords (C, F, G), while lowercase (vi) is a warm Minor chord (Am).',
          'clef': 'treble',
          'midis': <int>[60, 64, 67],
          'key_signature': 'C',
          'time_signature': '4/4',
          'rhythm_symbol': '',
          'timbre': timbre,
        },
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'In the key of C Major, which 4 chords are the famous Pop Chorus progression I – V – vi – IV?',
        'hint': 'Count up C(1), D(2), E(3), F(4), G(5), A(6)!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': timbre,
        'choices': <String>['C – G – Am – F', 'C – D – E – F', 'Am – Bm – Cm – Dm'],
        'correct_index': 0,
      },
    ];
    if (const [
      MusicTheory.instrumentPiano,
      MusicTheory.instrumentGuitar,
      MusicTheory.instrumentUkulele,
    ].contains(instrumentId)) {
      exs.add(_makeChordProgressionEx(instrumentId, 'pop_classic'));
      exs.add(_makeChordProgressionEx(instrumentId, 'campfire'));
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs.add(_makeBowedEx(MusicTheory.instrumentViolin, [72, 71, 69, 65, 67, 72],
          'Pop Chorus Hook on Violin (over I – V – vi – IV)!', true, 92));
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs.add(_makeBowedEx(MusicTheory.instrumentCello, [48, 43, 45, 41, 48],
          'Pop Bassline on Cello (C – G – A – F -> C)!', true, 84));
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      exs.add(_makeMicMelodyEx([home + 7, home + 7, home + 9, home + 7, home + 4],
          'Sing this catchy Pop Chorus hook!', 'voice'));
    } else {
      final mod = InstrumentRegistry.getModule(instrumentId);
      final dname = mod.displayName;
      final rootM = mod.getScaleRootMidi('major', twoOctave: false);
      final hook = <int>[rootM + 7, rootM + 7, rootM + 9, rootM + 7, rootM + 4];
      if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        exs.add(_makeMicMelodyEx(hook, '$dname: Play this catchy Pop Chorus hook!', timbre));
      } else {
        exs.add(_makeStaffPlayPhraseEx(
          instrumentId,
          timbre,
          mod.defaultClef,
          'C',
          '4/4',
          hook,
          [1.0, 1.0, 1.0, 1.0, 2.0],
          'Pop Chorus Hook on $dname (over I – V – vi – IV)!',
          'Read & play this catchy pop hook over the 4-chord progression!',
        ));
      }
    }
    return exs;
  }

  static List<_Ex> _genPopGroovesStrumming() {
    return [
      _tap('Pop Backbeat Pulse: Lock into beats 1, 2, 3, 4 & (the modern pop lift)!',
          'Four steady hits plus a quick upbeat bounce right before the next bar!', 92,
          [0.0, 1.0, 2.0, 3.0, 3.5]),
      _tap('THE ISLAND STRUM (D – D U – U D U): Tap the #1 acoustic pop rhythm!',
          'Notice the sneaky rest on Beat 3 — tap 1, 2-and, (rest 3), and-4-and!', 86,
          [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]),
      _tap('Upbeat Synth-Pop Bounce (1, 2-and, 3, 4-and)!', 'Feel that bouncy pop chorus energy!',
          96, [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]),
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Why does the Island Strum (D – D U – U D U) sound so groovy in pop songs?',
        'hint': 'Watch what happens on Beat 3!',
        'choices': <String>[
          'Skipping Beat 3 creates a catchy syncopated bounce!',
          'It has no tempo',
          'You only play one note',
        ],
        'correct_index': 0,
      },
    ];
  }

  static List<_Ex> _genPopColorChords(String instrumentId, String timbre, int home) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final colorTeachCard = <String, dynamic>{
      'title': 'Pop Color Chords: 7ths, Add9 & Sus4',
      'body':
          'Adding one extra sparkle note transforms plain triads into dreamy modern pop chords: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), Cadd9, and floating Dsus4!',
      'clef': isBass ? 'bass' : 'treble',
      'midis': isBass ? <int>[41, 45, 48, 52] : <int>[65, 69, 72, 76],
      'key_signature': 'C',
      'time_signature': '4/4',
      'rhythm_symbol': '',
      'timbre': timbre,
    };
    var exs = <_Ex>[];
    if (instrumentId == MusicTheory.instrumentGuitar) {
      exs = [
        _makeGuitarChordEx('Fmaj7', true),
        _makeGuitarChordEx('Cadd9', true),
        _makeGuitarChordEx('Em7', true),
        _makeGuitarChordEx('Dsus4', true),
      ];
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      exs = [
        _makeUkuleleChordEx('Am7', true),
        _makeUkuleleChordEx('Em7', true),
        _makeUkuleleChordEx('Cadd9', true),
        _makeUkuleleChordEx('G7', true),
      ];
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      for (final sym in const ['Fmaj7', 'Am7', 'G_inv', 'F_inv']) {
        final ch = MusicTheory.pianoChords[sym];
        if (ch == null) continue;
        exs.add(<String, dynamic>{
          'type': 'piano_chord_build',
          'prompt': 'Pop Piano Voicing: Build ${_str(ch['name'])} (${_str(ch['symbol'])})!',
          'hint': _str(ch['hint']),
          'chord_symbol': sym,
          'target_midis': List<int>.from((ch['midis'] as List?) ?? const []),
          'show_guide': true,
          'timbre': 'piano',
        });
      }
    } else if (instrumentId == MusicTheory.instrumentViolin) {
      exs = [
        _makeBowedEx(MusicTheory.instrumentViolin, [65, 69, 72, 76],
            'Pop Fmaj7 Arpeggio on Violin (F – A – C – E)!', false, 76),
        _makeBowedEx(MusicTheory.instrumentViolin, [69, 72, 76, 79],
            'Pop Am7 Arpeggio on Violin (A – C – E – G)!', false, 76),
        _makeBowedEx(MusicTheory.instrumentViolin, [67, 71, 74, 77],
            'Pop G7 Tension Arpeggio (G – B – D – F)!', true, 78),
      ];
    } else if (instrumentId == MusicTheory.instrumentCello) {
      exs = [
        _makeBowedEx(MusicTheory.instrumentCello, [41, 45, 48, 52],
            'Pop Fmaj7 Arpeggio on Cello (F – A – C – E)!', false, 72),
        _makeBowedEx(MusicTheory.instrumentCello, [45, 48, 52, 55],
            'Pop Am7 Arpeggio on Cello (A – C – E – G)!', false, 72),
        _makeBowedEx(MusicTheory.instrumentCello, [43, 47, 50, 53],
            'Pop G7 Arpeggio on Cello (G – B – D – F)!', true, 74),
      ];
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      exs = [
        _makeMicMelodyEx([home, home + 4, home + 7, home + 11],
            'Sing a dreamy Pop Major 7th Arpeggio!', 'voice'),
        _makeMicMelodyEx([home, home + 3, home + 7, home + 10],
            'Sing a smooth Pop Minor 7th Arpeggio!', 'voice'),
        _makeMajorMinorEx(65, 'major', timbre),
      ];
    } else {
      final dname = mod.displayName;
      final sr = mod.sprintRange;
      final rootC = _clampi(mod.getScaleRootMidi('major', twoOctave: false), sr.min,
          math.max(sr.min, sr.max - 11));
      if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        exs = [
          _makeMicMelodyEx([rootC, rootC + 4, rootC + 7, rootC + 11],
              '$dname: Dreamy Pop Major 7th Arpeggio!', timbre),
          _makeMicMelodyEx([rootC, rootC + 3, rootC + 7, rootC + 10],
              '$dname: Smooth Pop Minor 7th Arpeggio!', timbre),
          _makeMajorMinorEx(rootC, 'major', timbre),
        ];
      } else {
        exs = [
          _makeScalePlayEx(instrumentId, [rootC, rootC + 4, rootC + 7, rootC + 11],
              '$dname Pop Major 7th Arpeggio!', 'major'),
          _makeScalePlayEx(instrumentId, [rootC, rootC + 3, rootC + 7, rootC + 10],
              '$dname Pop Minor 7th Arpeggio!', 'minor'),
          _makeMajorMinorEx(rootC, 'major', timbre),
        ];
      }
    }
    if (exs.isNotEmpty) exs[0]['teach_card'] = colorTeachCard;
    return exs;
  }

  static List<_Ex> _genPopKeysAndCapo(String timbre) {
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'A hit pop song is in Key of D Major (2 semitones higher than C). Where do you put a Capo to play easy Key of C shapes?',
        'hint':
            'Every fret on a guitar/ukulele raises the pitch by 1 semitone! C -> C# (1) -> D (2)!',
        'audio_melody': <int>[60, 62],
        'timbre': timbre,
        'choices': <String>['Capo Fret 2', 'Capo Fret 5', 'Capo Fret 7'],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            "You're playing I – V – vi – IV in Key of G Major instead of C Major. What are the 4 chords now?",
        'hint': 'Count up the G Major scale: G(1), A(2), B(3), C(4), D(5), E(6)!',
        'audio_chord': <int>[67, 71, 74],
        'timbre': timbre,
        'choices': <String>['G – D – Em – C', 'G – A – B – C', 'D – A – Bm – G'],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'A singer says a pop song is too high for their voice! What should you do?',
        'hint':
            'You can move the entire chord progression to a lower key while keeping the same Roman numerals!',
        'audio_melody': <int>[67, 60],
        'timbre': timbre,
        'choices': <String>[
          'Transpose the song DOWN to a comfortable key',
          'Play twice as fast',
          'Only play drum beats',
        ],
        'correct_index': 0,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt':
            'A song is in Bb Major (3 semitones above G). If you put a Guitar Capo on Fret 3, which easy chord shapes do you play?',
        'hint': 'G + 3 frets = G# (1) -> A (2) -> Bb (3)!',
        'audio_chord': <int>[70, 74, 77],
        'timbre': timbre,
        'choices': <String>[
          'Easy Key of G shapes (G – D – Em – C)!',
          'All barre chords',
          'Only open strings',
        ],
        'correct_index': 0,
      },
    ];
  }

  // ===========================================================================
  // World Cultural Scales & Wind/Brass Helper
  // ===========================================================================

  static _Ex _makeWindBrassEx(String instrumentId, List<int> notes, String prompt,
      [bool interactiveValves = false]) {
    var hint =
        'Match each note in the green pitch-meter zone, or tap the instrument to practice fingerings quietly!';
    if (instrumentId == MusicTheory.instrumentDizi) {
      hint =
          'Follow the 6 bamboo finger holes (● closed, ○ open) and watch for Overblow in the bright upper octave!';
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      hint =
          'Press the matching Brass Valves (1, 2, 3) and match your lip buzz partial — or blow into your mic!';
    }
    return <String, dynamic>{
      'type': 'wind_brass_play',
      'instrument_id': instrumentId,
      'prompt': prompt,
      'hint': hint,
      'target_midis': List<int>.from(notes),
      'interactive_valves': interactiveValves,
      'timbre': InstrumentRegistry.getModule(instrumentId).timbre,
    };
  }

  static String _worldShortName(Map<String, dynamic> ws) => _str(ws['name']).split(' (')[0];

  static List<_Ex> _genWorldScaleLesson(
      List<String> scaleIds, String instrumentId, String timbre) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final isBass = mod.defaultClef == 'bass';
    final exs = <_Ex>[];
    for (final sid in scaleIds) {
      final ws = MusicTheory.worldScales[sid];
      if (ws == null) continue;
      var rootM = _toInt(ws['root_midi'], 60);
      if (isBass) {
        rootM -= 12;
      } else if (instrumentId == MusicTheory.instrumentDizi && rootM < 69) {
        rootM += 12;
      }
      final midis = _world(sid, rootM, false);
      final prompt = '${_str(ws['culture'])} — ${_str(ws['name'])} (${_str(ws['formula'])})!';

      if (const [
        MusicTheory.instrumentFlute,
        MusicTheory.instrumentDizi,
        MusicTheory.instrumentTrumpet,
      ].contains(instrumentId)) {
        exs.add(_makeWindBrassEx(instrumentId, midis, prompt, false));
      } else if (instrumentId == MusicTheory.instrumentViolin ||
          instrumentId == MusicTheory.instrumentCello) {
        exs.add(_makeBowedEx(instrumentId, midis, prompt, false, 72));
      } else if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
        exs.add(_makeMicMelodyEx(_slice(midis, 0, math.min(6, midis.length)), prompt, timbre));
      } else if (instrumentId == MusicTheory.instrumentGuitar ||
          instrumentId == MusicTheory.instrumentUkulele) {
        exs.add(_makeScalePlayEx(instrumentId, midis, prompt, 'minor', 1, 7));
      } else {
        exs.add(_makeScalePlayEx(instrumentId, midis, prompt, 'minor'));
      }
    }
    // Add a quick listening reflection question at the end
    final firstWs = MusicTheory.worldScales[scaleIds.first] ??
        MusicTheory.worldScales['chinese_gong']!;
    exs.add(<String, dynamic>{
      'type': 'multiple_choice',
      'prompt': 'Listen to this cultural phrase! Which musical tradition does it come from?',
      'hint': _str(firstWs['story']),
      'audio_melody': List<int>.from((firstWs['sample_melody'] as List?) ?? const []),
      'timbre': InstrumentRegistry.getModule(_str(firstWs['signature_inst'])).timbre,
      'choices': <String>[
        '${_str(firstWs['culture'])} (${_worldShortName(firstWs)})',
        'Standard Western Chromatic',
        'Single Repeated Drum Note',
      ],
      'correct_index': 0,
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
        'hint': _str(ws['story']),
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

  static _Ex _makeMicNoteEx(int targetMidi, String prompt, String timbre) {
    return <String, dynamic>{
      'type': 'mic_pitch_match',
      'prompt': prompt,
      'hint':
          'Tap Listen Again, then sing or play into your mic! Watch the green zone on the Pitch Meter.',
      'target_midi': targetMidi,
      'hold_seconds': 0.72,
      'timbre': timbre,
    };
  }

  static _Ex _makeMicMelodyEx(List<int> midis, String prompt, String timbre) {
    return <String, dynamic>{
      'type': 'mic_melody_sing',
      'prompt': prompt,
      'hint': 'Listen to the melody first, then sing each glowing pitch bar in order!',
      'target_midis': List<int>.from(midis),
      'hold_per_note': 0.55,
      'timbre': timbre,
    };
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
        'timbre': timbre,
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
    return [
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'How many notes make a standard triad chord (like C – E – G)?',
        'hint': 'Tri-ad means THREE (like triangle or tricycle)!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': timbre,
        'choices': <String>['2 notes', '3 notes', '5 notes'],
        'correct_index': 1,
      },
      <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': "In the key of C Major, which chord is the 'I' (Home) chord?",
        'hint': 'Chord I is always built right on the home note of the key!',
        'audio_chord': <int>[60, 64, 67],
        'timbre': timbre,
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
        'timbre': timbre,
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
  // skill_concept schema (maps 1:1 onto AppState.recordSkillAttempt):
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
    final pc = _posmod(m, 12);
    if (pc == 0 || pc == 5 || _blackPcs.contains(pc)) return m - 1;
    return m - 2;
  }

  static int _diatonicStepAbove(int m) {
    final pc = _posmod(m, 12);
    if (pc == 4 || pc == 11 || _blackPcs.contains(pc)) return m + 1;
    return m + 2;
  }

  static int _reviewRoot(String instrumentId, String vocalRangeId, MidiRange rng) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final hiRoot = math.max(rng.min, rng.max - 7);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      final vr = MusicTheory.getVocalRange(vocalRangeId);
      var homeV = _toInt(vr['home_midi'], rng.min);
      final pr = _appPersonalVocalRange();
      if (pr['calibrated'] == true) homeV = _toInt(pr['low'], rng.min) + 2;
      return _clampi(homeV, rng.min, hiRoot);
    }
    return _clampi(_getFirstOctaveRoot(instrumentId, 60), rng.min, hiRoot);
  }

  static dynamic _deepCopy(dynamic v) {
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries) e.key.toString(): _deepCopy(e.value),
      };
    }
    if (v is List) return [for (final e in v) _deepCopy(e)];
    return v;
  }

  static Map<String, dynamic> _makeSkillConcept(String conceptId, String kind, String label,
      [Map<String, dynamic> meta = const <String, dynamic>{}]) {
    return <String, dynamic>{
      'concept_id': conceptId,
      'kind': kind,
      'label': label,
      'meta': _deepCopy(meta) as Map<String, dynamic>,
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
      ex['home_midi'] = fitted.isNotEmpty ? root + (_toInt(fitted[0]) - pNotes[0]) : root;
      if (isVoice) ex.remove('clef');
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
    final k = byPc[_posmod(rootMidi, 12)] ?? 'C';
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
    final names = <String>[for (final nm in notes) _fn(nm)];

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
          'Hum it once in your head first, then match each note in order. Tap Replay Melody any time!';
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

  /// Convenience wrapper (Godot `generate_smart_review_session`) that pulls the
  /// due skills and weak notes from `AppState.instance`.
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
  /// [dueSkills] / [weakNotes] are the data Godot read from AppState
  /// (`get_due_review_skills(count, id)` / `get_weak_notes(id, 4)`). [rng] is
  /// accepted for API symmetry (the session is deterministic, like Godot's).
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
    final fundamentals = <Map<String, dynamic>>[
      {
        'concept_id': 'interval_7',
        'kind': 'interval',
        'label': 'Perfect 5th',
        'meta': <String, dynamic>{'semitones': 7, 'root': root},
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
          'midis': <int>[root, root + 4, root + 7],
        },
      },
      {
        'concept_id': 'note_${root + 4}',
        'kind': 'note',
        'label': _fn(root + 4),
        'meta': <String, dynamic>{'midi': root + 4},
      },
      {
        'concept_id': 'interval_4',
        'kind': 'interval',
        'label': 'Major 3rd',
        'meta': <String, dynamic>{'semitones': 4, 'root': root},
      },
      {
        'concept_id': 'echo_fund_down',
        'kind': 'echo',
        'label': 'Echo: Mi – Re – Do',
        'meta': <String, dynamic>{
          'midis': <int>[root + 4, root + 2, root],
        },
      },
      {
        'concept_id': 'note_${root + 7}',
        'kind': 'note',
        'label': _fn(root + 7),
        'meta': <String, dynamic>{'midi': root + 7},
      },
      {
        'concept_id': 'interval_12',
        'kind': 'interval',
        'label': 'Octave',
        'meta': <String, dynamic>{'semitones': 12, 'root': root},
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
    return out;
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
    if (rawMeta is Map) meta = _deepCopy(rawMeta) as Map<String, dynamic>;
    final struggling = _toInt(skill['misses'], 0) > _toInt(skill['hits'], 0);
    var ex = <String, dynamic>{};
    var reason = 'Rusty — time for a quick refresh!';

    switch (kind) {
      case 'note':
        var m = _conceptMidi(cid, meta, -1);
        if (m < 0) return <String, dynamic>{};
        if (isVoice || m < rng.min - 7 || m > rng.max + 7) m = _fitMidiIntoRange(m, rng);
        if (cid.isEmpty) cid = 'note_$m';
        label = _fn(m);
        meta['midi'] = m;
        ex = _makeNoteReviewEx(instrumentId, timbre, m, slot);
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
            'timbre': 'voice',
          };
        } else {
          ex = _makeNoteReviewEx(instrumentId, timbre, vm, slot);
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
        final semis = _conceptSemitones(cid, meta);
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
        } else {
          ex = _makeIntervalEx(iRoot, semis, isVoice ? 'voice' : timbre);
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
            ..add(root + 2)
            ..add(root + 4);
        }
        ex = _buildEchoPlayEx(instrumentId, eMidis, '', '', rng);
        reason = 'Call & Response ear training';
        break;
      default:
        final fm = _conceptMidi(cid, meta, -1);
        if (fm < 0) return <String, dynamic>{};
        kind = 'note';
        cid = 'note_$fm';
        ex = _makeNoteReviewEx(instrumentId, timbre,
            _fitMidiIntoRange(fm, MidiRange(rng.min - 7, rng.max + 7)), slot);
    }

    if (ex.isEmpty) return <String, dynamic>{};
    if (struggling) reason = "You missed this recently — let's lock it in!";
    ex['skill_concept'] = _makeSkillConcept(cid, kind, label, meta);
    _finalizeReviewEx(ex, instrumentId, reason);
    return ex;
  }

  static _Ex _makeNoteReviewEx(String instrumentId, String timbre, int m, int slot) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final fullName = _fn(m);
    final solf = _sol(m);
    if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      final vEx = _makeMicNoteEx(m, 'Smart Review: Sing $fullName ($solf) and hold it steady!',
          instrumentId == MusicTheory.instrumentVoice ? 'voice' : timbre);
      vEx['hint'] =
          'Hear the target first, then glide your voice dot into the glowing $fullName bar.';
      return vEx;
    }

    var clef = mod.defaultClef;
    if (clef == 'grand' || (mod.supportsTwoHand && clef == 'treble' && m < 57)) {
      clef = m < 60 ? 'bass' : 'treble';
    }

    if (slot % 2 == 1) {
      // Identify the exact note from black-ink staff notation
      final correct = _nn(m);
      final choices = <String>[correct];
      for (final c in const ['C', 'D', 'E', 'F', 'G', 'A', 'B']) {
        if (c != correct && choices.length < 4) choices.add(c);
      }
      final shift = (slot + m) % choices.length;
      final rotated = _rotate(choices, shift);
      return <String, dynamic>{
        'type': 'multiple_choice',
        'prompt': 'Smart Review: Which note is this on the ${_cap(clef)} staff?',
        'hint': clef == 'treble'
            ? 'Treble spaces spell F-A-C-E; lines are E-G-B-D-F.'
            : 'Bass lines are G-B-D-F-A; spaces are A-C-E-G.',
        'staff_clef': clef,
        'staff_midis': <int>[m],
        'key_signature': 'C',
        'force_black_ink': true,
        'audio_note': m,
        'timbre': timbre,
        'choices': rotated,
        'correct_index': rotated.indexOf(correct),
      };
    }

    // Play the exact rusty note inside a tiny read-from-staff phrase
    final below = _diatonicStepBelow(m);
    return _makeStaffPlayPhraseEx(
      instrumentId,
      timbre,
      clef,
      'C',
      '4/4',
      [m, below, m],
      [1.0, 1.0, 2.0],
      'Smart Review: Read & play this short phrase from the staff!',
      'The phrase starts and ends on your review note $fullName ($solf) — find it first!',
    );
  }

  static _Ex _makeChordReviewEx(
      String instrumentId, String timbre, String sym, MidiRange rng, bool showGuide) {
    if (instrumentId == MusicTheory.instrumentPiano && MusicTheory.pianoChords.containsKey(sym)) {
      final pc = MusicTheory.pianoChords[sym]!;
      return <String, dynamic>{
        'type': 'piano_chord_build',
        'prompt': 'Smart Review: Build ${_str(pc['name'])} ($sym) on the piano!',
        'hint': _str(pc['hint']),
        'chord_symbol': sym,
        'target_midis': List<int>.from((pc['midis'] as List?) ?? const []),
        'show_guide': showGuide,
        'timbre': 'piano',
      };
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

  /// Godot `String.hash()` (djb2 over code points, uint32).
  static int _godotStringHash(String s) {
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
          _godotStringHash(conceptId).abs() % reviewRhythmPatterns.length];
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
