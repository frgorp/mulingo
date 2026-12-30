// Custom-painted interactive 3-valve Bb Trumpet.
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

import '../core/canvas_text.dart';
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

  static const List<String> _flatNoteNames = [
    'C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B',
  ];

  /// Formats a pitch with brass-friendly flats (`Bb`, `Eb`) instead of `A#`/`D#`.
  static String formatTrumpetNoteName(int midi) {
    final pc = MusicTheory.posMod(midi, 12);
    final octave = (midi / 12.0).floor() - 1;
    return '${_flatNoteNames[pc]}$octave';
  }

  /// Embouchure / harmonic-partial coaching caption for concert [midi].
  /// Pass [compact] on narrow phones (`< 420dp`) so the cue fits cleanly
  /// without mid-word ellipsis truncation.
  static String getTechniqueCue(int midi, {bool compact = false}) {
    final info = MusicTheory.trumpetValves(midi);
    final written = midi + 2;
    if (compact) {
      final partialShort = '${info['partial']}'.split(' (').first;
      if (written < 54 || written > 84) {
        return '${info['combo']} — Outside range (F#3–C6); try an octave ${written < 54 ? 'higher' : 'lower'}.';
      } else if (written < 60) {
        return '${info['combo']} · $partialShort — Relaxed low buzz: drop jaw, warm slow air.';
      } else if (written <= 67) {
        return '${info['combo']} · $partialShort — Warm core buzz: firm corners, steady air.';
      } else if (written <= 72) {
        return '${info['combo']} · $partialShort — Firm buzz: faster air, light touch.';
      } else if (written <= 76) {
        return '${info['combo']} · $partialShort — Bright high buzz: small aperture, fast air.';
      }
      return '${info['combo']} · $partialShort — Soaring air: firm corners, light touch.';
    }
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
    if (oldWidget.targetMidi != widget.targetMidi ||
        oldWidget.mode != widget.mode ||
        !listEquals(oldWidget.pressedValves, widget.pressedValves)) {
      _syncFromProps(force: oldWidget.targetMidi != widget.targetMidi || oldWidget.mode != widget.mode);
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
      final showCue = widget.showTechniqueCue && widget.showGuide && h >= 155;
      final narrowW = w < 420;
      final compactCue = h < 200 || narrowW;
      final cue = showCue ? TrumpetValveWidget.getTechniqueCue(widget.targetMidi, compact: narrowW) : '';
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
                  margin: EdgeInsets.fromLTRB(8, 0, 8, compactCue ? 5 : 8),
                  padding: EdgeInsets.symmetric(horizontal: compactCue ? 8 : 10, vertical: compactCue ? 4 : 6),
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
                    style: UITheme.bodyStyle(size: narrowW ? 11.0 : (compactCue ? 11.5 : 12.5), height: 1.2),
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
  _TrumpetGeo(this.narrow, this.compactV, this.vScale, this.padX, this.w, this.cy, this.valveXs, this.valveHits);
  final bool narrow;
  final bool compactV;
  final double vScale;
  final double padX;
  final double w;
  final double cy;
  final List<double> valveXs;
  final List<Rect> valveHits;

  static _TrumpetGeo compute(Size size) {
    final narrow = size.width < 560;
    final compactV = size.height < 145;
    final vScale = compactV ? ((size.height - 40.0) / 102.0).clamp(0.62, 1.0) : 1.0;
    final padX = narrow ? 20.0 : 34.0;
    final w = math.max(160.0, size.width - padX * 2);
    final headerBottom = compactV ? 25.0 : 36.0;
    final footerH = compactV ? 17.0 : 22.0;
    final cy = compactV
        ? headerBottom + (size.height - headerBottom - footerH) * 0.56
        : math.max(70.0, 36 + (size.height - 36 - 22) * 0.58);
    final centerX = padX + w * 0.45;
    final spacing = math.min(44.0, w * 0.13);
    final xs = [for (var i = 0; i < 3; i++) centerX + (i - 1) * spacing];
    final hits = [
      for (final x in xs) Rect.fromLTWH(x - spacing * 0.48, cy - 46 * vScale, spacing * 0.96, 74 * vScale),
    ];
    return _TrumpetGeo(narrow, compactV, vScale, padX, w, cy, xs, hits);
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
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final info = MusicTheory.trumpetValves(targetMidi);
    final targetV = (info['valves'] as List).cast<bool>();
    final concertName = TrumpetValveWidget.formatTrumpetNoteName(targetMidi);
    final writtenName = TrumpetValveWidget.formatTrumpetNoteName((targetMidi + 2).clamp(54, 84));
    final vs = geo.vScale;
    final pillTop = geo.compactV ? 4.0 : 8.0;
    final pillH = geo.compactV ? 19.0 : 22.0;

    // Header: Concert vs Written badges + valve combo pill.
    if (showGuide) {
      final pills = <(String, Color)>[
        ('Concert $concertName', UITheme.blue),
        ('Written $writtenName', UITheme.purple),
        (info['combo'] as String, UITheme.red),
      ];
      final fs = geo.compactV ? 11.0 : 12.0;
      final widths = [for (final p in pills) CanvasText.measure(p.$1, size: fs, display: true).width + 18];
      const gap = 6.0;
      var total = widths.fold<double>(0, (a, b) => a + b) + gap * 2;
      final scale = total > size.width - 16 ? (size.width - 16) / total : 1.0;
      total *= scale;
      var x = (size.width - total) / 2;
      for (var i = 0; i < pills.length; i++) {
        final r = Rect.fromLTWH(x, pillTop, widths[i] * scale, pillH);
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(pillH * 0.5)),
            Paint()..color = UITheme.tintSurface(pills[i].$2, 0.82));
        canvas.drawRRect(
            RRect.fromRectAndRadius(r, Radius.circular(pillH * 0.5)),
            Paint()
              ..color = pills[i].$2.withValues(alpha: 0.6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
        CanvasText.paintInRect(canvas, pills[i].$1, r.deflate(2),
            size: fs, color: UITheme.darken(pills[i].$2, 0.25), display: true);
        x += (widths[i] + gap) * scale;
      }
    } else {
      final hdr = hideTargetName
          ? 'Bb Trumpet  —  Press Valves 1 / 2 / 3 & Tap Bell to Blow!'
          : 'Sight-Reading Mode  |  Target: $concertName';
      CanvasText.paintInRect(canvas, hdr, Rect.fromLTWH(10, pillTop, size.width - 20, pillH),
          size: geo.compactV ? 12 : 13, color: UITheme.textDark, display: true);
    }

    final padX = geo.padX;
    final w = geo.w;
    final cy = geo.cy;
    final footerTop = size.height - (geo.compactV ? 17.0 : 22.0);

    // Mouthpiece.
    final mpX = padX + 12;
    canvas.drawRect(Rect.fromLTWH(mpX - 10, cy - 8 * vs, 10, 16 * vs), Paint()..color = const Color(0xFFDCE4EC));
    canvas.drawRect(Rect.fromLTWH(mpX, cy - 4 * vs, 22, 8 * vs), Paint()..color = const Color(0xFFC8D4E0));

    // Leadpipe.
    final tubeStart = mpX + 22;
    final bellStart = padX + w * 0.72;
    final pipe = Rect.fromLTWH(tubeStart, cy - 5 * vs, bellStart - tubeStart, 10 * vs);
    canvas.drawRect(pipe, Paint()..color = brass);
    canvas.drawRect(Rect.fromLTWH(tubeStart, cy - 3 * vs, bellStart - tubeStart, 3 * vs), Paint()..color = brassHi);
    _strokeRect(canvas, pipe, brassDark, 1.6);

    // Lower tuning-slide loop with rounded ends.
    final loopX1 = padX + w * 0.24;
    final loopX2 = padX + w * 0.66;
    final loopY = cy + 16 * vs;
    final loopH = 8 * vs;
    final loop = RRect.fromRectAndRadius(Rect.fromLTWH(loopX1, loopY, loopX2 - loopX1, loopH), Radius.circular(4 * vs));
    canvas.drawRRect(loop, Paint()..color = brass);
    canvas.drawRRect(
        loop,
        Paint()
          ..color = brassDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    for (final lx in [loopX1 + 2, loopX2 - 2]) {
      canvas.drawLine(Offset(lx, cy + 5 * vs), Offset(lx, loopY + 1),
          Paint()
            ..color = brass
            ..strokeWidth = 4);
    }

    // Flaring bell.
    final bellEnd = padX + w - 8;
    final maxBellH = math.min(cy - (pillTop + pillH + 3.0), footerTop - 3.0 - cy);
    final bellH = math.min(34.0 * vs, math.max(14.0, maxBellH));
    final bell = Path()
      ..moveTo(bellStart, cy - 6 * vs)
      ..quadraticBezierTo(bellStart + (bellEnd - bellStart) * 0.7, cy - 8 * vs, bellEnd, cy - bellH)
      ..lineTo(bellEnd, cy + bellH)
      ..quadraticBezierTo(bellStart + (bellEnd - bellStart) * 0.7, cy + 8 * vs, bellStart, cy + 6 * vs)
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
        final r = (14.0 + i * 10 + (1 - flash) * 14) * vs;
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
      final casing = Rect.fromLTWH(vx - 11, cy - 12 * vs, 22, 38 * vs);
      canvas.drawRect(casing, Paint()..color = brassHi);
      _strokeRect(canvas, casing, brassDark, 2);
      final capY = isDown ? cy - 18 * vs : cy - 32 * vs;
      canvas.drawLine(Offset(vx, capY + 4 * vs), Offset(vx, cy - 12 * vs),
          Paint()
            ..color = const Color(0xFFDCE4EC)
            ..strokeWidth = 5);
      final btn = isDown
          ? UITheme.red
          : ((interactive && isTargetDown) ? const Color(0xFFFFE6A8) : const Color(0xFFFFFDF7));
      final capH = math.max(10.0, 14.0 * vs);
      final cap = RRect.fromRectAndRadius(Rect.fromLTWH(vx - 15, capY - capH * 0.72, 30, capH), const Radius.circular(3));
      canvas.drawRRect(cap, Paint()..color = btn);
      canvas.drawRRect(
          cap,
          Paint()
            ..color = isDown ? UITheme.redShadow : brassDark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
      CanvasText.paintInRect(canvas, '${i + 1}', Rect.fromLTWH(vx - 10, cy - 2 * vs, 20, 18 * vs),
          size: geo.compactV ? 12 : 14, color: UITheme.textDark, display: true);
    }

    final foot = interactive
        ? 'Tap Valves 1 / 2 / 3 to press pistons!'
        : 'Red Cap = Press Valve Down   |   Tap Trumpet to hear $concertName!';
    CanvasText.paintInRect(canvas, foot, Rect.fromLTWH(10, footerTop, size.width - 20, geo.compactV ? 15 : 18),
        size: (geo.narrow || geo.compactV) ? 10.5 : 12, color: UITheme.textMuted, display: true);
    canvas.restore();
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
