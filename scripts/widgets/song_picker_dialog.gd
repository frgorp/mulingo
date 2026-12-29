class_name SongPickerDialog
extends Control

# Responsive Full-Screen Modal Picker Dialog for Songs, Pop Hits, Duet Pieces & Cultural Scales.
# Adapts cleanly across Desktop (1440x900), Tablet (1280x800), and Mobile (360-412dp) with zero overflow.

signal item_selected(item_id: String)
signal import_requested
signal closed

const SMALL_MOBILE_BREAKPOINT := 560.0
const LEVEL_DEFS := [
	{"id": 0, "full": "All Levels", "short": "All"},
	{"id": 1, "full": "Lv 1: First Songs", "short": "Lv 1"},
	{"id": 2, "full": "Lv 2: Folk & Fun", "short": "Lv 2"},
	{"id": 3, "full": "Lv 3: World & Pop", "short": "Lv 3"},
	{"id": 4, "full": "Lv 4: Showpieces", "short": "Lv 4"},
]

var _mode: String = "songbook" # "songbook", "pop", "duet", "world"
var _current_id: String = ""
var _level_filter: int = 0
var _region_filter: String = "all"
var _search_query: String = ""
var _last_card_w: float = 0.0
var _last_cols: int = 2
var _last_small_mob: bool = false

var _card: PanelContainer
var _hdr_box: BoxContainer
var _title_lbl: Label
var _sub_lbl: Label
var _import_btn: Button
var _close_btn: Button
var _search_input: LineEdit
var _filter_box: VBoxContainer
var _level_btns: Dictionary = {}
var _region_btns: Dictionary = {}
var _scroll: ScrollContainer
var _cards_grid: GridContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func open_for_songbook(current_song_id: String) -> void:
	_mode = "songbook"
	_current_id = current_song_id
	_reset_search()
	_title_lbl.text = "Choose a Song (%d Songs)" % SongbookCatalog.get_all_songs().size()
	_sub_lbl.text = "Search or filter by skill level & culture — or import MusicXML, MIDI & sheet photos!"
	_search_input.placeholder_text = "Search songs, cultures, or keys..."
	_import_btn.visible = true
	_filter_box.visible = true
	_update_responsive_layout()
	_refresh_filter_styles()
	_rebuild_cards()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	visible = true


func open_for_pop(current_song_id: String) -> void:
	_mode = "pop"
	_current_id = current_song_id
	_reset_search()
	_title_lbl.text = "Choose a Pop Band Song"
	_sub_lbl.text = "Multi-section Verse / Pre-Chorus / Chorus pop arrangements with live drums & bass!"
	_search_input.placeholder_text = "Search pop songs or vibes..."
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	visible = true


func open_for_duet(current_song_id: String) -> void:
	_mode = "duet"
	_current_id = current_song_id
	_reset_search()
	_title_lbl.text = "Choose a Duet Piece (%d Duets)" % DuetCatalog.SONGS.size()
	_sub_lbl.text = "Two-part arrangements (plus Free Jam!) with independent instruments & difficulty."
	_search_input.placeholder_text = "Search duet pieces..."
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	visible = true


func open_for_world_scales(current_scale_id: String) -> void:
	_mode = "world"
	_current_id = current_scale_id
	_reset_search()
	_title_lbl.text = "World Cultural Scales (9 Traditions)"
	_sub_lbl.text = "Explore authentic scales from China, Japan, India, Middle East, Spain, Ireland & Blues."
	_search_input.placeholder_text = "Search scales or cultures..."
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	if _scroll != null:
		_scroll.scroll_vertical = 0
	visible = true


func _reset_search() -> void:
	_search_query = ""
	if _search_input != null and not _search_input.text.is_empty():
		_search_input.text = ""


func _effective_viewport_size() -> Vector2:
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)
	return vp


func _is_small_mobile() -> bool:
	return _effective_viewport_size().x < SMALL_MOBILE_BREAKPOINT


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.14, 0.12, 0.10, 0.50)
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

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 22, true))
	center.add_child(_card)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	_card.add_child(root_v)

	# Responsive Header Row (stacks cleanly on narrow screens)
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_hdr_box)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(tv)

	_title_lbl = UITheme.make_heading("Choose a Song", 21, UITheme.TEXT_DARK)
	tv.add_child(_title_lbl)
	_sub_lbl = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	tv.add_child(_sub_lbl)

	var act_row := HBoxContainer.new()
	act_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_row.add_theme_constant_override("separation", 8)
	_hdr_box.add_child(act_row)

	_import_btn = Button.new()
	_import_btn.text = "+ Import Sheet"
	_import_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_button(_import_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14, 12)
	_import_btn.pressed.connect(func():
		visible = false
		import_requested.emit()
	)
	act_row.add_child(_import_btn)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.custom_minimum_size = Vector2(82, 42)
	UITheme.style_soft_button(_close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 12)
	_close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	act_row.add_child(_close_btn)

	# Search bar (48px tall & 16px text on mobile, always accessible at top)
	_search_input = LineEdit.new()
	_search_input.placeholder_text = "Search songs, cultures, or keys..."
	_search_input.clear_button_enabled = true
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.custom_minimum_size = Vector2(0, 44)
	_search_input.add_theme_font_override("font", UITheme.get_body_font())
	_search_input.add_theme_font_size_override("font_size", 15)
	_search_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_search_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	var search_sb := UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 14, 1, 0)
	search_sb.content_margin_left = 14
	search_sb.content_margin_right = 14
	search_sb.content_margin_top = 8
	search_sb.content_margin_bottom = 8
	var search_focus := search_sb.duplicate() as StyleBoxFlat
	search_focus.bg_color = Color.WHITE
	search_focus.border_color = UITheme.BLUE
	search_focus.set_border_width_all(2)
	_search_input.add_theme_stylebox_override("normal", search_sb)
	_search_input.add_theme_stylebox_override("focus", search_focus)
	_search_input.text_changed.connect(func(new_text: String):
		_search_query = new_text.strip_edges().to_lower()
		_rebuild_cards()
	)
	root_v.add_child(_search_input)

	# Scrollable Responsive Body (contains Filters + Cards Grid so mobile gets full browsing height)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_scroll)

	var scroll_v := VBoxContainer.new()
	scroll_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_v.add_theme_constant_override("separation", 10)
	_scroll.add_child(scroll_v)

	# Songbook Filters (only shown in "songbook" mode)
	_filter_box = VBoxContainer.new()
	_filter_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_box.add_theme_constant_override("separation", 8)
	scroll_v.add_child(_filter_box)

	var lv_row := HFlowContainer.new()
	lv_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_row.add_theme_constant_override("h_separation", 6)
	lv_row.add_theme_constant_override("v_separation", 6)
	_filter_box.add_child(lv_row)
	for raw_lv in LEVEL_DEFS:
		var lv: Dictionary = raw_lv
		var lnum: int = int(lv["id"])
		var lb := Button.new()
		lb.text = str(lv["full"])
		lb.custom_minimum_size = Vector2(0, 38)
		lb.pressed.connect(func():
			_level_filter = lnum
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_level_btns[lnum] = lb
		lv_row.add_child(lb)

	var reg_row := HFlowContainer.new()
	reg_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reg_row.add_theme_constant_override("h_separation", 6)
	reg_row.add_theme_constant_override("v_separation", 6)
	_filter_box.add_child(reg_row)
	for raw_reg in SongbookCatalog.REGION_FILTERS:
		var reg: Dictionary = raw_reg
		var rid: String = str(reg["id"])
		var rb := Button.new()
		rb.text = "My Sheets & Files" if rid == "imported" else str(reg["label"])
		rb.custom_minimum_size = Vector2(0, 38)
		rb.pressed.connect(func():
			_region_filter = rid
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_region_btns[rid] = rb
		reg_row.add_child(rb)

	# Responsive Item Cards Grid (2-col >= 720px, 1-col < 720px)
	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 10)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	scroll_v.add_child(_cards_grid)


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp := _effective_viewport_size()
	var small_mob := vp.x < SMALL_MOBILE_BREAKPOINT

	var card_w := maxf(280.0, vp.x - 16.0) if small_mob else minf(maxf(280.0, vp.x - 24.0), 960.0)
	var card_h := maxf(360.0, vp.y - 24.0) if small_mob else minf(maxf(360.0, vp.y - 24.0), 640.0)
	_card.custom_minimum_size = Vector2(card_w, card_h)

	var card_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 20 if small_mob else 22, true)
	if small_mob:
		card_sb.content_margin_left = 12
		card_sb.content_margin_right = 12
		card_sb.content_margin_top = 12
		card_sb.content_margin_bottom = 12
	_card.add_theme_stylebox_override("panel", card_sb)

	if _hdr_box != null:
		_hdr_box.vertical = (vp.x < 680.0)
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 21)
	if _sub_lbl != null:
		_sub_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 13)
	if _import_btn != null:
		_import_btn.custom_minimum_size = Vector2(0, 46 if small_mob else 40)
		_import_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
		UITheme.style_button(_import_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 15 if small_mob else 13, 12)
	if _close_btn != null:
		_close_btn.custom_minimum_size = Vector2(88 if small_mob else 80, 46 if small_mob else 40)
		UITheme.style_soft_button(_close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)
	if _search_input != null:
		_search_input.custom_minimum_size = Vector2(0, 48 if small_mob else 42)
		_search_input.add_theme_font_size_override("font_size", 16 if small_mob else 14)

	_refresh_filter_styles()

	var new_cols := 2 if vp.x >= 720.0 else 1
	var width_changed := absf(card_w - _last_card_w) > 24.0
	var cols_changed := (new_cols != _last_cols)
	var mob_changed := (small_mob != _last_small_mob)
	_last_card_w = card_w
	_last_cols = new_cols
	_last_small_mob = small_mob

	if _cards_grid != null:
		_cards_grid.columns = new_cols
		if visible and (cols_changed or width_changed or mob_changed):
			_rebuild_cards()


func _refresh_filter_styles() -> void:
	var small_mob := _is_small_mobile()
	var chip_h := 44.0 if small_mob else 36.0
	var chip_fs := 14 if small_mob else 12
	var chip_pad_x := 11 if small_mob else 12

	for raw_lv in LEVEL_DEFS:
		var lv_def: Dictionary = raw_lv
		var lv: int = int(lv_def["id"])
		if not _level_btns.has(lv):
			continue
		var b: Button = _level_btns[lv] as Button
		b.text = str(lv_def["short"]) if small_mob else str(lv_def["full"])
		b.custom_minimum_size = Vector2(0, chip_h)
		UITheme.style_segmented_button(b, lv == _level_filter, UITheme.RED, chip_fs)
		if small_mob:
			b.add_theme_font_override("font", UITheme.get_display_font())
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := b.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = chip_pad_x
				sb.content_margin_right = chip_pad_x

	for key in _region_btns.keys():
		var rid: String = str(key)
		var b: Button = _region_btns[rid] as Button
		b.custom_minimum_size = Vector2(0, chip_h)
		UITheme.style_segmented_button(b, rid == _region_filter, UITheme.BLUE, chip_fs)
		if small_mob:
			b.add_theme_font_override("font", UITheme.get_display_font())
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := b.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = chip_pad_x
				sb.content_margin_right = chip_pad_x


func _matches_search(fields: Array[String]) -> bool:
	if _search_query.is_empty():
		return true
	for f in fields:
		if f.to_lower().contains(_search_query):
			return true
	return false


func _rebuild_cards() -> void:
	if _cards_grid == null:
		return
	for c in _cards_grid.get_children():
		c.queue_free()

	var shown_count := 0
	if _mode == "songbook":
		var songs := SongbookCatalog.filter_songs(_level_filter, _region_filter)
		for raw_s in songs:
			var s: Dictionary = raw_s
			var sid := str(s["id"])
			var title_str := str(s["title"])
			var culture_str := str(s["culture"])
			var scale_str := str(s["scale_tag"])
			var key_sig: String = str(s.get("key_signature", "C")).strip_edges()
			if not _matches_search([title_str, culture_str, scale_str, key_sig]):
				continue
			var lv := int(s["level"])
			var stars := AppState.get_lesson_stars("songbook_" + sid, AppState.get_active_instrument())
			var st_str := ""
			for i in range(3):
				st_str += "★" if i < stars else "☆"
			var col := UITheme.GREEN if lv == 1 else (UITheme.BLUE if lv == 2 else (UITheme.ORANGE if lv == 3 else UITheme.RED))
			var time_sig: String = str(s.get("time_signature", "")).strip_edges()
			var has_lh: bool = s.has("lh_notes") and typeof(s["lh_notes"]) == TYPE_ARRAY and not (s["lh_notes"] as Array).is_empty()
			var sub_txt: String = "%s  ·  %s" % [culture_str, scale_str]
			if has_lh or (not key_sig.is_empty() and key_sig != "C"):
				var meta_parts: Array[String] = []
				if not key_sig.is_empty():
					meta_parts.append("Key %s" % key_sig)
				if not time_sig.is_empty():
					meta_parts.append(time_sig)
				if has_lh:
					meta_parts.append("2-Hand")
				sub_txt = "%s  ·  %s" % [" · ".join(meta_parts), culture_str]
			_add_picker_card(
				sid,
				title_str,
				sub_txt,
				"Lv %d" % lv,
				col,
				st_str if stars > 0 else "",
				"Play"
			)
			shown_count += 1
		if shown_count == 0:
			var empty_msg := "No songs match '%s' — try clearing search or switching filters!" % _search_input.text.strip_edges() if not _search_query.is_empty() else "No songs match this filter yet — try 'All Cultures' or click '+ Import Sheet'!"
			_cards_grid.add_child(UITheme.make_label(empty_msg, 15, UITheme.TEXT_MUTED))
	elif _mode == "pop":
		var pop_inst := AppState.get_active_instrument()
		for raw_s in PopSongCatalog.SONGS:
			var s: Dictionary = raw_s
			var sid := str(s["id"])
			var title_str := str(s["title"])
			var vibe_str := str(s["vibe"])
			if not _matches_search([title_str, vibe_str]):
				continue
			var p_stars := AppState.get_lesson_stars("pop_" + sid, pop_inst)
			var pst_str := ""
			for i in range(3):
				pst_str += "★" if i < p_stars else "☆"
			_add_picker_card(
				sid,
				title_str,
				"%s  ·  %d BPM" % [vibe_str, int(s["bpm"])],
				"POP",
				UITheme.RED,
				pst_str if p_stars > 0 else "",
				"Play"
			)
			shown_count += 1
		if shown_count == 0:
			_cards_grid.add_child(UITheme.make_label("No pop songs match your search.", 15, UITheme.TEXT_MUTED))
	elif _mode == "duet":
		for raw_s in DuetCatalog.SONGS:
			var s: Dictionary = raw_s
			var sid := str(s["id"])
			var title_str := str(s["title"])
			var sub_s := str(s["subtitle"])
			if not _matches_search([title_str, sub_s]):
				continue
			_add_picker_card(
				sid,
				title_str,
				"%s  ·  %d BPM" % [sub_s, int(s["bpm"])],
				"JAM" if bool(s.get("is_free_jam", false)) else "2P",
				UITheme.PURPLE,
				"",
				"Play"
			)
			shown_count += 1
		if shown_count == 0:
			_cards_grid.add_child(UITheme.make_label("No duets match your search.", 15, UITheme.TEXT_MUTED))
	elif _mode == "world":
		for raw_wid in MusicTheory.WORLD_SCALE_ORDER:
			var wid: String = str(raw_wid)
			var ws: Dictionary = MusicTheory.WORLD_SCALES[wid]
			var name_str := str(ws["name"])
			var cult_str := str(ws["culture"])
			var form_str := str(ws["formula"])
			if not _matches_search([name_str, cult_str, form_str]):
				continue
			var ws_col: Color = ws["color"] as Color
			_add_picker_card(
				wid,
				name_str,
				"%s  ·  %s" % [cult_str, form_str],
				cult_str.substr(0, 3).to_upper(),
				ws_col,
				"",
				"Select"
			)
			shown_count += 1
		if shown_count == 0:
			_cards_grid.add_child(UITheme.make_label("No scales match your search.", 15, UITheme.TEXT_MUTED))


func _select_item(item_id: String) -> void:
	visible = false
	item_selected.emit(item_id)


func _add_picker_card(
	item_id: String,
	title: String,
	subtitle: String,
	badge_txt: String,
	badge_col: Color,
	right_txt: String,
	action_verb: String = "Play"
) -> void:
	var is_sel := (item_id == _current_id)
	var small_mob := _is_small_mobile()
	var chosen := item_id

	var row_card := PanelContainer.new()
	row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var card_bg := badge_col.lerp(UITheme.BG_SURFACE, 0.89) if is_sel else UITheme.BG_SURFACE
	var card_border := badge_col if is_sel else UITheme.BORDER_HAIRLINE
	var row_sb := UITheme.make_card_style(card_bg, card_border, 16, is_sel)
	row_sb.content_margin_left = 12
	row_sb.content_margin_right = 12
	row_sb.content_margin_top = 10
	row_sb.content_margin_bottom = 10
	if is_sel:
		row_sb.border_width_left = 2
		row_sb.border_width_top = 2
		row_sb.border_width_right = 2
		row_sb.border_width_bottom = 3
	row_card.add_theme_stylebox_override("panel", row_sb)
	row_card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select_item(chosen)
	)

	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 10)
	row_card.add_child(hb)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 4)
	hb.add_child(tv)

	var meta_hb := HBoxContainer.new()
	meta_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_hb.add_theme_constant_override("separation", 8)
	tv.add_child(meta_hb)

	var pill := UITheme.make_pill(badge_txt, badge_col, Color.WHITE, 12)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_hb.add_child(pill)

	if not right_txt.is_empty():
		var r_lbl := Label.new()
		r_lbl.text = right_txt
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		r_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_lbl.add_theme_font_override("font", UITheme.get_display_font())
		r_lbl.add_theme_font_size_override("font_size", 14)
		r_lbl.add_theme_color_override("font_color", UITheme.YELLOW_SHADOW)
		meta_hb.add_child(r_lbl)

	var title_fs := 17 if small_mob else 16
	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_override("font", UITheme.get_display_font())
	t_lbl.add_theme_font_size_override("font_size", title_fs)
	t_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	tv.add_child(t_lbl)

	var sub_fs := 14 if small_mob else 12
	var s_lbl := Label.new()
	s_lbl.text = subtitle
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_override("font", UITheme.get_body_font())
	s_lbl.add_theme_font_size_override("font_size", sub_fs)
	s_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	tv.add_child(s_lbl)

	var act_btn := Button.new()
	act_btn.text = "Playing" if is_sel else action_verb
	act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_btn.custom_minimum_size = Vector2(78 if small_mob else 82, 48 if small_mob else 42)
	if is_sel:
		UITheme.style_button(act_btn, badge_col, badge_col.darkened(0.20), Color.WHITE, 14 if small_mob else 13, 12)
	else:
		UITheme.style_soft_button(act_btn, badge_col.lerp(UITheme.BG_SURFACE, 0.84), badge_col.darkened(0.22), 15 if small_mob else 13, 12)
	for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		var asb := act_btn.get_theme_stylebox(st_name) as StyleBoxFlat
		if asb != null:
			asb.content_margin_left = 10
			asb.content_margin_right = 10
	act_btn.pressed.connect(func(): _select_item(chosen))
	hb.add_child(act_btn)

	_cards_grid.add_child(row_card)
