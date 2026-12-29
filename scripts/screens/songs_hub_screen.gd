class_name SongsHubScreen
extends VBoxContainer

# Unified "Songs" Hub hosting all 4 play-along & social music modes:
#  1. Songbook   (Global Songbook: 18+ songs across Lv 1-4 & 8+ cultures + Sheet Photo OMR)
#  2. Pop Band   (Verse / Pre-Chorus / Chorus backing band, grooves & Capo transposer)
#  3. Karaoke    (Live singing pitch lane, trouble-note coach & YouTube/lyrics import)
#  4. Duet (2P)  (Split-screen 2-player harmonized duets & Free Jam)

signal celebration_requested

const NARROW_MOBILE_BREAKPOINT := 560.0

const MODE_DEFS := [
	{"id": "songbook", "label": "Songbook", "compact_label": "Songbook", "color": UITheme.RED},
	{"id": "pop", "label": "Pop Band", "compact_label": "Pop", "color": UITheme.YELLOW},
	{"id": "karaoke", "label": "Karaoke", "compact_label": "Karaoke", "color": UITheme.ROSE},
	{"id": "duet", "label": "Duet (2P)", "compact_label": "Duet (2P)", "color": UITheme.PURPLE},
]

var songbook_screen: SongbookScreen
var pop_screen: PopStageScreen
var karaoke_screen: KaraokeScreen
var duet_screen: DuetScreen

var _bar_grid: GridContainer
var _mode_btns: Dictionary = {}
var _active_mode: String = "songbook"
var _duet_notice_card: PanelContainer
var _duet_notice_lbl: Label
var _duet_notice_dismissed: bool = false


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	# Calm segmented pill tray
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tray_sb := StyleBoxFlat.new()
	tray_sb.bg_color = Color("#EDE4D5")
	tray_sb.border_color = UITheme.BORDER_HAIRLINE
	tray_sb.set_border_width_all(1)
	tray_sb.set_corner_radius_all(16)
	tray_sb.anti_aliasing = true
	tray_sb.content_margin_left = 4
	tray_sb.content_margin_right = 4
	tray_sb.content_margin_top = 4
	tray_sb.content_margin_bottom = 4
	tray.add_theme_stylebox_override("panel", tray_sb)
	add_child(tray)

	_bar_grid = GridContainer.new()
	_bar_grid.columns = 4
	_bar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_grid.add_theme_constant_override("h_separation", 4)
	_bar_grid.add_theme_constant_override("v_separation", 4)
	tray.add_child(_bar_grid)

	for raw_m in MODE_DEFS:
		var m: Dictionary = raw_m
		var mid: String = str(m["id"])
		var accent: Color = m["color"] as Color
		var b := Button.new()
		b.text = str(m["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): select_mode(mid))
		_mode_btns[mid] = {
			"btn": b,
			"color": accent,
			"label": str(m["label"]),
			"compact_label": str(m["compact_label"]),
		}
		_bar_grid.add_child(b)

	# Compact 1-line dismissible tip when Duet (2P) is opened programmatically on narrow phones
	_duet_notice_card = PanelContainer.new()
	_duet_notice_card.visible = false
	_duet_notice_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = UITheme.GOLD_TINT
	nsb.border_color = UITheme.YELLOW.lerp(UITheme.BORDER_HAIRLINE, 0.4)
	nsb.set_border_width_all(1)
	nsb.set_corner_radius_all(12)
	nsb.anti_aliasing = true
	nsb.content_margin_left = 12
	nsb.content_margin_right = 8
	nsb.content_margin_top = 6
	nsb.content_margin_bottom = 6
	_duet_notice_card.add_theme_stylebox_override("panel", nsb)
	add_child(_duet_notice_card)

	var nhb := HBoxContainer.new()
	nhb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nhb.add_theme_constant_override("separation", 8)
	_duet_notice_card.add_child(nhb)

	_duet_notice_lbl = UITheme.make_label(
		"Tip: Duet (2P) works best on Tablet or Landscape",
		14,
		UITheme.ORANGE_SHADOW
	)
	_duet_notice_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_duet_notice_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nhb.add_child(_duet_notice_lbl)

	var dismiss_btn := Button.new()
	dismiss_btn.text = "✕"
	dismiss_btn.tooltip_text = "Dismiss tip"
	dismiss_btn.custom_minimum_size = Vector2(38, 38)
	dismiss_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(dismiss_btn, Color("#F6E7C8"), UITheme.ORANGE_SHADOW, 14, 10)
	dismiss_btn.pressed.connect(func():
		_duet_notice_dismissed = true
		_duet_notice_card.visible = false
	)
	nhb.add_child(dismiss_btn)

	songbook_screen = SongbookScreen.new()
	songbook_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	songbook_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(songbook_screen)

	pop_screen = PopStageScreen.new()
	pop_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(pop_screen)

	karaoke_screen = KaraokeScreen.new()
	karaoke_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	karaoke_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(karaoke_screen)

	duet_screen = DuetScreen.new()
	duet_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duet_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(duet_screen)

	resized.connect(_update_responsive_bar)
	_update_responsive_bar()
	select_mode("songbook")


func _effective_width() -> float:
	var vp_w: float = get_viewport_rect().size.x
	var w: float = size.x
	if w <= 1.0:
		return vp_w if vp_w > 1.0 else 1280.0
	if vp_w > 1.0:
		return minf(w, vp_w)
	return w


func _is_narrow_mobile() -> bool:
	return _effective_width() < NARROW_MOBILE_BREAKPOINT


func _update_responsive_bar() -> void:
	if _bar_grid == null:
		return
	var narrow: bool = _is_narrow_mobile()
	add_theme_constant_override("separation", 5 if narrow else 8)
	_bar_grid.columns = 3 if narrow else 4

	var sb_btn: Button = (_mode_btns["songbook"] as Dictionary)["btn"] as Button
	var kar_btn: Button = (_mode_btns["karaoke"] as Dictionary)["btn"] as Button
	var pop_btn: Button = (_mode_btns["pop"] as Dictionary)["btn"] as Button
	var duet_btn: Button = (_mode_btns["duet"] as Dictionary)["btn"] as Button

	# Progressive disclosure on narrow portrait phones (< 560px):
	# Hide Duet (2P) tab & present a single-row 3-tab switcher: Songbook | Karaoke | Pop
	duet_btn.visible = not narrow
	if narrow:
		_bar_grid.move_child(sb_btn, 0)
		_bar_grid.move_child(kar_btn, 1)
		_bar_grid.move_child(pop_btn, 2)
		_bar_grid.move_child(duet_btn, 3)
	else:
		_bar_grid.move_child(sb_btn, 0)
		_bar_grid.move_child(pop_btn, 1)
		_bar_grid.move_child(kar_btn, 2)
		_bar_grid.move_child(duet_btn, 3)

	_apply_mode_button_styles(narrow)
	_update_duet_notice_visibility(narrow)


func _apply_mode_button_styles(narrow: bool) -> void:
	var fs: int = 16 if narrow else 14
	var btn_h: float = 48.0 if narrow else 38.0
	for key in _mode_btns.keys():
		var mid: String = str(key)
		var entry: Dictionary = _mode_btns[mid] as Dictionary
		var btn: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var is_active: bool = (mid == _active_mode)
		btn.text = str(entry["compact_label"]) if narrow else str(entry["label"])
		btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_segmented_button(btn, is_active, accent, fs)
		if narrow:
			btn.add_theme_font_override("font", UITheme.get_display_font())
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := btn.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = 6 if narrow else 14
				sb.content_margin_right = 6 if narrow else 14
				sb.content_margin_top = 8
				sb.content_margin_bottom = 8
				if not is_active and st_name == "normal":
					sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
					sb.set_border_width_all(0)


func _update_duet_notice_visibility(narrow: bool) -> void:
	if _duet_notice_card != null:
		_duet_notice_card.visible = (_active_mode == "duet") and narrow and (not _duet_notice_dismissed)


func get_active_mode() -> String:
	return _active_mode


func select_mode(mode_id: String) -> void:
	stop_all()
	var target: String = mode_id if _mode_btns.has(mode_id) else "songbook"
	if target != "duet":
		_duet_notice_dismissed = false
	_active_mode = target

	if songbook_screen != null:
		songbook_screen.visible = (target == "songbook")
	if pop_screen != null:
		pop_screen.visible = (target == "pop")
	if karaoke_screen != null:
		karaoke_screen.visible = (target == "karaoke")
	if duet_screen != null:
		duet_screen.visible = (target == "duet")

	var narrow: bool = _is_narrow_mobile()
	_apply_mode_button_styles(narrow)
	_update_duet_notice_visibility(narrow)
	refresh()


func refresh() -> void:
	if songbook_screen != null:
		songbook_screen.refresh()
	if pop_screen != null:
		pop_screen.refresh()
	if karaoke_screen != null and karaoke_screen.has_method("refresh"):
		karaoke_screen.call("refresh")
	if duet_screen != null and duet_screen.has_method("refresh"):
		duet_screen.call("refresh")


func stop_all() -> void:
	if songbook_screen != null:
		songbook_screen.stop_song()
	if pop_screen != null:
		pop_screen.stop_pop_jam()
	if karaoke_screen != null:
		karaoke_screen.stop_karaoke()
	if duet_screen != null:
		duet_screen.stop_duet()
