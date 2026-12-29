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

# Optional subtle 1-line live Vocal Coach hint badge (VocalCoachAnalyzer.get_live_hint())
var _coach_hint: String = ""
var _coach_hint_col: Color = Color("#6EEB83")

const MAX_TRAIL := 84
const COL_VOICE_FREE := Color("#7CE8FF")
const COL_VOICE_LOW := Color("#7CE8FF")
const COL_VOICE_HIGH := Color("#FFB86C")
const COL_VOICE_LOCK := Color("#6EEB83")
const COL_GLIDE_PATH := Color("#B89CFF")
const COL_GLIDE_GOLD := Color("#F6CE73")


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(200, 112) if compact_mode else Vector2(220, 220)


func set_compact_mode(enabled: bool) -> void:
	compact_mode = enabled
	custom_minimum_size = Vector2(200, 112) if compact_mode else Vector2(220, 220)
	queue_redraw()


# Shows a calm 1-line coach badge (e.g. "STEADY ✓", "A TOUCH FLAT ▲") in the bottom-right corner
# (header-right in compact mode) — never overlapping Y-axis labels, target bars, or the Voice Dot.
func set_coach_hint(badge: String, col: Color) -> void:
	var clean: String = badge.strip_edges()
	if clean == _coach_hint and col == _coach_hint_col:
		return
	_coach_hint = clean
	_coach_hint_col = col
	if is_visible_in_tree():
		queue_redraw()


func clear_coach_hint() -> void:
	if _coach_hint.is_empty():
		return
	_coach_hint = ""
	if is_visible_in_tree():
		queue_redraw()


func get_coach_hint() -> String:
	return _coach_hint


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
	if not is_visible_in_tree():
		return
	var detected := bool(_live_info.get("detected", false))
	var dirty := false
	if detected and _target_voice_midi >= 0.0:
		_smooth_midi = lerpf(_smooth_midi, _target_voice_midi, clampf(delta * 20.0, 0.0, 1.0))
		_voice_alpha = minf(1.0, _voice_alpha + delta * 12.0)
		dirty = true
	elif _voice_alpha > 0.0:
		_voice_alpha = maxf(0.0, _voice_alpha - delta * 2.6)
		dirty = true
	if _glide_mode and absf(_glide_progress - _glide_target_progress) > 0.002:
		_glide_progress = lerpf(_glide_progress, _glide_target_progress, clampf(delta * 12.0, 0.0, 1.0))
		dirty = true
	if dirty:
		_pulse += delta
		queue_redraw()
	elif _glide_mode or not target_midis.is_empty():
		var prev_tick := int(floor(_pulse * 12.0))
		_pulse += delta
		if int(floor(_pulse * 12.0)) != prev_tick:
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

	var is_narrow := size.x < 520.0
	var left_pad := 42.0 if is_narrow else (52.0 if compact_mode else 62.0)
	var right_pad := 12.0 if is_narrow else (14.0 if compact_mode else 18.0)
	var top_pad := 26.0 if compact_mode else 34.0
	var bottom_pad := 10.0 if compact_mode else 26.0
	var plot := Rect2(
		left_pad,
		top_pad,
		maxf(80.0, size.x - left_pad - right_pad),
		maxf(56.0, size.y - top_pad - bottom_pad)
	)

	# Subtle pitch plot inner backdrop
	draw_rect(plot, Color("#1C2131"), true)

	# Horizontal pitch grid lines for natural notes in range (prioritize C octaves & target notes, never crowd top/bottom borders)
	var span_semi := maxf(1.0, _max_midi - _min_midi)
	var min_label_gap := 16.0 if compact_mode else 18.0
	var axis_fs := 12 if compact_mode else 13
	var last_lbl_y := 99999.0
	for m in range(int(ceil(_min_midi)), int(floor(_max_midi)) + 1):
		if MusicTheory.is_black_key(m):
			continue
		var y := _midi_to_y(float(m), plot)
		var is_c := (posmod(m, 12) == 0)
		draw_line(
			Vector2(plot.position.x, y),
			Vector2(plot.end.x, y),
			Color(1.0, 1.0, 1.0, 0.18 if is_c else 0.08),
			1.4 if is_c else 1.0
		)
		if font == null:
			continue
		if y < plot.position.y + 8.0 or y > plot.end.y - 8.0:
			continue
		# Yield to an adjacent C note just 1 semitone above (e.g. let C4 show instead of B3)
		if not is_c and posmod(m + 1, 12) == 0 and float(m + 1) <= _max_midi:
			var next_y := _midi_to_y(float(m + 1), plot)
			if next_y >= plot.position.y + 8.0 and absf(y - next_y) < min_label_gap:
				continue
		if absf(y - last_lbl_y) >= min_label_gap:
			last_lbl_y = y
			var label := MusicTheory.midi_to_full_name(m)
			draw_string(
				font,
				Vector2(6.0 if is_narrow else 8.0, y + 4.5),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				left_pad - (8.0 if is_narrow else 12.0),
				axis_fs,
				Color("#D5E0F5") if is_c else Color("#9AAAD0")
			)

	var active_target_midi: int = -1
	var active_target_y: float = -1.0
	var dot_x: float = plot.position.x + plot.size.x * (0.74 if is_narrow else 0.78)
	var curve_line_w := 3.6 if compact_mode else 4.2
	var curve_glow_w := 8.5 if compact_mode else 10.0

	if _glide_mode:
		var curve_pad_x: float = maxf(26.0, plot.size.x * 0.11)
		var curve_x0: float = plot.position.x + curve_pad_x
		var curve_x1: float = plot.end.x - curve_pad_x
		_draw_glide_curve(plot, curve_x0, curve_x1, font, is_narrow)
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
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.28 * fade), curve_glow_w, true)
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.94 * fade), curve_line_w, true)
	else:
		# Draw target note bars (sequential steps across plot width)
		if not free_tuner_mode and not target_midis.is_empty():
			var seg_w := plot.size.x / float(target_midis.size())
			var bar_h := clampf(plot.size.y / maxf(6.0, span_semi) * 1.45, 22.0 if compact_mode else 28.0, 28.0 if compact_mode else 34.0)
			for i in range(target_midis.size()):
				var tm := target_midis[i]
				var ty := _midi_to_y(float(tm), plot)
				var bx := plot.position.x + float(i) * seg_w + (3.0 if is_narrow else 5.0)
				var bw := maxf(24.0, seg_w - (6.0 if is_narrow else 10.0))
				var bar_rect := Rect2(bx, ty - bar_h * 0.5, bw, bar_h)

				var bar_col := Color("#4D5C82")
				if i < current_step:
					bar_col = UITheme.GREEN
				elif i == current_step and not _completed:
					bar_col = UITheme.PURPLE.lightened(0.08 * sin(_pulse * 6.0))
					active_target_midi = tm
					active_target_y = ty

				draw_rect(bar_rect, Color(bar_col.r, bar_col.g, bar_col.b, 0.38), true)
				draw_rect(bar_rect, bar_col, false, 2.4)

				# Fill progress inside active bar
				if i == current_step and not _completed and hold_progress > 0.0:
					var fill_w := bw * clampf(hold_progress / hold_required, 0.0, 1.0)
					draw_rect(Rect2(bx, ty - bar_h * 0.5, fill_w, bar_h), Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.68), true)

				if font != null:
					var lbl_fs: int = 13 if compact_mode else 15
					var full_nm: String = MusicTheory.midi_to_full_name(tm)
					var solf_nm: String = MusicTheory.midi_to_solfege(tm)
					var cand_full := "%s (%s)" % [full_nm, solf_nm]
					var cand_med := "%s %s" % [full_nm, solf_nm]
					var max_lbl_w := maxf(14.0, bw - 10.0)
					var note_lbl := full_nm
					if font.get_string_size(cand_full, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs).x <= max_lbl_w:
						note_lbl = cand_full
					elif font.get_string_size(cand_med, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs).x <= max_lbl_w:
						note_lbl = cand_med
					elif font.get_string_size(full_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs).x <= max_lbl_w:
						note_lbl = full_nm
					else:
						note_lbl = MusicTheory.midi_to_note_name(tm)
					var center_lbl := bw < 76.0
					var lbl_align := HORIZONTAL_ALIGNMENT_CENTER if center_lbl else HORIZONTAL_ALIGNMENT_LEFT
					var lbl_x := bx if center_lbl else (bx + 7.0)
					var lbl_w := bw if center_lbl else maxf(12.0, bw - 10.0)
					draw_string(font, Vector2(lbl_x, ty + (4.5 if compact_mode else 5.5)), note_lbl, lbl_align, lbl_w, lbl_fs, Color.WHITE)

		var trail_span_x := maxf(40.0, dot_x - plot.position.x)
		var step_dx := trail_span_x / float(MAX_TRAIL - 1)

		# Subtle vertical "NOW" voice anchor line
		draw_line(Vector2(dot_x, plot.position.y), Vector2(dot_x, plot.end.y), Color(1.0, 1.0, 1.0, 0.16), 1.6)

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
				var glow_col := Color(seg_col.r, seg_col.g, seg_col.b, 0.28 * fade)
				var core_col := Color(seg_col.r, seg_col.g, seg_col.b, 0.96 * fade)
				draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(x2, y2), glow_col, curve_glow_w, true)
				draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(x2, y2), core_col, curve_line_w, true)

	# Live Voice Dot + Horizontal Voice-Level Guide Line + Directional Arrow
	var detected := bool(_live_info.get("detected", false))
	var rms := float(_live_info.get("rms", 0.0))
	var status_text := "Sing into mic — follow the dot!" if is_narrow else "Sing into your mic — follow the live pitch line & dot!"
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
				Color(v_col.r, v_col.g, v_col.b, 0.34 * a_val),
				1.8
			)
			dash_x += 13.0

		# Vertical tether + directional arrow toward active target bar when off-pitch
		if active_target_midi >= 0 and not _last_on_target and absf(buddy_y - active_target_y) > 10.0:
			draw_line(
				Vector2(dot_x, buddy_y),
				Vector2(dot_x, active_target_y),
				Color(v_col.r, v_col.g, v_col.b, 0.45 * a_val),
				2.4,
				true
			)
			var arrow_dir := -1.0 if active_target_y < buddy_y else 1.0
			var tip_y := buddy_y + arrow_dir * (16.0 if compact_mode else 21.0)
			var tri := PackedVector2Array([
				Vector2(dot_x, tip_y + arrow_dir * 7.0),
				Vector2(dot_x - 6.0, tip_y),
				Vector2(dot_x + 6.0, tip_y),
			])
			draw_colored_polygon(tri, Color(v_col.r, v_col.g, v_col.b, 0.92 * a_val))

		# Luminous Live Voice Dot (outer pulse halo + bold 12px core + crisp white center)
		var dot_r := 9.0 if compact_mode else 12.0
		var halo_r := dot_r + 6.5 + 2.0 * sin(_pulse * 8.0)
		draw_circle(Vector2(dot_x, buddy_y), halo_r, Color(v_col.r, v_col.g, v_col.b, 0.30 * a_val))
		draw_circle(Vector2(dot_x, buddy_y), dot_r, Color(v_col.r, v_col.g, v_col.b, 0.98 * a_val))
		draw_circle(Vector2(dot_x, buddy_y), dot_r * 0.44, Color(1.0, 1.0, 1.0, 0.98 * a_val))

		# Floating live pitch pill beside the Voice Dot with crisp rounded dark-pill backing!
		if font != null and not _last_note_label.is_empty():
			var dir_sym := ""
			if active_target_midi >= 0 and not _last_on_target:
				dir_sym = " ▲" if _last_voice_dir < 0 else " ▼"
			elif _last_on_target:
				dir_sym = " ✓"
			var tag_txt := _last_note_label + dir_sym
			var tag_fs := 12 if compact_mode else 14
			var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x + 16.0, 44.0, 98.0)
			var tag_h := 22.0 if compact_mode else 26.0
			var tag_x := dot_x + dot_r + 8.0
			if tag_x + tag_w > plot.end.x - 3.0:
				tag_x = maxf(plot.position.x + 3.0, dot_x - dot_r - tag_w - 8.0)
			var tag_y := clampf(buddy_y - tag_h * 0.5, plot.position.y + 3.0, plot.end.y - tag_h - 3.0)
			_draw_rounded_pill(
				Rect2(tag_x, tag_y, tag_w, tag_h),
				tag_h * 0.5,
				Color(0.09, 0.12, 0.20, 0.92 * a_val),
				Color(v_col.r, v_col.g, v_col.b, 0.90 * a_val),
				1.8
			)
			draw_string(font, Vector2(tag_x, tag_y + (15.5 if compact_mode else 18.0)), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w, tag_fs, Color(1.0, 1.0, 1.0, a_val))

	if _glide_mode:
		var s_name := MusicTheory.midi_to_full_name(_glide_start_midi)
		var p_name := MusicTheory.midi_to_full_name(_glide_peak_midi)
		var e_name := MusicTheory.midi_to_full_name(_glide_end_midi)
		if _completed:
			status_text = ("Siren Done! %s → %s → %s" if is_narrow else "SMOOTH SIREN! Full glide (%s → %s → %s) nailed!") % [s_name, p_name, e_name]
			status_col = COL_VOICE_LOCK
		elif _glide_stage == 0:
			status_text = ("Glide 1/3: Start %s" if is_narrow else "Siren 1/3: Hum Start %s (%s) to light the curve!") % (
				[s_name] if is_narrow else [s_name, MusicTheory.midi_to_solfege(_glide_start_midi)]
			)
			status_col = COL_GLIDE_GOLD
		elif _glide_stage == 1:
			var up_lbl := "▲" if _glide_peak_midi >= _glide_start_midi else "▼"
			var up_word := "UP ▲" if _glide_peak_midi >= _glide_start_midi else "DOWN ▼"
			status_text = ("Glide 2/3: Peak %s %s" % [p_name, up_lbl]) if is_narrow else (
				"Siren 2/3: Glide smoothly %s to Peak %s (%s)!" % [up_word, p_name, MusicTheory.midi_to_solfege(_glide_peak_midi)]
			)
			status_col = COL_VOICE_FREE
		else:
			status_text = ("Glide 3/3: Home %s" % e_name) if is_narrow else (
				"Siren 3/3: Float smoothly back Home to %s (%s)!" % [e_name, MusicTheory.midi_to_solfege(_glide_end_midi)]
			)
			status_col = COL_VOICE_LOCK
	elif detected:
		if not free_tuner_mode and not _completed and current_step < target_midis.size():
			var target := target_midis[current_step]
			if _last_on_target:
				status_text = "SPOT ON! Hold %s (%s)" % [MusicTheory.midi_to_full_name(target), MusicTheory.midi_to_solfege(target)]
				status_col = COL_VOICE_LOCK
			elif _last_voice_dir < 0:
				status_text = ("%s — Sing UP ▲ %s" if is_narrow else "Hearing %s — glide HIGHER ▲ toward %s") % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_LOW
			else:
				status_text = ("%s — Sing DOWN ▼ %s" if is_narrow else "Hearing %s — glide LOWER ▼ toward %s") % [_last_note_label, MusicTheory.midi_to_full_name(target)]
				status_col = COL_VOICE_HIGH
		else:
			status_text = ("Voice: %s (%+dc)" if is_narrow else "Voice: %s (%+d cents) — watch the line rise & fall!") % [_last_note_label, int(round(_last_cents))]
			status_col = COL_VOICE_FREE
	elif active_target_midi >= 0:
		status_text = ("Sing %s (%s)" if is_narrow else "Target: %s (%s) — sing to move the live pitch dot!") % [
			MusicTheory.midi_to_full_name(active_target_midi),
			MusicTheory.midi_to_solfege(active_target_midi),
		]
		status_col = Color("#F3D78B")

	if _completed and not _glide_mode:
		status_text = "Pitch Nailed! Awesome!" if is_narrow else "AWESOME SINGING! Pitch nailed!"
		status_col = COL_VOICE_LOCK

	# Live Vocal Coach hint pill: bottom-right strip (beside MIC meter) or header-right in compact mode
	var hint_reserved_w: float = 0.0
	if font != null and not _coach_hint.is_empty():
		var hint_fs: int = 11 if compact_mode else 12
		var hint_h: float = 17.0 if compact_mode else 18.0
		var hint_max_w: float
		if compact_mode:
			hint_max_w = minf(170.0, size.x * 0.42)
		else:
			var meter_end: float = left_pad + minf(160.0 if is_narrow else 180.0, size.x * 0.45)
			hint_max_w = size.x - right_pad - meter_end - 10.0
		if hint_max_w >= 56.0:
			var hint_txt: String = _fit_text(font, _coach_hint, hint_fs, hint_max_w - 14.0)
			var hint_w: float = minf(hint_max_w, font.get_string_size(hint_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_fs).x + 14.0)
			var hint_x: float = size.x - right_pad - hint_w
			var hint_y: float = (5.0 if compact_mode else size.y - hint_h - 4.0)
			_draw_rounded_pill(
				Rect2(hint_x, hint_y, hint_w, hint_h),
				hint_h * 0.5,
				Color(0.09, 0.12, 0.20, 0.90),
				Color(_coach_hint_col.r, _coach_hint_col.g, _coach_hint_col.b, 0.70),
				1.2
			)
			draw_string(font, Vector2(hint_x, hint_y + hint_h * 0.5 + float(hint_fs) * 0.36), hint_txt, HORIZONTAL_ALIGNMENT_CENTER, hint_w, hint_fs, _coach_hint_col)
			if compact_mode:
				hint_reserved_w = hint_w + 8.0

	# Top status header (15px bold on mobile & desktop, cleanly fitted so it never clips)
	if font != null:
		var header_fs := 13 if compact_mode else 15
		var header_max_w := maxf(60.0, size.x - 24.0 - hint_reserved_w)
		var fitted_hdr := _fit_text(font, status_text, header_fs, header_max_w)
		draw_string(
			font,
			Vector2(12.0, 18.5 if compact_mode else 22.5),
			fitted_hdr,
			HORIZONTAL_ALIGNMENT_LEFT,
			header_max_w,
			header_fs,
			status_col
		)

	# Bottom mic level bar (hidden in compact mode to maximize pitch contour height)
	if not compact_mode:
		var meter_w := minf(160.0 if is_narrow else 180.0, size.x * 0.45)
		var meter_y := size.y - 14.0
		var meter_rect := Rect2(left_pad, meter_y, meter_w, 7.0)
		draw_rect(meter_rect, Color("#303A58"), true)
		var level := clampf(rms * 6.5, 0.0, 1.0)
		draw_rect(Rect2(meter_rect.position, Vector2(meter_w * level, meter_rect.size.y)), UITheme.GREEN if level > 0.08 else UITheme.BLUE, true)
		if font != null:
			draw_string(font, Vector2(8.0 if is_narrow else 12.0, meter_y + 6.5), "MIC", HORIZONTAL_ALIGNMENT_LEFT, 36.0, 11, Color("#9AA8C7"))


func _draw_glide_curve(plot: Rect2, x0: float, x1: float, font: Font, is_narrow: bool) -> void:
	const SEGMENTS := 48
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(SEGMENTS + 1)
	for i in range(SEGMENTS + 1):
		var u: float = float(i) / float(SEGMENTS)
		var px: float = lerpf(x0, x1, u)
		var py: float = _midi_to_y(_glide_midi_at(u), plot)
		pts[i] = Vector2(px, py)

	# Full glowing parabolic siren guide path (5.0px crisp glowing arc + soft outer aura)
	if pts.size() >= 2:
		draw_polyline(pts, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.24), 14.0, true)
		draw_polyline(pts, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.72), 5.0, true)

	# Traced live progress glow along the parabolic curve up to _glide_progress
	if _glide_progress > 0.005:
		var prog_col: Color = COL_GLIDE_GOLD if _completed else COL_VOICE_LOCK
		var max_seg: int = clampi(int(ceil(_glide_progress * float(SEGMENTS))), 1, SEGMENTS)
		var prog_pts := PackedVector2Array()
		for i in range(max_seg + 1):
			var u_val: float = minf(_glide_progress, float(i) / float(SEGMENTS))
			prog_pts.append(Vector2(lerpf(x0, x1, u_val), _midi_to_y(_glide_midi_at(u_val), plot)))
		if prog_pts.size() >= 2:
			draw_polyline(prog_pts, Color(prog_col.r, prog_col.g, prog_col.b, 0.34), 15.0, true)
			draw_polyline(prog_pts, Color(prog_col.r, prog_col.g, prog_col.b, 0.98), 5.4, true)

	# 3 Milestone Rings: Start (u=0.0) -> Peak (u=0.5) -> Home (u=1.0)
	var milestones: Array[Dictionary] = [
		{"u": 0.0, "midi": _glide_start_midi, "tag": "Start"},
		{"u": 0.5, "midi": _glide_peak_midi, "tag": "Peak"},
		{"u": 1.0, "midi": _glide_end_midi, "tag": "Home" if _glide_end_midi == _glide_start_midi else "End"},
	]
	var ring_r: float = 11.0 if compact_mode else 15.0
	var upward_arch: bool = _glide_peak_midi >= _glide_start_midi
	for idx in range(milestones.size()):
		var ms: Dictionary = milestones[idx]
		var mu: float = float(ms["u"])
		var mm: int = int(ms["midi"])
		var pos := Vector2(lerpf(x0, x1, mu), _midi_to_y(float(mm), plot))
		var is_done: bool = idx < _glide_stage
		var is_active: bool = (idx == _glide_stage) and not _completed

		if is_done:
			draw_circle(pos, ring_r + 6.0, Color(COL_VOICE_LOCK.r, COL_VOICE_LOCK.g, COL_VOICE_LOCK.b, 0.28))
			draw_circle(pos, ring_r, Color(COL_VOICE_LOCK.r, COL_VOICE_LOCK.g, COL_VOICE_LOCK.b, 0.94))
			draw_arc(pos, ring_r, 0.0, TAU, 28, Color.WHITE, 2.4, true)
		elif is_active:
			var pulse_r: float = ring_r + 5.5 + 2.5 * sin(_pulse * 7.0)
			draw_circle(pos, pulse_r, Color(COL_GLIDE_GOLD.r, COL_GLIDE_GOLD.g, COL_GLIDE_GOLD.b, 0.30))
			draw_circle(pos, ring_r, Color(0.14, 0.17, 0.27, 0.94))
			draw_arc(pos, ring_r, 0.0, TAU, 28, COL_GLIDE_GOLD, 3.2, true)
		else:
			draw_circle(pos, ring_r, Color(0.14, 0.17, 0.27, 0.88))
			draw_arc(pos, ring_r, 0.0, TAU, 28, Color(COL_GLIDE_PATH.r, COL_GLIDE_PATH.g, COL_GLIDE_PATH.b, 0.90), 2.6, true)

		if font != null:
			var note_nm: String = MusicTheory.midi_to_full_name(mm)
			var m_lbl: String = note_nm if is_narrow else ("%s %s" % [str(ms["tag"]), note_nm])
			var fs: int = 12 if compact_mode else 14
			var pill_h: float = 20.0 if compact_mode else 23.0
			var lw: float = font.get_string_size(m_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14.0
			var lx: float = clampf(pos.x - lw * 0.5, plot.position.x + 3.0, plot.end.x - lw - 3.0)

			# Place Peak outside the arch crest and Start/Home outside the arch feet so labels never collide with the curve
			var prefer_above: bool = (idx == 1) if upward_arch else (idx != 1)
			var pill_y: float
			if prefer_above:
				pill_y = pos.y - ring_r - pill_h - 4.0
				if pill_y < plot.position.y + 2.0:
					pill_y = minf(plot.end.y - pill_h - 2.0, pos.y + ring_r + 5.0)
			else:
				pill_y = pos.y + ring_r + 5.0
				if pill_y + pill_h > plot.end.y - 2.0:
					pill_y = maxf(plot.position.y + 2.0, pos.y - ring_r - pill_h - 4.0)

			var lbl_col: Color = COL_VOICE_LOCK if is_done else (COL_GLIDE_GOLD if is_active else Color("#E4ECFA"))
			_draw_rounded_pill(
				Rect2(lx, pill_y, lw, pill_h),
				pill_h * 0.5,
				Color(0.09, 0.12, 0.20, 0.86),
				Color(lbl_col.r, lbl_col.g, lbl_col.b, 0.50),
				1.2
			)
			draw_string(font, Vector2(lx, pill_y + (14.5 if compact_mode else 16.5)), m_lbl, HORIZONTAL_ALIGNMENT_CENTER, lw, fs, lbl_col)


func _draw_rounded_pill(rect: Rect2, radius: float, fill_col: Color, border_col: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> void:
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
		draw_colored_polygon(pts, fill_col)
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
