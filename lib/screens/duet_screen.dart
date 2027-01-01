// Standalone 2-Player Split-Screen Duet Mode.
//
// - Two instruments play at once: side-by-side on >= 880dp, stacked on mobile.
// - Each player independently picks their Instrument (all 9), Difficulty
//   (Easy / Medium / Hard) and a per-player "Hide Keys" sight-reading toggle.
// - Shared twilight DuetTimelineWidget + transport (choose duet, tempo,
//   metronome, guide audio, START/STOP) with synchronized scores and the
//   "★ HARMONY! ★" glow when both players hit in sync.
// - Strict 3-Tier Notation Policy (AGENTS.md §4A) on BOTH panels:
//   set-pitch → staff only (never a pitch bar), violin/cello → staff + thin
//   pitch bar, singing → live pitch lane + thin pitch bar only (never a staff).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/duet_catalog.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/duet_timeline_widget.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/instrument_catalog_dialog.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/song_picker_dialog.dart';
import '../widgets/staff_widget.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

/// Mutable per-player duet state for Player 1 and Player 2.
class _DuetPlayer {
  _DuetPlayer({
    required this.num,
    required this.name,
    required this.role,
    required this.color,
    required this.shadow,
    required this.mascotChar,
    required this.inst,
    required this.diff,
    required this.hideCues,
  });

  final int num;
  final String name;
  final String role;
  final Color color;
  final Color shadow;
  final String mascotChar;

  String inst;
  String diff;
  bool hideCues;

  List<Map<String, dynamic>> events = <Map<String, dynamic>>[];
  int hits = 0;
  int total = 0;
  int previewIdx = 0;
  String activeChord = 'C';
  double micCooldown = 0.0;
  String status = 'Ready to play!';
  String mood = 'idle';
  int hitSerial = 0;

  // Live mic feedback for the bowed fingerboard.
  double liveMidiFloat = -1.0;
  bool liveDetected = false;

  final GlobalKey<PianoWidgetState> pianoKey = GlobalKey<PianoWidgetState>();
  final GlobalKey<FrettedBoardState> fretKey = GlobalKey<FrettedBoardState>();
  final PitchMeterController meter = PitchMeterController(toleranceCents: 28.0);
  final VocalPitchLaneController lane =
      VocalPitchLaneController(allowOctaveEquiv: true);

  InstrumentModule get module => InstrumentRegistry.getModule(inst);
  String get notationMode => module.notationMode;
  bool get usesMic => hideCues || module.usesMicByDefault;
  bool get hasLane => notationMode == MusicTheory.notationPitchBarOnly;
  bool get hasMeter => notationMode != MusicTheory.notationStaffOnly;
  bool get hasBowed =>
      !hideCues &&
      (inst == MusicTheory.instrumentViolin || inst == MusicTheory.instrumentCello);

  void dispose() {
    meter.dispose();
    lane.dispose();
  }
}

class DuetScreen extends StatefulWidget {
  const DuetScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.onCelebrationRequested,
  });

  final MulingoRouter router;

  /// Fired on duet completion to trigger a confetti burst in the shell.
  final VoidCallback? onCelebrationRequested;

  static const List<String> chordPalette = ['C', 'G', 'Am', 'F', 'Dm', 'Em', 'D'];

  static final Map<LogicalKeyboardKey, int> p1KeyMap = {
    LogicalKeyboardKey.keyZ: 60,
    LogicalKeyboardKey.keyX: 62,
    LogicalKeyboardKey.keyC: 64,
    LogicalKeyboardKey.keyV: 65,
    LogicalKeyboardKey.keyB: 67,
    LogicalKeyboardKey.keyN: 69,
    LogicalKeyboardKey.keyM: 71,
    LogicalKeyboardKey.comma: 72,
  };

  static final Map<LogicalKeyboardKey, int> p2KeyMap = {
    LogicalKeyboardKey.keyQ: 60,
    LogicalKeyboardKey.keyW: 62,
    LogicalKeyboardKey.keyE: 64,
    LogicalKeyboardKey.keyR: 65,
    LogicalKeyboardKey.keyT: 67,
    LogicalKeyboardKey.keyY: 69,
    LogicalKeyboardKey.keyU: 71,
    LogicalKeyboardKey.keyI: 72,
  };

  /// Responsive breakpoints (dp).
  static const double sideBySideBreakpoint = 880.0;
  static const double headerRowBreakpoint = 960.0;

  @override
  State<DuetScreen> createState() => DuetScreenState();
}

class DuetScreenState extends State<DuetScreen> with SingleTickerProviderStateMixin {
  String _songId = 'koriko_waltz';
  Map<String, dynamic> _song = DuetCatalog.getSong('koriko_waltz');
  double _bpm = 96.0;
  bool _metronomeOn = true;
  bool _guideAudioOn = true;

  bool _isPlaying = false;
  bool _isPreviewing = false;
  bool _preparingAudio = false;
  int _prepToken = 0;
  String _prepLabel = 'Caching duet audio…';
  double? _prepProgress;
  String? _prepDetail;
  bool _usesTrackAudio = false;
  double _trackOriginBeat = 0.0;
  double _trackBps = 1.6;
  final Set<int> _p1PreviewTriggered = {};
  final Set<int> _p2PreviewTriggered = {};
  double _audioBeat = -4.0;
  double _currentBeat = -4.0;
  int _lastTickBeat = -99;
  double _p1LastHitBeat = -99.0;
  double _p2LastHitBeat = -99.0;
  int _harmonySerial = 0;
  int _harmonyCombo = 0;
  bool _micStarted = false;
  bool _tickerEnabled = true;
  String _lastVocalRangeSig = '';

  bool _showResult = false;
  Map<String, dynamic> _result = const {};

  late final _DuetPlayer _p1;
  late final _DuetPlayer _p2;

  final ValueNotifier<double> _beat = ValueNotifier<double>(0.0);
  final FocusNode _focusNode = FocusNode(debugLabel: 'DuetScreen');
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  StreamSubscription<MidiNoteEvent>? _midiSub;

  // ---------------------------------------------------------------------------
  // Public API (SongsHubScreen contract + tests)
  // ---------------------------------------------------------------------------

  bool get isPlaying => _isPlaying;
  bool get isPreviewing => _isPreviewing;
  bool get isPreparingAudio => _preparingAudio;
  String get songId => _songId;
  double get bpm => _bpm;
  double get audioBeat => _audioBeat;
  double get currentBeat => _currentBeat;
  bool get metronomeOn => _metronomeOn;
  bool get guideAudioOn => _guideAudioOn;
  int get harmonyCombo => _harmonyCombo;
  bool get showingResult => _showResult;
  String playerInstrument(int pnum) => _player(pnum).inst;
  String playerDifficulty(int pnum) => _player(pnum).diff;
  bool playerHideCues(int pnum) => _player(pnum).hideCues;
  int playerHits(int pnum) => _player(pnum).hits;
  int playerTotal(int pnum) => _player(pnum).total;
  List<Map<String, dynamic>> playerEvents(int pnum) => _player(pnum).events;

  /// Re-reads AppState (color keys, vocal range, etc.) and refreshes both panels.
  void refresh() {
    if (!mounted) return;
    final vrSig = _vocalRangeSig();
    final hasVoice = _p1.notationMode == MusicTheory.notationPitchBarOnly ||
        _p2.notationMode == MusicTheory.notationPitchBarOnly;
    setState(() {
      if (hasVoice && vrSig != _lastVocalRangeSig) {
        _lastVocalRangeSig = vrSig;
        _configurePlayerControllers(_p1);
        _configurePlayerControllers(_p2);
        if (!_isPlaying && !_isPreviewing) {
          _rebuildCharts();
        }
      } else {
        _syncPlayerGuides(_p1);
        _syncPlayerGuides(_p2);
      }
    });
  }

  String _vocalRangeSig() {
    final app = AppState.instance;
    final pr = app.getPersonalVocalRange();
    return '${app.vocalRangeId}:${pr['calibrated']}:${pr['low']}:${pr['high']}:${pr['comfortable_home']}';
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final hasVoice = _p1.notationMode == MusicTheory.notationPitchBarOnly ||
        _p2.notationMode == MusicTheory.notationPitchBarOnly;
    if (hasVoice && _vocalRangeSig() != _lastVocalRangeSig) {
      refresh();
    }
  }

  /// Idempotent stop (safe to call anytime, e.g. when the Songs hub switches tab).
  void stopDuet() {
    final wasActive = _isPlaying || _isPreviewing || _preparingAudio;
    _stopDuetInternal();
    if (wasActive && mounted) setState(() {});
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

  void _startMicIfNeeded() {
    if (!_p1.usesMic && !_p2.usesMic) return;
    final micInst = _p1.usesMic ? _p1.inst : _p2.inst;
    _micStarted = true;
    MicPitchEngine.instance.clearSuppression();
    unawaited(MicPitchEngine.instance.startListening(instrumentId: micInst).catchError((_) => false));
  }

  void _appendDuetPlayerEvents(
    List<AudioTrackEvent> out,
    _DuetPlayer p,
    double secPerBeat, {
    required double melodyVolume,
  }) {
    final mod = p.module;
    final timbre = mod.timbre;
    for (final ev in p.events) {
      final eb = (ev['beat'] as num).toDouble();
      final startSec = math.max(0.0, eb * secPerBeat);
      final dur = (((ev['dur'] as num?)?.toDouble() ?? 1.0) * secPerBeat * 0.92).clamp(0.18, 2.2);
      if (mod.isChordInstrument) {
        final sym = '${ev['chord']}';
        final mids = p.inst == MusicTheory.instrumentUkulele
            ? MusicTheory.ukuleleChordMidis(sym)
            : (p.inst == MusicTheory.instrumentGuitar
                ? MusicTheory.guitarChordMidis(sym)
                : MusicTheory.chordSymbolToMidis(sym, 4));
        final playMids = mids.isNotEmpty ? mids : MusicTheory.chordSymbolToMidis(sym, 4);
        final vel = 0.72 / math.max(1.0, math.sqrt(playMids.length) * 0.65);
        for (var i = 0; i < playMids.length; i++) {
          out.add(AudioTrackEvent(
            startSec: startSec + i * 0.018,
            durationSec: dur,
            midi: playMids[i],
            timbre: timbre,
            volume: vel,
            kind: 'note',
          ));
        }
      } else {
        out.add(AudioTrackEvent(
          startSec: startSec,
          durationSec: dur,
          midi: (ev['midi'] as num).toInt(),
          timbre: timbre,
          volume: melodyVolume,
          kind: 'note',
        ));
      }
    }
  }

  AudioTrackSpec _buildPreviewTrackSpec() {
    final secPerBeat = 60.0 / math.max(45.0, _bpm);
    final bpb = math.max(1, _beatsPerBar);
    final out = <AudioTrackEvent>[];
    if (_metronomeOn) {
      final maxTicks = (_totalBeats + 0.6).ceil();
      for (var tick = 0; tick < maxTicks; tick++) {
        final accent = MusicTheory.posMod(tick, bpb) == 0;
        out.add(AudioTrackEvent(
          startSec: tick * secPerBeat,
          durationSec: 0.055,
          timbre: 'click',
          volume: accent ? 0.75 : 0.50,
          kind: 'click',
          accent: accent,
        ));
      }
    }
    _appendDuetPlayerEvents(out, _p1, secPerBeat, melodyVolume: 0.78);
    _appendDuetPlayerEvents(out, _p2, secPerBeat, melodyVolume: 0.62);
    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, (_totalBeats + 0.6) * secPerBeat),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  AudioTrackSpec _buildDuetMetronomeTrackSpec() {
    final secPerBeat = 60.0 / math.max(45.0, _bpm);
    final bpb = math.max(1, _beatsPerBar);
    final startB = _isFreeJam ? 0.0 : -bpb.toDouble();
    final endB = _isFreeJam ? (bpb * 8.0) : (_totalBeats + 1.0);
    final out = <AudioTrackEvent>[];
    for (var tick = startB.round(); tick < endB.ceil(); tick++) {
      if (_metronomeOn || tick < 0) {
        final accent = MusicTheory.posMod(tick, bpb) == 0;
        out.add(AudioTrackEvent(
          startSec: (tick - startB) * secPerBeat,
          durationSec: 0.055,
          timbre: 'click',
          volume: accent ? 0.75 : 0.50,
          kind: 'click',
          accent: accent,
        ));
      }
    }
    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, (endB - startB) * secPerBeat),
      loopable: _isFreeJam,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareTrackAndLaunch({
    required AudioTrackSpec spec,
    List<String> interactiveTimbres = const [],
    bool includeClick = false,
    bool startMicDuringLoad = false,
    required String label,
    required VoidCallback onReady,
  }) {
    final token = ++_prepToken;
    if (startMicDuringLoad) _startMicIfNeeded();
    final trackReady = AudioEngine.instance.isTrackPrepared(spec);
    final interactiveReady = (interactiveTimbres.isEmpty && !includeClick) ||
        AudioEngine.instance.isPlaybackPrepared(
          timbres: interactiveTimbres,
          includeClick: includeClick,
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
          includeClick: includeClick,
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

  void startDuet() {
    if (!mounted) return;
    _stopDuetInternal();
    final spec = _buildDuetMetronomeTrackSpec();
    final timbres = <String>{_p1.module.timbre, _p2.module.timbre}.toList();
    _prepareTrackAndLaunch(
      spec: spec,
      interactiveTimbres: timbres,
      includeClick: true,
      startMicDuringLoad: true,
      label: 'Caching duet audio…',
      onReady: () => setState(() => _startDuetInternal(spec)),
    );
  }

  void toggleDuet() => (_isPlaying || _preparingAudio) ? stopDuet() : startDuet();

  void startPreview() {
    if (!mounted || _isFreeJam) return;
    _stopDuetInternal();
    final spec = _buildPreviewTrackSpec();
    _prepareTrackAndLaunch(
      spec: spec,
      label: 'Caching duet preview…',
      onReady: () => setState(() => _startPreviewInternal(spec)),
    );
  }

  void togglePreview() => (_isPreviewing || _preparingAudio) ? stopDuet() : startPreview();

  void selectSong(String songId) {
    if (!mounted) return;
    setState(() => _selectSongInternal(songId));
  }

  void adjustBpm(double delta) {
    setState(() => _bpm = (_bpm + delta).clamp(56.0, 132.0).toDouble());
  }

  void setPlayerInstrument(int pnum, String instrumentId) {
    if (!InstrumentRegistry.hasModule(instrumentId)) return;
    final p = _player(pnum);
    if (p.inst == instrumentId) return;
    setState(() {
      p.inst = instrumentId;
      _onPlayerConfigChanged(p);
    });
  }

  void setPlayerDifficulty(int pnum, String diff) {
    if (!DuetCatalog.difficulties.containsKey(diff)) return;
    final p = _player(pnum);
    setState(() {
      p.diff = diff;
      _onPlayerConfigChanged(p);
    });
  }

  void togglePlayerHideCues(int pnum) {
    final p = _player(pnum);
    setState(() {
      p.hideCues = !p.hideCues;
      _onPlayerConfigChanged(p, rebuildCharts: false);
    });
  }

  /// Routes a note (midi >= 0) or chord strum (chordSym non-empty) for [pnum].
  void playerNoteInput(int pnum, int midi, [String chordSym = '']) =>
      _onPlayerNoteInput(pnum, midi, chordSym);

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    final app = AppState.instance;
    _p1 = _DuetPlayer(
      num: 1,
      name: 'Player 1',
      role: 'Lead Melody',
      color: UITheme.red,
      shadow: UITheme.redShadow,
      mascotChar: 'pip',
      inst: MusicTheory.instrumentPiano,
      diff: 'hard',
      hideCues: app.hideVisualCues,
    );
    _p2 = _DuetPlayer(
      num: 2,
      name: 'Player 2',
      role: 'Harmony & Chords',
      color: UITheme.blue,
      shadow: UITheme.blueShadow,
      mascotChar: 'bramble',
      inst: MusicTheory.instrumentUkulele,
      diff: 'easy',
      hideCues: false,
    );
    _configurePlayerControllers(_p1);
    _configurePlayerControllers(_p2);
    _lastVocalRangeSig = _vocalRangeSig();
    _ticker = createTicker(_onTick);
    _selectSongInternal(_songId);
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    _midiSub = MidiInputEngine.instance.noteStream.listen(_onMidiNote);
    AppState.instance.addListener(_onAppStateChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _prepToken++;
    AppState.instance.removeListener(_onAppStateChanged);
    _ticker.dispose();
    _micSub?.cancel();
    _midiSub?.cancel();
    final wasActive = _isPlaying || _isPreviewing || AudioEngine.instance.isTrackPlaying;
    final stopMic = _micStarted;
    _micStarted = false;
    _isPlaying = false;
    _isPreviewing = false;
    _preparingAudio = false;
    _usesTrackAudio = false;
    if (stopMic || wasActive) {
      teardownLiveAudio(stopMic: stopMic, stopAudio: wasActive, notifyAudio: false);
    }
    _p1.dispose();
    _p2.dispose();
    _beat.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  _DuetPlayer _player(int pnum) => pnum == 1 ? _p1 : _p2;

  // ---------------------------------------------------------------------------
  // Song / chart logic
  // ---------------------------------------------------------------------------

  bool get _isFreeJam => _song['is_free_jam'] == true;
  int get _beatsPerBar => (_song['beats_per_bar'] as num?)?.toInt() ?? 4;
  double get _totalBeats => (_song['total_beats'] as num?)?.toDouble() ?? 16.0;
  String get _timeSignature => '${_song['time_signature'] ?? '$_beatsPerBar/4'}';
  String get _keySignature => '${_song['key_signature'] ?? 'C'}';

  void _selectSongInternal(String songId) {
    _stopDuetInternal();
    _song = DuetCatalog.getSong(songId);
    _songId = '${_song['id'] ?? songId}';
    _bpm = (_song['bpm'] as num?)?.toDouble() ?? 96.0;
    _showResult = false;
    _rebuildCharts();
  }

  void _onPlayerConfigChanged(_DuetPlayer p, {bool rebuildCharts = true}) {
    if (rebuildCharts && _isPreviewing) _stopDuetInternal();
    _configurePlayerControllers(p);
    if (rebuildCharts) {
      _rebuildCharts();
    } else {
      _syncPlayerGuides(p);
    }
  }

  void _configurePlayerControllers(_DuetPlayer p) {
    final isVoice = p.notationMode == MusicTheory.notationPitchBarOnly;
    p.meter.toleranceCents = isVoice ? 35.0 : 28.0;
    p.meter.instrumentId = p.inst;
    if (isVoice) {
      final pr = AppState.instance.getPersonalVocalRange();
      final vr = MusicTheory.getVocalRange(AppState.instance.vocalRangeId);
      final tonic = pr['calibrated'] == true
          ? (pr['comfortable_home'] as num?)?.toInt() ?? 60
          : (vr['home_midi'] as num?)?.toInt() ?? 60;
      p.meter.tonicMidi = tonic;
      p.lane.tonicMidi = tonic;
    } else {
      p.meter.tonicMidi = 60;
      p.lane.tonicMidi = 60;
    }
    p.liveMidiFloat = -1.0;
    p.liveDetected = false;
    p.lane.clearTrail();
  }

  List<Map<String, dynamic>> _buildAdaptedPartEvents(_DuetPlayer p) {
    if (p.notationMode != MusicTheory.notationPitchBarOnly) {
      return DuetCatalog.buildPartEvents(_songId, p.num, p.diff, p.inst);
    }
    final pr = AppState.instance.getPersonalVocalRange();
    if (pr['calibrated'] != true) {
      return DuetCatalog.buildPartEvents(_songId, p.num, p.diff, p.inst);
    }
    final lo = (pr['low'] as num).toInt();
    final hi = (pr['high'] as num).toInt();
    final diffKey = DuetCatalog.difficulties.containsKey(p.diff) ? p.diff : 'medium';
    final raw = (_song['p${p.num}_$diffKey'] as List?) ?? const <dynamic>[];
    if (raw.isEmpty) return <Map<String, dynamic>>[];

    final rawMidis = <int>[
      for (final item in raw)
        if (item is Map) ((item['midi'] as num?)?.toInt() ?? 60),
    ];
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

    int foldIntoRange(int midi) {
      var m = midi + bestOct;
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
        return best;
      }
      return m;
    }

    final out = <Map<String, dynamic>>[];
    for (final rawItem in raw) {
      if (rawItem is! Map) continue;
      final baseMidi = (rawItem['midi'] as num?)?.toInt() ?? 60;
      final adapted = foldIntoRange(baseMidi);
      final ch = '${rawItem['chord'] ?? 'C'}';
      out.add(<String, dynamic>{
        'beat': (rawItem['beat'] as num?)?.toDouble() ?? 0.0,
        'dur': (rawItem['dur'] as num?)?.toDouble() ?? 1.0,
        'midi': adapted,
        'chord': ch,
        'label': MusicTheory.midiToFullName(adapted),
        'hit': false,
        'missed': false,
        'guide_played': false,
      });
    }
    return out;
  }

  void _rebuildCharts() {
    _p1.events = _buildAdaptedPartEvents(_p1);
    _p2.events = _buildAdaptedPartEvents(_p2);
    for (final p in [_p1, _p2]) {
      p.hits = 0;
      p.total = p.events.length;
    }
    _harmonyCombo = 0;
    _audioBeat = 0.0;
    _currentBeat = 0.0;
    _beat.value = 0.0;
    _syncPlayerGuides(_p1);
    _syncPlayerGuides(_p2);
  }

  void _startDuetInternal(AudioTrackSpec spec) {
    _showResult = false;
    _rebuildCharts();
    final startB = _isFreeJam ? 0.0 : -_beatsPerBar.toDouble();
    final bps = math.max(45.0, _bpm) / 60.0;
    final lagBeats = AudioEngine.instance.outputLatencySec * bps;
    _usesTrackAudio = true;
    _trackOriginBeat = startB;
    _trackBps = bps;
    _audioBeat = startB;
    _currentBeat = startB - lagBeats;
    _beat.value = _currentBeat;
    _lastTickBeat = -99;
    _p1LastHitBeat = -99.0;
    _p2LastHitBeat = -99.0;
    _isPlaying = true;
    _p1.mood = 'singing';
    _p2.mood = 'singing';
    _lastElapsed = Duration.zero;
    unawaited(AudioEngine.instance.playPreparedTrack(spec, loop: _isFreeJam));
    if (!_ticker.isActive) _ticker.start();
    if (!_micStarted) _startMicIfNeeded();
  }

  void _startPreviewInternal(AudioTrackSpec spec) {
    _showResult = false;
    _rebuildCharts();
    _p1PreviewTriggered.clear();
    _p2PreviewTriggered.clear();
    _p1.previewIdx = 0;
    _p2.previewIdx = 0;
    final bps = math.max(45.0, _bpm) / 60.0;
    final lagBeats = AudioEngine.instance.outputLatencySec * bps;
    _usesTrackAudio = true;
    _trackOriginBeat = 0.0;
    _trackBps = bps;
    _audioBeat = 0.0;
    _currentBeat = -lagBeats;
    _beat.value = _currentBeat;
    _lastTickBeat = -1;
    _isPreviewing = true;
    _lastElapsed = Duration.zero;
    _syncPlayerGuides(_p1);
    _syncPlayerGuides(_p2);
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    if (!_ticker.isActive) _ticker.start();
  }

  void _stopDuetInternal() {
    _prepToken++;
    final wasActive = _isPlaying || _isPreviewing || AudioEngine.instance.isTrackPlaying;
    final stopMic = _micStarted;
    _isPlaying = false;
    _isPreviewing = false;
    _preparingAudio = false;
    _prepProgress = null;
    _prepDetail = null;
    _usesTrackAudio = false;
    _micStarted = false;
    _p1PreviewTriggered.clear();
    _p2PreviewTriggered.clear();
    _p1.previewIdx = 0;
    _p2.previewIdx = 0;
    if (_ticker.isActive) _ticker.stop();
    AudioEngine.instance.stopTrack();
    teardownLiveAudio(stopMic: stopMic, stopAudio: wasActive);
    if (wasActive) {
      if (_p1.mood == 'singing') _p1.mood = 'idle';
      if (_p2.mood == 'singing') _p2.mood = 'idle';
    }
  }

  void _firePreviewEvents(_DuetPlayer p, Set<int> triggered) {
    final mod = p.module;
    final timbre = mod.timbre;
    final secPerBeat = 60.0 / math.max(45.0, _bpm);
    for (var i = 0; i < p.events.length; i++) {
      if (triggered.contains(i)) continue;
      final ev = p.events[i];
      final eb = (ev['beat'] as num).toDouble();
      if (_audioBeat >= eb - 0.02) {
        triggered.add(i);
        final dur = (((ev['dur'] as num?)?.toDouble() ?? 1.0) * secPerBeat * 0.92).clamp(0.18, 2.2);
        if (mod.isChordInstrument) {
          final sym = '${ev['chord']}';
          final mids = p.inst == MusicTheory.instrumentUkulele
              ? MusicTheory.ukuleleChordMidis(sym)
              : (p.inst == MusicTheory.instrumentGuitar
                  ? MusicTheory.guitarChordMidis(sym)
                  : MusicTheory.chordSymbolToMidis(sym, 4));
          final playMids = mids.isNotEmpty ? mids : MusicTheory.chordSymbolToMidis(sym, 4);
          AudioEngine.instance.playChord(playMids, duration: dur, timbre: timbre, strumStep: 0.018);
        } else {
          AudioEngine.instance.playNote((ev['midi'] as num).toInt(),
              duration: dur, timbre: timbre, volume: p.num == 1 ? 0.78 : 0.62);
        }
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _lastElapsed = elapsed;
    if ((!_isPlaying && !_isPreviewing) || !mounted) return;

    final audio = AudioEngine.instance;
    final bps = _usesTrackAudio ? _trackBps : (math.max(45.0, _bpm) / 60.0);
    final lagBeats = audio.outputLatencySec * bps;
    final hwPos = _usesTrackAudio ? audio.activeTrackPositionSec : null;

    if (_isPreviewing) {
      if (hwPos != null) {
        _audioBeat = _trackOriginBeat + hwPos * bps;
      } else {
        _audioBeat += dt * bps;
      }
      _currentBeat = _audioBeat - lagBeats;
      _beat.value = _currentBeat;
      if (!_usesTrackAudio) {
        final tick = _audioBeat.floor();
        if (tick > _lastTickBeat) {
          _lastTickBeat = tick;
          if (_metronomeOn) {
            audio.playClick(accent: MusicTheory.posMod(tick, math.max(1, _beatsPerBar)) == 0);
          }
        }
        _firePreviewEvents(_p1, _p1PreviewTriggered);
        _firePreviewEvents(_p2, _p2PreviewTriggered);
      }
      bool advancePreview(_DuetPlayer p) {
        var nextIdx = p.previewIdx;
        for (var i = 0; i < p.events.length; i++) {
          final eb = (p.events[i]['beat'] as num).toDouble();
          if (eb <= _currentBeat + 0.02) {
            nextIdx = i;
          } else {
            break;
          }
        }
        if (nextIdx != p.previewIdx) {
          p.previewIdx = nextIdx;
          _syncPlayerGuides(p);
          return true;
        }
        return false;
      }
      final visualChanged = advancePreview(_p1) | advancePreview(_p2);
      if (visualChanged) {
        setState(() {});
      }
      if (_currentBeat >= _totalBeats + 0.6) {
        setState(() {
          _stopDuetInternal();
          _audioBeat = 0.0;
          _currentBeat = 0.0;
          _beat.value = 0.0;
          _syncPlayerGuides(_p1);
          _syncPlayerGuides(_p2);
        });
      }
      return;
    }

    _p1.micCooldown = math.max(0.0, _p1.micCooldown - dt);
    _p2.micCooldown = math.max(0.0, _p2.micCooldown - dt);

    if (hwPos != null && !_isFreeJam) {
      _audioBeat = _trackOriginBeat + hwPos * bps;
    } else {
      _audioBeat += dt * bps;
    }
    _currentBeat = _audioBeat - lagBeats;
    _beat.value = _currentBeat;

    final trackAudioActive = _usesTrackAudio && audio.isTrackPlaying;
    final tick = _audioBeat.floor();
    if (tick > _lastTickBeat) {
      _lastTickBeat = tick;
      if (!trackAudioActive && (_metronomeOn || _audioBeat < 0.0)) {
        audio.playClick(accent: MusicTheory.posMod(tick, math.max(1, _beatsPerBar)) == 0);
      }
    }

    if (_isFreeJam) return;

    final changed = _updatePlayerEvents(_p1) | _updatePlayerEvents(_p2);
    if (_currentBeat >= _totalBeats + 1.0) {
      setState(_finishDuet);
      return;
    }
    if (changed) {
      setState(() {
        _syncPlayerGuides(_p1);
        _syncPlayerGuides(_p2);
      });
    }
  }

  /// Soft guide audio + marks missed events. Returns true when state changed.
  bool _updatePlayerEvents(_DuetPlayer p) {
    final win = (DuetCatalog.getDifficultyInfo(p.diff)['window_beats'] as num).toDouble();
    final mod = p.module;
    final timbre = mod.timbre;
    var changed = false;
    for (final ev in p.events) {
      final eb = (ev['beat'] as num).toDouble();
      if (_guideAudioOn && ev['guide_played'] != true && _audioBeat >= eb) {
        ev['guide_played'] = true;
        if (ev['hit'] != true) {
          if (mod.isChordInstrument) {
            final sym = '${ev['chord']}';
            final mids = p.inst == MusicTheory.instrumentUkulele
                ? MusicTheory.ukuleleChordMidis(sym)
                : (p.inst == MusicTheory.instrumentGuitar
                    ? MusicTheory.guitarChordMidis(sym)
                    : MusicTheory.chordSymbolToMidis(sym, 4));
            AudioEngine.instance.playChord(mids, duration: 0.55, timbre: timbre, strumStep: 0.016);
          } else {
            AudioEngine.instance.playNote((ev['midi'] as num).toInt(), duration: 0.45, timbre: timbre, volume: 0.40);
          }
        }
      }
      if (ev['hit'] != true && ev['missed'] != true && _currentBeat > eb + win) {
        ev['missed'] = true;
        p.status = 'Keep going! Next note coming up!';
        changed = true;
      }
    }
    return changed;
  }

  List<Map<String, dynamic>> _nextPending(_DuetPlayer p, [int count = 4]) {
    if (_isPreviewing) {
      if (p.events.isEmpty) return const [];
      final start = p.previewIdx.clamp(0, p.events.length - 1);
      return p.events.skip(start).take(count).toList();
    }
    final out = <Map<String, dynamic>>[];
    for (final ev in p.events) {
      if (ev['hit'] != true && ev['missed'] != true) {
        out.add(ev);
        if (out.length >= count) break;
      }
    }
    return out;
  }

  /// Pushes the next target into controllers (meter / pitch lane) and easy
  /// chord previews. Never called during build.
  void _syncPlayerGuides(_DuetPlayer p) {
    final upcoming = _nextPending(p, 1);
    if (upcoming.isEmpty) return;
    final cur = upcoming.first;
    final targetMidi = (cur['midi'] as num).toInt();
    if (p.hasMeter) p.meter.setTargetMidi(targetMidi, instrumentId: p.inst);
    if (p.hasLane) p.lane.setLiveTarget(targetMidi);
    if (p.module.isChordInstrument && (p.diff == 'easy' || _isPreviewing)) {
      p.activeChord = '${cur['chord']}';
    }
  }

  String _targetPillText(_DuetPlayer p) {
    final upcoming = _nextPending(p, 1);
    if (upcoming.isEmpty) return _isFreeJam ? 'Free Jam!' : 'Done!';
    final label = '${upcoming.first['label']}';
    final pitchOnly = p.notationMode == MusicTheory.notationPitchBarOnly;
    if (p.hideCues && pitchOnly) return 'Sing: $label';
    if (p.hideCues) return 'Read Staff!';
    return 'Next: $label';
  }

  void _onPlayerNoteInput(int pnum, int midi, String chordSym) {
    if (!mounted) return;
    final p = _player(pnum);
    if (!_isPlaying || _isFreeJam) {
      setState(() {
        p.status = 'Jamming ${chordSym.isNotEmpty ? chordSym : MusicTheory.midiToFullName(midi)}!';
        p.mood = 'happy';
      });
      return;
    }

    final win = (DuetCatalog.getDifficultyInfo(p.diff)['window_beats'] as num).toDouble();
    Map<String, dynamic>? best;
    var bestDiff = 999.0;
    for (final ev in p.events) {
      if (ev['hit'] == true || ev['missed'] == true) continue;
      final dt = (_currentBeat - (ev['beat'] as num).toDouble()).abs();
      if (dt <= win + 0.18 && dt < bestDiff) {
        bestDiff = dt;
        best = ev;
      }
    }
    if (best == null) return;

    var matched = false;
    final evMidi = (best['midi'] as num).toInt();
    if (chordSym.isNotEmpty && p.module.isChordInstrument) {
      matched = chordSym == '${best['chord']}';
    } else if (midi >= 0) {
      matched = midi == evMidi || MusicTheory.posMod(midi, 12) == MusicTheory.posMod(evMidi, 12);
    }
    if (!matched) return;

    setState(() {
      best!['hit'] = true;
      p.hits++;
      p.status = 'Nice hit! (${best['label']})';
      p.mood = 'excited';
      if (pnum == 1) {
        _p1LastHitBeat = _currentBeat;
      } else {
        _p2LastHitBeat = _currentBeat;
      }
      final inSync = (_p1LastHitBeat - _p2LastHitBeat).abs() <= 0.75;
      p.hitSerial++;
      if (inSync) {
        _harmonySerial++;
        _harmonyCombo++;
      }
      _syncPlayerGuides(p);
    });
  }

  void _onMicPitch(Map<String, dynamic> info) {
    if (!mounted || !_tickerEnabled || !_isPlaying) return;
    final _DuetPlayer micP;
    if (_p1.usesMic) {
      micP = _p1;
    } else if (_p2.usesMic) {
      micP = _p2;
    } else {
      return;
    }
    if (micP.hasLane) micP.lane.feedPitch(info, 0.05);
    if (micP.hasMeter) micP.meter.feedPitch(info);
    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final detected = info['detected'] == true;
    if (micP.hasBowed) {
      setState(() {
        micP.liveMidiFloat = midiF;
        micP.liveDetected = detected;
      });
    }
    if (!detected || micP.micCooldown > 0.0) return;
    final upcoming = _nextPending(micP, 1);
    if (upcoming.isEmpty) return;
    final targetMidi = (upcoming.first['midi'] as num).toInt();
    if (MusicTheory.pitchMatchesTarget(midiF, targetMidi, toleranceCents: 42.0, allowOctaveEquiv: true)) {
      micP.micCooldown = 0.25;
      _onPlayerNoteInput(micP.num, targetMidi, '');
    }
  }

  void _onMidiNote(MidiNoteEvent ev) {
    if (!mounted || !_tickerEnabled || !ev.isNoteOn) return;
    // USB/Bluetooth MIDI keyboard drives the keyboard player (piano/theory first, else P1).
    bool isKeyboard(String id) =>
        id == MusicTheory.instrumentPiano || id == MusicTheory.instrumentTheory;
    final p = isKeyboard(_p2.inst) && !isKeyboard(_p1.inst) ? _p2 : _p1;
    p.pianoKey.currentState?.flashNote(ev.midi);
    _onPlayerNoteInput(p.num, ev.midi, '');
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_tickerEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final int pnum;
    final int midi;
    if (DuetScreen.p1KeyMap.containsKey(key)) {
      pnum = 1;
      midi = DuetScreen.p1KeyMap[key]!;
    } else if (DuetScreen.p2KeyMap.containsKey(key)) {
      pnum = 2;
      midi = DuetScreen.p2KeyMap[key]!;
    } else {
      return KeyEventResult.ignored;
    }
    final p = _player(pnum);
    AudioEngine.instance.playNote(midi, duration: 0.75, timbre: p.module.timbre, volume: 0.85);
    p.pianoKey.currentState?.flashNote(midi);
    _onPlayerNoteInput(pnum, midi, '');
    return KeyEventResult.handled;
  }

  void _finishDuet() {
    _stopDuetInternal();
    AudioEngine.instance.playSfx('fanfare');
    widget.onCelebrationRequested?.call();

    final p1Acc = _p1.hits / math.max(1, _p1.total);
    final p2Acc = _p2.hits / math.max(1, _p2.total);
    final combined = (p1Acc + p2Acc) * 0.5;
    final outcome = AppState.instance.recordSessionComplete(
      sessionId: 'duet_$_songId',
      isDailyPitch: false,
      accuracy: combined,
      xpEarned: 50,
      gemsEarned: 20,
      instrumentUsed: _p1.inst,
    );
    _p1.mood = 'excited';
    _p2.mood = 'excited';
    _result = {
      'stars': (outcome['stars'] as num?)?.toInt() ?? 1,
      'p1_acc': p1Acc,
      'p2_acc': p2Acc,
    };
    _showResult = true;
  }

  Future<void> _chooseDuet() async {
    final res = await SongPickerDialog.showDuet(context, _songId);
    if (!mounted) return;
    if (res is String && res.isNotEmpty) selectSong(res);
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _onKeyEvent,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          if (!_focusNode.hasFocus) _focusNode.requestFocus();
        },
        child: LayoutBuilder(builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 1280.0;
          final sideBySide = w >= DuetScreen.sideBySideBreakpoint;
          final paneW = sideBySide ? (w - 12.0) * 0.5 : w;
          final bothMic = _p1.usesMic && _p2.usesMic;
          return SingleChildScrollView(
            key: const Key('duet_scroll'),
            primary: false,
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(w),
                if (_preparingAudio) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: audioLoadingBanner(
                      label: _prepLabel,
                      progress: _prepProgress,
                      detail: _prepDetail,
                      onCancel: stopDuet,
                      compact: w < 560.0,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                DuetTimelineWidget(
                  key: const Key('duet_timeline'),
                  p1Events: _p1.events,
                  p2Events: _p2.events,
                  p1Title: _timelineTitle(_p1),
                  p2Title: _timelineTitle(_p2),
                  p1ScoreText: '${_p1.hits}/${_p1.total}',
                  p2ScoreText: '${_p2.hits}/${_p2.total}',
                  p1HideLabels: _p1.hideCues,
                  p2HideLabels: _p2.hideCues,
                  isFreeJam: _isFreeJam,
                  freeJamChords: [
                    for (final c in (_song['chords_preview'] as List?) ?? const ['C', 'G', 'Am', 'F']) '$c'
                  ],
                  beatsPerBar: _beatsPerBar,
                  totalBeats: _totalBeats,
                  beatListenable: _beat,
                  isRunning: _isPlaying || _isPreviewing,
                  p1HitSerial: _p1.hitSerial,
                  p2HitSerial: _p2.hitSerial,
                  harmonySerial: _harmonySerial,
                  parchment: false,
                  height: w < DuetTimelineWidget.compactBreakpoint ? 132.0 : 118.0,
                ),
                if (bothMic) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Tip: Both players selected a mic instrument — Player 1 uses live mic pitch, '
                    'while Player 2 can tap the fingerboard/guide buttons or take turns!',
                    key: const Key('duet_shared_mic_tip'),
                    textAlign: TextAlign.center,
                    style: UITheme.bodyBoldStyle(size: 13, color: UITheme.orangeShadow),
                  ),
                ],
                if (_showResult) ...[
                  const SizedBox(height: 8),
                  _buildResultCard(w),
                ],
                const SizedBox(height: 8),
                if (sideBySide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildPlayerPane(_p1, paneW)),
                      const SizedBox(width: 12),
                      Expanded(child: _buildPlayerPane(_p2, paneW)),
                    ],
                  )
                else ...[
                  _buildPlayerPane(_p1, paneW),
                  const SizedBox(height: 12),
                  _buildPlayerPane(_p2, paneW),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  String _timelineTitle(_DuetPlayer p) {
    final d = '${DuetCatalog.getDifficultyInfo(p.diff)['label']}';
    return 'P${p.num}: ${p.module.displayName} ($d)';
  }

  Widget _buildHeader(double w) {
    final compact = w < UITheme.breakpointSmallPhone;
    final ctlH = compact ? 44.0 : 40.0;
    final title = Text(
      'Duet: ${_song['title'] ?? ''}',
      key: const Key('duet_title'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: UITheme.displayStyle(size: compact ? 17 : 18),
    );
    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StorybookButton(
          key: const Key('duet_choose_btn'),
          label: 'Choose Duet (${DuetCatalog.songs.length}) ▾',
          onPressed: _chooseDuet,
          fillColor: UITheme.purple,
          shadowColor: UITheme.purpleShadow,
          fontSize: 13,
          height: ctlH,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        ),
        StorybookSoftButton(
          key: const Key('duet_bpm_down'),
          label: '-8',
          onPressed: () => adjustBpm(-8.0),
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          fontSize: 12,
          height: ctlH,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        ),
        StorybookPill(
          key: const Key('duet_bpm_pill'),
          text: '${_bpm.round()} BPM',
          backgroundColor: const Color(0xFFEDE4D2),
          textColor: UITheme.textDark,
          fontSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        ),
        StorybookSoftButton(
          key: const Key('duet_bpm_up'),
          label: '+8',
          onPressed: () => adjustBpm(8.0),
          tintBg: UITheme.bgSubtle,
          textColor: UITheme.textDark,
          fontSize: 12,
          height: ctlH,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        ),
        StorybookSoftButton(
          key: const Key('duet_metro_btn'),
          label: _metronomeOn ? 'Metro: ON' : 'Metro: OFF',
          onPressed: () => setState(() => _metronomeOn = !_metronomeOn),
          tintBg: _metronomeOn ? UITheme.goldTint : UITheme.bgSubtle,
          textColor: _metronomeOn ? UITheme.orangeShadow : UITheme.textMuted,
          fontSize: 12,
          height: ctlH,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        StorybookSoftButton(
          key: const Key('duet_guide_btn'),
          label: _guideAudioOn ? 'Guide: ON' : 'Guide: OFF',
          onPressed: () => setState(() => _guideAudioOn = !_guideAudioOn),
          tintBg: _guideAudioOn ? UITheme.skyTint : UITheme.bgSubtle,
          textColor: _guideAudioOn ? UITheme.tealShadow : UITheme.textMuted,
          fontSize: 12,
          height: ctlH,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        if (!_isFreeJam)
          (_isPreviewing || _preparingAudio)
              ? StorybookButton(
                  key: const Key('duet_preview_btn'),
                  label: _preparingAudio ? 'Loading…' : 'Stop Preview',
                  onPressed: togglePreview,
                  fillColor: UITheme.orange,
                  shadowColor: UITheme.orangeShadow,
                  fontSize: 13,
                  height: ctlH,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                )
              : StorybookSoftButton(
                  key: const Key('duet_preview_btn'),
                  label: 'Hear Piece',
                  onPressed: togglePreview,
                  tintBg: UITheme.goldTint,
                  textColor: UITheme.orangeShadow,
                  fontSize: 13,
                  height: ctlH,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 130),
          child: StorybookButton(
            key: const Key('duet_play_btn'),
            label: _isPlaying ? '■ STOP DUET' : '▶ START DUET',
            onPressed: toggleDuet,
            fillColor: _isPlaying ? UITheme.red : UITheme.green,
            shadowColor: _isPlaying ? UITheme.redShadow : UITheme.greenShadow,
            fontSize: 13.5,
            height: ctlH,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          ),
        ),
      ],
    );

    final stack = w < DuetScreen.headerRowBreakpoint;
    return StorybookCard(
      key: const Key('duet_header'),
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [title, const SizedBox(height: 8), controls],
            )
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: math.max(300.0, w - 250.0)),
                  child: controls,
                ),
              ],
            ),
    );
  }

  Widget _buildResultCard(double w) {
    final stars = (_result['stars'] as int?) ?? 1;
    final starStr = formatStars(stars, separator: ' ');
    final p1Acc = ((_result['p1_acc'] as double?) ?? 0.0) * 100.0;
    final p2Acc = ((_result['p2_acc'] as double?) ?? 0.0) * 100.0;
    String part(_DuetPlayer p, double acc) =>
        'P${p.num} ${p.module.displayName} (${DuetCatalog.getDifficultyInfo(p.diff)['label']}): ${acc.round()}%';

    final mid = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Duet Complete!  $starStr',
          textAlign: TextAlign.center,
          style: UITheme.displayStyle(size: 20, color: UITheme.greenShadow),
        ),
        const SizedBox(height: 4),
        Text(
          '${part(_p1, p1Acc)}   |   ${part(_p2, p2Acc)}   |   +50 XP',
          textAlign: TextAlign.center,
          style: UITheme.bodyStyle(size: 13),
        ),
      ],
    );
    final again = StorybookButton(
      key: const Key('duet_play_again'),
      label: 'PLAY DUET AGAIN',
      onPressed: startDuet,
      fontSize: 14,
      height: 44,
    );
    const m1 = MascotWidget(companionId: 'pip', mood: 'excited', size: 68, tappable: false);
    const m2 = MascotWidget(companionId: 'bramble', mood: 'excited', size: 68, tappable: false);
    final vertical = w < UITheme.breakpointMobile;
    return StorybookCard(
      key: const Key('duet_result_card'),
      color: const Color(0xFFFFF9EA),
      borderColor: UITheme.yellow,
      borderWidth: 2,
      radius: 18,
      padding: const EdgeInsets.all(12),
      child: vertical
          ? Column(
              children: [
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [m1, SizedBox(width: 14), m2]),
                const SizedBox(height: 8),
                mid,
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: again),
              ],
            )
          : Row(
              children: [
                m1,
                const SizedBox(width: 14),
                Expanded(child: mid),
                const SizedBox(width: 14),
                m2,
                const SizedBox(width: 14),
                again,
              ],
            ),
    );
  }

  Widget _buildPlayerPane(_DuetPlayer p, double paneW) {
    final pcol = p.color;
    final mod = p.module;
    final stackHdr = paneW < 460.0;
    final showMascot = paneW >= 390.0;
    final compact = paneW < UITheme.breakpointSmallPhone;

    final nameBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${p.name} — ${p.role}',
          style: UITheme.displayStyle(size: compact ? 16 : 15, color: pcol),
        ),
        const SizedBox(height: 2),
        Text(
          p.status,
          key: Key('duet_p${p.num}_status'),
          style: UITheme.bodyStyle(size: compact ? 13 : 12, color: UITheme.textMuted),
        ),
      ],
    );

    final hdrLeft = Row(
      children: [
        if (showMascot) ...[
          MascotWidget(
            key: Key('duet_p${p.num}_mascot'),
            companionId: p.mascotChar,
            mood: p.mood,
            size: 56,
            tappable: false,
          ),
          const SizedBox(width: 8),
        ],
        Expanded(child: nameBlock),
      ],
    );

    final hdrActions = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StorybookPill(
          key: Key('duet_p${p.num}_target'),
          text: _targetPillText(p),
          backgroundColor: pcol,
          fontSize: compact ? 13 : 12,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        ),
        if (p.hideCues)
          StorybookButton(
            key: Key('duet_p${p.num}_cue_btn'),
            label: 'Staff Only',
            onPressed: () => togglePlayerHideCues(p.num),
            fillColor: UITheme.purple,
            shadowColor: UITheme.purpleShadow,
            fontSize: 12,
            radius: 10,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          )
        else
          StorybookSoftButton(
            key: Key('duet_p${p.num}_cue_btn'),
            label: 'Hide Keys',
            onPressed: () => togglePlayerHideCues(p.num),
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
            fontSize: 12,
            height: 40,
          ),
      ],
    );

    final header = stackHdr
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [hdrLeft, const SizedBox(height: 8), hdrActions],
          )
        : Row(
            children: [
              Expanded(child: hdrLeft),
              const SizedBox(width: 8),
              hdrActions,
            ],
          );

    final enabledIds = AppState.instance.enabledInstruments;
    final modules = [
      for (final iid in enabledIds) InstrumentRegistry.getModule(iid),
    ];
    if (!modules.any((m) => m.id == p.inst)) {
      modules.insert(0, mod);
    }
    final hasMoreInCatalog = modules.length < InstrumentRegistry.getAllIds().length;
    final cfgRow = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: compact ? 160 : 150,
          child: StorybookDropdown<String>(
            key: Key('duet_p${p.num}_inst'),
            value: p.inst,
            borderColor: mod.color,
            height: compact ? 46 : 42,
            fontSize: 13,
            isExpanded: true,
            items: [
              for (final m in modules)
                DropdownMenuItem<String>(
                  value: m.id,
                  child: Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              if (hasMoreInCatalog)
                const DropdownMenuItem<String>(
                  value: '__browse__',
                  child: Text('More instruments…', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) async {
              if (id == '__browse__') {
                final picked = await InstrumentCatalogDialog.showPicker(
                  context,
                  selectedId: p.inst,
                  title: 'Choose Player ${p.num} Instrument',
                );
                if (picked != null && mounted) setPlayerInstrument(p.num, picked);
                return;
              }
              if (id != null) setPlayerInstrument(p.num, id);
            },
          ),
        ),
        for (final did in DuetCatalog.difficultyOrder)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72),
            child: StorybookSegmentedButton(
              key: Key('duet_p${p.num}_diff_$did'),
              label: '${DuetCatalog.difficulties[did]!['label']}',
              active: p.diff == did,
              accent: DuetCatalog.difficulties[did]!['color'] as Color,
              fontSize: 13,
              height: compact ? 46 : 40,
              onPressed: () => setPlayerDifficulty(p.num, did),
            ),
          ),
      ],
    );

    return StorybookCard(
      key: Key('duet_p${p.num}_panel'),
      radius: 18,
      borderColor: Color.lerp(pcol, UITheme.borderHairline, 0.45)!,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 8),
          cfgRow,
          const SizedBox(height: 8),
          ..._buildStage(p, paneW),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Per-instrument duet stages
  // ---------------------------------------------------------------------------

  List<int> _upcomingMidis(_DuetPlayer p, int fallback) {
    final up = _nextPending(p, 4);
    return up.isEmpty ? [fallback] : [for (final e in up) (e['midi'] as num).toInt()];
  }

  int _targetMidi(_DuetPlayer p, int fallback) {
    final up = _nextPending(p, 1);
    return up.isEmpty ? fallback : (up.first['midi'] as num).toInt();
  }

  String _targetChord(_DuetPlayer p) {
    final up = _nextPending(p, 1);
    return up.isEmpty ? '' : '${up.first['chord']}';
  }

  Widget _tip(String text, {Color color = UITheme.textMuted}) => Text(
        text,
        textAlign: TextAlign.center,
        style: UITheme.bodyStyle(size: 12, color: color),
      );

  Widget _meter(_DuetPlayer p) => SizedBox(
        key: Key('duet_p${p.num}_meter'),
        height: 54,
        child: PitchMeterWidget(controller: p.meter, thinMode: true),
      );

  Widget _lane(_DuetPlayer p, double height) => VocalPitchLaneWidget(
        key: Key('duet_p${p.num}_lane'),
        controller: p.lane,
        compactMode: true,
        height: height,
      );

  List<double> _upcomingDurations(_DuetPlayer p) {
    final up = _nextPending(p, 4);
    return up.isEmpty ? const [1.0] : [for (final e in up) ((e['dur'] as num?)?.toDouble() ?? 1.0)];
  }

  Widget _staff(_DuetPlayer p, String clef, int fallback, double height, {bool blackInk = false}) {
    final ks = MusicTheory.getKeySignatureInfo(_keySignature);
    final preferFlats = p.module.preferFlats || ks['prefer_flats'] == true;
    return StaffWidget(
      key: Key('duet_p${p.num}_staff'),
      midis: _upcomingMidis(p, fallback),
      durations: _upcomingDurations(p),
      clef: clef,
      keySignature: _keySignature,
      timeSignature: _timeSignature,
      preferFlats: preferFlats,
      displayOctaveShift: p.module.writtenStaffMidiOffset,
      colorNotes: blackInk ? false : AppState.instance.colorKeysEnabled,
      height: height,
    );
  }

  List<Widget> _gap(List<Widget> children) => spacedWidgets(children, gap: 8);

  List<Widget> _buildStage(_DuetPlayer p, double paneW) {
    final mod = p.module;
    final nmode = mod.notationMode;
    final clef = mod.defaultClef == 'bass' ? 'bass' : 'treble';

    // SIGHT-READING MODE: follows the 3-tier notation policy.
    if (p.hideCues) {
      final keyHint = p.num == 1 ? 'Z X C V B N M ,' : 'Q W E R T Y U I';
      return _gap([
        if (nmode != MusicTheory.notationPitchBarOnly)
          _staff(p, clef, clef == 'bass' ? 48 : 60,
              nmode == MusicTheory.notationStaffOnly ? 134 : 112,
              blackInk: true),
        if (nmode == MusicTheory.notationPitchBarOnly) _lane(p, 108),
        if (nmode != MusicTheory.notationStaffOnly) _meter(p),
        _tip(
          nmode == MusicTheory.notationPitchBarOnly
              ? 'Sing the note shown in the pitch bar via Mic!'
              : 'Keyboard hidden! Read the staff & play via Mic or PC keys [$keyHint].',
          color: UITheme.purpleShadow,
        ),
      ]);
    }

    switch (p.inst) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        return _pianoStage(p, 55, 76, 162);
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        return [_chordStage(p, paneW)];
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        final target = _targetMidi(p, p.inst == MusicTheory.instrumentCello ? 48 : 62);
        return _gap([
          _staff(p, clef, target, 104),
          _meter(p),
          BowedStringWidget(
            key: Key('duet_p${p.num}_bowed'),
            instrumentId: p.inst,
            targetMidi: target,
            liveMidiFloat: p.liveMidiFloat,
            liveDetected: p.liveDetected,
            showFingerTapes: p.diff != 'hard' || _isPreviewing,
            height: 156,
            onNoteTapped: (m) => _onPlayerNoteInput(p.num, m, ''),
          ),
        ]);
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        final target = _targetMidi(p, 74);
        return _gap([
          _staff(p, 'treble', target, 104),
          WindFingeringWidget(
            key: Key('duet_p${p.num}_wind'),
            instrumentId: p.inst,
            targetMidi: target,
            height: 136,
            onNotePlayed: (m) => _onPlayerNoteInput(p.num, m, ''),
          ),
        ]);
      case MusicTheory.instrumentTrumpet:
        final target = _targetMidi(p, 65);
        return _gap([
          _staff(p, 'treble', target, 104),
          TrumpetValveWidget(
            key: Key('duet_p${p.num}_trumpet'),
            targetMidi: target,
            mode: TrumpetValveWidget.modeDiagram,
            height: 144,
            onNoteBlown: (m, _) => _onPlayerNoteInput(p.num, m, ''),
          ),
        ]);
      case MusicTheory.instrumentVoice:
        return _gap([
          _lane(p, 104),
          _meter(p),
          _voiceNoteButtons(p),
        ]);
      case MusicTheory.instrumentOtamatone:
        final target = _targetMidi(p, 64);
        return _gap([
          _staff(p, 'treble', target, 100),
          _meter(p),
          OtamatoneWidget(
            key: Key('duet_p${p.num}_otamatone'),
            targetMidi: target,
            liveMidiFloat: p.liveMidiFloat,
            liveDetected: p.liveDetected,
            showNoteGuides: p.diff != 'hard' || _isPreviewing,
            sightReadMode: p.hideCues,
            showOctaveSwitch: false,
            height: 146,
            onNoteTapped: (m) => _onPlayerNoteInput(p.num, m, ''),
          ),
        ]);
    }

    // Universal stage for custom modules (still obeys the 3-tier policy).
    if (nmode == MusicTheory.notationPitchBarOnly) {
      return _gap([_lane(p, 104), _meter(p)]);
    }
    final rng = mod.duetRange;
    return _gap([
      if (nmode == MusicTheory.notationStaffAndThinPitch) _meter(p),
      ..._pianoStage(p, rng.min.clamp(36, 60), rng.max.clamp(60, 84), 152),
    ]);
  }

  List<Widget> _pianoStage(_DuetPlayer p, int lo, int hi, double height) {
    final target = _targetMidi(p, -1);
    final kh = p.num == 1 ? 'PC Keys: Z X C V B N M ,' : 'PC Keys: Q W E R T Y U I';
    final showGuides = p.diff != 'hard' || _isPreviewing;
    return [
      PianoWidget(
        key: p.pianoKey,
        startMidi: lo,
        endMidi: hi,
        height: height,
        colorKeys: AppState.instance.colorKeysEnabled,
        showLabels: showGuides,
        guideMidis: (!showGuides || target < 0) ? const <int>[] : <int>[target],
        timbre: p.module.timbre,
        keyboardInputEnabled: false,
        onNotePressed: (m) => _onPlayerNoteInput(p.num, m, ''),
      ),
      const SizedBox(height: 6),
      _tip('Tap keys or use $kh'),
    ];
  }

  List<int> _voiceButtonMidis(_DuetPlayer p) {
    final pr = AppState.instance.getPersonalVocalRange();
    if (pr['calibrated'] != true) {
      return const [60, 62, 64, 65, 67, 69, 71, 72];
    }
    final lo = (pr['low'] as num).toInt();
    final hi = (pr['high'] as num).toInt();
    final whites = <int>[
      for (var m = lo; m <= hi; m++)
        if (!MusicTheory.isBlackKey(m)) m,
    ];
    if (whites.length <= 8) {
      if (whites.isNotEmpty) return whites;
      return [lo, hi];
    }
    // Prefer a contiguous 8-note C-to-C white-key window inside [lo, hi] that best covers
    // the adapted duet events (falling back to comfortable_home when Free Jam has no events).
    final evMidis = <int>[
      for (final ev in p.events) (ev['midi'] as num).toInt(),
    ];
    final targetCenter = evMidis.isNotEmpty
        ? (evMidis.reduce(math.min) + evMidis.reduce(math.max)) * 0.5
        : ((pr['comfortable_home'] as num?)?.toDouble() ?? (lo + hi) * 0.5);
    var bestStart = 0;
    var bestScore = double.infinity;
    for (var i = 0; i <= whites.length - 8; i++) {
      final wLo = whites[i];
      final wHi = whites[i + 7];
      var score = 0.0;
      for (final em in evMidis) {
        if (em < wLo) score += (wLo - em) * 5.0;
        if (em > wHi) score += (em - wHi) * 5.0;
      }
      // Gentle preference for anchoring on a C octave (matching C-major duet songs).
      if (MusicTheory.posMod(wLo, 12) == 0) score -= 0.5;
      score += ((wLo + wHi) * 0.5 - targetCenter).abs() * 0.1;
      if (score < bestScore) {
        bestScore = score;
        bestStart = i;
      }
    }
    return whites.sublist(bestStart, bestStart + 8);
  }

  Widget _voiceNoteButtons(_DuetPlayer p) {
    final pr = AppState.instance.getPersonalVocalRange();
    final isCal = pr['calibrated'] == true;
    final notes = _voiceButtonMidis(p);
    final tonic = isCal ? notes.first : 60;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in notes)
          StorybookSoftButton(
            key: Key('duet_p${p.num}_voice_$m'),
            label: isCal
                ? '${MusicTheory.midiToFullName(m)} (${MusicTheory.midiToMovableSolfege(m, tonic)})'
                : '${MusicTheory.midiToNoteName(m)} (${MusicTheory.midiToSolfege(m)})',
            onPressed: () {
              AudioEngine.instance.playNote(m, duration: 0.75, timbre: 'voice', volume: 0.85);
              _onPlayerNoteInput(p.num, m, '');
            },
            tintBg: UITheme.roseTint,
            textColor: UITheme.roseShadow,
            fontSize: 13,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
      ],
    );
  }

  void _pressChord(_DuetPlayer p, String csym) {
    setState(() => p.activeChord = csym);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      p.fretKey.currentState?.strumCurrent();
    });
    _onPlayerNoteInput(p.num, -1, csym);
  }

  Widget _chordStage(_DuetPlayer p, double paneW) {
    final mod = p.module;
    final isUke = p.inst == MusicTheory.instrumentUkulele;
    final stackChord = paneW < 430.0;
    final targetChord = _targetChord(p);

    final board = buildFrettedBoard(
      key: p.fretKey,
      instrumentId: p.inst,
      mode: FretboardMode.diagramView,
      targetChord: p.activeChord,
      height: 184,
    );

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StorybookButton(
          key: Key('duet_p${p.num}_strum'),
          label: 'STRUM ${p.activeChord}',
          onPressed: () {
            p.fretKey.currentState?.strumCurrent();
            _onPlayerNoteInput(p.num, -1, p.activeChord);
          },
          fillColor: isUke ? UITheme.teal : UITheme.orange,
          shadowColor: isUke ? UITheme.tealShadow : UITheme.orangeShadow,
          fontSize: 14,
          height: 48,
          expand: true,
        ),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final itemW = ((c.maxWidth - 5.0) / 2.0).floorToDouble();
          return Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final csym in DuetScreen.chordPalette)
                SizedBox(
                  width: itemW,
                  child: _chordButton(p, mod, csym, targetChord),
                ),
            ],
          );
        }),
      ],
    );

    return responsiveSplit(
      stacked: stackChord,
      primary: board,
      secondary: side,
      gap: 8,
      rowAlignment: CrossAxisAlignment.start,
    );
  }

  Widget _chordButton(_DuetPlayer p, InstrumentModule mod, String csym, String targetChord) {
    final key = Key('duet_p${p.num}_chord_$csym');
    void onTap() => _pressChord(p, csym);
    if (csym == targetChord && p.diff != 'hard') {
      return StorybookButton(
        key: key,
        label: csym,
        onPressed: onTap,
        fillColor: UITheme.green,
        shadowColor: UITheme.greenShadow,
        fontSize: 13,
        radius: 10,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        expand: true,
      );
    }
    if (csym == p.activeChord) {
      return StorybookButton(
        key: key,
        label: csym,
        onPressed: onTap,
        fillColor: mod.color,
        shadowColor: mod.accentColor,
        fontSize: 13,
        radius: 10,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        expand: true,
      );
    }
    return StorybookSoftButton(
      key: key,
      label: csym,
      onPressed: onTap,
      tintBg: UITheme.bgSubtle,
      textColor: UITheme.textDark,
      fontSize: 13,
      radius: 10,
      height: 42,
      expand: true,
    );
  }
}
