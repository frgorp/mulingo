class_name PracticeStudioScreen
extends VBoxContainer

# Dynamic Instrument Free-Play Practice Studio powered by InstrumentRegistry:
# - Calm single header bar with warm compact OptionButton populated dynamically
#   from InstrumentRegistry.get_all_modules() (zero hardcoded instrument walls!)
# - Builds each instrument's studio pane via mod.build_studio_pane(self, ctx)
# - Strictly enforces the 3-tier instrument notation policy through each module
# - Compact warm-parchment Practice Tools Bar: Studio Metronome (toggle, -/+ BPM, Tap Tempo,
#   beat dot) + Tonic Intonation Drone picker (AudioEngine.start_drone / stop_drone). Both are
#   stopped whenever the Studio is hidden, the Practice hub switches modes, or the screen exits.

const METRO_MIN_BPM := 40
const METRO_MAX_BPM := 208
const METRO_BPM_STEP := 4
const METRO_DEFAULT_BPM := 84
const TAP_RESET_USEC := 2000000
const DRONE_VOLUME := 0.24
# Tonic drone choices (-1 = off): C3, D3, G3, A3, C4
const DRONE_CHOICES: Array[int] = [-1, 48, 50, 55, 57, 60]

var _active_tab: String = MusicTheory.INSTRUMENT_PIANO
var _hdr_box: BoxContainer
var _subtitle_lbl: Label
var _inst_opt: OptionButton
var _inst_ids: Array[String] = []
var _studio_panes: Dictionary = {} # inst_id -> handle_dict
var _mic_active_inst: String = ""

# Compatibility references for tests inspecting active Wind / Trumpet ToneCoachPill
var _wind_tone_pill: ToneCoachPill
var _trumpet_tone_pill: ToneCoachPill

# Practice Tools Bar (Studio Metronome + Tonic Drone)
var _tools_card: PanelContainer
var _tools_rows: BoxContainer
var _tools_row_a: HBoxContainer
var _tools_row_b: HBoxContainer
var _tools_compact: bool = false
var _tools_layout_done: bool = false
var _metro_dot: Panel
var _metro_btn: Button
var _bpm_minus_btn: Button
var _bpm_plus_btn: Button
var _bpm_lbl: Label
var _tap_btn: Button
var _drone_opt: OptionButton
var _metro_on: bool = false
var _metro_bpm: int = METRO_DEFAULT_BPM
var _metro_beat: int = 0
var _metro_next_usec: int = 0
var _tap_times: Array[int] = []
var _dot_tween: Tween
var _studio_drone_midi: int = -1


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	# Calm, spacious single header bar with warm compact Instrument dropdown
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_box.add_theme_constant_override("separation", 12)
	add_child(_hdr_box)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(tv)
	tv.add_child(UITheme.make_heading("Free-Play Studio", 22, UITheme.TEXT_DARK))
	_subtitle_lbl = UITheme.make_label(
		"Explore chords, scales, fingerings, and live intonation across all instruments.",
		13,
		UITheme.TEXT_MUTED
	)
	tv.add_child(_subtitle_lbl)

	_inst_opt = OptionButton.new()
	_inst_opt.custom_minimum_size = Vector2(188, 44)
	_inst_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_option_button(_inst_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_inst_opt.item_selected.connect(func(idx: int):
		if _inst_ids.is_empty():
			return
		var chosen_id: String = _inst_ids[clampi(idx, 0, _inst_ids.size() - 1)]
		select_studio_tab(chosen_id)
	)
	_hdr_box.add_child(_inst_opt)

	_build_practice_tools_bar()

	_sync_registered_modules()

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	if not AudioEngine.drone_changed.is_connected(_on_engine_drone_changed):
		AudioEngine.drone_changed.connect(_on_engine_drone_changed)
	resized.connect(_update_responsive_layout)
	select_studio_tab(AppState.get_active_instrument())
	_update_responsive_layout()
	set_process(false)


func _exit_tree() -> void:
	stop_practice_tools()
	if MicPitchEngine.pitch_updated.is_connected(_on_pitch_updated):
		MicPitchEngine.pitch_updated.disconnect(_on_pitch_updated)
	if AudioEngine.drone_changed.is_connected(_on_engine_drone_changed):
		AudioEngine.drone_changed.disconnect(_on_engine_drone_changed)


func _notification(what: int) -> void:
	# Never let a studio click track or drone linger once the Studio leaves the screen
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and not is_visible_in_tree():
		stop_practice_tools()


# ---------------------------------------------------------------------------
# Practice Tools Bar: Studio Metronome + Tonic Intonation Drone
# ---------------------------------------------------------------------------

func _build_practice_tools_bar() -> void:
	_tools_card = PanelContainer.new()
	_tools_card.name = "PracticeToolsBar"
	_tools_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_card_style(UITheme.BG_CARD, UITheme.BORDER_HAIRLINE, 14, false)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_tools_card.add_theme_stylebox_override("panel", sb)
	add_child(_tools_card)

	# Two rows ([dot + Metronome][Tap] | [- BPM +][Drone]) laid side by side on tablets/desktop
	# and stacked into two tidy full-width rows on phones (zero overflow down to 360px).
	_tools_rows = BoxContainer.new()
	_tools_rows.vertical = false
	_tools_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools_rows.add_theme_constant_override("separation", 14)
	_tools_card.add_child(_tools_rows)

	_tools_row_a = HBoxContainer.new()
	_tools_row_a.add_theme_constant_override("separation", 10)
	_tools_rows.add_child(_tools_row_a)
	_tools_row_b = HBoxContainer.new()
	_tools_row_b.add_theme_constant_override("separation", 10)
	_tools_rows.add_child(_tools_row_b)

	# Row A: beat dot + Metronome toggle + Tap Tempo
	var metro_box := HBoxContainer.new()
	metro_box.add_theme_constant_override("separation", 8)
	metro_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools_row_a.add_child(metro_box)

	_metro_dot = Panel.new()
	_metro_dot.custom_minimum_size = Vector2(14, 14)
	_metro_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_metro_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = Color.WHITE
	dot_sb.set_corner_radius_all(999)
	dot_sb.anti_aliasing = true
	_metro_dot.add_theme_stylebox_override("panel", dot_sb)
	_metro_dot.self_modulate = UITheme.BORDER_SOFT
	metro_box.add_child(_metro_dot)

	_metro_btn = Button.new()
	_metro_btn.custom_minimum_size = Vector2(0, 44)
	_metro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metro_btn.pressed.connect(func(): set_studio_metronome(not _metro_on, _metro_bpm))
	metro_box.add_child(_metro_btn)

	# Row B: - / BPM / + and the Tonic Drone picker
	var bpm_box := HBoxContainer.new()
	bpm_box.add_theme_constant_override("separation", 6)
	_tools_row_b.add_child(bpm_box)

	_bpm_minus_btn = Button.new()
	_bpm_minus_btn.text = "−"
	_bpm_minus_btn.tooltip_text = "Slower"
	_bpm_minus_btn.custom_minimum_size = Vector2(44, 44)
	UITheme.style_soft_button(_bpm_minus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 18, 12)
	_bpm_minus_btn.pressed.connect(func(): _set_bpm(_metro_bpm - METRO_BPM_STEP))
	bpm_box.add_child(_bpm_minus_btn)

	_bpm_lbl = UITheme.make_label("", 15, UITheme.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	_bpm_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_bpm_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	_bpm_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bpm_lbl.custom_minimum_size = Vector2(62, 44)
	_bpm_lbl.size_flags_vertical = Control.SIZE_FILL
	bpm_box.add_child(_bpm_lbl)

	_bpm_plus_btn = Button.new()
	_bpm_plus_btn.text = "+"
	_bpm_plus_btn.tooltip_text = "Faster"
	_bpm_plus_btn.custom_minimum_size = Vector2(44, 44)
	UITheme.style_soft_button(_bpm_plus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 18, 12)
	_bpm_plus_btn.pressed.connect(func(): _set_bpm(_metro_bpm + METRO_BPM_STEP))
	bpm_box.add_child(_bpm_plus_btn)

	# Tap Tempo (Row A)
	_tap_btn = Button.new()
	_tap_btn.text = "Tap"
	_tap_btn.tooltip_text = "Tap Tempo: tap 2+ times in rhythm to set the BPM"
	_tap_btn.custom_minimum_size = Vector2(64, 44)
	UITheme.style_soft_button(_tap_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 15, 12)
	_tap_btn.pressed.connect(tap_tempo)
	_tools_row_a.add_child(_tap_btn)

	# Tonic Drone picker (Row B)
	_drone_opt = OptionButton.new()
	_drone_opt.custom_minimum_size = Vector2(120, 44)
	_drone_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drone_opt.tooltip_text = "Tonic Drone: a sustained warm root + fifth for intonation practice"
	for i in range(DRONE_CHOICES.size()):
		_drone_opt.add_item(_drone_item_text(DRONE_CHOICES[i], false), i)
	_drone_opt.item_selected.connect(func(idx: int):
		set_studio_drone(DRONE_CHOICES[clampi(idx, 0, DRONE_CHOICES.size() - 1)])
	)
	_tools_row_b.add_child(_drone_opt)

	_refresh_tools_ui()


func _drone_item_text(dm: int, compact: bool) -> String:
	if dm < 0:
		return "Drone: Off"
	if compact:
		return "Drone: %s" % MusicTheory.midi_to_full_name(dm)
	return "Drone: %s · %s" % [MusicTheory.midi_to_full_name(dm), MusicTheory.midi_to_solfege(dm)]


func _layout_tools_bar(w: float) -> void:
	if _tools_rows == null:
		return
	var compact: bool = (w < 720.0)
	if _tools_compact == compact and _tools_layout_done:
		return
	_tools_layout_done = true
	_tools_compact = compact
	_tools_rows.vertical = compact
	_tools_rows.add_theme_constant_override("separation", 8 if compact else 14)
	var fill: int = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_SHRINK_BEGIN
	_tools_row_a.size_flags_horizontal = fill
	_tools_row_b.size_flags_horizontal = fill
	if _drone_opt != null:
		_drone_opt.fit_to_longest_item = not compact
		for i in range(DRONE_CHOICES.size()):
			_drone_opt.set_item_text(i, _drone_item_text(DRONE_CHOICES[i], compact))
		_drone_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_SHRINK_BEGIN
		_drone_opt.custom_minimum_size = Vector2(120 if compact else 170, 44)


func _refresh_tools_ui() -> void:
	if _metro_btn != null:
		_metro_btn.text = "Metronome: ON" if _metro_on else "Metronome: OFF"
		if _metro_on:
			UITheme.style_button(_metro_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15, 12)
		else:
			UITheme.style_soft_button(_metro_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 15, 12)
	if _bpm_lbl != null:
		_bpm_lbl.text = "%d BPM" % _metro_bpm
	if _bpm_minus_btn != null:
		_bpm_minus_btn.disabled = (_metro_bpm <= METRO_MIN_BPM)
	if _bpm_plus_btn != null:
		_bpm_plus_btn.disabled = (_metro_bpm >= METRO_MAX_BPM)
	if _metro_dot != null and not _metro_on:
		if _dot_tween != null and _dot_tween.is_valid():
			_dot_tween.kill()
		_metro_dot.self_modulate = UITheme.BORDER_SOFT
	if _drone_opt != null:
		var idx: int = DRONE_CHOICES.find(_studio_drone_midi)
		_drone_opt.select(maxi(0, idx))
		if _studio_drone_midi >= 0:
			UITheme.style_option_button(_drone_opt, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
		else:
			UITheme.style_option_button(_drone_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)


func _set_bpm(bpm: int) -> void:
	_metro_bpm = clampi(bpm, METRO_MIN_BPM, METRO_MAX_BPM)
	if _metro_on:
		# Re-anchor so the next click lands one new-tempo beat from now
		_metro_next_usec = Time.get_ticks_usec() + _beat_usec()
	_refresh_tools_ui()


func _beat_usec() -> int:
	return int(round(60000000.0 / float(maxi(1, _metro_bpm))))


func set_studio_metronome(enabled: bool, bpm: int = METRO_DEFAULT_BPM) -> void:
	_metro_bpm = clampi(bpm, METRO_MIN_BPM, METRO_MAX_BPM)
	var was_on: bool = _metro_on
	_metro_on = enabled
	if enabled:
		if not was_on:
			_metro_beat = 0
			_metro_next_usec = Time.get_ticks_usec()
			_metro_tick_now()
		else:
			_metro_next_usec = Time.get_ticks_usec() + _beat_usec()
		set_process(true)
	else:
		_metro_beat = 0
		_tap_times.clear()
		set_process(false)
	_refresh_tools_ui()


func is_studio_metronome_on() -> bool:
	return _metro_on


func get_studio_bpm() -> int:
	return _metro_bpm


func tap_tempo() -> void:
	var now: int = Time.get_ticks_usec()
	if not _tap_times.is_empty() and now - _tap_times[_tap_times.size() - 1] > TAP_RESET_USEC:
		_tap_times.clear()
	_tap_times.append(now)
	while _tap_times.size() > 5:
		_tap_times.remove_at(0)
	_flash_beat_dot(true)
	if _tap_times.size() < 2:
		return
	var span: float = float(_tap_times[_tap_times.size() - 1] - _tap_times[0])
	var avg_usec: float = span / float(_tap_times.size() - 1)
	if avg_usec <= 0.0:
		return
	_set_bpm(int(round(60000000.0 / avg_usec)))


func set_studio_drone(midi: int) -> void:
	if midi < 0:
		var had: bool = _studio_drone_midi >= 0
		_studio_drone_midi = -1
		if had or AudioEngine.is_drone_active():
			AudioEngine.stop_drone()
	else:
		_studio_drone_midi = midi
		AudioEngine.start_drone(midi, DRONE_VOLUME)
		if not AudioEngine.is_drone_active():
			# Muted engine: keep the picker honest
			_studio_drone_midi = -1
	_refresh_tools_ui()


func get_studio_drone_midi() -> int:
	return _studio_drone_midi


func _on_engine_drone_changed(midi: int) -> void:
	# Keep the picker in sync if something else (e.g. AudioEngine.stop_all / mute) stops the drone
	if midi < 0 and _studio_drone_midi >= 0:
		_studio_drone_midi = -1
		_refresh_tools_ui()


## Stops the Studio metronome and tonic drone (called on hub mode switch, hide & exit).
func stop_practice_tools() -> void:
	if _metro_on:
		set_studio_metronome(false, _metro_bpm)
	else:
		set_process(false)
	if _studio_drone_midi >= 0:
		set_studio_drone(-1)


func stop_all() -> void:
	stop_all_mics()


func _process(_delta: float) -> void:
	if not _metro_on:
		set_process(false)
		return
	var now: int = Time.get_ticks_usec()
	if now < _metro_next_usec:
		return
	var beat_len: int = _beat_usec()
	# If we fell far behind (e.g. app paused), resync instead of machine-gunning catch-up clicks
	if now - _metro_next_usec > beat_len:
		_metro_next_usec = now
	_metro_tick_now()


func _metro_tick_now() -> void:
	var accent: bool = (_metro_beat % 4 == 0)
	AudioEngine.play_click(accent)
	_flash_beat_dot(accent)
	_metro_beat = (_metro_beat + 1) % 4
	_metro_next_usec += _beat_usec()


func _flash_beat_dot(accent: bool) -> void:
	if _metro_dot == null or not is_inside_tree():
		return
	if _dot_tween != null and _dot_tween.is_valid():
		_dot_tween.kill()
	_metro_dot.self_modulate = UITheme.YELLOW if accent else UITheme.GREEN
	_dot_tween = create_tween()
	_dot_tween.tween_property(_metro_dot, "self_modulate", UITheme.BORDER_SOFT, 0.18).set_delay(0.06)


func _build_pane_ctx() -> Dictionary:
	return {
		"on_toggle_mic": _on_pane_toggle_mic,
	}


func _sync_registered_modules() -> void:
	var mods: Array[InstrumentModule] = InstrumentRegistry.get_all_modules()
	var new_ids: Array[String] = []
	var ctx: Dictionary = _build_pane_ctx()

	for mod in mods:
		var iid: String = mod.get_id()
		new_ids.append(iid)
		if not _studio_panes.has(iid):
			var handles: Dictionary = mod.build_studio_pane(self, ctx)
			var root: Control = handles.get("root") as Control
			if root != null:
				root.visible = false
			_studio_panes[iid] = handles

	# Clean up panes for any unregistered modules
	var stale_ids: Array[String] = []
	for raw_existing in _studio_panes.keys():
		var existing_id: String = str(raw_existing)
		if not new_ids.has(existing_id):
			stale_ids.append(existing_id)
	for stale_id in stale_ids:
		var old_handle: Dictionary = _studio_panes[stale_id] as Dictionary
		var deact_cb: Variant = old_handle.get("on_deactivate", Callable())
		if deact_cb is Callable and (deact_cb as Callable).is_valid():
			(deact_cb as Callable).call()
		var old_root: Control = old_handle.get("root") as Control
		if old_root != null and is_instance_valid(old_root):
			if old_root.get_parent() != null:
				old_root.get_parent().remove_child(old_root)
			old_root.queue_free()
		_studio_panes.erase(stale_id)
		if _mic_active_inst == stale_id:
			_mic_active_inst = ""
			MicPitchEngine.stop_listening()

	var list_changed: bool = (new_ids.size() != _inst_ids.size())
	if not list_changed:
		for i in range(new_ids.size()):
			if new_ids[i] != _inst_ids[i]:
				list_changed = true
				break

	if list_changed or (_inst_opt != null and _inst_opt.item_count != mods.size()):
		_inst_ids = new_ids
		if _inst_opt != null:
			_inst_opt.clear()
			for i in range(mods.size()):
				_inst_opt.add_item("Instrument: %s" % mods[i].get_display_name(), i)
		if _subtitle_lbl != null:
			_subtitle_lbl.text = "Explore chords, scales, fingerings, and live intonation across all %d instruments." % mods.size()

	_sync_compat_tone_pills()


func _sync_compat_tone_pills() -> void:
	_wind_tone_pill = null
	if _studio_panes.has(_active_tab):
		var cur_mod: InstrumentModule = InstrumentRegistry.get_module(_active_tab)
		if cur_mod.get_category() == "wind":
			_wind_tone_pill = (_studio_panes[_active_tab] as Dictionary).get("tone_pill") as ToneCoachPill
	if _wind_tone_pill == null and _studio_panes.has(MusicTheory.INSTRUMENT_FLUTE):
		_wind_tone_pill = (_studio_panes[MusicTheory.INSTRUMENT_FLUTE] as Dictionary).get("tone_pill") as ToneCoachPill

	_trumpet_tone_pill = null
	if _studio_panes.has(MusicTheory.INSTRUMENT_TRUMPET):
		_trumpet_tone_pill = (_studio_panes[MusicTheory.INSTRUMENT_TRUMPET] as Dictionary).get("tone_pill") as ToneCoachPill


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _update_responsive_layout() -> void:
	var w: float = _effective_width()
	if _hdr_box != null:
		_hdr_box.vertical = (w < 600.0)
	_layout_tools_bar(w)
	if _studio_panes.has(_active_tab):
		var handle: Dictionary = _studio_panes[_active_tab] as Dictionary
		var resize_cb: Variant = handle.get("on_resize", Callable())
		if resize_cb is Callable and (resize_cb as Callable).is_valid():
			(resize_cb as Callable).call(w)


func refresh() -> void:
	_sync_registered_modules()
	if not _studio_panes.has(_active_tab):
		select_studio_tab(AppState.get_active_instrument())
		return
	var mod: InstrumentModule = InstrumentRegistry.get_module(_active_tab)
	if _inst_opt != null:
		var idx: int = _inst_ids.find(_active_tab)
		if idx >= 0:
			_inst_opt.select(idx)
		UITheme.style_option_button(_inst_opt, mod.get_color(), UITheme.TEXT_DARK, 14)
	var handle: Dictionary = _studio_panes[_active_tab] as Dictionary
	var act_cb: Variant = handle.get("on_activate", Callable())
	if act_cb is Callable and (act_cb as Callable).is_valid():
		(act_cb as Callable).call()
	_sync_compat_tone_pills()
	_update_responsive_layout()


func select_studio_tab(instrument_id: String) -> void:
	_sync_registered_modules()
	# Only pane mics stop here: switching instruments keeps the metronome / drone running
	_stop_pane_mics()

	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var resolved_id: String = mod.get_id()
	if not _studio_panes.has(resolved_id):
		var handles: Dictionary = mod.build_studio_pane(self, _build_pane_ctx())
		_studio_panes[resolved_id] = handles
	_active_tab = resolved_id

	if _inst_opt != null:
		var idx: int = _inst_ids.find(resolved_id)
		if idx >= 0:
			_inst_opt.select(idx)
		UITheme.style_option_button(_inst_opt, mod.get_color(), UITheme.TEXT_DARK, 14)

	for raw_pid in _studio_panes.keys():
		var pid: String = str(raw_pid)
		var entry: Dictionary = _studio_panes[pid] as Dictionary
		var root: Control = entry.get("root") as Control
		if root != null and is_instance_valid(root):
			root.visible = (pid == resolved_id)

	var active_handle: Dictionary = _studio_panes[resolved_id] as Dictionary
	var act_cb: Variant = active_handle.get("on_activate", Callable())
	if act_cb is Callable and (act_cb as Callable).is_valid():
		(act_cb as Callable).call()

	_sync_compat_tone_pills()
	_update_responsive_layout()


func stop_all_mics() -> void:
	# Called by PracticeHubScreen.stop_all() on every hub mode / main tab switch
	_stop_pane_mics()
	stop_practice_tools()


func _stop_pane_mics() -> void:
	if not _mic_active_inst.is_empty():
		MicPitchEngine.stop_listening()
		_mic_active_inst = ""
	for raw_pid in _studio_panes.keys():
		var entry: Dictionary = _studio_panes[raw_pid] as Dictionary
		var deact_cb: Variant = entry.get("on_deactivate", Callable())
		if deact_cb is Callable and (deact_cb as Callable).is_valid():
			(deact_cb as Callable).call()


func _on_pane_toggle_mic(inst_id: String, enabled: bool) -> void:
	if enabled:
		if not _mic_active_inst.is_empty() and _mic_active_inst != inst_id and _studio_panes.has(_mic_active_inst):
			var prev: Dictionary = _studio_panes[_mic_active_inst] as Dictionary
			var prev_deact: Variant = prev.get("on_deactivate", Callable())
			if prev_deact is Callable and (prev_deact as Callable).is_valid():
				(prev_deact as Callable).call()
		_mic_active_inst = inst_id
		MicPitchEngine.start_listening()
	else:
		if _mic_active_inst == inst_id:
			_mic_active_inst = ""
		MicPitchEngine.stop_listening()


func _toggle_active_pane_mic(fallback_id: String = "") -> void:
	var target_id: String = _active_tab if _studio_panes.has(_active_tab) else fallback_id
	if not _studio_panes.has(target_id):
		return
	var handle: Dictionary = _studio_panes[target_id] as Dictionary
	var btn: Variant = handle.get("mic_btn", null)
	if btn is Button and is_instance_valid(btn):
		(btn as Button).pressed.emit()


func _toggle_wind_mic() -> void:
	_toggle_active_pane_mic(MusicTheory.INSTRUMENT_FLUTE)


func _toggle_trumpet_mic() -> void:
	_toggle_active_pane_mic(MusicTheory.INSTRUMENT_TRUMPET)


func _on_pitch_updated(info: Dictionary) -> void:
	if not _studio_panes.has(_active_tab):
		return
	var handle: Dictionary = _studio_panes[_active_tab] as Dictionary
	var root: Control = handle.get("root") as Control
	if root == null or not is_instance_valid(root) or not root.visible:
		return
	var pitch_cb: Variant = handle.get("on_mic_pitch", Callable())
	if pitch_cb is Callable and (pitch_cb as Callable).is_valid():
		(pitch_cb as Callable).call(info)
