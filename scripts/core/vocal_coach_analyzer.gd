class_name VocalCoachAnalyzer
extends RefCounted

# Pure-GDScript real-time vocal contour diagnostics (Singing flagship coach).
#
# Feed it one pitch frame at a time while the learner sings a phrase / karaoke chart / mic test:
#   analyzer.feed_sample(target_midi, sung_midi_float, cents_err, rms, dt)
# and it segments the stream into target-note "holds", then measures real vocal pedagogy issues:
#   - Onset Scoop      : note entry starts > 30c flat and rises toward the target within 0.25s
#   - Sustain Drift    : avg cents change between 1st and 2nd half of notes held >= 0.5s
#   - Leap Overshoot   : on intervals >= 4 semitones, flying > 30c past the target before settling
#   - Steadiness       : share of voiced frames within +-25c, average absolute cents error
# summarize() turns the stats into ONE friendly, prioritized badge + tip for the learner.
#
# Static helpers:
#   compute_optimal_transpose(song_midis, range_low, range_high) -> int  (Karaoke "Key: Auto")
#   play_tonal_anchor(root_midi)                                     (1s Do-Mi-Sol-Do ear anchor)

const ONSET_WINDOW_SEC := 0.25
const SCOOP_CENTS := 30.0
const SCOOP_RISE_CENTS := 15.0
const OVERSHOOT_CENTS := 30.0
const OVERSHOOT_WINDOW_SEC := 0.45
const SETTLE_CENTS := 35.0
const LEAP_SEMITONES := 4
const SUSTAIN_MIN_SEC := 0.5
const DRIFT_SKIP_ONSET_SEC := 0.12
const STEADY_CENTS := 25.0
const WRONG_NOTE_CENTS := 350.0 # beyond this the frame is a different note (or octave error), not intonation
const MIN_VALID_SAMPLES := 8
const DRIFT_ISSUE_CENTS := 12.0
const FREE_HOLD_SEMITONES := 0.6
const FREE_SILENCE_BREAK_SEC := 0.3
const LIVE_WINDOW := 24

const COL_GOOD := Color("#6EEB83")
const COL_FLAT := Color("#7CE8FF")
const COL_SHARP := Color("#FFB86C")
const COL_GOLD := Color("#F6CE73")

# --- Aggregate statistics ---
var sample_count: int = 0
var steady_count: int = 0
var sum_abs_cents: float = 0.0
var sum_signed_cents: float = 0.0
var scoop_count: int = 0
var overshoot_count: int = 0
var leap_count: int = 0
var note_count: int = 0
var drift_note_count: int = 0
var drift_sum_cents: float = 0.0
var total_voiced_sec: float = 0.0

# --- Current segment state ---
var _seg_target: int = -1
var _seg_key: int = -1
var _seg_prev_target: int = -1
var _seg_time: float = 0.0
var _seg_silence: float = 0.0
var _seg_samples: Array[Dictionary] = [] # [{t: float, c: float}]
var _last_finished_target: int = -1

# --- Live hint state ---
var _recent: Array[float] = [] # signed cents of recent voiced frames
var _last_event: String = "" # "scoop" | "overshoot" | "flat_drift" | "sharp_drift"
var _last_event_age: float = 99.0
var _free_target: int = -1


func reset() -> void:
	sample_count = 0
	steady_count = 0
	sum_abs_cents = 0.0
	sum_signed_cents = 0.0
	scoop_count = 0
	overshoot_count = 0
	leap_count = 0
	note_count = 0
	drift_note_count = 0
	drift_sum_cents = 0.0
	total_voiced_sec = 0.0
	_seg_target = -1
	_seg_key = -1
	_seg_prev_target = -1
	_seg_time = 0.0
	_seg_silence = 0.0
	_seg_samples.clear()
	_last_finished_target = -1
	_recent.clear()
	_last_event = ""
	_last_event_age = 99.0
	_free_target = -1


# Feeds one pitch frame.
# - target_midi < 0 means "no target right now" (rest / between phrases) and closes the current note.
# - sung_midi_float < 0 (or rms below the silence gate) marks an unvoiced frame.
# - segment_key (optional) distinguishes consecutive repeated notes of the same pitch (e.g. karaoke event index).
func feed_sample(target_midi: int, sung_midi_float: float, cents_err: float, rms: float, dt: float, segment_key: int = -1) -> void:
	var step: float = clampf(dt, 0.0, 0.25)
	_last_event_age += step
	if target_midi < 0:
		_finish_segment()
		_seg_target = -1
		_seg_key = -1
		return
	if target_midi != _seg_target or segment_key != _seg_key:
		_finish_segment()
		_seg_prev_target = _seg_target if _seg_target >= 0 else _last_finished_target
		_seg_target = target_midi
		_seg_key = segment_key
		_seg_time = 0.0
		_seg_silence = 0.0
		_seg_samples.clear()

	_seg_time += step
	var voiced: bool = sung_midi_float > 0.0 and (rms < 0.0 or rms >= 0.003)
	if not voiced:
		_seg_silence += step
		return
	_seg_silence = 0.0
	var c: float = cents_err
	if absf(c) > WRONG_NOTE_CENTS:
		return
	sample_count += 1
	total_voiced_sec += step
	sum_abs_cents += absf(c)
	sum_signed_cents += c
	if absf(c) <= STEADY_CENTS:
		steady_count += 1
	_seg_samples.append({"t": _seg_time, "c": c})
	_recent.append(c)
	if _recent.size() > LIVE_WINDOW:
		_recent.remove_at(0)


# Free-tuner variant (no target): holds the nearest note with hysteresis so a held note
# that wobbles around +-50c stays ONE segment, and silence > 0.3s starts a fresh onset.
func feed_free_sample(sung_midi_float: float, rms: float, dt: float) -> void:
	var voiced: bool = sung_midi_float > 0.0 and (rms < 0.0 or rms >= 0.003)
	if not voiced:
		if _seg_target >= 0:
			feed_sample(_seg_target, -1.0, 0.0, rms, dt, _seg_key)
			if _seg_silence >= FREE_SILENCE_BREAK_SEC:
				feed_sample(-1, -1.0, 0.0, rms, 0.0)
				_free_target = -1
		return
	if _free_target < 0 or absf(sung_midi_float - float(_free_target)) > FREE_HOLD_SEMITONES:
		_free_target = int(round(sung_midi_float))
	var cents: float = (sung_midi_float - float(_free_target)) * 100.0
	feed_sample(_free_target, sung_midi_float, cents, rms, dt)


# Closes the active note so its scoop / drift / overshoot get counted (call at the end of a run).
func flush() -> void:
	_finish_segment()
	_seg_target = -1
	_seg_key = -1


func _finish_segment() -> void:
	if _seg_target < 0:
		return
	var samples: Array[Dictionary] = _seg_samples
	var tgt: int = _seg_target
	var prev: int = _seg_prev_target
	_seg_samples = []
	_last_finished_target = tgt
	if samples.size() < 2:
		return
	note_count += 1

	var t0: float = float(samples[0]["t"])
	var t_end: float = float(samples[samples.size() - 1]["t"])
	var c0: float = float(samples[0]["c"])
	var interval: int = (tgt - prev) if prev >= 0 else 0
	var is_leap: bool = absi(interval) >= LEAP_SEMITONES

	# Settled pitch = mean of the final 40% of the note
	var tail_start: int = int(floor(float(samples.size()) * 0.6))
	tail_start = clampi(tail_start, 1, samples.size() - 1)
	var tail_sum: float = 0.0
	for i in range(tail_start, samples.size()):
		tail_sum += float(samples[i]["c"])
	var tail_mean: float = tail_sum / float(samples.size() - tail_start)

	# --- Leap Overshoot ---
	var overshot: bool = false
	if is_leap:
		leap_count += 1
		var dir: float = 1.0 if interval > 0 else -1.0
		var peak_past: float = 0.0
		var peak_idx: int = -1
		for i in range(samples.size()):
			var s: Dictionary = samples[i]
			if float(s["t"]) - t0 > OVERSHOOT_WINDOW_SEC:
				break
			var past: float = float(s["c"]) * dir
			if past > peak_past:
				peak_past = past
				peak_idx = i
		if peak_past > OVERSHOOT_CENTS and peak_idx >= 0 and peak_idx < samples.size() - 1 and absf(tail_mean) <= SETTLE_CENTS:
			overshot = true
			overshoot_count += 1
			_mark_event("overshoot")

	# --- Onset Scoop (from below, rising toward target within the first 0.25s) ---
	if not overshot and c0 < -SCOOP_CENTS:
		var best_rise: float = c0
		for s in samples:
			if float(s["t"]) - t0 > ONSET_WINDOW_SEC:
				break
			best_rise = maxf(best_rise, float(s["c"]))
		if best_rise - c0 >= SCOOP_RISE_CENTS and tail_mean > c0 + SCOOP_RISE_CENTS:
			scoop_count += 1
			_mark_event("scoop")

	# --- Sustain Pitch Drift (notes held >= 0.5s) ---
	if t_end - t0 >= SUSTAIN_MIN_SEC:
		var body_t0: float = t0 + DRIFT_SKIP_ONSET_SEC
		var mid_t: float = body_t0 + (t_end - body_t0) * 0.5
		var a_sum: float = 0.0
		var a_n: int = 0
		var b_sum: float = 0.0
		var b_n: int = 0
		for s in samples:
			var st: float = float(s["t"])
			if st < body_t0:
				continue
			if st < mid_t:
				a_sum += float(s["c"])
				a_n += 1
			else:
				b_sum += float(s["c"])
				b_n += 1
		if a_n >= 2 and b_n >= 2:
			var drift: float = b_sum / float(b_n) - a_sum / float(a_n)
			drift_sum_cents += drift
			drift_note_count += 1
			if drift <= -DRIFT_ISSUE_CENTS * 1.5:
				_mark_event("flat_drift")
			elif drift >= DRIFT_ISSUE_CENTS * 1.5:
				_mark_event("sharp_drift")


func _mark_event(ev: String) -> void:
	_last_event = ev
	_last_event_age = 0.0


func get_drift_cents() -> float:
	return drift_sum_cents / float(drift_note_count) if drift_note_count > 0 else 0.0


func get_avg_abs_cents() -> float:
	return sum_abs_cents / float(sample_count) if sample_count > 0 else 0.0


func get_steady_ratio() -> float:
	return float(steady_count) / float(sample_count) if sample_count > 0 else 0.0


func summarize() -> Dictionary:
	var valid: bool = sample_count >= MIN_VALID_SAMPLES
	var avg_abs: float = get_avg_abs_cents()
	var drift: float = get_drift_cents()
	var steady: float = get_steady_ratio()
	var issue: String = "steady"
	var badge: String = "Rock-Steady Pitch"
	var tip: String = ""

	if not valid:
		tip = "Sing a few longer notes so your vocal coach can listen in!"
		badge = "Keep Singing"
	else:
		var notes_f: float = maxf(1.0, float(note_count))
		var scoop_ratio: float = float(scoop_count) / notes_f
		var overshoot_ratio: float = float(overshoot_count) / maxf(1.0, float(leap_count))
		if avg_abs > 60.0:
			issue = "wide_pitch"
		elif drift_note_count >= 1 and drift <= -DRIFT_ISSUE_CENTS:
			issue = "flat_drift"
		elif drift_note_count >= 1 and drift >= DRIFT_ISSUE_CENTS:
			issue = "sharp_drift"
		elif scoop_count >= 2 and scoop_ratio >= 0.25:
			issue = "onset_scoop"
		elif overshoot_count >= 1 and overshoot_ratio >= 0.34:
			issue = "overshoot"
		elif avg_abs > 32.0 or steady < 0.45:
			issue = "wide_pitch"
		elif scoop_count >= 1 and scoop_ratio >= 0.5:
			issue = "onset_scoop"

		match issue:
			"flat_drift":
				badge = "Breath Support"
				tip = "Long notes drifted %dc flat — steady belly breath on holds!" % int(round(absf(drift)))
			"sharp_drift":
				badge = "Relaxed Holds"
				tip = "Long notes crept %dc sharp — relax your throat and keep the air easy on holds!" % int(round(absf(drift)))
			"onset_scoop":
				badge = "Clean Onsets"
				tip = "Scooped up into %d note%s — hear the pitch first, then land right on top of it!" % [scoop_count, "" if scoop_count == 1 else "s"]
			"overshoot":
				badge = "Leap Accuracy"
				tip = "Overshot %d of %d big leap%s — aim for the center and lighten up before jumping!" % [overshoot_count, leap_count, "" if leap_count == 1 else "s"]
			"wide_pitch":
				badge = "Pitch Focus"
				tip = "Pitch wandered about %dc off center — hum the note softly first, then match it!" % int(round(avg_abs))
			_:
				badge = "Rock-Steady Pitch"
				tip = "Rock-steady pitch! %d%% of your singing sat right in the center — lovely breath control!" % int(round(steady * 100.0))

	return {
		"valid": valid,
		"issue": issue,
		"badge": badge,
		"tip": tip,
		"avg_abs_cents": avg_abs,
		"drift_cents": drift,
		"scoop_count": scoop_count,
		"overshoot_count": overshoot_count,
		"leap_count": leap_count,
		"note_count": note_count,
		"steady_ratio": steady,
		"sample_count": sample_count,
	}


# Short live badge for the dark pitch lane corner: {"badge": String, "color": Color} ("" when nothing to say).
func get_live_hint() -> Dictionary:
	if _last_event_age < 1.6:
		match _last_event:
			"scoop":
				return {"badge": "SCOOPED IN ▲", "color": COL_FLAT}
			"overshoot":
				return {"badge": "OVERSHOT LEAP", "color": COL_SHARP}
			"flat_drift":
				return {"badge": "SAGGING FLAT", "color": COL_FLAT}
			"sharp_drift":
				return {"badge": "CREEPING SHARP", "color": COL_SHARP}
	if _recent.size() < 6:
		return {"badge": "", "color": COL_GOOD}
	var s: float = 0.0
	var a: float = 0.0
	for c in _recent:
		s += c
		a += absf(c)
	var mean: float = s / float(_recent.size())
	var mean_abs: float = a / float(_recent.size())
	var var_sum: float = 0.0
	for c2 in _recent:
		var_sum += (c2 - mean) * (c2 - mean)
	var std: float = sqrt(var_sum / float(_recent.size()))
	if mean_abs <= 18.0 and std <= 15.0:
		return {"badge": "STEADY ✓", "color": COL_GOOD}
	if mean <= -25.0:
		return {"badge": "BIT FLAT ▲", "color": COL_FLAT}
	if mean >= 25.0:
		return {"badge": "BIT SHARP ▼", "color": COL_SHARP}
	if std > 22.0:
		return {"badge": "WOBBLY TONE", "color": COL_GOLD}
	return {"badge": "ALMOST THERE", "color": COL_GOLD}


# ==============================================================================
# STATIC HELPERS
# ==============================================================================

# Finds the semitone shift in [-7, +7] that places the maximum number of melody notes inside
# [range_low, range_high]. Ties prefer the smallest |shift| (0 when the song already fits),
# then the shift whose melody center sits closest to the middle of the singer's range.
static func compute_optimal_transpose(song_midis: Array, range_low: int, range_high: int) -> int:
	if song_midis.is_empty():
		return 0
	var lo: int = mini(range_low, range_high)
	var hi: int = maxi(range_low, range_high)
	var notes: Array[int] = []
	var sum_m: float = 0.0
	for raw_m in song_midis:
		var m: int = int(raw_m)
		if m <= 0:
			continue
		notes.append(m)
		sum_m += float(m)
	if notes.is_empty():
		return 0
	var song_center: float = sum_m / float(notes.size())
	var range_center: float = 0.5 * float(lo + hi)

	var best_shift: int = 0
	var best_count: int = -1
	var best_abs: int = 99
	var best_center_err: float = 9999.0
	for shift in range(-7, 8):
		var cnt: int = 0
		for m2 in notes:
			var sm: int = m2 + shift
			if sm >= lo and sm <= hi:
				cnt += 1
		var abs_s: int = absi(shift)
		var center_err: float = absf(song_center + float(shift) - range_center)
		var better: bool = false
		if cnt > best_count:
			better = true
		elif cnt == best_count:
			if abs_s < best_abs:
				better = true
			elif abs_s == best_abs and center_err < best_center_err - 0.001:
				better = true
		if better:
			best_shift = shift
			best_count = cnt
			best_abs = abs_s
			best_center_err = center_err
	return best_shift


# Do–Mi–Sol–high Do arpeggio in the home key (the notes played by play_tonal_anchor).
static func get_tonal_anchor_midis(root_midi: int) -> Array[int]:
	var r: int = clampi(root_midi, 36, 84)
	return [r, r + 4, r + 7, r + 12]


# Plays a clean ~1-second home-key anchor cadence (soft piano Do–Mi–Sol–Do) so the singer's ear
# locks onto the tonal center before singing.
static func play_tonal_anchor(root_midi: int, step_sec: float = 0.22, note_dur: float = 0.42) -> void:
	var notes: Array[int] = get_tonal_anchor_midis(root_midi)
	AudioEngine.play_melody(notes, step_sec, "piano", note_dur)
