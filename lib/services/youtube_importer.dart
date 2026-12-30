import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/web_bridge.dart';
import '../dsp/yin_detector.dart';

/// Signature of an injectable pitch detector (defaults to [YinDetector.detectPitch]):
/// returns `{detected: bool, frequency: double, confidence: double, rms: double}`.
typedef KaraokePitchDetector = Map<String, dynamic> Function(
  Float32List samples,
  double sampleRate,
  double minFreq,
  double maxFreq,
  double threshold,
  double rmsGate,
);

/// Imports Karaoke charts (lyrics + melody pitch contour):
///   1. YouTube URLs on Desktop via yt-dlp (+ optional ffmpeg WAV -> YIN pitch scanner)
///   2. Timestamped WebVTT (.vtt) or LRC (.lrc) lyrics pasted directly (works offline & on Android)
///   3. Local 16-bit PCM WAV files -> melody pitch contour extraction via YIN
///
/// Saved persistently under `<storage>/karaoke_songs/*.json` so imported songs
/// work offline forever. `<storage>` is [storageDirOverride] (tests use a temp
/// dir) or path_provider's application documents directory (resolve once via
/// [ensureStorageDir]).
class YouTubeImporter {
  YouTubeImporter._();

  static const String songsDirName = 'karaoke_songs';

  /// Base storage directory override; songs live in `<override>/karaoke_songs`.
  static String? storageDirOverride;
  static String? _resolvedDir;

  /// Optional pitch detector override (defaults to [YinDetector.detectPitch]).
  static KaraokePitchDetector? pitchDetector;

  // ---------------------------------------------------------------------------
  // Storage resolution
  // ---------------------------------------------------------------------------

  static Future<String?> ensureStorageDir() async {
    final ov = storageDirOverride;
    if (ov != null && ov.isNotEmpty) return ov;
    if (_resolvedDir != null) return _resolvedDir;
    try {
      final dir = await getApplicationDocumentsDirectory();
      _resolvedDir = dir.path;
    } catch (_) {
      _resolvedDir = null;
    }
    return _resolvedDir;
  }

  static String? get storageDir {
    final ov = storageDirOverride;
    if (ov != null && ov.isNotEmpty) return ov;
    return _resolvedDir;
  }

  /// Absolute karaoke_songs directory (null until storage is resolved).
  static String? get songsDir {
    final base = storageDir;
    if (base == null) return null;
    return _join(base, songsDirName);
  }

  // ---------------------------------------------------------------------------
  // Parsers
  // ---------------------------------------------------------------------------

  static final RegExp _videoIdRe =
      RegExp(r'(?:v=|youtu\.be/|shorts/|embed/)([A-Za-z0-9_-]{11})');
  static final RegExp _bareIdRe = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static String extractVideoId(String url) {
    final clean = url.trim();
    if (clean.isEmpty) return '';
    final m = _videoIdRe.firstMatch(clean);
    if (m != null) return m.group(1)!;
    if (clean.length == 11 && _bareIdRe.hasMatch(clean)) return clean;
    return '';
  }

  static final RegExp _vttTimeRe = RegExp(
      r'(\d{1,2}:)?(\d{2}):(\d{2})[\.,](\d{3})\s*-->\s*(\d{1,2}:)?(\d{2}):(\d{2})[\.,](\d{3})');
  static final RegExp _tagRe = RegExp(r'<[^>]+>');

  /// WebVTT -> `[{start, duration, lyric}]` (dedupes rolling repeated captions).
  static List<Map<String, dynamic>> parseVttLyrics(String vttText) {
    final lines = vttText.replaceAll('\r\n', '\n').split('\n');
    final out = <Map<String, dynamic>>[];

    var i = 0;
    var lastClean = '';
    while (i < lines.length) {
      final line = lines[i].trim();
      final m = _vttTimeRe.firstMatch(line);
      if (m != null) {
        final startS = _vttMatchToSec(m, 1);
        final endS = _vttMatchToSec(m, 5);
        i++;
        final textParts = <String>[];
        while (i < lines.length && lines[i].trim().isNotEmpty) {
          var raw = lines[i].replaceAll(_tagRe, '').trim();
          raw = raw
              .replaceAll('&amp;', '&')
              .replaceAll('&apos;', "'")
              .replaceAll('&#39;', "'")
              .replaceAll('&quot;', '"');
          if (raw.isNotEmpty) textParts.add(raw);
          i++;
        }
        final lyric = textParts.join(' ').trim();
        if (lyric.isNotEmpty && lyric != lastClean) {
          lastClean = lyric;
          final dur = math.max(0.4, endS - startS);
          out.add({
            'start': startS,
            'duration': math.min(dur, 6.0),
            'lyric': lyric,
          });
        }
      } else {
        i++;
      }
    }
    return out;
  }

  static double _vttMatchToSec(RegExpMatch m, int groupOffset) {
    final hStr = m.group(groupOffset) ?? '';
    final h = hStr.isEmpty ? 0.0 : double.parse(hStr.replaceAll(':', ''));
    final mins = double.parse(m.group(groupOffset + 1)!);
    final secs = double.parse(m.group(groupOffset + 2)!);
    final ms = double.parse(m.group(groupOffset + 3)!);
    return h * 3600.0 + mins * 60.0 + secs + ms / 1000.0;
  }

  static final RegExp _lrcRe =
      RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\](.*)');

  /// LRC -> `[{start, duration, lyric}]` (durations from the next timestamp,
  /// clamped 0.45–5.0s; last line 2.4s).
  static List<Map<String, dynamic>> parseLrcLyrics(String lrcText) {
    final lines = lrcText.replaceAll('\r\n', '\n').split('\n');
    final stamped = <Map<String, dynamic>>[];

    for (final raw in lines) {
      final m = _lrcRe.firstMatch(raw.trim());
      if (m != null) {
        final mins = double.parse(m.group(1)!);
        final secs = double.parse(m.group(2)!);
        final fracStr = m.group(3) ?? '';
        var frac = 0.0;
        if (fracStr.isNotEmpty) {
          frac = double.parse(fracStr) / math.pow(10.0, fracStr.length);
        }
        final lyric = (m.group(4) ?? '').trim();
        if (lyric.isNotEmpty) {
          stamped.add({'start': mins * 60.0 + secs + frac, 'lyric': lyric});
        }
      }
    }

    stamped.sort(
        (a, b) => (a['start'] as double).compareTo(b['start'] as double));
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < stamped.length; i++) {
      final startS = stamped[i]['start'] as double;
      var dur = 2.4;
      if (i + 1 < stamped.length) {
        dur = ((stamped[i + 1]['start'] as double) - startS)
            .clamp(0.45, 5.0)
            .toDouble();
      }
      out.add({
        'start': startS,
        'duration': dur,
        'lyric': '${stamped[i]['lyric']}',
      });
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // WAV pitch contour
  // ---------------------------------------------------------------------------

  /// Pure-Dart 16-bit PCM WAV reader -> melody pitch contour
  /// `[{start, duration, midi}]` using YIN.
  static List<Map<String, dynamic>> extractPitchContourFromWav(String wavPath,
      {double stepSec = 0.22, double maxSec = 90.0}) {
    final fileBytes = readFileBytesSync(wavPath);
    if (fileBytes == null) return [];
    return extractPitchContourFromWavBytes(fileBytes,
        stepSec: stepSec, maxSec: maxSec);
  }

  /// Same as [extractPitchContourFromWav] but from in-memory WAV bytes.
  static List<Map<String, dynamic>> extractPitchContourFromWavBytes(
      Uint8List fileBytes,
      {double stepSec = 0.22,
      double maxSec = 90.0}) {
    final contour = <Map<String, dynamic>>[];
    if (fileBytes.length < 44) return contour;
    final bd = ByteData.sublistView(fileBytes);

    final riff = String.fromCharCodes(fileBytes.sublist(0, 4));
    final wave = String.fromCharCodes(fileBytes.sublist(8, 12));
    if (riff != 'RIFF' || wave != 'WAVE') return contour;

    var sampleRate = 22050;
    var channels = 1;
    var bitsPerSample = 16;
    var dataBytes = Uint8List(0);

    var pos = 12;
    final len = fileBytes.length;
    while (pos + 8 <= len) {
      final chunkId = String.fromCharCodes(fileBytes.sublist(pos, pos + 4));
      final chunkSize = bd.getUint32(pos + 4, Endian.little);
      pos += 8;
      if (chunkId == 'fmt ') {
        final fmtStart = pos;
        if (pos + 16 <= len) {
          channels = math.max(1, bd.getUint16(pos + 2, Endian.little));
          sampleRate = math.max(8000, bd.getUint32(pos + 4, Endian.little));
          bitsPerSample = bd.getUint16(pos + 14, Endian.little);
        }
        pos = fmtStart + chunkSize;
      } else if (chunkId == 'data') {
        final maxBytes = math.min(
            chunkSize, (maxSec * sampleRate * channels * 2.0).toInt());
        final end = math.min(len, pos + maxBytes);
        dataBytes = Uint8List.sublistView(fileBytes, pos, end);
        break;
      } else {
        pos += chunkSize;
      }
    }

    if (bitsPerSample != 16 || dataBytes.isEmpty) return contour;

    final frameStride = channels * 2;
    final totalFrames = dataBytes.length ~/ frameStride;
    const winSize = 2048;
    final hop = math.max(256, (stepSec * sampleRate).round());
    final window = Float32List(winSize);
    final customDetect = pitchDetector;

    var p = 0;
    Map<String, dynamic>? prevEvent;
    while (p + winSize <= totalFrames) {
      for (var i = 0; i < winSize; i++) {
        final bIdx = (p + i) * frameStride;
        final lo = dataBytes[bIdx];
        final hi = dataBytes[bIdx + 1];
        var s16 = lo | (hi << 8);
        if (s16 >= 32768) s16 -= 65536;
        window[i] = s16 / 32768.0;
      }

      final res = customDetect != null
          ? customDetect(
              window, sampleRate.toDouble(), 110.0, 900.0, 0.17, 0.015)
          : YinDetector.detectPitch(
              window,
              sampleRate,
              minFreq: 110.0,
              maxFreq: 900.0,
              threshold: 0.17,
              minRms: 0.015,
            );
      final tSec = p / sampleRate;
      if (res['detected'] == true) {
        final midiN = MusicTheory.freqToMidiFloat(
                (res['frequency'] as num).toDouble())
            .round()
            .clamp(45, 81);
        if (prevEvent != null &&
            prevEvent['midi'] == midiN &&
            (tSec -
                    ((prevEvent['start'] as double) +
                        (prevEvent['duration'] as double))) <=
                stepSec * 1.4) {
          prevEvent['duration'] =
              (tSec + stepSec) - (prevEvent['start'] as double);
        } else {
          final ev = <String, dynamic>{
            'start': tSec,
            'duration': stepSec,
            'midi': midiN,
          };
          contour.add(ev);
          prevEvent = ev;
        }
      }
      p += hop;
    }

    return contour;
  }

  /// Combines lyrics and pitch contour (supports lyrics+pitch, pitch-only, or lyrics-only charts!)
  static List<Map<String, dynamic>> mergeLyricsAndPitches(
    List<Map<String, dynamic>> lyrics,
    List<Map<String, dynamic>> pitches, [
    int homeMidi = 60,
  ]) {
    final events = <Map<String, dynamic>>[];

    // Case 1: Pitch-only (no subtitles on video, e.g. instrumental / humming / vocal melody track!)
    if (lyrics.isEmpty && pitches.isNotEmpty) {
      for (final p in pitches) {
        final m = (p['midi'] as num).toInt();
        events.add({
          'start': (p['start'] as num).toDouble(),
          'duration': math.max(0.28, (p['duration'] as num).toDouble()),
          'midi': m,
          'lyric':
              '${MusicTheory.midiToNoteName(m)} (${MusicTheory.midiToSolfege(m)})',
        });
      }
      return events;
    }

    // Case 2: Lyrics + Pitch contour (snap each lyric phrase to median detected pitch in its window!)
    if (lyrics.isNotEmpty && pitches.isNotEmpty) {
      for (final lyr in lyrics) {
        final s = (lyr['start'] as num).toDouble();
        final d = (lyr['duration'] as num).toDouble();
        final e = s + d;
        final bucket = <int>[];
        for (final p in pitches) {
          final ps = (p['start'] as num).toDouble();
          if (ps >= s && ps < e) bucket.add((p['midi'] as num).toInt());
        }
        if (bucket.isEmpty) {
          for (final p in pitches) {
            final ps = (p['start'] as num).toDouble();
            if (ps >= s - 0.12 && ps <= e + 0.12) {
              bucket.add((p['midi'] as num).toInt());
            }
          }
        }
        var chosenMidi = homeMidi + 4;
        if (bucket.isNotEmpty) {
          bucket.sort();
          chosenMidi = bucket[bucket.length ~/ 2];
        }
        events.add({
          'start': s,
          'duration': d,
          'midi': chosenMidi,
          'lyric': '${lyr['lyric']}',
        });
      }
      return events;
    }

    // Case 3: Lyrics only (assign a gentle singable pentatonic guide line so learners can still practice pitch!)
    const guidePattern = [0, 2, 4, 7, 4, 2];
    for (var i = 0; i < lyrics.length; i++) {
      final lyr = lyrics[i];
      events.add({
        'start': (lyr['start'] as num).toDouble(),
        'duration': (lyr['duration'] as num).toDouble(),
        'midi': homeMidi + guidePattern[i % guidePattern.length],
        'lyric': '${lyr['lyric']}',
      });
    }
    return events;
  }

  // ---------------------------------------------------------------------------
  // Importers
  // ---------------------------------------------------------------------------

  /// Desktop-only YouTube import via yt-dlp (+ffmpeg). Mobile/web return
  /// `{ok: false, needs_helper: true, message}`.
  static Future<Map<String, dynamic>> importFromYoutube(String url,
      {bool extractAudioPitch = true, int homeMidi = 60}) async {
    final vid = extractVideoId(url);
    if (vid.isEmpty) {
      return {
        'ok': false,
        'message':
            'Please paste a valid YouTube URL (e.g. https://www.youtube.com/watch?v=...).',
      };
    }

    if (kIsWeb || platformIsAndroid || platformIsIOS) {
      return {
        'ok': false,
        'needs_helper': true,
        'message':
            'Direct YouTube download needs desktop yt-dlp. On Web/Mobile, paste LRC/VTT lyrics below or import a JSON chart created with tools/import_youtube_song.py!',
      };
    }

    // Verify yt-dlp availability
    const ytdlpBin = 'yt-dlp';
    final check = await runExternalProcess(ytdlpBin, ['--version']);
    if (check.exitCode != 0) {
      return {
        'ok': false,
        'needs_helper': true,
        'message':
            'yt-dlp was not found on your PATH. Install yt-dlp (and ffmpeg for pitch extraction), or paste LRC/VTT lyrics right below!',
      };
    }

    final base = await ensureStorageDir() ?? systemTempPath;
    final tmpDir = _join(base, 'yt_tmp_$vid');
    createDirectorySync(tmpDir);
    final outTpl = _join(tmpDir, 'track.%(ext)s');

    // Fetch title + subtitles (auto or manual English)
    var songTitle = 'YouTube Song ($vid)';
    final titleRes = await runExternalProcess(
        ytdlpBin, ['--no-playlist', '--print', '%(title)s', url]);
    final tClean = titleRes.stdout.trim().split('\n')[0].trim();
    if (tClean.isNotEmpty) songTitle = tClean;

    await runExternalProcess(ytdlpBin, [
      '--no-playlist', '--skip-download', //
      '--write-auto-subs', '--write-subs',
      '--sub-langs', 'en.*,en',
      '--sub-format', 'vtt',
      '-o', outTpl,
      url,
    ]);

    var lyrics = <Map<String, dynamic>>[];
    for (final vttPath in listDirectoryFilesSync(tmpDir, suffix: '.vtt')) {
      final rawVtt = readFileStringSync(vttPath);
      if (rawVtt != null) {
        lyrics = parseVttLyrics(rawVtt);
        break;
      }
    }

    // Optional audio download -> WAV -> YIN pitch contour
    var pitches = <Map<String, dynamic>>[];
    if (extractAudioPitch) {
      final wavPath = _join(tmpDir, 'track.wav');
      final aRes = await runExternalProcess(ytdlpBin, [
        '--no-playlist', '-x', //
        '--audio-format', 'wav',
        '--postprocessor-args', 'ffmpeg:-ac 1 -ar 22050 -t 90',
        '-o', outTpl,
        url,
      ]);
      if (aRes.exitCode == 0 && fileExistsSync(wavPath)) {
        pitches =
            extractPitchContourFromWav(wavPath, stepSec: 0.22, maxSec: 90.0);
      }
    }

    final events = mergeLyricsAndPitches(lyrics, pitches, homeMidi);
    if (events.isEmpty) {
      return {
        'ok': false,
        'message':
            "Couldn't find English captions or extractable audio for that video. Try a video with captions or paste LRC/VTT lyrics below!",
      };
    }

    final lastEv = events.last;
    final totalDur = (lastEv['start'] as double) +
        (lastEv['duration'] as double) +
        1.0;
    final kind = (lyrics.isNotEmpty && pitches.isNotEmpty)
        ? 'Lyrics + Pitch'
        : (lyrics.isEmpty ? 'Pitch Only' : 'Lyrics + Guide');
    final chart = <String, dynamic>{
      'id': 'yt_$vid',
      'title': songTitle,
      'artist': 'YouTube Import ($kind)',
      'source_url': url,
      'bpm': 100.0,
      'total_duration': totalDur,
      'events': events,
    };
    saveCustomSong(chart);
    return {
      'ok': true,
      'chart': chart,
      'message': "Imported '$songTitle' (${events.length} phrases)!",
    };
  }

  /// Builds (and saves) a karaoke chart from pasted WebVTT, LRC or plain lyrics.
  static Map<String, dynamic> createChartFromPastedText(
      String title, String rawText,
      [int homeMidi = 60]) {
    var cleanTitle = title.trim();
    if (cleanTitle.isEmpty) cleanTitle = 'My Karaoke Song';

    var lyrics = <Map<String, dynamic>>[];
    if (rawText.contains('-->')) {
      lyrics = parseVttLyrics(rawText);
    } else if (rawText.contains('[') && rawText.contains(':')) {
      lyrics = parseLrcLyrics(rawText);
    } else {
      // Plain lines -> auto-pace 2.2 seconds per line so learners can paste ANY song lyrics!
      var t = 1.0;
      for (final rawLine in rawText.replaceAll('\r\n', '\n').split('\n')) {
        final ln = rawLine.trim();
        if (ln.isNotEmpty) {
          lyrics.add({'start': t, 'duration': 2.2, 'lyric': ln});
          t += 2.4;
        }
      }
    }

    if (lyrics.isEmpty) {
      return {
        'ok': false,
        'message': 'Paste some lyrics (plain text, LRC, or WebVTT) first!',
      };
    }

    final events = mergeLyricsAndPitches(lyrics, const [], homeMidi);
    final lastEv = events.last;
    final unix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final chart = <String, dynamic>{
      'id': 'custom_$unix',
      'title': cleanTitle,
      'artist': 'Custom Lyrics',
      'bpm': 96.0,
      'total_duration':
          (lastEv['start'] as double) + (lastEv['duration'] as double) + 1.0,
      'events': events,
    };
    saveCustomSong(chart);
    return {
      'ok': true,
      'chart': chart,
      'message': "Created '$cleanTitle' with ${events.length} lyric lines!",
    };
  }

  // ---------------------------------------------------------------------------
  // Persistence (<storage>/karaoke_songs/<id>.json)
  // ---------------------------------------------------------------------------

  static const String webKaraokeSongsKey = 'mulingo_karaoke_songs_v1';
  static bool get _useWebKv =>
      storageDirOverride == null && (kIsWeb || WebBridge.memoryStoreForTesting != null);

  /// Writes `<songsDir>/<id>.json` (tab-indented) on native, or `localStorage` on Web.
  static bool saveCustomSong(Map<String, dynamic> chart) {
    if (_useWebKv) {
      final all = listSavedSongs();
      final id = '${chart['id'] ?? ''}';
      all.removeWhere((s) => '${s['id'] ?? ''}' == id);
      all.add(Map<String, dynamic>.from(chart));
      return WebBridge.kvSet(webKaraokeSongsKey, jsonEncode(all));
    }
    final dir = songsDir;
    if (dir == null) return false;
    createDirectorySync(dir);
    final path = _join(dir, '${chart['id'] ?? 'song'}.json');
    return writeFileStringSync(
      path,
      const JsonEncoder.withIndent('\t').convert(chart),
      createParent: true,
    );
  }

  static List<Map<String, dynamic>> listSavedSongs() {
    final out = <Map<String, dynamic>>[];
    if (_useWebKv) {
      final raw = WebBridge.kvGet(webKaraokeSongsKey);
      if (raw == null || raw.isEmpty) return out;
      try {
        final parsed = jsonDecode(raw);
        if (parsed is List) {
          for (final item in parsed) {
            if (item is Map && item.containsKey('events')) {
              out.add(Map<String, dynamic>.from(item));
            }
          }
        }
      } catch (_) {}
      return out;
    }
    final dir = songsDir;
    if (dir == null) return out;
    for (final path in listDirectoryFilesSync(dir, suffix: '.json')) {
      final raw = readFileStringSync(path);
      if (raw == null || raw.isEmpty) continue;
      try {
        final parsed = jsonDecode(raw);
        if (parsed is Map && parsed.containsKey('events')) {
          out.add(Map<String, dynamic>.from(parsed));
        }
      } catch (_) {}
    }
    return out;
  }

  /// Async convenience: resolves storage first, then lists.
  static Future<List<Map<String, dynamic>>> listSavedSongsAsync() async {
    if (!_useWebKv) await ensureStorageDir();
    return listSavedSongs();
  }

  static String _join(String a, String b) {
    if (a.endsWith('/') || a.endsWith(platformPathSeparator)) return '$a$b';
    return '$a$platformPathSeparator$b';
  }
}
