import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../core/music_theory.dart';
import 'local_secrets.dart';

/// Optional Gemini Multimodal Sheet Music Photo OMR Client for Mulingo — 1:1
/// port of Godot `GeminiOmrClient`.
///
/// Reads optional GEMINI_API_KEY & GEMINI_MODEL (defaulting to gemini-3.8-flash)
/// from [LocalSecrets] (.env), sends a downscaled PNG photo to Google's
/// Generative Language API, and parses the structured JSON score into
/// Songbook-ready notes!
///
/// Offline-first rule:
///   - Never required; if GEMINI_API_KEY is absent, [isAvailable] returns false
///     and Mulingo's built-in offline SheetMusicScanner continues working cleanly.
///   - NEVER logs, prints, or returns the raw API key in any message.
class GeminiOmrClient {
  GeminiOmrClient._();

  static const String apiBase =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const int minMidi = 36;
  static const int maxMidi = 86;
  static const int maxUploadEdge = 1400;
  static const double requestTimeoutSec = 45.0;
  static const int defaultBpm = 96;
  static const String defaultTitle = 'AI Scanned Melody';

  static const List<double> validDurations = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
  static const List<String> validTimeSignatures = ['4/4', '3/4', '2/4', '6/8'];

  static const String missingKeyTip =
      'Add GEMINI_API_KEY in .env (run make initenv) to unlock AI Sheet Scan — Offline Scanner is always ready!';

  static const Map<String, String> keySignatureAliases = {
    'C': 'C',
    'C MAJOR': 'C',
    'CMAJ': 'C',
    'G': 'G',
    'G MAJOR': 'G',
    'GMAJ': 'G',
    'D': 'D',
    'D MAJOR': 'D',
    'DMAJ': 'D',
    'A': 'A',
    'A MAJOR': 'A',
    'AMAJ': 'A',
    'E': 'E',
    'E MAJOR': 'E',
    'EMAJ': 'E',
    'B': 'B',
    'B MAJOR': 'B',
    'BMAJ': 'B',
    'F': 'F',
    'F MAJOR': 'F',
    'FMAJ': 'F',
    'BB': 'Bb',
    'BB MAJOR': 'Bb',
    'BBMAJ': 'Bb',
    'EB': 'Eb',
    'EB MAJOR': 'Eb',
    'EBMAJ': 'Eb',
    'AB': 'Ab',
    'AB MAJOR': 'Ab',
    'ABMAJ': 'Ab',
    'DB': 'Db',
    'DB MAJOR': 'Db',
    'DBMAJ': 'Db',
    'AM': 'Am',
    'A MINOR': 'Am',
    'AMIN': 'Am',
    'EM': 'Em',
    'E MINOR': 'Em',
    'EMIN': 'Em',
    'BM': 'Bm',
    'B MINOR': 'Bm',
    'BMIN': 'Bm',
    'F#M': 'F#m',
    'F# MINOR': 'F#m',
    'C#M': 'C#m',
    'C# MINOR': 'C#m',
    'DM': 'Dm',
    'D MINOR': 'Dm',
    'DMIN': 'Dm',
    'GM': 'Gm',
    'G MINOR': 'Gm',
    'GMIN': 'Gm',
    'CM': 'Cm',
    'C MINOR': 'Cm',
    'CMIN': 'Cm',
    'FM': 'Fm',
    'F MINOR': 'Fm',
    'FMIN': 'Fm',
  };

  static bool isAvailable() => LocalSecrets.hasGeminiApiKey();

  static String buildEndpointUrl(String model, String apiKey) {
    final resolvedModel = LocalSecrets.normalizeGeminiModel(model);
    final cleanKey = apiKey.trim();
    return '$apiBase/${_uriEncode(resolvedModel)}:generateContent?key=${_uriEncode(cleanKey)}';
  }

  static Map<String, dynamic> buildRequestPayload(Uint8List imageBytes,
      [String mimeType = 'image/png']) {
    var cleanMime = mimeType.trim();
    if (cleanMime.isEmpty) cleanMime = 'image/png';
    final encoded = base64Encode(imageBytes);
    return {
      'contents': [
        {
          'parts': [
            {
              'text': buildOmrPrompt(),
            },
            {
              'inline_data': {
                'mime_type': cleanMime,
                'data': encoded,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.1,
        'responseMimeType': 'application/json',
      },
    };
  }

  /// The exact OMR prompt sent to Gemini (identical to the GDScript text).
  static String buildOmrPrompt() {
    return 'You are an expert Optical Music Recognition (OMR) music engraver. '
        'Transcribe the printed sheet music in this image strictly into JSON matching this exact schema (no markdown, no explanation, JSON only):\n'
        '{"title": String, "key_signature": String, "time_signature": String, "bpm": int, '
        '"notes": [{"midi": int, "beats": float, "is_rest": bool, "chord": String}], '
        '"lh_notes": [{"midi": int, "midis": [int], "beats": float, "is_rest": bool}]}\n'
        'Rules:\n'
        '- Read measures left-to-right, top system to bottom system.\n'
        '- Use standard MIDI note numbers (Middle C = C4 = 60, range 36..86), applying the key signature and any printed accidentals.\n'
        '- For rests, set "is_rest": true and "midi": -1.\n'
        '- Express "beats" in quarter-note beats using clean values from [0.5, 1.0, 1.5, 2.0, 3.0, 4.0].\n'
        '- Set "key_signature" to a standard symbol such as C, G, D, A, E, F, Bb, Eb, Am, Em, Dm, or Gm.\n'
        '- Set "time_signature" to one of "4/4", "3/4", "2/4", or "6/8".\n'
        '- Include chord symbols (e.g. "C", "G", "Am", "F") in "chord" when printed or clearly implied, else "".\n'
        '- If there is a bass/left-hand piano staff, transcribe it into "lh_notes" (using "midis" for chords); otherwise return "lh_notes": [].';
  }

  static int timeSignatureToBeatsPerBar(String timeSig) {
    switch (_normalizeTimeSignature(timeSig)) {
      case '3/4':
        return 3;
      case '2/4':
        return 2;
      case '6/8':
        return 3;
      default:
        return 4;
    }
  }

  /// Returns an RGBA8 copy whose long edge is <= [maxLongEdge] (min 128).
  static img.Image? downscaleForUpload(img.Image? srcImg,
      [int maxLongEdge = maxUploadEdge]) {
    if (srcImg == null || srcImg.width <= 0 || srcImg.height <= 0) {
      return null;
    }
    var image = srcImg
        .clone(noAnimation: true)
        .convert(format: img.Format.uint8, numChannels: 4, alpha: 255);
    final limit = maxLongEdge < 128 ? 128 : maxLongEdge;
    final w = image.width;
    final h = image.height;
    final longEdge = w > h ? w : h;
    if (longEdge > limit) {
      final scale = limit / longEdge;
      final newW = (w * scale).round().clamp(1, 1 << 30);
      final newH = (h * scale).round().clamp(1, 1 << 30);
      image = img.copyResize(image,
          width: newW, height: newH, interpolation: img.Interpolation.cubic);
    }
    return image;
  }

  /// Parses a raw Gemini HTTP body (envelope or bare score JSON) into
  /// `{ok, message, notes, lh_notes, title, key_signature, time_signature, bpm}`.
  static Map<String, dynamic> parseGeminiResponse(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return _makeError('Gemini returned an empty response.');

    final outerParsed = _parseJsonQuiet(_stripCodeFences(trimmed));
    Map<String, dynamic> scoreDict;

    if (outerParsed is Map) {
      final outer = Map<String, dynamic>.from(outerParsed);
      if (outer['error'] is Map) {
        final errMsg =
            '${(outer['error'] as Map)['message'] ?? 'Unknown Gemini API error.'}'
                .trim();
        return _makeError('Gemini API error: $errMsg');
      }

      if (outer.containsKey('candidates')) {
        final extracted = _extractScoreFromEnvelope(outer);
        if (extracted['ok'] != true) {
          return _makeError(
              '${extracted['message'] ?? 'Could not read Gemini candidates.'}');
        }
        scoreDict = extracted['score'] as Map<String, dynamic>;
      } else {
        scoreDict = outer;
      }
    } else {
      // Fallback: strip prose around a raw JSON object (with or without code fences)
      final extractedJson = _extractJsonObjectText(trimmed);
      if (extractedJson.isEmpty) {
        return _makeError('Could not parse JSON from Gemini response.');
      }
      final retryParsed = _parseJsonQuiet(extractedJson);
      if (retryParsed is! Map) {
        return _makeError(
            'Gemini response did not contain a valid JSON score object.');
      }
      final retryDict = Map<String, dynamic>.from(retryParsed);
      if (retryDict.containsKey('candidates')) {
        final extracted2 = _extractScoreFromEnvelope(retryDict);
        if (extracted2['ok'] != true) {
          return _makeError(
              '${extracted2['message'] ?? 'Could not read Gemini candidates.'}');
        }
        scoreDict = extracted2['score'] as Map<String, dynamic>;
      } else {
        scoreDict = retryDict;
      }
    }

    return _normalizeScoreDict(scoreDict);
  }

  /// Port of `scan_image_async`: downscales [image], PNG-encodes it, POSTs to
  /// Gemini and returns the normalized score result. Pass [client] in tests;
  /// [apiKeyOverride]/[modelOverride] bypass LocalSecrets (tests only).
  static Future<Map<String, dynamic>> scanImageAsync(
    img.Image? image, {
    http.Client? client,
    String? apiKeyOverride,
    String? modelOverride,
  }) async {
    final apiKey = (apiKeyOverride ?? LocalSecrets.getGeminiApiKey()).trim();
    if (apiKey.isEmpty) return _makeError(missingKeyTip);
    if (image == null || image.width <= 0 || image.height <= 0) {
      return _makeError(
          'Choose a sheet music photo first before scanning with Gemini AI.');
    }

    final scaled = downscaleForUpload(image, maxUploadEdge);
    if (scaled == null) {
      return _makeError('Could not prepare sheet image for upload.');
    }

    Uint8List pngBytes;
    try {
      pngBytes = img.encodePng(scaled);
    } catch (_) {
      pngBytes = Uint8List(0);
    }
    if (pngBytes.isEmpty) {
      return _makeError('Could not encode sheet image as PNG.');
    }

    final model = modelOverride ?? LocalSecrets.getGeminiModel();
    final url = buildEndpointUrl(model, apiKey);
    final payload = buildRequestPayload(pngBytes, 'image/png');

    final ownsClient = client == null;
    final c = client ?? http.Client();
    http.Response resp;
    try {
      resp = await c
          .post(
            Uri.parse(url),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(Duration(milliseconds: (requestTimeoutSec * 1000).round()));
    } on TimeoutException {
      return _makeError(
          'Gemini AI scan timed out — check your connection or use Offline Scanner.');
    } on SocketException {
      // Godot HTTPRequest.RESULT_CANT_CONNECT = 2 (never echo exception text: it may embed the URL/key)
      return _makeError(
          'Could not reach Gemini AI (network code 2). Offline Scanner is always ready!');
    } catch (_) {
      // Godot HTTPRequest.RESULT_CONNECTION_ERROR = 4
      return _makeError(
          'Could not reach Gemini AI (network code 4). Offline Scanner is always ready!');
    } finally {
      if (ownsClient) c.close();
    }

    final httpStatus = resp.statusCode;
    final rawBody = utf8.decode(resp.bodyBytes, allowMalformed: true);

    if (httpStatus != 200) {
      final apiDetail = _extractApiErrorDetail(rawBody, apiKey);
      if (httpStatus == 401 || httpStatus == 403) {
        return _makeError(
            'Gemini API key was rejected (HTTP $httpStatus). Check GEMINI_API_KEY in .env.');
      }
      if (httpStatus == 404) {
        return _makeError(
            "Gemini model '${_sanitizeMessage(model, apiKey)}' was not found (HTTP 404). Check GEMINI_MODEL in .env.");
      }
      if (httpStatus == 429) {
        return _makeError(
            'Gemini rate limit reached (HTTP 429) — please wait a moment or use Offline Scanner.');
      }
      if (apiDetail.isNotEmpty) {
        return _makeError('Gemini scan failed (HTTP $httpStatus): $apiDetail');
      }
      return _makeError(
          'Gemini scan failed (HTTP $httpStatus) — try again or use Offline Scanner.');
    }

    final parsed = parseGeminiResponse(rawBody);
    parsed['message'] = _sanitizeMessage('${parsed['message'] ?? ''}', apiKey);
    return parsed;
  }

  /// Convenience (port of the Godot import dialog's AI-save payload): turns a
  /// scan result into a timed Songbook song map ready for
  /// `SheetFileImporter.saveToSongbook`. Optional overrides mirror the dialog's
  /// editable title / BPM / key fields.
  static Map<String, dynamic> buildSongFromResult(
    Map<String, dynamic> res, {
    String? title,
    int? bpm,
    String? keySig,
  }) {
    final timeSig = '${res['time_signature'] ?? '4/4'}';
    final key = keySig ?? '${res['key_signature'] ?? 'C'}';
    final bpmVal = bpm ?? ((res['bpm'] as num?)?.toInt() ?? defaultBpm);
    final bpb = timeSignatureToBeatsPerBar(timeSig);

    final rhTimed = <Map<String, dynamic>>[];
    var rhBeat = 0.0;
    for (final raw in (res['notes'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final isRest = _truthy(raw['is_rest']) ||
          (raw['midi'] is num ? (raw['midi'] as num).toInt() : -1) < 0;
      final dur = _toDouble(raw['beats'] ?? 1.0).clamp(0.25, double.infinity);
      final entry = <String, dynamic>{
        'beat': rhBeat,
        'midi': isRest ? -1 : (raw['midi'] as num).toInt(),
        'beats': dur,
        'is_rest': isRest,
        'chord': '${raw['chord'] ?? ''}',
      };
      if (!isRest && raw.containsKey('midis')) entry['midis'] = raw['midis'];
      rhTimed.add(entry);
      rhBeat += dur;
    }

    final lhTimed = <Map<String, dynamic>>[];
    var lhBeat = 0.0;
    for (final raw in (res['lh_notes'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final isRestLh = _truthy(raw['is_rest']) ||
          (raw['midi'] is num ? (raw['midi'] as num).toInt() : -1) < 0;
      final ldur = _toDouble(raw['beats'] ?? 1.0).clamp(0.25, double.infinity);
      lhTimed.add({
        'beat': lhBeat,
        'midi': isRestLh ? -1 : (raw['midi'] as num).toInt(),
        'midis': raw['midis'] ?? <int>[],
        'beats': ldur,
        'is_rest': isRestLh,
      });
      lhBeat += ldur;
    }

    return {
      'title': (title ?? '${res['title'] ?? defaultTitle}').trim(),
      'culture': 'AI Sheet Scan (Gemini)',
      'region': 'imported',
      'level': 2,
      'bpm': bpmVal,
      'beats_per_bar': bpb,
      'key_signature': key,
      'time_signature': timeSig,
      'groove': bpb == 3 ? 'ballad_pulse' : 'pop_four',
      'recommended_inst': MusicTheory.instrumentPiano,
      'scale_tag': 'Gemini AI Scan ($key, $timeSig)',
      'story': 'Transcribed from your sheet music photo with Gemini AI!',
      'notes': rhTimed,
      'lh_notes': lhTimed,
      'source_format': 'gemini_omr',
    };
  }

  // ===========================================================================
  // INTERNAL PARSING & NORMALIZATION HELPERS
  // ===========================================================================

  static Map<String, dynamic> _makeError(String msg) => {
        'ok': false,
        'message': msg,
        'notes': <Map<String, dynamic>>[],
        'lh_notes': <Map<String, dynamic>>[],
        'title': defaultTitle,
        'key_signature': 'C',
        'time_signature': '4/4',
        'bpm': defaultBpm,
      };

  static String _sanitizeMessage(String msg, String apiKey) {
    var out = msg;
    final cleanKey = apiKey.trim();
    if (cleanKey.isNotEmpty) {
      out = out.replaceAll(cleanKey, '[REDACTED]');
      out = out.replaceAll(_uriEncode(cleanKey), '[REDACTED]');
    }
    return out;
  }

  static dynamic _parseJsonQuiet(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return null;
    try {
      return jsonDecode(clean);
    } catch (_) {
      return null;
    }
  }

  static String _extractApiErrorDetail(String rawBody, String apiKey) {
    final parsed = _parseJsonQuiet(rawBody);
    if (parsed is Map) {
      final errVar = parsed['error'];
      if (errVar is Map) {
        final detail = '${errVar['message'] ?? ''}'.trim();
        return _sanitizeMessage(detail, apiKey);
      }
    }
    return '';
  }

  static Map<String, dynamic> _extractScoreFromEnvelope(
      Map<String, dynamic> envelope) {
    final candsVar = envelope['candidates'];
    if (candsVar is! List || candsVar.isEmpty) {
      return {
        'ok': false,
        'message': 'Gemini returned no transcription candidates.'
      };
    }

    final firstCandVar = candsVar[0];
    if (firstCandVar is! Map) {
      return {'ok': false, 'message': 'Gemini candidate payload was malformed.'};
    }
    final firstCand = firstCandVar;

    final contentVar = firstCand.containsKey('content')
        ? firstCand['content']
        : <String, dynamic>{};
    if (contentVar is! Map) {
      final reason = '${firstCand['finishReason'] ?? ''}'.trim();
      return {
        'ok': false,
        'message':
            'Gemini did not return score content (${reason.isNotEmpty ? reason : 'empty'}).'
      };
    }

    final partsVar = contentVar['parts'];
    if (partsVar is! List || partsVar.isEmpty) {
      return {'ok': false, 'message': 'Gemini candidate contained no text parts.'};
    }

    final textChunks = <String>[];
    for (final rawPart in partsVar) {
      if (rawPart is! Map) continue;
      if (rawPart['thought'] == true) continue;
      final t = '${rawPart['text'] ?? ''}'.trim();
      if (t.isNotEmpty) textChunks.add(t);
    }

    if (textChunks.isEmpty) {
      return {'ok': false, 'message': 'Gemini response had no readable JSON text.'};
    }

    // Try each chunk individually (newest/last non-thought chunk first if multiple), then joined
    for (var i = textChunks.length - 1; i >= 0; i--) {
      final parsedChunk = _parseJsonObjectLenient(textChunks[i]);
      if (parsedChunk != null) return {'ok': true, 'score': parsedChunk};
    }

    final combined = textChunks.join('\n');
    final parsedCombined = _parseJsonObjectLenient(combined);
    if (parsedCombined != null) return {'ok': true, 'score': parsedCombined};

    return {
      'ok': false,
      'message': 'Could not parse JSON score inside Gemini response.'
    };
  }

  static Map<String, dynamic>? _parseJsonObjectLenient(String rawText) {
    final cleaned = _stripCodeFences(rawText);
    final direct = _parseJsonQuiet(cleaned);
    if (direct is Map) return Map<String, dynamic>.from(direct);
    final sliced = _extractJsonObjectText(cleaned);
    if (sliced.isNotEmpty) {
      final fallback = _parseJsonQuiet(sliced);
      if (fallback is Map) return Map<String, dynamic>.from(fallback);
    }
    return null;
  }

  static String _stripCodeFences(String text) {
    var s = text.trim();
    if (s.startsWith('```')) {
      final firstNl = s.indexOf('\n');
      if (firstNl >= 0) {
        s = s.substring(firstNl + 1);
      } else {
        for (final pre in const ['```json', '```JSON', '```']) {
          if (s.startsWith(pre)) s = s.substring(pre.length);
        }
      }
      s = s.trim();
      if (s.endsWith('```')) s = s.substring(0, s.length - 3).trim();
    }
    return s;
  }

  static String _extractJsonObjectText(String text) {
    final s = _stripCodeFences(text);
    final startIdx = s.indexOf('{');
    final endIdx = s.lastIndexOf('}');
    if (startIdx >= 0 && endIdx > startIdx) {
      return s.substring(startIdx, endIdx + 1);
    }
    return '';
  }

  static Map<String, dynamic> _normalizeScoreDict(Map<String, dynamic> score) {
    var title = '${score['title'] ?? ''}'.trim();
    if (title.isEmpty) title = defaultTitle;

    final keySig = _normalizeKeySignature('${score['key_signature'] ?? 'C'}');
    final timeSig =
        _normalizeTimeSignature('${score['time_signature'] ?? '4/4'}');
    final bpm = _normalizeBpm(
        score.containsKey('bpm') ? score['bpm'] : defaultBpm);

    final rawNotesVar = score['notes'];
    final notes = <Map<String, dynamic>>[];
    var pitchedRh = 0;
    if (rawNotesVar is List) {
      for (final rawItem in rawNotesVar) {
        if (rawItem is! Map) continue;
        final normNote = _normalizeRhNote(Map<String, dynamic>.from(rawItem));
        notes.add(normNote);
        if (normNote['is_rest'] != true && (normNote['midi'] as int) >= 0) {
          pitchedRh++;
        }
      }
    }

    final rawLhVar = score['lh_notes'];
    final lhNotes = <Map<String, dynamic>>[];
    var pitchedLh = 0;
    if (rawLhVar is List) {
      for (final rawLh in rawLhVar) {
        if (rawLh is! Map) continue;
        final normLh = _normalizeLhNote(Map<String, dynamic>.from(rawLh));
        lhNotes.add(normLh);
        if (normLh['is_rest'] != true && (normLh['midi'] as int) >= 0) {
          pitchedLh++;
        }
      }
    }

    if (pitchedRh <= 0) {
      return {
        'ok': false,
        'message':
            'Gemini did not detect any playable melody notes in this sheet image.',
        'notes': notes,
        'lh_notes': lhNotes,
        'title': title,
        'key_signature': keySig,
        'time_signature': timeSig,
        'bpm': bpm,
      };
    }

    final lhSuffix = pitchedLh > 0 ? ' + $pitchedLh LH' : '';
    final msg =
        'Detected $pitchedRh notes$lhSuffix in $keySig ($timeSig, $bpm BPM)';
    return {
      'ok': true,
      'message': msg,
      'notes': notes,
      'lh_notes': lhNotes,
      'title': title,
      'key_signature': keySig,
      'time_signature': timeSig,
      'bpm': bpm,
    };
  }

  static bool _hasUsableMidi(Map<String, dynamic> item) =>
      item.containsKey('midi') && item['midi'] != null && item['midi'] is! bool;

  static Map<String, dynamic> _normalizeRhNote(Map<String, dynamic> item) {
    final beats = _snapDuration(item.containsKey('beats')
        ? item['beats']
        : (item.containsKey('dur') ? item['dur'] : 1.0));
    final chordStr = '${item['chord'] ?? ''}'.trim();
    final explicitRest = _truthy(item['is_rest']);

    final extractedMidis = _extractClampedMidis(item['midis']);
    final rawMidi = _hasUsableMidi(item) ? _toDouble(item['midi']).round() : -1;

    final isRest = explicitRest || (rawMidi < 0 && extractedMidis.isEmpty);
    if (isRest) {
      return {
        'midi': -1,
        'beats': beats,
        'is_rest': true,
        'chord': chordStr,
      };
    }

    final finalMidi = rawMidi >= 0
        ? rawMidi.clamp(minMidi, maxMidi)
        : extractedMidis.last;
    final out = <String, dynamic>{
      'midi': finalMidi,
      'beats': beats,
      'is_rest': false,
      'chord': chordStr,
    };
    if (extractedMidis.length > 1) out['midis'] = extractedMidis;
    return out;
  }

  static Map<String, dynamic> _normalizeLhNote(Map<String, dynamic> item) {
    final beats = _snapDuration(item.containsKey('beats')
        ? item['beats']
        : (item.containsKey('dur') ? item['dur'] : 1.0));
    final explicitRest = _truthy(item['is_rest']);

    final midis = _extractClampedMidis(item['midis']);
    final rawMidi = _hasUsableMidi(item) ? _toDouble(item['midi']).round() : -1;

    if (explicitRest || (midis.isEmpty && rawMidi < 0)) {
      return {
        'midi': -1,
        'midis': <int>[],
        'beats': beats,
        'is_rest': true,
      };
    }

    if (midis.isEmpty) midis.add(rawMidi.clamp(minMidi, maxMidi));
    final primaryMidi = midis[0];
    return {
      'midi': primaryMidi,
      'midis': midis,
      'beats': beats,
      'is_rest': false,
    };
  }

  static List<int> _extractClampedMidis(dynamic rawList) {
    final out = <int>[];
    if (rawList is! List) return out;
    for (final rawM in rawList) {
      if (rawM == null || rawM is bool) continue;
      final mVal = _toDouble(rawM).round();
      if (mVal < 0) continue;
      final clamped = mVal.clamp(minMidi, maxMidi);
      if (!out.contains(clamped)) out.add(clamped);
    }
    out.sort();
    return out;
  }

  static double _snapDuration(dynamic rawVal) {
    if (rawVal == null || rawVal is bool) return 1.0;
    final d = _toDouble(rawVal);
    if (d.isNaN || d.isInfinite || d <= 0.0) return 1.0;
    var best = 1.0;
    var bestErr = 9999.0;
    for (final q in validDurations) {
      final err = (d - q).abs();
      if (err < bestErr) {
        bestErr = err;
        best = q;
      }
    }
    return best;
  }

  static String _normalizeKeySignature(String rawKey) {
    final clean = rawKey.trim().replaceAll('♯', '#').replaceAll('♭', 'b');
    if (clean.isEmpty) return 'C';
    if (MusicTheory.keySignatures.containsKey(clean)) return clean;
    final upper = clean.toUpperCase();
    final mapped = keySignatureAliases[upper];
    if (mapped != null && MusicTheory.keySignatures.containsKey(mapped)) {
      return mapped;
    }
    // Try first token (e.g. "G Major (1#)" -> "G")
    final parts = clean.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isNotEmpty) {
      final head = parts[0].trim();
      if (MusicTheory.keySignatures.containsKey(head)) return head;
      final headMapped = keySignatureAliases[head.toUpperCase()];
      if (headMapped != null) return headMapped;
    }
    return 'C';
  }

  static String _normalizeTimeSignature(String rawTs) {
    final clean = rawTs.trim().replaceAll(' ', '');
    if (validTimeSignatures.contains(clean)) return clean;
    return '4/4';
  }

  static int _normalizeBpm(dynamic rawBpm) {
    if (rawBpm == null || rawBpm is bool) return defaultBpm;
    final val = _toDouble(rawBpm).round();
    if (val <= 0) return defaultBpm;
    return val.clamp(40, 220);
  }

  static bool _truthy(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) return v.toLowerCase() == 'true';
    return false;
  }

  static final RegExp _floatPrefix =
      RegExp(r'^\s*[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?');

  /// GDScript `float(x)` semantics (strings parse their numeric prefix, else 0).
  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      final m = _floatPrefix.firstMatch(v);
      if (m == null) return 0.0;
      return double.tryParse(m.group(0)!.trim()) ?? 0.0;
    }
    return 0.0;
  }

  /// Godot `String.uri_encode()`: percent-encodes every byte except RFC 3986
  /// unreserved characters (A-Z a-z 0-9 - _ . ~).
  static String _uriEncode(String s) {
    final sb = StringBuffer();
    for (final b in utf8.encode(s)) {
      final isUnreserved = (b >= 0x41 && b <= 0x5A) ||
          (b >= 0x61 && b <= 0x7A) ||
          (b >= 0x30 && b <= 0x39) ||
          b == 0x2D ||
          b == 0x5F ||
          b == 0x2E ||
          b == 0x7E;
      if (isUnreserved) {
        sb.writeCharCode(b);
      } else {
        sb.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return sb.toString();
  }
}
