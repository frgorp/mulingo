class_name PopBandStageWidget
extends Control

# Visual Pop Song Chord Chart + Live 8-Slot Strumming / Piano Comping Groove Strip.
# Displays:
#  - Top row: Current Section ("VERSE" / "PRE-CHORUS" / "CHORUS") + 4-bar chord blocks
#    with live transposed chord names AND Nashville Roman Numerals (I, V, vi, IV).
#  - Bottom row: 8-slot eighth-note groove guide (1 & 2 & 3 & 4 &) showing ↓/↑ strumming
#    arrows for Guitar/Ukulele or BASS/CHORD blocks for Piano, synced to the backing band!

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
	custom_minimum_size = Vector2(360, 146)


func _process(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 3.5)
		queue_redraw()


func trigger_hit_flash() -> void:
	hit_flash = 1.0
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("#262232"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4E4563"), false, 2.5)

	if bars.is_empty():
		return

	# Show the 4-bar window containing active_bar_idx
	var page_start := int(floor(float(active_bar_idx) / 4.0)) * 4
	var cur_bar: Dictionary = bars[clampi(active_bar_idx, 0, bars.size() - 1)]
	var sec_name: String = str(cur_bar.get("section_name", "VERSE")).to_upper()

	var pad_x := 14.0
	var top_y := 8.0
	var top_h := 66.0

	# Section badge on left
	var sec_w := 124.0
	var sec_col := UITheme.RED if sec_name == "CHORUS" else (UITheme.ORANGE if sec_name == "PRE-CHORUS" else UITheme.BLUE)
	var sec_rect := Rect2(pad_x, top_y, sec_w, top_h)
	draw_rect(sec_rect, sec_col, true)
	draw_rect(sec_rect, Color.WHITE, false, 2.0)
	if font != null:
		draw_string(font, Vector2(sec_rect.position.x, top_y + 28.0), sec_name, HORIZONTAL_ALIGNMENT_CENTER, sec_w, 15, Color.WHITE)
		draw_string(font, Vector2(sec_rect.position.x, top_y + 49.0), "Bar %d / %d" % [active_bar_idx + 1, bars.size()], HORIZONTAL_ALIGNMENT_CENTER, sec_w, 12, Color("#FFF3DC"))

	# 4-bar chord strip to the right of the section badge
	var strip_x := pad_x + sec_w + 10.0
	var strip_w := maxf(160.0, size.x - strip_x - pad_x)
	var bar_w := (strip_w - 18.0) / 4.0

	for i in range(4):
		var b_idx := page_start + i
		var bx := strip_x + float(i) * (bar_w + 6.0)
		var br := Rect2(bx, top_y, bar_w, top_h)
		if b_idx >= bars.size():
			draw_rect(br, Color("#332E42"), true)
			continue
		var b: Dictionary = bars[b_idx]
		var is_cur := (b_idx == active_bar_idx)
		var is_done := bool(b.get("hit", false))

		var bg := Color("#39334B")
		if is_cur:
			bg = UITheme.GREEN.lerp(UITheme.YELLOW, 0.35 + hit_flash * 0.4) if hit_flash > 0.05 else Color("#524570")
		elif is_done:
			bg = Color("#2F4E3B")

		draw_rect(br, bg, true)
		var border := UITheme.YELLOW if is_cur else (UITheme.GREEN if is_done else Color("#5E5578"))
		draw_rect(br, border, false, 3.0 if is_cur else 1.5)

		if font != null:
			var chord_txt := str(b.get("roman", "I")) if hide_cues else str(b.get("chord", "C"))
			var sub_txt := "Read Staff" if hide_cues else ("Nashville: " + str(b.get("roman", "I")))
			draw_string(font, Vector2(bx, top_y + 32.0), chord_txt, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 22, Color.WHITE)
			draw_string(font, Vector2(bx, top_y + 53.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 12, Color("#E7DEC8") if is_cur else Color("#B5ACC9"))

	# Bottom Row: 8-Slot Strumming / Comping Groove Strip (1 & 2 & 3 & 4 &)
	var groove: Dictionary = MusicTheory.POP_GROOVES.get(groove_id, MusicTheory.POP_GROOVES["island_strum"])
	var use_piano_labels := (instrument_id == MusicTheory.INSTRUMENT_PIANO)
	var slots: Array = groove["piano_slots"] if use_piano_labels else groove["slots"]
	var beat_labels := ["1", "&", "2", "&", "3", "&", "4", "&"]

	var bot_y := top_y + top_h + 10.0
	var bot_h := maxf(44.0, size.y - bot_y - 10.0)

	# Groove label on left
	var glbl_rect := Rect2(pad_x, bot_y, sec_w, bot_h)
	draw_rect(glbl_rect, Color("#332D44"), true)
	draw_rect(glbl_rect, Color("#564D6E"), false, 1.5)
	if font != null:
		var gtitle := "COMPING" if use_piano_labels else ("MELODY" if instrument_id in [MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO, MusicTheory.INSTRUMENT_VOICE] else "STRUM")
		draw_string(font, Vector2(pad_x, bot_y + 20.0), gtitle, HORIZONTAL_ALIGNMENT_CENTER, sec_w, 12, UITheme.YELLOW)
		draw_string(font, Vector2(pad_x, bot_y + 38.0), "Hits: %d" % groove_hits, HORIZONTAL_ALIGNMENT_CENTER, sec_w, 12, Color("#D7CEE6"))

	var slot_w := (strip_w - 28.0) / 8.0
	for s in range(8):
		var sx := strip_x + float(s) * (slot_w + 4.0)
		var sr := Rect2(sx, bot_y, slot_w, bot_h)
		var sym := str(slots[s])
		var is_hit_slot := not sym.is_empty()
		var is_now := is_running and (s == active_slot_idx)

		var s_bg := Color("#2D283B")
		if is_now and is_hit_slot:
			s_bg = UITheme.GREEN
		elif is_now:
			s_bg = Color("#4F4766")
		elif is_hit_slot:
			s_bg = Color("#4A5D7A") if sym == "U" else Color("#5C486B")

		draw_rect(sr, s_bg, true)
		draw_rect(sr, UITheme.YELLOW if is_now else Color("#5A5173"), false, 2.5 if is_now else 1.0)

		if font != null:
			draw_string(font, Vector2(sx, bot_y + 16.0), beat_labels[s], HORIZONTAL_ALIGNMENT_CENTER, slot_w, 11, Color("#C6BDDA"))
			var disp := "·"
			if sym == "D":
				disp = "↓ DOWN"
			elif sym == "U":
				disp = "↑ UP"
			elif sym == "B":
				disp = "BASS"
			elif sym == "C":
				disp = "CHORD"
			draw_string(font, Vector2(sx, bot_y + 36.0), disp, HORIZONTAL_ALIGNMENT_CENTER, slot_w, 12, Color.WHITE if is_hit_slot else Color("#7A7191"))

	# 4-beat Count-In Overlay
	if count_in_num > 0 and font != null:
		var cr := Rect2(size.x * 0.5 - 115.0, size.y * 0.5 - 24.0, 230.0, 48.0)
		draw_rect(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.95), true)
		draw_rect(cr, Color.WHITE, false, 2.5)
		draw_string(font, Vector2(cr.position.x, cr.position.y + 32.0), "BAND COUNT-IN: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 18, UITheme.TEXT_DARK)
