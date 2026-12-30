import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/bootstrap.dart';
import 'core/ui_theme.dart';
import 'screens/main_shell.dart';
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

class MulingoApp extends StatelessWidget {
  const MulingoApp({
    super.key,
    this.initialTab = 0,
    this.suppressAutoOnboarding = false,
  });

  final int initialTab;
  final bool suppressAutoOnboarding;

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
            initialTab: initialTab,
            suppressAutoOnboarding: suppressAutoOnboarding,
          ),
        );
      },
    );
  }
}
