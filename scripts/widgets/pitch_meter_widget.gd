class_name PitchMeterWidget
extends Control

# Precision real-time Pitch Meter / Intonation Gauge (-50c Flat ... 0c IN TUNE ... +50c Sharp)
# Used by Singing Karaoke, Singing Lessons, and Violin / Cello Intonation & Teacher Play-Along!

@export var instrument_id: String = MusicTheory.INSTRUMENT_VOICE
@export var tolerance_cents: float = 22.0 # Green "IN TUNE" window
@export var thin_mode: bool = false # Sleek single-row pitch bar for Violin & Cello alongside sheet music!

var target_midi: int = -1 # -1 = chromatic free tuner mode; >= 0 = compare against target_midi
var _detected: bool = false
var _heard_name: String = "--"
var _display_cents: float = 0.0
var _raw_cents: float = 0.0
var _headline: String = "Listening for pitch..."
var _tip: String = "Play or sing a steady note into your microphone."
var _status_color: Color = UITheme.TEXT_MUTED
var _rms: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(260, 44) if thin_mode else Vector2(300, 126)


func set_thin_mode(enabled: bool) -> void:
	thin_mode = enabled
	custom_minimum_size = Vector2(260, 44) if thin_mode else Vector2(300, 126)
	queue_redraw()


func set_target_midi(midi: int, inst_id: String = "") -> void:
	target_midi = midi
	if not inst_id.is_empty():
		instrument_id = inst_id
	queue_redraw()


func feed_pitch(info: Dictionary) -> void:
	_detected = bool(info.get("detected", false))
	_rms = float(info.get("rms", 0.0))

	if not _detected:
		_heard_name = "--"
		_headline = "Target: %s — Ready!" % MusicTheory.midi_to_full_name(target_midi) if target_midi >= 0 else "Play or sing a note..."
		_tip = "Hold a clear, steady tone so the needle locks on."
		_status_color = UITheme.TEXT_MUTED
		queue_redraw()
		return

	var midi_f: float = float(info.get("midi_float", -1.0))
	_heard_name = str(info.get("full_name", "--"))

	if target_midi >= 0:
		_raw_cents = MusicTheory.signed_cents_error(midi_f, target_midi)
	else:
		_raw_cents = float(info.get("cents", 0.0))

	var advice := MusicTheory.get_intonation_tip(instrument_id, _raw_cents, tolerance_cents)
	_headline = str(advice["headline"])
	_tip = str(advice["tip"])
	_status_color = advice["color"]
	queue_redraw()


func _process(delta: float) -> void:
	var target_c := clampf(_raw_cents, -50.0, 50.0) if _detected else 0.0
	if absf(_display_cents - target_c) > 0.15:
		_display_cents = lerpf(_display_cents, target_c, clampf(delta * 14.0, 0.0, 1.0))
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("#262D40"), true)
	draw_rect(rect, _status_color if _detected else Color("#47516B"), false, 2.0 if thin_mode else 2.5)

	if thin_mode:
		_draw_thin_bar(font)
		return

	var pad_x := 22.0
	var meter_w := maxf(120.0, size.x - pad_x * 2.0)
	var meter_y := 58.0
	var meter_h := 18.0
	var meter_rect := Rect2(pad_x, meter_y, meter_w, meter_h)

	# Meter track background
	draw_rect(meter_rect, Color("#2A3550"), true)

	# Color zones: Red outer -> Amber mid -> Green center IN-TUNE zone
	var cx := pad_x + meter_w * 0.5
	var half_w := meter_w * 0.5
	var amber_half := half_w * clampf((tolerance_cents * 1.85) / 50.0, 0.2, 0.9)
	var green_half := half_w * clampf(tolerance_cents / 50.0, 0.12, 0.6)

	draw_rect(Rect2(pad_x, meter_y, meter_w, meter_h), Color("#FF4B4B", 0.35), true)
	draw_rect(Rect2(cx - amber_half, meter_y, amber_half * 2.0, meter_h), Color("#FFC800", 0.45), true)
	draw_rect(Rect2(cx - green_half, meter_y, green_half * 2.0, meter_h), Color("#58CC02", 0.65), true)

	# Scale tick marks (-50, -25, 0, +25, +50)
	for tick_c in [-50, -25, 0, 25, 50]:
		var tx := cx + (float(tick_c) / 50.0) * half_w
		var th := 10.0 if tick_c == 0 else 6.0
		var tcol := Color.WHITE if tick_c == 0 else Color("#9AA8C7")
		draw_line(Vector2(tx, meter_y - th * 0.5), Vector2(tx, meter_y + meter_h + th * 0.5), tcol, 2.5 if tick_c == 0 else 1.5)

	# Live needle indicator
	var needle_x := cx + (_display_cents / 50.0) * half_w
	var needle_col := _status_color if _detected else Color("#7B8AA8")
	var tri := PackedVector2Array([
		Vector2(needle_x, meter_y - 2.0),
		Vector2(needle_x - 8.0, meter_y - 14.0),
		Vector2(needle_x + 8.0, meter_y - 14.0),
	])
	draw_colored_polygon(tri, needle_col)
	draw_line(Vector2(needle_x, meter_y), Vector2(needle_x, meter_y + meter_h), Color.WHITE, 3.0)
	draw_circle(Vector2(needle_x, meter_y + meter_h * 0.5), 6.0, needle_col)

	if font != null:
		var compact := size.x < 430.0
		var target_str := "NOTE: %s (%s)" % [MusicTheory.midi_to_full_name(target_midi), MusicTheory.midi_to_solfege(target_midi)] if target_midi >= 0 else "CHROMATIC TUNER"
		if compact:
			draw_string(font, Vector2(pad_x, 23.0), _headline, HORIZONTAL_ALIGNMENT_LEFT, meter_w - 86.0, 13, _status_color if _detected else Color.WHITE)
			draw_string(font, Vector2(size.x - pad_x - 84.0, 23.0), "HEARD: %s" % _heard_name, HORIZONTAL_ALIGNMENT_RIGHT, 84.0, 12, Color("#B9C7E4"))
		else:
			draw_string(font, Vector2(pad_x, 22.0), target_str, HORIZONTAL_ALIGNMENT_LEFT, 190.0, 14, Color("#F3D78B"))
			draw_string(font, Vector2(pad_x, 24.0), _headline, HORIZONTAL_ALIGNMENT_CENTER, meter_w, 16, _status_color if _detected else Color.WHITE)
			draw_string(font, Vector2(size.x - pad_x - 120.0, 22.0), "HEARD: %s" % _heard_name, HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 14, Color("#B9C7E4"))

		# Flat / In Tune / Sharp labels under track
		draw_string(font, Vector2(pad_x, meter_y + meter_h + 16.0), "◀ FLAT" if compact else "◀ FLAT (-50c)", HORIZONTAL_ALIGNMENT_LEFT, 100.0, 11 if compact else 12, Color("#8CC8FF"))
		draw_string(font, Vector2(pad_x, meter_y + meter_h + 16.0), "IN TUNE" if compact else "IN TUNE (0c)", HORIZONTAL_ALIGNMENT_CENTER, meter_w, 11 if compact else 12, Color("#A6F572"))
		draw_string(font, Vector2(size.x - pad_x - 100.0, meter_y + meter_h + 16.0), "SHARP ▶" if compact else "SHARP (+50c) ▶", HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 11 if compact else 12, Color("#FFB36B"))

		# Teacher tip at bottom
		draw_string(font, Vector2(pad_x, size.y - 10.0), _tip, HORIZONTAL_ALIGNMENT_CENTER, meter_w, 11 if compact else 13, Color("#DDE6F7"))


func _draw_thin_bar(font: Font) -> void:
	# Sleek, single-row inline intonation bar (44px tall) for Violin & Cello alongside sheet music!
	var pad_x := 12.0
	var left_w := 92.0 if size.x >= 360.0 else 66.0
	var right_w := 124.0 if size.x >= 360.0 else 86.0
	var bar_x := pad_x + left_w + 10.0
	var bar_w := maxf(80.0, size.x - bar_x - right_w - pad_x - 10.0)
	var bar_h := 11.0
	var bar_y := (size.y - bar_h) * 0.5

	var cx := bar_x + bar_w * 0.5
	var half_w := bar_w * 0.5
	var amber_half := half_w * clampf((tolerance_cents * 1.85) / 50.0, 0.2, 0.9)
	var green_half := half_w * clampf(tolerance_cents / 50.0, 0.12, 0.6)

	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color("#FF4B4B", 0.35), true)
	draw_rect(Rect2(cx - amber_half, bar_y, amber_half * 2.0, bar_h), Color("#FFC800", 0.45), true)
	draw_rect(Rect2(cx - green_half, bar_y, green_half * 2.0, bar_h), Color("#58CC02", 0.7), true)
	draw_line(Vector2(cx, bar_y - 4.0), Vector2(cx, bar_y + bar_h + 4.0), Color.WHITE, 2.0)

	var needle_x := cx + (_display_cents / 50.0) * half_w
	var needle_col := _status_color if _detected else Color("#8D9BBD")
	draw_line(Vector2(needle_x, bar_y - 5.0), Vector2(needle_x, bar_y + bar_h + 5.0), Color.WHITE, 2.5)
	draw_circle(Vector2(needle_x, bar_y + bar_h * 0.5), 5.0, needle_col)

	if font != null:
		var mid_text_y := size.y * 0.5 + 5.0
		var t_lbl := "PITCH: %s" % MusicTheory.midi_to_full_name(target_midi) if target_midi >= 0 else "TUNER"
		draw_string(font, Vector2(pad_x, mid_text_y), t_lbl, HORIZONTAL_ALIGNMENT_LEFT, left_w, 12, Color("#F3D78B"))

		# Tiny Flat / Sharp glyphs flanking the thin bar
		draw_string(font, Vector2(bar_x - 10.0, mid_text_y - 1.0), "♭", HORIZONTAL_ALIGNMENT_LEFT, 12.0, 12, Color("#8CC8FF"))
		draw_string(font, Vector2(bar_x + bar_w + 3.0, mid_text_y - 1.0), "♯", HORIZONTAL_ALIGNMENT_LEFT, 12.0, 12, Color("#FFB36B"))

		var status_str := "%s · %s" % [_heard_name, "IN TUNE" if absf(_raw_cents) <= tolerance_cents else ("FLAT" if _raw_cents < 0.0 else "SHARP")] if _detected else "Pitch Ready"
		draw_string(font, Vector2(size.x - pad_x - right_w, mid_text_y), status_str, HORIZONTAL_ALIGNMENT_RIGHT, right_w, 12, _status_color if _detected else Color("#B9C7E4"))
