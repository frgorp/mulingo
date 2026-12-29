class_name PopStageScreen
extends VBoxContainer

# Interactive Pop Song Workshop & Backing Band Screen ("Pop Band" tab)!
# Bridges beginners from isolated drills -> playing full multi-section pop songs:
#  - Verse / Pre-Chorus / Chorus chord charts + Nashville Roman Numerals (I, V, vi, IV)
#  - Real syncopated Pop melodies (beamed eighths, rests, ties) & transposed key signatures on StaffWidget
#  - Live procedural Pop Backing Band (Kick, Snare, Hi-Hat + Electric/Synth Bassline!)
#  - Key & Capo Transposer (play any pop key using easy C or G shapes + Capo fret helper!)
#  - Section Looper (Full Song / Loop Verse / Loop Chorus) + Tempo Trainer (56-136 BPM)
#  - Animated Strumming (↓/↑ Island Strum) & Piano Comping (BASS/CHORD) groove coach
#  - 3-Stage Reading Scaffolding (Guided / Bridge / Sight-Read), native USB/BT MIDI input,
#    and strict 3-tier instrument notation policy!

signal celebration_requested
signal choose_song_requested(current_song_id: String)

var _song_id: String = "starlight_anthem"
var _transpose_semis: int = 0
var _section_mode: String = "all" # "all", "verse", "chorus"
var _bpm: float = 106.0
var _band_on: bool = true
var _cue_stage: int = 0
var _hide_cues: bool = false

var _bars: Array[Dictionary] = []
var _is_playing: bool = false
var _count_in_beats: float = 0.0
var _last_count_tick: int = -1
var _bar_idx: int = 0
var _slot_idx: int = -1 # 0..7 eighth-note slots per bar
var _slot_accum: float = 0.0
var _hits: int = 0
var _total_slots_hit: int = 0

var _hdr_box: BoxContainer
var _hdr_actions: HFlowContainer
var _song_title_lbl: Label
var _choose_song_btn: Button
var _sec_opt: OptionButton
var _key_opt: OptionButton
var _capo_pill: PanelContainer
var _play_btn: Button
var _bpm_lbl: Label
var _band_btn: Button
var _cue_btn: Button
var _capo_lbl: Label
var _groove_tip_lbl: Label
var _stage_widget: PopBandStageWidget
var _inst_stage: VBoxContainer
var _result_card: PanelContainer
var _result_inner: VBoxContainer

var _stage_splits: Array[BoxContainer] = []
var _stage_side_cols: Array[Dictionary] = [] # [{ctrl: Control, wide_w: float}]
var _strum_rows: Array[BoxContainer] = []

var _piano: PianoWidget
var _guitar: GuitarFretboardWidget
var _ukulele: UkuleleFretboardWidget
var _bowed: BowedStringWidget
var _wind: WindFingeringWidget
var _trumpet: TrumpetValveWidget
var _staff: StaffWidget
var _meter: PitchMeterWidget
var _vocal_lane: VocalPitchLaneWidget
var _strum_down_btn: Button
var _strum_up_btn: Button
var _active_inst_built: String = ""


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_cue_stage = AppState.get_cue_stage()
	_hide_cues = (_cue_stage >= AppState.CUE_STAGE_SIGHT_READ)
	_build_ui()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	MidiInputEngine.note_on.connect(_on_midi_note_on)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func refresh() -> void:
	var active_inst: String = AppState.get_active_instrument()
	var app_stage: int = AppState.get_cue_stage()
	var stage_changed: bool = (app_stage != _cue_stage)
	if stage_changed:
		_cue_stage = app_stage
		_hide_cues = (_cue_stage >= AppState.CUE_STAGE_SIGHT_READ)
		_refresh_cue_btn()

	if active_inst != _active_inst_built or stage_changed:
		_rebuild_instrument_stage()
	_refresh_capo_banner()
	_sync_stage_to_current_bar()
	_update_responsive_layout()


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

	if _capo_pill != null and _capo_lbl != null:
		var narrow_capo: bool = (w < 540.0)
		_capo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if narrow_capo else TextServer.AUTOWRAP_OFF
		_capo_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_capo else Control.SIZE_SHRINK_BEGIN
		_capo_pill.custom_minimum_size.x = maxf(220.0, w - 32.0) if narrow_capo else 0.0

	var stack_stage: bool = (w < 720.0)
	for sp in _stage_splits:
		if is_instance_valid(sp):
			sp.vertical = stack_stage
	for entry in _stage_side_cols:
		var ctrl: Control = entry["ctrl"]
		if is_instance_valid(ctrl):
			ctrl.custom_minimum_size.x = 0.0 if stack_stage else float(entry["wide_w"])

	var stack_strum: bool = (w < 500.0)
	for sr in _strum_rows:
		if is_instance_valid(sr):
			sr.vertical = stack_strum


func _build_ui() -> void:
	# --- UNIFIED SINGLE-CARD STORYBOOK POP WORKSHOP ---
	var stage_card := PanelContainer.new()
	stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true)
	top_sb.content_margin_top = 12
	top_sb.content_margin_bottom = 12
	top_sb.content_margin_left = 14
	top_sb.content_margin_right = 14
	stage_card.add_theme_stylebox_override("panel", top_sb)
	add_child(stage_card)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 10)
	stage_card.add_child(tv)

	# Row 1: Current Song + Subtitle | Choose Pop Song Dialog + PLAY WITH BAND!
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_box.add_theme_constant_override("separation", 10)
	tv.add_child(_hdr_box)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_v.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(title_v)

	_song_title_lbl = UITheme.make_heading("Starlight Anthem", 19, UITheme.TEXT_DARK)
	_song_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_v.add_child(_song_title_lbl)

	_groove_tip_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	title_v.add_child(_groove_tip_lbl)

	_hdr_actions = HFlowContainer.new()
	_hdr_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_actions.add_theme_constant_override("h_separation", 8)
	_hdr_actions.add_theme_constant_override("v_separation", 6)
	_hdr_box.add_child(_hdr_actions)

	_choose_song_btn = Button.new()
	_choose_song_btn.text = "Choose Pop Song (%d) ▾" % PopSongCatalog.SONGS.size()
	_choose_song_btn.custom_minimum_size = Vector2(0, 42)
	_choose_song_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_choose_song_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_choose_song_btn.pressed.connect(func(): choose_song_requested.emit(_song_id))
	_hdr_actions.add_child(_choose_song_btn)

	_play_btn = Button.new()
	_play_btn.text = "▶ PLAY WITH BAND"
	_play_btn.custom_minimum_size = Vector2(166, 42)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	_hdr_actions.add_child(_play_btn)

	# Row 2: Calm Secondary Controls (Section, Key, Capo pill, -8/BPM/+8, Band, 3-Stage Cues)
	var r2 := HFlowContainer.new()
	r2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_theme_constant_override("h_separation", 8)
	r2.add_theme_constant_override("v_separation", 6)
	tv.add_child(r2)

	_sec_opt = OptionButton.new()
	_sec_opt.custom_minimum_size = Vector2(0, 38)
	_sec_opt.add_item("Full Song", 0)
	_sec_opt.add_item("Loop Verse", 1)
	_sec_opt.add_item("Loop Chorus", 2)
	UITheme.style_option_button(_sec_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	_sec_opt.item_selected.connect(func(idx: int):
		var modes := ["all", "verse", "chorus"]
		_select_section_mode(modes[clampi(idx, 0, 2)])
	)
	r2.add_child(_sec_opt)

	_key_opt = OptionButton.new()
	_key_opt.custom_minimum_size = Vector2(0, 38)
	for i in range(MusicTheory.POP_KEYS.size()):
		var k: Dictionary = MusicTheory.POP_KEYS[i]
		_key_opt.add_item("Key: %s" % str(k["name"]), i)
	UITheme.style_option_button(_key_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	_key_opt.item_selected.connect(func(idx: int):
		var k: Dictionary = MusicTheory.POP_KEYS[clampi(idx, 0, MusicTheory.POP_KEYS.size() - 1)]
		_select_key(int(k["semis"]))
	)
	r2.add_child(_key_opt)

	_capo_pill = UITheme.make_pill("No Capo needed — easy Key of C shapes!", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12)
	_capo_lbl = _capo_pill.get_child(0) as Label
	r2.add_child(_capo_pill)

	var slower := Button.new()
	slower.text = "-8"
	slower.custom_minimum_size = Vector2(40, 38)
	UITheme.style_soft_button(slower, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	slower.pressed.connect(func(): _adjust_bpm(-8.0))
	r2.add_child(slower)

	var bpm_p := UITheme.make_pill("106 BPM", Color("#EDE4D2"), UITheme.TEXT_DARK, 12)
	_bpm_lbl = bpm_p.get_child(0) as Label
	r2.add_child(bpm_p)

	var faster := Button.new()
	faster.text = "+8"
	faster.custom_minimum_size = Vector2(40, 38)
	UITheme.style_soft_button(faster, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	faster.pressed.connect(func(): _adjust_bpm(8.0))
	r2.add_child(faster)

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
	r2.add_child(_band_btn)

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
		_sync_stage_to_current_bar()
	)
	r2.add_child(_cue_btn)
	_refresh_cue_btn()

	# --- WARM PARCHMENT POP LEAD SHEET & GROOVE STRIP ---
	_stage_widget = PopBandStageWidget.new()
	_stage_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(_stage_widget)
	_stage_widget.custom_minimum_size = Vector2(0, 162)

	# --- END-OF-SONG CELEBRATION CARD ---
	_result_card = PanelContainer.new()
	_result_card.visible = false
	_result_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF9EA"), UITheme.YELLOW, 16, 2, 3))
	tv.add_child(_result_card)
	_result_inner = VBoxContainer.new()
	_result_inner.add_theme_constant_override("separation", 6)
	_result_card.add_child(_result_inner)

	# --- INSTRUMENT-TAILORED PLAY-ALONG STAGE (seamlessly inside same card!) ---
	_inst_stage = VBoxContainer.new()
	_inst_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_stage.add_theme_constant_override("separation", 8)
	tv.add_child(_inst_stage)

	_rebuild_instrument_stage()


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


func _select_song(song_id: String) -> void:
	stop_pop_jam()
	_song_id = song_id
	var song: Dictionary = PopSongCatalog.get_song(song_id)
	_bpm = float(song.get("bpm", 104))
	_bpm_lbl.text = "%d BPM" % int(_bpm)
	_result_card.visible = false
	if _song_title_lbl != null:
		_song_title_lbl.text = "%s — Pop Band Jam" % str(song["title"])

	var groove: Dictionary = MusicTheory.POP_GROOVES.get(str(song["groove_id"]), MusicTheory.POP_GROOVES["island_strum"])
	_groove_tip_lbl.text = "%s — %s  |  %s" % [str(song["vibe"]), str(groove["name"]), str(song["tip"])]

	_select_section_mode(_section_mode)
	_select_key(_transpose_semis)


func _select_section_mode(sec_mode: String) -> void:
	stop_pop_jam()
	_section_mode = sec_mode
	if _sec_opt != null:
		var idx: int = 0 if sec_mode == "all" else (1 if sec_mode == "verse" else 2)
		_sec_opt.select(idx)
	_rebuild_chart()


func _select_key(semis: int) -> void:
	stop_pop_jam()
	_transpose_semis = semis
	if _key_opt != null:
		for i in range(MusicTheory.POP_KEYS.size()):
			if int(MusicTheory.POP_KEYS[i]["semis"]) == semis:
				_key_opt.select(i)
				break
	_refresh_capo_banner()
	_rebuild_chart()


func _adjust_bpm(delta_bpm: float) -> void:
	_bpm = clampf(_bpm + delta_bpm, 56.0, 136.0)
	_bpm_lbl.text = "%d BPM" % int(_bpm)


func _refresh_capo_banner() -> void:
	if _capo_lbl == null:
		return
	var inst: String = AppState.get_active_instrument()
	if inst == MusicTheory.INSTRUMENT_GUITAR or inst == MusicTheory.INSTRUMENT_UKULELE:
		var cap: Dictionary = MusicTheory.capo_suggestion(_transpose_semis, inst)
		_capo_lbl.text = str(cap["text"]).replace("->", "→")
	else:
		var kname: String = MusicTheory.transpose_chord_symbol("C", _transpose_semis)
		_capo_lbl.text = "Key of %s (%+d semitones) — practice any pop key!" % [kname, _transpose_semis]


func _rebuild_chart() -> void:
	_bars = PopSongCatalog.build_chart(_song_id, _transpose_semis, _section_mode)
	_bar_idx = 0
	_slot_idx = -1
	_hits = 0
	var song: Dictionary = PopSongCatalog.get_song(_song_id)
	_stage_widget.bars = _bars
	_stage_widget.active_bar_idx = 0
	_stage_widget.active_slot_idx = -1
	_stage_widget.groove_id = str(song["groove_id"])
	_stage_widget.instrument_id = AppState.get_active_instrument()
	_stage_widget.hide_cues = _hide_cues
	_stage_widget.groove_hits = 0
	_stage_widget.queue_redraw()
	_sync_stage_to_current_bar()


func _rebuild_instrument_stage() -> void:
	for c in _inst_stage.get_children():
		c.queue_free()

	_stage_splits.clear()
	_stage_side_cols.clear()
	_strum_rows.clear()

	_piano = null
	_guitar = null
	_ukulele = null
	_bowed = null
	_wind = null
	_trumpet = null
	_staff = null
	_meter = null
	_vocal_lane = null
	_strum_down_btn = null
	_strum_up_btn = null

	var inst_id: String = AppState.get_active_instrument()
	var guided_cues: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED)
	var staff_colors: bool = guided_cues and AppState.get_color_keys_enabled()
	_active_inst_built = inst_id
	_stage_widget.instrument_id = inst_id
	_stage_widget.hide_cues = _hide_cues

	# SIGHT-READING MODE (cue_stage == 2): Strictly follows 3-tier notation policy
	# (Staff only for set-pitch / Staff + thin pitch for Violin/Cello / Pitch bar only for Singing)
	if _hide_cues:
		var nmode: String = MusicTheory.get_notation_mode(inst_id)
		var split := BoxContainer.new()
		split.vertical = false
		split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_theme_constant_override("separation", 12)
		_inst_stage.add_child(split)
		_stage_splits.append(split)

		if nmode != MusicTheory.NOTATION_PITCH_BAR_ONLY:
			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 6)
			split.add_child(lv)

			_staff = StaffWidget.new()
			var cl: String = "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if inst_id == MusicTheory.INSTRUMENT_PIANO else "treble")
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = false
			lv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 162 if cl == "grand" else 136)

			if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
				_meter = PitchMeterWidget.new()
				_meter.instrument_id = inst_id
				_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lv.add_child(_meter)
				_meter.set_thin_mode(true)
				_meter.custom_minimum_size = Vector2(0, 44)
		else:
			var vv := VBoxContainer.new()
			vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vv.add_theme_constant_override("separation", 6)
			split.add_child(vv)

			_vocal_lane = VocalPitchLaneWidget.new()
			_vocal_lane.compact_mode = true
			_vocal_lane.allow_octave_equiv = true
			_vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vv.add_child(_vocal_lane)
			_vocal_lane.custom_minimum_size = Vector2(0, 114)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vv.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)

		var side := VBoxContainer.new()
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_theme_constant_override("separation", 8)
		split.add_child(side)
		_stage_side_cols.append({"ctrl": side, "wide_w": 210.0})

		var hit_b := Button.new()
		hit_b.text = "TAP GROOVE (SPACE)"
		hit_b.custom_minimum_size = Vector2(0, 52)
		UITheme.style_button(hit_b, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
		hit_b.pressed.connect(func(): _trigger_player_groove_hit("D"))
		side.add_child(hit_b)

		_update_responsive_layout()
		_sync_stage_to_current_bar()
		return

	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			_piano = PianoWidget.new()
			_piano.set_range(48, 72) # Full 2-octave C3 -> C5 for Bass + Right-Hand Pop Chords!
			_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_piano.custom_minimum_size = Vector2(0, 174)
			_piano.color_keys = staff_colors
			_piano.show_labels = guided_cues
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(_m: int): _trigger_player_groove_hit("C"))
			hb.add_child(_piano)

			var pv := VBoxContainer.new()
			pv.add_theme_constant_override("separation", 8)
			hb.add_child(pv)
			_stage_side_cols.append({"ctrl": pv, "wide_w": 295.0})

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			pv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 122)

			var pbtn_row := BoxContainer.new()
			pbtn_row.vertical = false
			pbtn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pbtn_row.add_theme_constant_override("separation", 8)
			pv.add_child(pbtn_row)
			_strum_rows.append(pbtn_row)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "LH Bass + Chord"
			_strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_down_btn.custom_minimum_size = Vector2(0, 44)
			UITheme.style_button(_strum_down_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("B"))
			pbtn_row.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "RH Comp Hit"
			_strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_up_btn.custom_minimum_size = Vector2(0, 44)
			UITheme.style_button(_strum_up_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 13)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("C"))
			pbtn_row.add_child(_strum_up_btn)

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 14)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			_guitar = GuitarFretboardWidget.new()
			_guitar.mode = "diagram_view"
			_guitar.show_string_names = guided_cues
			_guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(_guitar)
			_guitar.custom_minimum_size = Vector2(0, 196)
			_stage_side_cols.append({"ctrl": _guitar, "wide_w": 280.0})

			var gv := VBoxContainer.new()
			gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gv.add_theme_constant_override("separation", 8)
			hb.add_child(gv)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			gv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 112)

			var brow := BoxContainer.new()
			brow.vertical = false
			brow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			brow.add_theme_constant_override("separation", 10)
			gv.add_child(brow)
			_strum_rows.append(brow)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "↓ DOWN STRUM (Space)"
			_strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_down_btn.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(_strum_down_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("D"))
			brow.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "↑ UP STRUM (Up Arrow)"
			_strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_up_btn.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(_strum_up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("U"))
			brow.add_child(_strum_up_btn)

		MusicTheory.INSTRUMENT_UKULELE:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 14)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			_ukulele = UkuleleFretboardWidget.new()
			_ukulele.mode = "diagram_view"
			_ukulele.show_string_names = guided_cues
			_ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(_ukulele)
			_ukulele.custom_minimum_size = Vector2(0, 196)
			_stage_side_cols.append({"ctrl": _ukulele, "wide_w": 260.0})

			var uv := VBoxContainer.new()
			uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			uv.add_theme_constant_override("separation", 8)
			hb.add_child(uv)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			uv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 112)

			var brow := BoxContainer.new()
			brow.vertical = false
			brow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			brow.add_theme_constant_override("separation", 10)
			uv.add_child(brow)
			_strum_rows.append(brow)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "↓ DOWN STRUM (Space)"
			_strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_down_btn.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(_strum_down_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("D"))
			brow.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "↑ UP STRUM (Up Arrow)"
			_strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_up_btn.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(_strum_up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("U"))
			brow.add_child(_strum_up_btn)

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			# Variable string instruments: Staff notation + THIN 44px pitch bar + fingerboard!
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 8)
			hb.add_child(lv)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			lv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 134)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)

			_bowed = BowedStringWidget.new()
			_bowed.set_instrument(inst_id)
			_bowed.show_finger_tapes = guided_cues
			_bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bowed.note_tapped.connect(func(_m: int): _trigger_player_groove_hit("D"))
			hb.add_child(_bowed)
			_bowed.custom_minimum_size = Vector2(0, 200)
			_stage_side_cols.append({"ctrl": _bowed, "wide_w": 240.0})

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			# Set-pitch wind instruments: Fingering diagram + normal Staff notation (NO pitch bar!)
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			_wind = WindFingeringWidget.new()
			_wind.set_instrument(inst_id)
			_wind.show_fingering = guided_cues
			_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_wind.note_played.connect(func(_m: int): _trigger_player_groove_hit("D"))
			hb.add_child(_wind)
			_wind.custom_minimum_size = Vector2(0, 152)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			hb.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 140)
			_stage_side_cols.append({"ctrl": _staff, "wide_w": 300.0})

		MusicTheory.INSTRUMENT_TRUMPET:
			# Set-pitch brass instrument: 3-valve diagram + normal Staff notation (NO pitch bar!)
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_splits.append(hb)

			_trumpet = TrumpetValveWidget.new()
			_trumpet.mode = "diagram"
			_trumpet.show_guide = guided_cues
			_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_trumpet.note_blown.connect(func(_m: int, _v: Array): _trigger_player_groove_hit("D"))
			hb.add_child(_trumpet)
			_trumpet.custom_minimum_size = Vector2(0, 156)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = staff_colors
			hb.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 140)
			_stage_side_cols.append({"ctrl": _staff, "wide_w": 300.0})

		MusicTheory.INSTRUMENT_VOICE:
			# Singing ONLY: Live rising/falling vocal pitch lane + thin precision meter (NO staff!)
			_vocal_lane = VocalPitchLaneWidget.new()
			_vocal_lane.compact_mode = true
			_vocal_lane.allow_octave_equiv = true
			_vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_vocal_lane)
			_vocal_lane.custom_minimum_size = Vector2(0, 120)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)

	_update_responsive_layout()
	_sync_stage_to_current_bar()


func _active_syncopated_midi(b: Dictionary, inst_id: String) -> int:
	var mel_events: Array = b.get("melody_events", [])
	var slot_beat: float = float(maxi(0, _slot_idx)) * 0.5
	var shift: int = -12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0
	if not mel_events.is_empty():
		var best_midi: int = -1
		for raw_ev in mel_events:
			var ev: Dictionary = raw_ev
			if bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0:
				continue
			var eb: float = float(ev.get("beat", 0.0))
			if best_midi < 0:
				best_midi = int(ev["midi"]) + shift
			if eb <= slot_beat + 0.05:
				best_midi = int(ev["midi"]) + shift
		if best_midi >= 0:
			return best_midi
	var mel: Array = b.get("melody", [])
	var beat_in_bar: int = clampi(int(maxf(0.0, float(_slot_idx)) / 2.0), 0, maxi(0, mel.size() - 1))
	return (int(mel[beat_in_bar]) + shift) if not mel.is_empty() else (60 + shift)


func _sync_stage_to_current_bar() -> void:
	if _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var inst_id: String = AppState.get_active_instrument()
	var guided_cues: bool = (_cue_stage == AppState.CUE_STAGE_GUIDED)
	var chord_sym: String = str(b["chord"])
	var base_chord: String = str(b["base_chord"])
	var cur_mel_midi: int = _active_syncopated_midi(b, inst_id)

	if _piano != null:
		if not guided_cues:
			_piano.set_guides([])
		else:
			var ch_midis: Array[int] = MusicTheory.chord_symbol_to_midis(chord_sym, 4)
			var bass_m: int = ch_midis[0] - 12
			var guides: Array[int] = [bass_m]
			for cm in ch_midis:
				guides.append(int(cm))
			_piano.set_guides(guides)

	if _guitar != null:
		# Show the easiest Capo shape if transposed!
		var cap: Dictionary = MusicTheory.capo_suggestion(_transpose_semis, MusicTheory.INSTRUMENT_GUITAR)
		var shape_sym: String = MusicTheory.transpose_chord_symbol(base_chord, int(cap["shape_offset"]))
		if not MusicTheory.GUITAR_CHORDS.has(shape_sym):
			shape_sym = base_chord
		if MusicTheory.GUITAR_CHORDS.has(shape_sym):
			_guitar.load_chord_diagram(shape_sym, false)
			_guitar.chord_title = "%s (Shape: %s)" % [chord_sym, shape_sym] if shape_sym != chord_sym else "%s (%s)" % [MusicTheory.GUITAR_CHORDS[shape_sym]["name"], shape_sym]

	if _ukulele != null:
		var shape_u: String = base_chord if MusicTheory.UKULELE_CHORDS.has(base_chord) else "C"
		_ukulele.load_chord_diagram(shape_u, false)
		_ukulele.chord_title = "%s (Capo %d → %s)" % [chord_sym, _transpose_semis, shape_u] if _transpose_semis > 0 else "%s (%s)" % [MusicTheory.UKULELE_CHORDS[shape_u]["name"], shape_u]

	if _staff != null:
		var key_sig: String = str(b.get("transposed_key_signature", "C"))
		var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
		var use_flats: bool = (key_sig in ["F", "Bb", "Eb"]) or bool(ks_info.get("prefer_flats", false))
		var mel_events: Array = b.get("melody_events", [])
		var midis: Array[int] = []
		var durs: Array[float] = []
		var shift: int = -12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0
		var has_low_piano: bool = false
		var active_ev_idx: int = -1
		var slot_beat: float = float(maxi(0, _slot_idx)) * 0.5

		if not mel_events.is_empty():
			for i in range(mel_events.size()):
				var ev: Dictionary = mel_events[i]
				var is_rest: bool = bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0
				var ev_dur: float = float(ev.get("beats", ev.get("dur", 1.0)))
				if is_rest:
					midis.append(-1)
					durs.append(ev_dur)
				else:
					var mv: int = int(ev["midi"]) + shift
					if mv < 60:
						has_low_piano = true
					midis.append(mv)
					durs.append(ev_dur)
				if _is_playing and _slot_idx >= 0:
					var eb: float = float(ev.get("beat", 0.0))
					if slot_beat >= eb - 0.02 and slot_beat < eb + ev_dur - 0.02:
						active_ev_idx = i
		else:
			var mel: Array = b.get("melody", [])
			for m in mel:
				var mv2: int = int(m) + shift
				if mv2 < 60:
					has_low_piano = true
				midis.append(mv2)
				durs.append(1.0)

		var cl: String = "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if (inst_id == MusicTheory.INSTRUMENT_PIANO and has_low_piano) else "treble")
		_staff.color_notes = guided_cues and AppState.get_color_keys_enabled()
		_staff.show_phrase(midis, durs, cl, key_sig, "4/4", use_flats)
		if active_ev_idx >= 0:
			_staff.set_phrase_progress(active_ev_idx, active_ev_idx)

	if _bowed != null:
		_bowed.set_target_note(cur_mel_midi)
	if _wind != null:
		_wind.set_target_note(cur_mel_midi)
	if _trumpet != null:
		_trumpet.set_target_note(cur_mel_midi, true)

	if _meter != null:
		_meter.set_target_midi(cur_mel_midi, inst_id)
	if _vocal_lane != null:
		_vocal_lane.set_live_target(cur_mel_midi)


func _toggle_play() -> void:
	if _is_playing:
		stop_pop_jam()
	else:
		start_pop_jam()


func start_pop_jam() -> void:
	_result_card.visible = false
	_rebuild_chart()
	_is_playing = true
	_count_in_beats = 4.0
	_last_count_tick = 5
	_bar_idx = 0
	_slot_idx = -1
	_slot_accum = 0.0
	_hits = 0
	_total_slots_hit = 0
	_stage_widget.is_running = true
	_stage_widget.count_in_num = 4
	_play_btn.text = "■ STOP BAND"
	UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)

	var inst_id: String = AppState.get_active_instrument()
	if _hide_cues or inst_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]:
		MicPitchEngine.start_listening()


func stop_pop_jam() -> void:
	_is_playing = false
	if _stage_widget != null:
		_stage_widget.is_running = false
		_stage_widget.count_in_num = 0
		_stage_widget.active_slot_idx = -1
		_stage_widget.queue_redraw()
	if _play_btn != null:
		_play_btn.text = "▶ PLAY WITH BAND"
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_trigger_player_groove_hit("D")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_UP:
			_trigger_player_groove_hit("U")
			get_viewport().set_input_as_handled()


func _on_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not is_visible_in_tree():
		return
	var inst_id: String = AppState.get_active_instrument()
	var tim: String = str(MusicTheory.INSTRUMENTS[inst_id]["timbre"])
	AudioEngine.play_note(midi, 0.78, tim, clampf(velocity, 0.35, 1.0))
	if _piano != null:
		_piano.flash_note(midi)
	if _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	if _is_playing and _count_in_beats <= 0.0:
		_hits += 1
		b["hit"] = true
		_stage_widget.groove_hits = _hits
		_stage_widget.trigger_hit_flash()
		AppState.record_note_attempt(midi, true)


func _trigger_player_groove_hit(kind: String) -> void:
	if _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var chord_sym: String = str(b["chord"])
	var inst_id: String = AppState.get_active_instrument()
	var midis: Array[int] = MusicTheory.chord_symbol_to_midis(chord_sym, 4)

	if inst_id == MusicTheory.INSTRUMENT_GUITAR:
		var strum_dir: float = 0.022 if kind == "D" else 0.016
		var g_midis: Array[int] = midis.duplicate()
		if kind == "U":
			g_midis.reverse()
		AudioEngine.play_chord(g_midis, 0.85, "guitar", strum_dir)
		if _guitar != null:
			_guitar._strum_anim = 0.0
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
		var u_midis: Array[int] = midis.duplicate()
		if kind == "U":
			u_midis.reverse()
		AudioEngine.play_chord(u_midis, 0.75, "ukulele", 0.018)
		if _ukulele != null:
			_ukulele._strum_anim = 0.0
	elif inst_id == MusicTheory.INSTRUMENT_PIANO:
		if kind == "B":
			AudioEngine.play_note(midis[0] - 12, 0.9, "piano", 0.8)
		AudioEngine.play_chord(midis, 0.85, "piano", 0.015)

	if _is_playing and _count_in_beats <= 0.0:
		_hits += 1
		b["hit"] = true
		_stage_widget.groove_hits = _hits
		_stage_widget.trigger_hit_flash()


func _process(delta: float) -> void:
	if not _is_playing:
		return

	# 4-beat band count-in
	if _count_in_beats > 0.0:
		_count_in_beats -= delta * (_bpm / 60.0)
		var c_num: int = maxi(0, int(ceil(_count_in_beats)))
		if c_num != _last_count_tick and c_num > 0:
			_last_count_tick = c_num
			AudioEngine.play_drum("hihat", 0.75)
			AudioEngine.play_click(c_num == 4)
			_stage_widget.count_in_num = c_num
			_stage_widget.queue_redraw()
		if _count_in_beats <= 0.0:
			_stage_widget.count_in_num = 0
			_slot_accum = 99.0 # Fire Bar 0, Slot 0 immediately!
		return

	var eighth_sec: float = (60.0 / maxf(45.0, _bpm)) * 0.5
	_slot_accum += delta
	if _slot_accum < eighth_sec:
		return
	_slot_accum = 0.0

	_slot_idx += 1
	if _slot_idx >= 8:
		_slot_idx = 0
		_bar_idx += 1
		if _bar_idx >= _bars.size():
			if _section_mode != "all":
				# Loop the selected Verse or Chorus seamlessly!
				_bar_idx = 0
			else:
				_finish_pop_song()
				return

	_stage_widget.active_bar_idx = _bar_idx
	_stage_widget.active_slot_idx = _slot_idx
	_stage_widget.queue_redraw()
	_sync_stage_to_current_bar()

	if _band_on:
		_trigger_backing_band_slot(_bar_idx, _slot_idx, eighth_sec)


func _trigger_backing_band_slot(b_idx: int, slot: int, eighth_sec: float) -> void:
	var song: Dictionary = PopSongCatalog.get_song(_song_id)
	var groove_id: String = str(song["groove_id"])
	var b: Dictionary = _bars[b_idx]
	var chord_sym: String = str(b["chord"])
	var ch_midis: Array[int] = MusicTheory.chord_symbol_to_midis(chord_sym, 4)
	var bass_root: int = ch_midis[0] - 24 # Deep pop bass register (C2..B2)
	while bass_root < 36:
		bass_root += 12

	# Procedural Pop Drums (Kick / Snare / Hi-Hat)
	if groove_id == "ballad_pulse":
		if slot == 0 or slot == 4:
			AudioEngine.play_drum("kick", 0.75)
		if slot == 2 or slot == 6:
			AudioEngine.play_drum("snare", 0.55)
		if slot % 2 == 0:
			AudioEngine.play_drum("hihat", 0.45)
	elif groove_id == "island_strum":
		if slot == 0 or slot == 5:
			AudioEngine.play_drum("kick", 0.78)
		if slot == 2 or slot == 6:
			AudioEngine.play_drum("snare", 0.60)
		AudioEngine.play_drum("hihat", 0.50 if slot % 2 == 0 else 0.30)
	else:
		# Classic Pop 4-on-the-floor / Upbeat Bounce
		if slot == 0 or slot == 4 or (groove_id == "upbeat_bounce" and slot == 5):
			AudioEngine.play_drum("kick", 0.85)
		if slot == 2 or slot == 6:
			AudioEngine.play_drum("snare", 0.72)
		AudioEngine.play_drum("hihat", 0.55 if slot % 2 == 0 else 0.32)

	# Warm Pop Bassline on beat 1 & beat 3 (and 5th bounce on slot 6!)
	if slot == 0:
		AudioEngine.play_note(bass_root, eighth_sec * 3.8, "bass", 0.78)
	elif slot == 4:
		AudioEngine.play_note(bass_root, eighth_sec * 2.2, "bass", 0.65)
	elif slot == 6:
		AudioEngine.play_note(bass_root + 7, eighth_sec * 1.8, "bass", 0.55)

	# Soft syncopated melody guide note for Violin/Cello/Winds/Brass/Singing players
	var inst_id: String = AppState.get_active_instrument()
	if inst_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]:
		var mel_events: Array = b.get("melody_events", [])
		var slot_beat: float = float(slot) * 0.5
		if not mel_events.is_empty():
			for raw_ev in mel_events:
				var ev: Dictionary = raw_ev
				if bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0:
					continue
				if absf(float(ev.get("beat", -1.0)) - slot_beat) < 0.05:
					var m_val: int = int(ev["midi"]) - (12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0)
					var dur_slots: float = maxf(1.0, float(ev.get("beats", 1.0)) * 2.0)
					AudioEngine.play_note(m_val, eighth_sec * dur_slots * 0.9, "piano", 0.32)
					break
		elif slot % 2 == 0:
			var mel: Array = b["melody"]
			var m_idx: int = int(slot / 2)
			if m_idx < mel.size():
				var m_val2: int = int(mel[m_idx]) - (12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0)
				AudioEngine.play_note(m_val2, eighth_sec * 1.7, "piano", 0.32)


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree():
		return
	if not _is_playing and not MicPitchEngine.is_listening():
		return
	if _vocal_lane != null:
		_vocal_lane.feed_pitch(info, 0.05)
	if _meter != null:
		_meter.feed_pitch(info)
	if _bowed != null:
		_bowed.feed_live_pitch(info)
	if not _is_playing or _count_in_beats > 0.0:
		return
	if not bool(info.get("detected", false)) or _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var target: int = _active_syncopated_midi(b, AppState.get_active_instrument())
	if MusicTheory.pitch_matches_target(float(info.get("midi_float", -1.0)), target, 42.0, true):
		if not bool(b["hit"]):
			b["hit"] = true
			_hits += 1
			_stage_widget.groove_hits = _hits
			_stage_widget.trigger_hit_flash()
			AppState.record_note_attempt(target, true)


func _finish_pop_song() -> void:
	stop_pop_jam()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var bars_hit: int = 0
	for b in _bars:
		if bool(b.get("hit", false)):
			bars_hit += 1
	var acc: float = clampf(float(bars_hit) / maxf(1.0, float(_bars.size())), 0.5, 1.0)
	var outcome: Dictionary = AppState.record_session_complete(
		"pop_" + _song_id,
		false,
		acc,
		55,
		24,
		AppState.get_active_instrument()
	)

	for c in _result_inner.get_children():
		c.queue_free()

	var row := BoxContainer.new()
	row.vertical = (_effective_width() < 600.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_result_inner.add_child(row)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(68, 68)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.set_mood("excited")
	row.add_child(m)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)

	var stars: int = int(outcome.get("stars", 1))
	var sstr: String = ""
	for i in range(3):
		sstr += "★ " if i < stars else "☆ "
	var song: Dictionary = PopSongCatalog.get_song(_song_id)
	v.add_child(UITheme.make_heading("Pop Song Complete!  %s" % sstr.strip_edges(), 20, UITheme.GREEN_SHADOW))
	v.add_child(UITheme.make_label("%s (%d Groove Hits, %d/%d Bars)  |  +55 XP  |  +24 Gems" % [
		str(song["title"]), _hits, bars_hit, _bars.size()
	], 13, UITheme.TEXT_DARK))

	var again := Button.new()
	again.text = "PLAY AGAIN"
	again.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(again, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	again.pressed.connect(start_pop_jam)
	row.add_child(again)

	_result_card.visible = true
