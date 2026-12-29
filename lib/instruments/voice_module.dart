import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule plugin for Singing (Voice).
/// Enforces 3-tier notation policy: NOTATION_PITCH_BAR_ONLY — NEVER renders a StaffWidget,
/// always using VocalPitchLaneWidget (with rising/falling live voice pitch line & glowing dot)
/// and PitchMeterWidget with prominent target note & solfège labels.
class VoiceModule extends InstrumentModule {
  const VoiceModule();

  /// Port of `AcousticCoach.SILENCE_RMS_GATE`.
  static const double silenceRmsGate = 0.015;

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  @override
  String get id => MusicTheory.instrumentVoice;

  @override
  String get displayName => 'Singing';

  @override
  String get tagline => 'Karaoke pitch coach, warm-ups & YouTube sing-along';

  @override
  Color get color => UITheme.rose;

  @override
  Color get accentColor => UITheme.roseShadow;

  @override
  String get timbre => 'voice';

  @override
  String get category => 'voice';

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  @override
  String get notationMode => MusicTheory.notationPitchBarOnly;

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
  MidiRange get duetRange => const MidiRange(60, 72);

  @override
  MidiRange get sprintRange => const MidiRange(60, 74);

  @override
  List<int> get studioDemoNotes => const [60, 62, 64, 65, 67, 69, 71, 72];

  // ===========================================================================
  // 4. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
  // ===========================================================================

  @override
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    // Warm sustained singing tone with gentle vibrato for easy pitch matching
    final phase = (voice['phase'] as num).toDouble();
    final freq = (voice['freq'] as num).toDouble();
    final attack = math.min(1.0, age / 0.06);
    var release = 1.0;
    if (age > dur - 0.12) {
      release = math.max(0.0, (dur - age) / 0.12);
    }
    final env = attack * release;
    var vib = 1.0;
    if (age > 0.18) {
      vib += 0.0035 * math.sin(InstrumentModule.tau * 5.2 * (age - 0.18));
    }
    final s = math.sin(phase) * 0.74 +
        math.sin(phase * 2.0) * 0.20 +
        math.sin(phase * 3.0) * 0.06;
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * vib * dt,
        InstrumentModule.tau * 12.0);
    return s * env * 0.90;
  }

  // ===========================================================================
  // 5. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  @override
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 1.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    final harmonicBrightness =
        (ctx['harmonic_brightness'] as num? ?? 0.4).toDouble();
    final pitchStdCents = (ctx['pitch_std_cents'] as num? ?? 0.0).toDouble();

    if (clipRatio >= 0.015 || (rms >= 0.30 && harmonicBrightness >= 1.5)) {
      return InstrumentModule.makeCoachResult(
        'pushing_voice',
        'warn',
        'EASY BREATH',
        'Singing a bit loudly/strained — relax your throat and let the voice float!',
        UITheme.red,
      );
    }
    if (rms >= silenceRmsGate &&
        rms < 0.055 &&
        (noiseRatio >= 2.1 || aperiodicity >= 0.18)) {
      return InstrumentModule.makeCoachResult(
        'breathy_voice',
        'hint',
        'DEEPER BREATH',
        'A bit breathy — take a deeper belly breath for a clear, steady tone!',
        UITheme.blue,
      );
    }
    if (pitchStdCents > 20.0) {
      return InstrumentModule.makeCoachResult(
        'shaky_pitch',
        'hint',
        'STEADY TONE',
        'Hold the center of the note smoothly!',
        UITheme.orange,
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
        'tip': 'Lovely clear pitch! Hold it steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline':
            'Slightly HIGH / Sharp (${InstrumentModule.signedCents(centsErr)}c)',
        'tip': 'Relax your throat and aim slightly lower into the green zone.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline':
          'Slightly LOW / Flat (${InstrumentModule.signedCents(centsErr)}c)',
      'tip': 'Take a nice breath, lift your eyebrows, and aim a touch higher!',
    };
  }

  // ===========================================================================
  // 6. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  @override
  String getBasicsLessonTitle() => 'Find Your Singing Voice';

  @override
  Map<String, dynamic> getSpotlightUnit() {
    return {
      'id': 'unit_singing',
      'title': 'Singing Studio: Voice, Pitch Meter & Melodies',
      'subtitle':
          'Sing into your mic, ride the glowing pitch lane & sirens, and tune every phrase!',
      'color': const Color(0xFF6D5B8F),
      'song_milestone': <String, dynamic>{
        'mode': 'karaoke',
        'song_id': 'twinkle',
        'title': 'Karaoke Milestone: Twinkle Starlight',
      },
      'lessons': <Map<String, dynamic>>[
        {
          'id': 'sing_sirens',
          'title': 'Vocal Sirens & Smooth Pitch Glides',
          'subtitle':
              'Warm up your breath and glide smoothly up and back down glowing siren curves!',
          'xp': 35,
          'gems': 15,
          'icon': 'GLD',
          'generator': 'sing_sirens',
        },
        {
          'id': 'sing_warmup',
          'title': 'Steady Note Warm-Up',
          'subtitle':
              'Hold clear, steady pitches inside the green pitch-meter zone.',
          'xp': 35,
          'gems': 15,
          'icon': 'LA',
          'generator': 'sing_warmup',
        },
        {
          'id': 'sing_solfege',
          'title': 'Do – Re – Mi Steps',
          'subtitle': 'Sing stepping patterns up and down the pitch lane!',
          'xp': 40,
          'gems': 18,
          'icon': 'DO',
          'generator': 'sing_solfege',
        },
        {
          'id': 'sing_intervals',
          'title': 'Vocal Jumps & Leaps',
          'subtitle': 'Hit 3rds, 5ths, and octaves with your voice!',
          'xp': 45,
          'gems': 20,
          'icon': 'JMP',
          'generator': 'sing_intervals',
        },
        {
          'id': 'sing_melodies',
          'title': 'Mini Song Sing-Along',
          'subtitle': 'Sing playful mini-melodies note by note!',
          'xp': 50,
          'gems': 25,
          'icon': 'SNG',
          'generator': 'sing_melodies',
        },
      ],
    };
  }

  @override
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      'songbird': {
        'title': 'Super Songbird',
        'desc': 'Complete a Singing lesson with pitch tracking.',
        'color': const Color(0xFFB85D7A),
        'icon': 'VOX',
      },
      'vocal_glide_pro': {
        'title': 'Siren Glider',
        'desc':
            'Master smooth Vocal Sirens or Chest-to-Head Register Bridges!',
        'color': const Color(0xFF9B5DE5),
        'icon': 'GLD',
      },
    };
  }

  @override
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    final badges = <String>[];
    if (sessionId.startsWith('sing_')) {
      badges.add('songbird');
    }
    if (sessionId == 'sing_sirens' || sessionId == 'sing_register_bridge') {
      badges.add('vocal_glide_pro');
    }
    return badges;
  }

  @override
  List<String> getSupportedGenerators() => const <String>[
        'sing_warmup',
        'sing_solfege',
        'sing_intervals',
        'sing_melodies',
        'sing_sirens',
        'sing_agility_runs',
        'sing_pop_hooks',
        'sing_rhythm_phrasing',
        'sing_register_bridge',
      ];

  @override
  List<Map<String, dynamic>> generateLessonExercises(
      String genId, int homeMidi) {
    String fn(int m) => MusicTheory.midiToFullName(m);
    switch (genId) {
      case 'sing_sirens':
        final m0 = fn(homeMidi);
        final m4 = fn(homeMidi + 4);
        final m7 = fn(homeMidi + 7);
        final m12 = fn(homeMidi + 12);
        final sirenTeach = <String, dynamic>{
          'title': 'Relaxed Breath & Smooth Vocal Sirens',
          'body':
              "Stand or sit tall, drop your shoulders, and take a calm belly breath! Hum 'Nnnn-oooo' like a gentle breeze — slide smoothly up to the peak and float back home without pushing your throat.",
          'midis': <int>[
            homeMidi,
            homeMidi + 4,
            homeMidi + 7,
            homeMidi + 4,
            homeMidi
          ],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        return [
          _makeMicGlideEx(
            homeMidi,
            homeMidi + 4,
            homeMidi,
            'Gentle 3rd Siren: Hum smoothly from $m0 up to $m4 and glide back home!',
            "Keep your jaw loose and hum 'Mmmm-oooo' — follow the glowing curve through Start → Peak → Home!",
            sirenTeach,
          ),
          _makeMicGlideEx(
            homeMidi,
            homeMidi + 7,
            homeMidi,
            '5th Vocal Rollercoaster: Glide from $m0 up to $m7 and float smoothly down!',
            'Stay light and airy as you climb to the peak — imagine your voice floating upward like a kite!',
          ),
          _makeMicGlideEx(
            homeMidi,
            homeMidi + 12,
            homeMidi,
            'Full Octave Siren! Sweep effortlessly from $m0 up to high $m12 and back home!',
            "Don't get louder at the top — lighten your voice and let a smooth stream of air carry you over the octave!",
          ),
          _makeMicNoteEx(
            homeMidi,
            "Warm-Up Home Lock: Settle into a calm, steady $m0 ('Laaa')!",
          ),
        ];
      case 'sing_warmup':
        return [
          _makeMicNoteEx(
              homeMidi, "Deep breath! Sing and hold ${fn(homeMidi)} ('Laaa')"),
          _makeMicNoteEx(homeMidi + 2,
              "Step gently up and hold ${fn(homeMidi + 2)} ('Laaa')"),
          _makeMicNoteEx(homeMidi + 4,
              "Smile bright and hold ${fn(homeMidi + 4)} ('Miii')"),
          _makeMicNoteEx(homeMidi + 5,
              'Hold ${fn(homeMidi + 5)} steady until the star ring fills!'),
        ];
      case 'sing_solfege':
        return [
          _makeMicMelodyEx([homeMidi, homeMidi + 2, homeMidi + 4],
              'Climb the steps: Sing Do – Re – Mi!'),
          _makeMicMelodyEx([homeMidi + 4, homeMidi + 2, homeMidi],
              'Slide back down: Sing Mi – Re – Do!'),
          _makeMicMelodyEx(
              [homeMidi, homeMidi + 2, homeMidi + 4, homeMidi + 5],
              'Go one step higher: Do – Re – Mi – Fa!'),
          _makeMicMelodyEx(
              [homeMidi + 7, homeMidi + 5, homeMidi + 4, homeMidi],
              'Gentle vocal wave: Sol – Fa – Mi – Do!'),
        ];
      case 'sing_intervals':
        return [
          _makeMicMelodyEx([homeMidi, homeMidi + 4],
              'Sing a Happy Major 3rd jump (Do -> Mi)!'),
          _makeMicMelodyEx([homeMidi, homeMidi + 7],
              'Sing a Hero Perfect 5th jump (Do -> Sol)!'),
          _makeMicMelodyEx([homeMidi, homeMidi + 5, homeMidi + 7],
              'Step & leap: Do -> Fa -> Sol!'),
          _makeMicMelodyEx([homeMidi, homeMidi + 12],
              'Big Octave Leap! Jump from low Do to high Do!'),
        ];
      case 'sing_melodies':
        return [
          _makeMicMelodyEx([homeMidi, homeMidi, homeMidi + 7, homeMidi + 7],
              'Twinkle Twinkle opening: Do – Do – Sol – Sol!'),
          _makeMicMelodyEx(
              [homeMidi + 4, homeMidi + 2, homeMidi, homeMidi + 2],
              'Mary Had a Little Lamb: Mi – Re – Do – Re!'),
          _makeMicMelodyEx([homeMidi, homeMidi + 2, homeMidi + 4, homeMidi],
              'Frère Jacques: Do – Re – Mi – Do!'),
          _makeMicMelodyEx([homeMidi, homeMidi + 4, homeMidi + 7, homeMidi + 4],
              'Happy Songbird Arpeggio: Do – Mi – Sol – Mi!'),
        ];
      case 'sing_agility_runs':
        final agilityTeach = <String, dynamic>{
          'title': 'Vocal Agility: Pentatonic Runs & Crisp Arpeggios',
          'body':
              'Great pop & R&B runs feel light, bouncy, and clean — never heavy! Keep your breath flowing steadily while tapping each note cleanly like stepping stones.',
          'midis': <int>[
            homeMidi,
            homeMidi + 4,
            homeMidi + 7,
            homeMidi + 4,
            homeMidi
          ],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final ex0 = _makeMicMelodyEx(
          [homeMidi, homeMidi + 4, homeMidi + 7, homeMidi + 4, homeMidi],
          'Crisp Arpeggio Bounce: Sing Do – Mi – Sol – Mi – Do!',
          0.44,
          "Keep each note clean and buoyant on 'La' — imagine bouncing lightly across stones!",
        );
        ex0['teach_card'] = agilityTeach;
        return [
          ex0,
          _makeMicMelodyEx(
            [
              homeMidi,
              homeMidi + 2,
              homeMidi + 4,
              homeMidi + 7,
              homeMidi + 9,
              homeMidi + 7
            ],
            'Pop Pentatonic Climb: Flow smoothly up Do – Re – Mi – Sol – La – Sol!',
            0.42,
            'Connect all 6 pentatonic notes in ONE smooth breath without squeezing your throat!',
          ),
          _makeMicMelodyEx(
            [homeMidi + 9, homeMidi + 7, homeMidi + 4, homeMidi + 2, homeMidi],
            'Smooth Descending Riff: Cascade down La – Sol – Mi – Re – Do!',
            0.42,
            "Keep your posture tall even as the pitch descends — don't drop your chin!",
          ),
          _makeMicMelodyEx(
            [
              homeMidi,
              homeMidi + 4,
              homeMidi + 7,
              homeMidi + 12,
              homeMidi + 7,
              homeMidi + 4,
              homeMidi
            ],
            'Star Octave Arpeggio: Do – Mi – Sol – High Do – Sol – Mi – Do!',
            0.42,
            'Lighten up right before High Do so the top note rings bright and effortless!',
          ),
        ];
      case 'sing_pop_hooks':
        final popTeach = <String, dynamic>{
          'title': 'Pop Chorus Hooks: Breath & Bright Resonance',
          'body':
              'Modern pop hooks soar over the I – V – vi – IV progression! Take a silent catch-breath before each hook, smile slightly with your cheekbones for bright resonance, and land cleanly on the target bars.',
          'midis': <int>[
            homeMidi + 4,
            homeMidi + 7,
            homeMidi + 9,
            homeMidi + 7,
            homeMidi + 4
          ],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final p0 = _makeMicMelodyEx(
          [homeMidi + 4, homeMidi + 7, homeMidi + 9, homeMidi + 7, homeMidi + 4],
          'Pop Hook 1 (Over I – V): Sing the Starlight Chorus lift (Mi – Sol – La – Sol – Mi)!',
          0.48,
          'Bright forward resonance! Imagine your voice ringing out toward the back of the room!',
        );
        p0['teach_card'] = popTeach;
        return [
          p0,
          _makeMicMelodyEx(
            [homeMidi + 5, homeMidi + 7, homeMidi + 9, homeMidi + 12],
            'Pop Hook 2 (Pre-Chorus Build): Lift smoothly up Fa – Sol – La – High Do!',
            0.48,
            'Take a full, quiet breath first and let the air carry the energy up to High Do!',
          ),
          _makeMicMelodyEx(
            [
              homeMidi + 9,
              homeMidi + 7,
              homeMidi + 5,
              homeMidi + 4,
              homeMidi + 2
            ],
            'Pop Hook 3 (Expressive vi – IV): Sing this smooth heartfelt chorus line!',
            0.48,
            'Keep your tone warm and connected — smooth legato vowels make pop melodies shine!',
          ),
          _makeMicMelodyEx(
            [
              homeMidi + 7,
              homeMidi + 9,
              homeMidi + 7,
              homeMidi + 4,
              homeMidi + 2,
              homeMidi
            ],
            'Pop Chorus Finale: Sing the anthem hook and land right on home Do!',
            0.46,
            'Support the final note with steady breath so it stays centered in the green zone!',
          ),
        ];
      case 'sing_rhythm_phrasing':
        return [
          {
            'type': 'rhythm_tap',
            'prompt':
                'Vocal Groove 1: Feel the Pop Backbeat — tap steady beats 1, 2, 3, 4!',
            'hint':
                'Nod your head gently with the click and lock right onto every glowing beat!',
            'bpm': 92,
            'beats': <double>[0.0, 1.0, 2.0, 3.0],
            'total_beats': 4.0,
            'timbre': 'voice',
          },
          _makeMicMelodyEx(
            [homeMidi, homeMidi + 4, homeMidi + 4, homeMidi + 7],
            'Vocal Phrase 1: Sing a punchy on-the-beat pop hook (Do – Mi – Mi – Sol)!',
            0.45,
            'Start each note cleanly right with your breath — crisp entrances lock you into the groove!',
          ),
          {
            'type': 'rhythm_tap',
            'prompt':
                'Vocal Groove 2: Syncopated Pop Chorus Bounce (1 – 2 & – 3 – 4)!',
            'hint':
                'Feel the quick upbeat lift right after beat 2 — just like a real pop chorus!',
            'bpm': 90,
            'beats': <double>[0.0, 1.0, 1.5, 2.0, 3.0],
            'total_beats': 4.0,
            'timbre': 'voice',
          },
          _makeMicMelodyEx(
            [homeMidi + 7, homeMidi + 7, homeMidi + 4, homeMidi + 2, homeMidi],
            'Vocal Phrase 2: Sing the groovy chorus turnaround home (Sol – Sol – Mi – Re – Do)!',
            0.45,
            'Keep your breath buoyant and land warmly on the final home note!',
          ),
        ];
      case 'sing_register_bridge':
        final m0 = fn(homeMidi);
        final m2 = fn(homeMidi + 2);
        final m9 = fn(homeMidi + 9);
        final m12 = fn(homeMidi + 12);
        final m14 = fn(homeMidi + 14);
        final bridgeTeach = <String, dynamic>{
          'title': 'Smooth Chest-to-Head Voice Bridge (Passaggio)',
          'body':
              "Every singer has a natural bridge between warm low Chest Voice and bright floating Head Voice! Instead of pushing louder as you climb, round your lips into a soft 'Oooo' and let your voice thin out smoothly like silk.",
          'midis': <int>[
            homeMidi,
            homeMidi + 7,
            homeMidi + 12,
            homeMidi + 7,
            homeMidi
          ],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        return [
          _makeMicGlideEx(
            homeMidi + 2,
            homeMidi + 9,
            homeMidi + 2,
            "Middle Bridge Glide: Float gently on 'Oooo' from $m2 up to $m9 and back!",
            "Relax your tongue & jaw — soften slightly in the middle so there's zero vocal crack!",
            bridgeTeach,
          ),
          _makeMicGlideEx(
            homeMidi,
            homeMidi + 12,
            homeMidi,
            'Chest-to-Head Octave Bridge: Glide seamlessly from warm $m0 into floating $m12 and back!',
            'Imagine humming through a straw — steady gentle airflow bridges chest and head voice effortlessly!',
          ),
          _makeMicMelodyEx(
            [homeMidi, homeMidi + 7, homeMidi + 12, homeMidi + 7, homeMidi],
            'Bridge Leaps: Sing Do – Sol – High Do – Sol – Do with a relaxed throat!',
            0.48,
            'Lift your soft palate (like the start of a tiny yawn) before jumping up to High Do!',
          ),
          _makeMicGlideEx(
            homeMidi + 2,
            homeMidi + 14,
            homeMidi + 2,
            'Extended Head-Voice Float: Siren lightly from $m2 up to soaring $m14 and back down!',
            'Keep the top note light, effortless, and floating — zero neck tension!',
          ),
        ];
      default:
        return <Map<String, dynamic>>[];
    }
  }

  @override
  List<int> getBasicsNotesPool(int homeMidi) =>
      [homeMidi, homeMidi + 2, homeMidi + 4, homeMidi + 5, homeMidi + 7];

  @override
  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) => 60;

  Map<String, dynamic> _makeMicNoteEx(int targetMidi, String prompt) {
    return {
      'type': 'mic_pitch_match',
      'prompt': prompt,
      'hint':
          'Tap Listen Again, then sing or play into your mic! Watch the green zone on the Pitch Meter.',
      'target_midi': targetMidi,
      'hold_seconds': 0.72,
      'timbre': 'voice',
    };
  }

  Map<String, dynamic> _makeMicMelodyEx(
    List<int> midis,
    String prompt, [
    double holdPerNote = 0.55,
    String hintText =
        'Listen to the melody first, then sing each glowing pitch bar in order!',
  ]) {
    return {
      'type': 'mic_melody_sing',
      'prompt': prompt,
      'hint': hintText,
      'target_midis': midis,
      'hold_per_note': holdPerNote,
      'timbre': 'voice',
    };
  }

  Map<String, dynamic> _makeMicGlideEx(
    int startMidi,
    int peakMidi,
    int endMidi,
    String prompt,
    String hintText, [
    Map<String, dynamic> teachCard = const {},
  ]) {
    final ex = <String, dynamic>{
      'type': 'mic_vocal_glide',
      'prompt': prompt,
      'hint': hintText,
      'start_midi': startMidi,
      'peak_midi': peakMidi,
      'end_midi': endMidi,
      'timbre': 'voice',
    };
    if (teachCard.isNotEmpty) {
      ex['teach_card'] = teachCard;
    }
    return ex;
  }
}
