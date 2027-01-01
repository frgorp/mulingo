// Interactive Pop Song Workshop & Backing Band Screen ("Pop Band" tab).
//
// Bridges beginners from isolated drills -> playing full multi-section pop songs:
//  - Verse / Pre-Chorus / Chorus chord charts + Nashville Roman numerals (I, V, vi, IV)
//  - Real syncopated Pop melodies (beamed eighths, rests, ties) & transposed key
//    signatures on StaffWidget
//  - Live procedural Pop Backing Band (Kick, Snare, Hi-Hat + Bassline)
//  - Key & Capo Transposer (play any pop key using easy C or G shapes + Capo helper)
//  - Section Looper (Full Song / Loop Verse / Loop Pre-Chorus / Loop Chorus) + Tempo
//    Trainer (56–136 BPM)
//  - Animated strumming (↓/↑) & Piano comping (BASS/CHORD) groove coach
//  - 1-Tap Smart Chord Pads (Piano / Guitar / Ukulele), validated piano chord scoring,
//    natural swipe-to-strum on the fretboards
//  - 3-Stage Reading Scaffolding (Guided / Bridge / Sight-Read), native USB/BT MIDI input,
//    and the strict 3-tier instrument notation policy (AGENTS.md §4A):
//      * set-pitch instruments -> staff only (never a pitch bar)
//      * violin / cello        -> staff + thin pitch bar
//      * voice                 -> live vocal pitch lane + thin meter only (NO staff)
//
// Performance: the band clock is a Ticker that only runs while the band plays; all
// mic / MIDI subscriptions and the ticker are released in dispose().

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/fingering_guide.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/pop_song_catalog.dart';
import '../dsp/acoustic_coach.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/fingering_guide_strip.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/pop_band_stage_widget.dart';
import '../widgets/song_picker_dialog.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

class PopStageScreen extends StatefulWidget {
  const PopStageScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.initialSongId = 'starlight_anthem',
    this.onCelebrationRequested,
  });

  final MulingoRouter router;

  /// Pop song shown on first build (any `PopSongCatalog.songs` id).
  final String initialSongId;

  /// Fired when a full song is completed (e.g. confetti burst in the shell).
  final VoidCallback? onCelebrationRequested;

  // Responsive breakpoints measured on the screen's own width.
  static const double compactHeaderWidth = 680.0;
  static const double narrowCapoWidth = 540.0;
  static const double stackStageWidth = 720.0;
  static const double stackStrumWidth = 500.0;
  static const double chordPadMobileWidth = 560.0;

  static const double minBpm = 56.0;
  static const double maxBpm = 136.0;

  @override
  State<PopStageScreen> createState() => PopStageScreenState();
}

class PopStageScreenState extends State<PopStageScreen> with SingleTickerProviderStateMixin {
  // --- Song / transport state ---
  String _songId = 'starlight_anthem';
  int _transposeSemis = 0;
  String _sectionMode = 'all'; // "all" or a section id ("verse", "prechorus", "chorus")
  double _bpm = 106.0;
  bool _bandOn = true;
  int _cueStage = AppState.cueStageGuided;
  bool _hideCues = false;
  bool _optionsExpanded = false;
  bool _wasMobile = false;
  String _builtInst = '';
  String _lastVocalRangeSig = '';
  String _lastPracticeMode = AppState.practiceModeTouch;
  bool _showVirtualInst = false;
  bool _bridgePeekFingering = false;

  List<Map<String, dynamic>> _bars = <Map<String, dynamic>>[];
  bool _isPlaying = false;
  bool _isPreviewing = false;
  bool _preparingAudio = false;
  int _prepToken = 0;
  String _prepLabel = 'Caching band audio…';
  double? _prepProgress;
  String? _prepDetail;
  AudioTrackSpec? _activeTrackSpec;
  bool _usesTrackAudio = false;
  double _trackElapsedSec = 0.0;
  double _trackCountInSec = 0.0;
  double _trackSectionDurSec = 0.0;
  double _loopOffsetSec = 0.0;
  bool _awaitingLoopReset = false;
  double _countInBeats = 0.0;
  int _lastCountTick = -1;
  int _countInNum = 0;
  int _barIdx = 0;
  int _slotIdx = -1; // 0..7 eighth-note slots per bar
  double _clockSec = 0.0;
  int _audioSlotTotal = -1;
  int _visualSlotTotal = -1;
  int _hits = 0;
  int _hitFlashSerial = 0;
  bool _micStarted = false;

  // --- Result card ---
  bool _showResult = false;
  int _resultStars = 1;
  int _resultBarsHit = 0;

  // --- Instrument handles ---
  final GlobalKey<PianoWidgetState> _pianoKey = GlobalKey<PianoWidgetState>();
  final GlobalKey<FrettedBoardState> _fretKey = GlobalKey<FrettedBoardState>();
  final PitchMeterController _meter = PitchMeterController();
  final VocalPitchLaneController _vocal = VocalPitchLaneController(allowOctaveEquiv: true);
  final ToneCoachController _tone = ToneCoachController();
  List<int> _pianoWrong = const <int>[];
  double _liveMidiFloat = -1.0;
  bool _liveDetected = false;
  bool _strumFromButton = false;

  // --- Clock / subscriptions ---
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  StreamSubscription<MidiNoteEvent>? _midiSub;
  bool _visible = true;
  double _width = 1280.0;

  // ===========================================================================
  // Public read-only API (tests / SongsHub)
  // ===========================================================================

  String get songId => _songId;
  int get transposeSemis => _transposeSemis;
  String get sectionMode => _sectionMode;
  double get bpm => _bpm;
  bool get bandOn => _bandOn;
  bool get isOptionsExpanded => _optionsExpanded;
  bool get isPlaying => _isPlaying;
  bool get isPreviewing => _isPreviewing;
  bool get isPreparingAudio => _preparingAudio;
  int get hits => _hits;
  int get barIndex => _barIdx;
  int get slotIndex => _slotIdx;
  List<Map<String, dynamic>> get bars => List<Map<String, dynamic>>.unmodifiable(_bars);

  /// Current Key & Capo helper text shown in the capo pill.
  String get capoText => _capoText();

  /// Slim 1-line summary shown on `< 560dp` phones when `⚙ Options ▾` is collapsed.
  String get mobileOptionsSummary => _mobileSummaryText();

  void setOptionsExpanded(bool expanded) => setState(() => _optionsExpanded = expanded);

  bool get isVirtualInstrumentCollapsed => _isVirtualCollapsed();

  void setVirtualInstrumentVisible(bool show) => setState(() => _showVirtualInst = show);

  bool _isVirtualCollapsed() {
    final app = AppState.instance;
    final inst = app.activeInstrument;
    if (_hideCues) return false;
    if (MusicTheory.getNotationMode(inst) == MusicTheory.notationPitchBarOnly) return false;
    return app.practiceInputMode != AppState.practiceModeTouch && !_showVirtualInst;
  }

  /// Unique chord symbols of the active chart (the Smart Chord Pads).
  List<String> get songChords => _uniqueSongChords();

  // ===========================================================================
  // Lifecycle
  // ===========================================================================

  @override
  void initState() {
    super.initState();
    final app = AppState.instance;
    _cueStage = app.cueStage;
    _hideCues = _cueStage >= AppState.cueStageSightRead;
    _builtInst = app.activeInstrument;
    _lastPracticeMode = app.practiceInputMode;
    _lastVocalRangeSig = _vocalRangeSig();
    _selectSong(widget.initialSongId, notify: false);
    app.addListener(_onAppStateChanged);
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    _midiSub = MidiInputEngine.instance.noteStream.listen((e) {
      if (e.isNoteOn) _onMidiNoteOn(e.midi, e.normalizedVelocity);
    });
  }

  @override
  void dispose() {
    _prepToken++;
    AppState.instance.removeListener(_onAppStateChanged);
    _micSub?.cancel();
    _midiSub?.cancel();
    if (_ticker.isActive) _ticker.stop();
    _ticker.dispose();
    final wasPlaying = _isPlaying || _isPreviewing || AudioEngine.instance.isTrackPlaying;
    final stopMic = _micStarted;
    _isPlaying = false;
    _isPreviewing = false;
    _preparingAudio = false;
    _activeTrackSpec = null;
    _micStarted = false;
    teardownLiveAudio(stopMic: stopMic, stopAudio: wasPlaying, notifyAudio: false);
    _meter.dispose();
    _vocal.dispose();
    _tone.dispose();
    super.dispose();
  }

  String _vocalRangeSig() {
    final app = AppState.instance;
    final pr = app.getPersonalVocalRange();
    return '${app.vocalRangeId}:${pr['calibrated']}:${pr['low']}:${pr['high']}:${pr['comfortable_home']}';
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final app = AppState.instance;
    final inst = app.activeInstrument;
    final stage = app.cueStage;
    final mode = app.practiceInputMode;
    final vrSig = _vocalRangeSig();
    if (inst != _builtInst ||
        stage != _cueStage ||
        mode != _lastPracticeMode ||
        vrSig != _lastVocalRangeSig) {
      if (inst != _builtInst) {
        stopPopJam(notify: false);
        _tone.reset();
        _showVirtualInst = false;
        _bridgePeekFingering = false;
      }
      if (mode != _lastPracticeMode) {
        _lastPracticeMode = mode;
        if (mode != AppState.practiceModeTouch) _showVirtualInst = false;
      }
      if (stage != _cueStage) {
        _bridgePeekFingering = false;
      }
      _builtInst = inst;
      _cueStage = stage;
      _hideCues = _cueStage >= AppState.cueStageSightRead;
      _lastVocalRangeSig = vrSig;
      _pianoWrong = const <int>[];
    }
    setState(() {});
    _syncTargets();
  }

  /// Re-reads the active instrument and cue stage from AppState.
  void refresh() => _onAppStateChanged();

  // ===========================================================================
  // Song / key / section / tempo selection
  // ===========================================================================

  void selectSong(String songId) => _selectSong(songId);

  void _selectSong(String songId, {bool notify = true}) {
    stopPopJam(notify: notify);
    final song = PopSongCatalog.getSong(songId);
    _songId = '${song['id']}';
    _bpm = ((song['bpm'] as num?) ?? 104).toDouble();
    _showResult = false;
    if (_sectionMode != 'all' && !_songSectionIds(song).contains(_sectionMode)) {
      _sectionMode = 'all';
    }
    _rebuildChart();
    if (notify && mounted) setState(() {});
  }

  void selectSectionMode(String mode) {
    stopPopJam();
    final song = PopSongCatalog.getSong(_songId);
    _sectionMode = (mode == 'all' || _songSectionIds(song).contains(mode)) ? mode : 'all';
    _rebuildChart();
    setState(() {});
  }

  void selectKey(int semis) {
    stopPopJam();
    _transposeSemis = semis;
    _rebuildChart();
    setState(() {});
  }

  /// Steps the Key Transposer through `MusicTheory.popKeys` (dir = -1 / +1, wrapping).
  void stepKey(int dir) {
    const keys = MusicTheory.popKeys;
    var idx = keys.indexWhere((k) => (k['semis'] as int) == _transposeSemis);
    if (idx < 0) idx = 0;
    final next = MusicTheory.posMod(idx + (dir < 0 ? -1 : 1), keys.length);
    selectKey(keys[next]['semis'] as int);
  }

  void adjustBpm(double delta) {
    setState(() {
      final oldBpm = _bpm;
      _bpm = (_bpm + delta).clamp(PopStageScreen.minBpm, PopStageScreen.maxBpm).toDouble();
      if ((_isPlaying || _isPreviewing) && _clockSec > 0.0 && _bpm > 0.0) {
        _clockSec = _clockSec * (oldBpm / _bpm);
      }
    });
  }

  void toggleBand() => setState(() => _bandOn = !_bandOn);

  void cycleCueStage() {
    final next = (AppState.instance.cueStage + 1) % 3;
    AppState.instance.setCueStage(next);
    // The AppState listener rebuilds; also handle a profile-less state gracefully.
    if (_cueStage != next) {
      setState(() {
        _cueStage = next;
        _hideCues = _cueStage >= AppState.cueStageSightRead;
      });
      _syncTargets();
    }
  }

  static List<String> _songSectionIds(Map<String, dynamic> song) => [
        for (final s in (song['sections'] as List?) ?? const <dynamic>[]) '${(s as Map)['id']}',
      ];

  void _rebuildChart() {
    _bars = PopSongCatalog.buildChart(_songId, _transposeSemis, _sectionMode);
    _barIdx = 0;
    _slotIdx = -1;
    _hits = 0;
    _pianoWrong = const <int>[];
    _syncTargets();
  }

  Future<void> _openSongPicker() async {
    final res = await SongPickerDialog.showPop(context, _songId);
    if (!mounted) return;
    if (res is String && res.isNotEmpty) _selectSong(res);
  }

  String _capoText() {
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    if (mod.supportsCapo) {
      final cap = MusicTheory.capoSuggestion(_transposeSemis, inst);
      final capo = (cap['capo'] as num?)?.toInt() ?? 0;
      final shapeKey = '${cap['shape_key'] ?? 'C'}';
      if (capo == 0) return 'No Capo · Key of $shapeKey shapes';
      return 'Capo $capo → Key of $shapeKey shapes';
    }
    final kname = MusicTheory.transposeChordSymbol('C', _transposeSemis);
    final sign = _transposeSemis >= 0 ? '+' : '';
    return 'Key of $kname ($sign$_transposeSemis st)';
  }

  String _mobileSummaryText() {
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final kname = MusicTheory.transposeChordSymbol('C', _transposeSemis);
    if (mod.supportsCapo) {
      final cap = MusicTheory.capoSuggestion(_transposeSemis, inst);
      final capo = (cap['capo'] as num?)?.toInt() ?? 0;
      final capoTxt = capo > 0 ? 'Capo $capo' : 'No Capo';
      return 'Key: $kname · $capoTxt · ${_bpm.round()} BPM';
    }
    final bandTag = _bandOn ? '' : ' · Band OFF';
    return 'Key: $kname · ${_bpm.round()} BPM$bandTag';
  }

  // ===========================================================================
  // Per-bar derived targets
  // ===========================================================================

  Map<String, dynamic>? get _currentBar =>
      _bars.isEmpty ? null : _bars[_barIdx.clamp(0, _bars.length - 1)];

  /// Computes a clean song-wide octave shift for melody folding so each
  /// instrument stays inside its playable range with smooth contour.
  int _chartMelodyShift(String instId) {
    final mod = InstrumentRegistry.getModule(instId);
    final baseShift = mod.popMelodyShift;
    final rawMidis = <int>[];
    for (final bar in _bars) {
      final evs = (bar['melody_events'] as List?) ?? const <dynamic>[];
      if (evs.isNotEmpty) {
        for (final raw in evs) {
          final ev = raw as Map;
          final m = (ev['midi'] as num?)?.toInt() ?? -1;
          if (ev['is_rest'] != true && m >= 0) rawMidis.add(m + baseShift);
        }
      } else {
        for (final m in (bar['melody'] as List?) ?? const <dynamic>[]) {
          if (m is num && m.toInt() >= 0) rawMidis.add(m.toInt() + baseShift);
        }
      }
    }
    if (rawMidis.isEmpty) return baseShift;
    final minM = rawMidis.reduce(math.min);
    final maxM = rawMidis.reduce(math.max);

    if (instId == MusicTheory.instrumentVoice) {
      final pr = AppState.instance.getPersonalVocalRange();
      final vr = MusicTheory.getVocalRange(AppState.instance.vocalRangeId);
      final lo = pr['calibrated'] == true ? (pr['low'] as num).toInt() : (vr['min_midi'] as num).toInt();
      final hi = pr['calibrated'] == true ? (pr['high'] as num).toInt() : (vr['max_midi'] as num).toInt();
      final center = 0.5 * (lo + hi);
      var bestOct = 0;
      var bestScore = double.infinity;
      for (final oct in const [-24, -12, 0, 12, 24]) {
        var score = 0.0;
        for (final m in rawMidis) {
          final v = m + oct;
          if (v < lo) score += (lo - v) * 4.0;
          if (v > hi) score += (v - hi) * 4.0;
          score += (v - center).abs() * 0.1;
        }
        if (score < bestScore) {
          bestScore = score;
          bestOct = oct;
        }
      }
      return baseShift + bestOct;
    }
    if (instId == MusicTheory.instrumentGuitar) {
      return maxM > 72 ? baseShift - 12 : baseShift;
    }
    if (instId == MusicTheory.instrumentFlute) {
      return (minM < 60 && maxM + 12 <= 88) ? baseShift + 12 : baseShift;
    }
    if (instId == MusicTheory.instrumentTrumpet) {
      if (_transposeSemis >= 7 || maxM > 82) return baseShift - 12;
      return baseShift;
    }
    if (instId == MusicTheory.instrumentCello) {
      return maxM > 69 ? baseShift - 12 : baseShift;
    }
    if (instId == MusicTheory.instrumentDizi) {
      return maxM > 93 ? baseShift - 12 : baseShift;
    }
    return baseShift;
  }

  /// Applies instrument-safe melody folding to a transposed melody MIDI.
  int _adaptMelodyMidi(int rawMidi, String instId, [int? cachedShift]) {
    var m = rawMidi + (cachedShift ?? _chartMelodyShift(instId));
    switch (instId) {
      case MusicTheory.instrumentGuitar:
        while (m > 72) {
          m -= 12;
        }
        while (m < 40) {
          m += 12;
        }
      case MusicTheory.instrumentFlute:
        while (m < 60) {
          m += 12;
        }
        while (m > 88) {
          m -= 12;
        }
      case MusicTheory.instrumentTrumpet:
        while (m > 82) {
          m -= 12;
        }
        while (m < 54) {
          m += 12;
        }
      case MusicTheory.instrumentCello:
        while (m > 69) {
          m -= 12;
        }
        while (m < 36) {
          m += 12;
        }
      case MusicTheory.instrumentDizi:
        while (m > 93) {
          m -= 12;
        }
        while (m < 69) {
          m += 12;
        }
      case MusicTheory.instrumentVoice:
        final pr = AppState.instance.getPersonalVocalRange();
        final vr = MusicTheory.getVocalRange(AppState.instance.vocalRangeId);
        final lo = pr['calibrated'] == true
            ? (pr['low'] as num).toInt()
            : (vr['min_midi'] as num).toInt();
        final hi = pr['calibrated'] == true
            ? (pr['high'] as num).toInt()
            : (vr['max_midi'] as num).toInt();
        while (m > hi && m - 12 >= lo) {
          m -= 12;
        }
        while (m < lo && m + 12 <= hi) {
          m += 12;
        }
        if (m < lo || m > hi) {
          final pc = MusicTheory.posMod(m, 12);
          var best = m.clamp(lo, hi);
          var bestDist = 999;
          for (var cand = lo; cand <= hi; cand++) {
            if (MusicTheory.posMod(cand, 12) == pc) {
              final d = (cand - m).abs();
              if (d < bestDist) {
                bestDist = d;
                best = cand;
              }
            }
          }
          m = best;
        }
    }
    return m;
  }

  int _activeSyncopatedMidi(Map<String, dynamic> b, String instId) {
    final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
    final slotBeat = math.max(0, _slotIdx) * 0.5;
    final shift = _chartMelodyShift(instId);
    if (melEvents.isNotEmpty) {
      var best = -1;
      for (final raw in melEvents) {
        final ev = raw as Map;
        final midi = (ev['midi'] as num?)?.toInt() ?? -1;
        if (ev['is_rest'] == true || midi < 0) continue;
        final eb = (ev['beat'] as num?)?.toDouble() ?? 0.0;
        if (best < 0) best = _adaptMelodyMidi(midi, instId, shift);
        if (eb <= slotBeat + 0.05) best = _adaptMelodyMidi(midi, instId, shift);
      }
      if (best >= 0) return best;
    }
    final mel = (b['melody'] as List?) ?? const <dynamic>[];
    if (mel.isEmpty) return _adaptMelodyMidi(60, instId, shift);
    final beatInBar = (math.max(0.0, _slotIdx.toDouble()) / 2.0).floor().clamp(0, mel.length - 1);
    return _adaptMelodyMidi((mel[beatInBar] as num).toInt(), instId, shift);
  }

  /// Pushes the active bar's melody target into the persistent pitch controllers.
  void _syncTargets() {
    final b = _currentBar;
    if (b == null) return;
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final m = _activeSyncopatedMidi(b, inst);
    final nmode = mod.notationMode;
    if (nmode != MusicTheory.notationStaffOnly) {
      _meter.preferFlats = mod.preferFlats;
      if (nmode == MusicTheory.notationPitchBarOnly) {
        final pr = AppState.instance.getPersonalVocalRange();
        final vr = MusicTheory.getVocalRange(AppState.instance.vocalRangeId);
        final home = pr['calibrated'] == true
            ? (pr['comfortable_home'] as num?)?.toInt() ?? 60
            : (vr['home_midi'] as num?)?.toInt() ?? 60;
        _meter.tonicMidi = home;
        _vocal.tonicMidi = home;
      }
      if (_meter.targetMidi != m || _meter.instrumentId != inst) {
        _meter.setTargetMidi(m, instrumentId: inst);
      }
      if (nmode == MusicTheory.notationPitchBarOnly) _vocal.setLiveTarget(m);
    }
  }

  // ===========================================================================
  // Transport & Full-Track Audio Pre-Caching
  // ===========================================================================

  void togglePlay() {
    if (_isPlaying || _preparingAudio) {
      stopPopJam();
    } else {
      startPopJam();
    }
  }

  void togglePreview() {
    if (_isPreviewing || _preparingAudio) {
      stopPopJam();
    } else {
      startPreview();
    }
  }

  List<String> _requiredPopTimbres() {
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    return <String>{mod.timbre, 'piano'}.toList();
  }

  bool _shouldUseMicForJam() {
    final inst = AppState.instance.activeInstrument;
    return _hideCues || InstrumentRegistry.getModule(inst).usesMicByDefault;
  }

  void _startMicIfNeeded() {
    if (!_shouldUseMicForJam()) return;
    final inst = AppState.instance.activeInstrument;
    _micStarted = true;
    MicPitchEngine.instance.clearSuppression();
    unawaited(MicPitchEngine.instance.startListening(instrumentId: inst).catchError((_) => false));
  }

  void _onPrepProgress(int token, double progress, String stage) {
    if (!mounted || token != _prepToken) return;
    final prev = _prepProgress;
    if (prev != null && (progress - prev).abs() < 0.01 && stage == _prepDetail) return;
    safeSetState(this, () {
      _prepProgress = progress;
      _prepDetail = stage;
    });
  }

  static void _appendChordTrackEvents(
    List<AudioTrackEvent> out,
    List<int> midis, {
    required double startSec,
    required double durationSec,
    required String timbre,
    double volume = 0.72,
    double strumStep = 0.018,
  }) {
    if (midis.isEmpty) return;
    final vel = volume / math.max(1.0, math.sqrt(midis.length) * 0.65);
    for (var i = 0; i < midis.length; i++) {
      out.add(AudioTrackEvent(
        startSec: startSec + i * strumStep,
        durationSec: durationSec,
        midi: midis[i],
        timbre: timbre,
        volume: vel,
        kind: 'note',
      ));
    }
  }

  void _appendBackingBandSlotEvents(
    List<AudioTrackEvent> out,
    int bIdx,
    int slot,
    double tSec,
    double eighthSec, {
    required bool playMelodyGuide,
    required bool includeCompingGroove,
  }) {
    if (_bars.isEmpty) return;
    final song = PopSongCatalog.getSong(_songId);
    final grooveId = '${song['groove_id']}';
    final groove = MusicTheory.popGrooves[grooveId] ?? MusicTheory.popGrooves['island_strum']!;
    final b = _bars[bIdx.clamp(0, _bars.length - 1)];
    final chordSym = '${b['chord'] ?? 'C'}';
    final ch = MusicTheory.chordSymbolToMidis(chordSym, 4);
    var bassRoot = ch[0] - 24; // Deep pop bass register (C2..B2)
    while (bassRoot < 36) {
      bassRoot += 12;
    }

    // Procedural Pop Drums (Kick / Snare / Hi-Hat)
    if (grooveId == 'ballad_pulse') {
      if (slot == 0 || slot == 4) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.16, timbre: 'kick', volume: 0.75, kind: 'drum'));
      }
      if (slot == 2 || slot == 6) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.14, timbre: 'snare', volume: 0.55, kind: 'drum'));
      }
      if (slot.isEven) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.05, timbre: 'hihat', volume: 0.45 * 0.55, kind: 'drum'));
      }
    } else if (grooveId == 'island_strum') {
      if (slot == 0 || slot == 5) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.16, timbre: 'kick', volume: 0.78, kind: 'drum'));
      }
      if (slot == 2 || slot == 6) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.14, timbre: 'snare', volume: 0.60, kind: 'drum'));
      }
      out.add(AudioTrackEvent(
        startSec: tSec,
        durationSec: 0.05,
        timbre: 'hihat',
        volume: (slot.isEven ? 0.50 : 0.30) * 0.55,
        kind: 'drum',
      ));
    } else {
      if (slot == 0 || slot == 4 || (grooveId == 'upbeat_bounce' && slot == 5)) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.16, timbre: 'kick', volume: 0.85, kind: 'drum'));
      }
      if (slot == 2 || slot == 6) {
        out.add(AudioTrackEvent(startSec: tSec, durationSec: 0.14, timbre: 'snare', volume: 0.72, kind: 'drum'));
      }
      out.add(AudioTrackEvent(
        startSec: tSec,
        durationSec: 0.05,
        timbre: 'hihat',
        volume: (slot.isEven ? 0.55 : 0.32) * 0.55,
        kind: 'drum',
      ));
    }

    // Warm Pop Bassline on beat 1 & beat 3 (and 5th bounce on slot 6)
    if (slot == 0) {
      out.add(AudioTrackEvent(startSec: tSec, durationSec: eighthSec * 3.8, midi: bassRoot, timbre: 'bass', volume: 0.78, kind: 'note'));
    } else if (slot == 4) {
      out.add(AudioTrackEvent(startSec: tSec, durationSec: eighthSec * 2.2, midi: bassRoot, timbre: 'bass', volume: 0.65, kind: 'note'));
    } else if (slot == 6) {
      out.add(AudioTrackEvent(startSec: tSec, durationSec: eighthSec * 1.8, midi: bassRoot + 7, timbre: 'bass', volume: 0.55, kind: 'note'));
    }

    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);

    // Subtle backing comping groove for melody instruments (or light bar-1 pad for chord players).
    if (includeCompingGroove) {
      final pSlots = groove['piano_slots'] as List?;
      final mark = (pSlots != null && slot < pSlots.length) ? '${pSlots[slot]}' : '';
      if (!mod.isChordInstrument && !mod.supportsTwoHand) {
        if (mark.isNotEmpty) {
          _appendChordTrackEvents(
            out,
            ch,
            startSec: tSec,
            durationSec: eighthSec * 1.9,
            timbre: 'piano',
            volume: 0.36,
            strumStep: 0.012,
          );
        }
      } else if (slot == 0) {
        _appendChordTrackEvents(
          out,
          ch,
          startSec: tSec,
          durationSec: eighthSec * 3.2,
          timbre: 'piano',
          volume: 0.22,
          strumStep: 0.012,
        );
      }
    }

    // Soft syncopated melody guide note for mic-driven melody instruments.
    if (!playMelodyGuide || !mod.usesMicByDefault) return;
    final shift = _chartMelodyShift(inst);
    final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
    final slotBeat = slot * 0.5;
    if (melEvents.isNotEmpty) {
      for (final raw in melEvents) {
        final ev = raw as Map;
        final midi = (ev['midi'] as num?)?.toInt() ?? -1;
        if (ev['is_rest'] == true || midi < 0) continue;
        if ((((ev['beat'] as num?)?.toDouble() ?? -1.0) - slotBeat).abs() < 0.05) {
          final durSlots = math.max(1.0, ((ev['beats'] as num?)?.toDouble() ?? 1.0) * 2.0);
          out.add(AudioTrackEvent(
            startSec: tSec,
            durationSec: eighthSec * durSlots * 0.9,
            midi: _adaptMelodyMidi(midi, inst, shift),
            timbre: 'piano',
            volume: 0.32,
            kind: 'note',
          ));
          break;
        }
      }
    } else if (slot.isEven) {
      final mel = (b['melody'] as List?) ?? const <dynamic>[];
      final mIdx = slot ~/ 2;
      if (mIdx < mel.length) {
        out.add(AudioTrackEvent(
          startSec: tSec,
          durationSec: eighthSec * 1.7,
          midi: _adaptMelodyMidi((mel[mIdx] as num).toInt(), inst, shift),
          timbre: 'piano',
          volume: 0.32,
          kind: 'note',
        ));
      }
    }
  }

  AudioTrackSpec _buildPreviewTrackSpec() {
    final eighthSec = (60.0 / math.max(45.0, _bpm)) * 0.5;
    final totalSlots = _bars.length * 8;
    final out = <AudioTrackEvent>[];
    final song = PopSongCatalog.getSong(_songId);
    final grooveId = '${song['groove_id']}';
    final groove = MusicTheory.popGrooves[grooveId] ?? MusicTheory.popGrooves['island_strum']!;
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final shift = _chartMelodyShift(inst);
    final melTimbre = mod.isChordInstrument ? 'piano' : mod.timbre;

    for (var bIdx = 0; bIdx < _bars.length; bIdx++) {
      final b = _bars[bIdx];
      final chordSym = '${b['chord'] ?? 'C'}';
      final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
      final mel = (b['melody'] as List?) ?? const <dynamic>[];
      final slots = (mod.supportsTwoHand ? groove['piano_slots'] : groove['slots']) as List?;

      for (var slot = 0; slot < 8; slot++) {
        final tSec = (bIdx * 8 + slot) * eighthSec;
        if (_bandOn) {
          _appendBackingBandSlotEvents(
            out,
            bIdx,
            slot,
            tSec,
            eighthSec,
            playMelodyGuide: false,
            includeCompingGroove: false,
          );
        }

        // Chord accompaniment on groove beats
        final mark = (slots != null && slot < slots.length) ? '${slots[slot]}' : '';
        if (mark.isNotEmpty) {
          if (inst == MusicTheory.instrumentGuitar) {
            final gm = MusicTheory.guitarChordMidis(chordSym);
            final midis = gm.isNotEmpty ? gm : MusicTheory.chordSymbolToMidis(chordSym, 4);
            _appendChordTrackEvents(
              out,
              mark == 'U' ? midis.reversed.toList() : midis,
              startSec: tSec,
              durationSec: eighthSec * 2.2,
              timbre: 'guitar',
              strumStep: 0.018,
            );
          } else if (inst == MusicTheory.instrumentUkulele) {
            final um = MusicTheory.ukuleleChordMidis(chordSym);
            final midis = um.isNotEmpty ? um : MusicTheory.chordSymbolToMidis(chordSym, 4);
            _appendChordTrackEvents(
              out,
              mark == 'U' ? midis.reversed.toList() : midis,
              startSec: tSec,
              durationSec: eighthSec * 2.0,
              timbre: 'ukulele',
              strumStep: 0.016,
            );
          } else {
            final midis = MusicTheory.chordSymbolToMidis(chordSym, 4);
            if (mark == 'B' && midis.isNotEmpty) {
              out.add(AudioTrackEvent(
                startSec: tSec,
                durationSec: eighthSec * 2.4,
                midi: midis[0] - 12,
                timbre: 'piano',
                volume: 0.55,
                kind: 'note',
              ));
            }
            _appendChordTrackEvents(
              out,
              midis,
              startSec: tSec,
              durationSec: eighthSec * 2.1,
              timbre: 'piano',
              strumStep: 0.012,
            );
          }
        }

        // Melody sweep
        final slotBeat = slot * 0.5;
        if (melEvents.isNotEmpty) {
          for (final raw in melEvents) {
            final ev = raw as Map;
            final midi = (ev['midi'] as num?)?.toInt() ?? -1;
            if (ev['is_rest'] == true || midi < 0) continue;
            if ((((ev['beat'] as num?)?.toDouble() ?? -1.0) - slotBeat).abs() < 0.05) {
              final durSlots = math.max(1.0, ((ev['beats'] as num?)?.toDouble() ?? 1.0) * 2.0);
              out.add(AudioTrackEvent(
                startSec: tSec,
                durationSec: eighthSec * durSlots * 0.9,
                midi: _adaptMelodyMidi(midi, inst, shift),
                timbre: melTimbre,
                volume: 0.72,
                kind: 'note',
              ));
              break;
            }
          }
        } else if (slot.isEven) {
          final mIdx = slot ~/ 2;
          if (mIdx < mel.length) {
            out.add(AudioTrackEvent(
              startSec: tSec,
              durationSec: eighthSec * 1.7,
              midi: _adaptMelodyMidi((mel[mIdx] as num).toInt(), inst, shift),
              timbre: melTimbre,
              volume: 0.72,
              kind: 'note',
            ));
          }
        }
      }
    }

    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, totalSlots * eighthSec),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  AudioTrackSpec _buildJamBackingTrackSpec() {
    final beatSec = 60.0 / math.max(45.0, _bpm);
    final eighthSec = beatSec * 0.5;
    final countInSec = 4.0 * beatSec;
    final totalSlots = _bars.length * 8;
    final out = <AudioTrackEvent>[];

    // 4-beat band count-in (hi-hat + metronome click)
    for (var b = 0; b < 4; b++) {
      final tSec = b * beatSec;
      final cNum = 4 - b;
      out.add(AudioTrackEvent(
        startSec: tSec,
        durationSec: 0.05,
        timbre: 'hihat',
        volume: 0.75 * 0.55,
        kind: 'drum',
      ));
      out.add(AudioTrackEvent(
        startSec: tSec,
        durationSec: 0.055,
        timbre: 'click',
        volume: cNum == 4 ? 0.75 : 0.50,
        kind: 'click',
        accent: cNum == 4,
      ));
    }

    // Full deterministic backing band (drums + bass + comping groove + mic melody guide)
    if (_bandOn) {
      for (var bIdx = 0; bIdx < _bars.length; bIdx++) {
        for (var slot = 0; slot < 8; slot++) {
          final tSec = countInSec + (bIdx * 8 + slot) * eighthSec;
          _appendBackingBandSlotEvents(
            out,
            bIdx,
            slot,
            tSec,
            eighthSec,
            playMelodyGuide: true,
            includeCompingGroove: true,
          );
        }
      }
    }

    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, countInSec + totalSlots * eighthSec),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareTrackAndLaunch({
    required AudioTrackSpec spec,
    List<String> interactiveTimbres = const [],
    bool includeDrums = false,
    bool includeClick = false,
    bool includeBass = false,
    bool startMicDuringLoad = false,
    required String label,
    required VoidCallback onReady,
  }) {
    final token = ++_prepToken;
    if (startMicDuringLoad) _startMicIfNeeded();
    final trackReady = AudioEngine.instance.isTrackPrepared(spec);
    final interactiveReady = (interactiveTimbres.isEmpty && !includeDrums && !includeClick && !includeBass) ||
        AudioEngine.instance.isPlaybackPrepared(
          timbres: interactiveTimbres,
          includeDrums: includeDrums,
          includeClick: includeClick,
          includeBass: includeBass,
        );
    if (trackReady && interactiveReady) {
      _preparingAudio = false;
      _prepProgress = null;
      _prepDetail = null;
      onReady();
      return;
    }
    _preparingAudio = true;
    _prepLabel = label;
    _prepProgress = 0.0;
    _prepDetail = 'Preparing audio';
    if (mounted) setState(() {});
    unawaited(AudioEngine.instance
        .prepareTrack(
          spec,
          interactiveTimbres: interactiveTimbres,
          includeDrums: includeDrums,
          includeClick: includeClick,
          includeBass: includeBass,
          onProgress: (p, st) => _onPrepProgress(token, p, st),
          isCancelled: () => !mounted || token != _prepToken,
        )
        .then((ok) {
      if (!mounted || token != _prepToken) return;
      _preparingAudio = false;
      _prepProgress = null;
      _prepDetail = null;
      if (!ok) {
        if (startMicDuringLoad && _micStarted) {
          _micStarted = false;
          teardownLiveAudio(stopMic: true, notifyAudio: false);
        }
        setState(() {});
        return;
      }
      onReady();
    }));
  }

  void startPreview() {
    stopPopJam(notify: false);
    final spec = _buildPreviewTrackSpec();
    _prepareTrackAndLaunch(
      spec: spec,
      label: 'Caching band & melody preview…',
      onReady: () => _startPreviewNow(spec),
    );
  }

  void _startPreviewNow(AudioTrackSpec spec) {
    _showResult = false;
    _rebuildChart();
    _isPreviewing = true;
    _activeTrackSpec = spec;
    _usesTrackAudio = true;
    _trackElapsedSec = 0.0;
    _trackCountInSec = 0.0;
    _trackSectionDurSec = spec.durationSec;
    _loopOffsetSec = 0.0;
    _awaitingLoopReset = false;
    _countInBeats = 0.0;
    _countInNum = 0;
    _barIdx = 0;
    _slotIdx = -1;
    _clockSec = 0.0;
    _audioSlotTotal = -1;
    _visualSlotTotal = -1;
    _lastElapsed = Duration.zero;
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    if (_bars.isNotEmpty) {
      _audioSlotTotal = 0;
      if (AudioEngine.instance.outputLatencySec <= 0.001) {
        _visualSlotTotal = 0;
        _barIdx = 0;
        _slotIdx = 0;
        _syncTargets();
      }
    }
    if (!_ticker.isActive) _ticker.start();
    if (mounted) setState(() {});
  }

  void startPopJam() {
    stopPopJam(notify: false);
    final spec = _buildJamBackingTrackSpec();
    _prepareTrackAndLaunch(
      spec: spec,
      interactiveTimbres: _requiredPopTimbres(),
      includeDrums: true,
      includeClick: true,
      includeBass: _bandOn,
      startMicDuringLoad: true,
      label: 'Caching band backing track…',
      onReady: () => _startPopJamNow(spec),
    );
  }

  void _startPopJamNow(AudioTrackSpec spec) {
    _showResult = false;
    _rebuildChart();
    final beatSec = 60.0 / math.max(45.0, _bpm);
    final eighthSec = beatSec * 0.5;
    _isPlaying = true;
    _activeTrackSpec = spec;
    _usesTrackAudio = true;
    _trackElapsedSec = 0.0;
    _trackCountInSec = 4.0 * beatSec;
    _trackSectionDurSec = _bars.length * 8 * eighthSec;
    _loopOffsetSec = 0.0;
    _awaitingLoopReset = false;
    _countInBeats = 4.0;
    _lastCountTick = 5;
    _countInNum = 4;
    _barIdx = 0;
    _slotIdx = -1;
    _clockSec = 0.0;
    _audioSlotTotal = -1;
    _visualSlotTotal = -1;
    _hits = 0;
    _lastElapsed = Duration.zero;
    _tone.reset();
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    if (!_ticker.isActive) _ticker.start();
    if (!_micStarted) _startMicIfNeeded();
    if (mounted) setState(() {});
  }

  void stopPopJam({bool notify = true}) {
    _prepToken++;
    final wasPlaying = _isPlaying || _isPreviewing || AudioEngine.instance.isTrackPlaying;
    final wasPreparing = _preparingAudio;
    final stopMic = _micStarted;
    _isPlaying = false;
    _isPreviewing = false;
    _preparingAudio = false;
    _prepProgress = null;
    _prepDetail = null;
    _activeTrackSpec = null;
    _usesTrackAudio = false;
    _trackElapsedSec = 0.0;
    _loopOffsetSec = 0.0;
    _awaitingLoopReset = false;
    _countInNum = 0;
    _countInBeats = 0.0;
    _slotIdx = -1;
    _clockSec = 0.0;
    _audioSlotTotal = -1;
    _visualSlotTotal = -1;
    _tone.reset();
    if (_ticker.isActive) _ticker.stop();
    _micStarted = false;
    AudioEngine.instance.stopTrack();
    teardownLiveAudio(stopMic: stopMic, stopAudio: wasPlaying, notifyAudio: false);
    if (notify && mounted && (wasPlaying || wasPreparing)) setState(() {});
  }

  void _onTick(Duration elapsed) {
    if ((!_isPlaying && !_isPreviewing) || !mounted) return;
    var dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0.0) return;
    dt = math.min(dt, 0.1);
    if (_bars.isEmpty) return;

    final audio = AudioEngine.instance;
    final latencySec = audio.outputLatencySec;
    final bps = math.max(45.0, _bpm) / 60.0;
    final eighthSec = (60.0 / math.max(45.0, _bpm)) * 0.5;
    final totalSlots = _bars.length * 8;
    final sectionDurSec = _trackSectionDurSec > 0.01 ? _trackSectionDurSec : totalSlots * eighthSec;
    final hwPos = _usesTrackAudio ? audio.activeTrackPositionSec : null;

    if (_isPreviewing) {
      if (hwPos != null) {
        _clockSec = hwPos;
        _trackElapsedSec = hwPos;
      } else {
        _clockSec += dt;
        _trackElapsedSec = _clockSec;
      }
      if (!_usesTrackAudio) {
        final targetAudioSlot = (_clockSec / eighthSec).floor();
        while (_audioSlotTotal < targetAudioSlot) {
          _audioSlotTotal++;
          if (_audioSlotTotal >= totalSlots) break;
          final aBar = _audioSlotTotal ~/ 8;
          final aSlot = _audioSlotTotal % 8;
          _triggerPreviewSlot(aBar, aSlot, eighthSec);
        }
      }
      final visSec = _clockSec - latencySec;
      if (visSec < 0.0) return;
      final targetVisSlot = (visSec / eighthSec).floor();
      if (targetVisSlot <= _visualSlotTotal) return;
      _visualSlotTotal = targetVisSlot;
      if (_visualSlotTotal >= totalSlots) {
        stopPopJam(notify: false);
        _barIdx = 0;
        _slotIdx = -1;
        setState(() {});
        return;
      }
      _barIdx = _visualSlotTotal ~/ 8;
      _slotIdx = _visualSlotTotal % 8;
      setState(() {
        if (_pianoWrong.isNotEmpty) _pianoWrong = const <int>[];
      });
      _syncTargets();
      return;
    }

    // Active Jam playback (4-beat count-in + section / full song)
    final countInSec = _trackCountInSec > 0.01 ? _trackCountInSec : (4.0 / bps);
    double trackSec;
    if (hwPos != null) {
      if (_awaitingLoopReset) {
        if (hwPos < countInSec + sectionDurSec * 0.5) {
          _awaitingLoopReset = false;
          trackSec = _loopOffsetSec + hwPos;
        } else {
          trackSec = _trackElapsedSec + dt;
        }
      } else {
        trackSec = _loopOffsetSec + hwPos;
      }
      _trackElapsedSec = trackSec;
    } else {
      _trackElapsedSec += dt;
      trackSec = _trackElapsedSec;
    }

    // Seamless section loop wrap: jump back past the 4-beat count-in without re-rendering!
    if (_sectionMode != 'all' &&
        _usesTrackAudio &&
        _activeTrackSpec != null &&
        !_awaitingLoopReset &&
        !AudioEngine.testMode &&
        (trackSec - _loopOffsetSec) >= countInSec + sectionDurSec - 0.015) {
      _loopOffsetSec += sectionDurSec;
      _awaitingLoopReset = true;
      unawaited(audio.playPreparedTrack(_activeTrackSpec!, startOffsetSec: countInSec));
    }

    _countInBeats = math.max(0.0, (countInSec - trackSec) * bps);
    _clockSec = math.max(0.0, trackSec - countInSec);

    if (!_usesTrackAudio || !audio.isTrackPlaying) {
      if (_countInBeats > 0.0) {
        final cNum = math.max(0, _countInBeats.ceil());
        if (cNum != _lastCountTick && cNum > 0) {
          _lastCountTick = cNum;
          audio.playDrum('hihat', velocity: 0.75);
          audio.playClick(accent: cNum == 4);
        }
      } else if (_bandOn) {
        final targetAudioSlot = (_clockSec / eighthSec).floor();
        while (_audioSlotTotal < targetAudioSlot) {
          _audioSlotTotal++;
          if (_audioSlotTotal >= totalSlots && _sectionMode == 'all') break;
          final wrapped = _audioSlotTotal % totalSlots;
          _triggerBackingBandSlot(wrapped ~/ 8, wrapped % 8, eighthSec);
        }
      }
    }

    final visTrackSec = trackSec - latencySec;
    if (visTrackSec < countInSec) {
      final visRemBeats = (countInSec - visTrackSec) * bps;
      final visNum = visRemBeats > 0.0 ? visRemBeats.ceil().clamp(1, 4) : 0;
      if (visNum != _countInNum) {
        setState(() => _countInNum = visNum);
      }
      return;
    }

    if (_countInNum != 0) _countInNum = 0;
    final visSec = visTrackSec - countInSec;
    final targetVisSlot = (visSec / eighthSec).floor();
    if (targetVisSlot <= _visualSlotTotal) return;
    _visualSlotTotal = targetVisSlot;

    if (_visualSlotTotal >= totalSlots && _sectionMode == 'all') {
      _finishPopSong();
      return;
    }

    final wrappedVis = _visualSlotTotal % totalSlots;
    _barIdx = wrappedVis ~/ 8;
    _slotIdx = wrappedVis % 8;
    setState(() {
      if (_pianoWrong.isNotEmpty) _pianoWrong = const <int>[];
    });
    _syncTargets();
  }

  void _triggerPreviewSlot(int bIdx, int slot, double eighthSec) {
    if (_bars.isEmpty) return;
    if (_bandOn) _triggerBackingBandSlot(bIdx, slot, eighthSec, playMelodyGuide: false);
    final audio = AudioEngine.instance;
    final song = PopSongCatalog.getSong(_songId);
    final grooveId = '${song['groove_id']}';
    final groove = MusicTheory.popGrooves[grooveId] ?? MusicTheory.popGrooves['island_strum']!;
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final b = _bars[bIdx.clamp(0, _bars.length - 1)];
    final chordSym = '${b['chord'] ?? 'C'}';

    // Chord accompaniment on groove beats
    final slots = (mod.supportsTwoHand ? groove['piano_slots'] : groove['slots']) as List?;
    final mark = (slots != null && slot < slots.length) ? '${slots[slot]}' : '';
    if (mark.isNotEmpty) {
      if (inst == MusicTheory.instrumentGuitar) {
        final gm = MusicTheory.guitarChordMidis(chordSym);
        final midis = gm.isNotEmpty ? gm : MusicTheory.chordSymbolToMidis(chordSym, 4);
        audio.playChord(mark == 'U' ? midis.reversed.toList() : midis,
            duration: eighthSec * 2.2, timbre: 'guitar', strumStep: 0.018);
      } else if (inst == MusicTheory.instrumentUkulele) {
        final um = MusicTheory.ukuleleChordMidis(chordSym);
        final midis = um.isNotEmpty ? um : MusicTheory.chordSymbolToMidis(chordSym, 4);
        audio.playChord(mark == 'U' ? midis.reversed.toList() : midis,
            duration: eighthSec * 2.0, timbre: 'ukulele', strumStep: 0.016);
      } else {
        final midis = MusicTheory.chordSymbolToMidis(chordSym, 4);
        if (mark == 'B' && midis.isNotEmpty) {
          audio.playNote(midis[0] - 12, duration: eighthSec * 2.4, timbre: 'piano', volume: 0.55);
        }
        audio.playChord(midis, duration: eighthSec * 2.1, timbre: 'piano', strumStep: 0.012);
      }
    }

    // Melody sweep
    final shift = _chartMelodyShift(inst);
    final melTimbre = mod.isChordInstrument ? 'piano' : mod.timbre;
    final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
    final slotBeat = slot * 0.5;
    if (melEvents.isNotEmpty) {
      for (final raw in melEvents) {
        final ev = raw as Map;
        final midi = (ev['midi'] as num?)?.toInt() ?? -1;
        if (ev['is_rest'] == true || midi < 0) continue;
        if ((((ev['beat'] as num?)?.toDouble() ?? -1.0) - slotBeat).abs() < 0.05) {
          final durSlots = math.max(1.0, ((ev['beats'] as num?)?.toDouble() ?? 1.0) * 2.0);
          audio.playNote(_adaptMelodyMidi(midi, inst, shift),
              duration: eighthSec * durSlots * 0.9, timbre: melTimbre, volume: 0.72);
          break;
        }
      }
    } else if (slot.isEven) {
      final mel = (b['melody'] as List?) ?? const <dynamic>[];
      final mIdx = slot ~/ 2;
      if (mIdx < mel.length) {
        audio.playNote(_adaptMelodyMidi((mel[mIdx] as num).toInt(), inst, shift),
            duration: eighthSec * 1.7, timbre: melTimbre, volume: 0.72);
      }
    }
  }

  void _triggerBackingBandSlot(int bIdx, int slot, double eighthSec, {bool playMelodyGuide = true}) {
    if (_bars.isEmpty) return;
    final audio = AudioEngine.instance;
    final song = PopSongCatalog.getSong(_songId);
    final grooveId = '${song['groove_id']}';
    final b = _bars[bIdx.clamp(0, _bars.length - 1)];
    final ch = MusicTheory.chordSymbolToMidis('${b['chord']}', 4);
    var bassRoot = ch[0] - 24; // Deep pop bass register (C2..B2)
    while (bassRoot < 36) {
      bassRoot += 12;
    }

    // Procedural Pop Drums (Kick / Snare / Hi-Hat)
    if (grooveId == 'ballad_pulse') {
      if (slot == 0 || slot == 4) audio.playDrum('kick', velocity: 0.75);
      if (slot == 2 || slot == 6) audio.playDrum('snare', velocity: 0.55);
      if (slot.isEven) audio.playDrum('hihat', velocity: 0.45);
    } else if (grooveId == 'island_strum') {
      if (slot == 0 || slot == 5) audio.playDrum('kick', velocity: 0.78);
      if (slot == 2 || slot == 6) audio.playDrum('snare', velocity: 0.60);
      audio.playDrum('hihat', velocity: slot.isEven ? 0.50 : 0.30);
    } else {
      // Classic Pop 4-on-the-floor / Upbeat Bounce
      if (slot == 0 || slot == 4 || (grooveId == 'upbeat_bounce' && slot == 5)) {
        audio.playDrum('kick', velocity: 0.85);
      }
      if (slot == 2 || slot == 6) audio.playDrum('snare', velocity: 0.72);
      audio.playDrum('hihat', velocity: slot.isEven ? 0.55 : 0.32);
    }

    // Warm Pop Bassline on beat 1 & beat 3 (and 5th bounce on slot 6!)
    if (slot == 0) {
      audio.playNote(bassRoot, duration: eighthSec * 3.8, timbre: 'bass', volume: 0.78);
    } else if (slot == 4) {
      audio.playNote(bassRoot, duration: eighthSec * 2.2, timbre: 'bass', volume: 0.65);
    } else if (slot == 6) {
      audio.playNote(bassRoot + 7, duration: eighthSec * 1.8, timbre: 'bass', volume: 0.55);
    }

    // Soft syncopated melody guide note for mic-driven melody instruments
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    if (!playMelodyGuide || !mod.usesMicByDefault) return;
    final shift = _chartMelodyShift(inst);
    final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
    final slotBeat = slot * 0.5;
    if (melEvents.isNotEmpty) {
      for (final raw in melEvents) {
        final ev = raw as Map;
        final midi = (ev['midi'] as num?)?.toInt() ?? -1;
        if (ev['is_rest'] == true || midi < 0) continue;
        if ((((ev['beat'] as num?)?.toDouble() ?? -1.0) - slotBeat).abs() < 0.05) {
          final durSlots = math.max(1.0, ((ev['beats'] as num?)?.toDouble() ?? 1.0) * 2.0);
          audio.playNote(_adaptMelodyMidi(midi, inst, shift),
              duration: eighthSec * durSlots * 0.9, timbre: 'piano', volume: 0.32);
          break;
        }
      }
    } else if (slot.isEven) {
      final mel = (b['melody'] as List?) ?? const <dynamic>[];
      final mIdx = slot ~/ 2;
      if (mIdx < mel.length) {
        audio.playNote(_adaptMelodyMidi((mel[mIdx] as num).toInt(), inst, shift),
            duration: eighthSec * 1.7, timbre: 'piano', volume: 0.32);
      }
    }
  }

  void _finishPopSong() {
    stopPopJam(notify: false);
    AudioEngine.instance.playSfx('fanfare');
    widget.onCelebrationRequested?.call();

    var barsHit = 0;
    for (final b in _bars) {
      if (b['hit'] == true) barsHit++;
    }
    final acc = (barsHit / math.max(1, _bars.length)).clamp(0.5, 1.0).toDouble();
    final outcome = AppState.instance.recordSessionComplete(
      sessionId: 'pop_$_songId',
      isDailyPitch: false,
      accuracy: acc,
      xpEarned: 55,
      gemsEarned: 24,
      instrumentUsed: AppState.instance.activeInstrument,
    );
    if (!mounted) return;
    setState(() {
      _resultStars = ((outcome['stars'] as num?) ?? 1).toInt().clamp(1, 3);
      _resultBarsHit = barsHit;
      _showResult = true;
    });
  }

  // ===========================================================================
  // Groove hits (buttons, keys, pads, MIDI, mic)
  // ===========================================================================

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_visible) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.space) {
      triggerPlayerGrooveHit('D');
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      triggerPlayerGrooveHit('U');
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onMidiNoteOn(int midi, double velocity) {
    if (!mounted || !_visible) return;
    final inst = AppState.instance.activeInstrument;
    final tim = InstrumentRegistry.getModule(inst).timbre;
    AudioEngine.instance.playNote(midi, duration: 0.78, timbre: tim, volume: velocity.clamp(0.35, 1.0));
    _pianoKey.currentState?.flashNote(midi);
    final b = _currentBar;
    if (b == null) return;
    if (_isPlaying && _countInBeats <= 0.0 && _isValidGrooveMidi(midi, b, inst)) {
      _registerGrooveHit(b);
      AppState.instance.recordNoteAttempt(midi, true);
    }
  }

  /// Chord instruments must hit a chord tone (or the bass root); Piano and melody
  /// instruments may also hit the current displayed staff melody note.
  bool _isValidGrooveMidi(int midi, Map<String, dynamic> b, String instId) {
    final pc = MusicTheory.posMod(midi, 12);
    for (final cm in MusicTheory.chordSymbolToMidis('${b['chord'] ?? 'C'}', 4)) {
      if (MusicTheory.posMod(cm, 12) == pc) return true;
    }
    final mod = InstrumentRegistry.getModule(instId);
    if (mod.supportsTwoHand || !mod.isChordInstrument) {
      return MusicTheory.posMod(_activeSyncopatedMidi(b, instId), 12) == pc;
    }
    return false;
  }

  void _registerGrooveHit(Map<String, dynamic> b) {
    if (!_isPlaying || _countInBeats > 0.0) return;
    setState(() {
      _hits += 1;
      b['hit'] = true;
      _hitFlashSerial += 1;
    });
  }

  /// Piano keys are scored only when they belong to the current bar's chord (or bass root).
  void _onPopPianoNote(int midi) {
    final b = _currentBar;
    if (b == null) return;
    if (_isValidGrooveMidi(midi, b, AppState.instance.activeInstrument)) {
      if (_pianoWrong.isNotEmpty) setState(() => _pianoWrong = const <int>[]);
      _registerGrooveHit(b);
    } else {
      setState(() => _pianoWrong = <int>[midi]);
    }
  }

  // Fretboard swipe-strum: the widget already rang every crossed string live (with Capo-aware
  // sounding pitch), so register the groove hit without re-sounding a duplicate chord.
  void _onFretboardStrummed(String direction) {
    if (_strumFromButton) return;
    triggerPlayerGrooveHit(direction == 'U' ? 'U' : 'D', fromSwipe: true);
  }

  /// Plays the current bar's groove hit for the active instrument (`D`/`U` strum,
  /// `B` piano bass + chord, `C` piano chord comp) and scores it while the band plays.
  void triggerPlayerGrooveHit(String kind, {bool fromSwipe = false}) {
    final b = _currentBar;
    if (b == null) return;
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final midis = MusicTheory.chordSymbolToMidis('${b['chord']}', 4);
    final audio = AudioEngine.instance;

    if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      if (!fromSwipe) {
        final fret = _fretKey.currentState;
        if (fret != null) {
          // Real capo-aware strum of the shown shape + animated sweep (no duplicate scoring).
          _strumFromButton = true;
          try {
            fret.simulateSwipeStrum(kind == 'U' ? 'U' : 'D');
          } finally {
            _strumFromButton = false;
          }
        } else {
          final ordered = kind == 'U' ? midis.reversed.toList() : midis;
          final isGuitar = inst == MusicTheory.instrumentGuitar;
          audio.playChord(ordered,
              duration: isGuitar ? 0.85 : 0.75,
              timbre: mod.timbre,
              strumStep: isGuitar ? (kind == 'D' ? 0.022 : 0.016) : 0.018);
        }
      }
    } else if (mod.supportsTwoHand) {
      if (kind == 'B') {
        audio.playNote(midis[0] - 12, duration: 0.9, timbre: mod.timbre, volume: 0.8);
      }
      audio.playChord(midis, duration: 0.85, timbre: mod.timbre, strumStep: 0.015);
    } else if (mod.isChordInstrument) {
      audio.playChord(midis, duration: 0.80, timbre: mod.timbre, strumStep: 0.018);
    } else {
      audio.playNote(_activeSyncopatedMidi(b, inst), duration: 0.72, timbre: mod.timbre, volume: 0.80);
    }
    _registerGrooveHit(b);
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || !_visible) return;
    if (!_isPlaying && !MicPitchEngine.instance.isListening) return;
    final inst = AppState.instance.activeInstrument;
    final nmode = InstrumentRegistry.getModule(inst).notationMode;
    if (nmode == MusicTheory.notationPitchBarOnly) _vocal.feedPitch(info, 0.05);
    if (nmode != MusicTheory.notationStaffOnly) _meter.feedPitch(info);
    final detected = info['detected'] == true;
    if (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello) {
      final mf = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
      if (detected != _liveDetected || (mf - _liveMidiFloat).abs() > 0.02) {
        setState(() {
          _liveDetected = detected;
          _liveMidiFloat = mf;
        });
      }
    }
    if (!_isPlaying || _countInBeats > 0.0) return;
    final b = _currentBar;
    if (b == null) return;
    final target = _activeSyncopatedMidi(b, inst);
    if (_supportsToneCoach(inst)) {
      final hist = info['acoustic_history'];
      _tone.feedAdvice(ToneCoachAdvice.fromMap(
          AcousticCoach.evaluate(inst, target, info, hist is List ? hist : const [])));
    }
    if (!detected) return;
    final mf = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    if (MusicTheory.pitchMatchesTarget(mf, target, toleranceCents: 42.0, allowOctaveEquiv: true)) {
      if (b['hit'] != true) {
        setState(() {
          b['hit'] = true;
          _hits += 1;
          _hitFlashSerial += 1;
        });
        AppState.instance.recordNoteAttempt(target, true);
      }
    }
  }

  static bool _supportsToneCoach(String inst) =>
      inst == MusicTheory.instrumentFlute ||
      inst == MusicTheory.instrumentDizi ||
      inst == MusicTheory.instrumentTrumpet ||
      inst == MusicTheory.instrumentViolin ||
      inst == MusicTheory.instrumentCello;

  // ===========================================================================
  // 1-Tap Smart Chord Pads (Piano / Guitar / Ukulele)
  // ===========================================================================

  bool _chordPadsAllowed() =>
      AppState.instance.practiceInputMode == AppState.practiceModeTouch ||
      _width < PopStageScreen.chordPadMobileWidth;

  List<String> _uniqueSongChords() {
    final out = <String>[];
    for (final b in _bars) {
      final sym = '${b['chord'] ?? ''}';
      if (sym.isNotEmpty && !out.contains(sym)) out.add(sym);
    }
    return out;
  }

  /// Taps a Smart Chord Pad: a genuine groove hit when it matches the glowing bar,
  /// otherwise a musical practice chord that never awards a fake hit.
  void tapChordPad(String sym) {
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final curSym = '${_currentBar?['chord'] ?? ''}';
    final midis = MusicTheory.chordSymbolToMidis(sym, 4);
    final piano = _pianoKey.currentState;
    if (piano != null) {
      piano.flashNote(midis[0] - 12, seconds: 0.45);
      for (final m in midis) {
        piano.flashNote(m, seconds: 0.45);
      }
    }
    if (sym == curSym) {
      triggerPlayerGrooveHit(mod.supportsTwoHand ? 'B' : 'D');
      return;
    }
    final audio = AudioEngine.instance;
    if (inst == MusicTheory.instrumentGuitar) {
      final gm = MusicTheory.guitarChordMidis(sym);
      audio.playChord(gm.isNotEmpty ? gm : midis, duration: 0.85, timbre: mod.timbre, strumStep: 0.022);
    } else if (inst == MusicTheory.instrumentUkulele) {
      final um = MusicTheory.ukuleleChordMidis(sym);
      audio.playChord(um.isNotEmpty ? um : midis, duration: 0.75, timbre: mod.timbre, strumStep: 0.018);
    } else {
      audio.playNote(midis[0] - 12, duration: 0.9, timbre: mod.timbre, volume: 0.7);
      audio.playChord(midis, duration: 0.85, timbre: mod.timbre, strumStep: 0.015);
    }
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    _visible = TickerMode.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
      _width = w;
      final mobile = w < PopStageScreen.chordPadMobileWidth;
      if (mobile != _wasMobile) {
        _wasMobile = mobile;
        if (mobile) _optionsExpanded = false;
      }
      final padH = w < 400 ? 10.0 : 14.0;
      final vGap = mobile ? 4.0 : 10.0;
      return Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: SingleChildScrollView(
          key: const Key('pop_scroll'),
          child: StorybookCard(
            radius: 20,
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: mobile ? 6 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(w),
                SizedBox(height: vGap),
                _buildControls(w),
                if (_preparingAudio) ...[
                  SizedBox(height: mobile ? 4 : 8),
                  Center(
                    child: audioLoadingBanner(
                      label: _prepLabel,
                      progress: _prepProgress,
                      detail: _prepDetail,
                      onCancel: stopPopJam,
                      compact: mobile,
                    ),
                  ),
                ],
                SizedBox(height: vGap),
                PopBandStageWidget(
                  key: const Key('pop_band_stage'),
                  bars: _bars,
                  activeBarIndex: _barIdx,
                  activeSlotIndex: (_isPlaying || _isPreviewing) ? _slotIdx : -1,
                  grooveId: '${PopSongCatalog.getSong(_songId)['groove_id']}',
                  instrumentId: AppState.instance.activeInstrument,
                  hideCues: _hideCues,
                  isRunning: _isPlaying || _isPreviewing,
                  countInNum: _countInNum,
                  grooveHits: _hits,
                  hitFlashSerial: _hitFlashSerial,
                  height: mobile ? 160.0 : null,
                ),
                if (_micStarted && _isPlaying) ...[
                  const SizedBox(height: 6),
                  MicStatusPill(
                    key: const Key('pop_mic_status_pill'),
                    instrumentId: AppState.instance.activeInstrument,
                    compact: mobile,
                    onlyWhenAttentionNeeded:
                        MusicTheory.getNotationMode(AppState.instance.activeInstrument) ==
                            MusicTheory.notationPitchBarOnly,
                  ),
                ],
                if (_supportsToneCoach(AppState.instance.activeInstrument)) ...[
                  const SizedBox(height: 6),
                  ToneCoachPill(controller: _tone, autoHideWhenGood: true, compact: mobile),
                ],
                if (_showResult) ...[
                  SizedBox(height: vGap),
                  _buildResultCard(w),
                ],
                SizedBox(height: vGap),
                KeyedSubtree(
                  key: ValueKey('pop_inst_${AppState.instance.activeInstrument}_$_cueStage'),
                  child: _buildInstrumentStage(w),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  // --- Row 1: title + groove tip | Choose Pop Song + Hear Piece + PLAY WITH BAND ---
  Widget _buildHeader(double w) {
    final song = PopSongCatalog.getSong(_songId);
    final groove = MusicTheory.popGrooves['${song['groove_id']}'] ?? MusicTheory.popGrooves['island_strum']!;
    final mobile = w < PopStageScreen.chordPadMobileWidth;
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    var grooveName = '${groove['name']}';
    var songTip = '${song['tip']}';
    if (!mod.supportsCapo) {
      if (grooveName.toLowerCase().contains('strum')) {
        grooveName = mod.supportsTwoHand ? 'Syncopated Pop Comping' : 'Syncopated Pop Groove';
      }
      if (songTip.toLowerCase().contains('strum') || songTip.toLowerCase().contains('ukulele')) {
        songTip = mod.supportsTwoHand
            ? 'Comp with LH Bass + RH Chords (or play the melody on the staff) along with the backing band!'
            : 'Follow the syncopated pop melody and chord pulse with the live backing band!';
      }
    }

    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          mobile ? '${song['title']}' : '${song['title']} — Pop Band Jam',
          key: const Key('pop_song_title'),
          maxLines: mobile ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: UITheme.displayStyle(size: mobile ? 16.5 : 19, color: UITheme.textDark, weight: FontWeight.w700),
        ),
        if (!mobile) ...[
          const SizedBox(height: 2),
          Text(
            '${song['vibe']} — $grooveName  |  $songTip',
            style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
          ),
        ],
      ],
    );

    final chooseBtn = StorybookButton(
      key: const Key('pop_choose_song'),
      label: mobile ? 'Songs (${PopSongCatalog.songs.length})' : 'Choose Pop Song (${PopSongCatalog.songs.length})',
      trailing: const Icon(Icons.arrow_drop_down_rounded, color: Colors.white, size: 20),
      onPressed: _openSongPicker,
      fillColor: UITheme.blue,
      shadowColor: UITheme.blueShadow,
      fontSize: mobile ? 13 : 14,
      height: mobile ? 36 : 42,
      expand: false,
      padding: EdgeInsets.symmetric(horizontal: mobile ? 10 : 16, vertical: 5),
    );
    final previewBtn = (_isPreviewing || _preparingAudio)
        ? StorybookButton(
            key: const Key('pop_preview'),
            label: _preparingAudio ? 'Loading…' : 'Stop Preview',
            onPressed: togglePreview,
            fillColor: UITheme.orange,
            shadowColor: UITheme.orangeShadow,
            fontSize: mobile ? 13.5 : 14,
            height: mobile ? 44 : 42,
            expand: mobile,
            padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 14, vertical: 5),
          )
        : StorybookSoftButton(
            key: const Key('pop_preview'),
            label: 'Hear Piece',
            onPressed: togglePreview,
            tintBg: UITheme.goldTint,
            textColor: UITheme.orangeShadow,
            fontSize: mobile ? 13.5 : 14,
            height: mobile ? 44 : 42,
            expand: mobile,
            padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 14, vertical: 5),
          );
    final playBtn = ConstrainedBox(
      constraints: BoxConstraints(minWidth: mobile ? 0 : 166),
      child: StorybookButton(
        key: const Key('pop_play'),
        label: _isPlaying ? 'STOP BAND' : 'PLAY WITH BAND',
        leading: Icon(_isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 20),
        onPressed: togglePlay,
        fillColor: _isPlaying ? UITheme.red : UITheme.green,
        shadowColor: _isPlaying ? UITheme.redShadow : UITheme.greenShadow,
        fontSize: mobile ? 13.5 : 14,
        height: mobile ? 44 : 42,
        expand: mobile,
        padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 14, vertical: 5),
      ),
    );

    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: titleCol),
            const SizedBox(width: 6),
            chooseBtn,
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(flex: 3, child: playBtn),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: previewBtn),
          ]),
        ],
      );
    }
    final actions = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [chooseBtn, previewBtn, playBtn],
    );
    if (w < PopStageScreen.compactHeaderWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [titleCol, const SizedBox(height: 10), actions],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleCol),
        const SizedBox(width: 10),
        actions,
      ],
    );
  }

  // --- Row 2: Section, Key transposer, Capo pill, -8/BPM/+8, Band, Cues -----
  Widget _buildControls(double w) {
    final mobile = w < PopStageScreen.chordPadMobileWidth;
    final optionsToggle = mobile
        ? StorybookSoftButton(
            key: const Key('pop_options'),
            label: _optionsExpanded ? '⚙ Options ▴' : '⚙ Options ▾',
            onPressed: () {
              setOptionsExpanded(!_optionsExpanded);
              AudioEngine.instance.playSfx('tap');
            },
            tintBg: _optionsExpanded ? UITheme.skyTint : UITheme.bgSubtle,
            textColor: _optionsExpanded ? UITheme.blueShadow : UITheme.textDark,
            fontSize: 13,
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          )
        : null;
    if (mobile && !_optionsExpanded) {
      return Row(
        children: [
          Expanded(
            child: InkWell(
              key: const Key('pop_options_summary'),
              borderRadius: BorderRadius.circular(999),
              onTap: () {
                setOptionsExpanded(true);
                AudioEngine.instance.playSfx('tap');
              },
              child: Container(
                height: 34,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: UITheme.skyTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: UITheme.blue.withValues(alpha: 0.25)),
                ),
                child: Text(
                  _mobileSummaryText(),
                  key: const Key('pop_capo_text'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyBoldStyle(size: 12, color: UITheme.blueShadow),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          optionsToggle!,
        ],
      );
    }

    final song = PopSongCatalog.getSong(_songId);
    final sectionItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'all', child: Text('Full Song')),
      for (final s in (song['sections'] as List?) ?? const <dynamic>[])
        DropdownMenuItem(value: '${(s as Map)['id']}', child: Text('Loop ${s['name']}')),
    ];
    final sectionDd = KeyedSubtree(
      key: const Key('pop_section'),
      child: StorybookDropdown<String>(
        value: _sectionMode,
        items: sectionItems,
        onChanged: (v) {
          if (v != null) selectSectionMode(v);
        },
        height: 40,
        fontSize: 13,
      ),
    );

    final keyGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _softBtn('−', () => stepKey(-1), key: const Key('pop_key_down'), width: 34),
        const SizedBox(width: 4),
        KeyedSubtree(
          key: const Key('pop_key'),
          child: StorybookDropdown<int>(
            value: _transposeSemis,
            items: [
              for (final k in MusicTheory.popKeys)
                DropdownMenuItem(value: k['semis'] as int, child: Text('Key: ${k['name']}')),
            ],
            onChanged: (v) {
              if (v != null) selectKey(v);
            },
            height: 40,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 4),
        _softBtn('+', () => stepKey(1), key: const Key('pop_key_up'), width: 34),
      ],
    );

    final narrowCapo = w < PopStageScreen.narrowCapoWidth;
    final capoPill = Container(
      key: const Key('pop_capo_pill'),
      constraints: const BoxConstraints(minHeight: 40),
      padding: EdgeInsets.symmetric(horizontal: narrowCapo ? 12 : 10, vertical: 8),
      alignment: narrowCapo ? Alignment.center : null,
      decoration: BoxDecoration(
        color: UITheme.skyTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        _capoText(),
        key: const Key('pop_capo_text'),
        textAlign: TextAlign.center,
        softWrap: narrowCapo,
        style: UITheme.bodyBoldStyle(size: 12, color: UITheme.blueShadow),
      ),
    );

    final bpmGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _softBtn('-8', () => adjustBpm(-8), key: const Key('pop_bpm_down'), width: 36),
        const SizedBox(width: 4),
        StorybookPill(
          key: const Key('pop_bpm'),
          text: '${_bpm.round()} BPM',
          backgroundColor: const Color(0xFFEDE4D2),
          textColor: UITheme.textDark,
          fontSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        ),
        const SizedBox(width: 4),
        _softBtn('+8', () => adjustBpm(8), key: const Key('pop_bpm_up'), width: 36),
      ],
    );

    final bandBtn = _softBtn(
      _bandOn ? 'Band: ON' : 'Band: OFF',
      toggleBand,
      key: const Key('pop_band'),
      tint: _bandOn ? UITheme.goldTint : UITheme.bgSubtle,
      text: _bandOn ? UITheme.orangeShadow : UITheme.textMuted,
    );

    final isVoice =
        MusicTheory.getNotationMode(AppState.instance.activeInstrument) == MusicTheory.notationPitchBarOnly;

    final cueBtn = isVoice
        ? null
        : buildCueStageButton(
            key: const Key('pop_cues'),
            cueStage: _cueStage,
            onPressed: cycleCueStage,
            height: 40,
            fontSize: 13,
            radius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          );

    if (mobile || narrowCapo) {
      return Column(
        key: const Key('pop_options_drawer'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (optionsToggle != null) ...[
            Row(
              children: [
                Expanded(child: sectionDd),
                const SizedBox(width: 6),
                optionsToggle,
              ],
            ),
            const SizedBox(height: 6),
            keyGroup,
          ] else
            Wrap(spacing: 6, runSpacing: 6, children: [sectionDd, keyGroup]),
          const SizedBox(height: 6),
          capoPill,
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [bpmGroup, bandBtn, if (cueBtn != null) cueBtn]),
        ],
      );
    }
    return Wrap(
      key: const Key('pop_controls_row'),
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [sectionDd, keyGroup, capoPill, bpmGroup, bandBtn, if (cueBtn != null) cueBtn],
    );
  }

  Widget _softBtn(
    String label,
    VoidCallback onPressed, {
    Key? key,
    double? width,
    Color tint = UITheme.bgSubtle,
    Color text = UITheme.textDark,
    double height = 40,
    double fontSize = 13,
    double radius = 14,
  }) {
    final btn = StorybookSoftButton(
      key: key,
      label: label,
      onPressed: onPressed,
      tintBg: tint,
      textColor: text,
      fontSize: fontSize,
      height: height,
      radius: radius,
      padding: EdgeInsets.symmetric(horizontal: width != null ? 4 : 14, vertical: 6),
    );
    return width != null ? SizedBox(width: width, child: btn) : btn;
  }

  // --- End-of-song celebration card -------------------------------------------
  Widget _buildResultCard(double w) {
    final song = PopSongCatalog.getSong(_songId);
    // Vector star icons (no ★ glyph tofu risk).
    final stars = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(i < _resultStars ? Icons.star_rounded : Icons.star_outline_rounded,
              color: UITheme.yellow, size: 24),
      ],
    );
    final info = Column(
      crossAxisAlignment: w < 600 ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: w < 600 ? WrapAlignment.center : WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text('Pop Song Complete!',
                style: UITheme.displayStyle(size: 20, color: UITheme.greenShadow, weight: FontWeight.w700)),
            stars,
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${song['title']} ($_hits Groove Hits, $_resultBarsHit/${_bars.length} Bars)  |  +55 XP  |  +24 Gems',
          textAlign: w < 600 ? TextAlign.center : TextAlign.start,
          style: UITheme.bodyStyle(size: 13, color: UITheme.textDark),
        ),
      ],
    );
    final again = StorybookButton(
      key: const Key('pop_play_again'),
      label: 'PLAY AGAIN',
      onPressed: startPopJam,
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: 14,
      height: 44,
    );
    const mascot = MascotWidget(mood: 'excited', size: 68, tappable: false);
    return StorybookCard(
      key: const Key('pop_result_card'),
      color: const Color(0xFFFFF9EA),
      borderColor: UITheme.yellow,
      borderWidth: 2,
      radius: 16,
      elevated: false,
      padding: const EdgeInsets.all(12),
      child: w < 600
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [mascot, const SizedBox(height: 8), info, const SizedBox(height: 10), again],
            )
          : Row(
              children: [mascot, const SizedBox(width: 14), Expanded(child: info), const SizedBox(width: 14), again],
            ),
    );
  }

  (int, int) _pianoRangeForSong() {
    var lo = 48;
    var hi = 79;
    for (final bar in _bars) {
      final ch = MusicTheory.chordSymbolToMidis('${bar['chord'] ?? 'C'}', 4);
      if (ch.isNotEmpty) {
        lo = math.min(lo, ch.first - 12);
        for (final m in ch) {
          hi = math.max(hi, m);
        }
      }
      for (final m in (bar['melody'] as List?) ?? const <dynamic>[]) {
        if (m is num && m.toInt() >= 0) hi = math.max(hi, m.toInt());
      }
    }
    lo = lo.clamp(36, 48);
    hi = hi.clamp(79, 88);
    if (MusicTheory.isBlackKey(lo)) lo = math.max(36, lo - 1);
    if (MusicTheory.isBlackKey(hi)) hi = math.min(88, hi + 1);
    return (lo, hi);
  }

  void _quietRoomSingCurrent() {
    final b = _currentBar;
    if (b == null) return;
    final target = _activeSyncopatedMidi(b, MusicTheory.instrumentVoice);
    MicPitchEngine.instance.suppressForMs(650);
    AudioEngine.instance.playNote(target, duration: 0.72, timbre: 'voice', volume: 0.85);
    final sim = {
      'active': true,
      'detected': true,
      'midi_float': target.toDouble(),
      'full_name': MusicTheory.midiToFullName(target),
      'cents': 0.0,
      'rms': 0.12,
    };
    _vocal.feedPitch(sim, 0.05);
    _meter.feedPitch(sim);
    _registerGrooveHit(b);
  }

  // --- Instrument-tailored play-along stage ------------------------------------
  Widget _buildInstrumentStage(double w) {
    final inst = AppState.instance.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final guided = _cueStage == AppState.cueStageGuided;
    final showFingering = guided || _isPreviewing;
    final staffColors = guided && AppState.instance.colorKeysEnabled;
    final stack = w < PopStageScreen.stackStageWidth;
    final b = _currentBar ?? const <String, dynamic>{'chord': 'C', 'base_chord': 'C'};
    final curMel = _currentBar == null ? 60 : _activeSyncopatedMidi(b, inst);

    // SIGHT-READING MODE: strict 3-tier notation policy, no instrument crutches.
    if (_hideCues) {
      final nmode = mod.notationMode;
      final Widget main;
      if (nmode != MusicTheory.notationPitchBarOnly) {
        final grand = mod.supportsGrandStaff;
        main = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStaff(mod, inst, b, colors: false, height: grand ? 162 : 136, forceGrand: grand),
            if (nmode == MusicTheory.notationStaffAndThinPitch) ...[
              const SizedBox(height: 6),
              PitchMeterWidget(
                key: const Key('pop_thin_meter'),
                controller: _meter,
                thinMode: true,
                hideTargetName: true,
              ),
            ],
          ],
        );
      } else {
        main = _buildVocalStage(114, includeQuietButton: false);
      }
      final tapBtn = StorybookButton(
        key: const Key('pop_tap_groove'),
        label: nmode == MusicTheory.notationPitchBarOnly
            ? 'Quiet Room: Sing Current Note'
            : (w < PopStageScreen.chordPadMobileWidth ? 'TAP GROOVE' : 'TAP GROOVE (SPACE)'),
        onPressed: nmode == MusicTheory.notationPitchBarOnly
            ? _quietRoomSingCurrent
            : () => triggerPlayerGrooveHit('D'),
        fillColor: UITheme.purple,
        shadowColor: UITheme.purpleShadow,
        fontSize: 14,
        height: 52,
        expand: true,
      );
      return _split(stack, main, tapBtn, sideWidth: 210, gap: 12, sideExpands: false);
    }

    // ON-DEMAND VIRTUAL INSTRUMENT COLLAPSE (Mic / MIDI mode): keep staff +
    // Tier-2 thin meter (when applicable) + compact FingeringGuideStrip when
    // Guided + 1-tap `Virtual <Instrument>` reveal toggle.
    if (_isVirtualCollapsed()) {
      final nmode = mod.notationMode;
      final mobile = w < PopStageScreen.chordPadMobileWidth;
      final keySig = '${b['transposed_key_signature'] ?? 'C'}';
      final ksInfo = MusicTheory.getKeySignatureInfo(keySig);
      final useFlats = const ['F', 'Bb', 'Eb'].contains(keySig) ||
          ksInfo['prefer_flats'] == true ||
          mod.preferFlats;
      final bool isChordInst = inst == MusicTheory.instrumentPiano ||
          inst == MusicTheory.instrumentTheory ||
          inst == MusicTheory.instrumentGuitar ||
          inst == MusicTheory.instrumentUkulele;
      final List<int> guideMidis = isChordInst
          ? MusicTheory.chordSymbolToMidis('${b['chord'] ?? 'C'}', 4)
          : <int>[curMel];
      final isMidi = AppState.instance.practiceInputMode == AppState.practiceModeMidi;
      final collapsedChildren = <Widget>[
        _buildStaff(
          mod,
          inst,
          b,
          colors: staffColors,
          height: mod.supportsGrandStaff ? 156 : 134,
          forceGrand: mod.supportsGrandStaff,
        ),
        if (nmode == MusicTheory.notationStaffAndThinPitch) ...[
          const SizedBox(height: 6),
          PitchMeterWidget(
            key: const Key('pop_thin_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: !showFingering,
          ),
        ],
        if (showFingering && guideMidis.isNotEmpty) ...[
          const SizedBox(height: 6),
          FingeringGuideStrip(
            midis: guideMidis,
            activeIndex: isChordInst ? -1 : 0,
            instrumentId: inst,
            preferFlats: useFlats,
            compact: mobile,
          ),
        ],
        const SizedBox(height: 8),
        Row(
          key: const Key('pop_virtual_collapsed_row'),
          children: [
            Expanded(
              child: Text(
                isMidi
                    ? 'MIDI Keyboard · Play straight from the chart!'
                    : 'Real Instrument Mic · Play straight from the chart!',
                style: UITheme.bodyBoldStyle(size: mobile ? 13 : 13.5, color: UITheme.roseShadow),
              ),
            ),
            const SizedBox(width: 8),
            StorybookSoftButton(
              key: const Key('virtual_instrument_toggle_btn'),
              label: FingeringGuide.virtualToggleLabelFor(inst, showing: false, compact: mobile),
              onPressed: () {
                setVirtualInstrumentVisible(true);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.roseTint,
              textColor: UITheme.roseShadow,
              fontSize: mobile ? 13 : 13.5,
              radius: 12,
              height: mobile ? 40 : 38,
            ),
          ],
        ),
      ];
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: collapsedChildren);
    }

    final children = <Widget>[];
    var pads = false;

    if (inst == MusicTheory.instrumentPiano || inst == MusicTheory.instrumentTheory) {
      final ch = MusicTheory.chordSymbolToMidis('${b['chord']}', 4);
      final mobileOneOct = w < PianoWidget.mobileOneOctaveWidth;
      final range = _pianoRangeForSong();
      final guides = <int>[
        if (showFingering) ...(mobileOneOct ? ch : <int>[ch[0] - 12, ...ch]),
      ];
      if (_isPreviewing && !mobileOneOct && curMel >= range.$1 && curMel <= range.$2 && !guides.contains(curMel)) {
        guides.add(curMel);
      }
      final piano = PianoWidget(
        key: _pianoKey,
        startMidi: range.$1,
        endMidi: range.$2,
        colorKeys: staffColors,
        showLabels: showFingering,
        keyboardInputEnabled: true,
        guideMidis: guides,
        highlightWrong: _pianoWrong,
        timbre: mod.timbre,
        onNotePressed: _onPopPianoNote,
        height: 174,
      );
      final side = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStaff(mod, inst, b, colors: staffColors, height: 122),
          const SizedBox(height: 8),
          _strumRow(
            w,
            _actionBtn('LH Bass + Chord', UITheme.blue, UITheme.blueShadow, () => triggerPlayerGrooveHit('B'),
                key: const Key('pop_strum_down'), fontSize: 13, height: 44),
            _actionBtn('RH Comp Hit', UITheme.teal, UITheme.tealShadow, () => triggerPlayerGrooveHit('C'),
                key: const Key('pop_strum_up'), fontSize: 13, height: 44),
          ),
        ],
      );
      children.add(_split(stack, piano, side, sideWidth: 295, gap: 12, sideExpands: false));
    } else if (inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) {
      final isGuitar = inst == MusicTheory.instrumentGuitar;
      final mobile = w < PopStageScreen.chordPadMobileWidth;
      final chordSym = '${b['chord']}';
      final baseChord = '${b['base_chord'] ?? chordSym}';
      final chordTable = isGuitar ? MusicTheory.guitarChords : MusicTheory.ukuleleChords;
      final cap = MusicTheory.capoSuggestion(_transposeSemis, inst);
      var shapeShift = (cap['shape_offset'] as num).toInt();
      var shape = MusicTheory.transposeChordSymbol(baseChord, shapeShift);
      if (!chordTable.containsKey(shape)) {
        shape = chordTable.containsKey(baseChord) ? baseChord : 'C';
        shapeShift = 0;
      }
      // Swiped strings sound at the real (Capo-transposed) pitch: shape -> chord offset.
      final capo = MusicTheory.posMod(_transposeSemis - shapeShift, 12);
      final info = chordTable[shape];
      final title = capo > 0
          ? '$chordSym (Capo $capo → $shape)'
          : (shape != chordSym
              ? '$chordSym (Shape: $shape)'
              : (info != null ? '${info['name']} ($shape)' : chordSym));
      final board = buildFrettedBoard(
        key: _fretKey,
        instrumentId: inst,
        mode: FretboardMode.diagramView,
        targetChord: shape,
        capoFret: capo,
        title: title,
        showStringNames: guided,
        onStrumDirection: _onFretboardStrummed,
        height: mobile ? 150 : 196,
      );
      final downCol = isGuitar ? UITheme.orange : UITheme.teal;
      final downShadow = isGuitar ? UITheme.orangeShadow : UITheme.tealShadow;
      final strumBtns = _strumRow(
        w,
        _actionBtn(
          mobile ? 'DOWN STRUM' : 'DOWN STRUM (Space)',
          downCol,
          downShadow,
          () => triggerPlayerGrooveHit('D'),
          key: const Key('pop_strum_down'),
          fontSize: mobile ? 13 : 14,
          height: 48,
          icon: Icons.arrow_downward_rounded,
        ),
        _actionBtn(
          mobile ? 'UP STRUM' : 'UP STRUM (Up Arrow)',
          UITheme.blue,
          UITheme.blueShadow,
          () => triggerPlayerGrooveHit('U'),
          key: const Key('pop_strum_up'),
          fontSize: mobile ? 13 : 14,
          height: 48,
          icon: Icons.arrow_upward_rounded,
        ),
      );
      final side = mobile
          ? strumBtns
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStaff(mod, inst, b, colors: staffColors, height: 112),
                const SizedBox(height: 8),
                strumBtns,
              ],
            );
      children.add(_split(stack, board, side, sideWidth: 0, gap: mobile ? 5 : 14, sideExpands: true));
    } else if (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello) {
      // Variable bowed string: staff + THIN pitch bar + fingerboard.
      final main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStaff(mod, inst, b, colors: staffColors, height: 134),
          const SizedBox(height: 8),
          PitchMeterWidget(
            key: const Key('pop_thin_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: !guided,
          ),
        ],
      );
      final bowed = BowedStringWidget(
        instrumentId: inst,
        targetMidi: curMel,
        liveMidiFloat: _liveMidiFloat,
        liveDetected: _liveDetected,
        sightReadMode: !showFingering,
        showFingerTapes: showFingering,
        autoPlayAudio: false,
        onNoteTapped: (m) {
          AudioEngine.instance.playNote(m, duration: 0.72, timbre: mod.timbre, volume: 0.80);
          final bar = _currentBar;
          if (bar != null && _isValidGrooveMidi(m, bar, inst)) {
            _registerGrooveHit(bar);
          }
        },
        height: 200,
      );
      children.add(_split(stack, main, bowed, sideWidth: 240, gap: 12, sideExpands: false));
    } else if (inst == MusicTheory.instrumentOtamatone) {
      // Fretless Otamatone: staff + THIN pitch bar + interactive glissando ribbon!
      final main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStaff(mod, inst, b, colors: staffColors, height: 124),
          const SizedBox(height: 6),
          PitchMeterWidget(
            key: const Key('pop_thin_meter'),
            controller: _meter,
            thinMode: true,
            hideTargetName: !showFingering,
          ),
          const SizedBox(height: 6),
          OtamatoneWidget(
            key: const Key('pop_otamatone'),
            targetMidi: curMel,
            liveMidiFloat: _liveMidiFloat,
            liveDetected: _liveDetected,
            showNoteGuides: showFingering,
            sightReadMode: !showFingering,
            autoPlayAudio: true,
            onNoteTapped: (m) {
              final bar = _currentBar;
              if (bar != null && _isValidGrooveMidi(m, bar, inst)) {
                _registerGrooveHit(bar);
              }
            },
            height: 158,
          ),
        ],
      );
      children.add(main);
    } else if (inst == MusicTheory.instrumentFlute ||
        inst == MusicTheory.instrumentDizi ||
        inst == MusicTheory.instrumentTrumpet) {
      // Set-pitch winds / brass: fingering diagram + normal staff (NO pitch bar!).
      // In Bridge mode (!showFingering && !_bridgePeekFingering), omit the blank
      // diagram and surface a slim Show Fingering / Show Valves toggle pill.
      final isTrumpet = inst == MusicTheory.instrumentTrumpet;
      final windShow = showFingering || _bridgePeekFingering;
      if (!windShow) {
        children.add(_buildStaff(mod, inst, b, colors: staffColors, height: 140));
        children.add(const SizedBox(height: 8));
        children.add(Center(
          child: StorybookSoftButton(
            key: const Key('pop_bridge_fingering_toggle'),
            label: isTrumpet ? 'Show Valves' : 'Show Fingering',
            onPressed: () {
              setState(() => _bridgePeekFingering = true);
              AudioEngine.instance.playSfx('tap');
            },
            tintBg: UITheme.skyTint,
            textColor: UITheme.blueShadow,
            fontSize: 13,
            radius: 12,
            height: 38,
          ),
        ));
      } else {
        final Widget diagram = isTrumpet
            ? TrumpetValveWidget(
                targetMidi: curMel,
                mode: TrumpetValveWidget.modeDiagram,
                showGuide: windShow,
                hideTargetName: !windShow,
                autoPlayAudio: false,
                onNoteBlown: (_, __) => triggerPlayerGrooveHit('D'),
                height: 156,
              )
            : WindFingeringWidget(
                instrumentId: inst,
                targetMidi: curMel,
                showFingering: windShow,
                autoPlayAudio: false,
                onNotePlayed: (_) => triggerPlayerGrooveHit('D'),
                height: 152,
              );
        children.add(_split(stack, diagram, _buildStaff(mod, inst, b, colors: staffColors, height: 140),
            sideWidth: 0, gap: 12, sideExpands: true));
        if (!guided && !_isPreviewing && _bridgePeekFingering) {
          children.add(const SizedBox(height: 6));
          children.add(Center(
            child: StorybookSoftButton(
              key: const Key('pop_bridge_fingering_toggle'),
              label: isTrumpet ? 'Hide Valves' : 'Hide Fingering',
              onPressed: () {
                setState(() => _bridgePeekFingering = false);
                AudioEngine.instance.playSfx('tap');
              },
              tintBg: UITheme.bgSubtle,
              textColor: UITheme.textMuted,
              fontSize: 12.5,
              radius: 12,
              height: 34,
            ),
          ));
        }
      }
    } else if (mod.notationMode == MusicTheory.notationPitchBarOnly) {
      // Singing ONLY: live rising/falling vocal pitch lane + thin meter + Quiet Room button (NO staff!).
      children.add(_buildVocalStage(120, includeQuietButton: true));
    } else {
      // Universal stage for any custom module, obeying the 3-tier notation policy.
      final main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStaff(mod, inst, b, colors: staffColors, height: 138),
          if (mod.notationMode == MusicTheory.notationStaffAndThinPitch) ...[
            const SizedBox(height: 6),
            PitchMeterWidget(
              key: const Key('pop_thin_meter'),
              controller: _meter,
              thinMode: true,
              hideTargetName: !guided,
            ),
          ],
        ],
      );
      final play = _actionBtn('PLAY ${mod.displayName.toUpperCase()} GROOVE', mod.color, mod.accentColor,
          () => triggerPlayerGrooveHit('D'),
          key: const Key('pop_strum_down'));
      children.add(_split(stack, main, play, sideWidth: 220, gap: 12, sideExpands: false));
    }

    final padInst = inst == MusicTheory.instrumentPiano ||
        inst == MusicTheory.instrumentTheory ||
        inst == MusicTheory.instrumentGuitar ||
        inst == MusicTheory.instrumentUkulele;
    final mobile = w < PopStageScreen.chordPadMobileWidth;
    if (padInst && _chordPadsAllowed()) {
      pads = true;
      children
        ..add(SizedBox(height: mobile ? 5 : 8))
        ..add(_buildChordPads(mobile));
    }
    if ((inst == MusicTheory.instrumentGuitar || inst == MusicTheory.instrumentUkulele) &&
        AppState.instance.practiceInputMode == AppState.practiceModeTouch) {
      children
        ..add(const SizedBox(height: 8))
        ..add(Text(
          '↔ ${pads ? 'Swipe across strings or tap pads!' : 'Swipe across strings to strum!'}',
          key: const Key('pop_swipe_hint'),
          textAlign: TextAlign.center,
          style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
        ));
    }
    if (AppState.instance.practiceInputMode != AppState.practiceModeTouch &&
        mod.notationMode != MusicTheory.notationPitchBarOnly &&
        _showVirtualInst) {
      children
        ..add(const SizedBox(height: 8))
        ..add(Center(
          child: StorybookSoftButton(
            key: const Key('virtual_instrument_toggle_btn'),
            label: FingeringGuide.virtualToggleLabelFor(inst, showing: true, compact: mobile),
            onPressed: () {
              setVirtualInstrumentVisible(false);
              AudioEngine.instance.playSfx('tap');
            },
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
            fontSize: 13,
            radius: 12,
            height: 38,
          ),
        ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  /// Side-by-side stage split (stacks vertically below 720dp).
  Widget _split(bool stack, Widget main, Widget side,
      {required double sideWidth, required double gap, required bool sideExpands}) =>
      responsiveSplit(
        stacked: stack,
        primary: main,
        secondary: side,
        gap: gap,
        stackedGap: gap > 12 ? 10 : 8,
        secondaryWidth: sideExpands ? null : sideWidth,
      );

  Widget _strumRow(double w, Widget a, Widget b) {
    final mobile = w < PopStageScreen.chordPadMobileWidth;
    return Row(children: [Expanded(child: a), SizedBox(width: mobile ? 8 : 10), Expanded(child: b)]);
  }

  Widget _actionBtn(String label, Color fill, Color shadow, VoidCallback onPressed,
      {Key? key, double fontSize = 14, double height = 48, IconData? icon}) {
    final mobile = _width < PopStageScreen.chordPadMobileWidth;
    return StorybookButton(
      key: key,
      label: label,
      leading: icon != null ? Icon(icon, color: Colors.white, size: mobile ? 16 : 18) : null,
      onPressed: onPressed,
      fillColor: fill,
      shadowColor: shadow,
      fontSize: fontSize,
      height: height,
      expand: true,
      padding: EdgeInsets.symmetric(horizontal: mobile ? 6 : 10, vertical: 8),
    );
  }

  Widget _buildVocalStage(double laneHeight, {bool includeQuietButton = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VocalPitchLaneWidget(
          key: const Key('pop_vocal_lane'),
          controller: _vocal,
          compactMode: true,
          height: laneHeight,
        ),
        const SizedBox(height: 6),
        PitchMeterWidget(key: const Key('pop_thin_meter'), controller: _meter, thinMode: true),
        if (includeQuietButton) ...[
          const SizedBox(height: 8),
          StorybookSoftButton(
            key: const Key('pop_tap_groove'),
            label: 'Quiet Room: Sing Current Note',
            onPressed: _quietRoomSingCurrent,
            tintBg: UITheme.roseTint,
            textColor: UITheme.roseShadow,
            fontSize: 14,
            height: 48,
            expand: true,
          ),
        ],
      ],
    );
  }

  /// Black-ink / rainbow staff of the active bar's syncopated pop melody.
  Widget _buildStaff(InstrumentModule mod, String inst, Map<String, dynamic> b,
      {required bool colors, required double height, bool forceGrand = false}) {
    final keySig = '${b['transposed_key_signature'] ?? 'C'}';
    final ksInfo = MusicTheory.getKeySignatureInfo(keySig);
    final useFlats = const ['F', 'Bb', 'Eb'].contains(keySig) || ksInfo['prefer_flats'] == true || mod.preferFlats;
    final melEvents = (b['melody_events'] as List?) ?? const <dynamic>[];
    final shift = _chartMelodyShift(inst);
    final midis = <int>[];
    final durs = <double>[];
    final ties = <bool>[];
    var hasLow = false;
    var activeIdx = -1;
    final slotBeat = math.max(0, _slotIdx) * 0.5;

    if (melEvents.isNotEmpty) {
      for (var i = 0; i < melEvents.length; i++) {
        final ev = melEvents[i] as Map;
        final midi = (ev['midi'] as num?)?.toInt() ?? -1;
        final isRest = ev['is_rest'] == true || midi < 0;
        final dur = ((ev['beats'] ?? ev['dur'] ?? 1.0) as num).toDouble();
        if (isRest) {
          midis.add(-1);
        } else {
          final mv = _adaptMelodyMidi(midi, inst, shift);
          if (mv < 60) hasLow = true;
          midis.add(mv);
        }
        durs.add(dur);
        ties.add(!isRest && ev['tied_to_next'] == true);
        if ((_isPlaying || _isPreviewing) && _slotIdx >= 0) {
          final eb = (ev['beat'] as num?)?.toDouble() ?? 0.0;
          if (slotBeat >= eb - 0.02 && slotBeat < eb + dur - 0.02) activeIdx = i;
        }
      }
    } else {
      for (final m in (b['melody'] as List?) ?? const <dynamic>[]) {
        final mv = _adaptMelodyMidi((m as num).toInt(), inst, shift);
        if (mv < 60) hasLow = true;
        midis.add(mv);
        durs.add(1.0);
        ties.add(false);
      }
    }
    final clef = (mod.supportsGrandStaff && (hasLow || forceGrand)) ? 'grand' : mod.defaultClef;
    return StaffWidget(
      key: const Key('pop_staff'),
      midis: midis,
      durations: durs,
      ties: ties,
      clef: clef,
      keySignature: keySig,
      timeSignature: '4/4',
      preferFlats: useFlats,
      displayOctaveShift: mod.writtenStaffMidiOffset,
      colorNotes: colors,
      highlightIndex: activeIdx,
      completedCount: math.max(0, activeIdx),
      height: clef == 'grand' ? math.max(height, 150) : height,
    );
  }

  Widget _buildChordPads(bool mobile) {
    final active = '${_currentBar?['chord'] ?? ''}';
    final padH = mobile ? 40.0 : 46.0;
    final padFs = mobile ? 15.0 : 16.0;
    final padR = padH * 0.5;
    final padEdge = EdgeInsets.symmetric(horizontal: mobile ? 11 : 14, vertical: mobile ? 5 : 8);
    final pads = [
      for (final sym in _uniqueSongChords())
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: mobile ? 52 : 62),
          child: sym == active
              ? StorybookButton(
                  key: Key('pop_chord_pad_$sym'),
                  label: sym,
                  onPressed: () => tapChordPad(sym),
                  fillColor: UITheme.orange,
                  shadowColor: UITheme.orangeShadow,
                  fontSize: padFs,
                  radius: padR,
                  height: padH,
                  padding: padEdge,
                )
              : StorybookSoftButton(
                  key: Key('pop_chord_pad_$sym'),
                  label: sym,
                  onPressed: () => tapChordPad(sym),
                  tintBg: UITheme.bgSubtle,
                  textColor: UITheme.textDark,
                  fontSize: padFs,
                  radius: padR,
                  height: padH,
                  padding: padEdge,
                ),
        ),
    ];
    if (mobile) {
      return SingleChildScrollView(
        key: const Key('pop_chord_pads'),
        scrollDirection: Axis.horizontal,
        child: Row(children: spacedWidgets(pads, gap: 6, axis: Axis.horizontal)),
      );
    }
    return Wrap(
      key: const Key('pop_chord_pads'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Text('Chord Pads:', style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
        ...pads,
      ],
    );
  }
}
