class_name LessonSessionScreen
extends Control

# Full interactive Duolingo-style Lesson & Daily Pitch Training player!
# Supports: multiple_choice, piano_find, piano_chord_build, guitar_string_find,
# guitar_chord_build, rhythm_tap, mic_pitch_match, and mic_melody_sing (with 1-tap piano fallback!).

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

var _progress_bar: ProgressBar
var _hearts_lbl: Label
var _combo_pill: PanelContainer
var _combo_lbl: Label
var _mascot: MascotWidget
var _prompt_lbl: Label
var _hint_lbl: Label
var _listen_btn: Button
var _hint_btn: Button
var _stage_box: VBoxContainer
var _feedback_panel: PanelContainer
var _feedback_title: Label
var _feedback_detail: Label
var _continue_btn: Button
var _summary_overlay: PanelContainer

var _active_piano: PianoWidget
var _active_guitar: GuitarFretboardWidget
var _active_vocal_lane: VocalPitchLaneWidget


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)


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
	_summary_overlay.visible = false
	_load_current_exercise()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_v := VBoxContainer.new()
	root_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 0)
	add_child(root_v)

	# Top Bar (Close, Progress Bar, Combo, Hearts)
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, UITheme.BORDER_SOFT, 0, 0, 2))
	root_v.add_child(top_panel)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_hb)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(44, 40)
	UITheme.style_outline_button(close_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 16)
	close_btn.pressed.connect(_exit_session)
	top_hb.add_child(close_btn)

	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_bar.custom_minimum_size = Vector2(120, 20)
	_progress_bar.show_percentage = false
	var pf := StyleBoxFlat.new()
	pf.bg_color = UITheme.GREEN
	pf.set_corner_radius_all(10)
	var pb := StyleBoxFlat.new()
	pb.bg_color = Color("#E2E9F3")
	pb.set_corner_radius_all(10)
	_progress_bar.add_theme_stylebox_override("fill", pf)
	_progress_bar.add_theme_stylebox_override("background", pb)
	top_hb.add_child(_progress_bar)

	_combo_pill = UITheme.make_pill("Combo x0", UITheme.ORANGE, Color.WHITE, 13)
	_combo_lbl = _combo_pill.get_child(0) as Label
	_combo_pill.visible = false
	top_hb.add_child(_combo_pill)

	_hearts_lbl = UITheme.make_label("♥ 5", 19, UITheme.RED)
	_hearts_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_hb.add_child(_hearts_lbl)

	# Scrollable centered main exercise area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.custom_minimum_size = Vector2(740, 0)
	center.add_child(margin)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	margin.add_child(body)

	# Mascot + Speech Prompt Card
	var prompt_card := PanelContainer.new()
	prompt_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	body.add_child(prompt_card)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 12)
	prompt_card.add_child(phb)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(84, 84)
	phb.add_child(_mascot)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 8)
	phb.add_child(pv)

	_prompt_lbl = UITheme.make_label("", 20, UITheme.TEXT_DARK)
	pv.add_child(_prompt_lbl)

	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 10)
	pv.add_child(audio_row)

	_listen_btn = Button.new()
	_listen_btn.text = "Listen Again"
	UITheme.style_button(_listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15)
	_listen_btn.pressed.connect(_play_current_prompt_audio)
	audio_row.add_child(_listen_btn)

	_hint_btn = Button.new()
	_hint_btn.text = "Hint"
	UITheme.style_outline_button(_hint_btn, UITheme.YELLOW, UITheme.ORANGE_SHADOW, 15)
	_hint_btn.pressed.connect(func(): _hint_lbl.visible = not _hint_lbl.visible)
	audio_row.add_child(_hint_btn)

	_hint_lbl = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	_hint_lbl.visible = false
	pv.add_child(_hint_lbl)

	# Dynamic Exercise Stage Container
	_stage_box = VBoxContainer.new()
	_stage_box.add_theme_constant_override("separation", 12)
	body.add_child(_stage_box)

	# Bottom Feedback Banner
	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	root_v.add_child(_feedback_panel)

	var fhb := HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 14)
	_feedback_panel.add_child(fhb)

	var fv := VBoxContainer.new()
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_theme_constant_override("separation", 4)
	fhb.add_child(fv)

	_feedback_title = UITheme.make_label("Awesome!", 21, UITheme.GREEN_SHADOW)
	fv.add_child(_feedback_title)
	_feedback_detail = UITheme.make_label("", 15, UITheme.TEXT_DARK)
	fv.add_child(_feedback_detail)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE"
	_continue_btn.custom_minimum_size = Vector2(165, 52)
	UITheme.style_button(_continue_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
	_continue_btn.pressed.connect(_on_continue)
	fhb.add_child(_continue_btn)

	# Lesson Complete Summary Overlay
	_summary_overlay = PanelContainer.new()
	_summary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.visible = false
	_summary_overlay.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_MAIN, UITheme.BG_MAIN, 0, 0, 0))
	add_child(_summary_overlay)


func _exit_session() -> void:
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	session_closed.emit(false)


func _update_top_bar() -> void:
	_progress_bar.max_value = maxf(1.0, float(_exercises.size()))
	_progress_bar.value = float(_ex_index)
	_hearts_lbl.text = "♥ %d" % _hearts
	_combo_pill.visible = _combo >= 2
	_combo_lbl.text = "Combo x%d!" % _combo


func _load_current_exercise() -> void:
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	_active_piano = null
	_active_guitar = null
	_active_vocal_lane = null
	_answered_current = false
	_using_piano_fallback = false
	_fallback_melody_step = 0
	_feedback_panel.visible = false

	for c in _stage_box.get_children():
		c.queue_free()

	_update_top_bar()

	if _ex_index >= _exercises.size():
		_finish_session()
		return

	var ex: Dictionary = _exercises[_ex_index]
	var ex_type: String = str(ex.get("type", "multiple_choice"))

	_prompt_lbl.text = str(ex.get("prompt", ""))
	_hint_lbl.text = "Tip: " + str(ex.get("hint", "Listen carefully and have fun!"))
	_hint_lbl.visible = false
	_mascot.set_mood("singing" if ex_type.begins_with("mic_") else "thinking")

	var has_audio := ex.has("audio_note") or ex.has("audio_melody") or ex.has("audio_chord") or ex.has("audio_guitar_chord") or ex_type in ["piano_find", "piano_chord_build", "guitar_chord_build", "mic_pitch_match", "mic_melody_sing"]
	_listen_btn.visible = has_audio

	match ex_type:
		"multiple_choice":
			_mount_multiple_choice(ex)
		"piano_find":
			_mount_piano_find(ex)
		"piano_chord_build":
			_mount_piano_chord_build(ex)
		"guitar_string_find":
			_mount_guitar_string_find(ex)
		"guitar_chord_build":
			_mount_guitar_chord_build(ex)
		"rhythm_tap":
			_mount_rhythm_tap(ex)
		"mic_pitch_match":
			_mount_mic_pitch(ex, false)
		"mic_melody_sing":
			_mount_mic_pitch(ex, true)

	# Auto-play prompt audio on entry (brief delay feels natural & avoids click overlap)
	if has_audio:
		get_tree().create_timer(0.22).timeout.connect(func():
			if is_inside_tree() and not _answered_current and not _summary_overlay.visible:
				_play_current_prompt_audio()
		)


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
	elif ex_type == "piano_find":
		AudioEngine.play_note(int(ex["target_midi"]), 1.0, "piano")
	elif ex_type == "piano_chord_build":
		AudioEngine.play_chord(ex["target_midis"], 1.4, "piano", 0.03)
	elif ex_type == "guitar_chord_build":
		AudioEngine.play_guitar_chord(str(ex["chord_symbol"]), 1.8)
	elif ex_type == "mic_pitch_match":
		AudioEngine.play_note(int(ex["target_midi"]), 1.15, "voice")
	elif ex_type == "mic_melody_sing":
		AudioEngine.play_melody(ex["target_midis"], 0.58, "voice", 0.52)


func _mount_multiple_choice(ex: Dictionary) -> void:
	if ex.has("staff_midis") or ex.has("rhythm_symbol"):
		var staff := StaffWidget.new()
		staff.color_notes = AppState.get_color_keys_enabled()
		if ex.has("rhythm_symbol"):
			staff.show_rhythm_symbol(str(ex["rhythm_symbol"]))
		else:
			staff.show_notes(ex["staff_midis"], str(ex.get("staff_clef", "treble")))
		_stage_box.add_child(staff)

	if ex.has("guitar_diagram"):
		var gd := GuitarFretboardWidget.new()
		gd.mode = "diagram_view"
		gd.custom_minimum_size = Vector2(260, 225)
		gd.load_chord_diagram(str(ex["guitar_diagram"]), false)
		gd.chord_title = "Tap to Strum!"
		_stage_box.add_child(gd)

	var choices: Array = ex.get("choices", [])
	var correct_idx: int = int(ex.get("correct_index", 0))
	var grid := GridContainer.new()
	grid.columns = 2 if choices.size() >= 3 else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_stage_box.add_child(grid)

	for i in range(choices.size()):
		var btn := Button.new()
		btn.text = str(choices[i])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62)
		UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 18)
		var idx := i
		btn.pressed.connect(func():
			if _answered_current:
				return
			if idx == correct_idx:
				UITheme.style_button(btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 18)
				_handle_answer(true, "Spot on! The answer is %s." % str(choices[correct_idx]))
			else:
				UITheme.style_button(btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 18)
				_handle_answer(false, "Good try! The correct answer was %s." % str(choices[correct_idx]))
		)
		grid.add_child(btn)


func _mount_piano_find(ex: Dictionary) -> void:
	var target_midi: int = int(ex["target_midi"])
	var ear_only: bool = bool(ex.get("ear_only", false))

	var piano := PianoWidget.new()
	piano.custom_minimum_size = Vector2(320, 195)
	piano.color_keys = AppState.get_color_keys_enabled()
	piano.show_labels = not ear_only
	piano.keyboard_input_enabled = true
	if not ear_only:
		piano.set_guides([target_midi])
	_active_piano = piano
	_stage_box.add_child(piano)

	piano.note_pressed.connect(func(midi: int):
		if _answered_current:
			return
		var match_ok := (midi == target_midi) or (posmod(midi, 12) == posmod(target_midi, 12) and not ear_only)
		if match_ok:
			piano.highlight_correct = [midi]
			piano.queue_redraw()
			_handle_answer(true, "Yes! That's %s (%s)!" % [MusicTheory.midi_to_full_name(target_midi), MusicTheory.midi_to_solfege(target_midi)])
		else:
			piano.highlight_wrong = [midi]
			piano.highlight_correct = [target_midi]
			piano.queue_redraw()
			_handle_answer(false, "You pressed %s — the target note was %s!" % [MusicTheory.midi_to_note_name(midi), MusicTheory.midi_to_full_name(target_midi)])
	)


func _mount_piano_chord_build(ex: Dictionary) -> void:
	var target_midis: Array = ex["target_midis"]
	var show_guide: bool = bool(ex.get("show_guide", true))
	var chord_sym: String = str(ex["chord_symbol"])

	var staff := StaffWidget.new()
	staff.custom_minimum_size = Vector2(260, 115)
	staff.color_notes = AppState.get_color_keys_enabled()
	staff.show_notes(target_midis, "treble")
	_stage_box.add_child(staff)

	var piano := PianoWidget.new()
	piano.custom_minimum_size = Vector2(320, 185)
	piano.color_keys = AppState.get_color_keys_enabled()
	piano.chord_select_mode = true
	piano.keyboard_input_enabled = true
	if show_guide:
		piano.set_guides(target_midis)
	_active_piano = piano
	_stage_box.add_child(piano)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	_stage_box.add_child(btn_row)

	var play_sel := Button.new()
	play_sel.text = "Play My Keys"
	UITheme.style_outline_button(play_sel, UITheme.BLUE, UITheme.BLUE_SHADOW, 16)
	play_sel.pressed.connect(func():
		if not piano.selected_midis.is_empty():
			AudioEngine.play_chord(piano.selected_midis, 1.3, "piano", 0.03)
	)
	btn_row.add_child(play_sel)

	var check_btn := Button.new()
	check_btn.text = "CHECK CHORD"
	check_btn.custom_minimum_size = Vector2(180, 50)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
	check_btn.pressed.connect(func():
		if _answered_current:
			return
		var target_pcs: Array[int] = []
		for tm in target_midis:
			target_pcs.append(posmod(int(tm), 12))
		target_pcs.sort()

		var user_pcs: Array[int] = []
		for um in piano.selected_midis:
			var pc := posmod(int(um), 12)
			if not user_pcs.has(pc):
				user_pcs.append(pc)
		user_pcs.sort()

		AudioEngine.play_chord(target_midis, 1.4, "piano", 0.03)
		if user_pcs == target_pcs:
			piano.highlight_correct.clear()
			for tm in target_midis:
				piano.highlight_correct.append(int(tm))
			piano.queue_redraw()
			_handle_answer(true, "Beautiful %s chord! %s" % [chord_sym, str(ex.get("hint", ""))])
		else:
			piano.highlight_correct.clear()
			for tm in target_midis:
				piano.highlight_correct.append(int(tm))
			piano.queue_redraw()
			_handle_answer(false, "Almost! Look at the green keys for %s (%s)." % [chord_sym, str(ex.get("hint", ""))])
	)
	btn_row.add_child(check_btn)


func _mount_guitar_string_find(ex: Dictionary) -> void:
	var target_s: int = int(ex["target_string"])
	var gf := GuitarFretboardWidget.new()
	gf.mode = "string_find"
	gf.custom_minimum_size = Vector2(290, 250)
	gf.chord_title = "Tap above the nut to pluck an open string!"
	_active_guitar = gf
	_stage_box.add_child(gf)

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
	var show_guide: bool = bool(ex.get("show_guide", true))

	var gf := GuitarFretboardWidget.new()
	gf.mode = "chord_build"
	gf.custom_minimum_size = Vector2(290, 260)
	gf.load_chord_diagram(chord_sym, true)
	if not show_guide:
		gf.guide_frets.clear()
	_active_guitar = gf
	_stage_box.add_child(gf)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	_stage_box.add_child(btn_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM!"
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
	strum_btn.pressed.connect(func(): gf.strum_current())
	btn_row.add_child(strum_btn)

	var check_btn := Button.new()
	check_btn.text = "CHECK CHORD"
	check_btn.custom_minimum_size = Vector2(180, 50)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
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


func _mount_mic_pitch(ex: Dictionary, is_melody: bool) -> void:
	var targets: Array = ex.get("target_midis", [int(ex.get("target_midi", 60))]) if is_melody else [int(ex.get("target_midi", 60))]
	var hold_sec: float = float(ex.get("hold_per_note", 0.55) if is_melody else ex.get("hold_seconds", 0.72))

	var lane := VocalPitchLaneWidget.new()
	lane.custom_minimum_size = Vector2(320, 225)
	lane.configure_targets(targets, hold_sec, false)
	lane.all_targets_completed.connect(func():
		if _answered_current:
			return
		MicPitchEngine.stop_listening()
		_handle_answer(true, "Pitch Nailed! Your voice/instrument matched right on target!")
	)
	_active_vocal_lane = lane
	_stage_box.add_child(lane)

	# Start listening automatically (after brief moment so prompt playback finishes or overlaps gently)
	MicPitchEngine.start_listening()

	# Kid/Quiet-Room 1-tap Piano Fallback toggle!
	var fallback_wrap := VBoxContainer.new()
	fallback_wrap.add_theme_constant_override("separation", 8)
	_stage_box.add_child(fallback_wrap)

	var toggle_btn := Button.new()
	toggle_btn.text = "No Mic / Quiet Room? Tap Piano Keys Instead"
	UITheme.style_outline_button(toggle_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 14)
	fallback_wrap.add_child(toggle_btn)

	var fallback_piano := PianoWidget.new()
	fallback_piano.visible = false
	fallback_piano.custom_minimum_size = Vector2(320, 155)
	fallback_piano.color_keys = AppState.get_color_keys_enabled()
	fallback_piano.keyboard_input_enabled = true
	var lo := int(targets[0])
	for m in targets:
		lo = mini(lo, int(m))
	fallback_piano.start_midi = clampi(lo - 2, 48, 60)
	fallback_piano.end_midi = fallback_piano.start_midi + 16
	fallback_piano.set_guides([int(targets[0])])
	fallback_wrap.add_child(fallback_piano)

	toggle_btn.pressed.connect(func():
		_using_piano_fallback = not _using_piano_fallback
		fallback_piano.visible = _using_piano_fallback
		if _using_piano_fallback:
			MicPitchEngine.stop_listening()
			toggle_btn.text = "Switch Back to Live Microphone"
		else:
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


func _on_mic_pitch(info: Dictionary) -> void:
	if _active_vocal_lane != null and not _answered_current and not _using_piano_fallback:
		_active_vocal_lane.feed_pitch(info, 0.05)


func _handle_answer(is_correct: bool, detail_msg: String) -> void:
	_answered_current = true
	_attempts_count += 1
	MicPitchEngine.stop_listening()

	if is_correct:
		_correct_count += 1
		_combo += 1
		AudioEngine.play_sfx_correct()
		_mascot.set_mood("excited" if _combo >= 3 else "happy")
		celebration_requested.emit()
		_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#E5FAD4"), UITheme.GREEN, 0, 2, 0))
		_feedback_title.text = "AWESOME! +%d Combo!" % _combo if _combo >= 2 else "GREAT JOB!"
		_feedback_title.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
		UITheme.style_button(_continue_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17)
	else:
		_combo = 0
		_hearts = maxi(0, _hearts - 1)
		AudioEngine.play_sfx_wrong()
		_mascot.set_mood("oops")
		_feedback_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFE8E8"), UITheme.RED, 0, 2, 0))
		_feedback_title.text = "Nice Try! Let's Learn!"
		_feedback_title.add_theme_color_override("font_color", UITheme.RED_SHADOW)
		UITheme.style_button(_continue_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 17)

	_feedback_detail.text = detail_msg
	_feedback_panel.visible = true
	_update_top_bar()

	# Kid-friendly heart refill: never brutally kicks kids out; refills with encouragement!
	if _hearts == 0:
		_hearts = 2
		_feedback_detail.text = detail_msg + "  (Melo shared 2 bonus hearts so you can finish strong!)"
		_update_top_bar()


func _on_continue() -> void:
	_ex_index += 1
	_load_current_exercise()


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

	for c in _summary_overlay.get_children():
		c.queue_free()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, UITheme.YELLOW, 24, 3, 6))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(120, 120)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.set_mood("excited")
	v.add_child(m)

	v.add_child(UITheme.make_label("Lesson Complete!", 30, UITheme.GREEN_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.make_label(_session_title, 18, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var stars: int = int(outcome.get("stars", 1))
	var stars_str := ""
	for i in range(3):
		stars_str += "★ " if i < stars else "☆ "
	v.add_child(UITheme.make_label(stars_str.strip_edges(), 36, UITheme.YELLOW_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))

	var pills := HBoxContainer.new()
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("separation", 10)
	v.add_child(pills)
	pills.add_child(UITheme.make_pill("+%d XP" % total_xp, UITheme.YELLOW, UITheme.TEXT_DARK, 16))
	pills.add_child(UITheme.make_pill("+%d Gems" % _base_gems, UITheme.BLUE, Color.WHITE, 16))
	pills.add_child(UITheme.make_pill("%d%% Acc" % int(round(accuracy * 100.0)), UITheme.GREEN, Color.WHITE, 16))
	pills.add_child(UITheme.make_pill("%d-Day Streak" % int(outcome.get("streak", 1)), UITheme.ORANGE, Color.WHITE, 16))

	var new_badges: Array = outcome.get("new_badges", [])
	if not new_badges.is_empty():
		var bnames: Array[String] = []
		for bid in new_badges:
			if AppState.BADGE_CATALOG.has(bid):
				bnames.append(str(AppState.BADGE_CATALOG[bid]["title"]))
		v.add_child(UITheme.make_label("NEW BADGE UNLOCKED: " + ", ".join(bnames), 16, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))

	var done_btn := Button.new()
	done_btn.text = "AWESOME! BACK TO MAP"
	done_btn.custom_minimum_size = Vector2(280, 56)
	UITheme.style_button(done_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 18)
	done_btn.pressed.connect(func():
		_summary_overlay.visible = false
		session_closed.emit(true)
	)
	v.add_child(done_btn)

	_summary_overlay.visible = true
