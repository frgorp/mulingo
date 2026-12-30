import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule for Chinese Bamboo Dizi (笛子, Key of D, 6 holes + dimo).
/// Set-pitch wind instrument: NOTATION_STAFF_ONLY (Treble clef, NEVER a pitch bar!).
/// Uses live mic + ToneCoachPill for breath/overblow coaching in Practice Studio.
class DiziModule extends InstrumentModule {
  const DiziModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentDizi;

  @override
  String get displayName => 'Dizi';

  @override
  String get tagline =>
      'Chinese bamboo flute (6 holes), dimo tone & pentatonic music';

  @override
  Color get color => const Color(0xFFC28A3A);

  @override
  Color get accentColor => const Color(0xFF8F6220);

  @override
  String get timbre => 'dizi';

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
    // Shift in octaves when the song dips below Key-of-D Dizi A4 (MIDI 69)
    // while fitting inside the physical A4–A6 (69..93) ceiling.
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    final hi = midis.reduce(math.max);
    var shift = 0;
    while (lo + shift < 69 && hi + shift + 12 <= 93) {
      shift += 12;
    }
    return shift;
  }

  @override
  int get popMelodyShift => 12;

  @override
  MidiRange get duetRange => const MidiRange(69, 86);

  @override
  MidiRange get sprintRange => const MidiRange(69, 86);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes =>
      const [69, 71, 73, 74, 76, 78, 79, 81, 83, 86];

  static Map<String, dynamic> getFingering(int midi) =>
      MusicTheory.diziFingering(midi);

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
        'tip':
            'Shimmering dimo resonance! Keep your breath focused and smooth!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline':
            'Slightly HIGH / Sharp (${InstrumentModule.signedCents(centsErr)}c)',
        'tip':
            'Relax your air speed slightly or roll the bamboo blow hole gently inward.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline':
          'Slightly LOW / Flat (${InstrumentModule.signedCents(centsErr)}c)',
      'tip':
          'Support your breath and aim a crisp airstream across the blow hole!',
    };
  }

  // ===========================================================================
  // 6. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'First Bamboo Dizi Notes (Do-Re-Mi)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_dizi',
      'title': 'Dizi Bamboo Flute Studio (笛子): 6 Holes & Dimo Tone',
      'subtitle':
          'Authentic Key-of-D Dizi fingerings (全按作5), Jianpu notation, overblow & Chinese pentatonic tunes!',
      'color': const Color(0xFFC28A3A),
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'mo_li_hua',
        'title': 'Milestone Song: Mo Li Hua — Jasmine Flower',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'dizi_open_holes',
          'title': 'Low Register & Half-Hole Control (A4 – G5)',
          'subtitle':
              'Seal all 6 bamboo holes for Low Sol (A4), slide half-holes for C5 & fork G5!',
          'xp': 35,
          'gems': 15,
          'icon': '6HL',
          'generator': 'dizi_open_holes',
        },
        {
          'id': 'dizi_pentatonic_melody',
          'title': 'Chinese Pentatonic Melody (Jasmine Style)',
          'subtitle':
              'Play lyrical Chinese Gong pentatonic phrases with shimmering dimo tone!',
          'xp': 45,
          'gems': 20,
          'icon': '五声',
          'generator': 'dizi_pentatonic_melody',
        },
        {
          'id': 'dizi_overblow_2oct',
          'title': 'Dizi Overblow & Upper Octave (A4 – D6)',
          'subtitle':
              'Focus your airstream to leap gracefully into the bright upper register!',
          'xp': 55,
          'gems': 25,
          'icon': 'OVB',
          'generator': 'dizi_overblow_2oct',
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
    if (sessionId.startsWith('dizi_')) {
      out.add('wind_virtuoso');
    }
    return out;
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'dizi_open_holes',
        'dizi_pentatonic_melody',
        'dizi_overblow_2oct',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    final out = <Map<String, dynamic>>[];
    switch (genId) {
      case 'dizi_open_holes':
        final diziLowTeach = <String, dynamic>{
          'title': 'Key-of-D Dizi: Low Register (A4) & Half-Hole Control',
          'body':
              'On a Key-of-D Bamboo Dizi (全按作5), covering all 6 holes with gentle breath sounds Low Sol (A4, Jianpu 5.) — the lowest physical note on the flute! Slide hole 5 halfway open (◐) for natural C5 (b7.), and fork ○●●○○○ for G5 (Fa / 4)!',
          'clef': 'treble',
          'midis': <int>[69, 71, 72, 74, 79],
          'key_signature': 'D',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'dizi',
        };
        final dEx0 = _makeDiziEx([69, 71, 73, 74],
            'Low Bamboo Seal: All 6 holes closed = A4 (5.) -> B4 (6.) -> C#5 (7.) -> D5 (1)!');
        dEx0['teach_card'] = diziLowTeach;
        out.add(dEx0);
        out.add(_makeDiziEx([71, 72, 73, 74, 72, 71],
            'Half-Hole Control: Slide hole 5 halfway open for C5 (b7.) between B4 & C#5!'));
        out.add(_makeDiziEx([69, 71, 72, 74, 79, 74],
            'Low Register to Forked G5 (Fa / 4): Connect A4 – B4 – C5 – D5 – G5 – D5!'));
        break;
      case 'dizi_pentatonic_melody':
        final gongSc =
            MusicTheory.getWorldScaleMidis('chinese_gong', rootOverride: 74);
        out.add(_makeDiziEx(gongSc,
            'Chinese Gong Pentatonic on Dizi (D5 – E5 – F#5 – A5 – B5 – D6)!'));
        out.add(_makeDiziEx([74, 76, 78, 81, 83, 81, 78, 76, 74],
            'Lyrical Dizi Folk Phrase (Jasmine Flower pentatonic contours!)'));
        out.add({
          'type': 'multiple_choice',
          'prompt':
              'What gives the Chinese Bamboo Dizi its signature bright, singing, slightly reedy buzz?',
          'hint':
              'Look at the extra hole between the blow hole and the 6 finger holes!',
          'audio_melody': <int>[74, 76, 78, 81],
          'timbre': 'dizi',
          'choices': <String>[
            'The shimmering Dimo (rice-paper bamboo membrane)!',
            'Steel guitar strings',
            'Three brass valves',
          ],
          'correct_index': 0,
        });
        break;
      case 'dizi_overblow_2oct':
        final yoMel = [
          for (final m
              in (MusicTheory.worldScales['japanese_yo']!['sample_melody']
                      as List)
                  .cast<int>())
            m + 12,
        ];
        out.add(_makeDiziEx([69, 81, 71, 83, 74, 86],
            'Dizi Overblow Practice: Same fingers, faster focused air leaps an octave!'));
        out.add(_makeDiziEx([69, 71, 74, 76, 78, 81, 83, 86],
            'Full 1.5-Octave Chinese Pentatonic Climb on Dizi (A4 -> D6)!'));
        out.add(_makeDiziEx(
            yoMel, 'Bonus East Asian Tune: Japanese Yo Scale on Dizi (D5 – D6)!'));
        break;
    }
    return out;
  }

  Map<String, dynamic> _makeDiziEx(
    List<int> notes,
    String prompt, {
    String keySignature = 'D',
  }) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentDizi,
      'prompt': prompt,
      'hint':
          'Follow the 6 bamboo finger holes (● closed, ○ open) and watch for Overblow in the bright upper octave!',
      'target_midis': notes,
      'key_signature': keySignature,
      'interactive_valves': false,
      'timbre': 'dizi',
    };
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => [74, 76, 78, 79, 81];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) =>
      scaleId == 'major' ? 74 : 69;
}
