class_name DailyPitchScreen
extends VBoxContainer

# Daily Pitch Training Hub:
# - Shows daily pitch streak status
# - Lets user pick training mode (Mixed Ear + Mic, Quiet Ear Only, Live Mic & Singing)
# - Lets user configure vocal range (Kids/Soprano, Mid/Alto, Low/Tenor-Bass)
# - Includes a live "Test My Microphone" pitch preview!

signal launch_daily_pitch(mode: String)

var _status_lbl: Label
var _mascot: MascotWidget
var _modes_grid: GridContainer
var _range_btns: Dictionary = {}
var _mic_test_btn: Button
var _tuner_lane: VocalPitchLaneWidget
var _testing_mic := false


func _ready() -> void:
	add_theme_constant_override("separation", 16)

	# Hero Daily Pitch Card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#EEF4F6"), UITheme.BLUE, 20, 2, 4))
	add_child(hero)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hero.add_child(hb)

	_mascot = MascotWidget.new()
	_mascot.set_character("pip")
	_mascot.set_mood("singing")
	hb.add_child(_mascot)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hb.add_child(hv)

	hv.add_child(UITheme.make_label("Daily Pitch Training", 26, UITheme.TEXT_DARK))
	_status_lbl = UITheme.make_label("Train your musical ear and voice every day to grow your streak!", 16, UITheme.TEXT_MUTED)
	hv.add_child(_status_lbl)

	# Mode Cards
	var modes := [
		{
			"id": "mixed",
			"title": "Daily Pitch Mix (Recommended)",
			"desc": "Ear training + instrument matching + live microphone pitch matching! (6 fun drills, +50 XP)",
			"color": UITheme.GREEN,
			"shadow": UITheme.GREEN_SHADOW,
			"btn": "START DAILY MIX",
		},
		{
			"id": "mic",
			"title": "Live Mic & Singing Pitch Challenge",
			"desc": "Sing or play notes into your mic along the glowing pitch lane! (+55 XP)",
			"color": UITheme.PURPLE,
			"shadow": UITheme.PURPLE_SHADOW,
			"btn": "START MIC CHALLENGE",
		},
		{
			"id": "ear",
			"title": "Quiet Ear Training (No Mic Needed)",
			"desc": "High vs. low, intervals, chords & ear recognition — great anywhere! (+45 XP)",
			"color": UITheme.BLUE,
			"shadow": UITheme.BLUE_SHADOW,
			"btn": "START EAR WORKOUT",
		},
	]

	# Tablet-first 3-column mode cards (falls back to 1 column on narrow phones)
	_modes_grid = GridContainer.new()
	_modes_grid.columns = 3
	_modes_grid.add_theme_constant_override("h_separation", 14)
	_modes_grid.add_theme_constant_override("v_separation", 14)
	add_child(_modes_grid)
	resized.connect(func():
		if _modes_grid != null:
			_modes_grid.columns = 3 if size.x >= 780.0 else 1
	)

	for m in modes:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, m["color"], 18, 2, 4))
		_modes_grid.add_child(card)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		card.add_child(col)

		var tv := VBoxContainer.new()
		tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 6)
		col.add_child(tv)
		tv.add_child(UITheme.make_label(m["title"], 18, UITheme.TEXT_DARK))
		tv.add_child(UITheme.make_label(m["desc"], 14, UITheme.TEXT_MUTED))

		var b := Button.new()
		b.text = m["btn"]
		b.custom_minimum_size = Vector2(0, 48)
		UITheme.style_button(b, m["color"], m["shadow"], Color.WHITE, 15)
		var mode_id: String = m["id"]
		b.pressed.connect(func():
			stop_mic_test()
			launch_daily_pitch.emit(mode_id)
		)
		col.add_child(b)

	# Vocal Range + Live Mic Check Card
	var mic_card := PanelContainer.new()
	mic_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	add_child(mic_card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	mic_card.add_child(mv)
	mv.add_child(UITheme.make_label("Voice Range & Microphone Check", 19, UITheme.TEXT_DARK))

	var rng_row := HFlowContainer.new()
	rng_row.add_theme_constant_override("h_separation", 8)
	rng_row.add_theme_constant_override("v_separation", 8)
	mv.add_child(rng_row)
	for rid in ["kids", "alto", "low"]:
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var rb := Button.new()
		rb.text = "%s (%s)" % [rinfo["name"], rinfo["label"]]
		rb.pressed.connect(func():
			AppState.set_vocal_range_id(rid)
			AudioEngine.play_note(int(rinfo["home_midi"]), 0.6, "voice")
			refresh()
		)
		_range_btns[rid] = rb
		rng_row.add_child(rb)

	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 10)
	mv.add_child(test_row)

	_mic_test_btn = Button.new()
	_mic_test_btn.text = "Test My Microphone"
	UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
	_mic_test_btn.pressed.connect(_toggle_mic_test)
	test_row.add_child(_mic_test_btn)

	var ref_btn := Button.new()
	ref_btn.text = "Play Reference Note"
	UITheme.style_outline_button(ref_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 15)
	ref_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		AudioEngine.play_note(int(vr["home_midi"]), 1.1, "voice")
	)
	test_row.add_child(ref_btn)

	_tuner_lane = VocalPitchLaneWidget.new()
	_tuner_lane.visible = false
	mv.add_child(_tuner_lane)

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	refresh()


func refresh() -> void:
	if AppState.is_daily_pitch_done_today():
		_status_lbl.text = "Daily Pitch goal COMPLETED today! Great job — play a bonus round anytime!"
		_mascot.set_mood("excited")
	else:
		_status_lbl.text = "Today's Daily Pitch Challenge is ready! Sing, play, or train your ear to earn +50 XP!"
		_mascot.set_mood("singing")

	var active_range := AppState.get_vocal_range_id()
	for rid in _range_btns.keys():
		var btn: Button = _range_btns[rid]
		if rid == active_range:
			UITheme.style_button(btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)

	var vr := MusicTheory.get_vocal_range(active_range)
	_tuner_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.5, true)


func stop_mic_test() -> void:
	if _testing_mic:
		_testing_mic = false
		MicPitchEngine.stop_listening()
		_tuner_lane.visible = false
		_mic_test_btn.text = "Test My Microphone"


func _toggle_mic_test() -> void:
	if _testing_mic:
		stop_mic_test()
	else:
		_testing_mic = true
		_tuner_lane.visible = true
		_mic_test_btn.text = "Stop Mic Test"
		MicPitchEngine.start_listening()


func _on_pitch_updated(info: Dictionary) -> void:
	if _testing_mic and _tuner_lane.visible:
		_tuner_lane.feed_pitch(info, 0.05)
