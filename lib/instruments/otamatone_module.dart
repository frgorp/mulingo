import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Playful **Otamatone** plugin module!
///
/// Uses `notationStaffAndThinPitch` (Staff + Thin Pitch Bar) because the
/// Otamatone's fretless touch-stem needs real-time pitch guidance just like
/// a bowed string — paired with a compact, no-grind 1-unit **Otamatone Fun Lab**
/// (3 quick lessons + full access to Songbook, Pop Band, Studio, Sprint & Duet!).
class OtamatoneModule extends InstrumentModule {
  const OtamatoneModule();

  static const Color coral = Color(0xFFE06D7A);
  static const Color coralShadow = Color(0xFFB34754);

  @override
  String get id => MusicTheory.instrumentOtamatone;
  @override
  String get displayName => 'Otamatone';
  @override
  String get tagline => 'Slide the stem & squeeze the cheeks for wah-wah melodies!';
  @override
  Color get color => coral;
  @override
  Color get accentColor => coralShadow;
  @override
  String get timbre => 'otamatone';
  @override
  String get category => 'synth';

  @override
  String get notationMode => MusicTheory.notationStaffAndThinPitch;
  @override
  String get defaultClef => 'treble';
  @override
  bool get usesMicByDefault => true;

  @override
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    final hi = midis.reduce(math.max);
    if (hi < 60) return 12;
    if (lo > 79) return -12;
    return 0;
  }

  @override
  MidiRange get duetRange => const MidiRange(60, 79);
  @override
  MidiRange get sprintRange => const MidiRange(60, 79);
  @override
  List<int> get studioDemoNotes => const [60, 62, 64, 65, 67, 69, 71, 72];

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    if (rms < InstrumentModule.silenceRmsGate) return {};
    if (clipRatio >= 0.025) {
      return InstrumentModule.makeCoachResult(
        'otamatone_loud',
        'warn',
        'GENTLER WAH',
        'Super loud wah-wah! Hold the Otamatone a touch farther from the mic.',
        UITheme.orange,
      );
    }
    return {};
  }

  @override
  Map<String, dynamic> getIntonationTip(double centsErr,
      {double tolerance = 26.0}) {
    if (centsErr.abs() <= tolerance) {
      return {
        'status': 'in_tune',
        'color': UITheme.green,
        'headline': 'WAH-DERFUL! (${InstrumentModule.signedCents(centsErr)}c)',
        'tip': 'Spot-on stem pitch! Squeeze the cheeks for extra vibrato!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 50.0 ? UITheme.orange : UITheme.red,
        'headline': 'A hair HIGH (${InstrumentModule.signedCents(centsErr)}c)',
        'tip': 'Slide your finger slightly LOWER along the touch stem!',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -50.0 ? UITheme.blue : UITheme.red,
      'headline': 'A hair LOW (${InstrumentModule.signedCents(centsErr)}c)',
      'tip': 'Slide your finger slightly HIGHER along the touch stem!',
    };
  }

  @override
  String getBasicsLessonTitle() => 'Meet the Otamatone (Wah-Wah!)';

  /// Compact 1-Unit Fun Lab (no heavy 6-unit curriculum — just pure joy!).
  @override
  Map<String, dynamic> getSpotlightUnit() => {
        'id': 'unit_otamatone',
        'title': 'Otamatone Fun Lab: Slide & Wah-Wah!',
        'subtitle':
            'Quick, silly, and surprisingly musical — then jam in Songbook, Pop Band & Duet!',
        'color': coral,
        'song_milestone': <String, dynamic>{
          'mode': 'songbook',
          'song_id': 'twinkle_starlight',
          'title': 'Milestone Song: Twinkle, Twinkle (Wah-Wah Edition!)',
        },
        'lessons': <Map<String, dynamic>>[
          {
            'id': 'otamatone_wah_basics',
            'title': 'Meet the Otamatone (Wah-Wah!)',
            'subtitle': 'Tap & slide C4–D4–E4–G4 on the touch stem and squeeze for WAH!',
            'xp': 30,
            'gems': 15,
            'icon': 'WAH',
            'generator': 'otamatone_wah_basics',
          },
          {
            'id': 'otamatone_glissando',
            'title': 'Slide & Squeeze: Ribbon Glides',
            'subtitle': 'Land playful leaps across C4–E4–G4–C5 without slipping!',
            'xp': 35,
            'gems': 15,
            'icon': 'GLD',
            'generator': 'otamatone_glissando',
          },
          {
            'id': 'otamatone_ode_to_wah',
            'title': 'Otamatone Anthem: Ode to Wah!',
            'subtitle': 'Perform Beethoven\'s Ode to Joy in glorious wah-wah tone!',
            'xp': 45,
            'gems': 20,
            'icon': 'JOY',
            'generator': 'otamatone_ode_to_wah',
          },
        ],
      };

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() => {
        'otamatone_maestro': {
          'title': 'Wah-Wah Virtuoso',
          'desc': 'Complete an Otamatone Fun Lab lesson or play a song on the Otamatone!',
          'color': coral,
          'icon': 'WAH',
        },
      };

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (instrumentUsed == id || sessionId.startsWith('otamatone_')) {
      return ['otamatone_maestro'];
    }
    return const [];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'otamatone_wah_basics',
        'otamatone_glissando',
        'otamatone_ode_to_wah',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'otamatone_wah_basics':
        return [
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [60, 62, 64, 67],
            'durations': [1.0, 1.0, 1.0, 2.0],
            'prompt':
                'Tap or slide your finger along the Otamatone stem: C4 → D4 → E4 → G4! (Tap its face to toggle WAH!)',
            'hint':
                'Start near the left of the stem on C4 and slide smoothly right — or play a real Otamatone into your mic!',
            'teach_card': {
              'title': 'Meet the Otamatone!',
              'body':
                  'Slide along the black touch stem to change pitch (LOW left → HIGH right), and squeeze its cheeks (tap the face!) to open its mouth for a bright "WAH!" sound!',
              'midis': [60, 62, 64, 67],
              'clef': 'treble',
              'timbre': timbre,
            },
          },
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [64, 62, 60, 62, 64],
            'durations': [1.0, 1.0, 1.0, 1.0, 2.0],
            'prompt': 'Wah-Wah Wave: Play E4 – D4 – C4 – D4 – E4!',
            'hint': 'Watch the golden target ring on the stem and keep the pitch needle in the green.',
          },
        ];
      case 'otamatone_glissando':
        return [
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [60, 64, 67, 72],
            'durations': [1.0, 1.0, 1.0, 2.0],
            'prompt': 'Slide & Squeeze Arpeggio: Glide up C4 → E4 → G4 → high C5!',
            'hint': 'Try dragging straight across the ribbon like a real Otamatone glissando!',
          },
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [72, 67, 64, 60],
            'durations': [1.0, 1.0, 1.0, 2.0],
            'prompt': 'Swoop Back Home: High C5 → G4 → E4 → C4!',
            'hint': 'Land gently on each target note as you glide back down.',
          },
        ];
      case 'otamatone_ode_to_wah':
        return [
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [64, 64, 65, 67, 67, 65, 64, 62],
            'durations': [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
            'prompt': 'Otamatone Anthem (Part 1): Play Ode to Joy — E E F G | G F E D!',
            'hint': 'Tap Hear Piece first if you want to hear the wah-wah melody!',
          },
          {
            'type': 'staff_play_phrase',
            'instrument_id': id,
            'timbre': timbre,
            'clef': 'treble',
            'key_signature': 'C',
            'notes': [60, 60, 62, 64, 64, 62, 62],
            'durations': [1.0, 1.0, 1.0, 1.0, 1.5, 0.5, 2.0],
            'prompt': 'Grand Finale (Part 2): C C D E | E D D — squeeze the cheeks for the finale!',
            'hint': 'Tap the Otamatone face to open its mouth wide for a triumphant WAH!',
          },
        ];
      default:
        return const [];
    }
  }
}
