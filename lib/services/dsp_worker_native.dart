import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../dsp/acoustic_coach.dart';
import '../dsp/yin_detector.dart';

typedef DspAnalyzeFn = Map<String, dynamic> Function(
  List<double> samples,
  int sampleRate, {
  double minFreq,
  double maxFreq,
});

/// Native persistent background [Isolate] DSP worker for [MicPitchEngine].
class DspWorker {
  DspWorker({
    required this.analyzeSync,
    required this.onFrameResult,
  });

  final DspAnalyzeFn analyzeSync;
  final void Function(int gen, Map<String, dynamic> res) onFrameResult;

  Isolate? _worker;
  SendPort? _workerPort;
  ReceivePort? _workerInbox;
  Completer<SendPort>? _workerReady;
  bool _busy = false;

  bool get isBusy => _busy;
  bool get isRunning => _workerPort != null;

  Future<bool> ensureStarted() async {
    try {
      final port = await _ensureWorker();
      return port != null;
    } catch (_) {
      return false;
    }
  }

  bool dispatchFrame({
    required int gen,
    required int sampleRate,
    required Float64List frame,
    required double minFreq,
    required double maxFreq,
  }) {
    final port = _workerPort;
    if (port == null) return false;
    if (_busy) return true; // Drop frame rather than queueing back-pressure.
    _busy = true;
    port.send([
      gen,
      sampleRate,
      TransferableTypedData.fromList([frame]),
      minFreq,
      maxFreq,
    ]);
    return true;
  }

  Future<Map<String, dynamic>> analyzeOnce(
    List<double> samples,
    int sampleRate, {
    double minFreq = 70.0,
    double maxFreq = 1250.0,
  }) async {
    SendPort? port;
    try {
      port = await _ensureWorker();
    } catch (_) {
      port = null;
    }
    if (port == null) {
      return analyzeSync(samples, sampleRate, minFreq: minFreq, maxFreq: maxFreq);
    }
    final reply = ReceivePort();
    port.send([
      -1,
      sampleRate,
      TransferableTypedData.fromList([Float64List.fromList(samples)]),
      minFreq,
      maxFreq,
      reply.sendPort,
    ]);
    final msg = await reply.first as List;
    reply.close();
    final res = msg[1] as Map;
    return {
      'yin': Map<String, dynamic>.from(res['yin'] as Map),
      'features': Map<String, dynamic>.from(res['features'] as Map),
    };
  }

  Future<SendPort?> _ensureWorker() async {
    if (_workerPort != null) return _workerPort;
    if (_workerReady != null) return _workerReady!.future;
    final ready = _workerReady = Completer<SendPort>();
    final inbox = _workerInbox = ReceivePort();
    inbox.listen(_onMessage);
    try {
      _worker = await Isolate.spawn(_workerMain, inbox.sendPort, debugName: 'MicPitchDSP');
    } catch (e) {
      debugPrint('MicPitchEngine: isolate unavailable ($e) — using synchronous DSP.');
      inbox.close();
      _workerInbox = null;
      _workerReady = null;
      if (!ready.isCompleted) ready.completeError(e);
      return null;
    }
    return ready.future;
  }

  void _onMessage(dynamic msg) {
    if (msg is SendPort) {
      _workerPort = msg;
      if (!(_workerReady?.isCompleted ?? true)) _workerReady!.complete(msg);
      return;
    }
    if (msg is! List || msg.length < 2) return;
    _busy = false;
    final gen = msg[0] as int;
    final res = msg[1] as Map;
    onFrameResult(gen, {
      'yin': Map<String, dynamic>.from(res['yin'] as Map),
      'features': Map<String, dynamic>.from(res['features'] as Map),
    });
  }

  void shutdown() {
    _workerPort?.send('quit');
    _worker?.kill(priority: Isolate.beforeNextEvent);
    _worker = null;
    _workerPort = null;
    _workerInbox?.close();
    _workerInbox = null;
    _workerReady = null;
    _busy = false;
  }

  static void _workerMain(SendPort mainPort) {
    final inbox = ReceivePort();
    mainPort.send(inbox.sendPort);
    inbox.listen((dynamic msg) {
      if (msg == 'quit') {
        inbox.close();
        return;
      }
      if (msg is! List || msg.length < 5) return;
      final gen = msg[0] as int;
      final sr = msg[1] as int;
      final data = (msg[2] as TransferableTypedData).materialize().asFloat64List();
      final yin = YinDetector.detectPitch(
        data,
        sr,
        minFreq: msg[3] as double,
        maxFreq: msg[4] as double,
        threshold: 0.16,
        minRms: 0.012,
      );
      final yinRms = (yin['rms'] as num).toDouble();
      Map<String, dynamic> features = const {};
      if (yin['detected'] == true || yinRms >= AcousticCoach.silenceRmsGate) {
        features = AcousticCoach.analyzeFrame(data, sr.toDouble(), yin);
      }
      final res = {'yin': yin, 'features': features};
      final replyTo = msg.length > 5 && msg[5] is SendPort ? msg[5] as SendPort : mainPort;
      replyTo.send([gen, res]);
    });
  }
}
