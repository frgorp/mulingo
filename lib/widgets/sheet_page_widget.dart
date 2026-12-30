import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import 'song_play_along_widget.dart';
import 'staff_widget.dart';

// ==============================================================================
// Printed-Style Multi-System Page View.
//
// Lets learners graduate from the scrolling ribbon to authentic multi-line
// printed sheet music on warm Koriko parchment (#FFFDF7):
//  - 4 bars/system on tablet/desktop, 2 bars/system on compact phones (< 560dp)
//  - 2 systems per page (3 when tall enough), auto-paginating around the
//    playhead with "Page X / Y · Bars A–B" + manual prev/next page controls
//  - Full vector engraving (Treble / Bass / Grand Staff brace, key signature on
//    every system, time signature on bar 1, measure numbers, final double
//    barline, chord symbols, rests, beamed eighths, ties incl. cross-system
//    stubs, hollow half/whole notes, dots, accidentals)
//  - Two-hand focus (`both` / `rh` / `lh`) dimming the inactive hand
//  - Tap-a-measure callback, A–B loop bracket & trouble-bar terracotta tint
//  - Zero idle Ticker frames (the ticker runs only while a hit flash decays)
// ==============================================================================

/// One system (line) of the printed page.
class SheetSystemLayout {
  SheetSystemLayout({
    required this.sysIdx,
    required this.startBar,
    required this.endBar,
    required this.sysTop,
    required this.sysH,
    required this.topTreble,
    required this.botTreble,
    required this.topBass,
    required this.botBass,
    required this.staffLeft,
    required this.staffRight,
    required this.clefCx,
    required this.ksStartX,
    required this.ksDx,
    required this.showTs,
    required this.tsCx,
    required this.bars,
  });

  final int sysIdx, startBar, endBar;
  final double sysTop, sysH, topTreble, botTreble, topBass, botBass;
  final double staffLeft, staffRight, clefCx, ksStartX, ksDx;
  final bool showTs;
  final double tsCx;
  final List<SheetBarLayout> bars;
}

/// One measure slot inside a system (also the tap target).
class SheetBarLayout {
  SheetBarLayout(this.bar, this.x0, this.x1, this.innerX0, this.innerW, this.rect);
  final int bar;
  final double x0, x1, innerX0, innerW;
  final Rect rect;
}

/// Pagination + geometry of the current page.
class SheetPageLayout {
  SheetPageLayout({
    required this.size,
    required this.clef,
    required this.isGrand,
    required this.isCompact,
    required this.bpb,
    required this.resolvedTs,
    required this.lineGap,
    required this.headerH,
    required this.barsPerSystem,
    required this.systemsPerPage,
    required this.page,
    required this.autoPage,
    required this.totalPages,
    required this.totalBars,
    required this.startBar,
    required this.endBar,
    required this.activeBar,
    required this.displayBeat,
    required this.systems,
  });

  final Size size;
  final String clef;
  final bool isGrand, isCompact;
  final int bpb;
  final String resolvedTs;
  final double lineGap, headerH;
  final int barsPerSystem, systemsPerPage, page, autoPage, totalPages, totalBars, startBar, endBar, activeBar;
  final double displayBeat;
  final List<SheetSystemLayout> systems;

  Iterable<SheetBarLayout> get allBars => systems.expand((s) => s.bars);

  int barAt(Offset pos) {
    for (final b in allBars) {
      if (b.rect.contains(pos)) return b.bar;
    }
    return -1;
  }
}

/// Immutable snapshot of what to engrave (from a controller or widget props).
class _SheetData {
  _SheetData({
    required this.events,
    required this.lhEvents,
    required this.activeIdx,
    required this.currentBeat,
    required this.beatsPerBar,
    required this.keySignature,
    required this.timeSignature,
    required this.preferFlats,
    required this.displayOctaveShift,
    required this.instrumentId,
    required this.effStage,
    required this.colorNotes,
    required this.handFocus,
    required this.loopStartBar,
    required this.loopEndBar,
    required this.troubleBars,
    required this.isRunning,
    required this.waitMode,
    required this.countInNum,
    required this.hitFlash,
  });

  final List<Map<String, dynamic>> events, lhEvents;
  final int activeIdx;
  final double currentBeat;
  final int beatsPerBar;
  final String keySignature, timeSignature;
  final bool preferFlats;
  final int displayOctaveShift;
  final String instrumentId;
  final int effStage;
  final bool colorNotes;
  final String handFocus;
  final int loopStartBar, loopEndBar;
  final Set<int> troubleBars;
  final bool isRunning, waitMode;
  final int countInNum;
  final double hitFlash;

  String get resolvedTs => NotationKit.resolveTimeSignature(timeSignature, beatsPerBar);
  int get bpb => NotationKit.resolveBeatsPerBar(timeSignature, beatsPerBar);
  String get clef => NotationKit.activeClef(instrumentId, events, lhEvents);
  bool get hasLoop => loopStartBar >= 0 && loopEndBar >= loopStartBar;
  bool inLoop(int b) => hasLoop && b >= loopStartBar && b <= loopEndBar;

  double get displayBeat {
    if (waitMode && activeIdx >= 0 && activeIdx < events.length) return NotationKit.eventBeat(events[activeIdx]);
    if (currentBeat >= 0.0) return currentBeat;
    if (activeIdx >= 0 && activeIdx < events.length) return NotationKit.eventBeat(events[activeIdx]);
    return 0.0;
  }

  int get totalBars {
    if (events.isEmpty && lhEvents.isEmpty) return 0;
    double maxEnd = 0.0;
    for (final ev in events) {
      maxEnd = math.max(maxEnd, NotationKit.eventBeat(ev) + NotationKit.eventDur(ev).abs());
    }
    for (final ev in lhEvents) {
      maxEnd = math.max(maxEnd, NotationKit.eventBeat(ev) + NotationKit.eventDur(ev).abs());
    }
    return math.max(1, (math.max(0.001, maxEnd - 0.001) / bpb).ceil());
  }

  int get activeBar => math.max(0, (math.max(0.0, displayBeat) / bpb).floor());
}

class SheetPageWidget extends StatefulWidget {
  const SheetPageWidget({
    super.key,
    this.controller,
    this.events = const [],
    this.lhEvents = const [],
    this.activeIdx = 0,
    this.currentBeat = -4.0,
    this.beatsPerBar = 4,
    this.keySignature = 'C',
    this.timeSignature = '4/4',
    this.preferFlats = false,
    this.displayOctaveShift = 0,
    this.instrumentId = MusicTheory.instrumentPiano,
    this.cueStage = 0,
    this.handFocus = 'both',
    this.loopStartBar = -1,
    this.loopEndBar = -1,
    this.troubleBars = const <int>{},
    this.isRunning = false,
    this.waitMode = false,
    this.countInNum = 0,
    this.onBarTapped,
    this.onPageChanged,
    this.showPageControls = true,
    this.compactSingleSystem = false,
    this.height,
  });

  /// When set, events / playhead / key / cue stage / hand focus / loop / count-in
  /// are read live from the shared Songbook controller (so Scroll ↔ Page View
  /// share one source of truth and the playhead repaints without rebuilds).
  final SongPlayAlongController? controller;

  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> lhEvents;
  final int activeIdx;
  final double currentBeat;
  final int beatsPerBar;
  final String keySignature;
  final String timeSignature;
  final bool preferFlats;

  /// Optional semitone shift applied to rendered Treble staff vertical positions
  /// (e.g., `+12` for Guitar 8vb Treble clef) while keeping sounding names intact.
  final int displayOctaveShift;
  final String instrumentId;

  /// 0 = Guided (colors + labels), 1 = Bridge (black ink), 2 = Sight-Read.
  final int cueStage;

  /// `both` | `rh` | `lh`.
  final String handFocus;
  final int loopStartBar;
  final int loopEndBar;

  /// 0-indexed bars highlighted with the terracotta "Practice" tint.
  final Set<int> troubleBars;
  final bool isRunning;
  final bool waitMode;
  final int countInNum;
  final ValueChanged<int>? onBarTapped;
  final ValueChanged<int>? onPageChanged;
  final bool showPageControls;

  /// When true on compact phones (`< 520dp`), caps the page to 1 system at
  /// `~170px` height so a Piano/instrument underneath stays visible on-screen.
  final bool compactSingleSystem;
  final double? height;

  static const double compactBreakpoint = 560.0;
  static const double compactOneSystemBreakpoint = 520.0;
  static const double compactMinHeight = 170.0;
  static const double singleMinHeight = 234.0;
  static const double grandMinHeight = 294.0;

  @override
  State<SheetPageWidget> createState() => SheetPageWidgetState();
}

class SheetPageWidgetState extends State<SheetPageWidget> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  final ValueNotifier<int> _pageTick = ValueNotifier<int>(0);
  int? _manualPage;
  int _lastActiveBar = -1;
  Size _lastSize = Size.zero;
  List<Map<String, dynamic>>? _srcEvents, _srcLh;
  List<Map<String, dynamic>> _normEvents = const [], _normLh = const [];

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onControllerChanged);
    _lastActiveBar = _data().activeBar;
  }

  @override
  void didUpdateWidget(covariant SheetPageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      oldWidget.controller?.detachTickDriver(this);
      widget.controller?.addListener(_onControllerChanged);
    }
    _syncActiveBar();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onControllerChanged);
    widget.controller?.detachTickDriver(this);
    _ticker.dispose();
    _pageTick.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final c = widget.controller;
    if (c == null) return;
    _syncActiveBar();
    if (c.isAnimating && !_ticker.isActive && c.attachTickDriver(this)) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final c = widget.controller;
    if (c == null) {
      _ticker.stop();
      return;
    }
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _last = elapsed;
    if (c.isTickDriver(this)) c.tick(dt);
    if (!c.isAnimating && _ticker.isActive) {
      _ticker.stop();
      c.detachTickDriver(this);
    }
  }

  /// Manual page browsing resets to follow-the-playhead once the active bar moves.
  void _syncActiveBar() {
    final ab = _data().activeBar;
    if (ab != _lastActiveBar) {
      _lastActiveBar = ab;
      if (_manualPage != null) {
        _manualPage = null;
        _pageTick.value++;
      }
    }
  }

  _SheetData _data() {
    final c = widget.controller;
    if (c != null) {
      return _SheetData(
        events: c.events,
        lhEvents: c.lhEvents,
        activeIdx: c.activeIdx,
        currentBeat: c.currentBeat,
        beatsPerBar: c.beatsPerBar,
        keySignature: c.keySignature,
        timeSignature: c.timeSignature,
        preferFlats: c.preferFlats,
        displayOctaveShift: widget.displayOctaveShift != 0 ? widget.displayOctaveShift : c.displayOctaveShift,
        instrumentId: c.instrumentId,
        effStage: c.effectiveCueStage,
        colorNotes: c.colorNotes,
        handFocus: c.handFocus,
        loopStartBar: c.loopStartBar,
        loopEndBar: c.loopEndBar,
        troubleBars: widget.troubleBars,
        isRunning: c.isRunning,
        waitMode: c.waitMode,
        countInNum: c.countInNum,
        hitFlash: c.hitFlash,
      );
    }
    if (!identical(_srcEvents, widget.events)) {
      _srcEvents = widget.events;
      _normEvents = NotationKit.normalizeEvents(widget.events);
    }
    if (!identical(_srcLh, widget.lhEvents)) {
      _srcLh = widget.lhEvents;
      _normLh = NotationKit.normalizeEvents(widget.lhEvents);
    }
    final int stage = widget.cueStage.clamp(0, 2);
    final String hf = widget.handFocus.trim().toLowerCase();
    return _SheetData(
      events: _normEvents,
      lhEvents: _normLh,
      activeIdx: widget.activeIdx,
      currentBeat: widget.currentBeat,
      beatsPerBar: widget.beatsPerBar,
      keySignature: widget.keySignature,
      timeSignature: widget.timeSignature,
      preferFlats: widget.preferFlats,
      displayOctaveShift: widget.displayOctaveShift,
      instrumentId: widget.instrumentId,
      effStage: stage,
      colorNotes: stage == 0,
      handFocus: (hf == 'rh' || hf == 'lh') ? hf : 'both',
      loopStartBar: math.min(widget.loopStartBar, widget.loopEndBar),
      loopEndBar: math.max(widget.loopStartBar, widget.loopEndBar),
      troubleBars: widget.troubleBars,
      isRunning: widget.isRunning,
      waitMode: widget.waitMode,
      countInNum: widget.countInNum,
      hitFlash: 0.0,
    );
  }

  // --- Public API ---------------------------------------------------------------------

  /// Layout of the page currently shown (null before the first layout).
  SheetPageLayout? get pageInfo => _lastSize == Size.zero
      ? null
      : _computeLayout(_data(), _lastSize, _manualPage, compactSingleSystem: widget.compactSingleSystem);

  int get currentPage => pageInfo?.page ?? 0;
  int get totalPages => pageInfo?.totalPages ?? 1;

  void goToPage(int page) {
    final info = pageInfo;
    if (info == null) return;
    final int p = page.clamp(0, info.totalPages - 1);
    if (p == info.page) return;
    _manualPage = p == info.autoPage ? null : p;
    _pageTick.value++;
    widget.onPageChanged?.call(p);
  }

  void nextPage() => goToPage(currentPage + 1);
  void prevPage() => goToPage(currentPage - 1);

  /// Returns to auto-following the playhead.
  void followPlayhead() {
    if (_manualPage == null) return;
    _manualPage = null;
    _pageTick.value++;
  }

  int barAtPosition(Offset pos) => pageInfo?.barAt(pos) ?? -1;

  void _handleTap(Offset pos) {
    final info = pageInfo;
    if (info == null) return;
    if (widget.showPageControls && info.totalPages > 1 && pos.dy <= info.headerH + 10.0) {
      final w = info.size.width;
      if (pos.dx >= w - 44.0) {
        nextPage();
        return;
      }
      if (pos.dx >= w - 88.0) {
        prevPage();
        return;
      }
    }
    final b = info.barAt(pos);
    if (b >= 0) widget.onBarTapped?.call(b);
  }

  // --- Layout calculator ----------------------------------------------------------------

  static SheetPageLayout _computeLayout(
    _SheetData d,
    Size size,
    int? manualPage, {
    bool compactSingleSystem = false,
  }) {
    final double w = size.width > 1 ? size.width : 960.0;
    final String clef = d.clef;
    final bool grand = clef == 'grand';
    final bool ultraCompact = w < SheetPageWidget.compactOneSystemBreakpoint;
    final double defaultH = (ultraCompact && (compactSingleSystem || grand))
        ? SheetPageWidget.compactMinHeight
        : (grand ? SheetPageWidget.grandMinHeight : SheetPageWidget.singleMinHeight);
    final double h = size.height > 1 ? size.height : defaultH;
    final bool compact = w < SheetPageWidget.compactBreakpoint;
    final int barsPerSys = compact ? 2 : 4;
    final int bpb = d.bpb;
    final int totalBars = math.max(1, d.totalBars);
    final int totalSystems = math.max(1, (totalBars / barsPerSys).ceil());
    int maxSys = 2;
    if (ultraCompact && (compactSingleSystem || h < (grand ? 230.0 : 195.0))) {
      maxSys = 1;
    } else if (grand ? (h >= 420.0 && totalSystems >= 3) : (h >= 264.0 && totalSystems >= 3)) {
      maxSys = 3;
    }
    final int sysPerPage = math.min(maxSys, totalSystems);
    final int barsPerPage = barsPerSys * sysPerPage;
    final int totalPages = math.max(1, (totalBars / barsPerPage).ceil());

    final double disp = d.displayBeat;
    final int activeBar = ((math.max(0.0, disp) / bpb).floor()).clamp(0, totalBars - 1);
    final int autoPage = (activeBar ~/ barsPerPage).clamp(0, totalPages - 1);
    final int page = (manualPage ?? autoPage).clamp(0, totalPages - 1);
    final int startBar = page * barsPerPage;
    final int endBar = math.min(totalBars - 1, startBar + barsPerPage - 1);
    final int visSys = math.max(1, ((endBar - startBar + 1) / barsPerSys).ceil());

    const double headerH = 28.0;
    final double padLeft = compact ? (grand ? 18.0 : 12.0) : (grand ? 24.0 : 18.0);
    final double padRight = compact ? 12.0 : 18.0;
    const double padBottom = 8.0;
    const double bodyTop = headerH + 4.0;
    final double bodyH = math.max(120.0, h - bodyTop - padBottom);
    final double slotH = bodyH / math.max(1, sysPerPage);
    final bool showLabels = d.effStage == 0;
    const double topHead = 33.0;
    final double botHead = grand ? (showLabels ? 20.0 : 12.0) : (showLabels ? 24.0 : 14.0);

    double gap;
    double between = 0.0;
    if (grand) {
      gap = (math.max(58.0, slotH - topHead - botHead) / 10.6).clamp(6.0, 9.4).toDouble();
      between = gap * 2.6;
    } else {
      gap = (math.max(32.0, slotH - topHead - botHead) / 5.2).clamp(6.8, 11.2).toDouble();
    }
    final double staffH = gap * 4.0;
    final double totalStaffH = grand ? staffH * 2.0 + between : staffH;

    final int ksCount = (MusicTheory.getKeySignatureInfo(d.keySignature)['count'] as num?)?.toInt() ?? 0;
    final double ksDx = (gap * 0.84).clamp(6.6, 10.0).toDouble();
    final String ts = d.resolvedTs;
    final bool hasTs = ts.isNotEmpty && ts.contains('/');
    final double clefCx = padLeft + math.max(10.0, gap * 1.25);
    final double ksStart = padLeft + math.max(compact ? 25.0 : 30.0, gap * 3.25);
    final double afterKs = ksCount > 0 ? ksStart + ksCount * ksDx + (gap * 0.35).clamp(3.0, 6.0) : ksStart;
    final double staffRightMax = w - padRight;

    final systems = <SheetSystemLayout>[];
    for (int s = 0; s < visSys; s++) {
      final int sStart = startBar + s * barsPerSys;
      final int sEnd = math.min(endBar, sStart + barsPerSys - 1);
      final int count = sEnd - sStart + 1;
      final double sysTop = bodyTop + s * slotH;
      final double extra = math.max(0.0, slotH - topHead - botHead - totalStaffH);
      final double topP = sysTop + topHead + extra * 0.45;
      final double botP = topP + staffH;
      final double topB = grand ? botP + between : topP;
      final double botB = grand ? topB + staffH : botP;
      final bool showTs = hasTs && sStart == 0;
      final double tsCx = afterKs + math.max(8.5, gap * 0.95);
      final double x0 = showTs ? tsCx + math.max(11.0, gap * 1.28) : afterKs + math.max(4.0, gap * 0.55);
      final double measuresW = math.max(96.0, staffRightMax - x0);
      final double barW = measuresW / barsPerSys;
      final bars = <SheetBarLayout>[];
      for (int slot = 0; slot < count; slot++) {
        final double bx0 = x0 + slot * barW;
        final double innerL = (barW * 0.12).clamp(11.0, 20.0).toDouble();
        final double innerR = (barW * 0.08).clamp(7.0, 14.0).toDouble();
        bars.add(SheetBarLayout(sStart + slot, bx0, bx0 + barW, bx0 + innerL, math.max(20.0, barW - innerL - innerR),
            Rect.fromLTWH(bx0, sysTop, barW, slotH)));
      }
      systems.add(SheetSystemLayout(
        sysIdx: s,
        startBar: sStart,
        endBar: sEnd,
        sysTop: sysTop,
        sysH: slotH,
        topTreble: topP,
        botTreble: botP,
        topBass: topB,
        botBass: botB,
        staffLeft: padLeft,
        staffRight: x0 + count * barW,
        clefCx: clefCx,
        ksStartX: ksStart,
        ksDx: ksDx,
        showTs: showTs,
        tsCx: tsCx,
        bars: bars,
      ));
    }

    return SheetPageLayout(
      size: Size(w, h),
      clef: clef,
      isGrand: grand,
      isCompact: compact,
      bpb: bpb,
      resolvedTs: ts,
      lineGap: gap,
      headerH: headerH,
      barsPerSystem: barsPerSys,
      systemsPerPage: sysPerPage,
      page: page,
      autoPage: autoPage,
      totalPages: totalPages,
      totalBars: totalBars,
      startBar: startBar,
      endBar: endBar,
      activeBar: activeBar,
      displayBeat: disp,
      systems: systems,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double w = constraints.hasBoundedWidth ? constraints.maxWidth : 960.0;
      final bool grand = _data().clef == 'grand';
      final bool ultraCompact = w < SheetPageWidget.compactOneSystemBreakpoint;
      final double fallbackH = (ultraCompact && (widget.compactSingleSystem || grand))
          ? SheetPageWidget.compactMinHeight
          : (grand ? SheetPageWidget.grandMinHeight : SheetPageWidget.singleMinHeight);
      double h = widget.height ?? fallbackH;
      if (constraints.hasBoundedHeight) h = math.min(h, constraints.maxHeight);
      _lastSize = Size(w, h);
      final repaint = widget.controller == null
          ? _pageTick
          : Listenable.merge(<Listenable>[widget.controller!, _pageTick]);
      return RepaintBoundary(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _handleTap(d.localPosition),
          child: SizedBox(
            width: w,
            height: h,
            child: CustomPaint(painter: _SheetPagePainter(this, repaint)),
          ),
        ),
      );
    });
  }
}

// ==============================================================================
// PAINTER
// ==============================================================================

class _SheetPagePainter extends CustomPainter {
  _SheetPagePainter(this.s, Listenable repaint) : super(repaint: repaint);

  final SheetPageWidgetState s;

  static const Color _ink = NotationKit.ink;
  static const Color _paper = NotationKit.paper;
  static const Color _staffLine = Color.fromRGBO(46, 54, 69, 0.66);
  static const Color _barline = Color.fromRGBO(46, 54, 69, 0.56);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 2 || size.height < 2) return;
    final d = s._data();
    final l = SheetPageWidgetState._computeLayout(d, size, s._manualPage,
        compactSingleSystem: s.widget.compactSingleSystem);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = _paper);

    // 1. Parchment header strip
    final double hh = l.headerH;
    canvas.drawRect(Rect.fromLTWH(2, 2, size.width - 4, hh - 2), Paint()..color = NotationKit.headerBg);
    NotationKit.line(canvas, Offset(2, hh), Offset(size.width - 2, hh), UITheme.borderHairline, 1.2);

    String meta = NotationKit.keySigHeader(d.keySignature);
    if (l.resolvedTs.isNotEmpty) meta += ' · ${l.resolvedTs}';
    if (l.isGrand) {
      meta += ' · ${d.handFocus == 'both' ? 'RH + LH' : (d.handFocus == 'rh' ? 'RH Focus' : 'LH Focus')}';
    } else if (!l.isCompact) {
      meta += ' · ${l.clef == 'bass' ? 'Bass Clef' : 'Treble Clef'}';
    }
    final String pageTxt = l.isCompact
        ? 'Pg ${l.page + 1}/${l.totalPages} · ${l.startBar + 1}–${l.endBar + 1}'
        : 'Page ${l.page + 1} / ${l.totalPages} · Bars ${l.startBar + 1}–${l.endBar + 1}';
    final double fs = l.isCompact ? 10 : 11;
    final bool showNav = s.widget.showPageControls && l.totalPages > 1;
    final double navW = showNav ? 88.0 : 0.0;
    final double pageW = NotationKit.textWidth(pageTxt, fs) + 6.0;
    final double baseY = hh * 0.5 + fs * 0.38 + 1;
    NotationKit.drawText(canvas, meta, 10, baseY, fs, UITheme.textDark,
        maxW: math.max(60.0, size.width - pageW - navW - 22.0));
    NotationKit.drawText(canvas, pageTxt, size.width - navW - pageW - 8.0, baseY, fs, UITheme.blueShadow,
        maxW: pageW, align: TextAlign.right);
    if (showNav) {
      _navButton(canvas, Offset(size.width - 66.0, hh * 0.5 + 1), false, l.page > 0);
      _navButton(canvas, Offset(size.width - 22.0, hh * 0.5 + 1), true, l.page < l.totalPages - 1);
    }

    if (d.events.isEmpty && d.lhEvents.isEmpty) {
      NotationKit.drawText(canvas, 'Select a song to view printed sheet music.', 0, size.height * 0.54, 14,
          UITheme.textMuted, maxW: size.width, align: TextAlign.center, bold: false);
    } else {
      final bool useColor = d.colorNotes && d.effStage == 0;
      final bool showLabels = d.effStage == 0;
      final bool hasLh = l.isGrand && d.lhEvents.isNotEmpty;
      for (final sys in l.systems) {
        _chrome(canvas, d, l, sys);
      }
      _playhead(canvas, d, l);
      final bool rhDim = hasLh && d.handFocus == 'lh';
      _stream(canvas, d, l, d.events, false, hasLh, rhDim, l.clef, useColor, showLabels && !rhDim);
      if (hasLh) {
        final bool lhDim = d.handFocus == 'rh';
        _stream(canvas, d, l, d.lhEvents, true, true, lhDim, 'bass', useColor, showLabels && d.handFocus == 'lh');
      }
      NotationKit.drawCountIn(canvas, size, d.countInNum);
    }
    canvas.restore();
    canvas.drawRect((Offset.zero & size).deflate(1.0), NotationKit.stroke(UITheme.borderSoft, 2.0));
  }

  void _navButton(Canvas canvas, Offset c, bool right, bool enabled) {
    final Color col = enabled ? UITheme.blueShadow : UITheme.borderSoft;
    canvas.drawCircle(c, 11.0, NotationKit.fill(enabled ? UITheme.skyTint : UITheme.bgSubtle));
    canvas.drawCircle(c, 11.0, NotationKit.stroke(col.withValues(alpha: 0.6), 1.2));
    final double dx = right ? 1.5 : -1.5;
    final path = Path()
      ..moveTo(c.dx - 2.5 * (right ? 1 : -1) + dx, c.dy - 5)
      ..lineTo(c.dx + 2.5 * (right ? 1 : -1) + dx, c.dy)
      ..lineTo(c.dx - 2.5 * (right ? 1 : -1) + dx, c.dy + 5);
    canvas.drawPath(path, NotationKit.stroke(col, 2.2)..strokeJoin = StrokeJoin.round);
  }

  void _microTag(Canvas canvas, double x, double y, String text, Color bg) {
    final double tw = NotationKit.textWidth(text, 8);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, tw + 7, 11), const Radius.circular(2)),
        NotationKit.fill(bg));
    NotationKit.drawText(canvas, text, x + 3.5, y + 8.6, 8, Colors.white);
  }

  void _chrome(Canvas canvas, _SheetData d, SheetPageLayout l, SheetSystemLayout sys) {
    final double gap = l.lineGap;
    final double barTop = sys.topTreble;
    final double barBot = l.isGrand ? sys.botBass : sys.botTreble;
    final double bandTop = barTop - gap * 1.15, bandBot = barBot + gap * 1.15;

    // A. Trouble-bar terracotta tint & A–B loop band
    for (final b in sys.bars) {
      final bool trouble = d.troubleBars.contains(b.bar);
      final bool inLoop = d.inLoop(b.bar);
      final double bw = b.x1 - b.x0;
      if (trouble) {
        canvas.drawRect(Rect.fromLTWH(b.x0 + 1, bandTop, bw - 2, bandBot - bandTop),
            Paint()..color = UITheme.orange.withValues(alpha: 0.14));
        NotationKit.line(canvas, Offset(b.x0 + 2, bandBot), Offset(b.x1 - 2, bandBot),
            UITheme.orange.withValues(alpha: 0.65), 2.4);
      }
      if (inLoop) {
        canvas.drawRect(Rect.fromLTWH(b.x0 + 1, bandTop, bw - 2, bandBot - bandTop),
            Paint()..color = UITheme.teal.withValues(alpha: 0.12));
        final double by = sys.sysTop + 1.5;
        NotationKit.line(canvas, Offset(b.x0, by), Offset(b.x1, by), UITheme.teal, 2.2);
        if (b.bar == d.loopStartBar) {
          NotationKit.line(canvas, Offset(b.x0 + 1, by), Offset(b.x0 + 1, by + 10), UITheme.teal, 2.2);
          _microTag(canvas, b.x0 + 4, by + 1, d.loopStartBar == d.loopEndBar ? 'LOOP A–B' : 'LOOP A', UITheme.teal);
        }
        if (b.bar == d.loopEndBar) {
          NotationKit.line(canvas, Offset(b.x1 - 1, by), Offset(b.x1 - 1, by + 10), UITheme.teal, 2.2);
          if (d.loopStartBar != d.loopEndBar) _microTag(canvas, b.x1 - 42, by + 1, 'LOOP B', UITheme.teal);
        }
      }
      if (trouble) {
        const String pt = 'Practice';
        final double pw = NotationKit.textWidth(pt, 9);
        final double px = b.x1 - pw - 6.0;
        final double py = sys.sysTop + 23.0;
        canvas.drawCircle(Offset(px - 5.5, py - 3.2), 3.0, NotationKit.fill(UITheme.orange));
        NotationKit.drawText(canvas, pt, px, py, 9, UITheme.orangeShadow);
      }
    }

    // B. Measure number
    NotationKit.drawText(canvas, '${sys.startBar + 1}', sys.staffLeft, sys.sysTop + 12, l.isCompact ? 10 : 11,
        UITheme.textMuted, maxW: 28);

    // C. Staff lines
    final double sl = sys.staffLeft, sr = sys.staffRight;
    if (l.isGrand) {
      NotationKit.line(canvas, Offset(sl, sys.topTreble), Offset(sl, sys.botBass), _ink, 2.2);
      NotationKit.drawGrandBrace(canvas, sl - 3.0, sys.topTreble, sys.botBass, UITheme.purpleShadow);
      for (int i = 0; i < 5; i++) {
        NotationKit.line(canvas, Offset(sl, sys.topTreble + i * gap), Offset(sr, sys.topTreble + i * gap), _staffLine, 1.2);
        NotationKit.line(canvas, Offset(sl, sys.topBass + i * gap), Offset(sr, sys.topBass + i * gap), _staffLine, 1.2);
      }
    } else {
      NotationKit.line(canvas, Offset(sl, sys.topTreble), Offset(sl, sys.botTreble), _ink, 2.2);
      for (int i = 0; i < 5; i++) {
        NotationKit.line(canvas, Offset(sl, sys.topTreble + i * gap), Offset(sr, sys.topTreble + i * gap), _staffLine, 1.3);
      }
    }

    // D. Clefs, key signature (every system) & time signature (bar 1 only)
    if (l.isGrand) {
      NotationKit.drawClefGlyph(canvas, sys.clefCx, sys.topTreble, gap, 'treble', 2.1, d.displayOctaveShift == 12);
      NotationKit.drawClefGlyph(canvas, sys.clefCx, sys.topBass, gap, 'bass', 2.1);
      StaffEngraving.drawKeySignature(canvas, 'treble', d.keySignature, sys.ksStartX, sys.botTreble, gap, _ink, sys.ksDx);
      StaffEngraving.drawKeySignature(canvas, 'bass', d.keySignature, sys.ksStartX, sys.botBass, gap, _ink, sys.ksDx);
      if (sys.showTs) {
        StaffEngraving.drawTimeSignature(canvas, l.resolvedTs, sys.tsCx, sys.topTreble, gap, _ink);
        StaffEngraving.drawTimeSignature(canvas, l.resolvedTs, sys.tsCx, sys.topBass, gap, _ink);
      }
    } else {
      NotationKit.drawClefGlyph(
          canvas, sys.clefCx, sys.topTreble, gap, l.clef, 2.1, l.clef == 'treble' && d.displayOctaveShift == 12);
      StaffEngraving.drawKeySignature(canvas, l.clef, d.keySignature, sys.ksStartX, sys.botTreble, gap, _ink, sys.ksDx);
      if (sys.showTs) StaffEngraving.drawTimeSignature(canvas, l.resolvedTs, sys.tsCx, sys.topTreble, gap, _ink);
    }

    // E. Barlines & final double barline
    for (final b in sys.bars) {
      if (b.bar == l.totalBars - 1) {
        NotationKit.line(canvas, Offset(b.x1 - 5, barTop), Offset(b.x1 - 5, barBot), _ink, 1.4);
        NotationKit.line(canvas, Offset(b.x1 - 1.5, barTop), Offset(b.x1 - 1.5, barBot), _ink, 3.8);
      } else {
        NotationKit.line(canvas, Offset(b.x1, barTop), Offset(b.x1, barBot), _barline, 1.5);
      }
    }
  }

  void _playhead(Canvas canvas, _SheetData d, SheetPageLayout l) {
    final double beat = math.max(0.0, l.displayBeat);
    final int target = (beat / l.bpb).floor();
    final double frac = ((beat - target * l.bpb) / l.bpb).clamp(0.0, 0.99);
    for (final sys in l.systems) {
      for (final b in sys.bars) {
        if (b.bar != target) continue;
        final double px = b.innerX0 + frac * b.innerW;
        final double top = sys.topTreble - l.lineGap * 1.1;
        final double bot = (l.isGrand ? sys.botBass : sys.botTreble) + l.lineGap * 1.1;
        canvas.drawLine(
            Offset(px, top),
            Offset(px, bot),
            Paint()
              ..color = UITheme.yellow.withValues(alpha: 0.28 + d.hitFlash * 0.42)
              ..strokeWidth = 9.0 + d.hitFlash * 6.0);
        NotationKit.line(canvas, Offset(px, top), Offset(px, bot), UITheme.orange.withValues(alpha: 0.88), 2.0);
        return;
      }
    }
  }

  void _stream(Canvas canvas, _SheetData d, SheetPageLayout l, List<Map<String, dynamic>> evs, bool isLh, bool hasLh,
      bool dimmed, String clef, bool useColor, bool showLabels) {
    if (evs.isEmpty) return;
    final double gap = l.lineGap;
    final int bpb = l.bpb;
    final barMap = <int, (SheetSystemLayout, SheetBarLayout)>{};
    for (final sys in l.systems) {
      for (final b in sys.bars) {
        barMap[b.bar] = (sys, b);
      }
    }
    final bool keyFlats = d.preferFlats || MusicTheory.getKeySignatureInfo(d.keySignature)['prefer_flats'] == true;
    final Color dimInk = Color.lerp(_ink, _paper, 0.68)!;
    final double disp = l.displayBeat;
    final items = <EngravedItem>[];
    final sysOf = <int, SheetSystemLayout>{};
    final barOf = <int, SheetBarLayout>{};

    for (int i = 0; i < evs.length; i++) {
      final ev = evs[i];
      final double eb = NotationKit.eventBeat(ev);
      final double dur = NotationKit.eventDur(ev);
      final int bIdx = (math.max(0.0, eb) / bpb).floor();
      final midis = NotationKit.eventMidis(ev);
      final bool isRest = midis.isEmpty;
      final int primary = isRest ? -1 : midis.first;
      String tClef = clef;
      if (isLh) {
        tClef = 'bass';
      } else if (l.isGrand) {
        tClef = (hasLh || isRest || primary >= 60) ? 'treble' : 'bass';
      }
      final hit = barMap[bIdx];
      final bool vis = hit != null;
      double nx = 0, tY = 0, bY = 0;
      int sysIdx = -1;
      if (hit != null) {
        final (sys, bar) = hit;
        sysIdx = sys.sysIdx;
        sysOf[i] = sys;
        barOf[i] = bar;
        final double local = (eb - bIdx * bpb).clamp(0.0, bpb - 0.01);
        nx = bar.innerX0 + (local / bpb) * bar.innerW;
        if (tClef == 'bass' && l.isGrand) {
          tY = sys.topBass;
          bY = sys.botBass;
        } else {
          tY = sys.topTreble;
          bY = sys.botTreble;
        }
      }
      final bool isHit = ev['hit'] == true;
      final bool isMissed = ev['missed'] == true;
      bool isCur = false;
      if (!dimmed) {
        isCur = !isLh
            ? (i == d.activeIdx || (d.isRunning && (eb - disp).abs() < 0.08 && !isHit))
            : ((eb - disp).abs() < 0.08 && !isHit);
      }
      final Color col = NotationKit.eventColor(
        dimmed: dimmed,
        dimInk: dimInk,
        isHit: isHit,
        isMissed: isMissed,
        isRest: isRest,
        useColor: useColor,
        primaryMidi: primary,
      );
      int step = 4;
      String name = '';
      double ny = tY + gap * 2.0;
      if (!isRest) {
        final int shift = tClef == 'treble' ? d.displayOctaveShift : 0;
        final info = MusicTheory.midiToStaffStepInKey(primary + shift,
            clef: tClef, keySig: d.keySignature, preferFlats: d.preferFlats);
        step = (info['step'] as num).toInt();
        if (shift == 0) {
          name = info['display_name'].toString();
        } else {
          final soundInfo = MusicTheory.midiToStaffStepInKey(primary,
              clef: tClef, keySig: d.keySignature, preferFlats: d.preferFlats);
          name = soundInfo['display_name'].toString();
        }
        ny = bY - step * (gap * 0.5);
      }
      items.add(EngravedItem(
        idx: i,
        ev: ev,
        beat: eb,
        dur: dur,
        nx: nx,
        ny: ny,
        visible: vis,
        isRest: isRest,
        midis: midis,
        step: step,
        dispName: name,
        clef: tClef,
        topY: tY,
        bottomY: bY,
        col: col,
        isCur: isCur,
        isHit: isHit,
        bar: bIdx,
        sysIdx: sysIdx,
      ));
    }

    final groups = NotationKit.computeBeamGroups(items, bpb, l.resolvedTs);

    // Ties (intra-system curve + cross-system / cross-page stubs)
    final double rx = gap * 0.54, ry = gap * 0.40;
    for (int i = 0; i < items.length - 1; i++) {
      final cur = items[i];
      if (!cur.tiedToNext || cur.isRest) continue;
      int n = i + 1;
      while (n < items.length && items[n].isRest) {
        n++;
      }
      if (n >= items.length) continue;
      final nxt = items[n];
      if (nxt.clef != cur.clef || (!cur.visible && !nxt.visible)) continue;
      final double dir = -cur.stemDir;
      if (cur.visible && nxt.visible && cur.sysIdx == nxt.sysIdx) {
        StaffEngraving.drawTie(canvas, Offset(cur.nx + rx * 0.55, cur.ny + dir * ry * 1.12),
            Offset(nxt.nx - rx * 0.55, nxt.ny + dir * ry * 1.12), dir, gap, cur.col);
      } else {
        if (cur.visible) {
          final double x1 = cur.nx + rx * 0.55;
          final double x2 = math.min(barOf[i]!.x1 - 1.5, x1 + gap * 2.4);
          final double y = cur.ny + dir * ry * 1.12;
          StaffEngraving.drawTie(canvas, Offset(x1, y), Offset(x2, y), dir, gap, cur.col);
        }
        if (nxt.visible) {
          final double x2 = nxt.nx - rx * 0.55;
          final double x1 = math.max(barOf[n]!.x0 + 1.5, x2 - gap * 2.2);
          final double y = nxt.ny + dir * ry * 1.12;
          StaffEngraving.drawTie(canvas, Offset(x1, y), Offset(x2, y), dir, gap, cur.col);
        }
      }
    }

    // Chord symbols, notes, rests, chords & guided labels
    final lastChordByBar = <int, String>{};
    final lastLabelEndBySys = <int, double>{};
    final double chordFs = l.isCompact ? 10 : 11;
    final double labelFs = l.isCompact ? 8.5 : 9;
    for (final it in items) {
      if (!it.visible) continue;
      final sys = sysOf[it.idx]!;
      final bar = barOf[it.idx]!;
      final ev = it.ev;
      final double nx = it.nx;
      if (!isLh) {
        final String ch = (ev['chord'] ?? '').toString();
        if (ch.isNotEmpty) {
          final String prev = lastChordByBar[it.bar] ?? '';
          if (ch != prev) {
            final double chW = NotationKit.textWidth(ch, chordFs);
            final double maxRight = d.troubleBars.contains(it.bar) ? bar.x1 - 60.0 : bar.x1 - 4.0;
            final double chX = prev.isEmpty ? bar.x0 + 5.0 : math.max(bar.x0 + 4.0, nx - 5.0);
            if (chX + chW <= maxRight) {
              lastChordByBar[it.bar] = ch;
              NotationKit.drawText(canvas, ch, chX, sys.sysTop + 23.5, chordFs,
                  dimmed ? Color.lerp(UITheme.blueShadow, _paper, 0.55)! : UITheme.blueShadow);
            }
          }
        }
      }
      NotationKit.drawEventGlyph(canvas, it,
          st: EngraveStyle.page,
          gap: gap,
          keySig: d.keySignature,
          preferFlats: d.preferFlats,
          softHalo: isLh,
          dimmed: dimmed,
          useColor: useColor,
          displayOctaveShift: d.displayOctaveShift,
          restHaloScale: 1.0,
          restHaloAlpha: 0.25);
      if (it.isRest) continue;
      if (showLabels) {
        final String txt = NotationKit.guidedNoteLabel(it, keySig: d.keySignature, keyFlats: keyFlats);
        final double lw = math.max(18.0, NotationKit.textWidth(txt, labelFs, bold: false) + 2.0);
        final double lx = (nx - lw * 0.5).clamp(bar.x0 + 1.0, math.max(bar.x0 + 1.0, bar.x1 - lw - 1.0)).toDouble();
        final double prevEnd = lastLabelEndBySys[sys.sysIdx] ?? -9999.0;
        if (lx >= prevEnd + 2.0 || it.isCur) {
          lastLabelEndBySys[sys.sysIdx] = lx + lw;
          final Color lc = it.isCur ? UITheme.orangeShadow : (it.isHit ? UITheme.greenShadow : UITheme.textMuted);
          final double botOfSys = l.isGrand ? sys.botBass : sys.botTreble;
          final double ly =
              math.min(sys.sysTop + sys.sysH - 3.5, botOfSys + gap * (l.isGrand ? 2.35 : 2.25));
          NotationKit.drawText(canvas, txt, lx, ly, labelFs, lc, maxW: lw, align: TextAlign.center, bold: false);
        }
      }
    }

    NotationKit.drawBeamGroups(canvas, items, groups, gap,
        baseLen: 2.75,
        minLen: 1.95,
        maxDy: 1.05,
        stemW: 1.8,
        beamMin: 2.6,
        beamMax: 4.2,
        fallback: dimmed ? dimInk : _ink);
  }

  @override
  bool shouldRepaint(covariant _SheetPagePainter old) => true;
}
