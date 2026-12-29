class_name VocalPitchLaneWidget
extends Control

# Learner-friendly real-time Singing Pitch Lane & Live Voice Contour visualizer.
# Displays:
# - Target note bars (single note or multi-note vocal melody) with solfege
# - A silky 60fps glowing live Voice Dot that rises and lowers as you sing
# - A continuous antialiased pitch curve (ribbon) trailing behind the dot, breaking cleanly across breaths
# - A subtle horizontal voice-level guide line across the active target bar + Up/Down guidance arrows
# - Hold-lock progress fill inside each target bar!

signal target_note_locked(step_index: int)
signal all_targets_completed

@export var tolerance_cents: float = 55.0 # Generous learner-friendly vocal pitch tolerance
@export var allow_octave_equiv: bool = false
@export var compact_mode: bool = false # Sleek height for Pop Band & Duet split-screen singing!

var target_midis: Array[int] = [60]
var current_step: int = 0
var hold_required: float = 0.65
var hold_progress: float = 0.0
var free_tuner_mode: bool = false

var _min_midi: float = 57.0
var _max_midi: float = 73.0
var _live_info: Dictionary = {}
var _pitch_trail: Array[Dictionary] = [] # [{detected: bool, midi: float, on_target: bool, dir: int}]
var _completed := false
var _pulse := 0.0

# Smooth 60fps voice dot & horizontal level line state
var _smooth_midi: float = -1.0
var _target_voice_midi: float = -1.0
var _voice_alpha: float = 0.0
var _last_on_target: bool = false
var _last_voice_dir: int = 0 # -1 below target (sing higher), 0 on target/free, +1 above target (sing lower)
var _last_note_label: String = ""
var _last_cents: float = 0.0

const MAX_TRAIL := 84
const COL_VOICE_FREE := Color("#7CE8FF")
const COL_VOICE_LOW := Color("#7CE8FF")
const COL_VOICE_HIGH := Color("#FFB86C")
const COL_VOICE_LOCK := Color("#6EEB83")


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(260, 112) if compact_mode else Vector2(320, 215)


func set_compact_mode(enabled: bool) -> void:
	compact_mode = enabled
	custom_minimum_size = Vector2(260, 112) if compact_mode else Vector2(320, 215)
	queue_redraw()


func get_display_midi() -> float:
	return _smooth_midi


func get_voice_alpha() -> float:
	return _voice_alpha


func get_pitch_trail() -> Array[Dictionary]:
	return _pitch_trail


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
	_smooth_midi = -1.0
	_target_voice_midi = -1.0
	_voice_alpha = 0.0
	_last_on_target = false
	_last_voice_dir = 0
	_last_note_label = ""
	_fit_range_to_targets()
	queue_redraw()


# Updates the active target note seamlessly WITHOUT erasing the singer's flowing pitch line!
# Ideal for Pop Band & Duet Mode where the target note advances bar-by-bar while singing continuously.
func set_live_target(midi: int) -> void:
	var clean_m: int = clampi(midi, 36, 96)
	if target_midis.size() == 1 and target_midis[0] == clean_m and not free_tuner_mode:
		return
	target_midis = [clean_m]
	current_step = 0
	hold_progress = 0.0
	free_tuner_mode = false
	_completed = false
	if float(clean_m) < _min_midi + 2.5 or float(clean_m) > _max_midi - 2.5:
		_fit_range_to_targets()
	queue_redraw()


func _fit_range_to_targets() -> void:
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


func feed_pitch(info: Dictionary, delta: float) -> void:
	_live_info = info
	var detected := bool(info.get("detected", false))
	var midi_f := float(info.get("midi_float", -1.0))

	var on_target := false
	var dir := 0
	if detected:
		if _smooth_midi < 0.0 or _voice_alpha < 0.06 or absf(midi_f - _smooth_midi) > 6.5:
			_smooth_midi = midi_f
		else:
			_smooth_midi = lerpf(_smooth_midi, midi_f, 0.58)
		_target_voice_midi = midi_f
		_voice_alpha = 1.0
		_last_note_label = str(info.get("full_name", ""))
		if _last_note_label.is_empty():
			_last_note_label = MusicTheory.midi_to_full_name(int(round(midi_f)))
		_last_cents = float(info.get("cents", 0.0))

		if free_tuner_mode:
			if midi_f < _min_midi + 1.5:
				_min_midi = maxf(36.0, floor(midi_f - 2.5))
			if midi_f > _max_midi - 1.5:
				_max_midi = minf(96.0, ceil(midi_f + 2.5))

		if not free_tuner_mode and not _completed and current_step < target_midis.size():
			var target := target_midis[current_step]
			on_target = MusicTheory.pitch_matches_target(midi_f, target, tolerance_cents, allow_octave_equiv)
			if not on_target:
				var cmp_midi := midi_f
				if allow_octave_equiv:
					while cmp_midi < float(target) - 6.0:
						cmp_midi += 12.0
					while cmp_midi > float(target) + 6.0:
						cmp_midi -= 12.0
				dir = -1 if cmp_midi < float(target) else 1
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

		_last_on_target = on_target
		_last_voice_dir = dir

	_pitch_trail.append({
		"detected": detected,
		"midi": _smooth_midi if detected else -1.0,
		"on_target": on_target,
		"dir": dir,
	})
	if _pitch_trail.size() > MAX_TRAIL:
		_pitch_trail.remove_at(0)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta
	var detected := bool(_live_info.get("detected", false))
	if detected and _target_voice_midi >= 0.0:
		_smooth_midi = lerpf(_smooth_midi, _target_voice_midi, clampf(delta * 20.0, 0.0, 1.0))
		_voice_alpha = minf(1.0, _voice_alpha + delta * 12.0)
	elif _voice_alpha > 0.0:
		_voice_alpha = maxf(0.0, _voice_alpha - delta * 2.6)
	if is_visible_in_tree():
		queue_redraw()


func _midi_to_y(midi_val: float, plot_rect: Rect2) -> float:
	var t := (midi_val - _min_midi) / maxf(1.0, _max_midi - _min_midi)
	return lerpf(plot_rect.end.y, plot_rect.position.y, clampf(t, 0.0, 1.0))


func _voice_color(on_target: bool, dir: int) -> Color:
	if on_target:
		return COL_VOICE_LOCK
	if free_tuner_mode or dir == 0:
		return COL_VOICE_FREE
	return COL_VOICE_LOW if dir < 0 else COL_VOICE_HIGH


func _draw() -> void:
	var font: Font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	var bg := Rect2(Vector2.ZERO, size)
	draw_rect(bg, Color("#24293B"), true)
	draw_rect(bg, Color("#47516B"), false, 2.0)

	var left_pad := 50.0 if compact_mode else 62.0
	var right_pad := 14.0 if compact_mode else 18.0
	var top_pad := 24.0 if compact_mode else 32.0
	var bottom_pad := 12.0 if compact_mode else 32.0
	var plot := Rect2(
		left_pad,
		top_pad,
		maxf(80.0, size.x - left_pad - right_pad),
		maxf(56.0, size.y - top_pad - bottom_pad)
	)

	# Subtle pitch plot inner backdrop
	draw_rect(plot, Color("#1C2131"), true)

	# Horizontal pitch grid lines for natural notes in range (skip dense labels in compact mode)
	var span_semi := maxf(1.0, _max_midi - _min_midi)
	var min_label_gap := 15.0 if compact_mode else 13.0
	var last_lbl_y := 99999.0
	for m in range(int(ceil(_min_midi)), int(floor(_max_midi)) + 1):
		if MusicTheory.is_black_key(m):
			continue
		var y := _midi_to_y(float(m), plot)
		var is_c := (posmod(m, 12) == 0)
		draw_line(
			Vector2(plot.position.x, y),
			Vector2(plot.end.x, y),
			Color(1.0, 1.0, 1.0, 0.16 if is_c else 0.08),
			1.2 if is_c else 1.0
		)
		if font != null and absf(y - last_lbl_y) >= min_label_gap:
			last_lbl_y = y
			var label := MusicTheory.midi_to_full_name(m)
			draw_string(
				font,
				Vector2(8.0, y + 4.0),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				left_pad - 12.0,
				10 if compact_mode else 11,
				Color("#C2CEE8") if is_c else Color("#8E9DC0")
			)

	# Draw target note bars (sequential steps across plot width)
	var active_target_midi: int = -1
	var active_target_y: float = -1.0
	if not free_tuner_mode and not target_midis.is_empty():
		var seg_w := plot.size.x / float(target_midis.size())
		var bar_h := clampf(plot.size.y / maxf(6.0, span_semi) * 1.25, 16.0 if compact_mode else 18.0, 24.0 if compact_mode else 28.0)
		for i in range(target_midis.size()):
			var tm := target_midis[i]
			var ty := _midi_to_y(float(tm), plot)
			var bx := plot.position.x + float(i) * seg_w + 5.0
			var bw := maxf(24.0, seg_w - 10.0)
			var bar_rect := Rect2(bx, ty - bar_h * 0.5, bw, bar_h)

			var bar_col := Color("#4D5C82")
			if i < current_step:
				bar_col = UITheme.GREEN
			elif i == current_step and not _completed:
				bar_col = UITheme.PURPLE.lightened(0.08 * sin(_pulse * 6.0))
				active_target_midi = tm
				active_target_y = ty

			draw_rect(bar_rect, Color(bar_col.r, bar_col.g, bar_col.b, 0.34), true)
			draw_rect(bar_rect, bar_col, false, 2.2)

			# Fill progress inside active bar
			if i == current_step and not _completed and hold_progress > 0.0:
				var fill_w := bw * clampf(hold_progress / hold_required, 0.0, 1.0)
				draw_rect(Rect2(bx, ty - bar_h * 0.5, fill_w, bar_h), Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.65), true)

			if font != null:
				var note_lbl := "%s (%s)" % [MusicTheory.midi_to_full_name(tm), MusicTheory.midi_to_solfege(tm)]
				draw_string(font, Vector2(bx + 8.0, ty + 4.5), note_lbl, HORIZONTAL_ALIGNMENT_LEFT, bw - 12.0, 12 if compact_mode else 13, Color.WHITE)

	# Anchor live voice dot at ~78% across plot so the rising/falling pitch curve flows continuously behind it!
	var dot_x := plot.position.x + plot.size.x * 0.78
	var trail_span_x := maxf(40.0, dot_x - plot.position.x)
	var step_dx := trail_span_x / float(MAX_TRAIL - 1)

	# Subtle vertical "NOW" voice anchor line
	draw_line(Vector2(dot_x, plot.position.y), Vector2(dot_x, plot.end.y), Color(1.0, 1.0, 1.0, 0.14), 1.5)

	# Continuous antialiased glowing Voice Pitch Line (breaks cleanly across silence gaps!)
	var n_trail := _pitch_trail.size()
	if n_trail >= 2:
		for i in range(1, n_trail):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			if not bool(a["detected"]) or not bool(b["detected"]):
				continue
			var age_a := float(n_trail - 1 - (i - 1))
			var age_b := float(n_trail - 1 - i)
			var x1 := dot_x - age_a * step_dx
			var x2 := dot_x - age_b * step_dx
			if x2 < plot.position.x:
				continue
			var y1 := _midi_to_y(float(a["midi"]), plot)
			var y2 := _midi_to_y(float(b["midi"]), plot)
			var fade := clampf(1.0 - (age_b / float(MAX_TRAIL)) * 0.72, 0.25, 1.0)
			var seg_col := _voice_color(bool(b["on_target"]), int(b.get("dir", 0)))
			var glow_col := Color(seg_col.r, seg_col.g, seg_col.b, 0.26 * fade)
			var core_col := Color(seg_col.r, seg_col.g, seg_col.b, 0.96 * fade)
			draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(x2, y2), glow_col, 7.5, true)
			draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(x2, y2), core_col, 3.2, true)

	# Live Voice Dot + Horizontal Voice-Level Guide Line + Directional Arrow
	var detected := bool(_live_info.get("detected", false))
	var rms := float(_live_info.get("rms", 0.0))
	var status_text := "Sing into your mic — follow the live pitch line & dot!"
	var status_col := Color("#C9D4EE")

	if _voice_alpha > 0.02 and _smooth_midi >= 0.0:
		var buddy_y := _midi_to_y(_smooth_midi, plot)
		var v_col := _voice_color(_last_on_target, _last_voice_dir)
		var a_val := _voice_alpha

		# Subtle horizontal voice-level guide line across the entire plot so you immediately see alignment with the target bar!
		var dash_x := plot.position.x
		while dash_x < plot.end.x:
			var seg_end := minf(plot.end.x, dash_x + 7.0)
			draw_line(
				Vector2(dash_x, buddy_y),
				Vector2(seg_end, buddy_y),
				Color(v_col.r, v_col.g, v_col.b, 0.30 * a_val),
				1.5
			)
			dash_x += 13.0

		# Vertical tether + directional arrow toward active target bar when off-pitch
		if active_target_midi >= 0 and not _last_on_target and absf(buddy_y - active_target_y) > 8.0:
			draw_line(
				Vector2(dot_x, buddy_y),
				Vector2(dot_x, active_target_y),
				Color(v_col.r, v_col.g, v_col.b, 0.42 * a_val),
				2.0,
				true
			)
			var arrow_dir := -1.0 if active_target_y < buddy_y else 1.0
			var tip_y := buddy_y + arrow_dir * (16.0 if compact_mode else 19.0)
			var tri := PackedVector2Array([
				Vector2(dot_x, tip_y + arrow_dir * 6.0),
				Vector2(dot_x - 5.0, tip_y),
				Vector2(dot_x + 5.0, tip_y),
			])
			draw_colored_polygon(tri, Color(v_col.r, v_col.g, v_col.b, 0.90 * a_val))

		# Luminous Live Voice Dot (outer pulse halo + colored orb + crisp white center)
		var dot_r := 7.5 if compact_mode else 9.0
		var halo_r := dot_r + 5.0 + 1.5 * sin(_pulse * 8.0)
		draw_circle(Vector2(dot_x, buddy_y), halo_r, Color(v_col.r, v_col.g, v_col.b, 0.28 * a_val))
		draw_circle(Vector2(dot_x, buddy_y), dot_r, Color(v_col.r, v_col.g, v_col.b, 0.96 * a_val))
		draw_circle(Vector2(dot_x, buddy_y), dot_r * 0.48, Color(1.0, 1.0, 1.0, 0.96 * a_val))

		# Floating live pitch pill beside the Voice Dot!
		if font != null and not _last_note_label.is_empty():
			var dir_sym := ""
			if active_target_midi >= 0 and not _last_on_target:
				dir_sym = " ▲" if _last_voice_dir < 0 else " ▼"
			elif _last_on_target:
				dir_sym = " ✓"
			var tag_txt := _last_note_label + dir_sym
			var tag_fs := 10 if compact_mode else 11
			var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x + 12.0, 34.0, 74.0)
			var tag_h := 18.0
			var tag_x := minf(plot.end.x - tag_w - 2.0, dot_x + dot_r + 8.0)
			var tag_y := clampf(buddy_y - tag_h * 0.5, plot.position.y + 2.0, plot.end.y - tag_h - 2.0)
			draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(0.11, 0.14, 0.22, 0.88 * a_val), true)
			draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(v_col.r, v_col.g, v_col.b, 0.85 * a_val), false, 1.5)
			draw_string(font, Vector2(tag_x, tag_y + 13.0), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w, tag_fs, Color(1.0, 1.0, 1.0, a_val))

	if detected:
		if not free_tuner_mode and not _completed and current_step < target_midis.size():
			var target := target_midis[current_step]
			if _last_on_target:
				status_text = "SPOT ON! Hold %s (%s)..." % [MusicTheory.midi_to_full_name(target), MusicTheory.midi_to_solfege(target)]
				status_col = COL_VOICE_LOCK
			elif _last_voice_dir < 0:
				status_text = "Hearing %s — glide HIGHER ▲ toward %s" % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_LOW
			else:
				status_text = "Hearing %s — glide LOWER ▼ toward %s" % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_HIGH
		else:
			status_text = "Voice: %s (%+d cents) — watch the line rise & fall!" % [_last_note_label, int(round(_last_cents))]
			status_col = COL_VOICE_FREE
	elif active_target_midi >= 0:
		status_text = "Target: %s (%s) — sing to move the live pitch dot!" % [
			MusicTheory.midi_to_full_name(active_target_midi),
			MusicTheory.midi_to_solfege(active_target_midi),
		]
		status_col = Color("#F3D78B")

	if _completed:
		status_text = "AWESOME SINGING! Pitch nailed!"
		status_col = COL_VOICE_LOCK

	# Top status header
	if font != null:
		draw_string(
			font,
			Vector2(12.0, 17.5 if compact_mode else 22.0),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 24.0,
			12 if compact_mode else 14,
			status_col
		)

	# Bottom mic level bar (hidden in compact mode to maximize pitch contour height)
	if not compact_mode:
		var meter_w := minf(180.0, size.x * 0.45)
		var meter_rect := Rect2(left_pad, size.y - 18.0, meter_w, 7.0)
		draw_rect(meter_rect, Color("#303A58"), true)
		var level := clampf(rms * 6.5, 0.0, 1.0)
		draw_rect(Rect2(meter_rect.position, Vector2(meter_w * level, 7.0)), UITheme.GREEN if level > 0.08 else UITheme.BLUE, true)
		if font != null:
			draw_string(font, Vector2(12.0, size.y - 11.0), "MIC", HORIZONTAL_ALIGNMENT_LEFT, 44.0, 11, Color("#9AA8C7"))
