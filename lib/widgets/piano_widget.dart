// Interactive custom-painted Piano Keyboard.
//
// * TRUE multi-touch: every pointer is tracked independently in
//   `pointerToMidi`, so 2–5 fingers can press real piano chords at once.
// * Finger-playable 1-octave mobile viewport: when the canvas is narrower than
//   480dp and the range spans > 14 semitones, a comfortable ~1-octave window
//   (~42dp white keys, 14–15px bold labels) is framed with a compact
//   `◀ Oct | C4 – C5 | Oct ▶` switcher that auto-centres around guide/target
//   notes (auto-widening to frame wide chords like G4–B4–D5).
// * Boomwhacker colour strips, guide glows, numbered 1–5 finger badges,
//   chord multi-select with a soft "Harmony Roll" preview, PC keyboard input.
// * Zero idle cost: no Ticker; short Timers only expire press flashes.

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

/// A positioned key on the painted keyboard.
@immutable
class PianoKeyRect {
  const PianoKeyRect(this.midi, this.rect, this.isBlack);
  final int midi;
  final Rect rect;
  final bool isBlack;
}

/// Interactive piano keyboard widget.
class PianoWidget extends StatefulWidget {
  const PianoWidget({
    super.key,
    this.startMidi = 60,
    this.endMidi = 76,
    this.colorKeys = true,
    this.showLabels = true,
    this.multiSelectMode = false,
    this.guideMidis = const <int>[],
    this.selectedMidis,
    this.pressedMidis = const <int>{},
    this.highlightCorrect = const <int>[],
    this.highlightWrong = const <int>[],
    this.fingerHints = const <int, Object>{},
    this.onNotePressed,
    this.onNoteReleased,
    this.onSelectionChanged,
    this.autoPlayAudio = true,
    this.timbre = 'piano',
    this.keyboardInputEnabled = false,
    this.autoMobileOneOctave = true,
    this.harmonyRollEnabled = true,
    this.compactGuide = false,
    this.height,
  });

  /// Lowest key (inclusive). Defaults to C4.
  final int startMidi;

  /// Highest key (inclusive). Defaults to E5.
  final int endMidi;

  /// Draws Boomwhacker learner colour strips on white keys.
  final bool colorKeys;

  /// Draws note names (`C4`, `D`, `E`...) on white keys.
  final bool showLabels;

  /// Chord-building mode: taps toggle keys in/out of the selection.
  final bool multiSelectMode;

  /// Target notes rendered with soft glowing guide dots.
  final List<int> guideMidis;

  /// Optional controlled selection (synced whenever the list changes).
  final List<int>? selectedMidis;

  /// Externally pressed keys (e.g. a USB MIDI keyboard) tinted as pressed.
  final Set<int> pressedMidis;

  /// Keys tinted sage green (correct) / crimson (wrong).
  final List<int> highlightCorrect;
  final List<int> highlightWrong;

  /// Piano finger numbers (1 = thumb … 5 = pinky). Values may be `int` or
  /// `String` (e.g. `PianoModule.chordFingerHints`).
  final Map<int, Object> fingerHints;

  final ValueChanged<int>? onNotePressed;
  final ValueChanged<int>? onNoteReleased;
  final ValueChanged<Set<int>>? onSelectionChanged;

  /// Plays the note through [AudioEngine] on every press.
  final bool autoPlayAudio;
  final String timbre;

  /// Enables desktop PC-keyboard shortcuts (A W S E D F T G Y H U J K O L P ;).
  final bool keyboardInputEnabled;
  final bool autoMobileOneOctave;
  final bool harmonyRollEnabled;

  /// Relaxes the minimum height floor so compact key-position guides fit snugly
  /// on small phones without stretching to full playable-keyboard height.
  final bool compactGuide;

  /// Fixed canvas height (otherwise fills a bounded parent or uses a default).
  final double? height;

  static const double mobileNarrowWidth = 520.0;
  static const double mobileOneOctaveWidth = 480.0;
  static const double mobileOctBarHeight = 36.0;
  static const int chordFrameMinWhite = 8;
  static const int chordFrameMaxWhite = 10;

  /// Desktop PC keyboard → MIDI note mapping.
  static final Map<LogicalKeyboardKey, int> pcKeyMap = {
    LogicalKeyboardKey.keyA: 60,
    LogicalKeyboardKey.keyW: 61,
    LogicalKeyboardKey.keyS: 62,
    LogicalKeyboardKey.keyE: 63,
    LogicalKeyboardKey.keyD: 64,
    LogicalKeyboardKey.keyF: 65,
    LogicalKeyboardKey.keyT: 66,
    LogicalKeyboardKey.keyG: 67,
    LogicalKeyboardKey.keyY: 68,
    LogicalKeyboardKey.keyH: 69,
    LogicalKeyboardKey.keyU: 70,
    LogicalKeyboardKey.keyJ: 71,
    LogicalKeyboardKey.keyK: 72,
    LogicalKeyboardKey.keyO: 73,
    LogicalKeyboardKey.keyL: 74,
    LogicalKeyboardKey.keyP: 75,
    LogicalKeyboardKey.semicolon: 76,
  };

  /// True when a canvas of [width] switches to the finger-playable 1-octave view.
  static bool usesOneOctaveViewport(double width, int startMidi, int endMidi) =>
      width > 1.0 && width < mobileOneOctaveWidth && (endMidi - startMidi) > 14;

  @override
  State<PianoWidget> createState() => PianoWidgetState();
}

class PianoWidgetState extends State<PianoWidget> {
  final Map<int, int> pointerToMidi = <int, int>{};
  final List<int> _selected = <int>[];
  final Map<int, Timer> _flashTimers = <int, Timer>{};
  final Set<int> _heldKeys = <int>{}; // PC keyboard keys held down
  final FocusNode _focusNode = FocusNode(debugLabel: 'PianoWidget');

  int _mobileViewStart = 60;
  bool _frameManual = false;
  double _lastWidth = 0.0;
  Timer? _rollTimer;
  final List<Timer> _rollNoteTimers = <Timer>[];
  int _rollSerial = 0;

  int get _start => widget.startMidi.clamp(21, 108);
  int get _end => math.max(_start + 12, widget.endMidi).clamp(21, 108);

  /// Currently selected chord tones (sorted).
  List<int> get selectedMidis => List<int>.unmodifiable(_selected);

  /// Midis currently held down by touch fingers / mouse (multi-touch chords).
  List<int> get heldMidis {
    final out = pointerToMidi.values.toSet().toList()..sort();
    return out;
  }

  /// True when the last laid-out width triggered the 1-octave mobile viewport.
  bool get isOneOctaveActive => _isMobileOneOctave(_lastWidth);

  /// True when the mobile octave switcher bar is actually visible (at least one
  /// direction can shift).
  bool get isOctBarVisible => _geom?.showOctBar ?? false;

  /// Black-key height from the last layout (handy for compact-height tests).
  double get debugBlackKeyHeight => _geom?.blackH ?? 0.0;

  /// The midi range currently drawn on screen.
  ({int start, int end}) get visibleMidiRange {
    final r = _effectiveRange(_lastWidth);
    return (start: r.$1, end: r.$2);
  }

  /// Local-coordinate rect of [midi]'s key as last laid out (null if hidden).
  Rect? keyRect(int midi) {
    final g = _geom;
    if (g == null) return null;
    for (final k in [...g.blacks, ...g.whites]) {
      if (k.midi == midi) return k.rect;
    }
    return null;
  }

  /// A safe tap point for [midi] (lower half of white keys, middle of black keys).
  Offset? keyTapPoint(int midi) {
    final r = keyRect(midi);
    if (r == null) return null;
    return MusicTheory.isBlackKey(midi) ? r.center : Offset(r.center.dx, r.bottom - r.height * 0.18);
  }

  @override
  void initState() {
    super.initState();
    _mobileViewStart = _defaultMobileStart();
    if (widget.selectedMidis != null) _selected.addAll(widget.selectedMidis!);
    _selected.sort();
    _recenterFromProps();
  }

  @override
  void didUpdateWidget(covariant PianoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startMidi != widget.startMidi || oldWidget.endMidi != widget.endMidi) {
      final minS = _minMobileStart();
      final maxS = _maxMobileStart();
      if (_mobileViewStart < minS || _mobileViewStart > maxS) {
        _mobileViewStart = _defaultMobileStart();
      }
      _frameManual = false;
      _recenterFromProps();
    }
    if (widget.selectedMidis != null &&
        !listEquals(oldWidget.selectedMidis, widget.selectedMidis)) {
      _selected
        ..clear()
        ..addAll(widget.selectedMidis!.toSet())
        ..sort();
      if (_selected.isNotEmpty && widget.guideMidis.isEmpty) _centerMobileWindowOn(_selected);
    }
    if (!listEquals(oldWidget.guideMidis, widget.guideMidis)) {
      _frameManual = false;
      if (widget.guideMidis.isNotEmpty) _centerMobileWindowOn(widget.guideMidis);
    }
    if (!listEquals(oldWidget.highlightCorrect, widget.highlightCorrect) &&
        widget.highlightCorrect.isNotEmpty) {
      _centerMobileWindowOn(widget.highlightCorrect);
    }
    if (!widget.multiSelectMode && oldWidget.multiSelectMode) cancelHarmonyRoll();
  }

  @override
  void dispose() {
    for (final t in _flashTimers.values) {
      t.cancel();
    }
    _flashTimers.clear();
    cancelHarmonyRoll();
    _focusNode.dispose();
    super.dispose();
  }

  void _recenterFromProps() {
    if (widget.guideMidis.isNotEmpty) {
      _centerMobileWindowOn(widget.guideMidis);
    } else if (_selected.isNotEmpty) {
      _centerMobileWindowOn(_selected);
    }
  }

  // ---------------------------------------------------------------------------
  // Public imperative API
  // ---------------------------------------------------------------------------

  /// Briefly tints [midi] as pressed (e.g. demo playback) without audio.
  void flashNote(int midi, {double seconds = 0.35}) {
    if (!mounted) return;
    _flashTimers[midi]?.cancel();
    _flashTimers[midi] = Timer(Duration(milliseconds: (seconds * 1000).round()), () {
      if (!mounted) return;
      setState(() => _flashTimers.remove(midi));
    });
    setState(() {});
  }

  /// Clears the chord selection (and notifies [PianoWidget.onSelectionChanged]).
  void clearSelection() {
    cancelHarmonyRoll();
    setState(() => _selected.clear());
    widget.onSelectionChanged?.call(LinkedHashSet<int>.of(_selected));
  }

  void cancelHarmonyRoll() {
    _rollSerial++;
    _rollTimer?.cancel();
    _rollTimer = null;
    for (final t in _rollNoteTimers) {
      t.cancel();
    }
    _rollNoteTimers.clear();
  }

  /// Shifts the mobile 1-octave viewport down (`dir < 0`) or up (`dir > 0`).
  void shiftMobileOctave(int dir) {
    if (!_isMobileOneOctave(_lastWidth)) return;
    final frame = _computeChordFrame();
    if (frame.$1 >= 0) {
      _frameManual = true;
      _mobileViewStart = _snapToWhite(frame.$1, true).clamp(_minMobileStart(), _maxMobileStart());
    }
    final minS = _minMobileStart();
    final maxS = _maxMobileStart();
    var next = _mobileViewStart;
    if (dir < 0) {
      next = _snapToWhite((_mobileViewStart - 12).clamp(minS, maxS), true);
      if (next == _mobileViewStart) next = minS;
    } else if (dir > 0) {
      next = _snapToWhite((_mobileViewStart + 12).clamp(minS, maxS), false);
      if (next > maxS) next = maxS;
      if (next == _mobileViewStart) next = maxS;
    }
    next = next.clamp(minS, maxS);
    if (next != _mobileViewStart) {
      AudioEngine.instance.playSfx('tap');
    }
    setState(() => _mobileViewStart = next);
  }

  // ---------------------------------------------------------------------------
  // Mobile 1-octave framing
  // ---------------------------------------------------------------------------

  bool _isNarrow(double w) => w > 1.0 && w < PianoWidget.mobileNarrowWidth;

  bool _isMobileOneOctave(double w) =>
      widget.autoMobileOneOctave && PianoWidget.usesOneOctaveViewport(w, _start, _end);

  int _snapToWhite(int midi, bool preferDown) {
    if (!MusicTheory.isBlackKey(midi)) return midi;
    return preferDown ? midi - 1 : midi + 1;
  }

  int _minMobileStart() => _snapToWhite(_start, false).clamp(_start, _end);

  int _maxMobileStart() {
    final rawMax = math.max(_start, _end - 12);
    final snapped = _snapToWhite(rawMax, true);
    final lo = _minMobileStart();
    return snapped.clamp(lo, math.max(lo, rawMax));
  }

  int _defaultMobileStart() {
    final minS = _minMobileStart();
    final maxS = _maxMobileStart();
    for (final pref in const [60, 48, 72]) {
      if (pref >= minS && pref <= maxS && pref + 12 <= _end) return pref;
    }
    return minS;
  }

  int _countWhite(int lo, int hi) {
    var n = 0;
    for (var m = lo; m <= hi; m++) {
      if (!MusicTheory.isBlackKey(m)) n++;
    }
    return n;
  }

  List<int> _chordFrameFocus() {
    final src = widget.guideMidis.isNotEmpty
        ? widget.guideMidis
        : (widget.multiSelectMode ? _selected : const <int>[]);
    final out = <int>{};
    for (final m in src) {
      if (m >= _start && m <= _end) out.add(m);
    }
    return out.toList()..sort();
  }

  (int, int) _computeChordFrameBase() {
    const none = (-1, -1);
    final focus = _chordFrameFocus();
    final wideGuides = widget.guideMidis.length >= 3 &&
        focus.isNotEmpty &&
        (focus.first ~/ 12) != (focus.last ~/ 12);
    if (!widget.multiSelectMode && !wideGuides) return none;
    if (widget.multiSelectMode &&
        widget.guideMidis.isEmpty &&
        _countWhite(_start, _end) <= PianoWidget.chordFrameMaxWhite) {
      return (_snapToWhite(_start, false), _snapToWhite(_end, true));
    }
    int lo;
    int hi;
    if (focus.isEmpty) {
      if (_countWhite(_start, _end) <= PianoWidget.chordFrameMaxWhite) {
        return (_snapToWhite(_start, false), _snapToWhite(_end, true));
      }
      lo = _snapToWhite(_defaultMobileStart(), true).clamp(_start, _end);
      hi = lo;
    } else {
      if (focus.last - focus.first > 16) return none;
      lo = focus.first - 1;
      hi = focus.last + 1;
    }
    lo = math.max(_start, _snapToWhite(lo, true));
    hi = math.min(_end, _snapToWhite(hi, false));
    var guard = 0;
    while (_countWhite(lo, hi) < PianoWidget.chordFrameMinWhite && guard < 24) {
      guard++;
      var grew = false;
      if (guard.isOdd && hi < _end) {
        hi = math.min(_end, _snapToWhite(hi + 1, false));
        grew = true;
      } else if (lo > _start) {
        lo = math.max(_start, _snapToWhite(lo - 1, true));
        grew = true;
      } else if (hi < _end) {
        hi = math.min(_end, _snapToWhite(hi + 1, false));
        grew = true;
      }
      if (!grew) break;
    }
    if (_countWhite(lo, hi) > PianoWidget.chordFrameMaxWhite) return none;
    return (lo, hi);
  }

  (int, int) _computeChordFrame() => _frameManual ? (-1, -1) : _computeChordFrameBase();

  (int, int) _effectiveRange(double width) {
    if (!_isMobileOneOctave(width)) return (_start, _end);
    final frame = _computeChordFrame();
    if (frame.$1 >= 0) return frame;
    final vStart = _snapToWhite(_mobileViewStart, true).clamp(_minMobileStart(), _maxMobileStart());
    return (vStart, math.min(_end, vStart + 12));
  }

  void _centerMobileWindowOn(List<int> midis) {
    if ((_end - _start) <= 14 || midis.isEmpty) return;
    final minS = _minMobileStart();
    final maxS = _maxMobileStart();
    final curS = _mobileViewStart.clamp(minS, maxS);
    final curE = math.min(_end, curS + 12);
    final valid = [for (final m in midis) if (m >= _start && m <= _end) m];
    if (valid.isEmpty) return;
    var lo = valid.reduce(math.min);
    var hi = valid.reduce(math.max);
    if (lo >= curS && hi <= curE) return;
    if (hi - lo > 12) {
      lo = valid.first;
      hi = valid.first;
    }
    var chosen = -1;
    for (final c in const [60, 48, 72, 36, 84]) {
      if (c >= minS && c <= maxS && c + 12 <= _end && lo >= c && hi <= c + 12) {
        chosen = c;
        break;
      }
    }
    if (chosen < 0) {
      final centerMid = ((lo + hi) / 2).floor();
      var targetS = (centerMid - 6).clamp(minS, maxS);
      targetS = math.min(targetS, lo);
      targetS = math.max(targetS, hi - 12);
      targetS = targetS.clamp(minS, maxS);
      final dn = _snapToWhite(targetS, true).clamp(minS, maxS);
      final up = _snapToWhite(targetS, false).clamp(minS, maxS);
      if (lo >= dn && hi <= math.min(_end, dn + 12)) {
        chosen = dn;
      } else if (lo >= up && hi <= math.min(_end, up + 12)) {
        chosen = up;
      } else {
        chosen = dn;
      }
    }
    _mobileViewStart = chosen;
  }

  // ---------------------------------------------------------------------------
  // Geometry
  // ---------------------------------------------------------------------------

  _PianoGeometry _computeGeometry(Size size) {
    final narrow = _isNarrow(size.width);
    final oneOct = _isMobileOneOctave(size.width);
    final eff = _effectiveRange(size.width);
    final canPrev = oneOct && eff.$1 > _minMobileStart();
    final canNext = oneOct && eff.$2 < _end;
    final showOctBar = oneOct && (canPrev || canNext);
    final whites = <int>[
      for (var m = eff.$1; m <= eff.$2; m++)
        if (!MusicTheory.isBlackKey(m)) m
    ];
    final geom = _PianoGeometry(
      narrow: narrow,
      oneOct: oneOct,
      showOctBar: showOctBar,
      effStart: eff.$1,
      effEnd: eff.$2,
    );
    if (whites.isEmpty) return geom;

    final pad = size.width < 400 ? 4.0 : 6.0;
    final keyTop = showOctBar ? PianoWidget.mobileOctBarHeight + 2.0 : pad;
    final availW = math.max(10.0, size.width - pad * 2.0);
    final availH = math.max(10.0, size.height - keyTop - pad);
    final whiteW = availW / whites.length;
    final keyGap = whiteW < 22.0 ? 0.75 : 1.5;
    final blackW = whiteW * (narrow ? 0.66 : 0.62);
    final compactMobile = narrow && availH < 160.0;
    final blackH = availH * (compactMobile ? 0.50 : 0.58);
    geom.blackH = blackH;

    if (showOctBar) {
      final pillW = (size.width * 0.24).clamp(72.0, 88.0);
      const pillH = PianoWidget.mobileOctBarHeight - 8.0;
      geom.octPrev = Rect.fromLTWH(pad, 4.0, pillW, pillH);
      geom.octNext = Rect.fromLTWH(size.width - pad - pillW, 4.0, pillW, pillH);
      geom.octPrevHit = Rect.fromLTWH(0, 0, pillW + pad + 12.0, PianoWidget.mobileOctBarHeight + 2.0);
      geom.octNextHit = Rect.fromLTWH(
          size.width - pillW - pad - 12.0, 0, pillW + pad + 12.0, PianoWidget.mobileOctBarHeight + 2.0);
      geom.canPrev = canPrev;
      geom.canNext = canNext;
    }

    final whiteX = <int, double>{};
    for (var i = 0; i < whites.length; i++) {
      final rx = pad + i * whiteW;
      whiteX[whites[i]] = rx;
      geom.whites.add(PianoKeyRect(
        whites[i],
        Rect.fromLTWH(rx + keyGap, keyTop, math.max(4.0, whiteW - keyGap * 2.0), availH),
        false,
      ));
    }
    for (var m = eff.$1; m <= eff.$2; m++) {
      if (!MusicTheory.isBlackKey(m)) continue;
      final prevX = whiteX[m - 1];
      if (prevX == null) continue;
      geom.blacks.add(PianoKeyRect(
        m,
        Rect.fromLTWH(prevX + whiteW - blackW * 0.5, keyTop, blackW, blackH),
        true,
      ));
    }
    return geom;
  }

  int _hitTest(_PianoGeometry g, Offset pos) {
    final expandX = g.narrow ? 3.5 : 0.0;
    final expandB = g.narrow ? 5.0 : 0.0;
    var best = -1;
    var bestDist = double.infinity;
    for (final bk in g.blacks) {
      final r = bk.rect;
      final hit = Rect.fromLTRB(r.left - expandX, r.top, r.right + expandX, r.bottom + expandB);
      if (hit.contains(pos)) {
        final d = (pos.dx - r.center.dx).abs();
        if (d < bestDist) {
          bestDist = d;
          best = bk.midi;
        }
      }
    }
    if (best >= 0) return best;
    for (final wk in g.whites) {
      if (wk.rect.contains(pos)) return wk.midi;
    }
    return -1;
  }

  /// Returns true when the press landed on the mobile octave bar.
  bool _handleOctBarPress(_PianoGeometry g, Offset pos) {
    if (!g.showOctBar) return false;
    if (g.canPrev && g.octPrevHit.contains(pos)) {
      shiftMobileOctave(-1);
      return true;
    }
    if (g.canNext && g.octNextHit.contains(pos)) {
      shiftMobileOctave(1);
      return true;
    }
    return pos.dy < PianoWidget.mobileOctBarHeight;
  }

  // ---------------------------------------------------------------------------
  // Input
  // ---------------------------------------------------------------------------

  _PianoGeometry? _geom;

  void _onPointerDown(PointerDownEvent e) {
    final g = _geom;
    if (g == null) return;
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryMouseButton) return;
    if (widget.keyboardInputEnabled && !_focusNode.hasFocus) _focusNode.requestFocus();
    if (_handleOctBarPress(g, e.localPosition)) return;
    final midi = _hitTest(g, e.localPosition);
    if (midi < 0) return;
    pointerToMidi[e.pointer] = midi;
    _triggerMidi(midi);
  }

  void _onPointerMove(PointerMoveEvent e) {
    final g = _geom;
    final prev = pointerToMidi[e.pointer];
    if (g == null || prev == null) return;
    final midi = _hitTest(g, e.localPosition);
    if (midi < 0 || midi == prev) return;
    pointerToMidi[e.pointer] = midi;
    if (!widget.multiSelectMode) {
      // Finger glissando across keys in free-play / melody modes.
      if (!pointerToMidi.values.contains(prev)) widget.onNoteReleased?.call(prev);
      _triggerMidi(midi);
    } else {
      setState(() {});
    }
  }

  void _onPointerEnd(PointerEvent e) {
    final midi = pointerToMidi.remove(e.pointer);
    if (midi == null) return;
    if (!pointerToMidi.values.contains(midi)) widget.onNoteReleased?.call(midi);
    if (mounted) setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!widget.keyboardInputEnabled) return KeyEventResult.ignored;
    final midi = PianoWidget.pcKeyMap[event.logicalKey];
    if (midi == null || midi < _start || midi > _end) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      _heldKeys.add(midi);
      _triggerMidi(midi);
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      _heldKeys.remove(midi);
      widget.onNoteReleased?.call(midi);
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.handled; // swallow key repeats
  }

  void _triggerMidi(int midi) {
    _flashTimers[midi]?.cancel();
    _flashTimers[midi] = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() => _flashTimers.remove(midi));
    });
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(midi, duration: 0.85, timbre: widget.timbre, volume: 0.85);
    }
    if (widget.multiSelectMode) {
      var added = false;
      if (_selected.contains(midi)) {
        _selected.remove(midi);
      } else {
        _selected
          ..add(midi)
          ..sort();
        added = true;
      }
      if (added && _selected.length >= 2) {
        _scheduleHarmonyRoll();
      } else {
        cancelHarmonyRoll();
      }
      widget.onSelectionChanged?.call(LinkedHashSet<int>.of(_selected));
    }
    widget.onNotePressed?.call(midi);
    if (mounted) setState(() {});
  }

  /// Harmony Roll Preview: after the 2nd/3rd key is added, gently arpeggiate
  /// the growing chord. Debounced so a 3-finger press rolls once.
  void _scheduleHarmonyRoll() {
    if (!widget.harmonyRollEnabled || !widget.autoPlayAudio) return;
    cancelHarmonyRoll();
    final serial = _rollSerial;
    _rollTimer = Timer(const Duration(milliseconds: 160), () {
      if (!mounted || serial != _rollSerial) return;
      if (!widget.multiSelectMode || _selected.length < 2) return;
      final notes = List<int>.of(_selected)..sort();
      for (var i = 0; i < notes.length; i++) {
        final nm = notes[i];
        final vol = 0.42 * (0.95 - 0.06 * i).clamp(0.3, 1.0);
        if (i == 0) {
          AudioEngine.instance.playNote(nm, duration: 0.95, timbre: widget.timbre, volume: vol);
        } else {
          _rollNoteTimers.add(Timer(Duration(milliseconds: 75 * i), () {
            if (mounted && serial == _rollSerial) {
              AudioEngine.instance.playNote(nm, duration: 0.95, timbre: widget.timbre, volume: vol);
            }
          }));
        }
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.hasBoundedWidth ? constraints.maxWidth : 640.0;
      final narrow = _isNarrow(width);
      final oneOct = _isMobileOneOctave(width);
      final eff = _effectiveRange(width);
      final showOctBar = oneOct && (eff.$1 > _minMobileStart() || eff.$2 < _end);
      final minH = widget.compactGuide
          ? (showOctBar ? 116.0 : 88.0)
          : (showOctBar ? 172.0 : (narrow ? 156.0 : 140.0));
      double height;
      if (widget.height != null) {
        height = widget.height!;
      } else if (constraints.hasTightHeight) {
        height = constraints.maxHeight;
      } else {
        height = widget.compactGuide
            ? (showOctBar ? 132.0 : 108.0)
            : (showOctBar ? 196.0 : (narrow ? 176.0 : 200.0));
      }
      height = math.max(height, math.min(minH, constraints.maxHeight));
      height = constraints.constrainHeight(height);
      final size = Size(constraints.constrainWidth(width), height);
      _lastWidth = size.width;
      final geom = _computeGeometry(size);
      _geom = geom;

      final pressed = <int>{
        ..._flashTimers.keys,
        ...pointerToMidi.values,
        ..._heldKeys,
        ...widget.pressedMidis,
      };

      Widget canvas = Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerEnd,
        onPointerCancel: _onPointerEnd,
        child: GestureDetector(
          // Claim drags so parent scroll views never steal a glissando/chord.
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (_) {},
          onHorizontalDragUpdate: (_) {},
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: CustomPaint(
              size: size,
              painter: _PianoPainter(
                geom: geom,
                colorKeys: widget.colorKeys,
                showLabels: widget.showLabels,
                guides: widget.guideMidis.toSet(),
                selected: _selected.toSet(),
                pressed: pressed,
                correct: widget.highlightCorrect.toSet(),
                wrong: widget.highlightWrong.toSet(),
                fingerHints: {
                  for (final e in widget.fingerHints.entries)
                    if ('${e.value}'.trim().isNotEmpty) e.key: '${e.value}'.trim()
                },
              ),
            ),
          ),
        ),
      );
      if (widget.keyboardInputEnabled) {
        canvas = Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _onKey,
          child: canvas,
        );
      }
      return Semantics(
        label: 'Piano keyboard ${MusicTheory.midiToFullName(geom.effStart)} to '
            '${MusicTheory.midiToFullName(geom.effEnd)}',
        child: SizedBox(width: size.width, height: size.height, child: canvas),
      );
    });
  }
}

class _PianoGeometry {
  _PianoGeometry({
    required this.narrow,
    required this.oneOct,
    required this.showOctBar,
    required this.effStart,
    required this.effEnd,
  });

  final bool narrow;
  final bool oneOct;
  final bool showOctBar;
  final int effStart;
  final int effEnd;
  double blackH = 0.0;
  final List<PianoKeyRect> whites = <PianoKeyRect>[];
  final List<PianoKeyRect> blacks = <PianoKeyRect>[];
  Rect octPrev = Rect.zero;
  Rect octNext = Rect.zero;
  Rect octPrevHit = Rect.zero;
  Rect octNextHit = Rect.zero;
  bool canPrev = false;
  bool canNext = false;
}

class _PianoPainter extends CustomPainter {
  _PianoPainter({
    required this.geom,
    required this.colorKeys,
    required this.showLabels,
    required this.guides,
    required this.selected,
    required this.pressed,
    required this.correct,
    required this.wrong,
    required this.fingerHints,
  });

  final _PianoGeometry geom;
  final bool colorKeys;
  final bool showLabels;
  final Set<int> guides;
  final Set<int> selected;
  final Set<int> pressed;
  final Set<int> correct;
  final Set<int> wrong;
  final Map<int, String> fingerHints;

  static const Color chassis = Color(0xFF3B2E28);
  static const Color chassisEdge = Color(0xFF261D19);
  static const Color ivory = Color(0xFFFFFDF8);
  static const Color slateInk = Color(0xFF2D3648);

  static Paint _stroke(Color col, double w) => Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    // Warm dark espresso walnut piano chassis.
    canvas.drawRect(full, Paint()..color = chassis);
    canvas.drawRect(full.deflate(1.25), _stroke(chassisEdge, 2.5));

    if (geom.showOctBar) _paintOctBar(canvas, size);
    for (final wk in geom.whites) {
      _paintWhite(canvas, wk);
    }
    for (final bk in geom.blacks) {
      _paintBlack(canvas, bk);
    }
  }

  void _paintOctBar(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(2, 2, math.max(0, size.width - 4), PianoWidget.mobileOctBarHeight - 1),
        Paint()..color = const Color(0xFF2D221D));
    canvas.drawLine(
        const Offset(2, PianoWidget.mobileOctBarHeight),
        Offset(size.width - 2, PianoWidget.mobileOctBarHeight),
        Paint()
          ..color = const Color(0xFF5A473D)
          ..strokeWidth = 1.5);
    var guideLeft = false;
    var guideRight = false;
    for (final g in guides) {
      if (g < geom.effStart) guideLeft = true;
      if (g > geom.effEnd) guideRight = true;
    }
    _paintPill(canvas, geom.octPrev, -1, geom.canPrev, guideLeft);
    _paintPill(canvas, geom.octNext, 1, geom.canNext, guideRight);
    final midX = geom.octPrev.right + 4;
    final midW = math.max(10.0, geom.octNext.left - midX - 4);
    CanvasText.paintInRect(
      canvas,
      '${MusicTheory.midiToFullName(geom.effStart)} – ${MusicTheory.midiToFullName(geom.effEnd)}',
      Rect.fromLTWH(midX, 4, midW, PianoWidget.mobileOctBarHeight - 8),
      size: 14,
      color: const Color(0xFFF8EFE0),
      display: true,
    );
  }

  /// `◀ Oct` (dir < 0) / `Oct ▶` (dir > 0) pill with a vector arrow (no glyph tofu risk).
  void _paintPill(Canvas canvas, Rect r, int dir, bool enabled, bool guideHint) {
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(9));
    final bg = enabled ? (guideHint ? UITheme.orange : const Color(0xFF5A463B)) : const Color(0xFF342822);
    final border = enabled ? (guideHint ? UITheme.yellow : const Color(0xFF876D5C)) : const Color(0xFF463730);
    canvas.drawRRect(rr, Paint()..color = bg);
    canvas.drawRRect(rr, _stroke(border, 1));
    final ink = enabled ? const Color(0xFFFFF7E8) : const Color(0xFF8A7A6E);
    const fs = 13.0;
    const triW = 7.0;
    const gap = 5.0;
    final tw = CanvasText.measure('Oct', size: fs, display: true).width;
    final total = triW + gap + tw;
    var x = r.center.dx - total / 2;
    final cy = r.center.dy;
    final tri = Path();
    if (dir < 0) {
      tri
        ..moveTo(x, cy)
        ..lineTo(x + triW, cy - 5)
        ..lineTo(x + triW, cy + 5)
        ..close();
      x += triW + gap;
      CanvasText.paintInRect(canvas, 'Oct', Rect.fromLTWH(x, r.top, tw + 1, r.height),
          size: fs, color: ink, display: true);
    } else {
      CanvasText.paintInRect(canvas, 'Oct', Rect.fromLTWH(x, r.top, tw + 1, r.height),
          size: fs, color: ink, display: true);
      final tx = x + tw + gap;
      tri
        ..moveTo(tx + triW, cy)
        ..lineTo(tx, cy - 5)
        ..lineTo(tx, cy + 5)
        ..close();
    }
    canvas.drawPath(tri, Paint()..color = ink);
  }

  void _paintWhite(Canvas canvas, PianoKeyRect wk) {
    final m = wk.midi;
    final r = wk.rect;
    final w = r.width;
    final isSel = selected.contains(m);
    final isPressed = pressed.contains(m);
    final noteCol = MusicTheory.midiToColor(m);
    var fill = ivory;
    if (correct.contains(m)) {
      fill = const Color(0xFFD5EBD7);
    } else if (wrong.contains(m)) {
      fill = const Color(0xFFF5D3D3);
    } else if (isSel) {
      fill = UITheme.lighten(noteCol, 0.52);
    } else if (isPressed) {
      fill = const Color(0xFFEFE7D6);
    }
    canvas.drawRect(r, Paint()..color = fill);
    final compactV = r.height < 145.0;
    final lipH = compactV ? 4.0 : 7.0;
    final stripH = (w < 22 || compactV) ? 5.0 : 7.0;
    final stripInset = w < 22 ? 1.0 : 3.0;
    canvas.drawRect(Rect.fromLTWH(r.left, r.bottom - lipH, w, lipH), Paint()..color = const Color(0xFFE0D5C1));
    if (colorKeys) {
      canvas.drawRect(
          Rect.fromLTWH(r.left + stripInset, r.bottom - lipH - stripH, math.max(2.0, w - stripInset * 2), stripH),
          Paint()..color = noteCol);
    }
    canvas.drawRect(r, _stroke(const Color(0xFFCBBDA6), w < 22 ? 1.0 : 1.5));
    if (isSel) {
      canvas.drawRect(r.deflate(w < 22 ? 1.5 : 2.0), _stroke(noteCol, w < 22 ? 2.5 : 3.5));
    }

    // Compute white-key label geometry first so finger badges keep a clean >= 4px gap.
    final isC = MusicTheory.posMod(m, 12) == 0;
    final bool drawLbl = showLabels && (w >= 13.0 || isC);
    String lbl = '';
    double lblFs = 12.0;
    final double lblBottom = r.bottom - (colorKeys ? lipH + stripH + (compactV ? 3.0 : 5.0) : lipH + (compactV ? 4.0 : 6.0));
    double lblTop = lblBottom;
    if (drawLbl) {
      lbl = (isC && w >= 18.0) ? MusicTheory.midiToFullName(m) : MusicTheory.midiToNoteName(m);
      if (geom.narrow) {
        lblFs = compactV ? (isC ? 12.5 : 13.5) : (isC ? 14.0 : 15.0);
      } else if (w >= 26) {
        lblFs = (w * (isC ? 0.34 : 0.38)).clamp(11.0, 15.0).floorToDouble();
      } else if (w >= 16) {
        lblFs = (w * (isC ? 0.42 : 0.48)).clamp(9.0, 12.0).floorToDouble();
      } else {
        lblFs = 8.0;
      }
      final maxW = math.max(8.0, w - 4);
      while (lblFs > 8.0 && CanvasText.measure(lbl, size: lblFs, display: true).width > maxW) {
        lblFs -= 1.0;
      }
      lblTop = lblBottom - lblFs * 1.18;
    }

    final finger = fingerHints[m];
    final guided = guides.contains(m) && !isSel;
    final double blackBottom = r.top + (geom.blackH > 0 ? geom.blackH : r.height * 0.56);
    final double corridorBottom = drawLbl ? (lblTop - 4.0) : (lblBottom - 4.0);
    final double corridorH = math.max(12.0, corridorBottom - blackBottom);
    final double dotY = (blackBottom + corridorBottom) * 0.5;
    final dotPos = Offset(r.center.dx, dotY);
    if (guided) {
      var dotR = (w * 0.24).clamp(3.6, 8.0);
      if (finger != null) {
        dotR = (w * (drawLbl ? 0.27 : 0.30)).clamp(6.5, drawLbl ? 10.0 : 11.0);
      }
      dotR = math.min(dotR, math.max(5.5, corridorH * 0.44));
      final haloR = dotR + 2.0 + (w * 0.08).clamp(0.8, 3.2);
      canvas.drawCircle(dotPos, haloR, Paint()..color = noteCol.withValues(alpha: 0.35));
      // Deepen bright warm notes slightly when carrying white finger text so
      // finger numbers stay high-contrast whether showLabels is true or false.
      final badgeFill = finger != null && noteCol.computeLuminance() > 0.38
          ? UITheme.darken(noteCol, 0.16)
          : noteCol;
      canvas.drawCircle(dotPos, dotR, Paint()..color = badgeFill);
      if (finger != null) {
        _paintFingerBadge(canvas, dotPos, dotR, finger, null, Colors.white,
            Colors.white.withValues(alpha: 0.85));
      }
    } else if (finger != null) {
      final dotR = math.min((w * 0.25).clamp(6.5, 9.5), math.max(5.5, corridorH * 0.44));
      _paintFingerBadge(canvas, dotPos, dotR, finger, const Color(0xFFFFF7E8),
          UITheme.textDark, const Color(0xFF8C7462));
    }

    if (drawLbl) {
      CanvasText.paintInRect(
        canvas,
        lbl,
        Rect.fromLTRB(r.left, lblTop, r.right, lblBottom),
        size: lblFs,
        color: isC ? UITheme.red : UITheme.textDark,
        display: true,
      );
    }
  }

  void _paintBlack(Canvas canvas, PianoKeyRect bk) {
    final m = bk.midi;
    final r = bk.rect;
    final isSel = selected.contains(m);
    final noteCol = MusicTheory.midiToColor(m);
    var fill = slateInk;
    if (correct.contains(m)) {
      fill = UITheme.green;
    } else if (wrong.contains(m)) {
      fill = UITheme.red;
    } else if (isSel) {
      fill = noteCol;
    } else if (pressed.contains(m)) {
      fill = const Color(0xFF46587A);
    }
    canvas.drawRect(r, Paint()..color = UITheme.darken(fill, 0.18));
    if (r.width > 6 && r.height > 14) {
      canvas.drawRect(Rect.fromLTWH(r.left + 1.5, r.top, r.width - 3, r.height - 8), Paint()..color = fill);
    }
    canvas.drawRect(r, _stroke(const Color(0xFF111722), r.width < 14 ? 1.0 : 1.5));

    final finger = fingerHints[m];
    if (guides.contains(m) && !isSel) {
      var dotR = (r.width * 0.28).clamp(2.8, 6.0);
      var pos = Offset(r.center.dx, r.bottom - math.max(10.0, dotR * 2.4));
      if (finger != null) {
        dotR = math.min((r.width * 0.40).clamp(5.5, 8.8), math.max(5.5, r.height * 0.26));
        pos = Offset(r.center.dx, r.bottom - dotR - 5.5);
      }
      final haloR = math.min(dotR + 1.6 + (r.width * 0.10).clamp(0.8, 2.4), r.width * 0.56);
      canvas.drawCircle(pos, haloR, Paint()..color = noteCol.withValues(alpha: 0.52));
      canvas.drawCircle(pos, dotR, Paint()..color = Colors.white);
      if (finger != null) {
        _paintFingerBadge(canvas, pos, dotR, finger, null, slateInk,
            slateInk.withValues(alpha: 0.45));
      }
    } else if (finger != null) {
      final fr = math.min((r.width * 0.40).clamp(5.5, 8.8), math.max(5.5, r.height * 0.26));
      _paintFingerBadge(canvas, Offset(r.center.dx, r.bottom - fr - 5.5), fr, finger, const Color(0xFFFFF7E8),
          UITheme.textDark, const Color(0xFF8C7462));
    }
  }

  void _paintFingerBadge(Canvas canvas, Offset c, double radius, String label, Color? fill, Color ink, Color? ring) {
    if (fill != null) canvas.drawCircle(c, radius, Paint()..color = fill);
    if (ring != null) canvas.drawCircle(c, radius, _stroke(ring, 1.25));
    final fs = (radius * 1.35).roundToDouble().clamp(9.0, 13.0);
    CanvasText.paintInRect(
      canvas,
      label,
      Rect.fromCenter(center: c, width: radius * 2 + 4, height: radius * 2),
      size: fs,
      color: ink,
      display: true,
    );
  }

  @override
  bool shouldRepaint(covariant _PianoPainter old) =>
      old.geom != geom ||
      old.colorKeys != colorKeys ||
      old.showLabels != showLabels ||
      !setEquals(old.guides, guides) ||
      !setEquals(old.selected, selected) ||
      !setEquals(old.pressed, pressed) ||
      !setEquals(old.correct, correct) ||
      !setEquals(old.wrong, wrong) ||
      !mapEquals(old.fingerHints, fingerHints);
}
