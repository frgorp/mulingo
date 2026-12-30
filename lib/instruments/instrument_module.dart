import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// Inclusive MIDI range `[min, max]`.
class MidiRange {
  final int min;
  final int max;
  const MidiRange(this.min, this.max);

  /// Coordinate aliases for [min] / [max].
  int get x => min;
  int get y => max;

  int get span => max - min;
  bool contains(int midi) => midi >= min && midi <= max;

  @override
  bool operator ==(Object other) =>
      other is MidiRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => 'MidiRange($min, $max)';
}

/// Base plugin contract for every Mulingo instrument module.
///
/// Pure Dart data layer (only depends on `dart:ui` [Color]) so that curriculum,
/// exercise generation, songbook/duet adaptation, badges and intonation tips stay
/// fully unit-testable without any widget tree. UI stage builders live in the
/// widget layer and query this contract.
///
/// To add a brand-new instrument (e.g. Saxophone, Erhu, Banjo, Harp):
///   1. Create `lib/instruments/<id>_module.dart` extending [InstrumentModule].
///   2. Override metadata & any curriculum/badge/coaching hooks you want.
///   3. Register it in `InstrumentRegistry` (one line) or at runtime via
///      `InstrumentRegistry.registerModule(MyModule())`.
class InstrumentModule {
  const InstrumentModule();

  // ===========================================================================
  // 1. IDENTITY & METADATA
  // ===========================================================================

  String get id => 'custom';

  String get displayName => 'Instrument';

  String get tagline => 'Play melodies, scales & sight-reading';

  Color get color => UITheme.blue;

  Color get accentColor => UITheme.blueShadow;

  String get timbre => id;

  /// "chord" | "bowed" | "wind" | "brass" | "voice" | "melody" | "synth"
  String get category => 'melody';

  /// Scalable grouping family ID for the Instrument Catalog & Manage Settings
  /// (e.g., `'voice'`, `'keys'`, `'strings'`, `'winds'`, `'fun'`, or any custom family).
  String get familyId {
    switch (category.toLowerCase()) {
      case 'voice':
        return 'voice';
      case 'keys':
      case 'keyboard':
        return 'keys';
      case 'chord':
        return id == MusicTheory.instrumentPiano ? 'keys' : 'strings';
      case 'bowed':
      case 'strings':
        return 'strings';
      case 'wind':
      case 'brass':
      case 'winds':
        return 'winds';
      case 'synth':
      case 'fun':
        return 'fun';
      default:
        final clean = category.trim().toLowerCase();
        return clean.isEmpty ? 'other' : clean;
    }
  }

  /// Human-readable family label shown in scalable Instrument Catalog filter tabs.
  String get familyLabel {
    switch (familyId) {
      case 'voice':
        return 'Voice';
      case 'keys':
        return 'Keys';
      case 'strings':
        return 'Strings';
      case 'winds':
        return 'Winds & Brass';
      case 'fun':
        return 'Fun & Synth';
      default:
        final s = familyId.replaceAll('_', ' ').trim();
        if (s.isEmpty) return 'Other';
        return s[0].toUpperCase() + s.substring(1);
    }
  }

  Map<String, dynamic> get metadata => {
        'id': id,
        'name': displayName,
        'tagline': tagline,
        'color': color,
        'accent': accentColor,
        'timbre': timbre,
        'category': category,
        'family': familyId,
        'family_label': familyLabel,
        'notation_mode': notationMode,
        'default_clef': defaultClef,
      };

  /// Alias of [metadata].
  Map<String, dynamic> getMetadata() => metadata;

  // ===========================================================================
  // 2. 3-TIER NOTATION POLICY & CAPABILITIES
  // ===========================================================================

  /// Must return one of:
  ///   [MusicTheory.notationStaffOnly]         (Piano, Guitar, Ukulele, Winds, Brass)
  ///   [MusicTheory.notationStaffAndThinPitch] (Violin, Cello)
  ///   [MusicTheory.notationPitchBarOnly]      (Singing / Voice ONLY)
  String get notationMode => MusicTheory.notationStaffOnly;

  /// "treble" | "bass" | "grand"
  String get defaultClef => 'treble';

  bool get supportsGrandStaff => false;

  bool get supportsTwoHand => false;

  bool get isChordInstrument => false;

  bool get usesMicByDefault => false;

  bool get supportsCapo => false;

  /// Semitone offset applied when displaying sounding pitches on the staff
  /// (e.g., `+12` on Guitar for standard 8vb Treble clef notation).
  int get writtenStaffMidiOffset => 0;

  /// Whether note names & accidentals prefer flat spellings (`Bb`, `Eb`) by
  /// default (e.g., `true` on Bb Trumpet).
  bool get preferFlats => false;

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  /// Octave shift (usually -12, 0, or +12) for Songbook melodies.
  /// [rawNotes] may hold raw MIDI ints and/or Songbook note-event maps
  /// (`{'midi': int, 'is_rest': bool, ...}`); use [pitchedMidis] to normalize.
  int songbookShift(List<dynamic> rawNotes) => 0;

  /// Extracts non-rest MIDI pitches (>= 0) from raw ints / note-event maps.
  static List<int> pitchedMidis(List<dynamic> rawNotes) {
    final out = <int>[];
    for (final rawN in rawNotes) {
      if (rawN is Map) {
        if (rawN['is_rest'] == true) continue;
        final m = rawN['midi'];
        if (m is num && m.toInt() >= 0) out.add(m.toInt());
      } else if (rawN is num) {
        if (rawN.toInt() >= 0) out.add(rawN.toInt());
      }
    }
    return out;
  }

  /// Semitone shift applied to Pop Song Workshop melodies.
  int get popMelodyShift => 0;

  /// Comfortable MIDI range for Duet Mode part adaptation.
  MidiRange get duetRange => const MidiRange(55, 76);

  int adaptDuetMidi(int midi) {
    final rng = duetRange;
    var m = midi;
    while (m > rng.max) {
      m -= 12;
    }
    while (m < rng.min) {
      m += 12;
    }
    return m;
  }

  /// Default range for the 60-Second Sight-Reading Sprint & Weak-Notes Trainer.
  MidiRange get sprintRange => const MidiRange(60, 79);

  String get sprintClef => defaultClef;

  /// Default playable MIDI notes for Practice Studio & quick auditions.
  List<int> get studioDemoNotes => const [60, 62, 64, 65, 67, 69, 71, 72];

  // ===========================================================================
  // 4. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

  /// Minimum RMS level considered non-silent for acoustic technique coaching.
  static const double silenceRmsGate = 0.015;

  /// Evaluates real-time DSP features for this instrument.
  /// Returns `{}` if tone is healthy, otherwise a result map built by
  /// [makeCoachResult] (`issue`, `severity`, `badge`, `tip`, `color`).
  Map<String, dynamic> evaluateTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    if (clipRatio >= 0.02) {
      return makeCoachResult(
          'too_loud',
          'warn',
          'SOFTER TONE',
          'Very loud/clipping — ease up slightly for a warm, clear tone!',
          UITheme.orange);
    }
    return {};
  }

  Map<String, dynamic> getIntonationTip(double centsErr,
      {double tolerance = 20.0}) {
    if (centsErr.abs() <= tolerance) {
      return {
        'status': 'in_tune',
        'color': UITheme.green,
        'headline': 'IN TUNE! (${signedCents(centsErr)}c)',
        'tip': 'Lovely clear pitch! Hold it steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline': 'Slightly HIGH / Sharp (${signedCents(centsErr)}c)',
        'tip': 'Relax slightly and aim a touch lower into the green zone.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline': 'Slightly LOW / Flat (${signedCents(centsErr)}c)',
      'tip': 'Support your air or finger position and aim a touch higher!',
    };
  }

  // ===========================================================================
  // 6. CURRICULUM, BADGES & EXERCISE HOOKS
  // ===========================================================================

  String getBasicsLessonTitle() => 'Meet the Notes ($displayName)';

  /// Short 3-letter uppercase icon code derived from the display name.
  String get iconCode =>
      displayName.substring(0, math.min(3, displayName.length)).toUpperCase();

  /// Unit 2 Instrument Spotlight Unit shown on the Learn Path.
  Map<String, dynamic> getSpotlightUnit() {
    final instId = id;
    final dname = displayName;
    return {
      'id': 'unit_$instId',
      'title': '$dname Lab: Core Notes & Melodies',
      'subtitle': 'Build tone, pitch accuracy, and real melodies on $dname!',
      'color': color,
      'lessons': <Map<String, dynamic>>[
        {
          'id': '${instId}_core_notes',
          'title': '$dname Core Notes',
          'subtitle': 'Hear, read, and play your first $dname notes.',
          'xp': 35,
          'gems': 15,
          'icon': iconCode,
          'generator': 'basics_notes',
        },
        {
          'id': '${instId}_pitch_groove',
          'title': '$dname Melody Match',
          'subtitle': 'Play short musical phrases with real-time feedback!',
          'xp': 45,
          'gems': 20,
          'icon': 'PLY',
          'generator': 'staff_play_first_notes',
        },
      ],
    };
  }

  /// Module-owned badge definitions merged into `AppState.getBadgeCatalog()`.
  Map<String, Map<String, dynamic>> getBadgeDefinitions() {
    return {
      '${id}_explorer': {
        'title': '$displayName Explorer',
        'desc': 'Complete a $displayName track lesson.',
        'color': color,
        'icon': iconCode,
      },
    };
  }

  /// Badge IDs unlocked by completing a session on this instrument.
  List<String> getUnlockedBadgesForSession(
      String sessionId, String instrumentUsed) {
    if (sessionId.startsWith('${id}_') || instrumentUsed == id) {
      return getBadgeDefinitions().keys.toList();
    }
    return <String>[];
  }

  /// Lesson generator IDs directly owned by this module.
  List<String> getSupportedGenerators() => const <String>[];

  List<Map<String, dynamic>> generateLessonExercises(
          String genId, int homeMidi) =>
      <Map<String, dynamic>>[];

  /// Declarative hint for shared ExerciseGenerator basics lessons.
  List<int> getBasicsNotesPool(int homeMidi) {
    final rng = sprintRange;
    final int root =
        homeMidi.clamp(rng.min, math.max(rng.min, rng.max - 7)).toInt();
    return [root, root + 2, root + 4, root + 5, root + 7];
  }

  int getScaleRootMidi(String scaleId, {bool twoOctave = false}) {
    final rng = sprintRange;
    final hi = math.max(rng.min, rng.max - 12);
    if (scaleId == 'minor') {
      return (rng.min >= 55 ? 69 : 45).clamp(rng.min, hi).toInt();
    }
    return (rng.min >= 55 ? 60 : 48).clamp(rng.min, hi).toInt();
  }

  // ===========================================================================
  // 6. SHARED HELPERS (for subclasses)
  // ===========================================================================

  /// Formats a signed rounded cents offset (e.g. `+12`, `-8`, `+0`).
  static String signedCents(double cents) {
    final r = cents.round();
    return r >= 0 ? '+$r' : '$r';
  }

  /// Builds a standard Tone Coach advice map (`issue`, `severity`, `badge`, `tip`, `color`).
  static Map<String, dynamic> makeCoachResult(
      String issue, String severity, String badge, String tip, Color color) {
    return {
      'issue': issue,
      'severity': severity,
      'badge': badge,
      'tip': tip,
      'color': color,
    };
  }

  /// Shared acoustic technique coach for bowed string instruments (Violin, Cello).
  static Map<String, dynamic> evaluateBowedTechnique(Map<String, dynamic> ctx) {
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final clipRatio = (ctx['clip_ratio'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 1.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    final pitchStdCents = (ctx['pitch_std_cents'] as num? ?? 0.0).toDouble();
    final rmsCv = (ctx['rms_cv'] as num? ?? 0.0).toDouble();

    if (rms >= 0.22 &&
        (aperiodicity >= 0.18 || noiseRatio >= 2.2 || clipRatio >= 0.015)) {
      return makeCoachResult(
        'bow_too_hard',
        'warn',
        'LIGHTER BOW',
        'Pressing a bit hard — lighten your bow weight for a smooth, warm tone!',
        UITheme.red,
      );
    }
    if (rms >= silenceRmsGate &&
        rms < 0.045 &&
        (noiseRatio >= 1.9 || aperiodicity >= 0.16)) {
      return makeCoachResult(
        'bow_too_light',
        'hint',
        'SINK BOW',
        'A bit airy — sink gentle arm weight into the string!',
        UITheme.blue,
      );
    }
    if (pitchStdCents > 18.0 || rmsCv >= 0.32) {
      return makeCoachResult(
        'unsteady_bow',
        'hint',
        'STEADY BOW',
        'Keep a smooth, even bow speed from frog to tip!',
        UITheme.orange,
      );
    }
    return {};
  }

  /// Shared intonation tip for fretless bowed string instruments (Violin, Cello).
  static Map<String, dynamic> bowedIntonationTip(double centsErr,
      {double tolerance = 20.0}) {
    final sc = signedCents(centsErr);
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

  /// Shared acoustic technique coach for transverse flutes (Concert Flute, Dizi).
  static Map<String, dynamic> evaluateFluteTechnique(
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
      return makeCoachResult(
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
      return makeCoachResult(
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
      return makeCoachResult(
        'breathy_air',
        'hint',
        'FOCUS AIR',
        'A bit breathy — aim a narrow, steady airstream across the blow hole!',
        UITheme.blue,
      );
    }
    return {};
  }

  /// Shared acoustic technique coach for fretted chord instruments (Guitar, Ukulele).
  static Map<String, dynamic> evaluateFrettedTechnique(
      int targetMidi, Map<String, dynamic> ctx) {
    final detected = ctx['detected'] as bool? ?? false;
    final midiFloat = (ctx['midi_float'] as num? ?? -1.0).toDouble();
    final rms = (ctx['rms'] as num? ?? 0.0).toDouble();
    final noiseRatio = (ctx['noise_ratio'] as num? ?? 0.0).toDouble();
    final aperiodicity = (ctx['aperiodicity'] as num? ?? 0.0).toDouble();
    var cents = (ctx['cents'] as num? ?? 0.0).toDouble();
    if (!ctx.containsKey('cents') &&
        detected &&
        targetMidi >= 0 &&
        midiFloat >= 0.0) {
      cents = MusicTheory.signedCentsError(midiFloat, targetMidi);
    }

    if (aperiodicity >= 0.18 && noiseRatio >= 2.0 && rms >= silenceRmsGate) {
      return makeCoachResult(
        'fret_buzz',
        'warn',
        'FRET BUZZ',
        'Hearing string buzz — press firmly right behind the fret wire!',
        UITheme.red,
      );
    }
    if (detected &&
        targetMidi >= 0 &&
        midiFloat >= 0.0 &&
        cents >= 16.0 &&
        cents <= 45.0 &&
        rms >= 0.06) {
      return makeCoachResult(
        'pressing_too_hard',
        'hint',
        'LIGHTER FINGER',
        'Pressing a bit too hard (bent sharp) — relax your fretting finger!',
        UITheme.orange,
      );
    }
    return {};
  }

  /// Shared chord-progression combo exercises for Piano, Guitar & Ukulele.
  List<Map<String, dynamic>> buildChordCombos() {
    const progIds = ['two_chord_jam', 'pop_classic', 'campfire', 'minor_story'];
    final tipKey = 'tip_$id';
    return [
      for (final pid in progIds)
        () {
          final prog = MusicTheory.chordProgressions[pid] ??
              MusicTheory.chordProgressions['pop_classic']!;
          return <String, dynamic>{
            'type': 'chord_progression',
            'instrument_id': id,
            'progression_id': pid,
            'prompt': 'Chord Combo: Play ${prog['name']} in order!',
            'hint': '${prog[tipKey] ?? prog['tip_piano']}',
            'chords': List<dynamic>.from(prog['chords'] as List),
            'bpm': 72,
            'timbre': timbre,
          };
        }(),
    ];
  }

  /// Shared bowed-string play-along exercise builder for Violin & Cello.
  Map<String, dynamic> makeBowedExercise(
    List<int> notes,
    String prompt,
    bool metronomeDefault,
    int bpm, {
    String keySignature = 'C',
  }) {
    return {
      'type': 'bowed_play_along',
      'instrument_id': id,
      'prompt': prompt,
      'hint':
          'Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.',
      'target_midis': notes,
      'clef': defaultClef,
      'key_signature': keySignature,
      'metronome_default': metronomeDefault,
      'bpm': bpm,
      'timbre': timbre,
    };
  }
}
