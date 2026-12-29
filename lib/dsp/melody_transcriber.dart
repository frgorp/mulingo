import 'dart:math' as math;

import '../core/music_theory.dart';

/// 100% offline pure-Dart Melody Transcriber (port of `scripts/core/melody_transcriber.gd`).
///
/// Turns raw microphone pitch frames (or MIDI keyboard notes) into Songbook-ready sheet music:
///  1. Pitch-change hysteresis (>= 0.72 semitones sustained >= 2 frames)
///  2. RMS re-articulation onset detection (splits repeated same-pitch notes like C4 -> C4)
///  3. Glitch & vocal glide filtering (drops ultra-short blips < 0.10s)
///  4. Trimmed-median pitch snap inside each segment -> MIDI integer clamped to [36, 86]
///  5. Rhythm quantization (0.5 / 1.0 / 1.5 / 2.0 / 3.0 / 4.0 beats) + rests (>= 0.5 beat)
///  6. Key signature detection across C, G, D, A, F, Bb, Eb, Am, Em, Dm
///  7. Diatonic per-bar chord harmonization (auto-powers Two-Hand Piano LH)
///
/// Stateful recorder API: [start] -> [feedPitch] / [feedMidiNote] -> [stop] -> [buildSongDict].
class MelodyTranscriber {
  static const int minMidi = 36;
  static const int maxMidi = 86;

  static const double pitchShiftSemitones = 0.72;
  static const int pitchShiftConfirmFrames = 2;
  static const double minNoteSec = 0.10;

  static const double rmsDipRatio = 0.58;
  static const double rmsRiseRatio = 1.45;
  static const double rmsMinPeak = 0.04;
  static const double rmsMinRiseDelta = 0.025;
  static const double rmsReattackPeakFloor = 0.48;
  static const double minRearticSegSec = 0.12;

  static const double minRestBeats = 0.5;
  static const List<double> noteValuesEighth = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
  static const List<double> noteValuesQuarter = [1.0, 2.0, 3.0, 4.0];
  static const List<double> restValues = [4.0, 3.0, 2.0, 1.5, 1.0, 0.5];

  static const List<int> majorScalePcs = [0, 2, 4, 5, 7, 9, 11];
  static const List<int> minorScalePcs = [0, 2, 3, 5, 7, 8, 10];

  static const List<Map<String, dynamic>> keyCandidates = [
    {'key_signature': 'C', 'root_pc': 0, 'is_minor': false, 'prefer_flats': false, 'acc_count': 0, 'label': 'C Major'},
    {'key_signature': 'G', 'root_pc': 7, 'is_minor': false, 'prefer_flats': false, 'acc_count': 1, 'label': 'G Major'},
    {'key_signature': 'D', 'root_pc': 2, 'is_minor': false, 'prefer_flats': false, 'acc_count': 2, 'label': 'D Major'},
    {'key_signature': 'A', 'root_pc': 9, 'is_minor': false, 'prefer_flats': false, 'acc_count': 3, 'label': 'A Major'},
    {'key_signature': 'F', 'root_pc': 5, 'is_minor': false, 'prefer_flats': true, 'acc_count': 1, 'label': 'F Major'},
    {'key_signature': 'Bb', 'root_pc': 10, 'is_minor': false, 'prefer_flats': true, 'acc_count': 2, 'label': 'Bb Major'},
    {'key_signature': 'Eb', 'root_pc': 3, 'is_minor': false, 'prefer_flats': true, 'acc_count': 3, 'label': 'Eb Major'},
    {'key_signature': 'Am', 'root_pc': 9, 'is_minor': true, 'prefer_flats': false, 'acc_count': 0, 'label': 'A Minor'},
    {'key_signature': 'Em', 'root_pc': 4, 'is_minor': true, 'prefer_flats': false, 'acc_count': 1, 'label': 'E Minor'},
    {'key_signature': 'Dm', 'root_pc': 2, 'is_minor': true, 'prefer_flats': true, 'acc_count': 1, 'label': 'D Minor'},
  ];

  static const List<String> sharpRootNames = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
  static const List<String> flatRootNames = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];

  static final math.Random _rng = math.Random();

  // ===========================================================================
  // STATEFUL RECORDER API
  // ===========================================================================

  final List<Map<String, dynamic>> _frames = [];
  double _bpm = 96.0;
  String _timeSignature = '4/4';
  double _quantizeStep = 0.5;
  double _clock = 0.0;
  bool _recording = false;
  int _lastMidiFed = -1;
  Map<String, dynamic> _lastResult = const {};

  bool get isRecording => _recording;
  double get bpm => _bpm;
  double get elapsedSec => _clock;
  int get frameCount => _frames.length;
  List<Map<String, dynamic>> get frames => List.unmodifiable(_frames);

  /// Last [stop] / [transcribe] result (`{ok, message, song, note_count, key_signature}`).
  Map<String, dynamic> get lastResult => _lastResult;

  /// Begins a fresh recording at [bpm] (clamped to 40..220).
  void start(double bpm, {String timeSignature = '4/4', double quantizeStep = 0.5}) {
    _frames.clear();
    _bpm = bpm.clamp(40.0, 220.0).toDouble();
    _timeSignature = normalizeTimeSignature(timeSignature);
    _quantizeStep = quantizeStep;
    _clock = 0.0;
    _lastMidiFed = -1;
    _lastResult = const {};
    _recording = true;
  }

  /// Feeds one MicPitchEngine/YIN info map lasting [dt] seconds.
  void feedPitch(Map<String, dynamic> info, double dt) {
    if (!_recording) return;
    final mf = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final det = info['detected'] == true && mf >= 0.0;
    final rms = (info['rms'] as num?)?.toDouble() ?? (det ? 0.16 : 0.0);
    _frames.add({'t': _clock, 'detected': det, 'midi_float': det ? mf : -1.0, 'rms': rms});
    _clock += math.max(0.0, dt);
    _lastMidiFed = det ? mf.round() : -1;
  }

  /// Feeds a held MIDI note (or `midi < 0` for silence) lasting [dt] seconds.
  /// Pass [onset] = true on a fresh key strike so repeated same-pitch notes split cleanly.
  void feedMidiNote(int midi, double dt, {bool onset = false, int velocity = 100}) {
    if (!_recording) return;
    final det = midi >= 0;
    if (det && onset && _lastMidiFed == midi && _frames.isNotEmpty) {
      // Re-strike of the same key: turn the previous frame into a 1-frame release gap.
      final prev = _frames.last;
      prev['detected'] = false;
      prev['midi_float'] = -1.0;
      prev['rms'] = 0.0;
    }
    final rms = det ? (0.08 + 0.17 * (velocity.clamp(1, 127) / 127.0)) : 0.0;
    _frames.add({'t': _clock, 'detected': det, 'midi_float': det ? midi.toDouble() : -1.0, 'rms': rms});
    _clock += math.max(0.0, dt);
    _lastMidiFed = det ? midi : -1;
  }

  /// Stops recording and transcribes the captured frames.
  Map<String, dynamic> stop({String title = 'My Recorded Melody'}) {
    _recording = false;
    _lastResult = transcribeFrames(_frames,
        bpm: _bpm, timeSignature: _timeSignature, title: title, quantizeStep: _quantizeStep);
    return _lastResult;
  }

  /// Builds a Songbook-ready song map from the captured frames (empty map when no notes).
  Map<String, dynamic> buildSongDict(String title, String instrumentId) {
    final res = transcribeFrames(_frames,
        bpm: _bpm, timeSignature: _timeSignature, title: title, quantizeStep: _quantizeStep);
    _lastResult = res;
    if (res['ok'] != true) return {};
    final song = Map<String, dynamic>.from(res['song'] as Map);
    if (instrumentId.isNotEmpty) song['recommended_inst'] = instrumentId;
    return song;
  }

  // ===========================================================================
  // 1. FULL PIPELINE: FRAMES -> QUANTIZED, KEY-DETECTED, HARMONIZED SONG
  // ===========================================================================

  static Map<String, dynamic> _fail(String msg) =>
      {'ok': false, 'message': msg, 'song': <String, dynamic>{}, 'note_count': 0, 'key_signature': 'C'};

  static Map<String, dynamic> transcribeFrames(
    List<Map<String, dynamic>> frames, {
    double bpm = 96.0,
    String timeSignature = '4/4',
    String title = 'My Recorded Melody',
    double quantizeStep = 0.5,
  }) {
    if (frames.isEmpty) {
      return _fail('No audio frames captured yet. Tap Record and hum, sing, or play a melody!');
    }
    final clean = _normalizeAndSortFrames(frames);
    final frameDt = _estimateFrameDt(clean);
    final segments = _segmentFrames(clean, frameDt);
    if (segments.isEmpty) {
      return _fail('No steady melody notes heard yet — try singing or playing a bit louder and clearer!');
    }

    final safeBpm = bpm.clamp(40.0, 220.0).toDouble();
    final normTs = normalizeTimeSignature(timeSignature);
    final bpb = beatsPerBarFromTs(normTs);
    final step = quantizeStep >= 0.75 ? 1.0 : 0.5;

    final pitched = [for (final s in segments) s.midi];
    final keyInfo = detectKeySignature(pitched);
    final keySig = keyInfo['key_signature'] as String;
    final preferFlats = keyInfo['prefer_flats'] as bool;

    final quantized = _quantizeSegments(segments, safeBpm, step);
    final harmonized = harmonizeNotes(quantized, keyInfo, bpb);

    var noteCount = 0;
    var minM = 999, maxM = -1;
    var hasEighths = false;
    for (final ev in harmonized) {
      final m = (ev['midi'] as num?)?.toInt() ?? -1;
      if (ev['is_rest'] != true && m >= 0) {
        noteCount++;
        minM = math.min(minM, m);
        maxM = math.max(maxM, m);
        if (((ev['beats'] as num?)?.toDouble() ?? 1.0) <= 0.55) hasEighths = true;
      }
    }
    if (noteCount <= 0) {
      return _fail('Could not extract musical notes from recording — try holding each note a little longer.');
    }

    final span = maxM >= minM ? math.max(0, maxM - minM) : 0;
    var level = 1;
    if (span >= 13 || (hasEighths && span >= 9)) {
      level = 3;
    } else if (hasEighths || span >= 8) {
      level = 2;
    }

    var cleanTitle = title.trim();
    if (cleanTitle.isEmpty) cleanTitle = 'My Recorded Melody';
    final keyLabel = getKeyDisplayName(keySig);
    final sid = 'recorded_${DateTime.now().millisecondsSinceEpoch ~/ 1000}_${_rng.nextInt(99999)}';
    final bpmInt = safeBpm.round().clamp(40, 220);

    final song = <String, dynamic>{
      'id': sid,
      'title': cleanTitle,
      'culture': 'My Recorded Melody',
      'region': 'imported',
      'level': level,
      'bpm': bpmInt,
      'beats_per_bar': bpb,
      'key_signature': keySig,
      'time_signature': normTs,
      'prefer_flats': preferFlats,
      'groove': bpb == 3 ? 'ballad_pulse' : 'pop_four',
      'scale_tag': 'Recorded Melody ($keyLabel · $normTs)',
      'recommended_inst': MusicTheory.instrumentPiano,
      'story': 'Recorded directly in Mulingo and auto-transcribed into playable sheet music with harmonies!',
      'notes': harmonized,
      'source_type': 'recorded',
    };
    return {
      'ok': true,
      'message': '$noteCount notes · Key $keyLabel · $normTs',
      'song': song,
      'note_count': noteCount,
      'key_signature': keySig,
    };
  }

  // ===========================================================================
  // 2. KEY SIGNATURE DETECTION
  // ===========================================================================

  static Map<String, dynamic> detectKeySignature(List<int> midis) {
    final valid = [for (final m in midis) if (m >= 0) m];
    if (valid.isEmpty) {
      return {'key_signature': 'C', 'prefer_flats': false, 'root_pc': 0, 'is_minor': false};
    }
    final firstPc = MusicTheory.posMod(valid.first, 12);
    final lastPc = MusicTheory.posMod(valid.last, 12);

    var bestScore = -1.0e9;
    var best = keyCandidates.first;
    for (final cand in keyCandidates) {
      final rootPc = cand['root_pc'] as int;
      final isMinor = cand['is_minor'] as bool;
      final accCount = cand['acc_count'] as int;
      final scalePcs = isMinor ? minorScalePcs : majorScalePcs;
      final thirdIv = isMinor ? 3 : 4;

      var score = 0.0;
      for (final m in valid) {
        final rel = MusicTheory.posMod(m - rootPc, 12);
        if (scalePcs.contains(rel)) {
          score += 2.0;
          if (rel == 0) {
            score += 0.55;
          } else if (rel == 7) {
            score += 0.30;
          } else if (rel == thirdIv) {
            score += 0.25;
          }
        } else if (isMinor && rel == 11) {
          score += 0.45; // Harmonic minor raised leading tone
        } else {
          score -= 2.6;
        }
      }

      final lastRel = MusicTheory.posMod(lastPc - rootPc, 12);
      if (lastRel == 0) {
        score += 3.8;
      } else if (lastRel == 7) {
        score += 1.0;
      } else if (lastRel == thirdIv) {
        score += 0.6;
      }
      final firstRel = MusicTheory.posMod(firstPc - rootPc, 12);
      if (firstRel == 0) {
        score += 2.0;
      } else if (firstRel == 7) {
        score += 0.9;
      } else if (firstRel == thirdIv) {
        score += 0.7;
      }

      score -= 0.12 * accCount;
      if (!isMinor) score += 0.04;

      if (score > bestScore) {
        bestScore = score;
        best = cand;
      }
    }
    return {
      'key_signature': best['key_signature'],
      'prefer_flats': best['prefer_flats'],
      'root_pc': best['root_pc'],
      'is_minor': best['is_minor'],
    };
  }

  static String getKeyDisplayName(String keySig) {
    for (final cand in keyCandidates) {
      if (cand['key_signature'] == keySig) return cand['label'] as String;
    }
    final ks = MusicTheory.getKeySignatureInfo(keySig);
    final lbl = (ks['label'] ?? keySig).toString();
    final parenIdx = lbl.indexOf(' (');
    if (parenIdx > 0) return lbl.substring(0, parenIdx);
    return keySig;
  }

  // ===========================================================================
  // 3. DIATONIC PER-BAR CHORD HARMONIZER
  // ===========================================================================

  static List<Map<String, dynamic>> harmonizeNotes(
    List<Map<String, dynamic>> notes,
    Map<String, dynamic> keyInfo, [
    int beatsPerBar = 4,
  ]) {
    final out = <Map<String, dynamic>>[];
    if (notes.isEmpty) return out;

    final safeBpb = math.max(2, beatsPerBar);
    final rootPc = MusicTheory.posMod((keyInfo['root_pc'] as num?)?.toInt() ?? 0, 12);
    final isMinor = keyInfo['is_minor'] == true;
    final preferFlats = keyInfo['prefer_flats'] == true;
    final palette = _buildDiatonicChordPalette(rootPc, isMinor, preferFlats);
    final tonicSymbol = palette.first.symbol;

    final barNotes = <int, List<_BarNote>>{};
    var maxBar = 0;
    var beatCursor = 0.0;

    for (final raw in notes) {
      final item = Map<String, dynamic>.from(raw);
      final eb = item.containsKey('beat') ? (item['beat'] as num).toDouble() : beatCursor;
      final dur = math.max(0.25, ((item['beats'] ?? item['dur'] ?? 1.0) as num).toDouble());
      final isRest = item['is_rest'] == true || ((item['midi'] as num?)?.toInt() ?? -1) < 0;
      item['beat'] = eb;
      item['beats'] = dur;
      item['is_rest'] = isRest;
      if (isRest) item['midi'] = -1;

      final barIdx = (math.max(0.0, eb + 0.001) / safeBpb).floor();
      maxBar = math.max(maxBar, barIdx);
      if (!isRest) {
        barNotes.putIfAbsent(barIdx, () => []).add(_BarNote(
            MusicTheory.posMod((item['midi'] as num).toInt(), 12), eb - barIdx * safeBpb, dur));
      }
      out.add(item);
      beatCursor = eb + dur;
    }

    final barChords = <int, String>{};
    var prevChord = '';
    for (var b = 0; b <= maxBar; b++) {
      final items = barNotes[b];
      if (items == null) {
        final fb = prevChord.isEmpty ? tonicSymbol : prevChord;
        barChords[b] = fb;
        prevChord = fb;
        continue;
      }
      var bestCh = tonicSymbol;
      var bestSc = -1.0e9;
      final isEdge = b == 0 || b == maxBar;
      for (final ch in palette) {
        var sc = ch.primary ? 0.45 : 0.0;
        var matchesAny = false;
        for (final bn in items) {
          final lb = bn.localBeat;
          final posW = lb < 0.25 ? 1.6 : ((lb - lb.roundToDouble()).abs() < 0.1 ? 1.2 : 0.85);
          final w = posW * math.max(0.5, bn.beats);
          if (bn.pc == ch.pcs[0]) {
            sc += 2.4 * w;
            matchesAny = true;
          } else if (bn.pc == ch.pcs[1]) {
            sc += 2.1 * w;
            matchesAny = true;
          } else if (bn.pc == ch.pcs[2]) {
            sc += 1.9 * w;
            matchesAny = true;
          } else {
            sc -= 0.45 * w;
          }
        }
        if (isEdge && ch.tonic && matchesAny) sc += 1.25;
        if (!isEdge && ch.symbol == prevChord) sc -= 0.25;
        if (sc > bestSc) {
          bestSc = sc;
          bestCh = ch.symbol;
        }
      }
      barChords[b] = bestCh;
      prevChord = bestCh;
    }

    for (final ev in out) {
      final eb2 = (ev['beat'] as num?)?.toDouble() ?? 0.0;
      final bIdx = (math.max(0.0, eb2 + 0.001) / safeBpb).floor();
      ev['chord'] = barChords[bIdx] ?? tonicSymbol;
    }
    return out;
  }

  static List<_ChordDef> _buildDiatonicChordPalette(int rootPc, bool isMinor, bool preferFlats) {
    final names = preferFlats ? flatRootNames : sharpRootNames;
    // (interval, minor, primary, tonic)
    final specs = isMinor
        ? const [
            [0, true, true, true],
            [3, false, true, false],
            [5, true, true, false],
            [7, true, false, false],
            [7, false, true, false],
            [8, false, true, false],
            [10, false, true, false],
          ]
        : const [
            [0, false, true, true],
            [2, true, false, false],
            [4, true, false, false],
            [5, false, true, false],
            [7, false, true, false],
            [9, true, true, false],
          ];
    return [
      for (final sp in specs)
        () {
          final cr = MusicTheory.posMod(rootPc + (sp[0] as int), 12);
          final isM = sp[1] as bool;
          return _ChordDef(
            names[cr] + (isM ? 'm' : ''),
            [cr, MusicTheory.posMod(cr + (isM ? 3 : 4), 12), MusicTheory.posMod(cr + 7, 12)],
            sp[2] as bool,
            sp[3] as bool,
          );
        }(),
    ];
  }

  // ===========================================================================
  // 4. OCTAVE TRANSPOSER (PRESERVES RESTS, CLAMPS TO [36, 86])
  // ===========================================================================

  static Map<String, dynamic> transposeSongOctaves(Map<String, dynamic> song, int octaves) {
    final out = _deepCopy(song) as Map<String, dynamic>;
    if (octaves == 0) return out;
    final shift = octaves * 12;
    List<dynamic> shiftList(List<dynamic> raw) => [
          for (final rn in raw)
            () {
              final n = Map<String, dynamic>.from(rn as Map);
              final isRest = n['is_rest'] == true || ((n['midi'] as num?)?.toInt() ?? -1) < 0;
              if (isRest) {
                n['midi'] = -1;
                n['is_rest'] = true;
              } else {
                n['midi'] = ((n['midi'] as num).toInt() + shift).clamp(minMidi, maxMidi);
                if (n['midis'] is List) {
                  n['midis'] = <int>[
                    for (final m in n['midis'] as List) ((m as num).toInt() + shift).clamp(minMidi, maxMidi)
                  ];
                }
              }
              return n;
            }(),
        ];
    if (out['notes'] is List) out['notes'] = shiftList(out['notes'] as List);
    if (out['lh_notes'] is List) out['lh_notes'] = shiftList(out['lh_notes'] as List);
    return out;
  }

  /// Normalizes a recorded song into the `user://imported_songs.json` record schema.
  static Map<String, dynamic> buildImportRecord(Map<String, dynamic> song) {
    var cleanTitle = (song['title'] ?? 'My Recorded Melody').toString().trim();
    if (cleanTitle.isEmpty) cleanTitle = 'My Recorded Melody';
    var sid = (song['id'] ?? '').toString().trim();
    if (sid.isEmpty) {
      sid = 'recorded_${DateTime.now().millisecondsSinceEpoch ~/ 1000}_${_rng.nextInt(99999)}';
    }
    final cleanNotes = <Map<String, dynamic>>[];
    var beatCursor = 0.0;
    for (final rn in (song['notes'] as List? ?? const [])) {
      final n = rn as Map;
      final eb = n.containsKey('beat') ? (n['beat'] as num).toDouble() : beatCursor;
      final dur = math.max(0.25, ((n['beats'] ?? 1.0) as num).toDouble());
      final isRest = n['is_rest'] == true || ((n['midi'] as num?)?.toInt() ?? -1) < 0;
      final entry = <String, dynamic>{
        'beat': eb,
        'midi': isRest ? -1 : ((n['midi'] as num?)?.toInt() ?? 60).clamp(minMidi, maxMidi),
        'beats': dur,
        'chord': (n['chord'] ?? 'C').toString(),
        'is_rest': isRest,
      };
      if (!isRest && n['tied_to_next'] == true) entry['tied_to_next'] = true;
      cleanNotes.add(entry);
      beatCursor = eb + dur;
    }
    final keySig = (song['key_signature'] ?? 'C').toString();
    final timeSig = normalizeTimeSignature((song['time_signature'] ?? '4/4').toString());
    final bpb = math.max(2, (song['beats_per_bar'] as num?)?.toInt() ?? beatsPerBarFromTs(timeSig));
    final ks = MusicTheory.getKeySignatureInfo(keySig);
    return {
      'id': sid,
      'title': cleanTitle,
      'culture': (song['culture'] ?? 'My Recorded Melody').toString(),
      'region': 'imported',
      'level': ((song['level'] as num?)?.toInt() ?? 2).clamp(1, 4),
      'bpm': ((song['bpm'] as num?)?.toInt() ?? 96).clamp(40, 220),
      'beats_per_bar': bpb,
      'key_signature': keySig,
      'time_signature': timeSig,
      'prefer_flats': song['prefer_flats'] ?? (ks['prefer_flats'] == true),
      'groove': (song['groove'] ?? (bpb == 3 ? 'ballad_pulse' : 'pop_four')).toString(),
      'scale_tag': (song['scale_tag'] ?? 'Recorded Melody (${getKeyDisplayName(keySig)} · $timeSig)').toString(),
      'recommended_inst': (song['recommended_inst'] ?? MusicTheory.instrumentPiano).toString(),
      'story': (song['story'] ?? 'Recorded directly in Mulingo and auto-transcribed into sheet music!').toString(),
      'notes': cleanNotes,
      'source_type': 'recorded',
      'imported': true,
    };
  }

  // ===========================================================================
  // 5. BUILT-IN 20Hz REALISTIC SAMPLE HUM (QUIET-ROOM DEMO & TESTS)
  // ===========================================================================

  /// Deterministic 20Hz simulated hummed 4-bar G Major melody (4/4) with vibrato, a
  /// repeated G4 -> G4 split via RMS dip, a 1-frame glide blip, and a 1-beat breath rest.
  static List<Map<String, dynamic>> buildSampleRecordingFrames([double bpm = 96.0]) {
    final safeBpm = bpm.clamp(40.0, 220.0).toDouble();
    final secPerBeat = 60.0 / safeBpm;
    const dt = 0.05;
    const phrase = [
      [0.0, 1.0, 67, true],
      [1.0, 2.0, 67, false],
      [2.0, 2.5, 71, false],
      [2.5, 3.0, 74, false],
      [3.0, 4.0, 71, false],
      [4.0, 5.0, 72, false],
      [5.0, 6.0, 76, false],
      [6.0, 8.0, 72, false],
      [8.0, 9.0, 74, false],
      [9.0, 9.5, 69, false],
      [9.5, 10.0, 66, false],
      [10.0, 11.0, 69, false],
      [12.0, 13.0, 71, false],
      [13.0, 14.0, 69, false],
      [14.0, 16.0, 67, false],
    ];
    final numFrames = (16.0 * secPerBeat / dt).round();
    final restMidFrame = (11.5 * secPerBeat / dt).round();
    final glideFrame = math.max(2, (2.0 * secPerBeat / dt).round() - 1);
    final frames = <Map<String, dynamic>>[];
    const tau = 2.0 * math.pi;

    for (var i = 0; i < numFrames; i++) {
      final t = i * dt;
      final beatPos = t / secPerBeat;
      List<Object>? active;
      for (final item in phrase) {
        if (beatPos >= (item[0] as double) - 0.001 && beatPos < (item[1] as double) - 0.001) {
          active = item;
          break;
        }
      }
      if (active == null) {
        frames.add(i == restMidFrame
            ? {'t': t, 'detected': true, 'midi_float': 62.3, 'rms': 0.05}
            : {'t': t, 'detected': false, 'midi_float': -1.0, 'rms': 0.004});
        continue;
      }
      final b0 = active[0] as double;
      final b1 = active[1] as double;
      final localB = beatPos - b0;
      final noteLenB = math.max(0.1, b1 - b0);
      final vibrato = 0.08 * math.sin(t * tau * 5.2) + 0.03 * math.cos(t * tau * 2.1);
      var midiF = (active[2] as int) + vibrato;
      var rmsVal = 0.21 + 0.015 * math.sin(t * tau * 3.0);
      if ((active[3] as bool) && localB >= noteLenB - (2.0 * dt / secPerBeat) - 0.01) {
        rmsVal = 0.042;
      }
      if (i == glideFrame) midiF = 69.1;
      frames.add({'t': t, 'detected': true, 'midi_float': midiF, 'rms': rmsVal});
    }
    return frames;
  }

  // ===========================================================================
  // INTERNAL SEGMENTATION, QUANTIZATION & MATH HELPERS
  // ===========================================================================

  static List<_Frame> _normalizeAndSortFrames(List<Map<String, dynamic>> frames) {
    final clean = <_Frame>[];
    for (var i = 0; i < frames.length; i++) {
      final d = frames[i];
      final t = (d['t'] as num?)?.toDouble() ?? i * 0.05;
      var det = d['detected'] == true;
      final mf = (d['midi_float'] as num?)?.toDouble() ?? -1.0;
      if (mf < 0.0) det = false;
      final rms = math.max(0.0, (d['rms'] as num?)?.toDouble() ?? (det ? 0.16 : 0.0));
      clean.add(_Frame(t, det, mf, rms, i));
    }
    clean.sort((a, b) {
      if ((a.t - b.t).abs() > 0.00001) return a.t.compareTo(b.t);
      return a.ord.compareTo(b.ord);
    });
    return clean;
  }

  static double _estimateFrameDt(List<_Frame> frames) {
    if (frames.length < 2) return 0.05;
    final dts = <double>[];
    for (var i = 1; i < frames.length; i++) {
      final d = frames[i].t - frames[i - 1].t;
      if (d > 0.005 && d <= 0.20) dts.add(d);
    }
    if (dts.isEmpty) return 0.05;
    dts.sort();
    return dts[dts.length ~/ 2].clamp(0.02, 0.10).toDouble();
  }

  static List<_Segment> _segmentFrames(List<_Frame> frames, double frameDt) {
    final segments = <_Segment>[];
    final cur = <_Frame>[];
    final curP = <double>[];
    final pending = <_Frame>[];
    var segPeak = 0.0;
    var dipArmed = false;
    var dipMin = 999.0;
    var lastVoicedT = -1.0;
    final maxGap = math.max(frameDt * 3.2, 0.22);

    void resetCur() {
      cur.clear();
      curP.clear();
      pending.clear();
      segPeak = 0.0;
      dipArmed = false;
      dipMin = 999.0;
    }

    for (final f in frames) {
      if (!f.detected) {
        if (cur.isNotEmpty) {
          _flushActiveSegment(segments, cur, curP, pending, frameDt);
          resetCur();
        }
        continue;
      }
      if (cur.isNotEmpty && lastVoicedT >= 0.0 && (f.t - lastVoicedT) > maxGap) {
        _flushActiveSegment(segments, cur, curP, pending, frameDt);
        resetCur();
      }
      lastVoicedT = f.t;

      if (cur.isEmpty) {
        cur.add(f);
        curP.add(f.midiFloat);
        segPeak = f.rms;
        dipArmed = false;
        dipMin = f.rms;
        continue;
      }

      final center = _trimmedMedian(curP);
      final pitchDiff = (f.midiFloat - center).abs();

      // A. Pitch-change hysteresis
      if (pitchDiff >= pitchShiftSemitones) {
        if (pending.isEmpty) {
          pending.add(f);
        } else if ((f.midiFloat - pending.first.midiFloat).abs() < pitchShiftSemitones) {
          pending.add(f);
          if (pending.length >= pitchShiftConfirmFrames) {
            _commitSegment(segments, cur, curP, pending.first.t);
            cur.clear();
            curP.clear();
            segPeak = 0.0;
            for (final pf in pending) {
              cur.add(pf);
              curP.add(pf.midiFloat);
              segPeak = math.max(segPeak, pf.rms);
            }
            pending.clear();
            dipArmed = false;
            dipMin = segPeak;
          }
        } else {
          pending
            ..clear()
            ..add(f);
        }
        continue;
      }
      if (pending.isNotEmpty) pending.clear();

      // B. RMS re-articulation onset detection
      final segDur = f.t - cur.first.t;
      if (dipArmed && segDur >= minRearticSegSec && cur.length >= 2) {
        final roseEnough = f.rms >= dipMin * rmsRiseRatio &&
            (f.rms - dipMin) >= rmsMinRiseDelta &&
            f.rms >= segPeak * rmsReattackPeakFloor;
        if (roseEnough) {
          _commitSegment(segments, cur, curP, f.t);
          cur
            ..clear()
            ..add(f);
          curP
            ..clear()
            ..add(f.midiFloat);
          segPeak = f.rms;
          dipArmed = false;
          dipMin = f.rms;
          continue;
        }
      }

      cur.add(f);
      curP.add(f.midiFloat);
      if (f.rms > segPeak) {
        segPeak = f.rms;
        dipArmed = false;
        dipMin = f.rms;
      } else if (segPeak >= rmsMinPeak && f.rms <= segPeak * rmsDipRatio) {
        if (!dipArmed) {
          dipArmed = true;
          dipMin = f.rms;
        } else {
          dipMin = math.min(dipMin, f.rms);
        }
      } else if (dipArmed) {
        dipMin = math.min(dipMin, f.rms);
      }
    }
    if (cur.isNotEmpty) _flushActiveSegment(segments, cur, curP, pending, frameDt);
    return segments;
  }

  static void _flushActiveSegment(List<_Segment> segments, List<_Frame> cur, List<double> curP,
      List<_Frame> pending, double frameDt) {
    if (pending.length >= pitchShiftConfirmFrames) {
      _commitSegment(segments, cur, curP, pending.first.t);
      _commitSegment(segments, pending, [for (final p in pending) p.midiFloat], pending.last.t + frameDt);
    } else {
      _commitSegment(segments, cur, curP, cur.last.t + frameDt);
    }
  }

  static void _commitSegment(List<_Segment> segments, List<_Frame> seg, List<double> pitches, double endT) {
    if (seg.isEmpty || pitches.isEmpty) return;
    final startT = seg.first.t;
    final dur = endT - startT;
    if (dur + 0.001 < minNoteSec) return; // glitch/glide filter
    final midi = _trimmedMedian(pitches).round().clamp(minMidi, maxMidi);
    segments.add(_Segment(startT, endT, midi));
  }

  static double _trimmedMedian(List<double> values) {
    if (values.isEmpty) return 60.0;
    var sorted = List<double>.from(values)..sort();
    var n = sorted.length;
    if (n >= 5) {
      final trim = (n * 0.15).floor();
      if (trim > 0 && n - 2 * trim >= 1) {
        sorted = sorted.sublist(trim, n - trim);
        n = sorted.length;
      }
    }
    final mid = n ~/ 2;
    if (n % 2 == 1) return sorted[mid];
    return 0.5 * (sorted[mid - 1] + sorted[mid]);
  }

  static List<Map<String, dynamic>> _quantizeSegments(List<_Segment> segments, double bpm, double step) {
    final out = <Map<String, dynamic>>[];
    if (segments.isEmpty) return out;
    final secPerBeat = 60.0 / math.max(40.0, bpm);
    final t0 = segments.first.startT;
    final allowed = step >= 0.75 ? noteValuesQuarter : noteValuesEighth;

    final qStarts = <double>[];
    final rawDurs = <double>[];
    final rawGaps = <double>[];
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final sBeat = (seg.startT - t0) / secPerBeat;
      final eBeat = (seg.endT - t0) / secPerBeat;
      qStarts.add(math.max(0.0, (sBeat / step).roundToDouble() * step));
      rawDurs.add(math.max(step * 0.5, eBeat - sBeat));
      rawGaps.add(i + 1 < segments.length
          ? math.max(0.0, (segments[i + 1].startT - seg.endT) / secPerBeat)
          : 0.0);
    }

    var cursor = 0.0;
    for (var i = 0; i < segments.length; i++) {
      final midi = segments[i].midi;
      var startB = math.max(cursor, qStarts[i]);
      final preGap = startB - cursor;
      if (preGap >= minRestBeats - 0.001) {
        cursor = _appendRests(out, cursor, preGap, step);
      } else if (preGap > 0.001) {
        startB = cursor;
      }

      if (i + 1 < segments.length) {
        final nextQs = math.max(startB + step, qStarts[i + 1]);
        final slot = nextQs - startB;
        if (rawGaps[i] >= minRestBeats - 0.02 && slot >= step + minRestBeats) {
          final maxNoteDur = math.max(step, slot - minRestBeats);
          var chosen = _snapDuration(math.min(rawDurs[i], maxNoteDur), allowed);
          if (chosen > maxNoteDur + 0.001) chosen = _snapDurationLe(maxNoteDur, allowed, step);
          cursor = _appendPitchedNote(out, startB, chosen, midi, allowed);
          final restLen = nextQs - cursor;
          if (restLen >= minRestBeats - 0.001) cursor = _appendRests(out, cursor, restLen, step);
        } else {
          cursor = _appendPitchedNote(out, startB, slot, midi, allowed);
        }
      } else {
        cursor = _appendPitchedNote(out, startB, _snapDuration(rawDurs[i], allowed), midi, allowed);
      }
    }
    return out;
  }

  static double _appendPitchedNote(
      List<Map<String, dynamic>> out, double startBeat, double totalBeats, int midi, List<double> allowed) {
    var rem = math.max(allowed.first, (totalBeats * 2.0).roundToDouble() * 0.5);
    for (final v in allowed) {
      if ((rem - v).abs() < 0.01) {
        out.add({'beat': startBeat, 'midi': midi, 'beats': v, 'is_rest': false, 'chord': 'C'});
        return startBeat + v;
      }
    }
    // Unusual composite (e.g. 2.5 beats or > 4.0 beats): split with ties.
    var cur = startBeat;
    final parts = <double>[];
    while (rem > 0.01) {
      final chunk = _snapDurationLe(rem, allowed, allowed.first);
      parts.add(chunk);
      rem -= chunk;
      if (rem < allowed.first - 0.01) break;
    }
    for (var idx = 0; idx < parts.length; idx++) {
      final d = parts[idx];
      final entry = <String, dynamic>{'beat': cur, 'midi': midi, 'beats': d, 'is_rest': false, 'chord': 'C'};
      if (idx < parts.length - 1) entry['tied_to_next'] = true;
      out.add(entry);
      cur += d;
    }
    return cur;
  }

  static double _appendRests(List<Map<String, dynamic>> out, double startBeat, double gapBeats, double step) {
    final minUnit = step >= 0.75 ? 1.0 : 0.5;
    var rem = ((gapBeats + 0.01) / minUnit).floorToDouble() * minUnit;
    var cur = startBeat;
    while (rem >= minUnit - 0.01) {
      var picked = minUnit;
      for (final rv in restValues) {
        if (rv >= minUnit - 0.01 && rv <= rem + 0.01) {
          picked = rv;
          break;
        }
      }
      out.add({'beat': cur, 'midi': -1, 'beats': picked, 'is_rest': true, 'chord': 'C'});
      cur += picked;
      rem -= picked;
    }
    return cur;
  }

  static double _snapDuration(double raw, List<double> allowed) {
    var best = allowed.first;
    var bestErr = 1.0e9;
    for (final v in allowed) {
      final err = (raw - v).abs();
      if (err < bestErr) {
        bestErr = err;
        best = v;
      }
    }
    return best;
  }

  static double _snapDurationLe(double maxBeats, List<double> allowed, double fallbackMin) {
    var chosen = fallbackMin;
    for (final v in allowed) {
      if (v <= maxBeats + 0.01) chosen = v;
    }
    return chosen;
  }

  static String normalizeTimeSignature(String ts) {
    final c = ts.trim();
    if (c == '3/4' || c == '2/4' || c == '6/8' || c == '4/4') return c;
    return '4/4';
  }

  static int beatsPerBarFromTs(String ts) {
    if (ts == '3/4') return 3;
    if (ts == '2/4') return 2;
    if (ts == '6/8') return 3;
    return 4;
  }

  static dynamic _deepCopy(dynamic v) {
    if (v is Map) return <String, dynamic>{for (final e in v.entries) e.key.toString(): _deepCopy(e.value)};
    if (v is List) return [for (final e in v) _deepCopy(e)];
    return v;
  }
}

class _Frame {
  const _Frame(this.t, this.detected, this.midiFloat, this.rms, this.ord);
  final double t;
  final bool detected;
  final double midiFloat;
  final double rms;
  final int ord;
}

class _Segment {
  const _Segment(this.startT, this.endT, this.midi);
  final double startT;
  final double endT;
  final int midi;
}

class _BarNote {
  const _BarNote(this.pc, this.localBeat, this.beats);
  final int pc;
  final double localBeat;
  final double beats;
}

class _ChordDef {
  const _ChordDef(this.symbol, this.pcs, this.primary, this.tonic);
  final String symbol;
  final List<int> pcs;
  final bool primary;
  final bool tonic;
}
