import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ui_theme.dart';

/// Crisp antialiased procedural vector icons for Mulingo's navigation rail,
/// bottom bar, HUD pills and controls (1:1 port of Godot `NavIconWidget`).
///
/// Never relies on system emoji fonts. Supported icon names:
/// `learn`, `songs`, `practice`, `create`, `progress`, `profile`, `settings`,
/// `flame`, `gem`, `star`, `mute`, `unmute`, `mic`, `midi`, `check`, `lock`,
/// `play`, `stop`, `heart`, `music`, `back`, `close`, `sparkles`.
///
/// Legacy Godot ids are accepted as aliases: `streak` → `flame`, `xp` → `star`,
/// `gems` → `gem`, `sound_on` → `unmute`, `sound_off` → `mute`.
///
/// When [filled] is true a soft tinted disc is painted behind the glyph
/// (used for the active navigation destination).
class NavIconWidget extends StatelessWidget {
  const NavIconWidget(
    this.iconName, {
    super.key,
    this.size = 22,
    this.color = UITheme.textDark,
    this.filled = false,
    this.semanticLabel,
  });

  final String iconName;
  final double size;
  final Color color;
  final bool filled;
  final String? semanticLabel;

  static const List<String> supportedIcons = [
    'learn', 'songs', 'practice', 'create', 'progress', 'profile', 'settings',
    'flame', 'gem', 'star', 'mute', 'unmute', 'mic', 'midi', 'check', 'lock',
    'play', 'stop', 'heart', 'music', 'back', 'close', 'sparkles',
  ];

  static const Map<String, String> _aliases = {
    'streak': 'flame',
    'xp': 'star',
    'gems': 'gem',
    'sound_on': 'unmute',
    'sound_off': 'mute',
    'gear': 'settings',
    'person': 'profile',
    'sparkle': 'sparkles',
    'note': 'music',
    'trophy': 'progress',
  };

  /// Resolves aliases to a canonical supported icon id (falls back to `learn`).
  static String resolve(String name) {
    final clean = name.trim().toLowerCase();
    final aliased = _aliases[clean] ?? clean;
    return supportedIcons.contains(aliased) ? aliased : 'learn';
  }

  @override
  Widget build(BuildContext context) {
    final side = math.max(8.0, size);
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox(
        width: side,
        height: side,
        child: CustomPaint(
          painter: NavIconPainter(
            iconName: resolve(iconName),
            color: color,
            filled: filled,
          ),
        ),
      ),
    );
  }
}

/// Painter exposed publicly so other custom painters can stamp nav icons.
class NavIconPainter extends CustomPainter {
  NavIconPainter({
    required this.iconName,
    required this.color,
    this.filled = false,
  });

  final String iconName;
  final Color color;
  final bool filled;

  Paint _fill(Color c) => Paint()
    ..color = c
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  Color _a(Color c, double alpha) => c.withValues(alpha: alpha);

  bool get _isLight => color.computeLuminance() > 0.72;

  Color get _contrast => _isLight ? UITheme.textDark : UITheme.bgSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 1) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = side * 0.44;
    final sw = math.max(1.6, side * 0.088);

    if (filled) {
      canvas.drawCircle(c, side * 0.5, _fill(_a(color, 0.14)));
    }
    final ir = filled ? r * 0.82 : r;
    final isw = filled ? sw * 0.9 : sw;

    switch (iconName) {
      case 'learn':
        _learnCompass(canvas, c, ir, isw);
      case 'songs':
        _songsNotes(canvas, c, ir, isw);
      case 'practice':
        _practiceMetronome(canvas, c, ir, isw);
      case 'create':
        _createSparkle(canvas, c, ir);
      case 'sparkles':
        _createSparkle(canvas, c, ir);
      case 'progress':
        _progressTrophy(canvas, c, ir, isw);
      case 'profile':
        _profilePerson(canvas, c, ir, isw);
      case 'settings':
        _settingsGear(canvas, c, ir);
      case 'flame':
        _streakFlame(canvas, c, ir);
      case 'gem':
        _gemsDiamond(canvas, c, ir, isw);
      case 'star':
        _xpStar(canvas, c, ir);
      case 'mute':
        _sound(canvas, c, ir, isw, false);
      case 'unmute':
        _sound(canvas, c, ir, isw, true);
      case 'mic':
        _mic(canvas, c, ir, isw);
      case 'midi':
        _midiKeys(canvas, c, ir, isw);
      case 'check':
        _checkCircle(canvas, c, ir, isw);
      case 'lock':
        _lock(canvas, c, ir, isw);
      case 'play':
        _playTriangle(canvas, c, ir);
      case 'stop':
        _stopSquare(canvas, c, ir);
      case 'heart':
        _heart(canvas, c, ir);
      case 'music':
        _singleNote(canvas, c, ir, isw);
      case 'back':
        _chevronBack(canvas, c, ir, isw);
      case 'close':
        _closeX(canvas, c, ir, isw);
      default:
        _learnCompass(canvas, c, ir, isw);
    }
  }

  // --- Navigation destinations -------------------------------------------

  void _learnCompass(Canvas canvas, Offset c, double r, double sw) {
    canvas.drawCircle(c, r * 0.90, _stroke(color, sw));
    final tickW = math.max(1.2, sw * 0.65);
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi * 0.5;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + dir * (r * 0.72), c + dir * (r * 0.88),
          _stroke(color, tickW));
    }
    const ang = -math.pi * 0.25;
    final fwd = Offset(math.cos(ang), math.sin(ang));
    final side = Offset(-fwd.dy, fwd.dx);
    final tipNe = c + fwd * (r * 0.62);
    final tipSw = c - fwd * (r * 0.62);
    final midL = c + side * (r * 0.24);
    final midR = c - side * (r * 0.24);
    canvas.drawPath(_poly([tipNe, midL, midR]), _fill(color));
    canvas.drawPath(_poly([tipSw, midR, midL]), _fill(_a(color, 0.32)));
    canvas.drawPath(_poly([tipNe, midL, tipSw, midR]),
        _stroke(color, math.max(1.0, sw * 0.55)));
    canvas.drawCircle(c, math.max(1.3, r * 0.11), _fill(_contrast));
  }

  void _songsNotes(Canvas canvas, Offset c, double r, double sw) {
    final n1 = c + Offset(-r * 0.44, r * 0.48);
    final n2 = c + Offset(r * 0.40, r * 0.30);
    final rx = r * 0.30;
    final ry = r * 0.22;
    _tiltedEllipse(canvas, n1, rx, ry, -0.35, color);
    _tiltedEllipse(canvas, n2, rx, ry, -0.35, color);
    final stemW = math.max(1.6, sw * 0.95);
    final s1Bot = n1 + Offset(rx * 0.78, -ry * 0.20);
    final s1Top = c + Offset(-r * 0.44 + rx * 0.78, -r * 0.66);
    final s2Bot = n2 + Offset(rx * 0.78, -ry * 0.20);
    final s2Top = c + Offset(r * 0.40 + rx * 0.78, -r * 0.84);
    final stem = _stroke(color, stemW)..strokeCap = StrokeCap.butt;
    canvas.drawLine(s1Bot, s1Top, stem);
    canvas.drawLine(s2Bot, s2Top, stem);
    final beamH = math.max(2.6, r * 0.26);
    canvas.drawPath(
      _poly([
        s1Top + Offset(-stemW * 0.45, 0),
        s2Top + Offset(stemW * 0.45, 0),
        s2Top + Offset(stemW * 0.45, beamH),
        s1Top + Offset(-stemW * 0.45, beamH),
      ]),
      _fill(color),
    );
  }

  void _singleNote(Canvas canvas, Offset c, double r, double sw) {
    final head = c + Offset(-r * 0.22, r * 0.50);
    final rx = r * 0.36;
    final ry = r * 0.27;
    _tiltedEllipse(canvas, head, rx, ry, -0.35, color);
    final stemX = head.dx + rx * 0.80;
    final stemW = math.max(1.6, sw * 0.95);
    canvas.drawLine(Offset(stemX, head.dy - ry * 0.2),
        Offset(stemX, c.dy - r * 0.86), _stroke(color, stemW));
    final flag = Path()
      ..moveTo(stemX, c.dy - r * 0.86)
      ..cubicTo(stemX + r * 0.18, c.dy - r * 0.56, stemX + r * 0.62,
          c.dy - r * 0.50, stemX + r * 0.46, c.dy - r * 0.04);
    canvas.drawPath(flag, _stroke(color, stemW));
  }

  void _practiceMetronome(Canvas canvas, Offset c, double r, double sw) {
    final topL = c + Offset(-r * 0.28, -r * 0.84);
    final topR = c + Offset(r * 0.28, -r * 0.84);
    final botR = c + Offset(r * 0.72, r * 0.82);
    final botL = c + Offset(-r * 0.72, r * 0.82);
    final body = _poly([topL, topR, botR, botL]);
    canvas.drawPath(body, _fill(_a(color, 0.14)));
    canvas.drawPath(body, _stroke(color, sw));
    canvas.drawLine(c + Offset(-r * 0.56, r * 0.44), c + Offset(r * 0.56, r * 0.44),
        _stroke(color, math.max(1.2, sw * 0.75)));
    final pivot = c + Offset(0, r * 0.44);
    final tip = c + Offset(r * 0.48, -r * 0.86);
    canvas.drawLine(pivot, tip, _stroke(color, sw));
    final bob = Offset.lerp(pivot, tip, 0.62)!;
    canvas.drawCircle(bob, math.max(2.2, r * 0.20), _fill(color));
    canvas.drawCircle(pivot, math.max(1.6, r * 0.12), _fill(color));
  }

  void _createSparkle(Canvas canvas, Offset c, double r) {
    _sparkleStar(canvas, c + Offset(-r * 0.14, r * 0.08), r * 0.84, color);
    _sparkleStar(canvas, c + Offset(r * 0.56, -r * 0.48), r * 0.36, color);
    _sparkleStar(canvas, c + Offset(r * 0.52, r * 0.48), r * 0.24,
        _a(color, 0.72));
  }

  void _progressTrophy(Canvas canvas, Offset c, double r, double sw) {
    final rimY = c.dy - r * 0.78;
    final cupW = r * 0.52;
    final cupMid = c.dy - r * 0.28;
    final cupBot = c.dy + r * 0.16;
    final pts = <Offset>[
      Offset(c.dx - cupW, rimY),
      Offset(c.dx + cupW, rimY),
    ];
    for (int i = 0; i <= 12; i++) {
      final a = i * math.pi / 12.0;
      pts.add(Offset(c.dx + math.cos(a) * cupW,
          cupMid + math.sin(a) * (cupBot - cupMid)));
    }
    canvas.drawPath(_poly(pts), _fill(color));
    final handleR = r * 0.26;
    final hsw = math.max(1.5, sw * 0.85);
    canvas.drawArc(
        Rect.fromCircle(center: Offset(c.dx - cupW, c.dy - r * 0.42), radius: handleR),
        math.pi * 0.5, math.pi, false, _stroke(color, hsw));
    canvas.drawArc(
        Rect.fromCircle(center: Offset(c.dx + cupW, c.dy - r * 0.42), radius: handleR),
        -math.pi * 0.5, math.pi, false, _stroke(color, hsw));
    canvas.drawLine(Offset(c.dx, cupBot - 1), Offset(c.dx, c.dy + r * 0.62),
        _stroke(color, math.max(2.2, sw * 1.25))..strokeCap = StrokeCap.butt);
    final base = Rect.fromLTWH(
        c.dx - r * 0.46, c.dy + r * 0.58, r * 0.92, math.max(2.4, r * 0.24));
    canvas.drawRRect(
        RRect.fromRectAndRadius(base, Radius.circular(math.max(1.2, r * 0.12))),
        _fill(color));
    canvas.drawLine(
      Offset(c.dx - cupW * 0.52, rimY + r * 0.20),
      Offset(c.dx - cupW * 0.46, rimY + r * 0.52),
      _stroke(const Color(0x59FFFFFF), math.max(1.2, sw * 0.6)),
    );
  }

  void _profilePerson(Canvas canvas, Offset c, double r, double sw) {
    canvas.drawCircle(c + Offset(0, -r * 0.36), r * 0.34, _fill(color));
    final body = Path()
      ..moveTo(c.dx - r * 0.78, c.dy + r * 0.86)
      ..cubicTo(c.dx - r * 0.78, c.dy + r * 0.10, c.dx - r * 0.36, c.dy + r * 0.04,
          c.dx, c.dy + r * 0.04)
      ..cubicTo(c.dx + r * 0.36, c.dy + r * 0.04, c.dx + r * 0.78, c.dy + r * 0.10,
          c.dx + r * 0.78, c.dy + r * 0.86)
      ..close();
    canvas.drawPath(body, _fill(color));
  }

  void _settingsGear(Canvas canvas, Offset c, double r) {
    final ringR = r * 0.52;
    final ringW = math.max(2.2, r * 0.30);
    canvas.drawCircle(c, ringR, _stroke(color, ringW));
    final toothIn = r * 0.56;
    final toothOut = r * 0.90;
    final half = r * 0.15;
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi * 2 / 8;
      final dir = Offset(math.cos(a), math.sin(a));
      final perp = Offset(-dir.dy, dir.dx);
      canvas.drawPath(
        _poly([
          c + dir * toothIn - perp * half,
          c + dir * toothOut - perp * (half * 0.82),
          c + dir * toothOut + perp * (half * 0.82),
          c + dir * toothIn + perp * half,
        ]),
        _fill(color),
      );
    }
  }

  // --- HUD pills ----------------------------------------------------------

  void _streakFlame(Canvas canvas, Offset c, double r) {
    final outer = [
      c + Offset(0, -r * 0.96),
      c + Offset(r * 0.28, -r * 0.58),
      c + Offset(r * 0.62, -r * 0.14),
      c + Offset(r * 0.68, r * 0.28),
      c + Offset(r * 0.52, r * 0.66),
      c + Offset(r * 0.22, r * 0.86),
      c + Offset(-r * 0.18, r * 0.86),
      c + Offset(-r * 0.54, r * 0.64),
      c + Offset(-r * 0.68, r * 0.24),
      c + Offset(-r * 0.54, -r * 0.22),
      c + Offset(-r * 0.30, -r * 0.44),
      c + Offset(-r * 0.22, -r * 0.18),
      c + Offset(-r * 0.08, -r * 0.56),
    ];
    canvas.drawPath(_smoothClosed(outer), _fill(color));
    var inner = UITheme.lighten(color, 0.55);
    if (color.computeLuminance() > 0.78) {
      inner = const Color(0xB8FFF5D6);
    }
    final core = [
      c + Offset(r * 0.04, -r * 0.16),
      c + Offset(r * 0.28, r * 0.18),
      c + Offset(r * 0.28, r * 0.54),
      c + Offset(0, r * 0.72),
      c + Offset(-r * 0.26, r * 0.52),
      c + Offset(-r * 0.24, r * 0.16),
    ];
    canvas.drawPath(_smoothClosed(core), _fill(inner));
  }

  void _xpStar(Canvas canvas, Offset c, double r) {
    final pts = <Offset>[];
    final outerR = r * 0.94;
    final innerR = r * 0.45;
    for (int i = 0; i < 10; i++) {
      final a = -math.pi * 0.5 + i * math.pi / 5.0;
      final rad = i.isEven ? outerR : innerR;
      pts.add(c + Offset(math.cos(a) * rad, math.sin(a) * rad));
    }
    final path = _poly(pts);
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, _stroke(color, 1.0));
  }

  void _gemsDiamond(Canvas canvas, Offset c, double r, double sw) {
    final topL = c + Offset(-r * 0.46, -r * 0.74);
    final topR = c + Offset(r * 0.46, -r * 0.74);
    final midR = c + Offset(r * 0.88, -r * 0.18);
    final bot = c + Offset(0, r * 0.86);
    final midL = c + Offset(-r * 0.88, -r * 0.18);
    canvas.drawPath(_poly([topL, topR, midR, bot, midL]), _fill(color));
    canvas.drawPath(
      _poly([topL, c + Offset(0, -r * 0.74), c + Offset(-r * 0.28, -r * 0.18), midL]),
      _fill(const Color(0x38FFFFFF)),
    );
    final facet = _stroke(const Color(0x85FFFFFF), math.max(1.0, sw * 0.55));
    canvas.drawLine(midL, midR, facet);
    final fL = c + Offset(-r * 0.30, -r * 0.18);
    final fR = c + Offset(r * 0.30, -r * 0.18);
    canvas.drawLine(topL, fL, facet);
    canvas.drawLine(topR, fR, facet);
    canvas.drawLine(fL, bot, facet);
    canvas.drawLine(fR, bot, facet);
  }

  void _heart(Canvas canvas, Offset c, double r) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * 0.82)
      ..cubicTo(c.dx - r * 0.30, c.dy + r * 0.56, c.dx - r * 0.94, c.dy + r * 0.14,
          c.dx - r * 0.90, c.dy - r * 0.30)
      ..cubicTo(c.dx - r * 0.86, c.dy - r * 0.78, c.dx - r * 0.24, c.dy - r * 0.92,
          c.dx, c.dy - r * 0.42)
      ..cubicTo(c.dx + r * 0.24, c.dy - r * 0.92, c.dx + r * 0.86, c.dy - r * 0.78,
          c.dx + r * 0.90, c.dy - r * 0.30)
      ..cubicTo(c.dx + r * 0.94, c.dy + r * 0.14, c.dx + r * 0.30, c.dy + r * 0.56,
          c.dx, c.dy + r * 0.82)
      ..close();
    canvas.drawPath(path, _fill(color));
    canvas.drawCircle(c + Offset(-r * 0.46, -r * 0.34), math.max(1.0, r * 0.13),
        _fill(const Color(0x66FFFFFF)));
  }

  // --- Controls -----------------------------------------------------------

  void _sound(Canvas canvas, Offset c, double r, double sw, bool active) {
    final sc = c + Offset(active ? -r * 0.14 : -r * 0.16, 0);
    canvas.drawPath(
      _poly([
        sc + Offset(-r * 0.68, -r * 0.28),
        sc + Offset(-r * 0.26, -r * 0.28),
        sc + Offset(r * 0.24, -r * 0.70),
        sc + Offset(r * 0.24, r * 0.70),
        sc + Offset(-r * 0.26, r * 0.28),
        sc + Offset(-r * 0.68, r * 0.28),
      ]),
      _fill(color),
    );
    if (active) {
      final o = sc + Offset(r * 0.28, 0);
      canvas.drawArc(Rect.fromCircle(center: o, radius: r * 0.36), -0.78, 1.56,
          false, _stroke(color, sw));
      canvas.drawArc(Rect.fromCircle(center: o, radius: r * 0.66), -0.82, 1.64,
          false, _stroke(color, sw));
    } else {
      final xc = sc + Offset(r * 0.68, 0);
      final xr = r * 0.30;
      canvas.drawLine(xc + Offset(-xr, -xr), xc + Offset(xr, xr), _stroke(color, sw));
      canvas.drawLine(xc + Offset(xr, -xr), xc + Offset(-xr, xr), _stroke(color, sw));
    }
  }

  void _mic(Canvas canvas, Offset c, double r, double sw) {
    final capsule = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + Offset(0, -r * 0.30), width: r * 0.68, height: r * 1.08),
      Radius.circular(r * 0.34),
    );
    canvas.drawRRect(capsule, _fill(color));
    final grill = _stroke(_a(_contrast, 0.55), math.max(1.0, sw * 0.45));
    for (final dy in [-0.52, -0.30, -0.08]) {
      canvas.drawLine(c + Offset(-r * 0.20, r * dy), c + Offset(r * 0.20, r * dy), grill);
    }
    canvas.drawArc(
      Rect.fromCircle(center: c + Offset(0, -r * 0.18), radius: r * 0.56),
      0.10 * math.pi, 0.80 * math.pi, false, _stroke(color, sw),
    );
    canvas.drawLine(c + Offset(0, r * 0.38), c + Offset(0, r * 0.74), _stroke(color, sw));
    canvas.drawLine(c + Offset(-r * 0.36, r * 0.80), c + Offset(r * 0.36, r * 0.80),
        _stroke(color, sw));
  }

  void _midiKeys(Canvas canvas, Offset c, double r, double sw) {
    final body = Rect.fromCenter(center: c, width: r * 1.80, height: r * 1.30);
    final rr = RRect.fromRectAndRadius(body, Radius.circular(r * 0.18));
    canvas.drawRRect(rr, _fill(_a(color, 0.14)));
    canvas.drawRRect(rr, _stroke(color, math.max(1.3, sw * 0.8)));
    final keyTop = body.top + body.height * 0.34;
    final step = body.width / 4;
    final thin = _stroke(color, math.max(1.0, sw * 0.55));
    for (int i = 1; i < 4; i++) {
      final x = body.left + step * i;
      canvas.drawLine(Offset(x, keyTop), Offset(x, body.bottom - 1), thin);
    }
    canvas.drawLine(Offset(body.left + 2, keyTop), Offset(body.right - 2, keyTop), thin);
    for (final i in [1, 2, 3]) {
      final x = body.left + step * i;
      canvas.drawRect(
        Rect.fromLTWH(x - step * 0.22, keyTop, step * 0.44, body.height * 0.38),
        _fill(color),
      );
    }
    // Little MIDI DIN-port dots along the top panel.
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(body.left + body.width * (0.30 + 0.20 * i), body.top + body.height * 0.17),
        math.max(1.0, r * 0.07),
        _fill(color),
      );
    }
  }

  void _checkCircle(Canvas canvas, Offset c, double r, double sw) {
    canvas.drawCircle(c, r * 0.90, _fill(color));
    final tick = _isLight ? UITheme.textDark : Colors.white;
    final p1 = c + Offset(-r * 0.42, r * 0.04);
    final p2 = c + Offset(-r * 0.10, r * 0.36);
    final p3 = c + Offset(r * 0.46, -r * 0.32);
    canvas.drawPath(
      Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy),
      _stroke(tick, math.max(2.0, sw * 1.15)),
    );
  }

  void _lock(Canvas canvas, Offset c, double r, double sw) {
    final shackleR = r * 0.38;
    final sc = c + Offset(0, -r * 0.34);
    final st = _stroke(color, sw);
    canvas.drawArc(Rect.fromCircle(center: sc, radius: shackleR), math.pi, math.pi,
        false, st);
    canvas.drawLine(sc + Offset(-shackleR, 0), c + Offset(-shackleR, -r * 0.04), st);
    canvas.drawLine(sc + Offset(shackleR, 0), c + Offset(shackleR, -r * 0.04), st);
    final body = Rect.fromLTWH(c.dx - r * 0.66, c.dy - r * 0.08, r * 1.32, r * 0.94);
    canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(r * 0.24)), _fill(color));
    final kh = Offset(c.dx, body.top + body.height * 0.42);
    canvas.drawCircle(kh, math.max(1.5, r * 0.14), _fill(_contrast));
    canvas.drawLine(kh, kh + Offset(0, r * 0.26),
        _stroke(_contrast, math.max(1.4, sw * 0.75)));
  }

  void _playTriangle(Canvas canvas, Offset c, double r) {
    final oc = c + Offset(r * 0.08, 0);
    final verts = [
      oc + Offset(-r * 0.62, -r * 0.78),
      oc + Offset(r * 0.80, 0),
      oc + Offset(-r * 0.62, r * 0.78),
    ];
    final path = Path();
    const blend = 0.18;
    for (int i = 0; i < 3; i++) {
      final prev = verts[(i + 2) % 3];
      final cur = verts[i];
      final next = verts[(i + 1) % 3];
      final start = Offset.lerp(cur, prev, blend)!;
      final end = Offset.lerp(cur, next, blend)!;
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(cur.dx, cur.dy, end.dx, end.dy);
    }
    path.close();
    canvas.drawPath(path, _fill(color));
  }

  void _stopSquare(Canvas canvas, Offset c, double r) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: r * 1.36, height: r * 1.36),
        Radius.circular(r * 0.24),
      ),
      _fill(color),
    );
  }

  void _chevronBack(Canvas canvas, Offset c, double r, double sw) {
    final path = Path()
      ..moveTo(c.dx + r * 0.22, c.dy - r * 0.66)
      ..lineTo(c.dx - r * 0.44, c.dy)
      ..lineTo(c.dx + r * 0.22, c.dy + r * 0.66);
    canvas.drawPath(path, _stroke(color, math.max(2.0, sw * 1.15)));
  }

  void _closeX(Canvas canvas, Offset c, double r, double sw) {
    final st = _stroke(color, math.max(2.0, sw * 1.1));
    final d = r * 0.56;
    canvas.drawLine(c + Offset(-d, -d), c + Offset(d, d), st);
    canvas.drawLine(c + Offset(d, -d), c + Offset(-d, d), st);
  }

  // --- Shared helpers -----------------------------------------------------

  Path _poly(List<Offset> pts) {
    final p = Path();
    if (pts.isEmpty) return p;
    p.moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    p.close();
    return p;
  }

  /// Closed path through midpoints with quadratic corners — softer storybook silhouettes.
  Path _smoothClosed(List<Offset> pts) {
    final p = Path();
    if (pts.length < 3) return _poly(pts);
    final n = pts.length;
    Offset mid(int i) => Offset.lerp(pts[i % n], pts[(i + 1) % n], 0.5)!;
    final start = mid(n - 1);
    p.moveTo(start.dx, start.dy);
    for (int i = 0; i < n; i++) {
      final m = mid(i);
      p.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
    }
    p.close();
    return p;
  }

  void _tiltedEllipse(Canvas canvas, Offset center, double rx, double ry,
      double angle, Color col) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        _fill(col));
    canvas.restore();
  }

  void _sparkleStar(Canvas canvas, Offset center, double rad, Color col) {
    final p = Path();
    for (int q = 0; q < 4; q++) {
      final a0 = q * math.pi * 0.5;
      final a1 = (q + 1) * math.pi * 0.5;
      final p0 = center + Offset(math.cos(a0), math.sin(a0)) * rad;
      final p1 = center + Offset(math.cos(a1), math.sin(a1)) * rad;
      final ctrl = center +
          Offset(math.cos((a0 + a1) * 0.5), math.sin((a0 + a1) * 0.5)) * (rad * 0.14);
      if (q == 0) p.moveTo(p0.dx, p0.dy);
      p.quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy);
    }
    p.close();
    canvas.drawPath(p, _fill(col));
  }

  @override
  bool shouldRepaint(covariant NavIconPainter old) =>
      old.iconName != iconName || old.color != color || old.filled != filled;
}
