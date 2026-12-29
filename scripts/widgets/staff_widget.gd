class_name StaffWidget
extends Control

# Clean custom-drawn musical staff renderer (Treble, Bass, and Grand Staff) with
# procedural vector engraving for key signatures, time signatures, sharps/flats/naturals,
# rests, dotted notes, beamed eighth-note pairs, ties, phrase progress, and rhythm cards.
# Zero Unicode musical glyph font dependency — crisp on Linux, Windows, macOS, and Android.

@export var clef: String = "treble" # "treble", "bass", or "grand" (2-octave+ Treble + Bass!)
@export var color_notes: bool = true
@export var key_signature: String = "C"
@export var time_signature: String = "" # e.g. "4/4", "3/4", "6/8"
@export var prefer_flats: bool = false

var note_midis: Array[int] = []
var note_durations: Array[float] = [] # optional per-note beats; < 0 or midi < 0 draws a real Rest
var highlight_index: int = -1 # optional active note highlight for Play-From-Staff phrases
var completed_count: int = 0 # notes before this index tint warm sage green
var rhythm_symbol: String = "" # "", "quarter", "half", "whole", "eighth_pair", "dotted_half", "quarter_rest", "half_rest", "whole_rest", "eighth_rest", "sharp_flat_natural"

const INK_COLOR := Color("#2E3545")
const PAPER_COLOR := Color("#FFFDF7")


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(280, 140)


func show_notes(midis: Array, clef_name: String = "treble") -> void:
	rhythm_symbol = ""
	clef = clef_name
	note_midis.clear()
	note_durations.clear()
	highlight_index = -1
	completed_count = 0
	for m in midis:
		note_midis.append(int(m))
	queue_redraw()


func show_phrase(
	midis: Array,
	durations: Array = [],
	clef_name: String = "treble",
	key_sig: String = "C",
	time_sig: String = "",
	use_flats: bool = false
) -> void:
	rhythm_symbol = ""
	clef = clef_name
	key_signature = key_sig
	time_signature = time_sig
	prefer_flats = use_flats
	note_midis.clear()
	note_durations.clear()
	for i in range(midis.size()):
		note_midis.append(int(midis[i]))
		if i < durations.size():
			note_durations.append(float(durations[i]))
		else:
			note_durations.append(1.0)
	highlight_index = -1
	completed_count = 0
	queue_redraw()


func set_phrase_progress(active_idx: int, done_count: int) -> void:
	highlight_index = active_idx
	completed_count = done_count
	queue_redraw()


func show_rhythm_symbol(symbol_name: String) -> void:
	note_midis.clear()
	note_durations.clear()
	highlight_index = -1
	completed_count = 0
	rhythm_symbol = symbol_name
	queue_redraw()


# ==============================================================================
# SHARED PROCEDURAL VECTOR ENGRAVING HELPERS (used by StaffWidget & SongPlayAlongWidget)
# ==============================================================================

static func draw_accidental(canvas: CanvasItem, acc: String, center: Vector2, scale_h: float, col: Color) -> void:
	if acc.is_empty():
		return
	var h: float = maxf(7.5, scale_h)
	if acc == "#":
		var w: float = h * 0.68
		var v_thick: float = maxf(1.25, h * 0.115)
		var h_thick: float = maxf(1.9, h * 0.215)
		var vx_l: float = center.x - w * 0.26
		var vx_r: float = center.x + w * 0.26
		canvas.draw_line(Vector2(vx_l, center.y - h * 0.78), Vector2(vx_l, center.y + h * 0.90), col, v_thick, true)
		canvas.draw_line(Vector2(vx_r, center.y - h * 0.90), Vector2(vx_r, center.y + h * 0.78), col, v_thick, true)
		# Two angled horizontal bars slanting gently upward left -> right
		canvas.draw_line(Vector2(center.x - w * 0.56, center.y - h * 0.18), Vector2(center.x + w * 0.56, center.y - h * 0.38), col, h_thick, true)
		canvas.draw_line(Vector2(center.x - w * 0.56, center.y + h * 0.38), Vector2(center.x + w * 0.56, center.y + h * 0.18), col, h_thick, true)
	elif acc == "b":
		var w: float = h * 0.66
		var stem_x: float = center.x - w * 0.30
		var v_thick: float = maxf(1.4, h * 0.13)
		var belly_thick: float = maxf(1.65, h * 0.165)
		# Tall vertical stem rising above the belly (belly centers on center.y!)
		canvas.draw_line(Vector2(stem_x, center.y - h * 1.12), Vector2(stem_x, center.y + h * 0.44), col, v_thick, true)
		# Sculpted teardrop belly loop
		var pts := PackedVector2Array([
			Vector2(stem_x, center.y - h * 0.12),
			Vector2(stem_x + w * 0.36, center.y - h * 0.30),
			Vector2(stem_x + w * 0.70, center.y - h * 0.22),
			Vector2(stem_x + w * 0.80, center.y - h * 0.02),
			Vector2(stem_x + w * 0.66, center.y + h * 0.20),
			Vector2(stem_x + w * 0.32, center.y + h * 0.35),
			Vector2(stem_x, center.y + h * 0.43),
		])
		canvas.draw_polyline(pts, col, belly_thick, true)
	elif acc == "n":
		var w: float = h * 0.58
		var v_thick: float = maxf(1.25, h * 0.115)
		var h_thick: float = maxf(1.9, h * 0.205)
		var vx_l: float = center.x - w * 0.30
		var vx_r: float = center.x + w * 0.30
		# Left stem rises up; right stem descends down
		canvas.draw_line(Vector2(vx_l, center.y - h * 0.96), Vector2(vx_l, center.y + h * 0.36), col, v_thick, true)
		canvas.draw_line(Vector2(vx_r, center.y - h * 0.36), Vector2(vx_r, center.y + h * 0.96), col, v_thick, true)
		# Two angled bars forming the crisp central box
		canvas.draw_line(Vector2(vx_l - 0.3, center.y - h * 0.20), Vector2(vx_r + 0.3, center.y - h * 0.35), col, h_thick, true)
		canvas.draw_line(Vector2(vx_l - 0.3, center.y + h * 0.35), Vector2(vx_r + 0.3, center.y + h * 0.20), col, h_thick, true)


static func draw_key_signature(
	canvas: CanvasItem,
	clef_kind: String,
	key_sig: String,
	start_x: float,
	bottom_y: float,
	line_gap: float,
	col: Color,
	step_dx: float = -1.0
) -> float:
	var steps: Array[Dictionary] = MusicTheory.get_key_signature_steps(clef_kind, key_sig)
	if steps.is_empty():
		return start_x
	var dx: float = step_dx if step_dx > 0.0 else clampf(line_gap * 0.78, 8.0, 12.5)
	var glyph_h: float = line_gap * 1.02
	for i in range(steps.size()):
		var item: Dictionary = steps[i]
		var step: int = int(item["step"])
		var acc_type: String = str(item["type"])
		var ax: float = start_x + float(i) * dx
		var ay: float = bottom_y - float(step) * (line_gap * 0.5)
		draw_accidental(canvas, acc_type, Vector2(ax, ay), glyph_h, col)
	return start_x + float(steps.size()) * dx + clampf(line_gap * 0.28, 3.0, 6.0)


static func draw_time_signature(
	canvas: CanvasItem,
	time_sig: String,
	center_x: float,
	top_y: float,
	line_gap: float,
	col: Color
) -> float:
	var clean: String = time_sig.strip_edges()
	if clean.is_empty() or not clean.contains("/"):
		return center_x
	var parts: PackedStringArray = clean.split("/")
	if parts.size() < 2:
		return center_x
	var top_num: String = parts[0].strip_edges()
	var bot_num: String = parts[1].strip_edges()
	if top_num.is_empty() or bot_num.is_empty():
		return center_x
	var font: Font = UITheme.get_display_font()
	if font == null:
		font = ThemeDB.fallback_font
	if font == null:
		return center_x
	var fs: int = clampi(int(round(line_gap * 2.02)), 12, 28)
	var top_sz: Vector2 = font.get_string_size(top_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var bot_sz: Vector2 = font.get_string_size(bot_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var asc: float = font.get_ascent(fs)
	var cap_half: float = asc * 0.36
	var top_cy: float = top_y + line_gap * 1.0
	var bot_cy: float = top_y + line_gap * 3.0
	canvas.draw_string(font, Vector2(center_x - top_sz.x * 0.5, top_cy + cap_half), top_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	canvas.draw_string(font, Vector2(center_x - bot_sz.x * 0.5, bot_cy + cap_half), bot_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return center_x + maxf(line_gap * 0.72, maxf(top_sz.x, bot_sz.x) * 0.5 + 3.0)


static func draw_rest(
	canvas: CanvasItem,
	dur: float,
	cx: float,
	top_y: float,
	line_gap: float,
	col: Color
) -> void:
	var g: float = maxf(6.5, line_gap)
	var mid_y: float = top_y + g * 2.0 # Line 3 (middle staff line)
	var d: float = absf(dur) if absf(dur) > 0.001 else 1.0

	if d >= 3.5:
		# Whole rest: solid bar hanging DOWN from line 4 (2nd line from top)
		var l4_y: float = top_y + g * 1.0
		var rw: float = g * 1.16
		var rh: float = g * 0.48
		canvas.draw_rect(Rect2(cx - rw * 0.5, l4_y, rw, rh), col, true)
	elif d >= 1.75:
		# Half rest: solid bar sitting UP on line 3 (middle line, like a top hat)
		var rw: float = g * 1.16
		var rh: float = g * 0.48
		canvas.draw_rect(Rect2(cx - rw * 0.5, mid_y - rh, rw, rh), col, true)
		if absf(d - 3.0) < 0.15:
			canvas.draw_circle(Vector2(cx + rw * 0.5 + g * 0.35, mid_y - g * 0.48), maxf(2.0, g * 0.17), col)
	elif d <= 0.62:
		# Eighth rest: round bulb + concave flag curve + angled stem
		var bulb_r: float = maxf(2.1, g * 0.24)
		var bulb_c := Vector2(cx - g * 0.24, mid_y - g * 0.44)
		var tip := Vector2(cx + g * 0.36, mid_y - g * 0.58)
		var foot := Vector2(cx - g * 0.14, mid_y + g * 0.96)
		canvas.draw_circle(bulb_c, bulb_r, col)
		var scoop := PackedVector2Array([
			Vector2(bulb_c.x + bulb_r * 0.2, bulb_c.y + bulb_r * 0.45),
			Vector2(cx + g * 0.04, mid_y - g * 0.20),
			Vector2(cx + g * 0.22, mid_y - g * 0.34),
			tip,
		])
		canvas.draw_polyline(scoop, col, maxf(1.8, g * 0.17), true)
		canvas.draw_line(tip, foot, col, maxf(1.8, g * 0.17), true)
	else:
		# Quarter rest: sculpted classic squiggle with bold center slash + lower C-hook
		var p0 := Vector2(cx - g * 0.20, mid_y - g * 1.24)
		var p1 := Vector2(cx + g * 0.26, mid_y - g * 0.60)
		var p2 := Vector2(cx - g * 0.26, mid_y + g * 0.04)
		var p3 := Vector2(cx + g * 0.26, mid_y + g * 0.60)
		var thin_w: float = maxf(1.7, g * 0.16)
		var bold_w: float = maxf(2.8, g * 0.30)
		canvas.draw_line(p0, p1, col, thin_w, true)
		canvas.draw_line(p1, p2, col, bold_w, true)
		canvas.draw_line(p2, p3, col, thin_w, true)
		# Lower curved C-hook
		var hook := PackedVector2Array([
			p3,
			Vector2(cx + g * 0.02, mid_y + g * 0.52),
			Vector2(cx - g * 0.24, mid_y + g * 0.66),
			Vector2(cx - g * 0.26, mid_y + g * 0.96),
			Vector2(cx - g * 0.04, mid_y + g * 1.20),
			Vector2(cx + g * 0.18, mid_y + g * 1.28),
		])
		canvas.draw_polyline(hook, col, maxf(1.9, g * 0.19), true)
		if absf(d - 1.5) < 0.15:
			canvas.draw_circle(Vector2(cx + g * 0.56, mid_y - g * 0.48), maxf(2.0, g * 0.17), col)


static func draw_tie(
	canvas: CanvasItem,
	p1: Vector2,
	p2: Vector2,
	curve_dir: float,
	line_gap: float,
	col: Color
) -> void:
	var span_x: float = absf(p2.x - p1.x)
	if span_x < 4.0:
		return
	var sag: float = clampf(span_x * 0.20, line_gap * 0.52, line_gap * 1.28)
	var mid_pt: Vector2 = (p1 + p2) * 0.5
	var ctrl_outer: Vector2 = mid_pt + Vector2(0.0, curve_dir * (sag + clampf(line_gap * 0.18, 1.8, 3.0)))
	var ctrl_inner: Vector2 = mid_pt + Vector2(0.0, curve_dir * maxf(2.0, sag - clampf(line_gap * 0.06, 0.7, 1.3)))
	var segs: int = 14
	var poly := PackedVector2Array()
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var u: float = 1.0 - t
		var pt: Vector2 = u * u * p1 + 2.0 * u * t * ctrl_outer + t * t * p2
		poly.append(pt)
	for i in range(segs, -1, -1):
		var t: float = float(i) / float(segs)
		var u: float = 1.0 - t
		var pt: Vector2 = u * u * p1 + 2.0 * u * t * ctrl_inner + t * t * p2
		poly.append(pt)
	canvas.draw_colored_polygon(poly, col)


static func draw_beam_quad(
	canvas: CanvasItem,
	p1: Vector2,
	p2: Vector2,
	thickness: float,
	stem_dir: float,
	col: Color
) -> void:
	# stem_dir = -1 (stems up -> beam thickens downward +thickness)
	# stem_dir = +1 (stems down -> beam thickens upward -thickness)
	var dy: float = -stem_dir * thickness
	var poly := PackedVector2Array([
		Vector2(p1.x - 0.8, p1.y),
		Vector2(p2.x + 0.8, p2.y),
		Vector2(p2.x + 0.8, p2.y + dy),
		Vector2(p1.x - 0.8, p1.y + dy),
	])
	canvas.draw_colored_polygon(poly, col)


static func draw_eighth_flag(
	canvas: CanvasItem,
	stem_tip: Vector2,
	stem_dir: float,
	line_gap: float,
	col: Color
) -> void:
	var g: float = line_gap
	var inward: float = -stem_dir # +1 if stem goes up, -1 if stem goes down
	var pts := PackedVector2Array([
		stem_tip,
		stem_tip + Vector2(g * 0.42, inward * g * 0.32),
		stem_tip + Vector2(g * 0.74, inward * g * 0.78),
		stem_tip + Vector2(g * 0.66, inward * g * 1.24),
		stem_tip + Vector2(g * 0.42, inward * g * 1.54),
	])
	canvas.draw_polyline(pts, col, clampf(g * 0.22, 2.2, 3.4), true)


# ==============================================================================
# STAFF RENDERING
# ==============================================================================

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), PAPER_COLOR, true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.0)

	if not rhythm_symbol.is_empty():
		_draw_rhythm_symbol(font)
		return

	if clef == "grand":
		_draw_grand_staff(font)
		return

	var pad_x := 20.0
	var line_gap := clampf(size.y * 0.115, 11.0, 17.0)
	var staff_h := line_gap * 4.0
	var top_y := (size.y - staff_h) * 0.5
	var bottom_y := top_y + staff_h

	# Draw 5 staff lines
	for i in range(5):
		var ly := top_y + float(i) * line_gap
		draw_line(Vector2(pad_x, ly), Vector2(size.x - pad_x, ly), Color("#364156"), 1.8)

	# Draw left barline and clef badge
	draw_line(Vector2(pad_x, top_y), Vector2(pad_x, bottom_y), Color("#364156"), 3.0)
	_draw_clef(pad_x + 24.0, top_y, line_gap, font, clef)

	# Draw Key Signature right after the clef (generous clearance from clef swirl/dots)
	var cursor_x: float = pad_x + 56.0
	cursor_x = draw_key_signature(self, clef, key_signature, cursor_x, bottom_y, line_gap, INK_COLOR)

	# Draw Time Signature when non-empty
	if not time_signature.strip_edges().is_empty():
		var ts_cx: float = cursor_x + clampf(line_gap * 0.65, 9.0, 14.0)
		cursor_x = draw_time_signature(self, time_signature, ts_cx, top_y, line_gap, INK_COLOR) + 4.0

	# Draw notes & rests evenly spaced across remaining staff width
	if note_midis.is_empty():
		return

	var start_x: float = maxf(pad_x + 82.0, cursor_x + 8.0)
	var avail_w: float = maxf(70.0, size.x - start_x - pad_x - 14.0)
	var items: Array[Dictionary] = _build_phrase_items(start_x, avail_w, top_y, bottom_y, top_y, bottom_y, line_gap, false)
	_draw_phrase_items(items, line_gap)


func _draw_grand_staff(font: Font) -> void:
	var pad_x := 24.0
	var line_gap := clampf(size.y * 0.068, 8.5, 13.5)
	var staff_h := line_gap * 4.0
	var gap_between := line_gap * 3.0
	var total_h := staff_h * 2.0 + gap_between
	var top_treble := (size.y - total_h) * 0.5
	var bot_treble := top_treble + staff_h
	var top_bass := bot_treble + gap_between
	var bot_bass := top_bass + staff_h

	# Connecting Grand Staff brace & barline
	draw_line(Vector2(pad_x, top_treble), Vector2(pad_x, bot_bass), Color("#364156"), 3.0)
	draw_line(Vector2(pad_x - 6.0, top_treble + 2.0), Vector2(pad_x - 6.0, bot_bass - 2.0), UITheme.PURPLE, 2.4)
	draw_line(Vector2(pad_x - 6.0, top_treble + 2.0), Vector2(pad_x, top_treble + 2.0), UITheme.PURPLE, 2.4)
	draw_line(Vector2(pad_x - 6.0, bot_bass - 2.0), Vector2(pad_x, bot_bass - 2.0), UITheme.PURPLE, 2.4)

	for i in range(5):
		var ty := top_treble + float(i) * line_gap
		var by := top_bass + float(i) * line_gap
		draw_line(Vector2(pad_x, ty), Vector2(size.x - pad_x, ty), Color("#364156"), 1.6)
		draw_line(Vector2(pad_x, by), Vector2(size.x - pad_x, by), Color("#364156"), 1.6)

	_draw_clef(pad_x + 20.0, top_treble, line_gap, font, "treble")
	_draw_clef(pad_x + 20.0, top_bass, line_gap, font, "bass")

	# Key Signature on BOTH Treble & Bass staves (clear of treble swirl & bass dots)
	var ks_start: float = pad_x + 48.0
	var after_ks_t: float = draw_key_signature(self, "treble", key_signature, ks_start, bot_treble, line_gap, INK_COLOR)
	var after_ks_b: float = draw_key_signature(self, "bass", key_signature, ks_start, bot_bass, line_gap, INK_COLOR)
	var cursor_x: float = maxf(after_ks_t, after_ks_b)

	# Time Signature on BOTH Treble & Bass staves when non-empty
	if not time_signature.strip_edges().is_empty():
		var ts_cx: float = cursor_x + clampf(line_gap * 0.65, 8.0, 12.5)
		var after_ts_t: float = draw_time_signature(self, time_signature, ts_cx, top_treble, line_gap, INK_COLOR)
		var after_ts_b: float = draw_time_signature(self, time_signature, ts_cx, top_bass, line_gap, INK_COLOR)
		cursor_x = maxf(after_ts_t, after_ts_b) + 4.0

	if note_midis.is_empty():
		return

	var start_x: float = maxf(pad_x + 74.0, cursor_x + 8.0)
	var avail_w: float = maxf(70.0, size.x - start_x - pad_x - 14.0)
	var items: Array[Dictionary] = _build_phrase_items(start_x, avail_w, top_treble, bot_treble, top_bass, bot_bass, line_gap, true)
	_draw_phrase_items(items, line_gap)


func _build_phrase_items(
	start_x: float,
	avail_w: float,
	top_treble: float,
	bot_treble: float,
	top_bass: float,
	bot_bass: float,
	line_gap: float,
	is_grand: bool
) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var count: int = note_midis.size()
	for i in range(count):
		var midi: int = note_midis[i]
		var dur: float = note_durations[i] if i < note_durations.size() else 1.0
		var is_rest: bool = (midi < 0) or (dur < 0.0)
		var abs_dur: float = absf(dur) if absf(dur) > 0.001 else 1.0
		var nx: float = start_x + avail_w * (float(i) + 0.5) / float(count)

		var target_clef: String = clef
		var t_y: float = top_treble
		var b_y: float = bot_treble
		if is_grand:
			if is_rest or midi >= 60:
				target_clef = "treble"
				t_y = top_treble
				b_y = bot_treble
			else:
				target_clef = "bass"
				t_y = top_bass
				b_y = bot_bass

		var is_done: bool = (i < completed_count)
		var is_active: bool = (i == highlight_index)
		var col: Color = INK_COLOR
		if is_done:
			col = UITheme.GREEN_SHADOW
		elif not is_rest and color_notes:
			col = MusicTheory.midi_to_color(midi)

		var step: int = 4
		var acc: String = ""
		var ny: float = t_y + line_gap * 2.0
		if not is_rest:
			var info: Dictionary = MusicTheory.midi_to_staff_step_in_key(midi, target_clef, key_signature, prefer_flats)
			step = int(info["step"])
			acc = str(info["accidental"])
			ny = b_y - float(step) * (line_gap * 0.5)

		items.append({
			"idx": i,
			"midi": midi,
			"dur": abs_dur,
			"is_rest": is_rest,
			"nx": nx,
			"ny": ny,
			"step": step,
			"acc": acc,
			"target_clef": target_clef,
			"top_y": t_y,
			"bottom_y": b_y,
			"col": col,
			"is_active": is_active,
			"is_done": is_done,
			"beamed": false,
		})
	return items


func _draw_phrase_items(items: Array[Dictionary], line_gap: float) -> void:
	# 1. Pair consecutive non-rest eighth notes (dur <= 0.55) on the same staff into beamed pairs!
	var beam_pairs: Array[Array] = []
	var idx: int = 0
	while idx < items.size():
		if idx + 1 < items.size():
			var a: Dictionary = items[idx]
			var b: Dictionary = items[idx + 1]
			var a_ok: bool = (not bool(a["is_rest"])) and float(a["dur"]) <= 0.55
			var b_ok: bool = (not bool(b["is_rest"])) and float(b["dur"]) <= 0.55
			if a_ok and b_ok and str(a["target_clef"]) == str(b["target_clef"]):
				a["beamed"] = true
				b["beamed"] = true
				beam_pairs.append([idx, idx + 1])
				idx += 2
				continue
		idx += 1

	# 2. Draw active highlights, ledger lines, noteheads, dots, accidentals, rests, and individual stems
	for item in items:
		var nx: float = float(item["nx"])
		var ny: float = float(item["ny"])
		var col: Color = item["col"]
		var is_active: bool = bool(item["is_active"])
		var dur: float = float(item["dur"])

		if is_active:
			draw_circle(Vector2(nx, ny), line_gap * 1.12, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.34))
			draw_arc(Vector2(nx, ny), line_gap * 1.12, 0.0, TAU, 24, UITheme.ORANGE, 2.0, true)

		if bool(item["is_rest"]):
			draw_rest(self, dur, nx, float(item["top_y"]), line_gap, col)
			continue

		var step: int = int(item["step"])
		var bottom_y: float = float(item["bottom_y"])
		var acc: String = str(item["acc"])

		# Ledger lines below staff (step <= -2)
		if step <= -2:
			var s := -2
			while s >= step:
				var ly := bottom_y - float(s) * (line_gap * 0.5)
				draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), Color("#364156"), 1.7)
				s -= 2

		# Ledger lines above staff (step >= 10)
		if step >= 10:
			var s2 := 10
			while s2 <= step:
				var ly := bottom_y - float(s2) * (line_gap * 0.5)
				draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), Color("#364156"), 1.7)
				s2 += 2

		var is_whole: bool = dur >= 3.5
		var is_hollow: bool = dur >= 1.75
		var is_eighth: bool = dur <= 0.62
		var is_dotted: bool = (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15) or (absf(dur - 0.75) < 0.1)

		var rx: float = line_gap * (0.62 if is_whole else 0.54)
		var ry: float = line_gap * 0.41
		_draw_notehead(Vector2(nx, ny), rx, ry, col, not is_hollow)

		# Augmentation dot (nudged cleanly into adjacent space when note sits on a line)
		if is_dotted:
			var dot_y: float = ny - line_gap * 0.24 if (posmod(step, 2) == 0) else ny
			draw_circle(Vector2(nx + rx + clampf(line_gap * 0.36, 4.0, 6.0), dot_y), clampf(line_gap * 0.17, 2.0, 3.0), col)

		# Individual stem + flag (skipped if whole note or part of a beamed pair)
		if not is_whole and not bool(item["beamed"]):
			var stem_len: float = line_gap * 2.85
			if step < 4:
				var sx: float = nx + rx * 0.88
				var tip := Vector2(sx, ny - stem_len)
				draw_line(Vector2(sx, ny), tip, col, 2.1, true)
				if is_eighth:
					draw_eighth_flag(self, tip, -1.0, line_gap, col)
			else:
				var sx: float = nx - rx * 0.88
				var tip := Vector2(sx, ny + stem_len)
				draw_line(Vector2(sx, ny), tip, col, 2.1, true)
				if is_eighth:
					draw_eighth_flag(self, tip, 1.0, line_gap, col)

		# Crisp vector sharp / flat / natural to the left of notehead
		if not acc.is_empty():
			draw_accidental(self, acc, Vector2(nx - line_gap * 1.18, ny), line_gap * 1.04, col)

	# 3. Draw beamed eighth-note stems & sleek slanted beams
	for pair in beam_pairs:
		var a: Dictionary = items[int(pair[0])]
		var b: Dictionary = items[int(pair[1])]
		var avg_step: float = (float(a["step"]) + float(b["step"])) * 0.5
		var stem_dir: float = -1.0 if avg_step < 4.0 else 1.0
		var rx: float = line_gap * 0.54
		var sx1: float = float(a["nx"]) + (-stem_dir) * rx * 0.88
		var sx2: float = float(b["nx"]) + (-stem_dir) * rx * 0.88
		var ny1: float = float(a["ny"])
		var ny2: float = float(b["ny"])

		var base_len: float = line_gap * 2.85
		var min_len: float = line_gap * 2.10
		var t1: float = ny1 + stem_dir * base_len
		var t2: float = ny2 + stem_dir * base_len
		var max_dy: float = line_gap * 1.05
		if absf(t2 - t1) > max_dy:
			var mid_t: float = (t1 + t2) * 0.5
			var sgn: float = 1.0 if t2 > t1 else -1.0
			t1 = mid_t - sgn * max_dy * 0.5
			t2 = mid_t + sgn * max_dy * 0.5
		if stem_dir < 0.0:
			var push_up: float = maxf(0.0, maxf(t1 - (ny1 - min_len), t2 - (ny2 - min_len)))
			t1 -= push_up
			t2 -= push_up
		else:
			var push_dn: float = maxf(0.0, maxf((ny1 + min_len) - t1, (ny2 + min_len) - t2))
			t1 += push_dn
			t2 += push_dn

		var col1: Color = a["col"]
		var col2: Color = b["col"]
		var beam_col: Color = col1 if col1 == col2 else INK_COLOR
		draw_line(Vector2(sx1, ny1), Vector2(sx1, t1), col1, 2.1, true)
		draw_line(Vector2(sx2, ny2), Vector2(sx2, t2), col2, 2.1, true)
		draw_beam_quad(self, Vector2(sx1, t1), Vector2(sx2, t2), clampf(line_gap * 0.34, 3.4, 5.2), stem_dir, beam_col)


func _draw_clef(cx: float, top_y: float, gap: float, font: Font, clef_kind: String = "treble") -> void:
	var badge_col := UITheme.BLUE if clef_kind == "treble" else UITheme.PURPLE
	var center_y := top_y + gap * 2.0
	if clef_kind == "treble":
		# Stylized G-clef swirl around G4 line (2nd line from bottom = top_y + gap * 3)
		var g_y := top_y + gap * 3.0
		draw_line(Vector2(cx, top_y - gap * 0.6), Vector2(cx, top_y + gap * 4.5), badge_col, 2.8, true)
		draw_arc(Vector2(cx, g_y), gap * 0.72, 0.0, TAU, 24, badge_col, 2.8, true)
		draw_arc(Vector2(cx + 3.0, top_y + gap * 0.8), gap * 0.75, -PI * 0.6, PI * 0.65, 20, badge_col, 2.8, true)
		if font != null:
			draw_string(font, Vector2(cx - 16.0, maxf(13.0, top_y - 10.0)), "TREBLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_col)
	else:
		# Stylized F-clef curve + 2 dots straddling F3 line (2nd line from top = top_y + gap)
		var f_y := top_y + gap
		draw_circle(Vector2(cx - 6.0, f_y), 4.6, badge_col)
		draw_arc(Vector2(cx - 2.0, center_y), gap * 1.15, -PI * 0.6, PI * 0.45, 22, badge_col, 3.0, true)
		draw_circle(Vector2(cx + 13.0, f_y - gap * 0.45), 2.8, badge_col)
		draw_circle(Vector2(cx + 13.0, f_y + gap * 0.45), 2.8, badge_col)
		if font != null:
			draw_string(font, Vector2(cx - 12.0, maxf(13.0, top_y - 10.0)), "BASS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_col)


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
		draw_colored_polygon(pts, PAPER_COLOR)
		pts.append(pts[0])
		draw_polyline(pts, col, 2.8, true)


func _draw_rhythm_symbol(font: Font) -> void:
	var c := size * 0.5 + Vector2(0, 8.0)
	var col := UITheme.RED
	var label := ""

	if rhythm_symbol == "quarter":
		_draw_notehead(c, 16.0, 12.0, col, true)
		draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + 14.0, c.y - 54.0), col, 4.0, true)
		label = "Quarter Note"
	elif rhythm_symbol == "half":
		_draw_notehead(c, 16.0, 12.0, UITheme.BLUE, false)
		draw_line(Vector2(c.x + 14.0, c.y), Vector2(c.x + 14.0, c.y - 54.0), UITheme.BLUE, 4.0, true)
		label = "Half Note"
	elif rhythm_symbol == "dotted_half":
		var dh_c := c + Vector2(-8.0, 0.0)
		_draw_notehead(dh_c, 16.0, 12.0, UITheme.TEAL, false)
		draw_line(Vector2(dh_c.x + 14.0, dh_c.y), Vector2(dh_c.x + 14.0, dh_c.y - 54.0), UITheme.TEAL, 4.0, true)
		draw_circle(Vector2(dh_c.x + 28.0, dh_c.y), 5.5, UITheme.TEAL)
		label = "Dotted Half Note (3 Beats)"
	elif rhythm_symbol == "whole":
		_draw_notehead(c - Vector2(0, 12.0), 20.0, 13.0, UITheme.GREEN, false)
		label = "Whole Note"
	elif rhythm_symbol == "eighth_pair":
		var c1 := c + Vector2(-24.0, 0.0)
		var c2 := c + Vector2(24.0, 0.0)
		_draw_notehead(c1, 14.0, 10.0, UITheme.ORANGE, true)
		_draw_notehead(c2, 14.0, 10.0, UITheme.ORANGE, true)
		draw_line(Vector2(c1.x + 12.0, c1.y), Vector2(c1.x + 12.0, c1.y - 50.0), UITheme.ORANGE, 3.5, true)
		draw_line(Vector2(c2.x + 12.0, c2.y), Vector2(c2.x + 12.0, c2.y - 50.0), UITheme.ORANGE, 3.5, true)
		draw_line(Vector2(c1.x + 11.0, c1.y - 50.0), Vector2(c2.x + 13.0, c2.y - 50.0), UITheme.ORANGE, 7.0, true)
		label = "Pair of Eighth Notes"
	elif rhythm_symbol == "quarter_rest":
		_draw_mini_card_staff(c.x, c.y - 12.0, 16.0)
		draw_rest(self, 1.0, c.x, c.y - 12.0 - 32.0, 16.0, UITheme.PURPLE)
		label = "Quarter Rest (1 Beat)"
	elif rhythm_symbol == "half_rest":
		_draw_mini_card_staff(c.x, c.y - 12.0, 16.0)
		draw_rest(self, 2.0, c.x, c.y - 12.0 - 32.0, 16.0, UITheme.BLUE)
		label = "Half Rest (2 Beats)"
	elif rhythm_symbol == "whole_rest":
		_draw_mini_card_staff(c.x, c.y - 12.0, 16.0)
		draw_rest(self, 4.0, c.x, c.y - 12.0 - 32.0, 16.0, UITheme.GREEN)
		label = "Whole Rest (4 Beats)"
	elif rhythm_symbol == "eighth_rest":
		_draw_mini_card_staff(c.x, c.y - 12.0, 16.0)
		draw_rest(self, 0.5, c.x, c.y - 12.0 - 32.0, 16.0, UITheme.ORANGE)
		label = "Eighth Rest (1/2 Beat)"
	elif rhythm_symbol == "sharp_flat_natural":
		var span: float = minf(size.x * 0.28, 92.0)
		var gy: float = c.y - 16.0
		var gh: float = clampf(size.y * 0.21, 20.0, 30.0)
		draw_accidental(self, "#", Vector2(c.x - span, gy), gh, UITheme.RED)
		draw_accidental(self, "b", Vector2(c.x, gy + 4.0), gh, UITheme.BLUE)
		draw_accidental(self, "n", Vector2(c.x + span, gy), gh, UITheme.GREEN)
		if font != null:
			draw_string(font, Vector2(c.x - span - 36.0, gy + gh + 10.0), "Sharp", HORIZONTAL_ALIGNMENT_CENTER, 72.0, 12, UITheme.RED_SHADOW)
			draw_string(font, Vector2(c.x - 36.0, gy + gh + 10.0), "Flat", HORIZONTAL_ALIGNMENT_CENTER, 72.0, 12, UITheme.BLUE_SHADOW)
			draw_string(font, Vector2(c.x + span - 36.0, gy + gh + 10.0), "Natural", HORIZONTAL_ALIGNMENT_CENTER, 72.0, 12, UITheme.GREEN_SHADOW)
		label = "Sharp · Flat · Natural"

	if font != null and not label.is_empty():
		var lbl_fs: int = 14
		while lbl_fs > 10 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs).x > size.x - 16.0:
			lbl_fs -= 1
		draw_string(font, Vector2(0.0, size.y - 10.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, lbl_fs, UITheme.TEXT_MUTED)


func _draw_mini_card_staff(cx: float, mid_y: float, gap: float) -> void:
	var half_w: float = minf(size.x * 0.34, 110.0)
	var top_y: float = mid_y - gap * 2.0
	for i in range(5):
		var ly: float = top_y + float(i) * gap
		draw_line(Vector2(cx - half_w, ly), Vector2(cx + half_w, ly), Color(0.21, 0.25, 0.34, 0.26), 1.5)
