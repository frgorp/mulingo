import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/widgets/duet_timeline_widget.dart';
import 'package:mulingo/widgets/melody_composer_widget.dart';
import 'package:mulingo/widgets/pop_band_stage_widget.dart';
import 'package:mulingo/widgets/sheet_page_widget.dart';
import 'package:mulingo/widgets/song_play_along_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);

Future<void> pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(padding: const EdgeInsets.all(8), child: child),
        ),
      ),
    ),
  );
}

Future<void> pumpFrames(WidgetTester tester, int frames, {int ms = 16}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

/// 4-bar Hot-Cross-style melody with chords, eighths, a tie and a rest.
List<Map<String, dynamic>> melody({int bars = 4}) {
  final out = <Map<String, dynamic>>[];
  for (int b = 0; b < bars; b++) {
    out.addAll([
      {'midi': 64, 'beats': 1.0, 'chord': 'C', 'lyric': 'Hot'},
      {'midi': 62, 'beats': 1.0, 'chord': 'G', 'lyric': 'cross'},
      {'midi': 60, 'beats': 0.5, 'chord': 'C'},
      {'midi': 62, 'beats': 0.5, 'chord': 'C', 'tied_to_next': true},
      {'midi': 62, 'beats': 0.5, 'chord': 'C'},
      {'midi': -1, 'beats': 0.5, 'is_rest': true},
    ]);
  }
  return out;
}

List<Map<String, dynamic>> leftHand({int bars = 4}) => [
      for (int b = 0; b < bars; b++) ...[
        {
          'midis': [48, 55],
          'beats': 2.0
        },
        {'midi': 43, 'beats': 2.0},
      ],
    ];

Map<String, dynamic> voiceFrame(double midi) => {
      'detected': true,
      'midi_float': midi,
      'full_name': 'E4',
    };

const Size kSwMobile = Size(360, 740);
const Size kSwTablet = Size(1280, 800);

Future<void> swPumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [child]),
        ),
      ),
    ),
  );
}

Future<Color> swPixelAt(WidgetTester tester, Finder of, Offset p) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(of: of, matching: find.byType(RepaintBoundary)).first,
  );
  final ByteData? bytes = await tester.runAsync<ByteData?>(() async {
    final ui.Image img = await boundary.toImage(pixelRatio: 1.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    return data;
  });
  final int w = boundary.size.width.round();
  final int i = (p.dy.round() * w + p.dx.round()) * 4;
  return Color.fromARGB(bytes!.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
}

bool swClose(Color a, Color b, [double tol = 6]) =>
    ((a.r - b.r) * 255).abs() <= tol && ((a.g - b.g) * 255).abs() <= tol && ((a.b - b.b) * 255).abs() <= tol;

List<Map<String, dynamic>> swPopBars() => [
      {'chord': 'C', 'roman': 'I', 'section_name': 'Verse'},
      {'chord': 'G', 'roman': 'V', 'section_name': 'Verse'},
      {'chord': 'Am', 'roman': 'vi', 'section_name': 'Verse'},
      {'chord': 'F', 'roman': 'IV', 'section_name': 'Verse'},
      {'chord': 'Dm', 'roman': 'ii', 'section_name': 'Pre-Chorus'},
      {'chord': 'G', 'roman': 'V', 'section_name': 'Pre-Chorus'},
      {'chord': 'C', 'roman': 'I', 'section_name': 'Chorus'},
      {'chord': 'F', 'roman': 'IV', 'section_name': 'Chorus'},
    ];

void main() {
  group('SongPlayAlongWidget', () {
    for (final size in [kMobile, kTablet]) {
      testWidgets('Grand Staff parchment ↔ Twilight Vocal Lane with zero overflow at ${size.width.toInt()}',
          (tester) async {
        final c = SongPlayAlongController();
        c.setSong(events: melody(), lhEvents: leftHand(), keySignature: 'G', cultureText: 'England');
        await pumpAt(tester, size, SongPlayAlongWidget(controller: c));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(c.activeClef, 'grand');
        expect(c.isVocal, isFalse);
        expect(c.debugLastPaintedMode, 'sheet');
        // Beats are filled cumulatively from durations.
        expect(c.events[2]['beat'], 2.0);

        // Strict 3-tier policy: Voice switches to the pitch-lane-only renderer.
        c.setInstrument('voice');
        await tester.pump();
        expect(c.isVocal, isTrue);
        expect(c.debugLastPaintedMode, 'vocal');

        for (int i = 0; i < 24; i++) {
          c.feedLivePitch(voiceFrame(63.0 + (i % 6) * 0.3));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(c.pitchTrail.length, 24);
        expect(c.pitchTrail.every((p) => p.detected), isTrue);
        expect(c.voiceAlpha, greaterThan(0.5));
        expect(c.smoothVoiceMidi, inInclusiveRange(62.0, 66.0));
        expect(tester.takeException(), isNull);

        // Silence: the voice dot fades out and the ticker stops (zero idle frames).
        c.feedLivePitch({'detected': false, 'midi_float': -1.0});
        await pumpFrames(tester, 40, ms: 20);
        expect(c.voiceAlpha, 0.0);
        expect(c.isAnimating, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // ...and back to staff notation for Violin (staff + thin pitch policy).
        c.setInstrument('violin');
        await tester.pump();
        expect(c.debugLastPaintedMode, 'sheet');
        expect(c.activeClef, 'treble');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('rhythm timing pill, hit flash, loop & hand focus repaint without overflow', (tester) async {
      final c = SongPlayAlongController();
      c.setSong(events: melody(), lhEvents: leftHand(), timeSignature: '4/4');
      await pumpAt(tester, kTablet, SongPlayAlongWidget(controller: c));
      c.setPlayhead(2.0, activeIdx: 2);
      c.setLoopBars(2, 1);
      expect(c.loopStartBar, 1);
      expect(c.loopEndBar, 2);
      c.handFocus = 'LH';
      expect(c.handFocus, 'lh');
      c.handFocus = 'nonsense';
      expect(c.handFocus, 'both');
      c.setCueStage(1);
      expect(c.colorNotes, isFalse);
      expect(c.effectiveCueStage, 1);

      c.showTimingFeedback('ON BEAT!', UITheme.green);
      c.triggerHit();
      await tester.pump(const Duration(milliseconds: 16));
      expect(c.timingFeedbackLabel, 'ON BEAT!');
      expect(c.hitFlash, greaterThan(0.0));
      await pumpFrames(tester, 80, ms: 20);
      expect(c.timingFeedbackLabel, '');
      expect(c.hitFlash, 0.0);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);

      c.markHit(0);
      c.markMissed(1);
      expect(c.events[0]['hit'], isTrue);
      c.resetMarks();
      expect(c.events[0].containsKey('hit'), isFalse);
    });

    test('layout metrics follow the narrow (< 560) breakpoint', () {
      final c = SongPlayAlongController();
      c.setSong(events: melody());
      final narrow = c.layoutMetrics(const Size(344, 200));
      final wide = c.layoutMetrics(const Size(1100, 200));
      expect(narrow.isNarrow, isTrue);
      expect(narrow.leftW, 0.0);
      expect(narrow.pxPerBeat, greaterThanOrEqualTo(72.0));
      expect(wide.isNarrow, isFalse);
      expect(wide.leftW, 146.0);
      expect(wide.hitX, greaterThan(wide.trackX));
    });
  });

  group('SheetPageWidget', () {
    testWidgets('multi-page printed view with page navigation and bar tap callback', (tester) async {
      final tapped = <int>[];
      final pages = <int>[];
      final key = GlobalKey<SheetPageWidgetState>();
      await pumpAt(
        tester,
        kTablet,
        SheetPageWidget(
          key: key,
          events: melody(bars: 12),
          lhEvents: leftHand(bars: 12),
          keySignature: 'G',
          currentBeat: 0.0,
          troubleBars: const {1},
          loopStartBar: 0,
          loopEndBar: 1,
          onBarTapped: tapped.add,
          onPageChanged: pages.add,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final st = key.currentState!;
      final info = st.pageInfo!;
      expect(info.isGrand, isTrue);
      expect(info.barsPerSystem, 4);
      expect(info.systemsPerPage, 2);
      expect(info.totalBars, 12);
      expect(info.totalPages, 2);
      expect(info.page, 0);
      expect(info.startBar, 0);
      expect(info.endBar, 7);

      st.nextPage();
      await tester.pump();
      expect(st.currentPage, 1);
      expect(st.pageInfo!.startBar, 8);
      expect(pages, [1]);
      st.prevPage();
      await tester.pump();
      expect(st.currentPage, 0);

      // Tap the centre of bar 3 (index 2) on the first system.
      final bar = st.pageInfo!.allBars.firstWhere((b) => b.bar == 2);
      final origin = tester.getTopLeft(find.byType(SheetPageWidget));
      await tester.tapAt(origin + bar.rect.center);
      await tester.pump();
      expect(tapped, [2]);
      expect(st.barAtPosition(bar.rect.center), 2);

      // Header chevron advances the page.
      final size = tester.getSize(find.byType(SheetPageWidget));
      await tester.tapAt(origin + Offset(size.width - 22, 14));
      await tester.pump();
      expect(st.currentPage, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('compact phones show 2 bars per system and follow a shared controller', (tester) async {
      final c = SongPlayAlongController();
      c.setSong(events: melody(bars: 6), timeSignature: '4/4');
      final key = GlobalKey<SheetPageWidgetState>();
      await pumpAt(tester, kMobile, SheetPageWidget(key: key, controller: c, troubleBars: const {0}));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final info = key.currentState!.pageInfo!;
      expect(info.isCompact, isTrue);
      expect(info.barsPerSystem, 2);
      expect(info.isGrand, isFalse);
      expect(info.page, 0);

      // Playhead moving to bar 5 auto-paginates.
      c.setPlayhead(16.0, activeIdx: 24); // bar 5 (6 events per bar)
      await tester.pump();
      expect(key.currentState!.pageInfo!.page, 1);
      expect(key.currentState!.pageInfo!.activeBar, 4);

      // A hit flash animates via the shared controller, then the ticker sleeps.
      c.triggerHit();
      await pumpFrames(tester, 30, ms: 20);
      expect(c.hitFlash, 0.0);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty song shows the placeholder without overflow', (tester) async {
      await pumpAt(tester, kMobile, const SheetPageWidget());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('PopBandStageWidget', () {
    for (final size in [kSwMobile, kSwTablet]) {
      testWidgets('renders lead sheet + groove coach without overflow at ${size.width.toInt()}', (tester) async {
        for (final inst in [MusicTheory.instrumentGuitar, MusicTheory.instrumentPiano, MusicTheory.instrumentVoice]) {
          await swPumpAt(
            tester,
            size,
            PopBandStageWidget(
              bars: swPopBars(),
              activeBarIndex: 6,
              activeSlotIndex: 3,
              isRunning: true,
              instrumentId: inst,
              countInNum: inst == MusicTheory.instrumentVoice ? 3 : 0,
              grooveHits: 5,
            ),
          );
          expect(tester.takeException(), isNull);
          final box = tester.getSize(find.byType(PopBandStageWidget));
          expect(box.width, size.width - 24);
          expect(box.height, PopBandStageWidget.defaultHeightFor(size.width - 24));
        }
      });
    }

    test('section colors: Verse blue / Pre-Chorus purple / Chorus red', () {
      expect(PopBandStageWidget.sectionColor('Verse'), UITheme.blue);
      expect(PopBandStageWidget.sectionColor('pre-chorus'), UITheme.purple);
      expect(PopBandStageWidget.sectionColor('CHORUS'), UITheme.red);
    });

    for (final size in [kSwMobile, kSwTablet]) {
      testWidgets('active groove slot is highlighted at ${size.width.toInt()}', (tester) async {
        // island_strum slots: ['D', '', 'D', 'U', '', 'U', 'D', 'U'] -> slot 0 strums, slot 1 rests.
        Future<Color> slotColor(int active, int probe) async {
          await swPumpAt(
            tester,
            size,
            PopBandStageWidget(
              bars: swPopBars(),
              instrumentId: MusicTheory.instrumentGuitar,
              isRunning: true,
              activeSlotIndex: active,
            ),
          );
          final f = find.byType(PopBandStageWidget);
          final r = PopBandLayout.of(tester.getSize(f)).slotRect(probe);
          return swPixelAt(tester, f, Offset(r.left + 5, r.center.dy));
        }

        expect(swClose(await slotColor(0, 0), UITheme.green), isTrue, reason: 'active strum slot -> sage green');
        expect(swClose(await slotColor(1, 1), const Color(0xFFFCE8B8)), isTrue, reason: 'active rest slot -> honey');
        expect(swClose(await slotColor(3, 0), const Color(0xFFFBF0E4)), isTrue, reason: 'idle down strum');
        expect(swClose(await slotColor(0, 3), const Color(0xFFE8F2F7)), isTrue, reason: 'idle up strum');
      });
    }

    testWidgets('hit flash animates then goes idle (no idle ticker)', (tester) async {
      final key = GlobalKey<PopBandStageWidgetState>();
      await swPumpAt(tester, kSwTablet, PopBandStageWidget(key: key, bars: swPopBars(), isRunning: true));
      expect(key.currentState!.hitFlash, 0.0);
      key.currentState!.triggerHitFlash();
      await tester.pump(const Duration(milliseconds: 40));
      expect(key.currentState!.hitFlash, greaterThan(0.5));
      await tester.pump(const Duration(milliseconds: 400));
      expect(key.currentState!.hitFlash, 0.0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('DuetTimelineWidget', () {
    List<Map<String, dynamic>> lead() => [
          for (int i = 0; i < 8; i++) {'beat': i.toDouble(), 'dur': 1.0, 'label': ['E4', 'G4', 'C5', 'B4'][i % 4]},
        ];
    List<Map<String, dynamic>> chords() => [
          {'beat': 0.0, 'dur': 4.0, 'label': 'C', 'hit': true},
          {'beat': 4.0, 'dur': 4.0, 'label': 'G', 'missed': true},
        ];

    for (final size in [kSwMobile, kSwTablet]) {
      for (final parchment in [false, true]) {
        testWidgets('renders both lanes at ${size.width.toInt()} (parchment=$parchment)', (tester) async {
          for (final beat in [-2.5, 0.0, 3.4]) {
            await swPumpAt(
              tester,
              size,
              DuetTimelineWidget(
                p1Events: lead(),
                p2Events: chords(),
                p1Title: 'P1: Piano (Hard)',
                p2Title: 'P2: Ukulele (Easy)',
                p1ScoreText: '3/22',
                p2HideLabels: true,
                isRunning: true,
                currentBeat: beat,
                parchment: parchment,
              ),
            );
            expect(tester.takeException(), isNull);
          }
          await swPumpAt(tester, size,
              DuetTimelineWidget(isFreeJam: true, isRunning: true, currentBeat: 5.0, parchment: parchment));
          expect(tester.takeException(), isNull);
          final box = tester.getSize(find.byType(DuetTimelineWidget));
          expect(box.height, DuetTimelineWidget.defaultHeightFor(size.width - 24));
        });
      }
    }

    testWidgets('triggerHit flashes per player + HARMONY, then idles', (tester) async {
      final key = GlobalKey<DuetTimelineWidgetState>();
      final beat = ValueNotifier<double>(0.0);
      addTearDown(beat.dispose);
      await swPumpAt(
          tester, kSwTablet, DuetTimelineWidget(key: key, p1Events: lead(), isRunning: true, beatListenable: beat));
      key.currentState!.triggerHit(1, bothInSync: true);
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.p1HitFlash, greaterThan(0.5));
      expect(key.currentState!.p2HitFlash, 0.0);
      expect(key.currentState!.harmonyFlash, greaterThan(0.5));
      beat.value = 1.5; // scrolls without rebuilding the parent
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(key.currentState!.harmonyFlash, 0.0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('MelodyComposerWidget', () {
    Widget host(List<int> Function() get, void Function(List<int>) set,
        {bool snap = false, String ch = 'happy', List<int>? auditions, List<List<int>>? snaps}) {
      return StatefulBuilder(builder: (context, setState) {
        return MelodyComposerWidget(
          steps: get(),
          challengeId: ch,
          snapToScale: snap,
          onStepsChanged: (s) => setState(() => set(s)),
          onNoteAudition: (m) => auditions?.add(m),
          onSnapped: (a, b) => snaps?.add([a, b]),
        );
      });
    }

    Future<void> tapCell(WidgetTester tester, int numSteps, int col, int row) async {
      final f = find.byType(MelodyComposerWidget);
      final origin = tester.getTopLeft(f);
      await tester.tapAt(origin + MelodyComposerWidget.cellCenter(tester.getSize(f), numSteps, col, row));
      await tester.pump();
    }

    for (final size in [kSwMobile, kSwTablet]) {
      for (final n in [8, 16]) {
        testWidgets('tap places, moves, and toggles notes ($n steps @ ${size.width.toInt()})', (tester) async {
          var steps = MelodyComposerWidget.emptySteps(n);
          final auditions = <int>[];
          await swPumpAt(tester, size, host(() => steps, (s) => steps = s, auditions: auditions));
          expect(tester.takeException(), isNull);

          // Row 12 = C4 (bottom), row 0 = C5 (top).
          await tapCell(tester, n, 0, 12);
          expect(steps[0], 60);
          expect(auditions, [60]);
          await tapCell(tester, n, n - 1, 0);
          expect(steps[n - 1], 72);
          await tapCell(tester, n, 0, 8); // move step 0 to E4
          expect(steps[0], 64);
          await tapCell(tester, n, 0, 8); // tap again -> rest
          expect(steps[0], -1);
          expect(auditions, [60, 72, 64]);
          expect(steps.length, n);
        });
      }
    }

    testWidgets('Snap to Key snaps out-of-scale taps into the scale', (tester) async {
      var steps = MelodyComposerWidget.emptySteps(8);
      final snaps = <List<int>>[];
      await swPumpAt(tester, kSwMobile, host(() => steps, (s) => steps = s, snap: true, snaps: snaps));
      await tapCell(tester, 8, 2, 11); // C#4 (61) -> C4 (ties resolve downward)
      expect(steps[2], 60);
      expect(snaps, [
        [61, 60]
      ]);
      await tapCell(tester, 8, 3, 6); // F#4 (66) -> F4 (65)
      expect(steps[3], 65);
    });

    testWidgets('Sad minor snaps E4 -> Eb4 and leaves in-scale rows alone', (tester) async {
      var steps = MelodyComposerWidget.emptySteps(8);
      await swPumpAt(tester, kSwTablet, host(() => steps, (s) => steps = s, snap: true, ch: 'sad'));
      await tapCell(tester, 8, 0, 8); // E4 (64) not in C minor -> Eb4 (63)
      expect(steps[0], 63);
      await tapCell(tester, 8, 1, 9); // Eb4 (63) stays
      expect(steps[1], 63);
    });

    test('snapSteps / noteLabel helpers', () {
      final pcs = MelodyComposerWidget.pitchClassesFor('happy');
      expect(MelodyComposerWidget.snapSteps([61, -1, 66, 72], pcs), [60, -1, 65, 72]);
      expect(MelodyComposerWidget.noteLabel(63, preferFlats: true), 'Eb');
      expect(MelodyComposerWidget.noteLabel(63), 'D#');
    });

    testWidgets('16-step playhead + scale glow off render cleanly', (tester) async {
      await swPumpAt(
        tester,
        kSwMobile,
        const MelodyComposerWidget(
          steps: [60, 64, 67, -1, 69, 67, -1, -1, 60, 62, 64, 65, 67, 69, 71, 72],
          playheadStep: 4,
          showScaleGlow: false,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse); // no idle Ticker
    });
  });

  group('All 5 notation stages', () {
    for (final size in [kMobile, kTablet]) {
      testWidgets('stack together with zero overflow at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final piano = SongPlayAlongController();
        piano.setSong(events: melody(), lhEvents: leftHand(), keySignature: 'G');
        final voice = SongPlayAlongController(instrumentId: MusicTheory.instrumentVoice);
        voice.setSong(events: melody());
        voice.feedLivePitch(voiceFrame(64.0));
        await pumpAt(
          tester,
          size,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SongPlayAlongWidget(controller: piano),
              SongPlayAlongWidget(controller: voice),
              SheetPageWidget(controller: piano, troubleBars: const {2}),
              PopBandStageWidget(bars: swPopBars(), activeBarIndex: 1, activeSlotIndex: 2, isRunning: true),
              DuetTimelineWidget(
                  p1Events: const [
                    {'beat': 0.0, 'dur': 1.0, 'label': 'E4'},
                    {'beat': 1.0, 'dur': 1.0, 'label': 'G4'},
                  ],
                  p2Events: const [
                    {'beat': 0.0, 'dur': 4.0, 'label': 'C'},
                  ],
                  currentBeat: 0.5,
                  isRunning: true),
              MelodyComposerWidget(steps: const [60, 62, 64, -1, 67, 65, 64, 62], playheadStep: 2),
            ],
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
        expect(piano.debugLastPaintedMode, 'sheet');
        expect(voice.debugLastPaintedMode, 'vocal');
        // Let the live voice dot fade (stale mic) so no ticker outlives the test.
        await pumpFrames(tester, 40, ms: 25);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }
  });
}
