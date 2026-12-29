import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/main.dart';
import 'package:mulingo/services/cloud_sync.dart';
import 'package:mulingo/services/local_secrets.dart';
import 'package:mulingo/state/app_state.dart';

void main() {
  test('MusicTheory 3-tier notation policy and pitch math', () {
    expect(MusicTheory.getNotationMode(MusicTheory.instrumentPiano),
        MusicTheory.notationStaffOnly);
    expect(MusicTheory.getNotationMode(MusicTheory.instrumentViolin),
        MusicTheory.notationStaffAndThinPitch);
    expect(MusicTheory.getNotationMode(MusicTheory.instrumentCello),
        MusicTheory.notationStaffAndThinPitch);
    expect(MusicTheory.getNotationMode(MusicTheory.instrumentVoice),
        MusicTheory.notationPitchBarOnly);

    expect(MusicTheory.midiToFreq(69), closeTo(440.0, 0.01));
    expect(MusicTheory.midiToFullName(60), 'C4');
    expect(MusicTheory.midiToSolfege(67), 'Sol');
    expect(MusicTheory.karaokeSongs.length, 8);
    expect(MusicTheory.worldScales.length, 9);
  });

  test('LocalSecrets dotenv parsing and Gemini model auto-upgrade', () {
    expect(LocalSecrets.normalizeGeminiModel('gemini-2.0-flash'),
        'gemini-3.5-flash-lite');
    expect(LocalSecrets.normalizeGeminiModel('gemini-2.5-pro'),
        'gemini-3.8-flash');
    final parsed = LocalSecrets.mergeDotenvText(
      {},
      'FIREBASE_API_KEY=shared_k\nFIREBASE_PROJECT_ID=mulingo-proj\nFIREBASE_ANDROID_API_KEY=and_k\n',
    );
    final androidFb = LocalSecrets.resolveFirebaseForPlatform(
      parsed,
      platformOverride: 'android',
    );
    expect(androidFb['api_key'], 'and_k');
    expect(androidFb['project_id'], 'mulingo-proj');
  });

  test('AppState v2 per-instrument isolation, SM-2 SRS & CloudSync merge', () {
    final state = AppState()
      ..persistenceEnabled = false
      ..todayOverride = '2026-12-29';
    state.loadStateSync();

    state.recordSessionComplete(
      sessionId: 'piano_basics_notes',
      isDailyPitch: false,
      accuracy: 0.96,
      xpEarned: 35,
      gemsEarned: 15,
      instrumentUsed: MusicTheory.instrumentPiano,
    );
    expect(
      state.getLessonStars('piano_basics_notes',
          instrumentId: MusicTheory.instrumentPiano),
      3,
    );
    expect(
      state.getLessonStars('piano_basics_notes',
          instrumentId: MusicTheory.instrumentVoice),
      0,
    );

    state.recordSkillAttempt('chord_C', 'chord', 'C Major', false,
        instrumentId: MusicTheory.instrumentPiano, nowUnix: 100000);
    final due = state.getDueReviewSkills(
      instrumentId: MusicTheory.instrumentPiano,
      nowUnix: 100000,
    );
    expect(due.any((e) => e['concept_id'] == 'chord_C'), isTrue);

    final doc = CloudSync.buildFirestoreDocument(state.data);
    final restored = CloudSync.parseFirestoreDocument(doc);
    expect(restored['version'], AppState.saveVersion);
  });

  testWidgets('MulingoApp renders MainShell without overflow', (tester) async {
    await MulingoBootstrap.initialize(testMode: true);
    AppState.instance.setOnboardingCompleted(true);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MulingoApp(suppressAutoOnboarding: true));
    await tester.pumpAndSettle();
    expect(find.text('MULINGO'), findsOneWidget);
    expect(find.text('Learn'), findsOneWidget);
    expect(find.text('Songs'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
  });
}
