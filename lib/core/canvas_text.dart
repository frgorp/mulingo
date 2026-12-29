import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ui_theme.dart';

/// Shared [TextPainter] helpers for custom-painted widgets.
///
/// Always routes through [UITheme] typography styles so bundled fonts and
/// [UITheme.fontFallbacks] (arrows, stars, music symbols, CJK) are applied
/// consistently across every canvas.
class CanvasText {
  CanvasText._();

  static TextStyle _style(
    double size,
    Color color, {
    bool display = false,
    FontWeight? weight,
    double? height,
  }) {
    if (display) {
      return UITheme.displayStyle(
        size: size,
        color: color,
        weight: weight ?? FontWeight.w700,
        height: height,
      );
    }
    return UITheme.bodyStyle(
      size: size,
      color: color,
      weight: weight ?? FontWeight.w700,
      height: height,
    );
  }

  /// Creates and lays out a [TextPainter]. Caller is responsible for disposing
  /// it if retained, or prefer [measure], [paint], [paintBaseline], and
  /// [paintInRect] which dispose automatically.
  static TextPainter layout(
    String text, {
    required double size,
    Color color = UITheme.textDark,
    double maxWidth = double.infinity,
    int? maxLines = 1,
    String? ellipsis = '…',
    bool display = false,
    FontWeight? weight,
    TextAlign align = TextAlign.left,
    double? height,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: _style(size, color, display: display, weight: weight, height: height),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: maxLines,
      ellipsis: maxLines != null ? ellipsis : null,
    );
    tp.layout(maxWidth: maxWidth.isFinite ? math.max(1.0, maxWidth) : double.infinity);
    return tp;
  }

  /// Measures rendered text size and disposes the temporary [TextPainter].
  static Size measure(
    String text, {
    required double size,
    double maxWidth = double.infinity,
    int? maxLines = 1,
    String? ellipsis = '…',
    bool display = false,
    FontWeight? weight,
  }) {
    final tp = layout(
      text,
      size: size,
      color: UITheme.textDark,
      maxWidth: maxWidth,
      maxLines: maxLines,
      ellipsis: ellipsis,
      display: display,
      weight: weight,
    );
    final sz = tp.size;
    tp.dispose();
    return sz;
  }

  /// Paints [text] with its top-left corner at [offset].
  static void paint(
    Canvas canvas,
    String text,
    Offset offset, {
    required double size,
    Color color = UITheme.textDark,
    double maxWidth = double.infinity,
    int? maxLines = 1,
    String? ellipsis = '…',
    bool display = false,
    FontWeight? weight,
    TextAlign align = TextAlign.left,
  }) {
    if (text.isEmpty) return;
    final tp = layout(
      text,
      size: size,
      color: color,
      maxWidth: maxWidth,
      maxLines: maxLines,
      ellipsis: ellipsis,
      display: display,
      weight: weight,
      align: align,
    );
    double dx = offset.dx;
    if (maxWidth.isFinite) {
      if (align == TextAlign.center) {
        dx += (maxWidth - tp.width) * 0.5;
      } else if (align == TextAlign.right) {
        dx += maxWidth - tp.width;
      }
    }
    tp.paint(canvas, Offset(dx, offset.dy));
    tp.dispose();
  }

  /// Paints [text] anchored to its alphabetic [baselineY], horizontally aligned
  /// inside `[x, x + maxWidth]`.
  static void paintBaseline(
    Canvas canvas,
    String text,
    double x,
    double baselineY, {
    required double size,
    Color color = UITheme.textDark,
    double maxWidth = double.infinity,
    TextAlign align = TextAlign.left,
    bool display = false,
    FontWeight? weight,
    int? maxLines = 1,
    String? ellipsis = '…',
  }) {
    if (text.isEmpty) return;
    final tp = layout(
      text,
      size: size,
      color: color,
      maxWidth: maxWidth,
      maxLines: maxLines,
      ellipsis: ellipsis,
      display: display,
      weight: weight,
      align: align,
    );
    double left = x;
    if (maxWidth.isFinite) {
      if (align == TextAlign.center) {
        left = x + (maxWidth - tp.width) * 0.5;
      } else if (align == TextAlign.right) {
        left = x + maxWidth - tp.width;
      }
    }
    final asc = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(canvas, Offset(left, baselineY - asc));
    tp.dispose();
  }

  /// Paints [text] centered vertically inside [box], aligned horizontally via [align].
  static void paintInRect(
    Canvas canvas,
    String text,
    Rect box, {
    required double size,
    Color color = UITheme.textDark,
    TextAlign align = TextAlign.center,
    bool display = false,
    FontWeight? weight,
    int? maxLines = 1,
    String? ellipsis = '…',
  }) {
    if (text.isEmpty) return;
    final tp = layout(
      text,
      size: size,
      color: color,
      maxWidth: math.max(1.0, box.width),
      maxLines: maxLines,
      ellipsis: ellipsis,
      display: display,
      weight: weight,
      align: align,
    );
    final double dx;
    if (align == TextAlign.center) {
      dx = box.left + (box.width - tp.width) * 0.5;
    } else if (align == TextAlign.right) {
      dx = box.right - tp.width;
    } else {
      dx = box.left;
    }
    final double dy = box.top + (box.height - tp.height) * 0.5;
    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }
}
