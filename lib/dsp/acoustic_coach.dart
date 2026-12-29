import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// Optional per-instrument technique override (wired by a future InstrumentRegistry port).
/// Return `null` / empty to fall through to the built-in rules.
typedef TechniqueProvider = Map<String, dynamic>? Function(
    String instrumentId, int targetMidi, Map<String, dynamic> ctx);

/// Pure-Dart real-time Acoustic Tone & Technique Coach (port of
/// `scripts/core/acoustic_coach.gd` + the per-instrument `evaluate_technique` rules from
/// `scripts/instruments/*_module.gd`).
///
/// - [analyzeFrame] extracts fast (< 1 ms) time-domain + fused Goertzel harmonic features
///   (RMS, peak, clipping, zero-crossing noise ratio, aperiodicity, h1..h4 harmonic
///   brightness, octave ratio) plus a 16-band spectral flatness estimate.
/// - [evaluate] / [evaluateTechnique] turn features into ONE gentle learner-friendly tip
///   (bow pressure, breath focus, lip buzz, vocal strain, fret buzz...).
/// - An instance of [AcousticCoach] is a stateful smoother: it keeps a rolling pitch/RMS
///   history and debounces advice so the Tone Coach pill never flickers.
class AcousticCoach {
  static const double clipThreshold = 0.94;
  static const double silenceRmsGate = 0.015;
  static const int historyMax = 6;
  static const int flatnessBands = 16;

  static TechniqueProvider? techniqueProvider;

  static int _hannCacheSize = 0;
  static Float64List _hannCache = Float64List(0);

  // ---------------------------------------------------------------------------
  // Feature extraction
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> emptyFeatures() => {
        'rms': 0.0,
        'peak': 0.0,
        'clip_ratio': 0.0,
        'zcr': 0.0,
        'noise_ratio': 0.0,
        'aperiodicity': 1.0,
        'h1': 0.0,
        'h2': 0.0,
        'h3': 0.0,
        'h4': 0.0,
        'harmonic_brightness': 0.0,
        'octave_ratio': 0.0,
        'spectral_flatness': 0.0,
        'valid': false,
      };

  static Float64List hannWindow(int n) {
    if (_hannCacheSize == n && _hannCache.length == n) return _hannCache;
    final win = Float64List(n);
    final denom = math.max(1.0, (n - 1).toDouble());
    for (var i = 0; i < n; i++) {
      win[i] = 0.5 - 0.5 * math.cos(2.0 * math.pi * i / denom);
    }
    _hannCache = win;
    _hannCacheSize = n;
    return win;
  }

  /// Extracts acoustic features from a mono PCM frame given its YIN result.
  static Map<String, dynamic> analyzeFrame(
    List<double> samples,
    double sampleRate,
    Map<String, dynamic> yinResult, {
    bool computeFlatness = true,
  }) {
    final n = samples.length;
    if (n < 2 || sampleRate <= 0.0) return emptyFeatures();

    final detected = yinResult['detected'] == true;
    final f0 = detected ? _d(yinResult['frequency']) : 0.0;
    final confidence = detected ? _d(yinResult['confidence']).clamp(0.0, 1.0).toDouble() : 0.0;
    final aperiodicity = (1.0 - confidence).clamp(0.0, 1.0).toDouble();

    final nyquistLimit = sampleRate * 0.48;
    final runHarmonics = detected && f0 > 60.0 && f0 < nyquistLimit;
    final useH2 = runHarmonics && f0 * 2.0 < nyquistLimit;
    final useH3 = runHarmonics && f0 * 3.0 < nyquistLimit;
    final useH4 = runHarmonics && f0 * 4.0 < nyquistLimit;

    const tau = 2.0 * math.pi;
    final c1 = runHarmonics ? 2.0 * math.cos(tau * f0 / sampleRate) : 0.0;
    final c2 = useH2 ? 2.0 * math.cos(tau * f0 * 2.0 / sampleRate) : 0.0;
    final c3 = useH3 ? 2.0 * math.cos(tau * f0 * 3.0 / sampleRate) : 0.0;
    final c4 = useH4 ? 2.0 * math.cos(tau * f0 * 4.0 / sampleRate) : 0.0;

    var s11 = 0.0, s21 = 0.0, s12 = 0.0, s22 = 0.0;
    var s13 = 0.0, s23 = 0.0, s14 = 0.0, s24 = 0.0;
    final win = (runHarmonics || computeFlatness) ? hannWindow(n) : null;

    var sumSq = 0.0;
    var peak = 0.0;
    var clipCount = 0;
    var crossings = 0;
    var prevNeg = samples[0] < 0.0;

    // Fused single-pass stats + Goertzel harmonic extraction (h2..h4 zero when disabled:
    // their coefficients are 0 and the states stay tiny, then get masked below).
    for (var i = 0; i < n; i++) {
      final s = samples[i];
      sumSq += s * s;
      final a = s < 0.0 ? -s : s;
      if (a > peak) peak = a;
      if (a >= clipThreshold) clipCount++;
      final curNeg = s < 0.0;
      if (curNeg != prevNeg) {
        crossings++;
        prevNeg = curNeg;
      }
      if (runHarmonics) {
        final ws = s * win![i];
        final t1 = ws + c1 * s11 - s21;
        s21 = s11;
        s11 = t1;
        if (useH2) {
          final t2 = ws + c2 * s12 - s22;
          s22 = s12;
          s12 = t2;
        }
        if (useH3) {
          final t3 = ws + c3 * s13 - s23;
          s23 = s13;
          s13 = t3;
        }
        if (useH4) {
          final t4 = ws + c4 * s14 - s24;
          s24 = s14;
          s14 = t4;
        }
      }
    }

    final invN = 1.0 / n;
    final rms = math.sqrt(sumSq * invN);
    final clipRatio = clipCount * invN;
    final zcr = crossings * sampleRate / (n - 1);
    final noiseRatio = (detected && f0 > 0.0) ? zcr / math.max(1.0, 2.0 * f0) : zcr / 2000.0;

    var h1 = 0.0, h2 = 0.0, h3 = 0.0, h4 = 0.0;
    var harmonicBrightness = 0.0;
    var octaveRatio = 0.0;
    if (runHarmonics) {
      // Hann coherent gain is 0.5, so 4/N maps a pure sine amplitude directly to ~A.
      final scale = 4.0 * invN;
      h1 = scale * math.sqrt(math.max(0.0, s11 * s11 + s21 * s21 - c1 * s11 * s21));
      if (useH2) h2 = scale * math.sqrt(math.max(0.0, s12 * s12 + s22 * s22 - c2 * s12 * s22));
      if (useH3) h3 = scale * math.sqrt(math.max(0.0, s13 * s13 + s23 * s23 - c3 * s13 * s23));
      if (useH4) h4 = scale * math.sqrt(math.max(0.0, s14 * s14 + s24 * s24 - c4 * s14 * s24));
      if (h1 > 1e-5 || (h2 + h3 + h4) > 1e-5) {
        final denomH1 = math.max(1e-6, h1);
        harmonicBrightness = (h2 + h3 + h4) / denomH1;
        octaveRatio = h2 / denomH1;
      }
    }

    final flatness = (computeFlatness && rms > 1e-5) ? _spectralFlatness(samples, sampleRate, win!) : 0.0;

    return {
      'rms': rms,
      'peak': peak,
      'clip_ratio': clipRatio,
      'zcr': zcr,
      'noise_ratio': noiseRatio,
      'aperiodicity': aperiodicity,
      'h1': h1,
      'h2': h2,
      'h3': h3,
      'h4': h4,
      'harmonic_brightness': harmonicBrightness,
      'octave_ratio': octaveRatio,
      'spectral_flatness': flatness,
      'valid': true,
    };
  }

  /// Wiener spectral flatness (geometric / arithmetic mean of power) across
  /// [flatnessBands] Hann-windowed Goertzel bins spread 180 Hz .. min(8 kHz, 0.45 * sr).
  /// ~0 for pure tones, ~0.5+ for breathy/noisy frames.
  static double _spectralFlatness(List<double> samples, double sampleRate, Float64List win) {
    final n = samples.length;
    // Stride-2 sub-sampling keeps the cost tiny (bins stay well below the halved Nyquist).
    const stride = 2;
    final effSr = sampleRate / stride;
    final hi = math.min(8000.0, effSr * 0.45);
    const lo = 180.0;
    if (hi <= lo) return 0.0;
    var logSum = 0.0;
    var linSum = 0.0;
    const eps = 1e-12;
    for (var b = 0; b < flatnessBands; b++) {
      final f = lo + (hi - lo) * (b + 0.5) / flatnessBands;
      final c = 2.0 * math.cos(2.0 * math.pi * f / effSr);
      var s1 = 0.0, s2 = 0.0;
      for (var i = 0; i < n; i += stride) {
        final t = samples[i] * win[i] + c * s1 - s2;
        s2 = s1;
        s1 = t;
      }
      final p = math.max(0.0, s1 * s1 + s2 * s2 - c * s1 * s2);
      logSum += math.log(p + eps);
      linSum += p;
    }
    final arith = linSum / flatnessBands;
    if (arith <= eps) return 0.0;
    final geo = math.exp(logSum / flatnessBands);
    return (geo / arith).clamp(0.0, 1.0).toDouble();
  }

  // ---------------------------------------------------------------------------
  // Technique evaluation
  // ---------------------------------------------------------------------------

  static bool isStrongIssue(Map<String, dynamic> advice) => advice['severity'] == 'warn';

  static Map<String, dynamic> makeResult(
      String issue, String severity, String badge, String tip, Color color) {
    return {'issue': issue, 'severity': severity, 'badge': badge, 'tip': tip, 'color': color};
  }

  static Map<String, dynamic> computeHistoryStats(List<dynamic> history) {
    final pitchVals = <double>[];
    final rmsVals = <double>[];
    for (final item in history) {
      if (item is! Map) continue;
      final mf = _d(item['midi_float'], -1.0);
      if (mf >= 0.0) pitchVals.add(mf);
      final r = _d(item['rms']);
      if (r >= silenceRmsGate) rmsVals.add(r);
    }

    var pitchStdCents = 0.0;
    if (pitchVals.length >= 4) {
      var minM = pitchVals[0], maxM = pitchVals[0], sumM = 0.0;
      for (final mv in pitchVals) {
        sumM += mv;
        if (mv < minM) minM = mv;
        if (mv > maxM) maxM = mv;
      }
      // Ignore deliberate note changes (> 1.35 semitones span) so melodies don't false-trigger.
      if (maxM - minM <= 1.35) {
        final meanM = sumM / pitchVals.length;
        var varM = 0.0;
        for (final mv in pitchVals) {
          final diffC = (mv - meanM) * 100.0;
          varM += diffC * diffC;
        }
        pitchStdCents = math.sqrt(varM / pitchVals.length);
      }
    }

    var rmsCv = 0.0;
    if (rmsVals.length >= 4) {
      var sumR = 0.0;
      for (final rv in rmsVals) {
        sumR += rv;
      }
      final meanR = sumR / rmsVals.length;
      if (meanR >= 0.03) {
        var varR = 0.0;
        for (final rv in rmsVals) {
          final dr = rv - meanR;
          varR += dr * dr;
        }
        rmsCv = math.sqrt(varR / rmsVals.length) / math.max(0.02, meanR);
      }
    }

    return {
      'pitch_count': pitchVals.length,
      'pitch_std_cents': pitchStdCents,
      'rms_count': rmsVals.length,
      'rms_cv': rmsCv,
    };
  }

  /// Short alias of [evaluateTechnique].
  static Map<String, dynamic> evaluate(
    String instrumentId,
    int targetMidi,
    Map<String, dynamic> pitchInfo, [
    List<dynamic> history = const [],
  ]) =>
      evaluateTechnique(instrumentId, targetMidi, pitchInfo, history);

  /// Returns `{issue, severity ('good'|'hint'|'warn'), badge, tip, color}`.
  static Map<String, dynamic> evaluateTechnique(
    String instrumentId,
    int targetMidi,
    Map<String, dynamic> pitchInfo, [
    List<dynamic> history = const [],
  ]) {
    final detected = pitchInfo['detected'] == true;
    final midiFloat = detected ? _d(pitchInfo['midi_float'], -1.0) : -1.0;

    // Accept either "acoustic" or "tone_features", with healthy defaults for minimal dicts.
    dynamic acRaw = pitchInfo['acoustic'];
    if (acRaw is! Map || acRaw.isEmpty) acRaw = pitchInfo['tone_features'];
    final hasAcoustic = acRaw is Map && acRaw.isNotEmpty && (acRaw['valid'] ?? true) == true;
    final Map ac = hasAcoustic ? acRaw : const {};

    final rms = _d(ac['rms'] ?? pitchInfo['rms'], detected ? 0.14 : 0.0);
    final clipRatio = _d(ac['clip_ratio'] ?? pitchInfo['clip_ratio']);
    final noiseRatio = _d(ac['noise_ratio'], 1.0);
    final aperiodicity =
        _d(ac['aperiodicity'], 1.0 - _d(pitchInfo['confidence'], detected ? 0.96 : 0.0));
    final harmonicBrightness = _d(ac['harmonic_brightness'], 0.4);

    if (!detected && rms < silenceRmsGate) return _idle();

    var cents = 0.0;
    if (detected && midiFloat >= 0.0) {
      cents = targetMidi >= 0
          ? MusicTheory.signedCentsError(midiFloat, targetMidi)
          : _d(pitchInfo['cents']);
    }

    final hist = history.isNotEmpty
        ? history
        : (pitchInfo['acoustic_history'] is List ? pitchInfo['acoustic_history'] as List : const []);
    final stats = computeHistoryStats(hist);

    final ctx = <String, dynamic>{
      'detected': detected,
      'midi_float': midiFloat,
      'cents': cents,
      'rms': rms,
      'clip_ratio': clipRatio,
      'noise_ratio': noiseRatio,
      'aperiodicity': aperiodicity,
      'harmonic_brightness': harmonicBrightness,
      'pitch_std_cents': stats['pitch_std_cents'],
      'rms_cv': stats['rms_cv'],
      'silence_gate': silenceRmsGate,
    };

    final custom = techniqueProvider?.call(instrumentId, targetMidi, ctx);
    if (custom != null && custom.isNotEmpty) return custom;
    final modResult = instrumentTechnique(instrumentId, targetMidi, ctx);
    if (modResult.isNotEmpty) return modResult;

    if (!detected) return _idle();
    return makeResult('good', 'good', 'CLEAR TONE', 'Lovely clear, steady tone!', UITheme.green);
  }

  static Map<String, dynamic> _idle() => makeResult(
      'idle', 'good', 'READY', 'Tone Coach Ready — listening for clear sound', UITheme.textMuted);

  /// Built-in per-instrument rules (1:1 with `scripts/instruments/*_module.gd`).
  static Map<String, dynamic> instrumentTechnique(
      String instrumentId, int targetMidi, Map<String, dynamic> ctx) {
    final detected = ctx['detected'] == true;
    final midiFloat = _d(ctx['midi_float'], -1.0);
    final rms = _d(ctx['rms']);
    final clipRatio = _d(ctx['clip_ratio']);
    final noiseRatio = _d(ctx['noise_ratio'], 1.0);
    final aperiodicity = _d(ctx['aperiodicity']);
    final brightness = _d(ctx['harmonic_brightness'], 0.4);
    final cents = _d(ctx['cents']);
    final pitchStd = _d(ctx['pitch_std_cents']);
    final rmsCv = _d(ctx['rms_cv']);

    switch (instrumentId) {
      case 'violin':
      case 'cello':
        if (rms >= 0.22 && (aperiodicity >= 0.18 || noiseRatio >= 2.2 || clipRatio >= 0.015)) {
          return makeResult('bow_too_hard', 'warn', 'LIGHTER BOW',
              'Pressing a bit hard — lighten your bow weight for a smooth, warm tone!', UITheme.red);
        }
        if (rms >= silenceRmsGate && rms < 0.045 && (noiseRatio >= 1.9 || aperiodicity >= 0.16)) {
          return makeResult('bow_too_light', 'hint', 'SINK BOW',
              'A bit airy — sink gentle arm weight into the string!', UITheme.blue);
        }
        if (pitchStd > 18.0 || rmsCv >= 0.32) {
          return makeResult('unsteady_bow', 'hint', 'STEADY BOW',
              'Keep a smooth, even bow speed from frog to tip!', UITheme.orange);
        }
        return const {};
      case 'flute':
      case 'dizi':
        if (detected &&
            targetMidi >= 0 &&
            midiFloat >= 0.0 &&
            (midiFloat - (targetMidi + 12)).abs() <= 1.2) {
          return makeResult('overblow_octave', 'warn', 'SOFTER AIR',
              'Blowing too hard (jumped an octave!) — relax and use a warmer, gentler airstream!',
              UITheme.orange);
        }
        if (rms >= 0.24 || clipRatio >= 0.015 || (detected && brightness >= 1.45 && cents > 16.0)) {
          return makeResult('blowing_too_hard', 'warn', 'GENTLER BREATH',
              'Blowing a bit too hard — soften your breath so the note stays warm and in tune!',
              UITheme.red);
        }
        if ((noiseRatio >= 2.1 || aperiodicity >= 0.18) && rms >= silenceRmsGate && rms < 0.16) {
          return makeResult('breathy_air', 'hint', 'FOCUS AIR',
              'A bit breathy — aim a narrow, steady airstream across the blow hole!', UITheme.blue);
        }
        return const {};
      case 'trumpet':
        if (detected && targetMidi >= 0 && midiFloat >= 0.0) {
          final semiAbove = midiFloat - targetMidi;
          if (semiAbove >= 4.2 && semiAbove <= 13.5) {
            return makeResult('high_partial', 'warn', 'RELAX LIPS',
                'High harmonic partial — loosen your lips and blow warmer air!', UITheme.orange);
          }
        }
        if (clipRatio >= 0.015 || (rms >= 0.26 && brightness >= 1.8)) {
          return makeResult('blowing_too_hard', 'warn', 'EASE UP',
              'Blasting a bit hard — relax your embouchure for a rich golden brass tone!',
              UITheme.red);
        }
        if (rms >= silenceRmsGate && rms < 0.05 && aperiodicity >= 0.16) {
          return makeResult('weak_buzz', 'hint', 'STEADY AIR',
              'Support your lip buzz with a steady tummy breath!', UITheme.blue);
        }
        return const {};
      case 'voice':
        if (clipRatio >= 0.015 || (rms >= 0.30 && brightness >= 1.5)) {
          return makeResult('pushing_voice', 'warn', 'EASY BREATH',
              'Singing a bit loudly/strained — relax your throat and let the voice float!',
              UITheme.red);
        }
        if (rms >= silenceRmsGate && rms < 0.055 && (noiseRatio >= 2.1 || aperiodicity >= 0.18)) {
          return makeResult('breathy_voice', 'hint', 'DEEPER BREATH',
              'A bit breathy — take a deeper belly breath for a clear, steady tone!', UITheme.blue);
        }
        if (pitchStd > 20.0) {
          return makeResult('shaky_pitch', 'hint', 'STEADY TONE',
              'Hold the center of the note smoothly!', UITheme.orange);
        }
        return const {};
      case 'guitar':
      case 'ukulele':
        if (aperiodicity >= 0.18 && noiseRatio >= 2.0 && rms >= silenceRmsGate) {
          return makeResult('fret_buzz', 'warn', 'FRET BUZZ',
              'Hearing string buzz — press firmly right behind the fret wire!', UITheme.red);
        }
        if (detected &&
            targetMidi >= 0 &&
            midiFloat >= 0.0 &&
            cents >= 16.0 &&
            cents <= 45.0 &&
            rms >= 0.06) {
          return makeResult('pressing_too_hard', 'hint', 'LIGHTER FINGER',
              'Pressing a bit too hard (bent sharp) — relax your fretting finger!', UITheme.orange);
        }
        return const {};
      case 'piano':
        if (clipRatio >= 0.02) {
          return makeResult('too_loud', 'warn', 'SOFTER TOUCH',
              'Very loud/clipping — try a lighter touch on the keys!', UITheme.orange);
        }
        return const {};
      default:
        if (clipRatio >= 0.02) {
          return makeResult('too_loud', 'warn', 'SOFTER TONE',
              'Very loud/clipping — ease up slightly for a warm, clear tone!', UITheme.orange);
        }
        return const {};
    }
  }

  // ---------------------------------------------------------------------------
  // Stateful rolling smoother (instance API)
  // ---------------------------------------------------------------------------

  AcousticCoach({this.confirmFrames = 3, this.warnConfirmFrames = 2});

  /// Consecutive frames a new hint/good state must persist before it is shown.
  final int confirmFrames;

  /// Consecutive frames a strong `warn` issue must persist before it is shown.
  final int warnConfirmFrames;

  final List<Map<String, dynamic>> _history = [];
  Map<String, dynamic> _shown = _idle();
  String _candidateIssue = 'idle';
  int _candidateCount = 0;

  List<Map<String, dynamic>> get history => List.unmodifiable(_history);
  Map<String, dynamic> get currentAdvice => _shown;

  void reset() {
    _history.clear();
    _shown = _idle();
    _candidateIssue = 'idle';
    _candidateCount = 0;
  }

  /// Pushes one pitch frame into the rolling history (max [historyMax]).
  void push(Map<String, dynamic> pitchInfo) {
    final detected = pitchInfo['detected'] == true;
    final ac = pitchInfo['acoustic'] is Map ? pitchInfo['acoustic'] as Map : const {};
    final rms = _d(ac['rms'] ?? pitchInfo['rms']);
    if (!detected && rms < silenceRmsGate) {
      _history.clear();
      return;
    }
    _history.add({
      'midi_float': detected ? _d(pitchInfo['midi_float'], -1.0) : -1.0,
      'rms': rms,
      'aperiodicity': _d(ac['aperiodicity'], 1.0 - _d(pitchInfo['confidence'])),
      'noise_ratio': _d(ac['noise_ratio'], 1.0),
    });
    while (_history.length > historyMax) {
      _history.removeAt(0);
    }
  }

  /// 0..1 steadiness score from the rolling pitch spread (1 = rock steady).
  double get stability {
    final stats = computeHistoryStats(_history);
    if ((stats['pitch_count'] as int) < 4) return 0.0;
    final std = _d(stats['pitch_std_cents']);
    return (1.0 - std / 40.0).clamp(0.0, 1.0).toDouble();
  }

  /// Pushes [pitchInfo], evaluates it, and returns debounced (flicker-free) advice.
  Map<String, dynamic> update(String instrumentId, int targetMidi, Map<String, dynamic> pitchInfo) {
    push(pitchInfo);
    final raw = evaluateTechnique(instrumentId, targetMidi, pitchInfo, _history);
    final issue = raw['issue'] as String? ?? 'good';
    if (issue == 'idle') {
      // Silence resets immediately so the coach never lingers on stale advice.
      _shown = raw;
      _candidateIssue = issue;
      _candidateCount = 0;
      return _shown;
    }
    if (issue == _shown['issue']) {
      _shown = raw;
      _candidateIssue = issue;
      _candidateCount = 0;
      return _shown;
    }
    if (issue == _candidateIssue) {
      _candidateCount++;
    } else {
      _candidateIssue = issue;
      _candidateCount = 1;
    }
    final need = isStrongIssue(raw) ? warnConfirmFrames : confirmFrames;
    if (_candidateCount >= need || _shown['issue'] == 'idle' && issue == 'good') {
      _shown = raw;
      _candidateCount = 0;
    }
    return _shown;
  }

  static double _d(dynamic v, [double fallback = 0.0]) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? fallback;
    return fallback;
  }
}
