import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/composition_evaluator.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/screens/badges_screen.dart';
import 'package:mulingo/screens/daily_pitch_screen.dart';
import 'package:mulingo/screens/learn_path_screen.dart';
import 'package:mulingo/screens/main_shell.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/practice_hub_screen.dart';
import 'package:mulingo/screens/practice_studio_screen.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/screens/sight_reading_sprint_screen.dart';
import 'package:mulingo/screens/theory_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/bowed_string_widget.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/melody_composer_widget.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/trumpet_valve_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);
const Map<String, Size> kSizes = {'mobile 360x740': kMobile, 'tablet 1280x800': kTablet};

Future<void> pumpScreen(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: UITheme.bgMain,
        body: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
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

/// Scrolls the first vertical scrollable down in steps, checking for overflow.
Future<void> scrollThrough(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    await tester.drag(scrollables.first, const Offset(0, -500), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  }
  // Let any ballistic fling settle so later ensureVisible/tap calls are stable.
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(milliseconds: 100));
}

void resetAppState() {
  final app = AppState.instance;
  app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
  app.todayOverride = '';
  app.loadStateSync();
  AudioEngine.instance.clearEventLog();
}

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(resetAppState);

  // ---------------------------------------------------------------------------
  // PracticeHubScreen
  // ---------------------------------------------------------------------------
  group('PracticeHubScreen', () {
    for (final entry in kSizes.entries) {
      testWidgets('4-tab hub switches Daily / Sight-Read / Studio / Compose without overflow at ${entry.key}',
          (tester) async {
        final key = GlobalKey<PracticeHubScreenState>();
        await pumpScreen(tester, entry.value, PracticeHubScreen(key: key));
        expect(tester.takeException(), isNull);
        final mobile = entry.value.width < 560;
        expect(find.text(mobile ? 'Daily' : 'Daily Pitch'), findsOneWidget);
        expect(find.text(mobile ? 'Sprint' : 'Sight-Read'), findsOneWidget);
        expect(find.text(mobile ? 'Studio' : 'Free Studio'), findsOneWidget);
        expect(find.text(mobile ? 'Compose' : 'Compose & Scales'), findsOneWidget);
        final tabH = tester.getSize(find.byKey(const Key('practice_tab_daily'))).height;
        expect(tabH, greaterThanOrEqualTo(mobile ? 48 : 42));
        // All four sub-screens are mounted in the IndexedStack.
        expect(find.byType(DailyPitchScreen, skipOffstage: false), findsOneWidget);
        expect(find.byType(SightReadingSprintScreen, skipOffstage: false), findsOneWidget);
        expect(find.byType(PracticeStudioScreen, skipOffstage: false), findsOneWidget);
        expect(find.byType(TheoryScreen, skipOffstage: false), findsOneWidget);
        expect(key.currentState!.activeMode, 'daily');
        expect(find.text('Daily Pitch Training'), findsOneWidget);

        await tapKey(tester, 'practice_tab_sprint');
        await tester.pump(const Duration(milliseconds: 100));
        expect(key.currentState!.activeMode, 'sprint');
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'practice_tab_studio');
        await tester.pump(const Duration(milliseconds: 100));
        expect(key.currentState!.activeMode, 'studio');
        expect(find.text('Free-Play Studio'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'practice_tab_compose');
        await tester.pump(const Duration(milliseconds: 100));
        expect(key.currentState!.activeMode, 'compose');
        expect(find.byType(MelodyComposerWidget), findsOneWidget);
        expect(find.byKey(const Key('theory_subtab_track')), findsNothing);
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'practice_tab_daily');
        await tester.pump(const Duration(milliseconds: 100));
        expect(key.currentState!.activeMode, 'daily');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('subtabNotifier drives the hub and switching stops mics, sprint & metronome', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      final notifier = ValueNotifier<int>(MulingoRouter.practiceSubDailyPitch);
      addTearDown(notifier.dispose);
      final key = GlobalKey<PracticeHubScreenState>();
      await pumpScreen(tester, kTablet, PracticeHubScreen(key: key, subtabNotifier: notifier));
      final hub = key.currentState!;

      // Daily siren warm-up stops when leaving the tab.
      hub.dailyKey.currentState!.toggleSirenWarmup();
      await tester.pump();
      expect(hub.dailyKey.currentState!.micMode, 'siren_warmup');
      notifier.value = MulingoRouter.practiceSubStudio;
      await tester.pump(const Duration(milliseconds: 100));
      expect(hub.activeIndex, MulingoRouter.practiceSubStudio);
      expect(hub.dailyKey.currentState!.micMode, '');

      // Studio metronome + drone stop when switching away.
      hub.studioKey.currentState!.setStudioMetronome(true);
      hub.studioKey.currentState!.setStudioDrone(55);
      await tester.pump(const Duration(milliseconds: 100));
      expect(hub.studioKey.currentState!.isStudioMetronomeOn, isTrue);
      await tapKey(tester, 'practice_tab_sprint');
      await tester.pump(const Duration(milliseconds: 100));
      expect(notifier.value, MulingoRouter.practiceSubSightRead);
      expect(hub.studioKey.currentState!.isStudioMetronomeOn, isFalse);
      expect(hub.studioKey.currentState!.studioDroneMidi, -1);

      // A running sprint stops when switching back to Daily Pitch.
      hub.sprintKey.currentState!.startSprint();
      await tester.pump(const Duration(milliseconds: 100));
      expect(hub.sprintKey.currentState!.isRunning, isTrue);
      hub.selectMode('daily');
      await tester.pump(const Duration(milliseconds: 100));
      expect(hub.sprintKey.currentState!.isRunning, isFalse);
      expect(hub.activeMode, 'daily');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 500));
    });
  });

  // ---------------------------------------------------------------------------
  // DailyPitchScreen
  // ---------------------------------------------------------------------------
  group('DailyPitchScreen', () {
    for (final entry in kSizes.entries) {
      testWidgets('renders hero, 3 modes, vocal tools & ear lab without overflow at ${entry.key}', (tester) async {
        AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
        await pumpScreen(tester, entry.value, const DailyPitchScreen());
        expect(tester.takeException(), isNull);
        expect(find.text('Daily Pitch Training'), findsOneWidget);
        expect(find.byKey(const Key('daily_xp_pill')), findsOneWidget);
        expect(find.text('2 Min Daily Boost'), findsOneWidget);
        for (final id in ['mixed', 'mic', 'ear']) {
          expect(find.byKey(Key('daily_start_$id')), findsOneWidget);
        }
        expect(find.byKey(const Key('daily_guided_warmup')), findsOneWidget);
        expect(find.byKey(const Key('daily_detect_range')), findsOneWidget);
        expect(find.byKey(const Key('daily_key_anchor')), findsOneWidget);
        expect(find.byKey(const Key('daily_ear_lab')), findsOneWidget);
        await scrollThrough(tester);
        // Start the guided warm-up so the live pitch lane shows too.
        await tapKey(tester, 'daily_guided_warmup');
        expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('mode CTA launches daily pitch via router and mode callback', (tester) async {
      var routed = 0;
      String? mode;
      await pumpScreen(tester, kTablet, DailyPitchScreen(router: MulingoRouter(onStartDailyPitch: () => routed++)));
      await tapKey(tester, 'daily_start_mixed');
      expect(routed, 1);
      await pumpScreen(tester, kTablet, DailyPitchScreen(onLaunchDailyPitch: (m) => mode = m));
      await tapKey(tester, 'daily_start_ear');
      expect(mode, 'ear');
    });

    testWidgets('2-step range calibration (quiet-room taps) saves personal vocal range', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpScreen(tester, kMobile, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isFalse);
      await tapKey(tester, 'daily_detect_range');
      expect(state.calibrationStep, 1);
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      await tapKey(tester, 'daily_calib_note_50');
      expect(state.calibrationStep, 2);
      await tapKey(tester, 'daily_calib_note_67');
      expect(state.calibrationStep, 0);
      final pr = AppState.instance.getPersonalVocalRange();
      expect(pr['calibrated'], isTrue);
      expect(pr['low'], 50);
      expect(pr['high'], 67);
      expect(find.textContaining('My Range: D3 – G4'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mic-sample calibration path + pure range math', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpScreen(tester, kTablet, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      await tapKey(tester, 'daily_detect_range');
      for (var i = 0; i < 32; i++) {
        state.feedCalibrationSample(52.0);
      }
      expect(state.calibrationStep, 2);
      // Let the step-2 gap pass, then hum high.
      await tester.pump(const Duration(milliseconds: 800));
      for (var i = 0; i < 32; i++) {
        state.feedCalibrationSample(66.0);
      }
      await tester.pump();
      expect(state.calibrationStep, 0);
      final pr = AppState.instance.getPersonalVocalRange();
      expect(pr['low'], 52);
      expect(pr['high'], 66);

      final est = DailyPitchScreen.computeCalibratedRange(60.0, 62.0);
      expect(est['estimated'], isTrue);
      expect((est['high'] as int) - (est['low'] as int), DailyPitchScreen.calibEstSpan);
      expect(DailyPitchScreen.computeCalibratedRange(-1, -1)['low'], -1);
      expect(DailyPitchScreen.computeWarmupHomeForRange(55, 72), 60);
    });

    testWidgets('3-step guided warm-up with Simulate Step awards +25 XP', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpScreen(tester, kMobile, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      final xpBefore = AppState.instance.todayXp;
      await tapKey(tester, 'daily_guided_warmup');
      expect(state.isGuidedWarmupActive, isTrue);
      expect(state.warmupStage, 1);
      expect(find.text('Stop Warm-Up (1/3)'), findsOneWidget);
      await tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 2);
      await tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 3);
      await tapKey(tester, 'daily_warmup_simulate');
      expect(state.isGuidedWarmupActive, isFalse);
      expect(state.lastWarmupXp, DailyPitchScreen.warmupXp);
      expect(AppState.instance.todayXp, xpBefore + DailyPitchScreen.warmupXp);
      expect(find.textContaining('Warm-Up complete! +25 XP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('60s siren warm-up counts down and stops cleanly; Key Anchor plays', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpScreen(tester, kTablet, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      await tapKey(tester, 'daily_siren_warmup');
      expect(state.micMode, 'siren_warmup');
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('Stop Siren (5'), findsOneWidget);
      await tapKey(tester, 'daily_siren_warmup');
      expect(state.micMode, '');
      AudioEngine.instance.clearEventLog();
      await tapKey(tester, 'daily_key_anchor');
      expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'), isNotEmpty);
      expect(find.textContaining('Key Anchor:'), findsOneWidget);
    });

    testWidgets('Interval & Chord Quality Ear Lab cards play audio', (tester) async {
      await pumpScreen(tester, kTablet, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      for (final iv in MusicTheory.intervalMnemonics) {
        expect(find.byKey(Key('daily_interval_${iv['semis']}')), findsOneWidget);
      }
      AudioEngine.instance.clearEventLog();
      await tapKey(tester, 'daily_interval_7');
      final notes = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').map((e) => e['midi']).toSet();
      expect(notes, containsAll([60, 67]));
      expect(state.labLastPlayed, 'interval:7');
      AudioEngine.instance.clearEventLog();
      await tapKey(tester, 'daily_chord_minor');
      final cn = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').map((e) => e['midi']).toSet();
      expect(cn, containsAll([60, 63, 67]));
      expect(state.labLastPlayed, 'chord:minor');
    });

    testWidgets('non-voice instruments enforce 3-tier policy (no VocalPitchLaneWidget)', (tester) async {
      for (final inst in [
        MusicTheory.instrumentPiano,
        MusicTheory.instrumentGuitar,
        MusicTheory.instrumentTrumpet,
        MusicTheory.instrumentViolin,
      ]) {
        AppState.instance.setActiveInstrument(inst);
        await pumpScreen(tester, kMobile, const DailyPitchScreen());
        expect(find.byType(VocalPitchLaneWidget), findsNothing,
            reason: '$inst must not render a vocal pitch lane in DailyPitchScreen');
        expect(find.byKey(const Key('daily_guided_warmup')), findsNothing,
            reason: '$inst must not show singing warm-up tools');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('mobile 360x740 active warm-up lane renders above button grids + horizontal range row', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await pumpScreen(tester, kMobile, const DailyPitchScreen());
      // Vocal-appropriate description (no "instrument matching" copy when singing).
      expect(find.textContaining('instrument matching'), findsNothing);
      expect(find.textContaining('vocal pitch echoes'), findsOneWidget);

      // 3 vocal range presets are packed horizontally in one row (same top y).
      final sopRect = tester.getRect(find.byKey(const Key('daily_range_soprano')));
      final altoRect = tester.getRect(find.byKey(const Key('daily_range_alto')));
      final lowRect = tester.getRect(find.byKey(const Key('daily_range_low')));
      expect((sopRect.top - altoRect.top).abs(), lessThan(2.0));
      expect((altoRect.top - lowRect.top).abs(), lessThan(2.0));

      // Start 3-Step Vocal Warm-Up: status, Simulate Step, and live pitch lane appear ABOVE the button grids.
      await tapKey(tester, 'daily_guided_warmup');
      final statusRect = tester.getRect(find.byKey(const Key('daily_mic_status')));
      final simRect = tester.getRect(find.byKey(const Key('daily_warmup_simulate')));
      final laneRect = tester.getRect(find.byKey(const Key('daily_tuner_lane')));
      final rangeTrayRect = tester.getRect(find.byKey(const Key('daily_range_segmented')));
      final sirenRect = tester.getRect(find.byKey(const Key('daily_siren_warmup')));
      expect(statusRect.bottom, lessThanOrEqualTo(simRect.top + 1));
      expect(simRect.bottom, lessThanOrEqualTo(laneRect.top + 1));
      expect(laneRect.bottom, lessThanOrEqualTo(rangeTrayRect.top + 1));
      expect(rangeTrayRect.bottom, lessThanOrEqualTo(sirenRect.top + 1));

      // Stopping manually clears stale _statusText and settles cleanly.
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      state.stopMicTest();
      await tester.pumpAndSettle();
      expect(state.statusText, isEmpty);
      expect(find.byKey(const Key('daily_mic_status')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Chord Quality Lab rows have even bottom edges at 1440x900', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      await pumpScreen(tester, const Size(1440, 900), const DailyPitchScreen());
      expect(tester.takeException(), isNull);
      final ids = [for (final ch in MusicTheory.chordQualityLab.take(5)) ch['id'] as String];
      final rects = [for (final id in ids) tester.getRect(find.byKey(Key('daily_chord_$id')))];
      final firstBottom = rects.first.bottom;
      for (final r in rects.skip(1)) {
        expect((r.bottom - firstBottom).abs(), lessThan(1.5),
            reason: 'IntrinsicHeight must align all Chord Quality Lab card bottoms on 1440x900');
      }
    });
  });

  group('Sprint', _sprintTests);
  group('Studio', _studioTests);
  group('Theory', _theoryTests);
  group('Badges', _badgesTests);
  group('Cross-Screen Audit Regressions', _crossScreenRegressionTests);
}

// =============================================================================
// Sprint tests
// =============================================================================

Future<void> sprintPumpScreen(WidgetTester tester, Size size, Widget child) async {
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
  await tester.pump(const Duration(milliseconds: 50));
}

/// Unmounts the tree so screens cancel their timers before the test ends.
Future<void> sprintUnmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> sprintTapKey(WidgetTester tester, Key key) async {
  final f = find.byKey(key);
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 20));
  await tester.tap(f);
}

String sprintLetterFor(int midi) {
  const byPc = {0: 'C', 2: 'D', 4: 'E', 5: 'F', 7: 'G', 9: 'A', 11: 'B'};
  return byPc[MusicTheory.posMod(midi, 12)] ?? 'C';
}

String sprintWrongLetterFor(int midi) {
  final right = sprintLetterFor(midi);
  return right == 'C' ? 'D' : 'C';
}

void _sprintTests() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() => AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano));

  group('SightReadingSprintScreen', () {
    for (final entry in kSizes.entries) {
      for (final inst in [
        MusicTheory.instrumentPiano,
        MusicTheory.instrumentVoice,
        MusicTheory.instrumentViolin,
        MusicTheory.instrumentDizi,
        MusicTheory.instrumentTrumpet,
        MusicTheory.instrumentGuitar,
      ]) {
        testWidgets('zero overflow $inst @ ${entry.key}', (tester) async {
          AppState.instance.setActiveInstrument(inst);
          await sprintPumpScreen(tester, entry.value, const SightReadingSprintScreen());
          expect(tester.takeException(), isNull);
          expect(find.text('Sight-Reading Sprint'), findsOneWidget);
          final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
          // Exercise the instrument-underneath view when supported.
          if (find.byKey(const Key('sprint_instrument_toggle')).evaluate().isNotEmpty) {
            state.setUseInstrumentInput(true);
            await tester.pump(const Duration(milliseconds: 50));
            expect(tester.takeException(), isNull);
            state.setUseInstrumentInput(false);
            await tester.pump(const Duration(milliseconds: 50));
          }
          // Running state + summary card must not overflow either.
          state.startSprint('sprint');
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          await tester.pump(const Duration(seconds: 61));
          await tester.pump(const Duration(milliseconds: 50));
          expect(state.isRunning, isFalse);
          expect(find.byKey(const Key('sprint_summary_card')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await sprintUnmount(tester);
        });
      }

      testWidgets('Note Pad is chunky (54dp on mobile) @ ${entry.key}', (tester) async {
        await sprintPumpScreen(tester, entry.value, const SightReadingSprintScreen());
        for (final l in SightReadingSprintScreen.noteLetters) {
          expect(find.byKey(Key('sprint_note_$l')), findsOneWidget);
        }
        final h = tester.getSize(find.byKey(const Key('sprint_note_C'))).height;
        expect(h, greaterThanOrEqualTo(entry.value == kMobile ? 54 : 52));
        await sprintUnmount(tester);
      });
    }

    testWidgets('Note Pad scoring records note mastery AND SRS memory', (tester) async {
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
      expect(state.isRunning, isFalse);

      final app = AppState.instance;
      final target = state.currentTargetMidi;
      final masteryBefore =
          (app.getInstrumentProgress(MusicTheory.instrumentPiano)['note_mastery'] as Map?)?['$target'];

      // First tap starts the sprint AND grades the answer.
      await sprintTapKey(tester, Key('sprint_note_${sprintLetterFor(target)}'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.isRunning, isTrue);
      expect(state.score, 1);
      expect(state.attempts, 1);
      expect(find.text('Score: 1'), findsOneWidget);
      expect(find.byKey(const Key('sprint_start_btn')), findsOneWidget);
      expect(find.text('STOP'), findsOneWidget);

      final masteryAfter = (app.getInstrumentProgress(MusicTheory.instrumentPiano)['note_mastery'] as Map?)?['$target'];
      expect(masteryAfter, isNotNull);
      expect(masteryAfter, isNot(equals(masteryBefore)));
      final skillMem = app.getInstrumentProgress(MusicTheory.instrumentPiano)['skill_memory'] as Map?;
      expect(skillMem?.containsKey('note_$target'), isTrue,
          reason: 'recordSkillAttempt must store SRS concept note_<midi>');

      // Second correct answer -> streak pill appears.
      final t2 = state.currentTargetMidi;
      await sprintTapKey(tester, Key('sprint_note_${sprintLetterFor(t2)}'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 2);
      expect(state.streak, 2);
      expect(find.byKey(const Key('sprint_streak_pill')), findsOneWidget);

      // Wrong answer resets streak and shows a mnemonic.
      final t3 = state.currentTargetMidi;
      await sprintTapKey(tester, Key('sprint_note_${sprintWrongLetterFor(t3)}'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 2);
      expect(state.streak, 0);
      expect(state.attempts, 3);
      expect(state.feedbackText, startsWith('Not '));
      expect(app.getMasteredNoteCount(instrumentId: MusicTheory.instrumentPiano), greaterThanOrEqualTo(0));
      expect(find.text(state.masteredPillText), findsOneWidget);

      // Stop button ends the run cleanly.
      await sprintTapKey(tester, const Key('sprint_start_btn'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.isRunning, isFalse);
      expect(find.text('START SPRINT'), findsOneWidget);
      await sprintUnmount(tester);
    });

    testWidgets('Weak Notes Focus drill finishes after 12 cards', (tester) async {
      await sprintPumpScreen(tester, kMobile, const SightReadingSprintScreen());
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
      await sprintTapKey(tester, const Key('sprint_mode_weak'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.mode, 'weak');
      expect(find.text('START DRILL'), findsOneWidget);
      expect(find.text('Card 1 / 12'), findsOneWidget);
      for (var i = 0; i < SightReadingSprintScreen.weakDrillCount; i++) {
        final t = state.currentTargetMidi;
        await sprintTapKey(tester, Key('sprint_note_${sprintLetterFor(t)}'));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.isRunning, isFalse);
      expect(state.score, SightReadingSprintScreen.weakDrillCount);
      expect(find.text('Weak Notes Drill Complete!'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await sprintUnmount(tester);
    });

    testWidgets('Accidental modifier and piano-key input grade correctly', (tester) async {
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
      await sprintTapKey(tester, const Key('sprint_acc_1'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('C♯'), findsOneWidget);
      // Toggle to Piano Keys input.
      await sprintTapKey(tester, const Key('sprint_instrument_toggle'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.isUsingInstrumentInput, isTrue);
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(find.byKey(const Key('sprint_note_pad')), findsNothing);
      state.submitMidiAnswer(state.currentTargetMidi);
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 1);
      state.stopSprint();
      await sprintUnmount(tester);
    });

    testWidgets('3-Tier policy: Voice shows pitch lane + thin meter and NO staff', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await sprintPumpScreen(tester, kMobile, const SightReadingSprintScreen());
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      final meter = tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget));
      expect(meter.thinMode, isTrue);
      expect(find.textContaining('NOTE: '), findsOneWidget);
      expect(find.text('HEARD: --'), findsOneWidget);
      // Voice has no instrument-underneath toggle; Note Pad still works.
      expect(find.byKey(const Key('sprint_instrument_toggle')), findsNothing);
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
      await sprintTapKey(tester, Key('sprint_note_${sprintLetterFor(state.currentTargetMidi)}'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 1);
      expect(find.byType(StaffWidget), findsNothing);
      state.stopSprint();
      await sprintUnmount(tester);
    });

    testWidgets('3-Tier policy: Piano shows black-ink staff and NO pitch bar', (tester) async {
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      expect(find.byType(StaffWidget), findsOneWidget);
      final staff = tester.widget<StaffWidget>(find.byType(StaffWidget));
      expect(staff.colorNotes, isFalse);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsNothing);
      await sprintUnmount(tester);
    });

    testWidgets('3-Tier policy: Violin shows staff AND thin pitch bar', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentViolin);
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(tester.widget<StaffWidget>(find.byType(StaffWidget)).colorNotes, isFalse);
      expect(tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget)).thinMode, isTrue);
      expect(find.byType(VocalPitchLaneWidget), findsNothing);
      await sprintUnmount(tester);
    });

    testWidgets('Switching active instrument rebuilds notation live', (tester) async {
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      expect(find.byType(StaffWidget), findsOneWidget);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      await sprintUnmount(tester);
    });

    testWidgets('mobile 360x740 active sprint fits Staff + Note Pad and Staff + Piano Keys 100% above the fold',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      await sprintPumpScreen(tester, kMobile, const SightReadingSprintScreen());
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));

      state.startSprint('sprint');
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('sprint_compact_header')), findsOneWidget);
      expect(find.byKey(const Key('sprint_start_btn')), findsOneWidget);
      expect(find.text('STOP'), findsOneWidget);

      // Staff height trimmed to 124–136px, and BOTH Staff & bottom row of Note Pad fit inside 740px (even < 532px MainShell viewport!).
      final staffRect = tester.getRect(find.byKey(const Key('sprint_staff')));
      expect(staffRect.height, inInclusiveRange(124.0, 136.0));
      final padRect = tester.getRect(find.byKey(const Key('sprint_note_pad')));
      expect(staffRect.top, greaterThanOrEqualTo(0));
      expect(padRect.bottom, lessThanOrEqualTo(532.0));

      // Switch to Piano Keys: BOTH Staff AND PianoWidget fit 100% above the fold too!
      await sprintTapKey(tester, const Key('sprint_instrument_toggle'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.isUsingInstrumentInput, isTrue);
      final pianoRect = tester.getRect(find.byType(PianoWidget));
      expect(pianoRect.bottom, lessThanOrEqualTo(532.0));
      expect(tester.takeException(), isNull);

      state.stopSprint();
      await tester.pumpAndSettle();
      await sprintUnmount(tester);
    });

    testWidgets('Grand Staff Piano Keys & MIDI require exact octave (G4 does not pass G3)', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      await sprintPumpScreen(tester, kTablet, const SightReadingSprintScreen());
      final state = tester.state<SightReadingSprintScreenState>(find.byType(SightReadingSprintScreen));
      // 2-tab segmented toggle shows both Note Pad and Piano Keys clearly without inverted active label.
      expect(find.byKey(const Key('sprint_input_notepad')), findsOneWidget);
      expect(find.byKey(const Key('sprint_input_instrument')), findsOneWidget);

      state.setUseInstrumentInput(true);
      await tester.pump(const Duration(milliseconds: 50));
      state.startSprint('sprint');
      await tester.pump(const Duration(milliseconds: 50));

      // Wrong octave of the same pitch class must fail on Grand Staff Piano Keys!
      final target = state.currentTargetMidi;
      final wrongOctave = target >= 60 ? target - 12 : target + 12;
      state.submitMidiAnswer(wrongOctave);
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 0, reason: 'Wrong octave $wrongOctave must not pass Grand Staff target $target');
      expect(state.feedbackText, contains('wrong octave'));

      // Wrong octave from external MIDI keyboard must also fail on Grand Staff!
      state.setUseInstrumentInput(false);
      await tester.pump(const Duration(milliseconds: 50));
      final target2 = state.currentTargetMidi;
      final wrongOctave2 = target2 >= 60 ? target2 - 12 : target2 + 12;
      state.submitMidiAnswer(wrongOctave2, fromMidi: true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 0, reason: 'MIDI wrong octave $wrongOctave2 must not pass Grand Staff target $target2');

      // Exact octave passes!
      final target3 = state.currentTargetMidi;
      state.submitMidiAnswer(target3, fromMidi: true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.score, 1);

      state.stopSprint();
      await tester.pumpAndSettle();
      await sprintUnmount(tester);
    });
  });
}

// =============================================================================
// Studio tests
// =============================================================================

const Size kStudioMobile = Size(360, 740);
const Size kStudioTablet = Size(1280, 800);

Future<GlobalKey<PracticeStudioScreenState>> pumpStudio(
  WidgetTester tester,
  Size size,
  String instrument,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final key = GlobalKey<PracticeStudioScreenState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: PracticeStudioScreen(key: key, initialInstrument: instrument),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return key;
}

Future<void> unmountStudio(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 400));
}

void _studioTests() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    AppState.instance.persistenceEnabled = false;
  });

  setUp(() => AudioEngine.instance.clearEventLog());

  group('PracticeStudioScreen', () {
    for (final size in [kStudioMobile, kStudioTablet]) {
      for (final inst in MusicTheory.instrumentOrder) {
        testWidgets('zero overflow for $inst at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
          final key = await pumpStudio(tester, size, inst);
          expect(tester.takeException(), isNull);
          expect(key.currentState!.activeTab, inst);
          expect(find.text('Free-Play Studio'), findsOneWidget);
          expect(find.byKey(const ValueKey('practice_tools_bar')), findsOneWidget);
          await unmountStudio(tester);
        });
      }
    }

    testWidgets('piano shows StaffWidget + PianoWidget and NO pitch bar', (tester) async {
      await pumpStudio(tester, kStudioTablet, MusicTheory.instrumentPiano);
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsNothing);
      expect(find.textContaining('Range: C3 – C5'), findsOneWidget);
      // Higher octave shifts the 2-octave window.
      await tester.tap(find.byKey(const ValueKey('studio_piano_oct_up')));
      await tester.pump();
      expect(find.textContaining('Range: C4 – C6'), findsOneWidget);
      // Chord audition updates info + plays a chord.
      await tester.ensureVisible(find.byKey(const ValueKey('studio_piano_chord_Am')));
      await tester.tap(find.byKey(const ValueKey('studio_piano_chord_Am')));
      await tester.pump();
      expect(find.textContaining('A Minor'), findsOneWidget);
      expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').length, greaterThanOrEqualTo(3));
      expect(tester.takeException(), isNull);
      await unmountStudio(tester);
    });

    testWidgets('voice shows pitch lane + meter and NO StaffWidget', (tester) async {
      await pumpStudio(tester, kStudioMobile, MusicTheory.instrumentVoice);
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('studio_voice_siren')));
      await tester.tap(find.byKey(const ValueKey('studio_voice_siren')));
      await tester.pump();
      expect(find.textContaining('Siren Glide Warm-Up ('), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountStudio(tester);
    });

    testWidgets('violin shows staff + THIN pitch bar + bowed board', (tester) async {
      await pumpStudio(tester, kStudioTablet, MusicTheory.instrumentViolin);
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(find.byType(BowedStringWidget), findsOneWidget);
      final meter = tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget));
      expect(meter.thinMode, isTrue);
      await unmountStudio(tester);
    });

    testWidgets('winds & trumpet show staff + fingering and NO pitch bar', (tester) async {
      final key = await pumpStudio(tester, kStudioTablet, MusicTheory.instrumentFlute);
      expect(find.byType(WindFingeringWidget), findsOneWidget);
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsNothing);
      key.currentState!.selectStudioTab(MusicTheory.instrumentTrumpet);
      await tester.pump();
      expect(find.byType(TrumpetValveWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsNothing);
      key.currentState!.selectStudioTab(MusicTheory.instrumentGuitar);
      await tester.pump();
      expect(find.byType(GuitarFretboardWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(tester.takeException(), isNull);
      await unmountStudio(tester);
    });

    testWidgets('Studio Metronome toggle, Time Signature cycle, BPM stepper & Tap Tempo', (tester) async {
      final key = await pumpStudio(tester, kStudioMobile, MusicTheory.instrumentPiano);
      final s = key.currentState!;
      expect(s.isStudioMetronomeOn, isFalse);
      expect(s.studioBpm, PracticeStudioScreenState.metroDefaultBpm);
      expect(s.studioTimeSignature, '4/4');
      // Mobile collapses the tools bar behind the compact "⚙ Tools ▾" pill by default.
      expect(find.byKey(const ValueKey('studio_tools_toggle')), findsOneWidget);
      expect(find.byKey(const ValueKey('studio_metro_btn')), findsNothing);
      expect(find.byKey(const ValueKey('studio_instrument_dropdown')), findsNothing);

      // Expand Tools drawer on mobile.
      await tester.tap(find.byKey(const ValueKey('studio_tools_toggle')));
      await tester.pump();
      expect(find.text('Metronome: OFF'), findsOneWidget);
      expect(find.text('84 BPM'), findsOneWidget);
      expect(find.text('4/4'), findsOneWidget);

      // Cycle time signature: 4/4 -> 3/4 -> 6/8 -> 4/4.
      await tester.tap(find.byKey(const ValueKey('studio_timesig_btn')));
      await tester.pump();
      expect(s.studioTimeSignature, '3/4');
      expect(s.beatsPerBar, 3);
      expect(find.text('3/4'), findsOneWidget);

      // Verify 3/4 accent pattern (beat 1 accented, beats 2 & 3 unaccented, beat 4 accented).
      s.setStudioBpm(120); // 500ms per beat
      await tester.tap(find.byKey(const ValueKey('studio_metro_btn')));
      await tester.pump();
      expect(s.isStudioMetronomeOn, isTrue);
      expect(find.text('Metronome: ON'), findsOneWidget);
      List<Map<String, dynamic>> clicks() => AudioEngine.instance.eventLog.where((e) => e['type'] == 'click').toList();
      expect(clicks().map((c) => c['accent']).toList(), [true]);
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pump(const Duration(milliseconds: 520));
      expect(clicks().map((c) => c['accent']).toList(), [true, false, false, true]);

      // Cycle to 6/8 and back to 4/4.
      await tester.tap(find.byKey(const ValueKey('studio_timesig_btn')));
      await tester.pump();
      expect(s.studioTimeSignature, '6/8');
      expect(s.beatsPerBar, 6);
      await tester.tap(find.byKey(const ValueKey('studio_timesig_btn')));
      await tester.pump();
      expect(s.studioTimeSignature, '4/4');
      expect(s.beatsPerBar, 4);

      s.setStudioBpm(84);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('studio_bpm_plus')));
      await tester.pump();
      expect(s.studioBpm, 88);
      await tester.tap(find.byKey(const ValueKey('studio_bpm_minus')));
      await tester.tap(find.byKey(const ValueKey('studio_bpm_minus')));
      await tester.pump();
      expect(s.studioBpm, 80);

      // Tap Tempo: 4 taps 500 ms apart -> 120 BPM.
      for (var i = 0; i < 4; i++) {
        s.tapTempo(nowUsec: 10000000 + i * 500000);
      }
      await tester.pump();
      expect(s.studioBpm, 120);
      expect(find.text('120 BPM'), findsOneWidget);

      s.setStudioBpm(400);
      expect(s.studioBpm, PracticeStudioScreenState.metroMaxBpm);
      s.setStudioBpm(1);
      expect(s.studioBpm, PracticeStudioScreenState.metroMinBpm);

      await tester.tap(find.byKey(const ValueKey('studio_metro_btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(s.isStudioMetronomeOn, isFalse);
      expect(tester.takeException(), isNull);
      await unmountStudio(tester);
    });

    testWidgets('mobile 360x740 Violin fits Thin Pitch Meter + Bowed Fingerboard above fold & A4 drone available',
        (tester) async {
      expect(PracticeStudioScreenState.droneChoices, containsAll([62, 64, 69]));
      final key = await pumpStudio(tester, kStudioMobile, MusicTheory.instrumentViolin);
      final s = key.currentState!;
      // Mobile hides duplicate dropdown and verbose 2-line subtitle.
      expect(find.byKey(const ValueKey('studio_instrument_dropdown')), findsNothing);
      expect(find.textContaining('Explore chords, scales'), findsNothing);

      // Thin Pitch Meter + Bowed Fingerboard fit cleanly inside the ~532px MainShell Practice viewport on 360x740!
      final meterRect = tester.getRect(find.byType(PitchMeterWidget));
      final boardRect = tester.getRect(find.byType(BowedStringWidget));
      expect(meterRect.top, greaterThanOrEqualTo(0));
      expect(boardRect.bottom, lessThanOrEqualTo(532.0));

      // A4 (69) drone works for Violinists.
      s.setStudioDrone(69);
      await tester.pump();
      expect(s.studioDroneMidi, 69);
      expect(AudioEngine.instance.droneMidi, 69);
      expect(find.textContaining('A4'), findsWidgets);

      // Switching instrument keeps AppState.activeInstrument in sync.
      s.selectStudioTab(MusicTheory.instrumentCello);
      await tester.pump();
      expect(AppState.instance.activeInstrument, MusicTheory.instrumentCello);
      expect(tester.takeException(), isNull);
      await unmountStudio(tester);
    });

    testWidgets('tablet 1280x800 Piano & Violin studio panes fit cleanly above the fold without scroll', (tester) async {
      for (final inst in [MusicTheory.instrumentPiano, MusicTheory.instrumentViolin]) {
        await pumpStudio(tester, kStudioTablet, inst);
        final paneRect = tester.getRect(find.byKey(ValueKey('studio_pane_$inst')));
        expect(paneRect.bottom, lessThanOrEqualTo(678.0),
            reason: '$inst studio pane must fit above the fold on 1280x800 inside MainShell+PracticeHub');
        expect(tester.takeException(), isNull);
        await unmountStudio(tester);
      }
    });

    testWidgets('Tonic Drone start/stop + stopAllMics stops tools', (tester) async {
      final key = await pumpStudio(tester, kStudioTablet, MusicTheory.instrumentCello);
      final s = key.currentState!;
      expect(s.studioDroneMidi, -1);
      expect(find.text('Drone: Off'), findsOneWidget);
      s.setStudioDrone(55);
      await tester.pump();
      expect(s.studioDroneMidi, 55);
      expect(AudioEngine.instance.isDroneActive, isTrue);
      expect(AudioEngine.instance.droneMidi, 55);
      expect(find.text('Drone: G3 · Sol'), findsOneWidget);

      // Switching instruments keeps the drone running.
      s.selectStudioTab(MusicTheory.instrumentViolin);
      await tester.pump();
      expect(s.studioDroneMidi, 55);

      s.setStudioMetronome(true);
      await tester.pump();
      s.stopAllMics();
      await tester.pump(const Duration(milliseconds: 300));
      expect(s.isStudioMetronomeOn, isFalse);
      expect(s.studioDroneMidi, -1);
      expect(AudioEngine.instance.isDroneActive, isFalse);

      // Engine stopping the drone elsewhere keeps the picker in sync.
      s.setStudioDrone(60);
      await tester.pump();
      AudioEngine.instance.stopDrone();
      await tester.pump();
      expect(s.studioDroneMidi, -1);
      await unmountStudio(tester);
    });

    testWidgets('instrument dropdown lists all modules & disposal stops drone', (tester) async {
      final key = await pumpStudio(tester, kStudioTablet, MusicTheory.instrumentPiano);
      expect(find.text('Instrument: Piano'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('studio_instrument_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('Instrument: Singing'), findsWidgets);
      await tester.tap(find.text('Instrument: Ukulele').last);
      await tester.pumpAndSettle();
      expect(key.currentState!.activeTab, MusicTheory.instrumentUkulele);
      key.currentState!.setStudioDrone(48);
      await tester.pump();
      expect(AudioEngine.instance.isDroneActive, isTrue);
      await unmountStudio(tester);
      expect(AudioEngine.instance.isDroneActive, isFalse);
    });
  });
}

// =============================================================================
// Theory tests
// =============================================================================

Future<void> theoryPumpAt(WidgetTester tester, Size size, Widget child) async {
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
  await tester.pump(const Duration(milliseconds: 50));
}

void _theoryTests() {
  late Directory tmp;

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    tmp = Directory.systemTemp.createTempSync('mulingo_theory_test');
    SheetMusicScanner.storageDirOverride = tmp.path;
    CompositionEvaluator.storageDirOverride = tmp.path;
  });

  tearDownAll(() {
    SheetMusicScanner.storageDirOverride = null;
    CompositionEvaluator.storageDirOverride = null;
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(resetAppState);

  group('TheoryScreen', () {
    for (final entry in kSizes.entries) {
      testWidgets('default 2 sub-tabs render with zero overflow at ${entry.key}', (tester) async {
        final key = GlobalKey<TheoryScreenState>();
        await theoryPumpAt(tester, entry.value, TheoryScreen(key: key));
        expect(tester.takeException(), isNull);
        expect(find.byType(MelodyComposerWidget), findsOneWidget);
        expect(find.byKey(const Key('composer_songbook_btn')), findsOneWidget);
        expect(find.byKey(const Key('theory_subtab_track')), findsNothing);
        for (final cid in CompositionEvaluator.challengeOrder) {
          expect(find.byKey(Key('theory_challenge_$cid')), findsOneWidget);
        }

        await tapKey(tester, 'theory_challenge_sad');
        expect(key.currentState!.challengeId, 'sad');
        expect(find.text('Compose a Sad Melody!'), findsOneWidget);

        await tapKey(tester, 'theory_subtab_world');
        expect(key.currentState!.subtab, TheoryScreen.subtabWorld);
        expect(find.byKey(const Key('world_staff')), findsOneWidget);
        expect(find.byType(WindFingeringWidget), findsOneWidget); // China → Dizi signature
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'theory_subtab_compose');
        expect(find.byType(MelodyComposerWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Snap to Key snaps existing & newly tapped notes into the scale', (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await theoryPumpAt(tester, kTablet, TheoryScreen(key: key));
      final st = key.currentState!;
      // Default starts in spacious diatonic mode with Snap to Key ON.
      expect(st.snapToKey, isTrue);
      expect(st.chromaticMode, isFalse);

      // Toggle Snap to Key OFF (switches to 13 chromatic rows) so out-of-key notes can be placed.
      await tapKey(tester, 'composer_snap_btn');
      expect(st.snapToKey, isFalse);
      expect(st.chromaticMode, isTrue);

      // Happy = C Major: C#4 (61) and F#4 (66) are out of key.
      st.setSteps([61, 66, -1, -1, -1, -1, -1, -1]);
      await tester.pump();
      expect(st.steps.sublist(0, 2), [61, 66]);

      await tapKey(tester, 'composer_snap_btn');
      expect(st.snapToKey, isTrue);
      expect(st.showScaleGlow, isTrue);
      expect(find.text('Snap to Key: ON'), findsOneWidget);
      final pcs = CompositionEvaluator.getScalePitchClasses('happy');
      for (final m in st.steps.where((m) => m >= 0)) {
        expect(pcs.contains(m % 12), isTrue, reason: 'note $m should be in C Major');
      }

      // Enable Chromatic rows while Snap to Key stays ON, then tap out-of-key row (C#4 = row 11) in col 3.
      if (!st.chromaticMode) {
        await tapKey(tester, 'composer_chromatic_btn');
      }
      expect(st.chromaticMode, isTrue);
      final grid = find.byKey(const Key('composer_grid'));
      await tester.ensureVisible(grid);
      await tester.pump();
      final size = tester.getSize(grid);
      final local = MelodyComposerWidget.cellCenter(size, 8, 3, 11);
      await tester.tapAt(tester.getTopLeft(grid) + local);
      await tester.pump();
      expect(st.steps[3], isNot(-1));
      expect(pcs.contains(st.steps[3] % 12), isTrue);
      expect(st.tipText, contains('Snapped'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Play Melody sweeps the playhead and stops cleanly', (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await theoryPumpAt(tester, kTablet, TheoryScreen(key: key));
      await tapKey(tester, 'composer_starter_btn');
      expect(key.currentState!.steps.where((m) => m >= 0), isNotEmpty);
      await tapKey(tester, 'composer_play_btn');
      expect(key.currentState!.isPlaying, isTrue);
      expect(key.currentState!.playStep, 0);
      expect(find.text('STOP'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      expect(key.currentState!.playStep, greaterThan(0));
      await tester.pump(const Duration(seconds: 3));
      expect(key.currentState!.isPlaying, isFalse);
      expect(find.text('PLAY MELODY'), findsOneWidget);
    });

    testWidgets('Harmonize + Check My Melody show auto-chords & evaluation card', (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await theoryPumpAt(tester, kMobile, TheoryScreen(key: key));
      key.currentState!.setSteps([60, 64, 67, 72, 69, 67, 64, 60]);
      await tester.pump();
      await tapKey(tester, 'composer_harmonize_btn');
      expect(key.currentState!.harmonyChords, isNotEmpty);
      expect(find.byKey(const Key('composer_harmony_strip')), findsOneWidget);

      await tapKey(tester, 'composer_check_btn');
      expect(key.currentState!.lastEvaluation, isNotNull);
      expect(find.byKey(const Key('theory_eval_card')), findsOneWidget);
      key.currentState!.stopPlayback();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Practice in Songbook saves the song and calls router.openSongbookSong', (tester) async {
      final opened = <String?>[];
      final key = GlobalKey<TheoryScreenState>();
      final savePath = '${tmp.path}${Platform.pathSeparator}theory_songs.json';
      await theoryPumpAt(
        tester,
        kMobile,
        TheoryScreen(
          key: key,
          songbookSavePath: savePath,
          router: MulingoRouter(onOpenSongbookSong: opened.add),
        ),
      );
      // Empty melody → no export.
      await tapKey(tester, 'composer_songbook_btn');
      await tester.pump();
      expect(opened, isEmpty);
      expect(key.currentState!.tipText, contains('Place a few notes'));

      key.currentState!.setSteps([60, 62, 64, 65, 67, -1, 64, 60]);
      await tester.pump();
      await tester.runAsync(() => key.currentState!.practiceInSongbook());
      await tester.pump();
      expect(opened, hasLength(1));
      expect(opened.first, key.currentState!.lastExportedSongId);
      expect(opened.first, startsWith('composed_'));
      expect(File(savePath).existsSync(), isTrue);
      expect(File(savePath).readAsStringSync(), contains(opened.first!));
      expect(find.byKey(const Key('theory_export_card')), findsOneWidget);

      await tapKey(tester, 'theory_export_open_btn');
      expect(opened, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Save My Song lists the composition on the saved shelf', (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await theoryPumpAt(tester, kTablet, TheoryScreen(key: key));
      key.currentState!.setSteps([60, 64, 67, -1, 69, 67, -1, -1]);
      await tester.pump();
      await tester.enterText(find.byKey(const Key('composer_title_input')), 'Sunny Tune');
      await tester.runAsync(() => key.currentState!.saveSong());
      await tester.pump();
      expect(find.textContaining('Sunny Tune'), findsWidgets);
      expect(find.byKey(const Key('composer_saved_empty')), findsNothing);
    });

    for (final entry in kSizes.entries) {
      testWidgets('World Scales: pick scale, tap notes, swap sound at ${entry.key}', (tester) async {
        final key = GlobalKey<TheoryScreenState>();
        await theoryPumpAt(tester, entry.value, TheoryScreen(key: key, initialSubtab: TheoryScreen.subtabWorld));
        expect(find.textContaining('Chinese Gong Pentatonic'), findsOneWidget);
        await tapKey(tester, 'world_note_1');
        // Dizi auto-shifts notes below A4 (69) up +12 so default Chinese Gong plays cleanly in-range.
        final rawMidi = MusicTheory.getWorldScaleMidis('chinese_gong')[1];
        expect(key.currentState!.worldTargetMidi, rawMidi < 69 ? rawMidi + 12 : rawMidi);
        final ev = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').last;
        expect(ev['timbre'], 'dizi');

        await tapKey(tester, 'world_play_scale_btn');
        await tapKey(tester, 'world_play_phrase_btn');

        // Every culture renders with zero overflow.
        for (final sid in MusicTheory.worldScales.keys) {
          key.currentState!.selectWorldScale(sid);
          await tester.pump();
          expect(key.currentState!.worldScaleId, sid);
          expect(tester.takeException(), isNull, reason: 'overflow for $sid');
        }

        key.currentState!.setWorldTimbreOverride('piano');
        await tester.pump();
        expect(find.byType(PianoWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('World Scales hide the staff for Singing (3-Tier policy)', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await theoryPumpAt(tester, kMobile, const TheoryScreen(initialSubtab: TheoryScreen.subtabWorld));
      expect(find.byKey(const Key('world_staff')), findsNothing);
      expect(find.byType(StaffWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Theory Path remains functional when showTrackTab is true', (tester) async {
      final started = <Map<String, dynamic>>[];
      await theoryPumpAt(
        tester,
        kMobile,
        TheoryScreen(
          initialSubtab: TheoryScreen.subtabTrack,
          showTrackTab: true,
          router: MulingoRouter(onStartLesson: (lesson, {instrumentId}) => started.add(lesson)),
        ),
      );
      expect(find.byKey(const Key('theory_subtab_track')), findsOneWidget);
      final units = Curriculum.getTheoryAndCompositionUnits();
      expect(units.length, greaterThanOrEqualTo(5));
      for (final u in units) {
        expect(find.byKey(Key('theory_unit_${u['id']}'), skipOffstage: false), findsOneWidget);
      }
      final firstLesson = (units.first['lessons'] as List).first as Map;
      await tapKey(tester, 'theory_lesson_btn_${firstLesson['id']}');
      expect(started, hasLength(1));
      expect(started.first['id'], firstLesson['id']);
      expect(tester.takeException(), isNull);
    });
  });
}

// =============================================================================
// Badges tests
// =============================================================================

const Map<String, Size> kBadgesSizes = {
  'mobile 360x740': Size(360, 740),
  'tablet 1280x800': Size(1280, 800),
};

Future<void> pumpBadges(WidgetTester tester, Size size, Widget child) async {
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
  await tester.pump(const Duration(milliseconds: 300));
}

void resetBadgesState() {
  final app = AppState.instance;
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.todayOverride = '';
  app.loadStateSync();
  AudioEngine.instance.clearEventLog();
}

String _dateStr(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

/// Seeds a "Maya · Level 2" profile resembling docs/screenshots/07_badges.png.
void seedBadgesProfile({bool withMemory = true}) {
  final app = AppState.instance;
  final p = app.getActiveProfile();
  final now = DateTime.now();
  p['name'] = 'Maya';
  p['xp'] = 165;
  p['streak'] = 3;
  p['best_streak'] = 5;
  p['badges'] = <String>['first_lesson', 'streak_3'];
  p['instruments_played'] = <String>[MusicTheory.instrumentPiano];
  p['daily_xp_by_date'] = <String, dynamic>{
    _dateStr(now.subtract(const Duration(days: 2))): 55,
    _dateStr(now.subtract(const Duration(days: 1))): 75,
    _dateStr(now): 35,
  };
  p['instrument_progress'] = <String, dynamic>{
    MusicTheory.instrumentPiano: {
      'xp': 165,
      'completed_lessons': {
        'basics_notes': {'stars': 3},
        'basics_first_octave': {'stars': 2},
      },
    },
  };
  if (withMemory) {
    app.recordSkillAttempt('note_60', 'note', 'Middle C (C4)', true, instrumentId: MusicTheory.instrumentPiano);
    app.recordSkillAttempt('interval_p5', 'interval', 'Perfect 5th', false, instrumentId: MusicTheory.instrumentPiano);
  }
  app.notifyListeners();
}

void _badgesTests() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(resetBadgesState);

  group('BadgesScreen', () {
    for (final entry in kBadgesSizes.entries) {
      testWidgets('zero overflow + all cards at ${entry.key}', (tester) async {
        seedBadgesProfile();
        await pumpBadges(tester, entry.value, const BadgesScreen());
        expect(tester.takeException(), isNull);

        expect(find.text('Maya · Level 2'), findsOneWidget);
        expect(find.text('35 XP to Level 3 · 165 Total XP'), findsOneWidget);
        expect(find.text('65 / 100 XP'), findsOneWidget);
        expect(find.text('35 / 50 XP'), findsOneWidget);
        expect(find.text('Profiles & Settings'), findsOneWidget);

        // 7-Day Practice Rhythm: 7 tiles, streak pill, 5 stat tiles.
        expect(find.text('7-Day Practice Rhythm'), findsOneWidget);
        for (int i = 0; i < 7; i++) {
          expect(find.byKey(Key('badges_day_tile_$i')), findsOneWidget);
        }
        expect(find.text('3-day streak'), findsOneWidget);
        expect(find.text('55 XP'), findsOneWidget);
        expect(find.text('75 XP'), findsOneWidget);
        for (final k in ['total_xp', 'streak', 'best_streak', 'lessons', 'stars']) {
          expect(find.byKey(Key('badges_stat_$k')), findsOneWidget);
        }
        expect(find.text('5d'), findsOneWidget); // best streak
        expect(find.text('2'), findsWidgets); // lessons
        expect(find.text('5'), findsWidgets); // stars

        // Memory Strength: pills + rows.
        expect(find.text('Memory Strength & Smart Review'), findsOneWidget);
        expect(find.byKey(const Key('badges_memory_pills')), findsOneWidget);
        expect(find.byKey(const Key('badges_memory_row_note_60')), findsOneWidget);
        expect(find.byKey(const Key('badges_memory_row_interval_p5')), findsOneWidget);

        // Instrument Mastery across all 9 instruments.
        expect(find.text('Instrument Mastery'), findsOneWidget);
        for (final iid in MusicTheory.instrumentOrder) {
          expect(find.byKey(Key('badges_mastery_$iid')), findsOneWidget, reason: 'missing mastery card for $iid');
        }

        // Trophy Shelf.
        final total = AppState.getBadgeCatalog().length;
        expect(find.text('2 / $total Unlocked'), findsOneWidget);
        for (final bid in AppState.getBadgeCatalog().keys) {
          expect(find.byKey(Key('badges_trophy_$bid')), findsOneWidget);
        }

        // Scroll the whole page to make sure lower cards lay out cleanly.
        await tester.drag(find.byKey(const Key('badges_scroll')), const Offset(0, -6000));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('fresh profile shows empty memory map + start streak', (tester) async {
      await pumpBadges(tester, const Size(360, 740), const BadgesScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Start your streak!'), findsOneWidget);
      expect(find.byKey(const Key('badges_memory_empty')), findsOneWidget);
      expect(find.byKey(const Key('badges_memory_pills')), findsNothing);
      expect(find.text('Start Smart Review →'), findsOneWidget);
      expect(find.text('0 / ${AppState.getBadgeCatalog().length} Unlocked'), findsOneWidget);
    });

    testWidgets('mobile uses single-letter day labels', (tester) async {
      seedBadgesProfile(withMemory: false);
      await pumpBadges(tester, const Size(360, 740), const BadgesScreen());
      final days = AppState.instance.getRecent7Days();
      final todayShort = days.last['day_short'] as String;
      expect(
          find.descendant(
              of: find.byKey(const Key('badges_day_tile_6')), matching: find.text(todayShort.substring(0, 1))),
          findsOneWidget);
    });

    testWidgets('daily goal met shows Met! readout', (tester) async {
      seedBadgesProfile(withMemory: false);
      final p = AppState.instance.getActiveProfile();
      (p['daily_xp_by_date'] as Map)[AppState.instance.getTodayStr()] = 60;
      await pumpBadges(tester, const Size(1280, 800), const BadgesScreen());
      expect(find.text('60 / 50 XP · Met!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('router callbacks: profile, smart review, continue', (tester) async {
      seedBadgesProfile();
      int profileTaps = 0;
      int reviewTaps = 0;
      final switched = <int>[];
      final router = MulingoRouter(
        onOpenProfile: () => profileTaps++,
        onStartSmartReview: () => reviewTaps++,
        onSwitchTab: switched.add,
      );
      await pumpBadges(tester, const Size(1280, 800), BadgesScreen(router: router));

      await tester.tap(find.byKey(const Key('badges_profile_settings_btn')));
      await tester.pump();
      expect(profileTaps, 1);

      final review = find.byKey(const Key('badges_smart_review_btn'));
      await tester.ensureVisible(review);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(review);
      await tester.pump();
      expect(reviewTaps, 1);

      final cont = find.byKey(const Key('badges_mastery_continue_${MusicTheory.instrumentGuitar}'));
      await tester.ensureVisible(cont);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(cont);
      await tester.pump(const Duration(milliseconds: 300));
      expect(switched, [MulingoRouter.tabLearn]);
      expect(AppState.instance.activeInstrument, MusicTheory.instrumentGuitar);
      // Active instrument is now listed first & screen rebuilt cleanly.
      expect(tester.takeException(), isNull);
    });

    test('memory summary tiers + due count', () {
      seedBadgesProfile();
      final s = BadgesScreen.computeMemorySummary(MusicTheory.instrumentPiano);
      expect(s['total'], 2);
      final rows = (s['rows'] as List).cast<Map<String, dynamic>>();
      // Weakest first.
      expect(rows.first['concept_id'], 'interval_p5');
      expect((s['strong'] as int) + (s['fading'] as int), lessThanOrEqualTo(2));
      expect(s['due'], greaterThanOrEqualTo(1));
      expect(BadgesScreen.memoryTierColor(0.9), UITheme.green);
      expect(BadgesScreen.memoryTierColor(0.5), UITheme.yellow);
      expect(BadgesScreen.memoryTierColor(0.2), UITheme.rose);
    });

    test('badge icon mapping', () {
      expect(BadgesScreen.badgeIconId('first_lesson'), 'play');
      expect(BadgesScreen.badgeIconId('streak_7'), 'streak');
      expect(BadgesScreen.badgeIconId('karaoke_star'), 'songs');
      expect(BadgesScreen.badgeIconId('piano_pro'), 'progress');
    });
  });
}

// =============================================================================
// Cross-screen audit regression tests (MainShell, LearnPath, Profile Sync Test)
// =============================================================================

void _crossScreenRegressionTests() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(resetAppState);

  testWidgets('MainShell preserves TheoryScreen unsaved melody across 880px breakpoint resize', (tester) async {
    AppState.instance.setOnboardingCompleted(true);
    tester.view.physicalSize = kTablet;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final shellKey = GlobalKey<MainShellState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: UITheme.buildThemeData(),
        debugShowCheckedModeBanner: false,
        home: MainShell(key: shellKey, initialTab: MulingoRouter.tabPractice, suppressAutoOnboarding: true),
      ),
    );
    await tester.pumpAndSettle();

    shellKey.currentState!.openPracticeSubtab(MulingoRouter.practiceSubCompose);
    await tester.pumpAndSettle();

    final theoryState = shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!;
    theoryState.setSteps([60, 64, 67, 72, -1, 69, 67, 60]);
    await tester.pump();
    expect(theoryState.steps, [60, 64, 67, 72, -1, 69, 67, 60]);

    // Resize below 880px (Left Rail -> Bottom Nav Bar) and back above 880px.
    tester.view.physicalSize = kMobile;
    await tester.pumpAndSettle();
    expect(
      shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.steps,
      [60, 64, 67, 72, -1, 69, 67, 60],
    );

    tester.view.physicalSize = kTablet;
    await tester.pumpAndSettle();
    expect(
      shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.steps,
      [60, 64, 67, 72, -1, 69, 67, 60],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('LearnPathScreen Voice hides Reading/Mode pills & mobile 360x740 pairs Daily+Review so Unit 1 peeks',
      (tester) async {
    AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
    await pumpScreen(tester, kMobile, const LearnPathScreen());

    expect(find.byKey(const Key('voice_range_btn')), findsOneWidget);
    expect(find.byKey(const Key('free_explore_btn')), findsOneWidget);
    expect(find.byKey(const Key('reading_mode_btn')), findsNothing);
    expect(find.byKey(const Key('practice_mode_btn')), findsNothing);

    // Daily Pitch and Smart Review sit side-by-side on one row.
    final dailyRect = tester.getRect(find.byKey(const Key('hero_daily_pitch_btn')));
    final reviewRect = tester.getRect(find.byKey(const Key('hero_smart_review_btn')));
    expect((dailyRect.top - reviewRect.top).abs(), lessThan(2.0));
    expect(dailyRect.right, lessThanOrEqualTo(reviewRect.left));

    // Unit 1 peeks comfortably above the fold (even inside MainShell's ~602px viewport!).
    final unit1Rect = tester.getRect(find.byKey(const Key('unit_card_0')));
    expect(unit1Rect.top, lessThan(560.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileScreen Test Sync plays 4 clicks, flashes dot delayed by latency, and settles with 0 idle tickers',
      (tester) async {
    AudioEngine.testSyncOffsetMsOverride = 120;
    addTearDown(() => AudioEngine.testSyncOffsetMsOverride = null);
    await pumpScreen(tester, kMobile, const ProfileScreen());
    final state = tester.state<ProfileScreenState>(find.byType(ProfileScreen));
    expect(state.isSyncTestRunning, isFalse);
    expect(state.isSyncDotLit, isFalse);

    AudioEngine.instance.clearEventLog();
    await tapKey(tester, 'audio_sync_test_btn');
    expect(state.isSyncTestRunning, isTrue);
    expect(find.text('Stop Test'), findsOneWidget);
    // Beat 1 click fired immediately, while dot waits for the 120ms offset.
    expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'click').length, 1);
    expect(state.isSyncDotLit, isFalse);

    // After 120ms latency, the dot lights up!
    await tester.pump(const Duration(milliseconds: 130));
    expect(state.isSyncDotLit, isTrue);

    // Let all 4 beats finish and auto-stop cleanly (0 idle tickers!).
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();
    expect(state.isSyncTestRunning, isFalse);
    expect(state.isSyncDotLit, isFalse);
    expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'click').length, 4);
    expect(find.text('Test Sync'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
