import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/ui_theme.dart';

/// Interactive beat timeline + big learner-friendly tactile Drum/Clap Pad for
/// rhythm lessons (1:1 port of Godot `RhythmPadWidget`).
///
/// Flow: press START BEAT → 4 count-in clicks → tap the pad on every glowing
/// target circle. Each tap is judged `PERFECT` (≤ 0.15 beat), `GOOD`
/// (≤ 0.34 beat, still counts as a hit) or `EARLY` / `LATE`. When the pattern
/// ends [onPatternFinished] reports whether ≥ 70% of beats were hit.
///
/// Audio is decoupled: [onClick] fires on every metronome beat (accent on the
/// downbeat) and [onTap] on every pad hit so screens can route to the audio
/// engine. The [Ticker] only runs while a pattern plays or a flash fades —
/// zero frames at idle.
class RhythmPadWidget extends StatefulWidget {
  const RhythmPadWidget({
    super.key,
    this.bpm = 84,
    this.beats = const [0, 1, 2, 3],
    this.totalBeats = 4,
    this.countInBeats = 4,
    this.onTap,
    this.onClick,
    this.onPatternFinished,
    this.compact = false,
  });

  final double bpm;
  final List<double> beats;
  final double totalBeats;
  final int countInBeats;
  final VoidCallback? onTap;
  final void Function(bool accent)? onClick;
  final void Function(bool passed, int hits, int total)? onPatternFinished;
  final bool compact;

  static const double perfectWindow = 0.15;
  static const double goodWindow = 0.34;
  static const double judgeWindow = 0.75;

  /// Judges a signed timing error in beats (negative = early).
  static String judge(double errBeats) {
    final e = errBeats.abs();
    if (e <= perfectWindow) return 'PERFECT';
    if (e <= goodWindow) return 'GOOD';
    return errBeats < 0 ? 'EARLY' : 'LATE';
  }

  static Color judgeColor(String verdict) {
    switch (verdict) {
      case 'PERFECT':
        return UITheme.green;
      case 'GOOD':
        return UITheme.teal;
      case 'EARLY':
        return UITheme.blue;
      case 'LATE':
        return UITheme.orange;
    }
    return UITheme.textMuted;
  }

  @override
  State<RhythmPadWidget> createState() => RhythmPadWidgetState();
}

class RhythmPadWidgetState extends State<RhythmPadWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  List<double> _targets = const [];
  List<bool> _hitFlags = [];
  bool _running = false;
  double _elapsedBeats = -4;
  int _lastClickBeat = -99;
  String _status = 'Tap START, listen to 4 clicks, then tap the pad!';
  String _verdict = '';
  double _padFlash = 0;
  double _verdictFlash = 0;
  double _beatPulse = 0;
  int _hits = 0;

  bool get isRunning => _running;
  int get hits => _hits;
  String get statusText => _status;
  String get lastVerdict => _verdict;
  double get elapsedBeats => _elapsedBeats;
  bool get isAnimating => _ticker.isActive;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _resetPattern(initial: true);
  }

  @override
  void didUpdateWidget(covariant RhythmPadWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm ||
        oldWidget.totalBeats != widget.totalBeats ||
        !_listEq(oldWidget.beats, widget.beats)) {
      _resetPattern();
    }
  }

  static bool _listEq(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _resetPattern({bool initial = false}) {
    _targets = List<double>.from(widget.beats);
    _hitFlags = List<bool>.filled(_targets.length, false);
    _running = false;
    _elapsedBeats = -widget.countInBeats.toDouble();
    _lastClickBeat = -99;
    _hits = 0;
    if (!initial) {
      _status = 'Press START BEAT, hear the ${widget.countInBeats} count-in clicks, '
          'then tap on each glowing circle!';
    }
    _syncTicker();
  }

  /// Starts the count-in + pattern.
  void startPattern() {
    setState(() {
      _hitFlags = List<bool>.filled(_targets.length, false);
      _hits = 0;
      _running = true;
      _elapsedBeats = -widget.countInBeats.toDouble();
      _lastClickBeat = -99;
      _verdict = '';
      _status = 'Count-in: 1... 2... 3... 4...';
    });
    _syncTicker();
  }

  /// Registers a pad tap (same as touching the drum or pressing Space).
  void tap() {
    widget.onTap?.call();
    setState(() {
      _padFlash = 0.2;
      if (!_running) return;
      if (_elapsedBeats < -0.35) {
        _status = 'Wait for the count-in to finish!';
        return;
      }
      int best = -1;
      double bestErr = 999;
      double bestSigned = 0;
      for (int i = 0; i < _targets.length; i++) {
        if (_hitFlags[i]) continue;
        final signed = _elapsedBeats - _targets[i];
        if (signed.abs() < bestErr) {
          bestErr = signed.abs();
          bestSigned = signed;
          best = i;
        }
      }
      if (best != -1 && bestErr <= RhythmPadWidget.judgeWindow) {
        final v = RhythmPadWidget.judge(bestSigned);
        _verdict = v;
        _verdictFlash = 0.9;
        if (bestErr <= RhythmPadWidget.goodWindow) {
          _hitFlags[best] = true;
          _hits += 1;
          _status = v == 'PERFECT' ? 'PERFECT!' : 'NICE BEAT!';
        } else {
          _status = v == 'EARLY'
              ? 'A touch EARLY — wait for the glow!'
              : 'A touch LATE — tap right on the beat!';
        }
      } else {
        _verdict = '';
        _status = 'A little off the beat — keep going!';
      }
    });
    _syncTicker();
  }

  bool _needsTicker() => _running || _padFlash > 0 || _verdictFlash > 0 || _beatPulse > 0;

  void _syncTicker() {
    final need = _needsTicker();
    if (need && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!need && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _padFlash = math.max(0.0, _padFlash - dt);
    _verdictFlash = math.max(0.0, _verdictFlash - dt);
    _beatPulse = math.max(0.0, _beatPulse - dt * 3.2);

    if (_running) {
      _elapsedBeats += dt * widget.bpm / 60.0;
      final cur = _elapsedBeats.floor();
      if (cur > _lastClickBeat && cur < widget.totalBeats.toInt()) {
        _lastClickBeat = cur;
        final accent = ((cur % 4) + 4) % 4 == 0;
        widget.onClick?.call(accent);
        _beatPulse = 1.0;
        if (cur < 0) {
          _status = 'Count-in: ${cur + widget.countInBeats + 1}...';
        } else if (cur == 0) {
          _status = 'GO! Tap the glowing beats!';
        }
      }
      if (_elapsedBeats >= widget.totalBeats + 0.35) {
        _running = false;
        final total = _targets.length;
        final passed = _hits >= math.max(1, (total * 0.7).ceil());
        _status = 'You nailed $_hits / $total beats!';
        widget.onPatternFinished?.call(passed, _hits, total);
      }
    }
    if (mounted) setState(() {});
    if (!_needsTicker()) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 420.0;
      final narrow = w < 440 || widget.compact;
      final verdictCol = RhythmPadWidget.judgeColor(_verdict);
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): tap,
        },
        child: Focus(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: narrow ? 44 : 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _status,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: UITheme.displayStyle(size: narrow ? 15 : 16),
                      ),
                    ),
                    if (_verdict.isNotEmpty && _verdictFlash > 0) ...[
                      const SizedBox(width: 8),
                      Opacity(
                        opacity: _verdictFlash.clamp(0.0, 0.9) / 0.9,
                        child: StorybookPill(
                          text: _verdict,
                          backgroundColor: verdictCol,
                          fontSize: narrow ? 12 : 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: narrow ? 70 : 78,
                child: CustomPaint(
                  painter: _RhythmTimelinePainter(
                    targets: _targets,
                    hitFlags: _hitFlags,
                    totalBeats: widget.totalBeats,
                    running: _running,
                    elapsedBeats: _elapsedBeats,
                    beatPulse: _beatPulse,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    flex: 2,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 170),
                      child: StorybookButton(
                        label: 'START BEAT',
                        onPressed: _running ? null : startPattern,
                        fillColor: UITheme.blue,
                        shadowColor: UITheme.blueShadow,
                        fontSize: narrow ? 15 : 17,
                        height: narrow ? 52 : 56,
                        expand: true,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                    ),
                  ),
                  SizedBox(width: narrow ? 10 : 14),
                  Flexible(
                    flex: 3,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 230),
                      child: _DrumPad(
                        flash: _padFlash,
                        narrow: narrow,
                        onTapDown: tap,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _DrumPad extends StatelessWidget {
  const _DrumPad({required this.flash, required this.narrow, required this.onTapDown});

  final double flash;
  final bool narrow;
  final VoidCallback onTapDown;

  @override
  Widget build(BuildContext context) {
    final k = (flash / 0.2).clamp(0.0, 1.0);
    final fill = Color.lerp(UITheme.red, UITheme.lighten(UITheme.red, 0.22), k)!;
    final h = narrow ? 62.0 : 68.0;
    return Semantics(
      button: true,
      label: 'Tap drum',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => onTapDown(),
        child: Transform.translate(
          offset: Offset(0, 2.5 * k),
          child: Container(
            height: h,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(22),
              border: Border(
                top: const BorderSide(color: UITheme.redShadow, width: 1),
                left: const BorderSide(color: UITheme.redShadow, width: 1),
                right: const BorderSide(color: UITheme.redShadow, width: 1),
                bottom: BorderSide(color: UITheme.redShadow, width: 4.5 - 3 * k),
              ),
              boxShadow: [
                BoxShadow(
                  color: UITheme.yellow.withValues(alpha: 0.45 * k),
                  blurRadius: 18 * k,
                  spreadRadius: 2 * k,
                ),
                const BoxShadow(
                  color: UITheme.shadowWarm,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                narrow ? 'TAP DRUM!' : 'TAP DRUM! (Space)',
                maxLines: 1,
                style: UITheme.displayStyle(size: narrow ? 18 : 20, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RhythmTimelinePainter extends CustomPainter {
  _RhythmTimelinePainter({
    required this.targets,
    required this.hitFlags,
    required this.totalBeats,
    required this.running,
    required this.elapsedBeats,
    required this.beatPulse,
  });

  final List<double> targets;
  final List<bool> hitFlags;
  final double totalBeats;
  final bool running;
  final double elapsedBeats;
  final double beatPulse;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), const Radius.circular(14));
    canvas.drawRRect(rr, Paint()..color = UITheme.bgCard);
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = UITheme.borderSoft,
    );

    final pad = size.width < 360 ? 26.0 : 34.0;
    final lineY = size.height * 0.46;
    final usableW = math.max(60.0, size.width - pad * 2);
    final tb = math.max(1.0, totalBeats);

    canvas.drawLine(
      Offset(pad, lineY),
      Offset(pad + usableW, lineY),
      Paint()
        ..color = UITheme.progressTrack
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    final tickPaint = Paint()
      ..color = UITheme.borderSoft
      ..strokeWidth = 2;
    for (int b = 0; b < totalBeats.toInt(); b++) {
      final bx = pad + (b / tb) * usableW;
      canvas.drawLine(Offset(bx, lineY - 14), Offset(bx, lineY + 14), tickPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '${b + 1}',
          style: UITheme.bodyBoldStyle(size: 12, color: UITheme.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(bx - tp.width / 2, size.height - tp.height - 4));
    }

    final r = size.height < 74 ? 12.0 : 14.0;
    for (int i = 0; i < targets.length; i++) {
      final tx = pad + (targets[i] / tb) * usableW;
      final hit = i < hitFlags.length && hitFlags[i];
      final col = hit ? UITheme.green : UITheme.orange;
      final near = running && !hit && (elapsedBeats - targets[i]).abs() < 0.3;
      if (near) {
        final glow = 1.0 - (elapsedBeats - targets[i]).abs() / 0.3;
        canvas.drawCircle(Offset(tx, lineY), r + 5 + 4 * glow,
            Paint()..color = UITheme.yellow.withValues(alpha: 0.35 * glow + 0.1));
      }
      canvas.drawCircle(Offset(tx, lineY), r, Paint()..color = col);
      canvas.drawCircle(
        Offset(tx, lineY),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white,
      );
      if (hit) {
        final p = Path()
          ..moveTo(tx - r * 0.42, lineY + r * 0.02)
          ..lineTo(tx - r * 0.10, lineY + r * 0.34)
          ..lineTo(tx + r * 0.44, lineY - r * 0.30);
        canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white,
        );
      }
    }

    if (running && elapsedBeats >= 0) {
      final px = pad + (elapsedBeats / tb).clamp(0.0, 1.0) * usableW;
      canvas.drawLine(
        Offset(px, 8),
        Offset(px, size.height - 20),
        Paint()
          ..color = UITheme.blue
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(Offset(px, lineY), 6, Paint()..color = UITheme.blue);
    }

    // Count-in / metronome beat pulse ring in the top-right corner.
    if (beatPulse > 0) {
      final c = Offset(size.width - 16, 16);
      canvas.drawCircle(c, 5 + 5 * (1 - beatPulse),
          Paint()..color = (elapsedBeats < 0 ? UITheme.purple : UITheme.blue)
              .withValues(alpha: 0.55 * beatPulse));
    }
  }

  @override
  bool shouldRepaint(covariant _RhythmTimelinePainter old) => true;
}
