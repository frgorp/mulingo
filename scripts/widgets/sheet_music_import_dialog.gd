class_name SheetMusicImportDialog
extends Control

# Responsive Full-Screen Modal Dialog for Importing Sheet Music:
#  1. Photo Scanner (OMR) — built-in offline OMR scanner (SheetMusicScanner) with note editor
#  2. MusicXML / MIDI File — offline .musicxml / .xml / .mxl / .mid / .midi parser (SheetFileImporter)
#     with live multi-hand SheetPageWidget preview, metadata pills, audio preview & Songbook save!

signal song_imported(song: Dictionary)
signal closed

var _active_tab: String = "omr" # "omr" or "file"

# --- Photo Scanner (OMR) state ---
var _clef: String = "treble"
var _key_sig: String = "C"
var _bpm: int = 96
var _notes: Array[Dictionary] = []
var _selected_note_idx: int = -1
var _last_image: Image

# --- MusicXML / MIDI File Importer state ---
var _imported_file_song: Dictionary = {}
var _file_rh_events: Array[Dictionary] = []
var _file_lh_events: Array[Dictionary] = []
var _file_preview_playing: bool = false
var _file_preview_beat: float = 0.0
var _file_preview_end_beat: float = 0.0
var _file_preview_rh_done: Dictionary = {}
var _file_preview_lh_done: Dictionary = {}

# --- Shared Dialog Chrome ---
var _card: PanelContainer
var _hdr_box: BoxContainer
var _tab_omr_btn: Button
var _tab_file_btn: Button

# --- OMR Pane Controls ---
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

# --- MusicXML / MIDI File Pane Controls ---
var _file_pane: VBoxContainer
var _file_actions: HFlowContainer
var _file_title_meta_row: BoxContainer
var _file_title_input: LineEdit
var _file_meta_flow: HFlowContainer
var _file_status_lbl: Label
var _file_page_preview: SheetPageWidget
var _file_foot_row: BoxContainer
var _file_preview_btn: Button
var _file_save_btn: Button
var _sheet_file_dialog: FileDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func open_dialog() -> void:
	_stop_file_preview()
	select_import_tab("omr")
	_update_responsive_layout()
	visible = true
	if _notes.is_empty():
		_load_sample_sheet()


func get_import_tab() -> String:
	return _active_tab


func select_import_tab(tab_id: String) -> void:
	_stop_file_preview()
	_active_tab = "file" if tab_id.strip_edges().to_lower() == "file" else "omr"
	var is_omr: bool = (_active_tab == "omr")
	if _split != null:
		_split.visible = is_omr
	if _foot_row != null:
		_foot_row.visible = is_omr
	if _file_pane != null:
		_file_pane.visible = not is_omr
	if _file_foot_row != null:
		_file_foot_row.visible = not is_omr

	_style_tab_buttons()

	if not is_omr and _imported_file_song.is_empty():
		load_sample_musicxml()
	_update_responsive_layout()


func load_sample_musicxml() -> void:
	_stop_file_preview()
	var res: Dictionary = SheetFileImporter.parse_musicxml_string(
		SheetFileImporter.build_sample_musicxml(),
		"Koriko Morning Waltz"
	)
	_apply_file_import_result(res, "Loaded Sample MusicXML (2-Hand Waltz) — edit title or Save & Play!")


func load_sample_midi() -> void:
	_stop_file_preview()
	var res: Dictionary = SheetFileImporter.parse_midi_bytes(
		SheetFileImporter.build_sample_midi_bytes(),
		"Meadow Breeze Etude"
	)
	_apply_file_import_result(res, "Loaded Sample MIDI (2-Hand Etude) — edit title or Save & Play!")


func import_sheet_file(path: String) -> void:
	_stop_file_preview()
	var res: Dictionary = SheetFileImporter.import_file(path)
	var fname: String = path.get_file()
	_apply_file_import_result(res, "Imported %s cleanly — ready to play in Songbook!" % fname)


func _close_dialog() -> void:
	_stop_file_preview()
	visible = false
	closed.emit()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.14, 0.12, 0.10, 0.52)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_close_dialog()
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
	root_v.add_theme_constant_override("separation", 8)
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
	tv.add_child(UITheme.make_heading("Import Sheet Music", 20, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Scan a sheet music photo (OMR) or open a MusicXML / MIDI file to play in your Songbook!", 13, UITheme.TEXT_MUTED))

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(72, 38)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UITheme.style_soft_button(close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	close_btn.pressed.connect(_close_dialog)
	_hdr_box.add_child(close_btn)

	# 2-Tab Segmented Switcher Tray: Photo Scanner (OMR) | MusicXML / MIDI File
	var tab_tray := PanelContainer.new()
	tab_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tray_sb := StyleBoxFlat.new()
	tray_sb.bg_color = Color("#EDE4D5")
	tray_sb.border_color = UITheme.BORDER_HAIRLINE
	tray_sb.set_border_width_all(1)
	tray_sb.set_corner_radius_all(14)
	tray_sb.anti_aliasing = true
	tray_sb.content_margin_left = 4
	tray_sb.content_margin_right = 4
	tray_sb.content_margin_top = 4
	tray_sb.content_margin_bottom = 4
	tab_tray.add_theme_stylebox_override("panel", tray_sb)
	root_v.add_child(tab_tray)

	var tab_hb := HBoxContainer.new()
	tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hb.add_theme_constant_override("separation", 6)
	tab_tray.add_child(tab_hb)

	_tab_omr_btn = Button.new()
	_tab_omr_btn.text = "Photo Scanner (OMR)"
	_tab_omr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_omr_btn.custom_minimum_size = Vector2(0, 38)
	_tab_omr_btn.pressed.connect(func(): select_import_tab("omr"))
	tab_hb.add_child(_tab_omr_btn)

	_tab_file_btn = Button.new()
	_tab_file_btn.text = "MusicXML / MIDI File"
	_tab_file_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_file_btn.custom_minimum_size = Vector2(0, 38)
	_tab_file_btn.pressed.connect(func(): select_import_tab("file"))
	tab_hb.add_child(_tab_file_btn)

	# Scrollable Responsive Body (hosts both OMR pane and MusicXML/MIDI pane)
	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root_v.add_child(body_scroll)

	var body_stack := VBoxContainer.new()
	body_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_stack.add_theme_constant_override("separation", 0)
	body_scroll.add_child(body_stack)

	_build_omr_pane(body_stack, root_v)
	_build_file_pane(body_stack, root_v)

	# Native FileDialog for picking sheet music photos (PNG/JPG/WEBP)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.title = "Select a Sheet Music Photo (PNG / JPG / WEBP)"
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Sheet Music Photos"])
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)

	# Native FileDialog for MusicXML / MXL / MIDI files
	_sheet_file_dialog = FileDialog.new()
	_sheet_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_sheet_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_sheet_file_dialog.title = "Select a MusicXML or MIDI File"
	_sheet_file_dialog.filters = PackedStringArray(["*.musicxml, *.xml, *.mxl, *.mid, *.midi ; MusicXML & MIDI Sheet Files"])
	_sheet_file_dialog.file_selected.connect(import_sheet_file)
	add_child(_sheet_file_dialog)

	_style_tab_buttons()


func _build_omr_pane(body_parent: Control, root_v: Control) -> void:
	_split = BoxContainer.new()
	_split.vertical = false
	_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation", 14)
	body_parent.add_child(_split)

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

	# Bottom Action Row (OMR)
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


func _build_file_pane(body_parent: Control, root_v: Control) -> void:
	_file_pane = VBoxContainer.new()
	_file_pane.visible = false
	_file_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_pane.add_theme_constant_override("separation", 7)
	body_parent.add_child(_file_pane)

	# Action row (wraps cleanly across Tablet, Desktop, and 412px Mobile!)
	_file_actions = HFlowContainer.new()
	_file_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_actions.add_theme_constant_override("h_separation", 8)
	_file_actions.add_theme_constant_override("v_separation", 6)
	_file_pane.add_child(_file_actions)

	var choose_file_btn := Button.new()
	choose_file_btn.text = "Choose .musicxml / .mxl / .mid..."
	choose_file_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(choose_file_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13, 12)
	choose_file_btn.pressed.connect(func(): _sheet_file_dialog.popup_centered_ratio(0.72))
	_file_actions.add_child(choose_file_btn)

	var sample_mxl_btn := Button.new()
	sample_mxl_btn.text = "Sample MusicXML (2-Hand Waltz)"
	sample_mxl_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(sample_mxl_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13, 12)
	sample_mxl_btn.pressed.connect(load_sample_musicxml)
	_file_actions.add_child(sample_mxl_btn)

	var sample_mid_btn := Button.new()
	sample_mid_btn.text = "Sample MIDI (2-Hand Etude)"
	sample_mid_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(sample_mid_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13, 12)
	sample_mid_btn.pressed.connect(load_sample_midi)
	_file_actions.add_child(sample_mid_btn)

	# Compact Title + Metadata Pills Row (side-by-side on wide screens, stacked cleanly on mobile)
	_file_title_meta_row = BoxContainer.new()
	_file_title_meta_row.vertical = false
	_file_title_meta_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_title_meta_row.add_theme_constant_override("separation", 8)
	_file_pane.add_child(_file_title_meta_row)

	_file_title_input = LineEdit.new()
	_file_title_input.placeholder_text = "Song Title..."
	_file_title_input.text = "Koriko Morning Waltz"
	_file_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_title_input.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_file_title_input.custom_minimum_size = Vector2(180, 36)
	_file_title_input.add_theme_font_override("font", UITheme.get_body_bold_font())
	_file_title_input.add_theme_font_size_override("font_size", 14)
	_file_title_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_file_title_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	var title_sb: StyleBoxFlat = UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 10, 1, 0)
	title_sb.content_margin_top = 6
	title_sb.content_margin_bottom = 6
	title_sb.content_margin_left = 12
	title_sb.content_margin_right = 12
	_file_title_input.add_theme_stylebox_override("normal", title_sb)
	_file_title_meta_row.add_child(_file_title_input)

	_file_meta_flow = HFlowContainer.new()
	_file_meta_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_meta_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_file_meta_flow.add_theme_constant_override("h_separation", 6)
	_file_meta_flow.add_theme_constant_override("v_separation", 5)
	_file_title_meta_row.add_child(_file_meta_flow)

	_file_status_lbl = UITheme.make_label("Open any .musicxml, .mxl, or .mid file — or try a built-in 2-hand sample!", 12, UITheme.TEXT_MUTED)
	_file_pane.add_child(_file_status_lbl)

	# Live Printed Page View Preview (Grand Staff with both RH & LH!)
	_file_page_preview = SheetPageWidget.new()
	_file_page_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_page_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_page_preview.set_instrument(MusicTheory.INSTRUMENT_PIANO)
	_file_page_preview.set_hand_mode("both")
	_file_page_preview.set_cue_stage(AppState.CUE_STAGE_GUIDED)
	_file_pane.add_child(_file_page_preview)

	# Bottom Action Row (MusicXML / MIDI File)
	_file_foot_row = BoxContainer.new()
	_file_foot_row.visible = false
	_file_foot_row.vertical = false
	_file_foot_row.add_theme_constant_override("separation", 8)
	root_v.add_child(_file_foot_row)

	_file_preview_btn = Button.new()
	_file_preview_btn.text = "▶ Preview Audio"
	_file_preview_btn.custom_minimum_size = Vector2(150, 44)
	UITheme.style_button(_file_preview_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_file_preview_btn.pressed.connect(_toggle_file_preview_audio)
	_file_foot_row.add_child(_file_preview_btn)

	_file_save_btn = Button.new()
	_file_save_btn.text = "Save & Play in Songbook →"
	_file_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_save_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_file_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_file_save_btn.pressed.connect(_on_save_file_song)
	_file_foot_row.add_child(_file_save_btn)


func _style_tab_buttons() -> void:
	if _tab_omr_btn == null or _tab_file_btn == null:
		return
	var is_omr: bool = (_active_tab == "omr")
	var vp_w: float = _effective_viewport_size().x
	var narrow: bool = vp_w < 520.0
	_tab_omr_btn.text = "Photo (OMR)" if narrow else "Photo Scanner (OMR)"
	_tab_file_btn.text = "MusicXML / MIDI" if narrow else "MusicXML / MIDI File"
	var fs: int = 13 if narrow else 14

	UITheme.style_segmented_button(_tab_omr_btn, is_omr, UITheme.PURPLE, fs)
	UITheme.style_segmented_button(_tab_file_btn, not is_omr, UITheme.TEAL, fs)

	if not is_omr:
		var sb1 := _tab_omr_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb1 != null:
			sb1.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			sb1.set_border_width_all(0)
	else:
		var sb2 := _tab_file_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb2 != null:
			sb2.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			sb2.set_border_width_all(0)


func _effective_viewport_size() -> Vector2:
	var vp: Vector2 = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)
	return vp


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp: Vector2 = _effective_viewport_size()
	var is_stacked: bool = vp.x < 760.0
	var is_narrow: bool = vp.x < 520.0
	var card_w: float = minf(maxf(280.0, vp.x - 24.0), 960.0)
	var max_h: float = 840.0 if is_stacked else 720.0
	var card_h: float = minf(maxf(380.0, vp.y - 24.0), max_h)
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
	if _file_title_meta_row != null:
		_file_title_meta_row.vertical = is_stacked
	if _file_foot_row != null:
		_file_foot_row.vertical = (vp.x < 360.0)
	if _file_preview_btn != null:
		_file_preview_btn.custom_minimum_size = Vector2(118 if is_narrow else 156, 44)
		if not _file_preview_playing:
			_file_preview_btn.text = "▶ Preview" if is_narrow else "▶ Preview Audio"
	if _file_save_btn != null:
		_file_save_btn.text = "Save & Play →" if is_narrow else "Save & Play in Songbook →"
	if _preview_tex != null:
		_preview_tex.custom_minimum_size = Vector2(0, 150 if is_stacked else 200)
	if _staff_preview != null:
		_staff_preview.custom_minimum_size = Vector2(0, 110 if is_stacked else 120)
	_style_tab_buttons()


# ==============================================================================
# MUSICXML / MIDI FILE IMPORTER LOGIC
# ==============================================================================

func _apply_file_import_result(res: Dictionary, success_msg: String) -> void:
	if not bool(res.get("ok", false)):
		_imported_file_song = {}
		_file_rh_events.clear()
		_file_lh_events.clear()
		if _file_status_lbl != null:
			_file_status_lbl.text = str(res.get("error", "Could not parse sheet music file."))
			_file_status_lbl.add_theme_color_override("font_color", UITheme.RED_SHADOW)
		if _file_save_btn != null:
			_file_save_btn.disabled = true
		if _file_preview_btn != null:
			_file_preview_btn.disabled = true
		_refresh_file_preview_ui()
		return

	_imported_file_song = res["song"]
	if _file_title_input != null:
		_file_title_input.text = str(_imported_file_song.get("title", "Imported Sheet Music"))
	if _file_status_lbl != null:
		_file_status_lbl.text = success_msg
		_file_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)

	_file_rh_events = _build_preview_events(_imported_file_song.get("notes", []), int(_imported_file_song.get("beats_per_bar", 4)))
	_file_lh_events = _build_preview_events(_imported_file_song.get("lh_notes", []), int(_imported_file_song.get("beats_per_bar", 4)))

	if _file_save_btn != null:
		_file_save_btn.disabled = _file_rh_events.is_empty()
	if _file_preview_btn != null:
		_file_preview_btn.disabled = _file_rh_events.is_empty()
	_refresh_file_preview_ui()


static func _build_preview_events(raw_list: Array, bpb: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var beat_cursor: float = 0.0
	var safe_bpb: int = maxi(2, bpb)
	for raw_item in raw_list:
		var n: Dictionary = raw_item
		var eb: float = float(n["beat"]) if n.has("beat") else beat_cursor
		var dur: float = float(n.get("beats", n.get("dur", 1.0)))
		var is_rest: bool = bool(n.get("is_rest", false)) or (int(n.get("midi", -1)) < 0 and not n.has("midis"))
		var bar_idx: int = int(floor(maxf(0.0, eb) / float(safe_bpb)))
		var entry: Dictionary = {
			"beat": eb,
			"beats": dur,
			"dur": dur,
			"midi": -1 if is_rest else int(n.get("midi", 60)),
			"is_rest": is_rest,
			"tied_to_next": false if is_rest else bool(n.get("tied_to_next", false)),
			"chord": str(n.get("chord", "")),
			"bar": bar_idx,
			"label": "Rest" if is_rest else MusicTheory.midi_to_full_name(int(n.get("midi", 60))),
			"hit": false,
			"missed": false,
		}
		if not is_rest and n.has("midis") and typeof(n["midis"]) == TYPE_ARRAY:
			var ms: Array[int] = []
			for rm in n["midis"]:
				var mv: int = int(rm)
				if mv >= 0:
					ms.append(mv)
			if not ms.is_empty():
				ms.sort()
				entry["midis"] = ms
				entry["midi"] = ms[0]
		out.append(entry)
		beat_cursor = eb + dur
	return out


func _count_pitched(ev_list: Array[Dictionary]) -> int:
	var c: int = 0
	for ev in ev_list:
		if not bool(ev.get("is_rest", false)) and int(ev.get("midi", -1)) >= 0:
			c += 1
	return c


func _refresh_file_preview_ui() -> void:
	if _file_meta_flow != null:
		for c in _file_meta_flow.get_children():
			c.queue_free()

	if _imported_file_song.is_empty():
		if _file_page_preview != null:
			_file_page_preview.events = []
			_file_page_preview.lh_events = []
			_file_page_preview.queue_redraw()
		return

	var key_sig: String = str(_imported_file_song.get("key_signature", "C"))
	var time_sig: String = str(_imported_file_song.get("time_signature", "4/4"))
	var bpb: int = maxi(2, int(_imported_file_song.get("beats_per_bar", 4)))
	var bpm_val: int = int(_imported_file_song.get("bpm", 96))
	var rh_cnt: int = _count_pitched(_file_rh_events)
	var lh_cnt: int = _count_pitched(_file_lh_events)

	if _file_meta_flow != null:
		_file_meta_flow.add_child(UITheme.make_pill("Key: %s" % key_sig, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12))
		_file_meta_flow.add_child(UITheme.make_pill("Time: %s" % time_sig, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 12))
		_file_meta_flow.add_child(UITheme.make_pill("%d BPM" % bpm_val, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12))
		_file_meta_flow.add_child(UITheme.make_pill("RH: %d notes" % rh_cnt, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 12))
		_file_meta_flow.add_child(UITheme.make_pill("LH: %d notes" % lh_cnt, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 12))

	if _file_page_preview != null:
		var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
		_file_page_preview.set_instrument(MusicTheory.INSTRUMENT_PIANO)
		_file_page_preview.key_signature = key_sig
		_file_page_preview.time_signature = time_sig
		_file_page_preview.beats_per_bar = bpb
		_file_page_preview.prefer_flats = bool(ks_info.get("prefer_flats", false))
		_file_page_preview.events = _file_rh_events
		_file_page_preview.lh_events = _file_lh_events
		_file_page_preview.active_idx = 0
		_file_page_preview.current_beat = 0.0
		_file_page_preview.is_running = _file_preview_playing
		_file_page_preview.set_hand_mode("both")
		_file_page_preview.set_cue_stage(AppState.CUE_STAGE_GUIDED)
		_file_page_preview.queue_redraw()


func _toggle_file_preview_audio() -> void:
	if _file_preview_playing:
		_stop_file_preview()
		return
	if _file_rh_events.is_empty():
		return
	var bpb: int = maxi(2, int(_imported_file_song.get("beats_per_bar", 4)))
	_file_preview_playing = true
	_file_preview_beat = 0.0
	_file_preview_end_beat = float(bpb * 4)
	_file_preview_rh_done.clear()
	_file_preview_lh_done.clear()
	if _file_preview_btn != null:
		var is_narrow: bool = _effective_viewport_size().x < 520.0
		_file_preview_btn.text = "■ Stop" if is_narrow else "■ Stop Preview"
		UITheme.style_button(_file_preview_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	if _file_page_preview != null:
		_file_page_preview.is_running = true
		_file_page_preview.current_beat = 0.0
	_fire_file_preview_notes(0.0)


func _stop_file_preview() -> void:
	if _file_preview_playing:
		AudioEngine.stop_all()
	_file_preview_playing = false
	if _file_preview_btn != null:
		var is_narrow: bool = _effective_viewport_size().x < 520.0
		_file_preview_btn.text = "▶ Preview" if is_narrow else "▶ Preview Audio"
		UITheme.style_button(_file_preview_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	if _file_page_preview != null:
		_file_page_preview.is_running = false
		_file_page_preview.current_beat = 0.0
		_file_page_preview.queue_redraw()


func _process(delta: float) -> void:
	if not _file_preview_playing or not visible:
		return
	var bpm_val: float = maxf(45.0, float(_imported_file_song.get("bpm", 96)))
	_file_preview_beat += delta * (bpm_val / 60.0)
	if _file_page_preview != null:
		_file_page_preview.current_beat = _file_preview_beat
	_fire_file_preview_notes(_file_preview_beat)
	if _file_preview_beat >= _file_preview_end_beat:
		_stop_file_preview()


func _fire_file_preview_notes(beat_now: float) -> void:
	var bpm_val: float = maxf(45.0, float(_imported_file_song.get("bpm", 96)))
	var sec_per_beat: float = 60.0 / bpm_val
	for i in range(_file_rh_events.size()):
		if _file_preview_rh_done.has(i):
			continue
		var ev: Dictionary = _file_rh_events[i]
		if float(ev.get("beat", 0.0)) <= beat_now + 0.02:
			_file_preview_rh_done[i] = true
			if not bool(ev.get("is_rest", false)):
				var d_sec: float = clampf(float(ev.get("dur", 1.0)) * sec_per_beat * 0.9, 0.16, 2.0)
				if ev.has("midis"):
					AudioEngine.play_chord(ev["midis"], d_sec, "piano", 0.01)
				else:
					AudioEngine.play_note(int(ev.get("midi", 60)), d_sec, "piano", 0.82)
	for j in range(_file_lh_events.size()):
		if _file_preview_lh_done.has(j):
			continue
		var lh_ev: Dictionary = _file_lh_events[j]
		if float(lh_ev.get("beat", 0.0)) <= beat_now + 0.02:
			_file_preview_lh_done[j] = true
			if not bool(lh_ev.get("is_rest", false)):
				var ld_sec: float = clampf(float(lh_ev.get("dur", 1.0)) * sec_per_beat * 0.9, 0.18, 2.2)
				if lh_ev.has("midis"):
					AudioEngine.play_chord(lh_ev["midis"], ld_sec, "piano", 0.012)
				else:
					AudioEngine.play_note(int(lh_ev.get("midi", 48)), ld_sec, "piano", 0.60)


func _on_save_file_song() -> void:
	if _imported_file_song.is_empty():
		return
	_stop_file_preview()
	var to_save: Dictionary = _imported_file_song.duplicate(true)
	if _file_title_input != null:
		var custom_title: String = _file_title_input.text.strip_edges()
		if not custom_title.is_empty():
			to_save["title"] = custom_title
	var saved: Dictionary = SheetFileImporter.save_to_songbook(to_save)
	AudioEngine.play_sfx_correct()
	visible = false
	song_imported.emit(saved)


# ==============================================================================
# PHOTO SCANNER (OMR) LOGIC
# ==============================================================================

func _open_file_picker() -> void:
	_file_dialog.popup_centered_ratio(0.72)


func _on_file_selected(path: String) -> void:
	var fname: String = path.get_file().get_basename().replace("_", " ").replace("-", " ")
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
	var res: Dictionary = SheetMusicScanner.scan_image(_last_image, _clef, _key_sig)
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
		var dur_tag: String = "2b" if float(n.get("beats", 1.0)) >= 1.5 else "1b"
		b.text = "%d. %s (%s)" % [i + 1, MusicTheory.midi_to_full_name(m), dur_tag]
		b.custom_minimum_size = Vector2(0, 34)
		var idx: int = i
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
	var nm: int = clampi(int(_notes[_selected_note_idx]["midi"]) + delta_semi, 36, 88)
	_notes[_selected_note_idx]["midi"] = nm
	AudioEngine.play_note(nm, 0.4, AppState.get_active_instrument())
	_refresh_notes_ui()


func _toggle_selected_dur() -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	var cur: float = float(_notes[_selected_note_idx].get("beats", 1.0))
	_notes[_selected_note_idx]["beats"] = 2.0 if cur < 1.5 else 1.0
	_refresh_notes_ui()


func _add_note() -> void:
	var base: int = 60 if _clef == "treble" else 48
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
	var tim: String = str(MusicTheory.INSTRUMENTS[AppState.get_active_instrument()]["timbre"])
	AudioEngine.play_melody(midis, 60.0 / float(_bpm) * 0.65, tim, 0.35)


func _on_save() -> void:
	if _notes.is_empty():
		return
	var saved: Dictionary = SheetMusicScanner.save_imported_song(_title_input.text, _notes, _bpm, _clef)
	AudioEngine.play_sfx_correct()
	visible = false
	song_imported.emit(saved)
