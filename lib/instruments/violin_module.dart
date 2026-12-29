import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// `AcousticCoach.SILENCE_RMS_GATE` (scripts/core/acoustic_coach.gd).
const double _silenceRmsGate = 0.015;

/// Self-contained InstrumentModule plugin for Violin (Treble Clef, Fretless
/// Bowed String) — port of `violin_module.gd`.
/// Enforces 3-tier notation policy: [MusicTheory.notationStaffAndThinPitch]
/// (always pairs sheet music with a sleek thin PitchMeterWidget and interactive
/// Suzuki-tape BowedStringWidget).
class ViolinModule extends InstrumentModule {
  const ViolinModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentViolin;

  @override
  String get displayName => 'Violin';

  @override
  String get tagline => 'Intonation tuner, finger tapes & metronome play-along';

  @override
  Color get color => UITheme.red;

  @override
  Color get accentColor => UITheme.redShadow;

  @override
  String get timbre => 'violin';

  @override
  String get category => 'bowed';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationStaffAndThinPitch;

  @override
  String get defaultClef => 'treble';

  @override
  bool get usesMicByDefault => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) => 0;

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(55, 79);

  @override
  MidiRange get sprintRange => const MidiRange(55, 79);

  @override
  List<int> get studioDemoNotes => const [55, 62, 69, 76];

  // ===========================================================================
  // 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Bowed violin synthesis: smooth bow onset, rich bright harmonics, lyrical vibrato
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.09);
    var release = 1.0;
    if (age > dur - 0.14) {
      release = math.max(0.0, (dur - age) / 0.14);
    }
    final env = attack * release;
    var vib = 1.0;
    if (age > 0.22) {
      vib += 0.0045 * math.sin(InstrumentModule.tau * 5.6 * (age - 0.22));
    }
    var s = math.sin(phase) * 0.52;
    s += math.sin(phase * 2.0) * 0.26;
    s += math.sin(phase * 3.0) * 0.18;
    s += math.sin(phase * 4.0) * 0.09;
    s += math.sin(phase * 5.0) * 0.06;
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
  String getBasicsLessonTitle() => 'Violin Open Strings (G-D-A-E)';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_violin',
      'title': 'Violin Studio: Intonation & Teacher Play-Along',
      'subtitle':
          'Live pitch meter, Suzuki finger tapes, teacher tips & optional metronome!',
      'color': const Color(0xFFC84B4B),
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'violin_open_strings',
          'title': 'Tune & Bow Open Strings',
          'subtitle':
              'Check your G, D, A, and E strings with live intonation feedback!',
          'xp': 35,
          'gems': 15,
          'icon': 'GDA',
          'generator': 'violin_open_strings',
        },
        {
          'id': 'violin_first_pos',
          'title': '1st Position Finger Tapes',
          'subtitle':
              'Play D–E–F#–G–A with instant sharp/flat teacher feedback!',
          'xp': 45,
          'gems': 18,
          'icon': '1ST',
          'generator': 'violin_first_pos',
        },
        {
          'id': 'violin_play_along',
          'title': 'Twinkle Play-Along (Metronome)',
          'subtitle':
              'Play a real melody in tune — toggle Metronome mode anytime!',
          'xp': 55,
          'gems': 25,
          'icon': 'MET',
          'generator': 'violin_play_along',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'violin_virtuoso': {
        'title': 'Violin Virtuoso',
        'desc': 'Complete a Violin intonation or play-along lesson.',
        'color': const Color(0xFFC84B4B),
        'icon': 'VLN',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('violin_')) {
      return <String>['violin_virtuoso'];
    }
    return <String>[];
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'violin_open_strings',
        'violin_first_pos',
        'violin_play_along',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    switch (genId) {
      case 'violin_open_strings':
        const opens = <int>[55, 62, 69, 76];
        return [
          _makeBowedEx(
            [opens[0], opens[1]],
            'Violin Open Strings: Bow ${MusicTheory.midiToFullName(opens[0])} then ${MusicTheory.midiToFullName(opens[1])} right in the green!',
            false,
            68,
          ),
          _makeBowedEx(
            [opens[2], opens[3]],
            'Violin Open Strings: Bow ${MusicTheory.midiToFullName(opens[2])} then ${MusicTheory.midiToFullName(opens[3])} smoothly!',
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
      case 'violin_first_pos':
        return [
          _makeBowedEx([62, 64, 66, 67],
              'Violin D String (1st Position): D – E – F# – G!', false, 72),
          _makeBowedEx([69, 71, 73, 74],
              'Violin A String (1st Position): A – B – C# – D!', false, 72),
          _makeBowedEx([62, 64, 66, 67, 69],
              'Climb cleanly across to open A: D – E – F# – G – A!', true, 76),
        ];
      case 'violin_play_along':
        return [
          _makeBowedEx([62, 62, 69, 69, 71, 71, 69],
              'Violin Play-Along: Twinkle (Part 1) — try Metronome mode!', true, 78),
          _makeBowedEx(
              [67, 67, 66, 66, 64, 64, 62],
              'Violin Play-Along: Twinkle (Part 2) — watch F# & E intonation!',
              true,
              78),
          _makeBowedEx([66, 66, 67, 69, 69, 67, 66, 64],
              'Violin Play-Along: Ode to Joy in D Major!', true, 80),
        ];
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => <int>[55, 62, 69, 76];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    if (twoOctave) {
      return scaleId == 'minor' ? 57 : 55;
    }
    return scaleId == 'minor' ? 69 : 62;
  }

  Map<String, dynamic> _makeBowedEx(
      List<int> notes, String prompt, bool metronomeDefault, int bpm) {
    return {
      'type': 'bowed_play_along',
      'instrument_id': MusicTheory.instrumentViolin,
      'prompt': prompt,
      'hint':
          'Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.',
      'target_midis': notes,
      'clef': 'treble',
      'metronome_default': metronomeDefault,
      'bpm': bpm,
      'timbre': 'violin',
    };
  }
}
