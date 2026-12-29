class_name TheoryScreen
extends VBoxContainer

# Dedicated Music Theory & Composition Hub!
# Combines:
#  1. Interactive Composition Studio ("Create a Happy / Sad / Festive / Spooky Melody!" + Saved Songs)
#  2. World Cultural Scales Explorer (9 traditions with signature instrument diagrams)
#  3. Structured Music Theory -> Songwriting curriculum path

signal start_theory_lesson(lesson: Dictionary)
signal choose_world_scale_requested(current_scale_id: String)
signal celebration_requested
# Emitted after a composed melody is saved into the Songbook (main.gd jumps straight to it).
signal open_composed_song_requested(song_id: String)

# Where composed songs are persisted (overridable for tests).
var songbook_save_path: String = SheetMusicScanner.IMPORTED_PATH
var _last_exported_song_id: String = ""
var _export_card: PanelContainer
var _export_title: Label
var _export_msg: Label
var _export_open_btn: Button

var _main_hdr: BoxContainer
var _sub_row: HFlowContainer
var _subtab_btns: Dictionary = {}
var _mascot: MascotWidget
var _composer_pane: VBoxContainer
var _world_pane: VBoxContainer
var _path_pane: VBoxContainer

var _world_scale_id: String = "chinese_gong"
var _world_hdr: BoxContainer
var _world_actions: HFlowContainer
var _world_story_row: BoxContainer
var _world_title: Label
var _world_story: Label
var _world_formula: Label
var _world_staff: StaffWidget
var _world_inst_box: VBoxContainer
var _world_note_row: HFlowContainer
var _world_timbre_override: String = ""

var _challenge_btns: Dictionary = {}
var _challenge_title: Label
var _challenge_sub: Label
var _composer: MelodyComposerWidget
var _eval_card: PanelContainer
var _eval_title: Label
var _eval_msg: Label
var _saved_empty_lbl: Label
var _saved_flow: HFlowContainer
var _lessons_box: VBoxContainer
var _lesson_rows: Array[BoxContainer] = []


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	_main_hdr = BoxContainer.new()
	_main_hdr.vertical = false
	_main_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_hdr.add_theme_constant_override("separation", 10)
	add_child(_main_hdr)

	var hdr_left := HBoxContainer.new()
	hdr_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_left.add_theme_constant_override("separation", 10)
	_main_hdr.add_child(hdr_left)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(54, 54)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mascot.set_character("bramble")
	_mascot.set_mood("thinking")
	hdr_left.add_child(_mascot)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 1)
	hdr_left.add_child(tv)
	tv.add_child(UITheme.make_heading("Music Theory & Song Composition", 20, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Learn how music works — compose Happy, Sad, Festive, or Spooky melodies!", 12, UITheme.TEXT_MUTED))

	# Clean responsive segmented sub-tab switcher
	_sub_row = HFlowContainer.new()
	_sub_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sub_row.add_theme_constant_override("h_separation", 6)
	_sub_row.add_theme_constant_override("v_separation", 6)
	_main_hdr.add_child(_sub_row)

	for raw_st in [
		{"id": "compose", "label": "Melody Composer", "col": UITheme.PURPLE},
		{"id": "world", "label": "World Scales", "col": UITheme.RED},
		{"id": "track", "label": "Theory Path", "col": UITheme.TEAL},
	]:
		var st: Dictionary = raw_st
		var b := Button.new()
		b.text = str(st["label"])
		b.custom_minimum_size = Vector2(0, 38)
		var sid: String = str(st["id"])
		b.pressed.connect(func(): select_subtab(sid))
		_subtab_btns[sid] = {"btn": b, "col": st["col"]}
		_sub_row.add_child(b)

	_build_composer_pane()
	_build_world_pane()
	_build_path_pane()
	resized.connect(_update_responsive_layout)
	select_subtab("compose")
	_update_responsive_layout()


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _sync_flow_min_width(flow: HFlowContainer, single_row: bool) -> void:
	if flow == null:
		return
	if not single_row:
		flow.custom_minimum_size.x = 0.0
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var h_sep := flow.get_theme_constant("h_separation")
	var total_w := 0.0
	var count := 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _update_responsive_layout() -> void:
	var w := _effective_width()
	var stack_hdr := (w < 720.0)
	if _main_hdr != null:
		_main_hdr.vertical = stack_hdr
	if _mascot != null:
		_mascot.visible = (w >= 560.0)
		var m_sz := 44.0 if w < 720.0 else 54.0
		_mascot.custom_minimum_size = Vector2(m_sz, m_sz)
	_sync_flow_min_width(_sub_row, not stack_hdr)

	if _world_hdr != null:
		_world_hdr.vertical = stack_hdr
	_sync_flow_min_width(_world_actions, not stack_hdr)
	if _world_story_row != null:
		_world_story_row.vertical = (w < 640.0)

	if _export_card != null and _export_card.get_child_count() > 0:
		(_export_card.get_child(0) as BoxContainer).vertical = (w < 640.0)

	var stack_rows := (w < 540.0)
	for row in _lesson_rows:
		if is_instance_valid(row):
			row.vertical = stack_rows


func _build_composer_pane() -> void:
	_composer_pane = VBoxContainer.new()
	_composer_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_composer_pane.add_theme_constant_override("separation", 8)
	add_child(_composer_pane)

	# Challenge selector pills (Happy, Sad, Festive, Spooky, Free)
	var ch_flow := HFlowContainer.new()
	ch_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_flow.add_theme_constant_override("h_separation", 6)
	ch_flow.add_theme_constant_override("v_separation", 6)
	_composer_pane.add_child(ch_flow)

	for raw_cid in CompositionEvaluator.CHALLENGE_ORDER:
		var cid: String = str(raw_cid)
		var b := Button.new()
		var short_lbl := cid.capitalize() + " Melody" if cid != "free" else "Free Songwriter"
		b.text = short_lbl
		b.custom_minimum_size = Vector2(0, 36)
		b.pressed.connect(func(): _select_challenge(cid))
		_challenge_btns[cid] = b
		ch_flow.add_child(b)

	# Composer Card (tightened cleanly so Play/Clear/Check/Save fit 100% above fold at 1280x800!)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true)
	card_sb.content_margin_top = 10
	card_sb.content_margin_bottom = 10
	card_sb.content_margin_left = 14
	card_sb.content_margin_right = 14
	card.add_theme_stylebox_override("panel", card_sb)
	_composer_pane.add_child(card)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)

	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 1)
	cv.add_child(title_v)
	_challenge_title = UITheme.make_heading("Compose a Happy Melody!", 18, UITheme.TEXT_DARK)
	title_v.add_child(_challenge_title)
	_challenge_sub = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	title_v.add_child(_challenge_sub)

	_composer = MelodyComposerWidget.new()
	_composer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_composer.composition_evaluated.connect(_on_evaluated)
	_composer.composition_saved.connect(func(_c): _refresh_saved_songs())
	_composer.export_to_songbook_requested.connect(_on_export_to_songbook)
	cv.add_child(_composer)

	# Tighten composer inner vertical heights slightly & remove fixed min-widths so it fits
	# 100% above the fold on 1280x800 tablets AND has zero overflow on 412px mobile!
	_composer.add_theme_constant_override("separation", 6)
	var c_staff = _composer.get("_staff")
	if c_staff is Control:
		(c_staff as Control).custom_minimum_size = Vector2(0, 74)
		(c_staff as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c_grid = _composer.get("_grid_ctrl")
	if c_grid is Control:
		(c_grid as Control).custom_minimum_size = Vector2(0, 178)
		(c_grid as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c_input = _composer.get("_title_input")
	if c_input is LineEdit:
		var le := c_input as LineEdit
		var le_sb := StyleBoxFlat.new()
		le_sb.bg_color = UITheme.BG_SUBTLE
		le_sb.border_color = UITheme.BORDER_SOFT
		le_sb.set_border_width_all(1)
		le_sb.set_corner_radius_all(12)
		le_sb.content_margin_left = 12
		le_sb.content_margin_right = 12
		le_sb.content_margin_top = 8
		le_sb.content_margin_bottom = 8
		var le_focus := le_sb.duplicate() as StyleBoxFlat
		le_focus.bg_color = UITheme.BG_SURFACE
		le_focus.border_color = UITheme.PURPLE
		le.add_theme_stylebox_override("normal", le_sb)
		le.add_theme_stylebox_override("focus", le_focus)
		le.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		le.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
		le.add_theme_color_override("caret_color", UITheme.TEXT_DARK)
		le.add_theme_font_override("font", UITheme.get_body_font())
		le.add_theme_font_size_override("font_size", 14)

	# Teacher Evaluation Banner
	_eval_card = PanelContainer.new()
	_eval_card.visible = false
	cv.add_child(_eval_card)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 4)
	_eval_card.add_child(ev)
	_eval_title = UITheme.make_heading("", 17, UITheme.GREEN_SHADOW)
	ev.add_child(_eval_title)
	_eval_msg = UITheme.make_label("", 13, UITheme.TEXT_DARK)
	ev.add_child(_eval_msg)

	# "Saved to Songbook" celebration banner with a 1-tap jump into the Songbook
	_export_card = PanelContainer.new()
	_export_card.visible = false
	_export_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.SAGE_TINT, UITheme.GREEN, 14, 2, 2))
	cv.add_child(_export_card)
	var exr := BoxContainer.new()
	exr.vertical = false
	exr.add_theme_constant_override("separation", 10)
	_export_card.add_child(exr)
	var exv := VBoxContainer.new()
	exv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exv.add_theme_constant_override("separation", 2)
	exr.add_child(exv)
	_export_title = UITheme.make_heading("Saved to Songbook → My Sheet Photos!", 16, UITheme.GREEN_SHADOW)
	exv.add_child(_export_title)
	_export_msg = UITheme.make_label("", 13, UITheme.TEXT_DARK)
	exv.add_child(_export_msg)
	_export_open_btn = Button.new()
	_export_open_btn.text = "Open in Songbook →"
	_export_open_btn.custom_minimum_size = Vector2(0, 44)
	_export_open_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_export_open_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_export_open_btn.pressed.connect(func():
		if not _last_exported_song_id.is_empty():
			open_composed_song_requested.emit(_last_exported_song_id)
	)
	exr.add_child(_export_open_btn)

	# Saved Compositions Shelf
	var shelf := PanelContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shelf_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true)
	shelf_sb.content_margin_top = 12
	shelf_sb.content_margin_bottom = 12
	shelf.add_theme_stylebox_override("panel", shelf_sb)
	_composer_pane.add_child(shelf)

	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 6)
	shelf.add_child(sv)
	sv.add_child(UITheme.make_heading("My Saved Compositions (tap to load & play):", 15, UITheme.TEXT_DARK))

	# Full-width empty-state sibling outside HFlowContainer so it never crushes to 1px wide!
	_saved_empty_lbl = UITheme.make_label("No saved songs yet — compose a melody above and click Save My Song!", 13, UITheme.TEXT_MUTED)
	_saved_empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_child(_saved_empty_lbl)

	_saved_flow = HFlowContainer.new()
	_saved_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saved_flow.add_theme_constant_override("h_separation", 8)
	_saved_flow.add_theme_constant_override("v_separation", 8)
	sv.add_child(_saved_flow)

	_select_challenge("happy")
	_refresh_saved_songs()


func _build_world_pane() -> void:
	_world_pane = VBoxContainer.new()
	_world_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_pane.add_theme_constant_override("separation", 8)
	add_child(_world_pane)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var csb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true)
	csb.content_margin_top = 12
	csb.content_margin_bottom = 12
	csb.content_margin_left = 14
	csb.content_margin_right = 14
	card.add_theme_stylebox_override("panel", csb)
	_world_pane.add_child(card)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	_world_hdr = BoxContainer.new()
	_world_hdr.vertical = false
	_world_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_hdr.add_theme_constant_override("separation", 10)
	cv.add_child(_world_hdr)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	_world_hdr.add_child(hv)

	_world_title = UITheme.make_heading("", 19, UITheme.TEXT_DARK)
	hv.add_child(_world_title)
	_world_formula = UITheme.make_label("", 13, UITheme.ORANGE_SHADOW)
	hv.add_child(_world_formula)

	_world_actions = HFlowContainer.new()
	_world_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_world_actions.add_theme_constant_override("h_separation", 6)
	_world_actions.add_theme_constant_override("v_separation", 6)
	_world_hdr.add_child(_world_actions)

	var pick_scale_btn := Button.new()
	pick_scale_btn.text = "Choose Cultural Scale (9) ▾"
	pick_scale_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(pick_scale_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 13)
	pick_scale_btn.pressed.connect(func(): choose_world_scale_requested.emit(_world_scale_id))
	_world_actions.add_child(pick_scale_btn)

	var play_sc_btn := Button.new()
	play_sc_btn.text = "Play Scale"
	play_sc_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(play_sc_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
	play_sc_btn.pressed.connect(func():
		var ws: Dictionary = MusicTheory.WORLD_SCALES[_world_scale_id]
		var tim := _get_world_timbre(ws)
		AudioEngine.play_melody(MusicTheory.get_world_scale_midis(_world_scale_id, -1, true), 0.34, tim, 0.32)
	)
	_world_actions.add_child(play_sc_btn)

	var play_mel_btn := Button.new()
	play_mel_btn.text = "Play Phrase"
	play_mel_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(play_mel_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 13)
	play_mel_btn.pressed.connect(func():
		var ws: Dictionary = MusicTheory.WORLD_SCALES[_world_scale_id]
		var tim := _get_world_timbre(ws)
		AudioEngine.play_melody(ws["sample_melody"], 0.38, tim, 0.36)
	)
	_world_actions.add_child(play_mel_btn)

	var quiz_btn := Button.new()
	quiz_btn.text = "World Ear Quiz!"
	quiz_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(quiz_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	quiz_btn.pressed.connect(func():
		var lesson := Curriculum.find_lesson("world_ear_explorer", AppState.get_active_instrument())
		if not lesson.is_empty():
			start_theory_lesson.emit(lesson)
	)
	_world_actions.add_child(quiz_btn)

	# Story + compact Audition Sound dropdown
	_world_story_row = BoxContainer.new()
	_world_story_row.vertical = false
	_world_story_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_story_row.add_theme_constant_override("separation", 10)
	cv.add_child(_world_story_row)

	_world_story = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_world_story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_story_row.add_child(_world_story)

	var tim_opt := OptionButton.new()
	tim_opt.custom_minimum_size = Vector2(150, 38)
	tim_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t_choices := [["", "Sound: Signature"], ["dizi", "Sound: Dizi"], ["flute", "Sound: Flute"], ["guitar", "Sound: Guitar"], ["trumpet", "Sound: Trumpet"], ["piano", "Sound: Piano"]]
	for i in range(t_choices.size()):
		tim_opt.add_item(str(t_choices[i][1]), i)
	UITheme.style_option_button(tim_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
	tim_opt.item_selected.connect(func(idx: int):
		_world_timbre_override = str(t_choices[clampi(idx, 0, t_choices.size() - 1)][0])
		_select_world_scale(_world_scale_id)
	)
	_world_story_row.add_child(tim_opt)

	_world_staff = StaffWidget.new()
	_world_staff.custom_minimum_size = Vector2(0, 102)
	_world_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_staff.color_notes = true
	cv.add_child(_world_staff)

	_world_note_row = HFlowContainer.new()
	_world_note_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_note_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_world_note_row.add_theme_constant_override("h_separation", 6)
	_world_note_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(_world_note_row)

	_world_inst_box = VBoxContainer.new()
	_world_inst_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_inst_box.add_theme_constant_override("separation", 6)
	cv.add_child(_world_inst_box)

	_select_world_scale("chinese_gong")


func _get_world_timbre(ws: Dictionary) -> String:
	if not _world_timbre_override.is_empty():
		return _world_timbre_override
	var sig := str(ws.get("signature_inst", MusicTheory.INSTRUMENT_FLUTE))
	return InstrumentRegistry.get_module(sig).get_timbre()


func _select_world_scale(scale_id: String) -> void:
	_world_scale_id = scale_id
	var ws: Dictionary = MusicTheory.WORLD_SCALES.get(scale_id, MusicTheory.WORLD_SCALES["chinese_gong"])
	var col: Color = ws["color"]
	var tim := _get_world_timbre(ws)
	var midis := MusicTheory.get_world_scale_midis(scale_id)

	_world_title.text = "%s  —  %s" % [str(ws["culture"]), str(ws["name"])]
	_world_formula.text = "Scale Pattern: %s   |   Sound: %s" % [str(ws["formula"]), tim.capitalize()]
	_world_story.text = str(ws["story"])
	_world_staff.show_notes(midis, "treble")

	for c in _world_note_row.get_children():
		c.queue_free()
	for c in _world_inst_box.get_children():
		c.queue_free()

	# Mount the signature / selected instrument widget so learners see exact Dizi holes, Flute keys, Trumpet valves, Guitar frets, or Piano keys!
	var active_widget: Control = null
	if tim == "dizi" or tim == "flute":
		var wf := WindFingeringWidget.new()
		wf.set_instrument(MusicTheory.INSTRUMENT_DIZI if tim == "dizi" else MusicTheory.INSTRUMENT_FLUTE)
		wf.set_target_note(midis[0])
		wf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_world_inst_box.add_child(wf)
		wf.custom_minimum_size = Vector2(0, 152)
		active_widget = wf
	elif tim == "trumpet":
		var tw := TrumpetValveWidget.new()
		tw.mode = "diagram"
		tw.set_target_note(midis[0], true)
		tw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_world_inst_box.add_child(tw)
		tw.custom_minimum_size = Vector2(0, 160)
		active_widget = tw
	elif tim == "guitar":
		var gf := GuitarFretboardWidget.new()
		gf.mode = "free_play"
		gf.set_fret_window(1, 5)
		gf.chord_title = "%s Guitar Scale — Tap notes above or fret the board!" % str(ws["culture"])
		gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_world_inst_box.add_child(gf)
		gf.custom_minimum_size = Vector2(0, 200)
		active_widget = gf
	else:
		var pw := PianoWidget.new()
		pw.set_range(48, 76)
		pw.custom_minimum_size = Vector2(0, 155)
		pw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pw.set_guides(midis)
		_world_inst_box.add_child(pw)
		active_widget = pw

	for m in midis:
		var mv: int = int(m)
		var nb := Button.new()
		nb.text = MusicTheory.midi_to_full_name(mv)
		nb.custom_minimum_size = Vector2(46, 38)
		UITheme.style_button(nb, col, col.darkened(0.22), Color.WHITE, 13, 10)
		nb.pressed.connect(func():
			AudioEngine.play_note(mv, 0.75, tim, 0.9)
			if active_widget is WindFingeringWidget:
				(active_widget as WindFingeringWidget).set_target_note(mv)
			elif active_widget is TrumpetValveWidget:
				(active_widget as TrumpetValveWidget).set_target_note(mv, true)
			elif active_widget is PianoWidget:
				(active_widget as PianoWidget).flash_note(mv)
		)
		_world_note_row.add_child(nb)


func _build_path_pane() -> void:
	_path_pane = VBoxContainer.new()
	_path_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_pane.add_theme_constant_override("separation", 12)
	add_child(_path_pane)

	_lessons_box = VBoxContainer.new()
	_lessons_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lessons_box.add_theme_constant_override("separation", 12)
	_path_pane.add_child(_lessons_box)
	refresh_theory_path()


func select_subtab(tab_id: String) -> void:
	_composer.stop_playback()
	_composer_pane.visible = (tab_id == "compose")
	if _world_pane != null:
		_world_pane.visible = (tab_id == "world")
	_path_pane.visible = (tab_id == "track")
	for sid in _subtab_btns.keys():
		var e: Dictionary = _subtab_btns[sid]
		var btn: Button = e["btn"]
		UITheme.style_segmented_button(btn, sid == tab_id, e["col"], 13)
	if tab_id == "track":
		refresh_theory_path()
	_update_responsive_layout()


func _select_challenge(cid: String) -> void:
	var ch: Dictionary = CompositionEvaluator.CHALLENGES[cid]
	_challenge_title.text = str(ch["title"])
	_challenge_sub.text = str(ch["subtitle"])
	_eval_card.visible = false
	if _export_card != null:
		_export_card.visible = false
	_composer.configure_challenge(cid, false, true)

	for k in _challenge_btns.keys():
		var b: Button = _challenge_btns[k]
		var col: Color = CompositionEvaluator.CHALLENGES[k]["accent"]
		UITheme.style_segmented_button(b, k == cid, col, 13)


func _on_evaluated(res: Dictionary) -> void:
	var passed := bool(res.get("passed", false))
	_eval_card.visible = true
	if passed:
		AudioEngine.play_sfx_correct()
		celebration_requested.emit()
		if _mascot != null:
			_mascot.set_mood("excited")
		AppState.record_session_complete("compose_" + _composer.challenge_id, false, 1.0, 40, 15, AppState.get_active_instrument())
		_eval_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#EBF4EC"), UITheme.GREEN, 14, 2, 2))
		_eval_title.text = str(res["headline"]) + " (+40 XP!)"
		_eval_title.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	else:
		AudioEngine.play_sfx_wrong()
		_eval_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF5E6"), UITheme.ORANGE, 14, 2, 2))
		_eval_title.text = str(res["headline"])
		_eval_title.add_theme_color_override("font_color", UITheme.ORANGE_SHADOW)
	_eval_msg.text = str(res["feedback"])


# Persists the composed song into user://imported_songs.json (keeping its id, key, chords,
# culture & rests intact) so it appears instantly in the Songbook on all 9 instruments.
func _on_export_to_songbook(song_dict: Dictionary) -> void:
	if song_dict.is_empty():
		return
	var saved: Dictionary = SheetFileImporter.save_to_songbook(song_dict, songbook_save_path)
	var sid := str(saved.get("id", song_dict.get("id", "")))
	if sid.is_empty():
		return
	_last_exported_song_id = sid
	_eval_card.visible = false
	_export_card.visible = true
	var key_label := str(MusicTheory.get_key_signature_info(str(saved.get("key_signature", "C"))).get("label", "C Major"))
	var chord_list: Array = song_dict.get("chords", [])
	var chord_txt := ""
	for raw_c in chord_list:
		chord_txt += (" – " if not chord_txt.is_empty() else "") + str(raw_c)
	_export_msg.text = "\"%s\" is ready in %s with auto chords (%s) — play it on any instrument, in Page View, or with Two-Hand Piano!" % [
		str(saved.get("title", "My Song")), key_label, chord_txt
	]
	if _mascot != null:
		_mascot.set_mood("excited")
	celebration_requested.emit()
	open_composed_song_requested.emit(sid)


func get_last_exported_song_id() -> String:
	return _last_exported_song_id


func _refresh_saved_songs() -> void:
	for c in _saved_flow.get_children():
		c.queue_free()
	var saved := CompositionEvaluator.list_compositions()
	var is_empty := saved.is_empty()
	if _saved_empty_lbl != null:
		_saved_empty_lbl.visible = is_empty
	_saved_flow.visible = not is_empty
	if is_empty:
		return
	for comp in saved:
		var b := Button.new()
		b.text = "%s (%s)" % [str(comp.get("title", "Song")), str(comp.get("mood", "free")).capitalize()]
		b.custom_minimum_size = Vector2(0, 40)
		UITheme.style_soft_button(b, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
		var c_copy: Dictionary = comp
		b.pressed.connect(func():
			_composer.load_saved_composition(c_copy)
			_composer._toggle_play()
		)
		_saved_flow.add_child(b)


func refresh_theory_path() -> void:
	if _lessons_box == null:
		return
	for c in _lessons_box.get_children():
		c.queue_free()
	_lesson_rows.clear()

	var stack_rows := (_effective_width() < 540.0)
	for unit in Curriculum.get_theory_and_composition_units():
		var ucol: Color = unit["color"]
		var banner := PanelContainer.new()
		banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(ucol, ucol.darkened(0.18), 18, 2, 4))
		_lessons_box.add_child(banner)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		banner.add_child(bv)
		bv.add_child(UITheme.make_heading(str(unit["title"]), 19, Color.WHITE))
		bv.add_child(UITheme.make_label(str(unit["subtitle"]), 13, Color(1, 1, 1, 0.92)))

		for raw_lesson in unit["lessons"]:
			var lesson: Dictionary = raw_lesson
			var stars := AppState.get_lesson_stars(str(lesson["id"]), AppState.get_active_instrument())
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var border_c := UITheme.YELLOW if stars >= 3 else UITheme.BORDER_HAIRLINE
			card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, border_c, 16, true))
			_lessons_box.add_child(card)

			var hb := BoxContainer.new()
			hb.vertical = stack_rows
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)
			_lesson_rows.append(hb)

			var info_row := HBoxContainer.new()
			info_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_row.add_theme_constant_override("separation", 10)
			hb.add_child(info_row)

			var pill := UITheme.make_pill(str(lesson["icon"]), ucol if stars == 0 else UITheme.YELLOW, Color.WHITE, 14)
			pill.custom_minimum_size = Vector2(56, 44)
			pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info_row.add_child(pill)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lv.add_theme_constant_override("separation", 2)
			info_row.add_child(lv)

			var star_s := ""
			for s_i in range(3):
				star_s += "★" if s_i < stars else "☆"
			var tl := HBoxContainer.new()
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tl.add_theme_constant_override("separation", 8)
			lv.add_child(tl)
			var ltitle := UITheme.make_heading(str(lesson["title"]), 16, UITheme.TEXT_DARK)
			ltitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ltitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl.add_child(ltitle)
			var lst := UITheme.make_label(star_s, 14, UITheme.YELLOW_SHADOW if stars > 0 else Color("#CBD5E4"))
			lst.autowrap_mode = TextServer.AUTOWRAP_OFF
			lst.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tl.add_child(lst)
			lv.add_child(UITheme.make_label(str(lesson["subtitle"]), 13, UITheme.TEXT_MUTED))

			var btn := Button.new()
			btn.text = "REPLAY" if stars > 0 else "START"
			btn.custom_minimum_size = Vector2(96, 44)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UITheme.style_button(btn, ucol, ucol.darkened(0.2), Color.WHITE, 14)
			var lcopy: Dictionary = lesson.duplicate(true)
			btn.pressed.connect(func(): start_theory_lesson.emit(lcopy))
			hb.add_child(btn)


func stop_all() -> void:
	if _composer != null:
		_composer.stop_playback()
