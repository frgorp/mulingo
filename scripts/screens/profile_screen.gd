class_name ProfileScreen
extends Control

# Multi-profile kid switcher & creator screen (name, avatar, primary instrument, vocal range, color keys).

signal closed

var _profiles_box: VBoxContainer
var _name_input: LineEdit
var _selected_avatar: String = "pip"
var _selected_instrument: String = MusicTheory.INSTRUMENT_PIANO
var _selected_range: String = "kids"
var _avatar_btns: Dictionary = {}
var _inst_btns: Dictionary = {}
var _range_btns: Dictionary = {}
var _color_keys_check: CheckButton
var _hide_cues_check: CheckButton
var _cloud_status_lbl: Label
var _cloud_signin_btn: Button
var _cloud_sync_btn: Button
var _cloud_signout_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 28)
	margin.custom_minimum_size = Vector2(920, 0)
	margin.add_child(col)
	center.add_child(margin)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	col.add_child(header)

	var title := UITheme.make_label("Kid Profiles & Settings", 26, UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Done"
	UITheme.style_button(close_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	close_btn.pressed.connect(func(): closed.emit())
	header.add_child(close_btn)

	# Existing profiles card
	var list_card := PanelContainer.new()
	list_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	col.add_child(list_card)

	var list_inner := VBoxContainer.new()
	list_inner.add_theme_constant_override("separation", 10)
	list_card.add_child(list_inner)
	list_inner.add_child(UITheme.make_label("Switch Player", 19, UITheme.TEXT_DARK))

	_profiles_box = VBoxContainer.new()
	_profiles_box.add_theme_constant_override("separation", 8)
	list_inner.add_child(_profiles_box)

	# Settings for current player
	var settings_card := PanelContainer.new()
	settings_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	col.add_child(settings_card)

	var set_v := VBoxContainer.new()
	set_v.add_theme_constant_override("separation", 10)
	settings_card.add_child(set_v)
	set_v.add_child(UITheme.make_label("Active Player Preferences", 19, UITheme.TEXT_DARK))

	_color_keys_check = CheckButton.new()
	_color_keys_check.text = "Rainbow Note Colors on Piano & Staff (Great for young kids!)"
	for ck in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		_color_keys_check.add_theme_color_override(ck, UITheme.TEXT_DARK)
	_color_keys_check.add_theme_font_size_override("font_size", 16)
	_color_keys_check.toggled.connect(func(on: bool): AppState.set_color_keys_enabled(on))
	set_v.add_child(_color_keys_check)

	_hide_cues_check = CheckButton.new()
	_hide_cues_check.text = "Sight-Reading Mode: Hide Keyboard & Visual Cues (Read Notes on Staff!)"
	for ck in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		_hide_cues_check.add_theme_color_override(ck, UITheme.TEXT_DARK)
	_hide_cues_check.add_theme_font_size_override("font_size", 16)
	_hide_cues_check.toggled.connect(func(on: bool): AppState.set_hide_visual_cues(on))
	set_v.add_child(_hide_cues_check)

	# Offline-First Family Cloud Sync Card (Google + Firebase)
	var cloud_card := PanelContainer.new()
	cloud_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#EEF4F6"), UITheme.BLUE, 18, 2, 3))
	col.add_child(cloud_card)

	var clv := VBoxContainer.new()
	clv.add_theme_constant_override("separation", 8)
	cloud_card.add_child(clv)
	clv.add_child(UITheme.make_label("Family Cloud Sync (Offline-First + Google / Firebase)", 18, UITheme.TEXT_DARK))
	_cloud_status_lbl = UITheme.make_label("Offline Only — all kid profiles save locally on this device.", 14, UITheme.TEXT_MUTED)
	clv.add_child(_cloud_status_lbl)

	var cl_row := HFlowContainer.new()
	cl_row.add_theme_constant_override("h_separation", 8)
	cl_row.add_theme_constant_override("v_separation", 8)
	clv.add_child(cl_row)

	_cloud_signin_btn = Button.new()
	_cloud_signin_btn.text = "Sign in with Google"
	UITheme.style_button(_cloud_signin_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_cloud_signin_btn.pressed.connect(func(): CloudSync.start_google_sign_in())
	cl_row.add_child(_cloud_signin_btn)

	_cloud_sync_btn = Button.new()
	_cloud_sync_btn.text = "Sync Now"
	UITheme.style_button(_cloud_sync_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_cloud_sync_btn.pressed.connect(func(): CloudSync.sync_now())
	cl_row.add_child(_cloud_sync_btn)

	_cloud_signout_btn = Button.new()
	_cloud_signout_btn.text = "Sign Out"
	UITheme.style_outline_button(_cloud_signout_btn, UITheme.RED, UITheme.RED, 14)
	_cloud_signout_btn.pressed.connect(func(): CloudSync.sign_out())
	cl_row.add_child(_cloud_signout_btn)

	CloudSync.auth_changed.connect(func(_st): _refresh_cloud_ui())
	CloudSync.sync_finished.connect(func(_ok, _msg): _refresh_cloud_ui())

	# Create New Profile Card
	var create_card := PanelContainer.new()
	create_card.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	col.add_child(create_card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	create_card.add_child(cv)
	cv.add_child(UITheme.make_label("Add a New Kid Profile", 19, UITheme.TEXT_DARK))

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter kid's name (e.g., Leo, Maya)..."
	_name_input.custom_minimum_size = Vector2(0, 44)
	_name_input.add_theme_font_size_override("font_size", 17)
	_name_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_name_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_name_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("#FBF6EB"), UITheme.BORDER_SOFT, 12, 2, 0))
	_name_input.add_theme_stylebox_override("focus", UITheme.make_panel_style(Color.WHITE, UITheme.BLUE, 12, 2, 0))
	cv.add_child(_name_input)

	cv.add_child(UITheme.make_label("Pick an Avatar:", 15, UITheme.TEXT_MUTED))
	var av_row := HFlowContainer.new()
	av_row.add_theme_constant_override("h_separation", 8)
	av_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(av_row)
	for a in AppState.AVATARS:
		var b := Button.new()
		b.text = "%s (%s)" % [a["label"], a["glyph"]]
		var aid: String = a["id"]
		b.pressed.connect(func():
			_selected_avatar = aid
			_refresh_picker_styles()
		)
		_avatar_btns[aid] = b
		av_row.add_child(b)

	cv.add_child(UITheme.make_label("Choose Starting Instrument (changeable anytime!):", 15, UITheme.TEXT_MUTED))
	var inst_row := HFlowContainer.new()
	inst_row.add_theme_constant_override("h_separation", 8)
	inst_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(inst_row)
	for iid in MusicTheory.INSTRUMENT_ORDER:
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		var b := Button.new()
		b.text = "%s — %s" % [info["name"], info["tagline"]]
		b.pressed.connect(func():
			_selected_instrument = iid
			_refresh_picker_styles()
		)
		_inst_btns[iid] = b
		inst_row.add_child(b)

	cv.add_child(UITheme.make_label("Singing Voice Range:", 15, UITheme.TEXT_MUTED))
	var rng_row := HFlowContainer.new()
	rng_row.add_theme_constant_override("h_separation", 8)
	rng_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(rng_row)
	for rid in ["kids", "alto", "low"]:
		var rinfo: Dictionary = MusicTheory.VOCAL_RANGES[rid]
		var b := Button.new()
		b.text = "%s (%s)" % [rinfo["name"], rinfo["label"]]
		b.pressed.connect(func():
			_selected_range = rid
			_refresh_picker_styles()
		)
		_range_btns[rid] = b
		rng_row.add_child(b)

	var add_btn := Button.new()
	add_btn.text = "+ Create Kid Profile"
	add_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(add_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 18)
	add_btn.pressed.connect(_on_create_profile)
	cv.add_child(add_btn)

	refresh()


func refresh() -> void:
	for c in _profiles_box.get_children():
		c.queue_free()

	var active := AppState.get_active_profile()
	var active_id := str(active.get("id", ""))
	_color_keys_check.button_pressed = AppState.get_color_keys_enabled()
	if _hide_cues_check != null:
		_hide_cues_check.button_pressed = AppState.get_hide_visual_cues()

	var profiles := AppState.get_profiles()
	for p in profiles:
		var pid := str(p.get("id", ""))
		var is_active := pid == active_id
		var av := AppState.get_avatar_info(str(p.get("avatar", "pip")))
		var inst_info: Dictionary = MusicTheory.INSTRUMENTS.get(str(p.get("instrument", "piano")), MusicTheory.INSTRUMENTS["piano"])

		var row_panel := PanelContainer.new()
		var border := UITheme.GREEN if is_active else UITheme.BORDER_SOFT
		row_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#F0F6EF") if is_active else UITheme.BG_CARD, border, 14, 2, 2))
		_profiles_box.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		hb.add_child(UITheme.make_pill(str(av["glyph"]), av["color"], Color.WHITE, 14))

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_v)
		info_v.add_child(UITheme.make_label(str(p.get("name", "Kid")), 18, UITheme.TEXT_DARK))
		info_v.add_child(UITheme.make_label("%s  |  %d XP  |  %d-day streak" % [
			inst_info["name"], int(p.get("xp", 0)), int(p.get("streak", 0))
		], 14, UITheme.TEXT_MUTED))

		if is_active:
			hb.add_child(UITheme.make_pill("ACTIVE", UITheme.GREEN, Color.WHITE, 13))
		else:
			var sel_btn := Button.new()
			sel_btn.text = "Select"
			UITheme.style_button(sel_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15)
			sel_btn.pressed.connect(func():
				AppState.select_profile(pid)
				AudioEngine.play_sfx_tap()
				refresh()
			)
			hb.add_child(sel_btn)

		if profiles.size() > 1:
			var del_btn := Button.new()
			del_btn.text = "Remove"
			UITheme.style_outline_button(del_btn, UITheme.RED, UITheme.RED, 14)
			del_btn.pressed.connect(func():
				AppState.delete_profile(pid)
				refresh()
			)
			hb.add_child(del_btn)

	_refresh_picker_styles()
	_refresh_cloud_ui()


func _refresh_cloud_ui() -> void:
	if _cloud_status_lbl == null:
		return
	var st := CloudSync.get_status()
	_cloud_status_lbl.text = str(st["message"])
	var signed := bool(st["signed_in"])
	_cloud_signin_btn.visible = not signed
	_cloud_sync_btn.visible = signed
	_cloud_signout_btn.visible = signed


func _refresh_picker_styles() -> void:
	for aid in _avatar_btns.keys():
		var btn: Button = _avatar_btns[aid]
		var av := AppState.get_avatar_info(aid)
		if aid == _selected_avatar:
			UITheme.style_button(btn, av["color"], (av["color"] as Color).darkened(0.2), Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)

	for iid in _inst_btns.keys():
		var btn: Button = _inst_btns[iid]
		var info: Dictionary = MusicTheory.INSTRUMENTS[iid]
		if iid == _selected_instrument:
			UITheme.style_button(btn, info["color"], info["accent"], Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)

	for rid in _range_btns.keys():
		var btn: Button = _range_btns[rid]
		if rid == _selected_range:
			UITheme.style_button(btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)


func _on_create_profile() -> void:
	var nm := _name_input.text.strip_edges()
	if nm.is_empty():
		nm = "Player %d" % (AppState.get_profiles().size() + 1)
	AppState.create_profile(nm, _selected_avatar, _selected_instrument, _selected_range)
	_name_input.text = ""
	AudioEngine.play_sfx_correct()
	refresh()
