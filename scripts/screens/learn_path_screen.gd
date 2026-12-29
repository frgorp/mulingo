class_name LearnPathScreen
extends VBoxContainer

# Progression-first Koriko storybook Learn Path home screen!
# Features:
#  - Calm "Up Next / Continue Journey" Hero Card with companion mascot, rank pill,
#    Daily XP Goal bar, 7-day practice dots, primary Continue CTA, and Daily Pitch CTA.
#  - Guided Path header strip with earned stars & 1-tap Free Explore mode toggle.
#  - Unit progress cards + sequential lesson states (current / completed / unlocked / locked).
#  - Responsive tablet/desktop winding path that collapses cleanly to 0-overflow mobile cards.

signal start_lesson(lesson: Dictionary)
signal start_daily_pitch
signal open_song_milestone(mode: String, song_id: String)
signal smart_review_requested

const PRACTICE_MODE_ORDER := ["touch", "mic", "midi"]
const NARROW_BREAKPOINT := 680.0
const SMALL_MOBILE_BREAKPOINT := 560.0
const VOCAL_RANGE_ORDER := ["soprano", "alto", "low"]

# Hero Card controls
var _hero_card: PanelContainer
var _hero_box: BoxContainer
var _hero_left_v: VBoxContainer
var _hero_id_row: HBoxContainer
var _hero_mascot: MascotWidget
var _hero_rank_pill: PanelContainer
var _hero_rank_lbl: Label
var _hero_goal_badge: PanelContainer
var _hero_title_lbl: Label
var _hero_unit_lbl: Label
var _daily_goal_box: BoxContainer
var _daily_goal_icon: NavIconWidget
var _daily_goal_lbl: Label
var _daily_goal_bar: ProgressBar
var _seven_day_row: HBoxContainer
var _seven_day_letters: Array[Label] = []
var _seven_day_cols: Array[VBoxContainer] = []
var _hero_cta_col: VBoxContainer
var _continue_btn: Button
var _daily_btn: Button
var _daily_btn_icon: NavIconWidget
var _daily_btn_lbl: Label
var _hero_actions_box: BoxContainer
var _review_btn: Button
var _review_due_count: int = 0
var _recommended_lesson: Dictionary = {}

# Path header strip controls
var _path_hdr_box: BoxContainer
var _path_title_lbl: Label
var _path_actions_box: HFlowContainer
var _path_stars_pill: PanelContainer
var _path_stars_lbl: Label
var _vocal_range_btn: Button
var _reading_mode_btn: Button
var _practice_mode_btn: Button
var _free_explore_btn: Button

# Dynamic units container + responsive tracking
var _units_container: VBoxContainer
var _winding_spacers: Array[Control] = []
var _lesson_roots: Array[BoxContainer] = []
var _lesson_top_rows: Array[HBoxContainer] = []
var _lesson_cta_btns: Array[Button] = []
var _lesson_badges: Array[PanelContainer] = []
var _lesson_title_lbls: Array[Label] = []
var _lesson_sub_lbls: Array[Label] = []
var _unit_hdr_boxes: Array[BoxContainer] = []
var _unit_title_lbls: Array[Label] = []
var _unit_sub_lbls: Array[Label] = []
var _milestone_boxes: Array[BoxContainer] = []
var _milestone_badges: Array[PanelContainer] = []
var _milestone_title_lbls: Array[Label] = []
var _milestone_sub_lbls: Array[Label] = []
var _milestone_cta_btns: Array[Button] = []
var _last_narrow_state: int = -1 # -1 uninitialized, 0 wide, 1 narrow


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_build_hero_card()
	_build_path_header()

	_units_container = VBoxContainer.new()
	_units_container.add_theme_constant_override("separation", 14)
	add_child(_units_container)

	resized.connect(_on_resized)
	refresh()


func _effective_width() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if size.x > 10.0:
		return minf(size.x, vp_w)
	return vp_w


func _is_narrow() -> bool:
	return _effective_width() < NARROW_BREAKPOINT


func _build_hero_card() -> void:
	_hero_card = PanelContainer.new()
	_hero_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 22, true))
	add_child(_hero_card)

	_hero_box = BoxContainer.new()
	_hero_box.vertical = false
	_hero_box.add_theme_constant_override("separation", 18)
	_hero_card.add_child(_hero_box)

	# Left column: companion + up-next lesson + daily goal bar + 7-day dots
	_hero_left_v = VBoxContainer.new()
	_hero_left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_left_v.add_theme_constant_override("separation", 12)
	_hero_box.add_child(_hero_left_v)

	_hero_id_row = HBoxContainer.new()
	_hero_id_row.add_theme_constant_override("separation", 14)
	_hero_left_v.add_child(_hero_id_row)

	_hero_mascot = MascotWidget.new()
	_hero_mascot.custom_minimum_size = Vector2(76, 76)
	_hero_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hero_id_row.add_child(_hero_mascot)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_v.add_theme_constant_override("separation", 4)
	_hero_id_row.add_child(info_v)

	var pills_row := HFlowContainer.new()
	pills_row.add_theme_constant_override("h_separation", 8)
	pills_row.add_theme_constant_override("v_separation", 6)
	info_v.add_child(pills_row)

	_hero_rank_pill = UITheme.make_pill("Piano · Starter · 0%", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
	_hero_rank_lbl = _hero_rank_pill.get_child(0) as Label
	pills_row.add_child(_hero_rank_pill)

	_hero_goal_badge = UITheme.make_pill("Daily Goal Met", UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)
	_hero_goal_badge.visible = false
	pills_row.add_child(_hero_goal_badge)

	_hero_title_lbl = UITheme.make_heading("Up Next: High vs. Low", 22, UITheme.TEXT_DARK)
	info_v.add_child(_hero_title_lbl)

	_hero_unit_lbl = UITheme.make_label("Unit 1: Sound & Pitch Explorer", 15, UITheme.TEXT_MUTED)
	info_v.add_child(_hero_unit_lbl)

	# Daily Goal + 7-Day Rhythm Strip
	var goal_wrap := VBoxContainer.new()
	goal_wrap.add_theme_constant_override("separation", 6)
	_hero_left_v.add_child(goal_wrap)

	_daily_goal_box = BoxContainer.new()
	_daily_goal_box.vertical = false
	_daily_goal_box.add_theme_constant_override("separation", 10)
	goal_wrap.add_child(_daily_goal_box)

	var goal_lbl_hb := HBoxContainer.new()
	goal_lbl_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_lbl_hb.add_theme_constant_override("separation", 6)
	_daily_goal_box.add_child(goal_lbl_hb)

	_daily_goal_icon = NavIconWidget.new()
	_daily_goal_icon.set_icon("xp", UITheme.YELLOW_SHADOW, 18.0)
	_daily_goal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_lbl_hb.add_child(_daily_goal_icon)

	_daily_goal_lbl = UITheme.make_label("Today: 0 / 50 XP", 15, UITheme.TEXT_DARK)
	_daily_goal_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	_daily_goal_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_lbl_hb.add_child(_daily_goal_lbl)

	_seven_day_row = HBoxContainer.new()
	_seven_day_row.add_theme_constant_override("separation", 6)
	_seven_day_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_goal_box.add_child(_seven_day_row)

	_daily_goal_bar = ProgressBar.new()
	_daily_goal_bar.max_value = 50.0
	_daily_goal_bar.value = 0.0
	_daily_goal_bar.show_percentage = false
	_daily_goal_bar.custom_minimum_size = Vector2(0, 14)
	UITheme.style_progress_bar(_daily_goal_bar, UITheme.YELLOW)
	goal_wrap.add_child(_daily_goal_bar)

	# Right column: primary Continue CTA + calm Daily Pitch CTA
	_hero_cta_col = VBoxContainer.new()
	_hero_cta_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hero_cta_col.custom_minimum_size = Vector2(246, 0)
	_hero_cta_col.add_theme_constant_override("separation", 10)
	_hero_box.add_child(_hero_cta_col)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE LESSON →"
	_continue_btn.custom_minimum_size = Vector2(0, 56)
	_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_continue_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 17, 16)
	_continue_btn.pressed.connect(func():
		if not _recommended_lesson.is_empty():
			start_lesson.emit(_recommended_lesson.duplicate(true))
	)
	_hero_cta_col.add_child(_continue_btn)

	# Secondary hero actions row: Daily Pitch + Smart Review (side-by-side on mid widths, stacked on phones)
	_hero_actions_box = BoxContainer.new()
	_hero_actions_box.vertical = true
	_hero_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_actions_box.add_theme_constant_override("separation", 10)
	_hero_cta_col.add_child(_hero_actions_box)

	_daily_btn = Button.new()
	_daily_btn.custom_minimum_size = Vector2(0, 48)
	_daily_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_soft_button(_daily_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 15, 14)
	_daily_btn.pressed.connect(func(): start_daily_pitch.emit())
	_hero_actions_box.add_child(_daily_btn)

	var db_hb := HBoxContainer.new()
	db_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	db_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	db_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	db_hb.add_theme_constant_override("separation", 7)
	_daily_btn.add_child(db_hb)

	_daily_btn_icon = NavIconWidget.new()
	_daily_btn_icon.set_icon("practice", UITheme.BLUE_SHADOW, 18.0)
	_daily_btn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	db_hb.add_child(_daily_btn_icon)

	_daily_btn_lbl = UITheme.make_label("Daily Pitch · 2m", 15, UITheme.BLUE_SHADOW)
	_daily_btn_lbl.add_theme_font_override("font", UITheme.get_display_font())
	_daily_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_daily_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_daily_btn_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	db_hb.add_child(_daily_btn_lbl)

	# Smart Daily Review (spaced repetition of due / rusty concepts + Call-and-Response Echo cards)
	_review_btn = Button.new()
	_review_btn.text = "Smart Review · 2m"
	_review_btn.custom_minimum_size = Vector2(0, 48)
	_review_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_review_btn.clip_text = false
	_review_btn.tooltip_text = "Spaced-repetition review of your rusty notes, chords, intervals & rhythms"
	_review_btn.pressed.connect(func():
		AudioEngine.play_sfx_tap()
		smart_review_requested.emit()
	)
	_hero_actions_box.add_child(_review_btn)
	_refresh_review_btn()


func get_smart_review_due_count() -> int:
	return _review_due_count


func _refresh_review_btn() -> void:
	if _review_btn == null:
		return
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 15
	if _review_due_count > 0:
		_review_btn.text = "Smart Review · %d due" % _review_due_count
		UITheme.style_soft_button(_review_btn, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW.darkened(0.12), fs, 14)
	else:
		_review_btn.text = "Smart Review · 2m"
		UITheme.style_soft_button(_review_btn, UITheme.PURPLE.lerp(UITheme.BG_SURFACE, 0.86), UITheme.PURPLE_SHADOW, fs, 14)
	_review_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 46)


func _cycle_practice_mode() -> void:
	var cur: String = AppState.get_practice_input_mode()
	var idx: int = PRACTICE_MODE_ORDER.find(cur)
	var next_mode: String = str(PRACTICE_MODE_ORDER[(idx + 1) % PRACTICE_MODE_ORDER.size()])
	AppState.set_practice_input_mode(next_mode)
	AudioEngine.play_sfx_tap()
	_refresh_practice_mode_btn()
	_apply_responsive_layout()


func _refresh_practice_mode_btn() -> void:
	if _practice_mode_btn == null:
		return
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 14 if small_mob else 13
	var mode: String = AppState.get_practice_input_mode()
	_practice_mode_btn.custom_minimum_size = Vector2(0, 44 if small_mob else 38)
	if mode == AppState.PRACTICE_MODE_MIC:
		_practice_mode_btn.text = "Mode: Mic ▾"
		UITheme.style_soft_button(_practice_mode_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, fs, 999)
	elif mode == AppState.PRACTICE_MODE_MIDI:
		_practice_mode_btn.text = "Mode: MIDI ▾"
		UITheme.style_soft_button(_practice_mode_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, fs, 999)
	else:
		_practice_mode_btn.text = "Mode: Touch ▾"
		UITheme.style_soft_button(_practice_mode_btn, UITheme.TEAL.lerp(UITheme.BG_SURFACE, 0.86), UITheme.TEAL_SHADOW, fs, 999)
	_practice_mode_btn.tooltip_text = "Practice Setup: %s (tap to cycle On-Screen Touch → Real Instrument Mic → MIDI Keyboard)" % AppState.get_practice_input_mode_label(mode)

func _build_path_header() -> void:
	_path_hdr_box = BoxContainer.new()
	_path_hdr_box.vertical = false
	_path_hdr_box.add_theme_constant_override("separation", 10)
	add_child(_path_hdr_box)

	var left_hb := HBoxContainer.new()
	left_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_hb.add_theme_constant_override("separation", 10)
	_path_hdr_box.add_child(left_hb)

	_path_title_lbl = UITheme.make_heading("Guided Path", 21, UITheme.TEXT_DARK)
	_path_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_path_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_hb.add_child(_path_title_lbl)

	_path_stars_pill = UITheme.make_pill("★ 0 / 0", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 14)
	_path_stars_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_path_stars_lbl = _path_stars_pill.get_child(0) as Label
	left_hb.add_child(_path_stars_pill)

	_path_actions_box = HFlowContainer.new()
	_path_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_actions_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_path_actions_box.add_theme_constant_override("h_separation", 8)
	_path_actions_box.add_theme_constant_override("v_separation", 8)
	_path_hdr_box.add_child(_path_actions_box)

	_vocal_range_btn = Button.new()
	_vocal_range_btn.text = "Voice Range: Soprano ▾"
	_vocal_range_btn.custom_minimum_size = Vector2(0, 46)
	_vocal_range_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vocal_range_btn.tooltip_text = "Tap to cycle Singing Voice Range (High / Soprano -> Mid / Alto -> Low / Tenor-Bass)"
	_vocal_range_btn.visible = false
	_vocal_range_btn.pressed.connect(_cycle_vocal_range)
	_path_actions_box.add_child(_vocal_range_btn)

	_reading_mode_btn = Button.new()
	_reading_mode_btn.text = "Reading: Guided"
	_reading_mode_btn.custom_minimum_size = Vector2(0, 44)
	_reading_mode_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reading_mode_btn.tooltip_text = "Cycle Reading Mode: Guided (Colors) -> Bridge (Black Ink) -> Sight-Read (Staff Only)"
	_reading_mode_btn.pressed.connect(func():
		AppState.set_cue_stage((AppState.get_cue_stage() + 1) % 3)
		_refresh_reading_mode_btn()
		_apply_responsive_layout()
	)
	_path_actions_box.add_child(_reading_mode_btn)

	_practice_mode_btn = Button.new()
	_practice_mode_btn.text = "Mode: Touch ▾"
	_practice_mode_btn.custom_minimum_size = Vector2(0, 44)
	_practice_mode_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_practice_mode_btn.pressed.connect(_cycle_practice_mode)
	_path_actions_box.add_child(_practice_mode_btn)

	_free_explore_btn = Button.new()
	_free_explore_btn.text = "Free Explore: OFF"
	_free_explore_btn.custom_minimum_size = Vector2(0, 44)
	_free_explore_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_free_explore_btn.pressed.connect(func():
		AppState.set_free_explore_mode(not AppState.get_free_explore_mode())
	)
	_path_actions_box.add_child(_free_explore_btn)


func _cycle_vocal_range() -> void:
	var cur_id: String = AppState.get_vocal_range_id()
	var idx: int = VOCAL_RANGE_ORDER.find(cur_id)
	var next_id: String = str(VOCAL_RANGE_ORDER[(idx + 1) % VOCAL_RANGE_ORDER.size()])
	AppState.set_vocal_range_id(next_id)
	var vr: Dictionary = MusicTheory.get_vocal_range(next_id)
	AudioEngine.play_note(int(vr.get("home_midi", 60)), 0.45, "voice", 0.72)
	_refresh_vocal_range_btn()
	_apply_responsive_layout()


func _refresh_vocal_range_btn() -> void:
	if _vocal_range_btn == null:
		return
	var is_voice: bool = (AppState.get_active_instrument() == MusicTheory.INSTRUMENT_VOICE)
	_vocal_range_btn.visible = is_voice
	if not is_voice:
		return
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var rid: String = AppState.get_vocal_range_id()
	var vr: Dictionary = MusicTheory.get_vocal_range(rid)
	var r_name: String = str(vr.get("name", "High / Soprano"))
	var r_lbl: String = str(vr.get("label", "C4 – C5")).replace(" – ", "–")
	if small_mob:
		var short_name: String = "Soprano" if rid == "soprano" else ("Alto" if rid == "alto" else "Low")
		_vocal_range_btn.text = "Voice Range: %s ▾" % short_name
	else:
		_vocal_range_btn.text = "Voice Range: %s (%s) ▾" % [r_name, r_lbl]
	_vocal_range_btn.custom_minimum_size = Vector2(0, 46 if small_mob else 40)
	UITheme.style_soft_button(_vocal_range_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 15 if small_mob else 14, 999)


func _refresh_free_explore_btn() -> void:
	if _free_explore_btn == null:
		return
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var free_explore := AppState.get_free_explore_mode()
	_free_explore_btn.text = "Free Explore: ON" if free_explore else "Free Explore: OFF"
	_free_explore_btn.custom_minimum_size = Vector2(0, 44 if small_mob else 38)
	if free_explore:
		UITheme.style_soft_button(_free_explore_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14 if small_mob else 13, 999)
	else:
		UITheme.style_soft_button(_free_explore_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 14 if small_mob else 13, 999)


func _sync_flow_min_width(flow: HFlowContainer, single_row: bool) -> void:
	if flow == null:
		return
	if not single_row:
		flow.custom_minimum_size.x = 0.0
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var h_sep: int = flow.get_theme_constant("h_separation")
	var total_w: float = 0.0
	var count: int = 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _path_header_single_row_width() -> float:
	if _path_hdr_box == null or _path_actions_box == null:
		return 0.0
	var total: float = 0.0
	if _path_title_lbl != null:
		total += _path_title_lbl.get_combined_minimum_size().x
	if _path_stars_pill != null:
		total += 10.0 + _path_stars_pill.get_combined_minimum_size().x
	var h_sep: float = float(_path_actions_box.get_theme_constant("h_separation"))
	var count: int = 0
	for child in _path_actions_box.get_children():
		if child is Control and (child as Control).visible:
			total += (child as Control).get_combined_minimum_size().x + (h_sep if count > 0 else 0.0)
			count += 1
	return total + 10.0


func _on_resized() -> void:
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var w: float = _effective_width()
	var narrow: bool = (w < NARROW_BREAKPOINT)
	var small_mob: bool = (w < SMALL_MOBILE_BREAKPOINT)
	var hide_day_letters: bool = (w < 400.0)

	add_theme_constant_override("separation", 10 if small_mob else 16)
	if _units_container != null:
		_units_container.add_theme_constant_override("separation", 10 if small_mob else 14)

	if _hero_card != null:
		var hsb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18 if small_mob else 22, true)
		if small_mob:
			hsb.content_margin_left = 14
			hsb.content_margin_right = 14
			hsb.content_margin_top = 14
			hsb.content_margin_bottom = 14
		_hero_card.add_theme_stylebox_override("panel", hsb)
	if _hero_box != null:
		_hero_box.vertical = narrow
		_hero_box.add_theme_constant_override("separation", 12 if small_mob else 18)
	if _hero_left_v != null:
		_hero_left_v.add_theme_constant_override("separation", 10 if small_mob else 12)
	if _hero_id_row != null:
		_hero_id_row.add_theme_constant_override("separation", 12 if small_mob else 14)
	if _hero_mascot != null:
		_hero_mascot.custom_minimum_size = Vector2(56, 56) if small_mob else (Vector2(60, 60) if narrow else Vector2(76, 76))
	if _hero_title_lbl != null:
		_hero_title_lbl.add_theme_font_size_override("font_size", 22)
	if _hero_unit_lbl != null:
		_hero_unit_lbl.add_theme_font_size_override("font_size", 15 if small_mob else 14)
	if _daily_goal_lbl != null:
		_daily_goal_lbl.add_theme_font_size_override("font_size", 15 if small_mob else 14)
	if _daily_goal_bar != null:
		_daily_goal_bar.custom_minimum_size = Vector2(0, 14)
	if _hero_cta_col != null:
		_hero_cta_col.custom_minimum_size = Vector2(0, 0) if narrow else Vector2(246, 0)
		_hero_cta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
		_hero_cta_col.add_theme_constant_override("separation", 10)
	if _continue_btn != null:
		_continue_btn.custom_minimum_size = Vector2(0, 56 if small_mob else 52)
		_continue_btn.add_theme_font_size_override("font_size", 17)
	if _daily_btn != null:
		_daily_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 46)
	if _hero_actions_box != null:
		# Wide: stacked inside the 246px CTA column. Mid (560-680): side-by-side full-width row. Phone: stacked.
		_hero_actions_box.vertical = small_mob or (not narrow)
		_hero_actions_box.add_theme_constant_override("separation", 10)
	_refresh_review_btn()
	if _daily_btn_lbl != null:
		_daily_btn_lbl.add_theme_font_size_override("font_size", 15)
	if _daily_goal_box != null:
		_daily_goal_box.vertical = (w < 540.0)
		_daily_goal_box.add_theme_constant_override("separation", 8 if small_mob else 10)
	if _seven_day_row != null:
		_seven_day_row.add_theme_constant_override("separation", 5 if hide_day_letters else 6)
	for dlbl in _seven_day_letters:
		if is_instance_valid(dlbl):
			dlbl.visible = not hide_day_letters
	for dcol in _seven_day_cols:
		if is_instance_valid(dcol):
			dcol.custom_minimum_size = Vector2(14, 0) if hide_day_letters else Vector2(18, 0)

	_refresh_vocal_range_btn()
	_refresh_reading_mode_btn()
	_refresh_practice_mode_btn()
	_refresh_free_explore_btn()
	var base_stack: bool = (w < 840.0) if (AppState.get_active_instrument() == MusicTheory.INSTRUMENT_VOICE) else (w < 720.0)
	var stack_path_hdr: bool = base_stack or (_path_header_single_row_width() > w - 8.0)
	if _path_hdr_box != null:
		_path_hdr_box.vertical = stack_path_hdr
		_path_hdr_box.add_theme_constant_override("separation", 8 if small_mob else 10)
	if _path_title_lbl != null:
		_path_title_lbl.add_theme_font_size_override("font_size", 21 if small_mob else 20)
	_sync_flow_min_width(_path_actions_box, not stack_path_hdr)

	for sp in _winding_spacers:
		if is_instance_valid(sp):
			sp.visible = not narrow

	for ubox in _unit_hdr_boxes:
		if is_instance_valid(ubox):
			ubox.vertical = narrow
	for ut in _unit_title_lbls:
		if is_instance_valid(ut):
			ut.add_theme_font_size_override("font_size", 20 if small_mob else 19)
	for us in _unit_sub_lbls:
		if is_instance_valid(us):
			us.add_theme_font_size_override("font_size", 15 if small_mob else 14)

	for lroot in _lesson_roots:
		if is_instance_valid(lroot):
			lroot.vertical = small_mob
			lroot.add_theme_constant_override("separation", 10 if small_mob else 14)

	for ltr in _lesson_top_rows:
		if is_instance_valid(ltr):
			ltr.add_theme_constant_override("separation", 10 if small_mob else 12)

	for lbadge in _lesson_badges:
		if is_instance_valid(lbadge):
			lbadge.custom_minimum_size = Vector2(48, 48) if small_mob else Vector2(44, 44)

	for lt in _lesson_title_lbls:
		if is_instance_valid(lt):
			lt.add_theme_font_size_override("font_size", 18 if small_mob else 17)

	for ls in _lesson_sub_lbls:
		if is_instance_valid(ls):
			ls.add_theme_font_size_override("font_size", 15 if small_mob else 13)

	for btn in _lesson_cta_btns:
		if is_instance_valid(btn):
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_END
			btn.custom_minimum_size = Vector2(0, 50) if small_mob else Vector2(108, 46)
			btn.add_theme_font_size_override("font_size", 16 if small_mob else 15)

	var stack_ms: bool = (w < 580.0)
	for mbox in _milestone_boxes:
		if is_instance_valid(mbox):
			mbox.vertical = stack_ms
	for mbadge in _milestone_badges:
		if is_instance_valid(mbadge):
			mbadge.custom_minimum_size = Vector2(48, 48) if small_mob else Vector2(44, 44)
	for mt in _milestone_title_lbls:
		if is_instance_valid(mt):
			mt.add_theme_font_size_override("font_size", 18 if small_mob else 17)
	for ms in _milestone_sub_lbls:
		if is_instance_valid(ms):
			ms.add_theme_font_size_override("font_size", 15 if small_mob else 13)

	for mbtn in _milestone_cta_btns:
		if is_instance_valid(mbtn):
			mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if stack_ms else Control.SIZE_SHRINK_END
			mbtn.custom_minimum_size = Vector2(0, 50) if stack_ms else Vector2(152, 46)
			mbtn.add_theme_font_size_override("font_size", 16 if stack_ms else 15)

	_last_narrow_state = 1 if narrow else 0


func refresh() -> void:
	var active_inst := AppState.get_active_instrument()
	var inst_info: Dictionary = InstrumentRegistry.get_module(active_inst).get_metadata()
	var inst_name := str(inst_info.get("name", "Piano"))
	var inst_col: Color = inst_info.get("color", UITheme.BLUE)

	var mastery := AppState.get_instrument_mastery(active_inst)
	var next_lesson: Dictionary = AppState.get_next_recommended_lesson(active_inst)
	_recommended_lesson = next_lesson

	var today_xp := AppState.get_today_xp()
	var daily_goal := AppState.get_daily_xp_goal()
	var goal_done := AppState.is_daily_goal_complete()
	var daily_pitch_done := AppState.is_daily_pitch_done_today()

	# Hero mascot & identity
	_hero_mascot.set_character(AppState.get_companion_id())
	_hero_mascot.set_mood("excited" if goal_done else "idle")

	var rank_pct := int(round(float(mastery.get("percent", 0.0))))
	_hero_rank_lbl.text = "%s · %s · %d%%" % [inst_name, str(mastery.get("rank_title", "Starter")), rank_pct]
	var rsb := _hero_rank_pill.get_theme_stylebox("panel") as StyleBoxFlat
	if rsb != null:
		rsb.bg_color = inst_col.lerp(UITheme.BG_SURFACE, 0.85)
	_hero_rank_lbl.add_theme_color_override("font_color", inst_col.darkened(0.24))

	_hero_goal_badge.visible = goal_done

	if not next_lesson.is_empty():
		var is_all_done := int(mastery.get("completed", 0)) >= int(mastery.get("total", 1)) and int(mastery.get("total", 0)) > 0
		_hero_title_lbl.text = ("Practice Again: %s" if is_all_done else "Up Next: %s") % str(next_lesson.get("title", "Start Learning"))
		_hero_unit_lbl.text = str(next_lesson.get("unit_title", ""))
	else:
		_hero_title_lbl.text = "Ready to Play!"
		_hero_unit_lbl.text = str(inst_info.get("tagline", ""))

	# Daily Goal Bar
	_daily_goal_bar.max_value = float(maxi(1, daily_goal))
	_daily_goal_bar.value = float(mini(today_xp, daily_goal))
	if goal_done:
		_daily_goal_icon.set_icon("check", UITheme.GREEN, 16.0)
		_daily_goal_lbl.text = "Today: %d / %d XP · Goal Met!" % [today_xp, daily_goal]
		_daily_goal_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
		UITheme.style_progress_bar(_daily_goal_bar, UITheme.GREEN)
	else:
		_daily_goal_icon.set_icon("xp", UITheme.YELLOW_SHADOW, 16.0)
		_daily_goal_lbl.text = "Today: %d / %d XP" % [today_xp, daily_goal]
		_daily_goal_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		UITheme.style_progress_bar(_daily_goal_bar, UITheme.YELLOW)

	# 7-day compact practice dots
	_rebuild_seven_day_dots()

	# Primary & Secondary Hero CTAs
	var completed_count := int(mastery.get("completed", 0))
	_continue_btn.text = "START LESSON →" if completed_count == 0 else "CONTINUE LESSON →"

	if daily_pitch_done:
		UITheme.style_soft_button(_daily_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 15, 14)
		_daily_btn_icon.set_icon("check", UITheme.GREEN, 18.0)
		_daily_btn_lbl.text = "Daily Pitch · Done"
		_daily_btn_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	else:
		UITheme.style_soft_button(_daily_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 15, 14)
		_daily_btn_icon.set_icon("practice", UITheme.BLUE_SHADOW, 18.0)
		_daily_btn_lbl.text = "Daily Pitch · 2m"
		_daily_btn_lbl.add_theme_color_override("font_color", UITheme.BLUE_SHADOW)

	# Smart Daily Review due badge (spaced repetition)
	_review_due_count = AppState.get_due_review_count(active_inst)
	_refresh_review_btn()

	# Path Header Strip
	_path_stars_lbl.text = "★ %d / %d" % [int(mastery.get("stars", 0)), int(mastery.get("max_stars", 0))]
	_refresh_vocal_range_btn()
	_refresh_reading_mode_btn()
	_refresh_practice_mode_btn()
	_refresh_free_explore_btn()

	# Rebuild Guided Curriculum Units
	_rebuild_units(active_inst)
	_apply_responsive_layout()


func _refresh_reading_mode_btn() -> void:
	if _reading_mode_btn == null:
		return
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var stage: int = AppState.get_cue_stage()
	_reading_mode_btn.text = "Reading: %s" % AppState.get_cue_stage_label(stage)
	_reading_mode_btn.custom_minimum_size = Vector2(0, 44 if small_mob else 38)
	var fs: int = 14 if small_mob else 13
	if stage == AppState.CUE_STAGE_SIGHT_READ:
		UITheme.style_soft_button(_reading_mode_btn, UITheme.PURPLE.lerp(UITheme.BG_SURFACE, 0.84), UITheme.PURPLE_SHADOW, fs, 999)
	elif stage == AppState.CUE_STAGE_BRIDGE:
		UITheme.style_soft_button(_reading_mode_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, fs, 999)
	else:
		UITheme.style_soft_button(_reading_mode_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, fs, 999)


func _rebuild_seven_day_dots() -> void:
	for c in _seven_day_row.get_children():
		c.queue_free()
	_seven_day_letters.clear()
	_seven_day_cols.clear()

	var hide_letters: bool = (_effective_width() < 400.0)
	var days := AppState.get_recent_7_days()
	for raw_d in days:
		var d: Dictionary = raw_d
		var col_v := VBoxContainer.new()
		col_v.alignment = BoxContainer.ALIGNMENT_CENTER
		col_v.add_theme_constant_override("separation", 3)
		col_v.custom_minimum_size = Vector2(14, 0) if hide_letters else Vector2(18, 0)
		_seven_day_row.add_child(col_v)
		_seven_day_cols.append(col_v)

		var met := bool(d.get("met_goal", false))
		var practiced := bool(d.get("practiced", false))
		var is_today := bool(d.get("is_today", false))

		var dot := PanelContainer.new()
		dot.custom_minimum_size = Vector2(11, 11)
		dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var dsb := StyleBoxFlat.new()
		dsb.set_corner_radius_all(999)
		dsb.anti_aliasing = true
		if met:
			dsb.bg_color = UITheme.GREEN
		elif practiced:
			dsb.bg_color = UITheme.YELLOW
		else:
			dsb.bg_color = UITheme.BG_SURFACE if is_today else Color("#E5DAC7")
		if is_today:
			dsb.set_border_width_all(2)
			dsb.border_color = UITheme.GREEN_SHADOW if met else (UITheme.ORANGE if practiced else UITheme.BLUE)
		dot.add_theme_stylebox_override("panel", dsb)
		col_v.add_child(dot)

		var day_letter := str(d.get("day_short", "M")).substr(0, 1)
		var dlbl := Label.new()
		dlbl.text = day_letter
		dlbl.visible = not hide_letters
		dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dlbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		dlbl.add_theme_font_override("font", UITheme.get_body_bold_font() if is_today else UITheme.get_body_font())
		dlbl.add_theme_font_size_override("font_size", 10)
		dlbl.add_theme_color_override("font_color", UITheme.TEXT_DARK if is_today else UITheme.TEXT_MUTED)
		col_v.add_child(dlbl)
		_seven_day_letters.append(dlbl)


func _rebuild_units(active_inst: String) -> void:
	for c in _units_container.get_children():
		c.queue_free()
	_winding_spacers.clear()
	_lesson_roots.clear()
	_lesson_top_rows.clear()
	_lesson_cta_btns.clear()
	_lesson_badges.clear()
	_lesson_title_lbls.clear()
	_lesson_sub_lbls.clear()
	_unit_hdr_boxes.clear()
	_unit_title_lbls.clear()
	_unit_sub_lbls.clear()
	_milestone_boxes.clear()
	_milestone_badges.clear()
	_milestone_title_lbls.clear()
	_milestone_sub_lbls.clear()
	_milestone_cta_btns.clear()

	var units := Curriculum.get_units_for_instrument(active_inst)
	var offset_pattern: Array[int] = [0, 1, 2, 1]

	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var ucol: Color = unit.get("color", UITheme.GREEN)
		var uprog := AppState.get_unit_progress(unit, active_inst)
		var u_mastered := bool(uprog.get("mastered", false))

		# Calm tinted Unit Header Card with crisp left color accent bar + Unit Progress Bar
		var unit_card := PanelContainer.new()
		var u_bg := ucol.lerp(UITheme.BG_SURFACE, 0.90)
		var u_border := ucol.lerp(UITheme.BORDER_HAIRLINE, 0.45)
		var u_style := UITheme.make_card_style(u_bg, u_border, 18, false)
		u_style.content_margin_left = 14
		u_style.content_margin_right = 16
		u_style.content_margin_top = 14
		u_style.content_margin_bottom = 14
		unit_card.add_theme_stylebox_override("panel", u_style)
		_units_container.add_child(unit_card)

		var u_outer := HBoxContainer.new()
		u_outer.add_theme_constant_override("separation", 12)
		unit_card.add_child(u_outer)

		var accent_bar := PanelContainer.new()
		accent_bar.custom_minimum_size = Vector2(5, 0)
		accent_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var asb := StyleBoxFlat.new()
		asb.bg_color = ucol
		asb.set_corner_radius_all(4)
		accent_bar.add_theme_stylebox_override("panel", asb)
		u_outer.add_child(accent_bar)

		var uv := VBoxContainer.new()
		uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uv.add_theme_constant_override("separation", 8)
		u_outer.add_child(uv)

		var uhdr := BoxContainer.new()
		uhdr.vertical = false
		uhdr.add_theme_constant_override("separation", 10)
		uv.add_child(uhdr)
		_unit_hdr_boxes.append(uhdr)

		var utitle_v := VBoxContainer.new()
		utitle_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		utitle_v.add_theme_constant_override("separation", 3)
		uhdr.add_child(utitle_v)

		var u_title_lbl := UITheme.make_heading(str(unit.get("title", "")), 20, UITheme.TEXT_DARK)
		utitle_v.add_child(u_title_lbl)
		_unit_title_lbls.append(u_title_lbl)

		var u_sub_lbl := UITheme.make_label(str(unit.get("subtitle", "")), 15, UITheme.TEXT_MUTED)
		utitle_v.add_child(u_sub_lbl)
		_unit_sub_lbls.append(u_sub_lbl)

		if u_mastered:
			var m_pill := UITheme.make_pill("UNIT MASTERED ★", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 13)
			m_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			m_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			uhdr.add_child(m_pill)
		else:
			var p_txt := "%d / %d lessons · %d / %d ★" % [
				int(uprog.get("completed", 0)),
				int(uprog.get("total", 0)),
				int(uprog.get("stars", 0)),
				int(uprog.get("max_stars", 0)),
			]
			var p_pill := UITheme.make_pill(p_txt, UITheme.BG_SURFACE, ucol.darkened(0.22), 13)
			p_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			p_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			uhdr.add_child(p_pill)

		var ubar := ProgressBar.new()
		ubar.max_value = 100.0
		ubar.value = float(uprog.get("percent", 0.0))
		ubar.show_percentage = false
		ubar.custom_minimum_size = Vector2(0, 10)
		UITheme.style_progress_bar(ubar, UITheme.YELLOW if u_mastered else ucol, Color("#E7DEC8"), 6)
		uv.add_child(ubar)

		# Lesson cards for this unit
		var lessons: Array = unit.get("lessons", [])
		for l_idx in range(lessons.size()):
			var lesson: Dictionary = lessons[l_idx]
			var lid := str(lesson.get("id", ""))
			var stars := AppState.get_lesson_stars(lid, active_inst)
			var pstate := AppState.get_lesson_progression_state(lid, active_inst)
			var lane_slot: int = offset_pattern[(u_idx + l_idx) % offset_pattern.size()]

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 0)
			_units_container.add_child(row)

			var left_sp := Control.new()
			left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left_sp.size_flags_stretch_ratio = 0.06 if lane_slot == 0 else (0.20 if lane_slot == 1 else 0.34)
			row.add_child(left_sp)
			_winding_spacers.append(left_sp)

			var lcard := PanelContainer.new()
			lcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lcard.size_flags_stretch_ratio = 2.6
			lcard.add_theme_stylebox_override("panel", _make_lesson_card_style(pstate, ucol))
			row.add_child(lcard)

			var right_sp := Control.new()
			right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			right_sp.size_flags_stretch_ratio = 0.34 if lane_slot == 0 else (0.20 if lane_slot == 1 else 0.06)
			row.add_child(right_sp)
			_winding_spacers.append(right_sp)

			# Responsive card root: stacks cleanly vertically on < 560px, side-by-side on tablet/desktop!
			var l_root := BoxContainer.new()
			l_root.vertical = false
			l_root.add_theme_constant_override("separation", 14)
			lcard.add_child(l_root)
			_lesson_roots.append(l_root)

			var l_content_v := VBoxContainer.new()
			l_content_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_content_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			l_content_v.add_theme_constant_override("separation", 8)
			l_root.add_child(l_content_v)

			# Top row: 48px circular badge + 18px bold lesson title + +35 XP pill
			var l_top_row := HBoxContainer.new()
			l_top_row.add_theme_constant_override("separation", 12)
			l_content_v.add_child(l_top_row)
			_lesson_top_rows.append(l_top_row)

			var step_badge: PanelContainer = _make_step_badge(pstate, l_idx + 1, ucol)
			l_top_row.add_child(step_badge)
			_lesson_badges.append(step_badge)

			var l_title_v := VBoxContainer.new()
			l_title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_title_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			l_title_v.add_theme_constant_override("separation", 4)
			l_top_row.add_child(l_title_v)

			var title_col := UITheme.TEXT_DARK if pstate != "locked" else UITheme.TEXT_MUTED.darkened(0.15)
			var ltitle := UITheme.make_heading(str(lesson.get("title", "")), 18, title_col)
			ltitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_title_v.add_child(ltitle)
			_lesson_title_lbls.append(ltitle)

			if pstate == "current" or pstate == "completed" or pstate == "locked":
				var meta_flow := HFlowContainer.new()
				meta_flow.add_theme_constant_override("h_separation", 8)
				meta_flow.add_theme_constant_override("v_separation", 4)
				l_title_v.add_child(meta_flow)
				if pstate == "current":
					meta_flow.add_child(UITheme.make_pill("UP NEXT", ucol, Color.WHITE, 12))
				elif pstate == "completed":
					var star_str := ""
					for s in range(3):
						star_str += "★" if s < stars else "☆"
					var slbl := UITheme.make_label(star_str, 15, UITheme.YELLOW_SHADOW)
					slbl.autowrap_mode = TextServer.AUTOWRAP_OFF
					meta_flow.add_child(slbl)
				elif pstate == "locked":
					var lock_lbl := UITheme.make_label("Coming up", 13, UITheme.TEXT_MUTED)
					lock_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
					meta_flow.add_child(lock_lbl)

			var xp_pill := UITheme.make_pill("+%d XP" % int(lesson.get("xp", 35)), UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 13)
			xp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			xp_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
			l_top_row.add_child(xp_pill)

			# Middle: Full-width readable 15px subtitle
			var sub_lbl := UITheme.make_label(str(lesson.get("subtitle", "")), 15, UITheme.TEXT_MUTED)
			sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_content_v.add_child(sub_lbl)
			_lesson_sub_lbls.append(sub_lbl)

			# Bottom (mobile) / Right (wide): Big thumb-friendly CTA button
			var play_btn := Button.new()
			play_btn.custom_minimum_size = Vector2(108, 50)
			play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			match pstate:
				"current":
					play_btn.text = "PLAY"
					UITheme.style_button(play_btn, ucol, ucol.darkened(0.22), Color.WHITE, 16, 14)
				"completed":
					play_btn.text = "Review"
					UITheme.style_soft_button(play_btn, UITheme.BG_SURFACE, ucol.darkened(0.20), 16, 14)
				"unlocked":
					play_btn.text = "Start"
					UITheme.style_outline_button(play_btn, ucol.lerp(UITheme.BORDER_SOFT, 0.35), ucol.darkened(0.20), 16)
				_:
					play_btn.text = "Start"
					UITheme.style_soft_button(play_btn, UITheme.BG_SURFACE, UITheme.TEXT_MUTED, 15, 14)

			var lesson_copy := lesson.duplicate(true)
			play_btn.pressed.connect(func(): start_lesson.emit(lesson_copy))
			l_root.add_child(play_btn)
			_lesson_cta_btns.append(play_btn)

		# Optional Embedded Real Song Milestone Card at the end of the Unit!
		if unit.has("song_milestone") and typeof(unit["song_milestone"]) == TYPE_DICTIONARY:
			var ms: Dictionary = unit["song_milestone"]
			var ms_mode: String = str(ms.get("mode", "songbook"))
			var ms_song_id: String = str(ms.get("song_id", ""))
			var ms_title: String = str(ms.get("title", "Milestone Song"))
			if not ms_song_id.is_empty():
				_add_song_milestone_card(ms_mode, ms_song_id, ms_title)


func _add_song_milestone_card(mode: String, song_id: String, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_units_container.add_child(row)

	var left_sp := Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sp.size_flags_stretch_ratio = 0.14
	row.add_child(left_sp)
	_winding_spacers.append(left_sp)

	var mcard := PanelContainer.new()
	mcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mcard.size_flags_stretch_ratio = 2.6
	var msb := UITheme.make_card_style(UITheme.GOLD_TINT, UITheme.YELLOW.lerp(UITheme.BORDER_SOFT, 0.35), 18, true)
	msb.set_border_width_all(2)
	msb.border_width_bottom = 3
	msb.content_margin_left = 14
	msb.content_margin_right = 14
	msb.content_margin_top = 12
	msb.content_margin_bottom = 12
	mcard.add_theme_stylebox_override("panel", msb)
	row.add_child(mcard)

	var right_sp := Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.size_flags_stretch_ratio = 0.14
	row.add_child(right_sp)
	_winding_spacers.append(right_sp)

	var mbox := BoxContainer.new()
	mbox.vertical = false
	mbox.add_theme_constant_override("separation", 12)
	mcard.add_child(mbox)
	_milestone_boxes.append(mbox)

	var info_hb := HBoxContainer.new()
	info_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_hb.add_theme_constant_override("separation", 12)
	mbox.add_child(info_hb)

	var icon_badge := PanelContainer.new()
	icon_badge.custom_minimum_size = Vector2(48, 48)
	icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var isb := StyleBoxFlat.new()
	isb.bg_color = UITheme.ROSE if mode == "karaoke" else (UITheme.RED if mode == "pop" else UITheme.ORANGE)
	isb.set_corner_radius_all(999)
	isb.anti_aliasing = true
	isb.set_content_margin_all(0)
	icon_badge.add_theme_stylebox_override("panel", isb)
	info_hb.add_child(icon_badge)
	_milestone_badges.append(icon_badge)

	var ic_center := CenterContainer.new()
	ic_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_badge.add_child(ic_center)

	var ic := NavIconWidget.new()
	ic.set_icon("songs", Color.WHITE, 23.0)
	ic_center.add_child(ic)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 5)
	info_hb.add_child(tv)

	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 6)
	pills.add_theme_constant_override("v_separation", 4)
	tv.add_child(pills)
	var badge_pill_txt: String = "KARAOKE MILESTONE" if mode == "karaoke" else "REAL SONG MILESTONE"
	var mode_pill_txt: String = "Singing Karaoke" if mode == "karaoke" else ("Pop Band Stage" if mode == "pop" else "Global Songbook")
	pills.add_child(UITheme.make_pill(badge_pill_txt, (UITheme.ROSE if mode == "karaoke" else UITheme.RED).lerp(UITheme.BG_SURFACE, 0.85), UITheme.ROSE_SHADOW if mode == "karaoke" else UITheme.RED_SHADOW, 12))
	pills.add_child(UITheme.make_pill(mode_pill_txt, UITheme.BG_SURFACE, UITheme.TEXT_MUTED, 12))

	var t_lbl := UITheme.make_heading(title, 18, UITheme.TEXT_DARK)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(t_lbl)
	_milestone_title_lbls.append(t_lbl)

	var sub_txt: String = "Sing along with live pitch contour, lyrics & trouble-note coaching!" if mode == "karaoke" else ("Jam with live backing drums, chords & key transposer!" if mode == "pop" else "Put your skills to work playing a real song from the sheet!")
	var ms_sub_lbl := UITheme.make_label(sub_txt, 15, UITheme.TEXT_MUTED)
	tv.add_child(ms_sub_lbl)
	_milestone_sub_lbls.append(ms_sub_lbl)

	var play_song_btn := Button.new()
	play_song_btn.text = "SING NOW →" if mode == "karaoke" else "PLAY SONG →"
	play_song_btn.custom_minimum_size = Vector2(152, 50)
	play_song_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(play_song_btn, UITheme.ROSE if mode == "karaoke" else UITheme.RED, UITheme.ROSE_SHADOW if mode == "karaoke" else UITheme.RED_SHADOW, Color.WHITE, 16, 14)
	var m_copy := mode
	var s_copy := song_id
	play_song_btn.pressed.connect(func(): open_song_milestone.emit(m_copy, s_copy))
	mbox.add_child(play_song_btn)
	_milestone_cta_btns.append(play_song_btn)


func _make_lesson_card_style(pstate: String, ucol: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat
	match pstate:
		"current":
			sb = UITheme.make_card_style(UITheme.BG_SURFACE, ucol, 18, true)
			sb.set_border_width_all(2)
			sb.border_width_bottom = 3
		"completed":
			sb = UITheme.make_card_style(UITheme.GOLD_TINT, UITheme.YELLOW.lerp(UITheme.BORDER_HAIRLINE, 0.45), 18, true)
		"unlocked":
			sb = UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true)
		_:
			sb = UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 18, false)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _make_step_badge(pstate: String, step_num: int, ucol: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(48, 48)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(999)
	sb.anti_aliasing = true
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(center)

	match pstate:
		"completed":
			sb.bg_color = UITheme.SAGE_TINT
			sb.border_color = UITheme.GREEN.lerp(UITheme.BORDER_HAIRLINE, 0.4)
			sb.set_border_width_all(1)
			var ic := NavIconWidget.new()
			ic.set_icon("check", UITheme.GREEN, 24.0)
			center.add_child(ic)
		"current":
			sb.bg_color = ucol
			var ic := NavIconWidget.new()
			ic.set_icon("play", Color.WHITE, 21.0)
			center.add_child(ic)
		"unlocked":
			sb.bg_color = ucol.lerp(UITheme.BG_SURFACE, 0.84)
			sb.border_color = ucol.lerp(UITheme.BORDER_HAIRLINE, 0.45)
			sb.set_border_width_all(1)
			var num_lbl := Label.new()
			num_lbl.text = str(step_num)
			num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			num_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			num_lbl.add_theme_font_override("font", UITheme.get_display_font())
			num_lbl.add_theme_font_size_override("font_size", 18)
			num_lbl.add_theme_color_override("font_color", ucol.darkened(0.22))
			center.add_child(num_lbl)
		_:
			sb.bg_color = UITheme.BG_SURFACE
			sb.border_color = UITheme.BORDER_HAIRLINE
			sb.set_border_width_all(1)
			var ic := NavIconWidget.new()
			ic.set_icon("lock", UITheme.TEXT_MUTED, 20.0)
			center.add_child(ic)

	badge.add_theme_stylebox_override("panel", sb)
	return badge
