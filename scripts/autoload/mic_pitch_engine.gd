extends Node

# Real-time microphone pitch detection autoload using AudioStreamMicrophone + AudioEffectCapture + YIN.
# Performance-optimized for mobile & battery life:
#   - Offloads YinDetector.detect() + AcousticCoach.analyze_frame() onto a persistent background
#     worker Thread so the main UI thread never drops frames (0.0 ms UI DSP cost!).
#   - Disables _process completely whenever neither listening nor simulated pitch is active so
#     low_processor_mode stays asleep at 0% idle CPU.
#   - Safe in headless/no-mic environments and supports deterministic simulated pitch injection.

signal pitch_updated(info: Dictionary)

const BUFFER_SIZE := 2048
const ANALYSIS_INTERVAL := 0.05 # ~20 updates/sec
const ACOUSTIC_HISTORY_MAX := 6
const ACOUSTIC_MIN_RMS := 0.015

var _mic_player: AudioStreamPlayer
var _capture: AudioEffectCapture
var _listening := false
var _mic_available := false
var _ring := PackedFloat32Array()
var _ring_write := 0
var _ring_filled := 0
var _accum_time := 0.0
var _median_history: Array[float] = []
var _acoustic_history: Array[Dictionary] = []

# Persistent background DSP worker thread state (started lazily on start_listening)
var _worker_thread: Thread = null
var _worker_mutex := Mutex.new()
var _worker_sem := Semaphore.new()
var _worker_should_quit := false
var _pending_job: Dictionary = {}
var _has_pending := false
var _ready_result: Dictionary = {}
var _has_result := false
var _listen_gen := 0

var _sim_midi := -1.0
var _sim_acoustic: Dictionary = {}
var _sim_active := false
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
	"acoustic": {},
	"tone_features": {},
	"acoustic_history": [],
}


func _ready() -> void:
	_ring.resize(BUFFER_SIZE)
	_ring.fill(0.0)
	# Pre-warm AcousticCoach's static Hann window on main thread before any worker reads it
	AcousticCoach._get_hann_window(BUFFER_SIZE)
	latest_info = _empty_info(false)
	_setup_mic_bus()
	set_process(false)


func _exit_tree() -> void:
	_listening = false
	_stop_worker()
	if _mic_player != null and _mic_player.playing:
		_mic_player.stop()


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


func is_worker_running() -> bool:
	return _worker_thread != null and _worker_thread.is_started()


func _sync_processing() -> void:
	set_process(_listening or _sim_active or _sim_ttl > 0.0)


func _start_worker() -> void:
	if _worker_thread != null and _worker_thread.is_started():
		return
	_worker_mutex.lock()
	_worker_should_quit = false
	_has_pending = false
	_has_result = false
	_pending_job.clear()
	_ready_result.clear()
	_worker_mutex.unlock()
	_worker_thread = Thread.new()
	var err := _worker_thread.start(_worker_loop)
	if err != OK:
		_worker_thread = null


func _stop_worker() -> void:
	if _worker_thread == null:
		return
	_worker_mutex.lock()
	_worker_should_quit = true
	_has_pending = false
	_has_result = false
	_pending_job.clear()
	_ready_result.clear()
	_worker_mutex.unlock()
	_worker_sem.post()
	if _worker_thread.is_started():
		_worker_thread.wait_to_finish()
	_worker_thread = null


func _worker_loop() -> void:
	while true:
		_worker_sem.wait()
		_worker_mutex.lock()
		var quit_now := _worker_should_quit
		var has_job := _has_pending
		var job: Dictionary = _pending_job if has_job else {}
		_has_pending = false
		_pending_job = {}
		_worker_mutex.unlock()

		if quit_now:
			break
		if not has_job or job.is_empty():
			continue

		var linear: PackedFloat32Array = job["samples"]
		var sr: float = float(job["sr"])
		var gen: int = int(job["gen"])

		var yin := YinDetector.detect(linear, sr, 75.0, 1150.0, 0.16, 0.012)
		var yin_rms: float = float(yin.get("rms", 0.0))
		var features: Dictionary = {}
		if bool(yin.get("detected", false)) or yin_rms >= ACOUSTIC_MIN_RMS:
			features = AcousticCoach.analyze_frame(linear, sr, yin)

		_worker_mutex.lock()
		if not _worker_should_quit:
			_ready_result = {
				"yin": yin,
				"features": features,
				"gen": gen,
			}
			_has_result = true
		_worker_mutex.unlock()


func start_listening() -> void:
	if _listening:
		return
	_listening = true
	_listen_gen += 1
	_ring.fill(0.0)
	_ring_write = 0
	_ring_filled = 0
	_accum_time = 0.0
	_median_history.clear()
	_acoustic_history.clear()
	if _capture != null:
		_capture.clear_buffer()
	if _mic_player != null and not _mic_player.playing:
		_mic_player.play()
	_start_worker()
	_sync_processing()


func stop_listening() -> void:
	var was_listening := _listening
	_listening = false
	_listen_gen += 1
	_sim_midi = -1.0
	_sim_acoustic = {}
	_sim_active = false
	_sim_ttl = 0.0
	_stop_worker()
	if _mic_player != null and _mic_player.playing:
		_mic_player.stop()
	if _capture != null:
		_capture.clear_buffer()
	_median_history.clear()
	_acoustic_history.clear()
	latest_info = _empty_info(false)
	_sync_processing()
	if was_listening:
		pitch_updated.emit(latest_info)


# Helpful for tests or keyboard-assisted demo when no physical mic is plugged in
func inject_simulated_midi(midi_float: float, duration_sec: float = 0.25) -> void:
	_sim_midi = midi_float
	_sim_acoustic = {}
	_sim_active = midi_float >= 0.0
	_sim_ttl = duration_sec if _sim_active else 0.0
	_sync_processing()


# Injects simulated pitch + custom acoustic features for testing & demos (midi_float < 0 simulates unpitched noise/scratch)
func inject_simulated_acoustic(
	midi_float: float,
	acoustic_override: Dictionary,
	duration_sec: float = 0.35
) -> void:
	_sim_midi = midi_float
	_sim_acoustic = acoustic_override.duplicate(true)
	_sim_active = true
	_sim_ttl = duration_sec
	_sync_processing()


# Synchronous single-buffer analysis helper (useful for unit tests & deterministic fallback)
func analyze_buffer_sync(linear: PackedFloat32Array, sr: float) -> Dictionary:
	var yin := YinDetector.detect(linear, sr, 75.0, 1150.0, 0.16, 0.012)
	var yin_rms: float = float(yin.get("rms", 0.0))
	var features: Dictionary = {}
	if bool(yin.get("detected", false)) or yin_rms >= ACOUSTIC_MIN_RMS:
		features = AcousticCoach.analyze_frame(linear, sr, yin)
	return _build_info_from_dsp(yin, features)


func _process(delta: float) -> void:
	if _sim_ttl > 0.0:
		_sim_ttl = maxf(0.0, _sim_ttl - delta)
		if _sim_ttl <= 0.0:
			_sim_midi = -1.0
			_sim_acoustic = {}
			_sim_active = false
			if not _listening:
				_sync_processing()

	if not _listening:
		return

	# 1. Harvest any finished background DSP result on the main thread (0ms blocking!)
	var harvested: Dictionary = {}
	var got_result := false
	if _worker_thread != null:
		_worker_mutex.lock()
		if _has_result:
			harvested = _ready_result
			_ready_result = {}
			_has_result = false
			got_result = true
		_worker_mutex.unlock()

	if got_result and not (_sim_active or _sim_midi >= 0.0):
		if int(harvested.get("gen", -1)) == _listen_gen:
			latest_info = _build_info_from_dsp(
				harvested.get("yin", {}) as Dictionary,
				harvested.get("features", {}) as Dictionary
			)
			pitch_updated.emit(latest_info)

	# 2. Pull audio frames from AudioEffectCapture into ring buffer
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

	# 3. Simulated input overrides real mic when active (synchronous & deterministic)
	if _sim_active or _sim_midi >= 0.0:
		_emit_simulated_frame()
		return

	if _ring_filled < BUFFER_SIZE:
		latest_info = _empty_info(true)
		pitch_updated.emit(latest_info)
		return

	# 4. Linearize ring buffer and dispatch to background worker Thread
	var linear := PackedFloat32Array()
	linear.resize(BUFFER_SIZE)
	var first_part := BUFFER_SIZE - _ring_write
	for i in range(first_part):
		linear[i] = _ring[_ring_write + i]
	for i in range(_ring_write):
		linear[first_part + i] = _ring[i]

	var sr := float(AudioServer.get_mix_rate())
	if _worker_thread != null and _worker_thread.is_started():
		var queued := false
		_worker_mutex.lock()
		if not _has_pending:
			_pending_job = {"samples": linear, "sr": sr, "gen": _listen_gen}
			_has_pending = true
			queued = true
		_worker_mutex.unlock()
		if queued:
			_worker_sem.post()
	else:
		# Fallback if Thread couldn't start
		latest_info = analyze_buffer_sync(linear, sr)
		pitch_updated.emit(latest_info)


func _build_info_from_dsp(yin: Dictionary, features: Dictionary) -> Dictionary:
	var yin_rms: float = float(yin.get("rms", 0.0))
	if not bool(yin.get("detected", false)):
		_median_history.clear()
		var info := _empty_info(true)
		info["rms"] = yin_rms
		if yin_rms >= ACOUSTIC_MIN_RMS and not features.is_empty():
			_push_acoustic_history(-1.0, features)
			info["acoustic"] = features
			info["tone_features"] = features
			info["acoustic_history"] = _copy_acoustic_history()
		else:
			_acoustic_history.clear()
			info["acoustic_history"] = _copy_acoustic_history()
		return info

	var raw_midi := MusicTheory.freq_to_midi_float(float(yin["frequency"]))
	_median_history.append(raw_midi)
	if _median_history.size() > 3:
		_median_history.remove_at(0)

	var sorted := _median_history.duplicate()
	sorted.sort()
	var smooth_midi := float(sorted[int(sorted.size() / 2)])
	var smooth_freq := MusicTheory.midi_to_freq(smooth_midi)
	var note_info := MusicTheory.freq_to_note_info(smooth_freq)
	var feat_out: Dictionary = features if not features.is_empty() else AcousticCoach.empty_features()
	_push_acoustic_history(float(note_info["midi_float"]), feat_out)

	return {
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
		"rms": yin_rms,
		"acoustic": feat_out,
		"tone_features": feat_out,
		"acoustic_history": _copy_acoustic_history(),
	}


func _emit_simulated_frame() -> void:
	var sim_rms: float = float(_sim_acoustic.get("rms", 0.16))
	var sim_aper: float = float(_sim_acoustic.get("aperiodicity", 0.02 if _sim_midi >= 0.0 else 1.0))
	var sim_noise: float = float(_sim_acoustic.get("noise_ratio", 1.0))
	var sim_features: Dictionary = {
		"rms": sim_rms,
		"peak": float(_sim_acoustic.get("peak", clampf(sim_rms * 1.45, 0.0, 1.0))),
		"clip_ratio": float(_sim_acoustic.get("clip_ratio", 0.0)),
		"zcr": float(_sim_acoustic.get("zcr", 0.0)),
		"noise_ratio": sim_noise,
		"aperiodicity": sim_aper,
		"h1": float(_sim_acoustic.get("h1", 0.18 if _sim_midi >= 0.0 else 0.0)),
		"h2": float(_sim_acoustic.get("h2", 0.05 if _sim_midi >= 0.0 else 0.0)),
		"h3": float(_sim_acoustic.get("h3", 0.02 if _sim_midi >= 0.0 else 0.0)),
		"h4": float(_sim_acoustic.get("h4", 0.01 if _sim_midi >= 0.0 else 0.0)),
		"harmonic_brightness": float(_sim_acoustic.get("harmonic_brightness", 0.44 if _sim_midi >= 0.0 else 0.0)),
		"octave_ratio": float(_sim_acoustic.get("octave_ratio", 0.28 if _sim_midi >= 0.0 else 0.0)),
		"valid": true,
	}
	for k in _sim_acoustic.keys():
		sim_features[k] = _sim_acoustic[k]

	if _sim_midi >= 0.0:
		var sim_freq := MusicTheory.midi_to_freq(_sim_midi)
		var sim_info := MusicTheory.freq_to_note_info(sim_freq)
		if float(sim_features["zcr"]) <= 0.0:
			sim_features["zcr"] = 2.0 * sim_freq * float(sim_features["noise_ratio"])
		_push_acoustic_history(float(sim_info["midi_float"]), sim_features)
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
			"confidence": clampf(1.0 - float(sim_features["aperiodicity"]), 0.0, 1.0),
			"rms": float(sim_features["rms"]),
			"acoustic": sim_features,
			"tone_features": sim_features,
			"acoustic_history": _copy_acoustic_history(),
		}
	else:
		if float(sim_features["rms"]) >= ACOUSTIC_MIN_RMS:
			_push_acoustic_history(-1.0, sim_features)
		else:
			_acoustic_history.clear()
		latest_info = _empty_info(true)
		latest_info["rms"] = float(sim_features["rms"])
		latest_info["acoustic"] = sim_features
		latest_info["tone_features"] = sim_features
		latest_info["acoustic_history"] = _copy_acoustic_history()
	pitch_updated.emit(latest_info)


func _push_acoustic_history(midi_f: float, features: Dictionary) -> void:
	_acoustic_history.append({
		"midi_float": midi_f,
		"rms": float(features.get("rms", 0.0)),
		"aperiodicity": float(features.get("aperiodicity", 0.0)),
		"noise_ratio": float(features.get("noise_ratio", 1.0)),
	})
	while _acoustic_history.size() > ACOUSTIC_HISTORY_MAX:
		_acoustic_history.remove_at(0)


func _copy_acoustic_history() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for entry in _acoustic_history:
		copy.append(entry)
	return copy


func _empty_info(active_flag: bool) -> Dictionary:
	var empty_ac: Dictionary = AcousticCoach.empty_features()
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
		"acoustic": empty_ac,
		"tone_features": empty_ac,
		"acoustic_history": [],
	}
