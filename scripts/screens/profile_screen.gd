class_name ProfileScreen
extends Control

# Multi-profile learner switcher, preferences (Daily XP Goal, Companion, Sight-Reading,
# Free Explore, Quick Setup), Family Cloud Sync, and profile creator.

signal closed
signal quick_setup_requested

const UI_SCALE_CHOICES := [
	{
		"mode": "auto",
		"label": "Auto",
		"desc": "Recommended crisp size matched to your screen density.",
		"color": UITheme.GREEN,
	},
	{
		"mode": "large",
		"label": "Large",
		"desc": "Larger text and buttons (+12%) for easier reading.",
		"color": UITheme.BLUE,
	},
	{
		"mode": "xlarge",
		"label": "XL",
		"desc": "Extra-large display (+22%) for maximum comfort.",
		"color": UITheme.PURPLE,
	},
]

const GOAL_CHOICES := [
	{"xp": 30, "label": "30 XP · 5m", "color": UITheme.TEAL},
	{"xp": 50, "label": "50 XP · 10m", "color": UITheme.GREEN},
	{"xp": 100, "label": "100 XP · 15m", "color": UITheme.ORANGE},
]

const COMPANION_CHOICES := [
	{"id": "pip", "label": "Pip", "sub": "Music Cat", "color": UITheme.RED},
	{"id": "bramble", "label": "Bramble", "sub": "Woodland Spirit", "color": UITheme.GREEN},
	{"id": "sootie", "label": "Sootie", "sub": "Star-Dust Sprite", "color": UITheme.PURPLE},
	{"id": "ember", "label": "Ember", "sub": "Hearth Flame", "color": UITheme.ORANGE},
	{"id": "mochi", "label": "Mochi", "sub": "Leaf Guardian", "color": UITheme.TEAL},
	{"id": "koda", "label": "Koda", "sub": "Echo Spirit", "color": UITheme.BLUE},
]

const CUE_STAGE_CHOICES := [
	{
		"stage": AppState.CUE_STAGE_GUIDED,
		"label": "Guided (Colors)",
		"desc": "Rainbow note colors, note labels & on-screen instrument guides.",
		"color": UITheme.GREEN,
	},
	{
		"stage": AppState.CUE_STAGE_BRIDGE,
		"label": "Bridge (Black Ink)",
		"desc": "Classic black-ink sheet music while keeping your instrument guide visible.",
		"color": UITheme.BLUE,
	},
	{
		"stage": AppState.CUE_STAGE_SIGHT_READ,
		"label": "Sight-Read (Staff Only)",
		"desc": "Real black-ink sheet music only — hides keyboards & finger guides.",
		"color": UITheme.PURPLE,
	},
]

const MIX_VOLUME_STEPS: Array[float] = [0.0, 0.25, 0.5, 0.7, 0.85, 1.0, 1.2]

const PRACTICE_INPUT_CHOICES := [
	{
		"mode": "touch",
		"label": "On-Screen Touch",
		"desc": "Tap the on-screen keys & fretboards — multi-touch chords, roll chords & 1-tap guides.",
		"color": UITheme.TEAL,
	},
	{
		"mode": "mic",
		"label": "Real Instrument (Mic)",
		"desc": "Play your real instrument into the mic — arpeggio chord checks & a bigger sheet-music stand.",
		"color": UITheme.ROSE,
	},
	{
		"mode": "midi",
		"label": "MIDI Keyboard",
		"desc": "Plug in a USB / Bluetooth MIDI keyboard — zero-latency polyphonic notes & full chords.",
		"color": UITheme.GREEN,
	},
]

const MIX_CHANNEL_DEFS := [
	{"id": "melody", "label": "Guide Melody", "color": UITheme.BLUE},
	{"id": "backing", "label": "Backing Band", "color": UITheme.ORANGE},
	{"id": "metronome", "label": "Metronome", "color": UITheme.TEAL},
]

var _margin: MarginContainer
var _col: VBoxContainer
var _profiles_box: VBoxContainer
var _name_input: LineEdit
var _pref_hdr: BoxContainer
var _safe_insets: Dictionary = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}

# Responsive typography & touch-target registries (upgraded on < 640dp mobile)
var _page_title_lbl: Label
var _card_heading_lbls: Array[Label] = []
var _sub_heading_lbls: Array[Label] = []
var _body_lbls: Array[Label] = []
var _close_btn: Button
var _setup_btn: Button
var _add_profile_btn: Button

var _selected_avatar: String = "pip"
var _selected_instrument: String = MusicTheory.INSTRUMENT_PIANO
var _selected_range: String = "soprano"

var _scale_mode_grid: GridContainer
var _scale_mode_btns: Dictionary = {}
var _scale_mode_desc_lbl: Label

var _goal_grid: GridContainer
var _goal_btns: Dictionary = {}
var _companion_box: GridContainer
var _companion_btns: Dictionary = {}

var _color_keys_btn: Button
var _cue_stage_grid: GridContainer
var _cue_stage_btns: Dictionary = {}
var _cue_stage_desc_lbl: Label
var _practice_mode_grid: GridContainer
var _practice_mode_btns: Dictionary = {}
var _practice_mode_desc_lbl: Label
var _free_explore_btn: Button

var _mix_grid: GridContainer
var _mix_controls: Dictionary = {} # "melody" | "backing" | "metronome" -> {bar, pct_lbl, ch_lbl, minus_btn, plus_btn, color}

var _midi_box: BoxContainer
var _midi_title_lbl: Label
var _midi_badge_pill: PanelContainer
var _midi_badge_lbl: Label
var _midi_status_lbl: Label
var _midi_refresh_btn: Button

var _avatar_btns: Dictionary = {}
var _inst_row: HFlowContainer
var _inst_btns: Dictionary = {}
var _range_btns: Dictionary = {}

var _cloud_status_lbl: Label
var _cloud_signin_btn: Button
var _cloud_cancel_btn: Button
var _cloud_callback_row: BoxContainer
var _cloud_callback_input: LineEdit
var _cloud_callback_btn: Button
var _cloud_sync_btn: Button
var _cloud_signout_btn: Button

# --- Offline Backup & Restore (zero Firebase required) ---
var _backup_copy_btn: Button
var _backup_restore_toggle_btn: Button
var _backup_status_lbl: Label
var _backup_restore_box: VBoxContainer
var _backup_json_input: TextEdit
var _backup_merge_btn: Button
var _backup_cancel_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not MidiInputEngine.devices_changed.is_connected(_on_midi_devices_changed):
		MidiInputEngine.devices_changed.connect(_on_midi_devices_changed)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	refresh()


func _exit_tree() -> void:
	if MidiInputEngine.devices_changed.is_connected(_on_midi_devices_changed):
		MidiInputEngine.devices_changed.disconnect(_on_midi_devices_changed)


func set_safe_insets(insets: Dictionary) -> void:
	_safe_insets = {
		"top": float(insets.get("top", 0.0)),
		"bottom": float(insets.get("bottom", 0.0)),
		"left": float(insets.get("left", 0.0)),
		"right": float(insets.get("right", 0.0)),
	}
	_update_responsive_layout()


func _is_mobile_vp() -> bool:
	var vp_w := size.x
	if vp_w <= 1.0:
		vp_w = get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0
	return UITheme.is_mobile(vp_w)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 20)
	_margin.add_theme_constant_override("margin_right", 20)
	_margin.add_theme_constant_override("margin_top", 16)
	_margin.add_theme_constant_override("margin_bottom", 28)
	center.add_child(_margin)

	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 16)
	_margin.add_child(_col)

	# --- HEADER ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_col.add_child(header)

	_page_title_lbl = UITheme.make_heading("Profiles & Settings", 24, UITheme.TEXT_DARK)
	_page_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_page_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "Done"
	_close_btn.custom_minimum_size = Vector2(92, 48)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_close_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	_close_btn.pressed.connect(func(): closed.emit())
	header.add_child(_close_btn)

	# --- CARD 1: SWITCH PLAYER ---
	var list_card := PanelContainer.new()
	list_card.add_theme_stylebox_override("panel", UITheme.make_card_style())
	_col.add_child(list_card)

	var list_inner := VBoxContainer.new()
	list_inner.add_theme_constant_override("separation", 10)
	list_card.add_child(list_inner)
	var switch_hdr := UITheme.make_heading("Switch Player", 18, UITheme.TEXT_DARK)
	_card_heading_lbls.append(switch_hdr)
	list_inner.add_child(switch_hdr)

	_profiles_box = VBoxContainer.new()
	_profiles_box.add_theme_constant_override("separation", 8)
	list_inner.add_child(_profiles_box)

	# --- CARD 2: ACTIVE PLAYER PREFERENCES ---
	var settings_card := PanelContainer.new()
	settings_card.add_theme_stylebox_override("panel", UITheme.make_card_style())
	_col.add_child(settings_card)

	var set_v := VBoxContainer.new()
	set_v.add_theme_constant_override("separation", 12)
	settings_card.add_child(set_v)

	_pref_hdr = BoxContainer.new()
	_pref_hdr.vertical = false
	_pref_hdr.add_theme_constant_override("separation", 8)
	set_v.add_child(_pref_hdr)

	var pref_title := UITheme.make_heading("Active Player Preferences", 18, UITheme.TEXT_DARK)
	pref_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pref_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card_heading_lbls.append(pref_title)
	_pref_hdr.add_child(pref_title)

	_setup_btn = Button.new()
	_setup_btn.text = "Run Quick Setup"
	_setup_btn.custom_minimum_size = Vector2(0, 42)
	_setup_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_setup_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14, 12)
	_setup_btn.pressed.connect(func():
		AudioEngine.play_sfx_tap()
		quick_setup_requested.emit()
	)
	_pref_hdr.add_child(_setup_btn)

	# Display & Text Size selector (Auto / Large / XL)
	var scale_panel := PanelContainer.new()
	scale_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scale_sb := StyleBoxFlat.new()
	scale_sb.bg_color = UITheme.BG_SUBTLE
	scale_sb.border_color = UITheme.BORDER_HAIRLINE
	scale_sb.set_border_width_all(1)
	scale_sb.set_corner_radius_all(14)
	scale_sb.anti_aliasing = true
	scale_sb.content_margin_left = 12
	scale_sb.content_margin_right = 12
	scale_sb.content_margin_top = 10
	scale_sb.content_margin_bottom = 10
	scale_panel.add_theme_stylebox_override("panel", scale_sb)
	set_v.add_child(scale_panel)

	var scale_v := VBoxContainer.new()
	scale_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_v.add_theme_constant_override("separation", 8)
	scale_panel.add_child(scale_v)

	var scale_hdr := UITheme.make_heading("Display & Text Size", 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(scale_hdr)
	scale_v.add_child(scale_hdr)

	_scale_mode_desc_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_body_lbls.append(_scale_mode_desc_lbl)
	scale_v.add_child(_scale_mode_desc_lbl)

	_scale_mode_grid = GridContainer.new()
	_scale_mode_grid.columns = 3
	_scale_mode_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_mode_grid.add_theme_constant_override("h_separation", 8)
	_scale_mode_grid.add_theme_constant_override("v_separation", 8)
	scale_v.add_child(_scale_mode_grid)

	for raw_sc in UI_SCALE_CHOICES:
		var sc: Dictionary = raw_sc
		var mode_id: String = str(sc["mode"])
		var b := Button.new()
		b.text = str(sc["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(func():
			AppState.set_ui_scale_mode(mode_id)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
		)
		_scale_mode_btns[mode_id] = {
			"btn": b,
			"color": sc["color"],
			"desc": str(sc["desc"]),
		}
		_scale_mode_grid.add_child(b)

	# Daily XP Goal selector
	var goal_v := VBoxContainer.new()
	goal_v.add_theme_constant_override("separation", 6)
	set_v.add_child(goal_v)
	var goal_lbl := UITheme.make_label("Daily Practice Goal", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(goal_lbl)
	goal_v.add_child(goal_lbl)

	_goal_grid = GridContainer.new()
	_goal_grid.columns = 3
	_goal_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_grid.add_theme_constant_override("h_separation", 8)
	_goal_grid.add_theme_constant_override("v_separation", 8)
	goal_v.add_child(_goal_grid)

	for raw_g in GOAL_CHOICES:
		var g: Dictionary = raw_g
		var gxp: int = int(g["xp"])
		var b := Button.new()
		b.text = str(g["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(func():
			AppState.set_daily_xp_goal(gxp)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
		)
		_goal_btns[gxp] = {"btn": b, "color": g["color"]}
		_goal_grid.add_child(b)

	# Companion selector (6 original storybook companions!)
	var comp_v := VBoxContainer.new()
	comp_v.add_theme_constant_override("separation", 6)
	set_v.add_child(comp_v)
	var comp_lbl := UITheme.make_label("Musical Companion (6 Storybook Friends)", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(comp_lbl)
	comp_v.add_child(comp_lbl)

	_companion_box = GridContainer.new()
	_companion_box.columns = 3
	_companion_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_companion_box.add_theme_constant_override("h_separation", 8)
	_companion_box.add_theme_constant_override("v_separation", 8)
	comp_v.add_child(_companion_box)

	for raw_c in COMPANION_CHOICES:
		var c: Dictionary = raw_c
		var cid: String = str(c["id"])
		var ccol: Color = c["color"] as Color
		var b := Button.new()
		b.text = ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(func():
			AppState.set_companion_id(cid)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
		)
		_companion_box.add_child(b)

		var c_pad := MarginContainer.new()
		c_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c_pad.add_theme_constant_override("margin_left", 10)
		c_pad.add_theme_constant_override("margin_right", 10)
		b.add_child(c_pad)

		var c_hb := HBoxContainer.new()
		c_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		c_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c_hb.add_theme_constant_override("separation", 8)
		c_pad.add_child(c_hb)

		var av := AvatarBadgeWidget.new()
		av.set_avatar(cid, 30.0)
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c_hb.add_child(av)

		var nm := Label.new()
		nm.text = "%s · %s" % [str(c["label"]), str(c["sub"])]
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.add_theme_font_override("font", UITheme.get_display_font())
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		c_hb.add_child(nm)

		_companion_btns[cid] = {"btn": b, "lbl": nm, "color": ccol}

	# 3-Stage Reading Scaffolding selector (Guided -> Bridge -> Sight-Read)
	var cue_panel := PanelContainer.new()
	cue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cue_sb := StyleBoxFlat.new()
	cue_sb.bg_color = UITheme.BG_SUBTLE
	cue_sb.border_color = UITheme.BORDER_HAIRLINE
	cue_sb.set_border_width_all(1)
	cue_sb.set_corner_radius_all(14)
	cue_sb.anti_aliasing = true
	cue_sb.content_margin_left = 12
	cue_sb.content_margin_right = 12
	cue_sb.content_margin_top = 10
	cue_sb.content_margin_bottom = 10
	cue_panel.add_theme_stylebox_override("panel", cue_sb)
	set_v.add_child(cue_panel)

	var cue_v := VBoxContainer.new()
	cue_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cue_v.add_theme_constant_override("separation", 8)
	cue_panel.add_child(cue_v)

	var cue_hdr := UITheme.make_heading("Reading Scaffolding (3-Stage Sheet Cues)", 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(cue_hdr)
	cue_v.add_child(cue_hdr)
	_cue_stage_desc_lbl = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	_body_lbls.append(_cue_stage_desc_lbl)
	cue_v.add_child(_cue_stage_desc_lbl)

	_cue_stage_grid = GridContainer.new()
	_cue_stage_grid.columns = 3
	_cue_stage_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cue_stage_grid.add_theme_constant_override("h_separation", 8)
	_cue_stage_grid.add_theme_constant_override("v_separation", 8)
	cue_v.add_child(_cue_stage_grid)

	for raw_cs in CUE_STAGE_CHOICES:
		var cs: Dictionary = raw_cs
		var st_idx: int = int(cs["stage"])
		var b := Button.new()
		b.text = str(cs["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(func():
			AppState.set_cue_stage(st_idx)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
		)
		_cue_stage_btns[st_idx] = {
			"btn": b,
			"color": cs["color"],
			"desc": str(cs["desc"]),
		}
		_cue_stage_grid.add_child(b)

	# Practice Setup selector (On-Screen Touch | Real Instrument (Mic) | MIDI Keyboard)
	var pm_panel := PanelContainer.new()
	pm_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pm_sb := StyleBoxFlat.new()
	pm_sb.bg_color = UITheme.BG_SUBTLE
	pm_sb.border_color = UITheme.BORDER_HAIRLINE
	pm_sb.set_border_width_all(1)
	pm_sb.set_corner_radius_all(14)
	pm_sb.anti_aliasing = true
	pm_sb.content_margin_left = 12
	pm_sb.content_margin_right = 12
	pm_sb.content_margin_top = 10
	pm_sb.content_margin_bottom = 10
	pm_panel.add_theme_stylebox_override("panel", pm_sb)
	set_v.add_child(pm_panel)

	var pm_v := VBoxContainer.new()
	pm_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pm_v.add_theme_constant_override("separation", 8)
	pm_panel.add_child(pm_v)

	var pm_hdr := UITheme.make_heading("Practice Setup (How You Play)", 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(pm_hdr)
	pm_v.add_child(pm_hdr)
	_practice_mode_desc_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_body_lbls.append(_practice_mode_desc_lbl)
	pm_v.add_child(_practice_mode_desc_lbl)

	_practice_mode_grid = GridContainer.new()
	_practice_mode_grid.columns = 3
	_practice_mode_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_mode_grid.add_theme_constant_override("h_separation", 8)
	_practice_mode_grid.add_theme_constant_override("v_separation", 8)
	pm_v.add_child(_practice_mode_grid)

	for raw_pm in PRACTICE_INPUT_CHOICES:
		var pm: Dictionary = raw_pm
		var pm_id: String = str(pm["mode"])
		var b := Button.new()
		b.text = str(pm["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(func():
			AppState.set_practice_input_mode(pm_id)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
		)
		_practice_mode_btns[pm_id] = {
			"btn": b,
			"color": pm["color"],
			"desc": str(pm["desc"]),
		}
		_practice_mode_grid.add_child(b)

	# High-contrast unmistakable toggle rows (44px touch targets)
	_color_keys_btn = _add_toggle_row(
		set_v,
		"Rainbow Note Colors",
		"Color-coded piano keys & sheet noteheads in Guided stage — great for beginners and learners!",
		func(on: bool):
			AppState.set_color_keys_enabled(on)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
	)

	_free_explore_btn = _add_toggle_row(
		set_v,
		"Free Explore Mode (Unlock All Lessons)",
		"Unlock every curriculum unit immediately — ideal for parents, teachers & explorers.",
		func(on: bool):
			AppState.set_free_explore_mode(on)
			AudioEngine.play_sfx_tap()
			_refresh_pref_controls()
	)

	# Audio Balance Mix Row (Guide Melody, Backing Band, Metronome)
	var mix_panel := PanelContainer.new()
	mix_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mix_sb := StyleBoxFlat.new()
	mix_sb.bg_color = UITheme.BG_SUBTLE
	mix_sb.border_color = UITheme.BORDER_HAIRLINE
	mix_sb.set_border_width_all(1)
	mix_sb.set_corner_radius_all(14)
	mix_sb.anti_aliasing = true
	mix_sb.content_margin_left = 12
	mix_sb.content_margin_right = 12
	mix_sb.content_margin_top = 10
	mix_sb.content_margin_bottom = 10
	mix_panel.add_theme_stylebox_override("panel", mix_sb)
	set_v.add_child(mix_panel)

	var mix_v := VBoxContainer.new()
	mix_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mix_v.add_theme_constant_override("separation", 8)
	mix_panel.add_child(mix_v)

	var mix_hdr := UITheme.make_heading("Audio Balance Mix", 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(mix_hdr)
	mix_v.add_child(mix_hdr)
	var mix_desc := UITheme.make_label("Fine-tune Guide Melody, Backing Band, and Metronome levels independently.", 12, UITheme.TEXT_MUTED)
	_body_lbls.append(mix_desc)
	mix_v.add_child(mix_desc)

	_mix_grid = GridContainer.new()
	_mix_grid.columns = 3
	_mix_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mix_grid.add_theme_constant_override("h_separation", 8)
	_mix_grid.add_theme_constant_override("v_separation", 8)
	mix_v.add_child(_mix_grid)

	for raw_ch in MIX_CHANNEL_DEFS:
		var ch: Dictionary = raw_ch
		var cid: String = str(ch["id"])
		var ccol: Color = ch["color"] as Color
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb := StyleBoxFlat.new()
		csb.bg_color = UITheme.BG_SURFACE
		csb.border_color = UITheme.BORDER_HAIRLINE
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(12)
		csb.anti_aliasing = true
		csb.content_margin_left = 10
		csb.content_margin_right = 10
		csb.content_margin_top = 8
		csb.content_margin_bottom = 8
		cell.add_theme_stylebox_override("panel", csb)
		_mix_grid.add_child(cell)

		var cv_ch := VBoxContainer.new()
		cv_ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv_ch.add_theme_constant_override("separation", 6)
		cell.add_child(cv_ch)

		var ch_top := HBoxContainer.new()
		ch_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch_top.add_theme_constant_override("separation", 6)
		cv_ch.add_child(ch_top)

		var ch_lbl := UITheme.make_heading(str(ch["label"]), 13, UITheme.TEXT_DARK)
		ch_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		ch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch_top.add_child(ch_lbl)

		var pct_lbl := Label.new()
		pct_lbl.text = "100%"
		pct_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		pct_lbl.add_theme_font_override("font", UITheme.get_display_font())
		pct_lbl.add_theme_font_size_override("font_size", 12)
		pct_lbl.add_theme_color_override("font_color", ccol.darkened(0.12))
		ch_top.add_child(pct_lbl)

		var ctrl_hb := HBoxContainer.new()
		ctrl_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ctrl_hb.add_theme_constant_override("separation", 6)
		cv_ch.add_child(ctrl_hb)

		var minus_btn := Button.new()
		minus_btn.text = "−"
		minus_btn.custom_minimum_size = Vector2(36, 36)
		UITheme.style_soft_button(minus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 16, 10)
		minus_btn.pressed.connect(func(): _step_mix_channel(cid, -1))
		ctrl_hb.add_child(minus_btn)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 120.0
		bar.value = 100.0
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(48, 12)
		UITheme.style_progress_bar(bar, ccol)
		ctrl_hb.add_child(bar)

		var plus_btn := Button.new()
		plus_btn.text = "+"
		plus_btn.custom_minimum_size = Vector2(36, 36)
		UITheme.style_soft_button(plus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 16, 10)
		plus_btn.pressed.connect(func(): _step_mix_channel(cid, 1))
		ctrl_hb.add_child(plus_btn)

		_mix_controls[cid] = {
			"bar": bar,
			"pct_lbl": pct_lbl,
			"ch_lbl": ch_lbl,
			"minus_btn": minus_btn,
			"plus_btn": plus_btn,
			"color": ccol,
		}

	# USB / Bluetooth MIDI Keyboard Status Row
	var midi_panel := PanelContainer.new()
	midi_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var midi_sb := StyleBoxFlat.new()
	midi_sb.bg_color = UITheme.BG_SUBTLE
	midi_sb.border_color = UITheme.BORDER_HAIRLINE
	midi_sb.set_border_width_all(1)
	midi_sb.set_corner_radius_all(14)
	midi_sb.anti_aliasing = true
	midi_sb.content_margin_left = 12
	midi_sb.content_margin_right = 12
	midi_sb.content_margin_top = 10
	midi_sb.content_margin_bottom = 10
	midi_panel.add_theme_stylebox_override("panel", midi_sb)
	set_v.add_child(midi_panel)

	_midi_box = BoxContainer.new()
	_midi_box.vertical = false
	_midi_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_midi_box.add_theme_constant_override("separation", 10)
	midi_panel.add_child(_midi_box)

	var midi_tv := VBoxContainer.new()
	midi_tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	midi_tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	midi_tv.add_theme_constant_override("separation", 4)
	_midi_box.add_child(midi_tv)

	var midi_hdr := HFlowContainer.new()
	midi_hdr.add_theme_constant_override("h_separation", 8)
	midi_hdr.add_theme_constant_override("v_separation", 4)
	midi_tv.add_child(midi_hdr)

	_midi_title_lbl = UITheme.make_heading("USB / Bluetooth MIDI Keyboard", 15, UITheme.TEXT_DARK)
	_midi_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_sub_heading_lbls.append(_midi_title_lbl)
	midi_hdr.add_child(_midi_title_lbl)

	_midi_badge_pill = UITheme.make_pill("Offline", Color("#E5DCCB"), UITheme.TEXT_MUTED, 11)
	_midi_badge_lbl = _midi_badge_pill.get_child(0) as Label
	midi_hdr.add_child(_midi_badge_pill)

	_midi_status_lbl = UITheme.make_label(
		"No MIDI keyboard detected — plug in USB-C or pair Bluetooth MIDI and tap Refresh",
		12,
		UITheme.TEXT_MUTED
	)
	_body_lbls.append(_midi_status_lbl)
	midi_tv.add_child(_midi_status_lbl)

	_midi_refresh_btn = Button.new()
	_midi_refresh_btn.text = "Refresh MIDI"
	_midi_refresh_btn.custom_minimum_size = Vector2(126, 40)
	_midi_refresh_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_midi_refresh_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
	_midi_refresh_btn.pressed.connect(_on_refresh_midi_pressed)
	_midi_box.add_child(_midi_refresh_btn)

	# --- CARD 3: OFFLINE-FIRST FAMILY CLOUD SYNC (PURE FIREBASE GOOGLE SIGN-IN ONLY) ---
	var cloud_card := PanelContainer.new()
	cloud_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SKY_TINT, UITheme.BLUE, 18, true))
	_col.add_child(cloud_card)

	var clv := VBoxContainer.new()
	clv.add_theme_constant_override("separation", 10)
	cloud_card.add_child(clv)
	var cloud_hdr := UITheme.make_heading("Family Cloud Sync (Google via Firebase)", 18, UITheme.TEXT_DARK)
	_card_heading_lbls.append(cloud_hdr)
	clv.add_child(cloud_hdr)
	_cloud_status_lbl = UITheme.make_label("Offline Only — all learner profiles save locally on this device.", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(_cloud_status_lbl)
	clv.add_child(_cloud_status_lbl)

	var cl_row := HFlowContainer.new()
	cl_row.add_theme_constant_override("h_separation", 8)
	cl_row.add_theme_constant_override("v_separation", 8)
	clv.add_child(cl_row)

	_cloud_signin_btn = Button.new()
	_cloud_signin_btn.text = "Sign in with Google"
	_cloud_signin_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_button(_cloud_signin_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_cloud_signin_btn.pressed.connect(func(): CloudSync.start_google_sign_in())
	cl_row.add_child(_cloud_signin_btn)

	_cloud_cancel_btn = Button.new()
	_cloud_cancel_btn.text = "Cancel"
	_cloud_cancel_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_soft_button(_cloud_cancel_btn, UITheme.BG_SURFACE, UITheme.TEXT_MUTED, 13, 12)
	_cloud_cancel_btn.pressed.connect(func(): CloudSync.cancel_pending_sign_in())
	cl_row.add_child(_cloud_cancel_btn)

	_cloud_sync_btn = Button.new()
	_cloud_sync_btn.text = "Sync Now"
	_cloud_sync_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_button(_cloud_sync_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_cloud_sync_btn.pressed.connect(func(): CloudSync.sync_now())
	cl_row.add_child(_cloud_sync_btn)

	_cloud_signout_btn = Button.new()
	_cloud_signout_btn.text = "Sign Out"
	_cloud_signout_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_outline_button(_cloud_signout_btn, UITheme.RED, UITheme.RED, 14)
	_cloud_signout_btn.pressed.connect(func(): CloudSync.sign_out())
	cl_row.add_child(_cloud_signout_btn)

	# Shown ONLY while a browser sign-in is pending, as a fallback if mobile/browser cannot auto-redirect
	_cloud_callback_row = BoxContainer.new()
	_cloud_callback_row.vertical = false
	_cloud_callback_row.visible = false
	_cloud_callback_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_callback_row.add_theme_constant_override("separation", 8)
	clv.add_child(_cloud_callback_row)

	_cloud_callback_input = LineEdit.new()
	_cloud_callback_input.placeholder_text = "Optional fallback: paste browser redirect URL here if it didn't return automatically..."
	_cloud_callback_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_callback_input.custom_minimum_size = Vector2(200, 40)
	_cloud_callback_input.add_theme_font_override("font", UITheme.get_body_font())
	_cloud_callback_input.add_theme_font_size_override("font_size", 13)
	_cloud_callback_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_cloud_callback_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_cloud_callback_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 12, 1, 0))
	_cloud_callback_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.GREEN, 12, 2, 0))
	_cloud_callback_row.add_child(_cloud_callback_input)

	_cloud_callback_btn = Button.new()
	_cloud_callback_btn.text = "Complete Sign-In"
	_cloud_callback_btn.custom_minimum_size = Vector2(146, 40)
	UITheme.style_button(_cloud_callback_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 13)
	_cloud_callback_btn.pressed.connect(func():
		CloudSync.complete_google_sign_in_from_uri(_cloud_callback_input.text)
	)
	_cloud_callback_row.add_child(_cloud_callback_btn)

	CloudSync.auth_changed.connect(func(_st): _refresh_cloud_ui())
	CloudSync.sync_finished.connect(func(_ok, _msg): _refresh_cloud_ui())

	# Compact Offline Backup & Restore section (100% offline, zero Firebase needed!)
	var backup_panel := PanelContainer.new()
	backup_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var backup_sb := StyleBoxFlat.new()
	backup_sb.bg_color = UITheme.BG_SURFACE
	backup_sb.border_color = UITheme.BORDER_HAIRLINE
	backup_sb.set_border_width_all(1)
	backup_sb.set_corner_radius_all(14)
	backup_sb.anti_aliasing = true
	backup_sb.content_margin_left = 12
	backup_sb.content_margin_right = 12
	backup_sb.content_margin_top = 10
	backup_sb.content_margin_bottom = 10
	backup_panel.add_theme_stylebox_override("panel", backup_sb)
	clv.add_child(backup_panel)

	var backup_v := VBoxContainer.new()
	backup_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backup_v.add_theme_constant_override("separation", 8)
	backup_panel.add_child(backup_v)

	var backup_hdr := UITheme.make_heading("Offline Backup & Restore", 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(backup_hdr)
	backup_v.add_child(backup_hdr)
	var backup_desc := UITheme.make_label("Copy or merge your save JSON across devices anytime — works 100% offline with zero account setup.", 12, UITheme.TEXT_MUTED)
	_body_lbls.append(backup_desc)
	backup_v.add_child(backup_desc)

	var backup_btn_row := HFlowContainer.new()
	backup_btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backup_btn_row.add_theme_constant_override("h_separation", 8)
	backup_btn_row.add_theme_constant_override("v_separation", 8)
	backup_v.add_child(backup_btn_row)

	_backup_copy_btn = Button.new()
	_backup_copy_btn.text = "Copy Backup Code"
	_backup_copy_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_backup_copy_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
	_backup_copy_btn.pressed.connect(_on_copy_backup_code)
	backup_btn_row.add_child(_backup_copy_btn)

	_backup_restore_toggle_btn = Button.new()
	_backup_restore_toggle_btn.text = "Restore / Merge Backup"
	_backup_restore_toggle_btn.toggle_mode = true
	_backup_restore_toggle_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_backup_restore_toggle_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13, 12)
	_backup_restore_toggle_btn.toggled.connect(_on_restore_backup_toggled)
	backup_btn_row.add_child(_backup_restore_toggle_btn)

	_backup_status_lbl = UITheme.make_label("", 12, UITheme.GREEN_SHADOW)
	_backup_status_lbl.visible = false
	backup_v.add_child(_backup_status_lbl)

	_backup_restore_box = VBoxContainer.new()
	_backup_restore_box.visible = false
	_backup_restore_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backup_restore_box.add_theme_constant_override("separation", 8)
	backup_v.add_child(_backup_restore_box)

	_backup_json_input = TextEdit.new()
	_backup_json_input.placeholder_text = "Paste your Mulingo backup JSON here (merges conflict-free without losing local progress)..."
	_backup_json_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_backup_json_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backup_json_input.custom_minimum_size = Vector2(0, 96)
	_backup_json_input.add_theme_font_override("font", UITheme.get_body_font())
	_backup_json_input.add_theme_font_size_override("font_size", 12)
	_backup_json_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_backup_json_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_backup_json_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 10, 1, 0))
	_backup_json_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.PURPLE, 10, 2, 0))
	_backup_restore_box.add_child(_backup_json_input)

	var restore_act_row := HFlowContainer.new()
	restore_act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restore_act_row.add_theme_constant_override("h_separation", 8)
	restore_act_row.add_theme_constant_override("v_separation", 6)
	_backup_restore_box.add_child(restore_act_row)

	_backup_merge_btn = Button.new()
	_backup_merge_btn.text = "Merge Backup JSON"
	_backup_merge_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_backup_merge_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 13, 12)
	_backup_merge_btn.pressed.connect(_on_merge_backup_pressed)
	restore_act_row.add_child(_backup_merge_btn)

	_backup_cancel_btn = Button.new()
	_backup_cancel_btn.text = "Cancel"
	_backup_cancel_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_backup_cancel_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13, 12)
	_backup_cancel_btn.pressed.connect(func():
		_set_restore_backup_open(false)
	)
	restore_act_row.add_child(_backup_cancel_btn)

	# --- CARD 4: CREATE NEW LEARNER PROFILE ---
	var create_card := PanelContainer.new()
	create_card.add_theme_stylebox_override("panel", UITheme.make_card_style())
	_col.add_child(create_card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	create_card.add_child(cv)
	var create_hdr := UITheme.make_heading("Add a New Learner Profile", 18, UITheme.TEXT_DARK)
	_card_heading_lbls.append(create_hdr)
	cv.add_child(create_hdr)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter learner's name (e.g., Leo, Maya)..."
	_name_input.custom_minimum_size = Vector2(0, 48)
	_name_input.add_theme_font_override("font", UITheme.get_body_font())
	_name_input.add_theme_font_size_override("font_size", 16)
	_name_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_name_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_name_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 12, 1, 0))
	_name_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BLUE, 12, 2, 0))
	cv.add_child(_name_input)

	var av_lbl := UITheme.make_label("Pick an Avatar:", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(av_lbl)
	cv.add_child(av_lbl)
	var av_row := HFlowContainer.new()
	av_row.add_theme_constant_override("h_separation", 8)
	av_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(av_row)
	for raw_a in AppState.AVATARS:
		var a: Dictionary = raw_a
		var aid: String = str(a["id"])
		var short_name := str(a["label"]).split(" ")[0]
		var b := Button.new()
		b.text = ""
		b.custom_minimum_size = Vector2(108, 44)
		b.pressed.connect(func():
			_selected_avatar = aid
			AudioEngine.play_sfx_tap()
			_refresh_picker_styles()
		)
		av_row.add_child(b)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		b.add_child(hb)

		var badge := AvatarBadgeWidget.new()
		badge.set_avatar(aid, 28.0)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(badge)

		var lbl := Label.new()
		lbl.text = short_name
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", UITheme.get_display_font())
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		hb.add_child(lbl)

		_avatar_btns[aid] = {"btn": b, "lbl": lbl, "color": a["color"]}

	var inst_pick_lbl := UITheme.make_label("Starting Instrument (changeable anytime):", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(inst_pick_lbl)
	cv.add_child(inst_pick_lbl)
	_inst_row = HFlowContainer.new()
	_inst_row.add_theme_constant_override("h_separation", 8)
	_inst_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(_inst_row)
	_rebuild_instrument_picker()

	var rng_pick_lbl := UITheme.make_label("Singing Voice Range:", 14, UITheme.TEXT_MUTED)
	_body_lbls.append(rng_pick_lbl)
	cv.add_child(rng_pick_lbl)
	var rng_row := HFlowContainer.new()
	rng_row.add_theme_constant_override("h_separation", 8)
	rng_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(rng_row)
	for rid in ["soprano", "alto", "low"]:
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var b := Button.new()
		b.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["label"])]
		b.custom_minimum_size = Vector2(0, 44)
		var range_id: String = str(rid)
		b.pressed.connect(func():
			_selected_range = range_id
			AudioEngine.play_sfx_tap()
			_refresh_picker_styles()
		)
		_range_btns[range_id] = b
		rng_row.add_child(b)

	_add_profile_btn = Button.new()
	_add_profile_btn.text = "+ Create Learner Profile"
	_add_profile_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_button(_add_profile_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)
	_add_profile_btn.pressed.connect(_on_create_profile)
	cv.add_child(_add_profile_btn)


func _add_toggle_row(parent: Control, title_txt: String, desc_txt: String, on_changed: Callable) -> Button:
	var row_panel := PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.BG_SUBTLE
	sb.border_color = UITheme.BORDER_HAIRLINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.anti_aliasing = true
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	row_panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(row_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row_panel.add_child(hb)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	hb.add_child(tv)

	var t_lbl := UITheme.make_heading(title_txt, 15, UITheme.TEXT_DARK)
	_sub_heading_lbls.append(t_lbl)
	tv.add_child(t_lbl)
	var d_lbl := UITheme.make_label(desc_txt, 12, UITheme.TEXT_MUTED)
	_body_lbls.append(d_lbl)
	tv.add_child(d_lbl)

	var pill_btn := Button.new()
	pill_btn.toggle_mode = true
	pill_btn.custom_minimum_size = Vector2(82, 48)
	pill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill_btn.toggled.connect(on_changed)
	hb.add_child(pill_btn)

	return pill_btn


func _style_toggle_pill(btn: Button, on: bool) -> void:
	if btn == null:
		return
	var is_mob := _is_mobile_vp()
	btn.set_pressed_no_signal(on)
	btn.text = "ON" if on else "OFF"
	btn.custom_minimum_size = Vector2(84 if is_mob else 78, UITheme.MOBILE_MIN_TOUCH if is_mob else 44)
	if on:
		UITheme.style_button(btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if is_mob else 14, 12)
	else:
		UITheme.style_soft_button(btn, Color("#E5DCCB"), UITheme.TEXT_MUTED, 15 if is_mob else 14, 12)


func _update_responsive_layout() -> void:
	if _margin == null:
		return
	var vp_w := size.x
	if vp_w <= 1.0:
		vp_w = get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0

	var is_mobile := UITheme.is_mobile(vp_w)
	var is_narrow_mobile := vp_w < 420.0
	var safe_l: int = int(round(float(_safe_insets.get("left", 0.0))))
	var safe_r: int = int(round(float(_safe_insets.get("right", 0.0))))
	var safe_t: int = int(round(float(_safe_insets.get("top", 0.0))))
	var safe_b: int = int(round(float(_safe_insets.get("bottom", 0.0))))

	var pad := 8 if is_narrow_mobile else (10 if is_mobile else 20)
	_margin.add_theme_constant_override("margin_left", pad + safe_l)
	_margin.add_theme_constant_override("margin_right", pad + safe_r)
	_margin.add_theme_constant_override("margin_top", (12 if is_mobile else 16) + safe_t)
	_margin.add_theme_constant_override("margin_bottom", (24 if is_mobile else 28) + safe_b)
	var avail_w := maxf(296.0, vp_w - float(safe_l + safe_r))
	var target_w := minf(maxf(296.0, avail_w - (8.0 if is_narrow_mobile else 12.0)), 860.0)
	_margin.custom_minimum_size = Vector2(target_w, 0)

	# Responsive typography bump on mobile (< 640dp)
	var btn_h: int = UITheme.MOBILE_MIN_TOUCH if is_mobile else 42
	var btn_fs: int = 15 if is_mobile else 14
	if _page_title_lbl != null:
		_page_title_lbl.add_theme_font_size_override("font_size", 22 if is_mobile else 24)
	for h_lbl in _card_heading_lbls:
		if is_instance_valid(h_lbl):
			h_lbl.add_theme_font_size_override("font_size", 20 if is_mobile else 18)
	for sh_lbl in _sub_heading_lbls:
		if is_instance_valid(sh_lbl):
			sh_lbl.add_theme_font_size_override("font_size", 16 if is_mobile else 15)
	for b_lbl in _body_lbls:
		if is_instance_valid(b_lbl):
			b_lbl.add_theme_font_size_override("font_size", 15 if is_mobile else 13)
	if _backup_status_lbl != null:
		_backup_status_lbl.add_theme_font_size_override("font_size", 15 if is_mobile else 12)
	if _backup_json_input != null:
		_backup_json_input.add_theme_font_size_override("font_size", 14 if is_mobile else 12)

	if _close_btn != null:
		_close_btn.custom_minimum_size = Vector2(92, btn_h)
		UITheme.style_button(_close_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	if _setup_btn != null:
		_setup_btn.custom_minimum_size = Vector2(0, btn_h if is_mobile else 38)
		UITheme.style_soft_button(_setup_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, btn_fs if is_mobile else 13, 12)
	if _add_profile_btn != null:
		_add_profile_btn.custom_minimum_size = Vector2(0, UITheme.MOBILE_CTA_HEIGHT if is_mobile else 48)
		UITheme.style_button(_add_profile_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)

	if _pref_hdr != null:
		_pref_hdr.vertical = is_narrow_mobile
	if _scale_mode_grid != null:
		_scale_mode_grid.columns = 3
	if _goal_grid != null:
		_goal_grid.columns = 3 if vp_w >= 480.0 else 1
	if _companion_box != null:
		_companion_box.columns = 3 if vp_w >= 720.0 else (2 if vp_w >= 460.0 else 1)
	if _cue_stage_grid != null:
		_cue_stage_grid.columns = 3 if vp_w >= 620.0 else 1
	if _practice_mode_grid != null:
		_practice_mode_grid.columns = 3 if vp_w >= 660.0 else 1
	if _mix_grid != null:
		_mix_grid.columns = 3 if vp_w >= 680.0 else 1
	if _midi_box != null:
		_midi_box.vertical = (vp_w < 540.0)
	if _midi_title_lbl != null:
		_midi_title_lbl.text = "USB / BT MIDI Keyboard" if is_narrow_mobile else "USB / Bluetooth MIDI Keyboard"
		_midi_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	if _midi_refresh_btn != null:
		_midi_refresh_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if vp_w < 540.0 else Control.SIZE_SHRINK_END
		_midi_refresh_btn.custom_minimum_size = Vector2(126, btn_h if is_mobile else 40)
		UITheme.style_soft_button(_midi_refresh_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, btn_fs if is_mobile else 13, 12)
	if _cloud_callback_row != null:
		_cloud_callback_row.vertical = (vp_w < 560.0)
	if _cloud_callback_input != null:
		_cloud_callback_input.custom_minimum_size = Vector2(0 if is_narrow_mobile else 200, btn_h if is_mobile else 40)
		_cloud_callback_input.add_theme_font_size_override("font_size", 15 if is_mobile else 13)
	if _cloud_signin_btn != null:
		_cloud_signin_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_button(_cloud_signin_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, btn_fs)
	if _cloud_cancel_btn != null:
		_cloud_cancel_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_soft_button(_cloud_cancel_btn, UITheme.BG_SURFACE, UITheme.TEXT_MUTED, btn_fs if is_mobile else 13, 12)
	if _cloud_sync_btn != null:
		_cloud_sync_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_button(_cloud_sync_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, btn_fs)
	if _cloud_signout_btn != null:
		_cloud_signout_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_outline_button(_cloud_signout_btn, UITheme.RED, UITheme.RED, btn_fs)
	if _cloud_callback_btn != null:
		_cloud_callback_btn.custom_minimum_size = Vector2(146, btn_h if is_mobile else 40)
		UITheme.style_button(_cloud_callback_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, btn_fs if is_mobile else 13)
	if _backup_copy_btn != null:
		_backup_copy_btn.custom_minimum_size = Vector2(0, btn_h if is_mobile else 40)
		UITheme.style_soft_button(_backup_copy_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, btn_fs if is_mobile else 13, 12)
	if _backup_restore_toggle_btn != null:
		_backup_restore_toggle_btn.custom_minimum_size = Vector2(0, btn_h if is_mobile else 40)
		var restore_open := _backup_restore_box != null and _backup_restore_box.visible
		if restore_open:
			UITheme.style_segmented_button(_backup_restore_toggle_btn, true, UITheme.PURPLE, btn_fs if is_mobile else 13)
		else:
			UITheme.style_soft_button(_backup_restore_toggle_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, btn_fs if is_mobile else 13, 12)
	if _backup_merge_btn != null:
		_backup_merge_btn.custom_minimum_size = Vector2(0, btn_h if is_mobile else 40)
		UITheme.style_button(_backup_merge_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, btn_fs if is_mobile else 13, 12)
	if _backup_cancel_btn != null:
		_backup_cancel_btn.custom_minimum_size = Vector2(0, btn_h if is_mobile else 40)
		UITheme.style_soft_button(_backup_cancel_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, btn_fs if is_mobile else 13, 12)

	for raw_cid in _mix_controls.keys():
		var m_entry: Dictionary = _mix_controls[raw_cid]
		var ch_lbl: Label = m_entry.get("ch_lbl") as Label
		var pct_lbl: Label = m_entry.get("pct_lbl") as Label
		var minus_btn: Button = m_entry.get("minus_btn") as Button
		var plus_btn: Button = m_entry.get("plus_btn") as Button
		if ch_lbl != null:
			ch_lbl.add_theme_font_size_override("font_size", 15 if is_mobile else 13)
		if pct_lbl != null:
			pct_lbl.add_theme_font_size_override("font_size", 15 if is_mobile else 12)
		var step_sz := Vector2(UITheme.MOBILE_MIN_TOUCH, UITheme.MOBILE_MIN_TOUCH) if is_mobile else Vector2(36, 36)
		if minus_btn != null:
			minus_btn.custom_minimum_size = step_sz
			UITheme.style_soft_button(minus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 20 if is_mobile else 16, 10)
		if plus_btn != null:
			plus_btn.custom_minimum_size = step_sz
			UITheme.style_soft_button(plus_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 20 if is_mobile else 16, 10)

	_refresh_pref_controls()
	_refresh_picker_styles()


func _rebuild_instrument_picker() -> void:
	if _inst_row == null:
		return
	for c in _inst_row.get_children():
		_inst_row.remove_child(c)
		c.queue_free()
	_inst_btns.clear()

	for mod in InstrumentRegistry.get_all_modules():
		var iid: String = mod.get_id()
		var info: Dictionary = mod.get_metadata()
		var b := Button.new()
		b.text = ""
		b.custom_minimum_size = Vector2(118, 42)
		var chosen_iid: String = iid
		b.pressed.connect(func():
			_selected_instrument = chosen_iid
			AudioEngine.play_sfx_tap()
			_refresh_picker_styles()
		)
		_inst_row.add_child(b)

		var ihb := HBoxContainer.new()
		ihb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ihb.alignment = BoxContainer.ALIGNMENT_CENTER
		ihb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ihb.add_theme_constant_override("separation", 6)
		b.add_child(ihb)

		var ic := InstrumentIconWidget.new()
		ic.set_instrument(iid)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ihb.add_child(ic)
		ic.custom_minimum_size = Vector2(26, 20)

		var ilbl := Label.new()
		ilbl.text = str(info.get("name", mod.get_display_name()))
		ilbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		ilbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ilbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ilbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ilbl.add_theme_font_override("font", UITheme.get_display_font())
		ilbl.add_theme_font_size_override("font_size", 13)
		ilbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		ihb.add_child(ilbl)

		_inst_btns[iid] = {
			"btn": b,
			"lbl": ilbl,
			"color": info.get("color", mod.get_color()),
			"accent": info.get("accent", mod.get_accent_color()),
		}


func refresh() -> void:
	_update_responsive_layout()
	var reg_ids: Array[String] = InstrumentRegistry.get_all_ids()
	var picker_dirty: bool = (_inst_btns.size() != reg_ids.size())
	if not picker_dirty:
		for rid in reg_ids:
			if not _inst_btns.has(rid):
				picker_dirty = true
				break
	if picker_dirty:
		_rebuild_instrument_picker()
	for c in _profiles_box.get_children():
		c.queue_free()

	var active := AppState.get_active_profile()
	var active_id := str(active.get("id", ""))
	var vp_w := size.x if size.x > 1.0 else get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0
	var stack_row := vp_w < 500.0

	var profiles := AppState.get_profiles()
	for raw_p in profiles:
		var p: Dictionary = raw_p
		var pid := str(p.get("id", ""))
		var is_active := pid == active_id
		var av_id := str(p.get("avatar", "pip"))
		var inst_id: String = str(p.get("instrument", MusicTheory.INSTRUMENT_PIANO))
		var inst_info: Dictionary = InstrumentRegistry.get_module(inst_id).get_metadata()

		var row_panel := PanelContainer.new()
		var bg_col := UITheme.SAGE_TINT if is_active else UITheme.BG_SURFACE
		var border := UITheme.GREEN if is_active else UITheme.BORDER_HAIRLINE
		row_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(bg_col, border, 16, false))
		_profiles_box.add_child(row_panel)

		var row_box := BoxContainer.new()
		row_box.vertical = stack_row
		row_box.add_theme_constant_override("separation", 10)
		row_panel.add_child(row_box)

		var left_hb := HBoxContainer.new()
		left_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_hb.add_theme_constant_override("separation", 12)
		row_box.add_child(left_hb)

		var av := AvatarBadgeWidget.new()
		av.set_avatar(av_id, 42.0)
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		left_hb.add_child(av)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_v.add_theme_constant_override("separation", 2)
		left_hb.add_child(info_v)
		var is_mob := UITheme.is_mobile(vp_w)
		info_v.add_child(UITheme.make_heading(str(p.get("name", "Learner")), 19 if is_mob else 17, UITheme.TEXT_DARK))
		info_v.add_child(UITheme.make_label("%s  ·  %d XP  ·  %d-day streak" % [
			str(inst_info["name"]), int(p.get("xp", 0)), int(p.get("streak", 0))
		], 15 if is_mob else 13, UITheme.TEXT_MUTED))

		var act_hb := HBoxContainer.new()
		act_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_hb.add_theme_constant_override("separation", 8)
		row_box.add_child(act_hb)

		if is_active:
			act_hb.add_child(UITheme.make_pill("ACTIVE", UITheme.GREEN, Color.WHITE, 13 if is_mob else 12))
		else:
			var sel_btn := Button.new()
			sel_btn.text = "Select"
			sel_btn.custom_minimum_size = Vector2(92 if is_mob else 78, UITheme.MOBILE_MIN_TOUCH if is_mob else 38)
			UITheme.style_button(sel_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15 if is_mob else 14)
			sel_btn.pressed.connect(func():
				AppState.select_profile(pid)
				AudioEngine.play_sfx_tap()
				refresh()
			)
			act_hb.add_child(sel_btn)

		if profiles.size() > 1:
			var del_btn := Button.new()
			del_btn.text = "Remove"
			del_btn.custom_minimum_size = Vector2(96 if is_mob else 82, UITheme.MOBILE_MIN_TOUCH if is_mob else 38)
			UITheme.style_soft_button(del_btn, Color("#FCEEEA"), UITheme.RED_SHADOW, 15 if is_mob else 13, 12)
			del_btn.pressed.connect(func():
				AppState.delete_profile(pid)
				refresh()
			)
			act_hb.add_child(del_btn)

	_refresh_pref_controls()
	_refresh_picker_styles()
	_refresh_cloud_ui()


func _refresh_pref_controls() -> void:
	var is_mob := _is_mobile_vp()
	var pref_btn_h: int = UITheme.MOBILE_MIN_TOUCH if is_mob else 42
	var pref_fs: int = 15 if is_mob else 13

	var cur_scale_mode := AppState.get_ui_scale_mode()
	for raw_m in _scale_mode_btns.keys():
		var mid: String = str(raw_m)
		var entry: Dictionary = _scale_mode_btns[mid]
		var b: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var selected: bool = (mid == cur_scale_mode)
		b.custom_minimum_size = Vector2(0, pref_btn_h)
		UITheme.style_segmented_button(b, selected, accent, 15 if is_mob else 14)
		if not selected:
			var nsb := b.get_theme_stylebox("normal") as StyleBoxFlat
			if nsb != null:
				nsb.bg_color = UITheme.BG_SURFACE
				nsb.border_color = UITheme.BORDER_HAIRLINE
		if selected and _scale_mode_desc_lbl != null:
			_scale_mode_desc_lbl.text = str(entry["desc"])

	var cur_goal := AppState.get_daily_xp_goal()
	for key in _goal_btns.keys():
		var gxp: int = int(key)
		var entry: Dictionary = _goal_btns[gxp]
		var b: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		b.custom_minimum_size = Vector2(0, pref_btn_h)
		UITheme.style_segmented_button(b, gxp == cur_goal, accent, pref_fs)

	var cur_comp := AppState.get_companion_id()
	for key in _companion_btns.keys():
		var cid: String = str(key)
		var entry: Dictionary = _companion_btns[cid]
		var b: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var accent: Color = entry["color"] as Color
		var selected := (cid == cur_comp)
		b.custom_minimum_size = Vector2(0, 52 if is_mob else 48)
		lbl.add_theme_font_size_override("font_size", 15 if is_mob else 13)
		if selected:
			var tint := accent.lerp(UITheme.BG_SURFACE, 0.86)
			UITheme.style_button(b, tint, accent, UITheme.TEXT_DARK, 15 if is_mob else 14, 14)
			lbl.add_theme_color_override("font_color", accent.darkened(0.18))
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 15 if is_mob else 14)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	var cur_stage: int = AppState.get_cue_stage()
	for raw_st in _cue_stage_btns.keys():
		var st_idx: int = int(raw_st)
		var entry: Dictionary = _cue_stage_btns[st_idx]
		var b: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var selected: bool = (st_idx == cur_stage)
		b.custom_minimum_size = Vector2(0, pref_btn_h)
		UITheme.style_segmented_button(b, selected, accent, pref_fs)
		if not selected:
			var nsb := b.get_theme_stylebox("normal") as StyleBoxFlat
			if nsb != null:
				nsb.bg_color = UITheme.BG_SURFACE
				nsb.border_color = UITheme.BORDER_HAIRLINE
		if selected and _cue_stage_desc_lbl != null:
			_cue_stage_desc_lbl.text = str(entry["desc"])

	var cur_pm: String = AppState.get_practice_input_mode()
	for raw_pm in _practice_mode_btns.keys():
		var pm_id: String = str(raw_pm)
		var pm_entry: Dictionary = _practice_mode_btns[pm_id]
		var pm_b: Button = pm_entry["btn"] as Button
		var pm_accent: Color = pm_entry["color"] as Color
		var pm_selected: bool = (pm_id == cur_pm)
		pm_b.custom_minimum_size = Vector2(0, pref_btn_h)
		UITheme.style_segmented_button(pm_b, pm_selected, pm_accent, pref_fs)
		if not pm_selected:
			var pm_nsb := pm_b.get_theme_stylebox("normal") as StyleBoxFlat
			if pm_nsb != null:
				pm_nsb.bg_color = UITheme.BG_SURFACE
				pm_nsb.border_color = UITheme.BORDER_HAIRLINE
		if pm_selected and _practice_mode_desc_lbl != null:
			_practice_mode_desc_lbl.text = str(pm_entry["desc"])

	_style_toggle_pill(_color_keys_btn, AppState.get_color_keys_enabled())
	_style_toggle_pill(_free_explore_btn, AppState.get_free_explore_mode())
	_refresh_audio_mix_ui()
	_refresh_midi_ui()


func _step_mix_channel(channel_id: String, dir: int) -> void:
	var levels: Dictionary = AudioEngine.get_mix_levels()
	var cur: float = float(levels.get(channel_id, 1.0))
	var best_idx: int = 0
	var best_dist: float = 999.0
	for i in range(MIX_VOLUME_STEPS.size()):
		var d: float = absf(MIX_VOLUME_STEPS[i] - cur)
		if d < best_dist:
			best_dist = d
			best_idx = i
	var next_idx: int = clampi(best_idx + dir, 0, MIX_VOLUME_STEPS.size() - 1)
	var next_val: float = MIX_VOLUME_STEPS[next_idx]
	match channel_id:
		"melody":
			AudioEngine.set_melody_volume(next_val)
			if next_val > 0.01:
				AudioEngine.play_note(72, 0.22, "piano", 0.75)
		"backing":
			AudioEngine.set_backing_volume(next_val)
			if next_val > 0.01:
				AudioEngine.play_drum("kick", 0.7)
		"metronome":
			AudioEngine.set_metronome_volume(next_val)
			if next_val > 0.01:
				AudioEngine.play_metronome_tick(true)
	_refresh_audio_mix_ui()


func _refresh_audio_mix_ui() -> void:
	var levels: Dictionary = AudioEngine.get_mix_levels()
	for raw_k in _mix_controls.keys():
		var cid: String = str(raw_k)
		var entry: Dictionary = _mix_controls[cid]
		var bar: ProgressBar = entry["bar"] as ProgressBar
		var pct_lbl: Label = entry["pct_lbl"] as Label
		var val: float = float(levels.get(cid, 1.0))
		var pct: int = int(round(val * 100.0))
		if bar != null:
			bar.value = float(pct)
		if pct_lbl != null:
			pct_lbl.text = "OFF" if pct <= 0 else ("%d%%" % pct)


func _on_refresh_midi_pressed() -> void:
	MidiInputEngine.refresh_devices()
	AudioEngine.play_sfx_tap()
	_refresh_midi_ui()


func _on_midi_devices_changed(_devices: PackedStringArray) -> void:
	_refresh_midi_ui()


func _refresh_midi_ui() -> void:
	if _midi_status_lbl == null:
		return
	var devices: PackedStringArray = MidiInputEngine.get_device_names()
	var connected: bool = not devices.is_empty()
	if connected:
		var names: Array[String] = []
		for i in range(devices.size()):
			names.append(str(devices[i]))
		_midi_status_lbl.text = "Connected: %s" % ", ".join(names)
		if _midi_badge_lbl != null:
			_midi_badge_lbl.text = "Connected"
			_midi_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
		if _midi_badge_pill != null:
			var sb := _midi_badge_pill.get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				var dup := sb.duplicate() as StyleBoxFlat
				dup.bg_color = UITheme.GREEN
				_midi_badge_pill.add_theme_stylebox_override("panel", dup)
	else:
		_midi_status_lbl.text = "No MIDI keyboard detected — plug in USB-C or pair Bluetooth MIDI and tap Refresh"
		if _midi_badge_lbl != null:
			_midi_badge_lbl.text = "Offline"
			_midi_badge_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		if _midi_badge_pill != null:
			var sb := _midi_badge_pill.get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				var dup := sb.duplicate() as StyleBoxFlat
				dup.bg_color = Color("#E5DCCB")
				_midi_badge_pill.add_theme_stylebox_override("panel", dup)


func _refresh_cloud_ui() -> void:
	if _cloud_status_lbl == null:
		return
	var st := CloudSync.get_status()
	_cloud_status_lbl.text = str(st["message"])
	var signed := bool(st["signed_in"])
	var pending := bool(st.get("auth_pending", false))
	var syncing := bool(st.get("syncing", false))
	_cloud_signin_btn.visible = not signed
	if _cloud_cancel_btn != null:
		_cloud_cancel_btn.visible = (not signed) and pending
	if _cloud_callback_row != null:
		_cloud_callback_row.visible = (not signed) and pending and bool(st.get("needs_manual_uri", false))
	_cloud_sync_btn.visible = signed
	_cloud_sync_btn.disabled = syncing
	_cloud_sync_btn.text = "Syncing..." if syncing else "Sync Now"
	_cloud_signout_btn.visible = signed
	_cloud_signout_btn.disabled = syncing
	if signed and _cloud_callback_input != null:
		_cloud_callback_input.text = ""


func _refresh_picker_styles() -> void:
	var is_mob := _is_mobile_vp()
	var pick_h: int = UITheme.MOBILE_MIN_TOUCH if is_mob else 44
	var pick_fs: int = 15 if is_mob else 14

	for key in _avatar_btns.keys():
		var aid: String = str(key)
		var entry: Dictionary = _avatar_btns[aid]
		var btn: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var col: Color = entry["color"] as Color
		btn.custom_minimum_size = Vector2(138 if is_mob else 108, pick_h)
		lbl.add_theme_font_size_override("font_size", pick_fs)
		if aid == _selected_avatar:
			UITheme.style_button(btn, col.lerp(UITheme.BG_SURFACE, 0.84), col, UITheme.TEXT_DARK, pick_fs, 14)
			lbl.add_theme_color_override("font_color", col.darkened(0.20))
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, pick_fs)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	for key in _inst_btns.keys():
		var iid: String = str(key)
		var entry: Dictionary = _inst_btns[iid]
		var btn: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var col: Color = entry["color"] as Color
		btn.custom_minimum_size = Vector2(138 if is_mob else 118, pick_h if is_mob else 42)
		lbl.add_theme_font_size_override("font_size", pick_fs if is_mob else 13)
		if iid == _selected_instrument:
			UITheme.style_button(btn, col.lerp(UITheme.BG_SURFACE, 0.84), col, UITheme.TEXT_DARK, pick_fs if is_mob else 13, 14)
			lbl.add_theme_color_override("font_color", col.darkened(0.20))
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, pick_fs if is_mob else 13)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	for key in _range_btns.keys():
		var rid: String = str(key)
		var btn: Button = _range_btns[rid] as Button
		btn.custom_minimum_size = Vector2(0, pick_h if is_mob else 40)
		UITheme.style_segmented_button(btn, rid == _selected_range, UITheme.PURPLE, pick_fs if is_mob else 13)


func export_backup_json() -> String:
	return JSON.stringify(AppState.data)


func merge_backup_json_text(raw_text: String) -> Dictionary:
	var trimmed: String = raw_text.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "message": "Paste a Mulingo backup JSON code first."}

	var json := JSON.new()
	var err: Error = json.parse(trimmed)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Could not parse backup JSON — copy the full backup code and try again."}

	var imported: Dictionary = json.data as Dictionary
	var profs_var: Variant = imported.get("profiles", null)
	if typeof(profs_var) != TYPE_ARRAY or (profs_var as Array).is_empty():
		return {"ok": false, "message": "Invalid Mulingo backup — missing 'profiles' list."}

	var valid_profiles: int = 0
	for raw_p in (profs_var as Array):
		if typeof(raw_p) == TYPE_DICTIONARY:
			var pd: Dictionary = raw_p as Dictionary
			if not str(pd.get("id", "")).strip_edges().is_empty() or not str(pd.get("name", "")).strip_edges().is_empty():
				valid_profiles += 1
	if valid_profiles <= 0:
		return {"ok": false, "message": "Invalid Mulingo backup — no valid learner profiles found."}

	var merged: Dictionary = CloudSync.merge_save_data(AppState.data, imported)
	AppState.data = merged
	AppState._migrate_profiles()
	AppState.save_state()
	AppState.state_changed.emit()
	AppState.profile_changed.emit(AppState.get_active_profile())
	var total_profs: int = AppState.get_profiles().size()
	return {
		"ok": true,
		"message": "Merged backup safely! %d learner profile(s) synced with zero local progress lost." % total_profs,
		"profile_count": total_profs,
	}


func _set_backup_status(msg: String, col: Color) -> void:
	if _backup_status_lbl == null:
		return
	_backup_status_lbl.text = msg
	_backup_status_lbl.visible = not msg.is_empty()
	_backup_status_lbl.add_theme_color_override("font_color", col)


func _set_restore_backup_open(open: bool) -> void:
	if _backup_restore_box != null:
		_backup_restore_box.visible = open
	if _backup_restore_toggle_btn != null:
		var is_mob := _is_mobile_vp()
		var fs: int = 15 if is_mob else 13
		_backup_restore_toggle_btn.set_pressed_no_signal(open)
		if open:
			UITheme.style_segmented_button(_backup_restore_toggle_btn, true, UITheme.PURPLE, fs)
		else:
			UITheme.style_soft_button(_backup_restore_toggle_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, fs, 12)


func _on_copy_backup_code() -> void:
	var compact_json: String = export_backup_json()
	DisplayServer.clipboard_set(compact_json)
	AudioEngine.play_sfx_tap()
	var n_profs: int = AppState.get_profiles().size()
	_set_backup_status(
		"Copied backup code to clipboard! (%d profile(s), %d chars)" % [n_profs, compact_json.length()],
		UITheme.GREEN_SHADOW
	)


func _on_restore_backup_toggled(toggled_on: bool) -> void:
	AudioEngine.play_sfx_tap()
	_set_restore_backup_open(toggled_on)


func _on_merge_backup_pressed() -> void:
	var raw_txt: String = _backup_json_input.text if _backup_json_input != null else ""
	var res: Dictionary = merge_backup_json_text(raw_txt)
	if bool(res.get("ok", false)):
		if _backup_json_input != null:
			_backup_json_input.text = ""
		_set_restore_backup_open(false)
		AudioEngine.play_sfx_correct()
		_set_backup_status(str(res.get("message", "Backup merged!")), UITheme.GREEN_SHADOW)
		refresh()
	else:
		AudioEngine.play_sfx_tap()
		_set_backup_status(str(res.get("message", "Could not merge backup JSON.")), UITheme.RED_SHADOW)


func _on_create_profile() -> void:
	var nm := _name_input.text.strip_edges()
	if nm.is_empty():
		nm = "Player %d" % (AppState.get_profiles().size() + 1)
	AppState.create_profile(nm, _selected_avatar, _selected_instrument, _selected_range)
	_name_input.text = ""
	AudioEngine.play_sfx_correct()
	refresh()
