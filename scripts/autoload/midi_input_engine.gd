extends Node

# Native USB & Bluetooth MIDI keyboard input autoload for Mulingo.
# Uses Godot 4's built-in OS MIDI driver + InputEventMIDI with zero external plugins.
# Safe in headless/no-MIDI environments and includes deterministic simulation helpers for tests & demos.

signal note_on(midi: int, velocity: float, channel: int)
signal note_off(midi: int, channel: int)
signal chord_changed(active_midis: Array[int])
signal devices_changed(devices: PackedStringArray)

const DEVICE_POLL_INTERVAL := 2.0

# Live polyphonic state: midi (int 0..127) -> normalized velocity (float 0.01..1.0)
var active_notes: Dictionary = {}
var connected_devices: PackedStringArray = PackedStringArray()
var sustain_pedal: bool = false

var _midi_opened: bool = false
var _poll_accum: float = 0.0


func _can_use_os_midi() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	# Godot 4.3 Linux skips libasound initialization under --audio-driver Dummy,
	# which causes OS.open_midi_inputs() to segfault when ALSA MIDI is probed.
	var args: PackedStringArray = OS.get_cmdline_args()
	for i in range(args.size()):
		var a: String = str(args[i]).to_lower()
		if a == "--audio-driver=dummy":
			return false
		if a == "--audio-driver" and i + 1 < args.size() and str(args[i + 1]).to_lower() == "dummy":
			return false
	return true


func _ready() -> void:
	if _can_use_os_midi():
		OS.open_midi_inputs()
		_midi_opened = true
		connected_devices = OS.get_connected_midi_inputs()
	else:
		_midi_opened = false
		connected_devices = PackedStringArray()


func _process(delta: float) -> void:
	if not _midi_opened:
		return
	_poll_accum += delta
	if _poll_accum < DEVICE_POLL_INTERVAL:
		return
	_poll_accum = 0.0
	var current: PackedStringArray = OS.get_connected_midi_inputs()
	if not _devices_equal(current, connected_devices):
		connected_devices = current
		devices_changed.emit(connected_devices)


# Note: Named is_midi_connected() (and aliased via has_connected_device()) because
# Object.is_connected(signal, callable) is a native Godot 4 method on Node.
func is_midi_connected() -> bool:
	return not connected_devices.is_empty()


func has_connected_device() -> bool:
	return not connected_devices.is_empty()


func get_device_names() -> PackedStringArray:
	return connected_devices.duplicate()


func get_active_midis() -> Array[int]:
	var midis: Array[int] = []
	for raw_key in active_notes.keys():
		var m: int = int(raw_key)
		midis.append(m)
	midis.sort()
	return midis


func is_note_active(midi: int) -> bool:
	return active_notes.has(clampi(midi, 0, 127))


func get_note_velocity(midi: int) -> float:
	var m: int = clampi(midi, 0, 127)
	return float(active_notes.get(m, 0.0))


func refresh_devices() -> PackedStringArray:
	var updated := PackedStringArray()
	if _can_use_os_midi():
		OS.open_midi_inputs()
		_midi_opened = true
		updated = OS.get_connected_midi_inputs()
	if not _devices_equal(updated, connected_devices):
		connected_devices = updated
		devices_changed.emit(connected_devices)
	return connected_devices.duplicate()


func _input(event: InputEvent) -> void:
	if not (event is InputEventMIDI):
		return
	var midi_ev := event as InputEventMIDI
	var msg: int = int(midi_ev.message)
	var pitch: int = clampi(int(midi_ev.pitch), 0, 127)
	var vel_raw: int = int(midi_ev.velocity)
	var ch: int = clampi(int(midi_ev.channel), 0, 15)

	if msg == MIDI_MESSAGE_NOTE_ON:
		if vel_raw > 0:
			var vel_norm: float = clampf(float(vel_raw) / 127.0, 0.01, 1.0)
			_handle_note_on(pitch, vel_norm, ch)
		else:
			_handle_note_off(pitch, ch)
	elif msg == MIDI_MESSAGE_NOTE_OFF:
		_handle_note_off(pitch, ch)
	elif msg == MIDI_MESSAGE_CONTROL_CHANGE:
		var cc: int = int(midi_ev.controller_number)
		var val: int = int(midi_ev.controller_value)
		if cc == 64:
			sustain_pedal = val >= 64
		elif cc == 120 or cc == 123:
			# All Sound Off (120) / All Notes Off (123)
			clear_all_notes(ch)


# --- Deterministic Simulation Helpers (for Automated Tests & Desktop Demo) ---

func simulate_note_on(midi: int, velocity: float = 0.85, channel: int = 0) -> void:
	var m: int = clampi(midi, 0, 127)
	var ch: int = clampi(channel, 0, 15)
	if velocity <= 0.0:
		_handle_note_off(m, ch)
		return
	_handle_note_on(m, clampf(velocity, 0.01, 1.0), ch)


func simulate_note_off(midi: int, channel: int = 0) -> void:
	var m: int = clampi(midi, 0, 127)
	var ch: int = clampi(channel, 0, 15)
	_handle_note_off(m, ch)


func simulate_chord(midis: Array, velocity: float = 0.85, channel: int = 0) -> void:
	var ch: int = clampi(channel, 0, 15)
	var vel: float = clampf(velocity, 0.01, 1.0)

	# Build unique sorted target set
	var next_set: Dictionary = {}
	var ordered: Array[int] = []
	for raw_m in midis:
		var m: int = clampi(int(raw_m), 0, 127)
		if not next_set.has(m):
			next_set[m] = true
			ordered.append(m)
	ordered.sort()

	# Release previously held notes that are not part of the new chord
	var old_midis: Array[int] = get_active_midis()
	for old_m in old_midis:
		if not next_set.has(old_m):
			active_notes.erase(old_m)
			note_off.emit(old_m, ch)

	# Activate all notes in the new chord, then emit chord_changed once with the complete voicing
	for m in ordered:
		active_notes[m] = vel
		note_on.emit(m, vel, ch)

	chord_changed.emit(get_active_midis())


func clear_all_notes(channel: int = 0) -> void:
	if active_notes.is_empty():
		return
	var ch: int = clampi(channel, 0, 15)
	var prev: Array[int] = get_active_midis()
	active_notes.clear()
	sustain_pedal = false
	for m in prev:
		note_off.emit(m, ch)
	chord_changed.emit([] as Array[int])


func _handle_note_on(midi: int, velocity: float, channel: int) -> void:
	active_notes[midi] = velocity
	note_on.emit(midi, velocity, channel)
	chord_changed.emit(get_active_midis())


func _handle_note_off(midi: int, channel: int) -> void:
	var was_active: bool = active_notes.has(midi)
	active_notes.erase(midi)
	note_off.emit(midi, channel)
	if was_active:
		chord_changed.emit(get_active_midis())


static func _devices_equal(a: PackedStringArray, b: PackedStringArray) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true
