import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/bootstrap.dart';
import 'core/ui_theme.dart';
import 'screens/main_shell.dart';
import 'services/wake_lock_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    // Edge-to-edge transparent system bars with crisp dark icons -> ZERO white top bar on Android!
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: UITheme.bgSurface,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }
  await MulingoBootstrap.initialize();
  runApp(const MulingoApp());
}

class MulingoApp extends StatefulWidget {
  const MulingoApp({
    super.key,
    this.initialTab = 0,
    this.suppressAutoOnboarding = false,
  });

  final int initialTab;
  final bool suppressAutoOnboarding;

  @override
  State<MulingoApp> createState() => _MulingoAppState();
}

class _MulingoAppState extends State<MulingoApp> with WidgetsBindingObserver {
  bool _isForeground = true;
  bool? _lastWakeLockDesired;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppState.instance.addListener(_onAppStateChanged);
    final initialLifecycle = WidgetsBinding.instance.lifecycleState;
    _isForeground = initialLifecycle == null ||
        initialLifecycle == AppLifecycleState.resumed ||
        initialLifecycle == AppLifecycleState.inactive;
    _syncWakeLock(force: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppState.instance.removeListener(_onAppStateChanged);
    if (_lastWakeLockDesired == true) {
      _lastWakeLockDesired = false;
      unawaited(WakeLockService.instance.setEnabled(false));
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _isForeground = true;
        _syncWakeLock(force: AppState.instance.keepScreenAwake);
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _isForeground = false;
        _syncWakeLock();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _onAppStateChanged() {
    _syncWakeLock();
  }

  void _syncWakeLock({bool force = false}) {
    final desired = _isForeground && AppState.instance.keepScreenAwake;
    if (!force && _lastWakeLockDesired == desired) return;
    _lastWakeLockDesired = desired;
    unawaited(WakeLockService.instance.setEnabled(desired));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final scale = AppState.instance.uiScaleMultiplier;
        return MaterialApp(
          title: 'Mulingo',
          debugShowCheckedModeBanner: false,
          theme: UITheme.buildThemeData(),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(scale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: MainShell(
            initialTab: widget.initialTab,
            suppressAutoOnboarding: widget.suppressAutoOnboarding,
          ),
        );
      },
    );
  }
}
