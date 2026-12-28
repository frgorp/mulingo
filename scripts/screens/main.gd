extends Control

# Main application shell for Mulingo:
# - Responsive layout adapting smoothly across Desktop (Windows/macOS/Linux) and Android (Portrait/Tablet)
# - Top HUD bar: Kid Profile switcher, Active Instrument badge, Streak, XP, Gems, Mute toggle
# - Bottom Navigation Bar: Learn Map, Daily Pitch, Practice Studio, Badges
# - Full-screen overlays for Lesson Sessions & Kid Profile Picker + Celebration Confetti!

var _active_nav: String = "learn"
var _profile_btn: Button
var _inst_btn: Button
var _inst_btn_icon: InstrumentIconWidget
var _inst_btn_lbl: Label
var _inst_popover: Control
var _inst_popover_card: PanelContainer
var _inst_popover_list: GridContainer
var _streak_lbl: Label
var _xp_lbl: Label
var _gems_lbl: Label
var _mute_btn: Button

var _content_margin: MarginContainer
var _learn_screen: LearnPathScreen
var _songs_hub: SongsHubScreen
var _pop_screen: PopStageScreen
var _songbook_screen: SongbookScreen
var _daily_screen: DailyPitchScreen
var _theory_screen: TheoryScreen
var _duet_screen: DuetScreen
var _karaoke_screen: KaraokeScreen
var _studio_screen: PracticeStudioScreen
var _badges_screen: BadgesScreen
var _nav_btns: Dictionary = {}

var _lesson_overlay: LessonSessionScreen
var _profile_overlay: ProfileScreen
var _song_picker_dialog: SongPickerDialog
var _import_dialog: SheetMusicImportDialog
var _picker_target: String = "" # "songbook", "pop", "duet", "world"
var _confetti: CelebrationParticles


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	AppState.state_changed.connect(_refresh_hud_and_screens)
	resized.connect(_update_responsive_width)
	_update_responsive_width()
	_select_nav("learn")
	_refresh_hud_and_screens()


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_v := VBoxContainer.new()
	main_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_v.add_theme_constant_override("separation", 0)
	add_child(main_v)

	# --- TOP HUD BAR ---
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 0, 0, 2))
	main_v.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_hb)

	var brand := UITheme.make_label("MULINGO", 22, UITheme.RED)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_hb.add_child(brand)

	_profile_btn = Button.new()
	_profile_btn.text = "Player"
	UITheme.style_outline_button(_profile_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_profile_btn.pressed.connect(_open_profile_screen)
	top_hb.add_child(_profile_btn)

	# Duolingo-style compact Instrument Flag Picker right in the top HUD bar!
	_inst_btn = Button.new()
	_inst_btn.custom_minimum_size = Vector2(128, 38)
	_inst_btn.tooltip_text = "Switch Instrument"
	UITheme.style_outline_button(_inst_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_inst_btn.pressed.connect(_toggle_instrument_popover)
	top_hb.add_child(_inst_btn)

	var ib_hb := HBoxContainer.new()
	ib_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ib_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ib_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib_hb.add_theme_constant_override("separation", 7)
	_inst_btn.add_child(ib_hb)

	_inst_btn_icon = InstrumentIconWidget.new()
	_inst_btn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib_hb.add_child(_inst_btn_icon)

	_inst_btn_lbl = UITheme.make_label("Piano ▾", 14, UITheme.TEXT_DARK)
	_inst_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_inst_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inst_btn_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib_hb.add_child(_inst_btn_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(spacer)

	var streak_p := UITheme.make_pill("Streak 0", UITheme.ORANGE, Color.WHITE, 13)
	_streak_lbl = streak_p.get_child(0) as Label
	top_hb.add_child(streak_p)

	var xp_p := UITheme.make_pill("0 XP", UITheme.YELLOW, UITheme.TEXT_DARK, 13)
	_xp_lbl = xp_p.get_child(0) as Label
	top_hb.add_child(xp_p)

	var gems_p := UITheme.make_pill("25 Gems", UITheme.BLUE, Color.WHITE, 13)
	_gems_lbl = gems_p.get_child(0) as Label
	top_hb.add_child(gems_p)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX ON"
	UITheme.style_outline_button(_mute_btn, UITheme.BORDER_SOFT, UITheme.TEXT_MUTED, 13)
	_mute_btn.pressed.connect(_toggle_mute)
	top_hb.add_child(_mute_btn)

	# --- SCROLLABLE RESPONSIVE CONTENT ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_v.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_content_margin = MarginContainer.new()
	_content_margin.add_theme_constant_override("margin_left", 20)
	_content_margin.add_theme_constant_override("margin_right", 20)
	_content_margin.add_theme_constant_override("margin_top", 14)
	_content_margin.add_theme_constant_override("margin_bottom", 18)
	center.add_child(_content_margin)

	var screens_box := VBoxContainer.new()
	screens_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_margin.add_child(screens_box)

	_learn_screen = LearnPathScreen.new()
	_learn_screen.start_lesson.connect(_launch_lesson)
	_learn_screen.start_daily_pitch.connect(func(): _launch_daily_pitch("mixed"))
	screens_box.add_child(_learn_screen)

	_songs_hub = SongsHubScreen.new()
	_songs_hub.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_songs_hub)
	_pop_screen = _songs_hub.pop_screen
	_songbook_screen = _songs_hub.songbook_screen
	_songbook_screen.choose_song_requested.connect(func(cur_id: String):
		_picker_target = "songbook"
		_song_picker_dialog.open_for_songbook(cur_id)
	)
	_songbook_screen.import_sheet_requested.connect(func():
		_songs_hub.stop_all()
		_import_dialog.open_dialog()
	)
	_pop_screen.choose_song_requested.connect(func(cur_id: String):
		_picker_target = "pop"
		_song_picker_dialog.open_for_pop(cur_id)
	)

	_daily_screen = DailyPitchScreen.new()
	_daily_screen.launch_daily_pitch.connect(_launch_daily_pitch)
	screens_box.add_child(_daily_screen)

	_theory_screen = TheoryScreen.new()
	_theory_screen.start_theory_lesson.connect(_launch_lesson)
	_theory_screen.choose_world_scale_requested.connect(func(cur_id: String):
		_picker_target = "world"
		_song_picker_dialog.open_for_world_scales(cur_id)
	)
	_theory_screen.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_theory_screen)

	_duet_screen = DuetScreen.new()
	_duet_screen.choose_duet_requested.connect(func(cur_id: String):
		_picker_target = "duet"
		_song_picker_dialog.open_for_duet(cur_id)
	)
	_duet_screen.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_duet_screen)

	_karaoke_screen = KaraokeScreen.new()
	_karaoke_screen.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_karaoke_screen)

	_studio_screen = PracticeStudioScreen.new()
	screens_box.add_child(_studio_screen)

	_badges_screen = BadgesScreen.new()
	screens_box.add_child(_badges_screen)

	# --- BOTTOM NAVIGATION BAR ---
	var bottom_bar := PanelContainer.new()
	bottom_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.BORDER_SOFT, 0, 2, 0))
	main_v.add_child(bottom_bar)

	var nav_hb := HBoxContainer.new()
	nav_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hb.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(nav_hb)

	var nav_items := [
		{"id": "learn", "label": "Learn", "color": UITheme.GREEN, "shadow": UITheme.GREEN_SHADOW},
		{"id": "pop", "label": "Songs", "color": UITheme.YELLOW, "shadow": UITheme.YELLOW_SHADOW},
		{"id": "daily", "label": "Daily", "color": UITheme.BLUE, "shadow": UITheme.BLUE_SHADOW},
		{"id": "theory", "label": "Theory", "color": UITheme.TEAL, "shadow": UITheme.TEAL_SHADOW},
		{"id": "duet", "label": "Duet", "color": UITheme.RED, "shadow": UITheme.RED_SHADOW},
		{"id": "karaoke", "label": "Karaoke", "color": UITheme.ROSE, "shadow": UITheme.ROSE_SHADOW},
		{"id": "studio", "label": "Studio", "color": UITheme.PURPLE, "shadow": UITheme.PURPLE_SHADOW},
		{"id": "badges", "label": "Badges", "color": UITheme.ORANGE, "shadow": UITheme.ORANGE_SHADOW},
	]
	for item in nav_items:
		var b := Button.new()
		b.text = item["label"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 50)
		var nid: String = item["id"]
		b.pressed.connect(func(): _select_nav(nid))
		_nav_btns[nid] = {"btn": b, "color": item["color"], "shadow": item["shadow"]}
		nav_hb.add_child(b)

	# --- COMPACT INSTRUMENT PICKER POPOVER (Duolingo language-flag style) ---
	_inst_popover = Control.new()
	_inst_popover.visible = false
	add_child(_inst_popover)
	_inst_popover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.1, 0.14, 0.22, 0.25)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_inst_popover.visible = false
	)
	_inst_popover.add_child(backdrop)

	_inst_popover_card = PanelContainer.new()
	_inst_popover_card.position = Vector2(180, 58)
	_inst_popover_card.custom_minimum_size = Vector2(590, 0)
	_inst_popover_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color.WHITE, UITheme.BORDER_SOFT, 18, 2, 5))
	_inst_popover.add_child(_inst_popover_card)

	var pop_v := VBoxContainer.new()
	pop_v.add_theme_constant_override("separation", 8)
	_inst_popover_card.add_child(pop_v)

	var pop_hdr := UITheme.make_label("Switch Instrument (9 Instruments)", 15, UITheme.TEXT_MUTED)
	pop_hdr.autowrap_mode = TextServer.AUTOWRAP_OFF
	pop_v.add_child(pop_hdr)

	_inst_popover_list = GridContainer.new()
	_inst_popover_list.columns = 2
	_inst_popover_list.add_theme_constant_override("h_separation", 8)
	_inst_popover_list.add_theme_constant_override("v_separation", 6)
	pop_v.add_child(_inst_popover_list)

	# --- FULL-SCREEN OVERLAYS ---
	_lesson_overlay = LessonSessionScreen.new()
	_lesson_overlay.visible = false
	_lesson_overlay.session_closed.connect(func(_done: bool):
		_lesson_overlay.visible = false
		_refresh_hud_and_screens()
	)
	_lesson_overlay.celebration_requested.connect(func(): _confetti.burst())
	add_child(_lesson_overlay)
	_lesson_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_profile_overlay = ProfileScreen.new()
	_profile_overlay.visible = false
	_profile_overlay.closed.connect(func():
		_profile_overlay.visible = false
		_refresh_hud_and_screens()
	)
	add_child(_profile_overlay)
	_profile_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_song_picker_dialog = SongPickerDialog.new()
	_song_picker_dialog.item_selected.connect(_on_picker_item_selected)
	_song_picker_dialog.import_requested.connect(func():
		_songs_hub.stop_all()
		_import_dialog.open_dialog()
	)
	add_child(_song_picker_dialog)

	_import_dialog = SheetMusicImportDialog.new()
	_import_dialog.song_imported.connect(func(song: Dictionary):
		_select_nav("pop")
		_songs_hub.select_mode("songbook")
		_songbook_screen._select_song(str(song["id"]))
		_confetti.burst()
	)
	add_child(_import_dialog)

	_confetti = CelebrationParticles.new()
	add_child(_confetti)
	_confetti.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _update_responsive_width() -> void:
	if _content_margin == null:
		return
	# Tablet-first wide canvas (up to 1140px on tablets/desktop; gracefully shrinks for phones)
	var target_w := minf(maxf(340.0, size.x - 24.0), 1140.0)
	_content_margin.custom_minimum_size = Vector2(target_w, 0)


func _toggle_instrument_popover() -> void:
	_inst_popover.visible = not _inst_popover.visible
	if _inst_popover.visible:
		_rebuild_instrument_popover()
		var anchor_x := clampf(_inst_btn.global_position.x, 12.0, maxf(12.0, size.x - 610.0))
		var anchor_y := _inst_btn.global_position.y + _inst_btn.size.y + 8.0
		_inst_popover_card.position = Vector2(anchor_x, anchor_y)


func _rebuild_instrument_popover() -> void:
	for c in _inst_popover_list.get_children():
		c.queue_free()
	var active_inst := AppState.get_active_instrument()
	for iid in MusicTheory.INSTRUMENT_ORDER:
		var inst_key: String = str(iid)
		var info: Dictionary = MusicTheory.INSTRUMENTS[inst_key]
		var is_sel: bool = (inst_key == active_inst)
		var row_btn := Button.new()
		row_btn.custom_minimum_size = Vector2(285, 52)
		if is_sel:
			UITheme.style_button(row_btn, Color("#F6EFE2"), info["color"], UITheme.TEXT_DARK, 15, 14)
		else:
			UITheme.style_outline_button(row_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		var mg := MarginContainer.new()
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override("margin_left", 10)
		mg.add_theme_constant_override("margin_right", 10)
		mg.add_child(hb)
		row_btn.add_child(mg)

		var ic := InstrumentIconWidget.new()
		ic.set_instrument(iid)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 1)
		hb.add_child(tv)

		var nm := UITheme.make_label(str(info["name"]), 15, UITheme.TEXT_DARK)
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nm)

		var tag := UITheme.make_label(str(info["tagline"]), 11, UITheme.TEXT_MUTED)
		tag.autowrap_mode = TextServer.AUTOWRAP_OFF
		tag.clip_text = true
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(tag)

		if is_sel:
			var chk := UITheme.make_pill("ACTIVE", info["color"], Color.WHITE, 11)
			chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(chk)

		var chosen_id: String = iid
		row_btn.pressed.connect(func():
			AppState.set_active_instrument(chosen_id)
			var sample_midi := 60
			if chosen_id == MusicTheory.INSTRUMENT_GUITAR:
				sample_midi = 52
			elif chosen_id == MusicTheory.INSTRUMENT_UKULELE:
				sample_midi = 69
			elif chosen_id == MusicTheory.INSTRUMENT_VIOLIN:
				sample_midi = 69
			elif chosen_id == MusicTheory.INSTRUMENT_CELLO:
				sample_midi = 48
			elif chosen_id == MusicTheory.INSTRUMENT_FLUTE or chosen_id == MusicTheory.INSTRUMENT_DIZI:
				sample_midi = 74
			elif chosen_id == MusicTheory.INSTRUMENT_TRUMPET:
				sample_midi = 65
			AudioEngine.play_note(sample_midi, 0.45, str(info["timbre"]))
			_inst_popover.visible = false
			if _active_nav == "studio":
				_studio_screen.select_studio_tab(chosen_id)
			_refresh_hud_and_screens()
		)
		_inst_popover_list.add_child(row_btn)


func _select_nav(nav_id: String) -> void:
	_inst_popover.visible = false
	_songs_hub.stop_all()
	_daily_screen.stop_mic_test()
	_theory_screen.stop_all()
	_duet_screen.stop_duet()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	_active_nav = nav_id

	_learn_screen.visible = (nav_id == "learn")
	_songs_hub.visible = (nav_id == "pop")
	_daily_screen.visible = (nav_id == "daily")
	_theory_screen.visible = (nav_id == "theory")
	_duet_screen.visible = (nav_id == "duet")
	_karaoke_screen.visible = (nav_id == "karaoke")
	_studio_screen.visible = (nav_id == "studio")
	_badges_screen.visible = (nav_id == "badges")

	if nav_id == "studio":
		_studio_screen.select_studio_tab(AppState.get_active_instrument())
	elif nav_id == "pop":
		_songs_hub.refresh()

	for nid in _nav_btns.keys():
		var entry: Dictionary = _nav_btns[nid]
		var btn: Button = entry["btn"]
		if nid == nav_id:
			var tcol := UITheme.TEXT_DARK if nid == "pop" else Color.WHITE
			UITheme.style_button(btn, entry["color"], entry["shadow"], tcol, 14)
		else:
			UITheme.style_outline_button(btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)

	_refresh_hud_and_screens()


func _refresh_hud_and_screens() -> void:
	var p := AppState.get_active_profile()
	var av := AppState.get_avatar_info(str(p.get("avatar", "pip")))
	var inst_id := AppState.get_active_instrument()
	var inst_info: Dictionary = MusicTheory.INSTRUMENTS.get(inst_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])

	_profile_btn.text = "[%s] %s" % [av["glyph"], str(p.get("name", "Player"))]
	_inst_btn_icon.set_instrument(inst_id)
	_inst_btn_lbl.text = "%s ▾" % str(inst_info["name"])
	UITheme.style_outline_button(_inst_btn, inst_info["color"], UITheme.TEXT_DARK, 14)

	_streak_lbl.text = "Streak %d" % int(p.get("streak", 0))
	_xp_lbl.text = "%d XP" % int(p.get("xp", 0))
	_gems_lbl.text = "%d Gems" % int(p.get("gems", 0))

	_learn_screen.refresh()
	_songs_hub.refresh()
	_daily_screen.refresh()
	_theory_screen.refresh_theory_path()
	_badges_screen.refresh()


func _on_picker_item_selected(item_id: String) -> void:
	match _picker_target:
		"songbook":
			_songbook_screen._select_song(item_id)
		"pop":
			_pop_screen._select_song(item_id)
		"duet":
			_duet_screen._select_song(item_id)
		"world":
			_theory_screen._select_world_scale(item_id)


func _open_profile_screen() -> void:
	_songs_hub.stop_all()
	_daily_screen.stop_mic_test()
	_theory_screen.stop_all()
	_duet_screen.stop_duet()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	_profile_overlay.refresh()
	_profile_overlay.visible = true


func _toggle_mute() -> void:
	AudioEngine.set_muted(not AudioEngine.is_muted())
	_mute_btn.text = "MUTED" if AudioEngine.is_muted() else "SFX ON"


func _launch_lesson(lesson: Dictionary) -> void:
	_songs_hub.stop_all()
	_daily_screen.stop_mic_test()
	_theory_screen.stop_all()
	_duet_screen.stop_duet()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	var inst_id := AppState.get_active_instrument()
	var exs := ExerciseGenerator.generate_for_lesson(lesson, inst_id, AppState.get_vocal_range_id())
	_lesson_overlay.visible = true
	_lesson_overlay.start_session(
		str(lesson["id"]),
		str(lesson["title"]),
		exs,
		false,
		int(lesson.get("xp", 35)),
		int(lesson.get("gems", 15)),
		inst_id
	)


func _launch_daily_pitch(mode: String) -> void:
	_songs_hub.stop_all()
	_daily_screen.stop_mic_test()
	_theory_screen.stop_all()
	_duet_screen.stop_duet()
	_karaoke_screen.stop_karaoke()
	_studio_screen.stop_all_mics()
	var inst_id := AppState.get_active_instrument()
	var exs := ExerciseGenerator.generate_daily_pitch(mode, inst_id, AppState.get_vocal_range_id())
	var xp := 55 if mode == "mic" else (50 if mode == "mixed" else 45)
	_lesson_overlay.visible = true
	_lesson_overlay.start_session(
		"daily_pitch_" + mode,
		"Daily Pitch Training (%s)" % mode.capitalize(),
		exs,
		true,
		xp,
		20,
		inst_id
	)
