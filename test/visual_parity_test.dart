import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/main_shell.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';

Future<void> _loadFontsForGoldens() async {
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

  // Load DejaVu Sans symbol fallback & MaterialIcons when available locally
  final dejaVu = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  if (dejaVu.existsSync()) {
    final loader = FontLoader('DejaVu Sans')
      ..addFont(dejaVu.readAsBytes().then((b) => ByteData.sublistView(b)));
    await loader.load();
  }
  final home = Platform.environment['HOME'] ?? '';
  final matIcons = File(
      '$home/.cache/mulingo-toolchain/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (matIcons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(matIcons.readAsBytes().then((b) => ByteData.sublistView(b)));
    await loader.load();
  }
}

Future<void> _precacheMascots(WidgetTester tester) async {
  final ctx = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final path in const [
      'assets/mascot/pip_idle.png',
      'assets/mascot/pip_singing.png',
      'assets/mascot/pip_thinking.png',
      'assets/mascot/bramble_idle.png',
      'assets/mascot/bramble_singing.png',
    ]) {
      await precacheImage(AssetImage(path), ctx);
    }
  });
  await tester.pump();
}

void _setupDemoProfile({String instrument = MusicTheory.instrumentPiano}) {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.todayOverride = '2026-12-29';
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.loadStateSync();
  app.setProfileName('Maya');
  app.setCompanionId('pip');
  app.setActiveInstrument(instrument);
  app.setOnboardingCompleted(true);

  app.todayOverride = '2026-12-27';
  app.recordSessionComplete(
    sessionId: 'piano_basics_notes',
    isDailyPitch: false,
    accuracy: 0.96,
    xpEarned: 55,
    gemsEarned: 20,
    instrumentUsed: MusicTheory.instrumentPiano,
  );
  app.todayOverride = '2026-12-28';
  app.recordSessionComplete(
    sessionId: 'daily_pitch_mixed',
    isDailyPitch: true,
    accuracy: 0.92,
    xpEarned: 75,
    gemsEarned: 15,
    instrumentUsed: MusicTheory.instrumentPiano,
  );
  app.todayOverride = '2026-12-29';
  app.recordSessionComplete(
    sessionId: 'songbook_ode_to_joy',
    isDailyPitch: false,
    accuracy: 0.88,
    xpEarned: 35,
    gemsEarned: 15,
    instrumentUsed: MusicTheory.instrumentPiano,
  );
  app.setActiveInstrument(instrument);
}

void main() {
  final captureGoldens = Platform.environment['MULINGO_CAPTURE_GOLDENS'] == '1';

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    await _loadFontsForGoldens();
  });

  testWidgets('Full MainShell tablet 1280x800 & mobile 360x740 visual parity',
      (tester) async {
    _setupDemoProfile(instrument: MusicTheory.instrumentPiano);

    final boundaryKey = GlobalKey();
    final shellKey = GlobalKey<MainShellState>();

    // --- 1. Tablet 1280x800 ---
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: UITheme.buildThemeData(),
          home: MainShell(key: shellKey, suppressAutoOnboarding: true),
        ),
      ),
    );
    await _precacheMascots(tester);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('MULINGO'), findsOneWidget);
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/01_learn_path_1280.png'),
      );
    }

    // Songs -> Songbook
    shellKey.currentState!.selectTab(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/05_songs_songbook_1280.png'),
      );
    }

    // Songs -> Karaoke
    shellKey.currentState!.openKaraokeSong('twinkle');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/06_songs_karaoke_1280.png'),
      );
    }

    // Practice -> Sight-Read Sprint
    shellKey.currentState!.openPracticeSubtab(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/07_practice_sprint_1280.png'),
      );
    }

    // Practice -> Compose & Scales (Melody Composer)
    shellKey.currentState!.openPracticeSubtab(MulingoRouter.practiceSubCompose);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/08_create_composer_1280.png'),
      );
    }

    // Progress -> Badges & 7-Day Rhythm
    shellKey.currentState!.selectTab(MulingoRouter.tabProgress);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/09_progress_badges_1280.png'),
      );
    }

    // --- 2. Mobile 360x740 Singing Learn Path ---
    AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
    shellKey.currentState!.selectTab(0);
    tester.view.physicalSize = const Size(360, 740);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/02_mobile_learn_singing_360.png'),
      );
    }

    // --- 3. Tablet 1280x800 Piano Chord Lesson (real ExerciseGenerator output!) ---
    tester.view.physicalSize = const Size(1280, 800);
    AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
    final chordLesson = Curriculum.findLesson(
        'piano_chords_major', MusicTheory.instrumentPiano);
    final generatedChordExs = ExerciseGenerator.generateLesson(
      'piano_chords_major',
      instrumentId: MusicTheory.instrumentPiano,
    );
    final firstChordEx = generatedChordExs.firstWhere(
      (e) => (e['type'] ?? '').toString().contains('chord'),
      orElse: () => generatedChordExs.first,
    );
    final chordExNoTeach = Map<String, dynamic>.from(firstChordEx)
      ..remove('teach_card');

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: UITheme.buildThemeData(),
          home: Scaffold(
            backgroundColor: UITheme.bgMain,
            body: LessonSessionScreen(
              key: const ValueKey('golden_piano_chord'),
              lesson: chordLesson.isNotEmpty
                  ? chordLesson
                  : const {'id': 'piano_chords', 'title': 'Major Chords', 'xp': 45, 'gems': 20},
              instrumentId: MusicTheory.instrumentPiano,
              exercisesOverride: [chordExNoTeach],
            ),
          ),
        ),
      ),
    );
    await _precacheMascots(tester);
    await tester.pump(const Duration(milliseconds: 200));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/03_lesson_piano_chord_1280.png'),
      );
    }

    // --- 4. Mobile 360x740 Vocal Siren Glide Lesson (real ExerciseGenerator output!) ---
    tester.view.physicalSize = const Size(360, 740);
    AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
    final sirenExs = ExerciseGenerator.generateLesson(
      'sing_sirens',
      instrumentId: MusicTheory.instrumentVoice,
      generatorId: 'sing_sirens',
    );
    final firstSiren = sirenExs.firstWhere(
      (e) => (e['type'] ?? '').toString() == 'mic_vocal_glide',
      orElse: () => {
        'type': 'mic_vocal_glide',
        'start_midi': 60,
        'peak_midi': 64,
        'end_midi': 60,
        'prompt': 'Gentle 3rd Siren: Hum smoothly from C4 up to E4 and glide back home!',
        'hint': 'Keep your throat relaxed like a cozy sigh.',
      },
    );
    final sirenNoTeach = Map<String, dynamic>.from(firstSiren)
      ..remove('teach_card');

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: UITheme.buildThemeData(),
          home: Scaffold(
            backgroundColor: UITheme.bgMain,
            body: LessonSessionScreen(
              key: const ValueKey('golden_vocal_siren'),
              lesson: const {
                'id': 'sing_sirens',
                'title': 'Vocal Sirens',
                'xp': 35,
                'gems': 15,
              },
              instrumentId: MusicTheory.instrumentVoice,
              exercisesOverride: [sirenNoTeach],
            ),
          ),
        ),
      ),
    );
    await _precacheMascots(tester);
    await tester.pump(const Duration(milliseconds: 120));
    MicPitchEngine.instance.injectSimulatedPitch(293.66, rms: 0.14);
    await tester.pump(const Duration(milliseconds: 120));
    if (captureGoldens) {
      await expectLater(
        find.byKey(boundaryKey),
        matchesGoldenFile('goldens/04_mobile_vocal_siren_360.png'),
      );
    }
    MicPitchEngine.instance.stopListening();
  });
}
