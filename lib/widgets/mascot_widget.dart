import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/ui_theme.dart';
import '../state/app_state.dart';

/// Warm Studio Ghibli-inspired musical companion (1:1 port of Godot `MascotWidget`).
///
/// Renders `assets/mascot/<companion>_<mood>.png` for the 6 original storybook
/// companions (Pip, Bramble, Sootie, Ember, Mochi, Koda). Supported moods:
/// `idle`, `happy` (→ idle art), `excited`, `singing`, `thinking`, `oops`
/// (→ thinking art).
///
/// True zero-idle battery behaviour: no [Ticker] runs while `mood == 'idle'`
/// (or `happy`/`thinking`) once a tap hop has settled. The ticker only runs for
/// the energetic `excited`/`singing`/`oops` moods and for the short hop after a
/// tap or companion swap.
///
/// Tapping cycles through [AppState.companionIds] and persists the choice via
/// [AppState.setCompanionId].
class MascotWidget extends StatefulWidget {
  const MascotWidget({
    super.key,
    this.companionId,
    this.mood = 'idle',
    this.size = 86,
    this.tappable = true,
    this.onCompanionChanged,
  });

  /// Explicit companion to show. When null, follows `AppState.instance.companionId`.
  final String? companionId;
  final String mood;
  final double size;
  final bool tappable;
  final VoidCallback? onCompanionChanged;

  static const List<String> moods = [
    'idle', 'happy', 'excited', 'singing', 'thinking', 'oops',
  ];

  /// Resolves the bundled art asset for a companion + mood with Godot's fallbacks.
  static String assetFor(String companion, String mood) {
    final ch = AppState.companionIds.contains(companion) ? companion : 'pip';
    String m;
    switch (mood) {
      case 'excited':
      case 'singing':
      case 'thinking':
      case 'idle':
        m = mood;
      case 'oops':
        m = 'thinking';
      default:
        m = 'idle';
    }
    return 'assets/mascot/${ch}_$m.png';
  }

  static bool isEnergeticMood(String mood) =>
      mood == 'excited' || mood == 'singing' || mood == 'oops';

  @override
  State<MascotWidget> createState() => MascotWidgetState();
}

class MascotWidgetState extends State<MascotWidget>
    with SingleTickerProviderStateMixin {
  late String _companion;
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _t = 0;
  double _bounce = 0;
  double _wiggle = 0;
  bool _listeningToAppState = false;

  /// Current companion id being displayed.
  String get companion => _companion;

  /// Whether the animation ticker is currently running (false at idle rest).
  bool get isAnimating => _ticker.isActive;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _companion = _resolveCompanion();
    if (widget.companionId == null) {
      AppState.instance.addListener(_onAppStateChanged);
      _listeningToAppState = true;
    }
    _applyMood(widget.mood, initial: true);
  }

  String _resolveCompanion() {
    final explicit = widget.companionId;
    if (explicit != null && AppState.companionIds.contains(explicit)) {
      return explicit;
    }
    final fromState = AppState.instance.companionId;
    return AppState.companionIds.contains(fromState) ? fromState : 'pip';
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final cid = AppState.instance.companionId;
    if (cid != _companion && AppState.companionIds.contains(cid)) {
      setState(() => _companion = cid);
    }
  }

  @override
  void didUpdateWidget(covariant MascotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.companionId != oldWidget.companionId) {
      if (widget.companionId == null && !_listeningToAppState) {
        AppState.instance.addListener(_onAppStateChanged);
        _listeningToAppState = true;
      } else if (widget.companionId != null && _listeningToAppState) {
        AppState.instance.removeListener(_onAppStateChanged);
        _listeningToAppState = false;
      }
      final next = _resolveCompanion();
      if (next != _companion) {
        _companion = next;
        _bounce = 1.0;
        _wiggle = 0.9;
      }
    }
    if (widget.mood != oldWidget.mood) {
      _applyMood(widget.mood);
    }
    _syncTicker();
  }

  void _applyMood(String mood, {bool initial = false}) {
    if (!initial) {
      _bounce = mood != 'idle' ? 1.0 : 0.0;
    }
    if (mood == 'excited') {
      _wiggle = 1.3;
    } else if (mood == 'oops') {
      _wiggle = 0.9;
    } else if (mood == 'idle') {
      _wiggle = 0.0;
    }
    _syncTicker();
  }

  bool _needsAnimation() =>
      _bounce > 0.001 || _wiggle > 0.001 || MascotWidget.isEnergeticMood(widget.mood);

  void _syncTicker() {
    final active = _needsAnimation();
    if (active && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (!active && _ticker.isActive) {
      _ticker.stop();
      _t = 0;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastElapsed = elapsed;
    _t += dt;
    if (_bounce > 0) _bounce = math.max(0.0, _bounce - dt * 2.8);
    if (_wiggle > 0) _wiggle = math.max(0.0, _wiggle - dt * 1.4);
    if (!_needsAnimation()) {
      _t = 0;
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  /// Advances to the next companion (same as tapping the mascot).
  void cycleCompanion() {
    final ids = AppState.companionIds;
    final idx = ids.indexOf(_companion);
    final next = ids[(idx + 1) % ids.length];
    setState(() {
      _companion = next;
      _bounce = 1.0;
      _wiggle = 1.1;
    });
    AppState.instance.setCompanionId(next);
    _syncTicker();
    widget.onCompanionChanged?.call();
  }

  @override
  void dispose() {
    if (_listeningToAppState) {
      AppState.instance.removeListener(_onAppStateChanged);
    }
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final mood = widget.mood;
    final excited = mood == 'excited';
    final spd = excited ? 9.5 : (mood == 'singing' ? 5.0 : 3.0);
    final hop = (math.sin(_t * spd)).abs() * (excited ? s * 0.065 : s * 0.020) *
            (_ticker.isActive ? 1.0 : 0.0) +
        math.sin(_bounce * math.pi) * (s * 0.085);
    double rot = math.sin(_t * (excited ? 8.5 : 3.0)) *
        ((excited || _wiggle > 0.05) ? 0.10 : (mood == 'singing' ? 0.05 : 0.022));
    if (mood == 'oops') {
      rot = math.sin(_t * 18.0) * 0.08 * math.max(0.25, _wiggle);
    }
    if (!_ticker.isActive) rot = 0;
    final stretch = 1.0 +
        math.sin(_bounce * math.pi) * 0.08 +
        (excited ? math.sin(_t * spd * 2.0) * 0.025 : 0.0);
    final squash = 1.0 / stretch;
    final shadowK = (1.0 - hop / math.max(1.0, s * 0.3)).clamp(0.68, 1.0);
    final drawSide = s * 0.94;

    final art = Image.asset(
      MascotWidget.assetFor(_companion, mood),
      width: drawSide,
      height: drawSide,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stack) => Container(
        width: drawSide * 0.68,
        height: drawSide * 0.68,
        decoration: const BoxDecoration(
          color: UITheme.green,
          shape: BoxShape.circle,
        ),
      ),
    );

    Widget body = SizedBox(
      width: s,
      height: s,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _MascotShadowPainter(shadowK)),
          ),
          Positioned(
            left: (s - drawSide) / 2,
            top: s * 0.52 - drawSide / 2 - hop,
            width: drawSide,
            height: drawSide,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..rotateZ(rot)
                ..scale(squash, stretch, 1.0),
              child: art,
            ),
          ),
        ],
      ),
    );

    if (widget.tappable) {
      body = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: cycleCompanion,
          child: body,
        ),
      );
    }

    final semantic = Semantics(
      button: widget.tappable,
      label: 'Companion $_companion',
      child: body,
    );
    if (!widget.tappable) return semantic;
    return Tooltip(
      message: 'Tap to swap between Pip, Bramble, Sootie, Ember, Mochi & Koda!',
      excludeFromSemantics: true,
      child: semantic,
    );
  }
}

class _MascotShadowPainter extends CustomPainter {
  _MascotShadowPainter(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.92),
        width: s * 0.56 * k,
        height: s * 0.104 * k,
      ),
      Paint()..color = const Color(0x213D2E24),
    );
  }

  @override
  bool shouldRepaint(covariant _MascotShadowPainter old) => old.k != k;
}
