class_name PopStageScreen
extends VBoxContainer

# Interactive Pop Song Workshop & Backing Band Screen ("Pop Songs" tab)!
# Bridges beginners from isolated drills -> playing full multi-section pop songs:
#  - Verse / Pre-Chorus / Chorus chord charts + Nashville Roman Numerals (I, V, vi, IV)
#  - Live procedural Pop Backing Band (Kick, Snare, Hi-Hat + Electric/Synth Bassline!)
#  - Key & Capo Transposer (play any pop key using easy C or G shapes + Capo fret helper!)
#  - Section Looper (Full Song / Loop Verse / Loop Chorus) + Tempo Trainer (60-130 BPM)
#  - Animated Strumming (↓/↑ Island Strum) & Piano Comping (BASS/CHORD) groove coach
#  - Sight-Reading "Hide Cues (Read Staff)" mode & instrument-tailored interactive stage!

signal celebration_requested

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

var _song_btns: Dictionary = {}
var _key_btns: Dictionary = {}
var _sec_btns: Dictionary = {}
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


func refresh() -> void:
	var active_inst := AppState.get_active_instrument()
	if active_inst != _active_inst_built:
		_rebuild_instrument_stage()
	_refresh_capo_banner()
	_sync_stage_to_current_bar()


func _build_ui() -> void:
	# --- COMPACT TOP CONTROL DECK ---
	var top_card := PanelContainer.new()
	var top_sb := UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 16, 2, 3)
	top_sb.content_margin_top = 8
	top_sb.content_margin_bottom = 8
	top_card.add_theme_stylebox_override("panel", top_sb)
	add_child(top_card)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top_card.add_child(tv)

	# Row 1: Title + Tempo + Band Toggle + Hide Cues + Play with Band
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	tv.add_child(r1)

	var title := UITheme.make_label("Pop Song Workshop & Backing Band", 19, UITheme.TEXT_DARK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r1.add_child(title)

	var slower := Button.new()
	slower.text = "-8"
	slower.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(slower, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	slower.pressed.connect(func(): _adjust_bpm(-8.0))
	r1.add_child(slower)

	var bpm_p := UITheme.make_pill("106 BPM", Color("#EDE4D2"), UITheme.TEXT_DARK, 12)
	bpm_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bpm_lbl = bpm_p.get_child(0) as Label
	r1.add_child(bpm_p)

	var faster := Button.new()
	faster.text = "+8"
	faster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(faster, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	faster.pressed.connect(func(): _adjust_bpm(8.0))
	r1.add_child(faster)

	_band_btn = Button.new()
	_band_btn.text = "Band: ON"
	_band_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(_band_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, 12)
	_band_btn.pressed.connect(func():
		_band_on = not _band_on
		_band_btn.text = "Band: ON" if _band_on else "Band: OFF"
	)
	r1.add_child(_band_btn)

	_cue_btn = Button.new()
	_cue_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cue_btn.pressed.connect(func():
		_hide_cues = not _hide_cues
		_refresh_cue_btn()
		_rebuild_instrument_stage()
		_sync_stage_to_current_bar()
	)
	r1.add_child(_cue_btn)
	_refresh_cue_btn()

	_play_btn = Button.new()
	_play_btn.text = "▶ PLAY WITH BAND"
	_play_btn.custom_minimum_size = Vector2(168, 38)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	r1.add_child(_play_btn)

	# Row 2: Song Picker Pills + Section Looper
	var r2 := HFlowContainer.new()
	r2.add_theme_constant_override("h_separation", 6)
	r2.add_theme_constant_override("v_separation", 6)
	tv.add_child(r2)

	for s in PopSongCatalog.SONGS:
		var sid: String = str(s["id"])
		var b := Button.new()
		b.text = str(s["title"])
		b.pressed.connect(func(): _select_song(sid))
		_song_btns[sid] = b
		r2.add_child(b)

	var div_lbl := UITheme.make_label("|", 14, UITheme.BORDER_SOFT)
	div_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	r2.add_child(div_lbl)

	for sec_item in [["all", "Full Song"], ["verse", "Loop Verse"], ["chorus", "Loop Chorus"]]:
		var sc_id: String = str(sec_item[0])
		var sb := Button.new()
		sb.text = str(sec_item[1])
		sb.pressed.connect(func(): _select_section_mode(sc_id))
		_sec_btns[sc_id] = sb
		r2.add_child(sb)

	# Row 3: Key & Capo Transposer + Live Capo Suggestion Pill!
	var r3 := HFlowContainer.new()
	r3.add_theme_constant_override("h_separation", 6)
	r3.add_theme_constant_override("v_separation", 6)
	tv.add_child(r3)

	var klbl := UITheme.make_label("Transpose Key:", 13, UITheme.TEXT_MUTED)
	klbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	r3.add_child(klbl)

	for k in MusicTheory.POP_KEYS:
		var kname: String = str(k["name"])
		var semis: int = int(k["semis"])
		var kb := Button.new()
		kb.text = kname
		kb.custom_minimum_size = Vector2(44, 30)
		kb.pressed.connect(func(): _select_key(semis))
		_key_btns[semis] = kb
		r3.add_child(kb)

	var capo_pill := UITheme.make_pill("No Capo needed — easy Key of C shapes!", Color("#EEF4F6"), UITheme.BLUE_SHADOW, 12)
	_capo_lbl = capo_pill.get_child(0) as Label
	r3.add_child(capo_pill)

	# --- LIVE CHORD CHART & GROOVE STRIP ---
	_stage_widget = PopBandStageWidget.new()
	add_child(_stage_widget)

	_groove_tip_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_groove_tip_lbl)

	# --- END-OF-SONG CELEBRATION CARD ---
	_result_card = PanelContainer.new()
	_result_card.visible = false
	_result_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF9EA"), UITheme.YELLOW, 18, 3, 4))
	add_child(_result_card)
	_result_inner = VBoxContainer.new()
	_result_inner.add_theme_constant_override("separation", 8)
	_result_card.add_child(_result_inner)

	# --- INSTRUMENT-TAILORED PLAY-ALONG CARD ---
	var inst_card := PanelContainer.new()
	var inst_sb := UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 16, 2, 3)
	inst_sb.content_margin_top = 8
	inst_sb.content_margin_bottom = 8
	inst_card.add_theme_stylebox_override("panel", inst_sb)
	add_child(inst_card)

	_inst_stage = VBoxContainer.new()
	_inst_stage.add_theme_constant_override("separation", 8)
	inst_card.add_child(_inst_stage)

	_rebuild_instrument_stage()


func _refresh_cue_btn() -> void:
	if _cue_btn == null:
		return
	if _hide_cues:
		_cue_btn.text = "Staff Only"
		UITheme.style_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 12, 10)
	else:
		_cue_btn.text = "Hide Cues"
		UITheme.style_outline_button(_cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 12)


func _select_song(song_id: String) -> void:
	stop_pop_jam()
	_song_id = song_id
	var song := PopSongCatalog.get_song(song_id)
	_bpm = float(song.get("bpm", 104))
	_bpm_lbl.text = "%d BPM" % int(_bpm)
	_result_card.visible = false

	for sid in _song_btns.keys():
		var b: Button = _song_btns[sid]
		if sid == song_id:
			UITheme.style_button(b, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)

	var groove: Dictionary = MusicTheory.POP_GROOVES.get(str(song["groove_id"]), MusicTheory.POP_GROOVES["island_strum"])
	_groove_tip_lbl.text = "%s — %s  |  %s" % [str(song["vibe"]), str(groove["name"]), str(song["tip"])]

	_select_section_mode(_section_mode)
	_select_key(_transpose_semis)


func _select_section_mode(sec_mode: String) -> void:
	stop_pop_jam()
	_section_mode = sec_mode
	for sid in _sec_btns.keys():
		var b: Button = _sec_btns[sid]
		if sid == sec_mode:
			UITheme.style_button(b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	_rebuild_chart()


func _select_key(semis: int) -> void:
	stop_pop_jam()
	_transpose_semis = semis
	for k in _key_btns.keys():
		var b: Button = _key_btns[k]
		if int(k) == semis:
			UITheme.style_button(b, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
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
		_capo_lbl.text = str(cap["text"])
	else:
		var kname := MusicTheory.transpose_chord_symbol("C", _transpose_semis)
		_capo_lbl.text = "Transposed to Key of %s (%+d semitones) — practice any pop key!" % [kname, _transpose_semis]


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

	# SIGHT-READING MODE: Pure black-ink Staff + Pitch Meter (on-screen keyboard/fretboard hidden!)
	if _hide_cues:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 12)
		_inst_stage.add_child(split)

		_staff = StaffWidget.new()
		_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cl := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if inst_id == MusicTheory.INSTRUMENT_PIANO else "treble")
		_staff.custom_minimum_size = Vector2(340, 165 if cl == "grand" else 145)
		_staff.color_notes = false
		split.add_child(_staff)

		var side := VBoxContainer.new()
		side.custom_minimum_size = Vector2(310, 0)
		side.add_theme_constant_override("separation", 8)
		split.add_child(side)

		_meter = PitchMeterWidget.new()
		_meter.instrument_id = inst_id
		_meter.custom_minimum_size = Vector2(300, 115)
		side.add_child(_meter)

		var hit_b := Button.new()
		hit_b.text = "TAP GROOVE (SPACE)"
		UITheme.style_button(hit_b, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
		hit_b.pressed.connect(func(): _trigger_player_groove_hit("D"))
		side.add_child(hit_b)
		_sync_stage_to_current_bar()
		return

	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_piano = PianoWidget.new()
			_piano.set_range(48, 72) # Full 2-octave C3 -> C5 for Bass + Right-Hand Pop Chords!
			_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_piano.custom_minimum_size = Vector2(460, 175)
			_piano.color_keys = AppState.get_color_keys_enabled()
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(_m: int): _trigger_player_groove_hit("C"))
			hb.add_child(_piano)

			var pv := VBoxContainer.new()
			pv.custom_minimum_size = Vector2(215, 0)
			pv.add_theme_constant_override("separation", 8)
			hb.add_child(pv)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "PLAY BASS + CHORD\n(Spacebar)"
			_strum_down_btn.custom_minimum_size = Vector2(0, 72)
			UITheme.style_button(_strum_down_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("B"))
			pv.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "CHORD COMP HIT"
			_strum_up_btn.custom_minimum_size = Vector2(0, 52)
			UITheme.style_button(_strum_up_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("C"))
			pv.add_child(_strum_up_btn)

			pv.add_child(UITheme.make_label("Tip: Follow the BASS / CHORD groove blocks above with the drums!", 12, UITheme.TEXT_MUTED))

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 14)
			_inst_stage.add_child(hb)

			_guitar = GuitarFretboardWidget.new()
			_guitar.mode = "diagram_view"
			_guitar.custom_minimum_size = Vector2(280, 200)
			hb.add_child(_guitar)

			var gv := VBoxContainer.new()
			gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gv.add_theme_constant_override("separation", 10)
			hb.add_child(gv)

			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 12)
			gv.add_child(brow)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "↓ DOWN STRUM\n(Spacebar)"
			_strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_down_btn.custom_minimum_size = Vector2(0, 74)
			UITheme.style_button(_strum_down_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("D"))
			brow.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "↑ UP STRUM\n(Up Arrow)"
			_strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_up_btn.custom_minimum_size = Vector2(0, 74)
			UITheme.style_button(_strum_up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("U"))
			brow.add_child(_strum_up_btn)

			gv.add_child(UITheme.make_label("Match the ↓ DOWN and ↑ UP arrows in the groove bar above! Use the Capo suggestion to play ANY pop key with easy open chords!", 13, UITheme.TEXT_MUTED))

		MusicTheory.INSTRUMENT_UKULELE:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 14)
			_inst_stage.add_child(hb)

			_ukulele = UkuleleFretboardWidget.new()
			_ukulele.mode = "diagram_view"
			_ukulele.custom_minimum_size = Vector2(260, 200)
			hb.add_child(_ukulele)

			var uv := VBoxContainer.new()
			uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			uv.add_theme_constant_override("separation", 10)
			hb.add_child(uv)

			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 12)
			uv.add_child(brow)

			_strum_down_btn = Button.new()
			_strum_down_btn.text = "↓ DOWN STRUM\n(Spacebar)"
			_strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_down_btn.custom_minimum_size = Vector2(0, 74)
			UITheme.style_button(_strum_down_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 16)
			_strum_down_btn.pressed.connect(func(): _trigger_player_groove_hit("D"))
			brow.add_child(_strum_down_btn)

			_strum_up_btn = Button.new()
			_strum_up_btn.text = "↑ UP STRUM\n(Up Arrow)"
			_strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_strum_up_btn.custom_minimum_size = Vector2(0, 74)
			UITheme.style_button(_strum_up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)
			_strum_up_btn.pressed.connect(func(): _trigger_player_groove_hit("U"))
			brow.add_child(_strum_up_btn)

			uv.add_child(UITheme.make_label("Island Strum tip: Keep your hand swinging gently down-up in steady eighth notes (D – D U – U D U)!", 13, UITheme.TEXT_MUTED))

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 8)
			hb.add_child(lv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(260, 108)
			_staff.color_notes = AppState.get_color_keys_enabled()
			lv.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.custom_minimum_size = Vector2(260, 106)
			lv.add_child(_meter)

			_bowed = BowedStringWidget.new()
			_bowed.set_instrument(inst_id)
			_bowed.custom_minimum_size = Vector2(240, 220)
			_bowed.note_tapped.connect(func(_m: int): _trigger_player_groove_hit("D"))
			hb.add_child(_bowed)

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 8)
			hb.add_child(lv)

			_wind = WindFingeringWidget.new()
			_wind.set_instrument(inst_id)
			_wind.custom_minimum_size = Vector2(360, 148)
			_wind.note_played.connect(func(_m: int): _trigger_player_groove_hit("D"))
			lv.add_child(_wind)

			var rv := VBoxContainer.new()
			rv.custom_minimum_size = Vector2(320, 0)
			rv.add_theme_constant_override("separation", 8)
			hb.add_child(rv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(300, 96)
			_staff.color_notes = AppState.get_color_keys_enabled()
			rv.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.custom_minimum_size = Vector2(300, 102)
			rv.add_child(_meter)

		MusicTheory.INSTRUMENT_TRUMPET:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 8)
			hb.add_child(lv)

			_trumpet = TrumpetValveWidget.new()
			_trumpet.mode = "diagram"
			_trumpet.custom_minimum_size = Vector2(360, 156)
			_trumpet.note_blown.connect(func(_m: int, _v: Array): _trigger_player_groove_hit("D"))
			lv.add_child(_trumpet)

			var rv := VBoxContainer.new()
			rv.custom_minimum_size = Vector2(320, 0)
			rv.add_theme_constant_override("separation", 8)
			hb.add_child(rv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(300, 96)
			_staff.color_notes = AppState.get_color_keys_enabled()
			rv.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_TRUMPET
			_meter.custom_minimum_size = Vector2(300, 102)
			rv.add_child(_meter)

		MusicTheory.INSTRUMENT_VOICE:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.custom_minimum_size = Vector2(280, 125)
			_staff.color_notes = AppState.get_color_keys_enabled()
			hb.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_meter.custom_minimum_size = Vector2(280, 125)
			hb.add_child(_meter)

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
		_ukulele.chord_title = "%s (Capo %d -> %s)" % [chord_sym, _transpose_semis, shape_u] if _transpose_semis > 0 else "%s (%s)" % [MusicTheory.UKULELE_CHORDS[shape_u]["name"], shape_u]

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

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_result_inner.add_child(row)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(72, 72)
	m.set_mood("excited")
	row.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)

	var stars: int = int(outcome.get("stars", 1))
	var sstr := ""
	for i in range(3):
		sstr += "★ " if i < stars else "☆ "
	var song := PopSongCatalog.get_song(_song_id)
	v.add_child(UITheme.make_label("Pop Song Complete!  %s" % sstr.strip_edges(), 21, UITheme.GREEN_SHADOW))
	v.add_child(UITheme.make_label("%s (%d Groove Hits, %d/%d Bars)  |  +55 XP  |  +24 Gems" % [
		str(song["title"]), _hits, bars_hit, _bars.size()
	], 14, UITheme.TEXT_DARK))

	var again := Button.new()
	again.text = "PLAY AGAIN"
	UITheme.style_button(again, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	again.pressed.connect(start_pop_jam)
	row.add_child(again)

	_result_card.visible = true
