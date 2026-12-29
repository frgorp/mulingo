class_name SheetMusicImportDialog
extends Control

# Responsive Full-Screen Modal Dialog for Importing Sheet Music:
#  1. Photo Scanner (OMR) — built-in offline OMR scanner (SheetMusicScanner) with note editor
#  2. MusicXML / MIDI File — offline .musicxml / .xml / .mxl / .mid / .midi parser (SheetFileImporter)
#     with live multi-hand SheetPageWidget preview, metadata pills, audio preview & Songbook save!
#  3. Record Melody (Mic) — 100% offline mic & MIDI melody recorder (MelodyTranscriber)
#     with live rising/falling voice contour, count-in metronome, auto key/rhythm/chord engraving & Songbook save!

signal song_imported(song: Dictionary)
signal closed

const REC_IDLE := 0
const REC_COUNT_IN := 1
const REC_RECORDING := 2
const REC_MAX_SECONDS := 60.0
const REC_BPM_OPTIONS := [72, 96, 112, 128]
const REC_TS_OPTIONS := ["4/4", "3/4"]
const SMALL_MOBILE_BREAKPOINT := 560.0

var _active_tab: String = "photo" # "photo", "file", or "record"

# --- Photo Scanner (OMR) state ---
var _clef: String = "treble"
var _key_sig: String = "C"
var _bpm: int = 96
var _notes: Array[Dictionary] = []
var _omr_lh_notes: Array[Dictionary] = []
var _omr_time_sig: String = "4/4"
var _omr_source_ai: bool = false
var _ai_scanning: bool = false
var _ai_scan_gen: int = 0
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

# --- Record Melody (Mic / MIDI) state ---
var _rec_state: int = REC_IDLE
var _rec_bpm: int = 96
var _rec_time_sig: String = "4/4"
var _rec_beats_per_bar: int = 4
var _rec_quantize_step: float = 0.5
var _rec_metronome_on: bool = true
var _rec_count_in_elapsed: float = 0.0
var _rec_count_in_total: int = 4
var _rec_count_in_last_tick: int = -1
var _rec_elapsed: float = 0.0
var _rec_last_beat_tick: int = -1
var _rec_ui_accum: float = 0.0
var _rec_midi_note: int = -1
var _rec_midi_vel: float = 0.85
var _rec_midi_last_pitch: int = -1
var _rec_midi_sample_accum: float = 0.0
var _recorded_frames: Array[Dictionary] = []
var _recorded_song: Dictionary = {}
var _rec_rh_events: Array[Dictionary] = []
var _rec_octave_shift: int = 0
var _rec_preview_playing: bool = false
var _rec_preview_beat: float = 0.0
var _rec_preview_end_beat: float = 0.0
var _rec_preview_done: Dictionary = {}

# --- Shared Dialog Chrome ---
var _card: PanelContainer
var _hdr_box: BoxContainer
var _title_lbl: Label
var _sub_lbl: Label
var _close_btn: Button
var _tab_hb: HBoxContainer
var _tab_omr_btn: Button
var _tab_file_btn: Button
var _tab_record_btn: Button

# --- OMR Pane Controls ---
var _split: BoxContainer
var _btn_row: HFlowContainer
var _pick_btn: Button
var _sample_btn: Button
var _ai_scan_btn: Button
var _opt_row: HFlowContainer
var _clef_hb: HBoxContainer
var _key_hb: HBoxContainer
var _name_row: BoxContainer
var _bpm_dn_btn: Button
var _bpm_up_btn: Button
var _edit_btns: Array[Button] = []
var _foot_row: BoxContainer
var _listen_btn: Button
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
var _choose_file_btn: Button
var _sample_mxl_btn: Button
var _sample_mid_btn: Button
var _file_title_meta_row: BoxContainer
var _file_title_input: LineEdit
var _file_meta_flow: HFlowContainer
var _file_status_lbl: Label
var _file_page_preview: SheetPageWidget
var _file_foot_row: BoxContainer
var _file_preview_btn: Button
var _file_save_btn: Button
var _sheet_file_dialog: FileDialog

# --- Record Melody Pane Controls ---
var _record_pane: VBoxContainer
var _rec_controls_flow: HFlowContainer
var _rec_title_input: LineEdit
var _rec_bpm_opt: OptionButton
var _rec_ts_opt: OptionButton
var _rec_quant_btn: Button
var _rec_metro_btn: Button
var _rec_actions_flow: HFlowContainer
var _rec_record_btn: Button
var _rec_sample_btn: Button
var _rec_status_pill: PanelContainer
var _rec_status_pill_lbl: Label
var _rec_pitch_lane: VocalPitchLaneWidget
var _rec_status_lbl: Label
var _rec_page_preview: SheetPageWidget
var _rec_foot_row: BoxContainer
var _rec_foot_tools: HBoxContainer
var _rec_hear_btn: Button
var _rec_oct_down_btn: Button
var _rec_oct_up_btn: Button
var _rec_save_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	if not MicPitchEngine.pitch_updated.is_connected(_on_rec_mic_pitch):
		MicPitchEngine.pitch_updated.connect(_on_rec_mic_pitch)
	if not MidiInputEngine.note_on.is_connected(_on_rec_midi_note_on):
		MidiInputEngine.note_on.connect(_on_rec_midi_note_on)
	if not MidiInputEngine.note_off.is_connected(_on_rec_midi_note_off):
		MidiInputEngine.note_off.connect(_on_rec_midi_note_off)
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func _exit_tree() -> void:
	_cancel_recording()
	_stop_file_preview()
	_stop_rec_preview()
	if MicPitchEngine.pitch_updated.is_connected(_on_rec_mic_pitch):
		MicPitchEngine.pitch_updated.disconnect(_on_rec_mic_pitch)
	if MidiInputEngine.note_on.is_connected(_on_rec_midi_note_on):
		MidiInputEngine.note_on.disconnect(_on_rec_midi_note_on)
	if MidiInputEngine.note_off.is_connected(_on_rec_midi_note_off):
		MidiInputEngine.note_off.disconnect(_on_rec_midi_note_off)


func open_dialog(initial_tab: String = "photo") -> void:
	_cancel_recording()
	_stop_file_preview()
	_stop_rec_preview()
	select_import_tab(initial_tab)
	_update_responsive_layout()
	visible = true
	if _active_tab == "photo" and _notes.is_empty():
		_load_sample_sheet()


func get_import_tab() -> String:
	return _active_tab


func select_import_tab(tab_id: String) -> void:
	_cancel_recording()
	_stop_file_preview()
	_stop_rec_preview()

	var clean: String = tab_id.strip_edges().to_lower()
	if clean == "file":
		_active_tab = "file"
	elif clean == "record" or clean == "mic":
		_active_tab = "record"
	else:
		# Accepts "photo" and legacy "omr"
		_active_tab = "photo"

	var is_photo: bool = (_active_tab == "photo")
	var is_file: bool = (_active_tab == "file")
	var is_record: bool = (_active_tab == "record")

	if _split != null:
		_split.visible = is_photo
	if _foot_row != null:
		_foot_row.visible = is_photo
	if _file_pane != null:
		_file_pane.visible = is_file
	if _file_foot_row != null:
		_file_foot_row.visible = is_file
	if _record_pane != null:
		_record_pane.visible = is_record
	if _rec_foot_row != null:
		_rec_foot_row.visible = is_record

	_style_tab_buttons()

	if is_photo and _notes.is_empty():
		_load_sample_sheet()
	elif is_file and _imported_file_song.is_empty():
		load_sample_musicxml()
	_update_responsive_layout()


func get_recorded_song() -> Dictionary:
	return _recorded_song


func is_recording_melody() -> bool:
	return _rec_state != REC_IDLE


func start_melody_recording() -> void:
	if _rec_state != REC_IDLE:
		return
	_start_recording_session()


func stop_melody_recording() -> void:
	if _rec_state == REC_IDLE:
		return
	_stop_recording_and_transcribe()


func load_sample_hum() -> void:
	_cancel_recording()
	_stop_rec_preview()
	_rec_octave_shift = 0
	if _rec_title_input != null and (_rec_title_input.text.strip_edges().is_empty() or _rec_title_input.text.strip_edges() == "My Recorded Melody"):
		_rec_title_input.text = "Sunny Hummed Tune"
	var sample_frames: Array[Dictionary] = MelodyTranscriber.build_sample_recording_frames(float(_rec_bpm))
	_recorded_frames = sample_frames

	# Populate the live voice contour lane with the sample melody contour so users see the pitch ribbon!
	if _rec_pitch_lane != null:
		_rec_pitch_lane.configure_targets([67], 0.65, true)
		var start_idx: int = maxi(0, sample_frames.size() - 84)
		for i in range(start_idx, sample_frames.size()):
			var fr: Dictionary = sample_frames[i]
			var det: bool = bool(fr["detected"])
			var mf: float = float(fr["midi_float"])
			var info: Dictionary = {
				"detected": det,
				"midi_float": mf,
				"rms": float(fr["rms"]),
				"full_name": MusicTheory.midi_to_full_name(int(round(mf))) if det else "",
				"cents": (mf - round(mf)) * 100.0 if det else 0.0,
			}
			_rec_pitch_lane.feed_pitch(info, 0.05)

	_transcribe_recorded_frames("Loaded sample hum! Hear it, adjust octave or grid, then Save & Learn!")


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
	_ai_scan_gen += 1
	_ai_scanning = false
	if _ai_scan_btn != null:
		_ai_scan_btn.disabled = false
		_ai_scan_btn.text = "✨ AI Scan (Gemini)"
	_cancel_recording()
	_stop_file_preview()
	_stop_rec_preview()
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
	_title_lbl = UITheme.make_heading("Import Sheet Music", 21, UITheme.TEXT_DARK)
	tv.add_child(_title_lbl)
	_sub_lbl = UITheme.make_label("Scan a photo, open a MusicXML / MIDI file, or record a melody to generate playable sheet music!", 13, UITheme.TEXT_MUTED)
	tv.add_child(_sub_lbl)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.custom_minimum_size = Vector2(78, 42)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UITheme.style_soft_button(_close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14, 12)
	_close_btn.pressed.connect(_close_dialog)
	_hdr_box.add_child(_close_btn)

	# 3-Tab Segmented Switcher Tray: Photo Scanner (OMR) | MusicXML / MIDI File | Record Melody (Mic)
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

	_tab_hb = HBoxContainer.new()
	_tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_hb.add_theme_constant_override("separation", 6)
	tab_tray.add_child(_tab_hb)

	_tab_omr_btn = Button.new()
	_tab_omr_btn.text = "Photo Scanner (OMR)"
	_tab_omr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_omr_btn.custom_minimum_size = Vector2(0, 38)
	_tab_omr_btn.clip_text = true
	_tab_omr_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tab_omr_btn.pressed.connect(func(): select_import_tab("photo"))
	_tab_hb.add_child(_tab_omr_btn)

	_tab_file_btn = Button.new()
	_tab_file_btn.text = "MusicXML / MIDI File"
	_tab_file_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_file_btn.custom_minimum_size = Vector2(0, 38)
	_tab_file_btn.clip_text = true
	_tab_file_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tab_file_btn.pressed.connect(func(): select_import_tab("file"))
	_tab_hb.add_child(_tab_file_btn)

	_tab_record_btn = Button.new()
	_tab_record_btn.text = "Record Melody (Mic)"
	_tab_record_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_record_btn.custom_minimum_size = Vector2(0, 38)
	_tab_record_btn.clip_text = true
	_tab_record_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tab_record_btn.pressed.connect(func(): select_import_tab("record"))
	_tab_hb.add_child(_tab_record_btn)

	# Scrollable Responsive Body (hosts Photo OMR, MusicXML/MIDI, and Record Melody panes)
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
	_build_record_pane(body_stack, root_v)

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

	_btn_row = HFlowContainer.new()
	_btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_row.add_theme_constant_override("h_separation", 8)
	_btn_row.add_theme_constant_override("v_separation", 6)
	left_v.add_child(_btn_row)

	_pick_btn = Button.new()
	_pick_btn.text = "Choose Sheet Image..."
	_pick_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_pick_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13, 12)
	_pick_btn.pressed.connect(_open_file_picker)
	_btn_row.add_child(_pick_btn)

	_sample_btn = Button.new()
	_sample_btn.text = "Scan Sample Sheet"
	_sample_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_sample_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13, 12)
	_sample_btn.pressed.connect(_load_sample_sheet)
	_btn_row.add_child(_sample_btn)

	_ai_scan_btn = Button.new()
	_ai_scan_btn.text = "✨ AI Scan (Gemini)"
	_ai_scan_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_ai_scan_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13, 12)
	_ai_scan_btn.pressed.connect(_on_ai_scan_pressed)
	_btn_row.add_child(_ai_scan_btn)

	# Scan Settings Row (Clef + Key Signature)
	_opt_row = HFlowContainer.new()
	_opt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_row.add_theme_constant_override("h_separation", 8)
	_opt_row.add_theme_constant_override("v_separation", 6)
	left_v.add_child(_opt_row)

	_clef_hb = HBoxContainer.new()
	_clef_hb.add_theme_constant_override("separation", 6)
	_opt_row.add_child(_clef_hb)

	var cl_lbl := UITheme.make_label("Clef:", 14, UITheme.TEXT_MUTED)
	cl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clef_hb.add_child(cl_lbl)

	_clef_opt = OptionButton.new()
	_clef_opt.custom_minimum_size = Vector2(138, 40)
	_clef_opt.add_item("Treble Clef", 0)
	_clef_opt.add_item("Bass Clef", 1)
	UITheme.style_option_button(_clef_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_clef_opt.item_selected.connect(func(idx: int):
		_clef = "bass" if idx == 1 else "treble"
		_rescan_current_image()
	)
	_clef_hb.add_child(_clef_opt)

	_key_hb = HBoxContainer.new()
	_key_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_hb.add_theme_constant_override("separation", 6)
	_opt_row.add_child(_key_hb)

	var ks_lbl := UITheme.make_label("Key:", 14, UITheme.TEXT_MUTED)
	ks_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ks_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_key_hb.add_child(ks_lbl)

	_key_opt = OptionButton.new()
	_key_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_opt.custom_minimum_size = Vector2(210, 40)
	_key_opt.clip_text = true
	_key_opt.fit_to_longest_item = false
	var key_order: Array[String] = ["C", "G", "D", "F", "Bb"]
	for i in range(key_order.size()):
		var k: String = key_order[i]
		_key_opt.add_item(str(SheetMusicScanner.KEY_SIGNATURES[k]["label"]), i)
	UITheme.style_option_button(_key_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_key_opt.item_selected.connect(func(idx: int):
		_key_sig = key_order[clampi(idx, 0, key_order.size() - 1)]
		_rescan_current_image()
	)
	_key_hb.add_child(_key_opt)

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

	_bpm_dn_btn = Button.new()
	_bpm_dn_btn.text = "-"
	_bpm_dn_btn.custom_minimum_size = Vector2(40, 40)
	UITheme.style_soft_button(_bpm_dn_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 16, 10)
	_bpm_dn_btn.pressed.connect(func(): _bpm = maxi(56, _bpm - 8); _bpm_lbl.text = "%d BPM" % _bpm)
	bpm_hb.add_child(_bpm_dn_btn)

	var bp := UITheme.make_pill("96 BPM", UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	bp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bpm_lbl = bp.get_child(0) as Label
	bpm_hb.add_child(bp)

	_bpm_up_btn = Button.new()
	_bpm_up_btn.text = "+"
	_bpm_up_btn.custom_minimum_size = Vector2(40, 40)
	UITheme.style_soft_button(_bpm_up_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 16, 10)
	_bpm_up_btn.pressed.connect(func(): _bpm = mini(140, _bpm + 8); _bpm_lbl.text = "%d BPM" % _bpm)
	bpm_hb.add_child(_bpm_up_btn)

	_staff_preview = StaffWidget.new()
	_staff_preview.custom_minimum_size = Vector2(0, 120)
	_staff_preview.color_notes = true
	right_v.add_child(_staff_preview)

	# Quick Note Editor Toolbar
	var edit_row := HFlowContainer.new()
	edit_row.add_theme_constant_override("h_separation", 6)
	edit_row.add_theme_constant_override("v_separation", 6)
	right_v.add_child(edit_row)

	_edit_btns.clear()
	var up_btn := Button.new()
	up_btn.text = "▲ Note +1"
	up_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(up_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 10)
	up_btn.pressed.connect(func(): _nudge_selected(1))
	edit_row.add_child(up_btn)
	_edit_btns.append(up_btn)

	var dn_btn := Button.new()
	dn_btn.text = "▼ Note -1"
	dn_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(dn_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 10)
	dn_btn.pressed.connect(func(): _nudge_selected(-1))
	edit_row.add_child(dn_btn)
	_edit_btns.append(dn_btn)

	var dur_btn := Button.new()
	dur_btn.text = "1b / 2b"
	dur_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(dur_btn, Color("#FDF1E8"), UITheme.ORANGE_SHADOW, 13, 10)
	dur_btn.pressed.connect(_toggle_selected_dur)
	edit_row.add_child(dur_btn)
	_edit_btns.append(dur_btn)

	var add_btn := Button.new()
	add_btn.text = "+ Add Note"
	add_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(add_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13, 10)
	add_btn.pressed.connect(_add_note)
	edit_row.add_child(add_btn)
	_edit_btns.append(add_btn)

	var del_btn := Button.new()
	del_btn.text = "Delete"
	del_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(del_btn, Color("#FCEEEA"), UITheme.RED_SHADOW, 13, 10)
	del_btn.pressed.connect(_delete_selected)
	edit_row.add_child(del_btn)
	_edit_btns.append(del_btn)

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

	_listen_btn = Button.new()
	_listen_btn.text = "▶ Hear Scanned Song"
	_listen_btn.custom_minimum_size = Vector2(180, 44)
	UITheme.style_button(_listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	_listen_btn.pressed.connect(_preview_audio)
	_foot_row.add_child(_listen_btn)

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

	# Action row (wraps cleanly across Tablet, Desktop, and 360px Mobile!)
	_file_actions = HFlowContainer.new()
	_file_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_actions.add_theme_constant_override("h_separation", 8)
	_file_actions.add_theme_constant_override("v_separation", 6)
	_file_pane.add_child(_file_actions)

	_choose_file_btn = Button.new()
	_choose_file_btn.text = "Choose .musicxml / .mxl / .mid..."
	_choose_file_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_choose_file_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13, 12)
	_choose_file_btn.pressed.connect(func(): _sheet_file_dialog.popup_centered_ratio(0.72))
	_file_actions.add_child(_choose_file_btn)

	_sample_mxl_btn = Button.new()
	_sample_mxl_btn.text = "Sample MusicXML (2-Hand Waltz)"
	_sample_mxl_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_sample_mxl_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13, 12)
	_sample_mxl_btn.pressed.connect(load_sample_musicxml)
	_file_actions.add_child(_sample_mxl_btn)

	_sample_mid_btn = Button.new()
	_sample_mid_btn.text = "Sample MIDI (2-Hand Etude)"
	_sample_mid_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_soft_button(_sample_mid_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13, 12)
	_sample_mid_btn.pressed.connect(load_sample_midi)
	_file_actions.add_child(_sample_mid_btn)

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


func _build_record_pane(body_parent: Control, root_v: Control) -> void:
	_record_pane = VBoxContainer.new()
	_record_pane.visible = false
	_record_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_record_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_record_pane.add_theme_constant_override("separation", 7)
	body_parent.add_child(_record_pane)

	# 1. Compact Top Controls Row (wraps cleanly on both 1280x800 tablet and 412x915 mobile!)
	_rec_controls_flow = HFlowContainer.new()
	_rec_controls_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_controls_flow.add_theme_constant_override("h_separation", 7)
	_rec_controls_flow.add_theme_constant_override("v_separation", 6)
	_record_pane.add_child(_rec_controls_flow)

	_rec_title_input = LineEdit.new()
	_rec_title_input.placeholder_text = "My Recorded Melody..."
	_rec_title_input.text = "My Recorded Melody"
	_rec_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_title_input.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_title_input.custom_minimum_size = Vector2(180, 36)
	_rec_title_input.add_theme_font_override("font", UITheme.get_body_bold_font())
	_rec_title_input.add_theme_font_size_override("font_size", 13)
	_rec_title_input.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_rec_title_input.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	var rec_title_sb: StyleBoxFlat = UITheme.make_panel_style(UITheme.BG_SUBTLE, UITheme.BORDER_SOFT, 10, 1, 0)
	rec_title_sb.content_margin_top = 5
	rec_title_sb.content_margin_bottom = 5
	rec_title_sb.content_margin_left = 10
	rec_title_sb.content_margin_right = 10
	_rec_title_input.add_theme_stylebox_override("normal", rec_title_sb)
	_rec_controls_flow.add_child(_rec_title_input)

	_rec_bpm_opt = OptionButton.new()
	_rec_bpm_opt.custom_minimum_size = Vector2(0, 36)
	for i in range(REC_BPM_OPTIONS.size()):
		var b_val: int = int(REC_BPM_OPTIONS[i])
		_rec_bpm_opt.add_item("%d BPM" % b_val, i)
	_rec_bpm_opt.select(1) # 96 BPM default
	UITheme.style_option_button(_rec_bpm_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	_rec_bpm_opt.item_selected.connect(func(idx: int):
		_rec_bpm = int(REC_BPM_OPTIONS[clampi(idx, 0, REC_BPM_OPTIONS.size() - 1)])
		if _rec_state == REC_IDLE and not _recorded_frames.is_empty():
			_transcribe_recorded_frames()
	)
	_rec_controls_flow.add_child(_rec_bpm_opt)

	_rec_ts_opt = OptionButton.new()
	_rec_ts_opt.custom_minimum_size = Vector2(0, 36)
	for i in range(REC_TS_OPTIONS.size()):
		_rec_ts_opt.add_item(str(REC_TS_OPTIONS[i]), i)
	_rec_ts_opt.select(0) # 4/4 default
	UITheme.style_option_button(_rec_ts_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	_rec_ts_opt.item_selected.connect(func(idx: int):
		_rec_time_sig = str(REC_TS_OPTIONS[clampi(idx, 0, REC_TS_OPTIONS.size() - 1)])
		_rec_beats_per_bar = 3 if _rec_time_sig == "3/4" else 4
		if _rec_state == REC_IDLE and not _recorded_frames.is_empty():
			_transcribe_recorded_frames()
	)
	_rec_controls_flow.add_child(_rec_ts_opt)

	_rec_quant_btn = Button.new()
	_rec_quant_btn.custom_minimum_size = Vector2(0, 36)
	_rec_quant_btn.pressed.connect(func():
		_rec_quantize_step = 1.0 if _rec_quantize_step < 0.75 else 0.5
		_refresh_rec_toggle_buttons()
		if _rec_state == REC_IDLE and not _recorded_frames.is_empty():
			_transcribe_recorded_frames()
	)
	_rec_controls_flow.add_child(_rec_quant_btn)

	_rec_metro_btn = Button.new()
	_rec_metro_btn.custom_minimum_size = Vector2(0, 36)
	_rec_metro_btn.pressed.connect(func():
		_rec_metronome_on = not _rec_metronome_on
		_refresh_rec_toggle_buttons()
	)
	_rec_controls_flow.add_child(_rec_metro_btn)

	# 2. Recording Action Row + Status Pill
	_rec_actions_flow = HFlowContainer.new()
	_rec_actions_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_actions_flow.add_theme_constant_override("h_separation", 8)
	_rec_actions_flow.add_theme_constant_override("v_separation", 6)
	_record_pane.add_child(_rec_actions_flow)

	_rec_record_btn = Button.new()
	_rec_record_btn.text = "● Record Melody"
	_rec_record_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_rec_record_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14, 12)
	_rec_record_btn.pressed.connect(_on_record_btn_pressed)
	_rec_actions_flow.add_child(_rec_record_btn)

	_rec_sample_btn = Button.new()
	_rec_sample_btn.text = "Try Sample Hum"
	_rec_sample_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(_rec_sample_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, 13, 12)
	_rec_sample_btn.pressed.connect(load_sample_hum)
	_rec_actions_flow.add_child(_rec_sample_btn)

	_rec_status_pill = UITheme.make_pill("Ready · Mic or MIDI", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12)
	_rec_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_status_pill_lbl = _rec_status_pill.get_child(0) as Label
	_rec_actions_flow.add_child(_rec_status_pill)

	# 3. Live Rising/Falling Voice Pitch Contour (108px compact free-tuner mode!)
	_rec_pitch_lane = VocalPitchLaneWidget.new()
	_rec_pitch_lane.compact_mode = true
	_rec_pitch_lane.free_tuner_mode = true
	_rec_pitch_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_pitch_lane.custom_minimum_size = Vector2(0, 108)
	_record_pane.add_child(_rec_pitch_lane)
	_rec_pitch_lane.configure_targets([60], 0.65, true)
	_rec_pitch_lane.custom_minimum_size = Vector2(0, 108)

	_rec_status_lbl = UITheme.make_label("Hum, sing, or play a MIDI keyboard — tap Stop to auto-generate real sheet music with chords!", 12, UITheme.TEXT_MUTED)
	_record_pane.add_child(_rec_status_lbl)

	# 4. Transcribed Sheet Music Preview (SheetPageWidget, >= 172px height, expands to fill card)
	_rec_page_preview = SheetPageWidget.new()
	_rec_page_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_page_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rec_page_preview.set_instrument(MusicTheory.INSTRUMENT_PIANO)
	_rec_page_preview.set_cue_stage(AppState.CUE_STAGE_GUIDED)
	_rec_page_preview.custom_minimum_size = Vector2(0, 172)
	_record_pane.add_child(_rec_page_preview)

	# 5. Bottom Action Row (Record Melody — pinned cleanly at modal footer)
	_rec_foot_row = BoxContainer.new()
	_rec_foot_row.visible = false
	_rec_foot_row.vertical = false
	_rec_foot_row.add_theme_constant_override("separation", 8)
	root_v.add_child(_rec_foot_row)

	_rec_foot_tools = HBoxContainer.new()
	_rec_foot_tools.add_theme_constant_override("separation", 6)
	_rec_foot_row.add_child(_rec_foot_tools)

	_rec_hear_btn = Button.new()
	_rec_hear_btn.text = "▶ Hear Melody"
	_rec_hear_btn.custom_minimum_size = Vector2(138, 44)
	UITheme.style_button(_rec_hear_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13, 12)
	_rec_hear_btn.disabled = true
	_rec_hear_btn.pressed.connect(_toggle_rec_preview_audio)
	_rec_foot_tools.add_child(_rec_hear_btn)

	_rec_oct_down_btn = Button.new()
	_rec_oct_down_btn.text = "-1 Oct"
	_rec_oct_down_btn.custom_minimum_size = Vector2(68, 44)
	UITheme.style_soft_button(_rec_oct_down_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	_rec_oct_down_btn.disabled = true
	_rec_oct_down_btn.pressed.connect(func(): _transpose_recorded_song(-1))
	_rec_foot_tools.add_child(_rec_oct_down_btn)

	_rec_oct_up_btn = Button.new()
	_rec_oct_up_btn.text = "+1 Oct"
	_rec_oct_up_btn.custom_minimum_size = Vector2(68, 44)
	UITheme.style_soft_button(_rec_oct_up_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	_rec_oct_up_btn.disabled = true
	_rec_oct_up_btn.pressed.connect(func(): _transpose_recorded_song(1))
	_rec_foot_tools.add_child(_rec_oct_up_btn)

	_rec_save_btn = Button.new()
	_rec_save_btn.text = "Save & Learn in Songbook!"
	_rec_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_save_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_rec_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14, 12)
	_rec_save_btn.disabled = true
	_rec_save_btn.pressed.connect(_on_save_recorded_song)
	_rec_foot_row.add_child(_rec_save_btn)

	_refresh_rec_toggle_buttons()


func _style_tab_buttons() -> void:
	if _tab_omr_btn == null or _tab_file_btn == null or _tab_record_btn == null:
		return
	var is_photo: bool = (_active_tab == "photo")
	var is_file: bool = (_active_tab == "file")
	var is_record: bool = (_active_tab == "record")
	var vp_w: float = _effective_viewport_size().x
	var small_mob: bool = vp_w < SMALL_MOBILE_BREAKPOINT
	var ultra_narrow: bool = vp_w < 410.0
	_tab_omr_btn.text = "Photo OMR" if small_mob else "Photo Scanner (OMR)"
	_tab_file_btn.text = "File / MIDI" if small_mob else "MusicXML / MIDI File"
	_tab_record_btn.text = "Record Mic" if small_mob else "Record Melody (Mic)"
	var fs: int = 14 if ultra_narrow else (15 if small_mob else 14)
	var tab_h: float = 46.0 if small_mob else 40.0

	if _tab_hb != null:
		_tab_hb.add_theme_constant_override("separation", 4 if small_mob else 6)

	UITheme.style_segmented_button(_tab_omr_btn, is_photo, UITheme.PURPLE, fs)
	UITheme.style_segmented_button(_tab_file_btn, is_file, UITheme.TEAL, fs)
	UITheme.style_segmented_button(_tab_record_btn, is_record, UITheme.RED, fs)

	var pad_h: int = 4 if ultra_narrow else (8 if small_mob else 14)
	var tabs: Array[Array] = [
		[_tab_omr_btn, is_photo],
		[_tab_file_btn, is_file],
		[_tab_record_btn, is_record],
	]
	for pair in tabs:
		var btn: Button = pair[0] as Button
		var active: bool = bool(pair[1])
		btn.custom_minimum_size = Vector2(0, tab_h)
		if small_mob:
			btn.add_theme_font_override("font", UITheme.get_display_font())
		for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := btn.get_theme_stylebox(state_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = pad_h
				sb.content_margin_right = pad_h
				if not active and state_name == "normal":
					sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
					sb.set_border_width_all(0)


func _effective_viewport_size() -> Vector2:
	var vp: Vector2 = size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)
	return vp


func _is_small_mobile() -> bool:
	return _effective_viewport_size().x < SMALL_MOBILE_BREAKPOINT


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp: Vector2 = _effective_viewport_size()
	var is_stacked: bool = vp.x < 760.0
	var small_mob: bool = vp.x < SMALL_MOBILE_BREAKPOINT
	var compact_mobile: bool = vp.x < 440.0
	var card_w: float = maxf(280.0, vp.x - 16.0) if small_mob else minf(maxf(280.0, vp.x - 24.0), 960.0)
	var card_h: float = maxf(360.0, vp.y - 24.0) if small_mob else minf(maxf(380.0, vp.y - 24.0), 720.0)
	_card.custom_minimum_size = Vector2(card_w, card_h)
	var card_sb := _card.get_theme_stylebox("panel") as StyleBoxFlat
	if card_sb != null:
		var c_pad: int = 12 if small_mob else 18
		card_sb.content_margin_left = c_pad
		card_sb.content_margin_right = c_pad
		card_sb.content_margin_top = 12 if small_mob else 16
		card_sb.content_margin_bottom = 12 if small_mob else 16

	if _hdr_box != null:
		_hdr_box.vertical = (vp.x < 340.0)
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 21)
	if _sub_lbl != null:
		_sub_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 13)
	if _close_btn != null:
		_close_btn.custom_minimum_size = Vector2(82 if small_mob else 76, 46 if small_mob else 40)
		UITheme.style_soft_button(_close_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)

	var act_h: float = 48.0 if small_mob else 40.0
	var act_fs: int = 15 if small_mob else 13
	var hear_h: float = 50.0 if small_mob else 44.0
	var hear_fs: int = 15 if small_mob else 14
	var save_h: float = 54.0 if small_mob else 44.0
	var save_fs: int = 16 if small_mob else 14

	if _split != null:
		_split.vertical = is_stacked
	if _pick_btn != null:
		_pick_btn.text = "Choose Image..." if compact_mobile else "Choose Sheet Image..."
		_pick_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_button(_pick_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, act_fs, 12)
	if _sample_btn != null:
		_sample_btn.text = "Sample Sheet" if compact_mobile else "Scan Sample Sheet"
		_sample_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_soft_button(_sample_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, act_fs, 12)
	if _ai_scan_btn != null:
		_ai_scan_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_button(_ai_scan_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, act_fs, 12)
	if _clef_opt != null:
		_clef_opt.custom_minimum_size = Vector2(146 if small_mob else 132, 46 if small_mob else 38)
		UITheme.style_option_button(_clef_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15 if small_mob else 13)
	if _key_hb != null:
		_key_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _key_opt != null:
		_key_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_key_opt.custom_minimum_size = Vector2(216 if small_mob else 210, 46 if small_mob else 38)
		UITheme.style_option_button(_key_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14 if compact_mobile else (15 if small_mob else 13))
	if _title_input != null:
		_title_input.custom_minimum_size = Vector2(0, 46 if small_mob else 38)
		_title_input.add_theme_font_size_override("font_size", 15 if small_mob else 14)
	if _bpm_dn_btn != null:
		_bpm_dn_btn.custom_minimum_size = Vector2(44 if small_mob else 38, 44 if small_mob else 38)
	if _bpm_up_btn != null:
		_bpm_up_btn.custom_minimum_size = Vector2(44 if small_mob else 38, 44 if small_mob else 38)
	if _bpm_lbl != null:
		_bpm_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	for eb in _edit_btns:
		if eb != null:
			eb.custom_minimum_size = Vector2(0, 44 if small_mob else 36)
			eb.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	if _name_row != null:
		_name_row.vertical = small_mob
	if _foot_row != null:
		_foot_row.vertical = small_mob
	if _listen_btn != null:
		_listen_btn.text = "▶ Hear Song" if compact_mobile else "▶ Hear Scanned Song"
		_listen_btn.custom_minimum_size = Vector2(0 if small_mob else 180, hear_h)
		UITheme.style_button(_listen_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, hear_fs)
	if _save_btn != null:
		_save_btn.custom_minimum_size = Vector2(0, save_h)
		UITheme.style_button(_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, save_fs)

	if _choose_file_btn != null:
		_choose_file_btn.text = "Choose XML / MIDI..." if compact_mobile else "Choose .musicxml / .mxl / .mid..."
		_choose_file_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_button(_choose_file_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, act_fs, 12)
	if _sample_mxl_btn != null:
		_sample_mxl_btn.text = "Sample MusicXML" if compact_mobile else "Sample MusicXML (2-Hand Waltz)"
		_sample_mxl_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_soft_button(_sample_mxl_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, act_fs, 12)
	if _sample_mid_btn != null:
		_sample_mid_btn.text = "Sample MIDI" if compact_mobile else "Sample MIDI (2-Hand Etude)"
		_sample_mid_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_soft_button(_sample_mid_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, act_fs, 12)
	if _file_title_input != null:
		_file_title_input.custom_minimum_size = Vector2(180, 46 if small_mob else 38)
		_file_title_input.add_theme_font_size_override("font_size", 15 if small_mob else 14)
	if _file_status_lbl != null:
		_file_status_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	if _file_title_meta_row != null:
		_file_title_meta_row.vertical = is_stacked
	if _file_foot_row != null:
		_file_foot_row.vertical = small_mob
	if _file_preview_btn != null:
		_file_preview_btn.custom_minimum_size = Vector2(0 if small_mob else 156, hear_h)
		if not _file_preview_playing:
			_file_preview_btn.text = "▶ Hear Preview" if small_mob else "▶ Preview Audio"
			UITheme.style_button(_file_preview_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, hear_fs)
		else:
			UITheme.style_button(_file_preview_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, hear_fs)
	if _file_save_btn != null:
		_file_save_btn.text = "SAVE & PLAY IN SONGBOOK!" if small_mob else "Save & Play in Songbook →"
		_file_save_btn.custom_minimum_size = Vector2(0, save_h)
		UITheme.style_button(_file_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, save_fs)

	if _rec_title_input != null:
		_rec_title_input.custom_minimum_size = Vector2(200 if small_mob else 185, 46 if small_mob else 38)
		_rec_title_input.add_theme_font_size_override("font_size", 15 if small_mob else 13)
	if _rec_bpm_opt != null:
		_rec_bpm_opt.custom_minimum_size = Vector2(0, 44 if small_mob else 36)
		UITheme.style_option_button(_rec_bpm_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14 if small_mob else 12)
	if _rec_ts_opt != null:
		_rec_ts_opt.custom_minimum_size = Vector2(0, 44 if small_mob else 36)
		UITheme.style_option_button(_rec_ts_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14 if small_mob else 12)
	_refresh_rec_toggle_buttons()
	if _rec_sample_btn != null:
		_rec_sample_btn.custom_minimum_size = Vector2(0, act_h)
		UITheme.style_soft_button(_rec_sample_btn, Color("#EAF4F3"), UITheme.TEAL_SHADOW, act_fs, 12)
	if _rec_status_pill_lbl != null:
		_rec_status_pill_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	if _rec_status_lbl != null:
		_rec_status_lbl.add_theme_font_size_override("font_size", 14 if small_mob else 12)
	if _rec_pitch_lane != null:
		_rec_pitch_lane.custom_minimum_size = Vector2(0, 124 if small_mob else 108)
	if _rec_foot_row != null:
		_rec_foot_row.vertical = small_mob
	if _rec_hear_btn != null:
		_rec_hear_btn.custom_minimum_size = Vector2(118 if small_mob else 142, hear_h)
		_rec_hear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
		if not _rec_preview_playing:
			_rec_hear_btn.text = "▶ Hear" if small_mob else "▶ Hear Melody"
			UITheme.style_button(_rec_hear_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, hear_fs, 12)
		else:
			UITheme.style_button(_rec_hear_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, hear_fs, 12)
	if _rec_oct_down_btn != null:
		_rec_oct_down_btn.custom_minimum_size = Vector2(78 if small_mob else 72, hear_h)
		UITheme.style_soft_button(_rec_oct_down_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)
	if _rec_oct_up_btn != null:
		_rec_oct_up_btn.custom_minimum_size = Vector2(78 if small_mob else 72, hear_h)
		UITheme.style_soft_button(_rec_oct_up_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)
	if _rec_save_btn != null:
		_rec_save_btn.text = "SAVE & PLAY IN SONGBOOK!" if small_mob else "Save & Learn in Songbook!"
		_rec_save_btn.custom_minimum_size = Vector2(0, save_h)
		UITheme.style_button(_rec_save_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, save_fs, 12)
	if _rec_record_btn != null:
		_refresh_rec_record_btn()
	if _rec_page_preview != null:
		var need_two_sys: bool = (vp.x < 680.0) and _rec_page_preview.get_total_bars() > 2
		_rec_page_preview.custom_minimum_size = Vector2(0, 214 if need_two_sys else 172)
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
		var small_mob: bool = _is_small_mobile()
		_file_preview_btn.text = "■ Stop" if small_mob else "■ Stop Preview"
		UITheme.style_button(_file_preview_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _file_page_preview != null:
		_file_page_preview.is_running = true
		_file_page_preview.current_beat = 0.0
	_fire_file_preview_notes(0.0)


func _stop_file_preview() -> void:
	if _file_preview_playing:
		AudioEngine.stop_all()
	_file_preview_playing = false
	if _file_preview_btn != null:
		var small_mob: bool = _is_small_mobile()
		_file_preview_btn.text = "▶ Hear Preview" if small_mob else "▶ Preview Audio"
		UITheme.style_button(_file_preview_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _file_page_preview != null:
		_file_page_preview.is_running = false
		_file_page_preview.current_beat = 0.0
		_file_page_preview.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return

	# 1. MusicXML / MIDI file audio preview
	if _file_preview_playing:
		var bpm_val: float = maxf(45.0, float(_imported_file_song.get("bpm", 96)))
		_file_preview_beat += delta * (bpm_val / 60.0)
		if _file_page_preview != null:
			_file_page_preview.current_beat = _file_preview_beat
		_fire_file_preview_notes(_file_preview_beat)
		if _file_preview_beat >= _file_preview_end_beat:
			_stop_file_preview()

	# 2. Recorded melody sheet playback preview
	if _rec_preview_playing:
		var r_bpm: float = maxf(45.0, float(_recorded_song.get("bpm", _rec_bpm)))
		_rec_preview_beat += delta * (r_bpm / 60.0)
		if _rec_page_preview != null:
			_rec_page_preview.current_beat = _rec_preview_beat
		_fire_rec_preview_notes(_rec_preview_beat)
		if _rec_preview_beat >= _rec_preview_end_beat:
			_stop_rec_preview()

	# 3. Record Melody count-in & live recording timeline
	if _rec_state == REC_COUNT_IN:
		var spb: float = 60.0 / float(_rec_bpm)
		_rec_count_in_elapsed += delta
		var beat_idx: int = int(floor(_rec_count_in_elapsed / spb))
		if beat_idx > _rec_count_in_last_tick and beat_idx < _rec_count_in_total:
			_rec_count_in_last_tick = beat_idx
			if _rec_metronome_on:
				AudioEngine.play_metronome_tick(beat_idx == 0)
			var rem_count: int = _rec_count_in_total - beat_idx
			if _rec_page_preview != null:
				_rec_page_preview.count_in_num = rem_count
				_rec_page_preview.queue_redraw()
			_set_rec_status_pill("Count-In: %d..." % rem_count, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW)
		if _rec_count_in_elapsed >= float(_rec_count_in_total) * spb:
			_begin_active_recording()
	elif _rec_state == REC_RECORDING:
		_rec_elapsed += delta
		var spb_r: float = 60.0 / float(_rec_bpm)
		if _rec_metronome_on:
			var beat_now: int = int(floor(_rec_elapsed / spb_r))
			if beat_now > _rec_last_beat_tick:
				_rec_last_beat_tick = beat_now
				AudioEngine.play_metronome_tick((beat_now % _rec_beats_per_bar) == 0)

		# Sustain held MIDI keyboard note at 20Hz into recording buffer
		if _rec_midi_note >= 0:
			_rec_midi_sample_accum += delta
			while _rec_midi_sample_accum >= 0.05:
				_rec_midi_sample_accum -= 0.05
				_append_midi_voiced_frame(_rec_midi_note, _rec_midi_vel)

		_rec_ui_accum += delta
		if _rec_ui_accum >= 0.14:
			_rec_ui_accum = 0.0
			_set_rec_status_pill("● REC %.1fs" % _rec_elapsed, Color("#FCEEEA"), UITheme.RED_SHADOW)

		if _rec_elapsed >= REC_MAX_SECONDS:
			_stop_recording_and_transcribe()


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
	_ai_scan_gen += 1
	_omr_lh_notes.clear()
	_omr_time_sig = "4/4"
	_omr_source_ai = false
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
		_status_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	else:
		_status_lbl.text = str(res["error"])
		_status_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_refresh_notes_ui()


func _on_ai_scan_pressed() -> void:
	if _ai_scanning:
		return
	if not GeminiOmrClient.is_available():
		AudioEngine.play_sfx_tap()
		if _status_lbl != null:
			_status_lbl.text = GeminiOmrClient.MISSING_KEY_TIP
			_status_lbl.add_theme_color_override("font_color", UITheme.PURPLE_SHADOW)
		return
	if _last_image == null or _last_image.is_empty():
		AudioEngine.play_sfx_tap()
		if _status_lbl != null:
			_status_lbl.text = "Choose a sheet music photo (or Sample Sheet) first, then tap ✨ AI Scan (Gemini)!"
			_status_lbl.add_theme_color_override("font_color", UITheme.ORANGE_SHADOW)
		return

	_ai_scanning = true
	_ai_scan_gen += 1
	var my_gen: int = _ai_scan_gen
	if _ai_scan_btn != null:
		_ai_scan_btn.disabled = true
		_ai_scan_btn.text = "Scanning..."
	if _status_lbl != null:
		_status_lbl.text = "Scanning with Gemini AI..."
		_status_lbl.add_theme_color_override("font_color", UITheme.PURPLE_SHADOW)

	var res: Dictionary = await GeminiOmrClient.scan_image_async(self, _last_image)
	if not is_instance_valid(self) or my_gen != _ai_scan_gen:
		return
	_ai_scanning = false
	if _ai_scan_btn != null:
		_ai_scan_btn.disabled = false
		_ai_scan_btn.text = "✨ AI Scan (Gemini)"
	apply_gemini_scan_result(res)


func apply_gemini_scan_result(res: Dictionary) -> void:
	if not bool(res.get("ok", false)):
		if _status_lbl != null:
			_status_lbl.text = str(res.get("message", "Gemini AI scan could not transcribe this photo — Offline Scanner is ready!"))
			_status_lbl.add_theme_color_override("font_color", UITheme.RED_SHADOW)
		return

	_notes.clear()
	var pitched_sum: int = 0
	var pitched_cnt: int = 0
	for raw_n in res.get("notes", []):
		if typeof(raw_n) != TYPE_DICTIONARY:
			continue
		var nd: Dictionary = (raw_n as Dictionary).duplicate(true)
		_notes.append(nd)
		if not bool(nd.get("is_rest", false)) and int(nd.get("midi", -1)) >= 0:
			pitched_sum += int(nd["midi"])
			pitched_cnt += 1

	_omr_lh_notes.clear()
	for raw_lh in res.get("lh_notes", []):
		if typeof(raw_lh) == TYPE_DICTIONARY:
			_omr_lh_notes.append((raw_lh as Dictionary).duplicate(true))

	_omr_source_ai = true
	_omr_time_sig = str(res.get("time_signature", "4/4"))
	_key_sig = str(res.get("key_signature", "C"))
	var key_order: Array[String] = ["C", "G", "D", "F", "Bb"]
	var k_idx: int = key_order.find(_key_sig)
	if k_idx >= 0 and _key_opt != null:
		_key_opt.select(k_idx)

	_bpm = clampi(int(res.get("bpm", _bpm)), 48, 180)
	if _bpm_lbl != null:
		_bpm_lbl.text = "%d BPM" % _bpm

	var ai_title: String = str(res.get("title", "")).strip_edges()
	if not ai_title.is_empty() and _title_input != null:
		_title_input.text = ai_title

	if pitched_cnt > 0 and _omr_lh_notes.is_empty():
		var avg_midi: float = float(pitched_sum) / float(pitched_cnt)
		_clef = "bass" if avg_midi < 57.0 else "treble"
	else:
		_clef = "treble"
	if _clef_opt != null:
		_clef_opt.select(1 if _clef == "bass" else 0)

	if _last_image != null and _preview_tex != null:
		_preview_tex.texture = ImageTexture.create_from_image(_last_image)

	_selected_note_idx = 0 if not _notes.is_empty() else -1
	var lh_note: String = " + %d LH bass" % _omr_lh_notes.size() if not _omr_lh_notes.is_empty() else ""
	if _status_lbl != null:
		_status_lbl.text = "✨ Gemini AI found %d notes%s in %s (%s, %d BPM)! Tap any note to tweak, then Save & Play!" % [
			pitched_cnt, lh_note, _key_sig, _omr_time_sig, _bpm
		]
		_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	AudioEngine.play_sfx_correct()
	_refresh_notes_ui()


static func _format_beats_tag(beats_val: float) -> String:
	var rounded: float = round(beats_val)
	if absf(beats_val - rounded) < 0.05:
		return "%db" % int(rounded)
	return "%.1fb" % beats_val


func _refresh_notes_ui() -> void:
	var midis: Array[int] = []
	var durs: Array[float] = []
	var preview_cnt: int = mini(14, _notes.size())
	for i in range(preview_cnt):
		var n: Dictionary = _notes[i]
		var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
		midis.append(-1 if is_rest else int(n.get("midi", 60)))
		durs.append(float(n.get("beats", 1.0)))
	var ks_info: Dictionary = MusicTheory.get_key_signature_info(_key_sig)
	_staff_preview.show_phrase(
		midis,
		durs,
		_clef,
		_key_sig,
		_omr_time_sig if _omr_source_ai else "",
		bool(ks_info.get("prefer_flats", false))
	)

	for c in _notes_flow.get_children():
		c.queue_free()

	var small_mob_n: bool = _is_small_mobile()
	var pitched_count: int = 0
	for i in range(_notes.size()):
		var n: Dictionary = _notes[i]
		var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
		var m: int = -1 if is_rest else int(n["midi"])
		if not is_rest:
			pitched_count += 1
		var b: Button = Button.new()
		var dur_tag: String = _format_beats_tag(float(n.get("beats", 1.0)))
		var name_tag: String = "Rest" if is_rest else MusicTheory.midi_to_full_name(m)
		b.text = "%d. %s (%s)" % [i + 1, name_tag, dur_tag]
		b.custom_minimum_size = Vector2(0, 42 if small_mob_n else 34)
		var idx: int = i
		UITheme.style_segmented_button(b, i == _selected_note_idx, UITheme.PURPLE, 14 if small_mob_n else 12)
		b.pressed.connect(func():
			_selected_note_idx = idx
			var sel_n: Dictionary = _notes[idx]
			if not bool(sel_n.get("is_rest", false)) and int(sel_n.get("midi", -1)) >= 0:
				AudioEngine.play_note(int(sel_n["midi"]), 0.45, AppState.get_active_instrument())
			_refresh_notes_ui()
		)
		_notes_flow.add_child(b)

	_save_btn.disabled = pitched_count <= 0


func _nudge_selected(delta_semi: int) -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	var cur: Dictionary = _notes[_selected_note_idx]
	if bool(cur.get("is_rest", false)) or int(cur.get("midi", -1)) < 0:
		var fallback: int = 60 if _clef == "treble" else 48
		cur["is_rest"] = false
		cur["midi"] = fallback
		AudioEngine.play_note(fallback, 0.4, AppState.get_active_instrument())
		_refresh_notes_ui()
		return
	var nm: int = clampi(int(cur["midi"]) + delta_semi, 36, 86)
	cur["midi"] = nm
	AudioEngine.play_note(nm, 0.4, AppState.get_active_instrument())
	_refresh_notes_ui()


func _toggle_selected_dur() -> void:
	if _selected_note_idx < 0 or _selected_note_idx >= _notes.size():
		return
	var cur: float = float(_notes[_selected_note_idx].get("beats", 1.0))
	if _omr_source_ai:
		var cycle: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]
		var next_val: float = 1.0
		for i in range(cycle.size()):
			if absf(cur - cycle[i]) < 0.15:
				next_val = cycle[(i + 1) % cycle.size()]
				break
		_notes[_selected_note_idx]["beats"] = next_val
	else:
		_notes[_selected_note_idx]["beats"] = 2.0 if cur < 1.5 else 1.0
	_refresh_notes_ui()


func _add_note() -> void:
	var base: int = 60 if _clef == "treble" else 48
	for i in range(_notes.size() - 1, -1, -1):
		if not bool(_notes[i].get("is_rest", false)) and int(_notes[i].get("midi", -1)) >= 0:
			base = int(_notes[i]["midi"])
			break
	_notes.append({"midi": base, "beats": 1.0, "is_rest": false, "chord": "C"})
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
		if not bool(n.get("is_rest", false)) and int(n.get("midi", -1)) >= 0:
			midis.append(int(n["midi"]))
	if midis.is_empty():
		return
	var tim: String = str(MusicTheory.INSTRUMENTS[AppState.get_active_instrument()]["timbre"])
	AudioEngine.play_melody(midis, 60.0 / float(_bpm) * 0.65, tim, 0.35)


func _on_save() -> void:
	var has_pitched: bool = false
	for n in _notes:
		if not bool(n.get("is_rest", false)) and int(n.get("midi", -1)) >= 0:
			has_pitched = true
			break
	if not has_pitched:
		return
	var saved: Dictionary = {}
	if _omr_source_ai or not _omr_lh_notes.is_empty():
		var rh_timed: Array = []
		var rh_beat: float = 0.0
		for n in _notes:
			var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
			var dur: float = maxf(0.25, float(n.get("beats", 1.0)))
			var entry: Dictionary = {
				"beat": rh_beat,
				"midi": -1 if is_rest else int(n.get("midi", 60)),
				"beats": dur,
				"is_rest": is_rest,
				"chord": str(n.get("chord", "")),
			}
			if not is_rest and n.has("midis"):
				entry["midis"] = n["midis"]
			rh_timed.append(entry)
			rh_beat += dur

		var lh_timed: Array = []
		var lh_beat: float = 0.0
		for ln in _omr_lh_notes:
			var is_rest_lh: bool = bool(ln.get("is_rest", false)) or int(ln.get("midi", -1)) < 0
			var ldur: float = maxf(0.25, float(ln.get("beats", 1.0)))
			var lentry: Dictionary = {
				"beat": lh_beat,
				"midi": -1 if is_rest_lh else int(ln.get("midi", 48)),
				"midis": ln.get("midis", []),
				"beats": ldur,
				"is_rest": is_rest_lh,
			}
			lh_timed.append(lentry)
			lh_beat += ldur

		var bpb: int = GeminiOmrClient.time_signature_to_beats_per_bar(_omr_time_sig)
		var song_payload: Dictionary = {
			"title": _title_input.text.strip_edges(),
			"culture": "AI Sheet Scan (Gemini)",
			"region": "imported",
			"level": 2,
			"bpm": _bpm,
			"beats_per_bar": bpb,
			"key_signature": _key_sig,
			"time_signature": _omr_time_sig,
			"groove": "ballad_pulse" if bpb == 3 else "pop_four",
			"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
			"scale_tag": "Gemini AI Scan (%s, %s)" % [_key_sig, _omr_time_sig],
			"story": "Transcribed from your sheet music photo with Gemini AI!",
			"notes": rh_timed,
			"lh_notes": lh_timed,
			"source_format": "gemini_omr",
		}
		saved = SheetFileImporter.save_to_songbook(song_payload)
	else:
		saved = SheetMusicScanner.save_imported_song(_title_input.text, _notes, _bpm, _clef)
	AudioEngine.play_sfx_correct()
	visible = false
	song_imported.emit(saved)


# ==============================================================================
# RECORD MELODY (MIC / MIDI) LOGIC
# ==============================================================================

func _refresh_rec_toggle_buttons() -> void:
	var small_mob: bool = _is_small_mobile()
	var fs: int = 14 if small_mob else 12
	var btn_h: float = 44.0 if small_mob else 36.0
	if _rec_quant_btn != null:
		var is_eighth: bool = _rec_quantize_step < 0.75
		_rec_quant_btn.text = "Grid: 1/8" if is_eighth else "Grid: 1/4"
		_rec_quant_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_soft_button(
			_rec_quant_btn,
			UITheme.SKY_TINT if is_eighth else UITheme.GOLD_TINT,
			UITheme.BLUE_SHADOW if is_eighth else UITheme.ORANGE_SHADOW,
			fs,
			10
		)
	if _rec_metro_btn != null:
		_rec_metro_btn.text = "Click: ON" if _rec_metronome_on else "Click: OFF"
		_rec_metro_btn.custom_minimum_size = Vector2(0, btn_h)
		UITheme.style_soft_button(
			_rec_metro_btn,
			UITheme.SAGE_TINT if _rec_metronome_on else UITheme.BG_SUBTLE,
			UITheme.GREEN_SHADOW if _rec_metronome_on else UITheme.TEXT_MUTED,
			fs,
			10
		)


func _refresh_rec_record_btn() -> void:
	if _rec_record_btn == null:
		return
	var small_mob: bool = _is_small_mobile()
	var fs: int = 15 if small_mob else 14
	_rec_record_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 40)
	if _rec_state == REC_IDLE:
		_rec_record_btn.text = "● Record" if small_mob else "● Record Melody"
		UITheme.style_button(_rec_record_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, fs, 12)
	elif _rec_state == REC_COUNT_IN:
		_rec_record_btn.text = "■ Cancel Count-In"
		UITheme.style_button(_rec_record_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, fs, 12)
	else:
		_rec_record_btn.text = "■ Stop & Make Sheet" if small_mob else "■ Stop & Make Sheet Music"
		UITheme.style_button(_rec_record_btn, UITheme.RED_SHADOW, Color("#6E1E1E"), Color.WHITE, fs, 12)


func _set_rec_status_pill(text: String, bg: Color, fg: Color) -> void:
	if _rec_status_pill == null or _rec_status_pill_lbl == null:
		return
	_rec_status_pill_lbl.text = text
	_rec_status_pill_lbl.add_theme_color_override("font_color", fg)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(fg.r, fg.g, fg.b, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(999)
	sb.anti_aliasing = true
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_rec_status_pill.add_theme_stylebox_override("panel", sb)


func _on_record_btn_pressed() -> void:
	if _rec_state == REC_IDLE:
		_start_recording_session()
	else:
		_stop_recording_and_transcribe()


func _start_recording_session() -> void:
	_stop_rec_preview()
	_stop_file_preview()
	_recorded_frames.clear()
	_rec_octave_shift = 0
	_rec_midi_note = -1
	_rec_midi_last_pitch = -1
	_rec_midi_sample_accum = 0.0
	_rec_elapsed = 0.0
	_rec_last_beat_tick = -1
	_rec_ui_accum = 0.0

	if _rec_pitch_lane != null:
		_rec_pitch_lane.configure_targets([60], 0.65, true)

	MicPitchEngine.start_listening()

	if _rec_metronome_on:
		_rec_state = REC_COUNT_IN
		_rec_count_in_elapsed = 0.0
		_rec_count_in_total = 3 if _rec_time_sig == "3/4" else 4
		_rec_count_in_last_tick = 0
		AudioEngine.play_metronome_tick(true)
		if _rec_page_preview != null:
			_rec_page_preview.count_in_num = _rec_count_in_total
			_rec_page_preview.queue_redraw()
		_set_rec_status_pill("Count-In: %d..." % _rec_count_in_total, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW)
		if _rec_status_lbl != null:
			_rec_status_lbl.text = "Get ready! Count-in running — start singing or playing right on beat 1!"
			_rec_status_lbl.add_theme_color_override("font_color", UITheme.ORANGE_SHADOW)
		_refresh_rec_record_btn()
	else:
		_begin_active_recording()


func _begin_active_recording() -> void:
	_rec_state = REC_RECORDING
	_rec_elapsed = 0.0
	_rec_last_beat_tick = -1
	_rec_ui_accum = 0.0
	_rec_midi_note = -1
	_rec_midi_last_pitch = -1
	_rec_midi_sample_accum = 0.0
	if _rec_page_preview != null:
		_rec_page_preview.count_in_num = 0
		_rec_page_preview.queue_redraw()
	if _rec_metronome_on:
		_rec_last_beat_tick = 0
		AudioEngine.play_metronome_tick(true)
	_set_rec_status_pill("● REC 0.0s", Color("#FCEEEA"), UITheme.RED_SHADOW)
	if _rec_status_lbl != null:
		_rec_status_lbl.text = "Recording live from Mic & MIDI keyboard — tap Stop when your melody finishes!"
		_rec_status_lbl.add_theme_color_override("font_color", UITheme.RED_SHADOW)
	_refresh_rec_record_btn()


func _cancel_recording() -> void:
	var was_active: bool = (_rec_state != REC_IDLE)
	_rec_state = REC_IDLE
	_rec_midi_note = -1
	_rec_midi_last_pitch = -1
	_rec_midi_sample_accum = 0.0
	if was_active or MicPitchEngine.is_listening():
		MicPitchEngine.stop_listening()
	if _rec_page_preview != null and _rec_page_preview.count_in_num != 0:
		_rec_page_preview.count_in_num = 0
		_rec_page_preview.queue_redraw()
	_refresh_rec_record_btn()


func _stop_recording_and_transcribe() -> void:
	var was_count_in: bool = (_rec_state == REC_COUNT_IN)
	_rec_state = REC_IDLE
	_rec_midi_note = -1
	_rec_midi_last_pitch = -1
	_rec_midi_sample_accum = 0.0
	MicPitchEngine.stop_listening()
	if _rec_page_preview != null:
		_rec_page_preview.count_in_num = 0
		_rec_page_preview.queue_redraw()
	_refresh_rec_record_btn()

	if was_count_in and _recorded_frames.is_empty():
		_set_rec_status_pill("Ready · Mic or MIDI", UITheme.SKY_TINT, UITheme.BLUE_SHADOW)
		if _rec_status_lbl != null:
			_rec_status_lbl.text = "Count-in cancelled — tap Record Melody or Try Sample Hum anytime!"
			_rec_status_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		return

	_transcribe_recorded_frames()


func _on_rec_mic_pitch(info: Dictionary) -> void:
	if not visible or _active_tab != "record" or _rec_state == REC_IDLE:
		return
	if _rec_midi_note >= 0:
		return
	if _rec_pitch_lane != null:
		_rec_pitch_lane.feed_pitch(info, 0.05)
	if _rec_state == REC_RECORDING:
		_recorded_frames.append({
			"t": _rec_elapsed,
			"detected": bool(info.get("detected", false)),
			"midi_float": float(info.get("midi_float", -1.0)),
			"rms": float(info.get("rms", 0.0)),
		})


func _on_rec_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not visible or _active_tab != "record" or _rec_state != REC_RECORDING:
		return
	var clean_m: int = clampi(midi, MelodyTranscriber.MIN_MIDI, MelodyTranscriber.MAX_MIDI)
	var vel: float = clampf(velocity, 0.25, 1.0)
	AudioEngine.play_note(clean_m, 0.45, "piano", clampf(vel, 0.35, 0.92))

	# Insert a clean separation dip when re-striking the exact same MIDI pitch
	if _rec_midi_last_pitch == clean_m and not _recorded_frames.is_empty():
		_recorded_frames.append({
			"t": maxf(0.0, _rec_elapsed - 0.005),
			"detected": true,
			"midi_float": float(clean_m),
			"rms": 0.02,
		})

	_rec_midi_note = clean_m
	_rec_midi_vel = vel
	_rec_midi_last_pitch = clean_m
	_rec_midi_sample_accum = 0.0
	_append_midi_voiced_frame(clean_m, vel)


func _on_rec_midi_note_off(midi: int, _channel: int) -> void:
	if not visible or _active_tab != "record" or _rec_state != REC_RECORDING:
		return
	var clean_m: int = clampi(midi, MelodyTranscriber.MIN_MIDI, MelodyTranscriber.MAX_MIDI)
	if clean_m == _rec_midi_note:
		_rec_midi_note = -1
		_recorded_frames.append({
			"t": _rec_elapsed,
			"detected": false,
			"midi_float": -1.0,
			"rms": 0.0,
		})
		if _rec_pitch_lane != null:
			_rec_pitch_lane.feed_pitch({"detected": false, "midi_float": -1.0, "rms": 0.0}, 0.05)


func _append_midi_voiced_frame(midi: int, vel: float) -> void:
	var rms_v: float = clampf(0.16 + vel * 0.18, 0.16, 0.36)
	_recorded_frames.append({
		"t": _rec_elapsed,
		"detected": true,
		"midi_float": float(midi),
		"rms": rms_v,
	})
	if _rec_pitch_lane != null:
		_rec_pitch_lane.feed_pitch({
			"detected": true,
			"midi_float": float(midi),
			"rms": rms_v,
			"full_name": MusicTheory.midi_to_full_name(midi),
			"cents": 0.0,
		}, 0.05)


func _transcribe_recorded_frames(custom_tip: String = "") -> void:
	_stop_rec_preview()
	var title_txt: String = _rec_title_input.text.strip_edges() if _rec_title_input != null else "My Recorded Melody"
	var res: Dictionary = MelodyTranscriber.transcribe_frames(
		_recorded_frames,
		float(_rec_bpm),
		_rec_time_sig,
		title_txt,
		_rec_quantize_step
	)
	if not bool(res.get("ok", false)):
		_recorded_song = {}
		_rec_rh_events.clear()
		_set_rec_status_pill("No Notes Found", Color("#FCEEEA"), UITheme.RED_SHADOW)
		if _rec_status_lbl != null:
			_rec_status_lbl.text = str(res.get("message", "Could not detect steady notes — try again!"))
			_rec_status_lbl.add_theme_color_override("font_color", UITheme.RED_SHADOW)
		_refresh_rec_preview_ui()
		return

	var song: Dictionary = res["song"]
	if _rec_octave_shift != 0:
		song = MelodyTranscriber.transpose_song_octaves(song, _rec_octave_shift)
	_recorded_song = song

	var summary: String = str(res.get("message", ""))
	_set_rec_status_pill(summary, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW)
	if _rec_status_lbl != null:
		_rec_status_lbl.text = custom_tip if not custom_tip.is_empty() else "Generated real sheet music (%s) with auto chords — Hear it or Save & Learn!" % summary
		_rec_status_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	_refresh_rec_preview_ui()


func _transpose_recorded_song(delta_oct: int) -> void:
	if _recorded_song.is_empty():
		return
	_stop_rec_preview()
	_rec_octave_shift = clampi(_rec_octave_shift + delta_oct, -2, 2)
	_recorded_song = MelodyTranscriber.transpose_song_octaves(_recorded_song, delta_oct)
	_refresh_rec_preview_ui()

	for ev in _rec_rh_events:
		if not bool(ev.get("is_rest", false)) and int(ev.get("midi", -1)) >= 0:
			AudioEngine.play_note(int(ev["midi"]), 0.42, "piano", 0.8)
			break


func _refresh_rec_preview_ui() -> void:
	if _recorded_song.is_empty():
		_rec_rh_events.clear()
	else:
		var bpb: int = maxi(2, int(_recorded_song.get("beats_per_bar", _rec_beats_per_bar)))
		_rec_rh_events = _build_preview_events(_recorded_song.get("notes", []), bpb)

	var has_notes: bool = _count_pitched(_rec_rh_events) > 0
	if _rec_hear_btn != null:
		_rec_hear_btn.disabled = not has_notes
	if _rec_oct_down_btn != null:
		_rec_oct_down_btn.disabled = not has_notes
	if _rec_oct_up_btn != null:
		_rec_oct_up_btn.disabled = not has_notes
	if _rec_save_btn != null:
		_rec_save_btn.disabled = not has_notes

	if _rec_page_preview != null:
		if _recorded_song.is_empty():
			_rec_page_preview.events = []
			_rec_page_preview.lh_events = []
			_rec_page_preview.custom_minimum_size = Vector2(0, 172)
			_rec_page_preview.queue_redraw()
			return
		var key_sig: String = str(_recorded_song.get("key_signature", "C"))
		var time_sig: String = str(_recorded_song.get("time_signature", _rec_time_sig))
		var bpb_v: int = maxi(2, int(_recorded_song.get("beats_per_bar", _rec_beats_per_bar)))
		var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
		_rec_page_preview.set_instrument(MusicTheory.INSTRUMENT_PIANO)
		_rec_page_preview.key_signature = key_sig
		_rec_page_preview.time_signature = time_sig
		_rec_page_preview.beats_per_bar = bpb_v
		_rec_page_preview.prefer_flats = bool(_recorded_song.get("prefer_flats", bool(ks_info.get("prefer_flats", false))))
		_rec_page_preview.events = _rec_rh_events
		_rec_page_preview.lh_events = []
		_rec_page_preview.active_idx = 0
		_rec_page_preview.current_beat = 0.0
		_rec_page_preview.is_running = _rec_preview_playing
		_rec_page_preview.set_cue_stage(AppState.CUE_STAGE_GUIDED)
		var is_mobile_prev: bool = _effective_viewport_size().x < 680.0
		var need_two_sys: bool = is_mobile_prev and _rec_page_preview.get_total_bars() > 2
		_rec_page_preview.custom_minimum_size = Vector2(0, 214 if need_two_sys else 172)
		_rec_page_preview.queue_redraw()


func _toggle_rec_preview_audio() -> void:
	if _rec_preview_playing:
		_stop_rec_preview()
		return
	if _rec_rh_events.is_empty():
		return
	_cancel_recording()
	_stop_file_preview()
	_rec_preview_playing = true
	_rec_preview_beat = 0.0
	var max_end: float = 0.0
	for ev in _rec_rh_events:
		max_end = maxf(max_end, float(ev.get("beat", 0.0)) + float(ev.get("dur", 1.0)))
	_rec_preview_end_beat = maxf(1.0, max_end + 0.35)
	_rec_preview_done.clear()
	if _rec_hear_btn != null:
		var small_mob: bool = _is_small_mobile()
		_rec_hear_btn.text = "■ Stop" if small_mob else "■ Stop Audio"
		UITheme.style_button(_rec_hear_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 15 if small_mob else 13, 12)
	if _rec_page_preview != null:
		_rec_page_preview.is_running = true
		_rec_page_preview.current_beat = 0.0
	_fire_rec_preview_notes(0.0)


func _stop_rec_preview() -> void:
	if _rec_preview_playing:
		AudioEngine.stop_all()
	_rec_preview_playing = false
	_rec_preview_done.clear()
	if _rec_hear_btn != null:
		var small_mob: bool = _is_small_mobile()
		_rec_hear_btn.text = "▶ Hear" if small_mob else "▶ Hear Melody"
		UITheme.style_button(_rec_hear_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 15 if small_mob else 13, 12)
	if _rec_page_preview != null:
		_rec_page_preview.is_running = false
		_rec_page_preview.current_beat = 0.0
		_rec_page_preview.queue_redraw()


func _fire_rec_preview_notes(beat_now: float) -> void:
	var bpm_val: float = maxf(45.0, float(_recorded_song.get("bpm", _rec_bpm)))
	var sec_per_beat: float = 60.0 / bpm_val
	var bpb: int = maxi(2, int(_recorded_song.get("beats_per_bar", _rec_beats_per_bar)))
	var tim: String = str(MusicTheory.INSTRUMENTS.get(AppState.get_active_instrument(), MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])["timbre"])
	if tim == "voice":
		tim = "piano"
	for i in range(_rec_rh_events.size()):
		if _rec_preview_done.has(i):
			continue
		var ev: Dictionary = _rec_rh_events[i]
		var eb: float = float(ev.get("beat", 0.0))
		if eb <= beat_now + 0.02:
			_rec_preview_done[i] = true
			if not bool(ev.get("is_rest", false)):
				var d_sec: float = clampf(float(ev.get("dur", 1.0)) * sec_per_beat * 0.90, 0.16, 2.2)
				AudioEngine.play_note(int(ev.get("midi", 60)), d_sec, tim, 0.85)
			# Soft harmonic bass support on bar downbeats!
			var local_b: float = fposmod(eb, float(bpb))
			var ch: String = str(ev.get("chord", ""))
			if local_b < 0.08 and not ch.is_empty():
				var ch_midis: Array[int] = MusicTheory.chord_symbol_to_midis(ch, 2)
				if not ch_midis.is_empty():
					var root_m: int = clampi(ch_midis[0], 36, 52)
					AudioEngine.play_note(root_m, clampf(float(bpb) * sec_per_beat * 0.75, 0.4, 2.0), "piano", 0.34)


func _on_save_recorded_song() -> void:
	if _recorded_song.is_empty():
		return
	_cancel_recording()
	_stop_rec_preview()
	var to_save: Dictionary = _recorded_song.duplicate(true)
	if _rec_title_input != null:
		var custom_title: String = _rec_title_input.text.strip_edges()
		if not custom_title.is_empty():
			to_save["title"] = custom_title
	var saved: Dictionary = MelodyTranscriber.save_recorded_song(to_save)
	AudioEngine.play_sfx_correct()
	visible = false
	song_imported.emit(saved)
