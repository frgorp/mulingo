import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/screens/daily_pitch_screen.dart';
import 'package:mulingo/screens/learn_path_screen.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/practice_studio_screen.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/onboarding_overlay.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';
import 'package:mulingo/widgets/vocal_range_finder_dialog.dart';

const Size kTablet = Size(1280, 800);
const Size kMobile = Size(360, 740);
const Map<String, Size> kViewports = {
  'tablet 1280x800': kTablet,
  'mobile 360x740': kMobile,
};

void _resetState({String instrument = MusicTheory.instrumentVoice}) {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.todayOverride = '2026-12-29';
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.loadStateSync();
  app.setOnboardingCompleted(true);
  app.enableAllInstruments();
  app.setActiveInstrument(instrument);
  AudioEngine.instance.clearEventLog();
  MicPitchEngine.instance.clearSuppression();
}

Future<void> _pumpHost(
  WidgetTester tester,
  Size size,
  Widget child, {
  bool scaffold = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: UITheme.buildThemeData(),
      home: scaffold ? Scaffold(body: child) : child,
    ),
  );
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, String keyName) async {
  final finder = find.byKey(Key(keyName));
  expect(finder, findsOneWidget, reason: 'Expected widget with Key($keyName)');
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Map<String, dynamic> _pitchInfo(double midiFloat) => {
      'detected': true,
      'midi_float': midiFloat,
      'midi_nearest': midiFloat.round(),
      'full_name': MusicTheory.midiToFullName(midiFloat.round()),
      'cents': (midiFloat - midiFloat.round()) * 100.0,
      'rms': 0.08,
    };

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    _resetState();
  });

  tearDown(() async {
    await MicPitchEngine.instance.stopListening();
    AudioEngine.instance.stopAll();
  });

  // ===========================================================================
  // 1. VocalRangeFinderDialog — Live Mic 4-Step Flow + Fine-Tune + Save
  // ===========================================================================
  group('VocalRangeFinderDialog live mic flow', () {
    for (final vp in kViewports.entries) {
      testWidgets('4-step live mic Baritone flow + fine-tune + save at ${vp.key}', (tester) async {
        Map<String, dynamic>? dialogResult;
        await _pumpHost(
          tester,
          vp.value,
          Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                key: const Key('open_finder_host_btn'),
                onPressed: () async {
                  dialogResult = await VocalRangeFinderDialog.show(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await _tapKey(tester, 'open_finder_host_btn');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
        expect(find.byType(StaffWidget), findsNothing,
            reason: 'Strict 3-Tier policy: zero StaffWidget in VocalRangeFinderDialog');
        expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
        expect(find.byKey(const Key('range_finder_hold_bar')), findsOneWidget);

        final state = tester.state<VocalRangeFinderDialogState>(find.byType(VocalRangeFinderDialog));
        expect(state.currentStep, 1);
        expect(state.quietMode, isFalse);

        // Step 1: Hum Baritone home D3 (50) steadily for >= 1.2s (25 * 0.05s)
        for (var i = 0; i < 25; i++) {
          state.feedPitchForTest(_pitchInfo(50.0), 0.05);
        }
        await tester.pump();
        expect(state.currentStep, 2);
        expect(state.homeMidi, 50);
        expect(find.byType(StaffWidget), findsNothing);

        // Step 2: Step Lower plays guide tone, then feed low G2 (43) for >= 0.6s
        AudioEngine.instance.clearEventLog();
        await _tapKey(tester, 'range_finder_step_lower_btn');
        expect(
          AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'),
          isNotEmpty,
          reason: 'Step Lower plays voice guide tone',
        );
        for (var i = 0; i < 14; i++) {
          state.feedPitchForTest(_pitchInfo(43.0), 0.05);
        }
        await tester.pump();
        expect(state.lowMidi, 43);
        expect(find.textContaining('G2'), findsWidgets);

        await _tapKey(tester, 'range_finder_confirm_low_btn');
        await tester.pump();
        expect(state.currentStep, 3);
        expect(find.byType(StaffWidget), findsNothing);

        // Step 3: Step Higher plays guide tone, then feed high E4 (64) for >= 0.6s
        AudioEngine.instance.clearEventLog();
        await _tapKey(tester, 'range_finder_step_higher_btn');
        expect(
          AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'),
          isNotEmpty,
          reason: 'Step Higher plays voice guide tone',
        );
        for (var i = 0; i < 14; i++) {
          state.feedPitchForTest(_pitchInfo(64.0), 0.05);
        }
        await tester.pump();
        expect(state.highMidi, 64);

        await _tapKey(tester, 'range_finder_confirm_high_btn');
        await tester.pumpAndSettle();

        // Step 4: Summary & Fine-Tune (zero idle tickers, mic stopped, Baritone classified)
        expect(state.currentStep, 4);
        expect(MicPitchEngine.instance.isListening, isFalse);
        expect(find.byType(StaffWidget), findsNothing);
        expect(find.byKey(const Key('range_finder_voice_type_pill')), findsOneWidget);
        expect(find.text('Baritone'), findsOneWidget);
        expect(find.text('G2 – E4'), findsOneWidget);
        expect(find.text('1.8 octaves · 21 semitones'), findsOneWidget);
        expect(find.byKey(const Key('range_finder_range_bar')), findsOneWidget);

        // Play My Range plays [low, home, high, home] = [43, 50, 64, 50]
        AudioEngine.instance.clearEventLog();
        await _tapKey(tester, 'range_finder_play_btn');
        final previewNotes = AudioEngine.instance.eventLog
            .where((e) => e['type'] == 'note')
            .map((e) => e['midi'])
            .toList();
        expect(previewNotes, [43, 50, 64, 50]);

        // Fine-tune +1 high -> F4 (65)
        await _tapKey(tester, 'range_finder_high_plus');
        expect(state.highMidi, 65);
        expect(find.text('G2 – F4'), findsOneWidget);

        // Save & Apply -> persists to AppState and pops with saved map
        await _tapKey(tester, 'range_finder_save_btn');
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('vocal_range_finder_dialog')), findsNothing);
        expect(dialogResult, isNotNull);
        expect(dialogResult!['calibrated'], isTrue);
        expect(dialogResult!['low'], 43);
        expect(dialogResult!['high'], 65);
        expect(dialogResult!['comfortable_home'], 50);
        expect(dialogResult!['voice_type'], 'baritone');

        final pr = AppState.instance.getPersonalVocalRange();
        expect(pr['calibrated'], isTrue);
        expect(pr['low'], 43);
        expect(pr['high'], 65);
        expect(pr['comfortable_home'], 50);
        expect(pr['voice_type_label'], 'Baritone');
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ===========================================================================
  // 2. VocalRangeFinderDialog — Quiet Room 4-Step Flow & Cancel
  // ===========================================================================
  group('VocalRangeFinderDialog Quiet Room flow', () {
    for (final vp in kViewports.entries) {
      testWidgets('full 4-step Quiet Room flow saves to AppState at ${vp.key}', (tester) async {
        Map<String, dynamic>? saved;
        await _pumpHost(
          tester,
          vp.value,
          Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                key: const Key('open_quiet_btn'),
                onPressed: () async {
                  saved = await VocalRangeFinderDialog.show(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await _tapKey(tester, 'open_quiet_btn');
        await tester.pumpAndSettle();

        final state = tester.state<VocalRangeFinderDialogState>(find.byType(VocalRangeFinderDialog));
        // Toggle Quiet Room from header pill -> stops mic cleanly
        await _tapKey(tester, 'range_finder_quiet_toggle');
        await tester.pumpAndSettle();
        expect(state.quietMode, isTrue);
        expect(MicPitchEngine.instance.isListening, isFalse);
        expect(find.byType(StaffWidget), findsNothing);

        // Step 1: pick C4 (60) home chip
        await _tapKey(tester, 'range_finder_home_chip_60');
        expect(state.homeMidi, 60);
        await _tapKey(tester, 'range_finder_next_btn');
        await tester.pumpAndSettle();
        expect(state.currentStep, 2);

        // Step 2: walk down from 58 -> 55 (G3)
        await _tapKey(tester, 'range_finder_step_lower_btn'); // 57
        await _tapKey(tester, 'range_finder_step_lower_btn'); // 56
        await _tapKey(tester, 'range_finder_step_lower_btn'); // 55
        expect(state.lowMidi, 55);
        await _tapKey(tester, 'range_finder_confirm_low_btn');
        await tester.pumpAndSettle();
        expect(state.currentStep, 3);

        // Step 3: walk up from 62 -> 72 (C5)
        for (var i = 0; i < 10; i++) {
          await _tapKey(tester, 'range_finder_step_higher_btn');
        }
        expect(state.highMidi, 72);
        await _tapKey(tester, 'range_finder_confirm_high_btn');
        await tester.pumpAndSettle();
        expect(state.currentStep, 4);
        expect(find.byType(StaffWidget), findsNothing);

        // Fine-tune low -1 then +1 to verify adjusters
        await _tapKey(tester, 'range_finder_low_minus');
        expect(state.lowMidi, 54);
        await _tapKey(tester, 'range_finder_low_plus');
        expect(state.lowMidi, 55);

        await _tapKey(tester, 'range_finder_save_btn');
        await tester.pumpAndSettle();

        expect(saved, isNotNull);
        expect(saved!['low'], 55);
        expect(saved!['high'], 72);
        expect(saved!['comfortable_home'], 60);
        expect(AppState.instance.getPersonalVocalRange()['calibrated'], isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('closing via X button stops mic and returns null without saving', (tester) async {
      Map<String, dynamic>? result = {'sentinel': true};
      await _pumpHost(
        tester,
        kMobile,
        Builder(
          builder: (context) => ElevatedButton(
            key: const Key('open_cancel_btn'),
            onPressed: () async {
              result = await VocalRangeFinderDialog.show(context);
            },
            child: const Text('Open'),
          ),
        ),
      );
      await _tapKey(tester, 'open_cancel_btn');
      await tester.pumpAndSettle();

      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  // ===========================================================================
  // 3. Entry Points Across Singing Screens + Music Theory Hooks
  // ===========================================================================
  group('Vocal Range Finder entry points & Theory hooks', () {
    testWidgets('LearnPathScreen launches Range Finder (Singing) & Theory shortcuts', (tester) async {
      // Singing: keeps voice_range_btn AND launches VocalRangeFinderDialog via test_vocal_range_btn
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await _pumpHost(tester, kMobile, const LearnPathScreen());
      expect(find.byKey(const Key('voice_range_btn')), findsOneWidget);
      expect(find.byKey(const Key('test_vocal_range_btn')), findsOneWidget);

      await _tapKey(tester, 'test_vocal_range_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();

      // After calibrating, LearnPathScreen shows compact calibrated Voice Type & Retest label
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await tester.pump();
      expect(find.textContaining('Baritone · G2–E4'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Music Theory: renders Melody Composer & World Scales shortcut pills
      int? openedSubtab;
      var openedWorld = 0;
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);
      await _pumpHost(
        tester,
        kMobile,
        LearnPathScreen(
          router: MulingoRouter(
            onOpenPracticeSubtab: (idx) => openedSubtab = idx,
            onOpenWorldScales: () => openedWorld++,
          ),
        ),
      );
      expect(find.byKey(const Key('theory_open_composer_btn')), findsOneWidget);
      expect(find.byKey(const Key('theory_open_world_btn')), findsOneWidget);
      await _tapKey(tester, 'theory_open_composer_btn');
      await _tapKey(tester, 'theory_open_world_btn');
      expect(openedSubtab, MulingoRouter.practiceSubCompose);
      expect(openedWorld, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DailyPitchScreen launches Range Finder and clamps Siren Warm-Up to personal range',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      await _pumpHost(tester, kTablet, const DailyPitchScreen());
      expect(find.byKey(const Key('daily_range_finder_btn')), findsOneWidget);
      expect(find.byKey(const Key('daily_detect_range')), findsOneWidget);

      await _tapKey(tester, 'daily_range_finder_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();

      // Calibrate narrow baritone/low range 50..58 (D3..A#3) -> keyAnchorRoot & Siren stay inside [50, 58]
      AppState.instance.setPersonalVocalRange(50, 58, comfortableHome: 52);
      await tester.pump();
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      expect(state.keyAnchorRoot, 52);
      expect(find.textContaining('My Range: D3 – A#3'), findsOneWidget);

      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'daily_siren_warmup');
      final sirenNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note')
          .map((e) => (e['midi'] as num).toInt())
          .toList();
      expect(sirenNotes, isNotEmpty);
      for (final n in sirenNotes) {
        expect(n, inInclusiveRange(50, 58));
      }
      state.stopMicTest();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('PracticeStudioScreen Voice pane launches Range Finder & Theory renders PianoPane',
        (tester) async {
      // Voice pane: zero StaffWidget, shows studio_test_range_btn & adapts to personal range
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await _pumpHost(
        tester,
        kMobile,
        const PracticeStudioScreen(initialInstrument: MusicTheory.instrumentVoice),
      );
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(find.byKey(const Key('studio_voice_siren')), findsOneWidget);
      expect(find.byKey(const Key('studio_test_range_btn')), findsOneWidget);
      expect(find.textContaining('Baritone · G2–E4'), findsOneWidget);

      await _tapKey(tester, 'studio_test_range_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();

      // Music Theory -> renders _PianoPane (PianoWidget + StaffWidget, NO pitch bar!)
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);
      await _pumpHost(
        tester,
        kTablet,
        const PracticeStudioScreen(initialInstrument: MusicTheory.instrumentTheory),
      );
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsNothing);
      expect(find.byType(VocalPitchLaneWidget), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfileScreen shows calibrated range summary & launches Range Finder', (tester) async {
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await _pumpHost(tester, kMobile, const ProfileScreen());
      final btn = find.byKey(const Key('profile_test_vocal_range_btn'));
      expect(btn, findsOneWidget);
      expect(find.byKey(const Key('profile_vocal_range_summary')), findsOneWidget);
      expect(find.textContaining('Baritone · G2–E4'), findsWidgets);

      await _tapKey(tester, 'profile_test_vocal_range_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('OnboardingOverlay shows Test My Range on Step 2 when Voice is chosen at 360x740',
        (tester) async {
      await _pumpHost(tester, kMobile, const OnboardingOverlay(), scaffold: false);
      final st = tester.state<OnboardingOverlayState>(find.byType(OnboardingOverlay));
      st.pickInstrument(MusicTheory.instrumentVoice);
      await tester.pump();
      await _tapKey(tester, 'onboarding_primary');
      await tester.pumpAndSettle();

      expect(st.currentStep, 2);
      expect(find.byKey(const Key('onboarding_test_range_btn')), findsOneWidget);
      await _tapKey(tester, 'onboarding_test_range_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsOneWidget);
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'vocal range presets in LearnPathScreen & ProfileScreen clear custom calibration cleanly',
        (tester) async {
      // 1. LearnPathScreen: cycling voice_range_btn clears calibrated Baritone range.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await _pumpHost(tester, kTablet, const LearnPathScreen());
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isTrue);
      expect(find.text('My Range: Baritone · G2–E4 · Retest'), findsOneWidget);
      expect(find.textContaining('Baritone · G2–E4'), findsWidgets);

      await _tapKey(tester, 'voice_range_btn');
      await tester.pumpAndSettle();
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isFalse);
      expect(AppState.instance.vocalRangeId, 'soprano');
      expect(find.textContaining('Baritone · G2–E4'), findsNothing);
      expect(find.text('Test My Range'), findsOneWidget);

      // 2. ProfileScreen: tapping a preset clears calibrated range (both different & same coarse bucket).
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await _pumpHost(tester, kTablet, const ProfileScreen());
      expect(find.byKey(const Key('profile_vocal_range_pill')), findsOneWidget);
      expect(find.textContaining('Baritone · G2–E4'), findsWidgets);

      await _tapKey(tester, 'vocal_range_btn_soprano');
      await tester.pumpAndSettle();
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isFalse);
      expect(AppState.instance.vocalRangeId, 'soprano');
      expect(find.byKey(const Key('profile_vocal_range_pill')), findsNothing);
      expect(find.textContaining('Baritone · G2–E4'), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('profile_vocal_range_summary'))).data,
        contains('High / Soprano'),
      );

      // Also verify tapping the same coarse bucket ('low') clears custom Baritone calibration.
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await tester.pump();
      expect(AppState.instance.vocalRangeId, 'low');
      expect(find.byKey(const Key('profile_vocal_range_pill')), findsOneWidget);

      await _tapKey(tester, 'vocal_range_btn_low');
      await tester.pumpAndSettle();
      expect(AppState.instance.getPersonalVocalRange()['calibrated'], isFalse);
      expect(AppState.instance.vocalRangeId, 'low');
      expect(find.byKey(const Key('profile_vocal_range_pill')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'DailyPitchScreen 3-Step Guided Warm-Up sets lane tonicMidi to warmupHome & clamps narrow ranges',
        (tester) async {
      // Pure helper clamping checks for narrow ranges (< 7 and < 4 semitones).
      expect(
        DailyPitchScreen.getWarmupStageTargets(1, 60, minMidi: 60, maxMidi: 65),
        [60, 65, 60],
      );
      expect(
        DailyPitchScreen.getWarmupStageTargets(2, 60, minMidi: 60, maxMidi: 65),
        [60, 62, 64, 62, 60],
      );
      expect(
        DailyPitchScreen.getWarmupStageTargets(3, 60, minMidi: 60, maxMidi: 65),
        [65],
      );
      expect(
        DailyPitchScreen.getWarmupStageTargets(1, 60, minMidi: 60, maxMidi: 63),
        [60, 63, 60],
      );
      expect(
        DailyPitchScreen.getWarmupStageTargets(2, 60, minMidi: 60, maxMidi: 63),
        [60, 62, 63, 62, 60],
      );
      expect(
        DailyPitchScreen.getWarmupStageTargets(3, 60, minMidi: 60, maxMidi: 63),
        [63],
      );

      // Case A: Baritone (43..64, comfortableHome=50) -> warmupHome=48 (C3) sets lane tonicMidi=48.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      await _pumpHost(tester, kTablet, const DailyPitchScreen());
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));

      await _tapKey(tester, 'daily_guided_warmup');
      expect(state.isGuidedWarmupActive, isTrue);
      expect(state.warmupHome, 48);
      expect(state.laneController.tonicMidi, 48);

      await _tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 2);
      expect(state.laneController.tonicMidi, 48);

      await _tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 3);
      expect(state.laneController.tonicMidi, 48);
      expect(state.statusText, contains('Sol (G3)'));

      state.stopMicTest();
      await tester.pumpAndSettle();

      // Case B: Narrow 5-semitone range (60..65) -> Stage 1/2/3 all stay strictly in [60, 65]
      // and Stage 3 holds F4 (Fa) rather than out-of-range G4 (Sol).
      AppState.instance.setPersonalVocalRange(60, 65, comfortableHome: 60);
      await tester.pump();
      AudioEngine.instance.clearEventLog();

      await _tapKey(tester, 'daily_guided_warmup');
      expect(state.warmupStage, 1);
      expect(state.warmupHome, 60);
      expect(state.laneController.tonicMidi, 60);

      await _tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 2);
      expect(state.laneController.tonicMidi, 60);

      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'daily_warmup_simulate');
      expect(state.warmupStage, 3);
      expect(state.laneController.tonicMidi, 60);
      expect(state.statusText, contains('Fa (F4)'));
      expect(state.statusText, isNot(contains('G4')));
      expect(state.statusText, isNot(contains('Sol')));

      final stage3Notes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note')
          .map((e) => (e['midi'] as num).toInt())
          .toList();
      expect(stage3Notes, [65]);
      for (final m in state.laneController.targetMidis) {
        expect(m, inInclusiveRange(60, 65));
      }

      state.stopMicTest();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
