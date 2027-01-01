import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/composition_evaluator.dart';
import 'package:mulingo/screens/daily_pitch_screen.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/screens/practice_studio_screen.dart';
import 'package:mulingo/screens/theory_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/vocal_range_finder_dialog.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);

void _resetEnv({String instrument = MusicTheory.instrumentPiano}) {
  final app = AppState.instance;
  app.persistenceEnabled = false;
  app.todayOverride = '2027-01-01';
  app.data = {
    'version': AppState.saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };
  app.loadStateSync();
  app.setOnboardingCompleted(true);
  app.enableAllInstruments();
  app.setActiveInstrument(instrument);
  app.setCueStage(AppState.cueStageGuided);
  AudioEngine.testPrepareHook = null;
  AudioEngine.testSyncOffsetMsOverride = null;
  AudioEngine.testTrackCacheStrict = false;
  AudioEngine.instance.stopAll(notify: false);
  AudioEngine.instance.resetPreparedCacheForTest();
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
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: scaffold ? Scaffold(backgroundColor: UITheme.bgMain, body: child) : child,
    ),
  );
  await tester.pump(const Duration(milliseconds: 40));
}

Future<void> _tapKey(WidgetTester tester, String keyName) async {
  final f = find.byKey(Key(keyName));
  expect(f, findsOneWidget, reason: 'missing Key($keyName)');
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 20));
  await tester.tap(f);
  await tester.pump();
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    tmp = Directory.systemTemp.createTempSync('mulingo_precache_screens_test');
    SheetMusicScanner.storageDirOverride = tmp.path;
    CompositionEvaluator.storageDirOverride = tmp.path;
  });

  tearDownAll(() {
    SheetMusicScanner.storageDirOverride = null;
    CompositionEvaluator.storageDirOverride = null;
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(_resetEnv);

  tearDown(() async {
    AudioEngine.testPrepareHook = null;
    AudioEngine.testSyncOffsetMsOverride = null;
    AudioEngine.testTrackCacheStrict = false;
    AudioEngine.instance.stopAll(notify: false);
    AudioEngine.instance.resetPreparedCacheForTest();
    await MicPitchEngine.instance.stopListening();
  });

  // ===========================================================================
  // 1. LessonSessionScreen — Hear Piece, Auto-Demo & Key Anchor Pre-Caching
  // ===========================================================================
  group('LessonSessionScreen audio pre-caching', () {
    for (final entry in {'mobile 360x740': kMobile, 'tablet 1280x800': kTablet}.entries) {
      testWidgets('Hear Piece shows loading banner, cancels cleanly, plays premixed track & skips banner on replay (${entry.key})',
          (tester) async {
        final key = GlobalKey<LessonSessionScreenState>();
        await _pumpHost(
          tester,
          entry.value,
          LessonSessionScreen(
            key: key,
            lesson: const {'id': 'test_phrase', 'title': 'Phrase Cache Test', 'xp': 25, 'gems': 10},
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
          scaffold: false,
        );
        await tester.pumpAndSettle();

        // 1. Hold prepareTrack via testPrepareHook -> banner + cancel pill appear, no audio fires yet.
        AudioEngine.instance.resetPreparedCacheForTest();
        AudioEngine.instance.clearEventLog();
        final gate1 = Completer<void>();
        AudioEngine.testPrepareHook = () => gate1.future;

        await _tapKey(tester, 'listen_again_btn');
        expect(key.currentState!.isPreparingAudio, isTrue);
        expect(key.currentState!.isPreviewingFingering, isFalse);
        expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
        expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
        expect(AudioEngine.instance.eventLog, isEmpty);
        expect(tester.takeException(), isNull);

        // Cancel via banner Cancel pill -> completes gate without launching playback!
        await _tapKey(tester, 'audio_loading_cancel_btn');
        expect(key.currentState!.isPreparingAudio, isFalse);
        expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
        gate1.complete();
        await tester.pump(const Duration(milliseconds: 50));
        expect(key.currentState!.isPreviewingFingering, isFalse);
        expect(AudioEngine.instance.eventLog, isEmpty);

        // 2. Tap Hear Piece again and allow preparation to complete -> plays premixed track + animates fingerings.
        final gate2 = Completer<void>();
        AudioEngine.testPrepareHook = () => gate2.future;
        await _tapKey(tester, 'listen_again_btn');
        expect(key.currentState!.isPreparingAudio, isTrue);
        expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);

        gate2.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(key.currentState!.isPreparingAudio, isFalse);
        expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
        expect(key.currentState!.isPreviewingFingering, isTrue);
        final playedNotes = AudioEngine.instance.eventLog
            .where((e) => e['type'] == 'note' && e['premixed'] == true)
            .map((e) => e['midi'])
            .toList();
        expect(playedNotes, [60, 64, 67]);
        expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [60]);

        await tester.pump(const Duration(milliseconds: 520));
        expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [64]);
        await tester.pump(const Duration(milliseconds: 520));
        expect(tester.widget<PianoWidget>(find.byType(PianoWidget)).guideMidis, [67]);
        await tester.pump(const Duration(milliseconds: 700));
        expect(key.currentState!.isPreviewingFingering, isFalse);

        // 3. Cached replay skips banner even with a blocking hook installed!
        final neverResolves = Completer<void>();
        AudioEngine.testPrepareHook = () => neverResolves.future;
        AudioEngine.instance.clearEventLog();
        await _tapKey(tester, 'listen_again_btn');
        expect(key.currentState!.isPreparingAudio, isFalse);
        expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
        expect(key.currentState!.isPreviewingFingering, isTrue);
        expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), hasLength(3));

        await tester.pump(const Duration(milliseconds: 1800));
        expect(key.currentState!.isPreviewingFingering, isFalse);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });
    }

    testWidgets('Auto-demo and Key Anchor show loading banner & cancel cleanly on 360x740 Voice lesson',
        (tester) async {
      _resetEnv(instrument: MusicTheory.instrumentVoice);
      final autoGate = Completer<void>();
      AudioEngine.testPrepareHook = () => autoGate.future;

      final key = GlobalKey<LessonSessionScreenState>();
      await _pumpHost(
        tester,
        kMobile,
        LessonSessionScreen(
          key: key,
          lesson: const {'id': 'voice_pitch_test', 'title': 'Pitch Test', 'xp': 25, 'gems': 10},
          instrumentId: MusicTheory.instrumentVoice,
          exercisesOverride: const [
            {
              'type': 'mic_pitch_match',
              'instrument_id': 'voice',
              'prompt': 'Sing Middle C!',
              'target_midi': 60,
              'timbre': 'voice',
            }
          ],
        ),
        scaffold: false,
      );

      // Advance past the 220ms auto-demo timer -> loading banner appears visibly in stage!
      await tester.pump(const Duration(milliseconds: 260));
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Cancel auto-demo loading cleanly.
      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      autoGate.complete();
      await tester.pump(const Duration(milliseconds: 40));
      expect(AudioEngine.instance.eventLog, isEmpty);

      // Tap Key Anchor -> shows banner while caching piano anchor, then plays Do-Mi-Sol-Do.
      final anchorGate = Completer<void>();
      AudioEngine.testPrepareHook = () => anchorGate.future;
      await _tapKey(tester, 'key_anchor_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.textContaining('Caching Key Anchor'), findsOneWidget);

      anchorGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      final anchorNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .map((e) => e['midi'])
          .toList();
      expect(anchorNotes, [60, 64, 67, 72]);

      await _unmount(tester);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  // ===========================================================================
  // 2. LessonTeachCard — playExample() Pre-Caching & 360x740 Layout Invariant
  // ===========================================================================
  group('LessonTeachCard audio pre-caching', () {
    testWidgets('playExample caches full track, cancels cleanly, skips banner on replay & keeps 360x740 fit',
        (tester) async {
      var continued = 0;
      final key = GlobalKey<LessonTeachCardState>();
      await _pumpHost(
        tester,
        kMobile,
        SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: LessonTeachCard(
            key: key,
            teachCard: const {
              'title': 'Meet C – D – E – F – G',
              'body': 'Watch notes climb line to space!',
              'concept': 'Staff Notes',
              'midis': [60, 62, 64, 65, 67],
              'timbre': 'piano',
            },
            instrumentId: MusicTheory.instrumentPiano,
            onContinue: () => continued++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Idle 360x740 invariant: GOT IT fits above 740px with zero idle tickers.
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      expect(
        tester.getRect(find.byKey(const Key('teach_continue_btn'))).bottom,
        lessThanOrEqualTo(kMobile.height),
      );

      // 1. Uncached Hear Example -> shows compact banner + Cancel pill; cancel prevents playback.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final gate1 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate1.future;

      await _tapKey(tester, 'teach_hear_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      gate1.complete();
      await tester.pump(const Duration(milliseconds: 40));
      expect(AudioEngine.instance.eventLog, isEmpty);

      // 2. Complete caching -> plays full premixed example track.
      final gate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate2.future;
      await _tapKey(tester, 'teach_hear_btn');
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      gate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      final notes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .map((e) => e['midi'])
          .toList();
      expect(notes, [60, 62, 64, 65, 67]);
      expect(AudioEngine.instance.isTrackPlaying, isTrue);

      // 3. Cached replay skips banner cleanly!
      final blocking = Completer<void>();
      AudioEngine.testPrepareHook = () => blocking.future;
      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'teach_hear_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), hasLength(5));

      // 4. Tapping Continue stops active track cleanly.
      await _tapKey(tester, 'teach_continue_btn');
      expect(continued, 1);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  // ===========================================================================
  // 3. TheoryScreen — Melody Composer & World Scales Pre-Caching
  // ===========================================================================
  group('TheoryScreen Composer & World Scales audio pre-caching', () {
    testWidgets('Composer PLAY MELODY & Harmonize pre-cache with banner, cancel & latency-synced playhead',
        (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await _pumpHost(tester, kMobile, TheoryScreen(key: key));
      await tester.pumpAndSettle();

      await _tapKey(tester, 'composer_starter_btn');
      await tester.pump();

      // 1. Uncached PLAY MELODY shows banner & cancels cleanly.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final gate1 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate1.future;

      await _tapKey(tester, 'composer_play_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(key.currentState!.isPlaying, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      gate1.complete();
      await tester.pump(const Duration(milliseconds: 40));
      expect(key.currentState!.isPlaying, isFalse);
      expect(AudioEngine.instance.eventLog, isEmpty);

      // 2. Complete caching with 200ms outputLatencySec -> playhead waits latency then sweeps cleanly!
      AudioEngine.testSyncOffsetMsOverride = 200;
      final gate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate2.future;
      await _tapKey(tester, 'composer_play_btn');
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);

      gate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(key.currentState!.isPlaying, isTrue);
      expect(key.currentState!.playStep, -1, reason: 'visual playhead waits 200ms outputLatencySec');
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), isNotEmpty);

      await tester.pump(const Duration(milliseconds: 250));
      expect(key.currentState!.playStep, greaterThanOrEqualTo(0));

      key.currentState!.stopPlayback();
      await tester.pump();
      expect(key.currentState!.isPlaying, isFalse);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);

      // 3. Cached replay skips banner immediately!
      AudioEngine.testSyncOffsetMsOverride = 0;
      final blocking = Completer<void>();
      AudioEngine.testPrepareHook = () => blocking.future;
      await _tapKey(tester, 'composer_play_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(key.currentState!.isPlaying, isTrue);
      expect(key.currentState!.playStep, 0);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      key.currentState!.stopPlayback();
      await tester.pump();

      // 4. Harmonize pre-caches auto-harmony chords with banner.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final harmGate = Completer<void>();
      AudioEngine.testPrepareHook = () => harmGate.future;
      await _tapKey(tester, 'composer_harmonize_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      harmGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), isNotEmpty);

      await _unmount(tester);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('World Scales Play Scale & Play Phrase pre-cache cold cultural timbres with cancel & cached replay',
        (tester) async {
      final key = GlobalKey<TheoryScreenState>();
      await _pumpHost(
        tester,
        kMobile,
        TheoryScreen(key: key, initialSubtab: TheoryScreen.subtabWorld),
      );
      await tester.pumpAndSettle();

      // 1. Default Chinese Gong (dizi) -> Play Scale shows banner, cancels cleanly, then caches & plays.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final gate1 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate1.future;

      await _tapKey(tester, 'world_play_scale_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      gate1.complete();
      await tester.pump(const Duration(milliseconds: 30));
      expect(AudioEngine.instance.eventLog, isEmpty);

      final gate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate2.future;
      await _tapKey(tester, 'world_play_scale_btn');
      gate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      final diziNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .toList();
      expect(diziNotes, isNotEmpty);
      expect(diziNotes.every((e) => e['timbre'] == 'dizi'), isTrue);

      // Cached replay skips banner.
      final blocking = Completer<void>();
      AudioEngine.testPrepareHook = () => blocking.future;
      await _tapKey(tester, 'world_play_scale_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);

      // 2. Switch to Celtic Dorian (flute) -> Play Phrase pre-caches flute timbre cleanly.
      key.currentState!.selectWorldScale('celtic_dorian');
      await tester.pump();
      AudioEngine.instance.clearEventLog();
      final fluteGate = Completer<void>();
      AudioEngine.testPrepareHook = () => fluteGate.future;
      await _tapKey(tester, 'world_play_phrase_btn');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      fluteGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      final fluteNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .toList();
      expect(fluteNotes, isNotEmpty);
      expect(fluteNotes.every((e) => e['timbre'] == 'flute'), isTrue);

      await _unmount(tester);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  // ===========================================================================
  // 4. DailyPitchScreen — Ear Lab Sequencing Fix & Warm-Up Pre-Caching
  // ===========================================================================
  group('DailyPitchScreen audio pre-caching & Ear Lab sequencing', () {
    testWidgets('Interval & Chord Ear Lab sequence melody/arpeggio BEFORE harmonic chord (no delay: 0 overlap!) and pre-cache',
        (tester) async {
      await _pumpHost(tester, kTablet, const DailyPitchScreen());
      await tester.pumpAndSettle();

      // 1. Interval Ear Lab (Perfect 5th = +7 semitones): melodic first, harmonic chord strictly AFTER!
      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'daily_interval_7');
      final ivNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .toList();
      expect(ivNotes, hasLength(4), reason: '2 melodic notes followed by 2 simultaneous harmonic chord notes');
      expect(ivNotes[0]['midi'], 60);
      expect(ivNotes[1]['midi'], 67);
      expect((ivNotes[0]['delay'] as num).toDouble(), closeTo(0.0, 1e-4));
      expect((ivNotes[1]['delay'] as num).toDouble(), greaterThan(0.4));
      final melEnd = (ivNotes[1]['delay'] as num).toDouble() + (ivNotes[1]['duration'] as num).toDouble();
      final chordDelay0 = (ivNotes[2]['delay'] as num).toDouble();
      final chordDelay1 = (ivNotes[3]['delay'] as num).toDouble();
      expect(chordDelay0, greaterThan(melEnd),
          reason: 'Harmonic interval chord must start AFTER melodic notes finish (no delay: 0 overlap!)');
      expect(chordDelay1, closeTo(chordDelay0, 1e-4), reason: 'Both harmonic interval notes sound together');

      // 2. Chord Quality Lab (Minor triad = [60, 63, 67]): arpeggio first, harmonic chord strictly AFTER!
      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'daily_chord_minor');
      final chNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .toList();
      expect(chNotes, hasLength(6), reason: '3 arpeggio notes followed by 3 simultaneous harmonic chord notes');
      final arpDelays = [for (var i = 0; i < 3; i++) (chNotes[i]['delay'] as num).toDouble()];
      expect(arpDelays[0], closeTo(0.0, 1e-4));
      expect(arpDelays[1], greaterThan(arpDelays[0]));
      expect(arpDelays[2], greaterThan(arpDelays[1]));
      final arpEnd = arpDelays[2] + (chNotes[2]['duration'] as num).toDouble();
      final blockDelays = [for (var i = 3; i < 6; i++) (chNotes[i]['delay'] as num).toDouble()];
      expect(blockDelays[0], greaterThan(arpEnd),
          reason: 'Harmonic chord block must start AFTER arpeggio finishes (no delay: 0 overlap!)');
      expect(blockDelays[1], closeTo(blockDelays[0], 1e-4));
      expect(blockDelays[2], closeTo(blockDelays[0], 1e-4));

      // 3. Uncached Ear Lab shows banner + supports Cancel cleanly.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final labGate = Completer<void>();
      AudioEngine.testPrepareHook = () => labGate.future;
      await _tapKey(tester, 'daily_interval_4');
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));
      expect(state.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(state.isPreparingAudio, isFalse);
      labGate.complete();
      await tester.pump(const Duration(milliseconds: 30));
      expect(AudioEngine.instance.eventLog, isEmpty);

      await _unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Siren & Guided Warm-Up start mic during prep, show banner, cancel cleanly & zero 360x740 overflow',
        (tester) async {
      _resetEnv(instrument: MusicTheory.instrumentVoice);
      await _pumpHost(tester, kMobile, const DailyPitchScreen());
      await tester.pumpAndSettle();
      final state = tester.state<DailyPitchScreenState>(find.byType(DailyPitchScreen));

      // 1. 60s Siren Warm-Up starts mic during prep and cancels mic + audio cleanly on Cancel.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final sirenGate = Completer<void>();
      AudioEngine.testPrepareHook = () => sirenGate.future;

      await _tapKey(tester, 'daily_siren_warmup');
      expect(state.isPreparingAudio, isTrue);
      expect(state.micMode, isEmpty);
      expect(MicPitchEngine.instance.isListening, isTrue,
          reason: 'Mic should warm up during audio prep so OS audio routing settles before beat 0');
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(state.isPreparingAudio, isFalse);
      expect(MicPitchEngine.instance.isListening, isFalse);
      sirenGate.complete();
      await tester.pump(const Duration(milliseconds: 40));
      expect(state.micMode, isEmpty);

      // 2. 3-Step Guided Warm-Up caches track and launches stage 1 once ready.
      final warmupGate = Completer<void>();
      AudioEngine.testPrepareHook = () => warmupGate.future;
      await _tapKey(tester, 'daily_guided_warmup');
      expect(state.isPreparingAudio, isTrue);
      expect(MicPitchEngine.instance.isListening, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);

      warmupGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(state.isPreparingAudio, isFalse);
      expect(state.isGuidedWarmupActive, isTrue);
      expect(state.warmupStage, 1);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), isNotEmpty);

      state.stopMicTest();
      await tester.pumpAndSettle();
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(MicPitchEngine.instance.isListening, isFalse);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  // ===========================================================================
  // 5. PracticeStudioScreen & VocalRangeFinderDialog Pre-Caching
  // ===========================================================================
  group('PracticeStudioScreen & VocalRangeFinderDialog audio pre-caching', () {
    testWidgets('PracticeStudioScreen pre-caches chords, voice siren & drone cleanly with zero 360x740 overflow',
        (tester) async {
      final key = GlobalKey<PracticeStudioScreenState>();
      await _pumpHost(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: PracticeStudioScreen(key: key, initialInstrument: MusicTheory.instrumentPiano),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Piano chord pre-caching + cancel + complete + cached replay.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final chordGate = Completer<void>();
      AudioEngine.testPrepareHook = () => chordGate.future;

      await _tapKey(tester, 'studio_piano_chord_C');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(key.currentState!.isPreparingAudio, isFalse);
      chordGate.complete();
      await tester.pump(const Duration(milliseconds: 30));
      expect(AudioEngine.instance.eventLog, isEmpty);

      final chordGate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => chordGate2.future;
      await _tapKey(tester, 'studio_piano_chord_C');
      chordGate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), hasLength(3));

      // 2. Switch to Voice -> Siren Glide pre-caches cleanly with zero 360x740 overflow.
      key.currentState!.selectStudioTab(MusicTheory.instrumentVoice);
      await tester.pumpAndSettle();
      expect(AudioEngine.instance.isTrackPlaying, isFalse);

      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final sirenGate = Completer<void>();
      AudioEngine.testPrepareHook = () => sirenGate.future;
      await _tapKey(tester, 'studio_voice_siren');
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(tester.takeException(), isNull);
      sirenGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), hasLength(3));

      // 3. Tonic Drone pre-warms cleanly via loading banner when uncached, and stops cleanly.
      AudioEngine.instance.resetPreparedCacheForTest();
      final droneGate = Completer<void>();
      AudioEngine.testPrepareHook = () => droneGate.future;
      key.currentState!.setStudioDrone(55);
      await tester.pump();
      expect(key.currentState!.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(AudioEngine.instance.isDroneActive, isFalse);

      droneGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key.currentState!.isPreparingAudio, isFalse);
      expect(AudioEngine.instance.isDroneActive, isTrue);
      expect(AudioEngine.instance.droneMidi, 55);

      key.currentState!.stopAllMics();
      await tester.pumpAndSettle();
      expect(AudioEngine.instance.isDroneActive, isFalse);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });

    testWidgets('VocalRangeFinderDialog Play My Range pre-caches cleanly with cancel, replay & zero 360x740 overflow',
        (tester) async {
      _resetEnv(instrument: MusicTheory.instrumentVoice);
      await _pumpHost(
        tester,
        kMobile,
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const Key('open_range_finder_precache_btn'),
              onPressed: () => VocalRangeFinderDialog.show(
                context,
                initialQuietMode: true,
                initialLowMidi: 48,
                initialHomeMidi: 55,
                initialHighMidi: 67,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );

      await _tapKey(tester, 'open_range_finder_precache_btn');
      await tester.pumpAndSettle();

      // Advance Quiet Room steps 1 -> 2 -> 3 -> 4.
      await _tapKey(tester, 'range_finder_next_btn');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'range_finder_confirm_low_btn');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'range_finder_confirm_high_btn');
      await tester.pumpAndSettle();

      final state = tester.state<VocalRangeFinderDialogState>(find.byType(VocalRangeFinderDialog));
      expect(state.currentStep, 4);

      // 1. Uncached Play My Range shows banner + Cancel pill, zero 360x740 overflow.
      AudioEngine.instance.resetPreparedCacheForTest();
      AudioEngine.instance.clearEventLog();
      final gate1 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate1.future;

      await _tapKey(tester, 'range_finder_play_btn');
      expect(state.isPreparingAudio, isTrue);
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);
      expect(AudioEngine.instance.eventLog, isEmpty);
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'audio_loading_cancel_btn');
      expect(state.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      gate1.complete();
      await tester.pump(const Duration(milliseconds: 30));
      expect(AudioEngine.instance.eventLog, isEmpty);

      // 2. Complete caching -> plays premixed [low, home, high, home] voice notes.
      final gate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate2.future;
      await _tapKey(tester, 'range_finder_play_btn');
      expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
      gate2.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(state.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      final previewNotes = AudioEngine.instance.eventLog
          .where((e) => e['type'] == 'note' && e['premixed'] == true)
          .map((e) => e['midi'])
          .toList();
      expect(previewNotes, hasLength(4));
      expect(AudioEngine.instance.isTrackPlaying, isTrue);

      // 3. Cached replay skips banner immediately!
      final blocking = Completer<void>();
      AudioEngine.testPrepareHook = () => blocking.future;
      AudioEngine.instance.clearEventLog();
      await _tapKey(tester, 'range_finder_play_btn');
      expect(state.isPreparingAudio, isFalse);
      expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
      expect(AudioEngine.instance.eventLog.where((e) => e['premixed'] == true), hasLength(4));

      // 4. Close stops active track cleanly & settles with zero idle tickers!
      await _tapKey(tester, 'range_finder_close_btn');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vocal_range_finder_dialog')), findsNothing);
      expect(AudioEngine.instance.isTrackPlaying, isFalse);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });
}
