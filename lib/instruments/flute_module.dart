import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule for Concert Silver Flute.
/// Set-pitch wind instrument: NOTATION_STAFF_ONLY (Treble clef, NEVER a pitch bar!).
/// Uses live mic + ToneCoachPill for breath/overblow coaching in Practice Studio.
class FluteModule extends InstrumentModule {
  const FluteModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentFlute;

  @override
  String get displayName => 'Flute';

  @override
  String get tagline =>
      'Silver keys, breath pitch coach & Celtic / world melodies';

  @override
  Color get color => const Color(0xFF5B8FA8);

  @override
  Color get accentColor => const Color(0xFF3C6C84);

  @override
  String get timbre => 'flute';

  @override
  String get category => 'wind';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffOnly;

  @override
  String get defaultClef => 'treble';

  @override
  bool get usesMicByDefault => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    final hi = midis.reduce(math.max);
    // Keep songs above the Concert Flute C4 (MIDI 60) footjoint floor.
    var shift = 0;
    while (lo + shift < 60 && hi + shift + 12 <= 96) {
      shift += 12;
    }
    return shift;
  }

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(62, 84);

  @override
  MidiRange get sprintRange => const MidiRange(60, 84);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes =>
      const [60, 62, 64, 65, 66, 67, 69, 71, 72, 74, 76, 79, 81, 84];

  static Map<String, dynamic> getFingering(int midi) =>
      MusicTheory.fluteFingering(midi);

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
          int targetMidi, Map<String, dynamic> ctx) =>
      InstrumentModule.evaluateFluteTechnique(targetMidi, ctx);

  @override
  Map<String, dynamic> getIntonationTip(double centsErr,
      {double tolerance = 20.0}) {
    if (centsErr.abs() <= tolerance) {
      return {
        'status': 'in_tune',
        'color': UITheme.green,
        'headline': 'IN TUNE! (${InstrumentModule.signedCents(centsErr)}c)',
        'tip': 'Pure silver flute tone! Keep your airstream warm and steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline':
            'Slightly HIGH / Sharp (${InstrumentModule.signedCents(centsErr)}c)',
        'tip':
            'Aim your airstream slightly downward or roll the flute gently inward.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline':
          'Slightly LOW / Flat (${InstrumentModule.signedCents(centsErr)}c)',
      'tip':
          'Support your breath and aim your airstream slightly higher across the lip plate!',
    };
  }

  // ===========================================================================
  // 6. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'First Flute Notes (B-A-G)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_flute',
      'title': 'Concert Flute Studio: Silver Keys & Breath Tone',
      'subtitle':
          'Interactive key fingerings, breath-register coaching, live tone coach & Celtic melodies!',
      'color': const Color(0xFF5B8FA8),
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'sakura_blossoms',
        'title': 'Milestone Song: Sakura, Sakura (さくら)',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'flute_first_notes',
          'title': 'Right-Hand & Low Register (F4 – E4 – D4 – C4)',
          'subtitle':
              'Add right-hand silver keys and hold warm, resonant low-register flute tone!',
          'xp': 35,
          'gems': 15,
          'icon': 'LOW',
          'generator': 'flute_first_notes',
        },
        {
          'id': 'flute_fingerings_2oct',
          'title': 'Lower & Upper Flute Registers (2 Octaves)',
          'subtitle':
              'Smooth air-speed transitions from warm D4 up to soaring D6!',
          'xp': 45,
          'gems': 20,
          'icon': '2OC',
          'generator': 'flute_fingerings_2oct',
        },
        {
          'id': 'flute_celtic_play_along',
          'title': 'Celtic & Japanese Flute Play-Along',
          'subtitle': 'Play expressive Dorian & Yo folk melodies right in tune!',
          'xp': 55,
          'gems': 25,
          'icon': 'FLT',
          'generator': 'flute_celtic_play_along',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'wind_virtuoso': {
        'title': 'Flute & Dizi Wind Star',
        'desc': 'Complete a Concert Flute or Chinese Bamboo Dizi lesson!',
        'color': const Color(0xFF5B8FA8),
        'icon': 'WND',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    final out = <String>[];
    if (sessionId.startsWith('flute_')) {
      out.add('wind_virtuoso');
    }
    return out;
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'flute_first_notes',
        'flute_fingerings_2oct',
        'flute_celtic_play_along',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    final out = <Map<String, dynamic>>[];
    switch (genId) {
      case 'flute_first_notes':
        final lowRegTeach = <String, dynamic>{
          'title': 'Right-Hand Keys & Warm Low Register (F4 – C4)',
          'body':
              'Keep your left hand down (Thumb + L1–L2–L3) and add right-hand keys one by one from F4 down to E4, D4, and Low C4! Loosen your embouchure slightly and blow slow, warm air gently downward into the lip plate so the low register rings full and steady.',
          'clef': 'treble',
          'midis': <int>[67, 65, 64, 62, 60],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'flute',
        };
        final fEx0 = _makeFluteEx([67, 65, 64],
            'Right-Hand Keys Intro: Step warmly from G4 -> F4 (R1) -> E4 (R1+R2)!');
        fEx0['teach_card'] = lowRegTeach;
        out.add(fEx0);
        out.add(_makeFluteEx([65, 64, 62, 60],
            'Warm Low Register Descent: F4 -> E4 -> D4 -> Low C4 with slow, relaxed air!'));
        out.add(_makeFluteEx([60, 62, 64, 65, 67, 69, 71, 72],
            'Climb from Low C4 up to Middle C5 (just Left Index + Pinky Eb key)!'));
        break;
      case 'flute_fingerings_2oct':
        out.add(_makeFluteEx([62, 64, 66, 67, 69, 71, 73, 74],
            'Lower Register Flute: D4 Major Scale up to D5!',
            keySignature: 'D'));
        out.add(_makeFluteEx([74, 76, 78, 79, 81, 83, 85, 86],
            'Upper Register Flute: Focus faster air for the D5 Major Scale up to soaring D6!',
            keySignature: 'D'));
        out.add(_makeFluteEx([62, 74, 67, 79, 72, 84],
            'Flute Octave Slurs: Leap smoothly between Lower & Upper registers (D4–D5, G4–G5, Middle C5–C6)!'));
        break;
      case 'flute_celtic_play_along':
        final celticSc =
            MusicTheory.getWorldScaleMidis('celtic_dorian', rootOverride: 62);
        final yoMel = (MusicTheory.worldScales['japanese_yo']!['sample_melody']
                as List)
            .cast<int>()
            .toList();
        final hiraMel = (MusicTheory.worldScales['japanese_hirajoshi']![
                'sample_melody'] as List)
            .cast<int>()
            .toList();
        out.add(_makeFluteEx(celticSc,
            'Irish Celtic Dorian Scale on Flute (D – E – F – G – A – B – C – D)!'));
        out.add(_makeFluteEx(
            yoMel, 'Japanese Yo Folk Flute Melody (Bright Ghibli meadow vibe!)'));
        out.add(_makeFluteEx(hiraMel,
            'Japanese Hirajoshi Flute Phrase (Peaceful temple scale!)'));
        break;
    }
    return out;
  }

  Map<String, dynamic> _makeFluteEx(
    List<int> notes,
    String prompt, {
    String keySignature = 'C',
  }) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentFlute,
      'prompt': prompt,
      'hint':
          'Match each note cleanly with steady breath, or tap the flute to practice fingerings quietly!',
      'target_midis': notes,
      'key_signature': keySignature,
      'interactive_valves': false,
      'timbre': 'flute',
    };
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => [67, 69, 71, 72, 74];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) =>
      scaleId == 'major' ? 62 : 69;
}
