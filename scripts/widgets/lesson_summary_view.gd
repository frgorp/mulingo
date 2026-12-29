class_name LessonSummaryView
extends PanelContainer

# Extracted end-of-lesson celebration & progression summary overlay for LessonSessionScreen.
# Renders companion celebration, star rating, XP/Gems/Accuracy/Streak pills,
# Level & Daily Goal progress meters, newly unlocked badges, and Next Lesson / Back CTAs.

signal next_lesson_requested(next_lesson: Dictionary)
signal back_to_path_requested

var _summary_card: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var sum_bg := StyleBoxFlat.new()
	sum_bg.bg_color = UITheme.BG_MAIN
	sum_bg.set_content_margin_all(0)
	add_theme_stylebox_override("panel", sum_bg)


func get_summary_card() -> PanelContainer:
	return _summary_card


func update_responsive_width(vp_w: float) -> void:
	if _summary_card != null and is_instance_valid(_summary_card):
		var pad: float = 36.0 if vp_w < 560.0 else 40.0
		_summary_card.custom_minimum_size = Vector2(minf(maxf(280.0, vp_w - pad), 540.0), 0)


func show_summary(params: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	_summary_card = null

	var outcome: Dictionary = params.get("outcome", {}) as Dictionary
	var accuracy: float = float(params.get("accuracy", 1.0))
	var total_xp: int = int(params.get("total_xp", 35))
	var base_gems: int = int(params.get("base_gems", 15))
	var session_title: String = str(params.get("session_title", "Lesson"))
	var session_id: String = str(params.get("session_id", ""))
	var instrument_id: String = str(params.get("instrument_id", MusicTheory.INSTRUMENT_PIANO))
	var is_daily_pitch: bool = bool(params.get("is_daily_pitch", false))
	var vp_w: float = float(params.get("viewport_width", params.get("vp_w", 1280.0)))

	var is_mob: bool = vp_w < UITheme.BREAKPOINT_MOBILE
	var small_mob: bool = vp_w < 560.0

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var outer_mg := MarginContainer.new()
	outer_mg.add_theme_constant_override("margin_left", 10 if small_mob else 12)
	outer_mg.add_theme_constant_override("margin_right", 10 if small_mob else 12)
	outer_mg.add_theme_constant_override("margin_top", 12 if small_mob else 18)
	outer_mg.add_theme_constant_override("margin_bottom", 14 if small_mob else 18)
	center.add_child(outer_mg)

	_summary_card = PanelContainer.new()
	var card_pad_w: float = 36.0 if small_mob else 40.0
	_summary_card.custom_minimum_size = Vector2(minf(maxf(280.0, vp_w - card_pad_w), 540.0), 0)
	var csb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.YELLOW, 24, true)
	csb.set_border_width_all(2)
	csb.border_width_bottom = 4
	csb.content_margin_left = 14 if small_mob else (16 if is_mob else 26)
	csb.content_margin_right = 14 if small_mob else (16 if is_mob else 26)
	csb.content_margin_top = 16 if small_mob else 20
	csb.content_margin_bottom = 18 if small_mob else 22
	_summary_card.add_theme_stylebox_override("panel", csb)
	outer_mg.add_child(_summary_card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10 if small_mob else 12)
	_summary_card.add_child(v)

	var m := MascotWidget.new()
	m.custom_minimum_size = Vector2(74, 74) if small_mob else (Vector2(86, 86) if is_mob else Vector2(104, 104))
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.set_character(AppState.get_companion_id())
	m.set_mood("excited")
	v.add_child(m)

	v.add_child(UITheme.make_heading("Lesson Complete!", 24 if small_mob else (26 if is_mob else 30), UITheme.GREEN_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.make_label(session_title, 16, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var stars: int = int(outcome.get("stars", 1))
	var stars_str: String = ""
	for i in range(3):
		stars_str += "★ " if i < stars else "☆ "
	v.add_child(UITheme.make_label(stars_str.strip_edges(), 32 if small_mob else 36, UITheme.YELLOW_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))

	# Reward pills in HFlowContainer (never overflows mobile!)
	var pills := HFlowContainer.new()
	pills.alignment = FlowContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("h_separation", 8)
	pills.add_theme_constant_override("v_separation", 8)
	v.add_child(pills)
	var pill_fs: int = 16
	pills.add_child(UITheme.make_pill("+%d XP" % total_xp, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, pill_fs))
	pills.add_child(UITheme.make_pill("+%d Gems" % base_gems, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, pill_fs))
	pills.add_child(UITheme.make_pill("%d%% Acc" % int(round(accuracy * 100.0)), UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, pill_fs))
	pills.add_child(UITheme.make_pill("%d-Day Streak" % int(outcome.get("streak", 1)), Color("#FDF0E6"), UITheme.ORANGE_SHADOW, pill_fs))

	# Progression Meters Box: Level Progress + Daily Goal Progress
	var prog_box := PanelContainer.new()
	var psb := UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 16, false)
	psb.content_margin_left = 12 if small_mob else 14
	psb.content_margin_right = 12 if small_mob else 14
	psb.content_margin_top = 10 if small_mob else 12
	psb.content_margin_bottom = 10 if small_mob else 12
	prog_box.add_theme_stylebox_override("panel", psb)
	v.add_child(prog_box)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8 if small_mob else 10)
	prog_box.add_child(pv)

	# Level Progress Bar
	var lvl_info: Dictionary = AppState.get_level_info()
	var leveled_up: bool = bool(outcome.get("leveled_up", false))
	var lvl_hdr := HBoxContainer.new()
	lvl_hdr.add_theme_constant_override("separation", 6)
	pv.add_child(lvl_hdr)
	var lvl_ic := NavIconWidget.new()
	lvl_ic.set_icon("xp", UITheme.YELLOW_SHADOW, 18.0)
	lvl_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_hdr.add_child(lvl_ic)
	var lvl_lbl := UITheme.make_label("Level %d" % int(lvl_info.get("level", 1)), 16, UITheme.TEXT_DARK)
	lvl_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	lvl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_hdr.add_child(lvl_lbl)
	if leveled_up and not is_mob:
		lvl_hdr.add_child(UITheme.make_pill("LEVEL UP!", UITheme.YELLOW, UITheme.TEXT_DARK, 12))
	var lvl_xp_lbl := UITheme.make_label("%d / %d XP" % [int(lvl_info.get("xp_in_level", 0)), int(lvl_info.get("xp_for_next", 100))], 15, UITheme.TEXT_MUTED)
	lvl_xp_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	lvl_xp_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lvl_hdr.add_child(lvl_xp_lbl)
	if leveled_up and is_mob:
		var lu_pill := UITheme.make_pill("LEVEL UP!", UITheme.YELLOW, UITheme.TEXT_DARK, 13)
		lu_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pv.add_child(lu_pill)

	var lvl_bar := ProgressBar.new()
	lvl_bar.max_value = float(maxi(1, int(lvl_info.get("xp_for_next", 100))))
	lvl_bar.value = float(int(lvl_info.get("xp_in_level", 0)))
	lvl_bar.show_percentage = false
	lvl_bar.custom_minimum_size = Vector2(0, 14)
	UITheme.style_progress_bar(lvl_bar, UITheme.YELLOW if leveled_up else UITheme.BLUE)
	pv.add_child(lvl_bar)

	# Daily Goal Progress Bar
	var today_xp: int = int(outcome.get("today_xp", AppState.get_today_xp()))
	var goal_xp: int = maxi(1, int(outcome.get("daily_xp_goal", AppState.get_daily_xp_goal())))
	var goal_reached: bool = bool(outcome.get("daily_goal_reached", today_xp >= goal_xp))
	var goal_hdr := HBoxContainer.new()
	goal_hdr.add_theme_constant_override("separation", 6)
	pv.add_child(goal_hdr)
	var g_ic := NavIconWidget.new()
	g_ic.set_icon("check" if goal_reached else "practice", UITheme.GREEN if goal_reached else UITheme.ORANGE, 18.0)
	g_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_hdr.add_child(g_ic)
	var g_lbl := UITheme.make_label("Daily Goal", 16, UITheme.TEXT_DARK)
	g_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	g_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_hdr.add_child(g_lbl)
	if goal_reached and not is_mob:
		goal_hdr.add_child(UITheme.make_pill("Daily Goal Complete!", UITheme.GREEN, Color.WHITE, 12))
	var g_val := UITheme.make_label("%d / %d XP" % [today_xp, goal_xp], 15, UITheme.GREEN_SHADOW if goal_reached else UITheme.TEXT_MUTED)
	g_val.add_theme_font_override("font", UITheme.get_body_bold_font())
	g_val.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_hdr.add_child(g_val)
	if goal_reached and is_mob:
		var gm_pill := UITheme.make_pill("Daily Goal Complete!", UITheme.GREEN, Color.WHITE, 13)
		gm_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pv.add_child(gm_pill)

	var goal_bar := ProgressBar.new()
	goal_bar.max_value = float(goal_xp)
	goal_bar.value = float(mini(today_xp, goal_xp))
	goal_bar.show_percentage = false
	goal_bar.custom_minimum_size = Vector2(0, 14)
	UITheme.style_progress_bar(goal_bar, UITheme.GREEN if goal_reached else UITheme.ORANGE)
	pv.add_child(goal_bar)

	# Newly Unlocked Badges (supports dynamic modular InstrumentModule badges too!)
	var new_badges: Array = outcome.get("new_badges", []) as Array
	if not new_badges.is_empty():
		var badge_catalog: Dictionary = AppState.get_badge_catalog()
		var badge_card := PanelContainer.new()
		var bsb := UITheme.make_card_style(UITheme.GOLD_TINT, UITheme.YELLOW.lerp(UITheme.BORDER_HAIRLINE, 0.4), 14, false)
		bsb.content_margin_left = 12
		bsb.content_margin_right = 12
		bsb.content_margin_top = 10
		bsb.content_margin_bottom = 10
		badge_card.add_theme_stylebox_override("panel", bsb)
		v.add_child(badge_card)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 6)
		badge_card.add_child(bv)

		var bh := HBoxContainer.new()
		bh.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_theme_constant_override("separation", 6)
		bv.add_child(bh)
		var tic := NavIconWidget.new()
		tic.set_icon("progress", UITheme.YELLOW_SHADOW, 18.0)
		tic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(tic)
		var trophy_hdr := UITheme.make_heading("New Trophy Unlocked!", 15, UITheme.YELLOW_SHADOW)
		trophy_hdr.autowrap_mode = TextServer.AUTOWRAP_OFF
		trophy_hdr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(trophy_hdr)

		var bflow := HFlowContainer.new()
		bflow.alignment = FlowContainer.ALIGNMENT_CENTER
		bflow.add_theme_constant_override("h_separation", 6)
		bflow.add_theme_constant_override("v_separation", 6)
		bv.add_child(bflow)
		for raw_bid in new_badges:
			var bid: String = str(raw_bid)
			if badge_catalog.has(bid):
				var binfo: Dictionary = badge_catalog[bid] as Dictionary
				bflow.add_child(UITheme.make_pill(str(binfo.get("title", bid)), binfo.get("color", UITheme.YELLOW) as Color, Color.WHITE, 12))

	# Action Buttons: NEXT LESSON -> (if following lesson exists) + Back to Path
	var next_lesson: Dictionary = {}
	if not is_daily_pitch:
		next_lesson = AppState.get_following_lesson(session_id, instrument_id)

	var actions_v := VBoxContainer.new()
	actions_v.add_theme_constant_override("separation", 8 if small_mob else 10)
	v.add_child(actions_v)

	if not next_lesson.is_empty():
		var next_btn := Button.new()
		next_btn.text = "NEXT LESSON →  %s" % str(next_lesson.get("title", "Continue"))
		next_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_btn.custom_minimum_size = Vector2(0, 56)
		next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(next_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17, 16)
		var next_copy: Dictionary = next_lesson.duplicate(true)
		next_btn.pressed.connect(func(): next_lesson_requested.emit(next_copy))
		actions_v.add_child(next_btn)

		var back_btn := Button.new()
		back_btn.text = "Done"
		back_btn.custom_minimum_size = Vector2(0, 48)
		back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_outline_button(back_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 16)
		back_btn.pressed.connect(func():
			visible = false
			back_to_path_requested.emit()
		)
		actions_v.add_child(back_btn)
	else:
		var done_btn := Button.new()
		done_btn.text = "Done"
		done_btn.custom_minimum_size = Vector2(0, 56 if small_mob else 52)
		done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(done_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17, 16)
		done_btn.pressed.connect(func():
			visible = false
			back_to_path_requested.emit()
		)
		actions_v.add_child(done_btn)

	visible = true
