class_name PracticeHubScreen
extends VBoxContainer

# Unified "Practice" Hub combining:
#  1. Daily Pitch  (Ear training, live mic pitch drills & vocal warm-ups)
#  2. Free Studio  (9-instrument sandbox, chords, scales & intonation tuner)

signal launch_daily_pitch(mode: String)

const MODE_DEFS := [
	{"id": "daily", "label": "Daily Pitch", "color": UITheme.BLUE},
	{"id": "studio", "label": "Free Studio", "color": UITheme.PURPLE},
]

var daily_screen: DailyPitchScreen
var studio_screen: PracticeStudioScreen

var _mode_btns: Dictionary = {}
var _active_mode: String = "daily"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	# Clean 2-mode segmented pill tray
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
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): select_mode(mid))
		_mode_btns[mid] = {"btn": b, "color": accent}
		bar.add_child(b)

	daily_screen = DailyPitchScreen.new()
	daily_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_screen.launch_daily_pitch.connect(func(mode: String): launch_daily_pitch.emit(mode))
	add_child(daily_screen)

	studio_screen = PracticeStudioScreen.new()
	studio_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(studio_screen)

	select_mode("daily")


func get_active_mode() -> String:
	return _active_mode


func select_mode(mode_id: String) -> void:
	stop_all()
	var target := "studio" if mode_id == "studio" else "daily"
	_active_mode = target

	if daily_screen != null:
		daily_screen.visible = (target == "daily")
	if studio_screen != null:
		studio_screen.visible = (target == "studio")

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

	if target == "studio" and studio_screen != null:
		studio_screen.select_studio_tab(AppState.get_active_instrument())
	else:
		refresh()


func refresh() -> void:
	if daily_screen != null:
		daily_screen.refresh()
	if studio_screen != null and studio_screen.has_method("refresh"):
		studio_screen.call("refresh")


func stop_all() -> void:
	if daily_screen != null:
		daily_screen.stop_mic_test()
	if studio_screen != null:
		studio_screen.stop_all_mics()
