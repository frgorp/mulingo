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

  /// Port of `AcousticCoach.SILENCE_RMS_GATE`.
  static const double silenceRmsGate = 0.015;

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
    // Shift +12 semitones if the lowest pitched note sits below Key-of-D Dizi A4 (MIDI 69)
    var lo = 999;
    for (final m in InstrumentModule.pitchedMidis(rawNotes)) {
      lo = math.min(lo, m);
    }
    if (lo < 69 && lo < 999) {
      return 12;
    }
    return 0;
  }

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange => const MidiRange(69, 86);

  @override
  MidiRange get sprintRange => const MidiRange(62, 86);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes =>
      const [69, 71, 74, 76, 78, 79, 81, 83, 86];

  static Map<String, dynamic> getFingering(int midi) =>
      MusicTheory.diziFingering(midi);

  // ===========================================================================
  // 4. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Chinese Bamboo Dizi: bright singing fundamental + shimmering dimo membrane upper harmonics
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.04);
    var release = 1.0;
    if (age > dur - 0.11) {
      release = math.max(0.0, (dur - age) / 0.11);
    }
    final env = attack * release;
    var vib = 1.0;
    if (age > 0.15) {
      vib += 0.0055 * math.sin(InstrumentModule.tau * 6.0 * (age - 0.15));
    }
    final noise = rng.nextDouble() * 2.0 - 1.0;
    final chiff = noise * 0.20 * math.exp(-age * 26.0);
    var s = math.sin(phase) * 0.54;
    s += math.sin(phase * 2.0) * 0.20;
    s += math.sin(phase * 3.0) * 0.16;
    s += math.sin(phase * 4.0) * 0.07;
    s += math.sin(phase * 5.0) * 0.06;
    s += chiff;
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * vib * dt,
        InstrumentModule.tau * 12.0);
    return s * env * 0.94;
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
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'dizi_open_holes',
          'title': 'Meet the 6 Bamboo Holes (Do–Re–Mi–Sol–La)',
          'subtitle':
              'Learn traditional D-key Dizi fingerings (top 3 holes = Do)!',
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
        out.add(_makeDiziEx([74, 76, 78],
            'Dizi Key of D Basics: Top 3 holes closed = Do(D5) -> Re(E5) -> Mi(F#5)!'));
        out.add(_makeDiziEx([69, 71, 74, 76, 78],
            'All 6 Holes Closed = Low Sol(A4)! Climb A4 -> B4 -> D5 -> E5 -> F#5!'));
        out.add(_makeDiziEx([74, 76, 78, 79, 81],
            'Forked Finger 4(G5) & Sol(A5): Play Do – Re – Mi – Fa – Sol on Dizi!'));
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
        final yoMel = (MusicTheory.worldScales['japanese_yo']!['sample_melody']
                as List)
            .cast<int>()
            .toList();
        out.add(_makeDiziEx([69, 81, 71, 83, 74, 86],
            'Dizi Overblow Practice: Same fingers, faster focused air leaps an octave!'));
        out.add(_makeDiziEx([69, 71, 74, 76, 78, 81, 83, 86],
            'Full 1.5-Octave Chinese Pentatonic Climb on Dizi (A4 -> D6)!'));
        out.add(_makeDiziEx(
            yoMel, 'Bonus East Asian Tune: Japanese Yo Scale on Dizi!'));
        break;
    }
    return out;
  }

  Map<String, dynamic> _makeDiziEx(List<int> notes, String prompt) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentDizi,
      'prompt': prompt,
      'hint':
          'Follow the 6 bamboo finger holes (● closed, ○ open) and watch for Overblow in the bright upper octave!',
      'target_midis': notes,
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
