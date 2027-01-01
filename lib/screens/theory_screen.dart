// Dedicated Music Theory & Composition Hub (Melody Composer, World Cultural
// Scales, and Theory Path).
//
// Combines:
//  1. Melody Composer — Happy / Sad / Festive / Spooky / Free mood challenges, warm
//     parchment Scale Guide glow, Snap to Key, Play Melody (playhead sweep + backing
//     chords), Harmonize (diatonic auto-chords), Check My Melody
//     (`CompositionEvaluator.evaluate` feedback card with Mascot), Save My Song, and
//     "Practice in Songbook →" (`CompositionEvaluator.buildSongbookSong` → Songbook).
//  2. World Cultural Scales — 9 traditions (`MusicTheory.worldScales`) with story card,
//     Play Scale / Play Phrase, StaffWidget (hidden for Voice per the 3-Tier Notation
//     Policy), tappable scale notes, and the signature instrument diagram.
//  3. Theory Path — all Theory & Composition labs (`Curriculum.getTheoryAndCompositionUnits`).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/composition_evaluator.dart';
import '../data/curriculum.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/sheet_file_importer.dart';
import '../services/sheet_music_scanner.dart';
import '../state/app_state.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/melody_composer_widget.dart';
import '../widgets/otamatone_widget.dart';
import '../widgets/piano_widget.dart';
import '../widgets/song_picker_dialog.dart';
import '../widgets/staff_widget.dart';
import '../widgets/trumpet_valve_widget.dart';
import '../widgets/wind_fingering_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

class TheoryScreen extends StatefulWidget {
  const TheoryScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.initialSubtab = TheoryScreen.subtabCompose,
    this.showTrackTab = false,
    this.onCelebrationRequested,
    this.songbookSavePath,
  });

  static const String subtabCompose = 'compose';
  static const String subtabWorld = 'world';
  static const String subtabTrack = 'track';

  static const int numSteps = 8;
  static const int minBpm = 60;
  static const int maxBpm = 160;
  static const List<String> timbreCycle = [
    'piano',
    'guitar',
    'ukulele',
    'violin',
    'cello',
    'flute',
    'dizi',
    'trumpet',
    'voice',
    'otamatone',
  ];

  /// Distinct quick-pick pill labels so cultures with multiple scales
  /// (Japan, India) never render duplicate labels.
  static String worldPillLabel(String scaleId, Map<String, dynamic> ws) {
    switch (scaleId) {
      case 'japanese_hirajoshi':
        return 'Japan · Hirajoshi';
      case 'japanese_yo':
        return 'Japan · Yo';
      case 'indian_bhairav':
        return 'India · Bhairav';
      case 'indian_yaman':
        return 'India · Yaman';
      default:
        return '${ws['culture'] ?? scaleId}';
    }
  }

  /// Auto-shifts world-scale MIDI pitches upward by octaves when auditioning on
  /// Bamboo Dizi (`A4 = 69`..`A6 = 93`) so default `Chinese Gong` (`D4 = 62`)
  /// displays and plays cleanly in-range.
  static List<int> adjustWorldMidisForTimbre(List<int> midis, String timbre) {
    if (timbre != 'dizi' || midis.isEmpty) return List<int>.from(midis);
    final minM = midis.reduce(math.min);
    var shift = 0;
    while (minM + shift < 69 && minM + shift + 12 <= 81) {
      shift += 12;
    }
    if (shift == 0) return List<int>.from(midis);
    return [for (final m in midis) (m + shift).clamp(69, 93)];
  }

  /// Audition sound overrides for World Scales (`''` = the culture's signature instrument).
  static const List<List<String>> worldTimbreChoices = [
    ['', 'Sound: Signature'],
    ['dizi', 'Sound: Dizi'],
    ['flute', 'Sound: Flute'],
    ['guitar', 'Sound: Guitar'],
    ['trumpet', 'Sound: Trumpet'],
    ['piano', 'Sound: Piano'],
    ['otamatone', 'Sound: Otamatone'],
  ];

  final MulingoRouter router;
  final String initialSubtab;

  /// When `false` (default), hides the redundant `Theory Path` sub-tab because
  /// Theory Labs 1–5 live natively under the `Music Theory` instrument in
  /// `LearnPathScreen`. Pass `true` explicitly to expose the legacy 3rd tab.
  final bool showTrackTab;

  /// Confetti celebration hook when a composed melody passes or exports.
  final VoidCallback? onCelebrationRequested;

  /// Where composed songs are persisted (defaults to `SheetMusicScanner.importedPath`).
  final String? songbookSavePath;

  @override
  State<TheoryScreen> createState() => TheoryScreenState();
}

class TheoryScreenState extends State<TheoryScreen> {
  String _subtab = TheoryScreen.subtabCompose;
  String _mascotMood = 'thinking';

  // --- Composer state ---
  String _challengeId = 'happy';
  List<int> _steps = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
  String _timbre = 'piano';
  double _bpm = 112.0;
  bool _backingOn = true;
  int _octaveShift = 0;
  bool _snapToKey = true;
  bool _chromaticMode = false;
  bool _showScaleGlow = true;
  bool _tipExpanded = false;
  String _tipText = '';
  final TextEditingController _titleCtrl = TextEditingController();

  Timer? _playTimer;
  bool _playing = false;
  int _playStep = -1;
  double _playFallbackElapsedSec = 0.0;
  double _activePlayStepSec = 0.25;

  // Full-track pre-caching banner state
  bool _isPreparingAudio = false;
  int _audioPrepToken = 0;
  String _audioLoadLabel = 'Preparing audio…';
  double? _audioLoadProgress;
  String _audioLoadDetail = '';
  String _audioLoadPane = ''; // 'compose' | 'world'

  Map<String, dynamic>? _evalResult;
  List<String> _harmonyChords = const [];
  String _lastExportedSongId = '';
  String _exportMsg = '';
  List<Map<String, dynamic>> _savedComps = const [];

  // --- World Scales state ---
  String _worldScaleId = 'chinese_gong';
  String _worldTimbreOverride = '';
  int _worldTargetMidi = 62;
  final GlobalKey<PianoWidgetState> _worldPianoKey = GlobalKey<PianoWidgetState>();

  // --- Public read-only accessors (tests & shell) ---
  String get subtab => _subtab;
  String get challengeId => _challengeId;
  List<int> get steps => List<int>.unmodifiable(_steps);
  bool get snapToKey => _snapToKey;
  bool get chromaticMode => _chromaticMode;
  bool get showScaleGlow => _showScaleGlow;
  bool get isPlaying => _playing;
  bool get isPreparingAudio => _isPreparingAudio;
  int get playStep => _playStep;
  int get octaveShift => _octaveShift;
  double get bpm => _bpm;
  String get timbre => _timbre;
  List<String> get harmonyChords => List<String>.unmodifiable(_harmonyChords);
  Map<String, dynamic>? get lastEvaluation => _evalResult;
  String get lastExportedSongId => _lastExportedSongId;
  String get worldScaleId => _worldScaleId;
  int get worldTargetMidi => _worldTargetMidi;
  String get tipText => _tipText;

  @override
  void initState() {
    super.initState();
    _subtab = widget.initialSubtab;
    _applyChallenge('happy');
    _refreshSavedSongs();
    CompositionEvaluator.init().then((_) {
      if (mounted) setState(_refreshSavedSongs);
    });
    final midis = _worldMidis();
    if (midis.isNotEmpty) _worldTargetMidi = midis.first;
  }

  @override
  void dispose() {
    _audioPrepToken++;
    _playTimer?.cancel();
    _playTimer = null;
    AudioEngine.instance.stopTrack();
    _titleCtrl.dispose();
    super.dispose();
  }

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _isPreparingAudio;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _audioLoadPane = '';
    AudioEngine.instance.stopTrack();
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  // ===========================================================================
  // Navigation between sub-tabs
  // ===========================================================================

  void selectSubtab(String tabId) {
    stopPlayback();
    setState(() => _subtab = tabId);
  }

  /// Stops any active composer playback.
  void stopAll() => stopPlayback();

  // ===========================================================================
  // Composer logic
  // ===========================================================================

  Map<String, dynamic> get _challenge =>
      CompositionEvaluator.challenges[_challengeId] ?? CompositionEvaluator.challenges['happy']!;

  void _applyChallenge(String cid) {
    _challengeId = CompositionEvaluator.challenges.containsKey(cid) ? cid : 'happy';
    _bpm = ((_challenge['bpm'] as num?) ?? 108).toDouble();
    _tipText = 'Theory Guide: ${_challenge['theory_tip']}';
    _steps = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
    _evalResult = null;
    _harmonyChords = const [];
    _lastExportedSongId = '';
    _exportMsg = '';
  }

  void selectChallenge(String cid) {
    stopPlayback();
    setState(() => _applyChallenge(cid));
  }

  List<int> get _pcs => CompositionEvaluator.getScalePitchClasses(_challengeId);

  void setScaleGlow(bool enabled) => setState(() => _showScaleGlow = enabled);

  void setChromaticMode(bool enabled) {
    setState(() {
      _chromaticMode = enabled;
      if (!enabled) {
        _snapToKey = true;
        _showScaleGlow = true;
        _steps = MelodyComposerWidget.snapSteps(_steps, _pcs, octaveShift: _octaveShift);
      }
    });
  }

  void setSnapToKey(bool enabled) {
    setState(() {
      _snapToKey = enabled;
      if (enabled) {
        // Snapping is taught through the glow, so turning snap ON also lights the scale rows.
        _showScaleGlow = true;
        _steps = MelodyComposerWidget.snapSteps(_steps, _pcs, octaveShift: _octaveShift);
      } else {
        // Turning Snap to Key OFF switches to all 13 chromatic rows so out-of-key pitches can be placed.
        _chromaticMode = true;
      }
    });
  }

  void adjustBpm(int delta) {
    final next = (_bpm.round() + delta).clamp(TheoryScreen.minBpm, TheoryScreen.maxBpm).toDouble();
    if (next == _bpm) return;
    final wasPlaying = _playing;
    if (wasPlaying) stopPlayback();
    setState(() => _bpm = next);
    if (wasPlaying) togglePlay();
  }

  /// Replaces the melody (8 steps, -1 = rest). Applies Snap to Key when enabled.
  void setSteps(List<int> next) {
    final fixed = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
    for (int i = 0; i < math.min(fixed.length, next.length); i++) {
      fixed[i] = next[i];
    }
    setState(() {
      _steps = _snapToKey ? MelodyComposerWidget.snapSteps(fixed, _pcs, octaveShift: _octaveShift) : fixed;
      _harmonyChords = const [];
    });
  }

  String _scaleDisplayName() {
    switch (_challengeId) {
      case 'sad':
        return 'Sad C Minor';
      case 'spooky':
        return 'Spooky Harmonic Minor';
      case 'festive':
        return 'Festive C Major';
      case 'happy':
        return 'Happy C Major';
    }
    return 'C Major';
  }

  bool get _preferFlats => _challengeId == 'sad' || _challengeId == 'spooky';

  void _onSnapped(int from, int to) {
    setState(() {
      _tipText = 'Snapped ${MelodyComposerWidget.noteLabel(from, preferFlats: _preferFlats)} → '
          '${MelodyComposerWidget.noteLabel(to, preferFlats: _preferFlats)} so your melody stays in the '
          '${_scaleDisplayName()} scale!';
    });
  }

  void _applyStarter() {
    stopPlayback();
    final starter = (_challenge['starter'] as List?) ?? const [];
    final next = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
    for (int i = 0; i < math.min(next.length, starter.length); i++) {
      next[i] = (starter[i] as num).toInt();
    }
    setState(() {
      _steps = next;
      _harmonyChords = const [];
    });
  }

  void clearMelody() {
    stopPlayback();
    setState(() {
      _steps = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
      _harmonyChords = const [];
    });
  }

  void _cycleTimbre() {
    final idx = TheoryScreen.timbreCycle.indexOf(_timbre);
    setState(() => _timbre = TheoryScreen.timbreCycle[(idx + 1) % TheoryScreen.timbreCycle.length]);
    AudioEngine.instance.playNote(64 + _octaveShift, duration: 0.4, timbre: _timbre);
  }

  String get _octaveLabel {
    if (_octaveShift == 12) return 'Octave: High (C5–C6)';
    if (_octaveShift == -12) return 'Octave: Low (C3–C4)';
    return 'Octave: Mid (C4–C5)';
  }

  void _cycleOctave() {
    final prev = _octaveShift;
    final next = prev == 0 ? 12 : (prev == 12 ? -12 : 0);
    final delta = next - prev;
    setState(() {
      _octaveShift = next;
      _steps = [for (final m in _steps) m >= 0 ? m + delta : -1];
    });
    AudioEngine.instance.playNote(60 + _octaveShift, duration: 0.35, timbre: _timbre);
  }

  double get _stepSec => (60.0 / math.max(50.0, _bpm)) * 0.5;

  AudioTrackSpec _buildComposerTrackSpec() {
    final stepSec = _stepSec;
    final events = <AudioTrackEvent>[];
    final backing = (_challenge['backing'] as List?) ?? const [];
    final totalStepsSec = TheoryScreen.numSteps * stepSec;
    var maxEnd = totalStepsSec;

    for (var i = 0; i < TheoryScreen.numSteps; i++) {
      final t = i * stepSec;
      final m = _steps[i];
      if (m >= 21 && m <= 108) {
        final dur = stepSec * 1.15;
        events.add(AudioTrackEvent(
          startSec: t,
          durationSec: dur,
          midi: m,
          timbre: _timbre,
          volume: 0.9,
        ));
        maxEnd = math.max(maxEnd, t + dur + 0.12);
      }
      if (_backingOn && i % 2 == 0) {
        final chordIdx = i ~/ 2;
        List<int> chord = const [];
        if (chordIdx < backing.length) {
          chord = [for (final v in backing[chordIdx] as List) (v as num).toInt()];
        } else if (chordIdx < _harmonyChords.length) {
          chord = MusicTheory.chordSymbolToMidis(_harmonyChords[chordIdx], 3);
        }
        if (chord.isNotEmpty) {
          final dur = stepSec * 2.1;
          final vel = 0.72 / math.max(1.0, math.sqrt(chord.length) * 0.65);
          for (var j = 0; j < chord.length; j++) {
            final cm = chord[j];
            if (cm >= 21 && cm <= 108) {
              events.add(AudioTrackEvent(
                startSec: t + j * 0.015,
                durationSec: dur,
                midi: cm,
                timbre: 'piano',
                volume: vel,
              ));
            }
          }
          maxEnd = math.max(maxEnd, t + dur + 0.12);
        }
      }
    }
    return AudioTrackSpec(
      events: events,
      durationSec: math.max(0.25, maxEnd),
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  void _prepareAndLaunchTrack({
    required AudioTrackSpec spec,
    required String label,
    required String pane,
    required Iterable<String> interactiveTimbres,
    required VoidCallback onReady,
  }) {
    final engine = AudioEngine.instance;
    if (engine.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      onReady();
      return;
    }
    final token = ++_audioPrepToken;
    _playTimer?.cancel();
    _playTimer = null;
    engine.stopTrack();
    setState(() {
      _playing = false;
      _playStep = -1;
      _isPreparingAudio = true;
      _audioLoadLabel = label;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
      _audioLoadPane = pane;
    });
    unawaited(_finishPrepareTrack(
      spec: spec,
      token: token,
      interactiveTimbres: interactiveTimbres,
      onReady: onReady,
    ));
  }

  Future<void> _finishPrepareTrack({
    required AudioTrackSpec spec,
    required int token,
    required Iterable<String> interactiveTimbres,
    required VoidCallback onReady,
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
      _audioLoadPane = '';
    });
    if (!ok) return;
    onReady();
  }

  void togglePlay() {
    if (_playing || (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabCompose)) {
      stopPlayback();
      return;
    }
    final spec = _buildComposerTrackSpec();
    final stepSec = _stepSec;
    final timbres = <String>{_timbre, if (_backingOn) 'piano'};
    _prepareAndLaunchTrack(
      spec: spec,
      label: 'Caching melody…',
      pane: TheoryScreen.subtabCompose,
      interactiveTimbres: timbres,
      onReady: () => _startComposerPlayback(spec, stepSec),
    );
  }

  void _startComposerPlayback(AudioTrackSpec spec, double stepSec) {
    _playTimer?.cancel();
    _playFallbackElapsedSec = 0.0;
    _activePlayStepSec = stepSec;
    unawaited(AudioEngine.instance.playPreparedTrack(spec));
    final audioSec0 = AudioEngine.instance.activeTrackPositionSec ?? 0.0;
    final visualSec0 = audioSec0 - AudioEngine.instance.outputLatencySec;
    final initialStep = visualSec0 >= -1e-4 ? 0 : -1;
    setState(() {
      _playing = true;
      _playStep = initialStep;
    });
    _playTimer = Timer.periodic(const Duration(milliseconds: 25), (_) => _tickComposerVisual());
  }

  void _tickComposerVisual() {
    if (!mounted || !_playing) return;
    _playFallbackElapsedSec += 0.025;
    final audioSec = AudioEngine.instance.activeTrackPositionSec ?? _playFallbackElapsedSec;
    final visualSec = audioSec - AudioEngine.instance.outputLatencySec;
    final totalSec = TheoryScreen.numSteps * _activePlayStepSec;
    if (visualSec >= totalSec) {
      stopPlayback();
      return;
    }
    final nextStep =
        visualSec < 0.0 ? -1 : (visualSec / _activePlayStepSec).floor().clamp(0, TheoryScreen.numSteps - 1);
    if (nextStep != _playStep) {
      setState(() => _playStep = nextStep);
    }
  }

  void stopPlayback() {
    _audioPrepToken++;
    _playTimer?.cancel();
    _playTimer = null;
    AudioEngine.instance.stopTrack();
    final changed = _playing || _playStep != -1 || _isPreparingAudio;
    _playing = false;
    _playStep = -1;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    _audioLoadPane = '';
    if (changed && mounted) setState(() {});
  }

  /// Diatonic auto-harmony (`CompositionEvaluator.harmonizeSteps`) — shows & plays the chords.
  void harmonize() {
    if (!_steps.any((m) => m >= 0)) {
      AudioEngine.instance.playSfx('wrong');
      setState(() {
        _harmonyChords = const [];
        _tipText = 'Place a few notes on the grid first — then Harmonize adds matching chords!';
      });
      return;
    }
    stopPlayback();
    final keySig = CompositionEvaluator.detectKeySignature(_steps, _challengeId);
    final chords = CompositionEvaluator.harmonizeSteps(_steps, _challengeId, keySig);
    setState(() => _harmonyChords = chords);
    final events = <AudioTrackEvent>[];
    var maxEnd = 0.5;
    for (var i = 0; i < chords.length; i++) {
      final midis = MusicTheory.chordSymbolToMidis(chords[i], 3);
      final start = i * 0.7;
      for (final m in midis) {
        if (m >= 21 && m <= 108) {
          events.add(AudioTrackEvent(
            startSec: start,
            durationSec: 0.9,
            midi: m,
            timbre: 'piano',
            volume: 0.5,
          ));
        }
      }
      maxEnd = math.max(maxEnd, start + 0.95);
    }
    if (events.isEmpty) return;
    final spec = AudioTrackSpec(
      events: events,
      durationSec: maxEnd,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
    _prepareAndLaunchTrack(
      spec: spec,
      label: 'Caching harmony chords…',
      pane: TheoryScreen.subtabCompose,
      interactiveTimbres: const ['piano'],
      onReady: () => unawaited(AudioEngine.instance.playPreparedTrack(spec)),
    );
  }

  void checkMelody() {
    final norm = [for (final m in _steps) m >= 0 ? m - _octaveShift : -1];
    final res = CompositionEvaluator.evaluate(norm, _challengeId);
    final passed = res['passed'] == true;
    if (passed && !_playing) togglePlay();
    _onEvaluated(res);
  }

  void _onEvaluated(Map<String, dynamic> res) {
    final passed = res['passed'] == true;
    if (passed) {
      AudioEngine.instance.playSfx('correct');
      widget.onCelebrationRequested?.call();
      AppState.instance.recordSessionComplete(
        sessionId: 'compose_$_challengeId',
        isDailyPitch: false,
        accuracy: 1.0,
        xpEarned: 40,
        gemsEarned: 15,
        instrumentUsed: AppState.instance.activeInstrument,
      );
    } else {
      AudioEngine.instance.playSfx('wrong');
    }
    setState(() {
      _evalResult = res;
      _mascotMood = passed ? 'excited' : 'thinking';
      _exportMsg = '';
      _lastExportedSongId = '';
    });
  }

  Future<void> saveSong() async {
    final title = _titleCtrl.text;
    _titleCtrl.clear();
    await CompositionEvaluator.saveCompositionAsync(title, _challengeId, List<int>.of(_steps), _timbre, _bpm);
    AudioEngine.instance.playSfx('correct');
    if (mounted) setState(_refreshSavedSongs);
  }

  /// Builds the playable Songbook song dict for the current melody (`{}` when empty).
  Map<String, dynamic> buildPlayableSongDict() =>
      CompositionEvaluator.buildSongbookSong(_titleCtrl.text, _steps, _challengeId, _bpm.round());

  /// "Practice in Songbook →": persists the composed melody (keeping key, chords & rests)
  /// into imported_songs.json and opens it in the Songbook via the router.
  Future<String> practiceInSongbook() async {
    stopPlayback();
    final song = buildPlayableSongDict();
    if (song.isEmpty) {
      AudioEngine.instance.playSfx('wrong');
      setState(() => _tipText = 'Place a few notes on the grid first — then practice your song in the Songbook!');
      return '';
    }
    _titleCtrl.clear();
    AudioEngine.instance.playSfx('correct');
    String? path = widget.songbookSavePath;
    if (path == null) {
      await SheetMusicScanner.ensureStorageDir();
      path = SheetMusicScanner.importedPath;
    }
    Map<String, dynamic> saved = song;
    try {
      saved = SheetFileImporter.saveToSongbook(song, path);
    } catch (_) {
      saved = song;
    }
    final sid = '${saved['id'] ?? song['id'] ?? ''}';
    if (sid.isEmpty || !mounted) return sid;
    final keyLabel =
        '${MusicTheory.getKeySignatureInfo('${saved['key_signature'] ?? song['key_signature'] ?? 'C'}')['label'] ?? 'C Major'}';
    final chordTxt = [for (final c in (song['chords'] as List? ?? const [])) '$c'].join(' – ');
    setState(() {
      _lastExportedSongId = sid;
      _evalResult = null;
      _mascotMood = 'excited';
      _exportMsg = '"${saved['title'] ?? song['title'] ?? 'My Song'}" is ready in $keyLabel with auto chords '
          '($chordTxt) — play it on any instrument, in Page View, or with Two-Hand Piano!';
    });
    widget.onCelebrationRequested?.call();
    widget.router.openSongbookSong(sid);
    return sid;
  }

  void _refreshSavedSongs() {
    _savedComps = CompositionEvaluator.listCompositions();
  }

  void loadSavedComposition(Map<String, dynamic> comp, {bool autoPlay = true}) {
    stopPlayback();
    final saved = (comp['steps'] as List?) ?? const [];
    final next = MelodyComposerWidget.emptySteps(TheoryScreen.numSteps);
    for (int i = 0; i < math.min(next.length, saved.length); i++) {
      next[i] = (saved[i] as num).toInt();
    }
    setState(() {
      final mood = '${comp['mood'] ?? 'free'}';
      if (CompositionEvaluator.challenges.containsKey(mood)) _challengeId = mood;
      _bpm = ((comp['bpm'] as num?) ?? 108).toDouble();
      _timbre = '${comp['timbre'] ?? 'piano'}';
      _steps = next;
      _harmonyChords = const [];
    });
    if (autoPlay) togglePlay();
  }

  // ===========================================================================
  // World Scales logic
  // ===========================================================================

  Map<String, dynamic> get _worldScale =>
      MusicTheory.worldScales[_worldScaleId] ?? MusicTheory.worldScales['chinese_gong']!;

  List<int> _worldMidis({String? scaleId, bool includeDescending = false}) {
    final sid = scaleId ?? _worldScaleId;
    final raw = MusicTheory.getWorldScaleMidis(sid, includeDescending: includeDescending);
    return TheoryScreen.adjustWorldMidisForTimbre(raw, _worldTimbre(scaleId: sid));
  }

  String _worldTimbre({String? scaleId}) {
    if (_worldTimbreOverride.isNotEmpty) return _worldTimbreOverride;
    final ws = scaleId != null ? (MusicTheory.worldScales[scaleId] ?? _worldScale) : _worldScale;
    final sig = '${ws['signature_inst'] ?? MusicTheory.instrumentFlute}';
    return InstrumentRegistry.getModuleOrNull(sig)?.timbre ?? sig;
  }

  void selectWorldScale(String scaleId) {
    if (!MusicTheory.worldScales.containsKey(scaleId)) return;
    _cancelAudioPrep(notify: false);
    setState(() {
      _worldScaleId = scaleId;
      final midis = _worldMidis(scaleId: scaleId);
      if (midis.isNotEmpty) _worldTargetMidi = midis.first;
    });
    if (AudioEngine.instance.isAvailable) {
      unawaited(AudioEngine.instance.preparePlayback(timbres: [_worldTimbre(scaleId: scaleId)]));
    }
  }

  void setWorldTimbreOverride(String timbreId) {
    _cancelAudioPrep(notify: false);
    setState(() {
      _worldTimbreOverride = timbreId;
      final midis = _worldMidis();
      if (midis.isNotEmpty && !midis.contains(_worldTargetMidi)) {
        _worldTargetMidi = midis.first;
      }
    });
    if (AudioEngine.instance.isAvailable) {
      unawaited(AudioEngine.instance.preparePlayback(timbres: [_worldTimbre()]));
    }
  }

  Future<void> _openWorldPicker() async {
    final res = await SongPickerDialog.showWorldScales(context, _worldScaleId);
    if (!mounted) return;
    if (res is String && res.isNotEmpty) selectWorldScale(res);
  }

  AudioTrackSpec _buildWorldMelodySpec(
    List<int> midis, {
    required double stepSec,
    required double noteDuration,
    required String timbre,
  }) {
    final events = <AudioTrackEvent>[];
    var maxEnd = 0.5;
    for (var i = 0; i < midis.length; i++) {
      final m = midis[i];
      if (m >= 21 && m <= 108) {
        final start = i * stepSec;
        events.add(AudioTrackEvent(
          startSec: start,
          durationSec: noteDuration,
          midi: m,
          timbre: timbre,
          volume: 0.85,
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

  void playWorldScale() {
    final timbre = _worldTimbre();
    final midis = _worldMidis(includeDescending: true);
    final spec = _buildWorldMelodySpec(midis, stepSec: 0.34, noteDuration: 0.32, timbre: timbre);
    _prepareAndLaunchTrack(
      spec: spec,
      label: 'Caching ${capitalizeFirst(timbre)} scale…',
      pane: TheoryScreen.subtabWorld,
      interactiveTimbres: [timbre],
      onReady: () => unawaited(AudioEngine.instance.playPreparedTrack(spec)),
    );
  }

  void playWorldPhrase() {
    final timbre = _worldTimbre();
    final rawMel = [for (final v in (_worldScale['sample_melody'] as List? ?? const [])) (v as num).toInt()];
    final mel = TheoryScreen.adjustWorldMidisForTimbre(rawMel, timbre);
    final spec = _buildWorldMelodySpec(mel, stepSec: 0.38, noteDuration: 0.36, timbre: timbre);
    _prepareAndLaunchTrack(
      spec: spec,
      label: 'Caching ${capitalizeFirst(timbre)} phrase…',
      pane: TheoryScreen.subtabWorld,
      interactiveTimbres: [timbre],
      onReady: () => unawaited(AudioEngine.instance.playPreparedTrack(spec)),
    );
  }

  void tapWorldNote(int midi) {
    AudioEngine.instance.playNote(midi, duration: 0.75, timbre: _worldTimbre(), volume: 0.9);
    setState(() => _worldTargetMidi = midi);
    _worldPianoKey.currentState?.flashNote(midi);
  }

  void _startWorldQuiz() {
    final lesson = Curriculum.findLesson('world_ear_explorer', AppState.instance.activeInstrument);
    if (lesson.isNotEmpty) widget.router.startLesson(lesson);
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double fullW = constraints.maxWidth.isFinite ? constraints.maxWidth : 1280.0;
      final double hPad = fullW < 560 ? 10 : 16;
      final double w = math.min(UITheme.maxContentWidth, fullW - hPad * 2);
      return SingleChildScrollView(
        key: const Key('theory_scroll'),
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0.0, w)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(w),
                const SizedBox(height: 10),
                if (_subtab == TheoryScreen.subtabCompose) _buildComposerPane(w),
                if (_subtab == TheoryScreen.subtabWorld) _buildWorldPane(w),
                if (_subtab == TheoryScreen.subtabTrack) _buildPathPane(w),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildHeader(double w) {
    final bool stack = w < 720;
    final bool showMascot = w >= 560;
    final double mSz = w < 720 ? 44 : 54;
    final titleBlock = Row(
      children: [
        if (showMascot) ...[
          MascotWidget(companionId: 'bramble', mood: _mascotMood, size: mSz),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                  widget.showTrackTab
                      ? 'Music Theory & Song Composition'
                      : 'Melody Composer & World Scales',
                  style: UITheme.displayStyle(size: w < 560 ? 18 : 20),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                  widget.showTrackTab
                      ? 'Learn how music works — compose Happy, Sad, Festive, or Spooky melodies!'
                      : 'Compose Happy, Sad, Festive, or Spooky melodies and explore 9 cultural scales!',
                  style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted)),
            ],
          ),
        ),
      ],
    );

    final bool mobile = w < 560;
    final tabs = <List<Object>>[
      [TheoryScreen.subtabCompose, mobile ? 'Compose' : 'Melody Composer', UITheme.purple],
      [
        TheoryScreen.subtabWorld,
        (mobile && widget.showTrackTab) ? 'World' : 'World Scales',
        UITheme.red,
      ],
      if (widget.showTrackTab)
        [TheoryScreen.subtabTrack, mobile ? 'Theory' : 'Theory Path', UITheme.teal],
    ];
    Widget seg(List<Object> t, {bool expand = false}) => StorybookSegmentedButton(
          key: Key('theory_subtab_${t[0]}'),
          label: t[1] as String,
          active: _subtab == t[0],
          accent: t[2] as Color,
          fontSize: w < 560 ? 14 : 13,
          height: w < 560 ? 46 : 38,
          expand: expand,
          onPressed: () => selectSubtab(t[0] as String),
        );

    if (!stack) {
      return Row(
        children: [
          Expanded(child: titleBlock),
          const SizedBox(width: 10),
          for (int i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            seg(tabs[i]),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titleBlock,
        const SizedBox(height: 8),
        Row(
          children: [
            for (int i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: seg(tabs[i], expand: true)),
            ],
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Composer pane
  // ---------------------------------------------------------------------------

  Widget _buildComposerPane(double w) {
    final bool compact = w < 640;
    final bool singleRowTransport = w >= 920;
    final ch = _challenge;
    final placed = [for (final m in _steps) if (m >= 0) m];

    Widget challengeBtn(String cid) => StorybookSegmentedButton(
          key: Key('theory_challenge_$cid'),
          label: cid == 'free' ? 'Free Songwriter' : '${capitalizeFirst(cid)} Melody',
          active: cid == _challengeId,
          accent: (CompositionEvaluator.challenges[cid]!['accent'] as Color?) ?? UITheme.yellow,
          fontSize: 13,
          height: compact ? 40 : 36,
          onPressed: () => selectChallenge(cid),
        );

    final Widget challengePills = compact
        ? SingleChildScrollView(
            key: const Key('theory_challenge_strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < CompositionEvaluator.challengeOrder.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  challengeBtn(CompositionEvaluator.challengeOrder[i]),
                ],
              ],
            ),
          )
        : Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final cid in CompositionEvaluator.challengeOrder) challengeBtn(cid)],
          );

    final guidePills = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        StorybookSoftButton(
          key: const Key('composer_guide_btn'),
          label: _showScaleGlow ? 'Scale Guide: ON' : 'Scale Guide: OFF',
          tintBg: _showScaleGlow ? UITheme.goldTint : UITheme.bgSubtle,
          textColor: _showScaleGlow ? UITheme.yellowShadow : UITheme.textMuted,
          fontSize: 13,
          radius: 999,
          height: compact ? 36 : 38,
          onPressed: () => setScaleGlow(!_showScaleGlow),
        ),
        StorybookSoftButton(
          key: const Key('composer_snap_btn'),
          label: _snapToKey ? 'Snap to Key: ON' : 'Snap to Key: OFF',
          tintBg: _snapToKey ? UITheme.sageTint : UITheme.bgSubtle,
          textColor: _snapToKey ? UITheme.greenShadow : UITheme.textMuted,
          fontSize: 13,
          radius: 999,
          height: compact ? 36 : 38,
          onPressed: () => setSnapToKey(!_snapToKey),
        ),
        StorybookSoftButton(
          key: const Key('composer_chromatic_btn'),
          label: _chromaticMode ? 'Chromatic: ON' : 'Chromatic',
          tintBg: _chromaticMode ? UITheme.purpleTint : UITheme.bgSubtle,
          textColor: _chromaticMode ? UITheme.purpleShadow : UITheme.textMuted,
          fontSize: 13,
          radius: 999,
          height: compact ? 36 : 38,
          onPressed: () => setChromaticMode(!_chromaticMode),
        ),
      ],
    );

    final Widget tip = compact
        ? InkWell(
            key: const Key('composer_tip_toggle'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _tipExpanded = !_tipExpanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: UITheme.bgSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: UITheme.borderHairline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _tipText,
                      key: const Key('composer_tip'),
                      maxLines: _tipExpanded ? 4 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted, height: 1.3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _tipExpanded ? '▴' : '▾',
                    style: UITheme.bodyBoldStyle(size: 13, color: UITheme.textMuted),
                  ),
                ],
              ),
            ),
          )
        : Text(_tipText,
            key: const Key('composer_tip'),
            style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted, height: 1.35));

    final double tBtnH = singleRowTransport ? 40.0 : 44.0;
    final double tFs = singleRowTransport ? 13.0 : 14.0;
    final EdgeInsets tPad = singleRowTransport
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
        : const EdgeInsets.symmetric(horizontal: 14, vertical: 9);

    final bpmStepper = Container(
      key: const Key('composer_bpm_stepper'),
      height: tBtnH,
      decoration: BoxDecoration(
        color: UITheme.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UITheme.borderSoft, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: const Key('composer_bpm_minus'),
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
            onTap: () => adjustBpm(-8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Text('−', style: UITheme.displayStyle(size: 16, color: UITheme.textDark)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '${_bpm.round()} BPM',
              key: const Key('composer_bpm_label'),
              style: UITheme.displayStyle(size: 12.5, color: UITheme.textDark),
            ),
          ),
          InkWell(
            key: const Key('composer_bpm_plus'),
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
            onTap: () => adjustBpm(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Text('+', style: UITheme.displayStyle(size: 16, color: UITheme.textDark)),
            ),
          ),
        ],
      ),
    );

    final transportItems = <Widget>[
      StorybookButton(
        key: const Key('composer_play_btn'),
        label: (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabCompose)
            ? 'Loading…'
            : (_playing ? 'STOP' : 'PLAY MELODY'),
        fillColor: (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabCompose)
            ? UITheme.orange
            : (_playing ? UITheme.red : UITheme.blue),
        shadowColor: (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabCompose)
            ? UITheme.orangeShadow
            : (_playing ? UITheme.redShadow : UITheme.blueShadow),
        fontSize: singleRowTransport ? 13.5 : 15,
        height: tBtnH,
        padding: singleRowTransport
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        onPressed: togglePlay,
      ),
      StorybookOutlineButton(
        key: const Key('composer_timbre_btn'),
        label: 'Sound: ${capitalizeFirst(_timbre)}',
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: _cycleTimbre,
      ),
      StorybookOutlineButton(
        key: const Key('composer_octave_btn'),
        label: singleRowTransport
            ? (_octaveShift == 12 ? 'Oct: High' : (_octaveShift == -12 ? 'Oct: Low' : 'Oct: Mid'))
            : _octaveLabel,
        borderColor: UITheme.teal,
        textColor: UITheme.tealShadow,
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: _cycleOctave,
      ),
      bpmStepper,
      StorybookOutlineButton(
        key: const Key('composer_chords_btn'),
        label: _backingOn ? 'Chords: ON' : 'Chords: OFF',
        borderColor: UITheme.purple,
        textColor: UITheme.purpleShadow,
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: () => setState(() => _backingOn = !_backingOn),
      ),
      StorybookOutlineButton(
        key: const Key('composer_harmonize_btn'),
        label: 'Harmonize',
        borderColor: UITheme.rose,
        textColor: UITheme.roseShadow,
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: harmonize,
      ),
      StorybookOutlineButton(
        key: const Key('composer_starter_btn'),
        label: singleRowTransport ? 'Starter' : 'Starter Idea',
        borderColor: UITheme.orange,
        textColor: UITheme.orangeShadow,
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: _applyStarter,
      ),
      StorybookOutlineButton(
        key: const Key('composer_clear_btn'),
        label: 'Clear',
        textColor: UITheme.textMuted,
        fontSize: tFs,
        height: tBtnH,
        padding: tPad,
        onPressed: clearMelody,
      ),
      StorybookButton(
        key: const Key('composer_check_btn'),
        label: singleRowTransport ? 'CHECK MELODY!' : 'CHECK MY MELODY!',
        fillColor: UITheme.green,
        shadowColor: UITheme.greenShadow,
        fontSize: singleRowTransport ? 13.5 : 15,
        height: singleRowTransport ? tBtnH : 46,
        padding: singleRowTransport
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        onPressed: checkMelody,
      ),
    ];

    final Widget transport = singleRowTransport
        ? Center(
            key: const Key('composer_transport_row'),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < transportItems.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    transportItems[i],
                  ],
                ],
              ),
            ),
          )
        : Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: transportItems,
          );

    final titleField = SizedBox(
      height: 44,
      child: TextField(
        key: const Key('composer_title_input'),
        controller: _titleCtrl,
        textAlignVertical: TextAlignVertical.center,
        style: UITheme.bodyStyle(size: 14),
        cursorColor: UITheme.textDark,
        decoration: InputDecoration(
          hintText: 'Name your original song...',
          hintStyle: UITheme.bodyStyle(size: 14, color: UITheme.textMuted),
          filled: true,
          fillColor: UITheme.bgSubtle,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: UITheme.borderSoft),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: UITheme.purple, width: 1.5),
          ),
        ),
      ),
    );
    final saveBtn = StorybookButton(
      key: const Key('composer_save_btn'),
      label: 'Save My Song',
      fillColor: UITheme.purple,
      shadowColor: UITheme.purpleShadow,
      fontSize: 14,
      height: 44,
      expand: compact,
      onPressed: saveSong,
    );
    final songbookBtn = StorybookButton(
      key: const Key('composer_songbook_btn'),
      label: 'Practice in Songbook →',
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: 14,
      height: 44,
      expand: compact,
      onPressed: practiceInSongbook,
    );
    final saveRow = compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleField,
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: saveBtn),
                const SizedBox(width: 8),
                Expanded(child: songbookBtn),
              ]),
            ],
          )
        : Row(children: [
            Expanded(child: titleField),
            const SizedBox(width: 8),
            saveBtn,
            const SizedBox(width: 8),
            songbookBtn,
          ]);

    final card = StorybookCard(
      key: const Key('composer_card'),
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${ch['title']}', key: const Key('composer_challenge_title'), style: UITheme.displayStyle(size: 18)),
          const SizedBox(height: 1),
          Text('${ch['subtitle']}', style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted)),
          const SizedBox(height: 8),
          if (compact) ...[tip, const SizedBox(height: 6), guidePills]
          else
            Row(children: [Expanded(child: tip), const SizedBox(width: 8), guidePills]),
          const SizedBox(height: 6),
          staffPaperFrame(
            child: StaffWidget(
              key: const Key('composer_staff'),
              midis: placed,
              clef: _octaveShift < 0 ? 'bass' : 'treble',
              preferFlats: _preferFlats,
              colorNotes: true,
              height: 84,
            ),
          ),
          const SizedBox(height: 6),
          MelodyComposerWidget(
            key: const Key('composer_grid'),
            steps: _steps,
            challengeId: _challengeId,
            diatonicOnly: !_chromaticMode,
            snapToScale: _snapToKey,
            showScaleGlow: _showScaleGlow,
            octaveShift: _octaveShift,
            playheadStep: _playStep,
            height: w < 560 ? 264.0 : 278.0,
            onStepsChanged: (next) => setState(() {
              _steps = next;
              _harmonyChords = const [];
            }),
            onNoteAudition: (m) => AudioEngine.instance.playNote(m, duration: 0.5, timbre: _timbre, volume: 0.9),
            onSnapped: _onSnapped,
          ),
          const SizedBox(height: 10),
          if (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabCompose) ...[
            Center(
              child: audioLoadingBanner(
                label: _audioLoadLabel,
                progress: _audioLoadProgress,
                detail: _audioLoadDetail,
                onCancel: _cancelAudioPrep,
                compact: w < 560,
              ),
            ),
            const SizedBox(height: 8),
          ],
          transport,
          if (_harmonyChords.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildHarmonyStrip(),
          ],
          const SizedBox(height: 10),
          saveRow,
          if (_evalResult != null) ...[
            const SizedBox(height: 10),
            _buildEvalCard(_evalResult!, compact),
          ],
          if (_lastExportedSongId.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildExportCard(compact),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        challengePills,
        const SizedBox(height: 8),
        card,
        const SizedBox(height: 8),
        _buildSavedShelf(),
      ],
    );
  }

  Widget _buildHarmonyStrip() {
    return Container(
      key: const Key('composer_harmony_strip'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: UITheme.roseTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.lighten(UITheme.rose, 0.45)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Auto Harmony:', style: UITheme.bodyBoldStyle(size: 13, color: UITheme.roseShadow)),
          for (final c in _harmonyChords)
            StorybookPill(text: c, backgroundColor: UITheme.rose, fontSize: 13),
        ],
      ),
    );
  }

  Widget _buildEvalCard(Map<String, dynamic> res, bool compact) {
    final passed = res['passed'] == true;
    final accent = passed ? UITheme.green : UITheme.orange;
    final titleCol = passed ? UITheme.greenShadow : UITheme.orangeShadow;
    final headline = '${res['headline'] ?? ''}${passed ? ' (+40 XP!)' : ''}';
    return Container(
      key: const Key('theory_eval_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: passed ? const Color(0xFFEBF4EC) : const Color(0xFFFFF5E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MascotWidget(companionId: 'bramble', mood: passed ? 'excited' : 'thinking', size: compact ? 40 : 48),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline, style: UITheme.displayStyle(size: 17, color: titleCol)),
                const SizedBox(height: 4),
                Text('${res['feedback'] ?? ''}', style: UITheme.bodyStyle(size: 13, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportCard(bool compact) {
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Saved to Songbook → My Sheet Photos!', style: UITheme.displayStyle(size: 16, color: UITheme.greenShadow)),
        const SizedBox(height: 2),
        Text(_exportMsg, style: UITheme.bodyStyle(size: 13, height: 1.35)),
      ],
    );
    final openBtn = StorybookButton(
      key: const Key('theory_export_open_btn'),
      label: 'Open in Songbook →',
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: 14,
      height: 44,
      expand: compact,
      onPressed: () {
        if (_lastExportedSongId.isNotEmpty) widget.router.openSongbookSong(_lastExportedSongId);
      },
    );
    return Container(
      key: const Key('theory_export_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: UITheme.sageTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.green, width: 2),
      ),
      child: compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 8), openBtn])
          : Row(children: [Expanded(child: info), const SizedBox(width: 10), openBtn]),
    );
  }

  Widget _buildSavedShelf() {
    return StorybookCard(
      key: const Key('composer_saved_shelf'),
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('My Saved Compositions (tap to load & play):', style: UITheme.displayStyle(size: 15)),
          const SizedBox(height: 6),
          if (_savedComps.isEmpty)
            Text('No saved songs yet — compose a melody above and click Save My Song!',
                key: const Key('composer_saved_empty'), style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (int i = 0; i < _savedComps.length; i++)
                  StorybookSoftButton(
                    key: Key('composer_saved_$i'),
                    label: '${_savedComps[i]['title'] ?? 'Song'} (${capitalizeFirst('${_savedComps[i]['mood'] ?? 'free'}')})',
                    tintBg: UITheme.purpleTint,
                    textColor: UITheme.purpleShadow,
                    fontSize: 13,
                    height: 40,
                    onPressed: () => loadSavedComposition(_savedComps[i]),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // World Scales pane
  // ---------------------------------------------------------------------------

  Widget _buildWorldPane(double w) {
    final ws = _worldScale;
    final Color col = (ws['color'] as Color?) ?? UITheme.red;
    final tim = _worldTimbre();
    final midis = _worldMidis();
    final bool stackHdr = w < 720;
    final bool stackStory = w < 640;
    final bool isVoice = AppState.instance.activeInstrument == MusicTheory.instrumentVoice;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${ws['culture']}  —  ${ws['name']}',
            key: const Key('world_title'), style: UITheme.displayStyle(size: w < 560 ? 17 : 19)),
        const SizedBox(height: 2),
        Text('Scale Pattern: ${ws['formula']}   |   Sound: ${capitalizeFirst(tim)}',
            style: UITheme.bodyStyle(size: 13, color: UITheme.orangeShadow)),
      ],
    );

    final actions = Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: stackHdr ? WrapAlignment.start : WrapAlignment.end,
      children: [
        StorybookButton(
          key: const Key('world_choose_btn'),
          label: 'Choose Cultural Scale (${MusicTheory.worldScales.length}) ▾',
          fillColor: UITheme.red,
          shadowColor: UITheme.redShadow,
          fontSize: 13,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          onPressed: _openWorldPicker,
        ),
        StorybookSoftButton(
          key: const Key('world_play_scale_btn'),
          label: 'Play Scale',
          tintBg: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: 13,
          height: 40,
          onPressed: playWorldScale,
        ),
        StorybookButton(
          key: const Key('world_play_phrase_btn'),
          label: 'Play Phrase',
          fillColor: UITheme.green,
          shadowColor: UITheme.greenShadow,
          fontSize: 13,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          onPressed: playWorldPhrase,
        ),
        StorybookSoftButton(
          key: const Key('world_quiz_btn'),
          label: 'World Ear Quiz!',
          tintBg: UITheme.purpleTint,
          textColor: UITheme.purpleShadow,
          fontSize: 13,
          height: 40,
          onPressed: _startWorldQuiz,
        ),
      ],
    );

    final quickPills = SingleChildScrollView(
      key: const Key('world_quick_pills'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in MusicTheory.worldScales.entries) ...[
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: StorybookSegmentedButton(
                key: Key('world_pill_${entry.key}'),
                label: TheoryScreen.worldPillLabel(entry.key, entry.value),
                active: entry.key == _worldScaleId,
                accent: (entry.value['color'] as Color?) ?? UITheme.red,
                fontSize: 13,
                height: w < 560 ? 40 : 34,
                onPressed: () => selectWorldScale(entry.key),
              ),
            ),
          ],
        ],
      ),
    );

    final soundDropdown = StorybookDropdown<String>(
      key: const Key('world_sound_dropdown'),
      value: _worldTimbreOverride,
      height: 40,
      fontSize: 13,
      items: [
        for (final c in TheoryScreen.worldTimbreChoices)
          DropdownMenuItem<String>(value: c[0], child: Text(c[1])),
      ],
      onChanged: (v) => setWorldTimbreOverride(v ?? ''),
    );

    final story = Text('${ws['story']}',
        key: const Key('world_story'), style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted, height: 1.35));

    final noteRow = Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (int i = 0; i < midis.length; i++)
          SizedBox(
            width: w < 560 ? 52 : 50,
            child: StorybookButton(
              key: Key('world_note_$i'),
              label: MusicTheory.midiToFullName(midis[i]),
              fillColor: col,
              shadowColor: UITheme.darken(col, 0.22),
              fontSize: 13,
              radius: 10,
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              onPressed: () => tapWorldNote(midis[i]),
            ),
          ),
      ],
    );

    return StorybookCard(
      key: const Key('world_card'),
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stackHdr) ...[titleBlock, const SizedBox(height: 8), actions]
          else
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 10),
              Flexible(child: actions),
            ]),
          const SizedBox(height: 8),
          if (_isPreparingAudio && _audioLoadPane == TheoryScreen.subtabWorld) ...[
            Center(
              child: audioLoadingBanner(
                label: _audioLoadLabel,
                progress: _audioLoadProgress,
                detail: _audioLoadDetail,
                onCancel: _cancelAudioPrep,
                compact: w < 560,
              ),
            ),
            const SizedBox(height: 8),
          ],
          quickPills,
          const SizedBox(height: 8),
          if (stackStory) ...[
            story,
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: soundDropdown),
          ] else
            Row(children: [Expanded(child: story), const SizedBox(width: 10), soundDropdown]),
          const SizedBox(height: 8),
          if (!isVoice) ...[
            staffPaperFrame(
              child: StaffWidget(
                key: const Key('world_staff'),
                midis: midis,
                clef: 'treble',
                colorNotes: true,
                height: 112,
              ),
            ),
            const SizedBox(height: 8),
          ],
          noteRow,
          const SizedBox(height: 8),
          _buildWorldInstrument(tim, midis, w),
        ],
      ),
    );
  }

  Widget _buildWorldInstrument(String tim, List<int> midis, double w) {
    final ws = _worldScale;
    final int target = midis.contains(_worldTargetMidi) ? _worldTargetMidi : (midis.isNotEmpty ? midis.first : 62);
    Widget inner;
    if (tim == 'dizi' || tim == 'flute') {
      inner = WindFingeringWidget(
        key: Key('world_wind_$tim'),
        instrumentId: tim == 'dizi' ? MusicTheory.instrumentDizi : MusicTheory.instrumentFlute,
        targetMidi: target,
      );
    } else if (tim == 'trumpet') {
      inner = TrumpetValveWidget(
        key: const Key('world_trumpet'),
        targetMidi: target,
        mode: 'diagram',
      );
    } else if (tim == 'otamatone') {
      inner = OtamatoneWidget(
        key: const Key('world_otamatone'),
        targetMidi: target,
        height: 158,
      );
    } else if (tim == 'guitar') {
      inner = GuitarFretboardWidget(
        key: const Key('world_guitar'),
        mode: FretboardMode.freePlay,
        guideMidi: target,
        guideMidis: midis,
        startFret: 1,
        numFrets: 5,
        title: '${ws['culture']} Guitar Scale — Tap notes above or fret the board!',
      );
    } else {
      inner = PianoWidget(
        key: _worldPianoKey,
        startMidi: 48,
        endMidi: 76,
        guideMidis: midis,
        timbre: tim,
        height: 155,
      );
    }
    return staffPaperFrame(
      key: const Key('world_instrument_box'),
      padding: const EdgeInsets.all(6),
      child: inner,
    );
  }

  // ---------------------------------------------------------------------------
  // Theory Path pane
  // ---------------------------------------------------------------------------

  Widget _buildPathPane(double w) {
    final bool stackRows = w < 540;
    final inst = AppState.instance.activeInstrument;
    final children = <Widget>[];
    for (final unit in Curriculum.getTheoryAndCompositionUnits()) {
      final Color ucol = (unit['color'] as Color?) ?? UITheme.teal;
      children.add(Container(
        key: Key('theory_unit_${unit['id']}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ucol,
          borderRadius: BorderRadius.circular(18),
          border: Border(
            top: BorderSide(color: UITheme.darken(ucol, 0.18), width: 2),
            left: BorderSide(color: UITheme.darken(ucol, 0.18), width: 2),
            right: BorderSide(color: UITheme.darken(ucol, 0.18), width: 2),
            bottom: BorderSide(color: UITheme.darken(ucol, 0.18), width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${unit['title']}', style: UITheme.displayStyle(size: w < 560 ? 18 : 19, color: Colors.white)),
            const SizedBox(height: 4),
            Text('${unit['subtitle']}',
                style: UITheme.bodyStyle(size: 13, color: Colors.white.withValues(alpha: 0.92))),
          ],
        ),
      ));
      children.add(const SizedBox(height: 12));
      for (final raw in (unit['lessons'] as List? ?? const [])) {
        final lesson = Map<String, dynamic>.from(raw as Map);
        final lid = '${lesson['id']}';
        final stars = AppState.instance.getLessonStars(lid, instrumentId: inst);
        children.add(_buildLessonCard(lesson, ucol, stars, stackRows));
        children.add(const SizedBox(height: 12));
      }
    }
    return Column(
      key: const Key('theory_path_pane'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _buildLessonCard(Map<String, dynamic> lesson, Color ucol, int stars, bool stackRows) {
    final lid = '${lesson['id']}';
    final starStr = formatStars(stars);
    final pill = Container(
      width: 56,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: stars == 0 ? ucol : UITheme.yellow,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text('${lesson['icon'] ?? ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: UITheme.displayStyle(size: 14, color: Colors.white)),
    );
    final info = Row(
      children: [
        pill,
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(child: Text('${lesson['title']}', style: UITheme.displayStyle(size: 16))),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(starStr,
                        style: UITheme.bodyStyle(
                            size: 14, color: stars > 0 ? UITheme.yellowShadow : const Color(0xFFCBD5E4))),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text('${lesson['subtitle'] ?? ''}', style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted)),
            ],
          ),
        ),
      ],
    );
    final btn = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 96),
      child: StorybookButton(
        key: Key('theory_lesson_btn_$lid'),
        label: stars > 0 ? 'REPLAY' : 'START',
        fillColor: ucol,
        shadowColor: UITheme.darken(ucol, 0.2),
        fontSize: 14,
        height: 44,
        expand: stackRows,
        onPressed: () => widget.router.startLesson(Map<String, dynamic>.from(lesson)),
      ),
    );
    return StorybookCard(
      key: Key('theory_lesson_$lid'),
      radius: 16,
      borderColor: stars >= 3 ? UITheme.yellow : UITheme.borderHairline,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: stackRows
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 10), btn])
          : Row(children: [Expanded(child: info), const SizedBox(width: 12), btn]),
    );
  }
}
