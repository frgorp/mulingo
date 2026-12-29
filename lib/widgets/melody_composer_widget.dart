// Learner-friendly Rainbow Piano-Roll Melody Composer grid (step sequencer).
// Port of the grid canvas of `scripts/widgets/melody_composer_widget.gd`
// (`_draw_grid` / `_on_grid_input`); the surrounding transport buttons, staff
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

  /// Fixed height; defaults to 236 (tablet/desktop) or 252 (compact `< 560dp`).
  final double? height;

  /// Chromatic C5 (72) down to C4 (60), drawn top-to-bottom.
  static const List<int> pitchRows = [72, 71, 70, 69, 68, 67, 66, 65, 64, 63, 62, 61, 60];

  static List<int> emptySteps([int count = 8]) => List<int>.filled(count, -1);

  static double defaultHeightFor(double width) => width < 560 ? 252.0 : 236.0;

  /// Resolved in-scale pitch classes for [challengeId].
  static List<int> pitchClassesFor(String challengeId) => CompositionEvaluator.getScalePitchClasses(challengeId);

  /// GDScript `_snap_existing_notes`: snaps every placed note into the scale
  /// (use when the learner turns Snap to Key ON).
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
  static Offset cellCenter(Size size, int numSteps, int col, int row) {
    final g = gridRectFor(size);
    final double cw = g.width / numSteps;
    final double ch = g.height / pitchRows.length;
    return Offset(g.left + (col + 0.5) * cw, g.top + (row + 0.5) * ch);
  }

  int get _numSteps => steps.isEmpty ? 8 : steps.length;

  List<int> get _pcs => scalePitchClasses ?? pitchClassesFor(challengeId);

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
    final int n = _numSteps;
    final int col = ((p.dx - g.left) / (g.width / n)).floor().clamp(0, n - 1);
    final int row = ((p.dy - g.top) / (g.height / pitchRows.length)).floor().clamp(0, pitchRows.length - 1);
    int midi = pitchRows[row] + octaveShift;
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

double _text(Canvas c, String s, double x, double baselineY, double maxW, TextStyle style,
    {TextAlign align = TextAlign.left}) {
  if (s.isEmpty || maxW <= 2) return 0.0;
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxW);
  double dx = x;
  if (align == TextAlign.center) dx = x + (maxW - tp.width) / 2;
  tp.paint(c, Offset(dx, baselineY - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  return tp.width;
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
    final rows = MelodyComposerWidget.pitchRows;
    final g = MelodyComposerWidget.gridRectFor(size);
    final double cellW = g.width / numSteps;
    final double cellH = g.height / rows.length;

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
      _text(canvas, '${c + 1}', g.left + c * cellW, 16, cellW,
          UITheme.bodyBoldStyle(size: hdrFs, color: c == playhead ? UITheme.yellowShadow : UITheme.textMuted),
          align: TextAlign.center);
    }

    // Pitch rows: honey-gold glow for in-key rows, muted sandstone for out-of-key rows
    final double lblFs = cellH >= 12 ? 12 : 11;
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
        canvas.drawCircle(Offset(8, ry + cellH * 0.5), 3, Paint()..color = MusicTheory.midiToColor(midi));
      }
      final double lw =
          _text(canvas, lbl, 15, ry + cellH * 0.5 + lblFs * 0.36, lblW - 10, UITheme.bodyBoldStyle(size: lblFs, color: lcol));
      if (showGlow && isStar) {
        _star(canvas, Offset(15 + lw + 7, ry + cellH * 0.5), math.min(5.0, cellH * 0.36), UITheme.yellowShadow);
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
      final rect = Rect.fromLTWH(g.left + c * cellW + inset, g.top + rIdx * cellH + 1, cellW - inset * 2,
          math.max(4.0, cellH - 3));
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
      old.numSteps != numSteps ||
      old.showGlow != showGlow ||
      old.octaveShift != octaveShift ||
      old.playhead != playhead ||
      old.preferFlats != preferFlats ||
      old.accent != accent ||
      old.pcs.join(',') != pcs.join(',') ||
      old.stars.join(',') != stars.join(',');
}
