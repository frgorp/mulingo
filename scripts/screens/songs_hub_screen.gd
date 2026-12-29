class_name SongsHubScreen
extends VBoxContainer

# Unified "Songs" Hub hosting all 4 play-along & social music modes:
#  1. Songbook   (Global Songbook: 18+ songs across Lv 1-4 & 8+ cultures + Sheet Photo OMR)
#  2. Pop Band   (Verse / Pre-Chorus / Chorus backing band, grooves & Capo transposer)
#  3. Karaoke    (Live singing pitch lane, trouble-note coach & YouTube/lyrics import)
#  4. Duet (2P)  (Split-screen 2-player harmonized duets & Free Jam)

signal celebration_requested

const MODE_DEFS := [
	{"id": "songbook", "label": "Songbook", "color": UITheme.RED},
	{"id": "pop", "label": "Pop Band", "color": UITheme.YELLOW},
	{"id": "karaoke", "label": "Karaoke", "color": UITheme.ROSE},
	{"id": "duet", "label": "Duet (2P)", "color": UITheme.PURPLE},
]

var songbook_screen: SongbookScreen
var pop_screen: PopStageScreen
var karaoke_screen: KaraokeScreen
var duet_screen: DuetScreen

var _bar_grid: GridContainer
var _mode_btns: Dictionary = {}
var _active_mode: String = "songbook"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	# Calm segmented pill tray
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tray_sb := StyleBoxFlat.new()
	tray_sb.bg_color = Color("#EDE4D5")
	tray_sb.border_color = UITheme.BORDER_HAIRLINE
	tray_sb.set_border_width_all(1)
	tray_sb.set_corner_radius_all(16)
	tray_sb.anti_aliasing = true
	tray_sb.content_margin_left = 5
	tray_sb.content_margin_right = 5
	tray_sb.content_margin_top = 5
	tray_sb.content_margin_bottom = 5
	tray.add_theme_stylebox_override("panel", tray_sb)
	add_child(tray)

	_bar_grid = GridContainer.new()
	_bar_grid.columns = 4
	_bar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_grid.add_theme_constant_override("h_separation", 6)
	_bar_grid.add_theme_constant_override("v_separation", 6)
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
		_mode_btns[mid] = {"btn": b, "color": accent}
		_bar_grid.add_child(b)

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


func _update_responsive_bar() -> void:
	if _bar_grid == null:
		return
	var vp_w := get_viewport_rect().size.x
	var w := size.x
	if w <= 1.0:
		w = vp_w
	elif vp_w > 1.0:
		w = minf(w, vp_w)
	_bar_grid.columns = 4 if w >= 520.0 else 2


func get_active_mode() -> String:
	return _active_mode


func select_mode(mode_id: String) -> void:
	stop_all()
	var target := mode_id if _mode_btns.has(mode_id) else "songbook"
	_active_mode = target

	if songbook_screen != null:
		songbook_screen.visible = (target == "songbook")
	if pop_screen != null:
		pop_screen.visible = (target == "pop")
	if karaoke_screen != null:
		karaoke_screen.visible = (target == "karaoke")
	if duet_screen != null:
		duet_screen.visible = (target == "duet")

	for key in _mode_btns.keys():
		var mid: String = str(key)
		var entry: Dictionary = _mode_btns[mid]
		var btn: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var is_active := (mid == target)
		UITheme.style_segmented_button(btn, is_active, accent, 14)
		if not is_active:
			var nsb := btn.get_theme_stylebox("normal") as StyleBoxFlat
			if nsb != null:
				nsb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
				nsb.set_border_width_all(0)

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
