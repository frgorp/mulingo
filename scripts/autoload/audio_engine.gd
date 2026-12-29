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

	var voice: Dictionary = {
		"freq": freq,
		"timbre": timbre,
		"velocity": velocity,
		"age": 0.0,
		"duration": maxf(0.04, duration),
		"phase": 0.0,
	}

	var mod: InstrumentModule = InstrumentRegistry.get_module_by_timbre(timbre)
	if mod != null:
		voice["module"] = mod
		mod.init_voice(voice, freq, MIX_RATE, _rng)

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
	var mod_raw: Variant = v.get("module", null)
	if mod_raw is InstrumentModule:
		return (mod_raw as InstrumentModule).sample_voice(v, age, dur, dt, _rng)

	var timbre: String = str(v["timbre"])
	var freq: float = float(v["freq"])
	var phase: float = float(v["phase"])
	var env: float = 1.0

	if timbre == "marimba":
		var attack: float = minf(1.0, age / 0.004)
		var decay: float = exp(-age * 8.5)
		env = attack * decay
		var s: float = sin(phase) * 0.8 + sin(phase * 4.0) * 0.22 * exp(-age * 18.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		return s * env

	if timbre == "bass":
		# Warm round electric/synth pop bass
		var attack: float = minf(1.0, age / 0.012)
		var decay: float = 0.35 + 0.65 * exp(-age * 2.2)
		var release: float = 1.0
		if age > dur - 0.06:
			release = maxf(0.0, (dur - age) / 0.06)
		env = attack * decay * release
		var s: float = sin(phase) * 0.78 + sin(phase * 2.0) * 0.22 * exp(-age * 3.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		return s * env * 0.95

	if timbre == "kick":
		var pitch_drop: float = 48.0 + 95.0 * exp(-age * 28.0)
		var k_env: float = exp(-age * 18.0)
		v["phase"] = fmod(phase + TAU * pitch_drop * dt, TAU * 12.0)
		return sin(phase) * k_env * 1.15

	if timbre == "snare":
		var body_env: float = exp(-age * 26.0)
		var noise_env: float = exp(-age * 20.0)
		v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
		var noise: float = _rng.randf_range(-1.0, 1.0)
		return (sin(phase) * 0.45 * body_env + noise * 0.65 * noise_env)

	if timbre == "hihat":
		var hh_env: float = exp(-age * 68.0)
		var noise: float = _rng.randf_range(-1.0, 1.0)
		v["phase"] = fmod(phase + TAU * 6200.0 * dt, TAU * 12.0)
		return (noise * 0.72 + sin(phase) * 0.28) * hh_env * 0.65

	# click / woodblock
	var click_env: float = exp(-age * 55.0)
	var click_s: float = sin(phase) * 0.75 + sin(phase * 2.7) * 0.25
	v["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
	return click_s * click_env
