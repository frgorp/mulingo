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
signal record_melody_requested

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

# Combined Pitch + Rhythm Timing Grading (Tempo / Band mode only)
const TIMING_ON_BEAT_WINDOW := 0.18 # beats
const MIC_LATENCY_COMP_SEC := 0.06 # YIN analysis window latency compensation for mic-detected hits
var _timing_on_beat: int = 0
var _timing_early: int = 0
var _timing_late: int = 0
var _timing_err_sum: float = 0.0
var _hit_from_mic: bool = false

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

# Guided "Learn Step-by-Step" Song Chunking (2-bar chunks: 70% Wait -> 85% Tempo -> 100% Tempo -> next chunk)
const CHUNK_BARS := 2
const CHUNK_SPEED_STAGES: Array[float] = [0.70, 0.85, 1.00]
const CHUNK_PASS_TARGET := 0.85
const STITCH_SPEED := 0.85
var _step_by_step_on: bool = false
var _chunk_idx: int = 0
var _chunk_speed_stage: int = 0 # 0 = 70% Wait, 1 = 85% Tempo, 2 = 100% Tempo
var _chunk_total: int = 0
var _stitch_active: bool = false
var _stitch_end_bar: int = -1
var _stitch_offer_bar: int = -1
var _step_complete: bool = false
var _chunk_pass_wrong: int = 0
var _chunk_last_acc: float = -1.0
var _chunk_status_text: String = ""
var _step_btn: Button
var _step_banner: PanelContainer
var _step_banner_box: BoxContainer
var _step_title_lbl: Label
var _step_status_lbl: Label
var _step_ctrl_box: BoxContainer
var _step_prev_btn: Button
var _step_next_btn: Button
var _step_stitch_btn: Button

# Real Instrument (Mic) "music stand" mode: collapse the virtual instrument for set-pitch instruments
var _show_virtual_inst: bool = false
var _mic_stand_row: BoxContainer
var _mic_stand_lbl: Label
var _inst_toggle_btn: Button

const SMALL_MOBILE_BREAKPOINT := 560.0

var _stage_card: PanelContainer
var _stage_vbox: VBoxContainer
var _hdr_box: BoxContainer
var _hdr_actions: BoxContainer
var _hdr_row1: HBoxContainer
var _hdr_row2: HBoxContainer
var _song_title_lbl: Label
var _song_meta_lbl: Label
var _choose_song_btn: Button
var _import_btn: Button
var _record_btn: Button
var _options_btn: Button
var _options_container: VBoxContainer
var _options_import_btn: Button
var _demo_btn: Button
var _options_expanded: bool = false
var _was_narrow_mobile: int = -1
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
var _voice_btn_box: BoxContainer
var _voice_action_btns: Array[Button] = []
var _stage_split: BoxContainer
var _stage_side: Control
var _stage_side_w: float = 250.0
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
	if InstrumentRegistry.get_module(inst).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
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


# --- Guided "Learn Step-by-Step" Song Chunking (public API for UI + unit tests) ---

func set_step_by_step_mode(enabled: bool) -> void:
	_step_by_step_on = enabled
	_step_complete = false
	_stitch_active = false
	_stitch_offer_bar = -1
	_chunk_last_acc = -1.0
	_chunk_status_text = ""
	if enabled:
		_reset_step_progress()
	else:
		_chunk_idx = 0
		_chunk_speed_stage = 0
		_loop_start_bar = -1
		_loop_end_bar = -1
		_loop_click_step = 0
		_refresh_loop_btn()
		_speed_mult = 1.0
		_refresh_speed_btn()
		_set_wait_mode(true)
	_refresh_step_btn()
	_refresh_step_banner()


func is_step_by_step_mode() -> bool:
	return _step_by_step_on


func get_step_chunk_info() -> Dictionary:
	var bounds: Vector2i = _chunk_bounds(_chunk_idx)
	return {
		"enabled": _step_by_step_on,
		"chunk_idx": _chunk_idx,
		"chunk_total": _chunk_total,
		"start_bar": bounds.x,
		"end_bar": bounds.y,
		"speed_stage": _chunk_speed_stage,
		"speed": _speed_mult,
		"wait_mode": _wait_mode,
		"loop_start_bar": _loop_start_bar,
		"loop_end_bar": _loop_end_bar,
		"stitch_active": _stitch_active,
		"stitch_end_bar": _stitch_end_bar if _stitch_active else -1,
		"stitch_offer_bar": _stitch_offer_bar,
		"complete": _step_complete,
		"target_accuracy": CHUNK_PASS_TARGET,
		"last_accuracy": _chunk_last_acc,
		"banner_text": _step_banner_text(),
		"status_text": _chunk_status_text,
	}


func set_step_chunk(idx: int) -> void:
	if not _step_by_step_on:
		return
	if _chunk_total <= 0:
		_chunk_total = _compute_chunk_total()
	_chunk_idx = clampi(idx, 0, maxi(0, _chunk_total - 1))
	_chunk_speed_stage = 0
	_stitch_active = false
	_step_complete = false
	_chunk_status_text = ""
	_apply_chunk_settings()


# Evaluates a finished chunk pass (accuracy 0..1) and ramps speed / advances chunks. Returns the outcome:
# "repeat" | "speed_up" | "next_chunk" | "stitch_done" | "complete" | "off".
func complete_chunk_pass(accuracy: float) -> String:
	if not _step_by_step_on:
		return "off"
	var acc: float = clampf(accuracy, 0.0, 1.0)
	_chunk_last_acc = acc
	var pct: int = int(round(acc * 100.0))
	if acc < CHUNK_PASS_TARGET - 0.0001:
		_chunk_status_text = "Last pass: %d%% — one more time to reach 85%%!" % pct
		_refresh_step_banner()
		return "repeat"
	if _stitch_active:
		_stitch_active = false
		_stitch_offer_bar = -1
		_chunk_status_text = "Stitched! %d%% — back to Chunk %d." % [pct, _chunk_idx + 1]
		_apply_chunk_settings()
		return "stitch_done"
	if _chunk_speed_stage < CHUNK_SPEED_STAGES.size() - 1:
		_chunk_speed_stage += 1
		_chunk_status_text = "Last pass: %d%% — speeding up to %d%%!" % [pct, int(round(CHUNK_SPEED_STAGES[_chunk_speed_stage] * 100.0))]
		_apply_chunk_settings()
		return "speed_up"
	if _chunk_idx + 1 >= _chunk_total:
		_step_complete = true
		_stitch_offer_bar = -1
		_chunk_status_text = "Last pass: %d%% — every chunk learned!" % pct
		_loop_start_bar = -1
		_loop_end_bar = -1
		_loop_click_step = 0
		_refresh_loop_btn()
		_speed_mult = 1.0
		_refresh_speed_btn()
		_set_wait_mode(false)
		_refresh_step_banner()
		return "complete"
	var finished_end: int = _chunk_bounds(_chunk_idx).y
	_chunk_idx += 1
	_chunk_speed_stage = 0
	_stitch_offer_bar = finished_end if _chunk_idx >= 2 else -1
	_chunk_status_text = "Chunk mastered at %d%%! On to Chunk %d." % [pct, _chunk_idx + 1]
	_apply_chunk_settings()
	return "next_chunk"


func start_stitch_pass() -> void:
	if not _step_by_step_on or _stitch_offer_bar < 1:
		return
	_stitch_active = true
	_stitch_end_bar = _stitch_offer_bar
	_step_complete = false
	_chunk_status_text = "Stitch pass: play Bars 1–%d in one go!" % (_stitch_end_bar + 1)
	_apply_chunk_settings()


func _compute_chunk_total() -> int:
	return maxi(1, int(ceil(float(_get_total_bars()) / float(CHUNK_BARS))))


func _chunk_bounds(idx: int) -> Vector2i:
	var total_bars: int = maxi(1, _get_total_bars())
	var s: int = clampi(idx * CHUNK_BARS, 0, total_bars - 1)
	var e: int = mini(s + CHUNK_BARS - 1, total_bars - 1)
	return Vector2i(s, e)


func _reset_step_progress() -> void:
	_chunk_total = _compute_chunk_total()
	_chunk_idx = 0
	_chunk_speed_stage = 0
	_stitch_active = false
	_stitch_offer_bar = -1
	_step_complete = false
	_apply_chunk_settings()


func _apply_chunk_settings() -> void:
	if not _step_by_step_on or _step_complete:
		_refresh_step_banner()
		return
	var total_bars: int = maxi(1, _get_total_bars())
	if _stitch_active:
		_loop_start_bar = 0
		_loop_end_bar = clampi(_stitch_end_bar, 0, total_bars - 1)
		_speed_mult = STITCH_SPEED
		_set_wait_mode(false)
	else:
		var b: Vector2i = _chunk_bounds(_chunk_idx)
		_loop_start_bar = b.x
		_loop_end_bar = b.y
		var stage: int = clampi(_chunk_speed_stage, 0, CHUNK_SPEED_STAGES.size() - 1)
		_speed_mult = CHUNK_SPEED_STAGES[stage]
		_set_wait_mode(stage == 0)
	_loop_click_step = 2
	_refresh_loop_btn()
	_refresh_speed_btn()
	_sync_notation_widgets()
	_refresh_step_banner()


func _begin_chunk_pass() -> void:
	_chunk_pass_wrong = 0


func _compute_chunk_pass_accuracy() -> float:
	if not _has_valid_loop():
		return 0.0
	var start_beat: float = float(_loop_start_bar * _beats_per_bar)
	var end_beat: float = float((_loop_end_bar + 1) * _beats_per_bar)
	var ev_list: Array[Dictionary] = _lh_events if _is_lh_only_focus() else _events
	var notes: int = 0
	var hits: int = 0
	for ev in ev_list:
		if _is_rest_event(ev):
			continue
		var eb: float = float(ev.get("beat", 0.0))
		if eb < start_beat - 0.02 or eb >= end_beat - 0.02:
			continue
		notes += 1
		if bool(ev.get("hit", false)):
			hits += 1
	if notes <= 0:
		return 1.0
	return clampf(float(hits) / float(notes + _chunk_pass_wrong), 0.0, 1.0)


# Called whenever an A-B loop pass finishes (Wait Mode or Tempo Mode). In Step-by-Step mode this
# grades the pass, ramps speed / advances chunks, then restarts at the (possibly new) loop start.
func _on_loop_pass_complete() -> void:
	if not _step_by_step_on:
		_wrap_to_loop_start()
		return
	var outcome: String = complete_chunk_pass(_compute_chunk_pass_accuracy())
	_begin_chunk_pass()
	if outcome == "complete":
		stop_song()
		AudioEngine.play_sfx_fanfare()
		celebration_requested.emit()
		_refresh_step_banner()
		return
	if outcome != "repeat":
		AudioEngine.play_sfx_tap()
	_wrap_to_loop_start()
	if not _wait_mode and _has_valid_loop():
		# Gentle 1-bar count-in before every Tempo pass
		_current_beat = float(_loop_start_bar * _beats_per_bar) - float(_beats_per_bar)
		_last_tick = int(floor(_current_beat)) - 1
		_sync_notation_widgets()


func _step_go_chunk(delta: int) -> void:
	if not _step_by_step_on:
		return
	var target: int = _chunk_idx + delta
	if _step_complete:
		target = (_chunk_total - 1) if delta < 0 else 0
	set_step_chunk(target)
	AudioEngine.play_sfx_tap()
	if _is_playing:
		start_song()


func _step_banner_text() -> String:
	if not _step_by_step_on:
		return ""
	if _step_complete:
		return "Step-by-Step · All %d chunks learned! · Tap PLAY for the full song" % _chunk_total
	var pct: int = int(round(_speed_mult * 100.0))
	if _stitch_active:
		return "Step-by-Step · Stitch Bars 1–%d · %d%% Speed · Target ≥85%%" % [_stitch_end_bar + 1, pct]
	var b: Vector2i = _chunk_bounds(_chunk_idx)
	var bars_txt: String = ("Bar %d" % (b.x + 1)) if b.x == b.y else ("Bars %d–%d" % [b.x + 1, b.y + 1])
	return "Step-by-Step · Chunk %d/%d (%s) · %d%% Speed · Target ≥85%%" % [_chunk_idx + 1, maxi(1, _chunk_total), bars_txt, pct]


func _build_step_banner(parent: Control) -> void:
	_step_banner = PanelContainer.new()
	_step_banner.visible = false
	_step_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_panel_style(UITheme.GOLD_TINT, UITheme.YELLOW.lerp(UITheme.BORDER_SOFT, 0.35), 14, 1, 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_step_banner.add_theme_stylebox_override("panel", sb)
	parent.add_child(_step_banner)

	_step_banner_box = BoxContainer.new()
	_step_banner_box.vertical = false
	_step_banner_box.add_theme_constant_override("separation", 10)
	_step_banner.add_child(_step_banner_box)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_v.add_theme_constant_override("separation", 2)
	_step_banner_box.add_child(info_v)

	_step_title_lbl = UITheme.make_label("", 14, UITheme.TEXT_DARK)
	_step_title_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	_step_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_child(_step_title_lbl)

	_step_status_lbl = UITheme.make_label("", 13, UITheme.ORANGE_SHADOW)
	_step_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_status_lbl.visible = false
	info_v.add_child(_step_status_lbl)

	_step_ctrl_box = BoxContainer.new()
	_step_ctrl_box.vertical = false
	_step_ctrl_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_step_ctrl_box.add_theme_constant_override("separation", 6)
	_step_banner_box.add_child(_step_ctrl_box)

	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 6)
	nav_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_ctrl_box.add_child(nav_hb)

	_step_prev_btn = Button.new()
	_step_prev_btn.text = "◀ Prev Chunk"
	_step_prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_prev_btn.pressed.connect(func(): _step_go_chunk(-1))
	nav_hb.add_child(_step_prev_btn)

	_step_next_btn = Button.new()
	_step_next_btn.text = "Next Chunk ▶"
	_step_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_next_btn.pressed.connect(func(): _step_go_chunk(1))
	nav_hb.add_child(_step_next_btn)

	_step_stitch_btn = Button.new()
	_step_stitch_btn.text = "Stitch Bars 1–4"
	_step_stitch_btn.visible = false
	_step_stitch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_stitch_btn.pressed.connect(func():
		start_stitch_pass()
		AudioEngine.play_sfx_tap()
		if _is_playing:
			start_song()
	)
	_step_ctrl_box.add_child(_step_stitch_btn)


func _refresh_step_banner() -> void:
	if _step_banner == null:
		return
	_step_banner.visible = _step_by_step_on
	if not _step_by_step_on:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var compact: bool = (_effective_width() < 760.0)
	_step_banner_box.vertical = compact
	_step_ctrl_box.vertical = narrow_mob
	_step_title_lbl.text = _step_banner_text()
	_step_title_lbl.add_theme_font_size_override("font_size", 15 if narrow_mob else 14)
	_step_status_lbl.text = _chunk_status_text
	_step_status_lbl.visible = not _chunk_status_text.is_empty()
	_step_status_lbl.add_theme_font_size_override("font_size", 14 if narrow_mob else 13)
	var bh: float = 44.0 if narrow_mob else 36.0
	var fs: int = 14 if narrow_mob else 13
	_step_prev_btn.text = "◀ Prev" if narrow_mob else "◀ Prev Chunk"
	_step_next_btn.text = "Next ▶" if narrow_mob else "Next Chunk ▶"
	_step_prev_btn.disabled = (not _step_complete) and _chunk_idx <= 0 and not _stitch_active
	_step_next_btn.disabled = _step_complete or _chunk_idx >= _chunk_total - 1
	for nb in [_step_prev_btn, _step_next_btn]:
		var btn: Button = nb as Button
		btn.custom_minimum_size = Vector2(0, bh)
		UITheme.style_soft_button(btn, UITheme.BG_SURFACE, UITheme.ORANGE_SHADOW, fs, 12)
	var show_stitch: bool = (not _stitch_active) and (not _step_complete) and _stitch_offer_bar >= 1
	_step_stitch_btn.visible = show_stitch
	if show_stitch:
		_step_stitch_btn.text = "Stitch Bars 1–%d" % (_stitch_offer_bar + 1)
		_step_stitch_btn.custom_minimum_size = Vector2(0, bh)
		UITheme.style_soft_button(_step_stitch_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, fs, 12)


func _refresh_step_btn() -> void:
	if _step_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_step_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	if _step_by_step_on:
		_step_btn.text = "Step-by-Step: ON"
		UITheme.style_soft_button(_step_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, fs)
	else:
		_step_btn.text = "Step-by-Step: OFF"
		UITheme.style_soft_button(_step_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, fs)


func _set_wait_mode(enabled: bool) -> void:
	_wait_mode = enabled
	if _mode_btn != null:
		var narrow_m: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
		var m_fs: int = 15 if narrow_m else 13
		_mode_btn.text = "Mode: Wait For Me" if _wait_mode else "Mode: Play Along"
		if _wait_mode:
			UITheme.style_soft_button(_mode_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, m_fs)
		else:
			UITheme.style_soft_button(_mode_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, m_fs)
	_sync_notation_widgets()


# --- Real Instrument (Mic) music-stand mode ---

func is_mic_stand_mode() -> bool:
	if AppState.get_practice_input_mode() != AppState.PRACTICE_MODE_MIC or _hide_cues:
		return false
	var mod: InstrumentModule = InstrumentRegistry.get_module(AppState.get_active_instrument())
	return mod.get_notation_mode() == MusicTheory.NOTATION_STAFF_ONLY


func is_virtual_instrument_collapsed() -> bool:
	return is_mic_stand_mode() and not _show_virtual_inst


func set_virtual_instrument_visible(show_it: bool) -> void:
	_show_virtual_inst = show_it
	_update_responsive_layout()


func _compute_sheet_lane_height(narrow_mob: bool, clef: String) -> float:
	var sheet_h: float = (206.0 if clef == "grand" else 184.0) if narrow_mob else (190.0 if clef == "grand" else 166.0)
	if is_virtual_instrument_collapsed():
		# Generous music-stand height when the virtual instrument is tucked away
		sheet_h += 76.0 if narrow_mob else 96.0
	return sheet_h


func _apply_mic_stand_visibility() -> void:
	if _inst_stage == null or _mic_stand_row == null:
		return
	var stand: bool = is_mic_stand_mode()
	_mic_stand_row.visible = stand
	_inst_stage.visible = (not stand) or _show_virtual_inst
	if not stand:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var inst: String = AppState.get_active_instrument()
	var noun: String = "Fingering"
	if inst == MusicTheory.INSTRUMENT_PIANO:
		noun = "Keys"
	elif inst == MusicTheory.INSTRUMENT_GUITAR or inst == MusicTheory.INSTRUMENT_UKULELE:
		noun = "Fretboard"
	elif inst == MusicTheory.INSTRUMENT_TRUMPET:
		noun = "Valves"
	_inst_toggle_btn.text = ("Hide %s" if _show_virtual_inst else "Show %s") % noun
	_inst_toggle_btn.custom_minimum_size = Vector2(0, 44 if narrow_mob else 36)
	if _show_virtual_inst:
		UITheme.style_soft_button(_inst_toggle_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14 if narrow_mob else 13, 12)
	else:
		UITheme.style_soft_button(_inst_toggle_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 14 if narrow_mob else 13, 12)
	_mic_stand_lbl.text = "Real Instrument Mic · Play from the sheet!" if narrow_mob else "Real Instrument Mic: listening — play straight from the sheet music!"
	_mic_stand_lbl.add_theme_font_size_override("font_size", 14 if narrow_mob else 13)
	_mic_stand_row.vertical = false


func _effective_width() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if size.x > 1.0:
		return minf(size.x, vp_w)
	return vp_w


func is_options_expanded() -> bool:
	return _options_expanded


func set_options_expanded(expanded: bool) -> void:
	_options_expanded = expanded
	_sync_options_visibility(_effective_width() < SMALL_MOBILE_BREAKPOINT)


func _sync_options_visibility(narrow_mob: bool) -> void:
	if _options_btn != null:
		_options_btn.visible = narrow_mob
		_options_btn.text = "⚙ Options ▴" if _options_expanded else "⚙ Options ▾"
		_options_btn.custom_minimum_size = Vector2(0, 48 if narrow_mob else 38)
		var opt_fs: int = 15 if narrow_mob else 13
		if _options_expanded:
			UITheme.style_soft_button(_options_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, opt_fs)
		else:
			UITheme.style_soft_button(_options_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, opt_fs)
		if narrow_mob:
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb := _options_btn.get_theme_stylebox(st_name) as StyleBoxFlat
				if sb != null:
					sb.content_margin_left = 12
					sb.content_margin_right = 12
	if _options_container != null:
		_options_container.visible = (not narrow_mob) or _options_expanded
	if _import_btn != null:
		_import_btn.visible = not narrow_mob
	if _options_import_btn != null:
		_options_import_btn.visible = narrow_mob


func _apply_voice_mobile_layout(narrow_mob: bool) -> void:
	var inst_id: String = AppState.get_active_instrument()
	var is_voice: bool = (InstrumentRegistry.get_module(inst_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	if _song_meta_lbl != null:
		_song_meta_lbl.visible = not (narrow_mob and is_voice)
	if _inst_stage != null:
		_inst_stage.add_theme_constant_override("separation", 5 if narrow_mob else 8)
	if _meter != null and is_voice:
		var use_thin: bool = narrow_mob or _hide_cues
		if _meter.thin_mode != use_thin:
			_meter.set_thin_mode(use_thin)
		_meter.custom_minimum_size = Vector2(0, (54 if narrow_mob else 44) if use_thin else 126)
	if _play_lane != null and is_voice:
		_play_lane.custom_minimum_size = Vector2(0, 220.0 if narrow_mob else 176.0)
	if is_instance_valid(_voice_btn_box):
		_voice_btn_box.vertical = narrow_mob
		_voice_btn_box.alignment = BoxContainer.ALIGNMENT_BEGIN if narrow_mob else BoxContainer.ALIGNMENT_CENTER
		_voice_btn_box.add_theme_constant_override("separation", 5 if narrow_mob else 10)
		for i in range(_voice_action_btns.size()):
			var vb: Button = _voice_action_btns[i]
			if not is_instance_valid(vb):
				continue
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else Control.SIZE_SHRINK_CENTER
			vb.custom_minimum_size = Vector2(0, 48 if narrow_mob else 44)
			var vfs: int = 15 if narrow_mob else 13
			if i == 0:
				UITheme.style_soft_button(vb, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, vfs)
			else:
				UITheme.style_soft_button(vb, UITheme.BG_SUBTLE, UITheme.TEXT_DARK if narrow_mob else UITheme.TEXT_MUTED, vfs)


func _refresh_song_header_text(narrow_mob: bool) -> void:
	if _song_title_lbl == null or _song_meta_lbl == null:
		return
	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	var rec_inst_id: String = str(song.get("recommended_inst", MusicTheory.INSTRUMENT_PIANO))
	var rec_name: String = InstrumentRegistry.get_module(rec_inst_id).get_display_name()
	if narrow_mob:
		_song_title_lbl.text = "%s · Lv %d" % [str(song["title"]), int(song["level"])]
		_song_title_lbl.add_theme_font_size_override("font_size", 20)
		_song_meta_lbl.text = "%s · Great on %s" % [str(song["scale_tag"]), rec_name]
		_song_meta_lbl.add_theme_font_size_override("font_size", 14)
	else:
		_song_title_lbl.text = "%s  —  %s (Lv %d)" % [str(song["title"]), str(song["culture"]), int(song["level"])]
		_song_title_lbl.add_theme_font_size_override("font_size", 19)
		_song_meta_lbl.text = "%s  |  Great on %s (playable on all %d instruments) — %s" % [str(song["scale_tag"]), rec_name, InstrumentRegistry.get_all_ids().size(), str(song["story"])]
		_song_meta_lbl.add_theme_font_size_override("font_size", 13)


func _refresh_play_btn_label(narrow_mob: bool) -> void:
	if _play_btn == null:
		return
	var btn_h: float = 52.0 if narrow_mob else 42.0
	var btn_w: float = 0.0 if narrow_mob else 142.0
	var fs: int = 17 if narrow_mob else 14
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else Control.SIZE_SHRINK_BEGIN
	if _is_playing:
		_play_btn.text = "■ STOP"
		_play_btn.custom_minimum_size = Vector2(btn_w, btn_h)
		UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, fs)
	else:
		_play_btn.text = "▶ PLAY" if narrow_mob else "▶ PLAY SONG"
		_play_btn.custom_minimum_size = Vector2(btn_w, btn_h)
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, fs)


func _refresh_drawer_button_sizing(narrow_mob: bool) -> void:
	var dh: float = 46.0 if narrow_mob else 38.0
	var dfs: int = 15 if narrow_mob else 13
	if _options_import_btn != null:
		_options_import_btn.custom_minimum_size = Vector2(0, dh)
		UITheme.style_soft_button(_options_import_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, dfs)
	_refresh_step_btn()
	if _demo_btn != null:
		_demo_btn.custom_minimum_size = Vector2(0, dh)
		UITheme.style_soft_button(_demo_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, dfs)
	if _mode_btn != null:
		_mode_btn.custom_minimum_size = Vector2(0, dh)
		if _wait_mode:
			UITheme.style_soft_button(_mode_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, dfs)
		else:
			UITheme.style_soft_button(_mode_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, dfs)
	if _band_btn != null:
		_band_btn.custom_minimum_size = Vector2(0, dh)
		if _band_on:
			UITheme.style_soft_button(_band_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, dfs)
		else:
			UITheme.style_soft_button(_band_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, dfs)
	_refresh_view_btn()
	_refresh_hand_btn()
	_refresh_speed_btn()
	_refresh_loop_btn()
	_refresh_cue_btn()


func _update_responsive_layout() -> void:
	var w: float = _effective_width()
	var narrow_mob: bool = (w < SMALL_MOBILE_BREAKPOINT)
	var narrow_state: int = 1 if narrow_mob else 0
	if _was_narrow_mobile != narrow_state:
		_was_narrow_mobile = narrow_state
		if narrow_mob:
			_options_expanded = false

	_sync_options_visibility(narrow_mob)

	if _stage_card != null:
		var st_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18 if narrow_mob else 20, true)
		st_sb.content_margin_top = 6 if narrow_mob else 12
		st_sb.content_margin_bottom = 6 if narrow_mob else 12
		st_sb.content_margin_left = 10 if narrow_mob else 14
		st_sb.content_margin_right = 10 if narrow_mob else 14
		_stage_card.add_theme_stylebox_override("panel", st_sb)
	if _stage_vbox != null:
		_stage_vbox.add_theme_constant_override("separation", 5 if narrow_mob else 10)
	_refresh_song_header_text(narrow_mob)

	var btn_h: float = 48.0 if narrow_mob else 42.0
	if _choose_song_btn != null:
		var cnt: int = SongbookCatalog.get_all_songs().size()
		_choose_song_btn.text = "Songs (%d) ▾" % cnt if narrow_mob else "Choose Song (%d) ▾" % cnt
		_choose_song_btn.custom_minimum_size = Vector2(0, btn_h)
		_choose_song_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else Control.SIZE_SHRINK_BEGIN
		UITheme.style_button(_choose_song_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16 if narrow_mob else 14)
	if _record_btn != null:
		_record_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_soft_button(_record_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 15 if narrow_mob else 13)
		if narrow_mob:
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var rsb := _record_btn.get_theme_stylebox(st_name) as StyleBoxFlat
				if rsb != null:
					rsb.content_margin_left = 12
					rsb.content_margin_right = 12
	_refresh_play_btn_label(narrow_mob)
	_refresh_drawer_button_sizing(narrow_mob)

	var compact_hdr: bool = (w < 820.0)
	if _hdr_box != null:
		_hdr_box.vertical = compact_hdr
		_hdr_box.add_theme_constant_override("separation", 4 if narrow_mob else 10)
	if _hdr_actions != null:
		_hdr_actions.vertical = narrow_mob
		_hdr_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else (Control.SIZE_SHRINK_BEGIN if compact_hdr else Control.SIZE_SHRINK_END)
		_hdr_actions.add_theme_constant_override("separation", 4 if narrow_mob else 8)
	if _hdr_row1 != null:
		_hdr_row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else Control.SIZE_SHRINK_BEGIN
		_hdr_row1.add_theme_constant_override("separation", 8)
	if _hdr_row2 != null:
		_hdr_row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_mob else Control.SIZE_SHRINK_BEGIN
		_hdr_row2.add_theme_constant_override("separation", 8)

	var stack_stage: bool = (w < 720.0)
	if is_instance_valid(_stage_split):
		_stage_split.vertical = stack_stage
	if is_instance_valid(_stage_side):
		_stage_side.custom_minimum_size.x = 0.0 if stack_stage else _stage_side_w
	if is_instance_valid(_wind):
		_wind.custom_minimum_size.x = 240.0 if narrow_mob else 360.0
	if is_instance_valid(_trumpet):
		_trumpet.custom_minimum_size.x = 240.0 if narrow_mob else 360.0
	if _play_lane != null:
		var inst_m: InstrumentModule = InstrumentRegistry.get_module(AppState.get_active_instrument())
		if inst_m.get_notation_mode() != MusicTheory.NOTATION_PITCH_BAR_ONLY:
			_play_lane.custom_minimum_size = Vector2(0, _compute_sheet_lane_height(narrow_mob, _play_lane.get_active_clef()))
	_apply_voice_mobile_layout(narrow_mob)
	_apply_mic_stand_visibility()
	_refresh_step_banner()
	_sync_piano_range()


func _build_ui() -> void:
	# --- CALM, UNIFIED SINGLE-CARD STORYBOOK SONG STAGE ---
	_stage_card = PanelContainer.new()
	_stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true)
	st_sb.content_margin_top = 12
	st_sb.content_margin_bottom = 12
	st_sb.content_margin_left = 14
	st_sb.content_margin_right = 14
	_stage_card.add_theme_stylebox_override("panel", st_sb)
	add_child(_stage_card)

	_stage_vbox = VBoxContainer.new()
	_stage_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_vbox.add_theme_constant_override("separation", 10)
	_stage_card.add_child(_stage_vbox)
	var stv: VBoxContainer = _stage_vbox

	# Row 1: Current Song Title + Choose Song Dialog + Import Sheet / Options + Record + PLAY!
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

	_hdr_actions = BoxContainer.new()
	_hdr_actions.vertical = false
	_hdr_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_actions.add_theme_constant_override("separation", 8)
	_hdr_box.add_child(_hdr_actions)

	_hdr_row1 = HBoxContainer.new()
	_hdr_row1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_row1.add_theme_constant_override("separation", 8)
	_hdr_actions.add_child(_hdr_row1)

	_choose_song_btn = Button.new()
	_choose_song_btn.text = "Choose Song (22) ▾"
	_choose_song_btn.custom_minimum_size = Vector2(0, 42)
	_choose_song_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_choose_song_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_choose_song_btn.pressed.connect(func(): choose_song_requested.emit(_song_id))
	_hdr_row1.add_child(_choose_song_btn)

	_import_btn = Button.new()
	_import_btn.text = "+ Import Sheet"
	_import_btn.custom_minimum_size = Vector2(0, 42)
	_import_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_import_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	_import_btn.pressed.connect(func(): import_sheet_requested.emit())
	_hdr_row1.add_child(_import_btn)

	_record_btn = Button.new()
	_record_btn.text = "● Record"
	_record_btn.tooltip_text = "Record a melody from your mic or instrument into sheet music"
	_record_btn.custom_minimum_size = Vector2(0, 42)
	_record_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_record_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 13)
	_record_btn.pressed.connect(func(): record_melody_requested.emit())
	_hdr_row1.add_child(_record_btn)

	_hdr_row2 = HBoxContainer.new()
	_hdr_row2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_row2.add_theme_constant_override("separation", 8)
	_hdr_actions.add_child(_hdr_row2)

	_play_btn = Button.new()
	_play_btn.text = "▶ PLAY SONG"
	_play_btn.custom_minimum_size = Vector2(142, 42)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	_hdr_row2.add_child(_play_btn)

	_options_btn = Button.new()
	_options_btn.text = "⚙ Options ▾"
	_options_btn.tooltip_text = "Show or hide tempo, loop, backing band & reading cue options"
	_options_btn.custom_minimum_size = Vector2(0, 48)
	_options_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_options_btn.visible = false
	UITheme.style_soft_button(_options_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15)
	_options_btn.pressed.connect(func():
		set_options_expanded(not _options_expanded)
		AudioEngine.play_sfx_tap()
	)
	_hdr_row2.add_child(_options_btn)

	# Row 2: Collapsible Secondary Practice Controls (auto-collapsed on mobile < 560px, always expanded >= 560px)
	_options_container = VBoxContainer.new()
	_options_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_container.add_theme_constant_override("separation", 6)
	stv.add_child(_options_container)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 6)
	_options_container.add_child(ctrl_row)

	_options_import_btn = Button.new()
	_options_import_btn.text = "+ Import Sheet"
	_options_import_btn.custom_minimum_size = Vector2(0, 38)
	_options_import_btn.visible = false
	UITheme.style_soft_button(_options_import_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	_options_import_btn.pressed.connect(func(): import_sheet_requested.emit())
	ctrl_row.add_child(_options_import_btn)

	_demo_btn = Button.new()
	_demo_btn.text = "Hear Demo"
	_demo_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_demo_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	_demo_btn.pressed.connect(_play_demo)
	ctrl_row.add_child(_demo_btn)

	_step_btn = Button.new()
	_step_btn.text = "Step-by-Step: OFF"
	_step_btn.custom_minimum_size = Vector2(0, 38)
	_step_btn.tooltip_text = "Learn Step-by-Step: master 2-bar chunks at 70% -> 85% -> 100% speed, then stitch them together"
	_step_btn.pressed.connect(func():
		set_step_by_step_mode(not _step_by_step_on)
		AudioEngine.play_sfx_tap()
		if _is_playing:
			start_song()
	)
	ctrl_row.add_child(_step_btn)
	_refresh_step_btn()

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
		_set_wait_mode(not _wait_mode)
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
		var narrow_m: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
		var b_fs: int = 15 if narrow_m else 13
		_band_btn.text = "Band: ON" if _band_on else "Band: OFF"
		if _band_on:
			UITheme.style_soft_button(_band_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, b_fs)
		else:
			UITheme.style_soft_button(_band_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, b_fs)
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

	# Step-by-Step chunk banner (warm honey strip above the sheet; hidden unless Step-by-Step is ON)
	_build_step_banner(stv)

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

	# Real Instrument (Mic) music-stand row: listening status + 1-tap Show Keys/Fretboard toggle
	_mic_stand_row = BoxContainer.new()
	_mic_stand_row.vertical = false
	_mic_stand_row.visible = false
	_mic_stand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_stand_row.add_theme_constant_override("separation", 8)
	stv.add_child(_mic_stand_row)

	_mic_stand_lbl = UITheme.make_label("Real Instrument Mic: play straight from the sheet music!", 13, UITheme.ROSE_SHADOW)
	_mic_stand_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_stand_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mic_stand_row.add_child(_mic_stand_lbl)

	_inst_toggle_btn = Button.new()
	_inst_toggle_btn.text = "Show Keys"
	_inst_toggle_btn.custom_minimum_size = Vector2(0, 38)
	_inst_toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inst_toggle_btn.pressed.connect(func():
		set_virtual_instrument_visible(not _show_virtual_inst)
		AudioEngine.play_sfx_tap()
	)
	_mic_stand_row.add_child(_inst_toggle_btn)

	# Active Instrument Stage
	_inst_stage = VBoxContainer.new()
	_inst_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_stage.add_theme_constant_override("separation", 8)
	stv.add_child(_inst_stage)

	_rebuild_instrument_stage()


func _refresh_view_btn() -> void:
	if _view_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_view_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	var eff_mode: String = get_view_mode()
	if eff_mode == "page":
		_view_btn.text = "View: Page"
		UITheme.style_soft_button(_view_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, fs)
	else:
		_view_btn.text = "View: Scroll"
		UITheme.style_soft_button(_view_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, fs)


func _refresh_hand_btn() -> void:
	if _hand_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_hand_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	match _hand_mode:
		"rh":
			_hand_btn.text = "Hands: RH"
			UITheme.style_soft_button(_hand_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, fs)
		"lh":
			_hand_btn.text = "Hands: LH"
			UITheme.style_soft_button(_hand_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, fs)
		_:
			_hand_btn.text = "Hands: Both"
			UITheme.style_soft_button(_hand_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, fs)


func _refresh_speed_btn() -> void:
	if _speed_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_speed_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	_speed_btn.text = "Speed: %d%%" % int(round(_speed_mult * 100.0))
	if _speed_mult < 0.95:
		UITheme.style_soft_button(_speed_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, fs)
	else:
		UITheme.style_soft_button(_speed_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, fs)


func _refresh_loop_btn() -> void:
	if _loop_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_loop_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	if _has_valid_loop():
		if _loop_start_bar == _loop_end_bar:
			_loop_btn.text = "Loop: Bar %d ✕" % (_loop_start_bar + 1)
		else:
			_loop_btn.text = "Loop: Bars %d–%d ✕" % [_loop_start_bar + 1, _loop_end_bar + 1]
		UITheme.style_soft_button(_loop_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, fs)
	else:
		_loop_btn.text = "Loop: Off"
		UITheme.style_soft_button(_loop_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, fs)


func _refresh_cue_btn() -> void:
	if _cue_btn == null:
		return
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15 if narrow_mob else 13
	_cue_btn.custom_minimum_size = Vector2(0, 46 if narrow_mob else 38)
	var stage: int = clampi(_cue_stage, AppState.CUE_STAGE_GUIDED, AppState.CUE_STAGE_SIGHT_READ)
	if stage == AppState.CUE_STAGE_SIGHT_READ:
		_cue_btn.text = "Sight-Read"
		UITheme.style_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, fs, 12)
	elif stage == AppState.CUE_STAGE_BRIDGE:
		_cue_btn.text = "Cues: Bridge"
		UITheme.style_soft_button(_cue_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, fs)
	else:
		_cue_btn.text = "Cues: Guided"
		UITheme.style_soft_button(_cue_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, fs)


func _refresh_toolbar_visibility() -> void:
	var inst: String = AppState.get_active_instrument()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	var is_voice: bool = (mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	if _view_btn != null:
		_view_btn.visible = not is_voice
	if _loop_btn != null:
		_loop_btn.visible = not is_voice
	if _hand_btn != null:
		_hand_btn.visible = mod.supports_two_hand() and (not _lh_events.is_empty())
	_refresh_view_btn()
	_refresh_hand_btn()
	_refresh_loop_btn()


func _apply_view_mode_visibility() -> void:
	if _play_lane == null or _page_view == null:
		return
	var inst: String = AppState.get_active_instrument()
	var is_voice: bool = (InstrumentRegistry.get_module(inst).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)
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
	return InstrumentRegistry.get_module(AppState.get_active_instrument()).supports_two_hand() and _hand_mode == "lh" and not _lh_events.is_empty()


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
	if _step_by_step_on:
		# Clearing the loop hands control back to the learner: leave Step-by-Step mode cleanly.
		set_step_by_step_mode(false)
		AudioEngine.play_sfx_tap()
		return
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

	_refresh_song_header_text(_effective_width() < SMALL_MOBILE_BREAKPOINT)
	_reload_song_events()
	if _step_by_step_on:
		_reset_step_progress()
	_update_choose_song_label()


func _reload_song_events() -> void:
	var inst: String = AppState.get_active_instrument()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	var song: Dictionary = SongbookCatalog.get_song(_song_id)
	_events = SongbookCatalog.build_playable_events(_song_id, inst)
	if mod.supports_two_hand():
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
	var narrow_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var lane_h: float = (220.0 if narrow_mob else 176.0) if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY else _compute_sheet_lane_height(narrow_mob, clef)
	_play_lane.custom_minimum_size = Vector2(0, lane_h)
	_apply_voice_mobile_layout(narrow_mob)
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
	if _piano == null or not InstrumentRegistry.get_module(AppState.get_active_instrument()).supports_two_hand():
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
	_voice_btn_box = null
	_voice_action_btns.clear()
	_stage_split = null
	_stage_side = null
	if _tone_pill != null:
		_tone_pill.reset()

	var inst_id: String = AppState.get_active_instrument()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
	_active_inst_built = inst_id
	_stage_side_w = 250.0
	var guided_cues: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED)
	if _play_lane != null:
		_play_lane.set_instrument(inst_id)
		_play_lane.set_cue_stage(_cue_stage)
	if _page_view != null:
		_page_view.set_instrument(inst_id)
		_page_view.set_cue_stage(_cue_stage)

	var nmode: String = mod.get_notation_mode()

	# SIGHT-READING MODE (cue_stage == 2): Hide on-screen keys/diagrams; keep sheet music above!
	# Strictly enforces 3-tier instrument notation policy (NEVER add _meter for set-pitch instruments!).
	if _hide_cues:
		if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			var narrow_m: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 54 if narrow_m else 44)
			_inst_stage.add_child(UITheme.make_label("Sing into your mic and match the glowing pitch bar above!", 14 if narrow_m else 13, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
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
		_apply_mic_stand_visibility()
		_sync_active_note_guides()
		return

	var ctx: Dictionary = {
		"guided_cues": guided_cues,
		"on_note_played": _handle_played_midi,
		"on_strum_chord": _strum_current_chord,
		"get_target_midi": _get_current_target_midi,
	}
	var handles: Dictionary = mod.build_songbook_stage(_inst_stage, ctx)
	_piano = handles.get("piano") as PianoWidget
	_guitar = handles.get("guitar") as GuitarFretboardWidget
	_ukulele = handles.get("ukulele") as UkuleleFretboardWidget
	_bowed = handles.get("bowed") as BowedStringWidget
	_wind = handles.get("wind") as WindFingeringWidget
	_trumpet = handles.get("trumpet") as TrumpetValveWidget
	_meter = handles.get("meter") as PitchMeterWidget
	_staff = handles.get("staff") as StaffWidget
	_stage_split = handles.get("stage_split") as BoxContainer
	_stage_side = handles.get("stage_side") as Control
	_stage_side_w = float(handles.get("side_w", 250.0))
	# Upgrade Singing action buttons ("Hear Target Note" / "Quiet Room: Advance Note")
	# into a responsive BoxContainer so narrow mobile gets spacious full-width 48px buttons!
	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var flow_node: HFlowContainer = null
		for child in _inst_stage.get_children():
			if child is HFlowContainer:
				flow_node = child as HFlowContainer
				break
		if flow_node != null:
			_voice_btn_box = BoxContainer.new()
			_voice_btn_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_voice_btn_box)
			var btns_to_move: Array[Button] = []
			for fc in flow_node.get_children():
				if fc is Button:
					btns_to_move.append(fc as Button)
			for b in btns_to_move:
				flow_node.remove_child(b)
				_voice_btn_box.add_child(b)
				_voice_action_btns.append(b)
			_inst_stage.remove_child(flow_node)
			flow_node.queue_free()
	if _piano != null:
		_sync_piano_range()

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
		var mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
		var cl: String = "grand" if (mod.supports_grand_staff() and target_m < 60) else mod.get_default_clef()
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
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	var tim: String = mod.get_timbre()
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

	if mod.supports_two_hand() and not _lh_events.is_empty() and _hand_mode != "rh":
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
						AudioEngine.play_chord(lms, ldur_sec, tim, 0.012)
					elif lms.size() == 1:
						AudioEngine.play_note(lms[0], ldur_sec, tim, 0.62)


func _strum_current_chord() -> void:
	if _events.is_empty():
		return
	var idx: int = _skip_rests_from(_events, _active_idx)
	if idx >= _events.size():
		return
	var ch: String = str(_events[idx]["chord"])
	var inst: String = AppState.get_active_instrument()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	if inst == MusicTheory.INSTRUMENT_UKULELE:
		AudioEngine.play_ukulele_chord(ch, 1.0)
	elif inst == MusicTheory.INSTRUMENT_GUITAR:
		AudioEngine.play_guitar_chord(ch, 1.0)
	else:
		AudioEngine.play_chord(MusicTheory.chord_symbol_to_midis(ch, 4), 1.0, mod.get_timbre(), 0.02)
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
	_reset_timing_stats()
	if _step_by_step_on and not _step_complete:
		if _chunk_total <= 0:
			_chunk_total = _compute_chunk_total()
		_apply_chunk_settings()
	_begin_chunk_pass()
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

	_refresh_play_btn_label(_effective_width() < SMALL_MOBILE_BREAKPOINT)
	if _tone_pill != null:
		_tone_pill.reset()

	var inst_id: String = AppState.get_active_instrument()
	if _hide_cues or InstrumentRegistry.get_module(inst_id).uses_mic_by_default() or AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_MIC:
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
		_refresh_play_btn_label(_effective_width() < SMALL_MOBILE_BREAKPOINT)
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
			_on_loop_pass_complete()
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
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
	var tim: String = mod.get_timbre()
	var sec_per_beat: float = 60.0 / maxf(45.0, bpm)
	var lh_only: bool = _is_lh_only_focus()

	# Sound Bass-Clef LH accompaniment cleanly on its beat for two-hand instruments!
	if mod.supports_two_hand() and not _lh_events.is_empty():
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
						AudioEngine.play_chord(lms, ldur, tim, 0.01)
					elif lms.size() == 1:
						AudioEngine.play_note(lms[0], ldur, tim, 0.40)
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

	if not _events.is_empty() and not (_step_by_step_on and _has_valid_loop()):
		var last_ev: Dictionary = _events[_events.size() - 1]
		if _current_beat >= float(last_ev["beat"]) + float(last_ev["dur"]) + 0.8:
			_finish_song()


func _on_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not is_visible_in_tree():
		return
	var inst_id: String = AppState.get_active_instrument()
	var tim: String = InstrumentRegistry.get_module(inst_id).get_timbre()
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
			_chunk_pass_wrong += 1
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
		if not _wait_mode:
			_grade_hit_timing(lh_beat)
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
				_on_loop_pass_complete()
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

	var active_mod: InstrumentModule = InstrumentRegistry.get_module(AppState.get_active_instrument())
	var active_timbre: String = active_mod.get_timbre()

	# In Two-Hand "both" mode, accept concurrent Left-Hand bass notes cleanly without penalty!
	if not ok and active_mod.supports_two_hand() and _hand_mode == "both" and not _lh_events.is_empty():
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
		_chunk_pass_wrong += 1
		var err_bar: int = int(target_ev.get("bar", 0))
		_bar_errors[err_bar] = int(_bar_errors.get(err_bar, 0)) + 1
		AppState.record_note_attempt(target_m, false)
		return

	target_ev["hit"] = true
	_hits += 1
	_combo += 1
	AppState.record_note_attempt(target_m, true)
	if not _wait_mode:
		_grade_hit_timing(target_beat)

	# Musical accompaniment on Wait Mode hits: sound LH bass notes for two-hand instruments or chord pulse for Band!
	if _wait_mode:
		var sounded_lh: bool = false
		if active_mod.supports_two_hand() and _hand_mode == "both" and not _lh_events.is_empty():
			for lh_ev in _lh_events:
				if _is_rest_event(lh_ev):
					continue
				if absf(float(lh_ev.get("beat", -99.0)) - target_beat) < 0.12:
					if not bool(lh_ev.get("hit", false)):
						lh_ev["hit"] = true
						var lms: Array[int] = _event_midis(lh_ev)
						if lms.size() >= 2:
							AudioEngine.play_chord(lms, 0.65, active_timbre, 0.012)
						elif lms.size() == 1:
							AudioEngine.play_note(lms[0], 0.65, active_timbre, 0.55)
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
			_on_loop_pass_complete()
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

	if _active_idx >= _events.size() and not (_step_by_step_on and _has_valid_loop()):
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
		_hit_from_mic = true
		_handle_played_midi(target_m)
		_hit_from_mic = false


# --- Combined Pitch + Rhythm Timing Grading (Tempo mode) ---

func _reset_timing_stats() -> void:
	_timing_on_beat = 0
	_timing_early = 0
	_timing_late = 0
	_timing_err_sum = 0.0


# Grades a correct pitch hit against its written beat: |err| <= 0.18 beat = ON BEAT!,
# negative = EARLY, positive = LATE. Returns the graded label.
func _grade_hit_timing(target_beat: float) -> String:
	var beat_err: float = _current_beat - target_beat
	if _hit_from_mic:
		var song: Dictionary = SongbookCatalog.get_song(_song_id)
		var bpm: float = maxf(45.0, float(song.get("bpm", 96)) * _speed_mult)
		beat_err -= MIC_LATENCY_COMP_SEC * (bpm / 60.0)
	_timing_err_sum += beat_err
	var label: String = "ON BEAT!"
	var col: Color = UITheme.GREEN
	if absf(beat_err) <= TIMING_ON_BEAT_WINDOW:
		_timing_on_beat += 1
	elif beat_err < 0.0:
		_timing_early += 1
		label = "EARLY"
		col = UITheme.YELLOW_SHADOW
	else:
		_timing_late += 1
		label = "LATE"
		col = UITheme.ORANGE
	if _play_lane != null:
		_play_lane.trigger_timing_feedback(label, col)
	return label


func get_timing_summary() -> Dictionary:
	var total: int = _timing_on_beat + _timing_early + _timing_late
	var pct: float = (float(_timing_on_beat) * 100.0 / float(total)) if total > 0 else 0.0
	var avg: float = (_timing_err_sum / float(total)) if total > 0 else 0.0
	var tip: String = "Switch to Tempo mode to measure your rhythm precision!"
	if total > 0:
		if pct >= 80.0:
			tip = "Great groove! Rock-steady timing!"
		elif _timing_early > _timing_late or (_timing_early == _timing_late and avg < 0.0):
			tip = "Slightly early — relax into the snare beat!"
		else:
			tip = "Slightly late — anticipate the barline!"
	return {
		"total": total,
		"on_beat": _timing_on_beat,
		"early": _timing_early,
		"late": _timing_late,
		"on_beat_pct": pct,
		"avg_offset_beats": avg,
		"tip": tip,
	}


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

	# Rhythm Precision pill + 1-line timing coach tip (Tempo mode only)
	var timing: Dictionary = get_timing_summary()
	if int(timing["total"]) >= 3:
		var t_pct: int = int(round(float(timing["on_beat_pct"])))
		var t_col: Color = UITheme.GREEN if t_pct >= 80 else (UITheme.YELLOW_SHADOW if t_pct >= 55 else UITheme.ORANGE)
		var t_row := HFlowContainer.new()
		t_row.add_theme_constant_override("h_separation", 8)
		t_row.add_theme_constant_override("v_separation", 4)
		v.add_child(t_row)
		var t_pill := UITheme.make_pill("Rhythm Precision: %d%% On Beat" % t_pct, t_col, Color.WHITE, 13)
		t_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t_row.add_child(t_pill)
		var t_tip := UITheme.make_label(str(timing["tip"]), 13, UITheme.TEXT_MUTED)
		t_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t_tip.custom_minimum_size.x = 200.0
		t_row.add_child(t_tip)

	var actions_flow := HFlowContainer.new()
	actions_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions_flow.add_theme_constant_override("h_separation", 8)
	actions_flow.add_theme_constant_override("v_separation", 6)
	row.add_child(actions_flow)

	var inst_id: String = AppState.get_active_instrument()
	if not _trouble_bars.is_empty() and InstrumentRegistry.get_module(inst_id).get_notation_mode() != MusicTheory.NOTATION_PITCH_BAR_ONLY:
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
