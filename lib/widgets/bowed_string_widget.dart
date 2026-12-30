// Custom-painted Violin / Cello fingerboard.
//
// Dark tapered ebony fingerboard with a warm wooden scroll/nut, golden
// Suzuki-style finger tapes (1st position, auto-expanding to 3rd/4th position),
// highlighted target string + pulsing finger circle (`targetMidi`), a live
// intonation ghost dot (sharp/flat finger feedback), tap-to-hear bowed notes
// (`onNoteTapped`) and a bowing/left-hand technique caption
// ([BowedStringWidget.getTechniqueCue]).
// Zero idle cost: the Ticker only runs while a string vibrates or a tap flashes.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

class BowedStringWidget extends StatefulWidget {
  const BowedStringWidget({
    super.key,
    this.instrumentId = MusicTheory.instrumentViolin,
    this.targetMidi = 62,
    this.liveMidiFloat = -1.0,
    this.liveDetected = false,
    this.showFingerTapes = true,
    this.sightReadMode = false,
    this.showTechniqueCue = true,
    this.autoPlayAudio = true,
    this.onNoteTapped,
    this.height,
  });

  /// `violin` (G3-D4-A4-E5) or `cello` (C2-G2-D3-A3).
  final String instrumentId;

  /// Target note (finger circle + highlighted string). `< 0` hides it.
  final int targetMidi;

  /// Live detected pitch (fractional MIDI) for the intonation ghost dot.
  final double liveMidiFloat;
  final bool liveDetected;
  final bool showFingerTapes;

  /// Hides the target dot & note-name spoiler for sight-reading drills.
  final bool sightReadMode;
  final bool showTechniqueCue;
  final bool autoPlayAudio;
  final ValueChanged<int>? onNoteTapped;
  final double? height;

  static const List<Color> tapeColors = [
    Color(0xFFC84B4B), // F1 crimson
    Color(0xFFE3A845), // F2 honey gold
    Color(0xFF5A9367), // F3 sage
    Color(0xFF4E89AE), // F4 sky
  ];

  static String _inst(String id) =>
      id == MusicTheory.instrumentCello ? MusicTheory.instrumentCello : MusicTheory.instrumentViolin;

  /// Number of semitones drawn along the fingerboard for [midi]'s position,
  /// leaving smooth breathing room below the target finger so 4th-position
  /// notes (e.g. Cello E4) never jam against the bottom edge.
  static int maxSemitonesFor(String instrumentId, int midi) {
    final off = MusicTheory.bowedFingerPosition(_inst(instrumentId), midi)['semitone_offset'] as int;
    if (off <= 5) return 7;
    if (off <= 7) return off + 2;
    return math.max(12, off + 2);
  }

  /// Short left-hand + bowing coaching caption for [midi] on violin/cello.
  static String getTechniqueCue(String instrumentId, int midi) {
    final inst = _inst(instrumentId);
    final isCello = inst == MusicTheory.instrumentCello;
    final tuning = MusicTheory.bowedTunings[inst]!;
    final opens = (tuning['open_midis'] as List).cast<int>();
    final instName = isCello ? 'Cello' : 'Violin';
    if (midi < opens.first) {
      return '$instName: ${MusicTheory.midiToFullName(midi)} is below the open '
          '${(tuning['string_names'] as List).first} string — try it one octave higher.';
    }
    final pos = MusicTheory.bowedFingerPosition(inst, midi);
    final label = pos['label'] as String;
    final off = pos['semitone_offset'] as int;
    final finger = pos['finger'] as int;
    final sName = pos['string_name'] as String;
    final shiftLimit = isCello ? 5 : 7;
    String cue;
    if (off == 0) {
      cue = isCello
          ? 'No fingers down: let arm weight sink into the $sName string and keep the bow parallel to the bridge.'
          : 'No fingers down: draw a straight bow halfway between bridge and fingerboard on the $sName string.';
    } else if (off > shiftLimit) {
      cue = 'Shift up smoothly: thumb travels with the hand, ease finger pressure during the slide, '
          'then land finger $finger with a curved fingertip.';
    } else if (label.startsWith('Low')) {
      if (finger == 1) {
        cue = 'Pull index finger (1) slightly back toward the nut (half position)! Keep the bow on the $sName string.';
      } else {
        cue = 'Tuck finger $finger close (a half step) to the finger behind it; keep the bow on the $sName string.';
      }
    } else if (label.startsWith('High')) {
      cue = 'Reach finger $finger a whole step forward; keep the wrist straight and the bow level.';
    } else if (isCello) {
      cue = 'Cello frame: fingers spread a half step apart, thumb relaxed behind finger 2; arm weight into the bow.';
    } else {
      cue = 'Land finger $finger on the F$finger tape with a curved fingertip; keep the bow level on the $sName string.';
    }
    return '$label — $cue';
  }

  @override
  State<BowedStringWidget> createState() => BowedStringWidgetState();
}

class BowedStringWidgetState extends State<BowedStringWidget> with SingleTickerProviderStateMixin {
  final List<double> _vib = [0, 0, 0, 0];
  int _lastTapString = -1;
  int _lastTapSemi = -1;
  double _lastTapFlash = 0.0;
  double _time = 0.0;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  Size _canvasSize = Size.zero;

  String get _inst => BowedStringWidget._inst(widget.instrumentId);
  int get _maxSemi => widget.targetMidi >= 0 ? BowedStringWidget.maxSemitonesFor(_inst, widget.targetMidi) : 7;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  bool get _needsAnim => _lastTapFlash > 0 || _vib.any((v) => v > 0);

  void _syncTicker() {
    if (_needsAnim && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!_needsAnim && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastTick = elapsed;
    _time += dt;
    for (var i = 0; i < 4; i++) {
      if (_vib[i] > 0) _vib[i] = math.max(0.0, _vib[i] - dt);
    }
    if (_lastTapFlash > 0) _lastTapFlash = math.max(0.0, _lastTapFlash - dt * 2.2);
    setState(() {});
    _syncTicker();
  }

  Rect _boardRect(Size size) {
    final compactV = size.height < 160.0;
    final top = compactV ? 56.0 : 66.0;
    final bottom = compactV ? 22.0 : 30.0;
    final w = (size.width * 0.48).clamp(120.0, 204.0);
    final h = math.max(compactV ? 36.0 : 80.0, size.height - top - bottom);
    return Rect.fromLTWH((size.width - w) / 2, top, w, h);
  }

  /// Simulates tapping string [stringIdx] at [semitone] above the open string.
  int tapNote(int stringIdx, int semitone) {
    final opens = (MusicTheory.bowedTunings[_inst]!['open_midis'] as List).cast<int>();
    final s = stringIdx.clamp(0, 3);
    final semi = semitone.clamp(0, math.max<int>(12, _maxSemi));
    final midi = opens[s] + semi;
    _vib[s] = 0.55;
    _lastTapString = s;
    _lastTapSemi = semi;
    _lastTapFlash = 1.0;
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(midi, duration: 1.15, timbre: _inst, volume: 0.85);
    }
    widget.onNoteTapped?.call(midi);
    _syncTicker();
    setState(() {});
    return midi;
  }

  void _onTapDown(TapDownDetails d) {
    final pos = d.localPosition;
    if (pos.dy < 30.0) return; // header band
    final board = _boardRect(_canvasSize);
    final spacing = board.width / 3.0;
    var best = -1;
    var bestD = double.infinity;
    for (var s = 0; s < 4; s++) {
      final dd = (pos.dx - (board.left + s * spacing)).abs();
      if (dd < bestD && dd <= spacing * 0.55) {
        bestD = dd;
        best = s;
      }
    }
    if (best < 0) return;
    var semi = 0;
    if (pos.dy >= board.top) {
      final frac = ((pos.dy - board.top) / board.height).clamp(0.0, 1.0);
      semi = (frac * _maxSemi).round().clamp(0, _maxSemi);
    }
    tapNote(best, semi);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.hasBoundedWidth ? c.maxWidth : 320.0;
      double h;
      if (widget.height != null) {
        h = widget.height!;
      } else if (c.hasTightHeight) {
        h = c.maxHeight;
      } else {
        h = widget.showTechniqueCue ? 316.0 : 268.0;
      }
      h = c.constrainHeight(h);
      final showCue = widget.showTechniqueCue && h >= 215 && widget.targetMidi >= 0 && !widget.sightReadMode;
      final compactCue = h < 240;
      final cueText = showCue ? BowedStringWidget.getTechniqueCue(_inst, widget.targetMidi) : '';
      final accent = _inst == MusicTheory.instrumentViolin ? UITheme.red : UITheme.purple;

      return SizedBox(
        width: c.constrainWidth(w),
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: UITheme.bgSurface,
            border: Border.all(color: UITheme.borderSoft, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(builder: (context, cc) {
                  _canvasSize = Size(cc.maxWidth, cc.maxHeight);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: _onTapDown,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: CustomPaint(
                        size: _canvasSize,
                        painter: _BowedPainter(
                          inst: _inst,
                          board: _boardRect(_canvasSize),
                          targetMidi: widget.targetMidi,
                          maxSemi: _maxSemi,
                          liveMidi: widget.liveMidiFloat,
                          liveDetected: widget.liveDetected,
                          showTapes: widget.showFingerTapes,
                          sightRead: widget.sightReadMode,
                          vib: List<double>.of(_vib),
                          time: _time,
                          tapString: _lastTapString,
                          tapSemi: _lastTapSemi,
                          tapFlash: _lastTapFlash,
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
                    color: UITheme.tintSurface(accent, 0.9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    cueText,
                    key: const ValueKey('bowed_technique_cue'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: UITheme.bodyStyle(
                      size: compactCue ? 11.5 : 12.5,
                      color: UITheme.textDark,
                      height: 1.2,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _BowedPainter extends CustomPainter {
  _BowedPainter({
    required this.inst,
    required this.board,
    required this.targetMidi,
    required this.maxSemi,
    required this.liveMidi,
    required this.liveDetected,
    required this.showTapes,
    required this.sightRead,
    required this.vib,
    required this.time,
    required this.tapString,
    required this.tapSemi,
    required this.tapFlash,
  });

  final String inst;
  final Rect board;
  final int targetMidi;
  final int maxSemi;
  final double liveMidi;
  final bool liveDetected;
  final bool showTapes;
  final bool sightRead;
  final List<double> vib;
  final double time;
  final int tapString;
  final int tapSemi;
  final double tapFlash;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final tuning = MusicTheory.bowedTunings[inst]!;
    final names = (tuning['string_names'] as List).cast<String>();
    final tapes = (tuning['tapes'] as List).cast<int>();
    final opens = (tuning['open_midis'] as List).cast<int>();
    final isViolin = inst == MusicTheory.instrumentViolin;
    final hasTarget = targetMidi >= 0;
    final fpos = MusicTheory.bowedFingerPosition(inst, hasTarget ? targetMidi : opens.first);

    // Header tint band + hairline divider.
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 30), Paint()..color = UITheme.bgSubtle);
    canvas.drawLine(const Offset(0, 30.5), Offset(size.width, 30.5),
        Paint()
          ..color = UITheme.borderHairline
          ..strokeWidth = 1);
    final instLbl = isViolin ? 'Violin' : 'Cello';
    final title = (sightRead || !hasTarget)
        ? '$instLbl Fingerboard  |  Tap string & finger position!'
        : '$instLbl  |  ${MusicTheory.midiToFullName(targetMidi)} (${fpos['label']})';
    CanvasText.paintInRect(canvas, title, Rect.fromLTWH(8, 4, size.width - 16, 22),
        size: 14, color: UITheme.textDark, display: true);

    const topExtra = 12.0;
    const botExtra = 22.0;

    // Warm wooden scroll/pegbox above the nut.
    final scrollH = math.min(24.0, math.max(14.0, board.top - 36.0));
    final scrollTop = board.top - scrollH - 4.0;
    final scroll = RRect.fromRectAndCorners(
      Rect.fromLTWH(board.left - topExtra + 6, scrollTop, board.width + topExtra * 2 - 12, scrollH),
      topLeft: const Radius.circular(12),
      topRight: const Radius.circular(12),
    );
    canvas.drawRRect(scroll, Paint()..color = const Color(0xFF8A4E2A));
    canvas.drawRRect(
        scroll,
        Paint()
          ..color = const Color(0xFF5A3018)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final pegPaint = Paint()..color = const Color(0xFF3A2216);
    for (var i = 0; i < 4; i++) {
      final px = board.left + board.width * (i + 0.5) / 4;
      canvas.drawCircle(Offset(px, scrollTop + scrollH * 0.5), 3.0, pegPaint);
    }

    // Ebony tapered fingerboard.
    final fb = Path()
      ..moveTo(board.left - topExtra, board.top)
      ..lineTo(board.right + topExtra, board.top)
      ..lineTo(board.right + botExtra, board.bottom)
      ..lineTo(board.left - botExtra, board.bottom)
      ..close();
    canvas.drawPath(fb, Paint()..color = const Color(0xFF242228));
    canvas.drawPath(
        fb,
        Paint()
          ..color = const Color(0xFF111014)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

    // Ivory nut.
    canvas.drawRect(Rect.fromLTWH(board.left - topExtra, board.top - 5, board.width + topExtra * 2, 7),
        Paint()..color = const Color(0xFFE8DCC8));

    double yFor(double semi) => board.top + (semi / maxSemi) * board.height;

    // Suzuki finger tapes (enforce minimum vertical label spacing so F1..F4 never collide).
    if (showTapes) {
      double lastLabelY = -9999.0;
      const double minLabelGap = 13.5;
      final double semiPx = board.height / math.max(1, maxSemi);
      final double lblFs = semiPx < 13.0 ? 10.5 : 12.0;
      for (var i = 0; i < tapes.length && i < 4; i++) {
        final semi = tapes[i];
        if (semi > maxSemi) continue;
        final ty = yFor(semi.toDouble());
        final extra = topExtra + (botExtra - topExtra) * (semi / maxSemi);
        canvas.drawLine(Offset(board.left - extra + 2, ty), Offset(board.right + extra - 2, ty),
            Paint()
              ..color = BowedStringWidget.tapeColors[i].withValues(alpha: 0.75)
              ..strokeWidth = 3);
        double ly = ty;
        if (ly - lastLabelY < minLabelGap) {
          ly = lastLabelY + minLabelGap;
        }
        ly = ly.clamp(board.top + 6.0, board.bottom - 5.0);
        if (ly - lastLabelY >= 10.5) {
          lastLabelY = ly;
          CanvasText.paintInRect(
              canvas, 'F${i + 1}', Rect.fromLTWH(math.max(2.0, board.left - extra - 30), ly - 7, 26, 14),
              size: lblFs, color: UITheme.textMuted, display: true);
        }
      }
    }

    // Strings.
    final spacing = board.width / 3.0;
    final targetS = fpos['string_idx'] as int;
    for (var s = 0; s < 4; s++) {
      final sx = board.left + s * spacing;
      final thick = 4.0 + (1.8 - 4.0) * s / 3.0;
      final wobble = math.sin(time * 60.0) * vib[s] * 3.5;
      final col = (!sightRead && hasTarget && targetS == s) ? const Color(0xFFFFE37A) : const Color(0xFFD8DFEA);
      canvas.drawLine(Offset(sx + wobble, board.top), Offset(sx - wobble * 0.5, board.bottom),
          Paint()
            ..color = col
            ..strokeWidth = thick);
      CanvasText.paintInRect(canvas, names[s], Rect.fromLTWH(sx - 14, board.bottom + 4, 28, 20),
          size: 14, color: UITheme.textDark, display: true);
    }

    final toff = fpos['semitone_offset'] as int;
    final tx = board.left + targetS * spacing;
    if (!sightRead && hasTarget) {
      final ty = toff == 0 ? board.top - 16 : yFor(toff.toDouble());
      final accent = isViolin ? UITheme.red : UITheme.purple;
      canvas.drawCircle(Offset(tx, ty), 15, Paint()..color = accent.withValues(alpha: 0.28));
      canvas.drawCircle(Offset(tx, ty), 11, Paint()..color = accent);
      canvas.drawCircle(
          Offset(tx, ty),
          11,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      CanvasText.paintInRect(
        canvas,
        toff == 0 ? 'O' : '${fpos['finger']}',
        Rect.fromCenter(center: Offset(tx, ty), width: 22, height: 20),
        size: 13,
        color: Colors.white,
        display: true,
      );
    } else if (tapFlash > 0.05 && tapString >= 0) {
      final lx = board.left + tapString * spacing;
      final ly = tapSemi <= 0 ? board.top - 14 : yFor(tapSemi.toDouble());
      canvas.drawCircle(Offset(lx, ly), 10.5, Paint()..color = UITheme.yellow.withValues(alpha: tapFlash));
      canvas.drawCircle(
          Offset(lx, ly),
          10.5,
          Paint()
            ..color = Colors.white.withValues(alpha: tapFlash)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }

    // Live intonation ghost dot (sharp = terracotta, flat = sky, in tune = sage).
    // In sight-read mode or free tuner (targetMidi < 0), anchor to the played
    // string so the ghost dot never leaks the secret target string.
    if (liveDetected && liveMidi > 0) {
      final usePlayedString = sightRead || !hasTarget;
      final anchorS = usePlayedString
          ? (MusicTheory.bowedFingerPosition(inst, liveMidi.round())['string_idx'] as int)
          : targetS;
      final anchorX = board.left + anchorS * spacing;
      final liveOff = liveMidi - opens[anchorS];
      if (liveOff >= -0.8 && liveOff <= maxSemi + 0.8) {
        final ly = board.top + (liveOff / maxSemi).clamp(-0.05, 1.04) * board.height;
        final cents = usePlayedString
            ? (liveMidi - liveMidi.round()) * 100.0
            : MusicTheory.signedCentsError(liveMidi, targetMidi);
        final lc = cents.abs() <= 22 ? UITheme.green : (cents > 0 ? UITheme.orange : UITheme.blue);
        canvas.drawLine(Offset(anchorX + 12, ly), Offset(anchorX + 22, ly),
            Paint()
              ..color = lc
              ..strokeWidth = 2.5);
        canvas.drawCircle(Offset(anchorX + 22, ly), 7.5, Paint()..color = lc);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BowedPainter o) => true;
}
