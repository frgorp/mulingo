class_name UkuleleFretboardWidget
extends Control

# Interactive custom-drawn 4-string Ukulele Fretboard & Chord Diagram widget (G - C - E - A).
# Modes: "free_play", "string_find", "chord_build", "diagram_view"
# Natural Swipe-to-Strum (all modes): sweeping a finger/cursor across >= 2 strings plucks each
# crossed string live and emits strummed("D") (left->right, G -> A) or strummed("U")
# (right->left, A -> G), suppressing the single-fret toggle for that drag.

signal string_fret_tapped(string_idx: int, fret: int, midi: int)
signal chord_shape_changed(frets: Array)
signal strummed(direction: String) # "D" = down-strum (G -> A), "U" = up-strum (A -> G)

const NUM_STRINGS := 4
const EMULATED_DEVICE_ID := -1 # InputEvent.DEVICE_ID_EMULATION (mouse<->touch emulation)
const MOUSE_POINTER_ID := -100
const SWIPE_MIN_STRINGS := 2

@export var mode: String = "free_play"
@export var show_string_names: bool = true
@export var start_fret: int = 1
@export var num_frets: int = 4

var placed_frets: Array[int] = [0, 0, 0, 0]
var guide_frets: Array[int] = []
var guide_fingers: Array[int] = []
var chord_title: String = ""
var highlight_string: int = -1

var sounding_offset: int = 0 # Capo semitones added to the sounding pitch (diagram shapes stay easy!)

var _string_vibrations: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _strum_anim := -1.0
var _strum_anim_dir := 1.0 # 1.0 = sweep left->right (Down), -1.0 = right->left (Up)
var _pulse_time := 0.0

# Swipe-to-Strum gesture tracking
var _swipe_active: bool = false
var _swipe_pointer: int = MOUSE_POINTER_ID
var _swipe_last_x: float = 0.0
var _swipe_last_str: int = -1
var _swipe_crossed_count: int = 0
var _swipe_dir: String = ""
var _swipe_emitted: bool = false
var _swipe_tap_pending: bool = false
var _swipe_frets_before: Array[int] = []


func _ready() -> void:
	custom_minimum_size = Vector2(240, 230)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_fret_window(new_start_fret: int, new_num_frets: int) -> void:
	start_fret = clampi(new_start_fret, 1, 12)
	num_frets = clampi(new_num_frets, 4, 9)
	queue_redraw()


func load_chord_diagram(chord_symbol: String, as_guide_only: bool = false) -> void:
	start_fret = 1
	num_frets = 4
	if not MusicTheory.UKULELE_CHORDS.has(chord_symbol):
		return
	var chord: Dictionary = MusicTheory.UKULELE_CHORDS[chord_symbol]
	chord_title = "%s (%s)" % [chord["name"], chord_symbol]
	var target_frets: Array = chord["frets"]
	var target_fingers: Array = chord["fingers"]

	guide_frets.clear()
	guide_fingers.clear()
	for i in range(NUM_STRINGS):
		guide_frets.append(int(target_frets[i]))
		guide_fingers.append(int(target_fingers[i]))

	if as_guide_only:
		placed_frets = [0, 0, 0, 0]
	else:
		placed_frets.clear()
		for i in range(NUM_STRINGS):
			placed_frets.append(int(target_frets[i]))
	queue_redraw()


func clear_frets() -> void:
	placed_frets = [0, 0, 0, 0]
	chord_shape_changed.emit(placed_frets.duplicate())
	queue_redraw()


func strum_current() -> void:
	var midis: Array[int] = []
	for s in range(NUM_STRINGS):
		var f := placed_frets[s]
		if f >= 0:
			midis.append(_sounding_midi(s, f))
			_string_vibrations[s] = 0.55
	_strum_anim = 0.0
	_strum_anim_dir = 1.0
	if not midis.is_empty():
		AudioEngine.play_chord(midis, 1.45, "ukulele", 0.022)
	queue_redraw()


# Starts the golden strum sweep animation in the given direction ("D" left->right, "U" right->left).
func play_strum_animation(direction: String = "D") -> void:
	_strum_anim = 0.0
	_strum_anim_dir = -1.0 if direction == "U" else 1.0
	queue_redraw()


# Deterministic Swipe-to-Strum helper (unit tests / programmatic strums): rings every non-muted
# string in the swipe order with live vibration + audio, then emits strummed(direction).
func simulate_swipe_strum(direction: String) -> void:
	var dir: String = "U" if direction.to_upper() == "U" else "D"
	var order: Array[int] = []
	for s in range(NUM_STRINGS):
		order.append(s)
	if dir == "U":
		order.reverse()
	var midis: Array[int] = []
	for s in order:
		var f := placed_frets[s]
		if f >= 0:
			midis.append(_sounding_midi(s, f))
			_string_vibrations[s] = 0.75
	if not midis.is_empty():
		AudioEngine.play_chord(midis, 1.35, "ukulele", 0.018 if dir == "D" else 0.014)
	play_strum_animation(dir)
	strummed.emit(dir)


func is_swipe_active() -> bool:
	return _swipe_active


func _sounding_midi(s: int, f: int) -> int:
	return MusicTheory.ukulele_midi_at(s, f) + sounding_offset


func matches_chord(chord_symbol: String) -> bool:
	if not MusicTheory.UKULELE_CHORDS.has(chord_symbol):
		return false
	var target: Array = MusicTheory.UKULELE_CHORDS[chord_symbol]["frets"]
	for i in range(NUM_STRINGS):
		if placed_frets[i] != int(target[i]):
			return false
	return true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var need_redraw := false
	for i in range(NUM_STRINGS):
		if _string_vibrations[i] > 0.0:
			_string_vibrations[i] = maxf(0.0, _string_vibrations[i] - delta)
			need_redraw = true
	if _strum_anim >= 0.0:
		_strum_anim += delta * 5.0
		if _strum_anim > 1.2:
			_strum_anim = -1.0
		need_redraw = true
	if not guide_frets.is_empty():
		var prev_step := int(floor(_pulse_time * 12.0))
		_pulse_time += delta
		if int(floor(_pulse_time * 12.0)) != prev_step:
			need_redraw = true
	if need_redraw:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# --- Real touchscreen fingers (emulated device -1 ignored so mouse never double-fires) ---
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == EMULATED_DEVICE_ID:
			return
		if st.pressed:
			if not _swipe_active or _swipe_pointer == st.index:
				_begin_swipe(st.index, st.position)
		elif _swipe_active and _swipe_pointer == st.index:
			_end_swipe()
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == EMULATED_DEVICE_ID or not _swipe_active or _swipe_pointer != sd.index:
			return
		_update_swipe(sd.position)
		return

	# --- Mouse (desktop) ---
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == EMULATED_DEVICE_ID:
			# Mouse emulated from a touchscreen: the ScreenTouch path handles it. Once a strum is
			# underway, swallow it so parent ScrollContainers don't scroll mid-strum.
			if _swipe_active and _swipe_crossed_count > 0:
				accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if _swipe_active and _swipe_pointer == MOUSE_POINTER_ID:
				_end_swipe()
			if not _swipe_active:
				_begin_swipe(MOUSE_POINTER_ID, mb.position)
		elif _swipe_active and _swipe_pointer == MOUSE_POINTER_ID:
			_end_swipe()
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == EMULATED_DEVICE_ID:
			if _swipe_active and _swipe_crossed_count > 0:
				accept_event()
			return
		if not _swipe_active or _swipe_pointer != MOUSE_POINTER_ID:
			return
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_end_swipe()
			return
		_update_swipe(mm.position)


func _string_at_x(x: float) -> int:
	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var best_s := -1
	var best_dist := 9999.0
	for s in range(NUM_STRINGS):
		var d := absf(x - (board.position.x + float(s) * str_spacing))
		if d < best_dist and d <= str_spacing * 0.55:
			best_dist = d
			best_s = s
	return best_s


func _begin_swipe(pointer: int, pos: Vector2) -> void:
	_swipe_active = true
	_swipe_pointer = pointer
	_swipe_last_x = pos.x
	_swipe_last_str = _string_at_x(pos.x)
	_swipe_crossed_count = 0
	_swipe_dir = ""
	_swipe_emitted = false
	_swipe_frets_before = placed_frets.duplicate()
	if mode == "diagram_view":
		# Diagram cards strum on release (unless the gesture became a directional swipe-strum)
		_swipe_tap_pending = true
	else:
		_swipe_tap_pending = false
		_handle_tap(pos)


func _update_swipe(pos: Vector2) -> void:
	var dx := pos.x - _swipe_last_x
	if absf(dx) < 0.5:
		return
	var dir: String = "D" if dx > 0.0 else "U"
	if not _swipe_dir.is_empty() and dir != _swipe_dir:
		# Direction reversal starts a fresh stroke (natural back-and-forth D-U strumming!)
		_swipe_crossed_count = 0
		_swipe_emitted = false
	_swipe_dir = dir

	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var order: Array[int] = []
	for i in range(NUM_STRINGS):
		order.append(i)
	if dir == "U":
		order.reverse()
	for s in order:
		var sx := board.position.x + float(s) * str_spacing
		var crossed: bool = (_swipe_last_x < sx and sx <= pos.x) if dir == "D" else (pos.x <= sx and sx < _swipe_last_x)
		if not crossed or s == _swipe_last_str:
			continue
		_swipe_last_str = s
		_swipe_crossed_count += 1
		_pluck_string(s)
	_swipe_last_x = pos.x

	if _swipe_crossed_count >= SWIPE_MIN_STRINGS and not _swipe_emitted:
		_swipe_emitted = true
		_swipe_tap_pending = false
		# Suppress the single-fret toggle from the press that started this strum gesture
		if (mode == "chord_build" or mode == "free_play") and _swipe_frets_before.size() == NUM_STRINGS and placed_frets != _swipe_frets_before:
			placed_frets = _swipe_frets_before.duplicate()
			if mode == "chord_build":
				chord_shape_changed.emit(placed_frets.duplicate())
		play_strum_animation(dir)
		strummed.emit(dir)


func _end_swipe() -> void:
	var do_tap_strum: bool = _swipe_tap_pending and not _swipe_emitted and mode == "diagram_view"
	_swipe_active = false
	_swipe_pointer = MOUSE_POINTER_ID
	_swipe_last_str = -1
	_swipe_crossed_count = 0
	_swipe_dir = ""
	_swipe_emitted = false
	_swipe_tap_pending = false
	if do_tap_strum:
		strum_current()


func _pluck_string(s: int) -> void:
	if s < 0 or s >= NUM_STRINGS:
		return
	var f := placed_frets[s]
	if f < 0:
		return
	_string_vibrations[s] = 0.75
	AudioEngine.play_note(_sounding_midi(s, f), 1.2, "ukulele", 0.82)
	queue_redraw()


func _handle_tap(pos: Vector2) -> void:
	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var fret_h := board.size.y / float(num_frets)

	var best_s := -1
	var best_dist := 9999.0
	for s in range(NUM_STRINGS):
		var sx := board.position.x + float(s) * str_spacing
		var d := absf(pos.x - sx)
		if d < best_dist and d <= str_spacing * 0.55:
			best_dist = d
			best_s = s
	if best_s == -1:
		return

	var fret := -1
	if pos.y >= board.position.y - 34.0 and pos.y < board.position.y:
		fret = 0
	elif pos.y >= board.position.y and pos.y <= board.end.y + 8.0:
		var rel_f := clampi(int(floor((pos.y - board.position.y) / fret_h)), 0, num_frets - 1)
		fret = start_fret + rel_f
	else:
		return

	if mode == "string_find":
		var midi := MusicTheory.ukulele_midi_at(best_s, fret)
		_string_vibrations[best_s] = 0.5
		AudioEngine.play_note(midi, 1.1, "ukulele", 0.9)
		string_fret_tapped.emit(best_s, fret, midi)
		queue_redraw()
		return

	if mode == "chord_build":
		if fret == 0 or placed_frets[best_s] == fret:
			placed_frets[best_s] = 0
		else:
			placed_frets[best_s] = fret
		var midi := MusicTheory.ukulele_midi_at(best_s, placed_frets[best_s])
		_string_vibrations[best_s] = 0.45
		AudioEngine.play_note(midi, 0.95, "ukulele", 0.85)
		chord_shape_changed.emit(placed_frets.duplicate())
		queue_redraw()
		return

	placed_frets[best_s] = fret
	var midi_fp := MusicTheory.ukulele_midi_at(best_s, fret)
	_string_vibrations[best_s] = 0.5
	AudioEngine.play_note(midi_fp, 1.15, "ukulele", 0.9)
	string_fret_tapped.emit(best_s, fret, midi_fp)
	queue_redraw()


func _get_board_rect() -> Rect2:
	var top_margin := 48.0 if not chord_title.is_empty() else 36.0
	var bottom_margin := 28.0
	var w := clampf(size.x * 0.55, 130.0, 220.0)
	var x := (size.x - w) * 0.5
	var h := maxf(110.0, size.y - top_margin - bottom_margin)
	return Rect2(x, top_margin, w, h)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var fret_h := board.size.y / float(num_frets)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0)
	var teal := UITheme.TEAL

	# Warm cream parchment card background
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.0)

	if not chord_title.is_empty() and font != null:
		draw_string(font, Vector2(14.0, 22.0), chord_title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 16, UITheme.TEXT_DARK)

	# Warm Hawaiian koa/mahogany fretboard
	var wood_rect := Rect2(board.position.x - 12.0, board.position.y, board.size.x + 24.0, board.size.y)
	draw_rect(wood_rect, Color("#8A4E2A"), true)
	draw_rect(wood_rect, Color("#5A3018"), false, 2.0)

	# Pearl fret inlay dots (3, 5, 7, 10, 12)
	for rel in range(num_frets):
		var abs_f := start_fret + rel
		if abs_f in [3, 5, 7, 10, 12]:
			var inlay_pos := Vector2(board.position.x + board.size.x * 0.5, board.position.y + (float(rel) + 0.5) * fret_h)
			draw_circle(inlay_pos, 6.0, Color("#FFF4DE", 0.55))

	# Cream nut bar at top (or fret wire when shifted up the neck)
	var nut_col := Color("#FFF7EA") if start_fret == 1 else Color("#DCE4F0")
	draw_rect(Rect2(wood_rect.position.x, board.position.y - 4.0, wood_rect.size.x, 7.0 if start_fret == 1 else 3.5), nut_col, true)

	# Fret wires + fret numbers
	for f in range(1, num_frets + 1):
		var fy := board.position.y + float(f) * fret_h
		draw_line(Vector2(wood_rect.position.x, fy), Vector2(wood_rect.end.x, fy), Color("#DCE4F0"), 2.4)
		if font != null:
			draw_string(font, Vector2(wood_rect.position.x - 24.0, fy - fret_h * 0.4), str(start_fret + f - 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT_MUTED)

	# 4 Nylon Ukulele strings (G - C - E - A)
	for s in range(NUM_STRINGS):
		var sx := board.position.x + float(s) * str_spacing
		var vib := _string_vibrations[s]
		var wobble := sin(_pulse_time * 68.0) * vib * 4.0
		var thick := 3.0 if s == 1 else 2.2 # C string is thickest in re-entrant uke tuning!
		var col := Color("#F2F7FF")
		if highlight_string == s:
			col = UITheme.GREEN
			thick += 1.5
		elif vib > 0.01:
			col = UITheme.YELLOW
		draw_line(Vector2(sx + wobble, board.position.y), Vector2(sx - wobble * 0.5, board.end.y), col, thick)

		var top_y := board.position.y - 16.0
		if placed_frets[s] == 0:
			draw_arc(Vector2(sx, top_y), 6.5, 0.0, TAU, 20, UITheme.GREEN if vib > 0.01 else UITheme.TEXT_DARK, 2.2)

		if show_string_names and font != null:
			draw_string(font, Vector2(sx - 5.0, board.end.y + 19.0), str(MusicTheory.UKULELE_STRING_NAMES[s]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_DARK)

	var end_fret := start_fret + num_frets - 1
	# Ghost guide circles
	if mode == "chord_build" and guide_frets.size() == NUM_STRINGS:
		for s in range(NUM_STRINGS):
			var gf := guide_frets[s]
			if gf >= start_fret and gf <= end_fret and placed_frets[s] != gf:
				var gx := board.position.x + float(s) * str_spacing
				var gy := board.position.y + (float(gf - start_fret) + 0.5) * fret_h
				draw_circle(Vector2(gx, gy), 13.5 + pulse * 3.0, Color(teal.r, teal.g, teal.b, 0.35))
				draw_arc(Vector2(gx, gy), 12.0, 0.0, TAU, 24, teal, 2.4)

	# Placed finger dots
	for s in range(NUM_STRINGS):
		var pf := placed_frets[s]
		if pf >= start_fret and pf <= end_fret:
			var px := board.position.x + float(s) * str_spacing
			var py := board.position.y + (float(pf - start_fret) + 0.5) * fret_h
			var midi := MusicTheory.ukulele_midi_at(s, pf)
			var dot_col := teal if mode != "free_play" else MusicTheory.midi_to_color(midi)
			draw_circle(Vector2(px, py), 13.5, dot_col)
			draw_arc(Vector2(px, py), 13.5, 0.0, TAU, 24, Color.WHITE, 2.0)

			var finger_num := 0
			if guide_fingers.size() == NUM_STRINGS and guide_frets.size() == NUM_STRINGS and guide_frets[s] == pf:
				finger_num = guide_fingers[s]
			if font != null:
				var txt := str(finger_num) if finger_num > 0 else MusicTheory.midi_to_note_name(midi)
				draw_string(font, Vector2(px - 5.0 * float(txt.length()) * 0.7, py + 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

	if _strum_anim >= 0.0 and _strum_anim <= 1.0:
		var sweep_t: float = _strum_anim if _strum_anim_dir > 0.0 else 1.0 - _strum_anim
		var sweep_x := lerpf(board.position.x - 12.0, board.end.x + 12.0, sweep_t)
		draw_line(Vector2(sweep_x, board.position.y), Vector2(sweep_x, board.end.y), Color(1.0, 0.92, 0.35, 0.8), 4.0)
