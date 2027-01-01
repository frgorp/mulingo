import 'dart:math' as math;
import 'dart:typed_data';

import '../core/music_theory.dart';

/// Pure-Dart YIN fundamental frequency estimator (de Cheveigné & Kawahara, 2002) with:
///   - RMS silence gate (+ clip ratio for the Acoustic Tone Coach)
///   - Adaptive 2x box-filter decimation (44.1 kHz -> 22.05 kHz) for >= 1024-sample
///     high-rate buffers (4x fewer inner-loop ops + mild anti-aliasing)
///   - Incremental Early-Exit CMND search (stops as soon as the first dip below
///     `threshold` passes its local minimum)
///   - Parabolic sub-sample interpolation (< 1 cent typical singing error)
///
/// Everything runs on reusable [Float64List] scratch buffers so a 2048-sample frame
/// analyses in well under 1 ms (safe to call from a background `Isolate`).
class YinDetector {
  YinDetector._();

  static const double clipThreshold = 0.94;

  // Reusable scratch buffers (per isolate) so steady-state detection allocates nothing big.
  static Float64List _work = Float64List(0);
  static Float64List _cmnd = Float64List(0);

  /// Root-mean-square level of a PCM frame (-1..1 floats).
  static double computeRms(List<double> samples) {
    final n = samples.length;
    if (n == 0) return 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < n; i++) {
      final s = samples[i];
      sumSq += s * s;
    }
    return math.sqrt(sumSq / n);
  }

  /// Empty (undetected) pitch result with every key the UI expects.
  static Map<String, dynamic> emptyResult({double rms = 0.0, double clipRatio = 0.0}) {
    return {
      'detected': false,
      'frequency': 0.0,
      'confidence': 0.0,
      'rms': rms,
      'midi_float': -1.0,
      'midi_nearest': -1,
      'note_name': '',
      'full_name': '',
      'solfege': '',
      'cents': 0.0,
      'clip_ratio': clipRatio,
    };
  }

  /// Detects the fundamental pitch of [samples] (mono floats in -1..1).
  ///
  /// Returns `{detected, frequency, confidence, rms, midi_float, midi_nearest,
  /// note_name, full_name, solfege, cents, clip_ratio}`.
  static Map<String, dynamic> detectPitch(
    List<double> samples,
    int sampleRate, {
    double minFreq = 65.0,
    double maxFreq = 1600.0,
    double threshold = 0.15,
    double minRms = 0.008,
  }) {
    return detect(
      samples,
      sampleRate.toDouble(),
      minFreq: minFreq,
      maxFreq: maxFreq,
      threshold: threshold,
      rmsGate: minRms,
    );
  }

  /// Fractional-sample-rate entry point for YIN pitch detection.
  static Map<String, dynamic> detect(
    List<double> samples,
    double sampleRate, {
    double minFreq = 65.0,
    double maxFreq = 1600.0,
    double threshold = 0.15,
    double rmsGate = 0.008,
  }) {
    final n = samples.length;
    if (n < 256 || sampleRate <= 0.0 || minFreq <= 0.0 || maxFreq <= minFreq) {
      return emptyResult();
    }

    // Adaptive 2x box-filter decimation for lower/mid-range instruments
    // (sampleRate >= 32 kHz, buffer >= 1024, maxFreq <= 1650 Hz).
    // High-register instruments (Flute / Dizi up to 2400 Hz, Violin up to 2200 Hz)
    // keep full sample-rate lag precision so upper-octave notes (D6–A6) lock cleanly.
    final useDec2 = sampleRate >= 32000.0 && n >= 1024 && maxFreq <= 1650.0;
    final workN = useDec2 ? n ~/ 2 : n;
    final workSr = useDec2 ? sampleRate * 0.5 : sampleRate;
    if (_work.length < workN) _work = Float64List(workN);
    final work = _work;

    var sumSq = 0.0;
    var clipCount = 0;
    if (useDec2) {
      for (var i = 0; i < workN; i++) {
        final s0 = samples[i * 2];
        final s1 = samples[i * 2 + 1];
        sumSq += s0 * s0 + s1 * s1;
        if (s0 >= clipThreshold || s0 <= -clipThreshold) clipCount++;
        if (s1 >= clipThreshold || s1 <= -clipThreshold) clipCount++;
        work[i] = 0.5 * (s0 + s1);
      }
    } else {
      for (var i = 0; i < n; i++) {
        final s = samples[i];
        sumSq += s * s;
        if (s >= clipThreshold || s <= -clipThreshold) clipCount++;
        work[i] = s;
      }
    }
    final usedSamples = useDec2 ? workN * 2 : n;
    final rms = math.sqrt(sumSq / usedSamples);
    final clipRatio = clipCount / usedSamples;
    if (rms < rmsGate) {
      return emptyResult(rms: rms, clipRatio: clipRatio);
    }

    final halfN = workN ~/ 2;
    final minLag = math.max(2, (workSr / maxFreq).floor());
    final maxLag = math.min(halfN - 1, (workSr / minFreq).ceil());
    if (maxLag <= minLag + 2) {
      return emptyResult(rms: rms, clipRatio: clipRatio);
    }

    if (_cmnd.length < maxLag + 2) _cmnd = Float64List(maxLag + 2);
    final cmnd = _cmnd;
    cmnd[0] = 1.0;

    var runningSum = 0.0;
    var belowThreshold = false;
    var tauEstimate = -1;
    var bestVal = 1.0;
    var bestTau = -1;
    var computedMax = 0;

    for (var tau = 1; tau <= maxLag; tau++) {
      computedMax = tau;
      var diffSum = 0.0;
      for (var j = 0; j < halfN; j++) {
        final delta = work[j] - work[j + tau];
        diffSum += delta * delta;
      }
      runningSum += diffSum;
      final cval = runningSum > 0.0 ? (diffSum * tau / runningSum) : 1.0;
      cmnd[tau] = cval;

      if (tau >= minLag) {
        if (cval < bestVal) {
          bestVal = cval;
          bestTau = tau;
        }
        if (!belowThreshold) {
          if (cval < threshold) belowThreshold = true;
        } else if (cval >= cmnd[tau - 1]) {
          // cmnd[tau - 1] was the exact local minimum; cmnd[tau] is available for interpolation.
          tauEstimate = tau - 1;
          break;
        }
      }
    }

    if (tauEstimate == -1 && belowThreshold) tauEstimate = computedMax;

    // Fallback: global minimum in range if reasonably periodic
    if (tauEstimate == -1) {
      if (bestVal < 0.28 && bestTau > 0) {
        tauEstimate = bestTau;
      } else {
        return emptyResult(rms: rms, clipRatio: clipRatio);
      }
    }

    // Parabolic interpolation around tauEstimate for sub-sample precision
    var betterTau = tauEstimate.toDouble();
    if (tauEstimate > minLag && tauEstimate < computedMax) {
      final s0 = cmnd[tauEstimate - 1];
      final s1 = cmnd[tauEstimate];
      final s2 = cmnd[tauEstimate + 1];
      final denom = 2.0 * (2.0 * s1 - s2 - s0);
      if (denom.abs() > 1e-9) {
        final shift = (s2 - s0) / denom;
        if (shift.abs() < 1.0) betterTau += shift;
      }
    }
    if (betterTau <= 0.0) return emptyResult(rms: rms, clipRatio: clipRatio);

    final freq = workSr / betterTau;
    if (freq < minFreq || freq > maxFreq) {
      return emptyResult(rms: rms, clipRatio: clipRatio);
    }

    final info = MusicTheory.freqToNoteInfo(freq);
    return {
      'detected': true,
      'frequency': freq,
      'confidence': (1.0 - cmnd[tauEstimate]).clamp(0.0, 1.0).toDouble(),
      'rms': rms,
      'midi_float': info['midi_float'],
      'midi_nearest': info['midi_nearest'],
      'note_name': info['note_name'],
      'full_name': info['full_name'],
      'solfege': info['solfege'],
      'cents': info['cents'],
      'clip_ratio': clipRatio,
    };
  }
}
