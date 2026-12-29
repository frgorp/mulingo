class_name PianoWidget
extends Control

# Interactive custom-drawn Piano Keyboard widget (mouse, touch, and PC keyboard friendly).
# Supports single-note tapping, true multi-touch chords (2-5 fingers via InputEventScreenTouch),
# multi-note chord building with a soft "Harmony Roll" preview, Boomwhacker learner colors,
# guide dots and Piano Finger Number badges (1-5).
# Scales fluidly from compact 360px mobile screens (with a finger-playable 1-octave window + octave pills,
# auto-widening to frame every chord tone of wide chords like G4-B4-D5) up to 1280x800 tablets and desktops.

signal note_pressed(midi: int)
signal selection_changed(selected_midis: Array)

const MOBILE_NARROW_WIDTH := 520.0
const MOBILE_ONE_OCTAVE_WIDTH := 480.0
const MOBILE_OCT_BAR_H := 36.0
const CHORD_FRAME_MIN_WHITE := 8
const CHORD_FRAME_MAX_WHITE := 10
const EMULATED_DEVICE_ID := -1 # InputEvent.DEVICE_ID_EMULATION (mouse<->touch emulation)

@export var start_midi: int = 60 # C4
@export var end_midi: int = 76   # E5 (10 white keys, 7 black keys)
@export var color_keys: bool = true
@export var show_labels: bool = true
@export var chord_select_mode: bool = false
@export var keyboard_input_enabled: bool = false
@export var auto_mobile_one_octave: bool = true
@export var harmony_roll_enabled: bool = true

var selected_midis: Array[int] = []
var guide_midis: Array[int] = []
var highlight_correct: Array[int] = []
var highlight_wrong: Array[int] = []
var finger_hints: Dictionary = {} # midi (int) -> finger label (String, e.g. "1", "3", "5")

var _touch_midis: Dictionary = {} # finger index (int) -> held midi (int)
var _roll_serial: int = 0
var _frame_manual: bool = false # learner tapped an octave pill while a wide-chord frame was active

var _pressed_timers: Dictionary = {} # midi -> remaining highlight sec
var _white_rects: Array[Dictionary] = [] # {midi, rect}
var _black_rects: Array[Dictionary] = [] # {midi, rect}
var _pulse_time := 0.0
var _pulse_redraw_accum := 0.0

var _mobile_view_start: int = 60
var _mobile_oct_offset: int = 0
var _oct_prev_rect: Rect2 = Rect2()
var _oct_next_rect: Rect2 = Rect2()
var _oct_prev_hit: Rect2 = Rect2()
var _oct_next_hit: Rect2 = Rect2()
var _oct_can_prev: bool = false
var _oct_can_next: bool = false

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
	_mobile_view_start = _default_mobile_start()
	_mobile_oct_offset = _mobile_view_start - start_midi
	resized.connect(_rebuild_layout)
	_rebuild_layout()


func set_range(new_start_midi: int, new_end_midi: int) -> void:
	start_midi = clampi(new_start_midi, 24, 96)
	end_midi = clampi(maxi(new_start_midi + 12, new_end_midi), 36, 108)
	var min_s := _min_mobile_start()
	var max_s := _max_mobile_start()
	if _mobile_view_start < min_s or _mobile_view_start > max_s:
		_mobile_view_start = _default_mobile_start()
	_mobile_oct_offset = _mobile_view_start - start_midi
	_frame_manual = false
	if not guide_midis.is_empty():
		_center_mobile_window_on(guide_midis)
	elif not selected_midis.is_empty():
		_center_mobile_window_on(selected_midis)
	_rebuild_layout()


func reset_state() -> void:
	selected_midis.clear()
	guide_midis.clear()
	highlight_correct.clear()
	highlight_wrong.clear()
	_pressed_timers.clear()
	_touch_midis.clear()
	finger_hints.clear()
	_frame_manual = false
	cancel_harmony_roll()
	if _is_mobile_one_octave_active():
		_rebuild_layout()
	queue_redraw()


func set_guides(midis: Array) -> void:
	var prev: Array[int] = guide_midis.duplicate()
	guide_midis.clear()
	for m in midis:
		guide_midis.append(int(m))
	if prev != guide_midis:
		_frame_manual = false
	if not guide_midis.is_empty():
		_center_mobile_window_on(guide_midis)
	if _is_mobile_one_octave_active():
		_rebuild_layout()
	queue_redraw()


# Piano Finger Numbers (1 = thumb ... 5 = pinky) drawn as subtle numbered badges on hinted keys.
func set_finger_hints(hints: Dictionary) -> void:
	finger_hints.clear()
	for k in hints.keys():
		var lbl: String = str(hints[k]).strip_edges()
		if not lbl.is_empty():
			finger_hints[int(k)] = lbl
	queue_redraw()


# Midis currently held down by touch fingers (multi-touch chords).
func get_held_midis() -> Array[int]:
	var out: Array[int] = []
	for k in _touch_midis.keys():
		var mv: int = int(_touch_midis[k])
		if not out.has(mv):
			out.append(mv)
	out.sort()
	return out


func cancel_harmony_roll() -> void:
	_roll_serial += 1


func set_targets(midis: Array) -> void:
	set_guides(midis)


func set_highlight(midis: Array) -> void:
	highlight_correct.clear()
	for m in midis:
		highlight_correct.append(int(m))
	if not highlight_correct.is_empty():
		_center_mobile_window_on(highlight_correct)
	queue_redraw()


func set_selected(midis: Array) -> void:
	selected_midis.clear()
	for m in midis:
		selected_midis.append(int(m))
	if not selected_midis.is_empty():
		_center_mobile_window_on(selected_midis)
	if _is_mobile_one_octave_active():
		_rebuild_layout()
	queue_redraw()


func flash_note(midi: int, duration: float = 0.35) -> void:
	_pressed_timers[midi] = duration
	queue_redraw()


func get_visible_midi_range() -> Vector2i:
	return _get_effective_range()


func shift_mobile_octave(dir: int) -> void:
	if not _is_mobile_one_octave_active():
		return
	var frame := _compute_chord_frame()
	if frame.x >= 0:
		# Learner takes manual control: drop the wide-chord frame and continue from its position
		_frame_manual = true
		_mobile_view_start = clampi(_snap_to_white_key(frame.x, true), _min_mobile_start(), _max_mobile_start())
		_mobile_oct_offset = _mobile_view_start - start_midi
	var min_s := _min_mobile_start()
	var max_s := _max_mobile_start()
	var next_s := _mobile_view_start
	if dir < 0:
		next_s = _snap_to_white_key(clampi(_mobile_view_start - 12, min_s, max_s), true)
		if next_s == _mobile_view_start:
			next_s = min_s
	elif dir > 0:
		next_s = _snap_to_white_key(clampi(_mobile_view_start + 12, min_s, max_s), false)
		if next_s > max_s:
			next_s = max_s
		if next_s == _mobile_view_start:
			next_s = max_s
	next_s = clampi(next_s, min_s, max_s)
	if next_s != _mobile_view_start:
		_mobile_view_start = next_s
		_mobile_oct_offset = _mobile_view_start - start_midi
		AudioEngine.play_sfx_tap()
		_rebuild_layout()


func _is_narrow_mobile() -> bool:
	return size.x > 1.0 and size.x < MOBILE_NARROW_WIDTH


func _is_mobile_one_octave_active() -> bool:
	return auto_mobile_one_octave and size.x > 1.0 and size.x < MOBILE_ONE_OCTAVE_WIDTH and (end_midi - start_midi) > 14


func _snap_to_white_key(midi: int, prefer_down: bool = true) -> int:
	if not MusicTheory.is_black_key(midi):
		return midi
	return midi - 1 if prefer_down else midi + 1


func _min_mobile_start() -> int:
	return clampi(_snap_to_white_key(start_midi, false), start_midi, end_midi)


func _max_mobile_start() -> int:
	var raw_max := maxi(start_midi, end_midi - 12)
	var snapped := _snap_to_white_key(raw_max, true)
	return clampi(snapped, _min_mobile_start(), raw_max)


func _default_mobile_start() -> int:
	var min_s := _min_mobile_start()
	var max_s := _max_mobile_start()
	for pref in [60, 48, 72]:
		if pref >= min_s and pref <= max_s and pref + 12 <= end_midi:
			return pref
	return min_s


func _count_white_keys(lo: int, hi: int) -> int:
	var n := 0
	for m in range(lo, hi + 1):
		if not MusicTheory.is_black_key(m):
			n += 1
	return n


# Notes the mobile frame should keep fully visible (guides take priority so tapping never re-frames mid-chord).
func _chord_frame_focus() -> Array[int]:
	var out: Array[int] = []
	var src: Array[int] = guide_midis if not guide_midis.is_empty() else (selected_midis if chord_select_mode else ([] as Array[int]))
	for mv in src:
		if mv >= start_midi and mv <= end_midi and not out.has(mv):
			out.append(mv)
	out.sort()
	return out


# Returns the un-shifted wide-chord frame [lo, hi] or (-1, -1) when the classic 1-octave window applies.
func _compute_chord_frame_base() -> Vector2i:
	var none := Vector2i(-1, -1)
	var focus := _chord_frame_focus()
	var wide_guides: bool = guide_midis.size() >= 3 and not focus.is_empty() and (floori(float(focus[0]) / 12.0) != floori(float(focus[focus.size() - 1]) / 12.0))
	if not chord_select_mode and not wide_guides:
		return none
	if chord_select_mode and guide_midis.is_empty() and _count_white_keys(start_midi, end_midi) <= CHORD_FRAME_MAX_WHITE:
		# Whole keyboard fits (e.g. C4-E5): keep it rock-steady while the learner taps chord tones
		return Vector2i(_snap_to_white_key(start_midi, false), _snap_to_white_key(end_midi, true))

	var lo: int
	var hi: int
	if focus.is_empty():
		# Chord mode with no guides (Bridge / Sight-Read): show as much as fits (up to 10 white keys)
		if _count_white_keys(start_midi, end_midi) <= CHORD_FRAME_MAX_WHITE:
			return Vector2i(_snap_to_white_key(start_midi, false), _snap_to_white_key(end_midi, true))
		lo = clampi(_snap_to_white_key(_default_mobile_start(), true), start_midi, end_midi)
		hi = lo
	else:
		if focus[focus.size() - 1] - focus[0] > 16:
			return none # Spans wider than 10 white keys: fall back to the 1-octave window
		lo = focus[0] - 1
		hi = focus[focus.size() - 1] + 1

	lo = maxi(start_midi, _snap_to_white_key(lo, true))
	hi = mini(end_midi, _snap_to_white_key(hi, false))
	# Expand symmetrically (alternating up/down) to at least one full octave of white keys
	var guard := 0
	while _count_white_keys(lo, hi) < CHORD_FRAME_MIN_WHITE and guard < 24:
		guard += 1
		var grew := false
		if guard % 2 == 1 and hi < end_midi:
			hi = mini(end_midi, _snap_to_white_key(hi + 1, false))
			grew = true
		elif lo > start_midi:
			lo = maxi(start_midi, _snap_to_white_key(lo - 1, true))
			grew = true
		elif hi < end_midi:
			hi = mini(end_midi, _snap_to_white_key(hi + 1, false))
			grew = true
		if not grew:
			break
	if _count_white_keys(lo, hi) > CHORD_FRAME_MAX_WHITE:
		return none
	return Vector2i(lo, hi)


func _compute_chord_frame() -> Vector2i:
	if _frame_manual:
		return Vector2i(-1, -1)
	return _compute_chord_frame_base()


func _get_effective_range() -> Vector2i:
	if not _is_mobile_one_octave_active():
		return Vector2i(start_midi, end_midi)
	var frame := _compute_chord_frame()
	if frame.x >= 0:
		return frame
	var min_s := _min_mobile_start()
	var max_s := _max_mobile_start()
	var v_start := clampi(_snap_to_white_key(_mobile_view_start, true), min_s, max_s)
	var v_end := mini(end_midi, v_start + 12)
	return Vector2i(v_start, v_end)


func _center_mobile_window_on(midis: Array) -> void:
	if (end_midi - start_midi) <= 14 or midis.is_empty():
		return
	var min_s := _min_mobile_start()
	var max_s := _max_mobile_start()
	var cur_s := clampi(_mobile_view_start, min_s, max_s)
	var cur_e := mini(end_midi, cur_s + 12)

	var valid: Array[int] = []
	for raw_m in midis:
		var mv := int(raw_m)
		if mv >= start_midi and mv <= end_midi:
			valid.append(mv)
	if valid.is_empty():
		return

	var lo := valid[0]
	var hi := valid[0]
	for mv in valid:
		lo = mini(lo, mv)
		hi = maxi(hi, mv)

	# Keep current window steady if all target/guide notes already fit cleanly inside it
	if lo >= cur_s and hi <= cur_e:
		return

	# For wide two-hand chords spanning > 1 octave, center on the primary (first) note
	if hi - lo > 12:
		lo = valid[0]
		hi = valid[0]

	var chosen := -1
	# Prefer a musical C-to-C octave whenever it contains the full target/chord
	for c_anchor in [60, 48, 72, 36, 84]:
		if c_anchor >= min_s and c_anchor <= max_s and c_anchor + 12 <= end_midi:
			if lo >= c_anchor and hi <= c_anchor + 12:
				chosen = c_anchor
				break

	if chosen < 0:
		var center_mid := int(floor(float(lo + hi) * 0.5))
		var target_s := clampi(center_mid - 6, min_s, max_s)
		target_s = mini(target_s, lo)
		target_s = maxi(target_s, hi - 12)
		target_s = clampi(target_s, min_s, max_s)
		var snapped_dn := clampi(_snap_to_white_key(target_s, true), min_s, max_s)
		var snapped_up := clampi(_snap_to_white_key(target_s, false), min_s, max_s)
		if lo >= snapped_dn and hi <= mini(end_midi, snapped_dn + 12):
			chosen = snapped_dn
		elif lo >= snapped_up and hi <= mini(end_midi, snapped_up + 12):
			chosen = snapped_up
		else:
			chosen = snapped_dn

	if chosen != _mobile_view_start:
		_mobile_view_start = chosen
		_mobile_oct_offset = _mobile_view_start - start_midi
		if _is_mobile_one_octave_active():
			_rebuild_layout()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var has_pressed := not _pressed_timers.is_empty()
	var changed := false
	if has_pressed:
		var keys := _pressed_timers.keys()
		for k in keys:
			var t: float = float(_pressed_timers[k]) - delta
			if t <= 0.0:
				_pressed_timers.erase(k)
			else:
				_pressed_timers[k] = t
			changed = true
	if not guide_midis.is_empty():
		_pulse_time += delta
		_pulse_redraw_accum += delta
		if changed or _pulse_redraw_accum >= (1.0 / 15.0):
			_pulse_redraw_accum = 0.0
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


# Returns true when the press landed on the mobile octave bar (and was handled there).
func _handle_oct_bar_press(pos: Vector2) -> bool:
	if not _is_mobile_one_octave_active():
		return false
	if _oct_can_prev and _oct_prev_hit.has_point(pos):
		shift_mobile_octave(-1)
		return true
	if _oct_can_next and _oct_next_hit.has_point(pos):
		shift_mobile_octave(1)
		return true
	return pos.y < MOBILE_OCT_BAR_H


func _gui_input(event: InputEvent) -> void:
	# True multi-touch: every finger index is tracked independently so 2-5 fingers can press chords at once.
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == EMULATED_DEVICE_ID:
			return # Touch emulated from a desktop mouse: the mouse path below handles it
		if st.pressed:
			if _handle_oct_bar_press(st.position):
				accept_event()
				return
			var tm := _hit_test(st.position)
			if tm >= 0:
				_touch_midis[st.index] = tm
				_trigger_midi(tm)
				accept_event()
		else:
			if _touch_midis.has(st.index):
				_touch_midis.erase(st.index)
				queue_redraw()
				accept_event()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == EMULATED_DEVICE_ID or not _touch_midis.has(sd.index):
			return
		var dm := _hit_test(sd.position)
		if dm >= 0 and dm != int(_touch_midis[sd.index]):
			_touch_midis[sd.index] = dm
			if not chord_select_mode:
				# Finger glissando across keys in free-play / melody modes
				_trigger_midi(dm)
			else:
				queue_redraw()
		accept_event()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == EMULATED_DEVICE_ID:
			return # Mouse emulated from a touchscreen: the ScreenTouch path above already handled it
		if _handle_oct_bar_press(event.position):
			accept_event()
			return
		var midi := _hit_test(event.position)
		if midi >= 0:
			_trigger_midi(midi)


func _trigger_midi(midi: int) -> void:
	_pressed_timers[midi] = 0.28
	AudioEngine.play_note(midi, 0.85, "piano", 0.85)
	if chord_select_mode:
		var added := false
		if selected_midis.has(midi):
			selected_midis.erase(midi)
		else:
			selected_midis.append(midi)
			selected_midis.sort()
			added = true
		if added and selected_midis.size() >= 2:
			_schedule_harmony_roll()
		else:
			cancel_harmony_roll()
		selection_changed.emit(selected_midis.duplicate())
	note_pressed.emit(midi)
	queue_redraw()


# Harmony Roll Preview: after the 2nd/3rd key is added, gently arpeggiate the growing chord so learners
# HEAR the triad assemble. Debounced so a 3-finger multi-touch press rolls once, not three times.
func _schedule_harmony_roll() -> void:
	if not harmony_roll_enabled or not is_inside_tree():
		return
	_roll_serial += 1
	var serial := _roll_serial
	get_tree().create_timer(0.16).timeout.connect(func():
		if not is_instance_valid(self) or serial != _roll_serial or not is_inside_tree():
			return
		if not chord_select_mode or selected_midis.size() < 2:
			return
		var notes: Array[int] = selected_midis.duplicate()
		notes.sort()
		for i in range(notes.size()):
			var nm: int = notes[i]
			if i == 0:
				AudioEngine.play_note(nm, 0.95, "piano", 0.42)
			else:
				get_tree().create_timer(0.075 * float(i)).timeout.connect(func():
					if is_instance_valid(self) and serial == _roll_serial:
						AudioEngine.play_note(nm, 0.95 - 0.06 * float(i), "piano", 0.42)
				)
	)


func _hit_test(pos: Vector2) -> int:
	# Check black keys first since they sit on top of white keys.
	# On narrow mobile viewports, slightly widen black-key touch targets for thumb accuracy.
	var narrow := _is_narrow_mobile()
	var expand_x := 3.5 if narrow else 0.0
	var expand_b := 5.0 if narrow else 0.0
	var best_bk := -1
	var best_bk_dist := 1e9
	for bk in _black_rects:
		var r: Rect2 = bk["rect"]
		var hit_r := r.grow_individual(expand_x, 0.0, expand_x, expand_b)
		if hit_r.has_point(pos):
			var d := absf(pos.x - (r.position.x + r.size.x * 0.5))
			if d < best_bk_dist:
				best_bk_dist = d
				best_bk = int(bk["midi"])
	if best_bk >= 0:
		return best_bk

	for wk in _white_rects:
		if (wk["rect"] as Rect2).has_point(pos):
			return int(wk["midi"])
	return -1


func _rebuild_layout() -> void:
	_white_rects.clear()
	_black_rects.clear()

	var narrow := _is_narrow_mobile()
	var one_oct := _is_mobile_one_octave_active()
	if narrow:
		var min_h := 172.0 if one_oct else 156.0
		if custom_minimum_size.y < min_h:
			custom_minimum_size = Vector2(custom_minimum_size.x, min_h)

	var eff := _get_effective_range()
	var eff_start := eff.x
	var eff_end := eff.y

	var white_midis: Array[int] = []
	for m in range(eff_start, eff_end + 1):
		if not MusicTheory.is_black_key(m):
			white_midis.append(m)

	if white_midis.is_empty():
		return

	var pad := 4.0 if size.x < 400.0 else 6.0
	var key_top := (MOBILE_OCT_BAR_H + 2.0) if one_oct else pad
	var avail_w := maxf(10.0, size.x - pad * 2.0)
	var avail_h := maxf(10.0, size.y - key_top - pad)
	var white_w := avail_w / float(white_midis.size())
	var key_gap := 0.75 if white_w < 22.0 else 1.5
	var black_w := white_w * (0.66 if narrow else 0.62)
	var black_h := avail_h * (0.58 if narrow else 0.58)

	if one_oct:
		var pill_w := clampf(size.x * 0.24, 72.0, 88.0)
		var pill_h := MOBILE_OCT_BAR_H - 8.0
		_oct_prev_rect = Rect2(pad, 4.0, pill_w, pill_h)
		_oct_next_rect = Rect2(size.x - pad - pill_w, 4.0, pill_w, pill_h)
		_oct_prev_hit = Rect2(0.0, 0.0, pill_w + pad + 12.0, MOBILE_OCT_BAR_H + 2.0)
		_oct_next_hit = Rect2(size.x - pill_w - pad - 12.0, 0.0, pill_w + pad + 12.0, MOBILE_OCT_BAR_H + 2.0)
		_oct_can_prev = eff_start > _min_mobile_start()
		_oct_can_next = eff_end < end_midi
	else:
		_oct_prev_rect = Rect2()
		_oct_next_rect = Rect2()
		_oct_prev_hit = Rect2()
		_oct_next_hit = Rect2()
		_oct_can_prev = false
		_oct_can_next = false

	var white_x_by_midi: Dictionary = {}
	for i in range(white_midis.size()):
		var m := white_midis[i]
		var rx := pad + float(i) * white_w
		white_x_by_midi[m] = rx
		_white_rects.append({
			"midi": m,
			"rect": Rect2(rx + key_gap, key_top, maxf(4.0, white_w - key_gap * 2.0), avail_h),
		})

	for m in range(eff_start, eff_end + 1):
		if MusicTheory.is_black_key(m):
			var prev_white := m - 1
			if white_x_by_midi.has(prev_white):
				var bx := float(white_x_by_midi[prev_white]) + white_w - black_w * 0.5
				_black_rects.append({
					"midi": m,
					"rect": Rect2(bx, key_top, black_w, black_h),
				})
	queue_redraw()


func _draw_pill_button(rect: Rect2, label: String, font: Font, enabled: bool, has_guide_hint: bool) -> void:
	var sb := StyleBoxFlat.new()
	if enabled:
		sb.bg_color = Color("#5A463B") if not has_guide_hint else UITheme.ORANGE
		sb.border_color = Color("#876D5C") if not has_guide_hint else UITheme.YELLOW
	else:
		sb.bg_color = Color("#342822")
		sb.border_color = Color("#463730")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)

	var col := Color("#FFF7E8") if enabled else Color("#8A7A6E")
	var fsize := 13
	var ascent := font.get_ascent(fsize)
	var descent := font.get_descent(fsize)
	var baseline_y := rect.position.y + (rect.size.y + ascent - descent) * 0.5
	draw_string(
		font,
		Vector2(rect.position.x, baseline_y),
		label,
		HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x,
		fsize,
		col
	)


func _draw() -> void:
	if _white_rects.is_empty():
		_rebuild_layout()

	# Outer warm walnut wood piano chassis
	var bg_rect := Rect2(Vector2.ZERO, size)
	draw_rect(bg_rect, Color("#3B2E28"), true)
	draw_rect(bg_rect, Color("#261D19"), false, 2.5)

	var font: Font = UITheme.get_display_font()
	if font == null:
		font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0)
	var narrow := _is_narrow_mobile()
	var one_oct := _is_mobile_one_octave_active()
	var held: Array[int] = get_held_midis()

	# Slim mobile 1-octave switcher top bar (◀ Oct | C4 – C5 | Oct ▶)
	if one_oct:
		var eff := _get_effective_range()
		draw_rect(Rect2(2.0, 2.0, maxf(0.0, size.x - 4.0), MOBILE_OCT_BAR_H - 1.0), Color("#2D221D"), true)
		draw_line(Vector2(2.0, MOBILE_OCT_BAR_H), Vector2(size.x - 2.0, MOBILE_OCT_BAR_H), Color("#5A473D"), 1.5)

		var guide_left := false
		var guide_right := false
		for gm in guide_midis:
			if gm < eff.x:
				guide_left = true
			elif gm > eff.y:
				guide_right = true

		_draw_pill_button(_oct_prev_rect, "◀ Oct", font, _oct_can_prev, guide_left)
		_draw_pill_button(_oct_next_rect, "Oct ▶", font, _oct_can_next, guide_right)

		var range_txt := "%s – %s" % [MusicTheory.midi_to_full_name(eff.x), MusicTheory.midi_to_full_name(eff.y)]
		var mid_x := _oct_prev_rect.end.x + 4.0
		var mid_w := maxf(10.0, _oct_next_rect.position.x - mid_x - 4.0)
		var rfsize := 13
		var r_baseline := 4.0 + ((MOBILE_OCT_BAR_H - 8.0) + font.get_ascent(rfsize) - font.get_descent(rfsize)) * 0.5
		draw_string(
			font,
			Vector2(mid_x, r_baseline),
			range_txt,
			HORIZONTAL_ALIGNMENT_CENTER,
			mid_w,
			rfsize,
			Color("#F8EFE0")
		)

	# Draw white keys
	for wk in _white_rects:
		var m: int = int(wk["midi"])
		var r: Rect2 = wk["rect"]
		var wk_w := r.size.x
		var is_pressed := _pressed_timers.has(m) or held.has(m)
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
		var lip_h := 5.0 if r.size.y < 130.0 else 7.0
		var strip_h := 5.0 if wk_w < 22.0 else 7.0
		var strip_inset := 1.0 if wk_w < 22.0 else 3.0
		# Key shadow bottom lip
		draw_rect(Rect2(r.position.x, r.end.y - lip_h, wk_w, lip_h), Color("#E0D5C1"), true)
		if color_keys:
			draw_rect(Rect2(r.position.x + strip_inset, r.end.y - lip_h - strip_h, maxf(2.0, wk_w - strip_inset * 2.0), strip_h), note_col, true)
		draw_rect(r, Color("#CBBDA6"), false, 1.0 if wk_w < 22.0 else 1.5)

		if is_selected:
			draw_rect(r.grow(-1.5 if wk_w < 22.0 else -2.0), note_col, false, 2.5 if wk_w < 22.0 else 3.5)

		var has_finger: bool = finger_hints.has(m)
		var is_guided: bool = guide_midis.has(m) and not is_selected
		var dot_y := r.end.y - (38.0 if wk_w < 24.0 else 46.0)
		var dot_pos := Vector2(r.position.x + wk_w * 0.5, dot_y)
		if is_guided:
			var dot_r := clampf(wk_w * 0.24, 3.6, 8.0)
			if has_finger:
				dot_r = clampf(wk_w * 0.27, 6.5, 10.0)
			var halo_r := dot_r + 2.0 + pulse * clampf(wk_w * 0.08, 0.8, 3.2)
			draw_circle(dot_pos, halo_r, Color(note_col.r, note_col.g, note_col.b, 0.35))
			draw_circle(dot_pos, dot_r, note_col)
			if has_finger:
				_draw_finger_badge(dot_pos, dot_r, str(finger_hints[m]), font, Color(0, 0, 0, 0), Color.WHITE, Color(0, 0, 0, 0))
		elif has_finger:
			var fb_r := clampf(wk_w * 0.25, 6.5, 9.5)
			_draw_finger_badge(dot_pos, fb_r, str(finger_hints[m]), font, Color("#FFF7E8"), UITheme.TEXT_DARK, Color("#8C7462"))

		if show_labels and font != null:
			var is_c := (posmod(m, 12) == 0)
			if wk_w >= 13.0 or is_c:
				var lbl := MusicTheory.midi_to_full_name(m) if (is_c and wk_w >= 18.0) else MusicTheory.midi_to_note_name(m)
				var fsize := 10
				if narrow:
					fsize = 14 if is_c else 15
				elif wk_w >= 26.0:
					fsize = clampi(int(wk_w * (0.34 if is_c else 0.38)), 11, 15)
				elif wk_w >= 16.0:
					fsize = clampi(int(wk_w * (0.42 if is_c else 0.48)), 9, 12)
				else:
					fsize = 8
				# Guarantee the label never clips or overlaps narrow key edges
				var max_lbl_w := maxf(8.0, wk_w - 4.0)
				while fsize > 8 and font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_lbl_w:
					fsize -= 1
				var label_y := r.end.y - (lip_h + strip_h + 6.0 if color_keys else lip_h + 7.0)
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
		var is_pressed := _pressed_timers.has(m) or held.has(m)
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
			var bdot_r := clampf(r.size.x * 0.28, 2.8, 6.0)
			var bhalo_r := bdot_r + 1.6 + pulse * clampf(r.size.x * 0.10, 0.8, 2.4)
			var dot_pos := Vector2(r.position.x + r.size.x * 0.5, r.end.y - maxf(10.0, bdot_r * 2.4))
			if finger_hints.has(m):
				bdot_r = clampf(r.size.x * 0.34, 6.0, 8.5)
				bhalo_r = bdot_r + 1.6 + pulse * clampf(r.size.x * 0.10, 0.8, 2.4)
				dot_pos = Vector2(r.position.x + r.size.x * 0.5, r.end.y - bdot_r - 6.0)
			draw_circle(dot_pos, bhalo_r, Color(note_col.r, note_col.g, note_col.b, 0.5))
			draw_circle(dot_pos, bdot_r, Color.WHITE)
			if finger_hints.has(m):
				_draw_finger_badge(dot_pos, bdot_r, str(finger_hints[m]), font, Color(0, 0, 0, 0), Color("#232B3A"), Color(0, 0, 0, 0))
		elif finger_hints.has(m):
			var fb_r := clampf(r.size.x * 0.34, 6.0, 8.5)
			var fb_pos := Vector2(r.position.x + r.size.x * 0.5, r.end.y - fb_r - 6.0)
			_draw_finger_badge(fb_pos, fb_r, str(finger_hints[m]), font, Color("#FFF7E8"), UITheme.TEXT_DARK, Color("#8C7462"))


func _draw_finger_badge(center: Vector2, radius: float, label: String, font: Font, fill: Color, ink: Color, ring: Color) -> void:
	if fill.a > 0.0:
		draw_circle(center, radius, fill)
	if ring.a > 0.0:
		draw_arc(center, radius, 0.0, TAU, 24, ring, 1.25, true)
	if font == null:
		return
	var fsize: int = clampi(int(round(radius * 1.35)), 9, 13)
	var ascent := font.get_ascent(fsize)
	var descent := font.get_descent(fsize)
	var baseline_y := center.y + (ascent - descent) * 0.5
	draw_string(font, Vector2(center.x - radius, baseline_y), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, fsize, ink)
