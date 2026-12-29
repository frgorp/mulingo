class_name UITheme
extends RefCounted

# Warm hand-painted Studio Ghibli / Kiki's Delivery Service storybook palette,
# bundled typography (Quicksand + Lato with multi-script fallbacks), responsive
# breakpoints, and refined Control helpers.

# --- Core Storybook Palette (preserved for full compatibility) ---
const BG_MAIN := Color("#F7F1E3")      # Warm sunlit parchment
const BG_CARD := Color("#FFFDF7")      # Soft cream ivory paper
const BORDER_SOFT := Color("#DDD0B8")  # Warm sandstone linen
const TEXT_DARK := Color("#3A2D28")    # Warm espresso ink
const TEXT_MUTED := Color("#7B6B60")   # Warm toasted walnut

const GREEN := Color("#5A9367")        # Meadow sage green
const GREEN_SHADOW := Color("#3F6F4A")
const BLUE := Color("#4E89AE")         # Koriko seaside sky blue
const BLUE_SHADOW := Color("#356585")
const ORANGE := Color("#D97E4A")       # Warm bakery terracotta
const ORANGE_SHADOW := Color("#AD5B2D")
const PURPLE := Color("#6D5B8F")       # Kiki's twilight indigo-plum
const PURPLE_SHADOW := Color("#4D3D6C")
const RED := Color("#C84B4B")          # Kiki's signature bow crimson
const RED_SHADOW := Color("#9A3232")
const YELLOW := Color("#E3A845")       # Sunlit honey gold
const YELLOW_SHADOW := Color("#B67F24")
const TEAL := Color("#4A9894")         # Mediterranean seafoam teal
const TEAL_SHADOW := Color("#33706D")
const ROSE := Color("#B85D7A")         # Dusty storybook rose
const ROSE_SHADOW := Color("#8D3F58")

# --- Refined Surface & Tint Tokens ---
const BG_SUBTLE := Color("#F3ECE0")
const BG_SURFACE := Color("#FFFDF9")
const BORDER_HAIRLINE := Color("#E7DCC8")
const SHADOW_WARM := Color(0.24, 0.18, 0.12, 0.08)
const GOLD_TINT := Color("#FDF6E3")
const SAGE_TINT := Color("#EEF5EE")
const SKY_TINT := Color("#EDF4F8")

# --- Responsive Layout Breakpoints & Mobile Touch Ergonomics ---
const BREAKPOINT_MOBILE := 640.0
const BREAKPOINT_TABLET := 880.0
const BREAKPOINT_DESKTOP := 1240.0
const MOBILE_MIN_TOUCH := 48
const MOBILE_CTA_HEIGHT := 56

# --- Bundled SIL OFL Font Paths ---
const FONT_DISPLAY_BOLD_PATH := "res://assets/fonts/Quicksand-Bold.ttf"
const FONT_DISPLAY_MEDIUM_PATH := "res://assets/fonts/Quicksand-Medium.ttf"
const FONT_BODY_REGULAR_PATH := "res://assets/fonts/Lato-Regular.ttf"
const FONT_BODY_BOLD_PATH := "res://assets/fonts/Lato-Bold.ttf"

static var _font_cache: Dictionary = {}
static var _fallback_fonts_cache: Array[Font] = []


static func is_compact(width: float) -> bool:
	return width < BREAKPOINT_TABLET


static func is_mobile(width: float) -> bool:
	return width < BREAKPOINT_MOBILE


static func is_desktop(width: float) -> bool:
	return width >= BREAKPOINT_DESKTOP


static func compute_auto_scale_factor(
	physical_size: Vector2i,
	dpi: int,
	os_scale: float,
	is_mobile_os: bool,
	user_mult: float = 1.0
) -> float:
	if physical_size.x <= 0 or physical_size.y <= 0:
		return 1.0

	var short_px: int = mini(physical_size.x, physical_size.y)
	var long_px: int = maxi(physical_size.x, physical_size.y)
	var base: float = 1.0

	if is_mobile_os:
		if dpi >= 120:
			var short_in: float = float(short_px) / float(dpi)
			var long_in: float = float(long_px) / float(dpi)
			var diag_in: float = sqrt(short_in * short_in + long_in * long_in)
			if short_in < 4.5 or diag_in < 7.2:
				base = clampf(
					maxf(float(dpi) / 146.0, float(short_px) / 385.0),
					1.0,
					maxf(1.0, float(short_px) / 360.0)
				)
			else:
				base = clampf(
					float(dpi) / 160.0,
					1.0,
					maxf(1.0, float(long_px) / 960.0)
				)
		else:
			var aspect: float = float(long_px) / maxf(1.0, float(short_px))
			if aspect >= 1.72:
				base = maxf(1.0, float(short_px) / 385.0)
			else:
				base = maxf(1.0, float(short_px) / 760.0)
	else:
		if os_scale >= 1.25 and short_px >= 1200:
			base = minf(os_scale, float(long_px) / 960.0)
		else:
			base = 1.0

	var scaled: float = base * clampf(user_mult, 0.85, 1.35)
	var max_factor: float = maxf(1.0, float(short_px) / 348.0) if short_px >= 360 else 1.0
	return clampf(scaled, 1.0, max_factor)


static func compute_safe_area_insets(
	physical_size: Vector2i,
	safe_rect: Rect2i,
	scale_factor: float,
	screen_size: Vector2i = Vector2i.ZERO
) -> Dictionary:
	if physical_size.x <= 0 or physical_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var sf: float = scale_factor if scale_factor > 0.01 else 1.0
	var left_px: float = maxf(0.0, float(safe_rect.position.x))
	var top_px: float = maxf(0.0, float(safe_rect.position.y))
	var right_px: float = maxf(0.0, float(physical_size.x - (safe_rect.position.x + safe_rect.size.x)))
	var bottom_px: float = maxf(0.0, float(physical_size.y - (safe_rect.position.y + safe_rect.size.y)))

	# On non-immersive Android (screen/immersive_mode=false, targetSdk <= 34), Android already
	# positions Godot's window BELOW the status bar and ABOVE the nav bar (window_size < screen_size).
	# Godot 4.3's get_display_safe_area() still reports display-space insets (Godot #105462), which
	# would otherwise add a giant blank white gap at the top of the UI! Zero out already-excluded axes.
	if screen_size.y > 0 and physical_size.y < screen_size.y - 8:
		top_px = 0.0
		bottom_px = 0.0
	if screen_size.x > 0 and physical_size.x < screen_size.x - 8:
		left_px = 0.0
		right_px = 0.0

	return {
		"top": clampf(top_px / sf, 0.0, 56.0),
		"bottom": clampf(bottom_px / sf, 0.0, 44.0),
		"left": clampf(left_px / sf, 0.0, 64.0),
		"right": clampf(right_px / sf, 0.0, 64.0),
	}


static func configure_touch_scroll(sc: ScrollContainer) -> void:
	if sc == null:
		return
	# Prevents Godot 4.3 Android scroll_deadzone=0 touch-drag vs tap lockups (Issue #95532)
	if sc.scroll_deadzone < 14:
		sc.scroll_deadzone = 16


static func _make_system_font(names: PackedStringArray) -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = names
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf


static func get_fallback_fonts() -> Array[Font]:
	if not _fallback_fonts_cache.is_empty():
		return _fallback_fonts_cache
	# Ordered script-aware SystemFont chain so CJK (Japanese/Chinese/Korean),
	# Devanagari (Hindi), Arabic, stars (★☆), arrows (↓↑→▾), and musical
	# symbols render with zero missing-glyph boxes across Linux/macOS/Windows/Android.
	_fallback_fonts_cache = [
		_make_system_font(PackedStringArray([
			"DejaVu Sans",
			"Noto Sans Symbols",
			"Noto Sans Symbols2",
			"Segoe UI Symbol",
			"Apple Symbols",
			"Arial Unicode MS",
		])),
		_make_system_font(PackedStringArray([
			"Noto Sans CJK JP",
			"Noto Sans CJK SC",
			"Noto Sans CJK TC",
			"Noto Sans CJK KR",
			"Hiragino Sans",
			"PingFang SC",
			"Yu Gothic UI",
			"Meiryo",
			"Microsoft YaHei",
			"Droid Sans Fallback",
		])),
		_make_system_font(PackedStringArray([
			"Noto Sans Devanagari",
			"Kohinoor Devanagari",
			"Nirmala UI",
			"Mangal",
		])),
		_make_system_font(PackedStringArray([
			"Noto Sans Arabic",
			"Noto Naskh Arabic",
			"Geeza Pro",
			"Segoe UI",
			"Tahoma",
		])),
		_make_system_font(PackedStringArray([
			"Noto Music",
			"DejaVu Sans",
			"Noto Sans",
			"Droid Sans Fallback",
			"Sans-Serif",
		])),
	]
	return _fallback_fonts_cache


static func _load_cached_font(cache_key: String, path: String) -> Font:
	if _font_cache.has(cache_key):
		return _font_cache[cache_key] as Font

	var fallbacks: Array[Font] = get_fallback_fonts()
	var loaded: Font = null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is FontFile:
			var ff := res as FontFile
			ff.fallbacks = fallbacks
			loaded = ff
	if loaded == null:
		var generic := _make_system_font(PackedStringArray(["Noto Sans", "DejaVu Sans", "Sans-Serif"]))
		generic.fallbacks = fallbacks
		loaded = generic

	_font_cache[cache_key] = loaded
	return loaded


static func get_display_font() -> Font:
	return _load_cached_font("display_bold", FONT_DISPLAY_BOLD_PATH)


static func get_display_medium_font() -> Font:
	return _load_cached_font("display_medium", FONT_DISPLAY_MEDIUM_PATH)


static func get_body_font() -> Font:
	return _load_cached_font("body_regular", FONT_BODY_REGULAR_PATH)


static func get_body_bold_font() -> Font:
	return _load_cached_font("body_bold", FONT_BODY_BOLD_PATH)


static func _apply_button_font_colors(
	btn: Button,
	normal_col: Color,
	hover_col: Color,
	pressed_col: Color,
	disabled_col: Color = TEXT_MUTED
) -> void:
	btn.add_theme_color_override("font_color", normal_col)
	btn.add_theme_color_override("font_hover_color", hover_col)
	btn.add_theme_color_override("font_pressed_color", pressed_col)
	btn.add_theme_color_override("font_focus_color", hover_col)
	btn.add_theme_color_override("font_hover_pressed_color", pressed_col)
	btn.add_theme_color_override("font_disabled_color", disabled_col)


static func make_panel_style(
	bg_color: Color = BG_CARD,
	border_color: Color = BORDER_SOFT,
	radius: int = 18,
	border_width: int = 2,
	bottom_shadow: int = 4
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0

	if border_width <= 0:
		sb.border_width_left = 0
		sb.border_width_top = 0
		sb.border_width_right = 0
		sb.border_width_bottom = mini(bottom_shadow, 2) if bottom_shadow > 0 else 0
	else:
		var side_bw := 1 if border_width <= 2 else 2
		sb.border_width_left = side_bw
		sb.border_width_top = side_bw
		sb.border_width_right = side_bw
		sb.border_width_bottom = side_bw + (1 if bottom_shadow > 0 else 0)

	if bottom_shadow > 0:
		sb.shadow_color = SHADOW_WARM
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)

	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


static func make_card_style(
	bg_color: Color = BG_SURFACE,
	border_color: Color = BORDER_HAIRLINE,
	radius: int = 20,
	elevated: bool = true
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2 if elevated else 1
	if elevated:
		sb.shadow_color = SHADOW_WARM
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


static func style_button(
	btn: Button,
	fill_color: Color,
	shadow_color: Color,
	text_color: Color = Color.WHITE,
	font_size: int = 18,
	radius: int = 16
) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill_color
	normal.border_color = shadow_color
	normal.set_corner_radius_all(radius)
	normal.anti_aliasing = true
	normal.anti_aliasing_size = 1.0
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 4
	normal.shadow_color = SHADOW_WARM
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0, 2)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill_color.lightened(0.06)
	hover.shadow_size = 6

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill_color.darkened(0.04)
	pressed.border_width_bottom = 2
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0, 1)
	pressed.content_margin_top = 12
	pressed.content_margin_bottom = 8

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#E7E0D3")
	disabled.border_color = Color("#D5CBB8")
	disabled.border_width_bottom = 2
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	_apply_button_font_colors(btn, text_color, text_color, text_color, TEXT_MUTED)
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_outline_button(
	btn: Button,
	border_color: Color = BORDER_SOFT,
	text_color: Color = TEXT_DARK,
	font_size: int = 17
) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = BG_SURFACE
	normal.border_color = border_color
	normal.set_corner_radius_all(14)
	normal.anti_aliasing = true
	normal.anti_aliasing_size = 1.0
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 2
	normal.shadow_color = SHADOW_WARM
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 1)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 9
	normal.content_margin_bottom = 9

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = BG_SUBTLE
	hover.border_color = border_color.darkened(0.08)
	hover.shadow_size = 4

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = BG_SUBTLE.darkened(0.04)
	pressed.border_width_bottom = 1
	pressed.shadow_size = 0
	pressed.content_margin_top = 10
	pressed.content_margin_bottom = 8

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = BG_SUBTLE
	disabled.border_color = BORDER_HAIRLINE
	disabled.border_width_bottom = 1
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	_apply_button_font_colors(btn, text_color, text_color, text_color, TEXT_MUTED)
	btn.add_theme_font_override("font", get_display_font() if font_size >= 16 else get_display_medium_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_soft_button(
	btn: Button,
	tint_bg: Color,
	text_color: Color,
	font_size: int = 14,
	radius: int = 14
) -> void:
	var subtle_border := Color(text_color.r, text_color.g, text_color.b, 0.14)
	var normal := StyleBoxFlat.new()
	normal.bg_color = tint_bg
	normal.border_color = subtle_border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(radius)
	normal.anti_aliasing = true
	normal.anti_aliasing_size = 1.0
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = tint_bg.darkened(0.05) if tint_bg.get_luminance() > 0.5 else tint_bg.lightened(0.08)
	hover.border_color = Color(text_color.r, text_color.g, text_color.b, 0.24)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = tint_bg.darkened(0.10) if tint_bg.get_luminance() > 0.5 else tint_bg.darkened(0.06)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = BG_SUBTLE
	disabled.border_color = BORDER_HAIRLINE

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	_apply_button_font_colors(btn, text_color, text_color, text_color, TEXT_MUTED)
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_segmented_button(
	btn: Button,
	active: bool,
	accent: Color = GREEN,
	font_size: int = 14
) -> void:
	if active:
		var text_col := TEXT_DARK if accent.get_luminance() > 0.65 else Color.WHITE
		var normal := StyleBoxFlat.new()
		normal.bg_color = accent
		normal.border_color = accent.darkened(0.18)
		normal.set_corner_radius_all(12)
		normal.anti_aliasing = true
		normal.anti_aliasing_size = 1.0
		normal.border_width_left = 0
		normal.border_width_top = 0
		normal.border_width_right = 0
		normal.border_width_bottom = 2
		normal.shadow_color = SHADOW_WARM
		normal.shadow_size = 3
		normal.shadow_offset = Vector2(0, 1)
		normal.content_margin_left = 14
		normal.content_margin_right = 14
		normal.content_margin_top = 8
		normal.content_margin_bottom = 8

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = accent.lightened(0.06)

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = accent.darkened(0.05)

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("disabled", normal)
		_apply_button_font_colors(btn, text_col, text_col, text_col, TEXT_MUTED)
		btn.add_theme_font_override("font", get_display_font())
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = BG_SUBTLE
		normal.border_color = Color(0.0, 0.0, 0.0, 0.0)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(12)
		normal.anti_aliasing = true
		normal.anti_aliasing_size = 1.0
		normal.content_margin_left = 14
		normal.content_margin_right = 14
		normal.content_margin_top = 8
		normal.content_margin_bottom = 8

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = BG_SURFACE
		hover.border_color = BORDER_HAIRLINE

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = BG_SUBTLE.darkened(0.05)

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("disabled", normal)
		_apply_button_font_colors(btn, TEXT_MUTED, TEXT_DARK, TEXT_DARK, BORDER_SOFT)
		btn.add_theme_font_override("font", get_display_medium_font())

	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_nav_button(
	btn: Button,
	active: bool,
	accent: Color = GREEN
) -> void:
	if active:
		var soft_bg := accent.lerp(BG_SURFACE, 0.84)
		var active_text := accent.darkened(0.18)
		var normal := StyleBoxFlat.new()
		normal.bg_color = soft_bg
		normal.border_color = Color(accent.r, accent.g, accent.b, 0.28)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(14)
		normal.anti_aliasing = true
		normal.anti_aliasing_size = 1.0
		normal.content_margin_left = 10
		normal.content_margin_right = 10
		normal.content_margin_top = 7
		normal.content_margin_bottom = 7

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = accent.lerp(BG_SURFACE, 0.78)

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = accent.lerp(BG_SURFACE, 0.72)

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("disabled", normal)
		_apply_button_font_colors(btn, active_text, active_text, active_text, TEXT_MUTED)
		btn.add_theme_font_override("font", get_display_font())
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		normal.border_color = Color(0.0, 0.0, 0.0, 0.0)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(14)
		normal.anti_aliasing = true
		normal.anti_aliasing_size = 1.0
		normal.content_margin_left = 10
		normal.content_margin_right = 10
		normal.content_margin_top = 7
		normal.content_margin_bottom = 7

		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = BG_SUBTLE

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = BG_SUBTLE.darkened(0.05)

		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("disabled", normal)
		_apply_button_font_colors(btn, TEXT_MUTED, TEXT_DARK, TEXT_DARK, BORDER_SOFT)
		btn.add_theme_font_override("font", get_display_medium_font())

	btn.add_theme_font_size_override("font_size", 13)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_progress_bar(
	bar: ProgressBar,
	fill_color: Color = GREEN,
	bg_color: Color = Color("#EAE0CE"),
	radius: int = 10
) -> void:
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = bg_color
	bg_sb.set_corner_radius_all(radius)
	bg_sb.anti_aliasing = true
	bg_sb.anti_aliasing_size = 1.0

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = fill_color
	fill_sb.set_corner_radius_all(radius)
	fill_sb.border_width_top = 1
	fill_sb.border_color = fill_color.lightened(0.18)
	fill_sb.anti_aliasing = true
	fill_sb.anti_aliasing_size = 1.0

	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fill_sb)
	bar.add_theme_font_override("font", get_display_font())
	bar.add_theme_color_override("font_color", TEXT_DARK)


static func style_option_button(
	opt: OptionButton,
	border_color: Color = BORDER_SOFT,
	text_color: Color = TEXT_DARK,
	font_size: int = 14
) -> void:
	style_outline_button(opt, border_color, text_color, font_size)
	var popup := opt.get_popup()
	if popup != null:
		var psb := StyleBoxFlat.new()
		psb.bg_color = BG_SURFACE
		psb.border_color = border_color
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(14)
		psb.anti_aliasing = true
		psb.anti_aliasing_size = 1.0
		psb.shadow_color = SHADOW_WARM
		psb.shadow_size = 8
		psb.shadow_offset = Vector2(0, 4)
		psb.content_margin_left = 8
		psb.content_margin_right = 8
		psb.content_margin_top = 6
		psb.content_margin_bottom = 6
		popup.add_theme_stylebox_override("panel", psb)

		var hsb := StyleBoxFlat.new()
		hsb.bg_color = BG_SUBTLE
		hsb.set_corner_radius_all(8)
		hsb.anti_aliasing = true
		popup.add_theme_stylebox_override("hover", hsb)
		popup.add_theme_color_override("font_color", TEXT_DARK)
		popup.add_theme_color_override("font_hover_color", TEXT_DARK)
		popup.add_theme_font_override("font", get_body_bold_font())
		popup.add_theme_font_size_override("font_size", font_size)


static func style_check_button(
	cb: CheckButton,
	text_color: Color = TEXT_DARK,
	font_size: int = 14
) -> void:
	_apply_button_font_colors(cb, text_color, text_color, text_color, TEXT_MUTED)
	cb.add_theme_font_override("font", get_body_bold_font())
	cb.add_theme_font_size_override("font_size", font_size)
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func make_heading(
	text: String,
	font_size: int = 22,
	color: Color = TEXT_DARK,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", get_display_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_label(
	text: String,
	font_size: int = 18,
	color: Color = TEXT_DARK,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", get_display_font() if font_size >= 18 else get_body_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_pill(
	text: String,
	bg: Color,
	text_col: Color = Color.WHITE,
	font_size: int = 14
) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(999)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	pc.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.add_theme_font_override("font", get_body_bold_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", text_col)
	pc.add_child(lbl)
	return pc
