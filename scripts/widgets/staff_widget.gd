class_name StaffWidget
extends Control

# Clean custom-drawn musical staff renderer (Treble & Bass clef, notes, intervals, ledger lines,
# sharp accidentals, and rhythm symbol cards).

@export var clef: String = "treble" # "treble" or "bass"
@export var color_notes: bool = true

var note_midis: Array[int] = []
var rhythm_symbol: String = "" # "", "quarter", "half", "whole", "eighth_pair"


func _ready() -> void:
	custom_minimum_size = Vector2(280, 140)


func show_notes(midis: Array, clef_name: String = "treble") -> void:
	rhythm_symbol = ""
	clef = clef_name
	note_midis.clear()
	for m in midis:
		note_midis.append(int(m))
	queue_redraw()


func show_rhythm_symbol(symbol_name: String) -> void:
	note_midis.clear()
	rhythm_symbol = symbol_name
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.0)

	if not rhythm_symbol.is_empty():
		_draw_rhythm_symbol(font)
		return

	var pad_x := 22.0
	var line_gap := clampf(size.y * 0.115, 12.0, 18.0)
	var staff_h := line_gap * 4.0
	var top_y := (size.y - staff_h) * 0.5
	var bottom_y := top_y + staff_h

	# Draw 5 staff lines
	for i in range(5):
		var ly := top_y + float(i) * line_gap
		draw_line(Vector2(pad_x, ly), Vector2(size.x - pad_x, ly), Color("#364156"), 2.0)

	# Draw left barline and clef badge
	draw_line(Vector2(pad_x, top_y), Vector2(pad_x, bottom_y), Color("#364156"), 3.0)
	_draw_clef(pad_x + 26.0, top_y, line_gap, font)

	# Draw notes evenly spaced across middle of staff
	if note_midis.is_empty():
		return

	var start_x := pad_x + 96.0
	var avail_w := maxf(80.0, size.x - start_x - pad_x - 24.0)
	for i in range(note_midis.size()):
		var midi := note_midis[i]
		var info := MusicTheory.midi_to_staff_step(midi, clef)
		var step: int = int(info["step"]) # 0 = bottom line, 8 = top line
		var acc: String = str(info["accidental"])
		var nx := start_x + avail_w * (float(i) + 0.5) / float(note_midis.size())
		var ny := bottom_y - float(step) * (line_gap * 0.5)

		# Ledger lines below staff (step <= -2)
		if step <= -2:
			var s := -2
			while s >= step:
				var ly := bottom_y - float(s) * (line_gap * 0.5)
				draw_line(Vector2(nx - 16.0, ly), Vector2(nx + 16.0, ly), Color("#364156"), 2.0)
				s -= 2

		# Ledger lines above staff (step >= 10)
		if step >= 10:
			var s2 := 10
			while s2 <= step:
				var ly := bottom_y - float(s2) * (line_gap * 0.5)
				draw_line(Vector2(nx - 16.0, ly), Vector2(nx + 16.0, ly), Color("#364156"), 2.0)
				s2 += 2

		var col := MusicTheory.midi_to_color(midi) if color_notes else UITheme.TEXT_DARK
		# Notehead (oval via scaled circle / polygon)
		_draw_notehead(Vector2(nx, ny), line_gap * 0.55, line_gap * 0.42, col, true)

		# Stem (up if below middle line step < 4, down otherwise)
		var stem_len := line_gap * 3.1
		if step < 4:
			draw_line(Vector2(nx + line_gap * 0.48, ny), Vector2(nx + line_gap * 0.48, ny - stem_len), col, 2.5)
		else:
			draw_line(Vector2(nx - line_gap * 0.48, ny), Vector2(nx - line_gap * 0.48, ny + stem_len), col, 2.5)

		if acc == "#" and font != null:
			draw_string(font, Vector2(nx - 24.0, ny + 6.0), "#", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)


func _draw_clef(cx: float, top_y: float, gap: float, font: Font) -> void:
	var badge_col := UITheme.BLUE if clef == "treble" else UITheme.PURPLE
	var center_y := top_y + gap * 2.0
	if clef == "treble":
		# Stylized G-clef swirl around G4 line (2nd line from bottom = top_y + gap * 3)
		var g_y := top_y + gap * 3.0
		draw_line(Vector2(cx, top_y - gap * 0.6), Vector2(cx, top_y + gap * 4.5), badge_col, 3.0)
		draw_arc(Vector2(cx, g_y), gap * 0.72, 0.0, TAU, 24, badge_col, 3.0)
		draw_arc(Vector2(cx + 3.0, top_y + gap * 0.8), gap * 0.75, -PI * 0.6, PI * 0.65, 20, badge_col, 3.0)
		if font != null:
			draw_string(font, Vector2(cx - 18.0, top_y - 10.0), "TREBLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, badge_col)
	else:
		# Stylized F-clef curve + 2 dots straddling F3 line (2nd line from top = top_y + gap)
		var f_y := top_y + gap
		draw_circle(Vector2(cx - 6.0, f_y), 5.0, badge_col)
		draw_arc(Vector2(cx - 2.0, center_y), gap * 1.15, -PI * 0.6, PI * 0.45, 22, badge_col, 3.2)
		draw_circle(Vector2(cx + 14.0, f_y - gap * 0.45), 3.0, badge_col)
		draw_circle(Vector2(cx + 14.0, f_y + gap * 0.45), 3.0, badge_col)
		if font != null:
			draw_string(font, Vector2(cx - 14.0, top_y - 10.0), "BASS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, badge_col)


func _draw_notehead(center: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	var segs := 20
	var tilt := -0.25
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		var px := cos(a) * rx
		var py := sin(a) * ry
		var rx_p := px * cos(tilt) - py * sin(tilt)
		var ry_p := px * sin(tilt) + py * cos(tilt)
		pts.append(center + Vector2(rx_p, ry_p))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, 3.0)


func _draw_rhythm_symbol(font: Font) -> void:
	var c := size * 0.5 + Vector2(0, 12.0)
	var col := UITheme.RED
	var label := ""

	if rhythm_symbol == "quarter":
		_draw_notehead(c, 16.0, 12.0, col, true)
		draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + 14.0, c.y - 58.0), col, 4.0)
		label = "Quarter Note"
	elif rhythm_symbol == "half":
		_draw_notehead(c, 16.0, 12.0, UITheme.BLUE, false)
		draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + 14.0, c.y - 58.0), UITheme.BLUE, 4.0)
		label = "Half Note"
	elif rhythm_symbol == "whole":
		_draw_notehead(c - Vector2(0, 12.0), 20.0, 13.0, UITheme.GREEN, false)
		label = "Whole Note"
	elif rhythm_symbol == "eighth_pair":
		var c1 := c + Vector2(-24.0, 0.0)
		var c2 := c + Vector2(24.0, 0.0)
		_draw_notehead(c1, 14.0, 10.0, UITheme.ORANGE, true)
		_draw_notehead(c2, 14.0, 10.0, UITheme.ORANGE, true)
		draw_line(Vector2(c1.x + 12.0, c1.y), Vector2(c1.x + 12.0, c1.y - 52.0), UITheme.ORANGE, 3.5)
		draw_line(Vector2(c2.x + 12.0, c2.y), Vector2(c2.x + 12.0, c2.y - 52.0), UITheme.ORANGE, 3.5)
		draw_line(Vector2(c1.x + 11.0, c1.y - 52.0), Vector2(c2.x + 13.0, c2.y - 52.0), UITheme.ORANGE, 7.0)
		label = "Pair of Eighth Notes"

	if font != null and not label.is_empty():
		draw_string(font, Vector2(0.0, size.y - 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, UITheme.TEXT_MUTED)
