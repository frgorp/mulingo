import 'dart:typed_data';

typedef DspAnalyzeFn = Map<String, dynamic> Function(
  List<double> samples,
  int sampleRate, {
  double minFreq,
  double maxFreq,
});

/// Web/non-isolate synchronous DSP worker fallback (~0.07 ms per frame).
class DspWorker {
  DspWorker({
    required this.analyzeSync,
    required this.onFrameResult,
  });

  final DspAnalyzeFn analyzeSync;
  final void Function(int gen, Map<String, dynamic> res) onFrameResult;

  bool get isBusy => false;
  bool get isRunning => false;

  Future<bool> ensureStarted() async => false;

  bool dispatchFrame({
    required int gen,
    required int sampleRate,
    required Float64List frame,
    required double minFreq,
    required double maxFreq,
  }) =>
      false;

  Future<Map<String, dynamic>> analyzeOnce(
    List<double> samples,
    int sampleRate, {
    double minFreq = 70.0,
    double maxFreq = 1250.0,
  }) async =>
      analyzeSync(samples, sampleRate, minFreq: minFreq, maxFreq: maxFreq);

  void shutdown() {}
}
