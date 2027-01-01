import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/dsp/yin_detector.dart';
import 'package:mulingo/screens/lesson_session_screen.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/mic_status_pill.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';

Float64List _sine(double freq, {int n = 2048, int sr = 44100, double amp = 0.5}) {
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    out[i] = amp * math.sin(2 * math.pi * freq * i / sr);
  }
  return out;
}

double _cents(double a, double b) => 1200.0 * math.log(a / b) / math.ln2;

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pump();
}

void main() {
  final mic = MicPitchEngine.instance;

  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() async {
    final app = AppState.instance;
    app.data = {'version': AppState.saveVersion, 'active_profile_id': '', 'profiles': <Map<String, dynamic>>[]};
    app.loadStateSync();
    AudioEngine.instance.clearEventLog();
    mic.testPermissionCheck = null;
    mic.testStreamFactory = null;
    mic.testStopHook = null;
    await mic.stopListening();
    mic.clearSuppression();
    mic.resetSmoothing();
  });

  tearDown(() async {
    mic.testPermissionCheck = null;
    mic.testStreamFactory = null;
    mic.testStopHook = null;
    await mic.stopListening();
    mic.clearSuppression();
  });

  group('MicPitchEngine reliability & lifecycle', () {
    test('permission denial resets isListening so retry succeeds', () async {
      var allow = false;
      final ctrl = StreamController<Uint8List>();
      addTearDown(ctrl.close);

      mic.testPermissionCheck = () async => allow;
      mic.testStreamFactory = (_) async => ctrl.stream;

      final first = await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      expect(first, isFalse);
      expect(mic.isListening, isFalse, reason: 'failed start must NOT leave _listening stuck true');
      expect(mic.isMicAvailable, isFalse);
      expect(mic.lastError, contains('permission'));

      allow = true;
      final second = await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      expect(second, isTrue);
      expect(mic.isListening, isTrue);
      expect(mic.isMicAvailable, isTrue);
      expect(mic.lastError, isEmpty);
    });

    test('rapid stopListening -> startListening serializes stop before new stream', () async {
      final events = <String>[];
      final ctrl1 = StreamController<Uint8List>();
      final ctrl2 = StreamController<Uint8List>();
      addTearDown(ctrl1.close);
      addTearDown(ctrl2.close);
      var openIdx = 0;

      mic.testPermissionCheck = () async => true;
      mic.testStreamFactory = (_) async {
        openIdx++;
        events.add('start_$openIdx');
        return openIdx == 1 ? ctrl1.stream : ctrl2.stream;
      };
      mic.testStopHook = () async {
        events.add('stop_begin');
        // Simulate async hardware recorder.stop() latency.
        await Future<void>.delayed(const Duration(milliseconds: 25));
        events.add('stop_end');
      };

      expect(await mic.startListening(instrumentId: MusicTheory.instrumentDizi), isTrue);
      // Mirror LessonSessionScreen._showExercise(): fire stop then start back-to-back.
      final stopFut = mic.stopListening();
      final restartFut = mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      await Future.wait([stopFut, restartFut]);

      expect(events, ['start_1', 'stop_begin', 'stop_end', 'start_2']);
      expect(mic.isListening, isTrue);
      expect(mic.isMicAvailable, isTrue);
    });

    test('unexpected stream close resets state and surfaces retryable error', () async {
      final ctrl1 = StreamController<Uint8List>();
      final ctrl2 = StreamController<Uint8List>();
      addTearDown(ctrl2.close);
      var n = 0;

      mic.testPermissionCheck = () async => true;
      mic.testStreamFactory = (_) async => (++n == 1 ? ctrl1.stream : ctrl2.stream);

      expect(await mic.startListening(instrumentId: MusicTheory.instrumentDizi), isTrue);
      await ctrl1.close();
      await Future<void>.delayed(Duration.zero);

      expect(mic.isListening, isFalse);
      expect(mic.isMicAvailable, isFalse);
      expect(mic.lastError, contains('Retry Mic'));

      expect(await mic.startListening(instrumentId: MusicTheory.instrumentDizi), isTrue);
      expect(mic.isListening, isTrue);
      expect(mic.isMicAvailable, isTrue);
    });

    test('stopListening clears stale suppression', () async {
      await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      mic.suppressForMs(4000);
      expect(mic.isSuppressed, isTrue);
      await mic.stopListening();
      expect(mic.isSuppressed, isFalse);
      expect(mic.suppressionRemainingMs, 0);
    });
  });

  group('Dizi high-register & quiet-mic YIN accuracy', () {
    for (final entry in {
      'A4': 440.0,
      'D5': 587.33,
      'G5': 783.99,
      'D6': 1174.66,
      'A6': 1760.0,
    }.entries) {
      test('detects Dizi ${entry.key} (${entry.value} Hz) accurately', () {
        final res = MicPitchEngine.analyzeDsp(
          _sine(entry.value, amp: 0.35),
          44100,
          minFreq: 70.0,
          maxFreq: 2400.0,
        );
        final yin = res['yin'] as Map<String, dynamic>;
        expect(yin['detected'], isTrue);
        expect(_cents((yin['frequency'] as num).toDouble(), entry.value).abs(), lessThan(6.0));
      });
    }

    test('detects gentle acoustic mic level (rms ~0.011)', () {
      // amp = 0.016 -> rms = 0.016 / sqrt(2) ~= 0.0113
      final res = MicPitchEngine.analyzeDsp(
        _sine(587.33, amp: 0.016),
        44100,
        minFreq: 70.0,
        maxFreq: 2400.0,
      );
      final yin = res['yin'] as Map<String, dynamic>;
      expect(yin['detected'], isTrue);
      expect(YinDetector.computeRms(_sine(587.33, amp: 0.016)), greaterThan(0.008));
    });
  });

  group('MicStatusPill widget', () {
    testWidgets('shows live listening, heard note, and zero PitchMeterWidget on phone & tablet',
        (tester) async {
      await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      for (final sz in const [Size(360, 740), Size(1280, 800)]) {
        await _pumpAt(
          tester,
          sz,
          Padding(
            padding: const EdgeInsets.all(8),
            child: MicStatusPill(
              instrumentId: MusicTheory.instrumentDizi,
              targetLabel: 'D5',
              holdProgress: 0.5,
              compact: sz.width < 560,
            ),
          ),
        );
        expect(find.byKey(const Key('mic_status_listening')), findsOneWidget);
        expect(find.byType(PitchMeterWidget), findsNothing);

        mic.injectSimulatedPitch(587.33);
        await tester.pump();
        expect(find.textContaining('D5'), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Play Now skips demo suppression immediately', (tester) async {
      await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      mic.suppressForMs(4000);
      await _pumpAt(
        tester,
        const Size(360, 740),
        const Padding(
          padding: EdgeInsets.all(8),
          child: MicStatusPill(
            instrumentId: MusicTheory.instrumentDizi,
            targetLabel: 'D5',
            compact: true,
          ),
        ),
      );
      expect(find.byKey(const Key('mic_status_suppressed')), findsOneWidget);
      expect(find.byKey(const Key('mic_skip_demo_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mic_skip_demo_btn')));
      await tester.pump();
      expect(mic.isSuppressed, isFalse);
      expect(find.byKey(const Key('mic_status_listening')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows Retry Mic on permission failure and recovers on tap', (tester) async {
      var allow = false;
      final ctrl = StreamController<Uint8List>();
      addTearDown(ctrl.close);
      mic.testPermissionCheck = () async => allow;
      mic.testStreamFactory = (_) async => ctrl.stream;

      await mic.startListening(instrumentId: MusicTheory.instrumentDizi);
      await _pumpAt(
        tester,
        const Size(360, 740),
        const Padding(
          padding: EdgeInsets.all(8),
          child: MicStatusPill(
            instrumentId: MusicTheory.instrumentDizi,
            targetLabel: 'D5',
            compact: true,
          ),
        ),
      );
      expect(find.byKey(const Key('mic_status_error')), findsOneWidget);
      expect(find.text('Retry Mic'), findsOneWidget);

      allow = true;
      await tester.tap(find.byKey(const Key('mic_enable_btn')));
      await tester.pumpAndSettle();
      expect(mic.isListening, isTrue);
      expect(find.byKey(const Key('mic_status_listening')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dizi lesson mic listening end-to-end', () {
    testWidgets('shows MicStatusPill, Play Now skips demo gate, and D5/E5 lock cleanly',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentDizi);
      final ex = <String, dynamic>{
        'type': 'wind_brass_play',
        'instrument_id': MusicTheory.instrumentDizi,
        'timbre': 'dizi',
        'key_signature': 'D',
        'target_midis': const [74, 76],
        'prompt': 'Play D5 then E5 on your Dizi!',
      };
      await _pumpAt(
        tester,
        const Size(360, 740),
        LessonSessionScreen(
          lesson: const {'id': 'dizi_mic_test', 'title': 'Dizi Mic Check', 'xp': 30, 'gems': 10},
          instrumentId: MusicTheory.instrumentDizi,
          exercisesOverride: [ex],
        ),
      );
      // Wait past the 220ms auto-prompt timer so prompt audio gates the mic.
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byType(PitchMeterWidget), findsNothing,
          reason: 'Set-pitch Dizi must obey 3-tier policy (no PitchMeterWidget)');
      expect(find.byKey(const Key('mic_status_suppressed')), findsOneWidget);

      // Tap Play Now -> immediately cancels demo gate and starts listening!
      await tester.tap(find.byKey(const Key('mic_skip_demo_btn')));
      await tester.pump();
      expect(find.byKey(const Key('mic_status_listening')), findsOneWidget);

      // Play slightly sharp D5 (+38 cents — within new 45c Dizi tolerance) for 6 frames (0.30s).
      final d5Sharp = MusicTheory.midiToFreq(74.38);
      for (var i = 0; i < 6; i++) {
        mic.injectSimulatedPitch(d5Sharp);
        await tester.pump(const Duration(milliseconds: 50));
      }
      // Should advance to E5 (76) and lock on 6 frames of E5!
      final e5Freq = MusicTheory.midiToFreq(76.0);
      for (var i = 0; i < 6; i++) {
        mic.injectSimulatedPitch(e5Freq);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const Key('lesson_feedback_panel')), findsOneWidget);
      expect(find.textContaining('Superb tone'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('VocalPitchLaneWidget cursor progress tracking', () {
    testWidgets('target-bar melody cursor tracks active bar left-to-right instead of pinning right',
        (tester) async {
      final ctrl = VocalPitchLaneController()
        ..configureTargets([60, 62, 64, 67], holdSec: 0.5, lyrics: ['Do', 'Re', 'Mi', 'Sol']);
      addTearDown(ctrl.dispose);

      await _pumpAt(tester, const Size(1000, 300), VocalPitchLaneWidget(controller: ctrl));

      // Step 0 start: cursor MUST be on the leftmost bar (well left of 0.25, NOT pinned at 0.78!).
      final xStep0Start = ctrl.cursorNormalizedX();
      expect(xStep0Start, lessThan(0.10));

      // Sing C4 halfway through hold -> cursor moves rightward inside Bar 0!
      for (var i = 0; i < 5; i++) {
        ctrl.feedPitch({
          'detected': true,
          'midi_float': 60.0,
          'full_name': 'C4',
          'cents': 0.0,
          'rms': 0.14,
        }, 0.05);
      }
      await tester.pump();
      final xStep0Mid = ctrl.cursorNormalizedX();
      expect(xStep0Mid, greaterThan(xStep0Start));
      expect(xStep0Mid, lessThan(0.25));

      // Finish locking C4 -> advances to Bar 1 (D4, 0.25..0.50).
      for (var i = 0; i < 6; i++) {
        ctrl.feedPitch({
          'detected': true,
          'midi_float': 60.0,
          'full_name': 'C4',
          'cents': 0.0,
          'rms': 0.14,
        }, 0.05);
      }
      await tester.pump();
      expect(ctrl.currentStep, 1);
      final xStep1Start = ctrl.cursorNormalizedX();
      expect(xStep1Start, greaterThanOrEqualTo(0.25));
      expect(xStep1Start, lessThan(0.35));

      // Lock D4 (step 1) and E4 (step 2) -> cursor reaches Bar 3 (>= 0.75).
      for (final m in [62.0, 64.0]) {
        for (var i = 0; i < 11; i++) {
          ctrl.feedPitch({
            'detected': true,
            'midi_float': m,
            'full_name': MusicTheory.midiToFullName(m.round()),
            'cents': 0.0,
            'rms': 0.14,
          }, 0.05);
        }
      }
      await tester.pump();
      expect(ctrl.currentStep, 3);
      expect(ctrl.cursorNormalizedX(), greaterThanOrEqualTo(0.75));
      expect(tester.takeException(), isNull);
    });

    testWidgets('single-note target cursor sweeps left -> center -> right with hold progress',
        (tester) async {
      final ctrl = VocalPitchLaneController()..configureTargets([64], holdSec: 0.5);
      addTearDown(ctrl.dispose);

      await _pumpAt(tester, const Size(360, 260), VocalPitchLaneWidget(controller: ctrl));
      expect(ctrl.cursorNormalizedX(narrow: true), lessThan(0.10));

      for (var i = 0; i < 5; i++) {
        ctrl.feedPitch({
          'detected': true,
          'midi_float': 64.0,
          'full_name': 'E4',
          'cents': 0.0,
          'rms': 0.12,
        }, 0.05);
      }
      await tester.pump();
      expect(ctrl.cursorNormalizedX(narrow: true), closeTo(0.50, 0.08));

      for (var i = 0; i < 6; i++) {
        ctrl.feedPitch({
          'detected': true,
          'midi_float': 64.0,
          'full_name': 'E4',
          'cents': 0.0,
          'rms': 0.12,
        }, 0.05);
      }
      await tester.pump();
      expect(ctrl.completed, isTrue);
      expect(ctrl.cursorNormalizedX(narrow: true), greaterThan(0.90));
      expect(tester.takeException(), isNull);
    });

    test('free-tuner keeps oscilloscope anchor; siren & karaoke track their own progress', () {
      final free = VocalPitchLaneController()..configureTargets([48, 72], freeTuner: true);
      expect(free.cursorNormalizedX(), closeTo(0.78, 0.01));
      expect(free.cursorNormalizedX(narrow: true), closeTo(0.74, 0.01));
      free.dispose();

      final siren = VocalPitchLaneController()..configureSiren(60, 67, 60);
      expect(siren.cursorNormalizedX(), closeTo(0.0, 0.01));
      siren.dispose();
    });
  });
}
