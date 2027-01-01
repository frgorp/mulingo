import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

/// Interactive storybook **Otamatone** touch-ribbon widget!
///
/// Features:
/// - **Expressive Otamatone Head (left):** Tap/squeeze the rosy cheeks to toggle
///   wide-open **"WAH!"** mouth resonance (`otamatone_wah` timbre) with an
///   animated silicon mouth that opens while playing or sliding.
/// - **Continuous Glissando Stem Ribbon (right):** Tap or drag smoothly across
///   the stem to slide note-to-note (`LOW ◀ ── ▶ HIGH`), with optional note
///   markers (`showNoteGuides`), golden target ring (`targetMidi`), and live
///   microphone pitch dot (`liveMidiFloat`) for real acoustic Otamatones.
/// - **Back Octave Switch (`Low · Mid · High`):** Just like a real Otamatone!
///
/// Zero idle ticker frames — repaints only on pointer events or prop changes.
class OtamatoneWidget extends StatefulWidget {
  const OtamatoneWidget({
    super.key,
    this.minMidi = 60,
    this.maxMidi = 79,
    this.targetMidi = -1,
    this.liveMidiFloat = -1.0,
    this.liveDetected = false,
    this.showNoteGuides = true,
    this.sightReadMode = false,
    this.autoPlayAudio = true,
    this.showOctaveSwitch = true,
    this.onNoteTapped,
    this.height = 160.0,
  });

  final int minMidi;
  final int maxMidi;
  final int targetMidi;
  final double liveMidiFloat;
  final bool liveDetected;
  final bool showNoteGuides;
  final bool sightReadMode;
  final bool autoPlayAudio;
  final bool showOctaveSwitch;
  final ValueChanged<int>? onNoteTapped;
  final double height;

  /// Canonical coral-strawberry accent shared by the Otamatone badge & widget.
  static const Color coral = Color(0xFFE06D7A);
  static const Color coralShadow = Color(0xFFB34754);
  static const Color creamBody = Color(0xFFFFF8EE);

  @override
  State<OtamatoneWidget> createState() => OtamatoneWidgetState();
}

class OtamatoneWidgetState extends State<OtamatoneWidget> {
  static const List<(int, String)> _octModes = [
    (-12, 'Low'),
    (0, 'Mid'),
    (12, 'High'),
  ];

  bool _wahOpen = false;
  int _octaveShift = 0; // -12 (Low), 0 (Mid), +12 (High)
  int _pressedMidi = -1;
  double _pressedFloat = -1.0;
  int _activePointer = -1;

  bool get wahOpen => _wahOpen;
  int get octaveShift => _octaveShift;
  int get pressedMidi => _pressedMidi;
  String get activeTimbre => _wahOpen ? 'otamatone_wah' : 'otamatone';

  int get effectiveMinMidi => (widget.minMidi + _octaveShift).clamp(36, 84);
  int get effectiveMaxMidi {
    final lo = effectiveMinMidi;
    final span = math.max(12, widget.maxMidi - widget.minMidi);
    return (lo + span).clamp(lo + 12, 96);
  }

  void toggleWah() {
    setState(() => _wahOpen = !_wahOpen);
    if (widget.autoPlayAudio) {
      final preview = _pressedMidi >= 0
          ? _pressedMidi
          : (widget.targetMidi >= 0 ? widget.targetMidi : effectiveMinMidi + 7);
      AudioEngine.instance.playNote(
        preview,
        duration: 0.35,
        timbre: activeTimbre,
        volume: 0.80,
      );
    }
  }

  void setOctaveShift(int shift) {
    final clean = shift < 0 ? -12 : (shift > 0 ? 12 : 0);
    if (_octaveShift == clean) return;
    setState(() {
      _octaveShift = clean;
      _pressedMidi = -1;
      _pressedFloat = -1.0;
    });
    AudioEngine.instance.playSfx('tap');
  }

  Rect _ribbonRectFor(Size size) {
    final headW = (size.width * 0.24).clamp(64.0, 96.0);
    final left = headW + 15.0;
    final right = math.max(left + 80.0, size.width - 16.0);
    final top = size.height * 0.24;
    final bottom = size.height * 0.78;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Rect _headRectFor(Size size) {
    final headW = (size.width * 0.24).clamp(64.0, 96.0);
    return Rect.fromLTWH(6.0, 4.0, headW, size.height - 8.0);
  }

  double _xToMidiFloat(double x, Rect ribbon) {
    final lo = effectiveMinMidi.toDouble();
    final hi = effectiveMaxMidi.toDouble();
    final t = ((x - ribbon.left) / math.max(1.0, ribbon.width)).clamp(0.0, 1.0);
    return lo + t * (hi - lo);
  }

  void _triggerRibbonAt(Offset local, Size size, {required bool isMove}) {
    final ribbon = _ribbonRectFor(size);
    final mf = _xToMidiFloat(local.dx, ribbon);
    final midi = mf.round().clamp(effectiveMinMidi, effectiveMaxMidi);
    final changedNote = midi != _pressedMidi;
    setState(() {
      _pressedFloat = mf;
      _pressedMidi = midi;
    });
    if (changedNote) {
      if (widget.autoPlayAudio) {
        AudioEngine.instance.playNote(
          midi,
          duration: isMove ? 0.34 : 0.65,
          timbre: activeTimbre,
          volume: 0.84,
        );
      }
      widget.onNoteTapped?.call(midi);
    }
  }

  void _onPointerDown(PointerDownEvent e, Size size) {
    final head = _headRectFor(size);
    if (head.contains(e.localPosition)) {
      toggleWah();
      return;
    }
    _activePointer = e.pointer;
    _triggerRibbonAt(e.localPosition, size, isMove: false);
  }

  void _onPointerMove(PointerMoveEvent e, Size size) {
    if (e.pointer != _activePointer) return;
    _triggerRibbonAt(e.localPosition, size, isMove: true);
  }

  void _onPointerEnd(int pointer) {
    if (pointer != _activePointer) return;
    _activePointer = -1;
    if (_pressedMidi >= 0) {
      setState(() {
        _pressedMidi = -1;
        _pressedFloat = -1.0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final showNote = _pressedMidi >= 0
        ? '${MusicTheory.midiToFullName(_pressedMidi)} (${MusicTheory.midiToSolfege(_pressedMidi)})'
        : (!widget.sightReadMode && widget.targetMidi >= 0
            ? 'Target: ${MusicTheory.midiToFullName(widget.targetMidi)}'
            : 'Slide ribbon or squeeze face!');

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: UITheme.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: UITheme.borderSoft, width: 1.3),
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: LayoutBuilder(
        builder: (context, outer) {
          final compactBar = outer.maxWidth < 360.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkWell(
                    key: const Key('otamatone_wah_toggle'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: toggleWah,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: compactBar ? 7 : 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: _wahOpen ? OtamatoneWidget.coral : const Color(0xFFFBE9EB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _wahOpen ? OtamatoneWidget.coralShadow : OtamatoneWidget.coral.withValues(alpha: 0.45),
                          width: 1.0,
                        ),
                      ),
                      child: Text(
                        _wahOpen
                            ? (compactBar ? 'WAH!' : 'WAH! Open')
                            : (compactBar ? 'Wah' : 'Squeeze: Wah'),
                        style: UITheme.displayStyle(
                          size: 11.5,
                          color: _wahOpen ? Colors.white : OtamatoneWidget.coralShadow,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: compactBar ? 6 : 8),
                  Expanded(
                    child: Text(
                      showNote,
                      key: const Key('otamatone_status_lbl'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UITheme.bodyBoldStyle(size: 12, color: UITheme.textDark),
                    ),
                  ),
                  if (widget.showOctaveSwitch) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: UITheme.bgSubtle,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: UITheme.borderHairline, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final opt in _octModes)
                            Tooltip(
                              message: '${opt.$2} Octave',
                              child: GestureDetector(
                                key: Key('otamatone_oct_${opt.$2.toLowerCase()}'),
                                onTap: () => setOctaveShift(opt.$1),
                                child: Container(
                                  padding: EdgeInsets.symmetric(horizontal: compactBar ? 6 : 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _octaveShift == opt.$1 ? OtamatoneWidget.coral : Colors.transparent,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    compactBar ? opt.$2[0] : opt.$2,
                                    style: UITheme.bodyBoldStyle(
                                      size: 10.5,
                                      color: _octaveShift == opt.$1 ? Colors.white : UITheme.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0,
                      constraints.maxHeight.isFinite ? constraints.maxHeight : 104.0,
                    );
                    return Listener(
                      key: const Key('otamatone_ribbon'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _onPointerDown(e, size),
                      onPointerMove: (e) => _onPointerMove(e, size),
                      onPointerUp: (e) => _onPointerEnd(e.pointer),
                      onPointerCancel: (e) => _onPointerEnd(e.pointer),
                      child: CustomPaint(
                        size: size,
                        painter: _OtamatonePainter(
                          minMidi: effectiveMinMidi,
                          maxMidi: effectiveMaxMidi,
                          targetMidi: widget.sightReadMode ? -1 : widget.targetMidi,
                          pressedMidi: _pressedMidi,
                          pressedFloat: _pressedFloat,
                          liveMidiFloat: widget.liveMidiFloat,
                          liveDetected: widget.liveDetected,
                          wahOpen: _wahOpen,
                          showNoteGuides: widget.showNoteGuides && !widget.sightReadMode,
                          ribbonRect: _ribbonRectFor(size),
                          headRect: _headRectFor(size),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OtamatonePainter extends CustomPainter {
  _OtamatonePainter({
    required this.minMidi,
    required this.maxMidi,
    required this.targetMidi,
    required this.pressedMidi,
    required this.pressedFloat,
    required this.liveMidiFloat,
    required this.liveDetected,
    required this.wahOpen,
    required this.showNoteGuides,
    required this.ribbonRect,
    required this.headRect,
  });

  final int minMidi;
  final int maxMidi;
  final int targetMidi;
  final int pressedMidi;
  final double pressedFloat;
  final double liveMidiFloat;
  final bool liveDetected;
  final bool wahOpen;
  final bool showNoteGuides;
  final Rect ribbonRect;
  final Rect headRect;

  double _midiToX(double m) {
    final span = math.max(1, maxMidi - minMidi).toDouble();
    final t = ((m - minMidi) / span).clamp(0.0, 1.0);
    return ribbonRect.left + t * ribbonRect.width;
  }

  void _paintCentered(
    Canvas canvas,
    String text,
    Offset center, {
    required double size,
    required Color color,
    FontWeight weight = FontWeight.w700,
  }) {
    final sz = CanvasText.measure(text, size: size, weight: weight);
    CanvasText.paint(
      canvas,
      text,
      Offset(center.dx - sz.width * 0.5, center.dy - sz.height * 0.5),
      size: size,
      color: color,
      weight: weight,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stemCy = ribbonRect.center.dy;
    final stemH = (ribbonRect.height * 0.70).clamp(24.0, 44.0);
    final stemRect = Rect.fromCenter(
      center: Offset(ribbonRect.center.dx, stemCy),
      width: ribbonRect.width + 14.0,
      height: stemH,
    );

    // 1. Classic eighth-note flag curl at the tail (right tip of stem)
    final tailX = stemRect.right - 2.0;
    final flagPath = Path()
      ..moveTo(tailX - 4, stemRect.top + 3)
      ..quadraticBezierTo(tailX + 10, stemRect.top - 12, tailX + 2, stemRect.top - 22)
      ..quadraticBezierTo(tailX + 14, stemRect.top - 8, tailX + 4, stemRect.bottom - 4)
      ..close();
    canvas.drawPath(flagPath, Paint()..color = OtamatoneWidget.coral);

    // 2. Outer glossy stem housing connecting into the Otamatone head
    final neckRect = Rect.fromLTRB(
      headRect.right - 14.0,
      stemRect.top,
      stemRect.right,
      stemRect.bottom,
    );
    final stemRRect = RRect.fromRectAndRadius(neckRect, Radius.circular(stemH * 0.45));
    canvas.drawRRect(stemRRect, Paint()..color = OtamatoneWidget.creamBody);
    canvas.drawRRect(
      stemRRect,
      Paint()
        ..color = OtamatoneWidget.coralShadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 3. Dark tactile touch-ribbon strip inside the stem
    final stripH = stemH * 0.56;
    final stripRect = Rect.fromCenter(
      center: Offset(ribbonRect.center.dx, stemCy),
      width: ribbonRect.width,
      height: stripH,
    );
    final stripRRect = RRect.fromRectAndRadius(stripRect, Radius.circular(stripH * 0.45));
    canvas.drawRRect(stripRRect, Paint()..color = const Color(0xFF3A2D28));

    // Subtle center metallic slide groove
    canvas.drawLine(
      Offset(stripRect.left + 8, stemCy),
      Offset(stripRect.right - 8, stemCy),
      Paint()
        ..color = const Color(0xFF7B6B60).withValues(alpha: 0.45)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // 4. Optional Guided note markers (natural notes) along ribbon
    if (showNoteGuides) {
      final compact = ribbonRect.width < 220;
      for (var m = minMidi; m <= maxMidi; m++) {
        final black = MusicTheory.isBlackKey(m);
        final x = _midiToX(m.toDouble());
        final tickH = black ? stripH * 0.28 : stripH * 0.44;
        canvas.drawLine(
          Offset(x, stemCy - tickH),
          Offset(x, stemCy + tickH),
          Paint()
            ..color = black
                ? Colors.white.withValues(alpha: 0.22)
                : const Color(0xFFF3D59B).withValues(alpha: 0.65)
            ..strokeWidth = black ? 1.0 : 1.4,
        );
        if (!black) {
          final pc = MusicTheory.posMod(m, 12);
          final showLbl = !compact || pc == 0 || pc == 4 || pc == 7;
          if (showLbl) {
            final lbl = pc == 0 ? MusicTheory.midiToFullName(m) : MusicTheory.midiToNoteName(m);
            _paintCentered(
              canvas,
              lbl,
              Offset(x, stemRect.bottom + 9.0),
              size: compact ? 9.5 : 10.5,
              weight: pc == 0 ? FontWeight.w700 : FontWeight.w600,
              color: pc == 0 ? UITheme.textDark : UITheme.textMuted,
            );
          }
        }
      }
    } else {
      // Sight-read / no-guides clean LOW <-> HIGH hints
      _paintCentered(
        canvas,
        'LOW',
        Offset(ribbonRect.left + 12, stemRect.bottom + 9.0),
        size: 9.5,
        weight: FontWeight.w700,
        color: UITheme.textMuted,
      );
      _paintCentered(
        canvas,
        'HIGH',
        Offset(ribbonRect.right - 14, stemRect.bottom + 9.0),
        size: 9.5,
        weight: FontWeight.w700,
        color: UITheme.textMuted,
      );
    }

    // 5. Golden Target Ring (Guided target note on ribbon)
    if (targetMidi >= minMidi && targetMidi <= maxMidi) {
      final tx = _midiToX(targetMidi.toDouble());
      canvas.drawCircle(
        Offset(tx, stemCy),
        stripH * 0.56,
        Paint()..color = UITheme.yellow.withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        Offset(tx, stemCy),
        stripH * 0.38,
        Paint()
          ..color = UITheme.yellow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
    }

    // 6. Live Microphone Pitch Bead (for real acoustic Otamatones!)
    if (liveDetected && liveMidiFloat >= minMidi - 1 && liveMidiFloat <= maxMidi + 1) {
      final lx = _midiToX(liveMidiFloat);
      final onTarget = targetMidi >= 0 && (liveMidiFloat - targetMidi).abs() <= 0.35;
      final dotCol = onTarget ? UITheme.green : UITheme.blue;
      canvas.drawCircle(Offset(lx, stemCy), stripH * 0.44, Paint()..color = dotCol.withValues(alpha: 0.35));
      canvas.drawCircle(Offset(lx, stemCy), stripH * 0.28, Paint()..color = dotCol);
      canvas.drawCircle(
        Offset(lx, stemCy),
        stripH * 0.28,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 7. Pressed Finger Bead (touch/slide glissando)
    if (pressedMidi >= 0 && pressedFloat >= 0) {
      final px = _midiToX(pressedFloat);
      final col = MusicTheory.midiToColor(pressedMidi);
      canvas.drawCircle(Offset(px, stemCy), stripH * 0.62, Paint()..color = col.withValues(alpha: 0.35));
      canvas.drawCircle(Offset(px, stemCy), stripH * 0.40, Paint()..color = col);
      canvas.drawCircle(
        Offset(px, stemCy),
        stripH * 0.40,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    // 8. Expressive Otamatone Eighth-Note Character Head (Left!)
    final headR = math.min(headRect.width * 0.46, headRect.height * 0.44).clamp(22.0, 38.0);
    final headCenter = Offset(headRect.center.dx, stemCy);
    final headOval = Rect.fromCenter(center: headCenter, width: headR * 2.18, height: headR * 1.92);

    // Soft warm drop shadow
    canvas.drawOval(
      headOval.shift(const Offset(0, 2.5)),
      Paint()..color = UITheme.textDark.withValues(alpha: 0.12),
    );
    // Creamy silicon head with coral outline
    canvas.drawOval(headOval, Paint()..color = OtamatoneWidget.creamBody);
    canvas.drawOval(
      headOval,
      Paint()
        ..color = OtamatoneWidget.coralShadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3,
    );
    // Top specular shine
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headCenter.dx - headR * 0.25, headCenter.dy - headR * 0.52),
        width: headR * 0.72,
        height: headR * 0.26,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // Rosy cheeks (brighter when squeezed / WAH open!)
    final cheekAlpha = wahOpen ? 0.55 : 0.30;
    final cheekR = headR * (wahOpen ? 0.24 : 0.19);
    for (final dx in [-0.52, 0.52]) {
      canvas.drawCircle(
        Offset(headCenter.dx + headR * dx, headCenter.dy + headR * 0.08),
        cheekR,
        Paint()..color = OtamatoneWidget.coral.withValues(alpha: cheekAlpha),
      );
    }

    // Expressive eyes (glance gently right toward the pressed/active note!)
    final isSounding = pressedMidi >= 0 || liveDetected;
    final eyeShift = isSounding ? headR * 0.06 : 0.0;
    final eyeR = headR * (isSounding ? 0.145 : 0.13);
    for (final dx in [-0.30, 0.30]) {
      final ec = Offset(headCenter.dx + headR * dx + eyeShift, headCenter.dy - headR * 0.22);
      canvas.drawCircle(ec, eyeR, Paint()..color = const Color(0xFF3A2D28));
      canvas.drawCircle(
        Offset(ec.dx - eyeR * 0.28, ec.dy - eyeR * 0.28),
        eyeR * 0.32,
        Paint()..color = Colors.white,
      );
    }

    // Animated silicon mouth: resting smile -> playing "ooh" -> squeezed "WAAAH!"
    final mouthCenter = Offset(headCenter.dx, headCenter.dy + headR * 0.26);
    if (wahOpen || isSounding) {
      final openRatio = wahOpen ? (isSounding ? 1.0 : 0.85) : 0.58;
      final mw = headR * (0.48 + 0.34 * openRatio);
      final mh = headR * (0.20 + 0.34 * openRatio);
      final mRect = Rect.fromCenter(center: mouthCenter, width: mw, height: mh);
      canvas.drawOval(mRect, Paint()..color = const Color(0xFF7D2E3A));
      // Tiny cute pink tongue peek inside wide-open mouth
      final tongueRect = Rect.fromCenter(
        center: Offset(mouthCenter.dx, mRect.bottom - mh * 0.22),
        width: mw * 0.52,
        height: mh * 0.40,
      );
      canvas.drawOval(tongueRect, Paint()..color = const Color(0xFFE98A95));
      canvas.drawOval(
        mRect,
        Paint()
          ..color = const Color(0xFF3A2D28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    } else {
      // Cozy resting Otamatone silicon slit smile
      final smile = Path()
        ..moveTo(mouthCenter.dx - headR * 0.34, mouthCenter.dy - headR * 0.02)
        ..quadraticBezierTo(mouthCenter.dx, mouthCenter.dy + headR * 0.16,
            mouthCenter.dx + headR * 0.34, mouthCenter.dy - headR * 0.02);
      canvas.drawPath(
        smile,
        Paint()
          ..color = const Color(0xFF3A2D28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Playful tiny "WAH!" callout when squeezed or playing loudly
    if (wahOpen) {
      _paintCentered(
        canvas,
        'WAH!',
        Offset(headCenter.dx, math.max(8.0, headOval.top - 7.0)),
        size: 10.0,
        weight: FontWeight.w800,
        color: OtamatoneWidget.coralShadow,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OtamatonePainter old) =>
      old.minMidi != minMidi ||
      old.maxMidi != maxMidi ||
      old.targetMidi != targetMidi ||
      old.pressedMidi != pressedMidi ||
      old.pressedFloat != pressedFloat ||
      old.liveMidiFloat != liveMidiFloat ||
      old.liveDetected != liveDetected ||
      old.wahOpen != wahOpen ||
      old.showNoteGuides != showNoteGuides;
}
