class_name OnboardingOverlay
extends Control

# Warm, marketable 2-step first-run Welcome Onboarding modal for Mulingo.
# - Step 1: Pick your first instrument (3-col tablet/desktop, 2-col mobile) with musical preview!
# - Step 2: Pick companion (Pip or Bramble with live MascotWidget), Daily XP Goal, and optional name.
# - Responds dynamically to viewport resizing (1440x900 desktop, 1280x800 tablet, 412x915 mobile)
#   with zero horizontal overflow or button clipping.

signal completed(instrument_id: String)
signal skipped

const GOAL_OPTIONS := [
	{
		"xp": 30,
		"headline": "30 XP · 5 min Casual",
		"sub": "A light, joyful daily warm-up",
		"color": UITheme.TEAL,
		"shadow": UITheme.TEAL_SHADOW,
	},
	{
		"xp": 50,
		"headline": "50 XP · 10 min Regular",
		"sub": "Balanced pace for steady progress",
		"color": UITheme.GREEN,
		"shadow": UITheme.GREEN_SHADOW,
	},
	{
		"xp": 100,
		"headline": "100 XP · 15 min Serious",
		"sub": "Fast mastery & extra songs",
		"color": UITheme.ORANGE,
		"shadow": UITheme.ORANGE_SHADOW,
	},
]

const COMPANION_OPTIONS := [
	{
		"id": "pip",
		"name": "Pip",
		"role": "Music Cat",
		"desc": "Playful rhythm buddy who cheers every note!",
		"color": UITheme.RED,
		"shadow": UITheme.RED_SHADOW,
	},
	{
		"id": "bramble",
		"name": "Bramble",
		"role": "Woodland Spirit",
		"desc": "Calm, cozy mentor in an acorn beret.",
		"color": UITheme.GREEN,
		"shadow": UITheme.GREEN_SHADOW,
	},
	{
		"id": "sootie",
		"name": "Sootie",
		"role": "Star-Dust Sprite",
		"desc": "Fluffy musical dust puff carrying star candies!",
		"color": UITheme.PURPLE,
		"shadow": UITheme.PURPLE_SHADOW,
	},
	{
		"id": "ember",
		"name": "Ember",
		"role": "Hearth Flame",
		"desc": "Cozy crackling melody spirit full of spark!",
		"color": UITheme.ORANGE,
		"shadow": UITheme.ORANGE_SHADOW,
	},
	{
		"id": "mochi",
		"name": "Mochi",
		"role": "Leaf Guardian",
		"desc": "Gentle mossy friend with a wooden ocarina.",
		"color": UITheme.TEAL,
		"shadow": UITheme.TEAL_SHADOW,
	},
	{
		"id": "koda",
		"name": "Koda",
		"role": "Echo Spirit",
		"desc": "Forest chime keeper with bright ears.",
		"color": UITheme.BLUE,
		"shadow": UITheme.BLUE_SHADOW,
	},
]

var _step: int = 1
var _selected_instrument: String = MusicTheory.INSTRUMENT_PIANO
var _selected_companion: String = "pip"
var _selected_goal: int = AppState.DEFAULT_DAILY_XP_GOAL

var _card: PanelContainer
var _card_vbox: VBoxContainer
var _step_pill: PanelContainer
var _step_pill_lbl: Label
var _dot_1: PanelContainer
var _dot_2: PanelContainer
var _skip_btn: Button

var _scroll: ScrollContainer
var _step1_box: VBoxContainer
var _step2_box: VBoxContainer

# Step 1 widgets
var _hero_mascot: MascotWidget
var _step1_title: Label
var _step1_sub: Label
var _inst_grid: GridContainer
var _inst_cards: Dictionary = {} # inst_id -> {card, badge, title, sub, icon}

# Step 2 widgets
var _step2_title: Label
var _step2_sub: Label
var _comp_hdr: Label
var _goal_hdr: Label
var _name_hdr: Label
var _companion_row: GridContainer
var _companion_cards: Dictionary = {} # cid -> {card, mascot, badge, title, role, sub}
var _goal_row: BoxContainer
var _goal_cards: Dictionary = {} # xp -> {card, badge, title, sub}
var _name_input: LineEdit

# Footer widgets
var _footer_bar: HBoxContainer
var _back_btn: Button
var _footer_hint: Label
var _primary_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	_refresh_selection_visuals()
	_apply_step_visibility()


func open() -> void:
	_selected_instrument = AppState.get_active_instrument()
	if not InstrumentRegistry.has_module(_selected_instrument):
		var all_ids: Array[String] = InstrumentRegistry.get_all_ids()
		_selected_instrument = all_ids[0] if not all_ids.is_empty() else MusicTheory.INSTRUMENT_PIANO
	_selected_companion = AppState.get_companion_id()
	_selected_goal = AppState.get_daily_xp_goal()
	if _selected_goal != 30 and _selected_goal != 50 and _selected_goal != 100:
		_selected_goal = AppState.DEFAULT_DAILY_XP_GOAL

	var reg_ids: Array[String] = InstrumentRegistry.get_all_ids()
	var grid_dirty: bool = (_inst_cards.size() != reg_ids.size())
	if not grid_dirty:
		for rid in reg_ids:
			if not _inst_cards.has(rid):
				grid_dirty = true
				break
	if grid_dirty:
		_rebuild_instrument_grid()

	var profile := AppState.get_active_profile()
	var current_name := str(profile.get("name", ""))
	if _name_input != null:
		if current_name == "Music Explorer" or current_name == "Learner Musician":
			_name_input.text = ""
		else:
			_name_input.text = current_name

	_step = 1
	_apply_step_visibility()
	_refresh_selection_visuals()
	_update_responsive_layout()
	visible = true


func open_dialog() -> void:
	open()


func set_step(step_num: int) -> void:
	_step = 2 if step_num >= 2 else 1
	_apply_step_visibility()
	_refresh_selection_visuals()
	_update_responsive_layout()
	if _scroll != null:
		_scroll.scroll_vertical = 0


func get_current_step() -> int:
	return _step


func get_selected_instrument() -> String:
	return _selected_instrument


func get_selected_companion() -> String:
	return _selected_companion


func get_selected_daily_goal() -> int:
	return _selected_goal


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.18, 0.14, 0.12, 0.56)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(UITheme.BG_MAIN, UITheme.BORDER_SOFT, 22, 2, 6)
	)
	center.add_child(_card)

	_card_vbox = VBoxContainer.new()
	_card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_vbox.add_theme_constant_override("separation", 12)
	_card.add_child(_card_vbox)

	# --- TOP HEADER BAR (Step indicator + Skip for now) ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_card_vbox.add_child(header)

	_step_pill = UITheme.make_pill("Step 1 of 2", UITheme.GREEN, Color.WHITE, 13)
	_step_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_step_pill_lbl = _step_pill.get_child(0) as Label
	header.add_child(_step_pill)

	var dots_hb := HBoxContainer.new()
	dots_hb.add_theme_constant_override("separation", 6)
	dots_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(dots_hb)

	_dot_1 = _make_step_dot(true)
	_dot_2 = _make_step_dot(false)
	dots_hb.add_child(_dot_1)
	dots_hb.add_child(_dot_2)

	var hdr_spacer := Control.new()
	hdr_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hdr_spacer)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip for now"
	_skip_btn.custom_minimum_size = Vector2(116, 36)
	_skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(_skip_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 13)
	_skip_btn.pressed.connect(_on_skip_pressed)
	header.add_child(_skip_btn)

	# --- SCROLLABLE BODY ---
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_card_vbox.add_child(_scroll)

	var body_wrap := VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.add_theme_constant_override("separation", 12)
	_scroll.add_child(body_wrap)

	_build_step_1(body_wrap)
	_build_step_2(body_wrap)

	# --- FOOTER BAR ---
	var divider := ColorRect.new()
	divider.color = UITheme.BORDER_SOFT
	divider.custom_minimum_size = Vector2(0, 1)
	_card_vbox.add_child(divider)

	_footer_bar = HBoxContainer.new()
	_footer_bar.add_theme_constant_override("separation", 10)
	_card_vbox.add_child(_footer_bar)

	_back_btn = Button.new()
	_back_btn.text = "← Back"
	_back_btn.custom_minimum_size = Vector2(102, 46)
	UITheme.style_outline_button(_back_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)
	_back_btn.pressed.connect(func():
		AudioEngine.play_sfx_tap()
		set_step(1)
	)
	_footer_bar.add_child(_back_btn)

	_footer_hint = UITheme.make_label("Selected: Piano", 14, UITheme.TEXT_MUTED)
	_footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer_bar.add_child(_footer_hint)

	_primary_btn = Button.new()
	_primary_btn.text = "Next: Daily Goal →"
	_primary_btn.custom_minimum_size = Vector2(184, 46)
	UITheme.style_button(_primary_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	_primary_btn.pressed.connect(_on_primary_pressed)
	_footer_bar.add_child(_primary_btn)


func _build_step_1(parent: Control) -> void:
	_step1_box = VBoxContainer.new()
	_step1_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step1_box.add_theme_constant_override("separation", 12)
	parent.add_child(_step1_box)

	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	_step1_box.add_child(hero)

	_hero_mascot = MascotWidget.new()
	_hero_mascot.custom_minimum_size = Vector2(68, 68)
	_hero_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hero_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_mascot.set_character("pip")
	_hero_mascot.set_mood("happy")
	hero.add_child(_hero_mascot)

	var hero_v := VBoxContainer.new()
	hero_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_v.add_theme_constant_override("separation", 3)
	hero.add_child(hero_v)

	_step1_title = UITheme.make_label("Welcome to Mulingo! Pick your first instrument", 24, UITheme.TEXT_DARK)
	hero_v.add_child(_step1_title)

	_step1_sub = UITheme.make_label(
		"Tap any instrument to hear its voice — you can explore all 9 anytime!",
		14,
		UITheme.TEXT_MUTED
	)
	hero_v.add_child(_step1_sub)

	_inst_grid = GridContainer.new()
	_inst_grid.columns = 3
	_inst_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_grid.add_theme_constant_override("h_separation", 10)
	_inst_grid.add_theme_constant_override("v_separation", 10)
	_step1_box.add_child(_inst_grid)
	_rebuild_instrument_grid()


func _rebuild_instrument_grid() -> void:
	if _inst_grid == null:
		return
	for c in _inst_grid.get_children():
		_inst_grid.remove_child(c)
		c.queue_free()
	_inst_cards.clear()

	var mods: Array[InstrumentModule] = InstrumentRegistry.get_all_modules()
	if _step1_sub != null:
		_step1_sub.text = "Tap any instrument to hear its voice — you can explore all %d anytime!" % mods.size()

	for mod in mods:
		var inst_id: String = mod.get_id()
		var info: Dictionary = mod.get_metadata()
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 86)
		_inst_grid.add_child(card)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 12)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var inner_v := VBoxContainer.new()
		inner_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_v.add_theme_constant_override("separation", 6)
		pad.add_child(inner_v)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_theme_constant_override("separation", 8)
		inner_v.add_child(top_row)

		var icon := InstrumentIconWidget.new()
		icon.set_instrument(inst_id)
		icon.custom_minimum_size = Vector2(36, 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(icon)

		var name_lbl := UITheme.make_label(str(info.get("name", mod.get_display_name())), 17, UITheme.TEXT_DARK)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(name_lbl)

		var badge := UITheme.make_pill("★", info.get("color", mod.get_color()) as Color, Color.WHITE, 12)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.visible = false
		top_row.add_child(badge)

		var tag_lbl := UITheme.make_label(str(info.get("tagline", mod.get_tagline())), 12, UITheme.TEXT_MUTED)
		tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_v.add_child(tag_lbl)

		var hit := _make_card_hit_button(16)
		hit.pressed.connect(_on_instrument_picked.bind(inst_id))
		card.add_child(hit)

		_inst_cards[inst_id] = {
			"card": card,
			"pad": pad,
			"badge": badge,
			"title": name_lbl,
			"sub": tag_lbl,
			"icon": icon,
		}


func _build_step_2(parent: Control) -> void:
	_step2_box = VBoxContainer.new()
	_step2_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step2_box.add_theme_constant_override("separation", 14)
	_step2_box.visible = false
	parent.add_child(_step2_box)

	var intro_v := VBoxContainer.new()
	intro_v.add_theme_constant_override("separation", 3)
	_step2_box.add_child(intro_v)

	_step2_title = UITheme.make_label("Set your Daily Rhythm & Companion", 24, UITheme.TEXT_DARK)
	intro_v.add_child(_step2_title)
	_step2_sub = UITheme.make_label(
		"Pick a storybook companion to cheer you on and choose a cozy daily XP goal.",
		14,
		UITheme.TEXT_MUTED
	)
	intro_v.add_child(_step2_sub)

	# --- Companion Picker (6 Original Storybook Companions) ---
	_comp_hdr = UITheme.make_label("1. Choose your Musical Companion", 15, UITheme.TEXT_DARK)
	_step2_box.add_child(_comp_hdr)

	_companion_row = GridContainer.new()
	_companion_row.columns = 3
	_companion_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_companion_row.add_theme_constant_override("h_separation", 10)
	_companion_row.add_theme_constant_override("v_separation", 10)
	_step2_box.add_child(_companion_row)

	for raw_c in COMPANION_OPTIONS:
		var cinfo: Dictionary = raw_c
		var cid: String = str(cinfo["id"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 108)
		_companion_row.add_child(card)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 12)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		pad.add_child(hb)

		var mascot := MascotWidget.new()
		mascot.custom_minimum_size = Vector2(78, 78)
		mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mascot.set_character(cid)
		mascot.set_mood("idle")
		hb.add_child(mascot)

		var tv := VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_theme_constant_override("separation", 3)
		hb.add_child(tv)

		var name_row := HBoxContainer.new()
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_theme_constant_override("separation", 8)
		tv.add_child(name_row)

		var title_lbl := UITheme.make_label(str(cinfo["name"]), 18, UITheme.TEXT_DARK)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(title_lbl)

		var badge := UITheme.make_pill("Chosen", cinfo["color"], Color.WHITE, 12)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.visible = false
		name_row.add_child(badge)

		var role_lbl := UITheme.make_label(str(cinfo["role"]), 13, cinfo["color"])
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(role_lbl)

		var desc_lbl := UITheme.make_label(str(cinfo["desc"]), 12, UITheme.TEXT_MUTED)
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(desc_lbl)

		var hit := _make_card_hit_button(18)
		hit.pressed.connect(_on_companion_picked.bind(cid))
		card.add_child(hit)

		_companion_cards[cid] = {
			"card": card,
			"pad": pad,
			"mascot": mascot,
			"badge": badge,
			"title": title_lbl,
			"role": role_lbl,
			"sub": desc_lbl,
		}

	# --- Daily Goal Picker ---
	_goal_hdr = UITheme.make_label("2. Pick your Daily Practice Goal", 15, UITheme.TEXT_DARK)
	_step2_box.add_child(_goal_hdr)

	_goal_row = BoxContainer.new()
	_goal_row.vertical = false
	_goal_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_row.add_theme_constant_override("separation", 10)
	_step2_box.add_child(_goal_row)

	for raw_g in GOAL_OPTIONS:
		var ginfo: Dictionary = raw_g
		var gxp: int = int(ginfo["xp"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 74)
		_goal_row.add_child(card)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 12)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var gv := VBoxContainer.new()
		gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gv.add_theme_constant_override("separation", 4)
		pad.add_child(gv)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 6)
		gv.add_child(top_r)

		var title_lbl := UITheme.make_label(str(ginfo["headline"]), 15, UITheme.TEXT_DARK)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(title_lbl)

		var badge := UITheme.make_pill("★", ginfo["color"], Color.WHITE, 11)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.visible = false
		top_r.add_child(badge)

		var sub_lbl := UITheme.make_label(str(ginfo["sub"]), 12, UITheme.TEXT_MUTED)
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gv.add_child(sub_lbl)

		var hit := _make_card_hit_button(16)
		hit.pressed.connect(_on_goal_picked.bind(gxp))
		card.add_child(hit)

		_goal_cards[gxp] = {
			"card": card,
			"badge": badge,
			"title": title_lbl,
			"sub": sub_lbl,
		}

	# --- Optional Name Input ---
	var name_v := VBoxContainer.new()
	name_v.add_theme_constant_override("separation", 6)
	_step2_box.add_child(name_v)

	_name_hdr = UITheme.make_label("3. What should we call you? (Optional)", 15, UITheme.TEXT_DARK)
	name_v.add_child(_name_hdr)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter a learner name (e.g., Maya, Leo)..."
	_name_input.custom_minimum_size = Vector2(0, 44)
	_name_input.max_length = 28
	_name_input.add_theme_font_size_override("font_size", 16)
	_name_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_name_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_name_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 12, 2, 0))
	_name_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(Color.WHITE, UITheme.BLUE, 12, 2, 0))
	name_v.add_child(_name_input)


func _make_step_dot(active: bool) -> PanelContainer:
	var dot := PanelContainer.new()
	dot.custom_minimum_size = Vector2(22 if active else 10, 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.GREEN if active else UITheme.BORDER_SOFT
	sb.set_corner_radius_all(999)
	dot.add_theme_stylebox_override("panel", sb)
	return dot


func _style_step_dot(dot: PanelContainer, active: bool) -> void:
	if dot == null:
		return
	dot.custom_minimum_size = Vector2(24 if active else 10, 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.GREEN if active else UITheme.BORDER_SOFT
	sb.set_corner_radius_all(999)
	dot.add_theme_stylebox_override("panel", sb)


func _make_card_hit_button(radius: int) -> Button:
	var btn := Button.new()
	btn.text = ""
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var empty := StyleBoxEmpty.new()
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.24, 0.18, 0.12, 0.05)
	hover.set_corner_radius_all(radius)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(0.24, 0.18, 0.12, 0.09)
	pressed.set_corner_radius_all(radius)

	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", empty)
	return btn


func _make_selectable_card_style(selected: bool, accent: Color, radius: int = 16) -> StyleBoxFlat:
	var bg := accent.lerp(UITheme.BG_CARD, 0.88) if selected else UITheme.BG_CARD
	var border := accent if selected else UITheme.BORDER_SOFT
	var sb := UITheme.make_panel_style(bg, border, radius, 2, 4 if selected else 2)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


func _on_instrument_picked(inst_id: String) -> void:
	_selected_instrument = inst_id
	_play_instrument_welcome_note(inst_id)
	_refresh_selection_visuals()


func _play_instrument_welcome_note(inst_id: String) -> void:
	AudioEngine.stop_all()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
	var timbre: String = mod.get_timbre()
	if inst_id == MusicTheory.INSTRUMENT_GUITAR:
		AudioEngine.play_guitar_chord("C", 0.95)
	elif inst_id == MusicTheory.INSTRUMENT_UKULELE:
		AudioEngine.play_ukulele_chord("C", 0.85)
	elif mod.supports_two_hand():
		AudioEngine.play_chord([60, 64, 67], 0.75, timbre, 0.055)
	else:
		var demos: Array[int] = mod.get_studio_demo_notes()
		var sample_midi: int = demos[demos.size() / 2] if not demos.is_empty() else 60
		AudioEngine.play_note(sample_midi, 0.55, timbre, 0.78)


func _on_companion_picked(cid: String) -> void:
	_selected_companion = cid if AppState.COMPANION_IDS.has(cid) else "pip"
	AudioEngine.stop_all()
	match _selected_companion:
		"bramble":
			AudioEngine.play_note(74, 0.14, "voice", 0.62)
			AudioEngine.play_note(81, 0.20, "voice", 0.58)
		"sootie":
			AudioEngine.play_note(76, 0.11, "marimba", 0.60)
			AudioEngine.play_note(83, 0.16, "marimba", 0.54)
		"ember":
			AudioEngine.play_note(69, 0.14, "trumpet", 0.45)
			AudioEngine.play_note(76, 0.18, "marimba", 0.52)
		"mochi":
			AudioEngine.play_note(72, 0.15, "flute", 0.55)
			AudioEngine.play_note(79, 0.20, "flute", 0.52)
		"koda":
			AudioEngine.play_note(79, 0.14, "dizi", 0.48)
			AudioEngine.play_note(86, 0.18, "marimba", 0.50)
		_:
			AudioEngine.play_note(72, 0.13, "marimba", 0.62)
			AudioEngine.play_note(79, 0.18, "marimba", 0.58)
	_refresh_selection_visuals()


func _on_goal_picked(goal_xp: int) -> void:
	_selected_goal = goal_xp
	AudioEngine.play_sfx_tap()
	_refresh_selection_visuals()


func _on_primary_pressed() -> void:
	if _step == 1:
		AudioEngine.play_sfx_tap()
		set_step(2)
		return

	# Complete onboarding and persist selections cleanly
	AppState.set_active_instrument(_selected_instrument)
	AppState.set_companion_id(_selected_companion)
	AppState.set_daily_xp_goal(_selected_goal)
	if _name_input != null:
		var entered_name := _name_input.text.strip_edges()
		if not entered_name.is_empty():
			AppState.set_profile_name(entered_name)
	AppState.set_onboarding_completed(true)
	AudioEngine.play_sfx_correct()
	visible = false
	completed.emit(_selected_instrument)


func _on_skip_pressed() -> void:
	AppState.set_onboarding_completed(true)
	AudioEngine.play_sfx_tap()
	visible = false
	skipped.emit()


func _apply_step_visibility() -> void:
	var is_step_1 := _step == 1
	if _step1_box != null:
		_step1_box.visible = is_step_1
	if _step2_box != null:
		_step2_box.visible = not is_step_1
	if _step_pill_lbl != null:
		_step_pill_lbl.text = "Step 1 of 2" if is_step_1 else "Step 2 of 2"
	_style_step_dot(_dot_1, is_step_1)
	_style_step_dot(_dot_2, not is_step_1)

	if _back_btn != null:
		_back_btn.visible = not is_step_1
	if _primary_btn != null:
		_primary_btn.text = "Next: Daily Goal →" if is_step_1 else "Start Learning →"
	_update_footer_hint_text()


func _update_footer_hint_text() -> void:
	if _footer_hint == null:
		return
	if _step == 1 and InstrumentRegistry.has_module(_selected_instrument):
		var cur_info: Dictionary = InstrumentRegistry.get_module(_selected_instrument).get_metadata()
		_footer_hint.text = "First instrument: %s" % str(cur_info.get("name", _selected_instrument))
	else:
		_footer_hint.text = ""


func _refresh_selection_visuals() -> void:
	# Instrument cards
	for key in _inst_cards.keys():
		var inst_id: String = str(key)
		var entry: Dictionary = _inst_cards[inst_id]
		var mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
		var info: Dictionary = mod.get_metadata()
		var selected := inst_id == _selected_instrument
		var card: PanelContainer = entry["card"]
		card.add_theme_stylebox_override("panel", _make_selectable_card_style(selected, info.get("color", mod.get_color()) as Color, 16))
		var badge: Control = entry["badge"]
		badge.visible = selected

	_update_footer_hint_text()

	# Companion cards
	for raw_c in COMPANION_OPTIONS:
		var cinfo: Dictionary = raw_c
		var cid: String = str(cinfo["id"])
		if not _companion_cards.has(cid):
			continue
		var entry: Dictionary = _companion_cards[cid]
		var selected := cid == _selected_companion
		var card: PanelContainer = entry["card"]
		card.add_theme_stylebox_override("panel", _make_selectable_card_style(selected, cinfo["color"], 18))
		var badge: Control = entry["badge"]
		badge.visible = selected
		var mascot: MascotWidget = entry["mascot"]
		mascot.set_mood("happy" if selected else "idle")

	if _hero_mascot != null:
		_hero_mascot.set_character(_selected_companion)

	# Daily goal cards
	for raw_g in GOAL_OPTIONS:
		var ginfo: Dictionary = raw_g
		var gxp: int = int(ginfo["xp"])
		if not _goal_cards.has(gxp):
			continue
		var entry: Dictionary = _goal_cards[gxp]
		var selected := gxp == _selected_goal
		var card: PanelContainer = entry["card"]
		card.add_theme_stylebox_override("panel", _make_selectable_card_style(selected, ginfo["color"], 16))
		var badge: Control = entry["badge"]
		badge.visible = selected


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)

	var is_small_mobile := vp.x < 560.0
	var is_narrow_mobile := vp.x < 640.0
	var is_portrait_scaled := (not is_narrow_mobile) and (vp.y > vp.x * 1.15)
	var is_mobile := is_narrow_mobile or is_portrait_scaled
	var is_compact := vp.x < 880.0
	var s := 1.65 if is_portrait_scaled else 1.0

	var margin_x := 16.0 if is_small_mobile else (20.0 if is_narrow_mobile else (56.0 if is_portrait_scaled else (40.0 if is_compact else 64.0)))
	var margin_y := 24.0 if is_narrow_mobile else (96.0 if is_portrait_scaled else 48.0)
	var max_w := 544.0 if is_narrow_mobile else (1200.0 if is_portrait_scaled else (840.0 if is_compact else 940.0))
	var ideal_h := (580.0 if _step == 1 else 712.0)
	if is_narrow_mobile:
		ideal_h = vp.y - margin_y
	elif is_portrait_scaled:
		ideal_h = 1280.0 if _step == 1 else 1380.0

	var card_w := clampf(vp.x - margin_x, 280.0, max_w)
	var card_h := clampf(minf(vp.y - margin_y, ideal_h), 360.0, maxf(360.0, vp.y - margin_y))
	_card.custom_minimum_size = Vector2(card_w, card_h)

	var card_sb := UITheme.make_panel_style(UITheme.BG_MAIN, UITheme.BORDER_SOFT, 20 if is_small_mobile else 22, 2, 6)
	if is_small_mobile:
		card_sb.content_margin_left = 14
		card_sb.content_margin_right = 14
		card_sb.content_margin_top = 12
		card_sb.content_margin_bottom = 12
	_card.add_theme_stylebox_override("panel", card_sb)

	if _card_vbox != null:
		_card_vbox.add_theme_constant_override("separation", int(round((10.0 if is_small_mobile else 12.0) * s)))
	if _step_pill_lbl != null:
		_step_pill_lbl.add_theme_font_size_override("font_size", int(round((14.0 if is_small_mobile else 13.0) * s)))

	if _inst_grid != null:
		_inst_grid.columns = 2 if is_mobile else 3
		_inst_grid.add_theme_constant_override("h_separation", int(round((8.0 if is_narrow_mobile else 12.0) * s)))
		_inst_grid.add_theme_constant_override("v_separation", int(round((8.0 if is_narrow_mobile else 12.0) * s)))

	if _hero_mascot != null:
		var ms := (54.0 if is_narrow_mobile else 68.0) * s
		_hero_mascot.custom_minimum_size = Vector2(ms, ms)

	var title_fs := int(round((22.0 if is_small_mobile else 24.0) * s))
	var sub_fs := int(round((15.0 if is_small_mobile else 14.0) * s))
	var sec_fs := int(round((16.0 if is_small_mobile else 15.0) * s))
	var bold_font := UITheme.get_display_font()
	if _step1_title != null:
		_step1_title.add_theme_font_override("font", bold_font)
		_step1_title.add_theme_font_size_override("font_size", title_fs)
	if _step1_sub != null:
		_step1_sub.add_theme_font_size_override("font_size", sub_fs)
	if _step2_title != null:
		_step2_title.add_theme_font_override("font", bold_font)
		_step2_title.add_theme_font_size_override("font_size", title_fs)
	if _step2_sub != null:
		_step2_sub.add_theme_font_size_override("font_size", sub_fs)
	for sec_lbl in [_comp_hdr, _goal_hdr, _name_hdr]:
		if sec_lbl != null:
			sec_lbl.add_theme_font_override("font", bold_font)
			sec_lbl.add_theme_font_size_override("font_size", sec_fs)

	for key in _inst_cards.keys():
		var entry: Dictionary = _inst_cards[key]
		var icard: PanelContainer = entry["card"]
		icard.custom_minimum_size = Vector2(0, (92.0 if is_small_mobile else 86.0) * s)
		if entry.has("pad"):
			var ipad: MarginContainer = entry["pad"]
			var pad_x := 10 if is_small_mobile else 12
			ipad.add_theme_constant_override("margin_left", pad_x)
			ipad.add_theme_constant_override("margin_right", pad_x)
			ipad.add_theme_constant_override("margin_top", 8 if is_small_mobile else 10)
			ipad.add_theme_constant_override("margin_bottom", 8 if is_small_mobile else 10)
		var ititle: Label = entry["title"]
		ititle.add_theme_font_override("font", bold_font)
		ititle.add_theme_font_size_override("font_size", int(round((15.0 if is_narrow_mobile else 17.0) * s)))
		var isub: Label = entry["sub"]
		isub.add_theme_font_size_override("font_size", int(round((13.0 if is_small_mobile else 12.0) * s)))
		var iicon: InstrumentIconWidget = entry["icon"]
		iicon.custom_minimum_size = Vector2((28.0 if is_small_mobile else 36.0) * s, (22.0 if is_small_mobile else 26.0) * s)
		var ibadge: PanelContainer = entry["badge"]
		if ibadge.get_child_count() > 0 and ibadge.get_child(0) is Label:
			(ibadge.get_child(0) as Label).add_theme_font_size_override("font_size", int(round(12.0 * s)))

	if _companion_row != null:
		_companion_row.columns = 2 if is_mobile else 3
		_companion_row.add_theme_constant_override("h_separation", int(round((8.0 if is_narrow_mobile else 10.0) * s)))
		_companion_row.add_theme_constant_override("v_separation", int(round((8.0 if is_narrow_mobile else 10.0) * s)))
	for cid in _companion_cards.keys():
		var entry: Dictionary = _companion_cards[cid]
		var ccard: PanelContainer = entry["card"]
		ccard.custom_minimum_size = Vector2(0, (86.0 if is_small_mobile else 78.0) * s)
		if entry.has("pad"):
			var cpad: MarginContainer = entry["pad"]
			var cpad_x := 10 if is_small_mobile else 12
			cpad.add_theme_constant_override("margin_left", cpad_x)
			cpad.add_theme_constant_override("margin_right", cpad_x)
		var mascot: MascotWidget = entry["mascot"]
		var cms := (46.0 if is_small_mobile else 56.0) * s
		mascot.custom_minimum_size = Vector2(cms, cms)
		var ctitle: Label = entry["title"]
		ctitle.add_theme_font_override("font", bold_font)
		ctitle.add_theme_font_size_override("font_size", int(round((15.0 if is_narrow_mobile else 16.0) * s)))
		var crole: Label = entry["role"]
		crole.add_theme_font_size_override("font_size", int(round((13.0 if is_small_mobile else 12.0) * s)))
		var csub: Label = entry["sub"]
		csub.visible = not is_narrow_mobile
		csub.add_theme_font_size_override("font_size", int(round(11.0 * s)))
		var cbadge: PanelContainer = entry["badge"]
		if cbadge.get_child_count() > 0 and cbadge.get_child(0) is Label:
			var cbl := cbadge.get_child(0) as Label
			cbl.text = "★" if is_small_mobile else "Chosen"
			cbl.add_theme_font_size_override("font_size", int(round(11.0 * s)))

	if _goal_row != null:
		_goal_row.vertical = is_mobile
		_goal_row.add_theme_constant_override("separation", int(round((8.0 if is_narrow_mobile else 10.0) * s)))
	for gxp in _goal_cards.keys():
		var entry: Dictionary = _goal_cards[gxp]
		var gcard: PanelContainer = entry["card"]
		gcard.custom_minimum_size = Vector2(0, (72.0 if is_small_mobile else 76.0) * s)
		var gtitle: Label = entry["title"]
		gtitle.add_theme_font_override("font", bold_font)
		gtitle.add_theme_font_size_override("font_size", int(round((16.0 if is_small_mobile else 16.0) * s)))
		var gsub: Label = entry["sub"]
		gsub.add_theme_font_size_override("font_size", int(round((14.0 if is_small_mobile else 12.0) * s)))
		var gbadge: PanelContainer = entry["badge"]
		if gbadge.get_child_count() > 0 and gbadge.get_child(0) is Label:
			(gbadge.get_child(0) as Label).add_theme_font_size_override("font_size", int(round(11.0 * s)))

	if _name_input != null:
		_name_input.custom_minimum_size = Vector2(0, (48.0 if is_small_mobile else 44.0) * s)
		_name_input.add_theme_font_size_override("font_size", int(round(16.0 * s)))

	if _footer_hint != null:
		_footer_hint.visible = (not is_small_mobile) and ((not is_mobile) or (_step == 2))
		_footer_hint.add_theme_font_size_override("font_size", int(round(14.0 * s)))
		_update_footer_hint_text()
	if _primary_btn != null:
		var cta_h := (54.0 if is_small_mobile else 46.0) * s
		var cta_fs := int(round((17.0 if is_small_mobile else 16.0) * s))
		_primary_btn.custom_minimum_size = Vector2((0.0 if is_small_mobile else 196.0) * s, cta_h)
		_primary_btn.add_theme_font_size_override("font_size", cta_fs)
		if is_small_mobile or (is_mobile and _step == 1):
			_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			_primary_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if _back_btn != null:
		var back_h := (54.0 if is_small_mobile else 46.0) * s
		_back_btn.custom_minimum_size = Vector2((96.0 if is_small_mobile else 108.0) * s, back_h)
		_back_btn.add_theme_font_size_override("font_size", int(round(15.0 * s)))
	if _skip_btn != null:
		_skip_btn.custom_minimum_size = Vector2((108.0 if is_small_mobile else 116.0) * s, (44.0 if is_small_mobile else 36.0) * s)
		_skip_btn.add_theme_font_size_override("font_size", int(round((14.0 if is_small_mobile else 13.0) * s)))
