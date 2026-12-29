class_name PracticeStudioScreen
extends VBoxContainer

# Instrument-Specific Free-Play Practice Studio across all 5 instruments:
# - Piano: Interactive Keyboard + Chord Library + Live Staff
# - Guitar: 6-String Fretboard + Open Chord Diagrams + Strum
# - Violin & Cello: Bowed Fingerboard (Suzuki Finger Tapes) + Precision Intonation Pitch Meter + Live Mic Tuner
# - Singing: Live Vocal Pitch Lane + Precision Pitch Meter + Solfege Reference Tones

var _active_tab: String = MusicTheory.INSTRUMENT_PIANO
var _tab_btns: Dictionary = {}

var _piano_pane: VBoxContainer
var _piano_widget: PianoWidget
var _piano_staff: StaffWidget
var _piano_info_lbl: Label

var _guitar_pane: VBoxContainer
var _guitar_widget: GuitarFretboardWidget
var _guitar_info_lbl: Label

var _ukulele_pane: VBoxContainer
var _ukulele_widget: UkuleleFretboardWidget
var _ukulele_info_lbl: Label

var _bowed_pane: VBoxContainer
var _bowed_staff: StaffWidget
var _bowed_board: BowedStringWidget
var _bowed_meter: PitchMeterWidget
var _bowed_mic_btn: Button
var _bowed_mic_on := false
var _bowed_info_lbl: Label
var _bowed_strings_flow: HFlowContainer

var _wind_pane: VBoxContainer
var _wind_staff: StaffWidget
var _wind_widget: WindFingeringWidget
var _wind_mic_btn: Button
var _wind_mic_on := false
var _wind_info_lbl: Label
var _wind_notes_flow: HFlowContainer

var _trumpet_pane: VBoxContainer
var _trumpet_staff: StaffWidget
var _trumpet_widget: TrumpetValveWidget
var _trumpet_mic_btn: Button
var _trumpet_mic_on := false
var _trumpet_info_lbl: Label
var _trumpet_notes_flow: HFlowContainer

var _voice_pane: VBoxContainer
var _voice_lane: VocalPitchLaneWidget
var _voice_meter: PitchMeterWidget
var _voice_mic_btn: Button
var _voice_mic_on := false
var _voice_target_lbl: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)

	add_child(UITheme.make_label("Instrument Practice Studio", 24, UITheme.TEXT_DARK))
	add_child(UITheme.make_label("Explore chords, Concert Flute, Chinese Dizi, Trumpet valves, Violin/Cello intonation, or singing!", 14, UITheme.TEXT_MUTED))

	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	add_child(tabs)
	for iid in MusicTheory.INSTRUMENT_ORDER:
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		var b := Button.new()
		b.text = info["name"]
		b.custom_minimum_size = Vector2(108, 40)
		var inst_id: String = iid
		b.pressed.connect(func(): select_studio_tab(inst_id))
		_tab_btns[iid] = b
		tabs.add_child(b)

	_build_piano_pane()
	_build_guitar_pane()
	_build_ukulele_pane()
	_build_bowed_pane()
	_build_wind_pane()
	_build_trumpet_pane()
	_build_voice_pane()

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	select_studio_tab(AppState.get_active_instrument())


func _build_piano_pane() -> void:
	_piano_pane = VBoxContainer.new()
	_piano_pane.add_theme_constant_override("separation", 10)
	add_child(_piano_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_piano_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	_piano_info_lbl = UITheme.make_label("2-Octave Piano Studio (C3–C5) — shift octaves to explore C2–C7, or tap a chord below!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_piano_info_lbl)

	var oct_row := HBoxContainer.new()
	oct_row.add_theme_constant_override("separation", 8)
	cv.add_child(oct_row)

	var oct_lbl := UITheme.make_pill("Range: C3 – C5 (2 Octaves)", Color("#EDE4D2"), UITheme.TEXT_DARK, 13)
	var oct_lbl_txt := oct_lbl.get_child(0) as Label

	var oct_down := Button.new()
	oct_down.text = "◀ Lower Octave"
	UITheme.style_outline_button(oct_down, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	oct_down.pressed.connect(func():
		var ns := maxi(36, _piano_widget.start_midi - 12)
		_piano_widget.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [MusicTheory.midi_to_full_name(ns), MusicTheory.midi_to_full_name(ns + 24)]
	)
	oct_row.add_child(oct_down)
	oct_row.add_child(oct_lbl)

	var oct_up := Button.new()
	oct_up.text = "Higher Octave ▶"
	UITheme.style_outline_button(oct_up, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	oct_up.pressed.connect(func():
		var ns := mini(72, _piano_widget.start_midi + 12)
		_piano_widget.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [MusicTheory.midi_to_full_name(ns), MusicTheory.midi_to_full_name(ns + 24)]
	)
	oct_row.add_child(oct_up)

	_piano_staff = StaffWidget.new()
	_piano_staff.custom_minimum_size = Vector2(260, 152)
	_piano_staff.show_notes([60], "grand")
	cv.add_child(_piano_staff)

	_piano_widget = PianoWidget.new()
	_piano_widget.custom_minimum_size = Vector2(320, 178)
	_piano_widget.set_range(48, 72) # Full 2-octave C3 -> C5 by default!
	_piano_widget.keyboard_input_enabled = true
	_piano_widget.note_pressed.connect(func(midi: int):
		_piano_widget.selected_midis.clear()
		_piano_staff.show_notes([midi], "grand")
		_piano_info_lbl.text = "Note: %s (%s) — %.1f Hz" % [
			MusicTheory.midi_to_full_name(midi),
			MusicTheory.midi_to_solfege(midi),
			MusicTheory.midi_to_freq(float(midi)),
		]
	)
	cv.add_child(_piano_widget)

	cv.add_child(UITheme.make_label("Piano Chord Library (tap to hear & see keys):", 15, UITheme.TEXT_DARK))
	var chord_flow := HFlowContainer.new()
	chord_flow.add_theme_constant_override("h_separation", 8)
	chord_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(chord_flow)

	for sym in ["C", "F", "G", "Am", "Dm", "Em", "D", "A"]:
		var ch: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		var cb := Button.new()
		cb.text = "%s (%s)" % [sym, ch["quality"].capitalize()]
		UITheme.style_button(cb, UITheme.BLUE if ch["quality"] == "major" else UITheme.PURPLE, UITheme.BLUE_SHADOW if ch["quality"] == "major" else UITheme.PURPLE_SHADOW, Color.WHITE, 14)
		var csym: String = sym
		cb.pressed.connect(func():
			var cdata: Dictionary = MusicTheory.PIANO_CHORDS[csym]
			var midis: Array = cdata["midis"]
			_piano_widget.set_selected(midis)
			_piano_staff.show_notes(midis, "treble")
			AudioEngine.play_chord(midis, 1.5, "piano", 0.03)
			_piano_info_lbl.text = "%s: %s" % [cdata["name"], cdata["hint"]]
		)
		chord_flow.add_child(cb)


func _build_guitar_pane() -> void:
	_guitar_pane = VBoxContainer.new()
	_guitar_pane.add_theme_constant_override("separation", 10)
	add_child(_guitar_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_guitar_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	_guitar_info_lbl = UITheme.make_label("Tap any string/fret to pluck, or pick a Guitar Open Chord & hit STRUM!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_guitar_info_lbl)

	# Tablet 2-column layout: Fretboard + Strum on left, Chord Library on right!
	var g_split := HBoxContainer.new()
	g_split.add_theme_constant_override("separation", 18)
	cv.add_child(g_split)

	var g_left := VBoxContainer.new()
	g_left.add_theme_constant_override("separation", 10)
	g_split.add_child(g_left)

	_guitar_widget = GuitarFretboardWidget.new()
	_guitar_widget.mode = "free_play"
	_guitar_widget.custom_minimum_size = Vector2(310, 270)
	_guitar_widget.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		_guitar_info_lbl.text = "String %s Fret %d -> %s (%s)" % [
			MusicTheory.GUITAR_STRING_NAMES[s_idx], fret,
			MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)
		]
	)
	g_left.add_child(_guitar_widget)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	g_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM GUITAR!"
	strum_btn.custom_minimum_size = Vector2(170, 46)
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 16)
	strum_btn.pressed.connect(func(): _guitar_widget.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	UITheme.style_outline_button(clear_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	clear_btn.pressed.connect(func():
		_guitar_widget.chord_title = "Open Strings (E A D G B e)"
		_guitar_widget.locked_muted.clear()
		_guitar_widget.set_fret_window(1, 4)
		_guitar_widget.clear_frets()
		_guitar_widget.strum_current()
	)
	act_row.add_child(clear_btn)

	var neck_btn := Button.new()
	neck_btn.text = "Frets 5–11"
	UITheme.style_outline_button(neck_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
	neck_btn.pressed.connect(func():
		if _guitar_widget.start_fret == 1:
			_guitar_widget.set_fret_window(5, 7)
			_guitar_widget.chord_title = "Upper Neck (Frets 5–11)"
			neck_btn.text = "Frets 1–4"
		else:
			_guitar_widget.set_fret_window(1, 4)
			_guitar_widget.chord_title = "Open Position (Frets 1–4)"
			neck_btn.text = "Frets 5–11"
	)
	act_row.add_child(neck_btn)

	var g_right := VBoxContainer.new()
	g_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_right.add_theme_constant_override("separation", 10)
	g_split.add_child(g_right)

	g_right.add_child(UITheme.make_label("Guitar Open Chord Library (tap to load & strum):", 16, UITheme.TEXT_DARK))
	var gflow := HFlowContainer.new()
	gflow.add_theme_constant_override("h_separation", 10)
	gflow.add_theme_constant_override("v_separation", 10)
	g_right.add_child(gflow)

	for sym in ["Em", "C", "G", "D", "Am", "E", "A", "Dm", "F"]:
		var ch: Dictionary = MusicTheory.GUITAR_CHORDS[sym]
		var gb := Button.new()
		gb.text = "%s\n(%s)" % [sym, ch["quality"].capitalize()]
		gb.custom_minimum_size = Vector2(105, 58)
		UITheme.style_button(gb, UITheme.ORANGE if ch["quality"] == "major" else UITheme.TEAL, UITheme.ORANGE_SHADOW if ch["quality"] == "major" else UITheme.TEAL_SHADOW, Color.WHITE, 15)
		var gsym: String = sym
		gb.pressed.connect(func():
			_guitar_widget.load_chord_diagram(gsym, false)
			_guitar_widget.strum_current()
			var cdata: Dictionary = MusicTheory.GUITAR_CHORDS[gsym]
			_guitar_info_lbl.text = "%s (%s): %s" % [cdata["name"], gsym, cdata["hint"]]
		)
		gflow.add_child(gb)


func _build_ukulele_pane() -> void:
	_ukulele_pane = VBoxContainer.new()
	_ukulele_pane.add_theme_constant_override("separation", 10)
	add_child(_ukulele_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_ukulele_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_ukulele_info_lbl = UITheme.make_label("Tap any string/fret to pluck, or pick a Ukulele Chord & hit STRUM!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_ukulele_info_lbl)

	# Tablet 2-column layout: 4-String Koa Fretboard on left, Chord Library on right!
	var u_split := HBoxContainer.new()
	u_split.add_theme_constant_override("separation", 18)
	cv.add_child(u_split)

	var u_left := VBoxContainer.new()
	u_left.add_theme_constant_override("separation", 10)
	u_split.add_child(u_left)

	_ukulele_widget = UkuleleFretboardWidget.new()
	_ukulele_widget.mode = "free_play"
	_ukulele_widget.custom_minimum_size = Vector2(290, 270)
	_ukulele_widget.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		_ukulele_info_lbl.text = "String %s Fret %d -> %s (%s)" % [
			MusicTheory.UKULELE_STRING_NAMES[s_idx], fret,
			MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)
		]
	)
	u_left.add_child(_ukulele_widget)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	u_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM UKULELE!"
	strum_btn.custom_minimum_size = Vector2(175, 46)
	UITheme.style_button(strum_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 16)
	strum_btn.pressed.connect(func(): _ukulele_widget.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	UITheme.style_outline_button(clear_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	clear_btn.pressed.connect(func():
		_ukulele_widget.chord_title = "Open Strings (G C E A)"
		_ukulele_widget.set_fret_window(1, 4)
		_ukulele_widget.clear_frets()
		_ukulele_widget.strum_current()
	)
	act_row.add_child(clear_btn)

	var uneck_btn := Button.new()
	uneck_btn.text = "Frets 5–11"
	UITheme.style_outline_button(uneck_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
	uneck_btn.pressed.connect(func():
		if _ukulele_widget.start_fret == 1:
			_ukulele_widget.set_fret_window(5, 7)
			_ukulele_widget.chord_title = "Upper Neck (Frets 5–11)"
			uneck_btn.text = "Frets 1–4"
		else:
			_ukulele_widget.set_fret_window(1, 4)
			_ukulele_widget.chord_title = "Open Position (Frets 1–4)"
			uneck_btn.text = "Frets 5–11"
	)
	act_row.add_child(uneck_btn)

	var u_right := VBoxContainer.new()
	u_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_right.add_theme_constant_override("separation", 10)
	u_split.add_child(u_right)

	u_right.add_child(UITheme.make_label("Ukulele Chord Library (tap to load & strum):", 16, UITheme.TEXT_DARK))
	var uflow := HFlowContainer.new()
	uflow.add_theme_constant_override("h_separation", 10)
	uflow.add_theme_constant_override("v_separation", 10)
	u_right.add_child(uflow)

	for sym in ["C", "Am", "F", "G", "G7", "Dm", "Em", "A", "D"]:
		var ch: Dictionary = MusicTheory.UKULELE_CHORDS[sym]
		var ub := Button.new()
		ub.text = "%s\n(%s)" % [sym, ch["quality"].capitalize()]
		ub.custom_minimum_size = Vector2(105, 58)
		UITheme.style_button(ub, UITheme.TEAL if ch["quality"] == "major" else UITheme.BLUE, UITheme.TEAL_SHADOW if ch["quality"] == "major" else UITheme.BLUE_SHADOW, Color.WHITE, 15)
		var usym: String = sym
		ub.pressed.connect(func():
			_ukulele_widget.load_chord_diagram(usym, false)
			_ukulele_widget.strum_current()
			var cdata: Dictionary = MusicTheory.UKULELE_CHORDS[usym]
			_ukulele_info_lbl.text = "%s (%s): %s" % [cdata["name"], usym, cdata["hint"]]
		)
		uflow.add_child(ub)


func _build_bowed_pane() -> void:
	_bowed_pane = VBoxContainer.new()
	_bowed_pane.add_theme_constant_override("separation", 10)
	add_child(_bowed_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_bowed_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_bowed_info_lbl = UITheme.make_label("Turn on Live Tuner Mic to check Violin/Cello intonation, or tap any finger tape to hear the reference pitch!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_bowed_info_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	cv.add_child(ctrl_row)

	_bowed_mic_btn = Button.new()
	_bowed_mic_btn.text = "Start Live Intonation Mic"
	UITheme.style_button(_bowed_mic_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 15)
	_bowed_mic_btn.pressed.connect(_toggle_bowed_mic)
	ctrl_row.add_child(_bowed_mic_btn)

	var free_tuner_btn := Button.new()
	free_tuner_btn.text = "Chromatic Free Tuner"
	UITheme.style_outline_button(free_tuner_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 14)
	free_tuner_btn.pressed.connect(func():
		_bowed_meter.set_target_midi(-1, _active_tab)
		_bowed_info_lbl.text = "Chromatic Tuner — play any string or note to see exact cents sharp/flat!"
	)
	ctrl_row.add_child(free_tuner_btn)

	# Variable strings (Violin & Cello): BOTH Staff notation AND sleek THIN pitch bar!
	_bowed_staff = StaffWidget.new()
	_bowed_staff.custom_minimum_size = Vector2(260, 114)
	_bowed_staff.color_notes = AppState.get_color_keys_enabled()
	cv.add_child(_bowed_staff)

	_bowed_meter = PitchMeterWidget.new()
	_bowed_meter.tolerance_cents = 20.0
	_bowed_meter.set_thin_mode(true)
	cv.add_child(_bowed_meter)

	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 12)
	cv.add_child(mid_row)

	_bowed_board = BowedStringWidget.new()
	_bowed_board.custom_minimum_size = Vector2(240, 200)
	_bowed_board.note_tapped.connect(func(midi: int):
		_bowed_board.set_target_note(midi)
		_bowed_meter.set_target_midi(midi, _active_tab)
		_bowed_staff.show_notes([midi], "bass" if _active_tab == MusicTheory.INSTRUMENT_CELLO else "treble")
		var fp := MusicTheory.bowed_finger_position(_active_tab, midi)
		_bowed_info_lbl.text = "Target: %s — %s" % [MusicTheory.midi_to_full_name(midi), str(fp["label"])]
	)
	mid_row.add_child(_bowed_board)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	mid_row.add_child(right_v)
	right_v.add_child(UITheme.make_label("Open String & Scale Reference Notes:", 15, UITheme.TEXT_DARK))

	_bowed_strings_flow = HFlowContainer.new()
	_bowed_strings_flow.add_theme_constant_override("h_separation", 8)
	_bowed_strings_flow.add_theme_constant_override("v_separation", 8)
	right_v.add_child(_bowed_strings_flow)


func _refresh_bowed_pane(inst_id: String) -> void:
	_bowed_board.set_instrument(inst_id)
	var tuning: Dictionary = MusicTheory.BOWED_TUNINGS[inst_id]
	var opens: Array = tuning["open_midis"]
	var clef := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else "treble"
	_bowed_board.set_target_note(int(opens[1]))
	_bowed_meter.set_target_midi(int(opens[1]), inst_id)
	_bowed_staff.show_notes([int(opens[1])], clef)

	for c in _bowed_strings_flow.get_children():
		c.queue_free()

	var col := UITheme.RED if inst_id == MusicTheory.INSTRUMENT_VIOLIN else UITheme.PURPLE
	var col_sh := UITheme.RED_SHADOW if inst_id == MusicTheory.INSTRUMENT_VIOLIN else UITheme.PURPLE_SHADOW
	for i in range(opens.size()):
		var m := int(opens[i])
		var b := Button.new()
		b.text = "Open %s" % MusicTheory.midi_to_full_name(m)
		UITheme.style_button(b, col, col_sh, Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(m, 1.3, inst_id, 0.85)
			_bowed_board.set_target_note(m)
			_bowed_meter.set_target_midi(m, inst_id)
			_bowed_staff.show_notes([m], clef)
			_bowed_info_lbl.text = "Tuning target: Open %s (%.1f Hz)" % [MusicTheory.midi_to_full_name(m), MusicTheory.midi_to_freq(float(m))]
		)
		_bowed_strings_flow.add_child(b)

	# Also add D Major (Violin) or C Major (Cello) scale reference button
	var sc_btn := Button.new()
	sc_btn.text = "Hear Major Scale"
	UITheme.style_outline_button(sc_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, 14)
	sc_btn.pressed.connect(func():
		var root := 62 if inst_id == MusicTheory.INSTRUMENT_VIOLIN else 48
		var sc := MusicTheory.get_scale_midis(root, "major", false)
		_bowed_staff.show_notes(sc, clef)
		AudioEngine.play_melody(sc, 0.42, inst_id, 0.38)
	)
	_bowed_strings_flow.add_child(sc_btn)


func _build_wind_pane() -> void:
	_wind_pane = VBoxContainer.new()
	_wind_pane.add_theme_constant_override("separation", 10)
	add_child(_wind_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_wind_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_wind_info_lbl = UITheme.make_label("Tap any note below to read it on the staff, see Flute / Bamboo Dizi fingerings, and hear the tone!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_wind_info_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	cv.add_child(ctrl_row)

	_wind_mic_btn = Button.new()
	_wind_mic_btn.text = "Start Live Note Mic"
	UITheme.style_button(_wind_mic_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_wind_mic_btn.pressed.connect(_toggle_wind_mic)
	ctrl_row.add_child(_wind_mic_btn)

	var hear_sc := Button.new()
	hear_sc.text = "Hear Signature Scale"
	UITheme.style_outline_button(hear_sc, UITheme.GREEN, UITheme.GREEN_SHADOW, 14)
	hear_sc.pressed.connect(func():
		if _active_tab == MusicTheory.INSTRUMENT_DIZI:
			var sc := MusicTheory.get_world_scale_midis("chinese_gong", 74, true)
			_wind_staff.show_notes(sc, "treble")
			AudioEngine.play_melody(sc, 0.36, "dizi", 0.34)
		else:
			var sc := MusicTheory.get_world_scale_midis("celtic_dorian", 62, true)
			_wind_staff.show_notes(sc, "treble")
			AudioEngine.play_melody(sc, 0.36, "flute", 0.34)
	)
	ctrl_row.add_child(hear_sc)

	# Set-pitch wind studio: Standard Staff notation + Fingering diagram (NO pitch bar!)
	_wind_staff = StaffWidget.new()
	_wind_staff.custom_minimum_size = Vector2(360, 120)
	_wind_staff.color_notes = AppState.get_color_keys_enabled()
	cv.add_child(_wind_staff)

	_wind_widget = WindFingeringWidget.new()
	_wind_widget.custom_minimum_size = Vector2(360, 160)
	cv.add_child(_wind_widget)

	_wind_notes_flow = HFlowContainer.new()
	_wind_notes_flow.add_theme_constant_override("h_separation", 8)
	_wind_notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(_wind_notes_flow)


func _refresh_wind_pane(inst_id: String) -> void:
	_wind_widget.set_instrument(inst_id)
	var notes := [69, 71, 74, 76, 78, 79, 81, 83, 86] if inst_id == MusicTheory.INSTRUMENT_DIZI else [62, 64, 65, 67, 69, 71, 72, 74, 76, 79, 81, 84]
	_wind_widget.set_target_note(notes[0])
	_wind_staff.show_notes([notes[0]], "treble")

	for c in _wind_notes_flow.get_children():
		c.queue_free()

	var col := Color("#C28A3A") if inst_id == MusicTheory.INSTRUMENT_DIZI else Color("#5B8FA8")
	var sh := col.darkened(0.22)
	for m in notes:
		var mv: int = int(m)
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(mv)
		UITheme.style_button(b, col, sh, Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(mv, 1.0, inst_id, 0.9)
			_wind_widget.set_target_note(mv)
			_wind_staff.show_notes([mv], "treble")
			_wind_info_lbl.text = "Note: %s (%s) — %.1f Hz" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv), MusicTheory.midi_to_freq(float(mv))]
		)
		_wind_notes_flow.add_child(b)


func _build_trumpet_pane() -> void:
	_trumpet_pane = VBoxContainer.new()
	_trumpet_pane.add_theme_constant_override("separation", 10)
	add_child(_trumpet_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_trumpet_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_trumpet_info_lbl = UITheme.make_label("Tap any concert note below to read it on the staff and see exact 3-Valve Bb Trumpet fingerings!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_trumpet_info_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	cv.add_child(ctrl_row)

	_trumpet_mic_btn = Button.new()
	_trumpet_mic_btn.text = "Start Live Note Mic"
	UITheme.style_button(_trumpet_mic_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	_trumpet_mic_btn.pressed.connect(_toggle_trumpet_mic)
	ctrl_row.add_child(_trumpet_mic_btn)

	var blues_btn := Button.new()
	blues_btn.text = "Hear Blues Scale on Trumpet"
	UITheme.style_outline_button(blues_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 14)
	blues_btn.pressed.connect(func():
		var sc := MusicTheory.get_world_scale_midis("blues_scale", 60, true)
		_trumpet_staff.show_notes(sc, "treble")
		AudioEngine.play_melody(sc, 0.36, "trumpet", 0.34)
	)
	ctrl_row.add_child(blues_btn)

	# Set-pitch brass studio: Standard Staff notation + 3-Valve diagram (NO pitch bar!)
	_trumpet_staff = StaffWidget.new()
	_trumpet_staff.custom_minimum_size = Vector2(360, 120)
	_trumpet_staff.color_notes = AppState.get_color_keys_enabled()
	_trumpet_staff.show_notes([65], "treble")
	cv.add_child(_trumpet_staff)

	_trumpet_widget = TrumpetValveWidget.new()
	_trumpet_widget.mode = "diagram"
	_trumpet_widget.set_target_note(65, true)
	cv.add_child(_trumpet_widget)

	_trumpet_notes_flow = HFlowContainer.new()
	_trumpet_notes_flow.add_theme_constant_override("h_separation", 8)
	_trumpet_notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(_trumpet_notes_flow)

	for m in [58, 60, 62, 63, 65, 67, 69, 70, 72, 74, 77]:
		var mv: int = int(m)
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(mv)
		UITheme.style_button(b, Color("#D4952A"), Color("#9E6B15"), Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(mv, 0.95, "trumpet", 0.9)
			_trumpet_widget.set_target_note(mv, true)
			_trumpet_staff.show_notes([mv], "treble")
			_trumpet_info_lbl.text = "Concert %s (%s) — %.1f Hz" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv), MusicTheory.midi_to_freq(float(mv))]
		)
		_trumpet_notes_flow.add_child(b)


func _build_voice_pane() -> void:
	_voice_pane = VBoxContainer.new()
	_voice_pane.add_theme_constant_override("separation", 10)
	add_child(_voice_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_voice_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	_voice_target_lbl = UITheme.make_label("Turn on the mic, pick a Solfège target note, and watch both the Pitch Lane and Pitch Meter!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_voice_target_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	cv.add_child(ctrl_row)

	_voice_mic_btn = Button.new()
	_voice_mic_btn.text = "Start Live Singing Mic"
	UITheme.style_button(_voice_mic_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 15)
	_voice_mic_btn.pressed.connect(_toggle_voice_mic)
	ctrl_row.add_child(_voice_mic_btn)

	var free_btn := Button.new()
	free_btn.text = "Free Tuner Mode"
	UITheme.style_outline_button(free_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 14)
	free_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		_voice_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.6, true)
		_voice_meter.set_target_midi(-1, MusicTheory.INSTRUMENT_VOICE)
		_voice_target_lbl.text = "Free Vocal Tuner — sing any note or try a vocal siren glide up and down!"
	)
	ctrl_row.add_child(free_btn)

	_voice_lane = VocalPitchLaneWidget.new()
	_voice_lane.custom_minimum_size = Vector2(320, 175)
	_voice_lane.all_targets_completed.connect(func():
		AudioEngine.play_sfx_correct()
		_voice_target_lbl.text = "AWESOME! You held that note right in tune! Pick another note below!"
	)
	cv.add_child(_voice_lane)

	_voice_meter = PitchMeterWidget.new()
	_voice_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	_voice_meter.tolerance_cents = 28.0
	cv.add_child(_voice_meter)

	var solf_row := HFlowContainer.new()
	solf_row.add_theme_constant_override("h_separation", 8)
	solf_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(solf_row)

	var scale_steps := [0, 2, 4, 5, 7, 9, 11, 12]
	var solf_labels := ["Do", "Re", "Mi", "Fa", "Sol", "La", "Ti", "High Do"]
	for i in range(scale_steps.size()):
		var sb := Button.new()
		sb.text = solf_labels[i]
		sb.custom_minimum_size = Vector2(72, 40)
		var step_semi: int = scale_steps[i]
		var col := MusicTheory.midi_to_color(60 + step_semi)
		UITheme.style_button(sb, col, col.darkened(0.2), Color.WHITE, 15)
		sb.pressed.connect(func():
			var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
			var target_m := int(vr["home_midi"]) + step_semi
			AudioEngine.play_note(target_m, 1.1, "voice", 0.85)
			_voice_lane.configure_targets([target_m], 0.8, false)
			_voice_meter.set_target_midi(target_m, MusicTheory.INSTRUMENT_VOICE)
			_voice_target_lbl.text = "Target: %s (%s) — sing and center the Pitch Meter!" % [
				MusicTheory.midi_to_full_name(target_m), MusicTheory.midi_to_solfege(target_m)
			]
		)
		solf_row.add_child(sb)


func select_studio_tab(instrument_id: String) -> void:
	stop_all_mics()
	_active_tab = instrument_id

	var is_bowed := (instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO)
	var is_wind := (instrument_id == MusicTheory.INSTRUMENT_FLUTE or instrument_id == MusicTheory.INSTRUMENT_DIZI)
	_piano_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_PIANO)
	_guitar_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_GUITAR)
	_ukulele_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_UKULELE)
	_bowed_pane.visible = is_bowed
	_wind_pane.visible = is_wind
	_trumpet_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_TRUMPET)
	_voice_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_VOICE)

	_piano_widget.color_keys = AppState.get_color_keys_enabled()
	_piano_staff.color_notes = AppState.get_color_keys_enabled()
	_piano_widget.queue_redraw()
	_piano_staff.queue_redraw()

	if is_bowed:
		_refresh_bowed_pane(instrument_id)
	elif is_wind:
		_refresh_wind_pane(instrument_id)
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		var hm := int(vr["home_midi"])
		_voice_lane.configure_targets([hm], 0.8, false)
		_voice_meter.set_target_midi(hm, MusicTheory.INSTRUMENT_VOICE)

	for iid in _tab_btns.keys():
		var btn: Button = _tab_btns[iid]
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		if iid == instrument_id:
			UITheme.style_button(btn, info["color"], info["accent"], Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)


func stop_all_mics() -> void:
	if _voice_mic_on or _bowed_mic_on or _wind_mic_on or _trumpet_mic_on:
		MicPitchEngine.stop_listening()
	_voice_mic_on = false
	_bowed_mic_on = false
	_wind_mic_on = false
	_trumpet_mic_on = false
	if _voice_mic_btn != null:
		_voice_mic_btn.text = "Start Live Singing Mic"
	if _bowed_mic_btn != null:
		_bowed_mic_btn.text = "Start Live Intonation Mic"
	if _wind_mic_btn != null:
		_wind_mic_btn.text = "Start Live Note Mic"
	if _trumpet_mic_btn != null:
		_trumpet_mic_btn.text = "Start Live Note Mic"


func _toggle_voice_mic() -> void:
	if _voice_mic_on:
		stop_all_mics()
	else:
		_voice_mic_on = true
		_voice_mic_btn.text = "Stop Mic"
		MicPitchEngine.start_listening()


func _toggle_bowed_mic() -> void:
	if _bowed_mic_on:
		stop_all_mics()
	else:
		_bowed_mic_on = true
		_bowed_mic_btn.text = "Stop Mic"
		MicPitchEngine.start_listening()


func _toggle_wind_mic() -> void:
	if _wind_mic_on:
		stop_all_mics()
	else:
		_wind_mic_on = true
		_wind_mic_btn.text = "Stop Mic"
		MicPitchEngine.start_listening()


func _toggle_trumpet_mic() -> void:
	if _trumpet_mic_on:
		stop_all_mics()
	else:
		_trumpet_mic_on = true
		_trumpet_mic_btn.text = "Stop Mic"
		MicPitchEngine.start_listening()


func _on_pitch_updated(info: Dictionary) -> void:
	if _voice_mic_on and _voice_pane.visible:
		_voice_lane.feed_pitch(info, 0.05)
		_voice_meter.feed_pitch(info)
	elif _bowed_mic_on and _bowed_pane.visible:
		_bowed_meter.feed_pitch(info)
		_bowed_board.feed_live_pitch(info)
	elif _wind_mic_on and _wind_pane.visible:
		if bool(info.get("detected", false)):
			var heard_m := int(round(float(info.get("midi_float", 60.0))))
			_wind_staff.show_notes([heard_m], "treble")
			_wind_info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [str(info.get("full_name", "--")), MusicTheory.midi_to_solfege(heard_m), float(info.get("freq", 0.0))]
	elif _trumpet_mic_on and _trumpet_pane.visible:
		if bool(info.get("detected", false)):
			var heard_m := int(round(float(info.get("midi_float", 60.0))))
			_trumpet_staff.show_notes([heard_m], "treble")
			_trumpet_info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [str(info.get("full_name", "--")), MusicTheory.midi_to_solfege(heard_m), float(info.get("freq", 0.0))]
