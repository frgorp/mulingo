// Dynamic Instrument Free-Play Practice Studio.
//
// - Calm single header bar with a warm compact "Instrument: X" dropdown populated
//   dynamically from `InstrumentRegistry.getAllModules()` (zero instrument walls!).
// - Per-instrument studio panes strictly obeying the 3-Tier Notation Policy:
//     * Piano / Guitar / Ukulele / Flute / Dizi / Trumpet -> staff only (NO pitch bar)
//     * Violin / Cello -> staff + THIN PitchMeterWidget
//     * Singing (voice) -> VocalPitchLaneWidget + PitchMeterWidget (NO staff)
// - Compact warm-parchment Practice Tools Bar: Studio Metronome (toggle, -/+ BPM,
//   Tap Tempo, beat dot) + Tonic Intonation Drone picker
//   (`AudioEngine.startDrone` / `stopDrone`). Both stop whenever the Practice hub
//   switches modes (`stopAllMics`) or the screen is disposed.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/vocal_coach_analyzer.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../instruments/piano_module.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../state/app_state.dart';
import '../widgets/bowed_string_widget.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/instrument_catalog_dialog.dart';
import '../widgets/mic_status_pill.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/pitch_meter_widget.dart';
import '../widgets/staff_widget.dart';
import '../widgets/tone_coach_pill.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/vocal_pitch_lane_widget.dart';
import '../widgets/vocal_range_finder_dialog.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

typedef _ToggleMic = void Function(String instrumentId, bool enabled);
typedef _RunPreparedTrack = void Function(
  AudioTrackSpec spec, {
  required String label,
  Iterable<String> interactiveTimbres,
  VoidCallback? beforePlay,
});

AudioTrackSpec _studioNoteSpec(
  int midi, {
  required double duration,
  required String timbre,
  double volume = 0.85,
}) {
  return AudioTrackSpec(
    events: [
      if (midi >= 21 && midi <= 108)
        AudioTrackEvent(
          startSec: 0.0,
          durationSec: duration,
          midi: midi,
          timbre: timbre,
          volume: volume,
        ),
    ],
    durationSec: math.max(0.25, duration + 0.12),
    mixVolumes: AudioEngine.instance.mixLevels,
  );
}

AudioTrackSpec _studioMelodySpec(
  List<int> midis, {
  required double stepSec,
  required double noteDuration,
  required String timbre,
  double volume = 0.85,
}) {
  final events = <AudioTrackEvent>[];
  var maxEnd = 0.4;
  for (var i = 0; i < midis.length; i++) {
    final m = midis[i];
    if (m >= 21 && m <= 108) {
      final start = i * stepSec;
      events.add(AudioTrackEvent(
        startSec: start,
        durationSec: noteDuration,
        midi: m,
        timbre: timbre,
        volume: volume,
      ));
      maxEnd = math.max(maxEnd, start + noteDuration + 0.12);
    }
  }
  return AudioTrackSpec(
    events: events,
    durationSec: maxEnd,
    mixVolumes: AudioEngine.instance.mixLevels,
  );
}

AudioTrackSpec _studioChordSpec(
  List<int> midis, {
  required double duration,
  required String timbre,
  double strumStep = 0.0,
  double volume = 0.72,
}) {
  final vel = midis.isEmpty ? volume : volume / math.max(1.0, math.sqrt(midis.length) * 0.65);
  final events = <AudioTrackEvent>[];
  var maxEnd = 0.4;
  for (var i = 0; i < midis.length; i++) {
    final m = midis[i];
    if (m >= 21 && m <= 108) {
      final start = i * strumStep;
      events.add(AudioTrackEvent(
        startSec: start,
        durationSec: duration,
        midi: m,
        timbre: timbre,
        volume: vel,
      ));
      maxEnd = math.max(maxEnd, start + duration + 0.12);
    }
  }
  return AudioTrackSpec(
    events: events,
    durationSec: maxEnd,
    mixVolumes: AudioEngine.instance.mixLevels,
  );
}

/// Fixed-width wrapper around [StorybookDropdown] so long labels ellipsize
/// instead of overflowing on narrow phones.
Widget _studioDropdown<T>({
  required double width,
  required T value,
  required List<(T, String)> entries,
  required ValueChanged<T?> onChanged,
  Color borderColor = UITheme.borderSoft,
  double height = 44,
  Key? key,
}) {
  final innerW = (width - 60).clamp(40.0, 2000.0);
  return SizedBox(
    key: key,
    width: width,
    child: StorybookDropdown<T>(
      value: value,
      height: height,
      borderColor: borderColor,
      onChanged: onChanged,
      items: [
        for (final e in entries)
          DropdownMenuItem<T>(
            value: e.$1,
            child: SizedBox(
              width: innerW,
              child: Text(e.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
      ],
    ),
  );
}

class PracticeStudioScreen extends StatefulWidget {
  const PracticeStudioScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.initialInstrument,
  });

  final MulingoRouter router;

  /// Optional starting instrument (defaults to `AppState.activeInstrument`).
  final String? initialInstrument;

  @override
  State<PracticeStudioScreen> createState() => PracticeStudioScreenState();
}

class PracticeStudioScreenState extends State<PracticeStudioScreen> {
  static const int metroMinBpm = 40;
  static const int metroMaxBpm = 208;
  static const int metroBpmStep = 4;
  static const int metroDefaultBpm = 84;
  static const int tapResetUsec = 2000000;
  static const double droneVolume = 0.24;

  /// Tonic drone choices (-1 = off): C2..A4 (including D4, E4, G4, A4 for Violinists).
  static const List<int> droneChoices = [-1, 36, 43, 48, 50, 53, 55, 57, 58, 60, 62, 64, 67, 69];

  /// Metronome time-signature cycle (`4/4 · 3/4 · 6/8`).
  static const List<String> timeSignatures = ['4/4', '3/4', '6/8'];

  String _activeTab = MusicTheory.instrumentPiano;
  String _micActiveInst = '';
  String _lastSeenInstrument = '';
  final Map<String, GlobalKey<_StudioPaneState>> _paneKeys = {};
  StreamSubscription<Map<String, dynamic>>? _pitchSub;

  // Practice Tools Bar state
  bool _metroOn = false;
  int _metroBpm = metroDefaultBpm;
  String _timeSignature = '4/4';
  int _metroBeat = 0;
  bool _mobileToolsExpanded = false;
  Timer? _metroTimer;
  Timer? _dotTimer;
  Color _dotColor = UITheme.borderSoft;
  final List<int> _tapTimes = [];
  int _droneMidi = -1;
  final Stopwatch _clock = Stopwatch()..start();

  // Audio pre-caching banner state
  bool _isPreparingAudio = false;
  int _audioPrepToken = 0;
  String _audioLoadLabel = 'Preparing studio audio…';
  double? _audioLoadProgress;
  String _audioLoadDetail = '';

  // ---------------------------------------------------------------------------
  // Public API (PracticeHubScreen + tests)
  // ---------------------------------------------------------------------------

  String get activeTab => _activeTab;
  bool get isStudioMetronomeOn => _metroOn;
  bool get isPreparingAudio => _isPreparingAudio;
  int get studioBpm => _metroBpm;
  String get studioTimeSignature => _timeSignature;
  int get beatsPerBar => switch (_timeSignature) {
        '3/4' => 3,
        '6/8' => 6,
        _ => 4,
      };
  bool get isMobileToolsExpanded => _mobileToolsExpanded;
  int get studioDroneMidi => _droneMidi;
  int get metronomeBeat => _metroBeat;
  String get micActiveInstrument => _micActiveInst;

  @override
  void initState() {
    super.initState();
    final start = widget.initialInstrument ?? AppState.instance.activeInstrument;
    _lastSeenInstrument = AppState.instance.activeInstrument;
    _activeTab = InstrumentRegistry.getModule(start).id;
    _pitchSub = MicPitchEngine.instance.pitchStream.listen(_onPitchUpdated);
    AudioEngine.instance.addListener(_onEngineChanged);
    AppState.instance.addListener(_onAppStateChanged);
    _prewarmActiveTimbre(_activeTab);
  }

  @override
  void dispose() {
    _audioPrepToken++;
    AudioEngine.instance.removeListener(_onEngineChanged);
    AppState.instance.removeListener(_onAppStateChanged);
    _pitchSub?.cancel();
    _metroTimer?.cancel();
    _dotTimer?.cancel();
    _metroOn = false;
    final stopDrone = _droneMidi >= 0;
    final stopMic = _micActiveInst.isNotEmpty;
    _droneMidi = -1;
    _micActiveInst = '';
    AudioEngine.instance.stopTrack();
    teardownLiveAudio(stopMic: stopMic, stopDrone: stopDrone);
    super.dispose();
  }

  void _prewarmActiveTimbre(String instrumentId) {
    if (!AudioEngine.instance.isAvailable) return;
    final timbre = InstrumentRegistry.getModule(instrumentId).timbre;
    unawaited(AudioEngine.instance.preparePlayback(timbres: [timbre], includeClick: true));
  }

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _isPreparingAudio;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    AudioEngine.instance.stopTrack();
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  void _runPreparedTrack(
    AudioTrackSpec spec, {
    required String label,
    Iterable<String> interactiveTimbres = const [],
    VoidCallback? beforePlay,
  }) {
    final engine = AudioEngine.instance;
    if (engine.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      beforePlay?.call();
      unawaited(engine.playPreparedTrack(spec));
      return;
    }
    final token = ++_audioPrepToken;
    engine.stopTrack();
    setState(() {
      _isPreparingAudio = true;
      _audioLoadLabel = label;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    unawaited(_finishRunPreparedTrack(
      spec: spec,
      token: token,
      interactiveTimbres: interactiveTimbres,
      beforePlay: beforePlay,
    ));
  }

  Future<void> _finishRunPreparedTrack({
    required AudioTrackSpec spec,
    required int token,
    required Iterable<String> interactiveTimbres,
    VoidCallback? beforePlay,
  }) async {
    final ok = await AudioEngine.instance.prepareTrack(
      spec,
      interactiveTimbres: interactiveTimbres,
      onProgress: (p, stage) {
        if (!mounted || token != _audioPrepToken) return;
        safeSetState(this, () {
          _audioLoadProgress = p;
          _audioLoadDetail = stage;
        });
      },
      isCancelled: () => !mounted || token != _audioPrepToken,
    );
    if (!mounted || token != _audioPrepToken) return;
    setState(() {
      _isPreparingAudio = false;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    if (!ok) return;
    beforePlay?.call();
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
  }

  void _preparePlaybackThen({
    required String label,
    Iterable<String> timbres = const [],
    bool includeClick = false,
    required VoidCallback onReady,
  }) {
    final engine = AudioEngine.instance;
    if (engine.isPlaybackPrepared(timbres: timbres, includeClick: includeClick)) {
      onReady();
      return;
    }
    final token = ++_audioPrepToken;
    setState(() {
      _isPreparingAudio = true;
      _audioLoadLabel = label;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    unawaited(() async {
      await engine.preparePlayback(
        timbres: timbres,
        includeClick: includeClick,
        onProgress: (p, stage) {
          if (!mounted || token != _audioPrepToken) return;
          safeSetState(this, () {
            _audioLoadProgress = p;
            _audioLoadDetail = stage;
          });
        },
        isCancelled: () => !mounted || token != _audioPrepToken,
      );
      if (!mounted || token != _audioPrepToken) return;
      final ready = engine.isPlaybackPrepared(timbres: timbres, includeClick: includeClick);
      setState(() {
        _isPreparingAudio = false;
        _audioLoadProgress = null;
        _audioLoadDetail = '';
      });
      if (!ready) return;
      onReady();
    }());
  }

  void _onAppStateChanged() {
    final cur = AppState.instance.activeInstrument;
    if (cur != _lastSeenInstrument) {
      _lastSeenInstrument = cur;
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) selectStudioTab(cur);
        });
      } else {
        selectStudioTab(cur);
      }
      return;
    }
    // Colour-key / vocal-range settings changed: panes re-read AppState on build.
    safeSetState(this);
  }

  void _onEngineChanged() {
    // Keep the picker honest if something else (stopAll / mute) stops the drone.
    if (_droneMidi >= 0 && !AudioEngine.instance.isDroneActive) {
      safeSetState(this, () => _droneMidi = -1);
    }
  }

  // --- Studio Metronome ------------------------------------------------------

  int get _beatUsec => (60000000.0 / _metroBpm.clamp(1, 1000)).round();

  void setStudioMetronome(bool enabled, {int? bpm}) {
    final targetBpm = (bpm ?? _metroBpm).clamp(metroMinBpm, metroMaxBpm);
    if (enabled && !AudioEngine.instance.isPlaybackPrepared(includeClick: true)) {
      _preparePlaybackThen(
        label: 'Caching metronome…',
        includeClick: true,
        onReady: () => _applyStudioMetronome(true, targetBpm),
      );
      return;
    }
    _applyStudioMetronome(enabled, targetBpm);
  }

  void _applyStudioMetronome(bool enabled, int targetBpm) {
    final wasOn = _metroOn;
    setState(() {
      _metroBpm = targetBpm;
      _metroOn = enabled;
    });
    if (enabled) {
      if (!wasOn) {
        _metroBeat = 0;
        _metroTickNow();
      }
      _scheduleNextBeat();
    } else {
      _metroTimer?.cancel();
      _metroTimer = null;
      _metroBeat = 0;
      _tapTimes.clear();
      _dotTimer?.cancel();
      setState(() => _dotColor = UITheme.borderSoft);
    }
  }

  void _scheduleNextBeat() {
    _metroTimer?.cancel();
    _metroTimer = Timer(Duration(microseconds: _beatUsec), () {
      if (!mounted || !_metroOn) return;
      _metroTickNow();
      _scheduleNextBeat();
    });
  }

  void _metroTickNow() {
    final bpb = beatsPerBar;
    final accent = _metroBeat % bpb == 0;
    AudioEngine.instance.playClick(accent: accent);
    _flashBeatDot(accent);
    _metroBeat = (_metroBeat + 1) % bpb;
  }

  void setStudioTimeSignature(String sig) {
    if (!timeSignatures.contains(sig)) return;
    setState(() {
      _timeSignature = sig;
      _metroBeat = 0;
    });
    if (_metroOn) _scheduleNextBeat();
  }

  void cycleStudioTimeSignature() {
    final idx = timeSignatures.indexOf(_timeSignature);
    setStudioTimeSignature(timeSignatures[(idx + 1) % timeSignatures.length]);
    AudioEngine.instance.playSfx('tap');
  }

  void _flashBeatDot(bool accent) {
    if (!mounted) return;
    _dotTimer?.cancel();
    setState(() => _dotColor = accent ? UITheme.yellow : UITheme.green);
    _dotTimer = Timer(const Duration(milliseconds: 240), () {
      if (mounted) setState(() => _dotColor = UITheme.borderSoft);
    });
  }

  void setStudioBpm(int bpm) {
    setState(() => _metroBpm = bpm.clamp(metroMinBpm, metroMaxBpm));
    // Re-anchor so the next click lands one new-tempo beat from now.
    if (_metroOn) _scheduleNextBeat();
  }

  /// Tap Tempo: tap 2+ times in rhythm to set the BPM ([nowUsec] for tests).
  void tapTempo({int? nowUsec}) {
    final now = nowUsec ?? _clock.elapsedMicroseconds;
    if (_tapTimes.isNotEmpty && now - _tapTimes.last > tapResetUsec) _tapTimes.clear();
    _tapTimes.add(now);
    while (_tapTimes.length > 5) {
      _tapTimes.removeAt(0);
    }
    _flashBeatDot(true);
    if (_tapTimes.length < 2) return;
    final span = (_tapTimes.last - _tapTimes.first).toDouble();
    final avg = span / (_tapTimes.length - 1);
    if (avg <= 0.0) return;
    setStudioBpm((60000000.0 / avg).round());
  }

  // --- Tonic Drone -------------------------------------------------------------

  void setStudioDrone(int midi) {
    final engine = AudioEngine.instance;
    if (midi < 0) {
      _cancelAudioPrep(notify: false);
      final had = _droneMidi >= 0;
      _droneMidi = -1;
      if (had || engine.isDroneActive) engine.stopDrone();
      if (mounted) setState(() {});
      return;
    }
    final activeTimbre = InstrumentRegistry.getModule(_activeTab).timbre;
    if (!engine.isPlaybackPrepared(timbres: [activeTimbre])) {
      _preparePlaybackThen(
        label: 'Warming tonic drone…',
        timbres: [activeTimbre],
        onReady: () => _applyStudioDrone(midi),
      );
      return;
    }
    _applyStudioDrone(midi);
  }

  void _applyStudioDrone(int midi) {
    final engine = AudioEngine.instance;
    _droneMidi = midi;
    engine.startDrone(midi, volume: droneVolume);
    // Muted engine: keep the picker honest.
    if (!engine.isDroneActive) _droneMidi = -1;
    if (mounted) setState(() {});
  }

  /// Stops the Studio metronome and tonic drone (hub mode switch, hide & exit).
  void stopPracticeTools() {
    if (_metroOn) setStudioMetronome(false);
    if (_droneMidi >= 0) setStudioDrone(-1);
  }

  // --- Instrument panes & mic ------------------------------------------------

  void selectStudioTab(String instrumentId) {
    // Only pane mics & preview tracks stop here: switching instruments keeps metronome / drone running.
    _stopPaneMics();
    _cancelAudioPrep(notify: false);
    final resolved = InstrumentRegistry.getModule(instrumentId).id;
    _lastSeenInstrument = resolved;
    _prewarmActiveTimbre(resolved);
    if (AppState.instance.activeInstrument != resolved) {
      AppState.instance.setActiveInstrument(resolved);
    }
    if (resolved == _activeTab) {
      _paneKeys[resolved]?.currentState?.paneActivate();
      if (mounted) setState(() {});
      return;
    }
    if (mounted) {
      setState(() => _activeTab = resolved);
    } else {
      _activeTab = resolved;
    }
  }

  void refresh() {
    if (!InstrumentRegistry.hasModule(_activeTab)) {
      selectStudioTab(AppState.instance.activeInstrument);
      return;
    }
    _paneKeys[_activeTab]?.currentState?.paneActivate();
    if (mounted) setState(() {});
  }

  /// Called by `PracticeHubScreen` on every hub mode / main tab switch.
  void stopAllMics() {
    _cancelAudioPrep(notify: false);
    _stopPaneMics();
    stopPracticeTools();
  }

  void stopAll() => stopAllMics();

  void _stopPaneMics() {
    if (_micActiveInst.isNotEmpty) {
      _micActiveInst = '';
      teardownLiveAudio(stopMic: true);
    }
    for (final k in _paneKeys.values) {
      k.currentState?.paneDeactivate();
    }
  }

  void _onPaneToggleMic(String instId, bool enabled) {
    if (enabled) {
      if (_micActiveInst.isNotEmpty && _micActiveInst != instId) {
        _paneKeys[_micActiveInst]?.currentState?.paneDeactivate();
      }
      _micActiveInst = instId;
      MicPitchEngine.instance.clearSuppression();
      unawaited(MicPitchEngine.instance.startListening(instrumentId: instId));
    } else {
      if (_micActiveInst == instId) _micActiveInst = '';
      unawaited(MicPitchEngine.instance.stopListening());
    }
  }

  void _onPitchUpdated(Map<String, dynamic> info) {
    if (!mounted) return;
    _paneKeys[_activeTab]?.currentState?.onMicPitch(info);
  }

  GlobalKey<_StudioPaneState> _keyFor(String id) =>
      _paneKeys.putIfAbsent(id, () => GlobalKey<_StudioPaneState>(debugLabel: 'studio_pane_$id'));

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
        final smallMob = w < UITheme.breakpointSmallPhone;
        final enabledIds = AppState.instance.enabledInstruments;
        final mods = [
          for (final iid in enabledIds) InstrumentRegistry.getModule(iid),
        ];
        final mod = InstrumentRegistry.getModule(_activeTab);
        if (!mods.any((m) => m.id == mod.id)) {
          mods.insert(0, mod);
        }
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(0, smallMob ? 0 : 2, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (smallMob)
                _buildMobileCompactHeaderAndTools(w)
              else ...[
                _buildHeader(w, mods, mod),
                const SizedBox(height: 8),
                _buildToolsBar(w),
              ],
              if (_isPreparingAudio) ...[
                const SizedBox(height: 8),
                Center(
                  child: audioLoadingBanner(
                    label: _audioLoadLabel,
                    progress: _audioLoadProgress,
                    detail: _audioLoadDetail,
                    onCancel: _cancelAudioPrep,
                    compact: smallMob,
                  ),
                ),
              ],
              SizedBox(height: smallMob ? 8 : 8),
              _buildPane(mod, w),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(double w, List<InstrumentModule> mods, InstrumentModule mod) {
    final compact = w < 600.0;
    final totalCount = InstrumentRegistry.getAllIds().length;
    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Free-Play Studio', style: UITheme.displayStyle(size: 20)),
        const SizedBox(height: 2),
        Text(
          mods.length < totalCount
              ? 'Explore chords, scales, fingerings & intonation across your ${mods.length} active instruments.'
              : 'Explore chords, scales, fingerings, and live intonation across all ${mods.length} instruments.',
          style: UITheme.bodyStyle(size: 12.5, color: UITheme.textMuted),
        ),
      ],
    );
    Widget dropdown(double width) => _studioDropdown<String>(
          key: const ValueKey('studio_instrument_dropdown'),
          width: width,
          value: mod.id,
          borderColor: mod.color,
          height: 40,
          entries: [
            for (final m in mods) (m.id, 'Instrument: ${m.displayName}'),
            const ('__manage__', '+ Manage Instruments…'),
          ],
          onChanged: (v) {
            if (v == '__manage__') {
              InstrumentCatalogDialog.showManage(context);
              return;
            }
            if (v != null) selectStudioTab(v);
          },
        );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [titleCol, const SizedBox(height: 8), dropdown(w)],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleCol),
        const SizedBox(width: 12),
        dropdown(224),
      ],
    );
  }

  String _droneLabel(int dm, bool compact) {
    if (dm < 0) return 'Drone: Off';
    final flat = dm == 58;
    final name = MusicTheory.midiToFullName(dm, preferFlats: flat);
    if (compact) return 'Drone: $name';
    return 'Drone: $name · ${MusicTheory.midiToSolfege(dm)}';
  }

  Widget _buildMobileCompactHeaderAndTools(double w) {
    final hasActiveTool = _metroOn || _droneMidi >= 0;
    final summaryParts = <String>[];
    if (_metroOn) summaryParts.add('$_metroBpm·$_timeSignature');
    if (_droneMidi >= 0) {
      summaryParts.add(MusicTheory.midiToFullName(_droneMidi, preferFlats: _droneMidi == 58));
    }

    final dot = AnimatedContainer(
      key: const ValueKey('studio_metro_dot'),
      duration: const Duration(milliseconds: 90),
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: _dotColor, shape: BoxShape.circle),
    );

    final toggleBtn = _mobileToolsExpanded || hasActiveTool
        ? StorybookButton(
            key: const ValueKey('studio_tools_toggle'),
            label: _mobileToolsExpanded ? '⚙ Tools ▴' : '⚙ Tools ▾',
            fontSize: 13.5,
            radius: 10,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            fillColor: hasActiveTool ? UITheme.green : UITheme.purple,
            shadowColor: hasActiveTool ? UITheme.greenShadow : UITheme.purpleShadow,
            onPressed: () => setState(() => _mobileToolsExpanded = !_mobileToolsExpanded),
          )
        : StorybookSoftButton(
            key: const ValueKey('studio_tools_toggle'),
            label: '⚙ Tools ▾',
            fontSize: 13.5,
            radius: 10,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textDark,
            onPressed: () => setState(() => _mobileToolsExpanded = !_mobileToolsExpanded),
          );

    return StorybookCard(
      key: const ValueKey('practice_tools_bar'),
      color: UITheme.bgCard,
      borderColor: UITheme.borderHairline,
      radius: 14,
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (_metroOn) ...[dot, const SizedBox(width: 6)],
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Free-Play Studio',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UITheme.displayStyle(size: 17.5),
                      ),
                    ),
                    if (summaryParts.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      fitPill(StorybookPill(
                        text: summaryParts.join(' · '),
                        backgroundColor: UITheme.sageTint,
                        textColor: UITheme.greenShadow,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      )),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              toggleBtn,
            ],
          ),
          if (_mobileToolsExpanded) ...[
            const SizedBox(height: 8),
            _buildToolsControls(w, compact: true, includeDot: !_metroOn),
          ],
        ],
      ),
    );
  }

  Widget _buildToolsBar(double w) {
    final compact = w < 720.0;
    return StorybookCard(
      key: const ValueKey('practice_tools_bar'),
      color: UITheme.bgCard,
      borderColor: UITheme.borderHairline,
      radius: 14,
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: _buildToolsControls(w, compact: compact, includeDot: true),
    );
  }

  Widget _buildToolsControls(double w, {required bool compact, required bool includeDot}) {
    final ctrlH = compact ? 42.0 : 40.0;
    final dot = AnimatedContainer(
      key: includeDot ? const ValueKey('studio_metro_dot') : null,
      duration: const Duration(milliseconds: 90),
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: _dotColor, shape: BoxShape.circle),
    );

    final metroBtn = _metroOn
        ? StorybookButton(
            key: const ValueKey('studio_metro_btn'),
            label: 'Metronome: ON',
            fontSize: compact ? 14 : 14.5,
            radius: 12,
            height: ctrlH,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            expand: compact,
            onPressed: () => setStudioMetronome(false),
          )
        : StorybookSoftButton(
            key: const ValueKey('studio_metro_btn'),
            label: 'Metronome: OFF',
            fontSize: compact ? 14 : 14.5,
            radius: 12,
            height: ctrlH,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            tintBg: UITheme.sageTint,
            textColor: UITheme.greenShadow,
            expand: compact,
            onPressed: () => setStudioMetronome(true),
          );

    final timeSigBtn = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 54),
      child: StorybookSoftButton(
        key: const ValueKey('studio_timesig_btn'),
        label: _timeSignature,
        fontSize: compact ? 14 : 14.5,
        radius: 12,
        height: ctrlH,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        tintBg: UITheme.skyTint,
        textColor: UITheme.blueShadow,
        onPressed: cycleStudioTimeSignature,
      ),
    );

    final tapBtn = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 56),
      child: StorybookSoftButton(
        key: const ValueKey('studio_tap_btn'),
        label: 'Tap',
        fontSize: compact ? 14 : 14.5,
        radius: 12,
        height: ctrlH,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        tintBg: UITheme.goldTint,
        textColor: UITheme.orangeShadow,
        onPressed: () => tapTempo(),
      ),
    );

    Widget stepBtn(String label, String keyName, VoidCallback? onTap) => SizedBox(
          width: 40,
          child: StorybookSoftButton(
            key: ValueKey(keyName),
            label: label,
            fontSize: 18,
            radius: 12,
            height: ctrlH,
            padding: EdgeInsets.zero,
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textDark,
            onPressed: onTap,
          ),
        );

    final bpmBox = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        stepBtn('−', 'studio_bpm_minus',
            _metroBpm <= metroMinBpm ? null : () => setStudioBpm(_metroBpm - metroBpmStep)),
        const SizedBox(width: 4),
        SizedBox(
          width: 60,
          height: ctrlH,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$_metroBpm BPM',
                key: const ValueKey('studio_bpm_label'),
                style: UITheme.bodyBoldStyle(size: 14.5),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        stepBtn('+', 'studio_bpm_plus',
            _metroBpm >= metroMaxBpm ? null : () => setStudioBpm(_metroBpm + metroBpmStep)),
      ],
    );

    Widget droneDropdown(double width) => _studioDropdown<int>(
          key: const ValueKey('studio_drone_dropdown'),
          width: width,
          height: ctrlH,
          value: _droneMidi,
          borderColor: _droneMidi >= 0 ? UITheme.purple : UITheme.borderSoft,
          entries: [for (final d in droneChoices) (d, _droneLabel(d, compact))],
          onChanged: (v) {
            if (v != null) setStudioDrone(v);
          },
        );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            if (includeDot) ...[dot, const SizedBox(width: 8)],
            Expanded(child: metroBtn),
            const SizedBox(width: 6),
            timeSigBtn,
            const SizedBox(width: 6),
            tapBtn,
          ]),
          const SizedBox(height: 8),
          Row(children: [
            bpmBox,
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => droneDropdown(c.maxWidth.isFinite ? c.maxWidth : 120),
              ),
            ),
          ]),
        ],
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (includeDot) ...[dot, const SizedBox(width: 8)],
          metroBtn,
          const SizedBox(width: 8),
          timeSigBtn,
          const SizedBox(width: 8),
          tapBtn,
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          bpmBox,
          const SizedBox(width: 8),
          droneDropdown(170),
        ]),
      ],
    );
  }

  Widget _buildPane(InstrumentModule mod, double w) {
    final key = _keyFor(mod.id);
    switch (mod.id) {
      case MusicTheory.instrumentPiano:
      case MusicTheory.instrumentTheory:
        return _PianoPane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        return _FrettedPane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return _BowedPane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
      case MusicTheory.instrumentTrumpet:
        return _WindPane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      case MusicTheory.instrumentVoice:
        return _VoicePane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      case MusicTheory.instrumentOtamatone:
        return _OtamatonePane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
      default:
        return _GenericPane(
            key: key, module: mod, width: w, onToggleMic: _onPaneToggleMic, onRunPreparedTrack: _runPreparedTrack);
    }
  }
}

// =============================================================================
// Studio pane lifecycle contract (paneActivate / paneDeactivate / onMicPitch)
// =============================================================================

abstract class _StudioPane extends StatefulWidget {
  const _StudioPane({
    super.key,
    required this.module,
    required this.width,
    required this.onToggleMic,
    required this.onRunPreparedTrack,
  });

  final InstrumentModule module;
  final double width;
  final _ToggleMic onToggleMic;
  final _RunPreparedTrack onRunPreparedTrack;
}

abstract class _StudioPaneState<T extends _StudioPane> extends State<T> {
  String get instId => widget.module.id;
  bool get compact => widget.width < 560.0;

  void paneActivate() {}
  void paneDeactivate() {}
  void onMicPitch(Map<String, dynamic> info) {}

  Widget paneCard(List<Widget> children) {
    final pad = compact ? 10.0 : 16.0;
    return StorybookCard(
      key: ValueKey('studio_pane_$instId'),
      radius: compact ? 16 : 20,
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: compact ? 10 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: spacedWidgets(children, gap: compact ? 7 : 8),
      ),
    );
  }

  Widget infoLabel(String text) => Text(
        text,
        key: ValueKey('studio_info_$instId'),
        maxLines: compact ? 2 : null,
        overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
        style: UITheme.bodyStyle(size: compact ? 13 : 13.5, color: UITheme.textMuted),
      );

  Widget heading(String text, [double size = 15]) => Text(text, style: UITheme.displayStyle(size: size));

  Widget flow(List<Widget> children, {WrapAlignment alignment = WrapAlignment.start}) => Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: alignment,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      );

  /// Two-column split (stacked vertically below 720 dp).
  Widget split(Widget left, Widget right, {double gap = 16}) => responsiveSplit(
        stacked: widget.width < 720.0,
        primary: left,
        secondary: right,
        gap: gap,
        stackedGap: 10,
        rowAlignment: CrossAxisAlignment.start,
      );

  Widget micButton({
    required bool active,
    required String idleLabel,
    required Color fill,
    required Color shadow,
    required VoidCallback onPressed,
  }) =>
      StorybookButton(
        key: ValueKey('studio_${instId}_mic'),
        label: active ? 'Stop Mic' : idleLabel,
        fontSize: 14,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        fillColor: fill,
        shadowColor: shadow,
        onPressed: onPressed,
      );

}

// =============================================================================
// Piano: 2-octave PianoWidget + live Grand Staff + Chord Library
// =============================================================================

class _PianoPane extends _StudioPane {
  const _PianoPane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_PianoPane> createState() => _PianoPaneState();
}

class _PianoPaneState extends _StudioPaneState<_PianoPane> {
  static const List<String> chordSyms = ['C', 'F', 'G', 'Am', 'Dm', 'Em', 'D', 'A'];

  String _info = '2-Octave Piano Studio (C3–C5) — shift octaves to explore C2–C7, or tap a chord below!';
  int _start = 48;
  List<int> _selected = const [];
  Map<int, Object> _hints = const {};
  List<int> _staffMidis = const [60];
  String _staffClef = 'grand';
  bool _isChordDisplay = false;

  String get _rangeText =>
      'Range: ${MusicTheory.midiToFullName(_start)} – ${MusicTheory.midiToFullName(_start + 24)} (2 Octaves)';

  void _shift(int dir) {
    setState(() {
      _start = dir < 0 ? (_start - 12).clamp(36, 200) : (_start + 12).clamp(0, 72);
    });
  }

  void _onNote(int midi) {
    setState(() {
      _selected = const [];
      _hints = const {};
      _staffMidis = [midi];
      _staffClef = 'grand';
      _isChordDisplay = false;
      _info = 'Note: ${MusicTheory.midiToFullName(midi)} (${MusicTheory.midiToSolfege(midi)}) — '
          '${MusicTheory.midiToFreq(midi).toStringAsFixed(1)} Hz';
    });
  }

  void _playChord(String sym) {
    final cdata = MusicTheory.pianoChords[sym];
    if (cdata == null) return;
    final midis = (cdata['midis'] as List).cast<int>();
    final spec = _studioChordSpec(midis, duration: 1.5, timbre: 'piano', strumStep: 0.03);
    widget.onRunPreparedTrack(spec, label: 'Caching $sym chord…', interactiveTimbres: const ['piano']);
    setState(() {
      if (midis.isNotEmpty) {
        final minM = midis.reduce(math.min);
        final maxM = midis.reduce(math.max);
        while (maxM > _start + 24 && _start < 72) {
          _start = (_start + 12).clamp(36, 72);
        }
        while (minM < _start && _start > 36) {
          _start = (_start - 12).clamp(36, 72);
        }
      }
      _selected = List<int>.of(midis);
      _hints = PianoModule.chordFingerHints(midis);
      _staffMidis = List<int>.of(midis);
      _staffClef = 'treble';
      _isChordDisplay = true;
      _info = '${cdata['name']}: ${cdata['hint']}';
    });
  }

  @override
  void paneActivate() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final useColor = AppState.instance.colorKeysEnabled;
    final octRow = compact
        ? Row(
            children: [
              StorybookSoftButton(
                key: const ValueKey('studio_piano_oct_down'),
                label: '◀ Oct',
                fontSize: 13,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textDark,
                onPressed: () => _shift(-1),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: fitPill(
                  StorybookPill(
                    key: const ValueKey('studio_piano_range'),
                    text: _rangeText,
                    backgroundColor: UITheme.bgSubtle,
                    textColor: UITheme.textDark,
                    fontSize: 12.5,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  alignment: Alignment.center,
                ),
              ),
              const SizedBox(width: 6),
              StorybookSoftButton(
                key: const ValueKey('studio_piano_oct_up'),
                label: 'Oct ▶',
                fontSize: 13,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                tintBg: UITheme.bgSubtle,
                textColor: UITheme.textDark,
                onPressed: () => _shift(1),
              ),
            ],
          )
        : flow([
            StorybookSoftButton(
              key: const ValueKey('studio_piano_oct_down'),
              label: '◀ Lower Octave',
              fontSize: 13,
              height: 38,
              tintBg: UITheme.bgSubtle,
              textColor: UITheme.textDark,
              onPressed: () => _shift(-1),
            ),
            fitPill(
              StorybookPill(
                key: const ValueKey('studio_piano_range'),
                text: _rangeText,
                backgroundColor: UITheme.bgSubtle,
                textColor: UITheme.textDark,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              alignment: Alignment.center,
            ),
            StorybookSoftButton(
              key: const ValueKey('studio_piano_oct_up'),
              label: 'Higher Octave ▶',
              fontSize: 13,
              height: 38,
              tintBg: UITheme.bgSubtle,
              textColor: UITheme.textDark,
              onPressed: () => _shift(1),
            ),
          ]);
    return paneCard([
      infoLabel(_info),
      octRow,
      StaffWidget(
        midis: _staffMidis,
        clef: _staffClef,
        stackedChord: _isChordDisplay,
        colorNotes: useColor,
        height: compact ? 114 : 126,
      ),
      PianoWidget(
        startMidi: _start,
        endMidi: _start + 24,
        colorKeys: useColor,
        keyboardInputEnabled: true,
        selectedMidis: _selected,
        fingerHints: _hints,
        onNotePressed: _onNote,
        height: compact ? 148 : 156,
      ),
      heading('Piano Chord Library (tap to hear & see keys)'),
      flow([
        for (final sym in chordSyms)
          if (MusicTheory.pianoChords[sym] != null)
            Builder(builder: (_) {
              final quality = MusicTheory.pianoChords[sym]!['quality'].toString();
              final isMaj = quality == 'major';
              return StorybookSoftButton(
                key: ValueKey('studio_piano_chord_$sym'),
                label: '$sym (${capitalizeFirst(quality)})',
                height: 40,
                tintBg: isMaj ? UITheme.skyTint : UITheme.purpleTint,
                textColor: isMaj ? UITheme.blueShadow : UITheme.purpleShadow,
                onPressed: () => _playChord(sym),
              );
            }),
      ]),
    ]);
  }
}

// =============================================================================
// Guitar & Ukulele: fretboard + Swipe-to-Strum + Open Chord Library
// =============================================================================

class _FrettedPane extends _StudioPane {
  const _FrettedPane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_FrettedPane> createState() => _FrettedPaneState();
}

class _FrettedPaneState extends _StudioPaneState<_FrettedPane> {
  final GlobalKey<FrettedBoardState> _boardKey = GlobalKey<FrettedBoardState>();
  final ToneCoachController _tone = ToneCoachController();
  String? _chord;
  String? _title;
  int _startFret = 1;
  int _numFrets = 4;
  bool _micOn = false;
  late List<int> _staffMidis;
  late String _info;

  bool get _isUke => instId == MusicTheory.instrumentUkulele;
  Map<String, Map<String, dynamic>> get _table => _isUke ? MusicTheory.ukuleleChords : MusicTheory.guitarChords;
  List<String> get _stringNames => _isUke ? MusicTheory.ukuleleStringNames : MusicTheory.guitarStringNames;
  List<String> get _chordSyms => _isUke
      ? const ['C', 'Am', 'F', 'G', 'G7', 'Dm', 'Em', 'A', 'D', 'Fmaj7', 'Cadd9', 'Em7', 'Am7', 'Dsus4']
      : const ['Em', 'C', 'G', 'D', 'Am', 'E', 'A', 'Dm', 'F', 'Fmaj7', 'Cadd9', 'Em7', 'Am7', 'G7', 'Dsus4'];

  @override
  void initState() {
    super.initState();
    _staffMidis = [_isUke ? 60 : 40];
    _info = _isUke
        ? 'Tap any string/fret to pluck, or pick a Ukulele Chord & hit STRUM!'
        : 'Tap any string/fret to pluck, or pick a Guitar Open Chord & hit STRUM!';
    _tone.setIdle();
  }

  @override
  void dispose() {
    _tone.dispose();
    super.dispose();
  }

  @override
  void paneDeactivate() {
    if (!_micOn) return;
    _tone.reset();
    setState(() => _micOn = false);
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    final hist = info['acoustic_history'];
    final res = AcousticCoach.evaluateTechnique(instId, -1, info, hist is List ? hist : const []);
    _tone.feedAdvice(ToneCoachAdvice.fromMap(res));
    if (info['detected'] == true) {
      final heard = ((info['midi_float'] as num?)?.toDouble() ?? 60.0).round();
      final freq = ((info['frequency'] ?? info['freq'] ?? 0.0) as num).toDouble();
      setState(() {
        _staffMidis = [heard];
        _info = 'Mic heard: ${info['full_name'] ?? '--'} (${MusicTheory.midiToSolfege(heard)}) — '
            '${freq.toStringAsFixed(1)} Hz';
      });
    }
  }

  void _toggleMic() {
    final next = !_micOn;
    _tone.reset();
    setState(() => _micOn = next);
    widget.onToggleMic(instId, next);
  }

  void _afterFrame(void Function(FrettedBoardState s) fn) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = _boardKey.currentState;
      if (mounted && s != null) fn(s);
    });
  }

  void strum() => _boardKey.currentState?.strumCurrent();

  void _loadChord(String sym) {
    final cdata = _table[sym];
    if (cdata == null) return;
    final chordMidis = _isUke ? MusicTheory.ukuleleChordMidis(sym) : MusicTheory.guitarChordMidis(sym);
    setState(() {
      _startFret = 1;
      _numFrets = 4;
      _chord = sym;
      _title = null;
      if (chordMidis.isNotEmpty) _staffMidis = chordMidis;
      _info = '${cdata['name']} ($sym): ${cdata['hint']}';
    });
    _afterFrame((s) => s.strumCurrent());
  }

  void _openStrings() {
    setState(() {
      _chord = null;
      _title = _isUke ? 'Open Strings (G C E A)' : 'Open Strings (E A D G B e)';
      _startFret = 1;
      _numFrets = 4;
      _staffMidis = List<int>.of(_isUke ? MusicTheory.ukuleleOpenMidi : MusicTheory.guitarOpenMidi);
    });
    _afterFrame((s) {
      s.clearFrets();
      s.strumCurrent();
    });
  }

  void _toggleNeck() {
    setState(() {
      if (_startFret == 1) {
        _startFret = 5;
        _numFrets = 7;
        _title = 'Upper Neck (Frets 5–11)';
      } else {
        _startFret = 1;
        _numFrets = 4;
        _title = 'Open Position (Frets 1–4)';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    void onTapped(int s, int f, int midi) => setState(() {
          final sName = s >= 0 && s < _stringNames.length ? _stringNames[s] : '$s';
          _staffMidis = [midi];
          _info = 'String $sName Fret $f → ${MusicTheory.midiToFullName(midi)} (${MusicTheory.midiToSolfege(midi)})';
        });
    final board = buildFrettedBoard(
      key: _boardKey,
      instrumentId: instId,
      mode: FretboardMode.freePlay,
      targetChord: _chord,
      title: _title,
      startFret: _startFret,
      numFrets: _numFrets,
      height: compact ? 210 : 240,
      onStringFretTapped: onTapped,
    );
    final strumColor = _isUke ? UITheme.teal : UITheme.orange;
    final strumShadow = _isUke ? UITheme.tealShadow : UITheme.orangeShadow;
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        board,
        const SizedBox(height: 10),
        flow(alignment: WrapAlignment.center, [
          StorybookButton(
            key: ValueKey('studio_${instId}_strum'),
            label: _isUke ? 'STRUM UKULELE!' : 'STRUM GUITAR!',
            fontSize: 15,
            height: 46,
            fillColor: strumColor,
            shadowColor: strumShadow,
            onPressed: strum,
          ),
          micButton(
            active: _micOn,
            idleLabel: 'Live Mic',
            fill: strumColor,
            shadow: strumShadow,
            onPressed: _toggleMic,
          ),
          StorybookSoftButton(
            key: ValueKey('studio_${instId}_open'),
            label: 'Open',
            height: 44,
            tintBg: UITheme.bgSubtle,
            textColor: UITheme.textDark,
            onPressed: _openStrings,
          ),
          StorybookSoftButton(
            key: ValueKey('studio_${instId}_neck'),
            label: _startFret == 1 ? 'Frets 5–11' : 'Frets 1–4',
            height: 44,
            tintBg: UITheme.purpleTint,
            textColor: UITheme.purpleShadow,
            onPressed: _toggleNeck,
          ),
        ]),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(_isUke
            ? 'Ukulele Chord Library (tap to load & strum)'
            : 'Guitar Open & Pop Chord Library (tap to load & strum)', 16),
        const SizedBox(height: 10),
        flow([
          for (final sym in _chordSyms)
            if (_table[sym] != null)
              Builder(builder: (_) {
                final quality = _table[sym]!['quality'].toString();
                final isMaj = quality == 'major';
                final Color fill;
                final Color shadow;
                if (_isUke) {
                  fill = isMaj ? UITheme.teal : UITheme.blue;
                  shadow = isMaj ? UITheme.tealShadow : UITheme.blueShadow;
                } else {
                  fill = isMaj ? UITheme.orange : UITheme.teal;
                  shadow = isMaj ? UITheme.orangeShadow : UITheme.tealShadow;
                }
                return ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 96),
                  child: StorybookButton(
                    key: ValueKey('studio_${instId}_chord_$sym'),
                    label: '$sym\n(${capitalizeFirst(quality)})',
                    fontSize: 14,
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    fillColor: fill,
                    shadowColor: shadow,
                    onPressed: () => _loadChord(sym),
                  ),
                );
              }),
        ]),
      ],
    );
    return paneCard([
      infoLabel(_info),
      if (_micOn) MicStatusPill(instrumentId: instId, preferFlats: widget.module.preferFlats, compact: compact),
      if (_micOn) ToneCoachPill(controller: _tone, autoHideWhenGood: false, compact: compact),
      StaffWidget(
        key: ValueKey('studio_${instId}_staff'),
        midis: _staffMidis,
        clef: 'treble',
        displayOctaveShift: widget.module.writtenStaffMidiOffset,
        stackedChord: _staffMidis.length >= 2,
        colorNotes: AppState.instance.colorKeysEnabled,
        height: compact ? 92 : 100,
      ),
      split(left, right),
    ]);
  }
}

// =============================================================================
// Violin & Cello: Staff + THIN PitchMeter + BowedStringWidget
// =============================================================================

class _BowedPane extends _StudioPane {
  const _BowedPane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_BowedPane> createState() => _BowedPaneState();
}

class _BowedPaneState extends _StudioPaneState<_BowedPane> {
  late final PitchMeterController _meter;
  final ToneCoachController _tone = ToneCoachController();
  late List<int> _openMidis;
  late String _clef;
  late int _midi;
  bool _micOn = false;
  double _liveMidi = -1.0;
  bool _liveDetected = false;
  late List<int> _staffMidis;
  late String _info;

  bool get _isCello => instId == MusicTheory.instrumentCello;
  Color get _col => _isCello ? UITheme.purple : UITheme.red;
  Color get _shadow => _isCello ? UITheme.purpleShadow : UITheme.redShadow;
  String get _micIdleText => 'Start Live Intonation Mic';

  @override
  void initState() {
    super.initState();
    _openMidis = _isCello ? const [36, 43, 50, 57] : const [55, 62, 69, 76];
    _clef = widget.module.defaultClef;
    _midi = _openMidis[1];
    _staffMidis = [_midi];
    _info = 'Turn on Live Tuner Mic to check ${widget.module.displayName} intonation, '
        'or tap any finger tape to hear the reference pitch!';
    _meter = PitchMeterController(instrumentId: instId, toleranceCents: 20)..setTargetMidi(_midi, instrumentId: instId);
    _tone.setIdle();
  }

  @override
  void dispose() {
    _meter.dispose();
    _tone.dispose();
    super.dispose();
  }

  void _setTarget(int m, String info) {
    setState(() {
      _midi = m;
      _staffMidis = [m];
      _info = info;
    });
    _meter.setTargetMidi(m, instrumentId: instId);
  }

  @override
  void paneActivate() {
    _meter.setTargetMidi(_midi, instrumentId: instId);
    setState(() {
      if (_midi >= 0) _staffMidis = [_midi];
    });
  }

  @override
  void paneDeactivate() {
    if (!_micOn && _liveMidi < 0) return;
    _tone.reset();
    setState(() {
      _micOn = false;
      _liveMidi = -1.0;
      _liveDetected = false;
    });
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    _meter.feedPitch(info);
    final hist = info['acoustic_history'];
    _tone.feedAdvice(ToneCoachAdvice.fromMap(
        AcousticCoach.evaluateTechnique(instId, _midi, info, hist is List ? hist : const [])));
    final det = info['detected'] == true;
    final mf = det ? ((info['midi_float'] as num?)?.toDouble() ?? -1.0) : -1.0;
    setState(() {
      _liveDetected = det;
      _liveMidi = mf;
      if (det && mf >= 0) {
        _staffMidis = [mf.round()];
      }
    });
  }

  void _toggleMic() {
    _tone.reset();
    setState(() => _micOn = !_micOn);
    widget.onToggleMic(instId, _micOn);
  }

  @override
  Widget build(BuildContext context) {
    final board = BowedStringWidget(
      instrumentId: instId,
      targetMidi: _midi,
      liveMidiFloat: _liveMidi,
      liveDetected: _liveDetected,
      height: compact ? 168 : 194,
      onNoteTapped: (m) {
        final fp = MusicTheory.bowedFingerPosition(instId, m);
        _setTarget(m, 'Target: ${MusicTheory.midiToFullName(m)} — ${fp['label']}');
      },
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Open String & Scale Reference Notes'),
        const SizedBox(height: 8),
        flow([
          for (final m in _openMidis)
            StorybookButton(
              key: ValueKey('studio_${instId}_open_$m'),
              label: 'Open ${MusicTheory.midiToFullName(m)}',
              fontSize: 14,
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              fillColor: _col,
              shadowColor: _shadow,
              onPressed: () {
                final spec = _studioNoteSpec(m, duration: 1.3, timbre: instId, volume: 0.85);
                widget.onRunPreparedTrack(spec, label: 'Caching ${MusicTheory.midiToFullName(m)}…', interactiveTimbres: [instId]);
                _setTarget(
                  m,
                  'Tuning target: Open ${MusicTheory.midiToFullName(m)} '
                  '(${MusicTheory.midiToFreq(m).toStringAsFixed(1)} Hz)',
                );
              },
            ),
          StorybookSoftButton(
            key: ValueKey('studio_${instId}_scale'),
            label: 'Hear Major Scale',
            height: 42,
            tintBg: UITheme.sageTint,
            textColor: UITheme.greenShadow,
            onPressed: () {
              final sc = MusicTheory.getScaleMidis(_isCello ? 48 : 62, scaleId: 'major');
              setState(() => _staffMidis = sc);
              final spec = _studioMelodySpec(sc, stepSec: 0.42, noteDuration: 0.38, timbre: instId);
              widget.onRunPreparedTrack(spec, label: 'Caching Major Scale…', interactiveTimbres: [instId]);
            },
          ),
        ]),
      ],
    );
    final Widget tunerControls = compact
        ? Row(
            children: [
              Expanded(
                child: StorybookButton(
                  key: ValueKey('studio_${instId}_mic'),
                  label: _micOn ? 'Stop Mic' : 'Live Mic',
                  fontSize: 13.5,
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  fillColor: _col,
                  shadowColor: _shadow,
                  expand: true,
                  onPressed: _toggleMic,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StorybookSoftButton(
                  key: ValueKey('studio_${instId}_free_tuner'),
                  label: 'Free Tuner',
                  fontSize: 13.5,
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  tintBg: UITheme.skyTint,
                  textColor: UITheme.blueShadow,
                  expand: true,
                  onPressed: () {
                    setState(() {
                      _midi = -1;
                      _info = 'Chromatic Tuner — play any string or note to see exact cents sharp/flat!';
                    });
                    _meter.setTargetMidi(-1, instrumentId: instId);
                  },
                ),
              ),
            ],
          )
        : flow([
            micButton(active: _micOn, idleLabel: _micIdleText, fill: _col, shadow: _shadow, onPressed: _toggleMic),
            StorybookSoftButton(
              key: ValueKey('studio_${instId}_free_tuner'),
              label: 'Chromatic Free Tuner',
              height: 40,
              tintBg: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              onPressed: () {
                setState(() {
                  _midi = -1;
                  _info = 'Chromatic Tuner — play any string or note to see exact cents sharp/flat!';
                });
                _meter.setTargetMidi(-1, instrumentId: instId);
              },
            ),
          ]);
    return paneCard([
      infoLabel(_info),
      tunerControls,
      if (_micOn) MicStatusPill(instrumentId: instId, preferFlats: widget.module.preferFlats, compact: compact),
      if (_micOn) ToneCoachPill(controller: _tone, autoHideWhenGood: false, compact: compact),
      // Variable bowed string: classic staff + sleek THIN pitch bar.
      StaffWidget(
        midis: _staffMidis,
        clef: _clef,
        colorNotes: AppState.instance.colorKeysEnabled,
        height: compact ? 92 : 104,
      ),
      PitchMeterWidget(controller: _meter, thinMode: true),
      split(board, right, gap: 12),
    ]);
  }
}

// =============================================================================
// Flute, Dizi & Trumpet: Staff + fingering diagram + ToneCoachPill (NO pitch bar)
// =============================================================================

class _WindPane extends _StudioPane {
  const _WindPane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_WindPane> createState() => _WindPaneState();
}

class _WindPaneState extends _StudioPaneState<_WindPane> {
  final ToneCoachController _tone = ToneCoachController();
  late int _target;
  bool _micOn = false;
  late List<int> _staffMidis;
  late String _info;

  bool get _isTrumpet => instId == MusicTheory.instrumentTrumpet;
  bool get _isDizi => instId == MusicTheory.instrumentDizi;
  List<int> get _demoNotes => widget.module.studioDemoNotes;

  ToneCoachController get toneController => _tone;

  @override
  void initState() {
    super.initState();
    _target = _isTrumpet ? 65 : (_demoNotes.isEmpty ? 72 : _demoNotes.first);
    _staffMidis = [_target];
    if (_isTrumpet) {
      _info = 'Tap any concert note below to read it on the staff and see exact 3-Valve Bb Trumpet fingerings!';
    } else if (_isDizi) {
      _info = 'Tap any note below to read it on the staff, see 6-hole Bamboo Dizi fingerings, and hear the tone!';
    } else {
      _info = 'Tap any note below to read it on the staff, see Concert Flute fingerings, and hear the tone!';
    }
    _tone.setIdle();
  }

  @override
  void dispose() {
    _tone.dispose();
    super.dispose();
  }

  @override
  void paneActivate() => setState(() => _staffMidis = [_target]);

  @override
  void paneDeactivate() {
    if (!_micOn) return;
    _tone.reset();
    setState(() => _micOn = false);
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    final hist = info['acoustic_history'];
    // Free-play studio: pass targetMidi: -1 so AcousticCoach never emits false
    // overblow / RELAX LIPS warnings when playing a different note than _target.
    final res = AcousticCoach.evaluateTechnique(instId, -1, info, hist is List ? hist : const []);
    _tone.feedAdvice(ToneCoachAdvice.fromMap(res));
    if (info['detected'] == true) {
      final heard = ((info['midi_float'] as num?)?.toDouble() ?? 60.0).round();
      final freq = ((info['frequency'] ?? info['freq'] ?? 0.0) as num).toDouble();
      final heardName = MusicTheory.midiToFullName(heard, preferFlats: _isTrumpet || widget.module.preferFlats);
      setState(() {
        _staffMidis = [heard];
        _info = 'Mic heard: $heardName (${MusicTheory.midiToSolfege(heard)}) — '
            '${freq.toStringAsFixed(1)} Hz';
      });
    }
  }

  void _toggleMic() {
    final next = !_micOn;
    _tone.reset();
    setState(() => _micOn = next);
    widget.onToggleMic(instId, next);
  }

  void _hearScale() {
    final List<int> sc;
    if (_isTrumpet) {
      sc = MusicTheory.getWorldScaleMidis('blues_scale', rootOverride: 60, includeDescending: true);
    } else if (_isDizi) {
      sc = MusicTheory.getWorldScaleMidis('chinese_gong', rootOverride: 74, includeDescending: true);
    } else {
      sc = MusicTheory.getWorldScaleMidis('celtic_dorian', rootOverride: 62, includeDescending: true);
    }
    setState(() => _staffMidis = sc);
    final spec = _studioMelodySpec(sc, stepSec: 0.36, noteDuration: 0.34, timbre: instId);
    widget.onRunPreparedTrack(spec, label: 'Caching scale…', interactiveTimbres: [instId]);
  }

  void _tapNote(int m) {
    final spec = _studioNoteSpec(m, duration: _isTrumpet ? 0.95 : 1.0, timbre: instId, volume: 0.9);
    widget.onRunPreparedTrack(spec, label: 'Caching note…', interactiveTimbres: [instId]);
    final name = MusicTheory.midiToFullName(m, preferFlats: _isTrumpet || widget.module.preferFlats);
    setState(() {
      _target = m;
      _staffMidis = [m];
      _info = '${_isTrumpet ? 'Concert' : 'Note:'} $name '
          '(${MusicTheory.midiToSolfege(m)}) — ${MusicTheory.midiToFreq(m).toStringAsFixed(1)} Hz';
    });
  }

  @override
  Widget build(BuildContext context) {
    final mod = widget.module;
    final Color micCol;
    final Color micShadow;
    if (_isTrumpet) {
      micCol = UITheme.orange;
      micShadow = UITheme.orangeShadow;
    } else if (_isDizi) {
      micCol = mod.color;
      micShadow = mod.accentColor;
    } else {
      micCol = UITheme.blue;
      micShadow = UITheme.blueShadow;
    }
    final noteCol = mod.color;
    final noteShadow = _isTrumpet ? mod.accentColor : UITheme.darken(mod.color, 0.22);
    return paneCard([
      infoLabel(_info),
      flow([
        micButton(active: _micOn, idleLabel: 'Start Live Note Mic', fill: micCol, shadow: micShadow, onPressed: _toggleMic),
        StorybookSoftButton(
          key: ValueKey('studio_${instId}_scale'),
          label: _isTrumpet ? 'Hear Blues Scale on Trumpet' : 'Hear Signature Scale',
          height: 44,
          tintBg: _isTrumpet ? UITheme.skyTint : UITheme.sageTint,
          textColor: _isTrumpet ? UITheme.blueShadow : UITheme.greenShadow,
          onPressed: _hearScale,
        ),
      ]),
      if (_micOn)
        MicStatusPill(
          key: ValueKey('studio_${instId}_mic_status'),
          instrumentId: instId,
          preferFlats: _isTrumpet || mod.preferFlats,
          compact: compact,
        ),
      if (_micOn) ToneCoachPill(controller: _tone, autoHideWhenGood: false, compact: compact),
      StaffWidget(
        midis: _staffMidis,
        clef: 'treble',
        keySignature: _isDizi ? 'D' : 'C',
        preferFlats: _isTrumpet || mod.preferFlats,
        colorNotes: AppState.instance.colorKeysEnabled,
        height: compact ? 96 : 108,
      ),
      if (_isTrumpet)
        TrumpetValveWidget(targetMidi: _target, mode: TrumpetValveWidget.modeDiagram, height: compact ? 148 : 154)
      else
        WindFingeringWidget(instrumentId: instId, targetMidi: _target, height: compact ? 144 : 152),
      flow([
        for (final m in _demoNotes)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 54),
            child: StorybookButton(
              key: ValueKey('studio_${instId}_note_$m'),
              label: MusicTheory.midiToFullName(m, preferFlats: _isTrumpet || mod.preferFlats),
              fontSize: 14,
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              fillColor: noteCol,
              shadowColor: noteShadow,
              onPressed: () => _tapNote(m),
            ),
          ),
      ]),
    ]);
  }
}

// =============================================================================
// Singing (Voice): VocalPitchLaneWidget + PitchMeterWidget (NO staff!)
// =============================================================================

class _VoicePane extends _StudioPane {
  const _VoicePane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_VoicePane> createState() => _VoicePaneState();
}

class _VoicePaneState extends _StudioPaneState<_VoicePane> {
  static const List<int> scaleSteps = [0, 2, 4, 5, 7, 9, 11, 12];
  static const List<String> solfLabels = ['Do', 'Re', 'Mi', 'Fa', 'Sol', 'La', 'Ti', 'High Do'];

  final VocalPitchLaneController _lane = VocalPitchLaneController();
  late final PitchMeterController _meter;
  final VocalCoachAnalyzer _coach = VocalCoachAnalyzer();
  final Stopwatch _clock = Stopwatch()..start();
  int _lastUs = 0;
  double _coachTick = 0.0;
  bool _micOn = false;
  bool _freeTuner = false;
  bool _sirenMode = false;
  int _sirenSpanIdx = 0;
  String _lastVocalRangeSig = '';
  String _label = 'Turn on the mic, pick a Solfège target note, or tap Siren Glide Warm-Up to warm up your voice!';

  Map<String, dynamic> get _pr => AppState.instance.getPersonalVocalRange();
  int get _low => (_pr['low'] as num?)?.toInt() ?? 60;
  int get _high => (_pr['high'] as num?)?.toInt() ?? 72;
  int get _home => (_pr['comfortable_home'] as num?)?.toInt() ?? _low;

  int get _solfegeRoot {
    final span = math.max(0, _high - _low);
    return MusicTheory.resolveVocalExerciseRoot(
      _low,
      _high,
      comfortableHome: _home,
      requiredUpwardSpan: math.min(12, span),
    );
  }

  String _rangeSignature() {
    final pr = _pr;
    return '${AppState.instance.vocalRangeId}|${pr['low']}|${pr['high']}|${pr['comfortable_home']}|${pr['voice_type']}|${pr['calibrated']}';
  }

  VocalPitchLaneController get laneController => _lane;
  PitchMeterController get meterController => _meter;

  @override
  void initState() {
    super.initState();
    _lastVocalRangeSig = _rangeSignature();
    AppState.instance.addListener(_onVocalRangeChanged);
    _meter = PitchMeterController(instrumentId: instId, toleranceCents: 28, tonicMidi: _home);
    _lane.onTargetLocked = (step) {
      final t = _lane.targetMidis;
      if (_lane.isSirenMode && step + 1 < t.length) {
        _meter.setTargetMidi(t[step + 1], instrumentId: instId);
      }
    };
    _lane.onAllCompleted = () {
      AudioEngine.instance.playSfx('correct');
      safeSetState(this, () {
        _label = _lane.isSirenMode
            ? 'SMOOTH SIREN! Voice warmed up — tap Siren Glide Warm-Up again for the next span!'
            : 'AWESOME! You held that note right in tune! Pick another note below!';
      });
    };
    _lane.tonicMidi = _home;
    _lane.configureTargets([_home], holdSec: 0.8);
    _meter.setTargetMidi(_home, instrumentId: instId);
  }

  void _onVocalRangeChanged() {
    final sig = _rangeSignature();
    if (sig == _lastVocalRangeSig) return;
    _lastVocalRangeSig = sig;
    _freeTuner = false;
    _sirenMode = false;
    _resetCoach();
    _lane.tonicMidi = _home;
    _lane.configureTargets([_home], holdSec: 0.8);
    _meter.tonicMidi = _home;
    _meter.setTargetMidi(_home, instrumentId: instId);
    safeSetState(this);
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_onVocalRangeChanged);
    _lane.onTargetLocked = null;
    _lane.onAllCompleted = null;
    _lane.dispose();
    _meter.dispose();
    super.dispose();
  }

  void _resetCoach() {
    _coach.reset();
    _lane.clearCoachHint();
  }

  @override
  void paneActivate() {
    _lastVocalRangeSig = _rangeSignature();
    _freeTuner = false;
    _sirenMode = false;
    _resetCoach();
    _lane.tonicMidi = _home;
    _lane.configureTargets([_home], holdSec: 0.8);
    _meter.tonicMidi = _home;
    _meter.setTargetMidi(_home, instrumentId: instId);
    setState(() {});
  }

  @override
  void paneDeactivate() {
    _resetCoach();
    if (_micOn) setState(() => _micOn = false);
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    _lane.feedPitch(info, 0.05);
    _meter.feedPitch(info);
    final nowUs = _clock.elapsedMicroseconds;
    final dt = _lastUs > 0 ? ((nowUs - _lastUs) / 1000000.0).clamp(0.01, 0.12) : 0.05;
    _lastUs = nowUs;
    if (_sirenMode) return;
    final det = info['detected'] == true;
    final mf = det ? ((info['midi_float'] as num?)?.toDouble() ?? -1.0) : -1.0;
    final rms = (info['rms'] as num?)?.toDouble() ?? -1.0;
    if (_freeTuner || _lane.freeTunerMode) {
      _coach.feedFreeSample(mf, rms, dt);
    } else if (_lane.currentStep < _lane.targetMidis.length) {
      final tgt = _lane.targetMidis[_lane.currentStep];
      final cents = det ? MusicTheory.signedCentsError(mf, tgt) : 0.0;
      _coach.feedSample(tgt, mf, cents, rms, dt, _lane.currentStep);
    }
    _coachTick += dt;
    if (_coachTick >= 0.5) {
      _coachTick = 0.0;
      final hint = _coach.getLiveHint();
      final badge = (hint['badge'] ?? '').toString();
      if (badge.isEmpty) {
        _lane.clearCoachHint();
      } else {
        final col = hint['color'];
        _lane.setCoachHint(badge, col is Color ? col : Colors.white);
      }
    }
  }

  void _toggleMic() {
    _resetCoach();
    setState(() => _micOn = !_micOn);
    widget.onToggleMic(instId, _micOn);
  }

  void _freeTunerMode() {
    _freeTuner = true;
    _sirenMode = false;
    _resetCoach();
    _lane.tonicMidi = _home;
    _lane.configureTargets(
      [_low, _high],
      holdSec: 0.6,
      freeTuner: true,
    );
    _meter.tonicMidi = _home;
    _meter.setTargetMidi(-1, instrumentId: instId);
    setState(() => _label = 'Free Vocal Tuner — sing any note or try a vocal siren glide up and down!');
  }

  void _siren() {
    _freeTuner = false;
    _sirenMode = true;
    _resetCoach();
    final lo = _low;
    final hi = _high;
    final maxSpan = math.max(1, hi - lo);
    const spans = [4, 7, 12];
    final idx = _sirenSpanIdx % spans.length;
    final span = math.min(spans[idx], maxSpan);
    _sirenSpanIdx = idx + 1;
    final root = MusicTheory.resolveVocalExerciseRoot(
      lo,
      hi,
      comfortableHome: _home,
      requiredUpwardSpan: span,
    );
    final peak = (root + span).clamp(lo, hi);
    _lane.tonicMidi = root;
    _lane.configureSiren(root, peak, root);
    _meter.tonicMidi = root;
    _meter.setTargetMidi(root, instrumentId: instId);
    final spec = _studioMelodySpec([root, peak, root], stepSec: 0.24, noteDuration: 0.22, timbre: 'voice');
    widget.onRunPreparedTrack(
      spec,
      label: 'Caching Siren Glide…',
      interactiveTimbres: const ['voice'],
      beforePlay: () => MicPitchEngine.instance.suppressForMs(800),
    );
    setState(() {
      _label = 'Siren Glide Warm-Up (${MusicTheory.midiToFullName(root)} → '
          '${MusicTheory.midiToFullName(peak)} → ${MusicTheory.midiToFullName(root)}) — '
          'hum smoothly along the glowing curve!';
    });
  }

  void _anchor() {
    final lo = _low;
    final hi = _high;
    final span = math.max(0, hi - lo);
    final root = MusicTheory.resolveVocalExerciseRoot(
      lo,
      hi,
      comfortableHome: _home,
      requiredUpwardSpan: math.min(12, span),
    );
    final rawNotes = VocalCoachAnalyzer.buildKeyAnchorNotes(root);
    final notes = [for (final n in rawNotes) n <= hi ? n : (n - 12).clamp(lo, hi)];
    final spec = _studioMelodySpec(notes, stepSec: 0.22, noteDuration: 0.42, timbre: 'piano');
    widget.onRunPreparedTrack(
      spec,
      label: 'Caching Key Anchor…',
      interactiveTimbres: const ['piano', 'voice'],
      beforePlay: () => MicPitchEngine.instance.suppressForMs(1150),
    );
    setState(() {
      _label = 'Key Anchor: ${MusicTheory.midiToFullName(root)} home key (Do–Mi–Sol–Do) — now sing your home Do!';
    });
  }

  void _solfege(int stepSemi) {
    _freeTuner = false;
    _sirenMode = false;
    _resetCoach();
    final root = _solfegeRoot;
    final target = (root + stepSemi).clamp(_low, _high);
    final spec = _studioNoteSpec(target, duration: 1.1, timbre: 'voice', volume: 0.85);
    widget.onRunPreparedTrack(
      spec,
      label: 'Caching reference note…',
      interactiveTimbres: const ['voice'],
      beforePlay: () => MicPitchEngine.instance.suppressForMs(800),
    );
    _lane.tonicMidi = root;
    _lane.configureTargets([target], holdSec: 0.8);
    _meter.tonicMidi = root;
    _meter.setTargetMidi(target, instrumentId: instId);
    setState(() {
      _label = 'Target: ${MusicTheory.midiToFullName(target)} (${MusicTheory.midiToMovableSolfege(target, root)}) — '
          'sing and center the Pitch Meter!';
    });
  }

  Future<void> _openRangeFinder() async {
    if (_micOn) {
      setState(() => _micOn = false);
      widget.onToggleMic(instId, false);
    }
    final saved = await VocalRangeFinderDialog.show(context);
    if (!mounted || saved == null) return;
    _onVocalRangeChanged();
    setState(() {
      _label = 'My Range updated: ${MusicTheory.formatVocalRangeSummary(saved)} — sirens & solfège now fit your voice!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final pr = _pr;
    final calibrated = pr['calibrated'] == true;
    final root = _solfegeRoot;
    final rangeSummary = MusicTheory.formatVocalRangeSummary(pr, compact: true);
    return paneCard([
      flow([
        fitPill(StorybookPill(
          key: const ValueKey('studio_voice_range_pill'),
          text: calibrated ? 'My Range: $rangeSummary' : 'Preset: $rangeSummary',
          backgroundColor: calibrated ? UITheme.sageTint : UITheme.roseTint,
          textColor: calibrated ? UITheme.greenShadow : UITheme.roseShadow,
          fontSize: 12.5,
        )),
        StorybookSoftButton(
          key: const ValueKey('studio_test_range_btn'),
          label: calibrated ? 'Retest Range' : 'Test My Range',
          height: 36,
          fontSize: 13,
          radius: 999,
          tintBg: UITheme.roseTint,
          textColor: UITheme.roseShadow,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          onPressed: _openRangeFinder,
        ),
      ]),
      Text(
        _label,
        key: ValueKey('studio_info_$instId'),
        style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted),
      ),
      flow([
        micButton(
          active: _micOn,
          idleLabel: 'Start Live Singing Mic',
          fill: UITheme.purple,
          shadow: UITheme.purpleShadow,
          onPressed: _toggleMic,
        ),
        StorybookSoftButton(
          key: const ValueKey('studio_voice_free_tuner'),
          label: 'Free Tuner Mode',
          height: 44,
          tintBg: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          onPressed: _freeTunerMode,
        ),
        StorybookSoftButton(
          key: const ValueKey('studio_voice_siren'),
          label: 'Siren Glide Warm-Up',
          height: 44,
          tintBg: UITheme.roseTint,
          textColor: UITheme.roseShadow,
          onPressed: _siren,
        ),
        StorybookSoftButton(
          key: const ValueKey('studio_voice_anchor'),
          label: 'Key Anchor (Do-Mi-Sol-Do)',
          height: 44,
          tintBg: UITheme.goldTint,
          textColor: UITheme.yellowShadow,
          onPressed: _anchor,
        ),
      ]),
      // Singing ONLY: live rising/falling pitch lane + pitch meter (NO staff!).
      VocalPitchLaneWidget(controller: _lane, height: compact ? 154 : 164),
      PitchMeterWidget(controller: _meter, thinMode: compact),
      flow([
        for (var i = 0; i < scaleSteps.length; i++)
          if (root + scaleSteps[i] <= _high)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: StorybookButton(
                key: ValueKey('studio_voice_solf_${solfLabels[i]}'),
                label: solfLabels[i],
                fontSize: 14,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                fillColor: MusicTheory.midiToColor(root + scaleSteps[i]),
                shadowColor: UITheme.darken(MusicTheory.midiToColor(root + scaleSteps[i]), 0.2),
                onPressed: () => _solfege(scaleSteps[i]),
              ),
            ),
      ]),
    ]);
  }
}

// =============================================================================
// Generic pane for any custom registered module (obeys its notation mode)
// =============================================================================

class _GenericPane extends _StudioPane {
  const _GenericPane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_GenericPane> createState() => _GenericPaneState();
}

class _GenericPaneState extends _StudioPaneState<_GenericPane> {
  final VocalPitchLaneController _lane = VocalPitchLaneController();
  late final PitchMeterController _meter;
  late int _midi;
  bool _micOn = false;
  late List<int> _staffMidis;

  String get _mode => MusicTheory.getNotationMode(instId);

  @override
  void initState() {
    super.initState();
    final demo = widget.module.studioDemoNotes;
    _midi = demo.isEmpty ? 60 : demo.first;
    _staffMidis = [_midi];
    _meter = PitchMeterController(instrumentId: instId)..setTargetMidi(_midi, instrumentId: instId);
    _lane.configureTargets([_midi], holdSec: 0.8);
  }

  @override
  void dispose() {
    _lane.dispose();
    _meter.dispose();
    super.dispose();
  }

  @override
  void paneDeactivate() {
    if (_micOn) setState(() => _micOn = false);
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    if (_mode == MusicTheory.notationPitchBarOnly) _lane.feedPitch(info, 0.05);
    if (_mode != MusicTheory.notationStaffOnly) _meter.feedPitch(info);
  }

  @override
  Widget build(BuildContext context) {
    final mod = widget.module;
    return paneCard([
      infoLabel('${mod.displayName} Studio — tap notes below to hear & see '
          '${capitalizeFirst(mod.defaultClef)} notation, or turn on your mic!'),
      flow([
        micButton(
          active: _micOn,
          idleLabel: 'Start Live Mic',
          fill: mod.color,
          shadow: mod.accentColor,
          onPressed: () {
            setState(() => _micOn = !_micOn);
            widget.onToggleMic(instId, _micOn);
          },
        ),
      ]),
      if (_micOn)
        MicStatusPill(
          instrumentId: instId,
          preferFlats: mod.preferFlats,
          compact: compact,
          onlyWhenAttentionNeeded: _mode == MusicTheory.notationPitchBarOnly,
        ),
      if (_mode == MusicTheory.notationPitchBarOnly) ...[
        VocalPitchLaneWidget(controller: _lane, height: 172),
        PitchMeterWidget(controller: _meter, thinMode: compact),
      ] else ...[
        StaffWidget(
          midis: _staffMidis,
          clef: mod.defaultClef,
          colorNotes: AppState.instance.colorKeysEnabled,
          height: 120,
        ),
        if (_mode == MusicTheory.notationStaffAndThinPitch) PitchMeterWidget(controller: _meter, thinMode: true),
      ],
      flow([
        for (final m in mod.studioDemoNotes)
          StorybookButton(
            key: ValueKey('studio_${instId}_note_$m'),
            label: MusicTheory.midiToFullName(m),
            fontSize: 14,
            height: 42,
            fillColor: mod.color,
            shadowColor: mod.accentColor,
            onPressed: () {
              final spec = _studioNoteSpec(m, duration: 1.0, timbre: mod.timbre, volume: 0.9);
              widget.onRunPreparedTrack(spec, label: 'Caching note…', interactiveTimbres: [mod.timbre]);
              _meter.setTargetMidi(m, instrumentId: instId);
              _lane.configureTargets([m], holdSec: 0.8);
              setState(() {
                _midi = m;
                _staffMidis = [m];
              });
            },
          ),
      ]),
    ]);
  }
}

// =============================================================================
// Otamatone: Staff + THIN PitchMeter + Interactive Glissando OtamatoneWidget
// =============================================================================

class _OtamatonePane extends _StudioPane {
  const _OtamatonePane({
    super.key,
    required super.module,
    required super.width,
    required super.onToggleMic,
    required super.onRunPreparedTrack,
  });

  @override
  State<_OtamatonePane> createState() => _OtamatonePaneState();
}

class _OtamatonePaneState extends _StudioPaneState<_OtamatonePane> {
  late final PitchMeterController _meter;
  int _midi = 60;
  bool _micOn = false;
  double _liveMidi = -1.0;
  bool _liveDetected = false;
  List<int> _staffMidis = [60];
  String _info = 'Slide your finger along the Otamatone stem, squeeze its face for WAH!, '
      'or start the mic to tune a real Otamatone!';

  @override
  void initState() {
    super.initState();
    _meter = PitchMeterController(instrumentId: instId, toleranceCents: 26)
      ..setTargetMidi(_midi, instrumentId: instId);
  }

  @override
  void dispose() {
    _meter.dispose();
    super.dispose();
  }

  @override
  void paneActivate() {
    _meter.setTargetMidi(_midi, instrumentId: instId);
  }

  @override
  void paneDeactivate() {
    if (!_micOn && _liveMidi < 0) return;
    setState(() {
      _micOn = false;
      _liveMidi = -1.0;
      _liveDetected = false;
    });
  }

  @override
  void onMicPitch(Map<String, dynamic> info) {
    if (!_micOn) return;
    _meter.feedPitch(info);
    final det = info['detected'] == true;
    final mf = det ? ((info['midi_float'] as num?)?.toDouble() ?? -1.0) : -1.0;
    setState(() {
      _liveDetected = det;
      _liveMidi = mf;
      if (det && mf >= 0) _staffMidis = [mf.round()];
    });
  }

  @override
  Widget build(BuildContext context) {
    final mod = widget.module;
    return paneCard([
      if (!compact) infoLabel(_info),
      flow([
        micButton(
          active: _micOn,
          idleLabel: compact ? 'Live Mic' : 'Start Live Otamatone Mic',
          fill: mod.color,
          shadow: mod.accentColor,
          onPressed: () {
            setState(() => _micOn = !_micOn);
            widget.onToggleMic(instId, _micOn);
          },
        ),
      ]),
      if (_micOn) MicStatusPill(instrumentId: instId, compact: compact),
      staffPaperFrame(
        child: StaffWidget(
          midis: _staffMidis,
          clef: 'treble',
          colorNotes: AppState.instance.colorKeysEnabled,
          height: compact ? 92 : 112,
        ),
      ),
      PitchMeterWidget(controller: _meter, thinMode: true),
      OtamatoneWidget(
        key: const Key('studio_otamatone'),
        targetMidi: _midi,
        liveMidiFloat: _liveMidi,
        liveDetected: _liveDetected,
        height: compact ? 156 : 172,
        onNoteTapped: (m) {
          _meter.setTargetMidi(m, instrumentId: instId);
          setState(() {
            _midi = m;
            _staffMidis = [m];
            _info = 'Wah-Wah! Playing ${MusicTheory.midiToFullName(m)} (${MusicTheory.midiToSolfege(m)})';
          });
        },
      ),
    ]);
  }
}
