class_name DailyPitchScreen
extends VBoxContainer

# Daily Pitch Training Hub:
# - Shows daily pitch streak status & today's Daily XP Goal progress pill
# - Lets user pick training mode (Mixed Ear + Mic, Quiet Ear Only, Live Mic & Singing)
# - Lets user configure or 1-tap Auto-Detect vocal range (High/Soprano, Mid/Alto, Low/Tenor-Bass)
# - Includes a live "Test My Microphone" pitch preview AND a quick "60s Siren Warm-Up" glide coach!
# - 2-step Personal Range Calibration (comfortable LOW hum -> comfortable HIGH hum, or a smart 10-note
#   estimate if the singer stops early) saved via AppState.set_personal_vocal_range(lo, hi)
# - 1-tap Key Anchor (Do-Mi-Sol-Do) + live VocalCoachAnalyzer stability / scoop / drift tips

signal launch_daily_pitch(mode: String)

const SIREN_WARMUP_SECONDS := 60.0
const DETECT_SAMPLE_COUNT := 6
const CALIB_HOLD_SEC := 1.5
const CALIB_STEP_GAP_SEC := 0.6
const CALIB_STEP2_TIMEOUT_SEC := 7.0
const CALIB_EARLY_STOP_SILENCE_SEC := 2.6
const CALIB_EST_SPAN := 10
const NARROW_MOBILE_BREAKPOINT := 560.0

var _hero_card: PanelContainer
var _hero_box: BoxContainer
var _title_row: BoxContainer
var _hero_title: Label
var _status_lbl: Label
var _daily_xp_pill: PanelContainer
var _daily_xp_lbl: Label
var _mascot: MascotWidget
var _modes_grid: GridContainer
var _mode_cards: Array[PanelContainer] = []
var _mode_title_lbls: Array[Label] = []
var _mode_desc_lbls: Array[Label] = []
var _mode_tag_lbls: Array[Label] = []
var _mode_cta_entries: Array[Dictionary] = [] # [{btn, color, shadow}]
var _mic_card: PanelContainer
var _mic_heading: Label
var _rng_grid: GridContainer
var _test_grid: GridContainer
var _range_btns: Dictionary = {}
var _detect_range_btn: Button
var _mic_test_btn: Button
var _siren_warmup_btn: Button
var _ref_btn: Button
var _anchor_btn: Button
var _range_lbl: Label
var _mic_status_lbl: Label
var _tuner_lane: VocalPitchLaneWidget
var _testing_mic := false
var _mic_mode: String = "" # "", "tuner", "detect_range", "siren_warmup"
var _detect_samples: Array[float] = []
var _siren_remaining: float = 0.0
var _siren_cycles_done: int = 0
var _siren_next_delay: float = 0.0
# 2-step Personal Range Calibration state
var _calib_step: int = 0 # 0 idle, 1 = LOW hum, 2 = HIGH hum
var _calib_low_samples: Array[float] = []
var _calib_high_samples: Array[float] = []
var _calib_voiced_sec: float = 0.0
var _calib_step_elapsed: float = 0.0
var _calib_silence_sec: float = 0.0
var _calib_low_midi: float = -1.0
# Live Vocal Coach (mic test)
var _coach: VocalCoachAnalyzer = VocalCoachAnalyzer.new()
var _coach_tick: float = 0.0
var _last_pitch_usec: int = 0


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	# Hero Daily Pitch Card (calm sky-tinted storybook surface)
	_hero_card = PanelContainer.new()
	_hero_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SKY_TINT, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(_hero_card)

	_hero_box = BoxContainer.new()
	_hero_box.vertical = false
	_hero_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_box.add_theme_constant_override("separation", 14)
	_hero_card.add_child(_hero_box)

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

	_title_row = BoxContainer.new()
	_title_row.vertical = false
	_title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_row.add_theme_constant_override("separation", 10)
	hv.add_child(_title_row)

	_hero_title = UITheme.make_heading("Daily Pitch Training", 24, UITheme.TEXT_DARK)
	_hero_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_row.add_child(_hero_title)

	_daily_xp_pill = UITheme.make_pill("Today: 0 / 50 XP", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 13)
	_daily_xp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_xp_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_daily_xp_lbl = _daily_xp_pill.get_child(0) as Label
	_title_row.add_child(_daily_xp_pill)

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
		_mode_cards.append(card)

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
		var tag_pill := UITheme.make_pill(str(m["tag"]), m["tag_bg"], m["tag_fg"], 12)
		tag_row.add_child(tag_pill)
		var tag_lbl := tag_pill.get_child(0) as Label
		if tag_lbl != null:
			_mode_tag_lbls.append(tag_lbl)

		var tv := VBoxContainer.new()
		tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 6)
		col.add_child(tv)
		var mt_lbl := UITheme.make_heading(str(m["title"]), 18, UITheme.TEXT_DARK)
		tv.add_child(mt_lbl)
		_mode_title_lbls.append(mt_lbl)
		var md_lbl := UITheme.make_label(str(m["desc"]), 15, UITheme.TEXT_MUTED)
		tv.add_child(md_lbl)
		_mode_desc_lbls.append(md_lbl)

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
		_mode_cta_entries.append({"btn": b, "color": m["color"], "shadow": m["shadow"]})

	# Vocal Range + Auto-Detect + 60s Siren Warm-Up + Live Mic Check Card
	_mic_card = PanelContainer.new()
	_mic_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true))
	add_child(_mic_card)

	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 10)
	_mic_card.add_child(mv)

	_mic_heading = UITheme.make_heading("Voice Range & Microphone Check", 19, UITheme.TEXT_DARK)
	mv.add_child(_mic_heading)

	_range_lbl = UITheme.make_label("", 15, UITheme.PURPLE_SHADOW)
	_range_lbl.add_theme_font_override("font", UITheme.get_display_font())
	mv.add_child(_range_lbl)

	_rng_grid = GridContainer.new()
	_rng_grid.columns = 4
	_rng_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rng_grid.add_theme_constant_override("h_separation", 8)
	_rng_grid.add_theme_constant_override("v_separation", 8)
	mv.add_child(_rng_grid)

	for raw_rid in ["soprano", "alto", "low"]:
		var rid: String = str(raw_rid)
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var rb := Button.new()
		rb.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["label"])]
		rb.custom_minimum_size = Vector2(0, 44)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.pressed.connect(func():
			if _mic_mode == "detect_range":
				stop_mic_test()
			# A manual bucket pick overrides any earlier calibrated personal range
			if bool(AppState.get_personal_vocal_range().get("calibrated", false)):
				AppState.clear_personal_vocal_range()
			AppState.set_vocal_range_id(rid)
			AudioEngine.play_note(int(rinfo["home_midi"]), 0.6, "voice")
			refresh()
			if _mic_mode == "siren_warmup":
				_configure_next_siren_glide()
		)
		_range_btns[rid] = rb
		_rng_grid.add_child(rb)

	_detect_range_btn = Button.new()
	_detect_range_btn.text = "Auto-Detect My Range"
	_detect_range_btn.custom_minimum_size = Vector2(0, 44)
	_detect_range_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_soft_button(_detect_range_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	_detect_range_btn.pressed.connect(_toggle_detect_range)
	_rng_grid.add_child(_detect_range_btn)

	_test_grid = GridContainer.new()
	_test_grid.columns = 3
	_test_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_test_grid.add_theme_constant_override("h_separation", 8)
	_test_grid.add_theme_constant_override("v_separation", 8)
	mv.add_child(_test_grid)

	_siren_warmup_btn = Button.new()
	_siren_warmup_btn.text = "60s Siren Warm-Up"
	_siren_warmup_btn.custom_minimum_size = Vector2(0, 46)
	_siren_warmup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_siren_warmup_btn, UITheme.ROSE, UITheme.ROSE_SHADOW, Color.WHITE, 14)
	_siren_warmup_btn.pressed.connect(_toggle_siren_warmup)
	_test_grid.add_child(_siren_warmup_btn)

	_mic_test_btn = Button.new()
	_mic_test_btn.text = "Test My Microphone"
	_mic_test_btn.custom_minimum_size = Vector2(0, 46)
	_mic_test_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	_mic_test_btn.pressed.connect(_toggle_mic_test)
	_test_grid.add_child(_mic_test_btn)

	_ref_btn = Button.new()
	_ref_btn.text = "Play Reference Note"
	_ref_btn.custom_minimum_size = Vector2(0, 46)
	_ref_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_soft_button(_ref_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
	_ref_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		AudioEngine.play_note(int(vr["home_midi"]), 1.1, "voice")
	)
	_test_grid.add_child(_ref_btn)

	_anchor_btn = Button.new()
	_anchor_btn.text = "Key Anchor (Do–Mi–Sol–Do)"
	_anchor_btn.custom_minimum_size = Vector2(0, 46)
	_anchor_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_soft_button(_anchor_btn, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 14)
	_anchor_btn.pressed.connect(_play_key_anchor)
	_test_grid.add_child(_anchor_btn)

	_mic_status_lbl = UITheme.make_label("", 15, UITheme.TEXT_MUTED)
	_mic_status_lbl.visible = false
	mv.add_child(_mic_status_lbl)

	_tuner_lane = VocalPitchLaneWidget.new()
	_tuner_lane.visible = false
	_tuner_lane.custom_minimum_size = Vector2(0, 215)
	_tuner_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tuner_lane.all_targets_completed.connect(_on_siren_glide_completed)
	mv.add_child(_tuner_lane)

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	refresh()


func _effective_width() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if size.x > 1.0:
		return minf(size.x, vp_w)
	return vp_w


func _apply_card_margins(card: PanelContainer, bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> void:
	if card == null:
		return
	var sb := UITheme.make_card_style(bg, border, radius, true)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	card.add_theme_stylebox_override("panel", sb)


func _update_responsive_layout() -> void:
	var w := _effective_width()
	var narrow_mob := w < NARROW_MOBILE_BREAKPOINT
	var pad_x := 12 if narrow_mob else 18
	var pad_y := 12 if narrow_mob else 16

	add_theme_constant_override("separation", 12 if narrow_mob else 14)
	_apply_card_margins(_hero_card, UITheme.SKY_TINT, UITheme.BORDER_HAIRLINE, 18 if narrow_mob else 20, pad_x, pad_y)
	_apply_card_margins(_mic_card, UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 16 if narrow_mob else 18, pad_x, pad_y)
	for mc in _mode_cards:
		_apply_card_margins(mc, UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 16 if narrow_mob else 18, pad_x, pad_y)

	if _hero_box != null:
		_hero_box.vertical = narrow_mob
		_hero_box.add_theme_constant_override("separation", 10 if narrow_mob else 14)
	if _title_row != null:
		_title_row.vertical = narrow_mob
		_title_row.add_theme_constant_override("separation", 6 if narrow_mob else 10)
	if _hero_title != null:
		_hero_title.add_theme_font_size_override("font_size", 22 if narrow_mob else 24)
	if _daily_xp_lbl != null:
		_daily_xp_lbl.add_theme_font_size_override("font_size", 14 if narrow_mob else 13)
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override("font_size", 15)
	if _mic_heading != null:
		_mic_heading.add_theme_font_size_override("font_size", 21 if narrow_mob else 19)
	if _mic_status_lbl != null:
		_mic_status_lbl.add_theme_font_size_override("font_size", 15 if narrow_mob else 14)
	if _mascot != null:
		var m_sz := 58.0 if narrow_mob else 72.0
		_mascot.custom_minimum_size = Vector2(m_sz, m_sz)
	if _modes_grid != null:
		_modes_grid.columns = 3 if w >= 780.0 else 1
		_modes_grid.add_theme_constant_override("v_separation", 12 if narrow_mob else 14)
	for lbl in _mode_title_lbls:
		if lbl != null:
			lbl.add_theme_font_size_override("font_size", 21 if narrow_mob else 18)
	for dlbl in _mode_desc_lbls:
		if dlbl != null:
			dlbl.add_theme_font_size_override("font_size", 15 if narrow_mob else 14)
	for tlbl in _mode_tag_lbls:
		if tlbl != null:
			tlbl.add_theme_font_size_override("font_size", 12 if narrow_mob else 11)
	for entry in _mode_cta_entries:
		var b: Button = entry["btn"] as Button
		if b != null:
			b.custom_minimum_size = Vector2(0, 54 if narrow_mob else 48)
			UITheme.style_button(b, entry["color"] as Color, entry["shadow"] as Color, Color.WHITE, 17 if narrow_mob else 14)
	if _rng_grid != null:
		_rng_grid.columns = 1 if narrow_mob else (2 if w < 960.0 else 4)
		_rng_grid.add_theme_constant_override("v_separation", 8)
		_rng_grid.add_theme_constant_override("h_separation", 8)
	if _range_lbl != null:
		_range_lbl.add_theme_font_size_override("font_size", 16 if narrow_mob else 15)
	if _test_grid != null:
		_test_grid.columns = 1 if w < 720.0 else (2 if w < 960.0 else 4)
		_test_grid.add_theme_constant_override("v_separation", 8)
		_test_grid.add_theme_constant_override("h_separation", 8)
	if _tuner_lane != null:
		_tuner_lane.custom_minimum_size = Vector2(0, 215 if narrow_mob else 195)
	if not _range_btns.is_empty():
		refresh()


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
	var narrow_mob := _effective_width() < NARROW_MOBILE_BREAKPOINT
	var btn_h: float = 48.0 if narrow_mob else 44.0
	var btn_fs: int = 15 if narrow_mob else 14
	for rid in _range_btns.keys():
		var btn: Button = _range_btns[rid]
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		btn.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["label"])]
		btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_segmented_button(btn, rid == active_range, UITheme.PURPLE, btn_fs)
		if narrow_mob:
			btn.add_theme_font_override("font", UITheme.get_display_font())

	if _detect_range_btn != null and _mic_mode != "detect_range":
		_detect_range_btn.custom_minimum_size = Vector2(0, btn_h)
		_detect_range_btn.text = "Auto-Detect My Range"
		UITheme.style_soft_button(_detect_range_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, btn_fs)
	if _siren_warmup_btn != null and _mic_mode != "siren_warmup":
		_siren_warmup_btn.custom_minimum_size = Vector2(0, btn_h)
		_siren_warmup_btn.text = "60s Siren Warm-Up"
		UITheme.style_button(_siren_warmup_btn, UITheme.ROSE, UITheme.ROSE_SHADOW, Color.WHITE, btn_fs)
	if _mic_test_btn != null and _mic_mode != "tuner":
		_mic_test_btn.custom_minimum_size = Vector2(0, btn_h)
		_mic_test_btn.text = "Test My Microphone"
		UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, btn_fs)
	if _ref_btn != null:
		_ref_btn.custom_minimum_size = Vector2(0, btn_h)
		_ref_btn.text = "Play Reference Note"
		UITheme.style_soft_button(_ref_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, btn_fs)
	if _anchor_btn != null:
		_anchor_btn.custom_minimum_size = Vector2(0, btn_h)
		_anchor_btn.text = "Key Anchor (Do–Mi–Sol–Do)"
		UITheme.style_soft_button(_anchor_btn, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, btn_fs)
	_refresh_range_label()

	if _mic_mode != "siren_warmup" and _mic_mode != "detect_range" and _mic_mode != "tuner":
		var vr := MusicTheory.get_vocal_range(active_range)
		_tuner_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.5, true)


func _refresh_range_label() -> void:
	if _range_lbl == null:
		return
	var pr: Dictionary = AppState.get_personal_vocal_range()
	if bool(pr.get("calibrated", false)):
		var lo: int = int(pr.get("low", 60))
		var hi: int = int(pr.get("high", 72))
		_range_lbl.text = "My Range: %s – %s (%d semitones)" % [MusicTheory.midi_to_full_name(lo), MusicTheory.midi_to_full_name(hi), hi - lo]
		_range_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	else:
		_range_lbl.text = "My Range: not calibrated yet — tap Auto-Detect My Range!"
		_range_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)


func get_key_anchor_root() -> int:
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	return int(vr["home_midi"])


func _play_key_anchor() -> void:
	var root: int = get_key_anchor_root()
	VocalCoachAnalyzer.play_tonal_anchor(root)
	if _mic_mode.is_empty():
		_mic_status_lbl.text = "Key Anchor: %s home key (Do–Mi–Sol–Do) — now hum your home Do!" % MusicTheory.midi_to_full_name(root)
		_mic_status_lbl.add_theme_color_override("font_color", UITheme.YELLOW_SHADOW)
		_mic_status_lbl.visible = true


func _reset_mic_buttons() -> void:
	var narrow_mob := _effective_width() < NARROW_MOBILE_BREAKPOINT
	var btn_h: float = 48.0 if narrow_mob else 44.0
	var btn_fs: int = 15 if narrow_mob else 14
	if _mic_test_btn != null:
		_mic_test_btn.custom_minimum_size = Vector2(0, btn_h)
		_mic_test_btn.text = "Test My Microphone"
		UITheme.style_button(_mic_test_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, btn_fs)
	if _detect_range_btn != null:
		_detect_range_btn.custom_minimum_size = Vector2(0, btn_h)
		_detect_range_btn.text = "Auto-Detect My Range"
		UITheme.style_soft_button(_detect_range_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, btn_fs)
	if _siren_warmup_btn != null:
		_siren_warmup_btn.custom_minimum_size = Vector2(0, btn_h)
		_siren_warmup_btn.text = "60s Siren Warm-Up"
		UITheme.style_button(_siren_warmup_btn, UITheme.ROSE, UITheme.ROSE_SHADOW, Color.WHITE, btn_fs)


func stop_mic_test() -> void:
	var was_active := _testing_mic or not _mic_mode.is_empty()
	_testing_mic = false
	_mic_mode = ""
	_detect_samples.clear()
	_calib_step = 0
	_calib_low_samples.clear()
	_calib_high_samples.clear()
	_calib_voiced_sec = 0.0
	_calib_step_elapsed = 0.0
	_calib_silence_sec = 0.0
	_calib_low_midi = -1.0
	if _tuner_lane != null:
		_tuner_lane.clear_coach_hint()
	_siren_remaining = 0.0
	_siren_next_delay = 0.0
	if was_active:
		MicPitchEngine.stop_listening()
	if _tuner_lane != null:
		_tuner_lane.visible = false
	_reset_mic_buttons()


func _toggle_mic_test() -> void:
	if _mic_mode == "tuner":
		_coach.flush()
		var final_sum: Dictionary = _coach.summarize()
		stop_mic_test()
		if bool(final_sum.get("valid", false)):
			_show_coach_tip(final_sum, "Vocal Coach")
		else:
			_mic_status_lbl.visible = false
		return
	stop_mic_test()
	_mic_mode = "tuner"
	_testing_mic = true
	_coach.reset()
	_coach_tick = 0.0
	_last_pitch_usec = 0
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	_tuner_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.5, true)
	_tuner_lane.visible = true
	var btn_fs: int = 15 if _effective_width() < NARROW_MOBILE_BREAKPOINT else 14
	_mic_test_btn.text = "Stop Mic Test"
	UITheme.style_button(_mic_test_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, btn_fs)
	_mic_status_lbl.text = "Live Mic Active — sing or hum any note to see your glowing pitch curve!"
	_mic_status_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_mic_status_lbl.visible = true
	MicPitchEngine.start_listening()


# 2-step Personal Range Calibration:
#   Step 1: hum a comfortable LOW note (1.5s) -> Step 2: hum a comfortable HIGH note (1.5s).
#   Tapping again (or stopping early) finishes with a smart 10-semitone estimate around what we heard.
func _toggle_detect_range() -> void:
	if _mic_mode == "detect_range":
		if _calib_step == 2 or _calib_low_samples.size() >= DETECT_SAMPLE_COUNT:
			_finish_range_calibration()
		else:
			stop_mic_test()
			_mic_status_lbl.visible = false
		return
	stop_mic_test()
	_mic_mode = "detect_range"
	_testing_mic = true
	_detect_samples.clear()
	_tuner_lane.configure_targets([46, 72], 0.5, true)
	_tuner_lane.visible = true
	_last_pitch_usec = 0
	_set_calibration_step(1)
	MicPitchEngine.start_listening()


func get_calibration_step() -> int:
	return _calib_step


func _set_calibration_step(step: int) -> void:
	_calib_step = step
	_calib_voiced_sec = 0.0
	_calib_step_elapsed = 0.0
	_calib_silence_sec = 0.0
	var btn_fs: int = 15 if _effective_width() < NARROW_MOBILE_BREAKPOINT else 14
	if step == 1:
		_detect_range_btn.text = "Step 1/2: LOW (Cancel)"
		UITheme.style_button(_detect_range_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, btn_fs)
		_mic_status_lbl.text = "Step 1/2: Hum a comfortable LOW note ('Mmmm') for 1.5s..."
		_mic_status_lbl.add_theme_color_override("font_color", UITheme.BLUE_SHADOW)
	else:
		_detect_range_btn.text = "Step 2/2: HIGH (Finish)"
		UITheme.style_button(_detect_range_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, btn_fs)
		_mic_status_lbl.text = "Step 2/2: Now hum a comfortable HIGH note (1.5s)..."
		_mic_status_lbl.add_theme_color_override("font_color", UITheme.PURPLE_SHADOW)
	_mic_status_lbl.visible = true


static func _median(values: Array[float]) -> float:
	if values.is_empty():
		return -1.0
	var sorted_v: Array[float] = values.duplicate()
	sorted_v.sort()
	return sorted_v[int(sorted_v.size() / 2)]


# Pure range math (exposed for tests): returns {low, high, estimated}.
# - Both hums heard: [low, high] (expanded to a 10-semitone span around the center if they're < 5 apart)
# - Only one hum heard: a comfortable 10-semitone span starting just below it
static func compute_calibrated_range(low_midi_f: float, high_midi_f: float) -> Dictionary:
	var have_low: bool = low_midi_f > 0.0
	var have_high: bool = high_midi_f > 0.0
	if not have_low and not have_high:
		return {"low": -1, "high": -1, "estimated": true}
	var lo: int
	var hi: int
	var estimated: bool = false
	if have_low and have_high:
		lo = int(round(minf(low_midi_f, high_midi_f)))
		hi = int(round(maxf(low_midi_f, high_midi_f)))
		if hi - lo < 5:
			var center: float = 0.5 * float(lo + hi)
			lo = int(round(center - float(CALIB_EST_SPAN) * 0.5))
			hi = lo + CALIB_EST_SPAN
			estimated = true
		elif hi - lo > 24:
			var c2: float = 0.5 * float(lo + hi)
			lo = int(round(c2 - 12.0))
			hi = lo + 24
	else:
		var m: int = int(round(low_midi_f if have_low else high_midi_f))
		# A single comfortable hum sits near the lower-middle of most voices
		lo = m - 3 if have_low else m - 7
		hi = lo + CALIB_EST_SPAN
		estimated = true
	lo = clampi(lo, 36, 84)
	hi = clampi(hi, lo + 5, 96)
	return {"low": lo, "high": hi, "estimated": estimated}


func _finish_range_calibration() -> void:
	var low_f: float = _median(_calib_low_samples)
	var high_f: float = _median(_calib_high_samples)
	var res: Dictionary = compute_calibrated_range(low_f, high_f)
	stop_mic_test()
	if int(res["low"]) < 0:
		_mic_status_lbl.text = "Didn't catch a hum — tap Auto-Detect My Range and hum 'Mmmm' a bit louder!"
		_mic_status_lbl.add_theme_color_override("font_color", UITheme.ORANGE_SHADOW)
		_mic_status_lbl.visible = true
		return
	var lo: int = int(res["low"])
	var hi: int = int(res["high"])
	AppState.set_personal_vocal_range(lo, hi)
	AudioEngine.play_sfx_correct()
	var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	AudioEngine.play_note(int(vr["home_midi"]), 0.65, "voice")
	refresh()
	_mic_status_lbl.text = "My Range: %s – %s saved%s! Songs & Karaoke now auto-fit your voice (%s)." % [
		MusicTheory.midi_to_full_name(lo),
		MusicTheory.midi_to_full_name(hi),
		" (estimated 10-note span)" if bool(res["estimated"]) else "",
		str(vr["name"]),
	]
	_mic_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	_mic_status_lbl.visible = true


func _show_coach_tip(summary: Dictionary, prefix: String) -> void:
	var issue: String = str(summary.get("issue", "steady"))
	var col: Color = UITheme.GREEN_SHADOW if issue == "steady" else (UITheme.BLUE_SHADOW if issue == "flat_drift" or issue == "onset_scoop" else UITheme.ORANGE_SHADOW)
	_mic_status_lbl.text = "%s · %s: %s" % [prefix, str(summary.get("badge", "")), str(summary.get("tip", ""))]
	_mic_status_lbl.add_theme_color_override("font_color", col)
	_mic_status_lbl.visible = true


func _toggle_siren_warmup() -> void:
	if _mic_mode == "siren_warmup":
		stop_mic_test()
		_mic_status_lbl.visible = false
		return
	stop_mic_test()
	_mic_mode = "siren_warmup"
	_testing_mic = true
	_siren_remaining = SIREN_WARMUP_SECONDS
	_siren_cycles_done = 0
	_siren_next_delay = 0.0
	_tuner_lane.visible = true
	var btn_fs: int = 15 if _effective_width() < NARROW_MOBILE_BREAKPOINT else 14
	_siren_warmup_btn.text = "Stop Siren (60s)"
	UITheme.style_button(_siren_warmup_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, btn_fs)
	_configure_next_siren_glide()
	MicPitchEngine.start_listening()


func _configure_next_siren_glide() -> void:
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var home: int = int(vr["home_midi"])
	var intervals: Array[int] = [4, 7, 12]
	var span: int = intervals[_siren_cycles_done % intervals.size()]
	var span_label: String = "Gentle 3rd" if span == 4 else ("Smooth 5th" if span == 7 else "Full Octave")
	_tuner_lane.configure_glide(home, home + span, home)
	AudioEngine.play_melody([home, home + span, home], 0.24, "voice", 0.22)
	_mic_status_lbl.text = "Siren Warm-Up (%ds left · %d glides) — %s: %s → %s → %s" % [
		int(ceil(_siren_remaining)),
		_siren_cycles_done,
		span_label,
		MusicTheory.midi_to_full_name(home),
		MusicTheory.midi_to_full_name(home + span),
		MusicTheory.midi_to_full_name(home),
	]
	_mic_status_lbl.add_theme_color_override("font_color", UITheme.ROSE_SHADOW)
	_mic_status_lbl.visible = true


func _on_siren_glide_completed() -> void:
	if _mic_mode != "siren_warmup":
		return
	_siren_cycles_done += 1
	_siren_next_delay = 0.85
	_mic_status_lbl.text = "Nice smooth glide #%d! Next siren starting..." % _siren_cycles_done
	_mic_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	_mic_status_lbl.visible = true


func _process(delta: float) -> void:
	if _mic_mode == "detect_range":
		_process_calibration_timers(delta)
		return
	if _mic_mode != "siren_warmup":
		return
	_siren_remaining = maxf(0.0, _siren_remaining - delta)
	var secs_left: int = int(ceil(_siren_remaining))
	if _siren_warmup_btn != null:
		_siren_warmup_btn.text = "Stop Siren (%ds)" % secs_left

	if _siren_next_delay > 0.0:
		_siren_next_delay = maxf(0.0, _siren_next_delay - delta)
		if _siren_next_delay <= 0.0 and _siren_remaining > 0.5:
			_configure_next_siren_glide()

	if _siren_remaining <= 0.0:
		var done_count: int = _siren_cycles_done
		stop_mic_test()
		AudioEngine.play_sfx_fanfare()
		_mic_status_lbl.text = "60s Vocal Siren Warm-Up complete! (%d smooth glides) Your voice is warmed up!" % done_count
		_mic_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
		_mic_status_lbl.visible = true


func _process_calibration_timers(delta: float) -> void:
	_calib_step_elapsed += delta
	_calib_silence_sec += delta
	if _calib_step == 1:
		# Hummed briefly then stopped early -> smart estimate from what we heard
		if _calib_low_samples.size() >= DETECT_SAMPLE_COUNT and _calib_silence_sec >= CALIB_EARLY_STOP_SILENCE_SEC:
			_finish_range_calibration()
	elif _calib_step == 2:
		var quiet_done: bool = _calib_step_elapsed > CALIB_STEP_GAP_SEC + 1.0 and _calib_silence_sec >= CALIB_EARLY_STOP_SILENCE_SEC + 1.0
		if _calib_step_elapsed >= CALIB_STEP2_TIMEOUT_SEC or quiet_done:
			_finish_range_calibration()


func _on_calibration_sample(midi_f: float, dt: float) -> void:
	if midi_f < 36.0 or midi_f > 84.0:
		return
	if _calib_step == 1:
		_calib_low_samples.append(midi_f)
	elif _calib_step == 2:
		# Give the singer a moment to move up, and ignore lingering low-hum frames
		if _calib_step_elapsed < CALIB_STEP_GAP_SEC or midi_f < _calib_low_midi + 1.5:
			return
		_calib_high_samples.append(midi_f)
	else:
		return
	_calib_silence_sec = 0.0
	_calib_voiced_sec += dt
	var pct: int = clampi(int(round(_calib_voiced_sec / CALIB_HOLD_SEC * 100.0)), 0, 100)
	var step_word: String = "LOW" if _calib_step == 1 else "HIGH"
	_mic_status_lbl.text = "Step %d/2: Hearing your %s %s hum... (%d%%)" % [_calib_step, step_word, MusicTheory.midi_to_full_name(int(round(midi_f))), pct]
	if _calib_voiced_sec >= CALIB_HOLD_SEC:
		if _calib_step == 1:
			_calib_low_midi = _median(_calib_low_samples)
			AudioEngine.play_sfx_tap()
			_set_calibration_step(2)
		else:
			_finish_range_calibration()


func _complete_range_detection(median_midi: float) -> void:
	var detected_id: String = MusicTheory.detect_vocal_range_for_midi(median_midi)
	AppState.set_vocal_range_id(detected_id)
	var vr: Dictionary = MusicTheory.get_vocal_range(detected_id)
	stop_mic_test()
	AudioEngine.play_sfx_correct()
	AudioEngine.play_note(int(vr["home_midi"]), 0.65, "voice")
	refresh()
	_mic_status_lbl.text = "Auto-detected %s (%s) from your %s hum!" % [
		str(vr["name"]),
		str(vr["label"]),
		MusicTheory.midi_to_full_name(int(round(median_midi))),
	]
	_mic_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	_mic_status_lbl.visible = true


func _pitch_frame_dt() -> float:
	var now_us: int = Time.get_ticks_usec()
	var dt: float = 0.05
	if _last_pitch_usec > 0:
		dt = clampf(float(now_us - _last_pitch_usec) / 1000000.0, 0.01, 0.12)
	_last_pitch_usec = now_us
	return dt


func _on_pitch_updated(info: Dictionary) -> void:
	if not _testing_mic or not _tuner_lane.visible:
		return
	_tuner_lane.feed_pitch(info, 0.05)
	var dt: float = _pitch_frame_dt()
	var detected: bool = bool(info.get("detected", false))
	var midi_f: float = float(info.get("midi_float", -1.0))

	if _mic_mode == "detect_range":
		if detected:
			_on_calibration_sample(midi_f, dt)
		return

	if _mic_mode == "tuner":
		_coach.feed_free_sample(midi_f if detected else -1.0, float(info.get("rms", -1.0)), dt)
		_coach_tick += dt
		if _coach_tick >= 0.5:
			_coach_tick = 0.0
			var hint: Dictionary = _coach.get_live_hint()
			var badge: String = str(hint.get("badge", ""))
			if badge.is_empty():
				_tuner_lane.clear_coach_hint()
			else:
				_tuner_lane.set_coach_hint(badge, hint.get("color", Color.WHITE) as Color)
			var summary: Dictionary = _coach.summarize()
			if bool(summary.get("valid", false)):
				_show_coach_tip(summary, "Live Coach")
