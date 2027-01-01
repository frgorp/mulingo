// Learner-friendly real-time Singing Pitch Lane & Live Voice Contour visualizer
// (including the scrolling Karaoke pitch lane).
//
// Displays (AGENTS.md §4A — Singing is pitch-bar only, never a staff):
// - Target note bars (single note or multi-note vocal melody) with solfège,
//   lyric labels and hold-lock progress fill
// - Vocal Siren / Pitch Glide mode: glowing parabolic curve (Start -> Peak -> Home)
//   with 3 milestone rings & a live progress ribbon tracing the singer's glide
// - Karaoke mode: scrolling lyric bars + honey-gold NOW playhead
// - A silky glowing live Voice Dot that rises and lowers as you sing
// - A continuous glowing pitch curve trailing the dot, breaking cleanly across breaths
// - A dashed horizontal voice-level guide + ▲/▼ tether arrow toward the target
// - A prominent `NOTE: G4 (Sol)` target badge and a header status line
//
// Performance: `CustomPainter(repaint: controller)` so feeding frames never
// rebuilds parents; the Ticker runs only while the voice dot is live/fading or
// the glide progress is easing — zero frames when idle.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';

class _KaraokeEvent {
  _KaraokeEvent(this.start, this.duration, this.midi, this.lyric);
  final double start;
  final double duration;
  final int midi;
  final String lyric;
  double get end => start + duration;
}

/// State holder for [VocalPitchLaneWidget].
class VocalPitchLaneController extends ChangeNotifier {
  VocalPitchLaneController({
    this.toleranceCents = 55,
    this.allowOctaveEquiv = false,
    bool blindMode = false,
    bool revealedFirst = false,
    int? tonicMidi,
    bool preferFlats = false,
  })  : _blindMode = blindMode,
        _revealedFirst = revealedFirst,
        _tonicMidi = tonicMidi,
        _preferFlats = preferFlats;

  /// Generous learner-friendly vocal pitch tolerance.
  double toleranceCents;
  bool allowOctaveEquiv;

  bool _blindMode;
  bool _revealedFirst;
  int? _tonicMidi;
  bool _preferFlats;

  /// Chromatic flat-side solfège syllables (Ra / Me / Se / Le / Te).
  static const List<String> flatSolfegeNames = [
    'Do', 'Ra', 'Re', 'Me', 'Mi', 'Fa', 'Se', 'Sol', 'Le', 'La', 'Te', 'Ti',
  ];

  /// Fired when a target step (or siren milestone / karaoke note) locks.
  void Function(int step)? onTargetLocked;

  /// Fired once all targets / the full siren / the karaoke song complete.
  VoidCallback? onAllCompleted;

  static const int maxTrail = 84;
  static const int _maxTargetTrail = 240;
  static const int _maxKaraokeTrail = 360;
  static const double _karaokePastFrac = 1.2 / 5.2;

  static const Color colVoiceFree = Color(0xFF7CE8FF);
  static const Color colVoiceLow = Color(0xFF7CE8FF);
  static const Color colVoiceHigh = Color(0xFFFFB86C);
  static const Color colVoiceLock = Color(0xFF6EEB83);
  static const Color colGlidePath = Color(0xFFB89CFF);
  static const Color colGlideGold = Color(0xFFF6CE73);

  List<int> _targetMidis = [60];
  List<String> _lyrics = const [];
  int _currentStep = 0;
  double _holdRequired = 0.65;
  double _holdProgress = 0.0;
  bool _freeTuner = false;

  // Vocal Siren / Pitch Glide state
  bool _glide = false;
  int _gStart = 60;
  int _gPeak = 67;
  int _gEnd = 60;
  int _gStage = 0; // 0 seek Start, 1 glide to Peak, 2 glide Home, 3 complete
  double _gProgress = 0.0;
  double _gTarget = 0.0;

  // Karaoke state
  bool _karaoke = false;
  List<_KaraokeEvent> _events = [];
  List<int> _hits = [];
  double _windowSec = 6.0;
  double _playTime = 0.0;

  double _minMidi = 57.0;
  double _maxMidi = 73.0;
  bool _liveDetected = false;
  double _rms = 0.0;
  double _sinceFeed = 0.0;
  final List<Map<String, dynamic>> _trail = [];
  bool _completed = false;
  double _pulse = 0.0;

  double _smoothMidi = -1.0;
  double _targetVoiceMidi = -1.0;
  double _voiceAlpha = 0.0;
  bool _lastOnTarget = false;
  int _lastDir = 0; // -1 below target (sing higher), 0 on/free, +1 above (sing lower)
  String _lastNoteLabel = '';
  double _lastCents = 0.0;

  String _coachHint = '';
  Color _coachHintColor = colVoiceLock;

  /// Last laid-out width (set by the widget; drives narrow status strings).
  double layoutWidth = double.infinity;

  // ---- Public getters -------------------------------------------------------
  bool get isSirenMode => _glide;
  bool get isKaraokeMode => _karaoke;
  int get sirenStage => _gStage;
  double get sirenProgress => _gProgress;
  int get currentStep => _currentStep;
  int get completedCount => _currentStep;
  set completedCount(int v) {
    final next = v.clamp(0, _targetMidis.length);
    if (_currentStep == next && _completed == (_targetMidis.isNotEmpty && next >= _targetMidis.length)) {
      return;
    }
    _currentStep = next;
    _holdProgress = 0.0;
    _completed = _targetMidis.isNotEmpty && _currentStep >= _targetMidis.length;
    notifyListeners();
  }

  /// Hides uncompleted target bars & note name (`NOTE: ? — Listen & Echo!`)
  /// for blind ear-echo singing while keeping the live voice curve & dot visible.
  bool get blindMode => _blindMode;
  set blindMode(bool v) {
    if (_blindMode == v) return;
    _blindMode = v;
    notifyListeners();
  }

  /// When [blindMode] is true, reveals target bar 0 (e.g. "Show 1st Note").
  bool get revealedFirst => _revealedFirst;
  set revealedFirst(bool v) {
    if (_revealedFirst == v) return;
    _revealedFirst = v;
    notifyListeners();
  }

  /// Optional tonic MIDI for Movable-Do solfege (`null` = Fixed-Do).
  int? get tonicMidi => _tonicMidi;
  set tonicMidi(int? v) {
    if (_tonicMidi == v) return;
    _tonicMidi = v;
    notifyListeners();
  }

  /// When true, spells accidentals with flats (`Eb`, `Ab`, `Bb`) and uses
  /// flat chromatic solfège (`Me`, `Le`, `Te`).
  bool get preferFlats => _preferFlats;
  set preferFlats(bool v) {
    if (_preferFlats == v) return;
    _preferFlats = v;
    notifyListeners();
  }

  /// Full note name (`Eb4`, `C#4`) respecting [preferFlats].
  String formatNoteName(int midi) =>
      MusicTheory.midiToFullName(midi, preferFlats: _preferFlats);

  /// Short note name (`Eb`, `C#`) respecting [preferFlats].
  String formatShortNoteName(int midi) =>
      MusicTheory.midiToNoteName(midi, preferFlats: _preferFlats);

  /// Solfège label for [midi], using Movable-Do when [tonicMidi] is set and
  /// flat solfège (`Me`/`Le`/`Te`) when [preferFlats] is true.
  String solfegeFor(int midi) {
    final names = _preferFlats ? flatSolfegeNames : MusicTheory.solfegeNames;
    final tonic = _tonicMidi;
    if (tonic == null) return names[MusicTheory.posMod(midi, 12)];
    return names[MusicTheory.posMod(midi - tonic, 12)];
  }

  /// Normalized horizontal cursor position in `[0, 1]` across the plot width.
  /// - Siren mode: tracks [sirenProgress] (`0..1`).
  /// - Karaoke mode: fixed at the scrolling `NOW` playhead (`_karaokePastFrac`).
  /// - Target-bar mode (`!freeTunerMode && targetMidis.isNotEmpty`): sweeps
  ///   left-to-right across the active target bar in sync with [holdProgress].
  /// - Free-tuner oscilloscope mode: right-anchored (`narrow ? 0.74 : 0.78`).
  double cursorNormalizedX({bool narrow = false}) {
    if (_glide) return _gProgress.clamp(0.0, 1.0);
    if (_karaoke) return _karaokePastFrac;
    if (_freeTuner || _targetMidis.isEmpty) return narrow ? 0.74 : 0.78;
    final win = visibleTargetWindow(maxVisible: 8);
    final visCount = math.max(1, win.end - win.start);
    final activeIdx = _completed ? win.end - 1 : _currentStep.clamp(win.start, win.end - 1);
    final slot = activeIdx - win.start;
    final holdFrac = _completed
        ? 1.0
        : (_holdRequired > 0.0 ? (_holdProgress / _holdRequired).clamp(0.0, 1.0) : 0.0);
    final inBar = 0.06 + 0.88 * holdFrac;
    return ((slot + inBar) / visCount).clamp(0.02, 0.98);
  }

  /// Current progress in continuous bar-index units (`currentStep + holdFrac`).
  double get _targetStepProgress {
    if (_targetMidis.isEmpty) return 0.0;
    if (_completed) return _targetMidis.length.toDouble();
    final holdFrac = _holdRequired > 0.0 ? (_holdProgress / _holdRequired).clamp(0.0, 1.0) : 0.0;
    return _currentStep + holdFrac;
  }

  /// Visible slice `[start, end)` of target bars so long phrases (e.g. 15-note
  /// scales) show at most [maxVisible] bars at once and scroll with [currentStep].
  ({int start, int end}) visibleTargetWindow({int maxVisible = 8}) {
    final n = _targetMidis.length;
    if (n <= maxVisible) return (start: 0, end: n);
    final active = _completed ? n - 1 : _currentStep.clamp(0, n - 1);
    final start = (active - 2).clamp(0, n - maxVisible);
    return (start: start, end: start + maxVisible);
  }

  /// Whether target bar [index] is visible (always true outside [blindMode]).
  bool isBarRevealed(int index) {
    if (!_blindMode || _completed) return true;
    if (index < _currentStep) return true;
    if (_revealedFirst && index == 0) return true;
    return false;
  }

  /// True when the currently active target note must stay hidden in [blindMode].
  bool get isActiveTargetHidden =>
      _blindMode && !_glide && !_karaoke && !_freeTuner && !_completed && !isBarRevealed(_currentStep);

  bool get completed => _completed;
  double get displayMidi => _smoothMidi;
  double get voiceAlpha => _voiceAlpha;
  List get trail => List<Map<String, dynamic>>.unmodifiable(_trail);
  List<int> get targetMidis => List<int>.unmodifiable(_targetMidis);
  double get holdProgress => _holdProgress;
  double get holdRequired => _holdRequired;
  bool get freeTunerMode => _freeTuner;
  double get playheadTime => _playTime;
  String get coachHint => _coachHint;
  bool get lastOnTarget => _lastOnTarget;
  int get lastVoiceDir => _lastDir;
  double get minMidi => _minMidi;
  double get maxMidi => _maxMidi;

  int? get activeTargetMidi {
    if (_completed) return null;
    if (_glide) return _glideActiveTarget();
    if (_karaoke) {
      final i = _activeEventIndex();
      return i >= 0 ? _events[i].midi : null;
    }
    if (_freeTuner || _currentStep >= _targetMidis.length) return null;
    return _targetMidis[_currentStep];
  }

  String get statusText => _status(layoutWidth < 520.0).$1;
  Color get statusColor => _status(layoutWidth < 520.0).$2;

  // ---- Configuration --------------------------------------------------------
  void _resetVoice() {
    _completed = false;
    _trail.clear();
    _smoothMidi = -1.0;
    _targetVoiceMidi = -1.0;
    _voiceAlpha = 0.0;
    _liveDetected = false;
    _lastOnTarget = false;
    _lastDir = 0;
    _lastNoteLabel = '';
  }

  void configureTargets(
    List<int> midis, {
    double holdSec = 0.65,
    bool freeTuner = false,
    List<String>? lyrics,
    bool? blindMode,
    bool? revealedFirst,
    int? tonicMidi,
    bool? preferFlats,
  }) {
    _glide = false;
    _karaoke = false;
    _gStage = 0;
    _gProgress = 0.0;
    _gTarget = 0.0;
    _targetMidis = midis.isEmpty ? [60] : List<int>.from(midis);
    _lyrics = lyrics == null ? const [] : List<String>.from(lyrics);
    _currentStep = 0;
    _holdRequired = math.max(0.25, holdSec);
    _holdProgress = 0.0;
    _freeTuner = freeTuner;
    if (blindMode != null) _blindMode = blindMode;
    if (revealedFirst != null) _revealedFirst = revealedFirst;
    if (tonicMidi != null) _tonicMidi = tonicMidi;
    if (preferFlats != null) _preferFlats = preferFlats;
    _resetVoice();
    _fitRangeToTargets();
    notifyListeners();
  }

  void configureSiren(int startMidi, int peakMidi, int endMidi) {
    _glide = true;
    _karaoke = false;
    _gStart = startMidi.clamp(36, 96);
    _gPeak = peakMidi.clamp(36, 96);
    _gEnd = endMidi.clamp(36, 96);
    _gStage = 0;
    _gProgress = 0.0;
    _gTarget = 0.0;
    _targetMidis = [_gStart, _gPeak, _gEnd];
    _lyrics = const [];
    _currentStep = 0;
    _holdRequired = 0.35;
    _holdProgress = 0.0;
    _freeTuner = false;
    _resetVoice();
    _fitRangeToTargets();
    notifyListeners();
  }

  /// Scrolling karaoke lane. Each event: `start`, `duration` (seconds), `midi`, `lyric`.
  void configureKaraoke(
    List<Map<String, dynamic>> events, {
    double windowSec = 6.0,
  }) {
    _glide = false;
    _karaoke = true;
    _gStage = 0;
    _gProgress = 0.0;
    _gTarget = 0.0;
    _events = [
      for (final e in events)
        _KaraokeEvent(
          (e['start'] as num? ?? 0).toDouble(),
          math.max(0.05, (e['duration'] as num? ?? 0.5).toDouble()),
          (e['midi'] as num? ?? 60).toInt().clamp(36, 96),
          (e['lyric'] ?? '').toString(),
        ),
    ]..sort((a, b) => a.start.compareTo(b.start));
    _hits = List<int>.filled(_events.length, 0);
    _windowSec = math.max(2.0, windowSec);
    _playTime = 0.0;
    _targetMidis = _events.isEmpty ? [60] : [for (final e in _events) e.midi];
    _lyrics = const [];
    _currentStep = 0;
    _holdProgress = 0.0;
    _freeTuner = false;
    _resetVoice();
    _fitRangeToTargets();
    notifyListeners();
  }

  void setPlayheadTime(double t) {
    if (t < _playTime - 0.05) {
      _trail.removeWhere((p) => (p['t'] as double) > t);
    }
    _playTime = t;
    if (_karaoke) {
      final pastSec = _windowSec * _karaokePastFrac;
      _trail.removeWhere((p) => (p['t'] as double) < t - pastSec - 0.6);
      if (_events.isNotEmpty) {
        final lastEnd = _events.last.end;
        if (t > lastEnd + 0.05) {
          if (!_completed) {
            _completed = true;
            onAllCompleted?.call();
          }
        } else if (_completed) {
          _completed = false;
        }
      }
      final idx = _activeEventIndex();
      if (idx >= 0) _currentStep = idx;
    }
    notifyListeners();
  }

  /// Updates the active target seamlessly WITHOUT erasing the singer's pitch line
  /// (Pop Band & Duet: the target advances bar-by-bar while singing continuously).
  void setLiveTarget(int midi) {
    final m = midi.clamp(36, 96);
    if (!_glide &&
        !_karaoke &&
        _targetMidis.length == 1 &&
        _targetMidis[0] == m &&
        !_freeTuner) {
      return;
    }
    _glide = false;
    _karaoke = false;
    _gStage = 0;
    _gProgress = 0.0;
    _gTarget = 0.0;
    _targetMidis = [m];
    _lyrics = const [];
    _currentStep = 0;
    _holdProgress = 0.0;
    _freeTuner = false;
    _completed = false;
    if (m < _minMidi + 2.5 || m > _maxMidi - 2.5) _fitRangeToTargets();
    notifyListeners();
  }

  void clearTrail() {
    _trail.clear();
    _liveDetected = false;
    _smoothMidi = -1.0;
    _targetVoiceMidi = -1.0;
    _voiceAlpha = 0.0;
    _lastNoteLabel = '';
    _lastOnTarget = false;
    _lastDir = 0;
    _lastCents = 0.0;
    _rms = 0.0;
    notifyListeners();
  }

  /// Calm 1-line coach badge (e.g. "STEADY ✓") bottom-right (header-right in compact).
  void setCoachHint(String badge, Color color) {
    final clean = badge.trim();
    if (clean == _coachHint && color == _coachHintColor) return;
    _coachHint = clean;
    _coachHintColor = color;
    notifyListeners();
  }

  void clearCoachHint() {
    if (_coachHint.isEmpty) return;
    _coachHint = '';
    notifyListeners();
  }

  void _fitRangeToTargets() {
    var lo = 999;
    var hi = -999;
    for (final m in _targetMidis) {
      lo = math.min(lo, m);
      hi = math.max(hi, m);
    }
    if (_glide) {
      // Extra +1 semitone padding on the peak side so the Peak pill stays
      // cleanly outside the parabolic arch without colliding with the curve.
      final upward = _gPeak >= _gStart;
      _minMidi = (lo - (upward ? 4 : 5)).toDouble();
      _maxMidi = (hi + (upward ? 5 : 4)).toDouble();
      if (_maxMidi - _minMidi < 12.0) {
        final mid = (_minMidi + _maxMidi) * 0.5;
        _minMidi = mid - 6.0;
        _maxMidi = mid + 6.0;
      }
      return;
    }
    final pad = _karaoke ? 3 : 4;
    _minMidi = (lo - pad).toDouble();
    _maxMidi = (hi + pad).toDouble();
    if (_maxMidi - _minMidi < 10.0) {
      final mid = (_minMidi + _maxMidi) * 0.5;
      final half = _karaoke ? 5.0 : 5.5;
      _minMidi = mid - half;
      _maxMidi = mid + half;
    }
  }

  // ---- Glide helpers --------------------------------------------------------
  double _glideMidiAt(double u) {
    final cu = u.clamp(0.0, 1.0);
    final s = _gStart.toDouble(), p = _gPeak.toDouble(), e = _gEnd.toDouble();
    if (cu <= 0.5) {
      final t = cu * 2.0;
      final inv = 1.0 - t;
      return s + (p - s) * (1.0 - inv * inv);
    }
    final t2 = (cu - 0.5) * 2.0;
    return p + (e - p) * (t2 * t2);
  }

  int _glideActiveTarget() {
    if (_gStage <= 0) return _gStart;
    if (_gStage == 1) return _gPeak;
    return _gEnd;
  }

  double _foldOctave(double midiF, int target) {
    var cmp = midiF;
    if (allowOctaveEquiv) {
      while (cmp < target - 6.0) {
        cmp += 12.0;
      }
      while (cmp > target + 6.0) {
        cmp -= 12.0;
      }
    }
    return cmp;
  }

  bool _glideMatchMilestone(double midiF, int target, int refFrom, bool allowOvershoot) {
    final tol = math.max(toleranceCents, 90.0);
    if (MusicTheory.pitchMatchesTarget(midiF, target,
        toleranceCents: tol, allowOctaveEquiv: allowOctaveEquiv)) {
      return true;
    }
    if (allowOvershoot) {
      final cmp = _foldOctave(midiF, target);
      if (target > refFrom && cmp >= target - 0.85 && cmp <= target + 2.0) return true;
      if (target < refFrom && cmp <= target + 0.85 && cmp >= target - 2.0) return true;
    }
    return false;
  }

  int _activeEventIndex() {
    for (var i = 0; i < _events.length; i++) {
      final e = _events[i];
      if (_playTime >= e.start && _playTime <= e.end) return i;
      if (e.start > _playTime) break;
    }
    return -1;
  }

  _KaraokeEvent? _nextEvent() {
    for (final e in _events) {
      if (e.start > _playTime) return e;
    }
    return null;
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  // ---- Live pitch input -----------------------------------------------------
  void feedPitch(Map<String, dynamic> info, double dt) {
    final midiF = (info['midi_float'] as num?)?.toDouble() ?? -1.0;
    final detected = info['detected'] == true && midiF >= 0.0;
    final explicitStop = !detected && info.containsKey('active') && info['active'] == false;
    _liveDetected = detected;
    _rms = explicitStop ? 0.0 : ((info['rms'] as num?)?.toDouble() ?? 0.0);
    _sinceFeed = 0.0;

    if (explicitStop) {
      _smoothMidi = -1.0;
      _targetVoiceMidi = -1.0;
      _voiceAlpha = 0.0;
      _lastNoteLabel = '';
      _lastOnTarget = false;
      _lastDir = 0;
      _lastCents = 0.0;
      notifyListeners();
      return;
    }

    var onTarget = false;
    var dir = 0;
    if (detected) {
      if (_smoothMidi < 0.0 || _voiceAlpha < 0.06 || (midiF - _smoothMidi).abs() > 6.5) {
        _smoothMidi = midiF;
      } else {
        _smoothMidi = _lerp(_smoothMidi, midiF, 0.58);
      }
      _targetVoiceMidi = midiF;
      _voiceAlpha = 1.0;
      final rawName = (info['full_name'] ?? '').toString();
      _lastNoteLabel = _preferFlats
          ? formatNoteName(midiF.round())
          : (rawName.isNotEmpty ? rawName : formatNoteName(midiF.round()));
      _lastCents = (info['cents'] as num?)?.toDouble() ?? 0.0;

      if (_freeTuner) {
        if (midiF < _minMidi + 1.5) _minMidi = math.max(36.0, (midiF - 2.5).floorToDouble());
        if (midiF > _maxMidi - 1.5) _maxMidi = math.min(96.0, (midiF + 2.5).ceilToDouble());
      }

      if (_glide && !_completed) {
        final active = _glideActiveTarget();
        final cmp = _foldOctave(midiF, active);
        if (_gStage == 0) {
          final hit = _glideMatchMilestone(midiF, _gStart, _gStart, false);
          onTarget = hit;
          if (hit) {
            _gStage = 1;
            _currentStep = 1;
            _gTarget = math.max(_gTarget, 0.08);
            _gProgress = math.max(_gProgress, 0.08);
            onTargetLocked?.call(0);
          } else {
            dir = cmp < _gStart ? -1 : 1;
          }
        } else if (_gStage == 1) {
          final spanUp = (_gPeak - _gStart).toDouble();
          if (spanUp.abs() > 0.1) {
            final frac = ((cmp - _gStart) / spanUp).clamp(0.0, 1.0);
            _gTarget = math.max(_gTarget, _lerp(0.08, 0.48, frac));
          }
          final hit = _glideMatchMilestone(midiF, _gPeak, _gStart, true);
          final movingWell =
              (spanUp > 0.0 && cmp >= _gStart - 0.85 && cmp <= _gPeak + 1.5) ||
                  (spanUp < 0.0 && cmp <= _gStart + 0.85 && cmp >= _gPeak - 1.5);
          onTarget = hit || movingWell;
          if (hit) {
            _gStage = 2;
            _currentStep = 2;
            _gTarget = math.max(_gTarget, 0.50);
            _gProgress = math.max(_gProgress, 0.50);
            onTargetLocked?.call(1);
          } else {
            dir = cmp < _gPeak ? -1 : 1;
          }
        } else if (_gStage == 2) {
          final spanDn = (_gEnd - _gPeak).toDouble();
          if (spanDn.abs() > 0.1) {
            final frac = ((cmp - _gPeak) / spanDn).clamp(0.0, 1.0);
            _gTarget = math.max(_gTarget, _lerp(0.50, 0.96, frac));
          }
          final hit = _glideMatchMilestone(midiF, _gEnd, _gPeak, true);
          final movingHome =
              (spanDn < 0.0 && cmp <= _gPeak + 0.85 && cmp >= _gEnd - 1.5) ||
                  (spanDn > 0.0 && cmp >= _gPeak - 0.85 && cmp <= _gEnd + 1.5);
          onTarget = hit || movingHome;
          if (hit) {
            _gStage = 3;
            _currentStep = 3;
            _gTarget = 1.0;
            _gProgress = 1.0;
            _completed = true;
            onTargetLocked?.call(2);
            onAllCompleted?.call();
          } else {
            dir = cmp < _gEnd ? -1 : 1;
          }
        }
        _gProgress = _lerp(_gProgress, _gTarget, (dt * 14.0).clamp(0.25, 1.0));
      } else if (_karaoke && !_completed) {
        final idx = _activeEventIndex();
        if (idx >= 0) {
          final target = _events[idx].midi;
          onTarget = MusicTheory.pitchMatchesTarget(midiF, target,
              toleranceCents: toleranceCents, allowOctaveEquiv: allowOctaveEquiv);
          if (onTarget) {
            _hits[idx] += 1;
            if (_hits[idx] == 2) onTargetLocked?.call(idx);
          } else {
            dir = _foldOctave(midiF, target) < target ? -1 : 1;
          }
        }
      } else if (!_glide && !_karaoke && !_freeTuner && !_completed &&
          _currentStep < _targetMidis.length) {
        final target = _targetMidis[_currentStep];
        onTarget = MusicTheory.pitchMatchesTarget(midiF, target,
            toleranceCents: toleranceCents, allowOctaveEquiv: allowOctaveEquiv);
        if (!onTarget) dir = _foldOctave(midiF, target) < target ? -1 : 1;
        if (onTarget) {
          _holdProgress = math.min(_holdRequired, _holdProgress + dt);
          if (_holdProgress >= _holdRequired) {
            final locked = _currentStep;
            _currentStep += 1;
            _holdProgress = 0.0;
            if (_currentStep >= _targetMidis.length) _completed = true;
            onTargetLocked?.call(locked);
            if (_completed) onAllCompleted?.call();
          }
        } else {
          _holdProgress = math.max(0.0, _holdProgress - dt * 0.45);
        }
      }
      _lastOnTarget = onTarget;
      _lastDir = dir;
    }

    _trail.add({
      'detected': detected,
      'midi': detected ? _smoothMidi : -1.0,
      'on_target': onTarget,
      'dir': dir,
      'glide_u': _gProgress,
      'step_u': _targetStepProgress,
      't': _playTime,
    });
    final cap = _karaoke
        ? _maxKaraokeTrail
        : ((!_glide && !_freeTuner && _targetMidis.isNotEmpty) ? _maxTargetTrail : maxTrail);
    while (_trail.length > cap) {
      _trail.removeAt(0);
    }
    notifyListeners();
  }

  // ---- Animation (driven by the widget's Ticker only while needed) ----------
  bool get _voiceActive => _liveDetected && _targetVoiceMidi >= 0.0;

  /// True while something animates (voice dot live/fading, glide easing).
  bool get isAnimating =>
      _voiceActive || _voiceAlpha > 0.0 || (_glide && (_gProgress - _gTarget).abs() > 0.002);

  void tick(double dt) {
    if (!isAnimating) return;
    _sinceFeed += dt;
    // Stale input (mic stopped feeding) is treated as silence so the dot fades out.
    if (_liveDetected && _sinceFeed > 0.35) _liveDetected = false;
    if (_voiceActive) {
      _smoothMidi = _lerp(_smoothMidi, _targetVoiceMidi, (dt * 20.0).clamp(0.0, 1.0));
      _voiceAlpha = math.min(1.0, _voiceAlpha + dt * 12.0);
    } else if (_voiceAlpha > 0.0) {
      _voiceAlpha = math.max(0.0, _voiceAlpha - dt * 2.6);
    }
    if (_glide && (_gProgress - _gTarget).abs() > 0.002) {
      _gProgress = _lerp(_gProgress, _gTarget, (dt * 12.0).clamp(0.0, 1.0));
      if ((_gProgress - _gTarget).abs() <= 0.002) _gProgress = _gTarget;
    }
    _pulse += dt;
    notifyListeners();
  }

  Color _voiceColor(bool onTarget, int dir) {
    if (onTarget) return colVoiceLock;
    if (_freeTuner || dir == 0 || isActiveTargetHidden) return colVoiceFree;
    return dir < 0 ? colVoiceLow : colVoiceHigh;
  }

  // ---- Status header --------------------------------------------------------
  (String, Color) _status(bool narrow) {
    String fn(int m) => formatNoteName(m);
    String so(int m) => solfegeFor(m);
    var text = narrow
        ? 'Sing into mic — follow the dot!'
        : 'Sing into your mic — follow the live pitch line & dot!';
    var col = const Color(0xFFC9D4EE);

    if (_glide) {
      final s = fn(_gStart), p = fn(_gPeak), e = fn(_gEnd);
      if (_completed) {
        return (
          narrow ? 'Siren Done! $s → $p → $e' : 'SMOOTH SIREN! Full glide ($s → $p → $e) nailed!',
          colVoiceLock
        );
      }
      if (_gStage == 0) {
        return (
          narrow ? 'Glide 1/3: Start $s' : 'Siren 1/3: Hum Start $s (${so(_gStart)}) to light the curve!',
          colGlideGold
        );
      }
      if (_gStage == 1) {
        final up = _gPeak >= _gStart;
        return (
          narrow
              ? 'Glide 2/3: Peak $p ${up ? "▲" : "▼"}'
              : 'Siren 2/3: Glide smoothly ${up ? "UP ▲" : "DOWN ▼"} to Peak $p (${so(_gPeak)})!',
          colVoiceFree
        );
      }
      return (
        narrow ? 'Glide 3/3: Home $e' : 'Siren 3/3: Float smoothly back Home to $e (${so(_gEnd)})!',
        colVoiceLock
      );
    }

    if (_completed) {
      if (_karaoke) {
        return (narrow ? 'Song done! Great job!' : 'SONG COMPLETE! Beautiful singing!', colVoiceLock);
      }
      return (narrow ? 'Pitch Nailed! Awesome!' : 'AWESOME SINGING! Pitch nailed!', colVoiceLock);
    }

    final target = activeTargetMidi;
    final hidden = isActiveTargetHidden;
    if (_liveDetected) {
      if (target != null) {
        if (hidden) {
          if (_lastOnTarget) {
            text = 'SPOT ON! Hold that pitch steady!';
            col = colVoiceLock;
          } else {
            text = narrow
                ? 'Hearing $_lastNoteLabel — Echo!'
                : 'Hearing $_lastNoteLabel — match the melody by ear!';
            col = colVoiceFree;
          }
        } else if (_lastOnTarget) {
          text = 'SPOT ON! Hold ${fn(target)} (${so(target)})';
          col = colVoiceLock;
        } else if (_lastDir < 0) {
          text = narrow
              ? '$_lastNoteLabel — Sing UP ▲ ${fn(target)}'
              : 'Hearing $_lastNoteLabel — glide HIGHER ▲ toward ${fn(target)}';
          col = colVoiceLow;
        } else {
          text = narrow
              ? '$_lastNoteLabel — Sing DOWN ▼ ${fn(target)}'
              : 'Hearing $_lastNoteLabel — glide LOWER ▼ toward ${fn(target)}';
          col = colVoiceHigh;
        }
      } else {
        final c = _lastCents.round();
        final cs = c >= 0 ? '+$c' : '$c';
        text = narrow
            ? 'Voice: $_lastNoteLabel (${cs}c)'
            : 'Voice: $_lastNoteLabel ($cs cents) — watch the line rise & fall!';
        col = colVoiceFree;
      }
    } else if (target != null) {
      if (hidden) {
        text = narrow
            ? 'Listen & Echo by ear!'
            : 'Listen & Echo — sing to see your live pitch line!';
      } else {
        text = narrow
            ? 'Sing ${fn(target)} (${so(target)})'
            : 'Target: ${fn(target)} (${so(target)}) — sing to move the live pitch dot!';
      }
      col = const Color(0xFFF3D78B);
    } else if (_karaoke) {
      final nx = _nextEvent();
      if (nx != null) {
        final lyr = nx.lyric.isEmpty ? '' : ' “${nx.lyric}”';
        text = narrow ? 'Next: ${fn(nx.midi)}$lyr' : 'Get ready: next note ${fn(nx.midi)} (${so(nx.midi)})$lyr';
        col = const Color(0xFFF3D78B);
      }
    }
    return (text, col);
  }
}

/// Live singing pitch lane. Default height 220 (112 in [compactMode]).
class VocalPitchLaneWidget extends StatefulWidget {
  const VocalPitchLaneWidget({
    super.key,
    required this.controller,
    this.compactMode = false,
    this.height,
  });

  final VocalPitchLaneController controller;

  /// Sleek height for Pop Band & Duet split-screen singing (no MIC meter).
  final bool compactMode;
  final double? height;

  @override
  State<VocalPitchLaneWidget> createState() => _VocalPitchLaneWidgetState();
}

class _VocalPitchLaneWidgetState extends State<VocalPitchLaneWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _onControllerChanged();
  }

  @override
  void didUpdateWidget(covariant VocalPitchLaneWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _onControllerChanged();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _ticker.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.isAnimating && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dtUs = (elapsed - _lastElapsed).inMicroseconds;
    _lastElapsed = elapsed;
    final dt = (dtUs / 1e6).clamp(0.0, 0.1).toDouble();
    widget.controller.tick(dt);
    if (!widget.controller.isAnimating && _ticker.isActive) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height ?? (widget.compactMode ? 112.0 : 220.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.hasBoundedWidth ? constraints.maxWidth : 320.0;
        widget.controller.layoutWidth = w;
        return RepaintBoundary(
          child: SizedBox(
            width: w,
            height: h,
            child: CustomPaint(
              painter: _VocalPitchLanePainter(widget.controller, widget.compactMode),
            ),
          ),
        );
      },
    );
  }
}

class _VocalPitchLanePainter extends CustomPainter {
  _VocalPitchLanePainter(this.c, this.compact) : super(repaint: c);

  final VocalPitchLaneController c;
  final bool compact;

  static const Color _panel = Color(0xFF1C2131);
  static const Color _darkPill = Color.fromRGBO(23, 31, 51, 1.0);

  late Rect _plot;

  double _y(double midi) {
    final t = (midi - c._minMidi) / math.max(1.0, c._maxMidi - c._minMidi);
    return _plot.bottom + (_plot.top - _plot.bottom) * t.clamp(0.0, 1.0);
  }

  Paint _stroke(Color col, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true
    ..color = col;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bg = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bg);
    canvas.drawRect(bg, Paint()..color = UITheme.twilightBg);
    canvas.drawRect(bg.deflate(1.0), _stroke(const Color(0xFF47516B), 2.0)..strokeCap = StrokeCap.butt);

    final narrow = w < 520.0;
    final leftPad = narrow ? 42.0 : (compact ? 52.0 : 62.0);
    final rightPad = narrow ? 12.0 : (compact ? 14.0 : 18.0);
    final topPad = compact ? 26.0 : 34.0;
    final bottomPad = compact ? 10.0 : 26.0;
    _plot = Rect.fromLTWH(
      leftPad,
      topPad,
      math.max(80.0, w - leftPad - rightPad),
      math.max(56.0, h - topPad - bottomPad),
    );
    final plot = _plot;
    canvas.drawRect(plot, Paint()..color = _panel);

    _paintGrid(canvas, narrow, leftPad);

    int? activeMidi;
    var activeY = -1.0;
    var dotX = plot.left + plot.width * (narrow ? 0.74 : 0.78);
    final lineW = compact ? 3.6 : 4.2;
    final glowW = compact ? 8.5 : 10.0;
    double nowX = 0, pxPerSec = 0;

    if (c._glide) {
      final padX = math.max(26.0, plot.width * 0.11);
      final x0 = plot.left + padX;
      final x1 = plot.right - padX;
      _paintGlideCurve(canvas, x0, x1, narrow);
      if (!c._completed) {
        activeMidi = c._glideActiveTarget();
        activeY = _y(activeMidi.toDouble());
      }
      dotX = x0 + (x1 - x0) * c._gProgress.clamp(0.0, 1.0);
      final segs = <(Offset, Offset, Color, double)>[];
      final n = c._trail.length;
      for (var i = 1; i < n; i++) {
        final a = c._trail[i - 1], b = c._trail[i];
        if (a['detected'] != true || b['detected'] != true) continue;
        final p1 = Offset(x0 + (x1 - x0) * (a['glide_u'] as double).clamp(0.0, 1.0), _y(a['midi'] as double));
        final p2 = Offset(x0 + (x1 - x0) * (b['glide_u'] as double).clamp(0.0, 1.0), _y(b['midi'] as double));
        final fade = (0.35 + 0.65 * (i / n)).clamp(0.25, 1.0);
        segs.add((p1, p2, c._voiceColor(b['on_target'] == true, b['dir'] as int), fade));
      }
      _paintSegments(canvas, segs, glowW, lineW, 0.28, 0.94);
    } else if (c._karaoke) {
      nowX = plot.left + plot.width * VocalPitchLaneController._karaokePastFrac;
      pxPerSec = plot.width / c._windowSec;
      final r = _paintKaraokeBars(canvas, narrow, nowX, pxPerSec);
      activeMidi = r.$1;
      activeY = r.$2;
      dotX = nowX;
      // Honey-gold NOW playhead (behind the voice dot)
      canvas.drawLine(Offset(nowX, plot.top), Offset(nowX, plot.bottom),
          _stroke(UITheme.yellow, narrow ? 2.8 : 2.4)..strokeCap = StrokeCap.butt);
      final double footerCy = plot.bottom + (h - plot.bottom) * 0.5;
      if (!compact) {
        _text(canvas, 'NOW',
            x: nowX - 24, cy: footerCy, maxW: 48, size: narrow ? 12 : 11, color: UITheme.yellow, align: TextAlign.center);
      }
      final segs = <(Offset, Offset, Color, double)>[];
      for (var i = 1; i < c._trail.length; i++) {
        final a = c._trail[i - 1], b = c._trail[i];
        if (a['detected'] != true || b['detected'] != true) continue;
        final ta = a['t'] as double, tb = b['t'] as double;
        if (tb - ta > 0.25) continue;
        final x1 = nowX + (ta - c._playTime) * pxPerSec;
        final x2 = nowX + (tb - c._playTime) * pxPerSec;
        if (x2 < plot.left || x1 > plot.right) continue;
        segs.add((
          Offset(math.max(plot.left, x1), _y(a['midi'] as double)),
          Offset(math.min(plot.right, x2), _y(b['midi'] as double)),
          c._voiceColor(b['on_target'] == true, b['dir'] as int),
          1.0,
        ));
      }
      _paintSegments(canvas, segs, narrow ? 9.5 : 7.5, narrow ? 4.0 : 3.2, 0.30, 1.0);
    } else if (!c._freeTuner && c._targetMidis.isNotEmpty) {
      final r = _paintTargetBars(canvas, narrow);
      activeMidi = r.$1;
      activeY = r.$2;

      // Align the cursor & live Voice Dot directly to the active target bar's
      // left-to-right progress fill rather than pinning it to the far right.
      final win = c.visibleTargetWindow(maxVisible: 8);
      final visCount = math.max(1, win.end - win.start);
      final segW = plot.width / visCount;
      final barGap = narrow ? 3.0 : 5.0;
      final bw = math.max(16.0, segW - barGap);
      final inset = math.min(8.0, bw * 0.08);
      double xForStepU(double u) {
        final clamped = u.clamp(win.start.toDouble(), win.end.toDouble());
        if (clamped >= win.end.toDouble()) {
          final lastBx = plot.left + (visCount - 1) * segW + barGap * 0.5;
          return lastBx + bw - inset;
        }
        final rel = clamped - win.start;
        final slot = rel.floor().clamp(0, visCount - 1);
        final frac = (rel - slot).clamp(0.0, 1.0);
        final bx = plot.left + slot * segW + barGap * 0.5;
        return bx + inset + (bw - inset * 2.0) * frac;
      }

      dotX = xForStepU(c._targetStepProgress);

      // Vertical progress cursor line moving left-to-right across target bars
      canvas.drawLine(
        Offset(dotX, plot.top),
        Offset(dotX, plot.bottom),
        _stroke(UITheme.yellow.withValues(alpha: 0.42), 2.0)..strokeCap = StrokeCap.butt,
      );

      final n = c._trail.length;
      final segs = <(Offset, Offset, Color, double)>[];
      for (var i = 1; i < n; i++) {
        final a = c._trail[i - 1], b = c._trail[i];
        if (a['detected'] != true || b['detected'] != true) continue;
        final ua = (a['step_u'] as num?)?.toDouble() ?? -1.0;
        final ub = (b['step_u'] as num?)?.toDouble() ?? -1.0;
        if (ua < win.start || ub < win.start || ua > win.end || ub > win.end) continue;
        final x1 = xForStepU(ua);
        final x2 = xForStepU(ub);
        final fade = (0.35 + 0.65 * (i / n)).clamp(0.28, 1.0);
        segs.add((
          Offset(x1.clamp(plot.left, plot.right), _y(a['midi'] as double)),
          Offset(x2.clamp(plot.left, plot.right), _y(b['midi'] as double)),
          c._voiceColor(b['on_target'] == true, b['dir'] as int),
          fade,
        ));
      }
      _paintSegments(canvas, segs, glowW, lineW, 0.28, 0.96);
    } else {
      final r = _paintTargetBars(canvas, narrow);
      activeMidi = r.$1;
      activeY = r.$2;

      // Free-tuner rolling oscilloscope: right-anchored vertical NOW line
      canvas.drawLine(Offset(dotX, plot.top), Offset(dotX, plot.bottom),
          _stroke(Colors.white.withValues(alpha: 0.16), 1.6)..strokeCap = StrokeCap.butt);

      final span = math.max(40.0, dotX - plot.left);
      final stepDx = span / (VocalPitchLaneController.maxTrail - 1);
      final n = c._trail.length;
      final segs = <(Offset, Offset, Color, double)>[];
      for (var i = 1; i < n; i++) {
        final a = c._trail[i - 1], b = c._trail[i];
        if (a['detected'] != true || b['detected'] != true) continue;
        final ageA = (n - 1 - (i - 1)).toDouble();
        final ageB = (n - 1 - i).toDouble();
        final x1 = dotX - ageA * stepDx;
        final x2 = dotX - ageB * stepDx;
        if (x2 < plot.left) continue;
        final fade = (1.0 - (ageB / VocalPitchLaneController.maxTrail) * 0.72).clamp(0.25, 1.0);
        segs.add((
          Offset(math.max(plot.left, x1), _y(a['midi'] as double)),
          Offset(x2, _y(b['midi'] as double)),
          c._voiceColor(b['on_target'] == true, b['dir'] as int),
          fade,
        ));
      }
      _paintSegments(canvas, segs, glowW, lineW, 0.28, 0.96);
    }

    _paintVoice(canvas, dotX, activeMidi, activeY, nowX, pxPerSec);
    _paintHeaderAndFooter(canvas, size, narrow, leftPad, rightPad, activeMidi);
    canvas.restore();
  }

  void _paintGrid(Canvas canvas, bool narrow, double leftPad) {
    final plot = _plot;
    final minGap = compact ? 16.0 : 18.0;
    final axisFs = compact ? 12.0 : 13.0;
    var lastY = 99999.0;
    for (var m = c._minMidi.ceil(); m <= c._maxMidi.floor(); m++) {
      if (MusicTheory.isBlackKey(m)) continue;
      final y = _y(m.toDouble());
      final isC = MusicTheory.posMod(m, 12) == 0;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = Colors.white.withValues(alpha: isC ? 0.18 : 0.08)
          ..strokeWidth = isC ? 1.4 : 1.0,
      );
      if (y < plot.top + 8.0 || y > plot.bottom - 8.0) continue;
      // Yield to an adjacent C just 1 semitone above (let C4 show instead of B3)
      if (!isC && MusicTheory.posMod(m + 1, 12) == 0 && m + 1 <= c._maxMidi) {
        final ny = _y((m + 1).toDouble());
        if (ny >= plot.top + 8.0 && (y - ny).abs() < minGap) continue;
      }
      if ((y - lastY).abs() >= minGap) {
        lastY = y;
        final x = narrow ? 6.0 : 8.0;
        _text(canvas, MusicTheory.midiToFullName(m),
            x: x,
            cy: y,
            maxW: leftPad - x - (narrow ? 4.0 : 6.0),
            size: axisFs,
            color: isC ? const Color(0xFFD5E0F5) : const Color(0xFF9AAAD0));
      }
    }
  }

  void _paintSegments(Canvas canvas, List<(Offset, Offset, Color, double)> segs,
      double glowW, double coreW, double glowA, double coreA) {
    for (final s in segs) {
      canvas.drawLine(s.$1, s.$2, _stroke(s.$3.withValues(alpha: glowA * s.$4), glowW));
    }
    for (final s in segs) {
      canvas.drawLine(s.$1, s.$2, _stroke(s.$3.withValues(alpha: coreA * s.$4), coreW));
    }
  }

  (int?, double) _paintTargetBars(Canvas canvas, bool narrow) {
    int? activeMidi;
    var activeY = -1.0;
    if (c._freeTuner || c._targetMidis.isEmpty) return (activeMidi, activeY);
    final plot = _plot;
    final n = c._targetMidis.length;
    final win = c.visibleTargetWindow(maxVisible: 8);
    final visCount = math.max(1, win.end - win.start);
    final span = math.max(1.0, c._maxMidi - c._minMidi);
    final segW = plot.width / visCount;
    final barGap = narrow ? 3.0 : 5.0;
    final bw = math.max(16.0, segW - barGap);
    final barH = (plot.height / math.max(6.0, span) * 1.45)
        .clamp(compact ? 22.0 : 28.0, compact ? 28.0 : 34.0)
        .toDouble();

    final fs = compact ? 13.0 : (narrow && visCount >= 7 ? 13.5 : 15.0);
    final center = bw < 76.0;
    final maxW = math.max(12.0, center ? bw - 4.0 : bw - 10.0);

    // Choose ONE uniform label format tier across the visible phrase window.
    bool hasAnyLyric = false;
    bool allLyricsWithNoteFit = true;
    for (var i = win.start; i < win.end; i++) {
      final lyric = i < c._lyrics.length ? c._lyrics[i].trim() : '';
      if (lyric.isNotEmpty) {
        hasAnyLyric = true;
        final full = c.formatNoteName(c._targetMidis[i]);
        if (CanvasText.measure('$lyric · $full', size: fs).width > maxW) {
          allLyricsWithNoteFit = false;
        }
      }
    }
    int noteTier = 3;
    for (var tier = 0; tier < 3; tier++) {
      var fitsAll = true;
      for (var i = win.start; i < win.end; i++) {
        final tm = c._targetMidis[i];
        final full = c.formatNoteName(tm);
        final solf = c.solfegeFor(tm);
        final cand = tier == 0
            ? '$full ($solf)'
            : (tier == 1 ? '$full $solf' : full);
        if (CanvasText.measure(cand, size: fs).width > maxW) {
          fitsAll = false;
          break;
        }
      }
      if (fitsAll) {
        noteTier = tier;
        break;
      }
    }

    for (var i = win.start; i < win.end; i++) {
      final tm = c._targetMidis[i];
      final ty = _y(tm.toDouble());
      final revealed = c.isBarRevealed(i);
      if (i == c._currentStep && !c._completed) {
        activeMidi = tm;
        if (revealed) activeY = ty;
      }
      if (!revealed) continue;

      final slot = i - win.start;
      final bx = plot.left + slot * segW + barGap * 0.5;
      final rect = Rect.fromLTWH(bx, ty - barH * 0.5, bw, barH);

      var col = const Color(0xFF4D5C82);
      if (i < c._currentStep) {
        col = UITheme.green;
      } else if (i == c._currentStep && !c._completed) {
        col = UITheme.lighten(UITheme.purple, 0.08 * (0.5 + 0.5 * math.sin(c._pulse * 6.0)));
      }
      canvas.drawRect(rect, Paint()..color = col.withValues(alpha: 0.38));
      if (i == c._currentStep && !c._completed && c._holdProgress > 0.0) {
        final fw = bw * (c._holdProgress / c._holdRequired).clamp(0.0, 1.0);
        canvas.drawRect(Rect.fromLTWH(bx, rect.top, fw, barH),
            Paint()..color = UITheme.green.withValues(alpha: 0.68));
      }
      canvas.drawRect(rect, _stroke(col, 2.4)..strokeCap = StrokeCap.butt);

      final full = c.formatNoteName(tm);
      final solf = c.solfegeFor(tm);
      final lyric = i < c._lyrics.length ? c._lyrics[i].trim() : '';
      final String label;
      if (hasAnyLyric && lyric.isNotEmpty) {
        label = allLyricsWithNoteFit ? '$lyric · $full' : lyric;
      } else {
        label = switch (noteTier) {
          0 => '$full ($solf)',
          1 => '$full $solf',
          2 => full,
          _ => c.formatShortNoteName(tm),
        };
      }
      final double labelLeft = center ? bx + 2 : bx + 14.0;
      final double labelMaxW = math.max(12.0, center ? bw - 4.0 : bw - 18.0);
      _text(canvas, label,
          x: labelLeft,
          cy: ty,
          maxW: labelMaxW,
          size: fs,
          color: Colors.white,
          align: center ? TextAlign.center : TextAlign.left);
    }

    // Subtle page indicator when a long phrase is windowed (> 8 bars).
    if (win.start > 0 || win.end < n) {
      final pageTag = '${win.start + 1}–${win.end} / $n';
      final pw = CanvasText.measure(pageTag, size: 10.5).width + 10.0;
      final pr = Rect.fromLTWH(plot.right - pw - 4.0, plot.top + 4.0, pw, 16.0);
      _pill(canvas, pr, _darkPill.withValues(alpha: 0.82),
          border: const Color(0xFF6B7BA6).withValues(alpha: 0.6), borderW: 1.0);
      _text(canvas, pageTag,
          x: pr.left + 3, cy: pr.center.dy, maxW: pw - 6, size: 10.5,
          color: const Color(0xFFC4D2EE), align: TextAlign.center);
    }
    return (activeMidi, activeY);
  }

  (int?, double) _paintKaraokeBars(Canvas canvas, bool narrow, double nowX, double pxPerSec) {
    final plot = _plot;
    int? activeMidi;
    var activeY = -1.0;
    final barH = compact ? (narrow ? 22.0 : 20.0) : (narrow ? 30.0 : 24.0);
    final fs = compact ? 12.0 : (narrow ? 15.0 : 13.0);
    final activeIdx = c._completed ? -1 : c._activeEventIndex();
    for (var i = 0; i < c._events.length; i++) {
      final ev = c._events[i];
      final bx = nowX + (ev.start - c._playTime) * pxPerSec;
      final bw = math.max(narrow ? 30.0 : 24.0, ev.duration * pxPerSec - 3.0);
      if (bx + bw < plot.left || bx > plot.right) continue;
      final by = _y(ev.midi.toDouble());
      final isActive = i == activeIdx;
      if (isActive) {
        activeMidi = ev.midi;
        activeY = by;
      }
      var col = isActive ? UITheme.purple : const Color(0xFF4F6496);
      if (i < c._hits.length && c._hits[i] >= 2) col = UITheme.green;
      final past = ev.end < c._playTime && !(i < c._hits.length && c._hits[i] >= 2);
      final alphaMul = past ? 0.6 : 1.0;
      final visX = math.max(plot.left, bx);
      final visEnd = math.min(plot.right, bx + bw);
      if (visEnd <= visX) continue;
      final r = Rect.fromLTRB(visX, by - barH * 0.5, visEnd, by + barH * 0.5);
      canvas.drawRect(r, Paint()..color = col.withValues(alpha: (narrow ? 0.50 : 0.42) * alphaMul));
      canvas.drawRect(r, _stroke(col.withValues(alpha: alphaMul), narrow ? 2.2 : 2.0)..strokeCap = StrokeCap.butt);
      if (visEnd - visX > 24.0) {
        final lyr = ev.lyric.isEmpty ? c.formatNoteName(ev.midi) : ev.lyric;
        _text(canvas, lyr, x: visX + 5.0, cy: by, maxW: visEnd - visX - 9.0, size: fs, color: Colors.white);
      }
    }
    return (activeMidi, activeY);
  }

  void _paintVoice(Canvas canvas, double dotX, int? activeMidi, double activeY,
      double nowX, double pxPerSec) {
    if (c._voiceAlpha <= 0.02 || c._smoothMidi < 0.0) return;
    final plot = _plot;
    final vy = _y(c._smoothMidi);
    final vCol = c._voiceColor(c._lastOnTarget, c._lastDir);
    final a = c._voiceAlpha;

    // Dashed horizontal voice-level guide line
    var dx = c._karaoke ? math.max(plot.left, nowX - 36.0) : plot.left;
    final dEnd = c._karaoke ? math.min(plot.right, nowX + pxPerSec * 1.4) : plot.right;
    final dashPaint = Paint()
      ..color = vCol.withValues(alpha: 0.34 * a)
      ..strokeWidth = 1.8;
    while (dx < dEnd) {
      canvas.drawLine(Offset(dx, vy), Offset(math.min(dEnd, dx + 7.0), vy), dashPaint);
      dx += 13.0;
    }

    // Vertical tether + ▲/▼ arrow toward the active target when off-pitch
    final activeHidden = c.isActiveTargetHidden;
    if (activeMidi != null && !activeHidden && activeY >= 0.0 && !c._lastOnTarget && (vy - activeY).abs() > 10.0) {
      canvas.drawLine(Offset(dotX, vy), Offset(dotX, activeY), _stroke(vCol.withValues(alpha: 0.45 * a), 2.4));
      final dir = activeY < vy ? -1.0 : 1.0;
      final tipY = vy + dir * (compact ? 16.0 : 21.0);
      final tri = Path()
        ..moveTo(dotX, tipY + dir * 7.0)
        ..lineTo(dotX - 6.0, tipY)
        ..lineTo(dotX + 6.0, tipY)
        ..close();
      canvas.drawPath(tri, Paint()..color = vCol.withValues(alpha: 0.92 * a));
    }

    // Luminous Voice Dot (pulse halo + bold core + white center)
    final dotR = compact ? 9.0 : 12.0;
    final haloR = dotR + 6.5 + 2.0 * math.sin(c._pulse * 8.0);
    final center = Offset(dotX, vy);
    canvas.drawCircle(center, haloR, Paint()..color = vCol.withValues(alpha: 0.30 * a));
    canvas.drawCircle(center, dotR, Paint()..color = vCol.withValues(alpha: 0.98 * a));
    canvas.drawCircle(center, dotR * 0.44, Paint()..color = Colors.white.withValues(alpha: 0.98 * a));

    // Floating live pitch pill (e.g. `D4 ✓`)
    if (c._lastNoteLabel.isNotEmpty) {
      var sym = '';
      if (activeMidi != null && !activeHidden && !c._lastOnTarget) {
        sym = c._lastDir < 0 ? ' ▲' : ' ▼';
      } else if (c._lastOnTarget) {
        sym = ' ✓';
      }
      final tag = '${c._lastNoteLabel}$sym';
      final fs = compact ? 12.0 : 14.0;
      final tagW = (CanvasText.measure(tag, size: fs).width + 16.0).clamp(44.0, 98.0).toDouble();
      final tagH = compact ? 22.0 : 26.0;
      double tagX;
      double tagY;
      // In target-bar mode, float the pill cleanly ABOVE (or below) the active bar so
      // it never covers the bar's note/solfège text!
      final avoidTargetBar = !c._freeTuner &&
          !c._glide &&
          !c._karaoke &&
          activeMidi != null &&
          !activeHidden &&
          activeY >= 0.0 &&
          (vy - activeY).abs() < 26.0;
      if (avoidTargetBar) {
        tagX = (dotX - tagW * 0.5).clamp(plot.left + 4.0, math.max(plot.left + 4.0, plot.right - tagW - 4.0)).toDouble();
        final aboveY = activeY - (compact ? 14.0 : 18.0) - tagH - 4.0;
        final belowY = activeY + (compact ? 14.0 : 18.0) + 4.0;
        tagY = aboveY >= plot.top + 3.0
            ? aboveY
            : math.min(plot.bottom - tagH - 3.0, belowY);
      } else {
        tagX = dotX + dotR + 8.0;
        if (tagX + tagW > plot.right - 3.0) {
          tagX = math.max(plot.left + 3.0, dotX - dotR - tagW - 8.0);
        }
        tagY = (vy - tagH * 0.5)
            .clamp(plot.top + 3.0, math.max(plot.top + 3.0, plot.bottom - tagH - 3.0))
            .toDouble();
      }
      final r = Rect.fromLTWH(tagX, tagY, tagW, tagH);
      _pill(canvas, r, _darkPill.withValues(alpha: 0.92 * a),
          border: vCol.withValues(alpha: 0.90 * a), borderW: 1.8);
      _text(canvas, tag,
          x: tagX + 4, cy: r.center.dy, maxW: tagW - 8, size: fs,
          color: Colors.white.withValues(alpha: a), align: TextAlign.center);
    }
  }

  void _paintGlideCurve(Canvas canvas, double x0, double x1, bool narrow) {
    const segments = 48;
    final plot = _plot;
    final path = Path();
    for (var i = 0; i <= segments; i++) {
      final u = i / segments;
      final p = Offset(x0 + (x1 - x0) * u, _y(c._glideMidiAt(u)));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    const gp = VocalPitchLaneController.colGlidePath;
    canvas.drawPath(path, _stroke(gp.withValues(alpha: 0.24), 14.0));
    canvas.drawPath(path, _stroke(gp.withValues(alpha: 0.72), 5.0));

    // Traced live progress glow up to sirenProgress
    final prog = c._gProgress;
    if (prog > 0.005) {
      final pc = c._completed ? VocalPitchLaneController.colGlideGold : VocalPitchLaneController.colVoiceLock;
      final maxSeg = (prog * segments).ceil().clamp(1, segments);
      final pp = Path();
      for (var i = 0; i <= maxSeg; i++) {
        final u = math.min(prog, i / segments);
        final p = Offset(x0 + (x1 - x0) * u, _y(c._glideMidiAt(u)));
        if (i == 0) {
          pp.moveTo(p.dx, p.dy);
        } else {
          pp.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(pp, _stroke(pc.withValues(alpha: 0.34), 15.0));
      canvas.drawPath(pp, _stroke(pc.withValues(alpha: 0.98), 5.4));
    }

    // 3 milestone rings: Start (u=0) -> Peak (u=0.5) -> Home (u=1)
    final milestones = [
      (0.0, c._gStart, 'Start'),
      (0.5, c._gPeak, 'Peak'),
      (1.0, c._gEnd, c._gEnd == c._gStart ? 'Home' : 'End'),
    ];
    final ringR = compact ? 11.0 : 15.0;
    final upward = c._gPeak >= c._gStart;
    const lock = VocalPitchLaneController.colVoiceLock;
    const gold = VocalPitchLaneController.colGlideGold;
    const ringFill = Color.fromRGBO(36, 43, 69, 1.0);
    for (var idx = 0; idx < milestones.length; idx++) {
      final (mu, mm, tag) = milestones[idx];
      final pos = Offset(x0 + (x1 - x0) * mu, _y(mm.toDouble()));
      final done = idx < c._gStage;
      final active = idx == c._gStage && !c._completed;
      if (done) {
        canvas.drawCircle(pos, ringR + 6.0, Paint()..color = lock.withValues(alpha: 0.28));
        canvas.drawCircle(pos, ringR, Paint()..color = lock.withValues(alpha: 0.94));
        canvas.drawCircle(pos, ringR, _stroke(Colors.white, 2.4));
        // Small white check inside completed milestones
        final s = ringR * 0.42;
        final check = Path()
          ..moveTo(pos.dx - s, pos.dy + s * 0.05)
          ..lineTo(pos.dx - s * 0.25, pos.dy + s * 0.75)
          ..lineTo(pos.dx + s, pos.dy - s * 0.6);
        canvas.drawPath(check, _stroke(Colors.white, compact ? 2.2 : 2.8));
      } else if (active) {
        final pr = ringR + 5.5 + 2.5 * math.sin(c._pulse * 7.0);
        canvas.drawCircle(pos, pr, Paint()..color = gold.withValues(alpha: 0.30));
        canvas.drawCircle(pos, ringR, Paint()..color = ringFill.withValues(alpha: 0.94));
        canvas.drawCircle(pos, ringR, _stroke(gold, 3.2));
      } else {
        canvas.drawCircle(pos, ringR, Paint()..color = ringFill.withValues(alpha: 0.88));
        canvas.drawCircle(pos, ringR, _stroke(gp.withValues(alpha: 0.90), 2.6));
      }

      final note = c.formatNoteName(mm);
      final lbl = narrow ? note : '$tag $note';
      final fs = compact ? 12.0 : 14.0;
      final pillH = compact ? 19.0 : 21.0;
      final lw = math.min(CanvasText.measure(lbl, size: fs).width + 14.0, plot.width - 6.0);
      final lx = (pos.dx - lw * 0.5).clamp(plot.left + 3.0, math.max(plot.left + 3.0, plot.right - lw - 3.0)).toDouble();
      // Peak outside the arch crest, Start/Home outside the arch feet.
      final preferAbove = upward ? idx == 1 : idx != 1;
      double py;
      if (preferAbove) {
        py = pos.dy - ringR - pillH - 4.0;
        if (py < plot.top + 2.0) py = math.min(plot.bottom - pillH - 2.0, pos.dy + ringR + 5.0);
      } else {
        py = pos.dy + ringR + 5.0;
        if (py + pillH > plot.bottom - 2.0) py = math.max(plot.top + 2.0, pos.dy - ringR - pillH - 4.0);
      }
      final lc = done ? lock : (active ? gold : const Color(0xFFE4ECFA));
      final r = Rect.fromLTWH(lx, py, lw, pillH);
      _pill(canvas, r, _darkPill.withValues(alpha: 0.86), border: lc.withValues(alpha: 0.5), borderW: 1.2);
      _text(canvas, lbl, x: lx + 3, cy: r.center.dy, maxW: lw - 6, size: fs, color: lc, align: TextAlign.center);
    }
  }

  void _paintHeaderAndFooter(Canvas canvas, Size size, bool narrow, double leftPad,
      double rightPad, int? activeMidi) {
    final w = size.width;
    final h = size.height;
    final (statusText, statusCol) = c._status(narrow);

    // Bottom MIC meter geometry (hidden in compact mode).
    final meterW0 = math.min(narrow ? 160.0 : 180.0, w * 0.45);
    var meterX = leftPad;
    var meterW = meterW0;
    if (c._karaoke) {
      final nowX = _plot.left + _plot.width * VocalPitchLaneController._karaokePastFrac;
      meterX = nowX + 60.0;
      meterW = math.min(narrow ? 108.0 : 140.0, w * 0.3);
    }
    final meterEnd = meterX + meterW;

    // Header-right group: target badge (always when a target is active) + coach hint (compact).
    final headerCy = compact ? 13.5 : 17.0;
    final headerFs = compact ? 13.0 : 15.0;
    var rightEdge = w - 12.0;

    if (c._coachHint.isNotEmpty) {
      final fs = compact ? 11.0 : 12.0;
      final hh = compact ? 17.0 : 18.0;
      final maxW = compact ? math.min(170.0, w * 0.42) : (w - rightPad - meterEnd - 10.0);
      if (maxW >= 56.0) {
        final hw = math.min(maxW, CanvasText.measure(c._coachHint, size: fs).width + 14.0);
        final hx = w - rightPad - hw;
        final hy = compact ? 5.0 : h - hh - 4.0;
        final r = Rect.fromLTWH(hx, hy, hw, hh);
        _pill(canvas, r, _darkPill.withValues(alpha: 0.90),
            border: c._coachHintColor.withValues(alpha: 0.70), borderW: 1.2);
        _text(canvas, c._coachHint, x: hx + 5, cy: r.center.dy, maxW: hw - 10, size: fs,
            color: c._coachHintColor, align: TextAlign.center);
        if (compact) rightEdge = hx - 8.0;
      }
    }

    if (activeMidi != null) {
      final fs = compact ? 12.0 : 14.0;
      final bh = compact ? 19.0 : 24.0;
      final available = rightEdge - 12.0;
      String label;
      if (c.isActiveTargetHidden) {
        label = 'NOTE: ? — Listen & Echo!';
        if (CanvasText.measure(label, size: fs).width + 18.0 > available - 90.0) {
          label = 'NOTE: ?';
        }
      } else {
        final full = c.formatNoteName(activeMidi);
        final solf = c.solfegeFor(activeMidi);
        label = 'NOTE: $full ($solf)';
        // Keep room for the status line: fall back to the short form when tight.
        if (CanvasText.measure(label, size: fs).width + 18.0 > available - 110.0) label = '$full ($solf)';
        if (CanvasText.measure(label, size: fs).width + 18.0 > available - 60.0) label = full;
      }
      final bw = math.min(CanvasText.measure(label, size: fs).width + 18.0, math.max(0.0, available - 40.0));
      if (bw >= 30.0) {
        final bx = rightEdge - bw;
        final r = Rect.fromLTWH(bx, headerCy - bh * 0.5, bw, bh);
        _pill(canvas, r, const Color(0xFF343D56),
            border: const Color(0xFFE3A845).withValues(alpha: 0.75), borderW: 1.4);
        _text(canvas, label, x: bx + 4, cy: r.center.dy, maxW: bw - 8, size: fs,
            color: const Color(0xFFF8DF95), align: TextAlign.center);
        rightEdge = bx - 8.0;
      }
    }

    _text(canvas, statusText,
        x: 12.0, cy: headerCy, maxW: math.max(40.0, rightEdge - 12.0), size: headerFs, color: statusCol);

    if (!compact) {
      final footerCy = _plot.bottom + (h - _plot.bottom) * 0.5;
      final my = footerCy - 3.5;
      final mr = Rect.fromLTWH(meterX, my, meterW, 7.0);
      canvas.drawRect(mr, Paint()..color = const Color(0xFF303A58));
      final level = (c._rms * 6.5).clamp(0.0, 1.0);
      canvas.drawRect(Rect.fromLTWH(meterX, my, meterW * level, 7.0),
          Paint()..color = level > 0.08 ? UITheme.green : UITheme.blue);
      final micX = c._karaoke ? meterX - 36.0 : (narrow ? 8.0 : 12.0);
      _text(canvas, 'MIC', x: micX, cy: footerCy, maxW: 32.0, size: 11, color: const Color(0xFF9AA8C7));
    }
  }

  @override
  bool shouldRepaint(covariant _VocalPitchLanePainter oldDelegate) =>
      oldDelegate.c != c || oldDelegate.compact != compact;
}

// ---------------------------------------------------------------------------
// Text & pill helpers (single-line, ellipsis-fitted — never overflow).
// ---------------------------------------------------------------------------

void _text(
  Canvas canvas,
  String s, {
  required double x,
  required double cy,
  required double maxW,
  double size = 14,
  Color color = Colors.white,
  TextAlign align = TextAlign.left,
}) {
  if (s.isEmpty || maxW < 6.0) return;
  CanvasText.paintInRect(canvas, s, Rect.fromLTWH(x, cy, maxW, 0),
      size: size, color: color, align: align);
}

void _pill(Canvas canvas, Rect r, Color fill, {Color? border, double borderW = 0}) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.5));
  canvas.drawRRect(rr, Paint()..color = fill);
  if (border != null && borderW > 0) {
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderW
        ..color = border,
    );
  }
}
