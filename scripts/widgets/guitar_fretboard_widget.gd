class_name GuitarFretboardWidget
extends Control

# Interactive custom-drawn 6-string Guitar Fretboard & Chord Diagram widget.
# Supports:
#   - "free_play": tap any open string or fret to pluck Karplus-Strong guitar strings
#   - "string_find": highlight & verify open string / fret tapping
#   - "chord_build": place finger dots on frets 1..4 to build an open guitar chord & strum
#   - "diagram_view": clean visual chord diagram card (tap to strum!)

signal string_fret_tapped(string_idx: int, fret: int, midi: int)
signal chord_shape_changed(frets: Array)

const NUM_STRINGS := 6

@export var mode: String = "free_play" # "free_play", "string_find", "chord_build", "diagram_view"
@export var show_string_names: bool = true
@export var start_fret: int = 1
@export var num_frets: int = 4

var placed_frets: Array[int] = [0, 0, 0, 0, 0, 0] # -1 muted, 0 open, 1..4 fretted
var guide_frets: Array[int] = []
var guide_fingers: Array[int] = []
var locked_muted: Array[int] = [] # string indices forced muted for chord_build clarity
var chord_title: String = ""
var highlight_string: int = -1

var _string_vibrations: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _strum_anim := -1.0
var _pulse_time := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(260, 230)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_fret_window(new_start_fret: int, new_num_frets: int) -> void:
	start_fret = clampi(new_start_fret, 1, 12)
	num_frets = clampi(new_num_frets, 4, 9)
	queue_redraw()


func load_chord_diagram(chord_symbol: String, as_guide_only: bool = false) -> void:
	start_fret = 1
	num_frets = 4
	if not MusicTheory.GUITAR_CHORDS.has(chord_symbol):
		return
	var chord: Dictionary = MusicTheory.GUITAR_CHORDS[chord_symbol]
	chord_title = "%s (%s)" % [chord["name"], chord_symbol]
	var target_frets: Array = chord["frets"]
	var target_fingers: Array = chord["fingers"]

	guide_frets.clear()
	guide_fingers.clear()
	locked_muted.clear()
	for i in range(NUM_STRINGS):
		guide_frets.append(int(target_frets[i]))
		guide_fingers.append(int(target_fingers[i]))

	if as_guide_only:
		placed_frets = [0, 0, 0, 0, 0, 0]
		for i in range(NUM_STRINGS):
			if int(target_frets[i]) < 0:
				placed_frets[i] = -1
				locked_muted.append(i)
	else:
		placed_frets.clear()
		for i in range(NUM_STRINGS):
			placed_frets.append(int(target_frets[i]))
	queue_redraw()


func clear_frets() -> void:
	placed_frets = [0, 0, 0, 0, 0, 0]
	for s in locked_muted:
		placed_frets[s] = -1
	chord_shape_changed.emit(placed_frets.duplicate())
	queue_redraw()


func strum_current() -> void:
	var midis: Array[int] = []
	for s in range(NUM_STRINGS):
		var f := placed_frets[s]
		if f >= 0:
			midis.append(MusicTheory.guitar_midi_at(s, f))
			_string_vibrations[s] = 0.55
	_strum_anim = 0.0
	if not midis.is_empty():
		AudioEngine.play_chord(midis, 1.75, "guitar", 0.028)
	queue_redraw()


func matches_chord(chord_symbol: String) -> bool:
	if not MusicTheory.GUITAR_CHORDS.has(chord_symbol):
		return false
	var target: Array = MusicTheory.GUITAR_CHORDS[chord_symbol]["frets"]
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
		_strum_anim += delta * 4.5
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

	# Determine closest string
	var best_s := -1
	var best_dist := 9999.0
	for s in range(NUM_STRINGS):
		var sx := board.position.x + float(s) * str_spacing
		var d := absf(event.position.x - sx)
		if d < best_dist and d <= str_spacing * 0.52:
			best_dist = d
			best_s = s

	if best_s == -1:
		return

	# Check if tapped above the nut (open string row)
	var fret := -1
	if event.position.y >= board.position.y - 34.0 and event.position.y < board.position.y:
		fret = 0
	elif event.position.y >= board.position.y and event.position.y <= board.end.y + 8.0:
		var rel_f := clampi(int(floor((event.position.y - board.position.y) / fret_h)), 0, num_frets - 1)
		fret = start_fret + rel_f
	else:
		return

	if mode == "string_find":
		var midi := MusicTheory.guitar_midi_at(best_s, fret)
		_string_vibrations[best_s] = 0.5
		AudioEngine.play_note(midi, 1.3, "guitar", 0.9)
		string_fret_tapped.emit(best_s, fret, midi)
		queue_redraw()
		return

	if mode == "chord_build":
		if locked_muted.has(best_s):
			return
		if fret == 0:
			placed_frets[best_s] = 0
		elif placed_frets[best_s] == fret:
			placed_frets[best_s] = 0
		else:
			placed_frets[best_s] = fret
		var midi := MusicTheory.guitar_midi_at(best_s, placed_frets[best_s])
		_string_vibrations[best_s] = 0.45
		AudioEngine.play_note(midi, 1.0, "guitar", 0.85)
		chord_shape_changed.emit(placed_frets.duplicate())
		queue_redraw()
		return

	# free_play
	placed_frets[best_s] = fret
	var midi_fp := MusicTheory.guitar_midi_at(best_s, fret)
	_string_vibrations[best_s] = 0.5
	AudioEngine.play_note(midi_fp, 1.35, "guitar", 0.9)
	string_fret_tapped.emit(best_s, fret, midi_fp)
	queue_redraw()


func _get_board_rect() -> Rect2:
	var top_margin := 48.0 if not chord_title.is_empty() else 36.0
	var bottom_margin := 28.0
	var side_margin := clampf(size.x * 0.14, 30.0, 80.0)
	var w := maxf(120.0, minf(size.x - side_margin * 2.0, 290.0))
	var x := (size.x - w) * 0.5
	var h := maxf(110.0, size.y - top_margin - bottom_margin)
	return Rect2(x, top_margin, w, h)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var board := _get_board_rect()
	var str_spacing := board.size.x / float(NUM_STRINGS - 1)
	var fret_h := board.size.y / float(num_frets)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	# Card background
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF9"), true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.0)

	# Optional title
	if not chord_title.is_empty() and font != null:
		draw_string(font, Vector2(14.0, 22.0), chord_title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 16, UITheme.TEXT_DARK)

	# Warm rosewood fretboard rectangle
	var wood_rect := Rect2(board.position.x - 10.0, board.position.y, board.size.x + 20.0, board.size.y)
	draw_rect(wood_rect, Color("#5D3A24"), true)
	draw_rect(wood_rect, Color("#3E2516"), false, 2.0)

	# Fret inlay dots at classic positions (3, 5, 7, 9, 12)
	for rel in range(num_frets):
		var abs_f := start_fret + rel
		if abs_f in [3, 5, 7, 9, 12]:
			var inlay_pos := Vector2(board.position.x + board.size.x * 0.5, board.position.y + (float(rel) + 0.5) * fret_h)
			draw_circle(inlay_pos, 6.5, Color("#EADBC8", 0.45))

	# Nut (thick cream bar when showing fret 1, thin metal fret bar when shifted up neck)
	var nut_col := Color("#F5EFE6") if start_fret == 1 else Color("#C9D1DC")
	draw_rect(Rect2(wood_rect.position.x, board.position.y - 4.0, wood_rect.size.x, 7.0 if start_fret == 1 else 3.5), nut_col, true)

	# Metal fret wires + actual fret numbers on left
	for f in range(1, num_frets + 1):
		var fy := board.position.y + float(f) * fret_h
		draw_line(Vector2(wood_rect.position.x, fy), Vector2(wood_rect.end.x, fy), Color("#C9D1DC"), 2.5)
		if font != null:
			draw_string(font, Vector2(wood_rect.position.x - 24.0, fy - fret_h * 0.4), str(start_fret + f - 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT_MUTED)

	# Draw 6 strings (thicker on left E2 -> thinner on right e4)
	for s in range(NUM_STRINGS):
		var sx := board.position.x + float(s) * str_spacing
		var vib := _string_vibrations[s]
		var wobble := sin(_pulse_time * 65.0) * vib * 4.5
		var thickness := lerpf(3.8, 1.6, float(s) / float(NUM_STRINGS - 1))
		var col := Color("#E6C07B") if s < 3 else Color("#DCE3ED")
		if highlight_string == s:
			col = UITheme.GREEN
			thickness += 1.5
		elif vib > 0.01:
			col = UITheme.YELLOW
		draw_line(Vector2(sx + wobble, board.position.y), Vector2(sx - wobble * 0.5, board.end.y), col, thickness)

		# Open (O) or Muted (X) indicators above nut
		var top_y := board.position.y - 16.0
		var pf := placed_frets[s]
		if pf < 0:
			draw_line(Vector2(sx - 5.5, top_y - 5.5), Vector2(sx + 5.5, top_y + 5.5), UITheme.RED, 2.5)
			draw_line(Vector2(sx + 5.5, top_y - 5.5), Vector2(sx - 5.5, top_y + 5.5), UITheme.RED, 2.5)
		elif pf == 0:
			draw_arc(Vector2(sx, top_y), 6.5, 0.0, TAU, 20, UITheme.GREEN if vib > 0.01 else UITheme.TEXT_DARK, 2.2)

		# String letter names below fretboard
		if show_string_names and font != null:
			var sname: String = MusicTheory.GUITAR_STRING_NAMES[s]
			draw_string(font, Vector2(sx - 5.0, board.end.y + 19.0), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_DARK)

	var end_fret := start_fret + num_frets - 1
	# Draw ghost guide circles (in chord_build mode when guide enabled)
	if mode == "chord_build" and guide_frets.size() == NUM_STRINGS:
		for s in range(NUM_STRINGS):
			var gf := guide_frets[s]
			if gf >= start_fret and gf <= end_fret and placed_frets[s] != gf:
				var gx := board.position.x + float(s) * str_spacing
				var gy := board.position.y + (float(gf - start_fret) + 0.5) * fret_h
				draw_circle(Vector2(gx, gy), 13.0 + pulse * 3.0, Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.30))
				draw_arc(Vector2(gx, gy), 11.5, 0.0, TAU, 24, UITheme.ORANGE, 2.2)

	# Draw placed finger dots
	for s in range(NUM_STRINGS):
		var pf := placed_frets[s]
		if pf >= start_fret and pf <= end_fret:
			var px := board.position.x + float(s) * str_spacing
			var py := board.position.y + (float(pf - start_fret) + 0.5) * fret_h
			var midi := MusicTheory.guitar_midi_at(s, pf)
			var dot_col := UITheme.ORANGE
			if mode == "diagram_view":
				dot_col = UITheme.BLUE
			elif mode == "free_play":
				dot_col = MusicTheory.midi_to_color(midi)
			draw_circle(Vector2(px, py), 13.0, dot_col)
			draw_arc(Vector2(px, py), 13.0, 0.0, TAU, 24, Color.WHITE, 2.0)

			var finger_num := 0
			if guide_fingers.size() == NUM_STRINGS and guide_frets.size() == NUM_STRINGS and guide_frets[s] == pf:
				finger_num = guide_fingers[s]
			if font != null:
				var txt := str(finger_num) if finger_num > 0 else MusicTheory.midi_to_note_name(midi)
				draw_string(font, Vector2(px - 5.0 * float(txt.length()) * 0.7, py + 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

	# Strum sweep sparkle line
	if _strum_anim >= 0.0 and _strum_anim <= 1.0:
		var sweep_x := lerpf(board.position.x - 10.0, board.end.x + 10.0, _strum_anim)
		draw_line(Vector2(sweep_x, board.position.y), Vector2(sweep_x, board.end.y), Color(1.0, 0.9, 0.3, 0.75), 4.0)
