class_name LessonSessionScreen
extends Control

# Full interactive Duolingo-style Lesson & Daily Pitch Training player!
# Supports all 12 exercise types (including Play-From-Staff black-ink phrases),
# pre-exercise Teach-First cards, 3-Stage Reading Scaffolding (Guided -> Bridge -> Sight-Read),
# end-of-lesson Quick Review for missed items, and native USB/Bluetooth MIDI input!

signal session_closed(completed: bool)
signal celebration_requested

const MAX_HEARTS := 5

var _session_id: String = ""
var _session_title: String = ""
var _is_daily_pitch: bool = false
var _base_xp: int = 35
var _base_gems: int = 15
var _instrument_id: String = MusicTheory.INSTRUMENT_PIANO

var _exercises: Array[Dictionary] = []
var _ex_index: int = 0
var _hearts: int = MAX_HEARTS
var _correct_count: int = 0
var _attempts_count: int = 0
var _combo: int = 0
var _answered_current: bool = false
var _using_piano_fallback: bool = false
var _fallback_melody_step: int = 0

# Pre-Exercise Teach-First & Mistake Quick Review state
var _teach_card_shown_for_idx: Dictionary = {}
var _showing_teach_card: bool = false
var _missed_exercises: Array[Dictionary] = []
var _missed_ex_indices: Dictionary = {}
var _in_mistake_review: bool = false
var _review_pill: PanelContainer

# Play-From-Staff ("staff_play_phrase") interactive state
var _phrase_active: bool = false
var _phrase_instrument: String = MusicTheory.INSTRUMENT_PIANO
var _phrase_notes: Array[int] = []
var _phrase_durations: Array[float] = []
var _phrase_step: int = 0
var _phrase_mic_hold: float = 0.0
var _phrase_exact_octave: bool = false
var _phrase_staff: StaffWidget
var _phrase_progress_lbl: Label
var _phrase_status_lbl: Label
var _phrase_bowed: BowedStringWidget
var _phrase_wind: WindFingeringWidget
var _phrase_trumpet: TrumpetValveWidget

# Bowed Play-Along (Violin/Cello) teacher state
var _bowed_active: bool = false
var _bowed_instrument: String = MusicTheory.INSTRUMENT_VIOLIN
var _bowed_notes: Array[int] = []
var _bowed_step: int = 0
var _bowed_hold: float = 0.0
var _bowed_metronome_on: bool = false
var _bowed_bpm: float = 72.0
var _bowed_metro_running: bool = false
var _bowed_metro_beat: float = -4.0 # 4-beat count-in
var _bowed_last_tick: int = -99
var _bowed_note_stats: Array[Dictionary] = [] # {hits, samples, sum_cents}
var _bowed_staff: StaffWidget
var _bowed_board: BowedStringWidget
var _bowed_meter: PitchMeterWidget
var _bowed_pills: Array[PanelContainer] = []
var _bowed_metro_lbl: Label
var _bowed_metro_start_btn: Button

# Chord Progression / Scale state
var _combo_chords: Array = []
var _combo_step: int = 0
var _combo_pills: Array[PanelContainer] = []
var _combo_metro_on: bool = false
var _combo_metro_accum: float = 0.0
var _combo_metro_bpm: float = 72.0
var _combo_metro_beat_idx: int = 0

var _scale_notes: Array[int] = []
var _scale_step: int = 0
var _scale_pills: Array[PanelContainer] = []

# Wind (Flute / Dizi) & Brass (Trumpet) Play-Along state
var _wb_active: bool = false
var _wb_instrument: String = MusicTheory.INSTRUMENT_FLUTE
var _wb_notes: Array[int] = []
var _wb_step: int = 0
var _wb_hold: float = 0.0
var _wb_staff: StaffWidget
var _wb_meter: PitchMeterWidget
var _wb_wind: WindFingeringWidget
var _wb_trumpet: TrumpetValveWidget
var _wb_pills: Array[PanelContainer] = []

var _body_margin: MarginContainer
var _body_vbox: VBoxContainer
var _stage_card: PanelContainer
var _top_panel: PanelContainer
var _progress_bar: ProgressBar
var _hearts_pill: PanelContainer
var _hearts_lbl: Label
var _combo_pill: PanelContainer
var _combo_lbl: Label
var _mascot: MascotWidget
var _prompt_lbl: Label
var _hint_lbl: Label
var _listen_btn: Button
var _hint_btn: Button
var _sight_read_btn: Button
var _sight_read_mic_target: int = -1
var _sight_read_mic_hold: float = 0.0
var _sight_read_mode_kind: String = "" # "", "piano_find", "scale_play"
var _stage_box: VBoxContainer
var _feedback_panel: PanelContainer
var _feedback_box: BoxContainer
var _feedback_title: Label
var _feedback_detail: Label
var _continue_btn: Button
var _summary_overlay: PanelContainer
var _summary_card: PanelContainer
var _responsive_splits: Array[BoxContainer] = []
var _responsive_grids: Array[GridContainer] = []

var _active_piano: PianoWidget
var _active_guitar: GuitarFretboardWidget
var _active_ukulele: UkuleleFretboardWidget
var _active_vocal_lane: VocalPitchLaneWidget
var _active_pitch_meter: PitchMeterWidget
var _active_tone_pill: ToneCoachPill


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	resized.connect(_update_responsive_body)
	_update_responsive_body()
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	if MidiInputEngine != null and not MidiInputEngine.note_on.is_connected(_on_midi_note_on):
		MidiInputEngine.note_on.connect(_on_midi_note_on)


func _effective_width() -> float:
	var w := size.x
	if w <= 10.0:
		var vp := get_viewport()
		if vp != null:
			w = vp.get_visible_rect().size.x
	return w


func _is_mobile_view() -> bool:
	return _effective_width() < UITheme.BREAKPOINT_MOBILE


func _update_responsive_body() -> void:
	if _body_margin == null:
		return
	var vp_w := _effective_width()
	var is_mob := vp_w < UITheme.BREAKPOINT_MOBILE
	var is_narrow := vp_w < 720.0
	var target_w := minf(maxf(300.0, vp_w - 12.0), 1020.0)
	_body_margin.custom_minimum_size = Vector2(target_w, 0)
	_body_margin.add_theme_constant_override("margin_left", 6 if is_mob else 24)
	_body_margin.add_theme_constant_override("margin_right", 6 if is_mob else 24)
	_body_margin.add_theme_constant_override("margin_top", 10 if is_mob else 18)
	_body_margin.add_theme_constant_override("margin_bottom", 14 if is_mob else 22)

	if _body_vbox != null:
		_body_vbox.add_theme_constant_override("separation", 10 if is_mob else 16)

	if _top_panel != null:
		var tsb := UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 0, 0, 2)
		tsb.content_margin_left = 10 if is_mob else 20
		tsb.content_margin_right = 10 if is_mob else 20
		tsb.content_margin_top = 8
		tsb.content_margin_bottom = 8
		_top_panel.add_theme_stylebox_override("panel", tsb)

	if _stage_card != null:
		var sc := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true)
		sc.content_margin_left = 6 if is_mob else 22
		sc.content_margin_right = 6 if is_mob else 22
		sc.content_margin_top = 12 if is_mob else 20
		sc.content_margin_bottom = 14 if is_mob else 22
		_stage_card.add_theme_stylebox_override("panel", sc)

	if _mascot != null:
		_mascot.custom_minimum_size = Vector2(54, 54) if is_mob else Vector2(76, 76)
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_font_size_override("font_size", 16 if is_mob else 20)

	if _feedback_box != null:
		var stack_fb := vp_w < 560.0
		_feedback_box.vertical = stack_fb
		if _continue_btn != null:
			_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if stack_fb else Control.SIZE_SHRINK_END
			_continue_btn.custom_minimum_size = Vector2(0, 48) if stack_fb else Vector2(170, 50)

	for sp in _responsive_splits:
		if is_instance_valid(sp):
			sp.vertical = is_narrow

	for g in _responsive_grids:
		if is_instance_valid(g):
			g.columns = 1 if vp_w < 520.0 else 2

	if _summary_card != null and is_instance_valid(_summary_card):
		_summary_card.custom_minimum_size = Vector2(minf(maxf(280.0, vp_w - 32.0), 540.0), 0)


func start_session(
	session_id: String,
	title: String,
	exercises: Array[Dictionary],
	is_daily_pitch: bool,
	xp_reward: int,
	gems_reward: int,
	instrument_id: String
) -> void:
	_session_id = session_id
	_session_title = title
	_exercises = exercises
	_is_daily_pitch = is_daily_pitch
	_base_xp = xp_reward
	_base_gems = gems_reward
	_instrument_id = instrument_id

	_ex_index = 0
	_hearts = MAX_HEARTS
	_correct_count = 0
	_attempts_count = 0
	_combo = 0
	_teach_card_shown_for_idx.clear()
	_showing_teach_card = false
	_missed_exercises.clear()
	_missed_ex_indices.clear()
	_in_mistake_review = false
	if _review_pill != null:
		_review_pill.visible = false
	_summary_overlay.visible = false
	_show_exercise()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_v := VBoxContainer.new()
	root_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 0)
	add_child(root_v)

	# Top Bar
	_top_panel = PanelContainer.new()
	_top_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 0, 0, 2))
	root_v.add_child(_top_panel)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	_top_panel.add_child(top_hb)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(40, 40)
	UITheme.style_soft_button(close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 15, 12)
	close_btn.pressed.connect(_exit_session)
	top_hb.add_child(close_btn)

	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_bar.custom_minimum_size = Vector2(80, 16)
	_progress_bar.show_percentage = false
	UITheme.style_progress_bar(_progress_bar, UITheme.GREEN)
	top_hb.add_child(_progress_bar)

	_combo_pill = UITheme.make_pill("x0", UITheme.ORANGE, Color.WHITE, 12)
	_combo_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_combo_lbl = _combo_pill.get_child(0) as Label
	_combo_pill.visible = false
	top_hb.add_child(_combo_pill)

	_review_pill = UITheme.make_pill("Quick Review", UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12)
	_review_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_review_pill.visible = false
	top_hb.add_child(_review_pill)

	_hearts_pill = UITheme.make_pill("♥ 5", Color("#FCECEC"), UITheme.RED, 14)
	_hearts_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hearts_lbl = _hearts_pill.get_child(0) as Label
	top_hb.add_child(_hearts_pill)

	# Scrollable centered body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_body_margin = MarginContainer.new()
	_body_margin.add_theme_constant_override("margin_left", 24)
	_body_margin.add_theme_constant_override("margin_right", 24)
	_body_margin.add_theme_constant_override("margin_top", 18)
	_body_margin.add_theme_constant_override("margin_bottom", 22)
	_body_margin.custom_minimum_size = Vector2(1020, 0)
	center.add_child(_body_margin)

	_body_vbox = VBoxContainer.new()
	_body_vbox.add_theme_constant_override("separation", 16)
	_body_margin.add_child(_body_vbox)

	# Mascot + Speech Prompt Card
	var prompt_card := PanelContainer.new()
	prompt_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	_body_vbox.add_child(prompt_card)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 12)
	prompt_card.add_child(phb)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(76, 76)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	phb.add_child(_mascot)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_theme_constant_override("separation", 8)
	phb.add_child(pv)

	_prompt_lbl = UITheme.make_heading("", 20, UITheme.TEXT_DARK)
	pv.add_child(_prompt_lbl)

	var audio_row := HFlowContainer.new()
	audio_row.add_theme_constant_override("h_separation", 8)
	audio_row.add_theme_constant_override("v_separation", 8)
	pv.add_child(audio_row)

	_listen_btn = Button.new()
	_listen_btn.text = "Listen Again"
	_listen_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14, 14)
	_listen_btn.pressed.connect(_play_current_prompt_audio)
	audio_row.add_child(_listen_btn)

	_hint_btn = Button.new()
	_hint_btn.text = "Teacher Tip"
	_hint_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_hint_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 14, 14)
	_hint_btn.pressed.connect(func(): _hint_lbl.visible = not _hint_lbl.visible)
	audio_row.add_child(_hint_btn)

	_sight_read_btn = Button.new()
	_sight_read_btn.text = "Hide Keys & Cues"
	_sight_read_btn.custom_minimum_size = Vector2(0, 40)
	_sight_read_btn.pressed.connect(_toggle_sight_reading_cues)
	audio_row.add_child(_sight_read_btn)
	_refresh_sight_read_btn()

	_hint_lbl = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	_hint_lbl.visible = false
	pv.add_child(_hint_lbl)

	# Dynamic Exercise Stage Container inside a calm cream Stage Card
	_stage_card = PanelContainer.new()
	_stage_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	_body_vbox.add_child(_stage_card)

	_stage_box = VBoxContainer.new()
	_stage_box.add_theme_constant_override("separation", 14)
	_stage_card.add_child(_stage_box)

	# Bottom Feedback Banner
	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	root_v.add_child(_feedback_panel)

	_feedback_box = BoxContainer.new()
	_feedback_box.vertical = false
	_feedback_box.add_theme_constant_override("separation", 12)
	_feedback_panel.add_child(_feedback_box)

	var fv := VBoxContainer.new()
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_theme_constant_override("separation", 4)
	_feedback_box.add_child(fv)

	_feedback_title = UITheme.make_heading("Awesome!", 19, UITheme.GREEN_SHADOW)
	fv.add_child(_feedback_title)
	_feedback_detail = UITheme.make_label("", 14, UITheme.TEXT_DARK)
	fv.add_child(_feedback_detail)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE"
	_continue_btn.custom_minimum_size = Vector2(170, 50)
	UITheme.style_button(_continue_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	_continue_btn.pressed.connect(_on_continue)
	_feedback_box.add_child(_continue_btn)

	# Lesson Complete Summary Overlay
	_summary_overlay = PanelContainer.new()
	_summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.visible = false
	var sum_bg := StyleBoxFlat.new()
	sum_bg.bg_color = UITheme.BG_MAIN
	sum_bg.set_content_margin_all(0)
	_summary_overlay.add_theme_stylebox_override("panel", sum_bg)
	add_child(_summary_overlay)


func _exit_session() -> void:
	_showing_teach_card = false
	_phrase_active = false
	_bowed_active = false
	_bowed_metro_running = false
	_wb_active = false
	_combo_metro_on = false
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	session_closed.emit(false)


func is_showing_teach_card() -> bool:
	return _showing_teach_card


func dismiss_teach_card() -> void:
	if not _showing_teach_card:
		return
	_showing_teach_card = false
	AudioEngine.stop_all()
	_show_exercise()


func _update_top_bar() -> void:
	_progress_bar.max_value = maxf(1.0, float(_exercises.size()))
	_progress_bar.value = float(_ex_index)
	UITheme.style_progress_bar(_progress_bar, UITheme.ORANGE if _in_mistake_review else UITheme.GREEN)
	_hearts_lbl.text = "♥ %d" % _hearts
	_combo_pill.visible = _combo >= 2
	_combo_lbl.text = "x%d!" % _combo
	if _review_pill != null:
		_review_pill.visible = _in_mistake_review


func _load_current_exercise() -> void:
	_show_exercise()


func _show_exercise() -> void:
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	_active_piano = null
	_active_guitar = null
	_active_ukulele = null
	_active_vocal_lane = null
	_active_pitch_meter = null
	_active_tone_pill = null
	_sight_read_mic_target = -1
	_sight_read_mic_hold = 0.0
	_sight_read_mode_kind = ""
	_showing_teach_card = false
	_phrase_active = false
	_phrase_notes.clear()
	_phrase_durations.clear()
	_phrase_step = 0
	_phrase_mic_hold = 0.0
	_phrase_exact_octave = false
	_phrase_staff = null
	_phrase_progress_lbl = null
	_phrase_status_lbl = null
	_phrase_bowed = null
	_phrase_wind = null
	_phrase_trumpet = null
	_bowed_active = false
	_bowed_metro_running = false
	_wb_active = false
	_wb_staff = null
	_wb_meter = null
	_wb_wind = null
	_wb_trumpet = null
	_wb_pills.clear()
	_bowed_staff = null
	_bowed_board = null
	_bowed_meter = null
	_bowed_pills.clear()
	_combo_metro_on = false
	_combo_pills.clear()
	_scale_pills.clear()
	_responsive_splits.clear()
	_responsive_grids.clear()
	_answered_current = false
	_using_piano_fallback = false
	_fallback_melody_step = 0
	_feedback_panel.visible = false

	for c in _stage_box.get_children():
		c.queue_free()

	if _ex_index >= _exercises.size():
		if not _in_mistake_review and not _missed_exercises.is_empty():
			_in_mistake_review = true
			for raw_m in _missed_exercises:
				var missed_copy: Dictionary = raw_m
				_exercises.append(missed_copy)
			_missed_exercises.clear()
		else:
			_update_top_bar()
			_finish_session()
			return

	_update_top_bar()

	var ex: Dictionary = _exercises[_ex_index]

	# Pre-Exercise "Teach First" Card — introduce concept with sight & sound before quizzing!
	if ex.has("teach_card") and typeof(ex["teach_card"]) == TYPE_DICTIONARY and not (ex["teach_card"] as Dictionary).is_empty() and not _teach_card_shown_for_idx.has(_ex_index):
		_teach_card_shown_for_idx[_ex_index] = true
		_showing_teach_card = true
		_mount_teach_card(ex["teach_card"] as Dictionary, ex)
		return

	var ex_type: String = str(ex.get("type", "multiple_choice"))
	_refresh_sight_read_btn()
	_hint_btn.visible = true
	_sight_read_btn.visible = ex_type in [
		"piano_find", "piano_chord_build", "guitar_chord_build", "ukulele_chord_build",
		"chord_progression", "scale_play", "bowed_play_along", "wind_brass_play",
		"staff_play_phrase"
	]

	_prompt_lbl.text = str(ex.get("prompt", ""))
	_hint_lbl.text = "Teacher Tip: " + str(ex.get("hint", "Listen carefully and have fun!"))
	_hint_lbl.visible = false
	_mascot.set_character(AppState.get_companion_id())
	_mascot.set_mood("singing" if (ex_type.begins_with("mic_") or ex_type == "bowed_play_along" or ex_type == "wind_brass_play") else "thinking")

	var has_audio := ex.has("audio_note") or ex.has("audio_melody") or ex.has("audio_chord") or ex.has("audio_guitar_chord") or ex.has("audio_ukulele_chord") or ex_type in [
		"piano_find", "piano_chord_build", "guitar_chord_build", "ukulele_chord_build", "mic_pitch_match",
		"mic_melody_sing", "bowed_play_along", "wind_brass_play", "chord_progression", "scale_play",
		"staff_play_phrase"
	]
	_listen_btn.visible = has_audio

	match ex_type:
		"multiple_choice":
			_mount_multiple_choice(ex)
		"staff_play_phrase":
			_mount_staff_play_phrase(ex)
		"piano_find":
			_mount_piano_find(ex)
		"piano_chord_build":
			_mount_piano_chord_build(ex)
		"guitar_string_find":
			_mount_guitar_string_find(ex)
		"guitar_chord_build":
			_mount_guitar_chord_build(ex)
		"ukulele_string_find":
			_mount_ukulele_string_find(ex)
		"ukulele_chord_build":
			_mount_ukulele_chord_build(ex)
		"chord_progression":
			_mount_chord_progression(ex)
		"scale_play":
			_mount_scale_play(ex)
		"bowed_play_along":
			_mount_bowed_play_along(ex)
		"wind_brass_play":
			_mount_wind_brass_play(ex)
		"rhythm_tap":
			_mount_rhythm_tap(ex)
		"mic_pitch_match":
			_mount_mic_pitch(ex, false)
		"mic_melody_sing":
			_mount_mic_pitch(ex, true)
		"compose_melody":
			_mount_compose_melody(ex)

	if has_audio and ex_type != "bowed_play_along" and ex_type != "staff_play_phrase":
		get_tree().create_timer(0.22).timeout.connect(func():
			if is_inside_tree() and not _answered_current and not _showing_teach_card and not _summary_overlay.visible:
				_play_current_prompt_audio()
		)


func _should_color_staff(ex: Dictionary) -> bool:
	if bool(ex.get("force_black_ink", false)):
		return false
	return AppState.should_use_color_notes()


func _mount_teach_card(tc: Dictionary, ex: Dictionary) -> void:
	var is_mob := _is_mobile_view()
	_mascot.set_character(AppState.get_companion_id())
	_mascot.set_mood("happy")
	_prompt_lbl.text = "Quick Guide — Look & listen before we practice!"
	_listen_btn.visible = false
	_hint_btn.visible = false
	_sight_read_btn.visible = false
	_hint_lbl.visible = false

	var tc_title: String = str(tc.get("title", "Quick Lesson"))
	var tc_body: String = str(tc.get("body", ""))
	var tc_clef: String = str(tc.get("clef", "treble"))
	var tc_key: String = str(tc.get("key_signature", "C"))
	var tc_time: String = str(tc.get("time_signature", ""))
	var tc_rhythm: String = str(tc.get("rhythm_symbol", ""))
	var tc_timbre: String = str(tc.get("timbre", ex.get("timbre", "piano")))
	var tc_midis: Array = tc.get("midis", [])
	var tc_flats: bool = bool(MusicTheory.KEY_SIGNATURES.get(tc_key, {}).get("prefer_flats", false))

	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 8)
	pills.add_theme_constant_override("v_separation", 6)
	_stage_box.add_child(pills)

	pills.add_child(UITheme.make_pill("LEARN FIRST", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12))
	if tc_key != "C" and MusicTheory.KEY_SIGNATURES.has(tc_key):
		var k_label: String = str(MusicTheory.KEY_SIGNATURES[tc_key].get("label", tc_key))
		pills.add_child(UITheme.make_pill("Key: %s" % k_label, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12))
	if not tc_time.is_empty():
		pills.add_child(UITheme.make_pill("%s Time" % tc_time, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 12))

	_stage_box.add_child(UITheme.make_heading(tc_title, 19 if is_mob else 22, UITheme.TEXT_DARK))
	if not tc_body.is_empty():
		_stage_box.add_child(UITheme.make_label(tc_body, 14 if is_mob else 15, UITheme.TEXT_MUTED))

	var staff := StaffWidget.new()
	staff.color_notes = _should_color_staff(ex)
	if not tc_rhythm.is_empty():
		staff.show_rhythm_symbol(tc_rhythm)
	else:
		staff.show_phrase(tc_midis, [], tc_clef, tc_key, tc_time, tc_flats)
	_stage_box.add_child(staff)
	staff.custom_minimum_size = Vector2(240, 184 if tc_clef == "grand" else (146 if is_mob else 166))
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var action_box := BoxContainer.new()
	action_box.vertical = _effective_width() < 560.0
	action_box.alignment = BoxContainer.ALIGNMENT_CENTER
	action_box.add_theme_constant_override("separation", 12)
	_stage_box.add_child(action_box)
	_responsive_splits.append(action_box)

	var hear_btn := Button.new()
	hear_btn.text = "Hear Example"
	hear_btn.custom_minimum_size = Vector2(158, 48)
	UITheme.style_soft_button(hear_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 15, 14)
	var midis_copy: Array = tc_midis.duplicate()
	hear_btn.pressed.connect(func():
		AudioEngine.stop_all()
		if not midis_copy.is_empty():
			AudioEngine.play_melody(midis_copy, 0.46, tc_timbre, 0.42)
		else:
			AudioEngine.play_note(60, 0.8, tc_timbre)
	)
	action_box.add_child(hear_btn)

	var go_btn := Button.new()
	go_btn.text = "Got It — Let's Practice →"
	go_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	go_btn.custom_minimum_size = Vector2(240, 50)
	UITheme.style_button(go_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16, 16)
	go_btn.pressed.connect(dismiss_teach_card)
	action_box.add_child(go_btn)


func _play_current_prompt_audio() -> void:
	if _ex_index >= _exercises.size():
		return
	var ex: Dictionary = _exercises[_ex_index]
	var timbre: String = str(ex.get("timbre", "piano"))
	var ex_type: String = str(ex.get("type", ""))

	if ex.has("audio_note"):
		AudioEngine.play_note(int(ex["audio_note"]), 1.0, timbre)
	elif ex.has("audio_melody"):
		AudioEngine.play_melody(ex["audio_melody"], 0.55, timbre, 0.5)
	elif ex.has("audio_chord"):
		AudioEngine.play_chord(ex["audio_chord"], 1.5, timbre, 0.03)
	elif ex.has("audio_guitar_chord"):
		AudioEngine.play_guitar_chord(str(ex["audio_guitar_chord"]), 1.8)
	elif ex.has("audio_ukulele_chord"):
		AudioEngine.play_ukulele_chord(str(ex["audio_ukulele_chord"]), 1.5)
	elif ex_type == "piano_find":
		AudioEngine.play_note(int(ex["target_midi"]), 1.0, "piano")
	elif ex_type == "piano_chord_build":
		AudioEngine.play_chord(ex["target_midis"], 1.4, "piano", 0.03)
	elif ex_type == "guitar_chord_build":
		AudioEngine.play_guitar_chord(str(ex["chord_symbol"]), 1.8)
	elif ex_type == "ukulele_chord_build":
		AudioEngine.play_ukulele_chord(str(ex["chord_symbol"]), 1.5)
	elif ex_type == "chord_progression":
		if _combo_step < _combo_chords.size():
			var sym := str(_combo_chords[_combo_step])
			if timbre == "guitar":
				AudioEngine.play_guitar_chord(sym, 1.5)
			elif timbre == "ukulele":
				AudioEngine.play_ukulele_chord(sym, 1.45)
			else:
				AudioEngine.play_chord(MusicTheory.PIANO_CHORDS[sym]["midis"], 1.4, "piano", 0.03)
	elif ex_type == "scale_play":
		AudioEngine.play_melody(ex["target_midis"], 0.34, timbre, 0.32)
	elif ex_type == "staff_play_phrase":
		AudioEngine.play_melody(_phrase_notes, 0.48, timbre, 0.44)
	elif ex_type == "bowed_play_along" or ex_type == "wind_brass_play":
		AudioEngine.play_melody(ex["target_midis"], 0.48, timbre, 0.44)
	elif ex_type == "mic_pitch_match":
		AudioEngine.play_note(int(ex["target_midi"]), 1.15, "voice")
	elif ex_type == "mic_melody_sing":
		AudioEngine.play_melody(ex["target_midis"], 0.58, "voice", 0.52)


func _mount_multiple_choice(ex: Dictionary) -> void:
	var is_mob := _is_mobile_view()
	if ex.has("staff_midis") or ex.has("rhythm_symbol"):
		var staff := StaffWidget.new()
		var sclef := str(ex.get("staff_clef", "treble"))
		staff.color_notes = _should_color_staff(ex)
		var rsym: String = str(ex.get("rhythm_symbol", ""))
		if not rsym.is_empty():
			staff.show_rhythm_symbol(rsym)
		else:
			var ksig: String = str(ex.get("key_signature", "C"))
			var tsig: String = str(ex.get("time_signature", ""))
			var pflats: bool = bool(ex.get("prefer_flats", false))
			var durs: Array = ex.get("durations", [])
			staff.show_phrase(ex["staff_midis"], durs, sclef, ksig, tsig, pflats)
		_stage_box.add_child(staff)
		staff.custom_minimum_size = Vector2(240, 184 if sclef == "grand" else (142 if is_mob else 160))
		staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if ex.has("guitar_diagram"):
		var gd := GuitarFretboardWidget.new()
		gd.mode = "diagram_view"
		gd.load_chord_diagram(str(ex["guitar_diagram"]), false)
		gd.chord_title = "Tap to Strum!"
		_stage_box.add_child(gd)
		gd.custom_minimum_size = Vector2(240, 235)
		gd.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if ex.has("ukulele_diagram"):
		var ud := UkuleleFretboardWidget.new()
		ud.mode = "diagram_view"
		ud.load_chord_diagram(str(ex["ukulele_diagram"]), false)
		ud.chord_title = "Tap to Strum Ukulele!"
		_stage_box.add_child(ud)
		ud.custom_minimum_size = Vector2(220, 235)
		ud.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var choices: Array = ex.get("choices", [])
	var correct_idx: int = int(ex.get("correct_index", 0))
	var grid := GridContainer.new()
	if choices.size() >= 3:
		grid.columns = 1 if _effective_width() < 520.0 else 2
		_responsive_grids.append(grid)
	else:
		grid.columns = 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_stage_box.add_child(grid)

	for i in range(choices.size()):
		var btn := Button.new()
		btn.text = str(choices[i])
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 58 if is_mob else 68)
		UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 17)
		var idx := i
		btn.pressed.connect(func():
			if _answered_current:
				return
			if idx == correct_idx:
				UITheme.style_button(btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
				_handle_answer(true, "Spot on! The answer is %s." % str(choices[correct_idx]))
			else:
				UITheme.style_button(btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 17)
				_handle_answer(false, "Good try! The correct answer was %s." % str(choices[correct_idx]))
		)
		grid.add_child(btn)


func _mount_staff_play_phrase(ex: Dictionary) -> void:
	var is_mob := _is_mobile_view()
	_phrase_active = true
	_phrase_instrument = str(ex.get("instrument_id", _instrument_id))
	_phrase_notes.clear()
	_phrase_durations.clear()
	var raw_notes: Array = ex.get("notes", ex.get("target_midis", []))
	var raw_durs: Array = ex.get("durations", [])
	for i in range(raw_notes.size()):
		var nm: int = int(raw_notes[i])
		if nm >= 0:
			_phrase_notes.append(nm)
			_phrase_durations.append(float(raw_durs[i]) if i < raw_durs.size() else 1.0)
	if _phrase_notes.is_empty():
		_phrase_notes.append(60)
		_phrase_durations.append(1.0)

	_phrase_step = 0
	_phrase_mic_hold = 0.0
	var lo_m: int = _phrase_notes[0]
	var hi_m: int = _phrase_notes[0]
	for nm in _phrase_notes:
		lo_m = mini(lo_m, nm)
		hi_m = maxi(hi_m, nm)
	_phrase_exact_octave = (hi_m - lo_m) > 12

	var clef: String = str(ex.get("clef", ex.get("staff_clef", "treble")))
	var key_sig: String = str(ex.get("key_signature", "C"))
	var time_sig: String = str(ex.get("time_signature", "4/4"))
	var prefer_flats: bool = bool(ex.get("prefer_flats", false))
	var cue_stage: int = AppState.get_cue_stage()
	var hide_cues: bool = AppState.get_hide_visual_cues()
	var nmode: String = MusicTheory.get_notation_mode(_phrase_instrument)

	# Calm header pills strip: Note progress + Key Signature + Input cue (never reveals note letters!)
	var meta_row := HFlowContainer.new()
	meta_row.alignment = FlowContainer.ALIGNMENT_CENTER
	meta_row.add_theme_constant_override("h_separation", 8)
	meta_row.add_theme_constant_override("v_separation", 6)
	_stage_box.add_child(meta_row)

	var prog_pill := UITheme.make_pill("Note 1 / %d" % _phrase_notes.size(), UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
	_phrase_progress_lbl = prog_pill.get_child(0) as Label
	meta_row.add_child(prog_pill)

	if key_sig != "C" and MusicTheory.KEY_SIGNATURES.has(key_sig):
		var klbl: String = str(MusicTheory.KEY_SIGNATURES[key_sig].get("label", key_sig))
		meta_row.add_child(UITheme.make_pill("Key: %s" % klbl, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12))

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		# Tier 3: Singing ONLY -> Vocal Pitch Bar + Full Pitch Meter (NO sheet music staff!)
		var lane := VocalPitchLaneWidget.new()
		lane.visible = true
		lane.configure_targets(_phrase_notes, 0.50, false)
		lane.target_note_locked.connect(func(step_idx: int):
			if step_idx >= 0 and step_idx < _phrase_notes.size():
				AppState.record_note_attempt(_phrase_notes[step_idx], true, _instrument_id)
			_phrase_step = step_idx + 1
			if _phrase_step < _phrase_notes.size():
				if _phrase_progress_lbl != null:
					_phrase_progress_lbl.text = "Note %d / %d" % [_phrase_step + 1, _phrase_notes.size()]
				if _active_pitch_meter != null:
					_active_pitch_meter.set_target_midi(_phrase_notes[_phrase_step], _phrase_instrument)
		)
		lane.all_targets_completed.connect(func():
			if _answered_current:
				return
			_phrase_active = false
			MicPitchEngine.stop_listening()
			_handle_answer(true, "Super singing! You matched all %d phrase notes!" % _phrase_notes.size())
		)
		_active_vocal_lane = lane
		_stage_box.add_child(lane)
		lane.custom_minimum_size = Vector2(260, 188)
		lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var meter := PitchMeterWidget.new()
		meter.instrument_id = _phrase_instrument
		meter.tolerance_cents = 32.0
		meter.set_target_midi(_phrase_notes[0], _phrase_instrument)
		_active_pitch_meter = meter
		_stage_box.add_child(meter)
		meter.custom_minimum_size = Vector2(240, 126)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		_attach_tone_coach_pill(_stage_box)

		var q_row := HFlowContainer.new()
		q_row.alignment = FlowContainer.ALIGNMENT_CENTER
		_stage_box.add_child(q_row)
		var q_btn := Button.new()
		q_btn.text = "Quiet Room: Tap Current Note"
		q_btn.custom_minimum_size = Vector2(220, 44)
		UITheme.style_soft_button(q_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 14)
		q_btn.pressed.connect(func():
			if _answered_current or not _phrase_active or _phrase_step >= _phrase_notes.size():
				return
			var cur_m: int = _phrase_notes[_phrase_step]
			AudioEngine.play_note(cur_m, 0.7, "voice", 0.85)
			AppState.record_note_attempt(cur_m, true, _instrument_id)
			_phrase_step += 1
			if _active_vocal_lane != null:
				_active_vocal_lane.current_step = _phrase_step
				_active_vocal_lane.queue_redraw()
			if _phrase_step >= _phrase_notes.size():
				_phrase_active = false
				MicPitchEngine.stop_listening()
				_handle_answer(true, "Awesome! You completed all %d vocal phrase notes!" % _phrase_notes.size())
			else:
				if _phrase_progress_lbl != null:
					_phrase_progress_lbl.text = "Note %d / %d" % [_phrase_step + 1, _phrase_notes.size()]
				if _active_pitch_meter != null:
					_active_pitch_meter.set_target_midi(_phrase_notes[_phrase_step], _phrase_instrument)
		)
		q_row.add_child(q_btn)

		MicPitchEngine.start_listening()
		return

	if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		# Tier 2: Variable Strings (Violin / Cello) -> Black-Ink Staff + 44px Thin Pitch Bar + BowedStringWidget!
		var split := BoxContainer.new()
		split.vertical = (_effective_width() < 720.0)
		split.add_theme_constant_override("separation", 14)
		_stage_box.add_child(split)
		_responsive_splits.append(split)

		var left_v := VBoxContainer.new()
		left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_v.size_flags_stretch_ratio = 1.25
		left_v.add_theme_constant_override("separation", 10)
		split.add_child(left_v)

		_phrase_staff = StaffWidget.new()
		_phrase_staff.color_notes = _should_color_staff(ex)
		_phrase_staff.show_phrase(_phrase_notes, _phrase_durations, clef, key_sig, time_sig, prefer_flats)
		_phrase_staff.set_phrase_progress(0, 0)
		left_v.add_child(_phrase_staff)
		_phrase_staff.custom_minimum_size = Vector2(220, 152 if is_mob else 168)
		_phrase_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var meter := PitchMeterWidget.new()
		meter.instrument_id = _phrase_instrument
		meter.tolerance_cents = 26.0
		meter.set_target_midi(_phrase_notes[0], _phrase_instrument)
		_active_pitch_meter = meter
		left_v.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(220, 44)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		_attach_tone_coach_pill(left_v)

		_phrase_bowed = BowedStringWidget.new()
		_phrase_bowed.set_instrument(_phrase_instrument)
		_phrase_bowed.set_target_note(_phrase_notes[0])
		_phrase_bowed.show_finger_tapes = (cue_stage == AppState.CUE_STAGE_GUIDED)
		_phrase_bowed.visible = not hide_cues
		_phrase_bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_phrase_bowed.size_flags_stretch_ratio = 0.85
		_phrase_bowed.note_tapped.connect(func(midi: int): _on_phrase_note_input(midi, "tap"))
		split.add_child(_phrase_bowed)
		_phrase_bowed.custom_minimum_size = Vector2(210, 240)

		_phrase_status_lbl = UITheme.make_label(
			"Read the highlighted black-ink note and play into your mic — or use the quiet-room tap below!",
			13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER
		)
		_stage_box.add_child(_phrase_status_lbl)

		var q_wrap := HFlowContainer.new()
		q_wrap.alignment = FlowContainer.ALIGNMENT_CENTER
		_stage_box.add_child(q_wrap)
		var q_tap := Button.new()
		q_tap.text = "Quiet Room: Play Highlighted Note"
		q_tap.custom_minimum_size = Vector2(236, 44)
		UITheme.style_soft_button(q_tap, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 14)
		q_tap.pressed.connect(func():
			if _phrase_active and _phrase_step < _phrase_notes.size():
				var cur_m: int = _phrase_notes[_phrase_step]
				AudioEngine.play_note(cur_m, 0.75, _phrase_instrument, 0.85)
				_on_phrase_note_input(cur_m, "tap")
		)
		q_wrap.add_child(q_tap)

		MicPitchEngine.start_listening()
		return

	# Tier 1: Set-Pitch Instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet) -> Black-Ink Staff ONLY (NO pitch bar!)
	_phrase_staff = StaffWidget.new()
	_phrase_staff.color_notes = _should_color_staff(ex)
	_phrase_staff.show_phrase(_phrase_notes, _phrase_durations, clef, key_sig, time_sig, prefer_flats)
	_phrase_staff.set_phrase_progress(0, 0)
	_stage_box.add_child(_phrase_staff)
	_phrase_staff.custom_minimum_size = Vector2(240, 184 if clef == "grand" else (146 if is_mob else 166))
	_phrase_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_attach_tone_coach_pill(_stage_box)

	var status_init: String = "Sight-Read Mode: Instrument hidden! Play the highlighted note via Mic, USB/Bluetooth MIDI, or PC keys (A–L)." if hide_cues else "Read the highlighted black-ink note from the staff and play it below (or via Mic / USB MIDI)!"
	_phrase_status_lbl = UITheme.make_label(
		status_init,
		13, UITheme.PURPLE_SHADOW if hide_cues else UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	_stage_box.add_child(_phrase_status_lbl)

	if _phrase_instrument == MusicTheory.INSTRUMENT_GUITAR:
		var gf := GuitarFretboardWidget.new()
		gf.mode = "free_play"
		gf.set_fret_window(1, 5)
		gf.visible = not hide_cues
		gf.chord_title = "Read the staff above & tap the matching Guitar fret!"
		_active_guitar = gf
		_stage_box.add_child(gf)
		gf.custom_minimum_size = Vector2(240, 236)
		gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gf.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_phrase_note_input(midi, "tap"))
	elif _phrase_instrument == MusicTheory.INSTRUMENT_UKULELE:
		var uf := UkuleleFretboardWidget.new()
		uf.mode = "free_play"
		uf.set_fret_window(1, 5)
		uf.visible = not hide_cues
		uf.chord_title = "Read the staff above & tap the matching Ukulele fret!"
		_active_ukulele = uf
		_stage_box.add_child(uf)
		uf.custom_minimum_size = Vector2(220, 236)
		uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uf.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_phrase_note_input(midi, "tap"))
	elif _phrase_instrument in [MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI]:
		var use_interactive_wind: bool = (cue_stage == AppState.CUE_STAGE_BRIDGE) and (not hide_cues)
		_phrase_wind = WindFingeringWidget.new()
		_phrase_wind.set_instrument(_phrase_instrument)
		_phrase_wind.interactive_mode = use_interactive_wind
		_phrase_wind.show_fingering = (cue_stage == AppState.CUE_STAGE_GUIDED)
		_phrase_wind.set_target_note(_phrase_notes[0], use_interactive_wind)
		_phrase_wind.visible = not hide_cues
		if use_interactive_wind:
			_phrase_wind.fingering_submitted.connect(func(matched: bool, detail: Dictionary):
				if _answered_current or not _phrase_active or _phrase_step >= _phrase_notes.size():
					return
				var cur_m: int = _phrase_notes[_phrase_step]
				if matched:
					_on_phrase_note_input(cur_m, "tap")
				else:
					AppState.record_note_attempt(cur_m, false, _instrument_id)
					AudioEngine.play_sfx_wrong()
					_mascot.set_mood("thinking")
					_phrase_status_lbl.text = "Check the fingering (%s) and tap Blow again!" % str(detail.get("hint_label", ""))
			)
		else:
			_phrase_wind.note_played.connect(func(midi: int): _on_phrase_note_input(midi, "tap"))
		_stage_box.add_child(_phrase_wind)
		_phrase_wind.custom_minimum_size = Vector2(260, 158)
		_phrase_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		if use_interactive_wind:
			var w_row := HFlowContainer.new()
			w_row.alignment = FlowContainer.ALIGNMENT_CENTER
			w_row.add_theme_constant_override("h_separation", 8)
			_stage_box.add_child(w_row)
			if _phrase_instrument == MusicTheory.INSTRUMENT_DIZI:
				var breath_b := Button.new()
				breath_b.text = "Breath: Gentle (Mid)"
				breath_b.custom_minimum_size = Vector2(168, 42)
				UITheme.style_soft_button(breath_b, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
				breath_b.pressed.connect(func():
					if _phrase_wind != null:
						_phrase_wind.set_user_overblow(not _phrase_wind.user_overblow)
						breath_b.text = "Breath: Overblow (High)" if _phrase_wind.user_overblow else "Breath: Gentle (Mid)"
						AudioEngine.play_sfx_tap()
				)
				w_row.add_child(breath_b)
			var w_blow := Button.new()
			w_blow.text = "BLOW & CHECK"
			w_blow.custom_minimum_size = Vector2(180, 44)
			UITheme.style_button(w_blow, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
			w_blow.pressed.connect(func():
				if _phrase_wind != null:
					_phrase_wind.blow_and_check()
			)
			w_row.add_child(w_blow)
	elif _phrase_instrument == MusicTheory.INSTRUMENT_TRUMPET:
		_phrase_trumpet = TrumpetValveWidget.new()
		_phrase_trumpet.mode = "interactive" if not hide_cues else "diagram"
		_phrase_trumpet.show_guide = (cue_stage == AppState.CUE_STAGE_GUIDED)
		_phrase_trumpet.set_target_note(_phrase_notes[0], false)
		_phrase_trumpet.visible = not hide_cues
		_phrase_trumpet.note_blown.connect(func(midi: int, _v: Array):
			if _answered_current or not _phrase_active:
				return
			if _phrase_trumpet.mode == "interactive":
				if _phrase_trumpet.matches_target():
					_on_phrase_note_input(midi, "tap")
				else:
					AppState.record_note_attempt(_phrase_notes[_phrase_step], false, _instrument_id)
					AudioEngine.play_sfx_wrong()
					_mascot.set_mood("oops")
					_phrase_status_lbl.text = "Check the brass valves (%s) and try again!" % str(MusicTheory.trumpet_valves(_phrase_notes[_phrase_step])["combo"])
			else:
				_on_phrase_note_input(midi, "tap")
		)
		_stage_box.add_child(_phrase_trumpet)
		_phrase_trumpet.custom_minimum_size = Vector2(260, 168)
		_phrase_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		if not hide_cues:
			var blow_row := HFlowContainer.new()
			blow_row.alignment = FlowContainer.ALIGNMENT_CENTER
			_stage_box.add_child(blow_row)
			var blow_btn := Button.new()
			blow_btn.text = "BLOW TRUMPET & CHECK"
			blow_btn.custom_minimum_size = Vector2(226, 46)
			UITheme.style_button(blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
			blow_btn.pressed.connect(func(): _phrase_trumpet.blow_current())
			blow_row.add_child(blow_btn)
	else:
		# Piano (default set-pitch keyboard)
		var p_start: int = 60
		var p_end: int = 76
		if lo_m < 60:
			p_start = clampi(lo_m - posmod(lo_m, 12), 36, 60)
			p_end = clampi(maxi(p_start + 16, hi_m + 4), 60, 84)
		elif hi_m > 76:
			p_end = clampi(hi_m + 4, 76, 88)
			p_start = clampi(p_end - 16, 48, 60)
		var piano := PianoWidget.new()
		piano.set_range(p_start, p_end)
		piano.color_keys = AppState.should_use_color_notes()
		piano.show_labels = (cue_stage == AppState.CUE_STAGE_GUIDED)
		piano.keyboard_input_enabled = true
		piano.visible = not hide_cues
		_active_piano = piano
		_stage_box.add_child(piano)
		piano.custom_minimum_size = Vector2(280, 174 if is_mob else 212)
		piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piano.note_pressed.connect(func(midi: int): _on_phrase_note_input(midi, "tap"))

	MicPitchEngine.start_listening()


func _on_phrase_note_input(midi: int, source: String) -> void:
	if _answered_current or not _phrase_active or _phrase_step >= _phrase_notes.size():
		return
	var target_midi: int = _phrase_notes[_phrase_step]
	var matched: bool = (midi == target_midi) or ((not _phrase_exact_octave) and posmod(midi, 12) == posmod(target_midi, 12))
	if matched:
		AppState.record_note_attempt(target_midi, true, _instrument_id)
		if _active_piano != null:
			_active_piano.highlight_wrong.clear()
			_active_piano.highlight_correct = [midi]
			_active_piano.queue_redraw()
		if source != "tap":
			AudioEngine.play_sfx_tap()
		_mascot.set_mood("happy")
		_phrase_step += 1
		_phrase_mic_hold = 0.0
		if _phrase_staff != null:
			_phrase_staff.set_phrase_progress(_phrase_step if _phrase_step < _phrase_notes.size() else -1, _phrase_step)
		if _phrase_step >= _phrase_notes.size():
			_phrase_active = false
			MicPitchEngine.stop_listening()
			_handle_answer(true, "Sight-reading star! You read and played all %d notes straight from the staff!" % _phrase_notes.size())
			return
		var next_m: int = _phrase_notes[_phrase_step]
		if _phrase_progress_lbl != null:
			_phrase_progress_lbl.text = "Note %d / %d" % [_phrase_step + 1, _phrase_notes.size()]
		if _phrase_status_lbl != null:
			_phrase_status_lbl.text = "Nice! %s nailed — now read the next highlighted note!" % MusicTheory.midi_to_full_name(target_midi)
		if _active_pitch_meter != null:
			_active_pitch_meter.set_target_midi(next_m, _phrase_instrument)
		if _phrase_bowed != null:
			_phrase_bowed.set_target_note(next_m)
		if _phrase_wind != null:
			_phrase_wind.set_target_note(next_m, _phrase_wind.interactive_mode)
		if _phrase_trumpet != null:
			_phrase_trumpet.set_target_note(next_m, _phrase_trumpet.mode != "interactive")
	else:
		AppState.record_note_attempt(target_midi, false, _instrument_id)
		AudioEngine.play_sfx_wrong()
		_mascot.set_mood("thinking")
		if _active_piano != null:
			_active_piano.highlight_wrong = [midi]
			_active_piano.queue_redraw()
		if _phrase_status_lbl != null:
			_phrase_status_lbl.text = "That was %s — look closely at the highlighted note on the staff and try again!" % MusicTheory.midi_to_note_name(midi)


func _mount_piano_find(ex: Dictionary) -> void:
	var target_midi: int = int(ex["target_midi"])
	var ear_only: bool = bool(ex.get("ear_only", false))
	var exact_octave: bool = bool(ex.get("exact_octave", false))
	var p_start: int = int(ex.get("piano_start_midi", 60))
	var p_end: int = int(ex.get("piano_end_midi", 76))
	var cue_stage: int = AppState.get_cue_stage()
	var hide_cues: bool = AppState.get_hide_visual_cues()
	var is_mob := _is_mobile_view()

	if hide_cues and not ear_only:
		var staff := StaffWidget.new()
		var clef_pick := "grand" if (p_start < 60 or target_midi < 60) else "treble"
		staff.color_notes = false
		staff.show_notes([target_midi], clef_pick)
		_stage_box.add_child(staff)
		staff.custom_minimum_size = Vector2(240, 184 if clef_pick == "grand" else 156)
		staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		_stage_box.add_child(UITheme.make_label(
			"Sight-Read Mode: On-screen keyboard hidden! Read the note on the staff and play via Mic, USB/Bluetooth MIDI, or PC keyboard (A–L).",
			13, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER
		))
		_attach_tone_coach_pill(_stage_box)
		_sight_read_mic_target = target_midi
		_sight_read_mic_hold = 0.0
		_sight_read_mode_kind = "piano_find"
		MicPitchEngine.start_listening()

	var piano := PianoWidget.new()
	piano.set_range(p_start, p_end)
	piano.color_keys = AppState.should_use_color_notes()
	piano.show_labels = (not ear_only) and (cue_stage == AppState.CUE_STAGE_GUIDED)
	piano.keyboard_input_enabled = true
	piano.visible = not (hide_cues and not ear_only)
	if not ear_only and cue_stage == AppState.CUE_STAGE_GUIDED:
		piano.set_guides([target_midi])
	_active_piano = piano
	_stage_box.add_child(piano)
	piano.custom_minimum_size = Vector2(280, 182 if is_mob else 230)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	piano.note_pressed.connect(func(midi: int): _check_piano_find_midi(midi, ex))


func _check_piano_find_midi(midi: int, ex: Dictionary) -> void:
	if _answered_current:
		return
	var target_midi: int = int(ex["target_midi"])
	var ear_only: bool = bool(ex.get("ear_only", false))
	var exact_octave: bool = bool(ex.get("exact_octave", false))
	var match_ok := (midi == target_midi) or ((not exact_octave) and posmod(midi, 12) == posmod(target_midi, 12) and not ear_only)
	if match_ok:
		if _active_piano != null:
			_active_piano.highlight_correct = [midi]
			_active_piano.queue_redraw()
		_handle_answer(true, "Yes! That's %s (%s)!" % [MusicTheory.midi_to_full_name(target_midi), MusicTheory.midi_to_solfege(target_midi)])
	else:
		if _active_piano != null:
			_active_piano.highlight_wrong = [midi]
			_active_piano.highlight_correct = [target_midi]
			_active_piano.queue_redraw()
		var wrong_lbl := MusicTheory.midi_to_full_name(midi) if exact_octave else MusicTheory.midi_to_note_name(midi)
		_handle_answer(false, "You pressed %s — the target note was %s!" % [wrong_lbl, MusicTheory.midi_to_full_name(target_midi)])


func _mount_piano_chord_build(ex: Dictionary) -> void:
	var target_midis: Array = ex["target_midis"]
	var cue_stage: int = AppState.get_cue_stage()
	var hide_cues: bool = AppState.get_hide_visual_cues()
	var show_guide: bool = bool(ex.get("show_guide", true)) and (cue_stage == AppState.CUE_STAGE_GUIDED)
	var chord_sym: String = str(ex["chord_symbol"])
	var is_mob := _is_mobile_view()

	var staff := StaffWidget.new()
	staff.color_notes = _should_color_staff(ex)
	staff.show_notes(target_midis, "treble")
	_stage_box.add_child(staff)
	staff.custom_minimum_size = Vector2(240, 124 if is_mob else 148)
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var piano := PianoWidget.new()
	piano.color_keys = AppState.should_use_color_notes()
	piano.show_labels = (cue_stage == AppState.CUE_STAGE_GUIDED)
	piano.chord_select_mode = true
	piano.keyboard_input_enabled = true
	piano.visible = not hide_cues
	if show_guide:
		piano.set_guides(target_midis)
	_active_piano = piano
	_stage_box.add_child(piano)
	piano.custom_minimum_size = Vector2(280, 178 if is_mob else 220)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var btn_row := HFlowContainer.new()
	btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("h_separation", 12)
	btn_row.add_theme_constant_override("v_separation", 10)
	_stage_box.add_child(btn_row)

	var play_sel := Button.new()
	play_sel.text = "Play My Keys"
	play_sel.custom_minimum_size = Vector2(140, 48)
	UITheme.style_outline_button(play_sel, UITheme.BLUE, UITheme.BLUE_SHADOW, 15)
	play_sel.pressed.connect(func():
		if not piano.selected_midis.is_empty():
			AudioEngine.play_chord(piano.selected_midis, 1.3, "piano", 0.03)
	)
	btn_row.add_child(play_sel)

	var check_btn := Button.new()
	check_btn.text = "CHECK CHORD"
	check_btn.custom_minimum_size = Vector2(175, 48)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	check_btn.pressed.connect(func():
		if _answered_current:
			return
		if _piano_matches_chord(piano.selected_midis, target_midis):
			AudioEngine.play_chord(target_midis, 1.4, "piano", 0.03)
			piano.highlight_correct.clear()
			for tm in target_midis:
				piano.highlight_correct.append(int(tm))
			piano.queue_redraw()
			_handle_answer(true, "Beautiful %s chord! %s" % [chord_sym, str(ex.get("hint", ""))])
		else:
			AudioEngine.play_chord(target_midis, 1.4, "piano", 0.03)
			piano.highlight_correct.clear()
			for tm in target_midis:
				piano.highlight_correct.append(int(tm))
			piano.queue_redraw()
			_handle_answer(false, "Almost! Look at the green keys for %s (%s)." % [chord_sym, str(ex.get("hint", ""))])
	)
	btn_row.add_child(check_btn)


func _piano_matches_chord(selected: Array, target: Array) -> bool:
	var target_pcs: Array[int] = []
	for tm in target:
		var pc := posmod(int(tm), 12)
		if not target_pcs.has(pc):
			target_pcs.append(pc)
	target_pcs.sort()

	var user_pcs: Array[int] = []
	for um in selected:
		var pc := posmod(int(um), 12)
		if not user_pcs.has(pc):
			user_pcs.append(pc)
	user_pcs.sort()
	return user_pcs == target_pcs


func _mount_guitar_string_find(ex: Dictionary) -> void:
	var target_s: int = int(ex["target_string"])
	var gf := GuitarFretboardWidget.new()
	gf.mode = "string_find"
	gf.chord_title = "Tap above the nut to pluck an open string!"
	_active_guitar = gf
	_stage_box.add_child(gf)
	gf.custom_minimum_size = Vector2(240, 260)
	gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	gf.string_fret_tapped.connect(func(s_idx: int, _fret: int, _midi: int):
		if _answered_current:
			return
		if s_idx == target_s:
			gf.highlight_string = target_s
			gf.queue_redraw()
			_handle_answer(true, "Nailed it! That's the %s string!" % MusicTheory.GUITAR_STRING_NAMES[target_s])
		else:
			gf.highlight_string = target_s
			gf.queue_redraw()
			_handle_answer(false, "That was the %s string — the glowing green one is %s!" % [
				MusicTheory.GUITAR_STRING_NAMES[s_idx], MusicTheory.GUITAR_STRING_NAMES[target_s]
			])
	)


func _mount_guitar_chord_build(ex: Dictionary) -> void:
	var chord_sym: String = str(ex["chord_symbol"])
	var show_guide: bool = bool(ex.get("show_guide", true)) and not AppState.get_hide_visual_cues()

	var gf := GuitarFretboardWidget.new()
	gf.mode = "chord_build"
	gf.load_chord_diagram(chord_sym, true)
	if not show_guide:
		gf.guide_frets.clear()
	_active_guitar = gf
	_stage_box.add_child(gf)
	gf.custom_minimum_size = Vector2(240, 265)
	gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var btn_row := HFlowContainer.new()
	btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("h_separation", 12)
	btn_row.add_theme_constant_override("v_separation", 10)
	_stage_box.add_child(btn_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM!"
	strum_btn.custom_minimum_size = Vector2(124, 48)
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
	strum_btn.pressed.connect(func(): gf.strum_current())
	btn_row.add_child(strum_btn)

	var check_btn := Button.new()
	check_btn.text = "CHECK CHORD"
	check_btn.custom_minimum_size = Vector2(175, 48)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	check_btn.pressed.connect(func():
		if _answered_current:
			return
		if gf.matches_chord(chord_sym):
			gf.strum_current()
			_handle_answer(true, "Awesome strumming! You built the %s guitar chord!" % chord_sym)
		else:
			gf.load_chord_diagram(chord_sym, false)
			gf.strum_current()
			_handle_answer(false, "Here's the %s shape! %s" % [chord_sym, str(ex.get("hint", ""))])
	)
	btn_row.add_child(check_btn)


func _mount_ukulele_string_find(ex: Dictionary) -> void:
	var target_s: int = int(ex["target_string"])
	var uf := UkuleleFretboardWidget.new()
	uf.mode = "string_find"
	uf.chord_title = "Tap above the nut to pluck an open ukulele string!"
	_active_ukulele = uf
	_stage_box.add_child(uf)
	uf.custom_minimum_size = Vector2(220, 255)
	uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	uf.string_fret_tapped.connect(func(s_idx: int, _fret: int, _midi: int):
		if _answered_current:
			return
		if s_idx == target_s:
			uf.highlight_string = target_s
			uf.queue_redraw()
			_handle_answer(true, "Nailed it! That's the %s string!" % MusicTheory.UKULELE_STRING_NAMES[target_s])
		else:
			uf.highlight_string = target_s
			uf.queue_redraw()
			_handle_answer(false, "That was the %s string — the glowing green one is %s!" % [
				MusicTheory.UKULELE_STRING_NAMES[s_idx], MusicTheory.UKULELE_STRING_NAMES[target_s]
			])
	)


func _mount_ukulele_chord_build(ex: Dictionary) -> void:
	var chord_sym: String = str(ex["chord_symbol"])
	var show_guide: bool = bool(ex.get("show_guide", true)) and not AppState.get_hide_visual_cues()

	var uf := UkuleleFretboardWidget.new()
	uf.mode = "chord_build"
	uf.load_chord_diagram(chord_sym, true)
	if not show_guide:
		uf.guide_frets.clear()
	_active_ukulele = uf
	_stage_box.add_child(uf)
	uf.custom_minimum_size = Vector2(220, 260)
	uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var btn_row := HFlowContainer.new()
	btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("h_separation", 12)
	btn_row.add_theme_constant_override("v_separation", 10)
	_stage_box.add_child(btn_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM!"
	strum_btn.custom_minimum_size = Vector2(124, 48)
	UITheme.style_button(strum_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 16)
	strum_btn.pressed.connect(func(): uf.strum_current())
	btn_row.add_child(strum_btn)

	var check_btn := Button.new()
	check_btn.text = "CHECK CHORD"
	check_btn.custom_minimum_size = Vector2(175, 48)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	check_btn.pressed.connect(func():
		if _answered_current:
			return
		if uf.matches_chord(chord_sym):
			uf.strum_current()
			_handle_answer(true, "Island vibes! You nailed the %s ukulele chord!" % chord_sym)
		else:
			uf.load_chord_diagram(chord_sym, false)
			uf.strum_current()
			_handle_answer(false, "Here's the %s shape! %s" % [chord_sym, str(ex.get("hint", ""))])
	)
	btn_row.add_child(check_btn)


# --- NEW: Chord Combinations / Progression Practice (Piano & Guitar) ---

func _mount_chord_progression(ex: Dictionary) -> void:
	var inst_id: String = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_PIANO))
	_combo_chords = ex.get("chords", ["C", "G", "Am", "F"])
	_combo_step = 0
	_combo_metro_bpm = float(ex.get("bpm", 72))
	_combo_metro_on = false
	_combo_metro_accum = 0.0
	_combo_metro_beat_idx = 0

	# Progression Stepper Bar: [ C ] -> [ G ] -> [ Am ] -> [ F ] + Optional Metronome toggle
	var top_bar := HFlowContainer.new()
	top_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("h_separation", 8)
	top_bar.add_theme_constant_override("v_separation", 8)
	_stage_box.add_child(top_bar)

	_combo_pills.clear()
	for i in range(_combo_chords.size()):
		var sym := str(_combo_chords[i])
		var pill := UITheme.make_pill(sym, UITheme.BLUE if i == 0 else Color("#CBD5E4"), Color.WHITE if i == 0 else UITheme.TEXT_DARK, 15)
		pill.custom_minimum_size = Vector2(56, 36)
		_combo_pills.append(pill)
		top_bar.add_child(pill)
		if i < _combo_chords.size() - 1:
			var arr := UITheme.make_label("→", 15, UITheme.TEXT_MUTED)
			arr.autowrap_mode = TextServer.AUTOWRAP_OFF
			top_bar.add_child(arr)

	var metro_btn := Button.new()
	metro_btn.text = "Metronome: OFF"
	metro_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_outline_button(metro_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, 14)
	metro_btn.pressed.connect(func():
		_combo_metro_on = not _combo_metro_on
		_combo_metro_accum = 0.0
		metro_btn.text = "Metronome: ON (%d BPM)" % int(_combo_metro_bpm) if _combo_metro_on else "Metronome: OFF"
	)
	top_bar.add_child(metro_btn)

	if inst_id == MusicTheory.INSTRUMENT_GUITAR:
		var gf := GuitarFretboardWidget.new()
		gf.mode = "chord_build"
		gf.load_chord_diagram(str(_combo_chords[0]), true)
		if AppState.get_hide_visual_cues():
			gf.guide_frets.clear()
		_active_guitar = gf
		_stage_box.add_child(gf)
		gf.custom_minimum_size = Vector2(240, 250)
		gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 12)
		row.add_theme_constant_override("v_separation", 10)
		_stage_box.add_child(row)

		var strum_b := Button.new()
		strum_b.text = "STRUM!"
		strum_b.custom_minimum_size = Vector2(124, 48)
		UITheme.style_button(strum_b, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
		strum_b.pressed.connect(func(): gf.strum_current())
		row.add_child(strum_b)

		var next_b := Button.new()
		next_b.text = "PLAY CHORD & SWITCH"
		next_b.custom_minimum_size = Vector2(210, 48)
		UITheme.style_button(next_b, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
		next_b.pressed.connect(func():
			if _answered_current:
				return
			var sym := str(_combo_chords[_combo_step])
			if gf.matches_chord(sym):
				gf.strum_current()
				_advance_chord_combo(inst_id)
			else:
				AudioEngine.play_sfx_wrong()
				_mascot.set_mood("oops")
				_hint_lbl.text = "Check the orange guide circles for %s! %s" % [sym, str(MusicTheory.GUITAR_CHORDS[sym]["hint"])]
				_hint_lbl.visible = true
		)
		row.add_child(next_b)
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
		var uf := UkuleleFretboardWidget.new()
		uf.mode = "chord_build"
		uf.load_chord_diagram(str(_combo_chords[0]), true)
		if AppState.get_hide_visual_cues():
			uf.guide_frets.clear()
		_active_ukulele = uf
		_stage_box.add_child(uf)
		uf.custom_minimum_size = Vector2(220, 245)
		uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var urow := HFlowContainer.new()
		urow.alignment = FlowContainer.ALIGNMENT_CENTER
		urow.add_theme_constant_override("h_separation", 12)
		urow.add_theme_constant_override("v_separation", 10)
		_stage_box.add_child(urow)

		var ustrum_b := Button.new()
		ustrum_b.text = "STRUM!"
		ustrum_b.custom_minimum_size = Vector2(124, 48)
		UITheme.style_button(ustrum_b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 16)
		ustrum_b.pressed.connect(func(): uf.strum_current())
		urow.add_child(ustrum_b)

		var unext_b := Button.new()
		unext_b.text = "PLAY CHORD & SWITCH"
		unext_b.custom_minimum_size = Vector2(210, 48)
		UITheme.style_button(unext_b, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
		unext_b.pressed.connect(func():
			if _answered_current:
				return
			var sym := str(_combo_chords[_combo_step])
			if uf.matches_chord(sym):
				uf.strum_current()
				_advance_chord_combo(inst_id)
			else:
				AudioEngine.play_sfx_wrong()
				_mascot.set_mood("oops")
				_hint_lbl.text = "Check the glowing teal circles for %s! %s" % [sym, str(MusicTheory.UKULELE_CHORDS[sym]["hint"])]
				_hint_lbl.visible = true
		)
		urow.add_child(unext_b)
	else:
		var cue_st: int = AppState.get_cue_stage()
		var hide_c := AppState.get_hide_visual_cues()
		var piano := PianoWidget.new()
		piano.color_keys = AppState.should_use_color_notes()
		piano.show_labels = (cue_st == AppState.CUE_STAGE_GUIDED)
		piano.chord_select_mode = true
		piano.keyboard_input_enabled = true
		piano.visible = not hide_c
		if cue_st == AppState.CUE_STAGE_GUIDED:
			piano.set_guides(MusicTheory.PIANO_CHORDS[str(_combo_chords[0])]["midis"])
		_active_piano = piano
		_stage_box.add_child(piano)
		piano.custom_minimum_size = Vector2(280, 178 if _is_mobile_view() else 215)
		piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 12)
		row.add_theme_constant_override("v_separation", 10)
		_stage_box.add_child(row)

		var check_b := Button.new()
		check_b.text = "PLAY CHORD & NEXT"
		check_b.custom_minimum_size = Vector2(210, 48)
		UITheme.style_button(check_b, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
		check_b.pressed.connect(func():
			if _answered_current:
				return
			var sym := str(_combo_chords[_combo_step])
			var target: Array = MusicTheory.PIANO_CHORDS[sym]["midis"]
			if _piano_matches_chord(piano.selected_midis, target):
				AudioEngine.play_chord(target, 1.3, "piano", 0.03)
				_advance_chord_combo(inst_id)
			else:
				AudioEngine.play_sfx_wrong()
				_mascot.set_mood("oops")
				_hint_lbl.text = "Try %s: %s" % [sym, str(MusicTheory.PIANO_CHORDS[sym]["hint"])]
				_hint_lbl.visible = true
		)
		row.add_child(check_b)


func _advance_chord_combo(inst_id: String) -> void:
	# Color completed pill green
	if _combo_step < _combo_pills.size():
		var sb := _combo_pills[_combo_step].get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.bg_color = UITheme.GREEN
	_combo_step += 1
	AudioEngine.play_sfx_tap()
	_mascot.set_mood("happy")

	if _combo_step >= _combo_chords.size():
		_combo_metro_on = false
		_handle_answer(true, "Smooth chord combination! You nailed %s!" % " -> ".join(_combo_chords))
		return

	var next_sym := str(_combo_chords[_combo_step])
	var sb2 := _combo_pills[_combo_step].get_theme_stylebox("panel") as StyleBoxFlat
	if sb2 != null:
		sb2.bg_color = UITheme.BLUE
	(_combo_pills[_combo_step].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE)

	if inst_id == MusicTheory.INSTRUMENT_GUITAR and _active_guitar != null:
		_active_guitar.load_chord_diagram(next_sym, true)
		if AppState.get_hide_visual_cues():
			_active_guitar.guide_frets.clear()
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE and _active_ukulele != null:
		_active_ukulele.load_chord_diagram(next_sym, true)
		if AppState.get_hide_visual_cues():
			_active_ukulele.guide_frets.clear()
	elif _active_piano != null:
		_active_piano.reset_state()
		if not AppState.get_hide_visual_cues():
			_active_piano.set_guides(MusicTheory.PIANO_CHORDS[next_sym]["midis"])


# --- NEW: Major & Minor Scale Play Exercise (Piano & Guitar) ---

func _mount_scale_play(ex: Dictionary) -> void:
	var inst_id: String = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_PIANO))
	var hide_cues: bool = AppState.get_hide_visual_cues()
	_scale_notes.clear()
	for m in ex.get("target_midis", []):
		_scale_notes.append(int(m))
	_scale_step = 0

	var lo_m: int = _scale_notes[0]
	var hi_m: int = _scale_notes[0]
	for nm in _scale_notes:
		lo_m = mini(lo_m, nm)
		hi_m = maxi(hi_m, nm)
	var is_multi_oct: bool = (hi_m - lo_m) > 12
	var sc_clef := "treble"
	if lo_m < 60 and hi_m >= 62:
		sc_clef = "grand"
	elif hi_m < 60:
		sc_clef = "bass"

	var staff := StaffWidget.new()
	staff.color_notes = _should_color_staff(ex)
	staff.show_notes(_scale_notes.slice(0, mini(16, _scale_notes.size())), sc_clef)
	_stage_box.add_child(staff)
	staff.custom_minimum_size = Vector2(240, 174 if sc_clef == "grand" else (136 if hide_cues else 124))
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var pills_row := HFlowContainer.new()
	pills_row.alignment = FlowContainer.ALIGNMENT_CENTER
	pills_row.add_theme_constant_override("h_separation", 6)
	pills_row.add_theme_constant_override("v_separation", 6)
	_stage_box.add_child(pills_row)

	_scale_pills.clear()
	for i in range(_scale_notes.size()):
		var lbl := str(i + 1) if hide_cues else (MusicTheory.midi_to_full_name(_scale_notes[i]) if is_multi_oct else MusicTheory.midi_to_note_name(_scale_notes[i]))
		var pill := UITheme.make_pill(lbl, UITheme.BLUE if i == 0 else Color("#DCE4F0"), Color.WHITE if i == 0 else UITheme.TEXT_DARK, 13 if is_multi_oct else 14)
		_scale_pills.append(pill)
		pills_row.add_child(pill)

	if hide_cues:
		if MusicTheory.uses_thin_pitch_bar(inst_id):
			var meter := PitchMeterWidget.new()
			meter.instrument_id = inst_id
			meter.tolerance_cents = 32.0
			meter.set_target_midi(_scale_notes[0], inst_id)
			_active_pitch_meter = meter
			_stage_box.add_child(meter)
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(220, 44)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stage_box.add_child(UITheme.make_label(
			"Sight-Reading Mode: Visual instrument hidden! Read the scale on the staff & play your real instrument (Mic) or PC keys!",
			13, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER
		))
		_attach_tone_coach_pill(_stage_box)
		_sight_read_mic_target = _scale_notes[0]
		_sight_read_mic_hold = 0.0
		_sight_read_mode_kind = "scale_play"
		MicPitchEngine.start_listening()

	var sf: int = int(ex.get("start_fret", 1))
	var nf: int = int(ex.get("num_frets", 4))

	if inst_id == MusicTheory.INSTRUMENT_GUITAR:
		var gf := GuitarFretboardWidget.new()
		gf.mode = "free_play"
		gf.set_fret_window(sf, nf)
		gf.visible = not hide_cues
		gf.chord_title = "Tap fret for: %s" % MusicTheory.midi_to_full_name(_scale_notes[0])
		_active_guitar = gf
		_stage_box.add_child(gf)
		gf.custom_minimum_size = Vector2(240, 275 if nf > 4 else 240)
		gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gf.string_fret_tapped.connect(func(_s: int, _f: int, midi: int):
			if _answered_current:
				return
			var expected := _scale_notes[_scale_step]
			if midi == expected or ((not is_multi_oct) and posmod(midi, 12) == posmod(expected, 12)):
				_advance_scale_step(inst_id)
		)
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
		var uf := UkuleleFretboardWidget.new()
		uf.mode = "free_play"
		uf.set_fret_window(sf, nf)
		uf.visible = not hide_cues
		uf.chord_title = "Tap Ukulele fret for: %s" % MusicTheory.midi_to_full_name(_scale_notes[0])
		_active_ukulele = uf
		_stage_box.add_child(uf)
		uf.custom_minimum_size = Vector2(220, 275 if nf > 4 else 240)
		uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uf.string_fret_tapped.connect(func(_s: int, _f: int, midi: int):
			if _answered_current:
				return
			var expected := _scale_notes[_scale_step]
			if midi == expected or ((not is_multi_oct) and posmod(midi, 12) == posmod(expected, 12)):
				_advance_scale_step(inst_id)
		)
	else:
		var p_start: int = int(ex.get("piano_start_midi", 60))
		var p_end: int = int(ex.get("piano_end_midi", 76))
		var cue_st: int = AppState.get_cue_stage()
		var piano := PianoWidget.new()
		piano.visible = not hide_cues
		piano.set_range(p_start, p_end)
		piano.color_keys = AppState.should_use_color_notes()
		piano.show_labels = (cue_st == AppState.CUE_STAGE_GUIDED)
		piano.keyboard_input_enabled = true
		if cue_st == AppState.CUE_STAGE_GUIDED:
			piano.set_guides([_scale_notes[0]])
		_active_piano = piano
		_stage_box.add_child(piano)
		piano.custom_minimum_size = Vector2(280, 175 if _is_mobile_view() else 210)
		piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piano.note_pressed.connect(func(midi: int):
			if _answered_current:
				return
			var expected := _scale_notes[_scale_step]
			var ok := (midi == expected) or ((not is_multi_oct) and posmod(midi, 12) == posmod(expected, 12))
			if ok:
				_advance_scale_step(inst_id)
			else:
				piano.highlight_wrong = [midi]
				piano.queue_redraw()
				AudioEngine.play_sfx_wrong()
		)


func _advance_scale_step(inst_id: String) -> void:
	if _scale_step < _scale_pills.size():
		var sb := _scale_pills[_scale_step].get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.bg_color = UITheme.GREEN
	_scale_step += 1
	if _scale_step >= _scale_notes.size():
		_handle_answer(true, "Fantastic scale! Every note played cleanly in order!")
		return

	var next_m := _scale_notes[_scale_step]
	_sight_read_mic_target = next_m
	_sight_read_mic_hold = 0.0
	if _active_pitch_meter != null:
		_active_pitch_meter.set_target_midi(next_m, inst_id)
	var sb2 := _scale_pills[_scale_step].get_theme_stylebox("panel") as StyleBoxFlat
	if sb2 != null:
		sb2.bg_color = UITheme.BLUE
	(_scale_pills[_scale_step].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE)
	if inst_id == MusicTheory.INSTRUMENT_GUITAR and _active_guitar != null:
		_active_guitar.chord_title = "Tap fret for: %s" % MusicTheory.midi_to_full_name(next_m)
		_active_guitar.queue_redraw()
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE and _active_ukulele != null:
		_active_ukulele.chord_title = "Tap Ukulele fret for: %s" % MusicTheory.midi_to_full_name(next_m)
		_active_ukulele.queue_redraw()
	elif _active_piano != null:
		_active_piano.highlight_wrong.clear()
		if not AppState.get_hide_visual_cues():
			_active_piano.set_guides([next_m])


# --- NEW: Violin & Cello Intonation + Optional Metronome Teacher Play-Along! ---

func _mount_bowed_play_along(ex: Dictionary) -> void:
	_bowed_active = true
	_bowed_instrument = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_VIOLIN))
	_bowed_notes.clear()
	_bowed_note_stats.clear()
	for m in ex.get("target_midis", []):
		_bowed_notes.append(int(m))
		_bowed_note_stats.append({"hits": 0, "samples": 0, "sum_cents": 0.0})
	_bowed_step = 0
	_bowed_hold = 0.0
	_bowed_metronome_on = bool(ex.get("metronome_default", false))
	_bowed_bpm = float(ex.get("bpm", 72))
	_bowed_metro_running = false
	_bowed_metro_beat = -4.0
	_bowed_last_tick = -99

	# Note Sequence Strip + Metronome Controls
	var ctrl_row := HFlowContainer.new()
	ctrl_row.alignment = FlowContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	_stage_box.add_child(ctrl_row)

	var mode_btn := Button.new()
	mode_btn.text = "Metronome: ON (%d BPM)" % int(_bowed_bpm) if _bowed_metronome_on else "Mode: Wait for Pitch"
	mode_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(mode_btn, UITheme.ORANGE if _bowed_metronome_on else UITheme.BLUE, UITheme.ORANGE_SHADOW if _bowed_metronome_on else UITheme.BLUE_SHADOW, Color.WHITE, 14)
	ctrl_row.add_child(mode_btn)

	_bowed_metro_start_btn = Button.new()
	_bowed_metro_start_btn.text = "START METRONOME"
	_bowed_metro_start_btn.custom_minimum_size = Vector2(0, 44)
	_bowed_metro_start_btn.visible = _bowed_metronome_on
	UITheme.style_button(_bowed_metro_start_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_bowed_metro_start_btn.pressed.connect(_start_bowed_metronome)
	ctrl_row.add_child(_bowed_metro_start_btn)

	var slow_btn := Button.new()
	slow_btn.text = "-10 BPM"
	slow_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_outline_button(slow_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	slow_btn.pressed.connect(func():
		_bowed_bpm = maxf(48.0, _bowed_bpm - 10.0)
		if _bowed_metronome_on:
			mode_btn.text = "Metronome: ON (%d BPM)" % int(_bowed_bpm)
	)
	ctrl_row.add_child(slow_btn)

	var fast_btn := Button.new()
	fast_btn.text = "+10 BPM"
	fast_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_outline_button(fast_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	fast_btn.pressed.connect(func():
		_bowed_bpm = minf(120.0, _bowed_bpm + 10.0)
		if _bowed_metronome_on:
			mode_btn.text = "Metronome: ON (%d BPM)" % int(_bowed_bpm)
	)
	ctrl_row.add_child(fast_btn)

	mode_btn.pressed.connect(func():
		_bowed_metronome_on = not _bowed_metronome_on
		_bowed_metro_running = false
		_bowed_metro_start_btn.visible = _bowed_metronome_on
		if _bowed_metronome_on:
			mode_btn.text = "Metronome: ON (%d BPM)" % int(_bowed_bpm)
			UITheme.style_button(mode_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
			_bowed_metro_lbl.text = "Press START METRONOME for a 4-beat count-in, then play each note in time!"
		else:
			mode_btn.text = "Mode: Wait for Pitch"
			UITheme.style_button(mode_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
			_bowed_metro_lbl.text = "Practice Mode: Play each note cleanly in tune at your own pace!"
	)

	_bowed_metro_lbl = UITheme.make_label(
		"Press START METRONOME for a 4-beat count-in, or play at your own pace!" if _bowed_metronome_on else "Practice Mode: Play each note cleanly in tune (green zone) — or tap the fingerboard in Quiet Mode!",
		14, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	_stage_box.add_child(_bowed_metro_lbl)

	# Note pills
	var hide_bowed_cues := AppState.get_hide_visual_cues()
	var np_row := HFlowContainer.new()
	np_row.alignment = FlowContainer.ALIGNMENT_CENTER
	np_row.add_theme_constant_override("h_separation", 6)
	np_row.add_theme_constant_override("v_separation", 6)
	_stage_box.add_child(np_row)
	_bowed_pills.clear()
	for i in range(_bowed_notes.size()):
		var ntxt := ("#%d" % (i + 1)) if hide_bowed_cues else MusicTheory.midi_to_full_name(_bowed_notes[i])
		var pill := UITheme.make_pill(ntxt, UITheme.RED if i == 0 else Color("#DCE4F0"), Color.WHITE if i == 0 else UITheme.TEXT_DARK, 13)
		_bowed_pills.append(pill)
		np_row.add_child(pill)

	# Responsive split: side-by-side on tablet/desktop, cleanly stacked on mobile (<720px)!
	var split := BoxContainer.new()
	split.vertical = (_effective_width() < 720.0)
	split.add_theme_constant_override("separation", 14)
	_stage_box.add_child(split)
	_responsive_splits.append(split)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 1.15
	left_v.add_theme_constant_override("separation", 10)
	split.add_child(left_v)

	_bowed_staff = StaffWidget.new()
	_bowed_staff.color_notes = _should_color_staff(ex)
	_bowed_staff.show_notes([_bowed_notes[0]], str(ex.get("clef", "treble")))
	left_v.add_child(_bowed_staff)
	_bowed_staff.custom_minimum_size = Vector2(220, 172 if hide_bowed_cues else 160)
	_bowed_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Variable string instruments: Staff notation + sleek THIN pitch bar!
	_bowed_meter = PitchMeterWidget.new()
	_bowed_meter.instrument_id = _bowed_instrument
	_bowed_meter.tolerance_cents = 22.0
	_bowed_meter.set_target_midi(_bowed_notes[0], _bowed_instrument)
	left_v.add_child(_bowed_meter)
	_bowed_meter.set_thin_mode(true)
	_bowed_meter.custom_minimum_size = Vector2(220, 44)
	_bowed_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attach_tone_coach_pill(left_v)

	_bowed_board = BowedStringWidget.new()
	_bowed_board.set_instrument(_bowed_instrument)
	_bowed_board.set_target_note(_bowed_notes[0])
	_bowed_board.visible = not hide_bowed_cues
	_bowed_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bowed_board.size_flags_stretch_ratio = 0.90
	_bowed_board.note_tapped.connect(func(midi: int):
		# Quiet-room tap fallback on the fingerboard itself!
		if _answered_current or not _bowed_active:
			return
		if _bowed_step < _bowed_notes.size() and midi == _bowed_notes[_bowed_step]:
			_bowed_note_stats[_bowed_step]["hits"] = 5
			_bowed_note_stats[_bowed_step]["samples"] = 5
			_advance_bowed_note()
	)
	split.add_child(_bowed_board)
	_bowed_board.custom_minimum_size = Vector2(220, 268)

	MicPitchEngine.start_listening()


func _start_bowed_metronome() -> void:
	_bowed_step = 0
	_bowed_hold = 0.0
	_bowed_metro_beat = -4.0
	_bowed_last_tick = -99
	for st in _bowed_note_stats:
		st["hits"] = 0
		st["samples"] = 0
		st["sum_cents"] = 0.0
	_bowed_metro_running = true
	_sync_bowed_visuals()


func _sync_bowed_visuals() -> void:
	if _bowed_step >= _bowed_notes.size():
		return
	var target := _bowed_notes[_bowed_step]
	for i in range(_bowed_pills.size()):
		var sb := _bowed_pills[i].get_theme_stylebox("panel") as StyleBoxFlat
		var lbl := _bowed_pills[i].get_child(0) as Label
		if sb != null:
			if i < _bowed_step:
				sb.bg_color = UITheme.GREEN
				lbl.add_theme_color_override("font_color", Color.WHITE)
			elif i == _bowed_step:
				sb.bg_color = UITheme.RED if _bowed_instrument == MusicTheory.INSTRUMENT_VIOLIN else UITheme.PURPLE
				lbl.add_theme_color_override("font_color", Color.WHITE)
			else:
				sb.bg_color = Color("#DCE4F0")
				lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	if _bowed_staff != null:
		_bowed_staff.show_notes([target], "bass" if _bowed_instrument == MusicTheory.INSTRUMENT_CELLO else "treble")
	if _bowed_board != null:
		_bowed_board.set_target_note(target)
	if _bowed_meter != null:
		_bowed_meter.set_target_midi(target, _bowed_instrument)


func _advance_bowed_note() -> void:
	_bowed_step += 1
	_bowed_hold = 0.0
	AudioEngine.play_sfx_tap()
	if _bowed_step >= _bowed_notes.size():
		_finish_bowed_play_along()
	else:
		_sync_bowed_visuals()


func _finish_bowed_play_along() -> void:
	_bowed_active = false
	_bowed_metro_running = false
	MicPitchEngine.stop_listening()

	# Build a genuine teacher-like intonation report!
	var good_notes := 0
	var tips: Array[String] = []
	for i in range(_bowed_notes.size()):
		var st: Dictionary = _bowed_note_stats[i]
		var samples := int(st["samples"])
		var hits := int(st["hits"])
		var ratio := float(hits) / maxf(1.0, float(samples))
		if samples == 0:
			tips.append("%s (missed)" % MusicTheory.midi_to_full_name(_bowed_notes[i]))
		elif ratio >= 0.45:
			good_notes += 1
		else:
			var avg_c := float(st["sum_cents"]) / float(samples)
			var dir := "sharp (+%dc — slide finger slightly back)" % int(round(avg_c)) if avg_c > 0.0 else "flat (%dc — roll finger slightly forward)" % int(round(avg_c))
			if tips.size() < 2:
				tips.append("%s tended %s" % [MusicTheory.midi_to_full_name(_bowed_notes[i]), dir])

	var passed := good_notes >= maxi(1, int(ceil(float(_bowed_notes.size()) * 0.6)))
	var report := "Teacher Report: %d/%d notes cleanly in tune!" % [good_notes, _bowed_notes.size()]
	if tips.is_empty():
		report += " Beautiful steady intonation and tone!"
	else:
		report += " Practice focus: " + "; ".join(tips)
	_handle_answer(passed, report)


func _mount_rhythm_tap(ex: Dictionary) -> void:
	var pad := RhythmPadWidget.new()
	_stage_box.add_child(pad)
	pad.configure(float(ex.get("bpm", 84)), ex.get("beats", [0.0, 1.0, 2.0, 3.0]), float(ex.get("total_beats", 4.0)))
	pad.pattern_finished.connect(func(passed: bool, hits: int, total: int):
		if _answered_current:
			return
		if passed:
			_handle_answer(true, "Great groove! You nailed %d / %d beats!" % [hits, total])
		else:
			_handle_answer(false, "You hit %d / %d beats — steady rhythm comes with practice!" % [hits, total])
	)


func _mount_compose_melody(ex: Dictionary) -> void:
	var cid: String = str(ex.get("challenge_id", "happy"))
	var comp := MelodyComposerWidget.new()
	_stage_box.add_child(comp)
	comp.configure_challenge(cid, false, false)
	comp.composition_evaluated.connect(func(res: Dictionary):
		if _answered_current:
			return
		if bool(res.get("passed", false)):
			_handle_answer(true, "%s %s" % [str(res["headline"]), str(res["feedback"])])
		else:
			AudioEngine.play_sfx_wrong()
			_mascot.set_mood("thinking")
			_hint_lbl.text = "%s — %s" % [str(res["headline"]), str(res["feedback"])]
			_hint_lbl.visible = true
	)


func _mount_mic_pitch(ex: Dictionary, is_melody: bool) -> void:
	var targets: Array = ex.get("target_midis", [int(ex.get("target_midi", 60))]) if is_melody else [int(ex.get("target_midi", 60))]
	var hold_sec: float = float(ex.get("hold_per_note", 0.55) if is_melody else ex.get("hold_seconds", 0.72))
	var nmode := MusicTheory.get_notation_mode(_instrument_id)
	var clef := "bass" if _instrument_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if (_instrument_id == MusicTheory.INSTRUMENT_PIANO and int(targets[0]) < 60) else "treble")

	var staff_ref: StaffWidget = null
	if nmode != MusicTheory.NOTATION_PITCH_BAR_ONLY:
		# Set-pitch & variable string instruments read real musical notation!
		staff_ref = StaffWidget.new()
		staff_ref.color_notes = _should_color_staff(ex)
		staff_ref.show_notes(targets, clef)
		_stage_box.add_child(staff_ref)
		staff_ref.custom_minimum_size = Vector2(240, 174 if clef == "grand" else 150)
		staff_ref.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var lane := VocalPitchLaneWidget.new()
	# Only Singing shows the scrolling vocal pitch bar; other instruments use it headless for hold-lock!
	lane.visible = (nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	lane.configure_targets(targets, hold_sec, false)
	lane.target_note_locked.connect(func(step_idx: int):
		if step_idx + 1 < targets.size():
			var next_m := int(targets[step_idx + 1])
			if _active_pitch_meter != null:
				_active_pitch_meter.set_target_midi(next_m, _instrument_id)
			if staff_ref != null:
				staff_ref.show_notes(targets.slice(step_idx + 1), clef)
	)
	lane.all_targets_completed.connect(func():
		if _answered_current:
			return
		MicPitchEngine.stop_listening()
		_handle_answer(true, "Pitch Nailed! Your voice/instrument matched right on target!")
	)
	_active_vocal_lane = lane
	_stage_box.add_child(lane)
	lane.custom_minimum_size = Vector2(260, 195)
	lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		# Singing: Precision Pitch Meter displaying target note & solfege!
		var meter := PitchMeterWidget.new()
		meter.instrument_id = _instrument_id
		meter.tolerance_cents = 30.0
		meter.set_target_midi(int(targets[0]), _instrument_id)
		_active_pitch_meter = meter
		_stage_box.add_child(meter)
		meter.custom_minimum_size = Vector2(240, 126)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		# Variable strings (Violin/Cello): Staff notes above + sleek THIN pitch bar!
		var meter := PitchMeterWidget.new()
		meter.instrument_id = _instrument_id
		meter.tolerance_cents = 26.0
		meter.set_target_midi(int(targets[0]), _instrument_id)
		_active_pitch_meter = meter
		_stage_box.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(240, 44)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		# Set-pitch instruments: Staff notation only (no pitch bar!) — subtle mic prompt
		_stage_box.add_child(UITheme.make_label(
			"Play %s on your %s (Mic listening) or use the Quiet Room keys below!" % [
				MusicTheory.midi_to_full_name(int(targets[0])),
				InstrumentRegistry.get_module(_instrument_id).get_display_name()
			],
			13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER
		))

	_attach_tone_coach_pill(_stage_box)
	MicPitchEngine.start_listening()

	# Learner/Quiet-Room 1-tap Piano Fallback toggle!
	var fallback_wrap := VBoxContainer.new()
	fallback_wrap.add_theme_constant_override("separation", 8)
	_stage_box.add_child(fallback_wrap)

	var toggle_btn := Button.new()
	toggle_btn.text = "No Mic / Quiet Room? Tap Piano Keys Instead"
	toggle_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toggle_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_outline_button(toggle_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 14)
	fallback_wrap.add_child(toggle_btn)

	var fallback_piano := PianoWidget.new()
	fallback_piano.visible = false
	fallback_piano.color_keys = AppState.get_color_keys_enabled()
	fallback_piano.keyboard_input_enabled = true
	var lo := int(targets[0])
	for m in targets:
		lo = mini(lo, int(m))
	fallback_piano.start_midi = clampi(lo - 2, 48, 60)
	fallback_piano.end_midi = fallback_piano.start_midi + 16
	fallback_piano.set_guides([int(targets[0])])
	fallback_wrap.add_child(fallback_piano)
	fallback_piano.custom_minimum_size = Vector2(280, 155)
	fallback_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	toggle_btn.pressed.connect(func():
		_using_piano_fallback = not _using_piano_fallback
		fallback_piano.visible = _using_piano_fallback
		if _using_piano_fallback:
			MicPitchEngine.stop_listening()
			if _active_tone_pill != null:
				_active_tone_pill.reset()
			toggle_btn.text = "Switch Back to Live Microphone"
		else:
			if _active_tone_pill != null:
				_active_tone_pill.reset()
			MicPitchEngine.start_listening()
			toggle_btn.text = "No Mic / Quiet Room? Tap Piano Keys Instead"
	)

	fallback_piano.note_pressed.connect(func(midi: int):
		if _answered_current or not _using_piano_fallback:
			return
		var expected := int(targets[_fallback_melody_step])
		if posmod(midi, 12) == posmod(expected, 12):
			_fallback_melody_step += 1
			lane.current_step = _fallback_melody_step
			lane.queue_redraw()
			if _fallback_melody_step >= targets.size():
				_handle_answer(true, "Awesome pitch match!")
			else:
				fallback_piano.set_guides([int(targets[_fallback_melody_step])])
		else:
			_handle_answer(false, "Close! Look for %s (%s) on the keys!" % [MusicTheory.midi_to_full_name(expected), MusicTheory.midi_to_solfege(expected)])
	)


func _process(delta: float) -> void:
	# Optional metronome click for Chord Combinations
	if _combo_metro_on and not _answered_current and is_visible_in_tree():
		_combo_metro_accum += delta
		var beat_sec := 60.0 / maxf(40.0, _combo_metro_bpm)
		if _combo_metro_accum >= beat_sec:
			_combo_metro_accum -= beat_sec
			AudioEngine.play_click(_combo_metro_beat_idx % 4 == 0)
			_combo_metro_beat_idx += 1

	# Optional Metronome Play-Along loop for Violin & Cello
	if _bowed_active and _bowed_metro_running and not _answered_current:
		var beats_per_sec := _bowed_bpm / 60.0
		_bowed_metro_beat += delta * beats_per_sec
		var tick := int(floor(_bowed_metro_beat))
		if tick > _bowed_last_tick:
			_bowed_last_tick = tick
			AudioEngine.play_click(posmod(tick, 4) == 0)
			if tick < 0:
				_bowed_metro_lbl.text = "Metronome Count-In: %d..." % (tick + 5)
			else:
				# 2 beats per note so learners have plenty of bow time to settle into tune!
				var note_idx := int(tick / 2)
				if note_idx >= _bowed_notes.size():
					_finish_bowed_play_along()
				else:
					if note_idx != _bowed_step:
						_bowed_step = note_idx
						_sync_bowed_visuals()
					_bowed_metro_lbl.text = "Play %s (Beat %d) — keep the needle in the green!" % [
						MusicTheory.midi_to_full_name(_bowed_notes[_bowed_step]),
						(tick % 2) + 1
					]


func _on_mic_pitch(info: Dictionary) -> void:
	if _answered_current or _showing_teach_card:
		return

	if _phrase_active and _phrase_step < _phrase_notes.size() and MusicTheory.get_notation_mode(_phrase_instrument) != MusicTheory.NOTATION_PITCH_BAR_ONLY:
		if _active_pitch_meter != null:
			_active_pitch_meter.feed_pitch(info)
		if _phrase_bowed != null:
			_phrase_bowed.feed_live_pitch(info)
		if _active_tone_pill != null:
			_active_tone_pill.feed_pitch(_phrase_instrument, _phrase_notes[_phrase_step], info)
		if bool(info.get("detected", false)):
			var p_target: int = _phrase_notes[_phrase_step]
			var p_midi_f: float = float(info.get("midi_float", -1.0))
			var p_tol: float = 28.0 if MusicTheory.uses_thin_pitch_bar(_phrase_instrument) else 38.0
			var p_oct_eq: bool = (not _phrase_exact_octave) and (not MusicTheory.uses_thin_pitch_bar(_phrase_instrument))
			if MusicTheory.pitch_matches_target(p_midi_f, p_target, p_tol, p_oct_eq):
				_phrase_mic_hold += 0.05
				if _phrase_mic_hold >= 0.32:
					_phrase_mic_hold = 0.0
					_on_phrase_note_input(p_target, "mic")
			else:
				_phrase_mic_hold = maxf(0.0, _phrase_mic_hold - 0.02)
		return

	if _bowed_active and _bowed_step < _bowed_notes.size():
		if _bowed_meter != null:
			_bowed_meter.feed_pitch(info)
		if _bowed_board != null:
			_bowed_board.feed_live_pitch(info)
		if _active_tone_pill != null:
			_active_tone_pill.feed_pitch(_bowed_instrument, _bowed_notes[_bowed_step], info)
		var detected := bool(info.get("detected", false))
		if detected:
			var target := _bowed_notes[_bowed_step]
			var midi_f := float(info.get("midi_float", -1.0))
			var cents := MusicTheory.signed_cents_error(midi_f, target)
			var in_tune := absf(cents) <= 28.0
			if not _bowed_metronome_on or (_bowed_metro_running and _bowed_metro_beat >= 0.0):
				var st: Dictionary = _bowed_note_stats[_bowed_step]
				st["samples"] = int(st["samples"]) + 1
				st["sum_cents"] = float(st["sum_cents"]) + cents
				if in_tune:
					st["hits"] = int(st["hits"]) + 1

			# In Wait-For-Pitch mode, holding in tune advances to next note!
			if not _bowed_metronome_on:
				if in_tune:
					_bowed_hold += 0.05
					if _bowed_hold >= 0.55:
						_advance_bowed_note()
				else:
					_bowed_hold = maxf(0.0, _bowed_hold - 0.02)
		return

	if _wb_active and _wb_step < _wb_notes.size():
		if _wb_meter != null:
			_wb_meter.feed_pitch(info)
		if _active_tone_pill != null:
			_active_tone_pill.feed_pitch(_wb_instrument, _wb_notes[_wb_step], info)
		if bool(info.get("detected", false)):
			var target := _wb_notes[_wb_step]
			var midi_f := float(info.get("midi_float", -1.0))
			if MusicTheory.pitch_matches_target(midi_f, target, 34.0, false):
				_wb_hold += 0.05
				if _wb_hold >= 0.45:
					_advance_wb_note()
			else:
				_wb_hold = maxf(0.0, _wb_hold - 0.02)
		return

	if _active_pitch_meter != null and not _using_piano_fallback:
		_active_pitch_meter.feed_pitch(info)
	if _active_vocal_lane != null and not _using_piano_fallback:
		_active_vocal_lane.feed_pitch(info, 0.05)

	if _active_tone_pill != null and not _using_piano_fallback:
		if _active_vocal_lane != null:
			var mic_target := -1
			if _active_vocal_lane.current_step < _active_vocal_lane.target_midis.size():
				mic_target = _active_vocal_lane.target_midis[_active_vocal_lane.current_step]
			elif _active_pitch_meter != null:
				mic_target = _active_pitch_meter.target_midi
			_active_tone_pill.feed_pitch(_instrument_id, mic_target, info)
		elif _sight_read_mic_target >= 0 and not _sight_read_mode_kind.is_empty():
			_active_tone_pill.feed_pitch(_instrument_id, _sight_read_mic_target, info)

	# Sight-Reading Mode mic input when on-screen keyboard/fretboard is hidden!
	if _sight_read_mic_target >= 0 and not _sight_read_mode_kind.is_empty():
		if bool(info.get("detected", false)):
			var midi_f: float = float(info.get("midi_float", -1.0))
			if MusicTheory.pitch_matches_target(midi_f, _sight_read_mic_target, 38.0, true):
				_sight_read_mic_hold += 0.05
				if _sight_read_mic_hold >= 0.35:
					_sight_read_mic_hold = 0.0
					if _sight_read_mode_kind == "piano_find":
						var tm := _sight_read_mic_target
						_sight_read_mic_target = -1
						_handle_answer(true, "Sight-reading mastery! You played %s right from the staff!" % MusicTheory.midi_to_full_name(tm))
					elif _sight_read_mode_kind == "scale_play":
						_advance_scale_step(_instrument_id)
			else:
				_sight_read_mic_hold = maxf(0.0, _sight_read_mic_hold - 0.02)


func _mount_wind_brass_play(ex: Dictionary) -> void:
	_wb_active = true
	_wb_instrument = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_FLUTE))
	var interactive_valves: bool = bool(ex.get("interactive_valves", false))
	var hide_cues: bool = AppState.get_hide_visual_cues()
	_wb_notes.clear()
	for m in ex.get("target_midis", []):
		_wb_notes.append(int(m))
	_wb_step = 0
	_wb_hold = 0.0

	var np_row := HFlowContainer.new()
	np_row.alignment = FlowContainer.ALIGNMENT_CENTER
	np_row.add_theme_constant_override("h_separation", 6)
	np_row.add_theme_constant_override("v_separation", 6)
	_stage_box.add_child(np_row)
	_wb_pills.clear()
	for i in range(_wb_notes.size()):
		var txt := ("#%d" % (i + 1)) if hide_cues else MusicTheory.midi_to_full_name(_wb_notes[i])
		var pill := UITheme.make_pill(txt, UITheme.BLUE if i == 0 else Color("#DCE4F0"), Color.WHITE if i == 0 else UITheme.TEXT_DARK, 13)
		_wb_pills.append(pill)
		np_row.add_child(pill)

	_wb_staff = StaffWidget.new()
	_wb_staff.color_notes = _should_color_staff(ex)
	_wb_staff.show_notes([_wb_notes[0]], "treble")
	_stage_box.add_child(_wb_staff)
	_wb_staff.custom_minimum_size = Vector2(240, 140 if hide_cues else 124)
	_wb_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Calm 1-line ToneCoachPill (auto-hides until breath/overblow/lip-partial feedback fires; NOT a pitch bar!)
	_attach_tone_coach_pill(_stage_box)

	if _wb_instrument == MusicTheory.INSTRUMENT_TRUMPET:
		_wb_trumpet = TrumpetValveWidget.new()
		_wb_trumpet.mode = "interactive" if (interactive_valves and not hide_cues) else "diagram"
		_wb_trumpet.show_guide = not hide_cues
		_wb_trumpet.set_target_note(_wb_notes[0], not interactive_valves)
		_wb_trumpet.visible = not hide_cues
		_wb_trumpet.note_blown.connect(func(_m: int, _v: Array):
			if _answered_current or not _wb_active:
				return
			if _wb_trumpet.mode == "interactive":
				if _wb_trumpet.matches_target():
					_advance_wb_note()
				else:
					AudioEngine.play_sfx_wrong()
					_mascot.set_mood("oops")
					_hint_lbl.text = "Check the brass valve combo: %s!" % str(MusicTheory.trumpet_valves(_wb_notes[_wb_step])["combo"])
					_hint_lbl.visible = true
			else:
				_advance_wb_note()
		)
		_stage_box.add_child(_wb_trumpet)
		_wb_trumpet.custom_minimum_size = Vector2(260, 174)
		_wb_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		if interactive_valves and not hide_cues:
			var blow_wrap := HFlowContainer.new()
			blow_wrap.alignment = FlowContainer.ALIGNMENT_CENTER
			_stage_box.add_child(blow_wrap)
			var blow_btn := Button.new()
			blow_btn.text = "BLOW TRUMPET & CHECK"
			blow_btn.custom_minimum_size = Vector2(230, 48)
			UITheme.style_button(blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
			blow_btn.pressed.connect(func(): _wb_trumpet.blow_current())
			blow_wrap.add_child(blow_btn)
	else:
		_wb_wind = WindFingeringWidget.new()
		_wb_wind.set_instrument(_wb_instrument)
		_wb_wind.show_fingering = not hide_cues
		_wb_wind.set_target_note(_wb_notes[0])
		_wb_wind.visible = not hide_cues
		_wb_wind.note_played.connect(func(_m: int):
			if _answered_current or not _wb_active:
				return
			_advance_wb_note()
		)
		_stage_box.add_child(_wb_wind)
		_wb_wind.custom_minimum_size = Vector2(260, 160)
		_wb_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Set-pitch winds & brass read standard Staff notation above (no pitch bar!) while mic listens in the background.
	_wb_meter = null
	MicPitchEngine.start_listening()


func _advance_wb_note() -> void:
	if _wb_step < _wb_pills.size():
		var sb := _wb_pills[_wb_step].get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.bg_color = UITheme.GREEN
	_wb_step += 1
	_wb_hold = 0.0
	AudioEngine.play_sfx_tap()
	if _wb_step >= _wb_notes.size():
		_wb_active = false
		MicPitchEngine.stop_listening()
		_handle_answer(true, "Superb tone & fingering! You played all %d notes cleanly!" % _wb_notes.size())
		return
	var next_m := _wb_notes[_wb_step]
	var sb2 := _wb_pills[_wb_step].get_theme_stylebox("panel") as StyleBoxFlat
	if sb2 != null:
		sb2.bg_color = UITheme.BLUE
	(_wb_pills[_wb_step].get_child(0) as Label).add_theme_color_override("font_color", Color.WHITE)
	if _wb_staff != null:
		_wb_staff.show_notes([next_m], "treble")
	if _wb_wind != null:
		_wb_wind.set_target_note(next_m)
	if _wb_trumpet != null:
		_wb_trumpet.set_target_note(next_m, _wb_trumpet.mode != "interactive")
	if _wb_meter != null:
		_wb_meter.set_target_midi(next_m, _wb_instrument)


func _toggle_sight_reading_cues() -> void:
	var next_stage: int = (AppState.get_cue_stage() + 1) % 3
	AppState.set_cue_stage(next_stage)
	_refresh_sight_read_btn()
	if not _answered_current and not _showing_teach_card and _ex_index < _exercises.size():
		_show_exercise()


func _refresh_sight_read_btn() -> void:
	if _sight_read_btn == null:
		return
	var stage: int = AppState.get_cue_stage()
	if stage == AppState.CUE_STAGE_SIGHT_READ:
		_sight_read_btn.text = "Sight-Read (Staff Only)"
		UITheme.style_button(_sight_read_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14, 14)
	elif stage == AppState.CUE_STAGE_BRIDGE:
		_sight_read_btn.text = "Cues: Bridge (Black Ink)"
		UITheme.style_soft_button(_sight_read_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14, 14)
	else:
		_sight_read_btn.text = "Cues: Guided"
		UITheme.style_soft_button(_sight_read_btn, UITheme.PURPLE.lerp(UITheme.BG_SURFACE, 0.86), UITheme.PURPLE_SHADOW, 14, 14)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _answered_current or _showing_teach_card or _summary_overlay.visible:
		return
	if _ex_index >= _exercises.size():
		return
	# When on-screen piano is visible, PianoWidget handles PC keys directly; only catch keys when hidden (Sight-Read mode!)
	if _active_piano != null and _active_piano.is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if PianoWidget.PC_KEY_MAP.has(kev.keycode):
			var midi: int = int(PianoWidget.PC_KEY_MAP[kev.keycode])
			var ex: Dictionary = _exercises[_ex_index]
			var ex_type: String = str(ex.get("type", ""))
			if ex_type == "staff_play_phrase" and _phrase_active:
				AudioEngine.play_note(midi, 0.65, str(ex.get("timbre", "piano")), 0.85)
				_on_phrase_note_input(midi, "key")
				get_viewport().set_input_as_handled()
			elif ex_type == "piano_find":
				AudioEngine.play_note(midi, 0.65, "piano", 0.85)
				_check_piano_find_midi(midi, ex)
				get_viewport().set_input_as_handled()
			elif ex_type == "scale_play" and _scale_step < _scale_notes.size():
				AudioEngine.play_note(midi, 0.65, str(ex.get("timbre", "piano")), 0.85)
				_handle_scale_midi_input(midi, ex)
				get_viewport().set_input_as_handled()


func _on_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not is_visible_in_tree() or _answered_current or _showing_teach_card or _summary_overlay.visible:
		return
	if _ex_index >= _exercises.size():
		return

	var ex: Dictionary = _exercises[_ex_index]
	var ex_type: String = str(ex.get("type", ""))
	var timbre: String = str(ex.get("timbre", "piano"))
	var vel_clamped: float = clampf(velocity, 0.35, 1.0)

	if _active_piano != null:
		_active_piano.flash_note(midi, 0.35)

	match ex_type:
		"piano_find":
			AudioEngine.play_note(midi, 0.7, "piano", vel_clamped)
			_check_piano_find_midi(midi, ex)
		"piano_chord_build":
			AudioEngine.play_note(midi, 0.7, "piano", vel_clamped)
			var active_midis: Array[int] = MidiInputEngine.get_active_midis()
			if _active_piano != null:
				_active_piano.set_selected(active_midis)
			var target_midis: Array = ex.get("target_midis", [])
			if _piano_matches_chord(active_midis, target_midis):
				var chord_sym: String = str(ex.get("chord_symbol", ""))
				AudioEngine.play_chord(target_midis, 1.4, "piano", 0.03)
				if _active_piano != null:
					_active_piano.highlight_correct.clear()
					for tm in target_midis:
						_active_piano.highlight_correct.append(int(tm))
					_active_piano.queue_redraw()
				_handle_answer(true, "Beautiful %s chord via MIDI! %s" % [chord_sym, str(ex.get("hint", ""))])
		"scale_play":
			AudioEngine.play_note(midi, 0.65, timbre, vel_clamped)
			_handle_scale_midi_input(midi, ex)
		"chord_progression":
			AudioEngine.play_note(midi, 0.65, timbre, vel_clamped)
			if _combo_step < _combo_chords.size():
				var inst_id: String = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_PIANO))
				var sym: String = str(_combo_chords[_combo_step])
				var active_midis: Array[int] = MidiInputEngine.get_active_midis()
				if _active_piano != null:
					_active_piano.set_selected(active_midis)
				var target_midis: Array = []
				if MusicTheory.PIANO_CHORDS.has(sym):
					target_midis = MusicTheory.PIANO_CHORDS[sym]["midis"]
				elif inst_id == MusicTheory.INSTRUMENT_GUITAR:
					target_midis = MusicTheory.guitar_chord_midis(sym)
				elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
					target_midis = MusicTheory.ukulele_chord_midis(sym)
				if not target_midis.is_empty() and _piano_matches_chord(active_midis, target_midis):
					AudioEngine.play_chord(target_midis, 1.3, timbre, 0.03)
					_advance_chord_combo(inst_id)
		"staff_play_phrase":
			if _phrase_active:
				AudioEngine.play_note(midi, 0.65, timbre, vel_clamped)
				_on_phrase_note_input(midi, "midi")


func _handle_scale_midi_input(midi: int, ex: Dictionary) -> void:
	if _answered_current or _scale_step >= _scale_notes.size():
		return
	var inst_id: String = str(ex.get("instrument_id", MusicTheory.INSTRUMENT_PIANO))
	var lo_m: int = _scale_notes[0]
	var hi_m: int = _scale_notes[0]
	for nm in _scale_notes:
		lo_m = mini(lo_m, nm)
		hi_m = maxi(hi_m, nm)
	var is_multi_oct: bool = (hi_m - lo_m) > 12
	var expected: int = _scale_notes[_scale_step]
	var ok: bool = (midi == expected) or ((not is_multi_oct) and posmod(midi, 12) == posmod(expected, 12))
	if ok:
		_advance_scale_step(inst_id)
	else:
		if _active_piano != null:
			_active_piano.highlight_wrong = [midi]
			_active_piano.queue_redraw()
		AudioEngine.play_sfx_wrong()


func _attach_tone_coach_pill(parent: Control) -> ToneCoachPill:
	var pill := ToneCoachPill.new()
	pill.auto_hide_when_good = true
	pill.set_idle()
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pill)
	_active_tone_pill = pill
	return pill


func _handle_answer(is_correct: bool, detail_msg: String) -> void:
	_answered_current = true
	_attempts_count += 1
	_phrase_active = false
	_bowed_active = false
	_bowed_metro_running = false
	_wb_active = false
	_combo_metro_on = false
	if _active_tone_pill != null:
		_active_tone_pill.reset()
	MicPitchEngine.stop_listening()

	# Record per-note mastery & queue missed exercise for end-of-lesson Quick Review
	if _ex_index < _exercises.size():
		var cur_ex: Dictionary = _exercises[_ex_index]
		if str(cur_ex.get("type", "")) != "staff_play_phrase":
			if cur_ex.has("target_midi"):
				AppState.record_note_attempt(int(cur_ex["target_midi"]), is_correct, _instrument_id)
			elif cur_ex.has("audio_note"):
				AppState.record_note_attempt(int(cur_ex["audio_note"]), is_correct, _instrument_id)
			elif cur_ex.has("staff_midis"):
				var sm: Array = cur_ex["staff_midis"]
				if sm.size() == 1:
					AppState.record_note_attempt(int(sm[0]), is_correct, _instrument_id)

		if not is_correct and not _in_mistake_review and not _missed_ex_indices.has(_ex_index):
			_missed_ex_indices[_ex_index] = true
			var missed_copy: Dictionary = cur_ex.duplicate(true)
			missed_copy.erase("teach_card")
			_missed_exercises.append(missed_copy)

	if is_correct:
		_correct_count += 1
		_combo += 1
		AudioEngine.play_sfx_correct()
		_mascot.set_mood("excited" if _combo >= 3 else "happy")
		celebration_requested.emit()
		_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#EBF4EC"), UITheme.GREEN, 0, 2, 0))
		_feedback_title.text = "AWESOME! +%d Combo!" % _combo if _combo >= 2 else "GREAT JOB!"
		_feedback_title.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
		UITheme.style_button(_continue_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
	else:
		_combo = 0
		_hearts = maxi(0, _hearts - 1)
		AudioEngine.play_sfx_wrong()
		_mascot.set_mood("oops")
		_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#F9EBEB"), UITheme.RED, 0, 2, 0))
		_feedback_title.text = "Nice Try! Teacher Feedback:"
		_feedback_title.add_theme_color_override("font_color", UITheme.RED_SHADOW)
		UITheme.style_button(_continue_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 17)

	_feedback_detail.text = detail_msg
	_feedback_panel.visible = true
	_update_top_bar()

	if _hearts == 0:
		_hearts = 2
		_feedback_detail.text = detail_msg + "  (Pip shared 2 bonus hearts so you can finish strong!)"
		_update_top_bar()


func _on_continue() -> void:
	_ex_index += 1
	_show_exercise()


func _finish_session() -> void:
	MicPitchEngine.stop_listening()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var accuracy := float(_correct_count) / maxf(1.0, float(_attempts_count))
	var bonus_xp := 15 if accuracy >= 0.999 else 0
	var total_xp := _base_xp + bonus_xp
	var outcome := AppState.record_session_complete(
		_session_id,
		_is_daily_pitch,
		accuracy,
		total_xp,
		_base_gems,
		_instrument_id
	)
	_show_summary(outcome, accuracy, total_xp)


func _show_summary(outcome: Dictionary, accuracy: float, total_xp: int) -> void:
	for c in _summary_overlay.get_children():
		c.queue_free()
	_summary_card = null

	var vp_w := _effective_width()
	var is_mob := vp_w < UITheme.BREAKPOINT_MOBILE

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_summary_overlay.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var outer_mg := MarginContainer.new()
	outer_mg.add_theme_constant_override("margin_left", 12)
	outer_mg.add_theme_constant_override("margin_right", 12)
	outer_mg.add_theme_constant_override("margin_top", 18)
	outer_mg.add_theme_constant_override("margin_bottom", 18)
	center.add_child(outer_mg)

	_summary_card = PanelContainer.new()
	_summary_card.custom_minimum_size = Vector2(minf(maxf(280.0, vp_w - 32.0), 540.0), 0)
	var csb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.YELLOW, 24, true)
	csb.set_border_width_all(2)
	csb.border_width_bottom = 4
	csb.content_margin_left = 16 if is_mob else 26
	csb.content_margin_right = 16 if is_mob else 26
	csb.content_margin_top = 20
	csb.content_margin_bottom = 22
	_summary_card.add_theme_stylebox_override("panel", csb)
	outer_mg.add_child(_summary_card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	_summary_card.add_child(v)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(86, 86) if is_mob else Vector2(104, 104)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.set_character(AppState.get_companion_id())
	m.set_mood("excited")
	v.add_child(m)

	v.add_child(UITheme.make_heading("Lesson Complete!", 26 if is_mob else 30, UITheme.GREEN_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.make_label(_session_title, 15, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var stars: int = int(outcome.get("stars", 1))
	var stars_str := ""
	for i in range(3):
		stars_str += "★ " if i < stars else "☆ "
	v.add_child(UITheme.make_label(stars_str.strip_edges(), 34, UITheme.YELLOW_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))

	# Reward pills in HFlowContainer (never overflows mobile!)
	var pills := HFlowContainer.new()
	pills.alignment = FlowContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("h_separation", 8)
	pills.add_theme_constant_override("v_separation", 8)
	v.add_child(pills)
	pills.add_child(UITheme.make_pill("+%d XP" % total_xp, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 14))
	pills.add_child(UITheme.make_pill("+%d Gems" % _base_gems, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14))
	pills.add_child(UITheme.make_pill("%d%% Acc" % int(round(accuracy * 100.0)), UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14))
	pills.add_child(UITheme.make_pill("%d-Day Streak" % int(outcome.get("streak", 1)), Color("#FDF0E6"), UITheme.ORANGE_SHADOW, 14))

	# Progression Meters Box: Level Progress + Daily Goal Progress
	var prog_box := PanelContainer.new()
	var psb := UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 16, false)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 12
	psb.content_margin_bottom = 12
	prog_box.add_theme_stylebox_override("panel", psb)
	v.add_child(prog_box)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	prog_box.add_child(pv)

	# Level Progress Bar
	var lvl_info := AppState.get_level_info()
	var leveled_up := bool(outcome.get("leveled_up", false))
	var lvl_hdr := HBoxContainer.new()
	lvl_hdr.add_theme_constant_override("separation", 6)
	pv.add_child(lvl_hdr)
	var lvl_ic := NavIconWidget.new()
	lvl_ic.set_icon("xp", UITheme.YELLOW_SHADOW, 16.0)
	lvl_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_hdr.add_child(lvl_ic)
	var lvl_lbl := UITheme.make_label("Level %d" % int(lvl_info.get("level", 1)), 14, UITheme.TEXT_DARK)
	lvl_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	lvl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_hdr.add_child(lvl_lbl)
	if leveled_up and not is_mob:
		lvl_hdr.add_child(UITheme.make_pill("LEVEL UP!", UITheme.YELLOW, UITheme.TEXT_DARK, 11))
	var lvl_xp_lbl := UITheme.make_label("%d / %d XP" % [int(lvl_info.get("xp_in_level", 0)), int(lvl_info.get("xp_for_next", 100))], 13, UITheme.TEXT_MUTED)
	lvl_xp_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lvl_hdr.add_child(lvl_xp_lbl)
	if leveled_up and is_mob:
		var lu_pill := UITheme.make_pill("LEVEL UP!", UITheme.YELLOW, UITheme.TEXT_DARK, 11)
		lu_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pv.add_child(lu_pill)

	var lvl_bar := ProgressBar.new()
	lvl_bar.max_value = float(maxi(1, int(lvl_info.get("xp_for_next", 100))))
	lvl_bar.value = float(int(lvl_info.get("xp_in_level", 0)))
	lvl_bar.show_percentage = false
	lvl_bar.custom_minimum_size = Vector2(0, 12)
	UITheme.style_progress_bar(lvl_bar, UITheme.YELLOW if leveled_up else UITheme.BLUE)
	pv.add_child(lvl_bar)

	# Daily Goal Progress Bar
	var today_xp := int(outcome.get("today_xp", AppState.get_today_xp()))
	var goal_xp := maxi(1, int(outcome.get("daily_xp_goal", AppState.get_daily_xp_goal())))
	var goal_reached := bool(outcome.get("daily_goal_reached", today_xp >= goal_xp))
	var goal_hdr := HBoxContainer.new()
	goal_hdr.add_theme_constant_override("separation", 6)
	pv.add_child(goal_hdr)
	var g_ic := NavIconWidget.new()
	g_ic.set_icon("check" if goal_reached else "practice", UITheme.GREEN if goal_reached else UITheme.ORANGE, 16.0)
	g_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_hdr.add_child(g_ic)
	var g_lbl := UITheme.make_label("Daily Goal", 14, UITheme.TEXT_DARK)
	g_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	g_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_hdr.add_child(g_lbl)
	if goal_reached and not is_mob:
		goal_hdr.add_child(UITheme.make_pill("Daily Goal Complete!", UITheme.GREEN, Color.WHITE, 11))
	var g_val := UITheme.make_label("%d / %d XP" % [today_xp, goal_xp], 13, UITheme.GREEN_SHADOW if goal_reached else UITheme.TEXT_MUTED)
	g_val.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_hdr.add_child(g_val)
	if goal_reached and is_mob:
		var gm_pill := UITheme.make_pill("Daily Goal Complete!", UITheme.GREEN, Color.WHITE, 11)
		gm_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pv.add_child(gm_pill)

	var goal_bar := ProgressBar.new()
	goal_bar.max_value = float(goal_xp)
	goal_bar.value = float(mini(today_xp, goal_xp))
	goal_bar.show_percentage = false
	goal_bar.custom_minimum_size = Vector2(0, 12)
	UITheme.style_progress_bar(goal_bar, UITheme.GREEN if goal_reached else UITheme.ORANGE)
	pv.add_child(goal_bar)

	# Newly Unlocked Badges
	var new_badges: Array = outcome.get("new_badges", [])
	if not new_badges.is_empty():
		var badge_card := PanelContainer.new()
		var bsb := UITheme.make_card_style(UITheme.GOLD_TINT, UITheme.YELLOW.lerp(UITheme.BORDER_HAIRLINE, 0.4), 14, false)
		bsb.content_margin_left = 12
		bsb.content_margin_right = 12
		bsb.content_margin_top = 10
		bsb.content_margin_bottom = 10
		badge_card.add_theme_stylebox_override("panel", bsb)
		v.add_child(badge_card)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 6)
		badge_card.add_child(bv)

		var bh := HBoxContainer.new()
		bh.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_theme_constant_override("separation", 6)
		bv.add_child(bh)
		var tic := NavIconWidget.new()
		tic.set_icon("progress", UITheme.YELLOW_SHADOW, 18.0)
		tic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(tic)
		var trophy_hdr := UITheme.make_heading("New Trophy Unlocked!", 15, UITheme.YELLOW_SHADOW)
		trophy_hdr.autowrap_mode = TextServer.AUTOWRAP_OFF
		trophy_hdr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(trophy_hdr)

		var bflow := HFlowContainer.new()
		bflow.alignment = FlowContainer.ALIGNMENT_CENTER
		bflow.add_theme_constant_override("h_separation", 6)
		bflow.add_theme_constant_override("v_separation", 6)
		bv.add_child(bflow)
		for raw_bid in new_badges:
			var bid := str(raw_bid)
			if AppState.BADGE_CATALOG.has(bid):
				var binfo: Dictionary = AppState.BADGE_CATALOG[bid]
				bflow.add_child(UITheme.make_pill(str(binfo["title"]), binfo["color"], Color.WHITE, 12))

	# Action Buttons: NEXT LESSON -> (if following lesson exists) + Back to Path
	var next_lesson: Dictionary = {}
	if not _is_daily_pitch:
		next_lesson = AppState.get_following_lesson(_session_id, _instrument_id)

	var actions_v := VBoxContainer.new()
	actions_v.add_theme_constant_override("separation", 10)
	v.add_child(actions_v)

	if not next_lesson.is_empty():
		var next_btn := Button.new()
		next_btn.text = "NEXT LESSON →  %s" % str(next_lesson.get("title", "Continue"))
		next_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_btn.custom_minimum_size = Vector2(0, 54)
		next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(next_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16, 16)
		var next_copy := next_lesson.duplicate(true)
		next_btn.pressed.connect(func():
			var next_exs := ExerciseGenerator.generate_for_lesson(next_copy, _instrument_id, AppState.get_vocal_range_id())
			start_session(
				str(next_copy["id"]),
				str(next_copy["title"]),
				next_exs,
				false,
				int(next_copy.get("xp", 35)),
				int(next_copy.get("gems", 15)),
				_instrument_id
			)
		)
		actions_v.add_child(next_btn)

		var back_btn := Button.new()
		back_btn.text = "Back to Path"
		back_btn.custom_minimum_size = Vector2(0, 46)
		back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_outline_button(back_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)
		back_btn.pressed.connect(func():
			_summary_overlay.visible = false
			session_closed.emit(true)
		)
		actions_v.add_child(back_btn)
	else:
		var done_btn := Button.new()
		done_btn.text = "Back to Path"
		done_btn.custom_minimum_size = Vector2(0, 52)
		done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(done_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17, 16)
		done_btn.pressed.connect(func():
			_summary_overlay.visible = false
			session_closed.emit(true)
		)
		actions_v.add_child(done_btn)

	_summary_overlay.visible = true
