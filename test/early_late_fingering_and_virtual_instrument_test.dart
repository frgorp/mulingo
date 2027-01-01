import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/screens/learn_path_screen.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/pop_stage_screen.dart';
import 'package:mulingo/screens/songbook_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/bowed_string_widget.dart';
import 'package:mulingo/widgets/fingering_guide_strip.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/mic_status_pill.dart';
import 'package:mulingo/widgets/otamatone_widget.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/trumpet_valve_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);
const Map<String, Size> kSizes = {
  'mobile 360x740': kMobile,
  'tablet 1280x800': kTablet,
};

void _resetState({
  String instrument = MusicTheory.instrumentPiano,
  String practiceMode = AppState.practiceModeTouch,
  int cueStage = AppState.cueStageGuided,
}) {
  final app = AppState.instance;
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.loadStateSync();
  app.setActiveInstrument(instrument);
  app.setPracticeInputMode(practiceMode);
  app.setCueStage(cueStage);
  AudioEngine.instance.clearEventLog();
}

Future<void> _pumpAt(
  WidgetTester tester,
  Size size,
  Widget child, {
  bool scaffold = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: UITheme.buildThemeData(),
    debugShowCheckedModeBanner: false,
    home: scaffold ? Scaffold(body: child) : child,
  ));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  expect(finder, findsOneWidget, reason: 'missing Key($key)');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 40));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 400));
}

LessonSessionScreenState _sessionState(WidgetTester tester) =>
    tester.state<LessonSessionScreenState>(find.byType(LessonSessionScreen));

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    _resetState();
  });

  tearDown(() async {
    await MicPitchEngine.instance.stopListening();
  });

  group('LearnPathScreen unit_idx propagation', () {
    testWidgets('Hero START LESSON and unit lesson cards include exact unit_idx',
        (tester) async {
      _resetState(instrument: MusicTheory.instrumentDizi);
      AppState.instance.setFreeExploreMode(true);
      final launched = <Map<String, dynamic>>[];

      await _pumpAt(
        tester,
        kTablet,
        LearnPathScreen(
          router: MulingoRouter(
            onStartLesson: (lesson, {instrumentId}) => launched.add(lesson),
          ),
        ),
      );

      // Hero CTA launches Unit 1 lesson with unit_idx == 0.
      await _tapKey(tester, 'hero_start_btn');
      expect(launched, hasLength(1));
      expect(launched.last['unit_idx'], 0);

      // Unit 3 lesson card (scales_major_play) launches with unit_idx == 2.
      await _tapKey(tester, 'lesson_cta_scales_major_play');
      expect(launched, hasLength(2));
      expect(launched.last['id'], 'scales_major_play');
      expect(launched.last['unit_idx'], 2);

      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  group('Early Units (Units 1–2) show per-note fingering & key-position guides by default', () {
    for (final entry in kSizes.entries) {
      testWidgets('Dizi, Flute, Trumpet, Violin & Cello Unit 1 show FingeringGuideStrip by default (${entry.key})',
          (tester) async {
        for (final inst in const [
          MusicTheory.instrumentDizi,
          MusicTheory.instrumentFlute,
          MusicTheory.instrumentTrumpet,
          MusicTheory.instrumentViolin,
          MusicTheory.instrumentCello,
        ]) {
          _resetState(instrument: inst);
          final lesson = Curriculum.findLesson('basics_notes', inst);
          expect(lesson['unit_idx'], 0, reason: '$inst basics_notes should be Unit 1');

          await _pumpAt(
            tester,
            entry.value,
            LessonSessionScreen(lesson: lesson, instrumentId: inst),
            scaffold: false,
          );

          // Teach-First card starts with fingering ON and fits mobile height.
          expect(find.byType(LessonTeachCard), findsOneWidget, reason: '$inst Teach Card');
          final tcState = tester.state<LessonTeachCardState>(find.byType(LessonTeachCard));
          expect(tcState.showFingering, isTrue, reason: '$inst Unit 1 Teach Card fingering ON');
          expect(find.byKey(const Key('teach_fingering_toggle_btn')), findsOneWidget);
          expect(find.byType(FingeringGuideStrip), findsOneWidget, reason: '$inst Teach Card strip');
          if (inst == MusicTheory.instrumentDizi) {
            expect(find.byType(DiziHolesMiniWidget), findsWidgets);
          } else if (inst == MusicTheory.instrumentTrumpet) {
            expect(find.byType(TrumpetValvesMiniWidget), findsWidgets);
          }
          if (entry.value == kMobile) {
            expect(
              tester.getRect(find.byKey(const Key('teach_continue_btn'))).bottom,
              lessThanOrEqualTo(kMobile.height),
              reason: '$inst Unit 1 Teach Card GOT IT must fit 360x740',
            );
          }

          // Advance into active exercise.
          await _tapKey(tester, 'teach_continue_btn');
          final st = _sessionState(tester);
          expect(st.unitIndex, 0);
          expect(st.showFingeringGuide, isTrue, reason: '$inst Unit 1 guide ON');
          expect(find.byType(FingeringGuideStrip), findsOneWidget, reason: '$inst active strip');
          expect(find.byKey(const Key('fingering_guide_toggle_btn')), findsOneWidget);

          // Verify 360px prompt buttons all stay cleanly on 1 row!
          if (entry.value == kMobile) {
            final yHear = tester.getCenter(find.byKey(const Key('listen_again_btn'))).dy;
            final yTip = tester.getCenter(find.byKey(const Key('teacher_tip_btn'))).dy;
            final yCue = tester.getCenter(find.byKey(const Key('cue_stage_btn'))).dy;
            final yGuide = tester.getCenter(find.byKey(const Key('fingering_guide_toggle_btn'))).dy;
            expect((yTip - yHear).abs(), lessThan(2.0), reason: '$inst Tip same row');
            expect((yCue - yHear).abs(), lessThan(2.0), reason: '$inst Cue same row');
            expect((yGuide - yHear).abs(), lessThan(2.0), reason: '$inst Guide same row');
          }

          // Staff shows note names when guide is ON.
          final staff = tester.widget<StaffWidget>(find.byType(StaffWidget).first);
          expect(staff.showNoteNames, isTrue, reason: '$inst Unit 1 staff shows note names');

          // Strict 3-tier notation policy.
          final isBowed = inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello;
          expect(
            find.byType(PitchMeterWidget),
            isBowed ? findsOneWidget : findsNothing,
            reason: '$inst 3-tier PitchMeter policy',
          );
          expect(tester.takeException(), isNull, reason: '$inst @ ${entry.key}');
          await _unmount(tester);
        }
      });

      testWidgets('Piano & Guitar Unit 1 show KeyPositionMiniKeyboard, fingerHints & phrase guides (${entry.key})',
          (tester) async {
        // 1. Piano Unit 1 basics_notes Teach-First -> KeyPositionMiniKeyboard (ZERO PianoWidget!).
        _resetState(instrument: MusicTheory.instrumentPiano, practiceMode: AppState.practiceModeTouch);
        final pBasics = Curriculum.findLesson('basics_notes', MusicTheory.instrumentPiano);
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(lesson: pBasics, instrumentId: MusicTheory.instrumentPiano),
          scaffold: false,
        );
        expect(find.byType(LessonTeachCard), findsOneWidget);
        expect(find.byType(KeyPositionMiniKeyboard), findsOneWidget);
        expect(find.byType(PianoWidget), findsNothing);
        if (entry.value == kMobile) {
          expect(
            tester.getRect(find.byKey(const Key('teach_continue_btn'))).bottom,
            lessThanOrEqualTo(kMobile.height),
          );
        }
        await _unmount(tester);

        // 2. Piano Unit 1 simple melodies (scale_play) -> automatic fingerHints 1..5 via FingeringGuide!
        final pMel = Curriculum.findLesson('basics_simple_melodies', MusicTheory.instrumentPiano);
        final pMelExs = ExerciseGenerator.generateForLesson(pMel, MusicTheory.instrumentPiano)
            .where((e) => e['type'] == 'scale_play')
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: pMel,
            instrumentId: MusicTheory.instrumentPiano,
            exercisesOverride: [pMelExs.first],
          ),
          scaffold: false,
        );
        final pWidget = tester.widget<PianoWidget>(find.byType(PianoWidget));
        expect(pWidget.showLabels, isTrue);
        expect(pWidget.guideMidis, isNotEmpty);
        expect(pWidget.fingerHints, isNotEmpty,
            reason: 'Piano Unit 1 melodies must show natural 1-5 fingerHints');
        await _unmount(tester);

        // 3. Piano early-unit staff_play_phrase -> guides: [cur] + fingerHints populated!
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: const {'id': 'u1_phrase', 'title': 'Early Phrase', 'unit_idx': 0, 'xp': 30, 'gems': 10},
            instrumentId: MusicTheory.instrumentPiano,
            exercisesOverride: const [
              {
                'type': 'staff_play_phrase',
                'instrument_id': 'piano',
                'prompt': 'Play this easy C-E-G phrase!',
                'notes': [60, 64, 67],
                'durations': [1.0, 1.0, 1.0],
                'force_black_ink': true,
                'timbre': 'piano',
              }
            ],
          ),
          scaffold: false,
        );
        final pPhrase = tester.widget<PianoWidget>(find.byType(PianoWidget));
        expect(pPhrase.guideMidis, [60], reason: 'Early-unit Piano staff_play_phrase highlights cur note');
        expect(pPhrase.fingerHints, isNotEmpty, reason: 'Early-unit Piano phrase computes fingerHints');
        expect(tester.widget<StaffWidget>(find.byKey(const Key('phrase_staff'))).showNoteNames, isTrue);
        await _unmount(tester);

        // 4. Guitar early-unit staff_play_phrase -> guideMidi == cur!
        _resetState(instrument: MusicTheory.instrumentGuitar, practiceMode: AppState.practiceModeTouch);
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: const {'id': 'g_u1_phrase', 'title': 'Guitar Phrase', 'unit_idx': 0, 'xp': 30, 'gems': 10},
            instrumentId: MusicTheory.instrumentGuitar,
            exercisesOverride: const [
              {
                'type': 'staff_play_phrase',
                'instrument_id': 'guitar',
                'prompt': 'Play this easy Guitar phrase!',
                'notes': [48, 50, 52],
                'durations': [1.0, 1.0, 1.0],
                'force_black_ink': true,
                'timbre': 'guitar',
              }
            ],
          ),
          scaffold: false,
        );
        final gPhrase = tester.widget<GuitarFretboardWidget>(find.byType(GuitarFretboardWidget));
        expect(gPhrase.guideMidi, 48, reason: 'Early-unit Guitar staff_play_phrase highlights cur note');
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });
    }
  });

  group('Later Units (Units 3–6), Daily Pitch & Smart Review hide guides by default with 1-tap toggle', () {
    for (final entry in kSizes.entries) {
      testWidgets('Dizi Unit 3 hides Teach Card & active fingering guide until toggled (${entry.key})',
          (tester) async {
        _resetState(instrument: MusicTheory.instrumentDizi);
        final lesson = Curriculum.findLesson('scales_major_play', MusicTheory.instrumentDizi);
        expect(lesson['unit_idx'], 2, reason: 'scales_major_play is Unit 3');

        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(lesson: lesson, instrumentId: MusicTheory.instrumentDizi),
          scaffold: false,
        );

        // Teach Card in Unit 3 starts with fingering HIDDEN, toggle reveals it.
        expect(find.byType(LessonTeachCard), findsOneWidget);
        expect(find.byType(FingeringGuideStrip), findsNothing);
        expect(find.byKey(const Key('teach_fingering_toggle_btn')), findsOneWidget);
        await _tapKey(tester, 'teach_fingering_toggle_btn');
        expect(find.byType(FingeringGuideStrip), findsOneWidget);

        // Active exercise in Unit 3 starts with fingering HIDDEN!
        await _tapKey(tester, 'teach_continue_btn');
        final st = _sessionState(tester);
        expect(st.unitIndex, 2);
        expect(st.showFingeringGuide, isFalse);
        expect(find.byType(FingeringGuideStrip), findsNothing);
        expect(tester.widget<StaffWidget>(find.byType(StaffWidget).first).showNoteNames, isFalse);

        // Tapping Key('fingering_guide_toggle_btn') reveals FingeringGuideStrip & staff note names!
        await _tapKey(tester, 'fingering_guide_toggle_btn');
        expect(st.showFingeringGuide, isTrue);
        expect(find.byType(FingeringGuideStrip), findsOneWidget);
        expect(find.byType(DiziHolesMiniWidget), findsWidgets);
        expect(tester.widget<StaffWidget>(find.byType(StaffWidget).first).showNoteNames, isTrue);

        // Tapping again hides it cleanly.
        await _tapKey(tester, 'fingering_guide_toggle_btn');
        expect(st.showFingeringGuide, isFalse);
        expect(find.byType(FingeringGuideStrip), findsNothing);
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });

      testWidgets('Piano & Guitar Units 3–4 hide Touch key labels/guides until toggled (${entry.key})',
          (tester) async {
        // Piano Unit 3 scale_play in Touch mode.
        _resetState(instrument: MusicTheory.instrumentPiano, practiceMode: AppState.practiceModeTouch);
        final pU3 = Curriculum.findLesson('scales_major_play', MusicTheory.instrumentPiano);
        final pU3Exs = ExerciseGenerator.generateForLesson(pU3, MusicTheory.instrumentPiano)
            .where((e) => e['type'] == 'scale_play')
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: pU3,
            instrumentId: MusicTheory.instrumentPiano,
            exercisesOverride: [pU3Exs.first],
          ),
          scaffold: false,
        );
        final pHidden = tester.widget<PianoWidget>(find.byType(PianoWidget));
        expect(pHidden.showLabels, isFalse, reason: 'Unit 3 Piano hides key labels by default');
        expect(pHidden.guideMidis, isEmpty, reason: 'Unit 3 Piano hides guide highlight by default');
        expect(pHidden.fingerHints, isEmpty, reason: 'Unit 3 Piano hides fingerHints by default');

        await _tapKey(tester, 'fingering_guide_toggle_btn');
        final pShown = tester.widget<PianoWidget>(find.byType(PianoWidget));
        expect(pShown.showLabels, isTrue);
        expect(pShown.guideMidis, isNotEmpty);
        expect(pShown.fingerHints, isNotEmpty);
        await _unmount(tester);

        // Guitar Unit 4 pop_color_chords in Touch mode.
        _resetState(instrument: MusicTheory.instrumentGuitar, practiceMode: AppState.practiceModeTouch);
        final gU4 = Curriculum.findLesson('pop_color_chords', MusicTheory.instrumentGuitar);
        expect(gU4['unit_idx'], 3);
        final gU4Exs = ExerciseGenerator.generateForLesson(gU4, MusicTheory.instrumentGuitar)
            .where((e) => e['type'] == 'guitar_chord_build')
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: gU4,
            instrumentId: MusicTheory.instrumentGuitar,
            exercisesOverride: [gU4Exs.first],
          ),
          scaffold: false,
        );
        final gHidden = tester.widget<GuitarFretboardWidget>(find.byType(GuitarFretboardWidget));
        expect(gHidden.guideFrets, everyElement(-1),
            reason: 'Unit 4 Guitar chord hides fret guide by default');

        await _tapKey(tester, 'fingering_guide_toggle_btn');
        final gShown = tester.widget<GuitarFretboardWidget>(find.byType(GuitarFretboardWidget));
        expect(gShown.guideFrets, isNull,
            reason: 'Tapping Fingering reveals Guitar chord guide frets');
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });
    }

    testWidgets('Daily Pitch, Smart Review, blind ear quizzes & Voice keep guides hidden with no spoiler toggle',
        (tester) async {
      // Smart Review on Piano -> guide defaults OFF.
      _resetState(instrument: MusicTheory.instrumentPiano, practiceMode: AppState.practiceModeTouch);
      await _pumpAt(
        tester,
        kMobile,
        LessonSessionScreen(
          lesson: const {'id': 'smart_review_piano', 'title': 'Smart Review'},
          instrumentId: MusicTheory.instrumentPiano,
          isSmartReview: true,
          exercisesOverride: const [
            {
              'type': 'piano_find',
              'prompt': 'Find C4!',
              'target_midi': 60,
              'piano_start_midi': 60,
              'piano_end_midi': 72,
            }
          ],
        ),
        scaffold: false,
      );
      expect(_sessionState(tester).showFingeringGuide, isFalse);
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, isEmpty);
      await _unmount(tester);

      // Blind ear_only piano_find -> NO fingering_guide_toggle_btn spoiler!
      await _pumpAt(
        tester,
        kMobile,
        LessonSessionScreen(
          lesson: const {'id': 'basics_notes', 'title': 'Ear Check', 'unit_idx': 0},
          instrumentId: MusicTheory.instrumentPiano,
          exercisesOverride: const [
            {
              'type': 'piano_find',
              'prompt': 'Listen and find the note!',
              'target_midi': 64,
              'ear_only': true,
              'piano_start_midi': 60,
              'piano_end_midi': 72,
            }
          ],
        ),
        scaffold: false,
      );
      expect(_sessionState(tester).showFingeringGuide, isFalse);
      expect(find.byKey(const Key('fingering_guide_toggle_btn')), findsNothing);
      await _unmount(tester);

      // Voice -> strict Tier 3: NO StaffWidget, NO FingeringGuideStrip, NO fingering/virtual toggle!
      _resetState(instrument: MusicTheory.instrumentVoice);
      final vLesson = Curriculum.findLesson('basics_notes', MusicTheory.instrumentVoice);
      final vEx = Map<String, dynamic>.from(
        ExerciseGenerator.generateForLesson(vLesson, MusicTheory.instrumentVoice).first,
      )..remove('teach_card');
      await _pumpAt(
        tester,
        kMobile,
        LessonSessionScreen(
          lesson: vLesson,
          instrumentId: MusicTheory.instrumentVoice,
          exercisesOverride: [vEx],
        ),
        scaffold: false,
      );
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byType(FingeringGuideStrip), findsNothing);
      expect(find.byKey(const Key('fingering_guide_toggle_btn')), findsNothing);
      expect(find.byKey(const Key('virtual_instrument_toggle_btn')), findsNothing);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  group('On-Demand Virtual Instruments (OFF by default across acoustic & Mic/MIDI touch instruments)', () {
    for (final entry in kSizes.entries) {
      testWidgets('Acoustic instruments (Dizi, Flute, Trumpet, Violin, Cello) hide virtual by default and expand cleanly (${entry.key})',
          (tester) async {
        for (final inst in const [
          MusicTheory.instrumentDizi,
          MusicTheory.instrumentFlute,
          MusicTheory.instrumentTrumpet,
          MusicTheory.instrumentViolin,
          MusicTheory.instrumentCello,
        ]) {
          _resetState(instrument: inst);
          final lesson = Curriculum.findLesson('basics_notes', inst);
          final exs = ExerciseGenerator.generateForLesson(lesson, inst)
              .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
              .toList();
          await _pumpAt(
            tester,
            entry.value,
            LessonSessionScreen(lesson: lesson, instrumentId: inst, exercisesOverride: exs),
            scaffold: false,
          );

          // Default: ZERO virtual instruments, ZERO blow_check_btn, Mic listening + MicStatusPill!
          expect(find.byType(WindFingeringWidget), findsNothing, reason: '$inst default no Wind');
          expect(find.byType(TrumpetValveWidget), findsNothing, reason: '$inst default no Trumpet');
          expect(find.byType(BowedStringWidget), findsNothing, reason: '$inst default no Bowed');
          expect(find.byKey(const Key('blow_check_btn')), findsNothing, reason: '$inst default no blow_check_btn');
          expect(find.byType(FingeringGuideStrip), findsOneWidget, reason: '$inst default shows strip');
          expect(find.byType(MicStatusPill), findsOneWidget, reason: '$inst default shows MicStatusPill');
          expect(MicPitchEngine.instance.isListening, isTrue, reason: '$inst mic actively listening');
          expect(find.byKey(const Key('virtual_instrument_toggle_btn')), findsOneWidget);

          final isBowed = inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello;
          expect(find.byType(PitchMeterWidget), isBowed ? findsOneWidget : findsNothing);
          if (entry.value == kMobile) {
            expect(
              tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
              lessThanOrEqualTo(kMobile.height),
              reason: '$inst default fits 360x740',
            );
          }

          // Expand virtual instrument on demand!
          await _tapKey(tester, 'virtual_instrument_toggle_btn');
          if (inst == MusicTheory.instrumentDizi || inst == MusicTheory.instrumentFlute) {
            expect(find.byType(WindFingeringWidget), findsOneWidget);
            expect(find.byKey(const Key('blow_check_btn')), findsOneWidget);
            expect(find.byType(PitchMeterWidget), findsNothing);
          } else if (inst == MusicTheory.instrumentTrumpet) {
            expect(find.byType(TrumpetValveWidget), findsOneWidget);
            expect(find.byKey(const Key('blow_check_btn')), findsOneWidget);
            expect(find.byType(PitchMeterWidget), findsNothing);
          } else {
            expect(find.byType(BowedStringWidget), findsOneWidget);
            expect(find.byType(PitchMeterWidget), findsOneWidget);
          }
          if (entry.value == kMobile) {
            expect(
              tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
              lessThanOrEqualTo(kMobile.height),
              reason: '$inst expanded fits 360x740',
            );
          }

          // Collapse back!
          await _tapKey(tester, 'virtual_instrument_toggle_btn');
          expect(find.byType(WindFingeringWidget), findsNothing);
          expect(find.byType(TrumpetValveWidget), findsNothing);
          expect(find.byType(BowedStringWidget), findsNothing);
          expect(tester.takeException(), isNull, reason: '$inst @ ${entry.key}');
          await _unmount(tester);
        }
      });

      testWidgets('Piano, Guitar & Otamatone in PracticeMode.mic hide virtual by default, start mic & expand on demand (${entry.key})',
          (tester) async {
        // 1. Piano in Mic mode (piano_find + scale_play).
        _resetState(instrument: MusicTheory.instrumentPiano, practiceMode: AppState.practiceModeMic);
        final pLesson = Curriculum.findLesson('basics_notes', MusicTheory.instrumentPiano);
        final pExs = ExerciseGenerator.generateForLesson(pLesson, MusicTheory.instrumentPiano)
            .where((e) => e['type'] == 'piano_find' && e['ear_only'] != true)
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: pLesson,
            instrumentId: MusicTheory.instrumentPiano,
            exercisesOverride: [pExs.first],
          ),
          scaffold: false,
        );
        expect(find.byType(PianoWidget), findsNothing, reason: 'Piano Mic mode hides virtual Piano');
        expect(find.byType(KeyPositionMiniKeyboard), findsOneWidget);
        expect(find.byType(MicStatusPill), findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsNothing, reason: '3-tier Piano never shows PitchMeter');
        expect(MicPitchEngine.instance.isListening, isTrue, reason: 'piano_find starts mic in Mic mode');

        await _tapKey(tester, 'virtual_instrument_toggle_btn');
        expect(find.byType(PianoWidget), findsOneWidget);
        await _unmount(tester);

        // 2. Guitar in Mic mode (guitar_string_find + scale_play).
        _resetState(instrument: MusicTheory.instrumentGuitar, practiceMode: AppState.practiceModeMic);
        final gLesson = Curriculum.findLesson('basics_notes', MusicTheory.instrumentGuitar);
        final gExs = ExerciseGenerator.generateForLesson(gLesson, MusicTheory.instrumentGuitar)
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: gLesson,
            instrumentId: MusicTheory.instrumentGuitar,
            exercisesOverride: [gExs.first],
          ),
          scaffold: false,
        );
        expect(find.byType(GuitarFretboardWidget), findsNothing,
            reason: 'Guitar Mic mode hides virtual fretboard');
        expect(find.byType(FingeringGuideStrip), findsOneWidget);
        expect(find.byType(MicStatusPill), findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsNothing);
        expect(MicPitchEngine.instance.isListening, isTrue, reason: 'string_find starts mic in Mic mode');

        await _tapKey(tester, 'virtual_instrument_toggle_btn');
        expect(find.byType(GuitarFretboardWidget), findsOneWidget);
        await _unmount(tester);

        // 3. Otamatone in Mic mode (Tier 2: thin PitchMeter ALWAYS visible, virtual Otamatone on demand).
        _resetState(instrument: MusicTheory.instrumentOtamatone, practiceMode: AppState.practiceModeMic);
        final oLesson = Curriculum.findLesson('otamatone_wah_basics', MusicTheory.instrumentOtamatone);
        final oExs = ExerciseGenerator.generateForLesson(oLesson, MusicTheory.instrumentOtamatone)
            .where((e) => e['type'] == 'staff_play_phrase')
            .map((e) => Map<String, dynamic>.from(e)..remove('teach_card'))
            .toList();
        await _pumpAt(
          tester,
          entry.value,
          LessonSessionScreen(
            lesson: oLesson,
            instrumentId: MusicTheory.instrumentOtamatone,
            exercisesOverride: [oExs.first],
          ),
          scaffold: false,
        );
        expect(find.byType(OtamatoneWidget), findsNothing);
        expect(find.byType(PitchMeterWidget), findsOneWidget, reason: 'Otamatone keeps Tier-2 thin meter');
        expect(find.byType(FingeringGuideStrip), findsOneWidget);
        expect(find.byType(MicStatusPill), findsOneWidget);
        await _tapKey(tester, 'virtual_instrument_toggle_btn');
        expect(find.byType(OtamatoneWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });
    }
  });

  group('SongbookScreen & PopStageScreen practice mode sync & Bridge wind/brass collapse', () {
    testWidgets('Songbook syncs Mic Stand with practiceInputMode and omits blank Bridge wind/trumpet diagrams',
        (tester) async {
      _resetState(instrument: MusicTheory.instrumentFlute, practiceMode: AppState.practiceModeTouch);
      await _pumpAt(tester, kTablet, const SongbookScreen());
      final sb = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      expect(sb.isMicStandMode, isFalse);
      expect(find.byKey(const Key('songbook_wind')), findsOneWidget);

      // Switching practiceInputMode to mic syncs _micStandOn live!
      AppState.instance.setPracticeInputMode(AppState.practiceModeMic);
      await tester.pumpAndSettle();
      expect(sb.isMicStandMode, isTrue);
      expect(find.byKey(const Key('songbook_wind')), findsNothing);

      // Switch back to touch & Bridge mode -> blank empty WindFingeringWidget omitted, slim toggle shown!
      AppState.instance.setPracticeInputMode(AppState.practiceModeTouch);
      AppState.instance.setCueStage(AppState.cueStageBridge);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('songbook_wind')), findsNothing);
      expect(find.byKey(const Key('songbook_bridge_fingering_toggle')), findsOneWidget);

      // Tapping Show Fingering reveals WindFingeringWidget with showFingering == true!
      await _tapKey(tester, 'songbook_bridge_fingering_toggle');
      expect(find.byKey(const Key('songbook_wind')), findsOneWidget);
      expect(tester.widget<WindFingeringWidget>(find.byKey(const Key('songbook_wind'))).showFingering, isTrue);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });

    testWidgets('PopStageScreen collapses virtual instrument in Mic mode and omits blank Bridge wind diagrams',
        (tester) async {
      _resetState(instrument: MusicTheory.instrumentPiano, practiceMode: AppState.practiceModeMic);
      await _pumpAt(tester, kMobile, const PopStageScreen());
      final pop = tester.state<PopStageScreenState>(find.byType(PopStageScreen));
      expect(pop.isVirtualInstrumentCollapsed, isTrue);
      expect(find.byType(PianoWidget), findsNothing);
      expect(find.byType(KeyPositionMiniKeyboard), findsOneWidget);
      expect(find.byKey(const Key('virtual_instrument_toggle_btn')), findsOneWidget);

      // Expanding Virtual Piano reveals PianoWidget cleanly.
      await _tapKey(tester, 'virtual_instrument_toggle_btn');
      expect(find.byType(PianoWidget), findsOneWidget);

      // Touch + Bridge on Flute -> omits blank WindFingeringWidget, shows slim Show Fingering toggle!
      AppState.instance.setPracticeInputMode(AppState.practiceModeTouch);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentFlute);
      AppState.instance.setCueStage(AppState.cueStageBridge);
      await tester.pumpAndSettle();
      expect(find.byType(WindFingeringWidget), findsNothing);
      expect(find.byKey(const Key('pop_bridge_fingering_toggle')), findsOneWidget);
      await _tapKey(tester, 'pop_bridge_fingering_toggle');
      expect(find.byType(WindFingeringWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });
}
