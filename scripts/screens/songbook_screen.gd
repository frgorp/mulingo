class_name SongbookScreen
extends VBoxContainer

# Global Songbook — 18 Fun Playable Songs Across 4 Progressive Levels & 8+ World Cultures!
# Breaks up scale drills with real melodies from Japan (Sakura), China (Jasmine Flower),
# Korea (Arirang), Spain (Flamenco), Mexico (La Cucaracha), Middle East (Maqam Hijaz),
# India (Raga Bhairav), Ireland (Celtic Jig), USA (Saints & Blues), France, Germany & Ghibli-style Waltz!
# Supports ALL 9 instruments, Wait-For-Me or Band Play-Along modes, Tempo Speed (60%/80%/100%),
# Sight-Reading (Hide Cues / Staff Only), and live backing drums & bass!

signal celebration_requested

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

var _level_btns: Dictionary = {}
var _region_btns: Dictionary = {}
var _song_grid: HFlowContainer
var _song_title_lbl: Label
var _song_meta_lbl: Label
var _mode_btn: Button
var _speed_btn: Button
var _band_btn: Button
var _cue_btn: Button
var _play_btn: Button
var _play_lane: SongPlayAlongWidget
var _result_card: PanelContainer
var _result_inner: VBoxContainer
var _inst_stage: VBoxContainer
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
	add_theme_constant_override("separation", 8)
	_hide_cues = AppState.get_hide_visual_cues()
	_build_ui()
	_refresh_song_list()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)


func refresh() -> void:
	var inst := AppState.get_active_instrument()
	if inst != _active_inst_built:
		_rebuild_instrument_stage()
		_reload_song_events()
	_refresh_song_list()


func _build_ui() -> void:
	# --- COMPACT FILTER & SONG SHELF CARD ---
	var shelf_card := PanelContainer.new()
	var ssb := UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 16, 2, 3)
	ssb.content_margin_top = 8
	ssb.content_margin_bottom = 8
	shelf_card.add_theme_stylebox_override("panel", ssb)
	add_child(shelf_card)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	shelf_card.add_child(sv)

	# Row 1: Level Filters + Culture Filters
	var filter_row := HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 5)
	filter_row.add_theme_constant_override("v_separation", 5)
	sv.add_child(filter_row)

	for lv in [[0, "All Levels"], [1, "Lv 1 Easy"], [2, "Lv 2 Folk"], [3, "Lv 3 World"], [4, "Lv 4 Pro"]]:
		var lnum: int = int(lv[0])
		var lb := Button.new()
		lb.text = str(lv[1])
		lb.pressed.connect(func():
			_level_filter = lnum
			_refresh_filter_styles()
			_refresh_song_list()
		)
		_level_btns[lnum] = lb
		filter_row.add_child(lb)

	var div := UITheme.make_label("|", 14, UITheme.BORDER_SOFT)
	div.autowrap_mode = TextServer.AUTOWRAP_OFF
	filter_row.add_child(div)

	for reg in SongbookCatalog.REGION_FILTERS:
		var rid: String = str(reg["id"])
		var rb := Button.new()
		rb.text = str(reg["label"])
		rb.pressed.connect(func():
			_region_filter = rid
			_refresh_filter_styles()
			_refresh_song_list()
		)
		_region_btns[rid] = rb
		filter_row.add_child(rb)

	# Compact horizontal/wrapping song picker chips inside a sleek short scroll
	var song_scroll := ScrollContainer.new()
	song_scroll.custom_minimum_size = Vector2(0, 82)
	song_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(song_scroll)

	_song_grid = HFlowContainer.new()
	_song_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_song_grid.add_theme_constant_override("h_separation", 6)
	_song_grid.add_theme_constant_override("v_separation", 5)
	song_scroll.add_child(_song_grid)

	# --- ACTIVE SONG STAGE HEADER & CONTROLS ---
	var stage_card := PanelContainer.new()
	var st_sb := UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 16, 2, 3)
	st_sb.content_margin_top = 8
	st_sb.content_margin_bottom = 8
	stage_card.add_theme_stylebox_override("panel", st_sb)
	add_child(stage_card)

	var stv := VBoxContainer.new()
	stv.add_theme_constant_override("separation", 6)
	stage_card.add_child(stv)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	stv.add_child(hdr)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 1)
	hdr.add_child(tv)

	_song_title_lbl = UITheme.make_label("", 18, UITheme.TEXT_DARK)
	_song_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tv.add_child(_song_title_lbl)

	_song_meta_lbl = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	tv.add_child(_song_meta_lbl)

	var demo_btn := Button.new()
	demo_btn.text = "Hear Demo"
	demo_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(demo_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 12)
	demo_btn.pressed.connect(_play_demo)
	hdr.add_child(demo_btn)

	_mode_btn = Button.new()
	_mode_btn.text = "Mode: Wait For Me"
	_mode_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(_mode_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, 12)
	_mode_btn.pressed.connect(func():
		_wait_mode = not _wait_mode
		_mode_btn.text = "Mode: Wait For Me" if _wait_mode else "Mode: Play Along"
		if _play_lane != null:
			_play_lane.wait_mode = _wait_mode
			_play_lane.queue_redraw()
	)
	hdr.add_child(_mode_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "Speed: 100%"
	_speed_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(_speed_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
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
	hdr.add_child(_speed_btn)

	_band_btn = Button.new()
	_band_btn.text = "Band: ON"
	_band_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(_band_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, 12)
	_band_btn.pressed.connect(func():
		_band_on = not _band_on
		_band_btn.text = "Band: ON" if _band_on else "Band: OFF"
	)
	hdr.add_child(_band_btn)

	_cue_btn = Button.new()
	_cue_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cue_btn.pressed.connect(func():
		_hide_cues = not _hide_cues
		_refresh_cue_btn()
		_rebuild_instrument_stage()
		_sync_active_note_guides()
	)
	hdr.add_child(_cue_btn)
	_refresh_cue_btn()

	_play_btn = Button.new()
	_play_btn.text = "▶ PLAY SONG"
	_play_btn.custom_minimum_size = Vector2(138, 36)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	hdr.add_child(_play_btn)

	# Scrolling Note Lane
	_play_lane = SongPlayAlongWidget.new()
	stv.add_child(_play_lane)

	# Celebration Banner (hidden until song finishes)
	_result_card = PanelContainer.new()
	_result_card.visible = false
	_result_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF9EA"), UITheme.YELLOW, 16, 3, 4))
	stv.add_child(_result_card)
	_result_inner = VBoxContainer.new()
	_result_inner.add_theme_constant_override("separation", 6)
	_result_card.add_child(_result_inner)

	# Active Instrument Stage
	_inst_stage = VBoxContainer.new()
	_inst_stage.add_theme_constant_override("separation", 6)
	stv.add_child(_inst_stage)

	_refresh_filter_styles()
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


func _refresh_filter_styles() -> void:
	for lv in _level_btns.keys():
		var b: Button = _level_btns[lv]
		if int(lv) == _level_filter:
			UITheme.style_button(b, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 11, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 11)
	for rid in _region_btns.keys():
		var b: Button = _region_btns[rid]
		if rid == _region_filter:
			UITheme.style_button(b, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 11, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 11)


func _refresh_song_list() -> void:
	if _song_grid == null:
		return
	for c in _song_grid.get_children():
		c.queue_free()

	var songs := SongbookCatalog.filter_songs(_level_filter, _region_filter)
	if songs.is_empty():
		_song_grid.add_child(UITheme.make_label("No songs match that filter — pick All Levels or All Cultures!", 13, UITheme.TEXT_MUTED))
		return

	for s in songs:
		var sid: String = str(s["id"])
		var stars := AppState.get_lesson_stars("songbook_" + sid)
		var st_txt := ""
		for i in range(stars):
			st_txt += "★"
		var lbl := "Lv%d · %s (%s)%s" % [int(s["level"]), str(s["title"]), str(s["culture"]).split(" /")[0], (" " + st_txt) if not st_txt.is_empty() else ""]
		var b := Button.new()
		b.text = lbl
		b.custom_minimum_size = Vector2(0, 32)
		if sid == _song_id:
			UITheme.style_button(b, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.YELLOW if stars >= 3 else UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
		b.pressed.connect(func(): _select_song(sid))
		_song_grid.add_child(b)


func _select_song(song_id: String) -> void:
	stop_song()
	_song_id = song_id
	_result_card.visible = false
	var song := SongbookCatalog.get_song(song_id)
	var rec_name := str(MusicTheory.INSTRUMENTS[str(song["recommended_inst"])]["name"])
	_song_title_lbl.text = "%s  —  %s (Lv %d)" % [str(song["title"]), str(song["culture"]), int(song["level"])]
	_song_meta_lbl.text = "%s  |  Great on %s (playable on ALL 9 instruments!)  —  %s" % [str(song["scale_tag"]), rec_name, str(song["story"])]
	_reload_song_events()
	_refresh_song_list()


func _reload_song_events() -> void:
	var inst := AppState.get_active_instrument()
	var song := SongbookCatalog.get_song(_song_id)
	_events = SongbookCatalog.build_playable_events(_song_id, inst)
	_active_idx = 0
	_hits = 0
	_combo = 0
	_play_lane.events = _events
	_play_lane.active_idx = 0
	_play_lane.current_beat = 0.0
	_play_lane.wait_mode = _wait_mode
	_play_lane.hide_cues = _hide_cues
	_play_lane.level_num = int(song["level"])
	_play_lane.culture_text = str(song["culture"]).split(" /")[0]
	_play_lane.hits = 0
	_play_lane.combo = 0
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

	var inst_id := AppState.get_active_instrument()
	_active_inst_built = inst_id
	if _play_lane != null:
		_play_lane.hide_cues = _hide_cues

	# SIGHT-READING MODE: Pure Black-Ink Musical Staff + Live Pitch Meter!
	if _hide_cues:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		_inst_stage.add_child(hb)

		_staff = StaffWidget.new()
		_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cl := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else ("grand" if inst_id == MusicTheory.INSTRUMENT_PIANO else "treble")
		_staff.custom_minimum_size = Vector2(360, 152 if cl == "grand" else 130)
		_staff.color_notes = false
		hb.add_child(_staff)

		_meter = PitchMeterWidget.new()
		_meter.instrument_id = inst_id
		_meter.custom_minimum_size = Vector2(320, 120)
		hb.add_child(_meter)
		_sync_active_note_guides()
		return

	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			_piano = PianoWidget.new()
			_piano.set_range(48, 76) # Wide 2.3-octave C3 -> E5 for every Songbook tune!
			_piano.custom_minimum_size = Vector2(360, 165)
			_piano.color_keys = AppState.get_color_keys_enabled()
			_piano.keyboard_input_enabled = true
			_piano.note_pressed.connect(func(midi: int): _on_player_note_hit(midi))
			_inst_stage.add_child(_piano)

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_guitar = GuitarFretboardWidget.new()
			_guitar.mode = "free_play"
			_guitar.set_fret_window(1, 5)
			_guitar.custom_minimum_size = Vector2(280, 195)
			_guitar.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_player_note_hit(midi))
			hb.add_child(_guitar)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.add_theme_constant_override("separation", 8)
			hb.add_child(rv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(280, 108)
			_staff.color_notes = AppState.get_color_keys_enabled()
			rv.add_child(_staff)

			var strum_b := Button.new()
			strum_b.text = "STRUM CURRENT CHORD / ADVANCE"
			strum_b.custom_minimum_size = Vector2(0, 46)
			UITheme.style_button(strum_b, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
			strum_b.pressed.connect(_strum_current_chord)
			rv.add_child(strum_b)

		MusicTheory.INSTRUMENT_UKULELE:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_ukulele = UkuleleFretboardWidget.new()
			_ukulele.mode = "free_play"
			_ukulele.set_fret_window(1, 5)
			_ukulele.custom_minimum_size = Vector2(250, 195)
			_ukulele.string_fret_tapped.connect(func(_s: int, _f: int, midi: int): _on_player_note_hit(midi))
			hb.add_child(_ukulele)

			var rv := VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.add_theme_constant_override("separation", 8)
			hb.add_child(rv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(280, 108)
			_staff.color_notes = AppState.get_color_keys_enabled()
			rv.add_child(_staff)

			var strum_b := Button.new()
			strum_b.text = "STRUM CURRENT UKULELE CHORD"
			strum_b.custom_minimum_size = Vector2(0, 46)
			UITheme.style_button(strum_b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			strum_b.pressed.connect(_strum_current_chord)
			rv.add_child(strum_b)

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 6)
			hb.add_child(lv)

			_staff = StaffWidget.new()
			_staff.custom_minimum_size = Vector2(280, 96)
			_staff.color_notes = AppState.get_color_keys_enabled()
			lv.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.custom_minimum_size = Vector2(280, 96)
			lv.add_child(_meter)

			_bowed = BowedStringWidget.new()
			_bowed.set_instrument(inst_id)
			_bowed.custom_minimum_size = Vector2(240, 200)
			_bowed.note_tapped.connect(func(midi: int): _on_player_note_hit(midi))
			hb.add_child(_bowed)

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_wind = WindFingeringWidget.new()
			_wind.set_instrument(inst_id)
			_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_wind.custom_minimum_size = Vector2(380, 152)
			_wind.note_played.connect(func(midi: int): _on_player_note_hit(midi))
			hb.add_child(_wind)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = inst_id
			_meter.custom_minimum_size = Vector2(300, 118)
			hb.add_child(_meter)

		MusicTheory.INSTRUMENT_TRUMPET:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_trumpet = TrumpetValveWidget.new()
			_trumpet.mode = "diagram"
			_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_trumpet.custom_minimum_size = Vector2(380, 156)
			_trumpet.note_blown.connect(func(midi: int, _v: Array): _on_player_note_hit(midi))
			hb.add_child(_trumpet)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_TRUMPET
			_meter.custom_minimum_size = Vector2(300, 118)
			hb.add_child(_meter)

		MusicTheory.INSTRUMENT_VOICE:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			_inst_stage.add_child(hb)

			_staff = StaffWidget.new()
			_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_staff.custom_minimum_size = Vector2(300, 120)
			_staff.color_notes = AppState.get_color_keys_enabled()
			hb.add_child(_staff)

			_meter = PitchMeterWidget.new()
			_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_meter.custom_minimum_size = Vector2(300, 120)
			hb.add_child(_meter)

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
	if _meter != null:
		_meter.feed_pitch(info)
	if _bowed != null:
		_bowed.feed_live_pitch(info)
	if not bool(info.get("detected", false)) or _mic_cooldown > 0.0:
		return
	var target_m: int = int(_events[_active_idx]["midi"])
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
	_refresh_song_list()

	for c in _result_inner.get_children():
		c.queue_free()

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_result_inner.add_child(row)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(68, 68)
	m.set_mood("excited")
	row.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	row.add_child(v)

	var stars: int = int(outcome.get("stars", 1))
	var star_str := ""
	for i in range(3):
		star_str += "★ " if i < stars else "☆ "
	var song := SongbookCatalog.get_song(_song_id)
	v.add_child(UITheme.make_label("Song Complete!  %s" % star_str.strip_edges(), 20, UITheme.GREEN_SHADOW))
	v.add_child(UITheme.make_label("%s (%s)  |  %d/%d notes (%d%%)  |  +50 XP" % [
		str(song["title"]), str(song["culture"]), _hits, _events.size(), int(round(acc * 100.0))
	], 13, UITheme.TEXT_DARK))

	var next_btn := Button.new()
	next_btn.text = "NEXT SONG ▶"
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
