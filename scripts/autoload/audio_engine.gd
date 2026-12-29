extends Node

# Hybrid polyphonic audio engine combining:
#   1. Native C++ AudioStreamPlayer voice pool (SAMPLE_POOL_SIZE) for studio OGG Vorbis
#      multisamples loaded via ResourceLoader from res://assets/audio/samples/manifest.json.
#   2. Procedural AudioStreamGenerator fallback for percussion (kick/snare/hihat),
#      marimba SFX, bass, metronome clicks, and any dynamically registered custom
#      InstrumentModule without bundled OGG samples (e.g. a 10th custom instrument!).
#
# Designed for low-processor battery efficiency: idles completely (0 silence push loops,
# _process disabled) whenever no voices or scheduled notes are active.

signal mix_changed(levels: Dictionary)
# Emitted whenever the sustained Tonic Intonation Drone starts, changes pitch, or stops (-1 = off).
signal drone_changed(midi: int)

const MIX_RATE := 22050.0
const MAX_VOICES := 16
const SAMPLE_POOL_SIZE := 16
const SAMPLE_MANIFEST_PATH := "res://assets/audio/samples/manifest.json"
const GEN_BUFFER_LEN := 0.08
const GEN_IDLE_STOP_SEC := 0.14
const SAMPLE_GAIN_SCALE := 0.92
const MIN_GAIN_DB := -80.0
# Tonic Intonation Drone: smooth click-free fades & gentle pitch glides between tonics
const DRONE_FADE_IN_SEC := 0.45
const DRONE_FADE_OUT_SEC := 0.32
const DRONE_GLIDE_SEC := 0.12
const DRONE_SILENT_LEVEL := 0.0005

var melody_volume: float = 1.0
var backing_volume: float = 0.85
var metronome_volume: float = 0.85

# Native C++ multisample pool state
var _sample_bank: Dictionary = {} # timbre -> Array[Dictionary] ({midi, path, stream, length})
var _loaded_sample_count: int = 0
var _sample_slots: Array[Dictionary] = []
var _active_sample_count: int = 0

# Procedural AudioStreamGenerator fallback state (started lazily on demand)
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _gen_active: bool = false
var _gen_idle_sec: float = 0.0
var _gen_flushed_tail: bool = false
var _silence_buf: PackedVector2Array = PackedVector2Array()
var _mix_buf: PackedVector2Array = PackedVector2Array()

var _voices: Array[Dictionary] = []
var _scheduled: Array[Dictionary] = []
var _time_sec: float = 0.0
var _muted: bool = false
var _rng := RandomNumberGenerator.new()

# Warm Tonic Intonation Drone state (rendered inside the procedural generator ONLY while sounding)
var _drone_active: bool = false
var _drone_midi: int = -1
var _drone_volume: float = 0.24
var _drone_level: float = 0.0 # current smoothed amplitude envelope (0..1)
var _drone_freq: float = 0.0 # current (gliding) root frequency
var _drone_target_freq: float = 0.0
var _drone_phase_root: float = 0.0
var _drone_phase_fifth: float = 0.0
var _drone_lfo_phase: float = 0.0
var _drone_release_sec: float = 0.0 # wall-clock guard so a stalled audio driver can never block idle parking


func _ready() -> void:
	_rng.randomize()

	_silence_buf.resize(512)
	_silence_buf.fill(Vector2.ZERO)

	# Native C++ AudioStreamPlayer voice pool for OGG Vorbis multisamples
	for i in range(SAMPLE_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SampleVoice%d" % i
		sp.bus = &"Master"
		add_child(sp)
		_sample_slots.append({
			"player": sp,
			"active": false,
			"age": 0.0,
			"duration": 0.0,
			"release_sec": 0.09,
			"raw_velocity": 1.0,
			"channel": "melody",
			"timbre": "",
			"midi": 0,
			"started_at": 0.0,
			"stream_eff_len": 2.0,
			"observed_playing": false,
		})

	_load_sample_bank()

	# Procedural fallback generator (kept stopped while idle to save CPU/battery)
	_player = AudioStreamPlayer.new()
	_player.name = "ProceduralSynth"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = GEN_BUFFER_LEN
	_player.stream = gen
	_player.bus = &"Master"
	add_child(_player)

	set_process(false)


func _exit_tree() -> void:
	stop_all()
	_playback = null
	_gen_active = false
	for slot in _sample_slots:
		var sp: AudioStreamPlayer = slot.get("player", null) as AudioStreamPlayer
		if sp != null:
			sp.stop()
			sp.stream = null
	if _player != null:
		_player.stop()
		_player.stream = null
	_sample_slots.clear()
	_sample_bank.clear()
	_loaded_sample_count = 0


func _load_sample_bank() -> void:
	_sample_bank.clear()
	_loaded_sample_count = 0

	var parsed: Variant = null
	if ResourceLoader.exists(SAMPLE_MANIFEST_PATH):
		var res: Resource = ResourceLoader.load(SAMPLE_MANIFEST_PATH)
		if res is JSON:
			parsed = (res as JSON).data
	if parsed == null and FileAccess.file_exists(SAMPLE_MANIFEST_PATH):
		var f := FileAccess.open(SAMPLE_MANIFEST_PATH, FileAccess.READ)
		if f != null:
			parsed = JSON.parse_string(f.get_as_text())
			f.close()

	if not (parsed is Dictionary):
		return

	var manifest: Dictionary = parsed as Dictionary
	for raw_timbre in manifest.keys():
		var timbre: String = str(raw_timbre).strip_edges()
		var raw_entries: Variant = manifest[raw_timbre]
		if timbre.is_empty() or not (raw_entries is Array):
			continue
		var loaded_entries: Array[Dictionary] = []
		for raw_item in (raw_entries as Array):
			if not (raw_item is Dictionary):
				continue
			var item: Dictionary = raw_item as Dictionary
			var sample_path: String = str(item.get("path", "")).strip_edges()
			var root_midi: int = int(item.get("midi", -1))
			if sample_path.is_empty() or root_midi < 0:
				continue
			if not ResourceLoader.exists(sample_path):
				continue
			var stream_res: Resource = ResourceLoader.load(sample_path)
			if stream_res is AudioStream:
				var stream: AudioStream = stream_res as AudioStream
				var stream_len: float = stream.get_length()
				if stream_len <= 0.0:
					stream_len = 2.0
				loaded_entries.append({
					"midi": root_midi,
					"path": sample_path,
					"stream": stream,
					"length": stream_len,
				})
				_loaded_sample_count += 1
		if not loaded_entries.is_empty():
			loaded_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return int(a["midi"]) < int(b["midi"])
			)
			_sample_bank[timbre] = loaded_entries


func uses_sampled_audio(timbre: String) -> bool:
	if not _sample_bank.has(timbre):
		return false
	var entries: Variant = _sample_bank[timbre]
	return entries is Array and not (entries as Array).is_empty()


func get_loaded_sample_count() -> int:
	return _loaded_sample_count


func get_active_voice_count() -> int:
	return _active_sample_count + _voices.size()


func set_muted(value: bool) -> void:
	_muted = value
	if _muted:
		stop_all()


func is_muted() -> bool:
	return _muted


func set_melody_volume(v: float) -> void:
	melody_volume = clampf(v, 0.0, 1.2)
	_refresh_active_sample_volumes()
	mix_changed.emit(get_mix_levels())


func set_backing_volume(v: float) -> void:
	backing_volume = clampf(v, 0.0, 1.2)
	_refresh_active_sample_volumes()
	mix_changed.emit(get_mix_levels())


func set_metronome_volume(v: float) -> void:
	metronome_volume = clampf(v, 0.0, 1.2)
	_refresh_active_sample_volumes()
	mix_changed.emit(get_mix_levels())


func get_mix_levels() -> Dictionary:
	return {
		"melody": melody_volume,
		"backing": backing_volume,
		"metronome": metronome_volume,
	}


func is_playing_audio() -> bool:
	return _active_sample_count > 0 or not _voices.is_empty() or not _scheduled.is_empty()


func stop_all() -> void:
	for slot in _sample_slots:
		if bool(slot["active"]):
			var sp: AudioStreamPlayer = slot["player"] as AudioStreamPlayer
			if sp != null and sp.playing:
				sp.stop()
			slot["active"] = false
			slot["observed_playing"] = false
	_active_sample_count = 0

	_voices.clear()
	_scheduled.clear()
	var had_drone: bool = _drone_active or _drone_level > 0.0
	_reset_drone_state()
	_stop_generator()
	set_process(false)
	if had_drone:
		drone_changed.emit(-1)


# ---------------------------------------------------------------------------
# Warm Tonic Intonation Drone (pure GDScript, procedural generator)
# ---------------------------------------------------------------------------

## Starts (or smoothly glides to) a sustained warm cello/organ-like tonic pad: root + soft
## fifth + gentle octave shimmer. Fades in click-free and keeps the generator alive only
## while the drone is sounding.
func start_drone(midi: int, volume: float = 0.24) -> void:
	if _muted or midi < 21 or midi > 108:
		return
	var new_freq: float = MusicTheory.midi_to_freq(float(midi))
	_drone_volume = clampf(volume, 0.0, 1.0)
	var was_sounding: bool = _drone_active or _drone_level > DRONE_SILENT_LEVEL
	_drone_target_freq = new_freq
	if not was_sounding or _drone_freq <= 0.0:
		_drone_freq = new_freq
		_drone_level = 0.0
		_drone_phase_root = 0.0
		_drone_phase_fifth = 0.0
	var changed: bool = (not _drone_active) or _drone_midi != midi
	_drone_active = true
	_drone_midi = midi
	_ensure_generator_playing()
	set_process(true)
	if changed:
		drone_changed.emit(midi)


## Fades the drone out smoothly (no click). _process parks itself once the fade completes.
func stop_drone() -> void:
	if not _drone_active:
		return
	_drone_active = false
	_drone_midi = -1
	_drone_release_sec = 0.0
	if _drone_level <= DRONE_SILENT_LEVEL or _playback == null:
		_drone_level = 0.0
	drone_changed.emit(-1)


func is_drone_active() -> bool:
	return _drone_active


func get_drone_midi() -> int:
	return _drone_midi if _drone_active else -1


func _is_drone_sounding() -> bool:
	return _drone_active or _drone_level > 0.0


func _reset_drone_state() -> void:
	_drone_active = false
	_drone_midi = -1
	_drone_level = 0.0
	_drone_freq = 0.0
	_drone_target_freq = 0.0
	_drone_phase_root = 0.0
	_drone_phase_fifth = 0.0
	_drone_release_sec = 0.0


func _sample_drone(dt: float) -> float:
	# Click-free linear envelope toward target level
	if _drone_active:
		_drone_level = minf(1.0, _drone_level + dt / DRONE_FADE_IN_SEC)
	else:
		_drone_level = maxf(0.0, _drone_level - dt / DRONE_FADE_OUT_SEC)
		if _drone_level <= DRONE_SILENT_LEVEL:
			_drone_level = 0.0
			return 0.0
	# Gentle exponential pitch glide when switching tonics while sounding
	if absf(_drone_freq - _drone_target_freq) > 0.001:
		_drone_freq += (_drone_target_freq - _drone_freq) * minf(1.0, dt / DRONE_GLIDE_SEC)
	else:
		_drone_freq = _drone_target_freq

	# Slow breathing shimmer (0.3 Hz) so the pad feels alive rather than sterile
	_drone_lfo_phase = fmod(_drone_lfo_phase + TAU * 0.3 * dt, TAU)
	var shimmer: float = 1.0 + 0.06 * sin(_drone_lfo_phase)

	var pr: float = _drone_phase_root
	var pf: float = _drone_phase_fifth
	# Warm mellow cello/organ root: fundamental + soft 2nd/3rd harmonics
	var root_s: float = sin(pr) * 0.62 + sin(pr * 2.0) * 0.17 + sin(pr * 3.0) * 0.06
	# Soft perfect-fifth harmonic pad (slightly detuned for a gentle chorus)
	var fifth_s: float = sin(pf) * 0.20 + sin(pf * 2.0) * 0.04
	_drone_phase_root = fmod(pr + TAU * _drone_freq * dt, TAU)
	_drone_phase_fifth = fmod(pf + TAU * _drone_freq * 1.5015 * dt, TAU)

	# Smooth (eased) envelope curve for perceptually even fades
	var env: float = _drone_level * _drone_level * (3.0 - 2.0 * _drone_level)
	return (root_s + fifth_s) * env * shimmer * _drone_volume * melody_volume * 1.6


func play_note(midi: int, duration: float = 0.85, timbre: String = "piano", velocity: float = 0.85) -> void:
	if _muted or midi < 21 or midi > 108:
		return
	var channel: String = _channel_for_timbre(timbre)
	var channel_vol: float = _volume_for_channel(channel)
	var scaled_vel: float = velocity * channel_vol
	if scaled_vel <= 0.001:
		return
	if uses_sampled_audio(timbre):
		_play_sampled_note(midi, duration, timbre, velocity, channel)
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


func _channel_for_timbre(timbre: String) -> String:
	if timbre == "bass" or timbre == "kick" or timbre == "snare" or timbre == "hihat":
		return "backing"
	if timbre == "click":
		return "metronome"
	return "melody"


func _volume_for_channel(channel: String) -> float:
	if channel == "backing":
		return backing_volume
	if channel == "metronome":
		return metronome_volume
	return melody_volume


func _gain_to_db(linear_gain: float) -> float:
	if linear_gain <= 0.0001:
		return MIN_GAIN_DB
	return maxf(MIN_GAIN_DB, linear_to_db(linear_gain * SAMPLE_GAIN_SCALE))


func _release_sec_for_timbre(timbre: String, dur: float) -> float:
	var base_rel: float = 0.13 if (timbre == "piano" or timbre == "guitar" or timbre == "ukulele") else 0.095
	return minf(base_rel, maxf(0.035, dur * 0.40))


func _find_nearest_sample(timbre: String, midi: int) -> Dictionary:
	var entries: Array = _sample_bank.get(timbre, [])
	if entries.is_empty():
		return {}
	var best: Dictionary = entries[0] as Dictionary
	var best_dist: int = absi(midi - int(best["midi"]))
	for i in range(1, entries.size()):
		var cand: Dictionary = entries[i] as Dictionary
		var dist: int = absi(midi - int(cand["midi"]))
		if dist < best_dist:
			best = cand
			best_dist = dist
	return best


func _acquire_sample_slot() -> Dictionary:
	# 1. Prefer an inactive voice slot
	for slot in _sample_slots:
		if not bool(slot["active"]):
			return slot

	# 2. Otherwise prefer a voice already in release fade-out (oldest release first)
	var steal_slot: Dictionary = _sample_slots[0]
	var found_releasing: bool = false
	var oldest_time: float = INF
	for slot in _sample_slots:
		var in_release: bool = float(slot["age"]) >= float(slot["duration"])
		var started: float = float(slot["started_at"])
		if in_release:
			if not found_releasing or started < oldest_time:
				found_releasing = true
				oldest_time = started
				steal_slot = slot
		elif not found_releasing and started < oldest_time:
			oldest_time = started
			steal_slot = slot

	# Deactivate stolen slot before reuse
	if bool(steal_slot["active"]):
		var sp: AudioStreamPlayer = steal_slot["player"] as AudioStreamPlayer
		if sp != null and sp.playing:
			sp.stop()
		steal_slot["active"] = false
		_active_sample_count = maxi(0, _active_sample_count - 1)
	return steal_slot


func _play_sampled_note(midi: int, duration: float, timbre: String, raw_velocity: float, channel: String) -> void:
	var entry: Dictionary = _find_nearest_sample(timbre, midi)
	if entry.is_empty():
		var freq := MusicTheory.midi_to_freq(float(midi))
		_spawn_voice(freq, duration, timbre, raw_velocity * _volume_for_channel(channel))
		return

	var stream: AudioStream = entry["stream"] as AudioStream
	var root_midi: int = int(entry["midi"])
	var pitch_scale: float = clampf(pow(2.0, float(midi - root_midi) / 12.0), 0.25, 4.0)
	var dur: float = maxf(0.04, duration)
	var rel_sec: float = _release_sec_for_timbre(timbre, dur)

	var slot: Dictionary = _acquire_sample_slot()
	var sp: AudioStreamPlayer = slot["player"] as AudioStreamPlayer
	if sp == null:
		return

	sp.stop()
	sp.stream = stream
	sp.pitch_scale = pitch_scale
	var gain: float = clampf(raw_velocity * _volume_for_channel(channel), 0.0, 1.44)
	sp.volume_db = _gain_to_db(gain)
	sp.play()

	slot["active"] = true
	slot["age"] = 0.0
	slot["duration"] = dur
	slot["release_sec"] = rel_sec
	slot["raw_velocity"] = raw_velocity
	slot["channel"] = channel
	slot["timbre"] = timbre
	slot["midi"] = midi
	slot["started_at"] = _time_sec
	slot["stream_eff_len"] = maxf(0.10, float(entry["length"]) / pitch_scale)
	slot["observed_playing"] = sp.playing
	_active_sample_count += 1
	set_process(true)


func _refresh_active_sample_volumes() -> void:
	if _active_sample_count <= 0:
		return
	for slot in _sample_slots:
		if not bool(slot["active"]):
			continue
		_apply_slot_envelope_volume(slot)


func _apply_slot_envelope_volume(slot: Dictionary) -> void:
	var sp: AudioStreamPlayer = slot["player"] as AudioStreamPlayer
	if sp == null:
		return
	var age: float = float(slot["age"])
	var dur: float = float(slot["duration"])
	var rel: float = maxf(0.01, float(slot["release_sec"]))
	var env: float = 1.0
	if age > dur:
		var t_rel: float = clampf((age - dur) / rel, 0.0, 1.0)
		# Smooth quadratic amplitude curve -> natural perceptual dB fade-out
		env = (1.0 - t_rel) * (1.0 - t_rel)
	var gain: float = float(slot["raw_velocity"]) * _volume_for_channel(str(slot["channel"])) * env
	sp.volume_db = _gain_to_db(gain)


func _update_sample_voices(delta: float) -> void:
	if _active_sample_count <= 0:
		return
	var active_now: int = 0
	for slot in _sample_slots:
		if not bool(slot["active"]):
			continue
		var sp: AudioStreamPlayer = slot["player"] as AudioStreamPlayer
		var age: float = float(slot["age"]) + delta
		slot["age"] = age

		var dur: float = float(slot["duration"])
		var rel: float = float(slot["release_sec"])
		var eff_len: float = float(slot["stream_eff_len"])

		if sp != null and sp.playing:
			slot["observed_playing"] = true

		var finished_naturally: bool = bool(slot["observed_playing"]) and (sp == null or not sp.playing)
		if age >= dur + rel or age >= eff_len + 0.02 or finished_naturally:
			if sp != null and sp.playing:
				sp.stop()
			slot["active"] = false
			slot["observed_playing"] = false
			continue

		if age > dur:
			_apply_slot_envelope_volume(slot)
		active_now += 1
	_active_sample_count = active_now


func _schedule_note(delay_sec: float, midi: int, duration: float, timbre: String, velocity: float) -> void:
	_scheduled.append({
		"trigger_time": _time_sec + delay_sec,
		"midi": midi,
		"duration": duration,
		"timbre": timbre,
		"velocity": velocity,
	})
	set_process(true)


func _ensure_generator_playing() -> void:
	if _player == null:
		return
	_gen_idle_sec = 0.0
	_gen_flushed_tail = false
	if not _gen_active or not _player.playing:
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
		_gen_active = true
	elif _playback == null:
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func _stop_generator() -> void:
	if _player != null and _player.playing:
		_player.stop()
	_playback = null
	_gen_active = false
	_gen_idle_sec = 0.0
	_gen_flushed_tail = false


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
	_ensure_generator_playing()
	set_process(true)


func _process(delta: float) -> void:
	_time_sec += delta

	# 1. Flush scheduled note triggers
	var idx := _scheduled.size() - 1
	while idx >= 0:
		var ev: Dictionary = _scheduled[idx]
		if _time_sec >= float(ev["trigger_time"]):
			play_note(int(ev["midi"]), float(ev["duration"]), String(ev["timbre"]), float(ev["velocity"]))
			_scheduled.remove_at(idx)
		idx -= 1

	# 2. Advance native C++ sampled voice envelopes & release fade-outs
	_update_sample_voices(delta)

	# 2b. Guarantee the drone fade-out always completes (even if the audio driver stops pulling frames)
	if not _drone_active and _drone_level > 0.0:
		_drone_release_sec += delta
		if _drone_release_sec >= DRONE_FADE_OUT_SEC + 0.12:
			_drone_level = 0.0

	# 3. Synthesize procedural fallback voices / tonic drone ONLY when active (zero endless silence loops!)
	if not _voices.is_empty() or _is_drone_sounding():
		_gen_idle_sec = 0.0
		_gen_flushed_tail = false
		if _playback != null:
			var frames_available := _playback.get_frames_available()
			if frames_available > 0:
				_render_procedural_buffer(frames_available)
	elif _gen_active:
		# Flush a single silence tail once so the generator buffer drains cleanly, then stop it.
		if not _gen_flushed_tail and _playback != null:
			var frames_avail := _playback.get_frames_available()
			if frames_avail > 0:
				var flush_n: int = mini(frames_avail, _silence_buf.size())
				if flush_n == _silence_buf.size():
					_playback.push_buffer(_silence_buf)
				else:
					_playback.push_buffer(_silence_buf.slice(0, flush_n))
			_gen_flushed_tail = true
		_gen_idle_sec += delta
		if _gen_idle_sec >= GEN_IDLE_STOP_SEC:
			_stop_generator()

	# 4. Park _process completely when idle so low_processor_mode draws near-zero CPU/battery
	if _scheduled.is_empty() and _voices.is_empty() and _active_sample_count == 0 and not _gen_active and not _is_drone_sounding():
		set_process(false)


func _render_procedural_buffer(frames_available: int) -> void:
	if _mix_buf.size() != frames_available:
		_mix_buf.resize(frames_available)
	var dt := 1.0 / MIX_RATE
	var drone_on: bool = _is_drone_sounding()
	for f in range(frames_available):
		var mix := 0.0
		if drone_on:
			mix += _sample_drone(dt)
		var v_i := _voices.size() - 1
		while v_i >= 0:
			var v: Dictionary = _voices[v_i]
			var age: float = float(v["age"])
			var dur: float = float(v["duration"])
			if age >= dur:
				_voices.remove_at(v_i)
				v_i -= 1
				continue

			var sample := _sample_voice(v, age, dur, dt)
			mix += sample * float(v["velocity"])
			v["age"] = age + dt
			v_i -= 1

		# Soft clip to keep procedural chords clean and warm
		var out := tanh(mix * 0.55)
		_mix_buf[f] = Vector2(out, out)
	_playback.push_buffer(_mix_buf)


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
