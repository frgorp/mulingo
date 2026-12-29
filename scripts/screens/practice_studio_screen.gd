class_name PracticeStudioScreen
extends VBoxContainer

# Instrument-Specific Free-Play Practice Studio across all 9 instruments:
# - Calm single header bar with compact warm OptionButton (no 9-button instrument wall!)
# - Strictly enforces the 3-tier instrument notation policy:
#   * Set-Pitch (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet): Staff / diagram only (NO pitch bar)
#   * Variable Strings (Violin, Cello): Staff + 44px Thin Pitch Bar + fingerboard
#   * Singing (Voice): Vocal Pitch Lane + Pitch Meter (NO staff)

var _active_tab: String = MusicTheory.INSTRUMENT_PIANO
var _hdr_box: BoxContainer
var _inst_opt: OptionButton
var _responsive_splits: Array[BoxContainer] = []
var _split_side_cols: Array[Dictionary] = [] # [{ctrl: Control, wide_w: float}]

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
var _wind_tone_pill: ToneCoachPill
var _wind_target_midi: int = 62
var _wind_mic_btn: Button
var _wind_mic_on := false
var _wind_info_lbl: Label
var _wind_notes_flow: HFlowContainer

var _trumpet_pane: VBoxContainer
var _trumpet_staff: StaffWidget
var _trumpet_widget: TrumpetValveWidget
var _trumpet_tone_pill: ToneCoachPill
var _trumpet_target_midi: int = 65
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
	tv.add_child(UITheme.make_label("Explore chords, scales, fingerings, and live intonation across all 9 instruments.", 13, UITheme.TEXT_MUTED))

	_inst_opt = OptionButton.new()
	_inst_opt.custom_minimum_size = Vector2(188, 44)
	_inst_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in range(MusicTheory.INSTRUMENT_ORDER.size()):
		var iid: String = str(MusicTheory.INSTRUMENT_ORDER[i])
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		_inst_opt.add_item("Instrument: %s" % str(info["name"]), i)
	UITheme.style_option_button(_inst_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_inst_opt.item_selected.connect(func(idx: int):
		var chosen_id: String = str(MusicTheory.INSTRUMENT_ORDER[clampi(idx, 0, MusicTheory.INSTRUMENT_ORDER.size() - 1)])
		select_studio_tab(chosen_id)
	)
	_hdr_box.add_child(_inst_opt)

	_build_piano_pane()
	_build_guitar_pane()
	_build_ukulele_pane()
	_build_bowed_pane()
	_build_wind_pane()
	_build_trumpet_pane()
	_build_voice_pane()

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	resized.connect(_update_responsive_layout)
	select_studio_tab(AppState.get_active_instrument())
	_update_responsive_layout()


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _update_responsive_layout() -> void:
	var w := _effective_width()
	if _hdr_box != null:
		_hdr_box.vertical = (w < 600.0)
	var stack_splits := (w < 720.0)
	for sp in _responsive_splits:
		if is_instance_valid(sp):
			sp.vertical = stack_splits
	for entry in _split_side_cols:
		var ctrl: Control = entry["ctrl"]
		if is_instance_valid(ctrl):
			ctrl.custom_minimum_size.x = 0.0 if stack_splits else float(entry["wide_w"])


func _make_studio_card(parent: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	parent.add_child(card)
	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)
	return cv


func _build_piano_pane() -> void:
	_piano_pane = VBoxContainer.new()
	_piano_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_piano_pane.add_theme_constant_override("separation", 10)
	add_child(_piano_pane)

	var cv := _make_studio_card(_piano_pane)

	_piano_info_lbl = UITheme.make_label("2-Octave Piano Studio (C3–C5) — shift octaves to explore C2–C7, or tap a chord below!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_piano_info_lbl)

	var oct_row := HFlowContainer.new()
	oct_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oct_row.add_theme_constant_override("h_separation", 8)
	oct_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(oct_row)

	var oct_lbl := UITheme.make_pill("Range: C3 – C5 (2 Octaves)", UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	var oct_lbl_txt := oct_lbl.get_child(0) as Label

	var oct_down := Button.new()
	oct_down.text = "◀ Lower Octave"
	oct_down.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(oct_down, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	oct_down.pressed.connect(func():
		var ns := maxi(36, _piano_widget.start_midi - 12)
		_piano_widget.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [MusicTheory.midi_to_full_name(ns), MusicTheory.midi_to_full_name(ns + 24)]
	)
	oct_row.add_child(oct_down)
	oct_row.add_child(oct_lbl)

	var oct_up := Button.new()
	oct_up.text = "Higher Octave ▶"
	oct_up.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(oct_up, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	oct_up.pressed.connect(func():
		var ns := mini(72, _piano_widget.start_midi + 12)
		_piano_widget.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [MusicTheory.midi_to_full_name(ns), MusicTheory.midi_to_full_name(ns + 24)]
	)
	oct_row.add_child(oct_up)

	_piano_staff = StaffWidget.new()
	_piano_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_piano_staff.show_notes([60], "grand")
	cv.add_child(_piano_staff)
	_piano_staff.custom_minimum_size = Vector2(0, 148)

	_piano_widget = PianoWidget.new()
	_piano_widget.custom_minimum_size = Vector2(0, 174)
	_piano_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

	cv.add_child(UITheme.make_heading("Piano Chord Library (tap to hear & see keys)", 15, UITheme.TEXT_DARK))
	var chord_flow := HFlowContainer.new()
	chord_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chord_flow.add_theme_constant_override("h_separation", 8)
	chord_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(chord_flow)

	for raw_sym in ["C", "F", "G", "Am", "Dm", "Em", "D", "A"]:
		var sym: String = str(raw_sym)
		var ch: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		var cb := Button.new()
		cb.text = "%s (%s)" % [sym, str(ch["quality"]).capitalize()]
		cb.custom_minimum_size = Vector2(0, 42)
		var is_maj := str(ch["quality"]) == "major"
		UITheme.style_soft_button(cb, UITheme.SKY_TINT if is_maj else Color("#F1ECF7"), UITheme.BLUE_SHADOW if is_maj else UITheme.PURPLE_SHADOW, 14)
		var csym: String = sym
		cb.pressed.connect(func():
			var cdata: Dictionary = MusicTheory.PIANO_CHORDS[csym]
			var midis: Array = cdata["midis"]
			_piano_widget.set_selected(midis)
			_piano_staff.show_notes(midis, "treble")
			AudioEngine.play_chord(midis, 1.5, "piano", 0.03)
			_piano_info_lbl.text = "%s: %s" % [str(cdata["name"]), str(cdata["hint"])]
		)
		chord_flow.add_child(cb)


func _build_guitar_pane() -> void:
	_guitar_pane = VBoxContainer.new()
	_guitar_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guitar_pane.add_theme_constant_override("separation", 10)
	add_child(_guitar_pane)

	var cv := _make_studio_card(_guitar_pane)

	_guitar_info_lbl = UITheme.make_label("Tap any string/fret to pluck, or pick a Guitar Open Chord & hit STRUM!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_guitar_info_lbl)

	# Responsive 2-column layout: Fretboard + Strum on left, Chord Library on right
	var g_split := BoxContainer.new()
	g_split.vertical = false
	g_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_split.add_theme_constant_override("separation", 16)
	cv.add_child(g_split)
	_responsive_splits.append(g_split)

	var g_left := VBoxContainer.new()
	g_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_left.add_theme_constant_override("separation", 10)
	g_split.add_child(g_left)
	_split_side_cols.append({"ctrl": g_left, "wide_w": 320.0})

	_guitar_widget = GuitarFretboardWidget.new()
	_guitar_widget.mode = "free_play"
	_guitar_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guitar_widget.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		_guitar_info_lbl.text = "String %s Fret %d → %s (%s)" % [
			MusicTheory.GUITAR_STRING_NAMES[s_idx], fret,
			MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)
		]
	)
	g_left.add_child(_guitar_widget)
	_guitar_widget.custom_minimum_size = Vector2(0, 260)

	var act_row := HFlowContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.alignment = FlowContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("h_separation", 8)
	act_row.add_theme_constant_override("v_separation", 8)
	g_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM GUITAR!"
	strum_btn.custom_minimum_size = Vector2(160, 46)
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)
	strum_btn.pressed.connect(func(): _guitar_widget.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	clear_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14)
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
	neck_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(neck_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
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

	g_right.add_child(UITheme.make_heading("Guitar Open Chord Library (tap to load & strum)", 16, UITheme.TEXT_DARK))
	var gflow := HFlowContainer.new()
	gflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gflow.add_theme_constant_override("h_separation", 8)
	gflow.add_theme_constant_override("v_separation", 8)
	g_right.add_child(gflow)

	for raw_sym in ["Em", "C", "G", "D", "Am", "E", "A", "Dm", "F"]:
		var sym: String = str(raw_sym)
		var ch: Dictionary = MusicTheory.GUITAR_CHORDS[sym]
		var gb := Button.new()
		gb.text = "%s\n(%s)" % [sym, str(ch["quality"]).capitalize()]
		gb.custom_minimum_size = Vector2(96, 56)
		var is_maj := str(ch["quality"]) == "major"
		UITheme.style_button(gb, UITheme.ORANGE if is_maj else UITheme.TEAL, UITheme.ORANGE_SHADOW if is_maj else UITheme.TEAL_SHADOW, Color.WHITE, 14)
		var gsym: String = sym
		gb.pressed.connect(func():
			_guitar_widget.load_chord_diagram(gsym, false)
			_guitar_widget.strum_current()
			var cdata: Dictionary = MusicTheory.GUITAR_CHORDS[gsym]
			_guitar_info_lbl.text = "%s (%s): %s" % [str(cdata["name"]), gsym, str(cdata["hint"])]
		)
		gflow.add_child(gb)


func _build_ukulele_pane() -> void:
	_ukulele_pane = VBoxContainer.new()
	_ukulele_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ukulele_pane.add_theme_constant_override("separation", 10)
	add_child(_ukulele_pane)

	var cv := _make_studio_card(_ukulele_pane)

	_ukulele_info_lbl = UITheme.make_label("Tap any string/fret to pluck, or pick a Ukulele Chord & hit STRUM!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_ukulele_info_lbl)

	# Responsive 2-column layout: 4-String Koa Fretboard on left, Chord Library on right
	var u_split := BoxContainer.new()
	u_split.vertical = false
	u_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_split.add_theme_constant_override("separation", 16)
	cv.add_child(u_split)
	_responsive_splits.append(u_split)

	var u_left := VBoxContainer.new()
	u_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_left.add_theme_constant_override("separation", 10)
	u_split.add_child(u_left)
	_split_side_cols.append({"ctrl": u_left, "wide_w": 300.0})

	_ukulele_widget = UkuleleFretboardWidget.new()
	_ukulele_widget.mode = "free_play"
	_ukulele_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ukulele_widget.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		_ukulele_info_lbl.text = "String %s Fret %d → %s (%s)" % [
			MusicTheory.UKULELE_STRING_NAMES[s_idx], fret,
			MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)
		]
	)
	u_left.add_child(_ukulele_widget)
	_ukulele_widget.custom_minimum_size = Vector2(0, 260)

	var act_row := HFlowContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.alignment = FlowContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("h_separation", 8)
	act_row.add_theme_constant_override("v_separation", 8)
	u_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM UKULELE!"
	strum_btn.custom_minimum_size = Vector2(164, 46)
	UITheme.style_button(strum_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 15)
	strum_btn.pressed.connect(func(): _ukulele_widget.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	clear_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14)
	clear_btn.pressed.connect(func():
		_ukulele_widget.chord_title = "Open Strings (G C E A)"
		_ukulele_widget.set_fret_window(1, 4)
		_ukulele_widget.clear_frets()
		_ukulele_widget.strum_current()
	)
	act_row.add_child(clear_btn)

	var uneck_btn := Button.new()
	uneck_btn.text = "Frets 5–11"
	uneck_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(uneck_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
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

	u_right.add_child(UITheme.make_heading("Ukulele Chord Library (tap to load & strum)", 16, UITheme.TEXT_DARK))
	var uflow := HFlowContainer.new()
	uflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uflow.add_theme_constant_override("h_separation", 8)
	uflow.add_theme_constant_override("v_separation", 8)
	u_right.add_child(uflow)

	for raw_sym in ["C", "Am", "F", "G", "G7", "Dm", "Em", "A", "D"]:
		var sym: String = str(raw_sym)
		var ch: Dictionary = MusicTheory.UKULELE_CHORDS[sym]
		var ub := Button.new()
		ub.text = "%s\n(%s)" % [sym, str(ch["quality"]).capitalize()]
		ub.custom_minimum_size = Vector2(96, 56)
		var is_maj := str(ch["quality"]) == "major"
		UITheme.style_button(ub, UITheme.TEAL if is_maj else UITheme.BLUE, UITheme.TEAL_SHADOW if is_maj else UITheme.BLUE_SHADOW, Color.WHITE, 14)
		var usym: String = sym
		ub.pressed.connect(func():
			_ukulele_widget.load_chord_diagram(usym, false)
			_ukulele_widget.strum_current()
			var cdata: Dictionary = MusicTheory.UKULELE_CHORDS[usym]
			_ukulele_info_lbl.text = "%s (%s): %s" % [str(cdata["name"]), usym, str(cdata["hint"])]
		)
		uflow.add_child(ub)


func _build_bowed_pane() -> void:
	_bowed_pane = VBoxContainer.new()
	_bowed_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bowed_pane.add_theme_constant_override("separation", 10)
	add_child(_bowed_pane)

	var cv := _make_studio_card(_bowed_pane)

	_bowed_info_lbl = UITheme.make_label("Turn on Live Tuner Mic to check Violin/Cello intonation, or tap any finger tape to hear the reference pitch!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_bowed_info_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	_bowed_mic_btn = Button.new()
	_bowed_mic_btn.text = "Start Live Intonation Mic"
	_bowed_mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_bowed_mic_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	_bowed_mic_btn.pressed.connect(_toggle_bowed_mic)
	ctrl_row.add_child(_bowed_mic_btn)

	var free_tuner_btn := Button.new()
	free_tuner_btn.text = "Chromatic Free Tuner"
	free_tuner_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(free_tuner_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	free_tuner_btn.pressed.connect(func():
		_bowed_meter.set_target_midi(-1, _active_tab)
		_bowed_info_lbl.text = "Chromatic Tuner — play any string or note to see exact cents sharp/flat!"
	)
	ctrl_row.add_child(free_tuner_btn)

	# Variable strings (Violin & Cello): BOTH Staff notation AND sleek 44px THIN pitch bar!
	_bowed_staff = StaffWidget.new()
	_bowed_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bowed_staff.color_notes = AppState.get_color_keys_enabled()
	cv.add_child(_bowed_staff)
	_bowed_staff.custom_minimum_size = Vector2(0, 114)

	_bowed_meter = PitchMeterWidget.new()
	_bowed_meter.tolerance_cents = 20.0
	_bowed_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(_bowed_meter)
	_bowed_meter.set_thin_mode(true)
	_bowed_meter.custom_minimum_size = Vector2(0, 44)

	var mid_row := BoxContainer.new()
	mid_row.vertical = false
	mid_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_row.add_theme_constant_override("separation", 12)
	cv.add_child(mid_row)
	_responsive_splits.append(mid_row)

	_bowed_board = BowedStringWidget.new()
	_bowed_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bowed_board.note_tapped.connect(func(midi: int):
		_bowed_board.set_target_note(midi)
		_bowed_meter.set_target_midi(midi, _active_tab)
		_bowed_staff.show_notes([midi], "bass" if _active_tab == MusicTheory.INSTRUMENT_CELLO else "treble")
		var fp := MusicTheory.bowed_finger_position(_active_tab, midi)
		_bowed_info_lbl.text = "Target: %s — %s" % [MusicTheory.midi_to_full_name(midi), str(fp["label"])]
	)
	mid_row.add_child(_bowed_board)
	_bowed_board.custom_minimum_size = Vector2(0, 200)
	_split_side_cols.append({"ctrl": _bowed_board, "wide_w": 250.0})

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	mid_row.add_child(right_v)
	right_v.add_child(UITheme.make_heading("Open String & Scale Reference Notes", 15, UITheme.TEXT_DARK))

	_bowed_strings_flow = HFlowContainer.new()
	_bowed_strings_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		b.custom_minimum_size = Vector2(0, 42)
		UITheme.style_button(b, col, col_sh, Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(m, 1.3, inst_id, 0.85)
			_bowed_board.set_target_note(m)
			_bowed_meter.set_target_midi(m, inst_id)
			_bowed_staff.show_notes([m], clef)
			_bowed_info_lbl.text = "Tuning target: Open %s (%.1f Hz)" % [MusicTheory.midi_to_full_name(m), MusicTheory.midi_to_freq(float(m))]
		)
		_bowed_strings_flow.add_child(b)

	var sc_btn := Button.new()
	sc_btn.text = "Hear Major Scale"
	sc_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_soft_button(sc_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14)
	sc_btn.pressed.connect(func():
		var root := 62 if inst_id == MusicTheory.INSTRUMENT_VIOLIN else 48
		var sc := MusicTheory.get_scale_midis(root, "major", false)
		_bowed_staff.show_notes(sc, clef)
		AudioEngine.play_melody(sc, 0.42, inst_id, 0.38)
	)
	_bowed_strings_flow.add_child(sc_btn)


func _build_wind_pane() -> void:
	_wind_pane = VBoxContainer.new()
	_wind_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wind_pane.add_theme_constant_override("separation", 10)
	add_child(_wind_pane)

	var cv := _make_studio_card(_wind_pane)

	_wind_info_lbl = UITheme.make_label("Tap any note below to read it on the staff, see Flute / Bamboo Dizi fingerings, and hear the tone!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_wind_info_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	_wind_mic_btn = Button.new()
	_wind_mic_btn.text = "Start Live Note Mic"
	_wind_mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_wind_mic_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_wind_mic_btn.pressed.connect(_toggle_wind_mic)
	ctrl_row.add_child(_wind_mic_btn)

	var hear_sc := Button.new()
	hear_sc.text = "Hear Signature Scale"
	hear_sc.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(hear_sc, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14)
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
	# Calm 1-line ToneCoachPill appears while Live Note Mic is active for live breath/overblow coaching.
	_wind_tone_pill = ToneCoachPill.new()
	_wind_tone_pill.auto_hide_when_good = false
	_wind_tone_pill.visible = false
	_wind_tone_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(_wind_tone_pill)

	_wind_staff = StaffWidget.new()
	_wind_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wind_staff.color_notes = AppState.get_color_keys_enabled()
	cv.add_child(_wind_staff)
	_wind_staff.custom_minimum_size = Vector2(0, 120)

	_wind_widget = WindFingeringWidget.new()
	_wind_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(_wind_widget)
	_wind_widget.custom_minimum_size = Vector2(0, 158)

	_wind_notes_flow = HFlowContainer.new()
	_wind_notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wind_notes_flow.add_theme_constant_override("h_separation", 8)
	_wind_notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(_wind_notes_flow)


func _refresh_wind_pane(inst_id: String) -> void:
	_wind_widget.set_instrument(inst_id)
	var notes := [69, 71, 74, 76, 78, 79, 81, 83, 86] if inst_id == MusicTheory.INSTRUMENT_DIZI else [62, 64, 65, 67, 69, 71, 72, 74, 76, 79, 81, 84]
	_wind_target_midi = int(notes[0])
	_wind_widget.set_target_note(_wind_target_midi)
	_wind_staff.show_notes([_wind_target_midi], "treble")

	for c in _wind_notes_flow.get_children():
		c.queue_free()

	var col := Color("#C28A3A") if inst_id == MusicTheory.INSTRUMENT_DIZI else Color("#5B8FA8")
	var sh := col.darkened(0.22)
	for m in notes:
		var mv: int = int(m)
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(mv)
		b.custom_minimum_size = Vector2(54, 42)
		UITheme.style_button(b, col, sh, Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(mv, 1.0, inst_id, 0.9)
			_wind_target_midi = mv
			_wind_widget.set_target_note(mv)
			_wind_staff.show_notes([mv], "treble")
			_wind_info_lbl.text = "Note: %s (%s) — %.1f Hz" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv), MusicTheory.midi_to_freq(float(mv))]
		)
		_wind_notes_flow.add_child(b)


func _build_trumpet_pane() -> void:
	_trumpet_pane = VBoxContainer.new()
	_trumpet_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trumpet_pane.add_theme_constant_override("separation", 10)
	add_child(_trumpet_pane)

	var cv := _make_studio_card(_trumpet_pane)

	_trumpet_info_lbl = UITheme.make_label("Tap any concert note below to read it on the staff and see exact 3-Valve Bb Trumpet fingerings!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_trumpet_info_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	_trumpet_mic_btn = Button.new()
	_trumpet_mic_btn.text = "Start Live Note Mic"
	_trumpet_mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_trumpet_mic_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	_trumpet_mic_btn.pressed.connect(_toggle_trumpet_mic)
	ctrl_row.add_child(_trumpet_mic_btn)

	var blues_btn := Button.new()
	blues_btn.text = "Hear Blues Scale on Trumpet"
	blues_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(blues_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	blues_btn.pressed.connect(func():
		var sc := MusicTheory.get_world_scale_midis("blues_scale", 60, true)
		_trumpet_staff.show_notes(sc, "treble")
		AudioEngine.play_melody(sc, 0.36, "trumpet", 0.34)
	)
	ctrl_row.add_child(blues_btn)

	# Set-pitch brass studio: Standard Staff notation + 3-Valve diagram (NO pitch bar!)
	# Calm 1-line ToneCoachPill appears while Live Note Mic is active for lip-partial/air coaching.
	_trumpet_tone_pill = ToneCoachPill.new()
	_trumpet_tone_pill.auto_hide_when_good = false
	_trumpet_tone_pill.visible = false
	_trumpet_tone_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(_trumpet_tone_pill)

	_trumpet_staff = StaffWidget.new()
	_trumpet_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trumpet_staff.color_notes = AppState.get_color_keys_enabled()
	_trumpet_staff.show_notes([65], "treble")
	cv.add_child(_trumpet_staff)
	_trumpet_staff.custom_minimum_size = Vector2(0, 120)

	_trumpet_widget = TrumpetValveWidget.new()
	_trumpet_widget.mode = "diagram"
	_trumpet_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trumpet_widget.set_target_note(65, true)
	cv.add_child(_trumpet_widget)
	_trumpet_widget.custom_minimum_size = Vector2(0, 162)

	_trumpet_notes_flow = HFlowContainer.new()
	_trumpet_notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trumpet_notes_flow.add_theme_constant_override("h_separation", 8)
	_trumpet_notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(_trumpet_notes_flow)

	for m in [58, 60, 62, 63, 65, 67, 69, 70, 72, 74, 77]:
		var mv: int = int(m)
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(mv)
		b.custom_minimum_size = Vector2(54, 42)
		UITheme.style_button(b, Color("#D4952A"), Color("#9E6B15"), Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(mv, 0.95, "trumpet", 0.9)
			_trumpet_target_midi = mv
			_trumpet_widget.set_target_note(mv, true)
			_trumpet_staff.show_notes([mv], "treble")
			_trumpet_info_lbl.text = "Concert %s (%s) — %.1f Hz" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv), MusicTheory.midi_to_freq(float(mv))]
		)
		_trumpet_notes_flow.add_child(b)


func _build_voice_pane() -> void:
	_voice_pane = VBoxContainer.new()
	_voice_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_pane.add_theme_constant_override("separation", 10)
	add_child(_voice_pane)

	var cv := _make_studio_card(_voice_pane)

	_voice_target_lbl = UITheme.make_label("Turn on the mic, pick a Solfège target note, and watch both the Pitch Lane and Pitch Meter!", 14, UITheme.TEXT_MUTED)
	cv.add_child(_voice_target_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	_voice_mic_btn = Button.new()
	_voice_mic_btn.text = "Start Live Singing Mic"
	_voice_mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_voice_mic_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	_voice_mic_btn.pressed.connect(_toggle_voice_mic)
	ctrl_row.add_child(_voice_mic_btn)

	var free_btn := Button.new()
	free_btn.text = "Free Tuner Mode"
	free_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(free_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	free_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		_voice_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.6, true)
		_voice_meter.set_target_midi(-1, MusicTheory.INSTRUMENT_VOICE)
		_voice_target_lbl.text = "Free Vocal Tuner — sing any note or try a vocal siren glide up and down!"
	)
	ctrl_row.add_child(free_btn)

	# Singing ONLY: Vocal Pitch Lane + Pitch Meter (NO staff!)
	_voice_lane = VocalPitchLaneWidget.new()
	_voice_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_lane.all_targets_completed.connect(func():
		AudioEngine.play_sfx_correct()
		_voice_target_lbl.text = "AWESOME! You held that note right in tune! Pick another note below!"
	)
	cv.add_child(_voice_lane)
	_voice_lane.custom_minimum_size = Vector2(0, 172)

	_voice_meter = PitchMeterWidget.new()
	_voice_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	_voice_meter.tolerance_cents = 28.0
	_voice_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(_voice_meter)
	_voice_meter.custom_minimum_size = Vector2(0, 126)

	var solf_row := HFlowContainer.new()
	solf_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solf_row.add_theme_constant_override("h_separation", 8)
	solf_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(solf_row)

	var scale_steps := [0, 2, 4, 5, 7, 9, 11, 12]
	var solf_labels := ["Do", "Re", "Mi", "Fa", "Sol", "La", "Ti", "High Do"]
	for i in range(scale_steps.size()):
		var sb := Button.new()
		sb.text = solf_labels[i]
		sb.custom_minimum_size = Vector2(68, 44)
		var step_semi: int = int(scale_steps[i])
		var col := MusicTheory.midi_to_color(60 + step_semi)
		UITheme.style_button(sb, col, col.darkened(0.2), Color.WHITE, 14)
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

	if _inst_opt != null:
		var idx := MusicTheory.INSTRUMENT_ORDER.find(instrument_id)
		if idx >= 0:
			_inst_opt.select(idx)
		var info: Dictionary = MusicTheory.INSTRUMENTS.get(instrument_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])
		UITheme.style_option_button(_inst_opt, info["color"], UITheme.TEXT_DARK, 14)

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

	_update_responsive_layout()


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
	if _wind_tone_pill != null:
		_wind_tone_pill.reset()
		_wind_tone_pill.visible = false
	if _trumpet_mic_btn != null:
		_trumpet_mic_btn.text = "Start Live Note Mic"
	if _trumpet_tone_pill != null:
		_trumpet_tone_pill.reset()
		_trumpet_tone_pill.visible = false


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
		if _wind_tone_pill != null:
			_wind_tone_pill.reset()
			_wind_tone_pill.visible = true
		MicPitchEngine.start_listening()


func _toggle_trumpet_mic() -> void:
	if _trumpet_mic_on:
		stop_all_mics()
	else:
		_trumpet_mic_on = true
		_trumpet_mic_btn.text = "Stop Mic"
		if _trumpet_tone_pill != null:
			_trumpet_tone_pill.reset()
			_trumpet_tone_pill.visible = true
		MicPitchEngine.start_listening()


func _on_pitch_updated(info: Dictionary) -> void:
	if _voice_mic_on and _voice_pane.visible:
		_voice_lane.feed_pitch(info, 0.05)
		_voice_meter.feed_pitch(info)
	elif _bowed_mic_on and _bowed_pane.visible:
		_bowed_meter.feed_pitch(info)
		_bowed_board.feed_live_pitch(info)
	elif _wind_mic_on and _wind_pane.visible:
		if _wind_tone_pill != null:
			_wind_tone_pill.feed_pitch(_active_tab, _wind_target_midi, info)
		if bool(info.get("detected", false)):
			var heard_m := int(round(float(info.get("midi_float", 60.0))))
			_wind_staff.show_notes([heard_m], "treble")
			_wind_info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [str(info.get("full_name", "--")), MusicTheory.midi_to_solfege(heard_m), float(info.get("freq", 0.0))]
	elif _trumpet_mic_on and _trumpet_pane.visible:
		if _trumpet_tone_pill != null:
			_trumpet_tone_pill.feed_pitch(MusicTheory.INSTRUMENT_TRUMPET, _trumpet_target_midi, info)
		if bool(info.get("detected", false)):
			var heard_m := int(round(float(info.get("midi_float", 60.0))))
			_trumpet_staff.show_notes([heard_m], "treble")
			_trumpet_info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [str(info.get("full_name", "--")), MusicTheory.midi_to_solfege(heard_m), float(info.get("freq", 0.0))]
