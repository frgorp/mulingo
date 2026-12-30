// Music-theory-grounded evaluator and storage for learner melody composition challenges:
// Happy Melody, Sad Melody, Festive Celebration Melody, Spooky Mystery Melody, and Free Songwriter!

// ignore_for_file: prefer_single_quotes

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/web_bridge.dart';

class CompositionEvaluator {
  CompositionEvaluator._();

  /// Sub-directory under the app storage directory for saved compositions.
  static const String compDir = "compositions";

  /// Tests set this to a temp dir. When null, [init] resolves
  /// `getApplicationDocumentsDirectory()`.
  static String? storageDirOverride;
  static String? _cachedStorageDir;

  static const Map<String, Map<String, dynamic>> challenges = <String, Map<String, dynamic>>{
    "happy": <String, dynamic>{
      "id": "happy",
      "title": "Compose a Happy Melody!",
      "subtitle": "Use the bright C Major scale (highlighted rows) with cheerful upward movement.",
      "scale_midis": <dynamic>[60, 62, 64, 65, 67, 69, 71, 72],
      "color_notes": <dynamic>[64, 67, 72], // E, G, high C give bright sunny Major feel
      "bpm": 112.0,
      "backing": <dynamic>[
        <dynamic>[48, 52, 55], // C
        <dynamic>[55, 59, 62], // G
        <dynamic>[57, 60, 64], // Am
        <dynamic>[53, 57, 60], // F
      ],
      "accent": Color(0xFFE3A845),
      "starter": <dynamic>[60, 64, 67, -1, 69, 67, -1, -1],
      "theory_tip": "Happy melodies love the Major Scale (all white keys in C Major!), bouncy skips up to E & G, and finishing on home note C!",
    },
    "sad": <String, dynamic>{
      "id": "sad",
      "title": "Compose a Sad Melody!",
      "subtitle": "Use the gentle C Natural Minor scale — try the lowered Eb, Ab, and Bb notes!",
      "scale_midis": <dynamic>[60, 62, 63, 65, 67, 68, 70, 72],
      "color_notes": <dynamic>[63, 68, 70], // Eb, Ab, Bb create wistful Minor mood
      "bpm": 78.0,
      "backing": <dynamic>[
        <dynamic>[48, 51, 55], // Cm
        <dynamic>[56, 60, 63], // Ab
        <dynamic>[51, 55, 58], // Eb
        <dynamic>[58, 62, 65], // Bb
      ],
      "accent": Color(0xFF5973A3),
      "starter": <dynamic>[67, 65, 63, -1, 62, 60, -1, -1],
      "theory_tip": "Lowering the 3rd note from E to Eb (Minor 3rd!) instantly creates a cozy, wistful, or sad mood — slow gentle steps sound super expressive!",
    },
    "festive": <String, dynamic>{
      "id": "festive",
      "title": "Compose a Festive Melody!",
      "subtitle": "Make a joyful party fanfare! Use lively Major leaps (3rds, 4ths & 5ths like C->E->G->C)!",
      "scale_midis": <dynamic>[60, 62, 64, 65, 67, 69, 71, 72],
      "color_notes": <dynamic>[60, 64, 67, 72],
      "bpm": 128.0,
      "backing": <dynamic>[
        <dynamic>[48, 52, 55], // C
        <dynamic>[53, 57, 60], // F
        <dynamic>[55, 59, 62], // G
        <dynamic>[48, 52, 55], // C
      ],
      "accent": Color(0xFFC84B4B),
      "starter": <dynamic>[60, 64, 67, 72, -1, 67, -1, -1],
      "theory_tip": "Festive melodies feel like bells and trumpets! Use brisk tempo, lots of lively notes, and exciting triad jumps (Do -> Mi -> Sol -> High Do)!",
    },
    "spooky": <String, dynamic>{
      "id": "spooky",
      "title": "Compose a Spooky Melody!",
      "subtitle": "Creep along using Minor notes and tiny spooky half-steps (like F#->G or Ab->G)!",
      "scale_midis": <dynamic>[60, 62, 63, 65, 66, 67, 68, 71, 72],
      "color_notes": <dynamic>[63, 66, 68, 71], // Eb, F#, Ab, B
      "bpm": 88.0,
      "backing": <dynamic>[
        <dynamic>[48, 51, 55], // Cm
        <dynamic>[48, 51, 55], // Cm
        <dynamic>[55, 59, 62], // G
        <dynamic>[48, 51, 55], // Cm
      ],
      "accent": Color(0xFF6D5B8F),
      "starter": <dynamic>[60, 63, 66, 67, -1, 68, 67, -1],
      "theory_tip": "Tiny 1-semitone half-steps (like F# creeping to G, or Ab creeping to G) give movies their spooky, mysterious sound!",
    },
    "free": <String, dynamic>{
      "id": "free",
      "title": "Free Songwriter Sandbox",
      "subtitle": "Write any original melody you imagine, try backing chords, and save your song!",
      "scale_midis": <dynamic>[60, 62, 64, 65, 67, 69, 71, 72],
      "color_notes": <dynamic>[60, 64, 67, 72],
      "bpm": 108.0,
      "backing": <dynamic>[
        <dynamic>[48, 52, 55], // C
        <dynamic>[55, 59, 62], // G
        <dynamic>[57, 60, 64], // Am
        <dynamic>[53, 57, 60], // F
      ],
      "accent": Color(0xFF5A9367),
      "starter": <dynamic>[],
      "theory_tip": "Mix steps (neighboring notes) with occasional skips, leave a rest or two for breath, and end on a note that feels satisfying!",
    },
  };

  static const List<String> challengeOrder = <String>[
    "happy", "sad", "festive", "spooky", "free", //
  ];

  // --- Composition -> Songbook bridge (auto-key + diatonic auto-harmony) ---
  static const List<String> sharpNames = <String>[
    "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B", //
  ];
  static const List<String> flatNames = <String>[
    "C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B", //
  ];
  static const List<int> majorSteps = <int>[0, 2, 4, 5, 7, 9, 11];

  /// Candidate Major keys for Free Songwriter auto-key detection (fewest accidentals first).
  static const List<String> autoMajorKeys = <String>[
    "C", "G", "F", "D", "Bb", "A", "Eb", //
  ];
  static const Map<String, int> keyTonicPc = <String, int>{
    "C": 0, "G": 7, "F": 5, "D": 2, "Bb": 10, "A": 9, "Eb": 3, "Cm": 0, //
  };
  static const Map<String, bool> keyPrefersFlats = <String, bool>{
    "C": false, "G": false, "D": false, "A": false, //
    "F": true, "Bb": true, "Eb": true, "Cm": true,
  };

  /// Diatonic chord candidates as [root offset from tonic, quality ("" = major, "m" = minor)],
  /// listed in harmonic preference order (tonic first so ties resolve home).
  static const List<List<dynamic>> majorChordDegrees = <List<dynamic>>[
    [0, ""], [7, ""], [5, ""], [9, "m"], [2, "m"], // I V IV vi ii
  ];
  static const List<List<dynamic>> naturalMinorChordDegrees = <List<dynamic>>[
    [0, "m"], [8, ""], [3, ""], [10, ""], [5, "m"], // i VI III VII iv
  ];
  static const List<List<dynamic>> harmonicMinorChordDegrees = <List<dynamic>>[
    [0, "m"], [7, ""], [5, "m"], [8, ""], // i V iv VI
  ];
  static const int songBeatsPerBar = 4;
  static const int beatsPerChord = 2;

  static final math.Random _rng = math.Random();

  /// Pitch classes (0..11) belonging to a challenge's scale (Free Songwriter = C Major).
  static List<int> getScalePitchClasses(String challengeId) {
    final ch = challenges[challengeId] ?? challenges["free"]!;
    final out = <int>[];
    for (final rawM in ch["scale_midis"] as List) {
      final pc = MusicTheory.posMod(_toInt(rawM), 12);
      if (!out.contains(pc)) out.add(pc);
    }
    out.sort();
    return out;
  }

  /// Snaps a MIDI pitch to the nearest in-scale pitch (ties resolve downward), clamped to [lo, hi].
  static int snapToScale(int midi, List<int> pcs, [int lo = 0, int hi = 127]) {
    if (pcs.isEmpty || pcs.contains(MusicTheory.posMod(midi, 12))) {
      return midi.clamp(lo, hi);
    }
    for (var dist = 1; dist < 7; dist++) {
      final down = midi - dist;
      if (down >= lo && pcs.contains(MusicTheory.posMod(down, 12))) return down;
      final up = midi + dist;
      if (up <= hi && pcs.contains(MusicTheory.posMod(up, 12))) return up;
    }
    return midi.clamp(lo, hi);
  }

  /// Picks the key signature for a composition: fixed for mood challenges, auto-detected for Free Songwriter.
  static String detectKeySignature(List<dynamic> steps, String challengeId) {
    if (challengeId == "sad" || challengeId == "spooky") return "Cm";
    if (challengeId != "free") return "C";
    final active = <int>[];
    for (final s in steps) {
      if (_toInt(s) >= 0) active.add(_toInt(s));
    }
    if (active.isEmpty) return "C";
    var bestKey = "C";
    var bestScore = double.negativeInfinity;
    for (final k in autoMajorKeys) {
      final tonic = keyTonicPc[k]!;
      var score = 0.0;
      for (final m in active) {
        if (majorSteps.contains(MusicTheory.posMod(m - tonic, 12))) score += 10.0;
      }
      if (MusicTheory.posMod(active[active.length - 1], 12) == tonic) score += 3.0;
      if (MusicTheory.posMod(active[0], 12) == tonic) score += 1.0;
      if (score > bestScore + 0.001) {
        bestScore = score;
        bestKey = k;
      }
    }
    return bestKey;
  }

  static String _chordName(int rootPc, String quality, bool preferFlats) {
    final names = preferFlats ? flatNames : sharpNames;
    return names[MusicTheory.posMod(rootPc, 12)] + quality;
  }

  /// Harmonizes an 8-step melody with one diatonic chord per [beatsPerChord] steps.
  static List<String> harmonizeSteps(List<dynamic> steps, String challengeId,
      [String keySig = ""]) {
    final key =
        keySig.isNotEmpty ? keySig : detectKeySignature(steps, challengeId);
    final tonic = keyTonicPc[key] ?? 0;
    final flats = keyPrefersFlats[key] ?? false;
    List<List<dynamic>> degrees = majorChordDegrees;
    if (challengeId == "spooky") {
      degrees = harmonicMinorChordDegrees;
    } else if (challengeId == "sad" || key == "Cm") {
      degrees = naturalMinorChordDegrees;
    }

    final segCount =
        math.max(1, (steps.length.toDouble() / beatsPerChord.toDouble()).ceil());
    final out = <String>[];
    final tonicName = _chordName(tonic, '${degrees[0][1]}', flats);
    for (var seg = 0; seg < segCount; seg++) {
      final segNotes = <int>[];
      var strongNote = -1;
      for (var j = 0; j < beatsPerChord; j++) {
        final idx = seg * beatsPerChord + j;
        if (idx < steps.length && _toInt(steps[idx]) >= 0) {
          segNotes.add(_toInt(steps[idx]));
          if (j == 0) strongNote = _toInt(steps[idx]);
        }
      }
      if (segNotes.isEmpty) {
        // Resting segments sustain the previous chord, but a silent ending resolves home.
        if (seg == segCount - 1 || out.isEmpty) {
          out.add(tonicName);
        } else {
          out.add(out[out.length - 1]);
        }
        continue;
      }
      var bestName = tonicName;
      var bestScore = double.negativeInfinity;
      for (var dI = 0; dI < degrees.length; dI++) {
        final deg = degrees[dI];
        final root = MusicTheory.posMod(tonic + _toInt(deg[0]), 12);
        final quality = '${deg[1]}';
        final tones = <int>[
          root,
          MusicTheory.posMod(root + (quality == "m" ? 3 : 4), 12),
          MusicTheory.posMod(root + 7, 12),
        ];
        var score = 0.0;
        for (final m in segNotes) {
          if (tones.contains(MusicTheory.posMod(m, 12))) score += 2.0;
        }
        if (strongNote >= 0 && tones.contains(MusicTheory.posMod(strongNote, 12))) {
          score += 1.0;
        }
        if (dI == 0 && (seg == 0 || seg == segCount - 1)) {
          score += seg == 0 ? 1.5 : 2.5;
        }
        score -= dI.toDouble() * 0.01; // Stable tie-break by harmonic preference order
        if (score > bestScore) {
          bestScore = score;
          bestName = _chordName(root, quality, flats);
        }
      }
      out.add(bestName);
    }
    return out;
  }

  /// Converts the composer's 8-step melody (-1 = rest) into a SongbookCatalog / imported-songs
  /// compatible map (quarter-note steps in 4/4, merged rests, auto-key, diatonic chords)
  /// so it plays in Scroll View, Page View, Two-Hand Piano (auto bass LH) on all 9 instruments.
  /// Returns {} when the melody has no notes.
  static Map<String, dynamic> buildSongbookSong(
      String title, List<dynamic> steps, String challengeId,
      [int bpm = 96]) {
    final cid = challenges.containsKey(challengeId) ? challengeId : "free";
    var hasNote = false;
    for (final s in steps) {
      if (_toInt(s) >= 0) {
        hasNote = true;
        break;
      }
    }
    if (!hasNote) return <String, dynamic>{};

    final keySig = detectKeySignature(steps, cid);
    final chords = harmonizeSteps(steps, cid, keySig);
    final notes = <dynamic>[];
    var i = 0;
    while (i < steps.length) {
      final m = _toInt(steps[i]);
      final chord = chords[math.min(chords.length - 1, i ~/ beatsPerChord)];
      if (m >= 0) {
        notes.add(<String, dynamic>{
          "midi": m,
          "beat": i.toDouble(),
          "beats": 1.0,
          "dur": 1.0,
          "chord": chord,
          "is_rest": false,
        });
        i += 1;
        continue;
      }
      // Merge consecutive rests into clean quarter / half / whole rests aligned to the bar.
      var run = 0;
      while (i + run < steps.length && _toInt(steps[i + run]) < 0) {
        run += 1;
      }
      var pos = i;
      final end = i + run;
      while (pos < end) {
        final inBar = pos % songBeatsPerBar;
        final left = math.min(end - pos, songBeatsPerBar - inBar);
        var lenR = 1;
        if (inBar == 0 && left >= 4) {
          lenR = 4;
        } else if (inBar % 2 == 0 && left >= 2) {
          lenR = 2;
        }
        final rChord =
            chords[math.min(chords.length - 1, pos ~/ beatsPerChord)];
        notes.add(<String, dynamic>{
          "midi": -1,
          "beat": pos.toDouble(),
          "beats": lenR.toDouble(),
          "dur": lenR.toDouble(),
          "chord": rChord,
          "is_rest": true,
        });
        pos += lenR;
      }
      i = end;
    }

    final ch = challenges[cid]!;
    var clean = title.trim();
    if (clean.isEmpty) {
      clean = "My ${cid == "free" ? "Original" : _titleCase(cid)} Song";
    }
    final keyInfo = MusicTheory.getKeySignatureInfo(keySig);
    return <String, dynamic>{
      "id": "composed_${_unixTime()}_${_rng.nextInt(99999)}",
      "title": clean,
      "culture": "My Composition",
      "region": "imported",
      "level": 1,
      "bpm": bpm.clamp(56, 140),
      "key_signature": keySig,
      "time_signature": "4/4",
      "beats_per_bar": songBeatsPerBar,
      "groove": "pop_four",
      "scale_tag": "My Composition (${keyInfo["label"] ?? keySig})",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story":
          "${ch["title"]} — composed by you in the Mulingo Melody Composer! ${ch["theory_tip"]}",
      "chords": chords,
      "notes": notes,
      "mood": cid,
      "imported": true,
    };
  }

  /// Evaluates a list of step notes (-1 = rest, >= 0 = MIDI pitch) against a target mood challenge!
  static Map<String, dynamic> evaluate(List<dynamic> steps, String challengeId) {
    final ch = challenges[challengeId] ?? challenges["happy"]!;
    final scale = ch["scale_midis"] as List;
    final colorNotes = ch["color_notes"] as List;

    final active = <int>[];
    for (final s in steps) {
      final m = _toInt(s);
      if (m >= 0) active.add(m);
    }

    if (active.length < 4) {
      return <String, dynamic>{
        "passed": false,
        "score": 25,
        "headline": "Add a few more notes!",
        "feedback":
            "Place at least 4 notes across the grid so your melody tells a musical story!",
      };
    }

    final uniqueNotes = <int>[];
    var inScale = 0;
    var colorHits = 0;
    for (final m in active) {
      if (!uniqueNotes.contains(m)) uniqueNotes.add(m);
      if (scale.contains(m)) inScale += 1;
      if (colorNotes.contains(m)) colorHits += 1;
    }

    if (uniqueNotes.length < 3) {
      return <String, dynamic>{
        "passed": false,
        "score": 45,
        "headline": "Try moving up or down!",
        "feedback":
            "Use at least 3 different notes so your melody climbs, dips, and feels alive!",
      };
    }

    final scaleRatio = inScale.toDouble() / active.length.toDouble();
    var leaps = 0;
    var halfSteps = 0;
    var smoothSteps = 0;
    for (var i = 1; i < active.length; i++) {
      final diff = (active[i] - active[i - 1]).abs();
      if (diff == 1) {
        halfSteps += 1;
        smoothSteps += 1;
      } else if (diff <= 2) {
        smoothSteps += 1;
      } else if (diff >= 3) {
        leaps += 1;
      }
    }

    final resolvedHome = (active[active.length - 1] == 60 ||
        active[active.length - 1] == 72);

    if (challengeId == "free") {
      var msg =
          "Awesome original composition with ${active.length} notes and ${uniqueNotes.length} distinct pitches!";
      if (resolvedHome) {
        msg += " Ending on C gives it a super satisfying finish!";
      }
      return <String, dynamic>{
        "passed": true,
        "score": 100,
        "headline": "Original Song Created!",
        "feedback": msg,
      };
    }

    if (scaleRatio < 0.72) {
      final mode =
          (challengeId == "sad" || challengeId == "spooky") ? "Minor" : "Major";
      return <String, dynamic>{
        "passed": false,
        "score": 60,
        "headline": "Almost there — check the highlighted scale rows!",
        "feedback":
            "Keep most of your notes on the bright highlighted $mode scale rows so the $challengeId mood shines through!",
      };
    }

    if (challengeId == "sad") {
      if (colorHits == 0) {
        return <String, dynamic>{
          "passed": false,
          "score": 70,
          "headline": "Add a Minor Mood Note!",
          "feedback":
              "Try adding Eb (D#), Ab (G#), or Bb (A#) — those special Minor scale notes create that gentle, wistful sad feeling!",
        };
      }
      var msg =
          "Beautiful sad melody! Using the Minor color notes ($colorHits hits) creates a deeply expressive, wistful mood.";
      if (smoothSteps >= 2) {
        msg += " Those gentle stepwise moves feel like a real movie score!";
      }
      if (resolvedHome) {
        msg += " Lovely resolution back to C!";
      }
      return <String, dynamic>{
        "passed": true,
        "score": 100,
        "headline": "Expressive Sad Melody!",
        "feedback": msg,
      };
    }

    if (challengeId == "festive") {
      if (active.length < 5 || leaps < 2) {
        return <String, dynamic>{
          "passed": false,
          "score": 72,
          "headline": "Make it bouncier & more celebratory!",
          "feedback":
              "Festive fanfares love energy! Use at least 5 notes and 2 joyful leaps (like jumping C -> E -> G -> C)!",
        };
      }
      var msg =
          "Woohoo! That sounds like a real celebration fanfare with $leaps lively leaps in C Major!";
      if (resolvedHome) {
        msg += " And landing on C finishes it like fireworks!";
      }
      return <String, dynamic>{
        "passed": true,
        "score": 100,
        "headline": "Festive Fanfare Nailed!",
        "feedback": msg,
      };
    }

    if (challengeId == "spooky") {
      if (halfSteps == 0 && colorHits == 0) {
        return <String, dynamic>{
          "passed": false,
          "score": 70,
          "headline": "Needs more mysterious spice!",
          "feedback":
              "Try creeping by a tiny half-step (like F# -> G or Ab -> G) or using Eb for a spooky vibe!",
        };
      }
      return <String, dynamic>{
        "passed": true,
        "score": 100,
        "headline": "Spooky Mystery Masterpiece!",
        "feedback":
            "Oooooh! Those dark Minor intervals and half-step creeps create awesome movie suspense!",
      };
    }

    // Happy melody
    if (colorHits == 0) {
      return <String, dynamic>{
        "passed": false,
        "score": 72,
        "headline": "Brighten it up!",
        "feedback":
            "Try landing on bright E (Mi), G (Sol), or High C to make your Major melody really beam with happiness!",
      };
    }
    var hmsg =
        "Sunny & joyful! Your C Major melody uses bright Major tones with great melodic shape.";
    if (resolvedHome) {
      hmsg += " Coming home to C makes it feel complete!";
    }
    return <String, dynamic>{
      "passed": true,
      "score": 100,
      "headline": "Happy Melody Composed!",
      "feedback": hmsg,
    };
  }

  // ---------------------------------------------------------------------------
  // Persistence (<storage>/compositions/*.json)
  // ---------------------------------------------------------------------------

  static const String webCompositionsKey = 'mulingo_compositions_v1';
  static bool get _useWebKv =>
      storageDirOverride == null && (kIsWeb || WebBridge.memoryStoreForTesting != null);

  /// Resolves & caches the app storage directory (no-op when [storageDirOverride] is set).
  static Future<void> init() async {
    if (_useWebKv || storageDirOverride != null || _cachedStorageDir != null) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      _cachedStorageDir = dir.path;
    } catch (_) {
      // Platform channel unavailable (e.g. pure unit tests) — persistence stays disabled.
    }
  }

  /// Effective storage root directory, or null if not yet resolved.
  static String? get storageDir => storageDirOverride ?? _cachedStorageDir;

  /// Absolute path of the compositions directory, or null if storage is unresolved.
  static String? get compositionsDirPath {
    final root = storageDir;
    if (root == null) return null;
    return "$root$platformPathSeparator$compDir";
  }

  /// Saves a composition JSON (sync; requires [storageDirOverride] or a prior [init]).
  /// Always returns the composition map, even when storage is unavailable.
  static Map<String, dynamic> saveComposition(String title, String challengeId,
      List<dynamic> steps, String timbre, double bpm) {
    var clean = title.trim();
    if (clean.isEmpty) clean = "${_titleCase(challengeId)} Melody";
    final compId = "comp_${_unixTime()}_${_rng.nextInt(999)}";
    final data = <String, dynamic>{
      "id": compId,
      "title": clean,
      "mood": challengeId,
      "steps": steps,
      "timbre": timbre,
      "bpm": bpm,
    };
    if (_useWebKv) {
      final all = listCompositions()..add(data);
      WebBridge.kvSet(webCompositionsKey, jsonEncode(all));
      return data;
    }
    final dirPath = compositionsDirPath;
    if (dirPath != null) {
      createDirectorySync(dirPath);
      writeFileStringSync(
        "$dirPath$platformPathSeparator$compId.json",
        const JsonEncoder.withIndent("\t").convert(data),
        createParent: true,
      );
    }
    return data;
  }

  /// Async variant of [saveComposition] that resolves the storage dir first.
  static Future<Map<String, dynamic>> saveCompositionAsync(String title,
      String challengeId, List<dynamic> steps, String timbre, double bpm) async {
    await init();
    return saveComposition(title, challengeId, steps, timbre, bpm);
  }

  /// Lists saved compositions (sync; requires [storageDirOverride] or a prior [init]).
  static List<Map<String, dynamic>> listCompositions() {
    final out = <Map<String, dynamic>>[];
    if (_useWebKv) {
      final raw = WebBridge.kvGet(webCompositionsKey);
      if (raw == null || raw.isEmpty) return out;
      try {
        final parsed = jsonDecode(raw);
        if (parsed is List) {
          for (final item in parsed) {
            if (item is Map && item.containsKey("steps")) {
              out.add(Map<String, dynamic>.from(item));
            }
          }
        }
      } catch (_) {}
      return out;
    }
    final dirPath = compositionsDirPath;
    if (dirPath == null) return out;
    if (!directoryExistsSync(dirPath)) return out;
    for (final path in listDirectoryFilesSync(dirPath, suffix: ".json")) {
      final raw = readFileStringSync(path);
      if (raw == null || raw.isEmpty) continue;
      try {
        final parsed = jsonDecode(raw);
        if (parsed is Map && parsed.containsKey("steps")) {
          out.add(Map<String, dynamic>.from(parsed));
        }
      } catch (_) {}
    }
    return out;
  }

  /// Async variant of [listCompositions] that resolves the storage dir first.
  static Future<List<Map<String, dynamic>>> listCompositionsAsync() async {
    await init();
    return listCompositions();
  }

  /// Alias of [listCompositions].
  static List<Map<String, dynamic>> loadCompositions() => listCompositions();

  /// Alias of [listCompositionsAsync].
  static Future<List<Map<String, dynamic>>> loadCompositionsAsync() =>
      listCompositionsAsync();

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  static int _unixTime() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is bool) return v ? 1 : 0;
    if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? 0;
    return 0;
  }

  /// Converts snake_case / space-separated identifiers to Title Case ("a_b" -> "A B").
  static String _titleCase(String s) {
    final words = s
        .replaceAll("_", " ")
        .split(" ")
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase());
    return words.join(" ");
  }
}
