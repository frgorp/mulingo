import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/fingering_guide.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/widgets/fingering_guide_strip.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/ukulele_fretboard_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);

const List<String> kNonVoiceInstruments = [
  MusicTheory.instrumentPiano,
  MusicTheory.instrumentTheory,
  MusicTheory.instrumentGuitar,
  MusicTheory.instrumentUkulele,
  MusicTheory.instrumentViolin,
  MusicTheory.instrumentCello,
  MusicTheory.instrumentFlute,
  MusicTheory.instrumentDizi,
  MusicTheory.instrumentTrumpet,
  MusicTheory.instrumentOtamatone,
];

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
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    AudioEngine.instance.clearEventLog();
  });

  group('Curriculum unit-index lookup & Unit 4 pop_color_chords', () {
    test('findLessonUnitIndex resolves Unit 1..6 and returns -1 for ad-hoc', () {
      expect(
        Curriculum.findLessonUnitIndex('basics_notes', MusicTheory.instrumentPiano),
        0,
      );
      expect(
        Curriculum.findLessonUnitIndex('piano_keys_1', MusicTheory.instrumentPiano),
        1,
      );
      expect(
        Curriculum.findLessonUnitIndex('scales_major_play', MusicTheory.instrumentPiano),
        2,
      );
      expect(
        Curriculum.findLessonUnitIndex('pop_color_chords', MusicTheory.instrumentPiano),
        3,
      );
      expect(
        Curriculum.findLessonUnitIndex('world_east_asian', MusicTheory.instrumentPiano),
        4,
      );
      expect(
        Curriculum.findLessonUnitIndex('multi_oct_range_explorer', MusicTheory.instrumentPiano),
        5,
      );
      expect(
        Curriculum.findLessonUnitIndex('basics_first_octave', MusicTheory.instrumentVoice),
        1,
      );
      expect(
        Curriculum.findLessonUnitIndex('sing_register_bridge', MusicTheory.instrumentVoice),
        5,
      );
      expect(
        Curriculum.findLessonUnitIndex('otamatone_wah_basics', MusicTheory.instrumentOtamatone),
        0,
      );
      expect(
        Curriculum.findLessonUnitIndex('basics_high_low', MusicTheory.instrumentTheory),
        0,
      );
      expect(
        Curriculum.findLessonUnitIndex('compose_happy_sad', MusicTheory.instrumentTheory),
        4,
      );

      // Ad-hoc / Daily Pitch / Smart Review / unknown return -1
      expect(Curriculum.findLessonUnitIndex('daily_pitch', MusicTheory.instrumentPiano), -1);
      expect(Curriculum.findLessonUnitIndex('smart_review', MusicTheory.instrumentDizi), -1);
      expect(Curriculum.findLessonUnitIndex('nonexistent_lesson', MusicTheory.instrumentFlute), -1);
      expect(Curriculum.findLessonUnitIndex('', MusicTheory.instrumentPiano), -1);
    });

    test('getUnitsForInstrument and findLesson include matching unit_idx on every lesson', () {
      for (final inst in MusicTheory.instrumentOrder) {
        final units = Curriculum.getUnitsForInstrument(inst);
        for (var uIdx = 0; uIdx < units.length; uIdx++) {
          final lessons = (units[uIdx]['lessons'] as List).cast<Map<String, dynamic>>();
          for (final lesson in lessons) {
            expect(lesson['unit_idx'], uIdx, reason: '$inst/${lesson['id']}');
            final found = Curriculum.findLesson('${lesson['id']}', inst);
            expect(found['unit_idx'], uIdx, reason: 'findLesson $inst/${lesson['id']}');
          }
        }
      }
    });

    test('Unit 4 pop_color_chords does not hardcode show_guide: true', () {
      for (final inst in const [
        MusicTheory.instrumentGuitar,
        MusicTheory.instrumentUkulele,
        MusicTheory.instrumentPiano,
      ]) {
        final exs = ExerciseGenerator.generateLesson('pop_color_chords', instrumentId: inst);
        expect(exs, isNotEmpty, reason: inst);
        for (final ex in exs) {
          expect(ex['show_guide'], isNot(true),
              reason: '$inst pop_color_chords should not force show_guide: true');
        }
      }
    });
  });

  group('FingeringGuide pure-Dart resolver', () {
    test('isEarlyUnit returns true for Units 1-2 only', () {
      expect(FingeringGuide.isEarlyUnit(0), isTrue);
      expect(FingeringGuide.isEarlyUnit(1), isTrue);
      expect(FingeringGuide.isEarlyUnit(2), isFalse);
      expect(FingeringGuide.isEarlyUnit(5), isFalse);
      expect(FingeringGuide.isEarlyUnit(-1), isFalse);
    });

    test('resolveNote returns valid non-empty specs for ALL 10 non-voice instruments', () {
      const sampleMidiByInst = <String, int>{
        MusicTheory.instrumentPiano: 64,
        MusicTheory.instrumentTheory: 60,
        MusicTheory.instrumentGuitar: 55,
        MusicTheory.instrumentUkulele: 69,
        MusicTheory.instrumentViolin: 66,
        MusicTheory.instrumentCello: 52,
        MusicTheory.instrumentFlute: 71,
        MusicTheory.instrumentDizi: 74,
        MusicTheory.instrumentTrumpet: 62,
        MusicTheory.instrumentOtamatone: 67,
      };

      for (final inst in kNonVoiceInstruments) {
        final midi = sampleMidiByInst[inst]!;
        final spec = FingeringGuide.resolveNote(midi, inst);
        expect(spec.midi, midi, reason: inst);
        expect(spec.noteName, isNotEmpty, reason: inst);
        expect(spec.shortBadge, isNotEmpty, reason: inst);
        expect(spec.detail, isNotEmpty, reason: inst);

        if (inst == MusicTheory.instrumentPiano || inst == MusicTheory.instrumentTheory) {
          expect(spec.isKeyboard, isTrue, reason: inst);
        } else {
          expect(spec.isKeyboard, isFalse, reason: inst);
        }
        if (inst == MusicTheory.instrumentDizi) {
          expect(spec.diziHoles, isNotNull);
          expect(spec.diziHoles!.length, 6);
          expect(spec.diziJianpu, isNotEmpty);
        }
        if (inst == MusicTheory.instrumentFlute) {
          expect(spec.fluteSummary, isNotEmpty);
        }
        if (inst == MusicTheory.instrumentTrumpet) {
          expect(spec.trumpetValves, [1, 2]); // Concert D4 = Written E4 = Valves 1-2
          expect(spec.detail, contains('Written E4'));
        }
        if (inst == MusicTheory.instrumentViolin ||
            inst == MusicTheory.instrumentCello ||
            inst == MusicTheory.instrumentGuitar ||
            inst == MusicTheory.instrumentUkulele) {
          expect(spec.stringName, isNotEmpty, reason: inst);
          expect(spec.fretOrPosition, isNotEmpty, reason: inst);
        }
        if (inst == MusicTheory.instrumentOtamatone) {
          expect(spec.stemFraction, isNotNull);
          expect(spec.stemFraction!, inInclusiveRange(0.0, 1.0));
        }
      }
    });

    test('resolveSequence auto-computes natural RH piano fingers 1-5 when span <= 7 semitones', () {
      final fiveFinger = FingeringGuide.resolveSequence(
        const [60, 62, 64, 65, 67],
        MusicTheory.instrumentPiano,
      );
      expect([for (final s in fiveFinger) s.pianoFinger], [1, 2, 3, 4, 5]);
      expect(fiveFinger[2].shortBadge, 'RH 3');

      final triad = FingeringGuide.resolveSequence(
        const [60, 64, 67],
        MusicTheory.instrumentPiano,
      );
      expect([for (final s in triad) s.pianoFinger], [1, 3, 5]);

      final hotCross = FingeringGuide.resolveSequence(
        const [64, 62, 60],
        MusicTheory.instrumentTheory,
      );
      expect([for (final s in hotCross) s.pianoFinger], [3, 2, 1]);

      // Wide span (> 7 semitones) leaves pianoFinger null unless explicitly hinted.
      final octave = FingeringGuide.resolveSequence(
        const [60, 72],
        MusicTheory.instrumentPiano,
      );
      expect([for (final s in octave) s.pianoFinger], [null, null]);

      final hinted = FingeringGuide.resolveSequence(
        const [60, 72],
        MusicTheory.instrumentPiano,
        fingerHints: const [1, 5],
      );
      expect([for (final s in hinted) s.pianoFinger], [1, 5]);
    });

    test('Dizi half-hole and overblow states resolve accurately', () {
      final d5 = FingeringGuide.resolveNote(74, MusicTheory.instrumentDizi);
      expect(d5.diziHoles, [2, 2, 2, 0, 0, 0]);
      expect(d5.diziOverblow, isFalse);
      expect(d5.diziJianpu, '1');

      final dSharp5 = FingeringGuide.resolveNote(75, MusicTheory.instrumentDizi);
      expect(dSharp5.diziHoles, [2, 2, 1, 0, 0, 0]);
      expect(dSharp5.diziOverblow, isFalse);

      final a5 = FingeringGuide.resolveNote(81, MusicTheory.instrumentDizi);
      expect(a5.diziHoles, [2, 2, 2, 2, 2, 2]);
      expect(a5.diziOverblow, isTrue);
      expect(a5.detail, contains('All 6 holes closed'));
      expect(a5.detail, contains('Overblow'));
    });

    test('toggleLabelFor and virtualToggleLabelFor return clear instrument-specific labels', () {
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentPiano, showing: false), 'Key Guide');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentPiano, showing: true), 'Keys ✓');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentTheory, showing: false), 'Key Guide');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentTrumpet, showing: false), 'Valves');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentTrumpet, showing: true), 'Valves ✓');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentDizi, showing: false), 'Fingering');
      expect(FingeringGuide.toggleLabelFor(MusicTheory.instrumentDizi, showing: true), 'Fingering ✓');

      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentDizi, showing: false), 'Virtual Dizi');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentDizi, showing: true), 'Hide Virtual Dizi');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentDizi, showing: true, compact: true),
          'Hide Dizi');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentFlute, showing: false), 'Virtual Flute');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentTrumpet, showing: false), 'Virtual Trumpet');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentViolin, showing: false), 'Virtual Violin');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentPiano, showing: false), 'Virtual Piano');
      expect(FingeringGuide.virtualToggleLabelFor(MusicTheory.instrumentTheory, showing: false), 'Virtual Piano');
    });
  });

  group('FingeringGuideStrip widget rendering', () {
    const midisByInst = <String, List<int>>{
      MusicTheory.instrumentPiano: [60, 62, 64, 65, 67],
      MusicTheory.instrumentTheory: [60, 64, 67],
      MusicTheory.instrumentGuitar: [40, 45, 50, 55, 59, 64],
      MusicTheory.instrumentUkulele: [67, 60, 64, 69],
      MusicTheory.instrumentViolin: [55, 62, 69, 76],
      MusicTheory.instrumentCello: [36, 43, 50, 57],
      MusicTheory.instrumentFlute: [71, 69, 67],
      MusicTheory.instrumentDizi: [74, 75, 76, 81],
      MusicTheory.instrumentTrumpet: [58, 60, 62, 65],
      MusicTheory.instrumentOtamatone: [60, 67, 74],
    };

    for (final size in const [kMobile, kTablet]) {
      testWidgets(
        'renders cleanly with zero overflow & zero forbidden widgets at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          await pumpAt(
            tester,
            size,
            SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final inst in kNonVoiceInstruments) ...[
                    FingeringGuideStrip(
                      key: Key('strip_$inst'),
                      midis: midisByInst[inst]!,
                      activeIndex: 0,
                      instrumentId: inst,
                      compact: true,
                    ),
                    const SizedBox(height: 6),
                  ],
                  // Voice strictly renders nothing (3-tier policy).
                  const FingeringGuideStrip(
                    key: Key('strip_voice'),
                    midis: [60, 62, 64],
                    instrumentId: MusicTheory.instrumentVoice,
                    compact: true,
                  ),
                ],
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(PianoWidget), findsNothing);
          expect(find.byType(StaffWidget), findsNothing);
          expect(find.byType(PitchMeterWidget), findsNothing);

          expect(find.byType(KeyPositionMiniKeyboard), findsNWidgets(2));
          expect(find.byType(DiziHolesMiniWidget), findsNWidgets(4));
          expect(find.byType(TrumpetValvesMiniWidget), findsNWidgets(4));

          for (final inst in kNonVoiceInstruments) {
            final rect = tester.getRect(find.byKey(Key('strip_$inst')));
            expect(rect.height, lessThanOrEqualTo(68.0),
                reason: '$inst compact strip exceeded 68px (${rect.height})');
            expect(rect.height, greaterThan(20.0), reason: '$inst strip rendered empty');
          }
          expect(tester.getSize(find.byKey(const Key('strip_voice'))).height, 0.0);
        },
      );
    }

    test('KeyPositionMiniKeyboard landmark window always preserves whole 2- and 3-black-key groups', () {
      for (final sample in const [
        [60, 62, 64, 65, 67],
        [61, 63, 66, 68, 70],
        [48, 50, 52, 53, 55],
        [65, 69, 72, 76],
        [74],
      ]) {
        final win = KeyPositionMiniKeyboard.computeLandmarkWindow(sample);
        expect([0, 5], contains(MusicTheory.posMod(win.start, 12)), reason: '$sample -> $win');
        expect([4, 11], contains(MusicTheory.posMod(win.end, 12)), reason: '$sample -> $win');
        expect(win.end - win.start, greaterThanOrEqualTo(11), reason: '$sample -> $win');
      }
    });
  });

  group('LessonTeachCard fingering guides & toggle', () {
    testWidgets('Piano Teach Card shows KeyPositionMiniKeyboard, preserves single C4 text, fits 360x740',
        (tester) async {
      final exs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentPiano);
      final tc = Map<String, dynamic>.from(exs.first['teach_card'] as Map);

      await pumpAt(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.all(8),
          child: LessonTeachCard(
            teachCard: tc,
            exercise: exs.first,
            instrumentId: MusicTheory.instrumentPiano,
            showMascot: false,
            initialShowFingering: true,
            showFingeringToggle: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(KeyPositionMiniKeyboard), findsOneWidget);
      expect(find.byType(PianoWidget), findsNothing);
      expect(find.text('C4'), findsOneWidget);
      expect(find.text('G4'), findsOneWidget);
      final staff = tester.widget<StaffWidget>(find.byType(StaffWidget));
      expect(staff.showNoteNames, isTrue);

      final btnRect = tester.getRect(find.byKey(const Key('teach_continue_btn')));
      expect(btnRect.bottom, lessThanOrEqualTo(kMobile.height),
          reason: 'Piano Teach Card continue button clipped below 740 (${btnRect.bottom})');
    });

    testWidgets('Dizi Teach Card shows DiziHolesMiniWidget and fits 360x740', (tester) async {
      final exs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentDizi);
      final tc = Map<String, dynamic>.from(exs.first['teach_card'] as Map);

      await pumpAt(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.all(8),
          child: LessonTeachCard(
            teachCard: tc,
            exercise: exs.first,
            instrumentId: MusicTheory.instrumentDizi,
            showMascot: false,
            initialShowFingering: true,
            showFingeringToggle: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(DiziHolesMiniWidget), findsWidgets);
      expect(find.text('D5'), findsOneWidget);
      expect(find.text('E5'), findsOneWidget);
      final btnRect = tester.getRect(find.byKey(const Key('teach_continue_btn')));
      expect(btnRect.bottom, lessThanOrEqualTo(kMobile.height),
          reason: 'Dizi Teach Card continue button clipped below 740 (${btnRect.bottom})');
    });

    testWidgets('Trumpet Teach Card shows TrumpetValvesMiniWidget and fits 360x740', (tester) async {
      final exs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentTrumpet);
      final tc = Map<String, dynamic>.from(exs.first['teach_card'] as Map);

      await pumpAt(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.all(8),
          child: LessonTeachCard(
            teachCard: tc,
            exercise: exs.first,
            instrumentId: MusicTheory.instrumentTrumpet,
            showMascot: false,
            initialShowFingering: true,
            showFingeringToggle: true,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TrumpetValvesMiniWidget), findsWidgets);
      final btnRect = tester.getRect(find.byKey(const Key('teach_continue_btn')));
      expect(btnRect.bottom, lessThanOrEqualTo(kMobile.height),
          reason: 'Trumpet Teach Card continue button clipped below 740 (${btnRect.bottom})');
    });

    testWidgets('initialShowFingering: false hides guides until teach_fingering_toggle_btn is tapped',
        (tester) async {
      final key = GlobalKey<LessonTeachCardState>();
      const tc = {
        'title': 'Major Scale Workout',
        'body': 'Read and play the first 5 notes of the scale.',
        'clef': 'treble',
        'midis': [60, 62, 64, 65, 67],
        'timbre': 'piano',
      };

      await pumpAt(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.all(8),
          child: LessonTeachCard(
            key: key,
            teachCard: tc,
            instrumentId: MusicTheory.instrumentPiano,
            showMascot: false,
            initialShowFingering: false,
            showFingeringToggle: true,
          ),
        ),
      );

      expect(key.currentState!.showFingering, isFalse);
      expect(find.byType(KeyPositionMiniKeyboard), findsNothing);
      expect(find.byType(FingeringGuideStrip), findsNothing);
      expect(tester.widget<StaffWidget>(find.byType(StaffWidget)).showNoteNames, isFalse);
      expect(find.byKey(const Key('teach_fingering_toggle_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('teach_fingering_toggle_btn')));
      await tester.pump();

      expect(key.currentState!.showFingering, isTrue);
      expect(find.byType(KeyPositionMiniKeyboard), findsOneWidget);
      expect(tester.widget<StaffWidget>(find.byType(StaffWidget)).showNoteNames, isTrue);

      await tester.tap(find.byKey(const Key('teach_fingering_toggle_btn')));
      await tester.pump();

      expect(key.currentState!.showFingering, isFalse);
      expect(find.byType(KeyPositionMiniKeyboard), findsNothing);
      expect(tester.widget<StaffWidget>(find.byType(StaffWidget)).showNoteNames, isFalse);
    });

    testWidgets('Voice Teach Card never shows fingering strip or toggle button', (tester) async {
      await pumpAt(
        tester,
        kMobile,
        const LessonTeachCard(
          teachCard: {
            'title': 'Sing Do – Re – Mi',
            'body': 'Smooth breath!',
            'midis': [60, 62, 64],
          },
          instrumentId: MusicTheory.instrumentVoice,
          initialShowFingering: true,
          showFingeringToggle: true,
        ),
      );

      expect(find.byKey(const Key('teach_fingering_toggle_btn')), findsNothing);
      expect(find.byType(FingeringGuideStrip), findsNothing);
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byKey(const Key('teach_vocal_strip')), findsOneWidget);
    });
  });

  group('Interactive widget guide enhancements', () {
    testWidgets('WindFingeringWidget renders distinct half-hole & closed guides in interactive mode',
        (tester) async {
      final key = GlobalKey<WindFingeringWidgetState>();
      // D#5 (75) on Dizi has closed holes 1-2 (state 2) and half-hole 3 (state 1).
      await pumpAt(
        tester,
        kMobile,
        Center(
          child: WindFingeringWidget(
            key: key,
            instrumentId: MusicTheory.instrumentDizi,
            targetMidi: 75,
            interactiveMode: true,
            showFingering: true,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      // Half-cover hole 1 (under-closed for closed target) and full-close hole 3 (over-closed for half target).
      key.currentState!.toggleDiziHole(0, allowHalf: true);
      key.currentState!.toggleDiziHole(2, allowHalf: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Guitar & Ukulele diagramView render guideMidi and guideMidis cleanly', (tester) async {
      for (final size in const [kMobile, kTablet]) {
        await pumpAt(
          tester,
          size,
          const SingleChildScrollView(
            child: Column(
              children: [
                GuitarFretboardWidget(
                  mode: FretboardMode.diagramView,
                  guideMidi: 52,
                  guideMidis: [48, 50, 52, 53, 55],
                  height: 210,
                ),
                SizedBox(height: 8),
                UkuleleFretboardWidget(
                  mode: FretboardMode.diagramView,
                  guideMidi: 64,
                  guideMidis: [60, 62, 64, 65, 67],
                  height: 210,
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('PianoWidget renders fingerHints with showLabels true/false and supports compactGuide',
        (tester) async {
      await pumpAt(
        tester,
        kMobile,
        const Column(
          children: [
            PianoWidget(
              key: Key('piano_labels_on'),
              startMidi: 60,
              endMidi: 72,
              showLabels: true,
              guideMidis: [60, 64, 66, 67],
              fingerHints: {60: 1, 64: 3, 66: 4, 67: 5},
              compactGuide: true,
              height: 108,
            ),
            SizedBox(height: 8),
            PianoWidget(
              key: Key('piano_labels_off'),
              startMidi: 60,
              endMidi: 72,
              showLabels: false,
              guideMidis: [60, 64, 66, 67],
              fingerHints: {60: 1, 64: 3, 66: 4, 67: 5},
              compactGuide: true,
              height: 96,
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const Key('piano_labels_on'))).height, 108);
      expect(tester.getSize(find.byKey(const Key('piano_labels_off'))).height, 96);
    });
  });
}
