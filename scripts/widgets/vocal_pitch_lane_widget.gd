class_name VocalPitchLaneWidget
extends Control

# Kid-friendly real-time Singing Pitch Lane & Live Tuner visualizer.
# Displays target note bars (single note or multi-note vocal melody), a scrolling live pitch ribbon,
# a floating "Pitch Buddy" indicator, guidance arrows (Sing Higher / Lower), and a hold-lock progress ring!

signal target_note_locked(step_index: int)
signal all_targets_completed

@export var tolerance_cents: float = 55.0 # Generous kid-friendly vocal pitch tolerance
@export var allow_octave_equiv: bool = false

var target_midis: Array[int] = [60]
var current_step: int = 0
var hold_required: float = 0.65
var hold_progress: float = 0.0
var free_tuner_mode: bool = false

var _min_midi: float = 57.0
var _max_midi: float = 73.0
var _live_info: Dictionary = {}
var _pitch_trail: Array[Dictionary] = [] # [{midi: float, on_target: bool}]
var _completed := false
var _pulse := 0.0

const MAX_TRAIL := 70


func _ready() -> void:
	custom_minimum_size = Vector2(320, 215)


func configure_targets(midis: Array, hold_sec: float = 0.65, is_free_tuner: bool = false) -> void:
	target_midis.clear()
	for m in midis:
		target_midis.append(int(m))
	if target_midis.is_empty():
		target_midis.append(60)
	current_step = 0
	hold_required = maxf(0.25, hold_sec)
	hold_progress = 0.0
	free_tuner_mode = is_free_tuner
	_completed = false
	_pitch_trail.clear()

	var lo := 999
	var hi := -999
	for m in target_midis:
		lo = mini(lo, m)
		hi = maxi(hi, m)
	_min_midi = float(lo - 4)
	_max_midi = float(hi + 4)
	if _max_midi - _min_midi < 10.0:
		var mid := (_min_midi + _max_midi) * 0.5
		_min_midi = mid - 5.5
		_max_midi = mid + 5.5
	queue_redraw()


func feed_pitch(info: Dictionary, delta: float) -> void:
	_live_info = info
	var detected := bool(info.get("detected", false))
	var midi_f := float(info.get("midi_float", -1.0))

	var on_target := false
	if detected and not free_tuner_mode and not _completed and current_step < target_midis.size():
		var target := target_midis[current_step]
		on_target = MusicTheory.pitch_matches_target(midi_f, target, tolerance_cents, allow_octave_equiv)
		if on_target:
			hold_progress = minf(hold_required, hold_progress + delta)
			if hold_progress >= hold_required:
				AudioEngine.play_sfx_tap()
				target_note_locked.emit(current_step)
				current_step += 1
				hold_progress = 0.0
				if current_step >= target_midis.size():
					_completed = true
					all_targets_completed.emit()
		else:
			hold_progress = maxf(0.0, hold_progress - delta * 0.45)

	_pitch_trail.append({
		"detected": detected,
		"midi": midi_f,
		"on_target": on_target,
	})
	if _pitch_trail.size() > MAX_TRAIL:
		_pitch_trail.remove_at(0)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta
	if is_visible_in_tree():
		queue_redraw()


func _midi_to_y(midi_val: float, plot_rect: Rect2) -> float:
	var t := (midi_val - _min_midi) / maxf(1.0, _max_midi - _min_midi)
	return lerpf(plot_rect.end.y, plot_rect.position.y, clampf(t, 0.0, 1.0))


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var bg := Rect2(Vector2.ZERO, size)
	draw_rect(bg, Color("#1E2438"), true)
	draw_rect(bg, Color("#364163"), false, 2.5)

	var left_pad := 66.0
	var right_pad := 18.0
	var top_pad := 34.0
	var bottom_pad := 36.0
	var plot := Rect2(left_pad, top_pad, maxf(80.0, size.x - left_pad - right_pad), maxf(80.0, size.y - top_pad - bottom_pad))

	# Horizontal pitch grid lines for natural notes in range
	for m in range(int(ceil(_min_midi)), int(floor(_max_midi)) + 1):
		if MusicTheory.is_black_key(m):
			continue
		var y := _midi_to_y(float(m), plot)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.10), 1.0)
		if font != null:
			var label := "%s" % MusicTheory.midi_to_full_name(m)
			draw_string(font, Vector2(10.0, y + 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, 52.0, 12, Color("#9AA8C7"))

	# Draw target note bars (sequential steps across plot width)
	if not free_tuner_mode and not target_midis.is_empty():
		var seg_w := plot.size.x / float(target_midis.size())
		var bar_h := clampf(plot.size.y / maxf(6.0, _max_midi - _min_midi) * 1.15, 16.0, 28.0)
		for i in range(target_midis.size()):
			var tm := target_midis[i]
			var ty := _midi_to_y(float(tm), plot)
			var bx := plot.position.x + float(i) * seg_w + 6.0
			var bw := maxf(24.0, seg_w - 12.0)
			var bar_rect := Rect2(bx, ty - bar_h * 0.5, bw, bar_h)

			var bar_col := Color("#4D5C82")
			if i < current_step:
				bar_col = UITheme.GREEN
			elif i == current_step and not _completed:
				bar_col = UITheme.PURPLE.lightened(0.08 * sin(_pulse * 6.0))

			draw_rect(bar_rect, Color(bar_col.r, bar_col.g, bar_col.b, 0.35), true)
			draw_rect(bar_rect, bar_col, false, 2.5)

			# Fill progress inside active bar
			if i == current_step and not _completed and hold_progress > 0.0:
				var fill_w := bw * clampf(hold_progress / hold_required, 0.0, 1.0)
				draw_rect(Rect2(bx, ty - bar_h * 0.5, fill_w, bar_h), Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.65), true)

			if font != null:
				var note_lbl := "%s (%s)" % [MusicTheory.midi_to_full_name(tm), MusicTheory.midi_to_solfege(tm)]
				draw_string(font, Vector2(bx + 8.0, ty + 5.0), note_lbl, HORIZONTAL_ALIGNMENT_LEFT, bw - 12.0, 13, Color.WHITE)

	# Draw live scrolling pitch ribbon
	if _pitch_trail.size() >= 2:
		var dx := plot.size.x / float(MAX_TRAIL)
		for i in range(1, _pitch_trail.size()):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			if bool(a["detected"]) and bool(b["detected"]):
				var x1 := plot.position.x + float(i - 1) * dx
				var x2 := plot.position.x + float(i) * dx
				var y1 := _midi_to_y(float(a["midi"]), plot)
				var y2 := _midi_to_y(float(b["midi"]), plot)
				var line_col := UITheme.GREEN if bool(b["on_target"]) else UITheme.BLUE
				draw_line(Vector2(x1, y1), Vector2(x2, y2), line_col, 4.0)

	# Draw floating Pitch Buddy at current live pitch
	var detected := bool(_live_info.get("detected", false))
	var rms := float(_live_info.get("rms", 0.0))
	var status_text := "Sing or play into your mic!"
	var status_col := Color("#C9D4EE")

	if detected:
		var midi_f := float(_live_info.get("midi_float", 60.0))
		var note_full := str(_live_info.get("full_name", ""))
		var cents := float(_live_info.get("cents", 0.0))
		var buddy_x := plot.position.x + float(maxi(1, _pitch_trail.size() - 1)) * (plot.size.x / float(MAX_TRAIL))
		buddy_x = clampf(buddy_x, plot.position.x + 14.0, plot.end.x - 14.0)
		var buddy_y := _midi_to_y(midi_f, plot)

		var on_target := false
		if not free_tuner_mode and not _completed and current_step < target_midis.size():
			var target := target_midis[current_step]
			on_target = MusicTheory.pitch_matches_target(midi_f, target, tolerance_cents, allow_octave_equiv)
			if on_target:
				status_text = "SPOT ON! Hold %s..." % MusicTheory.midi_to_full_name(target)
				status_col = UITheme.GREEN
			elif midi_f < float(target):
				status_text = "Hearing %s — sing a little HIGHER!" % note_full
				status_col = UITheme.YELLOW
			else:
				status_text = "Hearing %s — sing a little LOWER!" % note_full
				status_col = UITheme.ORANGE
		else:
			status_text = "Hearing: %s (%+d cents)" % [note_full, int(round(cents))]
			status_col = UITheme.BLUE

		var buddy_col := UITheme.GREEN if on_target else UITheme.BLUE
		draw_circle(Vector2(buddy_x, buddy_y), 14.0, Color(buddy_col.r, buddy_col.g, buddy_col.b, 0.3))
		draw_circle(Vector2(buddy_x, buddy_y), 9.5, buddy_col)
		draw_circle(Vector2(buddy_x - 3.0, buddy_y - 2.0), 2.0, Color.WHITE)
		draw_circle(Vector2(buddy_x + 3.0, buddy_y - 2.0), 2.0, Color.WHITE)

	if _completed:
		status_text = "AWESOME SINGING! Pitch nailed!"
		status_col = UITheme.GREEN

	# Top status header
	if font != null:
		draw_string(font, Vector2(14.0, 22.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0, 15, status_col)

	# Bottom mic level bar
	var meter_w := minf(180.0, size.x * 0.45)
	var meter_rect := Rect2(left_pad, size.y - 20.0, meter_w, 8.0)
	draw_rect(meter_rect, Color("#303A58"), true)
	var level := clampf(rms * 6.5, 0.0, 1.0)
	draw_rect(Rect2(meter_rect.position, Vector2(meter_w * level, 8.0)), UITheme.GREEN if level > 0.08 else UITheme.BLUE, true)
	if font != null:
		draw_string(font, Vector2(12.0, size.y - 12.0), "MIC", HORIZONTAL_ALIGNMENT_LEFT, 48.0, 12, Color("#9AA8C7"))
