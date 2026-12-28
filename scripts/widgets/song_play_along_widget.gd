class_name SongPlayAlongWidget
extends Control

# Scrolling Play-Along Note & Chord Ribbon for the Global Songbook!
# Works in both:
#  - "wait" mode (Wait For Me — parks the active note on the glowing gold target line)
#  - "band" mode (Play Along in Time — scrolls smoothly with count-in & backing band)
# Respects Sight-Reading mode (hides note names & rainbow cues when hide_cues is true).

var events: Array[Dictionary] = []
var active_idx: int = 0
var current_beat: float = 0.0
var is_running: bool = false
var wait_mode: bool = true
var hide_cues: bool = false
var level_num: int = 1
var culture_text: String = "Japan"
var hits: int = 0
var combo: int = 0
var count_in_num: int = 0
var hit_flash: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(360, 120)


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


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("#262233"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4E4563"), false, 2.5)

	var left_w := 162.0
	var track_x := left_w
	var track_w := maxf(160.0, size.x - track_x - 12.0)

	# Left Info Strip (Level, Culture, Score & Combo)
	var lvl_col := UITheme.GREEN if level_num == 1 else (UITheme.BLUE if level_num == 2 else (UITheme.ORANGE if level_num == 3 else UITheme.RED))
	draw_rect(Rect2(6.0, 6.0, left_w - 12.0, size.y - 12.0), Color("#342D45"), true)
	draw_rect(Rect2(6.0, 6.0, 6.0, size.y - 12.0), lvl_col, true)
	if font != null:
		draw_string(font, Vector2(18.0, 26.0), "LEVEL %d" % level_num, HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, lvl_col.lightened(0.25))
		draw_string(font, Vector2(18.0, 46.0), culture_text, HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, Color("#EFE6D5"))
		draw_string(font, Vector2(18.0, 74.0), "Hits: %d / %d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, Color("#B9E3C6"))
		if combo >= 2:
			draw_string(font, Vector2(18.0, 96.0), "Combo x%d!" % combo, HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, UITheme.YELLOW)
		else:
			draw_string(font, Vector2(18.0, 96.0), "Wait Mode" if wait_mode else "Band Mode", HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, Color("#B5ACC9"))

	# Track lane backdrop
	var lane := Rect2(track_x, 8.0, track_w, size.y - 16.0)
	draw_rect(lane, Color("#1D1A28"), true)

	if events.is_empty():
		return

	var visible_beats := 7.5
	var px_per_beat := track_w / visible_beats
	var hit_x := track_x + px_per_beat * 1.15
	var display_beat := current_beat
	if wait_mode and active_idx < events.size():
		display_beat = float(events[active_idx]["beat"])

	# Vertical beat lines
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < lane.position.x or bx > lane.end.x:
			continue
		var is_bar := (b % 4 == 0)
		draw_line(Vector2(bx, lane.position.y), Vector2(bx, lane.end.y), Color(1.0, 0.96, 0.88, 0.25 if is_bar else 0.09), 2.0 if is_bar else 1.0)

	# Compute pitch vertical range inside lane for gentle melodic contour!
	var lo_m := 999
	var hi_m := 0
	for ev in events:
		lo_m = mini(lo_m, int(ev["midi"]))
		hi_m = maxi(hi_m, int(ev["midi"]))
	var span := maxf(8.0, float(hi_m - lo_m))

	var chord_y := lane.position.y + 16.0
	var notes_top := lane.position.y + 24.0
	var notes_h := maxf(46.0, lane.size.y - 30.0)
	var last_chord_drawn := ""

	for i in range(events.size()):
		var ev: Dictionary = events[i]
		var eb: float = float(ev["beat"])
		var dur: float = float(ev["dur"])
		var x1 := hit_x + (eb - display_beat) * px_per_beat
		var bw := maxf(34.0, dur * px_per_beat - 5.0)
		var x2 := x1 + bw
		if x2 < lane.position.x or x1 > lane.end.x:
			continue

		var cx1 := maxf(lane.position.x + 2.0, x1)
		var cx2 := minf(lane.end.x - 2.0, x2)
		var cw := cx2 - cx1
		if cw <= 4.0:
			continue

		# Chord badge above bar transitions
		var ch := str(ev.get("chord", ""))
		if font != null and not ch.is_empty() and ch != last_chord_drawn and x1 >= lane.position.x:
			last_chord_drawn = ch
			draw_string(font, Vector2(cx1 + 2.0, chord_y), ch, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 12, Color("#F3D78B"))

		var m: int = int(ev["midi"])
		var norm := clampf(float(m - lo_m) / span, 0.0, 1.0)
		var block_h := 28.0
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
			var txt := "♪" if hide_cues else str(ev.get("label", ""))
			draw_string(font, Vector2(br.position.x + 5.0, br.position.y + 19.0), txt, HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0, 13, Color.WHITE)

	# Glowing Gold Target / Playhead Line
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.35 + hit_flash * 0.45), 6.0 + hit_flash * 6.0)
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), UITheme.YELLOW, 2.8)

	if count_in_num > 0 and font != null:
		var cr := Rect2(size.x * 0.5 - 95.0, size.y * 0.5 - 22.0, 190.0, 44.0)
		draw_rect(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.95), true)
		draw_rect(cr, Color.WHITE, false, 2.5)
		draw_string(font, Vector2(cr.position.x, cr.position.y + 29.0), "GET READY: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, UITheme.TEXT_DARK)
