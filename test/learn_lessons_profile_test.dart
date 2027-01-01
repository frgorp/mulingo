import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/data/songbook_catalog.dart';
import 'package:mulingo/screens/learn_path_screen.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/bowed_string_widget.dart';
import 'package:mulingo/widgets/fingering_guide_strip.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/lesson_summary_view.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/mic_status_pill.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/trumpet_valve_widget.dart';
import 'package:mulingo/widgets/ukulele_fretboard_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);
const Map<String, Size> kSizes = {'mobile 360x740': kMobile, 'tablet 1280x800': kTablet};

Future<void> pumpAt(WidgetTester tester, Size size, Widget child, {bool scaffold = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: scaffold ? Scaffold(body: child) : child,
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: 'missing $key');
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

void resetAppState() {
  final app = AppState.instance;
  app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
  app.loadStateSync();
  AudioEngine.instance.clearEventLog();
}

LessonSessionScreenState sessionState(WidgetTester tester) =>
    tester.state<LessonSessionScreenState>(find.byType(LessonSessionScreen));

Widget session({
  required List<Map<String, dynamic>> exercises,
  String instrumentId = MusicTheory.instrumentPiano,
  Map<String, dynamic>? lesson,
  VoidCallback? onExit,
  void Function(Map<String, dynamic>)? onNext,
}) =>
    LessonSessionScreen(
      lesson: lesson ?? const {'id': 'test_lesson', 'title': 'Test Lesson', 'xp': 30, 'gems': 10},
      instrumentId: instrumentId,
      exercisesOverride: exercises,
      onExit: onExit,
      onNextLesson: onNext,
    );

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(resetAppState);

  // ---------------------------------------------------------------------------
  // LearnPathScreen
  // ---------------------------------------------------------------------------
  group('LearnPathScreen', () {
    for (final entry in kSizes.entries) {
      testWidgets('Piano track renders hero + path with zero overflow at ${entry.key}', (tester) async {
        final started = <Map<String, dynamic>>[];
        var daily = 0;
        var review = 0;
        await pumpAt(
          tester,
          entry.value,
          LearnPathScreen(
            router: MulingoRouter(
              onStartLesson: (l, {instrumentId}) => started.add(l),
              onStartDailyPitch: () => daily++,
              onStartSmartReview: () => review++,
            ),
          ),
        );
        expect(find.byKey(const Key('hero_card')), findsOneWidget);
        expect(find.text('START LESSON →'), findsOneWidget);
        expect(find.textContaining('Up Next:'), findsOneWidget);
        expect(find.textContaining('Today: 0 / 50 XP'), findsOneWidget);
        expect(find.byKey(const Key('seven_day_dots')), findsOneWidget);
        expect(find.text('Guided Path'), findsOneWidget);
        expect(find.textContaining('Reading: Guided'), findsOneWidget);
        expect(find.textContaining('Mode: Touch'), findsOneWidget);
        expect(find.text('Free Explore: OFF'), findsOneWidget);
        expect(find.byKey(const Key('voice_range_btn')), findsNothing);
        expect(find.byKey(const Key('unit_card_0')), findsOneWidget);
        expect(find.text('UP NEXT'), findsOneWidget);
        expect(find.text('PLAY'), findsOneWidget);

        await tapKey(tester, 'hero_start_btn');
        expect(started, hasLength(1));
        expect(started.first['id'], isNotNull);
        await tapKey(tester, 'hero_daily_pitch_btn');
        await tapKey(tester, 'hero_smart_review_btn');
        expect(daily, 1);
        expect(review, 1);

        // Cyclers update AppState and the path immediately.
        await tapKey(tester, 'reading_mode_btn');
        expect(AppState.instance.cueStage, AppState.cueStageBridge);
        expect(find.textContaining('Reading: Bridge'), findsOneWidget);
        await tapKey(tester, 'practice_mode_btn');
        expect(AppState.instance.practiceInputMode, AppState.practiceModeMic);
        await tapKey(tester, 'free_explore_btn');
        expect(AppState.instance.freeExploreMode, isTrue);
        expect(find.text('Free Explore: ON'), findsOneWidget);

        // Scroll through the whole winding path.
        await tester.drag(find.byKey(const Key('learn_path_scroll')), const Offset(0, -6000));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });

      testWidgets('Singing track shows Voice Range switcher + Karaoke milestone at ${entry.key}', (tester) async {
        AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
        final karaoke = <String?>[];
        await pumpAt(
          tester,
          entry.value,
          LearnPathScreen(router: MulingoRouter(onOpenKaraokeSong: karaoke.add)),
        );
        expect(find.textContaining('Singing · Starter'), findsOneWidget);
        expect(find.byKey(const Key('voice_range_btn')), findsOneWidget);
        expect(find.textContaining('Voice Range:'), findsOneWidget);
        final before = AppState.instance.vocalRangeId;
        await tapKey(tester, 'voice_range_btn');
        expect(AppState.instance.vocalRangeId, isNot(before));

        final ms = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('milestone_card_') && (w.key! as ValueKey<String>).value.endsWith('_twinkle'));
        expect(ms, findsOneWidget);
        await tester.ensureVisible(ms);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.descendant(of: ms, matching: find.byKey(const Key('milestone_cta'))));
        await tester.pump(const Duration(milliseconds: 50));
        expect(karaoke, ['twinkle']);
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }

    testWidgets('completing a lesson updates the path immediately (ListenableBuilder)', (tester) async {
      await pumpAt(tester, kTablet, const LearnPathScreen());
      final units = Curriculum.getUnitsForInstrument(MusicTheory.instrumentPiano);
      final first = Map<String, dynamic>.from((units.first['lessons'] as List).first as Map);
      AppState.instance.recordSessionComplete(
        sessionId: first['id'] as String,
        isDailyPitch: false,
        accuracy: 1.0,
        xpEarned: 30,
        gemsEarned: 10,
        instrumentUsed: MusicTheory.instrumentPiano,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('CONTINUE LESSON →'), findsOneWidget);
      expect(find.byKey(Key('lesson_stars_${first['id']}')), findsOneWidget);
      expect(find.text('Replay'), findsOneWidget);
      expect(find.textContaining('Today: 30 / 50 XP'), findsOneWidget);
      await unmount(tester);
    });
  });

  // ---------------------------------------------------------------------------
  // LessonSessionScreen
  // ---------------------------------------------------------------------------
  group('LessonSessionScreen', () {
    final chordEx = <String, dynamic>{
      'type': 'piano_chord_build',
      'prompt': 'Build a C Major chord!',
      'hint': 'C - E - G',
      'chord_symbol': 'C',
      'target_midis': [60, 64, 67],
      'show_guide': true,
      'teach_card': {
        'title': 'C Major Chord',
        'body': 'Stack C, E and G to make a bright major chord.',
        'midis': [60, 64, 67],
      },
    };

    testWidgets('Teach-First card -> Piano Chord auto-advance -> LessonSummaryView', (tester) async {
      var exited = 0;
      await pumpAt(tester, kTablet, session(exercises: [chordEx], onExit: () => exited++), scaffold: false);
      final st = sessionState(tester);
      expect(st.isShowingTeachCard, isTrue);
      expect(find.byType(LessonTeachCard), findsOneWidget);
      expect(find.byKey(const Key('lesson_prompt_card')), findsNothing,
          reason: 'redundant Quick Guide prompt card stays hidden while Teach Card is shown');
      expect(find.byType(PianoWidget), findsNothing);
      expect(find.text('♥ 5'), findsOneWidget);

      await tapKey(tester, 'teach_continue_btn');
      expect(st.isShowingTeachCard, isFalse);
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(find.byKey(const Key('chord_slot_strip')), findsOneWidget);
      expect(find.text('C4 ?'), findsOneWidget);
      expect(find.byKey(const Key('check_chord_btn')), findsOneWidget);
      expect(find.byKey(const Key('play_my_keys_btn')), findsOneWidget);

      final pianoFinder = find.byType(PianoWidget);
      final piano = tester.state<PianoWidgetState>(pianoFinder);
      final origin = tester.getTopLeft(pianoFinder);
      for (final m in [60, 64, 67]) {
        await tester.tapAt(origin + piano.keyTapPoint(m)!);
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(find.text('C4 ✓'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(st.isAnswered, isTrue);
      expect(find.byKey(const Key('lesson_feedback_panel')), findsOneWidget);
      expect(find.textContaining('Beautiful C chord'), findsOneWidget);

      await tapKey(tester, 'lesson_continue_btn');
      await tester.pump(const Duration(milliseconds: 100));
      expect(st.isShowingSummary, isTrue);
      expect(find.byType(LessonSummaryView), findsOneWidget);
      expect(AppState.instance.getLessonStars('test_lesson', instrumentId: MusicTheory.instrumentPiano), 3);
      final skills = AppState.instance.getInstrumentProgress(MusicTheory.instrumentPiano)['skill_memory'] as Map;
      expect(skills.containsKey('chord_C'), isTrue);
      expect(tester.takeException(), isNull);
      await unmount(tester);
      expect(exited, 0);
    });

    for (final entry in kSizes.entries) {
      testWidgets('Piano chord stage has zero overflow at ${entry.key}', (tester) async {
        final ex = Map<String, dynamic>.from(chordEx)..remove('teach_card');
        await pumpAt(tester, entry.value, session(exercises: [ex]), scaffold: false);
        expect(find.byType(PianoWidget), findsOneWidget);
        expect(find.byType(StaffWidget), findsWidgets);
        expect(find.byType(PitchMeterWidget), findsNothing, reason: 'set-pitch piano never shows a pitch bar');
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });

      testWidgets('Singing Vocal Siren Glide: NO staff, pitch lane + meter, Quiet-Room simulate at ${entry.key}',
          (tester) async {
        AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
        await pumpAt(
          tester,
          entry.value,
          session(
            instrumentId: MusicTheory.instrumentVoice,
            exercises: [
              {
                'type': 'mic_vocal_glide',
                'prompt': 'Vocal Siren: glide up and back down!',
                'hint': 'Sing "woo" like a gentle siren.',
                'start_midi': 60,
                'peak_midi': 67,
                'end_midi': 60,
                'timbre': 'voice',
              }
            ],
          ),
          scaffold: false,
        );
        final st = sessionState(tester);
        expect(find.byType(StaffWidget), findsNothing, reason: 'Strict 3-Tier policy: Singing shows NO staff');
        expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsOneWidget);
        final meter = tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget));
        expect(meter.thinMode, entry.value.width < 560);
        expect(st.vocalLaneController.isSirenMode, isTrue);
        expect(st.vocalLaneController.activeTargetMidi, 60, reason: 'lane shows NOTE: C4 (Do)');
        expect(find.byKey(const Key('key_anchor_btn')), findsOneWidget);
        expect(st.keyAnchorRoot, 60);

        AudioEngine.instance.clearEventLog();
        await tapKey(tester, 'key_anchor_btn');
        final anchorNotes = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').map((e) => e['midi']);
        expect(anchorNotes, [60, 64, 67, 72]);

        await tapKey(tester, 'quiet_room_btn');
        expect(st.isAnswered, isTrue);
        expect(find.textContaining('Vocal glide practiced'), findsOneWidget);
        expect(st.sessionSkills.first['concept_id'], 'vocal_60');
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }

    testWidgets('Multiple Choice mistake re-queue -> Quick Review -> LessonSummaryView', (tester) async {
      Map<String, dynamic> mcq(String prompt, int midi) => {
            'type': 'multiple_choice',
            'prompt': prompt,
            'hint': 'Count the lines and spaces.',
            'choices': ['C', 'E', 'G'],
            'correct_index': 1,
            'staff_midis': [midi],
            'force_black_ink': true,
          };
      final nexts = <Map<String, dynamic>>[];
      await pumpAt(
        tester,
        kMobile,
        session(exercises: [mcq('Which note is this?', 64), mcq('And this one?', 64)], onNext: nexts.add),
        scaffold: false,
      );
      final st = sessionState(tester);
      expect(st.exerciseCount, 2);
      final staff = tester.widget<StaffWidget>(find.byKey(const Key('mcq_staff')));
      expect(staff.colorNotes, isFalse, reason: 'force_black_ink staff-reading');

      // Wrong answer -> heart lost, red feedback, re-queued.
      await tapKey(tester, 'mcq_choice_0');
      expect(st.hearts, 4);
      expect(find.text('♥ 4'), findsOneWidget);
      expect(find.textContaining('The correct answer was E'), findsOneWidget);
      await tapKey(tester, 'lesson_continue_btn');

      await tapKey(tester, 'mcq_choice_1');
      expect(find.textContaining('Spot on!'), findsOneWidget);
      await tapKey(tester, 'lesson_continue_btn');

      // The missed exercise is re-queued at the end as a Quick Review.
      expect(st.isInMistakeReview, isTrue);
      expect(st.exerciseCount, 3);
      expect(find.byKey(const Key('lesson_review_pill')), findsOneWidget);
      expect(find.text('Which note is this?'), findsOneWidget);
      await tapKey(tester, 'mcq_choice_1');
      await tapKey(tester, 'lesson_continue_btn');
      await tester.pump(const Duration(milliseconds: 100));

      expect(st.isShowingSummary, isTrue);
      expect(find.byType(LessonSummaryView), findsOneWidget);
      expect(st.attemptsCount, 3);
      expect(st.correctCount, 2);
      expect(AppState.instance.getNoteAccuracy(64, instrumentId: MusicTheory.instrumentPiano), closeTo(2 / 3, 0.01));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Quiet mode persists across exercises in a lesson and keeps mic off until toggled back',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpAt(
        tester,
        kMobile,
        session(
          instrumentId: MusicTheory.instrumentVoice,
          exercises: [
            {
              'type': 'mic_pitch_match',
              'prompt': 'Exercise 1: Sing C4',
              'hint': 'Hold C4 gently.',
              'target_midi': 60,
              'timbre': 'voice',
            },
            {
              'type': 'mic_pitch_match',
              'prompt': 'Exercise 2: Sing E4',
              'hint': 'Hold E4 gently.',
              'target_midi': 64,
              'timbre': 'voice',
            },
            {
              'type': 'mic_vocal_glide',
              'prompt': 'Exercise 3: Gentle Siren',
              'hint': 'Glide smoothly.',
              'start_midi': 60,
              'peak_midi': 67,
              'end_midi': 60,
              'timbre': 'voice',
            },
          ],
        ),
        scaffold: false,
      );
      final st = sessionState(tester);
      expect(st.quietModeEnabled, isFalse);
      expect(MicPitchEngine.instance.isListening, isTrue);
      expect(find.byKey(const Key('lesson_quiet_pill')), findsNothing);

      // Enable Quiet Mode via fallback toggle on Exercise 1.
      await tapKey(tester, 'fallback_toggle_btn');
      expect(st.quietModeEnabled, isTrue);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(find.byKey(const Key('lesson_quiet_pill')), findsOneWidget);
      expect(find.byType(PianoWidget), findsOneWidget);

      // Complete Exercise 1 via quiet simulate and advance to Exercise 2.
      await tapKey(tester, 'quiet_room_btn');
      await tapKey(tester, 'lesson_continue_btn');

      // Exercise 2 MUST keep Quiet Mode ON, keep fallback piano open, and NOT restart mic!
      expect(find.text('Exercise 2: Sing E4'), findsOneWidget);
      expect(st.quietModeEnabled, isTrue);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(find.byKey(const Key('lesson_quiet_pill')), findsOneWidget);
      expect(find.byType(PianoWidget), findsOneWidget);

      // Advance to Exercise 3 (vocal siren) — Quiet Mode still persists and mic stays off.
      await tapKey(tester, 'quiet_room_btn');
      await tapKey(tester, 'lesson_continue_btn');
      expect(find.text('Exercise 3: Gentle Siren'), findsOneWidget);
      expect(st.quietModeEnabled, isTrue);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(find.byKey(const Key('lesson_quiet_pill')), findsOneWidget);

      // Tapping the top-bar Quiet pill switches cleanly back to Live Microphone.
      await tapKey(tester, 'lesson_quiet_pill');
      expect(st.quietModeEnabled, isFalse);
      expect(MicPitchEngine.instance.isListening, isTrue);
      expect(find.byKey(const Key('lesson_quiet_pill')), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Close X calls onExit', (tester) async {
      var exited = 0;
      await pumpAt(
        tester,
        kTablet,
        session(exercises: [
          {'type': 'multiple_choice', 'prompt': 'Pick C', 'choices': ['C', 'D'], 'correct_index': 0}
        ], onExit: () => exited++),
        scaffold: false,
      );
      await tapKey(tester, 'lesson_close_btn');
      expect(exited, 1);
      await unmount(tester);
    });

    testWidgets('Every generated exercise type renders with zero overflow on mobile & tablet', (tester) async {
      // Collect one representative exercise per (type, notation tier) across all 9 instruments.
      final samples = <String, MapEntry<String, Map<String, dynamic>>>{};
      for (final inst in MusicTheory.instrumentOrder) {
        for (final unit in Curriculum.getUnitsForInstrument(inst)) {
          for (final rawL in (unit['lessons'] as List)) {
            final lesson = Map<String, dynamic>.from(rawL as Map);
            for (final ex in ExerciseGenerator.generateForLesson(lesson, inst, 'soprano')) {
              final key = '${ex['type']}|${MusicTheory.getNotationMode(inst)}|$inst';
              samples.putIfAbsent(key, () => MapEntry(inst, ex));
            }
          }
        }
      }
      expect(samples.length, greaterThan(15));
      final types = samples.keys.map((k) => k.split('|').first).toSet();
      for (final t in ['multiple_choice', 'mic_vocal_glide', 'echo_play', 'staff_play_phrase', 'piano_chord_build']) {
        expect(types, contains(t));
      }

      for (final size in [kMobile, kTablet]) {
        for (final s in samples.entries) {
          final inst = s.value.key;
          final ex = Map<String, dynamic>.from(s.value.value)..remove('teach_card');
          AppState.instance.setActiveInstrument(inst);
          await pumpAt(tester, size, session(instrumentId: inst, exercises: [ex]), scaffold: false);
          final err = tester.takeException();
          expect(err, isNull, reason: '${s.key} @ $size');
          final isVoice = MusicTheory.getNotationMode(inst) == MusicTheory.notationPitchBarOnly;
          if (isVoice && ex['type'] != 'multiple_choice' && ex['type'] != 'rhythm_tap') {
            expect(find.byType(StaffWidget), findsNothing, reason: 'Singing shows NO staff: ${s.key}');
          }
          if (MusicTheory.getNotationMode(inst) == MusicTheory.notationStaffOnly) {
            expect(find.byType(PitchMeterWidget), findsNothing, reason: 'set-pitch never shows pitch bar: ${s.key}');
          }
          await tester.drag(find.byKey(const Key('lesson_body_scroll')), const Offset(0, -1500));
          await tester.pump(const Duration(milliseconds: 30));
          expect(tester.takeException(), isNull, reason: '${s.key} @ $size (scrolled)');
          await unmount(tester);
        }
      }
    });
  });

  group('Curriculum & ExerciseGenerator audit regressions', () {
    test('Unit 1 L1 basics_notes is genuinely distinct from Unit 2 spotlight across Violin/Cello/Ukulele/Flute/Dizi/Trumpet',
        () {
      const checked = [
        MusicTheory.instrumentViolin,
        MusicTheory.instrumentCello,
        MusicTheory.instrumentUkulele,
        MusicTheory.instrumentFlute,
        MusicTheory.instrumentDizi,
        MusicTheory.instrumentTrumpet,
      ];
      for (final inst in checked) {
        final units = Curriculum.getUnitsForInstrument(inst);
        final u1L1 = Map<String, dynamic>.from((units[0]['lessons'] as List).first as Map);
        final u2Lessons = (units[1]['lessons'] as List).cast<Map>();
        final u2Spot = Map<String, dynamic>.from(
          u2Lessons.firstWhere((l) => l['id'] != 'ear_echo_play'),
        );
        final ex1 = ExerciseGenerator.generateForLesson(u1L1, inst);
        final ex2 = ExerciseGenerator.generateForLesson(u2Spot, inst);

        expect(ex1, isNotEmpty, reason: inst);
        expect(ex2, isNotEmpty, reason: inst);
        expect(ex1.first['teach_card'], isA<Map>(), reason: '$inst Unit 1 L1 needs Teach Card');
        expect(ex1.first['prompt'], isNot(ex2.first['prompt']),
            reason: '$inst Unit 1 L1 must not duplicate Unit 2 spotlight');
      }

      // Violin: open strings G3-D4-A4-E5 only.
      final vExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentViolin);
      for (final ex in vExs) {
        expect(ex['type'], 'bowed_play_along');
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(const {55, 62, 69, 76}, contains(m), reason: 'Violin Day-1 must be open strings only');
        }
      }

      // Cello: open strings C2-G2-D3-A3 only in Bass clef.
      final cExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentCello);
      for (final ex in cExs) {
        expect(ex['type'], 'bowed_play_along');
        expect(ex['clef'], 'bass');
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(const {36, 43, 50, 57}, contains(m), reason: 'Cello Day-1 must be open strings only');
        }
      }

      // Ukulele: dedicated 4 open strings ukulele_string_find (G-C-E-A).
      final uExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentUkulele);
      expect(uExs.length, 4);
      expect(uExs.every((e) => e['type'] == 'ukulele_string_find'), isTrue);
      expect(uExs.map((e) => e['target_string']).toList(), [0, 1, 2, 3]);

      // Flute: left-hand trio B4-A4-G4 only (NO Low C4 = 60).
      final fExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentFlute);
      for (final ex in fExs) {
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(const {67, 69, 71}, contains(m), reason: 'Flute Day-1 must stay on B4-A4-G4');
        }
      }

      // Dizi: top 3 holes D5-E5-F#5 only (NO Low A4=69 or half-hole C5=72).
      final dExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentDizi);
      for (final ex in dExs) {
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(const {74, 76, 78}, contains(m), reason: 'Dizi Day-1 must stay on top 3 holes D5-E5-F#5');
        }
      }

      // Trumpet: easy open/simple valves Bb3-C4-D4-F4 only (NO chromatic 1-2-3 B3=59).
      final tExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentTrumpet);
      for (final ex in tExs) {
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(const {58, 60, 62, 65}, contains(m), reason: 'Trumpet Day-1 must avoid chromatic B3');
        }
      }
    });

    test('Unit 2 fallback, Unit 5 & Unit 6 Songbook milestones are valid and non-duplicate', () {
      final validSongIds = SongbookCatalog.songs.map((s) => '${s['id']}').toSet();
      for (final inst in MusicTheory.instrumentOrder) {
        final units = Curriculum.getUnitsForInstrument(inst);
        final isOta = inst == MusicTheory.instrumentOtamatone;
        final isTheory = inst == MusicTheory.instrumentTheory;
        expect(units.length, isTheory ? 5 : (isOta ? 1 : 6));
        final seenSongIds = <String>{};
        for (var uIdx = 0; uIdx < units.length; uIdx++) {
          final ms = units[uIdx]['song_milestone'] as Map?;
          expect(ms, isNotNull, reason: '$inst Unit ${uIdx + 1} must have a song_milestone');
          final mode = '${ms!['mode']}';
          final sid = '${ms['song_id']}';
          expect(seenSongIds.add('$mode:$sid'), isTrue,
              reason: '$inst Unit ${uIdx + 1} duplicated milestone $mode:$sid');
          if (mode == 'songbook') {
            expect(validSongIds, contains(sid), reason: '$inst Unit ${uIdx + 1} invalid songbook id $sid');
          }
        }
        if (inst != MusicTheory.instrumentVoice && !isOta) {
          expect(units[1]['song_milestone']['song_id'], isNot('hot_cross_groove'),
              reason: '$inst Unit 2 must not duplicate Unit 1 hot_cross_groove');
        }
      }
    });

    test('Guitar staff_play_first_notes uses Unit-1 sounding range [48, 50, 52, 53, 55]', () {
      final exs = ExerciseGenerator.generateLesson(
        'staff_play_first_notes',
        instrumentId: MusicTheory.instrumentGuitar,
      );
      expect(exs.first['teach_card'], isA<Map>());
      expect((exs.first['teach_card'] as Map)['midis'], [48, 50, 52, 53, 55]);
      final allNotes = <int>{};
      for (final ex in exs) {
        expect(ex['type'], 'staff_play_phrase');
        for (final m in (ex['notes'] as List).cast<int>()) {
          allNotes.add(m);
        }
      }
      expect(allNotes, {48, 50, 52, 53, 55});
    });

    test('Teach Cards exist on Piano/Voice basics_notes, scales_major_play, and Bass-clef Piano phrases', () {
      final pBasics = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentPiano);
      expect(pBasics.first['teach_card'], isA<Map>());

      final vBasics = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentVoice);
      expect(vBasics.first['teach_card'], isA<Map>());
      expect((vBasics.first['teach_card'] as Map).containsKey('clef'), isFalse);
      for (final ex in vBasics) {
        expect('${ex['prompt']} ${ex['hint']}'.toLowerCase(), isNot(contains('sing or play')));
      }

      for (final inst in MusicTheory.instrumentOrder) {
        final maj = ExerciseGenerator.generateLesson('scales_major_play', instrumentId: inst);
        expect(maj.first['teach_card'], isA<Map>(), reason: '$inst scales_major_play needs Teach Card');
      }

      // Piano Units 4 & 6 include hands-on Bass-clef staff_play_phrase exercises.
      final pPop = ExerciseGenerator.generateLesson('pop_four_chord_formula', instrumentId: MusicTheory.instrumentPiano);
      expect(pPop.any((e) => e['type'] == 'staff_play_phrase' && e['clef'] == 'bass'), isTrue);
      final pGrand = ExerciseGenerator.generateLesson('multi_oct_ledger_grand', instrumentId: MusicTheory.instrumentPiano);
      expect(pGrand.any((e) => e['type'] == 'staff_play_phrase' && e['clef'] == 'bass'), isTrue);
    });

    test('Voice calibrated range snaps to white keys and clamps Unit 6 peak notes', () {
      AppState.instance.setPersonalVocalRange(52, 68); // E3..G#4 -> lo+2 would be F#3 (54)!
      final basics = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentVoice);
      final root = (basics.first['tonic_midi'] as num).toInt();
      expect(MusicTheory.isBlackKey(root), isFalse, reason: 'calibrated vocal home $root must snap to a white key');

      final u6Scales = ExerciseGenerator.generateLesson(
        'multi_oct_2oct_scales',
        instrumentId: MusicTheory.instrumentVoice,
      );
      for (final ex in u6Scales) {
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(m, lessThanOrEqualTo(68), reason: 'Unit 6 vocal note $m exceeds calibrated high 68');
        }
      }
      final u6Range = ExerciseGenerator.generateLesson(
        'multi_oct_range_explorer',
        instrumentId: MusicTheory.instrumentVoice,
      );
      for (final ex in u6Range) {
        for (final m in (ex['target_midis'] as List).cast<int>()) {
          expect(m, lessThanOrEqualTo(68), reason: 'Unit 6 range explorer note $m exceeds calibrated high 68');
        }
      }
    });

    test('World scales differentiate Flamenco from Hijaz, strip Guitar/Piano on Voice & remove quiz spoilers', () {
      final exs = ExerciseGenerator.generateLesson(
        'world_hijaz_raga',
        instrumentId: MusicTheory.instrumentVoice,
      );
      final hijazMidis = (exs[1]['target_midis'] as List).cast<int>();
      final flamencoMidis = (exs[2]['target_midis'] as List).cast<int>();
      expect(flamencoMidis, isNot(equals(hijazMidis)),
          reason: 'Spanish Flamenco #2 must be melodically distinct from Maqam Hijaz #1');

      for (final lessonId in const ['world_east_asian', 'world_hijaz_raga', 'world_blues_celtic']) {
        final wExs = ExerciseGenerator.generateLesson(lessonId, instrumentId: MusicTheory.instrumentVoice);
        for (final ex in wExs) {
          final text = '${ex['prompt']} ${ex['hint']}'.toLowerCase();
          expect(text, isNot(contains('guitar')), reason: '$lessonId leaked Guitar on Voice');
          expect(text, isNot(contains('piano')), reason: '$lessonId leaked Piano on Voice');
          expect(text, isNot(contains('e – f – g#')), reason: '$lessonId leaked letter formula on Voice');
        }
        // Final MCQ quiz hint must not spoil the answer culture!
        final quiz = wExs.last;
        expect(quiz['type'], 'multiple_choice');
        final hint = '${quiz['hint']}'.toLowerCase();
        for (final spoiler in const ['china', 'chinese', 'india', 'indian', 'hindustani', 'blues', 'african-american']) {
          expect(hint, isNot(contains(spoiler)), reason: 'Spoiler "$spoiler" in $lessonId quiz hint: $hint');
        }
      }
    });

    test('anchorStringsBetween requires matching finger numbers (no impossible anchor tips)', () {
      // Guitar impossible pairs must NOT report false anchors.
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentGuitar, 'Am', 'F'), [4]);
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentGuitar, 'Em', 'C'), isEmpty);
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentGuitar, 'Am', 'Dm'), isEmpty);
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentGuitar, 'Em', 'Am'), isEmpty);
      // Guitar genuine anchor pair C -> Am shares D fret 2 (finger 2) & B fret 1 (finger 1).
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentGuitar, 'C', 'Am'), [2, 4]);
      // Ukulele G -> D changes finger 1 -> 2 on C fret 2, so NO anchor!
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentUkulele, 'G', 'D'), isEmpty);
      // Ukulele Am -> F shares G fret 2 (finger 2).
      expect(LessonSessionScreen.anchorStringsBetween(MusicTheory.instrumentUkulele, 'Am', 'F'), [0]);
    });
  });

  group('LessonSessionScreen UX & mobile 360x740 regressions', () {
    testWidgets('Teach Card hides redundant Quick Guide prompt and fits GOT IT above the fold on 360x740',
        (tester) async {
      for (final pair in const [
        (MusicTheory.instrumentPiano, 'basics_notes'),
        (MusicTheory.instrumentVoice, 'basics_notes'),
        (MusicTheory.instrumentPiano, 'staff_play_first_notes'),
      ]) {
        AppState.instance.setActiveInstrument(pair.$1);
        final exs = ExerciseGenerator.generateLesson(pair.$2, instrumentId: pair.$1);
        await pumpAt(tester, kMobile, session(instrumentId: pair.$1, exercises: exs), scaffold: false);
        expect(find.byType(LessonTeachCard), findsOneWidget);
        expect(find.byKey(const Key('lesson_prompt_card')), findsNothing);
        final btnRect = tester.getRect(find.byKey(const Key('teach_continue_btn')));
        expect(btnRect.bottom, lessThanOrEqualTo(kMobile.height),
            reason: '${pair.$1}/${pair.$2} GOT IT button clipped below y=740 (${btnRect.bottom})');
        expect(tester.takeException(), isNull);
        await unmount(tester);
      }
    });

    testWidgets('Bowed Wait mode hides BPM buttons, uses on-demand Virtual Violin & fits 360x740',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentViolin);
      final exs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentViolin);
      final exNoTeach = Map<String, dynamic>.from(exs.first)..remove('teach_card');
      await pumpAt(
        tester,
        kMobile,
        session(instrumentId: MusicTheory.instrumentViolin, exercises: [exNoTeach]),
        scaffold: false,
      );
      expect(find.text('-10 BPM'), findsNothing);
      expect(find.text('+10 BPM'), findsNothing);
      expect(find.byKey(const Key('bowed_start_metro_btn')), findsNothing);

      final staff = tester.widget<StaffWidget>(find.byKey(const Key('bowed_staff')));
      expect(staff.height, 116);
      // Default: read-only FingeringGuideStrip + thin PitchMeter + MicStatusPill, NO virtual BowedStringWidget!
      expect(find.byType(FingeringGuideStrip), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(find.byType(MicStatusPill), findsOneWidget);
      expect(find.byType(BowedStringWidget), findsNothing);
      expect(tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
          lessThanOrEqualTo(kMobile.height));

      // Tapping Virtual Violin expands interactive BowedStringWidget cleanly within 360x740.
      await tapKey(tester, 'virtual_instrument_toggle_btn');
      final board = tester.widget<BowedStringWidget>(find.byType(BowedStringWidget));
      expect(board.height, 188);
      final boardRect = tester.getRect(find.byType(BowedStringWidget));
      expect(boardRect.bottom, lessThanOrEqualTo(kMobile.height),
          reason: 'Bowed fingerboard clipped below y=740 (${boardRect.bottom})');

      // Enabling Metronome reveals BPM controls.
      await tapKey(tester, 'bowed_mode_btn');
      expect(find.text('-10 BPM'), findsOneWidget);
      expect(find.text('+10 BPM'), findsOneWidget);
      expect(find.byKey(const Key('bowed_start_metro_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Fretted Swipe-to-Strum auto-submits when chord matches (and ignores mismatch)', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentGuitar);
      await pumpAt(
        tester,
        kMobile,
        session(
          instrumentId: MusicTheory.instrumentGuitar,
          exercises: const [
            {
              'type': 'guitar_chord_build',
              'prompt': 'Build & Strum E Minor (Em)!',
              'hint': 'Fret 2 on A and D strings.',
              'chord_symbol': 'Em',
              'show_guide': true,
              'timbre': 'guitar',
            }
          ],
        ),
        scaffold: false,
      );
      final st = sessionState(tester);
      final boardState = tester.state<GuitarFretboardState>(find.byType(GuitarFretboardWidget));
      final origin = tester.getTopLeft(find.byType(GuitarFretboardWidget));

      // Swiping before building the chord lets the user audition without failing.
      boardState.simulateSwipeStrum('D');
      await tester.pump(const Duration(milliseconds: 50));
      expect(st.isAnswered, isFalse);

      // Place Em (A fret 2, D fret 2) and swipe-to-strum -> auto-submits!
      await tester.tapAt(origin + boardState.fretPoint(1, 2));
      await tester.tapAt(origin + boardState.fretPoint(2, 2));
      await tester.pump(const Duration(milliseconds: 30));
      expect(boardState.matchesChord('Em'), isTrue);

      boardState.simulateSwipeStrum('D');
      await tester.pump(const Duration(milliseconds: 50));
      expect(st.isAnswered, isTrue);
      expect(st.correctCount, 1);
      expect(find.textContaining('Awesome strumming'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Chord progression preserves true anchor strings on advance (Guitar C -> Am)', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentGuitar);
      await pumpAt(
        tester,
        kTablet,
        session(
          instrumentId: MusicTheory.instrumentGuitar,
          exercises: const [
            {
              'type': 'chord_progression',
              'instrument_id': MusicTheory.instrumentGuitar,
              'prompt': 'Switch C -> Am!',
              'hint': 'Keep anchor fingers planted.',
              'chords': ['C', 'Am'],
              'bpm': 72,
              'timbre': 'guitar',
            }
          ],
        ),
        scaffold: false,
      );
      final board0 = tester.state<GuitarFretboardState>(find.byType(GuitarFretboardWidget));
      final origin = tester.getTopLeft(find.byType(GuitarFretboardWidget));
      // Build C: [-1, 3, 2, 0, 1, 0]
      await tester.tapAt(origin + board0.fretPoint(1, 3));
      await tester.tapAt(origin + board0.fretPoint(2, 2));
      await tester.tapAt(origin + board0.fretPoint(4, 1));
      await tester.pump(const Duration(milliseconds: 300));

      // Now on Am: anchor strings 2 (D fret 2) & 4 (B fret 1) stay planted!
      final board1 = tester.state<GuitarFretboardState>(find.byType(GuitarFretboardWidget));
      expect(board1.placedFrets, [-1, 0, 2, 0, 1, 0]);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Flute/Dizi/Trumpet default to read-only FingeringGuideStrip and expand Virtual on demand within 360x740',
        (tester) async {
      // Flute Unit 1: default shows read-only FingeringGuideStrip + MicStatusPill, NO WindFingeringWidget/blow_check_btn.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentFlute);
      final fExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentFlute);
      final fNoTeach = Map<String, dynamic>.from(fExs.first)..remove('teach_card');
      await pumpAt(
        tester,
        kMobile,
        session(instrumentId: MusicTheory.instrumentFlute, exercises: [fNoTeach]),
        scaffold: false,
      );
      expect(find.byType(FingeringGuideStrip), findsOneWidget);
      expect(find.byType(WindFingeringWidget), findsNothing);
      expect(find.byKey(const Key('blow_check_btn')), findsNothing);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
          lessThanOrEqualTo(kMobile.height));
      expect(tester.getRect(find.byKey(const Key('quiet_room_btn'))).bottom, lessThanOrEqualTo(kMobile.height));

      // Tapping Virtual Flute expands interactive WindFingeringWidget + BLOW & CHECK within 360x740.
      await tapKey(tester, 'virtual_instrument_toggle_btn');
      final wind = tester.widget<WindFingeringWidget>(find.byType(WindFingeringWidget));
      expect(wind.interactiveMode, isTrue);
      expect(wind.showFingering, isTrue);
      expect(find.byKey(const Key('blow_check_btn')), findsOneWidget);
      expect(tester.getRect(find.byKey(const Key('blow_check_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      expect(tester.getRect(find.byKey(const Key('quiet_room_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      await unmount(tester);

      // Dizi Unit 1: default shows read-only FingeringGuideStrip (6-hole vectors), NO WindFingeringWidget/blow_check_btn.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentDizi);
      final dExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentDizi);
      final dNoTeach = Map<String, dynamic>.from(dExs.first)..remove('teach_card');
      await pumpAt(
        tester,
        kMobile,
        session(instrumentId: MusicTheory.instrumentDizi, exercises: [dNoTeach]),
        scaffold: false,
      );
      expect(find.byType(FingeringGuideStrip), findsOneWidget);
      expect(find.byType(DiziHolesMiniWidget), findsWidgets);
      expect(find.byType(WindFingeringWidget), findsNothing);
      expect(find.byKey(const Key('blow_check_btn')), findsNothing);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
          lessThanOrEqualTo(kMobile.height));

      // Tapping Virtual Dizi expands interactive WindFingeringWidget + BLOW & CHECK cleanly within 360x740.
      await tapKey(tester, 'virtual_instrument_toggle_btn');
      final diziWind = tester.widget<WindFingeringWidget>(find.byType(WindFingeringWidget));
      expect(diziWind.interactiveMode, isTrue);
      expect(diziWind.showFingering, isTrue);
      expect(find.byKey(const Key('blow_check_btn')), findsOneWidget);
      expect(tester.getRect(find.byKey(const Key('blow_check_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      expect(tester.getRect(find.byKey(const Key('quiet_room_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      await unmount(tester);

      // Trumpet Unit 1 on 360x740: default shows read-only FingeringGuideStrip + TrumpetValvesMiniWidget, NO TrumpetValveWidget.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTrumpet);
      final tExs = ExerciseGenerator.generateLesson('basics_notes', instrumentId: MusicTheory.instrumentTrumpet);
      await pumpAt(
        tester,
        kMobile,
        session(instrumentId: MusicTheory.instrumentTrumpet, exercises: [tExs[1]]),
        scaffold: false,
      );
      final tStaff = tester.widget<StaffWidget>(find.byKey(const Key('wb_staff')));
      expect(tStaff.height, 104);
      expect(find.byType(FingeringGuideStrip), findsOneWidget);
      expect(find.byType(TrumpetValvesMiniWidget), findsWidgets);
      expect(find.byType(TrumpetValveWidget), findsNothing);
      expect(find.byKey(const Key('blow_check_btn')), findsNothing);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(tester.getRect(find.byKey(const Key('virtual_instrument_toggle_btn'))).bottom,
          lessThanOrEqualTo(kMobile.height));

      // Tapping Virtual Trumpet expands interactive TrumpetValveWidget + BLOW + Quiet Room above y=740.
      await tapKey(tester, 'virtual_instrument_toggle_btn');
      expect(find.byType(TrumpetValveWidget), findsOneWidget);
      expect(tester.getRect(find.byKey(const Key('blow_check_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      expect(tester.getRect(find.byKey(const Key('quiet_room_btn'))).bottom, lessThanOrEqualTo(kMobile.height));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Mobile scale stage caps staff to 8 notes, uses summary pill & sliding 5-fret window',
        (tester) async {
      // Multi-octave Ukulele scale: 12 notes spanning frets 0..10.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentUkulele);
      await pumpAt(
        tester,
        kMobile,
        session(
          instrumentId: MusicTheory.instrumentUkulele,
          exercises: const [
            {
              'type': 'scale_play',
              'instrument_id': MusicTheory.instrumentUkulele,
              'scale_id': 'major',
              'prompt': 'Extended Ukulele Scale',
              'target_midis': [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79],
              'start_fret': 1,
              'num_frets': 10,
              'timbre': 'ukulele',
            }
          ],
        ),
        scaffold: false,
      );
      final staff = tester.widget<StaffWidget>(find.byKey(const Key('scale_staff')));
      expect(staff.midis.length, 8);
      expect(find.byKey(const Key('scale_step_summary_pill')), findsOneWidget);
      expect(find.byKey(const Key('scale_pill_0')), findsNothing);
      final uke = tester.widget<UkuleleFretboardWidget>(find.byType(UkuleleFretboardWidget));
      expect(uke.numFrets, 5);
      expect(uke.startFret, 1);
      await unmount(tester);

      // High-fret target note (G5 = A string fret 10) slides the 5-fret window up the neck!
      await pumpAt(
        tester,
        kMobile,
        session(
          instrumentId: MusicTheory.instrumentUkulele,
          exercises: const [
            {
              'type': 'scale_play',
              'instrument_id': MusicTheory.instrumentUkulele,
              'scale_id': 'major',
              'prompt': 'High Ukulele Scale',
              'target_midis': [79, 77, 76, 74, 72, 69, 67, 65, 64, 60],
              'start_fret': 1,
              'num_frets': 10,
              'timbre': 'ukulele',
            }
          ],
        ),
        scaffold: false,
      );
      final highUke = tester.widget<UkuleleFretboardWidget>(find.byType(UkuleleFretboardWidget));
      expect(highUke.numFrets, 5);
      expect(highUke.startFret, 6, reason: '5-fret window slides to frets 6–10 for G5 (fret 10)');
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Singing mic pitch has single Quiet Room CTA and Echo suppresses duplicate Replay button',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpAt(
        tester,
        kMobile,
        session(
          instrumentId: MusicTheory.instrumentVoice,
          exercises: const [
            {
              'type': 'mic_pitch_match',
              'prompt': 'Sing C4!',
              'target_midi': 60,
              'timbre': 'voice',
            }
          ],
        ),
        scaffold: false,
      );
      expect(find.byKey(const Key('fallback_toggle_btn')), findsOneWidget);
      expect(find.byKey(const Key('quiet_room_btn')), findsNothing,
          reason: 'Singing Live Mic mode shows 1 concise Quiet Room CTA, not two redundant buttons');
      await unmount(tester);

      // Echo play suppresses duplicate echo_replay_btn when prompt card shows listen_again_btn.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      final echoExs = ExerciseGenerator.generateLesson('ear_echo_play', instrumentId: MusicTheory.instrumentPiano);
      final echoNoTeach = Map<String, dynamic>.from(echoExs.first)..remove('teach_card');
      await pumpAt(
        tester,
        kMobile,
        session(instrumentId: MusicTheory.instrumentPiano, exercises: [echoNoTeach]),
        scaffold: false,
      );
      expect(find.byKey(const Key('listen_again_btn')), findsOneWidget);
      expect(find.byKey(const Key('echo_replay_btn')), findsNothing);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  group('ProfileScreen Audio-Visual Sync', () {
    for (final entry in kSizes.entries) {
      testWidgets('sync presets persist to AppState and update AudioEngine at ${entry.key}', (tester) async {
        await pumpAt(tester, entry.value, const ProfileScreen(), scaffold: false);
        expect(find.byKey(const Key('audio_sync_value_lbl')), findsOneWidget);
        expect(AppState.instance.audioSyncOffsetMs, AppState.audioSyncAuto);

        await tapKey(tester, 'audio_sync_preset_180');
        expect(AppState.instance.audioSyncOffsetMs, 180);
        expect(AudioEngine.instance.syncOffsetMs, 180);
        expect(find.text('180 ms'), findsOneWidget);

        await tapKey(tester, 'audio_sync_preset_60');
        expect(AppState.instance.audioSyncOffsetMs, 60);
        expect(AudioEngine.instance.syncOffsetMs, 60);

        await tapKey(tester, 'audio_sync_preset_-1');
        expect(AppState.instance.audioSyncOffsetMs, AppState.audioSyncAuto);
        expect(AudioEngine.instance.syncOffsetMs, -1);
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  });
}
