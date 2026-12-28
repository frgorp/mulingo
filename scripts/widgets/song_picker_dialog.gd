class_name SongPickerDialog
extends Control

# Clean Full-Screen Modal Picker Dialog for Songs, Pop Hits, Duet Pieces & Cultural Scales!
# Keeps the main play screen spacious & calm instead of cluttering the top with walls of song buttons.

signal item_selected(item_id: String)
signal import_requested
signal closed

var _mode: String = "songbook" # "songbook", "pop", "duet", "world"
var _current_id: String = ""
var _level_filter: int = 0
var _region_filter: String = "all"

var _title_lbl: Label
var _sub_lbl: Label
var _import_btn: Button
var _filter_box: VBoxContainer
var _level_btns: Dictionary = {}
var _region_btns: Dictionary = {}
var _cards_grid: GridContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func open_for_songbook(current_song_id: String) -> void:
	_mode = "songbook"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Song (%d Songs Across Levels & Cultures)" % SongbookCatalog.get_all_songs().size()
	_sub_lbl.text = "Filter by skill level or world culture — or import your own sheet music photo!"
	_import_btn.visible = true
	_filter_box.visible = true
	_refresh_filter_styles()
	_rebuild_cards()
	visible = true


func open_for_pop(current_song_id: String) -> void:
	_mode = "pop"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Pop Band Song"
	_sub_lbl.text = "Full multi-section Verse / Pre-Chorus / Chorus pop arrangements with live drums & bass!"
	_import_btn.visible = false
	_filter_box.visible = false
	_rebuild_cards()
	visible = true


func open_for_duet(current_song_id: String) -> void:
	_mode = "duet"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Duet Piece (%d Duets)" % DuetCatalog.SONGS.size()
	_sub_lbl.text = "Two-part arrangements (plus Free Jam!) where each player picks their own instrument & difficulty!"
	_import_btn.visible = false
	_filter_box.visible = false
	_rebuild_cards()
	visible = true


func open_for_world_scales(current_scale_id: String) -> void:
	_mode = "world"
	_current_id = current_scale_id
	_title_lbl.text = "Choose a World Cultural Scale (9 Traditions)"
	_sub_lbl.text = "Explore authentic musical scales from China, Japan, India, Middle East, Spain, Ireland & Jazz/Blues!"
	_import_btn.visible = false
	_filter_box.visible = false
	_rebuild_cards()
	visible = true


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.12, 0.10, 0.16, 0.50)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			visible = false
			closed.emit()
	)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(980, 610)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BLUE, 22, 3, 6))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	hdr.add_child(tv)

	_title_lbl = UITheme.make_label("Choose a Song", 21, UITheme.TEXT_DARK)
	tv.add_child(_title_lbl)
	_sub_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	tv.add_child(_sub_lbl)

	_import_btn = Button.new()
	_import_btn.text = "+ Import Sheet Photo"
	_import_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_import_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13)
	_import_btn.pressed.connect(func():
		visible = false
		import_requested.emit()
	)
	hdr.add_child(_import_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(close_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 14)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Songbook Filters (only shown in "songbook" mode)
	_filter_box = VBoxContainer.new()
	_filter_box.add_theme_constant_override("separation", 6)
	root_v.add_child(_filter_box)

	var lv_row := HFlowContainer.new()
	lv_row.add_theme_constant_override("h_separation", 6)
	lv_row.add_theme_constant_override("v_separation", 5)
	_filter_box.add_child(lv_row)
	for lv in [[0, "All Levels"], [1, "Lv 1: First Songs"], [2, "Lv 2: Folk & Fun"], [3, "Lv 3: World & Pop"], [4, "Lv 4: Showpieces"]]:
		var lnum: int = int(lv[0])
		var lb := Button.new()
		lb.text = str(lv[1])
		lb.pressed.connect(func():
			_level_filter = lnum
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_level_btns[lnum] = lb
		lv_row.add_child(lb)

	var reg_row := HFlowContainer.new()
	reg_row.add_theme_constant_override("h_separation", 6)
	reg_row.add_theme_constant_override("v_separation", 5)
	_filter_box.add_child(reg_row)
	for reg in SongbookCatalog.REGION_FILTERS:
		var rid: String = str(reg["id"])
		var rb := Button.new()
		rb.text = str(reg["label"])
		rb.pressed.connect(func():
			_region_filter = rid
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_region_btns[rid] = rb
		reg_row.add_child(rb)

	# Scrollable 2-Column Item Cards Grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 10)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_cards_grid)


func _refresh_filter_styles() -> void:
	for lv in _level_btns.keys():
		var b: Button = _level_btns[lv]
		if int(lv) == _level_filter:
			UITheme.style_button(b, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	for rid in _region_btns.keys():
		var b: Button = _region_btns[rid]
		if rid == _region_filter:
			UITheme.style_button(b, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)


func _rebuild_cards() -> void:
	for c in _cards_grid.get_children():
		c.queue_free()

	if _mode == "songbook":
		var songs := SongbookCatalog.filter_songs(_level_filter, _region_filter)
		if songs.is_empty():
			_cards_grid.add_child(UITheme.make_label("No songs match this filter yet — try 'All Cultures' or click '+ Import Sheet Photo'!", 14, UITheme.TEXT_MUTED))
			return
		for s in songs:
			var sid := str(s["id"])
			var lv := int(s["level"])
			var stars := AppState.get_lesson_stars("songbook_" + sid)
			var st_str := ""
			for i in range(3):
				st_str += "★" if i < stars else "☆"
			var col := UITheme.GREEN if lv == 1 else (UITheme.BLUE if lv == 2 else (UITheme.ORANGE if lv == 3 else UITheme.RED))
			_add_picker_card(
				sid,
				str(s["title"]),
				"%s  ·  %s" % [str(s["culture"]), str(s["scale_tag"])],
				"Lv %d" % lv,
				col,
				st_str if stars > 0 else ""
			)
	elif _mode == "pop":
		for s in PopSongCatalog.SONGS:
			var sid := str(s["id"])
			_add_picker_card(
				sid,
				str(s["title"]),
				"%s  ·  %d BPM" % [str(s["vibe"]), int(s["bpm"])],
				"POP",
				UITheme.RED,
				""
			)
	elif _mode == "duet":
		for s in DuetCatalog.SONGS:
			var sid := str(s["id"])
			_add_picker_card(
				sid,
				str(s["title"]),
				"%s  ·  %d BPM" % [str(s["subtitle"]), int(s["bpm"])],
				"JAM" if bool(s.get("is_free_jam", false)) else "2P",
				UITheme.PURPLE,
				""
			)
	elif _mode == "world":
		for wid in MusicTheory.WORLD_SCALE_ORDER:
			var ws: Dictionary = MusicTheory.WORLD_SCALES[wid]
			_add_picker_card(
				str(wid),
				str(ws["name"]),
				"%s  ·  %s" % [str(ws["culture"]), str(ws["formula"])],
				str(ws["culture"]).substr(0, 3).to_upper(),
				ws["color"],
				""
			)


func _add_picker_card(
	item_id: String,
	title: String,
	subtitle: String,
	badge_txt: String,
	badge_col: Color,
	right_txt: String
) -> void:
	var is_sel := (item_id == _current_id)
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(430, 68)
	if is_sel:
		UITheme.style_button(btn, Color("#F6EFE2"), badge_col, UITheme.TEXT_DARK, 14, 14)
	else:
		UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)

	var mg := MarginContainer.new()
	mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 10)
	mg.add_theme_constant_override("margin_right", 10)
	btn.add_child(mg)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	mg.add_child(hb)

	var pill := UITheme.make_pill(badge_txt, badge_col, Color.WHITE, 12)
	pill.custom_minimum_size = Vector2(54, 34)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pill)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 2)
	hb.add_child(tv)

	var t_lbl := UITheme.make_label(title, 15, UITheme.TEXT_DARK)
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	t_lbl.clip_text = true
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(t_lbl)

	var s_lbl := UITheme.make_label(subtitle, 11, UITheme.TEXT_MUTED)
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	s_lbl.clip_text = true
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(s_lbl)

	if not right_txt.is_empty():
		var r_lbl := UITheme.make_label(right_txt, 14, UITheme.YELLOW_SHADOW)
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		r_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(r_lbl)
	elif is_sel:
		var a_pill := UITheme.make_pill("PLAYING", badge_col, Color.WHITE, 10)
		a_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(a_pill)

	var chosen := item_id
	btn.pressed.connect(func():
		visible = false
		item_selected.emit(chosen)
	)
	_cards_grid.add_child(btn)
