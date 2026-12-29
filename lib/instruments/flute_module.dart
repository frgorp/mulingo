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

  /// Port of `AcousticCoach.SILENCE_RMS_GATE`.
  static const double silenceRmsGate = 0.015;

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
  int songbookShift(List<dynamic> rawNotes) => 0;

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
      const [62, 64, 65, 67, 69, 71, 72, 74, 76, 79, 81, 84];

  static Map<String, dynamic> getFingering(int midi) =>
      MusicTheory.fluteFingering(midi);

  // ===========================================================================
  // 4. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Concert Silver Flute: pure singing fundamental + soft breath chiff at onset + lyrical vibrato
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.055);
    var release = 1.0;
    if (age > dur - 0.12) {
      release = math.max(0.0, (dur - age) / 0.12);
    }
    final env = attack * release;
    var vib = 1.0;
    if (age > 0.20) {
      vib += 0.0042 * math.sin(InstrumentModule.tau * 5.4 * (age - 0.20));
    }
    final noise = rng.nextDouble() * 2.0 - 1.0;
    final chiff = noise * 0.16 * math.exp(-age * 24.0);
    final s = math.sin(phase) * 0.80 +
        math.sin(phase * 2.0) * 0.17 +
        math.sin(phase * 3.0) * 0.04 +
        chiff;
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * vib * dt,
        InstrumentModule.tau * 12.0);
    return s * env * 0.92;
  }

  // ===========================================================================
  // 5. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final detected = ctx['detected'] == true;
    final midiFloat = (ctx['midi_float'] as num? ?? -1.0).toDouble();
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 0.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    final harmonicBrightness =
        (ctx['harmonic_brightness'] as num? ?? 0.0).toDouble();
    final cents = (ctx['cents'] as num? ?? 0.0).toDouble();

    if (detected &&
        targetMidi >= 0 &&
        midiFloat >= 0.0 &&
        (midiFloat - (targetMidi + 12).toDouble()).abs() <= 1.2) {
      return InstrumentModule.makeCoachResult(
        'overblow_octave',
        'warn',
        'SOFTER AIR',
        'Blowing too hard (jumped an octave!) — relax and use a warmer, gentler airstream!',
        UITheme.orange,
      );
    }
    if (rms >= 0.24 ||
        clipRatio >= 0.015 ||
        (detected && harmonicBrightness >= 1.45 && cents > 16.0)) {
      return InstrumentModule.makeCoachResult(
        'blowing_too_hard',
        'warn',
        'GENTLER BREATH',
        'Blowing a bit too hard — soften your breath so the note stays warm and in tune!',
        UITheme.red,
      );
    }
    if ((noiseRatio >= 2.1 || aperiodicity >= 0.18) &&
        rms >= silenceRmsGate &&
        rms < 0.16) {
      return InstrumentModule.makeCoachResult(
        'breathy_air',
        'hint',
        'FOCUS AIR',
        'A bit breathy — aim a narrow, steady airstream across the blow hole!',
        UITheme.blue,
      );
    }
    return {};
  }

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
          'Interactive key fingerings, breath-register coaching, live pitch meter & Celtic melodies!',
      'color': const Color(0xFF5B8FA8),
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'flute_first_notes',
          'title': 'First Flute Notes (B – A – G – C)',
          'subtitle':
              'Learn left-hand silver keys & hold clear, steady flute tone!',
          'xp': 35,
          'gems': 15,
          'icon': 'BAG',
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
        out.add(_makeFluteEx([71, 69, 67],
            'Flute Starter Trio: Play B4 -> A4 -> G4 with smooth, warm breath!'));
        out.add(_makeFluteEx([71, 69, 67, 69, 71, 71, 71],
            'Hot Cross Buns & Mary Phrase on Concert Flute!'));
        out.add(_makeFluteEx([67, 69, 71, 72],
            'Add High C5 (just Left Index + Pinky Eb key!): G -> A -> B -> C!'));
        break;
      case 'flute_fingerings_2oct':
        out.add(_makeFluteEx([62, 64, 66, 67, 69, 71, 73, 74],
            'Lower Register Flute: D4 Major Scale up to D5!'));
        out.add(_makeFluteEx([74, 76, 78, 79, 81, 83, 84],
            'Upper Register Flute: Focus faster air from D5 up to soaring C6!'));
        out.add(_makeFluteEx([62, 74, 67, 79, 72, 84],
            'Flute Octave Slurs: Leap smoothly between Low & High registers!'));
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

  Map<String, dynamic> _makeFluteEx(List<int> notes, String prompt) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentFlute,
      'prompt': prompt,
      'hint':
          'Match each note cleanly with steady breath, or tap the flute to practice fingerings quietly!',
      'target_midis': notes,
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
