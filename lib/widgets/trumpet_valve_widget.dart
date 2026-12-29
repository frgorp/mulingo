// Custom-painted interactive 3-valve Bb Trumpet (port of
// `scripts/widgets/trumpet_valve_widget.gd`).
//
// Warm brass leadpipe + tuning-slide loop, silver mouthpiece, flaring golden
// bell, and three tappable `1 - 2 - 3` piston valves with pressed state. A
// Concert vs Written note badge + valve-combo pill header and an
// embouchure/partial coaching caption ([TrumpetValveWidget.getTechniqueCue]).
// Modes: `diagram` (shows the target combo; tap anywhere to audition) and
// `interactive` (tap valves to press pistons; tap elsewhere to blow).
// Zero idle cost: the Ticker only runs while the blow glow fades.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

class TrumpetValveWidget extends StatefulWidget {
  const TrumpetValveWidget({
    super.key,
    this.targetMidi = 65,
    this.mode = 'diagram',
    this.showGuide = true,
    this.hideTargetName = false,
    this.pressedValves,
    this.showTechniqueCue = true,
    this.autoPlayAudio = true,
    this.onValvesChanged,
    this.onNoteBlown,
    this.height,
  });

  /// Concert pitch target (Concert F4 = Written G4 = open).
  final int targetMidi;

  /// `diagram` or `interactive`.
  final String mode;
  final bool showGuide;
  final bool hideTargetName;

  /// Optional controlled valve state (interactive mode).
  final List<bool>? pressedValves;
  final bool showTechniqueCue;
  final bool autoPlayAudio;
  final ValueChanged<List<bool>>? onValvesChanged;
  final void Function(int midi, List<bool> valves)? onNoteBlown;
  final double? height;

  static const String modeDiagram = 'diagram';
  static const String modeInteractive = 'interactive';

  /// Embouchure / harmonic-partial coaching caption for concert [midi].
  static String getTechniqueCue(int midi) {
    final info = MusicTheory.trumpetValves(midi);
    final written = midi + 2;
    final String cue;
    if (written < 54 || written > 84) {
      cue = 'Outside the beginner range (written F#3–C6) — try it an octave ${written < 54 ? 'higher' : 'lower'}.';
    } else if (written < 60) {
      cue = 'Relaxed low buzz: drop the jaw, keep the aperture open and use slow, warm air.';
    } else if (written < 67) {
      cue = 'Warm core buzz: corners firm, lips centred in the mouthpiece, steady breath from the belly.';
    } else if (written < 72) {
      cue = 'Firm mid-high buzz: firm the corners a little more and speed up the air — no extra pressure.';
    } else if (written < 76) {
      cue = 'Bright high buzz: smaller aperture, tongue arched like "ee", fast supported air.';
    } else {
      cue = 'Soaring partial: very fast air, firm corners and a light mouthpiece touch — rest often!';
    }
    return '${info['combo']} · ${info['partial']} — $cue';
  }

  @override
  State<TrumpetValveWidget> createState() => TrumpetValveWidgetState();
}

class TrumpetValveWidgetState extends State<TrumpetValveWidget> with SingleTickerProviderStateMixin {
  List<bool> _pressed = [false, false, false];
  double _flash = 0.0;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  List<Rect> _valveRects = const [];

  bool get _interactive => widget.mode == TrumpetValveWidget.modeInteractive;

  /// Current piston state (1, 2, 3).
  List<bool> get pressedValves => List<bool>.unmodifiable(_pressed);

  List<bool> get _targetValves => (MusicTheory.trumpetValves(widget.targetMidi)['valves'] as List).cast<bool>();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _syncFromProps(force: true);
  }

  @override
  void didUpdateWidget(covariant TrumpetValveWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.targetMidi != widget.targetMidi ||
        old.mode != widget.mode ||
        !listEquals(old.pressedValves, widget.pressedValves)) {
      _syncFromProps(force: old.targetMidi != widget.targetMidi || old.mode != widget.mode);
    }
  }

  void _syncFromProps({bool force = false}) {
    if (widget.pressedValves != null) {
      _pressed = List<bool>.generate(3, (i) => i < widget.pressedValves!.length && widget.pressedValves![i]);
    } else if (!_interactive) {
      _pressed = List<bool>.of(_targetValves);
    } else if (force) {
      _pressed = [false, false, false];
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastTick = elapsed;
    _flash = math.max(0.0, _flash - dt * 3.0);
    setState(() {});
    if (_flash <= 0) _ticker.stop();
  }

  bool matchesTarget() => listEquals(_pressed, _targetValves);

  void clearValves() {
    setState(() => _pressed = [false, false, false]);
    widget.onValvesChanged?.call(List<bool>.of(_pressed));
  }

  void toggleValve(int i) {
    if (i < 0 || i > 2) return;
    setState(() => _pressed[i] = !_pressed[i]);
    AudioEngine.instance.playSfx('tap');
    widget.onValvesChanged?.call(List<bool>.of(_pressed));
  }

  void blowCurrent() {
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(widget.targetMidi, duration: 0.95, timbre: 'trumpet', volume: 0.9);
    }
    widget.onNoteBlown?.call(widget.targetMidi, List<bool>.of(_pressed));
    _flash = 1.0;
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
    setState(() {});
  }

  void _onTapUp(TapUpDetails d) {
    if (_interactive) {
      for (var i = 0; i < _valveRects.length; i++) {
        if (_valveRects[i].contains(d.localPosition)) {
          toggleValve(i);
          return;
        }
      }
    }
    blowCurrent();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.hasBoundedWidth ? c.maxWidth : 420.0;
      double h;
      if (widget.height != null) {
        h = widget.height!;
      } else if (c.hasTightHeight) {
        h = c.maxHeight;
      } else {
        h = widget.showTechniqueCue ? 240.0 : 186.0;
      }
      h = c.constrainHeight(h);
      final showCue = widget.showTechniqueCue && widget.showGuide && h >= 210;
      final cue = showCue ? TrumpetValveWidget.getTechniqueCue(widget.targetMidi) : '';
      return SizedBox(
        width: c.constrainWidth(w),
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: UITheme.bgCard,
            border: Border.all(color: _flash > 0.1 ? UITheme.yellow : UITheme.borderSoft, width: _flash > 0.1 ? 2.5 : 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(builder: (context, cc) {
                  final size = Size(cc.maxWidth, cc.maxHeight);
                  final geo = _TrumpetGeo.compute(size);
                  _valveRects = geo.valveHits;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: _onTapUp,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: CustomPaint(
                        size: size,
                        painter: _TrumpetPainter(
                          geo: geo,
                          targetMidi: widget.targetMidi,
                          interactive: _interactive,
                          showGuide: widget.showGuide,
                          hideTargetName: widget.hideTargetName,
                          pressed: List<bool>.of(_pressed),
                          flash: _flash,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              if (showCue)
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: UITheme.goldTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: UITheme.yellow.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    cue,
                    key: const ValueKey('trumpet_technique_cue'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: UITheme.bodyStyle(size: 12.5, height: 1.25),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _TrumpetGeo {
  _TrumpetGeo(this.narrow, this.padX, this.w, this.cy, this.valveXs, this.valveHits);
  final bool narrow;
  final double padX;
  final double w;
  final double cy;
  final List<double> valveXs;
  final List<Rect> valveHits;

  static _TrumpetGeo compute(Size size) {
    final narrow = size.width < 560;
    final padX = narrow ? 20.0 : 34.0;
    final w = math.max(160.0, size.width - padX * 2);
    final cy = math.max(70.0, 36 + (size.height - 36 - 22) * 0.58);
    final centerX = padX + w * 0.45;
    final spacing = math.min(44.0, w * 0.13);
    final xs = [for (var i = 0; i < 3; i++) centerX + (i - 1) * spacing];
    final hits = [for (final x in xs) Rect.fromLTWH(x - spacing * 0.48, cy - 46, spacing * 0.96, 74)];
    return _TrumpetGeo(narrow, padX, w, cy, xs, hits);
  }
}

class _TrumpetPainter extends CustomPainter {
  _TrumpetPainter({
    required this.geo,
    required this.targetMidi,
    required this.interactive,
    required this.showGuide,
    required this.hideTargetName,
    required this.pressed,
    required this.flash,
  });

  final _TrumpetGeo geo;
  final int targetMidi;
  final bool interactive;
  final bool showGuide;
  final bool hideTargetName;
  final List<bool> pressed;
  final double flash;

  static const Color brass = Color(0xFFE2AE42);
  static const Color brassHi = Color(0xFFF9DE8B);
  static const Color brassDark = Color(0xFF9A6B16);

  @override
  void paint(Canvas canvas, Size size) {
    final info = MusicTheory.trumpetValves(targetMidi);
    final targetV = (info['valves'] as List).cast<bool>();

    // Header: Concert vs Written badges + valve combo pill.
    if (showGuide) {
      final pills = <(String, Color)>[
        ('Concert ${info['concert_name']}', UITheme.blue),
        ('Written ${info['written_name']}', UITheme.purple),
        (info['combo'] as String, UITheme.red),
      ];
      const fs = 12.0;
      final widths = [for (final p in pills) _measure(p.$1, fs) + 18];
      final gap = 6.0;
      var total = widths.fold<double>(0, (a, b) => a + b) + gap * 2;
      final scale = total > size.width - 16 ? (size.width - 16) / total : 1.0;
      total *= scale;
      var x = (size.width - total) / 2;
      for (var i = 0; i < pills.length; i++) {
        final r = Rect.fromLTWH(x, 8, widths[i] * scale, 22);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(11)),
            Paint()..color = UITheme.tintSurface(pills[i].$2, 0.82));
        canvas.drawRRect(
            RRect.fromRectAndRadius(r, const Radius.circular(11)),
            Paint()
              ..color = pills[i].$2.withValues(alpha: 0.6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
        _text(canvas, pills[i].$1, r.deflate(3), fs, UITheme.darken(pills[i].$2, 0.25));
        x += (widths[i] + gap) * scale;
      }
    } else {
      final hdr = hideTargetName
          ? 'Bb Trumpet  —  Press Valves 1 / 2 / 3 & Tap Bell to Blow!'
          : 'Sight-Reading Mode  |  Target: ${info['concert_name']}';
      _text(canvas, hdr, Rect.fromLTWH(10, 8, size.width - 20, 22), 13, UITheme.textDark);
    }

    final padX = geo.padX;
    final w = geo.w;
    final cy = geo.cy;

    // Mouthpiece.
    final mpX = padX + 12;
    canvas.drawRect(Rect.fromLTWH(mpX - 10, cy - 8, 10, 16), Paint()..color = const Color(0xFFDCE4EC));
    canvas.drawRect(Rect.fromLTWH(mpX, cy - 4, 22, 8), Paint()..color = const Color(0xFFC8D4E0));

    // Leadpipe.
    final tubeStart = mpX + 22;
    final bellStart = padX + w * 0.72;
    final pipe = Rect.fromLTWH(tubeStart, cy - 5, bellStart - tubeStart, 10);
    canvas.drawRect(pipe, Paint()..color = brass);
    canvas.drawRect(Rect.fromLTWH(tubeStart, cy - 3, bellStart - tubeStart, 3), Paint()..color = brassHi);
    _strokeRect(canvas, pipe, brassDark, 1.6);

    // Lower tuning-slide loop with rounded ends.
    final loopX1 = padX + w * 0.24;
    final loopX2 = padX + w * 0.66;
    final loop = RRect.fromRectAndRadius(Rect.fromLTWH(loopX1, cy + 16, loopX2 - loopX1, 8), const Radius.circular(4));
    canvas.drawRRect(loop, Paint()..color = brass);
    canvas.drawRRect(
        loop,
        Paint()
          ..color = brassDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    for (final lx in [loopX1 + 2, loopX2 - 2]) {
      canvas.drawLine(Offset(lx, cy + 5), Offset(lx, cy + 17),
          Paint()
            ..color = brass
            ..strokeWidth = 4);
    }

    // Flaring bell.
    final bellEnd = padX + w - 8;
    final bellH = math.min(34.0, (cy - 36).clamp(18.0, 34.0));
    final bell = Path()
      ..moveTo(bellStart, cy - 6)
      ..quadraticBezierTo(bellStart + (bellEnd - bellStart) * 0.7, cy - 8, bellEnd, cy - bellH)
      ..lineTo(bellEnd, cy + bellH)
      ..quadraticBezierTo(bellStart + (bellEnd - bellStart) * 0.7, cy + 8, bellStart, cy + 6)
      ..close();
    canvas.drawPath(
        bell,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [brassHi, brass, Color(0xFFC8922E)],
          ).createShader(Rect.fromLTRB(bellStart, cy - bellH, bellEnd, cy + bellH)));
    canvas.drawPath(
        bell,
        Paint()
          ..color = brassDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawLine(Offset(bellEnd, cy - bellH), Offset(bellEnd, cy + bellH),
        Paint()
          ..color = const Color(0xFF7D500B)
          ..strokeWidth = 4);

    if (flash > 0.05) {
      for (var i = 0; i < 2; i++) {
        final r = 14.0 + i * 10 + (1 - flash) * 14;
        canvas.drawArc(Rect.fromCircle(center: Offset(bellEnd + 4, cy), radius: r), -0.8, 1.6, false,
            Paint()
              ..color = UITheme.yellow.withValues(alpha: flash)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3);
      }
    }

    // 3 piston valves.
    for (var i = 0; i < 3; i++) {
      final vx = geo.valveXs[i];
      final isDown = (showGuide || interactive) ? pressed[i] : false;
      final isTargetDown = targetV[i] && showGuide;
      final casing = Rect.fromLTWH(vx - 11, cy - 12, 22, 38);
      canvas.drawRect(casing, Paint()..color = brassHi);
      _strokeRect(canvas, casing, brassDark, 2);
      final capY = isDown ? cy - 18 : cy - 32;
      canvas.drawLine(Offset(vx, capY + 4), Offset(vx, cy - 12),
          Paint()
            ..color = const Color(0xFFDCE4EC)
            ..strokeWidth = 5);
      final btn = isDown
          ? UITheme.red
          : ((interactive && isTargetDown) ? const Color(0xFFFFE6A8) : const Color(0xFFFFFDF7));
      final cap = RRect.fromRectAndRadius(Rect.fromLTWH(vx - 15, capY - 10, 30, 14), const Radius.circular(3));
      canvas.drawRRect(cap, Paint()..color = btn);
      canvas.drawRRect(
          cap,
          Paint()
            ..color = isDown ? UITheme.redShadow : brassDark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
      _text(canvas, '${i + 1}', Rect.fromLTWH(vx - 10, cy - 2, 20, 18), 14, UITheme.textDark);
    }

    final foot = interactive
        ? 'Tap Valves 1 / 2 / 3 to press pistons!'
        : 'Red Cap = Press Valve Down   |   Tap Trumpet to hear ${info['concert_name']}!';
    _text(canvas, foot, Rect.fromLTWH(10, size.height - 22, size.width - 20, 18), geo.narrow ? 11 : 12,
        UITheme.textMuted);
  }

  void _strokeRect(Canvas canvas, Rect r, Color c, double w) => canvas.drawRect(
      r,
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeWidth = w);

  @override
  bool shouldRepaint(covariant _TrumpetPainter o) => true;
}

TextPainter _tp(String s, double size, Color color, double maxW) => TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: UITheme.fontDisplay,
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
          height: 1.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(1.0, maxW));

double _measure(String s, double size) => _tp(s, size, Colors.black, double.infinity).width;

void _text(Canvas canvas, String s, Rect box, double size, Color color) {
  final tp = _tp(s, size, color, box.width);
  tp.paint(canvas, Offset(box.left + (box.width - tp.width) / 2, box.top + (box.height - tp.height) / 2));
}
