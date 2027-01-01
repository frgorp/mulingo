import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/ui_theme.dart';
import '../dsp/melody_transcriber.dart';
import '../services/audio_engine.dart';
import '../services/gemini_omr_client.dart';
import '../services/local_secrets.dart';
import '../services/mic_pitch_engine.dart';
import '../services/sheet_file_importer.dart';
import '../services/sheet_music_scanner.dart';
import '../state/app_state.dart';
import 'staff_widget.dart';
import 'vocal_pitch_lane_widget.dart';

/// A file chosen by the user (or injected by tests) for import.
class PickedSheetFile {
  const PickedSheetFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

/// 3-tab storybook Sheet Music importer:
///
/// 1. **Photo Scanner (OMR)** — offline [SheetMusicScanner] + optional
///    `✨ AI Scan (Gemini)` ([GeminiOmrClient]), note fine-tuning editor.
/// 2. **MusicXML / MIDI File** — [SheetFileImporter] (`.musicxml/.xml/.mxl/.mid`).
/// 3. **Record Melody (Mic)** — [MicPitchEngine] + [MelodyTranscriber] with a
///    `Try Demo Hum` quiet-room fallback.
///
/// [SheetMusicImportDialog.show] resolves to the saved Songbook song map (or
/// `null` when closed).
class SheetMusicImportDialog extends StatefulWidget {
  const SheetMusicImportDialog({
    super.key,
    this.initialTab = tabPhoto,
    this.onSongImported,
    this.onClose,
    this.pickFile,
  });

  static const String tabPhoto = 'photo';
  static const String tabFile = 'file';
  static const String tabRecord = 'record';

  static const double smallMobileBreakpoint = 560.0;
  static const List<int> recBpmOptions = [72, 96, 112, 128];
  static const List<String> recTsOptions = ['4/4', '3/4'];
  static const double recMaxSeconds = 60.0;
  static const List<int> sampleSheetMidis = [64, 64, 65, 67, 67, 65, 64, 62, 60, 60, 62, 64];

  final String initialTab;
  final ValueChanged<Map<String, dynamic>>? onSongImported;
  final VoidCallback? onClose;

  /// Optional file picker override (`kind` is `image` or `sheet`) — used by
  /// tests and platforms without `file_picker`.
  final Future<PickedSheetFile?> Function(String kind)? pickFile;

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    String initialTab = tabPhoto,
  }) {
    return showGeneralDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Import sheet music',
      barrierColor: const Color.fromRGBO(36, 31, 26, 0.50),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (ctx, a1, a2) => SheetMusicImportDialog(
        initialTab: initialTab,
        onSongImported: (song) => Navigator.of(ctx).pop(song),
        onClose: () => Navigator.of(ctx).pop(),
      ),
      transitionBuilder: (ctx, anim, a2, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  /// Normalizes raw song notes into timed preview events
  /// (`beat`, `beats`, `dur`, `midi`, `is_rest`, `chord`, `bar`).
  static List<Map<String, dynamic>> buildPreviewEvents(List<dynamic> raw, int bpb) {
    final out = <Map<String, dynamic>>[];
    double cursor = 0.0;
    final safeBpb = bpb < 2 ? 2 : bpb;
    for (final item in raw) {
      if (item is! Map) continue;
      final n = item;
      final eb = n.containsKey('beat') ? (n['beat'] as num).toDouble() : cursor;
      final dur = ((n['beats'] ?? n['dur'] ?? 1.0) as num).toDouble();
      final midi = (n['midi'] as num?)?.toInt() ?? -1;
      final isRest = n['is_rest'] == true || (midi < 0 && !n.containsKey('midis'));
      final entry = <String, dynamic>{
        'beat': eb,
        'beats': dur,
        'dur': dur,
        'midi': isRest ? -1 : (midi < 0 ? 60 : midi),
        'is_rest': isRest,
        'tied_to_next': !isRest && n['tied_to_next'] == true,
        'chord': '${n['chord'] ?? ''}',
        'bar': (eb < 0 ? 0 : eb) ~/ safeBpb,
      };
      if (!isRest && n['midis'] is List) {
        final ms = <int>[
          for (final m in n['midis'] as List)
            if (m is num && m >= 0) m.toInt(),
        ]..sort();
        if (ms.isNotEmpty) {
          entry['midis'] = ms;
          entry['midi'] = ms.first;
        }
      }
      out.add(entry);
      cursor = eb + dur;
    }
    return out;
  }

  static int countPitched(List<Map<String, dynamic>> events) => events
      .where((e) => e['is_rest'] != true && ((e['midi'] as num?)?.toInt() ?? -1) >= 0)
      .length;

  static String formatBeatsTag(double beats) {
    final r = beats.roundToDouble();
    if ((beats - r).abs() < 0.05) return '${r.toInt()}b';
    return '${beats.toStringAsFixed(1)}b';
  }

  @override
  State<SheetMusicImportDialog> createState() => SheetMusicImportDialogState();
}

class SheetMusicImportDialogState extends State<SheetMusicImportDialog> {
  late String _tab;
  bool _geminiAvailable = false;
  bool _geminiKeyFormOpen = false;
  final TextEditingController _geminiKeyInput = TextEditingController();

  // ---------------- Photo OMR ----------------
  img.Image? _lastImage;
  Uint8List? _previewPng;
  final List<Map<String, dynamic>> _notes = [];
  int _selNote = -1;
  String _clef = 'treble';
  String _keySig = 'C';
  int _bpm = 96;
  final TextEditingController _omrTitle = TextEditingController(text: 'Scanned Melody');
  String _omrStatus = 'Choose a sheet music photo or tap Scan Sample Sheet to try it instantly!';
  Color _omrStatusColor = UITheme.textMuted;
  bool _aiScanning = false;
  int _aiGen = 0;
  final List<Map<String, dynamic>> _omrLh = [];
  String _omrTimeSig = '4/4';
  bool _omrAi = false;

  // ---------------- MusicXML / MIDI ----------------
  Map<String, dynamic> _fileSong = {};
  List<Map<String, dynamic>> _fileRh = [];
  List<Map<String, dynamic>> _fileLh = [];
  final TextEditingController _fileTitle = TextEditingController(text: 'Koriko Morning Waltz');
  String _fileStatus = 'Open a .musicxml / .mxl / .mid file, or try a built-in 2-hand sample!';
  Color _fileStatusColor = UITheme.textMuted;
  bool _filePreviewPlaying = false;
  Timer? _filePreviewTimer;

  // ---------------- Record Melody ----------------
  final TextEditingController _recTitle = TextEditingController(text: 'My Recorded Melody');
  int _recBpm = 96;
  String _recTs = '4/4';
  double _recQuant = 0.5;
  bool _recClick = true;
  int _recState = 0; // 0 idle, 1 count-in, 2 recording
  int _countInLeft = 0;
  List<Map<String, dynamic>> _frames = [];
  Map<String, dynamic> _recorded = {};
  List<Map<String, dynamic>> _recRh = [];
  int _recOct = 0;
  String _recPill = 'Ready · Mic or Demo Hum';
  Color _recPillBg = UITheme.skyTint;
  Color _recPillFg = UITheme.blueShadow;
  String _recStatus = 'Tap Record and hum, sing or play — or Try Demo Hum in a quiet room!';
  Color _recStatusColor = UITheme.textMuted;
  String _heardNote = '—';
  final VocalPitchLaneController _lane = VocalPitchLaneController(toleranceCents: 60);
  StreamSubscription<Map<String, dynamic>>? _micSub;
  Timer? _recUiTimer;
  Timer? _beatTimer;
  final Stopwatch _recClock = Stopwatch();
  bool _recPreviewPlaying = false;
  Timer? _recPreviewTimer;

  // ---------------- Public getters (tests / screens) ----------------
  String get activeTab => _tab;
  List<Map<String, dynamic>> get scannedNotes => [for (final n in _notes) Map.of(n)];
  Map<String, dynamic> get importedFileSong => _fileSong;
  Map<String, dynamic> get recordedSong => _recorded;
  bool get isRecording => _recState != 0;
  bool get geminiAvailable => _geminiAvailable;
  int get fileRhCount => SheetMusicImportDialog.countPitched(_fileRh);
  int get fileLhCount => SheetMusicImportDialog.countPitched(_fileLh);

  @override
  void initState() {
    super.initState();
    _tab = const [
      SheetMusicImportDialog.tabPhoto,
      SheetMusicImportDialog.tabFile,
      SheetMusicImportDialog.tabRecord,
    ].contains(widget.initialTab)
        ? widget.initialTab
        : SheetMusicImportDialog.tabPhoto;
    _refreshGeminiAvailable();
    LocalSecrets.changes.addListener(_onLocalSecretsChanged);
    _lane.configureTargets(const [67], holdSec: 0.65, freeTuner: true);
  }

  void _refreshGeminiAvailable() {
    var avail = false;
    try {
      avail = GeminiOmrClient.isAvailable();
    } catch (_) {
      avail = false;
    }
    _geminiAvailable = avail;
  }

  void _onLocalSecretsChanged() {
    if (!mounted) return;
    setState(_refreshGeminiAvailable);
  }

  @override
  void dispose() {
    _aiGen++;
    LocalSecrets.changes.removeListener(_onLocalSecretsChanged);
    _stopRecordingInternal(stopMic: true);
    _filePreviewTimer?.cancel();
    _recPreviewTimer?.cancel();
    _omrTitle.dispose();
    _fileTitle.dispose();
    _recTitle.dispose();
    _geminiKeyInput.dispose();
    _lane.dispose();
    super.dispose();
  }

  String get _timbre {
    final inst = AppState.instance.activeInstrument;
    final t = '${MusicTheory.instruments[inst]?['timbre'] ?? 'piano'}';
    return t == 'voice' ? 'piano' : t;
  }

  void selectTab(String tab) {
    if (tab == _tab) return;
    _stopFilePreview();
    _stopRecPreview();
    if (_recState != 0) _cancelRecording();
    setState(() => _tab = tab);
  }

  void _close() {
    _aiGen++;
    _aiScanning = false;
    _cancelRecording();
    _stopFilePreview();
    _stopRecPreview();
    widget.onClose?.call();
  }

  void _emitSaved(Map<String, dynamic> saved) {
    AudioEngine.instance.playSfx('correct');
    widget.onSongImported?.call(saved);
  }

  Future<PickedSheetFile?> _pick(String kind) async {
    if (widget.pickFile != null) return widget.pickFile!(kind);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: kind == 'image' ? FileType.image : FileType.custom,
        allowedExtensions:
            kind == 'image' ? null : const ['musicxml', 'xml', 'mxl', 'mid', 'midi'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return null;
      final f = res.files.first;
      Uint8List? bytes = f.bytes;
      if (bytes == null && f.path != null) {
        bytes = await readFileBytesAsync(f.path!);
      }
      if (bytes == null) return null;
      return PickedSheetFile(name: f.name, bytes: bytes);
    } catch (_) {
      return null;
    }
  }

  // ===========================================================================
  // PHOTO SCANNER (OMR)
  // ===========================================================================

  Future<void> _chooseImage() async {
    final picked = await _pick('image');
    if (picked == null || !mounted) return;
    scanImageBytes(picked.bytes, fileName: picked.name);
  }

  /// Decodes and scans raw image bytes (PNG/JPG/WEBP).
  void scanImageBytes(Uint8List bytes, {String fileName = ''}) {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null) {
      setState(() {
        _omrStatus = 'Could not open image file — try PNG, JPG, or WEBP.';
        _omrStatusColor = UITheme.redShadow;
      });
      return;
    }
    if (fileName.isNotEmpty) {
      var base = fileName;
      final dot = base.lastIndexOf('.');
      if (dot > 0) base = base.substring(0, dot);
      base = base.replaceAll('_', ' ').replaceAll('-', ' ').trim();
      if (base.isNotEmpty) {
        _omrTitle.text = base
            .split(RegExp(r'\s+'))
            .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
      }
    }
    _lastImage = decoded;
    _rescan();
  }

  /// Generates the built-in Ode to Joy sample sheet and scans it offline.
  void loadSampleSheet() {
    _omrTitle.text = 'Scanned Ode to Joy';
    _lastImage = SheetMusicScanner.generateSampleSheetImage(
        SheetMusicImportDialog.sampleSheetMidis,
        clef: _clef);
    _rescan();
  }

  void _rescan() {
    final image = _lastImage;
    if (image == null) return;
    _aiGen++;
    _aiScanning = false;
    _omrLh.clear();
    _omrTimeSig = '4/4';
    _omrAi = false;
    final res = SheetMusicScanner.scanImage(image, clef: _clef, keySig: _keySig);
    final ov = res['overlay_image'] is img.Image ? res['overlay_image'] as img.Image : image;
    Uint8List? png;
    try {
      png = Uint8List.fromList(img.encodePng(ov));
    } catch (_) {
      png = null;
    }
    setState(() {
      _previewPng = png;
      _notes
        ..clear()
        ..addAll([
          for (final n in (res['notes'] as List? ?? const []))
            if (n is Map) Map<String, dynamic>.from(n),
        ]);
      _selNote = _notes.isEmpty ? -1 : 0;
      if (res['ok'] == true) {
        _omrStatus =
            'Detected ${res['staves_found']} staff(s) & ${_notes.length} notes! Tap any note to fine-tune, then Save & Play!';
        _omrStatusColor = UITheme.textMuted;
      } else {
        _omrStatus = '${res['error'] ?? 'Could not detect a staff in this photo.'}';
        _omrStatusColor = UITheme.redShadow;
      }
    });
  }

  Future<void> _aiScan() async {
    if (_aiScanning) return;
    if (!_geminiAvailable) {
      setState(() {
        _omrStatus = GeminiOmrClient.missingKeyTip;
        _omrStatusColor = UITheme.purpleShadow;
      });
      return;
    }
    if (_lastImage == null) {
      setState(() {
        _omrStatus =
            'Choose a sheet music photo (or Sample Sheet) first, then tap ✨ AI Scan (Gemini)!';
        _omrStatusColor = UITheme.orangeShadow;
      });
      return;
    }
    _aiGen++;
    final gen = _aiGen;
    setState(() {
      _aiScanning = true;
      _omrStatus = 'Scanning with Gemini AI...';
      _omrStatusColor = UITheme.purpleShadow;
    });
    Map<String, dynamic> res;
    try {
      res = await GeminiOmrClient.scanImageAsync(_lastImage);
    } catch (e) {
      res = {'ok': false, 'message': 'Gemini AI scan failed — Offline Scanner is ready!'};
    }
    if (!mounted || gen != _aiGen) return;
    setState(() => _aiScanning = false);
    applyGeminiScanResult(res);
  }

  /// Applies a normalized [GeminiOmrClient] result to the editor.
  void applyGeminiScanResult(Map<String, dynamic> res) {
    if (res['ok'] != true) {
      setState(() {
        _omrStatus =
            '${res['message'] ?? 'Gemini AI scan could not transcribe this photo — Offline Scanner is ready!'}';
        _omrStatusColor = UITheme.redShadow;
      });
      return;
    }
    int pitchedSum = 0;
    int pitchedCnt = 0;
    _notes.clear();
    for (final raw in (res['notes'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final nd = Map<String, dynamic>.from(raw);
      _notes.add(nd);
      final m = (nd['midi'] as num?)?.toInt() ?? -1;
      if (nd['is_rest'] != true && m >= 0) {
        pitchedSum += m;
        pitchedCnt++;
      }
    }
    _omrLh
      ..clear()
      ..addAll([
        for (final raw in (res['lh_notes'] as List? ?? const []))
          if (raw is Map) Map<String, dynamic>.from(raw),
      ]);
    _omrAi = true;
    _omrTimeSig = '${res['time_signature'] ?? '4/4'}';
    final k = '${res['key_signature'] ?? 'C'}';
    _keySig = SheetMusicScanner.keySignatures.containsKey(k) ? k : _keySig;
    _bpm = ((res['bpm'] as num?)?.toInt() ?? _bpm).clamp(48, 180);
    final aiTitle = '${res['title'] ?? ''}'.trim();
    if (aiTitle.isNotEmpty) _omrTitle.text = aiTitle;
    _clef = (pitchedCnt > 0 && _omrLh.isEmpty && pitchedSum / pitchedCnt < 57.0)
        ? 'bass'
        : 'treble';
    if (_lastImage != null) {
      try {
        _previewPng = Uint8List.fromList(img.encodePng(_lastImage!));
      } catch (_) {}
    }
    final lhNote = _omrLh.isNotEmpty ? ' + ${_omrLh.length} LH bass' : '';
    setState(() {
      _selNote = _notes.isEmpty ? -1 : 0;
      _omrStatus =
          '✨ Gemini AI found $pitchedCnt notes$lhNote in ${res['key_signature'] ?? k} ($_omrTimeSig, $_bpm BPM)! Tap any note to tweak, then Save & Play!';
      _omrStatusColor = UITheme.greenShadow;
    });
    AudioEngine.instance.playSfx('correct');
  }

  bool _isRestNote(Map<String, dynamic> n) =>
      n['is_rest'] == true || ((n['midi'] as num?)?.toInt() ?? -1) < 0;

  void _selectNote(int i) {
    setState(() => _selNote = i);
    final n = _notes[i];
    if (!_isRestNote(n)) {
      AudioEngine.instance.playNote((n['midi'] as num).toInt(), duration: 0.45, timbre: _timbre);
    }
  }

  void _nudge(int delta) {
    if (_selNote < 0 || _selNote >= _notes.length) return;
    final cur = _notes[_selNote];
    int nm;
    if (_isRestNote(cur)) {
      nm = _clef == 'treble' ? 60 : 48;
      cur['is_rest'] = false;
    } else {
      nm = ((cur['midi'] as num).toInt() + delta).clamp(36, 86);
    }
    cur['midi'] = nm;
    AudioEngine.instance.playNote(nm, duration: 0.4, timbre: _timbre);
    setState(() {});
  }

  void _toggleDur() {
    if (_selNote < 0 || _selNote >= _notes.length) return;
    final cur = ((_notes[_selNote]['beats'] ?? 1.0) as num).toDouble();
    double next;
    if (_omrAi) {
      const cycle = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
      next = 1.0;
      for (int i = 0; i < cycle.length; i++) {
        if ((cur - cycle[i]).abs() < 0.15) {
          next = cycle[(i + 1) % cycle.length];
          break;
        }
      }
    } else {
      next = cur < 1.5 ? 2.0 : 1.0;
    }
    setState(() => _notes[_selNote]['beats'] = next);
  }

  void _addNote() {
    int base = _clef == 'treble' ? 60 : 48;
    for (int i = _notes.length - 1; i >= 0; i--) {
      if (!_isRestNote(_notes[i])) {
        base = (_notes[i]['midi'] as num).toInt();
        break;
      }
    }
    setState(() {
      _notes.add({'midi': base, 'beats': 1.0, 'is_rest': false, 'chord': 'C'});
      _selNote = _notes.length - 1;
    });
    AudioEngine.instance.playNote(base, duration: 0.4, timbre: _timbre);
  }

  void _deleteNote() {
    if (_selNote < 0 || _selNote >= _notes.length) return;
    setState(() {
      _notes.removeAt(_selNote);
      _selNote = _selNote.clamp(-1, _notes.length - 1);
    });
  }

  void _hearScanned() {
    final midis = [
      for (final n in _notes)
        if (!_isRestNote(n)) (n['midi'] as num).toInt(),
    ];
    if (midis.isEmpty) return;
    AudioEngine.instance.stopAll();
    AudioEngine.instance.playMelody(midis,
        stepSec: 60.0 / _bpm * 0.65, timbre: _timbre, noteDuration: 0.35);
  }

  bool get _hasPitchedNotes => _notes.any((n) => !_isRestNote(n));

  /// Saves the scanned (and fine-tuned) melody into the Songbook.
  Map<String, dynamic> saveScannedSong() {
    if (!_hasPitchedNotes) return {};
    Map<String, dynamic> saved;
    if (_omrAi || _omrLh.isNotEmpty) {
      final rh = <Map<String, dynamic>>[];
      double beat = 0.0;
      for (final n in _notes) {
        final rest = _isRestNote(n);
        final dur = ((n['beats'] ?? 1.0) as num).toDouble().clamp(0.25, 16.0);
        final e = <String, dynamic>{
          'beat': beat,
          'midi': rest ? -1 : (n['midi'] as num).toInt(),
          'beats': dur,
          'is_rest': rest,
          'chord': '${n['chord'] ?? ''}',
        };
        if (!rest && n.containsKey('midis')) e['midis'] = n['midis'];
        rh.add(e);
        beat += dur;
      }
      final lh = <Map<String, dynamic>>[];
      double lb = 0.0;
      for (final n in _omrLh) {
        final rest = _isRestNote(n);
        final dur = ((n['beats'] ?? 1.0) as num).toDouble().clamp(0.25, 16.0);
        lh.add({
          'beat': lb,
          'midi': rest ? -1 : ((n['midi'] as num?)?.toInt() ?? 48),
          'midis': n['midis'] ?? const [],
          'beats': dur,
          'is_rest': rest,
        });
        lb += dur;
      }
      final bpb = GeminiOmrClient.timeSignatureToBeatsPerBar(_omrTimeSig);
      saved = SheetFileImporter.saveToSongbook({
        'title': _omrTitle.text.trim(),
        'culture': 'AI Sheet Scan (Gemini)',
        'region': 'imported',
        'level': 2,
        'bpm': _bpm,
        'beats_per_bar': bpb,
        'key_signature': _keySig,
        'time_signature': _omrTimeSig,
        'groove': bpb == 3 ? 'ballad_pulse' : 'pop_four',
        'recommended_inst': MusicTheory.instrumentPiano,
        'scale_tag': 'Gemini AI Scan ($_keySig, $_omrTimeSig)',
        'story': 'Transcribed from your sheet music photo with Gemini AI!',
        'notes': rh,
        'lh_notes': lh,
        'source_format': 'gemini_omr',
      });
    } else {
      saved = SheetMusicScanner.saveImportedSong(_omrTitle.text, _notes,
          bpm: _bpm, clef: _clef);
    }
    _emitSaved(saved);
    return saved;
  }

  // ===========================================================================
  // MUSICXML / MIDI FILE
  // ===========================================================================

  Future<void> _chooseSheetFile() async {
    final picked = await _pick('sheet');
    if (picked == null || !mounted) return;
    importSheetBytes(picked.bytes, picked.name);
  }

  void importSheetBytes(Uint8List bytes, String fileName) {
    _stopFilePreview();
    final res = SheetFileImporter.importBytes(bytes, fileName);
    _applyFileResult(res, 'Imported $fileName cleanly — ready to play in Songbook!');
  }

  void loadSampleMusicxml() {
    _stopFilePreview();
    final res = SheetFileImporter.parseMusicxmlString(
        SheetFileImporter.buildSampleMusicxml(), 'Koriko Morning Waltz');
    _applyFileResult(res, 'Loaded Sample MusicXML (2-Hand Waltz) — edit title or Save & Play!');
  }

  void loadSampleMidi() {
    _stopFilePreview();
    final res = SheetFileImporter.parseMidiBytes(
        SheetFileImporter.buildSampleMidiBytes(), 'Meadow Breeze Etude');
    _applyFileResult(res, 'Loaded Sample MIDI (2-Hand Etude) — edit title or Save & Play!');
  }

  void _applyFileResult(Map<String, dynamic> res, String successMsg) {
    setState(() {
      if (res['ok'] != true) {
        _fileSong = {};
        _fileRh = [];
        _fileLh = [];
        _fileStatus = '${res['error'] ?? 'Could not parse sheet music file.'}';
        _fileStatusColor = UITheme.redShadow;
        return;
      }
      _fileSong = Map<String, dynamic>.from(res['song'] as Map);
      _fileTitle.text = '${_fileSong['title'] ?? 'Imported Sheet Music'}';
      _fileStatus = successMsg;
      _fileStatusColor = UITheme.greenShadow;
      final bpb = (_fileSong['beats_per_bar'] as num?)?.toInt() ?? 4;
      _fileRh = SheetMusicImportDialog.buildPreviewEvents(
          _fileSong['notes'] as List? ?? const [], bpb);
      _fileLh = SheetMusicImportDialog.buildPreviewEvents(
          _fileSong['lh_notes'] as List? ?? const [], bpb);
    });
  }

  void _scheduleEvents(List<Map<String, dynamic>> events, double bpm,
      {double volume = 0.85, String? timbre}) {
    final spb = 60.0 / (bpm < 40 ? 40 : bpm);
    final tim = timbre ?? _timbre;
    for (final ev in events) {
      if (ev['is_rest'] == true) continue;
      final start = (ev['beat'] as num).toDouble() * spb;
      final d = ((ev['dur'] as num).toDouble() * spb * 0.9).clamp(0.16, 2.2);
      final midis = ev['midis'] is List ? (ev['midis'] as List).cast<int>() : [(ev['midi'] as num).toInt()];
      for (final m in midis) {
        AudioEngine.instance.playNote(m, duration: d, timbre: tim, volume: volume, delay: start);
      }
    }
  }

  double _eventsEndSec(List<Map<String, dynamic>> events, double bpm) {
    double end = 0.0;
    for (final e in events) {
      final v = (e['beat'] as num).toDouble() + (e['dur'] as num).toDouble();
      if (v > end) end = v;
    }
    return (end + 0.35) * 60.0 / (bpm < 40 ? 40 : bpm);
  }

  void _toggleFilePreview() {
    if (_filePreviewPlaying) {
      _stopFilePreview();
      return;
    }
    if (_fileRh.isEmpty) return;
    _stopRecPreview();
    final bpm = ((_fileSong['bpm'] as num?)?.toDouble() ?? 96.0);
    AudioEngine.instance.stopAll();
    _scheduleEvents(_fileRh, bpm);
    _scheduleEvents(_fileLh, bpm, volume: 0.55, timbre: 'piano');
    final endMs = (_eventsEndSec([..._fileRh, ..._fileLh], bpm) * 1000).round();
    _filePreviewTimer?.cancel();
    _filePreviewTimer = Timer(Duration(milliseconds: endMs), () {
      if (mounted) setState(() => _filePreviewPlaying = false);
    });
    setState(() => _filePreviewPlaying = true);
  }

  void _stopFilePreview() {
    _filePreviewTimer?.cancel();
    _filePreviewTimer = null;
    if (_filePreviewPlaying) {
      AudioEngine.instance.stopAll();
      if (mounted) setState(() => _filePreviewPlaying = false);
    }
  }

  Map<String, dynamic> saveFileSong() {
    if (_fileSong.isEmpty) return {};
    _stopFilePreview();
    final toSave = Map<String, dynamic>.from(_fileSong);
    final t = _fileTitle.text.trim();
    if (t.isNotEmpty) toSave['title'] = t;
    final saved = SheetFileImporter.saveToSongbook(toSave);
    _emitSaved(saved);
    return saved;
  }

  // ===========================================================================
  // RECORD MELODY (MIC)
  // ===========================================================================

  double get _secPerBeat => 60.0 / _recBpm;

  void _onRecordPressed() {
    if (_recState == 0) {
      startRecording();
    } else {
      stopRecordingAndTranscribe();
    }
  }

  void startRecording() {
    if (_recState != 0) return;
    _stopRecPreview();
    _stopFilePreview();
    _frames = [];
    _recOct = 0;
    _lane.configureTargets(const [60], holdSec: 0.65, freeTuner: true);
    _micSub?.cancel();
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    MicPitchEngine.instance
        .startListening(instrumentId: AppState.instance.activeInstrument);
    if (_recClick) {
      _countInLeft = _recTs == '3/4' ? 3 : 4;
      AudioEngine.instance.playClick(accent: true);
      setState(() {
        _recState = 1;
        _setRecPill('Count-In: $_countInLeft...', UITheme.goldTint, UITheme.orangeShadow);
        _recStatus = 'Get ready! Count-in running — start singing or playing right on beat 1!';
        _recStatusColor = UITheme.orangeShadow;
      });
      _beatTimer?.cancel();
      _beatTimer = Timer.periodic(
          Duration(milliseconds: (_secPerBeat * 1000).round()), (t) {
        if (!mounted) return;
        _countInLeft--;
        if (_countInLeft <= 0) {
          t.cancel();
          _beginActiveRecording();
        } else {
          AudioEngine.instance.playClick(accent: false);
          setState(() => _setRecPill(
              'Count-In: $_countInLeft...', UITheme.goldTint, UITheme.orangeShadow));
        }
      });
    } else {
      _beginActiveRecording();
    }
  }

  void _beginActiveRecording() {
    _recClock
      ..reset()
      ..start();
    _beatTimer?.cancel();
    if (_recClick) {
      AudioEngine.instance.playClick(accent: true);
      int beat = 0;
      final bpb = _recTs == '3/4' ? 3 : 4;
      _beatTimer = Timer.periodic(
          Duration(milliseconds: (_secPerBeat * 1000).round()), (_) {
        beat++;
        AudioEngine.instance.playClick(accent: beat % bpb == 0);
      });
    }
    _recUiTimer?.cancel();
    _recUiTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      final secs = _recClock.elapsedMilliseconds / 1000.0;
      if (secs >= SheetMusicImportDialog.recMaxSeconds) {
        stopRecordingAndTranscribe();
        return;
      }
      setState(() => _setRecPill('● REC ${secs.toStringAsFixed(1)}s',
          const Color(0xFFFCEEEA), UITheme.redShadow));
    });
    setState(() {
      _recState = 2;
      _setRecPill('● REC 0.0s', const Color(0xFFFCEEEA), UITheme.redShadow);
      _recStatus = 'Recording live from your Mic — tap Stop when your melody finishes!';
      _recStatusColor = UITheme.redShadow;
    });
  }

  void _setRecPill(String text, Color bg, Color fg) {
    _recPill = text;
    _recPillBg = bg;
    _recPillFg = fg;
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || _recState == 0) return;
    _lane.feedPitch(info, 0.05);
    final detected = info['detected'] == true;
    final heard = detected ? '${info['full_name'] ?? ''}' : '—';
    if (_recState == 2) {
      _frames.add({
        't': _recClock.elapsedMilliseconds / 1000.0,
        'detected': detected,
        'midi_float': (info['midi_float'] as num?)?.toDouble() ?? -1.0,
        'rms': (info['rms'] as num?)?.toDouble() ?? 0.0,
      });
    }
    if (heard != _heardNote) setState(() => _heardNote = heard.isEmpty ? '—' : heard);
  }

  void _stopRecordingInternal({bool stopMic = true}) {
    _beatTimer?.cancel();
    _beatTimer = null;
    _recUiTimer?.cancel();
    _recUiTimer = null;
    _recClock.stop();
    _micSub?.cancel();
    _micSub = null;
    if (stopMic && (_recState != 0 || MicPitchEngine.instance.isListening)) {
      MicPitchEngine.instance.stopListening();
    }
    _recState = 0;
  }

  void _cancelRecording() {
    if (_recState == 0) return;
    _stopRecordingInternal();
    if (mounted) setState(() {});
  }

  void stopRecordingAndTranscribe() {
    if (_recState == 0) return;
    final wasCountIn = _recState == 1;
    _stopRecordingInternal();
    if (wasCountIn && _frames.isEmpty) {
      setState(() {
        _setRecPill('Ready · Mic or Demo Hum', UITheme.skyTint, UITheme.blueShadow);
        _recStatus = 'Count-in cancelled — tap Record Melody or Try Demo Hum anytime!';
        _recStatusColor = UITheme.textMuted;
      });
      return;
    }
    _transcribe();
  }

  /// Loads the deterministic built-in hummed G-major melody (quiet rooms/tests).
  void loadDemoHum() {
    _cancelRecording();
    _stopRecPreview();
    _recOct = 0;
    final t = _recTitle.text.trim();
    if (t.isEmpty || t == 'My Recorded Melody') _recTitle.text = 'Sunny Hummed Tune';
    final frames = MelodyTranscriber.buildSampleRecordingFrames(_recBpm.toDouble());
    _frames = frames;
    _lane.configureTargets(const [67], holdSec: 0.65, freeTuner: true);
    final start = frames.length > 84 ? frames.length - 84 : 0;
    String lastHeard = '—';
    for (int i = start; i < frames.length; i++) {
      final fr = frames[i];
      final det = fr['detected'] == true;
      final mf = (fr['midi_float'] as num).toDouble();
      final name = det ? MusicTheory.midiToFullName(mf.round()) : '';
      if (det) lastHeard = name;
      _lane.feedPitch({
        'detected': det,
        'midi_float': mf,
        'rms': (fr['rms'] as num).toDouble(),
        'full_name': name,
        'cents': det ? (mf - mf.round()) * 100.0 : 0.0,
      }, 0.05);
    }
    _heardNote = lastHeard;
    _transcribe(customTip: 'Loaded demo hum! Hear it, adjust octave or grid, then Save & Learn!');
  }

  void _transcribe({String customTip = ''}) {
    _stopRecPreview();
    final title = _recTitle.text.trim().isEmpty ? 'My Recorded Melody' : _recTitle.text.trim();
    final res = MelodyTranscriber.transcribeFrames(
      _frames,
      bpm: _recBpm.toDouble(),
      timeSignature: _recTs,
      title: title,
      quantizeStep: _recQuant,
    );
    setState(() {
      if (res['ok'] != true) {
        _recorded = {};
        _recRh = [];
        _setRecPill('No Notes Found', const Color(0xFFFCEEEA), UITheme.redShadow);
        _recStatus = '${res['message'] ?? 'Could not detect steady notes — try again!'}';
        _recStatusColor = UITheme.redShadow;
        return;
      }
      var song = Map<String, dynamic>.from(res['song'] as Map);
      if (_recOct != 0) song = MelodyTranscriber.transposeSongOctaves(song, _recOct);
      _recorded = song;
      _refreshRecEvents();
      final summary = '${res['message'] ?? ''}';
      _setRecPill(summary.isEmpty ? 'Transcribed!' : summary, UITheme.sageTint, UITheme.greenShadow);
      _recStatus = customTip.isNotEmpty
          ? customTip
          : 'Generated real sheet music ($summary) with auto chords — Hear it or Save & Learn!';
      _recStatusColor = UITheme.greenShadow;
    });
  }

  void _refreshRecEvents() {
    if (_recorded.isEmpty) {
      _recRh = [];
      return;
    }
    final bpb = (_recorded['beats_per_bar'] as num?)?.toInt() ?? (_recTs == '3/4' ? 3 : 4);
    _recRh = SheetMusicImportDialog.buildPreviewEvents(
        _recorded['notes'] as List? ?? const [], bpb);
  }

  void _transposeRecorded(int delta) {
    if (_recorded.isEmpty) return;
    _stopRecPreview();
    setState(() {
      _recOct = (_recOct + delta).clamp(-2, 2);
      _recorded = MelodyTranscriber.transposeSongOctaves(_recorded, delta);
      _refreshRecEvents();
    });
    for (final ev in _recRh) {
      if (ev['is_rest'] != true) {
        AudioEngine.instance
            .playNote((ev['midi'] as num).toInt(), duration: 0.42, timbre: 'piano', volume: 0.8);
        break;
      }
    }
  }

  void _toggleRecPreview() {
    if (_recPreviewPlaying) {
      _stopRecPreview();
      return;
    }
    if (_recRh.isEmpty) return;
    _cancelRecording();
    _stopFilePreview();
    final bpm = ((_recorded['bpm'] as num?)?.toDouble() ?? _recBpm.toDouble());
    AudioEngine.instance.stopAll();
    _scheduleEvents(_recRh, bpm);
    // Soft harmonic bass support on bar downbeats.
    final bpb = (_recorded['beats_per_bar'] as num?)?.toInt() ?? 4;
    final spb = 60.0 / bpm;
    for (final ev in _recRh) {
      final eb = (ev['beat'] as num).toDouble();
      final ch = '${ev['chord'] ?? ''}';
      if (ch.isEmpty || (eb % bpb) > 0.08) continue;
      final cm = MusicTheory.chordSymbolToMidis(ch, 2);
      if (cm.isEmpty) continue;
      AudioEngine.instance.playNote(cm.first.clamp(36, 52),
          duration: (bpb * spb * 0.75).clamp(0.4, 2.0), timbre: 'piano', volume: 0.34, delay: eb * spb);
    }
    final endMs = (_eventsEndSec(_recRh, bpm) * 1000).round();
    _recPreviewTimer?.cancel();
    _recPreviewTimer = Timer(Duration(milliseconds: endMs), () {
      if (mounted) setState(() => _recPreviewPlaying = false);
    });
    setState(() => _recPreviewPlaying = true);
  }

  void _stopRecPreview() {
    _recPreviewTimer?.cancel();
    _recPreviewTimer = null;
    if (_recPreviewPlaying) {
      AudioEngine.instance.stopAll();
      if (mounted) setState(() => _recPreviewPlaying = false);
    }
  }

  Map<String, dynamic> saveRecordedSong() {
    if (_recorded.isEmpty) return {};
    _cancelRecording();
    _stopRecPreview();
    final toSave = Map<String, dynamic>.from(_recorded);
    final t = _recTitle.text.trim();
    if (t.isNotEmpty) toSave['title'] = t;
    final saved = SheetFileImporter.saveToSongbook(MelodyTranscriber.buildImportRecord(toSave));
    _emitSaved(saved);
    return saved;
  }

  // ===========================================================================
  // UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final vp = MediaQuery.sizeOf(context);
    final smallMob = vp.width < SheetMusicImportDialog.smallMobileBreakpoint;
    final cardW = smallMob
        ? (vp.width - 16).clamp(280.0, double.infinity)
        : (vp.width - 24).clamp(280.0, 960.0);
    final cardH = smallMob
        ? (vp.height - 24).clamp(360.0, double.infinity)
        : (vp.height - 24).clamp(360.0, 740.0);

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: SizedBox(
          width: cardW.toDouble(),
          height: cardH.toDouble(),
          child: StorybookCard(
            key: const Key('import_dialog_card'),
            color: UITheme.bgSurface,
            borderColor: UITheme.borderSoft,
            radius: smallMob ? 20 : 22,
            padding: EdgeInsets.all(smallMob ? 12 : 18),
            child: LayoutBuilder(
              builder: (context, c) => _buildShell(c.maxWidth, smallMob),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShell(double innerW, bool smallMob) {
    final wide = innerW >= 760;
    Widget body;
    Widget footer;
    switch (_tab) {
      case SheetMusicImportDialog.tabFile:
        body = _buildFileBody(smallMob);
        footer = _buildFileFooter(smallMob);
      case SheetMusicImportDialog.tabRecord:
        body = _buildRecordBody(wide, smallMob);
        footer = _buildRecordFooter(smallMob);
      default:
        body = _buildOmrBody(wide, smallMob);
        footer = _buildOmrFooter(smallMob);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Import Sheet Music', style: UITheme.displayStyle(size: smallMob ? 20 : 21)),
                  const SizedBox(height: 4),
                  Text(
                    smallMob
                        ? 'Scan a photo, open MusicXML / MIDI, or record a melody!'
                        : 'Scan a photo, open a MusicXML / MIDI file, or record a melody to generate playable sheet music!',
                    style: UITheme.bodyStyle(size: smallMob ? 14 : 13, color: UITheme.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            StorybookSoftButton(
              key: const Key('import_close'),
              label: 'Close',
              onPressed: _close,
              tintBg: UITheme.bgSubtle,
              textColor: UITheme.textDark,
              fontSize: smallMob ? 15 : 13,
              radius: 12,
              height: smallMob ? 46 : 40,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ],
        ),
        SizedBox(height: smallMob ? 10 : 12),
        _buildTabs(smallMob),
        SizedBox(height: smallMob ? 10 : 12),
        Expanded(
          child: SingleChildScrollView(
            key: Key('import_body_$_tab'),
            child: body,
          ),
        ),
        const SizedBox(height: 10),
        footer,
      ],
    );
  }

  Widget _buildTabs(bool smallMob) {
    Widget tab(String id, String full, String short, Color accent) => Expanded(
          child: StorybookSegmentedButton(
            key: Key('import_tab_$id'),
            label: smallMob ? short : full,
            active: _tab == id,
            onPressed: () => selectTab(id),
            accent: accent,
            fontSize: smallMob ? 13 : 15,
            height: smallMob ? 44 : 46,
            expand: true,
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.borderHairline),
      ),
      child: Row(
        children: [
          tab(SheetMusicImportDialog.tabPhoto, 'Photo Scanner (OMR)', 'Photo', UITheme.purple),
          const SizedBox(width: 4),
          tab(SheetMusicImportDialog.tabFile, 'MusicXML / MIDI File', 'File / MIDI', UITheme.teal),
          const SizedBox(width: 4),
          tab(SheetMusicImportDialog.tabRecord, 'Record Melody (Mic)', 'Record Mic', UITheme.red),
        ],
      ),
    );
  }

  Widget _status(String text, Color color, {Key? key}) => Text(
        text,
        key: key,
        style: UITheme.bodyStyle(size: 13, color: color, height: 1.3),
      );

  Widget _paper({
    required Widget child,
    Key? key,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
  }) =>
      Container(
        key: key,
        width: double.infinity,
        decoration: BoxDecoration(
          color: StaffEngraving.paper,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: UITheme.borderSoft, width: 1.5),
        ),
        padding: padding,
        child: child,
      );

  (List<int>, List<double>) _extractPreviewStaff(List<Map<String, dynamic>> evs, {int maxCount = 16}) {
    final midis = <int>[];
    final durs = <double>[];
    for (final e in evs.take(maxCount)) {
      midis.add(_isRestNote(e) ? -1 : (e['midi'] as num).toInt());
      durs.add(((e['dur'] ?? e['beats'] ?? 1.0) as num).toDouble());
    }
    return (midis, durs);
  }

  Widget _titleField(TextEditingController ctrl, Key key, bool smallMob) => SizedBox(
        height: smallMob ? 48 : 44,
        child: TextField(
          key: key,
          controller: ctrl,
          inputFormatters: [LengthLimitingTextInputFormatter(48)],
          style: UITheme.bodyBoldStyle(size: smallMob ? 16 : 15),
          decoration: const InputDecoration(
            isDense: true,
            fillColor: UITheme.bgSubtle,
            hintText: 'Song title',
          ),
        ),
      );

  // ---------------- OMR UI ----------------

  Widget _buildOmrBody(bool wide, bool smallMob) {
    final keys = SheetMusicScanner.keySignatures.keys.toList();
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StorybookButton(
              key: const Key('import_choose_image'),
              label: smallMob ? 'Choose Image...' : 'Choose Sheet Image...',
              onPressed: _chooseImage,
              fillColor: UITheme.blue,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
            StorybookSoftButton(
              key: const Key('import_sample_sheet'),
              label: smallMob ? 'Sample Sheet' : 'Scan Sample Sheet',
              onPressed: loadSampleSheet,
              tintBg: const Color(0xFFEAF4F3),
              textColor: UITheme.tealShadow,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
            StorybookButton(
              key: const Key('import_ai_scan'),
              label: _aiScanning ? 'Scanning...' : '✨ AI Scan (Gemini)',
              onPressed: (_geminiAvailable && !_aiScanning) ? _aiScan : null,
              fillColor: UITheme.purple,
              shadowColor: UITheme.purpleShadow,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
          ],
        ),
        if (!_geminiAvailable) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                GeminiOmrClient.missingKeyTip,
                key: const Key('import_gemini_tip'),
                style: UITheme.bodyStyle(size: 12, color: UITheme.purpleShadow),
              ),
              StorybookSoftButton(
                key: const Key('import_gemini_key_toggle'),
                label: _geminiKeyFormOpen ? 'Hide Key Box' : 'Enter My Gemini Key',
                tintBg: UITheme.purpleTint,
                textColor: UITheme.purpleShadow,
                fontSize: 12,
                radius: 10,
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                onPressed: () => setState(() => _geminiKeyFormOpen = !_geminiKeyFormOpen),
              ),
            ],
          ),
          if (_geminiKeyFormOpen) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('import_gemini_key_input'),
                    controller: _geminiKeyInput,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: UITheme.bodyStyle(size: 13),
                    decoration: const InputDecoration(
                      isDense: true,
                      fillColor: UITheme.bgSubtle,
                      hintText: 'Paste your Gemini API key (saved locally only)...',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                StorybookButton(
                  key: const Key('import_gemini_key_save'),
                  label: 'Save',
                  fillColor: UITheme.purple,
                  shadowColor: UITheme.purpleShadow,
                  fontSize: 13,
                  radius: 10,
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  onPressed: () {
                    final raw = _geminiKeyInput.text.trim();
                    if (raw.isEmpty) return;
                    LocalSecrets.setUserGeminiApiKey(raw);
                    _geminiKeyInput.clear();
                    setState(() {
                      _geminiKeyFormOpen = false;
                      _refreshGeminiAvailable();
                      _omrStatus = 'Gemini API key saved locally — tap ✨ AI Scan (Gemini) anytime!';
                      _omrStatusColor = UITheme.greenShadow;
                    });
                  },
                ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Clef: ', style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted)),
              _select<String>(
                key: const Key('import_clef_select'),
                width: 150,
                value: _clef,
                items: const {'treble': 'Treble Clef', 'bass': 'Bass Clef'},
                onChanged: (v) {
                  setState(() => _clef = v);
                  if (_lastImage != null && !_omrAi) _rescan();
                },
              ),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Key: ', style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted)),
              _select<String>(
                key: const Key('import_key_select'),
                width: smallMob ? 220 : 250,
                value: _keySig,
                items: {
                  for (final k in keys)
                    k: smallMob
                        ? '${MusicTheory.keySignatures[k]?['label'] ?? k}'
                        : '${SheetMusicScanner.keySignatures[k]!['label']}',
                },
                onChanged: (v) {
                  setState(() => _keySig = v);
                  if (_lastImage != null && !_omrAi) _rescan();
                },
              ),
            ]),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          key: const Key('import_omr_preview'),
          height: smallMob ? 150 : 230,
          decoration: BoxDecoration(
            color: UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: UITheme.borderHairline),
          ),
          padding: const EdgeInsets.all(10),
          alignment: Alignment.center,
          child: _previewPng != null
              ? Image.memory(_previewPng!, fit: BoxFit.contain, gaplessPlayback: true)
              : Text(
                  'Your sheet photo (with detected noteheads) appears here.',
                  textAlign: TextAlign.center,
                  style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
                ),
        ),
      ],
    );

    final (previewMidis, previewDurs) = _extractPreviewStaff(_notes, maxCount: 14);
    final prefersFlats =
        MusicTheory.getKeySignatureInfo(_keySig)['prefer_flats'] == true;

    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _titleField(_omrTitle, const Key('import_omr_title'), smallMob)),
            const SizedBox(width: 6),
            _miniBtn('-', () => setState(() => _bpm = (_bpm - 8).clamp(56, 140)),
                const Key('import_bpm_down'), smallMob),
            const SizedBox(width: 4),
            StorybookPill(
              text: '$_bpm BPM',
              backgroundColor: UITheme.bgSubtle,
              textColor: UITheme.textDark,
              fontSize: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            const SizedBox(width: 4),
            _miniBtn('+', () => setState(() => _bpm = (_bpm + 8).clamp(56, 140)),
                const Key('import_bpm_up'), smallMob),
          ],
        ),
        const SizedBox(height: 10),
        _paper(
          key: const Key('import_omr_staff'),
          child: StaffWidget(
            midis: previewMidis,
            durations: previewDurs,
            clef: _clef,
            keySignature: _keySig,
            timeSignature: _omrAi ? _omrTimeSig : '',
            preferFlats: prefersFlats,
            colorNotes: AppState.instance.shouldUseColorNotes,
            highlightIndex: _selNote < 14 ? _selNote : -1,
            height: smallMob ? 118 : 128,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _editBtn('▲ Note +1', () => _nudge(1), UITheme.skyTint, UITheme.blueShadow, smallMob),
            _editBtn('▼ Note -1', () => _nudge(-1), UITheme.skyTint, UITheme.blueShadow, smallMob),
            _editBtn(_omrAi ? 'Duration' : '1b / 2b', _toggleDur, UITheme.orangeTint,
                UITheme.orangeShadow, smallMob),
            _editBtn('+ Add Note', _addNote, UITheme.sageTint, UITheme.greenShadow, smallMob),
            _editBtn('Delete', _deleteNote, UITheme.roseTint, UITheme.redShadow, smallMob),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          key: const Key('import_note_chips'),
          spacing: 6,
          runSpacing: 6,
          children: [
            for (int i = 0; i < _notes.length; i++)
              StorybookSegmentedButton(
                key: Key('import_note_chip_$i'),
                label:
                    '${i + 1}. ${_isRestNote(_notes[i]) ? 'Rest' : MusicTheory.midiToFullName((_notes[i]['midi'] as num).toInt())} (${SheetMusicImportDialog.formatBeatsTag(((_notes[i]['beats'] ?? 1.0) as num).toDouble())})',
                active: i == _selNote,
                onPressed: () => _selectNote(i),
                accent: UITheme.purple,
                fontSize: smallMob ? 14 : 12,
                height: smallMob ? 42 : 34,
              ),
          ],
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              Expanded(child: right),
            ],
          )
        else ...[
          left,
          const SizedBox(height: 12),
          right,
        ],
        const SizedBox(height: 10),
        _status(_omrStatus, _omrStatusColor, key: const Key('import_omr_status')),
      ],
    );
  }

  /// Warm parchment selector (like [StorybookDropdown]) with a fixed width and
  /// ellipsized labels so it can never overflow narrow phones.
  Widget _select<T>({
    required Key key,
    required double width,
    required T value,
    required Map<T, String> items,
    required ValueChanged<T> onChanged,
    double height = 42,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: UITheme.bgSurface,
        borderRadius: BorderRadius.all(Radius.circular(14)),
        border: Border(
          top: BorderSide(color: UITheme.borderSoft, width: 1.1),
          left: BorderSide(color: UITheme.borderSoft, width: 1.1),
          right: BorderSide(color: UITheme.borderSoft, width: 1.1),
          bottom: BorderSide(color: UITheme.borderSoft, width: 2.0),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          key: key,
          value: value,
          isExpanded: true,
          dropdownColor: UITheme.bgSurface,
          borderRadius: BorderRadius.circular(14),
          style: UITheme.bodyBoldStyle(size: 14),
          icon: const Icon(Icons.arrow_drop_down_rounded, color: UITheme.textMuted),
          items: [
            for (final e in items.entries)
              DropdownMenuItem<T>(
                value: e.key,
                child: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _miniBtn(String label, VoidCallback onTap, Key key, bool smallMob) => SizedBox(
        width: smallMob ? 40 : 38,
        child: StorybookOutlineButton(
          key: key,
          label: label,
          onPressed: onTap,
          fontSize: 16,
          height: smallMob ? 48 : 44,
          padding: EdgeInsets.zero,
          radius: 12,
        ),
      );

  Widget _editBtn(String label, VoidCallback onTap, Color bg, Color fg, bool smallMob) =>
      StorybookSoftButton(
        label: label,
        onPressed: _notes.isEmpty && label != '+ Add Note' ? null : onTap,
        tintBg: bg,
        textColor: fg,
        fontSize: 13,
        radius: 12,
        height: smallMob ? 44 : 38,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      );

  Widget _buildOmrFooter(bool smallMob) {
    return Row(
      children: [
        StorybookButton(
          key: const Key('import_hear_scanned'),
          label: smallMob ? '▶ Hear' : '▶ Hear Scanned Song',
          onPressed: _hasPitchedNotes ? _hearScanned : null,
          fillColor: UITheme.blue,
          fontSize: smallMob ? 15 : 14,
          radius: 12,
          height: smallMob ? 52 : 48,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StorybookButton(
            key: const Key('import_save_scanned'),
            label: 'SAVE & PLAY IN SONGBOOK!',
            onPressed: _hasPitchedNotes ? saveScannedSong : null,
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: smallMob ? 14 : 15,
            radius: 12,
            height: smallMob ? 52 : 48,
            expand: true,
          ),
        ),
      ],
    );
  }

  // ---------------- File UI ----------------

  Widget _buildFileBody(bool smallMob) {
    final has = _fileSong.isNotEmpty;
    final keySig = '${_fileSong['key_signature'] ?? 'C'}';
    final timeSig = '${_fileSong['time_signature'] ?? '4/4'}';
    final bpm = (_fileSong['bpm'] as num?)?.toInt() ?? 96;
    final prefersFlats = MusicTheory.getKeySignatureInfo(keySig)['prefer_flats'] == true;
    final (rhMidis, rhDurs) = _extractPreviewStaff(_fileRh);
    final (lhMidis, lhDurs) = _extractPreviewStaff(_fileLh);
    final keyLabel = MusicTheory.keySignatures[keySig]?['label'] ?? keySig;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StorybookButton(
              key: const Key('import_choose_file'),
              label: smallMob ? 'Choose XML / MIDI...' : 'Choose .musicxml / .mxl / .mid...',
              onPressed: _chooseSheetFile,
              fillColor: UITheme.blue,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
            StorybookSoftButton(
              key: const Key('import_sample_musicxml'),
              label: smallMob ? 'Sample MusicXML' : 'Sample MusicXML (2-Hand Waltz)',
              onPressed: loadSampleMusicxml,
              tintBg: const Color(0xFFEAF4F3),
              textColor: UITheme.tealShadow,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
            StorybookSoftButton(
              key: const Key('import_sample_midi'),
              label: smallMob ? 'Sample MIDI' : 'Sample MIDI (2-Hand Etude)',
              onPressed: loadSampleMidi,
              tintBg: UITheme.orangeTint,
              textColor: UITheme.orangeShadow,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 44,
            ),
          ],
        ),
        const SizedBox(height: 10),
        _titleField(_fileTitle, const Key('import_file_title'), smallMob),
        if (has) ...[
          const SizedBox(height: 8),
          Wrap(
            key: const Key('import_file_meta'),
            spacing: 6,
            runSpacing: 6,
            children: [
              StorybookPill(text: 'Key: $keySig', backgroundColor: UITheme.skyTint, textColor: UITheme.blueShadow, fontSize: 12),
              StorybookPill(text: 'Time: $timeSig', backgroundColor: UITheme.sageTint, textColor: UITheme.greenShadow, fontSize: 12),
              StorybookPill(text: '$bpm BPM', backgroundColor: UITheme.goldTint, textColor: UITheme.orangeShadow, fontSize: 12),
              StorybookPill(text: 'RH: $fileRhCount notes', backgroundColor: const Color(0xFFF1ECF7), textColor: UITheme.purpleShadow, fontSize: 12),
              StorybookPill(text: 'LH: $fileLhCount notes', backgroundColor: const Color(0xFFEAF4F3), textColor: UITheme.tealShadow, fontSize: 12),
            ],
          ),
        ],
        const SizedBox(height: 8),
        _status(_fileStatus, _fileStatusColor, key: const Key('import_file_status')),
        const SizedBox(height: 10),
        _paper(
          key: const Key('import_file_preview'),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: const BoxDecoration(
                  color: UITheme.goldTint,
                  border: Border(bottom: BorderSide(color: UITheme.borderHairline)),
                ),
                child: Text(
                  has
                      ? 'Key: $keyLabel · $timeSig · ${_fileLh.isNotEmpty ? 'RH + LH' : 'Melody'}'
                          '${_fileRh.length > 16 ? ' · first 16 of ${_fileRh.length}' : ''}'
                      : 'Sheet preview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyBoldStyle(size: 12, color: UITheme.textDark),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: has
                    ? Column(
                        children: [
                          StaffWidget(
                            key: const Key('import_file_rh_staff'),
                            midis: rhMidis,
                            durations: rhDurs,
                            clef: 'treble',
                            keySignature: keySig,
                            timeSignature: timeSig,
                            preferFlats: prefersFlats,
                            colorNotes: AppState.instance.shouldUseColorNotes,
                            height: smallMob ? 120 : 134,
                          ),
                          if (_fileLh.isNotEmpty)
                            StaffWidget(
                              key: const Key('import_file_lh_staff'),
                              midis: lhMidis,
                              durations: lhDurs,
                              clef: 'bass',
                              keySignature: keySig,
                              timeSignature: timeSig,
                              preferFlats: prefersFlats,
                              colorNotes: AppState.instance.shouldUseColorNotes,
                              height: smallMob ? 120 : 134,
                            ),
                        ],
                      )
                    : SizedBox(
                        height: smallMob ? 120 : 160,
                        child: Center(
                          child: Text(
                            'Real Grand Staff notation (RH + LH) appears here after import.',
                            textAlign: TextAlign.center,
                            style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFileFooter(bool smallMob) {
    final has = _fileRh.isNotEmpty;
    return Row(
      children: [
        StorybookButton(
          key: const Key('import_file_preview_btn'),
          label: _filePreviewPlaying
              ? (smallMob ? '■ Stop' : '■ Stop Preview')
              : (smallMob ? '▶ Hear Preview' : '▶ Preview Audio'),
          onPressed: has ? _toggleFilePreview : null,
          fillColor: _filePreviewPlaying ? UITheme.red : UITheme.blue,
          fontSize: smallMob ? 15 : 14,
          radius: 12,
          height: smallMob ? 52 : 48,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StorybookButton(
            key: const Key('import_save_file'),
            label: smallMob ? 'SAVE & PLAY IN SONGBOOK!' : 'Save & Play in Songbook →',
            onPressed: has ? saveFileSong : null,
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: smallMob ? 14 : 15,
            radius: 12,
            height: smallMob ? 52 : 48,
            expand: true,
          ),
        ),
      ],
    );
  }

  // ---------------- Record UI ----------------

  Widget _buildRecordBody(bool wide, bool smallMob) {
    final ctrlH = smallMob ? 46.0 : 42.0;
    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _select<int>(
          key: const Key('import_rec_bpm'),
          width: 118,
          height: ctrlH,
          value: _recBpm,
          items: {
            for (final b in SheetMusicImportDialog.recBpmOptions) b: '$b BPM',
          },
          onChanged: (v) {
            if (_recState != 0) return;
            setState(() => _recBpm = v);
          },
        ),
        _select<String>(
          key: const Key('import_rec_ts'),
          width: 84,
          height: ctrlH,
          value: _recTs,
          items: {
            for (final t in SheetMusicImportDialog.recTsOptions) t: t,
          },
          onChanged: (v) {
            if (_recState != 0) return;
            setState(() => _recTs = v);
          },
        ),
        StorybookSoftButton(
          key: const Key('import_rec_grid'),
          label: _recQuant <= 0.5 ? 'Grid: 1/8' : 'Grid: 1/4',
          onPressed: _recState != 0
              ? null
              : () {
                  setState(() => _recQuant = _recQuant <= 0.5 ? 1.0 : 0.5);
                  if (_frames.isNotEmpty) _transcribe();
                },
          tintBg: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: 13,
          radius: 12,
          height: ctrlH,
        ),
        StorybookSoftButton(
          key: const Key('import_rec_click'),
          label: _recClick ? 'Click: ON' : 'Click: OFF',
          onPressed: _recState != 0 ? null : () => setState(() => _recClick = !_recClick),
          tintBg: _recClick ? UITheme.sageTint : UITheme.bgSubtle,
          textColor: _recClick ? UITheme.greenShadow : UITheme.textMuted,
          fontSize: 13,
          radius: 12,
          height: ctrlH,
        ),
      ],
    );

    final recLabel = _recState == 0
        ? (smallMob ? '● Record' : '● Record Melody')
        : (_recState == 1
            ? '■ Cancel Count-In'
            : (smallMob ? '■ Stop & Make Sheet' : '■ Stop & Make Sheet Music'));

    final (previewMidis, previewDurs) = _extractPreviewStaff(_recRh);
    final recKey = '${_recorded['key_signature'] ?? 'C'}';
    final recTs = '${_recorded['time_signature'] ?? _recTs}';
    final pitched = previewMidis.where((m) => m >= 0).toList();
    final avgMidi = pitched.isEmpty ? 60.0 : pitched.fold<int>(0, (a, b) => a + b) / pitched.length;
    final recClef = pitched.isNotEmpty && avgMidi < 56 ? 'bass' : 'treble';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            children: [
              Expanded(child: _titleField(_recTitle, const Key('import_rec_title'), smallMob)),
              const SizedBox(width: 8),
              controls,
            ],
          )
        else ...[
          _titleField(_recTitle, const Key('import_rec_title'), smallMob),
          const SizedBox(height: 8),
          controls,
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StorybookButton(
              key: const Key('import_rec_record'),
              label: recLabel,
              onPressed: _onRecordPressed,
              fillColor: UITheme.red,
              shadowColor: UITheme.redShadow,
              fontSize: 15,
              radius: 12,
              height: smallMob ? 48 : 46,
            ),
            StorybookSoftButton(
              key: const Key('import_rec_demo_hum'),
              label: 'Try Demo Hum',
              onPressed: _recState == 0 ? loadDemoHum : null,
              tintBg: const Color(0xFFEAF4F3),
              textColor: UITheme.tealShadow,
              fontSize: 14,
              radius: 12,
              height: smallMob ? 48 : 46,
            ),
            Container(
              key: const Key('import_rec_pill'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: _recPillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _recPillFg.withValues(alpha: 0.25)),
              ),
              child: Text(
                _recPill,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(size: 12, color: _recPillFg),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: VocalPitchLaneWidget(
                controller: _lane,
                compactMode: true,
                height: smallMob ? 112 : 118,
              ),
            ),
            Positioned(
              right: 8,
              top: 6,
              child: StorybookPill(
                key: const Key('import_rec_heard'),
                text: 'Heard: $_heardNote',
                backgroundColor: UITheme.twilightDeep,
                textColor: const Color(0xFF9FE3F5),
                borderColor: UITheme.twilightBorder,
                fontSize: 12,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _status(_recStatus, _recStatusColor, key: const Key('import_rec_status')),
        const SizedBox(height: 10),
        _paper(
          key: const Key('import_rec_staff'),
          child: _recRh.isEmpty
              ? SizedBox(
                  height: smallMob ? 84 : 134,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'Your quantized sheet music (with auto chords) appears here.',
                        textAlign: TextAlign.center,
                        style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
                      ),
                    ),
                  ),
                )
              : StaffWidget(
                  midis: previewMidis,
                  durations: previewDurs,
                  clef: recClef,
                  keySignature: recKey,
                  timeSignature: recTs,
                  preferFlats: _recorded['prefer_flats'] == true ||
                      MusicTheory.getKeySignatureInfo(recKey)['prefer_flats'] == true,
                  colorNotes: AppState.instance.shouldUseColorNotes,
                  height: smallMob ? 120 : 140,
                ),
        ),
      ],
    );
  }

  Widget _buildRecordFooter(bool smallMob) {
    final has = SheetMusicImportDialog.countPitched(_recRh) > 0;
    final h = smallMob ? 52.0 : 48.0;
    final hear = StorybookButton(
      key: const Key('import_rec_hear'),
      label: _recPreviewPlaying
          ? (smallMob ? '■ Stop' : '■ Stop Audio')
          : (smallMob ? '▶ Hear' : '▶ Hear Melody'),
      onPressed: has ? _toggleRecPreview : null,
      fillColor: _recPreviewPlaying ? UITheme.red : UITheme.blue,
      fontSize: smallMob ? 15 : 14,
      radius: 12,
      height: h,
      expand: smallMob,
    );
    Widget oct(String label, int d, Key key) => StorybookOutlineButton(
          key: key,
          label: label,
          onPressed: has ? () => _transposeRecorded(d) : null,
          fontSize: 14,
          radius: 12,
          height: h,
        );
    final save = StorybookButton(
      key: const Key('import_save_recorded'),
      label: smallMob ? 'SAVE & PLAY IN SONGBOOK!' : 'Save & Learn in Songbook!',
      onPressed: has ? saveRecordedSong : null,
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: smallMob ? 14 : 15,
      radius: 12,
      height: h,
      expand: true,
    );
    if (smallMob) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: hear),
            const SizedBox(width: 8),
            oct('-1 Oct', -1, const Key('import_rec_oct_down')),
            const SizedBox(width: 8),
            oct('+1 Oct', 1, const Key('import_rec_oct_up')),
          ]),
          const SizedBox(height: 8),
          save,
        ],
      );
    }
    return Row(
      children: [
        hear,
        const SizedBox(width: 8),
        oct('-1 Oct', -1, const Key('import_rec_oct_down')),
        const SizedBox(width: 8),
        oct('+1 Oct', 1, const Key('import_rec_oct_up')),
        const SizedBox(width: 10),
        Expanded(child: save),
      ],
    );
  }
}
