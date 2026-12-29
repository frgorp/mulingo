class_name MelodyComposerWidget
extends VBoxContainer

# Learner-friendly Rainbow Piano-Roll Melody Composer + Live Musical Staff!
# Tap any grid cell to place/move notes, hear them live, play back with backing chords,
# evaluate against Happy/Sad/Festive/Spooky music-theory goals, or save original compositions!

signal composition_evaluated(result: Dictionary)
signal composition_saved(comp: Dictionary)

const NUM_STEPS := 8
# Chromatic C4 (60) up to C5 (72), drawn top-to-bottom (C5 at top, C4 at bottom)
const PITCH_ROWS := [72, 71, 70, 69, 68, 67, 66, 65, 64, 63, 62, 61, 60]

var challenge_id: String = "happy"
var steps: Array[int] = [-1, -1, -1, -1, -1, -1, -1, -1]
var timbre: String = "piano"
var bpm: float = 112.0
var backing_on: bool = true
var show_save_controls: bool = true
var octave_shift: int = 0 # -12 (C3–C4), 0 (C4–C5), +12 (C5–C6)

var _playing: bool = false
var _play_accum: float = 0.0
var _play_step: int = -1

var _staff: StaffWidget
var _grid_ctrl: Control
var _play_btn: Button
var _backing_btn: Button
var _timbre_btn: Button
var _oct_btn: Button
var _title_input: LineEdit
var _save_row: HBoxContainer
var _theory_tip_lbl: Label

const TIMBRE_CYCLE := ["piano", "guitar", "ukulele", "violin", "voice"]


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_build_ui()
	configure_challenge("happy", false)


func _build_ui() -> void:
	_theory_tip_lbl = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	add_child(_theory_tip_lbl)

	# Live Musical Staff preview of the child's melody!
	_staff = StaffWidget.new()
	_staff.custom_minimum_size = Vector2(280, 84)
	_staff.color_notes = true
	add_child(_staff)

	# Interactive 8-Step x 13-Pitch Rainbow Composer Grid
	_grid_ctrl = Control.new()
	_grid_ctrl.custom_minimum_size = Vector2(320, 204)
	_grid_ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_grid_ctrl.draw.connect(_draw_grid)
	_grid_ctrl.gui_input.connect(_on_grid_input)
	add_child(_grid_ctrl)

	# Transport & Tool Controls
	var ctrl_row := HFlowContainer.new()
	ctrl_row.alignment = FlowContainer.ALIGNMENT_CENTER
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	add_child(ctrl_row)

	_play_btn = Button.new()
	_play_btn.text = "PLAY MELODY"
	_play_btn.custom_minimum_size = Vector2(148, 44)
	UITheme.style_button(_play_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15)
	_play_btn.pressed.connect(_toggle_play)
	ctrl_row.add_child(_play_btn)

	_timbre_btn = Button.new()
	_timbre_btn.text = "Sound: Piano"
	UITheme.style_outline_button(_timbre_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_timbre_btn.pressed.connect(_cycle_timbre)
	ctrl_row.add_child(_timbre_btn)

	_oct_btn = Button.new()
	_oct_btn.text = "Octave: Mid (C4–C5)"
	UITheme.style_outline_button(_oct_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, 14)
	_oct_btn.pressed.connect(_cycle_octave)
	ctrl_row.add_child(_oct_btn)

	_backing_btn = Button.new()
	_backing_btn.text = "Chords: ON"
	UITheme.style_outline_button(_backing_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
	_backing_btn.pressed.connect(func():
		backing_on = not backing_on
		_backing_btn.text = "Chords: ON" if backing_on else "Chords: OFF"
	)
	ctrl_row.add_child(_backing_btn)

	var idea_btn := Button.new()
	idea_btn.text = "Starter Idea"
	UITheme.style_outline_button(idea_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, 14)
	idea_btn.pressed.connect(_apply_starter)
	ctrl_row.add_child(idea_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear"
	UITheme.style_outline_button(clear_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 14)
	clear_btn.pressed.connect(clear_melody)
	ctrl_row.add_child(clear_btn)

	var check_btn := Button.new()
	check_btn.text = "CHECK MY MELODY!"
	check_btn.custom_minimum_size = Vector2(185, 46)
	UITheme.style_button(check_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	check_btn.pressed.connect(_on_check)
	ctrl_row.add_child(check_btn)

	# Optional Save Song Row (visible in Studio Sandbox)
	_save_row = HBoxContainer.new()
	_save_row.add_theme_constant_override("separation", 8)
	add_child(_save_row)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Name your original song..."
	_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_row.add_child(_title_input)

	var save_btn := Button.new()
	save_btn.text = "Save My Song"
	UITheme.style_button(save_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	save_btn.pressed.connect(_on_save)
	_save_row.add_child(save_btn)


func configure_challenge(ch_id: String, prefill_starter: bool = false, allow_save: bool = true) -> void:
	stop_playback()
	challenge_id = ch_id if CompositionEvaluator.CHALLENGES.has(ch_id) else "happy"
	var ch: Dictionary = CompositionEvaluator.CHALLENGES[challenge_id]
	bpm = float(ch["bpm"])
	show_save_controls = allow_save
	if _save_row != null:
		_save_row.visible = allow_save
	if _theory_tip_lbl != null:
		_theory_tip_lbl.text = "Theory Guide: " + str(ch["theory_tip"])
	steps = [-1, -1, -1, -1, -1, -1, -1, -1]
	if prefill_starter:
		_apply_starter()
	else:
		_refresh_staff()
		if _grid_ctrl != null:
			_grid_ctrl.queue_redraw()


func load_saved_composition(comp: Dictionary) -> void:
	stop_playback()
	challenge_id = str(comp.get("mood", "free"))
	bpm = float(comp.get("bpm", 108.0))
	timbre = str(comp.get("timbre", "piano"))
	_timbre_btn.text = "Sound: " + timbre.capitalize()
	steps = [-1, -1, -1, -1, -1, -1, -1, -1]
	var saved_steps: Array = comp.get("steps", [])
	for i in range(mini(NUM_STEPS, saved_steps.size())):
		steps[i] = int(saved_steps[i])
	_refresh_staff()
	_grid_ctrl.queue_redraw()


func clear_melody() -> void:
	stop_playback()
	steps = [-1, -1, -1, -1, -1, -1, -1, -1]
	_refresh_staff()
	_grid_ctrl.queue_redraw()


func _apply_starter() -> void:
	stop_playback()
	var ch: Dictionary = CompositionEvaluator.CHALLENGES[challenge_id]
	var starter: Array = ch.get("starter", [])
	steps = [-1, -1, -1, -1, -1, -1, -1, -1]
	for i in range(mini(NUM_STEPS, starter.size())):
		steps[i] = int(starter[i])
	_refresh_staff()
	_grid_ctrl.queue_redraw()


func _cycle_timbre() -> void:
	var idx := TIMBRE_CYCLE.find(timbre)
	timbre = TIMBRE_CYCLE[(idx + 1) % TIMBRE_CYCLE.size()]
	_timbre_btn.text = "Sound: " + timbre.capitalize()
	AudioEngine.play_note(64 + octave_shift, 0.4, timbre)


func _cycle_octave() -> void:
	var prev_shift := octave_shift
	if octave_shift == 0:
		octave_shift = 12
		_oct_btn.text = "Octave: High (C5–C6)"
	elif octave_shift == 12:
		octave_shift = -12
		_oct_btn.text = "Octave: Low (C3–C4)"
	else:
		octave_shift = 0
		_oct_btn.text = "Octave: Mid (C4–C5)"
	var delta_shift := octave_shift - prev_shift
	for i in range(steps.size()):
		if steps[i] >= 0:
			steps[i] += delta_shift
	AudioEngine.play_note(60 + octave_shift, 0.35, timbre)
	_refresh_staff()
	_grid_ctrl.queue_redraw()


func stop_playback() -> void:
	_playing = false
	_play_step = -1
	if _play_btn != null:
		_play_btn.text = "PLAY MELODY"
		UITheme.style_button(_play_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15)
	if _grid_ctrl != null:
		_grid_ctrl.queue_redraw()


func _toggle_play() -> void:
	if _playing:
		stop_playback()
	else:
		_playing = true
		_play_step = -1
		_play_accum = 99.0 # Trigger step 0 immediately
		_play_btn.text = "STOP"
		UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 15)


func _process(delta: float) -> void:
	if not _playing:
		return
	var step_sec := (60.0 / maxf(50.0, bpm)) * 0.5 # Eighth/quarter brisk melody pulse
	_play_accum += delta
	if _play_accum >= step_sec:
		_play_accum = 0.0
		_play_step += 1
		if _play_step >= NUM_STEPS:
			stop_playback()
			return
		var m := steps[_play_step]
		if m >= 0:
			AudioEngine.play_note(m, step_sec * 1.15, timbre, 0.9)
		if backing_on and _play_step % 2 == 0:
			var ch: Dictionary = CompositionEvaluator.CHALLENGES[challenge_id]
			var backing: Array = ch.get("backing", [])
			var chord_idx := int(_play_step / 2)
			if chord_idx < backing.size():
				AudioEngine.play_chord(backing[chord_idx], step_sec * 2.1, "piano", 0.015)
		_grid_ctrl.queue_redraw()


func _on_check() -> void:
	var norm_steps: Array[int] = []
	for m in steps:
		norm_steps.append(m - octave_shift if m >= 0 else -1)
	var res := CompositionEvaluator.evaluate(norm_steps, challenge_id)
	if bool(res["passed"]):
		_toggle_play()
	composition_evaluated.emit(res)


func _on_save() -> void:
	var comp := CompositionEvaluator.save_composition(_title_input.text, challenge_id, steps.duplicate(), timbre, bpm)
	_title_input.text = ""
	AudioEngine.play_sfx_correct()
	composition_saved.emit(comp)


func _refresh_staff() -> void:
	if _staff == null:
		return
	var notes: Array[int] = []
	for m in steps:
		if m >= 0:
			notes.append(m)
	var clef_choice := "bass" if octave_shift < 0 else "treble"
	_staff.show_notes(notes, clef_choice)


func _get_grid_rect() -> Rect2:
	var left_w := 68.0
	var top_h := 22.0
	var s := _grid_ctrl.size
	return Rect2(left_w, top_h, maxf(100.0, s.x - left_w - 8.0), maxf(120.0, s.y - top_h - 8.0))


func _on_grid_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var gr := _get_grid_rect()
	if not gr.has_point(event.position):
		return
	var col := clampi(int(floor((event.position.x - gr.position.x) / (gr.size.x / float(NUM_STEPS)))), 0, NUM_STEPS - 1)
	var row := clampi(int(floor((event.position.y - gr.position.y) / (gr.size.y / float(PITCH_ROWS.size())))), 0, PITCH_ROWS.size() - 1)
	var midi := int(PITCH_ROWS[row]) + octave_shift

	if steps[col] == midi:
		steps[col] = -1
	else:
		steps[col] = midi
		AudioEngine.play_note(midi, 0.5, timbre, 0.9)
	_refresh_staff()
	_grid_ctrl.queue_redraw()


func _draw_grid() -> void:
	var s := _grid_ctrl.size
	var font := ThemeDB.fallback_font
	var gr := _get_grid_rect()
	var cell_w := gr.size.x / float(NUM_STEPS)
	var cell_h := gr.size.y / float(PITCH_ROWS.size())

	var ch: Dictionary = CompositionEvaluator.CHALLENGES[challenge_id]
	var scale: Array = ch["scale_midis"]
	var color_notes: Array = ch["color_notes"]
	var is_minor_mood := challenge_id in ["sad", "spooky"]

	_grid_ctrl.draw_rect(Rect2(Vector2.ZERO, s), Color("#262D40"), true)
	_grid_ctrl.draw_rect(Rect2(Vector2.ZERO, s), Color("#47516B"), false, 2.0)

	# Beat column headers (1..8)
	if font != null:
		for c in range(NUM_STEPS):
			var bx := gr.position.x + float(c) * cell_w
			var col_hdr := UITheme.YELLOW if c == _play_step else Color("#9AA8C7")
			_grid_ctrl.draw_string(font, Vector2(bx, 16.0), str(c + 1), HORIZONTAL_ALIGNMENT_CENTER, cell_w, 12, col_hdr)

	# Pitch rows
	for r in range(PITCH_ROWS.size()):
		var base_midi := int(PITCH_ROWS[r])
		var midi := base_midi + octave_shift
		var ry := gr.position.y + float(r) * cell_h
		var in_sc := scale.has(base_midi)
		var is_mood_star := color_notes.has(base_midi)

		# Highlight in-scale rows cleanly so learners see the scale pattern!
		var row_bg := Color("#2B3554") if in_sc else Color("#181E30")
		if is_mood_star and in_sc:
			row_bg = Color("#344168")
		_grid_ctrl.draw_rect(Rect2(gr.position.x, ry, gr.size.x, cell_h - 1.0), row_bg, true)

		# Note label on left (use flats Eb/Ab/Bb for Minor/Sad/Spooky clarity!)
		if font != null:
			var n_lbl := MusicTheory.midi_to_note_name(midi)
			if is_minor_mood:
				if n_lbl == "D#": n_lbl = "Eb"
				elif n_lbl == "G#": n_lbl = "Ab"
				elif n_lbl == "A#": n_lbl = "Bb"
			if posmod(midi, 12) == 0:
				n_lbl = MusicTheory.midi_to_full_name(midi)
			var lcol := MusicTheory.midi_to_color(midi).lightened(0.25) if in_sc else Color("#56627D")
			_grid_ctrl.draw_string(font, Vector2(8.0, ry + cell_h * 0.78), n_lbl + (" ★" if (is_mood_star and in_sc) else ""), HORIZONTAL_ALIGNMENT_LEFT, 56.0, 11, lcol)

	# Vertical beat dividers & active playhead highlight
	for c in range(NUM_STEPS):
		var cx := gr.position.x + float(c) * cell_w
		if c == _play_step:
			_grid_ctrl.draw_rect(Rect2(cx, gr.position.y, cell_w, gr.size.y), Color(1.0, 0.85, 0.2, 0.18), true)
		_grid_ctrl.draw_line(Vector2(cx, gr.position.y), Vector2(cx, gr.end.y), Color(1, 1, 1, 0.14 if c % 2 == 0 else 0.06), 1.5 if c % 2 == 0 else 1.0)

	# Draw placed melody note blocks
	for c in range(NUM_STEPS):
		var m := steps[c]
		if m < 0:
			continue
		var r_idx := PITCH_ROWS.find(m - octave_shift)
		if r_idx < 0:
			continue
		var rx := gr.position.x + float(c) * cell_w + 3.0
		var ry := gr.position.y + float(r_idx) * cell_h + 1.5
		var ncol := MusicTheory.midi_to_color(m)
		var rect := Rect2(rx, ry, cell_w - 6.0, cell_h - 3.0)
		_grid_ctrl.draw_rect(rect, ncol, true)
		_grid_ctrl.draw_rect(rect, Color.WHITE if c == _play_step else ncol.lightened(0.35), false, 2.0)
