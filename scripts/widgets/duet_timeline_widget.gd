class_name DuetTimelineWidget
extends Control

# Synchronized 2-Lane Duet Timeline Canvas:
# - Top lane: Player 1 (Kiki Crimson #C84B4B)
# - Bottom lane: Player 2 (Koriko Sky Blue #4E89AE)
# - Smooth playhead scrolling, 4-beat count-in overlay, hit/miss color feedback,
#   and a "HARMONY!" glow when both players hit notes in sync!
# - Respects per-player sight-reading mode (hides note/chord text cues when requested).

var p1_events: Array[Dictionary] = []
var p2_events: Array[Dictionary] = []
var p1_title: String = "P1: Piano (Medium)"
var p2_title: String = "P2: Ukulele (Easy)"
var p1_score_text: String = "0/0"
var p2_score_text: String = "0/0"
var p1_hide_labels: bool = false
var p2_hide_labels: bool = false

var is_free_jam: bool = false
var free_jam_chords: Array = ["C", "G", "Am", "F"]
var beats_per_bar: int = 4
var total_beats: float = 16.0
var current_beat: float = -4.0
var is_running: bool = false
var harmony_flash: float = 0.0
var p1_hit_flash: float = 0.0
var p2_hit_flash: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(360, 122)


func _process(delta: float) -> void:
	var dirty := false
	if harmony_flash > 0.0:
		harmony_flash = maxf(0.0, harmony_flash - delta * 2.2)
		dirty = true
	if p1_hit_flash > 0.0:
		p1_hit_flash = maxf(0.0, p1_hit_flash - delta * 3.0)
		dirty = true
	if p2_hit_flash > 0.0:
		p2_hit_flash = maxf(0.0, p2_hit_flash - delta * 3.0)
		dirty = true
	if dirty or is_running:
		queue_redraw()


func trigger_hit(player_num: int, both_in_sync: bool = false) -> void:
	if player_num == 1:
		p1_hit_flash = 1.0
	else:
		p2_hit_flash = 1.0
	if both_in_sync:
		harmony_flash = 1.0
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var r := Rect2(Vector2.ZERO, size)

	# Warm twilight storybook stage backdrop
	draw_rect(r, Color("#2A2433"), true)
	draw_rect(r, Color("#4D435C"), false, 2.5)

	var left_info_w := 178.0
	var track_x := left_info_w
	var track_w := maxf(160.0, size.x - track_x - 12.0)
	var mid_y := size.y * 0.5

	# Two player lane backgrounds
	var lane1_rect := Rect2(track_x, 8.0, track_w, mid_y - 12.0)
	var lane2_rect := Rect2(track_x, mid_y + 4.0, track_w, mid_y - 12.0)
	draw_rect(lane1_rect, Color("#3A2A35"), true)
	draw_rect(lane2_rect, Color("#253445"), true)

	# Left info header strip for P1 & P2
	draw_rect(Rect2(6.0, 8.0, left_info_w - 12.0, mid_y - 12.0), Color("#462D36"), true)
	draw_rect(Rect2(6.0, 8.0, 5.0, mid_y - 12.0), UITheme.RED, true)
	draw_rect(Rect2(6.0, mid_y + 4.0, left_info_w - 12.0, mid_y - 12.0), Color("#253B4F"), true)
	draw_rect(Rect2(6.0, mid_y + 4.0, 5.0, mid_y - 12.0), UITheme.BLUE, true)

	if font != null:
		draw_string(font, Vector2(16.0, 26.0), p1_title, HORIZONTAL_ALIGNMENT_LEFT, left_info_w - 24.0, 13, Color("#FFEAE8"))
		draw_string(font, Vector2(16.0, 44.0), "Hits: %s%s" % [p1_score_text, " [STAFF]" if p1_hide_labels else ""], HORIZONTAL_ALIGNMENT_LEFT, left_info_w - 24.0, 11, Color("#F2B8B5"))
		draw_string(font, Vector2(16.0, mid_y + 22.0), p2_title, HORIZONTAL_ALIGNMENT_LEFT, left_info_w - 24.0, 13, Color("#E4F2FC"))
		draw_string(font, Vector2(16.0, mid_y + 40.0), "Hits: %s%s" % [p2_score_text, " [STAFF]" if p2_hide_labels else ""], HORIZONTAL_ALIGNMENT_LEFT, left_info_w - 24.0, 11, Color("#A7D3F2"))

	# Free Jam Duet visualization
	if is_free_jam:
		_draw_free_jam(lane1_rect, lane2_rect, font)
		return

	# Scrolling beat window: hit-line sits near left of track, showing ~7 upcoming beats
	var visible_beats := 7.0
	var px_per_beat := track_w / visible_beats
	var hit_x := track_x + px_per_beat * 1.15
	var display_beat := current_beat if is_running else 0.0

	# Draw vertical beat & bar grid lines
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0 or float(b) > total_beats:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < track_x or bx > track_x + track_w:
			continue
		var is_bar := (posmod(b, maxi(1, beats_per_bar)) == 0)
		var lcol := Color(1.0, 0.96, 0.88, 0.34) if is_bar else Color(1.0, 0.96, 0.88, 0.12)
		draw_line(Vector2(bx, 8.0), Vector2(bx, size.y - 8.0), lcol, 2.0 if is_bar else 1.0)

	# Draw event blocks for P1 and P2
	_draw_lane_events(p1_events, lane1_rect, hit_x, display_beat, px_per_beat, UITheme.RED, p1_hide_labels, font)
	_draw_lane_events(p2_events, lane2_rect, hit_x, display_beat, px_per_beat, UITheme.BLUE, p2_hide_labels, font)

	# Gold synchronized Playhead / Hit Line
	var glow_w := 6.0 + harmony_flash * 10.0
	draw_line(Vector2(hit_x, 6.0), Vector2(hit_x, size.y - 6.0), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.35 + harmony_flash * 0.4), glow_w)
	draw_line(Vector2(hit_x, 6.0), Vector2(hit_x, size.y - 6.0), UITheme.YELLOW, 3.0)

	# Hit-line target circles per lane
	var c1 := Color("#8EF58B") if p1_hit_flash > 0.05 else UITheme.YELLOW
	var c2 := Color("#8EF58B") if p2_hit_flash > 0.05 else UITheme.YELLOW
	draw_circle(Vector2(hit_x, lane1_rect.position.y + lane1_rect.size.y * 0.5), 7.5 + p1_hit_flash * 5.0, c1)
	draw_circle(Vector2(hit_x, lane2_rect.position.y + lane2_rect.size.y * 0.5), 7.5 + p2_hit_flash * 5.0, c2)

	# Count-in banner or Harmony badge
	if is_running and current_beat < 0.0 and font != null:
		var count_num := maxi(1, int(ceil(-current_beat)))
		var pill_r := Rect2(hit_x + 40.0, mid_y - 24.0, 210.0, 48.0)
		draw_rect(pill_r, Color("#E3A845", 0.94), true)
		draw_rect(pill_r, Color("#FFFDF7"), false, 2.5)
		draw_string(font, Vector2(pill_r.position.x, mid_y + 8.0), "GET READY: %d" % count_num, HORIZONTAL_ALIGNMENT_CENTER, pill_r.size.x, 22, UITheme.TEXT_DARK)
	elif harmony_flash > 0.15 and font != null:
		var h_r := Rect2(size.x - 168.0, mid_y - 18.0, 150.0, 36.0)
		draw_rect(h_r, Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, clampf(harmony_flash, 0.2, 0.95)), true)
		draw_rect(h_r, Color.WHITE, false, 2.0)
		draw_string(font, Vector2(h_r.position.x, mid_y + 6.0), "★ HARMONY! ★", HORIZONTAL_ALIGNMENT_CENTER, h_r.size.x, 15, Color.WHITE)


func _draw_lane_events(
	events: Array[Dictionary],
	lane_rect: Rect2,
	hit_x: float,
	display_beat: float,
	px_per_beat: float,
	base_col: Color,
	hide_labels: bool,
	font: Font
) -> void:
	for ev in events:
		var b: float = float(ev["beat"])
		var dur: float = float(ev["dur"])
		var x1 := hit_x + (b - display_beat) * px_per_beat
		var bw := maxf(34.0, dur * px_per_beat - 6.0)
		var x2 := x1 + bw
		if x2 < lane_rect.position.x or x1 > lane_rect.end.x:
			continue

		var cx1 := maxf(lane_rect.position.x + 2.0, x1)
		var cx2 := minf(lane_rect.end.x - 2.0, x2)
		var cw := cx2 - cx1
		if cw <= 4.0:
			continue

		var fill := base_col
		if bool(ev.get("hit", false)):
			fill = UITheme.GREEN
		elif bool(ev.get("missed", false)):
			fill = Color("#5A5364")

		var br := Rect2(cx1, lane_rect.position.y + 8.0, cw, lane_rect.size.y - 16.0)
		draw_rect(br, fill, true)
		draw_rect(br, Color(1.0, 1.0, 1.0, 0.65), false, 2.0)

		if font != null and cw >= 28.0:
			var txt := "♪" if hide_labels else str(ev.get("label", ""))
			draw_string(font, Vector2(br.position.x + 6.0, br.position.y + br.size.y * 0.5 + 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, cw - 10.0, 15, Color.WHITE)


func _draw_free_jam(lane1_rect: Rect2, lane2_rect: Rect2, font: Font) -> void:
	var n := maxi(1, free_jam_chords.size())
	var active_bar := posmod(int(floor(maxf(0.0, current_beat) / float(maxi(1, beats_per_bar)))), n) if is_running else 0
	var active_beat := posmod(int(floor(maxf(0.0, current_beat))), maxi(1, beats_per_bar)) if is_running else 0

	var cell_w := (lane1_rect.size.x - 16.0) / float(n)
	for i in range(n):
		var cx := lane1_rect.position.x + 8.0 + float(i) * cell_w
		var is_cur := (i == active_bar)
		var c_rect := Rect2(cx + 4.0, lane1_rect.position.y + 8.0, cell_w - 8.0, lane1_rect.size.y - 16.0)
		var col := UITheme.YELLOW if is_cur else Color("#4F4561")
		draw_rect(c_rect, col, true)
		draw_rect(c_rect, Color.WHITE if is_cur else Color("#7A6E8C"), false, 2.0)
		if font != null:
			draw_string(
				font,
				Vector2(c_rect.position.x, c_rect.position.y + c_rect.size.y * 0.5 + 7.0),
				"Chord: %s" % str(free_jam_chords[i]),
				HORIZONTAL_ALIGNMENT_CENTER,
				c_rect.size.x,
				17,
				UITheme.TEXT_DARK if is_cur else Color("#EEE7F7")
			)

	# Bottom lane: Live Beat Pulse Dots
	var b_count := maxi(1, beats_per_bar)
	var b_spacing := lane2_rect.size.x / float(b_count + 1)
	for bi in range(b_count):
		var bx := lane2_rect.position.x + b_spacing * float(bi + 1)
		var by := lane2_rect.position.y + lane2_rect.size.y * 0.5
		var lit := is_running and (bi == active_beat)
		draw_circle(Vector2(bx, by), 18.0 if lit else 13.0, UITheme.GREEN if (lit and bi == 0) else (UITheme.BLUE if lit else Color("#3E5066")))
		draw_arc(Vector2(bx, by), 18.0 if lit else 13.0, 0.0, TAU, 24, Color.WHITE, 2.0)
		if font != null:
			draw_string(font, Vector2(bx - 5.0, by + 6.0), str(bi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
