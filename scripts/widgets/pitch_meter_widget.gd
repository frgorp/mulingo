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

# Smoothed live acoustic technique coaching state
var _tone_active: bool = false
var _tone_issue: String = "good"
var _tone_severity: String = "good"
var _tone_badge: String = ""
var _tone_tip: String = ""
var _tone_color: Color = UITheme.GREEN
var _pending_issue: String = ""
var _pending_count: int = 0
var _good_streak: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(260, 54) if thin_mode else Vector2(300, 130)


func set_thin_mode(enabled: bool) -> void:
	thin_mode = enabled
	custom_minimum_size = Vector2(260, 54) if thin_mode else Vector2(300, 130)
	queue_redraw()


func set_target_midi(midi: int, inst_id: String = "") -> void:
	target_midi = midi
	if not inst_id.is_empty():
		if inst_id != instrument_id:
			reset_tone_coach()
		instrument_id = inst_id
	queue_redraw()


func reset_tone_coach() -> void:
	_tone_active = false
	_tone_issue = "good"
	_tone_severity = "good"
	_tone_badge = ""
	_tone_tip = ""
	_tone_color = UITheme.GREEN
	_pending_issue = ""
	_pending_count = 0
	_good_streak = 0


func get_tone_advice() -> Dictionary:
	return {
		"active": _tone_active,
		"issue": _tone_issue,
		"severity": _tone_severity,
		"badge": _tone_badge,
		"tip": _tone_tip,
		"color": _tone_color,
	}


func _update_tone_coach(info: Dictionary) -> void:
	var hist_raw: Variant = info.get("acoustic_history", [])
	var hist: Array = (hist_raw as Array) if hist_raw is Array else []
	var advice: Dictionary = AcousticCoach.evaluate_technique(instrument_id, target_midi, info, hist)
	var issue: String = str(advice.get("issue", "good"))
	var sev: String = str(advice.get("severity", "good"))

	if sev != "good":
		_good_streak = 0
		if issue == _pending_issue:
			_pending_count += 1
		else:
			_pending_issue = issue
			_pending_count = 1
		if AcousticCoach.is_strong_issue(advice) or _pending_count >= 2:
			_tone_active = true
			_tone_issue = issue
			_tone_severity = sev
			_tone_badge = str(advice.get("badge", ""))
			_tone_tip = str(advice.get("tip", ""))
			var col_raw: Variant = advice.get("color", UITheme.ORANGE)
			_tone_color = (col_raw as Color) if col_raw is Color else UITheme.ORANGE
	else:
		_pending_issue = ""
		_pending_count = 0
		_good_streak += 1
		if _good_streak >= 2:
			_tone_active = false
			_tone_issue = issue
			_tone_severity = "good"
			_tone_badge = ""
			_tone_tip = ""
			_tone_color = UITheme.GREEN


func feed_pitch(info: Dictionary) -> void:
	_detected = bool(info.get("detected", false))
	_rms = float(info.get("rms", 0.0))
	_update_tone_coach(info)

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
	var font: Font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	var rect := Rect2(Vector2.ZERO, size)
	var border_col: Color = _status_color if _detected else (_tone_color if _tone_active else Color("#47516B"))
	draw_rect(rect, Color("#262D40"), true)
	draw_rect(rect, border_col, false, 2.2 if thin_mode else 2.5)

	if thin_mode:
		_draw_thin_bar(font)
		return

	var pad_x := 22.0
	var meter_w := maxf(120.0, size.x - pad_x * 2.0)
	var meter_y := 58.0
	var meter_h := 20.0
	var meter_rect := Rect2(pad_x, meter_y, meter_w, meter_h)

	# Meter track background
	draw_rect(meter_rect, Color("#2A3550"), true)

	# Color zones: Red outer -> Amber mid -> Green center IN-TUNE zone
	var cx := pad_x + meter_w * 0.5
	var half_w := meter_w * 0.5
	var amber_half := half_w * clampf((tolerance_cents * 1.85) / 50.0, 0.2, 0.9)
	var green_half := half_w * clampf(tolerance_cents / 50.0, 0.12, 0.6)

	draw_rect(Rect2(pad_x, meter_y, meter_w, meter_h), Color("#FF4B4B", 0.36), true)
	draw_rect(Rect2(cx - amber_half, meter_y, amber_half * 2.0, meter_h), Color("#FFC800", 0.48), true)
	draw_rect(Rect2(cx - green_half, meter_y, green_half * 2.0, meter_h), Color("#58CC02", 0.78), true)

	# Scale tick marks (-50, -25, 0, +25, +50)
	for tick_c in [-50, -25, 0, 25, 50]:
		var tx := cx + (float(tick_c) / 50.0) * half_w
		var th := 10.0 if tick_c == 0 else 6.0
		var tcol := Color.WHITE if tick_c == 0 else Color("#9AA8C7")
		draw_line(Vector2(tx, meter_y - th * 0.5), Vector2(tx, meter_y + meter_h + th * 0.5), tcol, 2.5 if tick_c == 0 else 1.5)

	# Live needle indicator
	var needle_x := cx + (_display_cents / 50.0) * half_w
	var needle_col := _status_color if _detected else Color("#8D9BBD")
	var tri := PackedVector2Array([
		Vector2(needle_x, meter_y - 2.0),
		Vector2(needle_x - 9.0, meter_y - 15.0),
		Vector2(needle_x + 9.0, meter_y - 15.0),
	])
	draw_colored_polygon(tri, needle_col)
	draw_line(Vector2(needle_x, meter_y), Vector2(needle_x, meter_y + meter_h), Color.WHITE, 3.2)
	draw_circle(Vector2(needle_x, meter_y + meter_h * 0.5), 7.0, needle_col)

	if font != null:
		var compact := size.x < 430.0
		var target_str := "NOTE: %s (%s)" % [MusicTheory.midi_to_full_name(target_midi), MusicTheory.midi_to_solfege(target_midi)] if target_midi >= 0 else "CHROMATIC TUNER"
		if compact:
			var fitted_hd := _fit_text(font, _headline, 16, maxf(80.0, meter_w - 98.0))
			draw_string(font, Vector2(pad_x, 25.0), fitted_hd, HORIZONTAL_ALIGNMENT_LEFT, maxf(80.0, meter_w - 98.0), 16, _status_color if _detected else Color.WHITE)
			draw_string(font, Vector2(size.x - pad_x - 94.0, 25.0), "HEARD: %s" % _heard_name, HORIZONTAL_ALIGNMENT_RIGHT, 94.0, 14, Color("#C4D2EE"))
		else:
			draw_string(font, Vector2(pad_x, 25.0), target_str, HORIZONTAL_ALIGNMENT_LEFT, 210.0, 15, Color("#F6DC93"))
			draw_string(font, Vector2(pad_x, 26.0), _headline, HORIZONTAL_ALIGNMENT_CENTER, meter_w, 17, _status_color if _detected else Color.WHITE)
			draw_string(font, Vector2(size.x - pad_x - 134.0, 25.0), "HEARD: %s" % _heard_name, HORIZONTAL_ALIGNMENT_RIGHT, 134.0, 15, Color("#C4D2EE"))

		# Flat / In Tune / Sharp labels under track
		draw_string(font, Vector2(pad_x, meter_y + meter_h + 17.0), "◀ FLAT" if compact else "◀ FLAT (-50c)", HORIZONTAL_ALIGNMENT_LEFT, 110.0, 12 if compact else 13, Color("#8CC8FF"))
		draw_string(font, Vector2(pad_x, meter_y + meter_h + 17.0), "IN TUNE" if compact else "IN TUNE (0c)", HORIZONTAL_ALIGNMENT_CENTER, meter_w, 12 if compact else 13, Color("#A6F572"))
		draw_string(font, Vector2(size.x - pad_x - 110.0, meter_y + meter_h + 17.0), "SHARP ▶" if compact else "SHARP (+50c) ▶", HORIZONTAL_ALIGNMENT_RIGHT, 110.0, 12 if compact else 13, Color("#FFB36B"))

		# Bottom coach line: show live acoustic pill + gentle tip when active, else intonation tip
		if _tone_active and not _tone_badge.is_empty():
			var pill_font_size: int = 11 if compact else 12
			var tip_font_size: int = 12 if compact else 13
			var badge_sz: Vector2 = font.get_string_size(_tone_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_font_size)
			var pill_w: float = clampf(badge_sz.x + 16.0, 74.0, 140.0)
			var pill_h: float = 21.0
			var pill_y: float = size.y - pill_h - 5.0
			var pill_rect := Rect2(pad_x, pill_y, pill_w, pill_h)
			_draw_rounded_pill(pill_rect, pill_h * 0.5, _tone_color)
			draw_string(font, Vector2(pad_x, pill_y + 15.0), _tone_badge, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pill_font_size, Color.WHITE)

			var tip_x: float = pad_x + pill_w + 8.0
			var tip_w: float = maxf(60.0, size.x - pad_x - tip_x)
			var fitted_tip: String = _fit_text(font, _tone_tip, tip_font_size, tip_w)
			draw_string(font, Vector2(tip_x, pill_y + 15.5), fitted_tip, HORIZONTAL_ALIGNMENT_LEFT, tip_w, tip_font_size, Color("#FFF1D6"))
		else:
			var tip_fs: int = 12 if compact else 14
			var fitted_base: String = _fit_text(font, _tip, tip_fs, meter_w)
			draw_string(font, Vector2(pad_x, size.y - 10.0), fitted_base, HORIZONTAL_ALIGNMENT_CENTER, meter_w, tip_fs, Color("#DDE6F7"))


func _draw_thin_bar(font: Font) -> void:
	# Sleek, highly legible single-row 54px pitch bar for mobile Singing AND Violin / Cello!
	var is_compact := size.x < 400.0
	var pad_x := 10.0 if is_compact else 14.0
	var left_fs := 15
	var right_fs := 14 if is_compact else 15
	var show_badge: bool = _tone_active and not _tone_badge.is_empty()

	# Left target pill text (compact note on < 400px so left + gauge + right never overlap!)
	var t_lbl := ""
	if target_midi >= 0:
		var nm := MusicTheory.midi_to_full_name(target_midi)
		t_lbl = nm if is_compact else ("NOTE: %s" % nm)
	else:
		t_lbl = "MIC" if is_compact else "TUNER"

	var left_pill_w := 56.0 if is_compact else 98.0
	if font != null:
		var tw := font.get_string_size(t_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, left_fs).x
		left_pill_w = clampf(tw + (18.0 if is_compact else 22.0), 46.0 if is_compact else 88.0, 68.0 if is_compact else 124.0)

	# Right live feedback string & color
	var status_str := "READY"
	var status_col := Color("#C4D0EA")
	if _detected:
		var in_tune := absf(_raw_cents) <= tolerance_cents
		if instrument_id == MusicTheory.INSTRUMENT_VOICE:
			if in_tune:
				status_str = "IN TUNE"
				status_col = Color("#6EEB83")
			elif _raw_cents < 0.0:
				status_str = "▲ SING UP"
				status_col = Color("#7CE8FF")
			else:
				status_str = "▼ SING DOWN"
				status_col = Color("#FFB86C")
		else:
			if in_tune:
				status_str = ("%s · IN TUNE" % _heard_name) if size.x >= 500.0 else "IN TUNE"
				status_col = Color("#6EEB83")
			elif _raw_cents < 0.0:
				status_str = ("%s · FLAT" % _heard_name) if size.x >= 500.0 else "▲ FLAT"
				status_col = Color("#7CE8FF")
			else:
				status_str = ("%s · SHARP" % _heard_name) if size.x >= 500.0 else "▼ SHARP"
				status_col = Color("#FFB86C")

	var badge_fs := 12 if is_compact else 13
	var badge_w: float = 0.0
	if show_badge and font != null:
		badge_w = clampf(font.get_string_size(_tone_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs).x + 16.0, 76.0, 122.0)

	var wide_with_badge: bool = show_badge and size.x >= 540.0
	var status_w := 98.0 if is_compact else 118.0
	if font != null:
		var sw := font.get_string_size(status_str, HORIZONTAL_ALIGNMENT_LEFT, -1, right_fs).x + 6.0
		var max_sw := 106.0 if is_compact else 148.0
		status_w = clampf(sw, 62.0 if is_compact else 76.0, max_sw)

	var right_w: float = (status_w + badge_w + 10.0) if wide_with_badge else (maxf(status_w, badge_w + 4.0) if show_badge else status_w)

	var gap_left := 10.0 if is_compact else (20.0 if size.x >= 440.0 else 12.0)
	var gap_right := 10.0 if is_compact else (20.0 if size.x >= 440.0 else 12.0)
	var bar_x := pad_x + left_pill_w + gap_left
	var bar_w := maxf(68.0, size.x - bar_x - right_w - pad_x - gap_right)
	var bar_h := 16.0
	var bar_y := (size.y - bar_h) * 0.5

	var cx := bar_x + bar_w * 0.5
	var half_w := bar_w * 0.5
	var amber_half := half_w * clampf((tolerance_cents * 1.85) / 50.0, 0.2, 0.9)
	var green_half := half_w * clampf(tolerance_cents / 50.0, 0.14, 0.6)

	# Thicker 16px horizontal gauge bar with crisp bright green IN-TUNE zone
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color("#1A2133"), true)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color("#FF4B4B", 0.36), true)
	draw_rect(Rect2(cx - amber_half, bar_y, amber_half * 2.0, bar_h), Color("#FFC800", 0.48), true)
	draw_rect(Rect2(cx - green_half, bar_y, green_half * 2.0, bar_h), Color("#58CC02", 0.85), true)
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color("#556180", 0.7), false, 1.2)
	draw_line(Vector2(cx, bar_y - 4.0), Vector2(cx, bar_y + bar_h + 4.0), Color(1.0, 1.0, 1.0, 0.85), 2.4)

	# Big 24px-tall needle + luminous center dot
	var needle_x := clampf(cx + (_display_cents / 50.0) * half_w, bar_x + 4.0, bar_x + bar_w - 4.0)
	var needle_col := status_col if _detected else Color("#8D9BBD")
	var needle_cy := bar_y + bar_h * 0.5
	draw_circle(Vector2(needle_x, needle_cy), 12.0, Color(needle_col.r, needle_col.g, needle_col.b, 0.26))
	draw_line(Vector2(needle_x, needle_cy - 12.0), Vector2(needle_x, needle_cy + 12.0), Color.WHITE, 3.4)
	draw_circle(Vector2(needle_x, needle_cy), 8.2, Color.WHITE)
	draw_circle(Vector2(needle_x, needle_cy), 6.2, needle_col)

	if font != null:
		# Left Target Pill (15px bold)
		var lpill_h := 32.0
		var lpill_y := (size.y - lpill_h) * 0.5
		var lpill_rect := Rect2(pad_x, lpill_y, left_pill_w, lpill_h)
		_draw_rounded_pill(lpill_rect, lpill_h * 0.5, Color("#343D56"), Color("#E3A845", 0.65), 1.6)
		draw_string(font, Vector2(pad_x, lpill_y + 21.0), t_lbl, HORIZONTAL_ALIGNMENT_CENTER, left_pill_w, left_fs, Color("#F8DF95"))

		# Subtle Flat / Sharp markers only when there is generous room around the bar
		var mid_text_y := size.y * 0.5 + 5.0
		if size.x >= 440.0:
			draw_string(font, Vector2(bar_x - 14.0, mid_text_y - 1.0), "♭", HORIZONTAL_ALIGNMENT_LEFT, 14.0, 14, Color("#8CC8FF"))
			draw_string(font, Vector2(bar_x + bar_w + 4.0, mid_text_y - 1.0), "♯", HORIZONTAL_ALIGNMENT_LEFT, 14.0, 14, Color("#FFB36B"))

		# Right Live Feedback (14-15px bold) or Acoustic Coach Pill
		if show_badge and wide_with_badge:
			var pill_h := 26.0
			var pill_y := (size.y - pill_h) * 0.5
			var pill_x := size.x - pad_x - status_w - badge_w - 10.0
			_draw_rounded_pill(Rect2(pill_x, pill_y, badge_w, pill_h), pill_h * 0.5, _tone_color)
			draw_string(font, Vector2(pill_x, pill_y + 17.5), _tone_badge, HORIZONTAL_ALIGNMENT_CENTER, badge_w, badge_fs, Color.WHITE)
			var fitted_s := _fit_text(font, status_str, right_fs, status_w)
			draw_string(font, Vector2(size.x - pad_x - status_w, mid_text_y), fitted_s, HORIZONTAL_ALIGNMENT_RIGHT, status_w, right_fs, status_col)
		elif show_badge:
			var pill_h := 28.0
			var pill_y := (size.y - pill_h) * 0.5
			var pill_x := size.x - pad_x - badge_w
			_draw_rounded_pill(Rect2(pill_x, pill_y, badge_w, pill_h), pill_h * 0.5, _tone_color)
			draw_string(font, Vector2(pill_x, pill_y + 18.5), _tone_badge, HORIZONTAL_ALIGNMENT_CENTER, badge_w, badge_fs, Color.WHITE)
		else:
			var fitted_r := _fit_text(font, status_str, right_fs, right_w)
			draw_string(font, Vector2(size.x - pad_x - right_w, mid_text_y), fitted_r, HORIZONTAL_ALIGNMENT_RIGHT, right_w, right_fs, status_col)


func _draw_rounded_pill(rect: Rect2, radius: float, color: Color, border_col: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> void:
	var cr: float = minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
	var pts := PackedVector2Array()
	var corners: Array[Vector2] = [
		Vector2(rect.end.x - cr, rect.position.y + cr),
		Vector2(rect.end.x - cr, rect.end.y - cr),
		Vector2(rect.position.x + cr, rect.end.y - cr),
		Vector2(rect.position.x + cr, rect.position.y + cr),
	]
	var starts: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
	for idx in range(4):
		var cc: Vector2 = corners[idx]
		var st: float = starts[idx]
		for s in range(6):
			var a: float = st + (PI * 0.5) * float(s) / 5.0
			pts.append(cc + Vector2(cos(a) * cr, sin(a) * cr))
	if pts.size() >= 3:
		draw_colored_polygon(pts, color)
		if border_w > 0.0 and border_col.a > 0.01:
			var loop_pts := PackedVector2Array(pts)
			loop_pts.append(pts[0])
			draw_polyline(loop_pts, border_col, border_w, true)


func _fit_text(font: Font, text: String, font_size: int, max_width: float) -> String:
	if font == null or text.is_empty() or max_width <= 8.0:
		return text
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
		return text
	var trimmed := text
	while trimmed.length() > 4:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		var candidate := trimmed.strip_edges() + "…"
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			return candidate
	return trimmed
