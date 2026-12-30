// Learner-friendly Rainbow Piano-Roll Melody Composer grid (step sequencer).
// Renders the interactive pitch-step grid; surrounding transport buttons, staff
// preview, and save row live in the hosting screen.
//
// - 8- or 16-step × 13-pitch chromatic grid (C5 at top → C4 at bottom, shifted by
//   [MelodyComposerWidget.octaveShift]) on warm parchment paper.
// - Scale Guide glow: honey-gold in-key rows, sandstone out-of-key rows, "★" mood
//   color notes, and a soft accent stripe (AGENTS.md §2).
// - Snap to Key: taps on out-of-scale rows snap to the nearest in-scale pitch.
// - Tap a cell to place / move / toggle a note (rests = -1) and audition it.
// - [MelodyComposerWidget.playheadStep] highlights the playing column.
//
// Stateless and controlled: the parent owns `steps` and rebuilds on
// `onStepsChanged`. Pure CustomPainter — no Tickers.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/canvas_text.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/composition_evaluator.dart';

class MelodyComposerWidget extends StatelessWidget {
  const MelodyComposerWidget({
    super.key,
    required this.steps,
    this.challengeId = 'happy',
    this.scalePitchClasses,
    this.moodStarNotes,
    this.accentColor,
    this.diatonicOnly = true,
    this.snapToScale = false,
    this.showScaleGlow = true,
    this.octaveShift = 0,
    this.playheadStep = -1,
    this.preferFlats,
    this.onStepsChanged,
    this.onNoteAudition,
    this.onSnapped,
    this.height,
  });

  /// One MIDI note per step (8 or 16 entries); -1 = rest.
  final List<int> steps;

  /// `happy` / `sad` / `festive` / `spooky` / `free` (CompositionEvaluator.challenges);
  /// supplies default scale pitch classes, ★ mood notes, and accent color.
  final String challengeId;

  /// In-scale pitch classes (0..11). Defaults to `CompositionEvaluator.getScalePitchClasses(challengeId)`.
  final List<int>? scalePitchClasses;

  /// Base-octave (C4..C5) MIDI notes starred as mood color notes. Defaults to the challenge's `color_notes`.
  final List<int>? moodStarNotes;
  final Color? accentColor;

  /// When true (default), displays only the challenge's diatonic scale rows
  /// (~8 spacious ~31px rows) instead of all 13 chromatic rows.
  final bool diatonicOnly;

  /// Snap taps to the nearest in-scale pitch.
  final bool snapToScale;

  /// Scale Guide honey-gold in-key row glow.
  final bool showScaleGlow;

  /// -12 (C3–C4), 0 (C4–C5), +12 (C5–C6).
  final int octaveShift;

  /// Column currently playing (-1 = stopped).
  final int playheadStep;

  /// Label Eb/Ab/Bb instead of D#/G#/A#. Defaults to true for `sad` / `spooky`.
  final bool? preferFlats;

  /// Called with a new steps list after every tap that changes the melody.
  final ValueChanged<List<int>>? onStepsChanged;

  /// Called with the MIDI note when a note is placed (audition it).
  final ValueChanged<int>? onNoteAudition;

  /// Called when Snap to Key moved a tapped pitch (`from` → `to`), e.g. to show a theory tip.
  final void Function(int from, int to)? onSnapped;

  /// Fixed height; defaults to 278 (tablet/desktop) or 264 (compact `< 560dp`).
  final double? height;

  /// Chromatic C5 (72) down to C4 (60), drawn top-to-bottom.
  static const List<int> pitchRows = [72, 71, 70, 69, 68, 67, 66, 65, 64, 63, 62, 61, 60];

  static List<int> emptySteps([int count = 8]) => List<int>.filled(count, -1);

  static double defaultHeightFor(double width) => width < 560 ? 264.0 : 278.0;

  /// Resolved in-scale pitch classes for [challengeId].
  static List<int> pitchClassesFor(String challengeId) => CompositionEvaluator.getScalePitchClasses(challengeId);

  /// Active pitch rows drawn top-to-bottom (`~8` diatonic rows by default, or
  /// all `13` chromatic rows when [diatonicOnly] is false).
  static List<int> activeRowsFor(
    String challengeId, {
    List<int>? scalePitchClasses,
    bool diatonicOnly = true,
  }) {
    if (!diatonicOnly) return pitchRows;
    final pcs = scalePitchClasses ?? pitchClassesFor(challengeId);
    if (pcs.isEmpty) return pitchRows;
    final out = [
      for (final m in pitchRows)
        if (pcs.contains(MusicTheory.posMod(m, 12))) m
    ];
    return out.isEmpty ? pitchRows : out;
  }

  /// Snaps every placed note into [pcs] (called when toggling Snap to Key ON).
  static List<int> snapSteps(List<int> steps, List<int> pcs, {int octaveShift = 0}) {
    final int lo = pitchRows.last + octaveShift;
    final int hi = pitchRows.first + octaveShift;
    return [for (final m in steps) m >= 0 ? CompositionEvaluator.snapToScale(m, pcs, lo, hi) : -1];
  }

  /// Note label with optional flats (Eb/Ab/Bb) for minor moods.
  static String noteLabel(int midi, {bool preferFlats = false}) {
    String n = MusicTheory.midiToNoteName(midi);
    if (preferFlats) {
      if (n == 'D#') {
        n = 'Eb';
      } else if (n == 'G#') {
        n = 'Ab';
      } else if (n == 'A#') {
        n = 'Bb';
      }
    }
    return n;
  }

  /// Grid geometry shared by the painter and the tap handler.
  static Rect gridRectFor(Size size) {
    final double leftW = size.width < 480 ? 56.0 : 68.0;
    const double topH = 22.0;
    return Rect.fromLTWH(leftW, topH, math.max(60.0, size.width - leftW - 8), math.max(60.0, size.height - topH - 8));
  }

  /// Local-coordinate center of a grid cell (row 0 = top/C5). Handy for tests.
  /// Pass [rowCount] matching `activeRowsFor(...).length` when in diatonic mode.
  static Offset cellCenter(Size size, int numSteps, int col, int row, {int rowCount = 13}) {
    final g = gridRectFor(size);
    final double cw = g.width / numSteps;
    final double ch = g.height / math.max(1, rowCount);
    return Offset(g.left + (col + 0.5) * cw, g.top + (row + 0.5) * ch);
  }

  int get _numSteps => steps.isEmpty ? 8 : steps.length;

  List<int> get _pcs => scalePitchClasses ?? pitchClassesFor(challengeId);

  List<int> get activeRows => activeRowsFor(
        challengeId,
        scalePitchClasses: scalePitchClasses,
        diatonicOnly: diatonicOnly,
      );

  Map<String, dynamic> get _challenge =>
      CompositionEvaluator.challenges[challengeId] ?? CompositionEvaluator.challenges['happy']!;

  List<int> get _stars =>
      moodStarNotes ?? [for (final v in (_challenge['color_notes'] as List? ?? const [])) (v as num).toInt()];

  Color get _accent => accentColor ?? (_challenge['accent'] as Color?) ?? UITheme.yellow;

  bool get _flats => preferFlats ?? (challengeId == 'sad' || challengeId == 'spooky');

  void _handleTap(Offset p, Size size) {
    if (steps.isEmpty) return;
    final g = gridRectFor(size);
    if (!g.contains(p)) return;
    final rows = activeRows;
    final int n = _numSteps;
    final int col = ((p.dx - g.left) / (g.width / n)).floor().clamp(0, n - 1);
    final int row = ((p.dy - g.top) / (g.height / rows.length)).floor().clamp(0, rows.length - 1);
    int midi = rows[row] + octaveShift;
    if (snapToScale) {
      final int lo = pitchRows.last + octaveShift;
      final int hi = pitchRows.first + octaveShift;
      final int snapped = CompositionEvaluator.snapToScale(midi, _pcs, lo, hi);
      if (snapped != midi) onSnapped?.call(midi, snapped);
      midi = snapped;
    }
    final next = List<int>.of(steps);
    if (next[col] == midi) {
      next[col] = -1;
    } else {
      next[col] = midi;
      onNoteAudition?.call(midi);
    }
    onStepsChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 720.0;
      final double h = height ?? defaultHeightFor(w);
      final size = Size(w, h);
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _handleTap(d.localPosition, size),
          child: SizedBox(
            width: w,
            height: h,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ComposerPainter(
                  steps: steps,
                  rows: activeRows,
                  numSteps: _numSteps,
                  pcs: _pcs,
                  stars: _stars,
                  accent: _accent,
                  showGlow: showScaleGlow,
                  octaveShift: octaveShift,
                  playhead: playheadStep,
                  preferFlats: _flats,
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Procedural 5-point star (no Unicode glyph tofu risk).
void _star(Canvas c, Offset center, double r, Color col) {
  final path = Path();
  for (int i = 0; i < 10; i++) {
    final double rad = i.isEven ? r : r * 0.45;
    final double a = -math.pi / 2 + i * math.pi / 5;
    final p = Offset(center.dx + rad * math.cos(a), center.dy + rad * math.sin(a));
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  path.close();
  c.drawPath(path, Paint()..color = col);
}

class _ComposerPainter extends CustomPainter {
  _ComposerPainter({
    required this.steps,
    required this.rows,
    required this.numSteps,
    required this.pcs,
    required this.stars,
    required this.accent,
    required this.showGlow,
    required this.octaveShift,
    required this.playhead,
    required this.preferFlats,
  });

  final List<int> steps;
  final List<int> rows;
  final int numSteps;
  final List<int> pcs;
  final List<int> stars;
  final Color accent;
  final bool showGlow;
  final int octaveShift;
  final int playhead;
  final bool preferFlats;

  // Warm storybook piano-roll palette (parchment paper, honey-gold in-key glow, sandstone out-of-key).
  static const Color gridBg = Color(0xFFFFFDF7);
  static const Color rowInKey = Color(0xFFFFF2CF);
  static const Color rowMoodStar = Color(0xFFFBE3A6);
  static const Color rowOutKey = Color(0xFFE6DAC5);
  static const Color rowPlain = Color(0xFFFBF6EC);
  static const Color rowPlainSharp = Color(0xFFF1E9DA);

  @override
  void paint(Canvas canvas, Size size) {
    final g = MelodyComposerWidget.gridRectFor(size);
    final double cellW = g.width / numSteps;
    final double cellH = g.height / math.max(1, rows.length);

    canvas.drawRect(Offset.zero & size, Paint()..color = gridBg);
    canvas.drawRect(
        (Offset.zero & size).deflate(0.75),
        Paint()
          ..color = UITheme.borderSoft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

    // Beat column headers (1..N)
    final double hdrFs = cellW < 20 ? 10 : 12;
    for (int c = 0; c < numSteps; c++) {
      CanvasText.paintBaseline(canvas, '${c + 1}', g.left + c * cellW, 16,
          size: hdrFs,
          color: c == playhead ? UITheme.yellowShadow : UITheme.textMuted,
          maxWidth: cellW,
          align: TextAlign.center);
    }

    // Pitch rows: honey-gold glow for in-key rows, muted sandstone for out-of-key rows
    final double lblFs = cellH >= 24 ? 13.5 : (cellH >= 12 ? 12.0 : 11.0);
    final double lblW = g.left - 17;
    final Color stripe = Color.lerp(accent, UITheme.yellow, 0.35)!;
    for (int r = 0; r < rows.length; r++) {
      final int baseMidi = rows[r];
      final int midi = baseMidi + octaveShift;
      final double ry = g.top + r * cellH;
      final bool inSc = pcs.contains(MusicTheory.posMod(baseMidi, 12));
      final bool isStar = inSc && stars.contains(baseMidi);
      final bool isBlack = MusicTheory.isBlackKey(midi);

      Color rowBg = isBlack ? rowPlainSharp : rowPlain;
      if (showGlow) rowBg = isStar ? rowMoodStar : (inSc ? rowInKey : rowOutKey);
      canvas.drawRect(Rect.fromLTWH(g.left, ry, g.width, cellH - 1), Paint()..color = rowBg);
      if (showGlow && inSc) {
        canvas.drawRect(Rect.fromLTWH(g.left, ry, 3, cellH - 1), Paint()..color = stripe);
      }

      String lbl = MelodyComposerWidget.noteLabel(midi, preferFlats: preferFlats);
      if (MusicTheory.posMod(midi, 12) == 0) lbl = MusicTheory.midiToFullName(midi);
      final Color lcol = (showGlow && !inSc) ? UITheme.textMuted.withValues(alpha: 0.6) : UITheme.textDark;
      if (showGlow && inSc) {
        canvas.drawCircle(Offset(8, ry + cellH * 0.5), cellH >= 24 ? 3.5 : 3.0,
            Paint()..color = MusicTheory.midiToColor(midi));
      }
      final double maxLblW = math.max(1.0, lblW - 10);
      CanvasText.paintBaseline(canvas, lbl, 15, ry + cellH * 0.5 + lblFs * 0.36,
          size: lblFs, color: lcol, maxWidth: maxLblW);
      if (showGlow && isStar) {
        final double lw = CanvasText.measure(lbl, size: lblFs, maxWidth: maxLblW).width;
        _star(canvas, Offset(15 + lw + 7, ry + cellH * 0.5), math.min(5.5, cellH * 0.34), UITheme.yellowShadow);
      }
    }

    // Vertical beat dividers & active playhead highlight
    for (int c = 0; c < numSteps; c++) {
      final double cx = g.left + c * cellW;
      if (c == playhead) {
        canvas.drawRect(Rect.fromLTWH(cx, g.top, cellW, g.height),
            Paint()..color = UITheme.yellow.withValues(alpha: 0.28));
      }
      final bool strong = c % 4 == 0;
      canvas.drawLine(
          Offset(cx, g.top),
          Offset(cx, g.bottom),
          Paint()
            ..color = UITheme.textDark.withValues(alpha: strong ? 0.22 : 0.09)
            ..strokeWidth = strong ? 1.5 : 1.0);
    }

    // Placed melody note blocks (rainbow fill + warm ink outline)
    final double inset = cellW >= 24 ? 3.0 : 1.5;
    for (int c = 0; c < numSteps && c < steps.length; c++) {
      final int m = steps[c];
      if (m < 0) continue;
      final int rIdx = rows.indexOf(m - octaveShift);
      if (rIdx < 0) continue;
      final Color ncol = MusicTheory.midiToColor(m);
      final rect = Rect.fromLTWH(g.left + c * cellW + inset, g.top + rIdx * cellH + 1.5, cellW - inset * 2,
          math.max(4.0, cellH - 4));
      canvas.drawRect(rect, Paint()..color = ncol);
      final bool now = c == playhead;
      final double bw = now ? 2.0 : 1.5;
      canvas.drawRect(
          rect.deflate(bw / 2),
          Paint()
            ..color = now ? UITheme.yellowShadow : UITheme.darken(ncol, 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = bw);
    }
  }

  @override
  bool shouldRepaint(covariant _ComposerPainter old) =>
      old.steps.join(',') != steps.join(',') ||
      old.rows.join(',') != rows.join(',') ||
      old.numSteps != numSteps ||
      old.showGlow != showGlow ||
      old.octaveShift != octaveShift ||
      old.playhead != playhead ||
      old.preferFlats != preferFlats ||
      old.accent != accent ||
      old.pcs.join(',') != pcs.join(',') ||
      old.stars.join(',') != stars.join(',');
}
