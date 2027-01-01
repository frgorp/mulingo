import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// Custom-drawn musical staff renderer (Treble, Bass, and Grand Staff)
/// with procedural vector engraving for key signatures, time signatures,
/// sharps/flats/naturals, rests, dotted notes, beamed eighth-note pairs, ties,
/// phrase progress, and rhythm cards.
///
/// Zero Unicode musical glyph font dependency — every clef, accidental, and
/// rest is drawn with vector primitives.
class StaffWidget extends StatelessWidget {
  const StaffWidget({
    super.key,
    this.midis = const [],
    this.durations = const [],
    this.clef = 'treble',
    this.keySignature = 'C',
    this.timeSignature = '',
    this.preferFlats = false,
    this.colorNotes = true,
    this.showNoteNames = false,
    this.highlightIndex = -1,
    this.completedCount = 0,
    this.rhythmSymbol = '',
    this.ties = const [],
    this.displayOctaveShift = 0,
    this.stackedChord = false,
    this.tappable = false,
    this.onNoteTapped,
    this.height = 140,
  });

  /// MIDI note numbers; a negative value draws a rest.
  final List<int> midis;

  /// Optional per-note beats (default 1.0); a negative duration draws a rest.
  final List<double> durations;

  /// `treble`, `bass`, or `grand`.
  final String clef;
  final String keySignature;

  /// e.g. `4/4`, `3/4`, `6/8`; empty hides the time signature.
  final String timeSignature;
  final bool preferFlats;
  final bool colorNotes;
  final bool showNoteNames;
  final int highlightIndex;
  final int completedCount;

  /// `quarter|half|whole|eighth_pair|dotted_half|quarter_rest|half_rest|
  /// whole_rest|eighth_rest|sharp_flat_natural` — draws a single rhythm card.
  final String rhythmSymbol;

  /// `ties[i] == true` ties note `i` to note `i + 1`.
  final List<bool> ties;

  /// Optional semitone shift applied to rendered Treble staff vertical positions
  /// (e.g., `+12` for Guitar 8vb Treble clef) while preserving sounding names.
  final int displayOctaveShift;

  /// When true and `midis.length >= 2`, stacks notes vertically as a chord with
  /// standard 2nd-interval side-offset for adjacent steps.
  final bool stackedChord;
  final bool tappable;
  final void Function(int index, int midi)? onNoteTapped;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final Size sz = Size(w, height);
        Widget child = SizedBox(
          width: w,
          height: height,
          child: CustomPaint(size: sz, painter: _StaffPainter(this)),
        );
        if (tappable) {
          child = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _handleTap(details.localPosition, sz),
            child: child,
          );
        }
        return child;
      },
    );
  }

  void _handleTap(Offset pos, Size sz) {
    if (rhythmSymbol.isNotEmpty || midis.isEmpty) return;
    final layout = _StaffLayout.compute(this, sz);
    if (layout.items.isEmpty) return;
    final bool isStacked = stackedChord && layout.items.length >= 2;
    final double halfSpacing = isStacked
        ? layout.lineGap * 2.5
        : math.max(layout.lineGap * 1.8, layout.availW / layout.items.length * 0.65);
    _NoteItem? best;
    double bestDist = double.infinity;
    for (final item in layout.items) {
      if (isStacked && (item.nx - pos.dx).abs() > layout.lineGap * 3.5) continue;
      final double d = isStacked ? (item.ny - pos.dy).abs() : (item.nx - pos.dx).abs();
      if (d < bestDist) {
        bestDist = d;
        best = item;
      }
    }
    if (best != null && bestDist <= halfSpacing + 1.0) {
      onNoteTapped?.call(best.idx, best.midi);
    }
  }
}

// ==============================================================================
// SHARED PROCEDURAL VECTOR ENGRAVING HELPERS (StaffWidget, SongPlayAlong, SheetPage)
// ==============================================================================

class StaffEngraving {
  StaffEngraving._();

  static const Color ink = Color(0xFF2E3545);
  static const Color paper = Color(0xFFFFFDF7);
  static const Color staffLine = Color(0xFF364156);

  // --- Primitive helpers -------------------------------------------------------

  static Paint stroke(
    Color col,
    double w, {
    StrokeCap cap = StrokeCap.round,
    StrokeJoin join = StrokeJoin.miter,
  }) =>
      Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = cap
        ..strokeJoin = join
        ..isAntiAlias = true;

  static Paint fill(Color col) => Paint()
    ..color = col
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  static void line(Canvas c, Offset a, Offset b, Color col, double w) =>
      c.drawLine(a, b, stroke(col, w, cap: StrokeCap.butt));

  static void _polyline(Canvas c, List<Offset> pts, Color col, double w) {
    if (pts.length < 2) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    c.drawPath(path, stroke(col, w, cap: StrokeCap.butt, join: StrokeJoin.round));
  }

  static void _polygon(Canvas c, List<Offset> pts, Color col) {
    if (pts.length < 3) return;
    final path = Path()..addPolygon(pts, true);
    c.drawPath(path, fill(col));
  }

  static void _arc(Canvas c, Offset center, double r, double start, double end, Color col, double w) {
    c.drawArc(Rect.fromCircle(center: center, radius: r), start, end - start, false,
        stroke(col, w, cap: StrokeCap.butt));
  }

  static bool isDottedDuration(double dur) =>
      (dur - 1.5).abs() < 0.15 || (dur - 3.0).abs() < 0.15 || (dur - 0.75).abs() < 0.1;

  /// Draws ledger lines below (`step <= -2`) and above (`step >= 10`) the 5-line staff.
  static void drawLedgerLines(
    Canvas c,
    double nx,
    double bottomY,
    double gap,
    int minStep,
    int maxStep,
    Color col, {
    double halfFactor = 0.95,
    double strokeW = 1.7,
  }) {
    final double half = gap * halfFactor;
    for (int s = -2; s >= minStep; s -= 2) {
      final double ly = bottomY - s * (gap * 0.5);
      line(c, Offset(nx - half, ly), Offset(nx + half, ly), col, strokeW);
    }
    for (int s = 10; s <= maxStep; s += 2) {
      final double ly = bottomY - s * (gap * 0.5);
      line(c, Offset(nx - half, ly), Offset(nx + half, ly), col, strokeW);
    }
  }

  // --- Accidentals ---------------------------------------------------------------

  static void drawAccidental(Canvas c, String acc, Offset center, double scaleH, Color col) {
    if (acc.isEmpty) return;
    final double h = math.max(7.5, scaleH);
    final double cx = center.dx;
    final double cy = center.dy;
    if (acc == '#') {
      final double w = h * 0.68;
      final double vThick = math.max(1.25, h * 0.115);
      final double hThick = math.max(1.9, h * 0.215);
      final double vxL = cx - w * 0.26;
      final double vxR = cx + w * 0.26;
      line(c, Offset(vxL, cy - h * 0.78), Offset(vxL, cy + h * 0.90), col, vThick);
      line(c, Offset(vxR, cy - h * 0.90), Offset(vxR, cy + h * 0.78), col, vThick);
      // Two angled horizontal bars slanting gently upward left -> right
      line(c, Offset(cx - w * 0.56, cy - h * 0.18), Offset(cx + w * 0.56, cy - h * 0.38), col, hThick);
      line(c, Offset(cx - w * 0.56, cy + h * 0.38), Offset(cx + w * 0.56, cy + h * 0.18), col, hThick);
    } else if (acc == 'b') {
      final double w = h * 0.66;
      final double stemX = cx - w * 0.30;
      final double vThick = math.max(1.4, h * 0.13);
      final double bellyThick = math.max(1.65, h * 0.165);
      // Tall vertical stem rising above the belly (belly centers on center.y)
      line(c, Offset(stemX, cy - h * 1.12), Offset(stemX, cy + h * 0.44), col, vThick);
      // Sculpted teardrop belly loop
      _polyline(c, [
        Offset(stemX, cy - h * 0.12),
        Offset(stemX + w * 0.36, cy - h * 0.30),
        Offset(stemX + w * 0.70, cy - h * 0.22),
        Offset(stemX + w * 0.80, cy - h * 0.02),
        Offset(stemX + w * 0.66, cy + h * 0.20),
        Offset(stemX + w * 0.32, cy + h * 0.35),
        Offset(stemX, cy + h * 0.43),
      ], col, bellyThick);
    } else if (acc == 'n') {
      final double w = h * 0.58;
      final double vThick = math.max(1.25, h * 0.115);
      final double hThick = math.max(1.9, h * 0.205);
      final double vxL = cx - w * 0.30;
      final double vxR = cx + w * 0.30;
      // Left stem rises up; right stem descends down
      line(c, Offset(vxL, cy - h * 0.96), Offset(vxL, cy + h * 0.36), col, vThick);
      line(c, Offset(vxR, cy - h * 0.36), Offset(vxR, cy + h * 0.96), col, vThick);
      // Two angled bars forming the crisp central box
      line(c, Offset(vxL - 0.3, cy - h * 0.20), Offset(vxR + 0.3, cy - h * 0.35), col, hThick);
      line(c, Offset(vxL - 0.3, cy + h * 0.35), Offset(vxR + 0.3, cy + h * 0.20), col, hThick);
    }
  }

  // --- Key & time signatures -------------------------------------------------------

  static double drawKeySignature(Canvas c, String clef, String keySig, double startX, double bottomY,
      double lineGap, Color col,
      [double stepDx = -1]) {
    return _keySignature(c, clef, keySig, startX, bottomY, lineGap, col, stepDx);
  }

  static double _keySignature(Canvas? c, String clef, String keySig, double startX, double bottomY,
      double lineGap, Color col, double stepDx) {
    final steps = MusicTheory.getKeySignatureSteps(clef, keySig);
    if (steps.isEmpty) return startX;
    final double dx = stepDx > 0.0 ? stepDx : (lineGap * 0.78).clamp(8.0, 12.5).toDouble();
    if (c != null) {
      final double glyphH = lineGap * 1.02;
      for (int i = 0; i < steps.length; i++) {
        final int step = (steps[i]['step'] as num).toInt();
        final String accType = steps[i]['type'].toString();
        final double ax = startX + i * dx;
        final double ay = bottomY - step * (lineGap * 0.5);
        drawAccidental(c, accType, Offset(ax, ay), glyphH, col);
      }
    }
    return startX + steps.length * dx + (lineGap * 0.28).clamp(3.0, 6.0).toDouble();
  }

  static double drawTimeSignature(Canvas c, String timeSig, double centerX, double topY, double lineGap, Color col) {
    return _timeSignature(c, timeSig, centerX, topY, lineGap, col);
  }

  static double _timeSignature(Canvas? c, String timeSig, double centerX, double topY, double lineGap, Color col) {
    final String clean = timeSig.trim();
    if (clean.isEmpty || !clean.contains('/')) return centerX;
    final parts = clean.split('/');
    if (parts.length < 2) return centerX;
    final String topNum = parts[0].trim();
    final String botNum = parts[1].trim();
    if (topNum.isEmpty || botNum.isEmpty) return centerX;
    final double fs = (lineGap * 2.02).round().clamp(12, 28).toDouble();
    final double topW = CanvasText.measure(topNum, size: fs, display: true).width;
    final double botW = CanvasText.measure(botNum, size: fs, display: true).width;
    final double capHalf = fs * 0.36;
    if (c != null) {
      CanvasText.paintBaseline(c, topNum, centerX - topW * 0.5, topY + lineGap * 1.0 + capHalf,
          size: fs, color: col, display: true);
      CanvasText.paintBaseline(c, botNum, centerX - botW * 0.5, topY + lineGap * 3.0 + capHalf,
          size: fs, color: col, display: true);
    }
    return centerX + math.max(lineGap * 0.72, math.max(topW, botW) * 0.5 + 3.0);
  }

  // --- Rests ---------------------------------------------------------------------

  static void drawRest(Canvas c, double dur, double cx, double topY, double lineGap, Color col) {
    final double g = math.max(6.5, lineGap);
    final double midY = topY + g * 2.0; // Line 3 (middle staff line)
    final double d = dur.abs() > 0.001 ? dur.abs() : 1.0;
    final fillPaint = fill(col);

    if (d >= 3.5) {
      // Whole rest: solid bar hanging DOWN from line 4 (2nd line from top)
      final double l4Y = topY + g * 1.0;
      final double rw = g * 1.16;
      final double rh = g * 0.48;
      c.drawRect(Rect.fromLTWH(cx - rw * 0.5, l4Y, rw, rh), fillPaint);
    } else if (d >= 1.75) {
      // Half rest: solid bar sitting UP on line 3 (like a top hat)
      final double rw = g * 1.16;
      final double rh = g * 0.48;
      c.drawRect(Rect.fromLTWH(cx - rw * 0.5, midY - rh, rw, rh), fillPaint);
      if ((d - 3.0).abs() < 0.15) {
        c.drawCircle(Offset(cx + rw * 0.5 + g * 0.35, midY - g * 0.48), math.max(2.0, g * 0.17), fillPaint);
      }
    } else if (d <= 0.62) {
      // Eighth rest: round bulb + concave flag curve + angled stem
      final double bulbR = math.max(2.1, g * 0.24);
      final Offset bulbC = Offset(cx - g * 0.24, midY - g * 0.44);
      final Offset tip = Offset(cx + g * 0.36, midY - g * 0.58);
      final Offset foot = Offset(cx - g * 0.14, midY + g * 0.96);
      c.drawCircle(bulbC, bulbR, fillPaint);
      _polyline(c, [
        Offset(bulbC.dx + bulbR * 0.2, bulbC.dy + bulbR * 0.45),
        Offset(cx + g * 0.04, midY - g * 0.20),
        Offset(cx + g * 0.22, midY - g * 0.34),
        tip,
      ], col, math.max(1.8, g * 0.17));
      line(c, tip, foot, col, math.max(1.8, g * 0.17));
    } else {
      // Quarter rest: sculpted classic squiggle with bold center slash + lower C-hook
      final p0 = Offset(cx - g * 0.20, midY - g * 1.24);
      final p1 = Offset(cx + g * 0.26, midY - g * 0.60);
      final p2 = Offset(cx - g * 0.26, midY + g * 0.04);
      final p3 = Offset(cx + g * 0.26, midY + g * 0.60);
      final double thinW = math.max(1.7, g * 0.16);
      final double boldW = math.max(2.8, g * 0.30);
      line(c, p0, p1, col, thinW);
      line(c, p1, p2, col, boldW);
      line(c, p2, p3, col, thinW);
      _polyline(c, [
        p3,
        Offset(cx + g * 0.02, midY + g * 0.52),
        Offset(cx - g * 0.24, midY + g * 0.66),
        Offset(cx - g * 0.26, midY + g * 0.96),
        Offset(cx - g * 0.04, midY + g * 1.20),
        Offset(cx + g * 0.18, midY + g * 1.28),
      ], col, math.max(1.9, g * 0.19));
      if ((d - 1.5).abs() < 0.15) {
        c.drawCircle(Offset(cx + g * 0.56, midY - g * 0.48), math.max(2.0, g * 0.17), fillPaint);
      }
    }
  }

  // --- Ties, beams, flags, noteheads ------------------------------------------------

  static void drawTie(Canvas c, Offset p1, Offset p2, double curveDir, double lineGap, Color col) {
    final double spanX = (p2.dx - p1.dx).abs();
    if (spanX < 4.0) return;
    final double sag = (spanX * 0.20).clamp(lineGap * 0.52, lineGap * 1.28).toDouble();
    final Offset mid = (p1 + p2) * 0.5;
    final Offset ctrlOuter = mid + Offset(0.0, curveDir * (sag + (lineGap * 0.18).clamp(1.8, 3.0)));
    final Offset ctrlInner =
        mid + Offset(0.0, curveDir * math.max(2.0, sag - (lineGap * 0.06).clamp(0.7, 1.3)));
    const int segs = 14;
    final pts = <Offset>[];
    Offset bez(double t, Offset ctrl) {
      final double u = 1.0 - t;
      return p1 * (u * u) + ctrl * (2.0 * u * t) + p2 * (t * t);
    }

    for (int i = 0; i <= segs; i++) {
      pts.add(bez(i / segs, ctrlOuter));
    }
    for (int i = segs; i >= 0; i--) {
      pts.add(bez(i / segs, ctrlInner));
    }
    _polygon(c, pts, col);
  }

  static void drawBeamQuad(Canvas c, Offset p1, Offset p2, double thickness, double stemDir, Color col) {
    // stemDir = -1 (stems up -> beam thickens downward); +1 (stems down -> thickens upward)
    final double dy = -stemDir * thickness;
    _polygon(c, [
      Offset(p1.dx - 0.8, p1.dy),
      Offset(p2.dx + 0.8, p2.dy),
      Offset(p2.dx + 0.8, p2.dy + dy),
      Offset(p1.dx - 0.8, p1.dy + dy),
    ], col);
  }

  static void drawEighthFlag(Canvas c, Offset stemTip, double stemDir, double lineGap, Color col) {
    final double g = lineGap;
    final double inward = -stemDir; // +1 if stem goes up, -1 if stem goes down
    _polyline(c, [
      stemTip,
      stemTip + Offset(g * 0.42, inward * g * 0.32),
      stemTip + Offset(g * 0.74, inward * g * 0.78),
      stemTip + Offset(g * 0.66, inward * g * 1.24),
      stemTip + Offset(g * 0.42, inward * g * 1.54),
    ], col, (g * 0.22).clamp(2.2, 3.4).toDouble());
  }

  static void drawNotehead(Canvas c, Offset center, double rx, double ry, Color col, bool filled,
      [double hollowStroke = 2.8]) {
    const double tilt = -0.25;
    final rect = Rect.fromCenter(center: Offset.zero, width: rx * 2.0, height: ry * 2.0);
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(tilt);
    if (filled) {
      c.drawOval(rect, fill(col));
    } else {
      // Cream interior so staff lines never cut through hollow half/whole notes.
      c.drawOval(rect, fill(paper));
      c.drawOval(rect, stroke(col, hollowStroke, cap: StrokeCap.butt));
    }
    c.restore();
  }

  // --- Clefs & Grand Staff brace ------------------------------------------------

  /// Stylized clef with a compact `TREBLE` / `BASS` caption cleanly centered above the clef.
  static void drawClef(Canvas c, double cx, double topY, double gap, String clef, {bool octaveDown = false}) {
    final bool treble = clef != 'bass';
    final Color badge = treble ? UITheme.blue : UITheme.purple;
    final double centerY = topY + gap * 2.0;
    final double captionFs = gap < 10.5 ? 8.5 : 9.5;
    final double captionH = captionFs + 3.0;
    if (treble) {
      final double gY = topY + gap * 3.0;
      final double spineTop = topY - gap * 0.42;
      line(c, Offset(cx, spineTop), Offset(cx, topY + gap * 4.45), badge, 2.8);
      c.drawCircle(Offset(cx, gY), gap * 0.72, stroke(badge, 2.8, cap: StrokeCap.butt));
      _arc(c, Offset(cx + 3.0, topY + gap * 0.8), gap * 0.75, -math.pi * 0.6, math.pi * 0.65, badge, 2.8);
      final double capTop = math.max(1.5, spineTop - captionH - 1.5);
      CanvasText.paintInRect(
        c,
        'TREBLE',
        Rect.fromLTWH(cx - 22.0, capTop, 44.0, captionH),
        size: captionFs,
        color: badge,
        align: TextAlign.center,
        display: true,
      );
      if (octaveDown) {
        final double fs = (gap * 0.72).clamp(8.5, 11.0).toDouble();
        CanvasText.paintInRect(
          c,
          '8',
          Rect.fromCenter(center: Offset(cx, topY + gap * 4.5 + math.max(6.5, gap * 0.52)), width: 16, height: 14),
          size: fs,
          color: badge,
          display: true,
        );
      }
    } else {
      final double fY = topY + gap;
      final dotFill = fill(badge);
      c.drawCircle(Offset(cx - 6.0, fY), 4.6, dotFill);
      _arc(c, Offset(cx - 2.0, centerY), gap * 1.15, -math.pi * 0.6, math.pi * 0.45, badge, 3.0);
      c.drawCircle(Offset(cx + 13.0, fY - gap * 0.45), 2.8, dotFill);
      c.drawCircle(Offset(cx + 13.0, fY + gap * 0.45), 2.8, dotFill);
      final double capTop = math.max(1.5, topY - captionH - 3.0);
      CanvasText.paintInRect(
        c,
        'BASS',
        Rect.fromLTWH(cx - 20.0, capTop, 40.0, captionH),
        size: captionFs,
        color: badge,
        align: TextAlign.center,
        display: true,
      );
    }
  }

  /// Compact clef glyph without caption for scrolling ribbons and multi-system pages.
  static void drawClefGlyph(Canvas c, double cx, double topY, double gap, String kind,
      [double w = 2.4, bool octaveDown = false]) {
    final Color col = kind == 'treble' ? UITheme.blueShadow : UITheme.purpleShadow;
    final double centerY = topY + gap * 2.0;
    if (kind == 'treble') {
      final double gY = topY + gap * 3.0;
      line(c, Offset(cx, topY - gap * 0.55), Offset(cx, topY + gap * 4.45), col, w);
      c.drawCircle(Offset(cx, gY), gap * 0.64, stroke(col, w));
      c.drawArc(Rect.fromCircle(center: Offset(cx + gap * 0.18, topY + gap * 0.8), radius: gap * 0.66),
          -math.pi * 0.6, math.pi * 1.25, false, stroke(col, w));
      if (octaveDown) {
        final double fs = (gap * 0.72).clamp(7.5, 10.5).toDouble();
        CanvasText.paintInRect(
          c,
          '8',
          Rect.fromCenter(center: Offset(cx, topY + gap * 4.45 + math.max(5.0, gap * 0.52)), width: 14, height: 12),
          size: fs,
          color: col,
          display: true,
        );
      }
    } else {
      final double fY = topY + gap;
      final dotFill = fill(col);
      c.drawCircle(Offset(cx - gap * 0.38, fY), (gap * 0.34).clamp(2.4, 4.2).toDouble(), dotFill);
      c.drawArc(Rect.fromCircle(center: Offset(cx - gap * 0.14, centerY), radius: gap * 1.02), -math.pi * 0.6,
          math.pi * 1.05, false, stroke(col, w + 0.1));
      final double dr = (gap * 0.21).clamp(1.5, 2.6).toDouble();
      c.drawCircle(Offset(cx + gap * 0.88, fY - gap * 0.42), dr, dotFill);
      c.drawCircle(Offset(cx + gap * 0.88, fY + gap * 0.42), dr, dotFill);
    }
  }

  /// Curly Grand Staff brace spanning from [topY] to [botY].
  static void drawGrandBrace(Canvas c, double x, double topY, double botY, Color col) {
    final double midY = (topY + botY) * 0.5;
    final double h = botY - topY;
    final double bow = (h * 0.085).clamp(5.0, 8.5).toDouble();
    final pts = <Offset>[
      Offset(x, topY),
      Offset(x - bow * 0.72, topY + h * 0.09),
      Offset(x - bow * 0.48, topY + h * 0.28),
      Offset(x - bow * 0.58, midY - h * 0.08),
      Offset(x - bow * 1.15, midY),
      Offset(x - bow * 0.58, midY + h * 0.08),
      Offset(x - bow * 0.48, botY - h * 0.28),
      Offset(x - bow * 0.72, botY - h * 0.09),
      Offset(x, botY),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    c.drawPath(path, stroke(col, 2.1, join: StrokeJoin.round));
  }
}

// ==============================================================================
// LAYOUT (shared by painter and tap hit-testing)
// ==============================================================================

class _NoteItem {
  _NoteItem({
    required this.idx,
    required this.midi,
    required this.dur,
    required this.isRest,
    required this.nx,
    required this.ny,
    required this.step,
    required this.acc,
    required this.targetClef,
    required this.topY,
    required this.bottomY,
    required this.col,
    required this.isActive,
    required this.isDone,
    required this.displayName,
  });

  final int idx;
  final int midi;
  final double dur;
  final bool isRest;
  final double nx;
  final double ny;
  final int step;
  final String acc;
  final String targetClef;
  final double topY;
  final double bottomY;
  final Color col;
  final bool isActive;
  final bool isDone;
  final String displayName;
  bool beamed = false;
}

class _StaffLayout {
  _StaffLayout({
    required this.grand,
    required this.padX,
    required this.lineGap,
    required this.topT,
    required this.botT,
    required this.topB,
    required this.botB,
    required this.ksStart,
    required this.tsCenter,
    required this.startX,
    required this.availW,
    required this.items,
  });

  final bool grand;
  final double padX;
  final double lineGap;
  final double topT;
  final double botT;
  final double topB; // bass staff (grand only; mirrors treble otherwise)
  final double botB;
  final double ksStart;
  final double tsCenter; // < 0 when no time signature
  final double startX;
  final double availW;
  final List<_NoteItem> items;

  static _StaffLayout compute(StaffWidget w, Size size) {
    final bool grand = w.clef == 'grand';
    final bool hasTs = w.timeSignature.trim().isNotEmpty;
    final int count = w.midis.length;
    final bool isStacked = w.stackedChord && count >= 2;

    // Pre-scan pitches to detect inline accidentals (#/b/n) so narrow staves
    // widen horizontal note spacing and avoid accidental ↔ stem collisions.
    final preSteps = <int>[];
    final preAccs = <String>[];
    final preNames = <String>[];
    final preClefs = <String>[];
    final preRests = <bool>[];
    final preDurs = <double>[];
    int inlineAccCount = 0;
    for (int i = 0; i < count; i++) {
      final int midi = w.midis[i];
      final double dur = i < w.durations.length ? w.durations[i] : 1.0;
      final bool isRest = midi < 0 || dur < 0.0;
      final double absDur = dur.abs() > 0.001 ? dur.abs() : 1.0;
      String targetClef = w.clef;
      if (grand) {
        targetClef = (isRest || midi >= 60) ? 'treble' : 'bass';
      }
      int step = 4;
      String acc = '';
      String name = '';
      if (!isRest) {
        final int shift = targetClef == 'treble' ? w.displayOctaveShift : 0;
        final info = MusicTheory.midiToStaffStepInKey(midi + shift,
            clef: targetClef, keySig: w.keySignature, preferFlats: w.preferFlats);
        step = (info['step'] as num).toInt();
        acc = info['accidental'].toString();
        if (acc.isNotEmpty) inlineAccCount++;
        if (shift == 0) {
          name = info['display_name'].toString();
        } else {
          final soundInfo = MusicTheory.midiToStaffStepInKey(midi,
              clef: targetClef, keySig: w.keySignature, preferFlats: w.preferFlats);
          name = soundInfo['display_name'].toString();
        }
      }
      preSteps.add(step);
      preAccs.add(acc);
      preNames.add(name);
      preClefs.add(targetClef);
      preRests.add(isRest);
      preDurs.add(absDur);
    }

    final bool tightAcc = !isStacked && inlineAccCount > 0 && count >= 2;
    final bool compactAccW = tightAcc && size.width < 420.0;

    double padX, lineGap, topT, botT, topB, botB, ksStart, tsCenter = -1.0, cursorX, startX;
    if (grand) {
      padX = compactAccW ? 18.0 : 24.0;
      lineGap = (size.height * 0.068).clamp(8.5, 13.5).toDouble();
      final double staffH = lineGap * 4.0;
      final double gapBetween = lineGap * 3.0;
      final double totalH = staffH * 2.0 + gapBetween;
      topT = (size.height - totalH) * 0.5;
      botT = topT + staffH;
      topB = botT + gapBetween;
      botB = topB + staffH;
      ksStart = padX + 48.0;
      final double afterT =
          StaffEngraving._keySignature(null, 'treble', w.keySignature, ksStart, botT, lineGap, StaffEngraving.ink, -1);
      final double afterB =
          StaffEngraving._keySignature(null, 'bass', w.keySignature, ksStart, botB, lineGap, StaffEngraving.ink, -1);
      cursorX = math.max(afterT, afterB);
      if (hasTs) {
        tsCenter = cursorX + (lineGap * 0.65).clamp(8.0, 12.5);
        cursorX = StaffEngraving._timeSignature(null, w.timeSignature, tsCenter, topT, lineGap, StaffEngraving.ink) + 4.0;
      }
      startX = math.max(padX + (compactAccW ? 64.0 : 74.0), cursorX + 8.0);
    } else {
      padX = compactAccW ? 14.0 : 20.0;
      lineGap = (size.height * 0.115).clamp(11.0, 17.0).toDouble();
      // Gently scale lineGap down when many inline accidentals share a narrow 360px staff
      // so every sharp/flat/natural clears the preceding note's stem comfortably.
      if (tightAcc) {
        final double estAvail = math.max(70.0, size.width - (padX + 74.0) - padX - 8.0);
        final double perSlot = estAvail / (count + inlineAccCount * 0.32);
        final double maxSafeGap = (perSlot / 2.45).clamp(9.5, 17.0);
        if (maxSafeGap < lineGap) lineGap = maxSafeGap;
      }
      // Keep upper/lower ledger-line notes (e.g. D6/E6 on Dizi/World Scales) and active
      // halos comfortably inside the vertical staff box without clipping at top or bottom.
      int maxStep = 8;
      int minStep = 0;
      for (int i = 0; i < count; i++) {
        if (preRests[i]) continue;
        if (preSteps[i] > maxStep) maxStep = preSteps[i];
        if (preSteps[i] < minStep) minStep = preSteps[i];
      }
      final double aboveStaff = math.max(1.5, (maxStep - 8) * 0.5 + 0.85);
      final double belowStaff = math.max(1.4, -minStep * 0.5 + (w.showNoteNames ? 2.1 : 1.1));
      final double neededUnits = 4.0 + aboveStaff + belowStaff;
      final double maxFitGap = ((size.height - 8.0) / neededUnits).clamp(8.5, 17.0);
      if (maxFitGap < lineGap) lineGap = maxFitGap;
      final double fittedStaffH = lineGap * 4.0;
      final double minTop = math.max(15.0, aboveStaff * lineGap + 4.0);
      final double maxTop = math.max(minTop, size.height - fittedStaffH - belowStaff * lineGap - 4.0);
      topT = ((size.height - fittedStaffH) * 0.5).clamp(minTop, maxTop);
      botT = topT + fittedStaffH;
      topB = topT;
      botB = botT;
      // Reserve horizontal room right of the centered TREBLE caption before key signatures.
      ksStart = padX + (compactAccW ? 50.0 : 58.0);
      cursorX = StaffEngraving._keySignature(null, w.clef, w.keySignature, ksStart, botT, lineGap, StaffEngraving.ink, -1);
      if (hasTs) {
        tsCenter = cursorX + (lineGap * 0.65).clamp(9.0, 14.0);
        cursorX = StaffEngraving._timeSignature(null, w.timeSignature, tsCenter, topT, lineGap, StaffEngraving.ink) + 4.0;
      }
      startX = math.max(padX + (compactAccW ? 66.0 : 82.0), cursorX + (compactAccW ? 6.0 : 8.0));
    }
    final double availW = math.max(70.0, size.width - startX - padX - (compactAccW ? 6.0 : 14.0));

    // Weighted horizontal x centers: notes carrying an inline accidental get
    // extra left clearance so accidentals never collide with prior stems.
    final noteXs = List<double>.filled(count, startX + availW * 0.5);
    if (!isStacked && count > 0) {
      if (!tightAcc) {
        for (int i = 0; i < count; i++) {
          noteXs[i] = startX + availW * (i + 0.5) / count;
        }
      } else {
        const double accLeftExtra = 0.42;
        final leftW = <double>[
          for (int i = 0; i < count; i++) 0.5 + (preAccs[i].isNotEmpty ? accLeftExtra : 0.0)
        ];
        final double totalW = leftW.fold<double>(0.0, (a, b) => a + b + 0.5);
        double cursor = 0.0;
        for (int i = 0; i < count; i++) {
          cursor += leftW[i];
          noteXs[i] = startX + availW * (cursor / totalW);
          cursor += 0.5;
        }
      }
    }

    final items = <_NoteItem>[];
    for (int i = 0; i < count; i++) {
      final int midi = w.midis[i];
      final bool isRest = preRests[i];
      final double absDur = preDurs[i];
      final double nx = noteXs[i];

      final String targetClef = preClefs[i];
      final double tY = (grand && targetClef == 'bass') ? topB : topT;
      final double bY = (grand && targetClef == 'bass') ? botB : botT;

      final bool isDone = i < w.completedCount;
      final bool isActive = i == w.highlightIndex;
      Color col = StaffEngraving.ink;
      if (isDone) {
        col = UITheme.greenShadow;
      } else if (!isRest && w.colorNotes) {
        col = MusicTheory.midiToColor(midi);
      }

      final int step = preSteps[i];
      final String acc = preAccs[i];
      final String name = preNames[i];
      final double ny = isRest ? (tY + lineGap * 2.0) : (bY - step * (lineGap * 0.5));

      items.add(_NoteItem(
        idx: i,
        midi: midi,
        dur: absDur,
        isRest: isRest,
        nx: nx,
        ny: ny,
        step: step,
        acc: acc,
        targetClef: targetClef,
        topY: tY,
        bottomY: bY,
        col: col,
        isActive: isActive,
        isDone: isDone,
        displayName: name,
      ));
    }

    return _StaffLayout(
      grand: grand,
      padX: padX,
      lineGap: lineGap,
      topT: topT,
      botT: botT,
      topB: topB,
      botB: botB,
      ksStart: ksStart,
      tsCenter: tsCenter,
      startX: startX,
      availW: availW,
      items: items,
    );
  }
}

// ==============================================================================
// PAINTER
// ==============================================================================

class _StaffPainter extends CustomPainter {
  _StaffPainter(this.w);

  final StaffWidget w;

  static const Color _lineCol = StaffEngraving.staffLine;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    canvas.drawRRect(rrect, Paint()..color = StaffEngraving.paper);
    canvas.save();
    canvas.clipRRect(rrect);

    if (w.rhythmSymbol.isNotEmpty) {
      _paintRhythmSymbol(canvas, size);
    } else {
      final layout = _StaffLayout.compute(w, size);
      if (layout.grand) {
        _paintGrandStaff(canvas, size, layout);
      } else {
        _paintSingleStaff(canvas, size, layout);
      }
      if (layout.items.isNotEmpty) {
        _paintItems(canvas, layout);
        if (w.showNoteNames) _paintNoteNames(canvas, size, layout);
      }
    }

    canvas.restore();
    canvas.drawRRect(
      rrect.deflate(0.75),
      Paint()
        ..color = UITheme.borderSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _paintSingleStaff(Canvas canvas, Size size, _StaffLayout l) {
    final double g = l.lineGap;
    for (int i = 0; i < 5; i++) {
      final double ly = l.topT + i * g;
      StaffEngraving.line(canvas, Offset(l.padX, ly), Offset(size.width - l.padX, ly), _lineCol, 1.8);
    }
    StaffEngraving.line(canvas, Offset(l.padX, l.topT), Offset(l.padX, l.botT), _lineCol, 3.0);
    StaffEngraving.drawClef(canvas, l.padX + 24.0, l.topT, g, w.clef, octaveDown: w.displayOctaveShift == 12);
    StaffEngraving.drawKeySignature(canvas, w.clef, w.keySignature, l.ksStart, l.botT, g, StaffEngraving.ink);
    if (l.tsCenter >= 0) {
      StaffEngraving.drawTimeSignature(canvas, w.timeSignature, l.tsCenter, l.topT, g, StaffEngraving.ink);
    }
  }

  void _paintGrandStaff(Canvas canvas, Size size, _StaffLayout l) {
    final double g = l.lineGap;
    final double px = l.padX;
    // Connecting Grand Staff barline & purple brace
    StaffEngraving.line(canvas, Offset(px, l.topT), Offset(px, l.botB), _lineCol, 3.0);
    StaffEngraving.line(canvas, Offset(px - 6.0, l.topT + 2.0), Offset(px - 6.0, l.botB - 2.0), UITheme.purple, 2.4);
    StaffEngraving.line(canvas, Offset(px - 6.0, l.topT + 2.0), Offset(px, l.topT + 2.0), UITheme.purple, 2.4);
    StaffEngraving.line(canvas, Offset(px - 6.0, l.botB - 2.0), Offset(px, l.botB - 2.0), UITheme.purple, 2.4);

    for (int i = 0; i < 5; i++) {
      final double ty = l.topT + i * g;
      final double by = l.topB + i * g;
      StaffEngraving.line(canvas, Offset(px, ty), Offset(size.width - px, ty), _lineCol, 1.6);
      StaffEngraving.line(canvas, Offset(px, by), Offset(size.width - px, by), _lineCol, 1.6);
    }

    StaffEngraving.drawClef(canvas, px + 20.0, l.topT, g, 'treble', octaveDown: w.displayOctaveShift == 12);
    StaffEngraving.drawClef(canvas, px + 20.0, l.topB, g, 'bass');
    StaffEngraving.drawKeySignature(canvas, 'treble', w.keySignature, l.ksStart, l.botT, g, StaffEngraving.ink);
    StaffEngraving.drawKeySignature(canvas, 'bass', w.keySignature, l.ksStart, l.botB, g, StaffEngraving.ink);
    if (l.tsCenter >= 0) {
      StaffEngraving.drawTimeSignature(canvas, w.timeSignature, l.tsCenter, l.topT, g, StaffEngraving.ink);
      StaffEngraving.drawTimeSignature(canvas, w.timeSignature, l.tsCenter, l.topB, g, StaffEngraving.ink);
    }
  }

  void _paintItems(Canvas canvas, _StaffLayout l) {
    final double g = l.lineGap;
    final items = l.items;
    if (w.stackedChord && items.length >= 2) {
      _paintStackedChord(canvas, l);
      return;
    }

    // 1. Pair consecutive non-rest eighth notes (dur <= 0.55) on the same staff into beamed pairs
    final beamPairs = <List<int>>[];
    int idx = 0;
    while (idx < items.length) {
      if (idx + 1 < items.length) {
        final a = items[idx];
        final b = items[idx + 1];
        final bool aOk = !a.isRest && a.dur <= 0.55;
        final bool bOk = !b.isRest && b.dur <= 0.55;
        if (aOk && bOk && a.targetClef == b.targetClef) {
          a.beamed = true;
          b.beamed = true;
          beamPairs.add([idx, idx + 1]);
          idx += 2;
          continue;
        }
      }
      idx += 1;
    }

    // 2. Highlights, ledger lines, noteheads, dots, accidentals, rests, individual stems
    for (final item in items) {
      final double nx = item.nx;
      final double ny = item.ny;
      final Color col = item.col;
      final double dur = item.dur;

      if (item.isActive) {
        canvas.drawCircle(Offset(nx, ny), g * 1.12, StaffEngraving.fill(UITheme.yellow.withValues(alpha: 0.34)));
        canvas.drawCircle(
            Offset(nx, ny), g * 1.12, StaffEngraving.stroke(UITheme.orange, 2.0, cap: StrokeCap.butt));
      }

      if (item.isRest) {
        StaffEngraving.drawRest(canvas, dur, nx, item.topY, g, col);
        continue;
      }

      final int step = item.step;
      StaffEngraving.drawLedgerLines(canvas, nx, item.bottomY, g, step, step, _lineCol);

      final bool isWhole = dur >= 3.5;
      final bool isHollow = dur >= 1.75;
      final bool isEighth = dur <= 0.62;
      final bool isDotted = StaffEngraving.isDottedDuration(dur);

      final double rx = g * (isWhole ? 0.62 : 0.54);
      final double ry = g * 0.41;
      StaffEngraving.drawNotehead(canvas, Offset(nx, ny), rx, ry, col, !isHollow);

      // Augmentation dot (nudged into adjacent space when note sits on a line)
      if (isDotted) {
        final double dotY = MusicTheory.posMod(step, 2) == 0 ? ny - g * 0.24 : ny;
        canvas.drawCircle(Offset(nx + rx + (g * 0.36).clamp(4.0, 6.0), dotY), (g * 0.17).clamp(2.0, 3.0).toDouble(),
            StaffEngraving.fill(col));
      }

      // Individual stem + flag (skipped for whole notes and beamed pairs)
      if (!isWhole && !item.beamed) {
        final double stemLen = g * 2.85;
        if (step < 4) {
          final double sx = nx + rx * 0.88;
          final tip = Offset(sx, ny - stemLen);
          StaffEngraving.line(canvas, Offset(sx, ny), tip, col, 2.1);
          if (isEighth) StaffEngraving.drawEighthFlag(canvas, tip, -1.0, g, col);
        } else {
          final double sx = nx - rx * 0.88;
          final tip = Offset(sx, ny + stemLen);
          StaffEngraving.line(canvas, Offset(sx, ny), tip, col, 2.1);
          if (isEighth) StaffEngraving.drawEighthFlag(canvas, tip, 1.0, g, col);
        }
      }

      // Vector sharp / flat / natural to the left of the notehead
      if (item.acc.isNotEmpty) {
        StaffEngraving.drawAccidental(canvas, item.acc, Offset(nx - g * 1.18, ny), g * 1.04, col);
      }
    }

    // 3. Beamed eighth-note stems & slanted beams
    for (final pair in beamPairs) {
      final a = items[pair[0]];
      final b = items[pair[1]];
      final double avgStep = (a.step + b.step) * 0.5;
      final double stemDir = avgStep < 4.0 ? -1.0 : 1.0;
      final double rx = g * 0.54;
      final double sx1 = a.nx + (-stemDir) * rx * 0.88;
      final double sx2 = b.nx + (-stemDir) * rx * 0.88;
      final double ny1 = a.ny;
      final double ny2 = b.ny;

      final double baseLen = g * 2.85;
      final double minLen = g * 2.10;
      double t1 = ny1 + stemDir * baseLen;
      double t2 = ny2 + stemDir * baseLen;
      final double maxDy = g * 1.05;
      if ((t2 - t1).abs() > maxDy) {
        final double midT = (t1 + t2) * 0.5;
        final double sgn = t2 > t1 ? 1.0 : -1.0;
        t1 = midT - sgn * maxDy * 0.5;
        t2 = midT + sgn * maxDy * 0.5;
      }
      if (stemDir < 0.0) {
        final double pushUp = math.max(0.0, math.max(t1 - (ny1 - minLen), t2 - (ny2 - minLen)));
        t1 -= pushUp;
        t2 -= pushUp;
      } else {
        final double pushDn = math.max(0.0, math.max((ny1 + minLen) - t1, (ny2 + minLen) - t2));
        t1 += pushDn;
        t2 += pushDn;
      }

      final Color beamCol = a.col == b.col ? a.col : StaffEngraving.ink;
      StaffEngraving.line(canvas, Offset(sx1, ny1), Offset(sx1, t1), a.col, 2.1);
      StaffEngraving.line(canvas, Offset(sx2, ny2), Offset(sx2, t2), b.col, 2.1);
      StaffEngraving.drawBeamQuad(
          canvas, Offset(sx1, t1), Offset(sx2, t2), (g * 0.34).clamp(3.4, 5.2).toDouble(), stemDir, beamCol);
    }

    // 4. Ties (curve away from the stem side)
    for (int i = 0; i + 1 < items.length && i < w.ties.length; i++) {
      if (!w.ties[i]) continue;
      final a = items[i];
      final b = items[i + 1];
      if (a.isRest || b.isRest || a.targetClef != b.targetClef) continue;
      final double curveDir = a.step < 4 ? 1.0 : -1.0;
      final double rx = g * 0.54;
      final double ry = g * 0.41;
      final p1 = Offset(a.nx + rx * 0.9, a.ny + curveDir * ry * 0.9);
      final p2 = Offset(b.nx - rx * 0.9, b.ny + curveDir * ry * 0.9);
      StaffEngraving.drawTie(canvas, p1, p2, curveDir, g, a.isDone ? a.col : (a.col == b.col ? a.col : StaffEngraving.ink));
    }
  }

  /// Renders vertically stacked chord tones with textbook 2nd-interval side-offset.
  void _paintStackedChord(Canvas canvas, _StaffLayout l) {
    final double g = l.lineGap;
    final byClef = <String, List<_NoteItem>>{};
    for (final it in l.items) {
      if (it.isRest) continue;
      byClef.putIfAbsent(it.targetClef, () => <_NoteItem>[]).add(it);
    }

    for (final group in byClef.values) {
      if (group.isEmpty) continue;
      group.sort((a, b) {
        final cmp = a.step.compareTo(b.step);
        return cmp != 0 ? cmp : a.midi.compareTo(b.midi);
      });

      final double nx = group.first.nx;
      final double bottomY = group.first.bottomY;
      final int minStep = group.first.step;
      final int maxStep = group.last.step;
      final double avgStep = group.fold<int>(0, (sum, it) => sum + it.step) / group.length;
      final bool stemUp = avgStep < 4.0;

      final double dur = group.first.dur;
      final bool isWhole = dur >= 3.5;
      final bool isHollow = dur >= 1.75;
      final bool isEighth = dur <= 0.62;
      final bool isDotted = StaffEngraving.isDottedDuration(dur);
      final double rx = g * (isWhole ? 0.62 : 0.54);
      final double ry = g * 0.41;

      final headXs = List<double>.filled(group.length, nx);
      if (stemUp) {
        for (int i = 1; i < group.length; i++) {
          if (group[i].step == group[i - 1].step + 1 && headXs[i - 1] == nx) {
            headXs[i] = nx + rx * 1.72;
          }
        }
      } else {
        for (int i = group.length - 2; i >= 0; i--) {
          if (group[i].step == group[i + 1].step - 1 && headXs[i + 1] == nx) {
            headXs[i] = nx - rx * 1.72;
          }
        }
      }

      double minHeadX = nx, maxHeadX = nx;
      for (final hx in headXs) {
        minHeadX = math.min(minHeadX, hx);
        maxHeadX = math.max(maxHeadX, hx);
      }

      // Highlight halo around active chord tone(s)
      for (int i = 0; i < group.length; i++) {
        if (group[i].isActive) {
          canvas.drawCircle(
            Offset(headXs[i], group[i].ny),
            g * 1.12,
            StaffEngraving.fill(UITheme.yellow.withValues(alpha: 0.34)),
          );
          canvas.drawCircle(
            Offset(headXs[i], group[i].ny),
            g * 1.12,
            StaffEngraving.stroke(UITheme.orange, 2.0, cap: StrokeCap.butt),
          );
        }
      }

      // Ledger lines spanning any side-offset noteheads
      final double ledgerLeft = minHeadX - g * 0.95;
      final double ledgerRight = maxHeadX + g * 0.95;
      for (int s = -2; s >= minStep; s -= 2) {
        final double ly = bottomY - s * (g * 0.5);
        StaffEngraving.line(canvas, Offset(ledgerLeft, ly), Offset(ledgerRight, ly), _lineCol, 1.7);
      }
      for (int s = 10; s <= maxStep; s += 2) {
        final double ly = bottomY - s * (g * 0.5);
        StaffEngraving.line(canvas, Offset(ledgerLeft, ly), Offset(ledgerRight, ly), _lineCol, 1.7);
      }

      // Noteheads, augmentation dots & staggered accidentals
      final bool hasLeftShift = minHeadX < nx - 1.0;
      final double accBaseDx = hasLeftShift ? (rx * 1.72 + g * 1.12) : (g * 1.18);
      int accSlot = 0;
      int lastAccStep = -999;
      for (int i = 0; i < group.length; i++) {
        final item = group[i];
        final double hx = headXs[i];
        StaffEngraving.drawNotehead(canvas, Offset(hx, item.ny), rx, ry, item.col, !isHollow);
        if (isDotted) {
          final double dotY = MusicTheory.posMod(item.step, 2) == 0 ? item.ny - g * 0.24 : item.ny;
          canvas.drawCircle(
            Offset(maxHeadX + rx + (g * 0.36).clamp(4.0, 6.0), dotY),
            (g * 0.17).clamp(2.0, 3.0).toDouble(),
            StaffEngraving.fill(item.col),
          );
        }
        if (item.acc.isNotEmpty) {
          accSlot = (item.step - lastAccStep).abs() < 4 ? accSlot + 1 : 0;
          lastAccStep = item.step;
          final double ax = nx - accBaseDx - accSlot * g * 0.84;
          StaffEngraving.drawAccidental(canvas, item.acc, Offset(ax, item.ny), g * 1.02, item.col);
        }
      }

      // Shared vertical stem & optional eighth flag
      if (!isWhole) {
        final Color stemCol = group.every((it) => it.col == group.first.col)
            ? group.first.col
            : StaffEngraving.ink;
        final double stemLen = g * 2.85;
        final double yBot = group.first.ny;
        final double yTop = group.last.ny;
        if (stemUp) {
          final double sx = nx + rx * 0.88;
          final tip = Offset(sx, yTop - stemLen);
          StaffEngraving.line(canvas, Offset(sx, yBot), tip, stemCol, 2.1);
          if (isEighth) StaffEngraving.drawEighthFlag(canvas, tip, -1.0, g, stemCol);
        } else {
          final double sx = nx - rx * 0.88;
          final tip = Offset(sx, yBot + stemLen);
          StaffEngraving.line(canvas, Offset(sx, yTop), tip, stemCol, 2.1);
          if (isEighth) StaffEngraving.drawEighthFlag(canvas, tip, 1.0, g, stemCol);
        }
      }
    }
  }

  void _paintNoteNames(Canvas canvas, Size size, _StaffLayout l) {
    final double g = l.lineGap;
    final double fs = (g * 0.78).clamp(9.0, 12.0).toDouble();
    final double staffBottom = l.botB;
    if (w.stackedChord && l.items.length >= 2) {
      final pitched = [for (final it in l.items) if (!it.isRest && it.displayName.isNotEmpty) it]
        ..sort((a, b) => a.midi.compareTo(b.midi));
      if (pitched.isEmpty) return;
      final label = pitched.map((it) => it.displayName).join(' · ');
      final sz = CanvasText.measure(label, size: fs, display: true);
      final double maxNy = pitched.map((it) => it.ny).reduce(math.max);
      double top = math.max(staffBottom + g * 1.0, maxNy + g * 0.75);
      top = math.min(top, size.height - sz.height - 2.0);
      top = math.max(top, 2.0);
      final double left = (pitched.first.nx - sz.width * 0.5)
          .clamp(2.0, math.max(2.0, size.width - sz.width - 2.0))
          .toDouble();
      CanvasText.paint(canvas, label, Offset(left, top), size: fs, color: UITheme.textMuted, display: true);
      return;
    }
    for (final item in l.items) {
      if (item.isRest || item.displayName.isEmpty) continue;
      final Color col = item.col == StaffEngraving.ink ? UITheme.textMuted : UITheme.darken(item.col, 0.12);
      final sz = CanvasText.measure(item.displayName, size: fs, display: true);
      double top = math.max(staffBottom + g * 1.0, item.ny + g * 0.75);
      top = math.min(top, size.height - sz.height - 2.0);
      top = math.max(top, 2.0);
      final double left =
          (item.nx - sz.width * 0.5).clamp(2.0, math.max(2.0, size.width - sz.width - 2.0)).toDouble();
      CanvasText.paint(canvas, item.displayName, Offset(left, top), size: fs, color: col, display: true);
    }
  }

  // --- Rhythm symbol cards ---------------------------------------------------------

  void _miniCardStaff(Canvas canvas, Size size, double cx, double midY, double gap) {
    final double halfW = math.min(size.width * 0.34, 110.0);
    final double topY = midY - gap * 2.0;
    final p = Paint()
      ..color = const Color.fromRGBO(54, 64, 87, 0.26)
      ..strokeWidth = 1.5;
    for (int i = 0; i < 5; i++) {
      final double ly = topY + i * gap;
      canvas.drawLine(Offset(cx - halfW, ly), Offset(cx + halfW, ly), p);
    }
  }

  void _paintRhythmSymbol(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.5 + 8.0);
    String label = '';
    void stem(Offset from, double len, Color col, double width) =>
        StaffEngraving.line(canvas, from, Offset(from.dx, from.dy - len), col, width);

    switch (w.rhythmSymbol) {
      case 'quarter':
        StaffEngraving.drawNotehead(canvas, c, 16.0, 12.0, UITheme.red, true);
        stem(Offset(c.dx + 14.0, c.dy), 54.0, UITheme.red, 4.0);
        label = 'Quarter Note';
      case 'half':
        StaffEngraving.drawNotehead(canvas, c, 16.0, 12.0, UITheme.blue, false);
        stem(Offset(c.dx + 14.0, c.dy), 54.0, UITheme.blue, 4.0);
        label = 'Half Note';
      case 'dotted_half':
        final dh = c + const Offset(-8.0, 0.0);
        StaffEngraving.drawNotehead(canvas, dh, 16.0, 12.0, UITheme.teal, false);
        stem(Offset(dh.dx + 14.0, dh.dy), 54.0, UITheme.teal, 4.0);
        canvas.drawCircle(Offset(dh.dx + 28.0, dh.dy), 5.5, StaffEngraving.fill(UITheme.teal));
        label = 'Dotted Half Note (3 Beats)';
      case 'whole':
        StaffEngraving.drawNotehead(canvas, c - const Offset(0, 12.0), 20.0, 13.0, UITheme.green, false);
        label = 'Whole Note';
      case 'eighth_pair':
        final c1 = c + const Offset(-24.0, 0.0);
        final c2 = c + const Offset(24.0, 0.0);
        StaffEngraving.drawNotehead(canvas, c1, 14.0, 10.0, UITheme.orange, true);
        StaffEngraving.drawNotehead(canvas, c2, 14.0, 10.0, UITheme.orange, true);
        stem(Offset(c1.dx + 12.0, c1.dy), 50.0, UITheme.orange, 3.5);
        stem(Offset(c2.dx + 12.0, c2.dy), 50.0, UITheme.orange, 3.5);
        StaffEngraving.line(canvas, Offset(c1.dx + 11.0, c1.dy - 50.0), Offset(c2.dx + 13.0, c2.dy - 50.0),
            UITheme.orange, 7.0);
        label = 'Pair of Eighth Notes';
      case 'quarter_rest':
        _miniCardStaff(canvas, size, c.dx, c.dy - 12.0, 16.0);
        StaffEngraving.drawRest(canvas, 1.0, c.dx, c.dy - 12.0 - 32.0, 16.0, UITheme.purple);
        label = 'Quarter Rest (1 Beat)';
      case 'half_rest':
        _miniCardStaff(canvas, size, c.dx, c.dy - 12.0, 16.0);
        StaffEngraving.drawRest(canvas, 2.0, c.dx, c.dy - 12.0 - 32.0, 16.0, UITheme.blue);
        label = 'Half Rest (2 Beats)';
      case 'whole_rest':
        _miniCardStaff(canvas, size, c.dx, c.dy - 12.0, 16.0);
        StaffEngraving.drawRest(canvas, 4.0, c.dx, c.dy - 12.0 - 32.0, 16.0, UITheme.green);
        label = 'Whole Rest (4 Beats)';
      case 'eighth_rest':
        _miniCardStaff(canvas, size, c.dx, c.dy - 12.0, 16.0);
        StaffEngraving.drawRest(canvas, 0.5, c.dx, c.dy - 12.0 - 32.0, 16.0, UITheme.orange);
        label = 'Eighth Rest (1/2 Beat)';
      case 'sharp_flat_natural':
        final double span = math.min(size.width * 0.28, 92.0);
        final double gy = c.dy - 16.0;
        final double gh = (size.height * 0.21).clamp(20.0, 30.0).toDouble();
        StaffEngraving.drawAccidental(canvas, '#', Offset(c.dx - span, gy), gh, UITheme.red);
        StaffEngraving.drawAccidental(canvas, 'b', Offset(c.dx, gy + 4.0), gh, UITheme.blue);
        StaffEngraving.drawAccidental(canvas, 'n', Offset(c.dx + span, gy), gh, UITheme.green);
        final captions = <(String, Color, double)>[
          ('Sharp', UITheme.redShadow, c.dx - span),
          ('Flat', UITheme.blueShadow, c.dx),
          ('Natural', UITheme.greenShadow, c.dx + span),
        ];
        for (final (text, col, x) in captions) {
          final double tw = CanvasText.measure(text, size: 12, display: true).width;
          CanvasText.paintBaseline(canvas, text, x - tw * 0.5, gy + gh + 10.0,
              size: 12, color: col, display: true);
        }
        label = 'Sharp · Flat · Natural';
      default:
        break;
    }

    if (label.isNotEmpty) {
      double fs = 14;
      double tw = CanvasText.measure(label, size: fs, display: true).width;
      while (fs > 10 && tw > size.width - 16.0) {
        fs -= 1;
        tw = CanvasText.measure(label, size: fs, display: true).width;
      }
      CanvasText.paintBaseline(canvas, label, (size.width - tw) * 0.5, size.height - 10.0,
          size: fs, color: UITheme.textMuted, display: true);
    }
  }

  @override
  bool shouldRepaint(covariant _StaffPainter old) {
    final o = old.w;
    return !listEquals(o.midis, w.midis) ||
        !listEquals(o.durations, w.durations) ||
        o.clef != w.clef ||
        o.keySignature != w.keySignature ||
        o.timeSignature != w.timeSignature ||
        o.preferFlats != w.preferFlats ||
        o.colorNotes != w.colorNotes ||
        o.showNoteNames != w.showNoteNames ||
        o.highlightIndex != w.highlightIndex ||
        o.completedCount != w.completedCount ||
        o.rhythmSymbol != w.rhythmSymbol ||
        !listEquals(o.ties, w.ties) ||
        o.displayOctaveShift != w.displayOctaveShift ||
        o.stackedChord != w.stackedChord ||
        o.tappable != w.tappable ||
        o.height != w.height;
  }
}
