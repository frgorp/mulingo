class_name ProfileScreen
extends Control

# Multi-profile kid switcher, preferences (Daily XP Goal, Companion, Sight-Reading,
# Free Explore, Quick Setup), Family Cloud Sync, and profile creator.

signal closed
signal quick_setup_requested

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

const MIX_CHANNEL_DEFS := [
	{"id": "melody", "label": "Guide Melody", "color": UITheme.BLUE},
	{"id": "backing", "label": "Backing Band", "color": UITheme.ORANGE},
	{"id": "metronome", "label": "Metronome", "color": UITheme.TEAL},
]

var _margin: MarginContainer
var _col: VBoxContainer
var _profiles_box: VBoxContainer
var _name_input: LineEdit

var _selected_avatar: String = "pip"
var _selected_instrument: String = MusicTheory.INSTRUMENT_PIANO
var _selected_range: String = "kids"

var _goal_grid: GridContainer
var _goal_btns: Dictionary = {}
var _companion_box: GridContainer
var _companion_btns: Dictionary = {}

var _color_keys_btn: Button
var _cue_stage_grid: GridContainer
var _cue_stage_btns: Dictionary = {}
var _cue_stage_desc_lbl: Label
var _free_explore_btn: Button

var _mix_grid: GridContainer
var _mix_controls: Dictionary = {} # "melody" | "backing" | "metronome" -> {bar, pct_lbl, color}

var _midi_box: BoxContainer
var _midi_badge_pill: PanelContainer
var _midi_badge_lbl: Label
var _midi_status_lbl: Label
var _midi_refresh_btn: Button

var _avatar_btns: Dictionary = {}
var _inst_row: HFlowContainer
var _inst_btns: Dictionary = {}
var _range_btns: Dictionary = {}

var _cloud_status_lbl: Label
var _cloud_mode: String = "otp" # "otp" = Passwordless Email Link (default), "password" = Email & Password
var _cloud_mode_row: HBoxContainer
var _cloud_mode_otp_btn: Button
var _cloud_mode_pass_btn: Button
var _cloud_auth_box: VBoxContainer
var _cloud_inputs_box: BoxContainer
var _cloud_email_input: LineEdit
var _cloud_pass_input: LineEdit
var _cloud_otp_row: BoxContainer
var _cloud_otp_input: LineEdit
var _cloud_send_link_btn: Button
var _cloud_verify_link_btn: Button
var _cloud_signin_btn: Button
var _cloud_signup_btn: Button
var _cloud_anon_btn: Button
var _cloud_reset_btn: Button
var _cloud_link_btn: Button
var _cloud_sync_btn: Button
var _cloud_signout_btn: Button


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

	var title := UITheme.make_heading("Profiles & Settings", 24, UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(88, 42)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(close_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)

	# --- CARD 1: SWITCH PLAYER ---
	var list_card := PanelContainer.new()
	list_card.add_theme_stylebox_override("panel", UITheme.make_card_style())
	_col.add_child(list_card)

	var list_inner := VBoxContainer.new()
	list_inner.add_theme_constant_override("separation", 10)
	list_card.add_child(list_inner)
	list_inner.add_child(UITheme.make_heading("Switch Player", 18, UITheme.TEXT_DARK))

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

	var pref_hdr := HBoxContainer.new()
	pref_hdr.add_theme_constant_override("separation", 8)
	set_v.add_child(pref_hdr)

	var pref_title := UITheme.make_heading("Active Player Preferences", 18, UITheme.TEXT_DARK)
	pref_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pref_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pref_hdr.add_child(pref_title)

	var setup_btn := Button.new()
	setup_btn.text = "Run Quick Setup"
	setup_btn.custom_minimum_size = Vector2(0, 38)
	setup_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(setup_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
	setup_btn.pressed.connect(func():
		AudioEngine.play_sfx_tap()
		quick_setup_requested.emit()
	)
	pref_hdr.add_child(setup_btn)

	# Daily XP Goal selector
	var goal_v := VBoxContainer.new()
	goal_v.add_theme_constant_override("separation", 6)
	set_v.add_child(goal_v)
	goal_v.add_child(UITheme.make_label("Daily Practice Goal", 14, UITheme.TEXT_MUTED))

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
	comp_v.add_child(UITheme.make_label("Musical Companion (6 Storybook Friends)", 14, UITheme.TEXT_MUTED))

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
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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

	cue_v.add_child(UITheme.make_heading("Reading Scaffolding (3-Stage Sheet Cues)", 15, UITheme.TEXT_DARK))
	_cue_stage_desc_lbl = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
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

	# High-contrast unmistakable toggle rows (44px touch targets)
	_color_keys_btn = _add_toggle_row(
		set_v,
		"Rainbow Note Colors",
		"Color-coded piano keys & sheet noteheads in Guided stage — great for beginners and kids!",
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

	mix_v.add_child(UITheme.make_heading("Audio Balance Mix", 15, UITheme.TEXT_DARK))
	mix_v.add_child(UITheme.make_label("Fine-tune Guide Melody, Backing Band, and Metronome levels independently.", 12, UITheme.TEXT_MUTED))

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

	var midi_title := UITheme.make_heading("USB / Bluetooth MIDI Keyboard", 15, UITheme.TEXT_DARK)
	midi_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	midi_hdr.add_child(midi_title)

	_midi_badge_pill = UITheme.make_pill("Offline", Color("#E5DCCB"), UITheme.TEXT_MUTED, 11)
	_midi_badge_lbl = _midi_badge_pill.get_child(0) as Label
	midi_hdr.add_child(_midi_badge_pill)

	_midi_status_lbl = UITheme.make_label(
		"No MIDI keyboard detected — plug in USB-C or pair Bluetooth MIDI and tap Refresh",
		12,
		UITheme.TEXT_MUTED
	)
	midi_tv.add_child(_midi_status_lbl)

	_midi_refresh_btn = Button.new()
	_midi_refresh_btn.text = "Refresh MIDI"
	_midi_refresh_btn.custom_minimum_size = Vector2(126, 40)
	_midi_refresh_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_midi_refresh_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
	_midi_refresh_btn.pressed.connect(_on_refresh_midi_pressed)
	_midi_box.add_child(_midi_refresh_btn)

	# --- CARD 3: OFFLINE-FIRST FAMILY CLOUD SYNC (100% PURE FIREBASE AUTH) ---
	var cloud_card := PanelContainer.new()
	cloud_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SKY_TINT, UITheme.BLUE, 18, true))
	_col.add_child(cloud_card)

	var clv := VBoxContainer.new()
	clv.add_theme_constant_override("separation", 10)
	cloud_card.add_child(clv)
	clv.add_child(UITheme.make_heading("Family Cloud Sync (Firebase)", 18, UITheme.TEXT_DARK))
	_cloud_status_lbl = UITheme.make_label("Offline Only — all kid profiles save locally on this device.", 14, UITheme.TEXT_MUTED)
	clv.add_child(_cloud_status_lbl)

	# Clean 2-mode auth selector: Passwordless Email Link (OTP) vs Email & Password
	_cloud_mode_row = HBoxContainer.new()
	_cloud_mode_row.add_theme_constant_override("separation", 8)
	clv.add_child(_cloud_mode_row)

	_cloud_mode_otp_btn = Button.new()
	_cloud_mode_otp_btn.text = "Email Link (No Password)"
	_cloud_mode_otp_btn.custom_minimum_size = Vector2(0, 36)
	_cloud_mode_otp_btn.pressed.connect(func():
		_cloud_mode = "otp"
		AudioEngine.play_sfx_tap()
		_refresh_cloud_ui()
	)
	_cloud_mode_row.add_child(_cloud_mode_otp_btn)

	_cloud_mode_pass_btn = Button.new()
	_cloud_mode_pass_btn.text = "Email & Password"
	_cloud_mode_pass_btn.custom_minimum_size = Vector2(0, 36)
	_cloud_mode_pass_btn.pressed.connect(func():
		_cloud_mode = "password"
		AudioEngine.play_sfx_tap()
		_refresh_cloud_ui()
	)
	_cloud_mode_row.add_child(_cloud_mode_pass_btn)

	_cloud_auth_box = VBoxContainer.new()
	_cloud_auth_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_auth_box.add_theme_constant_override("separation", 8)
	clv.add_child(_cloud_auth_box)

	_cloud_inputs_box = BoxContainer.new()
	_cloud_inputs_box.vertical = false
	_cloud_inputs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_inputs_box.add_theme_constant_override("separation", 8)
	_cloud_auth_box.add_child(_cloud_inputs_box)

	_cloud_email_input = LineEdit.new()
	_cloud_email_input.placeholder_text = "Parent email (e.g., family@example.com)"
	_cloud_email_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_email_input.custom_minimum_size = Vector2(180, 42)
	_cloud_email_input.add_theme_font_override("font", UITheme.get_body_font())
	_cloud_email_input.add_theme_font_size_override("font_size", 14)
	_cloud_email_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_cloud_email_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_cloud_email_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 12, 1, 0))
	_cloud_email_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BLUE, 12, 2, 0))
	_cloud_inputs_box.add_child(_cloud_email_input)

	_cloud_pass_input = LineEdit.new()
	_cloud_pass_input.placeholder_text = "Password (6+ chars)"
	_cloud_pass_input.secret = true
	_cloud_pass_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_pass_input.custom_minimum_size = Vector2(150, 42)
	_cloud_pass_input.add_theme_font_override("font", UITheme.get_body_font())
	_cloud_pass_input.add_theme_font_size_override("font_size", 14)
	_cloud_pass_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_cloud_pass_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_cloud_pass_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 12, 1, 0))
	_cloud_pass_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BLUE, 12, 2, 0))
	_cloud_inputs_box.add_child(_cloud_pass_input)

	# Step 2 input for Passwordless Email Link / One-Time Code verification
	_cloud_otp_row = BoxContainer.new()
	_cloud_otp_row.vertical = false
	_cloud_otp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_otp_row.add_theme_constant_override("separation", 8)
	_cloud_auth_box.add_child(_cloud_otp_row)

	_cloud_otp_input = LineEdit.new()
	_cloud_otp_input.placeholder_text = "Paste sign-in link or one-time code from your email..."
	_cloud_otp_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_otp_input.custom_minimum_size = Vector2(200, 42)
	_cloud_otp_input.add_theme_font_override("font", UITheme.get_body_font())
	_cloud_otp_input.add_theme_font_size_override("font_size", 14)
	_cloud_otp_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_cloud_otp_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_cloud_otp_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 12, 1, 0))
	_cloud_otp_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.GREEN, 12, 2, 0))
	_cloud_otp_row.add_child(_cloud_otp_input)

	_cloud_verify_link_btn = Button.new()
	_cloud_verify_link_btn.text = "Verify & Sign In"
	_cloud_verify_link_btn.custom_minimum_size = Vector2(146, 42)
	UITheme.style_button(_cloud_verify_link_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_cloud_verify_link_btn.pressed.connect(func():
		CloudSync.sign_in_with_email_link(_cloud_email_input.text, _cloud_otp_input.text)
	)
	_cloud_otp_row.add_child(_cloud_verify_link_btn)

	var cl_row := HFlowContainer.new()
	cl_row.add_theme_constant_override("h_separation", 8)
	cl_row.add_theme_constant_override("v_separation", 8)
	clv.add_child(cl_row)

	_cloud_send_link_btn = Button.new()
	_cloud_send_link_btn.text = "Send Sign-In Link"
	_cloud_send_link_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_cloud_send_link_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_cloud_send_link_btn.pressed.connect(func():
		CloudSync.send_email_sign_in_link(_cloud_email_input.text)
	)
	cl_row.add_child(_cloud_send_link_btn)

	_cloud_signin_btn = Button.new()
	_cloud_signin_btn.text = "Sign In"
	_cloud_signin_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_cloud_signin_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_cloud_signin_btn.pressed.connect(func():
		CloudSync.sign_in_with_email(_cloud_email_input.text, _cloud_pass_input.text)
	)
	cl_row.add_child(_cloud_signin_btn)

	_cloud_signup_btn = Button.new()
	_cloud_signup_btn.text = "Create Account"
	_cloud_signup_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_cloud_signup_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
	_cloud_signup_btn.pressed.connect(func():
		CloudSync.sign_up_with_email(_cloud_email_input.text, _cloud_pass_input.text)
	)
	cl_row.add_child(_cloud_signup_btn)

	_cloud_anon_btn = Button.new()
	_cloud_anon_btn.text = "Guest Backup"
	_cloud_anon_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_cloud_anon_btn, UITheme.BG_SURFACE, UITheme.BLUE_SHADOW, 13, 12)
	_cloud_anon_btn.pressed.connect(func(): CloudSync.sign_in_anonymously())
	cl_row.add_child(_cloud_anon_btn)

	_cloud_reset_btn = Button.new()
	_cloud_reset_btn.text = "Reset Password"
	_cloud_reset_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_cloud_reset_btn, UITheme.BG_SURFACE, UITheme.TEXT_MUTED, 13, 12)
	_cloud_reset_btn.pressed.connect(func(): CloudSync.send_password_reset(_cloud_email_input.text))
	cl_row.add_child(_cloud_reset_btn)

	_cloud_link_btn = Button.new()
	_cloud_link_btn.text = "Link Email & Password"
	_cloud_link_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_cloud_link_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
	_cloud_link_btn.pressed.connect(func():
		CloudSync.link_anonymous_to_email(_cloud_email_input.text, _cloud_pass_input.text)
	)
	cl_row.add_child(_cloud_link_btn)

	_cloud_sync_btn = Button.new()
	_cloud_sync_btn.text = "Sync Now"
	_cloud_sync_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_cloud_sync_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_cloud_sync_btn.pressed.connect(func(): CloudSync.sync_now())
	cl_row.add_child(_cloud_sync_btn)

	_cloud_signout_btn = Button.new()
	_cloud_signout_btn.text = "Sign Out"
	_cloud_signout_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_outline_button(_cloud_signout_btn, UITheme.RED, UITheme.RED, 14)
	_cloud_signout_btn.pressed.connect(func(): CloudSync.sign_out())
	cl_row.add_child(_cloud_signout_btn)

	CloudSync.auth_changed.connect(func(_st): _refresh_cloud_ui())
	CloudSync.sync_finished.connect(func(_ok, _msg): _refresh_cloud_ui())

	# --- CARD 4: CREATE NEW KID PROFILE ---
	var create_card := PanelContainer.new()
	create_card.add_theme_stylebox_override("panel", UITheme.make_card_style())
	_col.add_child(create_card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	create_card.add_child(cv)
	cv.add_child(UITheme.make_heading("Add a New Kid Profile", 18, UITheme.TEXT_DARK))

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter kid's name (e.g., Leo, Maya)..."
	_name_input.custom_minimum_size = Vector2(0, 44)
	_name_input.add_theme_font_override("font", UITheme.get_body_font())
	_name_input.add_theme_font_size_override("font_size", 16)
	_name_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_name_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_name_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 12, 1, 0))
	_name_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(UITheme.BG_SURFACE, UITheme.BLUE, 12, 2, 0))
	cv.add_child(_name_input)

	cv.add_child(UITheme.make_label("Pick an Avatar:", 14, UITheme.TEXT_MUTED))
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
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", UITheme.get_display_font())
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		hb.add_child(lbl)

		_avatar_btns[aid] = {"btn": b, "lbl": lbl, "color": a["color"]}

	cv.add_child(UITheme.make_label("Starting Instrument (changeable anytime):", 14, UITheme.TEXT_MUTED))
	_inst_row = HFlowContainer.new()
	_inst_row.add_theme_constant_override("h_separation", 8)
	_inst_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(_inst_row)
	_rebuild_instrument_picker()

	cv.add_child(UITheme.make_label("Singing Voice Range:", 14, UITheme.TEXT_MUTED))
	var rng_row := HFlowContainer.new()
	rng_row.add_theme_constant_override("h_separation", 8)
	rng_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(rng_row)
	for rid in ["kids", "alto", "low"]:
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var b := Button.new()
		b.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["label"])]
		b.custom_minimum_size = Vector2(0, 40)
		var range_id: String = str(rid)
		b.pressed.connect(func():
			_selected_range = range_id
			AudioEngine.play_sfx_tap()
			_refresh_picker_styles()
		)
		_range_btns[range_id] = b
		rng_row.add_child(b)

	var add_btn := Button.new()
	add_btn.text = "+ Create Kid Profile"
	add_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_button(add_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 16)
	add_btn.pressed.connect(_on_create_profile)
	cv.add_child(add_btn)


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
	tv.add_child(t_lbl)
	var d_lbl := UITheme.make_label(desc_txt, 12, UITheme.TEXT_MUTED)
	tv.add_child(d_lbl)

	var pill_btn := Button.new()
	pill_btn.toggle_mode = true
	pill_btn.custom_minimum_size = Vector2(78, 44)
	pill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill_btn.toggled.connect(on_changed)
	hb.add_child(pill_btn)

	return pill_btn


func _style_toggle_pill(btn: Button, on: bool) -> void:
	if btn == null:
		return
	btn.set_pressed_no_signal(on)
	btn.text = "ON" if on else "OFF"
	if on:
		UITheme.style_button(btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14, 12)
	else:
		UITheme.style_soft_button(btn, Color("#E5DCCB"), UITheme.TEXT_MUTED, 14, 12)


func _update_responsive_layout() -> void:
	if _margin == null:
		return
	var vp_w := size.x
	if vp_w <= 1.0:
		vp_w = get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0

	var is_mobile := UITheme.is_mobile(vp_w)
	var pad := 10 if is_mobile else 20
	_margin.add_theme_constant_override("margin_left", pad)
	_margin.add_theme_constant_override("margin_right", pad)
	var target_w := minf(maxf(296.0, vp_w - 12.0), 860.0)
	_margin.custom_minimum_size = Vector2(target_w, 0)

	if _goal_grid != null:
		_goal_grid.columns = 3 if vp_w >= 400.0 else 1
	if _companion_box != null:
		_companion_box.columns = 3 if vp_w >= 720.0 else (2 if vp_w >= 420.0 else 1)
	if _cue_stage_grid != null:
		_cue_stage_grid.columns = 3 if vp_w >= 580.0 else 1
	if _mix_grid != null:
		_mix_grid.columns = 3 if vp_w >= 680.0 else 1
	if _midi_box != null:
		_midi_box.vertical = (vp_w < 540.0)
	if _midi_refresh_btn != null:
		_midi_refresh_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if vp_w < 540.0 else Control.SIZE_SHRINK_END
	if _cloud_inputs_box != null:
		_cloud_inputs_box.vertical = (vp_w < 560.0)
	if _cloud_otp_row != null:
		_cloud_otp_row.vertical = (vp_w < 560.0)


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
		ic.custom_minimum_size = Vector2(28, 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ihb.add_child(ic)

		var ilbl := Label.new()
		ilbl.text = str(info.get("name", mod.get_display_name()))
		ilbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		ilbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
		info_v.add_child(UITheme.make_heading(str(p.get("name", "Kid")), 17, UITheme.TEXT_DARK))
		info_v.add_child(UITheme.make_label("%s  ·  %d XP  ·  %d-day streak" % [
			str(inst_info["name"]), int(p.get("xp", 0)), int(p.get("streak", 0))
		], 13, UITheme.TEXT_MUTED))

		var act_hb := HBoxContainer.new()
		act_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_hb.add_theme_constant_override("separation", 8)
		row_box.add_child(act_hb)

		if is_active:
			act_hb.add_child(UITheme.make_pill("ACTIVE", UITheme.GREEN, Color.WHITE, 12))
		else:
			var sel_btn := Button.new()
			sel_btn.text = "Select"
			sel_btn.custom_minimum_size = Vector2(78, 38)
			UITheme.style_button(sel_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
			sel_btn.pressed.connect(func():
				AppState.select_profile(pid)
				AudioEngine.play_sfx_tap()
				refresh()
			)
			act_hb.add_child(sel_btn)

		if profiles.size() > 1:
			var del_btn := Button.new()
			del_btn.text = "Remove"
			del_btn.custom_minimum_size = Vector2(82, 38)
			UITheme.style_soft_button(del_btn, Color("#FCEEEA"), UITheme.RED_SHADOW, 13, 12)
			del_btn.pressed.connect(func():
				AppState.delete_profile(pid)
				refresh()
			)
			act_hb.add_child(del_btn)

	_refresh_pref_controls()
	_refresh_picker_styles()
	_refresh_cloud_ui()


func _refresh_pref_controls() -> void:
	var cur_goal := AppState.get_daily_xp_goal()
	for key in _goal_btns.keys():
		var gxp: int = int(key)
		var entry: Dictionary = _goal_btns[gxp]
		var b: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		UITheme.style_segmented_button(b, gxp == cur_goal, accent, 13)

	var cur_comp := AppState.get_companion_id()
	for key in _companion_btns.keys():
		var cid: String = str(key)
		var entry: Dictionary = _companion_btns[cid]
		var b: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var accent: Color = entry["color"] as Color
		var selected := (cid == cur_comp)
		if selected:
			var tint := accent.lerp(UITheme.BG_SURFACE, 0.86)
			UITheme.style_button(b, tint, accent, UITheme.TEXT_DARK, 14, 14)
			lbl.add_theme_color_override("font_color", accent.darkened(0.18))
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 14)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	var cur_stage: int = AppState.get_cue_stage()
	for raw_st in _cue_stage_btns.keys():
		var st_idx: int = int(raw_st)
		var entry: Dictionary = _cue_stage_btns[st_idx]
		var b: Button = entry["btn"] as Button
		var accent: Color = entry["color"] as Color
		var selected: bool = (st_idx == cur_stage)
		UITheme.style_segmented_button(b, selected, accent, 13)
		if not selected:
			var nsb := b.get_theme_stylebox("normal") as StyleBoxFlat
			if nsb != null:
				nsb.bg_color = UITheme.BG_SURFACE
				nsb.border_color = UITheme.BORDER_HAIRLINE
		if selected and _cue_stage_desc_lbl != null:
			_cue_stage_desc_lbl.text = str(entry["desc"])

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
	var is_anon := bool(st.get("anonymous", false))
	var pending_email := str(st.get("pending_email_link", ""))
	var is_otp_mode := (_cloud_mode == "otp")

	if _cloud_mode_row != null:
		_cloud_mode_row.visible = not signed
	if _cloud_mode_otp_btn != null:
		UITheme.style_segmented_button(_cloud_mode_otp_btn, is_otp_mode, UITheme.BLUE, 13)
	if _cloud_mode_pass_btn != null:
		UITheme.style_segmented_button(_cloud_mode_pass_btn, not is_otp_mode, UITheme.TEAL, 13)

	if _cloud_email_input != null and _cloud_email_input.text.strip_edges().is_empty() and not pending_email.is_empty():
		_cloud_email_input.text = pending_email

	if _cloud_auth_box != null:
		_cloud_auth_box.visible = (not signed) or is_anon
	if _cloud_pass_input != null:
		_cloud_pass_input.visible = (not signed and not is_otp_mode) or (signed and is_anon)
	if _cloud_otp_row != null:
		_cloud_otp_row.visible = (not signed and is_otp_mode)

	if _cloud_send_link_btn != null:
		_cloud_send_link_btn.visible = (not signed and is_otp_mode)
	_cloud_signin_btn.visible = (not signed and not is_otp_mode)
	if _cloud_signup_btn != null:
		_cloud_signup_btn.visible = (not signed and not is_otp_mode)
	if _cloud_anon_btn != null:
		_cloud_anon_btn.visible = not signed
	if _cloud_reset_btn != null:
		_cloud_reset_btn.visible = (not signed and not is_otp_mode)
	if _cloud_link_btn != null:
		_cloud_link_btn.visible = signed and is_anon
	_cloud_sync_btn.visible = signed
	_cloud_signout_btn.visible = signed
	if signed and not is_anon:
		if _cloud_pass_input != null:
			_cloud_pass_input.text = ""
		if _cloud_otp_input != null:
			_cloud_otp_input.text = ""


func _refresh_picker_styles() -> void:
	for key in _avatar_btns.keys():
		var aid: String = str(key)
		var entry: Dictionary = _avatar_btns[aid]
		var btn: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var col: Color = entry["color"] as Color
		if aid == _selected_avatar:
			UITheme.style_button(btn, col.lerp(UITheme.BG_SURFACE, 0.84), col, UITheme.TEXT_DARK, 14, 14)
			lbl.add_theme_color_override("font_color", col.darkened(0.20))
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 14)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	for key in _inst_btns.keys():
		var iid: String = str(key)
		var entry: Dictionary = _inst_btns[iid]
		var btn: Button = entry["btn"] as Button
		var lbl: Label = entry["lbl"] as Label
		var col: Color = entry["color"] as Color
		if iid == _selected_instrument:
			UITheme.style_button(btn, col.lerp(UITheme.BG_SURFACE, 0.84), col, UITheme.TEXT_DARK, 13, 14)
			lbl.add_theme_color_override("font_color", col.darkened(0.20))
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 13)
			lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

	for key in _range_btns.keys():
		var rid: String = str(key)
		var btn: Button = _range_btns[rid] as Button
		UITheme.style_segmented_button(btn, rid == _selected_range, UITheme.PURPLE, 13)


func _on_create_profile() -> void:
	var nm := _name_input.text.strip_edges()
	if nm.is_empty():
		nm = "Player %d" % (AppState.get_profiles().size() + 1)
	AppState.create_profile(nm, _selected_avatar, _selected_instrument, _selected_range)
	_name_input.text = ""
	AudioEngine.play_sfx_correct()
	refresh()
