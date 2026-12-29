import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Warm storybook confetti & starburst overlay for joyful learner feedback
/// (1:1 port of Godot `CelebrationParticles`).
///
/// Place it in a [Stack] over the content (it ignores pointer events). Trigger
/// a burst through a [GlobalKey<CelebrationParticlesState>] or a
/// [CelebrationController]. A [Ticker] runs ONLY while particles are alive and
/// is stopped the moment the last particle fades — zero frames at idle.
class CelebrationParticles extends StatefulWidget {
  const CelebrationParticles({super.key, this.controller, this.seed});

  final CelebrationController? controller;

  /// Optional deterministic RNG seed (tests / screenshots).
  final int? seed;

  static const List<Color> colors = [
    Color(0xFFC84B4B), // Kiki crimson
    Color(0xFFE3A845), // Honey gold
    Color(0xFF5A9367), // Meadow sage
    Color(0xFF4E89AE), // Koriko sky
    Color(0xFFD97E4A), // Terracotta
    Color(0xFFB85D7A), // Dusty rose
  ];

  @override
  State<CelebrationParticles> createState() => CelebrationParticlesState();
}

/// Lightweight controller so screens can call `burst()` without a GlobalKey.
class CelebrationController extends ChangeNotifier {
  Offset? _pendingOrigin;
  int _pendingCount = 38;
  bool _pending = false;

  /// Requests a burst at [origin] (local coordinates; defaults to the upper
  /// middle of the overlay) with [count] confetti pieces.
  void burst({Offset? origin, int count = 38}) {
    _pendingOrigin = origin;
    _pendingCount = count;
    _pending = true;
    notifyListeners();
  }
}

class _Particle {
  _Particle({
    required this.pos,
    required this.vel,
    required this.size,
    required this.color,
    required this.life,
    required this.rot,
    required this.vrot,
    required this.star,
  });

  Offset pos;
  Offset vel;
  final double size;
  final Color color;
  double life;
  double rot;
  final double vrot;
  final bool star;
}

class CelebrationParticlesState extends State<CelebrationParticles>
    with SingleTickerProviderStateMixin {
  final List<_Particle> _particles = [];
  late final Ticker _ticker;
  late math.Random _rng;
  Duration _last = Duration.zero;
  Size _size = Size.zero;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  /// Number of live particles (0 at idle).
  int get particleCount => _particles.length;

  /// Whether the ticker is running (false at idle).
  bool get isAnimating => _ticker.isActive;

  @override
  void initState() {
    super.initState();
    _rng = widget.seed != null ? math.Random(widget.seed) : math.Random();
    _ticker = createTicker(_tick);
    widget.controller?.addListener(_onController);
  }

  @override
  void didUpdateWidget(covariant CelebrationParticles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onController);
      widget.controller?.addListener(_onController);
    }
  }

  void _onController() {
    final c = widget.controller;
    if (c == null || !c._pending) return;
    c._pending = false;
    burst(origin: c._pendingOrigin, count: c._pendingCount);
  }

  /// Spawns a confetti + star burst. [origin] defaults to (50%, 35%) of the overlay.
  void burst({Offset? origin, int count = 38}) {
    final pos = origin ??
        Offset(
          (_size.width > 0 ? _size.width : 360) * 0.5,
          (_size.height > 0 ? _size.height : 640) * 0.35,
        );
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final speed = 120 + _rng.nextDouble() * 270;
      _particles.add(_Particle(
        pos: pos,
        vel: Offset(math.cos(angle) * speed, math.sin(angle) * speed - 150),
        size: 5 + _rng.nextDouble() * 6,
        color: CelebrationParticles.colors[_rng.nextInt(CelebrationParticles.colors.length)],
        life: 0.8 + _rng.nextDouble() * 0.8,
        rot: _rng.nextDouble() * math.pi * 2,
        vrot: -8 + _rng.nextDouble() * 16,
        star: _rng.nextDouble() < 0.22,
      ));
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
    _frame.value++;
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
        continue;
      }
      p.vel = Offset(p.vel.dx, p.vel.dy + 480 * dt);
      p.pos += p.vel * dt;
      p.rot += p.vrot * dt;
    }
    if (_particles.isEmpty) {
      _ticker.stop();
    }
    _frame.value++;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _size = Size(
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
            constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
          );
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_particles, _frame),
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, Listenable repaint) : super(repaint: repaint);

  final List<_Particle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;
    final paint = Paint()..isAntiAlias = true;
    for (final p in particles) {
      final alpha = (p.life / 0.5).clamp(0.0, 1.0);
      paint.color = p.color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(p.pos.dx, p.pos.dy);
      canvas.rotate(p.rot);
      if (p.star) {
        final r = p.size * 0.75;
        final path = Path();
        for (int i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final rad = i.isEven ? r : r * 0.45;
          final pt = Offset(math.cos(a) * rad, math.sin(a) * rad);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.7),
            const Radius.circular(1.2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => true;
}
