import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/avatar_badge_widget.dart';
import 'package:mulingo/widgets/celebration_particles.dart';
import 'package:mulingo/widgets/instrument_icon_widget.dart';
import 'package:mulingo/widgets/mascot_widget.dart';
import 'package:mulingo/widgets/nav_icon_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/rhythm_pad_widget.dart';
import 'package:mulingo/widgets/staff_widget.dart';
import 'package:mulingo/widgets/tone_coach_pill.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';

const Size kMobile = Size(360, 740);
const Size kTablet = Size(1280, 800);

Map<String, dynamic> voice(double midi, {double rms = 0.2}) => {
      'detected': true,
      'midi_float': midi,
      'full_name': MusicTheory.midiToFullName(midi.round()),
      'cents': (midi - midi.round()) * 100.0,
      'rms': rms,
    };

const Map<String, dynamic> silence = {
  'detected': false,
  'midi_float': -1.0,
  'full_name': '',
  'cents': 0.0,
  'rms': 0.0,
};

Future<void> pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

Future<void> pumpFrames(WidgetTester tester, int frames, {int ms = 16}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

List<Map<String, dynamic>> twinkleEvents() {
  const lyrics = ['Twin-', 'kle', 'twin-', 'kle', 'lit-', 'tle', 'star,'];
  const midis = [60, 60, 67, 67, 69, 69, 67];
  final out = <Map<String, dynamic>>[];
  double t = 1.0;
  for (int i = 0; i < midis.length; i++) {
    final d = i == midis.length - 1 ? 1.2 : 0.6;
    out.add({'start': t, 'duration': d, 'midi': midis[i], 'lyric': lyrics[i]});
    t += d;
  }
  return out;
}

Widget gallery({
  required VocalPitchLaneController siren,
  required VocalPitchLaneController karaoke,
  required PitchMeterController fullMeter,
  required PitchMeterController thinMeter,
  required GlobalKey<CelebrationParticlesState> confettiKey,
}) {
  return Stack(
    children: [
      SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in NavIconWidget.supportedIcons)
                  NavIconWidget(id, size: 24, filled: id == 'learn'),
                const NavIconWidget('streak', color: UITheme.orange),
                const NavIconWidget('xp', color: UITheme.yellow),
                const NavIconWidget('gems', color: UITheme.blue),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final a in AppState.avatars)
                  AvatarBadgeWidget(a['id'] as String, size: 46),
                const AvatarBadgeWidget('zed', size: 36),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in MusicTheory.instrumentOrder)
                  InstrumentIconWidget(id),
              ],
            ),
            const SizedBox(height: 8),
            const Row(
              children: [
                MascotWidget(companionId: 'bramble', tappable: false),
                MascotWidget(companionId: 'koda', mood: 'thinking', size: 64),
              ],
            ),
            const SizedBox(height: 8),
            const StaffWidget(
              midis: [62, 66, 69, -1, 74, 76, 73, 71],
              durations: [1, 0.5, 0.5, -1, 1.5, 0.5, 2, 4],
              keySignature: 'D',
              timeSignature: '3/4',
              highlightIndex: 2,
              completedCount: 1,
              showNoteNames: true,
              ties: [false, false, false, false, false, false, true],
            ),
            const SizedBox(height: 8),
            const StaffWidget(
              midis: [48, 55, 60, 64, 67, 72, 63, 58],
              durations: [2, 1, 1, 0.5, 0.5, 1, 1, 2],
              clef: 'grand',
              keySignature: 'Bb',
              timeSignature: '4/4',
              colorNotes: false,
              height: 220,
            ),
            const SizedBox(height: 8),
            const StaffWidget(rhythmSymbol: 'sharp_flat_natural'),
            const SizedBox(height: 8),
            VocalPitchLaneWidget(controller: siren),
            const SizedBox(height: 8),
            VocalPitchLaneWidget(controller: karaoke),
            const SizedBox(height: 8),
            VocalPitchLaneWidget(controller: karaoke, compactMode: true),
            const SizedBox(height: 8),
            PitchMeterWidget(controller: fullMeter),
            const SizedBox(height: 8),
            PitchMeterWidget(controller: thinMeter, thinMode: true),
            const SizedBox(height: 8),
            const ToneCoachPill(),
            const SizedBox(height: 6),
            ToneCoachPill(advice: ToneCoachPill.goodAdviceFor(MusicTheory.instrumentFlute)),
            const SizedBox(height: 6),
            ToneCoachPill(
              advice: ToneCoachPill.techniqueTipsFor(MusicTheory.instrumentViolin).first,
            ),
            const SizedBox(height: 8),
            const RhythmPadWidget(),
          ],
        ),
      ),
      Positioned.fill(child: CelebrationParticles(key: confettiKey, seed: 7)),
    ],
  );
}

void main() {
  setUpAll(() {
    AppState.instance.persistenceEnabled = false;
    AppState.instance.loadStateSync();
  });

  for (final entry in {'mobile 360x740': kMobile, 'tablet 1280x800': kTablet}.entries) {
    testWidgets('all core widgets render without overflow at ${entry.key}',
        (tester) async {
      final siren = VocalPitchLaneController()..configureSiren(60, 64, 60);
      final karaoke = VocalPitchLaneController()..configureKaraoke(twinkleEvents());
      final fullMeter = PitchMeterController(targetMidi: 67);
      final thinMeter = PitchMeterController(
        targetMidi: 60,
        instrumentId: MusicTheory.instrumentViolin,
      );
      final confettiKey = GlobalKey<CelebrationParticlesState>();
      addTearDown(siren.dispose);
      addTearDown(karaoke.dispose);
      addTearDown(fullMeter.dispose);
      addTearDown(thinMeter.dispose);

      await pumpAt(
        tester,
        entry.value,
        gallery(
          siren: siren,
          karaoke: karaoke,
          fullMeter: fullMeter,
          thinMeter: thinMeter,
          confettiKey: confettiKey,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Live frames: siren glide, karaoke singing, meters locked in tune.
      for (int i = 0; i < 20; i++) {
        siren.feedPitch(voice(60.0 + i * 0.2), 0.016);
        karaoke.setPlayheadTime(1.0 + i * 0.05);
        karaoke.feedPitch(voice(60.1), 0.016);
        fullMeter.feedPitch(voice(67.02));
        thinMeter.feedPitch(voice(59.6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      confettiKey.currentState!.burst();
      await pumpFrames(tester, 10);
      expect(tester.takeException(), isNull);

      // Silence: everything settles back to idle.
      siren.feedPitch(silence, 0.016);
      karaoke.feedPitch(silence, 0.016);
      fullMeter.feedPitch(silence);
      thinMeter.feedPitch(silence);
      await pumpFrames(tester, 150, ms: 20);
      expect(tester.takeException(), isNull);
      expect(confettiKey.currentState!.particleCount, 0);
      expect(confettiKey.currentState!.isAnimating, isFalse);
    });
  }

  group('NavIconWidget', () {
    test('resolves aliases and unknown ids', () {
      expect(NavIconWidget.resolve('streak'), 'flame');
      expect(NavIconWidget.resolve('sound_off'), 'mute');
      expect(NavIconWidget.resolve('GEMS'), 'gem');
      expect(NavIconWidget.resolve('nope'), 'learn');
      expect(NavIconWidget.supportedIcons.length, 23);
    });

    testWidgets('sizes to the requested square', (tester) async {
      await pumpAt(tester, kMobile, const Center(child: NavIconWidget('heart', size: 30)));
      expect(tester.getSize(find.byType(NavIconWidget)), const Size(30, 30));
    });
  });

  group('AvatarBadgeWidget', () {
    testWidgets('portrait companions use mascot art, emblems are vector', (tester) async {
      await pumpAt(
        tester,
        kMobile,
        const Row(children: [
          AvatarBadgeWidget('pip'),
          AvatarBadgeWidget('lulu'),
        ]),
      );
      expect(find.byType(Image), findsOneWidget);
      final img = tester.widget<Image>(find.byType(Image));
      expect((img.image as AssetImage).assetName, 'assets/mascot/pip_idle.png');
      expect(tester.getSize(find.byType(AvatarBadgeWidget).first), const Size(44, 44));
      expect(AvatarBadgeWidget.accentFor('ember'), const Color(0xFFD97E4A));
    });
  });

  group('MascotWidget', () {
    test('asset fallbacks resolve mood and companion defaults cleanly', () {
      expect(MascotWidget.assetFor('pip', 'oops'), 'assets/mascot/pip_thinking.png');
      expect(MascotWidget.assetFor('mochi', 'happy'), 'assets/mascot/mochi_idle.png');
      expect(MascotWidget.assetFor('ghost', 'singing'), 'assets/mascot/pip_singing.png');
    });

    testWidgets('tap cycles companions, persists to AppState, and sleeps at idle',
        (tester) async {
      AppState.instance.setCompanionId('pip');
      int changes = 0;
      await pumpAt(
        tester,
        kMobile,
        Center(child: MascotWidget(onCompanionChanged: () => changes++)),
      );
      final state = tester.state<MascotWidgetState>(find.byType(MascotWidget));
      expect(state.companion, 'pip');
      expect(state.isAnimating, isFalse, reason: 'idle mascot must not tick');

      await tester.tap(find.byType(MascotWidget));
      await tester.pump();
      expect(state.companion, 'bramble');
      expect(AppState.instance.companionId, 'bramble');
      expect(changes, 1);
      expect(state.isAnimating, isTrue, reason: 'tap hop animates briefly');

      await pumpFrames(tester, 80, ms: 25);
      expect(state.isAnimating, isFalse, reason: 'hop settles to zero idle frames');

      for (int i = 0; i < AppState.companionIds.length - 1; i++) {
        await tester.tap(find.byType(MascotWidget));
        await tester.pump();
      }
      expect(state.companion, 'pip', reason: 'cycles through all 6 and wraps');
      expect(changes, AppState.companionIds.length);
      await pumpFrames(tester, 80, ms: 25);
    });

    testWidgets('energetic moods animate continuously', (tester) async {
      await pumpAt(
        tester,
        kMobile,
        const Center(child: MascotWidget(companionId: 'sootie', mood: 'excited')),
      );
      final state = tester.state<MascotWidgetState>(find.byType(MascotWidget));
      await pumpFrames(tester, 60, ms: 25);
      expect(state.isAnimating, isTrue);
      final img = tester.widget<Image>(find.byType(Image));
      expect((img.image as AssetImage).assetName, 'assets/mascot/sootie_excited.png');
    });
  });

  group('InstrumentIconWidget', () {
    testWidgets('renders flag badges for all 10 instruments', (tester) async {
      await pumpAt(
        tester,
        kMobile,
        Wrap(children: [
          for (final id in MusicTheory.instrumentOrder) InstrumentIconWidget(id),
        ]),
      );
      expect(find.byType(InstrumentIconWidget), findsNWidgets(10));
      final s = tester.getSize(find.byType(InstrumentIconWidget).first);
      expect(s.height, 28);
      expect(s.width, closeTo(28 * 34 / 24, 0.01));
    });
  });

  group('StaffWidget', () {
    test('key signature engraving steps come from MusicTheory', () {
      expect(MusicTheory.getKeySignatureSteps('treble', 'D').length, 2);
      expect(MusicTheory.getKeySignatureSteps('bass', 'Eb').length, 3);
    });

    for (final entry in {'mobile': kMobile, 'tablet': kTablet}.entries) {
      testWidgets('treble key/time sig + grand staff paint cleanly (${entry.key})',
          (tester) async {
        await pumpAt(
          tester,
          entry.value,
          const Column(children: [
            StaffWidget(
              midis: [67, 69, 71, 72, 74, 79, 81, 84],
              durations: [0.5, 0.5, 1, 2, 0.5, 0.5, 1.5, 4],
              keySignature: 'G',
              timeSignature: '6/8',
              showNoteNames: true,
            ),
            StaffWidget(
              midis: [36, 43, 52, 60, 64, 67, 76, 88],
              clef: 'grand',
              keySignature: 'A',
              timeSignature: '4/4',
              height: 230,
            ),
            StaffWidget(midis: [41, 45, 48], clef: 'bass', keySignature: 'F'),
          ]),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(StaffWidget), findsNWidgets(3));
        expect(tester.getSize(find.byType(StaffWidget).at(1)).height, 230);
      });
    }

    testWidgets('tappable staff auditions the tapped note', (tester) async {
      final tapped = <int>[];
      await pumpAt(
        tester,
        kTablet,
        Center(
          child: SizedBox(
            width: 600,
            child: StaffWidget(
              midis: const [60, 64, 67, 72],
              tappable: true,
              onNoteTapped: (i, midi) => tapped.add(midi),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(StaffWidget));
      await tester.tapAt(Offset(box.right - 40, box.center.dy));
      await tester.pump();
      expect(tapped, isNotEmpty);
      expect([60, 64, 67, 72], contains(tapped.last));
    });
  });

  group('VocalPitchLaneWidget', () {
    testWidgets('siren glide advances Start -> Peak -> Home', (tester) async {
      final ctrl = VocalPitchLaneController()..configureSiren(60, 64, 60);
      addTearDown(ctrl.dispose);
      int locks = 0;
      bool done = false;
      ctrl.onTargetLocked = (_) => locks++;
      ctrl.onAllCompleted = () => done = true;
      await pumpAt(tester, kMobile, VocalPitchLaneWidget(controller: ctrl));
      expect(ctrl.isSirenMode, isTrue);
      expect(ctrl.sirenStage, 0);

      for (final m in [60.0, 61.0, 62.5, 64.0]) {
        ctrl.feedPitch(voice(m), 0.05);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ctrl.sirenStage, 2);
      for (final m in [63.0, 61.5, 60.0]) {
        ctrl.feedPitch(voice(m), 0.05);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ctrl.sirenStage, 3);
      expect(ctrl.completed, isTrue);
      expect(done, isTrue);
      expect(locks, 3);
      expect(ctrl.trail, isNotEmpty);
      await pumpFrames(tester, 60, ms: 20);
      expect(tester.takeException(), isNull);
    });

    testWidgets('target melody mode locks notes after holding pitch', (tester) async {
      final ctrl = VocalPitchLaneController()
        ..configureTargets([60, 62, 64], lyrics: ['Do', 'Re', 'Mi']);
      addTearDown(ctrl.dispose);
      await pumpAt(tester, kTablet, VocalPitchLaneWidget(controller: ctrl));
      expect(ctrl.activeTargetMidi, 60);
      for (int i = 0; i < 12; i++) {
        ctrl.feedPitch(voice(60.05), 0.1);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ctrl.currentStep, greaterThanOrEqualTo(1));
      ctrl.feedPitch(voice(58.0), 0.05);
      await tester.pump();
      expect(ctrl.statusText, contains('▲'));
      ctrl.clearTrail();
      ctrl.feedPitch(silence, 0.05);
      await pumpFrames(tester, 60, ms: 20);
      expect(tester.takeException(), isNull);
    });

    testWidgets('karaoke mode renders scrolling bars with NOW playhead', (tester) async {
      final ctrl = VocalPitchLaneController()..configureKaraoke(twinkleEvents());
      addTearDown(ctrl.dispose);
      await pumpAt(tester, kTablet, VocalPitchLaneWidget(controller: ctrl));
      expect(ctrl.isKaraokeMode, isTrue);
      ctrl.setPlayheadTime(1.2);
      ctrl.feedPitch(voice(60.0), 0.016);
      await tester.pump();
      expect(ctrl.activeTargetMidi, 60);
      ctrl.setPlayheadTime(2.4);
      ctrl.feedPitch(voice(67.0), 0.016);
      await tester.pump();
      expect(ctrl.activeTargetMidi, 67);
      ctrl.feedPitch(silence, 0.016);
      await pumpFrames(tester, 60, ms: 20);
      expect(tester.takeException(), isNull);
    });
  });

  group('PitchMeterWidget', () {
    for (final thin in [false, true]) {
      for (final entry in {'mobile': kMobile, 'tablet': kTablet}.entries) {
        testWidgets('${thin ? 'thin' : 'full'} mode at ${entry.key}', (tester) async {
          final ctrl = PitchMeterController(targetMidi: 67);
          addTearDown(ctrl.dispose);
          await pumpAt(
            tester,
            entry.value,
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                PitchMeterWidget(controller: ctrl, thinMode: thin),
              ]),
            ),
          );
          expect(tester.getSize(find.byType(PitchMeterWidget)).height, thin ? 54 : 118);
          expect(ctrl.statusLabel, 'READY');

          ctrl.feedPitch(voice(67.03));
          await pumpFrames(tester, 20);
          expect(ctrl.detected, isTrue);
          expect(ctrl.statusLabel, contains('IN TUNE'));
          expect(ctrl.headline, contains('IN TUNE'));

          ctrl.feedPitch(voice(66.4));
          await pumpFrames(tester, 20);
          expect(ctrl.statusLabel, contains('▲'));
          expect(ctrl.rawCents, lessThan(0));

          ctrl.setToneAdvice(badge: 'EASY BREATH', tip: 'Drop the jaw.', color: UITheme.orange);
          ctrl.feedPitch(silence);
          await pumpFrames(tester, 60, ms: 20);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('ToneCoachPill', () {
    test('controller debounces hints, shows warns instantly, clears on good tone', () {
      final c = ToneCoachController();
      final tips = ToneCoachPill.techniqueTipsFor(MusicTheory.instrumentCello);
      final warn = tips.firstWhere((t) => t.isStrong);
      final hint = tips.firstWhere((t) => t.severity == 'hint');
      expect(c.advice.isIdle, isTrue);
      c.feedAdvice(hint);
      expect(c.advice.isIdle, isTrue, reason: 'single hint frame is debounced');
      c.feedAdvice(hint);
      expect(c.advice.badge, hint.badge);
      c.feedAdvice(warn);
      expect(c.advice.badge, 'LIGHTER BOW');
      final good = ToneCoachPill.goodAdviceFor(MusicTheory.instrumentCello);
      c.feedAdvice(good);
      c.feedAdvice(good);
      expect(c.isIssueActive, isTrue);
      c.feedAdvice(good);
      expect(c.isIssueActive, isFalse);
      expect(c.advice.badge, 'CLEAR TONE');
      c.dispose();
    });

    testWidgets('pill renders badge + tip and follows controller', (tester) async {
      final c = ToneCoachController();
      addTearDown(c.dispose);
      await pumpAt(tester, kMobile, ToneCoachPill(controller: c));
      expect(find.text('TONE COACH'), findsOneWidget);
      c.feedAdvice(ToneCoachPill.techniqueTipsFor(MusicTheory.instrumentFlute).first);
      await tester.pump();
      expect(find.text('SOFTER AIR'), findsOneWidget);
      expect(ToneCoachPill.goodAdviceFor(MusicTheory.instrumentDizi).badge, 'WARM AIR');
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  group('CelebrationParticles', () {
    testWidgets('ticks only during an active burst', (tester) async {
      final ctrl = CelebrationController();
      addTearDown(ctrl.dispose);
      final key = GlobalKey<CelebrationParticlesState>();
      await pumpAt(
        tester,
        kMobile,
        Stack(children: [
          Positioned.fill(child: CelebrationParticles(key: key, controller: ctrl, seed: 3)),
        ]),
      );
      final state = key.currentState!;
      expect(state.isAnimating, isFalse);
      expect(state.particleCount, 0);
      ctrl.burst(count: 24);
      await tester.pump();
      expect(state.particleCount, 24);
      expect(state.isAnimating, isTrue);
      await pumpFrames(tester, 50, ms: 50);
      expect(state.particleCount, 0);
      expect(state.isAnimating, isFalse);
    });
  });

  group('RhythmPadWidget', () {
    test('judges PERFECT / GOOD / EARLY / LATE', () {
      expect(RhythmPadWidget.judge(0.05), 'PERFECT');
      expect(RhythmPadWidget.judge(-0.25), 'GOOD');
      expect(RhythmPadWidget.judge(-0.5), 'EARLY');
      expect(RhythmPadWidget.judge(0.5), 'LATE');
    });

    testWidgets('count-in, tap on beat, and finish callback', (tester) async {
      bool? passed;
      int clicks = 0;
      int taps = 0;
      await pumpAt(
        tester,
        kMobile,
        Padding(
          padding: const EdgeInsets.all(12),
          child: RhythmPadWidget(
            bpm: 120,
            beats: const [0, 1, 2, 3],
            onClick: (_) => clicks++,
            onTap: () => taps++,
            onPatternFinished: (p, h, t) => passed = p,
          ),
        ),
      );
      final state = tester.state<RhythmPadWidgetState>(find.byType(RhythmPadWidget));
      expect(state.isAnimating, isFalse);
      await tester.tap(find.text('START BEAT'));
      await tester.pump();
      expect(state.isRunning, isTrue);

      // Tap each target beat as the playhead reaches it.
      for (final target in [0.0, 1.0, 2.0, 3.0]) {
        int guard = 0;
        while (state.elapsedBeats < target - 0.02 && guard++ < 400) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        state.tap();
        await tester.pump();
        expect(['PERFECT', 'GOOD'], contains(state.lastVerdict));
      }
      await pumpFrames(tester, 120, ms: 20);
      expect(state.isRunning, isFalse);
      expect(state.hits, 4);
      expect(passed, isTrue);
      expect(clicks, greaterThanOrEqualTo(8));
      expect(taps, 4);
      expect(state.isAnimating, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
