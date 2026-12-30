import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/core/web_bridge.dart';
import 'package:mulingo/data/composition_evaluator.dart';
import 'package:mulingo/instruments/instrument_registry.dart';
import 'package:mulingo/screens/duet_screen.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/screens/songbook_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/cloud_sync.dart';
import 'package:mulingo/services/gemini_omr_client.dart';
import 'package:mulingo/services/local_secrets.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/services/youtube_importer.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/sheet_music_import_dialog.dart';
import 'package:mulingo/widgets/trumpet_valve_widget.dart';
import 'package:mulingo/widgets/wind_fingering_widget.dart';

void main() {
  setUpAll(() {
    InstrumentRegistry.initialize();
    AudioEngine.testMode = true;
    MicPitchEngine.testMode = true;
  });

  tearDown(() {
    WebBridge.memoryStoreForTesting = null;
    WebBridge.webSignInOverrideForTesting = null;
    WebBridge.webRedirectOverrideForTesting = null;
    LocalSecrets.clearUserGeminiApiKey();
    LocalSecrets.clearCache();
    AppState.instance.persistenceEnabled = false;
    AppState.instance.saveFilePathOverride = null;
    AudioEngine.testSyncOffsetMsOverride = null;
  });

  group('Web Hybrid Storage (localStorage + Firebase Web Auth)', () {
    test('AppState persists & reloads profiles via browser KV storage and merges with cloud', () async {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;

      final app = AppState.instance;
      app.persistenceEnabled = true;
      app.saveFilePathOverride = null;
      app.data = {'version': 2, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
      await app.initialize();

      app.setProfileName('Web Musician');
      app.recordSessionComplete(
        sessionId: 'basics_notes',
        isDailyPitch: false,
        accuracy: 1.0,
        xpEarned: 45,
        gemsEarned: 15,
        instrumentUsed: MusicTheory.instrumentPiano,
      );
      expect(kv[AppState.webSaveStorageKey], isNotNull);
      expect(kv[AppState.webSaveStorageKey], contains('Web Musician'));

      // Simulate browser reload into fresh memory state
      app.data = {'version': 2, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
      app.loadStateSync();
      expect(app.getActiveProfile()['name'], 'Web Musician');
      expect(app.getActiveProfile()['xp'], greaterThanOrEqualTo(45));

      // Conflict-free merge with remote cloud save preserves both devices' progress
      final remote = jsonDecode(kv[AppState.webSaveStorageKey]!) as Map<String, dynamic>;
      ((remote['profiles'] as List).first as Map<String, dynamic>)['xp'] = 120;
      final merged = CloudSync.mergeSaveData(app.data, remote);
      expect(((merged['profiles'] as List).first as Map)['xp'], 120);
    });

    test('Imported songs, compositions, and custom karaoke charts persist in browser KV storage', () {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;
      SheetMusicScanner.storageDirOverride = null;
      CompositionEvaluator.storageDirOverride = null;
      YouTubeImporter.storageDirOverride = null;

      final song = SheetMusicScanner.buildImportedSong('Web Waltz', [
        {'midi': 60, 'beats': 1.0},
        {'midi': 64, 'beats': 1.0},
        {'midi': 67, 'beats': 2.0},
      ]);
      expect(SheetMusicScanner.writeImportedSongs([song]), isTrue);
      expect(SheetMusicScanner.loadImportedSongs().single['title'], 'Web Waltz');

      CompositionEvaluator.saveComposition('Sunny Day', 'happy', [60, 64, 67, 72], 'piano', 100);
      expect(CompositionEvaluator.listCompositions().single['title'], 'Sunny Day');

      expect(
        YouTubeImporter.saveCustomSong({
          'id': 'web_kar_1',
          'title': 'Web Karaoke',
          'events': [
            {'start': 0.5, 'duration': 1.0, 'midi': 64, 'lyric': 'La'},
          ],
        }),
        isTrue,
      );
      expect(YouTubeImporter.listSavedSongs().single['title'], 'Web Karaoke');
    });

    test('CloudSync caches Web auth session and completes popup/redirect sign-in via WebBridge', () async {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;
      final cs = CloudSync.instance;
      cs.config = {
        'platform': 'web',
        'api_key': 'AIzaFakeWebKey',
        'project_id': 'mulingo-web-test',
        'auth_domain': 'mulingo-web-test.firebaseapp.com',
      };
      cs.isConfigured = true;
      cs.isSignedIn = false;

      WebBridge.webSignInOverrideForTesting = ({
        required String apiKey,
        required String projectId,
        required String authDomain,
      }) async =>
          {
            'idToken': 'fake_id_token',
            'refreshToken': 'fake_refresh_token',
            'localId': 'uid_web_42',
            'email': 'singer@example.com',
            'displayName': 'Koriko Singer',
            'expiresIn': '3600',
          };

      await cs.startGoogleSignIn();
      expect(cs.isSignedIn, isTrue);
      expect(cs.userUid, 'uid_web_42');
      expect(cs.userEmail, 'singer@example.com');
      expect(kv[CloudSync.webAuthStorageKey], contains('fake_refresh_token'));

      await cs.signOut();
      expect(cs.isSignedIn, isFalse);
      expect(kv.containsKey(CloudSync.webAuthStorageKey), isFalse);
    });
  });

  group('User-Entered Gemini API Key (LocalStorage + UI)', () {
    test('LocalSecrets saves, masks, reads and clears user Gemini key via KV storage', () {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;
      LocalSecrets.clearCache();

      expect(LocalSecrets.hasUserGeminiApiKey(), isFalse);
      expect(LocalSecrets.setUserGeminiApiKey('AIzaSyTestUserKey1234567890'), isTrue);
      expect(LocalSecrets.hasUserGeminiApiKey(), isTrue);
      expect(LocalSecrets.getGeminiApiKey(), 'AIzaSyTestUserKey1234567890');
      expect(LocalSecrets.getMaskedGeminiApiKey(), 'AIza••••7890');
      expect(GeminiOmrClient.isAvailable(), isTrue);

      expect(LocalSecrets.clearUserGeminiApiKey(), isTrue);
      expect(LocalSecrets.hasUserGeminiApiKey(), isFalse);
      expect(kv.containsKey(LocalSecrets.webGeminiKeyStorageKey), isFalse);
    });

    testWidgets('ProfileScreen & SheetMusicImportDialog let users save & clear their own Gemini key',
        (tester) async {
      final kv = <String, String>{};
      WebBridge.memoryStoreForTesting = kv;
      LocalSecrets.clearCache();

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(theme: UITheme.buildThemeData(), home: const ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('gemini_key_input')));
      await tester.enterText(find.byKey(const Key('gemini_key_input')), 'AIzaSyMyPersonalKey9988');
      await tester.ensureVisible(find.byKey(const Key('gemini_key_save_btn')));
      await tester.tap(find.byKey(const Key('gemini_key_save_btn')));
      await tester.pumpAndSettle();

      expect(LocalSecrets.getUserGeminiApiKey(), 'AIzaSyMyPersonalKey9988');
      expect(find.textContaining('AIza••••9988'), findsWidgets);
      expect(find.text('AI Scan Ready'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('gemini_key_clear_btn')));
      await tester.tap(find.byKey(const Key('gemini_key_clear_btn')));
      await tester.pumpAndSettle();
      expect(LocalSecrets.hasUserGeminiApiKey(), isFalse);

      // Now open SheetMusicImportDialog and unlock AI Scan inline via Enter My Gemini Key
      final dlgKey = GlobalKey<SheetMusicImportDialogState>();
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: Scaffold(body: SheetMusicImportDialog(key: dlgKey)),
      ));
      await tester.pumpAndSettle();
      if (!dlgKey.currentState!.geminiAvailable) {
        await tester.tap(find.byKey(const Key('import_gemini_key_toggle')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('import_gemini_key_input')), 'AIzaSyDialogKey4455');
        await tester.tap(find.byKey(const Key('import_gemini_key_save')));
        await tester.pumpAndSettle();
        expect(dlgKey.currentState!.geminiAvailable, isTrue);
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('Hear Piece highlights instrument fingering note-by-note', () {
    testWidgets('Songbook Hear Piece advances Piano keys & Flute fingerings even in Bridge mode',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AudioEngine.testSyncOffsetMsOverride = 0;

      // 1. Piano in Bridge mode (guides normally hidden) -> Hear Piece illuminates keys note-by-note!
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      AppState.instance.setCueStage(AppState.cueStageBridge);
      addTearDown(() => AppState.instance.setCueStage(AppState.cueStageGuided));

      await tester.pumpWidget(MaterialApp(theme: UITheme.buildThemeData(), home: const SongbookScreen()));
      await tester.pumpAndSettle();
      final sb = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      expect(tester.widget<PianoWidget>(find.byKey(const Key('songbook_piano'))).guideMidis, isEmpty);

      sb.toggleDemo();
      await tester.pump();
      final seenGuides = <int>{};
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        final piano = tester.widget<PianoWidget>(find.byKey(const Key('songbook_piano')));
        seenGuides.addAll(piano.guideMidis);
      }
      expect(seenGuides.length, greaterThanOrEqualTo(2),
          reason: 'Piano Hear Piece must illuminate multiple distinct notes as the song plays');
      sb.stopSong();
      await tester.pumpAndSettle();

      // 2. Flute -> WindFingeringWidget updates targetMidi & shows fingering during Hear Piece!
      AppState.instance.setActiveInstrument(MusicTheory.instrumentFlute);
      await tester.pumpWidget(MaterialApp(theme: UITheme.buildThemeData(), home: const SongbookScreen()));
      await tester.pumpAndSettle();
      final sbFlute = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      sbFlute.toggleDemo();
      await tester.pump();
      final seenFlute = <int>{};
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        final wf = tester.widget<WindFingeringWidget>(find.byKey(const Key('songbook_wind')));
        expect(wf.showFingering, isTrue);
        seenFlute.add(wf.targetMidi);
      }
      expect(seenFlute.length, greaterThanOrEqualTo(2),
          reason: 'Flute Hear Piece must animate fingering diagram across notes');
      sbFlute.stopSong();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Duet Hear Piece advances P1 & P2 instrument fingerings in sync', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AudioEngine.testSyncOffsetMsOverride = 0;

      final dKey = GlobalKey<DuetScreenState>();
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: Scaffold(body: DuetScreen(key: dKey)),
      ));
      await tester.pumpAndSettle();
      dKey.currentState!.setPlayerInstrument(1, MusicTheory.instrumentPiano);
      dKey.currentState!.setPlayerInstrument(2, MusicTheory.instrumentTrumpet);
      await tester.pumpAndSettle();

      dKey.currentState!.startPreview();
      await tester.pump();
      final seenP1 = <int>{};
      final seenP2 = <int>{};
      for (var i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        final p1 = tester.widget<PianoWidget>(find.byType(PianoWidget).first);
        final p2 = tester.widget<TrumpetValveWidget>(find.byKey(const Key('duet_p2_trumpet')));
        seenP1.addAll(p1.guideMidis);
        seenP2.add(p2.targetMidi);
      }
      expect(seenP1.length, greaterThanOrEqualTo(2), reason: 'Duet P1 Piano keys advance during Hear Piece');
      expect(seenP2.length, greaterThanOrEqualTo(2), reason: 'Duet P2 Trumpet valves advance during Hear Piece');
      dKey.currentState!.stopDuet();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('LessonSessionScreen Hear Piece highlights Piano phrase & Flute scale fingerings',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AudioEngine.testSyncOffsetMsOverride = 0;

      final key = GlobalKey<LessonSessionScreenState>();
      await tester.pumpWidget(MaterialApp(
        theme: UITheme.buildThemeData(),
        home: LessonSessionScreen(
          key: key,
          lesson: const {'id': 'test_phrase', 'title': 'Phrase Test', 'xp': 25, 'gems': 10},
          instrumentId: MusicTheory.instrumentPiano,
          exercisesOverride: const [
            {
              'type': 'staff_play_phrase',
              'instrument_id': 'piano',
              'prompt': 'Play this short phrase!',
              'notes': [60, 64, 67],
              'durations': [1.0, 1.0, 1.0],
              'force_black_ink': true,
              'timbre': 'piano',
            }
          ],
        ),
      ));
      await tester.pumpAndSettle();

      // Normally staff_play_phrase shows no Piano key hints before tapping Hear Piece
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, isEmpty);

      await tester.tap(find.byKey(const Key('listen_again_btn')));
      await tester.pump();
      expect(key.currentState!.isPreviewingFingering, isTrue);
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [60]);

      await tester.pump(const Duration(milliseconds: 520));
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [64]);

      await tester.pump(const Duration(milliseconds: 520));
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [67]);

      // Finishes cleanly and restores normal no-spoiler state
      await tester.pump(const Duration(milliseconds: 700));
      expect(key.currentState!.isPreviewingFingering, isFalse);
      expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
