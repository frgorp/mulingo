import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/dsp/acoustic_coach.dart';
import 'package:mulingo/dsp/melody_transcriber.dart';
import 'package:mulingo/dsp/vocal_coach_analyzer.dart';
import 'package:mulingo/dsp/yin_detector.dart';
import 'package:mulingo/screens/screen_helpers.dart';
import 'package:mulingo/services/audio_engine.dart';
import 'package:mulingo/services/mic_pitch_engine.dart';
import 'package:mulingo/services/midi_input_engine.dart';
import 'package:record/record.dart';

Float64List sine(double freq, {int n = 2048, int sr = 44100, double amp = 0.5, double h2 = 0.0}) {
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    final p = 2 * math.pi * freq * i / sr;
    out[i] = amp * math.sin(p) + h2 * math.sin(2 * p);
  }
  return out;
}

Float64List noise({int n = 2048, double amp = 0.3, int seed = 3}) {
  final r = math.Random(seed);
  return Float64List.fromList(List.generate(n, (_) => (r.nextDouble() * 2 - 1) * amp));
}

double centsBetween(double a, double b) => 1200 * math.log(a / b) / math.ln2;

Map<String, dynamic> pitched(double midiFloat, Map<String, dynamic> acoustic) => {
      'detected': true,
      'midi_float': midiFloat,
      'confidence': 0.95,
      'rms': acoustic['rms'] ?? 0.12,
      'acoustic': {...acoustic, 'valid': true},
    };

class _FakeTrackPlayerDriver implements TrackPlayerDriver {
  final StreamController<Duration> _posCtrl = StreamController<Duration>.broadcast();
  final StreamController<void> _completeCtrl = StreamController<void>.broadcast();
  final List<String> calls = [];
  int _inFlight = 0;
  int maxConcurrentOps = 0;

  Completer<void>? seekGate;
  Completer<void>? resumeGate;

  @override
  Stream<Duration> get onPositionChanged => _posCtrl.stream;

  @override
  Stream<void> get onPlayerComplete => _completeCtrl.stream;

  void emitPosition(Duration d) => _posCtrl.add(d);
  void emitComplete() => _completeCtrl.add(null);

  Future<void> _record(String label, {Completer<void>? gate}) async {
    _inFlight++;
    if (_inFlight > maxConcurrentOps) maxConcurrentOps = _inFlight;
    calls.add(label);
    try {
      await Future<void>.delayed(Duration.zero);
      if (gate != null) await gate.future;
    } finally {
      _inFlight--;
    }
  }

  @override
  Future<void> setPlayerMode(PlayerMode mode) => _record('setPlayerMode:${mode.name}');

  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _record('setReleaseMode:${mode.name}');

  @override
  Future<void> setAudioContext(AudioContext ctx) => _record('setAudioContext');

  @override
  Future<void> setSource(Source source) => _record('setSource');

  @override
  Future<void> setVolume(double volume) => _record('setVolume:${volume.toStringAsFixed(1)}');

  @override
  Future<void> pause() => _record('pause');

  @override
  Future<void> stop() => _record('stop');

  @override
  Future<void> seek(Duration position) => _record('seek:${position.inMilliseconds}', gate: seekGate);

  @override
  Future<void> resume() => _record('resume', gate: resumeGate);

  void dispose() {
    unawaited(_posCtrl.close());
    unawaited(_completeCtrl.close());
  }
}

void main() {
  // ===========================================================================
  group('YinDetector', () {
    for (final f in [220.0, 440.0, 523.25, 880.0]) {
      test('detects $f Hz sine within 5 cents', () {
        final r = YinDetector.detectPitch(sine(f), 44100);
        expect(r['detected'], isTrue);
        expect(centsBetween(r['frequency'] as double, f).abs(), lessThan(5.0));
        expect(r['confidence'] as double, greaterThan(0.85));
        expect(r['rms'] as double, closeTo(0.5 / math.sqrt2, 0.01));
        expect(r['clip_ratio'], 0.0);
      });
    }

    test('returns note naming keys (A4 = La, C5 = Do)', () {
      final a4 = YinDetector.detectPitch(sine(440), 44100);
      expect(a4['midi_nearest'], 69);
      expect(a4['note_name'], 'A');
      expect(a4['full_name'], 'A4');
      expect(a4['solfege'], 'La');
      expect((a4['cents'] as double).abs(), lessThan(5));
      expect((a4['midi_float'] as double), closeTo(69.0, 0.05));
      final c5 = YinDetector.detectPitch(sine(523.25), 44100);
      expect(c5['full_name'], 'C5');
      expect(c5['solfege'], 'Do');
    });

    test('works without decimation at 16 kHz and with harmonics', () {
      final r = YinDetector.detectPitch(sine(196.0, sr: 16000, h2: 0.3), 16000);
      expect(r['detected'], isTrue);
      expect(centsBetween(r['frequency'] as double, 196.0).abs(), lessThan(8.0));
    });

    test('silence and white noise are not detected; clipping is measured', () {
      final silent = YinDetector.detectPitch(Float64List(2048), 44100);
      expect(silent['detected'], isFalse);
      expect(silent['midi_nearest'], -1);
      expect(silent['note_name'], '');
      final nz = YinDetector.detectPitch(noise(), 44100);
      expect(nz['detected'], isFalse);
      expect(nz['rms'] as double, greaterThan(0.1));
      final clipped = Float64List.fromList(sine(440, amp: 1.6).map((s) => s.clamp(-1.0, 1.0).toDouble()).toList());
      final cr = YinDetector.detectPitch(clipped, 44100);
      expect(cr['clip_ratio'] as double, greaterThan(0.2));
      expect(YinDetector.detectPitch(Float64List(100), 44100)['detected'], isFalse);
    });

    test('benchmark: < 2.0 ms per 2048-sample frame', () {
      final frames = [for (final f in [110.0, 220.0, 440.0, 523.25, 880.0]) sine(f), noise()];
      for (var i = 0; i < 60; i++) {
        for (final fr in frames) {
          YinDetector.detectPitch(fr, 44100);
        }
      }
      const iters = 100;
      final sw = Stopwatch()..start();
      for (var i = 0; i < iters; i++) {
        for (final fr in frames) {
          YinDetector.detectPitch(fr, 44100);
        }
      }
      sw.stop();
      final perFrameMs = sw.elapsedMicroseconds / 1000.0 / (iters * frames.length);
      debugPrint('YIN avg ${perFrameMs.toStringAsFixed(4)} ms/frame');
      expect(perFrameMs, lessThan(2.0));
    });
  });

  // ===========================================================================
  group('AcousticCoach', () {
    test('analyzeFrame extracts harmonic + noise features from a sine', () {
      final s = sine(440, amp: 0.5, h2: 0.1);
      final yin = YinDetector.detectPitch(s, 44100);
      final f = AcousticCoach.analyzeFrame(s, 44100, yin);
      expect(f['valid'], isTrue);
      expect(f['h1'] as double, closeTo(0.5, 0.06));
      expect(f['octave_ratio'] as double, closeTo(0.2, 0.06));
      expect(f['noise_ratio'] as double, closeTo(1.0, 0.25));
      expect(f['clip_ratio'], 0.0);
      expect(f['peak'] as double, greaterThan(0.5));
      final nf = AcousticCoach.analyzeFrame(noise(), 44100, YinDetector.emptyResult());
      expect(nf['spectral_flatness'] as double, greaterThan((f['spectral_flatness'] as double) * 5));
      expect(nf['spectral_flatness'] as double, greaterThan(0.2));
      expect(AcousticCoach.analyzeFrame(const [0.1], 44100, yin)['valid'], isFalse);
    });

    test('analyzeFrame runs well under 1 ms', () {
      final s = sine(330);
      final yin = YinDetector.detectPitch(s, 44100);
      for (var i = 0; i < 50; i++) {
        AcousticCoach.analyzeFrame(s, 44100, yin);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 200; i++) {
        AcousticCoach.analyzeFrame(s, 44100, yin);
      }
      expect(sw.elapsedMicroseconds / 200 / 1000, lessThan(1.0));
    });

    test('silence -> READY, clean tone -> CLEAR TONE', () {
      expect(AcousticCoach.evaluate('violin', 69, {'detected': false, 'rms': 0.0})['issue'], 'idle');
      final good = AcousticCoach.evaluate('voice', 69, {'detected': true, 'midi_float': 69.02, 'rms': 0.12});
      expect(good['issue'], 'good');
      expect(good['badge'], 'CLEAR TONE');
    });

    test('Violin / Cello bow pressure and steadiness', () {
      expect(AcousticCoach.evaluate('violin', 69, pitched(69, {'rms': 0.3, 'aperiodicity': 0.25}))['issue'],
          'bow_too_hard');
      expect(
          AcousticCoach.evaluate('cello', 48, pitched(48, {'rms': 0.03, 'noise_ratio': 2.5, 'aperiodicity': 0.05}))[
              'badge'],
          'SINK BOW');
      final hist = [
        for (final m in [69.0, 69.3, 68.7, 69.35, 68.65, 69.2]) {'midi_float': m, 'rms': 0.12}
      ];
      final adv = AcousticCoach.evaluate('violin', 69, pitched(69, {'rms': 0.12, 'aperiodicity': 0.05}), hist);
      expect(adv['issue'], 'unsteady_bow');
      expect(AcousticCoach.isStrongIssue(adv), isFalse);
    });

    test('Flute / Dizi overblow, hard breath and breathy air', () {
      final over = AcousticCoach.evaluate('flute', 72, pitched(84.1, {'rms': 0.12, 'aperiodicity': 0.05}));
      expect(over['issue'], 'overblow_octave');
      expect(AcousticCoach.isStrongIssue(over), isTrue);
      expect(AcousticCoach.evaluate('flute', 72, pitched(72, {'rms': 0.3, 'aperiodicity': 0.05}))['issue'],
          'blowing_too_hard');
      expect(AcousticCoach.evaluate('dizi', 74, pitched(74, {'rms': 0.08, 'aperiodicity': 0.25}))['badge'],
          'FOCUS AIR');
    });

    test('Voice strain, breathiness and shaky pitch', () {
      expect(AcousticCoach.evaluate('voice', 64, pitched(64, {'rms': 0.2, 'clip_ratio': 0.03}))['issue'],
          'pushing_voice');
      expect(
          AcousticCoach.evaluate('voice', 64, pitched(64, {'rms': 0.04, 'noise_ratio': 2.6, 'aperiodicity': 0.05}))[
              'issue'],
          'breathy_voice');
      final shaky = [
        for (final m in [64.0, 64.35, 63.7, 64.3, 63.75]) {'midi_float': m, 'rms': 0.12}
      ];
      expect(AcousticCoach.evaluate('voice', 64, pitched(64, {'rms': 0.12, 'aperiodicity': 0.05}), shaky)['badge'],
          'STEADY TONE');
    });

    test('Trumpet partials, blasting and weak buzz', () {
      expect(AcousticCoach.evaluate('trumpet', 60, pitched(67, {'rms': 0.12, 'aperiodicity': 0.05}))['issue'],
          'high_partial');
      expect(AcousticCoach.evaluate('trumpet', 60, pitched(60, {'rms': 0.3, 'harmonic_brightness': 2.0}))['badge'],
          'EASE UP');
      expect(AcousticCoach.evaluate('trumpet', 60, pitched(60, {'rms': 0.03, 'aperiodicity': 0.2}))['issue'],
          'weak_buzz');
    });

    test('Guitar fret buzz and piano clipping', () {
      expect(
          AcousticCoach.evaluate('guitar', 52, pitched(52, {'rms': 0.1, 'aperiodicity': 0.2, 'noise_ratio': 2.4}))[
              'issue'],
          'fret_buzz');
      expect(AcousticCoach.evaluate('piano', 60, pitched(60, {'rms': 0.4, 'clip_ratio': 0.05}))['badge'],
          'SOFTER TOUCH');
    });

    test('stateful smoother debounces advice and tracks stability', () {
      final coach = AcousticCoach();
      final clean = pitched(69, {'rms': 0.12, 'aperiodicity': 0.03});
      final hard = pitched(69, {'rms': 0.3, 'aperiodicity': 0.3});
      expect(coach.update('violin', 69, clean)['issue'], 'good');
      expect(coach.update('violin', 69, hard)['issue'], 'good', reason: 'single warn frame is debounced');
      expect(coach.update('violin', 69, hard)['issue'], 'bow_too_hard');
      expect(coach.history.length, 3);
      for (var i = 0; i < 6; i++) {
        coach.update('violin', 69, clean);
      }
      expect(coach.history.length, AcousticCoach.historyMax);
      expect(coach.stability, greaterThan(0.9));
      expect(coach.update('violin', 69, {'detected': false, 'rms': 0.0})['issue'], 'idle');
      expect(coach.history, isEmpty);
    });
  });

  // ===========================================================================
  group('VocalCoachAnalyzer', () {
    void feedNote(VocalCoachAnalyzer a, int target, List<double> cents, {double dt = 0.05}) {
      for (final c in cents) {
        a.feedSample(target, target + c / 100.0, c, 0.12, dt);
      }
    }

    test('detects onset scoops', () {
      final a = VocalCoachAnalyzer();
      for (final t in [60, 62, 64, 65]) {
        feedNote(a, t, [-80, -50, -20, ...List.filled(10, 0.0)]);
      }
      a.flush();
      expect(a.scoopCount, 4);
      expect(a.lastEvent, 'scoop');
      expect(a.getLiveHint()['badge'], 'SCOOPED IN ▲');
      final s = a.summarize();
      expect(s['valid'], isTrue);
      expect(s['issue'], 'onset_scoop');
      expect(s['badge'], 'Clean Onsets');
      expect(s['note_count'], 4);
    });

    test('detects flat sustain drift', () {
      final a = VocalCoachAnalyzer();
      for (final t in [60, 62]) {
        feedNote(a, t, [for (var i = 0; i < 20; i++) -40.0 * i / 19]);
      }
      a.flush();
      final s = a.summarize();
      expect(s['drift_cents'] as double, lessThan(-12));
      expect(s['issue'], 'flat_drift');
      expect(s['badge'], 'Breath Support');
    });

    test('detects leap overshoot', () {
      final a = VocalCoachAnalyzer();
      feedNote(a, 60, List.filled(8, 0.0));
      feedNote(a, 67, [60, 45, 20, ...List.filled(8, 0.0)]);
      a.flush();
      expect(a.leapCount, 1);
      expect(a.overshootCount, 1);
      expect(a.summarize()['issue'], 'overshoot');
    });

    test('steady singing earns Rock-Steady Pitch; too little data asks for more', () {
      final a = VocalCoachAnalyzer();
      expect(a.summarize()['valid'], isFalse);
      feedNote(a, 60, List.filled(12, 3.0));
      feedNote(a, 62, List.filled(12, -2.0));
      a.flush();
      final s = a.summarize();
      expect(s['issue'], 'steady');
      expect(s['steady_ratio'], 1.0);
      expect(a.getLiveHint()['badge'], 'STEADY ✓');
    });

    test('free tuner mode segments held notes', () {
      final a = VocalCoachAnalyzer();
      for (var i = 0; i < 12; i++) {
        a.feedFreeSample(64.1 + 0.2 * math.sin(i.toDouble()), 0.12, 0.05);
      }
      for (var i = 0; i < 8; i++) {
        a.feedFreeSample(-1.0, 0.0, 0.05);
      }
      expect(a.noteCount, 1);
    });

    test('computeOptimalTranspose & buildKeyAnchorNotes', () {
      expect(VocalCoachAnalyzer.computeOptimalTranspose([60, 62, 64], 55, 70), 0);
      expect(VocalCoachAnalyzer.computeOptimalTranspose([76, 77, 79], 60, 72), -7);
      expect(VocalCoachAnalyzer.computeOptimalTranspose([48, 50, 52], 55, 67), 7);
      expect(VocalCoachAnalyzer.computeOptimalTranspose([], 55, 67), 0);
      expect(VocalCoachAnalyzer.buildKeyAnchorNotes(60), [60, 64, 67, 72]);
      expect(VocalCoachAnalyzer.buildKeyAnchorNotes(100), [84, 88, 91, 96]);
    });
  });

  // ===========================================================================
  group('MelodyTranscriber', () {
    test('transcribes the built-in sample hum (G major, rest, repeated G4 split)', () {
      final frames = MelodyTranscriber.buildSampleRecordingFrames(96);
      expect(frames.length, greaterThanOrEqualTo(60));
      final res = MelodyTranscriber.transcribeFrames(frames, bpm: 96, title: 'Morning Hum');
      expect(res['ok'], isTrue, reason: res['message'] as String);
      final song = res['song'] as Map<String, dynamic>;
      expect(song['title'], 'Morning Hum');
      expect(song['key_signature'], 'G');
      expect(song['region'], 'imported');
      expect(song['source_type'], 'recorded');
      final notes = (song['notes'] as List).cast<Map<String, dynamic>>();
      final midis = [for (final n in notes) if (n['is_rest'] != true) n['midi']];
      expect(midis, [67, 67, 71, 74, 71, 72, 76, 72, 74, 69, 66, 69, 71, 69, 67]);
      final rests = notes.where((n) => n['is_rest'] == true).toList();
      expect(rests.length, 1);
      expect(rests.first['beat'], closeTo(11.0, 0.01));
      expect(rests.first['beats'], 1.0);
      expect(notes.last['beats'], 2.0);
      expect(notes.every((n) => (n['chord'] as String).isNotEmpty), isTrue);
      expect(notes.first['chord'], 'G');
      expect(res['note_count'], 15);
    });

    test('stateful MIDI recorder -> Songbook song with quantized beats & rests', () {
      final t = MelodyTranscriber()..start(120);
      expect(t.isRecording, isTrue);
      void hold(int midi, int frames, {bool onset = false}) {
        for (var i = 0; i < frames; i++) {
          t.feedMidiNote(midi, 0.05, onset: onset && i == 0);
        }
      }

      hold(60, 10); // C4 1 beat
      hold(60, 10, onset: true); // repeated C4 1 beat
      hold(-1, 10); // 1-beat rest
      hold(64, 10); // E4 1 beat
      hold(67, 20); // G4 2 beats
      final res = t.stop();
      expect(t.isRecording, isFalse);
      expect(res['ok'], isTrue, reason: res['message'] as String);
      final song = t.buildSongDict('My Tune', 'guitar');
      expect(song['title'], 'My Tune');
      expect(song['recommended_inst'], 'guitar');
      expect(song['bpm'], 120);
      expect(song['key_signature'], 'C');
      final notes = (song['notes'] as List).cast<Map<String, dynamic>>();
      final seq = [for (final n in notes) [n['midi'], n['beats'], n['beat']]];
      expect(seq, [
        [60, 1.0, 0.0],
        [60, 1.0, 1.0],
        [-1, 1.0, 2.0],
        [64, 1.0, 3.0],
        [67, 2.0, 4.0],
      ]);
    });

    test('feedPitch from mic frames + octave transposer', () {
      final t = MelodyTranscriber()..start(100);
      for (var i = 0; i < 12; i++) {
        t.feedPitch({'detected': true, 'midi_float': 69.05, 'rms': 0.2}, 0.05);
      }
      for (var i = 0; i < 12; i++) {
        t.feedPitch({'detected': true, 'midi_float': 71.9, 'rms': 0.2}, 0.05);
      }
      final song = t.buildSongDict('Hum', 'voice');
      final notes = (song['notes'] as List).cast<Map<String, dynamic>>();
      expect([for (final n in notes) n['midi']], [69, 72]);
      final down = MelodyTranscriber.transposeSongOctaves(song, -1);
      expect(((down['notes'] as List).first as Map)['midi'], 57);
      expect(((song['notes'] as List).first as Map)['midi'], 69, reason: 'original untouched');
      final rec = MelodyTranscriber.buildImportRecord(song);
      expect(rec['imported'], isTrue);
      expect(MelodyTranscriber.transcribeFrames(const [])['ok'], isFalse);
    });

    test('key detection handles minor & flat keys', () {
      expect(MelodyTranscriber.detectKeySignature([57, 60, 64, 62, 60, 59, 57])['key_signature'], 'Am');
      expect(MelodyTranscriber.detectKeySignature([65, 69, 70, 72, 70, 69, 65])['key_signature'], 'F');
      expect(MelodyTranscriber.getKeyDisplayName('Bb'), 'Bb Major');
    });
  });

  // ===========================================================================
  group('AudioEngine', () {
    final engine = AudioEngine.instance;
    setUp(() {
      engine.setMuted(false);
      engine.stopAll();
      engine.clearEventLog();
    });

    test('auto test mode is headless-safe', () {
      expect(AudioEngine.testMode, isTrue);
      expect(engine.isAvailable, isFalse);
    });

    test('procedural WAV header is valid PCM16 mono', () {
      final samples = AudioEngine.synthesizeTimbre('kick', 120, 0.16);
      expect(samples.length, (0.16 * 22050).round());
      final peak = samples.fold<double>(0, (m, s) => math.max(m, s.abs()));
      expect(peak, greaterThan(0.1));
      expect(peak, lessThanOrEqualTo(1.0));
      final wav = AudioEngine.generateWavBytes(samples);
      final bd = ByteData.sublistView(wav);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
      expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
      expect(bd.getUint32(4, Endian.little), wav.length - 8);
      expect(bd.getUint16(20, Endian.little), 1);
      expect(bd.getUint16(22, Endian.little), 1);
      expect(bd.getUint32(24, Endian.little), 22050);
      expect(bd.getUint32(28, Endian.little), 44100);
      expect(bd.getUint16(34, Endian.little), 16);
      expect(bd.getUint32(40, Endian.little), samples.length * 2);
      for (final t in ['snare', 'hihat', 'clap', 'click', 'marimba', 'bass', 'flute', 'otamatone', 'otamatone_wah']) {
        final s = AudioEngine.synthesizeTimbre(t, 440, 0.1);
        expect(s.every((x) => x.isFinite && x.abs() <= 1.0), isTrue, reason: t);
      }
      expect(AudioEngine.isShortProceduralTimbre('otamatone'), isTrue);
      expect(AudioEngine.isShortProceduralTimbre('otamatone_wah'), isTrue);
      for (var m = 48; m <= 84; m++) {
        final root = AudioEngine.nearestOtamatoneRoot(m);
        final rate = AudioEngine.playbackRateFor(m, root);
        expect(AudioEngine.canSoundPoolRepitch(rate), isTrue,
            reason: 'otamatone MIDI $m -> root $root (rate $rate) must fit SoundPool [0.5, 2.0]');
      }
    });

    test('drone loop is seamless and state toggles with notifications', () {
      final loop = AudioEngine.synthesizeDroneLoop(48);
      expect(loop.length, greaterThan(22050 * 3));
      expect((loop.first - loop.last).abs(), lessThan(0.1));
      var notified = 0;
      void l() => notified++;
      engine.addListener(l);
      engine.startDrone(48);
      expect(engine.isDroneActive, isTrue);
      expect(engine.droneMidi, 48);
      engine.startDrone(50);
      expect(engine.droneMidi, 50);
      engine.stopDrone();
      expect(engine.isDroneActive, isFalse);
      expect(engine.droneMidi, -1);
      expect(notified, 3);
      engine.setMuted(true);
      engine.startDrone(60);
      expect(engine.isDroneActive, isFalse);
      engine.removeListener(l);
    });

    test('manifest loading, nearest sample and repitch rate', () {
      engine.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
      expect(engine.isManifestLoaded, isTrue);
      expect(engine.loadedSampleCount, greaterThanOrEqualTo(30));
      expect(engine.usesSampledAudio('piano'), isTrue);
      final s = engine.findNearestSample('piano', 64)!;
      expect(s.midi, 60);
      expect(s.assetPath, 'assets/audio/samples/piano/piano_60.ogg');
      expect(s.audioCachePath, 'audio/samples/piano/piano_60.ogg');
      expect(File(s.assetPath).existsSync(), isTrue);
      expect(AudioEngine.playbackRateFor(72, 60), closeTo(2.0, 1e-9));
      expect(AudioEngine.playbackRateFor(61, 60), closeTo(math.pow(2, 1 / 12), 1e-9));
      engine.playNote(61, timbre: 'piano');
      final ev = engine.eventLog.last;
      expect(ev['sampled'], isTrue);
      expect(ev['rate'] as double, closeTo(1.0595, 0.001));
    });

    test('playback API logs notes, chords, anchors, drums, clicks & sfx', () {
      engine.playKeyAnchor(60);
      expect([for (final e in engine.eventLog) e['midi']], [60, 64, 67, 72]);
      expect([for (final e in engine.eventLog) e['delay']], [0.0, 0.22, 0.44, closeTo(0.66, 1e-9)]);
      engine.clearEventLog();
      engine.playChord([60, 64, 67], strumStep: 0.03);
      expect(engine.eventLog.length, 3);
      engine.playDrum('clap');
      engine.playDrum('kick');
      engine.playClick(accent: true);
      expect(engine.eventLog[3]['type'], 'drum');
      expect(engine.eventLog[3]['timbre'], 'clap');
      expect(engine.eventLog.last['type'], 'click');
      expect(engine.eventLog.last['accent'], isTrue);
      engine.clearEventLog();
      engine.playSfx('correct');
      expect(engine.eventLog.length, 3);
      engine.playNote(10);
      expect(engine.eventLog.length, 3, reason: 'out-of-range midi ignored');
    });

    test('mute + volume controls', () {
      expect(engine.toggleMute(), isTrue);
      engine.playNote(60);
      expect(engine.eventLog, isEmpty);
      expect(engine.toggleMute(), isFalse);
      engine.guideVolume = 0.5;
      engine.playNote(60, volume: 0.8);
      expect(engine.eventLog.last['volume'] as double, closeTo(0.4, 1e-9));
      engine.musicVolume = 0.0;
      engine.playDrum('snare');
      expect(engine.eventLog.length, 1, reason: 'zero music volume skips drums');
      engine.sfxVolume = 2.0;
      expect(engine.sfxVolume, 1.0);
      engine.guideVolume = 1.0;
      engine.musicVolume = 0.85;
      engine.sfxVolume = 0.85;
    });

    test('headset/chord AudioContext mixes without exclusive focus and SoundPool covers all 9 instruments', () {
      final ctx = AudioEngine.mixAudioContext;
      expect(ctx.android.audioFocus, AndroidAudioFocus.none,
          reason: 'polyphonic chord voices must never steal Android audio focus from each other');
      expect(ctx.android.usageType, AndroidUsageType.game);
      expect(ctx.android.contentType, AndroidContentType.sonification);
      expect(ctx.iOS.options, contains(AVAudioSessionOptions.mixWithOthers));
      expect(ctx.iOS.options, contains(AVAudioSessionOptions.allowBluetoothA2DP));

      engine.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
      for (final timbre in ['piano', 'guitar', 'ukulele', 'violin', 'cello', 'flute', 'dizi', 'trumpet', 'voice']) {
        final entries = engine.sampleBank[timbre]!;
        final lo = entries.first.midi;
        final hi = entries.last.midi;
        for (var m = lo; m <= hi; m++) {
          final nearest = engine.findNearestSample(timbre, m)!;
          final rate = AudioEngine.playbackRateFor(m, nearest.midi);
          expect(AudioEngine.canSoundPoolRepitch(rate), isTrue,
              reason: '$timbre MIDI $m (rate $rate) must fit Android SoundPool [0.5, 2.0]');
        }
      }
      expect(AudioEngine.canSoundPoolRepitch(0.49), isFalse);
      expect(AudioEngine.canSoundPoolRepitch(2.01), isFalse);
    });

    test('bass uses low-latency SoundPool roots covering C1..D4 and preparePlayback caches timbres', () async {
      expect(AudioEngine.isShortProceduralTimbre('bass'), isTrue);
      for (var m = 24; m <= 62; m++) {
        final root = AudioEngine.nearestBassRoot(m);
        final rate = AudioEngine.playbackRateFor(m, root);
        expect(AudioEngine.canSoundPoolRepitch(rate), isTrue,
            reason: 'bass MIDI $m -> root $root (rate $rate) must fit SoundPool [0.5, 2.0]');
      }

      // Sync offset defaults to 0 ms in testMode, honors explicit test override & clamps safely.
      addTearDown(() {
        AudioEngine.testSyncOffsetMsOverride = null;
        AudioEngine.testPrepareHook = null;
        engine.resetPreparedCacheForTest();
        engine.setSyncOffsetMs(-1);
      });
      expect(engine.effectiveSyncOffsetMs, 0);
      expect(engine.outputLatencySec, 0.0);
      AudioEngine.testSyncOffsetMsOverride = 180;
      expect(engine.effectiveSyncOffsetMs, 180);
      expect(engine.outputLatencySec, closeTo(0.18, 1e-9));
      AudioEngine.testSyncOffsetMsOverride = 999;
      expect(engine.effectiveSyncOffsetMs, AudioEngine.maxSyncOffsetMs);
      engine.setSyncOffsetMs(220);
      expect(engine.syncOffsetMs, 220);
      engine.setSyncOffsetMs(999);
      expect(engine.syncOffsetMs, AudioEngine.maxSyncOffsetMs);
      engine.setSyncOffsetMs(-5);
      expect(engine.syncOffsetMs, -1);

      // Async preparePlayback hook gates readiness until complete, then caches subsequent calls.
      engine.resetPreparedCacheForTest();
      var hookCalls = 0;
      final gate = Completer<void>();
      AudioEngine.testPrepareHook = () {
        hookCalls++;
        return gate.future;
      };
      expect(engine.isPlaybackPrepared(timbres: ['piano'], includeDrums: true, includeBass: true), isFalse);
      final fut = engine.preparePlayback(timbres: ['piano'], includeDrums: true, includeBass: true);
      expect(hookCalls, 1);
      expect(engine.isPlaybackPrepared(timbres: ['piano'], includeDrums: true, includeBass: true), isFalse);
      gate.complete();
      await fut;
      expect(engine.isPlaybackPrepared(timbres: ['piano'], includeDrums: true, includeBass: true), isTrue);
      // Already cached -> second preparePlayback does NOT re-invoke hook.
      await engine.preparePlayback(timbres: ['piano'], includeDrums: true, includeBass: true);
      expect(hookCalls, 1);
      // Uncached click still triggers preparation.
      expect(engine.isPlaybackPrepared(timbres: ['piano'], includeClick: true), isFalse);
    });
  });

  // ===========================================================================
  group('MicPitchEngine', () {
    final mic = MicPitchEngine.instance;
    setUp(() {
      mic.suppressForMs(0);
      mic.resetSmoothing();
    });

    test('record config disables Bluetooth SCO hijacking on Android headsets', () {
      final cfg = MicPitchEngine.buildRecordConfig();
      expect(cfg.encoder, AudioEncoder.pcm16bits);
      expect(cfg.androidConfig.manageBluetooth, isFalse,
          reason: 'Bluetooth headsets must stay in A2DP stereo, not drop to laggy HFP SCO');
      expect(cfg.androidConfig.audioSource, AndroidAudioSource.mic);
      expect(cfg.androidConfig.audioManagerMode, AudioManagerMode.modeNormal);
    });

    test('headless startListening + synchronous PCM processing', () async {
      expect(MicPitchEngine.testMode, isTrue);
      final real = await mic.startListening(instrumentId: 'voice');
      expect(real, isFalse);
      expect(mic.isListening, isTrue);
      expect(mic.currentInstrument, 'voice');
      for (final f in [220.0, 440.0, 523.25]) {
        mic.resetSmoothing();
        final info = mic.processPcmSamples(sine(f), 44100);
        expect(info['detected'], isTrue);
        expect(centsBetween(info['frequency'] as double, f).abs(), lessThan(5));
        expect((info['acoustic'] as Map)['valid'], isTrue);
      }
      expect(mic.latestPitch.value['full_name'], 'C5');
      final silent = mic.processPcmSamples(Float64List(2048), 44100);
      expect(silent['detected'], isFalse);
      expect(silent['active'], isTrue);
    });

    test('isolate-safe analyzeDsp matches synchronous path', () {
      final res = MicPitchEngine.analyzeDsp(sine(330), 44100);
      expect((res['yin'] as Map)['detected'], isTrue);
      expect((res['features'] as Map)['valid'], isTrue);
    });

    test('reusable background isolate analyses frames', () async {
      final a = await mic.analyzeInBackground(sine(440), 44100);
      expect((a['yin'] as Map)['detected'], isTrue);
      expect((a['yin'] as Map)['midi_nearest'], 69);
      expect(mic.isWorkerRunning, isTrue);
      final b = await mic.analyzeInBackground(sine(220), 44100);
      expect((b['yin'] as Map)['midi_nearest'], 57);
      mic.shutdownWorker();
      expect(mic.isWorkerRunning, isFalse);
    });

    test('simulated pitch publishes to ValueNotifier and stream', () async {
      final got = <Map<String, dynamic>>[];
      final sub = mic.pitchStream.listen(got.add);
      final info = mic.injectSimulatedPitch(261.63, rms: 0.1, confidence: 0.9);
      expect(info['midi_nearest'], 60);
      expect(info['full_name'], 'C4');
      expect(info['solfege'], 'Do');
      expect(info['confidence'], 0.9);
      expect(mic.latestPitch.value['midi_nearest'], 60);
      mic.injectSilence();
      await Future<void>.delayed(Duration.zero);
      expect(got.length, 2);
      expect(got.last['detected'], isFalse);
      await sub.cancel();
    });

    test('self-listening suppression guard', () async {
      mic.suppressForMs(200);
      expect(mic.isSuppressed, isTrue);
      final s1 = mic.injectSimulatedPitch(440);
      expect(s1['detected'], isFalse);
      expect(s1['suppressed'], isTrue);
      final s2 = mic.processPcmSamples(sine(440), 44100);
      expect(s2['detected'], isFalse);
      mic.suppressForMs(0);
      expect(mic.injectSimulatedPitch(440)['detected'], isTrue);
      mic.suppressForMs(30);
      expect(mic.injectSimulatedPitch(440)['detected'], isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(mic.isSuppressed, isFalse);
      expect(mic.injectSimulatedPitch(440)['detected'], isTrue);
    });

    test('simulated acoustic overrides feed the Tone Coach', () {
      final info = mic.injectSimulatedAcoustic(69, {'rms': 0.3, 'aperiodicity': 0.3});
      expect(AcousticCoach.evaluate('violin', 69, info)['issue'], 'bow_too_hard');
      final scratch = mic.injectSimulatedAcoustic(-1, {'rms': 0.05});
      expect(scratch['detected'], isFalse);
      expect((scratch['acoustic'] as Map)['rms'], 0.05);
    });

    test('stopListening publishes inactive frame', () async {
      await mic.stopListening();
      expect(mic.isListening, isFalse);
      expect(mic.latestPitch.value['active'], isFalse);
    });
  });

  // ===========================================================================
  group('MidiInputEngine', () {
    final midi = MidiInputEngine.instance;
    setUp(() {
      midi.clearAllNotes();
      midi.setConnectedDevice('');
    });

    test('note on/off events, active notes and velocity', () async {
      final events = <MidiNoteEvent>[];
      final sub = midi.noteStream.listen(events.add);
      midi.injectNoteOn(60, velocity: 100);
      midi.injectNoteOn(64);
      expect(midi.activeNotes, {60, 64});
      expect(midi.noteVelocity(60), closeTo(100 / 127, 1e-9));
      midi.injectNoteOff(60);
      expect(midi.activeNotes, {64});
      expect(midi.isNoteActive(64), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(events.first, const MidiNoteEvent(60, 100, true, 0));
      expect(events.last.isNoteOn, isFalse);
      expect(events.last.midi, 60);
      midi.injectNoteOn(64, velocity: 0); // velocity 0 == note off
      expect(midi.activeNotes, isEmpty);
      await sub.cancel();
    });

    test('device connection, raw MIDI parsing, sustain & chords', () async {
      var notified = 0;
      void l() => notified++;
      midi.addListener(l);
      midi.setConnectedDevice('Yamaha P-125');
      expect(midi.isConnected, isTrue);
      expect(midi.deviceName, 'Yamaha P-125');
      midi.handleRawMidiMessage([0x90, 67, 90]);
      expect(midi.activeNotes, {67});
      expect(midi.lastEvent, const MidiNoteEvent(67, 90, true, 0));
      midi.handleRawMidiMessage([0x81, 67, 0]);
      expect(midi.activeNotes, isEmpty);
      expect(midi.lastEvent!.channel, 1);
      midi.handleRawMidiMessage([0xB0, 64, 127]);
      expect(midi.sustainPedal, isTrue);
      final chords = <List<int>>[];
      final sub = midi.chordStream.listen(chords.add);
      midi.injectChord([67, 60, 64]);
      midi.injectChord([60, 65, 69]);
      expect(midi.activeMidis, [60, 65, 69]);
      await Future<void>.delayed(Duration.zero);
      expect(chords.last, [60, 65, 69]);
      midi.handleRawMidiMessage([0xB0, 123, 0]);
      expect(midi.activeNotes, isEmpty);
      midi.injectNoteOn(72);
      midi.setConnectedDevice('');
      expect(midi.isConnected, isFalse);
      expect(midi.activeNotes, isEmpty, reason: 'disconnect releases held notes');
      expect(notified, greaterThan(5));
      midi.removeListener(l);
      await sub.cancel();
    });
  });

  // ===========================================================================
  group('AudioTrackRenderer & ADPCM sample bank', () {
    test('all 36 companion .adpcm files exist and decode cleanly within [-1, 1]', () {
      final engine = AudioEngine.instance;
      engine.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
      final entries = [for (final list in engine.sampleBank.values) ...list];
      expect(entries.length, 36);

      var totalBytes = 0;
      var decodeMicros = 0;
      final sw = Stopwatch();
      for (final entry in entries) {
        final adpcmPath = AudioTrackRenderer.adpcmPathForOgg(entry.assetPath);
        final file = File(adpcmPath);
        expect(file.existsSync(), isTrue, reason: 'missing companion ADPCM: $adpcmPath');
        final raw = file.readAsBytesSync();
        totalBytes += raw.length;
        expect(String.fromCharCodes(raw.sublist(0, 4)), 'MADP', reason: adpcmPath);

        sw
          ..reset()
          ..start();
        final decoded = AudioTrackRenderer.decodeAdpcm(raw);
        sw.stop();
        decodeMicros += sw.elapsedMicroseconds;

        expect(decoded.sampleRate, 22050, reason: adpcmPath);
        expect(decoded.samples.length, greaterThan(22050), reason: adpcmPath);

        var peak = 0.0;
        var sumSq = 0.0;
        var invalidIdx = -1;
        for (var i = 0; i < decoded.samples.length; i++) {
          final v = decoded.samples[i];
          if (!v.isFinite || v.abs() > 1.0) {
            invalidIdx = i;
            break;
          }
          if (v.abs() > peak) peak = v.abs();
          sumSq += v * v;
        }
        expect(invalidIdx, -1, reason: '$adpcmPath has out-of-range sample at $invalidIdx');
        final rms = math.sqrt(sumSq / decoded.samples.length);
        expect(peak, greaterThan(0.08), reason: '$adpcmPath must be non-silent');
        expect(rms, greaterThan(0.005), reason: '$adpcmPath must have audible RMS energy');
      }
      final avgMs = decodeMicros / 1000.0 / entries.length;
      debugPrint(
        'Decoded 36 ADPCM files (${(totalBytes / 1024).toStringAsFixed(1)} KB total) '
        'in ${(decodeMicros / 1000.0).toStringAsFixed(1)} ms (avg ${avgMs.toStringAsFixed(2)} ms/sample)',
      );
      expect(totalBytes, lessThan(900 * 1024));
      expect(() => AudioTrackRenderer.decodeAdpcm(Uint8List.fromList([1, 2, 3, 4])),
          throwsFormatException);
      expect(
        () => AudioTrackRenderer.decodeAdpcm(Uint8List(24)),
        throwsFormatException,
      );
    });

    test('AudioTrackSpec.cacheKey is deterministic and sensitive to musical changes', () {
      const base = AudioTrackSpec(
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.5, midi: 60, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.5, durationSec: 0.5, midi: 64, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.8, kind: 'drum'),
        ],
        durationSec: 1.2,
      );
      const identical = AudioTrackSpec(
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.5, midi: 60, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.5, durationSec: 0.5, midi: 64, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.8, kind: 'drum'),
        ],
        durationSec: 1.2,
      );
      const diffMidi = AudioTrackSpec(
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.5, midi: 62, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.5, durationSec: 0.5, midi: 64, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.8, kind: 'drum'),
        ],
        durationSec: 1.2,
      );
      const diffLoop = AudioTrackSpec(
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.5, midi: 60, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.5, durationSec: 0.5, midi: 64, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.8, kind: 'drum'),
        ],
        durationSec: 1.2,
        loopable: true,
      );

      expect(base.cacheKey, equals(identical.cacheKey));
      expect(base.cacheKey, isNot(equals(diffMidi.cacheKey)));
      expect(base.cacheKey, isNot(equals(diffLoop.cacheKey)));
    });

    test('renders multi-note + chord + drum + click WAV with 80 ms lead-in, soft limit, monotonic progress & cancel',
        () async {
      AudioTrackRenderer.clearDecodedSampleCache();
      final engine = AudioEngine.instance;
      engine.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
      final bank = <String, List<({int midi, String assetPath})>>{
        for (final e in engine.sampleBank.entries)
          e.key: [for (final s in e.value) (midi: s.midi, assetPath: s.assetPath)],
      };

      const spec = AudioTrackSpec(
        durationSec: 1.6,
        leadInSec: 0.08,
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.055, timbre: 'click', volume: 0.8, kind: 'click', accent: true),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.9, kind: 'drum'),
          // Loud 4-note chord to exercise tanh soft-limiter without digital clipping.
          AudioTrackEvent(startSec: 0.0, durationSec: 0.7, midi: 60, timbre: 'piano', volume: 0.95),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.7, midi: 64, timbre: 'piano', volume: 0.95),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.7, midi: 67, timbre: 'piano', volume: 0.95),
          AudioTrackEvent(startSec: 0.0, durationSec: 0.7, midi: 72, timbre: 'piano', volume: 0.95),
          AudioTrackEvent(startSec: 0.4, durationSec: 0.5, midi: 48, timbre: 'bass', volume: 0.85),
          AudioTrackEvent(startSec: 0.8, durationSec: 0.14, timbre: 'snare', volume: 0.85, kind: 'drum'),
          AudioTrackEvent(startSec: 0.8, durationSec: 0.5, midi: 69, timbre: 'violin', volume: 0.8),
        ],
      );

      for (final useIso in const [true, false]) {
        final progressValues = <double>[];
        final stages = <String>[];
        final wav = await AudioTrackRenderer.renderTrack(
          spec,
          sampleBank: bank,
          useIsolate: useIso,
          onProgress: (p, st) {
            progressValues.add(p);
            stages.add(st);
          },
        );
        expect(wav, isNotNull, reason: 'useIsolate=$useIso');
        final bytes = wav!;
        final bd = ByteData.sublistView(bytes);
        expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
        expect(bd.getUint16(20, Endian.little), 1); // PCM
        expect(bd.getUint16(22, Endian.little), 1); // mono
        expect(bd.getUint32(24, Endian.little), 22050);
        expect(bd.getUint16(34, Endian.little), 16);

        final dataLen = bd.getUint32(40, Endian.little);
        final sampleCount = dataLen ~/ 2;
        final leadInSamples = (0.08 * 22050).round();
        expect(sampleCount, greaterThanOrEqualTo(leadInSamples + (1.6 * 22050).round()));

        // First 80 ms must be exact digital silence.
        for (var i = 0; i < leadInSamples; i++) {
          expect(bd.getInt16(44 + i * 2, Endian.little), 0, reason: 'lead-in sample $i');
        }

        // Musical body must be audible and safely below 16-bit full-scale hard clipping.
        var maxAbs = 0;
        for (var i = leadInSamples; i < sampleCount; i++) {
          final v = bd.getInt16(44 + i * 2, Endian.little).abs();
          if (v > maxAbs) maxAbs = v;
        }
        expect(maxAbs, greaterThan(4000), reason: 'rendered audio must be clearly audible');
        expect(maxAbs, lessThan(32000), reason: 'tanh soft-limiter prevents hard clipping');

        // Progress callbacks must be monotonic within [0, 1] and end at 1.0.
        expect(progressValues, isNotEmpty);
        for (var i = 1; i < progressValues.length; i++) {
          expect(progressValues[i], greaterThanOrEqualTo(progressValues[i - 1]));
        }
        expect(progressValues.first, greaterThanOrEqualTo(0.0));
        expect(progressValues.last, 1.0);
        expect(stages.last, 'Ready');
      }

      // Procedural fallback when .adpcm asset loader returns null still produces audible WAV.
      AudioTrackRenderer.clearDecodedSampleCache();
      final fallbackWav = await AudioTrackRenderer.renderTrack(
        spec,
        sampleBank: bank,
        assetLoader: (_) async => null,
        useIsolate: false,
      );
      expect(fallbackWav, isNotNull);
      final fbd = ByteData.sublistView(fallbackWav!);
      var fbPeak = 0;
      for (var i = 44; i < fallbackWav.length; i += 2) {
        final v = fbd.getInt16(i, Endian.little).abs();
        if (v > fbPeak) fbPeak = v;
      }
      expect(fbPeak, greaterThan(3000));

      // Cancellation before and during render returns null cleanly.
      final preCancelled = await AudioTrackRenderer.renderTrack(
        spec,
        sampleBank: bank,
        isCancelled: () => true,
      );
      expect(preCancelled, isNull);

      var cancelNow = false;
      final midCancelled = await AudioTrackRenderer.renderTrack(
        spec,
        sampleBank: bank,
        useIsolate: false,
        onProgress: (p, _) {
          if (p >= 0.02) cancelNow = true;
        },
        isCancelled: () => cancelNow,
      );
      expect(midCancelled, isNull);
    });
  });

  // ===========================================================================
  group('AudioEngine track cache & cache-poisoning fixes', () {
    final engine = AudioEngine.instance;

    setUp(() {
      engine.setMuted(false);
      engine.stopAll();
      engine.clearEventLog();
      AudioEngine.testPrepareHook = null;
      AudioEngine.testTrackCacheStrict = true;
      engine.resetPreparedCacheForTest();
    });

    tearDown(() {
      AudioEngine.testPrepareHook = null;
      AudioEngine.testTrackCacheStrict = false;
      engine.resetPreparedCacheForTest();
    });

    AudioTrackSpec makeSpec(int midi) => AudioTrackSpec(
          durationSec: 0.6,
          events: [
            AudioTrackEvent(startSec: 0.0, durationSec: 0.4, midi: midi, timbre: 'piano', volume: 0.85),
            const AudioTrackEvent(startSec: 0.0, durationSec: 0.16, timbre: 'kick', volume: 0.8, kind: 'drum'),
            const AudioTrackEvent(startSec: 0.25, durationSec: 0.055, timbre: 'click', volume: 0.7, kind: 'click', accent: true),
          ],
        );

    test('prepareTrack, LRU cache hit, playPreparedTrack logging, stopTrack & LRU eviction', () async {
      engine.loadManifestJson(File('assets/audio/samples/manifest.json').readAsStringSync());
      final spec = makeSpec(60);

      expect(engine.isTrackPrepared(spec), isFalse);
      final progress = <double>[];
      final ok1 = await engine.prepareTrack(
        spec,
        onProgress: (p, _) => progress.add(p),
      );
      expect(ok1, isTrue);
      expect(engine.isTrackPrepared(spec), isTrue);
      expect(engine.cachedTrackCount, 1);
      expect(engine.cachedTrackBytes, greaterThan(44));
      expect(progress.last, 1.0);

      // Second call is an instant cache hit (no hook re-run, single 1.0 progress).
      var hookCalls = 0;
      AudioEngine.testPrepareHook = () async {
        hookCalls++;
      };
      final hitProgress = <double>[];
      final ok2 = await engine.prepareTrack(
        spec,
        onProgress: (p, _) => hitProgress.add(p),
      );
      expect(ok2, isTrue);
      expect(hookCalls, 0);
      expect(hitProgress, [1.0]);
      AudioEngine.testPrepareHook = null;

      // playPreparedTrack logs note, drum, and click into eventLog in testMode; activeTrackPositionSec stays null.
      await engine.playPreparedTrack(spec);
      expect(engine.isTrackPlaying, isTrue);
      expect(engine.activeTrackPositionSec, isNull, reason: 'testMode leaves clock to widget Ticker');
      expect(engine.eventLog.where((e) => e['type'] == 'note' && e['midi'] == 60), isNotEmpty);
      expect(engine.eventLog.where((e) => e['type'] == 'drum' && e['timbre'] == 'kick'), isNotEmpty);
      expect(engine.eventLog.where((e) => e['type'] == 'click' && e['accent'] == true), isNotEmpty);

      engine.stopTrack();
      expect(engine.isTrackPlaying, isFalse);

      // LRU eviction: prepare maxCachedTracks + 1 distinct specs -> oldest gets evicted.
      final oldest = spec;
      for (var i = 1; i <= AudioEngine.maxCachedTracks; i++) {
        final nextSpec = makeSpec(60 + i);
        expect(await engine.prepareTrack(nextSpec), isTrue);
      }
      expect(engine.cachedTrackCount, AudioEngine.maxCachedTracks);
      expect(engine.isTrackPrepared(oldest), isFalse, reason: 'oldest track evicted by LRU');
    });

    test('cache-poisoning fix: failed or cancelled preparePlayback & prepareTrack never mark ready', () async {
      final spec = makeSpec(64);

      // 1. Failing hook in preparePlayback does NOT poison cache.
      AudioEngine.testPrepareHook = () => Future<void>.error(StateError('audio init failed'));
      await engine.preparePlayback(timbres: ['piano'], includeDrums: true, includeClick: true, includeBass: true);
      expect(engine.isPlaybackPrepared(timbres: ['piano']), isFalse);
      expect(engine.isPlaybackPrepared(includeDrums: true), isFalse);
      expect(engine.isPlaybackPrepared(includeClick: true), isFalse);
      expect(engine.isPlaybackPrepared(includeBass: true), isFalse);

      // 2. Failing hook in prepareTrack returns false and does NOT poison cache.
      expect(await engine.prepareTrack(spec), isFalse);
      expect(engine.isTrackPrepared(spec), isFalse);

      // 3. Mid-flight cancellation in preparePlayback does NOT poison cache.
      var cancelled = false;
      final gate1 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate1.future;
      final pbFut = engine.preparePlayback(
        timbres: ['guitar'],
        includeDrums: true,
        isCancelled: () => cancelled,
      );
      cancelled = true;
      gate1.complete();
      await pbFut;
      expect(engine.isPlaybackPrepared(timbres: ['guitar']), isFalse);
      expect(engine.isPlaybackPrepared(includeDrums: true), isFalse);

      // 4. Mid-flight cancellation in prepareTrack returns false and does NOT poison cache.
      var trackCancelled = false;
      final gate2 = Completer<void>();
      AudioEngine.testPrepareHook = () => gate2.future;
      final trkFut = engine.prepareTrack(
        spec,
        interactiveTimbres: ['guitar'],
        isCancelled: () => trackCancelled,
      );
      trackCancelled = true;
      gate2.complete();
      expect(await trkFut, isFalse);
      expect(engine.isTrackPrepared(spec), isFalse);
      expect(engine.isPlaybackPrepared(timbres: ['guitar']), isFalse);

      // 5. Subsequent healthy run succeeds cleanly!
      AudioEngine.testPrepareHook = () async {};
      expect(await engine.prepareTrack(spec, interactiveTimbres: ['guitar']), isTrue);
      expect(engine.isTrackPrepared(spec), isTrue);
      expect(engine.isPlaybackPrepared(timbres: ['guitar']), isTrue);
    });

    test('native track driver: post-EOF cached replay seeks to 0 without rebinding source', () async {
      final driver = _FakeTrackPlayerDriver();
      AudioEngine.testTrackPlayerDriver = driver;
      addTearDown(() {
        AudioEngine.testTrackPlayerDriver = null;
        engine.resetPreparedCacheForTest();
        driver.dispose();
      });
      engine.resetPreparedCacheForTest();

      final spec = makeSpec(60);
      expect(await engine.prepareTrack(spec), isTrue);
      expect(engine.isTrackPrepared(spec), isTrue);
      expect(driver.calls.where((c) => c == 'setSource').length, 1);

      driver.calls.clear();
      await engine.playPreparedTrack(spec);
      expect(engine.isTrackPlaying, isTrue);
      expect(engine.activeTrackPositionSec, isNotNull);
      expect(driver.calls, containsAllInOrder(['setReleaseMode:stop', 'setVolume:1.0', 'seek:0', 'resume']));
      expect(driver.calls.where((c) => c == 'setSource'), isEmpty, reason: 'already bound');
      expect(driver.maxConcurrentOps, 1);

      // Simulate natural EOF from native AudioPlayer.
      driver.emitComplete();
      await Future<void>.delayed(Duration.zero);
      expect(engine.isTrackPlaying, isFalse);
      expect(engine.activeTrackPositionSec, isNull);

      // Replaying the same cached track with startOffsetSec == 0.0 MUST seek(0) before resume().
      driver.calls.clear();
      await engine.playPreparedTrack(spec);
      expect(engine.isTrackPlaying, isTrue);
      expect(engine.activeTrackPositionSec, isNotNull);
      expect(driver.calls.where((c) => c == 'setSource'), isEmpty, reason: 'cached source stays bound');
      final seekIdx = driver.calls.indexOf('seek:0');
      final resumeIdx = driver.calls.indexOf('resume');
      expect(seekIdx, greaterThanOrEqualTo(0), reason: 'post-EOF replay must unconditionally seek(0)');
      expect(resumeIdx, greaterThan(seekIdx));
      expect(driver.maxConcurrentOps, 1);
    });

    test('native track driver: token-serialized rapid restart, stale completion filtering & clock arming', () async {
      final driver = _FakeTrackPlayerDriver();
      AudioEngine.testTrackPlayerDriver = driver;
      addTearDown(() {
        AudioEngine.testTrackPlayerDriver = null;
        engine.resetPreparedCacheForTest();
        driver.dispose();
      });
      engine.resetPreparedCacheForTest();

      const spec = AudioTrackSpec(
        durationSec: 6.0,
        leadInSec: 0.08,
        events: [
          AudioTrackEvent(startSec: 0.0, durationSec: 0.4, midi: 60, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 2.0, durationSec: 0.4, midi: 64, timbre: 'piano', volume: 0.85),
          AudioTrackEvent(startSec: 3.5, durationSec: 0.4, midi: 67, timbre: 'piano', volume: 0.85),
        ],
      );

      expect(await engine.prepareTrack(spec), isTrue);
      await engine.playPreparedTrack(spec);
      expect(engine.isTrackPlaying, isTrue);
      expect(engine.activeTrackPositionSec, isNotNull);

      // 1. Loop-wrap restart paused mid-seek: activeTrackPositionSec MUST stay null (no -0.08 glitch),
      //    no racing un-awaited seek:0 may fire, and stale onPlayerComplete / onPositionChanged must be ignored.
      driver.calls.clear();
      final seekGate = Completer<void>();
      driver.seekGate = seekGate;

      final wrap1 = engine.playPreparedTrack(spec, startOffsetSec: 2.0);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(engine.isTrackPlaying, isTrue);
      expect(engine.activeTrackPositionSec, isNull,
          reason: 'must never expose premature -leadInSec before seek+resume arm the clock');
      expect(driver.calls, containsAllInOrder(['pause', 'setReleaseMode:stop', 'setVolume:1.0', 'seek:2080']));
      expect(driver.calls.where((c) => c == 'seek:0'), isEmpty,
          reason: 'playPreparedTrack must not spawn an un-awaited stopTrack seek(0)');
      expect(driver.maxConcurrentOps, 1);

      // Emit a stale EOF completion & a stale old-position tick from the earlier token while seeking.
      driver.emitComplete();
      driver.emitPosition(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);
      expect(engine.isTrackPlaying, isTrue, reason: 'stale onPlayerComplete from earlier token is ignored');
      expect(engine.activeTrackPositionSec, isNull);

      // 2. Rapid second restart BEFORE wrap1 seek finishes: wrap1 cancels cleanly without calling resume,
      //    and wrap2 executes sequentially to 3.5 s (+0.08 s lead-in = 3580 ms).
      final wrap2 = engine.playPreparedTrack(spec, startOffsetSec: 3.5);
      driver.seekGate = null;
      seekGate.complete();
      await Future.wait([wrap1, wrap2]);

      expect(driver.maxConcurrentOps, 1, reason: 'all native AudioPlayer ops stay strictly serialized');
      final seek2080Idx = driver.calls.indexOf('seek:2080');
      final seek3580Idx = driver.calls.indexOf('seek:3580');
      expect(seek2080Idx, greaterThanOrEqualTo(0));
      expect(seek3580Idx, greaterThan(seek2080Idx));
      expect(driver.calls.sublist(seek2080Idx, seek3580Idx), isNot(contains('resume')),
          reason: 'superseded token must not call resume()');
      expect(driver.calls.sublist(seek3580Idx), contains('resume'));
      final pos = engine.activeTrackPositionSec;
      expect(pos, isNotNull);
      expect(pos!, greaterThanOrEqualTo(3.49));
      expect(pos, lessThan(3.9), reason: 'stale 5s position tick must not corrupt drift');

      // 3. stopTrack() while seek is in flight cancels resume cleanly.
      driver.calls.clear();
      final stopSeekGate = Completer<void>();
      driver.seekGate = stopSeekGate;
      final cancelledPlay = engine.playPreparedTrack(spec, startOffsetSec: 1.0);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      engine.stopTrack();
      driver.seekGate = null;
      stopSeekGate.complete();
      await cancelledPlay;
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(engine.isTrackPlaying, isFalse);
      expect(engine.activeTrackPositionSec, isNull);
      expect(driver.calls, isNot(contains('resume')));
      expect(driver.maxConcurrentOps, 1);

      // 4. stopTrack() while resume() is in flight immediately pauses and leaves clock disarmed.
      driver.calls.clear();
      final resumeGate = Completer<void>();
      driver.resumeGate = resumeGate;
      final lateStopPlay = engine.playPreparedTrack(spec, startOffsetSec: 1.0);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(engine.activeTrackPositionSec, isNull);
      engine.stopTrack();
      driver.resumeGate = null;
      resumeGate.complete();
      await lateStopPlay;
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(engine.isTrackPlaying, isFalse);
      expect(engine.activeTrackPositionSec, isNull);
      final lateResumeIdx = driver.calls.indexOf('resume');
      expect(lateResumeIdx, greaterThanOrEqualTo(0));
      expect(driver.calls.sublist(lateResumeIdx + 1), contains('pause'),
          reason: 'superseded in-flight resume must immediately pause');
      expect(driver.maxConcurrentOps, 1);
    });
  });

  // ===========================================================================
  group('audioLoadingBanner widget', () {
    for (final entry in <(String, Size, bool)>[
      ('360x740 mobile', const Size(360, 740), true),
      ('1280x800 tablet', const Size(1280, 800), false),
    ]) {
      testWidgets('renders progress, detail & Cancel cleanly at ${entry.$1}', (tester) async {
        tester.view.physicalSize = entry.$2;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var cancelTapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: UITheme.buildThemeData(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    audioLoadingBanner(
                      label: 'Caching full track…',
                      progress: 0.65,
                      detail: 'Mixing track',
                      onCancel: () => cancelTapped++,
                      compact: entry.$3,
                    ),
                    const SizedBox(height: 12),
                    audioLoadingBanner(
                      key: const Key('audio_loading_banner_spinner'),
                      label: 'Preparing audio…',
                      detail: 'Warming voices',
                      onCancel: () => cancelTapped++,
                      compact: entry.$3,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('audio_loading_banner')), findsOneWidget);
        expect(find.text('65%'), findsOneWidget);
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
          reason: 'determinate progress banner uses StorybookProgressBar with zero idle spinner',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('audio_loading_banner_spinner')),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        if (entry.$3) {
          expect(find.textContaining('Mixing track'), findsNothing);
        } else {
          expect(find.textContaining('Mixing track'), findsOneWidget);
        }

        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('audio_loading_banner')),
            matching: find.byKey(const Key('audio_loading_cancel_btn')),
          ),
        );
        await tester.pump();
        expect(cancelTapped, 1);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
