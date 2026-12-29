import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ui_theme.dart';

/// Circular storybook avatar portrait medallion for profiles, the HUD and the
/// navigation rail (1:1 port of Godot `AvatarBadgeWidget`).
///
/// * The 6 companions (`pip`, `bramble`, `sootie`, `ember`, `mochi`, `koda`)
///   render a cleanly cropped circular portrait of `assets/mascot/<id>_idle.png`.
/// * `coro` (bakery owl), `lulu` (seagull) and `momo` (twilight moon) render
///   warm illustrated vector emblems.
/// * Anything else falls back to a tinted medallion with a bold monogram.
class AvatarBadgeWidget extends StatelessWidget {
  const AvatarBadgeWidget(
    this.avatarId, {
    super.key,
    this.size = 44,
    this.showRing = true,
  });

  final String avatarId;
  final double size;
  final bool showRing;

  static const Map<String, AvatarPortraitSpec> portraitSpecs = {
    'pip': AvatarPortraitSpec(
      asset: 'assets/mascot/pip_idle.png',
      bg: Color(0xFFFCEEE9),
      ring: Color(0xFFC84B4B),
      cropLeft: 0.18,
      cropTop: 0.00,
      cropSide: 0.74,
    ),
    'bramble': AvatarPortraitSpec(
      asset: 'assets/mascot/bramble_idle.png',
      bg: Color(0xFFEAF4EC),
      ring: Color(0xFF5A9367),
      cropLeft: 0.10,
      cropTop: 0.01,
      cropSide: 0.80,
    ),
    'sootie': AvatarPortraitSpec(
      asset: 'assets/mascot/sootie_idle.png',
      bg: Color(0xFFF1ECF8),
      ring: Color(0xFF6D5B8F),
      cropLeft: 0.06,
      cropTop: 0.04,
      cropSide: 0.88,
    ),
    'ember': AvatarPortraitSpec(
      asset: 'assets/mascot/ember_idle.png',
      bg: Color(0xFFFDF0E4),
      ring: Color(0xFFD97E4A),
      cropLeft: 0.08,
      cropTop: 0.04,
      cropSide: 0.84,
    ),
    'mochi': AvatarPortraitSpec(
      asset: 'assets/mascot/mochi_idle.png',
      bg: Color(0xFFE9F4F2),
      ring: Color(0xFF4A9894),
      cropLeft: 0.08,
      cropTop: 0.02,
      cropSide: 0.84,
    ),
    'koda': AvatarPortraitSpec(
      asset: 'assets/mascot/koda_idle.png',
      bg: Color(0xFFEBF3F8),
      ring: Color(0xFF4E89AE),
      cropLeft: 0.08,
      cropTop: 0.02,
      cropSide: 0.84,
    ),
  };

  static const List<String> emblemIds = ['coro', 'lulu', 'momo'];

  static String normalizeId(String id) {
    final clean = id.trim().toLowerCase();
    return clean.isEmpty ? 'pip' : clean;
  }

  /// Warm accent color associated with an avatar id (ring & monogram tint).
  static Color accentFor(String id) {
    final aid = normalizeId(id);
    final spec = portraitSpecs[aid];
    if (spec != null) return spec.ring;
    switch (aid) {
      case 'coro':
        return UITheme.orange;
      case 'lulu':
        return UITheme.blue;
      case 'momo':
        return UITheme.purple;
    }
    const palette = [
      UITheme.teal,
      UITheme.rose,
      UITheme.blue,
      UITheme.green,
      UITheme.orange,
      UITheme.purple,
    ];
    int h = 0;
    for (final cu in aid.codeUnits) {
      h = (h * 31 + cu) & 0x7fffffff;
    }
    return palette[h % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final aid = normalizeId(avatarId);
    final side = math.max(16.0, size);
    final r = side * 0.46;
    final ringW = (side * 0.055).clamp(1.8, 2.8).toDouble();
    final spec = portraitSpecs[aid];

    final Widget content;
    if (spec != null) {
      final drawR = r - ringW * 0.35;
      final imgSide = drawR * 2 / spec.cropSide;
      content = Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _AvatarBackdropPainter(bg: spec.bg, side: side),
            ),
          ),
          Center(
            child: ClipOval(
              child: SizedBox(
                width: drawR * 2,
                height: drawR * 2,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: -spec.cropLeft * imgSide,
                      top: -spec.cropTop * imgSide,
                      width: imgSide,
                      height: imgSide,
                      child: Image.asset(
                        spec.asset,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (context, error, stack) => CustomPaint(
                          painter: _MonogramPainter(
                            accent: spec.ring,
                            letter: aid.substring(0, 1).toUpperCase(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showRing)
            Positioned.fill(
              child: CustomPaint(
                painter: _AvatarRingPainter(
                  ring: spec.ring,
                  side: side,
                  highlightAlpha: 0.72,
                ),
              ),
            ),
        ],
      );
    } else {
      content = CustomPaint(
        painter: _AvatarEmblemPainter(avatarId: aid, showRing: showRing),
      );
    }

    return Semantics(
      label: 'Avatar $aid',
      child: SizedBox(width: side, height: side, child: content),
    );
  }
}

/// Normalized square crop + palette of a companion portrait medallion.
class AvatarPortraitSpec {
  const AvatarPortraitSpec({
    required this.asset,
    required this.bg,
    required this.ring,
    required this.cropLeft,
    required this.cropTop,
    required this.cropSide,
  });

  final String asset;
  final Color bg;
  final Color ring;
  final double cropLeft;
  final double cropTop;
  final double cropSide;
}

class _AvatarBackdropPainter extends CustomPainter {
  _AvatarBackdropPainter({required this.bg, required this.side});
  final Color bg;
  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = side * 0.46;
    canvas.drawCircle(
      c + Offset(0, math.max(1.0, side * 0.035)),
      r,
      Paint()..color = const Color(0x1C3D2E1F),
    );
    canvas.drawCircle(c, r, Paint()..color = bg);
  }

  @override
  bool shouldRepaint(covariant _AvatarBackdropPainter old) =>
      old.bg != bg || old.side != side;
}

class _AvatarRingPainter extends CustomPainter {
  _AvatarRingPainter({
    required this.ring,
    required this.side,
    required this.highlightAlpha,
  });
  final Color ring;
  final double side;
  final double highlightAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    _drawRings(canvas, size.center(Offset.zero), side, ring, highlightAlpha);
  }

  @override
  bool shouldRepaint(covariant _AvatarRingPainter old) =>
      old.ring != ring || old.side != side || old.highlightAlpha != highlightAlpha;
}

void _drawRings(Canvas canvas, Offset c, double side, Color ring, double hlAlpha) {
  final r = side * 0.46;
  final ringW = (side * 0.055).clamp(1.8, 2.8).toDouble();
  canvas.drawCircle(
    c,
    r - ringW * 0.5,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, ringW * 0.55)
      ..color = Colors.white.withValues(alpha: hlAlpha),
  );
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringW
      ..color = ring,
  );
}

class _MonogramPainter extends CustomPainter {
  _MonogramPainter({required this.accent, required this.letter});
  final Color accent;
  final String letter;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) * 0.5;
    _paintMonogram(canvas, c, r, accent, letter);
  }

  @override
  bool shouldRepaint(covariant _MonogramPainter old) =>
      old.accent != accent || old.letter != letter;
}

void _paintMonogram(Canvas canvas, Offset c, double r, Color accent, String letter) {
  canvas.drawCircle(
    c,
    r,
    Paint()..color = Color.lerp(accent, UITheme.bgSurface, 0.80)!,
  );
  final tp = TextPainter(
    text: TextSpan(
      text: letter,
      style: UITheme.displayStyle(
        size: math.max(10.0, r * 1.05),
        color: UITheme.darken(accent, 0.16),
        height: 1.0,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
}

class _AvatarEmblemPainter extends CustomPainter {
  _AvatarEmblemPainter({required this.avatarId, required this.showRing});
  final String avatarId;
  final bool showRing;

  Paint _f(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Path _poly(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final pt in pts.skip(1)) {
      p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final c = size.center(Offset.zero);
    final r = side * 0.46;
    canvas.drawCircle(
      c + Offset(0, math.max(1.0, side * 0.035)),
      r,
      _f(const Color(0x1C3D2E1F)),
    );
    switch (avatarId) {
      case 'coro':
        _coro(canvas, c, r);
        if (showRing) _drawRings(canvas, c, side, UITheme.orange, 0.65);
      case 'lulu':
        _lulu(canvas, c, r);
        if (showRing) _drawRings(canvas, c, side, UITheme.blue, 0.65);
      case 'momo':
        _momo(canvas, c, r);
        if (showRing) {
          _drawRings(canvas, c, side, UITheme.lighten(UITheme.purple, 0.18), 0.45);
        }
      default:
        final accent = AvatarBadgeWidget.accentFor(avatarId);
        final letter = avatarId.isEmpty ? 'M' : avatarId.substring(0, 1).toUpperCase();
        _paintMonogram(canvas, c, r, accent, letter);
        if (showRing) _drawRings(canvas, c, side, accent, 0.65);
    }
  }

  void _coro(Canvas canvas, Offset c, double r) {
    const accent = UITheme.orange;
    canvas.drawCircle(c, r, _f(const Color(0xFFFDF1E5)));
    final hc = c + Offset(0, r * 0.08);
    final hr = r * 0.62;
    canvas.drawPath(
      _poly([
        hc + Offset(-hr * 0.85, -hr * 0.35),
        hc + Offset(-hr * 0.78, -hr * 1.10),
        hc + Offset(-hr * 0.20, -hr * 0.78),
      ]),
      _f(accent),
    );
    canvas.drawPath(
      _poly([
        hc + Offset(hr * 0.85, -hr * 0.35),
        hc + Offset(hr * 0.78, -hr * 1.10),
        hc + Offset(hr * 0.20, -hr * 0.78),
      ]),
      _f(accent),
    );
    canvas.drawCircle(hc, hr, _f(accent));
    final eyeDx = hr * 0.36;
    final eyeY = hc.dy - hr * 0.06;
    for (final sx in [-1.0, 1.0]) {
      final ec = Offset(hc.dx + sx * eyeDx, eyeY);
      canvas.drawCircle(ec, hr * 0.36, _f(const Color(0xFFFFF7E8)));
      canvas.drawCircle(ec, hr * 0.19, _f(UITheme.textDark));
      canvas.drawCircle(ec + Offset(-hr * 0.06, -hr * 0.06),
          math.max(1.0, hr * 0.07), _f(Colors.white));
    }
    canvas.drawPath(
      _poly([
        Offset(hc.dx, eyeY + hr * 0.06),
        Offset(hc.dx + hr * 0.16, eyeY + hr * 0.24),
        Offset(hc.dx, eyeY + hr * 0.44),
        Offset(hc.dx - hr * 0.16, eyeY + hr * 0.24),
      ]),
      _f(UITheme.yellow),
    );
  }

  void _lulu(Canvas canvas, Offset c, double r) {
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(c, r, _f(const Color(0xFFC6E2F5)));
    final wave = <Offset>[];
    for (int i = 0; i <= 16; i++) {
      final a = 0.16 * math.pi + i * (0.68 * math.pi) / 16.0;
      wave.add(c + Offset(math.cos(a) * r * 0.94, math.sin(a) * r * 0.94));
    }
    wave.addAll([
      c + Offset(-r * 0.78, r * 0.34),
      c + Offset(0, r * 0.26),
      c + Offset(r * 0.78, r * 0.34),
    ]);
    canvas.drawPath(_poly(wave), _f(const Color(0xFF4E89AE)));
    final bc = c + Offset(-r * 0.06, r * 0.14);
    canvas.drawOval(
        Rect.fromCenter(center: bc, width: r * 0.84, height: r * 0.56),
        _f(UITheme.bgSurface));
    canvas.drawPath(
      _poly([
        bc + Offset(-r * 0.44, -r * 0.04),
        bc + Offset(-r * 0.02, -r * 0.16),
        bc + Offset(r * 0.14, r * 0.06),
        bc + Offset(-r * 0.30, r * 0.14),
      ]),
      _f(const Color(0xFF6C9FC0)),
    );
    final hc = c + Offset(r * 0.18, -r * 0.16);
    canvas.drawCircle(hc, r * 0.28, _f(UITheme.bgSurface));
    canvas.drawPath(
      _poly([
        hc + Offset(r * 0.20, -r * 0.08),
        hc + Offset(r * 0.54, r * 0.01),
        hc + Offset(r * 0.18, r * 0.10),
      ]),
      _f(UITheme.yellow),
    );
    canvas.drawCircle(hc + Offset(r * 0.07, -r * 0.04), math.max(1.4, r * 0.08),
        _f(UITheme.textDark));
    canvas.drawCircle(hc + Offset(r * 0.04, -r * 0.07), math.max(0.8, r * 0.03),
        _f(Colors.white));
    canvas.restore();
  }

  void _momo(Canvas canvas, Offset c, double r) {
    const night = Color(0xFF544375);
    canvas.drawCircle(c, r, _f(night));
    final mc = c + Offset(-r * 0.06, r * 0.02);
    canvas.drawCircle(mc, r * 0.54, _f(const Color(0xFFF6CC6B)));
    canvas.drawCircle(mc + Offset(r * 0.24, -r * 0.12), r * 0.44, _f(night));
    _miniStar(canvas, c + Offset(r * 0.38, -r * 0.32), r * 0.18);
    _miniStar(canvas, c + Offset(r * 0.48, r * 0.14), r * 0.11);
    canvas.drawCircle(c + Offset(-r * 0.44, -r * 0.38), math.max(1.0, r * 0.055),
        _f(const Color(0xFFFFF6D6)));
  }

  void _miniStar(Canvas canvas, Offset ce, double rad) {
    canvas.drawPath(
      _poly([
        ce + Offset(0, -rad),
        ce + Offset(rad * 0.26, -rad * 0.26),
        ce + Offset(rad, 0),
        ce + Offset(rad * 0.26, rad * 0.26),
        ce + Offset(0, rad),
        ce + Offset(-rad * 0.26, rad * 0.26),
        ce + Offset(-rad, 0),
        ce + Offset(-rad * 0.26, -rad * 0.26),
      ]),
      _f(const Color(0xFFFFF6D6)),
    );
  }

  @override
  bool shouldRepaint(covariant _AvatarEmblemPainter old) =>
      old.avatarId != avatarId || old.showRing != showRing;
}
