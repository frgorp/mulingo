// Singing Karaoke & Vocal Coach screen.
//
// - Live scrolling Pitch Lane + synchronized lyrics (Pitch Bar Only — 3-tier
//   notation policy, AGENTS.md §4A): rising/falling live voice curve, glowing
//   Voice Dot, honey NOW playhead and lyric bars (`VocalPitchLaneWidget` karaoke mode)
// - Precision `PitchMeterWidget` (full on tablet, 54px thin bar on < 560dp phones)
// - Vocal Trouble-Note Coach: post-song summary + slow-loop "Coach Tricky Notes!" drill
// - YouTube URL importer (desktop yt-dlp) + offline LRC / VTT / plain lyrics paste
// - Key: Auto / Orig pill: `VocalCoachAnalyzer.computeOptimalTranspose()` fits the
//   melody into the singer's personal range (`AppState.getPersonalVocalRange()`)
// - 1-tap Key Anchor (Do–Mi–Sol–Do in the sung key, mic suppressed while it sounds)
//   + post-song Vocal Stability & Breath Coaching card (`VocalCoachAnalyzer.summarize`)
// - Phrase Looper: lyric events auto-grouped into 4–6 note phrases; "Loop Phrase"
//   pill + ◀ ▶ stepper rewinds the selected phrase so singers drill a tricky hook
// - Quiet Room: "Sing Next" fallback simulates an in-tune take of the next note

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../services/youtube_importer.dart';
import '../state/app_state.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

class KaraokeScreen extends StatefulWidget {
  const KaraokeScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.pendingKaraokeIdNotifier,
    this.onCelebrationRequested,
  });

  final MulingoRouter router;

  /// When a non-null song id arrives, that song is selected and the notifier reset to null.
  final ValueNotifier<String?>? pendingKaraokeIdNotifier;

  /// Fired on a SUPERSTAR run (all notes in tune) so the shell can launch confetti.
  final VoidCallback? onCelebrationRequested;

  static const double smallMobileBreakpoint = 560.0;
  static const double phraseGapSec = 0.45;
  static const int phraseMinNotes = 4;
  static const int phraseMaxNotes = 6;
  static const double phrasePrerollSec = 0.6;
  static const double phraseLoopTailSec = 0.2;
  static const double windowPast = 1.2;
  static const double windowFuture = 4.0;
  static const double tabletWindowSec = windowPast + windowFuture;
  static const double mobileWindowSec = 3.2;

  // ---------------------------------------------------------------------------
  // Pure phrase grouping (exposed for tests):
  //   1. Natural segments split on breaths/pauses >= 0.45s and on lyric punctuation
  //   2. Tiny fragments (< 3 notes) merge into a neighbour when no breath separates them
  //   3. Long segments split into evenly balanced 4–6 note phrases (7 -> 4+3, 13 -> 5+4+4)
  // ---------------------------------------------------------------------------
  static List<Map<String, dynamic>> computePhrases(List<Map<String, dynamic>> events) {
    final out = <Map<String, dynamic>>[];
    final n = events.length;
    if (n == 0) return out;
    final segs = <List<int>>[];
    var first = 0;
    for (var i = 0; i < n; i++) {
      var split = i == n - 1;
      if (!split) {
        split = _eventGap(events, i) >= phraseGapSec ||
            _lyricEndsPhrase((events[i]['lyric'] ?? '').toString());
      }
      if (split) {
        segs.add([first, i]);
        first = i + 1;
      }
    }
    final merged = <List<int>>[];
    for (final seg in segs) {
      if (merged.isNotEmpty) {
        final prev = merged.last;
        final joinable = _eventGap(events, prev[1]) < phraseGapSec;
        if (joinable && (prev[1] - prev[0] + 1 < phraseMinNotes - 1)) {
          merged[merged.length - 1] = [prev[0], seg[1]];
          continue;
        }
      }
      merged.add(seg);
    }
    if (merged.length >= 2) {
      final tail = merged.last;
      final before = merged[merged.length - 2];
      if (tail[1] - tail[0] + 1 < phraseMinNotes - 1 &&
          _eventGap(events, before[1]) < phraseGapSec) {
        merged[merged.length - 2] = [before[0], tail[1]];
        merged.removeLast();
      }
    }
    for (final seg in merged) {
      final count = seg[1] - seg[0] + 1;
      final chunks = math.max(1, (count / phraseMaxNotes).ceil());
      final baseSz = count ~/ chunks;
      final extra = count % chunks;
      var cur = seg[0];
      for (var c = 0; c < chunks; c++) {
        final sz = baseSz + (c < extra ? 1 : 0);
        final fe = events[cur];
        final le = events[cur + sz - 1];
        out.add({
          'first': cur,
          'last': cur + sz - 1,
          'start': _num(fe['start'], 0.0),
          'end': _num(le['start'], 0.0) + _num(le['duration'], 0.0),
        });
        cur += sz;
      }
    }
    return out;
  }

  static bool _lyricEndsPhrase(String lyric) {
    final clean = lyric.trim();
    if (clean.isEmpty) return false;
    return ',.!?;:…'.contains(clean.substring(clean.length - 1));
  }

  static double _eventGap(List<Map<String, dynamic>> events, int i) {
    if (i < 0 || i + 1 >= events.length) return 999.0;
    final ev = events[i];
    final nxt = events[i + 1];
    return _num(nxt['start'], 0.0) - (_num(ev['start'], 0.0) + _num(ev['duration'], 0.0));
  }

  static double _num(dynamic v, double fallback) => (v is num) ? v.toDouble() : fallback;

  static List<Map<String, dynamic>> transposeEvents(List<Map<String, dynamic>> raw, int semi) {
    return [
      for (final ev in raw)
        {
          ...ev,
          if (semi != 0) 'midi': (((ev['midi'] as num?) ?? 60).toInt() + semi).clamp(36, 96),
        },
    ];
  }

  @override
  State<KaraokeScreen> createState() => KaraokeScreenState();
}

class KaraokeScreenState extends State<KaraokeScreen> with SingleTickerProviderStateMixin {
  // --- Chart & playback ---
  Map<String, dynamic> _chart = {};
  List<Map<String, dynamic>> _events = [];
  bool _playing = false;
  bool _previewing = false;
  bool _preparingAudio = false;
  int _prepToken = 0;
  String _prepLabel = 'Caching vocal audio…';
  double? _prepProgress;
  String? _prepDetail;
  AudioTrackSpec? _activeTrackSpec;
  bool _usesTrackAudio = false;
  double _trackOriginSongTime = 0.0;
  double _trackEndSongTime = 0.0;
  double _trackSpeed = 1.0;
  double _audioTime = 0.0;
  double _playTime = 0.0;
  double _speed = 1.0;
  bool _guideVoice = true;
  int _lastTriggeredIdx = -1;
  int _lastMeterTarget = -1;
  final List<Map<String, dynamic>> _eventStats = []; // {hits, samples, sum_cents}
  bool _coachingMode = false;
  final List<Map<String, dynamic>> _coachTroubleList = [];
  final List<Map<String, dynamic>> _songEntries = []; // {kind, idx|chart, full_title}
  int _selectedEntry = 0;
  int _currentBuiltinIdx = 0;
  bool _isCurrentBuiltin = true;
  String _lastVocalRangeId = '';

  // --- Personal-range Key Transposer ---
  String _keyMode = 'auto';
  int _transposeSemi = 0;
  Map<String, dynamic> _origChart = {};
  int _songRootMidi = 60;
  String _lastRangeSig = '';
  int _keyAnchorPlays = 0;

  // --- Live Vocal Coach ---
  final VocalCoachAnalyzer _coach = VocalCoachAnalyzer();
  final Stopwatch _micClock = Stopwatch()..start();
  int _lastMicUs = 0;
  double _hintTick = 0.0;
  Map<String, dynamic> _lastVocalSummary = {};

  // --- Phrase Looper ---
  List<Map<String, dynamic>> _phrases = [];
  bool _phraseLoop = false;
  int _phraseIdx = 0;
  int _phraseLoopsDone = 0;

  // --- Post-song coach card ---
  bool _coachVisible = false;
  String _vocalBadge = '';
  Color _vocalBadgeColor = UITheme.green;
  String _vocalTip = '';
  String _coachSummary = '';
  bool _drillVisible = false;

  // --- Import panel ---
  bool _importOpen = false;
  StateSetter? _dialogSetState;
  BuildContext? _dialogCtx;
  bool _extractPitch = true;
  bool _importBusy = false;
  String _importStatus = '';
  final TextEditingController _ytUrlCtrl = TextEditingController();
  final TextEditingController _pasteTitleCtrl = TextEditingController();
  final TextEditingController _pasteTextCtrl = TextEditingController();

  // --- Widgets / controllers ---
  final VocalPitchLaneController _lane = VocalPitchLaneController(toleranceCents: 45);
  final PitchMeterController _meter =
      PitchMeterController(instrumentId: MusicTheory.instrumentVoice, toleranceCents: 28);
  final ValueNotifier<(String, String)> _playLyrics = ValueNotifier(('', ''));
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;
  StreamSubscription<Map<String, dynamic>>? _micSub;
  bool _micStartedByUs = false;
  ValueListenable<bool>? _tickerModeNotifier;
  ValueNotifier<String?>? _pendingNotifier;
  double _width = 1280.0;
  double _configuredWindowSec = KaraokeScreen.tabletWindowSec;
  bool _disposed = false;

  // ===========================================================================
  // Public API (SongsHubScreen GlobalKey + tests)
  // ===========================================================================
  bool get isPlaying => _playing;
  bool get isPreviewing => _previewing;
  bool get isPreparingAudio => _preparingAudio;
  bool get isCoachingMode => _coachingMode;
  double get audioTime => _audioTime;
  double get playTime => _playTime;
  double get speed => _speed;
  bool get guideVoice => _guideVoice;
  String get keyMode => _keyMode;
  int get transposeSemitones => _transposeSemi;
  int get keyAnchorRoot => _songRootMidi + _transposeSemi;
  int get keyAnchorPlayCount => _keyAnchorPlays;
  List<Map<String, dynamic>> get phrases => List.unmodifiable(_phrases);
  int get phraseCount => _phrases.length;
  bool get isPhraseLoopActive => _phraseLoop && _phrases.isNotEmpty;
  int get activePhraseIndex => _phraseIdx;
  int get phraseLoopsDone => _phraseLoopsDone;
  Map<String, dynamic> get lastVocalSummary => _lastVocalSummary;
  Map<String, dynamic> get currentChart => _chart;
  String get currentSongId => (_chart['id'] ?? '').toString();
  List<Map<String, dynamic>> get events => List.unmodifiable(_events);
  bool get isCoachCardVisible => _coachVisible;
  bool get isTroubleDrillAvailable => _coachVisible && _drillVisible;
  int get troubleNoteCount => _coachTroubleList.length;
  double get activeWindowSec => _configuredWindowSec;
  VocalPitchLaneController get laneController => _lane;
  PitchMeterController get meterController => _meter;
  int get songEntryCount => _songEntries.length;
  bool get isImportDialogOpen => _importOpen;

  /// Number of events already nailed (>= 2 on-target frames).
  int get nailedCount => _eventStats.where((s) => (s['hits'] as int) >= 2).length;

  // ===========================================================================
  // Lifecycle
  // ===========================================================================
  @override
  void initState() {
    super.initState();
    _micSub = MicPitchEngine.instance.pitchStream.listen(_onMicPitch);
    AppState.instance.addListener(_onAppStateChanged);
    _rebuildSongEntries();
    _loadBuiltinSong(0, notify: false);
    _attachPending(widget.pendingKaraokeIdNotifier);
    unawaited(YouTubeImporter.ensureStorageDir().then((_) {
      if (!mounted || _disposed) return;
      final before = _songEntries.length;
      _rebuildSongEntries();
      if (_songEntries.length != before) setState(() {});
    }).catchError((_) {}));
  }

  static double _windowSecForWidth(double w) =>
      w < KaraokeScreen.smallMobileBreakpoint ? KaraokeScreen.mobileWindowSec : KaraokeScreen.tabletWindowSec;

  void _syncLaneWindowForWidth(double w) {
    final targetWin = _windowSecForWidth(w);
    if ((targetWin - _configuredWindowSec).abs() < 0.01) return;
    _configuredWindowSec = targetWin;
    if (_events.isNotEmpty) {
      final t = _playTime;
      _lane.configureKaraoke(_events, windowSec: _configuredWindowSec);
      _lane.tonicMidi = keyAnchorRoot;
      _lane.setPlayheadTime(t);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerModeNotifier = TickerMode.getNotifier(context);
    final mqW = MediaQuery.maybeSizeOf(context)?.width;
    if (mqW != null && mqW > 0 && !_playing && !_previewing) {
      _width = mqW;
      _syncLaneWindowForWidth(mqW);
    }
  }

  @override
  void didUpdateWidget(covariant KaraokeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pendingKaraokeIdNotifier != widget.pendingKaraokeIdNotifier) {
      _attachPending(widget.pendingKaraokeIdNotifier);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _prepToken++;
    _pendingNotifier?.removeListener(_onPendingChanged);
    _pendingNotifier = null;
    AppState.instance.removeListener(_onAppStateChanged);
    unawaited(_micSub?.cancel());
    _micSub = null;
    final wasActive = _playing || _previewing || _micStartedByUs || AudioEngine.instance.isTrackPlaying;
    _playing = false;
    _previewing = false;
    _preparingAudio = false;
    _activeTrackSpec = null;
    _usesTrackAudio = false;
    if (wasActive) {
      _stopMicAndAudio();
    }
    _ticker.dispose();
    _lane.dispose();
    _meter.dispose();
    _playLyrics.dispose();
    _ytUrlCtrl.dispose();
    _pasteTitleCtrl.dispose();
    _pasteTextCtrl.dispose();
    super.dispose();
  }

  void _safeSetState([VoidCallback? fn]) {
    if (_disposed) {
      fn?.call();
      return;
    }
    safeSetState(this, fn);
  }

  void _attachPending(ValueNotifier<String?>? n) {
    _pendingNotifier?.removeListener(_onPendingChanged);
    _pendingNotifier = n;
    if (n == null) return;
    n.addListener(_onPendingChanged);
    if (n.value != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _onPendingChanged());
    }
  }

  void _onPendingChanged() {
    final n = _pendingNotifier;
    if (n == null || _disposed) return;
    final id = n.value;
    if (id == null) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _onPendingChanged());
      return;
    }
    n.value = null;
    if (id.trim().isNotEmpty) selectSongById(id);
  }

  void _onAppStateChanged() {
    if (_disposed || _playing || _previewing || _coachingMode) return;
    final curVr = AppState.instance.vocalRangeId;
    final curSig = _computeRangeSig();
    if (_lastVocalRangeId.isNotEmpty && curVr != _lastVocalRangeId && _isCurrentBuiltin) {
      _loadBuiltinSong(_currentBuiltinIdx);
    } else if (_lastRangeSig.isNotEmpty && curSig != _lastRangeSig && _origChart.isNotEmpty) {
      if (_isCurrentBuiltin) {
        _loadBuiltinSong(_currentBuiltinIdx);
      } else {
        loadChart(_origChart);
      }
    }
  }

  /// Re-reads AppState (vocal range / personal range) and refreshes the layout.
  void refresh() {
    _onAppStateChanged();
    _safeSetState();
  }

  // ===========================================================================
  // Personal-Range Key Transposer
  // ===========================================================================

  /// Singer's comfortable range: calibrated personal range, else the voice bucket widened.
  (int, int) getSingerRange() {
    final pr = AppState.instance.getPersonalVocalRange();
    if (pr['calibrated'] == true) {
      return (((pr['low'] as num?) ?? 60).toInt(), ((pr['high'] as num?) ?? 72).toInt());
    }
    final vr = MusicTheory.getVocalRange(AppState.instance.vocalRangeId);
    return ((vr['min_midi'] as int) - 3, (vr['max_midi'] as int) + 3);
  }

  String _computeRangeSig() {
    final pr = AppState.instance.getPersonalVocalRange();
    final r = getSingerRange();
    return '${r.$1}-${r.$2}-${pr['calibrated']}-${pr['comfortable_home']}';
  }

  int _resolvedHomeMidi() {
    final pr = AppState.instance.getPersonalVocalRange();
    if (pr['calibrated'] == true) {
      return (pr['comfortable_home'] as num?)?.toInt() ?? 60;
    }
    return MusicTheory.getVocalRange(AppState.instance.vocalRangeId)['home_midi'] as int;
  }

  void setKeyMode(String mode) {
    final clean = mode == 'orig' ? 'orig' : 'auto';
    if (clean == _keyMode) return;
    _keyMode = clean;
    if (!_coachingMode && _origChart.isNotEmpty) {
      loadChart(_origChart);
    } else {
      _safeSetState();
    }
  }

  void toggleKeyMode() {
    setKeyMode(_keyMode == 'auto' ? 'orig' : 'auto');
    playKeyAnchor();
  }

  int _computeKeyShift(List<Map<String, dynamic>> raw) {
    if (_keyMode == 'orig' || raw.isEmpty) return 0;
    final midis = [for (final ev in raw) ((ev['midi'] as num?) ?? 60).toInt()];
    final r = getSingerRange();
    return VocalCoachAnalyzer.computeOptimalTranspose(midis, r.$1, r.$2, maxShift: 24);
  }

  int _guessSongRoot(List<Map<String, dynamic>> raw) {
    final explicitTonic = _chart['tonic_midi'];
    if (explicitTonic is num && explicitTonic.toInt() > 0) {
      return explicitTonic.toInt();
    }
    if (_isCurrentBuiltin && raw.isNotEmpty) {
      final pr = AppState.instance.getPersonalVocalRange();
      final tonicSemi = (_chart['tonic_semi'] as num?)?.toInt() ?? 0;
      if (pr['calibrated'] == true) {
        return ((pr['comfortable_home'] as num?)?.toInt() ?? 60) + tonicSemi;
      }
      final vr = MusicTheory.getVocalRange(
          _lastVocalRangeId.isNotEmpty ? _lastVocalRangeId : AppState.instance.vocalRangeId);
      return (vr['home_midi'] as int) + tonicSemi;
    }
    if (raw.isEmpty) return 60;
    // Imported charts: melodies almost always resolve home on their final note
    return ((raw.last['midi'] as num?) ?? 60).toInt();
  }

  /// 1-tap Do–Mi–Sol–Do anchor in the sung key; the mic ignores itself while it sounds.
  void playKeyAnchor() {
    if (_playing || _previewing) return;
    _keyAnchorPlays++;
    MicPitchEngine.instance.suppressForMs(1150);
    VocalCoachAnalyzer.playTonalAnchor(keyAnchorRoot);
  }

  // ===========================================================================
  // Song selection
  // ===========================================================================
  void _rebuildSongEntries() {
    _songEntries.clear();
    for (var i = 0; i < MusicTheory.karaokeSongs.length; i++) {
      final s = MusicTheory.karaokeSongs[i];
      _songEntries.add({'kind': 'builtin', 'idx': i, 'full_title': (s['title'] ?? 'Song').toString()});
    }
    for (final saved in YouTubeImporter.listSavedSongs()) {
      _songEntries.add({
        'kind': 'saved',
        'chart': saved,
        'full_title': '[YT] ${(saved['title'] ?? 'Imported').toString()}',
      });
    }
    _selectedEntry = _selectedEntry.clamp(0, math.max(0, _songEntries.length - 1));
  }

  void _onSongEntrySelected(int idx) {
    if (idx < 0 || idx >= _songEntries.length) return;
    final entry = _songEntries[idx];
    if (entry['kind'] == 'builtin') {
      _loadBuiltinSong(entry['idx'] as int);
    } else {
      _selectedEntry = idx;
      _isCurrentBuiltin = false;
      loadChart(Map<String, dynamic>.from(entry['chart'] as Map));
    }
  }

  void _loadBuiltinSong(int idx, {bool notify = true}) {
    final clamped = idx.clamp(0, MusicTheory.karaokeSongs.length - 1);
    _currentBuiltinIdx = clamped;
    _isCurrentBuiltin = true;
    _lastVocalRangeId = AppState.instance.vocalRangeId;
    _selectedEntry = clamped;
    final s = MusicTheory.karaokeSongs[clamped];
    final pr = AppState.instance.getPersonalVocalRange();
    final int? homeOverride =
        pr['calibrated'] == true ? (pr['comfortable_home'] as num?)?.toInt() : null;
    loadChart(
      MusicTheory.buildKaraokeChart(
        s,
        vocalRangeId: _lastVocalRangeId,
        homeMidiOverride: homeOverride,
      ),
      notify: notify,
    );
  }

  /// Selects a built-in (by `id`) or saved imported song. Returns false when unknown.
  bool selectSongById(String songId) {
    final clean = songId.trim();
    if (clean.isEmpty) return false;
    for (var i = 0; i < MusicTheory.karaokeSongs.length; i++) {
      if ((MusicTheory.karaokeSongs[i]['id'] ?? '').toString() == clean) {
        _loadBuiltinSong(i);
        return true;
      }
    }
    for (var j = 0; j < _songEntries.length; j++) {
      final entry = _songEntries[j];
      if (entry['kind'] != 'saved') continue;
      final ch = Map<String, dynamic>.from(entry['chart'] as Map);
      if ((ch['id'] ?? '').toString() == clean) {
        _selectedEntry = j;
        _isCurrentBuiltin = false;
        loadChart(ch);
        return true;
      }
    }
    return false;
  }

  void loadChart(Map<String, dynamic> chart, {bool isCoachDrill = false, bool notify = true}) {
    stopKaraoke();
    _chart = chart;
    final raw = [
      for (final e in (chart['events'] as List? ?? const []))
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    if (isCoachDrill) {
      // Drill events are already in the sung key — never transpose twice
      _events = raw;
    } else {
      _origChart = chart;
      _lastRangeSig = _computeRangeSig();
      _songRootMidi = _guessSongRoot(raw);
      _transposeSemi = _computeKeyShift(raw);
      _events = KaraokeScreen.transposeEvents(raw, _transposeSemi);
    }
    _coachingMode = isCoachDrill;
    _audioTime = 0.0;
    _playTime = 0.0;
    _lastTriggeredIdx = -1;
    _resetStats();
    _phrases = KaraokeScreen.computePhrases(_events);
    _phraseLoop = false;
    _phraseIdx = 0;
    _phraseLoopsDone = 0;
    _coachVisible = false;
    _configuredWindowSec = _windowSecForWidth(_width);
    _lane.configureKaraoke(_events, windowSec: _configuredWindowSec);
    _lane.tonicMidi = keyAnchorRoot;
    _lane.clearCoachHint();
    _meter.tonicMidi = keyAnchorRoot;
    if (_events.isNotEmpty) _setMeterTarget(_evMidi(_events.first));
    if (notify) _safeSetState();
  }

  void _resetStats() {
    _eventStats
      ..clear()
      ..addAll([
        for (var i = 0; i < _events.length; i++) {'hits': 0, 'samples': 0, 'sum_cents': 0.0},
      ]);
  }

  static int _evMidi(Map<String, dynamic> ev) => ((ev['midi'] as num?) ?? 60).toInt();
  static double _evStart(Map<String, dynamic> ev) => ((ev['start'] as num?) ?? 0).toDouble();
  static double _evDur(Map<String, dynamic> ev) => ((ev['duration'] as num?) ?? 0.5).toDouble();
  static String _evLyric(Map<String, dynamic> ev) => (ev['lyric'] ?? '').toString();

  void _setMeterTarget(int midi) {
    if (midi == _lastMeterTarget) return;
    _lastMeterTarget = midi;
    _meter.setTargetMidi(midi, instrumentId: MusicTheory.instrumentVoice);
  }

  // ===========================================================================
  // Transport & Full-Track Audio Pre-Caching
  // ===========================================================================
  void _stopMicAndAudio() {
    final stopMic = _micStartedByUs;
    _micStartedByUs = false;
    AudioEngine.instance.stopTrack();
    teardownLiveAudio(stopMic: stopMic, stopAudio: true);
  }

  /// Stops singing or preview (safe to call anytime, idempotent).
  void stopKaraoke() {
    _prepToken++;
    final was = _playing || _previewing || _preparingAudio;
    final wasSounding = _playing || _previewing || _micStartedByUs || AudioEngine.instance.isTrackPlaying;
    _playing = false;
    _previewing = false;
    _preparingAudio = false;
    _prepProgress = null;
    _prepDetail = null;
    _activeTrackSpec = null;
    _usesTrackAudio = false;
    if (_ticker.isActive) _ticker.stop();
    if (wasSounding) _stopMicAndAudio();
    _lane.feedPitch({'detected': false, 'active': false}, 0.0);
    _lane.tick(1.0);
    _lane.clearTrail();
    _lane.clearCoachHint();
    _meter.feedPitch({'detected': false, 'active': false});
    if (was) _safeSetState();
  }

  void _onPrepProgress(int token, double progress, String stage) {
    if (!mounted || _disposed || token != _prepToken) return;
    final prev = _prepProgress;
    if (prev != null && (progress - prev).abs() < 0.01 && stage == _prepDetail) return;
    _safeSetState(() {
      _prepProgress = progress;
      _prepDetail = stage;
    });
  }

  (double, double, int, int) _activeSliceBounds() {
    if (isPhraseLoopActive) {
      final ph = _phrases[_phraseIdx];
      return (
        _phraseLoopStart(ph),
        (ph['end'] as double) + KaraokeScreen.phraseLoopTailSec,
        ph['first'] as int,
        ph['last'] as int,
      );
    }
    final total = ((_chart['total_duration'] as num?) ?? 10.0).toDouble();
    return (0.0, total, 0, math.max(0, _events.length - 1));
  }

  AudioTrackSpec _buildPreviewTrackSpec() {
    final (startSongT, endSongT, firstIdx, lastIdx) = _activeSliceBounds();
    final out = <AudioTrackEvent>[];
    final spd = math.max(0.25, _speed);
    for (var i = firstIdx; i <= lastIdx && i < _events.length; i++) {
      final ev = _events[i];
      final evStartReal = math.max(0.0, (_evStart(ev) - startSongT) / spd);
      final evDurReal = math.min(1.6, _evDur(ev) / spd);
      out.add(AudioTrackEvent(
        startSec: evStartReal,
        durationSec: evDurReal,
        midi: _evMidi(ev),
        timbre: 'voice',
        volume: 0.78,
        kind: 'note',
      ));
    }
    return AudioTrackSpec(
      events: out,
      durationSec: math.max(0.25, (endSongT - startSongT) / spd),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  AudioTrackSpec _buildSingTrackSpec() {
    final (startSongT, endSongT, firstIdx, lastIdx) = _activeSliceBounds();
    final out = <AudioTrackEvent>[];
    final spd = math.max(0.25, _speed);
    final durationSec = math.max(0.25, (endSongT - startSongT) / spd);

    // 1s Do–Mi–Sol–Do tonal anchor during the lead-in (before note 0)
    final hasAnchor = !isPhraseLoopActive && _events.isNotEmpty && _evStart(_events.first) >= 0.95;
    if (hasAnchor) {
      final anchorNotes = VocalCoachAnalyzer.buildKeyAnchorNotes(keyAnchorRoot);
      for (var i = 0; i < anchorNotes.length; i++) {
        out.add(AudioTrackEvent(
          startSec: i * 0.19,
          durationSec: 0.34,
          midi: anchorNotes[i],
          timbre: 'piano',
          volume: 0.85,
          kind: 'note',
        ));
      }
    }

    if (_guideVoice) {
      for (var i = firstIdx; i <= lastIdx && i < _events.length; i++) {
        final ev = _events[i];
        final evStartReal = math.max(0.0, (_evStart(ev) - startSongT) / spd);
        final evDurReal = math.min(1.6, _evDur(ev) / spd);
        out.add(AudioTrackEvent(
          startSec: evStartReal,
          durationSec: evDurReal,
          midi: _evMidi(ev),
          timbre: 'voice',
          volume: 0.65,
          kind: 'note',
        ));
      }
    } else {
      // Subtle tempo pulse so the singer has a steady beat when Guide Voice is OFF.
      final bpm = math.max(45.0, ((_chart['bpm'] as num?) ?? 96.0).toDouble());
      final beatRealSec = (60.0 / bpm) / spd;
      final pulseStart = hasAnchor ? 0.95 : 0.0;
      var beatIdx = 0;
      for (var t = pulseStart; t < durationSec - 0.05; t += beatRealSec) {
        out.add(AudioTrackEvent(
          startSec: t,
          durationSec: 0.055,
          timbre: 'click',
          volume: beatIdx % 4 == 0 ? 0.24 : 0.14,
          kind: 'click',
          accent: beatIdx % 4 == 0,
        ));
        beatIdx++;
      }
    }

    return AudioTrackSpec(
      events: out,
      durationSec: durationSec,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareTrackAndLaunch({
    required AudioTrackSpec spec,
    bool startMicDuringLoad = false,
    required String label,
    required VoidCallback onReady,
  }) {
    final token = ++_prepToken;
    if (startMicDuringLoad) {
      _micStartedByUs = true;
      MicPitchEngine.instance.clearSuppression();
      unawaited(MicPitchEngine.instance
          .startListening(instrumentId: MusicTheory.instrumentVoice)
          .catchError((_) => false));
    }
    if (AudioEngine.instance.isTrackPrepared(spec)) {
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
    _safeSetState();
    unawaited(AudioEngine.instance
        .prepareTrack(
          spec,
          onProgress: (p, st) => _onPrepProgress(token, p, st),
          isCancelled: () => !mounted || _disposed || token != _prepToken,
        )
        .then((ok) {
      if (!mounted || _disposed || token != _prepToken) return;
      _preparingAudio = false;
      _prepProgress = null;
      _prepDetail = null;
      if (!ok) {
        if (startMicDuringLoad && _micStartedByUs) _stopMicAndAudio();
        _safeSetState();
        return;
      }
      onReady();
    }));
  }

  void togglePreview() {
    if (_previewing || _preparingAudio) {
      stopKaraoke();
    } else {
      startPreview();
    }
  }

  void startPreview() {
    if (_events.isEmpty) return;
    stopKaraoke();
    final spec = _buildPreviewTrackSpec();
    _prepareTrackAndLaunch(
      spec: spec,
      label: 'Caching vocal preview…',
      onReady: () => _startPreviewNow(spec),
    );
  }

  void _startPreviewNow(AudioTrackSpec spec) {
    if (_events.isEmpty) return;
    _previewing = true;
    _activeTrackSpec = spec;
    _usesTrackAudio = true;
    _trackSpeed = math.max(0.25, _speed);
    _lastTriggeredIdx = -1;
    _lane.clearTrail();
    _lane.clearCoachHint();
    _coachVisible = false;
    final (startT, endT, _, _) = _activeSliceBounds();
    _trackOriginSongTime = startT;
    _trackEndSongTime = endT;
    _audioTime = startT;
    _playTime = startT - AudioEngine.instance.outputLatencySec * _trackSpeed;
    _lane.setPlayheadTime(_playTime);
    final firstEv = isPhraseLoopActive ? _events[_phrases[_phraseIdx]['first'] as int] : _events.first;
    _playLyrics.value = ('Previewing melody...', _evLyric(firstEv));
    _lastElapsed = Duration.zero;
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    if (!_ticker.isActive) _ticker.start();
    _safeSetState();
  }

  void togglePlay() {
    if (_playing || _preparingAudio) {
      stopKaraoke();
      return;
    }
    if (_previewing) stopKaraoke();
    if (_events.isEmpty) return;
    final spec = _buildSingTrackSpec();
    _prepareTrackAndLaunch(
      spec: spec,
      startMicDuringLoad: true,
      label: 'Caching karaoke track…',
      onReady: () => _startPlayNow(spec),
    );
  }

  void _startPlayNow(AudioTrackSpec spec) {
    if (_events.isEmpty) return;
    _playing = true;
    _activeTrackSpec = spec;
    _usesTrackAudio = true;
    _trackSpeed = math.max(0.25, _speed);
    final (startT, endT, _, _) = _activeSliceBounds();
    _trackOriginSongTime = startT;
    _trackEndSongTime = endT;
    _audioTime = startT;
    _playTime = startT - AudioEngine.instance.outputLatencySec * _trackSpeed;
    _lastTriggeredIdx = -1;
    _lane.clearTrail();
    _resetStats();
    _phraseLoopsDone = 0;
    _lane.setPlayheadTime(_playTime);
    _coach.reset();
    _lastMicUs = 0;
    _hintTick = 0.0;
    _lane.clearCoachHint();
    _coachVisible = false;
    _playLyrics.value = ('Get ready to sing...', _evLyric(_events.first));
    // Suppress mic self-listening while the baked 1-second Do–Mi–Sol–Do tonal anchor sounds.
    if (!isPhraseLoopActive && _evStart(_events.first) >= 0.95) {
      MicPitchEngine.instance.suppressForMs(1000);
    }
    if (!_micStartedByUs) {
      _micStartedByUs = true;
      unawaited(MicPitchEngine.instance
          .startListening(instrumentId: MusicTheory.instrumentVoice)
          .catchError((_) => false));
    }
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    _lastElapsed = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
    _safeSetState();
  }

  /// Speed cycle 1.0x → 1.15x → 0.75x → 0.85x → 1.0x (Coach drill starts at 0.85x).
  static const List<double> speedCycle = [1.0, 1.15, 0.75, 0.85];

  void toggleSpeed() {
    final i = speedCycle.indexWhere((s) => (s - _speed).abs() < 0.02);
    _speed = speedCycle[(i + 1) % speedCycle.length];
    _safeSetState();
  }

  void toggleGuideVoice() {
    _guideVoice = !_guideVoice;
    _safeSetState();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _lastElapsed = elapsed;
    if (!_playing && !_previewing) return;
    final audio = AudioEngine.instance;
    final activeSpeed = _usesTrackAudio ? _trackSpeed : _speed;
    final hwPos = _usesTrackAudio ? audio.activeTrackPositionSec : null;
    if (hwPos != null) {
      _audioTime = _trackOriginSongTime + hwPos * activeSpeed;
    } else {
      _audioTime += dt * activeSpeed;
    }
    _playTime = _audioTime - audio.outputLatencySec * activeSpeed;

    if (_previewing) {
      _updatePreviewFrame();
      final endTime = isPhraseLoopActive
          ? (_phrases[_phraseIdx]['end'] as double) + KaraokeScreen.phraseLoopTailSec
          : ((_chart['total_duration'] as num?) ?? 10.0).toDouble();
      if (_playTime >= endTime) {
        stopKaraoke();
        final resetT = isPhraseLoopActive ? _phraseLoopStart(_phrases[_phraseIdx]) : 0.0;
        _audioTime = resetT;
        _playTime = resetT;
        _lane.setPlayheadTime(_playTime);
      }
      return;
    }

    // Phrase Looper: past the selected phrase's last note -> rewind to its count-in
    if (isPhraseLoopActive) {
      final ph = _phrases[_phraseIdx];
      if (_playTime >= (ph['end'] as double) + KaraokeScreen.phraseLoopTailSec) {
        _rewindToPhrase(true);
      }
    }
    _updatePlaybackFrame();

    final total = ((_chart['total_duration'] as num?) ?? 10.0).toDouble();
    if (_playTime >= total) _finishKaraokeRun();
  }

  void _updatePreviewFrame() {
    _lane.setPlayheadTime(_playTime);
    if (!_usesTrackAudio) {
      final audioIdx = _activeEventForTime(_audioTime);
      if (audioIdx >= 0 && audioIdx != _lastTriggeredIdx) {
        _lastTriggeredIdx = audioIdx;
        final ev = _events[audioIdx];
        AudioEngine.instance.playNote(_evMidi(ev),
            duration: math.min(1.6, _evDur(ev) / _speed), timbre: 'voice', volume: 0.78);
      }
    }
    final activeIdx = _activeEventForTime(_playTime);
    if (activeIdx >= 0) {
      final ev = _events[activeIdx];
      final midi = _evMidi(ev);
      _setMeterTarget(midi);
      final cur =
          'Preview: ${_evLyric(ev)}   [${MusicTheory.midiToFullName(midi)} · ${MusicTheory.midiToMovableSolfege(midi, keyAnchorRoot)}]';
      final lastAllowed = isPhraseLoopActive ? (_phrases[_phraseIdx]['last'] as int) : _events.length - 1;
      final nxt = activeIdx < lastAllowed
          ? 'Next: ${_evLyric(_events[activeIdx + 1])}'
          : 'Preview finishing...';
      _playLyrics.value = (cur, nxt);
    }
  }

  void _updatePlaybackFrame() {
    _lane.setPlayheadTime(_playTime);
    if (!_usesTrackAudio || !AudioEngine.instance.isTrackPlaying) {
      final audioIdx = _activeEventForTime(_audioTime);
      if (audioIdx >= 0 && audioIdx != _lastTriggeredIdx) {
        _lastTriggeredIdx = audioIdx;
        if (_guideVoice) {
          final ev = _events[audioIdx];
          AudioEngine.instance.playNote(_evMidi(ev),
              duration: math.min(1.6, _evDur(ev) / _speed), timbre: 'voice', volume: 0.65);
        }
      }
    }
    final activeIdx = _activeEventForTime(_playTime);
    if (activeIdx >= 0) {
      final ev = _events[activeIdx];
      final midi = _evMidi(ev);
      _setMeterTarget(midi);
      final cur =
          '${_evLyric(ev)}   [${MusicTheory.midiToFullName(midi)} · ${MusicTheory.midiToMovableSolfege(midi, keyAnchorRoot)}]';
      String nxt;
      if (isPhraseLoopActive && activeIdx == _phrases[_phraseIdx]['last']) {
        nxt = 'Loop back: ${_evLyric(_events[_phrases[_phraseIdx]['first'] as int])}';
      } else if (activeIdx + 1 < _events.length) {
        nxt = 'Next: ${_evLyric(_events[activeIdx + 1])}';
      } else {
        nxt = 'Finish strong!';
      }
      _playLyrics.value = (cur, nxt);
    } else if (isPhraseLoopActive && _playTime < (_phrases[_phraseIdx]['start'] as double)) {
      final lp = _phrases[_phraseIdx];
      var tag = 'Loop ${_phraseIdx + 1}/${_phrases.length}';
      if (_phraseLoopsDone > 0) tag += ' · take ${_phraseLoopsDone + 1}';
      _playLyrics.value = ('$tag — get ready...', _evLyric(_events[lp['first'] as int]));
    } else if (_playTime < 1.0) {
      _playLyrics.value = ('Get ready to sing...', _events.isNotEmpty ? _evLyric(_events.first) : '');
    }
  }

  int _findActiveEventIndex(double t) {
    for (var i = 0; i < _events.length; i++) {
      final s = _evStart(_events[i]);
      if (t >= s && t <= s + _evDur(_events[i])) return i;
    }
    return -1;
  }

  /// Active lyric event, restricted to the looped phrase so the count-in stays ungraded.
  int _activeEventForTime(double t) {
    final idx = _findActiveEventIndex(t);
    if (idx >= 0 && isPhraseLoopActive) {
      final ph = _phrases[_phraseIdx];
      if (idx < (ph['first'] as int) || idx > (ph['last'] as int)) return -1;
    }
    return idx;
  }

  // ===========================================================================
  // Live mic pitch
  // ===========================================================================
  void _onMicPitch(Map<String, dynamic> info, {double? dtOverride}) {
    if (!mounted || _disposed) return;
    if (dtOverride == null && !(_tickerModeNotifier?.value ?? true)) return;
    _meter.feedPitch(info);
    if (!_playing) return;

    final detected = info['detected'] == true;
    final midiF = ((info['midi_float'] as num?) ?? -1.0).toDouble();
    final activeIdx = _activeEventForTime(_playTime);

    // Feed the live Vocal Coach (real-time dt, independent of playback speed)
    var frameDt = 0.05;
    final nowUs = _micClock.elapsedMicroseconds;
    if (dtOverride != null) {
      frameDt = dtOverride;
    } else if (_lastMicUs > 0) {
      frameDt = ((nowUs - _lastMicUs) / 1e6).clamp(0.01, 0.12).toDouble();
    }
    _lastMicUs = nowUs;
    final rms = ((info['rms'] as num?) ?? -1.0).toDouble();
    if (activeIdx >= 0) {
      final target = _evMidi(_events[activeIdx]);
      final cents = detected ? MusicTheory.signedCentsError(midiF, target) : 0.0;
      _coach.feedSample(target, detected ? midiF : -1.0, cents, rms, frameDt, activeIdx);
    } else {
      _coach.feedSample(-1, -1.0, 0.0, 0.0, frameDt);
    }
    _hintTick += frameDt;
    if (_hintTick >= 0.5) {
      _hintTick = 0.0;
      final hint = _coach.getLiveHint();
      final col = hint['color'];
      _lane.setCoachHint((hint['badge'] ?? '').toString(), col is Color ? col : Colors.white);
    }

    if (activeIdx >= 0 && detected && activeIdx < _eventStats.length) {
      final target = _evMidi(_events[activeIdx]);
      final cents = MusicTheory.signedCentsError(midiF, target);
      final onTarget = cents.abs() <= 45.0;
      final st = _eventStats[activeIdx];
      st['samples'] = (st['samples'] as int) + 1;
      st['sum_cents'] = (st['sum_cents'] as double) + cents;
      if (onTarget) st['hits'] = (st['hits'] as int) + 1;
    }
    _lane.feedPitch(info, frameDt);
  }

  /// Quiet Room fallback: jumps to the next un-nailed note and simulates an in-tune take.
  void quietRoomSingNext() {
    if (_events.isEmpty) return;
    if (!_playing) togglePlay();
    var target = -1;
    final idx = _activeEventForTime(_playTime);
    if (idx >= 0 && (_eventStats[idx]['hits'] as int) < 2) {
      target = idx;
    } else {
      final lastAllowed = isPhraseLoopActive ? _phrases[_phraseIdx]['last'] as int : _events.length - 1;
      for (var i = 0; i <= lastAllowed; i++) {
        if (_evStart(_events[i]) > _playTime + 0.001) {
          target = i;
          break;
        }
      }
      if (target < 0) {
        if (isPhraseLoopActive) {
          _rewindToPhrase(true);
          target = _phrases[_phraseIdx]['first'] as int;
        } else {
          _playTime = ((_chart['total_duration'] as num?) ?? 10.0).toDouble();
          _finishKaraokeRun();
          return;
        }
      }
    }
    final ev = _events[target];
    final start = _evStart(ev);
    final end = start + _evDur(ev);
    _playTime = math.max(_playTime, start + 0.02);
    _audioTime = _playTime + AudioEngine.instance.outputLatencySec * _speed;
    if (_usesTrackAudio && _activeTrackSpec != null && !AudioEngine.testMode) {
      final offsetSec = math.max(0.0, (_audioTime - _trackOriginSongTime) / math.max(0.25, _trackSpeed));
      unawaited(AudioEngine.instance.playPreparedTrack(_activeTrackSpec!, startOffsetSec: offsetSec));
    }
    _updatePlaybackFrame();
    final midi = _evMidi(ev);
    for (var k = 0; k < 4; k++) {
      _playTime = math.min(end - 0.01, _playTime + 0.05);
      _audioTime = _playTime + AudioEngine.instance.outputLatencySec * _speed;
      _lane.setPlayheadTime(_playTime);
      _onMicPitch({
        'active': true,
        'detected': true,
        'midi_float': midi.toDouble(),
        'full_name': MusicTheory.midiToFullName(midi),
        'cents': 0.0,
        'rms': 0.12,
        'simulated': true,
      }, dtOverride: 0.05);
    }
    _safeSetState();
  }

  // ===========================================================================
  // Phrase Looper
  // ===========================================================================
  double _phraseLoopStart(Map<String, dynamic> ph) =>
      math.max(0.0, (ph['start'] as double) - KaraokeScreen.phrasePrerollSec);

  String getPhraseLyrics(int idx) {
    if (idx < 0 || idx >= _phrases.length) return '';
    final ph = _phrases[idx];
    final parts = <String>[
      for (var i = ph['first'] as int; i < math.min(_events.length, (ph['last'] as int) + 1); i++)
        _evLyric(_events[i]).trim(),
    ];
    return parts.join(' ').replaceAll('- ', '').trim();
  }

  void setPhraseLoop(bool enabled, [int phraseIdx = 0]) {
    if (_previewing) stopKaraoke();
    final on = enabled && _phrases.isNotEmpty;
    final int newIdx = phraseIdx.clamp(0, math.max(0, _phrases.length - 1)).toInt();
    if (on != _phraseLoop || newIdx != _phraseIdx) _phraseLoopsDone = 0;
    _phraseLoop = on;
    _phraseIdx = newIdx;
    if (_phraseLoop) {
      final ph = _phrases[_phraseIdx];
      final t0 = _phraseLoopStart(ph);
      if (!_playing) {
        // Preview the looped phrase right at the NOW playhead
        _audioTime = t0;
        _playTime = t0;
        _lane.setPlayheadTime(_playTime);
        _setMeterTarget(_evMidi(_events[ph['first'] as int]));
      } else if (_playTime < t0 ||
          _playTime > (ph['end'] as double) + KaraokeScreen.phraseLoopTailSec) {
        _rewindToPhrase(false);
      }
    } else if (!_playing) {
      _audioTime = 0.0;
      _playTime = 0.0;
      _lane.setPlayheadTime(0.0);
    }
    _safeSetState();
  }

  void stepPhrase(int dir) {
    if (_phrases.isEmpty) return;
    final n = _phrases.length;
    setPhraseLoop(true, ((_phraseIdx + dir) % n + n) % n);
    if (_guideVoice && !_playing) {
      final fe = _events[_phrases[_phraseIdx]['first'] as int];
      AudioEngine.instance.playNote(_evMidi(fe), duration: 0.5, timbre: 'voice', volume: 0.55);
    }
  }

  void togglePhraseLoop() {
    if (_phraseLoop) {
      setPhraseLoop(false, _phraseIdx);
    } else {
      // Mid-song: loop the phrase being sung right now; idle: keep the last chosen phrase
      setPhraseLoop(true, _playing ? _phraseIndexAt(_playTime) : _phraseIdx);
    }
  }

  int _phraseIndexAt(double t) {
    var idx = 0;
    for (var i = 0; i < _phrases.length; i++) {
      if ((_phrases[i]['start'] as double) <= t + 0.1) idx = i;
    }
    return idx;
  }

  /// Rewinds to the selected phrase's count-in, clearing ONLY that phrase's hit flags & trail.
  void _rewindToPhrase(bool countLoop) {
    if (_phrases.isEmpty) return;
    final ph = _phrases[_phraseIdx.clamp(0, _phrases.length - 1)];
    final t0 = _phraseLoopStart(ph);
    final activeSpeed = _usesTrackAudio ? _trackSpeed : _speed;
    _audioTime = t0;
    _playTime = t0 - AudioEngine.instance.outputLatencySec * activeSpeed;
    _lastTriggeredIdx = -1;
    for (var i = ph['first'] as int; i <= (ph['last'] as int); i++) {
      if (i < _eventStats.length) _eventStats[i] = {'hits': 0, 'samples': 0, 'sum_cents': 0.0};
    }
    _lane.setPlayheadTime(_playTime); // trims trail points after playhead
    if (countLoop) _phraseLoopsDone++;
    if (_playing && _usesTrackAudio && _activeTrackSpec != null && !AudioEngine.testMode) {
      final phEnd = (ph['end'] as double) + KaraokeScreen.phraseLoopTailSec;
      if (t0 < _trackOriginSongTime - 0.01 || phEnd > _trackEndSongTime + 0.01) {
        AudioEngine.instance.stopTrack();
        _usesTrackAudio = false;
      } else {
        final offsetSec = math.max(0.0, (t0 - _trackOriginSongTime) / math.max(0.25, _trackSpeed));
        unawaited(AudioEngine.instance.playPreparedTrack(_activeTrackSpec!, startOffsetSec: offsetSec));
      }
    }
  }

  static String _fmtClock(double t) {
    final int secs = math.max(0, t.round());
    return '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
  }

  String getPhraseLoopLabel({bool smallMob = false}) {
    if (!isPhraseLoopActive) return smallMob ? 'Loop OFF' : 'Loop Phrase: OFF';
    final ph = _phrases[_phraseIdx];
    final span =
        '${_fmtClock((ph['start'] as double).floorToDouble())}–${_fmtClock((ph['end'] as double).ceilToDouble())}';
    final pos = '${_phraseIdx + 1}/${_phrases.length}';
    if (smallMob) return 'Loop $pos · $span';
    if (_width >= 1100.0) return 'Loop: Phrase $pos ($span)';
    return 'Loop $pos ($span)';
  }

  // ===========================================================================
  // Post-song coaching
  // ===========================================================================
  void _finishKaraokeRun() {
    stopKaraoke();
    _coachTroubleList.clear();
    _coach.flush();

    final total = _events.length;
    var nailed = 0;
    final tricky = <String>[];
    final perPitch = <int, List<int>>{}; // midi -> [samples, hits]
    var anyMic = false;
    for (var i = 0; i < _events.length; i++) {
      final ev = _events[i];
      final st = _eventStats[i];
      final samples = st['samples'] as int;
      final hits = st['hits'] as int;
      final ratio = hits / math.max(1, samples);
      final m = _evMidi(ev);
      if (samples > 0) anyMic = true;
      final pp = perPitch.putIfAbsent(m, () => [0, 0]);
      pp[0] += samples;
      pp[1] += hits;
      if (samples >= 2 && ratio >= 0.45) {
        nailed++;
      } else {
        final avgC = samples == 0 ? 0.0 : (st['sum_cents'] as double) / samples;
        final c = avgC.round();
        final reason = samples < 2
            ? 'missed'
            : (avgC > 0 ? 'sharp (+${c}c)' : 'flat (${c >= 0 ? '+' : ''}${c}c)');
        _coachTroubleList.add(ev);
        if (tricky.length < 4) {
          tricky.add("'${_evLyric(ev)}' (${MusicTheory.midiToFullName(m)}: $reason)");
        }
      }
    }
    final acc = nailed / math.max(1, total);
    AppState.instance.recordSessionComplete(
      sessionId: 'karaoke_${(_chart['id'] ?? 'song')}',
      isDailyPitch: false,
      accuracy: math.max(0.5, acc),
      xpEarned: 40,
      gemsEarned: 15,
      instrumentUsed: MusicTheory.instrumentVoice,
    );
    // Spaced-repetition memory: only when the mic actually heard the singer
    if (anyMic && !_coachingMode) _recordPitchSkillAttempts(perPitch);
    _lastVocalSummary = _coach.summarize();
    _applyVocalCoachSummary(_lastVocalSummary);

    if (_coachTroubleList.isEmpty) {
      AudioEngine.instance.playSfx('fanfare');
      widget.onCelebrationRequested?.call();
      _coachSummary = 'SUPERSTAR! You sang $nailed/$total notes right in tune! (+40 XP)';
      _drillVisible = false;
    } else {
      AudioEngine.instance.playSfx('correct');
      _coachSummary =
          'Score: $nailed/$total notes in tune (+40 XP)! Coach spotted tricky notes: ${tricky.join(', ')}';
      _drillVisible = true;
    }
    _coachVisible = true;
    _safeSetState();
  }

  void _recordPitchSkillAttempts(Map<int, List<int>> perPitch) {
    final songId = (_chart['id'] ?? 'song').toString();
    perPitch.forEach((m, pp) {
      final samples = pp[0];
      final hits = pp[1];
      final correct = samples >= 2 && hits / math.max(1, samples) >= 0.45;
      AppState.instance.recordSkillAttempt(
        'vocal_$m',
        'vocal',
        MusicTheory.midiToFullName(m),
        correct,
        meta: {'midi': m, 'source': 'karaoke', 'song_id': songId},
        instrumentId: MusicTheory.instrumentVoice,
      );
    });
  }

  void _applyVocalCoachSummary(Map<String, dynamic> summary) {
    final issue = (summary['issue'] ?? 'steady').toString();
    final valid = summary['valid'] == true;
    var col = UITheme.green;
    if (!valid) {
      col = UITheme.textMuted;
    } else if (issue == 'flat_drift' || issue == 'onset_scoop') {
      col = UITheme.blue;
    } else if (issue == 'sharp_drift' || issue == 'overshoot') {
      col = UITheme.orange;
    } else if (issue == 'wide_pitch') {
      col = UITheme.rose;
    }
    _vocalBadgeColor = col;
    _vocalBadge = (summary['badge'] ?? '').toString();
    var tip = (summary['tip'] ?? '').toString();
    if (valid) {
      final steady = (((summary['steady_ratio'] as num?) ?? 0) * 100).round();
      final avg = ((summary['avg_abs_cents'] as num?) ?? 0).round();
      tip += '  ($steady% steady · avg ${avg}c)';
    }
    _vocalTip = tip;
  }

  /// Repeats each tricky note twice slowly with a louder guide tone.
  void startTroubleNoteCoach() {
    if (_coachTroubleList.isEmpty) return;
    final drill = <Map<String, dynamic>>[];
    var t = 0.8;
    for (var i = 0; i < math.min(5, _coachTroubleList.length); i++) {
      final ev = _coachTroubleList[i];
      for (var rep = 0; rep < 2; rep++) {
        drill.add({'start': t, 'duration': 1.6, 'midi': _evMidi(ev), 'lyric': '${_evLyric(ev)} (hold!)'});
        t += 2.0;
      }
    }
    _speed = 0.85;
    _guideVoice = true;
    loadChart({
      'id': 'coach_drill',
      'title': 'Vocal Coach: Tricky Notes Practice',
      'artist': 'Slowed down with louder guide tone — aim for green!',
      'bpm': 72.0,
      'total_duration': t + 0.6,
      'events': drill,
    }, isCoachDrill: true);
    togglePlay();
  }

  // ===========================================================================
  // Importers
  // ===========================================================================
  void _selectLastEntryAndLoad(Map<String, dynamic> chart) {
    _rebuildSongEntries();
    _selectedEntry = math.max(0, _songEntries.length - 1);
    for (var j = 0; j < _songEntries.length; j++) {
      final e = _songEntries[j];
      if (e['kind'] == 'saved' && ((e['chart'] as Map)['id'] ?? '') == chart['id']) {
        _selectedEntry = j;
      }
    }
    _isCurrentBuiltin = false;
    loadChart(chart);
    _closeImportDialog();
  }

  void _refreshImportDialog() {
    final s = _dialogSetState;
    if (s != null && _importOpen) s(() {});
  }

  void _closeImportDialog() {
    final ctx = _dialogCtx;
    if (_importOpen && ctx != null && ctx.mounted) Navigator.of(ctx).pop();
  }

  /// Opens the "+ YouTube / Lyrics" import modal (scrollable; closes on a successful import).
  Future<void> openImportDialog() async {
    if (_importOpen || !mounted) return;
    _importOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dctx) {
        _dialogCtx = dctx;
        final screenW = MediaQuery.sizeOf(dctx).width;
        final inset = screenW < KaraokeScreen.smallMobileBreakpoint ? 12.0 : 24.0;
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: EdgeInsets.symmetric(horizontal: inset, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: StatefulBuilder(builder: (sctx, setD) {
              _dialogSetState = setD;
              return LayoutBuilder(builder: (lctx, c) {
                final w = c.maxWidth;
                return SingleChildScrollView(
                  child: _buildImportPanel(w, w < KaraokeScreen.smallMobileBreakpoint - 40),
                );
              });
            }),
          ),
        );
      },
    );
    _importOpen = false;
    _dialogSetState = null;
    _dialogCtx = null;
  }

  void _applyImportResult(Map<String, dynamic> res) {
    _importStatus = (res['message'] ?? '').toString();
    if (res['ok'] == true && res['chart'] is Map) {
      _selectLastEntryAndLoad(Map<String, dynamic>.from(res['chart'] as Map));
    } else {
      setState(() {});
      _refreshImportDialog();
    }
  }

  Future<void> _onImportYoutube() async {
    if (_importBusy) return;
    final url = _ytUrlCtrl.text.trim();
    setState(() {
      _importBusy = true;
      _importStatus = 'Importing from YouTube...';
    });
    _refreshImportDialog();
    final homeMidi = _resolvedHomeMidi();
    Map<String, dynamic> res;
    try {
      res = await YouTubeImporter.importFromYoutube(url,
          extractAudioPitch: _extractPitch, homeMidi: homeMidi);
    } catch (e) {
      res = {'ok': false, 'message': 'Import failed: $e'};
    }
    if (!mounted || _disposed) return;
    _importBusy = false;
    _applyImportResult(res);
  }

  void _onCreateFromPaste() {
    _applyImportResult(YouTubeImporter.createChartFromPastedText(
        _pasteTitleCtrl.text, _pasteTextCtrl.text, _resolvedHomeMidi()));
  }

  // ===========================================================================
  // UI
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.hasBoundedWidth ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
      _width = w;
      final smallMob = w < KaraokeScreen.smallMobileBreakpoint;
      if (!_playing && !_previewing && (_windowSecForWidth(w) - _configuredWindowSec).abs() > 0.01) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _disposed || _playing || _previewing) return;
          _syncLaneWindowForWidth(_width);
          setState(() {});
        });
      }
      final gap = smallMob ? 6.0 : 12.0;
      return SingleChildScrollView(
        key: const Key('karaoke_scroll'),
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(w, smallMob),
            SizedBox(height: gap),
            _buildStageCard(w, smallMob),
            if (_coachVisible) ...[SizedBox(height: gap), _buildCoachCard(w, smallMob)],
          ],
        ),
      );
    });
  }

  // ---- Header -----------------------------------------------------------------
  Widget _buildHeader(double w, bool smallMob) {
    final compactHdr = w < 640.0;
    final left = Row(
      children: [
        MascotWidget(companionId: 'bramble', mood: (_playing || _previewing) ? 'singing' : 'idle', size: 60),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Singing Karaoke & Vocal Coach',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.displayStyle(size: 22)),
              const SizedBox(height: 4),
              Text(
                'Sing along with live pitch tracking, a precision pitch meter, and trouble-note coaching!',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
    final importBtn = StorybookSoftButton(
      key: const Key('karaoke_import_toggle'),
      label: smallMob ? '+ Lyrics' : '+ YouTube / Lyrics',
      onPressed: () => unawaited(openImportDialog()),
      tintBg: const Color(0xFFFBECE9),
      textColor: UITheme.redShadow,
      fontSize: smallMob ? 15 : 14,
      height: smallMob ? 48 : 44,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
    final dropdown = _buildSongDropdown(smallMob);
    if (compactHdr) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!smallMob) ...[left, const SizedBox(height: 8)],
          Row(children: [Expanded(child: dropdown), const SizedBox(width: 8), importBtn]),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        SizedBox(width: w >= 1100 ? 240 : 210, child: dropdown),
        const SizedBox(width: 8),
        importBtn,
      ],
    );
  }

  Widget _buildSongDropdown(bool smallMob) {
    final style = smallMob
        ? UITheme.displayStyle(size: 15, color: UITheme.textDark)
        : UITheme.bodyStyle(size: 14, color: UITheme.textDark, weight: FontWeight.w600);
    final value = _songEntries.isEmpty ? null : _selectedEntry.clamp(0, _songEntries.length - 1);
    return Container(
      height: smallMob ? 48 : 44,
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 10 : 12),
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
        child: DropdownButton<int>(
          key: const Key('karaoke_song_dropdown'),
          value: value,
          isExpanded: true,
          dropdownColor: UITheme.bgSurface,
          borderRadius: BorderRadius.circular(14),
          style: style,
          icon: const Icon(Icons.arrow_drop_down_rounded, color: UITheme.textMuted),
          items: [
            for (var i = 0; i < _songEntries.length; i++)
              DropdownMenuItem<int>(
                value: i,
                child: Text(_songEntries[i]['full_title'] as String,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
              ),
          ],
          onChanged: (v) {
            if (v != null) _onSongEntrySelected(v);
          },
        ),
      ),
    );
  }

  // ---- Import panel -------------------------------------------------------------
  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: UITheme.bgSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        hintStyle: UITheme.bodyStyle(size: 14, color: UITheme.textMuted),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: UITheme.borderSoft),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: UITheme.borderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: UITheme.red, width: 1.4),
        ),
      );

  Widget _buildImportPanel(double w, bool smallMob) {
    final hideYt = w < 520.0;
    final narrowRows = w < 600.0;
    final ytBtn = StorybookButton(
      key: const Key('karaoke_import_youtube_btn'),
      label: _importBusy ? 'Importing...' : 'Import YouTube',
      onPressed: _importBusy ? null : () => unawaited(_onImportYoutube()),
      fillColor: UITheme.red,
      shadowColor: UITheme.redShadow,
      fontSize: 14,
      height: 44,
    );
    final ytField = TextField(
      key: const Key('karaoke_yt_url'),
      controller: _ytUrlCtrl,
      style: UITheme.bodyStyle(size: 14),
      decoration: _inputDeco('Paste YouTube URL (https://www.youtube.com/watch?v=...)...'),
    );
    final pasteBtn = StorybookButton(
      key: const Key('karaoke_create_from_paste'),
      label: 'Create Karaoke Track',
      onPressed: _onCreateFromPaste,
      fillColor: UITheme.purple,
      shadowColor: UITheme.purpleShadow,
      fontSize: smallMob ? 15 : 14,
      height: smallMob ? 48 : 44,
      expand: narrowRows,
    );
    final status = Text(_importStatus,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted));
    return StorybookCard(
      key: const Key('karaoke_import_panel'),
      color: const Color(0xFFFBF4F1),
      borderColor: Color.lerp(UITheme.red, UITheme.borderHairline, 0.45)!,
      radius: 18,
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 12 : 16, vertical: smallMob ? 10 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(hideYt ? 'Paste Lyrics' : 'Import from YouTube URL or Paste Lyrics',
                    style: UITheme.displayStyle(size: smallMob ? 18 : 16)),
              ),
              IconButton(
                key: const Key('karaoke_import_close'),
                tooltip: 'Close',
                onPressed: _closeImportDialog,
                icon: const Icon(Icons.close_rounded, color: UITheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!hideYt) ...[
            if (narrowRows)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ytField,
                const SizedBox(height: 8),
                ytBtn,
              ])
            else
              Row(children: [Expanded(child: ytField), const SizedBox(width: 8), ytBtn]),
            const SizedBox(height: 4),
            Row(
              children: [
                Checkbox(
                  value: _extractPitch,
                  activeColor: UITheme.red,
                  onChanged: (v) {
                    setState(() => _extractPitch = v ?? true);
                    _refreshImportDialog();
                  },
                ),
                Expanded(
                  child: Text(
                    'Extract melody pitch from audio (uses ffmpeg + built-in YIN pitch detector)',
                    style: UITheme.bodyStyle(size: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Text('Or Paste Lyrics Offline (Plain text, LRC [00:12.50], or WebVTT):',
              style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
          const SizedBox(height: 8),
          TextField(
            key: const Key('karaoke_paste_title'),
            controller: _pasteTitleCtrl,
            style: UITheme.bodyStyle(size: 14),
            decoration: _inputDeco('Song Title...'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('karaoke_paste_text'),
            controller: _pasteTextCtrl,
            minLines: 3,
            maxLines: 6,
            style: UITheme.bodyStyle(size: 14),
            decoration: _inputDeco('[00:01.00] Paste timestamped LRC/VTT lyrics or plain song lines here...'),
          ),
          const SizedBox(height: 10),
          if (narrowRows)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              pasteBtn,
              if (_importStatus.isNotEmpty) ...[const SizedBox(height: 8), status],
            ])
          else
            Row(children: [pasteBtn, const SizedBox(width: 10), Expanded(child: status)]),
        ],
      ),
    );
  }

  // ---- Stage card ---------------------------------------------------------------
  (String, String) _idleLyrics(bool smallMob) {
    if (_chart.isEmpty) return ('Press SING KARAOKE to start!', '');
    final title = (_chart['title'] ?? 'Song').toString();
    String cur;
    String nxt;
    if (smallMob) {
      cur = title;
      nxt = _coachingMode ? 'Vocal Coach Drill — slow & steady!' : 'Tap ▶ SING KARAOKE to start!';
    } else {
      cur = '$title — Press SING KARAOKE!';
      nxt = _coachingMode ? 'Vocal Coach Drill (slow & steady!)' : (_chart['artist'] ?? '').toString();
    }
    if (isPhraseLoopActive) {
      nxt = 'Looping ${_phraseIdx + 1}/${_phrases.length}: “${getPhraseLyrics(_phraseIdx)}”';
    }
    return (cur, nxt);
  }

  Widget _lyricTexts((String, String) l, bool smallMob) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.$1,
          key: const Key('karaoke_lyric_current'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: UITheme.displayStyle(size: smallMob ? 19 : 20, color: const Color(0xFFF3CB76)),
        ),
        if (l.$2.isNotEmpty) ...[
          SizedBox(height: smallMob ? 6 : 14),
          Text(
            l.$2,
            key: const Key('karaoke_lyric_next'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: UITheme.bodyStyle(size: 13, color: const Color(0xFFC9C2E6)),
          ),
        ],
      ],
    );
  }

  Widget _buildStageCard(double w, bool smallMob) {
    final laneH = smallMob ? 220.0 : 200.0;
    Map<String, dynamic>? loopPh;
    if (isPhraseLoopActive) loopPh = _phrases[_phraseIdx];
    return StorybookCard(
      key: const Key('karaoke_stage_card'),
      radius: smallMob ? 18 : 20,
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 10 : 18, vertical: smallMob ? 8 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('karaoke_lyric_banner'),
            padding: EdgeInsets.symmetric(horizontal: smallMob ? 12 : 16, vertical: smallMob ? 10 : 14),
            decoration: BoxDecoration(
              color: const Color(0xFF2D263C),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: UITheme.purple, width: 1),
            ),
            child: (_playing || _previewing)
                ? ValueListenableBuilder<(String, String)>(
                    valueListenable: _playLyrics,
                    builder: (context, l, _) => _lyricTexts(l, smallMob),
                  )
                : _lyricTexts(_idleLyrics(smallMob), smallMob),
          ),
          if (_preparingAudio) ...[
            SizedBox(height: smallMob ? 6 : 8),
            Center(
              child: audioLoadingBanner(
                label: _prepLabel,
                progress: _prepProgress,
                detail: _prepDetail,
                onCancel: stopKaraoke,
                compact: smallMob,
              ),
            ),
          ],
          SizedBox(height: smallMob ? 6 : 10),
          SizedBox(
            height: laneH,
            child: Stack(
              children: [
                Positioned.fill(
                  child: VocalPitchLaneWidget(
                    key: const Key('karaoke_pitch_lane'),
                    controller: _lane,
                    height: laneH,
                  ),
                ),
                if (loopPh != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _LoopBandPainter(
                          _lane,
                          loopPh['start'] as double,
                          loopPh['end'] as double,
                          _configuredWindowSec,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: smallMob ? 6 : 10),
          PitchMeterWidget(
            key: const Key('karaoke_pitch_meter'),
            controller: _meter,
            thinMode: smallMob,
          ),
          SizedBox(height: smallMob ? 8 : 12),
          _buildControls(w, smallMob),
        ],
      ),
    );
  }

  // ---- Transport controls ---------------------------------------------------------
  String _speedLabel(bool smallMob) {
    if ((_speed - 1.0).abs() < 0.02) return smallMob ? 'Speed 1x' : 'Speed: 1.0x';
    final v = _speed.toStringAsFixed(2);
    if (smallMob) return 'Speed ${v.startsWith('0') ? v.substring(1) : v}x';
    final tag = _speed > 1.0 ? 'Fast' : ((_speed - 0.85).abs() < 0.02 ? 'Coach' : 'Slow');
    return 'Speed: ${v}x ($tag)';
  }

  String _keyLabel(bool smallMob) {
    if (_keyMode != 'auto') return smallMob ? 'Key Orig' : 'Key: Orig';
    if (_transposeSemi == 0) return smallMob ? 'Key Auto' : 'Key: Auto';
    final s = _transposeSemi > 0 ? '+$_transposeSemi' : '$_transposeSemi';
    return smallMob ? 'Key $s' : 'Key: Auto $s';
  }

  Widget _buildControls(double w, bool smallMob) {
    final fs = smallMob ? 15.0 : 14.0;
    final pillPad = EdgeInsets.symmetric(horizontal: smallMob ? 8 : 14, vertical: 8);
    Widget softPill(String keyName, String label, VoidCallback onTap, Color tint, Color fg, {String? tip}) {
      final btn = StorybookSoftButton(
        key: Key(keyName),
        label: label,
        onPressed: onTap,
        tintBg: tint,
        textColor: fg,
        fontSize: fs,
        height: smallMob ? 46 : 48,
        padding: pillPad,
        expand: smallMob,
      );
      return tip != null ? Tooltip(message: tip, child: btn) : btn;
    }

    final playBtn = StorybookButton(
      key: const Key('karaoke_play_btn'),
      label: _playing
          ? (smallMob ? '■ STOP SINGING' : 'STOP')
          : (smallMob ? '▶ SING KARAOKE' : 'SING KARAOKE!'),
      onPressed: togglePlay,
      fillColor: _playing ? UITheme.red : UITheme.green,
      shadowColor: _playing ? UITheme.redShadow : UITheme.greenShadow,
      fontSize: smallMob ? (_playing ? 14 : 16) : 16,
      height: smallMob ? 54 : 48,
      expand: smallMob,
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 6 : 16, vertical: 8),
    );
    final previewBtn = (_previewing || _preparingAudio)
        ? StorybookButton(
            key: const Key('karaoke_preview_btn'),
            label: _preparingAudio ? 'Loading…' : 'Stop Preview',
            onPressed: togglePreview,
            fillColor: UITheme.orange,
            shadowColor: UITheme.orangeShadow,
            fontSize: smallMob ? 14 : 14,
            height: smallMob ? 54 : 48,
            expand: smallMob,
            padding: EdgeInsets.symmetric(horizontal: smallMob ? 6 : 14, vertical: 8),
          )
        : StorybookSoftButton(
            key: const Key('karaoke_preview_btn'),
            label: 'Hear Piece',
            onPressed: togglePreview,
            tintBg: UITheme.goldTint,
            textColor: UITheme.orangeShadow,
            fontSize: smallMob ? 14 : 14,
            height: smallMob ? 54 : 48,
            expand: smallMob,
            padding: EdgeInsets.symmetric(horizontal: smallMob ? 6 : 14, vertical: 8),
          );
    final speedBtn = softPill('karaoke_speed_btn', _speedLabel(smallMob), toggleSpeed, UITheme.skyTint, UITheme.blueShadow);
    final guideBtn = softPill(
      'karaoke_guide_btn',
      smallMob ? (_guideVoice ? 'Guide ON' : 'Guide OFF') : (_guideVoice ? 'Guide Voice: ON' : 'Guide Voice: OFF'),
      toggleGuideVoice,
      _guideVoice ? UITheme.purpleTint : UITheme.bgSubtle,
      _guideVoice ? UITheme.purpleShadow : UITheme.textMuted,
    );
    final keyBtn = softPill(
      'karaoke_key_btn',
      _keyLabel(smallMob),
      toggleKeyMode,
      _keyMode == 'auto' ? UITheme.roseTint : UITheme.bgSubtle,
      _keyMode == 'auto' ? UITheme.roseShadow : UITheme.textMuted,
      tip: 'Auto-fit the song into your personal vocal range (tap for original key)',
    );
    final anchorBtn = softPill(
      'karaoke_anchor_btn',
      w >= 1100.0 ? 'Key Anchor (Do–Mi–Sol–Do)' : 'Key Anchor',
      playKeyAnchor,
      UITheme.goldTint,
      UITheme.yellowShadow,
      tip: "Hear Do–Mi–Sol–Do in the song's home key before you sing",
    );
    final loopOn = isPhraseLoopActive;
    final loopBtn = softPill(
      'karaoke_loop_btn',
      getPhraseLoopLabel(smallMob: smallMob),
      togglePhraseLoop,
      loopOn ? UITheme.goldTint : UITheme.bgSubtle,
      loopOn ? UITheme.yellowShadow : UITheme.textMuted,
      tip: 'Repeat one lyric phrase over and over until you nail it',
    );
    Widget stepBtn(String label, int dir, String key, String tip) => Tooltip(
          message: tip,
          child: SizedBox(
            width: smallMob ? null : 46,
            child: StorybookSoftButton(
              key: Key(key),
              label: label,
              onPressed: () => stepPhrase(dir),
              tintBg: UITheme.goldTint,
              textColor: UITheme.yellowShadow,
              fontSize: fs,
              height: smallMob ? 46 : 48,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              expand: true,
            ),
          ),
        );
    final prevBtn = stepBtn('◀', -1, 'karaoke_loop_prev', 'Previous phrase');
    final nextBtn = stepBtn('▶', 1, 'karaoke_loop_next', 'Next phrase');
    final quietBtn = smallMob
        ? StorybookSoftButton(
            key: const Key('karaoke_quiet_room_btn'),
            label: 'Quiet Room: Sing Next',
            onPressed: quietRoomSingNext,
            tintBg: UITheme.sageTint,
            textColor: UITheme.greenShadow,
            fontSize: 13.5,
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            expand: true,
          )
        : softPill(
            'karaoke_quiet_room_btn', 'Quiet Room: Sing Next', quietRoomSingNext, UITheme.sageTint, UITheme.greenShadow);
    final hasPhrases = _phrases.isNotEmpty;

    if (smallMob) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(flex: _playing ? 4 : 3, child: playBtn),
            const SizedBox(width: 8),
            Expanded(flex: _playing ? 5 : 2, child: _playing ? quietBtn : previewBtn),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: speedBtn),
            const SizedBox(width: 8),
            Expanded(child: guideBtn),
            const SizedBox(width: 8),
            Expanded(child: keyBtn),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: anchorBtn),
            if (hasPhrases) ...[const SizedBox(width: 8), Expanded(child: loopBtn)],
          ]),
          if (hasPhrases && loopOn) ...[
            const SizedBox(height: 7),
            Row(children: [
              Expanded(child: prevBtn),
              const SizedBox(width: 8),
              Expanded(child: nextBtn),
            ]),
          ],
        ],
      );
    }

    final Widget? loopCluster = hasPhrases
        ? Row(
            key: const Key('karaoke_loop_cluster'),
            mainAxisSize: MainAxisSize.min,
            children: [
              loopBtn,
              if (loopOn) ...[
                const SizedBox(width: 8),
                prevBtn,
                const SizedBox(width: 8),
                nextBtn,
              ],
            ],
          )
        : null;
    if (w < 780.0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(constraints: const BoxConstraints(minWidth: 168), child: playBtn),
              previewBtn,
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [speedBtn, guideBtn, keyBtn]),
          const SizedBox(height: 10),
          anchorBtn,
          if (loopCluster != null) ...[
            const SizedBox(height: 10),
            loopCluster,
          ],
          if (_playing) ...[const SizedBox(height: 10), quietBtn],
        ],
      );
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 168), child: playBtn),
        previewBtn,
        speedBtn,
        guideBtn,
        keyBtn,
        anchorBtn,
        if (loopCluster != null) loopCluster,
        if (_playing) quietBtn,
      ],
    );
  }

  // ---- Post-song Vocal Coach card --------------------------------------------------
  Widget _buildCoachCard(double w, bool smallMob) {
    final narrow = w < 600.0;
    final badge = StorybookPill(
      text: _vocalBadge.isEmpty ? 'Vocal Check' : _vocalBadge,
      backgroundColor: _vocalBadgeColor,
      fontSize: 13,
    );
    final tip = Text(_vocalTip, style: UITheme.bodyStyle(size: 15));
    final summary = Text(_coachSummary,
        key: const Key('karaoke_coach_summary'), style: UITheme.bodyStyle(size: 15));
    final drillBtn = StorybookButton(
      key: const Key('karaoke_coach_drill_btn'),
      label: 'Coach Tricky Notes!',
      onPressed: startTroubleNoteCoach,
      fillColor: UITheme.orange,
      shadowColor: UITheme.orangeShadow,
      fontSize: 15,
      height: smallMob ? 48 : 46,
      expand: narrow,
    );
    return StorybookCard(
      key: const Key('karaoke_coach_card'),
      color: UITheme.sageTint,
      borderColor: Color.lerp(UITheme.green, UITheme.borderHairline, 0.45)!,
      radius: 18,
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 12 : 18, vertical: smallMob ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Vocal Stability & Breath Coach', style: UITheme.displayStyle(size: smallMob ? 18 : 16)),
          const SizedBox(height: 10),
          if (narrow)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              badge,
              const SizedBox(height: 8),
              tip,
            ])
          else
            Row(children: [badge, const SizedBox(width: 10), Expanded(child: tip)]),
          const SizedBox(height: 10),
          const Divider(height: 2),
          const SizedBox(height: 10),
          if (narrow)
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              summary,
              if (_drillVisible) ...[const SizedBox(height: 10), drillBtn],
            ])
          else
            Row(children: [
              Expanded(child: summary),
              if (_drillVisible) ...[const SizedBox(width: 12), drillBtn],
            ]),
        ],
      ),
    );
  }
}

/// Soft honey band over the looped phrase window, aligned with the karaoke lane's plot.
class _LoopBandPainter extends CustomPainter {
  _LoopBandPainter(this.lane, this.start, this.end, this.windowSec) : super(repaint: lane);

  final VocalPitchLaneController lane;
  final double start;
  final double end;
  final double windowSec;

  @override
  void paint(Canvas canvas, Size size) {
    // Mirrors VocalPitchLaneWidget's (non-compact) plot rect & karaoke time mapping.
    final narrow = size.width < 520.0;
    final leftPad = narrow ? 42.0 : 62.0;
    final rightPad = narrow ? 12.0 : 18.0;
    const topPad = 34.0;
    const bottomPad = 26.0;
    final plot = Rect.fromLTWH(leftPad, topPad, math.max(80.0, size.width - leftPad - rightPad),
        math.max(56.0, size.height - topPad - bottomPad));
    const double pastFrac = KaraokeScreen.windowPast / KaraokeScreen.tabletWindowSec;
    final nowX = plot.left + plot.width * pastFrac;
    final pxPerSec = plot.width / math.max(2.0, windowSec);
    final t = lane.playheadTime;
    final x0 = math.max(plot.left, nowX + (start - t) * pxPerSec);
    final x1 = math.min(plot.right, nowX + (end - t) * pxPerSec);
    if (x1 <= x0) return;
    canvas.drawRect(Rect.fromLTRB(x0, plot.top, x1, plot.bottom),
        Paint()..color = UITheme.yellow.withValues(alpha: 0.10));
    final edge = Paint()
      ..color = UITheme.yellow.withValues(alpha: 0.5)
      ..strokeWidth = 1.5;
    for (final ex in [x0, x1]) {
      if (ex > plot.left + 1.0 && ex < plot.right - 1.0) {
        canvas.drawLine(Offset(ex, plot.top), Offset(ex, plot.bottom), edge);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LoopBandPainter old) =>
      old.start != start || old.end != end || old.windowSec != windowSec || old.lane != lane;
}
