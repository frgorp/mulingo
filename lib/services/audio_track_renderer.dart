import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/music_theory.dart';
import '../core/platform_io.dart';

/// Decoded mono floating-point PCM buffer produced from a `.adpcm` asset.
class DecodedAdpcmSample {
  const DecodedAdpcmSample({
    required this.sampleRate,
    required this.samples,
  });

  final int sampleRate;
  final Float32List samples;
}

/// Sendable root sample descriptor transferred to background mix isolates.
class TrackSampleRoot {
  const TrackSampleRoot({
    required this.midi,
    required this.sampleRate,
    required this.samples,
  });

  final int midi;
  final int sampleRate;
  final Float32List samples;
}

/// One scheduled sound event inside a pre-rendered [AudioTrackSpec].
class AudioTrackEvent {
  const AudioTrackEvent({
    required this.startSec,
    required this.durationSec,
    this.midi = 0,
    required this.timbre,
    this.volume = 0.85,
    this.kind = 'note',
    this.accent = false,
  });

  /// Event onset in seconds relative to musical beat 0 (before `leadInSec`).
  final double startSec;

  /// Sustained note/sound duration in seconds.
  final double durationSec;

  /// MIDI note number (`21..108`) for `'note'` events (unused for drums; `1`/`>=80`
  /// or [accent] marks an accented metronome click).
  final int midi;

  /// Instrument or drum timbre id (e.g. `'piano'`, `'guitar'`, `'kick'`, `'click'`, `'bass'`).
  final String timbre;

  /// Relative velocity/gain (`0.0..1.0`) before channel mix volume scaling.
  final double volume;

  /// Event kind: `'note'`, `'drum'`, or `'click'`.
  final String kind;

  /// For `'click'` events: true = accented high click (1350 Hz), false = regular (880 Hz).
  final bool accent;
}

/// Deterministic specification for a pre-mixed full-track mono PCM WAV.
class AudioTrackSpec {
  const AudioTrackSpec({
    required this.events,
    required this.durationSec,
    this.leadInSec = defaultLeadInSec,
    this.sampleRate = defaultSampleRate,
    this.mixVolumes = const {'music': 0.85, 'guide': 1.0, 'sfx': 0.85},
    this.loopable = false,
  });

  static const double defaultLeadInSec = 0.08;
  static const int defaultSampleRate = 22050;

  final List<AudioTrackEvent> events;
  final double durationSec;
  final double leadInSec;
  final int sampleRate;
  final Map<String, double> mixVolumes;
  final bool loopable;

  /// Deterministic content-addressed cache key identical across native VM and Web JS.
  String get cacheKey {
    var h1 = 0x811C9DC5;
    var h2 = 0x9E3779B9;

    void mixInt(int v) {
      final u = v & 0xFFFFFFFF;
      h1 = ((h1 ^ u) * 0x01000193) & 0xFFFFFFFF;
      h2 = (((h2 + u) ^ (h2 >>> 13)) * 0x85EBCA6B) & 0xFFFFFFFF;
    }

    void mixStr(String s) {
      mixInt(s.length);
      for (var i = 0; i < s.length; i++) {
        mixInt(s.codeUnitAt(i));
      }
    }

    mixInt(sampleRate);
    mixInt((durationSec * 1000.0).round());
    mixInt((leadInSec * 1000.0).round());
    mixInt(loopable ? 1 : 0);

    final mixKeys = mixVolumes.keys.toList()..sort();
    mixInt(mixKeys.length);
    for (final k in mixKeys) {
      mixStr(k);
      mixInt(((mixVolumes[k] ?? 1.0) * 1000.0).round());
    }

    mixInt(events.length);
    for (final ev in events) {
      mixInt((ev.startSec * 10000.0).round());
      mixInt((ev.durationSec * 10000.0).round());
      mixInt(ev.midi);
      mixStr(ev.timbre);
      mixInt((ev.volume * 1000.0).round());
      mixStr(ev.kind);
      mixInt(ev.accent ? 1 : 0);
    }

    final hex1 = h1.toRadixString(16).padLeft(8, '0');
    final hex2 = h2.toRadixString(16).padLeft(8, '0');
    return 'trk_${events.length}_$hex1$hex2';
  }
}

class _MixRequest {
  const _MixRequest({
    required this.spec,
    required this.rootsByTimbre,
  });

  final AudioTrackSpec spec;
  final Map<String, List<TrackSampleRoot>> rootsByTimbre;
}

/// Pure-Dart IMA ADPCM sample decoder, procedural PCM synthesizer, and
/// full-track pre-mixed WAV renderer.
///
/// On native platforms (`!kIsWeb`), mixing runs inside a background [Isolate]
/// with live progress reporting and immediate cancellation. On Web (`kIsWeb`),
/// mixing runs in ~8 ms async event-loop chunks so the browser UI stays smooth.
class AudioTrackRenderer {
  AudioTrackRenderer._();

  static const int defaultSampleRate = AudioTrackSpec.defaultSampleRate;
  static const int adpcmHeaderBytes = 20;

  static const Set<String> drumKinds = {'kick', 'snare', 'hihat', 'clap'};
  static const Set<String> _proceduralOnlyTimbres = {
    'click',
    'kick',
    'snare',
    'hihat',
    'clap',
    'marimba',
    'bass',
    'otamatone',
    'otamatone_wah',
  };

  static const List<int> _imaIndexTable = [
    -1, -1, -1, -1, 2, 4, 6, 8,
    -1, -1, -1, -1, 2, 4, 6, 8,
  ];

  static const List<int> _imaStepTable = [
    7, 8, 9, 10, 11, 12, 13, 14, 16, 17,
    19, 21, 23, 25, 28, 31, 34, 37, 41, 45,
    50, 55, 60, 66, 73, 80, 88, 97, 107, 118,
    130, 143, 157, 173, 190, 209, 230, 253, 279, 307,
    337, 371, 408, 449, 494, 544, 598, 658, 724, 796,
    876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066,
    2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358,
    5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899,
    15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767,
  ];

  static final Map<String, DecodedAdpcmSample> _decodedCache = {};

  /// Clears decoded `.adpcm` PCM RAM cache (intended for unit tests).
  @visibleForTesting
  static void clearDecodedSampleCache() => _decodedCache.clear();

  /// Maps an `.ogg` sample asset path to its companion `.adpcm` asset path.
  static String adpcmPathForOgg(String oggAssetPath) {
    if (oggAssetPath.endsWith('.ogg')) {
      return '${oggAssetPath.substring(0, oggAssetPath.length - 4)}.adpcm';
    }
    if (oggAssetPath.endsWith('.adpcm')) return oggAssetPath;
    return '$oggAssetPath.adpcm';
  }

  /// Resolves the mix bus (`'music'`, `'sfx'`, `'guide'`) for [timbre].
  static String channelForTimbre(String timbre) {
    if (timbre == 'bass' || drumKinds.contains(timbre)) return 'music';
    if (timbre == 'click' || timbre == 'sfx' || timbre == 'marimba') return 'sfx';
    return 'guide';
  }

  static String _channelForEvent(AudioTrackEvent ev) {
    if (ev.kind == 'drum') return 'music';
    if (ev.kind == 'click') return 'sfx';
    return channelForTimbre(ev.timbre);
  }

  /// Decodes a `MADP` v1 4-bit IMA ADPCM binary buffer into mono `Float32List` PCM in `[-1, 1]`.
  static DecodedAdpcmSample decodeAdpcm(Uint8List bytes) {
    if (bytes.length < adpcmHeaderBytes) {
      throw const FormatException('ADPCM buffer shorter than 20-byte MADP header.');
    }
    if (bytes[0] != 0x4D || bytes[1] != 0x41 || bytes[2] != 0x44 || bytes[3] != 0x50) {
      throw const FormatException('Invalid ADPCM magic (expected MADP).');
    }
    final bd = ByteData.sublistView(bytes);
    final version = bd.getUint16(4, Endian.little);
    final channels = bd.getUint16(6, Endian.little);
    if (version != 1 || channels != 1) {
      throw FormatException('Unsupported MADP header (version=$version, channels=$channels).');
    }
    final sampleRate = bd.getUint32(8, Endian.little);
    final sampleCount = bd.getUint32(12, Endian.little);
    var predictor = bd.getInt16(16, Endian.little);
    var stepIndex = bd.getUint8(18).clamp(0, 88);

    if (sampleCount == 0) {
      return DecodedAdpcmSample(sampleRate: sampleRate, samples: Float32List(0));
    }

    final maxAvailable = 1 + (bytes.length - adpcmHeaderBytes) * 2;
    final count = math.min(sampleCount, maxAvailable);
    final out = Float32List(count);
    const inv32768 = 1.0 / 32768.0;
    out[0] = predictor * inv32768;

    var byteIdx = adpcmHeaderBytes;
    var currentByte = 0;
    for (var i = 1; i < count; i++) {
      final nibbleIndex = i - 1;
      int nibble;
      if ((nibbleIndex & 1) == 0) {
        currentByte = bytes[byteIdx++];
        nibble = currentByte & 0x0F;
      } else {
        nibble = (currentByte >> 4) & 0x0F;
      }

      final step = _imaStepTable[stepIndex];
      var vpdiff = step >> 3;
      if ((nibble & 4) != 0) vpdiff += step;
      if ((nibble & 2) != 0) vpdiff += step >> 1;
      if ((nibble & 1) != 0) vpdiff += step >> 2;

      if ((nibble & 8) != 0) {
        predictor -= vpdiff;
      } else {
        predictor += vpdiff;
      }
      if (predictor > 32767) {
        predictor = 32767;
      } else if (predictor < -32768) {
        predictor = -32768;
      }

      stepIndex += _imaIndexTable[nibble];
      if (stepIndex < 0) {
        stepIndex = 0;
      } else if (stepIndex > 88) {
        stepIndex = 88;
      }

      out[i] = predictor * inv32768;
    }

    return DecodedAdpcmSample(sampleRate: sampleRate, samples: out);
  }

  /// Renders [spec] into 16-bit mono PCM WAV bytes (or `null` if cancelled).
  ///
  /// Only decodes the `.adpcm` root samples actually needed by [spec.events],
  /// caching decoded `Float32List` buffers in RAM across renders and gracefully
  /// falling back to [synthesizeTimbre] if a sample asset is unavailable.
  static Future<Uint8List?> renderTrack(
    AudioTrackSpec spec, {
    Map<String, List<({int midi, String assetPath})>> sampleBank = const {},
    Future<Uint8List?> Function(String assetPath)? assetLoader,
    void Function(double progress, String stage)? onProgress,
    bool Function()? isCancelled,
    bool useIsolate = !kIsWeb,
  }) async {
    if (isCancelled?.call() == true) return null;

    var maxReported = 0.0;
    void report(double p, String stage) {
      if (isCancelled?.call() == true) return;
      final clamped = p.clamp(0.0, 1.0).toDouble();
      final mono = clamped < maxReported ? maxReported : clamped;
      maxReported = mono;
      onProgress?.call(mono, stage);
    }

    report(0.02, 'Decoding samples');

    // Collect only the exact (timbre, rootEntry) pairs actually referenced by spec.events.
    final neededEntries = <String, Map<int, String>>{};
    for (final ev in spec.events) {
      if (ev.kind != 'note' || ev.midi < 21 || ev.midi > 108) continue;
      final t = ev.timbre;
      if (_proceduralOnlyTimbres.contains(t)) continue;
      final entries = sampleBank[t];
      if (entries == null || entries.isEmpty) continue;
      var best = entries.first;
      var bestDist = (ev.midi - best.midi).abs();
      for (final e in entries.skip(1)) {
        final d = (ev.midi - e.midi).abs();
        if (d < bestDist) {
          best = e;
          bestDist = d;
        }
      }
      final map = neededEntries.putIfAbsent(t, () => <int, String>{});
      map[best.midi] = adpcmPathForOgg(best.assetPath);
    }

    final totalToLoad = neededEntries.values.fold<int>(0, (sum, m) => sum + m.length);
    var loadedCount = 0;
    final rootsByTimbre = <String, List<TrackSampleRoot>>{};
    final loader = assetLoader ?? _defaultLoadAssetBytes;

    for (final entry in neededEntries.entries) {
      final timbre = entry.key;
      final list = <TrackSampleRoot>[];
      for (final rootPair in entry.value.entries) {
        if (isCancelled?.call() == true) return null;
        final rootMidi = rootPair.key;
        final adpcmPath = rootPair.value;
        var decoded = _decodedCache[adpcmPath];
        if (decoded == null) {
          final bytes = await loader(adpcmPath);
          if (isCancelled?.call() == true) return null;
          if (bytes != null && bytes.length >= adpcmHeaderBytes) {
            try {
              decoded = decodeAdpcm(bytes);
              _decodedCache[adpcmPath] = decoded;
            } catch (_) {
              decoded = null;
            }
          }
        }
        if (decoded != null && decoded.samples.isNotEmpty) {
          list.add(TrackSampleRoot(
            midi: rootMidi,
            sampleRate: decoded.sampleRate,
            samples: decoded.samples,
          ));
        }
        loadedCount++;
        if (totalToLoad > 0) {
          report(0.02 + 0.23 * (loadedCount / totalToLoad), 'Decoding samples');
        }
      }
      if (list.isNotEmpty) {
        list.sort((a, b) => a.midi.compareTo(b.midi));
        rootsByTimbre[timbre] = list;
      }
    }

    if (isCancelled?.call() == true) return null;
    report(0.25, 'Mixing track');

    final req = _MixRequest(spec: spec, rootsByTimbre: rootsByTimbre);
    Uint8List? wavBytes;
    if (useIsolate && !kIsWeb) {
      wavBytes = await runProgressIsolate<_MixRequest, Uint8List>(
        message: req,
        worker: _mixTrackSyncWorker,
        onProgress: report,
        isCancelled: isCancelled,
        debugName: 'AudioTrackMix',
      );
      if (isCancelled?.call() == true) return null;
      // Fallback if isolate spawn is unavailable in the host runtime.
      wavBytes ??= await _mixTrackChunkedAsync(
        req,
        onProgress: report,
        isCancelled: isCancelled,
      );
    } else {
      wavBytes = await _mixTrackChunkedAsync(
        req,
        onProgress: report,
        isCancelled: isCancelled,
      );
    }

    if (wavBytes == null || isCancelled?.call() == true) return null;
    report(1.0, 'Ready');
    return wavBytes;
  }

  static Future<Uint8List?> _defaultLoadAssetBytes(String assetPath) async {
    try {
      final bd = await rootBundle.load(assetPath);
      return bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    } catch (_) {
      if (!kIsWeb) {
        return readFileBytesAsync(assetPath);
      }
      return null;
    }
  }

  static Uint8List? _mixTrackSyncWorker(
    _MixRequest req,
    void Function(double progress, String stage) onProgress,
  ) {
    final mixState = _TrackMixSession(req);
    final total = req.spec.events.length;
    final step = math.max(1, total ~/ 16);
    for (var i = 0; i < total; i++) {
      mixState.mixEvent(req.spec.events[i]);
      if (i % step == 0 || i == total - 1) {
        final frac = total == 0 ? 1.0 : (i + 1) / total;
        onProgress(0.25 + 0.65 * frac, 'Mixing track');
      }
    }
    onProgress(0.92, 'Encoding audio');
    return mixState.finalizeWav();
  }

  static Future<Uint8List?> _mixTrackChunkedAsync(
    _MixRequest req, {
    void Function(double progress, String stage)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final mixState = _TrackMixSession(req);
    final events = req.spec.events;
    final total = events.length;
    final sw = Stopwatch()..start();
    for (var i = 0; i < total; i++) {
      if (isCancelled?.call() == true) return null;
      mixState.mixEvent(events[i]);
      if (sw.elapsedMilliseconds >= 8) {
        final frac = total == 0 ? 1.0 : (i + 1) / total;
        onProgress?.call(0.25 + 0.65 * frac, 'Mixing track');
        await Future<void>.delayed(Duration.zero);
        if (isCancelled?.call() == true) return null;
        sw.reset();
      }
    }
    if (isCancelled?.call() == true) return null;
    onProgress?.call(0.92, 'Encoding audio');
    await Future<void>.delayed(Duration.zero);
    if (isCancelled?.call() == true) return null;
    return mixState.finalizeWav();
  }

  // ===========================================================================
  // Pure-Dart procedural PCM synthesis & WAV encoding
  // ===========================================================================

  /// Wraps mono float samples (`-1..1`) into a 16-bit PCM RIFF/WAVE file.
  static Uint8List encodeWav16(List<double> samples, {int sampleRate = defaultSampleRate}) {
    final dataLen = samples.length * 2;
    final bytes = Uint8List(44 + dataLen);
    _writeWavHeader(bytes, sampleRate, dataLen);
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i].clamp(-1.0, 1.0);
      bd.setInt16(44 + i * 2, (s * 32767.0).round(), Endian.little);
    }
    return bytes;
  }

  /// Fast 16-bit PCM WAV encoder directly from a [Float32List].
  static Uint8List encodeWav16FromFloat32(
    Float32List samples, {
    int sampleRate = defaultSampleRate,
  }) {
    final n = samples.length;
    final dataLen = n * 2;
    final bytes = Uint8List(44 + dataLen);
    _writeWavHeader(bytes, sampleRate, dataLen);
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i < n; i++) {
      var s = samples[i];
      if (s > 1.0) {
        s = 1.0;
      } else if (s < -1.0) {
        s = -1.0;
      }
      bd.setInt16(44 + i * 2, (s * 32767.0).round(), Endian.little);
    }
    return bytes;
  }

  static void _writeWavHeader(Uint8List bytes, int sampleRate, int dataLen) {
    final bd = ByteData.sublistView(bytes);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes[offset + i] = s.codeUnitAt(i);
      }
    }

    ascii(0, 'RIFF');
    bd.setUint32(4, 36 + dataLen, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little); // PCM fmt chunk size
    bd.setUint16(20, 1, Endian.little); // PCM format
    bd.setUint16(22, 1, Endian.little); // mono
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    bd.setUint16(32, 2, Endian.little); // block align
    bd.setUint16(34, 16, Endian.little); // bits per sample
    ascii(36, 'data');
    bd.setUint32(40, dataLen, Endian.little);
  }

  static double _tanh(double x) {
    if (x > 9.0) return 1.0;
    if (x < -9.0) return -1.0;
    final e = math.exp(2.0 * x);
    return (e - 1.0) / (e + 1.0);
  }

  static double _releaseFor(String timbre, double dur) {
    final base = (timbre == 'piano' || timbre == 'guitar' || timbre == 'ukulele') ? 0.13 : 0.095;
    return math.min(base, math.max(0.035, dur * 0.40));
  }

  /// Renders one procedural synth voice to mono float samples in `[-1, 1]`.
  /// Timbres: `marimba`, `bass`, `kick`, `snare`, `hihat`, `clap`, `click`,
  /// `otamatone`, `otamatone_wah`, else a warm additive keyboard tone.
  static Float64List synthesizeTimbre(
    String timbre,
    double freq,
    double duration, {
    int sampleRate = defaultSampleRate,
    int seed = 7,
  }) {
    final dur = math.max(0.03, duration);
    final n = math.max(1, (dur * sampleRate).round());
    final out = Float64List(n);
    final rng = math.Random(seed);
    final dt = 1.0 / sampleRate;
    const twoPi = 2.0 * math.pi;
    var phase = 0.0;
    for (var i = 0; i < n; i++) {
      final age = i * dt;
      double s;
      switch (timbre) {
        case 'marimba':
          final env = math.min(1.0, age / 0.004) * math.exp(-age * 8.5);
          s = (math.sin(phase) * 0.8 + math.sin(phase * 4.0) * 0.22 * math.exp(-age * 18.0)) * env;
          phase += twoPi * freq * dt;
        case 'bass':
          final rel = age > dur - 0.06 ? math.max(0.0, (dur - age) / 0.06) : 1.0;
          final env = math.min(1.0, age / 0.012) * (0.35 + 0.65 * math.exp(-age * 2.2)) * rel;
          s = (math.sin(phase) * 0.78 + math.sin(phase * 2.0) * 0.22 * math.exp(-age * 3.0)) * env * 0.95;
          phase += twoPi * freq * dt;
        case 'kick':
          final drop = 48.0 + 95.0 * math.exp(-age * 28.0);
          s = math.sin(phase) * math.exp(-age * 18.0) * 1.15;
          phase += twoPi * drop * dt;
        case 'snare':
          final noise = rng.nextDouble() * 2.0 - 1.0;
          s = math.sin(phase) * 0.45 * math.exp(-age * 26.0) + noise * 0.65 * math.exp(-age * 20.0);
          phase += twoPi * freq * dt;
        case 'hihat':
          final noise = rng.nextDouble() * 2.0 - 1.0;
          s = (noise * 0.72 + math.sin(phase) * 0.28) * math.exp(-age * 68.0) * 0.65;
          phase += twoPi * 6200.0 * dt;
        case 'clap':
          // Three quick noise bursts (hand-clap flam) + a short room tail.
          final noise = rng.nextDouble() * 2.0 - 1.0;
          var env = 0.0;
          for (final onset in const [0.0, 0.011, 0.023]) {
            if (age >= onset) env = math.max(env, math.exp(-(age - onset) * 140.0));
          }
          env = math.max(env, 0.35 * math.exp(-age * 22.0));
          s = noise * env * 0.85;
        case 'click':
          s = (math.sin(phase) * 0.75 + math.sin(phase * 2.7) * 0.25) * math.exp(-age * 55.0);
          phase += twoPi * freq * dt;
        case 'otamatone':
        case 'otamatone_wah':
          // Iconic reedy Otamatone buzzer with playful vibrato + mouth-opening "wah" formant sweep.
          final wah = timbre == 'otamatone_wah';
          final rel = age > dur - 0.045 ? math.max(0.0, (dur - age) / 0.045) : 1.0;
          final env = math.min(1.0, age / 0.018) * (0.78 + 0.22 * math.exp(-age * 2.0)) * rel;
          final vib = 1.0 + (wah ? 0.016 : 0.010) * math.sin(twoPi * 5.8 * age);
          final mouth = wah
              ? (0.55 + 0.45 * math.sin(math.min(1.0, age / 0.14) * math.pi * 0.5))
              : (0.28 + 0.24 * math.sin(math.min(1.0, age / 0.16) * math.pi * 0.5));
          final buzz = math.sin(phase) * 0.52 +
              math.sin(phase * 2.0) * (0.28 + 0.18 * mouth) +
              math.sin(phase * 3.0) * (0.18 + 0.22 * mouth) +
              math.sin(phase * 4.0) * (0.09 + 0.16 * mouth) +
              math.sin(phase * 5.0) * (0.05 + 0.11 * mouth);
          s = buzz * env * 0.88;
          phase += twoPi * freq * vib * dt;
        default:
          final rel = age > dur - 0.06 ? math.max(0.0, (dur - age) / 0.06) : 1.0;
          final env = math.min(1.0, age / 0.005) * (0.25 + 0.75 * math.exp(-age * 3.2)) * rel;
          s = (math.sin(phase) * 0.7 +
                  math.sin(phase * 2.0) * 0.2 * math.exp(-age * 4.0) +
                  math.sin(phase * 3.0) * 0.08 * math.exp(-age * 6.0)) *
              env;
          phase += twoPi * freq * dt;
      }
      if (phase > twoPi * 64.0) phase -= twoPi * 64.0;
      out[i] = _tanh(s * 1.1) * 0.9;
    }
    // 2 ms anti-click fade at the very end.
    final fade = math.min(n, (0.002 * sampleRate).round());
    for (var i = 0; i < fade; i++) {
      out[n - 1 - i] *= i / fade;
    }
    return out;
  }

  /// Seamlessly loopable (~3.3 s) warm drone buffer: mellow root + soft perfect fifth with a
  /// slow breathing shimmer, using whole-cycle lengths so the loop point is click-free.
  static Float64List synthesizeDroneLoop(int midi, {int sampleRate = defaultSampleRate}) {
    final freq = MusicTheory.midiToFreq(midi);
    var rootCycles = (freq * 10.0 / 3.0).round();
    if (rootCycles.isOdd) rootCycles++;
    rootCycles = math.max(2, rootCycles);
    final n = (rootCycles / freq * sampleRate).round();
    final fAdj = rootCycles * sampleRate / n; // exact whole cycles within n samples
    final out = Float64List(n);
    const twoPi = 2.0 * math.pi;
    for (var i = 0; i < n; i++) {
      final p = twoPi * fAdj * i / sampleRate;
      final shimmer = 1.0 + 0.06 * math.sin(twoPi * i / n);
      final root = math.sin(p) * 0.62 + math.sin(p * 2.0) * 0.17 + math.sin(p * 3.0) * 0.06;
      final fifth = math.sin(p * 1.5) * 0.20 + math.sin(p * 3.0) * 0.04;
      out[i] = (root + fifth) * shimmer * 0.82;
    }
    return out;
  }
}

class _TrackMixSession {
  _TrackMixSession(this.req) {
    final spec = req.spec;
    sampleRate = spec.sampleRate;
    leadInSamples = (spec.leadInSec.clamp(0.0, 2.0) * sampleRate).round();
    loopable = spec.loopable;

    var musicDur = math.max(0.05, spec.durationSec);
    if (!loopable) {
      final maxTailCap = musicDur + 1.5;
      for (final ev in spec.events) {
        if (ev.startSec < 0) continue;
        final rel = ev.kind == 'note' ? AudioTrackRenderer._releaseFor(ev.timbre, math.max(0.04, ev.durationSec)) : 0.04;
        final end = ev.startSec + math.max(0.04, ev.durationSec) + rel;
        if (end > musicDur) musicDur = math.min(maxTailCap, end);
      }
    }
    musicSamples = math.max(1, (musicDur * sampleRate).round());
    totalSamples = leadInSamples + musicSamples;
    mix = Float32List(totalSamples);
  }

  final _MixRequest req;
  late final int sampleRate;
  late final int leadInSamples;
  late final int musicSamples;
  late final int totalSamples;
  late final bool loopable;
  late final Float32List mix;

  final Map<String, Float64List> _procCache = {};

  void mixEvent(AudioTrackEvent ev) {
    if (ev.volume <= 0.0005 || ev.startSec < -0.001) return;
    final channel = AudioTrackRenderer._channelForEvent(ev);
    final busVol = req.spec.mixVolumes[channel] ?? 1.0;
    final gain = ev.volume * busVol;
    if (gain <= 0.0005) return;

    final offsetInMusic = (math.max(0.0, ev.startSec) * sampleRate).round();
    if (loopable && offsetInMusic >= musicSamples) return;
    final startSample = leadInSamples + offsetInMusic;
    if (!loopable && startSample >= totalSamples) return;

    if (ev.kind == 'drum' || AudioTrackRenderer.drumKinds.contains(ev.timbre)) {
      _mixDrum(ev, startSample, gain);
      return;
    }
    if (ev.kind == 'click' || ev.timbre == 'click') {
      _mixClick(ev, startSample, gain);
      return;
    }

    if (ev.midi < 21 || ev.midi > 108) return;
    final roots = req.rootsByTimbre[ev.timbre];
    if (roots != null && roots.isNotEmpty) {
      _mixSampledNote(ev, roots, startSample, gain);
    } else {
      _mixProceduralNote(ev, startSample, gain);
    }
  }

  void _mixDrum(AudioTrackEvent ev, int startSample, double gain) {
    final kind = AudioTrackRenderer.drumKinds.contains(ev.timbre) ? ev.timbre : 'kick';
    const freqs = {'kick': 120.0, 'snare': 210.0, 'hihat': 7000.0, 'clap': 1200.0};
    const durs = {'kick': 0.16, 'snare': 0.14, 'hihat': 0.05, 'clap': 0.16};
    final key = 'drum:$kind:$sampleRate';
    final buf = _procCache[key] ??= AudioTrackRenderer.synthesizeTimbre(
      kind,
      freqs[kind]!,
      durs[kind]!,
      sampleRate: sampleRate,
    );
    _addBuffer(buf, startSample, gain);
  }

  void _mixClick(AudioTrackEvent ev, int startSample, double gain) {
    final accent = ev.accent || ev.midi == 1 || ev.midi >= 80;
    final freq = accent ? 1350.0 : 880.0;
    final dur = ev.durationSec > 0.01 ? math.min(0.25, ev.durationSec) : 0.055;
    final key = 'click:${accent ? 1 : 0}:${(dur * 1000).round()}:$sampleRate';
    final buf = _procCache[key] ??= AudioTrackRenderer.synthesizeTimbre(
      'click',
      freq,
      dur,
      sampleRate: sampleRate,
    );
    _addBuffer(buf, startSample, gain);
  }

  void _mixProceduralNote(AudioTrackEvent ev, int startSample, double gain) {
    final dur = math.max(0.04, ev.durationSec);
    final qDurMs = ((dur * 20.0).round() * 50).clamp(40, 4000);
    final qDur = qDurMs / 1000.0;
    final key = 'proc:${ev.timbre}:${ev.midi}:$qDurMs:$sampleRate';
    final buf = _procCache[key] ??= AudioTrackRenderer.synthesizeTimbre(
      ev.timbre,
      MusicTheory.midiToFreq(ev.midi),
      qDur,
      sampleRate: sampleRate,
    );
    _addBuffer(buf, startSample, gain);
  }

  void _mixSampledNote(
    AudioTrackEvent ev,
    List<TrackSampleRoot> roots,
    int startSample,
    double gain,
  ) {
    var best = roots.first;
    var bestDist = (ev.midi - best.midi).abs();
    for (var i = 1; i < roots.length; i++) {
      final d = (ev.midi - roots[i].midi).abs();
      if (d < bestDist) {
        best = roots[i];
        bestDist = d;
      }
    }

    final src = best.samples;
    final srcLen = src.length;
    if (srcLen < 2) return;

    final rate = math.pow(2.0, (ev.midi - best.midi) / 12.0).toDouble().clamp(0.25, 4.0);
    final step = rate * (best.sampleRate / sampleRate);

    final holdSec = math.max(0.04, ev.durationSec);
    final releaseSec = AudioTrackRenderer._releaseFor(ev.timbre, holdSec);
    final attackSamples = math.max(1, (0.003 * sampleRate).round());
    final holdSamples = (holdSec * sampleRate).round();
    final releaseSamples = math.max(1, (releaseSec * sampleRate).round());
    final maxOut = holdSamples + releaseSamples;

    final maxBySrc = ((srcLen - 1.0001) / step).floor();
    final count = math.min(maxOut, math.max(0, maxBySrc));
    if (count <= 0) return;

    final tailFade = math.min(count, math.max(1, (0.003 * sampleRate).round()));
    var pos = 0.0;
    for (var i = 0; i < count; i++) {
      final idx0 = pos.floor();
      final frac = pos - idx0;
      final sampleVal = src[idx0] + (src[idx0 + 1] - src[idx0]) * frac;
      pos += step;

      var env = 1.0;
      if (i < attackSamples) {
        env = i / attackSamples;
      } else if (i >= holdSamples) {
        final r = (i - holdSamples) / releaseSamples;
        env = math.max(0.0, 1.0 - r);
      }
      if (count < maxOut && i >= count - tailFade) {
        env *= (count - i) / tailFade;
      }

      final outIdx = _resolveOutIndex(startSample + i);
      if (outIdx < 0) break;
      mix[outIdx] += sampleVal * env * gain;
    }
  }

  void _addBuffer(Float64List buf, int startSample, double gain) {
    final len = buf.length;
    for (var i = 0; i < len; i++) {
      final outIdx = _resolveOutIndex(startSample + i);
      if (outIdx < 0) break;
      mix[outIdx] += buf[i] * gain;
    }
  }

  int _resolveOutIndex(int rawIdx) {
    if (rawIdx < leadInSamples) return -1;
    if (rawIdx < totalSamples) return rawIdx;
    if (!loopable) return -1;
    return leadInSamples + ((rawIdx - leadInSamples) % musicSamples);
  }

  Uint8List finalizeWav() {
    // Guarantee exact digital silence across the leading DAC/Bluetooth wake-up pad.
    for (var i = 0; i < leadInSamples; i++) {
      mix[i] = 0.0;
    }

    // Gentle tanh soft-limiter preserving clean dynamics while preventing digital clipping.
    const ceiling = 0.95;
    const invCeiling = 1.0 / ceiling;
    for (var i = leadInSamples; i < totalSamples; i++) {
      final x = mix[i];
      if (x == 0.0) continue;
      mix[i] = ceiling * AudioTrackRenderer._tanh(x * invCeiling);
    }

    // 2 ms anti-click tail fade on non-looping tracks.
    if (!loopable && musicSamples > 16) {
      final fade = math.min(musicSamples, (0.002 * sampleRate).round());
      for (var i = 0; i < fade; i++) {
        mix[totalSamples - 1 - i] *= i / fade;
      }
    }

    return AudioTrackRenderer.encodeWav16FromFloat32(mix, sampleRate: sampleRate);
  }
}
