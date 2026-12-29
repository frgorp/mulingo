class_name PopBandStageWidget
extends Control

# Warm Studio Ghibli Storybook Pop Lead Sheet & Groove Coach!
# Matches the Global Songbook parchment sheet-music aesthetic:
#  - Top row: Real 4-bar Pop Lead Sheet on ivory parchment with vertical measure barlines,
#    section badge (VERSE / PRE-CHORUS / CHORUS), bold chord symbols + Nashville numerals,
#    and clean rhythmic slash notation (/ / / /) inside each bar!
#  - Bottom row: Clean warm 8-slot eighth-note groove strip (1 & 2 & 3 & 4 &) showing
#    terracotta ↓ / sky-blue ↑ strum arrows (Guitar/Ukulele), LH Bass / RH Chord beats (Piano),
#    or melodic pulse beats (Strings/Winds/Voice), synchronized to the live backing band!

var bars: Array[Dictionary] = []
var active_bar_idx: int = 0
var active_slot_idx: int = -1 # 0..7 eighth-note slot inside current bar
var groove_id: String = "island_strum"
var instrument_id: String = MusicTheory.INSTRUMENT_PIANO
var hide_cues: bool = false
var is_running: bool = false
var count_in_num: int = 0 # > 0 during 4-beat count-in
var hit_flash: float = 0.0
var groove_hits: int = 0
var groove_total: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(360, 162)


func _process(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 3.5)
		queue_redraw()


func trigger_hit_flash() -> void:
	hit_flash = 1.0
	queue_redraw()


func _draw_rounded_box(rect: Rect2, fill: Color, border: Color, radius: float = 10.0, border_w: float = 1.8) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(int(round(border_w)))
	sb.set_corner_radius_all(int(round(radius)))
	draw_style_box(sb, rect)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color("#2E3545")

	# Warm parchment lead-sheet canvas (matches SongPlayAlongWidget!)
	_draw_rounded_box(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), UITheme.BORDER_SOFT, 14.0, 2.0)

	if bars.is_empty():
		return

	var page_start := int(floor(float(active_bar_idx) / 4.0)) * 4
	var cur_bar: Dictionary = bars[clampi(active_bar_idx, 0, bars.size() - 1)]
	var sec_name: String = str(cur_bar.get("section_name", "VERSE")).to_upper()

	var pad_x := 12.0
	var top_y := 10.0
	var top_h := 76.0

	# Left Section Storybook Ribbon (VERSE / PRE-CHORUS / CHORUS + Bar Count)
	var sec_w := 130.0
	var sec_col := UITheme.RED if sec_name == "CHORUS" else (UITheme.ORANGE if sec_name == "PRE-CHORUS" else UITheme.BLUE)
	var sec_rect := Rect2(pad_x, top_y, sec_w, top_h)
	_draw_rounded_box(sec_rect, Color("#F4ECDC"), UITheme.BORDER_SOFT, 10.0, 1.5)
	draw_rect(Rect2(pad_x + 2.0, top_y + 8.0, 5.0, top_h - 16.0), sec_col, true)
	if font != null:
		draw_string(font, Vector2(pad_x + 14.0, top_y + 28.0), sec_name, HORIZONTAL_ALIGNMENT_LEFT, sec_w - 18.0, 14, sec_col.darkened(0.1))
		draw_string(font, Vector2(pad_x + 14.0, top_y + 47.0), "Bar %d of %d" % [active_bar_idx + 1, bars.size()], HORIZONTAL_ALIGNMENT_LEFT, sec_w - 18.0, 12, UITheme.TEXT_DARK)
		draw_string(font, Vector2(pad_x + 14.0, top_y + 64.0), "LEAD SHEET", HORIZONTAL_ALIGNMENT_LEFT, sec_w - 18.0, 10, UITheme.TEXT_MUTED)

	# 4-Bar Pop Lead Sheet Measure Grid (with authentic barlines & rhythmic slash notation!)
	var strip_x := pad_x + sec_w + 10.0
	var strip_w := maxf(180.0, size.x - strip_x - pad_x)
	var bar_w := strip_w / 4.0

	# Outer staff frame around the 4 measures
	var sheet_rect := Rect2(strip_x, top_y, strip_w, top_h)
	_draw_rounded_box(sheet_rect, Color("#FFFBF2"), Color("#D7CBB5"), 10.0, 1.5)

	# Subtle single-line rhythmic lead-sheet staff running across all 4 bars
	var slash_y := top_y + top_h - 19.0
	draw_line(Vector2(strip_x + 10.0, slash_y), Vector2(strip_x + strip_w - 10.0, slash_y), Color(ink.r, ink.g, ink.b, 0.25), 1.5)

	for i in range(4):
		var b_idx := page_start + i
		var bx := strip_x + float(i) * bar_w
		var br := Rect2(bx + 3.0, top_y + 3.0, bar_w - 6.0, top_h - 6.0)

		# Vertical measure barlines between bars
		if i > 0:
			draw_line(Vector2(bx, top_y + 10.0), Vector2(bx, top_y + top_h - 10.0), Color(ink.r, ink.g, ink.b, 0.48), 1.8)

		if b_idx >= bars.size():
			continue

		var b: Dictionary = bars[b_idx]
		var is_cur := (b_idx == active_bar_idx)
		var is_done := bool(b.get("hit", false))

		# Highlight active bar in warm honey-cream (or soft meadow green on hit!)
		if is_cur:
			var cur_fill := Color("#E5F5E4") if hit_flash > 0.08 else Color("#FFF3D4")
			var cur_border := UITheme.GREEN if hit_flash > 0.08 else UITheme.ORANGE
			_draw_rounded_box(br, cur_fill, cur_border, 8.0, 2.5)
		elif is_done:
			_draw_rounded_box(br, Color("#EFF8EE"), Color("#B9DCBA"), 8.0, 1.2)

		if font != null:
			var chord_txt := str(b.get("roman", "I")) if hide_cues else str(b.get("chord", "C"))
			var roman_txt := "Read Staff" if hide_cues else str(b.get("roman", "I"))

			# Big bold chord symbol + clean Nashville numeral pill on top half of measure
			draw_string(font, Vector2(bx + 12.0, top_y + 34.0), chord_txt, HORIZONTAL_ALIGNMENT_LEFT, bar_w - 58.0, 22, UITheme.RED_SHADOW if is_cur else ink)
			# Subtle Nashville Roman numeral tag on top-right of the measure
			var tag_r := Rect2(bx + bar_w - 50.0, top_y + 12.0, 40.0, 22.0)
			_draw_rounded_box(tag_r, Color("#EFE6D5") if not is_cur else Color("#F7DFAC"), Color("#D6C8AF"), 6.0, 1.0)
			draw_string(font, Vector2(tag_r.position.x, tag_r.position.y + 15.0), roman_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x, 12, UITheme.TEXT_DARK)

		# Draw 4 clean diagonal rhythmic slashes ( /  /  /  / ) on the lead-sheet beat line!
		var slash_pad := 22.0
		var slash_span := maxf(40.0, bar_w - slash_pad * 2.0)
		for beat_i in range(4):
			var sx := bx + slash_pad + (float(beat_i) + 0.5) * (slash_span / 4.0)
			var is_active_beat := is_cur and is_running and (active_slot_idx / 2 == beat_i)
			var scol := UITheme.GREEN if is_active_beat else (UITheme.ORANGE_SHADOW if is_cur else Color(ink.r, ink.g, ink.b, 0.35))
			var sw := 3.2 if is_active_beat else 2.0
			draw_line(Vector2(sx - 4.0, slash_y + 7.0), Vector2(sx + 4.0, slash_y - 7.0), scol, sw)
			if is_active_beat:
				draw_circle(Vector2(sx, slash_y), 11.0, Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.18))

	# --- BOTTOM ROW: WARM STORYBOOK 8-SLOT GROOVE COACH (1 & 2 & 3 & 4 &) ---
	var groove: Dictionary = MusicTheory.POP_GROOVES.get(groove_id, MusicTheory.POP_GROOVES["island_strum"])
	var use_piano_labels := (instrument_id == MusicTheory.INSTRUMENT_PIANO)
	var is_melodic_inst := instrument_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]
	var slots: Array = groove["piano_slots"] if use_piano_labels else groove["slots"]
	var beat_labels := ["1", "&", "2", "&", "3", "&", "4", "&"]

	var bot_y := top_y + top_h + 10.0
	var bot_h := maxf(54.0, size.y - bot_y - 10.0)

	# Left Groove Summary Card
	var glbl_rect := Rect2(pad_x, bot_y, sec_w, bot_h)
	_draw_rounded_box(glbl_rect, Color("#F4ECDC"), UITheme.BORDER_SOFT, 10.0, 1.5)
	if font != null:
		var gtitle := "PIANO GROOVE" if use_piano_labels else ("BAND PULSE" if is_melodic_inst else "STRUM PATTERN")
		draw_string(font, Vector2(pad_x + 6.0, bot_y + 22.0), gtitle, HORIZONTAL_ALIGNMENT_CENTER, sec_w - 12.0, 11, UITheme.ORANGE_SHADOW)
		draw_string(font, Vector2(pad_x + 6.0, bot_y + 42.0), "Hits: %d" % groove_hits, HORIZONTAL_ALIGNMENT_CENTER, sec_w - 12.0, 13, UITheme.GREEN_SHADOW)

	# 8 Clean Warm Rhythm Pills
	var slot_gap := 6.0
	var slot_w := (strip_w - slot_gap * 7.0) / 8.0
	for s in range(8):
		var sx := strip_x + float(s) * (slot_w + slot_gap)
		var sr := Rect2(sx, bot_y, slot_w, bot_h)
		var sym := str(slots[s])
		var is_hit_slot := not sym.is_empty()
		var is_now := is_running and (s == active_slot_idx)

		var s_bg := Color("#F7F2E8")
		var s_border := Color("#DFD5C3")
		var text_col := UITheme.TEXT_MUTED

		if is_now and is_hit_slot:
			s_bg = UITheme.GREEN
			s_border = UITheme.GREEN_SHADOW
			text_col = Color.WHITE
		elif is_now:
			s_bg = Color("#FCE8B8")
			s_border = UITheme.ORANGE
			text_col = UITheme.TEXT_DARK
		elif is_hit_slot:
			if sym == "U":
				s_bg = Color("#E8F2F7")
				s_border = Color("#8EB7CE")
				text_col = UITheme.BLUE_SHADOW
			elif sym == "B":
				s_bg = Color("#F5EAE8")
				s_border = Color("#CFA09B")
				text_col = UITheme.RED_SHADOW
			elif sym == "C":
				s_bg = Color("#E8F4F2")
				s_border = Color("#8BC0B9")
				text_col = UITheme.TEAL_SHADOW
			else:
				s_bg = Color("#FBF0E4")
				s_border = Color("#DFB089")
				text_col = UITheme.ORANGE_SHADOW

		_draw_rounded_box(sr, s_bg, s_border, 10.0, 2.2 if is_now else 1.4)

		if font != null:
			var beat_col := Color("#EBFCE8") if (is_now and is_hit_slot) else UITheme.TEXT_MUTED
			draw_string(font, Vector2(sx, bot_y + 18.0), beat_labels[s], HORIZONTAL_ALIGNMENT_CENTER, slot_w, 12, beat_col)
			var disp := "·"
			if is_melodic_inst:
				disp = "♩" if (s % 2 == 0) else "·"
			elif sym == "D":
				disp = "↓ DOWN"
			elif sym == "U":
				disp = "↑ UP"
			elif sym == "B":
				disp = "LH BASS"
			elif sym == "C":
				disp = "RH CHORD"
			draw_string(font, Vector2(sx, bot_y + 40.0), disp, HORIZONTAL_ALIGNMENT_CENTER, slot_w, 12, text_col)

	# 4-beat Count-In Overlay
	if count_in_num > 0 and font != null:
		var cr := Rect2(size.x * 0.5 - 120.0, size.y * 0.5 - 24.0, 240.0, 48.0)
		_draw_rounded_box(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.96), Color.WHITE, 12.0, 2.5)
		draw_string(font, Vector2(cr.position.x, cr.position.y + 32.0), "BAND COUNT-IN: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 18, UITheme.TEXT_DARK)
