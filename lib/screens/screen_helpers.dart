import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../services/audio_engine.dart';
import '../services/mic_pitch_engine.dart';
import '../state/app_state.dart';
import '../widgets/guitar_fretboard_widget.dart';
import '../widgets/ukulele_fretboard_widget.dart';

/// Capitalizes the first character of [s] (empty-safe).
String capitalizeFirst(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Renders a filled/empty star string (e.g. `★★☆` or `★ ★ ☆`).
String formatStars(int stars, {int total = 3, String separator = ''}) =>
    List.generate(total, (i) => i < stars ? '★' : '☆').join(separator);

/// Calls `state.setState`, deferring via a post-frame callback if a notification
/// arrives mid-build (`SchedulerPhase.persistentCallbacks`).
void safeSetState(State state, [VoidCallback? fn]) {
  if (!state.mounted) {
    fn?.call();
    return;
  }
  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    fn?.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (state.mounted) {
        // ignore: invalid_use_of_protected_member
        state.setState(() {});
      }
    });
  } else {
    // ignore: invalid_use_of_protected_member
    state.setState(fn ?? () {});
  }
}

/// Shared teardown for live mic, audio playback, and tonic drone across screens.
void teardownLiveAudio({
  bool stopMic = false,
  bool stopAudio = false,
  bool notifyAudio = true,
  bool stopDrone = false,
}) {
  if (stopMic) unawaited(MicPitchEngine.instance.stopListening());
  if (stopDrone) AudioEngine.instance.stopDrone();
  if (stopAudio) AudioEngine.instance.stopAll(notify: notifyAudio);
}

/// Compact warm Koriko storybook loading toast/pill shown while [AudioEngine]
/// renders full-track PCM WAV audio or caches instrument samples before
/// launching synchronized audio-visual playback.
///
/// - When [progress] is provided (`0.0..1.0`), renders a smooth warm
///   [StorybookProgressBar] with percentage (zero idle spinner).
/// - When [progress] is `null`, falls back to a compact `16×16` spinner.
/// - Shows optional subtle [detail] text when `!compact`.
/// - Shows a compact 1-tap `Cancel` soft pill (`Key('audio_loading_cancel_btn')`)
///   when [onCancel] is supplied.
Widget audioLoadingBanner({
  Key? key = const Key('audio_loading_banner'),
  String label = 'Preparing audio…',
  double? progress,
  String? detail,
  VoidCallback? onCancel,
  bool compact = false,
}) {
  final hasDetail = !compact && detail != null && detail.trim().isNotEmpty;
  final cancelBtn = onCancel == null
      ? null
      : Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: UITheme.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: UITheme.orangeShadow.withValues(alpha: 0.35),
                width: 1.0,
              ),
            ),
            child: InkWell(
              key: const Key('audio_loading_cancel_btn'),
              onTap: onCancel,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 8 : 10,
                  vertical: compact ? 4 : 5,
                ),
                child: Text(
                  'Cancel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyBoldStyle(
                    size: compact ? 11.5 : 12,
                    color: UITheme.orangeShadow,
                  ),
                ),
              ),
            ),
          ),
        );

  if (progress != null) {
    final pct = progress.clamp(0.0, 1.0).toDouble();
    final pctText = '${(pct * 100).round()}%';
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: compact ? 200 : 260,
        maxWidth: compact ? 336 : 480,
      ),
      child: Container(
        key: key,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: UITheme.goldTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: UITheme.yellow, width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UITheme.bodyBoldStyle(
                            size: compact ? 12.5 : 13.5,
                            color: UITheme.orangeShadow,
                          ),
                        ),
                      ),
                      if (hasDetail) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '· ${detail.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UITheme.bodyStyle(
                              size: 12,
                              color: UITheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  pctText,
                  maxLines: 1,
                  style: UITheme.bodyBoldStyle(
                    size: compact ? 12 : 13,
                    color: UITheme.orangeShadow,
                  ),
                ),
                if (cancelBtn != null) ...[
                  const SizedBox(width: 8),
                  cancelBtn,
                ],
              ],
            ),
            SizedBox(height: compact ? 5 : 6),
            StorybookProgressBar(
              value: pct,
              fillColor: UITheme.orange,
              trackColor: const Color(0xFFEBDAB6),
              height: compact ? 6 : 7,
            ),
          ],
        ),
      ),
    );
  }

  return Container(
    key: key,
    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 14, vertical: compact ? 7 : 8),
    decoration: BoxDecoration(
      color: UITheme.goldTint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: UITheme.yellow, width: 1.2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: UITheme.orangeShadow,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            hasDetail ? '$label · ${detail.trim()}' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: UITheme.bodyBoldStyle(
              size: compact ? 12.5 : 13.5,
              color: UITheme.orangeShadow,
            ),
          ),
        ),
        if (cancelBtn != null) ...[
          const SizedBox(width: 8),
          cancelBtn,
        ],
      ],
    ),
  );
}

/// Scales a pill down inside narrow rows so it never clips or overflows.
Widget fitPill(Widget child, {AlignmentGeometry alignment = Alignment.centerLeft}) =>
    FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);

/// Inserts uniform [SizedBox] gaps between [children].
List<Widget> spacedWidgets(
  List<Widget> children, {
  double gap = 8,
  Axis axis = Axis.vertical,
}) {
  if (children.length <= 1) return children;
  final spacer =
      axis == Axis.vertical ? SizedBox(height: gap) : SizedBox(width: gap);
  return [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) spacer,
      children[i],
    ],
  ];
}

/// Equal-width responsive grid with [columns] per row.
Widget storybookGrid(
  List<Widget> children,
  int columns, {
  double hGap = 8,
  double vGap = 8,
  CrossAxisAlignment rowAlignment = CrossAxisAlignment.start,
}) {
  final cols = math.max(1, columns);
  if (cols == 1) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spacedWidgets(children, gap: vGap),
    );
  }
  final rows = <Widget>[];
  for (var i = 0; i < children.length; i += cols) {
    final cells = <Widget>[];
    for (var c = 0; c < cols; c++) {
      if (c > 0) cells.add(SizedBox(width: hGap));
      final idx = i + c;
      cells.add(Expanded(
        child: idx < children.length ? children[idx] : const SizedBox.shrink(),
      ));
    }
    if (rows.isNotEmpty) rows.add(SizedBox(height: vGap));
    rows.add(Row(crossAxisAlignment: rowAlignment, children: cells));
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}

/// Side-by-side two-pane split that stacks vertically when [stacked] is true.
Widget responsiveSplit({
  required bool stacked,
  required Widget primary,
  required Widget secondary,
  double gap = 12,
  double? stackedGap,
  double? secondaryWidth,
  int primaryFlex = 1,
  int secondaryFlex = 1,
  CrossAxisAlignment rowAlignment = CrossAxisAlignment.center,
}) {
  if (stacked) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [primary, SizedBox(height: stackedGap ?? gap), secondary],
    );
  }
  return Row(
    crossAxisAlignment: rowAlignment,
    children: [
      Expanded(flex: primaryFlex, child: primary),
      SizedBox(width: gap),
      if (secondaryWidth != null)
        SizedBox(width: secondaryWidth, child: secondary)
      else
        Expanded(flex: secondaryFlex, child: secondary),
    ],
  );
}

/// Warm parchment paper frame around a static [StaffWidget] or instrument box.
Widget staffPaperFrame({
  Key? key,
  required Widget child,
  EdgeInsetsGeometry? padding,
}) =>
    Container(
      key: key,
      padding: padding,
      decoration: BoxDecoration(
        color: UITheme.bgCard,
        border: Border.all(color: UITheme.borderSoft, width: 1.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: child,
    );

/// Warm rounded segmented-tab tray shared by SongsHub, PracticeHub, and Sprint.
Widget storybookSegmentedTray({
  Key? key,
  required List<Widget> children,
  double gap = 4,
  EdgeInsetsGeometry padding = const EdgeInsets.all(4),
  double radius = 16,
  bool expand = true,
}) =>
    Container(
      key: key,
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFFEDE4D5),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: UITheme.borderHairline, width: 1),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: spacedWidgets(
          expand ? [for (final c in children) Expanded(child: c)] : children,
          gap: gap,
          axis: Axis.horizontal,
        ),
      ),
    );

/// 3-Stage Reading Scaffolding button (`Guided -> Bridge -> Sight-Read`).
Widget buildCueStageButton({
  required Key key,
  required int cueStage,
  required VoidCallback onPressed,
  String guidedLabel = 'Cues: Guided',
  String bridgeLabel = 'Cues: Bridge',
  String sightReadLabel = 'Sight-Read',
  double height = 40,
  double fontSize = 13,
  double radius = 12,
  Color bridgeTint = UITheme.goldTint,
  Color bridgeFg = UITheme.orangeShadow,
  Color guidedTint = UITheme.sageTint,
  Color guidedFg = UITheme.greenShadow,
  EdgeInsetsGeometry? padding,
}) {
  final stage = cueStage.clamp(AppState.cueStageGuided, AppState.cueStageSightRead);
  if (stage == AppState.cueStageSightRead) {
    return StorybookButton(
      key: key,
      label: sightReadLabel,
      onPressed: onPressed,
      fillColor: UITheme.purple,
      shadowColor: UITheme.purpleShadow,
      fontSize: fontSize,
      radius: radius,
      height: height,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    );
  }
  final bridge = stage == AppState.cueStageBridge;
  return StorybookSoftButton(
    key: key,
    label: bridge ? bridgeLabel : guidedLabel,
    onPressed: onPressed,
    tintBg: bridge ? bridgeTint : guidedTint,
    textColor: bridge ? bridgeFg : guidedFg,
    fontSize: fontSize,
    radius: radius,
    height: height,
    padding: padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
  );
}

/// Instantiates either [GuitarFretboardWidget] or [UkuleleFretboardWidget]
/// while preserving exact concrete widget types for tests and styling.
Widget buildFrettedBoard({
  Key? key,
  required String instrumentId,
  String mode = FretboardMode.freePlay,
  String? targetChord,
  List<int>? guideFrets,
  int? guideMidi,
  Iterable<int> anchorStrings = const <int>[],
  int capoFret = 0,
  int startFret = 1,
  int numFrets = 4,
  bool showStringNames = true,
  int highlightString = -1,
  String? title,
  bool autoPlayAudio = true,
  ValueChanged<List<int>>? onStrummed,
  ValueChanged<String>? onStrumDirection,
  ValueChanged<List<int>>? onFretsChanged,
  void Function(int stringIdx, int fret, int midi)? onStringFretTapped,
  double? height,
}) {
  final anchors = anchorStrings is Set<int> ? anchorStrings : anchorStrings.toSet();
  if (instrumentId == MusicTheory.instrumentUkulele) {
    return UkuleleFretboardWidget(
      key: key,
      mode: mode,
      targetChord: targetChord,
      guideFrets: guideFrets,
      guideMidi: guideMidi,
      anchorStrings: anchors,
      capoFret: capoFret,
      startFret: startFret,
      numFrets: numFrets,
      showStringNames: showStringNames,
      highlightString: highlightString,
      title: title,
      autoPlayAudio: autoPlayAudio,
      onStrummed: onStrummed,
      onStrumDirection: onStrumDirection,
      onFretsChanged: onFretsChanged,
      onStringFretTapped: onStringFretTapped,
      height: height,
    );
  }
  return GuitarFretboardWidget(
    key: key,
    mode: mode,
    targetChord: targetChord,
    guideFrets: guideFrets,
    guideMidi: guideMidi,
    anchorStrings: anchors,
    capoFret: capoFret,
    startFret: startFret,
    numFrets: numFrets,
    showStringNames: showStringNames,
    highlightString: highlightString,
    title: title,
    autoPlayAudio: autoPlayAudio,
    onStrummed: onStrummed,
    onStrumDirection: onStrumDirection,
    onFretsChanged: onFretsChanged,
    onStringFretTapped: onStringFretTapped,
    height: height,
  );
}
