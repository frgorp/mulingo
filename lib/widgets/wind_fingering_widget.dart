// Custom-painted interactive Concert Silver Flute & Chinese Bamboo Dizi (笛子)
// fingering diagram.
//
// * Concert Flute (`instrumentId: 'flute'`): metallic silver tube, embouchure
//   lip plate, thumb key, left 3 + right 3 keys and the Eb pinky key.
// * Bamboo Dizi (`instrumentId: 'dizi'`): warm bamboo grain with silk binding
//   rings, crimson tassel, blow hole, shimmering dimo membrane, 6 closed /
//   half / open finger holes and a Jianpu degree badge.
// * `interactiveMode: false` → diagram; tap anywhere to audition the note.
//   `interactiveMode: true`  → tap holes/keys to build a fingering (long-press
//   or right-click a Dizi hole for a half-hole) then tap Blow / Lip plate (or
//   call `blowAndCheck()`) to grade it.
// * Breath/register coaching caption via [WindFingeringWidget.getTechniqueCue].
// Zero idle cost: the Ticker only runs while the blow flash fades.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

class WindFingeringWidget extends StatefulWidget {
  const WindFingeringWidget({
    super.key,
    this.instrumentId = MusicTheory.instrumentFlute,
    this.targetMidi = 74,
    this.interactiveMode = false,
    this.showFingering = true,
    this.showTechniqueCue = true,
    this.autoPlayAudio = true,
    this.onNotePlayed,
    this.onFingeringChanged,
    this.onFingeringSubmitted,
    this.height,
  });

  /// `flute` or `dizi`.
  final String instrumentId;
  final int targetMidi;
  final bool interactiveMode;

  /// Set false in Sight-Reading mode to hide the fingering spoiler.
  final bool showFingering;
  final bool showTechniqueCue;
  final bool autoPlayAudio;
  final ValueChanged<int>? onNotePlayed;
  final VoidCallback? onFingeringChanged;
  final void Function(bool matched, Map<String, dynamic> detail)? onFingeringSubmitted;
  final double? height;

  static bool isDizi(String id) => id == MusicTheory.instrumentDizi;

  /// `[●●●○○○] (Gentle)` style summary of a Dizi hole pattern.
  static String formatDiziHoles(List<int> holes, bool overblow) {
    final syms = [for (final s in holes.take(6)) s == 2 ? '●' : (s == 1 ? '◐' : '○')].join();
    return '[$syms] (${overblow ? 'Overblow' : 'Gentle'})';
  }

  /// `T + L1 + L2 + R1` style summary of a flute fingering map.
  static String formatFluteKeys(Map<String, dynamic> info) {
    final parts = <String>[];
    if (info['thumb'] == true) parts.add('T');
    final l = (info['left'] as List?)?.cast<bool>() ?? const <bool>[];
    for (var i = 0; i < math.min(3, l.length); i++) {
      if (l[i]) parts.add('L${i + 1}');
    }
    if (info['left_pinky_gs'] == true) parts.add('G#');
    final r = (info['right'] as List?)?.cast<bool>() ?? const <bool>[];
    for (var i = 0; i < math.min(3, r.length); i++) {
      if (r[i]) parts.add('R${i + 1}');
    }
    if (info['pinky'] == true) parts.add('Eb');
    if (info['foot_cs'] == true) parts.add('C#');
    if (info['foot_c'] == true) parts.add('C');
    return parts.isEmpty ? 'All Open' : parts.join(' + ');
  }

  /// Breath / register / embouchure coaching caption for [midi].
  static String getTechniqueCue(String instrumentId, int midi) {
    final name = MusicTheory.midiToFullName(midi);
    if (isDizi(instrumentId)) {
      if (midi < 69 || midi > 93) {
        return 'Dizi (Key of D) plays A4–A6 — $name is out of range; try it an octave '
            '${midi < 69 ? 'higher' : 'lower'}.';
      }
      final info = MusicTheory.diziFingering(midi);
      final holes = (info['holes'] as List).cast<int>();
      final jp = info['jianpu'];
      final half = holes.indexOf(1);
      final String cue;
      if (info['overblow'] == true) {
        cue = 'Overblow: firm the lips and blow faster, narrower air to jump to the bright upper octave — keep the dimo buzzing.';
      } else if (half >= 0) {
        cue = 'Half-hole: slide your finger to cover only half of hole ${half + 1} with gentle, steady breath.';
      } else {
        cue = 'Gentle breath: relaxed lips, slow warm air across the blow hole so the dimo membrane hums.';
      }
      return '$name (Jianpu $jp) — $cue';
    }
    if (midi < 60 || midi > 96) {
      return 'Concert flute plays C4–C7 — $name is out of range; try it an octave ${midi < 60 ? 'higher' : 'lower'}.';
    }
    final String cue;
    if (midi >= 86) {
      cue = 'Third octave: tiny lip opening, fast supported air aimed slightly upward — never pinch.';
    } else if (midi >= 74) {
      cue = 'Upper register: firm the lip aperture smaller and aim faster, focused air slightly higher.';
    } else if (midi <= 64) {
      cue = 'Low register: loose open lips, roll the lip plate slightly out and use slow warm air.';
    } else {
      cue = 'Middle register: relaxed lips, cover about a third of the embouchure hole with steady air.';
    }
    return '$name (${formatFluteKeys(MusicTheory.fluteFingering(midi))}) — $cue';
  }

  @override
  State<WindFingeringWidget> createState() => WindFingeringWidgetState();
}

class WindFingeringWidgetState extends State<WindFingeringWidget> with SingleTickerProviderStateMixin {
  List<int> userHoles = [0, 0, 0, 0, 0, 0]; // 0 open, 1 half, 2 closed
  bool userOverblow = false;
  bool userThumb = false;
  List<bool> userLeft = [false, false, false];
  List<bool> userRight = [false, false, false];
  bool userPinky = false;
  bool userLeftPinkyGs = false;
  bool userFootC = false;

  double _flash = 0.0;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  _WindLayout? _layout;

  bool get _dizi => WindFingeringWidget.isDizi(widget.instrumentId);
  String get _inst => _dizi ? MusicTheory.instrumentDizi : MusicTheory.instrumentFlute;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant WindFingeringWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.instrumentId != widget.instrumentId) _resetUser();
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

  void _startFlash() {
    _flash = 1.0;
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _resetUser() {
    userHoles = [0, 0, 0, 0, 0, 0];
    userOverblow = false;
    userThumb = false;
    userLeft = [false, false, false];
    userRight = [false, false, false];
    userPinky = false;
    userLeftPinkyGs = false;
    userFootC = false;
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  void clearUserFingering() {
    setState(_resetUser);
    widget.onFingeringChanged?.call();
  }

  void setUserOverblow(bool overblow) {
    setState(() => userOverblow = overblow);
    widget.onFingeringChanged?.call();
  }

  /// Toggles Dizi hole [idx] open ↔ closed (or cycles open → half → closed).
  void toggleDiziHole(int idx, {bool allowHalf = false}) {
    if (idx < 0 || idx >= 6) return;
    final cur = userHoles[idx];
    setState(() {
      userHoles[idx] = allowHalf ? (cur == 0 ? 1 : (cur == 1 ? 2 : 0)) : (cur == 0 ? 2 : 0);
    });
    AudioEngine.instance.playSfx('tap');
    widget.onFingeringChanged?.call();
  }

  /// Toggles a flute key: `thumb`, `left` (0-2), `right` (0-2), `pinky`,
  /// `left_pinky_gs`, or `foot_c`.
  void toggleFluteKey(String kind, [int idx = 0]) {
    setState(() {
      switch (kind) {
        case 'thumb':
          userThumb = !userThumb;
        case 'left':
          if (idx >= 0 && idx < 3) userLeft[idx] = !userLeft[idx];
        case 'right':
          if (idx >= 0 && idx < 3) userRight[idx] = !userRight[idx];
        case 'pinky':
          userPinky = !userPinky;
        case 'left_pinky_gs':
          userLeftPinkyGs = !userLeftPinkyGs;
        case 'foot_c':
          userFootC = !userFootC;
      }
    });
    AudioEngine.instance.playSfx('tap');
    widget.onFingeringChanged?.call();
  }

  Map<String, dynamic> evaluateUserFingering() {
    if (_dizi) {
      final info = MusicTheory.diziFingering(widget.targetMidi);
      final holes = (info['holes'] as List).cast<int>();
      final over = info['overblow'] as bool;
      var holesMatch = true;
      for (var i = 0; i < 6; i++) {
        if (userHoles[i] != holes[i]) holesMatch = false;
      }
      final regMatch = userOverblow == over;
      return {
        'matched': holesMatch && regMatch,
        'holes_match': holesMatch,
        'register_match': regMatch,
        'target_overblow': over,
        'user_midi': _estimateUserMidi(),
        'hint_label': WindFingeringWidget.formatDiziHoles(holes, over),
      };
    }
    final f = MusicTheory.fluteFingering(widget.targetMidi);
    final l = (f['left'] as List).cast<bool>();
    final r = (f['right'] as List).cast<bool>();
    final core = userThumb == f['thumb'] &&
        userLeft[0] == l[0] &&
        userLeft[1] == l[1] &&
        userLeft[2] == l[2] &&
        userRight[0] == r[0] &&
        userRight[1] == r[1] &&
        userRight[2] == r[2];
    final pinky = userPinky == f['pinky'];
    final needGs = f['left_pinky_gs'] == true;
    final needFoot = f['foot_c'] == true || f['foot_cs'] == true;
    final gsMatch = !needGs || userLeftPinkyGs;
    final footMatch = !needFoot || userFootC;
    return {
      'matched': core && pinky && gsMatch && footMatch,
      'core_match': core,
      'pinky_match': pinky,
      'user_midi': _estimateUserMidi(),
      'hint_label': WindFingeringWidget.formatFluteKeys(f),
    };
  }

  bool matchesTargetFingering() => evaluateUserFingering()['matched'] == true;

  Map<String, dynamic> blowAndCheck() {
    final ev = evaluateUserFingering();
    final matched = ev['matched'] == true;
    final playM = matched ? widget.targetMidi : (ev['user_midi'] as int);
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(playM, duration: 0.85, timbre: _inst, volume: 0.85);
    }
    if (matched) widget.onNotePlayed?.call(widget.targetMidi);
    widget.onFingeringSubmitted?.call(matched, ev);
    setState(_startFlash);
    return ev;
  }

  /// Plays the target note (diagram mode tap).
  void audition() {
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(widget.targetMidi, duration: 1.0, timbre: _inst, volume: 0.9);
    }
    widget.onNotePlayed?.call(widget.targetMidi);
    setState(_startFlash);
  }

  int _estimateUserMidi() {
    if (_dizi) {
      final base = userOverblow ? 81 : 69;
      for (var off = 0; off < 12; off++) {
        final th = (MusicTheory.diziFingering(base + off)['holes'] as List).cast<int>();
        var ok = true;
        for (var i = 0; i < 6; i++) {
          if (th[i] != userHoles[i]) ok = false;
        }
        if (ok) return base + off;
      }
      return base + 5;
    }
    for (var cand = 60; cand < 85; cand++) {
      final fi = MusicTheory.fluteFingering(cand);
      final l = (fi['left'] as List).cast<bool>();
      final r = (fi['right'] as List).cast<bool>();
      if (userThumb == fi['thumb'] &&
          userLeft[0] == l[0] &&
          userLeft[1] == l[1] &&
          userLeft[2] == l[2] &&
          userRight[0] == r[0] &&
          userRight[1] == r[1] &&
          userRight[2] == r[2] &&
          userPinky == fi['pinky'] &&
          userLeftPinkyGs == (fi['left_pinky_gs'] == true) &&
          userFootC == (fi['foot_c'] == true || fi['foot_cs'] == true)) {
        return cand;
      }
    }
    return 71;
  }

  // ---------------------------------------------------------------------------
  // Input
  // ---------------------------------------------------------------------------

  void _handlePress(Offset pos, {bool secondary = false}) {
    final lay = _layout;
    if (lay == null) return;
    if (!widget.interactiveMode) {
      if (!secondary) audition();
      return;
    }
    if (_dizi) {
      for (var i = 0; i < lay.holeCenters.length; i++) {
        if ((pos - lay.holeCenters[i]).distance <= lay.holeHitRadius) {
          toggleDiziHole(i, allowHalf: secondary);
          return;
        }
      }
      if (!secondary && (pos - lay.blowCenter).distance <= 24) blowAndCheck();
      return;
    }
    if (secondary) return;
    for (final k in lay.fluteKeys) {
      if ((pos - k.pos).distance <= k.hitR) {
        toggleFluteKey(k.kind, k.idx);
        return;
      }
    }
    if ((pos - lay.blowCenter).distance <= 26) blowAndCheck();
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
        h = widget.showTechniqueCue ? 236.0 : 184.0;
      }
      h = c.constrainHeight(h);
      final showCue = widget.showTechniqueCue && widget.showFingering && h >= 150;
      final compactCue = h < 190;
      final cue = showCue ? WindFingeringWidget.getTechniqueCue(_inst, widget.targetMidi) : '';
      final accent = _dizi ? UITheme.orange : UITheme.blue;
      final borderCol = _flash > 0.1 ? UITheme.yellow : UITheme.borderSoft;

      return SizedBox(
        width: c.constrainWidth(w),
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: UITheme.bgCard,
            border: Border.all(color: borderCol, width: _flash > 0.1 ? 2.5 : 2.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(builder: (context, cc) {
                  final size = Size(cc.maxWidth, cc.maxHeight);
                  final fluteInfo = _dizi ? null : MusicTheory.fluteFingering(widget.targetMidi);
                  final showGs = fluteInfo != null && fluteInfo['left_pinky_gs'] == true;
                  final showFootC = fluteInfo != null && fluteInfo['foot_c'] == true;
                  final showFootCs = fluteInfo != null && fluteInfo['foot_cs'] == true;
                  final lay = _WindLayout.compute(
                    size,
                    _dizi,
                    widget.interactiveMode,
                    showLeftPinkyGs: showGs,
                    showFootKey: showFootC || showFootCs,
                    footKeyLabel: showFootCs ? 'C#' : 'C',
                  );
                  _layout = lay;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _handlePress(d.localPosition),
                    onSecondaryTapUp: (d) => _handlePress(d.localPosition, secondary: true),
                    onLongPressStart: widget.interactiveMode && _dizi
                        ? (d) => _handlePress(d.localPosition, secondary: true)
                        : null,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: CustomPaint(
                        size: size,
                        painter: _WindPainter(
                          dizi: _dizi,
                          lay: lay,
                          targetMidi: widget.targetMidi,
                          interactive: widget.interactiveMode,
                          showFingering: widget.showFingering,
                          userHoles: List<int>.of(userHoles),
                          userOverblow: userOverblow,
                          userThumb: userThumb,
                          userLeft: List<bool>.of(userLeft),
                          userRight: List<bool>.of(userRight),
                          userPinky: userPinky,
                          userLeftPinkyGs: userLeftPinkyGs,
                          userFootC: userFootC,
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
                    cue,
                    key: const ValueKey('wind_technique_cue'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: UITheme.bodyStyle(size: compactCue ? 11.5 : 12.5, height: 1.2),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _FluteKey {
  const _FluteKey(
    this.pos,
    this.r,
    this.hitR,
    this.kind,
    this.idx,
    this.label,
    this.labelAbove, {
    this.labelLeft = false,
  });
  final Offset pos;
  final double r;
  final double hitR;
  final String kind;
  final int idx;
  final String label;
  final bool labelAbove;
  final bool labelLeft;
}

class _WindLayout {
  _WindLayout({
    required this.narrow,
    required this.compactV,
    required this.headerRect,
    required this.footerRect,
    required this.tube,
    required this.blowCenter,
    required this.dimoCenter,
    required this.holeCenters,
    required this.holeR,
    required this.holeHitRadius,
    required this.fluteKeys,
    required this.ringFracs,
  });

  final List<double> ringFracs;
  final bool narrow;
  final bool compactV;
  final Rect headerRect;
  final Rect footerRect;
  final Rect tube;
  final Offset blowCenter;
  final Offset dimoCenter;
  final List<Offset> holeCenters;
  final double holeR;
  final double holeHitRadius;
  final List<_FluteKey> fluteKeys;

  static _WindLayout compute(
    Size size,
    bool dizi,
    bool interactive, {
    bool showLeftPinkyGs = false,
    bool showFootKey = false,
    String footKeyLabel = 'C',
  }) {
    final narrow = size.width < 560;
    final compactV = size.height < 135;
    final padX = narrow ? 18.0 : 36.0;
    final headerTop = compactV ? 4.0 : 6.0;
    // Keep narrow/compact headers concise (1 line) so Flute thumb T and Dizi Jianpu never collide.
    final headerH = (compactV || narrow) ? 18.0 : 22.0;
    final headerRect = Rect.fromLTWH(10, headerTop, size.width - 20, headerH);
    final footerH = compactV ? (narrow ? 28.0 : 16.0) : (narrow ? 30.0 : 20.0);
    final footerRect = Rect.fromLTWH(10, size.height - footerH - (compactV ? 3.0 : 4.0), size.width - 20, footerH);
    final tubeW = math.max(120.0, size.width - padX * 2);
    final midTop = headerRect.bottom + (compactV ? 5.0 : 8.0);
    final midBottom = footerRect.top - (compactV ? 4.0 : 5.0);
    final tubeY = midTop + (midBottom - midTop) * (dizi ? 0.50 : (compactV ? 0.54 : 0.48));
    final tubeH = compactV
        ? (dizi ? 21.0 : 18.0)
        : (dizi ? (interactive ? 30.0 : 28.0) : (interactive ? 26.0 : 24.0));
    final tube = Rect.fromLTWH(padX, tubeY - tubeH / 2, tubeW, tubeH);

    final holes = <Offset>[];
    var holeR = 0.0;
    var holeHit = 16.0;
    final keys = <_FluteKey>[];
    Offset blow;
    Offset dimo = Offset.zero;
    if (dizi) {
      // Narrow phones spread the 6 holes wider for comfortable finger targets.
      blow = Offset(padX + tubeW * (narrow ? 0.10 : 0.14), tubeY);
      dimo = Offset(padX + tubeW * (narrow ? 0.25 : 0.33), tubeY);
      final startH = padX + tubeW * (narrow ? 0.40 : 0.48);
      final endH = padX + tubeW * (narrow ? 0.93 : 0.85);
      final spacing = (endH - startH) / 5;
      holeR = math.min(compactV ? 7.8 : (interactive ? 11.0 : 9.0), spacing * 0.42);
      holeHit = math.max(holeR + 4, math.min(24.0, spacing * 0.5));
      for (var i = 0; i < 6; i++) {
        holes.add(Offset(startH + spacing * i, tubeY));
      }
    } else {
      blow = Offset(padX + tubeW * 0.13, tubeY);
      final stepFrac = showFootKey ? 0.078 : 0.084;
      final keyR = math.min(compactV ? 7.8 : (interactive ? 11.2 : 9.8), tubeW * stepFrac * 0.42);
      final hitPad = math.min(7.0, tubeW * stepFrac * 0.5 - keyR).clamp(1.0, 7.0);
      final thumbDy = compactV ? 16.0 : 24.0;
      final pinkyDy = compactV ? 11.5 : 15.5;
      keys.add(_FluteKey(
        Offset(padX + tubeW * 0.33, tubeY - thumbDy),
        keyR * 0.84,
        16.5,
        'thumb',
        0,
        'T',
        !compactV,
        labelLeft: compactV,
      ));
      final leftStart = showFootKey ? 0.35 : 0.36;
      for (var i = 0; i < 3; i++) {
        keys.add(_FluteKey(Offset(padX + tubeW * (leftStart + i * stepFrac), tubeY), keyR, keyR + hitPad, 'left', i,
            'L${i + 1}', false));
      }
      if (showLeftPinkyGs) {
        final gsX = padX + tubeW * (leftStart + 2.55 * stepFrac);
        final gsY = tubeY - math.max(compactV ? 12.5 : 16.5, tubeH * 0.5 + 4.0);
        keys.add(_FluteKey(Offset(gsX, gsY), keyR * 0.78, 15.0, 'left_pinky_gs', 0, 'G#', !compactV,
            labelLeft: compactV));
      }
      final rightStart = showFootKey ? 0.61 : 0.63;
      for (var i = 0; i < 3; i++) {
        keys.add(_FluteKey(Offset(padX + tubeW * (rightStart + i * stepFrac), tubeY), keyR, keyR + hitPad, 'right', i,
            'R${i + 1}', false));
      }
      final ebFrac = showFootKey ? 0.86 : 0.89;
      keys.add(_FluteKey(Offset(padX + tubeW * ebFrac, tubeY + pinkyDy), keyR * 0.82, 16.5, 'pinky', 0, 'Eb', false));
      if (showFootKey) {
        keys.add(_FluteKey(
            Offset(padX + tubeW * 0.945, tubeY), keyR * 0.82, 16.0, 'foot_c', 0, footKeyLabel, true));
      }
    }
    return _WindLayout(
      narrow: narrow,
      compactV: compactV,
      headerRect: headerRect,
      footerRect: footerRect,
      tube: tube,
      blowCenter: blow,
      dimoCenter: dimo,
      holeCenters: holes,
      holeR: holeR,
      holeHitRadius: holeHit,
      fluteKeys: keys,
      ringFracs: narrow ? const [0.035, 0.175, 0.33, 0.975] : const [0.06, 0.25, 0.43, 0.89],
    );
  }
}

class _WindPainter extends CustomPainter {
  _WindPainter({
    required this.dizi,
    required this.lay,
    required this.targetMidi,
    required this.interactive,
    required this.showFingering,
    required this.userHoles,
    required this.userOverblow,
    required this.userThumb,
    required this.userLeft,
    required this.userRight,
    required this.userPinky,
    required this.userLeftPinkyGs,
    required this.userFootC,
  });

  final bool dizi;
  final _WindLayout lay;
  final int targetMidi;
  final bool interactive;
  final bool showFingering;
  final List<int> userHoles;
  final bool userOverblow;
  final bool userThumb;
  final List<bool> userLeft;
  final List<bool> userRight;
  final bool userPinky;
  final bool userLeftPinkyGs;
  final bool userFootC;

  static const Color ink = Color(0xFF3A2D28);
  static const Color paper = Color(0xFFFFFDF7);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (dizi) {
      _paintDizi(canvas, size);
    } else {
      _paintFlute(canvas, size);
    }
    canvas.restore();
  }

  void _stroke(Canvas canvas, Offset c, double r, Color col, double w) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = w);

  void _paintDizi(Canvas canvas, Size size) {
    final info = MusicTheory.diziFingering(targetMidi);
    final target = (info['holes'] as List).cast<int>();
    final over = info['overblow'] as bool;
    final tube = lay.tube;
    final bool jianpuInHeader = showFingering && (tube.top - 25.0 <= lay.headerRect.bottom + 1.0);
    final bool medium = !lay.narrow && size.width < 640.0;
    final String hdr;
    if (interactive && !showFingering) {
      hdr = lay.narrow
          ? 'Dizi (D) — Tap Holes · ${userOverblow ? 'Overblow' : 'Gentle'}'
          : 'Bamboo Dizi (Key of D)  —  Click Holes 1–6  |  Breath: '
              '${userOverblow ? 'Overblow (High)' : 'Gentle Breath (Mid)'}';
    } else if (showFingering) {
      final noteName = MusicTheory.midiToFullName(targetMidi.clamp(69, 93));
      hdr = lay.narrow
          ? 'Dizi (D) · $noteName · ${over ? 'Overblow' : 'Gentle'}'
          : (medium
              ? 'Bamboo Dizi (D) — $noteName (Jianpu ${info['jianpu']}) · ${over ? 'Overblow' : 'Gentle Breath'}'
              : 'Chinese Bamboo Dizi (Key of D)  —  ${info['label']}');
    } else {
      hdr = lay.narrow
          ? 'Dizi (Key of D) — Sight-Reading'
          : 'Chinese Bamboo Dizi (Key of D)  —  Sight-Reading Mode';
    }
    final hdrRect = jianpuInHeader
        ? Rect.fromLTWH(lay.headerRect.left, lay.headerRect.top, math.max(40.0, lay.headerRect.width - 80.0),
            lay.headerRect.height)
        : lay.headerRect;
    CanvasText.paintInRect(
      canvas,
      hdr,
      hdrRect,
      size: lay.narrow ? 12.0 : 13.0,
      color: UITheme.textDark,
      align: jianpuInHeader ? TextAlign.left : TextAlign.center,
      display: true,
    );

    // Crimson silk tassel — trimmed safely above footer legend so it never overlaps ● Closed.
    final tx = tube.left + 10;
    final maxTasselBottom = math.max(tube.bottom + 9.0, lay.footerRect.top - 4.0);
    final tasselBottom = math.min(tube.bottom + 24.0, maxTasselBottom);
    final knotR = lay.compactV ? 3.5 : 4.5;
    canvas.drawCircle(Offset(tx, tube.bottom + knotR - 0.5), knotR, Paint()..color = UITheme.red);
    for (final dx in const [-4.0, -1.5, 1.5, 4.0]) {
      canvas.drawLine(Offset(tx, tube.bottom + knotR + 1.0), Offset(tx + dx, tasselBottom),
          Paint()
            ..color = UITheme.red
            ..strokeWidth = 2);
    }
    // Golden bamboo body + highlight + grain.
    canvas.drawRect(tube, Paint()..color = const Color(0xFFD6A24C));
    canvas.drawRect(Rect.fromLTWH(tube.left, tube.top + 3, tube.width, 6), Paint()..color = const Color(0xFFEFC97D));
    final grain = Paint()
      ..color = const Color(0x40A0702A)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final gy = tube.top + tube.height * (0.55 + i * 0.13);
      canvas.drawLine(Offset(tube.left + 4, gy), Offset(tube.right - 4, gy), grain);
    }
    canvas.drawRect(
        tube,
        Paint()
          ..color = const Color(0xFF8A5D1E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
    // Silk binding rings.
    for (final frac in lay.ringFracs) {
      final rx = tube.left + tube.width * frac;
      canvas.drawRect(Rect.fromLTWH(rx - 3, tube.top - 1.5, 6, tube.height + 3), Paint()..color = const Color(0xFF8E2C2C));
    }
    // Blow hole + dimo membrane.
    final blowR = interactive ? 9.0 : 7.5;
    canvas.drawCircle(lay.blowCenter, blowR,
        Paint()..color = (interactive && userOverblow) ? UITheme.red : const Color(0xFF3B250F));
    _stroke(canvas, lay.blowCenter, blowR, interactive ? UITheme.yellow : const Color(0xFFF8E5BC), 2);
    canvas.drawCircle(lay.dimoCenter, 7, Paint()..color = const Color(0xFFFFF7E6));
    _stroke(canvas, lay.dimoCenter, 7, const Color(0xFFC28A3A), 1.8);
    final labelAboveY = math.max(lay.headerRect.bottom + 7.0, tube.top - 11.0);
    _text(canvas, 'Blow', Rect.fromCenter(center: Offset(lay.blowCenter.dx, labelAboveY), width: 44, height: 14), 10.5,
        interactive ? UITheme.greenShadow : UITheme.textMuted);
    _text(canvas, 'Dimo', Rect.fromCenter(center: Offset(lay.dimoCenter.dx, labelAboveY), width: 44, height: 14), 10.5,
        UITheme.orangeShadow);

    // Jianpu badge — always visible with clean clearance above the bamboo tube.
    if (showFingering) {
      final Rect badge = jianpuInHeader
          ? Rect.fromLTWH(size.width - 84, lay.headerRect.top, 74, math.max(18.0, lay.headerRect.height))
          : Rect.fromLTWH(tube.right - 78, math.max(lay.headerRect.bottom + 2.0, tube.top - 23.0), 78, 18);
      canvas.drawRRect(RRect.fromRectAndRadius(badge, const Radius.circular(9)), Paint()..color = UITheme.red);
      _text(canvas, 'Jianpu ${info['jianpu']}', badge, 10.5, Colors.white);
    }

    // 6 finger holes.
    for (var i = 0; i < lay.holeCenters.length; i++) {
      final c = lay.holeCenters[i];
      final r = lay.holeR;
      final state = interactive ? userHoles[i] : (showFingering ? target[i] : 0);
      final targetState = target[i];
      final needsGuide = interactive && showFingering && targetState > 0 && state != targetState;
      if (needsGuide) {
        if (targetState == 2) {
          // Unmistakable full-closed target cue: solid golden outer halo.
          _stroke(canvas, c, r + 3.0, UITheme.yellow, 2.4);
        } else if (targetState == 1) {
          // Unmistakable half-hole target cue: solid orange-gold left semicircle
          // + dashed right semicircle so half-hole never looks like full-closed.
          final arcRect = Rect.fromCircle(center: c, radius: r + 3.0);
          canvas.drawArc(
            arcRect,
            math.pi * 0.5,
            math.pi,
            false,
            Paint()
              ..color = UITheme.orange
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round,
          );
          for (var d = 0; d < 3; d++) {
            final startA = -math.pi * 0.42 + d * (math.pi * 0.32);
            canvas.drawArc(
              arcRect,
              startA,
              math.pi * 0.16,
              false,
              Paint()
                ..color = UITheme.yellow.withValues(alpha: 0.78)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.6
                ..strokeCap = StrokeCap.round,
            );
          }
        }
      }
      if (state == 2) {
        canvas.drawCircle(c, r, Paint()..color = ink);
        _stroke(canvas, c, r, paper, 2.2);
        if (needsGuide && targetState == 1) {
          // User over-closed a half-hole target: show crisp vertical split cue.
          canvas.drawLine(
            Offset(c.dx, c.dy - r + 2.0),
            Offset(c.dx, c.dy + r - 2.0),
            Paint()
              ..color = UITheme.yellow.withValues(alpha: 0.85)
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round,
          );
        }
      } else if (state == 1) {
        canvas.drawCircle(c, r, Paint()..color = paper);
        if (needsGuide && targetState == 2) {
          // User half-covered a full-closed target: tint remaining right half honey.
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(c.dx, c.dy - r, r, r * 2));
          canvas.drawCircle(c, r, Paint()..color = UITheme.yellow.withValues(alpha: 0.55));
          canvas.restore();
        }
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(c.dx - r, c.dy - r, r, r * 2));
        canvas.drawCircle(c, r, Paint()..color = ink);
        canvas.restore();
        _stroke(canvas, c, r, ink, 2.2);
      } else {
        canvas.drawCircle(c, r, Paint()..color = paper);
        if (needsGuide && targetState == 2) {
          // Full-closed target preview inside open hole: soft honey fill + inner target dot.
          canvas.drawCircle(c, r - 1.0, Paint()..color = UITheme.yellow.withValues(alpha: 0.42));
          canvas.drawCircle(c, r * 0.44, Paint()..color = ink.withValues(alpha: 0.36));
        } else if (needsGuide && targetState == 1) {
          // Half-hole target preview inside open hole: left half filled warm honey + center divider.
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(c.dx - r, c.dy - r, r, r * 2));
          canvas.drawCircle(c, r - 0.8, Paint()..color = UITheme.orange.withValues(alpha: 0.52));
          canvas.restore();
          canvas.drawLine(
            Offset(c.dx, c.dy - r + 1.5),
            Offset(c.dx, c.dy + r - 1.5),
            Paint()
              ..color = UITheme.orangeShadow
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round,
          );
        }
        _stroke(canvas, c, r, const Color(0xFF6E4816), 2);
      }
      _text(canvas, '${i + 1}', Rect.fromCenter(center: Offset(c.dx, tube.bottom + 13), width: 20, height: 14), 12,
          UITheme.textDark);
    }

    final fs = lay.narrow ? 11.0 : 12.0;
    if (interactive) {
      _wrapText(canvas, 'Tap Holes 1–6 to cover / uncover  |  Long-press or right-click = half-hole  |  Tap Blow or Check!',
          lay.footerRect, fs, UITheme.textMuted, lay.narrow ? 2 : 1);
    } else {
      var tail = 'Tap Dizi to hear ${MusicTheory.midiToFullName(targetMidi)}!';
      if (over && showFingering) {
        tail = lay.narrow ? 'OVERBLOW!  |  $tail' : 'OVERBLOW (faster air, bright high octave!)  |  $tail';
      }
      _paintHoleLegend(canvas, lay.footerRect, fs, tail, (over && showFingering) ? UITheme.red : UITheme.textMuted);
    }
  }

  /// Vector hole legend (closed / half / open) + [tail] text — no glyph tofu.
  void _paintHoleLegend(Canvas canvas, Rect box, double fs, String tail, Color tailColor) {
    const items = [(2, 'Closed'), (1, 'Half-hole'), (0, 'Open')];
    const iconR = 5.5;
    const gapIcon = 4.0;
    const gapItem = 12.0;
    final labelWs = [for (final it in items) CanvasText.measure(it.$2, size: fs, display: true).width];
    final widths = [for (final lw in labelWs) iconR * 2 + gapIcon + lw];
    final legendW = widths.fold<double>(0, (a, b) => a + b) + gapItem * (items.length - 1);
    final tailW = CanvasText.measure(tail, size: fs, display: true).width;
    final oneLine = legendW + 20 + tailW <= box.width;
    final legendRowH = math.max(13.0, box.height * 0.48);
    final legendY = oneLine ? box.center.dy : box.top + legendRowH * 0.5;
    var x = oneLine ? box.center.dx - (legendW + 20 + tailW) / 2 : box.center.dx - legendW / 2;
    for (var i = 0; i < items.length; i++) {
      final c = Offset(x + iconR, legendY);
      final state = items[i].$1;
      canvas.drawCircle(c, iconR, Paint()..color = state == 2 ? ink : paper);
      if (state == 1) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(c.dx - iconR, c.dy - iconR, iconR, iconR * 2));
        canvas.drawCircle(c, iconR, Paint()..color = ink);
        canvas.restore();
      }
      _stroke(canvas, c, iconR, ink, 1.3);
      CanvasText.paintInRect(
        canvas,
        items[i].$2,
        Rect.fromLTWH(x + iconR * 2 + gapIcon, legendY - legendRowH * 0.5, labelWs[i] + 2, legendRowH),
        size: fs,
        color: UITheme.textMuted,
        align: TextAlign.left,
        display: true,
      );
      x += widths[i] + gapItem;
    }
    if (oneLine) {
      CanvasText.paintInRect(
        canvas,
        tail,
        Rect.fromLTWH(x - gapItem + 20, box.top, tailW + 2, box.height),
        size: fs,
        color: tailColor,
        align: TextAlign.left,
        display: true,
      );
    } else {
      final tailTop = math.max(box.top + legendRowH + 1.0, box.bottom - legendRowH);
      _text(canvas, tail, Rect.fromLTWH(box.left, tailTop, box.width, math.max(12.0, box.bottom - tailTop)),
          math.min(fs, 10.5), tailColor);
    }
  }

  void _paintFlute(Canvas canvas, Size size) {
    final info = MusicTheory.fluteFingering(targetMidi);
    final left = (info['left'] as List).cast<bool>();
    final right = (info['right'] as List).cast<bool>();
    final String hdr;
    if (interactive && !showFingering) {
      hdr = lay.narrow
          ? 'Flute — Tap Keys & Lip Plate to Blow'
          : 'Concert Silver Flute  —  Click Keys (T, L1–L3, R1–R3, Eb) & Tap Lip Plate!';
    } else if (showFingering) {
      hdr = lay.narrow
          ? 'Flute · ${MusicTheory.midiToFullName(targetMidi)} (${info['high_oct'] == true ? 'Upper' : 'Lower'})'
          : 'Concert Silver Flute  —  ${info['label']}';
    } else {
      hdr = lay.narrow
          ? 'Flute — Sight-Reading Mode'
          : 'Concert Silver Flute  —  Sight-Reading Mode';
    }
    _wrapText(canvas, hdr, lay.headerRect, lay.narrow ? 12.0 : 13.0, UITheme.textDark, 1);

    final tube = lay.tube;
    // Metallic silver tube with shine + footjoint ring.
    final body = RRect.fromRectAndRadius(tube, const Radius.circular(5));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE3ECF4), Color(0xFFC6D4E1), Color(0xFF9FB2C4)],
          ).createShader(tube));
    canvas.drawRect(Rect.fromLTWH(tube.left + 2, tube.top + 3, tube.width - 4, 4), Paint()..color = const Color(0xFFF7FBFF));
    canvas.drawRRect(
        body,
        Paint()
          ..color = const Color(0xFF566C80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    for (final frac in const [0.26, 0.86]) {
      final rx = tube.left + tube.width * frac;
      canvas.drawLine(Offset(rx, tube.top), Offset(rx, tube.bottom),
          Paint()
            ..color = const Color(0xFF7F93A6)
            ..strokeWidth = 2);
    }
    // Embouchure lip plate.
    final lip = Rect.fromCenter(center: lay.blowCenter, width: 32, height: 20);
    canvas.drawRRect(RRect.fromRectAndRadius(lip, const Radius.circular(8)), Paint()..color = const Color(0xFFDCE8F2));
    canvas.drawRRect(
        RRect.fromRectAndRadius(lip, const Radius.circular(8)),
        Paint()
          ..color = interactive ? UITheme.green : const Color(0xFF566C80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawOval(Rect.fromCenter(center: lay.blowCenter, width: 13, height: 9), Paint()..color = const Color(0xFF2E3B4A));
    final lipLabelY = math.max(lay.headerRect.bottom + 7.0, tube.top - 15.0);
    _text(canvas, 'Lip', Rect.fromCenter(center: Offset(lay.blowCenter.dx, lipLabelY), width: 40, height: 14), 10.5,
        interactive ? UITheme.greenShadow : UITheme.textMuted);

    for (final k in lay.fluteKeys) {
      bool target;
      bool user;
      switch (k.kind) {
        case 'thumb':
          target = info['thumb'] as bool;
          user = userThumb;
        case 'left':
          target = left[k.idx];
          user = userLeft[k.idx];
        case 'right':
          target = right[k.idx];
          user = userRight[k.idx];
        case 'left_pinky_gs':
          target = info['left_pinky_gs'] == true;
          user = userLeftPinkyGs;
        case 'foot_c':
          target = info['foot_c'] == true || info['foot_cs'] == true;
          user = userFootC;
        default:
          target = info['pinky'] as bool;
          user = userPinky;
      }
      final down = interactive ? user : (showFingering && target);
      final showGuideHalo = interactive && showFingering && target && !user;
      if (k.kind == 'foot_c') {
        final roller = RRect.fromRectAndRadius(
          Rect.fromCenter(center: k.pos, width: k.r * 2.1, height: k.r * 1.45),
          const Radius.circular(4),
        );
        if (showGuideHalo) {
          canvas.drawRRect(
            roller.inflate(3.0),
            Paint()
              ..color = UITheme.yellow
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2,
          );
        }
        canvas.drawRRect(roller, Paint()..color = down ? UITheme.blue : Colors.white);
        canvas.drawRRect(
          roller,
          Paint()
            ..color = down ? UITheme.blueShadow : const Color(0xFF566C80)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      } else {
        if (showGuideHalo) {
          _stroke(canvas, k.pos, k.r + 3.0, UITheme.yellow, 2.2);
        }
        canvas.drawCircle(k.pos, k.r, Paint()..color = down ? UITheme.blue : Colors.white);
        _stroke(canvas, k.pos, k.r, down ? UITheme.blueShadow : const Color(0xFF566C80), 2);
      }
      final Rect lblBox;
      if (k.labelLeft) {
        lblBox = Rect.fromCenter(center: Offset(k.pos.dx - k.r - 12, k.pos.dy), width: 22, height: 14);
      } else {
        final ly = k.labelAbove
            ? math.max(lay.headerRect.bottom + 7.0, k.pos.dy - k.r - 9.0)
            : k.pos.dy + k.r + 9.0;
        lblBox = Rect.fromCenter(center: Offset(k.pos.dx, ly), width: 26, height: 14);
      }
      _text(canvas, k.label, lblBox, lay.compactV ? 10.5 : 11.0, UITheme.textDark);
    }

    final foot = interactive
        ? 'Blue Key = Press Down   White Key = Open   |   Tap keys & the Lip Plate to blow!'
        : 'Blue Key = Press Down   White Key = Open   |   Tap Flute to hear ${MusicTheory.midiToFullName(targetMidi)}!';
    _wrapText(canvas, foot, lay.footerRect, lay.narrow ? 11 : 12, UITheme.textMuted, lay.narrow ? 2 : 1);
  }

  @override
  bool shouldRepaint(covariant _WindPainter o) => true;
}

void _text(Canvas canvas, String s, Rect box, double size, Color color) =>
    CanvasText.paintInRect(canvas, s, box, size: size, color: color, display: true);

void _wrapText(Canvas canvas, String s, Rect box, double size, Color color, int maxLines) =>
    CanvasText.paintInRect(canvas, s, box, size: size, color: color, display: true, maxLines: maxLines);
