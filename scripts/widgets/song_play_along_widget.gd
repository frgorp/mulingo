class_name SongPlayAlongWidget
extends Control

# Adaptive Play-Along Notation & Vocal Pitch Bar for the Global Songbook!
# Follows Mulingo's 3-tier instrument notation policy:
#  - Set-pitch instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet)
#    AND Variable string instruments (Violin, Cello):
#      Draws REAL SCROLLING SHEET MUSIC NOTATION (Treble, Bass, or Grand Staff with
#      authentic quarter/half/whole/eighth noteheads, stems, flags, dots, ledger lines,
#      sharp accidentals, measure barlines, chord symbols, and a smooth gold playhead)!
#  - Singing (Voice) ONLY:
#      Draws the scrolling Vocal Pitch Bar lane + live vocal pitch trail, while always
#      prominently displaying the current target note & heard note!

var instrument_id: String = MusicTheory.INSTRUMENT_PIANO
var events: Array[Dictionary] = []
var active_idx: int = 0
var current_beat: float = 0.0
var beats_per_bar: int = 4
var is_running: bool = false
var wait_mode: bool = true
var hide_cues: bool = false
var level_num: int = 1
var culture_text: String = "Japan"
var hits: int = 0
var combo: int = 0
var count_in_num: int = 0
var hit_flash: float = 0.0

var _live_pitch_info: Dictionary = {}
var _pitch_trail: Array[Dictionary] = []
const MAX_TRAIL := 56
const NARROW_BREAKPOINT := 560.0


func _ready() -> void:
	custom_minimum_size = Vector2(260, 168)


func is_narrow_layout() -> bool:
	return size.x < NARROW_BREAKPOINT


func get_layout_metrics() -> Dictionary:
	var narrow := is_narrow_layout()
	var is_vocal := MusicTheory.get_notation_mode(instrument_id) == MusicTheory.NOTATION_PITCH_BAR_ONLY
	if is_vocal:
		var top_h := 30.0 if narrow else 0.0
		var left_w := 0.0 if narrow else 172.0
		var track_x := 8.0 if narrow else left_w
		var track_w := maxf(140.0, size.x - track_x - (8.0 if narrow else 12.0))
		var lead_in := 0.50 if narrow else 1.15
		var vis_beats := clampf(track_w / 82.0, 2.95, 4.2) if narrow else minf(7.5, maxf(4.2, track_w / 74.0))
		var px_per_beat := track_w / maxf(1.0, vis_beats)
		var future_beats := maxf(1.5, vis_beats - lead_in)
		return {
			"is_narrow": narrow,
			"top_strip_h": top_h,
			"left_w": left_w,
			"track_x": track_x,
			"track_w": track_w,
			"lead_in_beats": lead_in,
			"visible_beats": vis_beats,
			"future_beats": future_beats,
			"px_per_beat": px_per_beat,
		}
	else:
		var top_h := 24.0 if narrow else 0.0
		var left_w := 0.0 if narrow else 146.0
		var staff_left := 12.0 if narrow else (left_w + 14.0)
		var staff_right := size.x - (10.0 if narrow else 16.0)
		var clef_zone_w := 34.0 if narrow else 48.0
		var track_x := staff_left + clef_zone_w
		var track_w := maxf(140.0, staff_right - track_x)
		var lead_in := 0.45 if narrow else 0.95
		# On narrow phones (< 560px), show ~2.5-3.2 beats ahead so eighth notes stay >= 34px apart!
		var vis_beats := clampf(track_w / 84.0, 2.95, 3.65) if narrow else minf(7.5, maxf(4.2, track_w / 74.0))
		var px_per_beat := track_w / maxf(1.0, vis_beats)
		if narrow and px_per_beat < 72.0:
			px_per_beat = 72.0
			vis_beats = track_w / px_per_beat
		var future_beats := maxf(1.5, vis_beats - lead_in)
		return {
			"is_narrow": narrow,
			"top_strip_h": top_h,
			"left_w": left_w,
			"staff_left": staff_left,
			"staff_right": staff_right,
			"clef_zone_w": clef_zone_w,
			"track_x": track_x,
			"track_w": track_w,
			"lead_in_beats": lead_in,
			"visible_beats": vis_beats,
			"future_beats": future_beats,
			"px_per_beat": px_per_beat,
		}


func set_instrument(inst_id: String) -> void:
	instrument_id = inst_id
	_pitch_trail.clear()
	queue_redraw()


func feed_live_pitch(info: Dictionary) -> void:
	_live_pitch_info = info
	if MusicTheory.get_notation_mode(instrument_id) == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		_pitch_trail.append({
			"detected": bool(info.get("detected", false)),
			"midi": float(info.get("midi_float", -1.0)),
		})
		if _pitch_trail.size() > MAX_TRAIL:
			_pitch_trail.remove_at(0)
		queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 3.5)
		dirty = true
	if dirty or is_running:
		queue_redraw()


func trigger_hit() -> void:
	hit_flash = 1.0
	queue_redraw()


func get_active_clef() -> String:
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return "bass"
	if instrument_id == MusicTheory.INSTRUMENT_PIANO:
		var has_low := false
		var has_high := false
		for ev in events:
			var m := int(ev["midi"])
			if m < 60:
				has_low = true
			if m >= 62:
				has_high = true
		if has_low and has_high:
			return "grand"
		if has_low and not has_high:
			return "bass"
	return "treble"


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if MusicTheory.get_notation_mode(instrument_id) == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		_draw_vocal_pitch_bar(font)
	else:
		_draw_scrolling_sheet_music(font)


# ==============================================================================
# 1. REAL SCROLLING SHEET MUSIC NOTATION (Piano, Guitar, Ukulele, Winds, Brass, Violin, Cello)
# ==============================================================================
func _draw_scrolling_sheet_music(font: Font) -> void:
	# Warm hand-crafted parchment sheet-music surface
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.5)

	var metrics := get_layout_metrics()
	var is_narrow: bool = bool(metrics["is_narrow"])
	var top_strip_h: float = float(metrics["top_strip_h"])
	var left_w: float = float(metrics["left_w"])
	var lvl_col := UITheme.GREEN if level_num == 1 else (UITheme.BLUE if level_num == 2 else (UITheme.ORANGE if level_num == 3 else UITheme.RED))
	var clef := get_active_clef()

	if is_narrow:
		# Sleek compact top metadata strip (~24px) giving the scrolling staff almost the FULL width!
		draw_rect(Rect2(3.0, 3.0, size.x - 6.0, top_strip_h), Color("#F4ECDC"), true)
		draw_rect(Rect2(3.0, 3.0, 5.0, top_strip_h), lvl_col, true)
		draw_line(Vector2(3.0, 3.0 + top_strip_h), Vector2(size.x - 3.0, 3.0 + top_strip_h), UITheme.BORDER_SOFT, 1.2)
		if font != null:
			var clef_short := "GRAND" if clef == "grand" else ("BASS" if clef == "bass" else "TREBLE")
			var left_meta := "Lv %d · Hits %d/%d" % [level_num, hits, events.size()]
			if combo >= 2:
				left_meta += " · x%d!" % combo
			draw_string(font, Vector2(14.0, 19.0), left_meta, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84.0, 11, UITheme.TEXT_DARK)
			draw_string(font, Vector2(size.x - 76.0, 19.0), clef_short, HORIZONTAL_ALIGNMENT_RIGHT, 66.0, 11, UITheme.BLUE_SHADOW)
	else:
		# Left Storybook Info Strip
		draw_rect(Rect2(4.0, 4.0, left_w - 8.0, size.y - 8.0), Color("#F4ECDC"), true)
		draw_rect(Rect2(4.0, 4.0, 6.0, size.y - 8.0), lvl_col, true)
		draw_line(Vector2(left_w, 6.0), Vector2(left_w, size.y - 6.0), UITheme.BORDER_SOFT, 1.5)

		if font != null:
			draw_string(font, Vector2(18.0, 26.0), "LEVEL %d" % level_num, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, lvl_col.darkened(0.15))
			draw_string(font, Vector2(18.0, 45.0), culture_text, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.TEXT_DARK)
			draw_string(font, Vector2(18.0, 74.0), "Hits: %d / %d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, UITheme.GREEN_SHADOW)
			if combo >= 2:
				draw_string(font, Vector2(18.0, 96.0), "Combo x%d!" % combo, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, UITheme.ORANGE_SHADOW)
			else:
				draw_string(font, Vector2(18.0, 96.0), "Wait Mode" if wait_mode else "Band Mode", HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.TEXT_MUTED)
			var clef_tag := "GRAND STAFF" if clef == "grand" else ("BASS CLEF" if clef == "bass" else "TREBLE CLEF")
			draw_string(font, Vector2(18.0, size.y - 16.0), clef_tag, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 11, UITheme.BLUE_SHADOW)

	# Sheet Music Canvas Geometry
	var canvas_top := (3.0 + top_strip_h) if is_narrow else 0.0
	var canvas_h := maxf(104.0, size.y - canvas_top)
	var staff_left: float = float(metrics["staff_left"])
	var staff_right: float = float(metrics["staff_right"])
	var track_x: float = float(metrics["track_x"])
	var ink := Color("#2E3545")

	var is_grand := (clef == "grand")
	var line_gap := 12.0
	if is_narrow:
		line_gap = clampf(canvas_h * 0.056, 7.5, 9.5) if is_grand else clampf(canvas_h * 0.082, 9.5, 13.0)
	else:
		line_gap = clampf(size.y * 0.068, 8.5, 11.5) if is_grand else clampf(size.y * 0.088, 11.5, 15.0)
	var staff_h := line_gap * 4.0
	var top_treble := 0.0
	var bot_treble := 0.0
	var top_bass := 0.0
	var bot_bass := 0.0
	var top_single := 0.0
	var bot_single := 0.0
	var chord_y := (canvas_top + 15.0) if is_narrow else 15.0
	var clef_cx := staff_left + (15.0 if is_narrow else 21.0)

	if is_grand:
		var gap_between := line_gap * (2.3 if is_narrow else 2.6)
		var total_h := staff_h * 2.0 + gap_between
		if is_narrow:
			var avail_top := chord_y + 7.0
			var avail_bot := size.y - 22.0
			top_treble = avail_top + maxf(0.0, (avail_bot - avail_top - total_h) * 0.5)
		else:
			top_treble = (size.y - total_h) * 0.5 + 8.0
		bot_treble = top_treble + staff_h
		top_bass = bot_treble + gap_between
		bot_bass = top_bass + staff_h

		# Left Grand Staff Brace & Double Barline
		draw_line(Vector2(staff_left, top_treble), Vector2(staff_left, bot_bass), ink, 2.6)
		draw_line(Vector2(staff_left - 4.5, top_treble + 2.0), Vector2(staff_left - 4.5, bot_bass - 2.0), UITheme.PURPLE, 2.0)
		draw_line(Vector2(staff_left - 4.5, top_treble + 2.0), Vector2(staff_left, top_treble + 2.0), UITheme.PURPLE, 2.0)
		draw_line(Vector2(staff_left - 4.5, bot_bass - 2.0), Vector2(staff_left, bot_bass - 2.0), UITheme.PURPLE, 2.0)

		for i in range(5):
			var ty := top_treble + float(i) * line_gap
			var by := top_bass + float(i) * line_gap
			draw_line(Vector2(staff_left, ty), Vector2(staff_right, ty), Color(ink.r, ink.g, ink.b, 0.68), 1.4)
			draw_line(Vector2(staff_left, by), Vector2(staff_right, by), Color(ink.r, ink.g, ink.b, 0.68), 1.4)

		_draw_clef_glyph(clef_cx, top_treble, line_gap, "treble")
		_draw_clef_glyph(clef_cx, top_bass, line_gap, "bass")
	else:
		if is_narrow:
			var avail_top := chord_y + 9.0
			var avail_bot := size.y - 24.0
			top_single = avail_top + maxf(0.0, (avail_bot - avail_top - staff_h) * 0.5)
		else:
			top_single = (size.y - staff_h) * 0.5 + 10.0
		bot_single = top_single + staff_h
		draw_line(Vector2(staff_left, top_single), Vector2(staff_left, bot_single), ink, 2.6)
		for i in range(5):
			var ly := top_single + float(i) * line_gap
			draw_line(Vector2(staff_left, ly), Vector2(staff_right, ly), Color(ink.r, ink.g, ink.b, 0.72), 1.5)
		_draw_clef_glyph(clef_cx, top_single, line_gap, clef)

	if events.is_empty():
		return

	var visible_beats: float = float(metrics["visible_beats"])
	var px_per_beat: float = float(metrics["px_per_beat"])
	var lead_in_beats: float = float(metrics["lead_in_beats"])
	var hit_x := track_x + px_per_beat * lead_in_beats
	var display_beat := current_beat
	if wait_mode and active_idx < events.size():
		display_beat = float(events[active_idx]["beat"])

	var bar_top := top_treble if is_grand else top_single
	var bar_bot := bot_bass if is_grand else bot_single

	# Vertical Measure Barlines
	var bpb := maxi(2, beats_per_bar)
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < track_x or bx > staff_right:
			continue
		if b % bpb == 0:
			draw_line(Vector2(bx, bar_top), Vector2(bx, bar_bot), Color(ink.r, ink.g, ink.b, 0.55), 1.8)
		else:
			draw_line(Vector2(bx, bar_top), Vector2(bx, bar_bot), Color(ink.r, ink.g, ink.b, 0.12), 1.0)

	# Glowing Gold Playhead Cursor (subtle vertical guide behind the active note)
	var playhead_pad := 9.0 if is_narrow else 12.0
	draw_line(Vector2(hit_x, bar_top - playhead_pad), Vector2(hit_x, bar_bot + playhead_pad), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.28 + hit_flash * 0.45), 10.0 + hit_flash * 8.0)
	draw_line(Vector2(hit_x, bar_top - playhead_pad), Vector2(hit_x, bar_bot + playhead_pad), Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.85), 2.2)

	# Draw Real Musical Notes on the Scrolling Staff!
	var label_y := minf(size.y - 5.0, maxf(bar_bot + 22.0, bar_bot + line_gap * 1.85))
	var last_chord_drawn := ""
	var last_chord_end_x := -9999.0
	var last_label_end_x := -9999.0
	var note_font_sz := 10 if is_narrow else 11
	var chord_font_sz := 11 if is_narrow else 12

	for i in range(events.size()):
		var ev: Dictionary = events[i]
		var eb: float = float(ev["beat"])
		var dur: float = float(ev["dur"])
		var nx := hit_x + (eb - display_beat) * px_per_beat
		if nx < track_x + 4.0 or nx > staff_right - 10.0:
			continue

		# Chord symbol neatly above the staff (guarded against any horizontal collision!)
		var ch := str(ev.get("chord", ""))
		if font != null and not ch.is_empty() and ch != last_chord_drawn and nx >= track_x:
			var ch_w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, chord_font_sz).x
			var ch_x := clampf(nx - 8.0, track_x + 2.0, staff_right - ch_w - 4.0)
			if ch_x >= last_chord_end_x + 6.0 and nx <= staff_right - 12.0:
				last_chord_drawn = ch
				last_chord_end_x = ch_x + ch_w
				draw_string(font, Vector2(ch_x, chord_y), ch, HORIZONTAL_ALIGNMENT_LEFT, ch_w + 6.0, chord_font_sz, UITheme.BLUE_SHADOW)

		var m: int = int(ev["midi"])
		var target_clef := clef
		var bottom_y := bot_single
		if is_grand:
			if m >= 60:
				target_clef = "treble"
				bottom_y = bot_treble
			else:
				target_clef = "bass"
				bottom_y = bot_bass

		var is_cur := (i == active_idx)
		var is_hit := bool(ev.get("hit", false))
		var is_missed := bool(ev.get("missed", false))

		var note_col := ink
		if is_hit:
			note_col = UITheme.GREEN_SHADOW
		elif is_missed:
			note_col = Color("#9A958A")
		elif not hide_cues:
			note_col = MusicTheory.midi_to_color(m).darkened(0.12)

		_draw_staff_note(m, dur, target_clef, nx, bottom_y, line_gap, note_col, is_cur, font)

		# Helpful compact note name below the staff when visual cues are enabled (hidden in Sight-Reading!)
		if font != null and not hide_cues and nx >= track_x + 4.0 and nx <= staff_right - 10.0:
			var ntxt := str(ev.get("label", ""))
			var lbl_w := maxf(24.0, font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, note_font_sz).x + 2.0)
			var lx := clampf(nx - lbl_w * 0.5, track_x + 2.0, staff_right - lbl_w)
			if lx >= last_label_end_x + 3.0 or is_cur:
				last_label_end_x = lx + lbl_w
				var lcol := UITheme.ORANGE_SHADOW if is_cur else (UITheme.GREEN_SHADOW if is_hit else UITheme.TEXT_MUTED)
				draw_string(font, Vector2(lx, label_y), ntxt, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, note_font_sz, lcol)

	_draw_count_in_overlay(font)


func _draw_staff_note(midi: int, dur: float, target_clef: String, nx: float, bottom_y: float, line_gap: float, col: Color, is_active: bool, font: Font) -> void:
	var info := MusicTheory.midi_to_staff_step(midi, target_clef)
	var step: int = int(info["step"])
	var acc: String = str(info["accidental"])
	var ny := bottom_y - float(step) * (line_gap * 0.5)
	var ink := Color("#2E3545")

	# Active note soft gold spotlight halo
	if is_active:
		draw_circle(Vector2(nx, ny), line_gap * 1.15, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.34))
		draw_arc(Vector2(nx, ny), line_gap * 1.15, 0.0, TAU, 24, UITheme.ORANGE, 2.0)

	# Ledger lines below staff (step <= -2)
	if step <= -2:
		var s := -2
		while s >= step:
			var ly := bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ink, 1.6)
			s -= 2

	# Ledger lines above staff (step >= 10)
	if step >= 10:
		var s2 := 10
		while s2 <= step:
			var ly := bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ink, 1.6)
			s2 += 2

	# Rhythm-accurate notehead: hollow for half (>=1.75b) / whole (>=3.5b), filled for quarter/eighth
	var is_whole := dur >= 3.5
	var is_hollow := dur >= 1.75
	var is_eighth := dur <= 0.62
	var is_dotted := (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15)

	var rx := line_gap * (0.62 if is_whole else 0.54)
	var ry := line_gap * 0.40
	_draw_notehead_oval(Vector2(nx, ny), rx, ry, col, not is_hollow)

	# Stem & Eighth-note Flag (omitted on whole notes)
	if not is_whole:
		var stem_len := line_gap * 2.85
		if step < 4:
			var sx := nx + rx * 0.88
			draw_line(Vector2(sx, ny), Vector2(sx, ny - stem_len), col, 2.0)
			if is_eighth:
				draw_line(Vector2(sx, ny - stem_len), Vector2(sx + line_gap * 0.72, ny - stem_len + line_gap * 0.9), col, 2.4)
		else:
			var sx := nx - rx * 0.88
			draw_line(Vector2(sx, ny), Vector2(sx, ny + stem_len), col, 2.0)
			if is_eighth:
				draw_line(Vector2(sx, ny + stem_len), Vector2(sx + line_gap * 0.72, ny + stem_len - line_gap * 0.9), col, 2.4)

	# Augmentation dot (dotted quarter / dotted half)
	if is_dotted:
		var dot_y := ny - line_gap * 0.22 if (posmod(step, 2) == 0) else ny
		draw_circle(Vector2(nx + rx + 5.5, dot_y), 2.5, col)

	# Sharp accidental
	if acc == "#" and font != null:
		draw_string(font, Vector2(nx - line_gap * 1.45, ny + 5.0), "#", HORIZONTAL_ALIGNMENT_LEFT, -1, clampi(int(line_gap * 1.1), 12, 16), col)


func _draw_notehead_oval(center: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	var segs := 18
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
		# Cream interior so staff lines don't cut through hollow half/whole notes
		draw_colored_polygon(pts, Color("#FFFDF7"))
		pts.append(pts[0])
		draw_polyline(pts, col, 2.5)


func _draw_clef_glyph(cx: float, top_y: float, gap: float, clef_kind: String) -> void:
	var badge_col := UITheme.BLUE_SHADOW if clef_kind == "treble" else UITheme.PURPLE_SHADOW
	var center_y := top_y + gap * 2.0
	if clef_kind == "treble":
		var g_y := top_y + gap * 3.0
		draw_line(Vector2(cx, top_y - gap * 0.55), Vector2(cx, top_y + gap * 4.45), badge_col, 2.6)
		draw_arc(Vector2(cx, g_y), gap * 0.68, 0.0, TAU, 22, badge_col, 2.6)
		draw_arc(Vector2(cx + 2.5, top_y + gap * 0.8), gap * 0.72, -PI * 0.6, PI * 0.65, 18, badge_col, 2.6)
	else:
		var f_y := top_y + gap
		draw_circle(Vector2(cx - 5.0, f_y), 4.2, badge_col)
		draw_arc(Vector2(cx - 2.0, center_y), gap * 1.1, -PI * 0.6, PI * 0.45, 20, badge_col, 2.8)
		draw_circle(Vector2(cx + 12.0, f_y - gap * 0.42), 2.6, badge_col)
		draw_circle(Vector2(cx + 12.0, f_y + gap * 0.42), 2.6, badge_col)


# ==============================================================================
# 2. VOCAL PITCH BAR (Singing ONLY — displays note name + solfege clearly!)
# ==============================================================================
func _draw_vocal_pitch_bar(font: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#262233"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4E4563"), false, 2.5)

	var metrics := get_layout_metrics()
	var is_narrow: bool = bool(metrics["is_narrow"])
	var top_strip_h: float = float(metrics["top_strip_h"])
	var left_w: float = float(metrics["left_w"])
	var track_x: float = float(metrics["track_x"])
	var track_w: float = float(metrics["track_w"])
	var lvl_col := UITheme.GREEN if level_num == 1 else (UITheme.BLUE if level_num == 2 else (UITheme.ORANGE if level_num == 3 else UITheme.RED))

	var cur_note_str := "--"
	var cur_solf_str := ""
	if not events.is_empty():
		var idx := clampi(active_idx, 0, events.size() - 1)
		var cm := int(events[idx]["midi"])
		cur_note_str = MusicTheory.midi_to_full_name(cm)
		cur_solf_str = MusicTheory.midi_to_solfege(cm)
	var heard_str := str(_live_pitch_info.get("full_name", "--")) if bool(_live_pitch_info.get("detected", false)) else "--"

	var lane := Rect2(track_x, 8.0, track_w, size.y - 16.0)
	if is_narrow:
		# Compact top vocal metadata strip preserving prominent NOTE + Solfege & HEARD readout!
		draw_rect(Rect2(4.0, 4.0, size.x - 8.0, top_strip_h), Color("#342D45"), true)
		draw_rect(Rect2(4.0, 4.0, 5.0, top_strip_h), lvl_col, true)
		if font != null:
			var note_txt := "NOTE: %s (%s)" % [cur_note_str, cur_solf_str]
			draw_string(font, Vector2(14.0, 23.0), note_txt, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.48, 12, Color("#FFE28A"))
			draw_string(font, Vector2(size.x * 0.48, 23.0), "HEARD: %s" % heard_str, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.30, 11, Color("#B9E3C6"))
			draw_string(font, Vector2(size.x - 68.0, 23.0), "%d/%d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_RIGHT, 58.0, 11, Color("#EFE6D5"))
		lane = Rect2(track_x, 4.0 + top_strip_h + 4.0, track_w, maxf(84.0, size.y - top_strip_h - 14.0))
	else:
		# Left Info Strip (Always displays the active singing Note + Solfege!)
		draw_rect(Rect2(6.0, 6.0, left_w - 12.0, size.y - 12.0), Color("#342D45"), true)
		draw_rect(Rect2(6.0, 6.0, 6.0, size.y - 12.0), lvl_col, true)

		if font != null:
			draw_string(font, Vector2(18.0, 24.0), "LEVEL %d · %s" % [level_num, culture_text], HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, lvl_col.lightened(0.25))
			# Prominent Target Note Card inside the Pitch Bar panel!
			var badge_r := Rect2(16.0, 34.0, left_w - 28.0, 44.0)
			draw_rect(badge_r, Color("#241F32"), true)
			draw_rect(badge_r, UITheme.YELLOW, false, 2.0)
			draw_string(font, Vector2(22.0, 52.0), "NOTE: %s (%s)" % [cur_note_str, cur_solf_str], HORIZONTAL_ALIGNMENT_LEFT, badge_r.size.x - 10.0, 14, Color("#FFE28A"))
			draw_string(font, Vector2(22.0, 70.0), "HEARD: %s" % heard_str, HORIZONTAL_ALIGNMENT_LEFT, badge_r.size.x - 10.0, 12, Color("#B9E3C6"))

			draw_string(font, Vector2(18.0, 102.0), "Hits: %d / %d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, Color("#EFE6D5"))
			if combo >= 2:
				draw_string(font, Vector2(18.0, 122.0), "Combo x%d!" % combo, HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, UITheme.YELLOW)
			else:
				draw_string(font, Vector2(18.0, 122.0), "Wait Mode" if wait_mode else "Band Mode", HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, Color("#B5ACC9"))

	draw_rect(lane, Color("#1D1A28"), true)

	if events.is_empty():
		return

	var visible_beats: float = float(metrics["visible_beats"])
	var px_per_beat: float = float(metrics["px_per_beat"])
	var lead_in_beats: float = float(metrics["lead_in_beats"])
	var hit_x := track_x + px_per_beat * lead_in_beats
	var display_beat := current_beat
	if wait_mode and active_idx < events.size():
		display_beat = float(events[active_idx]["beat"])

	var bpb := maxi(2, beats_per_bar)
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < lane.position.x or bx > lane.end.x:
			continue
		var is_bar := (b % bpb == 0)
		draw_line(Vector2(bx, lane.position.y), Vector2(bx, lane.end.y), Color(1.0, 0.96, 0.88, 0.25 if is_bar else 0.09), 2.0 if is_bar else 1.0)

	var lo_m := 999
	var hi_m := 0
	for ev in events:
		lo_m = mini(lo_m, int(ev["midi"]))
		hi_m = maxi(hi_m, int(ev["midi"]))
	var lo_f := float(lo_m - 2)
	var hi_f := float(hi_m + 2)
	var span := maxf(8.0, hi_f - lo_f)

	var chord_y := lane.position.y + 15.0
	var notes_top := lane.position.y + 22.0
	var notes_h := maxf(54.0, lane.size.y - 28.0)
	var last_chord_drawn := ""
	var last_chord_end_x := -9999.0

	for i in range(events.size()):
		var ev: Dictionary = events[i]
		var eb: float = float(ev["beat"])
		var dur: float = float(ev["dur"])
		var x1 := hit_x + (eb - display_beat) * px_per_beat
		var bw := maxf(28.0 if is_narrow else 34.0, dur * px_per_beat - 5.0)
		var x2 := x1 + bw
		if x2 < lane.position.x or x1 > lane.end.x:
			continue

		var cx1 := maxf(lane.position.x + 2.0, x1)
		var cx2 := minf(lane.end.x - 2.0, x2)
		var cw := cx2 - cx1
		if cw <= 4.0:
			continue

		var ch := str(ev.get("chord", ""))
		if font != null and not ch.is_empty() and ch != last_chord_drawn and x1 >= lane.position.x:
			var ch_w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 11 if is_narrow else 12).x
			if cx1 + 2.0 >= last_chord_end_x + 6.0 and cx1 + 2.0 + ch_w <= lane.end.x - 4.0:
				last_chord_drawn = ch
				last_chord_end_x = cx1 + 2.0 + ch_w
				draw_string(font, Vector2(cx1 + 2.0, chord_y), ch, HORIZONTAL_ALIGNMENT_LEFT, ch_w + 6.0, 11 if is_narrow else 12, Color("#F3D78B"))

		var m: int = int(ev["midi"])
		var norm := clampf((float(m) - lo_f) / span, 0.0, 1.0)
		var block_h := 26.0
		var by := notes_top + (1.0 - norm) * (notes_h - block_h)

		var fill := UITheme.PURPLE if hide_cues else MusicTheory.midi_to_color(m)
		if bool(ev.get("hit", false)):
			fill = UITheme.GREEN
		elif bool(ev.get("missed", false)):
			fill = Color("#575066")

		var br := Rect2(cx1, by, cw, block_h)
		draw_rect(br, fill, true)
		var is_cur := (i == active_idx)
		draw_rect(br, UITheme.YELLOW if is_cur else Color(1, 1, 1, 0.6), false, 3.0 if is_cur else 1.5)

		if font != null and cw >= 26.0:
			var txt := str(ev.get("label", ""))
			draw_string(font, Vector2(br.position.x + 5.0, br.position.y + 18.0), txt, HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0, 13, Color.WHITE)

	# Live Vocal Pitch Dot & Trail right at the playhead!
	if _pitch_trail.size() >= 2:
		var trail_w := minf(120.0, hit_x - lane.position.x - 6.0)
		var dx := trail_w / float(MAX_TRAIL)
		for i in range(1, _pitch_trail.size()):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			if bool(a["detected"]) and bool(b["detected"]):
				var x1 := hit_x - float(_pitch_trail.size() - i) * dx
				var x2 := hit_x - float(_pitch_trail.size() - 1 - i) * dx
				if x1 < lane.position.x:
					continue
				var y1 := notes_top + (1.0 - clampf((float(a["midi"]) - lo_f) / span, 0.0, 1.0)) * notes_h
				var y2 := notes_top + (1.0 - clampf((float(b["midi"]) - lo_f) / span, 0.0, 1.0)) * notes_h
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color("#7CE8FF"), 3.5)

	if bool(_live_pitch_info.get("detected", false)):
		var mf := float(_live_pitch_info.get("midi_float", 60.0))
		var py := notes_top + (1.0 - clampf((mf - lo_f) / span, 0.0, 1.0)) * notes_h
		draw_circle(Vector2(hit_x, py), 8.0, Color("#7CE8FF", 0.35))
		draw_circle(Vector2(hit_x, py), 5.0, Color.WHITE)

	# Glowing Gold Target / Playhead Line
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.35 + hit_flash * 0.45), 6.0 + hit_flash * 6.0)
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), UITheme.YELLOW, 2.8)

	_draw_count_in_overlay(font)


func _draw_count_in_overlay(font: Font) -> void:
	if count_in_num > 0 and font != null:
		var cr := Rect2(size.x * 0.5 - 95.0, size.y * 0.5 - 22.0, 190.0, 44.0)
		draw_rect(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.95), true)
		draw_rect(cr, Color.WHITE, false, 2.5)
		draw_string(font, Vector2(cr.position.x, cr.position.y + 29.0), "GET READY: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, UITheme.TEXT_DARK)
