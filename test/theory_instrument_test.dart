import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/instruments/instrument_registry.dart';
import 'package:mulingo/instruments/theory_module.dart';
import 'package:mulingo/screens/learn_path_screen.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/main_shell.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/practice_hub_screen.dart';
import 'package:mulingo/screens/theory_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/instrument_catalog_dialog.dart';
import 'package:mulingo/widgets/melody_composer_widget.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pop_band_stage_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';

const Size _kTablet = Size(1280, 800);
const Size _kMobile = Size(360, 740);

Future<void> _loadRealFonts() async {
  final quicksand = FontLoader('Quicksand')
    ..addFont(
      File('assets/fonts/Quicksand-Medium.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    )
    ..addFont(
      File('assets/fonts/Quicksand-Bold.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  await quicksand.load();

  final lato = FontLoader('Lato')
    ..addFont(
      File('assets/fonts/Lato-Regular.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    )
    ..addFont(
      File('assets/fonts/Lato-Bold.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  await lato.load();
}

void _resetState() {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.todayOverride = '';
  app.loadStateSync();
  app.setOnboardingCompleted(true);
  app.setPracticeInputMode(AppState.practiceModeTouch);
  app.setCueStage(AppState.cueStageGuided);
  AudioEngine.instance.clearEventLog();
}

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    await _loadRealFonts();
  });

  setUp(() async {
    _resetState();
    await MicPitchEngine.instance.stopListening();
  });

  tearDown(() async {
    await MicPitchEngine.instance.stopListening();
  });

  group('TheoryModule registration & My Instruments catalog', () {
    test('TheoryModule is registered in InstrumentRegistry under Theory & Ear', () {
      final mod = InstrumentRegistry.getModule(MusicTheory.instrumentTheory);
      expect(mod, isA<TheoryModule>());
      expect(mod.id, MusicTheory.instrumentTheory);
      expect(mod.displayName, 'Music Theory');
      expect(mod.familyId, 'theory');
      expect(mod.familyLabel, 'Theory & Ear');
      expect(mod.timbre, 'piano');
      expect(mod.notationMode, MusicTheory.notationStaffOnly);
      expect(mod.usesMicByDefault, isFalse);

      // PianoModule remains the canonical owner of the 'piano' timbre.
      expect(InstrumentRegistry.getModuleByTimbre('piano')?.id, MusicTheory.instrumentPiano);

      // Dynamic family list includes Theory & Ear.
      expect(
        InstrumentRegistry.getFamilies().any((f) => f.id == 'theory' && f.label == 'Theory & Ear'),
        isTrue,
      );
    });

    testWidgets('Music Theory is toggleable ON/OFF in AppState & InstrumentCatalogDialog under Theory & Ear',
        (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // Start with Piano only so Music Theory starts OFF.
      AppState.instance.setEnabledInstruments([MusicTheory.instrumentPiano]);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      expect(AppState.instance.isInstrumentEnabled(MusicTheory.instrumentTheory), isFalse);

      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: const Scaffold(
            body: InstrumentCatalogDialog(mode: InstrumentCatalogMode.manage),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Filter by the dynamic Theory & Ear family chip.
      final familyChip = find.byKey(const Key('inst_catalog_fam_theory'));
      expect(familyChip, findsOneWidget);
      await tester.ensureVisible(familyChip);
      await tester.tap(familyChip);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('inst_catalog_row_theory')), findsOneWidget);
      expect(find.text('Music Theory'), findsOneWidget);

      // Toggle Music Theory ON, then OFF.
      await tester.tap(find.byKey(const Key('inst_catalog_toggle_theory')));
      await tester.pumpAndSettle();
      expect(AppState.instance.isInstrumentEnabled(MusicTheory.instrumentTheory), isTrue);

      await tester.tap(find.byKey(const Key('inst_catalog_toggle_theory')));
      await tester.pumpAndSettle();
      expect(AppState.instance.isInstrumentEnabled(MusicTheory.instrumentTheory), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Music Theory inside LearnPathScreen, LessonSessionScreen & Pop Band', () {
    testWidgets('Switching active instrument to Music Theory renders all 5 Theory Labs & launches cleanly without forcing mic',
        (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppState.instance.setEnabledInstruments([MusicTheory.instrumentPiano, MusicTheory.instrumentTheory]);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);

      final shellKey = GlobalKey<MainShellState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: MainShell(key: shellKey, suppressAutoOnboarding: true),
        ),
      );
      await tester.pumpAndSettle();

      // All 5 Theory Lab units render natively in LearnPathScreen.
      final theoryUnits = Curriculum.getUnitsForInstrument(MusicTheory.instrumentTheory);
      expect(theoryUnits, hasLength(5));
      expect(find.byType(LearnPathScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('unit_card_0')),
          matching: find.textContaining('Theory Lab 1'),
        ),
        findsOneWidget,
      );
      for (int i = 0; i < theoryUnits.length; i++) {
        expect(find.byKey(Key('unit_card_$i'), skipOffstage: false), findsOneWidget);
      }

      // Launch the first Theory Lab lesson directly via MainShell.
      final firstLesson = Map<String, dynamic>.from((theoryUnits.first['lessons'] as List).first as Map);
      shellKey.currentState!.openLesson(firstLesson, instrumentId: MusicTheory.instrumentTheory);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(LessonSessionScreen), findsOneWidget);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LessonSessionScreen treats Music Theory as keyboard instrument in Touch mode without forcing mic',
        (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);
      AppState.instance.setPracticeInputMode(AppState.practiceModeTouch);
      AppState.instance.setCueStage(AppState.cueStageGuided);

      final exercises = <Map<String, dynamic>>[
        {
          'type': 'staff_play_phrase',
          'instrument_id': MusicTheory.instrumentTheory,
          'prompt': 'Play the C-D-E phrase on the keyboard!',
          'target_midis': [60, 62, 64],
          'clef': 'treble',
        },
        {
          'type': 'echo_play',
          'instrument_id': MusicTheory.instrumentTheory,
          'prompt': 'Echo the 3-note melody by ear!',
          'target_midis': [60, 64, 67],
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: Scaffold(
            body: LessonSessionScreen(
              lesson: const {
                'id': 'theory_keyboard_touch_test',
                'title': 'Theory Staff Reading',
                'xp': 25,
                'gems': 10,
              },
              instrumentId: MusicTheory.instrumentTheory,
              exercisesOverride: exercises,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Staff-only notation + interactive PianoWidget, and NO forced mic in Touch mode.
      expect(find.byType(StaffWidget), findsWidgets);
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PopBandStageWidget renders cleanly for Music Theory with PIANO GROOVE', (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 220,
              child: PopBandStageWidget(
                instrumentId: MusicTheory.instrumentTheory,
                grooveId: 'island_strum',
                bars: [
                  {'section_name': 'VERSE', 'chord': 'C'},
                  {'section_name': 'VERSE', 'chord': 'G'},
                  {'section_name': 'CHORUS', 'chord': 'Am'},
                  {'section_name': 'CHORUS', 'chord': 'F'},
                ],
                activeBarIndex: 0,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(PopBandStageWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('4-tab MainShell & 4-subtab PracticeHubScreen', () {
    for (final entry in {'tablet 1280x800': _kTablet, 'mobile 360x740': _kMobile}.entries) {
      testWidgets('MainShell renders exactly 4 primary tabs with zero Create tab at ${entry.key}', (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final isCompact = UITheme.isCompact(entry.value.width);
        final prefix = isCompact ? 'nav_bottom_' : 'nav_rail_';

        final shellKey = GlobalKey<MainShellState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: UITheme.buildThemeData(),
            home: MainShell(key: shellKey, suppressAutoOnboarding: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(Key('${prefix}learn')), findsOneWidget);
        expect(find.byKey(Key('${prefix}songs')), findsOneWidget);
        expect(find.byKey(Key('${prefix}practice')), findsOneWidget);
        expect(find.byKey(Key('${prefix}progress')), findsOneWidget);
        expect(find.byKey(Key('${prefix}create')), findsNothing);
        expect(find.text('Create'), findsNothing);

        // Verify all 4 tabs navigate cleanly without overflow.
        for (final tab in [
          MulingoRouter.tabLearn,
          MulingoRouter.tabSongs,
          MulingoRouter.tabPractice,
          MulingoRouter.tabProgress,
        ]) {
          shellKey.currentState!.selectTab(tab);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(shellKey.currentState!.currentTab, tab);
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('PracticeHubScreen renders 4 sub-tabs with zero overflow & zero truncation at ${entry.key}',
          (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final hubKey = GlobalKey<PracticeHubScreenState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: UITheme.buildThemeData(),
            home: Scaffold(body: PracticeHubScreen(key: hubKey)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final isMobile = entry.value.width < UITheme.breakpointSmallPhone;
        final expectedLabels = isMobile
            ? const ['Daily', 'Sprint', 'Studio', 'Compose']
            : const ['Daily Pitch', 'Sight-Read', 'Free Studio', 'Compose & Scales'];
        final ids = const ['daily', 'sprint', 'studio', 'compose'];

        for (var i = 0; i < ids.length; i++) {
          final btnFinder = find.byKey(Key('practice_tab_${ids[i]}'));
          expect(btnFinder, findsOneWidget);
          expect(find.text(expectedLabels[i]), findsOneWidget);

          // Verify zero text truncation (TextPainter width fits comfortably inside button inner width).
          final textWidget = tester.widget<Text>(find.text(expectedLabels[i]));
          final tp = TextPainter(
            text: TextSpan(text: expectedLabels[i], style: textWidget.style),
            maxLines: 1,
            textDirection: TextDirection.ltr,
          )..layout();
          final btnSize = tester.getSize(btnFinder);
          expect(btnSize.height, greaterThanOrEqualTo(isMobile ? 48.0 : 42.0));
          expect(
            tp.width,
            lessThanOrEqualTo(btnSize.width - (isMobile ? 10.0 : 24.0) + 0.5),
            reason: 'Tab "${expectedLabels[i]}" should not truncate inside ${btnSize.width}px at ${entry.key}',
          );
        }

        // Open Compose sub-tab -> TheoryScreen shows 2 sub-tabs (no Theory Path tab).
        await tester.tap(find.byKey(const Key('practice_tab_compose')));
        await tester.pumpAndSettle();
        expect(hubKey.currentState!.activeIndex, MulingoRouter.practiceSubCompose);
        expect(find.byType(MelodyComposerWidget), findsOneWidget);
        expect(find.byKey(const Key('theory_subtab_compose')), findsOneWidget);
        expect(find.byKey(const Key('theory_subtab_world')), findsOneWidget);
        expect(find.byKey(const Key('theory_subtab_track')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('PracticeHubScreen inside MainShell preserves unsaved composer melody across 880px resize',
        (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final shellKey = GlobalKey<MainShellState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: MainShell(key: shellKey, initialTab: MulingoRouter.tabPractice, suppressAutoOnboarding: true),
        ),
      );
      await tester.pumpAndSettle();

      shellKey.currentState!.openPracticeSubtab(MulingoRouter.practiceSubCompose);
      await tester.pumpAndSettle();

      const melody = [60, 62, 64, 67, -1, 69, 67, 60];
      shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.setSteps(melody);
      await tester.pump();

      // Resize across the 880px breakpoint (tablet -> mobile -> tablet).
      tester.view.physicalSize = _kMobile;
      await tester.pumpAndSettle();
      expect(
        shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.steps,
        melody,
      );

      tester.view.physicalSize = _kTablet;
      await tester.pumpAndSettle();
      expect(
        shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.steps,
        melody,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('openWorldScales() navigates directly to Practice -> Compose -> World Scales', (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final shellKey = GlobalKey<MainShellState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: MainShell(key: shellKey, initialTab: MulingoRouter.tabLearn, suppressAutoOnboarding: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(shellKey.currentState!.currentTab, MulingoRouter.tabLearn);

      // Navigate via MainShell.openWorldScales() (same callback wired into MulingoRouter.onOpenWorldScales).
      shellKey.currentState!.openWorldScales();
      await tester.pumpAndSettle();

      expect(shellKey.currentState!.currentTab, MulingoRouter.tabPractice);
      final hub = shellKey.currentState!.practiceHubKey.currentState!;
      expect(hub.activeIndex, MulingoRouter.practiceSubCompose);
      expect(hub.theoryKey.currentState!.subtab, TheoryScreen.subtabWorld);
      expect(find.byKey(const Key('world_staff')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Also verify MulingoRouter wired into LearnPathScreen invokes openWorldScales().
      shellKey.currentState!.selectTab(MulingoRouter.tabLearn);
      await tester.pumpAndSettle();
      hub.theoryKey.currentState!.selectSubtab(TheoryScreen.subtabCompose);
      await tester.pump();
      final learnWidget = tester.widget<LearnPathScreen>(find.byType(LearnPathScreen));
      learnWidget.router.openWorldScales();
      await tester.pumpAndSettle();

      expect(shellKey.currentState!.currentTab, MulingoRouter.tabPractice);
      expect(hub.activeIndex, MulingoRouter.practiceSubCompose);
      expect(hub.theoryKey.currentState!.subtab, TheoryScreen.subtabWorld);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'tapping Melody Composer after World Scales resets TheoryScreen back to Melody Composer',
        (tester) async {
      tester.view.physicalSize = _kTablet;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppState.instance.setEnabledInstruments([MusicTheory.instrumentPiano, MusicTheory.instrumentTheory]);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);

      final shellKey = GlobalKey<MainShellState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          home: MainShell(key: shellKey, initialTab: MulingoRouter.tabLearn, suppressAutoOnboarding: true),
        ),
      );
      await tester.pumpAndSettle();

      // 1. From Learn (Music Theory), tap World Scales -> lands on Practice -> World Scales.
      final worldBtn = find.byKey(const Key('theory_open_world_btn'));
      expect(worldBtn, findsOneWidget);
      await tester.ensureVisible(worldBtn);
      await tester.tap(worldBtn);
      await tester.pumpAndSettle();

      final hub = shellKey.currentState!.practiceHubKey.currentState!;
      expect(shellKey.currentState!.currentTab, MulingoRouter.tabPractice);
      expect(hub.activeIndex, MulingoRouter.practiceSubCompose);
      expect(hub.theoryKey.currentState!.subtab, TheoryScreen.subtabWorld);
      expect(find.byKey(const Key('world_staff')), findsOneWidget);

      // 2. Return to Learn and tap Melody Composer -> MUST reset back to Melody Composer.
      shellKey.currentState!.selectTab(MulingoRouter.tabLearn);
      await tester.pumpAndSettle();
      final composeBtn = find.byKey(const Key('theory_open_composer_btn'));
      expect(composeBtn, findsOneWidget);
      await tester.ensureVisible(composeBtn);
      await tester.tap(composeBtn);
      await tester.pumpAndSettle();

      expect(shellKey.currentState!.currentTab, MulingoRouter.tabPractice);
      expect(hub.activeIndex, MulingoRouter.practiceSubCompose);
      expect(hub.theoryKey.currentState!.subtab, TheoryScreen.subtabCompose);
      expect(find.byType(MelodyComposerWidget), findsOneWidget);

      // 3. Also verify post-frame path when PracticeHub is temporarily unmounted (Profile overlay open).
      shellKey.currentState!.openWorldScales();
      await tester.pumpAndSettle();
      expect(
        shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.subtab,
        TheoryScreen.subtabWorld,
      );
      shellKey.currentState!.openProfile();
      await tester.pumpAndSettle();
      shellKey.currentState!.openPracticeSubtab(MulingoRouter.practiceSubCompose);
      await tester.pumpAndSettle();

      expect(shellKey.currentState!.currentTab, MulingoRouter.tabPractice);
      expect(
        shellKey.currentState!.practiceHubKey.currentState!.theoryKey.currentState!.subtab,
        TheoryScreen.subtabCompose,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
