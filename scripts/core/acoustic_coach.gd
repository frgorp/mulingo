class_name AcousticCoach
extends RefCounted

# Pure-GDScript real-time Acoustic Tone & Technique Coach.
# Extracts fast (< 1 ms) time-domain + Goertzel harmonic features from a mono PCM frame
# and evaluates gentle, kid-friendly instrument-specific technique advice.

const CLIP_THRESHOLD := 0.94
const SILENCE_RMS_GATE := 0.015

static var _hann_cache_size: int = 0
static var _hann_cache: PackedFloat32Array = PackedFloat32Array()


static func empty_features() -> Dictionary:
	return {
		"rms": 0.0,
		"peak": 0.0,
		"clip_ratio": 0.0,
		"zcr": 0.0,
		"noise_ratio": 0.0,
		"aperiodicity": 1.0,
		"h1": 0.0,
		"h2": 0.0,
		"h3": 0.0,
		"h4": 0.0,
		"harmonic_brightness": 0.0,
		"octave_ratio": 0.0,
		"valid": false,
	}


static func _get_hann_window(n: int) -> PackedFloat32Array:
	if _hann_cache_size == n and _hann_cache.size() == n:
		return _hann_cache
	_hann_cache = PackedFloat32Array()
	_hann_cache.resize(n)
	var denom: float = maxf(1.0, float(n - 1))
	for i in range(n):
		_hann_cache[i] = 0.5 - 0.5 * cos(TAU * float(i) / denom)
	_hann_cache_size = n
	return _hann_cache


static func analyze_frame(
	samples: PackedFloat32Array,
	sample_rate: float,
	yin_result: Dictionary
) -> Dictionary:
	var n: int = samples.size()
	if n < 2 or sample_rate <= 0.0:
		return empty_features()

	var detected: bool = bool(yin_result.get("detected", false))
	var f0: float = float(yin_result.get("frequency", 0.0)) if detected else 0.0
	var confidence: float = clampf(float(yin_result.get("confidence", 0.0)), 0.0, 1.0) if detected else 0.0
	var aperiodicity: float = clampf(1.0 - confidence, 0.0, 1.0)

	var nyquist_limit: float = sample_rate * 0.48
	var run_harmonics: bool = detected and f0 > 60.0 and f0 < nyquist_limit
	var use_h2: bool = run_harmonics and (f0 * 2.0) < nyquist_limit
	var use_h3: bool = run_harmonics and (f0 * 3.0) < nyquist_limit
	var use_h4: bool = run_harmonics and (f0 * 4.0) < nyquist_limit

	var c1: float = 2.0 * cos(TAU * f0 / sample_rate) if run_harmonics else 0.0
	var c2: float = 2.0 * cos(TAU * (f0 * 2.0) / sample_rate) if use_h2 else 0.0
	var c3: float = 2.0 * cos(TAU * (f0 * 3.0) / sample_rate) if use_h3 else 0.0
	var c4: float = 2.0 * cos(TAU * (f0 * 4.0) / sample_rate) if use_h4 else 0.0

	var s1_1: float = 0.0
	var s2_1: float = 0.0
	var s1_2: float = 0.0
	var s2_2: float = 0.0
	var s1_3: float = 0.0
	var s2_3: float = 0.0
	var s1_4: float = 0.0
	var s2_4: float = 0.0

	var win: PackedFloat32Array = _get_hann_window(n) if run_harmonics else PackedFloat32Array()

	var sum_sq: float = 0.0
	var peak: float = 0.0
	var clip_count: int = 0
	var crossings: int = 0
	var prev_neg: bool = samples[0] < 0.0

	# Fast branch-free single-pass stats + fused exact 2048-sample Goertzel harmonic extraction
	if use_h4:
		for i in range(n):
			var s: float = samples[i]
			sum_sq += s * s
			var a: float = -s if s < 0.0 else s
			if a > peak:
				peak = a
			if a >= CLIP_THRESHOLD:
				clip_count += 1
			var cur_neg: bool = s < 0.0
			if cur_neg != prev_neg:
				crossings += 1
				prev_neg = cur_neg

			var ws: float = s * win[i]
			var t1: float = ws + c1 * s1_1 - s2_1
			s2_1 = s1_1
			s1_1 = t1
			var t2: float = ws + c2 * s1_2 - s2_2
			s2_2 = s1_2
			s1_2 = t2
			var t3: float = ws + c3 * s1_3 - s2_3
			s2_3 = s1_3
			s1_3 = t3
			var t4: float = ws + c4 * s1_4 - s2_4
			s2_4 = s1_4
			s1_4 = t4
	elif run_harmonics:
		for i in range(n):
			var s: float = samples[i]
			sum_sq += s * s
			var a: float = -s if s < 0.0 else s
			if a > peak:
				peak = a
			if a >= CLIP_THRESHOLD:
				clip_count += 1
			var cur_neg: bool = s < 0.0
			if cur_neg != prev_neg:
				crossings += 1
				prev_neg = cur_neg

			var ws: float = s * win[i]
			var t1: float = ws + c1 * s1_1 - s2_1
			s2_1 = s1_1
			s1_1 = t1
			if use_h2:
				var t2: float = ws + c2 * s1_2 - s2_2
				s2_2 = s1_2
				s1_2 = t2
			if use_h3:
				var t3: float = ws + c3 * s1_3 - s2_3
				s2_3 = s1_3
				s1_3 = t3
	else:
		for i in range(n):
			var s: float = samples[i]
			sum_sq += s * s
			var a: float = -s if s < 0.0 else s
			if a > peak:
				peak = a
			if a >= CLIP_THRESHOLD:
				clip_count += 1
			var cur_neg: bool = s < 0.0
			if cur_neg != prev_neg:
				crossings += 1
				prev_neg = cur_neg

	var inv_n: float = 1.0 / float(n)
	var rms: float = sqrt(sum_sq * inv_n)
	var clip_ratio: float = float(clip_count) * inv_n
	var zcr: float = float(crossings) * sample_rate / float(n - 1)

	var noise_ratio: float = 0.0
	if detected and f0 > 0.0:
		noise_ratio = zcr / maxf(1.0, 2.0 * f0)
	else:
		noise_ratio = zcr / 2000.0

	var h1: float = 0.0
	var h2: float = 0.0
	var h3: float = 0.0
	var h4: float = 0.0
	var harmonic_brightness: float = 0.0
	var octave_ratio: float = 0.0

	if run_harmonics:
		# Hann window coherent gain is 0.5, so 4.0 / N maps pure sine amplitude directly to ~A
		var scale: float = 4.0 * inv_n
		h1 = scale * sqrt(maxf(0.0, s1_1 * s1_1 + s2_1 * s2_1 - c1 * s1_1 * s2_1))
		if use_h2:
			h2 = scale * sqrt(maxf(0.0, s1_2 * s1_2 + s2_2 * s2_2 - c2 * s1_2 * s2_2))
		if use_h3:
			h3 = scale * sqrt(maxf(0.0, s1_3 * s1_3 + s2_3 * s2_3 - c3 * s1_3 * s2_3))
		if use_h4:
			h4 = scale * sqrt(maxf(0.0, s1_4 * s1_4 + s2_4 * s2_4 - c4 * s1_4 * s2_4))
		if h1 > 1e-5 or (h2 + h3 + h4) > 1e-5:
			var denom_h1: float = maxf(1e-6, h1)
			harmonic_brightness = (h2 + h3 + h4) / denom_h1
			octave_ratio = h2 / denom_h1

	return {
		"rms": rms,
		"peak": peak,
		"clip_ratio": clip_ratio,
		"zcr": zcr,
		"noise_ratio": noise_ratio,
		"aperiodicity": aperiodicity,
		"h1": h1,
		"h2": h2,
		"h3": h3,
		"h4": h4,
		"harmonic_brightness": harmonic_brightness,
		"octave_ratio": octave_ratio,
		"valid": true,
	}


static func is_strong_issue(advice: Dictionary) -> bool:
	return str(advice.get("severity", "good")) == "warn"


static func _make_result(
	issue: String,
	severity: String,
	badge: String,
	tip: String,
	color: Color
) -> Dictionary:
	return {
		"issue": issue,
		"severity": severity,
		"badge": badge,
		"tip": tip,
		"color": color,
	}


static func _compute_history_stats(history: Array) -> Dictionary:
	var pitch_vals: Array[float] = []
	var rms_vals: Array[float] = []
	for item in history:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var mf: float = float(d.get("midi_float", -1.0))
		if mf >= 0.0:
			pitch_vals.append(mf)
		var r: float = float(d.get("rms", 0.0))
		if r >= SILENCE_RMS_GATE:
			rms_vals.append(r)

	var pitch_std_cents: float = 0.0
	if pitch_vals.size() >= 4:
		var min_m: float = pitch_vals[0]
		var max_m: float = pitch_vals[0]
		var sum_m: float = 0.0
		for mv in pitch_vals:
			sum_m += mv
			if mv < min_m:
				min_m = mv
			if mv > max_m:
				max_m = mv
		# Ignore deliberate note changes (> 1.35 semitones span) so melodies don't false-trigger shakiness
		if (max_m - min_m) <= 1.35:
			var mean_m: float = sum_m / float(pitch_vals.size())
			var var_m: float = 0.0
			for mv in pitch_vals:
				var diff_c: float = (mv - mean_m) * 100.0
				var_m += diff_c * diff_c
			pitch_std_cents = sqrt(var_m / float(pitch_vals.size()))

	var rms_cv: float = 0.0
	if rms_vals.size() >= 4:
		var sum_r: float = 0.0
		for rv in rms_vals:
			sum_r += rv
		var mean_r: float = sum_r / float(rms_vals.size())
		if mean_r >= 0.03:
			var var_r: float = 0.0
			for rv in rms_vals:
				var dr: float = rv - mean_r
				var_r += dr * dr
			rms_cv = sqrt(var_r / float(rms_vals.size())) / maxf(0.02, mean_r)

	return {
		"pitch_count": pitch_vals.size(),
		"pitch_std_cents": pitch_std_cents,
		"rms_count": rms_vals.size(),
		"rms_cv": rms_cv,
	}


static func evaluate_technique(
	instrument_id: String,
	target_midi: int,
	pitch_info: Dictionary,
	history: Array = []
) -> Dictionary:
	var detected: bool = bool(pitch_info.get("detected", false))
	var midi_float: float = float(pitch_info.get("midi_float", -1.0)) if detected else -1.0

	# Extract acoustic features (supporting either "acoustic" or "tone_features", with safe healthy
	# defaults if a synthetic/minimal pitch_info dict without PCM features is supplied).
	var ac_raw: Variant = pitch_info.get("acoustic", null)
	if not (ac_raw is Dictionary) or (ac_raw as Dictionary).is_empty():
		ac_raw = pitch_info.get("tone_features", null)

	var has_acoustic: bool = ac_raw is Dictionary and bool((ac_raw as Dictionary).get("valid", not (ac_raw as Dictionary).is_empty()))
	var ac: Dictionary = (ac_raw as Dictionary) if has_acoustic else {}

	var rms: float = float(ac.get("rms", pitch_info.get("rms", 0.14 if detected else 0.0)))
	var clip_ratio: float = float(ac.get("clip_ratio", 0.0))
	var noise_ratio: float = float(ac.get("noise_ratio", 1.0))
	var aperiodicity: float = float(ac.get("aperiodicity", 1.0 - float(pitch_info.get("confidence", 0.96 if detected else 0.0))))
	var harmonic_brightness: float = float(ac.get("harmonic_brightness", 0.4))

	# Silence gate: no note detected and below ambient energy threshold
	if not detected and rms < SILENCE_RMS_GATE:
		return _make_result(
			"idle",
			"good",
			"READY",
			"Tone Coach Ready — listening for clear sound",
			UITheme.TEXT_MUTED
		)

	var cents: float = 0.0
	if detected and midi_float >= 0.0:
		if target_midi >= 0:
			cents = MusicTheory.signed_cents_error(midi_float, target_midi)
		else:
			cents = float(pitch_info.get("cents", 0.0))

	var hist_stats: Dictionary = _compute_history_stats(history)
	var pitch_std_cents: float = float(hist_stats["pitch_std_cents"])
	var rms_cv: float = float(hist_stats["rms_cv"])

	match instrument_id:
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			if rms >= 0.22 and (aperiodicity >= 0.18 or noise_ratio >= 2.2 or clip_ratio >= 0.015):
				return _make_result(
					"bow_too_hard",
					"warn",
					"LIGHTER BOW",
					"Pressing a bit hard — lighten your bow weight for a smooth, warm tone!",
					UITheme.RED
				)
			if rms >= SILENCE_RMS_GATE and rms < 0.045 and (noise_ratio >= 1.9 or aperiodicity >= 0.16):
				return _make_result(
					"bow_too_light",
					"hint",
					"SINK BOW",
					"A bit airy — sink gentle arm weight into the string!",
					UITheme.BLUE
				)
			if pitch_std_cents > 18.0 or rms_cv >= 0.32:
				return _make_result(
					"unsteady_bow",
					"hint",
					"STEADY BOW",
					"Keep a smooth, even bow speed from frog to tip!",
					UITheme.ORANGE
				)

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			if detected and target_midi >= 0 and midi_float >= 0.0 and absf(midi_float - float(target_midi + 12)) <= 1.2:
				return _make_result(
					"overblow_octave",
					"warn",
					"SOFTER AIR",
					"Blowing too hard (jumped an octave!) — relax and use a warmer, gentler airstream!",
					UITheme.ORANGE
				)
			if rms >= 0.24 or clip_ratio >= 0.015 or (detected and harmonic_brightness >= 1.45 and cents > 16.0):
				return _make_result(
					"blowing_too_hard",
					"warn",
					"GENTLER BREATH",
					"Blowing a bit too hard — soften your breath so the note stays warm and in tune!",
					UITheme.RED
				)
			if (noise_ratio >= 2.1 or aperiodicity >= 0.18) and rms >= SILENCE_RMS_GATE and rms < 0.16:
				return _make_result(
					"breathy_air",
					"hint",
					"FOCUS AIR",
					"A bit breathy — aim a narrow, steady airstream across the blow hole!",
					UITheme.BLUE
				)

		MusicTheory.INSTRUMENT_TRUMPET:
			if detected and target_midi >= 0 and midi_float >= 0.0:
				var semi_above: float = midi_float - float(target_midi)
				if semi_above >= 4.2 and semi_above <= 13.5:
					return _make_result(
						"high_partial",
						"warn",
						"RELAX LIPS",
						"High harmonic partial — loosen your lips and blow warmer air!",
						UITheme.ORANGE
					)
			if clip_ratio >= 0.015 or (rms >= 0.26 and harmonic_brightness >= 1.8):
				return _make_result(
					"blowing_too_hard",
					"warn",
					"EASE UP",
					"Blasting a bit hard — relax your embouchure for a rich golden brass tone!",
					UITheme.RED
				)
			if rms >= SILENCE_RMS_GATE and rms < 0.05 and aperiodicity >= 0.16:
				return _make_result(
					"weak_buzz",
					"hint",
					"STEADY AIR",
					"Support your lip buzz with a steady tummy breath!",
					UITheme.BLUE
				)

		MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE:
			if aperiodicity >= 0.18 and noise_ratio >= 2.0 and rms >= SILENCE_RMS_GATE:
				return _make_result(
					"fret_buzz",
					"warn",
					"FRET BUZZ",
					"Hearing string buzz — press firmly right behind the fret wire!",
					UITheme.RED
				)
			if detected and target_midi >= 0 and midi_float >= 0.0 and cents >= 16.0 and cents <= 45.0 and rms >= 0.06:
				return _make_result(
					"pressing_too_hard",
					"hint",
					"LIGHTER FINGER",
					"Pressing a bit too hard (bent sharp) — relax your fretting finger!",
					UITheme.ORANGE
				)

		MusicTheory.INSTRUMENT_VOICE:
			if clip_ratio >= 0.015 or (rms >= 0.30 and harmonic_brightness >= 1.5):
				return _make_result(
					"pushing_voice",
					"warn",
					"EASY BREATH",
					"Singing a bit loudly/strained — relax your throat and let the voice float!",
					UITheme.RED
				)
			if rms >= SILENCE_RMS_GATE and rms < 0.055 and (noise_ratio >= 2.1 or aperiodicity >= 0.18):
				return _make_result(
					"breathy_voice",
					"hint",
					"DEEPER BREATH",
					"A bit breathy — take a deeper belly breath for a clear, steady tone!",
					UITheme.BLUE
				)
			if pitch_std_cents > 20.0:
				return _make_result(
					"shaky_pitch",
					"hint",
					"STEADY TONE",
					"Hold the center of the note smoothly!",
					UITheme.ORANGE
				)

		MusicTheory.INSTRUMENT_PIANO:
			if clip_ratio >= 0.02:
				return _make_result(
					"too_loud",
					"warn",
					"SOFTER TOUCH",
					"Very loud/clipping — try a lighter touch on the keys!",
					UITheme.ORANGE
				)

	if not detected:
		return _make_result(
			"idle",
			"good",
			"READY",
			"Tone Coach Ready — listening for clear sound",
			UITheme.TEXT_MUTED
		)

	return _make_result(
		"good",
		"good",
		"CLEAR TONE",
		"Lovely clear, steady tone!",
		UITheme.GREEN
	)
