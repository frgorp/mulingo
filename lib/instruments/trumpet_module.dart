import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule for 3-Valve Bb Brass Trumpet.
/// Set-pitch brass instrument: NOTATION_STAFF_ONLY (Treble clef, NEVER a pitch bar!).
/// Uses live mic + ToneCoachPill for lip-partial/air-support coaching in Practice Studio.
class TrumpetModule extends InstrumentModule {
  const TrumpetModule();

  /// Port of `AcousticCoach.SILENCE_RMS_GATE`.
  static const double silenceRmsGate = 0.015;

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentTrumpet;

  @override
  String get displayName => 'Trumpet';

  @override
  String get tagline => '3 brass valves, lip partials, pop hooks & blues scales';

  @override
  Color get color => const Color(0xFFD4952A);

  @override
  Color get accentColor => const Color(0xFF9E6B15);

  @override
  String get timbre => 'trumpet';

  @override
  String get category => 'brass';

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
  MidiRange get duetRange => const MidiRange(58, 77);

  @override
  MidiRange get sprintRange => const MidiRange(58, 77);

  @override
  String get sprintClef => 'treble';

  @override
  List<int> get studioDemoNotes =>
      const [58, 60, 62, 63, 65, 67, 69, 70, 72, 74, 77];

  static Map<String, dynamic> getValves(int concertMidi) =>
      MusicTheory.trumpetValves(concertMidi);

  // ===========================================================================
  // 4. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Brass Trumpet: crisp lip-buzz onset + golden harmonic bloom
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.032);
    var release = 1.0;
    if (age > dur - 0.09) {
      release = math.max(0.0, (dur - age) / 0.09);
    }
    final env = attack * release;
    final bright = (age / 0.08).clamp(0.35, 1.0).toDouble();
    var vib = 1.0;
    if (age > 0.28) {
      vib += 0.003 * math.sin(InstrumentModule.tau * 5.0 * (age - 0.28));
    }
    var s = math.sin(phase) * 0.42;
    s += math.sin(phase * 2.0) * 0.30 * bright;
    s += math.sin(phase * 3.0) * 0.22 * bright;
    s += math.sin(phase * 4.0) * 0.14 * bright;
    s += math.sin(phase * 5.0) * 0.08 * bright;
    s += math.sin(phase * 6.0) * 0.04 * bright;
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
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    final harmonicBrightness =
        (ctx['harmonic_brightness'] as num? ?? 0.0).toDouble();

    if (detected && targetMidi >= 0 && midiFloat >= 0.0) {
      final semiAbove = midiFloat - targetMidi.toDouble();
      if (semiAbove >= 4.2 && semiAbove <= 13.5) {
        return InstrumentModule.makeCoachResult(
          'high_partial',
          'warn',
          'RELAX LIPS',
          'High harmonic partial — loosen your lips and blow warmer air!',
          UITheme.orange,
        );
      }
    }
    if (clipRatio >= 0.015 || (rms >= 0.26 && harmonicBrightness >= 1.8)) {
      return InstrumentModule.makeCoachResult(
        'blowing_too_hard',
        'warn',
        'EASE UP',
        'Blasting a bit hard — relax your embouchure for a rich golden brass tone!',
        UITheme.red,
      );
    }
    if (rms >= silenceRmsGate && rms < 0.05 && aperiodicity >= 0.16) {
      return InstrumentModule.makeCoachResult(
        'weak_buzz',
        'hint',
        'STEADY AIR',
        'Support your lip buzz with a steady tummy breath!',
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
        'tip': 'Golden centered brass tone! Hold your buzz steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline':
            'Slightly HIGH / Sharp (${InstrumentModule.signedCents(centsErr)}c)',
        'tip': 'Relax your lip corners slightly and use warm, open air.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline':
          'Slightly LOW / Flat (${InstrumentModule.signedCents(centsErr)}c)',
      'tip':
          'Firm your embouchure corners and support with faster, steady air!',
    };
  }

  // ===========================================================================
  // 6. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'First Trumpet Notes & Valves';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_trumpet',
      'title': 'Trumpet Brass Studio: 3 Valves, Buzz & Pop Hooks',
      'subtitle':
          'Interactive 3-valve piston trainer, lip partials, live pitch meter, fanfares & Blues!',
      'color': const Color(0xFFD4952A),
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'trumpet_valve_basics',
          'title': '3 Brass Valves & First 5 Notes',
          'subtitle': 'Master Open (0), 1–3, 1–2, 1 & 2 valve combinations!',
          'xp': 35,
          'gems': 15,
          'icon': '123',
          'generator': 'trumpet_valve_basics',
        },
        {
          'id': 'trumpet_lip_partials',
          'title': 'Lip Buzz Partials (Play Higher with 0 Valves!)',
          'subtitle': 'Jump between C, G, C5 & E5 using air speed and lip buzz!',
          'xp': 45,
          'gems': 20,
          'icon': 'BUZ',
          'generator': 'trumpet_lip_partials',
        },
        {
          'id': 'trumpet_fanfare_blues',
          'title': 'Trumpet Fanfare, Pop Hooks & Blues!',
          'subtitle': 'Play bold brass pop lines & soulful Blues scale phrases!',
          'xp': 55,
          'gems': 25,
          'icon': 'TPT',
          'generator': 'trumpet_fanfare_blues',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'brass_hero': {
        'title': 'Trumpet Brass Hero',
        'desc': 'Complete a Trumpet valve & brass lesson!',
        'color': const Color(0xFFD4952A),
        'icon': 'TPT',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    final out = <String>[];
    if (sessionId.startsWith('trumpet_')) {
      out.add('brass_hero');
    }
    return out;
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'trumpet_valve_basics',
        'trumpet_lip_partials',
        'trumpet_fanfare_blues',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    final out = <Map<String, dynamic>>[];
    switch (genId) {
      case 'trumpet_valve_basics':
        out.add(_makeTrumpetEx([58, 60, 62, 63, 65],
            'Trumpet First 5 Notes (Concert Bb3–F4 / Written C4–G4): Press the brass valves!',
            true));
        out.add(_makeTrumpetEx([58, 62, 65, 62, 58],
            'Trumpet Open & 1-2 Fanfare (Written C – E – G – E – C)!', true));
        out.add({
          'type': 'multiple_choice',
          'prompt':
              'How many piston valves does a standard Bb Trumpet use to play every chromatic note?',
          'hint':
              'Combined with different lip-buzz partials, just a few valves cover over 2.5 octaves!',
          'audio_melody': <int>[58, 65, 70],
          'timbre': 'trumpet',
          'choices': <String>[
            '3 valves + lip buzz partials!',
            '12 valves',
            '88 keys',
          ],
          'correct_index': 0,
        });
        break;
      case 'trumpet_lip_partials':
        out.add(_makeTrumpetEx([58, 65, 70, 74],
            'Zero-Valve Lip Slurs! Play Concert Bb3 -> F4 -> Bb4 -> D5 ALL OPEN!',
            false));
        out.add(_makeTrumpetEx([65, 67, 69, 70, 72],
            'Upper-Middle Trumpet Climb (Written G4 up to D5)!', true));
        out.add(_makeTrumpetEx([70, 65, 62, 58],
            'Bold Brass Descending Arpeggio (Bb4 -> F4 -> D4 -> Bb3)!', false));
        break;
      case 'trumpet_fanfare_blues':
        final bluesSc =
            MusicTheory.getWorldScaleMidis('blues_scale', rootOverride: 60);
        out.add(_makeTrumpetEx(bluesSc,
            'Soulful Trumpet Blues Scale (C – Eb – F – F# Blue Note – G – Bb – C)!',
            false));
        out.add(_makeTrumpetEx(
            [58, 65, 65, 70, 70, 74, 70], 'Hero Brass Pop Fanfare Hook!', false));
        out.add(_makeTrumpetEx([60, 63, 65, 66, 67, 65, 63, 60],
            'Jazz & Pop Trumpet Blues Riff!', false));
        break;
    }
    return out;
  }

  Map<String, dynamic> _makeTrumpetEx(
      List<int> notes, String prompt, bool interactiveValves) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentTrumpet,
      'prompt': prompt,
      'hint':
          'Press the matching Brass Valves (1, 2, 3) and match your lip buzz partial — or blow into your mic!',
      'target_midis': notes,
      'interactive_valves': interactiveValves,
      'timbre': 'trumpet',
    };
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => [58, 60, 62, 63, 65];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) =>
      scaleId == 'major' ? 58 : 60;
}
