class_name PracticeStudioScreen
extends VBoxContainer

# Dynamic Instrument Free-Play Practice Studio powered by InstrumentRegistry:
# - Calm single header bar with warm compact OptionButton populated dynamically
#   from InstrumentRegistry.get_all_modules() (zero hardcoded instrument walls!)
# - Builds each instrument's studio pane via mod.build_studio_pane(self, ctx)
# - Strictly enforces the 3-tier instrument notation policy through each module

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

	_sync_registered_modules()

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	resized.connect(_update_responsive_layout)
	select_studio_tab(AppState.get_active_instrument())
	_update_responsive_layout()


func _exit_tree() -> void:
	if MicPitchEngine.pitch_updated.is_connected(_on_pitch_updated):
		MicPitchEngine.pitch_updated.disconnect(_on_pitch_updated)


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
	stop_all_mics()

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
