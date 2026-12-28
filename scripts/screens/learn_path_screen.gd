class_name LearnPathScreen
extends VBoxContainer

# Duolingo-style progressive learning map with 1-tap Instrument Switcher (Piano / Guitar / Singing)
# and quick Daily Pitch Training banner.

signal start_lesson(lesson: Dictionary)
signal start_daily_pitch

var _inst_btns: Dictionary = {}
var _daily_btn: Button
var _daily_desc: Label
var _units_container: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 18)

	# Instrument Picker Card
	var inst_card := PanelContainer.new()
	inst_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	add_child(inst_card)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	inst_card.add_child(iv)
	iv.add_child(UITheme.make_label("Choose Your Instrument Track", 17, UITheme.TEXT_MUTED))

	var inst_row := HBoxContainer.new()
	inst_row.add_theme_constant_override("separation", 8)
	iv.add_child(inst_row)

	for iid in MusicTheory.INSTRUMENT_ORDER:
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		var b := Button.new()
		b.text = info["name"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		var inst_id: String = iid
		b.pressed.connect(func():
			AppState.set_active_instrument(inst_id)
			var sample_midi := 60
			if inst_id == MusicTheory.INSTRUMENT_GUITAR:
				sample_midi = 52
			elif inst_id == MusicTheory.INSTRUMENT_VIOLIN:
				sample_midi = 69
			elif inst_id == MusicTheory.INSTRUMENT_CELLO:
				sample_midi = 48
			AudioEngine.play_note(sample_midi, 0.5, info["timbre"])
			refresh()
		)
		_inst_btns[iid] = b
		inst_row.add_child(b)

	# Daily Pitch Quick-Launch Banner
	var daily_card := PanelContainer.new()
	daily_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#EEF8FF"), UITheme.BLUE, 18, 2, 4))
	add_child(daily_card)

	var dhb := HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 12)
	daily_card.add_child(dhb)

	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 4)
	dhb.add_child(dv)
	dv.add_child(UITheme.make_label("Daily Pitch Training", 20, UITheme.TEXT_DARK))
	_daily_desc = UITheme.make_label("Quick 2-minute ear & mic pitch workout!", 14, UITheme.TEXT_MUTED)
	dv.add_child(_daily_desc)

	_daily_btn = Button.new()
	_daily_btn.text = "PLAY DAILY"
	_daily_btn.custom_minimum_size = Vector2(150, 48)
	UITheme.style_button(_daily_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)
	_daily_btn.pressed.connect(func(): start_daily_pitch.emit())
	dhb.add_child(_daily_btn)

	# Winding Curriculum Units
	_units_container = VBoxContainer.new()
	_units_container.add_theme_constant_override("separation", 22)
	add_child(_units_container)

	refresh()


func refresh() -> void:
	var active_inst := AppState.get_active_instrument()
	for iid in _inst_btns.keys():
		var b: Button = _inst_btns[iid]
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		if iid == active_inst:
			UITheme.style_button(b, info["color"], info["accent"], Color.WHITE, 17)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 16)

	if AppState.is_daily_pitch_done_today():
		_daily_desc.text = "Done for today! Great streak — play a bonus pitch round anytime."
		_daily_btn.text = "BONUS ROUND"
		UITheme.style_button(_daily_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	else:
		_daily_desc.text = "Keep your streak glowing! Mix of ear training & mic pitch matching (+50 XP)."
		_daily_btn.text = "PLAY DAILY"
		UITheme.style_button(_daily_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)

	for c in _units_container.get_children():
		c.queue_free()

	var units := Curriculum.get_units_for_instrument(active_inst)
	var offset_pattern := [0, 1, 2, 1] # Winding left -> center -> right -> center path

	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var ucol: Color = unit["color"]

		# Colorful Unit Banner
		var banner := PanelContainer.new()
		banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(ucol, ucol.darkened(0.18), 18, 2, 4))
		_units_container.add_child(banner)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		banner.add_child(bv)
		bv.add_child(UITheme.make_label(str(unit["title"]), 21, Color.WHITE))
		bv.add_child(UITheme.make_label(str(unit["subtitle"]), 14, Color(1, 1, 1, 0.92)))

		# Winding Lesson Cards
		var lessons: Array = unit["lessons"]
		for l_idx in range(lessons.size()):
			var lesson: Dictionary = lessons[l_idx]
			var stars := AppState.get_lesson_stars(str(lesson["id"]))
			var lane_slot: int = offset_pattern[(u_idx + l_idx) % offset_pattern.size()]

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 0)
			_units_container.add_child(row)

			# Subtle winding offset spacers for Duolingo path feel
			var left_sp := Control.new()
			left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_sp.size_flags_stretch_ratio = 0.08 if lane_slot == 0 else (0.28 if lane_slot == 1 else 0.45)
			row.add_child(left_sp)

			var lcard := PanelContainer.new()
			lcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lcard.size_flags_stretch_ratio = 2.4
			var card_border := UITheme.YELLOW if stars >= 3 else (ucol if stars > 0 else UITheme.BORDER_SOFT)
			lcard.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, card_border, 18, 2, 4))
			row.add_child(lcard)

			var right_sp := Control.new()
			right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			right_sp.size_flags_stretch_ratio = 0.45 if lane_slot == 0 else (0.28 if lane_slot == 1 else 0.08)
			row.add_child(right_sp)

			var lhb := HBoxContainer.new()
			lhb.add_theme_constant_override("separation", 12)
			lcard.add_child(lhb)

			# Circular-style Icon Badge
			var icon_pill := UITheme.make_pill(str(lesson["icon"]), ucol if stars == 0 else UITheme.YELLOW, Color.WHITE, 16)
			icon_pill.custom_minimum_size = Vector2(64, 48)
			icon_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lhb.add_child(icon_pill)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lv.add_theme_constant_override("separation", 3)
			lhb.add_child(lv)

			var star_str := ""
			for s in range(3):
				star_str += "★" if s < stars else "☆"
			var top_line := HBoxContainer.new()
			top_line.add_theme_constant_override("separation", 8)
			lv.add_child(top_line)
			var ltitle := UITheme.make_label(str(lesson["title"]), 18, UITheme.TEXT_DARK)
			ltitle.autowrap_mode = TextServer.AUTOWRAP_OFF
			top_line.add_child(ltitle)
			var lstars := UITheme.make_label(star_str, 16, UITheme.YELLOW_SHADOW if stars > 0 else Color("#CBD5E4"))
			lstars.autowrap_mode = TextServer.AUTOWRAP_OFF
			top_line.add_child(lstars)

			lv.add_child(UITheme.make_label(str(lesson["subtitle"]), 13, UITheme.TEXT_MUTED))

			var play_btn := Button.new()
			play_btn.text = "REPLAY" if stars > 0 else "START"
			play_btn.custom_minimum_size = Vector2(104, 46)
			play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if stars > 0:
				UITheme.style_outline_button(play_btn, ucol, ucol.darkened(0.15), 15)
			else:
				UITheme.style_button(play_btn, ucol, ucol.darkened(0.2), Color.WHITE, 15)
			var lesson_copy := lesson.duplicate(true)
			play_btn.pressed.connect(func(): start_lesson.emit(lesson_copy))
			lhb.add_child(play_btn)
