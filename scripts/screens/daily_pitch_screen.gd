class_name DailyPitchScreen
extends VBoxContainer

# Daily Pitch Training Hub:
# - Shows daily pitch streak status & today's Daily XP Goal progress pill
# - Lets user pick training mode (Mixed Ear + Mic, Quiet Ear Only, Live Mic & Singing)
# - Lets user configure vocal range (High/Soprano, Mid/Alto, Low/Tenor-Bass)
# - Includes a live "Test My Microphone" pitch preview!

signal launch_daily_pitch(mode: String)

var _hero_box: BoxContainer
var _status_lbl: Label
var _daily_xp_pill: PanelContainer
var _daily_xp_lbl: Label
var _mascot: MascotWidget
var _modes_grid: GridContainer
var _range_btns: Dictionary = {}
var _mic_test_btn: Button
var _tuner_lane: VocalPitchLaneWidget
var _testing_mic := false


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	# Hero Daily Pitch Card (calm sky-tinted storybook surface)
	var hero := PanelContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SKY_TINT, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(hero)

	_hero_box = BoxContainer.new()
	_hero_box.vertical = false
	_hero_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_box.add_theme_constant_override("separation", 14)
	hero.add_child(_hero_box)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(72, 72)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mascot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mascot.set_character("pip")
	_mascot.set_mood("singing")
	_hero_box.add_child(_mascot)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_theme_constant_override("separation", 6)
	_hero_box.add_child(hv)

	var title_flow := HFlowContainer.new()
	title_flow.add_theme_constant_override("h_separation", 10)
	title_flow.add_theme_constant_override("v_separation", 6)
	hv.add_child(title_flow)

	var h_title := UITheme.make_heading("Daily Pitch Training", 24, UITheme.TEXT_DARK)
	h_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_flow.add_child(h_title)

	_daily_xp_pill = UITheme.make_pill("Today: 0 / 50 XP", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 13)
	_daily_xp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_xp_lbl = _daily_xp_pill.get_child(0) as Label
	title_flow.add_child(_daily_xp_pill)

	_status_lbl = UITheme.make_label("Train your musical ear and voice every day to grow your streak!", 15, UITheme.TEXT_MUTED)
	hv.add_child(_status_lbl)

	# Mode Cards
	var modes := [
		{
			"id": "mixed",
			"tag": "RECOMMENDED",
			"tag_bg": UITheme.SAGE_TINT,
			"tag_fg": UITheme.GREEN_SHADOW,
			"title": "Daily Pitch Mix",
			"desc": "Ear training + instrument matching + live microphone pitch matching! (6 fun drills, +50 XP)",
			"color": UITheme.GREEN,
			"shadow": UITheme.GREEN_SHADOW,
			"btn": "START DAILY MIX",
		},
		{
			"id": "mic",
			"tag": "LIVE MIC",
			"tag_bg": Color("#F1ECF7"),
			"tag_fg": UITheme.PURPLE_SHADOW,
			"title": "Live Mic & Singing Pitch",
			"desc": "Sing or play notes into your mic along the glowing pitch lane! (+55 XP)",
			"color": UITheme.PURPLE,
			"shadow": UITheme.PURPLE_SHADOW,
			"btn": "START MIC CHALLENGE",
		},
		{
			"id": "ear",
			"tag": "QUIET ROOM",
			"tag_bg": UITheme.SKY_TINT,
			"tag_fg": UITheme.BLUE_SHADOW,
			"title": "Quiet Ear Training",
			"desc": "High vs. low, intervals, chords & ear recognition — great anywhere! (+45 XP)",
			"color": UITheme.BLUE,
			"shadow": UITheme.BLUE_SHADOW,
			"btn": "START EAR WORKOUT",
		},
	]

	# Tablet-first 3-column mode cards (falls back to 1 column on narrow phones)
	_modes_grid = GridContainer.new()
	_modes_grid.columns = 3
	_modes_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modes_grid.add_theme_constant_override("h_separation", 14)
	_modes_grid.add_theme_constant_override("v_separation", 14)
	add_child(_modes_grid)

	for raw_m in modes:
		var m: Dictionary = raw_m
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true))
		_modes_grid.add_child(card)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 10)
		card.add_child(col)

		var top_bar := ColorRect.new()
		top_bar.color = m["color"]
		top_bar.custom_minimum_size = Vector2(0, 4)
		top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(top_bar)

		var tag_row := HBoxContainer.new()
		col.add_child(tag_row)
		tag_row.add_child(UITheme.make_pill(str(m["tag"]), m["tag_bg"], m["tag_fg"], 11))

		var tv := VBoxContainer.new()
		tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 6)
		col.add_child(tv)
		tv.add_child(UITheme.make_heading(str(m["title"]), 18, UITheme.TEXT_DARK))
		tv.add_child(UITheme.make_label(str(m["desc"]), 14, UITheme.TEXT_MUTED))

		var b := Button.new()
		b.text = str(m["btn"])
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(b, m["color"], m["shadow"], Color.WHITE, 14)
		var mode_id: String = str(m["id"])
		b.pressed.connect(func():
			stop_mic_test()
			launch_daily_pitch.emit(mode_id)
		)
		col.add_child(b)

	# Vocal Range + Live Mic Check Card
	var mic_card := PanelContainer.new()
	mic_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mic_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true))
	add_child(mic_card)

	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 10)
	mic_card.add_child(mv)
	mv.add_child(UITheme.make_heading("Voice Range & Microphone Check", 19, UITheme.TEXT_DARK))

	var rng_row := HFlowContainer.new()
	rng_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rng_row.add_theme_constant_override("h_separation", 8)
	rng_row.add_theme_constant_override("v_separation", 8)
	mv.add_child(rng_row)
	for raw_rid in ["soprano", "alto", "low"]:
		var rid: String = str(raw_rid)
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var rb := Button.new()
		rb.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["label"])]
		rb.custom_minimum_size = Vector2(0, 44)
		rb.pressed.connect(func():
			AppState.set_vocal_range_id(rid)
			AudioEngine.play_note(int(rinfo["home_midi"]), 0.6, "voice")
			refresh()
		)
		_range_btns[rid] = rb
		rng_row.add_child(rb)

	var test_row := HFlowContainer.new()
	test_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_row.add_theme_constant_override("h_separation", 10)
	test_row.add_theme_constant_override("v_separation", 8)
	mv.add_child(test_row)

	_mic_test_btn = Button.new()
	_mic_test_btn.text = "Test My Microphone"
	_mic_test_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)
	_mic_test_btn.pressed.connect(_toggle_mic_test)
	test_row.add_child(_mic_test_btn)

	var ref_btn := Button.new()
	ref_btn.text = "Play Reference Note"
	ref_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_soft_button(ref_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
	ref_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		AudioEngine.play_note(int(vr["home_midi"]), 1.1, "voice")
	)
	test_row.add_child(ref_btn)

	_tuner_lane = VocalPitchLaneWidget.new()
	_tuner_lane.visible = false
	_tuner_lane.custom_minimum_size = Vector2(0, 195)
	_tuner_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_child(_tuner_lane)

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	refresh()


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _update_responsive_layout() -> void:
	var w := _effective_width()
	if _hero_box != null:
		_hero_box.vertical = (w < 560.0)
	if _mascot != null:
		var m_sz := 56.0 if w < 560.0 else 72.0
		_mascot.custom_minimum_size = Vector2(m_sz, m_sz)
	if _modes_grid != null:
		_modes_grid.columns = 3 if w >= 780.0 else 1


func refresh() -> void:
	var today_xp := AppState.get_today_xp()
	var daily_goal := AppState.get_daily_xp_goal()
	var goal_done := AppState.is_daily_goal_complete()
	if _daily_xp_lbl != null:
		_daily_xp_lbl.text = "Today: %d / %d XP" % [today_xp, daily_goal]
		_daily_xp_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW if goal_done else UITheme.YELLOW_SHADOW)
	if _daily_xp_pill != null:
		var sb := _daily_xp_pill.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			var dup := sb.duplicate() as StyleBoxFlat
			dup.bg_color = UITheme.SAGE_TINT if goal_done else UITheme.GOLD_TINT
			_daily_xp_pill.add_theme_stylebox_override("panel", dup)

	if AppState.is_daily_pitch_done_today():
		_status_lbl.text = "Daily Pitch goal completed today! Great job — play a bonus round anytime!"
		_mascot.set_mood("excited")
	else:
		_status_lbl.text = "Today's Daily Pitch Challenge is ready! Sing, play, or train your ear to earn +50 XP!"
		_mascot.set_mood("singing")

	var active_range := AppState.get_vocal_range_id()
	for rid in _range_btns.keys():
		var btn: Button = _range_btns[rid]
		UITheme.style_segmented_button(btn, rid == active_range, UITheme.PURPLE, 14)

	var vr := MusicTheory.get_vocal_range(active_range)
	_tuner_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.5, true)


func stop_mic_test() -> void:
	if _testing_mic:
		_testing_mic = false
		MicPitchEngine.stop_listening()
		_tuner_lane.visible = false
		_mic_test_btn.text = "Test My Microphone"
		UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)


func _toggle_mic_test() -> void:
	if _testing_mic:
		stop_mic_test()
	else:
		_testing_mic = true
		_tuner_lane.visible = true
		_mic_test_btn.text = "Stop Mic Test"
		UITheme.style_button(_mic_test_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 15)
		MicPitchEngine.start_listening()


func _on_pitch_updated(info: Dictionary) -> void:
	if _testing_mic and _tuner_lane.visible:
		_tuner_lane.feed_pitch(info, 0.05)
