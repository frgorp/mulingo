import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/fingering_guide.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../instruments/instrument_registry.dart';

/// Crisp procedural vector 6-hole Bamboo Dizi mini-diagram (`0` = open ivory,
/// `1` = left-half espresso ink, `2` = solid espresso ink) + optional upward
/// vector overblow chevron. Zero Unicode glyph tofu!
class DiziHolesMiniWidget extends StatelessWidget {
  const DiziHolesMiniWidget({
    super.key,
    required this.holes,
    this.overblow = false,
    this.height = 15.0,
    this.inkColor = UITheme.textDark,
    this.paperColor = UITheme.bgCard,
    this.overblowColor = UITheme.red,
  });

  final List<int> holes;
  final bool overblow;
  final double height;
  final Color inkColor;
  final Color paperColor;
  final Color overblowColor;

  @override
  Widget build(BuildContext context) {
    final h = height.clamp(10.0, 22.0);
    final d = (h * 0.68).clamp(6.5, 13.0);
    final gap = (d * 0.28).clamp(1.8, 3.6);
    final arrowW = overblow ? (d * 0.95 + 3.0) : 0.0;
    final w = d * 6 + gap * 5 + 4.0 + arrowW;
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(
        size: Size(w, h),
        painter: _DiziHolesMiniPainter(
          holes: holes,
          overblow: overblow,
          diameter: d,
          gap: gap,
          inkColor: inkColor,
          paperColor: paperColor,
          overblowColor: overblowColor,
        ),
      ),
    );
  }
}

class _DiziHolesMiniPainter extends CustomPainter {
  _DiziHolesMiniPainter({
    required this.holes,
    required this.overblow,
    required this.diameter,
    required this.gap,
    required this.inkColor,
    required this.paperColor,
    required this.overblowColor,
  });

  final List<int> holes;
  final bool overblow;
  final double diameter;
  final double gap;
  final Color inkColor;
  final Color paperColor;
  final Color overblowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = diameter * 0.5;
    final cy = size.height * 0.5;
    final strokeW = (diameter * 0.14).clamp(1.0, 1.6);
    final strokePaint = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    final fillInk = Paint()..color = inkColor;
    final fillPaper = Paint()..color = paperColor;

    var x = 2.0 + r;
    for (var i = 0; i < 6; i++) {
      final state = i < holes.length ? holes[i] : 0;
      final c = Offset(x, cy);
      if (state == 2) {
        canvas.drawCircle(c, r, fillInk);
        canvas.drawCircle(c, r, strokePaint);
      } else if (state == 1) {
        canvas.drawCircle(c, r, fillPaper);
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(c.dx - r, c.dy - r, r, diameter));
        canvas.drawCircle(c, r, fillInk);
        canvas.restore();
        canvas.drawCircle(c, r, strokePaint);
      } else {
        canvas.drawCircle(c, r, fillPaper);
        canvas.drawCircle(c, r, strokePaint);
      }
      x += diameter + gap;
    }

    if (overblow) {
      final ax = x - gap + 2.5 + r * 0.6;
      final ah = r * 1.05;
      final aw = r * 0.85;
      final arrowPaint = Paint()
        ..color = overblowColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeW * 1.25).clamp(1.4, 2.0)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      // Vertical stem + upward chevron (pure vector, zero Unicode tofu)
      canvas.drawLine(Offset(ax, cy + ah * 0.7), Offset(ax, cy - ah * 0.7), arrowPaint);
      final chev = Path()
        ..moveTo(ax - aw, cy - ah * 0.05)
        ..lineTo(ax, cy - ah * 0.8)
        ..lineTo(ax + aw, cy - ah * 0.05);
      canvas.drawPath(chev, arrowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DiziHolesMiniPainter old) =>
      !listEquals(old.holes, holes) ||
      old.overblow != overblow ||
      old.diameter != diameter ||
      old.inkColor != inkColor ||
      old.paperColor != paperColor ||
      old.overblowColor != overblowColor;
}

/// Crisp procedural vector 3-valve Bb Trumpet mini-badge (`1 2 3`).
/// Pressed valves fill warm honey gold; open valves draw crisp ivory outlines.
/// Uses `CustomPaint` + `CanvasText` (zero extra `Text` widgets).
class TrumpetValvesMiniWidget extends StatelessWidget {
  const TrumpetValvesMiniWidget({
    super.key,
    required this.pressedValves,
    this.height = 17.0,
    this.inverted = false,
  });

  /// 1-based pressed valve numbers (e.g. `[1, 2]`, `[]` for Open).
  final List<int> pressedValves;
  final double height;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final h = height.clamp(12.0, 24.0);
    final pillW = (h * 0.86).clamp(11.0, 19.0);
    final gap = (h * 0.18).clamp(2.0, 3.8);
    final w = pillW * 3 + gap * 2 + 2.0;
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(
        size: Size(w, h),
        painter: _TrumpetValvesMiniPainter(
          pressedValves: pressedValves,
          pillW: pillW,
          gap: gap,
          inverted: inverted,
        ),
      ),
    );
  }
}

class _TrumpetValvesMiniPainter extends CustomPainter {
  _TrumpetValvesMiniPainter({
    required this.pressedValves,
    required this.pillW,
    required this.gap,
    required this.inverted,
  });

  final List<int> pressedValves;
  final double pillW;
  final double gap;
  final bool inverted;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 2.0;
    final r = Radius.circular(h * 0.36);
    final fs = (h * 0.68).clamp(8.5, 12.5);
    var x = 1.0;
    for (var v = 1; v <= 3; v++) {
      final pressed = pressedValves.contains(v);
      final rect = Rect.fromLTWH(x, 1.0, pillW, h);
      final rr = RRect.fromRectAndRadius(rect, r);
      final fillColor = pressed
          ? UITheme.yellow
          : (inverted ? Colors.white.withValues(alpha: 0.18) : UITheme.bgCard);
      final borderColor = pressed
          ? UITheme.yellowShadow
          : (inverted ? Colors.white.withValues(alpha: 0.72) : UITheme.borderSoft);
      final textColor = pressed
          ? UITheme.textDark
          : (inverted ? Colors.white : UITheme.textMuted);
      canvas.drawRRect(rr, Paint()..color = fillColor);
      canvas.drawRRect(
        rr,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = pressed ? 1.4 : 1.1,
      );
      CanvasText.paintInRect(
        canvas,
        '$v',
        rect,
        size: fs,
        color: textColor,
        display: true,
      );
      x += pillW + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TrumpetValvesMiniPainter old) =>
      !listEquals(old.pressedValves, pressedValves) ||
      old.pillW != pillW ||
      old.inverted != inverted;
}

/// Compact pure-`CustomPaint` read-only keyboard landmark strip (NOT
/// `PianoWidget` and contains zero `Text` widgets!).
///
/// Always frames complete 2-black-key (`C–D–E`) and 3-black-key (`F–G–A–B`)
/// landmark groups so novices immediately anchor every note on the piano.
class KeyPositionMiniKeyboard extends StatelessWidget {
  const KeyPositionMiniKeyboard({
    super.key,
    required this.highlightMidis,
    this.activeMidi,
    this.fingerHints = const <int, int>{},
    this.preferFlats = false,
    this.height = 60.0,
    this.accentColor = UITheme.blue,
  });

  final List<int> highlightMidis;
  final int? activeMidi;
  final Map<int, int> fingerHints;
  final bool preferFlats;
  final double height;
  final Color accentColor;

  /// Computes a clean landmark-preserving `(startMidi, endMidi)` window so
  /// 2-black-key and 3-black-key groups are never sliced in half.
  static ({int start, int end}) computeLandmarkWindow(
    List<int> midis, {
    int? activeMidi,
  }) {
    final valid = <int>[
      for (final m in midis)
        if (m >= 21 && m <= 108) m,
      if (activeMidi != null && activeMidi >= 21 && activeMidi <= 108)
        activeMidi,
    ];
    if (valid.isEmpty) return (start: 60, end: 71); // C4..B4 (2+3 groups)
    valid.sort();
    var lo = valid.first;
    var hi = valid.last;
    if (hi - lo > 24) {
      final anchor = (activeMidi != null && activeMidi >= 21 && activeMidi <= 108)
          ? activeMidi
          : lo;
      lo = (anchor - 7).clamp(21, 96);
      hi = (anchor + 12).clamp(lo + 11, 108);
    }

    // Snap start down to C (pc=0) or F (pc=5) so black-key groups stay whole.
    int snapDown(int m) {
      final pc = MusicTheory.posMod(m, 12);
      final cBelow = m - pc;
      if (pc >= 5 && hi - cBelow > 16) {
        return cBelow + 5; // F below
      }
      return cBelow; // C below
    }

    // Snap end up to E (pc=4) or B (pc=11) so black-key groups stay whole.
    int snapUp(int m) {
      final pc = MusicTheory.posMod(m, 12);
      final cBelow = m - pc;
      return pc <= 4 ? cBelow + 4 : cBelow + 11;
    }

    var start = snapDown(lo).clamp(24, 96);
    var end = snapUp(hi).clamp(start + 11, 108);

    // Ensure at least one complete 2-black-key + 3-black-key pair (>= 11 semis).
    if (end - start < 11) {
      final startPc = MusicTheory.posMod(start, 12);
      if (startPc == 0) {
        end = (start + 11).clamp(start, 108); // C..B
      } else {
        end = (start + 11).clamp(start, 108); // F..E
      }
    }
    return (start: start, end: end);
  }

  @override
  Widget build(BuildContext context) {
    final h = height.clamp(48.0, 80.0);
    return LayoutBuilder(builder: (context, c) {
      final w = c.hasBoundedWidth ? c.maxWidth : 300.0;
      final size = Size(w, h);
      return SizedBox(
        width: w,
        height: h,
        child: CustomPaint(
          size: size,
          painter: _KeyPositionMiniPainter(
            highlightMidis: highlightMidis.toSet(),
            activeMidi: activeMidi,
            fingerHints: fingerHints,
            preferFlats: preferFlats,
            accentColor: accentColor,
          ),
        ),
      );
    });
  }
}

class _KeyPositionMiniPainter extends CustomPainter {
  _KeyPositionMiniPainter({
    required this.highlightMidis,
    required this.activeMidi,
    required this.fingerHints,
    required this.preferFlats,
    required this.accentColor,
  });

  final Set<int> highlightMidis;
  final int? activeMidi;
  final Map<int, int> fingerHints;
  final bool preferFlats;
  final Color accentColor;

  static const Color _chassis = Color(0xFF3B2E28);
  static const Color _ivory = Color(0xFFFFFDF8);
  static const Color _blackKey = Color(0xFF2D3648);

  @override
  void paint(Canvas canvas, Size size) {
    final win = KeyPositionMiniKeyboard.computeLandmarkWindow(
      highlightMidis.toList(),
      activeMidi: activeMidi,
    );
    final whites = <int>[
      for (var m = win.start; m <= win.end; m++)
        if (!MusicTheory.isBlackKey(m)) m,
    ];
    if (whites.isEmpty) return;

    final outer = Offset.zero & size;
    final outerRR = RRect.fromRectAndRadius(outer, const Radius.circular(10));
    canvas.drawRRect(outerRR, Paint()..color = _chassis);

    const padX = 3.0;
    const padTop = 3.0;
    const padBot = 3.0;
    final availW = math.max(10.0, size.width - padX * 2);
    final availH = math.max(10.0, size.height - padTop - padBot);
    final whiteW = availW / whites.length;
    final gap = whiteW < 20 ? 0.6 : 1.0;
    final blackW = whiteW * 0.62;
    final blackH = availH * 0.54;

    final whiteX = <int, double>{};
    // Paint white keys.
    for (var i = 0; i < whites.length; i++) {
      final m = whites[i];
      final rx = padX + i * whiteW;
      whiteX[m] = rx;
      final r = Rect.fromLTWH(
        rx + gap,
        padTop,
        math.max(3.0, whiteW - gap * 2),
        availH,
      );
      final isActive = activeMidi == m;
      final isTarget = highlightMidis.contains(m);
      final noteCol = MusicTheory.midiToColor(m);

      Color fill = _ivory;
      if (isActive) {
        fill = UITheme.lighten(noteCol, 0.36);
      } else if (isTarget) {
        fill = UITheme.tintSurface(noteCol, 0.72);
      }
      final keyRR = RRect.fromRectAndCorners(
        r,
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      );
      canvas.drawRRect(keyRR, Paint()..color = fill);
      if (isTarget || isActive) {
        // Warm accent bottom lip on highlighted keys
        canvas.drawRect(
          Rect.fromLTWH(r.left + 1.0, r.bottom - 4.0, math.max(1.0, r.width - 2.0), 3.0),
          Paint()..color = isActive ? UITheme.yellow : noteCol,
        );
      }
      canvas.drawRRect(
        keyRR,
        Paint()
          ..color = isActive
              ? UITheme.yellowShadow
              : (isTarget ? noteCol : const Color(0xFFCBBDA6))
          ..style = PaintingStyle.stroke
          ..strokeWidth = isActive ? 2.0 : (isTarget ? 1.3 : 0.9),
      );

      final isC = MusicTheory.posMod(m, 12) == 0;
      final finger = fingerHints[m];
      final labelBottom = r.bottom - ((isTarget || isActive) ? 5.0 : 2.5);
      final lowerTop = r.top + blackH + 1.0;
      final lowerH = math.max(8.0, labelBottom - lowerTop);

      if (isTarget || isActive) {
        final lbl = (isC && r.width >= 22)
            ? MusicTheory.midiToFullName(m)
            : MusicTheory.midiToNoteName(m);
        final fs = (r.width * 0.36).clamp(8.5, 11.5);
        if (finger != null && lowerH >= 20.0) {
          // Finger badge sitting cleanly above the note name
          final badgeR = math.min(7.0, math.min(r.width * 0.30, lowerH * 0.28));
          final bc = Offset(r.center.dx, lowerTop + badgeR + 1.0);
          canvas.drawCircle(bc, badgeR, Paint()..color = isActive ? UITheme.textDark : noteCol);
          CanvasText.paintInRect(
            canvas,
            '$finger',
            Rect.fromCenter(center: bc, width: badgeR * 2 + 2, height: badgeR * 2),
            size: (badgeR * 1.32).clamp(8.0, 10.5),
            color: Colors.white,
            display: true,
          );
          final lblTop = bc.dy + badgeR + 0.5;
          CanvasText.paintInRect(
            canvas,
            lbl,
            Rect.fromLTRB(r.left, lblTop, r.right, labelBottom),
            size: math.min(fs, 10.0),
            color: UITheme.textDark,
            display: true,
          );
        } else {
          final text = finger != null && r.width >= 24 ? '$lbl·$finger' : lbl;
          CanvasText.paintInRect(
            canvas,
            text,
            Rect.fromLTRB(r.left, lowerTop, r.right, labelBottom),
            size: fs,
            color: UITheme.textDark,
            display: true,
          );
        }
      } else if (isC && r.width >= 14) {
        // Subtle C landmark anchor even when C itself isn't in the phrase
        CanvasText.paintInRect(
          canvas,
          MusicTheory.midiToFullName(m),
          Rect.fromLTRB(r.left, lowerTop, r.right, labelBottom),
          size: (r.width * 0.32).clamp(8.0, 10.0),
          color: UITheme.textMuted.withValues(alpha: 0.72),
          display: true,
        );
      }
    }

    // Paint black keys (2- and 3-black-key groups).
    for (var m = win.start; m <= win.end; m++) {
      if (!MusicTheory.isBlackKey(m)) continue;
      final prevX = whiteX[m - 1];
      if (prevX == null) continue;
      final r = Rect.fromLTWH(
        prevX + whiteW - blackW * 0.5,
        padTop,
        blackW,
        blackH,
      );
      final isActive = activeMidi == m;
      final isTarget = highlightMidis.contains(m);
      final noteCol = MusicTheory.midiToColor(m);
      final fill = isActive
          ? UITheme.yellow
          : (isTarget ? noteCol : _blackKey);
      final bRR = RRect.fromRectAndCorners(
        r,
        bottomLeft: const Radius.circular(3.5),
        bottomRight: const Radius.circular(3.5),
      );
      canvas.drawRRect(bRR, Paint()..color = fill);
      canvas.drawRRect(
        bRR,
        Paint()
          ..color = isActive
              ? UITheme.bgCard
              : (isTarget ? UITheme.yellow : const Color(0xFF141A26))
          ..style = PaintingStyle.stroke
          ..strokeWidth = isActive ? 1.8 : (isTarget ? 1.3 : 0.9),
      );

      if (isTarget || isActive) {
        final finger = fingerHints[m];
        final lbl = finger != null
            ? '$finger'
            : MusicTheory.midiToNoteName(m, preferFlats: preferFlats);
        CanvasText.paintInRect(
          canvas,
          lbl,
          Rect.fromLTRB(r.left, r.bottom - math.min(15.0, r.height * 0.55), r.right, r.bottom - 1.5),
          size: (r.width * 0.44).clamp(7.5, 9.5),
          color: isActive ? UITheme.textDark : Colors.white,
          display: true,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KeyPositionMiniPainter old) =>
      old.activeMidi != activeMidi ||
      old.preferFlats != preferFlats ||
      old.accentColor != accentColor ||
      old.highlightMidis.length != highlightMidis.length ||
      !old.highlightMidis.containsAll(highlightMidis) ||
      !mapEquals(old.fingerHints, fingerHints);
}

/// Procedural mini Otamatone stem position gauge (`Low · Mid · High`).
class _OtamatoneStemMiniWidget extends StatelessWidget {
  const _OtamatoneStemMiniWidget({
    required this.fraction,
    this.width = 74.0,
    this.height = 16.0,
  });

  final double fraction;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        size: Size(width, height),
        painter: _OtamatoneStemMiniPainter(fraction: fraction),
      ),
    );
  }
}

class _OtamatoneStemMiniPainter extends CustomPainter {
  _OtamatoneStemMiniPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height * 0.5;
    final headR = math.min(size.height * 0.42, 6.2);
    final headC = Offset(headR + 1.0, cy);
    final trackL = headC.dx + headR + 2.0;
    final trackR = size.width - 3.0;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(trackL, cy - 3.0, trackR, cy + 3.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(trackRect, Paint()..color = UITheme.textDark);

    // Cute tiny Otamatone coral-outlined head
    canvas.drawCircle(headC, headR, Paint()..color = const Color(0xFFFFF8EE));
    canvas.drawCircle(
      headC,
      headR,
      Paint()
        ..color = const Color(0xFFB34754)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Glowing golden-coral stem position bead
    final bx = trackL + 4.0 + (trackR - trackL - 8.0) * fraction.clamp(0.0, 1.0);
    canvas.drawCircle(Offset(bx, cy), 4.6, Paint()..color = UITheme.yellow);
    canvas.drawCircle(
      Offset(bx, cy),
      4.6,
      Paint()
        ..color = UITheme.textDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _OtamatoneStemMiniPainter old) =>
      (old.fraction - fraction).abs() > 0.005;
}

/// Compact read-only fingering / key-position reference strip for ANY non-Voice
/// instrument.
///
/// - **Piano / Music Theory**: renders [KeyPositionMiniKeyboard] (`58–64px`)
///   highlighting all lesson/phrase notes, active key glow, and fingers `1–5`.
/// - **Dizi**: renders [DiziHolesMiniWidget] + breath cue + Jianpu.
/// - **Flute**: renders crisp key combinations (`T L1 L2 L3 · R1`) + register.
/// - **Trumpet**: renders [TrumpetValvesMiniWidget] + Concert/Written info.
/// - **Violin / Cello**: renders string + finger tape chips (`D · Open 0`, `A · H2`).
/// - **Guitar / Ukulele**: renders string + fret + finger cues (`B · Fr 1 · F1`).
/// - **Otamatone**: renders procedural stem-position slider (`Low / Mid / High`).
/// - **Voice**: strictly returns `SizedBox.shrink()` (3-Tier Notation Policy).
///
/// Guarantees zero `PianoWidget`, zero `StaffWidget`, zero `PitchMeterWidget`,
/// zero Unicode glyph tofu, and `<= 68px` height when `compact: true`.
class FingeringGuideStrip extends StatelessWidget {
  const FingeringGuideStrip({
    super.key,
    required this.midis,
    this.activeIndex = -1,
    required this.instrumentId,
    this.fingerHints,
    this.preferFlats = false,
    this.compact = false,
    this.showKeyStrip = true,
    this.showNoteNames = true,
    this.accentColor,
    this.onNoteSelected,
  });

  final List<int> midis;
  final int activeIndex;
  final String instrumentId;
  final List<int>? fingerHints;
  final bool preferFlats;
  final bool compact;

  /// When true on Piano / Music Theory, renders [KeyPositionMiniKeyboard].
  final bool showKeyStrip;

  /// Set false inside `LessonTeachCard` so note names inside the strip never
  /// duplicate the note-pill `Text` widgets checked by widget tests.
  final bool showNoteNames;
  final Color? accentColor;
  final ValueChanged<int>? onNoteSelected;

  @override
  Widget build(BuildContext context) {
    if (instrumentId == MusicTheory.instrumentVoice ||
        MusicTheory.getNotationMode(instrumentId) ==
            MusicTheory.notationPitchBarOnly) {
      return const SizedBox.shrink();
    }
    final validMidis = [for (final m in midis) if (m > 0) m];
    if (validMidis.isEmpty) return const SizedBox.shrink();

    final mod = InstrumentRegistry.getModuleOrNull(instrumentId);
    final accent = accentColor ?? mod?.color ?? UITheme.blue;
    final specs = FingeringGuide.resolveSequence(
      validMidis,
      instrumentId,
      fingerHints: fingerHints,
      preferFlats: preferFlats || (mod?.preferFlats ?? false),
    );
    final safeActive =
        (activeIndex >= 0 && activeIndex < specs.length) ? activeIndex : -1;

    // 1. Piano & Music Theory -> KeyPositionMiniKeyboard
    final isKeyboard = instrumentId == MusicTheory.instrumentPiano ||
        instrumentId == MusicTheory.instrumentTheory;
    if (isKeyboard && showKeyStrip) {
      final fingerMap = <int, int>{
        for (final s in specs)
          if (s.pianoFinger != null) s.midi: s.pianoFinger!,
      };
      return KeyPositionMiniKeyboard(
        key: const Key('fingering_mini_keyboard'),
        highlightMidis: validMidis,
        activeMidi: safeActive >= 0 ? specs[safeActive].midi : null,
        fingerHints: fingerMap,
        preferFlats: preferFlats,
        height: compact ? 58.0 : 64.0,
        accentColor: accent,
      );
    }

    // 2. Single-row active-note detail callout (used in compact Teach Card when
    //    note pills already display each note's visual badge above).
    if (compact && !showNoteNames) {
      final spec = specs[safeActive >= 0 ? safeActive : 0];
      return _buildActiveDetailBar(spec, accent);
    }

    // 3. Compact or full per-note reference chips (horizontal scroll -> zero overflow!).
    return Container(
      key: const Key('fingering_guide_strip'),
      constraints: BoxConstraints(maxHeight: compact ? 64.0 : 76.0),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: UITheme.tintSurface(accent, 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.30), width: 1.1),
      ),
      child: Center(
        heightFactor: 1.0,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < specs.length; i++) ...[
                if (i > 0) SizedBox(width: compact ? 5 : 7),
                _buildNoteChip(specs[i], i, i == safeActive, accent),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveDetailBar(NoteFingeringSpec spec, Color accent) {
    final accentDark = UITheme.darken(accent, 0.25);
    return Container(
      key: const Key('fingering_guide_strip'),
      constraints: const BoxConstraints(minHeight: 34, maxHeight: 54),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: UITheme.tintSurface(accent, 0.91),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.32), width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        children: [
          if (spec.diziHoles != null) ...[
            DiziHolesMiniWidget(
              holes: spec.diziHoles!,
              overblow: spec.diziOverblow,
              height: 15,
            ),
            const SizedBox(width: 8),
          ] else if (spec.trumpetValves != null) ...[
            TrumpetValvesMiniWidget(
              pressedValves: spec.trumpetValves!,
              height: 17,
            ),
            const SizedBox(width: 8),
          ] else if (spec.stemFraction != null) ...[
            _OtamatoneStemMiniWidget(fraction: spec.stemFraction!),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              spec.detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: (spec.diziHoles == null &&
                      spec.trumpetValves == null &&
                      spec.stemFraction == null)
                  ? TextAlign.center
                  : TextAlign.left,
              style: UITheme.bodyBoldStyle(size: 12.5, color: accentDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteChip(
    NoteFingeringSpec spec,
    int index,
    bool isActive,
    Color accent,
  ) {
    final accentDark = UITheme.darken(accent, 0.25);
    final bg = isActive ? accent : UITheme.bgCard;
    final fg = isActive ? Colors.white : UITheme.textDark;
    final subFg = isActive ? Colors.white.withValues(alpha: 0.92) : accentDark;
    final borderCol =
        isActive ? accentDark : accent.withValues(alpha: 0.32);

    Widget visual;
    if (spec.diziHoles != null) {
      visual = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DiziHolesMiniWidget(
            holes: spec.diziHoles!,
            overblow: spec.diziOverblow,
            height: compact ? 13 : 14,
            inkColor: isActive ? Colors.white : UITheme.textDark,
            paperColor: isActive ? accent : UITheme.bgCard,
            overblowColor: isActive ? UITheme.yellow : UITheme.red,
          ),
          if (spec.diziJianpu != null && spec.diziJianpu!.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              spec.diziJianpu!,
              style: UITheme.bodyBoldStyle(
                size: compact ? 10.5 : 11.5,
                color: subFg,
              ),
            ),
          ],
        ],
      );
    } else if (spec.trumpetValves != null) {
      visual = TrumpetValvesMiniWidget(
        pressedValves: spec.trumpetValves!,
        height: compact ? 15 : 17,
        inverted: isActive,
      );
    } else if (spec.stemFraction != null) {
      visual = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _OtamatoneStemMiniWidget(
            fraction: spec.stemFraction!,
            width: compact ? 52 : 62,
            height: 14,
          ),
          const SizedBox(width: 4),
          Text(
            spec.shortBadge,
            style: UITheme.bodyBoldStyle(
              size: compact ? 10.5 : 11.5,
              color: subFg,
            ),
          ),
        ],
      );
    } else {
      final subtitle = spec.fluteSummary ?? spec.shortBadge;
      visual = Text(
        subtitle,
        maxLines: 1,
        style: UITheme.bodyBoldStyle(
          size: compact ? 10.5 : 11.5,
          color: subFg,
        ),
      );
    }

    final chip = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderCol, width: isActive ? 1.5 : 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showNoteNames)
            Text(
              spec.noteName,
              maxLines: 1,
              style: UITheme.displayStyle(
                size: compact ? 11.5 : 12.5,
                color: fg,
              ),
            ),
          if (showNoteNames) const SizedBox(height: 1.5),
          visual,
        ],
      ),
    );

    if (onNoteSelected == null) return chip;
    return GestureDetector(
      onTap: () => onNoteSelected!(index),
      child: chip,
    );
  }
}
