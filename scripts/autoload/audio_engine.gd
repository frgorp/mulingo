extends Node

# Procedural polyphonic audio synthesizer using AudioStreamGenerator.
# Synthesizes Piano, Guitar (Karplus-Strong plucked string), Voice/Flute pitch reference,
# Marimba, Metronome clicks, and playful gamification SFX with zero external audio assets.

signal mix_changed(levels: Dictionary)

const MIX_RATE := 22050.0
const MAX_VOICES := 16

var melody_volume: float = 1.0
var backing_volume: float = 0.85
var metronome_volume: float = 0.85

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _voices: Array[Dictionary] = []
var _scheduled: Array[Dictionary] = []
var _time_sec := 0.0
var _muted := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.08
	_player.stream = gen
	_player.bus = &"Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_muted(value: bool) -> void:
	_muted = value
	if _muted:
		stop_all()


func is_muted() -> bool:
	return _muted


func set_melody_volume(v: float) -> void:
	melody_volume = clampf(v, 0.0, 1.2)
	mix_changed.emit(get_mix_levels())


func set_backing_volume(v: float) -> void:
	backing_volume = clampf(v, 0.0, 1.2)
	mix_changed.emit(get_mix_levels())


func set_metronome_volume(v: float) -> void:
	metronome_volume = clampf(v, 0.0, 1.2)
	mix_changed.emit(get_mix_levels())


func get_mix_levels() -> Dictionary:
	return {
		"melody": melody_volume,
		"backing": backing_volume,
		"metronome": metronome_volume,
	}


func is_playing_audio() -> bool:
	return not _voices.is_empty() or not _scheduled.is_empty()


func stop_all() -> void:
	_voices.clear()
	_scheduled.clear()


func play_note(midi: int, duration: float = 0.85, timbre: String = "piano", velocity: float = 0.85) -> void:
	if _muted or midi < 21 or midi > 108:
		return
	var channel_vol: float = backing_volume if timbre == "bass" else melody_volume
	var scaled_vel: float = velocity * channel_vol
	if scaled_vel <= 0.001:
		return
	var freq := MusicTheory.midi_to_freq(float(midi))
	_spawn_voice(freq, duration, timbre, scaled_vel)


func play_chord(midis: Array, duration: float = 1.4, timbre: String = "piano", strum_step: float = 0.0) -> void:
	if _muted:
		return
	for i in range(midis.size()):
		var m := int(midis[i])
		var delay := float(i) * strum_step
		var vel := 0.72 / maxf(1.0, sqrt(float(midis.size())) * 0.65)
		if delay <= 0.001:
			play_note(m, duration, timbre, vel)
		else:
			_schedule_note(delay, m, duration, timbre, vel)


func play_guitar_chord(chord_symbol: String, duration: float = 1.8) -> void:
	var midis := MusicTheory.guitar_chord_midis(chord_symbol)
	if midis.is_empty():
		return
	play_chord(midis, duration, "guitar", 0.026)


func play_ukulele_chord(chord_symbol: String, duration: float = 1.45) -> void:
	var midis := MusicTheory.ukulele_chord_midis(chord_symbol)
	if midis.is_empty():
		return
	play_chord(midis, duration, "ukulele", 0.022)


func play_melody(midis: Array, step_sec: float = 0.48, timbre: String = "piano", note_dur: float = 0.44) -> void:
	if _muted:
		return
	for i in range(midis.size()):
		var m := int(midis[i])
		if m > 0:
			_schedule_note(float(i) * step_sec, m, note_dur, timbre, 0.85)


func play_metronome_tick(accent: bool = false) -> void:
	if _muted or metronome_volume <= 0.001:
		return
	var freq := 1350.0 if accent else 880.0
	var base_vel := 0.75 if accent else 0.5
	_spawn_voice(freq, 0.055, "click", base_vel * metronome_volume)


func play_click(accent: bool = false) -> void:
	play_metronome_tick(accent)


# Procedural Pop Backing Band drums ("kick", "snare", "hihat")
func play_drum(kind: String, velocity: float = 0.8) -> void:
	if _muted:
		return
	var scaled_vel: float = velocity * backing_volume
	if scaled_vel <= 0.001:
		return
	match kind:
		"kick":
			_spawn_voice(120.0, 0.16, "kick", scaled_vel)
		"snare":
			_spawn_voice(210.0, 0.14, "snare", scaled_vel)
		"hihat":
			_spawn_voice(7000.0, 0.05, "hihat", scaled_vel * 0.55)
		_:
			play_metronome_tick(false)


func play_sfx_tap() -> void:
	if _muted:
		return
	_spawn_voice(660.0, 0.06, "marimba", 0.35)


func play_sfx_correct() -> void:
	if _muted:
		return
	_schedule_note(0.0, 72, 0.16, "marimba", 0.75)
	_schedule_note(0.09, 76, 0.18, "marimba", 0.75)
	_schedule_note(0.18, 79, 0.32, "marimba", 0.8)


func play_sfx_wrong() -> void:
	if _muted:
		return
	_schedule_note(0.0, 58, 0.16, "piano", 0.6)
	_schedule_note(0.12, 55, 0.28, "piano", 0.6)


func play_sfx_fanfare() -> void:
	if _muted:
		return
	var notes := [60, 64, 67, 72, 76, 79]
	for i in range(notes.size()):
		_schedule_note(float(i) * 0.085, notes[i], 0.45, "marimba", 0.75)
	_schedule_note(0.54, 72, 0.9, "piano", 0.65)
	_schedule_note(0.54, 76, 0.9, "piano", 0.6)
	_schedule_note(0.54, 79, 0.9, "piano", 0.6)


func _schedule_note(delay_sec: float, midi: int, duration: float, timbre: String, velocity: float) -> void:
	_scheduled.append({
		"trigger_time": _time_sec + delay_sec,
		"midi": midi,
		"duration": duration,
		"timbre": timbre,
		"velocity": velocity,
	})


func _spawn_voice(freq: float, duration: float, timbre: String, velocity: float) -> void:
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)

	var voice := {
		"freq": freq,
		"timbre": timbre,
		"velocity": velocity,
		"age": 0.0,
		"duration": maxf(0.04, duration),
		"phase": 0.0,
	}

	if timbre == "guitar" or timbre == "ukulele":
		var period := maxi(8, int(round(MIX_RATE / freq)))
		var buf := PackedFloat32Array()
		buf.resize(period)
		var prev := 0.0
		var bright := 0.70 if timbre == "ukulele" else 0.55
		for i in range(period):
			var r := _rng.randf_range(-1.0, 1.0)
			prev = bright * r + (1.0 - bright) * prev
			buf[i] = prev
		voice["ks_buf"] = buf
		voice["ks_idx"] = 0
		voice["ks_len"] = period
		var base_decay := 0.9925 if timbre == "ukulele" else 0.9965
		voice["ks_decay"] = clampf(base_decay - (freq / 45000.0), 0.980, 0.997)

	_voices.append(voice)


func _process(delta: float) -> void:
	_time_sec += delta

	# Flush scheduled note triggers
	var idx := _scheduled.size() - 1
	while idx >= 0:
		var ev: Dictionary = _scheduled[idx]
		if _time_sec >= float(ev["trigger_time"]):
			play_note(int(ev["midi"]), float(ev["duration"]), String(ev["timbre"]), float(ev["velocity"]))
			_scheduled.remove_at(idx)
		idx -= 1

	if _playback == null:
		return

	var frames_available := _playback.get_frames_available()
	if frames_available <= 0:
		return

	if _voices.is_empty():
		for _i in range(frames_available):
			_playback.push_frame(Vector2.ZERO)
		return

	var dt := 1.0 / MIX_RATE
	for _f in range(frames_available):
		var mix := 0.0
		var v_i := _voices.size() - 1
		while v_i >= 0:
			var v: Dictionary = _voices[v_i]
			var age: float = v["age"]
			var dur: float = v["duration"]
			if age >= dur:
				_voices.remove_at(v_i)
				v_i -= 1
				continue

			var sample := _sample_voice(v, age, dur, dt)
			mix += sample * float(v["velocity"])
			v["age"] = age + dt
			v_i -= 1

		# Soft clip to keep chords clean and warm
		var out := tanh(mix * 0.55)
		_playback.push_frame(Vector2(out, out))


func _sample_voice(v: Dictionary, age: float, dur: float, dt: float) -> float:
	var timbre: String = v["timbre"]
	var freq: float = v["freq"]

	if timbre == "guitar" or timbre == "ukulele":
		var buf: PackedFloat32Array = v["ks_buf"]
		var k_idx: int = v["ks_idx"]
		var k_len: int = v["ks_len"]
		var next_idx := (k_idx + 1) % k_len
		var out := buf[k_idx]
		buf[k_idx] = 0.5 * (out + buf[next_idx]) * float(v["ks_decay"])
		v["ks_idx"] = next_idx
		var rel := 1.0
		var fade_len := minf(0.15, dur * 0.25)
		if age > dur - fade_len:
			rel = maxf(0.0, (dur - age) / fade_len)
		return out * rel * 1.15

	var phase: float = v["phase"]
	var env := 1.0

	if timbre == "piano":
		var attack := minf(1.0, age / 0.008)
		var decay := exp(-age * 2.8)
		var release := 1.0
		if age > dur - 0.08:
			release = maxf(0.0, (dur - age) / 0.08)
		env = attack * (0.25 + 0.75 * decay) * release
		var s := sin(phase) * 0.68
		s += sin(phase * 2.0) * 0.24 * exp(-age * 4.5)
		s += sin(phase * 3.0) * 0.11 * exp(-age * 7.5)
		s += sin(phase * 4.0) * 0.05 * exp(-age * 11.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		return s * env

	if timbre == "violin" or timbre == "cello":
		# Bowed string synthesis: smooth bow onset, rich sawtooth-like harmonics, gentle vibrato
		var atk_time := 0.09 if timbre == "violin" else 0.12
		var attack := minf(1.0, age / atk_time)
		var release := 1.0
		if age > dur - 0.14:
			release = maxf(0.0, (dur - age) / 0.14)
		env = attack * release
		var vib := 1.0
		if age > 0.22:
			var vib_rate := 5.6 if timbre == "violin" else 4.8
			vib += 0.0045 * sin(TAU * vib_rate * (age - 0.22))
		var s := sin(phase) * 0.52
		s += sin(phase * 2.0) * (0.28 if timbre == "cello" else 0.26)
		s += sin(phase * 3.0) * (0.14 if timbre == "cello" else 0.18)
		s += sin(phase * 4.0) * 0.09
		s += sin(phase * 5.0) * (0.04 if timbre == "cello" else 0.06)
		v["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
		return s * env * 0.88

	if timbre == "voice":
		# Warm sustained singing/flute tone with gentle vibrato for easy pitch matching
		var attack := minf(1.0, age / 0.06)
		var release := 1.0
		if age > dur - 0.12:
			release = maxf(0.0, (dur - age) / 0.12)
		env = attack * release
		var vib := 1.0
		if age > 0.18:
			vib += 0.0035 * sin(TAU * 5.2 * (age - 0.18))
		var s := sin(phase) * 0.74 + sin(phase * 2.0) * 0.20 + sin(phase * 3.0) * 0.06
		v["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
		return s * env * 0.9

	if timbre == "flute":
		# Concert Silver Flute: pure singing fundamental + soft breath chiff at onset + lyrical vibrato
		var attack := minf(1.0, age / 0.055)
		var release := 1.0
		if age > dur - 0.12:
			release = maxf(0.0, (dur - age) / 0.12)
		env = attack * release
		var vib := 1.0
		if age > 0.20:
			vib += 0.0042 * sin(TAU * 5.4 * (age - 0.20))
		var chiff := _rng.randf_range(-1.0, 1.0) * 0.16 * exp(-age * 24.0)
		var s := sin(phase) * 0.80 + sin(phase * 2.0) * 0.17 + sin(phase * 3.0) * 0.04 + chiff
		v["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
		return s * env * 0.92

	if timbre == "dizi":
		# Chinese Bamboo Dizi: bright singing fundamental + shimmering dimo membrane upper harmonics!
		var attack := minf(1.0, age / 0.04)
		var release := 1.0
		if age > dur - 0.11:
			release = maxf(0.0, (dur - age) / 0.11)
		env = attack * release
		var vib := 1.0
		if age > 0.15:
			vib += 0.0055 * sin(TAU * 6.0 * (age - 0.15))
		var chiff := _rng.randf_range(-1.0, 1.0) * 0.20 * exp(-age * 26.0)
		var s := sin(phase) * 0.54
		s += sin(phase * 2.0) * 0.20
		s += sin(phase * 3.0) * 0.16
		s += sin(phase * 4.0) * 0.07
		s += sin(phase * 5.0) * 0.06
		s += chiff
		v["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
		return s * env * 0.94

	if timbre == "trumpet":
		# Brass Trumpet: crisp lip-buzz onset + golden harmonic bloom!
		var attack := minf(1.0, age / 0.032)
		var release := 1.0
		if age > dur - 0.09:
			release = maxf(0.0, (dur - age) / 0.09)
		env = attack * release
		var bright := clampf(age / 0.08, 0.35, 1.0)
		var vib := 1.0
		if age > 0.28:
			vib += 0.003 * sin(TAU * 5.0 * (age - 0.28))
		var s := sin(phase) * 0.42
		s += sin(phase * 2.0) * 0.30 * bright
		s += sin(phase * 3.0) * 0.22 * bright
		s += sin(phase * 4.0) * 0.14 * bright
		s += sin(phase * 5.0) * 0.08 * bright
		s += sin(phase * 6.0) * 0.04 * bright
		v["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
		return s * env * 0.92

	if timbre == "marimba":
		var attack := minf(1.0, age / 0.004)
		var decay := exp(-age * 8.5)
		env = attack * decay
		var s := sin(phase) * 0.8 + sin(phase * 4.0) * 0.22 * exp(-age * 18.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		return s * env

	if timbre == "bass":
		# Warm round electric/synth pop bass
		var attack := minf(1.0, age / 0.012)
		var decay := 0.35 + 0.65 * exp(-age * 2.2)
		var release := 1.0
		if age > dur - 0.06:
			release = maxf(0.0, (dur - age) / 0.06)
		env = attack * decay * release
		var s := sin(phase) * 0.78 + sin(phase * 2.0) * 0.22 * exp(-age * 3.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		return s * env * 0.95

	if timbre == "kick":
		var pitch_drop := 48.0 + 95.0 * exp(-age * 28.0)
		var k_env := exp(-age * 18.0)
		v["phase"] = fmod(phase + TAU * pitch_drop * dt, TAU * 12.0)
		return sin(phase) * k_env * 1.15

	if timbre == "snare":
		var body_env := exp(-age * 26.0)
		var noise_env := exp(-age * 20.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		return (sin(phase) * 0.45 * body_env + noise * 0.65 * noise_env)

	if timbre == "hihat":
		var hh_env := exp(-age * 68.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		v["phase"] = fmod(phase + TAU * 6200.0 * dt, TAU * 12.0)
		return (noise * 0.72 + sin(phase) * 0.28) * hh_env * 0.65

	# click / woodblock
	var click_env := exp(-age * 55.0)
	var click_s := sin(phase) * 0.75 + sin(phase * 2.7) * 0.25
	v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
	return click_s * click_env
