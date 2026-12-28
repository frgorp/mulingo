class_name TheoryScreen
extends VBoxContainer

# Dedicated Music Theory & Composition Hub!
# Combines:
#  1. Structured Music Theory -> Songwriting curriculum (Steps/Half-Steps -> Major/Minor Moods ->
#     Tension/Resolution -> Chords & Harmony -> Guided Melody Composition lessons!)
#  2. Interactive Composition Studio ("Create a Happy / Sad / Festive / Spooky Melody!" + Saved Songs)

signal start_theory_lesson(lesson: Dictionary)
signal celebration_requested

var _subtab_btns: Dictionary = {}
var _mascot: MascotWidget
var _composer_pane: VBoxContainer
var _world_pane: VBoxContainer
var _path_pane: VBoxContainer

var _world_scale_id: String = "chinese_gong"
var _world_scale_btns: Dictionary = {}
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
var _saved_flow: HFlowContainer
var _lessons_box: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 14)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	add_child(hdr)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(72, 72)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mascot.set_character("bramble")
	_mascot.set_mood("thinking")
	hdr.add_child(_mascot)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tv)
	tv.add_child(UITheme.make_label("Music Theory & Song Composition", 22, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Learn how music works — then compose Happy, Sad, Festive, or Spooky melodies!", 13, UITheme.TEXT_MUTED))

	# Compact inline sub-tab switcher in header for maximum tablet workspace!
	var sub_row := HBoxContainer.new()
	sub_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_row.add_theme_constant_override("separation", 8)
	hdr.add_child(sub_row)

	for st in [
		{"id": "compose", "label": "Melody Composer", "col": UITheme.PURPLE, "sh": UITheme.PURPLE_SHADOW},
		{"id": "world", "label": "World Scales", "col": UITheme.RED, "sh": UITheme.RED_SHADOW},
		{"id": "track", "label": "Theory Path", "col": UITheme.TEAL, "sh": UITheme.TEAL_SHADOW},
	]:
		var b := Button.new()
		b.text = st["label"]
		b.custom_minimum_size = Vector2(154, 42)
		var sid: String = st["id"]
		b.pressed.connect(func(): select_subtab(sid))
		_subtab_btns[sid] = {"btn": b, "col": st["col"], "sh": st["sh"]}
		sub_row.add_child(b)

	_build_composer_pane()
	_build_world_pane()
	_build_path_pane()
	select_subtab("compose")


func _build_composer_pane() -> void:
	_composer_pane = VBoxContainer.new()
	_composer_pane.add_theme_constant_override("separation", 12)
	add_child(_composer_pane)

	# Challenge selector pills (Happy, Sad, Festive, Spooky, Free)
	var ch_flow := HFlowContainer.new()
	ch_flow.add_theme_constant_override("h_separation", 8)
	ch_flow.add_theme_constant_override("v_separation", 8)
	_composer_pane.add_child(ch_flow)

	for cid in CompositionEvaluator.CHALLENGE_ORDER:
		var ch: Dictionary = CompositionEvaluator.CHALLENGES[cid]
		var b := Button.new()
		var short_lbl := str(cid).capitalize() + " Melody" if cid != "free" else "Free Songwriter"
		b.text = short_lbl
		var ch_id: String = cid
		b.pressed.connect(func(): _select_challenge(ch_id))
		_challenge_btns[cid] = b
		ch_flow.add_child(b)

	# Composer Card
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.PURPLE, 18, 2, 4))
	_composer_pane.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	_challenge_title = UITheme.make_label("Compose a Happy Melody!", 20, UITheme.TEXT_DARK)
	cv.add_child(_challenge_title)
	_challenge_sub = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	cv.add_child(_challenge_sub)

	_composer = MelodyComposerWidget.new()
	_composer.composition_evaluated.connect(_on_evaluated)
	_composer.composition_saved.connect(func(_c): _refresh_saved_songs())
	cv.add_child(_composer)

	# Teacher Evaluation Banner
	_eval_card = PanelContainer.new()
	_eval_card.visible = false
	cv.add_child(_eval_card)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 4)
	_eval_card.add_child(ev)
	_eval_title = UITheme.make_label("", 18, UITheme.GREEN_SHADOW)
	ev.add_child(_eval_title)
	_eval_msg = UITheme.make_label("", 14, UITheme.TEXT_DARK)
	ev.add_child(_eval_msg)

	# Saved Compositions Shelf
	var shelf := PanelContainer.new()
	shelf.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_composer_pane.add_child(shelf)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	shelf.add_child(sv)
	sv.add_child(UITheme.make_label("My Saved Compositions (tap to load & play):", 16, UITheme.TEXT_DARK))
	_saved_flow = HFlowContainer.new()
	_saved_flow.add_theme_constant_override("h_separation", 8)
	_saved_flow.add_theme_constant_override("v_separation", 8)
	sv.add_child(_saved_flow)

	_select_challenge("happy")
	_refresh_saved_songs()


func _build_world_pane() -> void:
	_world_pane = VBoxContainer.new()
	_world_pane.add_theme_constant_override("separation", 6)
	add_child(_world_pane)

	var btn_flow := HFlowContainer.new()
	btn_flow.add_theme_constant_override("h_separation", 6)
	btn_flow.add_theme_constant_override("v_separation", 5)
	_world_pane.add_child(btn_flow)

	for wid in MusicTheory.WORLD_SCALE_ORDER:
		var wkey: String = str(wid)
		var ws: Dictionary = MusicTheory.WORLD_SCALES[wkey]
		var b := Button.new()
		b.text = "%s: %s" % [str(ws["culture"]), str(ws["name"]).split(" (")[0]]
		b.pressed.connect(func(): _select_world_scale(wkey))
		_world_scale_btns[wkey] = b
		btn_flow.add_child(b)

	var card := PanelContainer.new()
	var csb := UITheme.make_panel_style(UITheme.BG_CARD, UITheme.RED, 16, 2, 3)
	csb.content_margin_top = 8
	csb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", csb)
	_world_pane.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	cv.add_child(hdr)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	hdr.add_child(hv)

	_world_title = UITheme.make_label("", 20, UITheme.TEXT_DARK)
	hv.add_child(_world_title)
	_world_formula = UITheme.make_label("", 13, UITheme.ORANGE_SHADOW)
	hv.add_child(_world_formula)

	var play_sc_btn := Button.new()
	play_sc_btn.text = "Play Scale"
	play_sc_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(play_sc_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	play_sc_btn.pressed.connect(func():
		var ws: Dictionary = MusicTheory.WORLD_SCALES[_world_scale_id]
		var tim := _get_world_timbre(ws)
		AudioEngine.play_melody(MusicTheory.get_world_scale_midis(_world_scale_id, -1, true), 0.34, tim, 0.32)
	)
	hdr.add_child(play_sc_btn)

	var play_mel_btn := Button.new()
	play_mel_btn.text = "Play Cultural Phrase"
	play_mel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(play_mel_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	play_mel_btn.pressed.connect(func():
		var ws: Dictionary = MusicTheory.WORLD_SCALES[_world_scale_id]
		var tim := _get_world_timbre(ws)
		AudioEngine.play_melody(ws["sample_melody"], 0.38, tim, 0.36)
	)
	hdr.add_child(play_mel_btn)

	var quiz_btn := Button.new()
	quiz_btn.text = "World Ear Quiz!"
	quiz_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(quiz_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	quiz_btn.pressed.connect(func():
		var lesson := Curriculum.find_lesson("world_ear_explorer", AppState.get_active_instrument())
		if not lesson.is_empty():
			start_theory_lesson.emit(lesson)
	)
	hdr.add_child(quiz_btn)

	_world_story = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	cv.add_child(_world_story)

	# Audition instrument switcher row
	var tim_row := HFlowContainer.new()
	tim_row.add_theme_constant_override("h_separation", 6)
	tim_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(tim_row)
	var tlbl := UITheme.make_label("Listen With:", 13, UITheme.TEXT_MUTED)
	tlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tim_row.add_child(tlbl)
	for tpair in [["", "Signature Instrument"], ["dizi", "Dizi"], ["flute", "Flute"], ["guitar", "Guitar"], ["trumpet", "Trumpet"], ["piano", "Piano"]]:
		var tid: String = str(tpair[0])
		var tb := Button.new()
		tb.text = str(tpair[1])
		UITheme.style_outline_button(tb, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)
		tb.pressed.connect(func():
			_world_timbre_override = tid
			_select_world_scale(_world_scale_id)
		)
		tim_row.add_child(tb)

	_world_staff = StaffWidget.new()
	_world_staff.custom_minimum_size = Vector2(280, 88)
	_world_staff.color_notes = true
	cv.add_child(_world_staff)

	_world_note_row = HFlowContainer.new()
	_world_note_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_world_note_row.add_theme_constant_override("h_separation", 6)
	_world_note_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(_world_note_row)

	_world_inst_box = VBoxContainer.new()
	_world_inst_box.add_theme_constant_override("separation", 6)
	cv.add_child(_world_inst_box)

	_select_world_scale("chinese_gong")


func _get_world_timbre(ws: Dictionary) -> String:
	if not _world_timbre_override.is_empty():
		return _world_timbre_override
	var sig := str(ws.get("signature_inst", MusicTheory.INSTRUMENT_FLUTE))
	return str(MusicTheory.INSTRUMENTS.get(sig, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_FLUTE])["timbre"])


func _select_world_scale(scale_id: String) -> void:
	_world_scale_id = scale_id
	var ws: Dictionary = MusicTheory.WORLD_SCALES.get(scale_id, MusicTheory.WORLD_SCALES["chinese_gong"])
	var col: Color = ws["color"]
	var tim := _get_world_timbre(ws)
	var midis := MusicTheory.get_world_scale_midis(scale_id)

	for wid in _world_scale_btns.keys():
		var b: Button = _world_scale_btns[wid]
		var wcol: Color = MusicTheory.WORLD_SCALES[wid]["color"]
		if wid == scale_id:
			UITheme.style_button(b, wcol, wcol.darkened(0.22), Color.WHITE, 12, 10)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 12)

	_world_title.text = "%s  —  %s" % [str(ws["culture"]), str(ws["name"])]
	_world_formula.text = "Scale Pattern: %s   |   Sound: %s" % [str(ws["formula"]), tim.capitalize()]
	_world_story.text = str(ws["story"])
	_world_staff.show_notes(midis, "treble")

	for c in _world_note_row.get_children():
		c.queue_free()
	for c in _world_inst_box.get_children():
		c.queue_free()

	# Mount the signature / selected instrument widget so kids see exact Dizi holes, Flute keys, Trumpet valves, Guitar frets, or Piano keys!
	var active_widget: Control = null
	if tim == "dizi" or tim == "flute":
		var wf := WindFingeringWidget.new()
		wf.set_instrument(MusicTheory.INSTRUMENT_DIZI if tim == "dizi" else MusicTheory.INSTRUMENT_FLUTE)
		wf.set_target_note(midis[0])
		_world_inst_box.add_child(wf)
		active_widget = wf
	elif tim == "trumpet":
		var tw := TrumpetValveWidget.new()
		tw.mode = "diagram"
		tw.set_target_note(midis[0], true)
		_world_inst_box.add_child(tw)
		active_widget = tw
	elif tim == "guitar":
		var gf := GuitarFretboardWidget.new()
		gf.mode = "free_play"
		gf.set_fret_window(1, 5)
		gf.custom_minimum_size = Vector2(280, 200)
		gf.chord_title = "%s Guitar Scale — Tap notes above or fret the board!" % str(ws["culture"])
		_world_inst_box.add_child(gf)
		active_widget = gf
	else:
		var pw := PianoWidget.new()
		pw.set_range(48, 76)
		pw.custom_minimum_size = Vector2(320, 155)
		pw.set_guides(midis)
		_world_inst_box.add_child(pw)
		active_widget = pw

	for m in midis:
		var mv: int = int(m)
		var nb := Button.new()
		nb.text = MusicTheory.midi_to_full_name(mv)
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
	_path_pane.add_theme_constant_override("separation", 14)
	add_child(_path_pane)

	_lessons_box = VBoxContainer.new()
	_lessons_box.add_theme_constant_override("separation", 14)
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
		if sid == tab_id:
			UITheme.style_button(btn, e["col"], e["sh"], Color.WHITE, 15)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	if tab_id == "track":
		refresh_theory_path()


func _select_challenge(cid: String) -> void:
	var ch: Dictionary = CompositionEvaluator.CHALLENGES[cid]
	_challenge_title.text = str(ch["title"])
	_challenge_sub.text = str(ch["subtitle"])
	_eval_card.visible = false
	_composer.configure_challenge(cid, false, true)

	for k in _challenge_btns.keys():
		var b: Button = _challenge_btns[k]
		var col: Color = CompositionEvaluator.CHALLENGES[k]["accent"]
		if k == cid:
			UITheme.style_button(b, col, col.darkened(0.22), Color.WHITE, 14)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)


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


func _refresh_saved_songs() -> void:
	for c in _saved_flow.get_children():
		c.queue_free()
	var saved := CompositionEvaluator.list_compositions()
	if saved.is_empty():
		_saved_flow.add_child(UITheme.make_label("No saved songs yet — compose a melody above and click Save My Song!", 13, UITheme.TEXT_MUTED))
		return
	for comp in saved:
		var b := Button.new()
		b.text = "%s (%s)" % [str(comp.get("title", "Song")), str(comp.get("mood", "free")).capitalize()]
		UITheme.style_outline_button(b, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
		var c_copy := comp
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

	for unit in Curriculum.get_theory_and_composition_units():
		var ucol: Color = unit["color"]
		var banner := PanelContainer.new()
		banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(ucol, ucol.darkened(0.18), 18, 2, 4))
		_lessons_box.add_child(banner)

		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		banner.add_child(bv)
		bv.add_child(UITheme.make_label(str(unit["title"]), 20, Color.WHITE))
		bv.add_child(UITheme.make_label(str(unit["subtitle"]), 14, Color(1, 1, 1, 0.92)))

		for lesson in unit["lessons"]:
			var stars := AppState.get_lesson_stars(str(lesson["id"]))
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.YELLOW if stars >= 3 else UITheme.BORDER_SOFT, 16, 2, 3))
			_lessons_box.add_child(card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)

			var pill := UITheme.make_pill(str(lesson["icon"]), ucol if stars == 0 else UITheme.YELLOW, Color.WHITE, 15)
			pill.custom_minimum_size = Vector2(62, 46)
			pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(pill)

			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(lv)

			var star_s := ""
			for s_i in range(3):
				star_s += "★" if s_i < stars else "☆"
			var tl := HBoxContainer.new()
			tl.add_theme_constant_override("separation", 8)
			lv.add_child(tl)
			var ltitle := UITheme.make_label(str(lesson["title"]), 17, UITheme.TEXT_DARK)
			ltitle.autowrap_mode = TextServer.AUTOWRAP_OFF
			tl.add_child(ltitle)
			var lst := UITheme.make_label(star_s, 15, UITheme.YELLOW_SHADOW if stars > 0 else Color("#CBD5E4"))
			lst.autowrap_mode = TextServer.AUTOWRAP_OFF
			tl.add_child(lst)
			lv.add_child(UITheme.make_label(str(lesson["subtitle"]), 13, UITheme.TEXT_MUTED))

			var btn := Button.new()
			btn.text = "REPLAY" if stars > 0 else "START"
			btn.custom_minimum_size = Vector2(102, 44)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UITheme.style_button(btn, ucol, ucol.darkened(0.2), Color.WHITE, 15)
			var lcopy: Dictionary = lesson.duplicate(true)
			btn.pressed.connect(func(): start_theory_lesson.emit(lcopy))
			hb.add_child(btn)


func stop_all() -> void:
	if _composer != null:
		_composer.stop_playback()
