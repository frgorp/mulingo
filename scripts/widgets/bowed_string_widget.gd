class_name BowedStringWidget
extends Control

# Custom-drawn Violin / Cello Fingerboard with Suzuki-style 1st-position finger tapes,
# target finger placement dot, live intonation feedback dot (shows sharp/flat finger error!),
# and interactive tap-to-hear bowed string notes.

signal note_tapped(midi: int)

var max_semitones: int = 7 # Automatically expands up to 12 for 3rd/4th position!

@export var instrument_id: String = MusicTheory.INSTRUMENT_VIOLIN

var target_midi: int = 62 # D4 default
var live_midi_float: float = -1.0
var live_detected: bool = false
var show_finger_tapes: bool = true
var sight_read_mode: bool = false # Hides target dot & note-name spoiler for sight-reading drills!

var _string_vib: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _last_tap_string: int = -1
var _last_tap_semi: int = -1
var _last_tap_flash: float = 0.0
var _pulse := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(220, 256)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_instrument(inst_id: String) -> void:
	if inst_id == MusicTheory.INSTRUMENT_CELLO:
		instrument_id = MusicTheory.INSTRUMENT_CELLO
	else:
		instrument_id = MusicTheory.INSTRUMENT_VIOLIN
	queue_redraw()


func set_target_note(midi: int) -> void:
	target_midi = midi
	var fpos := MusicTheory.bowed_finger_position(instrument_id, target_midi)
	var off: int = int(fpos["semitone_offset"])
	max_semitones = 12 if off > 7 else 7
	queue_redraw()


func feed_live_pitch(info: Dictionary) -> void:
	live_detected = bool(info.get("detected", false))
	live_midi_float = float(info.get("midi_float", -1.0))
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var changed := false
	for i in range(4):
		if _string_vib[i] > 0.0:
			_string_vib[i] = maxf(0.0, _string_vib[i] - delta)
			changed = true
	if _last_tap_flash > 0.0:
		_last_tap_flash = maxf(0.0, _last_tap_flash - delta * 2.2)
		changed = true
	if live_detected or target_midi >= 0:
		var prev_step := int(floor(_pulse * 12.0))
		_pulse += delta
		if live_detected or int(floor(_pulse * 12.0)) != prev_step:
			changed = true
	if changed:
		queue_redraw()


func _get_board_rect() -> Rect2:
	# Generous top header padding so the title line and open-string "O" marker
	# above the nut always have clean visual separation at every viewport size.
	var top_m := 66.0
	var bot_m := 30.0
	var w := clampf(size.x * 0.48, 120.0, 204.0)
	var x := (size.x - w) * 0.5
	var h := maxf(120.0, size.y - top_m - bot_m)
	return Rect2(x, top_m, w, h)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	# Ignore taps on the top title header band
	if event.position.y < 30.0:
		return
	var board := _get_board_rect()
	var tuning: Dictionary = MusicTheory.BOWED_TUNINGS.get(instrument_id, MusicTheory.BOWED_TUNINGS[MusicTheory.INSTRUMENT_VIOLIN])
	var opens: Array = tuning["open_midis"]
	var spacing := board.size.x / 3.0

	var best_s := -1
	var best_d := 9999.0
	for s in range(4):
		var sx := board.position.x + float(s) * spacing
		var d := absf(event.position.x - sx)
		if d < best_d and d <= spacing * 0.55:
			best_d = d
			best_s = s
	if best_s == -1:
		return

	var semi := 0
	if event.position.y >= board.position.y:
		var frac := clampf((event.position.y - board.position.y) / board.size.y, 0.0, 1.0)
		semi = clampi(int(round(frac * float(max_semitones))), 0, max_semitones)

	var midi := int(opens[best_s]) + semi
	_string_vib[best_s] = 0.55
	_last_tap_string = best_s
	_last_tap_semi = semi
	_last_tap_flash = 1.0
	AudioEngine.play_note(midi, 1.15, instrument_id, 0.85)
	note_tapped.emit(midi)
	queue_redraw()


func _draw() -> void:
	var title_font := UITheme.get_display_font()
	var label_font := UITheme.get_body_bold_font()
	if title_font == null:
		title_font = ThemeDB.fallback_font
	if label_font == null:
		label_font = ThemeDB.fallback_font

	var board := _get_board_rect()
	var tuning: Dictionary = MusicTheory.BOWED_TUNINGS.get(instrument_id, MusicTheory.BOWED_TUNINGS[MusicTheory.INSTRUMENT_VIOLIN])
	var names: Array = tuning["string_names"]
	var tapes: Array = tuning["tapes"]
	var opens: Array = tuning["open_midis"]

	# Warm ivory card backdrop with hairline sandstone border
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BG_SURFACE, true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 1.5)

	# Subtle top header tint band + hairline divider for crisp title/marker separation
	draw_rect(Rect2(1.5, 1.5, maxf(0.0, size.x - 3.0), 30.0), UITheme.BG_SUBTLE, true)
	draw_line(Vector2(1.5, 31.5), Vector2(maxf(1.5, size.x - 1.5), 31.5), UITheme.BORDER_HAIRLINE, 1.0)

	# Target instruction header (sits cleanly inside top 31px band)
	var fpos := MusicTheory.bowed_finger_position(instrument_id, target_midi)
	if title_font != null:
		var inst_lbl := "Violin" if instrument_id == MusicTheory.INSTRUMENT_VIOLIN else "Cello"
		var title_txt := "%s Fingerboard  |  Tap string & finger position!" % inst_lbl if sight_read_mode else "%s  |  %s (%s)" % [
			inst_lbl,
			MusicTheory.midi_to_full_name(target_midi),
			str(fpos["label"]),
		]
		draw_string(title_font, Vector2(10.0, 22.0), title_txt, HORIZONTAL_ALIGNMENT_CENTER, maxf(20.0, size.x - 20.0), 14, UITheme.TEXT_DARK)

	# Ebony tapered fingerboard polygon
	var top_extra := 12.0
	var bot_extra := 22.0
	var fb_pts := PackedVector2Array([
		Vector2(board.position.x - top_extra, board.position.y),
		Vector2(board.end.x + top_extra, board.position.y),
		Vector2(board.end.x + bot_extra, board.end.y),
		Vector2(board.position.x - bot_extra, board.end.y),
	])
	draw_colored_polygon(fb_pts, Color("#242228"))

	# Nut bar at top
	draw_rect(Rect2(board.position.x - top_extra, board.position.y - 5.0, board.size.x + top_extra * 2.0, 7.0), Color("#E8DCC8"), true)

	# Suzuki colored finger tapes across ebony fingerboard
	if show_finger_tapes:
		var tape_colors := [Color("#FF4B4B"), Color("#FFC800"), Color("#58CC02"), Color("#1CB0F6")]
		for i in range(tapes.size()):
			var semi := int(tapes[i])
			var ty := board.position.y + (float(semi) / float(max_semitones)) * board.size.y
			var extra := lerpf(top_extra, bot_extra, float(semi) / float(max_semitones))
			draw_line(
				Vector2(board.position.x - extra + 2.0, ty),
				Vector2(board.end.x + extra - 2.0, ty),
				Color(tape_colors[i].r, tape_colors[i].g, tape_colors[i].b, 0.55),
				3.0
			)
			if label_font != null:
				draw_string(label_font, Vector2(maxf(4.0, board.position.x - extra - 24.0), ty + 4.0), "F%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT_MUTED)

	# 4 Strings
	var spacing := board.size.x / 3.0
	for s in range(4):
		var sx := board.position.x + float(s) * spacing
		var thick := lerpf(4.0, 1.8, float(s) / 3.0)
		var vib := _string_vib[s]
		var wobble := sin(_pulse * 60.0) * vib * 3.5
		var scol := Color("#D8DFEA")
		if not sight_read_mode and int(fpos["string_idx"]) == s:
			scol = Color("#FFE37A")
		draw_line(Vector2(sx + wobble, board.position.y), Vector2(sx - wobble * 0.5, board.end.y), scol, thick)

		if label_font != null:
			var sname := str(names[s])
			var sw := label_font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(label_font, Vector2(sx - sw * 0.5, board.end.y + 20.0), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_DARK)

	# Target finger placement marker (hidden in sight_read_mode so learners read from the staff!)
	var ts := int(fpos["string_idx"])
	var toff := int(fpos["semitone_offset"])
	var tx := board.position.x + float(ts) * spacing
	if not sight_read_mode:
		var ty_target := board.position.y - 16.0 if toff == 0 else board.position.y + (float(toff) / float(max_semitones)) * board.size.y
		var pulse := 0.5 + 0.5 * sin(_pulse * 5.0)
		var accent := UITheme.RED if instrument_id == MusicTheory.INSTRUMENT_VIOLIN else UITheme.PURPLE

		draw_circle(Vector2(tx, ty_target), 13.5 + pulse * 2.5, Color(accent.r, accent.g, accent.b, 0.28))
		draw_circle(Vector2(tx, ty_target), 11.0, accent)
		draw_arc(Vector2(tx, ty_target), 11.0, 0.0, TAU, 24, Color.WHITE, 2.0, true)
		if title_font != null:
			var flbl := "O" if toff == 0 else str(int(fpos["finger"]))
			var fw := title_font.get_string_size(flbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(title_font, Vector2(tx - fw * 0.5, ty_target + 4.5), flbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	elif _last_tap_flash > 0.05 and _last_tap_string >= 0:
		var ltx := board.position.x + float(_last_tap_string) * spacing
		var lty := board.position.y - 14.0 if _last_tap_semi <= 0 else board.position.y + (float(_last_tap_semi) / float(max_semitones)) * board.size.y
		draw_circle(Vector2(ltx, lty), 10.5, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, _last_tap_flash))
		draw_arc(Vector2(ltx, lty), 10.5, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, _last_tap_flash), 2.0, true)

	# Live intonation ghost dot on the target string (shows visually if player's finger is sharp/flat!)
	if live_detected and live_midi_float > 0.0:
		var open_m := float(opens[ts])
		var live_offset := live_midi_float - open_m
		if live_offset >= -0.8 and live_offset <= float(max_semitones) + 0.8:
			var ly := board.position.y + clampf(live_offset / float(max_semitones), -0.05, 1.04) * board.size.y
			var cents_err := MusicTheory.signed_cents_error(live_midi_float, target_midi)
			var lcol := UITheme.GREEN if absf(cents_err) <= 22.0 else (UITheme.ORANGE if cents_err > 0.0 else UITheme.BLUE)
			draw_circle(Vector2(tx + 22.0, ly), 7.5, lcol)
			draw_line(Vector2(tx + 12.0, ly), Vector2(tx + 22.0, ly), lcol, 2.5)
