class_name TrumpetValveWidget
extends Control

# Custom-drawn interactive 3-Valve Brass Bb Trumpet widget!
# - Displays gleaming brass bell, mouthpiece, tuning slide & 3 clickable piston valves (1, 2, 3)
# - Shows authentic Bb Trumpet valve combos + Harmonic Partial (Low / Mid / High buzz)
# - Modes:
#     "diagram": shows target valve combo; click/tap anywhere to hear the brass trumpet note
#     "interactive": click valves 1, 2, 3 to press/release pistons and match target fingering!

signal valves_changed(valves: Array)
signal note_blown(midi: int, valves: Array)

@export var mode: String = "diagram" # "diagram" or "interactive"

var target_midi: int = 65 # Concert F4 (Written G4 = Open!)
var show_guide: bool = true
var hide_target_name: bool = false
var pressed_valves: Array[bool] = [false, false, false]

var _valve_rects: Array[Rect2] = []
var _blow_flash: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(360, 168)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_target_note(midi: int, sync_valves: bool = true) -> void:
	target_midi = midi
	var info := MusicTheory.trumpet_valves(midi)
	if sync_valves or mode == "diagram":
		var tv: Array = info["valves"]
		pressed_valves = [bool(tv[0]), bool(tv[1]), bool(tv[2])]
	else:
		pressed_valves = [false, false, false]
	queue_redraw()


func clear_valves() -> void:
	pressed_valves = [false, false, false]
	valves_changed.emit(pressed_valves.duplicate())
	queue_redraw()


func matches_target() -> bool:
	var tv: Array = MusicTheory.trumpet_valves(target_midi)["valves"]
	return (
		pressed_valves[0] == bool(tv[0])
		and pressed_valves[1] == bool(tv[1])
		and pressed_valves[2] == bool(tv[2])
	)


func blow_current() -> void:
	_blow_flash = 1.0
	AudioEngine.play_note(target_midi, 0.95, "trumpet", 0.9)
	note_blown.emit(target_midi, pressed_valves.duplicate())
	queue_redraw()


func _process(delta: float) -> void:
	if _blow_flash > 0.0:
		_blow_flash = maxf(0.0, _blow_flash - delta * 3.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if mode == "interactive":
		for i in range(mini(3, _valve_rects.size())):
			if _valve_rects[i].has_point(event.position):
				pressed_valves[i] = not pressed_valves[i]
				AudioEngine.play_sfx_tap()
				valves_changed.emit(pressed_valves.duplicate())
				queue_redraw()
				return
	blow_current()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var info := MusicTheory.trumpet_valves(target_midi)
	var target_v: Array = info["valves"]

	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.YELLOW if _blow_flash > 0.1 else UITheme.BORDER_SOFT, false, 2.5 if _blow_flash > 0.1 else 2.0)

	if font != null:
		var hdr := str(info["label"]) if show_guide else (
			"Bb Trumpet  —  Press Valves 1 / 2 / 3 & Tap Bell to Blow!" if hide_target_name else ("Sight-Reading Mode  |  Target: %s" % str(info["concert_name"]))
		)
		draw_string(font, Vector2(12.0, 22.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 13, UITheme.TEXT_DARK)

	var pad_x := 34.0
	var cy := size.y * 0.56
	var w := maxf(240.0, size.x - pad_x * 2.0)
	var brass := Color("#E2AE42")
	var brass_hi := Color("#F9DE8B")
	var brass_dark := Color("#9A6B16")

	# Mouthpiece on left
	var mp_x := pad_x + 12.0
	draw_rect(Rect2(mp_x - 10.0, cy - 8.0, 10.0, 16.0), Color("#DCE4EC"), true)
	draw_rect(Rect2(mp_x, cy - 4.0, 22.0, 8.0), Color("#C8D4E0"), true)

	# Upper leadpipe + lower tuning slide loop
	var tube_start := mp_x + 22.0
	var bell_start := pad_x + w * 0.72
	draw_rect(Rect2(tube_start, cy - 5.0, bell_start - tube_start, 10.0), brass, true)
	draw_rect(Rect2(tube_start, cy - 3.0, bell_start - tube_start, 3.0), brass_hi, true)
	draw_rect(Rect2(tube_start, cy - 5.0, bell_start - tube_start, 10.0), brass_dark, false, 1.6)

	# Lower loop
	var loop_x1 := pad_x + w * 0.24
	var loop_x2 := pad_x + w * 0.66
	draw_rect(Rect2(loop_x1, cy + 16.0, loop_x2 - loop_x1, 8.0), brass, true)
	draw_rect(Rect2(loop_x1, cy + 16.0, loop_x2 - loop_x1, 8.0), brass_dark, false, 1.6)

	# Flaring Golden Brass Bell on right!
	var bell_end := pad_x + w - 8.0
	var bell_pts := PackedVector2Array([
		Vector2(bell_start, cy - 6.0),
		Vector2(bell_end, cy - 34.0),
		Vector2(bell_end, cy + 34.0),
		Vector2(bell_start, cy + 6.0),
	])
	draw_colored_polygon(bell_pts, brass)
	draw_polyline(bell_pts, brass_dark, 2.0)
	draw_line(Vector2(bell_end, cy - 34.0), Vector2(bell_end, cy + 34.0), Color("#7D500B"), 4.0)

	# Sound glow burst when blown!
	if _blow_flash > 0.05:
		for r_i in range(2):
			draw_arc(Vector2(bell_end + 4.0, cy), 14.0 + float(r_i) * 10.0 + (1.0 - _blow_flash) * 14.0, -0.8, 0.8, 12, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, _blow_flash), 3.0)

	# 3 Interactive Piston Valves (center)
	_valve_rects.clear()
	var v_center_x := pad_x + w * 0.45
	var v_spacing := 44.0
	for i in range(3):
		var vx := v_center_x + float(i - 1) * v_spacing
		var is_down := pressed_valves[i] if (show_guide or mode == "interactive") else false
		var is_target_down := bool(target_v[i]) and show_guide

		# Brass valve casing
		var casing := Rect2(vx - 11.0, cy - 12.0, 22.0, 38.0)
		draw_rect(casing, brass_hi, true)
		draw_rect(casing, brass_dark, false, 2.0)

		# Movable piston stem + pearl finger button
		var cap_y := cy - 18.0 if is_down else cy - 32.0
		draw_line(Vector2(vx, cap_y + 4.0), Vector2(vx, cy - 12.0), Color("#DCE4EC"), 5.0)
		var btn_col := UITheme.RED if is_down else (Color("#FFE6A8") if (mode == "interactive" and is_target_down) else Color("#FFFDF7"))
		var cap_r := Rect2(vx - 15.0, cap_y - 10.0, 30.0, 14.0)
		draw_rect(cap_r, btn_col, true)
		draw_rect(cap_r, UITheme.RED_SHADOW if is_down else brass_dark, false, 2.2)

		_valve_rects.append(Rect2(vx - 19.0, cy - 46.0, 38.0, 74.0))

		if font != null:
			draw_string(font, Vector2(vx - 4.0, cy + 12.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_DARK)

	if font != null:
		var foot := "Tap Valves 1 / 2 / 3 to press pistons!" if mode == "interactive" else "Red Cap = Press Valve Down   |   Tap Trumpet to hear %s!" % str(info["concert_name"])
		draw_string(font, Vector2(12.0, size.y - 8.0), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 12, UITheme.TEXT_MUTED)
