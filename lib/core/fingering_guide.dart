import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import '../instruments/instrument_registry.dart';
import 'music_theory.dart';

/// Pure-Dart per-note fingering & key-position descriptor shared across all
/// Mulingo instruments (Teach Cards, compact strips, and active lesson stages).
///
/// Uses zero Unicode music-glyph tofu: Dizi hole patterns ([diziHoles]) and
/// Trumpet valves ([trumpetValves]) carry structured values rendered via
/// procedural vector painters in `fingering_guide_strip.dart`.
@immutable
class NoteFingeringSpec {
  const NoteFingeringSpec({
    required this.midi,
    required this.noteName,
    required this.shortBadge,
    required this.detail,
    this.diziHoles,
    this.diziOverblow = false,
    this.diziJianpu,
    this.fluteSummary,
    this.trumpetValves,
    this.pianoFinger,
    this.stringName,
    this.fretOrPosition,
    this.isKeyboard = false,
    this.stemFraction,
  });

  final int midi;
  final String noteName;

  /// Compact 1-line badge (e.g. `1–2`, `D·F2`, `B·Fr1`, `RH 3`).
  final String shortBadge;

  /// Friendly novice cue (e.g. `All 6 holes closed · Gentle`,
  /// `G string · Fret 2 · Finger 2`, `Valves 1–2 (Written G4)`).
  final String detail;

  /// 6 Dizi hole states (`0 = open`, `1 = half`, `2 = closed`).
  final List<int>? diziHoles;
  final bool diziOverblow;
  final String? diziJianpu;

  /// Human-readable Concert Flute key combo (`T + L1 L2 L3 · R1`).
  final String? fluteSummary;

  /// Pressed Bb Trumpet valve numbers (`1..3`; empty list `[]` = Open `0`).
  final List<int>? trumpetValves;

  /// Beginner right-hand Piano finger (`1..5`) when known.
  final int? pianoFinger;

  /// String letter (`E/A/D/G/B/e`, `G/C/E/A`, `G/D/A/E`, `C/G/D/A`).
  final String? stringName;

  /// Fret or finger-position tag (`Open`, `Fr 2`, `F1`, `H2`, `L2`, `Mid 50%`).
  final String? fretOrPosition;

  /// True for keyboard-based instruments (`piano`, `theory`).
  final bool isKeyboard;

  /// Normalized Otamatone stem position (`0.0 = low` .. `1.0 = high`).
  final double? stemFraction;
}

/// Pure-Dart cross-instrument fingering & key-position resolver.
class FingeringGuide {
  FingeringGuide._();

  /// True for Units 1–2 (`0` or `1`), where read-only fingering/key-position
  /// guides default ON so novices immediately see how to play each note.
  static bool isEarlyUnit(int unitIndex) => unitIndex == 0 || unitIndex == 1;

  /// Short toggle label for the read-only Fingering / Key-Position Guide pill.
  static String toggleLabelFor(
    String instrumentId, {
    required bool showing,
    bool compact = false,
  }) {
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        return showing ? 'Keys ✓' : 'Key Guide';
      case MusicTheory.instrumentTrumpet:
        return showing ? 'Valves ✓' : 'Valves';
      default:
        return showing ? 'Fingering ✓' : 'Fingering';
    }
  }

  /// On-demand interactive Virtual Instrument toggle label.
  static String virtualToggleLabelFor(
    String instrumentId, {
    required bool showing,
    bool compact = false,
  }) {
    if (instrumentId == MusicTheory.instrumentVoice) {
      return showing ? 'Hide Quiet Room' : 'Quiet Room';
    }
    final String name;
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        name = 'Piano';
      case MusicTheory.instrumentGuitar:
        name = 'Guitar';
      case MusicTheory.instrumentUkulele:
        name = 'Ukulele';
      case MusicTheory.instrumentViolin:
        name = 'Violin';
      case MusicTheory.instrumentCello:
        name = 'Cello';
      case MusicTheory.instrumentFlute:
        name = 'Flute';
      case MusicTheory.instrumentDizi:
        name = 'Dizi';
      case MusicTheory.instrumentTrumpet:
        name = 'Trumpet';
      case MusicTheory.instrumentOtamatone:
        name = 'Otamatone';
      default:
        name = InstrumentRegistry.getModuleOrNull(instrumentId)?.displayName ??
            'Instrument';
    }
    if (showing) {
      return compact ? 'Hide $name' : 'Hide Virtual $name';
    }
    return 'Virtual $name';
  }

  /// Resolves a single [midi] note on [instrumentId] into a [NoteFingeringSpec].
  static NoteFingeringSpec resolveNote(
    int midi,
    String instrumentId, {
    int? fingerHint,
    bool preferFlats = false,
  }) {
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        return _resolvePiano(midi,
            fingerHint: fingerHint, preferFlats: preferFlats);
      case MusicTheory.instrumentDizi:
        return _resolveDizi(midi, preferFlats: preferFlats);
      case MusicTheory.instrumentFlute:
        return _resolveFlute(midi, preferFlats: preferFlats);
      case MusicTheory.instrumentTrumpet:
        return _resolveTrumpet(midi);
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return _resolveBowed(midi, instrumentId, preferFlats: preferFlats);
      case MusicTheory.instrumentGuitar:
        return _resolveFretted(
          midi,
          openMidis: MusicTheory.guitarOpenMidi,
          stringNames: MusicTheory.guitarStringNames,
          preferFlats: preferFlats,
        );
      case MusicTheory.instrumentUkulele:
        return _resolveFretted(
          midi,
          openMidis: MusicTheory.ukuleleOpenMidi,
          stringNames: MusicTheory.ukuleleStringNames,
          preferFlats: preferFlats,
        );
      case MusicTheory.instrumentOtamatone:
        return _resolveOtamatone(midi, preferFlats: preferFlats);
      case MusicTheory.instrumentVoice:
        final noteName =
            MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
        final solf = MusicTheory.midiToSolfege(midi);
        return NoteFingeringSpec(
          midi: midi,
          noteName: noteName,
          shortBadge: solf,
          detail: '$noteName ($solf)',
        );
      default:
        final noteName =
            MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
        final solf = MusicTheory.midiToSolfege(midi);
        return NoteFingeringSpec(
          midi: midi,
          noteName: noteName,
          shortBadge: solf,
          detail: '$noteName ($solf)',
        );
    }
  }

  /// Resolves an ordered sequence of [midis] on [instrumentId].
  ///
  /// For keyboard instruments (`piano`, `theory`), automatically computes
  /// natural beginner right-hand fingers `1–5` when [fingerHints] is omitted
  /// and the unique pitches span `<= 7` semitones.
  static List<NoteFingeringSpec> resolveSequence(
    List<int> midis,
    String instrumentId, {
    List<int>? fingerHints,
    bool preferFlats = false,
  }) {
    final isKeyboard = instrumentId == MusicTheory.instrumentPiano ||
        instrumentId == MusicTheory.instrumentTheory;
    Map<int, int> autoFingers = const <int, int>{};
    if (isKeyboard && fingerHints == null) {
      autoFingers = computeNaturalPianoFingers(midis, preferFlats: preferFlats);
    }
    final out = <NoteFingeringSpec>[];
    for (var i = 0; i < midis.length; i++) {
      final m = midis[i];
      int? hint;
      if (fingerHints != null && i < fingerHints.length && fingerHints[i] > 0) {
        hint = fingerHints[i].clamp(1, 5);
      } else if (autoFingers.containsKey(m)) {
        hint = autoFingers[m];
      }
      out.add(resolveNote(
        m,
        instrumentId,
        fingerHint: hint,
        preferFlats: preferFlats,
      ));
    }
    return out;
  }

  /// Computes natural beginner right-hand piano fingers `1–5` when all valid
  /// pitches in [midis] sit within a 5-finger hand span (`<= 7` semitones).
  static Map<int, int> computeNaturalPianoFingers(
    List<int> midis, {
    bool preferFlats = false,
  }) {
    final unique = <int>{for (final m in midis) if (m > 0) m}.toList()..sort();
    if (unique.isEmpty) return const <int, int>{};
    final span = unique.last - unique.first;
    if (span > 7) return const <int, int>{};
    if (unique.length == 1) return {unique.first: 1};

    int diatonicIndex(int m, bool flats) {
      final pc = MusicTheory.posMod(m, 12);
      final oct = (m / 12.0).floor() - 1;
      final d = flats
          ? MusicTheory.pitchClassToDiatonicFlat[pc]
          : MusicTheory.pitchClassToDiatonic[pc];
      return oct * 7 + d;
    }

    // Try diatonic 5-finger position mapping (preferring requested spelling,
    // then opposite spelling if it avoids letter collisions like A + Bb).
    for (final useFlats in <bool>[preferFlats, !preferFlats]) {
      final steps = [for (final m in unique) diatonicIndex(m, useFlats)];
      final minStep = steps.reduce(math.min);
      final maxStep = steps.reduce(math.max);
      final distinctSteps = steps.toSet().length == unique.length;
      if (distinctSteps && (maxStep - minStep) <= 4) {
        return {
          for (var i = 0; i < unique.length; i++)
            unique[i]: (steps[i] - minStep + 1).clamp(1, 5),
        };
      }
    }

    // Chromatic fallback inside <= 7 semitones: spread cleanly across 1..5.
    if (unique.length <= 5) {
      return {
        for (var i = 0; i < unique.length; i++) unique[i]: i + 1,
      };
    }
    return {
      for (final m in unique)
        m: (1 + ((m - unique.first) * 4 / math.max(1, span)).round())
            .clamp(1, 5),
    };
  }

  // ---------------------------------------------------------------------------
  // Instrument Resolvers
  // ---------------------------------------------------------------------------

  static NoteFingeringSpec _resolvePiano(
    int midi, {
    int? fingerHint,
    bool preferFlats = false,
  }) {
    final pc = MusicTheory.posMod(midi, 12);
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
    final int? finger =
        (fingerHint != null && fingerHint >= 1 && fingerHint <= 5)
            ? fingerHint
            : null;

    final String landmark;
    final String fallbackShort;
    switch (pc) {
      case 0:
        landmark = midi == 60
            ? 'Middle C · Left of 2 black keys'
            : 'Left of 2 black keys';
        fallbackShort = 'Left of 2';
      case 1:
        landmark = '1st of 2 black keys';
        fallbackShort = '2-blk #1';
      case 2:
        landmark = 'Between 2 black keys';
        fallbackShort = 'Mid of 2';
      case 3:
        landmark = '2nd of 2 black keys';
        fallbackShort = '2-blk #2';
      case 4:
        landmark = 'Right of 2 black keys';
        fallbackShort = 'Right of 2';
      case 5:
        landmark = 'Left of 3 black keys';
        fallbackShort = 'Left of 3';
      case 6:
        landmark = '1st of 3 black keys';
        fallbackShort = '3-blk #1';
      case 7:
        landmark = 'Inside 3 black keys (left)';
        fallbackShort = '3-blk L';
      case 8:
        landmark = 'Middle of 3 black keys';
        fallbackShort = '3-blk #2';
      case 9:
        landmark = 'Inside 3 black keys (right)';
        fallbackShort = '3-blk R';
      case 10:
        landmark = '3rd of 3 black keys';
        fallbackShort = '3-blk #3';
      default:
        landmark = 'Right of 3 black keys';
        fallbackShort = 'Right of 3';
    }

    final shortBadge = finger != null ? 'RH $finger' : fallbackShort;
    final detail = finger != null ? 'Finger $finger · $landmark' : landmark;
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: detail,
      pianoFinger: finger,
      isKeyboard: true,
    );
  }

  static NoteFingeringSpec _resolveDizi(int midi, {bool preferFlats = false}) {
    final info = MusicTheory.diziFingering(midi);
    final holes = List<int>.unmodifiable((info['holes'] as List).cast<int>());
    final overblow = info['overblow'] == true;
    final jianpu = '${info['jianpu'] ?? ''}';
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);

    final closed = <int>[];
    final half = <int>[];
    for (var i = 0; i < holes.length && i < 6; i++) {
      if (holes[i] == 2) closed.add(i + 1);
      if (holes[i] == 1) half.add(i + 1);
    }

    final breathShort = overblow ? 'Overblow' : 'Gentle';
    final String holesSummary;
    final String shortCore;
    if (closed.length == 6) {
      holesSummary = 'All 6 holes closed';
      shortCore = '1–6';
    } else if (closed.isEmpty && half.isEmpty) {
      holesSummary = 'All holes open';
      shortCore = 'Open';
    } else {
      final closedRange = _formatHoleRange(closed);
      if (half.isEmpty) {
        holesSummary = closed.length == 1
            ? 'Cover hole ${closed.first}'
            : 'Cover holes $closedRange';
        shortCore = closed.length == 1 ? 'H${closed.first}' : closedRange;
      } else {
        final halfStr = half.join(',');
        holesSummary = closed.isEmpty
            ? 'Half-cover hole $halfStr'
            : 'Cover $closedRange + half $halfStr';
        shortCore =
            closed.isEmpty ? 'h$halfStr' : '$closedRange+h$halfStr';
      }
    }

    final shortBadge = overblow ? '$shortCore OB' : shortCore;
    final detail = '$holesSummary · $breathShort · Jianpu $jianpu';
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: detail,
      diziHoles: holes,
      diziOverblow: overblow,
      diziJianpu: jianpu,
    );
  }

  static String _formatHoleRange(List<int> nums) {
    if (nums.isEmpty) return '';
    if (nums.length == 1) return '${nums.first}';
    var contiguous = true;
    for (var i = 1; i < nums.length; i++) {
      if (nums[i] != nums[i - 1] + 1) {
        contiguous = false;
        break;
      }
    }
    if (contiguous) return '${nums.first}–${nums.last}';
    return nums.join(',');
  }

  static NoteFingeringSpec _resolveFlute(int midi, {bool preferFlats = false}) {
    final info = MusicTheory.fluteFingering(midi);
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
    final thumb = info['thumb'] == true;
    final left = (info['left'] as List).cast<bool>();
    final right = (info['right'] as List).cast<bool>();
    final pinky = info['pinky'] == true;
    final gs = info['left_pinky_gs'] == true;
    final footCs = info['foot_cs'] == true;
    final footC = info['foot_c'] == true;
    final highOct = info['high_oct'] == true;

    final leftIdx = [for (var i = 0; i < math.min(3, left.length); i++) if (left[i]) i + 1];
    final rightIdx = [for (var i = 0; i < math.min(3, right.length); i++) if (right[i]) i + 1];

    // Full clean key summary: e.g. `T + L1 L2 L3 · R1 + Eb`
    final leftParts = <String>[
      if (thumb) 'T',
      for (final i in leftIdx) 'L$i',
      if (gs) 'G#',
    ];
    final rightParts = <String>[
      for (final i in rightIdx) 'R$i',
      if (pinky) 'Eb',
      if (footCs) 'C#',
      if (footC) 'C',
    ];
    final String summary;
    if (leftParts.isEmpty && rightParts.isEmpty) {
      summary = 'All Open';
    } else if (leftParts.isEmpty) {
      summary = rightParts.join(' ');
    } else if (rightParts.isEmpty) {
      summary = leftParts.join(' ');
    } else {
      summary = '${leftParts.join(' ')} · ${rightParts.join(' ')}';
    }

    // Compact pill badge: collapse runs (`L1–3`, `R1–3`)
    final shortParts = <String>[];
    if (thumb) shortParts.add('T');
    if (leftIdx.isNotEmpty) shortParts.add('L${_formatHoleRange(leftIdx)}');
    if (gs) shortParts.add('G#');
    if (rightIdx.isNotEmpty) shortParts.add('R${_formatHoleRange(rightIdx)}');
    if (footCs) {
      shortParts.add('C#');
    } else if (footC) {
      shortParts.add('C');
    } else if (pinky && shortParts.length <= 2) {
      shortParts.add('Eb');
    }
    final shortBadge = shortParts.isEmpty
        ? (pinky ? 'Eb' : 'Open')
        : shortParts.join('·');

    final regTag = midi >= 84
        ? '3rd Oct · Fast air'
        : (highOct ? 'Upper · Fast air' : 'Lower · Gentle air');
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: '$summary · $regTag',
      fluteSummary: summary,
    );
  }

  static NoteFingeringSpec _resolveTrumpet(int midi) {
    final info = MusicTheory.trumpetValves(midi);
    final valvesBool = (info['valves'] as List).cast<bool>();
    final pressed = List<int>.unmodifiable([
      for (var i = 0; i < 3; i++)
        if (valvesBool[i]) i + 1,
    ]);
    final concertName = '${info['concert_name']}';
    final writtenName = '${info['written_name']}';
    final shortBadge = pressed.isEmpty ? 'Open 0' : pressed.join('–');
    final valveText =
        pressed.isEmpty ? 'Open (0 valves)' : 'Valves ${pressed.join('–')}';
    return NoteFingeringSpec(
      midi: midi,
      noteName: concertName,
      shortBadge: shortBadge,
      detail: '$valveText (Written $writtenName)',
      trumpetValves: pressed,
    );
  }

  static NoteFingeringSpec _resolveBowed(
    int midi,
    String instrumentId, {
    bool preferFlats = false,
  }) {
    final pos = MusicTheory.bowedFingerPosition(instrumentId, midi);
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
    final sName = '${pos['string_name']}';
    final finger = (pos['finger'] as num).toInt();
    final offset = (pos['semitone_offset'] as num).toInt();
    final rawLabel = '${pos['label']}';
    final cleanLabel = rawLabel.replaceAll(' ($sName)', '').trim();

    final String posTag;
    if (offset == 0) {
      posTag = 'Open 0';
    } else if (cleanLabel.startsWith('Low ')) {
      posTag = 'L$finger';
    } else if (cleanLabel.startsWith('High 2nd') ||
        cleanLabel.startsWith('High 3rd')) {
      posTag = 'H$finger';
    } else if (cleanLabel.startsWith('3rd pos')) {
      posTag = '3p·F$finger';
    } else if (cleanLabel.startsWith('4th pos')) {
      posTag = '4p·F$finger';
    } else {
      posTag = 'F$finger';
    }

    final shortBadge = offset == 0 ? '$sName·0' : '$sName·$posTag';
    final detail = offset == 0
        ? '$sName string · Open (0 fingers)'
        : '$sName string · $cleanLabel';
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: detail,
      stringName: sName,
      fretOrPosition: posTag,
    );
  }

  static NoteFingeringSpec _resolveFretted(
    int midi, {
    required List<int> openMidis,
    required List<String> stringNames,
    bool preferFlats = false,
  }) {
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
    final minOpen = openMidis.reduce(math.min);
    final maxOpen = openMidis.reduce(math.max);
    var target = midi;
    while (target < minOpen) {
      target += 12;
    }
    while (target > maxOpen + 15) {
      target -= 12;
    }

    int bestS = 0;
    int bestF = 999;
    for (var s = 0; s < openMidis.length; s++) {
      final f = target - openMidis[s];
      if (f == 0) {
        bestS = s;
        bestF = 0;
        break;
      }
      if (f > 0 && f < bestF) {
        bestS = s;
        bestF = f;
      }
    }
    if (bestF == 999) {
      bestS = 0;
      bestF = math.max(0, target - openMidis.first);
    }

    final sName = stringNames[bestS];
    final finger = bestF == 0 ? 0 : (bestF <= 4 ? bestF : ((bestF - 1) % 4) + 1);
    final fretTag = bestF == 0 ? 'Open' : 'Fr $bestF';
    final shortBadge = bestF == 0 ? '$sName·Open' : '$sName·Fr$bestF';
    final detail = bestF == 0
        ? 'Open $sName string (0)'
        : '$sName string · Fret $bestF · Finger $finger';
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: detail,
      stringName: sName,
      fretOrPosition: fretTag,
    );
  }

  static NoteFingeringSpec _resolveOtamatone(
    int midi, {
    bool preferFlats = false,
  }) {
    final noteName = MusicTheory.midiToFullName(midi, preferFlats: preferFlats);
    final int octShift;
    final String octLabel;
    if (midi < 60) {
      octShift = -12;
      octLabel = 'Low oct';
    } else if (midi > 79) {
      octShift = 12;
      octLabel = 'High oct';
    } else {
      octShift = 0;
      octLabel = 'Mid oct';
    }
    final lo = 60 + octShift;
    final hi = 79 + octShift;
    final frac = ((midi - lo) / (hi - lo)).clamp(0.0, 1.0);
    final String zone;
    if (frac < 0.34) {
      zone = 'Low';
    } else if (frac < 0.67) {
      zone = 'Mid';
    } else {
      zone = 'High';
    }
    final pct = (frac * 100).round();
    final shortBadge = '$zone stem';
    return NoteFingeringSpec(
      midi: midi,
      noteName: noteName,
      shortBadge: shortBadge,
      detail: 'Stem: $zone ($pct% · $octLabel)',
      fretOrPosition: '$zone ($pct%)',
      stemFraction: frac,
    );
  }
}
