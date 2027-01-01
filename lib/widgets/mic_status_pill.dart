import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/mic_pitch_engine.dart';
import 'nav_icon_widget.dart';

/// Compact warm-parchment live microphone status & activity pill.
///
/// Strictly complies with the 3-tier instrument notation policy (AGENTS.md §4A):
/// this widget NEVER displays a cents gauge, tuning needle, or pitch bar. It
/// strictly reports whether the microphone is:
/// - **Paused for demo audio** (with a 1-tap `Play Now` skip button),
/// - **Permission-blocked / stopped** (with a 1-tap `Enable Mic` / `Retry Mic` CTA),
/// - **Starting**, or
/// - **Actively listening** (with a live 5-bar input loudness indicator, the
///   currently heard note name, and an optional hold-lock progress bar).
///
/// Zero idle ticker frames: repaints strictly on [MicPitchEngine] notifications
/// and cancels any one-shot demo-resume timer on [dispose].
class MicStatusPill extends StatefulWidget {
  const MicStatusPill({
    super.key,
    required this.instrumentId,
    this.targetLabel = '',
    this.holdProgress = 0.0,
    this.preferFlats = false,
    this.compact = false,
    this.isSuppressedOverride = false,
    this.onlyWhenAttentionNeeded = false,
    this.onSkipDemo,
    this.onEnableMic,
  });

  final String instrumentId;

  /// Optional short target hint (e.g. `D5`, `Note #2`, or empty for free play).
  final String targetLabel;

  /// Optional `0.0..1.0` hold-lock fill shown along the bottom edge while matching.
  final double holdProgress;

  /// Formats detected MIDI note names with flats when true.
  final bool preferFlats;

  /// Slimmer typography & copy for narrow `< 560dp` phones.
  final bool compact;

  /// Additional screen-local suppression flag (e.g. lesson prompt audio gating).
  final bool isSuppressedOverride;

  /// When true (used on Singing screens that already have the full twilight
  /// pitch lane + MIC meter), renders nothing while happily listening and only
  /// surfaces during demo suppression (`Play Now`) or mic errors (`Enable Mic`).
  final bool onlyWhenAttentionNeeded;

  /// Called when the user taps `Play Now` to cut prompt audio and listen immediately.
  final VoidCallback? onSkipDemo;

  /// Called when the user taps `Enable Mic` / `Retry Mic`. Defaults to calling
  /// `MicPitchEngine.instance.startListening(instrumentId: instrumentId)`.
  final VoidCallback? onEnableMic;

  @override
  State<MicStatusPill> createState() => _MicStatusPillState();
}

class _MicStatusPillState extends State<MicStatusPill> {
  Timer? _wakeTimer;

  @override
  void initState() {
    super.initState();
    MicPitchEngine.instance.addListener(_onEngineChanged);
    _scheduleSuppressionWakeIfNeeded();
  }

  @override
  void didUpdateWidget(covariant MicStatusPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSuppressedOverride != widget.isSuppressedOverride) {
      _scheduleSuppressionWakeIfNeeded();
    }
  }

  @override
  void dispose() {
    _wakeTimer?.cancel();
    _wakeTimer = null;
    MicPitchEngine.instance.removeListener(_onEngineChanged);
    super.dispose();
  }

  void _onEngineChanged() {
    if (!mounted) return;
    _scheduleSuppressionWakeIfNeeded();
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _scheduleSuppressionWakeIfNeeded() {
    _wakeTimer?.cancel();
    _wakeTimer = null;
    final rem = MicPitchEngine.instance.suppressionRemainingMs;
    if (rem > 0) {
      _wakeTimer = Timer(Duration(milliseconds: rem + 35), () {
        _wakeTimer = null;
        if (mounted) setState(() {});
      });
    }
  }

  void _handleEnableMic() {
    if (widget.onEnableMic != null) {
      widget.onEnableMic!();
    } else {
      unawaited(MicPitchEngine.instance.startListening(instrumentId: widget.instrumentId));
    }
  }

  void _handleSkipDemo() {
    if (widget.onSkipDemo != null) {
      widget.onSkipDemo!();
    } else {
      MicPitchEngine.instance.clearSuppression();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mic = MicPitchEngine.instance;
    final compact = widget.compact;
    final suppressed = mic.isSuppressed || widget.isSuppressedOverride;
    final hasError = !mic.isListening && mic.lastError.isNotEmpty;
    final starting = mic.isStarting;

    // 1. Demo playing / self-listening guard active
    if (suppressed && (mic.isListening || widget.isSuppressedOverride)) {
      final remSec = (mic.suppressionRemainingMs / 1000.0).ceil();
      final msg = compact
          ? (remSec > 0 ? 'Demo playing (${remSec}s)…' : 'Demo playing…')
          : 'Demo playing — mic resumes right after!';
      return _pillFrame(
        key: const Key('mic_status_suppressed'),
        bg: UITheme.goldTint,
        border: UITheme.yellow,
        compact: compact,
        child: Row(
          children: [
            const NavIconWidget('unmute', size: 16, color: UITheme.orangeShadow),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(size: compact ? 13 : 13.5, color: UITheme.orangeShadow),
              ),
            ),
            if (widget.onSkipDemo != null || mic.isSuppressed) ...[
              const SizedBox(width: 8),
              StorybookSoftButton(
                key: const Key('mic_skip_demo_btn'),
                label: 'Play Now',
                onPressed: _handleSkipDemo,
                tintBg: UITheme.bgSurface,
                textColor: UITheme.greenShadow,
                fontSize: compact ? 12 : 13,
                radius: 10,
                height: compact ? 28 : 34,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              ),
            ],
          ],
        ),
      );
    }

    // 2. Permission denied / error / not listening
    if (!mic.isListening) {
      final msg = hasError
          ? (compact ? 'Mic unavailable — tap Retry' : mic.lastError)
          : (compact ? 'Mic paused — tap to listen' : 'Microphone paused — tap Enable Mic to play along!');
      return _pillFrame(
        key: Key(hasError ? 'mic_status_error' : 'mic_status_off'),
        bg: hasError ? UITheme.roseTint : UITheme.bgSubtle,
        border: hasError ? UITheme.rose : UITheme.borderSoft,
        compact: compact,
        child: Row(
          children: [
            NavIconWidget('mic', size: 16, color: hasError ? UITheme.roseShadow : UITheme.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(
                  size: compact ? 12.5 : 13,
                  color: hasError ? UITheme.roseShadow : UITheme.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StorybookButton(
              key: const Key('mic_enable_btn'),
              label: hasError ? 'Retry Mic' : 'Enable Mic',
              onPressed: _handleEnableMic,
              fillColor: hasError ? UITheme.rose : UITheme.green,
              shadowColor: hasError ? UITheme.roseShadow : UITheme.greenShadow,
              fontSize: compact ? 12 : 13,
              radius: 10,
              height: compact ? 28 : 36,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            ),
          ],
        ),
      );
    }

    // 3. Starting up
    if (starting) {
      return _pillFrame(
        key: const Key('mic_status_starting'),
        bg: UITheme.skyTint,
        border: UITheme.blue,
        compact: compact,
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: UITheme.blueShadow),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Starting microphone…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(size: compact ? 13 : 13.5, color: UITheme.blueShadow),
              ),
            ),
          ],
        ),
      );
    }

    // 4. Happily listening!
    if (widget.onlyWhenAttentionNeeded) return const SizedBox.shrink();

    return ValueListenableBuilder<Map<String, dynamic>>(
      valueListenable: mic.latestPitch,
      builder: (context, info, _) {
        final detected = info['detected'] == true;
        final rms = (info['rms'] as num?)?.toDouble() ?? 0.0;
        final midiNearest = (info['midi_nearest'] as num?)?.toInt() ?? -1;
        final heard = detected && midiNearest >= 0
            ? MusicTheory.midiToFullName(midiNearest, preferFlats: widget.preferFlats)
            : (detected ? '${info['full_name'] ?? ''}' : '');
        final hearingSound = detected || rms >= 0.008;
        final hold = widget.holdProgress.clamp(0.0, 1.0);
        final tgt = widget.targetLabel.trim();

        final String status;
        if (detected && heard.isNotEmpty) {
          if (tgt.isNotEmpty) {
            status = compact ? 'Target $tgt · Heard $heard' : 'Mic Listening · Target $tgt · Hearing $heard';
          } else {
            status = compact ? 'Mic ON · Heard $heard' : 'Mic Listening · Hearing $heard';
          }
        } else if (rms >= 0.008) {
          status = tgt.isNotEmpty
              ? (compact ? 'Hearing sound… Play $tgt' : 'Mic Listening (hearing sound) · Play $tgt')
              : (compact ? 'Mic ON · Hearing sound…' : 'Mic Listening — hold a steady note!');
        } else {
          status = tgt.isNotEmpty
              ? (compact ? 'Mic Listening · Play $tgt' : 'Mic Listening · Play $tgt into your mic')
              : (compact ? 'Mic Listening' : 'Mic Listening — play your instrument!');
        }

        return _pillFrame(
          key: const Key('mic_status_listening'),
          bg: detected ? UITheme.sageTint : const Color(0xFFF3EFE4),
          border: detected ? UITheme.green : (hearingSound ? UITheme.teal : UITheme.borderSoft),
          compact: compact,
          holdProgress: hold,
          child: Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: detected ? UITheme.green : UITheme.red,
                ),
              ),
              const SizedBox(width: 7),
              _AudioLevelBars(rms: rms, activeColor: detected ? UITheme.green : UITheme.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyBoldStyle(
                    size: compact ? 13 : 13.5,
                    color: detected ? UITheme.greenShadow : UITheme.textDark,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _pillFrame({
    required Key key,
    required Color bg,
    required Color border,
    required bool compact,
    required Widget child,
    double holdProgress = 0.0,
  }) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 9 : 12,
              vertical: compact ? 4 : 7,
            ),
            child: child,
          ),
          if (holdProgress > 0.01)
            SizedBox(
              height: 4,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: holdProgress.clamp(0.0, 1.0),
                  child: Container(color: UITheme.green),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 5-bar raw loudness indicator so learners immediately see the mic is alive.
class _AudioLevelBars extends StatelessWidget {
  const _AudioLevelBars({required this.rms, required this.activeColor});

  final double rms;
  final Color activeColor;

  static const List<double> _thresholds = [0.005, 0.014, 0.035, 0.08, 0.16];
  static const List<double> _heights = [6, 9, 12, 15, 18];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < _thresholds.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Container(
              width: 3,
              height: _heights[i],
              decoration: BoxDecoration(
                color: rms >= _thresholds[i]
                    ? activeColor
                    : UITheme.borderSoft.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
