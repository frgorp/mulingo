import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/instruments/instrument_module.dart';
import 'package:mulingo/instruments/instrument_registry.dart';
import 'package:mulingo/screens/badges_screen.dart';
import 'package:mulingo/screens/main_shell.dart';
import 'package:mulingo/screens/practice_studio_screen.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/cloud_sync.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/instrument_catalog_dialog.dart';
import 'package:mulingo/widgets/onboarding_overlay.dart';

class _CustomTestModule extends InstrumentModule {
  const _CustomTestModule({
    required this.id,
    required this.displayName,
    required this.familyId,
    required this.familyLabel,
  });

  @override
  final String id;
  @override
  final String displayName;
  @override
  final String familyId;
  @override
  final String familyLabel;
  @override
  String get tagline => 'Custom community instrument module';
  @override
  String get timbre => 'piano';
}

void _resetProfile() {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.data = {'version': 2, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
  app.loadStateSync();
}

void main() {
  setUpAll(() {
    InstrumentRegistry.initialize();
    AudioEngine.testMode = true;
    MicPitchEngine.testMode = true;
  });

  setUp(_resetProfile);

  tearDown(() {
    InstrumentRegistry.resetDefaults();
    _resetProfile();
  });

  group('Enabled Instruments State & CloudSync v2', () {
    test('toggling ON/OFF preserves progress, guards last instrument, and auto-switches active', () {
      final app = AppState.instance;
      app.setActiveInstrument(MusicTheory.instrumentPiano);
      app.recordSessionComplete(
        sessionId: 'basics_notes',
        isDailyPitch: false,
        accuracy: 1.0,
        xpEarned: 40,
        gemsEarned: 15,
        instrumentUsed: MusicTheory.instrumentPiano,
      );
      expect(app.getInstrumentProgress(MusicTheory.instrumentPiano)['xp'], greaterThanOrEqualTo(40));

      // Focus down to Piano + Voice
      app.setEnabledInstruments([MusicTheory.instrumentPiano, MusicTheory.instrumentVoice]);
      expect(app.enabledInstruments, [MusicTheory.instrumentPiano, MusicTheory.instrumentVoice]);
      expect(app.isInstrumentEnabled(MusicTheory.instrumentGuitar), isFalse);

      // Turning OFF currently active Piano switches activeInstrument to Voice, while preserving Piano XP!
      expect(app.setInstrumentEnabled(MusicTheory.instrumentPiano, false), isTrue);
      expect(app.activeInstrument, MusicTheory.instrumentVoice);
      expect(app.enabledInstruments, [MusicTheory.instrumentVoice]);
      expect(app.getInstrumentProgress(MusicTheory.instrumentPiano)['xp'], greaterThanOrEqualTo(40));

      // Guard: cannot turn off the very last remaining enabled instrument!
      expect(app.setInstrumentEnabled(MusicTheory.instrumentVoice, false), isFalse);
      expect(app.enabledInstruments, [MusicTheory.instrumentVoice]);

      // Re-enabling Piano brings it back with all XP intact!
      expect(app.setInstrumentEnabled(MusicTheory.instrumentPiano, true), isTrue);
      expect(app.enabledInstruments, [MusicTheory.instrumentVoice, MusicTheory.instrumentPiano]);
      expect(app.getInstrumentProgress(MusicTheory.instrumentPiano)['xp'], greaterThanOrEqualTo(40));
    });

    test('CloudSync mergeSaveData respects newer enabled_instruments timestamp across devices', () {
      final local = {
        'version': 2,
        'active_profile_id': 'p1',
        'profiles': [
          {
            'id': 'p1',
            'name': 'Maya',
            'instrument': 'piano',
            'enabled_instruments': ['piano', 'guitar', 'voice'],
            'enabled_instruments_updated_at': 1000,
          }
        ],
      };
      final remoteNewer = {
        'version': 2,
        'active_profile_id': 'p1',
        'profiles': [
          {
            'id': 'p1',
            'name': 'Maya',
            'instrument': 'voice',
            'enabled_instruments': ['voice'],
            'enabled_instruments_updated_at': 2000,
          }
        ],
      };
      final merged = CloudSync.mergeSaveData(local, remoteNewer);
      final p = (merged['profiles'] as List).first as Map<String, dynamic>;
      expect(p['enabled_instruments'], ['voice']);
      expect(p['enabled_instruments_updated_at'], 2000);
    });
  });

  group('Scalable Instrument Catalog UI & 35+ Module Stress Test', () {
    for (final size in [const Size(360, 740), const Size(1280, 800)]) {
      testWidgets('InstrumentCatalogDialog scales cleanly to 35 modules with search & dynamic families at ${size.width.toInt()}',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Dynamically register 25 extra community modules across 2 brand-new families!
        for (var i = 0; i < 25; i++) {
          final isPerc = i.isEven;
          InstrumentRegistry.registerModule(_CustomTestModule(
            id: isPerc ? 'custom_marimba_$i' : 'custom_erhu_$i',
            displayName: isPerc ? 'Concert Marimba $i' : 'Silk Erhu $i',
            familyId: isPerc ? 'percussion' : 'world_folk',
            familyLabel: isPerc ? 'Percussion' : 'World Folk',
          ));
        }
        expect(InstrumentRegistry.getAllModules().length, 36);
        expect(InstrumentRegistry.getFamilies().map((f) => f.id), containsAll(['percussion', 'world_folk']));

        // Start focused on 2 instruments
        AppState.instance.setEnabledInstruments([MusicTheory.instrumentPiano, MusicTheory.instrumentVoice]);

        await tester.pumpWidget(MaterialApp(
          theme: UITheme.buildThemeData(),
          home: const Scaffold(body: InstrumentCatalogDialog(mode: InstrumentCatalogMode.manage)),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('2 / 36 active'), findsOneWidget);

        // Filter dynamically by the brand-new 'Percussion' family
        await tester.ensureVisible(find.byKey(const Key('inst_catalog_fam_percussion')));
        await tester.tap(find.byKey(const Key('inst_catalog_fam_percussion')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('inst_catalog_row_custom_marimba_0')), findsOneWidget);
        expect(find.byKey(const Key('inst_catalog_row_piano')), findsNothing);

        // Search directly for a specific module among 35
        await tester.ensureVisible(find.byKey(const Key('inst_catalog_fam_all')));
        await tester.tap(find.byKey(const Key('inst_catalog_fam_all')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('inst_catalog_search')), 'Erhu 11');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('inst_catalog_row_custom_erhu_11')), findsOneWidget);

        // Toggle it ON!
        await tester.tap(find.byKey(const Key('inst_catalog_toggle_custom_erhu_11')));
        await tester.pumpAndSettle();
        expect(AppState.instance.isInstrumentEnabled('custom_erhu_11'), isTrue);
        expect(find.text('3 / 36 active'), findsOneWidget);

        // Verify guard message when trying to disable the last remaining instrument
        AppState.instance.setEnabledInstruments([MusicTheory.instrumentVoice]);
        await tester.tap(find.byKey(const Key('inst_catalog_search_clear')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('inst_catalog_fam_enabled')));
        await tester.tap(find.byKey(const Key('inst_catalog_fam_enabled')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('inst_catalog_toggle_voice')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('inst_catalog_guard_msg')), findsOneWidget);
        expect(AppState.instance.enabledInstruments, [MusicTheory.instrumentVoice]);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('MainShell switcher, ProfileScreen, BadgesScreen & PracticeStudio respect enabledInstruments',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Focus learner on Singing + Piano only
      AppState.instance.setEnabledInstruments([MusicTheory.instrumentVoice, MusicTheory.instrumentPiano]);
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);

      // 1. MainShell top-bar switcher only shows enabled instruments + Manage button
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: const MainShell(suppressAutoOnboarding: true),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hud_instrument_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inst_pick_voice')), findsOneWidget);
      expect(find.byKey(const Key('inst_pick_piano')), findsOneWidget);
      expect(find.byKey(const Key('inst_pick_otamatone')), findsNothing);
      expect(find.byKey(const Key('inst_pick_manage_btn')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('inst_pick_manage_btn')))).pop();
      await tester.pumpAndSettle();

      // 2. BadgesScreen only renders mastery cards for enabled instruments + Manage button
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: const Scaffold(body: BadgesScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('badges_mastery_voice')), findsOneWidget);
      expect(find.byKey(const Key('badges_mastery_piano')), findsOneWidget);
      expect(find.byKey(const Key('badges_mastery_trumpet')), findsNothing);
      expect(find.byKey(const Key('badges_manage_inst_btn')), findsOneWidget);

      // 3. ProfileScreen shows bounded chips (<= 5 + "+N more" pill) & scalable Starter Picker
      AppState.instance.enableAllInstruments();
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: const ProfileScreen(),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_manage_inst_btn')), findsOneWidget);
      expect(find.byKey(const Key('profile_inst_more_pill')), findsOneWidget);
      expect(find.byKey(const Key('create_inst_picker_btn')), findsOneWidget);

      // 4. PracticeStudio respects enabled instruments without overflow
      AppState.instance.setEnabledInstruments([MusicTheory.instrumentPiano, MusicTheory.instrumentGuitar]);
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: const Scaffold(body: PracticeStudioScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 active instruments'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Completing first-run Onboarding starts cleanly with only the chosen instrument enabled',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: const OnboardingOverlay(),
      ));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('onboarding_inst_violin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding_inst_violin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding_primary')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding_primary')));
      await tester.pumpAndSettle();

      expect(AppState.instance.activeInstrument, MusicTheory.instrumentViolin);
      expect(AppState.instance.enabledInstruments, [MusicTheory.instrumentViolin]);
      expect(tester.takeException(), isNull);
    });
  });
}
