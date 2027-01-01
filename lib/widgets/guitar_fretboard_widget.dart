// Interactive custom-painted 6-string Guitar Fretboard & Chord Diagram.
//
// This file also hosts the shared [FrettedBoardWidget] engine reused by
// `UkuleleFretboardWidget` (4-string G-C-E-A) so both fretted instruments get
// identical gestures:
//   * Natural Swipe-to-Strum: dragging across >= 2 strings plucks each crossed
//     string live (`onNotePressed`) and fires `onStrummed(midis)` +
//     `onStrumDirection('D' | 'U')`; direction reversals start a fresh stroke.
//   * Tap a fret intersection to place/toggle a finger (`chordBuildMode`,
//     `onFretsChanged`), tap above the nut for an open string.
//   * `targetChord` / `guideFrets` ghost rings, numbered `fingerHints`,
//     amber/gold `anchorStrings` rings, open `O` / muted `X`, capo bar.
// Zero idle cost: the Ticker only runs while strings vibrate or a strum sweeps.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';

/// Interaction modes for [FrettedBoardWidget].
class FretboardMode {
  FretboardMode._();
  static const String freePlay = 'free_play';
  static const String stringFind = 'string_find';
  static const String chordBuild = 'chord_build';
  static const String diagramView = 'diagram_view';
}

/// Static per-instrument look & tuning for [FrettedBoardWidget].
@immutable
class FretboardConfig {
  const FretboardConfig({
    required this.instrumentId,
    required this.openMidis,
    required this.stringNames,
    required this.chordTable,
    required this.timbre,
    required this.woodColor,
    required this.woodEdge,
    required this.woodGrain,
    required this.inlayFrets,
    required this.inlayColor,
    required this.nutColor,
    required this.fretWireColor,
    required this.accent,
    required this.diagramDotColor,
    required this.stringThickness,
    required this.stringColors,
    required this.guitarSizing,
    required this.woodSideExtra,
    required this.stringHitFrac,
    required this.pluckDuration,
    required this.strumDuration,
    required this.strumStep,
    required this.sweepSpeed,
  });

  final String instrumentId;
  final List<int> openMidis;
  final List<String> stringNames;
  final Map<String, Map<String, dynamic>> chordTable;
  final String timbre;
  final Color woodColor;
  final Color woodEdge;
  final Color woodGrain;
  final List<int> inlayFrets;
  final Color inlayColor;
  final Color nutColor;
  final Color fretWireColor;
  final Color accent;
  final Color diagramDotColor;
  final List<double> stringThickness;
  final List<Color> stringColors;
  final bool guitarSizing;
  final double woodSideExtra;
  final double stringHitFrac;
  final double pluckDuration;
  final double strumDuration;
  final double strumStep;
  final double sweepSpeed;

  int get numStrings => openMidis.length;

  /// Warm storybook cedar/walnut 6-string guitar (E-A-D-G-B-e).
  static const FretboardConfig guitar = FretboardConfig(
    instrumentId: 'guitar',
    openMidis: MusicTheory.guitarOpenMidi,
    stringNames: MusicTheory.guitarStringNames,
    chordTable: MusicTheory.guitarChords,
    timbre: 'guitar',
    woodColor: Color(0xFF5D3A24),
    woodEdge: Color(0xFF3E2516),
    woodGrain: Color(0xFF6A4430),
    inlayFrets: [3, 5, 7, 9, 12],
    inlayColor: Color(0x73EADBC8),
    nutColor: Color(0xFFF5EFE6),
    fretWireColor: Color(0xFFC9D1DC),
    accent: UITheme.orange,
    diagramDotColor: UITheme.blue,
    stringThickness: [3.8, 3.36, 2.92, 2.48, 2.04, 1.6],
    stringColors: [
      Color(0xFFE6C07B),
      Color(0xFFE6C07B),
      Color(0xFFE6C07B),
      Color(0xFFDCE3ED),
      Color(0xFFDCE3ED),
      Color(0xFFDCE3ED),
    ],
    guitarSizing: true,
    woodSideExtra: 10.0,
    stringHitFrac: 0.52,
    pluckDuration: 1.4,
    strumDuration: 1.6,
    strumStep: 0.022,
    sweepSpeed: 4.5,
  );

  /// Warm Hawaiian koa 4-string re-entrant ukulele (G-C-E-A).
  static const FretboardConfig ukulele = FretboardConfig(
    instrumentId: 'ukulele',
    openMidis: MusicTheory.ukuleleOpenMidi,
    stringNames: MusicTheory.ukuleleStringNames,
    chordTable: MusicTheory.ukuleleChords,
    timbre: 'ukulele',
    woodColor: Color(0xFF8A4E2A),
    woodEdge: Color(0xFF5A3018),
    woodGrain: Color(0xFF965A34),
    inlayFrets: [3, 5, 7, 10, 12],
    inlayColor: Color(0x8CFFF4DE),
    nutColor: Color(0xFFFFF7EA),
    fretWireColor: Color(0xFFDCE4F0),
    accent: UITheme.teal,
    diagramDotColor: UITheme.teal,
    stringThickness: [2.2, 3.0, 2.2, 2.2],
    stringColors: [Color(0xFFF2F7FF), Color(0xFFF2F7FF), Color(0xFFF2F7FF), Color(0xFFF2F7FF)],
    guitarSizing: false,
    woodSideExtra: 12.0,
    stringHitFrac: 0.55,
    pluckDuration: 1.2,
    strumDuration: 1.35,
    strumStep: 0.018,
    sweepSpeed: 5.0,
  );
}

/// Shared fretted-instrument engine (use [GuitarFretboardWidget] /
/// `UkuleleFretboardWidget`).
class FrettedBoardWidget extends StatefulWidget {
  const FrettedBoardWidget({
    super.key,
    required this.config,
    this.mode = FretboardMode.freePlay,
    this.chordBuildMode = false,
    this.targetChord,
    this.frets,
    this.guideFrets,
    this.guideMidi,
    this.guideMidis = const <int>[],
    this.fingerHints,
    this.anchorStrings = const <int>{},
    this.capoFret = 0,
    this.startFret = 1,
    this.numFrets = 4,
    this.showStringNames = true,
    this.highlightString = -1,
    this.title,
    this.autoPlayAudio = true,
    this.onNotePressed,
    this.onStrummed,
    this.onStrumDirection,
    this.onFretsChanged,
    this.onStringFretTapped,
    this.height,
  });

  final FretboardConfig config;

  /// One of [FretboardMode] values.
  final String mode;

  /// Shortcut forcing [FretboardMode.chordBuild].
  final bool chordBuildMode;

  /// Chord symbol (e.g. `C`, `Am`, `G7`) loaded as the guide/diagram shape.
  final String? targetChord;

  /// Optional controlled finger placement (-1 muted, 0 open, n fretted).
  final List<int>? frets;

  /// Ghost guide frets per string (overrides [targetChord]'s shape).
  final List<int>? guideFrets;

  /// Optional single-note MIDI target highlighted in [FretboardMode.freePlay]
  /// (soft glowing circle + subtle note label on the best `(string, fret)`).
  final int? guideMidi;

  /// Optional list of scale guide MIDI notes highlighted softly in
  /// [FretboardMode.freePlay] (e.g. World Scales Guitar fretboard).
  final List<int> guideMidis;

  /// Finger numbers per string (overrides [targetChord]'s fingering).
  final List<int>? fingerHints;

  /// Strings whose finger stays planted between chords (amber/gold ring).
  final Set<int> anchorStrings;

  /// Capo position: diagram shapes stay easy, sounding pitch rises.
  final int capoFret;
  final int startFret;
  final int numFrets;
  final bool showStringNames;
  final int highlightString;

  /// Optional header (defaults to the target chord name).
  final String? title;
  final bool autoPlayAudio;

  final ValueChanged<int>? onNotePressed;
  final ValueChanged<List<int>>? onStrummed;
  final ValueChanged<String>? onStrumDirection;
  final ValueChanged<List<int>>? onFretsChanged;
  final void Function(int stringIdx, int fret, int midi)? onStringFretTapped;
  final double? height;

  static const int swipeMinStrings = 2;

  /// Finds the best `(stringIdx, fret)` matching [targetMidi] inside
  /// `[0, startFret..startFret + numFrets - 1]`, preferring open string
  /// (`fret == 0`), else the lowest fret within the visible window.
  static ({int stringIdx, int fret})? findBestGuidePosition(
    FretboardConfig cfg,
    int targetMidi, {
    int startFret = 1,
    int numFrets = 4,
    int capoFret = 0,
  }) {
    if (targetMidi < 0) return null;
    final endFret = startFret + numFrets - 1;
    ({int stringIdx, int fret})? best;
    for (var s = 0; s < cfg.numStrings; s++) {
      final f = targetMidi - cfg.openMidis[s] - capoFret;
      if (f == 0) return (stringIdx: s, fret: 0);
      if (f >= startFret && f <= endFret) {
        if (best == null || f < best.fret) {
          best = (stringIdx: s, fret: f);
        }
      }
    }
    return best;
  }

  @override
  State<FrettedBoardWidget> createState() => FrettedBoardState();
}

class FrettedBoardState extends State<FrettedBoardWidget> with SingleTickerProviderStateMixin {
  late List<int> _placed;
  List<int> _chordGuide = <int>[];
  List<int> _chordFingers = <int>[];
  final Set<int> _lockedMuted = <int>{};
  String _chordTitle = '';

  late List<double> _vib;
  double _strumAnim = -1.0;
  double _strumDir = 1.0;
  double _time = 0.0;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  // Swipe-to-strum tracking
  int? _swipePointer;
  double _swipeLastX = 0.0;
  int _swipeLastStr = -1;
  int _swipeCrossed = 0;
  String _swipeDir = '';
  bool _swipeEmitted = false;
  bool _swipeTapPending = false;
  List<int> _fretsBefore = <int>[];
  String _lastStrumDirection = '';

  Size _size = Size.zero;

  FretboardConfig get _cfg => widget.config;
  int get _n => _cfg.numStrings;
  String get _mode => widget.chordBuildMode ? FretboardMode.chordBuild : widget.mode;
  int get _startFret => widget.startFret.clamp(1, 12);
  int get _numFrets => widget.numFrets.clamp(3, 12);

  /// Current finger placement per string (-1 muted, 0 open, n fretted).
  List<int> get placedFrets => List<int>.unmodifiable(_placed);

  /// True while a finger/cursor drag is being tracked.
  bool get isSwipeActive => _swipePointer != null;

  /// `D` (low→high) or `U` (high→low) of the most recent strum.
  String get lastStrumDirection => _lastStrumDirection;

  List<int> get _guides => widget.guideFrets ?? _chordGuide;
  List<int> get _fingers => widget.fingerHints ?? _chordFingers;

  @override
  void initState() {
    super.initState();
    _placed = List<int>.filled(_n, 0);
    _vib = List<double>.filled(_n, 0.0);
    _ticker = createTicker(_onTick);
    _loadChord();
    if (widget.frets != null) _applyFrets(widget.frets!);
  }

  @override
  void didUpdateWidget(covariant FrettedBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config != widget.config) {
      _placed = List<int>.filled(_n, 0);
      _vib = List<double>.filled(_n, 0.0);
    }
    final modeChanged = (oldWidget.chordBuildMode ? FretboardMode.chordBuild : oldWidget.mode) != _mode;
    if (oldWidget.targetChord != widget.targetChord || modeChanged || oldWidget.config != widget.config) {
      _loadChord();
    }
    if (widget.frets != null && !listEquals(oldWidget.frets, widget.frets)) _applyFrets(widget.frets!);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _applyFrets(List<int> f) {
    for (var i = 0; i < _n; i++) {
      _placed[i] = i < f.length ? f[i] : 0;
    }
  }

  void _loadChord() {
    _chordGuide = <int>[];
    _chordFingers = <int>[];
    _lockedMuted.clear();
    _chordTitle = '';
    final sym = widget.targetChord;
    final chord = sym == null ? null : _cfg.chordTable[sym];
    if (chord == null) return;
    _chordTitle = '${chord['name']} ($sym)';
    final target = (chord['frets'] as List).cast<int>();
    _chordGuide = List<int>.of(target);
    _chordFingers = (chord['fingers'] as List).cast<int>().toList();
    if (widget.frets != null) return;
    if (_mode == FretboardMode.chordBuild) {
      _placed = List<int>.filled(_n, 0);
      for (var i = 0; i < _n; i++) {
        if (target[i] < 0) {
          _placed[i] = -1;
          _lockedMuted.add(i);
        }
      }
    } else {
      _placed = List<int>.of(target);
    }
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  int soundingMidi(int s, int f) => _cfg.openMidis[s] + f + widget.capoFret;

  List<int> _soundingChord({bool up = false}) {
    final order = List<int>.generate(_n, (i) => i);
    final ordered = up ? order.reversed : order;
    return [
      for (final s in ordered)
        if (_placed[s] >= 0) soundingMidi(s, _placed[s])
    ];
  }

  /// Does the current placement exactly match chord [symbol]'s shape?
  bool matchesChord(String symbol) {
    final c = _cfg.chordTable[symbol];
    if (c == null) return false;
    final target = (c['frets'] as List).cast<int>();
    for (var i = 0; i < _n; i++) {
      if (_placed[i] != target[i]) return false;
    }
    return true;
  }

  void clearFrets() {
    setState(() {
      _placed = List<int>.filled(_n, 0);
      for (final s in _lockedMuted) {
        _placed[s] = -1;
      }
    });
    widget.onFretsChanged?.call(List<int>.of(_placed));
  }

  /// Strums every sounding string (low → high) — e.g. a STRUM! button.
  void strumCurrent() {
    final midis = _soundingChord();
    for (var s = 0; s < _n; s++) {
      if (_placed[s] >= 0) _vib[s] = 0.55;
    }
    if (midis.isNotEmpty && widget.autoPlayAudio) {
      AudioEngine.instance.playChord(midis,
          duration: _cfg.strumDuration + 0.15, timbre: _cfg.timbre, strumStep: _cfg.strumStep + 0.006);
    }
    _lastStrumDirection = 'D';
    widget.onStrummed?.call(midis);
    _startSweep('D');
  }

  /// Deterministic Swipe-to-Strum (tests / programmatic strums).
  void simulateSwipeStrum(String direction) {
    final dir = direction.toUpperCase() == 'U' ? 'U' : 'D';
    final midis = _soundingChord(up: dir == 'U');
    for (var s = 0; s < _n; s++) {
      if (_placed[s] >= 0) _vib[s] = 0.75;
    }
    if (midis.isNotEmpty && widget.autoPlayAudio) {
      AudioEngine.instance.playChord(midis,
          duration: _cfg.strumDuration, timbre: _cfg.timbre, strumStep: dir == 'D' ? _cfg.strumStep : _cfg.strumStep * 0.75);
    }
    _emitStrum(dir, midis);
  }

  void _emitStrum(String dir, List<int> midis) {
    _lastStrumDirection = dir;
    _startSweep(dir);
    widget.onStrummed?.call(midis);
    widget.onStrumDirection?.call(dir);
  }

  void _startSweep(String dir) {
    _strumAnim = 0.0;
    _strumDir = dir == 'U' ? -1.0 : 1.0;
    _syncTicker();
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Animation (only while vibrating / sweeping)
  // ---------------------------------------------------------------------------

  bool get _needsAnim => _strumAnim >= 0.0 || _vib.any((v) => v > 0.0);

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
    for (var i = 0; i < _n; i++) {
      if (_vib[i] > 0) _vib[i] = math.max(0.0, _vib[i] - dt);
    }
    if (_strumAnim >= 0) {
      _strumAnim += dt * _cfg.sweepSpeed;
      if (_strumAnim > 1.2) _strumAnim = -1.0;
    }
    setState(() {});
    _syncTicker();
  }

  // ---------------------------------------------------------------------------
  // Geometry & input
  // ---------------------------------------------------------------------------

  String get _titleText => widget.title ?? _chordTitle;

  /// Local x of string [s] as last laid out.
  double stringX(int s) {
    final board = _boardRect(_size);
    return board.left + s.clamp(0, _n - 1) * board.width / (_n - 1);
  }

  /// Local centre of string [s] at [fret] (0 = open row above the nut).
  Offset fretPoint(int s, int fret) {
    final board = _boardRect(_size);
    final fretH = board.height / _numFrets;
    final y = fret <= 0 ? board.top - 16 : board.top + (fret - _startFret + 0.5) * fretH;
    return Offset(stringX(s), y);
  }

  /// Local-coordinate board rect as last laid out (handy for layout tests).
  Rect get boardRect => _boardRect(_size);

  Rect _boardRect(Size size) {
    final top = _titleText.isNotEmpty
        ? 64.0
        : (widget.capoFret > 0 ? 48.0 : 36.0);
    const bottom = 28.0;
    double w;
    if (_cfg.guitarSizing) {
      final side = (size.width * 0.14).clamp(30.0, 80.0);
      w = math.max(120.0, math.min(size.width - side * 2.0, 290.0));
    } else {
      w = (size.width * 0.55).clamp(130.0, 220.0);
    }
    final h = math.max(60.0, size.height - top - bottom);
    return Rect.fromLTWH((size.width - w) / 2, top, w, h);
  }

  int _stringAtX(double x) {
    final board = _boardRect(_size);
    final spacing = board.width / (_n - 1);
    var best = -1;
    var bestD = double.infinity;
    for (var s = 0; s < _n; s++) {
      final d = (x - (board.left + s * spacing)).abs();
      if (d < bestD && d <= spacing * _cfg.stringHitFrac) {
        bestD = d;
        best = s;
      }
    }
    return best;
  }

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryMouseButton) return;
    if (_swipePointer != null) return;
    _swipePointer = e.pointer;
    _swipeLastX = e.localPosition.dx;
    _swipeLastStr = _stringAtX(e.localPosition.dx);
    _swipeCrossed = 0;
    _swipeDir = '';
    _swipeEmitted = false;
    _fretsBefore = List<int>.of(_placed);
    if (_mode == FretboardMode.diagramView) {
      _swipeTapPending = true; // diagram cards strum on release
    } else {
      _swipeTapPending = false;
      _handleTap(e.localPosition);
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (_swipePointer != e.pointer) return;
    final pos = e.localPosition;
    final dx = pos.dx - _swipeLastX;
    if (dx.abs() < 0.5) return;
    final dir = dx > 0 ? 'D' : 'U';
    if (_swipeDir.isNotEmpty && dir != _swipeDir) {
      // Direction reversal starts a fresh stroke (natural D-U strumming).
      _swipeCrossed = 0;
      _swipeEmitted = false;
    }
    _swipeDir = dir;
    final board = _boardRect(_size);
    final spacing = board.width / (_n - 1);
    final order = List<int>.generate(_n, (i) => i);
    for (final s in (dir == 'U' ? order.reversed : order)) {
      final sx = board.left + s * spacing;
      final crossed = dir == 'D' ? (_swipeLastX < sx && sx <= pos.dx) : (pos.dx <= sx && sx < _swipeLastX);
      if (!crossed || s == _swipeLastStr) continue;
      _swipeLastStr = s;
      _swipeCrossed++;
      _pluckString(s);
    }
    _swipeLastX = pos.dx;

    if (_swipeCrossed >= FrettedBoardWidget.swipeMinStrings && !_swipeEmitted) {
      _swipeEmitted = true;
      _swipeTapPending = false;
      // Suppress the single-fret toggle from the press that started this strum.
      if ((_mode == FretboardMode.chordBuild || _mode == FretboardMode.freePlay) &&
          _fretsBefore.length == _n &&
          !listEquals(_placed, _fretsBefore)) {
        _placed = List<int>.of(_fretsBefore);
        if (_mode == FretboardMode.chordBuild) widget.onFretsChanged?.call(List<int>.of(_placed));
      }
      _emitStrum(dir, _soundingChord(up: dir == 'U'));
    }
  }

  void _onUp(PointerEvent e) {
    if (_swipePointer != e.pointer) return;
    final tapStrum = _swipeTapPending && !_swipeEmitted && _mode == FretboardMode.diagramView && e is PointerUpEvent;
    _swipePointer = null;
    _swipeLastStr = -1;
    _swipeCrossed = 0;
    _swipeDir = '';
    _swipeEmitted = false;
    _swipeTapPending = false;
    if (tapStrum) strumCurrent();
  }

  void _pluckString(int s) {
    if (s < 0 || s >= _n) return;
    final f = _placed[s];
    if (f < 0 || _lockedMuted.contains(s)) return;
    _vib[s] = 0.75;
    final midi = soundingMidi(s, f);
    if (widget.autoPlayAudio) {
      AudioEngine.instance.playNote(midi, duration: _cfg.pluckDuration, timbre: _cfg.timbre, volume: 0.82);
    }
    widget.onNotePressed?.call(midi);
    _syncTicker();
    setState(() {});
  }

  void _handleTap(Offset pos) {
    final board = _boardRect(_size);
    final fretH = board.height / _numFrets;
    final s = _stringAtX(pos.dx);
    if (s < 0) return;
    int fret;
    if (pos.dy >= board.top - 34.0 && pos.dy < board.top) {
      fret = 0;
    } else if (pos.dy >= board.top && pos.dy <= board.bottom + 8.0) {
      fret = _startFret + ((pos.dy - board.top) / fretH).floor().clamp(0, _numFrets - 1);
    } else {
      return;
    }

    void sound(int f, double dur, double vol, double vib) {
      final midi = soundingMidi(s, f);
      _vib[s] = vib;
      if (widget.autoPlayAudio) {
        AudioEngine.instance.playNote(midi, duration: dur, timbre: _cfg.timbre, volume: vol);
      }
      widget.onNotePressed?.call(midi);
    }

    if (_mode == FretboardMode.stringFind) {
      sound(fret, _cfg.pluckDuration - 0.1, 0.9, 0.5);
      widget.onStringFretTapped?.call(s, fret, soundingMidi(s, fret));
    } else if (_mode == FretboardMode.chordBuild) {
      if (_lockedMuted.contains(s)) return;
      if (fret == 0 || _placed[s] == fret) {
        _placed[s] = 0;
      } else {
        _placed[s] = fret;
      }
      sound(_placed[s], _cfg.pluckDuration - 0.4, 0.85, 0.45);
      widget.onFretsChanged?.call(List<int>.of(_placed));
    } else {
      _placed[s] = fret;
      sound(fret, _cfg.pluckDuration - 0.05, 0.9, 0.5);
      widget.onStringFretTapped?.call(s, fret, soundingMidi(s, fret));
    }
    _syncTicker();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.hasBoundedWidth ? c.maxWidth : 360.0;
      double h;
      if (widget.height != null) {
        h = widget.height!;
      } else if (c.hasTightHeight) {
        h = c.maxHeight;
      } else {
        h = 240.0;
      }
      _size = Size(c.constrainWidth(w), c.constrainHeight(h));
      final board = _boardRect(_size);
      return Semantics(
        label: '${_cfg.instrumentId} fretboard ${_titleText.isEmpty ? '' : _titleText}',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onUp,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (_) {},
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: CustomPaint(
                size: _size,
                painter: _FretboardPainter(
                  cfg: _cfg,
                  board: board,
                  mode: _mode,
                  title: _titleText,
                  placed: List<int>.of(_placed),
                  guides: _guides,
                  guideMidi: widget.guideMidi,
                  guideMidis: widget.guideMidis,
                  fingers: _fingers,
                  anchors: widget.anchorStrings,
                  capo: widget.capoFret,
                  startFret: _startFret,
                  numFrets: _numFrets,
                  showNames: widget.showStringNames,
                  highlightString: widget.highlightString,
                  vib: List<double>.of(_vib),
                  time: _time,
                  strumAnim: _strumAnim,
                  strumDir: _strumDir,
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Interactive 6-string guitar fretboard & chord diagram (E-A-D-G-B-e).
class GuitarFretboardWidget extends FrettedBoardWidget {
  const GuitarFretboardWidget({
    super.key,
    super.mode,
    super.chordBuildMode,
    super.targetChord,
    super.frets,
    super.guideFrets,
    super.guideMidi,
    super.guideMidis,
    super.fingerHints,
    super.anchorStrings,
    super.capoFret,
    super.startFret,
    super.numFrets,
    super.showStringNames,
    super.highlightString,
    super.title,
    super.autoPlayAudio,
    super.onNotePressed,
    super.onStrummed,
    super.onStrumDirection,
    super.onFretsChanged,
    super.onStringFretTapped,
    super.height,
  }) : super(config: FretboardConfig.guitar);

  static const int numStrings = 6;
}

/// State type for `GlobalKey<GuitarFretboardState>`.
typedef GuitarFretboardState = FrettedBoardState;

class _FretboardPainter extends CustomPainter {
  _FretboardPainter({
    required this.cfg,
    required this.board,
    required this.mode,
    required this.title,
    required this.placed,
    required this.guides,
    required this.guideMidi,
    required this.guideMidis,
    required this.fingers,
    required this.anchors,
    required this.capo,
    required this.startFret,
    required this.numFrets,
    required this.showNames,
    required this.highlightString,
    required this.vib,
    required this.time,
    required this.strumAnim,
    required this.strumDir,
  });

  final FretboardConfig cfg;
  final Rect board;
  final String mode;
  final String title;
  final List<int> placed;
  final List<int> guides;
  final int? guideMidi;
  final List<int> guideMidis;
  final List<int> fingers;
  final Set<int> anchors;
  final int capo;
  final int startFret;
  final int numFrets;
  final bool showNames;
  final int highlightString;
  final List<double> vib;
  final double time;
  final double strumAnim;
  final double strumDir;

  static Paint _stroke(Color col, double w) => Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.numStrings;
    final spacing = board.width / (n - 1);
    final fretH = board.height / numFrets;
    final endFret = startFret + numFrets - 1;

    // Warm cream parchment card.
    final card = Offset.zero & size;
    canvas.drawRect(card, Paint()..color = cfg.guitarSizing ? UITheme.bgSurface : UITheme.bgCard);
    canvas.drawRect(card.deflate(1), _stroke(UITheme.borderSoft, 2));

    // Fretboard wood geometry (computed early so narrow Capo badge anchoring knows wood.right).
    final wood = Rect.fromLTWH(
        board.left - cfg.woodSideExtra, board.top, board.width + cfg.woodSideExtra * 2, board.height);
    final narrowCapo = capo > 0 && (wood.right + 60.0 > size.width - 2.0);

    if (title.isNotEmpty) {
      const double titleLeft = 10.0;
      final double titleRight = narrowCapo ? (size.width - 66.0) : (size.width - 10.0);
      final double titleW = math.max(40.0, titleRight - titleLeft);
      final bool shrinkTitle = size.width < 420.0 || title.length > 26 || narrowCapo;
      CanvasText.paintInRect(
        canvas,
        title,
        Rect.fromLTWH(titleLeft, 6, titleW, 20),
        size: shrinkTitle ? 13.5 : 16.0,
        color: UITheme.textDark,
        align: narrowCapo ? TextAlign.left : TextAlign.center,
        display: true,
      );
    }

    // Fretboard wood with subtle grain.
    canvas.drawRect(wood, Paint()..color = cfg.woodColor);
    final grain = Paint()
      ..color = cfg.woodGrain
      ..strokeWidth = 1.0;
    for (var i = 1; i < 6; i++) {
      final gx = wood.left + wood.width * i / 6 + math.sin(i * 1.7) * 4;
      canvas.drawLine(Offset(gx, wood.top + 2), Offset(gx + 3, wood.bottom - 2), grain);
    }
    canvas.drawRect(wood, _stroke(cfg.woodEdge, 2));

    // Pearl inlay dots.
    final inlayR = math.min(6.5, math.max(3.5, fretH * 0.30));
    for (var rel = 0; rel < numFrets; rel++) {
      final absF = startFret + rel;
      if (!cfg.inlayFrets.contains(absF)) continue;
      final cy = board.top + (rel + 0.5) * fretH;
      if (absF == 12) {
        canvas.drawCircle(Offset(board.center.dx - spacing, cy), inlayR * 0.92, Paint()..color = cfg.inlayColor);
        canvas.drawCircle(Offset(board.center.dx + spacing, cy), inlayR * 0.92, Paint()..color = cfg.inlayColor);
      } else {
        canvas.drawCircle(Offset(board.center.dx, cy), inlayR, Paint()..color = cfg.inlayColor);
      }
    }

    // Bone nut (or brass fret wire when shifted up the neck).
    final isNut = startFret == 1;
    canvas.drawRect(Rect.fromLTWH(wood.left, board.top - 4, wood.width, isNut ? 7 : 3.5),
        Paint()..color = isNut ? cfg.nutColor : const Color(0xFFD9B36A));

    // Brass/nickel fret wires + fret numbers on the left.
    final wire = Paint()
      ..color = cfg.fretWireColor
      ..strokeWidth = 2.5;
    for (var f = 1; f <= numFrets; f++) {
      final fy = board.top + f * fretH;
      canvas.drawLine(Offset(wood.left, fy), Offset(wood.right, fy), wire);
      canvas.drawLine(Offset(wood.left, fy + 1.2), Offset(wood.right, fy + 1.2),
          Paint()
            ..color = const Color(0x55B8892E)
            ..strokeWidth = 1);
      CanvasText.paintInRect(
          canvas, '${startFret + f - 1}', Rect.fromLTWH(wood.left - 28, fy - fretH * 0.5 - 9, 22, 18),
          size: 12, color: UITheme.textMuted, display: true);
    }

    // Strings + O/X indicators + string names.
    for (var s = 0; s < n; s++) {
      final sx = board.left + s * spacing;
      final v = vib[s];
      final wobble = math.sin(time * 65.0) * v * 4.5;
      var thick = cfg.stringThickness[s];
      var col = cfg.stringColors[s];
      if (highlightString == s) {
        col = UITheme.green;
        thick += 1.5;
      } else if (v > 0.01) {
        col = UITheme.yellow;
      }
      canvas.drawLine(Offset(sx + wobble, board.top), Offset(sx - wobble * 0.5, board.bottom),
          Paint()
            ..color = col
            ..strokeWidth = thick
            ..strokeCap = StrokeCap.round);

      final topY = board.top - 16.0;
      final pf = placed[s];
      if (pf < 0) {
        final xp = Paint()
          ..color = UITheme.red
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(sx - 5.5, topY - 5.5), Offset(sx + 5.5, topY + 5.5), xp);
        canvas.drawLine(Offset(sx + 5.5, topY - 5.5), Offset(sx - 5.5, topY + 5.5), xp);
      } else if (pf == 0) {
        canvas.drawCircle(Offset(sx, topY), 6.5, _stroke(v > 0.01 ? UITheme.green : UITheme.textDark, 2.2));
      }
      if (showNames) {
        CanvasText.paintInRect(canvas, cfg.stringNames[s], Rect.fromLTWH(sx - 12, board.bottom + 6, 24, 18),
            size: 14, color: UITheme.textDark, display: true);
      }
    }

    // Capo bar across the nut.
    if (capo > 0) {
      final capoR = RRect.fromRectAndRadius(
          Rect.fromLTWH(wood.left - 4, board.top - 7, wood.width + 8, 10), const Radius.circular(5));
      canvas.drawRRect(capoR, Paint()..color = const Color(0xFF3A2D28));
      canvas.drawRRect(capoR, _stroke(UITheme.yellow, 1.5));
      final Rect pill;
      if (!narrowCapo) {
        pill = Rect.fromLTWH(wood.right + 6, board.top - 12, 54, 20);
      } else if (title.isNotEmpty) {
        pill = Rect.fromLTWH(size.width - 60, 6, 52, 20);
      } else {
        pill = Rect.fromCenter(center: Offset(size.width * 0.5, 14), width: 56, height: 18);
      }
      canvas.drawRRect(RRect.fromRectAndRadius(pill, const Radius.circular(10)), Paint()..color = UITheme.yellow);
      CanvasText.paintInRect(canvas, 'Capo $capo', pill, size: 11, color: UITheme.textDark, display: true);
    }

    final dotR = math.min(13.0, math.max(8.5, fretH * 0.46));

    // Ghost guide rings (chord-build mode) with faint finger-number hints (1/2/3/4).
    final gold = _stroke(UITheme.yellow, 3);
    if (mode == FretboardMode.chordBuild && guides.length == n) {
      final ringR = math.min(11.5, math.max(7.5, fretH * 0.42));
      for (var s = 0; s < n; s++) {
        final gf = guides[s];
        if (gf >= startFret && gf <= endFret && placed[s] != gf) {
          final c = Offset(board.left + s * spacing, board.top + (gf - startFret + 0.5) * fretH);
          canvas.drawCircle(c, ringR + 3.0, Paint()..color = cfg.accent.withValues(alpha: 0.3));
          canvas.drawCircle(c, ringR, _stroke(cfg.accent, 2.2));
          if (anchors.contains(s)) canvas.drawCircle(c, ringR + 5.0, gold);
          if (fingers.length == n && fingers[s] > 0) {
            CanvasText.paintInRect(
              canvas,
              '${fingers[s]}',
              Rect.fromCenter(center: c, width: ringR * 2, height: ringR * 2),
              size: ringR < 9.5 ? 10.0 : 11.5,
              color: Colors.white.withValues(alpha: 0.78),
              display: true,
            );
          }
        }
      }
    }

    final bool showMidiGuides = mode == FretboardMode.freePlay || mode == FretboardMode.diagramView;
    final bool isDiagram = mode == FretboardMode.diagramView;

    // Multi-note scale guide dots (free-play & read-only diagram view).
    if (showMidiGuides && guideMidis.isNotEmpty) {
      final seen = <(int, int)>{};
      for (final gm in guideMidis) {
        if (gm < 0 || gm == guideMidi) continue;
        final pos = FrettedBoardWidget.findBestGuidePosition(
          cfg,
          gm,
          startFret: startFret,
          numFrets: numFrets,
          capoFret: capo,
        );
        if (pos == null || !seen.add((pos.stringIdx, pos.fret))) continue;
        final gCol = MusicTheory.midiToColor(gm);
        final gLbl = MusicTheory.midiToNoteName(gm);
        if (pos.fret == 0) {
          final c = Offset(board.left + pos.stringIdx * spacing, board.top - 16.0);
          canvas.drawCircle(c, 8.5, Paint()..color = gCol.withValues(alpha: isDiagram ? 0.38 : 0.25));
          canvas.drawCircle(c, 8.5, _stroke(gCol, 1.8));
        } else if (placed[pos.stringIdx] != pos.fret) {
          final c = Offset(
            board.left + pos.stringIdx * spacing,
            board.top + (pos.fret - startFret + 0.5) * fretH,
          );
          final r = math.min(dotR * 0.86, 10.5);
          canvas.drawCircle(c, r, Paint()..color = gCol.withValues(alpha: isDiagram ? 0.65 : 0.34));
          canvas.drawCircle(c, r, _stroke(isDiagram ? Colors.white : gCol.withValues(alpha: 0.9), 1.8));
          CanvasText.paintInRect(
            canvas,
            gLbl,
            Rect.fromCenter(center: c, width: r * 2 + 2, height: r * 2),
            size: gLbl.length > 1 ? 8.5 : 9.5,
            color: Colors.white.withValues(alpha: 0.95),
            display: true,
          );
        }
      }
    }

    // Single-note guide circle (free-play & read-only diagram view).
    final guidePos = (showMidiGuides && guideMidi != null && guideMidi! >= 0)
        ? FrettedBoardWidget.findBestGuidePosition(
            cfg,
            guideMidi!,
            startFret: startFret,
            numFrets: numFrets,
            capoFret: capo,
          )
        : null;
    if (guidePos != null) {
      final gCol = MusicTheory.midiToColor(guideMidi!);
      final gLbl = MusicTheory.midiToNoteName(guideMidi!);
      if (guidePos.fret == 0) {
        final c = Offset(board.left + guidePos.stringIdx * spacing, board.top - 16.0);
        canvas.drawCircle(c, 13.5, Paint()..color = UITheme.yellow.withValues(alpha: 0.42));
        canvas.drawCircle(c, 10.0, Paint()..color = gCol.withValues(alpha: isDiagram ? 0.88 : 0.28));
        canvas.drawCircle(c, 10.0, _stroke(isDiagram ? Colors.white : gCol, 2.2));
        CanvasText.paintInRect(
          canvas,
          gLbl,
          Rect.fromCenter(center: c, width: 22, height: 18),
          size: gLbl.length > 1 ? 9.5 : 10.5,
          color: isDiagram ? Colors.white : UITheme.textDark,
          display: true,
        );
      } else {
        final c = Offset(
          board.left + guidePos.stringIdx * spacing,
          board.top + (guidePos.fret - startFret + 0.5) * fretH,
        );
        canvas.drawCircle(c, dotR + 4.5, Paint()..color = UITheme.yellow.withValues(alpha: 0.42));
        if (placed[guidePos.stringIdx] != guidePos.fret) {
          canvas.drawCircle(c, dotR, Paint()..color = gCol.withValues(alpha: isDiagram ? 0.92 : 0.52));
          canvas.drawCircle(c, dotR, _stroke(isDiagram ? Colors.white : const Color(0xFFFFF1C1), 2.2));
          CanvasText.paintInRect(
            canvas,
            gLbl,
            Rect.fromCenter(center: c, width: dotR * 2 + 4, height: dotR * 2),
            size: dotR < 10.5 ? (gLbl.length > 1 ? 9 : 10.5) : (gLbl.length > 1 ? 10.5 : 12),
            color: Colors.white.withValues(alpha: 0.98),
            display: true,
          );
        }
      }
    }

    // Placed finger dots.
    for (var s = 0; s < n; s++) {
      final pf = placed[s];
      if (pf < startFret || pf > endFret) continue;
      final c = Offset(board.left + s * spacing, board.top + (pf - startFret + 0.5) * fretH);
      final midi = cfg.openMidis[s] + pf;
      var dot = cfg.accent;
      if (mode == FretboardMode.diagramView) {
        dot = cfg.diagramDotColor;
      } else if (mode == FretboardMode.freePlay) {
        dot = MusicTheory.midiToColor(midi + capo);
      }
      final r = dotR;
      canvas.drawCircle(c, r, Paint()..color = dot);
      canvas.drawCircle(c, r, _stroke(Colors.white, 2));
      if (anchors.contains(s)) canvas.drawCircle(c, r + 3.5, gold);
      var finger = 0;
      if (fingers.length == n && (guides.length != n || guides[s] == pf)) finger = fingers[s];
      final label = finger > 0 ? '$finger' : MusicTheory.midiToNoteName(midi + capo);
      final lblSize = r < 10.5 ? (label.length > 1 ? 9.0 : 10.5) : (label.length > 1 ? 11.0 : 13.0);
      CanvasText.paintInRect(
        canvas,
        label,
        Rect.fromCenter(center: c, width: r * 2 + 4, height: r * 2),
        size: lblSize,
        color: Colors.white,
        display: true,
      );
    }

    // Golden strum sweep.
    if (strumAnim >= 0 && strumAnim <= 1.0) {
      final t = strumDir > 0 ? strumAnim : 1.0 - strumAnim;
      final x = wood.left + wood.width * t;
      canvas.drawLine(Offset(x, board.top), Offset(x, board.bottom),
          Paint()
            ..color = const Color(0xC0FFE64D)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(covariant _FretboardPainter o) => true;
}
