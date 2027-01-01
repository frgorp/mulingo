import 'dart:math' as math;
import 'dart:ui' show Color;

import '../services/audio_engine.dart';

/// Pure-Dart real-time vocal contour diagnostics for the Singing flagship coach.
///
/// Feed one pitch frame at a time while the learner sings a phrase / karaoke chart:
/// `analyzer.feedSample(targetMidi, sungMidiFloat, centsErr, rms, dt)`; it segments the
/// stream into target-note "holds" and measures:
///   - Onset Scoop    : entry starts > 30c flat and rises toward the target within 0.25s
///   - Sustain Drift  : avg cents change between 1st/2nd half of notes held >= 0.5s
///   - Leap Overshoot : on intervals >= 4 semitones, flying > 30c past before settling
///   - Steadiness     : share of voiced frames within +-25c, average absolute cents error
/// [summarize] turns the stats into ONE friendly, prioritized badge + tip.
class VocalCoachAnalyzer {
  static const double onsetWindowSec = 0.25;
  static const double scoopCents = 30.0;
  static const double scoopRiseCents = 15.0;
  static const double overshootCents = 30.0;
  static const double overshootWindowSec = 0.45;
  static const double settleCents = 35.0;
  static const int leapSemitones = 4;
  static const double sustainMinSec = 0.5;
  static const double driftSkipOnsetSec = 0.12;
  static const double steadyCents = 25.0;
  static const double wrongNoteCents = 350.0;
  static const int minValidSamples = 8;
  static const double driftIssueCents = 12.0;
  static const double freeHoldSemitones = 0.6;
  static const double freeSilenceBreakSec = 0.3;
  static const int liveWindow = 24;

  static const Color colGood = Color(0xFF6EEB83);
  static const Color colFlat = Color(0xFF7CE8FF);
  static const Color colSharp = Color(0xFFFFB86C);
  static const Color colGold = Color(0xFFF6CE73);

  // --- Aggregate statistics ---
  int sampleCount = 0;
  int steadyCount = 0;
  double sumAbsCents = 0.0;
  double sumSignedCents = 0.0;
  int scoopCount = 0;
  int overshootCount = 0;
  int leapCount = 0;
  int noteCount = 0;
  int driftNoteCount = 0;
  double driftSumCents = 0.0;
  double totalVoicedSec = 0.0;

  // --- Current segment state ---
  int _segTarget = -1;
  int _segKey = -1;
  int _segPrevTarget = -1;
  double _segTime = 0.0;
  double _segSilence = 0.0;
  List<_VSample> _segSamples = [];
  int _lastFinishedTarget = -1;

  // --- Live hint state ---
  final List<double> _recent = [];
  String _lastEvent = '';
  double _lastEventAge = 99.0;
  int _freeTarget = -1;

  /// Last event label (`scoop` | `overshoot` | `flat_drift` | `sharp_drift`), for UI/tests.
  String get lastEvent => _lastEvent;

  void reset() {
    sampleCount = 0;
    steadyCount = 0;
    sumAbsCents = 0.0;
    sumSignedCents = 0.0;
    scoopCount = 0;
    overshootCount = 0;
    leapCount = 0;
    noteCount = 0;
    driftNoteCount = 0;
    driftSumCents = 0.0;
    totalVoicedSec = 0.0;
    _segTarget = -1;
    _segKey = -1;
    _segPrevTarget = -1;
    _segTime = 0.0;
    _segSilence = 0.0;
    _segSamples = [];
    _lastFinishedTarget = -1;
    _recent.clear();
    _lastEvent = '';
    _lastEventAge = 99.0;
    _freeTarget = -1;
  }

  /// Feeds one pitch frame.
  /// - [targetMidi] < 0 means "no target right now" (rest) and closes the current note.
  /// - [sungMidiFloat] <= 0 (or [rms] below the silence gate) marks an unvoiced frame.
  /// - [segmentKey] distinguishes consecutive repeated notes of the same pitch.
  void feedSample(int targetMidi, double sungMidiFloat, double centsErr, double rms, double dt,
      [int segmentKey = -1]) {
    final step = dt.clamp(0.0, 0.25).toDouble();
    _lastEventAge += step;
    if (targetMidi < 0) {
      _finishSegment();
      _segTarget = -1;
      _segKey = -1;
      return;
    }
    if (targetMidi != _segTarget || segmentKey != _segKey) {
      _finishSegment();
      _segPrevTarget = _segTarget >= 0 ? _segTarget : _lastFinishedTarget;
      _segTarget = targetMidi;
      _segKey = segmentKey;
      _segTime = 0.0;
      _segSilence = 0.0;
      _segSamples = [];
    }

    _segTime += step;
    final voiced = sungMidiFloat > 0.0 && (rms < 0.0 || rms >= 0.003);
    if (!voiced) {
      _segSilence += step;
      return;
    }
    _segSilence = 0.0;
    final c = centsErr;
    if (c.abs() > wrongNoteCents) return;
    sampleCount++;
    totalVoicedSec += step;
    sumAbsCents += c.abs();
    sumSignedCents += c;
    if (c.abs() <= steadyCents) steadyCount++;
    _segSamples.add(_VSample(_segTime, c));
    _recent.add(c);
    if (_recent.length > liveWindow) _recent.removeAt(0);
  }

  /// Free-tuner variant (no target): holds the nearest note with hysteresis so a held note
  /// wobbling around +-50c stays ONE segment, and silence > 0.3s starts a fresh onset.
  void feedFreeSample(double sungMidiFloat, double rms, double dt) {
    final voiced = sungMidiFloat > 0.0 && (rms < 0.0 || rms >= 0.003);
    if (!voiced) {
      if (_segTarget >= 0) {
        feedSample(_segTarget, -1.0, 0.0, rms, dt, _segKey);
        if (_segSilence >= freeSilenceBreakSec) {
          feedSample(-1, -1.0, 0.0, rms, 0.0);
          _freeTarget = -1;
        }
      }
      return;
    }
    if (_freeTarget < 0 || (sungMidiFloat - _freeTarget).abs() > freeHoldSemitones) {
      _freeTarget = sungMidiFloat.round();
    }
    final cents = (sungMidiFloat - _freeTarget) * 100.0;
    feedSample(_freeTarget, sungMidiFloat, cents, rms, dt);
  }

  /// Convenience: feed a MicPitchEngine/YIN info map against [targetMidi].
  void feedPitchInfo(int targetMidi, Map<String, dynamic> info, double dt, [int segmentKey = -1]) {
    final detected = info['detected'] == true;
    final mf = detected ? ((info['midi_float'] as num?)?.toDouble() ?? -1.0) : -1.0;
    final rms = (info['rms'] as num?)?.toDouble() ?? -1.0;
    final cents = (mf > 0.0 && targetMidi >= 0) ? (mf - targetMidi) * 100.0 : 0.0;
    feedSample(targetMidi, mf, cents, rms, dt, segmentKey);
  }

  /// Closes the active note so its scoop / drift / overshoot get counted.
  void flush() {
    _finishSegment();
    _segTarget = -1;
    _segKey = -1;
  }

  void _finishSegment() {
    if (_segTarget < 0) return;
    final samples = _segSamples;
    final tgt = _segTarget;
    final prev = _segPrevTarget;
    _segSamples = [];
    _lastFinishedTarget = tgt;
    if (samples.length < 2) return;
    noteCount++;

    final t0 = samples.first.t;
    final tEnd = samples.last.t;
    final c0 = samples.first.c;
    final interval = prev >= 0 ? tgt - prev : 0;
    final isLeap = interval.abs() >= leapSemitones;

    // Settled pitch = mean of the final 40% of the note
    final tailStart = (samples.length * 0.6).floor().clamp(1, samples.length - 1);
    var tailSum = 0.0;
    for (var i = tailStart; i < samples.length; i++) {
      tailSum += samples[i].c;
    }
    final tailMean = tailSum / (samples.length - tailStart);

    // --- Leap Overshoot ---
    var overshot = false;
    if (isLeap) {
      leapCount++;
      final dir = interval > 0 ? 1.0 : -1.0;
      var peakPast = 0.0;
      var peakIdx = -1;
      for (var i = 0; i < samples.length; i++) {
        final s = samples[i];
        if (s.t - t0 > overshootWindowSec) break;
        final past = s.c * dir;
        if (past > peakPast) {
          peakPast = past;
          peakIdx = i;
        }
      }
      if (peakPast > overshootCents &&
          peakIdx >= 0 &&
          peakIdx < samples.length - 1 &&
          tailMean.abs() <= settleCents) {
        overshot = true;
        overshootCount++;
        _markEvent('overshoot');
      }
    }

    // --- Onset Scoop (from below, rising toward target within the first 0.25s) ---
    if (!overshot && c0 < -scoopCents) {
      var bestRise = c0;
      for (final s in samples) {
        if (s.t - t0 > onsetWindowSec) break;
        bestRise = math.max(bestRise, s.c);
      }
      if (bestRise - c0 >= scoopRiseCents && tailMean > c0 + scoopRiseCents) {
        scoopCount++;
        _markEvent('scoop');
      }
    }

    // --- Sustain Pitch Drift (notes held >= 0.5s) ---
    if (tEnd - t0 >= sustainMinSec) {
      final bodyT0 = t0 + driftSkipOnsetSec;
      final midT = bodyT0 + (tEnd - bodyT0) * 0.5;
      var aSum = 0.0, bSum = 0.0;
      var aN = 0, bN = 0;
      for (final s in samples) {
        if (s.t < bodyT0) continue;
        if (s.t < midT) {
          aSum += s.c;
          aN++;
        } else {
          bSum += s.c;
          bN++;
        }
      }
      if (aN >= 2 && bN >= 2) {
        final drift = bSum / bN - aSum / aN;
        driftSumCents += drift;
        driftNoteCount++;
        if (drift <= -driftIssueCents * 1.5) {
          _markEvent('flat_drift');
        } else if (drift >= driftIssueCents * 1.5) {
          _markEvent('sharp_drift');
        }
      }
    }
  }

  void _markEvent(String ev) {
    _lastEvent = ev;
    _lastEventAge = 0.0;
  }

  double get driftCents => driftNoteCount > 0 ? driftSumCents / driftNoteCount : 0.0;
  double get avgAbsCents => sampleCount > 0 ? sumAbsCents / sampleCount : 0.0;
  double get steadyRatio => sampleCount > 0 ? steadyCount / sampleCount : 0.0;

  /// Phrase / song session summary: ONE prioritized badge + tip plus raw stats.
  Map<String, dynamic> summarize() {
    final valid = sampleCount >= minValidSamples;
    final avgAbs = avgAbsCents;
    final drift = driftCents;
    final steady = steadyRatio;
    var issue = 'steady';
    var badge = 'Rock-Steady Pitch';
    var tip = '';

    if (!valid) {
      tip = 'Sing a few longer notes so your vocal coach can listen in!';
      badge = 'Keep Singing';
    } else {
      final notesF = math.max(1.0, noteCount.toDouble());
      final scoopRatio = scoopCount / notesF;
      final overshootRatio = overshootCount / math.max(1.0, leapCount.toDouble());
      if (avgAbs > 60.0) {
        issue = 'wide_pitch';
      } else if (driftNoteCount >= 1 && drift <= -driftIssueCents) {
        issue = 'flat_drift';
      } else if (driftNoteCount >= 1 && drift >= driftIssueCents) {
        issue = 'sharp_drift';
      } else if (scoopCount >= 2 && scoopRatio >= 0.25) {
        issue = 'onset_scoop';
      } else if (overshootCount >= 1 && overshootRatio >= 0.34) {
        issue = 'overshoot';
      } else if (avgAbs > 32.0 || steady < 0.45) {
        issue = 'wide_pitch';
      } else if (scoopCount >= 1 && scoopRatio >= 0.5) {
        issue = 'onset_scoop';
      }

      switch (issue) {
        case 'flat_drift':
          badge = 'Breath Support';
          tip = 'Long notes drifted ${drift.abs().round()}c flat — steady belly breath on holds!';
        case 'sharp_drift':
          badge = 'Relaxed Holds';
          tip = 'Long notes crept ${drift.abs().round()}c sharp — relax your throat and keep the '
              'air easy on holds!';
        case 'onset_scoop':
          badge = 'Clean Onsets';
          tip = 'Scooped up into $scoopCount note${scoopCount == 1 ? '' : 's'} — hear the pitch '
              'first, then land right on top of it!';
        case 'overshoot':
          badge = 'Leap Accuracy';
          tip = 'Overshot $overshootCount of $leapCount big leap${leapCount == 1 ? '' : 's'} — aim '
              'for the center and lighten up before jumping!';
        case 'wide_pitch':
          badge = 'Pitch Focus';
          tip = 'Pitch wandered about ${avgAbs.round()}c off center — hum the note softly first, '
              'then match it!';
        default:
          badge = 'Rock-Steady Pitch';
          tip = 'Rock-steady pitch! ${(steady * 100.0).round()}% of your singing sat right in the '
              'center — lovely breath control!';
      }
    }

    return {
      'valid': valid,
      'issue': issue,
      'badge': badge,
      'tip': tip,
      'avg_abs_cents': avgAbs,
      'drift_cents': drift,
      'scoop_count': scoopCount,
      'overshoot_count': overshootCount,
      'leap_count': leapCount,
      'note_count': noteCount,
      'steady_ratio': steady,
      'sample_count': sampleCount,
    };
  }

  /// Short live badge for the dark pitch lane corner: `{badge, color}` (`''` when nothing to say).
  Map<String, dynamic> getLiveHint() {
    if (_lastEventAge < 1.6) {
      switch (_lastEvent) {
        case 'scoop':
          return {'badge': 'SCOOPED IN ▲', 'color': colFlat};
        case 'overshoot':
          return {'badge': 'OVERSHOT LEAP', 'color': colSharp};
        case 'flat_drift':
          return {'badge': 'SAGGING FLAT', 'color': colFlat};
        case 'sharp_drift':
          return {'badge': 'CREEPING SHARP', 'color': colSharp};
      }
    }
    if (_recent.length < 6) return {'badge': '', 'color': colGood};
    var s = 0.0, a = 0.0;
    for (final c in _recent) {
      s += c;
      a += c.abs();
    }
    final mean = s / _recent.length;
    final meanAbs = a / _recent.length;
    var varSum = 0.0;
    for (final c in _recent) {
      varSum += (c - mean) * (c - mean);
    }
    final std = math.sqrt(varSum / _recent.length);
    if (meanAbs <= 18.0 && std <= 15.0) return {'badge': 'STEADY ✓', 'color': colGood};
    if (mean <= -25.0) return {'badge': 'BIT FLAT ▲', 'color': colFlat};
    if (mean >= 25.0) return {'badge': 'BIT SHARP ▼', 'color': colSharp};
    if (std > 22.0) return {'badge': 'WOBBLY TONE', 'color': colGold};
    return {'badge': 'ALMOST THERE', 'color': colGold};
  }

  // ===========================================================================
  // STATIC HELPERS
  // ===========================================================================

  /// Finds the semitone shift in `[-maxShift, +maxShift]` that places the most melody notes
  /// inside `[lowMidi, highMidi]`. Ties prefer the smallest `|shift|` (0 when the song already
  /// fits), then the shift whose melody center sits closest to the middle of the singer's range.
  static int computeOptimalTranspose(
    List<int> midis,
    int lowMidi,
    int highMidi, {
    int maxShift = 7,
  }) {
    if (midis.isEmpty) return 0;
    final lo = math.min(lowMidi, highMidi);
    final hi = math.max(lowMidi, highMidi);
    final cap = maxShift.abs();
    final notes = <int>[];
    var sumM = 0.0;
    for (final m in midis) {
      if (m <= 0) continue;
      notes.add(m);
      sumM += m;
    }
    if (notes.isEmpty) return 0;
    final songCenter = sumM / notes.length;
    final rangeCenter = 0.5 * (lo + hi);

    var bestShift = 0;
    var bestCount = -1;
    var bestAbs = cap + 1;
    var bestCenterErr = 9999.0;
    for (var shift = -cap; shift <= cap; shift++) {
      var cnt = 0;
      for (final m in notes) {
        final sm = m + shift;
        if (sm >= lo && sm <= hi) cnt++;
      }
      final absS = shift.abs();
      final centerErr = (songCenter + shift - rangeCenter).abs();
      var better = false;
      if (cnt > bestCount) {
        better = true;
      } else if (cnt == bestCount) {
        if (absS < bestAbs) {
          better = true;
        } else if (absS == bestAbs && centerErr < bestCenterErr - 0.001) {
          better = true;
        }
      }
      if (better) {
        bestShift = shift;
        bestCount = cnt;
        bestAbs = absS;
        bestCenterErr = centerErr;
      }
    }
    return bestShift;
  }

  /// Preview playback notes for the Vocal Range Finder summary: `[low, home, high, home]`.
  static List<int> buildRangePreviewNotes(int lowMidi, int homeMidi, int highMidi) {
    final lo = math.min(lowMidi, highMidi).clamp(36, 96);
    final hi = math.max(lowMidi, highMidi).clamp(lo, 96);
    final home = homeMidi.clamp(lo, hi);
    return [lo, home, hi, home];
  }

  /// Do–Mi–Sol–high Do arpeggio in the home key: `[root, root+4, root+7, root+12]`.
  static List<int> buildKeyAnchorNotes(int rootMidi) {
    final r = rootMidi.clamp(36, 84);
    return [r, r + 4, r + 7, r + 12];
  }

  /// Plays a ~1-second soft piano Do–Mi–Sol–Do anchor so the singer's ear locks onto the key.
  static void playTonalAnchor(int rootMidi, {double stepSec = 0.22, double noteDur = 0.42}) {
    AudioEngine.instance.playArpeggio(buildKeyAnchorNotes(rootMidi),
        stepSec: stepSec, noteDuration: noteDur, timbre: 'piano');
  }
}

class _VSample {
  const _VSample(this.t, this.c);
  final double t;
  final double c;
}
