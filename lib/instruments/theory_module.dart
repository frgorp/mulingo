import 'dart:ui' show Color;

import '../core/music_theory.dart';
import 'instrument_module.dart';

/// First-class **Music Theory** instrument module (`id: 'theory'`).
///
/// Gives learners a toggleable Music Theory track inside `My Instruments` /
/// `LearnPathScreen` covering Ear Training & Intervals, Staff Reading & Notation,
/// Rhythm/Rests/Grooves, Harmony & World Ears, and Songwriting / Composition.
///
/// - 3-tier notation policy: [MusicTheory.notationStaffOnly] (never renders a pitch bar)
/// - Uses `'piano'` audio timbre and Grand Staff / Two-Hand keyboard support
class TheoryModule extends InstrumentModule {
  const TheoryModule();

  static const Color indigo = Color(0xFF5973A3);
  static const Color indigoShadow = Color(0xFF3E537A);

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentTheory;

  @override
  String get displayName => 'Music Theory';

  @override
  String get tagline =>
      'Ear training, staff reading, rhythm, harmony & songwriting';

  @override
  Color get color => indigo;

  @override
  Color get accentColor => indigoShadow;

  @override
  String get timbre => 'piano';

  @override
  String get category => 'theory';

  @override
  String get familyId => 'theory';

  @override
  String get familyLabel => 'Theory & Ear';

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
  // 4. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Ear Training & Intervals';

  @override
  Map<String, dynamic> getSpotlightUnit() => {
        'id': 'unit_theory_ear_intervals',
        'title': 'Theory Lab 1: Ear Training & Intervals',
        'subtitle':
            'Train your musical ear on high vs. low, Major vs. Minor moods, steps, skips, and hero leaps!',
        'color': indigo,
        'song_milestone': <String, dynamic>{
          'mode': 'songbook',
          'song_id': 'twinkle_starlight',
          'title': 'Ear Milestone: Twinkle, Twinkle, Little Star',
        },
        'lessons': <Map<String, dynamic>>[
          {
            'id': 'basics_high_low',
            'title': 'High vs. Low',
            'subtitle': 'Tell which musical note climbs higher!',
            'xp': 25,
            'gems': 10,
            'icon': 'HL',
            'generator': 'basics_high_low',
          },
          {
            'id': 'basics_pitch_match',
            'title': 'Pitch Match Magic',
            'subtitle': 'Match the note with your ear or microphone!',
            'xp': 35,
            'gems': 15,
            'icon': 'MIC',
            'generator': 'basics_pitch_match',
          },
          {
            'id': 'scales_major_minor',
            'title': 'Major vs. Minor Ear Quiz',
            'subtitle': 'Hear bright happy Major vs. dreamy cozy Minor!',
            'xp': 35,
            'gems': 15,
            'icon': 'M/m',
            'generator': 'scales_major_minor',
          },
          {
            'id': 'intervals_steps_skips',
            'title': 'Steps vs. Skips',
            'subtitle': 'Hear the difference between neighbors and jumps.',
            'xp': 35,
            'gems': 15,
            'icon': '2-3',
            'generator': 'intervals_steps_skips',
          },
          {
            'id': 'intervals_fifths_octaves',
            'title': 'Hero Leaps (4th, 5th, 8ve)',
            'subtitle': 'Master the boldest intervals in music!',
            'xp': 40,
            'gems': 18,
            'icon': 'P5',
            'generator': 'intervals_fifths_octaves',
          },
        ],
      };

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() => {
        'theory_scholar': {
          'title': 'Music Theory Scholar',
          'desc':
              'Complete a Music Theory lab, ear training, or composition lesson!',
          'color': indigo,
          'icon': 'THY',
        },
      };

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (instrumentUsed == id ||
        sessionId.startsWith('theory_') ||
        sessionId.startsWith('compose_')) {
      return const ['theory_scholar'];
    }
    return const [];
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => const <int>[60, 62, 64, 65, 67];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return scaleId == 'minor' ? 57 : 48;
    }
    return scaleId == 'minor' ? 62 : 60;
  }
}
