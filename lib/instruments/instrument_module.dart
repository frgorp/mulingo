import 'dart:math' as math;
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// Inclusive MIDI range `[min, max]` (Dart port of Godot's `Vector2i(min, max)`).
class MidiRange {
  final int min;
  final int max;
  const MidiRange(this.min, this.max);

  /// Godot-style aliases (`Vector2i.x` / `Vector2i.y`).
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

  /// "chord" | "bowed" | "wind" | "brass" | "voice" | "melody"
  String get category => 'melody';

  Map<String, dynamic> get metadata => {
        'id': id,
        'name': displayName,
        'tagline': tagline,
        'color': color,
        'accent': accentColor,
        'timbre': timbre,
        'category': category,
        'notation_mode': notationMode,
        'default_clef': defaultClef,
      };

  /// Godot-parity alias of [metadata].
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

  // ===========================================================================
  // 3. PLAYABLE RANGES & TRANSPOSITION
  // ===========================================================================

  /// Octave shift (usually -12, 0, or +12) for Songbook melodies.
  /// [rawNotes] may hold raw MIDI ints and/or Songbook note-event maps
  /// (`{'midi': int, 'is_rest': bool, ...}`) exactly like Godot's
  /// `get_songbook_shift(raw_notes: Array)`; use [pitchedMidis] to normalize.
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
  // 4. PROCEDURAL AUDIO SYNTHESIS (fallback DSP)
  // ===========================================================================

  /// Optional per-voice initialization (e.g. Karplus-Strong delay buffers).
  void initVoice(Map<String, dynamic> voice, double freq, double mixRate,
      math.Random rng) {}

  /// Synthesizes one mono PCM sample in [-1, 1] and advances `voice['phase']`.
  double sampleVoice(Map<String, dynamic> voice, double age, double dur,
      double dt, math.Random rng) {
    final phase = (voice['phase'] as num? ?? 0.0).toDouble();
    final freq = (voice['freq'] as num? ?? 440.0).toDouble();
    final attack = math.min(1.0, age / 0.025);
    var release = 1.0;
    if (age > dur - 0.10) {
      release = math.max(0.0, (dur - age) / 0.10);
    }
    final env = attack * (0.45 + 0.55 * math.exp(-age * 2.2)) * release;
    final s = math.sin(phase) * 0.72 +
        math.sin(phase * 2.0) * 0.20 +
        math.sin(phase * 3.0) * 0.08;
    voice['phase'] = InstrumentModule.fmod(
        phase + InstrumentModule.tau * freq * dt, InstrumentModule.tau * 12.0);
    return s * env * 0.90;
  }

  // ===========================================================================
  // 5. ACOUSTIC TONE COACH & INTONATION ADVICE
  // ===========================================================================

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
  // 7. SHARED HELPERS (for subclasses)
  // ===========================================================================

  static const double tau = math.pi * 2.0;

  /// GDScript `fmod` (sign follows dividend).
  static double fmod(double a, double b) => a - b * (a / b).truncateToDouble();

  /// GDScript `"%+d" % int(round(x))`.
  static String signedCents(double cents) {
    final r = cents.round();
    return r >= 0 ? '+$r' : '$r';
  }

  /// Dart port of `AcousticCoach._make_result(issue, severity, badge, tip, color)`.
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
}
