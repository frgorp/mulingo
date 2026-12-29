class_name PopStageScreen
extends VBoxContainer

# Interactive Pop Song Workshop & Backing Band Screen ("Pop Songs" tab)!
# Bridges beginners from isolated drills -> playing full multi-section pop songs:
#  - Verse / Pre-Chorus / Chorus chord charts + Nashville Roman Numerals (I, V, vi, IV)
#  - Live procedural Pop Backing Band (Kick, Snare, Hi-Hat + Electric/Synth Bassline!)
#  - Key & Capo Transposer (play any pop key using easy C or G shapes + Capo fret helper!)
#  - Section Looper (Full Song / Loop Verse / Loop Chorus) + Tempo Trainer (56-136 BPM)
#  - Animated Strumming (↓/↑ Island Strum) & Piano Comping (BASS/CHORD) groove coach
#  - Sight-Reading "Hide Cues (Read Staff)" mode & 3-tier instrument notation policy!

signal celebration_requested
signal choose_song_requested(current_song_id: String)

var _song_id: String = "starlight_anthem"
var _transpose_semis: int = 0
var _section_mode: String = "all" # "all", "verse", "chorus"
var _bpm: float = 106.0
var _band_on: bool = true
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
var _strum_down_btn: Button
var _strum_up_btn: Button
var _active_inst_built: String = ""


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_hide_cues = AppState.get_hide_visual_cues()
	_build_ui()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func refresh() -> void:
	var active_inst := AppState.get_active_instrument()
	if active_inst != _active_inst_built:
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
	var h_sep := flow.get_theme_constant("h_separation")
	var total_w := 0.0
	var count := 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _update_responsive_layout() -> void:
	var w := _effective_width()
	var compact_hdr := (w < 680.0)
	if _hdr_box != null:
		_hdr_box.vertical = compact_hdr
	_sync_flow_min_width(_hdr_actions, not compact_hdr)

	if _capo_pill != null and _capo_lbl != null:
		var narrow_capo := (w < 540.0)
		_capo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if narrow_capo else TextServer.AUTOWRAP_OFF
		_capo_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_capo else Control.SIZE_SHRINK_BEGIN
		_capo_pill.custom_minimum_size.x = maxf(220.0, w - 32.0) if narrow_capo else 0.0

	var stack_stage := (w < 720.0)
	for sp in _stage_splits:
		if is_instance_valid(sp):
			sp.vertical = stack_stage
	for entry in _stage_side_cols:
		var ctrl: Control = entry["ctrl"]
		if is_instance_valid(ctrl):
			ctrl.custom_minimum_size.x = 0.0 if stack_stage else float(entry["wide_w"])

	var stack_strum := (w < 500.0)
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

	# Row 2: Calm Secondary Controls (Section, Key, Capo pill, -8/BPM/+8, Band, Hide Cues)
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
	_cue_btn.pressed.connect(func():
		_hide_cues = not _hide_cues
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
	if _hide_cues:
		_cue_btn.text = "Staff Only"
		UITheme.style_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13, 12)
	else:
		_cue_btn.text = "Hide Cues"
		UITheme.style_soft_button(_cue_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)


func _select_song(song_id: String) -> void:
	stop_pop_jam()
	_song_id = song_id
	var song := PopSongCatalog.get_song(song_id)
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
		var idx := 0 if sec_mode == "all" else (1 if sec_mode == "verse" else 2)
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
	var inst := AppState.get_active_instrument()
	if inst == MusicTheory.INSTRUMENT_GUITAR or inst == MusicTheory.INSTRUMENT_UKULELE:
		var cap := MusicTheory.capo_suggestion(_transpose_semis, inst)
		_capo_lbl.text = str(cap["text"]).replace("->", "→")
	else:
		var kname := MusicTheory.transpose_chord_symbol("C", _transpose_semis)
		_capo_lbl.text = "Key of %s (%+d semitones) — practice any pop key!" % [kname, _transpose_semis]


func _rebuild_chart() -> void:
	_bars = PopSongCatalog.build_chart(_song_id, _transpose_semis, _section_mode)
	_bar_idx = 0
	_slot_idx = -1
	_hits = 0
	var song := PopSongCatalog.get_song(_song_id)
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
	_strum_down_btn = null
	_strum_up_btn = null

	var inst_id := AppState.get_active_instrument()
	_active_inst_built = inst_id
	_stage_widget.instrument_id = inst_id
	_stage_widget.hide_cues = _hide_cues

	# SIGHT-READING MODE: Follows 3-tier notation policy (Staff only / Staff + thin pitch / Pitch bar only for Singing)
	if _hide_cues:
		var nmode := MusicTheory.get_notation_mode(inst_id)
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
			var cl := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if inst_id == MusicTheory.INSTRUMENT_PIANO else "treble")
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
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			split.add_child(_meter)
			_meter.custom_minimum_size = Vector2(0, 126)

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
			_piano.color_keys = AppState.get_color_keys_enabled()
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(_m: int): _trigger_player_groove_hit("C"))
			hb.add_child(_piano)

			var pv := VBoxContainer.new()
			pv.add_theme_constant_override("separation", 8)
			hb.add_child(pv)
			_stage_side_cols.append({"ctrl": pv, "wide_w": 275.0})

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = AppState.get_color_keys_enabled()
			pv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 118)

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
			_staff.color_notes = AppState.get_color_keys_enabled()
			gv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 108)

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
			_staff.color_notes = AppState.get_color_keys_enabled()
			uv.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 108)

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
			_staff.color_notes = AppState.get_color_keys_enabled()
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
			_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_wind.note_played.connect(func(_m: int): _trigger_player_groove_hit("D"))
			hb.add_child(_wind)
			_wind.custom_minimum_size = Vector2(0, 152)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = AppState.get_color_keys_enabled()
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
			_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_trumpet.note_blown.connect(func(_m: int, _v: Array): _trigger_player_groove_hit("D"))
			hb.add_child(_trumpet)
			_trumpet.custom_minimum_size = Vector2(0, 156)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.color_notes = AppState.get_color_keys_enabled()
			hb.add_child(_staff)
			_staff.custom_minimum_size = Vector2(0, 140)
			_stage_side_cols.append({"ctrl": _staff, "wide_w": 300.0})

		MusicTheory.INSTRUMENT_VOICE:
			# Singing ONLY: Pitch bar with prominent target note & solfege (NO staff!)
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.custom_minimum_size = Vector2(0, 132)

	_update_responsive_layout()
	_sync_stage_to_current_bar()


func _sync_stage_to_current_bar() -> void:
	if _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var inst_id := AppState.get_active_instrument()
	var chord_sym: String = str(b["chord"])
	var base_chord: String = str(b["base_chord"])
	var mel: Array = b["melody"]
	var beat_in_bar := clampi(int(maxf(0.0, float(_slot_idx)) / 2.0), 0, maxi(0, mel.size() - 1))
	var cur_mel_midi := int(mel[beat_in_bar]) if not mel.is_empty() else 60
	if inst_id == MusicTheory.INSTRUMENT_CELLO:
		cur_mel_midi -= 12

	if _piano != null:
		var ch_midis := MusicTheory.chord_symbol_to_midis(chord_sym, 4)
		var bass_m := ch_midis[0] - 12
		var guides: Array[int] = [bass_m]
		for cm in ch_midis:
			guides.append(int(cm))
		_piano.set_guides(guides)

	if _guitar != null:
		# Show the easiest Capo shape if transposed!
		var cap := MusicTheory.capo_suggestion(_transpose_semis, MusicTheory.INSTRUMENT_GUITAR)
		var shape_sym := MusicTheory.transpose_chord_symbol(base_chord, int(cap["shape_offset"]))
		if not MusicTheory.GUITAR_CHORDS.has(shape_sym):
			shape_sym = base_chord
		if MusicTheory.GUITAR_CHORDS.has(shape_sym):
			_guitar.load_chord_diagram(shape_sym, false)
			_guitar.chord_title = "%s (Shape: %s)" % [chord_sym, shape_sym] if shape_sym != chord_sym else "%s (%s)" % [MusicTheory.GUITAR_CHORDS[shape_sym]["name"], shape_sym]

	if _ukulele != null:
		var shape_u := base_chord if MusicTheory.UKULELE_CHORDS.has(base_chord) else "C"
		_ukulele.load_chord_diagram(shape_u, false)
		_ukulele.chord_title = "%s (Capo %d → %s)" % [chord_sym, _transpose_semis, shape_u] if _transpose_semis > 0 else "%s (%s)" % [MusicTheory.UKULELE_CHORDS[shape_u]["name"], shape_u]

	if _staff != null:
		var cl := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if inst_id == MusicTheory.INSTRUMENT_PIANO else "treble")
		if inst_id == MusicTheory.INSTRUMENT_PIANO:
			var ch_m := MusicTheory.chord_symbol_to_midis(chord_sym, 4)
			var disp: Array[int] = [ch_m[0] - 12]
			for cm in ch_m:
				disp.append(int(cm))
			_staff.show_notes(disp, cl)
		else:
			var mel_arr: Array[int] = []
			for m in mel:
				mel_arr.append(int(m) - (12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0))
			_staff.show_notes(mel_arr, cl)

	if _bowed != null:
		_bowed.set_target_note(cur_mel_midi)
	if _wind != null:
		_wind.set_target_note(cur_mel_midi)
	if _trumpet != null:
		_trumpet.set_target_note(cur_mel_midi, true)

	if _meter != null:
		_meter.set_target_midi(cur_mel_midi, inst_id)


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

	var inst_id := AppState.get_active_instrument()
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


func _trigger_player_groove_hit(kind: String) -> void:
	if _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var chord_sym := str(b["chord"])
	var inst_id := AppState.get_active_instrument()
	var midis := MusicTheory.chord_symbol_to_midis(chord_sym, 4)

	if inst_id == MusicTheory.INSTRUMENT_GUITAR:
		var strum_dir := 0.022 if kind == "D" else 0.016
		var g_midis := midis.duplicate()
		if kind == "U":
			g_midis.reverse()
		AudioEngine.play_chord(g_midis, 0.85, "guitar", strum_dir)
		if _guitar != null:
			_guitar._strum_anim = 0.0
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
		var u_midis := midis.duplicate()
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
		var c_num := maxi(0, int(ceil(_count_in_beats)))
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

	var eighth_sec := (60.0 / maxf(45.0, _bpm)) * 0.5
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
	var song := PopSongCatalog.get_song(_song_id)
	var groove_id := str(song["groove_id"])
	var b: Dictionary = _bars[b_idx]
	var chord_sym := str(b["chord"])
	var ch_midis := MusicTheory.chord_symbol_to_midis(chord_sym, 4)
	var bass_root := ch_midis[0] - 24 # Deep pop bass register (C2..B2)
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

	# Soft melody guide note for Violin/Cello/Singing players
	var inst_id := AppState.get_active_instrument()
	if slot % 2 == 0 and inst_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]:
		var mel: Array = b["melody"]
		var m_idx := int(slot / 2)
		if m_idx < mel.size():
			var m_val := int(mel[m_idx]) - (12 if inst_id == MusicTheory.INSTRUMENT_CELLO else 0)
			AudioEngine.play_note(m_val, eighth_sec * 1.7, "piano", 0.32)


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree() or not _is_playing or _count_in_beats > 0.0:
		return
	if _meter != null:
		_meter.feed_pitch(info)
	if _bowed != null:
		_bowed.feed_live_pitch(info)
	if not bool(info.get("detected", false)) or _bars.is_empty():
		return
	var b: Dictionary = _bars[clampi(_bar_idx, 0, _bars.size() - 1)]
	var mel: Array = b["melody"]
	var m_idx := clampi(int(maxf(0.0, float(_slot_idx)) / 2.0), 0, maxi(0, mel.size() - 1))
	if m_idx < mel.size():
		var target := int(mel[m_idx])
		if MusicTheory.pitch_matches_target(float(info.get("midi_float", -1.0)), target, 42.0, true):
			if not bool(b["hit"]):
				b["hit"] = true
				_hits += 1
				_stage_widget.groove_hits = _hits
				_stage_widget.trigger_hit_flash()


func _finish_pop_song() -> void:
	stop_pop_jam()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var bars_hit := 0
	for b in _bars:
		if bool(b.get("hit", false)):
			bars_hit += 1
	var acc := clampf(float(bars_hit) / maxf(1.0, float(_bars.size())), 0.5, 1.0)
	var outcome := AppState.record_session_complete(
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
	var sstr := ""
	for i in range(3):
		sstr += "★ " if i < stars else "☆ "
	var song := PopSongCatalog.get_song(_song_id)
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
