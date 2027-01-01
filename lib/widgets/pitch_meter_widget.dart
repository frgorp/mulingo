// Precision real-time Pitch Meter / Intonation Gauge (-50c Flat ... 0c IN TUNE ... +50c Sharp).
//
// Used by Singing Karaoke, Singing Lessons, and Violin / Cello intonation
// (thin mode, alongside sheet music — see AGENTS.md §4A).
//
// Performance: the painter repaints straight off the controller
// (`CustomPainter(repaint: controller)`) so feeding pitch frames never rebuilds
// parent widgets, and a Ticker runs ONLY while the needle is still easing
// toward its target — zero frames when settled.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// State holder for [PitchMeterWidget]. Feed it live pitch frames with
/// [feedPitch]; the widget repaints automatically.
class PitchMeterController extends ChangeNotifier {
  PitchMeterController({
    this.instrumentId = 'voice',
    this.targetMidi = -1,
    this.toleranceCents = 22,
    bool hideTargetName = false,
    int? tonicMidi,
    bool preferFlats = false,
  })  : _hideTargetName = hideTargetName,
        _tonicMidi = tonicMidi,
        _preferFlats = preferFlats;

  static const List<String> _flatNoteNames = [
    'C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B',
  ];

  /// Instrument id (`MusicTheory.instrumentVoice`, `violin`, `cello`, ...).
  String instrumentId;

  /// -1 = chromatic free tuner mode; >= 0 = compare against this target.
  int targetMidi;

  /// Green "IN TUNE" window (+/- cents).
  double toleranceCents;

  bool _hideTargetName;
  int? _tonicMidi;
  bool _preferFlats;

  /// When true, hides the target note name (shows `'TUNER'` / `'PITCH'`) so
  /// sight-reading and ear-echo drills never spoil the secret target note.
  bool get hideTargetName => _hideTargetName;
  set hideTargetName(bool v) {
    if (_hideTargetName == v) return;
    _hideTargetName = v;
    if (!_detected) {
      _headline = (targetMidi >= 0 && !_hideTargetName)
          ? 'Target: ${formatNoteName(targetMidi)} — Ready!'
          : 'Play or sing a note...';
    }
    notifyListeners();
  }

  /// Optional tonic MIDI for Movable-Do solfege (`null` = Fixed-Do).
  int? get tonicMidi => _tonicMidi;
  set tonicMidi(int? v) {
    if (_tonicMidi == v) return;
    _tonicMidi = v;
    notifyListeners();
  }

  /// When true, formats accidentals with flats (`Bb`, `Eb`) instead of sharps.
  bool get preferFlats => _preferFlats;
  set preferFlats(bool v) {
    if (_preferFlats == v) return;
    _preferFlats = v;
    if (!_detected && targetMidi >= 0 && !_hideTargetName) {
      _headline = 'Target: ${formatNoteName(targetMidi)} — Ready!';
    }
    notifyListeners();
  }

  /// Formats [midi] respecting [preferFlats].
  String formatNoteName(int midi) {
    if (!_preferFlats) return MusicTheory.midiToFullName(midi);
    final pc = MusicTheory.posMod(midi, 12);
    final octave = (midi / 12.0).floor() - 1;
    return '${_flatNoteNames[pc]}$octave';
  }

  static const List<String> _flatSolfegeNames = [
    'Do', 'Ra', 'Re', 'Me', 'Mi', 'Fa', 'Se', 'Sol', 'Le', 'La', 'Te', 'Ti',
  ];

  /// Formats solfège for [midi], using Movable-Do when [tonicMidi] is set and
  /// flat solfège (`Me`/`Le`/`Te`) when [preferFlats] is true.
  String formatSolfege(int midi) {
    final names = _preferFlats ? _flatSolfegeNames : MusicTheory.solfegeNames;
    final tonic = _tonicMidi;
    if (tonic == null) return names[MusicTheory.posMod(midi, 12)];
    return names[MusicTheory.posMod(midi - tonic, 12)];
  }

  bool _detected = false;
  String _heardName = '--';
  double _displayCents = 0.0;
  double _rawCents = 0.0;
  String _headline = 'Listening for pitch...';
  String _tip = 'Play or sing a steady note into your microphone.';
  Color _statusColor = UITheme.textMuted;
  double _rms = 0.0;

  // Live acoustic technique coaching pushed from AcousticCoach.
  bool _toneActive = false;
  String _toneBadge = '';
  String _toneTip = '';
  Color _toneColor = UITheme.green;

  bool get detected => _detected;
  double get rawCents => _rawCents;
  double get displayCents => _displayCents;
  String get headline => _headline;
  String get tip => _tip;
  String get heardName => _heardName;
  Color get statusColor => _statusColor;
  double get rms => _rms;
  bool get toneActive => _toneActive;
  String get toneBadge => _toneBadge;
  String get toneTip => _toneTip;
  Color get toneColor => _toneColor;

  bool get _isVoice => instrumentId == MusicTheory.instrumentVoice;

  /// Short live status shown at the right of the thin bar.
  /// READY / IN TUNE ✓ / ▲ SING UP / ▼ SING DOWN / ▲ FLAT / ▼ SHARP
  String get statusLabel {
    if (!_detected) return 'READY';
    if (_rawCents.abs() <= toleranceCents) return 'IN TUNE ✓';
    if (_isVoice) return _rawCents < 0.0 ? '▲ SING UP' : '▼ SING DOWN';
    return _rawCents < 0.0 ? '▲ FLAT' : '▼ SHARP';
  }

  /// Color matching [statusLabel].
  Color get statusLabelColor {
    if (!_detected) return const Color(0xFFC4D0EA);
    if (_rawCents.abs() <= toleranceCents) return const Color(0xFF6EEB83);
    return _rawCents < 0.0 ? const Color(0xFF7CE8FF) : const Color(0xFFFFB86C);
  }

  /// Compact numeric cents tag (e.g. `+18c`, `-7c`, `+0c`).
  String get formattedCents {
    final c = _rawCents.round();
    return '${c >= 0 ? '+' : ''}${c}c';
  }

  /// Right-hand label rendered inside [PitchMeterWidget.thinMode] at [width],
  /// including compact numeric cents whenever pitch is detected.
  String thinStatusLabel(double width) {
    if (!_detected) return 'READY';
    final cents = formattedCents;
    final inTune = _rawCents.abs() <= toleranceCents;
    if (!_isVoice && width >= 500.0) {
      final word = inTune ? 'IN TUNE' : (_rawCents < 0.0 ? 'FLAT' : 'SHARP');
      return '$_heardName · $word ($cents)';
    }
    if (width < 400.0) {
      if (inTune) return 'OK $cents';
      return '${_rawCents < 0.0 ? '▲' : '▼'} $cents';
    }
    return '$statusLabel ($cents)';
  }

  void setTargetMidi(int midi, {String? instrumentId}) {
    final targetChanged = targetMidi != midi;
    targetMidi = midi;
    if (instrumentId != null && instrumentId.isNotEmpty) {
      if (instrumentId != this.instrumentId) _resetTone();
      this.instrumentId = instrumentId;
    }
    if (targetChanged) {
      _detected = false;
      _rawCents = 0.0;
      _heardName = '--';
      _statusColor = UITheme.textMuted;
      _headline = (targetMidi >= 0 && !_hideTargetName)
          ? 'Target: ${formatNoteName(targetMidi)} — Ready!'
          : 'Play or sing a note...';
      _tip = 'Hold a clear, steady tone so the needle locks on.';
    }
    notifyListeners();
  }

  void feedPitch(Map<String, dynamic> info) {
    _detected = info['detected'] == true;
    _rms = (info['rms'] as num?)?.toDouble() ?? 0.0;

    if (!_detected) {
      _heardName = '--';
      _headline = (targetMidi >= 0 && !_hideTargetName)
          ? 'Target: ${formatNoteName(targetMidi)} — Ready!'
          : 'Play or sing a note...';
      _tip = 'Hold a clear, steady tone so the needle locks on.';
      _statusColor = UITheme.textMuted;
      notifyListeners();
      return;
    }

    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final heard = (info['full_name'] ?? '').toString();
    if (_preferFlats && midiF >= 0) {
      _heardName = formatNoteName(midiF.round());
    } else {
      _heardName = heard.isNotEmpty
          ? heard
          : (midiF >= 0 ? formatNoteName(midiF.round()) : '--');
    }

    if (targetMidi >= 0) {
      _rawCents = MusicTheory.signedCentsError(midiF, targetMidi);
    } else {
      _rawCents = (info['cents'] as num?)?.toDouble() ?? 0.0;
    }

    final advice = MusicTheory.getIntonationTip(
      instrumentId,
      _rawCents,
      tolerance: toleranceCents,
    );
    _headline = (advice['headline'] ?? '').toString();
    _tip = (advice['tip'] ?? '').toString();
    final col = advice['color'];
    _statusColor = col is Color ? col : UITheme.green;
    notifyListeners();
  }

  void setToneAdvice({
    required String badge,
    required String tip,
    required Color color,
  }) {
    final b = badge.trim();
    if (_toneActive && b == _toneBadge && tip == _toneTip && color == _toneColor) {
      return;
    }
    _toneActive = b.isNotEmpty;
    _toneBadge = b;
    _toneTip = tip;
    _toneColor = color;
    notifyListeners();
  }

  void clearToneAdvice() {
    if (!_toneActive && _toneBadge.isEmpty) return;
    _resetTone();
    notifyListeners();
  }

  void _resetTone() {
    _toneActive = false;
    _toneBadge = '';
    _toneTip = '';
    _toneColor = UITheme.green;
  }

  double get _needleTarget =>
      _detected ? _rawCents.clamp(-50.0, 50.0).toDouble() : 0.0;

  /// True while the needle is still easing (the widget's Ticker runs only then).
  bool get isAnimating => (_displayCents - _needleTarget).abs() > 0.15;

  /// Advances the needle easing by [dt] seconds.
  void tick(double dt) {
    final target = _needleTarget;
    if ((_displayCents - target).abs() <= 0.15) {
      if (_displayCents != target) {
        _displayCents = target;
        notifyListeners();
      }
      return;
    }
    final t = (dt * 14.0).clamp(0.0, 1.0);
    _displayCents += (target - _displayCents) * t;
    if ((_displayCents - target).abs() <= 0.15) _displayCents = target;
    notifyListeners();
  }
}

/// Real-time intonation gauge. Full mode is 118px tall; [thinMode] is a sleek
/// 54px single-row bar (Violin / Cello alongside sheet music, mobile singing).
class PitchMeterWidget extends StatefulWidget {
  const PitchMeterWidget({
    super.key,
    required this.controller,
    this.thinMode = false,
    this.hideTargetName = false,
  });

  final PitchMeterController controller;
  final bool thinMode;

  /// When true, renders `'TUNER'` / `'PITCH'` in the left gold pill instead of
  /// the target note name so sight-reading & ear-echo drills never spoil notes.
  final bool hideTargetName;

  @override
  State<PitchMeterWidget> createState() => _PitchMeterWidgetState();
}

class _PitchMeterWidgetState extends State<PitchMeterWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _onControllerChanged();
  }

  @override
  void didUpdateWidget(covariant PitchMeterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _onControllerChanged();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _ticker.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.isAnimating && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dtUs = (elapsed - _lastElapsed).inMicroseconds;
    _lastElapsed = elapsed;
    final dt = (dtUs / 1e6).clamp(0.0, 0.1).toDouble();
    widget.controller.tick(dt);
    if (!widget.controller.isAnimating && _ticker.isActive) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.thinMode ? 54.0 : 118.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.hasBoundedWidth ? constraints.maxWidth : 300.0;
        return RepaintBoundary(
          child: SizedBox(
            width: w,
            height: h,
            child: CustomPaint(
              painter: _PitchMeterPainter(
                widget.controller,
                widget.thinMode,
                hideTargetName: widget.hideTargetName,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PitchMeterPainter extends CustomPainter {
  _PitchMeterPainter(this.c, this.thin, {this.hideTargetName = false})
      : super(repaint: c);

  final PitchMeterController c;
  final bool thin;
  final bool hideTargetName;

  bool get _hideTarget => hideTargetName || c.hideTargetName;

  static const Color _flatCol = Color(0xFF8CC8FF);
  static const Color _tuneCol = Color(0xFFA6F572);
  static const Color _sharpCol = Color(0xFFFFB36B);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    final borderCol = c._detected
        ? c._statusColor
        : (c._toneActive ? c._toneColor : const Color(0xFF47516B));
    canvas.drawRect(rect, Paint()..color = UITheme.twilightBg);
    final bw = thin ? 2.2 : 2.5;
    canvas.drawRect(
      rect.deflate(bw * 0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bw
        ..color = borderCol,
    );
    if (thin) {
      _paintThin(canvas, size);
    } else {
      _paintFull(canvas, size);
    }
    canvas.restore();
  }

  void _zones(Canvas canvas, Rect bar, double greenMin, double greenAlpha) {
    final cx = bar.center.dx;
    final halfW = bar.width * 0.5;
    final amberHalf =
        halfW * ((c.toleranceCents * 1.85) / 50.0).clamp(0.2, 0.9).toDouble();
    final greenHalf =
        halfW * (c.toleranceCents / 50.0).clamp(greenMin, 0.6).toDouble();
    canvas.drawRect(
        bar, Paint()..color = const Color(0xFFFF4B4B).withValues(alpha: 0.36));
    canvas.drawRect(
      Rect.fromLTWH(cx - amberHalf, bar.top, amberHalf * 2.0, bar.height),
      Paint()..color = const Color(0xFFFFC800).withValues(alpha: 0.48),
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - greenHalf, bar.top, greenHalf * 2.0, bar.height),
      Paint()..color = const Color(0xFF58CC02).withValues(alpha: greenAlpha),
    );
  }

  void _paintFull(Canvas canvas, Size size) {
    const padX = 22.0;
    final meterW = math.max(120.0, size.width - padX * 2.0);
    const meterY = 48.0;
    const meterH = 20.0;
    final meterRect = Rect.fromLTWH(padX, meterY, meterW, meterH);

    canvas.drawRect(meterRect, Paint()..color = const Color(0xFF2A3550));
    _zones(canvas, meterRect, 0.12, 0.78);

    final cx = padX + meterW * 0.5;
    final halfW = meterW * 0.5;

    // Scale tick marks (-50, -25, 0, +25, +50)
    for (final tickC in const [-50, -25, 0, 25, 50]) {
      final tx = cx + (tickC / 50.0) * halfW;
      final th = tickC == 0 ? 10.0 : 6.0;
      canvas.drawLine(
        Offset(tx, meterY - th * 0.5),
        Offset(tx, meterY + meterH + th * 0.5),
        Paint()
          ..color = tickC == 0 ? Colors.white : const Color(0xFF9AA8C7)
          ..strokeWidth = tickC == 0 ? 2.5 : 1.5,
      );
    }

    // Live needle indicator
    final needleX = (cx + (c._displayCents / 50.0) * halfW)
        .clamp(padX, padX + meterW)
        .toDouble();
    final needleCol = c._detected ? c._statusColor : const Color(0xFF8D9BBD);
    final tri = Path()
      ..moveTo(needleX, meterY - 2.0)
      ..lineTo(needleX - 9.0, meterY - 15.0)
      ..lineTo(needleX + 9.0, meterY - 15.0)
      ..close();
    canvas.drawPath(tri, Paint()..color = needleCol);
    canvas.drawLine(
      Offset(needleX, meterY),
      Offset(needleX, meterY + meterH),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3.2,
    );
    canvas.drawCircle(
        Offset(needleX, meterY + meterH * 0.5), 7.0, Paint()..color = needleCol);

    final compact = size.width < 430.0;
    final headCol = c._detected ? c._statusColor : Colors.white;
    final headlineText =
        (_hideTarget && !c._detected) ? 'Play or sing a note...' : c._headline;
    const topCy = 22.0;
    if (compact) {
      const heardW = 94.0;
      final hdW = math.max(80.0, meterW - heardW - 4.0);
      _text(canvas, headlineText,
          x: padX, cy: topCy, maxW: hdW, size: 16, color: headCol);
      _text(canvas, 'HEARD: ${c._heardName}',
          x: size.width - padX - heardW,
          cy: topCy,
          maxW: heardW,
          size: 14,
          color: const Color(0xFFC4D2EE),
          align: TextAlign.right);
    } else {
      final targetStr = (c.targetMidi >= 0 && !_hideTarget)
          ? 'NOTE: ${c.formatNoteName(c.targetMidi)} (${c.formatSolfege(c.targetMidi)})'
          : (c.targetMidi >= 0 ? 'TUNER' : 'CHROMATIC TUNER');
      final leftMax = math.min(210.0, meterW * 0.32);
      final leftW = math.min(leftMax, CanvasText.measure(targetStr, size: 15).width);
      _text(canvas, targetStr,
          x: padX,
          cy: topCy,
          maxW: leftMax,
          size: 15,
          color: const Color(0xFFF6DC93));
      final heardStr = 'HEARD: ${c._heardName}';
      final rightMax = math.min(134.0, meterW * 0.28);
      final rightW = math.min(rightMax, CanvasText.measure(heardStr, size: 15).width);
      _text(canvas, heardStr,
          x: size.width - padX - rightMax,
          cy: topCy,
          maxW: rightMax,
          size: 15,
          color: const Color(0xFFC4D2EE),
          align: TextAlign.right);
      // Headline centered, never colliding with the side labels.
      final room = math.min(cx - (padX + leftW), (size.width - padX - rightW) - cx);
      final hdW = math.max(40.0, (room - 12.0) * 2.0);
      _text(canvas, headlineText,
          x: cx - hdW * 0.5,
          cy: topCy,
          maxW: hdW,
          size: 17,
          color: headCol,
          align: TextAlign.center);
    }

    // Flat / In Tune / Sharp labels under the track
    final lblCy = meterY + meterH + 12.0;
    final lblFs = compact ? 12.0 : 13.0;
    final flatStr = compact ? '◄ FLAT' : '◄ FLAT (-50c)';
    final sharpStr = compact ? 'SHARP ►' : 'SHARP (+50c) ►';
    final sideMax = math.min(110.0, meterW * 0.3);
    final flatW = math.min(sideMax, CanvasText.measure(flatStr, size: lblFs).width);
    _text(canvas, flatStr,
        x: padX, cy: lblCy, maxW: sideMax, size: lblFs, color: _flatCol);
    final sharpW = math.min(sideMax, CanvasText.measure(sharpStr, size: lblFs).width);
    _text(canvas, sharpStr,
        x: size.width - padX - sideMax,
        cy: lblCy,
        maxW: sideMax,
        size: lblFs,
        color: _sharpCol,
        align: TextAlign.right);
    final midRoom = math.min(cx - (padX + flatW), (size.width - padX - sharpW) - cx);
    final midW = math.max(30.0, (midRoom - 8.0) * 2.0);
    _text(canvas, compact ? 'IN TUNE' : 'IN TUNE (0c)',
        x: cx - midW * 0.5,
        cy: lblCy,
        maxW: midW,
        size: lblFs,
        color: _tuneCol,
        align: TextAlign.center);

    // Bottom coach line: acoustic pill + gentle tip when active, else intonation tip.
    if (c._toneActive && c._toneBadge.isNotEmpty) {
      final pillFs = compact ? 11.0 : 12.0;
      final tipFs = compact ? 12.0 : 13.0;
      final pillW = (CanvasText.measure(c._toneBadge, size: pillFs).width + 16.0).clamp(74.0, 140.0).toDouble();
      const pillH = 21.0;
      final pillY = size.height - pillH - 5.0;
      final pill = Rect.fromLTWH(padX, pillY, pillW, pillH);
      _pill(canvas, pill, c._toneColor);
      _text(canvas, c._toneBadge,
          x: padX + 4,
          cy: pill.center.dy,
          maxW: pillW - 8,
          size: pillFs,
          color: Colors.white,
          align: TextAlign.center);
      final tipX = padX + pillW + 8.0;
      final tipW = size.width - padX - tipX;
      _text(canvas, c._toneTip,
          x: tipX,
          cy: pill.center.dy,
          maxW: tipW,
          size: tipFs,
          color: const Color(0xFFFFF1D6));
    } else {
      _text(canvas, c._tip,
          x: padX,
          cy: size.height - 17.0,
          maxW: meterW,
          size: compact ? 12.0 : 13.5,
          color: const Color(0xFFDDE6F7),
          align: TextAlign.center);
    }
  }

  void _paintThin(Canvas canvas, Size size) {
    final w = size.width;
    final isCompact = w < 400.0;
    final padX = isCompact ? 10.0 : 14.0;
    const leftFs = 15.0;
    final rightFs = isCompact ? 14.0 : 15.0;
    final showBadge = c._toneActive && c._toneBadge.isNotEmpty;

    String tLbl;
    if (c.targetMidi >= 0 && !_hideTarget) {
      final nm = c.formatNoteName(c.targetMidi);
      tLbl = isCompact ? nm : 'NOTE: $nm';
    } else if (_hideTarget) {
      tLbl = isCompact ? 'PITCH' : 'TUNER';
    } else {
      tLbl = isCompact ? 'MIC' : 'TUNER';
    }
    final leftPillW = (CanvasText.measure(tLbl, size: leftFs).width + (isCompact ? 18.0 : 22.0))
        .clamp(isCompact ? 46.0 : 88.0, isCompact ? 68.0 : 124.0)
        .toDouble();

    // Right live feedback string & color (includes compact numeric cents when detected).
    final statusStr = c.thinStatusLabel(w);
    final statusCol = c.statusLabelColor;

    final badgeFs = isCompact ? 12.0 : 13.0;
    final badgeW = showBadge
        ? (CanvasText.measure(c._toneBadge, size: badgeFs).width + 16.0).clamp(76.0, 122.0).toDouble()
        : 0.0;
    final wideWithBadge = showBadge && w >= 540.0;
    final statusW = (CanvasText.measure(statusStr, size: rightFs).width + 6.0)
        .clamp(isCompact ? 68.0 : 88.0, isCompact ? 116.0 : 196.0)
        .toDouble();
    final rightW = wideWithBadge
        ? statusW + badgeW + 10.0
        : (showBadge ? math.max(statusW, badgeW + 4.0) : statusW);

    final gap = isCompact ? 10.0 : (w >= 440.0 ? 20.0 : 12.0);
    final barX = padX + leftPillW + gap;
    final barW = math.max(68.0, w - barX - rightW - padX - gap);
    const barH = 16.0;
    final barY = (size.height - barH) * 0.5;
    final bar = Rect.fromLTWH(barX, barY, barW, barH);
    final cx = bar.center.dx;
    final halfW = barW * 0.5;

    canvas.drawRect(bar, Paint()..color = const Color(0xFF1A2133));
    _zones(canvas, bar, 0.14, 0.85);
    canvas.drawRect(
      bar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF556180).withValues(alpha: 0.7),
    );
    canvas.drawLine(
      Offset(cx, barY - 4.0),
      Offset(cx, barY + barH + 4.0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 2.4,
    );

    // Big 24px-tall needle + luminous center dot
    final needleX = (cx + (c._displayCents / 50.0) * halfW)
        .clamp(barX + 4.0, barX + barW - 4.0)
        .toDouble();
    final needleCol = c._detected ? statusCol : const Color(0xFF8D9BBD);
    final ncy = barY + barH * 0.5;
    canvas.drawCircle(Offset(needleX, ncy), 12.0,
        Paint()..color = needleCol.withValues(alpha: 0.26));
    canvas.drawLine(
      Offset(needleX, ncy - 12.0),
      Offset(needleX, ncy + 12.0),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3.4,
    );
    canvas.drawCircle(Offset(needleX, ncy), 8.2, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(needleX, ncy), 6.2, Paint()..color = needleCol);

    // Left gold-ringed target pill
    const lpillH = 32.0;
    final lpill = Rect.fromLTWH(padX, (size.height - lpillH) * 0.5, leftPillW, lpillH);
    _pill(canvas, lpill, const Color(0xFF343D56),
        border: const Color(0xFFE3A845).withValues(alpha: 0.65), borderW: 1.6);
    _text(canvas, tLbl,
        x: padX + 3,
        cy: lpill.center.dy,
        maxW: leftPillW - 6,
        size: leftFs,
        color: const Color(0xFFF8DF95),
        align: TextAlign.center);

    final midCy = size.height * 0.5;
    if (w >= 440.0) {
      _text(canvas, '♭',
          x: barX - 15.0, cy: midCy, maxW: 14, size: 14, color: _flatCol, align: TextAlign.center);
      _text(canvas, '♯',
          x: barX + barW + 2.0, cy: midCy, maxW: 14, size: 14, color: _sharpCol, align: TextAlign.center);
    }

    if (showBadge && wideWithBadge) {
      const pillH = 26.0;
      final pillX = w - padX - statusW - badgeW - 10.0;
      final pill = Rect.fromLTWH(pillX, (size.height - pillH) * 0.5, badgeW, pillH);
      _pill(canvas, pill, c._toneColor);
      _text(canvas, c._toneBadge,
          x: pillX + 4, cy: midCy, maxW: badgeW - 8, size: badgeFs, color: Colors.white, align: TextAlign.center);
      _text(canvas, statusStr,
          x: w - padX - statusW, cy: midCy, maxW: statusW, size: rightFs, color: statusCol, align: TextAlign.right);
    } else if (showBadge) {
      const pillH = 28.0;
      final pillX = w - padX - badgeW;
      final pill = Rect.fromLTWH(pillX, (size.height - pillH) * 0.5, badgeW, pillH);
      _pill(canvas, pill, c._toneColor);
      _text(canvas, c._toneBadge,
          x: pillX + 4, cy: midCy, maxW: badgeW - 8, size: badgeFs, color: Colors.white, align: TextAlign.center);
    } else {
      _text(canvas, statusStr,
          x: w - padX - rightW, cy: midCy, maxW: rightW, size: rightFs, color: statusCol, align: TextAlign.right);
    }
  }

  @override
  bool shouldRepaint(covariant _PitchMeterPainter oldDelegate) =>
      oldDelegate.c != c ||
      oldDelegate.thin != thin ||
      oldDelegate.hideTargetName != hideTargetName;
}

// ---------------------------------------------------------------------------
// Text & pill helpers (single-line, ellipsis-fitted — never overflow).
// ---------------------------------------------------------------------------

void _text(
  Canvas canvas,
  String s, {
  required double x,
  required double cy,
  required double maxW,
  double size = 14,
  Color color = Colors.white,
  TextAlign align = TextAlign.left,
}) {
  if (s.isEmpty || maxW < 6.0) return;
  CanvasText.paintInRect(canvas, s, Rect.fromLTWH(x, cy, maxW, 0),
      size: size, color: color, align: align);
}

void _pill(Canvas canvas, Rect r, Color fill, {Color? border, double borderW = 0}) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.5));
  canvas.drawRRect(rr, Paint()..color = fill);
  if (border != null && borderW > 0) {
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderW
        ..color = border,
    );
  }
}
