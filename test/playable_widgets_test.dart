import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/widgets/bowed_string_widget.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/otamatone_widget.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/trumpet_valve_widget.dart';
import 'package:mulingo/widgets/ukulele_fretboard_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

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
      home: Scaffold(body: child),
    ),
  );
}

/// Lets every short-lived Ticker / Timer (flashes, harmony roll) finish.
Future<void> settleShort(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget gallery(ScrollController controller) {
  return SingleChildScrollView(
    controller: controller,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PianoWidget(
          startMidi: 48,
          endMidi: 84,
          guideMidis: [60, 64, 67],
          fingerHints: {60: 1, 64: 3, 67: 5},
        ),
        const SizedBox(height: 12),
        const PianoWidget(multiSelectMode: true, selectedMidis: [60, 64], keyboardInputEnabled: true),
        const SizedBox(height: 12),
        const GuitarFretboardWidget(
          chordBuildMode: true,
          targetChord: 'C',
          anchorStrings: {1},
        ),
        const SizedBox(height: 12),
        const GuitarFretboardWidget(mode: FretboardMode.diagramView, targetChord: 'G', capoFret: 2),
        const SizedBox(height: 12),
        const UkuleleFretboardWidget(mode: FretboardMode.diagramView, targetChord: 'F'),
        const SizedBox(height: 12),
        const UkuleleFretboardWidget(chordBuildMode: true, targetChord: 'G', anchorStrings: {2}),
        const SizedBox(height: 12),
        const BowedStringWidget(instrumentId: 'violin', targetMidi: 62, liveDetected: true, liveMidiFloat: 62.2),
        const SizedBox(height: 12),
        const BowedStringWidget(instrumentId: 'cello', targetMidi: 55),
        const SizedBox(height: 12),
        const BowedStringWidget(instrumentId: 'violin', targetMidi: 83, sightReadMode: true),
        const SizedBox(height: 12),
        const WindFingeringWidget(instrumentId: 'flute', targetMidi: 74),
        const SizedBox(height: 12),
        const WindFingeringWidget(instrumentId: 'dizi', targetMidi: 81),
        const SizedBox(height: 12),
        const WindFingeringWidget(instrumentId: 'dizi', targetMidi: 74, interactiveMode: true, showFingering: false),
        const SizedBox(height: 12),
        const WindFingeringWidget(instrumentId: 'flute', targetMidi: 72, interactiveMode: true),
        const SizedBox(height: 12),
        const TrumpetValveWidget(targetMidi: 62),
        const SizedBox(height: 12),
        const TrumpetValveWidget(targetMidi: 60, mode: 'interactive', showGuide: false, hideTargetName: true),
      ],
    ),
  );
}

/// Every widget squeezed into fixed bounded heights (screen-embedding case).
Widget boundedGallery(ScrollController controller) {
  Widget box(double h, Widget child) => SizedBox(height: h, child: child);
  return SingleChildScrollView(
    controller: controller,
    child: Column(
      children: [
        box(172, const PianoWidget(startMidi: 48, endMidi: 84)),
        box(230, const GuitarFretboardWidget(targetChord: 'Am', mode: FretboardMode.diagramView)),
        box(230, const UkuleleFretboardWidget(targetChord: 'C', mode: FretboardMode.diagramView)),
        box(256, const BowedStringWidget(instrumentId: 'cello', targetMidi: 43)),
        box(200, const WindFingeringWidget(instrumentId: 'dizi', targetMidi: 70)),
        box(210, const TrumpetValveWidget(targetMidi: 70)),
        box(150, const WindFingeringWidget(instrumentId: 'flute', targetMidi: 70)),
        box(160, const TrumpetValveWidget(targetMidi: 70)),
      ],
    ),
  );
}

void main() {
  setUp(() => AudioEngine.instance.clearEventLog());

  group('Zero overflow', () {
    for (final size in const [kMobile, kTablet]) {
      testWidgets('all 6 playable widgets render cleanly at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await pumpAt(tester, size, gallery(controller));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(PianoWidget), findsNWidgets(2));
        expect(find.byType(GuitarFretboardWidget), findsNWidgets(2));
        expect(find.byType(UkuleleFretboardWidget), findsNWidgets(2));
        expect(find.byType(BowedStringWidget), findsNWidgets(3));
        expect(find.byType(WindFingeringWidget), findsNWidgets(4));
        expect(find.byType(TrumpetValveWidget), findsNWidgets(2));
        // Scroll through the whole gallery so every widget lays out & paints.
        final max = controller.position.maxScrollExtent;
        for (var f = 0.25; f <= 1.0; f += 0.25) {
          controller.jumpTo(max * f);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        expect(tester.takeException(), isNull);
        await settleShort(tester);
      });

      testWidgets('bounded embedding heights fit at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await pumpAt(tester, size, boundedGallery(controller));
        await tester.pump();
        expect(tester.takeException(), isNull);
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('PianoWidget', () {
    testWidgets('true multi-touch: 3 simultaneous fingers press a C major chord', (tester) async {
      final key = GlobalKey<PianoWidgetState>();
      final pressed = <int>[];
      final released = <int>[];
      Set<int> selection = {};
      await pumpAt(
        tester,
        kTablet,
        Center(
          child: SizedBox(
            width: 600,
            height: 180,
            child: PianoWidget(
              key: key,
              multiSelectMode: true,
              onNotePressed: pressed.add,
              onNoteReleased: released.add,
              onSelectionChanged: (s) => selection = s,
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(PianoWidget));
      final state = key.currentState!;
      expect(state.isOneOctaveActive, isFalse);

      final g1 = await tester.startGesture(origin + state.keyTapPoint(60)!, pointer: 1);
      final g2 = await tester.startGesture(origin + state.keyTapPoint(64)!, pointer: 2);
      final g3 = await tester.startGesture(origin + state.keyTapPoint(67)!, pointer: 3);
      await tester.pump();

      expect(pressed, [60, 64, 67]);
      expect(state.heldMidis, [60, 64, 67]);
      expect(state.pointerToMidi.length, 3);
      expect(selection, {60, 64, 67});
      expect(state.selectedMidis, [60, 64, 67]);

      await g1.up();
      await g2.up();
      await g3.up();
      await tester.pump();
      expect(state.heldMidis, isEmpty);
      expect(released..sort(), [60, 64, 67]);

      // Harmony roll fires once after the debounce (3 extra arpeggiated notes).
      await settleShort(tester);
      final notes = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').map((e) => e['midi']).toList();
      expect(notes.length, 6);
      expect(notes.sublist(3), [60, 64, 67]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('glissando + release in free-play mode', (tester) async {
      final key = GlobalKey<PianoWidgetState>();
      final pressed = <int>[];
      final released = <int>[];
      await pumpAt(
        tester,
        kTablet,
        Center(
          child: SizedBox(
            width: 600,
            height: 180,
            child: PianoWidget(key: key, onNotePressed: pressed.add, onNoteReleased: released.add),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(PianoWidget));
      final s = key.currentState!;
      final g = await tester.startGesture(origin + s.keyTapPoint(60)!);
      await g.moveTo(origin + s.keyTapPoint(62)!);
      await g.moveTo(origin + s.keyTapPoint(64)!);
      await g.up();
      await tester.pump();
      expect(pressed, [60, 62, 64]);
      expect(released, [60, 62, 64]);
      await settleShort(tester);
    });

    testWidgets('mobile 1-octave viewport auto-frames guides, wide chords & octave switcher', (tester) async {
      final key = GlobalKey<PianoWidgetState>();
      Widget build(List<int> guides) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              child: PianoWidget(key: key, startMidi: 48, endMidi: 84, guideMidis: guides),
            ),
          );
      expect(PianoWidget.usesOneOctaveViewport(360, 48, 84), isTrue);
      expect(PianoWidget.usesOneOctaveViewport(360, 60, 72), isFalse);
      expect(PianoWidget.usesOneOctaveViewport(800, 48, 84), isFalse);

      await pumpAt(tester, kMobile, build(const [62]));
      final s = key.currentState!;
      expect(s.isOneOctaveActive, isTrue);
      expect(s.visibleMidiRange, (start: 60, end: 72));
      // ~42dp finger-playable white keys.
      final w = s.keyRect(60)!.width;
      expect(w, greaterThan(38));
      expect(w, lessThan(48));

      // Guides above the window re-centre onto the C5 octave.
      await pumpAt(tester, kMobile, build(const [76, 79]));
      expect(s.visibleMidiRange, (start: 72, end: 84));

      // Wide chord G4-B4-D5 crosses octaves: frame widens to show every tone.
      await pumpAt(tester, kMobile, build(const [67, 71, 74]));
      final r = s.visibleMidiRange;
      expect(r.start, lessThanOrEqualTo(67));
      expect(r.end, greaterThanOrEqualTo(74));
      for (final m in const [67, 71, 74]) {
        expect(s.keyRect(m), isNotNull);
      }

      // Octave switcher: tap `◀ Oct` pill.
      await pumpAt(tester, kMobile, build(const []));
      await tester.pump();
      final before = s.visibleMidiRange;
      await tester.tapAt(tester.getTopLeft(find.byType(PianoWidget)) + const Offset(30, 18));
      await tester.pump();
      expect(s.visibleMidiRange.start, lessThan(before.start));
      expect(tester.takeException(), isNull);
    });

    testWidgets('finger hints accept int or String labels', (tester) async {
      await pumpAt(
        tester,
        kMobile,
        const Column(children: [
          PianoWidget(fingerHints: {60: 1, 64: '3', 67: 5}, guideMidis: [60, 64, 67]),
          PianoWidget(fingerHints: {61: '2'}, colorKeys: false, showLabels: false),
        ]),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact mobile height (178px) trims blackH to 0.50 and hides dead octave bar', (tester) async {
      final wideKey = GlobalKey<PianoWidgetState>();
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            height: 178,
            child: PianoWidget(
              key: wideKey,
              startMidi: 48,
              endMidi: 84,
              guideMidis: const [60, 64, 67],
              fingerHints: const {60: 1, 64: 3, 67: 5},
            ),
          ),
        ),
      );
      final ws = wideKey.currentState!;
      expect(ws.isOctBarVisible, isTrue);
      final whiteH = ws.keyRect(60)!.height;
      expect(ws.debugBlackKeyHeight / whiteH, closeTo(0.50, 0.02));
      expect(tester.takeException(), isNull);

      // When multi-select chord framing already displays the full start..end
      // range (!canPrev && !canNext), the 36px octave switcher bar is hidden.
      final fitKey = GlobalKey<PianoWidgetState>();
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            height: 178,
            child: PianoWidget(
              key: fitKey,
              startMidi: 60,
              endMidi: 76,
              multiSelectMode: true,
            ),
          ),
        ),
      );
      expect(fitKey.currentState!.isOctBarVisible, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Fretted Swipe-to-Strum', () {
    testWidgets('Guitar swipe down/up across 6 strings fires onStrummed', (tester) async {
      final key = GlobalKey<GuitarFretboardState>();
      final strums = <List<int>>[];
      final dirs = <String>[];
      final plucks = <int>[];
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            height: 260,
            child: GuitarFretboardWidget(
              key: key,
              onStrummed: strums.add,
              onStrumDirection: dirs.add,
              onNotePressed: plucks.add,
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(GuitarFretboardWidget));
      final y = key.currentState!.fretPoint(0, 2).dy;
      final g = await tester.startGesture(origin + Offset(4, y));
      for (var x = 20.0; x <= 356; x += 16) {
        await g.moveTo(origin + Offset(x, y));
      }
      await tester.pump();
      expect(strums.length, 1);
      expect(strums.single, [40, 45, 50, 55, 59, 64]);
      expect(dirs, ['D']);
      expect(plucks, [40, 45, 50, 55, 59, 64]);

      // Reverse direction in the same drag = up-strum.
      for (var x = 340.0; x >= 4; x -= 16) {
        await g.moveTo(origin + Offset(x, y));
      }
      await g.up();
      await tester.pump();
      expect(strums.length, 2);
      expect(strums.last, [64, 59, 55, 50, 45, 40]);
      expect(dirs, ['D', 'U']);
      expect(key.currentState!.lastStrumDirection, 'U');
      expect(key.currentState!.isSwipeActive, isFalse);
      await settleShort(tester);
    });

    testWidgets('Guitar chord-build taps place frets and swipe restores the shape', (tester) async {
      final key = GlobalKey<GuitarFretboardState>();
      final changes = <List<int>>[];
      final strums = <List<int>>[];
      await pumpAt(
        tester,
        kTablet,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 640,
            height: 260,
            child: GuitarFretboardWidget(
              key: key,
              chordBuildMode: true,
              targetChord: 'C',
              onFretsChanged: changes.add,
              onStrummed: strums.add,
            ),
          ),
        ),
      );
      final s = key.currentState!;
      final origin = tester.getTopLeft(find.byType(GuitarFretboardWidget));
      expect(s.placedFrets, [-1, 0, 0, 0, 0, 0]);
      await tester.tapAt(origin + s.fretPoint(1, 3));
      await tester.tapAt(origin + s.fretPoint(2, 2));
      await tester.tapAt(origin + s.fretPoint(4, 1));
      await tester.pump();
      expect(s.placedFrets, [-1, 3, 2, 0, 1, 0]);
      expect(changes.last, [-1, 3, 2, 0, 1, 0]);
      expect(s.matchesChord('C'), isTrue);
      // Muted low E stays locked.
      await tester.tapAt(origin + s.fretPoint(0, 1));
      expect(s.placedFrets.first, -1);

      // A swipe starting on a fret must not toggle it.
      final y = s.fretPoint(1, 3).dy;
      final g = await tester.startGesture(origin + Offset(s.stringX(1), y));
      for (var x = s.stringX(1) + 12; x <= s.stringX(5) + 10; x += 12) {
        await g.moveTo(origin + Offset(x, y));
      }
      await g.up();
      await tester.pump();
      expect(s.placedFrets, [-1, 3, 2, 0, 1, 0]);
      expect(strums.single, MusicTheory.guitarChordMidis('C'));
      await settleShort(tester);
    });

    testWidgets('Capo raises sounding pitch while the shape stays easy', (tester) async {
      final key = GlobalKey<GuitarFretboardState>();
      final strums = <List<int>>[];
      await pumpAt(
        tester,
        kMobile,
        GuitarFretboardWidget(
          key: key,
          mode: FretboardMode.diagramView,
          targetChord: 'G',
          capoFret: 2,
          onStrummed: strums.add,
        ),
      );
      key.currentState!.strumCurrent();
      await tester.pump();
      expect(strums.single, [for (final m in MusicTheory.guitarChordMidis('G')) m + 2]);
      await settleShort(tester);
    });

    testWidgets('Ukulele swipe-to-strum across 4 strings + simulateSwipeStrum', (tester) async {
      final key = GlobalKey<UkuleleFretboardState>();
      final strums = <List<int>>[];
      final dirs = <String>[];
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            height: 250,
            child: UkuleleFretboardWidget(
              key: key,
              mode: FretboardMode.diagramView,
              targetChord: 'C',
              onStrummed: strums.add,
              onStrumDirection: dirs.add,
            ),
          ),
        ),
      );
      final s = key.currentState!;
      final origin = tester.getTopLeft(find.byType(UkuleleFretboardWidget));
      expect(s.placedFrets, [0, 0, 0, 3]);
      final y = s.fretPoint(0, 2).dy;
      final g = await tester.startGesture(origin + Offset(s.stringX(0) - 40, y));
      for (var x = s.stringX(0) - 30; x <= s.stringX(3) + 30; x += 14) {
        await g.moveTo(origin + Offset(x, y));
      }
      await g.up();
      await tester.pump();
      expect(strums.single, [67, 60, 64, 72]);
      expect(dirs, ['D']);

      s.simulateSwipeStrum('U');
      await tester.pump();
      expect(strums.last, [72, 64, 60, 67]);
      expect(dirs.last, 'U');

      // A plain tap on a diagram card strums on release.
      await tester.tapAt(origin + Offset(s.stringX(1), y));
      await tester.pump();
      expect(strums.length, 3);
      expect(tester.takeException(), isNull);
      await settleShort(tester);
    });

    testWidgets('Guitar & Ukulele title clears open-string O/X (>= 64px top), narrow Capo & scale guideMidis',
        (tester) async {
      for (final size in const [kMobile, kTablet]) {
        final gKey = GlobalKey<GuitarFretboardState>();
        final uKey = GlobalKey<UkuleleFretboardState>();
        await pumpAt(
          tester,
          size,
          Column(
            children: [
              SizedBox(
                width: size.width,
                height: 240,
                child: GuitarFretboardWidget(
                  key: gKey,
                  mode: FretboardMode.chordBuild,
                  targetChord: 'C',
                  capoFret: 2,
                  title: 'C Major Chord — Tap the glowing circles!',
                ),
              ),
              SizedBox(
                width: size.width,
                height: 220,
                child: UkuleleFretboardWidget(
                  key: uKey,
                  mode: FretboardMode.freePlay,
                  guideMidi: 64,
                  guideMidis: const [60, 62, 64, 67, 69],
                  title: 'Pentatonic Scale Guide',
                ),
              ),
            ],
          ),
        );
        expect(gKey.currentState!.boardRect.top, greaterThanOrEqualTo(64.0));
        // Open-string O/X center sits at board.top - 16 (>= 48), safely below title (y=6..26).
        expect(gKey.currentState!.fretPoint(0, 0).dy, greaterThanOrEqualTo(48.0));
        expect(uKey.currentState!.boardRect.top, greaterThanOrEqualTo(64.0));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Bowed / wind / brass interaction', () {
    testWidgets('BowedStringWidget tap plays a note and shows the technique caption', (tester) async {
      final tapped = <int>[];
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 340,
            child: BowedStringWidget(instrumentId: 'violin', targetMidi: 62, onNoteTapped: tapped.add),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('bowed_technique_cue')), findsOneWidget);
      expect(find.textContaining('Open D'), findsOneWidget);
      final key = tester.state<BowedStringWidgetState>(find.byType(BowedStringWidget));
      expect(key.tapNote(1, 2), 64);
      expect(tapped, [64]);
      await settleShort(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dizi interactive fingering: tap holes, blow & check', (tester) async {
      bool? matched;
      await pumpAt(
        tester,
        kTablet,
        Center(
          child: SizedBox(
            width: 900,
            child: WindFingeringWidget(
              instrumentId: 'dizi',
              targetMidi: 78, // A5-ish: holes [2,0,0,0,0,0]
              interactiveMode: true,
              onFingeringSubmitted: (m, _) => matched = m,
            ),
          ),
        ),
      );
      final st = tester.state<WindFingeringWidgetState>(find.byType(WindFingeringWidget));
      final target = (MusicTheory.diziFingering(78)['holes'] as List).cast<int>();
      for (var i = 0; i < 6; i++) {
        if (target[i] == 2) st.toggleDiziHole(i);
        if (target[i] == 1) st.toggleDiziHole(i, allowHalf: true);
      }
      st.setUserOverblow(MusicTheory.diziFingering(78)['overblow'] as bool);
      await tester.pump();
      expect(st.matchesTargetFingering(), isTrue);
      final res = st.blowAndCheck();
      expect(res['matched'], isTrue);
      expect(matched, isTrue);
      await settleShort(tester);
    });

    testWidgets('Trumpet interactive valves toggle via tap & match target', (tester) async {
      final changes = <List<bool>>[];
      final blown = <int>[];
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topCenter,
          child: TrumpetValveWidget(
            targetMidi: 62, // Concert D4 → Written E4 → valves 1-2
            mode: 'interactive',
            onValvesChanged: changes.add,
            onNoteBlown: (m, _) => blown.add(m),
          ),
        ),
      );
      final st = tester.state<TrumpetValveWidgetState>(find.byType(TrumpetValveWidget));
      expect(st.pressedValves, [false, false, false]);
      st.toggleValve(0);
      st.toggleValve(1);
      await tester.pump();
      expect(st.matchesTarget(), isTrue);
      expect(changes.last, [true, true, false]);
      // Tapping the bell area blows the note.
      final box = tester.getRect(find.byType(TrumpetValveWidget));
      await tester.tapAt(Offset(box.right - 30, box.top + 90));
      await tester.pump();
      expect(blown, [62]);
      expect(find.byKey(const ValueKey('trumpet_technique_cue')), findsOneWidget);
      await settleShort(tester);
    });

    testWidgets('Flute diagram mode tap auditions the note', (tester) async {
      final played = <int>[];
      await pumpAt(
        tester,
        kMobile,
        Align(
          alignment: Alignment.topCenter,
          child: WindFingeringWidget(instrumentId: 'flute', targetMidi: 74, onNotePlayed: played.add),
        ),
      );
      await tester.tap(find.byType(WindFingeringWidget));
      await tester.pump();
      expect(played, [74]);
      expect(find.byKey(const ValueKey('wind_technique_cue')), findsOneWidget);
      await settleShort(tester);
    });

    testWidgets('BowedStringWidget hides cue below 215px and gives Cello 4th-pos E4 room', (tester) async {
      expect(BowedStringWidget.maxSemitonesFor('cello', 64), greaterThan(7));
      expect(BowedStringWidget.maxSemitonesFor('cello', 55), 7);

      await pumpAt(
        tester,
        kMobile,
        const Column(
          children: [
            SizedBox(
              width: 340,
              height: 172,
              child: BowedStringWidget(instrumentId: 'cello', targetMidi: 64),
            ),
            SizedBox(
              width: 340,
              height: 188,
              child: BowedStringWidget(instrumentId: 'violin', targetMidi: 62),
            ),
          ],
        ),
      );
      expect(find.byKey(const ValueKey('bowed_technique_cue')), findsNothing);
      expect(tester.takeException(), isNull);

      await pumpAt(
        tester,
        kMobile,
        const SizedBox(
          width: 340,
          height: 224,
          child: BowedStringWidget(instrumentId: 'cello', targetMidi: 64),
        ),
      );
      expect(find.byKey(const ValueKey('bowed_technique_cue')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Wind mobile 160px, Flute optional foot_c/left_pinky_gs, & concise mobile Trumpet cue',
        (tester) async {
      expect(
        WindFingeringWidget.formatFluteKeys({
          'thumb': true,
          'left': [true, true, true],
          'left_pinky_gs': true,
          'right': [false, false, false],
          'pinky': true,
        }),
        contains('G#'),
      );
      expect(
        WindFingeringWidget.formatFluteKeys({
          'thumb': true,
          'left': [true, true, true],
          'right': [true, true, true],
          'pinky': false,
          'foot_c': true,
        }),
        endsWith(' + C'),
      );

      final compactTrumpetCue = TrumpetValveWidget.getTechniqueCue(65, compact: true);
      expect(compactTrumpetCue.length, lessThanOrEqualTo(80));
      expect(compactTrumpetCue, contains('OPEN (0)'));
      expect(compactTrumpetCue, contains('3rd Partial'));

      await pumpAt(
        tester,
        kMobile,
        const Column(
          children: [
            SizedBox(width: 360, height: 160, child: WindFingeringWidget(instrumentId: 'flute', targetMidi: 74)),
            SizedBox(width: 360, height: 160, child: WindFingeringWidget(instrumentId: 'flute', targetMidi: 61)),
            SizedBox(width: 360, height: 160, child: WindFingeringWidget(instrumentId: 'dizi', targetMidi: 74)),
            SizedBox(width: 360, height: 186, child: TrumpetValveWidget(targetMidi: 65)),
          ],
        ),
      );
      expect(find.byKey(const ValueKey('trumpet_technique_cue')), findsOneWidget);
      expect(find.text(compactTrumpetCue), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('getTechniqueCue', () {
    test('Violin', () {
      expect(BowedStringWidget.getTechniqueCue('violin', 62), contains('Open D'));
      expect(BowedStringWidget.getTechniqueCue('violin', 66), contains('High 2nd finger (D)'));
      expect(BowedStringWidget.getTechniqueCue('violin', 65), contains('Tuck finger 2'));
      expect(BowedStringWidget.getTechniqueCue('violin', 64), contains('F1 tape'));
      expect(BowedStringWidget.getTechniqueCue('violin', 86), contains('Shift up'));
      expect(BowedStringWidget.getTechniqueCue('violin', 50), contains('below the open G'));
    });

    test('Cello', () {
      expect(BowedStringWidget.getTechniqueCue('cello', 36), contains('Open C'));
      expect(BowedStringWidget.getTechniqueCue('cello', 36), contains('arm weight'));
      expect(BowedStringWidget.getTechniqueCue('cello', 52), contains('1st finger (D)'));
      expect(BowedStringWidget.getTechniqueCue('cello', 52), contains('Cello frame'));
      expect(BowedStringWidget.getTechniqueCue('cello', 66), contains('Shift up'));
    });

    test('Flute', () {
      expect(WindFingeringWidget.getTechniqueCue('flute', 74), contains('Upper register'));
      expect(WindFingeringWidget.getTechniqueCue('flute', 62), contains('Low register'));
      expect(WindFingeringWidget.getTechniqueCue('flute', 67), contains('Middle register'));
      expect(WindFingeringWidget.getTechniqueCue('flute', 88), contains('Third octave'));
      expect(WindFingeringWidget.getTechniqueCue('flute', 40), contains('out of range'));
    });

    test('Dizi', () {
      expect(WindFingeringWidget.getTechniqueCue('dizi', 81), contains('Overblow'));
      expect(WindFingeringWidget.getTechniqueCue('dizi', 69), contains('Gentle breath'));
      expect(WindFingeringWidget.getTechniqueCue('dizi', 69), contains('Jianpu 5'));
      expect(WindFingeringWidget.getTechniqueCue('dizi', 70), contains('Half-hole'));
      expect(WindFingeringWidget.getTechniqueCue('dizi', 50), contains('out of range'));
      expect(WindFingeringWidget.formatDiziHoles(const [2, 2, 1, 0, 0, 0], false), '[●●◐○○○] (Gentle)');
    });

    test('Trumpet', () {
      final open = TrumpetValveWidget.getTechniqueCue(65); // Written G4
      expect(open, contains('OPEN (0)'));
      expect(open, contains('3rd Partial'));
      expect(TrumpetValveWidget.getTechniqueCue(62), contains('Valves 1-2'));
      expect(TrumpetValveWidget.getTechniqueCue(58), contains('Warm core buzz'));
      expect(TrumpetValveWidget.getTechniqueCue(54), contains('Relaxed low buzz'));
      expect(TrumpetValveWidget.getTechniqueCue(76), contains('Soaring'));
    });
  });

  group('OtamatoneWidget', () {
    for (final size in [kMobile, kTablet]) {
      testWidgets('glissando ribbon drag, cheek squeeze WAH toggle & Low/Mid/High switch at ${size.width.toInt()}',
          (tester) async {
        final key = GlobalKey<OtamatoneWidgetState>();
        final tapped = <int>[];
        AudioEngine.instance.clearEventLog();

        await pumpAt(
          tester,
          size,
          Center(
            child: OtamatoneWidget(
              key: key,
              targetMidi: 64,
              liveMidiFloat: 64.1,
              liveDetected: true,
              onNoteTapped: tapped.add,
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(key.currentState!.wahOpen, isFalse);
        expect(key.currentState!.activeTimbre, 'otamatone');

        // Toggle WAH! cheek squeeze button.
        await tester.tap(find.byKey(const Key('otamatone_wah_toggle')));
        await tester.pump();
        expect(key.currentState!.wahOpen, isTrue);
        expect(key.currentState!.activeTimbre, 'otamatone_wah');
        expect(find.textContaining('WAH!'), findsOneWidget);
        expect(AudioEngine.instance.eventLog.last['timbre'], 'otamatone_wah');

        // Slide finger along the touch ribbon (glissando fires multiple rising pitches!).
        final ribbonRect = tester.getRect(find.byKey(const Key('otamatone_ribbon')));
        final start = Offset(ribbonRect.left + ribbonRect.width * 0.35, ribbonRect.center.dy);
        final end = Offset(ribbonRect.left + ribbonRect.width * 0.88, ribbonRect.center.dy);
        final g = await tester.startGesture(start);
        await tester.pump();
        await g.moveTo(Offset.lerp(start, end, 0.5)!);
        await tester.pump();
        await g.moveTo(end);
        await tester.pump();
        await g.up();
        await tester.pump();
        expect(tapped.length, greaterThanOrEqualTo(2));
        expect(tapped.last, greaterThan(tapped.first));

        // Low / High back octave switch shifts range by ±12 semitones.
        await tester.tap(find.byKey(const Key('otamatone_oct_high')));
        await tester.pump();
        expect(key.currentState!.octaveShift, 12);
        expect(key.currentState!.effectiveMinMidi, 72);
        await tester.tap(find.byKey(const Key('otamatone_oct_low')));
        await tester.pump();
        expect(key.currentState!.octaveShift, -12);
        expect(key.currentState!.effectiveMinMidi, 48);

        // Zero idle ticker frames: pumpAndSettle finishes cleanly.
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
