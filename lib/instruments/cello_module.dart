import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// `AcousticCoach.SILENCE_RMS_GATE` (scripts/core/acoustic_coach.gd).
const double _silenceRmsGate = 0.015;

/// Self-contained InstrumentModule plugin for Cello (Bass Clef, Fretless
/// Bowed String) — port of `cello_module.gd`.
/// Enforces 3-tier notation policy: [MusicTheory.notationStaffAndThinPitch]
/// (always pairs Bass Clef sheet music with a sleek thin PitchMeterWidget and
/// interactive BowedStringWidget).
class CelloModule extends InstrumentModule {
  const CelloModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentCello;

  @override
  String get displayName => 'Cello';

  @override
  String get tagline => 'Deep strings, intonation coach & bass clef play-along';

  @override
  Color get color => UITheme.purple;

  @override
  Color get accentColor => UITheme.purpleShadow;

  @override
  String get timbre => 'cello';

  @override
  String get category => 'bowed';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffAndThinPitch;

  @override
  String get defaultClef => 'bass';

  @override
  bool get usesMicByDefault => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) => -12;

  @override
  int get popMelodyShift => -12;

  @override
  MidiRange get duetRange => const MidiRange(38, 60);

  @override
  MidiRange get sprintRange => const MidiRange(36, 60);

  @override
  List<int> get studioDemoNotes => const [36, 43, 50, 57];

  // ===========================================================================
  // 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Bowed cello synthesis: warm deep bow onset, resonant lower harmonics, expressive vibrato
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.12);
    var release = 1.0;
    if (age > dur - 0.14) {
      release = math.max(0.0, (dur - age) / 0.14);
    }
    final env = attack * release;
    var vib = 1.0;
    if (age > 0.22) {
      vib += 0.0045 * math.sin(InstrumentModule.tau * 4.8 * (age - 0.22));
    }
    var s = math.sin(phase) * 0.52;
    s += math.sin(phase * 2.0) * 0.28;
    s += math.sin(phase * 3.0) * 0.14;
    s += math.sin(phase * 4.0) * 0.09;
    s += math.sin(phase * 5.0) * 0.04;
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * vib * dt,
        InstrumentModule.tau * 12.0);
    return s * env * 0.88;
  }

  // ===========================================================================
  // 6. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 1.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    final pitchStdCents = (ctx['pitch_std_cents'] as num? ?? 0.0).toDouble();
    final rmsCv = (ctx['rms_cv'] as num? ?? 0.0).toDouble();

    if (rms >= 0.22 &&
        (aperiodicity >= 0.18 || noiseRatio >= 2.2 || clipRatio >= 0.015)) {
      return InstrumentModule.makeCoachResult(
        'bow_too_hard',
        'warn',
        'LIGHTER BOW',
        'Pressing a bit hard — lighten your bow weight for a smooth, warm tone!',
        UITheme.red,
      );
    }
    if (rms >= _silenceRmsGate &&
        rms < 0.045 &&
        (noiseRatio >= 1.9 || aperiodicity >= 0.16)) {
      return InstrumentModule.makeCoachResult(
        'bow_too_light',
        'hint',
        'SINK BOW',
        'A bit airy — sink gentle arm weight into the string!',
        UITheme.blue,
      );
    }
    if (pitchStdCents > 18.0 || rmsCv >= 0.32) {
      return InstrumentModule.makeCoachResult(
        'unsteady_bow',
        'hint',
        'STEADY BOW',
        'Keep a smooth, even bow speed from frog to tip!',
        UITheme.orange,
      );
    }
    return {};
  }

  @override
  Map<String, dynamic> getIntonationTip(double centsErr,
      {double tolerance = 20.0}) {
    final sc = InstrumentModule.signedCents(centsErr);
    if (centsErr.abs() <= tolerance) {
      return {
        'status': 'in_tune',
        'color': UITheme.green,
        'headline': 'IN TUNE! (${sc}c)',
        'tip': 'Lovely clear pitch! Hold it steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline': 'A bit SHARP (${sc}c)',
        'tip':
            'Teacher tip: Slide your finger slightly back toward the scroll/nut.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline': 'A bit FLAT (${sc}c)',
      'tip': 'Teacher tip: Roll your finger slightly forward toward the bridge.',
    };
  }

  // ===========================================================================
  // 7. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Cello Open Strings (C-G-D-A)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_cello',
      'title': 'Cello Studio: Intonation & Teacher Play-Along',
      'subtitle':
          'Deep C–G–D–A strings, bass clef, finger tapes & optional metronome!',
      'color': const Color(0xFF6D5B8F),
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'cello_open_strings',
          'title': 'Tune & Bow Open Strings',
          'subtitle':
              'Play resonant C, G, D, and A open strings right in tune!',
          'xp': 35,
          'gems': 15,
          'icon': 'CGD',
          'generator': 'cello_open_strings',
        },
        {
          'id': 'cello_first_pos',
          'title': '1st Position Finger Tapes',
          'subtitle':
              'Play C–D–E–F–G with teacher sharp/flat intonation guidance!',
          'xp': 45,
          'gems': 18,
          'icon': '1ST',
          'generator': 'cello_first_pos',
        },
        {
          'id': 'cello_play_along',
          'title': 'Ode to Joy Play-Along (Metronome)',
          'subtitle':
              'Play along in Bass Clef with optional metronome & teacher report!',
          'xp': 55,
          'gems': 25,
          'icon': 'MET',
          'generator': 'cello_play_along',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'cello_champ': {
        'title': 'Cello Champion',
        'desc': 'Complete a Cello intonation or play-along lesson.',
        'color': const Color(0xFF6D5B8F),
        'icon': 'CLO',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('cello_')) {
      return <String>['cello_champ'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'cello_open_strings',
        'cello_first_pos',
        'cello_play_along',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'cello_open_strings':
        const opens = <int>[36, 43, 50, 57];
        return [
          _makeBowedEx(
            [opens[0], opens[1]],
            'Cello Open Strings: Bow ${MusicTheory.midiToFullName(opens[0])} then ${MusicTheory.midiToFullName(opens[1])} right in the green!',
            false,
            68,
          ),
          _makeBowedEx(
            [opens[2], opens[3]],
            'Cello Open Strings: Bow ${MusicTheory.midiToFullName(opens[2])} then ${MusicTheory.midiToFullName(opens[3])} smoothly!',
            false,
            68,
          ),
          _makeBowedEx(
            [opens[0], opens[1], opens[2], opens[3]],
            'All 4 Open Strings in a row! Try toggling Metronome mode!',
            true,
            72,
          ),
        ];
      case 'cello_first_pos':
        return [
          _makeBowedEx([43, 45, 47, 48],
              'Cello G String (1st Position): G – A – B – C!', false, 68),
          _makeBowedEx([50, 52, 54, 55],
              'Cello D String (1st Position): D – E – F# – G!', false, 68),
          _makeBowedEx([50, 52, 54, 55, 57],
              'Climb up to open A string: D – E – F# – G – A!', true, 72),
        ];
      case 'cello_play_along':
        return [
          _makeBowedEx(
              [54, 54, 55, 57, 57, 55, 54, 52],
              'Cello Play-Along: Ode to Joy (Part 1) — turn on Metronome!',
              true,
              76),
          _makeBowedEx(
              [50, 50, 52, 54, 54, 52, 52],
              'Cello Play-Along: Ode to Joy (Part 2) — listen for clean intonation!',
              true,
              76),
          _makeBowedEx([43, 43, 50, 50, 52, 52, 50],
              'Cello Play-Along: Twinkle Theme on G & D strings!', true, 74),
        ];
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[36, 43, 50, 57];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return 36;
    }
    return scaleId == 'minor' ? 45 : 48;
  }

  Map<String, dynamic> _makeBowedEx(
      List<int> notes, String prompt, bool metronomeDefault, int bpm) {
    return {
      'type': 'bowed_play_along',
      'instrument_id': MusicTheory.instrumentCello,
      'prompt': prompt,
      'hint':
          'Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.',
      'target_midis': notes,
      'clef': 'bass',
      'metronome_default': metronomeDefault,
      'bpm': bpm,
      'timbre': 'cello',
    };
  }
}
