class_name SheetMusicImportDialog
extends Control

# Full-screen Modal Dialog for Importing Sheet Music Photos (Camera / Gallery / File Picker)!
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


func open_dialog() -> void:
	visible = true
	if _notes.is_empty():
		_load_sample_sheet()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.12, 0.10, 0.16, 0.52)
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
	card.custom_minimum_size = Vector2(1020, 620)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.PURPLE, 22, 3, 6))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	# Dialog Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	hdr.add_child(tv)
	tv.add_child(UITheme.make_label("Import Sheet Music Photo (Built-In OMR Scanner)", 21, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Take a photo of sheet music or pick an image — Mulingo scans the staff & lets you fine-tune notes before playing!", 13, UITheme.TEXT_MUTED))

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_outline_button(close_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 14)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# 2-Column Tablet Body: Left = Photo Capture & OMR Overlay, Right = Editable Staff & Notes!
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_v.add_child(split)

	# --- LEFT COLUMN: PHOTO PICKER & DETECTED OVERLAY ---
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	split.add_child(left_v)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	left_v.add_child(btn_row)

	var pick_btn := Button.new()
	pick_btn.text = "Take Photo / Choose Sheet Image..."
	pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_button(pick_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	pick_btn.pressed.connect(_open_file_picker)
	btn_row.add_child(pick_btn)

	var sample_btn := Button.new()
	sample_btn.text = "Scan Sample Sheet"
	sample_btn.custom_minimum_size = Vector2(160, 42)
	UITheme.style_outline_button(sample_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, 13)
	sample_btn.pressed.connect(_load_sample_sheet)
	btn_row.add_child(sample_btn)

	# Scan Settings Row (Clef + Key Signature)
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 8)
	left_v.add_child(opt_row)

	var cl_lbl := UITheme.make_label("Clef:", 13, UITheme.TEXT_MUTED)
	cl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opt_row.add_child(cl_lbl)

	_clef_opt = OptionButton.new()
	_clef_opt.add_item("Treble Clef", 0)
	_clef_opt.add_item("Bass Clef", 1)
	UITheme.style_option_button(_clef_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	_clef_opt.item_selected.connect(func(idx: int):
		_clef = "bass" if idx == 1 else "treble"
		_rescan_current_image()
	)
	opt_row.add_child(_clef_opt)

	var ks_lbl := UITheme.make_label("Key:", 13, UITheme.TEXT_MUTED)
	ks_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ks_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opt_row.add_child(ks_lbl)

	_key_opt = OptionButton.new()
	_key_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var key_order := ["C", "G", "D", "F", "Bb"]
	for i in range(key_order.size()):
		var k: String = key_order[i]
		_key_opt.add_item(str(SheetMusicScanner.KEY_SIGNATURES[k]["label"]), i)
	UITheme.style_option_button(_key_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	_key_opt.item_selected.connect(func(idx: int):
		_key_sig = key_order[clampi(idx, 0, key_order.size() - 1)]
		_rescan_current_image()
	)
	opt_row.add_child(_key_opt)

	# Scanned Photo Preview Panel
	var prev_card := PanelContainer.new()
	prev_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#F6EFE2"), UITheme.BORDER_SOFT, 14, 2, 0))
	left_v.add_child(prev_card)

	_preview_tex = TextureRect.new()
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex.custom_minimum_size = Vector2(360, 220)
	prev_card.add_child(_preview_tex)

	_status_lbl = UITheme.make_label("Tip: Photograph sheet music flat in bright light (green boxes = detected notes!).", 12, UITheme.TEXT_MUTED)
	left_v.add_child(_status_lbl)

	# --- RIGHT COLUMN: EDITABLE REVIEW & SAVE ---
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	split.add_child(right_v)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	right_v.add_child(name_row)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Song Title (e.g., My Piano Recital Piece)..."
	_title_input.text = "Scanned Melody"
	_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_input.custom_minimum_size = Vector2(0, 38)
	_title_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_title_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	_title_input.add_theme_stylebox_override("normal", UITheme.make_panel_style(Color("#FBF6EB"), UITheme.BORDER_SOFT, 10, 2, 0))
	name_row.add_child(_title_input)

	var bpm_dn := Button.new()
	bpm_dn.text = "-"
	UITheme.style_outline_button(bpm_dn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	bpm_dn.pressed.connect(func(): _bpm = maxi(56, _bpm - 8); _bpm_lbl.text = "%d BPM" % _bpm)
	name_row.add_child(bpm_dn)

	var bp := UITheme.make_pill("96 BPM", Color("#EDE4D2"), UITheme.TEXT_DARK, 12)
	_bpm_lbl = bp.get_child(0) as Label
	name_row.add_child(bp)

	var bpm_up := Button.new()
	bpm_up.text = "+"
	UITheme.style_outline_button(bpm_up, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 13)
	bpm_up.pressed.connect(func(): _bpm = mini(140, _bpm + 8); _bpm_lbl.text = "%d BPM" % _bpm)
	name_row.add_child(bpm_up)

	_staff_preview = StaffWidget.new()
	_staff_preview.custom_minimum_size = Vector2(360, 125)
	_staff_preview.color_notes = true
	right_v.add_child(_staff_preview)

	# Quick Note Editor Toolbar
	var edit_row := HFlowContainer.new()
	edit_row.add_theme_constant_override("h_separation", 6)
	edit_row.add_theme_constant_override("v_separation", 6)
	right_v.add_child(edit_row)

	var up_btn := Button.new()
	up_btn.text = "▲ Note +1"
	UITheme.style_outline_button(up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 12)
	up_btn.pressed.connect(func(): _nudge_selected(1))
	edit_row.add_child(up_btn)

	var dn_btn := Button.new()
	dn_btn.text = "▼ Note -1"
	UITheme.style_outline_button(dn_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 12)
	dn_btn.pressed.connect(func(): _nudge_selected(-1))
	edit_row.add_child(dn_btn)

	var dur_btn := Button.new()
	dur_btn.text = "1b / 2b Beat"
	UITheme.style_outline_button(dur_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, 12)
	dur_btn.pressed.connect(_toggle_selected_dur)
	edit_row.add_child(dur_btn)

	var add_btn := Button.new()
	add_btn.text = "+ Add Note"
	UITheme.style_outline_button(add_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, 12)
	add_btn.pressed.connect(_add_note)
	edit_row.add_child(add_btn)

	var del_btn := Button.new()
	del_btn.text = "Delete"
	UITheme.style_outline_button(del_btn, UITheme.RED, UITheme.RED, 12)
	del_btn.pressed.connect(_delete_selected)
	edit_row.add_child(del_btn)

	# Scrollable Detected Note Chips
	var n_scroll := ScrollContainer.new()
	n_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(n_scroll)

	_notes_flow = HFlowContainer.new()
	_notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_flow.add_theme_constant_override("h_separation", 6)
	_notes_flow.add_theme_constant_override("v_separation", 6)
	n_scroll.add_child(_notes_flow)

	# Bottom Action Row
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	right_v.add_child(foot)

	var listen_btn := Button.new()
	listen_btn.text = "▶ Hear Scanned Song"
	listen_btn.custom_minimum_size = Vector2(185, 44)
	UITheme.style_button(listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	listen_btn.pressed.connect(_preview_audio)
	foot.add_child(listen_btn)

	_save_btn = Button.new()
	_save_btn.text = "SAVE & PLAY IN SONGBOOK!"
	_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	_save_btn.pressed.connect(_on_save)
	foot.add_child(_save_btn)

	# Native FileDialog for picking sheet music photos (PNG/JPG/WEBP)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.title = "Select a Sheet Music Photo (PNG / JPG / WEBP)"
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Sheet Music Photos"])
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)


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
		_status_lbl.text = "Detected %d staff(s) & %d notes! Tap any note on the right to fine-tune, or click Save & Play!" % [int(res["staves_found"]), _notes.size()]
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
		var idx := i
		if i == _selected_note_idx:
			UITheme.style_button(b, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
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
