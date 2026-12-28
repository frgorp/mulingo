extends Node

# Real-time microphone pitch detection autoload using AudioStreamMicrophone + AudioEffectCapture + YIN.
# Safe in headless/no-mic environments and supports simulated pitch injection for testing & demo mode.

signal pitch_updated(info: Dictionary)

const BUFFER_SIZE := 2048
const ANALYSIS_INTERVAL := 0.05 # ~20 updates/sec

var _mic_player: AudioStreamPlayer
var _capture: AudioEffectCapture
var _listening := false
var _mic_available := false
var _ring := PackedFloat32Array()
var _ring_write := 0
var _ring_filled := 0
var _accum_time := 0.0
var _median_history: Array[float] = []

var _sim_midi := -1.0
var _sim_ttl := 0.0

var latest_info: Dictionary = {
	"active": false,
	"detected": false,
	"frequency": 0.0,
	"midi_float": -1.0,
	"midi_nearest": -1,
	"note_name": "",
	"full_name": "",
	"solfege": "",
	"cents": 0.0,
	"confidence": 0.0,
	"rms": 0.0,
}


func _ready() -> void:
	_ring.resize(BUFFER_SIZE)
	_ring.fill(0.0)
	_setup_mic_bus()


func _setup_mic_bus() -> void:
	var record_bus_idx := AudioServer.get_bus_index(&"Record")
	if record_bus_idx == -1:
		_mic_available = false
		return

	for i in range(AudioServer.get_bus_effect_count(record_bus_idx)):
		var eff := AudioServer.get_bus_effect(record_bus_idx, i)
		if eff is AudioEffectCapture:
			_capture = eff as AudioEffectCapture
			break

	if _capture == null:
		_mic_available = false
		return

	_mic_player = AudioStreamPlayer.new()
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = &"Record"
	add_child(_mic_player)
	_mic_available = true


func is_mic_available() -> bool:
	return _mic_available


func is_listening() -> bool:
	return _listening


func start_listening() -> void:
	if _listening:
		return
	_listening = true
	_ring.fill(0.0)
	_ring_write = 0
	_ring_filled = 0
	_median_history.clear()
	if _capture != null:
		_capture.clear_buffer()
	if _mic_player != null and not _mic_player.playing:
		_mic_player.play()


func stop_listening() -> void:
	_listening = false
	if _mic_player != null and _mic_player.playing:
		_mic_player.stop()
	if _capture != null:
		_capture.clear_buffer()
	_median_history.clear()
	latest_info = _empty_info(false)
	pitch_updated.emit(latest_info)


# Helpful for tests or keyboard-assisted demo when no physical mic is plugged in
func inject_simulated_midi(midi_float: float, duration_sec: float = 0.25) -> void:
	_sim_midi = midi_float
	_sim_ttl = duration_sec


func _process(delta: float) -> void:
	if _sim_ttl > 0.0:
		_sim_ttl = maxf(0.0, _sim_ttl - delta)
		if _sim_ttl <= 0.0:
			_sim_midi = -1.0

	if not _listening:
		return

	# Pull audio frames from AudioEffectCapture into ring buffer
	if _capture != null:
		var avail := _capture.get_frames_available()
		if avail > 0:
			var frames := _capture.get_buffer(avail)
			for i in range(frames.size()):
				var stereo := frames[i]
				var mono := 0.5 * (stereo.x + stereo.y)
				_ring[_ring_write] = mono
				_ring_write = (_ring_write + 1) % BUFFER_SIZE
				if _ring_filled < BUFFER_SIZE:
					_ring_filled += 1

	_accum_time += delta
	if _accum_time < ANALYSIS_INTERVAL:
		return
	_accum_time = 0.0

	# Simulated input overrides real mic when active
	if _sim_midi >= 0.0:
		var sim_freq := MusicTheory.midi_to_freq(_sim_midi)
		var sim_info := MusicTheory.freq_to_note_info(sim_freq)
		latest_info = {
			"active": true,
			"detected": true,
			"frequency": sim_freq,
			"midi_float": sim_info["midi_float"],
			"midi_nearest": sim_info["midi_nearest"],
			"note_name": sim_info["note_name"],
			"full_name": sim_info["full_name"],
			"solfege": sim_info["solfege"],
			"cents": sim_info["cents"],
			"confidence": 0.98,
			"rms": 0.22,
		}
		pitch_updated.emit(latest_info)
		return

	if _ring_filled < BUFFER_SIZE:
		latest_info = _empty_info(true)
		pitch_updated.emit(latest_info)
		return

	# Linearize ring buffer for YIN analysis
	var linear := PackedFloat32Array()
	linear.resize(BUFFER_SIZE)
	var first_part := BUFFER_SIZE - _ring_write
	for i in range(first_part):
		linear[i] = _ring[_ring_write + i]
	for i in range(_ring_write):
		linear[first_part + i] = _ring[i]

	var sr := float(AudioServer.get_mix_rate())
	var yin := YinDetector.detect(linear, sr, 75.0, 1150.0, 0.16, 0.012)
	if not bool(yin["detected"]):
		_median_history.clear()
		latest_info = _empty_info(true)
		latest_info["rms"] = float(yin["rms"])
		pitch_updated.emit(latest_info)
		return

	var raw_midi := MusicTheory.freq_to_midi_float(float(yin["frequency"]))
	_median_history.append(raw_midi)
	if _median_history.size() > 3:
		_median_history.remove_at(0)

	var sorted := _median_history.duplicate()
	sorted.sort()
	var smooth_midi := float(sorted[int(sorted.size() / 2)])
	var smooth_freq := MusicTheory.midi_to_freq(smooth_midi)
	var note_info := MusicTheory.freq_to_note_info(smooth_freq)

	latest_info = {
		"active": true,
		"detected": true,
		"frequency": smooth_freq,
		"midi_float": note_info["midi_float"],
		"midi_nearest": note_info["midi_nearest"],
		"note_name": note_info["note_name"],
		"full_name": note_info["full_name"],
		"solfege": note_info["solfege"],
		"cents": note_info["cents"],
		"confidence": float(yin["confidence"]),
		"rms": float(yin["rms"]),
	}
	pitch_updated.emit(latest_info)


func _empty_info(active_flag: bool) -> Dictionary:
	return {
		"active": active_flag,
		"detected": false,
		"frequency": 0.0,
		"midi_float": -1.0,
		"midi_nearest": -1,
		"note_name": "",
		"full_name": "",
		"solfege": "",
		"cents": 0.0,
		"confidence": 0.0,
		"rms": 0.0,
	}
