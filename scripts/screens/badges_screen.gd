class_name BadgesScreen
extends VBoxContainer

# Kid-friendly achievements, level progress, streak stats, and trophy showcase!

var _level_lbl: Label
var _level_bar: ProgressBar
var _stats_row: HFlowContainer
var _badges_grid: HFlowContainer


func _ready() -> void:
	add_theme_constant_override("separation", 16)

	var header_card := PanelContainer.new()
	header_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FCF5E2"), UITheme.YELLOW, 20, 2, 4))
	add_child(header_card)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	header_card.add_child(hv)

	_level_lbl = UITheme.make_label("Level 1 Musician", 24, UITheme.TEXT_DARK)
	hv.add_child(_level_lbl)

	_level_bar = ProgressBar.new()
	_level_bar.max_value = 100
	_level_bar.custom_minimum_size = Vector2(0, 22)
	_level_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GREEN
	fill.set_corner_radius_all(10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#E8DEC9")
	bg.set_corner_radius_all(10)
	_level_bar.add_theme_stylebox_override("fill", fill)
	_level_bar.add_theme_stylebox_override("background", bg)
	hv.add_child(_level_bar)

	_stats_row = HFlowContainer.new()
	_stats_row.add_theme_constant_override("h_separation", 12)
	_stats_row.add_theme_constant_override("v_separation", 12)
	add_child(_stats_row)

	add_child(UITheme.make_label("Trophy Shelf & Badges", 22, UITheme.TEXT_DARK))

	_badges_grid = HFlowContainer.new()
	_badges_grid.add_theme_constant_override("h_separation", 12)
	_badges_grid.add_theme_constant_override("v_separation", 12)
	add_child(_badges_grid)

	refresh()


func refresh() -> void:
	var p := AppState.get_active_profile()
	var lvl := AppState.get_level_info()
	_level_lbl.text = "%s — Level %d (%d / %d XP to next level)" % [
		str(p.get("name", "Explorer")),
		int(lvl["level"]),
		int(lvl["xp_in_level"]),
		int(lvl["xp_for_next"]),
	]
	_level_bar.value = float(lvl["xp_in_level"])

	for c in _stats_row.get_children():
		c.queue_free()

	var completed: Dictionary = p.get("completed_lessons", {})
	var daily_dates: Array = p.get("daily_pitch_dates", [])
	_add_stat_card("Total XP", str(int(p.get("xp", 0))), UITheme.YELLOW)
	_add_stat_card("Current Streak", "%d days" % int(p.get("streak", 0)), UITheme.ORANGE)
	_add_stat_card("Best Streak", "%d days" % int(p.get("best_streak", 0)), UITheme.RED)
	_add_stat_card("Lessons Done", str(completed.size()), UITheme.GREEN)
	_add_stat_card("Daily Pitch Days", str(daily_dates.size()), UITheme.BLUE)

	for c in _badges_grid.get_children():
		c.queue_free()

	var owned: Array = p.get("badges", [])
	for bid in AppState.BADGE_CATALOG.keys():
		var info: Dictionary = AppState.BADGE_CATALOG[bid]
		var unlocked := owned.has(bid)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(210, 128)
		var border: Color = info["color"] if unlocked else UITheme.BORDER_SOFT
		var bg_col := UITheme.BG_CARD if unlocked else Color("#EFE7D6")
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg_col, border, 16, 2, 3))
		_badges_grid.add_child(card)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)
		var bpill := UITheme.make_pill(
			str(info["icon"]),
			info["color"] if unlocked else Color("#B5C0D0"),
			Color.WHITE,
			13
		)
		bpill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(bpill)
		var bstat := UITheme.make_label(
			"UNLOCKED" if unlocked else "LOCKED",
			12,
			UITheme.GREEN if unlocked else UITheme.TEXT_MUTED
		)
		bstat.autowrap_mode = TextServer.AUTOWRAP_OFF
		bstat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(bstat)

		v.add_child(UITheme.make_label(str(info["title"]), 17, UITheme.TEXT_DARK if unlocked else UITheme.TEXT_MUTED))
		v.add_child(UITheme.make_label(str(info["desc"]), 13, UITheme.TEXT_MUTED))


func _add_stat_card(title: String, val: String, col: Color) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(142, 82)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, col, 16, 2, 3))
	_stats_row.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(UITheme.make_label(val, 24, col, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.make_label(title, 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
