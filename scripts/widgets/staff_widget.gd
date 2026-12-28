class_name StaffWidget
extends Control

# Clean custom-drawn musical staff renderer (Treble & Bass clef, notes, intervals, ledger lines,
# sharp accidentals, and rhythm symbol cards).

@export var clef: String = "treble" # "treble", "bass", or "grand" (2-octave+ Treble + Bass!)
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

	if clef == "grand":
		_draw_grand_staff(font)
		return

	var pad_x := 22.0
	var line_gap := clampf(size.y * 0.115, 11.0, 17.0)
	var staff_h := line_gap * 4.0
	var top_y := (size.y - staff_h) * 0.5
	var bottom_y := top_y + staff_h

	# Draw 5 staff lines
	for i in range(5):
		var ly := top_y + float(i) * line_gap
		draw_line(Vector2(pad_x, ly), Vector2(size.x - pad_x, ly), Color("#364156"), 2.0)

	# Draw left barline and clef badge
	draw_line(Vector2(pad_x, top_y), Vector2(pad_x, bottom_y), Color("#364156"), 3.0)
	_draw_clef(pad_x + 26.0, top_y, line_gap, font, clef)

	# Draw notes evenly spaced across middle of staff
	if note_midis.is_empty():
		return

	var start_x := pad_x + 86.0
	var avail_w := maxf(80.0, size.x - start_x - pad_x - 16.0)
	for i in range(note_midis.size()):
		var midi := note_midis[i]
		var nx := start_x + avail_w * (float(i) + 0.5) / float(note_midis.size())
		_draw_note_on_staff(midi, clef, nx, bottom_y, line_gap, font)


func _draw_grand_staff(font: Font) -> void:
	var pad_x := 26.0
	var line_gap := clampf(size.y * 0.068, 8.5, 13.5)
	var staff_h := line_gap * 4.0
	var gap_between := line_gap * 3.0
	var total_h := staff_h * 2.0 + gap_between
	var top_treble := (size.y - total_h) * 0.5
	var bot_treble := top_treble + staff_h
	var top_bass := bot_treble + gap_between
	var bot_bass := top_bass + staff_h

	# Connecting Grand Staff brace & barline
	draw_line(Vector2(pad_x, top_treble), Vector2(pad_x, bot_bass), Color("#364156"), 3.2)
	draw_line(Vector2(pad_x - 6.0, top_treble + 2.0), Vector2(pad_x - 6.0, bot_bass - 2.0), UITheme.PURPLE, 2.5)
	draw_line(Vector2(pad_x - 6.0, top_treble + 2.0), Vector2(pad_x, top_treble + 2.0), UITheme.PURPLE, 2.5)
	draw_line(Vector2(pad_x - 6.0, bot_bass - 2.0), Vector2(pad_x, bot_bass - 2.0), UITheme.PURPLE, 2.5)

	for i in range(5):
		var ty := top_treble + float(i) * line_gap
		var by := top_bass + float(i) * line_gap
		draw_line(Vector2(pad_x, ty), Vector2(size.x - pad_x, ty), Color("#364156"), 1.8)
		draw_line(Vector2(pad_x, by), Vector2(size.x - pad_x, by), Color("#364156"), 1.8)

	_draw_clef(pad_x + 22.0, top_treble, line_gap, font, "treble")
	_draw_clef(pad_x + 22.0, top_bass, line_gap, font, "bass")

	if note_midis.is_empty():
		return

	var start_x := pad_x + 76.0
	var avail_w := maxf(80.0, size.x - start_x - pad_x - 16.0)
	for i in range(note_midis.size()):
		var midi := note_midis[i]
		var nx := start_x + avail_w * (float(i) + 0.5) / float(note_midis.size())
		if midi >= 60:
			_draw_note_on_staff(midi, "treble", nx, bot_treble, line_gap, font)
		else:
			_draw_note_on_staff(midi, "bass", nx, bot_bass, line_gap, font)


func _draw_note_on_staff(midi: int, target_clef: String, nx: float, bottom_y: float, line_gap: float, font: Font) -> void:
	var info := MusicTheory.midi_to_staff_step(midi, target_clef)
	var step: int = int(info["step"]) # 0 = bottom line, 8 = top line
	var acc: String = str(info["accidental"])
	var ny := bottom_y - float(step) * (line_gap * 0.5)

	# Ledger lines below staff (step <= -2)
	if step <= -2:
		var s := -2
		while s >= step:
			var ly := bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), Color("#364156"), 1.8)
			s -= 2

	# Ledger lines above staff (step >= 10)
	if step >= 10:
		var s2 := 10
		while s2 <= step:
			var ly := bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), Color("#364156"), 1.8)
			s2 += 2

	var col := MusicTheory.midi_to_color(midi) if color_notes else UITheme.TEXT_DARK
	_draw_notehead(Vector2(nx, ny), line_gap * 0.55, line_gap * 0.42, col, true)

	var stem_len := line_gap * 2.9
	if step < 4:
		draw_line(Vector2(nx + line_gap * 0.48, ny), Vector2(nx + line_gap * 0.48, ny - stem_len), col, 2.2)
	else:
		draw_line(Vector2(nx - line_gap * 0.48, ny), Vector2(nx - line_gap * 0.48, ny + stem_len), col, 2.2)

	if acc == "#" and font != null:
		draw_string(font, Vector2(nx - line_gap * 1.45, ny + 5.0), "#", HORIZONTAL_ALIGNMENT_LEFT, -1, clampi(int(line_gap * 1.15), 12, 18), col)


func _draw_clef(cx: float, top_y: float, gap: float, font: Font, clef_kind: String = "treble") -> void:
	var badge_col := UITheme.BLUE if clef_kind == "treble" else UITheme.PURPLE
	var center_y := top_y + gap * 2.0
	if clef_kind == "treble":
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
