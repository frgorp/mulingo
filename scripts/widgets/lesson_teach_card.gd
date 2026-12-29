class_name LessonTeachCard
extends VBoxContainer

# Extracted Teach-First micro-card shown before introducing a new concept in LessonSessionScreen.
# Introduces the concept visually (StaffWidget or vocal note guide) + aurally (Hear Example)
# before asking the learner to perform the exercise.

signal dismissed

var _action_box: BoxContainer
var _staff: StaffWidget
var _tc_clef: String = "treble"
var _tc_midis: Array = []
var _tc_timbre: String = "piano"
var _title_lbl: Label
var _body_lbl: Label
var _hear_btn: Button
var _go_btn: Button


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)


func configure(
	tc: Dictionary,
	ex: Dictionary,
	color_staff: bool,
	is_mobile: bool,
	eff_width: float
) -> void:
	for c in get_children():
		c.queue_free()
	_staff = null
	_action_box = null
	_title_lbl = null
	_body_lbl = null
	_hear_btn = null
	_go_btn = null

	var small_mob: bool = (eff_width < 560.0)
	add_theme_constant_override("separation", 10 if small_mob else 12)

	var tc_title: String = str(tc.get("title", "Quick Lesson"))
	var tc_body: String = str(tc.get("body", ""))
	_tc_clef = str(tc.get("clef", "treble"))
	var tc_key: String = str(tc.get("key_signature", "C"))
	var tc_time: String = str(tc.get("time_signature", ""))
	var tc_rhythm: String = str(tc.get("rhythm_symbol", ""))
	_tc_timbre = str(tc.get("timbre", ex.get("timbre", "piano")))
	var raw_midis: Variant = tc.get("midis", [])
	_tc_midis = (raw_midis as Array).duplicate() if raw_midis is Array else []
	var ks_entry: Dictionary = MusicTheory.KEY_SIGNATURES.get(tc_key, {}) as Dictionary
	var tc_flats: bool = bool(ks_entry.get("prefer_flats", false))

	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 8)
	pills.add_theme_constant_override("v_separation", 6)
	add_child(pills)

	pills.add_child(UITheme.make_pill("LEARN FIRST", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13))
	if tc_key != "C" and MusicTheory.KEY_SIGNATURES.has(tc_key):
		var k_label: String = str((MusicTheory.KEY_SIGNATURES[tc_key] as Dictionary).get("label", tc_key))
		pills.add_child(UITheme.make_pill("Key: %s" % k_label, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13))
	if not tc_time.is_empty():
		pills.add_child(UITheme.make_pill("%s Time" % tc_time, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13))

	_title_lbl = UITheme.make_heading(tc_title, 21 if (small_mob or is_mobile) else 23, UITheme.TEXT_DARK)
	add_child(_title_lbl)

	if not tc_body.is_empty():
		_body_lbl = UITheme.make_label(tc_body, 16, UITheme.TEXT_MUTED)
		add_child(_body_lbl)

	# Respect 3-tier notation policy: Singing (Voice) NEVER shows a sheet music staff —
	# show a warm vocal note-journey strip instead!
	var is_voice_only_card: bool = (
		(_tc_timbre == "voice"
			or str(ex.get("type", "")).begins_with("mic_")
			or MusicTheory.get_notation_mode(AppState.get_active_instrument()) == MusicTheory.NOTATION_PITCH_BAR_ONLY)
		and tc_rhythm.is_empty()
	)
	if is_voice_only_card:
		var vocal_card := PanelContainer.new()
		vocal_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vsb := UITheme.make_card_style(Color("#F9EEF2"), UITheme.ROSE.lerp(UITheme.BORDER_HAIRLINE, 0.45), 14, false)
		vsb.content_margin_left = 12
		vsb.content_margin_right = 12
		vsb.content_margin_top = 10
		vsb.content_margin_bottom = 10
		vocal_card.add_theme_stylebox_override("panel", vsb)
		add_child(vocal_card)

		var vv := VBoxContainer.new()
		vv.add_theme_constant_override("separation", 6)
		vocal_card.add_child(vv)

		if not _tc_midis.is_empty():
			var note_flow := HFlowContainer.new()
			note_flow.alignment = FlowContainer.ALIGNMENT_CENTER
			note_flow.add_theme_constant_override("h_separation", 6)
			note_flow.add_theme_constant_override("v_separation", 6)
			vv.add_child(note_flow)
			for i in range(_tc_midis.size()):
				var mv: int = int(_tc_midis[i])
				var pill_txt: String = "%s (%s)" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv)]
				note_flow.add_child(UITheme.make_pill(pill_txt, UITheme.BG_SURFACE, UITheme.ROSE_SHADOW, 14))
				if i < _tc_midis.size() - 1:
					var arr := UITheme.make_label("→", 15, UITheme.ROSE_SHADOW)
					arr.add_theme_font_override("font", UITheme.get_body_bold_font())
					arr.autowrap_mode = TextServer.AUTOWRAP_OFF
					note_flow.add_child(arr)
		else:
			vv.add_child(UITheme.make_label(
				"Relax your shoulders, take a low gentle belly breath, and let your voice glide smoothly!",
				15,
				UITheme.ROSE_SHADOW,
				HORIZONTAL_ALIGNMENT_CENTER
			))
	else:
		_staff = StaffWidget.new()
		_staff.color_notes = color_staff
		if not tc_rhythm.is_empty():
			_staff.show_rhythm_symbol(tc_rhythm)
		else:
			_staff.show_phrase(_tc_midis, [], _tc_clef, tc_key, tc_time, tc_flats)
		add_child(_staff)
		_staff.custom_minimum_size = Vector2(220, 178 if _tc_clef == "grand" else (136 if small_mob else (146 if is_mobile else 166)))
		_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_action_box = BoxContainer.new()
	_action_box.vertical = small_mob
	_action_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_box.add_theme_constant_override("separation", 10 if small_mob else 12)
	add_child(_action_box)

	_hear_btn = Button.new()
	_hear_btn.text = "Hear Example"
	_hear_btn.custom_minimum_size = Vector2(0 if small_mob else 176, 50)
	_hear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_hear_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 16, 14)
	_hear_btn.pressed.connect(play_example)
	_action_box.add_child(_hear_btn)

	_go_btn = Button.new()
	_go_btn.text = "Got It — Let's Practice →"
	_go_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_go_btn.custom_minimum_size = Vector2(0 if small_mob else 264, 56 if small_mob else 54)
	_go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_go_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17, 16)
	_go_btn.pressed.connect(func(): dismissed.emit())
	_action_box.add_child(_go_btn)


func play_example() -> void:
	AudioEngine.stop_all()
	if not _tc_midis.is_empty():
		AudioEngine.play_melody(_tc_midis, 0.46, _tc_timbre, 0.42)
	else:
		AudioEngine.play_note(60, 0.8, _tc_timbre)


func set_responsive_width(eff_width: float) -> void:
	var small_mob: bool = (eff_width < 560.0)
	var is_mob: bool = (eff_width < UITheme.BREAKPOINT_MOBILE)
	add_theme_constant_override("separation", 10 if small_mob else 12)
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 21 if (small_mob or is_mob) else 23)
	if _body_lbl != null:
		_body_lbl.add_theme_font_size_override("font_size", 16)
	if _staff != null:
		_staff.custom_minimum_size = Vector2(220, 178 if _tc_clef == "grand" else (142 if small_mob else (150 if is_mob else 166)))
	if _action_box != null:
		_action_box.vertical = small_mob
		_action_box.add_theme_constant_override("separation", 10 if small_mob else 12)
	if _hear_btn != null:
		_hear_btn.custom_minimum_size = Vector2(0 if small_mob else 176, 50)
		_hear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_CENTER
	if _go_btn != null:
		_go_btn.custom_minimum_size = Vector2(0 if small_mob else 264, 56 if small_mob else 54)
		_go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_CENTER
