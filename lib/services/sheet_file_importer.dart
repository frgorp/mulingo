import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/music_theory.dart';
import 'sheet_music_scanner.dart';

/// Pure-Dart 100% offline sheet-music file importer for Mulingo — 1:1 port of
/// Godot `SheetFileImporter`.
///
/// Supports:
///   - MusicXML (.musicxml, .xml) via a tiny hand-rolled pull XML tokenizer
///     (mirrors Godot's XMLParser node stream: ELEMENT / TEXT / ELEMENT_END)
///   - Compressed MusicXML (.mxl) via package:archive ZipDecoder + META-INF/container.xml
///   - Standard MIDI Files (.mid, .midi) Format 0 & Format 1 via a binary SMF parser
///
/// Converts imported scores into Songbook-compatible songs (RH melody `notes` +
/// LH bass `lh_notes`, key signature, time signature, BPM, rests, ties, chord
/// symbols) and saves to `<storage>/imported_songs.json`!
///
/// Every parse method returns `{ok: bool, error: String, song: Map}`.
class SheetFileImporter {
  SheetFileImporter._();

  static const int maxEventsPerHand = 2000;

  static const Map<String, int> stepToSemitone = {
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };

  static const List<double> quantizeDurations = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];

  static final math.Random _rng = math.Random();

  static Map<String, dynamic> _fail(String msg) =>
      {'ok': false, 'error': msg, 'song': <String, dynamic>{}};

  // ===========================================================================
  // PUBLIC UNIFIED API
  // ===========================================================================

  /// Port of `import_file`: reads a file from disk and dispatches by extension.
  static Map<String, dynamic> importFile(String filePath) {
    final cleanPath = filePath.trim();
    if (cleanPath.isEmpty) return _fail('No file path provided.');
    final f = File(cleanPath);
    if (!f.existsSync()) return _fail('File not found: $cleanPath');
    Uint8List bytes;
    try {
      bytes = f.readAsBytesSync();
    } catch (_) {
      final ext = _extension(cleanPath);
      if (ext == 'mid' || ext == 'midi') {
        return _fail('Could not open MIDI file.');
      }
      if (ext == 'mxl') return _fail('Could not open compressed .mxl archive.');
      return _fail('Could not open MusicXML file.');
    }
    return importBytes(bytes, cleanPath);
  }

  /// Imports raw file bytes; [fileName] (or full path) selects the format by
  /// extension and supplies the fallback title.
  static Map<String, dynamic> importBytes(Uint8List bytes, String fileName) {
    final ext = _extension(fileName);
    final baseName = _basename(fileName)
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim();
    final fallbackTitle =
        baseName.isNotEmpty ? baseName : 'Imported Sheet Music';

    switch (ext) {
      case 'musicxml':
      case 'xml':
        return parseMusicxmlString(
            utf8.decode(bytes, allowMalformed: true), fallbackTitle);
      case 'mxl':
        return parseMxlBytes(bytes, fallbackTitle);
      case 'mid':
      case 'midi':
        return parseMidiBytes(bytes, fallbackTitle);
      default:
        return _fail(
            "Unsupported sheet file '.$ext'. Use .musicxml, .xml, .mxl, .mid, or .midi.");
    }
  }

  /// Port of `parse_mxl_file` (reads the archive from disk).
  static Map<String, dynamic> parseMxlFile(String filePath,
      [String fallbackTitle = 'Imported MusicXML']) {
    Uint8List bytes;
    try {
      bytes = File(filePath).readAsBytesSync();
    } catch (_) {
      return _fail('Could not open compressed .mxl archive.');
    }
    return parseMxlBytes(bytes, fallbackTitle);
  }

  /// Parses an in-memory compressed `.mxl` (ZIP) archive.
  static Map<String, dynamic> parseMxlBytes(Uint8List bytes,
      [String fallbackTitle = 'Imported MusicXML']) {
    Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return _fail('Could not open compressed .mxl archive.');
    }

    ArchiveFile? findEntry(String name) {
      for (final f in zip.files) {
        if (f.isFile && f.name == name) return f;
      }
      return null;
    }

    var targetEntry = '';

    // Standard MXL spec: read META-INF/container.xml -> <rootfile full-path="..."/>
    final container = findEntry('META-INF/container.xml');
    if (container != null) {
      targetEntry = _extractMxlRootfile(container.content);
    }

    // Fallback: first non-META-INF .musicxml or .xml entry inside the archive
    if (targetEntry.isEmpty || findEntry(targetEntry) == null) {
      for (final f in zip.files) {
        if (!f.isFile) continue;
        final entry = f.name;
        final low = entry.toLowerCase();
        if (low.startsWith('meta-inf/') || low.startsWith('__macosx/')) {
          continue;
        }
        if (low.endsWith('.musicxml') || low.endsWith('.xml')) {
          targetEntry = entry;
          break;
        }
      }
    }

    if (targetEntry.isEmpty) {
      return _fail('No MusicXML score found inside .mxl archive.');
    }

    final entryFile = findEntry(targetEntry);
    final xmlBytes = entryFile?.content ?? Uint8List(0);
    if (xmlBytes.isEmpty) {
      return _fail('MusicXML entry inside .mxl archive was empty.');
    }

    final xmlText = utf8.decode(xmlBytes, allowMalformed: true);
    final res = parseMusicxmlString(xmlText, fallbackTitle);
    if (res['ok'] == true) {
      final song = res['song'] as Map<String, dynamic>;
      song['source_format'] = 'mxl';
      song['culture'] = 'Imported MusicXML';
    }
    return res;
  }

  static String _extractMxlRootfile(Uint8List containerBytes) {
    if (containerBytes.isEmpty) return '';
    final events =
        _tokenizeXml(utf8.decode(containerBytes, allowMalformed: true));
    for (final ev in events) {
      if (ev.type == _XmlEvent.element &&
          ev.name.toLowerCase() == 'rootfile') {
        if (ev.attrs.containsKey('full-path')) {
          final fp = ev.attrs['full-path']!.trim();
          if (fp.isNotEmpty) return fp;
        }
      }
    }
    return '';
  }

  // ===========================================================================
  // A. MUSICXML (.musicxml / .xml) PARSER
  // ===========================================================================

  static Map<String, dynamic> parseMusicxmlString(String xmlText,
      [String fallbackTitle = 'Imported MusicXML']) {
    final trimmed = xmlText.trim();
    if (trimmed.isEmpty) return _fail('MusicXML text is empty.');

    final events = _tokenizeXml(trimmed);

    var workTitle = '';
    var movementTitle = '';

    var keySig = 'C';
    var keyFound = false;
    var timeSig = '4/4';
    var timeFound = false;
    var beatsPerBar = 4;
    var bpm = 96;
    var tempoFound = false;

    // Part & measure timeline tracking
    var partIdx = -1;
    var divisions = 1;
    var measureStartBeat = 0.0;
    var measureMaxBeat = 0.0;
    var cursorBeats = 0.0;
    var lastNoteStartBeat = 0.0;

    // Collected raw events per part & staff
    final rawEvents = <Map<String, dynamic>>[];
    final harmonies = <Map<String, dynamic>>[];

    // Element parse state
    final tagStack = <String>[];
    var textBuf = '';

    var inKey = false;
    var keyFifths = 0;
    var keyMode = 'major';

    var inTime = false;
    var timeBeats = 4;
    var timeBeatType = 4;

    var inMetronome = false;
    var metroUnit = 'quarter';
    var metroDotted = false;
    var metroPerMin = 0.0;

    var inHarmony = false;
    var harmRootStep = '';
    var harmRootAlter = 0;
    var harmKind = 'major';
    var harmKindText = '';

    var inNote = false;
    var curNote = <String, dynamic>{};
    var inBackup = false;
    var inForward = false;
    var bfDuration = 0;

    var sawScoreElement = false;

    for (final ev in events) {
      if (ev.type == _XmlEvent.element) {
        final tag = ev.name.toLowerCase();
        final isEmpty = ev.isEmpty;
        textBuf = '';

        if (tag == 'score-partwise' ||
            tag == 'score-timewise' ||
            tag == 'part' ||
            tag == 'measure') {
          sawScoreElement = true;
        }

        if (tag == 'part') {
          partIdx++;
          divisions = 1;
          measureStartBeat = 0.0;
          measureMaxBeat = 0.0;
          cursorBeats = 0.0;
          lastNoteStartBeat = 0.0;
        } else if (tag == 'measure') {
          cursorBeats = measureStartBeat;
          measureMaxBeat = measureStartBeat;
          lastNoteStartBeat = measureStartBeat;
        } else if (tag == 'key') {
          inKey = true;
          keyFifths = 0;
          keyMode = 'major';
        } else if (tag == 'time') {
          inTime = true;
          timeBeats = 4;
          timeBeatType = 4;
        } else if (tag == 'sound') {
          if (!tempoFound && ev.attrs.containsKey('tempo')) {
            final tVal = _gdStrToFloat(ev.attrs['tempo']!);
            if (tVal >= 20.0 && tVal <= 320.0) {
              bpm = tVal.round().clamp(40, 220);
              tempoFound = true;
            }
          }
        } else if (tag == 'metronome') {
          inMetronome = true;
          metroUnit = 'quarter';
          metroDotted = false;
          metroPerMin = 0.0;
        } else if (tag == 'beat-unit-dot' && inMetronome) {
          metroDotted = true;
        } else if (tag == 'harmony') {
          inHarmony = true;
          harmRootStep = '';
          harmRootAlter = 0;
          harmKind = 'major';
          harmKindText = '';
        } else if (tag == 'kind' && inHarmony) {
          if (ev.attrs.containsKey('text')) {
            harmKindText = ev.attrs['text']!.trim();
          }
        } else if (tag == 'backup') {
          inBackup = true;
          bfDuration = 0;
        } else if (tag == 'forward') {
          inForward = true;
          bfDuration = 0;
        } else if (tag == 'note') {
          inNote = true;
          curNote = {
            'has_pitch': false,
            'step': 'C',
            'alter': 0,
            'octave': 4,
            'is_rest': false,
            'measure_rest': false,
            'is_unpitched': false,
            'is_chord': false,
            'is_grace': false,
            'duration': 0,
            'staff': 1,
            'voice': 1,
            'tie_start': false,
            'tie_stop': false,
          };
        } else if (inNote) {
          if (tag == 'chord') {
            curNote['is_chord'] = true;
          } else if (tag == 'rest') {
            curNote['is_rest'] = true;
            if (ev.attrs.containsKey('measure') &&
                ev.attrs['measure']!.toLowerCase() == 'yes') {
              curNote['measure_rest'] = true;
            }
          } else if (tag == 'unpitched') {
            curNote['is_unpitched'] = true;
          } else if (tag == 'grace') {
            curNote['is_grace'] = true;
          } else if (tag == 'pitch') {
            curNote['has_pitch'] = true;
          } else if (tag == 'tie' || tag == 'tied') {
            if (ev.attrs.containsKey('type')) {
              final tType = ev.attrs['type']!.toLowerCase();
              if (tType == 'start') {
                curNote['tie_start'] = true;
              } else if (tType == 'stop') {
                curNote['tie_stop'] = true;
              }
            }
          }
        }

        if (!isEmpty) {
          tagStack.add(tag);
        } else {
          // Self-closing container elements still need cleanup if encountered
          if (tag == 'note') {
            inNote = false;
          } else if (tag == 'key') {
            inKey = false;
          } else if (tag == 'time') {
            inTime = false;
          } else if (tag == 'harmony') {
            inHarmony = false;
          } else if (tag == 'backup') {
            inBackup = false;
          } else if (tag == 'forward') {
            inForward = false;
          } else if (tag == 'metronome') {
            inMetronome = false;
          }
        }
      } else if (ev.type == _XmlEvent.text) {
        textBuf += ev.data;
      } else if (ev.type == _XmlEvent.elementEnd) {
        final endTag = ev.name.toLowerCase();
        final txt = textBuf.trim();

        if (endTag == 'work-title' && txt.isNotEmpty) {
          workTitle = txt;
        } else if (endTag == 'movement-title' && txt.isNotEmpty) {
          movementTitle = txt;
        } else if (endTag == 'divisions' && txt.isNotEmpty) {
          divisions = math.max(1, _gdStrToInt(txt));
        } else if (inKey) {
          if (endTag == 'fifths' && txt.isNotEmpty) {
            keyFifths = _gdStrToInt(txt);
          } else if (endTag == 'mode' && txt.isNotEmpty) {
            keyMode = txt.toLowerCase();
          } else if (endTag == 'key') {
            inKey = false;
            if (!keyFound) {
              keySig = _fifthsToKeySignature(keyFifths, keyMode == 'minor');
              keyFound = true;
            }
          }
        } else if (inTime) {
          if (endTag == 'beats' && txt.isNotEmpty) {
            timeBeats = math.max(1, _gdStrToInt(txt));
          } else if (endTag == 'beat-type' && txt.isNotEmpty) {
            timeBeatType = math.max(1, _gdStrToInt(txt));
          } else if (endTag == 'time') {
            inTime = false;
            if (!timeFound) {
              timeSig = '$timeBeats/$timeBeatType';
              beatsPerBar = _computeBeatsPerBar(timeBeats, timeBeatType);
              timeFound = true;
            }
          }
        } else if (inMetronome) {
          if (endTag == 'beat-unit' && txt.isNotEmpty) {
            metroUnit = txt.toLowerCase();
          } else if (endTag == 'per-minute' && txt.isNotEmpty) {
            metroPerMin = _gdStrToFloat(txt);
          } else if (endTag == 'metronome') {
            inMetronome = false;
            if (!tempoFound && metroPerMin >= 20.0) {
              var mult = 1.0;
              if (metroUnit == 'half') {
                mult = 2.0;
              } else if (metroUnit == 'eighth') {
                mult = 0.5;
              } else if (metroUnit == 'whole') {
                mult = 4.0;
              }
              if (metroDotted) mult *= 1.5;
              bpm = (metroPerMin * mult).round().clamp(40, 220);
              tempoFound = true;
            }
          }
        } else if (inHarmony) {
          if (endTag == 'root-step' && txt.isNotEmpty) {
            harmRootStep = txt.toUpperCase();
          } else if (endTag == 'root-alter' && txt.isNotEmpty) {
            harmRootAlter = _gdStrToFloat(txt).round();
          } else if (endTag == 'kind' && txt.isNotEmpty) {
            harmKind = txt.toLowerCase();
          } else if (endTag == 'harmony') {
            inHarmony = false;
            final sym = _buildChordSymbol(
                harmRootStep, harmRootAlter, harmKind, harmKindText);
            if (sym.isNotEmpty) {
              harmonies.add({'beat': cursorBeats, 'chord': sym});
            }
          }
        } else if (inBackup) {
          if (endTag == 'duration' && txt.isNotEmpty) {
            bfDuration = math.max(0, _gdStrToInt(txt));
          } else if (endTag == 'backup') {
            inBackup = false;
            final backBeats = bfDuration / math.max(1, divisions);
            cursorBeats = math.max(measureStartBeat, cursorBeats - backBeats);
            lastNoteStartBeat = cursorBeats;
          }
        } else if (inForward) {
          if (endTag == 'duration' && txt.isNotEmpty) {
            bfDuration = math.max(0, _gdStrToInt(txt));
          } else if (endTag == 'forward') {
            inForward = false;
            final fwdBeats = bfDuration / math.max(1, divisions);
            cursorBeats += fwdBeats;
            measureMaxBeat = math.max(measureMaxBeat, cursorBeats);
            lastNoteStartBeat = cursorBeats;
          }
        } else if (inNote) {
          if (endTag == 'step' && txt.isNotEmpty) {
            curNote['step'] = txt.toUpperCase();
          } else if (endTag == 'alter' && txt.isNotEmpty) {
            curNote['alter'] = _gdStrToFloat(txt).round();
          } else if (endTag == 'octave' && txt.isNotEmpty) {
            curNote['octave'] = _gdStrToInt(txt);
          } else if (endTag == 'duration' && txt.isNotEmpty) {
            curNote['duration'] = math.max(0, _gdStrToInt(txt));
          } else if (endTag == 'staff' && txt.isNotEmpty) {
            curNote['staff'] = math.max(1, _gdStrToInt(txt));
          } else if (endTag == 'voice' && txt.isNotEmpty) {
            curNote['voice'] = math.max(1, _gdStrToInt(txt));
          } else if (endTag == 'note') {
            inNote = false;
            if (curNote['is_grace'] != true) {
              final rawDurTicks = curNote['duration'] as int;
              var durBeats = rawDurTicks / math.max(1, divisions);
              if (durBeats <= 0.0 &&
                  curNote['is_rest'] == true &&
                  curNote['measure_rest'] == true) {
                durBeats = beatsPerBar.toDouble();
              }
              if (durBeats > 0.0) {
                final isChord = curNote['is_chord'] == true;
                final startB = isChord ? lastNoteStartBeat : cursorBeats;
                if (!isChord) {
                  lastNoteStartBeat = startB;
                  cursorBeats += durBeats;
                }
                measureMaxBeat = math.max(measureMaxBeat, startB + durBeats);

                final isRest = curNote['is_rest'] == true;
                var midiVal = -1;
                if (!isRest && curNote['has_pitch'] == true) {
                  final stepStr = curNote['step'] as String;
                  final basePc = stepToSemitone[stepStr] ?? 0;
                  final octV = curNote['octave'] as int;
                  final altV = curNote['alter'] as int;
                  midiVal = ((octV + 1) * 12 + basePc + altV).clamp(21, 108);
                } else if (!isRest && curNote['is_unpitched'] == true) {
                  // Skip unpitched percussion elements
                  midiVal = -2;
                }

                if (midiVal != -2 && (isRest || midiVal >= 0)) {
                  rawEvents.add({
                    'part': math.max(0, partIdx),
                    'staff': curNote['staff'] as int,
                    'voice': curNote['voice'] as int,
                    'beat': startB,
                    'dur': durBeats,
                    'midi': isRest ? -1 : midiVal,
                    'is_rest': isRest,
                    'tie_start': curNote['tie_start'] == true,
                    'tie_stop': curNote['tie_stop'] == true,
                  });
                }
              }
            }
          }
        }

        if (endTag == 'measure') {
          if (measureMaxBeat > measureStartBeat + 0.001) {
            measureStartBeat = measureMaxBeat;
          } else {
            measureStartBeat += beatsPerBar;
          }
        }

        if (tagStack.isNotEmpty && tagStack.last == endTag) {
          tagStack.removeLast();
        }
        textBuf = '';
      }
    }

    if (!sawScoreElement && rawEvents.isEmpty) {
      return _fail('Input does not appear to be valid MusicXML.');
    }

    // Partition events into RH (staff 1 of part 0) and LH (staff 2 of part 0, or part 1 if no staff 2!)
    var rhRaw = <Map<String, dynamic>>[];
    var lhRaw = <Map<String, dynamic>>[];
    var hasPart0Staff2 = false;
    var hasPart1Staff2 = false;
    for (final ev in rawEvents) {
      final p = ev['part'] as int;
      final s = ev['staff'] as int;
      final rest = ev['is_rest'] == true;
      if (p == 0 && s >= 2 && !rest) {
        hasPart0Staff2 = true;
      } else if (p == 1 && s >= 2 && !rest) {
        hasPart1Staff2 = true;
      }
    }

    for (final ev in rawEvents) {
      final pI = ev['part'] as int;
      final sI = ev['staff'] as int;
      if (pI == 0) {
        if (sI <= 1) {
          rhRaw.add(ev);
        } else {
          lhRaw.add(ev);
        }
      } else if (pI == 1 && !hasPart0Staff2) {
        if (!hasPart1Staff2 || sI >= 2) lhRaw.add(ev);
      }
    }

    // If RH has zero pitched notes but LH has pitched notes (e.g. solo bass-clef piece), promote LH to RH
    if (!_hasPitchedNotes(rhRaw) && _hasPitchedNotes(lhRaw)) {
      rhRaw = lhRaw;
      lhRaw = [];
    }

    if (!_hasPitchedNotes(rhRaw)) {
      return _fail('No playable notes found in MusicXML score.');
    }

    harmonies
        .sort((a, b) => (a['beat'] as double).compareTo(b['beat'] as double));

    var lhNotes = <Map<String, dynamic>>[];
    if (_hasPitchedNotes(lhRaw)) {
      lhNotes = _assembleHandTimeline(lhRaw, true, harmonies, const [], true);
    }

    final rhNotes =
        _assembleHandTimeline(rhRaw, false, harmonies, lhNotes, true);

    final title = workTitle.isNotEmpty
        ? workTitle
        : (movementTitle.isNotEmpty ? movementTitle : fallbackTitle);
    final song = _buildSongDict(title, 'musicxml', keySig, timeSig,
        beatsPerBar, bpm, rhNotes, lhNotes);
    return {'ok': true, 'error': '', 'song': song};
  }

  // ===========================================================================
  // B. STANDARD MIDI FILE (.mid / .midi) FORMAT 0 & FORMAT 1 PARSER
  // ===========================================================================

  static Map<String, dynamic> parseMidiBytes(List<int> bytes,
      [String fallbackTitle = 'Imported MIDI']) {
    if (bytes.length < 14) return _fail('MIDI file is too short or empty.');

    // Verify 'MThd' magic header
    if (bytes[0] != 0x4D ||
        bytes[1] != 0x54 ||
        bytes[2] != 0x68 ||
        bytes[3] != 0x64) {
      return _fail("Invalid MIDI header (expected 'MThd').");
    }

    final headerLen = _readU32Be(bytes, 4);
    if (headerLen < 6 || 8 + headerLen > bytes.length) {
      return _fail('Corrupt MIDI header length.');
    }

    final division = _readU16Be(bytes, 12);
    var ticksPerQuarter = 480;
    if ((division & 0x8000) == 0) {
      ticksPerQuarter = math.max(1, division);
    } else {
      // SMPTE timecode division fallback (approximate quarter note at 120 BPM)
      final fpsRaw = (division >> 8) & 0xFF;
      final fps = (fpsRaw - 256).abs();
      final tpf = division & 0xFF;
      ticksPerQuarter = math.max(1, ((fps * tpf) * 0.5).round());
    }

    var bpm = 96;
    var tempoFound = false;
    var timeSig = '4/4';
    var timeFound = false;
    var beatsPerBar = 4;
    var keySig = 'C';
    var keyFound = false;
    var songTitle = '';
    final trackNames = <String>[];

    // Per-track parsed notes: list of {track, ch, midi, start_tick, end_tick, vel}
    final allNotesByTrack = <List<Map<String, dynamic>>>[];
    var trackIdx = 0;
    var pos = 8 + headerLen;

    while (pos + 8 <= bytes.length) {
      final c0 = bytes[pos];
      final c1 = bytes[pos + 1];
      final c2 = bytes[pos + 2];
      final c3 = bytes[pos + 3];
      final chunkLen = _readU32Be(bytes, pos + 4);
      final chunkStart = pos + 8;
      final chunkEnd = math.min(bytes.length, chunkStart + chunkLen);
      pos = chunkEnd;

      // Skip non-MTrk chunks
      if (c0 != 0x4D || c1 != 0x54 || c2 != 0x72 || c3 != 0x6B) continue;

      var p = chunkStart;
      var absTick = 0;
      var runningStatus = 0;
      final activeMap = <String, List<Map<String, int>>>{};
      final trackNotes = <Map<String, dynamic>>[];
      var thisTrackName = '';

      while (p < chunkEnd) {
        final vlqRes = _readVlq(bytes, p, chunkEnd);
        final delta = vlqRes[0];
        p = vlqRes[1];
        absTick += delta;
        if (p >= chunkEnd) break;

        var status = bytes[p];
        if ((status & 0x80) != 0) {
          p++;
          if (status < 0xF0) runningStatus = status;
        } else {
          if (runningStatus == 0) break;
          status = runningStatus;
        }

        if (status == 0xFF) {
          // Meta event
          if (p >= chunkEnd) break;
          final metaType = bytes[p];
          p++;
          final mlenRes = _readVlq(bytes, p, chunkEnd);
          final mlen = mlenRes[0];
          p = mlenRes[1];
          final mEnd = math.min(chunkEnd, p + mlen);

          if (metaType == 0x2F) {
            // End of Track
            p = mEnd;
            break;
          } else if (metaType == 0x03 && mEnd > p) {
            final tname = utf8
                .decode(bytes.sublist(p, mEnd), allowMalformed: true)
                .trim();
            if (tname.isNotEmpty) {
              thisTrackName = tname;
              if (trackIdx == 0 && songTitle.isEmpty) songTitle = tname;
            }
          } else if (metaType == 0x51 && !tempoFound && (mEnd - p) >= 3) {
            final usec =
                (bytes[p] << 16) | (bytes[p + 1] << 8) | bytes[p + 2];
            if (usec > 0) {
              bpm = (60000000.0 / usec).round().clamp(40, 220);
              tempoFound = true;
            }
          } else if (metaType == 0x58 && !timeFound && (mEnd - p) >= 2) {
            final num = math.max(1, bytes[p]);
            final denPow = bytes[p + 1].clamp(0, 5);
            final den = 1 << denPow;
            timeSig = '$num/$den';
            beatsPerBar = _computeBeatsPerBar(num, den);
            timeFound = true;
          } else if (metaType == 0x59 && !keyFound && (mEnd - p) >= 2) {
            final sfRaw = bytes[p];
            final sfSigned = sfRaw >= 128 ? sfRaw - 256 : sfRaw;
            final isMinor = bytes[p + 1] == 1;
            keySig = _fifthsToKeySignature(sfSigned, isMinor);
            keyFound = true;
          }

          p = mEnd;
          continue;
        }

        if (status == 0xF0 || status == 0xF7) {
          // SysEx event
          final slenRes = _readVlq(bytes, p, chunkEnd);
          final slen = slenRes[0];
          p = math.min(chunkEnd, slenRes[1] + slen);
          continue;
        }

        final cmd = status & 0xF0;
        final ch = status & 0x0F;

        if (cmd == 0x90 || cmd == 0x80) {
          if (p + 2 > chunkEnd) break;
          final noteNum = bytes[p].clamp(0, 127);
          final vel = bytes[p + 1];
          p += 2;

          // Ignore General MIDI percussion channel (channel 10 -> zero-based 9)
          if (ch == 9) continue;

          final keyId = '$ch:$noteNum';
          if (cmd == 0x90 && vel > 0) {
            activeMap.putIfAbsent(keyId, () => []);
            activeMap[keyId]!.add({'start_tick': absTick, 'vel': vel});
          } else {
            final stackOff = activeMap[keyId];
            if (stackOff != null && stackOff.isNotEmpty) {
              final onEv = stackOff.removeAt(0);
              final stTick = onEv['start_tick']!;
              trackNotes.add({
                'track': trackIdx,
                'ch': ch,
                'midi': noteNum,
                'start_tick': stTick,
                'end_tick': math.max(stTick + 1, absTick),
                'vel': onEv['vel']!,
              });
            }
          }
        } else if (cmd == 0xA0 || cmd == 0xB0 || cmd == 0xE0) {
          p = math.min(chunkEnd, p + 2);
        } else if (cmd == 0xC0 || cmd == 0xD0) {
          p = math.min(chunkEnd, p + 1);
        } else {
          break;
        }
      }

      // Flush any still-open notes at end of track
      for (final kStr in activeMap.keys) {
        final parts = kStr.split(':');
        final fCh = int.parse(parts[0]);
        final fNote = int.parse(parts[1]);
        for (final onD in activeMap[kStr]!) {
          final stT = onD['start_tick']!;
          trackNotes.add({
            'track': trackIdx,
            'ch': fCh,
            'midi': fNote,
            'start_tick': stT,
            'end_tick': stT + ticksPerQuarter,
            'vel': onD['vel']!,
          });
        }
      }

      trackNames.add(thisTrackName);
      if (trackNotes.isNotEmpty) allNotesByTrack.add(trackNotes);
      trackIdx++;
    }

    if (allNotesByTrack.isEmpty) {
      return _fail('No melodic notes found in MIDI file.');
    }

    // Choose title: Track 0 name, else first non-generic track name, else fallback_title
    if (songTitle.isEmpty) {
      for (final rawTn in trackNames) {
        final tn = rawTn.trim();
        final tlow = tn.toLowerCase();
        if (tn.isNotEmpty &&
            tlow != 'right hand' &&
            tlow != 'left hand' &&
            tlow != 'rh' &&
            tlow != 'lh' &&
            tlow != 'piano') {
          songTitle = tn;
          break;
        }
      }
    }
    if (songTitle.isEmpty) songTitle = fallbackTitle;

    // Intelligent RH / LH Split:
    // - Multi-track (2+ melodic tracks): assign treble track -> RH, bass track -> LH
    // - Single-track wide-range piano MIDI: split at Middle C (midi >= 60 -> RH, < 60 -> LH)
    var rhRaw = <Map<String, dynamic>>[];
    var lhRaw = <Map<String, dynamic>>[];

    if (allNotesByTrack.length >= 2) {
      final trackA = allNotesByTrack[0];
      final trackB = allNotesByTrack[1];
      final avgA = _avgMidi(trackA);
      final avgB = _avgMidi(trackB);
      if (avgB > avgA + 4.0) {
        rhRaw = _midiTrackToRawEvents(trackB, ticksPerQuarter);
        lhRaw = _midiTrackToRawEvents(trackA, ticksPerQuarter);
      } else {
        rhRaw = _midiTrackToRawEvents(trackA, ticksPerQuarter);
        lhRaw = _midiTrackToRawEvents(trackB, ticksPerQuarter);
      }
    } else {
      final singleEvents =
          _midiTrackToRawEvents(allNotesByTrack[0], ticksPerQuarter);
      if (_shouldSplitSingleTrackPiano(singleEvents)) {
        for (final ev in singleEvents) {
          if ((ev['midi'] as int) >= 60) {
            rhRaw.add(ev);
          } else {
            lhRaw.add(ev);
          }
        }
      } else {
        rhRaw = singleEvents;
      }
    }

    var lhNotes = <Map<String, dynamic>>[];
    if (lhRaw.isNotEmpty) {
      lhNotes = _assembleHandTimeline(lhRaw, true, const [], const []);
    }

    final rhNotes = _assembleHandTimeline(rhRaw, false, const [], lhNotes);
    if (rhNotes.isEmpty) {
      return _fail('Could not build playable melody from MIDI file.');
    }

    final song = _buildSongDict(songTitle, 'midi', keySig, timeSig,
        beatsPerBar, bpm, rhNotes, lhNotes);
    return {'ok': true, 'error': '', 'song': song};
  }

  static List<Map<String, dynamic>> _midiTrackToRawEvents(
      List<Map<String, dynamic>> trackNotes, int tpq) {
    final out = <Map<String, dynamic>>[];
    final tpqF = math.max(1, tpq).toDouble();
    for (final n in trackNotes) {
      final startB = _quantizeStartBeat((n['start_tick'] as int) / tpqF);
      final rawDur =
          ((n['end_tick'] as int) - (n['start_tick'] as int)) / tpqF;
      final qDur = _quantizeDuration(rawDur);
      out.add({
        'beat': startB,
        'dur': qDur,
        'midi': (n['midi'] as int).clamp(21, 108),
        'is_rest': false,
        'tie_start': false,
        'tie_stop': false,
      });
    }
    return out;
  }

  static bool _shouldSplitSingleTrackPiano(List<Map<String, dynamic>> events) {
    var minM = 999;
    var maxM = -1;
    var lowCount = 0;
    var highCount = 0;
    final buckets = <int, List<bool>>{}; // [lo, hi]

    for (final ev in events) {
      final m = ev['midi'] as int;
      minM = math.min(minM, m);
      maxM = math.max(maxM, m);
      if (m < 60) {
        lowCount++;
      } else {
        highCount++;
      }
      final bKey = ((ev['beat'] as double) * 2.0).round();
      final bInfo = buckets.putIfAbsent(bKey, () => [false, false]);
      if (m < 60) {
        bInfo[0] = true;
      } else {
        bInfo[1] = true;
      }
    }

    if (lowCount == 0 || highCount == 0) return false;

    // Simultaneous bass (< 60) + treble (>= 60) is definitive two-hand piano!
    for (final info in buckets.values) {
      if (info[0] && info[1]) return true;
    }

    // Wide-range piano passage (>= 14 semitones) with multiple bass and treble notes
    return (maxM - minM) >= 14 && lowCount >= 2 && highCount >= 2;
  }

  static double _avgMidi(List<Map<String, dynamic>> trackNotes) {
    if (trackNotes.isEmpty) return 60.0;
    var total = 0.0;
    for (final n in trackNotes) {
      total += (n['midi'] as int);
    }
    return total / trackNotes.length;
  }

  // ===========================================================================
  // TIMELINE ASSEMBLY (CHORD GROUPING, REST INSERTION, HARMONY RESOLUTION)
  // ===========================================================================

  static List<Map<String, dynamic>> _assembleHandTimeline(
    List<Map<String, dynamic>> rawEvents,
    bool isLeftHand,
    List<Map<String, dynamic>> harmonies,
    List<Map<String, dynamic>> lhReference, [
    bool preserveSubdivisions = false,
  ]) {
    // 1. Group simultaneous pitched notes at matching beats (within 0.02 beat grid)
    final pitchGroups = <int, Map<String, dynamic>>{};
    final explicitRests = <Map<String, double>>[];

    for (final ev in rawEvents) {
      final beatF = (ev['beat'] as num).toDouble();
      final durF = math.max(0.25, (ev['dur'] as num).toDouble());
      if (ev['is_rest'] == true || ((ev['midi'] as int?) ?? -1) < 0) {
        explicitRests.add({'beat': beatF, 'dur': durF});
        continue;
      }

      final gridK = (beatF * 16.0).round();
      final m = ev['midi'] as int;
      final grp = pitchGroups[gridK];
      if (grp == null) {
        pitchGroups[gridK] = {
          'beat': beatF,
          'dur': durF,
          'midis': <int>[m],
          'tied_to_next': ev['tie_start'] == true,
        };
      } else {
        final arr = grp['midis'] as List<int>;
        if (!arr.contains(m)) arr.add(m);
        grp['dur'] = math.max(grp['dur'] as double, durF);
        if (ev['tie_start'] == true) grp['tied_to_next'] = true;
      }
    }

    final pitchedList = <Map<String, dynamic>>[];
    for (final grpD in pitchGroups.values) {
      (grpD['midis'] as List<int>).sort();
      pitchedList.add(grpD);
    }

    pitchedList
        .sort((a, b) => (a['beat'] as double).compareTo(b['beat'] as double));

    // 2. Keep explicit rests that do NOT overlap any pitched note on this staff
    final combined = <Map<String, dynamic>>[];
    for (final pEv in pitchedList) {
      final pCopy = Map<String, dynamic>.from(pEv);
      pCopy['is_rest'] = false;
      combined.add(pCopy);
    }

    for (final rEv in explicitRests) {
      final rb = rEv['beat']!;
      var overlaps = false;
      for (final pEv in pitchedList) {
        final pb = pEv['beat'] as double;
        final pe = pb + (pEv['dur'] as double);
        if (rb >= pb - 0.02 && rb < pe - 0.02) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        combined.add({
          'beat': rb,
          'dur': rEv['dur']!,
          'midis': <int>[],
          'is_rest': true,
          'tied_to_next': false,
        });
      }
    }

    combined
        .sort((a, b) => (a['beat'] as double).compareTo(b['beat'] as double));

    // 3. Walk chronologically, clamping overlapping durations and inserting rests for gaps >= 0.5 beats
    final out = <Map<String, dynamic>>[];
    var cursor = 0.0;

    for (var i = 0; i < combined.length; i++) {
      if (out.length >= maxEventsPerHand) break;
      final ev = combined[i];
      final startB = ev['beat'] as double;
      var durB = ev['dur'] as double;

      // Insert clean rest(s) when a gap >= 0.5 beats separates consecutive events
      while (startB - cursor >= 0.48) {
        final remainingGap = startB - cursor;
        final gapBeats =
            remainingGap >= 4.0 ? 4.0 : _cleanRestDuration(remainingGap);
        if (gapBeats < 0.5) break;
        _appendRestEvent(
            out, cursor, gapBeats, isLeftHand, harmonies, lhReference);
        cursor += gapBeats;
      }

      // Prevent duration from running past the next event's start time
      if (i + 1 < combined.length) {
        final nextStart = combined[i + 1]['beat'] as double;
        final avail = nextStart - startB;
        if (avail >= 0.24 && durB > avail + 0.02) {
          durB = _cleanNoteDuration(avail, preserveSubdivisions);
        }
      }

      durB = _cleanNoteDuration(durB, preserveSubdivisions);

      if (ev['is_rest'] == true) {
        _appendRestEvent(
            out, startB, durB, isLeftHand, harmonies, lhReference);
        cursor = math.max(cursor, startB + durB);
        continue;
      }

      final midis = ev['midis'] as List<int>;
      final primaryMidi = isLeftHand ? midis.first : midis.last;
      final item = <String, dynamic>{
        'beat': _snapped(startB, 0.01),
        'midi': primaryMidi,
        'beats': durB,
        'is_rest': false,
      };
      if (isLeftHand) {
        item['midis'] = List<int>.from(midis);
      } else {
        if (midis.length > 1) item['midis'] = List<int>.from(midis);
        item['chord'] =
            _resolveChordAt(startB, primaryMidi, harmonies, lhReference);
      }

      if (ev['tied_to_next'] == true) item['tied_to_next'] = true;

      out.add(item);
      cursor = math.max(cursor, startB + durB);
    }

    // Trim trailing rests after the final pitched note so songs end cleanly
    while (out.isNotEmpty && out.last['is_rest'] == true) {
      out.removeLast();
    }

    return out;
  }

  static void _appendRestEvent(
    List<Map<String, dynamic>> out,
    double beat,
    double dur,
    bool isLeftHand,
    List<Map<String, dynamic>> harmonies,
    List<Map<String, dynamic>> lhReference,
  ) {
    final cleanDur = _cleanRestDuration(dur);
    if (cleanDur < 0.25) return;
    // Merge with immediately preceding rest if small and within 4 beats total
    if (out.isNotEmpty && out.last['is_rest'] == true) {
      final prev = out.last;
      final merged = (prev['beats'] as double) + cleanDur;
      if (merged <= 4.0) {
        prev['beats'] = _cleanRestDuration(merged);
        return;
      }
    }
    final restEv = <String, dynamic>{
      'beat': _snapped(beat, 0.01),
      'midi': -1,
      'is_rest': true,
      'beats': cleanDur,
    };
    if (isLeftHand) {
      restEv['midis'] = <int>[];
    } else {
      restEv['chord'] = _resolveChordAt(beat, 60, harmonies, lhReference);
    }
    out.add(restEv);
  }

  static String _resolveChordAt(
    double beat,
    int melodyMidi,
    List<Map<String, dynamic>> harmonies,
    List<Map<String, dynamic>> lhReference,
  ) {
    // 1. Explicit <harmony> chord symbol from MusicXML (most recent at or before beat)
    if (harmonies.isNotEmpty) {
      var bestChord = '';
      for (final h in harmonies) {
        if ((h['beat'] as double) <= beat + 0.05) {
          bestChord = '${h['chord']}';
        } else {
          break;
        }
      }
      if (bestChord.isNotEmpty) return bestChord;
    }

    // 2. Infer from Left Hand bass root active at this beat
    if (lhReference.isNotEmpty) {
      var bassMidi = -1;
      for (final lh in lhReference) {
        if (lh['is_rest'] == true) continue;
        final lb = ((lh['beat'] as num?) ?? 0.0).toDouble();
        if (lb <= beat + 0.05) {
          bassMidi = (lh['midi'] as int?) ?? -1;
        } else {
          break;
        }
      }
      if (bassMidi >= 0) return _guessChordFromBass(bassMidi);
    }

    // 3. Fallback melody pitch-class chord guess
    return _guessChordForMidi(melodyMidi);
  }

  static String _guessChordFromBass(int bassMidi) {
    const names = [
      'C', 'Db', 'D', 'Eb', 'Em', 'F', 'F#', 'G', 'Ab', 'Am', 'Bb', 'G', //
    ];
    return names[MusicTheory.posMod(bassMidi, 12)];
  }

  static String _guessChordForMidi(int midi) {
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
      case 10:
        return 'Bb';
      case 3:
        return 'Eb';
      case 6:
        return 'D';
      default:
        return 'C';
    }
  }

  static bool _hasPitchedNotes(List<Map<String, dynamic>> events) {
    for (final ev in events) {
      if (ev['is_rest'] != true && ((ev['midi'] as int?) ?? -1) >= 0) {
        return true;
      }
    }
    return false;
  }

  // ===========================================================================
  // SONG DICTIONARY CONSTRUCTION & SONGBOOK PERSISTENCE
  // ===========================================================================

  static Map<String, dynamic> _buildSongDict(
    String title,
    String sourceFormat,
    String keySig,
    String timeSig,
    int beatsPerBar,
    int bpm,
    List<Map<String, dynamic>> notes,
    List<Map<String, dynamic>> lhNotes,
  ) {
    var cleanTitle = title.trim();
    if (cleanTitle.isEmpty) cleanTitle = 'Imported Sheet Music';

    final fmtLabel = sourceFormat != 'midi' ? 'MusicXML' : 'MIDI';
    final cultureLabel = 'Imported $fmtLabel';
    final level = _estimateLevel(notes, lhNotes);
    final groove =
        (beatsPerBar == 3 || bpm < 92) ? 'ballad_pulse' : 'pop_four';
    var pitchedCount = 0;
    for (final n in notes) {
      if (n['is_rest'] != true && ((n['midi'] as int?) ?? -1) >= 0) {
        pitchedCount++;
      }
    }

    final lhDesc = lhNotes.isNotEmpty ? ' + Left Hand' : '';
    final unix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sid = 'imported_${sourceFormat}_${unix}_${_rng.nextInt(99999)}';
    final bpmC = bpm.clamp(40, 220);

    return {
      'id': sid,
      'title': cleanTitle,
      'culture': cultureLabel,
      'region': 'imported',
      'level': level,
      'bpm': bpmC,
      'beats_per_bar': math.max(2, beatsPerBar),
      'key_signature': keySig,
      'time_signature': timeSig,
      'groove': groove,
      'recommended_inst': MusicTheory.instrumentPiano,
      'scale_tag': '$fmtLabel · Key of $keySig ($timeSig$lhDesc)',
      'story':
          'Imported $fmtLabel sheet music ($pitchedCount melody notes$lhDesc, Key of $keySig, $timeSig at $bpmC BPM).',
      'notes': notes,
      'lh_notes': lhNotes,
      'imported': true,
      'source_format': sourceFormat,
    };
  }

  static int _estimateLevel(
      List<Map<String, dynamic>> notes, List<Map<String, dynamic>> lhNotes) {
    var hasEighths = false;
    var minM = 999;
    var maxM = -1;
    for (final n in notes) {
      if (n['is_rest'] == true) continue;
      final m = (n['midi'] as int?) ?? 60;
      minM = math.min(minM, m);
      maxM = math.max(maxM, m);
      if (((n['beats'] as num?) ?? 1.0) <= 0.55) hasEighths = true;
    }
    if (lhNotes.isNotEmpty && (hasEighths || (maxM - minM) >= 12)) return 3;
    if (lhNotes.isNotEmpty || hasEighths || (maxM - minM) >= 12) return 2;
    return 1;
  }

  /// Port of `save_to_songbook`: normalizes [song] into a clean record, inserts
  /// it at the front of imported_songs.json (replacing same id) and returns it.
  /// [savePath] defaults to [SheetMusicScanner.importedPath] (call
  /// `SheetMusicScanner.ensureStorageDir()` first, or set its override).
  static Map<String, dynamic> saveToSongbook(Map<String, dynamic> song,
      [String? savePath]) {
    var cleanTitle = '${song['title'] ?? 'Imported Sheet Music'}'.trim();
    if (cleanTitle.isEmpty) cleanTitle = 'Imported Sheet Music';

    var sid = '${song['id'] ?? ''}'.trim();
    if (sid.isEmpty) {
      final unix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      sid = 'imported_${unix}_${_rng.nextInt(99999)}';
    }

    final cleanNotes = <Map<String, dynamic>>[];
    final rawNotes = (song['notes'] as List?) ?? const [];
    for (final rawN in rawNotes) {
      if (rawN is! Map) continue;
      final n = rawN;
      final isRest = _truthy(n['is_rest']) || _toInt(n['midi'], -1) < 0;
      final entry = <String, dynamic>{
        'beat': _toDouble(n['beat'], 0.0),
        'midi': isRest ? -1 : _toInt(n['midi'], 60),
        'beats': math.max(0.25, _toDouble(n['beats'], 1.0)),
        'chord': '${n['chord'] ?? 'C'}',
        'is_rest': isRest,
      };
      if (_truthy(n['tied_to_next'])) entry['tied_to_next'] = true;
      if (n['midis'] is List) {
        final mList = <int>[
          for (final rawM in n['midis'] as List) _toInt(rawM, 0)
        ];
        if (mList.isNotEmpty) entry['midis'] = mList;
      }
      cleanNotes.add(entry);
    }

    final cleanLh = <Map<String, dynamic>>[];
    final rawLh = (song['lh_notes'] as List?) ?? const [];
    for (final rawLn in rawLh) {
      if (rawLn is! Map) continue;
      final ln = rawLn;
      final isRestLh = _truthy(ln['is_rest']) || _toInt(ln['midi'], -1) < 0;
      final mLh = isRestLh ? -1 : _toInt(ln['midi'], 48);
      final midisLh = <int>[];
      if (ln['midis'] is List) {
        for (final rawLm in ln['midis'] as List) {
          midisLh.add(_toInt(rawLm, 0));
        }
      } else if (!isRestLh) {
        midisLh.add(mLh);
      }
      final lhEntry = <String, dynamic>{
        'beat': _toDouble(ln['beat'], 0.0),
        'midi': mLh,
        'midis': midisLh,
        'beats': math.max(0.25, _toDouble(ln['beats'], 1.0)),
        'is_rest': isRestLh,
      };
      if (_truthy(ln['tied_to_next'])) lhEntry['tied_to_next'] = true;
      cleanLh.add(lhEntry);
    }

    final keySig = '${song['key_signature'] ?? 'C'}';
    final timeSig = '${song['time_signature'] ?? '4/4'}';
    final bpb = math.max(2, _toInt(song['beats_per_bar'], 4));
    final bpmVal = _toInt(song['bpm'], 96).clamp(40, 220);

    final record = <String, dynamic>{
      'id': sid,
      'title': cleanTitle,
      'culture': '${song['culture'] ?? 'Imported Sheet Music'}',
      'region': 'imported',
      'level': _toInt(song['level'], 2).clamp(1, 4),
      'bpm': bpmVal,
      'beats_per_bar': bpb,
      'key_signature': keySig,
      'time_signature': timeSig,
      'groove': '${song['groove'] ?? (bpb == 3 ? 'ballad_pulse' : 'pop_four')}',
      'recommended_inst':
          '${song['recommended_inst'] ?? MusicTheory.instrumentPiano}',
      'scale_tag':
          '${song['scale_tag'] ?? 'Imported Sheet ($keySig, $timeSig)'}',
      'story':
          '${song['story'] ?? 'Imported sheet music file ready to play across all 9 instruments!'}',
      'notes': cleanNotes,
      'lh_notes': cleanLh,
      'imported': true,
    };
    if (song.containsKey('source_format')) {
      record['source_format'] = '${song['source_format']}';
    }

    final existing = SheetMusicScanner.loadImportedSongs(savePath);
    final updated = <Map<String, dynamic>>[record];
    for (final item in existing) {
      if ('${item['id'] ?? ''}' != sid) updated.add(item);
    }
    SheetMusicScanner.writeImportedSongs(updated, savePath);

    return record;
  }

  // ===========================================================================
  // BUILT-IN DEMO SAMPLES (MUSICXML & STANDARD MIDI)
  // ===========================================================================

  /// Clean 4-bar storybook waltz in G Major (1#), 3/4 time, 104 BPM with RH melody,
  /// eighth notes, a tie, an explicit quarter rest, chord symbols, AND LH bass chords!
  static String buildSampleMusicxml() => _sampleMusicXml;

  /// Clean 4-bar SMF Format 1 piano piece in F Major (1b), 4/4 time, 112 BPM with
  /// conductor track (title/tempo/time/key), RH melody track (with eighth notes & a 1-beat rest),
  /// and LH bass accompaniment track!
  static Uint8List buildSampleMidiBytes() {
    const tpq = 480;

    // Track 0: Conductor metadata (Title, Tempo 112 BPM, Time 4/4, Key F Major)
    final t0 = <int>[];
    _midiAppendMetaText(t0, 0, 0x03, 'Meadow Breeze Etude');
    final usecPerQ = (60000000.0 / 112.0).round(); // 535714
    _midiAppendVlq(t0, 0);
    t0.addAll([
      0xFF,
      0x51,
      0x03,
      (usecPerQ >> 16) & 0xFF,
      (usecPerQ >> 8) & 0xFF,
      usecPerQ & 0xFF,
    ]);
    // Time Signature 4/4 (num=4, den_pow=2 -> 2^2=4)
    _midiAppendVlq(t0, 0);
    t0.addAll([0xFF, 0x58, 0x04, 4, 2, 24, 8]);
    // Key Signature F Major (fifths=-1 -> 0xFF, major=0x00)
    _midiAppendVlq(t0, 0);
    t0.addAll([0xFF, 0x59, 0x02, 0xFF, 0x00]);
    _midiAppendEot(t0, 0);

    // Track 1: Right Hand Melody in F Major (includes Bb4=70, eighths, and a 1-beat rest at beat 6!)
    final t1 = <int>[];
    _midiAppendMetaText(t1, 0, 0x03, 'Right Hand');
    // Bar 1: F4(1), A4(1), C5(1), Bb4(1)
    _midiAppendNote(t1, 0, 0, 65, 96, 480, false);
    _midiAppendNote(t1, 0, 0, 69, 96, 480, true); // tests vel=0 note-off
    _midiAppendNote(t1, 0, 0, 72, 100, 480, false);
    _midiAppendNote(t1, 0, 0, 70, 94, 480, true);
    // Bar 2: A4(0.5), G4(0.5), F4(1), [1-beat REST = 480 ticks!], C5(1)
    _midiAppendNote(t1, 0, 0, 69, 92, 240, false);
    _midiAppendNote(t1, 0, 0, 67, 90, 240, false);
    _midiAppendNote(t1, 0, 0, 65, 96, 480, false);
    _midiAppendNote(t1, 480, 0, 72, 100, 480, false); // 1-beat gap before C5!
    // Bar 3: D5(1), C5(1), Bb4(1), A4(1)
    _midiAppendNote(t1, 0, 0, 74, 100, 480, false);
    _midiAppendNote(t1, 0, 0, 72, 96, 480, false);
    _midiAppendNote(t1, 0, 0, 70, 94, 480, false);
    _midiAppendNote(t1, 0, 0, 69, 92, 480, false);
    // Bar 4: G4(1), A4(1), F4(2)
    _midiAppendNote(t1, 0, 0, 67, 90, 480, false);
    _midiAppendNote(t1, 0, 0, 69, 94, 480, false);
    _midiAppendNote(t1, 0, 0, 65, 104, 960, false);
    _midiAppendEot(t1, 0);

    // Track 2: Left Hand Bass Chords in F Major (midi < 60)
    final t2 = <int>[];
    _midiAppendMetaText(t2, 0, 0x03, 'Left Hand');
    // Bar 1: [F2, C3] half (2b), [F2, A2] half (2b)
    _midiAppendChord(t2, 0, 1, [41, 48], 80, 960);
    _midiAppendChord(t2, 0, 1, [41, 45], 78, 960);
    // Bar 2: [F2, C3] whole (4b)
    _midiAppendChord(t2, 0, 1, [41, 48], 82, 1920);
    // Bar 3: [Bb2, F3] half (2b), [F2, C3] half (2b)
    _midiAppendChord(t2, 0, 1, [46, 53], 82, 960);
    _midiAppendChord(t2, 0, 1, [41, 48], 80, 960);
    // Bar 4: [C2, G2] half (2b), [F2, C3] half (2b)
    _midiAppendChord(t2, 0, 1, [36, 43], 80, 960);
    _midiAppendChord(t2, 0, 1, [41, 48], 86, 960);
    _midiAppendEot(t2, 0);

    // Assemble SMF Format 1 binary container
    final out = <int>[];
    // MThd header: format=1, num_tracks=3, division=480
    out.addAll([0x4D, 0x54, 0x68, 0x64]);
    _appendU32Be(out, 6);
    _appendU16Be(out, 1);
    _appendU16Be(out, 3);
    _appendU16Be(out, tpq);

    _midiAppendTrackChunk(out, t0);
    _midiAppendTrackChunk(out, t1);
    _midiAppendTrackChunk(out, t2);
    return Uint8List.fromList(out);
  }

  // ===========================================================================
  // LOW-LEVEL HELPERS (KEY/TIME, QUANTIZATION, BINARY SMF READ/WRITE)
  // ===========================================================================

  static String _fifthsToKeySignature(int fifths, [bool isMinor = false]) {
    if (isMinor) {
      switch (fifths) {
        case -3:
          return 'Cm';
        case -2:
          return 'Gm';
        case -1:
          return 'Dm';
        case 0:
          return 'Am';
        case 1:
          return 'Em';
        case 2:
          return 'D';
        case 3:
          return 'A';
        default:
          return _fifthsToKeySignature(fifths, false);
      }
    }
    switch (fifths) {
      case -6:
        return 'Gb';
      case -5:
        return 'Db';
      case -4:
        return 'Ab';
      case -3:
        return 'Eb';
      case -2:
        return 'Bb';
      case -1:
        return 'F';
      case 0:
        return 'C';
      case 1:
        return 'G';
      case 2:
        return 'D';
      case 3:
        return 'A';
      case 4:
        return 'E';
      case 5:
        return 'B';
      case 6:
        return 'F#';
      default:
        return 'C';
    }
  }

  static int _computeBeatsPerBar(int num, int den) {
    if (den <= 0) return math.max(2, num);
    final quarterBeats = num * 4.0 / den;
    return math.max(2, quarterBeats.round());
  }

  static String _buildChordSymbol(
      String rootStep, int rootAlter, String kind, String kindText) {
    if (rootStep.isEmpty) return '';
    var root = rootStep;
    if (rootAlter > 0) {
      root += '#';
    } else if (rootAlter < 0) {
      root += 'b';
    }

    if (kindText.isNotEmpty) return root + kindText;

    switch (kind) {
      case '':
      case 'major':
      case 'major-triad':
        return root;
      case 'minor':
      case 'minor-triad':
        return '${root}m';
      case 'dominant':
      case 'dominant-seventh':
        return '${root}7';
      case 'major-seventh':
        return '${root}maj7';
      case 'minor-seventh':
        return '${root}m7';
      case 'suspended-fourth':
        return '${root}sus4';
      case 'suspended-second':
        return '${root}sus2';
      case 'diminished':
      case 'diminished-seventh':
        return '${root}dim';
      case 'augmented':
        return '${root}aug';
      default:
        return root;
    }
  }

  static double _quantizeStartBeat(double rawBeat) =>
      math.max(0.0, (rawBeat * 2.0).roundToDouble() * 0.5);

  static double _quantizeDuration(double rawDur) {
    if (rawDur <= 0.72) return 0.5;
    var best = 1.0;
    var bestErr = 999.0;
    for (final q in quantizeDurations) {
      final err = (rawDur - q).abs();
      if (err < bestErr) {
        bestErr = err;
        best = q;
      }
    }
    return best;
  }

  static double _cleanNoteDuration(double rawDur,
      [bool preserveSubdivisions = false]) {
    if (preserveSubdivisions) {
      if (rawDur <= 0.375) return 0.25;
      if ((rawDur - 0.75).abs() <= 0.08) return 0.75;
    }
    return _quantizeDuration(rawDur);
  }

  static double _cleanRestDuration(double rawDur) {
    if (rawDur < 0.25) return 0.0;
    if (rawDur < 0.72) return 0.5;
    return _quantizeDuration(rawDur);
  }

  static int _readU16Be(List<int> bytes, int offset) =>
      (bytes[offset] << 8) | bytes[offset + 1];

  static int _readU32Be(List<int> bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];

  /// Returns [value, newPos].
  static List<int> _readVlq(List<int> bytes, int startPos, int limit) {
    var val = 0;
    var p = startPos;
    var count = 0;
    while (p < limit && count < 4) {
      final b = bytes[p];
      p++;
      count++;
      val = (val << 7) | (b & 0x7F);
      if ((b & 0x80) == 0) break;
    }
    return [val, p];
  }

  static void _appendU16Be(List<int> buf, int val) {
    buf.add((val >> 8) & 0xFF);
    buf.add(val & 0xFF);
  }

  static void _appendU32Be(List<int> buf, int val) {
    buf.add((val >> 24) & 0xFF);
    buf.add((val >> 16) & 0xFF);
    buf.add((val >> 8) & 0xFF);
    buf.add(val & 0xFF);
  }

  static void _midiAppendVlq(List<int> buf, int val) {
    var v = math.max(0, val);
    final parts = <int>[v & 0x7F];
    v >>= 7;
    while (v > 0) {
      parts.add((v & 0x7F) | 0x80);
      v >>= 7;
    }
    for (var i = parts.length - 1; i >= 0; i--) {
      buf.add(parts[i]);
    }
  }

  static void _midiAppendMetaText(
      List<int> buf, int delta, int metaType, String text) {
    final bytes = utf8.encode(text);
    _midiAppendVlq(buf, delta);
    buf.add(0xFF);
    buf.add(metaType & 0xFF);
    _midiAppendVlq(buf, bytes.length);
    buf.addAll(bytes);
  }

  static void _midiAppendNote(List<int> buf, int deltaBefore, int ch, int midi,
      int vel, int durTicks, bool useVel0Off) {
    _midiAppendVlq(buf, deltaBefore);
    buf.add(0x90 | (ch & 0x0F));
    buf.add(midi & 0x7F);
    buf.add(vel & 0x7F);
    _midiAppendVlq(buf, durTicks);
    if (useVel0Off) {
      // Note On with velocity 0 via running status
      buf.add(midi & 0x7F);
      buf.add(0);
    } else {
      buf.add(0x80 | (ch & 0x0F));
      buf.add(midi & 0x7F);
      buf.add(0);
    }
  }

  static void _midiAppendChord(List<int> buf, int deltaBefore, int ch,
      List<int> midis, int vel, int durTicks) {
    for (var i = 0; i < midis.length; i++) {
      _midiAppendVlq(buf, i == 0 ? deltaBefore : 0);
      buf.add(0x90 | (ch & 0x0F));
      buf.add(midis[i] & 0x7F);
      buf.add(vel & 0x7F);
    }
    for (var i = 0; i < midis.length; i++) {
      _midiAppendVlq(buf, i == 0 ? durTicks : 0);
      buf.add(0x80 | (ch & 0x0F));
      buf.add(midis[i] & 0x7F);
      buf.add(0);
    }
  }

  static void _midiAppendEot(List<int> buf, int delta) {
    _midiAppendVlq(buf, delta);
    buf.addAll([0xFF, 0x2F, 0x00]);
  }

  static void _midiAppendTrackChunk(List<int> out, List<int> trackData) {
    out.addAll([0x4D, 0x54, 0x72, 0x6B]); // 'MTrk'
    _appendU32Be(out, trackData.length);
    out.addAll(trackData);
  }

  // ---------------------------------------------------------------------------
  // Generic helpers (GDScript conversion semantics)
  // ---------------------------------------------------------------------------

  /// Godot `snappedf`: floor(v / step + 0.5) * step.
  static double _snapped(double v, double step) {
    final r = (v / step + 0.5).floorToDouble() * step;
    // Trim binary noise (e.g. 1.2300000000000002 -> 1.23)
    return double.parse(r.toStringAsFixed(6));
  }

  /// Godot `String.to_int()`: keeps digits, honours leading '-', stops at '.'.
  static int _gdStrToInt(String s) {
    var val = 0;
    var sign = 1;
    var seenDigit = false;
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (c >= 0x30 && c <= 0x39) {
        val = val * 10 + (c - 0x30);
        seenDigit = true;
      } else if (c == 0x2E) {
        break;
      } else if (c == 0x2D && !seenDigit) {
        sign = -sign;
      }
    }
    return val * sign;
  }

  static final RegExp _floatPrefix =
      RegExp(r'^\s*[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?');

  /// Godot `String.to_float()`: parses the leading numeric prefix, else 0.
  static double _gdStrToFloat(String s) {
    final m = _floatPrefix.firstMatch(s);
    if (m == null) return 0.0;
    return double.tryParse(m.group(0)!.trim()) ?? 0.0;
  }

  static bool _truthy(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) return v.toLowerCase() == 'true';
    return false;
  }

  static int _toInt(dynamic v, int def) {
    if (v == null) return def;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is bool) return v ? 1 : 0;
    if (v is String) return _gdStrToInt(v);
    return def;
  }

  static double _toDouble(dynamic v, double def) {
    if (v == null) return def;
    if (v is num) return v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    if (v is String) return _gdStrToFloat(v);
    return def;
  }

  static String _fileName(String path) {
    final norm = path.replaceAll('\\', '/');
    final slash = norm.lastIndexOf('/');
    return slash >= 0 ? norm.substring(slash + 1) : norm;
  }

  static String _extension(String path) {
    final f = _fileName(path.trim());
    final dot = f.lastIndexOf('.');
    return dot >= 0 ? f.substring(dot + 1).toLowerCase() : '';
  }

  static String _basename(String path) {
    final f = _fileName(path.trim());
    final dot = f.lastIndexOf('.');
    return dot >= 0 ? f.substring(0, dot) : f;
  }

  // ---------------------------------------------------------------------------
  // Minimal pull XML tokenizer (Godot XMLParser-equivalent node stream)
  // ---------------------------------------------------------------------------

  static final RegExp _attrRe =
      RegExp(r'''([^\s=/]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''');
  static final RegExp _nameRe = RegExp(r'^[^\s/>]+');

  static List<_XmlEvent> _tokenizeXml(String s) {
    final out = <_XmlEvent>[];
    final n = s.length;
    var i = 0;
    while (i < n) {
      final lt = s.indexOf('<', i);
      if (lt < 0) {
        out.add(_XmlEvent.textNode(_decodeEntities(s.substring(i))));
        break;
      }
      if (lt > i) {
        out.add(_XmlEvent.textNode(_decodeEntities(s.substring(i, lt))));
      }
      if (s.startsWith('<!--', lt)) {
        final end = s.indexOf('-->', lt + 4);
        i = end < 0 ? n : end + 3;
        continue;
      }
      if (s.startsWith('<![CDATA[', lt)) {
        final end = s.indexOf(']]>', lt + 9);
        out.add(_XmlEvent.textNode(s.substring(lt + 9, end < 0 ? n : end)));
        i = end < 0 ? n : end + 3;
        continue;
      }
      if (s.startsWith('<?', lt)) {
        final end = s.indexOf('?>', lt + 2);
        i = end < 0 ? n : end + 2;
        continue;
      }
      if (s.startsWith('<!', lt)) {
        // <!DOCTYPE ...> (may contain an internal [ ... ] subset)
        var j = lt + 2;
        var depth = 0;
        while (j < n) {
          final c = s[j];
          if (c == '[') {
            depth++;
          } else if (c == ']') {
            depth--;
          } else if (c == '>' && depth <= 0) {
            break;
          }
          j++;
        }
        i = j + 1;
        continue;
      }
      if (s.startsWith('</', lt)) {
        final end = s.indexOf('>', lt + 2);
        final name = s.substring(lt + 2, end < 0 ? n : end).trim();
        out.add(_XmlEvent.endNode(name));
        i = end < 0 ? n : end + 1;
        continue;
      }
      // Start tag (honour quoted attribute values containing '>')
      var j = lt + 1;
      String? quote;
      while (j < n) {
        final c = s[j];
        if (quote != null) {
          if (c == quote) quote = null;
        } else if (c == '"' || c == "'") {
          quote = c;
        } else if (c == '>') {
          break;
        }
        j++;
      }
      var inner = s.substring(lt + 1, j < n ? j : n).trim();
      i = j + 1;
      var isEmpty = false;
      if (inner.endsWith('/')) {
        isEmpty = true;
        inner = inner.substring(0, inner.length - 1);
      }
      final nm = _nameRe.firstMatch(inner);
      if (nm == null) continue;
      final name = nm.group(0)!;
      final attrs = <String, String>{};
      for (final am in _attrRe.allMatches(inner.substring(name.length))) {
        attrs[am.group(1)!] = _decodeEntities(am.group(2) ?? am.group(3) ?? '');
      }
      out.add(_XmlEvent.elementNode(name, attrs, isEmpty));
    }
    return out;
  }

  static final RegExp _entityRe = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);');

  static String _decodeEntities(String s) {
    if (!s.contains('&')) return s;
    return s.replaceAllMapped(_entityRe, (m) {
      final e = m.group(1)!;
      switch (e) {
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'amp':
          return '&';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      if (e.startsWith('#x')) {
        final cp = int.tryParse(e.substring(2), radix: 16);
        return cp != null ? String.fromCharCode(cp) : m.group(0)!;
      }
      if (e.startsWith('#')) {
        final cp = int.tryParse(e.substring(1));
        return cp != null ? String.fromCharCode(cp) : m.group(0)!;
      }
      return m.group(0)!;
    });
  }

  static const String _sampleMusicXml = r'''<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work>
    <work-title>Koriko Morning Waltz</work-title>
  </work>
  <part-list>
    <score-part id="P1">
      <part-name>Piano</part-name>
    </score-part>
  </part-list>
  <part id="P1">
    <measure number="1">
      <attributes>
        <divisions>2</divisions>
        <key>
          <fifths>1</fifths>
          <mode>major</mode>
        </key>
        <time>
          <beats>3</beats>
          <beat-type>4</beat-type>
        </time>
        <staves>2</staves>
      </attributes>
      <direction placement="above">
        <direction-type>
          <metronome>
            <beat-unit>quarter</beat-unit>
            <per-minute>104</per-minute>
          </metronome>
        </direction-type>
        <sound tempo="104"/>
      </direction>
      <harmony>
        <root><root-step>G</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>G</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>D</step><octave>5</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>D</step><octave>3</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="2">
      <harmony>
        <root><root-step>D</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>F</step><alter>1</alter><octave>5</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>E</step><octave>5</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>D</step><octave>5</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>C</step><octave>5</octave></pitch>
        <duration>2</duration>
        <tie type="start"/>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>D</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>A</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>F</step><alter>1</alter><octave>3</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="3">
      <harmony>
        <root><root-step>C</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>C</step><octave>5</octave></pitch>
        <duration>2</duration>
        <tie type="stop"/>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <rest/>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>C</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>E</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="4">
      <harmony>
        <root><root-step>G</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>A</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>A</step><octave>4</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>D</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>G</step><octave>3</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
  </part>
</score-partwise>''';
}

class _XmlEvent {
  static const int element = 0;
  static const int text = 1;
  static const int elementEnd = 2;

  final int type;
  final String name;
  final Map<String, String> attrs;
  final bool isEmpty;
  final String data;

  const _XmlEvent._(this.type, this.name, this.attrs, this.isEmpty, this.data);

  factory _XmlEvent.elementNode(
          String name, Map<String, String> attrs, bool isEmpty) =>
      _XmlEvent._(element, name, attrs, isEmpty, '');
  factory _XmlEvent.textNode(String data) =>
      _XmlEvent._(text, '', const {}, false, data);
  factory _XmlEvent.endNode(String name) =>
      _XmlEvent._(elementEnd, name, const {}, false, '');
}
