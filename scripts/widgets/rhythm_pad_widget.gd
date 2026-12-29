class_name RhythmPadWidget
extends VBoxContainer

# Interactive beat timeline + big learner-friendly Drum/Clap Pad for Rhythm lessons.

signal pattern_finished(passed: bool, hits: int, total: int)

var _bpm: float = 84.0
var _target_beats: Array[float] = [0.0, 1.0, 2.0, 3.0]
var _total_beats: float = 4.0
var _hit_flags: Array[bool] = []
var _running := false
var _elapsed_beats := -4.0 # 4-beat count-in (-4 .. 0), then play (0 .. total_beats)
var _last_click_beat := -99
var _feedback_text := "Tap START, listen to 4 clicks, then tap the pad!"
var _pad_flash := 0.0

var _timeline: Control
var _status_lbl: Label
var _start_btn: Button
var _pad_btn: Button


func _ready() -> void:
	add_theme_constant_override("separation", 12)

	_status_lbl = UITheme.make_label(_feedback_text, 16, UITheme.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_status_lbl)

	_timeline = Control.new()
	_timeline.custom_minimum_size = Vector2(300, 74)
	_timeline.draw.connect(_draw_timeline)
	add_child(_timeline)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	add_child(btn_row)

	_start_btn = Button.new()
	_start_btn.text = "START BEAT"
	_start_btn.custom_minimum_size = Vector2(150, 56)
	UITheme.style_button(_start_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 17)
	_start_btn.pressed.connect(start_pattern)
	btn_row.add_child(_start_btn)

	_pad_btn = Button.new()
	_pad_btn.text = "TAP DRUM! (Space)"
	_pad_btn.custom_minimum_size = Vector2(210, 68)
	UITheme.style_button(_pad_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 20, 22)
	_pad_btn.pressed.connect(_on_tap)
	btn_row.add_child(_pad_btn)


func configure(bpm: float, beats: Array, total_beats: float = 4.0) -> void:
	_bpm = bpm
	_target_beats.clear()
	_hit_flags.clear()
	for b in beats:
		_target_beats.append(float(b))
		_hit_flags.append(false)
	_total_beats = total_beats
	_running = false
	_elapsed_beats = -4.0
	_last_click_beat = -99
	_feedback_text = "Press START BEAT, hear the 4 count-in clicks, then tap on each glowing circle!"
	if _status_lbl != null:
		_status_lbl.text = _feedback_text
	if _start_btn != null:
		_start_btn.disabled = false
	if _timeline != null:
		_timeline.queue_redraw()


func start_pattern() -> void:
	for i in range(_hit_flags.size()):
		_hit_flags[i] = false
	_running = true
	_elapsed_beats = -4.0
	_last_click_beat = -99
	_start_btn.disabled = true
	_feedback_text = "Count-in: 1... 2... 3... 4..."
	_status_lbl.text = _feedback_text
	_timeline.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_on_tap()
		get_viewport().set_input_as_handled()


func _on_tap() -> void:
	_pad_flash = 0.2
	AudioEngine.play_note(72, 0.14, "marimba", 0.75)
	if not _running:
		return

	if _elapsed_beats < -0.35:
		_feedback_text = "Wait for the count-in to finish!"
		_status_lbl.text = _feedback_text
		return

	# Match closest unhit target beat within generous learner-friendly ±0.34 beat window
	var best_idx := -1
	var best_err := 999.0
	for i in range(_target_beats.size()):
		if _hit_flags[i]:
			continue
		var err := absf(_elapsed_beats - _target_beats[i])
		if err < best_err:
			best_err = err
			best_idx = i

	if best_idx != -1 and best_err <= 0.34:
		_hit_flags[best_idx] = true
		_feedback_text = "PERFECT!" if best_err <= 0.15 else "NICE BEAT!"
		_status_lbl.text = _feedback_text
	else:
		_feedback_text = "A little off the beat — keep going!"
		_status_lbl.text = _feedback_text
	_timeline.queue_redraw()


func _process(delta: float) -> void:
	if _pad_flash > 0.0:
		_pad_flash = maxf(0.0, _pad_flash - delta)

	if not _running:
		return

	var beats_per_sec := _bpm / 60.0
	_elapsed_beats += delta * beats_per_sec

	# Metronome clicks on integer beats
	var curr_int := int(floor(_elapsed_beats))
	if curr_int > _last_click_beat and curr_int < int(_total_beats):
		_last_click_beat = curr_int
		var is_accent := posmod(curr_int, 4) == 0
		AudioEngine.play_click(is_accent)
		if curr_int < 0:
			_status_lbl.text = "Count-in: %d..." % (curr_int + 5)
		elif curr_int == 0:
			_status_lbl.text = "GO! Tap the glowing beats!"

	_timeline.queue_redraw()

	if _elapsed_beats >= _total_beats + 0.35:
		_running = false
		_start_btn.disabled = false
		var hits := 0
		for h in _hit_flags:
			if h:
				hits += 1
		var passed := hits >= maxi(1, int(ceil(float(_target_beats.size()) * 0.7)))
		_status_lbl.text = "You nailed %d / %d beats!" % [hits, _target_beats.size()]
		pattern_finished.emit(passed, hits, _target_beats.size())


func _draw_timeline() -> void:
	var s := _timeline.size
	var font := ThemeDB.fallback_font
	_timeline.draw_rect(Rect2(Vector2.ZERO, s), Color("#FFFFFF"), true)
	_timeline.draw_rect(Rect2(Vector2.ZERO, s), UITheme.BORDER_SOFT, false, 2.0)

	var pad := 34.0
	var line_y := s.y * 0.52
	var usable_w := maxf(80.0, s.x - pad * 2.0)

	# Measure track line
	_timeline.draw_line(Vector2(pad, line_y), Vector2(pad + usable_w, line_y), Color("#D5DFEE"), 5.0)

	# Beat tick marks (1, 2, 3, 4)
	for b in range(int(_total_beats)):
		var bx := pad + (float(b) / maxf(1.0, _total_beats)) * usable_w
		_timeline.draw_line(Vector2(bx, line_y - 14.0), Vector2(bx, line_y + 14.0), Color("#B8C5DA"), 2.0)
		if font != null:
			_timeline.draw_string(font, Vector2(bx - 4.0, s.y - 6.0), str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_MUTED)

	# Target beat circles
	for i in range(_target_beats.size()):
		var tb := _target_beats[i]
		var tx := pad + (tb / maxf(1.0, _total_beats)) * usable_w
		var col := UITheme.GREEN if _hit_flags[i] else UITheme.ORANGE
		_timeline.draw_circle(Vector2(tx, line_y), 14.0, col)
		_timeline.draw_arc(Vector2(tx, line_y), 14.0, 0.0, TAU, 20, Color.WHITE, 2.5)

	# Moving playhead during active play
	if _running and _elapsed_beats >= 0.0:
		var px := pad + clampf(_elapsed_beats / maxf(1.0, _total_beats), 0.0, 1.0) * usable_w
		_timeline.draw_line(Vector2(px, 10.0), Vector2(px, s.y - 18.0), UITheme.BLUE, 4.0)
		_timeline.draw_circle(Vector2(px, line_y), 6.0, UITheme.BLUE)
