import 'package:flutter/material.dart';

/// Warm hand-painted Studio Ghibli / Kiki's Delivery Service storybook palette,
/// bundled typography (Quicksand + Lato), responsive breakpoints, and reusable
/// Koriko seaside-bakery storybook UI primitives.
class UITheme {
  UITheme._();

  // --- Core Storybook Palette ---
  static const Color bgMain = Color(0xFFF7F1E3); // Warm sunlit parchment
  static const Color bgCard = Color(0xFFFFFDF7); // Soft cream ivory paper
  static const Color bgSurface = Color(0xFFFFFDF9); // Crisp warm surface
  static const Color bgSubtle = Color(0xFFF3ECE0); // Soft muted parchment
  static const Color borderHairline = Color(0xFFE7DCC8); // Fine linen hairline
  static const Color borderSoft = Color(0xFFDDD0B8); // Warm sandstone linen
  static const Color textDark = Color(0xFF3A2D28); // Warm espresso ink
  static const Color textMuted = Color(0xFF7B6B60); // Warm toasted walnut

  static const Color green = Color(0xFF5A9367); // Meadow sage green
  static const Color greenShadow = Color(0xFF3F6F4A);
  static const Color blue = Color(0xFF4E89AE); // Koriko seaside sky blue
  static const Color blueShadow = Color(0xFF356585);
  static const Color orange = Color(0xFFD97E4A); // Warm bakery terracotta
  static const Color orangeShadow = Color(0xFFAD5B2D);
  static const Color purple = Color(0xFF6D5B8F); // Twilight indigo-plum
  static const Color purpleShadow = Color(0xFF4D3D6C);
  static const Color red = Color(0xFFC84B4B); // Kiki's bow crimson
  static const Color redShadow = Color(0xFF9A3232);
  static const Color yellow = Color(0xFFE3A845); // Sunlit honey gold
  static const Color yellowShadow = Color(0xFFB67F24);
  static const Color teal = Color(0xFF4A9894); // Mediterranean seafoam teal
  static const Color tealShadow = Color(0xFF33706D);
  static const Color rose = Color(0xFFB85D7A); // Dusty storybook rose
  static const Color roseShadow = Color(0xFF8D3F58);

  // --- Refined Surface & Tint Tokens ---
  static const Color shadowWarm = Color.fromRGBO(61, 46, 31, 0.08);
  static const Color goldTint = Color(0xFFFDF6E3);
  static const Color sageTint = Color(0xFFEEF5EE);
  static const Color skyTint = Color(0xFFEDF4F8);
  static const Color roseTint = Color(0xFFF9EDF1);
  static const Color purpleTint = Color(0xFFF2EFF7);
  static const Color orangeTint = Color(0xFFFDF2EA);
  static const Color progressTrack = Color(0xFFEAE0CE);
  static const Color sheetInk = Color(0xFF2E3545);

  // --- Twilight Voice Pitch Lane Backdrops (exclusively for vocal lanes/gauges) ---
  static const Color twilightBg = Color(0xFF262D40);
  static const Color twilightDeep = Color(0xFF1F2436);
  static const Color twilightBorder = Color(0xFF3B445E);

  // --- Responsive Breakpoints & Touch Ergonomics ---
  static const double breakpointSmallPhone = 560.0;
  static const double breakpointMobile = 640.0;
  static const double breakpointTablet = 880.0;
  static const double breakpointDesktop = 1240.0;
  static const double maxContentWidth = 1160.0;
  static const double mobileMinTouch = 48.0;
  static const double mobileCtaHeight = 56.0;

  static const String fontDisplay = 'Quicksand';
  static const String fontBody = 'Lato';
  static const List<String> fontFallbacks = [
    'Lato',
    'Noto Sans Symbols',
    'Noto Sans Symbols2',
    'DejaVu Sans',
    'Noto Sans CJK JP',
    'Noto Sans Devanagari',
    'Noto Sans Arabic',
    'sans-serif',
  ];

  static bool isSmallPhone(double width) => width < breakpointSmallPhone;
  static bool isMobile(double width) => width < breakpointMobile;
  static bool isCompact(double width) => width < breakpointTablet;
  static bool isDesktop(double width) => width >= breakpointDesktop;

  static TextStyle displayStyle({
    double size = 20,
    Color color = textDark,
    FontWeight weight = FontWeight.w700,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontDisplay,
      fontFamilyFallback: fontFallbacks,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle bodyStyle({
    double size = 15,
    Color color = textDark,
    FontWeight weight = FontWeight.w400,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontBody,
      fontFamilyFallback: fontFallbacks,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  static TextStyle bodyBoldStyle({
    double size = 15,
    Color color = textDark,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontBody,
      fontFamilyFallback: fontFallbacks,
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      height: height,
    );
  }

  static Color lighten(Color color, double amount) {
    final t = amount.clamp(0.0, 1.0);
    return Color.lerp(color, Colors.white, t) ?? color;
  }

  static Color darken(Color color, double amount) {
    final t = amount.clamp(0.0, 1.0);
    return Color.lerp(color, Colors.black, t) ?? color;
  }

  static Color tintSurface(Color accent, [double surfaceRatio = 0.86]) {
    return Color.lerp(accent, bgSurface, surfaceRatio.clamp(0.0, 1.0)) ??
        bgSurface;
  }

  static ThemeData buildThemeData() {
    final scheme = ColorScheme.fromSeed(
      seedColor: green,
      brightness: Brightness.light,
      surface: bgSurface,
      primary: green,
      secondary: blue,
      error: red,
    ).copyWith(
      surface: bgSurface,
      onSurface: textDark,
      outline: borderSoft,
      outlineVariant: borderHairline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgMain,
      canvasColor: bgSurface,
      fontFamily: fontBody,
      splashColor: shadowWarm,
      highlightColor: Colors.transparent,
      textTheme: TextTheme(
        displaySmall: displayStyle(size: 28),
        headlineMedium: displayStyle(size: 24),
        headlineSmall: displayStyle(size: 20),
        titleLarge: displayStyle(size: 19),
        titleMedium: displayStyle(size: 16),
        titleSmall: displayStyle(size: 14, weight: FontWeight.w600),
        bodyLarge: bodyStyle(size: 16),
        bodyMedium: bodyStyle(size: 14),
        bodySmall: bodyStyle(size: 13, color: textMuted),
        labelLarge: displayStyle(size: 15),
        labelMedium: bodyBoldStyle(size: 13),
        labelSmall: bodyBoldStyle(size: 12, color: textMuted),
      ),
      dividerTheme: const DividerThemeData(
        color: borderHairline,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: borderSoft, width: 1.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSoft, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSoft, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: blue, width: 1.8),
        ),
        hintStyle: bodyStyle(size: 14, color: textMuted),
      ),
    );
  }
}

/// Warm ivory storybook card with sandstone border and soft warm shadow.
class StorybookCard extends StatelessWidget {
  const StorybookCard({
    super.key,
    required this.child,
    this.color = UITheme.bgSurface,
    this.borderColor = UITheme.borderHairline,
    this.radius = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    this.elevated = true,
    this.borderWidth = 1.2,
    this.leftAccentColor,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final Color borderColor;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool elevated;
  final double borderWidth;
  final Color? leftAccentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border(
        top: BorderSide(color: borderColor, width: borderWidth),
        left: BorderSide(color: borderColor, width: borderWidth),
        right: BorderSide(color: borderColor, width: borderWidth),
        bottom: BorderSide(
          color: borderColor,
          width: elevated ? borderWidth + 1.0 : borderWidth,
        ),
      ),
      boxShadow: elevated
          ? const [
              BoxShadow(
                color: UITheme.shadowWarm,
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ]
          : null,
    );

    Widget content = Padding(padding: padding, child: child);
    if (leftAccentColor != null) {
      content = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 5,
              margin: const EdgeInsets.only(left: 8, top: 10, bottom: 10),
              decoration: BoxDecoration(
                color: leftAccentColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: content,
          ),
        ),
      );
    }

    return Container(decoration: decoration, child: content);
  }
}

/// Tactile Duolingo-style 3D lip storybook button (`UITheme.style_button`).
class StorybookButton extends StatefulWidget {
  const StorybookButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fillColor = UITheme.green,
    this.shadowColor,
    this.textColor = Colors.white,
    this.fontSize = 16,
    this.radius = 16,
    this.height,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    this.leading,
    this.trailing,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color fillColor;
  final Color? shadowColor;
  final Color textColor;
  final double fontSize;
  final double radius;
  final double? height;
  final EdgeInsetsGeometry padding;
  final Widget? leading;
  final Widget? trailing;
  final bool expand;

  @override
  State<StorybookButton> createState() => _StorybookButtonState();
}

class _StorybookButtonState extends State<StorybookButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final lipColor = enabled
        ? (widget.shadowColor ?? UITheme.darken(widget.fillColor, 0.22))
        : const Color(0xFFD5CBB8);
    final bg = !enabled
        ? const Color(0xFFE7E0D3)
        : _pressed
            ? UITheme.darken(widget.fillColor, 0.04)
            : _hovered
                ? UITheme.lighten(widget.fillColor, 0.06)
                : widget.fillColor;
    final fg = enabled ? widget.textColor : UITheme.textMuted;
    final bottomLip = enabled ? (_pressed ? 1.5 : 4.0) : 2.0;

    final resolvedPad = widget.padding.resolve(Directionality.of(context));
    // Compensate the thicker 3D bottom lip so label text sits dead-center vertically
    // alongside adjacent StorybookSoftButton / StorybookOutlineButton siblings.
    final lipComp = enabled && !_pressed ? 1.5 : 0.0;
    final balancedPad = EdgeInsets.fromLTRB(
      resolvedPad.left,
      resolvedPad.top + lipComp,
      resolvedPad.right,
      (resolvedPad.bottom - lipComp).clamp(0.0, resolvedPad.bottom),
    );
    final hasLabel = widget.label.isNotEmpty;

    final inner = AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      constraints: BoxConstraints(
        minHeight: widget.height ?? 44,
        minWidth: widget.expand ? double.infinity : 0,
      ),
      padding: balancedPad,
      transform: Matrix4.translationValues(0, _pressed && enabled ? 2.0 : 0.0, 0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border(
          top: BorderSide(color: lipColor, width: 1),
          left: BorderSide(color: lipColor, width: 1),
          right: BorderSide(color: lipColor, width: 1),
          bottom: BorderSide(color: lipColor, width: bottomLip),
        ),
        boxShadow: enabled && !_pressed
            ? const [
                BoxShadow(
                  color: UITheme.shadowWarm,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Center(
        widthFactor: widget.expand ? null : 1.0,
        heightFactor: 1.0,
        child: Row(
          mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              if (hasLabel) const SizedBox(width: 8),
            ],
            if (hasLabel)
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.displayStyle(
                    size: widget.fontSize,
                    color: fg,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            if (widget.trailing != null) ...[
              if (hasLabel) const SizedBox(width: 8),
              widget.trailing!,
            ],
          ],
        ),
      ),
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: inner,
      ),
    );
  }
}

/// Crisp ivory outline button with accent border and pressed tint.
class StorybookOutlineButton extends StatelessWidget {
  const StorybookOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.borderColor = UITheme.borderSoft,
    this.textColor = UITheme.textDark,
    this.fillColor = UITheme.bgSurface,
    this.fontSize = 15,
    this.radius = 14,
    this.height = 44,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.leading,
    this.trailing,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color borderColor;
  final Color textColor;
  final Color fillColor;
  final double fontSize;
  final double radius;
  final double height;
  final EdgeInsetsGeometry padding;
  final Widget? leading;
  final Widget? trailing;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final resolvedPad = padding.resolve(Directionality.of(context));
    final balancedPad = EdgeInsets.fromLTRB(
      resolvedPad.left,
      resolvedPad.top + 0.5,
      resolvedPad.right,
      (resolvedPad.bottom - 0.5).clamp(0.0, resolvedPad.bottom),
    );
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: expand ? double.infinity : 0,
        ),
        child: Ink(
          decoration: BoxDecoration(
            color: enabled ? fillColor : UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(radius),
            border: Border(
              top: BorderSide(color: borderColor, width: 1.2),
              left: BorderSide(color: borderColor, width: 1.2),
              right: BorderSide(color: borderColor, width: 1.2),
              bottom: BorderSide(color: borderColor, width: 2.2),
            ),
            boxShadow: enabled
                ? const [
                    BoxShadow(
                      color: UITheme.shadowWarm,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(
              padding: balancedPad,
              child: Center(
                widthFactor: expand ? null : 1.0,
                heightFactor: 1.0,
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      if (label.isNotEmpty) const SizedBox(width: 7),
                    ],
                    if (label.isNotEmpty)
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: UITheme.displayStyle(
                            size: fontSize,
                            color: enabled ? textColor : UITheme.textMuted,
                            weight: fontSize >= 16 ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                    if (trailing != null) ...[
                      if (label.isNotEmpty) const SizedBox(width: 6),
                      trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft pastel tinted button for secondary actions.
class StorybookSoftButton extends StatelessWidget {
  const StorybookSoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tintBg = UITheme.skyTint,
    this.textColor = UITheme.blueShadow,
    this.fontSize = 14,
    this.radius = 14,
    this.height = 42,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.leading,
    this.trailing,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color tintBg;
  final Color textColor;
  final double fontSize;
  final double radius;
  final double height;
  final EdgeInsetsGeometry padding;
  final Widget? leading;
  final Widget? trailing;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final border = enabled
        ? textColor.withValues(alpha: 0.22)
        : UITheme.borderHairline;
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: expand ? double.infinity : 0,
        ),
        child: Ink(
          decoration: BoxDecoration(
            color: enabled ? tintBg : UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: border, width: 1.1),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(
              padding: padding,
              child: Center(
                widthFactor: expand ? null : 1.0,
                heightFactor: 1.0,
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      if (label.isNotEmpty) const SizedBox(width: 7),
                    ],
                    if (label.isNotEmpty)
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: UITheme.displayStyle(
                            size: fontSize,
                            color: enabled ? textColor : UITheme.textMuted,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (trailing != null) ...[
                      if (label.isNotEmpty) const SizedBox(width: 6),
                      trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented pill toggle button for mode/filter bars.
class StorybookSegmentedButton extends StatelessWidget {
  const StorybookSegmentedButton({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.accent = UITheme.green,
    this.fontSize = 14,
    this.height = 42,
    this.leading,
    this.expand = false,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final Color accent;
  final double fontSize;
  final double height;
  final Widget? leading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final textColor = active
        ? (accent.computeLuminance() > 0.65 ? UITheme.textDark : Colors.white)
        : UITheme.textMuted;
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: expand ? double.infinity : 0,
        ),
        child: Ink(
          decoration: BoxDecoration(
            color: active ? accent : UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(12),
            border: active
                ? Border(
                    bottom: BorderSide(
                      color: UITheme.darken(accent, 0.2),
                      width: 2.2,
                    ),
                  )
                : Border.all(color: Colors.transparent, width: 1),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: UITheme.shadowWarm,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                active ? 7 : 6,
                14,
                active ? 5 : 6,
              ),
              child: Center(
                widthFactor: expand ? null : 1.0,
                heightFactor: 1.0,
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      if (label.isNotEmpty) const SizedBox(width: 6),
                    ],
                    if (label.isNotEmpty)
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: UITheme.displayStyle(
                            size: fontSize,
                            color: textColor,
                            weight: active ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded status pill badge for XP, streaks, keys, and tags.
class StorybookPill extends StatelessWidget {
  const StorybookPill({
    super.key,
    required this.text,
    required this.backgroundColor,
    this.textColor = Colors.white,
    this.fontSize = 13,
    this.borderColor,
    this.leading,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  });

  final String text;
  final Color backgroundColor;
  final Color textColor;
  final double fontSize;
  final Color? borderColor;
  final Widget? leading;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1)
            : null,
      ),
      child: Center(
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leading != null) ...[
              leading!,
              if (text.isNotEmpty) const SizedBox(width: 5),
            ],
            if (text.isNotEmpty)
              Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: UITheme.bodyBoldStyle(size: fontSize, color: textColor),
              ),
          ],
        ),
      ),
    );
  }
}

/// Warm rounded progress bar with sandstone track.
class StorybookProgressBar extends StatelessWidget {
  const StorybookProgressBar({
    super.key,
    required this.value,
    this.fillColor = UITheme.green,
    this.trackColor = UITheme.progressTrack,
    this.height = 12,
    this.radius = 999,
  });

  final double value;
  final Color fillColor;
  final Color trackColor;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 160.0;
        return Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(radius),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: w * clamped,
            height: height,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(radius),
              border: Border(
                top: BorderSide(
                  color: UITheme.lighten(fillColor, 0.2),
                  width: 1.2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Warm parchment dropdown selector with sandstone border.
class StorybookDropdown<T> extends StatelessWidget {
  const StorybookDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.borderColor = UITheme.borderSoft,
    this.height = 42,
    this.fontSize = 14,
    this.isExpanded = false,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final Color borderColor;
  final double height;
  final double fontSize;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: UITheme.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          top: BorderSide(color: borderColor, width: 1.1),
          left: BorderSide(color: borderColor, width: 1.1),
          right: BorderSide(color: borderColor, width: 1.1),
          bottom: BorderSide(color: borderColor, width: 2.0),
        ),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: isExpanded ? null : 1.0,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            items: items,
            onChanged: onChanged,
            isExpanded: isExpanded,
            isDense: height < 44,
            dropdownColor: UITheme.bgSurface,
            borderRadius: BorderRadius.circular(14),
            style: UITheme.bodyBoldStyle(size: fontSize, color: UITheme.textDark),
            icon: const Icon(
              Icons.arrow_drop_down_rounded,
              color: UITheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
