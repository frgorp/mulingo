import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../instruments/instrument_registry.dart';
import 'staff_widget.dart';

// ==============================================================================
// Adaptive Play-Along Notation & Vocal Pitch Bar for the Global Songbook.
//
// Follows Mulingo's strict 3-tier instrument notation policy:
//  - Set-pitch (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet) AND variable
//    strings (Violin, Cello): REAL SCROLLING SHEET MUSIC on warm ivory parchment
//    (Treble / Bass / two-hand Grand Staff, key & time signatures, accidentals,
//    rests, ties, beamed eighths, ledger lines, chord symbols, honey-gold
//    playhead, A–B loop shading, 3-stage cue fading & rhythm timing pill).
//  - Singing (Voice) ONLY: deep twilight Vocal Pitch Lane (NO staff) with
//    scrolling target bars + lyrics, a prominent `NOTE: G4 (Sol)` badge and a
//    60fps rising-and-falling glowing voice pitch curve + Voice Dot.
//
// Performance: `CustomPainter(repaint: controller)` so playhead / mic updates
// repaint ONLY the canvas, never parent widgets; the widget's Ticker runs only
// while a hit flash, timing pill or voice dot is animating (zero idle frames).
// ==============================================================================

/// Shared vector-engraving helpers for the scrolling ribbon and the printed
/// Page View ([SheetPageWidget]). Events are plain maps: `beat`, `dur`|`beats`,
/// `midi`, optional `midis` (chord), `is_rest`, `chord`, `label`, `lyric`,
/// `tied_to_next`, `hit`, `missed`.
class NotationKit {
  NotationKit._();

  static const Color ink = StaffEngraving.ink;
  static const Color paper = StaffEngraving.paper;
  static const Color headerBg = Color(0xFFF4ECDC);
  static const Color missedGray = Color(0xFF9A958A);

  // --- Event helpers ------------------------------------------------------------

  static double eventDur(Map<String, dynamic> ev) {
    final d = ev['dur'] ?? ev['beats'];
    if (d is num) return d.toDouble();
    return 1.0;
  }

  static double eventBeat(Map<String, dynamic> ev) {
    final b = ev['beat'];
    return b is num ? b.toDouble() : 0.0;
  }

  static int eventMidi(Map<String, dynamic> ev, [int fallback = 60]) {
    final m = ev['midi'];
    return m is num ? m.toInt() : fallback;
  }

  static bool isRestEvent(Map<String, dynamic> ev) {
    if (ev['is_rest'] == true) return true;
    final arr = ev['midis'];
    if (arr is List && arr.isNotEmpty) return false;
    return eventMidi(ev, -1) < 0;
  }

  /// Sorted, non-negative pitches of a note or chord event (empty for rests).
  static List<int> eventMidis(Map<String, dynamic> ev) {
    if (isRestEvent(ev)) return const <int>[];
    final out = <int>[];
    final raw = ev['midis'];
    if (raw is List) {
      for (final r in raw) {
        if (r is num && r >= 0) out.add(r.toInt());
      }
    }
    if (out.isEmpty) {
      final sm = eventMidi(ev, -1);
      if (sm >= 0) out.add(sm);
    }
    out.sort();
    return out;
  }

  /// Copies events and fills missing `beat` values cumulatively from durations.
  static List<Map<String, dynamic>> normalizeEvents(List<Map<String, dynamic>> raw) {
    final out = <Map<String, dynamic>>[];
    double t = 0.0;
    for (final ev in raw) {
      final copy = Map<String, dynamic>.from(ev);
      if (copy['beat'] is! num) copy['beat'] = t;
      final d = eventDur(copy);
      t = (copy['beat'] as num).toDouble() + d.abs();
      out.add(copy);
    }
    return out;
  }

  static String resolveTimeSignature(String timeSig, int beatsPerBar) {
    final ts = timeSig.trim();
    if (ts.isEmpty) return '';
    // Default "4/4" + changed beats_per_bar (e.g. 3/4 waltz) stays visually consistent.
    if (ts == '4/4' && beatsPerBar != 4 && beatsPerBar >= 2) return '$beatsPerBar/4';
    return ts;
  }

  static int resolveBeatsPerBar(String timeSig, int beatsPerBar) {
    final ts = resolveTimeSignature(timeSig, beatsPerBar);
    if (ts == '3/4') return 3;
    if (ts == '2/4') return 2;
    if (ts == '6/8') return beatsPerBar == 4 ? 3 : math.max(2, beatsPerBar);
    return math.max(2, beatsPerBar);
  }

  static String activeClef(
      String instrumentId, List<Map<String, dynamic>> events, List<Map<String, dynamic>> lhEvents) {
    final mod = InstrumentRegistry.getModule(instrumentId);
    if (mod.supportsGrandStaff) {
      if (lhEvents.isNotEmpty) return 'grand';
      bool hasLow = false, hasHigh = false;
      for (final ev in events) {
        if (isRestEvent(ev)) continue;
        final m = eventMidi(ev);
        if (m < 60) hasLow = true;
        if (m >= 62) hasHigh = true;
      }
      if (hasLow && hasHigh) return 'grand';
      if (hasLow && !hasHigh) return 'bass';
    }
    return mod.defaultClef;
  }

  static bool isVocal(String instrumentId) =>
      MusicTheory.getNotationMode(instrumentId) == MusicTheory.notationPitchBarOnly;

  static Color levelColor(int level) => level == 1
      ? UITheme.green
      : level == 2
          ? UITheme.blue
          : level == 3
              ? UITheme.orange
              : UITheme.red;

  static String keySigHeader(String keySig) {
    final ks = MusicTheory.getKeySignatureInfo(keySig);
    final cnt = (ks['count'] as num?)?.toInt() ?? 0;
    final type = ks['type']?.toString() ?? '';
    final sym = type == 'sharp' ? ' $cnt#' : (type == 'flat' ? ' ${cnt}b' : '');
    return 'Key: ${ks['id'] ?? 'C'}$sym';
  }

  /// Resolves the engraving color for a note/rest event.
  static Color eventColor({
    required bool dimmed,
    required Color dimInk,
    required bool isHit,
    required bool isMissed,
    required bool isRest,
    required bool useColor,
    required int primaryMidi,
  }) {
    if (dimmed) return dimInk;
    if (isHit) return UITheme.greenShadow;
    if (isMissed) return missedGray;
    if (!isRest && useColor) return UITheme.darken(MusicTheory.midiToColor(primaryMidi), 0.12);
    return ink;
  }

  // --- Paint & vector delegates (single source of truth: StaffEngraving / CanvasText) --

  static Paint stroke(Color col, double w) => StaffEngraving.stroke(col, w);

  static Paint fill(Color col) => StaffEngraving.fill(col);

  static void line(Canvas c, Offset a, Offset b, Color col, double w) =>
      StaffEngraving.line(c, a, b, col, w);

  static TextPainter textPainter(String text, double fs, Color col,
          {double maxW = double.infinity, bool display = false, bool bold = true}) =>
      CanvasText.layout(text,
          size: fs,
          color: col,
          maxWidth: maxW,
          display: display,
          weight: (display || bold) ? FontWeight.w700 : FontWeight.w400);

  static double textWidth(String text, double fs, {bool display = false, bool bold = true}) =>
      CanvasText.measure(text,
              size: fs, display: display, weight: (display || bold) ? FontWeight.w700 : FontWeight.w400)
          .width;

  /// Paints single-line text anchored at [baseline] inside `[x, x + maxW]`.
  static void drawText(Canvas c, String text, double x, double baseline, double fs, Color col,
          {double maxW = double.infinity,
          TextAlign align = TextAlign.left,
          bool display = false,
          bool bold = true}) =>
      CanvasText.paintBaseline(c, text, x, baseline,
          size: fs,
          color: col,
          maxWidth: maxW,
          align: align,
          display: display,
          weight: (display || bold) ? FontWeight.w700 : FontWeight.w400);

  static void drawNoteheadOval(Canvas c, Offset center, double rx, double ry, Color col, bool filled,
          [double hollowStroke = 2.5]) =>
      StaffEngraving.drawNotehead(c, center, rx, ry, col, filled, hollowStroke);

  static void drawClefGlyph(Canvas c, double cx, double topY, double gap, String kind,
          [double w = 2.4, bool octaveDown = false]) =>
      StaffEngraving.drawClefGlyph(c, cx, topY, gap, kind, w, octaveDown);

  static void drawGrandBrace(Canvas c, double x, double topY, double botY, Color col) =>
      StaffEngraving.drawGrandBrace(c, x, topY, botY, col);

  static void drawCountIn(Canvas c, Size size, int n) {
    if (n <= 0) return;
    final r = Rect.fromLTWH(size.width * 0.5 - 95.0, size.height * 0.5 - 22.0, 190.0, 44.0);
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(10));
    c.drawRRect(rr, fill(UITheme.yellow.withValues(alpha: 0.95)));
    c.drawRRect(rr, stroke(Colors.white, 2.5));
    drawText(c, 'GET READY: $n', r.left, r.top + 29.0, 19, UITheme.textDark,
        maxW: r.width, align: TextAlign.center, display: true);
  }

  // --- Note / chord engraving ------------------------------------------------------

  static bool isDottedDur(double dur) => StaffEngraving.isDottedDuration(dur);

  static void drawStaffNote(
    Canvas c, {
    required EngraveStyle st,
    required int midi,
    required double dur,
    required String clef,
    required double nx,
    required double bottomY,
    required double gap,
    required Color col,
    required bool active,
    required String keySig,
    required bool preferFlats,
    bool skipStem = false,
    bool softHalo = false,
    bool dimmed = false,
    int displayOctaveShift = 0,
  }) {
    final int shift = clef == 'treble' ? displayOctaveShift : 0;
    final info = MusicTheory.midiToStaffStepInKey(midi + shift, clef: clef, keySig: keySig, preferFlats: preferFlats);
    final int step = (info['step'] as num).toInt();
    final String acc = info['accidental'].toString();
    final double ny = bottomY - step * (gap * 0.5);
    final Color ledgerCol = dimmed ? Color.lerp(ink, paper, 0.65)! : ink;

    if (active && !dimmed) {
      final double hr = gap * st.haloScale;
      c.drawCircle(Offset(nx, ny), hr, fill(UITheme.yellow.withValues(alpha: softHalo ? 0.22 : 0.34)));
      c.drawCircle(Offset(nx, ny), hr,
          stroke(softHalo ? UITheme.yellowShadow : UITheme.orange, softHalo ? 1.6 : 2.0));
    }
    StaffEngraving.drawLedgerLines(c, nx, bottomY, gap, step, step, ledgerCol,
        halfFactor: st.ledgerHalf, strokeW: st.ledgerW);

    final bool isWhole = dur >= 3.5;
    final bool isHollow = dur >= 1.75;
    final bool isEighth = dur <= 0.62;
    final double rx = gap * (isWhole ? st.wholeRx : st.headRx);
    final double ry = gap * st.headRy;
    drawNoteheadOval(c, Offset(nx, ny), rx, ry, col, !isHollow, st.hollowStroke);

    if (!isWhole && !skipStem) {
      final double len = gap * st.stemLen;
      if (step < 4) {
        final double sx = nx + rx * 0.88;
        final tip = Offset(sx, ny - len);
        line(c, Offset(sx, ny), tip, col, st.stemW);
        if (isEighth) StaffEngraving.drawEighthFlag(c, tip, -1.0, gap, col);
      } else {
        final double sx = nx - rx * 0.88;
        final tip = Offset(sx, ny + len);
        line(c, Offset(sx, ny), tip, col, st.stemW);
        if (isEighth) StaffEngraving.drawEighthFlag(c, tip, 1.0, gap, col);
      }
    }
    if (isDottedDur(dur)) {
      final double dotY = MusicTheory.posMod(step, 2) == 0 ? ny - gap * 0.22 : ny;
      c.drawCircle(Offset(nx + rx + (gap * 0.36).clamp(st.dotDxMin, st.dotDxMax), dotY),
          (gap * 0.17).clamp(st.dotRMin, st.dotRMax).toDouble(), fill(col));
    }
    if (acc.isNotEmpty) {
      StaffEngraving.drawAccidental(c, acc, Offset(nx - gap * st.accDx, ny), gap * st.accSize, col);
    }
  }

  static void drawStaffChord(
    Canvas c, {
    required EngraveStyle st,
    required List<int> midis,
    required double dur,
    required String clef,
    required double nx,
    required double bottomY,
    required double gap,
    required Color col,
    required bool active,
    required String keySig,
    required bool preferFlats,
    bool useColor = false,
    bool softHalo = false,
    bool dimmed = false,
    int displayOctaveShift = 0,
  }) {
    if (midis.isEmpty) return;
    final Color ledgerCol = dimmed ? Color.lerp(ink, paper, 0.65)! : ink;
    final bool isWhole = dur >= 3.5;
    final bool isHollow = dur >= 1.75;
    final bool isEighth = dur <= 0.62;
    final double rx = gap * (isWhole ? st.wholeRx : st.headRx);
    final double ry = gap * st.headRy;
    final int shift = clef == 'treble' ? displayOctaveShift : 0;

    final steps = <int>[];
    final accs = <String>[];
    int minStep = 999, maxStep = -999;
    double sum = 0.0;
    for (final m in midis) {
      final info = MusicTheory.midiToStaffStepInKey(m + shift, clef: clef, keySig: keySig, preferFlats: preferFlats);
      final int s = (info['step'] as num).toInt();
      steps.add(s);
      accs.add(info['accidental'].toString());
      minStep = math.min(minStep, s);
      maxStep = math.max(maxStep, s);
      sum += s;
    }
    final bool stemUp = sum / steps.length < 4.0;
    double nyOf(int s) => bottomY - s * (gap * 0.5);

    if (active && !dimmed) {
      final double y0 = nyOf(steps.first), y1 = nyOf(steps.last);
      final double hr = math.max(gap * 1.15, (y0 - y1).abs() * 0.5 + gap * 0.7);
      c.drawCircle(Offset(nx, (y0 + y1) * 0.5), hr, fill(UITheme.yellow.withValues(alpha: softHalo ? 0.18 : 0.28)));
    }
    StaffEngraving.drawLedgerLines(c, nx, bottomY, gap, minStep, maxStep, ledgerCol, strokeW: st.ledgerW);

    int prevStep = -999;
    bool prevShifted = false;
    int accSlot = 0;
    int lastAccStep = -999;
    for (int i = 0; i < steps.length; i++) {
      final int s = steps[i];
      final double ny = nyOf(s);
      final Color headCol = useColor ? UITheme.darken(MusicTheory.midiToColor(midis[i]), 0.12) : col;
      double headX = nx;
      if (s == prevStep + 1 && !prevShifted) {
        headX = nx + (stemUp ? rx * 1.72 : -rx * 1.72);
        prevShifted = true;
      } else {
        prevShifted = false;
      }
      prevStep = s;
      drawNoteheadOval(c, Offset(headX, ny), rx, ry, headCol, !isHollow, st.hollowStroke);
      if (isDottedDur(dur)) {
        final double dotY = MusicTheory.posMod(s, 2) == 0 ? ny - gap * 0.22 : ny;
        c.drawCircle(Offset(math.max(nx, headX) + rx + (gap * 0.36).clamp(st.dotDxMin, st.dotDxMax), dotY),
            (gap * 0.16).clamp(st.dotRMin, st.dotRMax).toDouble(), fill(headCol));
      }
      final acc = accs[i];
      if (acc.isNotEmpty) {
        accSlot = (s - lastAccStep).abs() < 4 ? accSlot + 1 : 0;
        lastAccStep = s;
        final double ax = nx - gap * (st.accDx + accSlot * 0.84);
        StaffEngraving.drawAccidental(c, acc, Offset(ax, ny), gap * (st.accSize - 0.04), headCol);
      }
    }

    if (!isWhole) {
      final Color stemCol = useColor ? ink : col;
      double len = gap * (st.stemLen - 0.2);
      if (!stemUp && minStep <= 2) len = gap * 1.95;
      final double yBot = nyOf(minStep), yTop = nyOf(maxStep);
      if (stemUp) {
        final double sx = nx + rx * 0.88;
        final tip = Offset(sx, yTop - len);
        line(c, Offset(sx, yBot), tip, stemCol, st.stemW);
        if (isEighth) StaffEngraving.drawEighthFlag(c, tip, -1.0, gap, stemCol);
      } else {
        final double sx = nx - rx * 0.88;
        final tip = Offset(sx, yBot + len);
        line(c, Offset(sx, yTop), tip, stemCol, st.stemW);
        if (isEighth) StaffEngraving.drawEighthFlag(c, tip, 1.0, gap, stemCol);
      }
    }
  }

  /// Draws a single [EngravedItem] (rest, chord, or single note) onto [c].
  static void drawEventGlyph(
    Canvas c,
    EngravedItem it, {
    required EngraveStyle st,
    required double gap,
    required String keySig,
    required bool preferFlats,
    required bool softHalo,
    required bool dimmed,
    bool useColor = false,
    int displayOctaveShift = 0,
    double restHaloScale = 1.05,
    double restHaloAlpha = 0.28,
  }) {
    if (it.isRest) {
      if (it.isCur) {
        c.drawCircle(Offset(it.nx, it.topY + gap * 2.0), gap * restHaloScale,
            fill(UITheme.yellow.withValues(alpha: restHaloAlpha)));
      }
      StaffEngraving.drawRest(c, it.dur, it.nx, it.topY, gap, it.col);
      return;
    }
    if (it.midis.length >= 2) {
      final bool perNoteColor = useColor && !dimmed && !it.isHit && it.ev['missed'] != true;
      drawStaffChord(c,
          st: st,
          midis: it.midis,
          dur: it.dur,
          clef: it.clef,
          nx: it.nx,
          bottomY: it.bottomY,
          gap: gap,
          col: it.col,
          active: it.isCur,
          keySig: keySig,
          preferFlats: preferFlats,
          useColor: perNoteColor,
          softHalo: softHalo,
          dimmed: dimmed,
          displayOctaveShift: displayOctaveShift);
    } else {
      drawStaffNote(c,
          st: st,
          midi: it.midi,
          dur: it.dur,
          clef: it.clef,
          nx: it.nx,
          bottomY: it.bottomY,
          gap: gap,
          col: it.col,
          active: it.isCur,
          keySig: keySig,
          preferFlats: preferFlats,
          skipStem: it.beamed,
          softHalo: softHalo,
          dimmed: dimmed,
          displayOctaveShift: displayOctaveShift);
    }
  }

  /// Resolves the Guided-mode note label under the staff, respecting key flats/sharps.
  static String guidedNoteLabel(EngravedItem it, {required String keySig, required bool keyFlats}) {
    final String txt = (it.ev['label'] ?? '').toString();
    if (txt.isEmpty || ((keyFlats || keySig != 'C') && txt == MusicTheory.midiToFullName(it.midi))) {
      return it.dispName;
    }
    return txt;
  }

  /// Groups adjacent visible single eighth notes (same staff, bar, beat-group
  /// and system) into beam groups of 2–4 and unifies their stem direction.
  static List<List<int>> computeBeamGroups(List<EngravedItem> items, int bpb, String resolvedTs) {
    final groups = <List<int>>[];
    final double span = bpb == 4 ? 2.0 : (resolvedTs == '6/8' ? 1.5 : 1.0);
    bool ok(EngravedItem it) => it.visible && !it.isRest && it.dur <= 0.55 && it.midis.length == 1;
    int g = 0;
    while (g < items.length) {
      final first = items[g];
      if (!ok(first)) {
        g++;
        continue;
      }
      final grp = <int>[g];
      final int barFirst = (first.beat / bpb).floor();
      final int subFirst = (MusicTheory.fposMod(first.beat, bpb.toDouble()) / span).floor();
      double prevEnd = first.beat + first.dur;
      int k = g + 1;
      while (k < items.length && grp.length < 4) {
        final nxt = items[k];
        if (!ok(nxt)) break;
        final int barN = (nxt.beat / bpb).floor();
        final int subN = (MusicTheory.fposMod(nxt.beat, bpb.toDouble()) / span).floor();
        if (nxt.clef != first.clef || barN != barFirst || subN != subFirst || nxt.sysIdx != first.sysIdx) break;
        if ((nxt.beat - prevEnd).abs() > 0.08) break;
        grp.add(k);
        prevEnd = nxt.beat + nxt.dur;
        k++;
      }
      if (grp.length >= 2) {
        double sum = 0.0;
        for (final gi in grp) {
          sum += items[gi].step;
        }
        final double dir = sum / grp.length < 4.0 ? -1.0 : 1.0;
        for (final gi in grp) {
          items[gi].beamed = true;
          items[gi].stemDir = dir;
        }
        groups.add(grp);
        g = k;
      } else {
        g++;
      }
    }
    return groups;
  }

  static void drawBeamGroups(Canvas c, List<EngravedItem> items, List<List<int>> groups, double gap,
      {required double baseLen,
      required double minLen,
      required double maxDy,
      required double stemW,
      required double beamMin,
      required double beamMax,
      Color fallback = ink}) {
    for (final grp in groups) {
      final first = items[grp.first];
      final last = items[grp.last];
      final double dir = first.stemDir;
      final double rx = gap * 0.54;
      double sxOf(EngravedItem it) => it.nx + (-dir) * rx * 0.88;
      final double sxFirst = sxOf(first), sxLast = sxOf(last);
      double t0 = first.ny + dir * gap * baseLen;
      double t1 = last.ny + dir * gap * baseLen;
      final double mdy = gap * maxDy;
      if ((t1 - t0).abs() > mdy) {
        final double mid = (t0 + t1) * 0.5;
        final double sgn = t1 > t0 ? 1.0 : -1.0;
        t0 = mid - sgn * mdy * 0.5;
        t1 = mid + sgn * mdy * 0.5;
      }
      final double spanX = math.max(1.0, sxLast - sxFirst);
      double beamY(double sx) => t0 + (t1 - t0) * ((sx - sxFirst) / spanX).clamp(0.0, 1.0);
      double shift = 0.0;
      for (final gi in grp) {
        final it = items[gi];
        final double by = beamY(sxOf(it));
        shift = dir < 0
            ? math.max(shift, by - (it.ny - gap * minLen))
            : math.max(shift, (it.ny + gap * minLen) - by);
      }
      if (shift > 0.0) {
        t0 += dir * shift;
        t1 += dir * shift;
      }
      bool same = true;
      for (final gi in grp) {
        final it = items[gi];
        if (it.col != first.col) same = false;
        final double sx = sxOf(it);
        line(c, Offset(sx, it.ny), Offset(sx, beamY(sx)), it.col, stemW);
      }
      StaffEngraving.drawBeamQuad(c, Offset(sxFirst, t0), Offset(sxLast, t1),
          (gap * 0.34).clamp(beamMin, beamMax).toDouble(), dir, same ? first.col : fallback);
    }
  }
}

/// Size/weight knobs so the scrolling ribbon and printed page share one engraver.
class EngraveStyle {
  const EngraveStyle({
    this.headRx = 0.54,
    this.wholeRx = 0.62,
    this.headRy = 0.40,
    this.stemLen = 2.85,
    this.stemW = 2.0,
    this.ledgerHalf = 0.92,
    this.ledgerW = 1.6,
    this.haloScale = 1.15,
    this.hollowStroke = 2.5,
    this.accDx = 1.15,
    this.accSize = 1.02,
    this.dotDxMin = 3.8,
    this.dotDxMax = 5.5,
    this.dotRMin = 1.9,
    this.dotRMax = 2.6,
  });

  final double headRx, wholeRx, headRy, stemLen, stemW, ledgerHalf, ledgerW, haloScale, hollowStroke;
  final double accDx, accSize, dotDxMin, dotDxMax, dotRMin, dotRMax;

  static const EngraveStyle ribbon = EngraveStyle();
  static const EngraveStyle ribbonMobile =
      EngraveStyle(headRx: 0.60, wholeRx: 0.68, headRy: 0.45, stemW: 2.3);
  static const EngraveStyle page = EngraveStyle(
    stemLen: 2.75,
    stemW: 1.8,
    ledgerHalf: 0.90,
    ledgerW: 1.4,
    haloScale: 1.12,
    hollowStroke: 2.2,
    accDx: 1.12,
    accSize: 1.0,
    dotDxMin: 3.0,
    dotDxMax: 4.8,
    dotRMin: 1.6,
    dotRMax: 2.3,
  );
}

/// Pre-computed per-event engraving metadata (so beams & ties inspect neighbours).
class EngravedItem {
  EngravedItem({
    required this.idx,
    required this.ev,
    required this.beat,
    required this.dur,
    required this.nx,
    required this.ny,
    required this.visible,
    required this.isRest,
    required this.midis,
    required this.step,
    required this.dispName,
    required this.clef,
    required this.topY,
    required this.bottomY,
    required this.col,
    required this.isCur,
    required this.isHit,
    this.bar = 0,
    this.sysIdx = 0,
  }) : stemDir = step < 4 ? -1.0 : 1.0;

  final int idx;
  final Map<String, dynamic> ev;
  final double beat;
  final double dur;
  final double nx;
  final double ny;
  final bool visible;
  final bool isRest;
  final List<int> midis;
  final int step;
  final String dispName;
  final String clef;
  final double topY;
  final double bottomY;
  final Color col;
  final bool isCur;
  final bool isHit;
  final int bar;
  final int sysIdx;
  bool beamed = false;
  double stemDir;

  int get midi => midis.isEmpty ? -1 : midis.first;
  bool get tiedToNext => ev['tied_to_next'] == true;
}

/// Layout metrics of the play-along ribbon for a given canvas size.
class PlayAlongMetrics {
  const PlayAlongMetrics({
    required this.isNarrow,
    required this.topStripH,
    required this.leftW,
    required this.staffLeft,
    required this.staffRight,
    required this.trackX,
    required this.trackW,
    required this.leadInBeats,
    required this.visibleBeats,
    required this.pxPerBeat,
  });

  final bool isNarrow;
  final double topStripH;
  final double leftW;
  final double staffLeft;
  final double staffRight;
  final double trackX;
  final double trackW;
  final double leadInBeats;
  final double visibleBeats;
  final double pxPerBeat;

  double get futureBeats => math.max(1.5, visibleBeats - leadInBeats);
  double get hitX => trackX + pxPerBeat * leadInBeats;
}

// ==============================================================================
// CONTROLLER
// ==============================================================================

/// Drives [SongPlayAlongWidget] (and optionally [SheetPageWidget]). Feed the
/// beat / mic frames here; only the canvas repaints.
class SongPlayAlongController extends ChangeNotifier {
  SongPlayAlongController({
    String instrumentId = MusicTheory.instrumentPiano,
    int displayOctaveShift = 0,
  })  : _instrumentId = instrumentId,
        _displayOctaveShift = displayOctaveShift;

  static const double timingPillSec = 1.1;
  static const int maxTrail = 72;
  static const double narrowBreakpoint = 560.0;

  String _instrumentId;
  List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> _lhEvents = [];
  int _activeIdx = 0;
  double _currentBeat = 0.0;
  int _beatsPerBar = 4;
  bool _isRunning = false;
  bool _waitMode = true;
  bool _hideCues = false;
  bool _colorNotes = true;
  int _cueStage = 0;
  String _keySignature = 'C';
  String _timeSignature = '4/4';
  bool _preferFlats = false;
  int _displayOctaveShift = 0;
  int _levelNum = 1;
  String _cultureText = '';
  int _hits = 0;
  int _combo = 0;
  int _countInNum = 0;
  String _handFocus = 'both';
  int _loopStartBar = -1;
  int _loopEndBar = -1;

  double _hitFlash = 0.0;
  String _timingLabel = '';
  Color _timingColor = UITheme.green;
  double _timingTimer = 0.0;

  Map<String, dynamic> _livePitch = const {};
  final List<PitchTrailPoint> _trail = [];
  double _smoothVoiceMidi = -1.0;
  double _targetVoiceMidi = -1.0;
  double _voiceAlpha = 0.0;
  double _voicePulse = 0.0;
  double _sinceFeed = 0.0;
  bool _liveDetected = false;

  Object? _tickDriver;

  /// Set by the painter (`sheet` / `vocal`) — handy for tests & debugging.
  String debugLastPaintedMode = '';

  // --- Getters ---------------------------------------------------------------------
  String get instrumentId => _instrumentId;
  List<Map<String, dynamic>> get events => _events;
  List<Map<String, dynamic>> get lhEvents => _lhEvents;
  int get activeIdx => _activeIdx;
  double get currentBeat => _currentBeat;
  int get beatsPerBar => _beatsPerBar;
  bool get isRunning => _isRunning;
  bool get waitMode => _waitMode;
  bool get hideCues => _hideCues;
  bool get colorNotes => _colorNotes;
  int get cueStage => _cueStage;
  String get keySignature => _keySignature;
  String get timeSignature => _timeSignature;
  bool get preferFlats => _preferFlats;

  /// Optional semitone shift applied to rendered Treble staff vertical positions
  /// (e.g., `+12` for Guitar 8vb Treble clef) while keeping sounding names intact.
  int get displayOctaveShift => _displayOctaveShift;
  int get levelNum => _levelNum;
  String get cultureText => _cultureText;
  int get hits => _hits;
  int get combo => _combo;
  int get countInNum => _countInNum;
  String get handFocus => _handFocus;
  int get loopStartBar => _loopStartBar;
  int get loopEndBar => _loopEndBar;
  double get hitFlash => _hitFlash;
  double get voiceAlpha => _voiceAlpha;
  double get smoothVoiceMidi => _smoothVoiceMidi;
  Map<String, dynamic> get livePitch => _livePitch;
  List<PitchTrailPoint> get pitchTrail => List.unmodifiable(_trail);
  bool get isVocal => NotationKit.isVocal(_instrumentId);
  bool get hasValidLoop => _loopStartBar >= 0 && _loopEndBar >= _loopStartBar;

  String get resolvedTimeSignature => NotationKit.resolveTimeSignature(_timeSignature, _beatsPerBar);
  int get resolvedBeatsPerBar => NotationKit.resolveBeatsPerBar(_timeSignature, _beatsPerBar);
  String get activeClef => NotationKit.activeClef(_instrumentId, _events, _lhEvents);

  int get effectiveCueStage => _hideCues ? 2 : _cueStage.clamp(0, 2);

  /// Beat used for the scroll position (wait mode freezes on the active note).
  double get displayBeat {
    if (_waitMode && _activeIdx >= 0 && _activeIdx < _events.length) {
      return NotationKit.eventBeat(_events[_activeIdx]);
    }
    return _currentBeat;
  }

  String get timingFeedbackLabel => _timingTimer > 0.0 ? _timingLabel : '';
  Color get timingFeedbackColor => _timingColor;
  double get timingTimer => _timingTimer;

  // --- Setters ---------------------------------------------------------------------
  set activeIdx(int v) {
    if (_activeIdx == v) return;
    _activeIdx = v;
    notifyListeners();
  }

  set currentBeat(double v) {
    if (_currentBeat == v) return;
    _currentBeat = v;
    notifyListeners();
  }

  set beatsPerBar(int v) {
    if (_beatsPerBar == v) return;
    _beatsPerBar = v;
    notifyListeners();
  }

  set isRunning(bool v) {
    if (_isRunning == v) return;
    _isRunning = v;
    notifyListeners();
  }

  set waitMode(bool v) {
    if (_waitMode == v) return;
    _waitMode = v;
    notifyListeners();
  }

  set hideCues(bool v) {
    if (_hideCues == v) return;
    _hideCues = v;
    notifyListeners();
  }

  set colorNotes(bool v) {
    if (_colorNotes == v) return;
    _colorNotes = v;
    notifyListeners();
  }

  set keySignature(String v) {
    if (_keySignature == v) return;
    _keySignature = v;
    notifyListeners();
  }

  set timeSignature(String v) {
    if (_timeSignature == v) return;
    _timeSignature = v;
    notifyListeners();
  }

  set preferFlats(bool v) {
    if (_preferFlats == v) return;
    _preferFlats = v;
    notifyListeners();
  }

  set displayOctaveShift(int v) {
    if (_displayOctaveShift == v) return;
    _displayOctaveShift = v;
    notifyListeners();
  }

  set levelNum(int v) {
    if (_levelNum == v) return;
    _levelNum = v;
    notifyListeners();
  }

  set cultureText(String v) {
    if (_cultureText == v) return;
    _cultureText = v;
    notifyListeners();
  }

  set hits(int v) {
    if (_hits == v) return;
    _hits = v;
    notifyListeners();
  }

  set combo(int v) {
    if (_combo == v) return;
    _combo = v;
    notifyListeners();
  }

  set countInNum(int v) {
    if (_countInNum == v) return;
    _countInNum = v;
    notifyListeners();
  }


  /// `both` | `rh` | `lh` — dims the inactive hand on two-hand Grand Staff.
  set handFocus(String v) {
    final m = v.trim().toLowerCase();
    final norm = (m == 'rh' || m == 'lh') ? m : 'both';
    if (_handFocus == norm) return;
    _handFocus = norm;
    notifyListeners();
  }

  /// Advances the playhead (and optionally the active note) in one repaint.
  void setPlayhead(double beat, {int? activeIdx}) {
    _currentBeat = beat;
    if (activeIdx != null) _activeIdx = activeIdx;
    notifyListeners();
  }

  void setStats({int? hits, int? combo, int? levelNum, String? cultureText}) {
    if (hits != null) _hits = hits;
    if (combo != null) _combo = combo;
    if (levelNum != null) _levelNum = levelNum;
    if (cultureText != null) _cultureText = cultureText;
    notifyListeners();
  }

  /// Loads a song (events are copied; missing `beat`s are filled cumulatively).
  void setSong({
    required List<Map<String, dynamic>> events,
    List<Map<String, dynamic>> lhEvents = const [],
    String keySignature = 'C',
    String timeSignature = '4/4',
    int beatsPerBar = 4,
    bool preferFlats = false,
    int? displayOctaveShift,
    int? levelNum,
    String? cultureText,
  }) {
    _events = NotationKit.normalizeEvents(events);
    _lhEvents = NotationKit.normalizeEvents(lhEvents);
    _keySignature = keySignature;
    _timeSignature = timeSignature;
    _beatsPerBar = beatsPerBar;
    _preferFlats = preferFlats;
    if (displayOctaveShift != null) _displayOctaveShift = displayOctaveShift;
    if (levelNum != null) _levelNum = levelNum;
    if (cultureText != null) _cultureText = cultureText;
    _activeIdx = 0;
    _currentBeat = 0.0;
    _hits = 0;
    _combo = 0;
    notifyListeners();
  }

  void setInstrument(String id) {
    _instrumentId = id;
    _trail.clear();
    _smoothVoiceMidi = -1.0;
    _targetVoiceMidi = -1.0;
    _voiceAlpha = 0.0;
    _liveDetected = false;
    notifyListeners();
  }

  /// 0 = Guided (colors + labels), 1 = Bridge (black ink), 2 = Sight-Read.
  void setCueStage(int stage) {
    _cueStage = stage.clamp(0, 2);
    _colorNotes = _cueStage == 0;
    _hideCues = _cueStage >= 2;
    notifyListeners();
  }

  void setLoopBars(int startBar, int endBar) {
    if (startBar < 0 || endBar < 0) {
      clearLoop();
      return;
    }
    _loopStartBar = math.min(startBar, endBar);
    _loopEndBar = math.max(startBar, endBar);
    notifyListeners();
  }

  void clearLoop() {
    _loopStartBar = -1;
    _loopEndBar = -1;
    notifyListeners();
  }

  void markHit(int idx, {bool lh = false}) {
    final list = lh ? _lhEvents : _events;
    if (idx < 0 || idx >= list.length) return;
    list[idx]['hit'] = true;
    list[idx]['missed'] = false;
    notifyListeners();
  }

  void markMissed(int idx, {bool lh = false}) {
    final list = lh ? _lhEvents : _events;
    if (idx < 0 || idx >= list.length) return;
    list[idx]['missed'] = true;
    notifyListeners();
  }

  /// Clears hit/missed flags (e.g. on restart or A–B loop wrap).
  void resetMarks() {
    for (final ev in _events) {
      ev.remove('hit');
      ev.remove('missed');
    }
    for (final ev in _lhEvents) {
      ev.remove('hit');
      ev.remove('missed');
    }
    notifyListeners();
  }

  /// Repaint after mutating [events] maps directly.
  void refresh() => notifyListeners();

  void triggerHit() {
    _hitFlash = 1.0;
    notifyListeners();
  }

  /// Brief floating timing pill (`ON BEAT!`, `EARLY`, `LATE`) that fades out.
  void showTimingFeedback(String label, Color color) {
    _timingLabel = label;
    _timingColor = color;
    _timingTimer = label.isEmpty ? 0.0 : timingPillSec;
    notifyListeners();
  }

  /// Shorthand alias for [showTimingFeedback].
  void triggerTimingFeedback(String label, Color color) => showTimingFeedback(label, color);

  int? get activeTargetMidi {
    if (_events.isEmpty) return null;
    final ev = _events[_activeIdx.clamp(0, _events.length - 1)];
    if (NotationKit.isRestEvent(ev)) return null;
    return NotationKit.eventMidi(ev);
  }

  static int _pitchDir(double mf, int target) {
    double cmp = mf;
    while (cmp < target - 6.0) {
      cmp += 12.0;
    }
    while (cmp > target + 6.0) {
      cmp -= 12.0;
    }
    return cmp < target ? -1 : 1;
  }

  /// Feeds a mic frame (`detected`, `midi_float`, `full_name`, ...).
  void feedLivePitch(Map<String, dynamic> info) {
    _livePitch = info;
    _sinceFeed = 0.0;
    if (!isVocal) return;
    final bool det = info['detected'] == true;
    final double mf = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    _liveDetected = det && mf >= 0.0;
    bool onT = false;
    int dir = 0;
    if (_liveDetected) {
      if (_smoothVoiceMidi < 0.0 || _voiceAlpha < 0.06 || (mf - _smoothVoiceMidi).abs() > 6.5) {
        _smoothVoiceMidi = mf;
      } else {
        _smoothVoiceMidi = _smoothVoiceMidi + (mf - _smoothVoiceMidi) * 0.58;
      }
      _targetVoiceMidi = mf;
      _voiceAlpha = 1.0;
      final tm = activeTargetMidi;
      if (tm != null) {
        onT = MusicTheory.pitchMatchesTarget(mf, tm, toleranceCents: 42.0, allowOctaveEquiv: true);
        if (!onT) dir = _pitchDir(mf, tm);
      }
    }
    _trail.add(PitchTrailPoint(_liveDetected, _liveDetected ? _smoothVoiceMidi : -1.0, onT, dir));
    if (_trail.length > maxTrail) _trail.removeAt(0);
    notifyListeners();
  }

  // --- Animation (ticked by the owning widget only while needed) -------------------
  bool get _voiceActive => _liveDetected && _targetVoiceMidi >= 0.0;

  bool get isAnimating =>
      _hitFlash > 0.0 || _timingTimer > 0.0 || (isVocal && (_voiceActive || _voiceAlpha > 0.0));

  bool attachTickDriver(Object owner) {
    _tickDriver ??= owner;
    return identical(_tickDriver, owner);
  }

  void detachTickDriver(Object owner) {
    if (identical(_tickDriver, owner)) _tickDriver = null;
  }

  bool isTickDriver(Object owner) => _tickDriver == null || identical(_tickDriver, owner);

  void tick(double dt) {
    if (!isAnimating) return;
    _voicePulse += dt;
    if (_hitFlash > 0.0) _hitFlash = math.max(0.0, _hitFlash - dt * 3.5);
    if (_timingTimer > 0.0) _timingTimer = math.max(0.0, _timingTimer - dt);
    if (isVocal) {
      _sinceFeed += dt;
      if (_liveDetected && _sinceFeed > 0.35) _liveDetected = false; // stale mic = silence
      if (_voiceActive) {
        _smoothVoiceMidi += (_targetVoiceMidi - _smoothVoiceMidi) * (dt * 20.0).clamp(0.0, 1.0);
        _voiceAlpha = math.min(1.0, _voiceAlpha + dt * 12.0);
      } else if (_voiceAlpha > 0.0) {
        _voiceAlpha = math.max(0.0, _voiceAlpha - dt * 2.6);
      }
    }
    notifyListeners();
  }

  double get voicePulse => _voicePulse;

  /// Computes responsive layout metrics for a canvas of [size].
  PlayAlongMetrics layoutMetrics(Size size) {
    final double w = size.width;
    final bool narrow = w < narrowBreakpoint;
    final bool mob = w < 520.0;
    if (isVocal) {
      final double topH = narrow ? (mob ? 36.0 : 30.0) : 0.0;
      final double leftW = narrow ? 0.0 : 172.0;
      final double trackX = narrow ? 8.0 : leftW;
      final double trackW = math.max(140.0, w - trackX - (narrow ? 8.0 : 12.0));
      final double leadIn = narrow ? 0.85 : 1.45;
      final double vis =
          narrow ? (trackW / 82.0).clamp(3.15, 4.4).toDouble() : math.min(7.5, math.max(4.4, trackW / 74.0));
      return PlayAlongMetrics(
        isNarrow: narrow,
        topStripH: topH,
        leftW: leftW,
        staffLeft: trackX,
        staffRight: trackX + trackW,
        trackX: trackX,
        trackW: trackW,
        leadInBeats: leadIn,
        visibleBeats: vis,
        pxPerBeat: trackW / math.max(1.0, vis),
      );
    }
    final double topH = narrow ? (mob ? 28.0 : 24.0) : 0.0;
    final double leftW = narrow ? 0.0 : 146.0;
    final double staffLeft = narrow ? 10.0 : leftW + 14.0;
    final double staffRight = w - (narrow ? 8.0 : 16.0);
    final int ksCount = (MusicTheory.getKeySignatureInfo(_keySignature)['count'] as num?)?.toInt() ?? 0;
    final String ts = resolvedTimeSignature;
    final bool hasTs = ts.isNotEmpty && ts.contains('/');
    double clefZone;
    if (narrow) {
      final double ksW = ksCount > 0 ? ksCount * 7.2 + 3.0 : 0.0;
      clefZone = math.min(74.0, 32.0 + ksW + (hasTs ? 18.0 : 0.0));
    } else {
      final double ksW = ksCount > 0 ? ksCount * 11.0 + 5.0 : 0.0;
      clefZone = 46.0 + ksW + (hasTs ? 24.0 : 0.0);
    }
    final double trackX = staffLeft + clefZone;
    final double trackW = math.max(140.0, staffRight - trackX);
    final double leadIn = narrow ? 0.45 : 0.95;
    double vis =
        narrow ? (trackW / 84.0).clamp(2.95, 3.65).toDouble() : math.min(7.5, math.max(4.2, trackW / 74.0));
    double ppb = trackW / math.max(1.0, vis);
    // Narrow phones keep eighth notes >= 34px apart.
    if (narrow && ppb < 72.0) {
      ppb = 72.0;
      vis = trackW / ppb;
    }
    return PlayAlongMetrics(
      isNarrow: narrow,
      topStripH: topH,
      leftW: leftW,
      staffLeft: staffLeft,
      staffRight: staffRight,
      trackX: trackX,
      trackW: trackW,
      leadInBeats: leadIn,
      visibleBeats: vis,
      pxPerBeat: ppb,
    );
  }

  /// Suggested canvas height for the current instrument/clef at [width].
  double preferredHeight(double width) {
    final bool narrow = width < narrowBreakpoint;
    if (isVocal) return narrow ? 200.0 : 180.0;
    final String clef = activeClef;
    if (clef == 'grand') return narrow ? 214.0 : 200.0;
    return narrow ? 168.0 : 172.0;
  }
}

/// One sample of the live voice pitch trail.
class PitchTrailPoint {
  const PitchTrailPoint(this.detected, this.midi, this.onTarget, this.dir);
  final bool detected;
  final double midi;
  final bool onTarget;
  final int dir;
}

// ==============================================================================
// WIDGET
// ==============================================================================

class SongPlayAlongWidget extends StatefulWidget {
  const SongPlayAlongWidget({super.key, required this.controller, this.height});

  final SongPlayAlongController controller;

  /// Fixed canvas height; defaults to [SongPlayAlongController.preferredHeight].
  final double? height;

  @override
  State<SongPlayAlongWidget> createState() => _SongPlayAlongWidgetState();
}

class _SongPlayAlongWidgetState extends State<SongPlayAlongWidget> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  String _lastMode = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _lastMode = _modeKey();
    _onChanged();
  }

  @override
  void didUpdateWidget(covariant SongPlayAlongWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      oldWidget.controller.detachTickDriver(this);
      widget.controller.addListener(_onChanged);
      _onChanged();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.controller.detachTickDriver(this);
    _ticker.dispose();
    super.dispose();
  }

  String _modeKey() {
    final c = widget.controller;
    return c.isVocal ? 'v' : c.activeClef;
  }

  void _onChanged() {
    final c = widget.controller;
    // Rebuild only when the preferred height may change (instrument / clef swap).
    final mk = _modeKey();
    if (mk != _lastMode) {
      _lastMode = mk;
      if (mounted && widget.height == null) setState(() {});
    }
    if (c.isAnimating && !_ticker.isActive && c.attachTickDriver(this)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final c = widget.controller;
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _last = elapsed;
    if (c.isTickDriver(this)) c.tick(dt);
    if (!c.isAnimating && _ticker.isActive) {
      _ticker.stop();
      c.detachTickDriver(this);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double w = constraints.hasBoundedWidth ? constraints.maxWidth : 360.0;
      double h = widget.height ?? widget.controller.preferredHeight(w);
      if (constraints.hasBoundedHeight) h = math.min(h, constraints.maxHeight);
      return RepaintBoundary(
        child: SizedBox(
          width: w,
          height: h,
          child: CustomPaint(painter: _PlayAlongPainter(widget.controller)),
        ),
      );
    });
  }
}

// ==============================================================================
// PAINTER
// ==============================================================================

class _StaffGeom {
  _StaffGeom({
    required this.clef,
    required this.isGrand,
    required this.topSingle,
    required this.botSingle,
    required this.topT,
    required this.botT,
    required this.topB,
    required this.botB,
    required this.trackX,
    required this.staffRight,
    required this.hitX,
    required this.displayBeat,
    required this.ppb,
    required this.gap,
    required this.bpb,
    required this.ts,
    required this.chordY,
    required this.labelY,
    required this.isNarrow,
    required this.isMob,
  });

  final String clef;
  final bool isGrand;
  final double topSingle, botSingle, topT, botT, topB, botB;
  final double trackX, staffRight, hitX, displayBeat, ppb, gap;
  final int bpb;
  final String ts;
  final double chordY, labelY;
  final bool isNarrow, isMob;
}

class _PlayAlongPainter extends CustomPainter {
  _PlayAlongPainter(this.c) : super(repaint: c);

  final SongPlayAlongController c;

  static const Color _ink = NotationKit.ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 2 || size.height < 2) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (c.isVocal) {
      c.debugLastPaintedMode = 'vocal';
      _paintVocal(canvas, size);
    } else {
      c.debugLastPaintedMode = 'sheet';
      _paintSheet(canvas, size);
    }
    canvas.restore();
  }

  // --- Timing pill -------------------------------------------------------------------
  void _drawTimingPill(Canvas canvas, double rightX, double centerY, double fs, double maxW) {
    final double t = c.timingTimer;
    final String label = c.timingFeedbackLabel;
    if (t <= 0.0 || label.isEmpty) return;
    final double fade = (t / 0.3).clamp(0.0, 1.0);
    final double pop = ((SongPlayAlongController.timingPillSec - t) / 0.12).clamp(0.0, 1.0);
    final double pillW = math.min(maxW, NotationKit.textWidth(label, fs) + 18.0);
    final double pillH = fs + 10.0 + 2.0 * pop;
    final r = Rect.fromLTWH(rightX - pillW, centerY - pillH * 0.5, pillW, pillH);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(pillH * 0.5));
    final col = c.timingFeedbackColor;
    canvas.drawRRect(rr, NotationKit.fill(col.withValues(alpha: 0.94 * fade)));
    canvas.drawRRect(rr, NotationKit.stroke(Colors.white.withValues(alpha: 0.85 * fade), 2.0));
    NotationKit.drawText(canvas, label, r.left, r.center.dy + fs * 0.36, fs, Colors.white.withValues(alpha: fade),
        maxW: r.width, align: TextAlign.center);
  }

  // ==============================================================================
  // 1. SCROLLING SHEET MUSIC (all non-voice instruments)
  // ==============================================================================
  void _paintSheet(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = NotationKit.paper);

    final m = c.layoutMetrics(size);
    final bool narrow = m.isNarrow;
    final bool mob = w < 520.0;
    final double topStripH = m.topStripH;
    final double leftW = m.leftW;
    final Color lvl = NotationKit.levelColor(c.levelNum);
    final String clef = c.activeClef;
    final int eff = c.effectiveCueStage;
    final bool useColor = c.colorNotes && eff == 0;
    final bool showLabels = eff == 0;
    final String ts = c.resolvedTimeSignature;
    final bool hasTs = ts.isNotEmpty && ts.contains('/');
    const Color strip = NotationKit.headerBg;

    if (narrow) {
      canvas.drawRect(Rect.fromLTWH(3, 3, w - 6, topStripH), Paint()..color = strip);
      canvas.drawRect(Rect.fromLTWH(3, 3, 5, topStripH), Paint()..color = lvl);
      NotationKit.line(canvas, Offset(3, 3 + topStripH), Offset(w - 3, 3 + topStripH), UITheme.borderSoft, 1.2);
      final double fs = mob ? 13 : 11;
      final double my = mob ? 21.5 : 19.0;
      final String clefShort = clef == 'grand' ? 'GRAND' : (clef == 'bass' ? 'BASS' : 'TREBLE');
      String meta = 'Lv ${c.levelNum} · Hits ${c.hits}/${c.events.length}';
      if (c.combo >= 2) meta += ' · x${c.combo}!';
      NotationKit.drawText(canvas, meta, 14, my, fs, UITheme.textDark, maxW: w - 100);
      if (c.timingFeedbackLabel.isNotEmpty) {
        _drawTimingPill(canvas, w - 8, 3 + topStripH * 0.5, mob ? 12 : 11, 80);
      } else {
        NotationKit.drawText(canvas, clefShort, w - 84, my, fs, UITheme.blueShadow, maxW: 74, align: TextAlign.right);
      }
    } else {
      canvas.drawRect(Rect.fromLTWH(4, 4, leftW - 8, h - 8), Paint()..color = strip);
      canvas.drawRect(Rect.fromLTWH(4, 4, 6, h - 8), Paint()..color = lvl);
      NotationKit.line(canvas, Offset(leftW, 6), Offset(leftW, h - 6), UITheme.borderSoft, 1.5);
      final double tw = leftW - 24;
      NotationKit.drawText(canvas, 'LEVEL ${c.levelNum}', 18, 26, 13, UITheme.darken(lvl, 0.15), maxW: tw);
      NotationKit.drawText(canvas, c.cultureText, 18, 45, 12, UITheme.textDark, maxW: tw);
      NotationKit.drawText(canvas, 'Hits: ${c.hits} / ${c.events.length}', 18, 74, 13, UITheme.greenShadow, maxW: tw);
      if (c.combo >= 2) {
        NotationKit.drawText(canvas, 'Combo x${c.combo}!', 18, 96, 13, UITheme.orangeShadow, maxW: tw);
      } else if (eff == 1) {
        NotationKit.drawText(canvas, 'Bridge Ink', 18, 96, 12, UITheme.purpleShadow, maxW: tw);
      } else if (eff >= 2) {
        NotationKit.drawText(canvas, 'Sight-Read', 18, 96, 12, UITheme.purpleShadow, maxW: tw);
      } else {
        NotationKit.drawText(canvas, c.waitMode ? 'Wait Mode' : 'Band Mode', 18, 96, 12, UITheme.textMuted, maxW: tw);
      }
      final String clefTag = clef == 'grand' ? 'GRAND STAFF' : (clef == 'bass' ? 'BASS CLEF' : 'TREBLE CLEF');
      if (h >= 130) NotationKit.drawText(canvas, clefTag, 18, h - 16, 11, UITheme.blueShadow, maxW: tw);
      final double pillCy = math.min(122.0, h - 46.0);
      if (pillCy >= 110.0) _drawTimingPill(canvas, leftW - 10, pillCy, 13, leftW - 26);
    }

    // Staff geometry
    final double canvasTop = narrow ? 3.0 + topStripH : 0.0;
    final double canvasH = math.max(104.0, h - canvasTop);
    final double staffLeft = m.staffLeft, staffRight = m.staffRight, trackX = m.trackX;
    final bool grand = clef == 'grand';
    final double chordY = narrow ? canvasTop + (mob ? (h < 170.0 ? 14.0 : 18.0) : 15.0) : 15.0;
    double gap;
    if (mob) {
      if (grand) {
        final double availTop = chordY + (h < 170.0 ? 2.0 : 4.0);
        final double availBot = h - (showLabels ? (h < 170.0 ? 20.0 : 30.0) : 10.0);
        gap = (math.max(54.0, availBot - availTop) / 10.4).clamp(6.8, 11.2).toDouble();
      } else {
        gap = (canvasH * 0.095).clamp(10.0, 14.5).toDouble();
      }
    } else if (narrow) {
      gap = grand ? (canvasH * 0.056).clamp(8.5, 10.0).toDouble() : (canvasH * 0.088).clamp(10.5, 13.5).toDouble();
    } else {
      gap = grand ? (h * 0.068).clamp(8.5, 11.5).toDouble() : (h * 0.088).clamp(11.5, 15.0).toDouble();
    }
    final double staffH = gap * 4.0;
    double topT = 0, botT = 0, topB = 0, botB = 0, topS = 0, botS = 0;
    final double clefCx = staffLeft + (narrow ? 11.0 : 18.0);
    final double ksX0 = staffLeft + (narrow ? 33.0 : 44.0);
    final double ksDx = narrow ? 7.0 : 11.0;
    final double tsPad = narrow ? 8.5 : 11.5;
    final Color lineCol = _ink.withValues(alpha: grand ? 0.72 : 0.76);

    if (grand) {
      final double between = gap * (mob ? (h < 170.0 ? 1.65 : 1.75) : ((narrow || h < 196.0) ? 2.2 : 2.6));
      final double total = staffH * 2.0 + between;
      final double availTop = chordY + (mob ? (h < 170.0 ? 2.0 : 4.0) : (narrow ? 6.0 : 8.0));
      final double availBot = h - (showLabels ? (mob ? (h < 170.0 ? 20.0 : 30.0) : 22.0) : 10.0);
      topT = availTop + math.max(0.0, (availBot - availTop - total) * (mob ? 0.38 : 0.5));
      botT = topT + staffH;
      topB = botT + between;
      botB = topB + staffH;
      NotationKit.line(canvas, Offset(staffLeft, topT), Offset(staffLeft, botB), _ink, 2.6);
      final brace = UITheme.purple;
      NotationKit.line(canvas, Offset(staffLeft - 4.5, topT + 2), Offset(staffLeft - 4.5, botB - 2), brace, 2.0);
      NotationKit.line(canvas, Offset(staffLeft - 4.5, topT + 2), Offset(staffLeft, topT + 2), brace, 2.0);
      NotationKit.line(canvas, Offset(staffLeft - 4.5, botB - 2), Offset(staffLeft, botB - 2), brace, 2.0);
      for (int i = 0; i < 5; i++) {
        NotationKit.line(canvas, Offset(staffLeft, topT + i * gap), Offset(staffRight, topT + i * gap), lineCol,
            mob ? 1.6 : 1.4);
        NotationKit.line(canvas, Offset(staffLeft, topB + i * gap), Offset(staffRight, topB + i * gap), lineCol,
            mob ? 1.6 : 1.4);
      }
      NotationKit.drawClefGlyph(canvas, clefCx, topT, gap, 'treble', 2.4, c.displayOctaveShift == 12);
      NotationKit.drawClefGlyph(canvas, clefCx, topB, gap, 'bass');
      final double aT = StaffEngraving.drawKeySignature(canvas, 'treble', c.keySignature, ksX0, botT, gap, _ink, ksDx);
      final double aB = StaffEngraving.drawKeySignature(canvas, 'bass', c.keySignature, ksX0, botB, gap, _ink, ksDx);
      if (hasTs) {
        final double tsCx = math.min(trackX - (narrow ? 9.0 : 12.0), math.max(aT, aB) + tsPad);
        StaffEngraving.drawTimeSignature(canvas, ts, tsCx, topT, gap, _ink);
        StaffEngraving.drawTimeSignature(canvas, ts, tsCx, topB, gap, _ink);
      }
    } else {
      final double availTop = chordY + (narrow ? 8.0 : 10.0);
      final double availBot = h - (showLabels ? (mob ? 28.0 : 24.0) : 14.0);
      topS = availTop + math.max(0.0, (availBot - availTop - staffH) * 0.44);
      botS = topS + staffH;
      NotationKit.line(canvas, Offset(staffLeft, topS), Offset(staffLeft, botS), _ink, mob ? 2.8 : 2.6);
      for (int i = 0; i < 5; i++) {
        NotationKit.line(canvas, Offset(staffLeft, topS + i * gap), Offset(staffRight, topS + i * gap), lineCol,
            mob ? 1.7 : 1.5);
      }
      NotationKit.drawClefGlyph(canvas, clefCx, topS, gap, clef, 2.4, clef == 'treble' && c.displayOctaveShift == 12);
      final double aK = StaffEngraving.drawKeySignature(canvas, clef, c.keySignature, ksX0, botS, gap, _ink, ksDx);
      if (hasTs) {
        final double tsCx = math.min(trackX - (narrow ? 9.0 : 12.0), aK + tsPad);
        StaffEngraving.drawTimeSignature(canvas, ts, tsCx, topS, gap, _ink);
      }
    }

    if (c.events.isNotEmpty || c.lhEvents.isNotEmpty) {
      final double ppb = m.pxPerBeat;
      final double hitX = m.hitX;
      final double disp = c.displayBeat;
      final double barTop = grand ? topT : topS;
      final double barBot = grand ? botB : botS;
      final int bpb = c.resolvedBeatsPerBar;

      // A–B loop shading (teal band + top bracket)
      if (c.hasValidLoop) {
        final double x0 = hitX + (c.loopStartBar * bpb - disp) * ppb;
        final double x1 = hitX + ((c.loopEndBar + 1) * bpb - disp) * ppb;
        final double l = math.max(trackX, x0), r = math.min(staffRight, x1);
        if (r > l) {
          final double bt = barTop - gap * 1.15, bb = barBot + gap * 1.15;
          canvas.drawRect(Rect.fromLTRB(l, bt, r, bb), Paint()..color = UITheme.teal.withValues(alpha: 0.12));
          NotationKit.line(canvas, Offset(l, bt), Offset(r, bt), UITheme.teal, 2.2);
          if (x0 >= trackX) {
            NotationKit.line(canvas, Offset(x0 + 1, bt), Offset(x0 + 1, bt + 9), UITheme.teal, 2.2);
            NotationKit.drawText(canvas, 'A', x0 + 4, bt + 10, 9, UITheme.tealShadow);
          }
          if (x1 <= staffRight) {
            NotationKit.line(canvas, Offset(x1 - 1, bt), Offset(x1 - 1, bt + 9), UITheme.teal, 2.2);
            NotationKit.drawText(canvas, 'B', x1 - 11, bt + 10, 9, UITheme.tealShadow);
          }
        }
      }

      // Measure barlines + faint beat guides
      final int minB = (disp - 2.0).floor();
      final int maxB = (disp + m.visibleBeats + 1.0).ceil();
      for (int b = math.max(0, minB); b <= maxB; b++) {
        final double bx = hitX + (b - disp) * ppb;
        if (bx < trackX || bx > staffRight) continue;
        if (b % bpb == 0) {
          NotationKit.line(canvas, Offset(bx, barTop), Offset(bx, barBot), _ink.withValues(alpha: 0.55), 1.8);
        } else {
          NotationKit.line(canvas, Offset(bx, barTop), Offset(bx, barBot), _ink.withValues(alpha: 0.12), 1.0);
        }
      }

      // Glowing honey-gold playhead (clamped tightly to the staff span so it never
      // slices through chord symbols above or note-name labels below on mobile Grand Staff).
      final double pad = grand ? (narrow ? 2.0 : 5.0) : (narrow ? 6.0 : 10.0);
      final double hf = c.hitFlash;
      canvas.drawLine(
          Offset(hitX, barTop - pad),
          Offset(hitX, barBot + pad),
          Paint()
            ..color = UITheme.yellow.withValues(alpha: 0.28 + hf * 0.45)
            ..strokeWidth = 10.0 + hf * 8.0);
      NotationKit.line(canvas, Offset(hitX, barTop - pad), Offset(hitX, barBot + pad),
          UITheme.orange.withValues(alpha: 0.85), 2.2);

      final bool hasLh = grand && c.lhEvents.isNotEmpty;
      final double labelY = grand ? h - 6.0 : math.min(h - 6.0, math.max(botS + 26.0, h - 7.0));
      final geom = _StaffGeom(
        clef: clef,
        isGrand: grand,
        topSingle: topS,
        botSingle: botS,
        topT: topT,
        botT: botT,
        topB: topB,
        botB: botB,
        trackX: trackX,
        staffRight: staffRight,
        hitX: hitX,
        displayBeat: disp,
        ppb: ppb,
        gap: gap,
        bpb: bpb,
        ts: ts,
        chordY: chordY,
        labelY: labelY,
        isNarrow: narrow,
        isMob: mob,
      );
      final bool rhDim = hasLh && c.handFocus == 'lh';
      final bool lhDim = hasLh && c.handFocus == 'rh';
      _drawStream(canvas, geom, c.events, false, hasLh, useColor, showLabels && !rhDim, rhDim);
      if (hasLh) {
        _drawStream(canvas, geom, c.lhEvents, true, true, useColor, showLabels && c.handFocus == 'lh', lhDim);
      }
    }

    NotationKit.drawCountIn(canvas, size, c.countInNum);
    canvas.drawRect((Offset.zero & size).deflate(1.25), NotationKit.stroke(UITheme.borderSoft, 2.5));
  }

  void _drawStream(Canvas canvas, _StaffGeom g, List<Map<String, dynamic>> evs, bool isLh, bool hasLh, bool useColor,
      bool showLabels, bool dimmed) {
    if (evs.isEmpty) return;
    final double gap = g.gap;
    final double noteFs = g.isMob ? 14 : (g.isNarrow ? 12 : 11);
    final double chordFs = g.isMob ? 14 : 12;
    final bool keyFlats =
        c.preferFlats || MusicTheory.getKeySignatureInfo(c.keySignature)['prefer_flats'] == true;
    final Color dimInk = Color.lerp(_ink, NotationKit.paper, 0.68)!;
    final st = g.isMob ? EngraveStyle.ribbonMobile : EngraveStyle.ribbon;

    final items = <EngravedItem>[];
    for (int i = 0; i < evs.length; i++) {
      final ev = evs[i];
      final double eb = NotationKit.eventBeat(ev);
      final double dur = NotationKit.eventDur(ev);
      final double nx = g.hitX + (eb - g.displayBeat) * g.ppb;
      final bool vis = nx >= g.trackX + 4.0 && nx <= g.staffRight - 10.0;
      final midis = NotationKit.eventMidis(ev);
      final bool isRest = midis.isEmpty;
      final int primary = isRest ? -1 : midis.first;

      String tClef = g.clef;
      double tY = g.topSingle, bY = g.botSingle;
      if (isLh) {
        tClef = 'bass';
        tY = g.topB;
        bY = g.botB;
      } else if (g.isGrand) {
        if (hasLh || isRest || primary >= 60) {
          tClef = 'treble';
          tY = g.topT;
          bY = g.botT;
        } else {
          tClef = 'bass';
          tY = g.topB;
          bY = g.botB;
        }
      }
      final bool isHit = ev['hit'] == true;
      final bool isMissed = ev['missed'] == true;
      final bool isCur =
          !dimmed && ((!isLh && i == c.activeIdx) || (isLh && (eb - g.displayBeat).abs() < 0.08 && !isHit));
      final Color col = NotationKit.eventColor(
        dimmed: dimmed,
        dimInk: dimInk,
        isHit: isHit,
        isMissed: isMissed,
        isRest: isRest,
        useColor: useColor,
        primaryMidi: primary,
      );
      int step = 4;
      String name = '';
      double ny = tY + gap * 2.0;
      if (!isRest) {
        final int shift = tClef == 'treble' ? c.displayOctaveShift : 0;
        final info = MusicTheory.midiToStaffStepInKey(primary + shift,
            clef: tClef, keySig: c.keySignature, preferFlats: c.preferFlats);
        step = (info['step'] as num).toInt();
        if (shift == 0) {
          name = info['display_name'].toString();
        } else {
          final soundInfo = MusicTheory.midiToStaffStepInKey(primary,
              clef: tClef, keySig: c.keySignature, preferFlats: c.preferFlats);
          name = soundInfo['display_name'].toString();
        }
        ny = bY - step * (gap * 0.5);
      }
      items.add(EngravedItem(
        idx: i,
        ev: ev,
        beat: eb,
        dur: dur,
        nx: nx,
        ny: ny,
        visible: vis,
        isRest: isRest,
        midis: midis,
        step: step,
        dispName: name,
        clef: tClef,
        topY: tY,
        bottomY: bY,
        col: col,
        isCur: isCur,
        isHit: isHit,
      ));
    }

    final groups = NotationKit.computeBeamGroups(items, g.bpb, g.ts);

    // Ties to the next non-rest note on the same staff (curving away from stems)
    for (int i = 0; i < items.length - 1; i++) {
      final cur = items[i];
      if (!cur.tiedToNext || cur.isRest) continue;
      int n = i + 1;
      while (n < items.length && items[n].isRest) {
        n++;
      }
      if (n >= items.length) continue;
      final nxt = items[n];
      if (nxt.clef != cur.clef) continue;
      if (nxt.nx < g.trackX + 4.0 || cur.nx > g.staffRight - 6.0) continue;
      final double rx = gap * 0.54, ry = gap * 0.40;
      final double dir = -cur.stemDir;
      final double x1 = (cur.nx + rx * 0.55).clamp(g.trackX + 4.0, g.staffRight - 6.0).toDouble();
      final double x2 = (nxt.nx - rx * 0.55).clamp(g.trackX + 4.0, g.staffRight - 6.0).toDouble();
      StaffEngraving.drawTie(
          canvas, Offset(x1, cur.ny + dir * ry * 1.1), Offset(x2, nxt.ny + dir * ry * 1.1), dir, gap, cur.col);
    }

    String lastChord = '';
    double lastChordEnd = -9999.0;
    double lastLabelEnd = -9999.0;
    for (final it in items) {
      if (!it.visible) continue;
      final ev = it.ev;
      final double nx = it.nx;
      if (!isLh) {
        final String ch = (ev['chord'] ?? '').toString();
        if (ch.isNotEmpty && ch != lastChord && nx >= g.trackX) {
          final double chW = NotationKit.textWidth(ch, chordFs);
          final double chX = (nx - 8.0).clamp(g.trackX + 2.0, math.max(g.trackX + 2.0, g.staffRight - chW - 4.0)).toDouble();
          if (chX >= lastChordEnd + 6.0 && nx <= g.staffRight - 12.0) {
            lastChord = ch;
            lastChordEnd = chX + chW;
            NotationKit.drawText(canvas, ch, chX, g.chordY, chordFs,
                dimmed ? Color.lerp(UITheme.blueShadow, NotationKit.paper, 0.55)! : UITheme.blueShadow);
          }
        }
      }
      NotationKit.drawEventGlyph(canvas, it,
          st: st,
          gap: gap,
          keySig: c.keySignature,
          preferFlats: c.preferFlats,
          softHalo: isLh,
          dimmed: dimmed,
          useColor: useColor,
          displayOctaveShift: c.displayOctaveShift);
      if (it.isRest) continue;
      // Compact note name below the staff ONLY in Guided mode
      if (showLabels) {
        final String txt = NotationKit.guidedNoteLabel(it, keySig: c.keySignature, keyFlats: keyFlats);
        final double lw = math.max(24.0, NotationKit.textWidth(txt, noteFs) + 2.0);
        final double lx = (nx - lw * 0.5).clamp(g.trackX + 2.0, math.max(g.trackX + 2.0, g.staffRight - lw)).toDouble();
        if (lx >= lastLabelEnd + 3.0 || it.isCur) {
          lastLabelEnd = lx + lw;
          final Color lc = it.isCur ? UITheme.orangeShadow : (it.isHit ? UITheme.greenShadow : UITheme.textMuted);
          NotationKit.drawText(canvas, txt, lx, g.labelY, noteFs, lc, maxW: lw, align: TextAlign.center);
        }
      }
    }

    NotationKit.drawBeamGroups(canvas, items, groups, gap,
        baseLen: 2.85,
        minLen: 2.05,
        maxDy: 1.15,
        stemW: 2.0,
        beamMin: 3.0,
        beamMax: 4.8,
        fallback: dimmed ? dimInk : _ink);
  }

  // ==============================================================================
  // 2. VOCAL PITCH LANE (Singing ONLY — NO staff)
  // ==============================================================================
  static const Color _vStrip = Color(0xFF323A52);
  static const Color _vLane = UITheme.twilightDeep;
  static const Color _vGold = Color(0xFFFFE28A);
  static const Color _vHeard = Color(0xFFB9E3C6);
  static const Color _vCream = Color(0xFFEFE6D5);
  static const Color _vLock = Color(0xFF6EEB83);
  static const Color _vHigh = Color(0xFFFFB86C);
  static const Color _vLow = Color(0xFF7CE8FF);

  double _vy(double midi, double lo, double span, double top, double hgt, double block) {
    final double n = ((midi - lo) / math.max(1.0, span)).clamp(0.0, 1.0);
    return top + block * 0.5 + (1.0 - n) * math.max(1.0, hgt - block);
  }

  void _paintVocal(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = UITheme.twilightBg);

    final m = c.layoutMetrics(size);
    final bool narrow = m.isNarrow;
    final bool mob = w < 520.0;
    final double topStripH = m.topStripH, leftW = m.leftW, trackX = m.trackX, trackW = m.trackW;
    final Color lvl = NotationKit.levelColor(c.levelNum);
    final int eff = c.effectiveCueStage;
    final evs = c.events;

    String curNote = '--', curSolf = '';
    if (evs.isNotEmpty) {
      final ev = evs[c.activeIdx.clamp(0, evs.length - 1)];
      if (NotationKit.isRestEvent(ev)) {
        curNote = 'REST';
        curSolf = 'Breath';
      } else {
        final int cm = NotationKit.eventMidi(ev);
        curNote = MusicTheory.midiToFullName(cm);
        curSolf = MusicTheory.midiToSolfege(cm);
      }
    }
    final String noteTxt = curSolf.isEmpty ? 'NOTE: $curNote' : 'NOTE: $curNote ($curSolf)';
    final bool heardOn = c.livePitch['detected'] == true;
    final String heard = heardOn ? (c.livePitch['full_name'] ?? '--').toString() : '--';

    Rect lane = Rect.fromLTWH(trackX, 8, trackW, h - 16);
    if (narrow) {
      final stripRect = Rect.fromLTWH(4, 4, w - 8, topStripH);
      canvas.drawRect(stripRect, Paint()..color = _vStrip);
      canvas.drawRect(Rect.fromLTWH(4, 4, 5, topStripH), Paint()..color = lvl);
      final double fs = mob ? 14.5 : 13.0;
      CanvasText.paintInRect(canvas, noteTxt, Rect.fromLTWH(13, stripRect.top, w * 0.47 - 13, topStripH),
          size: fs, color: _vGold, align: TextAlign.left);
      CanvasText.paintInRect(canvas, 'HEARD: $heard', Rect.fromLTWH(w * 0.47, stripRect.top, w * 0.34, topStripH),
          size: fs, color: _vHeard, align: TextAlign.center);
      if (c.timingFeedbackLabel.isNotEmpty) {
        _drawTimingPill(canvas, w - 8, stripRect.center.dy, mob ? 12 : 11, math.min(80.0, w * 0.2));
      } else {
        CanvasText.paintInRect(canvas, '${c.hits}/${evs.length}',
            Rect.fromLTWH(w - 64, stripRect.top, 52, topStripH),
            size: mob ? 13 : 12, color: _vCream, align: TextAlign.right);
      }
      lane = Rect.fromLTWH(trackX, 4 + topStripH + 4, trackW, math.max(84.0, h - topStripH - 14));
    } else {
      canvas.drawRect(Rect.fromLTWH(6, 6, leftW - 12, h - 12), Paint()..color = _vStrip);
      canvas.drawRect(Rect.fromLTWH(6, 6, 6, h - 12), Paint()..color = lvl);
      final String lvlTxt = c.cultureText.isEmpty ? 'LEVEL ${c.levelNum}' : 'LEVEL ${c.levelNum} · ${c.cultureText}';
      NotationKit.drawText(canvas, lvlTxt, 18, 24, 12, UITheme.lighten(lvl, 0.25), maxW: leftW - 26);
      // Prominent Target Note card (both lines cleanly centered in upper/lower halves)
      final badge = Rect.fromLTWH(16, 33, leftW - 28, 46);
      canvas.drawRRect(RRect.fromRectAndRadius(badge, const Radius.circular(4)), Paint()..color = UITheme.twilightDeep);
      canvas.drawRRect(
          RRect.fromRectAndRadius(badge, const Radius.circular(4)), NotationKit.stroke(UITheme.yellow, 2.0));
      CanvasText.paintInRect(canvas, noteTxt, Rect.fromLTWH(badge.left + 7, badge.top + 3, badge.width - 14, 20),
          size: 13.5, color: _vGold, align: TextAlign.left);
      CanvasText.paintInRect(canvas, 'HEARD: $heard',
          Rect.fromLTWH(badge.left + 7, badge.top + 23, badge.width - 14, 19),
          size: 12, color: _vHeard, align: TextAlign.left);
      NotationKit.drawText(canvas, 'Hits: ${c.hits} / ${evs.length}', 18, 102, 13, _vCream, maxW: leftW - 26);
      if (c.combo >= 2) {
        NotationKit.drawText(canvas, 'Combo x${c.combo}!', 18, 122, 13, UITheme.yellow, maxW: leftW - 26);
      } else {
        NotationKit.drawText(canvas, c.waitMode ? 'Wait Mode' : 'Band Mode', 18, 122, 12, const Color(0xFFB5ACC9),
            maxW: leftW - 26);
      }
      final double pillCy = math.min(146.0, h - 22.0);
      if (pillCy >= 142.0) _drawTimingPill(canvas, leftW - 12, pillCy, 13, leftW - 28);
    }

    canvas.drawRect(lane, Paint()..color = _vLane);
    canvas.save();
    canvas.clipRect(lane);

    if (evs.isNotEmpty) {
      final double ppb = m.pxPerBeat;
      final double hitX = m.hitX;
      final double disp = c.displayBeat;
      final int bpb = c.resolvedBeatsPerBar;
      final int minB = (disp - 2.0).floor();
      final int maxB = (disp + m.visibleBeats + 1.0).ceil();
      for (int b = math.max(0, minB); b <= maxB; b++) {
        final double bx = hitX + (b - disp) * ppb;
        if (bx < lane.left || bx > lane.right) continue;
        final bool isBar = b % bpb == 0;
        NotationKit.line(canvas, Offset(bx, lane.top), Offset(bx, lane.bottom),
            const Color(0xFFFFF5E0).withValues(alpha: isBar ? 0.25 : 0.09), isBar ? 2.0 : 1.0);
      }

      // A–B loop shading
      if (c.hasValidLoop) {
        final double x0 = hitX + (c.loopStartBar * bpb - disp) * ppb;
        final double x1 = hitX + ((c.loopEndBar + 1) * bpb - disp) * ppb;
        final double l = math.max(lane.left, x0), r = math.min(lane.right, x1);
        if (r > l) {
          canvas.drawRect(Rect.fromLTRB(l, lane.top, r, lane.bottom),
              Paint()..color = UITheme.teal.withValues(alpha: 0.16));
          NotationKit.line(canvas, Offset(l, lane.top + 1), Offset(r, lane.top + 1), UITheme.teal, 2.2);
        }
      }

      int lo = 999, hi = 0;
      for (final ev in evs) {
        if (NotationKit.isRestEvent(ev)) continue;
        final int mv = NotationKit.eventMidi(ev);
        lo = math.min(lo, mv);
        hi = math.max(hi, mv);
      }
      if (lo > hi) {
        lo = 60;
        hi = 72;
      }
      final double loF = lo - 2.0, hiF = hi + 2.0;
      final double span = math.max(8.0, hiF - loF);
      final double chordY = lane.top + (mob ? 18.0 : 15.0);
      final double notesTop = lane.top + (mob ? 26.0 : 22.0);
      final double notesH = math.max(54.0, lane.height - (mob ? 32.0 : 28.0));
      final double block = mob ? 30.0 : 24.0;
      final double chordFs = mob ? 15 : 12;
      final double barFs = mob ? 15 : 12;
      final double axisFs = mob ? 13 : 9;
      final double axisGap = mob ? 20.0 : 16.0;
      double vy(double mm) => _vy(mm, loF, span, notesTop, notesH, block);

      // Natural-note pitch ruler
      double lastGridY = 99999.0;
      for (int gm = loF.ceil(); gm <= hiF.floor(); gm++) {
        if (MusicTheory.isBlackKey(gm)) continue;
        final double gy = vy(gm.toDouble());
        final bool isC = MusicTheory.posMod(gm, 12) == 0;
        NotationKit.line(canvas, Offset(lane.left, gy), Offset(lane.right, gy),
            const Color(0xFFFFF7E6).withValues(alpha: isC ? 0.16 : 0.08), 1.0);
        if ((gy - lastGridY).abs() >= axisGap) {
          lastGridY = gy;
          final Color ac = (mob && isC)
              ? const Color(0xFFD7E1F7)
              : (mob ? const Color(0xFFA6B4D2) : const Color.fromRGBO(184, 194, 224, 0.55));
          NotationKit.drawText(canvas, MusicTheory.midiToFullName(gm), lane.left + 4, gy + 4.5, axisFs, ac, maxW: 36);
        }
      }

      double activeY = -1.0;
      int activeMidi = -1;
      String lastChord = '';
      double lastChordEnd = -9999.0;
      for (int i = 0; i < evs.length; i++) {
        final ev = evs[i];
        if (NotationKit.isRestEvent(ev)) continue;
        final double eb = NotationKit.eventBeat(ev);
        final double dur = NotationKit.eventDur(ev);
        final double x1 = hitX + (eb - disp) * ppb;
        final double bw = math.max(mob ? 32.0 : (narrow ? 28.0 : 34.0), dur * ppb - 5.0);
        final double x2 = x1 + bw;
        if (x2 < lane.left || x1 > lane.right) continue;
        final double cx1 = math.max(lane.left + 2.0, x1);
        final double cx2 = math.min(lane.right - 2.0, x2);
        final double cw = cx2 - cx1;
        if (cw <= 4.0) continue;

        final String ch = (ev['chord'] ?? '').toString();
        if (ch.isNotEmpty && ch != lastChord && x1 >= lane.left) {
          final double chW = NotationKit.textWidth(ch, chordFs);
          if (cx1 + 2.0 >= lastChordEnd + 6.0 && cx1 + 2.0 + chW <= lane.right - 4.0) {
            lastChord = ch;
            lastChordEnd = cx1 + 2.0 + chW;
            NotationKit.drawText(canvas, ch, cx1 + 2.0, chordY, chordFs, const Color(0xFFF3D78B));
          }
        }

        final int mm = NotationKit.eventMidi(ev);
        final double cy = vy(mm.toDouble());
        final double by = cy - block * 0.5;
        Color fillCol = (eff >= 1 || !c.colorNotes) ? UITheme.purple : MusicTheory.midiToColor(mm);
        if (ev['hit'] == true) {
          fillCol = UITheme.green;
        } else if (ev['missed'] == true) {
          fillCol = const Color(0xFF575066);
        }
        final br = Rect.fromLTWH(cx1, by, cw, block);
        final rr = RRect.fromRectAndRadius(br, const Radius.circular(4));
        canvas.drawRRect(rr, Paint()..color = fillCol);
        final bool isCur = i == c.activeIdx;
        if (isCur) {
          activeY = cy;
          activeMidi = mm;
        }
        canvas.drawRRect(rr, NotationKit.stroke(isCur ? UITheme.yellow : Colors.white.withValues(alpha: 0.65),
            isCur ? 3.0 : 1.5));
        if (cw >= 26.0) {
          final String txt = (ev['label'] ?? MusicTheory.midiToFullName(mm)).toString();
          double lx = br.left + 5.0;
          if (isCur && c.voiceAlpha > 0.05 && (br.left - hitX).abs() < 16.0) {
            final double cleared = hitX + (mob ? 15.0 : 11.0);
            if (cleared + 22.0 < br.right) lx = cleared;
          }
          CanvasText.paintInRect(
            canvas,
            txt,
            Rect.fromLTRB(lx, br.top, math.max(lx + 16.0, br.right - 3.0), br.bottom),
            size: barFs,
            color: Colors.white,
            align: TextAlign.left,
          );
        }
        // Lyric syllable under the target bar
        final String lyric = (ev['lyric'] ?? '').toString();
        if (lyric.isNotEmpty && cw >= 20.0 && br.bottom + 14.0 <= lane.bottom - 2.0) {
          NotationKit.drawText(canvas, lyric, cx1 + 2.0, br.bottom + 13.0, mob ? 13 : 11, _vCream,
              maxW: math.max(18.0, cw + 18.0), bold: false);
        }
      }

      // Honey-gold playhead (behind the voice dot)
      final double hf = c.hitFlash;
      canvas.drawLine(
          Offset(hitX, lane.top),
          Offset(hitX, lane.bottom),
          Paint()
            ..color = UITheme.yellow.withValues(alpha: 0.30 + hf * 0.45)
            ..strokeWidth = 6.5 + hf * 6.0);
      NotationKit.line(canvas, Offset(hitX, lane.top), Offset(hitX, lane.bottom), UITheme.yellow, mob ? 2.8 : 2.4);

      // Live rising-and-falling voice pitch curve
      final double glowW = mob ? 9.5 : 7.5, coreW = mob ? 4.0 : 3.2;
      final trail = c._trail;
      final int n = trail.length;
      if (n >= 2) {
        final double trailW = (hitX - lane.left - 6.0).clamp(44.0, 190.0).toDouble();
        final double dx = trailW / (SongPlayAlongController.maxTrail - 1);
        for (int i = 1; i < n; i++) {
          final a = trail[i - 1], b = trail[i];
          if (!a.detected || !b.detected) continue; // break cleanly across silence
          final double ageA = (n - 1 - (i - 1)).toDouble();
          final double ageB = (n - 1 - i).toDouble();
          final double x1 = hitX - ageA * dx, x2 = hitX - ageB * dx;
          if (x2 < lane.left) continue;
          final double y1 = vy(a.midi), y2 = vy(b.midi);
          final double fade = (1.0 - (ageB / SongPlayAlongController.maxTrail) * 0.68).clamp(0.25, 1.0);
          final Color sc = b.onTarget ? _vLock : (b.dir > 0 ? _vHigh : _vLow);
          final p1 = Offset(math.max(lane.left, x1), y1), p2 = Offset(x2, y2);
          canvas.drawLine(p1, p2, NotationKit.stroke(sc.withValues(alpha: 0.30 * fade), glowW));
          canvas.drawLine(p1, p2, NotationKit.stroke(sc.withValues(alpha: 0.98 * fade), coreW));
        }
      }

      final double av = c.voiceAlpha;
      final double sm = c.smoothVoiceMidi;
      if (av > 0.02 && sm >= 0.0) {
        final double py = vy(sm);
        bool onCur = false;
        int dirCur = 0;
        if (activeMidi >= 0) {
          onCur = MusicTheory.pitchMatchesTarget(sm, activeMidi, toleranceCents: 42.0, allowOctaveEquiv: true);
          if (!onCur) dirCur = SongPlayAlongController._pitchDir(sm, activeMidi);
        }
        final Color vc = onCur ? _vLock : (dirCur > 0 ? _vHigh : _vLow);
        // Dashed horizontal voice-level guide
        final double hxEnd = math.min(lane.right - 4.0, hitX + ppb * 1.4);
        double hx = math.max(lane.left + 4.0, hitX - 28.0);
        while (hx < hxEnd) {
          NotationKit.line(canvas, Offset(hx, py), Offset(math.min(hxEnd, hx + 6.0), py),
              vc.withValues(alpha: 0.36 * av), mob ? 1.8 : 1.5);
          hx += 11.0;
        }
        // Tether + ▲/▼ arrow toward the target bar when off-pitch
        if (activeY >= 0.0 && !onCur && (py - activeY).abs() > 8.0) {
          canvas.drawLine(Offset(hitX, py), Offset(hitX, activeY),
              NotationKit.stroke(vc.withValues(alpha: 0.45 * av), mob ? 2.4 : 2.0));
          final double ad = activeY < py ? -1.0 : 1.0;
          final double tipY = py + ad * (mob ? 17.0 : 13.5);
          final tri = Path()
            ..moveTo(hitX, tipY + ad * 6.0)
            ..lineTo(hitX - 5.0, tipY)
            ..lineTo(hitX + 5.0, tipY)
            ..close();
          canvas.drawPath(tri, NotationKit.fill(vc.withValues(alpha: 0.92 * av)));
        }
        // Luminous Voice Dot
        final double dotR = mob ? 11.0 : 7.2;
        final double coreR = mob ? 4.8 : 3.4;
        final double haloR = (mob ? 16.5 : 11.5) + 1.8 * math.sin(c.voicePulse * 8.0);
        canvas.drawCircle(Offset(hitX, py), haloR, NotationKit.fill(vc.withValues(alpha: 0.32 * av)));
        canvas.drawCircle(Offset(hitX, py), dotR, NotationKit.fill(vc.withValues(alpha: 0.98 * av)));
        canvas.drawCircle(Offset(hitX, py), coreR, NotationKit.fill(Colors.white.withValues(alpha: 0.98 * av)));
      }
    }
    canvas.restore();

    NotationKit.drawCountIn(canvas, size, c.countInNum);
    canvas.drawRect((Offset.zero & size).deflate(1.25), NotationKit.stroke(UITheme.twilightBorder, 2.5));
  }

  @override
  bool shouldRepaint(covariant _PlayAlongPainter old) => old.c != c;
}
