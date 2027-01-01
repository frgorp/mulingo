import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/canvas_text.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/screens/duet_screen.dart';
import 'package:mulingo/screens/karaoke_screen.dart';
import 'package:mulingo/screens/main_shell.dart';
import 'package:mulingo/screens/navigation_callbacks.dart';
import 'package:mulingo/screens/pop_stage_screen.dart';
import 'package:mulingo/screens/songbook_screen.dart';
import 'package:mulingo/screens/songs_hub_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/services/youtube_importer.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/bowed_string_widget.dart';
import 'package:mulingo/widgets/duet_timeline_widget.dart';
import 'package:mulingo/widgets/guitar_fretboard_widget.dart';
import 'package:mulingo/widgets/mascot_widget.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/pop_band_stage_widget.dart';
import 'package:mulingo/widgets/sheet_page_widget.dart';
import 'package:mulingo/widgets/song_play_along_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/ukulele_fretboard_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);

Future<void> pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: UITheme.bgMain,
        body: Padding(padding: const EdgeInsets.all(8), child: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> settleShort(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void setInstrument(String id, {int cueStage = AppState.cueStageGuided}) {
  final app = AppState.instance;
  app.setActiveInstrument(id);
  app.setCueStage(cueStage);
  app.setPracticeInputMode(AppState.practiceModeTouch);
}

bool _fontsLoaded = false;

Future<void> _loadBundledFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final quicksand = FontLoader('Quicksand')
    ..addFont(File('assets/fonts/Quicksand-Medium.ttf').readAsBytes().then((b) => ByteData.sublistView(b)))
    ..addFont(File('assets/fonts/Quicksand-Bold.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
  await quicksand.load();
  final lato = FontLoader('Lato')
    ..addFont(File('assets/fonts/Lato-Regular.ttf').readAsBytes().then((b) => ByteData.sublistView(b)))
    ..addFont(File('assets/fonts/Lato-Bold.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
  await lato.load();
}

void main() {
  late Directory tmpDir;

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    await _loadBundledFonts();
    tmpDir = Directory.systemTemp.createTempSync('songs_hub_test_');
    YouTubeImporter.storageDirOverride = tmpDir.path;
    SheetMusicScanner.storageDirOverride = tmpDir.path;
  });

  tearDownAll(() {
    YouTubeImporter.storageDirOverride = null;
    SheetMusicScanner.storageDirOverride = null;
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(() => setInstrument(MusicTheory.instrumentPiano));

  group('SongsHubScreen', () {
    testWidgets('tablet 1280x800: 4-tab tray switches Songbook / Pop Band / Karaoke / Duet with zero overflow',
        (tester) async {
      final key = GlobalKey<SongsHubScreenState>();
      await pumpAt(tester, kTablet, SongsHubScreen(key: key));
      final hub = key.currentState!;
      for (final label in ['Songbook', 'Pop Band', 'Karaoke', 'Duet (2P)']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byType(SongbookScreen), findsOneWidget);
      expect(find.byType(PopStageScreen), findsNothing, reason: 'inactive tabs are offstage');

      final sw = Stopwatch()..start();
      await tester.tap(find.byKey(const Key('songs_hub_tab_pop')));
      await tester.pump();
      sw.stop();
      expect(hub.activeIndex, MulingoRouter.songsSubPop);
      expect(find.byType(PopStageScreen), findsOneWidget);
      expect(find.byType(SongbookScreen), findsNothing);
      await settleShort(tester, 4);

      await tester.tap(find.byKey(const Key('songs_hub_tab_karaoke')));
      await tester.pump();
      expect(hub.activeMode, 'karaoke');
      expect(find.byType(KaraokeScreen), findsOneWidget);
      await settleShort(tester, 4);

      await tester.tap(find.byKey(const Key('songs_hub_tab_duet')));
      await tester.pump();
      expect(hub.activeMode, 'duet');
      expect(find.byType(DuetScreen), findsOneWidget);
      expect(find.byKey(const Key('songs_hub_duet_notice')), findsNothing);
      await settleShort(tester, 4);

      await tester.tap(find.byKey(const Key('songs_hub_tab_songbook')));
      await tester.pump();
      expect(find.byType(SongbookScreen), findsOneWidget);
      await settleShort(tester, 4);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mobile 360x740: chunky 3-tab Songbook | Karaoke | Pop, Duet reachable programmatically',
        (tester) async {
      final key = GlobalKey<SongsHubScreenState>();
      final subtab = ValueNotifier<int>(MulingoRouter.songsSubSongbook);
      addTearDown(subtab.dispose);
      await pumpAt(tester, kMobile, SongsHubScreen(key: key, subtabNotifier: subtab));
      expect(find.byKey(const Key('songs_hub_tab_duet')), findsNothing);
      expect(find.text('Pop'), findsOneWidget);
      expect(find.text('Pop Band'), findsNothing);
      final sbX = tester.getCenter(find.byKey(const Key('songs_hub_tab_songbook'))).dx;
      final karX = tester.getCenter(find.byKey(const Key('songs_hub_tab_karaoke'))).dx;
      final popX = tester.getCenter(find.byKey(const Key('songs_hub_tab_pop'))).dx;
      expect(sbX < karX && karX < popX, isTrue, reason: 'order Songbook | Karaoke | Pop');
      expect(tester.getSize(find.byKey(const Key('songs_hub_tab_karaoke'))).height, greaterThanOrEqualTo(48));

      await tester.tap(find.byKey(const Key('songs_hub_tab_karaoke')));
      await tester.pump();
      expect(subtab.value, MulingoRouter.songsSubKaraoke);
      expect(find.byType(KaraokeScreen), findsOneWidget);
      await settleShort(tester, 4);

      await tester.tap(find.byKey(const Key('songs_hub_tab_pop')));
      await tester.pump();
      expect(find.byType(PopStageScreen), findsOneWidget);
      await settleShort(tester, 4);

      subtab.value = MulingoRouter.songsSubDuet;
      await tester.pump();
      expect(key.currentState!.activeMode, 'duet');
      expect(find.byType(DuetScreen), findsOneWidget);
      expect(find.byKey(const Key('songs_hub_duet_notice')), findsOneWidget);
      await tester.tap(find.byKey(const Key('songs_hub_duet_notice_dismiss')));
      await tester.pump();
      expect(find.byKey(const Key('songs_hub_duet_notice')), findsNothing);
      await settleShort(tester, 4);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pending song / karaoke ids jump to the right tab; switching stops playback', (tester) async {
      final key = GlobalKey<SongsHubScreenState>();
      final song = ValueNotifier<String?>(null);
      final kar = ValueNotifier<String?>(null);
      addTearDown(song.dispose);
      addTearDown(kar.dispose);
      await pumpAt(tester, kTablet,
          SongsHubScreen(key: key, pendingSongIdNotifier: song, pendingKaraokeIdNotifier: kar));
      final hub = key.currentState!;

      kar.value = 'row_boat';
      await settleShort(tester, 3);
      expect(hub.activeMode, 'karaoke');
      expect(hub.karaoke!.currentSongId, 'row_boat');
      expect(kar.value, isNull);

      song.value = 'minuet_in_g';
      await settleShort(tester, 3);
      expect(hub.activeMode, 'songbook');
      expect(hub.songbook!.songId, 'minuet_in_g');
      expect(song.value, isNull);

      hub.songbook!.startSong();
      await tester.pump();
      expect(hub.songbook!.isPlaying, isTrue);
      hub.selectModeId('pop');
      await tester.pump();
      expect(hub.songbook!.isPlaying, isFalse);
      expect(hub.activeMode, 'pop');
      await settleShort(tester, 4);
      expect(tester.takeException(), isNull);
    });
  });

  group('SongbookScreen', () {
    for (final size in [kTablet, kMobile]) {
      testWidgets('piano Scroll <-> Page View with zero overflow at ${size.width.toInt()}', (tester) async {
        await pumpAt(tester, size, const SongbookScreen());
        final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
        final narrow = size.width < 560;
        expect(find.textContaining(narrow ? 'Songs (' : 'Choose Song ('), findsOneWidget);
        expect(find.byType(PianoWidget), findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsNothing, reason: 'set-pitch: NO pitch bar');
        expect(find.byType(SongPlayAlongWidget), findsOneWidget);
        if (narrow) {
          expect(find.byKey(const Key('songbook_options_strip')), findsNothing);
          await tester.tap(find.byKey(const Key('songbook_options')));
          await tester.pump();
          expect(st.isOptionsExpanded, isTrue);
        }
        expect(find.byKey(const Key('songbook_options_strip')), findsOneWidget);
        expect(find.byKey(const Key('songbook_countin')), findsOneWidget);
        expect(find.byKey(const Key('songbook_micstand')), findsOneWidget);
        expect(find.byKey(const Key('songbook_key')), findsNothing, reason: 'Key: Auto only for Singing');

        await tester.ensureVisible(find.byKey(const Key('songbook_view')));
        await tester.tap(find.byKey(const Key('songbook_view')));
        await tester.pump();
        expect(st.viewMode, 'page');
        expect(find.byType(SheetPageWidget), findsOneWidget);
        expect(find.byType(SongPlayAlongWidget), findsNothing);
        expect(find.text('View: Page'), findsOneWidget);

        st.setViewMode('scroll');
        await tester.pump();
        expect(find.byType(SongPlayAlongWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('two-hand piano Hands: Both -> RH -> LH and page bar tap loop', (tester) async {
      await pumpAt(tester, kTablet, const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      st.selectSong('minuet_in_g');
      st.setViewMode('page');
      await tester.pump();
      expect(st.lhEvents, isNotEmpty);
      expect(find.text('Hands: Both'), findsOneWidget);
      await tester.tap(find.byKey(const Key('songbook_hands')));
      await tester.pump();
      expect(st.handMode, 'rh');
      await tester.tap(find.byKey(const Key('songbook_hands')));
      await tester.pump();
      expect(st.handMode, 'lh');
      st.setHandMode('both');
      st.setLoopBars(1, 2);
      await tester.pump();
      expect(find.text('Loop: Bars 2–3 ✕'), findsOneWidget);
      st.playBarPreview(1);
      st.clearLoop();
      await tester.pump();
      expect(find.text('Loop: Off'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final size in [kTablet, kMobile]) {
      testWidgets('Voice: strict NO staff + Key: Auto + Quiet Room at ${size.width.toInt()}', (tester) async {
        setInstrument(MusicTheory.instrumentVoice);
        await pumpAt(tester, size, const SongbookScreen());
        final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
        if (size.width < 560) {
          await tester.tap(find.byKey(const Key('songbook_options')));
          await tester.pump();
        }
        expect(st.laneController.isVocal, isTrue);
        expect(find.byType(SheetPageWidget), findsNothing);
        expect(find.byKey(const Key('songbook_view')), findsNothing, reason: 'Page View never offered for Singing');
        expect(find.byType(PitchMeterWidget), findsOneWidget);
        expect(find.textContaining('Key: Auto'), findsOneWidget);
        st.setViewMode('page');
        await tester.pump();
        expect(st.viewMode, 'scroll');
        expect(find.byType(SheetPageWidget), findsNothing);

        await tester.tap(find.byKey(const Key('songbook_key')));
        await tester.pump();
        expect(find.text('Key: Orig'), findsOneWidget);
        expect(st.keyShift, 0);
        st.setKeyAuto(true);
        await tester.pump();

        await tester.tap(find.byKey(const Key('songbook_play')));
        await tester.pump();
        expect(st.isPlaying, isTrue);
        await tester.ensureVisible(find.byKey(const Key('songbook_quiet_room')));
        await tester.tap(find.byKey(const Key('songbook_quiet_room')));
        await tester.pump();
        expect(st.hits, 1);
        st.laneController.feedLivePitch({'detected': true, 'midi_float': 64.1, 'full_name': 'E4'});
        await tester.pump(const Duration(milliseconds: 16));
        expect(st.laneController.pitchTrail, isNotEmpty);
        st.stopSong();
        await settleShort(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Tempo mode 4-beat Count-In, rhythm grading & stop', (tester) async {
      await pumpAt(tester, kTablet, const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      await tester.tap(find.byKey(const Key('songbook_mode')));
      await tester.pump();
      expect(st.waitMode, isFalse);
      expect(find.text('Mode: Tempo'), findsOneWidget);
      expect(st.countInEnabled, isTrue);
      await tester.tap(find.byKey(const Key('songbook_play')));
      await tester.pump();
      expect(st.currentBeat, -4.0);
      expect(st.laneController.countInNum, 4);
      expect(find.text('■ STOP'), findsOneWidget);
      await settleShort(tester, 10);
      expect(st.currentBeat, greaterThan(-4.0));
      final label = st.gradeHitTiming(st.currentBeat);
      expect(label, 'ON BEAT!');
      st.stopSong();
      await tester.pump();
      expect(st.isPlaying, isFalse);

      st.setCountInEnabled(false);
      st.startSong();
      await tester.pump();
      expect(st.currentBeat, 0.0);
      expect(st.laneController.countInNum, 0);
      st.stopSong();
      await tester.pump();

      // Mode cycles Wait -> Tempo -> Step-by-Step -> Wait.
      await tester.tap(find.byKey(const Key('songbook_mode')));
      await tester.pump();
      expect(st.isStepByStepMode, isTrue);
      expect(st.getStepChunkInfo()['speed'], 0.70);
      expect(st.completeChunkPass(0.9), 'speed_up');
      await tester.pump();
      expect(find.byKey(const Key('songbook_step_banner')), findsOneWidget);
      await tester.tap(find.byKey(const Key('songbook_mode')));
      await tester.pump();
      expect(st.waitMode, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Wait mode song completion shows Trouble-Bars Coach card', (tester) async {
      await pumpAt(tester, kTablet, const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      st.startSong();
      await tester.pump();
      st.playMidi(1); // wrong note -> bar error
      var guard = 0;
      while (st.isPlaying && guard++ < 200) {
        final ev = st.events[st.activeIdx];
        st.playMidi((ev['midi'] as num).toInt());
      }
      await tester.pump();
      expect(st.isPlaying, isFalse);
      expect(find.byKey(const Key('songbook_result_card')), findsOneWidget);
      expect(find.textContaining('Song Complete!'), findsOneWidget);
      expect(find.byKey(const Key('songbook_drill')), findsOneWidget);
      await tester.tap(find.byKey(const Key('songbook_next_song')));
      await tester.pump();
      expect(st.songId, isNot('hot_cross_groove'));
      await settleShort(tester);
      expect(tester.takeException(), isNull);
    });

    for (final inst in [
      MusicTheory.instrumentGuitar,
      MusicTheory.instrumentUkulele,
      MusicTheory.instrumentViolin,
      MusicTheory.instrumentFlute,
      MusicTheory.instrumentTrumpet,
    ]) {
      testWidgets('$inst stage renders at 360 & 1280 with policy-correct pitch bar', (tester) async {
        setInstrument(inst);
        for (final size in [kMobile, kTablet]) {
          await pumpAt(tester, size, SongbookScreen(key: UniqueKey()));
          final thin = MusicTheory.getNotationMode(inst) == MusicTheory.notationStaffAndThinPitch;
          expect(find.byType(PitchMeterWidget), thin ? findsOneWidget : findsNothing);
          expect(find.byType(SongPlayAlongWidget), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('Sight-Read cue stage hides the instrument; Mic Stand collapses keys', (tester) async {
      setInstrument(MusicTheory.instrumentPiano, cueStage: AppState.cueStageSightRead);
      await pumpAt(tester, kTablet, const SongbookScreen());
      expect(find.byType(PianoWidget), findsNothing);
      expect(find.text('Sight-Read'), findsOneWidget);
      AppState.instance.setCueStage(AppState.cueStageGuided);
      await tester.pump();
      expect(find.byType(PianoWidget), findsOneWidget);
      await tester.tap(find.byKey(const Key('songbook_micstand')));
      await tester.pump();
      expect(find.byKey(const Key('songbook_mic_stand_row')), findsOneWidget);
      expect(find.byType(PianoWidget), findsNothing);
      await tester.tap(find.byKey(const Key('songbook_inst_toggle')));
      await tester.pump();
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pendingSongIdNotifier loads the requested song', (tester) async {
      final pending = ValueNotifier<String?>(null);
      addTearDown(pending.dispose);
      await pumpAt(tester, kTablet, SongbookScreen(pendingSongIdNotifier: pending));
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      pending.value = 'minuet_in_g';
      await tester.pump();
      expect(st.songId, 'minuet_in_g');
      expect(pending.value, isNull);
    });

    testWidgets('two-hand Hands: Both & Hands: LH per-pitch chord grading, exact octave & 180ms grace window',
        (tester) async {
      await pumpAt(tester, kTablet, const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      var clockMs = 1000;
      st.testNowMs = () => clockMs;

      // minuet_in_g Bar 1: beat 0.0 RH = D5 (74), LH = [G2 (43), D3 (50)]; beat 1.0 RH = G4 (67).
      st.selectSong('minuet_in_g');
      st.setHandMode('both');
      st.startSong();
      await tester.pump();
      expect(st.activeIdx, 0);
      expect(st.totalMistakes, 0);

      // 1. Cross-register exact-octave check: playing LH D3 (50) must NOT falsely skip RH D5 (74),
      //    and playing only 1 of 2 LH pitches must NOT mark the LH chord hit=true.
      st.playMidi(50);
      expect(st.activeIdx, 0, reason: 'bass D3 must not skip treble D5 in Hands: Both');
      expect(st.lhEvents[0]['hit'], isFalse, reason: 'LH [43, 50] still needs 43');
      expect(st.lhEvents[0]['hit_midis'], [50]);
      expect(st.totalMistakes, 0);

      // 2. Completing the 2nd LH pitch marks LH hit=true while RH still waits for D5 (74).
      st.playMidi(43);
      expect(st.lhEvents[0]['hit'], isTrue);
      expect(st.activeIdx, 0, reason: 'RH beat 0 still awaits D5');
      expect(st.totalMistakes, 0);

      // 3. Playing RH D5 (74) advances to beat 1.0 (G4 = 67).
      st.playMidi(74);
      expect(st.activeIdx, 1);
      expect(st.totalMistakes, 0);

      // 4. Advance clock past 180ms grace window: bass G2 (43) must NOT falsely skip treble G4 (67)!
      clockMs += 250;
      st.playMidi(43);
      expect(st.activeIdx, 1, reason: 'bass G2 must never falsely skip treble G4 in Hands: Both');
      expect(st.totalMistakes, 1, reason: 'out-of-window wrong octave is graded as mistake');

      // 5. Trailing-chord 180ms grace window: restart, play RH 74 first, then LH 43 & 50 within 180ms.
      st.startSong();
      await tester.pump();
      clockMs = 5000;
      expect(st.totalMistakes, 0);
      st.playMidi(74); // advances to beat 1.0 (G4 = 67)
      expect(st.activeIdx, 1);
      clockMs = 5040; // +40ms
      st.playMidi(43); // bass G2 from simultaneous beat-0 chord -> absorbed, must NOT skip G4 or log mistake!
      clockMs = 5120; // +120ms
      st.playMidi(50); // bass D3 from simultaneous beat-0 chord -> absorbed, zero mistake!
      expect(st.activeIdx, 1, reason: 'trailing chord pitches within 180ms must not skip beat 1');
      expect(st.totalMistakes, 0, reason: 'trailing chord pitches within 180ms must not log mistakes');

      // 6. After 180ms expires, a wrong note DOES log a mistake.
      clockMs = 5250; // +250ms > 180ms
      st.playMidi(50);
      expect(st.totalMistakes, 1);

      // 7. Hands: LH multi-note chord [43, 50] requires BOTH pitches before advancing!
      st.stopSong();
      st.setHandMode('lh');
      st.startSong();
      await tester.pump();
      expect(st.lhActiveIdx, 0);
      st.playMidi(43);
      expect(st.lhEvents[0]['hit'], isFalse, reason: 'Hands: LH chord must not finish on 1st pitch');
      expect(st.lhActiveIdx, 0);
      st.playMidi(50);
      expect(st.lhEvents[0]['hit'], isTrue);
      expect(st.lhActiveIdx, 1);
      expect(st.totalMistakes, 0);

      // 8. Multi-note RH chord event requires all pitches before advancing.
      st.stopSong();
      st.setHandMode('both');
      st.startSong();
      await tester.pump();
      st.events[0]['midis'] = [64, 67];
      st.events[0]['midi'] = 64;
      st.events[0]['hit_midis'] = <int>[];
      st.playMidi(64);
      expect(st.events[0]['hit'], isFalse, reason: 'RH chord must not finish on 1st pitch');
      expect(st.activeIdx, 0);
      st.playMidi(67);
      expect(st.events[0]['hit'], isTrue);
      expect(st.activeIdx, 1);
      expect(st.totalMistakes, 0);

      st.stopSong();
      await tester.pumpAndSettle();
    });

    testWidgets('mobile 360x740 defaults to Hands: RH, trims scroll/page heights & compacts active header',
        (tester) async {
      await pumpAt(tester, kMobile, const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      expect(st.handMode, 'rh', reason: '< 560dp touch mode defaults 2-hand songs to Hands: RH');

      st.selectSong('minuet_in_g');
      await tester.pump();
      expect(tester.getSize(find.byKey(const Key('songbook_lane'))).height, closeTo(155.0, 2.0));
      expect(find.byType(PianoWidget), findsOneWidget);
      final pianoBottom = tester.getBottomLeft(find.byType(PianoWidget)).dy;
      expect(pianoBottom, lessThanOrEqualTo(kMobile.height), reason: 'Piano visible on 360x740');

      // Playing compacts mobile header controls further.
      final laneTopIdle = tester.getTopLeft(find.byKey(const Key('songbook_lane'))).dy;
      st.startSong();
      await tester.pump();
      final laneTopPlaying = tester.getTopLeft(find.byKey(const Key('songbook_lane'))).dy;
      expect(laneTopPlaying, lessThan(laneTopIdle), reason: 'compact active mobile header reclaims space');
      st.stopSong();
      await tester.pump();

      // Page View on mobile uses 1-system compact ~170px height so Piano stays visible.
      st.setViewMode('page');
      await tester.pump();
      final pageSize = tester.getSize(find.byKey(const Key('songbook_page_view')));
      expect(pageSize.height, closeTo(170.0, 6.0));
      final pageState = tester.state<SheetPageWidgetState>(find.byKey(const Key('songbook_page_view')));
      expect(pageState.pageInfo!.systemsPerPage, 1);
      expect(tester.getBottomLeft(find.byType(PianoWidget)).dy, lessThanOrEqualTo(kMobile.height));

      // Bowed mobile scroll height is trimmed to ~152px.
      setInstrument(MusicTheory.instrumentViolin);
      st.setViewMode('scroll');
      await tester.pump();
      expect(tester.getSize(find.byKey(const Key('songbook_lane'))).height, closeTo(152.0, 2.0));
      expect(find.byType(BowedStringWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tablet 1280x800: all 9 Songbook option pills fit on 1 row with Mode: Wait', (tester) async {
      await pumpAt(tester, const Size(1084, 676), const SongbookScreen());
      final st = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
      st.selectSong('minuet_in_g');
      await tester.pump();
      expect(find.text('Mode: Wait'), findsOneWidget);
      final keys = [
        'songbook_view',
        'songbook_hands',
        'songbook_mode',
        'songbook_countin',
        'songbook_speed',
        'songbook_loop',
        'songbook_band',
        'songbook_cues',
        'songbook_micstand',
      ];
      final y0 = tester.getCenter(find.byKey(Key(keys.first))).dy;
      for (final k in keys) {
        final y = tester.getCenter(find.byKey(Key(k))).dy;
        expect((y - y0).abs(), lessThan(2.0), reason: '$k must stay on row 1 without wrapping');
      }
      expect(tester.takeException(), isNull);
    });
  });

  _popMain();
  group('KaraokeScreen', _karaokeMain);
  group('DuetScreen', _duetMain);
}

// ==============================================================================
// PopStageScreen tests (merged from the pop helper)
// ==============================================================================

const Map<String, Size> kPopSizes = {
  'mobile 360x740': Size(360, 740),
  'tablet 1280x800': Size(1280, 800),
};

void _resetPopAppState(String instrument) {
  final app = AppState.instance;
  app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
  app.loadStateSync();
  app.setActiveInstrument(instrument);
  app.setCueStage(AppState.cueStageGuided);
  app.setPracticeInputMode(AppState.practiceModeTouch);
  AudioEngine.instance.clearEventLog();
}

Future<GlobalKey<PopStageScreenState>> _pumpPop(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final key = GlobalKey<PopStageScreenState>();
  await tester.pumpWidget(MaterialApp(
    theme: UITheme.buildThemeData(),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: PopStageScreen(key: key)),
  ));
  await tester.pump(const Duration(milliseconds: 50));
  return key;
}

Future<void> _tapPop(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: 'missing $key');
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 50));
}

String _capoText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('pop_capo_text'))).data ?? '';

/// Lets short flashes (piano key flashes, hit flash, strum sweep) finish.
Future<void> _settlePop(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void _popMain() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  group('PopStageScreen', () {
    for (final entry in kPopSizes.entries) {
      testWidgets('piano: band stage, staff, chord pads, key transposer, no overflow at ${entry.key}',
          (tester) async {
        _resetPopAppState(MusicTheory.instrumentPiano);
        final key = await _pumpPop(tester, entry.value);
        final mobile = entry.value.width < PopStageScreen.chordPadMobileWidth;
        expect(tester.takeException(), isNull);

        expect(find.byType(PopBandStageWidget), findsOneWidget);
        expect(find.byType(PianoWidget), findsOneWidget);
        expect(find.byType(StaffWidget), findsOneWidget);
        // 3-tier policy: set-pitch piano never shows a pitch bar.
        expect(find.byType(PitchMeterWidget), findsNothing);
        // Smart Chord Pads for every unique chord of the song.
        expect(find.byKey(const Key('pop_chord_pads')), findsOneWidget);
        for (final sym in key.currentState!.songChords) {
          expect(find.byKey(Key('pop_chord_pad_$sym')), findsOneWidget);
        }

        if (mobile) {
          expect(find.byKey(const Key('pop_options_summary')), findsOneWidget);
          expect(find.byKey(const Key('pop_options_drawer')), findsNothing);
          await _tapPop(tester, 'pop_options');
          expect(find.byKey(const Key('pop_options_drawer')), findsOneWidget);
        }

        final before = _capoText(tester);
        expect(before, contains('Key of C'));
        await _tapPop(tester, 'pop_key_up');
        expect(key.currentState!.transposeSemis, 2);
        final after = _capoText(tester);
        expect(after, isNot(before));
        expect(after, contains('Key of D'));
        await _tapPop(tester, 'pop_key_down');
        expect(key.currentState!.transposeSemis, 0);
        expect(_capoText(tester), before);
        await _tapPop(tester, 'pop_key_down');
        expect(key.currentState!.transposeSemis, 10); // wraps to Bb
        expect(_capoText(tester), contains('Key of Bb'));

        // Tempo + band toggles.
        await _tapPop(tester, 'pop_bpm_up');
        expect(key.currentState!.bpm, 114);
        await _tapPop(tester, 'pop_band');
        expect(key.currentState!.bandOn, isFalse);
        await _tapPop(tester, 'pop_band');

        // Tap a chord pad + LH comp button (practice mode: no score while stopped).
        final firstChord = key.currentState!.songChords.first;
        await _tapPop(tester, 'pop_chord_pad_$firstChord');
        await _tapPop(tester, 'pop_strum_down');
        expect(key.currentState!.hits, 0);

        await _settlePop(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('guitar: fretboard, capo pill updates, strum + band play/stop at ${entry.key}',
          (tester) async {
        _resetPopAppState(MusicTheory.instrumentGuitar);
        final key = await _pumpPop(tester, entry.value);
        final mobile = entry.value.width < PopStageScreen.chordPadMobileWidth;
        expect(tester.takeException(), isNull);

        expect(find.byType(GuitarFretboardWidget), findsOneWidget);
        expect(find.byType(StaffWidget), mobile ? findsNothing : findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsNothing);
        expect(find.byKey(const Key('pop_chord_pads')), findsOneWidget);
        expect(find.byKey(const Key('pop_swipe_hint')), findsOneWidget);

        if (mobile) {
          // Collapsed options summary shows concise Key/Capo/BPM and strips desktop strum hints.
          expect(find.byKey(const Key('pop_options_summary')), findsOneWidget);
          expect(find.text('DOWN STRUM'), findsOneWidget);
          expect(find.text('UP STRUM'), findsOneWidget);
          expect(find.textContaining('(Space)'), findsNothing);
          expect(find.textContaining('(Up Arrow)'), findsNothing);
          // Side-by-side Down/Up strum buttons on one 48px row.
          final downRect = tester.getRect(find.byKey(const Key('pop_strum_down')));
          final upRect = tester.getRect(find.byKey(const Key('pop_strum_up')));
          expect((downRect.center.dy - upRect.center.dy).abs(), lessThan(2.0));
          await _tapPop(tester, 'pop_options');
        }

        expect(_capoText(tester), 'No Capo · Key of C shapes');
        await _tapPop(tester, 'pop_key_up'); // D
        expect(_capoText(tester), 'Capo 2 → Key of C shapes');
        await _tapPop(tester, 'pop_key_up'); // Eb
        await _tapPop(tester, 'pop_key_up'); // F
        await _tapPop(tester, 'pop_key_up'); // G
        expect(_capoText(tester), contains('Key of G shapes'));
        expect(tester.takeException(), isNull);

        // Start the band, play through the count-in, strum on the beat, then stop.
        await _tapPop(tester, 'pop_play');
        expect(key.currentState!.isPlaying, isTrue);
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(key.currentState!.slotIndex, greaterThanOrEqualTo(0));
        expect(AudioEngine.instance.eventLog.any((e) => e['type'] == 'drum'), isTrue);
        await _tapPop(tester, 'pop_strum_down');
        expect(key.currentState!.hits, greaterThanOrEqualTo(1));
        final curChord = '${key.currentState!.bars[key.currentState!.barIndex]['chord']}';
        await _tapPop(tester, 'pop_chord_pad_$curChord');
        expect(key.currentState!.hits, greaterThanOrEqualTo(2));
        await _tapPop(tester, 'pop_play');
        expect(key.currentState!.isPlaying, isFalse);

        await _settlePop(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('full song plays to the end and shows the celebration card', (tester) async {
      _resetPopAppState(MusicTheory.instrumentPiano);
      final key = await _pumpPop(tester, const Size(1280, 800));
      final state = key.currentState!;
      for (var i = 0; i < 4; i++) {
        await _tapPop(tester, 'pop_bpm_up'); // 106 -> 136 (clamped)
      }
      expect(state.bpm, PopStageScreen.maxBpm);
      await _tapPop(tester, 'pop_play');
      // Strum every bar on the beat, then let the 12-bar song finish (~26s of frames @ 136 BPM).
      var lastBar = -1;
      for (var i = 0; i < 800 && state.isPlaying; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (state.slotIndex >= 0 && state.barIndex != lastBar) {
          lastBar = state.barIndex;
          state.triggerPlayerGrooveHit('B');
        }
      }
      expect(state.isPlaying, isFalse);
      expect(state.hits, greaterThanOrEqualTo(10));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('pop_result_card')), findsOneWidget);
      expect(AppState.instance.getLessonStars('pop_starlight_anthem'), greaterThan(0));
      expect(tester.takeException(), isNull);
      // Unmount so the excited mascot's animation ends with the test.
      await tester.pumpWidget(const SizedBox());
      await _settlePop(tester);
    });

    testWidgets('voice: pitch lane only (no staff), hides staff cues & always shows quiet tap', (tester) async {
      _resetPopAppState(MusicTheory.instrumentVoice);
      final key = await _pumpPop(tester, const Size(360, 740));
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byKey(const Key('pop_chord_pads')), findsNothing);
      expect(find.byKey(const Key('pop_cues')), findsNothing,
          reason: 'Voice is pitch-bar-only so staff cue toggle stays hidden');
      expect(find.byKey(const Key('pop_tap_groove')), findsOneWidget,
          reason: 'Voice always gets a Quiet Room tap button without cycling cues');

      // Hear Piece preview plays without starting scored jam or mic.
      expect(find.byKey(const Key('pop_preview')), findsOneWidget);
      await _tapPop(tester, 'pop_preview');
      await tester.pump(const Duration(milliseconds: 250));
      expect(key.currentState!.isPlaying, isFalse);
      await _tapPop(tester, 'pop_preview');
      await _settlePop(tester);

      // Violin in sight-read: staff + thin pitch bar.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentViolin);
      await tester.pump(const Duration(milliseconds: 50));
      await _tapPop(tester, 'pop_options');
      await _tapPop(tester, 'pop_cues');
      await _tapPop(tester, 'pop_cues');
      expect(AppState.instance.cueStage, AppState.cueStageSightRead);
      expect(find.byType(StaffWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(key.currentState!.isPlaying, isFalse);
      await _settlePop(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mobile Pop Band: Options drawer summary + untruncated Am7/Fmaj7/Cadd9 + tablet 1-row controls + Guitar -12 fold',
        (tester) async {
      // 1. Compact mobile barW < 95 stacks Roman numeral so 7th chords never clip.
      for (final pair in const [('Am7', 'vi7'), ('Fmaj7', 'IVmaj7'), ('Cadd9', 'Iadd9')]) {
        final hdr = PopBandStageWidget.measureBarHeader(81.0, pair.$1, pair.$2, true);
        expect(hdr.stacked, isTrue, reason: 'barW=81 < 95 must stack Roman numeral');
        final textW = CanvasText.measure(pair.$1, size: hdr.chordFontSize, display: true).width;
        expect(textW, lessThanOrEqualTo(hdr.chordMaxW + 0.5),
            reason: '${pair.$1} must fit untruncated inside mobile bar');
      }

      // 2. Mobile 360x740 Guitar with Seaside Summer (Am7, Fmaj7, Cadd9) + Options drawer summary.
      _resetPopAppState(MusicTheory.instrumentGuitar);
      final mobKey = await _pumpPop(tester, const Size(360, 740));
      mobKey.currentState!.selectSong('seaside_summer');
      mobKey.currentState!.selectKey(2); // Key of D -> Capo 2
      await tester.pump();
      expect(mobKey.currentState!.isOptionsExpanded, isFalse);
      expect(find.text('Key: D · Capo 2 · 98 BPM'), findsOneWidget);
      expect(find.byType(StaffWidget), findsNothing, reason: 'hidden during mobile Guitar chord jam');
      expect(find.byKey(const Key('pop_chord_pads')), findsOneWidget);
      expect(find.byType(GuitarFretboardWidget), findsOneWidget);
      // Verify Lead Sheet + Groove Strip + Fretboard + Strum + Chord Pads fit above mobile fold (<= 565dp).
      final cardTop = tester.getTopLeft(find.byKey(const Key('pop_song_title'))).dy;
      final padsBottom = tester.getBottomLeft(find.byKey(const Key('pop_chord_pads'))).dy;
      expect(padsBottom - cardTop, lessThanOrEqualTo(555.0),
          reason: 'Mobile Pop Band keeps Lead Sheet + Groove + Fretboard + Strum + Chord Pads above fold');
      expect(tester.takeException(), isNull);

      // 3. Tablet 1280x800 (1084dp inner width): all 6 controls stay on 1 crisp row & Guitar folds -12.
      final tabKey = await _pumpPop(tester, const Size(1084, 676));
      tabKey.currentState!.selectKey(2); // D -> Capo 2
      await tester.pump();
      final controlKeys = ['pop_section', 'pop_key', 'pop_capo_pill', 'pop_bpm', 'pop_band', 'pop_cues'];
      final y0 = tester.getCenter(find.byKey(Key(controlKeys.first))).dy;
      for (final k in controlKeys) {
        final y = tester.getCenter(find.byKey(Key(k))).dy;
        expect((y - y0).abs(), lessThan(2.0), reason: '$k must stay on row 1 at 1280x800');
      }
      // Guitar Pop melody in starlight_anthem (Chorus has D5 = 74 > 72) folds -12 so staff notes <= 72!
      tabKey.currentState!.selectKey(0);
      await tester.pump();
      final staff = tester.widget<StaffWidget>(find.byKey(const Key('pop_staff')));
      final soundingNotes = staff.midis.where((m) => m >= 0).toList();
      expect(soundingNotes, isNotEmpty);
      expect(soundingNotes.every((m) => m <= 72), isTrue,
          reason: 'Guitar Pop melody folds -12 when maxM > 72 so written 8vb notes stay inside staff');
      expect(tester.takeException(), isNull);
    });
  });
}

// ==============================================================================
// KaraokeScreen tests (merged from the karaoke helper)
// ==============================================================================

const Size _kMobile = Size(360, 740);
const Size _kTablet = Size(1280, 800);

Future<void> _pumpKaraoke(
  WidgetTester tester,
  Size size,
  GlobalKey<KaraokeScreenState> key, {
  ValueNotifier<String?>? pending,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: KaraokeScreen(key: key, pendingKaraokeIdNotifier: pending)),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _frames(WidgetTester tester, int n, {int ms = 16}) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 30));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void _karaokeMain() {
  late Directory tmp;

  setUpAll(() {
    AppState.instance.persistenceEnabled = false;
    AppState.instance.loadStateSync();
    tmp = Directory.systemTemp.createTempSync('karaoke_test_');
    YouTubeImporter.storageDirOverride = tmp.path;
  });

  tearDownAll(() {
    YouTubeImporter.storageDirOverride = null;
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  for (final entry in {'mobile 360x740': _kMobile, 'tablet 1280x800': _kTablet}.entries) {
    testWidgets('KaraokeScreen full control flow without overflow at ${entry.key}', (tester) async {
      final key = GlobalKey<KaraokeScreenState>();
      await _pumpKaraoke(tester, entry.value, key);
      final st = key.currentState!;
      final mobile = entry.value.width < 560;

      // Pitch-bar-only policy: lane + meter, never a staff.
      expect(find.byType(VocalPitchLaneWidget), findsOneWidget);
      expect(find.byType(PitchMeterWidget), findsOneWidget);
      expect(find.byType(StaffWidget), findsNothing);
      expect(tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget)).thinMode, mobile);
      expect(find.text(mobile ? '▶ SING KARAOKE' : 'SING KARAOKE!'), findsOneWidget);
      if (!mobile) expect(find.text('Singing Karaoke & Vocal Coach'), findsOneWidget);

      // Key Anchor (shown on phones and tablets).
      final anchorsBefore = st.keyAnchorPlayCount;
      await _tapKey(tester, 'karaoke_anchor_btn');
      expect(st.keyAnchorPlayCount, anchorsBefore + 1);

      // Key: Auto <-> Orig toggle.
      expect(st.keyMode, 'auto');
      await _tapKey(tester, 'karaoke_key_btn');
      expect(st.keyMode, 'orig');
      expect(st.transposeSemitones, 0);
      expect(find.text(mobile ? 'Key Orig' : 'Key: Orig'), findsOneWidget);
      await _tapKey(tester, 'karaoke_key_btn');
      expect(st.keyMode, 'auto');

      // Loop Phrase ON -> step -> OFF.
      expect(st.phraseCount, greaterThan(1));
      await _tapKey(tester, 'karaoke_loop_btn');
      expect(st.isPhraseLoopActive, isTrue);
      await _tapKey(tester, 'karaoke_loop_next');
      expect(st.activePhraseIndex, 1);
      await _tapKey(tester, 'karaoke_loop_btn');
      expect(st.isPhraseLoopActive, isFalse);

      // Speed cycle 1.0 -> 1.15 -> 0.75 -> 0.85 -> 1.0, plus guide toggle.
      for (final s in [1.15, 0.75, 0.85, 1.0]) {
        await _tapKey(tester, 'karaoke_speed_btn');
        expect(st.speed, closeTo(s, 1e-9));
      }
      await _tapKey(tester, 'karaoke_speed_btn');
      expect(find.text(mobile ? 'Speed 1.15x' : 'Speed: 1.15x (Fast)'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await _tapKey(tester, 'karaoke_speed_btn');
      }
      expect(st.speed, 1.0);
      await _tapKey(tester, 'karaoke_guide_btn');
      expect(st.guideVoice, isFalse);
      await _tapKey(tester, 'karaoke_guide_btn');

      // SING, then Quiet Room: Sing Next a few notes.
      await _tapKey(tester, 'karaoke_play_btn');
      expect(st.isPlaying, isTrue);
      await _frames(tester, 10);
      expect(st.playTime, greaterThan(0.0));
      expect(find.byKey(const Key('karaoke_quiet_room_btn')), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await _tapKey(tester, 'karaoke_quiet_room_btn');
        await _frames(tester, 2);
      }
      expect(st.nailedCount, greaterThanOrEqualTo(3));
      final trail = st.laneController.trail;
      expect(trail.where((p) => p['detected'] == true).length, greaterThanOrEqualTo(8));
      expect(st.laneController.voiceAlpha, greaterThan(0.0));
      expect(find.text(mobile ? '■ STOP SINGING' : 'STOP'), findsOneWidget);

      // STOP.
      await _tapKey(tester, 'karaoke_play_btn');
      expect(st.isPlaying, isFalse);
      await _frames(tester, 3);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  }

  testWidgets('pendingKaraokeIdNotifier selects song then resets to null', (tester) async {
    final key = GlobalKey<KaraokeScreenState>();
    final pending = ValueNotifier<String?>(null);
    addTearDown(pending.dispose);
    await _pumpKaraoke(tester, _kTablet, key, pending: pending);
    final target = MusicTheory.karaokeSongs[2]['id'] as String;
    pending.value = target;
    await _frames(tester, 3);
    expect(key.currentState!.currentSongId, target);
    expect(pending.value, isNull);
    expect(key.currentState!.selectSongById('no_such_song'), isFalse);
    await _unmount(tester);
  });

  testWidgets('full Quiet Room run shows SUPERSTAR Vocal Coach summary', (tester) async {
    final key = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kMobile, key);
    final st = key.currentState!;
    final total = st.events.length;
    var guard = 0;
    st.quietRoomSingNext();
    while (st.isPlaying && guard++ < total + 5) {
      st.quietRoomSingNext();
    }
    await _frames(tester, 3);
    expect(st.isPlaying, isFalse);
    expect(st.isCoachCardVisible, isTrue);
    expect(st.troubleNoteCount, 0);
    expect(find.text('Vocal Stability & Breath Coach'), findsOneWidget);
    expect(find.textContaining('SUPERSTAR'), findsOneWidget);
    expect(st.lastVocalSummary.containsKey('badge'), isTrue);
    expect(tester.takeException(), isNull);
    await _unmount(tester);
  });

  for (final entry in {'mobile 360x740': _kMobile, 'tablet 1280x800': _kTablet}.entries) {
    testWidgets('trouble notes -> Coach Tricky Notes drill at ${entry.key}', (tester) async {
      final key = GlobalKey<KaraokeScreenState>();
      await _pumpKaraoke(tester, entry.value, key);
      final st = key.currentState!;
      st.loadChart({
        'id': 'tiny',
        'title': 'Tiny Tune',
        'artist': 'Test',
        'total_duration': 3.2,
        'events': [
          {'start': 0.4, 'duration': 0.5, 'midi': 60, 'lyric': 'Do'},
          {'start': 1.0, 'duration': 0.5, 'midi': 62, 'lyric': 'Re'},
          {'start': 1.6, 'duration': 0.5, 'midi': 64, 'lyric': 'Mi'},
          {'start': 2.2, 'duration': 0.5, 'midi': 65, 'lyric': 'Fa.'},
        ],
      });
      await tester.pump();
      st.quietRoomSingNext(); // nails "Do" only
      await _frames(tester, 40, ms: 100);
      expect(st.isPlaying, isFalse);
      expect(st.isTroubleDrillAvailable, isTrue);
      expect(st.troubleNoteCount, 3);
      await _tapKey(tester, 'karaoke_coach_drill_btn');
      expect(st.isCoachingMode, isTrue);
      expect(st.isPlaying, isTrue);
      expect(st.speed, closeTo(0.85, 1e-9));
      expect(st.events.length, 6);
      await _frames(tester, 5);
      st.stopKaraoke();
      st.stopKaraoke(); // idempotent
      await tester.pump();
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  }

  for (final entry in {'mobile 360x740': _kMobile, 'tablet 1280x800': _kTablet}.entries) {
    testWidgets('import modal: paste lyrics creates, selects and closes at ${entry.key}',
        (tester) async {
      final key = GlobalKey<KaraokeScreenState>();
      await _pumpKaraoke(tester, entry.value, key);
      final mobile = entry.value.width < 560;
      await _tapKey(tester, 'karaoke_import_toggle');
      await tester.pump(const Duration(milliseconds: 400));
      expect(key.currentState!.isImportDialogOpen, isTrue);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byKey(const Key('karaoke_import_panel')), findsOneWidget);
      // Desktop yt-dlp row hidden on narrow phones.
      expect(find.byKey(const Key('karaoke_yt_url')), mobile ? findsNothing : findsOneWidget);
      await tester.enterText(find.byKey(const Key('karaoke_paste_title')), 'My Song');
      await tester.enterText(
          find.byKey(const Key('karaoke_paste_text')), 'Hello world\nSing it loud');
      await tester.pump(const Duration(milliseconds: 300));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      tester
          .widget<StorybookButton>(find.byKey(const Key('karaoke_create_from_paste')))
          .onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(key.currentState!.currentChart['title'], 'My Song');
      expect(key.currentState!.isImportDialogOpen, isFalse);
      expect(find.byKey(const Key('karaoke_import_panel')), findsNothing);

      // Re-open and close via the X button.
      await _tapKey(tester, 'karaoke_import_toggle');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.byKey(const Key('karaoke_import_close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  }

  test('computePhrases groups twinkle into 4-6 note phrases', () {
    final chart = MusicTheory.buildKaraokeChart(MusicTheory.karaokeSongs.first);
    final evs = [for (final e in chart['events'] as List) Map<String, dynamic>.from(e as Map)];
    final phrases = KaraokeScreen.computePhrases(evs);
    expect(phrases, isNotEmpty);
    var covered = 0;
    for (final p in phrases) {
      final n = (p['last'] as int) - (p['first'] as int) + 1;
      expect(n, inInclusiveRange(1, KaraokeScreen.phraseMaxNotes));
      expect(p['end'] as double, greaterThan(p['start'] as double));
      covered += n;
    }
    expect(covered, evs.length);
    expect(KaraokeScreen.computePhrases(const []), isEmpty);
  });

  testWidgets('Karaoke Movable-Do consistency, clean Stop reset, loop cluster & mobile 3.2s window',
      (tester) async {
    // Alto voice range uses A3 (57) home root — Movable-Do differs from Fixed-Do!
    AppState.instance.setVocalRangeId('alto');
    addTearDown(() => AppState.instance.setVocalRangeId('soprano'));

    final key = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, const Size(1084, 676), key);
    final st = key.currentState!;
    expect(st.activeWindowSec, closeTo(5.2, 0.01));
    expect(st.laneController.tonicMidi, st.keyAnchorRoot,
        reason: 'lane tonicMidi must match keyAnchorRoot for Movable-Do');
    expect(st.meterController.tonicMidi, st.keyAnchorRoot);

    // Activate Loop Phrase: [loopBtn, prevBtn, nextBtn] stay on the SAME row (no ▶ orphan).
    await _tapKey(tester, 'karaoke_loop_btn');
    final loopY = tester.getCenter(find.byKey(const Key('karaoke_loop_btn'))).dy;
    final prevY = tester.getCenter(find.byKey(const Key('karaoke_loop_prev'))).dy;
    final nextY = tester.getCenter(find.byKey(const Key('karaoke_loop_next'))).dy;
    expect((prevY - loopY).abs(), lessThan(2.0));
    expect((nextY - loopY).abs(), lessThan(2.0));
    await _tapKey(tester, 'karaoke_loop_btn');

    // Sing first note via Quiet Room and verify lyric banner uses Movable-Do (matching lane & meter).
    st.quietRoomSingNext();
    await tester.pump();
    final firstMidi = (st.events.first['midi'] as num).toInt();
    final expectedSolfege = MusicTheory.midiToMovableSolfege(firstMidi, st.keyAnchorRoot);
    final lyricCur = tester.widget<Text>(find.byKey(const Key('karaoke_lyric_current'))).data ?? '';
    expect(lyricCur, contains('· $expectedSolfege]'));
    expect(st.laneController.solfegeFor(firstMidi), expectedSolfege);
    expect(st.meterController.formatSolfege(firstMidi), expectedSolfege);
    expect(st.laneController.trail, isNotEmpty);

    // Stop cleanly clears stale SPOT ON!, trail, voiceAlpha, coachHint, and meter detection.
    st.stopKaraoke();
    await tester.pump();
    expect(st.laneController.trail, isEmpty);
    expect(st.laneController.coachHint, isEmpty);
    expect(st.laneController.voiceAlpha, 0.0);
    expect(st.laneController.statusText, isNot(contains('SPOT ON!')));
    expect(st.meterController.detected, isFalse);
    await tester.pumpAndSettle();
    await _unmount(tester);

    // Mobile 360x740: tighter 3.2s scroll window + Quiet Room placed right beside STOP.
    final mobKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kMobile, mobKey);
    final mst = mobKey.currentState!;
    expect(mst.activeWindowSec, closeTo(3.2, 0.01));
    await _tapKey(tester, 'karaoke_play_btn');
    final stopRect = tester.getRect(find.byKey(const Key('karaoke_play_btn')));
    final quietRect = tester.getRect(find.byKey(const Key('karaoke_quiet_room_btn')));
    expect((stopRect.center.dy - quietRect.center.dy).abs(), lessThan(2.0),
        reason: 'Quiet Room: Sing Next sits right beside STOP on mobile playback');
    expect(quietRect.left, greaterThan(stopRect.right - 1.0));
    mst.stopKaraoke();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _unmount(tester);
  });
}

// ==============================================================================
// DuetScreen tests (merged from the duet helper)
// ==============================================================================

const Size kDuetMobile = Size(360, 740);
const Size kDuetTablet = Size(1280, 800);

Future<void> pumpDuet(WidgetTester tester, Size size, GlobalKey<DuetScreenState> key) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: DuetScreen(key: key)),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: 'missing $key');
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 50));
}

Finder inPanel(int pnum, Type t) =>
    find.descendant(of: find.byKey(Key('duet_p${pnum}_panel')), matching: find.byType(t));

Future<void> selectP2Instrument(WidgetTester tester, String displayName) async {
  final dd = find.descendant(
    of: find.byKey(const Key('duet_p2_inst')),
    matching: find.byType(DropdownButton<String>),
  );
  await tester.ensureVisible(dd);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(dd);
  await settle(tester, 10);
  await tester.tap(find.text(displayName).last);
  await settle(tester, 10);
}

void _duetMain() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    final app = AppState.instance;
    app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
    app.loadStateSync();
    AudioEngine.instance.clearEventLog();
  });

  for (final size in [kDuetMobile, kDuetTablet]) {
    final tag = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('DuetScreen $tag: split panels, notation policy, voice P2, difficulty, play/stop',
        (tester) async {
      final key = GlobalKey<DuetScreenState>();
      await pumpDuet(tester, size, key);
      expect(tester.takeException(), isNull);

      // Defaults: P1 Piano (Hard) / P2 Ukulele (Easy) + shared timeline.
      expect(find.byType(DuetTimelineWidget), findsOneWidget);
      expect(find.byKey(const Key('duet_p1_panel')), findsOneWidget);
      expect(find.byKey(const Key('duet_p2_panel')), findsOneWidget);
      expect(inPanel(1, PianoWidget), findsOneWidget);
      expect(inPanel(1, PitchMeterWidget), findsNothing); // set-pitch: never a pitch bar
      expect(inPanel(2, UkuleleFretboardWidget), findsOneWidget);
      expect(find.text('Duet: Koriko Seaside Waltz'), findsOneWidget);

      // Side-by-side on tablet, stacked on mobile.
      final p1 = tester.getTopLeft(find.byKey(const Key('duet_p1_panel')));
      final p2 = tester.getTopLeft(find.byKey(const Key('duet_p2_panel')));
      if (size.width >= DuetScreen.sideBySideBreakpoint) {
        expect(p2.dx, greaterThan(p1.dx));
        expect((p2.dy - p1.dy).abs(), lessThan(1.0));
      } else {
        expect(p2.dy, greaterThan(p1.dy));
      }

      // P2 → Singing: pitch lane + thin meter, NO staff.
      await selectP2Instrument(tester, 'Singing');
      expect(tester.takeException(), isNull);
      expect(key.currentState!.playerInstrument(2), MusicTheory.instrumentVoice);
      expect(inPanel(2, StaffWidget), findsNothing);
      expect(inPanel(2, VocalPitchLaneWidget), findsOneWidget);
      expect(inPanel(2, PitchMeterWidget), findsOneWidget);
      expect(find.textContaining('P2: Singing'), findsNothing); // painted on canvas, not Text
      expect(find.byKey(const Key('duet_p2_voice_67')), findsOneWidget);

      // Sight-read toggle on Singing still shows NO staff.
      await tapKey(tester, 'duet_p2_cue_btn');
      expect(key.currentState!.playerHideCues(2), isTrue);
      expect(inPanel(2, StaffWidget), findsNothing);
      expect(inPanel(2, VocalPitchLaneWidget), findsOneWidget);
      await tapKey(tester, 'duet_p2_cue_btn');
      expect(key.currentState!.playerHideCues(2), isFalse);

      // P1 → Violin via API: staff + thin pitch bar.
      key.currentState!.setPlayerInstrument(1, MusicTheory.instrumentViolin);
      await settle(tester, 4);
      expect(inPanel(1, StaffWidget), findsOneWidget);
      expect(inPanel(1, PitchMeterWidget), findsOneWidget);
      expect(inPanel(1, VocalPitchLaneWidget), findsNothing);

      // Difficulty change.
      await tapKey(tester, 'duet_p2_diff_hard');
      expect(key.currentState!.playerDifficulty(2), 'hard');
      await tapKey(tester, 'duet_p1_diff_easy');
      expect(key.currentState!.playerDifficulty(1), 'easy');

      // Play → beats advance → Stop.
      await tapKey(tester, 'duet_play_btn');
      expect(key.currentState!.isPlaying, isTrue);
      expect(find.text('■ STOP DUET'), findsOneWidget);
      final startBeat = key.currentState!.currentBeat;
      await settle(tester, 20);
      expect(key.currentState!.currentBeat, greaterThan(startBeat));
      expect(tester.takeException(), isNull);
      await tapKey(tester, 'duet_play_btn');
      expect(key.currentState!.isPlaying, isFalse);
      expect(find.text('▶ START DUET'), findsOneWidget);
      key.currentState!.stopDuet(); // idempotent
      await settle(tester, 4);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('DuetScreen scoring: in-sync hits fire HARMONY + finishing records the session', (tester) async {
    final key = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, key);
    final st = key.currentState!;
    st.setPlayerDifficulty(1, 'easy');
    await tester.pump();
    st.startDuet();
    await tester.pump();
    // Advance past the count-in to the first event.
    while (st.currentBeat < 0.05) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final ev1 = st.playerEvents(1).firstWhere((e) => e['hit'] != true && e['missed'] != true);
    final ev2 = st.playerEvents(2).firstWhere((e) => e['hit'] != true && e['missed'] != true);
    st.playerNoteInput(1, (ev1['midi'] as num).toInt());
    st.playerNoteInput(2, -1, '${ev2['chord']}');
    await tester.pump();
    expect(st.playerHits(1), 1);
    expect(st.playerHits(2), 1);
    expect(st.harmonyCombo, greaterThanOrEqualTo(1));

    // Run to the end of the piece → result card + XP recorded.
    final xpBefore = AppState.instance.getActiveProfile()['total_xp'] ?? 0;
    for (var i = 0; i < 1200 && st.isPlaying; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(st.isPlaying, isFalse);
    expect(st.showingResult, isTrue);
    expect(find.byKey(const Key('duet_result_card')), findsOneWidget);
    final xpAfter = AppState.instance.getActiveProfile()['total_xp'] ?? 0;
    expect(xpAfter, greaterThanOrEqualTo(xpBefore));
    await settle(tester, 30);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hear Piece preview works on Songbook (mobile), Karaoke, and Duet without scoring', (tester) async {
    // 1. Songbook mobile: Hear Piece button is surfaced directly (no need to open Options drawer).
    setInstrument(MusicTheory.instrumentPiano);
    await pumpAt(tester, kMobile, const SongbookScreen());
    expect(find.byKey(const Key('songbook_demo')), findsOneWidget);
    AudioEngine.instance.clearEventLog();
    await tapKey(tester, 'songbook_demo');
    await tester.pump(const Duration(milliseconds: 300));
    expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'), isNotEmpty);
    await tapKey(tester, 'songbook_demo'); // Stop Preview
    await tester.pumpAndSettle();

    // 2. Karaoke: Hear Piece button previews melody without mic or coach card.
    final kKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kMobile, kKey);
    expect(find.byKey(const Key('karaoke_preview_btn')), findsOneWidget);
    await _tapKey(tester, 'karaoke_preview_btn');
    await tester.pump(const Duration(milliseconds: 400));
    expect(kKey.currentState!.isPlaying, isFalse);
    await _tapKey(tester, 'karaoke_preview_btn');
    await tester.pumpAndSettle();

    // 3. Duet: Hear Piece button previews both parts without scoring.
    final dKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, dKey);
    expect(find.byKey(const Key('duet_preview_btn')), findsOneWidget);
    await tapKey(tester, 'duet_preview_btn');
    await tester.pump(const Duration(milliseconds: 300));
    expect(dKey.currentState!.isPlaying, isFalse);
    await tapKey(tester, 'duet_preview_btn');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio pre-caching shows loading banner, freezes visuals until ready, and cancels cleanly',
      (tester) async {
    addTearDown(() {
      AudioEngine.testPrepareHook = null;
      AudioEngine.testSyncOffsetMsOverride = null;
      AudioEngine.instance.resetPreparedCacheForTest();
    });

    // 1. Songbook: uncached Hear Piece shows audio_loading_banner & freezes playhead until ready.
    setInstrument(MusicTheory.instrumentPiano);
    AudioEngine.instance.resetPreparedCacheForTest();
    var songGate = Completer<void>();
    AudioEngine.testPrepareHook = () => songGate.future;
    await pumpAt(tester, kMobile, const SongbookScreen());
    final sbState = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
    AudioEngine.instance.clearEventLog();

    await tester.tap(find.byKey(const Key('songbook_demo')));
    await tester.pump();
    expect(sbState.isPreparingAudio, isTrue);
    expect(sbState.isDemoPlaying, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    expect(find.text('Loading…'), findsOneWidget);
    expect(AudioEngine.instance.eventLog, isEmpty, reason: 'no notes fire before cache finishes');
    await tester.pump(const Duration(milliseconds: 250));
    expect(sbState.currentBeat, 0.0, reason: 'playhead stays frozen while caching');

    songGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(sbState.isPreparingAudio, isFalse);
    expect(sbState.isDemoPlaying, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'), isNotEmpty);

    // Stop and tap Hear Piece again -> already cached, starts synchronously with no banner!
    await tester.tap(find.byKey(const Key('songbook_demo')));
    await tester.pump();
    expect(sbState.isDemoPlaying, isFalse);
    await tester.tap(find.byKey(const Key('songbook_demo')));
    await tester.pump();
    expect(sbState.isPreparingAudio, isFalse);
    expect(sbState.isDemoPlaying, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    sbState.stopSong();
    await tester.pumpAndSettle();

    // 2. PopStage: tapping Stop while caching cancels cleanly (never starts after gate resolves).
    AudioEngine.instance.resetPreparedCacheForTest();
    final popGate = Completer<void>();
    AudioEngine.testPrepareHook = () => popGate.future;
    final popKey = await _pumpPop(tester, kTablet);
    await tester.tap(find.byKey(const Key('pop_preview')));
    await tester.pump();
    expect(popKey.currentState!.isPreparingAudio, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    // Cancel mid-load!
    await tester.tap(find.byKey(const Key('pop_preview')));
    await tester.pump();
    expect(popKey.currentState!.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    popGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(popKey.currentState!.isPreviewing, isFalse, reason: 'cancelled prep must never launch');

    // 3. Karaoke: loading banner displays while caching voice/piano and starts on completion.
    AudioEngine.instance.resetPreparedCacheForTest();
    final karGate = Completer<void>();
    AudioEngine.testPrepareHook = () => karGate.future;
    final karKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kMobile, karKey);
    await tester.ensureVisible(find.byKey(const Key('karaoke_preview_btn')));
    await tester.tap(find.byKey(const Key('karaoke_preview_btn')));
    await tester.pump();
    expect(karKey.currentState!.isPreparingAudio, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    karGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(karKey.currentState!.isPreparingAudio, isFalse);
    expect(karKey.currentState!.isPreviewing, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    karKey.currentState!.stopKaraoke();
    await tester.pumpAndSettle();

    // 4. Duet: loading banner displays while caching both instruments and starts on completion.
    AudioEngine.instance.resetPreparedCacheForTest();
    final duetGate = Completer<void>();
    AudioEngine.testPrepareHook = () => duetGate.future;
    final duetKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, duetKey);
    await tester.tap(find.byKey(const Key('duet_preview_btn')));
    await tester.pump();
    expect(duetKey.currentState!.isPreparingAudio, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    duetGate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(duetKey.currentState!.isPreparingAudio, isFalse);
    expect(duetKey.currentState!.isPreviewing, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    duetKey.currentState!.stopDuet();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio-visual sync offset delays visual playhead behind audio trigger clock', (tester) async {
    addTearDown(() {
      AudioEngine.testSyncOffsetMsOverride = null;
      AudioEngine.testPrepareHook = null;
    });
    AudioEngine.testSyncOffsetMsOverride = 200; // 200 ms Bluetooth headset latency

    // 1. Songbook Hear Piece: audio fires beat 0 immediately while visual playhead starts behind by 200ms.
    setInstrument(MusicTheory.instrumentPiano);
    await pumpAt(tester, kTablet, const SongbookScreen());
    final sb = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
    AudioEngine.instance.clearEventLog();
    sb.toggleDemo();
    await tester.pump();
    expect(sb.isDemoPlaying, isTrue);
    expect(AudioEngine.instance.eventLog.where((e) => e['type'] == 'note'), isNotEmpty);
    expect(sb.audioBeat, closeTo(0.0, 1e-4));
    expect(sb.currentBeat, lessThan(0.0), reason: 'visual playhead lags audio by outputLatencySec');
    final expectedLagBeats = sb.audioBeat - sb.currentBeat;
    expect(expectedLagBeats, greaterThan(0.1));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(sb.audioBeat - sb.currentBeat, closeTo(expectedLagBeats, 1e-3));
    expect(sb.currentBeat, greaterThan(0.0));
    sb.stopSong();
    await tester.pumpAndSettle();

    // 2. PopStage Hear Piece: audio slot 0 fires immediately while visual slot waits 200ms.
    final popKey = await _pumpPop(tester, kTablet);
    AudioEngine.instance.clearEventLog();
    popKey.currentState!.startPreview();
    await tester.pump();
    expect(popKey.currentState!.isPreviewing, isTrue);
    expect(AudioEngine.instance.eventLog, isNotEmpty, reason: 'slot 0 audio fired ahead of visual');
    expect(popKey.currentState!.slotIndex, -1, reason: 'visual slot waits 200ms for audio to arrive');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(popKey.currentState!.slotIndex, greaterThanOrEqualTo(0));
    popKey.currentState!.stopPopJam();
    await tester.pumpAndSettle();

    // 3. Karaoke Hear Piece: audioTime leads playTime by 200ms * speed.
    final kKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kTablet, kKey);
    kKey.currentState!.startPreview();
    await tester.pump();
    expect(kKey.currentState!.audioTime - kKey.currentState!.playTime, closeTo(0.200, 1e-4));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(kKey.currentState!.audioTime - kKey.currentState!.playTime, closeTo(0.200, 1e-4));
    kKey.currentState!.stopKaraoke();
    await _frames(tester, 3);
    await _unmount(tester);

    // 4. Duet Hear Piece: audioBeat leads currentBeat by 200ms * (bpm/60).
    final dKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, dKey);
    dKey.currentState!.startPreview();
    await tester.pump();
    final duetLag = 0.200 * (dKey.currentState!.bpm / 60.0);
    expect(dKey.currentState!.audioBeat - dKey.currentState!.currentBeat, closeTo(duetLag, 1e-4));
    dKey.currentState!.stopDuet();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duet 1280x800 fits inside MainShell with 0 vertical scroll, 56px mascots & 3/4 P2 bowed staff',
      (tester) async {
    tester.view.physicalSize = kDuetTablet;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final shellKey = GlobalKey<MainShellState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: UITheme.buildThemeData(),
        debugShowCheckedModeBanner: false,
        home: MainShell(key: shellKey, initialTab: MulingoRouter.tabSongs, suppressAutoOnboarding: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    shellKey.currentState!.openSongsSubtab(MulingoRouter.songsSubDuet);
    await tester.pump(const Duration(milliseconds: 80));

    // Mascots shrunk from 84px -> 56px.
    final m1 = tester.widget<MascotWidget>(find.byKey(const Key('duet_p1_mascot')));
    final m2 = tester.widget<MascotWidget>(find.byKey(const Key('duet_p2_mascot')));
    expect(m1.size, 56.0);
    expect(m2.size, 56.0);

    // Default P1 Piano / P2 Ukulele fits at 1280x800 with 0 vertical scroll.
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: find.byKey(const Key('duet_scroll')), matching: find.byType(Scrollable)),
    );
    expect(scroll.position.maxScrollExtent, 0.0, reason: 'Duet 1280x800 must fit with 0 vertical scroll');

    // Switch P2 to Violin on 3/4 Koriko Seaside Waltz: real durations, timeSignature 3/4, keySignature C, still 0 scroll!
    final duetState = shellKey.currentState!.songsHubKey.currentState!.duet!;
    duetState.setPlayerInstrument(2, MusicTheory.instrumentViolin);
    await tester.pump(const Duration(milliseconds: 50));

    final p2Staff = tester.widget<StaffWidget>(find.byKey(const Key('duet_p2_staff')));
    expect(p2Staff.timeSignature, '3/4');
    expect(p2Staff.keySignature, 'C');
    expect(p2Staff.durations, [3.0, 3.0, 3.0, 3.0]);
    expect(scroll.position.maxScrollExtent, 0.0, reason: 'Duet P2 bowed 1280x800 fits with 0 vertical scroll');

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('audioLoadingBanner shows live StorybookProgressBar and 1-tap Cancel aborts cleanly on all 4 screens',
      (tester) async {
    addTearDown(() {
      AudioEngine.testPrepareHook = null;
      AudioEngine.testTrackCacheStrict = false;
      AudioEngine.testSyncOffsetMsOverride = null;
      AudioEngine.instance.resetPreparedCacheForTest();
      MicPitchEngine.instance.stopListening();
    });

    // 1. Songbook (tablet 1280x800, Tempo mode, Voice mic-driven):
    //    - Mic starts during loading phase, progress bar + detail + Cancel render cleanly,
    //    - Tapping Key('audio_loading_cancel_btn') aborts prep, stops mic & never starts playback.
    setInstrument(MusicTheory.instrumentVoice);
    AudioEngine.instance.resetPreparedCacheForTest();
    final sbGate = Completer<void>();
    AudioEngine.testPrepareHook = () => sbGate.future;
    await pumpAt(tester, kTablet, const SongbookScreen());
    final sbState = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
    sbState.setWaitMode(false);
    await tester.pump();
    AudioEngine.instance.clearEventLog();

    await tester.tap(find.byKey(const Key('songbook_play')));
    await tester.pump();
    expect(sbState.isPreparingAudio, isTrue);
    expect(sbState.isPlaying, isFalse);
    expect(MicPitchEngine.instance.isListening, isTrue,
        reason: 'mic starts during loading phase on mic-driven Tempo Songbook');
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('audio_loading_banner')),
        matching: find.byType(StorybookProgressBar),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('audio_loading_banner')),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
      reason: 'determinate progress bar replaces idle spinner',
    );
    expect(find.textContaining('Preparing audio'), findsOneWidget);
    expect(find.byKey(const Key('audio_loading_cancel_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('audio_loading_cancel_btn')));
    await tester.pump();
    expect(sbState.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(MicPitchEngine.instance.isListening, isFalse, reason: 'cancel stops pre-started mic');
    sbGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(sbState.isPlaying, isFalse, reason: 'cancelled Songbook prep never launches playback');
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    await tester.pumpAndSettle();

    // 2. PopStage (tablet 1280x800, PLAY WITH BAND): progress bar + 1-tap Cancel aborts cleanly.
    AudioEngine.instance.resetPreparedCacheForTest();
    final popGate = Completer<void>();
    AudioEngine.testPrepareHook = () => popGate.future;
    setInstrument(MusicTheory.instrumentVoice);
    final popKey = await _pumpPop(tester, kTablet);
    await tester.tap(find.byKey(const Key('pop_play')));
    await tester.pump();
    expect(popKey.currentState!.isPreparingAudio, isTrue);
    expect(MicPitchEngine.instance.isListening, isTrue,
        reason: 'mic starts during loading phase on mic-driven Pop Band');
    expect(
      find.descendant(
        of: find.byKey(const Key('audio_loading_banner')),
        matching: find.byType(StorybookProgressBar),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('audio_loading_cancel_btn')));
    await tester.pump();
    expect(popKey.currentState!.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(MicPitchEngine.instance.isListening, isFalse);
    popGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(popKey.currentState!.isPlaying, isFalse);
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    await tester.pumpAndSettle();

    // 3. Karaoke (tablet 1280x800, SING KARAOKE): mic warms during loading, Cancel aborts cleanly.
    AudioEngine.instance.resetPreparedCacheForTest();
    final karGate = Completer<void>();
    AudioEngine.testPrepareHook = () => karGate.future;
    final karKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kTablet, karKey);
    await tester.ensureVisible(find.byKey(const Key('karaoke_play_btn')));
    await tester.tap(find.byKey(const Key('karaoke_play_btn')));
    await tester.pump();
    expect(karKey.currentState!.isPreparingAudio, isTrue);
    expect(MicPitchEngine.instance.isListening, isTrue,
        reason: 'Karaoke starts MicPitchEngine during track caching');
    expect(
      find.descendant(
        of: find.byKey(const Key('audio_loading_banner')),
        matching: find.byType(StorybookProgressBar),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('audio_loading_cancel_btn')));
    await tester.pump();
    expect(karKey.currentState!.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(MicPitchEngine.instance.isListening, isFalse);
    karGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(karKey.currentState!.isPlaying, isFalse);
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    await _frames(tester, 3);
    await _unmount(tester);

    // 4. Duet (tablet 1280x800, START DUET with Voice P2): mic warms during loading, Cancel aborts cleanly.
    AudioEngine.instance.resetPreparedCacheForTest();
    final duetGate = Completer<void>();
    AudioEngine.testPrepareHook = () => duetGate.future;
    final duetKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, duetKey);
    duetKey.currentState!.setPlayerInstrument(2, MusicTheory.instrumentVoice);
    await tester.pump();
    await tester.tap(find.byKey(const Key('duet_play_btn')));
    await tester.pump();
    expect(duetKey.currentState!.isPreparingAudio, isTrue);
    expect(MicPitchEngine.instance.isListening, isTrue,
        reason: 'Duet starts MicPitchEngine during loading when a player is Voice');
    expect(
      find.descendant(
        of: find.byKey(const Key('audio_loading_banner')),
        matching: find.byType(StorybookProgressBar),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('audio_loading_cancel_btn')));
    await tester.pump();
    expect(duetKey.currentState!.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(MicPitchEngine.instance.isListening, isFalse);
    duetGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(duetKey.currentState!.isPlaying, isFalse);
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Full-track prepareTrack + playPreparedTrack caches WAV & replays instantaneously on all 4 screens',
      (tester) async {
    addTearDown(() {
      AudioEngine.testPrepareHook = null;
      AudioEngine.testTrackCacheStrict = false;
      AudioEngine.testSyncOffsetMsOverride = null;
      AudioEngine.instance.resetPreparedCacheForTest();
      MicPitchEngine.instance.stopListening();
    });

    Future<void> waitUntil(bool Function() pred) async {
      for (var i = 0; i < 60 && !pred(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
      }
    }

    AudioEngine.instance.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
    AudioEngine.testTrackCacheStrict = true;
    AudioEngine.instance.resetPreparedCacheForTest();

    // 1. Songbook: Hear Piece renders & caches full track WAV, then instant cached replay skips banner!
    setInstrument(MusicTheory.instrumentPiano);
    await pumpAt(tester, kTablet, const SongbookScreen());
    final sb = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
    AudioEngine.instance.clearEventLog();
    sb.toggleDemo();
    await tester.pump();
    expect(sb.isPreparingAudio, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
    await waitUntil(() => sb.isDemoPlaying);
    expect(sb.isPreparingAudio, isFalse);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'note'), isTrue);

    sb.stopSong();
    await tester.pump();
    expect(AudioEngine.instance.isTrackPlaying, isFalse);

    // Instant cached replay: starts synchronously with zero banner and zero extra cache entries!
    sb.toggleDemo();
    await tester.pump();
    expect(sb.isPreparingAudio, isFalse);
    expect(sb.isDemoPlaying, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    sb.stopSong();
    await tester.pump();

    // Tempo PLAY SONG also renders & caches backing track WAV (clicks + drums + bass) and replays instantly!
    sb.setWaitMode(false);
    await tester.pump();
    AudioEngine.instance.clearEventLog();
    sb.startSong();
    await tester.pump();
    await waitUntil(() => sb.isPlaying);
    expect(sb.isPreparingAudio, isFalse);
    expect(AudioEngine.instance.cachedTrackCount, 2);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'click'), isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'drum'), isTrue);
    sb.stopSong();
    await tester.pump();
    sb.startSong();
    await tester.pump();
    expect(sb.isPreparingAudio, isFalse);
    expect(sb.isPlaying, isTrue);
    expect(AudioEngine.instance.cachedTrackCount, 2);
    sb.stopSong();
    await tester.pumpAndSettle();

    // 2. Pop Band: Hear Piece caches full mix WAV & replays instantaneously.
    AudioEngine.instance.resetPreparedCacheForTest();
    final popKey = await _pumpPop(tester, kTablet);
    popKey.currentState!.selectSectionMode('verse');
    await tester.pump();
    AudioEngine.instance.clearEventLog();
    popKey.currentState!.startPreview();
    await tester.pump();
    await waitUntil(() => popKey.currentState!.isPreviewing);
    expect(popKey.currentState!.isPreparingAudio, isFalse);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'drum'), isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'note'), isTrue);
    popKey.currentState!.stopPopJam();
    await tester.pump();
    popKey.currentState!.startPreview();
    await tester.pump();
    expect(popKey.currentState!.isPreparingAudio, isFalse);
    expect(popKey.currentState!.isPreviewing, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    popKey.currentState!.stopPopJam();
    await tester.pumpAndSettle();

    // 3. Karaoke: SING KARAOKE caches full vocal + anchor track WAV & replays instantaneously.
    AudioEngine.instance.resetPreparedCacheForTest();
    final karKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kTablet, karKey);
    AudioEngine.instance.clearEventLog();
    karKey.currentState!.togglePlay();
    await tester.pump();
    await waitUntil(() => karKey.currentState!.isPlaying);
    expect(karKey.currentState!.isPreparingAudio, isFalse);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['timbre'] == 'voice'), isTrue);
    karKey.currentState!.stopKaraoke();
    await tester.pump();
    karKey.currentState!.togglePlay();
    await tester.pump();
    expect(karKey.currentState!.isPreparingAudio, isFalse);
    expect(karKey.currentState!.isPlaying, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    karKey.currentState!.stopKaraoke();
    await _frames(tester, 3);
    await _unmount(tester);

    // 4. Duet: Hear Piece caches full P1+P2+metronome track WAV & replays instantaneously.
    AudioEngine.instance.resetPreparedCacheForTest();
    final duetKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, duetKey);
    AudioEngine.instance.clearEventLog();
    duetKey.currentState!.startPreview();
    await tester.pump();
    await waitUntil(() => duetKey.currentState!.isPreviewing);
    expect(duetKey.currentState!.isPreparingAudio, isFalse);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);
    expect(AudioEngine.instance.eventLog.any((e) => e['premixed'] == true && e['type'] == 'note'), isTrue);
    duetKey.currentState!.stopDuet();
    await tester.pump();
    duetKey.currentState!.startPreview();
    await tester.pump();
    expect(duetKey.currentState!.isPreparingAudio, isFalse);
    expect(duetKey.currentState!.isPreviewing, isTrue);
    expect(find.byKey(const Key('audio_loading_banner')), findsNothing);
    expect(AudioEngine.instance.cachedTrackCount, 1);
    duetKey.currentState!.stopDuet();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('No catch-up audio blast when isTrackPlaying flips false before visual end on all 4 screens',
      (tester) async {
    addTearDown(() {
      AudioEngine.testPrepareHook = null;
      AudioEngine.testTrackCacheStrict = false;
      AudioEngine.testSyncOffsetMsOverride = null;
      AudioEngine.instance.resetPreparedCacheForTest();
      MicPitchEngine.instance.stopListening();
    });

    // Simulate Android 120 ms trailing latency window where native track EOF fires
    // while the visual playhead still has remaining frames before song end.
    AudioEngine.testSyncOffsetMsOverride = 120;

    // 1. PopStageScreen: active jam with backing band ON.
    //    Flipping isTrackPlaying -> false mid-song must NOT catch-up blast drums/bass/chords!
    _resetPopAppState(MusicTheory.instrumentPiano);
    final popKey = await _pumpPop(tester, kTablet);
    popKey.currentState!.startPopJam();
    await tester.pump();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(popKey.currentState!.isPlaying, isTrue);
    expect(popKey.currentState!.slotIndex, greaterThanOrEqualTo(0));
    expect(AudioEngine.instance.isTrackPlaying, isTrue);

    AudioEngine.instance.clearEventLog();
    AudioEngine.instance.stopTrack();
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      AudioEngine.instance.eventLog.where((e) => e['premixed'] != true),
      isEmpty,
      reason: 'PopStage must never blast live catch-up drums/bass/clicks when track finishes early',
    );
    popKey.currentState!.stopPopJam();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    // 2. SongbookScreen: Tempo mode with Band ON and Hands: RH (clicks/drums/bass/LH pre-mixed).
    setInstrument(MusicTheory.instrumentPiano);
    await pumpAt(tester, kTablet, const SongbookScreen());
    final sb = tester.state<SongbookScreenState>(find.byType(SongbookScreen));
    sb.selectSong('minuet_in_g');
    sb.setHandMode('rh');
    sb.setWaitMode(false);
    await tester.pump();
    sb.startSong();
    await tester.pump();
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(sb.isPlaying, isTrue);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);

    AudioEngine.instance.clearEventLog();
    AudioEngine.instance.stopTrack();
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      AudioEngine.instance.eventLog.where(
        (e) => e['type'] == 'click' || e['type'] == 'drum' || e['timbre'] == 'bass',
      ),
      isEmpty,
      reason: 'Songbook Tempo must not double-fire clicks/drums/bass after track EOF',
    );
    expect(
      AudioEngine.instance.eventLog.where(
        (e) => e['type'] == 'note' && ((e['midi'] as num?)?.toInt() ?? 99) < 60,
      ),
      isEmpty,
      reason: 'Songbook Tempo Hands: RH must not double-fire pre-mixed LH accompaniment after track EOF',
    );
    sb.stopSong();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    // 3. KaraokeScreen: active singing with Guide Voice ON.
    final karKey = GlobalKey<KaraokeScreenState>();
    await _pumpKaraoke(tester, _kTablet, karKey);
    karKey.currentState!.togglePlay();
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(karKey.currentState!.isPlaying, isTrue);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);

    AudioEngine.instance.clearEventLog();
    AudioEngine.instance.stopTrack();
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      AudioEngine.instance.eventLog.where((e) => e['premixed'] != true),
      isEmpty,
      reason: 'Karaoke must not re-fire live guide voice notes after track EOF',
    );
    karKey.currentState!.stopKaraoke();
    await _frames(tester, 3);
    await _unmount(tester);

    // 4. DuetScreen: active duet with Metronome ON.
    final duetKey = GlobalKey<DuetScreenState>();
    await pumpDuet(tester, kDuetTablet, duetKey);
    duetKey.currentState!.startDuet();
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(duetKey.currentState!.isPlaying, isTrue);
    expect(AudioEngine.instance.isTrackPlaying, isTrue);

    AudioEngine.instance.clearEventLog();
    AudioEngine.instance.stopTrack();
    expect(AudioEngine.instance.isTrackPlaying, isFalse);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      AudioEngine.instance.eventLog.where((e) => e['type'] == 'click'),
      isEmpty,
      reason: 'Duet must not double-fire live metronome/count-in clicks after track EOF',
    );
    duetKey.currentState!.stopDuet();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
