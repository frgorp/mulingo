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

  @override
  bool get preferFlats => true;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  @override
  int songbookShift(List<dynamic> rawNotes) {
    final midis = InstrumentModule.pitchedMidis(rawNotes);
    if (midis.isEmpty) return 0;
    final lo = midis.reduce(math.min);
    final hi = midis.reduce(math.max);
    // Keep Bass-clef pieces (e.g. Bach Cello Prelude) inside Bb Trumpet playable range.
    if (lo < 54 && hi + 12 <= 84) {
      return 12;
    }
    return 0;
  }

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
  // 4. ACOUSTIC TONE COACH & INTONATION ADVICE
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
    if (rms >= InstrumentModule.silenceRmsGate &&
        rms < 0.05 &&
        aperiodicity >= 0.16) {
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
          'Interactive 3-valve piston trainer, lip partials, live tone coach & breath support, fanfares & Blues!',
      'color': const Color(0xFFD4952A),
      'song_milestone': <String, dynamic>{
        'mode': 'songbook',
        'song_id': 'saints_marching',
        'title': 'Milestone Song: When the Saints Go Marching In',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'trumpet_valve_basics',
          'title': 'All 7 Brass Valve Combos (Bb3 – Bb4)',
          'subtitle':
              'Master every piston combo — 0, 2, 1, 1–2, 2–3, 1–3 & 1–2–3 — in Concert Bb!',
          'xp': 35,
          'gems': 15,
          'icon': '123',
          'generator': 'trumpet_valve_basics',
        },
        {
          'id': 'trumpet_lip_partials',
          'title': 'Lip Buzz Partials (Play Higher with 0 Valves!)',
          'subtitle':
              'Jump between Concert Bb3, F4, Bb4 & D5 (Written C–G–C–E) using air speed and lip buzz!',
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
        final trumpetTeach = <String, dynamic>{
          'title': 'Concert Pitch vs. Written Bb Trumpet & All 7 Valve Combos',
          'body':
              'A Bb Trumpet transposes: reading Written C4 (Open 0) sounds Concert Bb3 — one whole step lower! The 3 pistons lower pitch by 1 half-step (Valve 2), 2 half-steps (Valve 1), or 3 half-steps (Valve 3), giving all 7 chromatic combos: Open (0), 2, 1, 1–2, 2–3, 1–3, and 1–2–3!',
          'clef': 'treble',
          'midis': <int>[58, 60, 62, 63, 65, 70],
          'key_signature': 'Bb',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'trumpet',
        };
        final tEx0 = _makeTrumpetEx(
          [58, 59, 60, 61, 62],
          'Low Valve Combos (Concert / Written): Bb3/C4 (0) → B3/Db4 (1–2–3) → C4/D4 (1–3) → Db4/Eb4 (2–3) → D4/E4 (1–2)!',
          true,
        );
        tEx0['teach_card'] = trumpetTeach;
        out.add(tEx0);
        out.add(_makeTrumpetEx(
          [63, 64, 65, 66, 69, 70],
          'Middle & Upper Valve Combos (Concert / Written): Eb4/F4 (1) → E4/Gb4 (2) → F4/G4 (0) → Gb4/Ab4 (2–3) → A4/B4 (2) → Bb4/C5 (0)!',
          true,
        ));
        out.add({
          'type': 'multiple_choice',
          'prompt':
              'When you play Written C4 (Open 0) on a Bb Trumpet, what Concert pitch rings out?',
          'hint':
              'Bb Trumpet sounds one whole step (2 semitones) lower than written — Written C4 = Concert Bb3!',
          'audio_melody': <int>[58, 65, 70],
          'timbre': 'trumpet',
          'choices': <String>[
            'Concert C4 (same as written)',
            'Concert Bb3 (one whole step lower!)',
            'Concert Eb4 (a minor 3rd higher)',
          ],
          'correct_index': 1,
        });
        break;
      case 'trumpet_lip_partials':
        out.add(_makeTrumpetEx(
            [58, 65, 70, 74],
            'Zero-Valve Lip Slurs! Play Concert Bb3 → F4 → Bb4 → D5 (Written C4 → G4 → C5 → E5) ALL OPEN (0)!',
            false));
        out.add(_makeTrumpetEx(
            [65, 67, 69, 70, 72],
            'Upper-Middle Trumpet Climb: Concert F4 → G4 → A4 → Bb4 → C5 (Written G4 → A4 → B4 → C5 → D5)!',
            true));
        out.add(_makeTrumpetEx(
            [70, 65, 62, 58],
            'Bold Brass Descending Arpeggio: Concert Bb4 → F4 → D4 → Bb3 (Written C5 → G4 → E4 → C4)!',
            false));
        break;
      case 'trumpet_fanfare_blues':
        final bluesSc =
            MusicTheory.getWorldScaleMidis('blues_scale', rootOverride: 60);
        out.add(_makeTrumpetEx(
            bluesSc,
            'Soulful Trumpet Blues Scale: Concert C4 – Eb4 – F4 – Gb4 – G4 – Bb4 – C5 (Written D4 – F4 – G4 – Ab4 – A4 – C5 – D5)!',
            false,
            keySignature: 'C'));
        out.add(_makeTrumpetEx(
            [58, 65, 65, 70, 70, 74, 70],
            'Hero Brass Pop Fanfare Hook: Concert Bb3 – F4 – Bb4 – D5 (Written C4 – G4 – C5 – E5)!',
            false));
        out.add(_makeTrumpetEx(
            [60, 63, 65, 66, 67, 65, 63, 60],
            'Jazz & Pop Trumpet Blues Riff: Concert C4 – Eb4 – F4 – Gb4 – G4 (Written D4 – F4 – G4 – Ab4 – A4)!',
            false,
            keySignature: 'C'));
        break;
    }
    return out;
  }

  Map<String, dynamic> _makeTrumpetEx(
    List<int> notes,
    String prompt,
    bool interactiveValves, {
    String keySignature = 'Bb',
  }) {
    return {
      'type': 'wind_brass_play',
      'instrument_id': MusicTheory.instrumentTrumpet,
      'prompt': prompt,
      'hint':
          'Staff shows Concert pitch; Valve diagram shows Written Bb Trumpet & piston combo (1, 2, 3) — match your lip buzz partial or blow into your mic!',
      'target_midis': notes,
      'key_signature': keySignature,
      'interactive_valves': interactiveValves,
      'prefer_flats': true,
      'timbre': 'trumpet',
    };
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) => [58, 60, 62, 63, 65];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) =>
      scaleId == 'major' ? 58 : 60;
}
