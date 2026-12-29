class_name PianoWidget
extends Control

# Interactive custom-drawn Piano Keyboard widget (mouse, touch, and PC keyboard friendly).
# Supports single-note tapping, multi-note chord building, Boomwhacker learner colors, and guide dots.
# Scales fluidly from compact 360px mobile screens up to 1280x800 tablets and 1440x900+ desktops.

signal note_pressed(midi: int)
signal selection_changed(selected_midis: Array)

@export var start_midi: int = 60 # C4
@export var end_midi: int = 76   # E5 (10 white keys, 7 black keys)
@export var color_keys: bool = true
@export var show_labels: bool = true
@export var chord_select_mode: bool = false
@export var keyboard_input_enabled: bool = false

var selected_midis: Array[int] = []
var guide_midis: Array[int] = []
var highlight_correct: Array[int] = []
var highlight_wrong: Array[int] = []

var _pressed_timers: Dictionary = {} # midi -> remaining highlight sec
var _white_rects: Array[Dictionary] = [] # {midi, rect}
var _black_rects: Array[Dictionary] = [] # {midi, rect}
var _pulse_time := 0.0

const PC_KEY_MAP := {
	KEY_A: 60, KEY_W: 61, KEY_S: 62, KEY_E: 63, KEY_D: 64,
	KEY_F: 65, KEY_T: 66, KEY_G: 67, KEY_Y: 68, KEY_H: 69,
	KEY_U: 70, KEY_J: 71, KEY_K: 72, KEY_O: 73, KEY_L: 74,
	KEY_P: 75, KEY_SEMICOLON: 76,
}


func _ready() -> void:
	var min_h := custom_minimum_size.y if custom_minimum_size.y > 0.0 else 160.0
	custom_minimum_size = Vector2(0, min_h)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(_rebuild_layout)
	_rebuild_layout()


func set_range(new_start_midi: int, new_end_midi: int) -> void:
	start_midi = clampi(new_start_midi, 24, 96)
	end_midi = clampi(maxi(new_start_midi + 12, new_end_midi), 36, 108)
	_rebuild_layout()


func reset_state() -> void:
	selected_midis.clear()
	guide_midis.clear()
	highlight_correct.clear()
	highlight_wrong.clear()
	_pressed_timers.clear()
	queue_redraw()


func set_guides(midis: Array) -> void:
	guide_midis.clear()
	for m in midis:
		guide_midis.append(int(m))
	queue_redraw()


func set_selected(midis: Array) -> void:
	selected_midis.clear()
	for m in midis:
		selected_midis.append(int(m))
	queue_redraw()


func flash_note(midi: int, duration: float = 0.35) -> void:
	_pressed_timers[midi] = duration
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	var changed := not guide_midis.is_empty()
	var keys := _pressed_timers.keys()
	for k in keys:
		var t: float = float(_pressed_timers[k]) - delta
		if t <= 0.0:
			_pressed_timers.erase(k)
		else:
			_pressed_timers[k] = t
		changed = true
	if changed:
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not keyboard_input_enabled or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode
		if PC_KEY_MAP.has(code):
			var midi: int = int(PC_KEY_MAP[code])
			if midi >= start_midi and midi <= end_midi:
				_trigger_midi(midi)
				get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var midi := _hit_test(event.position)
		if midi >= 0:
			_trigger_midi(midi)


func _trigger_midi(midi: int) -> void:
	_pressed_timers[midi] = 0.28
	AudioEngine.play_note(midi, 0.85, "piano", 0.85)
	if chord_select_mode:
		if selected_midis.has(midi):
			selected_midis.erase(midi)
		else:
			selected_midis.append(midi)
			selected_midis.sort()
		selection_changed.emit(selected_midis.duplicate())
	note_pressed.emit(midi)
	queue_redraw()


func _hit_test(pos: Vector2) -> int:
	# Check black keys first since they sit on top of white keys
	for bk in _black_rects:
		if (bk["rect"] as Rect2).has_point(pos):
			return int(bk["midi"])
	for wk in _white_rects:
		if (wk["rect"] as Rect2).has_point(pos):
			return int(wk["midi"])
	return -1


func _rebuild_layout() -> void:
	_white_rects.clear()
	_black_rects.clear()
	var white_midis: Array[int] = []
	for m in range(start_midi, end_midi + 1):
		if not MusicTheory.is_black_key(m):
			white_midis.append(m)

	if white_midis.is_empty():
		return

	var pad := 4.0 if size.x < 380.0 else 6.0
	var avail_w := maxf(10.0, size.x - pad * 2.0)
	var avail_h := maxf(10.0, size.y - pad * 2.0)
	var white_w := avail_w / float(white_midis.size())
	var key_gap := 0.75 if white_w < 22.0 else 1.5
	var black_w := white_w * 0.62
	var black_h := avail_h * 0.58

	var white_x_by_midi: Dictionary = {}
	for i in range(white_midis.size()):
		var m := white_midis[i]
		var rx := pad + float(i) * white_w
		white_x_by_midi[m] = rx
		_white_rects.append({
			"midi": m,
			"rect": Rect2(rx + key_gap, pad, maxf(4.0, white_w - key_gap * 2.0), avail_h),
		})

	for m in range(start_midi, end_midi + 1):
		if MusicTheory.is_black_key(m):
			var prev_white := m - 1
			if white_x_by_midi.has(prev_white):
				var bx := float(white_x_by_midi[prev_white]) + white_w - black_w * 0.5
				_black_rects.append({
					"midi": m,
					"rect": Rect2(bx, pad, black_w, black_h),
				})
	queue_redraw()


func _draw() -> void:
	if _white_rects.is_empty():
		_rebuild_layout()

	# Outer warm walnut wood piano chassis
	var bg_rect := Rect2(Vector2.ZERO, size)
	draw_rect(bg_rect, Color("#3B2E28"), true)
	draw_rect(bg_rect, Color("#261D19"), false, 2.5)

	var font: Font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	# Draw white keys
	for wk in _white_rects:
		var m: int = int(wk["midi"])
		var r: Rect2 = wk["rect"]
		var wk_w := r.size.x
		var is_pressed := _pressed_timers.has(m)
		var is_selected := selected_midis.has(m)
		var note_col := MusicTheory.midi_to_color(m)

		var fill := Color("#FFFDF8")
		if highlight_correct.has(m):
			fill = Color("#D5EBD7")
		elif highlight_wrong.has(m):
			fill = Color("#F5D3D3")
		elif is_selected:
			fill = note_col.lightened(0.52)
		elif is_pressed:
			fill = Color("#EFE7D6")

		draw_rect(r, fill, true)
		var lip_h := 5.0 if r.size.y < 140.0 else 7.0
		var strip_h := 5.0 if wk_w < 22.0 else 7.0
		var strip_inset := 1.0 if wk_w < 22.0 else 3.0
		# Key shadow bottom lip
		draw_rect(Rect2(r.position.x, r.end.y - lip_h, wk_w, lip_h), Color("#E0D5C1"), true)
		if color_keys:
			draw_rect(Rect2(r.position.x + strip_inset, r.end.y - lip_h - strip_h, maxf(2.0, wk_w - strip_inset * 2.0), strip_h), note_col, true)
		draw_rect(r, Color("#CBBDA6"), false, 1.0 if wk_w < 22.0 else 1.5)

		if is_selected:
			draw_rect(r.grow(-1.5 if wk_w < 22.0 else -2.0), note_col, false, 2.5 if wk_w < 22.0 else 3.5)

		if guide_midis.has(m) and not is_selected:
			var dot_r := clampf(wk_w * 0.24, 3.2, 7.0)
			var halo_r := dot_r + 1.8 + pulse * clampf(wk_w * 0.08, 0.8, 3.0)
			var dot_y := r.end.y - (36.0 if wk_w < 22.0 else 44.0)
			var dot_pos := Vector2(r.position.x + wk_w * 0.5, dot_y)
			draw_circle(dot_pos, halo_r, Color(note_col.r, note_col.g, note_col.b, 0.35))
			draw_circle(dot_pos, dot_r, note_col)

		if show_labels and font != null:
			var is_c := (posmod(m, 12) == 0)
			if wk_w >= 13.0 or is_c:
				var lbl := MusicTheory.midi_to_full_name(m) if (is_c and wk_w >= 16.0) else MusicTheory.midi_to_note_name(m)
				var fsize := 9
				if wk_w >= 26.0:
					fsize = clampi(int(wk_w * (0.31 if is_c else 0.36)), 10, 15)
				elif wk_w >= 16.0:
					fsize = clampi(int(wk_w * (0.40 if is_c else 0.48)), 8, 11)
				else:
					fsize = 8
				var label_y := r.end.y - (lip_h + strip_h + 5.0 if color_keys else lip_h + 6.0)
				draw_string(
					font,
					Vector2(r.position.x, label_y),
					lbl,
					HORIZONTAL_ALIGNMENT_CENTER,
					wk_w,
					fsize,
					UITheme.RED if is_c else UITheme.TEXT_DARK
				)

	# Draw black keys
	for bk in _black_rects:
		var m: int = int(bk["midi"])
		var r: Rect2 = bk["rect"]
		var is_pressed := _pressed_timers.has(m)
		var is_selected := selected_midis.has(m)
		var note_col := MusicTheory.midi_to_color(m)

		var fill := Color("#232B3A")
		if highlight_correct.has(m):
			fill = Color("#46A302")
		elif highlight_wrong.has(m):
			fill = Color("#D43535")
		elif is_selected:
			fill = note_col
		elif is_pressed:
			fill = Color("#3D4E6B")

		draw_rect(r, fill, true)
		if r.size.x > 6.0 and r.size.y > 14.0:
			draw_rect(Rect2(r.position.x + 1.5, r.position.y + 2.0, r.size.x - 3.0, r.size.y - 10.0), fill.lightened(0.1), true)
		draw_rect(r, Color("#111722"), false, 1.0 if r.size.x < 14.0 else 1.5)

		if guide_midis.has(m) and not is_selected:
			var bdot_r := clampf(r.size.x * 0.28, 2.4, 5.5)
			var bhalo_r := bdot_r + 1.4 + pulse * clampf(r.size.x * 0.10, 0.6, 2.2)
			var dot_pos := Vector2(r.position.x + r.size.x * 0.5, r.end.y - maxf(10.0, bdot_r * 2.4))
			draw_circle(dot_pos, bhalo_r, Color(note_col.r, note_col.g, note_col.b, 0.5))
			draw_circle(dot_pos, bdot_r, Color.WHITE)
