class_name VocalPitchLaneWidget
extends Control

# Learner-friendly real-time Singing Pitch Lane & Live Voice Contour visualizer.
# Displays:
# - Target note bars (single note or multi-note vocal melody) with solfege
# - Vocal Siren / Pitch Glide Mode: glowing parabolic curve (Start -> Peak -> Home)
#   with 3 milestone rings & live progress ribbon tracing the singer's glide!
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

# Vocal Siren / Pitch Glide state
var _glide_mode: bool = false
var _glide_start_midi: int = 60
var _glide_peak_midi: int = 67
var _glide_end_midi: int = 60
var _glide_stage: int = 0 # 0: seeking Start, 1: gliding to Peak, 2: gliding Home, 3: complete!
var _glide_progress: float = 0.0
var _glide_target_progress: float = 0.0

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
const COL_GLIDE_PATH := Color("#B89CFF")
const COL_GLIDE_GOLD := Color("#F6CE73")


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(200, 112) if compact_mode else Vector2(220, 215)


func set_compact_mode(enabled: bool) -> void:
	compact_mode = enabled
	custom_minimum_size = Vector2(200, 112) if compact_mode else Vector2(220, 215)
	queue_redraw()


func get_display_midi() -> float:
	return _smooth_midi


func get_voice_alpha() -> float:
	return _voice_alpha


func get_pitch_trail() -> Array[Dictionary]:
	return _pitch_trail


func is_glide_mode() -> bool:
	return _glide_mode


func get_glide_stage() -> int:
	return _glide_stage


func get_glide_progress() -> float:
	return _glide_progress


func configure_glide(start_midi: int, peak_midi: int, end_midi: int) -> void:
	_glide_mode = true
	_glide_start_midi = clampi(start_midi, 36, 96)
	_glide_peak_midi = clampi(peak_midi, 36, 96)
	_glide_end_midi = clampi(end_midi, 36, 96)
	_glide_stage = 0
	_glide_progress = 0.0
	_glide_target_progress = 0.0

	target_midis = [_glide_start_midi, _glide_peak_midi, _glide_end_midi]
	current_step = 0
	hold_required = 0.35
	hold_progress = 0.0
	free_tuner_mode = false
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


func configure_targets(midis: Array, hold_sec: float = 0.65, is_free_tuner: bool = false) -> void:
	_glide_mode = false
	_glide_stage = 0
	_glide_progress = 0.0
	_glide_target_progress = 0.0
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
	if not _glide_mode and target_midis.size() == 1 and target_midis[0] == clean_m and not free_tuner_mode:
		return
	_glide_mode = false
	_glide_stage = 0
	_glide_progress = 0.0
	_glide_target_progress = 0.0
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
	var pad: int = 3 if _glide_mode else 4
	_min_midi = float(lo - pad)
	_max_midi = float(hi + pad)
	if _max_midi - _min_midi < 10.0:
		var mid := (_min_midi + _max_midi) * 0.5
		_min_midi = mid - 5.5
		_max_midi = mid + 5.5


func _glide_midi_at(u: float) -> float:
	var cu: float = clampf(u, 0.0, 1.0)
	var s_f: float = float(_glide_start_midi)
	var p_f: float = float(_glide_peak_midi)
	var e_f: float = float(_glide_end_midi)
	if cu <= 0.5:
		var t: float = cu * 2.0
		var inv: float = 1.0 - t
		return s_f + (p_f - s_f) * (1.0 - inv * inv)
	var t2: float = (cu - 0.5) * 2.0
	return p_f + (e_f - p_f) * (t2 * t2)


func _glide_active_target_midi() -> int:
	if _glide_stage <= 0:
		return _glide_start_midi
	if _glide_stage == 1:
		return _glide_peak_midi
	return _glide_end_midi


func _glide_match_milestone(midi_f: float, target_m: int, ref_from_m: int, allow_overshoot: bool) -> bool:
	var glide_tol_cents: float = maxf(tolerance_cents, 90.0)
	if MusicTheory.pitch_matches_target(midi_f, target_m, glide_tol_cents, allow_octave_equiv):
		return true
	if allow_overshoot:
		var cmp_m: float = midi_f
		if allow_octave_equiv:
			while cmp_m < float(target_m) - 6.0:
				cmp_m += 12.0
			while cmp_m > float(target_m) + 6.0:
				cmp_m -= 12.0
		if target_m > ref_from_m and cmp_m >= float(target_m) - 0.85 and cmp_m <= float(target_m) + 2.0:
			return true
		if target_m < ref_from_m and cmp_m <= float(target_m) + 0.85 and cmp_m >= float(target_m) - 2.0:
			return true
	return false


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

		if _glide_mode and not _completed:
			var active_m: int = _glide_active_target_midi()
			var cmp_m: float = midi_f
			if allow_octave_equiv:
				while cmp_m < float(active_m) - 6.0:
					cmp_m += 12.0
				while cmp_m > float(active_m) + 6.0:
					cmp_m -= 12.0

			if _glide_stage == 0:
				var hit_start: bool = _glide_match_milestone(midi_f, _glide_start_midi, _glide_start_midi, false)
				on_target = hit_start
				if hit_start:
					_glide_stage = 1
					current_step = 1
					_glide_target_progress = maxf(_glide_target_progress, 0.08)
					_glide_progress = maxf(_glide_progress, 0.08)
					AudioEngine.play_sfx_tap()
					target_note_locked.emit(0)
				else:
					dir = -1 if cmp_m < float(_glide_start_midi) else 1
			elif _glide_stage == 1:
				var span_up: float = float(_glide_peak_midi - _glide_start_midi)
				if absf(span_up) > 0.1:
					var frac_up: float = clampf((cmp_m - float(_glide_start_midi)) / span_up, 0.0, 1.0)
					_glide_target_progress = maxf(_glide_target_progress, lerpf(0.08, 0.48, frac_up))
				var hit_peak: bool = _glide_match_milestone(midi_f, _glide_peak_midi, _glide_start_midi, true)
				var moving_well: bool = (span_up > 0.0 and cmp_m >= float(_glide_start_midi) - 0.85 and cmp_m <= float(_glide_peak_midi) + 1.5) or (span_up < 0.0 and cmp_m <= float(_glide_start_midi) + 0.85 and cmp_m >= float(_glide_peak_midi) - 1.5)
				on_target = hit_peak or moving_well
				if hit_peak:
					_glide_stage = 2
					current_step = 2
					_glide_target_progress = maxf(_glide_target_progress, 0.50)
					_glide_progress = maxf(_glide_progress, 0.50)
					AudioEngine.play_sfx_tap()
					target_note_locked.emit(1)
				else:
					dir = -1 if cmp_m < float(_glide_peak_midi) else 1
			elif _glide_stage == 2:
				var span_dn: float = float(_glide_end_midi - _glide_peak_midi)
				if absf(span_dn) > 0.1:
					var frac_dn: float = clampf((cmp_m - float(_glide_peak_midi)) / span_dn, 0.0, 1.0)
					_glide_target_progress = maxf(_glide_target_progress, lerpf(0.50, 0.96, frac_dn))
				var hit_end: bool = _glide_match_milestone(midi_f, _glide_end_midi, _glide_peak_midi, true)
				var moving_home: bool = (span_dn < 0.0 and cmp_m <= float(_glide_peak_midi) + 0.85 and cmp_m >= float(_glide_end_midi) - 1.5) or (span_dn > 0.0 and cmp_m >= float(_glide_peak_midi) - 0.85 and cmp_m <= float(_glide_end_midi) + 1.5)
				on_target = hit_end or moving_home
				if hit_end:
					_glide_stage = 3
					current_step = 3
					_glide_target_progress = 1.0
					_glide_progress = 1.0
					_completed = true
					AudioEngine.play_sfx_correct()
					target_note_locked.emit(2)
					all_targets_completed.emit()
				else:
					dir = -1 if cmp_m < float(_glide_end_midi) else 1

			_glide_progress = lerpf(_glide_progress, _glide_target_progress, clampf(delta * 14.0, 0.25, 1.0))
		elif not _glide_mode and not free_tuner_mode and not _completed and current_step < target_midis.size():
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
		"glide_u": _glide_progress,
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
	if _glide_mode and absf(_glide_progress - _glide_target_progress) > 0.002:
		_glide_progress = lerpf(_glide_progress, _glide_target_progress, clampf(delta * 12.0, 0.0, 1.0))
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

	var is_small := size.x < 400.0
	var left_pad := 36.0 if is_small else (50.0 if compact_mode else 62.0)
	var right_pad := 10.0 if is_small else (14.0 if compact_mode else 18.0)
	var top_pad := 24.0 if (compact_mode or is_small) else 32.0
	var bottom_pad := 12.0 if compact_mode else (24.0 if is_small else 32.0)
	var plot := Rect2(
		left_pad,
		top_pad,
		maxf(80.0, size.x - left_pad - right_pad),
		maxf(56.0, size.y - top_pad - bottom_pad)
	)

	# Subtle pitch plot inner backdrop
	draw_rect(plot, Color("#1C2131"), true)

	# Horizontal pitch grid lines for natural notes in range (skip dense labels in compact/small mode)
	var span_semi := maxf(1.0, _max_midi - _min_midi)
	var min_label_gap := 15.0 if (compact_mode or is_small) else 13.0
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
				Vector2(6.0 if is_small else 8.0, y + 4.0),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				left_pad - (8.0 if is_small else 12.0),
				9 if is_small else (10 if compact_mode else 11),
				Color("#C2CEE8") if is_c else Color("#8E9DC0")
			)

	var active_target_midi: int = -1
	var active_target_y: float = -1.0
	var dot_x: float = plot.position.x + plot.size.x * (0.76 if is_small else 0.78)

	if _glide_mode:
		var curve_x0: float = plot.position.x + plot.size.x * (0.11 if is_small else 0.09)
		var curve_x1: float = plot.position.x + plot.size.x * (0.89 if is_small else 0.91)
		_draw_glide_curve(plot, curve_x0, curve_x1, font, is_small)
		if not _completed:
			active_target_midi = _glide_active_target_midi()
			active_target_y = _midi_to_y(float(active_target_midi), plot)
		dot_x = lerpf(curve_x0, curve_x1, clampf(_glide_progress, 0.0, 1.0))

		# Draw singer's live traced contour ribbon along the glide so pitch smoothness is visible!
		var n_gtrail: int = _pitch_trail.size()
		if n_gtrail >= 2:
			for i in range(1, n_gtrail):
				var a: Dictionary = _pitch_trail[i - 1]
				var b: Dictionary = _pitch_trail[i]
				if not bool(a["detected"]) or not bool(b["detected"]):
					continue
				var x1: float = lerpf(curve_x0, curve_x1, clampf(float(a.get("glide_u", 0.0)), 0.0, 1.0))
				var x2: float = lerpf(curve_x0, curve_x1, clampf(float(b.get("glide_u", 0.0)), 0.0, 1.0))
				var y1: float = _midi_to_y(float(a["midi"]), plot)
				var y2: float = _midi_to_y(float(b["midi"]), plot)
				var fade: float = clampf(0.35 + 0.65 * (float(i) / float(n_gtrail)), 0.25, 1.0)
				var seg_col: Color = _voice_color(bool(b["on_target"]), int(b.get("dir", 0)))
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.24 * fade), 6.5, true)
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.90 * fade), 2.8, true)
	else:
		# Draw target note bars (sequential steps across plot width)
		if not free_tuner_mode and not target_midis.is_empty():
			var seg_w := plot.size.x / float(target_midis.size())
			var bar_h := clampf(plot.size.y / maxf(6.0, span_semi) * 1.25, 16.0 if compact_mode else 18.0, 24.0 if compact_mode else 28.0)
			for i in range(target_midis.size()):
				var tm := target_midis[i]
				var ty := _midi_to_y(float(tm), plot)
				var bx := plot.position.x + float(i) * seg_w + (3.0 if is_small else 5.0)
				var bw := maxf(20.0, seg_w - (6.0 if is_small else 10.0))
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
					var note_lbl := MusicTheory.midi_to_note_name(tm) if bw < 52.0 else (
						"%s %s" % [MusicTheory.midi_to_full_name(tm), MusicTheory.midi_to_solfege(tm)] if (is_small or bw < 84.0) else "%s (%s)" % [MusicTheory.midi_to_full_name(tm), MusicTheory.midi_to_solfege(tm)]
					)
					var lbl_fs: int = 10 if (is_small or bw < 64.0) else (12 if compact_mode else 13)
					draw_string(font, Vector2(bx + 5.0, ty + 4.0), note_lbl, HORIZONTAL_ALIGNMENT_LEFT, maxf(10.0, bw - 8.0), lbl_fs, Color.WHITE)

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
			var tip_y := buddy_y + arrow_dir * (14.0 if (compact_mode or is_small) else 19.0)
			var tri := PackedVector2Array([
				Vector2(dot_x, tip_y + arrow_dir * 6.0),
				Vector2(dot_x - 5.0, tip_y),
				Vector2(dot_x + 5.0, tip_y),
			])
			draw_colored_polygon(tri, Color(v_col.r, v_col.g, v_col.b, 0.90 * a_val))

		# Luminous Live Voice Dot (outer pulse halo + colored orb + crisp white center)
		var dot_r := 7.0 if (compact_mode or is_small) else 9.0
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
			var tag_fs := 9 if is_small else (10 if compact_mode else 11)
			var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x + 10.0, 32.0, 72.0)
			var tag_h := 17.0 if is_small else 18.0
			var tag_x := dot_x + dot_r + 7.0
			if tag_x + tag_w > plot.end.x - 2.0:
				tag_x = maxf(plot.position.x + 2.0, dot_x - dot_r - tag_w - 7.0)
			var tag_y := clampf(buddy_y - tag_h * 0.5, plot.position.y + 2.0, plot.end.y - tag_h - 2.0)
			draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(0.11, 0.14, 0.22, 0.88 * a_val), true)
			draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(v_col.r, v_col.g, v_col.b, 0.85 * a_val), false, 1.5)
			draw_string(font, Vector2(tag_x, tag_y + (12.0 if is_small else 13.0)), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w, tag_fs, Color(1.0, 1.0, 1.0, a_val))

	if _glide_mode:
		var s_name := MusicTheory.midi_to_full_name(_glide_start_midi)
		var p_name := MusicTheory.midi_to_full_name(_glide_peak_midi)
		var e_name := MusicTheory.midi_to_full_name(_glide_end_midi)
		if _completed:
			status_text = "SMOOTH SIREN! Full glide (%s → %s → %s) nailed!" % [s_name, p_name, e_name]
			status_col = COL_VOICE_LOCK
		elif _glide_stage == 0:
			status_text = ("1/3 Match Start %s" if is_small else "Siren 1/3: Hum Start %s (%s) to light the curve!") % (
				[s_name] if is_small else [s_name, MusicTheory.midi_to_solfege(_glide_start_midi)]
			)
			status_col = COL_GLIDE_GOLD
		elif _glide_stage == 1:
			var up_lbl := "UP ▲" if _glide_peak_midi >= _glide_start_midi else "DOWN ▼"
			status_text = ("2/3 Glide %s to Peak %s!" % [up_lbl, p_name]) if is_small else (
				"Siren 2/3: Glide smoothly %s to Peak %s (%s)!" % [up_lbl, p_name, MusicTheory.midi_to_solfege(_glide_peak_midi)]
			)
			status_col = COL_VOICE_FREE
		else:
			status_text = ("3/3 Glide Home to %s!" % e_name) if is_small else (
				"Siren 3/3: Float smoothly back Home to %s (%s)!" % [e_name, MusicTheory.midi_to_solfege(_glide_end_midi)]
			)
			status_col = COL_VOICE_LOCK
	elif detected:
		if not free_tuner_mode and not _completed and current_step < target_midis.size():
			var target := target_midis[current_step]
			if _last_on_target:
				status_text = "SPOT ON! Hold %s (%s)..." % [MusicTheory.midi_to_full_name(target), MusicTheory.midi_to_solfege(target)]
				status_col = COL_VOICE_LOCK
			elif _last_voice_dir < 0:
				status_text = ("Hear %s — higher ▲ %s" if is_small else "Hearing %s — glide HIGHER ▲ toward %s") % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_LOW
			else:
				status_text = ("Hear %s — lower ▼ %s" if is_small else "Hearing %s — glide LOWER ▼ toward %s") % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_HIGH
		else:
			status_text = ("Voice: %s (%+dc)" if is_small else "Voice: %s (%+d cents) — watch the line rise & fall!") % [_last_note_label, int(round(_last_cents))]
			status_col = COL_VOICE_FREE
	elif active_target_midi >= 0:
		status_text = ("Target: %s (%s) — sing!" if is_small else "Target: %s (%s) — sing to move the live pitch dot!") % [
			MusicTheory.midi_to_full_name(active_target_midi),
			MusicTheory.midi_to_solfege(active_target_midi),
		]
		status_col = Color("#F3D78B")

	if _completed and not _glide_mode:
		status_text = "AWESOME SINGING! Pitch nailed!"
		status_col = COL_VOICE_LOCK

	# Top status header
	if font != null:
		draw_string(
			font,
			Vector2(10.0 if is_small else 12.0, 17.0 if (compact_mode or is_small) else 22.0),
			status_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(60.0, size.x - (20.0 if is_small else 24.0)),
			11 if is_small else (12 if compact_mode else 14),
			status_col
		)

	# Bottom mic level bar (hidden in compact mode to maximize pitch contour height)
	if not compact_mode:
		var meter_w := minf(160.0 if is_small else 180.0, size.x * 0.45)
		var meter_y := size.y - (13.0 if is_small else 18.0)
		var meter_rect := Rect2(left_pad, meter_y, meter_w, 6.0 if is_small else 7.0)
		draw_rect(meter_rect, Color("#303A58"), true)
		var level := clampf(rms * 6.5, 0.0, 1.0)
		draw_rect(Rect2(meter_rect.position, Vector2(meter_w * level, meter_rect.size.y)), UITheme.GREEN if level > 0.08 else UITheme.BLUE, true)
		if font != null:
			draw_string(font, Vector2(8.0 if is_small else 12.0, meter_y + 6.0), "MIC", HORIZONTAL_ALIGNMENT_LEFT, 36.0, 10 if is_small else 11, Color("#9AA8C7"))


func _draw_glide_curve(plot: Rect2, x0: float, x1: float, font: Font, is_small: bool) -> void:
	const SEGMENTS := 48
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(SEGMENTS + 1)
	for i in range(SEGMENTS + 1):
		var u: float = float(i) / float(SEGMENTS)
		var px: float = lerpf(x0, x1, u)
		var py: float = _midi_to_y(_glide_midi_at(u), plot)
		pts[i] = Vector2(px, py)

	# Full glowing parabolic siren guide path (seamless polyline glow + crisp inner ribbon)
	if pts.size() >= 2:
		draw_polyline(pts, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.22), 11.0, true)
		draw_polyline(pts, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.65), 3.4, true)

	# Traced live progress glow along the parabolic curve up to _glide_progress
	if _glide_progress > 0.005:
		var prog_col: Color = COL_GLIDE_GOLD if _completed else COL_VOICE_LOCK
		var max_seg: int = clampi(int(ceil(_glide_progress * float(SEGMENTS))), 1, SEGMENTS)
		var prog_pts := PackedVector2Array()
		for i in range(max_seg + 1):
			var u_val: float = minf(_glide_progress, float(i) / float(SEGMENTS))
			prog_pts.append(Vector2(lerpf(x0, x1, u_val), _midi_to_y(_glide_midi_at(u_val), plot)))
		if prog_pts.size() >= 2:
			draw_polyline(prog_pts, Color(prog_col.r, prog_col.g, prog_col.b, 0.30), 12.0, true)
			draw_polyline(prog_pts, Color(prog_col.r, prog_col.g, prog_col.b, 0.96), 4.4, true)

	# 3 Milestone Rings: Start (u=0.0) -> Peak (u=0.5) -> Home (u=1.0)
	var milestones: Array[Dictionary] = [
		{"u": 0.0, "midi": _glide_start_midi, "tag": "Start"},
		{"u": 0.5, "midi": _glide_peak_midi, "tag": "Peak"},
		{"u": 1.0, "midi": _glide_end_midi, "tag": "Home" if _glide_end_midi == _glide_start_midi else "End"},
	]
	var ring_r: float = 8.5 if is_small else 11.0
	for idx in range(milestones.size()):
		var ms: Dictionary = milestones[idx]
		var mu: float = float(ms["u"])
		var mm: int = int(ms["midi"])
		var pos := Vector2(lerpf(x0, x1, mu), _midi_to_y(float(mm), plot))
		var is_done: bool = idx < _glide_stage
		var is_active: bool = (idx == _glide_stage) and not _completed

		if is_done:
			draw_circle(pos, ring_r + 5.0, Color(COL_VOICE_LOCK.r, COL_VOICE_LOCK.g, COL_VOICE_LOCK.b, 0.25))
			draw_circle(pos, ring_r, Color(COL_VOICE_LOCK.r, COL_VOICE_LOCK.g, COL_VOICE_LOCK.b, 0.92))
			draw_arc(pos, ring_r, 0.0, TAU, 24, Color.WHITE, 2.0, true)
		elif is_active:
			var pulse_r: float = ring_r + 4.5 + 2.2 * sin(_pulse * 7.0)
			draw_circle(pos, pulse_r, Color(COL_GLIDE_GOLD.r, COL_GLIDE_GOLD.g, COL_GLIDE_GOLD.b, 0.28))
			draw_circle(pos, ring_r, Color(0.14, 0.17, 0.27, 0.92))
			draw_arc(pos, ring_r, 0.0, TAU, 24, COL_GLIDE_GOLD, 2.8, true)
		else:
			draw_circle(pos, ring_r, Color(0.14, 0.17, 0.27, 0.85))
			draw_arc(pos, ring_r, 0.0, TAU, 24, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.85), 2.2, true)

		if font != null:
			var note_nm: String = MusicTheory.midi_to_full_name(mm)
			var m_lbl: String = ("%s %s" % [str(ms["tag"]), note_nm]) if not is_small else note_nm
			var fs: int = 10 if is_small else 11
			var lw: float = font.get_string_size(m_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
			var lx: float = clampf(pos.x - lw * 0.5, plot.position.x + 2.0, plot.end.x - lw - 2.0)
			var ly: float = pos.y - ring_r - 6.0
			if ly < plot.position.y + 13.0:
				ly = minf(plot.end.y - 4.0, pos.y + ring_r + 14.0)
			var lbl_col: Color = COL_VOICE_LOCK if is_done else (COL_GLIDE_GOLD if is_active else Color("#D6DFEE"))
			draw_string(font, Vector2(lx, ly), m_lbl, HORIZONTAL_ALIGNMENT_CENTER, lw, fs, lbl_col)
