import 'package:flutter/material.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';

/// One acoustic tone/technique coaching result (mirrors Godot
/// `AcousticCoach._make_result`): `issue`, `severity` (`good` | `hint` | `warn`),
/// short uppercase `badge`, physical `tip` and accent `color`.
@immutable
class ToneCoachAdvice {
  const ToneCoachAdvice({
    required this.issue,
    required this.severity,
    required this.badge,
    required this.tip,
    required this.color,
  });

  const ToneCoachAdvice.idle([String message = ToneCoachPill.defaultIdleText])
      : issue = 'idle',
        severity = 'good',
        badge = 'TONE COACH',
        tip = message,
        color = UITheme.textMuted;

  factory ToneCoachAdvice.fromMap(Map<String, dynamic> m) {
    final col = m['color'];
    return ToneCoachAdvice(
      issue: (m['issue'] ?? 'good').toString(),
      severity: (m['severity'] ?? 'good').toString(),
      badge: (m['badge'] ?? 'TONE TIP').toString(),
      tip: (m['tip'] ?? '').toString(),
      color: col is Color ? col : UITheme.orange,
    );
  }

  final String issue;
  final String severity;
  final String badge;
  final String tip;
  final Color color;

  bool get isIdle => issue == 'idle';
  bool get isGood => severity == 'good';
  bool get isStrong => severity == 'warn';

  Map<String, dynamic> toMap() => {
        'issue': issue,
        'severity': severity,
        'badge': badge,
        'tip': tip,
        'color': color,
      };

  @override
  bool operator ==(Object other) =>
      other is ToneCoachAdvice &&
      other.issue == issue &&
      other.severity == severity &&
      other.badge == badge &&
      other.tip == tip &&
      other.color == color;

  @override
  int get hashCode => Object.hash(issue, severity, badge, tip, color);
}

/// Smoothed live tone-coach state (port of Godot `ToneCoachPill.feed_pitch`
/// debounce logic): strong `warn` issues show instantly, `hint` issues need 2
/// consecutive frames, healthy tone needs 3 good frames to clear a tip, and
/// silence returns to idle after a short grace period.
class ToneCoachController extends ChangeNotifier {
  ToneCoachController();

  ToneCoachAdvice _advice = const ToneCoachAdvice.idle();
  String _pendingIssue = '';
  int _pendingCount = 0;
  int _goodStreak = 0;
  int _idleStreak = 0;

  ToneCoachAdvice get advice => _advice;
  bool get isIssueActive => !_advice.isGood;

  void reset() {
    _pendingIssue = '';
    _pendingCount = 0;
    _goodStreak = 0;
    _idleStreak = 0;
    setIdle();
  }

  void setIdle([String message = ToneCoachPill.defaultIdleText]) {
    _set(ToneCoachAdvice.idle(message.isEmpty ? ToneCoachPill.defaultIdleText : message));
  }

  /// Feeds one evaluated advice frame and returns the currently displayed advice.
  ToneCoachAdvice feedAdvice(ToneCoachAdvice a) {
    if (!a.isGood) {
      _goodStreak = 0;
      _idleStreak = 0;
      if (a.issue == _pendingIssue) {
        _pendingCount += 1;
      } else {
        _pendingIssue = a.issue;
        _pendingCount = 1;
      }
      if (a.isStrong || _pendingCount >= 2) _set(a);
    } else if (a.isIdle) {
      _pendingIssue = '';
      _pendingCount = 0;
      _goodStreak = 0;
      _idleStreak += 1;
      final curGood = _advice.isGood;
      if ((!curGood && _idleStreak >= 2) ||
          (curGood && _idleStreak >= 4) ||
          _advice.isIdle) {
        setIdle();
      }
    } else {
      _pendingIssue = '';
      _pendingCount = 0;
      _idleStreak = 0;
      _goodStreak += 1;
      if (_advice.isGood || _goodStreak >= 3) {
        _set(ToneCoachAdvice(
          issue: 'good',
          severity: 'good',
          badge: a.badge.isEmpty ? 'CLEAR TONE' : a.badge,
          tip: a.tip,
          color: UITheme.green,
        ));
      }
    }
    return _advice;
  }

  void _set(ToneCoachAdvice a) {
    if (a == _advice) return;
    _advice = a;
    notifyListeners();
  }
}

/// Calm warm-parchment 1-row Acoustic Tone & Technique Coach pill (~38dp tall).
///
/// Shows a color-coded badge (e.g. `STEADY BOW`, `WARM AIR`, `CLEAR TONE`)
/// plus a short physical coaching tip for Violin / Cello / Flute / Dizi /
/// Trumpet / Voice (and safe generic tips for every other instrument).
/// Never acts as a pitch bar, so it is safe under the 3-tier notation policy.
class ToneCoachPill extends StatelessWidget {
  const ToneCoachPill({
    super.key,
    this.advice,
    this.controller,
    this.autoHideWhenGood = false,
    this.compact = false,
  });

  static const String defaultIdleText = 'Tone Coach Ready — listening for clear sound';

  /// Static advice to display (ignored when [controller] is supplied).
  final ToneCoachAdvice? advice;
  final ToneCoachController? controller;
  final bool autoHideWhenGood;
  final bool compact;

  /// Healthy-tone praise per instrument family.
  static ToneCoachAdvice goodAdviceFor(String instrumentId) {
    String badge = 'CLEAR TONE';
    String tip = 'Lovely clear, ringing sound — keep it up!';
    switch (instrumentId) {
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        tip = 'Smooth, ringing bow — keep the contact point steady.';
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        badge = 'WARM AIR';
        tip = 'Warm, focused air stream — beautiful tone!';
      case MusicTheory.instrumentTrumpet:
        tip = 'Centered, ringing buzz — relaxed lips, steady air.';
      case MusicTheory.instrumentVoice:
        tip = 'Relaxed, supported voice — lovely resonance!';
    }
    return ToneCoachAdvice(
      issue: 'good',
      severity: 'good',
      badge: badge,
      tip: tip,
      color: UITheme.green,
    );
  }

  /// Instrument-specific technique tips (1:1 with the Godot instrument modules).
  static List<ToneCoachAdvice> techniqueTipsFor(String instrumentId) {
    ToneCoachAdvice t(String issue, String sev, String badge, String tip, Color c) =>
        ToneCoachAdvice(issue: issue, severity: sev, badge: badge, tip: tip, color: c);
    switch (instrumentId) {
      case MusicTheory.instrumentViolin:
      case MusicTheory.instrumentCello:
        return [
          t('bow_too_hard', 'warn', 'LIGHTER BOW',
              'Ease the arm weight — let the bow glide, not press.', UITheme.orange),
          t('bow_too_light', 'hint', 'SINK BOW',
              'Sink a little arm weight into the string for a fuller tone.', UITheme.blue),
          t('unsteady_bow', 'hint', 'STEADY BOW',
              'Keep bow speed even and the contact point between bridge & fingerboard.',
              UITheme.purple),
        ];
      case MusicTheory.instrumentFlute:
      case MusicTheory.instrumentDizi:
        return [
          t('overblow_octave', 'warn', 'SOFTER AIR',
              'Jumped an octave — relax and slow your air stream.', UITheme.orange),
          t('blowing_too_hard', 'warn', 'GENTLER BREATH',
              'Use warm, gentle air — like fogging a window.', UITheme.orange),
          t('breathy_air', 'hint', 'FOCUS AIR',
              'Narrow your lips and aim the air across the embouchure hole.', UITheme.teal),
        ];
      case MusicTheory.instrumentTrumpet:
        return [
          t('high_partial', 'warn', 'RELAX LIPS',
              'Popped to a higher partial — relax the lips and lower air speed.',
              UITheme.orange),
          t('blowing_too_hard', 'warn', 'EASE UP',
              'Too much pressure — let a steady column of air do the work.', UITheme.red),
          t('weak_buzz', 'hint', 'STEADY AIR',
              'Firm up the buzz with steady breath support from your belly.', UITheme.blue),
        ];
      case MusicTheory.instrumentVoice:
        return [
          t('pushing_voice', 'warn', 'EASY BREATH',
              "You're pushing — drop the jaw and let breath carry the note.", UITheme.orange),
          t('breathy_voice', 'hint', 'DEEPER BREATH',
              'Breathe low into your belly and connect the tone.', UITheme.blue),
          t('shaky_pitch', 'hint', 'STEADY TONE',
              'Hold the note on a steady, supported stream of air.', UITheme.purple),
        ];
      case MusicTheory.instrumentGuitar:
      case MusicTheory.instrumentUkulele:
        return [
          t('fret_buzz', 'hint', 'FRET BUZZ',
              'Press just behind the fret wire with your fingertip.', UITheme.orange),
          t('too_much_pressure', 'hint', 'LIGHTER FINGER',
              'Ease finger pressure slightly — the note will ring truer.', UITheme.blue),
        ];
      case MusicTheory.instrumentPiano:
        return [
          t('too_loud', 'warn', 'SOFTER TOUCH',
              'Let your arm weight drop gently into the keys.', UITheme.orange),
        ];
    }
    return [
      t('too_loud', 'warn', 'SOFTER TONE',
          'A little gentler — the microphone is clipping.', UITheme.orange),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl != null) {
      return ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) => _buildPill(ctrl.advice),
      );
    }
    return _buildPill(advice ?? const ToneCoachAdvice.idle());
  }

  Widget _buildPill(ToneCoachAdvice a) {
    if (autoHideWhenGood && a.isGood) {
      return const SizedBox.shrink();
    }
    final Color outerBg;
    final Color outerBorder;
    final Color pillBg;
    final Color badgeFg;
    final Color tipFg;
    double bottomBorder = 1;
    if (a.isIdle) {
      outerBg = UITheme.bgSubtle;
      outerBorder = UITheme.borderHairline;
      pillBg = UITheme.progressTrack;
      badgeFg = UITheme.textMuted;
      tipFg = UITheme.textMuted;
    } else if (a.isGood) {
      outerBg = UITheme.sageTint;
      outerBorder = UITheme.green.withValues(alpha: 0.35);
      pillBg = UITheme.green;
      badgeFg = Colors.white;
      tipFg = UITheme.textDark;
    } else {
      final strong = a.isStrong;
      outerBg = Color.lerp(a.color, UITheme.bgSurface, strong ? 0.84 : 0.88)!;
      outerBorder = a.color.withValues(alpha: strong ? 0.58 : 0.42);
      pillBg = a.color;
      badgeFg = Colors.white;
      tipFg = UITheme.textDark;
      bottomBorder = 2;
    }

    return Semantics(
      liveRegion: true,
      label: '${a.badge}: ${a.tip}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: BoxConstraints(minHeight: compact ? 34 : 38),
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 6),
        decoration: BoxDecoration(
          color: outerBg,
          borderRadius: BorderRadius.circular(14),
          border: Border(
            top: BorderSide(color: outerBorder),
            left: BorderSide(color: outerBorder),
            right: BorderSide(color: outerBorder),
            bottom: BorderSide(color: outerBorder, width: bottomBorder),
          ),
        ),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 150),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                a.badge,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(size: compact ? 10.5 : 11, color: badgeFg)
                    .copyWith(letterSpacing: 0.4),
              ),
            ),
            SizedBox(width: compact ? 8 : 10),
            Expanded(
              child: Text(
                a.tip,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: UITheme.bodyStyle(size: compact ? 12.5 : 13, color: tipFg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
