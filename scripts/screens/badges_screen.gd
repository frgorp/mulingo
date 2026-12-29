class_name BadgesScreen
extends VBoxContainer

# Redesigned "Progress & Trophies" Hub:
#  - Card 1: Musician Overview (AvatarBadgeWidget, Level XP bar, Daily Goal bar, Profiles & Settings CTA)
#  - Card 2: 7-Day Practice Rhythm Strip + Crisp Vector Stat Tiles
#  - Card 2b: Memory Strength & Smart Review (SRS decayed strengths, Strong/Fading/Due pills, review CTA)
#  - Card 3: Instrument Mastery Breakdown (responsive 3/2/1-col grid with rank pills & Continue buttons)
#  - Card 4: Responsive Trophy Shelf Grid (unlocked cards first on warm cream, calm borderless locked cards)

signal open_profile_requested
signal practice_instrument_requested(instrument_id: String)
signal smart_review_requested

const MEMORY_MAX_ROWS := 6
const MEMORY_STRONG_MIN := 0.75
const MEMORY_FADING_MIN := 0.45
const MEMORY_ROSE_TINT := Color("#F9EEF2")

var _overview_top_box: BoxContainer
var _avatar_badge: AvatarBadgeWidget
var _player_name_lbl: Label
var _player_sub_lbl: Label
var _bars_box: BoxContainer
var _level_val_lbl: Label
var _level_bar: ProgressBar
var _goal_icon: NavIconWidget
var _goal_val_lbl: Label
var _goal_bar: ProgressBar

var _streak_pill: PanelContainer
var _streak_pill_lbl: Label
var _days_row: HBoxContainer
var _day_short_lbls: Array[Dictionary] = [] # [{lbl, short}]
var _stats_grid: GridContainer

var _mastery_grid: GridContainer
var _mastery_item_count: int = 1

var _memory_sub_lbl: Label
var _memory_pills_flow: HFlowContainer
var _memory_strong_lbl: Label
var _memory_fading_lbl: Label
var _memory_due_pill: PanelContainer
var _memory_due_lbl: Label
var _memory_empty_lbl: Label
var _memory_grid: GridContainer
var _memory_item_count: int = 0
var _memory_cta_btn: Button
var _memory_summary: Dictionary = {"total": 0, "strong": 0, "fading": 0, "due": 0}

var _trophy_count_pill: PanelContainer
var _trophy_count_lbl: Label
var _badges_grid: GridContainer


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_build_overview_card()
	_build_rhythm_and_stats_card()
	_build_memory_card()
	_build_mastery_card()
	_build_trophy_shelf_card()

	resized.connect(_update_responsive_layout)
	refresh()


func _effective_width() -> float:
	var w := size.x
	if w <= 10.0:
		var vp := get_viewport()
		if vp != null:
			w = vp.get_visible_rect().size.x
	return w


func _build_overview_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	_overview_top_box = BoxContainer.new()
	_overview_top_box.vertical = false
	_overview_top_box.add_theme_constant_override("separation", 12)
	v.add_child(_overview_top_box)

	var id_hb := HBoxContainer.new()
	id_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_hb.add_theme_constant_override("separation", 14)
	_overview_top_box.add_child(id_hb)

	_avatar_badge = AvatarBadgeWidget.new()
	_avatar_badge.set_avatar("pip", 52.0)
	_avatar_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	id_hb.add_child(_avatar_badge)

	var name_v := VBoxContainer.new()
	name_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_v.add_theme_constant_override("separation", 2)
	id_hb.add_child(name_v)

	_player_name_lbl = UITheme.make_heading("Music Explorer · Level 1", 21, UITheme.TEXT_DARK)
	name_v.add_child(_player_name_lbl)
	_player_sub_lbl = UITheme.make_label("0 / 100 XP to Level 2", 13, UITheme.TEXT_MUTED)
	name_v.add_child(_player_sub_lbl)

	var settings_btn := Button.new()
	settings_btn.custom_minimum_size = Vector2(176, 42)
	settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(settings_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 14)
	settings_btn.pressed.connect(func(): open_profile_requested.emit())
	_overview_top_box.add_child(settings_btn)

	var sb_hb := HBoxContainer.new()
	sb_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.add_theme_constant_override("separation", 7)
	settings_btn.add_child(sb_hb)

	var gear_ic := NavIconWidget.new()
	gear_ic.set_icon("settings", UITheme.TEXT_DARK, 16.0)
	gear_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sb_hb.add_child(gear_ic)

	var sb_lbl := UITheme.make_label("Profiles & Settings", 13, UITheme.TEXT_DARK)
	sb_lbl.add_theme_font_override("font", UITheme.get_display_font())
	sb_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sb_hb.add_child(sb_lbl)

	# Level Progress + Daily Goal side-by-side bars
	_bars_box = BoxContainer.new()
	_bars_box.vertical = false
	_bars_box.add_theme_constant_override("separation", 16)
	v.add_child(_bars_box)

	var lvl_wrap := VBoxContainer.new()
	lvl_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_wrap.add_theme_constant_override("separation", 6)
	_bars_box.add_child(lvl_wrap)

	var lvl_hdr := HBoxContainer.new()
	lvl_hdr.add_theme_constant_override("separation", 6)
	lvl_wrap.add_child(lvl_hdr)
	var lvl_ic := NavIconWidget.new()
	lvl_ic.set_icon("xp", UITheme.YELLOW_SHADOW, 16.0)
	lvl_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_hdr.add_child(lvl_ic)
	var lvl_t := UITheme.make_label("Level Progress", 13, UITheme.TEXT_DARK)
	lvl_t.add_theme_font_override("font", UITheme.get_body_bold_font())
	lvl_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_hdr.add_child(lvl_t)
	_level_val_lbl = UITheme.make_label("0 / 100 XP", 13, UITheme.TEXT_MUTED)
	_level_val_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lvl_hdr.add_child(_level_val_lbl)

	_level_bar = ProgressBar.new()
	_level_bar.max_value = 100.0
	_level_bar.custom_minimum_size = Vector2(0, 14)
	_level_bar.show_percentage = false
	UITheme.style_progress_bar(_level_bar, UITheme.YELLOW)
	lvl_wrap.add_child(_level_bar)

	var goal_wrap := VBoxContainer.new()
	goal_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_wrap.add_theme_constant_override("separation", 6)
	_bars_box.add_child(goal_wrap)

	var goal_hdr := HBoxContainer.new()
	goal_hdr.add_theme_constant_override("separation", 6)
	goal_wrap.add_child(goal_hdr)
	_goal_icon = NavIconWidget.new()
	_goal_icon.set_icon("practice", UITheme.BLUE, 16.0)
	_goal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_hdr.add_child(_goal_icon)
	var goal_t := UITheme.make_label("Daily Goal", 13, UITheme.TEXT_DARK)
	goal_t.add_theme_font_override("font", UITheme.get_body_bold_font())
	goal_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_hdr.add_child(goal_t)
	_goal_val_lbl = UITheme.make_label("0 / 50 XP", 13, UITheme.TEXT_MUTED)
	_goal_val_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_hdr.add_child(_goal_val_lbl)

	_goal_bar = ProgressBar.new()
	_goal_bar.max_value = 50.0
	_goal_bar.custom_minimum_size = Vector2(0, 14)
	_goal_bar.show_percentage = false
	UITheme.style_progress_bar(_goal_bar, UITheme.BLUE)
	goal_wrap.add_child(_goal_bar)


func _build_rhythm_and_stats_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	var title := UITheme.make_heading("7-Day Practice Rhythm", 18, UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_streak_pill = UITheme.make_pill("0-day streak", UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12)
	_streak_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_streak_pill_lbl = _streak_pill.get_child(0) as Label
	hdr.add_child(_streak_pill)

	_days_row = HBoxContainer.new()
	_days_row.add_theme_constant_override("separation", 8)
	v.add_child(_days_row)

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 5
	_stats_grid.add_theme_constant_override("h_separation", 10)
	_stats_grid.add_theme_constant_override("v_separation", 10)
	v.add_child(_stats_grid)


func _build_memory_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	var ic := NavIconWidget.new()
	ic.set_icon("learn", UITheme.ROSE, 18.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(ic)
	var title := UITheme.make_heading("Memory Strength & Smart Review", 18, UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(title)

	_memory_sub_lbl = UITheme.make_label("How well your skills are sticking. Review fading ones before they slip away.", 13, UITheme.TEXT_MUTED)
	v.add_child(_memory_sub_lbl)

	_memory_pills_flow = HFlowContainer.new()
	_memory_pills_flow.add_theme_constant_override("h_separation", 8)
	_memory_pills_flow.add_theme_constant_override("v_separation", 6)
	v.add_child(_memory_pills_flow)

	var strong_pill := UITheme.make_pill("Strong: 0", UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)
	_memory_strong_lbl = strong_pill.get_child(0) as Label
	_memory_pills_flow.add_child(strong_pill)
	var fading_pill := UITheme.make_pill("Fading: 0", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 13)
	_memory_fading_lbl = fading_pill.get_child(0) as Label
	_memory_pills_flow.add_child(fading_pill)
	_memory_due_pill = UITheme.make_pill("Due Now: 0", MEMORY_ROSE_TINT, UITheme.ROSE_SHADOW, 13)
	_memory_due_lbl = _memory_due_pill.get_child(0) as Label
	_memory_pills_flow.add_child(_memory_due_pill)

	_memory_empty_lbl = UITheme.make_label("Complete a lesson or Smart Review to start building your long-term memory map!", 14, UITheme.TEXT_MUTED)
	_memory_empty_lbl.visible = false
	v.add_child(_memory_empty_lbl)

	_memory_grid = GridContainer.new()
	_memory_grid.columns = 3
	_memory_grid.add_theme_constant_override("h_separation", 10)
	_memory_grid.add_theme_constant_override("v_separation", 10)
	v.add_child(_memory_grid)

	_memory_cta_btn = Button.new()
	_memory_cta_btn.text = "Start Smart Review →"
	_memory_cta_btn.custom_minimum_size = Vector2(220, 48)
	_memory_cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	UITheme.style_button(_memory_cta_btn, UITheme.ROSE, UITheme.ROSE_SHADOW, Color.WHITE, 15, 14)
	_memory_cta_btn.pressed.connect(func(): smart_review_requested.emit())
	v.add_child(_memory_cta_btn)


func get_memory_summary() -> Dictionary:
	return _memory_summary.duplicate()


static func _memory_tier_color(strength: float) -> Color:
	if strength >= MEMORY_STRONG_MIN:
		return UITheme.GREEN
	if strength >= MEMORY_FADING_MIN:
		return UITheme.YELLOW
	return UITheme.ROSE


func _refresh_memory_card() -> void:
	if _memory_grid == null:
		return
	for c in _memory_grid.get_children():
		_memory_grid.remove_child(c)
		c.queue_free()

	var active_inst: String = AppState.get_active_instrument()
	var inst_name: String = active_inst.capitalize()
	if InstrumentRegistry.has_module(active_inst):
		inst_name = str(InstrumentRegistry.get_module(active_inst).get_metadata().get("name", inst_name))
	_memory_sub_lbl.text = "How well your %s skills are sticking. Review fading ones before they slip away." % inst_name

	var raw_sm: Variant = AppState.get_instrument_progress(active_inst).get("skill_memory", {})
	var sm: Dictionary = (raw_sm as Dictionary) if typeof(raw_sm) == TYPE_DICTIONARY else {}
	var now_ts: int = int(Time.get_unix_time_from_system())

	var rows: Array[Dictionary] = []
	var strong: int = 0
	var fading: int = 0
	for raw_cid in sm.keys():
		var raw_e: Variant = sm[raw_cid]
		if typeof(raw_e) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = raw_e as Dictionary
		var decayed: float = AppState.compute_decayed_strength(e, now_ts)
		if decayed >= MEMORY_STRONG_MIN:
			strong += 1
		elif decayed >= MEMORY_FADING_MIN:
			fading += 1
		var cid: String = str(raw_cid)
		rows.append({"concept_id": cid, "label": str(e.get("label", cid)), "strength": decayed})

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: float = float(a.get("strength", 0.0))
		var sb: float = float(b.get("strength", 0.0))
		if absf(sa - sb) > 0.0001:
			return sa < sb
		return str(a.get("concept_id", "")) < str(b.get("concept_id", ""))
	)

	var due: int = AppState.get_due_review_count(active_inst)
	_memory_summary = {"total": rows.size(), "strong": strong, "fading": fading, "due": due}

	_memory_strong_lbl.text = "Strong: %d" % strong
	_memory_fading_lbl.text = "Fading: %d" % fading
	_memory_due_lbl.text = "Due Now: %d" % due
	var due_sb := (_memory_due_pill.get_theme_stylebox("panel") as StyleBoxFlat)
	if due_sb != null:
		var new_due_sb := due_sb.duplicate() as StyleBoxFlat
		new_due_sb.bg_color = UITheme.ROSE if due > 0 else MEMORY_ROSE_TINT
		_memory_due_pill.add_theme_stylebox_override("panel", new_due_sb)
	_memory_due_lbl.add_theme_color_override("font_color", Color.WHITE if due > 0 else UITheme.ROSE_SHADOW)

	var has_rows: bool = not rows.is_empty()
	_memory_pills_flow.visible = has_rows
	_memory_empty_lbl.visible = not has_rows
	_memory_grid.visible = has_rows
	_memory_item_count = mini(MEMORY_MAX_ROWS, rows.size())

	for i in range(_memory_item_count):
		_memory_grid.add_child(_make_memory_row(rows[i]))

	_memory_cta_btn.text = "Start Smart Review →  (%d due)" % due if due > 0 else "Start Smart Review →"


func _make_memory_row(row: Dictionary) -> PanelContainer:
	var strength: float = float(row.get("strength", 0.0))
	var col: Color = _memory_tier_color(strength)
	var pct: int = int(round(strength * 100.0))

	var rc := PanelContainer.new()
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rsb := UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 14, false)
	rsb.content_margin_left = 12
	rsb.content_margin_right = 12
	rsb.content_margin_top = 9
	rsb.content_margin_bottom = 10
	rc.add_theme_stylebox_override("panel", rsb)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rc.add_child(rv)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	rv.add_child(top)

	var name_lbl := UITheme.make_label(str(row.get("label", "Skill")), 14, UITheme.TEXT_DARK)
	name_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.clip_text = true
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_lbl)

	var pct_lbl := UITheme.make_label("%d%%" % pct, 14, col.darkened(0.25))
	pct_lbl.add_theme_font_override("font", UITheme.get_display_font())
	pct_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	pct_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pct_lbl)

	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = float(pct)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	UITheme.style_progress_bar(bar, col)
	rv.add_child(bar)
	return rc


func _build_mastery_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr_v := VBoxContainer.new()
	hdr_v.add_theme_constant_override("separation", 2)
	v.add_child(hdr_v)
	hdr_v.add_child(UITheme.make_heading("Instrument Mastery", 18, UITheme.TEXT_DARK))
	hdr_v.add_child(UITheme.make_label("Your rank, completed lessons, and stars across active instruments.", 13, UITheme.TEXT_MUTED))

	_mastery_grid = GridContainer.new()
	_mastery_grid.columns = 3
	_mastery_grid.add_theme_constant_override("h_separation", 12)
	_mastery_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(_mastery_grid)


func _build_trophy_shelf_card() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	var title := UITheme.make_heading("Trophy Shelf", 18, UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_trophy_count_pill = UITheme.make_pill("0 / 0 Unlocked", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 12)
	_trophy_count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trophy_count_lbl = _trophy_count_pill.get_child(0) as Label
	hdr.add_child(_trophy_count_pill)

	_badges_grid = GridContainer.new()
	_badges_grid.columns = 4
	_badges_grid.add_theme_constant_override("h_separation", 12)
	_badges_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(_badges_grid)


func _update_responsive_layout() -> void:
	var w := _effective_width()

	if _overview_top_box != null:
		_overview_top_box.vertical = (w < 540.0)
	if _bars_box != null:
		_bars_box.vertical = (w < 640.0)

	if _days_row != null:
		_days_row.add_theme_constant_override("separation", 5 if w < 520.0 else 8)
		var use_single := (w < 500.0)
		for entry in _day_short_lbls:
			var dlbl: Label = entry["lbl"]
			var full_s: String = str(entry["short"])
			if is_instance_valid(dlbl):
				dlbl.text = full_s.substr(0, 1) if use_single else full_s

	if _stats_grid != null:
		_stats_grid.columns = 5 if w >= 860.0 else (3 if w >= 500.0 else 2)

	if _mastery_grid != null:
		var max_m_cols := 3 if w >= 880.0 else (2 if w >= 560.0 else 1)
		_mastery_grid.columns = maxi(1, mini(_mastery_item_count, max_m_cols))

	if _memory_grid != null:
		var max_mem_cols: int = 3 if w >= 1000.0 else (2 if w >= 600.0 else 1)
		_memory_grid.columns = maxi(1, mini(maxi(1, _memory_item_count), max_mem_cols))
	if _memory_cta_btn != null:
		var narrow_cta: bool = (w < 600.0)
		_memory_cta_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow_cta else Control.SIZE_SHRINK_END
		_memory_cta_btn.custom_minimum_size = Vector2(0 if narrow_cta else 240, 52 if narrow_cta else 48)

	if _badges_grid != null:
		_badges_grid.columns = 4 if w >= 1040.0 else (3 if w >= 740.0 else (2 if w >= 480.0 else 1))


func refresh() -> void:
	var p := AppState.get_active_profile()
	var lvl := AppState.get_level_info()
	var level_num := int(lvl.get("level", 1))
	var xp_in_lvl := int(lvl.get("xp_in_level", 0))
	var xp_for_next := int(lvl.get("xp_for_next", 100))

	# Card 1: Musician Overview & Daily Goal
	_avatar_badge.set_avatar(str(p.get("avatar", "pip")), 52.0)
	_player_name_lbl.text = "%s · Level %d" % [str(p.get("name", "Music Explorer")), level_num]
	_player_sub_lbl.text = "%d XP to Level %d · %d Total XP" % [maxi(0, xp_for_next - xp_in_lvl), level_num + 1, int(p.get("xp", 0))]

	_level_bar.max_value = float(maxi(1, xp_for_next))
	_level_bar.value = float(xp_in_lvl)
	_level_val_lbl.text = "%d / %d XP" % [xp_in_lvl, xp_for_next]

	var today_xp := AppState.get_today_xp()
	var daily_goal := AppState.get_daily_xp_goal()
	var goal_done := AppState.is_daily_goal_complete()
	_goal_bar.max_value = float(maxi(1, daily_goal))
	_goal_bar.value = float(mini(today_xp, daily_goal))
	if goal_done:
		_goal_icon.set_icon("check", UITheme.GREEN, 16.0)
		_goal_val_lbl.text = "%d / %d XP · Met!" % [today_xp, daily_goal]
		_goal_val_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
		UITheme.style_progress_bar(_goal_bar, UITheme.GREEN)
	else:
		_goal_icon.set_icon("practice", UITheme.BLUE, 16.0)
		_goal_val_lbl.text = "%d / %d XP" % [today_xp, daily_goal]
		_goal_val_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		UITheme.style_progress_bar(_goal_bar, UITheme.BLUE)

	# Card 2: 7-Day Rhythm + Stat Tiles
	var streak := int(p.get("streak", 0))
	_streak_pill_lbl.text = "%d-day streak" % streak if streak > 0 else "Start your streak!"
	_rebuild_7_day_strip()
	_rebuild_stat_tiles(p)

	# Card 2b: Memory Strength & Smart Review
	_refresh_memory_card()

	# Card 3: Instrument Mastery
	_rebuild_instrument_mastery(p)

	# Card 4: Trophy Shelf
	_rebuild_trophy_shelf(p)

	_update_responsive_layout()


func _rebuild_7_day_strip() -> void:
	for c in _days_row.get_children():
		c.queue_free()
	_day_short_lbls.clear()

	var days := AppState.get_recent_7_days()
	for raw_d in days:
		var d: Dictionary = raw_d
		var met := bool(d.get("met_goal", false))
		var practiced := bool(d.get("practiced", false))
		var is_today := bool(d.get("is_today", false))
		var day_xp := int(d.get("xp", 0))
		var short_txt := str(d.get("day_short", "Mon"))

		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := UITheme.SAGE_TINT if met else (UITheme.GOLD_TINT if practiced else UITheme.BG_SUBTLE)
		var border := UITheme.BORDER_HAIRLINE
		if is_today:
			border = UITheme.GREEN if met else (UITheme.ORANGE if practiced else UITheme.BLUE)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(2 if is_today else 1)
		sb.set_corner_radius_all(14)
		sb.anti_aliasing = true
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		tile.add_theme_stylebox_override("panel", sb)
		_days_row.add_child(tile)

		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 5)
		tile.add_child(tv)

		var dlbl := Label.new()
		dlbl.text = short_txt
		dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		dlbl.add_theme_font_override("font", UITheme.get_display_font() if is_today else UITheme.get_body_bold_font())
		dlbl.add_theme_font_size_override("font_size", 12)
		dlbl.add_theme_color_override("font_color", UITheme.TEXT_DARK if is_today else UITheme.TEXT_MUTED)
		tv.add_child(dlbl)
		_day_short_lbls.append({"lbl": dlbl, "short": short_txt})

		var ind_center := CenterContainer.new()
		ind_center.custom_minimum_size = Vector2(0, 22)
		tv.add_child(ind_center)

		if met:
			var chk := NavIconWidget.new()
			chk.set_icon("check", UITheme.GREEN, 20.0)
			ind_center.add_child(chk)
		elif practiced:
			var dot := PanelContainer.new()
			dot.custom_minimum_size = Vector2(14, 14)
			var dsb := StyleBoxFlat.new()
			dsb.bg_color = UITheme.YELLOW
			dsb.set_corner_radius_all(999)
			dsb.anti_aliasing = true
			dot.add_theme_stylebox_override("panel", dsb)
			ind_center.add_child(dot)
		else:
			var dot := PanelContainer.new()
			dot.custom_minimum_size = Vector2(10, 10)
			var dsb := StyleBoxFlat.new()
			dsb.bg_color = Color("#DBD0BE")
			dsb.set_corner_radius_all(999)
			dsb.anti_aliasing = true
			dot.add_theme_stylebox_override("panel", dsb)
			ind_center.add_child(dot)

		var xl := Label.new()
		xl.text = "%d XP" % day_xp if day_xp > 0 else ("Today" if is_today else "·")
		xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		xl.autowrap_mode = TextServer.AUTOWRAP_OFF
		xl.add_theme_font_override("font", UITheme.get_body_bold_font() if day_xp > 0 else UITheme.get_body_font())
		xl.add_theme_font_size_override("font_size", 11)
		xl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW if met else (UITheme.ORANGE_SHADOW if practiced else UITheme.TEXT_MUTED))
		tv.add_child(xl)


func _rebuild_stat_tiles(p: Dictionary) -> void:
	for c in _stats_grid.get_children():
		c.queue_free()

	# Sum completed lessons & earned stars across each instrument's isolated progress
	var total_lessons := 0
	var total_stars := 0
	var raw_ip: Variant = p.get("instrument_progress", {})
	if typeof(raw_ip) == TYPE_DICTIONARY and not (raw_ip as Dictionary).is_empty():
		var ip: Dictionary = raw_ip as Dictionary
		for raw_iid in ip.keys():
			var entry: Variant = ip[raw_iid]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var cl: Variant = (entry as Dictionary).get("completed_lessons", {})
			if typeof(cl) != TYPE_DICTIONARY:
				continue
			for k in (cl as Dictionary).keys():
				var l_entry: Variant = (cl as Dictionary)[k]
				if typeof(l_entry) == TYPE_DICTIONARY:
					var st_val := clampi(int((l_entry as Dictionary).get("stars", 0)), 0, 3)
					if st_val > 0:
						total_lessons += 1
						total_stars += st_val
	else:
		var completed: Dictionary = p.get("completed_lessons", {})
		total_lessons = completed.size()
		for k in completed.keys():
			var entry = completed[k]
			if typeof(entry) == TYPE_DICTIONARY:
				total_stars += clampi(int((entry as Dictionary).get("stars", 0)), 0, 3)

	_add_stat_tile("Total XP", str(int(p.get("xp", 0))), "xp", UITheme.YELLOW_SHADOW)
	_add_stat_tile("Streak", "%dd" % int(p.get("streak", 0)), "streak", UITheme.ORANGE)
	_add_stat_tile("Best Streak", "%dd" % int(p.get("best_streak", 0)), "streak", UITheme.RED)
	_add_stat_tile("Lessons", str(total_lessons), "check", UITheme.GREEN)
	_add_stat_tile("Stars", str(total_stars), "progress", UITheme.BLUE)


func _add_stat_tile(title: String, val: String, icon_id: String, col: Color) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 14, false)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	_stats_grid.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var ic := NavIconWidget.new()
	ic.set_icon(icon_id, col, 18.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ic)

	var vlbl := UITheme.make_heading(val, 19, UITheme.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	vlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(vlbl)

	var tlbl := UITheme.make_label(title, 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(tlbl)


func _rebuild_instrument_mastery(p: Dictionary) -> void:
	for c in _mastery_grid.get_children():
		_mastery_grid.remove_child(c)
		c.queue_free()

	var active_inst: String = AppState.get_active_instrument()
	var registered_ids: Array[String] = InstrumentRegistry.get_all_ids()
	var shown_insts: Array[String] = []
	if registered_ids.has(active_inst) or InstrumentRegistry.has_module(active_inst):
		shown_insts.append(active_inst)
	var played: Array = p.get("instruments_played", [])
	var inst_prog_raw: Variant = p.get("instrument_progress", {})
	var inst_prog: Dictionary = (inst_prog_raw as Dictionary) if typeof(inst_prog_raw) == TYPE_DICTIONARY else {}
	for iid in registered_ids:
		if shown_insts.has(iid):
			continue
		if played.has(iid) or inst_prog.has(iid):
			shown_insts.append(iid)
	if shown_insts.is_empty() and not registered_ids.is_empty():
		shown_insts.append(registered_ids[0])

	_mastery_item_count = shown_insts.size()

	for iid in shown_insts:
		var mod: InstrumentModule = InstrumentRegistry.get_module(iid)
		var info: Dictionary = mod.get_metadata()
		var inst_col: Color = info.get("color", mod.get_color()) as Color
		var m := AppState.get_instrument_mastery(iid)
		var is_active := (iid == active_inst)

		var mcard := PanelContainer.new()
		mcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m_bg := UITheme.BG_SURFACE if is_active else UITheme.BG_SUBTLE
		var m_border := inst_col.lerp(UITheme.BORDER_HAIRLINE, 0.35) if is_active else UITheme.BORDER_HAIRLINE
		var msb := UITheme.make_card_style(m_bg, m_border, 16, is_active)
		msb.content_margin_left = 14
		msb.content_margin_right = 14
		msb.content_margin_top = 12
		msb.content_margin_bottom = 12
		mcard.add_theme_stylebox_override("panel", msb)
		_mastery_grid.add_child(mcard)

		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 10)
		mcard.add_child(mv)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		mv.add_child(top)

		var ic := InstrumentIconWidget.new()
		ic.set_instrument(iid)
		ic.custom_minimum_size = Vector2(36, 26)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(ic)

		var name_lbl := UITheme.make_heading(str(info.get("name", iid)), 16, UITheme.TEXT_DARK)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(name_lbl)

		var rank_pill := UITheme.make_pill(
			str(m.get("rank_title", "Starter")),
			inst_col.lerp(UITheme.BG_SURFACE, 0.84),
			inst_col.darkened(0.24),
			11
		)
		rank_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(rank_pill)

		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.value = float(m.get("percent", 0.0))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		UITheme.style_progress_bar(bar, inst_col)
		mv.add_child(bar)

		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 8)
		mv.add_child(bot)

		var meta_lbl := UITheme.make_label(
			"%d/%d · ★ %d · %d XP" % [int(m.get("completed", 0)), int(m.get("total", 0)), int(m.get("stars", 0)), int(m.get("xp", 0))],
			12, UITheme.TEXT_MUTED
		)
		meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bot.add_child(meta_lbl)

		var cont_btn := Button.new()
		cont_btn.text = "Continue →"
		cont_btn.custom_minimum_size = Vector2(0, 36)
		UITheme.style_soft_button(cont_btn, inst_col.lerp(UITheme.BG_SURFACE, 0.84), inst_col.darkened(0.22), 13, 12)
		var chosen_iid := iid
		cont_btn.pressed.connect(func(): practice_instrument_requested.emit(chosen_iid))
		bot.add_child(cont_btn)


func _badge_icon_id(bid: String) -> String:
	match bid:
		"first_lesson":
			return "play"
		"daily_pitch_hero":
			return "practice"
		"streak_3", "streak_7":
			return "streak"
		"pitch_perfect", "xp_300":
			return "xp"
		"young_composer":
			return "create"
		"songbook_star", "pop_star", "karaoke_star", "duet_partner", "songbird":
			return "songs"
		"world_traveler", "multi_octave_pro", "scale_master":
			return "learn"
		_:
			return "progress"


func _rebuild_trophy_shelf(p: Dictionary) -> void:
	for c in _badges_grid.get_children():
		_badges_grid.remove_child(c)
		c.queue_free()

	var badge_catalog: Dictionary = AppState.get_badge_catalog()
	var owned: Array = p.get("badges", [])
	var unlocked_ids: Array[String] = []
	var locked_ids: Array[String] = []
	for raw_bid in badge_catalog.keys():
		var bid: String = str(raw_bid)
		if owned.has(bid):
			unlocked_ids.append(bid)
		else:
			locked_ids.append(bid)

	var total_badges: int = unlocked_ids.size() + locked_ids.size()
	_trophy_count_lbl.text = "%d / %d Unlocked" % [unlocked_ids.size(), total_badges]

	var ordered_ids: Array[String] = []
	ordered_ids.append_array(unlocked_ids)
	ordered_ids.append_array(locked_ids)

	for bid in ordered_ids:
		var info: Dictionary = badge_catalog[bid] as Dictionary
		var unlocked := owned.has(bid)
		var bcol: Color = info.get("color", UITheme.YELLOW)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb: StyleBoxFlat
		if unlocked:
			sb = UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.YELLOW.lerp(UITheme.BORDER_HAIRLINE, 0.35), 16, true)
			sb.border_width_top = 2
		else:
			sb = UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 16, false)
			sb.border_width_left = 0
			sb.border_width_top = 0
			sb.border_width_right = 0
			sb.border_width_bottom = 1
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		card.add_theme_stylebox_override("panel", sb)
		_badges_grid.add_child(card)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 7)
		card.add_child(v)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)

		# Circular vector medallion
		var med := PanelContainer.new()
		med.custom_minimum_size = Vector2(36, 36)
		med.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var msb := StyleBoxFlat.new()
		msb.set_corner_radius_all(999)
		msb.anti_aliasing = true
		msb.bg_color = bcol if unlocked else Color("#E5DAC7")
		msb.content_margin_left = 0
		msb.content_margin_right = 0
		msb.content_margin_top = 0
		msb.content_margin_bottom = 0
		med.add_theme_stylebox_override("panel", msb)
		top.add_child(med)

		var mc := CenterContainer.new()
		mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		med.add_child(mc)

		var ic := NavIconWidget.new()
		if unlocked:
			ic.set_icon(_badge_icon_id(bid), Color.WHITE, 18.0)
		else:
			ic.set_icon("lock", UITheme.TEXT_MUTED, 16.0)
		mc.add_child(ic)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(spacer)

		if unlocked:
			var uchk := NavIconWidget.new()
			uchk.set_icon("check", UITheme.GREEN, 16.0)
			uchk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(uchk)
		else:
			var lock_lbl := UITheme.make_label("Locked", 11, UITheme.TEXT_MUTED)
			lock_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			lock_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(lock_lbl)

		var title_lbl := UITheme.make_heading(
			str(info.get("title", "")),
			15,
			UITheme.TEXT_DARK if unlocked else UITheme.TEXT_MUTED
		)
		v.add_child(title_lbl)

		var desc_col := UITheme.TEXT_MUTED if unlocked else Color(UITheme.TEXT_MUTED.r, UITheme.TEXT_MUTED.g, UITheme.TEXT_MUTED.b, 0.85)
		var desc_lbl := UITheme.make_label(str(info.get("desc", "")), 12, desc_col)
		v.add_child(desc_lbl)
