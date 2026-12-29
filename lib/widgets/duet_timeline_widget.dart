// Synchronized 2-lane Duet Timeline canvas.
// 1:1 port of `scripts/widgets/duet_timeline_widget.gd`.
//
// - Top lane: Player 1 (Kiki crimson `UITheme.red`).
// - Bottom lane: Player 2 (Koriko sky blue `UITheme.blue`).
// - Smooth playhead scrolling, 4-beat count-in banner, hit/miss color feedback,
//   and a "★ HARMONY! ★" glow when both players hit notes in sync.
// - Respects per-player sight-reading mode (hides note/chord text cues).
// - Free Jam mode: chord cells on the P1 lane + live beat-pulse dots on the P2 lane.
//
// Look: defaults to warm ivory storybook parchment (dark backdrops are reserved
// for vocal pitch lanes); pass `parchment: false` for the twilight stage of
// `docs/screenshots/16_duet_mode.png`.
//
// Performance: CustomPainter only. Feed `beatListenable` (e.g. a ValueNotifier
// updated by the song clock) to scroll at 60fps without rebuilding parents.
// Hit/harmony flash controllers tick only while a flash is decaying.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/ui_theme.dart';

class DuetTimelineWidget extends StatefulWidget {
  const DuetTimelineWidget({
    super.key,
    this.p1Events = const [],
    this.p2Events = const [],
    this.p1Title = 'P1: Piano (Medium)',
    this.p2Title = 'P2: Ukulele (Easy)',
    this.p1ScoreText = '0/0',
    this.p2ScoreText = '0/0',
    this.p1HideLabels = false,
    this.p2HideLabels = false,
    this.isFreeJam = false,
    this.freeJamChords = const ['C', 'G', 'Am', 'F'],
    this.beatsPerBar = 4,
    this.totalBeats = 16.0,
    this.currentBeat = -4.0,
    this.beatListenable,
    this.isRunning = false,
    this.p1HitSerial = 0,
    this.p2HitSerial = 0,
    this.harmonySerial = 0,
    this.parchment = true,
    this.height,
  });

  /// Events: `{'beat': 0.0, 'dur': 1.0, 'label': 'E4', 'hit': false, 'missed': false}`.
  final List<Map<String, dynamic>> p1Events;
  final List<Map<String, dynamic>> p2Events;
  final String p1Title;
  final String p2Title;
  final String p1ScoreText;
  final String p2ScoreText;
  final bool p1HideLabels;
  final bool p2HideLabels;
  final bool isFreeJam;
  final List<String> freeJamChords;
  final int beatsPerBar;
  final double totalBeats;

  /// Song position in beats (negative during the count-in). Ignored when
  /// [beatListenable] is provided.
  final double currentBeat;
  final ValueListenable<double>? beatListenable;
  final bool isRunning;

  /// Increment to flash the P1 / P2 hit-line target (and HARMONY glow).
  final int p1HitSerial;
  final int p2HitSerial;
  final int harmonySerial;

  /// Warm ivory parchment (default) vs. the twilight stage (`false`).
  final bool parchment;

  /// Fixed height; defaults to 122 (tablet/desktop) or 132 (compact `< 560dp`).
  final double? height;

  static const double compactBreakpoint = 560.0;
  static double defaultHeightFor(double width) => width < compactBreakpoint ? 132.0 : 122.0;

  @override
  State<DuetTimelineWidget> createState() => DuetTimelineWidgetState();
}

class DuetTimelineWidgetState extends State<DuetTimelineWidget> with TickerProviderStateMixin {
  late final AnimationController _p1 =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 333));
  late final AnimationController _p2 =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 333));
  late final AnimationController _harmony =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 455));

  static double _decay(AnimationController c) => c.isAnimating ? 1.0 - c.value : 0.0;
  double get p1HitFlash => _decay(_p1);
  double get p2HitFlash => _decay(_p2);
  double get harmonyFlash => _decay(_harmony);

  /// GDScript `trigger_hit(player_num, both_in_sync)`.
  void triggerHit(int playerNum, {bool bothInSync = false}) {
    (playerNum == 1 ? _p1 : _p2).forward(from: 0.0);
    if (bothInSync) _harmony.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(covariant DuetTimelineWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.p1HitSerial != oldWidget.p1HitSerial) _p1.forward(from: 0.0);
    if (widget.p2HitSerial != oldWidget.p2HitSerial) _p2.forward(from: 0.0);
    if (widget.harmonySerial != oldWidget.harmonySerial) _harmony.forward(from: 0.0);
  }

  @override
  void dispose() {
    _p1.dispose();
    _p2.dispose();
    _harmony.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repaint = Listenable.merge([_p1, _p2, _harmony, if (widget.beatListenable != null) widget.beatListenable!]);
    return LayoutBuilder(builder: (context, constraints) {
      final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 720.0;
      final double h = widget.height ?? DuetTimelineWidget.defaultHeightFor(w);
      return SizedBox(
        width: w,
        height: h,
        child: RepaintBoundary(
          child: CustomPaint(painter: _DuetPainter(widget: widget, state: this, repaint: repaint)),
        ),
      );
    });
  }
}

// --- Palettes --------------------------------------------------------------------

class _DuetPalette {
  const _DuetPalette({
    required this.bg,
    required this.frame,
    required this.lane1,
    required this.lane2,
    required this.head1,
    required this.head2,
    required this.title1,
    required this.score1,
    required this.title2,
    required this.score2,
    required this.grid,
    required this.missed,
    required this.blockBorder,
    required this.jamIdle,
    required this.jamIdleBorder,
    required this.jamIdleText,
    required this.dotIdle,
    required this.dotRing,
  });
  final Color bg, frame, lane1, lane2, head1, head2, title1, score1, title2, score2, grid;
  final Color missed, blockBorder, jamIdle, jamIdleBorder, jamIdleText, dotIdle, dotRing;

  static const twilight = _DuetPalette(
    bg: Color(0xFF2A2433),
    frame: Color(0xFF4D435C),
    lane1: Color(0xFF3A2A35),
    lane2: Color(0xFF253445),
    head1: Color(0xFF462D36),
    head2: Color(0xFF253B4F),
    title1: Color(0xFFFFEAE8),
    score1: Color(0xFFF2B8B5),
    title2: Color(0xFFE4F2FC),
    score2: Color(0xFFA7D3F2),
    grid: Color(0xFFFFF5E0),
    missed: Color(0xFF5A5364),
    blockBorder: Color(0xA6FFFFFF),
    jamIdle: Color(0xFF4F4561),
    jamIdleBorder: Color(0xFF7A6E8C),
    jamIdleText: Color(0xFFEEE7F7),
    dotIdle: Color(0xFF3E5066),
    dotRing: Colors.white,
  );

  static const parchment = _DuetPalette(
    bg: Color(0xFFFFFDF7),
    frame: UITheme.borderSoft,
    lane1: Color(0xFFFAEDEA),
    lane2: Color(0xFFEAF2F7),
    head1: Color(0xFFF5E3DF),
    head2: Color(0xFFE2EDF4),
    title1: UITheme.redShadow,
    score1: UITheme.textMuted,
    title2: UITheme.blueShadow,
    score2: UITheme.textMuted,
    grid: UITheme.sheetInk,
    missed: Color(0xFFB9AFA6),
    blockBorder: Color(0xCCFFFFFF),
    jamIdle: Color(0xFFEFE6D5),
    jamIdleBorder: Color(0xFFD6C8AF),
    jamIdleText: UITheme.textDark,
    dotIdle: Color(0xFFCBD8E2),
    dotRing: Colors.white,
  );
}

// --- Canvas helpers ----------------------------------------------------------------

double _text(Canvas c, String s, double x, double baselineY, double maxW, TextStyle style,
    {TextAlign align = TextAlign.left}) {
  if (s.isEmpty || maxW <= 2) return 0.0;
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxW);
  double dx = x;
  if (align == TextAlign.center) dx = x + (maxW - tp.width) / 2;
  if (align == TextAlign.right) dx = x + maxW - tp.width;
  tp.paint(c, Offset(dx, baselineY - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  return tp.width;
}

Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w;


/// Procedural 5-point star (no Unicode glyph tofu risk).
void _star(Canvas c, Offset center, double r, Color col) {
  final path = Path();
  for (int i = 0; i < 10; i++) {
    final double rad = i.isEven ? r : r * 0.45;
    final double a = -math.pi / 2 + i * math.pi / 5;
    final p = Offset(center.dx + rad * math.cos(a), center.dy + rad * math.sin(a));
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  path.close();
  c.drawPath(path, Paint()..color = col);
}

/// Procedural eighth note (♪) with its notehead centered at [head].
void _eighthNote(Canvas c, Offset head, double rx, Color col) {
  c.save();
  c.translate(head.dx, head.dy);
  c.rotate(-0.35);
  c.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: rx * 1.4), Paint()..color = col);
  c.restore();
  final double sx = head.dx + rx * 0.85;
  final double top = head.dy - rx * 3.6;
  final stroke = Paint()
    ..color = col
    ..strokeWidth = 1.6
    ..style = PaintingStyle.stroke;
  c.drawLine(Offset(sx, head.dy - 1), Offset(sx, top), stroke);
  c.drawPath(
      Path()
        ..moveTo(sx, top)
        ..quadraticBezierTo(sx + rx * 1.6, top + rx * 1.2, sx + rx * 1.1, top + rx * 2.4),
      stroke);
}

class _DuetPainter extends CustomPainter {
  _DuetPainter({required this.widget, required this.state, required Listenable repaint})
      : super(repaint: repaint);

  final DuetTimelineWidget widget;
  final DuetTimelineWidgetState state;

  @override
  void paint(Canvas canvas, Size size) {
    final pal = widget.parchment ? _DuetPalette.parchment : _DuetPalette.twilight;
    final bool compact = size.width < DuetTimelineWidget.compactBreakpoint;
    final double currentBeat = widget.beatListenable?.value ?? widget.currentBeat;
    final double p1Flash = state.p1HitFlash;
    final double p2Flash = state.p2HitFlash;
    final double harmony = state.harmonyFlash;

    final r = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(r, Radius.circular(widget.parchment ? 12 : 4));
    canvas.drawRRect(rr, _fill(pal.bg));
    canvas.drawRRect(rr.deflate(1.25), _stroke(pal.frame, 2.5));

    final double leftInfoW = compact ? 108.0 : 178.0;
    final double trackX = leftInfoW;
    final double trackW = math.max(120.0, size.width - trackX - (compact ? 8.0 : 12.0));
    final double midY = size.height * 0.5;
    final double laneH = midY - 12;

    final lane1 = Rect.fromLTWH(trackX, 8, trackW, laneH);
    final lane2 = Rect.fromLTWH(trackX, midY + 4, trackW, laneH);
    canvas.drawRect(lane1, _fill(pal.lane1));
    canvas.drawRect(lane2, _fill(pal.lane2));

    // Color-coded player header strips
    canvas.drawRect(Rect.fromLTWH(6, 8, leftInfoW - 12, laneH), _fill(pal.head1));
    canvas.drawRect(Rect.fromLTWH(6, 8, 5, laneH), _fill(UITheme.red));
    canvas.drawRect(Rect.fromLTWH(6, midY + 4, leftInfoW - 12, laneH), _fill(pal.head2));
    canvas.drawRect(Rect.fromLTWH(6, midY + 4, 5, laneH), _fill(UITheme.blue));

    final double infoW = leftInfoW - 24;
    final double titleFs = compact ? 12 : 13;
    final double scoreFs = compact ? 10.5 : 11;
    final double tOff = math.min(18.0, laneH * 0.42);
    final double sOff = math.min(36.0, laneH * 0.82);
    _text(canvas, widget.p1Title, 16, 8 + tOff, infoW, UITheme.displayStyle(size: titleFs, color: pal.title1));
    _text(canvas, 'Hits: ${widget.p1ScoreText}${widget.p1HideLabels ? ' [STAFF]' : ''}', 16, 8 + sOff, infoW,
        UITheme.bodyStyle(size: scoreFs, color: pal.score1));
    _text(canvas, widget.p2Title, 16, midY + 4 + tOff, infoW, UITheme.displayStyle(size: titleFs, color: pal.title2));
    _text(canvas, 'Hits: ${widget.p2ScoreText}${widget.p2HideLabels ? ' [STAFF]' : ''}', 16, midY + 4 + sOff, infoW,
        UITheme.bodyStyle(size: scoreFs, color: pal.score2));

    if (widget.isFreeJam) {
      _paintFreeJam(canvas, pal, lane1, lane2, currentBeat, compact);
      return;
    }

    // Scrolling beat window: hit-line near the left of the track, ~7 upcoming beats
    final double visibleBeats = compact ? 5.0 : 7.0;
    final double pxPerBeat = trackW / visibleBeats;
    final double hitX = trackX + pxPerBeat * 1.15;
    final double displayBeat = widget.isRunning ? currentBeat : 0.0;
    final int bpb = math.max(1, widget.beatsPerBar);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(trackX, 0, trackW, size.height));
    final int minB = (displayBeat - 2).floor();
    final int maxB = (displayBeat + visibleBeats + 1).ceil();
    for (int b = minB; b <= maxB; b++) {
      if (b < 0 || b > widget.totalBeats) continue;
      final double bx = hitX + (b - displayBeat) * pxPerBeat;
      if (bx < trackX || bx > trackX + trackW) continue;
      final bool isBar = b % bpb == 0;
      canvas.drawLine(Offset(bx, 8), Offset(bx, size.height - 8),
          _stroke(pal.grid.withValues(alpha: isBar ? 0.34 : 0.12), isBar ? 2.0 : 1.0));
    }

    _paintLane(canvas, pal, widget.p1Events, lane1, hitX, displayBeat, pxPerBeat, UITheme.red, widget.p1HideLabels,
        compact);
    _paintLane(canvas, pal, widget.p2Events, lane2, hitX, displayBeat, pxPerBeat, UITheme.blue, widget.p2HideLabels,
        compact);
    canvas.restore();

    // Gold synchronized playhead / hit line
    final double glowW = 6.0 + harmony * 10.0;
    canvas.drawLine(Offset(hitX, 6), Offset(hitX, size.height - 6),
        _stroke(UITheme.yellow.withValues(alpha: 0.35 + harmony * 0.4), glowW));
    canvas.drawLine(Offset(hitX, 6), Offset(hitX, size.height - 6), _stroke(UITheme.yellow, 3));

    // Hit-line target circles per lane
    const Color hitGreen = Color(0xFF8EF58B);
    canvas.drawCircle(Offset(hitX, lane1.center.dy), 7.5 + p1Flash * 5.0,
        _fill(p1Flash > 0.05 ? (widget.parchment ? UITheme.green : hitGreen) : UITheme.yellow));
    canvas.drawCircle(Offset(hitX, lane2.center.dy), 7.5 + p2Flash * 5.0,
        _fill(p2Flash > 0.05 ? (widget.parchment ? UITheme.green : hitGreen) : UITheme.yellow));

    // Count-in banner or Harmony badge
    if (widget.isRunning && currentBeat < 0.0) {
      final int countNum = math.max(1, (-currentBeat).ceil());
      final double pw = math.min(210.0, size.width - hitX - 16);
      final pill = Rect.fromLTWH(math.min(hitX + 40, size.width - pw - 8), midY - 24, pw, 48);
      canvas.drawRect(pill, _fill(UITheme.yellow.withValues(alpha: 0.94)));
      canvas.drawRect(pill, _stroke(const Color(0xFFFFFDF7), 2.5));
      _text(canvas, 'GET READY: $countNum', pill.left + 4, midY + 8, pill.width - 8,
          UITheme.displayStyle(size: compact ? 17 : 22), align: TextAlign.center);
    } else if (harmony > 0.15) {
      final double hw = math.min(150.0, trackW - 8);
      final hr = Rect.fromLTWH(size.width - hw - 18, midY - 18, hw, 36);
      canvas.drawRect(hr, _fill(UITheme.green.withValues(alpha: harmony.clamp(0.2, 0.95))));
      canvas.drawRect(hr, _stroke(Colors.white, 2));
      final double tw = _text(canvas, 'HARMONY!', hr.left + 20, midY + 6, hr.width - 40,
          UITheme.displayStyle(size: 15, color: Colors.white), align: TextAlign.center);
      _star(canvas, Offset(hr.center.dx - tw / 2 - 10, midY), 6, Colors.white);
      _star(canvas, Offset(hr.center.dx + tw / 2 + 10, midY), 6, Colors.white);
    }
  }

  void _paintLane(Canvas canvas, _DuetPalette pal, List<Map<String, dynamic>> events, Rect lane, double hitX,
      double displayBeat, double pxPerBeat, Color base, bool hideLabels, bool compact) {
    final double minBlock = compact ? 26.0 : 34.0;
    for (final ev in events) {
      final double b = (ev['beat'] as num?)?.toDouble() ?? 0.0;
      final double dur = (ev['dur'] as num?)?.toDouble() ?? 1.0;
      final double x1 = hitX + (b - displayBeat) * pxPerBeat;
      final double x2 = x1 + math.max(minBlock, dur * pxPerBeat - 6.0);
      if (x2 < lane.left || x1 > lane.right) continue;
      final double cx1 = math.max(lane.left + 2, x1);
      final double cx2 = math.min(lane.right - 2, x2);
      final double cw = cx2 - cx1;
      if (cw <= 4) continue;

      Color fill = base;
      if (ev['hit'] == true) {
        fill = UITheme.green;
      } else if (ev['missed'] == true) {
        fill = pal.missed;
      }
      final br = Rect.fromLTWH(cx1, lane.top + 4, cw, math.max(6.0, lane.height - 8));
      canvas.drawRect(br, _fill(fill));
      canvas.drawRect(br.deflate(1), _stroke(pal.blockBorder, 2));
      if (cw >= 22) {
        final double fs = math.min(compact ? 13.0 : 15.0, br.height * 0.62);
        if (hideLabels) {
          _eighthNote(canvas, Offset(br.left + 10, br.center.dy + fs * 0.3), fs * 0.3, Colors.white);
        } else {
          _text(canvas, '${ev['label'] ?? ''}', br.left + 5, br.center.dy + fs * 0.36, cw - 8,
              UITheme.displayStyle(size: fs, color: Colors.white, weight: FontWeight.w600));
        }
      }
    }
  }

  void _paintFreeJam(Canvas canvas, _DuetPalette pal, Rect lane1, Rect lane2, double currentBeat, bool compact) {
    final chords = widget.freeJamChords;
    final int n = math.max(1, chords.length);
    final int bpb = math.max(1, widget.beatsPerBar);
    final double beat = math.max(0.0, currentBeat);
    final int activeBar = widget.isRunning ? (beat / bpb).floor() % n : 0;
    final int activeBeat = widget.isRunning ? beat.floor() % bpb : 0;

    final double cellW = (lane1.width - 16) / n;
    for (int i = 0; i < chords.length; i++) {
      final double cx = lane1.left + 8 + i * cellW;
      final bool isCur = i == activeBar;
      final cr = Rect.fromLTWH(cx + 3, lane1.top + 5, math.max(4.0, cellW - 6), math.max(6.0, lane1.height - 10));
      canvas.drawRect(cr, _fill(isCur ? UITheme.yellow : pal.jamIdle));
      canvas.drawRect(cr, _stroke(isCur ? Colors.white : pal.jamIdleBorder, 2));
      final String label = cellW >= 96 ? 'Chord: ${chords[i]}' : chords[i];
      final double fs = math.min(compact ? 14.0 : 17.0, cr.height * 0.6);
      _text(canvas, label, cr.left + 2, cr.center.dy + fs * 0.36, cr.width - 4,
          UITheme.displayStyle(size: fs, color: isCur ? UITheme.textDark : pal.jamIdleText),
          align: TextAlign.center);
    }

    // Bottom lane: live beat pulse dots
    final double spacing = lane2.width / (bpb + 1);
    final double maxR = math.max(6.0, lane2.height * 0.5 - 2);
    for (int bi = 0; bi < bpb; bi++) {
      final c = Offset(lane2.left + spacing * (bi + 1), lane2.center.dy);
      final bool lit = widget.isRunning && bi == activeBeat;
      final double rad = math.min(lit ? 18.0 : 13.0, maxR);
      canvas.drawCircle(c, rad,
          _fill(lit && bi == 0 ? UITheme.green : (lit ? UITheme.blue : pal.dotIdle)));
      canvas.drawCircle(c, rad, _stroke(pal.dotRing, 2));
      _text(canvas, '${bi + 1}', c.dx - rad, c.dy + 5.5, rad * 2,
          UITheme.displayStyle(size: math.min(16.0, rad * 1.1), color: lit ? Colors.white : pal.jamIdleText),
          align: TextAlign.center);
    }
  }

  @override
  bool shouldRepaint(covariant _DuetPainter old) => true;
}
