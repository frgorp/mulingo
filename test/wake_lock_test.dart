import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/core/web_bridge.dart';
import 'package:mulingo/main.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/wake_lock_service.dart';
import 'package:mulingo/state/app_state.dart';

void _resetAppState() {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.saveFilePathOverride = null;
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.loadStateSync();
  app.setOnboardingCompleted(true);
  AudioEngine.instance.clearEventLog();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    WakeLockService.instance.resetForTesting();
    WebBridge.memoryStoreForTesting = null;
    WebBridge.webWakeLockOverrideForTesting = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WakeLockService.channel, null);
    _resetAppState();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WakeLockService.channel, null);
    WakeLockService.instance.resetForTesting();
    WebBridge.memoryStoreForTesting = null;
    WebBridge.webWakeLockOverrideForTesting = null;
    AppState.instance.persistenceEnabled = false;
    AppState.instance.saveFilePathOverride = null;
  });

  group('AppState.keepScreenAwake', () {
    test('defaults to true, persists across save/load, and supports per-profile values', () async {
      final tmpDir = await Directory.systemTemp.createTemp('mulingo_wakelock_test_');
      addTearDown(() async {
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });
      final savePath = '${tmpDir.path}/mulingo_save.json';

      final state = AppState()
        ..persistenceEnabled = true
        ..saveFilePathOverride = savePath;
      await state.initialize();

      // Default is true.
      expect(state.keepScreenAwake, isTrue);
      expect(state.getActiveProfile()['keep_screen_awake'], isTrue);

      // Toggle OFF and verify disk persistence across fresh AppState reload.
      state.setKeepScreenAwake(false);
      expect(state.keepScreenAwake, isFalse);

      final secondId = state.createProfile('Second Learner');
      expect(state.keepScreenAwake, isTrue);

      final reloaded = AppState()
        ..persistenceEnabled = true
        ..saveFilePathOverride = savePath;
      await reloaded.initialize();
      expect(reloaded.getActiveProfile()['id'], secondId);
      expect(reloaded.keepScreenAwake, isTrue);

      final firstId = (reloaded.getProfiles().first['id'] ?? '').toString();
      reloaded.selectProfile(firstId);
      expect(reloaded.keepScreenAwake, isFalse);

      reloaded.setKeepScreenAwake(true);
      expect(reloaded.keepScreenAwake, isTrue);
    });

    test('persists across browser KV reload via WebBridge', () async {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;

      final state = AppState()..persistenceEnabled = true;
      await state.initialize();
      expect(state.keepScreenAwake, isTrue);

      state.setKeepScreenAwake(false);
      expect(kv[AppState.webSaveStorageKey], contains('"keep_screen_awake":false'));

      final reloaded = AppState()..persistenceEnabled = true;
      await reloaded.initialize();
      expect(reloaded.keepScreenAwake, isFalse);
    });

    test('migrates legacy profiles cleanly without clobbering explicit false', () {
      final state = AppState()..persistenceEnabled = false;
      state.data = {
        'version': 1,
        'active_profile_id': 'legacy_a',
        'profiles': [
          {
            'id': 'legacy_a',
            'name': 'Legacy Default',
            'xp': 120,
          },
          {
            'id': 'legacy_b',
            'name': 'Explicit Off',
            'keep_screen_awake': false,
          },
        ],
      };

      state.migrateProfiles();
      expect(state.keepScreenAwake, isTrue);
      expect(state.getActiveProfile()['keep_screen_awake'], isTrue);

      state.selectProfile('legacy_b');
      expect(state.keepScreenAwake, isFalse);
      expect(state.getActiveProfile()['keep_screen_awake'], isFalse);
    });
  });

  group('WakeLockService', () {
    test('invokes com.mulingo.app/wakelock setEnabled cleanly and tracks isActive', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WakeLockService.channel, (call) async {
        calls.add(call);
        return null;
      });

      final svc = WakeLockService.instance;
      expect(svc.isActive, isFalse);

      await svc.setEnabled(true);
      expect(svc.isActive, isTrue);
      expect(calls, hasLength(1));
      expect(calls.last.method, 'setEnabled');
      expect(calls.last.arguments, {'enabled': true});

      await svc.setEnabled(false);
      expect(svc.isActive, isFalse);
      expect(calls, hasLength(2));
      expect(calls.last.method, 'setEnabled');
      expect(calls.last.arguments, {'enabled': false});
    });

    test('swallows MissingPluginException and PlatformException gracefully', () async {
      // No mock handler registered -> triggers MissingPluginException internally.
      final svc = WakeLockService.instance;
      await expectLater(svc.setEnabled(true), completes);
      expect(svc.isActive, isTrue);
      await expectLater(svc.setEnabled(false), completes);
      expect(svc.isActive, isFalse);

      // PlatformException is also swallowed cleanly.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WakeLockService.channel, (call) async {
        throw PlatformException(code: 'UNSUPPORTED', message: 'No display server');
      });
      await expectLater(svc.setEnabled(true), completes);
      expect(svc.isActive, isTrue);
    });

    test('routes through WebBridge.setWakeLock on Web and supports testMode/hooks', () async {
      final webCalls = <bool>[];
      WebBridge.webWakeLockOverrideForTesting = (enabled) async {
        webCalls.add(enabled);
      };
      WakeLockService.isWebOverrideForTesting = true;

      final svc = WakeLockService.instance;
      await svc.setEnabled(true);
      await svc.setEnabled(false);
      expect(webCalls, [true, false]);

      // testMode skips platform dispatch while still tracking isActive.
      WakeLockService.isWebOverrideForTesting = false;
      WakeLockService.testMode = true;
      var nativeInvoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WakeLockService.channel, (call) async {
        nativeInvoked = true;
        return null;
      });
      await svc.setEnabled(true);
      expect(svc.isActive, isTrue);
      expect(nativeInvoked, isFalse);

      // Custom test hook captures transitions cleanly.
      final hookCalls = <bool>[];
      WakeLockService.setEnabledOverrideForTesting = (enabled) async {
        hookCalls.add(enabled);
      };
      await svc.setEnabled(false);
      expect(hookCalls, [false]);
      expect(svc.isActive, isFalse);
    });
  });

  group('MulingoApp lifecycle & ProfileScreen toggle', () {
    testWidgets(
      'acquires on startup, releases on paused/hidden/detached, re-acquires on resumed, and toggles live via ProfileScreen',
      (tester) async {
        final sent = <bool>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(WakeLockService.channel, (call) async {
          if (call.method == 'setEnabled') {
            final args = call.arguments as Map;
            sent.add(args['enabled'] as bool);
          }
          return null;
        });

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const MulingoApp(suppressAutoOnboarding: true));
        await tester.pumpAndSettle();

        // Acquired on startup when keepScreenAwake == true.
        expect(sent, [true]);
        expect(WakeLockService.instance.isActive, isTrue);

        // Unrelated AppState changes must not spam the platform channel.
        AppState.instance.setDailyXpGoal(100);
        await tester.pump();
        expect(sent, [true]);

        // Transition foreground -> inactive -> hidden -> paused (valid Flutter lifecycle).
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        expect(sent, [true]); // inactive does not flicker wake lock
        expect(WakeLockService.instance.isActive, isTrue);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        expect(sent, [true, false]);
        expect(WakeLockService.instance.isActive, isFalse);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(sent, [true, false]); // already released, no duplicate spam
        expect(WakeLockService.instance.isActive, isFalse);

        // Return paused -> hidden -> inactive -> resumed re-acquires wake lock.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        expect(WakeLockService.instance.isActive, isFalse);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(sent, [true, false, true]);
        expect(WakeLockService.instance.isActive, isTrue);

        // Detached path: resumed -> inactive -> hidden -> paused -> detached -> resumed.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
        await tester.pump();
        expect(sent.last, isFalse);
        expect(WakeLockService.instance.isActive, isFalse);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(sent.last, isTrue);
        expect(WakeLockService.instance.isActive, isTrue);

        // Open ProfileScreen via Left Rail Profile button and toggle Keep Screen Awake OFF.
        final profileBtn = find.byKey(const Key('rail_profile_btn'));
        expect(profileBtn, findsOneWidget);
        await tester.tap(profileBtn);
        await tester.pumpAndSettle();

        final toggleFinder = find.byKey(const Key('keep_screen_awake_toggle'));
        expect(toggleFinder, findsOneWidget);
        expect(find.text('Keep Screen Awake'), findsOneWidget);
        expect(
          find.text(
            'Keeps your screen lit hands-free while reading sheet music or playing your instrument.',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(toggleFinder);
        await tester.pumpAndSettle();

        final countBeforeOff = sent.length;
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(AppState.instance.keepScreenAwake, isFalse);
        expect(sent.length, countBeforeOff + 1);
        expect(sent.last, isFalse);
        expect(WakeLockService.instance.isActive, isFalse);

        // Background + resume while preference is OFF must NOT re-acquire.
        final countWhileOff = sent.length;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(sent.length, countWhileOff);
        expect(WakeLockService.instance.isActive, isFalse);

        // Toggling back ON re-acquires immediately.
        await tester.ensureVisible(toggleFinder);
        await tester.pumpAndSettle();
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(AppState.instance.keepScreenAwake, isTrue);
        expect(sent.last, isTrue);
        expect(WakeLockService.instance.isActive, isTrue);

        // Clean dispose releases wake lock with zero stray tickers.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(sent.last, isFalse);
        expect(WakeLockService.instance.isActive, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'startup with keepScreenAwake == false explicitly clears native flag and profile switch syncs live',
      (tester) async {
        final sent = <bool>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(WakeLockService.channel, (call) async {
          if (call.method == 'setEnabled') {
            sent.add((call.arguments as Map)['enabled'] as bool);
          }
          return null;
        });

        final app = AppState.instance;
        app.setKeepScreenAwake(false);
        final offProfileId = (app.getActiveProfile()['id'] ?? '').toString();
        final onProfileId = app.createProfile('Awake Profile');
        expect(app.keepScreenAwake, isTrue);
        app.selectProfile(offProfileId);
        expect(app.keepScreenAwake, isFalse);

        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const MulingoApp(suppressAutoOnboarding: true));
        await tester.pumpAndSettle();

        // Startup explicitly sends false to clear Android's onCreate FLAG_KEEP_SCREEN_ON.
        expect(sent, [false]);
        expect(WakeLockService.instance.isActive, isFalse);

        // Switching to a profile with keepScreenAwake == true enables wake lock live.
        app.selectProfile(onProfileId);
        await tester.pump();
        expect(sent, [false, true]);
        expect(WakeLockService.instance.isActive, isTrue);

        // Direct observer paused check (as on Android when paused fires directly) releases cleanly.
        final observer = tester.state(find.byType(MulingoApp)) as WidgetsBindingObserver;
        observer.didChangeAppLifecycleState(AppLifecycleState.paused);
        await tester.pump();
        expect(sent, [false, true, false]);
        expect(WakeLockService.instance.isActive, isFalse);

        observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await tester.pump();
        expect(sent, [false, true, false, true]);
        expect(WakeLockService.instance.isActive, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(sent.last, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ProfileScreen Keep Screen Awake toggle renders cleanly on mobile 360x740', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: UITheme.buildThemeData(),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final toggle = find.byKey(const Key('keep_screen_awake_toggle'));
      expect(toggle, findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();

      expect(AppState.instance.keepScreenAwake, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(AppState.instance.keepScreenAwake, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
