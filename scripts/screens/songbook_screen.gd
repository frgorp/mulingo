class_name SongbookScreen
extends VBoxContainer

# Global Songbook — 18 Fun Playable Songs Across 4 Progressive Levels & 8+ World Cultures!
# Supports ALL 9 instruments, Wait-For-Me or Band Play-Along modes, Tempo Speed (65%/85%/100%),
# Sight-Reading (Hide Cues / Staff Only), and live backing drums & bass!
# Strictly enforces the 3-tier instrument notation policy (MusicTheory.get_notation_mode).

signal celebration_requested
signal choose_song_requested(current_song_id: String)
signal import_sheet_requested

var _level_filter: int = 0 # 0 = All, 1..4
var _region_filter: String = "all"
var _song_id: String = "mo_li_hua"
var _wait_mode: bool = true # true = Wait For Me (learn at your own pace!), false = Play Along with Band!
var _speed_mult: float = 1.0 # 0.65, 0.85, 1.0
var _band_on: bool = true
var _hide_cues: bool = false

var _events: Array[Dictionary] = []
var _active_idx: int = 0
var _is_playing: bool = false
var _current_beat: float = -4.0
var _last_tick: int = -99
var _hits: int = 0
var _combo: int = 0
var _mic_cooldown: float = 0.0

var _hdr_box: BoxContainer
var _hdr_actions: HFlowContainer
var _song_title_lbl: Label
var _song_meta_lbl: Label
var _choose_song_btn: Button
var _mode_btn: Button
var _speed_btn: Button
var _band_btn: Button
var _cue_btn: Button
var _play_btn: Button
var _play_lane: SongPlayAlongWidget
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
	_hide_cues = AppState.get_hide_visual_cues()
	_build_ui()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func refresh() -> void:
	var inst := AppState.get_active_instrument()
	if inst != _active_inst_built:
		_rebuild_instrument_stage()
		_reload_song_events()
	_update_choose_song_label()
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

	var stack_stage := (w < 720.0)
	if is_instance_valid(_stage_split):
		_stage_split.vertical = stack_stage
	if is_instance_valid(_stage_side):
		_stage_side.custom_minimum_size.x = 0.0 if stack_stage else 250.0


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

	# Row 1: Current Song Title + Choose Song Dialog + Import Sheet Photo + PLAY!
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
	_choose_song_btn.text = "Choose Song (18) ▾"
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
		if _play_lane != null:
			_play_lane.wait_mode = _wait_mode
			_play_lane.queue_redraw()
	)
	ctrl_row.add_child(_mode_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "Speed: 100%"
	_speed_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_speed_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	_speed_btn.pressed.connect(func():
		if _speed_mult > 0.9:
			_speed_mult = 0.65
			_speed_btn.text = "Speed: 65%"
		elif _speed_mult < 0.75:
			_speed_mult = 0.85
			_speed_btn.text = "Speed: 85%"
		else:
			_speed_mult = 1.0
			_speed_btn.text = "Speed: 100%"
	)
	ctrl_row.add_child(_speed_btn)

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
	_cue_btn.pressed.connect(func():
		_hide_cues = not _hide_cues
		_refresh_cue_btn()
		_rebuild_instrument_stage()
		_sync_active_note_guides()
	)
	ctrl_row.add_child(_cue_btn)
	_refresh_cue_btn()

	# Scrolling Note Lane / Vocal Pitch Bar
	_play_lane = SongPlayAlongWidget.new()
	_play_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stv.add_child(_play_lane)
	_play_lane.custom_minimum_size = Vector2(0, 152)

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


func _refresh_cue_btn() -> void:
	if _cue_btn == null:
		return
	if _hide_cues:
		_cue_btn.text = "Staff Only"
		UITheme.style_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13, 12)
	else:
		_cue_btn.text = "Hide Cues"
		UITheme.style_soft_button(_cue_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)


func _update_choose_song_label() -> void:
	if _choose_song_btn != null:
		_choose_song_btn.text = "Choose Song (%d) ▾" % SongbookCatalog.get_all_songs().size()
		_update_responsive_layout()


func _select_song(song_id: String) -> void:
	stop_song()
	_song_id = song_id
	_result_card.visible = false
	var song := SongbookCatalog.get_song(song_id)
	var rec_name := str(MusicTheory.INSTRUMENTS[str(song["recommended_inst"])]["name"])
	_song_title_lbl.text = "%s  —  %s (Lv %d)" % [str(song["title"]), str(song["culture"]), int(song["level"])]
	_song_meta_lbl.text = "%s  |  Great on %s (playable on all 9 instruments) — %s" % [str(song["scale_tag"]), rec_name, str(song["story"])]
	_reload_song_events()
	_update_choose_song_label()


func _reload_song_events() -> void:
	var inst := AppState.get_active_instrument()
	var song := SongbookCatalog.get_song(_song_id)
	_events = SongbookCatalog.build_playable_events(_song_id, inst)
	_active_idx = 0
	_hits = 0
	_combo = 0
	_play_lane.set_instrument(inst)
	_play_lane.events = _events
	_play_lane.active_idx = 0
	_play_lane.current_beat = 0.0
	_play_lane.beats_per_bar = int(song.get("beats_per_bar", 4))
	_play_lane.wait_mode = _wait_mode
	_play_lane.hide_cues = _hide_cues
	_play_lane.level_num = int(song["level"])
	_play_lane.culture_text = str(song["culture"]).split(" /")[0]
	_play_lane.hits = 0
	_play_lane.combo = 0
	var clef := _play_lane.get_active_clef()
	var lane_h := 176.0 if MusicTheory.get_notation_mode(inst) == MusicTheory.NOTATION_PITCH_BAR_ONLY else (190.0 if clef == "grand" else 166.0)
	_play_lane.custom_minimum_size = Vector2(0, lane_h)
	_play_lane.queue_redraw()
	_sync_active_note_guides()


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

	var inst_id := AppState.get_active_instrument()
	_active_inst_built = inst_id
	if _play_lane != null:
		_play_lane.set_instrument(inst_id)
		_play_lane.hide_cues = _hide_cues

	var nmode := MusicTheory.get_notation_mode(inst_id)

	# SIGHT-READING MODE: Hide on-screen keys/diagrams; keep scrolling sheet music above!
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
			_inst_stage.add_child(UITheme.make_label("Sight-Reading Mode: Read the black-ink sheet music above and play on your real instrument (Mic) or keyboard!", 14, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
		_sync_active_note_guides()
		return

	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			_piano = PianoWidget.new()
			_piano.set_range(48, 76) # Wide 2.3-octave C3 -> E5 for every Songbook tune!
			_piano.custom_minimum_size = Vector2(0, 168)
			_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_piano.color_keys = AppState.get_color_keys_enabled()
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(midi: int): _on_player_note_hit(midi))
			_inst_stage.add_child(_piano)

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)
			_stage_split = hb

			_guitar = GuitarFretboardWidget.new()
			_guitar.mode = "free_play"
			_guitar.set_fret_window(1, 5)
			_guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_guitar.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_player_note_hit(midi))
			hb.add_child(_guitar)
			_guitar.custom_minimum_size = Vector2(0, 195)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.alignment = BoxContainer.ALIGNMENT_CENTER
			rv.add_theme_constant_override("separation", 10)
			hb.add_child(rv)
			_stage_side = rv

			rv.add_child(UITheme.make_label("Read the scrolling notes above — pluck any fret or strum the chord!", 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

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
			_ukulele.set_fret_window(1, 5)
			_ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_ukulele.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_player_note_hit(midi))
			hb.add_child(_ukulele)
			_ukulele.custom_minimum_size = Vector2(0, 195)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.alignment = BoxContainer.ALIGNMENT_CENTER
			rv.add_theme_constant_override("separation", 10)
			hb.add_child(rv)
			_stage_side = rv

			rv.add_child(UITheme.make_label("Read the scrolling notes above — pluck any fret or strum the ukulele chord!", 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

			var strum_b := Button.new()
			strum_b.text = "STRUM CURRENT UKULELE CHORD"
			strum_b.custom_minimum_size = Vector2(0, 50)
			UITheme.style_button(strum_b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			strum_b.pressed.connect(_strum_current_chord)
			rv.add_child(strum_b)

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			# Variable string instruments: Scrolling sheet music above + THIN 44px pitch bar + fingerboard!
			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_stage.add_child(_meter)
			_meter.set_thin_mode(true)
			_meter.custom_minimum_size = Vector2(0, 44)

			_bowed = BowedStringWidget.new()
			_bowed.set_instrument(inst_id)
			_bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bowed.note_tapped.connect(func(midi: int): _on_player_note_hit(midi))
			_inst_stage.add_child(_bowed)
			_bowed.custom_minimum_size = Vector2(0, 172)

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			# Set-pitch wind instruments: Scrolling sheet music above + fingering diagram (NO pitch bar!)
			_wind = WindFingeringWidget.new()
			_wind.set_instrument(inst_id)
			_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_wind.note_played.connect(func(midi: int): _on_player_note_hit(midi))
			_inst_stage.add_child(_wind)
			_wind.custom_minimum_size = Vector2(0, 158)

		MusicTheory.INSTRUMENT_TRUMPET:
			# Set-pitch brass instrument: Scrolling sheet music above + 3-valve diagram (NO pitch bar!)
			_trumpet = TrumpetValveWidget.new()
			_trumpet.mode = "diagram"
			_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_trumpet.note_blown.connect(func(midi: int, _v: Array): _on_player_note_hit(midi))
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
				if not _events.is_empty():
					var cur_m := int(_events[clampi(_active_idx, 0, _events.size() - 1)]["midi"])
					AudioEngine.play_note(cur_m, 0.9, "voice", 0.9)
			)
			vrow.add_child(ref_btn)

			var tap_btn := Button.new()
			tap_btn.text = "Quiet Room: Advance Note"
			tap_btn.custom_minimum_size = Vector2(0, 44)
			UITheme.style_soft_button(tap_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13)
			tap_btn.pressed.connect(func():
				if not _events.is_empty():
					var cur_m := int(_events[clampi(_active_idx, 0, _events.size() - 1)]["midi"])
					AudioEngine.play_note(cur_m, 0.65, "voice", 0.85)
					_on_player_note_hit(cur_m)
			)
			vrow.add_child(tap_btn)

	_update_responsive_layout()
	_sync_active_note_guides()


func _sync_active_note_guides() -> void:
	if _events.is_empty():
		return
	var idx := clampi(_active_idx, 0, _events.size() - 1)
	var cur: Dictionary = _events[idx]
	var target_m: int = int(cur["midi"])
	var inst_id := AppState.get_active_instrument()

	if _piano != null:
		_piano.set_guides([target_m])
	if _guitar != null:
		_guitar.chord_title = "Next: %s (Chord: %s)" % [str(cur["label"]), str(cur["chord"])]
		_guitar.queue_redraw()
	if _ukulele != null:
		_ukulele.chord_title = "Next: %s (Chord: %s)" % [str(cur["label"]), str(cur["chord"])]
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
		var cl := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if (inst_id == MusicTheory.INSTRUMENT_PIANO and target_m < 60) else "treble")
		var next_slice: Array[int] = []
		for k in range(idx, mini(idx + 5, _events.size())):
			next_slice.append(int(_events[k]["midi"]))
		_staff.show_notes(next_slice, cl)


func _play_demo() -> void:
	stop_song()
	var song := SongbookCatalog.get_song(_song_id)
	var inst := AppState.get_active_instrument()
	var tim := str(MusicTheory.INSTRUMENTS[inst]["timbre"])
	var step_sec := (60.0 / maxf(50.0, float(song["bpm"]) * _speed_mult)) * 0.65
	var preview: Array[int] = []
	for i in range(mini(10, _events.size())):
		preview.append(int(_events[i]["midi"]))
	AudioEngine.play_melody(preview, step_sec, tim, step_sec * 0.9)


func _strum_current_chord() -> void:
	if _events.is_empty():
		return
	var idx := clampi(_active_idx, 0, _events.size() - 1)
	var ch := str(_events[idx]["chord"])
	var inst := AppState.get_active_instrument()
	if inst == MusicTheory.INSTRUMENT_UKULELE:
		AudioEngine.play_ukulele_chord(ch, 1.0)
	else:
		AudioEngine.play_guitar_chord(ch, 1.0)
	_on_player_note_hit(int(_events[idx]["midi"]))


func _toggle_play() -> void:
	if _is_playing:
		stop_song()
	else:
		start_song()


func start_song() -> void:
	_result_card.visible = false
	_reload_song_events()
	_is_playing = true
	_active_idx = 0
	_hits = 0
	_combo = 0
	_current_beat = 0.0 if _wait_mode else -4.0
	_last_tick = -99
	_play_lane.is_running = true
	_play_lane.current_beat = _current_beat
	_play_lane.count_in_num = 0 if _wait_mode else 4
	_play_btn.text = "■ STOP"
	UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	if _tone_pill != null:
		_tone_pill.reset()

	var inst_id := AppState.get_active_instrument()
	if _hide_cues or inst_id in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]:
		MicPitchEngine.start_listening()
	_sync_active_note_guides()


func stop_song() -> void:
	_is_playing = false
	if _play_lane != null:
		_play_lane.is_running = false
		_play_lane.count_in_num = 0
		_play_lane.queue_redraw()
	if _play_btn != null:
		_play_btn.text = "▶ PLAY SONG"
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	if _tone_pill != null:
		_tone_pill.reset()
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()


func _process(delta: float) -> void:
	if not _is_playing:
		return
	_mic_cooldown = maxf(0.0, _mic_cooldown - delta)
	if _wait_mode:
		return

	var song := SongbookCatalog.get_song(_song_id)
	var bpm: float = float(song["bpm"]) * _speed_mult
	var bpb: int = int(song.get("beats_per_bar", 4))
	_current_beat += delta * (bpm / 60.0)
	_play_lane.current_beat = _current_beat

	var tick := int(floor(_current_beat))
	if tick > _last_tick:
		_last_tick = tick
		if _current_beat < 0.0:
			AudioEngine.play_click(tick == -4)
			_play_lane.count_in_num = maxi(1, -tick)
		else:
			_play_lane.count_in_num = 0
			if _band_on:
				var beat_in_bar := posmod(tick, maxi(1, bpb))
				if beat_in_bar == 0:
					AudioEngine.play_drum("kick", 0.72)
					if _active_idx < _events.size():
						var ch_m := MusicTheory.chord_symbol_to_midis(str(_events[_active_idx]["chord"]), 3)
						if not ch_m.is_empty():
							AudioEngine.play_note(ch_m[0] - 12, 0.9, "bass", 0.65)
				elif beat_in_bar == 2 or (bpb == 3 and beat_in_bar == 1):
					AudioEngine.play_drum("snare", 0.50)
				else:
					AudioEngine.play_drum("hihat", 0.42)

	# Advance missed notes & soft melody guide
	var inst_id := AppState.get_active_instrument()
	var tim := str(MusicTheory.INSTRUMENTS[inst_id]["timbre"])
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var eb: float = float(ev["beat"])
		if not bool(ev["guide_played"]) and _current_beat >= eb:
			ev["guide_played"] = true
			if not bool(ev["hit"]):
				AudioEngine.play_note(int(ev["midi"]), 0.35, tim, 0.30)
		if not bool(ev["hit"]) and not bool(ev["missed"]) and _current_beat > eb + 0.65:
			ev["missed"] = true
			_combo = 0
			if i == _active_idx:
				_active_idx = mini(_events.size(), _active_idx + 1)
				_play_lane.active_idx = _active_idx
				_play_lane.combo = 0
				_sync_active_note_guides()

	if not _events.is_empty():
		var last_ev: Dictionary = _events[_events.size() - 1]
		if _current_beat >= float(last_ev["beat"]) + float(last_ev["dur"]) + 0.8:
			_finish_song()


func _on_player_note_hit(midi: int) -> void:
	if not _is_playing or _events.is_empty() or _active_idx >= _events.size():
		return

	var target_ev: Dictionary = _events[_active_idx]
	var target_m: int = int(target_ev["midi"])
	var ok := (midi == target_m) or (posmod(midi, 12) == posmod(target_m, 12))
	if not ok:
		_combo = 0
		_play_lane.combo = 0
		return

	target_ev["hit"] = true
	_hits += 1
	_combo += 1
	# Gentle backing chord pulse on Wait Mode hits so it feels musical and fun!
	if _wait_mode and _band_on:
		var ch_m := MusicTheory.chord_symbol_to_midis(str(target_ev["chord"]), 3)
		AudioEngine.play_chord(ch_m, 0.55, "piano", 0.015)

	_active_idx += 1
	_play_lane.active_idx = _active_idx
	_play_lane.hits = _hits
	_play_lane.combo = _combo
	_play_lane.trigger_hit()

	if _active_idx >= _events.size():
		_finish_song()
	else:
		_sync_active_note_guides()


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree() or not _is_playing or _active_idx >= _events.size():
		return
	if _play_lane != null:
		_play_lane.feed_live_pitch(info)
	if _meter != null:
		_meter.feed_pitch(info)
	if _bowed != null:
		_bowed.feed_live_pitch(info)
	var target_m: int = int(_events[_active_idx]["midi"])
	if _tone_pill != null:
		_tone_pill.feed_pitch(AppState.get_active_instrument(), target_m, info)
	if not bool(info.get("detected", false)) or _mic_cooldown > 0.0:
		return
	if MusicTheory.pitch_matches_target(float(info.get("midi_float", -1.0)), target_m, 38.0, true):
		_mic_cooldown = 0.24
		_on_player_note_hit(target_m)


func _finish_song() -> void:
	stop_song()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var acc := float(_hits) / maxf(1.0, float(_events.size()))
	var outcome := AppState.record_session_complete(
		"songbook_" + _song_id,
		false,
		acc,
		50,
		20,
		AppState.get_active_instrument()
	)
	_update_choose_song_label()

	for c in _result_inner.get_children():
		c.queue_free()

	var row := BoxContainer.new()
	row.vertical = (_effective_width() < 600.0)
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
	var star_str := ""
	for i in range(3):
		star_str += "★ " if i < stars else "☆ "
	var song := SongbookCatalog.get_song(_song_id)
	v.add_child(UITheme.make_heading("Song Complete!  %s" % star_str.strip_edges(), 19, UITheme.GREEN_SHADOW))
	v.add_child(UITheme.make_label("%s (%s)  |  %d/%d notes (%d%%)  |  +50 XP" % [
		str(song["title"]), str(song["culture"]), _hits, _events.size(), int(round(acc * 100.0))
	], 13, UITheme.TEXT_DARK))

	var next_btn := Button.new()
	next_btn.text = "NEXT SONG ▶"
	next_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(next_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	next_btn.pressed.connect(_pick_next_song)
	row.add_child(next_btn)

	_result_card.visible = true


func _pick_next_song() -> void:
	var list := SongbookCatalog.filter_songs(_level_filter, _region_filter)
	if list.is_empty():
		list = SongbookCatalog.SONGS
	var idx := 0
	for i in range(list.size()):
		if str(list[i]["id"]) == _song_id:
			idx = (i + 1) % list.size()
			break
	_select_song(str(list[idx]["id"]))
