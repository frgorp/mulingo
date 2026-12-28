class_name UITheme
extends RefCounted

# Warm hand-painted Studio Ghibli / Kiki's Delivery Service storybook palette & Control helpers.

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
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width + bottom_shadow
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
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
	normal.border_width_left = 2
	normal.border_width_top = 2
	normal.border_width_right = 2
	normal.border_width_bottom = 5
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill_color.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill_color.darkened(0.05)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 12
	pressed.content_margin_bottom = 8

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#DDE3EC")
	disabled.border_color = Color("#C2CCDA")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_outline_button(
	btn: Button,
	border_color: Color = BORDER_SOFT,
	text_color: Color = TEXT_DARK,
	font_size: int = 17
) -> void:
	style_button(btn, BG_CARD, border_color, text_color, font_size, 15)


static func style_option_button(
	opt: OptionButton,
	border_color: Color = BORDER_SOFT,
	text_color: Color = TEXT_DARK,
	font_size: int = 14
) -> void:
	style_button(opt, BG_CARD, border_color, text_color, font_size, 14)
	opt.add_theme_color_override("font_focus_color", text_color)
	opt.add_theme_color_override("font_hover_pressed_color", text_color)
	var popup := opt.get_popup()
	if popup != null:
		var psb := StyleBoxFlat.new()
		psb.bg_color = BG_CARD
		psb.border_color = border_color
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(12)
		psb.content_margin_left = 8
		psb.content_margin_right = 8
		psb.content_margin_top = 6
		psb.content_margin_bottom = 6
		popup.add_theme_stylebox_override("panel", psb)
		var hsb := StyleBoxFlat.new()
		hsb.bg_color = Color("#EDE3CF")
		hsb.set_corner_radius_all(8)
		popup.add_theme_stylebox_override("hover", hsb)
		popup.add_theme_color_override("font_color", TEXT_DARK)
		popup.add_theme_color_override("font_hover_color", TEXT_DARK)
		popup.add_theme_font_size_override("font_size", font_size)


static func make_label(text: String, font_size: int = 18, color: Color = TEXT_DARK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_pill(text: String, bg: Color, text_col: Color = Color.WHITE, font_size: int = 14) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	pc.add_theme_stylebox_override("panel", sb)
	var lbl := make_label(text, font_size, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	pc.add_child(lbl)
	return pc
