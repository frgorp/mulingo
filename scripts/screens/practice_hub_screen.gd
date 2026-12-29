class_name PracticeHubScreen
extends VBoxContainer

# Unified "Practice" Hub combining:
#  1. Daily Pitch  (Ear training, live mic pitch drills & vocal warm-ups)
#  2. Sight-Read   (60s Sight-Reading Sprint & Weak-Notes Focus Trainer)
#  3. Free Studio  (9-instrument sandbox, chords, scales & intonation tuner)

signal launch_daily_pitch(mode: String)
signal celebration_requested

const MODE_DEFS := [
	{"id": "daily", "label": "Daily Pitch", "short": "Daily", "color": UITheme.BLUE},
	{"id": "sprint", "label": "Sight-Read", "short": "Sight-Read", "color": UITheme.TEAL},
	{"id": "studio", "label": "Free Studio", "short": "Studio", "color": UITheme.PURPLE},
]

var daily_screen: DailyPitchScreen
var sprint_screen: SightReadingSprintScreen
var studio_screen: PracticeStudioScreen

var _mode_btns: Dictionary = {}
var _active_mode: String = "daily"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	# Clean 3-mode recessed segmented pill tray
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

	var bar := HBoxContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_constant_override("separation", 6)
	tray.add_child(bar)

	for raw_m in MODE_DEFS:
		var m: Dictionary = raw_m
		var mid: String = str(m["id"])
		var accent: Color = m["color"] as Color
		var b := Button.new()
		b.text = str(m["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func(): select_mode(mid))
		_mode_btns[mid] = {
			"btn": b,
			"color": accent,
			"label": str(m["label"]),
			"short": str(m["short"]),
		}
		bar.add_child(b)

	daily_screen = DailyPitchScreen.new()
	daily_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_screen.launch_daily_pitch.connect(func(mode: String): launch_daily_pitch.emit(mode))
	add_child(daily_screen)

	sprint_screen = SightReadingSprintScreen.new()
	sprint_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprint_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(sprint_screen)

	studio_screen = PracticeStudioScreen.new()
	studio_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(studio_screen)

	resized.connect(_update_responsive_tabs)
	select_mode("daily")
	_update_responsive_tabs()


func _effective_width() -> float:
	var vp_w := get_viewport_rect().size.x
	var w := size.x
	if w <= 1.0:
		return vp_w if vp_w > 1.0 else 1280.0
	if vp_w > 1.0:
		return minf(w, vp_w)
	return w


func _update_responsive_tabs() -> void:
	var eff_w: float = _effective_width()
	var small_mob: bool = (eff_w < 560.0)
	var ultra_narrow: bool = (eff_w < 400.0)
	var font_sz: int = 15 if ultra_narrow else (16 if small_mob else 14)
	var btn_h: float = 48.0 if small_mob else 42.0
	var h_pad: int = 6 if ultra_narrow else (10 if small_mob else 14)

	for key in _mode_btns.keys():
		var mid: String = str(key)
		var entry: Dictionary = _mode_btns[mid]
		var btn: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var is_active: bool = (mid == _active_mode)
		btn.text = str(entry["short"]) if small_mob else str(entry["label"])
		btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_segmented_button(btn, is_active, accent, font_sz)
		if small_mob:
			btn.add_theme_font_override("font", UITheme.get_display_font())
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := btn.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = h_pad
				sb.content_margin_right = h_pad
				if not is_active and st_name == "normal":
					sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
					sb.set_border_width_all(0)


func get_active_mode() -> String:
	return _active_mode


func select_mode(mode_id: String) -> void:
	stop_all()
	var target: String = mode_id if _mode_btns.has(mode_id) else "daily"
	_active_mode = target

	if daily_screen != null:
		daily_screen.visible = (target == "daily")
	if sprint_screen != null:
		sprint_screen.visible = (target == "sprint")
	if studio_screen != null:
		studio_screen.visible = (target == "studio")

	_update_responsive_tabs()

	if target == "studio" and studio_screen != null:
		studio_screen.select_studio_tab(AppState.get_active_instrument())
	else:
		refresh()


func refresh() -> void:
	if daily_screen != null:
		daily_screen.refresh()
	if sprint_screen != null:
		sprint_screen.refresh()
	if studio_screen != null and studio_screen.has_method("refresh"):
		studio_screen.call("refresh")


func stop_all() -> void:
	if daily_screen != null:
		daily_screen.stop_mic_test()
	if sprint_screen != null:
		sprint_screen.stop_sprint()
	if studio_screen != null:
		studio_screen.stop_all_mics()
