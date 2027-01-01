import 'dart:ui' show Color;

import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../instruments/instrument_registry.dart';
import '../state/app_state.dart';

/// Progressive Duolingo-style curriculum across all selectable instruments:
/// - Instrument Learn Path: hands-on fundamentals -> First Octave -> Simple Melodies ->
///   Instrument Technique -> First-Octave Scales & Songs -> Pop Bootcamp -> World Melodies -> Multi-Octave!
/// - Dedicated Music Theory Path (Create -> Theory Path): Ear Training, Intervals, Staff Reading drills,
///   Rhythm Theory, Harmony, and Songwriting / Composition!
class Curriculum {
  Curriculum._();

  /// Builds one lesson map with the canonical key order
  /// (`id, title, subtitle, xp, gems, icon, generator`).
  static Map<String, dynamic> lesson(
    String id,
    String title,
    String subtitle,
    int xp,
    int gems,
    String icon, {
    String? generator,
  }) =>
      {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'xp': xp,
        'gems': gems,
        'icon': icon,
        'generator': generator ?? id,
      };

  static Map<String, dynamic> _milestone(
          String mode, String songId, String title) =>
      {'mode': mode, 'song_id': songId, 'title': title};

  static List<Map<String, dynamic>> _lessonsOf(Map<String, dynamic> unit) {
    final raw = unit['lessons'];
    if (raw is! List) return <Map<String, dynamic>>[];
    return [
      for (final l in raw)
        if (l is Map) Map<String, dynamic>.from(l),
    ];
  }

  static List<Map<String, dynamic>> _annotateUnitIndices(
      List<Map<String, dynamic>> units) {
    for (var uIdx = 0; uIdx < units.length; uIdx++) {
      final unit = units[uIdx];
      final rawLessons = unit['lessons'];
      if (rawLessons is List) {
        unit['lessons'] = <Map<String, dynamic>>[
          for (final l in rawLessons)
            if (l is Map)
              <String, dynamic>{
                ...Map<String, dynamic>.from(l),
                'unit_idx': uIdx,
              },
        ];
      }
    }
    return units;
  }

  // ===========================================================================
  // PUBLIC API
  // ===========================================================================

  static List<Map<String, dynamic>> getUnitsForInstrument(String instrumentId) {
    if (instrumentId == MusicTheory.instrumentVoice) {
      return _annotateUnitIndices(_getVoiceUnits());
    }
    if (instrumentId == MusicTheory.instrumentOtamatone) {
      return _annotateUnitIndices(_getOtamatoneUnits());
    }
    if (instrumentId == MusicTheory.instrumentTheory) {
      return getTheoryAndCompositionUnits();
    }

    final units = <Map<String, dynamic>>[];

    // 1. Instrument Fundamentals, First Octave & Simple Melodies (+ Milestone Song)
    units.add(_unitInstrumentFundamentals(instrumentId));

    // 2. Instrument Technique & Lab (+ Milestone Song)
    final mod = InstrumentRegistry.getModule(instrumentId);
    final spotlight = deepCopyMap(mod.getSpotlightUnit());
    // Ensure Unit 2 subtitle reflects progression beyond Unit 1 Day-1 basics.
    if (instrumentId == MusicTheory.instrumentGuitar) {
      spotlight['subtitle'] =
          'Press frets 1–3, strum open chords, and practice real chord switches!';
    } else if (instrumentId == MusicTheory.instrumentUkulele) {
      spotlight['subtitle'] =
          'Play fretted notes, easy 1-finger chords, and breezy island progressions!';
    }
    // Ear-to-Instrument Echo opens Unit 2 so it is the 4th guided lesson (right after
    // basics_simple_melodies) while Unit 1 stays purely hands-on (notes -> octave -> melodies).
    _insertEarEchoLesson(spotlight, 0, _makeEarEchoLesson(instrumentId));
    spotlight.putIfAbsent(
        'song_milestone', () => _unit2DefaultMilestone(instrumentId));
    units.add(spotlight);

    // 3. First-Octave Scales, Simple Songs & Mastery
    units.add(_unitScalesAndChords(instrumentId));
    // 4. Pop Music Bootcamp
    units.add(_unitPopMusicBootcamp(instrumentId));
    // 5. World Melodies & Cultural Scales
    units.add(_unitWorldScales(instrumentId));
    // 6. Multi-Octave Mastery & Extended Range
    units.add(_unitMultiOctaveMastery(instrumentId));

    return _annotateUnitIndices(units);
  }

  static List<Map<String, dynamic>> _getOtamatoneUnits() {
    final mod = InstrumentRegistry.getModule(MusicTheory.instrumentOtamatone);
    return [deepCopyMap(mod.getSpotlightUnit())];
  }

  /// Flagship 6-Unit Vocal-First Singing Course (zero guitar capo/strumming bloat,
  /// progressive vocal sirens, solfege, agility runs, pop chorus hooks, world vocals
  /// & register bridges!)
  static List<Map<String, dynamic>> _getVoiceUnits() {
    final mod = InstrumentRegistry.getModule(MusicTheory.instrumentVoice);
    final spotlightRaw = deepCopyMap(mod.getSpotlightUnit());
    final spotlightById = <String, Map<String, dynamic>>{
      for (final ld in _lessonsOf(spotlightRaw))
        (ld['id'] ?? '').toString(): ld,
    };

    Map<String, dynamic> pr = const <String, dynamic>{};
    try {
      pr = AppState.instance.getPersonalVocalRange();
    } catch (_) {
      pr = const <String, dynamic>{};
    }
    final bool isCalibrated = pr['calibrated'] == true;
    final String rangeTag = isCalibrated
        ? MusicTheory.formatVocalRangeSummary(pr, compact: true)
        : '';

    // Unit 1: Gentle vocal-first foundations — starter notes, breath/posture,
    // sirens, solfège steps, and 4-note mini songs (leads right into Twinkle!).
    final unit1Lessons = <Map<String, dynamic>>[
      lesson(
          'basics_notes',
          mod.getBasicsLessonTitle(),
          'Sing your core starter notes (Do – Re – Mi) with relaxed breath and live pitch tracking!',
          30,
          12,
          '1ST'),
      if (spotlightById.containsKey('sing_warmup'))
        spotlightById['sing_warmup']!,
      lesson(
          'sing_sirens',
          'Vocal Sirens & Smooth Pitch Glides',
          'Warm up your breath and trace smooth glowing siren curves from low to high and back home!',
          35,
          15,
          'GLD'),
      if (spotlightById.containsKey('sing_solfege'))
        spotlightById['sing_solfege']!,
      if (spotlightById.containsKey('sing_melodies'))
        spotlightById['sing_melodies']!,
    ];

    final unit1 = <String, dynamic>{
      'id': 'unit_basics',
      'title': 'Unit 1: Breath, Sirens & Find Your Voice',
      'subtitle': isCalibrated
          ? '$rangeTag — Relax your breath, glide through glowing vocal sirens, step through Do–Re–Mi & sing your first mini melodies!'
          : 'Relax your breath, glide through glowing vocal sirens, step through Do–Re–Mi & sing your first mini melodies!',
      'color': const Color(0xFFB85D7A),
      'song_milestone': _milestone(
          'karaoke', 'twinkle', 'Karaoke Milestone: Twinkle Starlight'),
      'lessons': unit1Lessons,
    };

    // Unit 2: Ear echo, vocal intervals/leaps, full home octave & full melodies
    // (smooth upward progression from Unit 1 with zero regression!).
    final unit2Lessons = <Map<String, dynamic>>[
      _makeEarEchoLesson(MusicTheory.instrumentVoice),
      if (spotlightById.containsKey('sing_intervals'))
        spotlightById['sing_intervals']!,
      lesson(
          'basics_first_octave',
          'Master Your Home Octave',
          'Build up all 8 notes of your comfortable vocal octave smoothly — up and back home!',
          35,
          15,
          '1-8'),
      lesson(
          'basics_simple_melodies',
          'Sing Full First-Octave Melodies',
          'Sing Hot Cross Buns, Mary Had a Little Lamb, Twinkle & Ode to Joy across your home octave!',
          40,
          18,
          'MLD'),
    ];
    final unit2 = <String, dynamic>{
      'id': (spotlightRaw['id'] ?? 'unit_singing').toString(),
      'title': 'Unit 2: Ear Echo, Leaps & Your Home Octave',
      'subtitle': isCalibrated
          ? '$rangeTag — Echo phrases by ear, nail 3rds/5ths/leaps, unlock your home range & sing full melodies!'
          : 'Echo phrases by ear, nail 3rds/5ths/octaves, unlock all 8 notes of your home octave & sing full melodies!',
      'color': const Color(0xFF6D5B8F),
      'song_milestone': _milestone(
          'karaoke', 'amazing_grace', 'Karaoke Milestone: Amazing Grace'),
      'lessons': unit2Lessons,
    };

    final unit3 = <String, dynamic>{
      'id': 'unit_scales_chords',
      'title': 'Unit 3: Vocal Agility, Scales & Harmony',
      'subtitle':
          'Sing Major broken thirds & leaps, expressive Minor scales, crisp pentatonic runs & conquer your Vocal Mastery Boss!',
      'color': const Color(0xFFE3A845),
      'song_milestone': _milestone(
          'karaoke', 'ode_to_joy', 'Karaoke Milestone: Ode to Joy Sing-Along'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'scales_major_play',
            'Major Scale Patterns & Broken Thirds',
            'Sing bright Major broken thirds, octave arpeggios & solfège leaps across your octave!',
            40,
            18,
            'MAJ'),
        lesson(
            'scales_minor_play',
            'Minor Scale Vocal Workout',
            'Explore the expressive Natural Minor Scale with warm resonance!',
            40,
            18,
            'MIN'),
        lesson(
            'sing_agility_runs',
            'Vocal Agility, Pentatonic Runs & Arpeggios',
            'Flow lightly through Do–Mi–Sol arpeggios, pop pentatonic runs & descending riffs!',
            45,
            20,
            'RUN'),
        lesson(
            'scales_chord_boss',
            'Vocal Mastery Boss',
            'Final scale, ear & melody challenge for your singing voice!',
            55,
            25,
            'BOS'),
      ],
    };

    final unit4 = <String, dynamic>{
      'id': 'unit_pop_bootcamp',
      'title': 'Unit 4: Pop Vocals, Hooks & Karaoke Phrasing',
      'subtitle':
          'Sing catchy pop chorus hooks, lock into vocal grooves & master the 4-chord pop song formula!',
      'color': const Color(0xFFC84B4B),
      'song_milestone': _milestone('karaoke', 'starlight_chorus',
          'Karaoke Milestone: Starlight Pop Chorus'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'sing_pop_hooks',
            'Pop Chorus Hooks & Phrasing',
            'Sing catchy I–V–vi–IV chorus hooks with energized breath & bright resonance!',
            45,
            20,
            'POP'),
        lesson(
            'sing_rhythm_phrasing',
            'Vocal Groove & Timing',
            'Lock onto pop backbeats and phrase vocal melodies right in the pocket!',
            45,
            20,
            'GRV'),
        lesson(
            'pop_four_chord_formula',
            'The 4-Chord Pop Formula (I – V – vi – IV)',
            'Decode Nashville numbers & sing catchy phrases over the #1 progression in pop music!',
            45,
            20,
            'I-V'),
      ],
    };

    final unit5 = <String, dynamic>{
      'id': 'unit_world_scales',
      'title': 'Unit 5: World Vocal Traditions',
      'subtitle':
          'Sing serene East Asian pentatonics, expressive Indian Ragas & Maqam Hijaz, and soulful Blues & Celtic melodies!',
      'color': const Color(0xFF4A9894),
      'song_milestone': _milestone(
          'karaoke', 'sakura_vocal', 'Karaoke Milestone: Sakura, Sakura'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'world_east_asian',
            'East Asian Vocals: Chinese Gong & Japanese Hirajoshi',
            'Sing serene Chinese pentatonic & Japanese Hirajoshi / Yo vocal lines!',
            45,
            20,
            'EAS'),
        lesson(
            'world_hijaz_raga',
            'Indian Ragas, Maqam Hijaz & Andalusian Melodies',
            'Explore expressive augmented-2nd vocal scales across India, Middle East & Spain!',
            50,
            22,
            'RAG'),
        lesson(
            'world_blues_celtic',
            'Soulful Blues & Celtic Irish Dorian Vocals',
            "Nail the expressive 'Blue Note' (b5) and lively Celtic vocal ornaments!",
            50,
            22,
            'BLU'),
      ],
    };

    final unit6 = <String, dynamic>{
      'id': 'unit_multi_octave',
      'title': 'Unit 6: Extended Vocal Range & Register Bridges',
      'subtitle': isCalibrated
          ? '$rangeTag — Connect warm chest voice to floating head voice smoothly across your passaggio and full range!'
          : 'Connect warm chest voice to floating head voice smoothly and expand beyond a single octave!',
      'color': const Color(0xFF6D5B8F),
      'song_milestone': _milestone('karaoke', 'happy_celebration',
          'Karaoke Milestone: Happy Celebration Song'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'sing_register_bridge',
            'Chest-to-Head Voice Smooth Bridge',
            'Glide effortlessly across your vocal passaggio with a relaxed throat & buoyant breath!',
            50,
            22,
            'BRG'),
        lesson(
            'multi_oct_range_explorer',
            'Extended Vocal Range Explorer',
            'Connect warm low tones and bright high head-voice notes cleanly!',
            45,
            20,
            '2X8'),
        lesson(
            'multi_oct_2oct_scales',
            'Extended Arpeggios & Wide Vocal Scales',
            'Sing wide arpeggios & extended 1.5-octave agility patterns!',
            55,
            24,
            '2OC'),
      ],
    };

    return [unit1, unit2, unit3, unit4, unit5, unit6];
  }

  /// Returns the `0`-based unit index (`0` = Unit 1, `1` = Unit 2, ..., `-1` if
  /// not found / Daily Pitch / Smart Review) for [lessonId] on [instrumentId].
  static int findLessonUnitIndex(String lessonId, String instrumentId) {
    if (lessonId.isEmpty) return -1;
    int scan(List<Map<String, dynamic>> units) {
      for (var uIdx = 0; uIdx < units.length; uIdx++) {
        for (final l in _lessonsOf(units[uIdx])) {
          if (l['id'] == lessonId) return uIdx;
        }
      }
      return -1;
    }

    final a = scan(getUnitsForInstrument(instrumentId));
    if (a >= 0) return a;
    final b = scan(getTheoryAndCompositionUnits());
    if (b >= 0) return b;
    for (final inst in InstrumentRegistry.getAllIds()) {
      final c = scan(getUnitsForInstrument(inst));
      if (c >= 0) return c;
    }
    return -1;
  }

  /// Finds a lesson by id: first in [instrumentId]'s path, then the Theory path,
  /// then any registered instrument path. Returns `{}` if not found.
  static Map<String, dynamic> findLesson(String lessonId, String instrumentId) {
    if (lessonId.isEmpty) return <String, dynamic>{};
    Map<String, dynamic>? scan(List<Map<String, dynamic>> units) {
      for (var uIdx = 0; uIdx < units.length; uIdx++) {
        for (final l in _lessonsOf(units[uIdx])) {
          if (l['id'] == lessonId) {
            return <String, dynamic>{...l, 'unit_idx': uIdx};
          }
        }
      }
      return null;
    }

    final a = scan(getUnitsForInstrument(instrumentId));
    if (a != null) return a;
    final b = scan(getTheoryAndCompositionUnits());
    if (b != null) return b;
    for (final inst in InstrumentRegistry.getAllIds()) {
      final c = scan(getUnitsForInstrument(inst));
      if (c != null) return c;
    }
    return <String, dynamic>{};
  }

  static List<Map<String, dynamic>> getTheoryAndCompositionUnits() {
    return _annotateUnitIndices([
      {
        'id': 'unit_theory_ear_intervals',
        'title': 'Theory Lab 1: Ear Training & Intervals',
        'subtitle':
            'Train your musical ear on high vs. low, Major vs. Minor moods, steps, skips, and hero leaps!',
        'color': const Color(0xFF5973A3),
        'song_milestone': _milestone('songbook', 'twinkle_starlight',
            'Ear Milestone: Twinkle, Twinkle, Little Star'),
        'lessons': <Map<String, dynamic>>[
          lesson('basics_high_low', 'High vs. Low',
              'Tell which musical note climbs higher!', 25, 10, 'HL'),
          lesson('basics_pitch_match', 'Pitch Match Magic',
              'Match the note with your ear or microphone!', 35, 15, 'MIC'),
          lesson('scales_major_minor', 'Major vs. Minor Ear Quiz',
              'Hear bright happy Major vs. dreamy cozy Minor!', 35, 15, 'M/m'),
          lesson(
              'intervals_steps_skips',
              'Steps vs. Skips',
              'Hear the difference between neighbors and jumps.',
              35,
              15,
              '2-3'),
          lesson('intervals_fifths_octaves', 'Hero Leaps (4th, 5th, 8ve)',
              'Master the boldest intervals in music!', 40, 18, 'P5'),
        ],
      },
      {
        'id': 'unit_staff',
        'title': 'Theory Lab 2: Reading Sheet Music & Notation',
        'subtitle':
            'Decode Treble & Bass clefs, key signatures, sharps, flats, and ledger lines!',
        'color': const Color(0xFF4A9894),
        'song_milestone': _milestone('songbook', 'minuet_in_g',
            'Sight-Reading Milestone: Minuet in G (Bach)'),
        'lessons': <Map<String, dynamic>>[
          lesson('staff_treble_spaces', 'Treble Spaces (F-A-C-E)',
              'The spaces spell FACE — spot them fast!', 30, 14, 'FCE'),
          lesson('staff_treble_lines', 'Treble Lines (E-G-B-D-F)',
              'Every Good Boy Does Fine on the lines!', 35, 15, 'EGB'),
          lesson('staff_bass_basics', 'Bass Clef Explorer',
              'Read low notes on the Bass staff!', 40, 16, 'BAS'),
          lesson(
              'staff_keys_accidentals',
              'Key Signatures, Flats (♭) & Sharps (♯)',
              'Decode G Major (1♯), F Major (1♭), flats & naturals in real sheet music!',
              45,
              18,
              'KEY'),
          lesson(
              'staff_ledger_lines',
              'Ledger Lines & Grand Staff',
              'Read notes above & below the staff across 2+ octaves!',
              45,
              20,
              'LDG'),
        ],
      },
      unitRhythmLab(),
      {
        'id': 'unit_theory_core',
        'title': 'Theory Lab 4: How Music Works (Harmony & World Ears)',
        'subtitle':
            'Master steps, moods, home notes, harmony, and global scale traditions!',
        'color': const Color(0xFF4E89AE),
        'song_milestone': _milestone('songbook', 'mo_li_hua',
            'World Harmony Milestone: Mo Li Hua — Jasmine Flower'),
        'lessons': <Map<String, dynamic>>[
          lesson(
              'theory_steps_accidentals',
              'Whole Steps, Half Steps & # / b',
              'Learn how every scale and melody moves step by step.',
              35,
              15,
              'W/H'),
          lesson(
              'theory_moods_major_minor',
              'The Secret of Happy vs. Sad Music',
              'Discover how lowering just ONE note turns Major into Minor!',
              40,
              16,
              'M/m'),
          lesson(
              'theory_tension_home',
              'Tension & Coming Home (Do–Sol–Do)',
              'Why some notes feel like a question and Do feels like home!',
              40,
              18,
              'DO'),
          lesson(
              'theory_chords_harmony',
              'Chords & Song Progressions (I–IV–V–vi)',
              'See how pop, folk, and movie songs build chord stories!',
              45,
              20,
              'I-V'),
          lesson(
              'world_ear_explorer',
              'Global Scales Listening & Culture Quiz',
              'Hear a melody from around the world and name its scale tradition!',
              55,
              25,
              'WLD'),
        ],
      },
      {
        'id': 'unit_theory_compose',
        'title': 'Theory Lab 5: Compose Your Own Music!',
        'subtitle':
            'Put your theory superpowers to work and write real melodies with mood!',
        'color': const Color(0xFF6D5B8F),
        'song_milestone': _milestone('songbook', 'fur_elise_theme',
            'Capstone Milestone: Für Elise Theme (Beethoven)'),
        'lessons': <Map<String, dynamic>>[
          lesson(
              'compose_happy_sad',
              'Write a Happy & a Sad Melody!',
              'Use Major & Minor scales to compose two opposite musical moods.',
              55,
              25,
              'CMP'),
          lesson(
              'compose_festive_spooky',
              'Write a Festive Fanfare & Spooky Tune!',
              'Use bouncy celebration leaps and mysterious half-steps!',
              60,
              28,
              'FAN'),
        ],
      },
    ]);
  }

  // ===========================================================================
  // UNIT BUILDERS
  // ===========================================================================

  /// "Ear-to-Instrument Echo" Call-and-Response lesson (generator handled by
  /// ExerciseGenerator).
  static Map<String, dynamic> _makeEarEchoLesson(String instrumentId) {
    if (instrumentId == MusicTheory.instrumentVoice) {
      return lesson(
          'ear_echo_play',
          'Echo Back What You Hear!',
          'Listen to short phrases, feel which way they move, then sing them right back by ear!',
          40,
          18,
          'EAR');
    }
    final dname = InstrumentRegistry.getModule(instrumentId).displayName;
    return lesson(
        'ear_echo_play',
        'Ear-to-Instrument Echo',
        'Hear a short phrase, picture its shape, then play it back on your $dname by ear!',
        40,
        18,
        'EAR');
  }

  static void _insertEarEchoLesson(
      Map<String, dynamic> unit, int atIndex, Map<String, dynamic> l) {
    final lessons = _lessonsOf(unit);
    for (final raw in lessons) {
      if ((raw['id'] ?? '').toString() == (l['id'] ?? '').toString()) return;
    }
    lessons.insert(atIndex.clamp(0, lessons.length), l);
    unit['lessons'] = lessons;
  }

  static Map<String, dynamic> _unit2DefaultMilestone(String instrumentId) {
    switch (instrumentId) {
      case MusicTheory.instrumentUkulele:
        return _milestone(
            'songbook', 'frere_jacques', 'Milestone Song: Frère Jacques');
      case MusicTheory.instrumentTrumpet:
        return _milestone('songbook', 'saints_marching',
            'Milestone Song: When the Saints Go Marching In');
      default:
        return _milestone('songbook', 'twinkle_starlight',
            'Milestone Song: Twinkle, Twinkle, Little Star');
    }
  }

  static Map<String, dynamic> _unit5WorldMilestone(String instrumentId) {
    switch (instrumentId) {
      case MusicTheory.instrumentDizi:
        return _milestone('songbook', 'sakura_blossoms',
            'World Milestone: Sakura, Sakura (さくら)');
      case MusicTheory.instrumentFlute:
        return _milestone('songbook', 'midnight_hijaz_dance',
            'World Milestone: Midnight Oasis (Maqam Hijaz)');
      case MusicTheory.instrumentGuitar:
        return _milestone('songbook', 'andalusian_flamenco',
            'World Milestone: Andalusian Sunset (Flamenco)');
      case MusicTheory.instrumentTrumpet:
        return _milestone('songbook', 'blues_trumpet_shuffle',
            'World Milestone: French Quarter Blues Shuffle');
      case MusicTheory.instrumentViolin:
        return _milestone('songbook', 'raga_bhairav_sunrise',
            'World Milestone: Sunrise Over Jaipur (Raga Bhairav)');
      default:
        return _milestone('songbook', 'mo_li_hua',
            'World Milestone: Mo Li Hua — Jasmine Flower');
    }
  }

  static Map<String, dynamic> _unit6CapstoneMilestone(String instrumentId) {
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        return _milestone('songbook', 'fur_elise_theme',
            'Capstone Song: Für Elise Theme (Beethoven)');
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return _milestone('songbook', 'canon_in_d_piano',
            'Capstone Song: Canon in D (Pachelbel)');
      case MusicTheory.instrumentFlute:
        return _milestone('songbook', 'celtic_meadow_jig',
            'Capstone Song: Swallowtail Meadow (Celtic Jig)');
      case MusicTheory.instrumentDizi:
        return _milestone('songbook', 'arirang_korea',
            'Capstone Song: Arirang (Korean Folk Anthem)');
      default:
        return _milestone('songbook', 'pachelbel_pop_canon',
            'Capstone Song: Pop Canon Crossover (2 Octaves)');
    }
  }

  static String _basicsNotesSubtitle(String instrumentId, String dname) {
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        return 'Find Middle C, D, E, F & G using the 2- and 3-black-key landmarks!';
      case MusicTheory.instrumentGuitar:
        return 'Meet all 6 open strings from thick Low E up to bright High e!';
      case MusicTheory.instrumentUkulele:
        return 'Meet all 4 open island strings from left to right: G – C – E – A!';
      case MusicTheory.instrumentViolin:
        return 'Bow and tune your 4 open violin strings (G3 – D4 – A4 – E5) with zero fingers!';
      case MusicTheory.instrumentCello:
        return 'Bow and tune your 4 deep open cello strings (C2 – G2 – D3 – A3) in Bass Clef!';
      case MusicTheory.instrumentFlute:
        return 'Play your first 3 left-hand silver flute notes: B4, A4 & G4!';
      case MusicTheory.instrumentDizi:
        return 'Play your first 3 top-hole bamboo dizi notes: D5, E5 & F#5!';
      case MusicTheory.instrumentTrumpet:
        return 'Buzz your first easy open & simple-valve brass notes: Bb3, C4, D4 & F4!';
      default:
        return "Get comfortable with your $dname's essential starter notes!";
    }
  }

  static Map<String, dynamic> _unitInstrumentFundamentals(String instrumentId) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final dname = mod.displayName;
    final noteLessonTitle = mod.getBasicsLessonTitle();

    var octLabel = 'C4 – C5';
    var octSub = 'C4 – C5';
    switch (instrumentId) {
      case MusicTheory.instrumentGuitar:
        octLabel = 'C3 – C4';
        octSub = 'C3 – C4, Open Position';
      case MusicTheory.instrumentViolin:
        octLabel = 'D4 – D5';
        octSub = 'D4 – D5, 1st Position';
      case MusicTheory.instrumentCello:
        octLabel = 'C3 – C4';
        octSub = 'C3 – C4, 1st Position';
      case MusicTheory.instrumentFlute:
        octLabel = 'G4 – G5';
        octSub = 'G4 – G5';
      case MusicTheory.instrumentDizi:
        octLabel = 'D5 – D6';
        octSub = 'D5 – D6, Home Octave';
      case MusicTheory.instrumentTrumpet:
        octLabel = 'Bb3 – Bb4';
        octSub = 'Bb3 – Bb4, Written C–C';
      case MusicTheory.instrumentVoice:
        octLabel = 'Your Home Octave';
        octSub = 'Your Home Octave';
    }

    return {
      'id': 'unit_basics',
      'title': 'Unit 1: $dname Fundamentals & First Octave',
      'subtitle':
          'Build core $dname technique, master your first octave ($octSub), and play your first real melodies!',
      'color': const Color(0xFF5A9367),
      'song_milestone': _milestone(
          'songbook', 'hot_cross_groove', 'Milestone Song: Hot Cross Groove'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'basics_notes',
            noteLessonTitle,
            _basicsNotesSubtitle(instrumentId, dname),
            30,
            12,
            '1ST'),
        lesson(
            'basics_first_octave',
            'Master the First Octave ($octLabel)',
            'Build up all 8 notes of your first octave smoothly — up and back home!',
            35,
            15,
            '1-8'),
        lesson(
            'basics_simple_melodies',
            'Play Simple Melodies',
            'Play Hot Cross Buns, Mary Had a Little Lamb, Twinkle & Ode to Joy in your first octave!',
            40,
            18,
            'MLD'),
      ],
    };
  }

  static Map<String, dynamic> _unitWorldScales(String instrumentId) {
    var sub =
        'Train your ear & fingers on Chinese Pentatonic, Japanese Hirajoshi/Yo, Indian Ragas, Maqam Hijaz, Spanish Flamenco, Blues & Celtic Dorian!';
    if (instrumentId == MusicTheory.instrumentDizi) {
      sub =
          'Start with Chinese Gong Pentatonic on Dizi, then travel to Japan, India, Middle East & Celtic traditions!';
    } else if (instrumentId == MusicTheory.instrumentGuitar) {
      sub =
          'Explore Spanish Flamenco Phrygian Dominant, Blues Hexatonic, Maqam Hijaz & East Asian scales on Guitar!';
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      sub =
          'Master the Blues Scale, Maqam Hijaz, Indian Raga & Celtic melodies on Brass Trumpet!';
    } else if (instrumentId == MusicTheory.instrumentFlute) {
      sub =
          'Journey from Japanese Hirajoshi & Celtic Dorian to Indian Raga Yaman & Maqam Hijaz on Flute!';
    }

    return {
      'id': 'unit_world_scales',
      'title': 'World Scales & Cultural Music Explorer',
      'subtitle': sub,
      'color': const Color(0xFFB85D7A),
      'song_milestone': _unit5WorldMilestone(instrumentId),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'world_east_asian',
            'East Asian Scales: Chinese Gong & Japanese Hirajoshi',
            'Play serene Chinese pentatonic & Japanese Hirajoshi / Yo scales!',
            45,
            20,
            'EAS'),
        lesson(
            'world_hijaz_raga',
            'Indian Ragas, Maqam Hijaz & Spanish Flamenco',
            'Discover dramatic augmented-2nd intervals across India, Middle East & Spain!',
            50,
            22,
            'RAG'),
        lesson(
            'world_blues_celtic',
            'Blues Hexatonic & Celtic Irish Dorian',
            "Nail the soulful 'Blue Note' (b5) and lively Irish Dorian mode!",
            50,
            22,
            'BLU'),
      ],
    };
  }

  static Map<String, dynamic> _unitScalesAndChords(String instrumentId) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final playsChords = mod.isChordInstrument || mod.category == 'chord';
    var scaleSub =
        'Play Major & Natural Minor scales, read first-octave melodies, and conquer your Mastery Boss!';
    if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      scaleSub =
          'Play Major & Minor scales and melodies in tune with live teacher feedback & metronome!';
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      scaleSub =
          'Sing Major & Minor scales and melodies smoothly on the live vocal pitch lane!';
    }
    final bossSub = playsChords
        ? 'Final chord, scale & melody challenge for ${mod.displayName}!'
        : 'Final scale & melody challenge for ${mod.displayName}!';

    return {
      'id': 'unit_scales_chords',
      'title': 'First-Octave Scales & Simple Songs',
      'subtitle': scaleSub,
      'color': const Color(0xFFE3A845),
      'song_milestone': _milestone(
          'songbook', 'ode_to_joy_song', 'Milestone Song: Ode to Joy'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'scales_major_play',
            'Major Scale Workout',
            'Climb the bright Major Scale cleanly across the first octave!',
            40,
            18,
            'MAJ'),
        lesson(
            'scales_minor_play',
            'Minor Scale Workout',
            'Explore the expressive Natural Minor Scale across the first octave!',
            40,
            18,
            'MIN'),
        lesson(
            'staff_play_first_notes',
            'Play Simple Melodies From the Staff',
            'Read black-ink notes on the staff and play short first-octave phrases!',
            40,
            16,
            'PLY'),
        lesson(
            'scales_chord_boss',
            'Instrument Mastery Boss',
            bossSub,
            55,
            25,
            'BOS'),
      ],
    };
  }

  /// Standalone "Reading Sheet Music" unit (Theory Lab 2 is the default home
  /// for staff drills).
  static Map<String, dynamic> unitStaffReading(String instrumentId) {
    var sub =
        'Decode real black-ink notes, key signatures & melodies on the Treble and Bass staves!';
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (instrumentId == MusicTheory.instrumentCello) {
      sub =
          'Master Bass Clef (essential for Cello!), key signatures & reading real melodies!';
    } else if (mod.defaultClef == 'bass') {
      sub =
          'Master Bass Clef, key signatures & reading real melodies on ${mod.displayName}!';
    }
    return {
      'id': 'unit_staff',
      'title': 'Reading Sheet Music',
      'subtitle': sub,
      'color': const Color(0xFF4A9894),
      'song_milestone': _milestone('songbook', 'ode_to_joy_song',
          'Milestone Song: Ode to Joy (Read from Staff!)'),
      'lessons': <Map<String, dynamic>>[
        lesson('staff_treble_spaces', 'Treble Spaces (F-A-C-E)',
            'The spaces spell FACE — spot them fast!', 30, 14, 'FCE'),
        lesson('staff_treble_lines', 'Treble Lines (E-G-B-D-F)',
            'Every Good Boy Does Fine on the lines!', 35, 15, 'EGB'),
        lesson(
            'staff_play_first_notes',
            'Play From the Staff (C–D–E–F–G)',
            'Read real black-ink notes on the staff and play short melodies!',
            40,
            16,
            'PLY'),
        lesson('staff_bass_basics', 'Bass Clef Explorer',
            'Read low notes on the Bass staff!', 40, 16, 'BAS'),
        lesson(
            'staff_keys_accidentals',
            'Key Signatures, Flats (♭) & Sharps (♯)',
            'Decode G Major (1♯), F Major (1♭), flats & naturals in real sheet music!',
            45,
            18,
            'KEY'),
        lesson(
            'staff_ledger_lines',
            'Ledger Lines & Grand Staff',
            'Read notes above & below the staff across 2+ octaves!',
            45,
            20,
            'LDG'),
      ],
    };
  }

  static Map<String, dynamic> unitRhythmLab() {
    return {
      'id': 'unit_rhythm',
      'title': 'Theory Lab 3: Rhythm, Rests & Grooves',
      'subtitle':
          'Feel the groove, read rests & dotted notes, and tap real pop rhythms!',
      'color': const Color(0xFFC84B4B),
      'song_milestone': _milestone('songbook', 'la_cucaracha',
          'Rhythm Milestone: La Cucaracha (Syncopation!)'),
      'lessons': <Map<String, dynamic>>[
        lesson('rhythm_values', 'Beat Values Quiz',
            'Quarter, Half, Whole, and Eighth notes.', 30, 12, '1-4'),
        lesson('rhythm_tap_steady', 'Tap the Steady Beat',
            'Tap the drum pad right on the glowing beats!', 35, 15, 'TAP'),
        lesson(
            'rhythm_rests_ties',
            'Rests, Dotted Notes & Pop Syncopation',
            'Read quarter rests, dotted half notes, and real pop rhythms!',
            40,
            16,
            'RST'),
        lesson('rhythm_tap_groove', 'Groove Patterns',
            'Clap fun syncopated & double-beat rhythms!', 40, 18, 'GRV'),
      ],
    };
  }

  /// Standalone "Intervals & Super Ears" unit.
  static Map<String, dynamic> unitIntervals([String instrumentId = '']) {
    return {
      'id': 'unit_intervals',
      'title': 'Intervals & Super Ears',
      'subtitle': 'Recognize musical jumps by ear and on the staff!',
      'color': const Color(0xFF5973A3),
      'lessons': <Map<String, dynamic>>[
        lesson('intervals_steps_skips', 'Steps vs. Skips',
            'Hear the difference between neighbors and jumps.', 35, 15, '2-3'),
        lesson('intervals_fifths_octaves', 'Hero Leaps (4th, 5th, 8ve)',
            'Master the boldest intervals in music!', 40, 18, 'P5'),
      ],
    };
  }

  static Map<String, dynamic> _unitMultiOctaveMastery(String instrumentId) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    var rangeTitle = 'Extended ${mod.displayName} Range';
    var rangeSub =
        'Navigate your ${mod.displayName} cleanly across low, middle & high registers!';
    var scaleSub = 'Play extended-range Major & Minor scales + arpeggios!';

    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        rangeTitle = 'Across the Octaves (C3 – C6)';
        rangeSub = 'Navigate Low Bass, Middle & High octaves cleanly!';
        scaleSub = 'Play full 2-octave Major & Minor scales + arpeggios!';
      case MusicTheory.instrumentViolin:
        rangeTitle = 'All 4 Strings & 3rd Position (G3 – C6)';
        rangeSub =
            'Cross smoothly from low G string up to high E string & 3rd position!';
        scaleSub =
            'Play 2-octave G Major & A Minor scales across all 4 strings!';
      case MusicTheory.instrumentCello:
        rangeTitle = 'All 4 Strings & 4th Position (C2 – F4)';
        rangeSub =
            'Cross smoothly from deep C string up to high A string & 4th position!';
        scaleSub =
            'Play 2-octave C Major & G Major scales across all 4 strings!';
      case MusicTheory.instrumentGuitar:
        rangeTitle = 'Up the Neck Explorer (Frets 1 – 9)';
        rangeSub =
            'Break out of open position and explore higher frets across 2+ octaves!';
        scaleSub =
            'Play 2-octave E Minor & G Major scales spanning all 6 strings!';
      case MusicTheory.instrumentUkulele:
        rangeTitle = 'Up the Neck Island Explorer (Frets 1 – 12)';
        rangeSub =
            'Climb past fret 4 to unlock bright high-octave notes & melodies!';
        scaleSub =
            'Play extended-range scales & 2-octave-feel arpeggios up the fretboard!';
      case MusicTheory.instrumentFlute:
        rangeTitle = 'Full Concert Flute Range (C4 – C6)';
        rangeSub =
            'Connect warm low-register C4 through crisp middle and soaring high C6!';
        scaleSub =
            'Play full 2-octave C Major & D Major flute scales + arpeggios!';
      case MusicTheory.instrumentDizi:
        rangeTitle = 'Full Bamboo Dizi Range (A4 – A6)';
        rangeSub =
            'Master gentle low-register A4 through shimmering overblown high A6!';
        scaleSub =
            'Play extended-range Dizi scales & pentatonic arpeggios across registers!';
      case MusicTheory.instrumentTrumpet:
        rangeTitle = 'Extended Bb Trumpet Range (Bb3 – F5)';
        rangeSub =
            'Build lip-partial control from warm low Bb3 up to soaring Concert F5!';
        scaleSub =
            'Play extended Concert F & Bb Major brass scales + arpeggios!';
      case MusicTheory.instrumentVoice:
        rangeTitle = 'Extended Vocal Range & Register Bridges';
        rangeSub =
            'Connect warm low tones and bright high head-voice notes cleanly!';
        scaleSub =
            'Sing wide arpeggios & extended 1.5-octave agility patterns!';
    }

    final usesGrand = mod.supportsGrandStaff;
    final unitSub = usesGrand
        ? 'Grow beyond a single octave: 2-octave scales, high positions, Grand Staff & compound intervals!'
        : 'Grow beyond a single octave: extended-range scales, ledger lines & wide compound intervals!';
    final ledgerTitle = usesGrand
        ? 'Grand Staff & Ledger Sight-Reading'
        : 'Ledger Lines & Extended Sight-Reading';
    final ledgerSub = usesGrand
        ? 'Read low Bass, high Treble & 2-octave leaps like a real musician!'
        : (mod.defaultClef == 'bass'
            ? 'Read deep low & high Bass Clef ledger lines across 2+ octaves!'
            : 'Read low & high Treble ledger lines across your ${mod.displayName} range!');

    return {
      'id': 'unit_multi_octave',
      'title': 'Multi-Octave Mastery & Extended Range',
      'subtitle': unitSub,
      'color': const Color(0xFF6D5B8F),
      'song_milestone': _unit6CapstoneMilestone(instrumentId),
      'lessons': <Map<String, dynamic>>[
        lesson('multi_oct_range_explorer', rangeTitle, rangeSub, 45, 20, '2X8'),
        lesson('multi_oct_2oct_scales', '2-Octave Scales & Arpeggios', scaleSub,
            55, 24, '2OC'),
        lesson('multi_oct_ledger_grand', ledgerTitle, ledgerSub, 50, 22,
            usesGrand ? 'GRD' : 'LDG'),
        lesson(
            'multi_oct_wide_intervals',
            'Wide & Compound Intervals (6ths – 2 Octaves)',
            'Train your ear on 6ths, 7ths, 9ths, 10ths & Double Octaves!',
            55,
            25,
            'M10'),
      ],
    };
  }

  static Map<String, dynamic> _unitPopMusicBootcamp(String instrumentId) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    final hasCapo = mod.supportsCapo;

    var unitSub =
        'Learn the 4-chord pop formula, syncopated wind phrasing, 7th arpeggios & pop key transposing!';
    var grooveTitle = 'Pop Wind Phrasing & Syncopation';
    var grooveSub =
        'Lock into modern pop backbeats, upbeat bounces & expressive wind phrasing!';
    var chordTitle = 'Pop 7th Arpeggios & Melodic Hooks';
    var chordSub =
        'Play dreamy Major 7th & Minor 7th pop arpeggios over modern chord changes!';
    var keysTitle = 'Pop Key Signatures & Transposing';
    var keysSub =
        'Decode pop key signatures and transpose melodies smoothly into any key!';

    if (hasCapo) {
      unitSub =
          'Learn the 4-chord pop formula, Island Strum, 7th/Sus color chords & Capo transposition!';
      grooveTitle = 'Pop Grooves: Island Strum & Backbeats';
      grooveSub =
          'Master the iconic D – D U – U D U Island Strum & pop groove rhythms!';
      chordTitle = 'Pop Color Chords (7ths, Add9 & Sus)';
      chordSub = instrumentId == MusicTheory.instrumentGuitar
          ? 'Play effortless pop shapes: Fmaj7, Cadd9, Em7 & Dsus4!'
          : 'Play dreamy pop ukulele chords: Am7 (0 fingers!), Em7, Cadd9 & Fmaj7!';
      keysTitle = 'Play Any Song: Keys, Transposing & Capo';
      keysSub =
          'Transpose tricky radio keys into easy chord shapes + use a Capo!';
    } else if (instrumentId == MusicTheory.instrumentPiano) {
      unitSub =
          'Learn the 4-chord pop formula, LH/RH comping grooves, 7th chords & inversions, and key transposing!';
      grooveTitle = 'Pop Grooves: LH Bass & RH Comping';
      grooveSub =
          'Lock left-hand bass roots with syncopated right-hand pop comping & backbeats!';
      chordTitle = 'Pop Color Chords (7ths & Smooth Inversions)';
      chordSub =
          'Master Fmaj7, Am7 & smooth 1-finger Piano inversions (G/B, F/C)!';
      keysTitle = 'Play Any Song: Keys & Transposing';
      keysSub =
          'Decode pop key signatures and transpose chords cleanly into any key!';
    } else if (instrumentId == MusicTheory.instrumentViolin ||
        instrumentId == MusicTheory.instrumentCello) {
      unitSub =
          'Learn the 4-chord pop formula, pop bowing grooves, 7th arpeggios & transposing melodies!';
      grooveTitle = 'Pop Bowing Grooves & Syncopation';
      grooveSub =
          'Feel modern pop backbeats, off-beat lifts & syncopated bowing rhythms!';
      chordTitle = 'Pop 7th Arpeggios & Chorus Hooks';
      chordSub =
          'Play pop hooks, chorus melodies & 7th arpeggios (Fmaj7, Am7, G7) over modern chord changes!';
      keysTitle = 'Play Any Song: Keys & Transposing Melodies';
      keysSub =
          'Read pop key signatures and transpose melodies cleanly into any key!';
    } else if (instrumentId == MusicTheory.instrumentTrumpet) {
      unitSub =
          'Learn the 4-chord pop formula, pop horn phrasing, 7th arpeggios & Concert vs. Written key transposing!';
      grooveTitle = 'Pop Horn & Wind Phrasing Grooves';
      grooveSub =
          'Lock into crisp pop backbeats, brass syncopation & catchy rhythmic phrasing!';
      chordTitle = 'Pop 7th Arpeggios & Melodic Hooks';
      chordSub =
          'Play lush Bbmaj7 & Cm7 pop brass arpeggios over modern chord changes!';
      keysTitle = 'Concert vs. Written Keys & Transposing';
      keysSub =
          'Master Bb Trumpet transposition between Concert Pitch and Written keys!';
    } else if (instrumentId == MusicTheory.instrumentVoice) {
      unitSub =
          'Learn the 4-chord pop formula, vocal groove phrasing, 7th arpeggios & key transposing!';
      grooveTitle = 'Pop Vocal Grooves & Backbeats';
      grooveSub = 'Lock into modern pop backbeats & syncopated vocal phrasing!';
      chordTitle = 'Pop 7th Arpeggios & Chorus Hooks';
      chordSub =
          'Sing catchy pop chorus hooks & riffs over modern progressions!';
      keysTitle = 'Play Any Song: Keys & Transposing Melodies';
      keysSub = 'Shift pop songs into your most comfortable vocal key!';
    }

    return {
      'id': 'unit_pop_bootcamp',
      'title': 'Pop Music Bootcamp: Play Real Pop Songs!',
      'subtitle': unitSub,
      'color': const Color(0xFFC84B4B),
      'song_milestone': _milestone('pop', 'starlight_anthem',
          'Pop Stage Milestone: Jam Starlight Anthem!'),
      'lessons': <Map<String, dynamic>>[
        lesson(
            'pop_four_chord_formula',
            'The 4-Chord Pop Formula (I – V – vi – IV)',
            'Decode Nashville numbers & play the #1 progression in pop music!',
            45,
            20,
            'I-V'),
        lesson('pop_grooves_strumming', grooveTitle, grooveSub, 45, 20,
            hasCapo ? 'STR' : 'GRV'),
        lesson('pop_color_chords', chordTitle, chordSub, 50, 22, 'M7'),
        lesson('pop_keys_and_capo', keysTitle, keysSub, 55, 25,
            hasCapo ? 'CAP' : 'KEY'),
      ],
    };
  }
}
