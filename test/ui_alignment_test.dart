import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/screens/karaoke_screen.dart';
import 'package:mulingo/screens/profile_screen.dart';
import 'package:mulingo/screens/sight_reading_sprint_screen.dart';
import 'package:mulingo/screens/songbook_screen.dart';
import 'package:mulingo/screens/theory_screen.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/staff_widget.dart';

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      home: Scaffold(backgroundColor: UITheme.bgMain, body: child),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
    final quicksand = FontLoader('Quicksand')
      ..addFont(File('assets/fonts/Quicksand-Medium.ttf').readAsBytes().then((b) => ByteData.sublistView(b)))
      ..addFont(File('assets/fonts/Quicksand-Bold.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    await quicksand.load();
    final lato = FontLoader('Lato')
      ..addFont(File('assets/fonts/Lato-Regular.ttf').readAsBytes().then((b) => ByteData.sublistView(b)))
      ..addFont(File('assets/fonts/Lato-Bold.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    await lato.load();
  });

  setUp(() async {
    final app = AppState.instance;
    app.persistenceEnabled = false;
    app.data = {
      'version': AppState.saveVersion,
      'active_profile_id': '',
      'profiles': <Map<String, dynamic>>[],
    };
    app.loadStateSync();
    app.setProfileName('Maya');
    app.setActiveInstrument(MusicTheory.instrumentPiano);
    app.setOnboardingCompleted(true);
    await MicPitchEngine.instance.stopListening();
  });

  tearDown(() async {
    await MicPitchEngine.instance.stopListening();
  });

  group('Storybook primitive alignment & sizing invariants', () {
    testWidgets('non-expanded buttons, pills, and dropdowns stay compact inside Wrap', (tester) async {
      await _pumpAt(
        tester,
        const Size(1280, 800),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StorybookButton(
                key: const Key('b_primary'),
                label: 'Play',
                height: 44,
                onPressed: () {},
              ),
              StorybookOutlineButton(
                key: const Key('b_outline'),
                label: 'Skip',
                height: 44,
                onPressed: () {},
              ),
              StorybookSoftButton(
                key: const Key('b_soft'),
                label: 'Hear',
                height: 44,
                onPressed: () {},
              ),
              StorybookSegmentedButton(
                key: const Key('b_seg'),
                label: 'All Levels',
                active: true,
                height: 44,
                onPressed: () {},
              ),
              const StorybookPill(
                key: Key('b_pill'),
                text: '7 / 10 active',
                backgroundColor: UITheme.purpleTint,
                textColor: UITheme.purpleShadow,
              ),
              StorybookDropdown<String>(
                key: const Key('b_drop'),
                value: 'a',
                height: 44,
                items: const [
                  DropdownMenuItem(value: 'a', child: Text('Key: C')),
                ],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );

      for (final k in const ['b_primary', 'b_outline', 'b_soft', 'b_seg', 'b_pill', 'b_drop']) {
        final rect = tester.getRect(find.byKey(Key(k)));
        expect(rect.width, lessThan(240.0), reason: '$k must stay compact inside Wrap (got ${rect.width})');
      }

      // All 5 height=44 controls must share identical rendered outer height (44.0 +/- 0.5).
      final heights = [
        for (final k in const ['b_primary', 'b_outline', 'b_soft', 'b_seg', 'b_drop'])
          tester.getRect(find.byKey(Key(k))).height,
      ];
      for (var i = 0; i < heights.length; i++) {
        expect(heights[i], closeTo(44.0, 0.5), reason: 'control #$i height should be 44.0');
      }
    });

    testWidgets('icon-only buttons center their icon dead-center with zero label spacer', (tester) async {
      await _pumpAt(
        tester,
        const Size(400, 300),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 46,
                child: StorybookSoftButton(
                  key: const Key('icon_soft'),
                  label: '',
                  height: 46,
                  padding: EdgeInsets.zero,
                  leading: const Icon(Icons.close_rounded, key: Key('icon_soft_glyph'), size: 22),
                  onPressed: () {},
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 46,
                child: StorybookOutlineButton(
                  key: const Key('icon_outline'),
                  label: '',
                  height: 46,
                  padding: EdgeInsets.zero,
                  leading: const Icon(Icons.close_rounded, key: Key('icon_outline_glyph'), size: 22),
                  onPressed: () {},
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 46,
                child: StorybookButton(
                  key: const Key('icon_primary'),
                  label: '',
                  height: 46,
                  padding: EdgeInsets.zero,
                  leading: const Icon(Icons.close_rounded, key: Key('icon_primary_glyph'), size: 22),
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
      );

      for (final prefix in const ['icon_soft', 'icon_outline', 'icon_primary']) {
        final btnRect = tester.getRect(find.byKey(Key(prefix)));
        final iconRect = tester.getRect(find.byKey(Key('${prefix}_glyph')));
        expect(
          (iconRect.center.dx - btnRect.center.dx).abs(),
          lessThanOrEqualTo(0.6),
          reason: '$prefix icon must be horizontally dead-center',
        );
      }
    });

    testWidgets('StorybookPill centers its text horizontally inside a fixed minWidth box', (tester) async {
      await _pumpAt(
        tester,
        const Size(400, 200),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64),
            child: const StorybookPill(
              key: Key('lv_pill'),
              text: 'Lv 1',
              backgroundColor: UITheme.green,
            ),
          ),
        ),
      );

      final pillRect = tester.getRect(find.byKey(const Key('lv_pill')));
      final textRect = tester.getRect(find.text('Lv 1'));
      expect(pillRect.width, greaterThanOrEqualTo(64.0));
      expect((textRect.center.dx - pillRect.center.dx).abs(), lessThanOrEqualTo(1.0));
    });

    testWidgets('StaffWidget fits high ledger-line notes (D6) and clef captions cleanly', (tester) async {
      await _pumpAt(
        tester,
        const Size(360, 740),
        const Column(
          children: [
            StaffWidget(
              key: Key('staff_high_treble'),
              midis: [62, 64, 66, 69, 71, 86],
              clef: 'treble',
              keySignature: 'D',
              height: 112,
            ),
            StaffWidget(
              key: Key('staff_grand'),
              midis: [48, 60, 72, 84],
              clef: 'grand',
              height: 148,
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byKey(const Key('staff_high_treble'))).height, 112.0);
      expect(tester.getRect(find.byKey(const Key('staff_grand'))).height, 148.0);
    });
  });

  group('Screen-level sibling height & alignment checks', () {
    testWidgets('Songbook mobile buttons share identical row heights', (tester) async {
      await _pumpAt(
        tester,
        const Size(360, 740),
        const Padding(padding: EdgeInsets.all(8), child: SongbookScreen()),
      );
      final chooseRect = tester.getRect(find.byKey(const Key('songbook_choose')));
      final optionsRect = tester.getRect(find.byKey(const Key('songbook_options')));
      final playRect = tester.getRect(find.byKey(const Key('songbook_play')));
      final demoRect = tester.getRect(find.byKey(const Key('songbook_demo')));

      expect((chooseRect.height - optionsRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((playRect.height - demoRect.height).abs(), lessThanOrEqualTo(1.0));
    });

    testWidgets('Karaoke desktop transport controls & header row share identical heights', (tester) async {
      await _pumpAt(
        tester,
        const Size(1280, 800),
        const Padding(padding: EdgeInsets.all(8), child: KaraokeScreen()),
      );
      final playRect = tester.getRect(find.byKey(const Key('karaoke_play_btn')));
      final previewRect = tester.getRect(find.byKey(const Key('karaoke_preview_btn')));
      final speedRect = tester.getRect(find.byKey(const Key('karaoke_speed_btn')));
      final importRect = tester.getRect(find.byKey(const Key('karaoke_import_toggle')));
      final ddBoxFinder = find
          .ancestor(
            of: find.byKey(const Key('karaoke_song_dropdown')),
            matching: find.byType(Container),
          )
          .first;
      final ddRect = tester.getRect(ddBoxFinder);

      expect((playRect.height - previewRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((playRect.height - speedRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((importRect.height - ddRect.height).abs(), lessThanOrEqualTo(1.0));
    });

    testWidgets('Theory Composer title field matches Save & Songbook button height', (tester) async {
      await _pumpAt(
        tester,
        const Size(1280, 800),
        const Padding(padding: EdgeInsets.all(8), child: TheoryScreen()),
      );
      final inputRect = tester.getRect(find.byKey(const Key('composer_title_input')));
      final saveRect = tester.getRect(find.byKey(const Key('composer_save_btn')));
      final songbookRect = tester.getRect(find.byKey(const Key('composer_songbook_btn')));

      expect((inputRect.height - saveRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((saveRect.height - songbookRect.height).abs(), lessThanOrEqualTo(1.0));
    });

    testWidgets('Sight-Reading Sprint mobile tools row aligns segmented tray to Hear & Mic', (tester) async {
      final spKey = GlobalKey<SightReadingSprintScreenState>();
      await _pumpAt(
        tester,
        const Size(360, 740),
        Padding(padding: const EdgeInsets.all(8), child: SightReadingSprintScreen(key: spKey)),
      );
      spKey.currentState!.startSprint();
      await tester.pump(const Duration(milliseconds: 50));

      final hearRect = tester.getRect(find.byKey(const Key('sprint_hear_btn')));
      final micRect = tester.getRect(find.byKey(const Key('sprint_mic_btn')));
      final segRect = tester.getRect(find.byKey(const Key('sprint_input_segmented')));

      expect((hearRect.height - micRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((hearRect.height - segRect.height).abs(), lessThanOrEqualTo(1.0));

      spKey.currentState!.stopSprint();
      await tester.pump();
    });

    testWidgets('ProfileScreen sibling option buttons, rename input, and pills align cleanly', (tester) async {
      await _pumpAt(
        tester,
        const Size(1280, 800),
        ProfileScreen(onClose: () {}),
      );
      final autoRect = tester.getRect(find.byKey(const Key('ui_scale_btn_auto')));
      final largeRect = tester.getRect(find.byKey(const Key('ui_scale_btn_large')));
      final renameRect = tester.getRect(find.byKey(const Key('rename_profile_input')));
      final saveRect = tester.getRect(find.byKey(const Key('rename_profile_btn')));
      final enabledPillRect = tester.getRect(find.byKey(const Key('profile_enabled_inst_pill')));

      expect((autoRect.height - largeRect.height).abs(), lessThanOrEqualTo(1.0));
      expect((renameRect.height - saveRect.height).abs(), lessThanOrEqualTo(1.0));
      expect(enabledPillRect.width, lessThan(200.0));
    });
  });
}
