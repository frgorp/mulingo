import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../state/app_state.dart';
import 'instrument_module.dart';

/// Self-contained InstrumentModule plugin for Singing (Voice).
/// Enforces 3-tier notation policy: NOTATION_PITCH_BAR_ONLY — NEVER renders a StaffWidget,
/// always using VocalPitchLaneWidget (with rising/falling live voice pitch line & glowing dot)
/// and PitchMeterWidget with prominent target note & solfège labels.
class VoiceModule extends InstrumentModule {
  const VoiceModule();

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

  Map<String, dynamic> _personalRange() {
    try {
      return AppState.instance.getPersonalVocalRange();
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  @override
  int songbookShift(List<dynamic> rawNotes) => 0;

  @override
  int get popMelodyShift => 0;

  @override
  MidiRange get duetRange {
    final pr = _personalRange();
    if (pr['calibrated'] == true) {
      final lo = (pr['low'] as num?)?.toInt() ?? 60;
      final hi = (pr['high'] as num?)?.toInt() ?? 72;
      return MidiRange(math.min(lo, hi), math.max(lo, hi));
    }
    return const MidiRange(60, 72);
  }

  @override
  int adaptDuetMidi(int midi) {
    final rng = duetRange;
    var m = midi;
    while (m > rng.max && m - 12 >= rng.min) {
      m -= 12;
    }
    while (m < rng.min && m + 12 <= rng.max) {
      m += 12;
    }
    if (m < rng.min || m > rng.max) {
      final pc = MusicTheory.posMod(midi, 12);
      var best = m.clamp(rng.min, rng.max);
      var bestDist = 999;
      for (var cand = rng.min; cand <= rng.max; cand++) {
        if (MusicTheory.posMod(cand, 12) == pc) {
          final d = (cand - midi).abs();
          if (d < bestDist) {
            bestDist = d;
            best = cand;
          }
        }
      }
      return best;
    }
    return m;
  }

  @override
  MidiRange get sprintRange {
    final pr = _personalRange();
    if (pr['calibrated'] == true) {
      final lo = (pr['low'] as num?)?.toInt() ?? 60;
      final hi = (pr['high'] as num?)?.toInt() ?? 74;
      return MidiRange(math.min(lo, hi), math.max(lo, hi));
    }
    return const MidiRange(60, 74);
  }

  @override
  List<int> get studioDemoNotes {
    final pr = _personalRange();
    if (pr['calibrated'] == true) {
      final lo = (pr['low'] as num?)?.toInt() ?? 60;
      final hi = (pr['high'] as num?)?.toInt() ?? 72;
      final home = (pr['comfortable_home'] as num?)?.toInt() ?? lo;
      final root = MusicTheory.resolveVocalExerciseRoot(
        lo,
        hi,
        comfortableHome: home,
        requiredUpwardSpan: math.min(12, math.max(0, hi - lo)),
      );
      final notes = <int>[
        for (final m
            in MusicTheory.getScaleMidis(root, scaleId: 'major', includeDescending: false))
          if (m >= lo && m <= hi) m,
      ];
      if (notes.length < 5) {
        for (var m = lo; m <= hi && notes.length < 8; m++) {
          if (!MusicTheory.isBlackKey(m) && !notes.contains(m)) {
            notes.add(m);
          }
        }
        notes.sort();
      }
      if (notes.isNotEmpty) return notes;
      return [lo, hi];
    }
    return const [60, 62, 64, 65, 67, 69, 71, 72];
  }

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH & INTONATION ADVICE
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
    if (rms >= InstrumentModule.silenceRmsGate &&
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

  static int _largestConsonant(int maxSemi) {
    const ordered = <int>[12, 9, 8, 7, 5, 4, 3, 2, 1];
    for (final s in ordered) {
      if (s <= maxSemi) return s;
    }
    return 0;
  }

  @override
  List<Map<String, dynamic>> generateLessonExercises(
    String genId,
    int homeMidi, {
    int? lowMidi,
    int? highMidi,
  }) {
    String fn(int m) => MusicTheory.midiToFullName(m);
    String sol(int m, int tonic) => MusicTheory.midiToMovableSolfege(m, tonic);

    final bool bounded = lowMidi != null || highMidi != null;
    final int lo = bounded
        ? math.min(lowMidi ?? homeMidi, highMidi ?? (homeMidi + 14)).clamp(36, 96)
        : homeMidi;
    final int hi = bounded
        ? math.max(lowMidi ?? homeMidi, highMidi ?? (homeMidi + 14)).clamp(lo, 96)
        : (homeMidi + 14);
    final int fullSpan = math.max(0, hi - lo);

    int resolveRoot(int need) {
      if (!bounded) return homeMidi;
      return MusicTheory.resolveVocalExerciseRoot(
        lo,
        hi,
        comfortableHome: homeMidi,
        requiredUpwardSpan: math.min(need, fullSpan),
      );
    }

    int deg(int root, int semi) {
      final int avail = math.max(0, hi - root);
      return (root + math.min(semi, avail)).clamp(lo, hi).toInt();
    }

    switch (genId) {
      case 'sing_sirens':
        final root = resolveRoot(12);
        final avail = math.max(0, hi - root);
        final s1 = math.min(4, avail);
        final s2 = math.min(7, avail);
        final s3 = math.min(12, avail);
        final m0 = fn(root);
        final p1 = root + s1;
        final p2 = root + s2;
        final p3 = root + s3;
        final sirenTeach = <String, dynamic>{
          'title': 'Relaxed Breath & Smooth Vocal Sirens',
          'body':
              "Stand or sit tall, drop your shoulders, and take a calm belly breath! Hum 'Nnnn-oooo' like a gentle breeze — slide smoothly up to the peak and float back home without pushing your throat.",
          'midis': <int>[root, p1, p2, p1, root],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final p1Title = s1 == 4 ? 'Gentle 3rd Siren' : 'Gentle ${MusicTheory.intervalName(s1)} Siren';
        final p2Title = s2 == 7
            ? '5th Vocal Rollercoaster'
            : '${MusicTheory.intervalName(s2)} Vocal Rollercoaster';
        final p3Prompt = s3 >= 12
            ? 'Full Octave Siren! Sweep effortlessly from $m0 up to high ${fn(p3)} and back home!'
            : 'Wide ${MusicTheory.intervalName(s3)} Siren! Sweep effortlessly from $m0 up to ${fn(p3)} and back home!';
        final p3Hint = s3 >= 12
            ? "Don't get louder at the top — lighten your voice and let a smooth stream of air carry you over the octave!"
            : "Don't get louder at the top — lighten your voice and let a smooth stream of air carry you smoothly over the peak!";
        return [
          _makeMicGlideEx(
            root,
            p1,
            root,
            '$p1Title: Hum smoothly from $m0 up to ${fn(p1)} and glide back home!',
            "Keep your jaw loose and hum 'Mmmm-oooo' — follow the glowing curve through Start → Peak → Home!",
            teachCard: sirenTeach,
            tonicMidi: root,
          ),
          _makeMicGlideEx(
            root,
            p2,
            root,
            '$p2Title: Glide from $m0 up to ${fn(p2)} and float smoothly down!',
            'Stay light and airy as you climb to the peak — imagine your voice floating upward like a kite!',
            tonicMidi: root,
          ),
          _makeMicGlideEx(
            root,
            p3,
            root,
            p3Prompt,
            p3Hint,
            tonicMidi: root,
          ),
          _makeMicNoteEx(
            root,
            "Warm-Up Home Lock: Settle into a calm, steady $m0 ('Laaa')!",
            tonicMidi: root,
          ),
        ];
      case 'sing_warmup':
        final root = resolveRoot(5);
        final n0 = deg(root, 0);
        final n1 = deg(root, 2);
        final n2 = deg(root, 4);
        final n3 = deg(root, 5);
        final warmupTeach = <String, dynamic>{
          'title': 'Vowel Shaping & Steady Pitch Control',
          'body':
              'Keep your shoulders dropped and jaw relaxed as you shape clear, open vowels ("Laaa", "Ohhh", "Miii"). Aim a calm, steady stream of air right into the center of the green pitch bar!',
          'midis': <int>[n0, n1, n2, n3],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final w0 = _makeMicNoteEx(
          n0,
          "Tall posture & deep belly breath! Sing or hum ${fn(n0)} ('Laaa')",
          tonicMidi: root,
        );
        w0['teach_card'] = warmupTeach;
        return [
          w0,
          _makeMicNoteEx(
            n1,
            "Round your vowel warmly and sing ${fn(n1)} ('Ohhh')",
            tonicMidi: root,
          ),
          _makeMicNoteEx(
            n2,
            "Smile bright and sing ${fn(n2)} ('Miii')",
            tonicMidi: root,
          ),
          _makeMicNoteEx(
            n3,
            'Hold ${fn(n3)} smoothly until the green pitch bar fills!',
            tonicMidi: root,
          ),
        ];
      case 'sing_solfege':
        final root = resolveRoot(7);
        final n0 = deg(root, 0);
        final n2 = deg(root, 2);
        final n4 = deg(root, 4);
        final n5 = deg(root, 5);
        final n7 = deg(root, 7);
        final waveTop = sol(n7, root);
        return [
          _makeMicMelodyEx(
            [n0, n2, n4],
            'Climb the steps (${fn(n0)} – ${fn(n4)}): Sing ${sol(n0, root)} – ${sol(n2, root)} – ${sol(n4, root)}!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n4, n2, n0],
            'Slide back down (${fn(n4)} – ${fn(n0)}): Sing ${sol(n4, root)} – ${sol(n2, root)} – ${sol(n0, root)}!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n0, n2, n4, n5],
            'Go one step higher (${fn(n0)} – ${fn(n5)}): ${sol(n0, root)} – ${sol(n2, root)} – ${sol(n4, root)} – ${sol(n5, root)}!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n7, n5, n4, n0],
            'Gentle vocal wave (${fn(n7)} – ${fn(n0)}): $waveTop – ${sol(n5, root)} – ${sol(n4, root)} – ${sol(n0, root)}!',
            tonicMidi: root,
          ),
        ];
      case 'sing_intervals':
        final root = resolveRoot(12);
        final avail = math.max(0, hi - root);
        final i1 = _largestConsonant(math.min(4, avail));
        final i2 = _largestConsonant(math.min(7, avail));
        final stepMid = math.min(5, math.max(0, i2 - 1));
        final i4 = _largestConsonant(math.min(12, avail));
        final bigPrompt = i4 >= 12
            ? 'Big Octave Leap! Jump from low ${fn(root)} (Do) to high ${fn(root + 12)} (Do)!'
            : 'Big ${MusicTheory.intervalName(i4)} Leap! Jump from ${fn(root)} up to ${fn(root + i4)}!';
        return [
          _makeMicMelodyEx(
            [root, root + i1],
            'Sing a Happy ${MusicTheory.intervalName(i1)} jump (${fn(root)} → ${fn(root + i1)})!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [root, root + i2],
            'Sing a Hero ${MusicTheory.intervalName(i2)} jump (${fn(root)} → ${fn(root + i2)})!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [root, root + stepMid, root + i2],
            'Step & leap (${fn(root)} → ${fn(root + stepMid)} → ${fn(root + i2)}): ${sol(root, root)} → ${sol(root + stepMid, root)} → ${sol(root + i2, root)}!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [root, root + i4],
            bigPrompt,
            tonicMidi: root,
          ),
        ];
      case 'sing_melodies':
        final root = resolveRoot(7);
        final n0 = deg(root, 0);
        final n2 = deg(root, 2);
        final n4 = deg(root, 4);
        final n7 = deg(root, 7);
        final s0 = sol(n0, root);
        final s2 = sol(n2, root);
        final s4 = sol(n4, root);
        final s7 = sol(n7, root);
        return [
          _makeMicMelodyEx(
            [n0, n0, n7, n7],
            'Twinkle Twinkle opening (${fn(n0)} – ${fn(n7)}): $s0 – $s0 – $s7 – $s7!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n4, n2, n0, n2],
            'Mary Had a Little Lamb (${fn(n4)} – ${fn(n0)}): $s4 – $s2 – $s0 – $s2!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n0, n2, n4, n0],
            'Frère Jacques (${fn(n0)} – ${fn(n4)}): $s0 – $s2 – $s4 – $s0!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            [n0, n4, n7, n4],
            'Happy Songbird Arpeggio (${fn(n0)} – ${fn(n7)}): $s0 – $s4 – $s7 – $s4!',
            tonicMidi: root,
          ),
        ];
      case 'sing_agility_runs':
        final root = resolveRoot(12);
        final avail = math.max(0, hi - root);
        final n0 = deg(root, 0);
        final n2 = deg(root, 2);
        final n4 = deg(root, 4);
        final n5 = deg(root, 5);
        final n7 = deg(root, 7);
        final arpBounce = <int>[n0, n4, n7, n4, n0];
        final agilityTeach = <String, dynamic>{
          'title': 'Vocal Agility: Pentatonic Runs & Crisp Arpeggios',
          'body':
              'Great pop & R&B runs feel light, bouncy, and clean — never heavy! Keep your breath flowing steadily while tapping each note cleanly like stepping stones.',
          'midis': arpBounce,
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final ex0 = _makeMicMelodyEx(
          arpBounce,
          'Crisp Arpeggio Bounce (${fn(n0)} – ${fn(n7)}): Sing ${sol(n0, root)} – ${sol(n4, root)} – ${sol(n7, root)} – ${sol(n4, root)} – ${sol(n0, root)}!',
          holdPerNote: 0.44,
          hintText:
              "Keep each note clean and buoyant on 'La' — imagine bouncing lightly across stones!",
          tonicMidi: root,
        );
        ex0['teach_card'] = agilityTeach;

        final List<int> climbRun;
        final String climbPrompt;
        if (avail >= 9) {
          final n9 = root + 9;
          climbRun = [n0, n2, n4, n7, n9, n7];
          climbPrompt =
              'Pop Pentatonic Climb (${fn(n0)} → ${fn(n9)}): Flow smoothly up Do – Re – Mi – Sol – La – Sol!';
        } else {
          climbRun = [n0, n2, n4, n5, n7, n5];
          climbPrompt =
              'Pop Agility Climb (${fn(n0)} → ${fn(n7)}): Flow smoothly up ${sol(n0, root)} – ${sol(n2, root)} – ${sol(n4, root)} – ${sol(n5, root)} – ${sol(n7, root)} – ${sol(n5, root)}!';
        }

        final List<int> descRun;
        final String descPrompt;
        if (avail >= 9) {
          final n9 = root + 9;
          descRun = [n9, n7, n4, n2, n0];
          descPrompt =
              'Smooth Descending Riff (${fn(n9)} → ${fn(n0)}): Cascade down La – Sol – Mi – Re – Do!';
        } else {
          descRun = [n7, n5, n4, n2, n0];
          descPrompt =
              'Smooth Descending Riff (${fn(n7)} → ${fn(n0)}): Cascade down ${sol(n7, root)} – ${sol(n5, root)} – ${sol(n4, root)} – ${sol(n2, root)} – ${sol(n0, root)}!';
        }

        final List<int> cascadeRun;
        final String cascadePrompt;
        final String cascadeHint;
        if (avail >= 12) {
          final n9 = root + 9;
          final n12 = root + 12;
          cascadeRun = [n12, n9, n7, n9, n7, n4, n0];
          cascadePrompt =
              'Pop Octave Cascade (${fn(n12)} → ${fn(n0)}): Float lightly down High Do – La – Sol – La – Sol – Mi – Do!';
          cascadeHint =
              'Start light and airy on High Do, bounce cleanly through the La–Sol turn, and land warmly on home Do!';
        } else if (avail >= 9) {
          final n9 = root + 9;
          cascadeRun = [n9, n7, n5, n7, n5, n4, n0];
          cascadePrompt =
              'Pop Melodic Cascade (${fn(n9)} → ${fn(n0)}): Float lightly down La – Sol – Fa – Sol – Fa – Mi – Do!';
          cascadeHint =
              'Start light and airy on ${fn(n9)}, bounce cleanly through the turn, and land warmly on home ${fn(n0)}!';
        } else {
          cascadeRun = [n7, n5, n4, n5, n4, n2, n0];
          cascadePrompt =
              'Pop Melodic Cascade (${fn(n7)} → ${fn(n0)}): Float lightly down ${sol(n7, root)} – ${sol(n5, root)} – ${sol(n4, root)} – ${sol(n5, root)} – ${sol(n4, root)} – ${sol(n2, root)} – ${sol(n0, root)}!';
          cascadeHint =
              'Start light and airy on ${fn(n7)}, bounce cleanly through the middle turn, and land warmly on home ${fn(n0)}!';
        }

        return [
          ex0,
          _makeMicMelodyEx(
            climbRun,
            climbPrompt,
            holdPerNote: 0.42,
            hintText:
                'Connect all 6 notes in ONE smooth breath without squeezing your throat!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            descRun,
            descPrompt,
            holdPerNote: 0.42,
            hintText:
                "Keep your posture tall even as the pitch descends — don't drop your chin!",
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            cascadeRun,
            cascadePrompt,
            holdPerNote: 0.42,
            hintText: cascadeHint,
            tonicMidi: root,
          ),
        ];
      case 'sing_pop_hooks':
        final root = resolveRoot(12);
        final avail = math.max(0, hi - root);
        final n0 = deg(root, 0);
        final n2 = deg(root, 2);
        final n4 = deg(root, 4);
        final n5 = deg(root, 5);
        final n7 = deg(root, 7);

        final List<int> hook1;
        final List<int> hook2;
        final String hook2Prompt;
        final String hook2Hint;
        final List<int> hook3;
        final List<int> hook4;
        if (avail >= 12) {
          final n9 = root + 9;
          final n12 = root + 12;
          hook1 = [n4, n7, n9, n7, n4];
          hook2 = [n5, n7, n9, n12];
          hook2Prompt =
              'Pop Hook 2 (Pre-Chorus Build, ${fn(n5)} → ${fn(n12)}): Lift smoothly up Fa – Sol – La – High Do!';
          hook2Hint =
              'Take a full, quiet breath first and let the air carry the energy up to High Do!';
          hook3 = [n9, n7, n5, n4, n2];
          hook4 = [n7, n9, n7, n4, n2, n0];
        } else if (avail >= 9) {
          final n9 = root + 9;
          hook1 = [n4, n7, n9, n7, n4];
          hook2 = [n4, n5, n7, n9];
          hook2Prompt =
              'Pop Hook 2 (Pre-Chorus Build, ${fn(n4)} → ${fn(n9)}): Lift smoothly up Mi – Fa – Sol – La!';
          hook2Hint =
              'Take a full, quiet breath first and let the air carry the energy up to ${fn(n9)}!';
          hook3 = [n9, n7, n5, n4, n2];
          hook4 = [n7, n9, n7, n4, n2, n0];
        } else {
          hook1 = [n2, n4, n7, n4, n2];
          hook2 = [n0, n4, n5, n7];
          hook2Prompt =
              'Pop Hook 2 (Pre-Chorus Build, ${fn(n0)} → ${fn(n7)}): Lift smoothly up ${sol(n0, root)} – ${sol(n4, root)} – ${sol(n5, root)} – ${sol(n7, root)}!';
          hook2Hint =
              'Take a full, quiet breath first and let the air carry the energy up to ${fn(n7)}!';
          hook3 = [n7, n5, n4, n2, n0];
          hook4 = [n4, n7, n5, n4, n2, n0];
        }

        final popTeach = <String, dynamic>{
          'title': 'Pop Chorus Hooks: Breath & Bright Resonance',
          'body':
              'Modern pop hooks soar over the I – V – vi – IV progression! Take a silent catch-breath before each hook, smile slightly with your cheekbones for bright resonance, and land cleanly on the target bars.',
          'midis': hook1,
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final hook1Sol = hook1.map((m) => sol(m, root)).join(' – ');
        final p0 = _makeMicMelodyEx(
          hook1,
          'Pop Hook 1 (Over I – V, ${fn(hook1.first)} – ${fn(hook1[2])}): Sing the Starlight Chorus lift ($hook1Sol)!',
          holdPerNote: 0.48,
          hintText:
              'Bright forward resonance! Imagine your voice ringing out toward the back of the room!',
          tonicMidi: root,
        );
        p0['teach_card'] = popTeach;
        return [
          p0,
          _makeMicMelodyEx(
            hook2,
            hook2Prompt,
            holdPerNote: 0.48,
            hintText: hook2Hint,
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            hook3,
            'Pop Hook 3 (Expressive vi – IV, ${fn(hook3.first)} → ${fn(hook3.last)}): Sing this smooth heartfelt chorus line!',
            holdPerNote: 0.48,
            hintText:
                'Keep your tone warm and connected — smooth legato vowels make pop melodies shine!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            hook4,
            'Pop Chorus Finale (${fn(hook4.first)} → ${fn(n0)}): Sing the anthem hook and land right on home ${fn(n0)}!',
            holdPerNote: 0.46,
            hintText:
                'Support the final note with steady breath so it stays centered in the green zone!',
            tonicMidi: root,
          ),
        ];
      case 'sing_rhythm_phrasing':
        final root = resolveRoot(7);
        final n0 = deg(root, 0);
        final n2 = deg(root, 2);
        final n4 = deg(root, 4);
        final n7 = deg(root, 7);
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
            'tonic_midi': root,
            'timbre': 'voice',
          },
          _makeMicMelodyEx(
            [n0, n4, n4, n7],
            'Vocal Phrase 1 (${fn(n0)} – ${fn(n7)}): Sing a punchy on-the-beat pop hook (${sol(n0, root)} – ${sol(n4, root)} – ${sol(n4, root)} – ${sol(n7, root)})!',
            holdPerNote: 0.45,
            hintText:
                'Start each note cleanly right with your breath — crisp entrances lock you into the groove!',
            tonicMidi: root,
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
            'tonic_midi': root,
            'timbre': 'voice',
          },
          _makeMicMelodyEx(
            [n7, n7, n4, n2, n0],
            'Vocal Phrase 2 (${fn(n7)} → ${fn(n0)}): Sing the groovy chorus turnaround home (${sol(n7, root)} – ${sol(n7, root)} – ${sol(n4, root)} – ${sol(n2, root)} – ${sol(n0, root)})!',
            holdPerNote: 0.45,
            hintText:
                'Keep your breath buoyant and land warmly on the final home note!',
            tonicMidi: root,
          ),
        ];
      case 'sing_register_bridge':
        final root = resolveRoot(12);
        final avail = math.max(0, hi - root);
        final int bLo;
        final int bHi;
        if (bounded) {
          final cls = MusicTheory.classifyVocalRange(
            lo,
            math.max(hi, lo + 5),
            comfortableHome: homeMidi,
          );
          bLo = (cls['bridge_low'] as int).clamp(lo, hi);
          bHi = (cls['bridge_high'] as int).clamp(bLo, hi);
        } else {
          bLo = root + 2;
          bHi = root + 9;
        }
        final topSemi = _largestConsonant(math.min(12, avail));
        final topMidi = (root + topSemi).clamp(lo, hi);
        var extStart = bounded ? math.min(root + 2, bLo).clamp(lo, hi) : (root + 2);
        var extPeak = bounded ? math.min(root + 14, hi).clamp(extStart, hi) : (root + 14);
        if (bounded && extPeak <= extStart && hi > lo) {
          extStart = lo;
          extPeak = hi;
        }
        final m0 = fn(root);
        final bridgeTeach = <String, dynamic>{
          'title': 'Smooth Chest-to-Head Voice Bridge (Passaggio)',
          'body':
              "Every singer has a natural bridge between warm low Chest Voice and bright floating Head Voice! Instead of pushing louder as you climb, round your lips into a soft 'Oooo' and let your voice thin out smoothly like silk.",
          'midis': bounded
              ? <int>[root, bLo, bHi, bLo, root]
              : <int>[root, root + 7, root + 12, root + 7, root],
          'key_signature': 'C',
          'time_signature': '',
          'rhythm_symbol': '',
          'timbre': 'voice',
        };
        final bridgeGlidePrompt = topSemi >= 12
            ? 'Chest-to-Head Octave Bridge: Glide seamlessly from warm $m0 into floating ${fn(topMidi)} and back!'
            : 'Chest-to-Head ${MusicTheory.intervalName(topSemi)} Bridge: Glide seamlessly from warm $m0 into floating ${fn(topMidi)} and back!';
        final List<int> bridgeLeaps;
        final String bridgeLeapsPrompt;
        final String bridgeLeapsHint;
        if (avail >= 12) {
          bridgeLeaps = [root, root + 7, root + 12, root + 7, root];
          bridgeLeapsPrompt =
              'Bridge Leaps ($m0 – ${fn(root + 7)} – ${fn(root + 12)}): Sing Do – Sol – High Do – Sol – Do with a relaxed throat!';
          bridgeLeapsHint =
              'Lift your soft palate (like the start of a tiny yawn) before jumping up to High Do!';
        } else {
          final midLeap = deg(root, 4);
          bridgeLeaps = [root, midLeap, topMidi, midLeap, root];
          bridgeLeapsPrompt =
              'Bridge Leaps ($m0 – ${fn(midLeap)} – ${fn(topMidi)}): Sing smoothly across your register bridge with a relaxed throat!';
          bridgeLeapsHint =
              'Lift your soft palate (like the start of a tiny yawn) before jumping up to ${fn(topMidi)}!';
        }
        return [
          _makeMicGlideEx(
            bLo,
            bHi,
            bLo,
            "Middle Bridge Glide: Float gently on 'Oooo' from ${fn(bLo)} up to ${fn(bHi)} and back!",
            "Relax your tongue & jaw — soften slightly in the middle so there's zero vocal crack!",
            teachCard: bridgeTeach,
            tonicMidi: root,
          ),
          _makeMicGlideEx(
            root,
            topMidi,
            root,
            bridgeGlidePrompt,
            'Imagine humming through a straw — steady gentle airflow bridges chest and head voice effortlessly!',
            tonicMidi: root,
          ),
          _makeMicMelodyEx(
            bridgeLeaps,
            bridgeLeapsPrompt,
            holdPerNote: 0.48,
            hintText: bridgeLeapsHint,
            tonicMidi: root,
          ),
          _makeMicGlideEx(
            extStart,
            extPeak,
            extStart,
            'Extended Head-Voice Float: Siren lightly from ${fn(extStart)} up to soaring ${fn(extPeak)} and back down!',
            'Keep the top note light, effortless, and floating — zero neck tension!',
            tonicMidi: root,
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

  Map<String, dynamic> _makeMicNoteEx(
    int targetMidi,
    String prompt, {
    int? tonicMidi,
  }) {
    final ex = <String, dynamic>{
      'type': 'mic_pitch_match',
      'prompt': prompt,
      'hint':
          'Tap Listen Again, take a relaxed belly breath, then sing or hum smoothly into your mic! Watch the green zone on the Pitch Meter.',
      'target_midi': targetMidi,
      'hold_seconds': 0.72,
      'timbre': 'voice',
    };
    if (tonicMidi != null) ex['tonic_midi'] = tonicMidi;
    return ex;
  }

  Map<String, dynamic> _makeMicMelodyEx(
    List<int> midis,
    String prompt, {
    double holdPerNote = 0.55,
    String hintText =
        'Listen to the melody first, then sing each glowing pitch bar in order!',
    int? tonicMidi,
  }) {
    final ex = <String, dynamic>{
      'type': 'mic_melody_sing',
      'prompt': prompt,
      'hint': hintText,
      'target_midis': midis,
      'hold_per_note': holdPerNote,
      'timbre': 'voice',
    };
    if (tonicMidi != null) ex['tonic_midi'] = tonicMidi;
    return ex;
  }

  Map<String, dynamic> _makeMicGlideEx(
    int startMidi,
    int peakMidi,
    int endMidi,
    String prompt,
    String hintText, {
    Map<String, dynamic> teachCard = const {},
    int? tonicMidi,
  }) {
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
    if (tonicMidi != null) ex['tonic_midi'] = tonicMidi;
    return ex;
  }
}
