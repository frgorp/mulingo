import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../core/platform_io.dart';
import '../core/web_bridge.dart';

import '../core/music_theory.dart';

/// Offline Optical Music Recognition (OMR) Sheet Music Photo Scanner & Imported
/// Song Storage.
///
/// Scans PNG/JPG/WEBP sheet music photos directly in pure Dart:
///   1. Adaptive grayscale luminance thresholding (handles warm/uneven phone camera lighting)
///   2. Horizontal ink-projection staff-line detection (clusters of 5 evenly spaced lines)
///   3. Staff-line suppression + connected-component notehead blob detection
///   4. Diatonic staff-step -> MIDI pitch mapping (Treble or Bass clef + Key signature)
///   5. Saves verified songs to `<storage>/imported_songs.json` so they appear in the Global Songbook!
///
/// Storage lives at `<storageDirOverride ?? ApplicationDocumentsDirectory>/imported_songs.json`.
/// Sync persistence methods use [storageDirOverride] or the directory cached by
/// [ensureStorageDir]; call `await SheetMusicScanner.ensureStorageDir()` once at startup.
class SheetMusicScanner {
  SheetMusicScanner._();

  static const String importedFileName = 'imported_songs.json';

  /// Base storage directory override (tests point this at a temp dir).
  static String? storageDirOverride;
  static String? _resolvedDir;

  /// Key signature accidental adjustments by diatonic letter (0=C, 1=D, 2=E, 3=F, 4=G, 5=A, 6=B)
  static const Map<String, Map<String, dynamic>> keySignatures = {
    'C': {
      'label': 'C Major / A Minor (0)',
      'adj': [0, 0, 0, 0, 0, 0, 0],
    },
    'G': {
      'label': 'G Major / E Minor (1# F#)',
      'adj': [0, 0, 0, 1, 0, 0, 0],
    },
    'D': {
      'label': 'D Major / B Minor (2# F#, C#)',
      'adj': [1, 0, 0, 1, 0, 0, 0],
    },
    'F': {
      'label': 'F Major / D Minor (1b Bb)',
      'adj': [0, 0, 0, 0, 0, 0, -1],
    },
    'Bb': {
      'label': 'Bb Major / G Minor (2b Bb, Eb)',
      'adj': [0, 0, -1, 0, 0, 0, -1],
    },
  };

  static const List<int> diatonicSemitones = [0, 2, 4, 5, 7, 9, 11];

  static final math.Random _rng = math.Random();

  // ---------------------------------------------------------------------------
  // Storage resolution
  // ---------------------------------------------------------------------------

  /// Resolves (and caches) the base storage directory. Uses [storageDirOverride]
  /// when set, else path_provider's application documents directory.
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

  /// Synchronously known base storage dir (override or cached), else null.
  static String? get storageDir {
    final ov = storageDirOverride;
    if (ov != null && ov.isNotEmpty) return ov;
    return _resolvedDir;
  }

  /// Full path of imported_songs.json (null until storage is resolved).
  static String? get importedPath {
    final d = storageDir;
    if (d == null) return null;
    return '$d$platformPathSeparator$importedFileName';
  }

  static const String webImportedSongsKey = 'mulingo_imported_songs_v1';
  static bool get _useWebKv =>
      storageDirOverride == null && (kIsWeb || WebBridge.memoryStoreForTesting != null);

  // ---------------------------------------------------------------------------
  // Scanning
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _scanError(String msg, img.Image? overlay) => {
        'ok': false,
        'error': msg,
        'notes': <Map<String, dynamic>>[],
        'staves_found': 0,
        'overlay_image': overlay,
      };

  /// Loads a PNG/JPG/WEBP file from disk and runs offline OMR scanning on it.
  static Map<String, dynamic> scanImageFile(String filePath,
      {String clef = 'treble', String keySig = 'C'}) {
    final bytes = readFileBytesSync(filePath);
    if (bytes == null) {
      return _scanError(
          'Could not load image file (use PNG, JPG, or WEBP).', null);
    }
    return scanImageBytes(bytes, clef: clef, keySig: keySig);
  }

  /// Decodes raw encoded image bytes (PNG/JPG/WEBP/...) and scans them.
  static Map<String, dynamic> scanImageBytes(Uint8List bytes,
      {String clef = 'treble', String keySig = 'C'}) {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      return _scanError(
          'Could not load image file (use PNG, JPG, or WEBP).', null);
    }
    return scanImage(decoded, clef: clef, keySig: keySig);
  }

  /// Scans an in-memory [img.Image] for staves and noteheads. Returns
  /// `{ok, error, notes: [{midi, beats, chord}], staves_found, overlay_image: img.Image}`.
  static Map<String, dynamic> scanImage(img.Image srcImg,
      {String clef = 'treble', String keySig = 'C'}) {
    var image = srcImg
        .clone(noAnimation: true)
        .convert(format: img.Format.uint8, numChannels: 4, alpha: 255);

    // Normalize to comfortable processing resolution (max 960px wide for snappy scanning)
    final origW = image.width;
    final origH = image.height;
    if (origW > 960) {
      final scale = 960.0 / origW;
      image = img.copyResize(image,
          width: 960,
          height: math.max(64, (origH * scale).round()),
          interpolation: img.Interpolation.linear);
    }

    final w = image.width;
    final h = image.height;
    if (w < 40 || h < 40) {
      return _scanError('Image is too small to scan.', image);
    }

    // Step 1: Luminance map + adaptive threshold (mean - 0.18 * spread, clamped nicely)
    final rgba = image.getBytes(order: img.ChannelOrder.rgba);
    final lum = Float32List(w * h);
    var lumSum = 0.0;
    var lumMin = 1.0;
    var lumMax = 0.0;
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      final l = 0.299 * (rgba[o] / 255.0) +
          0.587 * (rgba[o + 1] / 255.0) +
          0.114 * (rgba[o + 2] / 255.0);
      lum[i] = l;
      lumSum += l;
      if (l < lumMin) lumMin = l;
      if (l > lumMax) lumMax = l;
    }

    final meanL = lumSum / (w * h);
    final thresh = math
        .min(meanL * 0.78, lumMin + (lumMax - lumMin) * 0.52)
        .clamp(0.22, 0.72)
        .toDouble();

    final dark = Uint8List(w * h);
    final rowCounts = Int32List(h);
    for (var y = 0; y < h; y++) {
      var rc = 0;
      final rowOff = y * w;
      for (var x = 0; x < w; x++) {
        if (lum[rowOff + x] < thresh) {
          dark[rowOff + x] = 1;
          rc++;
        }
      }
      rowCounts[y] = rc;
    }

    // Step 2: Detect horizontal staff lines (rows with high horizontal ink coverage)
    final lineThresh = (w * 0.34).toInt();
    final staffLineYs = <double>[];
    var yIdx = 0;
    while (yIdx < h) {
      if (rowCounts[yIdx] >= lineThresh) {
        final runStart = yIdx;
        while (yIdx < h && rowCounts[yIdx] >= lineThresh) {
          yIdx++;
        }
        final runEnd = yIdx - 1;
        final runH = runEnd - runStart + 1;
        if (runH <= math.max(6, (h * 0.025).toInt())) {
          staffLineYs.add((runStart + runEnd) * 0.5);
        }
      } else {
        yIdx++;
      }
    }

    // Cluster detected lines into 5-line musical staves
    final staves = <Map<String, dynamic>>[];
    var li = 0;
    while (li + 4 < staffLineYs.length) {
      final g0 = staffLineYs[li + 1] - staffLineYs[li];
      final g1 = staffLineYs[li + 2] - staffLineYs[li + 1];
      final g2 = staffLineYs[li + 3] - staffLineYs[li + 2];
      final g3 = staffLineYs[li + 4] - staffLineYs[li + 3];
      final avgGap = (g0 + g1 + g2 + g3) * 0.25;
      if (avgGap >= 4.0 && avgGap <= h * 0.14) {
        final maxDev = math.max(
            math.max((g0 - avgGap).abs(), (g1 - avgGap).abs()),
            math.max((g2 - avgGap).abs(), (g3 - avgGap).abs()));
        if (maxDev <= math.max(2.5, avgGap * 0.32)) {
          staves.add({
            'top_y': staffLineYs[li],
            'bottom_y': staffLineYs[li + 4],
            'gap': avgGap,
            'lines': <double>[
              staffLineYs[li],
              staffLineYs[li + 1],
              staffLineYs[li + 2],
              staffLineYs[li + 3],
              staffLineYs[li + 4],
            ],
          });
          li += 5;
          continue;
        }
      }
      li++;
    }

    // Create visual annotation overlay image so the user sees detected staves & noteheads!
    final overlay = image.clone();
    final detectedNotes = <Map<String, dynamic>>[];
    final teal = img.ColorRgba8(0x4A, 0x98, 0x94, 0xFF);
    final green = img.ColorRgba8(0x5A, 0x93, 0x67, 0xFF);

    for (final st in staves) {
      final topY = st['top_y'] as double;
      final botY = st['bottom_y'] as double;
      final gap = st['gap'] as double;
      final lines = st['lines'] as List<double>;

      // Draw subtle teal indicator along detected staff lines on preview overlay
      for (final lyF in lines) {
        final ly = lyF.round().clamp(0, h - 1);
        for (var x = 0; x < w; x += 3) {
          overlay.setPixel(x, ly, teal);
        }
      }

      // Build a clean staff-removed vertical-thickness mask inside this staff band
      // (including 3 ledger lines above/below)
      final bandTop = math.max(0, (topY - gap * 3.0).floor());
      final bandBot = math.min(h - 1, (botY + gap * 3.0).ceil());
      final minThick = math.max(3, (gap * 0.42).round());
      final maxThick = math.max(minThick + 3, (gap * 1.35).round());
      final minW = math.max(4, (gap * 0.50).round());
      final maxW = math.max(minW + 6, (gap * 1.9).round());

      // Skip left clef area (~12% of width, or left-most dense block)
      final scanXStart = (w * 0.11).toInt();
      final scanXEnd = (w * 0.96).toInt();

      // Mark pixels belonging to thick vertical runs (noteheads are thicker than thin 1-3px staff lines!)
      final blobMask = Uint8List(w * h);
      for (var x = scanXStart; x < scanXEnd; x++) {
        var y = bandTop;
        while (y <= bandBot) {
          if (dark[y * w + x] == 1) {
            final rs = y;
            while (y <= bandBot && dark[y * w + x] == 1) {
              y++;
            }
            final runLen = y - rs;
            if (runLen >= minThick && runLen <= maxThick) {
              for (var ry = rs; ry < y; ry++) {
                blobMask[ry * w + x] = 1;
              }
            }
          } else {
            y++;
          }
        }
      }

      // Connected-component flood fill on blob_mask to isolate individual noteheads
      final visited = Uint8List(w * h);
      final staffCandidates = <Map<String, dynamic>>[];
      const dirs = [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ];

      for (var y = bandTop; y <= bandBot; y++) {
        for (var x = scanXStart; x < scanXEnd; x++) {
          final idx = y * w + x;
          if (blobMask[idx] == 1 && visited[idx] == 0) {
            final q = <int>[idx];
            visited[idx] = 1;
            var minX = x;
            var maxX = x;
            var minY = y;
            var maxY = y;
            var sumX = 0.0;
            var sumY = 0.0;
            var count = 0;
            var head = 0;
            while (head < q.length) {
              final cur = q[head];
              head++;
              final cyI = cur ~/ w;
              final cxI = cur % w;
              minX = math.min(minX, cxI);
              maxX = math.max(maxX, cxI);
              minY = math.min(minY, cyI);
              maxY = math.max(maxY, cyI);
              sumX += cxI;
              sumY += cyI;
              count++;
              for (final d in dirs) {
                final nx = cxI + d[0];
                final ny = cyI + d[1];
                if (nx >= scanXStart &&
                    nx < scanXEnd &&
                    ny >= bandTop &&
                    ny <= bandBot) {
                  final nidx = ny * w + nx;
                  if (blobMask[nidx] == 1 && visited[nidx] == 0) {
                    visited[nidx] = 1;
                    q.add(nidx);
                  }
                }
              }
            }

            final bw = maxX - minX + 1;
            final bh = maxY - minY + 1;
            if (bw >= minW &&
                bw <= maxW &&
                bh >= minThick &&
                bh <= maxThick) {
              final area = (bw * bh).toDouble();
              final fillRatio = count / math.max(1.0, area);
              if (fillRatio >= 0.30) {
                final cx = sumX / count;
                final cy = sumY / count;
                final step = ((botY - cy) / (gap * 0.5)).round();
                final midi = staffStepToMidi(step, clef: clef, keySig: keySig);
                final dur = fillRatio < 0.52 ? 2.0 : 1.0;
                staffCandidates.add({
                  'x': cx,
                  'y': cy,
                  'midi': midi,
                  'beats': dur,
                  'chord': guessChordForMidi(midi),
                  'bbox': <int>[minX, minY, bw, bh],
                });
              }
            }
          }
        }
      }

      // Sort left-to-right and merge accidental near-duplicate hits closer than 0.65 * gap
      staffCandidates
          .sort((a, b) => (a['x'] as double).compareTo(b['x'] as double));
      var lastX = -999.0;
      for (final cand in staffCandidates) {
        final cx = cand['x'] as double;
        if (cx - lastX < gap * 0.65) continue;
        lastX = cx;
        detectedNotes.add({
          'midi': cand['midi'] as int,
          'beats': cand['beats'] as double,
          'chord': cand['chord'] as String,
        });
        _drawOverlayBox(overlay, cand['bbox'] as List<int>, green);
      }
    }

    return {
      'ok': detectedNotes.isNotEmpty,
      'error': detectedNotes.isNotEmpty
          ? ''
          : 'Found ${staves.length} staff(s), but no clear noteheads. Try a brighter, flat photo — or add/edit notes directly on the right!',
      'notes': detectedNotes,
      'staves_found': staves.length,
      'overlay_image': overlay,
    };
  }

  static int staffStepToMidi(int step,
      {String clef = 'treble', String keySig = 'C'}) {
    // Bottom line: E4 (octave 4, diatonic 2) for treble; G2 (octave 2, diatonic 4) for bass
    final bottomDiatonic = clef != 'bass' ? (4 * 7 + 2) : (2 * 7 + 4);
    final diatonicIdx = bottomDiatonic + step;
    final oct = (diatonicIdx / 7.0).floor();
    final deg = MusicTheory.posMod(diatonicIdx, 7);
    final ks = keySignatures[keySig] ?? keySignatures['C']!;
    final adj = (ks['adj'] as List)[deg] as int;
    final midi = (oct + 1) * 12 + diatonicSemitones[deg] + adj;
    return midi.clamp(36, 88);
  }

  static String guessChordForMidi(int midi) {
    switch (MusicTheory.posMod(midi, 12)) {
      case 0:
      case 4:
        return 'C';
      case 2:
      case 7:
      case 11:
        return 'G';
      case 5:
        return 'F';
      case 9:
        return 'Am';
      default:
        return 'C';
    }
  }

  /// [r] = [x, y, w, h]
  static void _drawOverlayBox(img.Image image, List<int> r, img.Color col) {
    final w = image.width;
    final h = image.height;
    final x1 = (r[0] - 2).clamp(0, w - 1);
    final y1 = (r[1] - 2).clamp(0, h - 1);
    final x2 = (r[0] + r[2] + 2).clamp(0, w - 1);
    final y2 = (r[1] + r[3] + 2).clamp(0, h - 1);
    for (var x = x1; x <= x2; x++) {
      image.setPixel(x, y1, col);
      image.setPixel(x, y2, col);
      if (y1 + 1 < h) image.setPixel(x, y1 + 1, col);
      if (y2 - 1 >= 0) image.setPixel(x, y2 - 1, col);
    }
    for (var y = y1; y <= y2; y++) {
      image.setPixel(x1, y, col);
      image.setPixel(x2, y, col);
      if (x1 + 1 < w) image.setPixel(x1 + 1, y, col);
      if (x2 - 1 >= 0) image.setPixel(x2 - 1, y, col);
    }
  }

  /// Generates a clean sample sheet-music image in memory so users can test scanning immediately!
  /// (760×220 warm paper, 5 two-pixel staff lines 20px apart starting at y=68,
  /// clef block, filled 9×7-radius oval noteheads + thin 2px stems.)
  static img.Image generateSampleSheetImage(List<int> midis,
      {String clef = 'treble'}) {
    const w = 760;
    const h = 220;
    final image = img.Image(width: w, height: h, numChannels: 4);
    img.fill(image, color: img.ColorRgba8(0xFA, 0xF6, 0xEC, 0xFF)); // Warm sheet-music paper!

    final ink = img.ColorRgba8(0x1B, 0x19, 0x18, 0xFF);
    const padX = 36;
    const gap = 20;
    const topY = 68;
    const botY = topY + gap * 4;

    void setPx(int x, int y) {
      if (x >= 0 && x < w && y >= 0 && y < h) image.setPixel(x, y, ink);
    }

    // Draw 5 crisp horizontal staff lines (2px thick)
    for (var i = 0; i < 5; i++) {
      final ly = topY + i * gap;
      for (var x = padX; x < w - padX; x++) {
        setPx(x, ly);
        setPx(x, ly + 1);
      }
    }

    // Draw left clef block indicator
    for (var y = topY - 10; y < botY + 10; y++) {
      for (var x = padX + 14; x < padX + 20; x++) {
        setPx(x, y);
      }
    }

    // Draw oval filled noteheads + thin 2px stems for each note
    const startX = 130.0;
    const usableW = (w - padX - 160) * 1.0;
    final n = math.max(1, midis.length);
    const rx = 9.0;
    const ry = 7.0;
    for (var i = 0; i < midis.length; i++) {
      final m = midis[i];
      final info = MusicTheory.midiToStaffStep(m, clef);
      final step = (info['step'] as num).toInt();
      final cx = (startX + usableW * (i + 0.5) / n).round();
      final cy = (botY - step * (gap * 0.5)).round();

      // Ledger line if needed
      if (step <= -2) {
        var s = -2;
        while (s >= step) {
          final ly = (botY - s * (gap * 0.5)).round();
          for (var lx = cx - 14; lx < cx + 15; lx++) {
            setPx(lx, ly);
          }
          s -= 2;
        }
      }

      // Solid notehead oval
      for (var dy = -ry.toInt() - 1; dy < ry.toInt() + 2; dy++) {
        for (var dx = -rx.toInt() - 1; dx < rx.toInt() + 2; dx++) {
          final norm = (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry);
          if (norm <= 1.0) setPx(cx + dx, cy + dy);
        }
      }

      // Thin 2px stem (thin enough to not confuse oval notehead width check!)
      final stemX = step < 4 ? cx + 8 : cx - 8;
      final yA = step < 4 ? cy - 46 : cy;
      final yB = step < 4 ? cy : cy + 46;
      for (var sy = math.max(0, yA); sy < math.min(h, yB); sy++) {
        if (stemX >= 0 && stemX + 1 < w) {
          image.setPixel(stemX, sy, ink);
          image.setPixel(stemX + 1, sy, ink);
        }
      }
    }

    return image;
  }

  // ---------------------------------------------------------------------------
  // Imported Songs Persistence (<storage>/imported_songs.json)
  // ---------------------------------------------------------------------------

  /// Synchronously loads saved imported songs. Returns `[]` when the file is
  /// missing or storage is not yet resolved.
  static List<Map<String, dynamic>> loadImportedSongs([String? path]) {
    final out = <Map<String, dynamic>>[];
    String? raw;
    if (path == null && _useWebKv) {
      raw = WebBridge.kvGet(webImportedSongsKey);
    } else {
      final p = path ?? importedPath;
      if (p == null) return out;
      raw = readFileStringSync(p);
    }
    if (raw == null || raw.isEmpty) return out;
    try {
      final parsed = jsonDecode(raw);
      if (parsed is List) {
        for (final item in parsed) {
          if (item is Map && item.containsKey('id') && item.containsKey('notes')) {
            out.add(Map<String, dynamic>.from(item));
          }
        }
      }
    } catch (_) {}
    return out;
  }

  /// Async convenience: resolves storage first, then loads.
  static Future<List<Map<String, dynamic>>> loadImportedSongsAsync(
      [String? path]) async {
    if (path == null && !_useWebKv) await ensureStorageDir();
    return loadImportedSongs(path);
  }

  /// Writes the full imported songs list (pretty-printed with tab indentation).
  static bool writeImportedSongs(List<Map<String, dynamic>> songs,
      [String? path]) {
    if (path == null && _useWebKv) {
      return WebBridge.kvSet(webImportedSongsKey, jsonEncode(songs));
    }
    final p = path ?? importedPath;
    if (p == null) return false;
    return writeFileStringSync(
      p,
      const JsonEncoder.withIndent('\t').convert(songs),
      createParent: true,
    );
  }

  /// Builds the Songbook song map for scanned notes (without saving).
  static Map<String, dynamic> buildImportedSong(
    String title,
    List notes, {
    int bpm = 96,
    String clef = 'treble',
  }) {
    var cleanTitle = title.trim();
    if (cleanTitle.isEmpty) cleanTitle = 'My Sheet Music Song';
    final unix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sid = 'imported_${unix}_${_rng.nextInt(9999)}';
    final cleanNotes = <Map<String, dynamic>>[];
    for (final raw in notes) {
      final n = raw is Map ? raw : const {};
      final midi = _toInt(n['midi'], 60);
      cleanNotes.add({
        'midi': midi,
        'beats': _toDouble(n['beats'], 1.0),
        'chord': n.containsKey('chord')
            ? '${n['chord']}'
            : guessChordForMidi(midi),
      });
    }
    return {
      'id': sid,
      'title': cleanTitle,
      'culture': 'My Sheet Photo',
      'region': 'imported',
      'level': 2,
      'bpm': bpm.clamp(56, 140),
      'beats_per_bar': 4,
      'groove': 'pop_four',
      'scale_tag': 'Scanned Sheet Music (${_capitalize(clef)} Clef)',
      'recommended_inst': MusicTheory.instrumentPiano,
      'story':
          'Imported from your own sheet music photo via Mulingo OMR Scanner!',
      'notes': cleanNotes,
    };
  }

  /// Builds a song record, inserts it at index 0, and persists synchronously.
  static Map<String, dynamic> saveImportedSong(
    String title,
    List notes, {
    int bpm = 96,
    String clef = 'treble',
    String? path,
  }) {
    final song = buildImportedSong(title, notes, bpm: bpm, clef: clef);
    final all = loadImportedSongs(path);
    all.insert(0, song);
    writeImportedSongs(all, path);
    return song;
  }

  static bool deleteImportedSong(String songId, [String? path]) {
    final all = loadImportedSongs(path);
    final kept = <Map<String, dynamic>>[];
    var removed = false;
    for (final s in all) {
      if ('${s['id'] ?? ''}' == songId) {
        removed = true;
      } else {
        kept.add(s);
      }
    }
    if (removed) writeImportedSongs(kept, path);
    return removed;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static String _capitalize(String s) {
    // Converts snake_case / space-separated words to Title Case.
    final parts = s
        .replaceAll('_', ' ')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1).toLowerCase());
    return parts.join(' ');
  }

  static int _toInt(dynamic v, int def) {
    if (v == null) return def;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is bool) return v ? 1 : 0;
    if (v is String) return int.tryParse(v.trim()) ?? double.tryParse(v.trim())?.toInt() ?? 0;
    return def;
  }

  static double _toDouble(dynamic v, double def) {
    if (v == null) return def;
    if (v is num) return v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    if (v is String) return double.tryParse(v.trim()) ?? 0.0;
    return def;
  }
}
