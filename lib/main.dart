import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/ui_theme.dart';
import 'services/cloud_sync.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  await AppState.instance.initialize();
  await CloudSync.instance.initialize();
  runApp(const MulingoApp());
}

class MulingoApp extends StatelessWidget {
  const MulingoApp({super.key});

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
          home: const Scaffold(
            backgroundColor: UITheme.bgMain,
            body: SafeArea(
              child: Center(
                child: Text('Mulingo Flutter Foundation'),
              ),
            ),
          ),
        );
      },
    );
  }
}
