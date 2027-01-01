import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// Crisp Duolingo-flag-style miniature instrument badge.
///
/// Draws a colored flag-shaped badge (instrument color fill + darker accent
/// border) with a tiny procedural vector instrument glyph for all 11 instruments:
/// `piano`, `guitar`, `ukulele`, `violin`, `cello`, `flute`, `dizi`,
/// `trumpet`, `voice`, `otamatone`, `theory`. Unknown ids render a clean eighth-note glyph.
///
/// [size] is the badge height basis; the badge is `size * 1.4` wide and
/// `size` tall (34×24 flag proportion).
class InstrumentIconWidget extends StatelessWidget {
  const InstrumentIconWidget(
    this.instrumentId, {
    super.key,
    this.size = 28,
    this.roundedBadge = true,
  });

  final String instrumentId;
  final double size;
  final bool roundedBadge;

  static const double aspect = 34.0 / 24.0;

  @override
  Widget build(BuildContext context) {
    final h = math.max(12.0, size);
    final w = h * aspect;
    final info = MusicTheory.getInstrumentInfo(instrumentId);
    return Semantics(
      label: '${info['name'] ?? instrumentId} icon',
      child: SizedBox(
        width: w,
        height: h,
        child: CustomPaint(
          painter: InstrumentIconPainter(
            instrumentId: instrumentId,
            roundedBadge: roundedBadge,
          ),
        ),
      ),
    );
  }
}

class InstrumentIconPainter extends CustomPainter {
  InstrumentIconPainter({required this.instrumentId, this.roundedBadge = true});

  final String instrumentId;
  final bool roundedBadge;

  static Color colorFor(String id) {
    final info = MusicTheory.getInstrumentInfo(id);
    final c = info['color'];
    return c is Color ? c : UITheme.blue;
  }

  static Color accentFor(String id) {
    final info = MusicTheory.getInstrumentInfo(id);
    final c = info['accent'];
    return c is Color ? c : UITheme.darken(colorFor(id), 0.25);
  }

  Paint _f(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint _s(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = colorFor(instrumentId);
    final border = accentFor(instrumentId);
    final rect = Offset.zero & size;
    final radius = roundedBadge ? size.height * 0.2 : 2.0;
    final rr = RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius));
    canvas.drawRRect(rr, _f(bg));
    // Subtle top sheen for a tactile enamel-pin feel.
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.42),
      _f(Colors.white.withValues(alpha: 0.10)),
    );
    canvas.restore();
    canvas.drawRRect(rr, _s(border, math.max(1.6, size.height * 0.085)));

    // Glyphs are authored in a 34x24 coordinate space: scale around the center.
    final k = size.height / 24.0;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k, k);
    switch (instrumentId) {
      case MusicTheory.instrumentPiano:
        _piano(canvas);
      case MusicTheory.instrumentGuitar:
        _guitar(canvas);
      case MusicTheory.instrumentUkulele:
        _ukulele(canvas);
      case MusicTheory.instrumentViolin:
        _violin(canvas);
      case MusicTheory.instrumentCello:
        _cello(canvas);
      case MusicTheory.instrumentFlute:
        _flute(canvas);
      case MusicTheory.instrumentDizi:
        _dizi(canvas);
      case MusicTheory.instrumentTrumpet:
        _trumpet(canvas);
      case MusicTheory.instrumentVoice:
        _voice(canvas);
      case MusicTheory.instrumentOtamatone:
        _otamatone(canvas);
      case MusicTheory.instrumentTheory:
        _theory(canvas);
      default:
        _defaultNote(canvas);
    }
    canvas.restore();
  }

  // All glyphs below are drawn in a 34x24 space centered on (0,0).

  void _piano(Canvas canvas) {
    const kw = 34.0 - 8.0;
    const kh = 24.0 - 8.0;
    const kx = -13.0;
    const ky = -8.0;
    canvas.drawRect(const Rect.fromLTWH(kx, ky, kw, kh), _f(Colors.white));
    const step = kw / 5.0;
    for (int i = 1; i < 5; i++) {
      canvas.drawLine(Offset(kx + i * step, ky), Offset(kx + i * step, ky + kh),
          _s(const Color(0xFFB8C5DA), 1.0)..strokeCap = StrokeCap.butt);
    }
    for (final b in [0, 1, 3]) {
      canvas.drawRect(
        Rect.fromLTWH(kx + (b + 0.65) * step, ky, step * 0.68, kh * 0.58),
        _f(const Color(0xFF232B3A)),
      );
    }
  }

  void _guitar(Canvas canvas) {
    const dark = Color(0xFF4A2C16);
    const body = Color(0xFFFFF4E0);
    canvas.drawLine(const Offset(-8, 7), const Offset(10, -7), _s(dark, 2.6));
    canvas.drawCircle(const Offset(-5, 4), 5.2, _f(body));
    canvas.drawCircle(const Offset(-1, 1), 3.8, _f(body));
    canvas.drawCircle(const Offset(-4, 3), 1.8, _f(dark));
    canvas.drawLine(const Offset(-2.5, 1.8), const Offset(10, -7), _s(dark, 1.4));
  }

  void _ukulele(Canvas canvas) {
    const dark = Color(0xFF5A3018);
    const body = Color(0xFFFFE8B6);
    canvas.drawLine(const Offset(-6, 5), const Offset(9, -6), _s(dark, 2.2));
    canvas.drawCircle(const Offset(-4, 3.5), 4.6, _f(body));
    canvas.drawCircle(const Offset(-0.5, 0.8), 3.2, _f(body));
    canvas.drawCircle(const Offset(-3, 2.8), 1.5, _f(dark));
    canvas.drawCircle(const Offset(9.5, -6.5), 2.0, _f(dark));
  }

  void _violin(Canvas canvas) {
    const dark = Color(0xFF3D1E1E);
    const body = Color(0xFFFFE2D6);
    canvas.drawLine(const Offset(-10, -6), const Offset(10, 6),
        _s(const Color(0xFFFFF3D1), 1.6));
    canvas.drawLine(const Offset(0, -9), const Offset(0, 8), _s(dark, 2.2));
    canvas.drawCircle(const Offset(0, 3.5), 4.6, _f(body));
    canvas.drawCircle(const Offset(0, -1.5), 3.4, _f(body));
    canvas.drawLine(const Offset(-2, 2.5), const Offset(2, 2.5), _s(dark, 1.2));
    canvas.drawLine(const Offset(0, -9), const Offset(0, 1), _s(dark, 1.1));
  }

  void _cello(Canvas canvas) {
    const dark = Color(0xFF2B1A4A);
    const body = Color(0xFFF3EAFF);
    canvas.drawLine(const Offset(0, -9), const Offset(0, 10), _s(dark, 2.4));
    canvas.drawCircle(const Offset(0, 2.5), 5.6, _f(body));
    canvas.drawCircle(const Offset(0, -2.8), 4.2, _f(body));
    canvas.drawLine(const Offset(-2.5, 2), const Offset(2.5, 2), _s(dark, 1.5));
    canvas.drawLine(const Offset(0, -9), const Offset(0, 0), _s(dark, 1.2));
  }

  void _flute(Canvas canvas) {
    canvas.drawLine(const Offset(-12, 2), const Offset(12, -3),
        _s(const Color(0xFFEDF4FA), 3.2));
    for (final k in [-5.0, 0.0, 5.0]) {
      canvas.drawCircle(Offset(k, -k * 0.2 - 0.4), 1.6, _f(const Color(0xFF3C6C84)));
    }
  }

  void _dizi(Canvas canvas) {
    canvas.drawLine(const Offset(-12, 1), const Offset(11, -3),
        _s(const Color(0xFFF6DC9B), 3.4));
    for (final k in [-4.0, 1.0, 6.0]) {
      canvas.drawCircle(Offset(k, -k * 0.17 - 0.5), 1.4, _f(const Color(0xFF6E4414)));
    }
    canvas.drawLine(const Offset(-10, 2), const Offset(-10, 8.5),
        _s(const Color(0xFFC84B4B), 2.0));
  }

  void _trumpet(Canvas canvas) {
    const brass = Color(0xFFFFF1B8);
    canvas.drawLine(const Offset(-11, 1), const Offset(6, 1),
        _s(brass, 2.6)..strokeCap = StrokeCap.butt);
    final bell = Path()
      ..moveTo(4, -0.5)
      ..lineTo(12, -6)
      ..lineTo(12, 7.5)
      ..lineTo(4, 2.5)
      ..close();
    canvas.drawPath(bell, _f(brass));
    for (final vx in [-4.0, -1.0, 2.0]) {
      canvas.drawLine(Offset(vx, -4.5), Offset(vx, 4.5),
          _s(const Color(0xFF7D4E08), 1.6));
    }
  }

  void _voice(Canvas canvas) {
    canvas.drawCircle(const Offset(0, -3), 4.5, _f(Colors.white));
    canvas.drawLine(const Offset(-4, -3), const Offset(4, -3),
        _s(const Color(0xFF9B5DE5), 1.2));
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, -1), radius: 6.2),
      0.15 * math.pi,
      0.70 * math.pi,
      false,
      _s(Colors.white, 1.8),
    );
    canvas.drawLine(const Offset(0, 5), const Offset(0, 8.5), _s(Colors.white, 1.8));
    canvas.drawLine(const Offset(-4, 8.5), const Offset(4, 8.5), _s(Colors.white, 1.8));
  }

  void _defaultNote(Canvas canvas) {
    canvas.drawCircle(const Offset(-2.5, 4), 3.4, _f(Colors.white));
    canvas.drawLine(const Offset(0.6, 4), const Offset(0.6, -6.5), _s(Colors.white, 2.0));
    canvas.drawLine(const Offset(0.6, -6.5), const Offset(6, -3.8), _s(Colors.white, 2.0));
  }

  void _otamatone(Canvas canvas) {
    const body = Color(0xFFFFF8EE);
    const ink = Color(0xFF3A2D28);
    // Curved eighth-note stem + flag
    canvas.drawLine(const Offset(-1, 2.5), const Offset(8, -6.5), _s(body, 2.8));
    canvas.drawLine(const Offset(8, -6.5), const Offset(11, -1.5), _s(body, 2.2));
    // Cute rounded Otamatone head
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-4.5, 2.5), width: 11.5, height: 9.8),
      _f(body),
    );
    // Tiny eyes & open "wah" mouth
    canvas.drawCircle(const Offset(-6.5, 1.0), 1.1, _f(ink));
    canvas.drawCircle(const Offset(-2.5, 1.0), 1.1, _f(ink));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-4.5, 4.4), width: 4.2, height: 2.6),
      _f(const Color(0xFF8D3242)),
    );
  }

  void _theory(Canvas canvas) {
    // Miniature Koriko staff lines
    final staffPaint = _s(const Color(0xD2FFF8EE), 1.05);
    for (final y in const [-5.4, -1.8, 1.8, 5.4]) {
      canvas.drawLine(Offset(-11.5, y), Offset(11.5, y), staffPaint);
    }
    // Crisp beamed eighth-note pair rising across the staff
    const noteWhite = Color(0xFFFFFDF7);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-4.8, 3.6), width: 4.6, height: 3.2),
      _f(noteWhite),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(2.2, 0.2), width: 4.6, height: 3.2),
      _f(noteWhite),
    );
    canvas.drawLine(
        const Offset(-2.9, 3.2), const Offset(-2.9, -4.8), _s(noteWhite, 1.7));
    canvas.drawLine(
        const Offset(4.1, -0.2), const Offset(4.1, -7.2), _s(noteWhite, 1.7));
    canvas.drawLine(
        const Offset(-2.9, -4.8), const Offset(4.1, -7.2), _s(noteWhite, 2.2));
    // Sunlit honey-gold sparkle star for ear/theory discovery
    final star = Path()
      ..moveTo(9.0, -8.0)
      ..lineTo(9.8, -6.1)
      ..lineTo(11.7, -5.3)
      ..lineTo(9.8, -4.5)
      ..lineTo(9.0, -2.6)
      ..lineTo(8.2, -4.5)
      ..lineTo(6.3, -5.3)
      ..lineTo(8.2, -6.1)
      ..close();
    canvas.drawPath(star, _f(const Color(0xFFFFE599)));
  }

  @override
  bool shouldRepaint(covariant InstrumentIconPainter old) =>
      old.instrumentId != instrumentId || old.roundedBadge != roundedBadge;
}
