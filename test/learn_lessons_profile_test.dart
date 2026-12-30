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
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/lesson_summary_view.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';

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
