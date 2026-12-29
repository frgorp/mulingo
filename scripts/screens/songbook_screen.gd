class_name SongbookScreen
extends VBoxContainer

# Global Songbook — 22+ Fun Playable Songs Across 4 Progressive Levels & 8+ World Cultures!
# Supports ALL 9 instruments, Scroll View <-> Printed Page View, Two-Hand Piano (Both / RH / LH),
# A-B Bar Looper, Post-Song Trouble-Bars Coach, 3-Stage Reading Scaffolding (Guided / Bridge / Sight-Read),
# Wait-For-Me or Band Play-Along modes, Tempo Speed (65%/75%/85%/100%), live backing drums & bass,
# native USB/Bluetooth MIDI keyboards, and live acoustic tone coaching!
# Strictly enforces the 3-tier instrument notation policy (MusicTheory.get_notation_mode).

signal celebration_requested
signal choose_song_requested(current_song_id: String)
signal import_sheet_requested

var _level_filter: int = 0 # 0 = All, 1..4
var _region_filter: String = "all"
var _song_id: String = "hot_cross_groove"
var _wait_mode: bool = true # true = Wait For Me (learn at your own pace!), false = Play Along with Band!
var _speed_mult: float = 1.0 # 0.65, 0.75, 0.85, 1.0
var _band_on: bool = true
var _cue_stage: int = 0
var _hide_cues: bool = false
var _view_mode: String = "scroll" # "scroll" or "page" (forced to "scroll" for Singing)
var _hand_mode: String = "both" # "both", "rh", "lh" (Two-Hand Piano)

var _events: Array[Dictionary] = []
var _lh_events: Array[Dictionary] = []
var _key_signature: String = "C"
var _time_signature: String = "4/4"
var _prefer_flats: bool = false
var _beats_per_bar: int = 4

var _active_idx: int = 0
var _lh_active_idx: int = 0
var _is_playing: bool = false
var _current_beat: float = -4.0
var _last_tick: int = -99
var _hits: int = 0
var _combo: int = 0
var _mic_cooldown: float = 0.0

# Demo playback state (accurate rhythms + two-hand audio preview)
var _demo_playing: bool = false
var _demo_beat: float = 0.0
var _demo_end_beat: float = 0.0
var _demo_rh_triggered: Dictionary = {}
var _demo_lh_triggered: Dictionary = {}

# A-B Bar Looper & Post-Song Trouble-Bars Coach
var _loop_start_bar: int = -1
var _loop_end_bar: int = -1
var _loop_click_step: int = 0 # 0 = off, 1 = start bar chosen, 2 = range chosen
var _trouble_bars: Array[int] = []
var _bar_errors: Dictionary = {} # bar_idx (int) -> error count (int)

var _hdr_box: BoxContainer
var _hdr_actions: HFlowContainer
var _song_title_lbl: Label
var _song_meta_lbl: Label
var _choose_song_btn: Button
var _view_btn: Button
var _hand_btn: Button
var _mode_btn: Button
var _speed_btn: Button
var _loop_btn: Button
var _band_btn: Button
var _cue_btn: Button
var _play_btn: Button
var _play_lane: SongPlayAlongWidget
var _page_view: SheetPageWidget
var _tone_pill: ToneCoachPill
var _result_card: PanelContainer
var _result_inner: VBoxContainer
var _inst_stage: VBoxContainer
var _stage_split: BoxContainer
var _stage_side: Control
var _active_inst_built: String = ""

var _piano: PianoWidget
var _guitar: GuitarFretboardWidget
var _ukulele: UkuleleFretboardWidget
var _bowed: BowedStringWidget
var _wind: WindFingeringWidget
var _trumpet: TrumpetValveWidget
var _staff: StaffWidget
var _meter: PitchMeterWidget


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_cue_stage = AppState.get_cue_stage()
	_hide_cues = (_cue_stage >= AppState.CUE_STAGE_SIGHT_READ)
	_build_ui()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	MidiInputEngine.note_on.connect(_on_midi_note_on)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func refresh() -> void:
	var inst: String = AppState.get_active_instrument()
	var app_stage: int = AppState.get_cue_stage()
	var stage_changed: bool = (app_stage != _cue_stage)
	if stage_changed:
		_cue_stage = app_stage
		_hide_cues = (_cue_stage >= AppState.CUE_STAGE_SIGHT_READ)
		_refresh_cue_btn()

	if inst != _active_inst_built:
		_rebuild_instrument_stage()
		_reload_song_events()
	elif stage_changed:
		_rebuild_instrument_stage()
		_sync_notation_widgets()
		_sync_active_note_guides()
	else:
		_refresh_toolbar_visibility()
		_apply_view_mode_visibility()

	_update_choose_song_label()
	_update_responsive_layout()


func set_view_mode(mode: String) -> void:
	var clean: String = mode.strip_edges().to_lower()
	_view_mode = "page" if clean == "page" else "scroll"
	_apply_view_mode_visibility()
	_refresh_view_btn()


func get_view_mode() -> String:
	var inst: String = AppState.get_active_instrument()
	if MusicTheory.get_notation_mode(inst) == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		return "scroll"
	return _view_mode


func set_hand_mode(mode: String) -> void:
	var clean: String = mode.strip_edges().to_lower()
	if clean == "rh" or clean == "lh" or clean == "both":
		_hand_mode = clean
	else:
		_hand_mode = "both"
	_refresh_hand_btn()
	_sync_piano_range()
	_sync_notation_widgets()
	_sync_active_note_guides()


func get_hand_mode() -> String:
	return _hand_mode


func set_loop_bars(start_b: int, end_b: int) -> void:
	var total: int = _get_total_bars()
	if start_b < 0 or end_b < 0 or total <= 0:
		clear_loop()
		return
	_loop_start_bar = clampi(mini(start_b, end_b), 0, total - 1)
	_loop_end_bar = clampi(maxi(start_b, end_b), _loop_start_bar, total - 1)
	_loop_click_step = 2
	_refresh_loop_btn()
	_sync_notation_widgets()


func clear_loop() -> void:
	_loop_start_bar = -1
	_loop_end_bar = -1
	_loop_click_step = 0
	_refresh_loop_btn()
	_sync_notation_widgets()


func drill_bars(start_bar: int, end_bar: int, speed: float = 0.75) -> void:
	set_view_mode("page")
	set_loop_bars(start_bar, end_bar)
	_speed_mult = clampf(speed, 0.5, 1.25)
	_refresh_speed_btn()
	start_song()


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _sync_flow_min_width(flow: HFlowContainer, single_row: bool) -> void:
	if flow == null:
		return
	if not single_row:
		flow.custom_minimum_size.x = 0.0
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var h_sep: int = flow.get_theme_constant("h_separation")
	var total_w: float = 0.0
	var count: int = 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _update_responsive_layout() -> void:
	var w: float = _effective_width()
	var compact_hdr: bool = (w < 680.0)
	if _hdr_box != null:
		_hdr_box.vertical = compact_hdr
	_sync_flow_min_width(_hdr_actions, not compact_hdr)

	var stack_stage: bool = (w < 720.0)
	if is_instance_valid(_stage_split):
		_stage_split.vertical = stack_stage
	if is_instance_valid(_stage_side):
		_stage_side.custom_minimum_size.x = 0.0 if stack_stage else 250.0
	_sync_piano_range()


func _build_ui() -> void:
	# --- CALM, UNIFIED SINGLE-CARD STORYBOOK SONG STAGE ---
	var stage_card := PanelContainer.new()
	stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true)
	st_sb.content_margin_top = 12
	st_sb.content_margin_bottom = 12
	st_sb.content_margin_left = 14
	st_sb.content_margin_right = 14
	stage_card.add_theme_stylebox_override("panel", st_sb)
	add_child(stage_card)

	var stv := VBoxContainer.new()
	stv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stv.add_theme_constant_override("separation", 10)
	stage_card.add_child(stv)

	# Row 1: Current Song Title + Choose Song Dialog + Import Sheet + PLAY!
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_box.add_theme_constant_override("separation", 10)
	stv.add_child(_hdr_box)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(tv)

	_song_title_lbl = UITheme.make_heading("", 19, UITheme.TEXT_DARK)
	_song_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_song_title_lbl)

	_song_meta_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	tv.add_child(_song_meta_lbl)

	_hdr_actions = HFlowContainer.new()
	_hdr_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_actions.add_theme_constant_override("h_separation", 8)
	_hdr_actions.add_theme_constant_override("v_separation", 6)
	_hdr_box.add_child(_hdr_actions)

	_choose_song_btn = Button.new()
	_choose_song_btn.text = "Choose Song (22) ▾"
	_choose_song_btn.custom_minimum_size = Vector2(0, 42)
	_choose_song_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_choose_song_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_choose_song_btn.pressed.connect(func(): choose_song_requested.emit(_song_id))
	_hdr_actions.add_child(_choose_song_btn)

	var import_btn := Button.new()
	import_btn.text = "+ Import Sheet"
	import_btn.custom_minimum_size = Vector2(0, 42)
	import_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(import_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	import_btn.pressed.connect(func(): import_sheet_requested.emit())
	_hdr_actions.add_child(import_btn)

	_play_btn = Button.new()
	_play_btn.text = "▶ PLAY SONG"
	_play_btn.custom_minimum_size = Vector2(142, 42)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	_hdr_actions.add_child(_play_btn)

	# Row 2: Softened Secondary Practice Controls (wraps gracefully on mobile, 1 row on tablet)
	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 6)
	stv.add_child(ctrl_row)

	var demo_btn := Button.new()
	demo_btn.text = "Hear Demo"
	demo_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(demo_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	demo_btn.pressed.connect(_play_demo)
	ctrl_row.add_child(demo_btn)

	_view_btn = Button.new()
	_view_btn.custom_minimum_size = Vector2(0, 38)
	_view_btn.tooltip_text = "Switch between Scrolling Ribbon and Printed Multi-System Page View"
	_view_btn.pressed.connect(func():
		set_view_mode("page" if _view_mode == "scroll" else "scroll")
	)
	ctrl_row.add_child(_view_btn)
	_refresh_view_btn()

	_hand_btn = Button.new()
	_hand_btn.custom_minimum_size = Vector2(0, 38)
	_hand_btn.tooltip_text = "Piano Hand Focus: Both Hands, Right Hand (Treble), or Left Hand (Bass)"
	_hand_btn.pressed.connect(func():
		if _hand_mode == "both":
			set_hand_mode("rh")
		elif _hand_mode == "rh":
			set_hand_mode("lh")
		else:
			set_hand_mode("both")
	)
	ctrl_row.add_child(_hand_btn)
	_refresh_hand_btn()

	_mode_btn = Button.new()
	_mode_btn.text = "Mode: Wait For Me"
	_mode_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_mode_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, 13)
	_mode_btn.pressed.connect(func():
		_wait_mode = not _wait_mode
		_mode_btn.text = "Mode: Wait For Me" if _wait_mode else "Mode: Play Along"
		if _wait_mode:
			UITheme.style_soft_button(_mode_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, 13)
		else:
			UITheme.style_soft_button(_mode_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)
		_sync_notation_widgets()
	)
	ctrl_row.add_child(_mode_btn)

	_speed_btn = Button.new()
	_speed_btn.custom_minimum_size = Vector2(0, 38)
	_speed_btn.pressed.connect(func():
		if _speed_mult > 0.92:
			_speed_mult = 0.65
		elif _speed_mult < 0.70:
			_speed_mult = 0.75
		elif _speed_mult < 0.80:
			_speed_mult = 0.85
		else:
			_speed_mult = 1.0
		_refresh_speed_btn()
	)
	ctrl_row.add_child(_speed_btn)
	_refresh_speed_btn()

	_loop_btn = Button.new()
	_loop_btn.custom_minimum_size = Vector2(0, 38)
	_loop_btn.tooltip_text = "Toggle A-B Bar Loop (or tap bars in Page View to pick start & end bars)"
	_loop_btn.pressed.connect(_on_loop_btn_pressed)
	ctrl_row.add_child(_loop_btn)
	_refresh_loop_btn()

	_band_btn = Button.new()
	_band_btn.text = "Band: ON"
	_band_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_band_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13)
	_band_btn.pressed.connect(func():
		_band_on = not _band_on
		_band_btn.text = "Band: ON" if _band_on else "Band: OFF"
		if _band_on:
			UITheme.style_soft_button(_band_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13)
		else:
			UITheme.style_soft_button(_band_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13)
	)
	ctrl_row.add_child(_band_btn)

	_cue_btn = Button.new()
	_cue_btn.custom_minimum_size = Vector2(0, 38)
	_cue_btn.tooltip_text = "Cycle Reading Cues: Guided (Colors) -> Bridge (Black Ink) -> Sight-Read (Staff Only)"
	_cue_btn.pressed.connect(func():
		var next_stage: int = (AppState.get_cue_stage() + 1) % 3
		AppState.set_cue_stage(next_stage)
		_cue_stage = next_stage
		_hide_cues = (_cue_stage >= AppState.CUE_STAGE_SIGHT_READ)
		_refresh_cue_btn()
		_rebuild_instrument_stage()
		_sync_notation_widgets()
		_sync_active_note_guides()
	)
	ctrl_row.add_child(_cue_btn)
	_refresh_cue_btn()

	# Scrolling Note Lane / Vocal Pitch Bar
	_play_lane = SongPlayAlongWidget.new()
	_play_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stv.add_child(_play_lane)
	_play_lane.custom_minimum_size = Vector2(0, 152)

	# Printed Multi-System Page View Sheet Music (mutually exclusive with _play_lane; never shown for Singing!)
	_page_view = SheetPageWidget.new()
	_page_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_view.visible = false
	_page_view.bar_clicked.connect(_on_page_bar_clicked)
	stv.add_child(_page_view)

	# Calm 1-line Acoustic Tone Coach pill (auto-hides unless a real mic technique tip fires; NOT a pitch bar!)
	_tone_pill = ToneCoachPill.new()
	_tone_pill.auto_hide_when_good = true
	_tone_pill.set_idle()
	_tone_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stv.add_child(_tone_pill)

	# Celebration Banner (hidden until song finishes)
	_result_card = PanelContainer.new()
	_result_card.visible = false
	_result_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF9EA"), UITheme.YELLOW, 16, 2, 3))
	stv.add_child(_result_card)
	_result_inner = VBoxContainer.new()
	_result_inner.add_theme_constant_override("separation", 6)
	_result_card.add_child(_result_inner)

	# Active Instrument Stage
	_inst_stage = VBoxContainer.new()
	_inst_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_stage.add_theme_constant_override("separation", 8)
	stv.add_child(_inst_stage)

	_rebuild_instrument_stage()


func _refresh_view_btn() -> void:
	if _view_btn == null:
		return
	var eff_mode: String = get_view_mode()
	if eff_mode == "page":
		_view_btn.text = "View: Page"
		UITheme.style_soft_button(_view_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
	else:
		_view_btn.text = "View: Scroll"
		UITheme.style_soft_button(_view_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)


func _refresh_hand_btn() -> void:
	if _hand_btn == null:
		return
	match _hand_mode:
		"rh":
			_hand_btn.text = "Hands: RH"
			UITheme.style_soft_button(_hand_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
		"lh":
			_hand_btn.text = "Hands: LH"
			UITheme.style_soft_button(_hand_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)
		_:
			_hand_btn.text = "Hands: Both"
			UITheme.style_soft_button(_hand_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)


func _refresh_speed_btn() -> void:
	if _speed_btn == null:
		return
	_speed_btn.text = "Speed: %d%%" % int(round(_speed_mult * 100.0))
	if _speed_mult < 0.95:
		UITheme.style_soft_button(_speed_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13)
	else:
		UITheme.style_soft_button(_speed_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)


func _refresh_loop_btn() -> void:
	if _loop_btn == null:
		return
	if _has_valid_loop():
		if _loop_start_bar == _loop_end_bar:
			_loop_btn.text = "Loop: Bar %d ✕" % (_loop_start_bar + 1)
		else:
			_loop_btn.text = "Loop: Bars %d–%d ✕" % [_loop_start_bar + 1, _loop_end_bar + 1]
		UITheme.style_soft_button(_loop_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13)
	else:
		_loop_btn.text = "Loop: Off"
		UITheme.style_soft_button(_loop_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)


func _refresh_cue_btn() -> void:
	if _cue_btn == null:
		return
	var stage: int = clampi(_cue_stage, AppState.CUE_STAGE_GUIDED, AppState.CUE_STAGE_SIGHT_READ)
	if stage == AppState.CUE_STAGE_SIGHT_READ:
		_cue_btn.text = "Sight-Read"
		UITheme.style_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13, 12)
	elif stage == AppState.CUE_STAGE_BRIDGE:
		_cue_btn.text = "Cues: Bridge"
		UITheme.style_soft_button(_cue_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13)
	else:
		_cue_btn.text = "Cues: Guided"
		UITheme.style_soft_button(_cue_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)


func _refresh_toolbar_visibility() -> void:
	var inst: String = AppState.get_active_instrument()
	var is_voice: bool = (MusicTheory.get_notation_mode(inst) == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	if _view_btn != null:
		_view_btn.visible = not is_voice
	if _loop_btn != null:
		_loop_btn.visible = not is_voice
	if _hand_btn != null:
		_hand_btn.visible = (inst == MusicTheory.INSTRUMENT_PIANO) and (not _lh_events.is_empty())
	_refresh_view_btn()
	_refresh_hand_btn()
	_refresh_loop_btn()


func _apply_view_mode_visibility() -> void:
	if _play_lane == null or _page_view == null:
		return
	var inst: String = AppState.get_active_instrument()
	var is_voice: bool = (MusicTheory.get_notation_mode(inst) == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	var show_page: bool = (not is_voice) and (_view_mode == "page")
	_play_lane.visible = not show_page
	_page_view.visible = show_page


func _update_choose_song_label() -> void:
	if _choose_song_btn != null:
		_choose_song_btn.text = "Choose Song (%d) ▾" % SongbookCatalog.get_all_songs().size()
		_update_responsive_layout()


func _has_valid_loop() -> bool:
	return _loop_start_bar >= 0 and _loop_end_bar >= _loop_start_bar


func _get_total_bars() -> int:
	if _page_view != null:
		var tb: int = _page_view.get_total_bars()
		if tb > 0:
			return tb
	var bpb: int = maxi(2, _beats_per_bar)
	var max_end: float = 0.0
	for ev in _events:
		max_end = maxf(max_end, float(ev.get("beat", 0.0)) + float(ev.get("dur", ev.get("beats", 1.0))))
	for lh_ev in _lh_events:
		max_end = maxf(max_end, float(lh_ev.get("beat", 0.0)) + float(lh_ev.get("dur", lh_ev.get("beats", 1.0))))
	return maxi(1, int(ceil(maxf(0.001, max_end - 0.001) / float(bpb))))


static func _is_rest_event(ev: Dictionary) -> bool:
	if bool(ev.get("is_rest", false)):
		return true
	if ev.has("midis"):
		var raw_ms: Array = ev["midis"]
		if not raw_ms.is_empty():
			return false
	return int(ev.get("midi", -1)) < 0


static func _event_midis(ev: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if _is_rest_event(ev):
		return out
	if ev.has("midis"):
		var raw_ms: Array = ev["midis"]
		for rm in raw_ms:
			var mv: int = int(rm)
			if mv >= 0:
				out.append(mv)
	if out.is_empty():
		var m: int = int(ev.get("midi", -1))
		if m >= 0:
			out.append(m)
	out.sort()
	return out


func _skip_rests_from(ev_list: Array[Dictionary], start_idx: int) -> int:
	var idx: int = maxi(0, start_idx)
	while idx < ev_list.size() and _is_rest_event(ev_list[idx]):
		idx += 1
	return idx


func _first_playable_index_at_beat(ev_list: Array[Dictionary], target_beat: float) -> int:
	for i in range(ev_list.size()):
		var ev: Dictionary = ev_list[i]
		if _is_rest_event(ev):
			continue
		if float(ev.get("beat", 0.0)) >= target_beat - 0.02:
			return i
	return ev_list.size()


func _is_lh_only_focus() -> bool:
	return AppState.get_active_instrument() == MusicTheory.INSTRUMENT_PIANO and _hand_mode == "lh" and not _lh_events.is_empty()


func _on_page_bar_clicked(bar_idx: int) -> void:
	var total: int = _get_total_bars()
	if total <= 0:
		return
	var b: int = clampi(bar_idx, 0, total - 1)
	if _loop_start_bar < 0 or _loop_click_step == 0:
		_loop_start_bar = b
		_loop_end_bar = b
		_loop_click_step = 1
	elif _loop_click_step == 1:
		if b < _loop_start_bar:
			_loop_end_bar = _loop_start_bar
			_loop_start_bar = b
		else:
			_loop_end_bar = b
		_loop_click_step = 2
	else:
		_loop_start_bar = -1
		_loop_end_bar = -1
		_loop_click_step = 0
	AudioEngine.play_sfx_tap()
	_refresh_loop_btn()
	_sync_notation_widgets()
	if _is_playing and _has_valid_loop():
		var loop_start_beat: float = float(_loop_start_bar * _beats_per_bar)
		var loop_end_beat: float = float((_loop_end_bar + 1) * _beats_per_bar)
		if _current_beat < loop_start_beat or _current_beat >= loop_end_beat:
			_wrap_to_loop_start()


func _on_loop_btn_pressed() -> void:
	if _has_valid_loop():
		clear_loop()
	else:
		var total: int = _get_total_bars()
		var cur_bar: int = clampi(int(floor(maxf(0.0, _current_beat) / float(maxi(2, _beats_per_bar)))), 0, maxi(0, total - 1))
		var end_b: int = mini(maxi(0, total - 1), cur_bar + 1)
		set_loop_bars(cur_bar, end_b)
	AudioEngine.play_sfx_tap()


func _select_song(song_id: String) -> void:
	stop_song()
	_song_id = song_id
	_result_card.visible = false
	_loop_start_bar = -1
	_loop_end_bar = -1
	_loop_click_step = 0
	_trouble_bars.clear()
	_bar_errors.clear()

	var song: Dictionary = SongbookCatalog.get_song(song_id)
	var rec_inst_id: String = str(song.get("recommended_inst", MusicTheory.INSTRUMENT_PIANO))
	var rec_name: String = str(MusicTheory.INSTRUMENTS.get(rec_inst_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])["name"])
	_song_title_lbl.text = "%s  —  %s (Lv %d)" % [str(song["title"]), str(song["culture"]), int(song["level"])]
	_song_meta_lbl.text = "%s  |  Great on %s (playable on all 9 instruments) — %s" % [str(song["scale_tag"]), rec_name, str(song["story"])]
	_reload_song_events()
	_update_choose_song_label()


func _reload_song_events() -> void:
	var inst: String = AppState.get_active_instrument()
	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	_events = SongbookCatalog.build_playable_events(_song_id, inst)
	if inst == MusicTheory.INSTRUMENT_PIANO:
		_lh_events = SongbookCatalog.build_lh_events(_song_id, inst)
	else:
		_lh_events = []

	_key_signature = str(song.get("key_signature", "C"))
	_time_signature = str(song.get("time_signature", "4/4"))
	_beats_per_bar = maxi(2, int(song.get("beats_per_bar", 4)))
	var ks_info: Dictionary = MusicTheory.get_key_signature_info(_key_signature)
	_prefer_flats = bool(song.get("prefer_flats", false)) or bool(ks_info.get("prefer_flats", false))

	_active_idx = _skip_rests_from(_events, 0)
	_lh_active_idx = _skip_rests_from(_lh_events, 0)
	_hits = 0
	_combo = 0
	_current_beat = 0.0

	_play_lane.set_instrument(inst)
	_page_view.set_instrument(inst)
	_play_lane.level_num = int(song.get("level", 1))
	_play_lane.culture_text = str(song.get("culture", "")).split(" /")[0]
	_play_lane.hits = 0
	_play_lane.combo = 0

	_sync_notation_widgets()
	_refresh_toolbar_visibility()
	_apply_view_mode_visibility()

	var clef: String = _play_lane.get_active_clef()
	var lane_h: float = 176.0 if MusicTheory.get_notation_mode(inst) == MusicTheory.NOTATION_PITCH_BAR_ONLY else (190.0 if clef == "grand" else 166.0)
	_play_lane.custom_minimum_size = Vector2(0, lane_h)
	_sync_piano_range()
	_sync_active_note_guides()


func _sync_notation_widgets() -> void:
	var use_color: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED) and AppState.get_color_keys_enabled()
	if _play_lane != null:
		_play_lane.events = _events
		_play_lane.lh_events = _lh_events
		_play_lane.key_signature = _key_signature
		_play_lane.time_signature = _time_signature
		_play_lane.prefer_flats = _prefer_flats
		_play_lane.beats_per_bar = _beats_per_bar
		_play_lane.active_idx = _active_idx
		_play_lane.current_beat = _current_beat
		_play_lane.is_running = _is_playing or _demo_playing
		_play_lane.wait_mode = _wait_mode and (not _demo_playing)
		_play_lane.set_cue_stage(_cue_stage)
		_play_lane.color_notes = use_color
		_play_lane.hits = _hits
		_play_lane.combo = _combo
		_play_lane.queue_redraw()

	if _page_view != null:
		_page_view.events = _events
		_page_view.lh_events = _lh_events
		_page_view.key_signature = _key_signature
		_page_view.time_signature = _time_signature
		_page_view.prefer_flats = _prefer_flats
		_page_view.beats_per_bar = _beats_per_bar
		_page_view.active_idx = _active_idx
		_page_view.current_beat = _current_beat
		_page_view.is_running = _is_playing or _demo_playing
		_page_view.wait_mode = _wait_mode and (not _demo_playing) and (not _is_lh_only_focus())
		_page_view.set_cue_stage(_cue_stage)
		_page_view.color_notes = use_color
		_page_view.set_hand_mode(_hand_mode)
		if _has_valid_loop():
			_page_view.set_loop_bars(_loop_start_bar, _loop_end_bar)
		else:
			_page_view.clear_loop()
		_page_view.set_trouble_bars(_trouble_bars)
		_page_view.queue_redraw()


func _sync_piano_range() -> void:
	if _piano == null:
		return
	var wide: bool = _effective_width() >= 760.0
	if _hand_mode == "lh" and not _lh_events.is_empty():
		_piano.set_range(36, 64 if wide else 60)
	elif wide:
		var max_rh: int = 76
		for ev in _events:
			if not _is_rest_event(ev):
				max_rh = maxi(max_rh, int(ev.get("midi", 60)))
		var lo_m: int = 43 if (_hand_mode == "both" and not _lh_events.is_empty()) else 48
		_piano.set_range(lo_m, mini(81, maxi(76, max_rh)))
	else:
		_piano.set_range(48, 76)


func _rebuild_instrument_stage() -> void:
	for c in _inst_stage.get_children():
		c.queue_free()

	_piano = null
	_guitar = null
	_ukulele = null
	_bowed = null
	_wind = null
	_trumpet = null
	_staff = null
	_meter = null
	_stage_split = null
	_stage_side = null
	if _tone_pill != null:
		_tone_pill.reset()

	var inst_id: String = AppState.get_active_instrument()
	_active_inst_built = inst_id
	var guided_cues: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED)
	if _play_lane != null:
		_play_lane.set_instrument(inst_id)
		_play_lane.set_cue_stage(_cue_stage)
	if _page_view != null:
		_page_view.set_instrument(inst_id)
		_page_view.set_cue_stage(_cue_stage)

	var nmode: String = MusicTheory.get_notation_mode(inst_id)

	# SIGHT-READING MODE (cue_stage == 2): Hide on-screen keys/diagrams; keep sheet music above!
	# Strictly enforces 3-tier instrument notation policy (NEVER add _meter for set-pitch instruments!).
	if _hide_cues:
		if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)
			_inst_stage.add_child(UITheme.make_label("Sing into your mic and match the glowing pitch bar above!", 13, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
		elif nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)
			_inst_stage.add_child(UITheme.make_label("Sight-Reading Mode: Read the black-ink sheet music above & watch the thin intonation bar!", 13, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
		else:
			_inst_stage.add_child(UITheme.make_label("Sight-Reading Mode: Read the black-ink sheet music above and play on your real instrument (Mic), MIDI keyboard, or keys!", 14, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
		_refresh_toolbar_visibility()
		_apply_view_mode_visibility()
		_sync_active_note_guides()
		return

	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			_piano = PianoWidget.new()
			_piano.custom_minimum_size = Vector2(0, 168)
			_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_piano.color_keys = guided_cues and AppState.get_color_keys_enabled()
			_piano.show_labels = guided_cues
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(midi: int): _handle_played_midi(midi))
			_inst_stage.add_child(_piano)
			_sync_piano_range()

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_split = hb

			_guitar = GuitarFretboardWidget.new()
			_guitar.mode = "free_play"
			_guitar.show_string_names = guided_cues
			_guitar.set_fret_window(1, 5)
			_guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_guitar.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _handle_played_midi(midi))
			hb.add_child(_guitar)
			_guitar.custom_minimum_size = Vector2(0, 195)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.alignment = BoxContainer.ALIGNMENT_CENTER
			rv.add_theme_constant_override("separation", 10)
			hb.add_child(rv)
			_stage_side = rv

			rv.add_child(UITheme.make_label("Read the sheet music above — pluck any fret or strum the chord!", 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

			var strum_b := Button.new()
			strum_b.text = "STRUM CURRENT CHORD / ADVANCE"
			strum_b.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(strum_b, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
			strum_b.pressed.connect(_strum_current_chord)
			rv.add_child(strum_b)

		MusicTheory.INSTRUMENT_UKULELE:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_split = hb

			_ukulele = UkuleleFretboardWidget.new()
			_ukulele.mode = "free_play"
			_ukulele.show_string_names = guided_cues
			_ukulele.set_fret_window(1, 5)
			_ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_ukulele.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _handle_played_midi(midi))
			hb.add_child(_ukulele)
			_ukulele.custom_minimum_size = Vector2(0, 195)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.alignment = BoxContainer.ALIGNMENT_CENTER
			rv.add_theme_constant_override("separation", 10)
			hb.add_child(rv)
			_stage_side = rv

			rv.add_child(UITheme.make_label("Read the sheet music above — pluck any fret or strum the ukulele chord!", 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

			var strum_b := Button.new()
			strum_b.text = "STRUM CURRENT UKULELE CHORD"
			strum_b.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(strum_b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			strum_b.pressed.connect(_strum_current_chord)
			rv.add_child(strum_b)

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			# Variable string instruments: Sheet music above + THIN 44px pitch bar + fingerboard!
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)

			_bowed = BowedStringWidget.new()
			_bowed.set_instrument(inst_id)
			_bowed.show_finger_tapes = guided_cues
			_bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bowed.note_tapped.connect(func(midi: int): _handle_played_midi(midi))
			_inst_stage.add_child(_bowed)
			_bowed.custom_minimum_size = Vector2(0, 172)

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			# Set-pitch wind instruments: Sheet music above + fingering diagram (NO pitch bar!)
			_wind = WindFingeringWidget.new()
			_wind.set_instrument(inst_id)
			_wind.show_fingering = guided_cues
			_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_wind.note_played.connect(func(midi: int): _handle_played_midi(midi))
			_inst_stage.add_child(_wind)
			_wind.custom_minimum_size = Vector2(0, 158)

		MusicTheory.INSTRUMENT_TRUMPET:
			# Set-pitch brass instrument: Sheet music above + 3-valve diagram (NO pitch bar!)
			_trumpet = TrumpetValveWidget.new()
			_trumpet.mode = "diagram"
			_trumpet.show_guide = guided_cues
			_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_trumpet.note_blown.connect(func(midi: int, _v: Array): _handle_played_midi(midi))
			_inst_stage.add_child(_trumpet)
			_trumpet.custom_minimum_size = Vector2(0, 162)

		MusicTheory.INSTRUMENT_VOICE:
			# Singing ONLY: Scrolling vocal pitch bar above (displays note & solfege!) + pitch meter (NO staff!)
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.tolerance_cents = 30.0
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.custom_minimum_size = Vector2(0, 126)

			var vrow := HFlowContainer.new()
			vrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vrow.alignment = FlowContainer.ALIGNMENT_CENTER
			vrow.add_theme_constant_override("h_separation", 10)
			vrow.add_theme_constant_override("v_separation", 8)
			_inst_stage.add_child(vrow)

			var ref_btn := Button.new()
			ref_btn.text = "Hear Target Note"
			ref_btn.custom_minimum_size = Vector2(0, 44)
			UITheme.style_soft_button(ref_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
			ref_btn.pressed.connect(func():
				var tm: int = _get_current_target_midi()
				if tm >= 0:
					AudioEngine.play_note(tm, 0.9, "voice", 0.9)
			)
			vrow.add_child(ref_btn)

			var tap_btn := Button.new()
			tap_btn.text = "Quiet Room: Advance Note"
			tap_btn.custom_minimum_size = Vector2(0, 44)
			UITheme.style_soft_button(tap_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13)
			tap_btn.pressed.connect(func():
				var tm: int = _get_current_target_midi()
				if tm >= 0:
					AudioEngine.play_note(tm, 0.65, "voice", 0.85)
					_handle_played_midi(tm)
			)
			vrow.add_child(tap_btn)

	_refresh_toolbar_visibility()
	_apply_view_mode_visibility()
	_update_responsive_layout()
	_sync_active_note_guides()


func _get_current_target_midi() -> int:
	if _is_lh_only_focus():
		var l_idx: int = _skip_rests_from(_lh_events, _lh_active_idx)
		if l_idx < _lh_events.size():
			return int(_lh_events[l_idx].get("midi", -1))
		return -1
	var r_idx: int = _skip_rests_from(_events, _active_idx)
	if r_idx < _events.size():
		return int(_events[r_idx].get("midi", -1))
	return -1


func _sync_active_note_guides() -> void:
	var inst_id: String = AppState.get_active_instrument()
	var guided_cues: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED)

	if _is_lh_only_focus():
		var l_idx: int = _skip_rests_from(_lh_events, _lh_active_idx)
		if l_idx >= _lh_events.size():
			return
		var lh_cur: Dictionary = _lh_events[l_idx]
		var lh_midis: Array[int] = _event_midis(lh_cur)
		if _piano != null:
			_piano.set_guides(lh_midis if guided_cues else [])
		return

	if _events.is_empty():
		return
	var idx: int = _skip_rests_from(_events, _active_idx)
	if idx >= _events.size():
		return
	var cur: Dictionary = _events[idx]
	var target_m: int = int(cur["midi"])
	var target_beat: float = float(cur.get("beat", 0.0))

	if _piano != null:
		if not guided_cues:
			_piano.set_guides([])
		else:
			var guides: Array[int] = _event_midis(cur)
			if _hand_mode == "both" and not _lh_events.is_empty():
				for lh_ev in _lh_events:
					if _is_rest_event(lh_ev):
						continue
					if absf(float(lh_ev.get("beat", -99.0)) - target_beat) < 0.12:
						for lm in _event_midis(lh_ev):
							if not guides.has(lm):
								guides.append(lm)
						break
			_piano.set_guides(guides)
	if _guitar != null:
		_guitar.chord_title = "Next: %s (Chord: %s)" % [str(cur["label"]), str(cur["chord"])] if guided_cues else "Chord: %s" % str(cur["chord"])
		_guitar.queue_redraw()
	if _ukulele != null:
		_ukulele.chord_title = "Next: %s (Chord: %s)" % [str(cur["label"]), str(cur["chord"])] if guided_cues else "Chord: %s" % str(cur["chord"])
		_ukulele.queue_redraw()
	if _bowed != null:
		_bowed.set_target_note(target_m)
	if _wind != null:
		_wind.set_target_note(target_m)
	if _trumpet != null:
		_trumpet.set_target_note(target_m, true)
	if _meter != null:
		_meter.set_target_midi(target_m, inst_id)
	if _staff != null:
		var cl: String = "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if (inst_id == MusicTheory.INSTRUMENT_PIANO and target_m < 60) else "treble")
		var next_slice: Array[int] = []
		for k in range(idx, _events.size()):
			if _is_rest_event(_events[k]):
				continue
			next_slice.append(int(_events[k]["midi"]))
			if next_slice.size() >= 5:
				break
		_staff.show_notes(next_slice, cl)


func _play_demo() -> void:
	stop_song()
	if _events.is_empty() and _lh_events.is_empty():
		return
	var start_b: float = float(_loop_start_bar * _beats_per_bar) if _has_valid_loop() else 0.0
	var max_span: float = float((_loop_end_bar - _loop_start_bar + 1) * _beats_per_bar) if _has_valid_loop() else float(_beats_per_bar * 4)
	_demo_playing = true
	_demo_beat = start_b
	_demo_end_beat = start_b + max_span
	_demo_rh_triggered.clear()
	_demo_lh_triggered.clear()
	_current_beat = start_b
	_sync_notation_widgets()
	# Trigger beat-0 notes immediately so audio starts with zero frame lag!
	_fire_demo_events_at(_demo_beat)


func _fire_demo_events_at(beat_now: float) -> void:
	var inst: String = AppState.get_active_instrument()
	var tim: String = str(MusicTheory.INSTRUMENTS[inst]["timbre"])
	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	var sec_per_beat: float = 60.0 / maxf(45.0, float(song.get("bpm", 96)) * _speed_mult)

	if _hand_mode != "lh" or _lh_events.is_empty():
		for i in range(_events.size()):
			if _demo_rh_triggered.has(i):
				continue
			var ev: Dictionary = _events[i]
			var eb: float = float(ev.get("beat", 0.0))
			if eb < _demo_beat - 0.5:
				_demo_rh_triggered[i] = true
				continue
			if eb <= beat_now + 0.02:
				_demo_rh_triggered[i] = true
				_active_idx = i
				if not _is_rest_event(ev):
					var dur_sec: float = clampf(float(ev.get("dur", 1.0)) * sec_per_beat * 0.92, 0.16, 2.2)
					var ms: Array[int] = _event_midis(ev)
					if ms.size() >= 2:
						AudioEngine.play_chord(ms, dur_sec, tim, 0.01)
					elif ms.size() == 1:
						AudioEngine.play_note(ms[0], dur_sec, tim, 0.82)

	if inst == MusicTheory.INSTRUMENT_PIANO and not _lh_events.is_empty() and _hand_mode != "rh":
		for j in range(_lh_events.size()):
			if _demo_lh_triggered.has(j):
				continue
			var lh_ev: Dictionary = _lh_events[j]
			var lb: float = float(lh_ev.get("beat", 0.0))
			if lb < _demo_beat - 0.5:
				_demo_lh_triggered[j] = true
				continue
			if lb <= beat_now + 0.02:
				_demo_lh_triggered[j] = true
				if not _is_rest_event(lh_ev):
					var ldur_sec: float = clampf(float(lh_ev.get("dur", 1.0)) * sec_per_beat * 0.92, 0.18, 2.4)
					var lms: Array[int] = _event_midis(lh_ev)
					if lms.size() >= 2:
						AudioEngine.play_chord(lms, ldur_sec, "piano", 0.012)
					elif lms.size() == 1:
						AudioEngine.play_note(lms[0], ldur_sec, "piano", 0.62)


func _strum_current_chord() -> void:
	if _events.is_empty():
		return
	var idx: int = _skip_rests_from(_events, _active_idx)
	if idx >= _events.size():
		return
	var ch: String = str(_events[idx]["chord"])
	var inst: String = AppState.get_active_instrument()
	if inst == MusicTheory.INSTRUMENT_UKULELE:
		AudioEngine.play_ukulele_chord(ch, 1.0)
	else:
		AudioEngine.play_guitar_chord(ch, 1.0)
	_handle_played_midi(int(_events[idx]["midi"]))


func _toggle_play() -> void:
	if _is_playing:
		stop_song()
	else:
		start_song()


func start_song() -> void:
	_demo_playing = false
	_result_card.visible = false
	_bar_errors.clear()
	_reload_song_events()
	_is_playing = true
	_hits = 0
	_combo = 0

	var play_start_beat: float = float(_loop_start_bar * _beats_per_bar) if _has_valid_loop() else 0.0
	_active_idx = _first_playable_index_at_beat(_events, play_start_beat)
	_lh_active_idx = _first_playable_index_at_beat(_lh_events, play_start_beat)
	if _wait_mode:
		_current_beat = _get_wait_target_beat(play_start_beat)
	else:
		_current_beat = play_start_beat - 4.0
	_last_tick = int(floor(_current_beat)) - 1

	var init_count_in: int = 0 if _wait_mode else 4
	_play_lane.count_in_num = init_count_in
	_page_view.count_in_num = init_count_in
	_sync_notation_widgets()

	_play_btn.text = "■ STOP"
	UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	if _tone_pill != null:
		_tone_pill.reset()

	var inst_id: String = AppState.get_active_instrument()
	if _hide_cues or inst_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]:
		MicPitchEngine.start_listening()
	_sync_active_note_guides()


func stop_song() -> void:
	_is_playing = false
	_demo_playing = false
	if _play_lane != null:
		_play_lane.is_running = false
		_play_lane.count_in_num = 0
		_play_lane.queue_redraw()
	if _page_view != null:
		_page_view.is_running = false
		_page_view.count_in_num = 0
		_page_view.queue_redraw()
	if _play_btn != null:
		_play_btn.text = "▶ PLAY SONG"
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	if _tone_pill != null:
		_tone_pill.reset()
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()


func _get_wait_target_beat(fallback: float) -> float:
	if _is_lh_only_focus():
		if _lh_active_idx < _lh_events.size():
			return float(_lh_events[_lh_active_idx].get("beat", fallback))
	elif _active_idx < _events.size():
		return float(_events[_active_idx].get("beat", fallback))
	return fallback


func _wrap_to_loop_start() -> void:
	if not _has_valid_loop():
		return
	var start_beat: float = float(_loop_start_bar * _beats_per_bar)
	var end_beat: float = float((_loop_end_bar + 1) * _beats_per_bar)

	for ev in _events:
		var eb: float = float(ev.get("beat", 0.0))
		if eb >= start_beat - 0.02 and eb < end_beat + 0.02:
			ev["hit"] = false
			ev["missed"] = false
			ev["guide_played"] = false
	for lh_ev in _lh_events:
		var lb: float = float(lh_ev.get("beat", 0.0))
		if lb >= start_beat - 0.02 and lb < end_beat + 0.02:
			lh_ev["hit"] = false
			lh_ev["missed"] = false
			lh_ev["guide_played"] = false

	_active_idx = _first_playable_index_at_beat(_events, start_beat)
	_lh_active_idx = _first_playable_index_at_beat(_lh_events, start_beat)
	_current_beat = _get_wait_target_beat(start_beat) if _wait_mode else start_beat
	_last_tick = int(floor(_current_beat)) - 1
	_sync_notation_widgets()
	_sync_active_note_guides()


func _process(delta: float) -> void:
	if _demo_playing:
		var song_d: Dictionary = SongbookCatalog.get_song(_song_id)
		var bpm_d: float = float(song_d.get("bpm", 96)) * _speed_mult
		_demo_beat += delta * (bpm_d / 60.0)
		_current_beat = _demo_beat
		_fire_demo_events_at(_demo_beat)
		if _play_lane != null:
			_play_lane.current_beat = _current_beat
			_play_lane.active_idx = _active_idx
		if _page_view != null:
			_page_view.current_beat = _current_beat
			_page_view.active_idx = _active_idx
		var max_song_beat: float = 0.0
		for ev in _events:
			max_song_beat = maxf(max_song_beat, float(ev.get("beat", 0.0)) + float(ev.get("dur", 1.0)))
		if _demo_beat >= minf(_demo_end_beat, max_song_beat + 0.4):
			_demo_playing = false
			_sync_notation_widgets()
		return

	if not _is_playing:
		return
	_mic_cooldown = maxf(0.0, _mic_cooldown - delta)
	if _wait_mode:
		return

	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	var bpm: float = float(song.get("bpm", 96)) * _speed_mult
	var bpb: int = _beats_per_bar
	var play_start_beat: float = float(_loop_start_bar * bpb) if _has_valid_loop() else 0.0
	_current_beat += delta * (bpm / 60.0)

	# Seamless A-B Loop Wrap in Band Mode
	if _has_valid_loop():
		var loop_end_beat: float = float((_loop_end_bar + 1) * bpb)
		if _current_beat >= loop_end_beat:
			_wrap_to_loop_start()
			return

	_play_lane.current_beat = _current_beat
	_page_view.current_beat = _current_beat

	var tick: int = int(floor(_current_beat))
	if tick > _last_tick:
		_last_tick = tick
		if _current_beat < play_start_beat:
			var rem: int = maxi(1, int(ceil(play_start_beat - _current_beat)))
			AudioEngine.play_click(rem == 4)
			_play_lane.count_in_num = rem
			_page_view.count_in_num = rem
		else:
			_play_lane.count_in_num = 0
			_page_view.count_in_num = 0
			if _band_on:
				var beat_in_bar: int = posmod(tick, maxi(1, bpb))
				if beat_in_bar == 0:
					AudioEngine.play_drum("kick", 0.72)
					var ref_idx: int = clampi(_active_idx, 0, maxi(0, _events.size() - 1))
					if ref_idx < _events.size():
						var ch_m: Array[int] = MusicTheory.chord_symbol_to_midis(str(_events[ref_idx].get("chord", "C")), 3)
						if not ch_m.is_empty():
							AudioEngine.play_note(ch_m[0] - 12, 0.9, "bass", 0.58)
				elif beat_in_bar == 2 or (bpb == 3 and beat_in_bar == 1):
					AudioEngine.play_drum("snare", 0.50)
				else:
					AudioEngine.play_drum("hihat", 0.42)

	if _current_beat < play_start_beat:
		return

	var inst_id: String = AppState.get_active_instrument()
	var tim: String = str(MusicTheory.INSTRUMENTS[inst_id]["timbre"])
	var sec_per_beat: float = 60.0 / maxf(45.0, bpm)
	var lh_only: bool = _is_lh_only_focus()

	# Sound Bass-Clef LH accompaniment cleanly on its beat for Piano!
	if inst_id == MusicTheory.INSTRUMENT_PIANO and not _lh_events.is_empty():
		for j in range(_lh_events.size()):
			var lh_ev: Dictionary = _lh_events[j]
			var lb: float = float(lh_ev.get("beat", 0.0))
			if lb < play_start_beat - 0.02:
				continue
			if _is_rest_event(lh_ev):
				continue
			if not bool(lh_ev.get("guide_played", false)) and _current_beat >= lb:
				lh_ev["guide_played"] = true
				if not bool(lh_ev.get("hit", false)) and (_hand_mode == "both" or _hand_mode == "lh" or _band_on):
					var lms: Array[int] = _event_midis(lh_ev)
					var ldur: float = clampf(float(lh_ev.get("dur", 1.0)) * sec_per_beat * 0.85, 0.2, 2.0)
					if lms.size() >= 2:
						AudioEngine.play_chord(lms, ldur, "piano", 0.01)
					elif lms.size() == 1:
						AudioEngine.play_note(lms[0], ldur, "piano", 0.40)
			if lh_only and not bool(lh_ev.get("hit", false)) and not bool(lh_ev.get("missed", false)) and _current_beat > lb + 0.65:
				lh_ev["missed"] = true
				_combo = 0
				var l_bar: int = int(lh_ev.get("bar", 0))
				_bar_errors[l_bar] = int(_bar_errors.get(l_bar, 0)) + 1
				AppState.record_note_attempt(int(lh_ev.get("midi", 48)), false)
				if j == _lh_active_idx:
					_lh_active_idx = _skip_rests_from(_lh_events, _lh_active_idx + 1)
					_play_lane.combo = 0
					_sync_active_note_guides()

	# Advance RH melody guide & missed notes (automatically skipping rests!)
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var eb: float = float(ev.get("beat", 0.0))
		if eb < play_start_beat - 0.02:
			continue
		if _is_rest_event(ev):
			if not lh_only and i == _active_idx:
				_active_idx = _skip_rests_from(_events, _active_idx + 1)
				_play_lane.active_idx = _active_idx
				_page_view.active_idx = _active_idx
				_sync_active_note_guides()
			continue
		if not bool(ev["guide_played"]) and _current_beat >= eb:
			ev["guide_played"] = true
			if not bool(ev["hit"]):
				if not lh_only or _band_on:
					AudioEngine.play_note(int(ev["midi"]), 0.35, tim, 0.32 if not lh_only else 0.36)
		if not lh_only and not bool(ev["hit"]) and not bool(ev["missed"]) and _current_beat > eb + 0.65:
			ev["missed"] = true
			_combo = 0
			var ev_bar: int = int(ev.get("bar", 0))
			_bar_errors[ev_bar] = int(_bar_errors.get(ev_bar, 0)) + 1
			AppState.record_note_attempt(int(ev["midi"]), false)
			if i == _active_idx:
				_active_idx = _skip_rests_from(_events, _active_idx + 1)
				_play_lane.active_idx = _active_idx
				_page_view.active_idx = _active_idx
				_play_lane.combo = 0
				_sync_active_note_guides()

	if not _events.is_empty():
		var last_ev: Dictionary = _events[_events.size() - 1]
		if _current_beat >= float(last_ev["beat"]) + float(last_ev["dur"]) + 0.8:
			_finish_song()


func _on_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not is_visible_in_tree():
		return
	var inst_id: String = AppState.get_active_instrument()
	var tim: String = str(MusicTheory.INSTRUMENTS[inst_id]["timbre"])
	AudioEngine.play_note(midi, 0.75, tim, clampf(velocity, 0.35, 1.0))
	if _piano != null:
		_piano.flash_note(midi)
	if _is_playing:
		_handle_played_midi(midi)


func _on_player_note_hit(midi: int) -> void:
	_handle_played_midi(midi)


func _handle_played_midi(midi: int) -> void:
	if not _is_playing:
		return

	# Left-Hand Focus mode (Piano LH practice!)
	if _is_lh_only_focus():
		_lh_active_idx = _skip_rests_from(_lh_events, _lh_active_idx)
		if _lh_active_idx >= _lh_events.size():
			_finish_song()
			return
		var lh_ev: Dictionary = _lh_events[_lh_active_idx]
		var lh_targets: Array[int] = _event_midis(lh_ev)
		var lh_ok: bool = false
		for tm in lh_targets:
			if midi == tm or posmod(midi, 12) == posmod(tm, 12):
				lh_ok = true
				break
		var lh_primary: int = lh_targets[0] if not lh_targets.is_empty() else 48
		if not lh_ok:
			_combo = 0
			_play_lane.combo = 0
			var l_bar: int = int(lh_ev.get("bar", 0))
			_bar_errors[l_bar] = int(_bar_errors.get(l_bar, 0)) + 1
			AppState.record_note_attempt(lh_primary, false)
			return

		lh_ev["hit"] = true
		_hits += 1
		_combo += 1
		AppState.record_note_attempt(lh_primary, true)

		# Sound full LH chord cleanly + optional RH melody guide in Wait Mode
		var lh_beat: float = float(lh_ev.get("beat", 0.0))
		if lh_targets.size() >= 2:
			AudioEngine.play_chord(lh_targets, 0.65, "piano", 0.01)
		if _wait_mode and _band_on:
			for r_ev in _events:
				if not _is_rest_event(r_ev) and absf(float(r_ev.get("beat", -99.0)) - lh_beat) < 0.12:
					AudioEngine.play_note(int(r_ev["midi"]), 0.55, "piano", 0.50)
					break

		_lh_active_idx = _skip_rests_from(_lh_events, _lh_active_idx + 1)
		var next_lh_beat: float = float(_lh_events[_lh_active_idx].get("beat", lh_beat + 1.0)) if _lh_active_idx < _lh_events.size() else (lh_beat + 1.0)

		if _has_valid_loop():
			var loop_end_beat: float = float((_loop_end_bar + 1) * _beats_per_bar)
			if _lh_active_idx >= _lh_events.size() or next_lh_beat >= loop_end_beat - 0.02:
				_play_lane.trigger_hit()
				_page_view.trigger_hit()
				_wrap_to_loop_start()
				return

		_current_beat = next_lh_beat
		_active_idx = _first_playable_index_at_beat(_events, _current_beat)
		_play_lane.active_idx = _active_idx
		_play_lane.current_beat = _current_beat
		_play_lane.hits = _hits
		_play_lane.combo = _combo
		_play_lane.trigger_hit()
		_page_view.active_idx = _active_idx
		_page_view.current_beat = _current_beat
		_page_view.trigger_hit()

		if _lh_active_idx >= _lh_events.size():
			_finish_song()
		else:
			_sync_active_note_guides()
		return

	# Standard RH / Both-Hands Play-Along
	_active_idx = _skip_rests_from(_events, _active_idx)
	if _events.is_empty() or _active_idx >= _events.size():
		return

	var target_ev: Dictionary = _events[_active_idx]
	var target_m: int = int(target_ev["midi"])
	var target_beat: float = float(target_ev.get("beat", 0.0))
	var ok: bool = (midi == target_m) or (posmod(midi, 12) == posmod(target_m, 12))

	# In Two-Hand "both" mode, accept concurrent Left-Hand bass notes cleanly without penalty!
	if not ok and AppState.get_active_instrument() == MusicTheory.INSTRUMENT_PIANO and _hand_mode == "both" and not _lh_events.is_empty():
		for lh_ev in _lh_events:
			if _is_rest_event(lh_ev) or bool(lh_ev.get("hit", false)):
				continue
			if absf(float(lh_ev.get("beat", -99.0)) - target_beat) < 0.20:
				for lm in _event_midis(lh_ev):
					if midi == lm or posmod(midi, 12) == posmod(lm, 12):
						lh_ev["hit"] = true
						AppState.record_note_attempt(lm, true)
						_play_lane.trigger_hit()
						_page_view.trigger_hit()
						return

	if not ok:
		_combo = 0
		_play_lane.combo = 0
		var err_bar: int = int(target_ev.get("bar", 0))
		_bar_errors[err_bar] = int(_bar_errors.get(err_bar, 0)) + 1
		AppState.record_note_attempt(target_m, false)
		return

	target_ev["hit"] = true
	_hits += 1
	_combo += 1
	AppState.record_note_attempt(target_m, true)

	# Musical accompaniment on Wait Mode hits: sound LH bass notes for Piano or chord pulse for Band!
	if _wait_mode:
		var sounded_lh: bool = false
		if AppState.get_active_instrument() == MusicTheory.INSTRUMENT_PIANO and _hand_mode == "both" and not _lh_events.is_empty():
			for lh_ev in _lh_events:
				if _is_rest_event(lh_ev):
					continue
				if absf(float(lh_ev.get("beat", -99.0)) - target_beat) < 0.12:
					if not bool(lh_ev.get("hit", false)):
						lh_ev["hit"] = true
						var lms: Array[int] = _event_midis(lh_ev)
						if lms.size() >= 2:
							AudioEngine.play_chord(lms, 0.65, "piano", 0.012)
						elif lms.size() == 1:
							AudioEngine.play_note(lms[0], 0.65, "piano", 0.55)
					sounded_lh = true
					break
		if not sounded_lh and _band_on:
			var ch_m: Array[int] = MusicTheory.chord_symbol_to_midis(str(target_ev.get("chord", "C")), 3)
			AudioEngine.play_chord(ch_m, 0.55, "piano", 0.015)

	_active_idx = _skip_rests_from(_events, _active_idx + 1)

	# A-B Loop Wrap in Wait Mode!
	if _wait_mode and _has_valid_loop():
		var loop_end_beat: float = float((_loop_end_bar + 1) * _beats_per_bar)
		if _active_idx >= _events.size() or float(_events[_active_idx].get("beat", 9999.0)) >= loop_end_beat - 0.02:
			_play_lane.hits = _hits
			_play_lane.combo = _combo
			_play_lane.trigger_hit()
			_page_view.trigger_hit()
			_wrap_to_loop_start()
			return

	if _wait_mode and _active_idx < _events.size():
		_current_beat = float(_events[_active_idx].get("beat", _current_beat))

	_play_lane.active_idx = _active_idx
	_play_lane.current_beat = _current_beat
	_play_lane.hits = _hits
	_play_lane.combo = _combo
	_play_lane.trigger_hit()
	_page_view.active_idx = _active_idx
	_page_view.current_beat = _current_beat
	_page_view.trigger_hit()

	if _active_idx >= _events.size():
		_finish_song()
	else:
		_sync_active_note_guides()


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree():
		return
	if not _is_playing and not MicPitchEngine.is_listening():
		return
	var target_m: int = _get_current_target_midi()
	if _play_lane != null:
		_play_lane.feed_live_pitch(info)
	if _meter != null:
		_meter.feed_pitch(info)
	if _bowed != null:
		_bowed.feed_live_pitch(info)
	if target_m < 0 or not _is_playing:
		return
	if _tone_pill != null:
		_tone_pill.feed_pitch(AppState.get_active_instrument(), target_m, info)
	if not bool(info.get("detected", false)) or _mic_cooldown > 0.0:
		return
	if MusicTheory.pitch_matches_target(float(info.get("midi_float", -1.0)), target_m, 38.0, true):
		_mic_cooldown = 0.24
		_handle_played_midi(target_m)


func _compute_trouble_bars() -> Array[int]:
	var entries: Array[Dictionary] = []
	for raw_k in _bar_errors.keys():
		var b_idx: int = int(raw_k)
		var cnt: int = int(_bar_errors[raw_k])
		if cnt > 0:
			entries.append({"bar": b_idx, "count": cnt})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a["count"])
		var cb: int = int(b["count"])
		if ca != cb:
			return ca > cb
		return int(a["bar"]) < int(b["bar"])
	)
	var out: Array[int] = []
	for i in range(mini(2, entries.size())):
		out.append(int(entries[i]["bar"]))
	out.sort()
	return out


func _count_playable_notes(ev_list: Array[Dictionary]) -> int:
	var count: int = 0
	for ev in ev_list:
		if not _is_rest_event(ev):
			count += 1
	return maxi(1, count)


func _finish_song() -> void:
	stop_song()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var playable_total: int = _count_playable_notes(_lh_events if _is_lh_only_focus() else _events)
	var acc: float = clampf(float(_hits) / float(playable_total), 0.0, 1.0)
	var outcome: Dictionary = AppState.record_session_complete(
		"songbook_" + _song_id,
		false,
		acc,
		50,
		20,
		AppState.get_active_instrument()
	)
	_update_choose_song_label()

	# Post-Song Trouble-Bars Coach: find top 1-2 trickiest bars & highlight on Page View!
	_trouble_bars = _compute_trouble_bars()
	if _page_view != null:
		_page_view.set_trouble_bars(_trouble_bars)

	for c in _result_inner.get_children():
		c.queue_free()

	var row := BoxContainer.new()
	row.vertical = (_effective_width() < 640.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_result_inner.add_child(row)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(64, 64)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.set_mood("excited")
	row.add_child(m)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	row.add_child(v)

	var stars: int = int(outcome.get("stars", 1))
	var star_str: String = ""
	for i in range(3):
		star_str += "★ " if i < stars else "☆ "
	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	v.add_child(UITheme.make_heading("Song Complete!  %s" % star_str.strip_edges(), 19, UITheme.GREEN_SHADOW))
	v.add_child(UITheme.make_label("%s (%s)  |  %d/%d notes (%d%%)  |  +50 XP" % [
		str(song["title"]), str(song["culture"]), mini(_hits, playable_total), playable_total, int(round(acc * 100.0))
	], 13, UITheme.TEXT_DARK))

	var actions_flow := HFlowContainer.new()
	actions_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions_flow.add_theme_constant_override("h_separation", 8)
	actions_flow.add_theme_constant_override("v_separation", 6)
	row.add_child(actions_flow)

	var inst_id: String = AppState.get_active_instrument()
	if not _trouble_bars.is_empty() and MusicTheory.get_notation_mode(inst_id) != MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var total_b: int = _get_total_bars()
		var drill_start: int = _trouble_bars[0]
		var drill_end: int = _trouble_bars[_trouble_bars.size() - 1]
		if drill_start == drill_end and total_b > 1:
			if drill_start + 1 < total_b:
				drill_end = drill_start + 1
			else:
				drill_start = maxi(0, drill_end - 1)
		elif drill_end - drill_start > 3:
			drill_end = mini(total_b - 1, drill_start + 1)

		var drill_btn := Button.new()
		if drill_start == drill_end:
			drill_btn.text = "Drill Bar %d at 75%% Speed" % (drill_start + 1)
		else:
			drill_btn.text = "Drill Bars %d–%d at 75%% Speed" % [drill_start + 1, drill_end + 1]
		drill_btn.custom_minimum_size = Vector2(0, 44)
		UITheme.style_soft_button(drill_btn, Color("#FDF1E8"), UITheme.ORANGE_SHADOW, 13)
		var ds: int = drill_start
		var de: int = drill_end
		drill_btn.pressed.connect(func(): drill_bars(ds, de, 0.75))
		actions_flow.add_child(drill_btn)

	var next_btn := Button.new()
	next_btn.text = "NEXT SONG ▶"
	next_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(next_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	next_btn.pressed.connect(_pick_next_song)
	actions_flow.add_child(next_btn)

	_result_card.visible = true


func _pick_next_song() -> void:
	var list: Array[Dictionary] = SongbookCatalog.filter_songs(_level_filter, _region_filter)
	if list.is_empty():
		list = SongbookCatalog.get_all_songs()
	var idx: int = 0
	for i in range(list.size()):
		if str(list[i]["id"]) == _song_id:
			idx = (i + 1) % list.size()
			break
	_select_song(str(list[idx]["id"]))
