class_name PracticeStudioScreen
extends VBoxContainer

# Instrument-Specific Free-Play Practice Studio!
# - Piano Mode: Interactive Piano + Chord Library buttons + Live Musical Staff
# - Guitar Mode: Interactive 6-String Fretboard + Guitar Open Chord Diagrams + Strum!
# - Singing Mode: Live Vocal Pitch Lane + Mic Toggle + Solfege Reference Tones!

var _active_tab: String = MusicTheory.INSTRUMENT_PIANO
var _tab_btns: Dictionary = {}

var _piano_pane: VBoxContainer
var _piano_widget: PianoWidget
var _piano_staff: StaffWidget
var _piano_info_lbl: Label

var _guitar_pane: VBoxContainer
var _guitar_widget: GuitarFretboardWidget
var _guitar_info_lbl: Label

var _voice_pane: VBoxContainer
var _voice_lane: VocalPitchLaneWidget
var _voice_mic_btn: Button
var _voice_mic_on := false
var _voice_target_lbl: Label


func _ready() -> void:
	add_theme_constant_override("separation", 14)

	var title := UITheme.make_label("Instrument Practice Studio", 25, UITheme.TEXT_DARK)
	add_child(title)
	add_child(UITheme.make_label("Explore chords, hear real sounds, or warm up your singing voice anytime!", 15, UITheme.TEXT_MUTED))

	# Instrument tab bar
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	add_child(tabs)
	for iid in [MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_VOICE]:
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		var b := Button.new()
		b.text = info["name"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(func(): select_studio_tab(iid))
		_tab_btns[iid] = b
		tabs.add_child(b)

	_build_piano_pane()
	_build_guitar_pane()
	_build_voice_pane()

	MicPitchEngine.pitch_updated.connect(_on_pitch_updated)
	select_studio_tab(AppState.get_active_instrument())


func _build_piano_pane() -> void:
	_piano_pane = VBoxContainer.new()
	_piano_pane.add_theme_constant_override("separation", 12)
	add_child(_piano_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_piano_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_piano_info_lbl = UITheme.make_label("Tap keys (or press A-S-D-F-G-H-J-K) — or tap a chord below to light up its keys!", 15, UITheme.TEXT_MUTED)
	cv.add_child(_piano_info_lbl)

	_piano_staff = StaffWidget.new()
	_piano_staff.custom_minimum_size = Vector2(260, 102)
	_piano_staff.show_notes([60], "treble")
	cv.add_child(_piano_staff)

	_piano_widget = PianoWidget.new()
	_piano_widget.custom_minimum_size = Vector2(320, 134)
	_piano_widget.keyboard_input_enabled = true
	_piano_widget.note_pressed.connect(func(midi: int):
		_piano_widget.selected_midis.clear()
		_piano_staff.show_notes([midi], "treble")
		_piano_info_lbl.text = "Note: %s (%s) — %.1f Hz" % [
			MusicTheory.midi_to_full_name(midi),
			MusicTheory.midi_to_solfege(midi),
			MusicTheory.midi_to_freq(float(midi)),
		]
	)
	cv.add_child(_piano_widget)

	cv.add_child(UITheme.make_label("Piano Chord Library (tap to hear & see keys):", 16, UITheme.TEXT_DARK))
	var chord_flow := HFlowContainer.new()
	chord_flow.add_theme_constant_override("h_separation", 8)
	chord_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(chord_flow)

	for sym in ["C", "F", "G", "Am", "Dm", "Em", "D", "A"]:
		var ch: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		var cb := Button.new()
		cb.text = "%s (%s)" % [sym, ch["quality"].capitalize()]
		UITheme.style_button(cb, UITheme.BLUE if ch["quality"] == "major" else UITheme.PURPLE, UITheme.BLUE_SHADOW if ch["quality"] == "major" else UITheme.PURPLE_SHADOW, Color.WHITE, 15)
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
	_guitar_pane.add_theme_constant_override("separation", 12)
	add_child(_guitar_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_guitar_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_guitar_info_lbl = UITheme.make_label("Tap any string/fret to pluck, or pick a Guitar Open Chord below & hit STRUM!", 15, UITheme.TEXT_MUTED)
	cv.add_child(_guitar_info_lbl)

	_guitar_widget = GuitarFretboardWidget.new()
	_guitar_widget.mode = "free_play"
	_guitar_widget.custom_minimum_size = Vector2(280, 245)
	_guitar_widget.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		_guitar_info_lbl.text = "String %s Fret %d -> %s (%s)" % [
			MusicTheory.GUITAR_STRING_NAMES[s_idx], fret,
			MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)
		]
	)
	cv.add_child(_guitar_widget)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 12)
	cv.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM GUITAR!"
	strum_btn.custom_minimum_size = Vector2(180, 48)
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 17)
	strum_btn.pressed.connect(func(): _guitar_widget.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open Strings"
	UITheme.style_outline_button(clear_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)
	clear_btn.pressed.connect(func():
		_guitar_widget.chord_title = "Open Strings (E A D G B e)"
		_guitar_widget.locked_muted.clear()
		_guitar_widget.clear_frets()
		_guitar_widget.strum_current()
	)
	act_row.add_child(clear_btn)

	cv.add_child(UITheme.make_label("Guitar Chord Diagrams (tap to load & strum):", 16, UITheme.TEXT_DARK))
	var gflow := HFlowContainer.new()
	gflow.add_theme_constant_override("h_separation", 8)
	gflow.add_theme_constant_override("v_separation", 8)
	cv.add_child(gflow)

	for sym in ["Em", "C", "G", "D", "Am", "E", "A", "Dm", "F"]:
		var ch: Dictionary = MusicTheory.GUITAR_CHORDS[sym]
		var gb := Button.new()
		gb.text = "%s" % sym
		gb.custom_minimum_size = Vector2(68, 44)
		UITheme.style_button(gb, UITheme.ORANGE if ch["quality"] == "major" else UITheme.TEAL, UITheme.ORANGE_SHADOW if ch["quality"] == "major" else UITheme.TEAL_SHADOW, Color.WHITE, 16)
		var gsym: String = sym
		gb.pressed.connect(func():
			_guitar_widget.load_chord_diagram(gsym, false)
			_guitar_widget.strum_current()
			var cdata: Dictionary = MusicTheory.GUITAR_CHORDS[gsym]
			_guitar_info_lbl.text = "%s (%s): %s" % [cdata["name"], gsym, cdata["hint"]]
		)
		gflow.add_child(gb)


func _build_voice_pane() -> void:
	_voice_pane = VBoxContainer.new()
	_voice_pane.add_theme_constant_override("separation", 12)
	add_child(_voice_pane)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_voice_pane.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_voice_target_lbl = UITheme.make_label("Turn on the mic, pick a Solfège target note, and try holding the pitch bubble inside the bar!", 15, UITheme.TEXT_MUTED)
	cv.add_child(_voice_target_lbl)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	cv.add_child(ctrl_row)

	_voice_mic_btn = Button.new()
	_voice_mic_btn.text = "Start Live Singing Mic"
	UITheme.style_button(_voice_mic_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 16)
	_voice_mic_btn.pressed.connect(_toggle_voice_mic)
	ctrl_row.add_child(_voice_mic_btn)

	var free_btn := Button.new()
	free_btn.text = "Free Tuner Mode"
	UITheme.style_outline_button(free_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 15)
	free_btn.pressed.connect(func():
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		_voice_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.6, true)
		_voice_target_lbl.text = "Free Vocal Tuner — sing any note or try a vocal siren glide up and down!"
	)
	ctrl_row.add_child(free_btn)

	_voice_lane = VocalPitchLaneWidget.new()
	_voice_lane.custom_minimum_size = Vector2(320, 230)
	_voice_lane.all_targets_completed.connect(func():
		AudioEngine.play_sfx_correct()
		_voice_target_lbl.text = "AWESOME! You held that note right in tune! Pick another note below!"
	)
	cv.add_child(_voice_lane)

	cv.add_child(UITheme.make_label("Pick a Target Singing Note (plays voice reference tone):", 16, UITheme.TEXT_DARK))
	var solf_row := HFlowContainer.new()
	solf_row.add_theme_constant_override("h_separation", 8)
	solf_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(solf_row)

	var scale_steps := [0, 2, 4, 5, 7, 9, 11, 12]
	var solf_labels := ["Do", "Re", "Mi", "Fa", "Sol", "La", "Ti", "High Do"]
	for i in range(scale_steps.size()):
		var sb := Button.new()
		sb.text = solf_labels[i]
		sb.custom_minimum_size = Vector2(74, 44)
		var step_semi: int = scale_steps[i]
		var col := MusicTheory.midi_to_color(60 + step_semi)
		UITheme.style_button(sb, col, col.darkened(0.2), Color.WHITE, 16)
		sb.pressed.connect(func():
			var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
			var target_m := int(vr["home_midi"]) + step_semi
			AudioEngine.play_note(target_m, 1.1, "voice", 0.85)
			_voice_lane.configure_targets([target_m], 0.8, false)
			_voice_target_lbl.text = "Target: %s (%s) — sing and hold the glowing bar!" % [
				MusicTheory.midi_to_full_name(target_m), MusicTheory.midi_to_solfege(target_m)
			]
		)
		solf_row.add_child(sb)


func select_studio_tab(instrument_id: String) -> void:
	_active_tab = instrument_id
	if instrument_id != MusicTheory.INSTRUMENT_VOICE:
		stop_voice_mic()

	_piano_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_PIANO)
	_guitar_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_GUITAR)
	_voice_pane.visible = (instrument_id == MusicTheory.INSTRUMENT_VOICE)

	_piano_widget.color_keys = AppState.get_color_keys_enabled()
	_piano_staff.color_notes = AppState.get_color_keys_enabled()
	_piano_widget.queue_redraw()
	_piano_staff.queue_redraw()

	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		_voice_lane.configure_targets([int(vr["home_midi"])], 0.8, false)

	for iid in _tab_btns.keys():
		var btn: Button = _tab_btns[iid]
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		if iid == instrument_id:
			UITheme.style_button(btn, info["color"], info["accent"], Color.WHITE, 17)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 16)


func stop_voice_mic() -> void:
	if _voice_mic_on:
		_voice_mic_on = false
		MicPitchEngine.stop_listening()
		_voice_mic_btn.text = "Start Live Singing Mic"


func _toggle_voice_mic() -> void:
	if _voice_mic_on:
		stop_voice_mic()
	else:
		_voice_mic_on = true
		_voice_mic_btn.text = "Stop Mic"
		MicPitchEngine.start_listening()


func _on_pitch_updated(info: Dictionary) -> void:
	if _voice_mic_on and _voice_pane.visible:
		_voice_lane.feed_pitch(info, 0.05)
