// Warm Studio Ghibli Storybook Pop Lead Sheet & Groove Coach.
//
// Matches the Global Songbook parchment sheet-music aesthetic (AGENTS.md §2):
//  - Top row: real 4-bar Pop Lead Sheet on ivory parchment with vertical measure
//    barlines, a colored section ribbon (VERSE / PRE-CHORUS / CHORUS), bold chord
//    symbols + Nashville numerals, and rhythmic slash notation (/ / / /) per bar.
//  - Bottom row: 8-slot eighth-note groove strip (1 & 2 & 3 & 4 &) showing
//    terracotta ↓ / sky-blue ↑ strum arrows (Guitar/Ukulele), LH Bass / RH Chord
//    beats (Piano), or melodic pulse beats (Strings/Winds/Voice).
//
// Responsive: on `< 560dp` widths the left ribbon/summary cards collapse into a
// slim top banner so the 4 bars and 8 groove pills keep readable widths at 360dp.
//
// Performance: pure CustomPainter. The only Ticker is the hit-flash
// AnimationController, which runs ~0.3s after a hit and then stops (zero idle frames).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';

class PopBandStageWidget extends StatefulWidget {
  const PopBandStageWidget({
    super.key,
    this.bars = const [],
    this.activeBarIndex = 0,
    this.activeSlotIndex = -1,
    this.grooveId = 'island_strum',
    this.instrumentId = MusicTheory.instrumentPiano,
    this.hideCues = false,
    this.isRunning = false,
    this.countInNum = 0,
    this.grooveHits = 0,
    this.grooveTotal = 0,
    this.hitFlashSerial = 0,
    this.height,
  });

  /// Lead-sheet bars: `{'chord': 'C', 'roman': 'I', 'section_name': 'Verse', 'hit': false}`.
  final List<Map<String, dynamic>> bars;

  /// Index into [bars] of the bar currently playing (pages of 4 bars).
  final int activeBarIndex;

  /// 0..7 eighth-note slot inside the current bar (-1 = none).
  final int activeSlotIndex;

  /// Key into `MusicTheory.popGrooves` (`island_strum`, `pop_four`, ...).
  final String grooveId;
  final String instrumentId;

  /// Sight-reading: shows Roman numerals instead of chord letters.
  final bool hideCues;
  final bool isRunning;

  /// > 0 during the 4-beat band count-in overlay.
  final int countInNum;
  final int grooveHits;
  final int grooveTotal;

  /// Increment to fire the meadow-green "hit" flash on the active bar
  /// (alternative to `GlobalKey<PopBandStageWidgetState>().currentState!.triggerHitFlash()`).
  final int hitFlashSerial;

  /// Fixed height; defaults to 162 (tablet/desktop) or 176 (compact `< 560dp`).
  final double? height;

  static const double compactBreakpoint = 560.0;

  static double defaultHeightFor(double width) => width < compactBreakpoint ? 176.0 : 162.0;

  /// Pure header layout metrics for one lead-sheet bar (shared by painter & tests).
  /// When [barW] < 95 (compact mobile bars), stacks the Roman numeral underneath
  /// the chord symbol so 7th/extended chords (`Am7`, `Fmaj7`, `Cadd9`) never clip.
  static ({bool stacked, double chordFontSize, double chordMaxW, double tagW}) measureBarHeader(
    double barW,
    String chordTxt,
    String romanTxt,
    bool compact,
  ) {
    if (barW < 95.0) {
      final double chordMaxW = (barW - 10.0).clamp(16.0, 400.0);
      double chordSize = 16.0;
      while (chordSize > 11.5 && CanvasText.measure(chordTxt, size: chordSize, display: true).width > chordMaxW) {
        chordSize -= 0.5;
      }
      final double tagTextW = CanvasText.measure(romanTxt, size: 9.5).width;
      final double tagW = math.min(math.max(24.0, barW - 12.0), math.max(26.0, tagTextW + 10.0));
      return (stacked: true, chordFontSize: chordSize, chordMaxW: chordMaxW, tagW: tagW);
    }
    final double chordSize = compact ? 18.0 : 22.0;
    final double tagFs = compact ? 10.0 : 12.0;
    final double tagMinW = compact ? 30.0 : 40.0;
    final double tagTextW = CanvasText.measure(romanTxt, size: tagFs).width;
    final double tagW = math.min(math.max(tagMinW, tagTextW + 12), math.max(tagMinW, barW * 0.5));
    final bool showTag = barW >= tagW + 34;
    final double chordMaxW = (showTag ? barW - tagW - (compact ? 14.0 : 18.0) : barW - 16.0).clamp(10.0, 400.0);
    return (stacked: false, chordFontSize: chordSize, chordMaxW: chordMaxW, tagW: tagW);
  }

  /// Section ribbon color: Verse = sky blue, Pre-Chorus = twilight plum, Chorus = crimson.
  static Color sectionColor(String sectionName) {
    final s = sectionName.toUpperCase();
    if (s == 'CHORUS') return UITheme.red;
    if (s == 'PRE-CHORUS') return UITheme.purple;
    return UITheme.blue;
  }

  @override
  State<PopBandStageWidget> createState() => PopBandStageWidgetState();
}

class PopBandStageWidgetState extends State<PopBandStageWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 286),
  );

  /// Current hit-flash intensity (1.0 → 0.0).
  double get hitFlash => _flash.isAnimating ? 1.0 - _flash.value : 0.0;

  void triggerHitFlash() {
    _flash.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(covariant PopBandStageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hitFlashSerial != oldWidget.hitFlashSerial) triggerHitFlash();
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 720.0;
      final double h = widget.height ?? PopBandStageWidget.defaultHeightFor(w);
      return SizedBox(
        width: w,
        height: h,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _PopBandPainter(widget: widget, state: this, repaint: _flash),
          ),
        ),
      );
    });
  }
}

/// Shared geometry of [PopBandStageWidget] (used by the painter; handy for
/// hit-testing groove slots and for widget tests).
class PopBandLayout {
  const PopBandLayout({
    required this.compact,
    required this.padX,
    required this.secW,
    required this.stripX,
    required this.stripW,
    required this.topY,
    required this.topH,
    required this.botY,
    required this.botH,
  });

  factory PopBandLayout.of(Size size) {
    final bool compact = size.width < PopBandStageWidget.compactBreakpoint;
    if (compact) {
      const double padX = 8.0, topY = 40.0, topH = 64.0;
      const double botY = topY + topH + 8;
      return PopBandLayout(
        compact: true,
        padX: padX,
        secW: 0,
        stripX: padX,
        stripW: size.width - padX * 2,
        topY: topY,
        topH: topH,
        botY: botY,
        botH: (size.height - botY - 8).clamp(40.0, 200.0),
      );
    }
    const double padX = 12.0, topY = 10.0, topH = 76.0;
    final double secW = size.width < 760 ? 112.0 : 130.0;
    final double stripX = padX + secW + 10;
    const double botY = topY + topH + 10;
    return PopBandLayout(
      compact: false,
      padX: padX,
      secW: secW,
      stripX: stripX,
      stripW: math.max(120.0, size.width - stripX - padX),
      topY: topY,
      topH: topH,
      botY: botY,
      botH: (size.height - botY - 10).clamp(40.0, 200.0),
    );
  }

  final bool compact;
  final double padX, secW, stripX, stripW, topY, topH, botY, botH;

  double get slotGap => compact ? 4.0 : 6.0;
  double get slotWidth => (stripW - slotGap * 7) / 8.0;

  /// Rect of groove slot 0..7 (`1 & 2 & 3 & 4 &`).
  Rect slotRect(int slot) => Rect.fromLTWH(stripX + slot * (slotWidth + slotGap), botY, slotWidth, botH);

  /// Rect of lead-sheet measure 0..3 on the current page.
  Rect barRect(int i) => Rect.fromLTWH(stripX + i * stripW / 4, topY, stripW / 4, topH);
}

// --- Canvas helpers ------------------------------------------------------------

void _roundBox(Canvas c, Rect r, Color fill, Color border, double radius, double borderW) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
  c.drawRRect(rr, Paint()..color = fill);
  if (borderW > 0) {
    c.drawRRect(
      rr.deflate(borderW / 2),
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderW,
    );
  }
}

/// Procedural strum arrow centered at [center] (no Unicode glyph tofu risk).
void _strumArrow(Canvas c, Offset center, double h, bool up, Color col) {
  final double dir = up ? -1.0 : 1.0;
  final tip = Offset(center.dx, center.dy + dir * h / 2);
  final tail = Offset(center.dx, center.dy - dir * h / 2);
  final double head = math.max(3.5, h * 0.34);
  final paint = Paint()
    ..color = col
    ..strokeWidth = math.max(1.8, h * 0.13)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  c.drawLine(tail, tip - Offset(0, dir * 1.0), paint);
  final path = Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(tip.dx - head * 0.75, tip.dy - dir * head)
    ..lineTo(tip.dx + head * 0.75, tip.dy - dir * head)
    ..close();
  c.drawPath(path, Paint()..color = col);
}

/// Procedural quarter note (♩) with its notehead centered at [head].
void _quarterNote(Canvas c, Offset head, double rx, Color col) {
  c.save();
  c.translate(head.dx, head.dy);
  c.rotate(-0.35);
  c.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: rx * 1.4), Paint()..color = col);
  c.restore();
  c.drawLine(Offset(head.dx + rx * 0.85, head.dy - 1), Offset(head.dx + rx * 0.85, head.dy - rx * 3.4),
      Paint()
        ..color = col
        ..strokeWidth = 1.6);
}

class _PopBandPainter extends CustomPainter {
  _PopBandPainter({required this.widget, required this.state, required Listenable repaint})
      : super(repaint: repaint);

  final PopBandStageWidget widget;
  final PopBandStageWidgetState state;

  static const Color _ink = UITheme.sheetInk;
  static const Color _parchment = Color(0xFFFFFDF7);
  static const Color _sheet = Color(0xFFFFFBF2);
  static const Color _ribbon = Color(0xFFF4ECDC);
  static const List<String> _beatLabels = ['1', '&', '2', '&', '3', '&', '4', '&'];
  static const List<String> _melodic = [
    MusicTheory.instrumentViolin,
    MusicTheory.instrumentCello,
    MusicTheory.instrumentFlute,
    MusicTheory.instrumentDizi,
    MusicTheory.instrumentTrumpet,
    MusicTheory.instrumentVoice,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double hitFlash = state.hitFlash;
    final bool compact = size.width < PopBandStageWidget.compactBreakpoint;

    // Warm parchment lead-sheet canvas (matches SongPlayAlongWidget!)
    _roundBox(canvas, Offset.zero & size, _parchment, UITheme.borderSoft, 14, 2);

    final bars = widget.bars;
    if (bars.isEmpty) return;

    final int active = widget.activeBarIndex.clamp(0, bars.length - 1);
    final int pageStart = (active ~/ 4) * 4;
    final cur = bars[active];
    final String secName = '${cur['section_name'] ?? 'VERSE'}'.toUpperCase();
    final Color secCol = PopBandStageWidget.sectionColor(secName);

    final groove = MusicTheory.popGrooves[widget.grooveId] ?? MusicTheory.popGrooves['island_strum']!;
    final bool usePiano = widget.instrumentId == MusicTheory.instrumentPiano ||
        widget.instrumentId == MusicTheory.instrumentTheory;
    final bool isMelodic = _melodic.contains(widget.instrumentId);
    final List slots = (usePiano ? groove['piano_slots'] : groove['slots']) as List;
    final String grooveTitle = usePiano ? 'PIANO GROOVE' : (isMelodic ? 'BAND PULSE' : 'STRUM PATTERN');

    final lay = PopBandLayout.of(size);
    final double padX = lay.padX;
    final double topY = lay.topY, topH = lay.topH;
    final double botY = lay.botY, botH = lay.botH;

    if (compact) {
      // Slim section banner replaces the left ribbon + groove summary cards.
      const double bannerY = 8.0, bannerH = 26.0;
      final bannerRect = Rect.fromLTWH(padX, bannerY, size.width - padX * 2, bannerH);
      _roundBox(canvas, bannerRect, _ribbon, UITheme.borderSoft, 8, 1.2);
      canvas.drawRect(Rect.fromLTWH(padX + 2, bannerY + 5, 4, bannerH - 10), Paint()..color = secCol);
      final double half = (bannerRect.width - 20) * 0.54;
      CanvasText.paintInRect(canvas, '$secName · Bar ${active + 1}/${bars.length}',
          Rect.fromLTWH(padX + 12, bannerY, half, bannerH),
          size: 12.5, color: UITheme.darken(secCol, 0.1), align: TextAlign.left, display: true);
      final String rightTxt = size.width < 410.0 ? 'Hits: ${widget.grooveHits}' : '$grooveTitle · Hits: ${widget.grooveHits}';
      CanvasText.paintInRect(canvas, rightTxt,
          Rect.fromLTWH(padX + 12 + half, bannerY, bannerRect.width - half - 20, bannerH),
          size: 11.5, color: UITheme.greenShadow, align: TextAlign.right);
    } else {
      final double secW = lay.secW;
      // Left Section Storybook Ribbon (VERSE / PRE-CHORUS / CHORUS + Bar Count)
      final secRect = Rect.fromLTWH(padX, topY, secW, topH);
      _roundBox(canvas, secRect, _ribbon, UITheme.borderSoft, 10, 1.5);
      canvas.drawRect(Rect.fromLTWH(padX + 2, topY + 8, 5, topH - 16), Paint()..color = secCol);
      CanvasText.paintInRect(canvas, secName, Rect.fromLTWH(padX + 14, topY + 7, secW - 18, 20),
          size: 14, color: UITheme.darken(secCol, 0.1), align: TextAlign.left, display: true);
      CanvasText.paintInRect(canvas, 'Bar ${active + 1} of ${bars.length}',
          Rect.fromLTWH(padX + 14, topY + 29, secW - 18, 17),
          size: 12, color: UITheme.textDark, align: TextAlign.left, weight: FontWeight.w400);
      CanvasText.paintInRect(canvas, 'LEAD SHEET', Rect.fromLTWH(padX + 14, topY + 47, secW - 18, 15),
          size: 10, color: UITheme.textMuted, align: TextAlign.left, weight: FontWeight.w400);

      // Left Groove Summary Card
      final gRect = Rect.fromLTWH(padX, botY, secW, botH);
      _roundBox(canvas, gRect, _ribbon, UITheme.borderSoft, 10, 1.5);
      CanvasText.paintInRect(canvas, grooveTitle, Rect.fromLTWH(padX + 6, botY + 6, secW - 12, botH * 0.44),
          size: 11, color: UITheme.orangeShadow, align: TextAlign.center);
      CanvasText.paintInRect(canvas, 'Hits: ${widget.grooveHits}',
          Rect.fromLTWH(padX + 6, botY + botH * 0.48, secW - 12, botH * 0.44),
          size: 13, color: UITheme.greenShadow, align: TextAlign.center);
    }

    _paintLeadSheet(canvas, lay, bars, active, pageStart, hitFlash);
    _paintGroove(canvas, lay, slots, isMelodic);

    // 4-beat Count-In Overlay
    if (widget.countInNum > 0) {
      final double cw = (size.width - 24).clamp(80.0, 240.0);
      final cr = Rect.fromLTWH(size.width * 0.5 - cw / 2, size.height * 0.5 - 24, cw, 48);
      _roundBox(canvas, cr, UITheme.yellow.withValues(alpha: 0.96), Colors.white, 12, 2.5);
      CanvasText.paintInRect(canvas, 'BAND COUNT-IN: ${widget.countInNum}', cr.deflate(4),
          size: compact ? 16 : 18, align: TextAlign.center, display: true);
    }
  }

  void _paintLeadSheet(Canvas canvas, PopBandLayout lay, List<Map<String, dynamic>> bars, int active, int pageStart,
      double hitFlash) {
    final bool compact = lay.compact;
    final double stripX = lay.stripX, stripW = lay.stripW, topY = lay.topY, topH = lay.topH;
    final double barW = stripW / 4.0;
    _roundBox(canvas, Rect.fromLTWH(stripX, topY, stripW, topH), _sheet, const Color(0xFFD7CBB5), 10, 1.5);

    // Subtle single-line rhythmic lead-sheet staff running across all 4 bars
    final bool stackedHeader = barW < 95.0;
    final double slashY = stackedHeader ? topY + topH - 11.0 : topY + topH - (compact ? 15.0 : 19.0);
    canvas.drawLine(Offset(stripX + 10, slashY), Offset(stripX + stripW - 10, slashY),
        Paint()
          ..color = _ink.withValues(alpha: 0.25)
          ..strokeWidth = 1.5);

    final double tagFs = stackedHeader ? 9.5 : (compact ? 10.0 : 12.0);
    final double tagH = stackedHeader ? 14.5 : (compact ? 18.0 : 22.0);

    for (int i = 0; i < 4; i++) {
      final int bIdx = pageStart + i;
      final double bx = stripX + i * barW;
      final br = Rect.fromLTWH(bx + 3, topY + 3, barW - 6, topH - 6);

      if (i > 0) {
        canvas.drawLine(Offset(bx, topY + 10), Offset(bx, topY + topH - 10),
            Paint()
              ..color = _ink.withValues(alpha: 0.48)
              ..strokeWidth = 1.8);
      }
      if (bIdx >= bars.length) continue;

      final b = bars[bIdx];
      final bool isCur = bIdx == active;
      final bool isDone = b['hit'] == true;

      // Active bar in warm honey-cream (or soft meadow green on hit!)
      if (isCur) {
        final bool flashing = hitFlash > 0.08;
        _roundBox(canvas, br, flashing ? const Color(0xFFE5F5E4) : const Color(0xFFFFF3D4),
            flashing ? UITheme.green : UITheme.orange, 8, 2.5);
      } else if (isDone) {
        _roundBox(canvas, br, const Color(0xFFEFF8EE), const Color(0xFFB9DCBA), 8, 1.2);
      }

      final String roman = '${b['roman'] ?? 'I'}';
      final String chordTxt = widget.hideCues ? roman : '${b['chord'] ?? 'C'}';
      final String romanTxt = widget.hideCues ? (compact ? 'Staff' : 'Read Staff') : roman;
      final hdr = PopBandStageWidget.measureBarHeader(barW, chordTxt, romanTxt, compact);

      if (hdr.stacked) {
        // Compact mobile bar (< 95dp): give the full bar width to the chord symbol
        // and stack the Roman numeral cleanly beneath it above the slash strip.
        CanvasText.paintBaseline(canvas, chordTxt, bx + 5.0, topY + 21.0,
            size: hdr.chordFontSize,
            color: isCur ? UITheme.redShadow : _ink,
            maxWidth: hdr.chordMaxW,
            align: TextAlign.center,
            display: true);
        final tagR = Rect.fromLTWH(bx + (barW - hdr.tagW) * 0.5, topY + 25.5, hdr.tagW, tagH);
        _roundBox(canvas, tagR, isCur ? const Color(0xFFF7DFAC) : const Color(0xFFEFE6D5),
            const Color(0xFFD6C8AF), 5, 1);
        CanvasText.paintInRect(canvas, romanTxt, tagR.deflate(1),
            size: tagFs, color: UITheme.textDark, align: TextAlign.center);
      } else {
        // Big bold chord symbol + Nashville numeral tag on the top half of the measure
        final double tagLeft = bx + barW - hdr.tagW - (compact ? 6.0 : 10.0);
        final bool showTag = barW >= hdr.tagW + 34;
        final double chordMaxW = (showTag ? tagLeft - (bx + 8) : barW - 16).clamp(10.0, 400.0);
        CanvasText.paintBaseline(canvas, chordTxt, bx + (compact ? 8.0 : 12.0), topY + (compact ? 27.0 : 34.0),
            size: hdr.chordFontSize, color: isCur ? UITheme.redShadow : _ink, maxWidth: chordMaxW, display: true);
        if (showTag) {
          final tagR = Rect.fromLTWH(tagLeft, topY + (compact ? 8.0 : 12.0), hdr.tagW, tagH);
          _roundBox(canvas, tagR, isCur ? const Color(0xFFF7DFAC) : const Color(0xFFEFE6D5),
              const Color(0xFFD6C8AF), 6, 1);
          CanvasText.paintInRect(canvas, romanTxt, tagR.deflate(1),
              size: tagFs, color: UITheme.textDark, align: TextAlign.center);
        }
      }

      // 4 diagonal rhythmic slashes ( /  /  /  / ) on the lead-sheet beat line
      final double slashPad = compact ? 8.0 : 22.0;
      final double slashSpan = (barW - slashPad * 2).clamp(28.0, 1000.0);
      final double sh = stackedHeader ? 4.0 : (compact ? 5.0 : 7.0);
      for (int beat = 0; beat < 4; beat++) {
        final double sx = bx + slashPad + (beat + 0.5) * (slashSpan / 4.0);
        final bool activeBeat = isCur && widget.isRunning && (widget.activeSlotIndex ~/ 2 == beat) &&
            widget.activeSlotIndex >= 0;
        if (activeBeat) {
          canvas.drawCircle(Offset(sx, slashY), compact ? 8.0 : 11.0,
              Paint()..color = UITheme.green.withValues(alpha: 0.18));
        }
        final Color scol = activeBeat
            ? UITheme.green
            : (isCur ? UITheme.orangeShadow : _ink.withValues(alpha: 0.35));
        canvas.drawLine(Offset(sx - sh * 0.57, slashY + sh), Offset(sx + sh * 0.57, slashY - sh),
            Paint()
              ..color = scol
              ..strokeWidth = activeBeat ? 3.2 : 2.0
              ..strokeCap = StrokeCap.round);
      }
    }
  }

  void _paintGroove(Canvas canvas, PopBandLayout lay, List slots, bool isMelodic) {
    final bool compact = lay.compact;
    final double botY = lay.botY, botH = lay.botH;
    final double slotW = lay.slotWidth;
    final bool longLabels = slotW >= 74;

    for (int s = 0; s < 8; s++) {
      final sr = lay.slotRect(s);
      final double sx = sr.left;
      final String sym = s < slots.length ? '${slots[s]}' : '';
      final bool isHitSlot = sym.isNotEmpty;
      final bool isNow = widget.isRunning && s == widget.activeSlotIndex;

      Color bg = const Color(0xFFF7F2E8);
      Color border = const Color(0xFFDFD5C3);
      Color textCol = UITheme.textMuted;
      if (isNow && isHitSlot) {
        bg = UITheme.green;
        border = UITheme.greenShadow;
        textCol = Colors.white;
      } else if (isNow) {
        bg = const Color(0xFFFCE8B8);
        border = UITheme.orange;
        textCol = UITheme.textDark;
      } else if (isHitSlot) {
        switch (sym) {
          case 'U':
            bg = const Color(0xFFE8F2F7);
            border = const Color(0xFF8EB7CE);
            textCol = UITheme.blueShadow;
          case 'B':
            bg = const Color(0xFFF5EAE8);
            border = const Color(0xFFCFA09B);
            textCol = UITheme.redShadow;
          case 'C':
            bg = const Color(0xFFE8F4F2);
            border = const Color(0xFF8BC0B9);
            textCol = UITheme.tealShadow;
          default:
            bg = const Color(0xFFFBF0E4);
            border = const Color(0xFFDFB089);
            textCol = UITheme.orangeShadow;
        }
      }
      _roundBox(canvas, sr, bg, border, compact ? 8 : 10, isNow ? 2.2 : 1.4);

      final Color beatCol = (isNow && isHitSlot) ? const Color(0xFFEBFCE8) : UITheme.textMuted;
      CanvasText.paintBaseline(canvas, _beatLabels[s], sx + 2, botY + (compact ? 16.0 : 18.0),
          size: 12, color: beatCol, maxWidth: slotW - 4, align: TextAlign.center);

      final double symBase = (botY + botH * 0.5 + (longLabels ? 14.0 : 16.0)).clamp(botY + 30.0, botY + botH - 6.0);
      final double cx = sx + slotW / 2;
      final bool isStrum = !isMelodic && (sym == 'D' || sym == 'U');
      if (isMelodic && s % 2 == 0) {
        _quarterNote(canvas, Offset(cx, symBase - 5), compact ? 4.2 : 4.8, textCol);
      } else if (isStrum) {
        // Procedural ↓ / ↑ strum arrows (+ DOWN / UP caption on wide slots).
        final bool up = sym == 'U';
        final double ah = longLabels ? 11.0 : (compact ? 15.0 : 17.0);
        if (longLabels) {
          final String cap = up ? 'UP' : 'DOWN';
          final double capW = CanvasText.measure(cap, size: 12).width;
          final double total = 8 + 4 + capW;
          final double ax = cx - total / 2 + 4;
          _strumArrow(canvas, Offset(ax, symBase - 4.5), ah, up, textCol);
          CanvasText.paintBaseline(canvas, cap, ax + 8, symBase,
              size: 12, color: textCol, maxWidth: slotW - 16);
        } else {
          _strumArrow(canvas, Offset(cx, symBase - 6), ah, up, textCol);
        }
      } else {
        String disp = '·';
        if (!isMelodic && sym == 'B') disp = longLabels ? 'LH BASS' : 'B';
        if (!isMelodic && sym == 'C') disp = longLabels ? 'RH CHORD' : 'C';
        final bool bodyDisp = longLabels || disp == '·';
        CanvasText.paintBaseline(canvas, disp, sx + 2, symBase,
            size: bodyDisp ? (longLabels ? 12 : 16) : (compact ? 16 : 18),
            color: textCol,
            maxWidth: slotW - 4,
            align: TextAlign.center,
            display: !bodyDisp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PopBandPainter old) => true;
}
