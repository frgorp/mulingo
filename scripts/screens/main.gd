extends Control

# Main application shell for Mulingo:
# - Responsive layout adapting smoothly across Desktop (Windows/macOS/Linux) and Android (Portrait/Tablet)
# - Top HUD bar: Kid Profile switcher, Active Instrument badge, Streak, XP, Gems, Mute toggle
# - Bottom Navigation Bar: Learn Map, Daily Pitch, Practice Studio, Badges
# - Full-screen overlays for Lesson Sessions & Kid Profile Picker + Celebration Confetti!

var _active_nav: String = "learn"
var _profile_btn: Button
var _inst_pill_lbl: Label
var _inst_pill: PanelContainer
var _streak_lbl: Label
var _xp_lbl: Label
var _gems_lbl: Label
var _mute_btn: Button

var _content_margin: MarginContainer
var _learn_screen: LearnPathScreen
var _daily_screen: DailyPitchScreen
var _karaoke_screen: KaraokeScreen
var _studio_screen: PracticeStudioScreen
var _badges_screen: BadgesScreen
var _nav_btns: Dictionary = {}

var _lesson_overlay: LessonSessionScreen
var _profile_overlay: ProfileScreen
var _confetti: CelebrationParticles


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	AppState.state_changed.connect(_refresh_hud_and_screens)
	resized.connect(_update_responsive_width)
	_update_responsive_width()
	_select_nav("learn")
	_refresh_hud_and_screens()


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_v := VBoxContainer.new()
	main_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_v.add_theme_constant_override("separation", 0)
	add_child(main_v)

	# --- TOP HUD BAR ---
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, UITheme.BORDER_SOFT, 0, 0, 2))
	main_v.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_hb)

	var brand := UITheme.make_label("MULINGO", 22, UITheme.GREEN)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_hb.add_child(brand)

	_profile_btn = Button.new()
	_profile_btn.text = "Player"
	UITheme.style_outline_button(_profile_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_profile_btn.pressed.connect(_open_profile_screen)
	top_hb.add_child(_profile_btn)

	_inst_pill = UITheme.make_pill("Piano", UITheme.BLUE, Color.WHITE, 13)
	_inst_pill_lbl = _inst_pill.get_child(0) as Label
	top_hb.add_child(_inst_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(spacer)

	var streak_p := UITheme.make_pill("Streak 0", UITheme.ORANGE, Color.WHITE, 13)
	_streak_lbl = streak_p.get_child(0) as Label
	top_hb.add_child(streak_p)

	var xp_p := UITheme.make_pill("0 XP", UITheme.YELLOW, UITheme.TEXT_DARK, 13)
	_xp_lbl = xp_p.get_child(0) as Label
	top_hb.add_child(xp_p)

	var gems_p := UITheme.make_pill("25 Gems", UITheme.BLUE, Color.WHITE, 13)
	_gems_lbl = gems_p.get_child(0) as Label
	top_hb.add_child(gems_p)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX ON"
	UITheme.style_outline_button(_mute_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 13)
	_mute_btn.pressed.connect(_toggle_mute)
	top_hb.add_child(_mute_btn)

	# --- SCROLLABLE RESPONSIVE CONTENT ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_v.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_content_margin = MarginContainer.new()
	_content_margin.add_theme_constant_override("margin_left", 16)
	_content_margin.add_theme_constant_override("margin_right", 16)
	_content_margin.add_theme_constant_override("margin_top", 18)
	_content_margin.add_theme_constant_override("margin_bottom", 26)
	center.add_child(_content_margin)

	var screens_box := VBoxContainer.new()
	screens_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_margin.add_child(screens_box)

	_learn_screen = LearnPathScreen.new()
	_learn_screen.start_lesson.connect(_launch_lesson)
	_learn_screen.start_daily_pitch.connect(func(): _launch_daily_pitch("mixed"))
	screens_box.add_child(_learn_screen)

	_daily_screen = DailyPitchScreen.new()
	_daily_screen.launch_daily_pitch.connect(_launch_daily_pitch)
	screens_box.add_child(_daily_screen)

	_karaoke_screen = KaraokeScreen.new()
	_karaoke_screen.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_karaoke_screen)

	_studio_screen = PracticeStudioScreen.new()
	screens_box.add_child(_studio_screen)

	_badges_screen = BadgesScreen.new()
	screens_box.add_child(_badges_screen)

	# --- BOTTOM NAVIGATION BAR ---
	var bottom_bar := PanelContainer.new()
	bottom_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, UITheme.BORDER_SOFT, 0, 2, 0))
	main_v.add_child(bottom_bar)

	var nav_hb := HBoxContainer.new()
	nav_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hb.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(nav_hb)

	var nav_items := [
		{"id": "learn", "label": "Learn Path", "color": UITheme.GREEN, "shadow": UITheme.GREEN_SHADOW},
		{"id": "daily", "label": "Daily Pitch", "color": UITheme.BLUE, "shadow": UITheme.BLUE_SHADOW},
		{"id": "karaoke", "label": "Karaoke", "color": Color("#E040FB"), "shadow": Color("#B025CC")},
		{"id": "studio", "label": "Studio", "color": UITheme.PURPLE, "shadow": UITheme.PURPLE_SHADOW},
		{"id": "badges", "label": "Badges", "color": UITheme.ORANGE, "shadow": UITheme.ORANGE_SHADOW},
	]
	for item in nav_items:
		var b := Button.new()
		b.text = item["label"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 50)
		var nid: String = item["id"]
		b.pressed.connect(func(): _select_nav(nid))
		_nav_btns[nid] = {"btn": b, "color": item["color"], "shadow": item["shadow"]}
		nav_hb.add_child(b)

	# --- FULL-SCREEN OVERLAYS ---
	_lesson_overlay = LessonSessionScreen.new()
	_lesson_overlay.visible = false
	_lesson_overlay.session_closed.connect(func(_done: bool):
		_lesson_overlay.visible = false
		_refresh_hud_and_screens()
	)
	_lesson_overlay.celebration_requested.connect(func(): _confetti.burst())
	add_child(_lesson_overlay)
	_lesson_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_profile_overlay = ProfileScreen.new()
	_profile_overlay.visible = false
	_profile_overlay.closed.connect(func():
		_profile_overlay.visible = false
		_refresh_hud_and_screens()
	)
	add_child(_profile_overlay)
	_profile_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_confetti = CelebrationParticles.new()
	add_child(_confetti)
	_confetti.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _update_responsive_width() -> void:
	if _content_margin == null:
		return
	var target_w := minf(maxf(340.0, size.x - 16.0), 820.0)
	_content_margin.custom_minimum_size = Vector2(target_w, 0)


func _select_nav(nav_id: String) -> void:
	_daily_screen.stop_mic_test()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	_active_nav = nav_id

	_learn_screen.visible = (nav_id == "learn")
	_daily_screen.visible = (nav_id == "daily")
	_karaoke_screen.visible = (nav_id == "karaoke")
	_studio_screen.visible = (nav_id == "studio")
	_badges_screen.visible = (nav_id == "badges")

	if nav_id == "studio":
		_studio_screen.select_studio_tab(AppState.get_active_instrument())

	for nid in _nav_btns.keys():
		var entry: Dictionary = _nav_btns[nid]
		var btn: Button = entry["btn"]
		if nid == nav_id:
			UITheme.style_button(btn, entry["color"], entry["shadow"], Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)

	_refresh_hud_and_screens()


func _refresh_hud_and_screens() -> void:
	var p := AppState.get_active_profile()
	var av := AppState.get_avatar_info(str(p.get("avatar", "gir")))
	var inst_id := AppState.get_active_instrument()
	var inst_info: Dictionary = MusicTheory.INSTRUMENTS.get(inst_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])

	_profile_btn.text = "[%s] %s" % [av["glyph"], str(p.get("name", "Player"))]
	_inst_pill_lbl.text = str(inst_info["name"])
	var sb := _inst_pill.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.bg_color = inst_info["color"]

	_streak_lbl.text = "Streak %d" % int(p.get("streak", 0))
	_xp_lbl.text = "%d XP" % int(p.get("xp", 0))
	_gems_lbl.text = "%d Gems" % int(p.get("gems", 0))

	_learn_screen.refresh()
	_daily_screen.refresh()
	_badges_screen.refresh()


func _open_profile_screen() -> void:
	_daily_screen.stop_mic_test()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	_profile_overlay.refresh()
	_profile_overlay.visible = true


func _toggle_mute() -> void:
	AudioEngine.set_muted(not AudioEngine.is_muted())
	_mute_btn.text = "MUTED" if AudioEngine.is_muted() else "SFX ON"


func _launch_lesson(lesson: Dictionary) -> void:
	_daily_screen.stop_mic_test()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	var inst_id := AppState.get_active_instrument()
	var exs := ExerciseGenerator.generate_for_lesson(lesson, inst_id, AppState.get_vocal_range_id())
	_lesson_overlay.visible = true
	_lesson_overlay.start_session(
		str(lesson["id"]),
		str(lesson["title"]),
		exs,
		false,
		int(lesson.get("xp", 35)),
		int(lesson.get("gems", 15)),
		inst_id
	)


func _launch_daily_pitch(mode: String) -> void:
	_daily_screen.stop_mic_test()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	var inst_id := AppState.get_active_instrument()
	var exs := ExerciseGenerator.generate_daily_pitch(mode, inst_id, AppState.get_vocal_range_id())
	var xp := 55 if mode == "mic" else (50 if mode == "mixed" else 45)
	_lesson_overlay.visible = true
	_lesson_overlay.start_session(
		"daily_pitch_" + mode,
		"Daily Pitch Training (%s)" % mode.capitalize(),
		exs,
		true,
		xp,
		20,
		inst_id
	)
