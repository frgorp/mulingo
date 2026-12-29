class_name SongPickerDialog
extends Control

# Responsive Full-Screen Modal Picker Dialog for Songs, Pop Hits, Duet Pieces & Cultural Scales.
# Adapts cleanly across Desktop (1440x900), Tablet (1280x800), and Mobile (412x915) with zero overflow.

signal item_selected(item_id: String)
signal import_requested
signal closed

var _mode: String = "songbook" # "songbook", "pop", "duet", "world"
var _current_id: String = ""
var _level_filter: int = 0
var _region_filter: String = "all"
var _last_card_w: float = 0.0
var _last_cols: int = 2

var _card: PanelContainer
var _hdr_box: BoxContainer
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
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func open_for_songbook(current_song_id: String) -> void:
	_mode = "songbook"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Song (%d Songs)" % SongbookCatalog.get_all_songs().size()
	_sub_lbl.text = "Filter by skill level or culture — or import MusicXML, MIDI & sheet photos!"
	_import_btn.visible = true
	_filter_box.visible = true
	_update_responsive_layout()
	_refresh_filter_styles()
	_rebuild_cards()
	visible = true


func open_for_pop(current_song_id: String) -> void:
	_mode = "pop"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Pop Band Song"
	_sub_lbl.text = "Multi-section Verse / Pre-Chorus / Chorus pop arrangements with live drums & bass!"
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	visible = true


func open_for_duet(current_song_id: String) -> void:
	_mode = "duet"
	_current_id = current_song_id
	_title_lbl.text = "Choose a Duet Piece (%d Duets)" % DuetCatalog.SONGS.size()
	_sub_lbl.text = "Two-part arrangements (plus Free Jam!) with independent instruments & difficulty."
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	visible = true


func open_for_world_scales(current_scale_id: String) -> void:
	_mode = "world"
	_current_id = current_scale_id
	_title_lbl.text = "World Cultural Scales (9 Traditions)"
	_sub_lbl.text = "Explore authentic scales from China, Japan, India, Middle East, Spain, Ireland & Blues."
	_import_btn.visible = false
	_filter_box.visible = false
	_update_responsive_layout()
	_rebuild_cards()
	visible = true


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

	# Responsive Header Row (stacks vertically on mobile < 680px)
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_hdr_box)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(tv)

	_title_lbl = UITheme.make_heading("Choose a Song", 20, UITheme.TEXT_DARK)
	tv.add_child(_title_lbl)
	_sub_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	tv.add_child(_sub_lbl)

	var act_row := HBoxContainer.new()
	act_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_row.add_theme_constant_override("separation", 8)
	_hdr_box.add_child(act_row)

	_import_btn = Button.new()
	_import_btn.text = "+ Import Sheet"
	_import_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_import_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13, 12)
	_import_btn.pressed.connect(func():
		visible = false
		import_requested.emit()
	)
	act_row.add_child(_import_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(76, 38)
	UITheme.style_soft_button(close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	act_row.add_child(close_btn)

	# Songbook Filters (only shown in "songbook" mode)
	_filter_box = VBoxContainer.new()
	_filter_box.add_theme_constant_override("separation", 6)
	root_v.add_child(_filter_box)

	var lv_row := HFlowContainer.new()
	lv_row.add_theme_constant_override("h_separation", 6)
	lv_row.add_theme_constant_override("v_separation", 6)
	_filter_box.add_child(lv_row)
	for raw_lv in [[0, "All Levels"], [1, "Lv 1: First Songs"], [2, "Lv 2: Folk & Fun"], [3, "Lv 3: World & Pop"], [4, "Lv 4: Showpieces"]]:
		var lv: Array = raw_lv
		var lnum: int = int(lv[0])
		var lb := Button.new()
		lb.text = str(lv[1])
		lb.custom_minimum_size = Vector2(0, 34)
		lb.pressed.connect(func():
			_level_filter = lnum
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_level_btns[lnum] = lb
		lv_row.add_child(lb)

	var reg_row := HFlowContainer.new()
	reg_row.add_theme_constant_override("h_separation", 6)
	reg_row.add_theme_constant_override("v_separation", 6)
	_filter_box.add_child(reg_row)
	for raw_reg in SongbookCatalog.REGION_FILTERS:
		var reg: Dictionary = raw_reg
		var rid: String = str(reg["id"])
		var rb := Button.new()
		rb.text = "My Sheets & Files" if rid == "imported" else str(reg["label"])
		rb.custom_minimum_size = Vector2(0, 34)
		rb.pressed.connect(func():
			_region_filter = rid
			_refresh_filter_styles()
			_rebuild_cards()
		)
		_region_btns[rid] = rb
		reg_row.add_child(rb)

	# Scrollable Responsive Item Cards Grid (2-col >= 720px, 1-col < 720px)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 10)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_cards_grid)


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)

	var card_w := minf(maxf(280.0, vp.x - 24.0), 960.0)
	var card_h := minf(maxf(360.0, vp.y - 24.0), 620.0)
	_card.custom_minimum_size = Vector2(card_w, card_h)

	if _hdr_box != null:
		_hdr_box.vertical = (vp.x < 680.0)

	var new_cols := 2 if vp.x >= 720.0 else 1
	var width_changed := absf(card_w - _last_card_w) > 24.0
	var cols_changed := (new_cols != _last_cols)
	_last_card_w = card_w
	_last_cols = new_cols

	if _cards_grid != null:
		_cards_grid.columns = new_cols
		if visible and (cols_changed or width_changed):
			_rebuild_cards()


func _refresh_filter_styles() -> void:
	for key in _level_btns.keys():
		var lv: int = int(key)
		var b: Button = _level_btns[lv] as Button
		UITheme.style_segmented_button(b, lv == _level_filter, UITheme.RED, 12)
	for key in _region_btns.keys():
		var rid: String = str(key)
		var b: Button = _region_btns[rid] as Button
		UITheme.style_segmented_button(b, rid == _region_filter, UITheme.BLUE, 12)


func _rebuild_cards() -> void:
	if _cards_grid == null:
		return
	for c in _cards_grid.get_children():
		c.queue_free()

	if _mode == "songbook":
		var songs := SongbookCatalog.filter_songs(_level_filter, _region_filter)
		if songs.is_empty():
			_cards_grid.add_child(UITheme.make_label("No songs match this filter yet — try 'All Cultures' or click '+ Import Sheet'!", 14, UITheme.TEXT_MUTED))
			return
		for raw_s in songs:
			var s: Dictionary = raw_s
			var sid := str(s["id"])
			var lv := int(s["level"])
			var stars := AppState.get_lesson_stars("songbook_" + sid, AppState.get_active_instrument())
			var st_str := ""
			for i in range(3):
				st_str += "★" if i < stars else "☆"
			var col := UITheme.GREEN if lv == 1 else (UITheme.BLUE if lv == 2 else (UITheme.ORANGE if lv == 3 else UITheme.RED))
			var key_sig: String = str(s.get("key_signature", "C")).strip_edges()
			var time_sig: String = str(s.get("time_signature", "")).strip_edges()
			var has_lh: bool = s.has("lh_notes") and typeof(s["lh_notes"]) == TYPE_ARRAY and not (s["lh_notes"] as Array).is_empty()
			var sub_txt: String = "%s  ·  %s" % [str(s["culture"]), str(s["scale_tag"])]
			if has_lh or (not key_sig.is_empty() and key_sig != "C"):
				var meta_parts: Array[String] = []
				if not key_sig.is_empty():
					meta_parts.append("Key %s" % key_sig)
				if not time_sig.is_empty():
					meta_parts.append(time_sig)
				if has_lh:
					meta_parts.append("2-Hand")
				sub_txt = "%s  ·  %s" % [" · ".join(meta_parts), str(s["culture"])]
			_add_picker_card(
				sid,
				str(s["title"]),
				sub_txt,
				"Lv %d" % lv,
				col,
				st_str if stars > 0 else ""
			)
	elif _mode == "pop":
		var pop_inst := AppState.get_active_instrument()
		for raw_s in PopSongCatalog.SONGS:
			var s: Dictionary = raw_s
			var sid := str(s["id"])
			var p_stars := AppState.get_lesson_stars("pop_" + sid, pop_inst)
			var pst_str := ""
			for i in range(3):
				pst_str += "★" if i < p_stars else "☆"
			_add_picker_card(
				sid,
				str(s["title"]),
				"%s  ·  %d BPM" % [str(s["vibe"]), int(s["bpm"])],
				"POP",
				UITheme.RED,
				pst_str if p_stars > 0 else ""
			)
	elif _mode == "duet":
		for raw_s in DuetCatalog.SONGS:
			var s: Dictionary = raw_s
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
		for raw_wid in MusicTheory.WORLD_SCALE_ORDER:
			var wid: String = str(raw_wid)
			var ws: Dictionary = MusicTheory.WORLD_SCALES[wid]
			var ws_col: Color = ws["color"] as Color
			_add_picker_card(
				wid,
				str(ws["name"]),
				"%s  ·  %s" % [str(ws["culture"]), str(ws["formula"])],
				str(ws["culture"]).substr(0, 3).to_upper(),
				ws_col,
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
	btn.text = ""
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 68)
	if is_sel:
		UITheme.style_button(btn, badge_col.lerp(UITheme.BG_SURFACE, 0.88), badge_col, UITheme.TEXT_DARK, 14, 14)
	else:
		UITheme.style_outline_button(btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 14)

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

	# Compute exact safe text budget so titles & subtitles trim with clean ellipsis instead of clipping
	var cols := maxi(1, _cards_grid.columns)
	var card_w := _last_card_w if _last_card_w > 100.0 else 920.0
	var inner_grid_w := card_w - 36.0 - 16.0
	var col_w := (inner_grid_w - float(cols - 1) * 10.0) / float(cols)
	var right_reserve := 0.0
	if not right_txt.is_empty():
		right_reserve = 56.0
	elif is_sel:
		right_reserve = 74.0
	var avail_text_w := maxf(110.0, col_w - 20.0 - 54.0 - 10.0 - right_reserve - 8.0)

	var title_font := UITheme.get_display_font()
	var t_lbl := Label.new()
	t_lbl.text = _ellipsize(title, title_font, 15, avail_text_w)
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_override("font", title_font)
	t_lbl.add_theme_font_size_override("font_size", 15)
	t_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	tv.add_child(t_lbl)

	var sub_font := UITheme.get_body_font()
	var s_lbl := Label.new()
	s_lbl.text = _ellipsize(subtitle, sub_font, 11, avail_text_w)
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	s_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_override("font", sub_font)
	s_lbl.add_theme_font_size_override("font_size", 11)
	s_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	tv.add_child(s_lbl)

	if not right_txt.is_empty():
		var r_lbl := Label.new()
		r_lbl.text = right_txt
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		r_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_lbl.add_theme_font_override("font", UITheme.get_display_font())
		r_lbl.add_theme_font_size_override("font_size", 14)
		r_lbl.add_theme_color_override("font_color", UITheme.YELLOW_SHADOW)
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


static func _ellipsize(text: String, font: Font, font_size: int, max_width: float) -> String:
	if font == null or max_width <= 8.0 or text.is_empty():
		return text
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
		return text
	var ell := "…"
	var lo := 0
	var hi := text.length()
	while lo < hi:
		var mid := int((lo + hi + 1) / 2)
		var cand := text.substr(0, mid).strip_edges(false, true) + ell
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			lo = mid
		else:
			hi = mid - 1
	return text.substr(0, maxi(1, lo)).strip_edges(false, true) + ell
