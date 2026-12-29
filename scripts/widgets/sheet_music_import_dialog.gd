class_name SheetMusicImportDialog
extends Control

# Responsive Full-Screen Modal Dialog for Importing Sheet Music Photos (Camera / Gallery / File Picker).
# Runs Mulingo's built-in offline OMR scanner (SheetMusicScanner), previews detected staves
# & noteheads, lets the user quickly nudge/edit/preview any scanned note, and saves right
# into the Global Songbook!

signal song_imported(song: Dictionary)
signal closed

var _clef: String = "treble"
var _key_sig: String = "C"
var _bpm: int = 96
var _notes: Array[Dictionary] = []
var _selected_note_idx: int = -1
var _last_image: Image

var _card: PanelContainer
var _hdr_box: BoxContainer
var _split: BoxContainer
var _btn_row: BoxContainer
var _opt_row: HFlowContainer
var _name_row: BoxContainer
var _foot_row: BoxContainer
var _notes_scroll: ScrollContainer

var _title_input: LineEdit
var _clef_opt: OptionButton
var _key_opt: OptionButton
var _bpm_lbl: Label
var _status_lbl: Label
var _preview_tex: TextureRect
var _staff_preview: StaffWidget
var _notes_flow: HFlowContainer
var _save_btn: Button
var _file_dialog: FileDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func open_dialog() -> void:
	_update_responsive_layout()
	visible = true
	if _notes.is_empty():
		_load_sample_sheet()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.14, 0.12, 0.10, 0.52)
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
	_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.PURPLE, 22, true))
	center.add_child(_card)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	_card.add_child(root_v)

	# Responsive Dialog Header
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_hdr_box)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	_hdr_box.add_child(tv)
	tv.add_child(UITheme.make_heading("Import Sheet Music Photo (OMR)", 20, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Photograph or pick sheet music — Mulingo scans the staff & lets you fine-tune notes!", 13, UITheme.TEXT_MUTED))

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(72, 38)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UITheme.style_soft_button(close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	_hdr_box.add_child(close_btn)

	# Scrollable Responsive Body (2-column on >= 760px, stacked cleanly on mobile < 760px)
	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root_v.add_child(body_scroll)

	_split = BoxContainer.new()
	_split.vertical = false
	_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation", 14)
	body_scroll.add_child(_split)

	# --- LEFT COLUMN: PHOTO PICKER & DETECTED OVERLAY ---
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	_split.add_child(left_v)

	_btn_row = BoxContainer.new()
	_btn_row.vertical = false
	_btn_row.add_theme_constant_override("separation", 8)
	left_v.add_child(_btn_row)

	var pick_btn := Button.new()
	pick_btn.text = "Choose Sheet Image..."
	pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_button(pick_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	pick_btn.pressed.connect(_open_file_picker)
	_btn_row.add_child(pick_btn)

	var sample_btn := Button.new()
	sample_btn.text = "Scan Sample Sheet"
	sample_btn.custom_minimum_size = Vector2(148, 42)
	UITheme.style_soft_button(sample_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13, 12)
	sample_btn.pressed.connect(_load_sample_sheet)
	_btn_row.add_child(sample_btn)

	# Scan Settings Row (Clef + Key Signature)
	_opt_row = HFlowContainer.new()
	_opt_row.add_theme_constant_override("h_separation", 8)
	_opt_row.add_theme_constant_override("v_separation", 6)
	left_v.add_child(_opt_row)

	var clef_hb := HBoxContainer.new()
	clef_hb.add_theme_constant_override("separation", 6)
	_opt_row.add_child(clef_hb)

	var cl_lbl := UITheme.make_label("Clef:", 13, UITheme.TEXT_MUTED)
	cl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clef_hb.add_child(cl_lbl)

	_clef_opt = OptionButton.new()
	_clef_opt.custom_minimum_size = Vector2(0, 36)
	_clef_opt.add_item("Treble Clef", 0)
	_clef_opt.add_item("Bass Clef", 1)
	UITheme.style_option_button(_clef_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	_clef_opt.item_selected.connect(func(idx: int):
		_clef = "bass" if idx == 1 else "treble"
		_rescan_current_image()
	)
	clef_hb.add_child(_clef_opt)

	var key_hb := HBoxContainer.new()
	key_hb.add_theme_constant_override("separation", 6)
	_opt_row.add_child(key_hb)

	var ks_lbl := UITheme.make_label("Key:", 13, UITheme.TEXT_MUTED)
	ks_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ks_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_hb.add_child(ks_lbl)

	_key_opt = OptionButton.new()
	_key_opt.custom_minimum_size = Vector2(0, 36)
	var key_order: Array[String] = ["C", "G", "D", "F", "Bb"]
	for i in range(key_order.size()):
		var k: String = key_order[i]
		_key_opt.add_item(str(SheetMusicScanner.KEY_SIGNATURES[k]["label"]), i)
	UITheme.style_option_button(_key_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	_key_opt.item_selected.connect(func(idx: int):
		_key_sig = key_order[clampi(idx, 0, key_order.size() - 1)]
		_rescan_current_image()
	)
	key_hb.add_child(_key_opt)

	# Scanned Photo Preview Panel
	var prev_card := PanelContainer.new()
	prev_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 14, 1, 0))
	left_v.add_child(prev_card)

	_preview_tex = TextureRect.new()
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex.custom_minimum_size = Vector2(0, 190)
	prev_card.add_child(_preview_tex)

	_status_lbl = UITheme.make_label("Tip: Photograph sheet music flat in bright light (green boxes = detected notes!).", 12, UITheme.TEXT_MUTED)
	left_v.add_child(_status_lbl)

	# --- RIGHT COLUMN: EDITABLE REVIEW & SAVE ---
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	_split.add_child(right_v)

	_name_row = BoxContainer.new()
	_name_row.vertical = false
	_name_row.add_theme_constant_override("separation", 8)
	right_v.add_child(_name_row)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Song Title (e.g., My Piano Recital)..."
	_title_input.text = "Scanned Melody"
	_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_input.custom_minimum_size = Vector2(0, 38)
	_title_input.add_theme_font_override("font", UITheme.get_body_font())
	_title_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_title_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_title_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 10, 1, 0))
	_name_row.add_child(_title_input)

	var bpm_hb := HBoxContainer.new()
	bpm_hb.add_theme_constant_override("separation", 6)
	_name_row.add_child(bpm_hb)

	var bpm_dn := Button.new()
	bpm_dn.text = "-"
	bpm_dn.custom_minimum_size = Vector2(36, 36)
	UITheme.style_soft_button(bpm_dn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 10)
	bpm_dn.pressed.connect(func(): _bpm = maxi(56, _bpm - 8); _bpm_lbl.text = "%d BPM" % _bpm)
	bpm_hb.add_child(bpm_dn)

	var bp := UITheme.make_pill("96 BPM", UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 12)
	bp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bpm_lbl = bp.get_child(0) as Label
	bpm_hb.add_child(bp)

	var bpm_up := Button.new()
	bpm_up.text = "+"
	bpm_up.custom_minimum_size = Vector2(36, 36)
	UITheme.style_soft_button(bpm_up, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 10)
	bpm_up.pressed.connect(func(): _bpm = mini(140, _bpm + 8); _bpm_lbl.text = "%d BPM" % _bpm)
	bpm_hb.add_child(bpm_up)

	_staff_preview = StaffWidget.new()
	_staff_preview.custom_minimum_size = Vector2(0, 120)
	_staff_preview.color_notes = true
	right_v.add_child(_staff_preview)

	# Quick Note Editor Toolbar
	var edit_row := HFlowContainer.new()
	edit_row.add_theme_constant_override("h_separation", 6)
	edit_row.add_theme_constant_override("v_separation", 6)
	right_v.add_child(edit_row)

	var up_btn := Button.new()
	up_btn.text = "▲ Note +1"
	up_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.style_soft_button(up_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12, 10)
	up_btn.pressed.connect(func(): _nudge_selected(1))
	edit_row.add_child(up_btn)

	var dn_btn := Button.new()
	dn_btn.text = "▼ Note -1"
	dn_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.style_soft_button(dn_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12, 10)
	dn_btn.pressed.connect(func(): _nudge_selected(-1))
	edit_row.add_child(dn_btn)

	var dur_btn := Button.new()
	dur_btn.text = "1b / 2b"
	dur_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.style_soft_button(dur_btn, Color("#FDF1E8"), UITheme.ORANGE_SHADOW, 12, 10)
	dur_btn.pressed.connect(_toggle_selected_dur)
	edit_row.add_child(dur_btn)

	var add_btn := Button.new()
	add_btn.text = "+ Add Note"
	add_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.style_soft_button(add_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 12, 10)
	add_btn.pressed.connect(_add_note)
	edit_row.add_child(add_btn)

	var del_btn := Button.new()
	del_btn.text = "Delete"
	del_btn.custom_minimum_size = Vector2(0, 34)
	UITheme.style_soft_button(del_btn, Color("#FCEEEA"), UITheme.RED_SHADOW, 12, 10)
	del_btn.pressed.connect(_delete_selected)
	edit_row.add_child(del_btn)

	# Scrollable Detected Note Chips
	_notes_scroll = ScrollContainer.new()
	_notes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notes_scroll.custom_minimum_size = Vector2(0, 96)
	_notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(_notes_scroll)

	_notes_flow = HFlowContainer.new()
	_notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_flow.add_theme_constant_override("h_separation", 6)
	_notes_flow.add_theme_constant_override("v_separation", 6)
	_notes_scroll.add_child(_notes_flow)

	# Bottom Action Row
	_foot_row = BoxContainer.new()
	_foot_row.vertical = false
	_foot_row.add_theme_constant_override("separation", 10)
	root_v.add_child(_foot_row)

	var listen_btn := Button.new()
	listen_btn.text = "▶ Hear Scanned Song"
	listen_btn.custom_minimum_size = Vector2(180, 44)
	UITheme.style_button(listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	listen_btn.pressed.connect(_preview_audio)
	_foot_row.add_child(listen_btn)

	_save_btn = Button.new()
	_save_btn.text = "SAVE & PLAY IN SONGBOOK!"
	_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_save_btn.pressed.connect(_on_save)
	_foot_row.add_child(_save_btn)

	# Native FileDialog for picking sheet music photos (PNG/JPG/WEBP)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.title = "Select a Sheet Music Photo (PNG / JPG / WEBP)"
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Sheet Music Photos"])
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)

	var is_stacked := vp.x < 760.0
	var is_narrow := vp.x < 520.0
	var card_w := minf(maxf(280.0, vp.x - 24.0), 960.0)
	var max_h := 780.0 if is_stacked else 620.0
	var card_h := minf(maxf(380.0, vp.y - 24.0), max_h)
	_card.custom_minimum_size = Vector2(card_w, card_h)

	if _hdr_box != null:
		_hdr_box.vertical = (vp.x < 340.0)
	if _split != null:
		_split.vertical = is_stacked
	if _btn_row != null:
		_btn_row.vertical = is_narrow
	if _name_row != null:
		_name_row.vertical = is_narrow
	if _foot_row != null:
		_foot_row.vertical = is_narrow
	if _preview_tex != null:
		_preview_tex.custom_minimum_size = Vector2(0, 150 if is_stacked else 200)
	if _staff_preview != null:
		_staff_preview.custom_minimum_size = Vector2(0, 110 if is_stacked else 120)


func _open_file_picker() -> void:
	_file_dialog.popup_centered_ratio(0.72)


func _on_file_selected(path: String) -> void:
	var fname := path.get_file().get_basename().replace("_", " ").replace("-", " ")
	if not fname.is_empty():
		_title_input.text = fname.capitalize()
	var img := Image.new()
	if img.load(path) == OK and not img.is_empty():
		_last_image = img
		_rescan_current_image()
	else:
		_status_lbl.text = "Could not open image file — try PNG, JPG, or WEBP."


func _load_sample_sheet() -> void:
	_title_input.text = "Scanned Ode to Joy"
	_last_image = SheetMusicScanner.generate_sample_sheet_image([64, 64, 65, 67, 67, 65, 64, 62, 60, 60, 62, 64], _clef)
	_rescan_current_image()


func _rescan_current_image() -> void:
	if _last_image == null:
		return
	var res := SheetMusicScanner.scan_image(_last_image, _clef, _key_sig)
	var ov: Image = res.get("overlay_image", _last_image)
	if ov != null:
		_preview_tex.texture = ImageTexture.create_from_image(ov)
	_notes.clear()
	for n in res.get("notes", []):
		_notes.append(n)
	_selected_note_idx = 0 if not _notes.is_empty() else -1
	if bool(res["ok"]):
		_status_lbl.text = "Detected %d staff(s) & %d notes! Tap any note to fine-tune, then Save & Play!" % [int(res["staves_found"]), _notes.size()]
	else:
		_status_lbl.text = str(res["error"])
	_refresh_notes_ui()


func _refresh_notes_ui() -> void:
	var midis: Array[int] = []
	for n in _notes:
		midis.append(int(n["midi"]))
	_staff_preview.show_notes(midis.slice(0, mini(14, midis.size())), _clef)

	for c in _notes_flow.get_children():
		c.queue_free()

	for i in range(_notes.size()):
		var n: Dictionary = _notes[i]
		var m: int = int(n["midi"])
		var b: Button = Button.new()
		var dur_tag := "2b" if float(n.get("beats", 1.0)) >= 1.5 else "1b"
		b.text = "%d. %s (%s)" % [i + 1, MusicTheory.midi_to_full_name(m), dur_tag]
		b.custom_minimum_size = Vector2(0, 34)
		var idx := i
		UITheme.style_segmented_button(b, i == _selected_note_idx, UITheme.PURPLE, 12)
		b.pressed.connect(func():
			_selected_note_idx = idx
			AudioEngine.play_note(int(_notes[idx]["midi"]), 0.45, AppState.get_active_instrument())
			_refresh_notes_ui()
		)
		_notes_flow.add_child(b)

	_save_btn.disabled = _notes.is_empty()


func _nudge_selected(delta_semi: int) -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	var nm := clampi(int(_notes[_selected_note_idx]["midi"]) + delta_semi, 36, 88)
	_notes[_selected_note_idx]["midi"] = nm
	AudioEngine.play_note(nm, 0.4, AppState.get_active_instrument())
	_refresh_notes_ui()


func _toggle_selected_dur() -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	var cur := float(_notes[_selected_note_idx].get("beats", 1.0))
	_notes[_selected_note_idx]["beats"] = 2.0 if cur < 1.5 else 1.0
	_refresh_notes_ui()


func _add_note() -> void:
	var base := 60 if _clef == "treble" else 48
	if not _notes.is_empty():
		base = int(_notes[_notes.size() - 1]["midi"])
	_notes.append({"midi": base, "beats": 1.0, "chord": "C"})
	_selected_note_idx = _notes.size() - 1
	AudioEngine.play_note(base, 0.4, AppState.get_active_instrument())
	_refresh_notes_ui()


func _delete_selected() -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	_notes.remove_at(_selected_note_idx)
	_selected_note_idx = mini(_selected_note_idx, _notes.size() - 1)
	_refresh_notes_ui()


func _preview_audio() -> void:
	var midis: Array[int] = []
	for n in _notes:
		midis.append(int(n["midi"]))
	var tim := str(MusicTheory.INSTRUMENTS[AppState.get_active_instrument()]["timbre"])
	AudioEngine.play_melody(midis, 60.0 / float(_bpm) * 0.65, tim, 0.35)


func _on_save() -> void:
	if _notes.is_empty():
		return
	var saved := SheetMusicScanner.save_imported_song(_title_input.text, _notes, _bpm, _clef)
	AudioEngine.play_sfx_correct()
	visible = false
	song_imported.emit(saved)
