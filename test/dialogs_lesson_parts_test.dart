import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/songbook_catalog.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/lesson_summary_view.dart';
import 'package:mulingo/widgets/lesson_teach_card.dart';
import 'package:mulingo/widgets/onboarding_overlay.dart';
import 'package:mulingo/widgets/sheet_music_import_dialog.dart';
import 'package:mulingo/widgets/song_picker_dialog.dart';
import 'package:mulingo/widgets/staff_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);
const Map<String, Size> kSizes = {'mobile 360x740': kMobile, 'tablet 1280x800': kTablet};

Future<void> pumpAt(WidgetTester tester, Size size, Widget child, {bool scroll = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: scroll ? SingleChildScrollView(padding: const EdgeInsets.all(12), child: child) : child,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: 'missing $key');
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 50));
}

void resetAppState() {
  final app = AppState.instance;
  app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
  app.loadStateSync();
  AudioEngine.instance.clearEventLog();
}

Map<String, dynamic>? lastNoteEvent() {
  final notes = AudioEngine.instance.eventLog.where((e) => e['type'] == 'note').toList();
  return notes.isEmpty ? null : notes.last;
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    tmp = Directory.systemTemp.createTempSync('mulingo_dialogs_test');
    SheetMusicScanner.storageDirOverride = tmp.path;
  });

  tearDownAll(() {
    SheetMusicScanner.storageDirOverride = null;
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(resetAppState);

  // ---------------------------------------------------------------------------
  // LessonTeachCard
  // ---------------------------------------------------------------------------
  group('LessonTeachCard', () {
    const pianoCard = {
      'title': 'Read & Play Your First 5 Staff Notes (C - D - E - F - G)',
      'body': 'Watch how notes alternate Line → Space → Line → Space as they climb!',
      'concept': 'Staff Notes',
      'bullets': ['Lines & spaces alternate', 'Higher on the staff = higher pitch'],
      'time_signature': '4/4',
      'midis': [60, 62, 64, 65, 67],
      'timbre': 'piano',
    };

    for (final entry in kSizes.entries) {
      testWidgets('piano card: staff + clickable note pills, no overflow at ${entry.key}',
          (tester) async {
        var continued = 0;
        final key = GlobalKey<LessonTeachCardState>();
        await pumpAt(
          tester,
          entry.value,
          LessonTeachCard(
            key: key,
            teachCard: pianoCard,
            instrumentId: MusicTheory.instrumentPiano,
            onContinue: () => continued++,
          ),
          scroll: true,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('teach_staff')), findsOneWidget);
        expect(find.byType(StaffWidget), findsOneWidget);
        expect(find.text('C4'), findsOneWidget);
        expect(find.text('G4'), findsOneWidget);
        expect(key.currentState!.notePillMidis, [60, 62, 64, 65, 67]);

        await tapKey(tester, 'teach_note_pill_2');
        final ev = lastNoteEvent();
        expect(ev, isNotNull);
        expect(ev!['midi'], 64);
        expect(ev['timbre'], 'piano');
        expect(key.currentState!.isNotePillLit(2), isTrue);
        expect(key.currentState!.staffHighlightIndex, 2);
        await tester.pump(const Duration(milliseconds: 420));
        expect(key.currentState!.isNotePillLit(2), isFalse);
        expect(key.currentState!.staffHighlightIndex, -1);

        await tapKey(tester, 'teach_continue_btn');
        expect(continued, 1);
        expect(find.text(LessonTeachCard.continueLabel), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Voice (Singing) card hides the staff and plays voice timbre', (tester) async {
      final key = GlobalKey<LessonTeachCardState>();
      await pumpAt(
        tester,
        kMobile,
        LessonTeachCard(
          key: key,
          teachCard: const {
            'title': 'Sing Do – Re – Mi',
            'body': 'Glide gently up the first three steps.',
            'midis': [60, 62, 64],
          },
          instrumentId: MusicTheory.instrumentVoice,
        ),
        scroll: true,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('teach_staff')), findsNothing);
      expect(find.byType(StaffWidget), findsNothing);
      expect(find.byKey(const Key('teach_vocal_strip')), findsOneWidget);
      expect(key.currentState!.isVoiceOnly, isTrue);
      expect(find.text('Do · C4'), findsOneWidget);

      await tapKey(tester, 'teach_note_pill_1');
      final ev = lastNoteEvent();
      expect(ev!['midi'], 62);
      expect(ev['timbre'], 'voice');
      await tester.pump(const Duration(milliseconds: 420));
    });

    test('flat spelling helper', () {
      expect(LessonTeachCard.flatSpelling(70, 'A#4'), 'Bb4');
      expect(LessonTeachCard.flatSpelling(60, 'C4'), 'C4');
    });
  });

  // ---------------------------------------------------------------------------
  // LessonSummaryView
  // ---------------------------------------------------------------------------
  group('LessonSummaryView', () {
    const skills = [
      {'concept_id': 'note_c4', 'label': 'Reading C4 on the staff', 'strength': 0.82},
      {'concept_id': 'note_e4', 'label': 'E4', 'strength': 0.55},
      {'concept_id': 'rhythm_q', 'label': 'Quarter Notes', 'strength': 30},
    ];

    for (final entry in kSizes.entries) {
      testWidgets('skills chips + NEXT LESSON, no overflow at ${entry.key}', (tester) async {
        Map<String, dynamic>? nextTapped;
        var finished = 0;
        await pumpAt(
          tester,
          entry.value,
          LessonSummaryView(
            sessionTitle: 'Meet the Notes (Piano)',
            instrumentId: MusicTheory.instrumentPiano,
            accuracy: 0.92,
            stars: 3,
            xpEarned: 40,
            gemsEarned: 15,
            streak: 4,
            todayXp: 60,
            dailyXpGoal: 50,
            leveledUp: true,
            newBadges: const ['first_lesson', 'piano_pro'],
            practicedSkills: skills.map((e) => Map<String, dynamic>.from(e)).toList(),
            nextLesson: const {'id': 'basics_first_octave', 'title': 'Your First Octave'},
            onNextLesson: (l) => nextTapped = l,
            onFinish: () => finished++,
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(find.text(LessonSummaryView.skillsTitle), findsOneWidget);
        expect(find.byKey(const Key('summary_skill_chip_0')), findsOneWidget);
        expect(find.byKey(const Key('summary_skill_chip_2')), findsOneWidget);
        expect(find.textContaining('Quarter Notes · 30%'), findsOneWidget);
        expect(find.byKey(const Key('summary_goal_complete_pill')), findsOneWidget);
        expect(find.byKey(const Key('summary_star_filled_2')), findsOneWidget);
        expect(find.text('+40 XP'), findsOneWidget);
        expect(find.text('First Note!'), findsOneWidget);
        expect(find.textContaining('NEXT LESSON →'), findsOneWidget);

        await tapKey(tester, 'summary_next_btn');
        expect(nextTapped?['id'], 'basics_first_octave');
        await tapKey(tester, 'summary_back_btn');
        expect(finished, 1);
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      });
    }

    test('strength tiers & normalization', () {
      expect(LessonSummaryView.skillStrengthTier(0.8), 'strong');
      expect(LessonSummaryView.skillStrengthTier(0.5), 'fading');
      expect(LessonSummaryView.skillStrengthTier(0.2), 'review');
      expect(LessonSummaryView.normalizeStrength(75), 0.75);
      final res = LessonSummaryView.resolveSessionSkills([
        {'concept_id': 'a', 'label': 'A', 'strength': 0.2},
        {'concept_id': 'a', 'label': 'A', 'strength': 0.9},
      ], MusicTheory.instrumentPiano);
      expect(res.length, 1);
      expect(res.first['strength'], 0.9);
    });
  });

  // ---------------------------------------------------------------------------
  // SongPickerDialog
  // ---------------------------------------------------------------------------
  group('SongPickerDialog', () {
    final sakura = SongbookCatalog.songs
        .firstWhere((s) => '${s['title']}'.toLowerCase().contains('sakura'));
    final sakuraId = '${sakura['id']}';

    for (final entry in kSizes.entries) {
      testWidgets('live search filter + selection, no overflow at ${entry.key}', (tester) async {
        String? selected;
        final key = GlobalKey<SongPickerDialogState>();
        await pumpAt(
          tester,
          entry.value,
          SongPickerDialog(
            key: key,
            mode: SongPickerMode.songbook,
            currentId: '${SongbookCatalog.songs.first['id']}',
            onSelected: (id) => selected = id,
          ),
        );
        expect(tester.takeException(), isNull);
        final total = key.currentState!.visibleItems.length;
        expect(total, greaterThan(10));

        await tester.enterText(find.byKey(const Key('song_picker_search')), 'sakura');
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        final visible = key.currentState!.visibleItems;
        expect(visible.length, lessThan(total));
        expect(visible.map((e) => e.id), contains(sakuraId));
        expect(visible.every((e) => SongPickerDialog.matchesSearch(e, 'sakura')), isTrue);

        await tapKey(tester, 'song_picker_item_$sakuraId');
        expect(selected, sakuraId);

        await tester.enterText(find.byKey(const Key('song_picker_search')), 'zzzz-no-match');
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('song_picker_empty')), findsOneWidget);

        await tester.enterText(find.byKey(const Key('song_picker_search')), '');
        await tapKey(tester, 'song_picker_level_1');
        expect(key.currentState!.visibleItems.every((e) => e.level == 1), isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('world scales + show() returns the selected id', (tester) async {
      dynamic result = 'unset';
      await pumpAt(
        tester,
        kMobile,
        Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              key: const Key('open_picker'),
              onPressed: () async {
                result = await SongPickerDialog.showWorldScales(ctx, 'chinese_gong');
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open_picker')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text('Selected'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('song_picker_search')), 'japan');
      await tester.pump(const Duration(milliseconds: 50));
      await tapKey(tester, 'song_picker_item_japanese_hirajoshi');
      await tester.pump(const Duration(milliseconds: 300));
      expect(result, 'japanese_hirajoshi');
    });
  });

  // ---------------------------------------------------------------------------
  // SheetMusicImportDialog
  // ---------------------------------------------------------------------------
  group('SheetMusicImportDialog', () {
    for (final entry in kSizes.entries) {
      testWidgets('sample OMR scan, sample MusicXML, demo hum, no overflow at ${entry.key}',
          (tester) async {
        Map<String, dynamic>? saved;
        final key = GlobalKey<SheetMusicImportDialogState>();
        await pumpAt(
          tester,
          entry.value,
          SheetMusicImportDialog(key: key, onSongImported: (s) => saved = s),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('✨ AI Scan (Gemini)'), findsOneWidget);

        // --- Tab 1: Photo OMR sample scan ---
        await tapKey(tester, 'import_sample_sheet');
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        final st = key.currentState!;
        expect(st.scannedNotes, isNotEmpty);
        expect(
          st.scannedNotes.where((n) => (n['midi'] as num) >= 0).map((n) => n['midi']).toList(),
          SheetMusicImportDialog.sampleSheetMidis,
        );
        expect(find.textContaining('Detected'), findsOneWidget);
        expect(find.byKey(const Key('import_note_chip_0')), findsOneWidget);
        await tapKey(tester, 'import_note_chip_0');
        expect(tester.takeException(), isNull);

        // --- Tab 2: MusicXML sample parse ---
        await tapKey(tester, 'import_tab_file');
        expect(st.activeTab, SheetMusicImportDialog.tabFile);
        await tapKey(tester, 'import_sample_musicxml');
        expect(tester.takeException(), isNull);
        expect(st.importedFileSong, isNotEmpty);
        expect(st.fileRhCount, greaterThan(0));
        expect(st.fileLhCount, greaterThan(0));
        expect(find.textContaining('Key: '), findsWidgets);
        expect(find.byKey(const Key('import_file_rh_staff')), findsOneWidget);
        expect(find.byKey(const Key('import_file_lh_staff')), findsOneWidget);

        // --- Tab 3: Record Melody demo hum transcription ---
        await tapKey(tester, 'import_tab_record');
        expect(st.activeTab, SheetMusicImportDialog.tabRecord);
        await tapKey(tester, 'import_rec_demo_hum');
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(st.recordedSong, isNotEmpty);
        expect((st.recordedSong['notes'] as List), isNotEmpty);
        expect(find.textContaining('demo hum'), findsOneWidget);
        expect(find.byKey(const Key('import_rec_heard')), findsOneWidget);

        await tapKey(tester, 'import_save_recorded');
        expect(saved, isNotNull);
        expect(saved!['notes'], isNotEmpty);
        expect(saved!['region'], 'imported');
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('record start/stop with injected mic pitch transcribes', (tester) async {
      final key = GlobalKey<SheetMusicImportDialogState>();
      await pumpAt(tester, kMobile,
          SheetMusicImportDialog(key: key, initialTab: SheetMusicImportDialog.tabRecord));
      await tapKey(tester, 'import_rec_click'); // metronome off => no count-in
      await tapKey(tester, 'import_rec_record');
      expect(key.currentState!.isRecording, isTrue);
      await tapKey(tester, 'import_rec_record');
      expect(key.currentState!.isRecording, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  // ---------------------------------------------------------------------------
  // OnboardingOverlay
  // ---------------------------------------------------------------------------
  group('OnboardingOverlay', () {
    for (final entry in kSizes.entries) {
      testWidgets('2-step flow, Singing => Mic default, persists at ${entry.key}', (tester) async {
        String? completedWith;
        final key = GlobalKey<OnboardingOverlayState>();
        await pumpAt(
          tester,
          entry.value,
          OnboardingOverlay(key: key, onCompleted: (id) => completedWith = id),
        );
        expect(tester.takeException(), isNull);
        final st = key.currentState!;
        expect(st.currentStep, 1);
        expect(find.byKey(const Key('onboarding_step1')), findsOneWidget);
        for (final id in MusicTheory.instrumentOrder) {
          expect(find.byKey(Key('onboarding_inst_$id')), findsOneWidget, reason: id);
        }

        await tester.enterText(find.byKey(const Key('onboarding_name')), 'Maya');
        await tapKey(tester, 'onboarding_inst_${MusicTheory.instrumentPiano}');
        expect(st.selectedPracticeMode, AppState.practiceModeTouch);
        await tapKey(tester, 'onboarding_inst_${MusicTheory.instrumentVoice}');
        expect(st.selectedInstrument, MusicTheory.instrumentVoice);
        expect(st.selectedPracticeMode, AppState.practiceModeMic);
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'onboarding_primary');
        expect(st.currentStep, 2);
        expect(find.byKey(const Key('onboarding_step2')), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (final cid in AppState.companionIds) {
          expect(find.byKey(Key('onboarding_companion_$cid')), findsOneWidget, reason: cid);
        }
        expect(find.text('How will you practice?'), findsNothing);
        expect(find.text('3. How will you practice?'), findsOneWidget);
        expect(find.text('Real Instrument (Mic)'), findsOneWidget);

        await tapKey(tester, 'onboarding_companion_koda');
        await tapKey(tester, 'onboarding_goal_100');
        expect(st.selectedCompanion, 'koda');
        expect(st.selectedDailyGoal, 100);
        expect(tester.takeException(), isNull);

        await tapKey(tester, 'onboarding_primary');
        final app = AppState.instance;
        expect(completedWith, MusicTheory.instrumentVoice);
        expect(app.activeInstrument, MusicTheory.instrumentVoice);
        expect(app.companionId, 'koda');
        expect(app.dailyXpGoal, 100);
        expect(app.practiceInputMode, AppState.practiceModeMic);
        expect(app.isOnboardingCompleted, isTrue);
        expect(app.getActiveProfile()['name'], 'Maya');
        await tester.pump(const Duration(milliseconds: 300));
      });
    }

    testWidgets('skip marks onboarding completed; MIDI mode selectable', (tester) async {
      var skipped = 0;
      final key = GlobalKey<OnboardingOverlayState>();
      await pumpAt(tester, kMobile, OnboardingOverlay(key: key, onSkipped: () => skipped++));
      key.currentState!.setStep(2);
      await tester.pump(const Duration(milliseconds: 50));
      await tapKey(tester, 'onboarding_mode_${AppState.practiceModeMidi}');
      expect(key.currentState!.selectedPracticeMode, AppState.practiceModeMidi);
      await tapKey(tester, 'onboarding_skip');
      expect(skipped, 1);
      expect(AppState.instance.isOnboardingCompleted, isTrue);
      expect(tester.takeException(), isNull);
    });

    test('practice mode defaults per instrument', () {
      for (final id in ['voice', 'violin', 'cello', 'flute', 'dizi', 'trumpet']) {
        expect(OnboardingOverlay.defaultPracticeModeFor(id), AppState.practiceModeMic, reason: id);
      }
      for (final id in ['piano', 'guitar', 'ukulele']) {
        expect(OnboardingOverlay.defaultPracticeModeFor(id), AppState.practiceModeTouch, reason: id);
      }
    });
  });
}
