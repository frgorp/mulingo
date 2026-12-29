class_name UkuleleFretboardWidget
extends Control

# Interactive custom-drawn 4-string Ukulele Fretboard & Chord Diagram widget (G - C - E - A).
# Modes: "free_play", "string_find", "chord_build", "diagram_view"

signal string_fret_tapped(string_idx: int, fret: int, midi: int)
signal chord_shape_changed(frets: Array)

const NUM_STRINGS := 4

@export var mode: String = "free_play"
@export var show_string_names: bool = true
@export var start_fret: int = 1
@export var num_frets: int = 4

var placed_frets: Array[int] = [0, 0, 0, 0]
var guide_frets: Array[int] = []
var guide_fingers: Array[int] = []
var chord_title: String = ""
var highlight_string: int = -1

var _string_vibrations: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _strum_anim := -1.0
var _pulse_time := 0.0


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
			midis.append(MusicTheory.ukulele_midi_at(s, f))
			_string_vibrations[s] = 0.55
	_strum_anim = 0.0
	if not midis.is_empty():
		AudioEngine.play_chord(midis, 1.45, "ukulele", 0.022)
	queue_redraw()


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
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return

	if mode == "diagram_view":
		strum_current()
		return

	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var fret_h := board.size.y / float(num_frets)

	var best_s := -1
	var best_dist := 9999.0
	for s in range(NUM_STRINGS):
		var sx := board.position.x + float(s) * str_spacing
		var d := absf(event.position.x - sx)
		if d < best_dist and d <= str_spacing * 0.55:
			best_dist = d
			best_s = s
	if best_s == -1:
		return

	var fret := -1
	if event.position.y >= board.position.y - 34.0 and event.position.y < board.position.y:
		fret = 0
	elif event.position.y >= board.position.y and event.position.y <= board.end.y + 8.0:
		var rel_f := clampi(int(floor((event.position.y - board.position.y) / fret_h)), 0, num_frets - 1)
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
		var sweep_x := lerpf(board.position.x - 12.0, board.end.x + 12.0, _strum_anim)
		draw_line(Vector2(sweep_x, board.position.y), Vector2(sweep_x, board.end.y), Color(1.0, 0.92, 0.35, 0.8), 4.0)
