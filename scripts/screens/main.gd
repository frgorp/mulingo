extends Control

# Main application shell for Mulingo:
# - Responsive 5-destination navigation shell:
#     * Tablet (>= 880px) & Desktop (>= 1240px): Left Navigation Rail + Slim Top HUD Bar
#     * Mobile (< 880px): Compact Top HUD Bar + 5-tab Bottom Navigation Bar
# - Consolidated Hubs: Learn, Songs (Songbook/Pop/Karaoke/Duet), Practice (Daily Pitch/Sight-Read/Studio),
#   Create (Theory/Composer/World Scales), Progress (Badges & Mastery)
# - Responsive Instrument Switcher Popover, Onboarding, Lesson, Profile, Song Picker & OMR Modals
# - Desktop keyboard shortcuts (1-5 to switch destinations, Esc to dismiss instrument popover)

const NAV_DESTINATIONS := [
	{"id": "learn", "label": "Learn", "icon": "learn", "accent": UITheme.GREEN},
	{"id": "songs", "label": "Songs", "icon": "songs", "accent": UITheme.RED},
	{"id": "practice", "label": "Practice", "icon": "practice", "accent": UITheme.BLUE},
	{"id": "create", "label": "Create", "icon": "create", "accent": UITheme.TEAL},
	{"id": "progress", "label": "Progress", "icon": "progress", "accent": UITheme.ORANGE},
]

var _active_nav: String = "learn"

# Shell layout containers
var _side_rail: PanelContainer
var _rail_profile_btn: Button
var _rail_avatar: AvatarBadgeWidget
var _rail_profile_lbl: Label

var _top_bar: PanelContainer
var _top_hb: HBoxContainer
var _top_spacer: Control
var _profile_btn: Button
var _top_avatar: AvatarBadgeWidget
var _top_profile_lbl: Label

var _inst_btn: Button
var _inst_btn_icon: InstrumentIconWidget
var _inst_btn_lbl: Label

var _inst_popover: Control
var _inst_popover_card: PanelContainer
var _inst_popover_hdr_lbl: Label
var _inst_popover_count_lbl: Label
var _inst_popover_scroll: ScrollContainer
var _inst_popover_list: GridContainer

var _connected_window: Window = null
var _safe_insets: Dictionary = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
var _lesson_safe_bg: ColorRect
var _recovering_touch: bool = false

var _midi_pill: PanelContainer
var _midi_lbl: Label
var _midi_was_connected: bool = false
var _midi_auto_mode_allowed: bool = true
var _midi_auto_switched: bool = false
var _last_seen_practice_mode: String = ""

var _xp_pill: PanelContainer
var _xp_icon: NavIconWidget
var _xp_lbl: Label

var _streak_pill: PanelContainer
var _streak_icon: NavIconWidget
var _streak_lbl: Label

var _gems_pill: PanelContainer
var _gems_icon: NavIconWidget
var _gems_lbl: Label

var _mute_btn: Button
var _mute_icon: NavIconWidget

var _content_scroll: ScrollContainer
var _content_margin: MarginContainer
var _bottom_bar: PanelContainer

# Screens (preserving all member variable names for tests & screenshot harness)
var _learn_screen: LearnPathScreen
var _songs_hub: SongsHubScreen
var _songbook_screen: SongbookScreen
var _pop_screen: PopStageScreen
var _karaoke_screen: KaraokeScreen
var _duet_screen: DuetScreen
var _practice_hub: PracticeHubScreen
var _daily_screen: DailyPitchScreen
var _sprint_screen: SightReadingSprintScreen
var _studio_screen: PracticeStudioScreen
var _theory_screen: TheoryScreen
var _badges_screen: BadgesScreen

# Nav button registries keyed by canonical destination id ("learn", "songs", "practice", "create", "progress")
var _nav_btns: Dictionary = {}        # id -> {rail_btn, rail_icon, rail_lbl, bot_btn, bot_icon, bot_lbl, accent, icon_id}

# Full-screen overlays & dialogs
var _lesson_overlay: LessonSessionScreen
var _profile_overlay: ProfileScreen
var _song_picker_dialog: SongPickerDialog
var _import_dialog: SheetMusicImportDialog
var _onboarding_overlay: OnboardingOverlay
var _picker_target: String = "" # "songbook", "pop", "duet", "world"
var _confetti: CelebrationParticles


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Godot 4.3 Android workaround (Issue #58932): low_processor_mode can freeze the EGL/touch
	# loop after pulling down the notification shade or swiping down on Android. Keep it enabled
	# on desktop platforms (60x idle CPU savings) and disable it cleanly on Android.
	if OS.get_name() == "Android":
		OS.low_processor_usage_mode = false
		_style_android_system_bars()
	_connected_window = get_window()
	_apply_display_scale_and_safe_area()
	_build_shell()
	_configure_all_scroll_containers(self)
	AppState.state_changed.connect(_refresh_hud_and_screens)
	if not MidiInputEngine.devices_changed.is_connected(_on_midi_devices_signal):
		MidiInputEngine.devices_changed.connect(_on_midi_devices_signal)
	if _connected_window != null and not _connected_window.size_changed.is_connected(_on_window_size_changed):
		_connected_window.size_changed.connect(_on_window_size_changed)
	resized.connect(_update_responsive_layout)
	_apply_display_scale_and_safe_area()
	_update_responsive_layout()
	call_deferred("_on_window_size_changed")
	_select_nav("learn")
	_refresh_hud_and_screens()

	# Show first-run welcome onboarding on fresh profiles (never in headless tests or when suppressed)
	if not AppState.is_onboarding_completed() \
		and DisplayServer.get_name() != "headless" \
		and not OS.get_cmdline_user_args().has("--no-onboarding"):
		_onboarding_overlay.open()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_recover_android_touch_state(false)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_recover_android_touch_state(true)


func _input(event: InputEvent) -> void:
	# Android ACTION_CANCEL fires when the OS intercepts a downward swipe (notification shade /
	# system gesture). Immediately reset stuck focus & ScrollContainer drag state so input never locks!
	if _recovering_touch:
		return
	if event is InputEventScreenTouch:
		var tev := event as InputEventScreenTouch
		if tev.canceled:
			_recover_android_touch_state(false, false)


func _style_android_system_bars() -> void:
	if Engine.has_singleton("MulingoAndroidAuth"):
		var plugin := Engine.get_singleton("MulingoAndroidAuth")
		if plugin != null and plugin.has_method("style_system_bars"):
			plugin.call("style_system_bars")


func _configure_all_scroll_containers(root_node: Node, inside_scroll: bool = false) -> void:
	if root_node == null:
		return
	var next_inside := inside_scroll
	if root_node is ScrollContainer:
		UITheme.configure_touch_scroll(root_node as ScrollContainer)
		next_inside = true
	elif inside_scroll and root_node is PanelContainer and root_node.get_script() == null:
		# Decorative card PanelContainers default to MOUSE_FILTER_STOP in Godot 4, which traps
		# touch-scroll swipes on Android (Issues #65992 / #95532). PASS lets swipes flow smoothly.
		var pc := root_node as PanelContainer
		if pc.mouse_filter == Control.MOUSE_FILTER_STOP:
			pc.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in root_node.get_children():
		_configure_all_scroll_containers(child, next_inside)


func _cancel_all_scroll_drags(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is ScrollContainer:
		var sc := root_node as ScrollContainer
		if sc.is_inside_tree():
			# Halt any stuck C++ ScrollContainer drag/deceleration and force Viewport to drop
			# stale mouse_focus on sc without invoking non-GDScript _gui_input directly.
			sc.set_process_internal(false)
			sc.notification(Control.NOTIFICATION_MOUSE_EXIT)
			var prev_mf := sc.mouse_filter
			sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sc.mouse_filter = prev_mf
	for child in root_node.get_children():
		_cancel_all_scroll_drags(child)


func _recover_android_touch_state(is_resume: bool, push_cancel_touch: bool = true) -> void:
	if _recovering_touch or not is_inside_tree():
		return
	_recovering_touch = true
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
		if push_cancel_touch:
			# Dispatch a real canceled touch-up through Viewport so C++ ScrollContainer::_cancel_drag()
			# and Viewport's internal touch tracker unconditionally clear any stuck finger state.
			var cancel_ev := InputEventScreenTouch.new()
			cancel_ev.index = 0
			cancel_ev.pressed = false
			cancel_ev.canceled = true
			cancel_ev.position = Vector2.ZERO
			vp.push_input(cancel_ev)
	Input.flush_buffered_events()
	_cancel_all_scroll_drags(self)
	if not is_resume and _inst_popover != null and _inst_popover.visible:
		_inst_popover.visible = false
	_recovering_touch = false
	if is_resume:
		call_deferred("_on_window_size_changed")
		queue_redraw()


func _exit_tree() -> void:
	if AppState.state_changed.is_connected(_refresh_hud_and_screens):
		AppState.state_changed.disconnect(_refresh_hud_and_screens)
	if MidiInputEngine.devices_changed.is_connected(_on_midi_devices_signal):
		MidiInputEngine.devices_changed.disconnect(_on_midi_devices_signal)
	if _connected_window != null and is_instance_valid(_connected_window) and _connected_window.size_changed.is_connected(_on_window_size_changed):
		_connected_window.size_changed.disconnect(_on_window_size_changed)
	_connected_window = null


func get_safe_insets() -> Dictionary:
	return _safe_insets.duplicate()


func _on_window_size_changed() -> void:
	_apply_display_scale_and_safe_area()
	_update_responsive_layout()


func _apply_display_scale_and_safe_area() -> void:
	var is_headless := DisplayServer.get_name() == "headless"
	var win := get_window()
	var phys_size: Vector2i = DisplayServer.window_get_size() if not is_headless else (win.size if win != null else Vector2i(1280, 800))
	if phys_size.x <= 0 or phys_size.y <= 0:
		phys_size = win.size if win != null else Vector2i(1280, 800)
	var screen_size: Vector2i = DisplayServer.screen_get_size() if not is_headless else Vector2i.ZERO
	var is_mobile_os := OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]
	var scale_factor: float = win.content_scale_factor if win != null else 1.0

	if not is_headless and win != null:
		var cli_scale: float = 0.0
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--scale="):
				cli_scale = float(arg.substr("--scale=".length()))
		var target: float = cli_scale
		if target <= 0.05:
			var dpi: int = DisplayServer.screen_get_dpi()
			var os_scale: float = DisplayServer.screen_get_scale()
			# Use stable hardware screen_size on mobile so transient status-bar/keyboard resizes
			# never mutate content_scale_factor mid-touch!
			var scale_basis: Vector2i = screen_size if (is_mobile_os and screen_size.x > 0 and screen_size.y > 0) else phys_size
			target = UITheme.compute_auto_scale_factor(
				scale_basis, dpi, os_scale, is_mobile_os, AppState.get_ui_scale_multiplier()
			)
		if win.content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		if absf(win.content_scale_factor - target) > 0.02:
			win.content_scale_factor = target
		scale_factor = win.content_scale_factor

	if is_mobile_os and not is_headless:
		var used_native_insets := false
		if OS.get_name() == "Android" and Engine.has_singleton("MulingoAndroidAuth"):
			var plugin := Engine.get_singleton("MulingoAndroidAuth")
			if plugin != null and plugin.has_method("get_window_safe_insets"):
				var raw_insets: Variant = plugin.call("get_window_safe_insets")
				if (raw_insets is PackedInt32Array or raw_insets is Array) and raw_insets.size() >= 4:
					var sf: float = scale_factor if scale_factor > 0.01 else 1.0
					_safe_insets = {
						"left": clampf(float(raw_insets[0]) / sf, 0.0, 64.0),
						"top": clampf(float(raw_insets[1]) / sf, 0.0, 56.0),
						"right": clampf(float(raw_insets[2]) / sf, 0.0, 64.0),
						"bottom": clampf(float(raw_insets[3]) / sf, 0.0, 44.0),
					}
					used_native_insets = true
		if not used_native_insets:
			var safe_rect := DisplayServer.get_display_safe_area()
			_safe_insets = UITheme.compute_safe_area_insets(phys_size, safe_rect, scale_factor, screen_size)
	else:
		_safe_insets = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	_apply_safe_area_to_overlays()


func _apply_safe_area_to_overlays() -> void:
	var st: float = float(_safe_insets.get("top", 0.0))
	var sb: float = float(_safe_insets.get("bottom", 0.0))
	var sl: float = float(_safe_insets.get("left", 0.0))
	var sr: float = float(_safe_insets.get("right", 0.0))

	if _profile_overlay != null:
		if _profile_overlay.has_method("set_safe_insets"):
			_profile_overlay.call("set_safe_insets", _safe_insets)
		else:
			_profile_overlay.offset_left = sl
			_profile_overlay.offset_top = st
			_profile_overlay.offset_right = -sr
			_profile_overlay.offset_bottom = -sb

	if _lesson_overlay != null:
		_lesson_overlay.offset_left = sl
		_lesson_overlay.offset_top = st
		_lesson_overlay.offset_right = -sr
		_lesson_overlay.offset_bottom = -sb

	if _onboarding_overlay != null:
		if _onboarding_overlay.has_method("set_safe_insets"):
			_onboarding_overlay.call("set_safe_insets", _safe_insets)
		else:
			_onboarding_overlay.offset_left = sl
			_onboarding_overlay.offset_top = st
			_onboarding_overlay.offset_right = -sr
			_onboarding_overlay.offset_bottom = -sb


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.ctrl_pressed or kev.alt_pressed or kev.meta_pressed:
		return

	if kev.keycode == KEY_ESCAPE and _inst_popover != null and _inst_popover.visible:
		_inst_popover.visible = false
		get_viewport().set_input_as_handled()
		return

	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if _has_blocking_overlay_visible():
		return

	var target_nav := ""
	match kev.keycode:
		KEY_1:
			target_nav = "learn"
		KEY_2:
			target_nav = "songs"
		KEY_3:
			target_nav = "practice"
		KEY_4:
			target_nav = "create"
		KEY_5:
			target_nav = "progress"
	if not target_nav.is_empty():
		_select_nav(target_nav)
		get_viewport().set_input_as_handled()


func _has_blocking_overlay_visible() -> bool:
	for ov in [_lesson_overlay, _profile_overlay, _song_picker_dialog, _import_dialog, _onboarding_overlay]:
		if ov != null and ov.visible:
			return true
	return false


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG_MAIN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_hb := HBoxContainer.new()
	root_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_hb.add_theme_constant_override("separation", 0)
	add_child(root_hb)

	# --- LEFT NAVIGATION RAIL (Tablet >= 880px & Desktop >= 1240px) ---
	_build_side_rail(root_hb)

	# --- MAIN COLUMN: SLIM TOP BAR + CONTENT SCROLL + MOBILE BOTTOM BAR ---
	var main_v := VBoxContainer.new()
	main_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_theme_constant_override("separation", 0)
	root_hb.add_child(main_v)

	_build_top_bar(main_v)
	_build_content_area(main_v)
	_build_bottom_bar(main_v)
	_build_instrument_popover()
	_build_overlays()


func _build_side_rail(parent: Control) -> void:
	_side_rail = PanelContainer.new()
	_side_rail.custom_minimum_size = Vector2(172, 0)
	_side_rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rail_sb := StyleBoxFlat.new()
	rail_sb.bg_color = UITheme.BG_SURFACE
	rail_sb.border_color = UITheme.BORDER_HAIRLINE
	rail_sb.border_width_right = 1
	rail_sb.content_margin_left = 12
	rail_sb.content_margin_right = 12
	rail_sb.content_margin_top = 16
	rail_sb.content_margin_bottom = 14
	_side_rail.add_theme_stylebox_override("panel", rail_sb)
	parent.add_child(_side_rail)

	var rail_v := VBoxContainer.new()
	rail_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_v.add_theme_constant_override("separation", 6)
	_side_rail.add_child(rail_v)

	# Brand header
	var brand_pad := MarginContainer.new()
	brand_pad.add_theme_constant_override("margin_left", 6)
	brand_pad.add_theme_constant_override("margin_right", 4)
	brand_pad.add_theme_constant_override("margin_bottom", 10)
	rail_v.add_child(brand_pad)

	var brand_v := VBoxContainer.new()
	brand_v.add_theme_constant_override("separation", 1)
	brand_pad.add_child(brand_v)

	var brand_lbl := UITheme.make_heading("MULINGO", 22, UITheme.RED)
	brand_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	brand_v.add_child(brand_lbl)

	var tag_lbl := UITheme.make_label("Music Studio", 12, UITheme.TEXT_MUTED)
	tag_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	brand_v.add_child(tag_lbl)

	# 5 vertical destination buttons
	for raw_item in NAV_DESTINATIONS:
		var item: Dictionary = raw_item
		var nid: String = str(item["id"])
		var accent: Color = item["accent"] as Color
		var icon_id: String = str(item["icon"])

		var btn := Button.new()
		btn.text = ""
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(func(): _select_nav(nid))
		rail_v.add_child(btn)

		var pad := MarginContainer.new()
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 10)
		pad.add_theme_constant_override("margin_right", 10)
		btn.add_child(pad)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		pad.add_child(hb)

		var ic := NavIconWidget.new()
		ic.set_icon(icon_id, UITheme.TEXT_MUTED, 20.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)

		var lbl := Label.new()
		lbl.text = str(item["label"])
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", UITheme.get_display_medium_font())
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		hb.add_child(lbl)

		_nav_btns[nid] = {
			"rail_btn": btn,
			"rail_icon": ic,
			"rail_lbl": lbl,
			"bot_btn": null,
			"bot_icon": null,
			"bot_lbl": null,
			"accent": accent,
			"icon_id": icon_id,
		}

	var rail_spacer := Control.new()
	rail_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_v.add_child(rail_spacer)

	var div := ColorRect.new()
	div.color = UITheme.BORDER_HAIRLINE
	div.custom_minimum_size = Vector2(0, 1)
	rail_v.add_child(div)

	# Bottom Profile & Settings row button
	_rail_profile_btn = Button.new()
	_rail_profile_btn.text = ""
	_rail_profile_btn.tooltip_text = "Profiles & Settings"
	_rail_profile_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rail_profile_btn.custom_minimum_size = Vector2(0, 52)
	UITheme.style_nav_button(_rail_profile_btn, false, UITheme.BLUE)
	_rail_profile_btn.pressed.connect(_open_profile_screen)
	rail_v.add_child(_rail_profile_btn)

	var rp_pad := MarginContainer.new()
	rp_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rp_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp_pad.add_theme_constant_override("margin_left", 6)
	rp_pad.add_theme_constant_override("margin_right", 6)
	_rail_profile_btn.add_child(rp_pad)

	var rp_hb := HBoxContainer.new()
	rp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp_hb.add_theme_constant_override("separation", 8)
	rp_pad.add_child(rp_hb)

	_rail_avatar = AvatarBadgeWidget.new()
	_rail_avatar.set_avatar("pip", 32.0)
	_rail_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rp_hb.add_child(_rail_avatar)

	_rail_profile_lbl = Label.new()
	_rail_profile_lbl.text = "Player"
	_rail_profile_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_rail_profile_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rail_profile_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rail_profile_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rail_profile_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_profile_lbl.add_theme_font_override("font", UITheme.get_display_font())
	_rail_profile_lbl.add_theme_font_size_override("font_size", 14)
	_rail_profile_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	rp_hb.add_child(_rail_profile_lbl)

	var gear := NavIconWidget.new()
	gear.set_icon("settings", UITheme.TEXT_MUTED, 16.0)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rp_hb.add_child(gear)


func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_theme_stylebox_override("panel", _make_top_bar_style(false))
	parent.add_child(_top_bar)

	_top_hb = HBoxContainer.new()
	_top_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_hb.add_theme_constant_override("separation", 8)
	_top_bar.add_child(_top_hb)

	# Compact Profile button (shown on compact/mobile < 880px when Left Rail is hidden)
	_profile_btn = Button.new()
	_profile_btn.text = ""
	_profile_btn.tooltip_text = "Profiles & Settings"
	_profile_btn.custom_minimum_size = Vector2(40, 38)
	_profile_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_profile_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 14)
	_profile_btn.pressed.connect(_open_profile_screen)
	_top_hb.add_child(_profile_btn)

	var pb_hb := HBoxContainer.new()
	pb_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb_hb.add_theme_constant_override("separation", 6)
	_profile_btn.add_child(pb_hb)

	_top_avatar = AvatarBadgeWidget.new()
	_top_avatar.set_avatar("pip", 28.0)
	_top_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb_hb.add_child(_top_avatar)

	_top_profile_lbl = Label.new()
	_top_profile_lbl.text = "Player"
	_top_profile_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_top_profile_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_top_profile_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_profile_lbl.add_theme_font_override("font", UITheme.get_display_font())
	_top_profile_lbl.add_theme_font_size_override("font_size", 13)
	_top_profile_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_top_profile_lbl.visible = false
	pb_hb.add_child(_top_profile_lbl)

	# Duolingo-style compact Instrument Switcher pill
	_inst_btn = Button.new()
	_inst_btn.text = ""
	_inst_btn.custom_minimum_size = Vector2(138, 38)
	_inst_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inst_btn.tooltip_text = "Switch Instrument"
	UITheme.style_outline_button(_inst_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_inst_btn.pressed.connect(_toggle_instrument_popover)
	_top_hb.add_child(_inst_btn)

	var ib_pad := MarginContainer.new()
	ib_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ib_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib_pad.add_theme_constant_override("margin_left", 8)
	ib_pad.add_theme_constant_override("margin_right", 8)
	ib_pad.add_theme_constant_override("margin_top", 2)
	ib_pad.add_theme_constant_override("margin_bottom", 3)
	_inst_btn.add_child(ib_pad)

	var ib_hb := HBoxContainer.new()
	ib_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ib_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ib_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib_hb.add_theme_constant_override("separation", 6)
	ib_pad.add_child(ib_hb)

	_inst_btn_icon = InstrumentIconWidget.new()
	_inst_btn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib_hb.add_child(_inst_btn_icon)

	_inst_btn_lbl = Label.new()
	_inst_btn_lbl.text = "Piano ▾"
	_inst_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_inst_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_inst_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inst_btn_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inst_btn_lbl.add_theme_font_override("font", UITheme.get_display_font())
	_inst_btn_lbl.add_theme_font_size_override("font_size", 14)
	_inst_btn_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	ib_hb.add_child(_inst_btn_lbl)

	_top_spacer = Control.new()
	_top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_hb.add_child(_top_spacer)

	# Sleek compact MIDI Connected pill (warm sage tint, green dot + "MIDI", visible only when a device is connected)
	_midi_pill = PanelContainer.new()
	_midi_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var midi_sb := StyleBoxFlat.new()
	midi_sb.bg_color = Color("#EAF5EB")
	midi_sb.border_color = Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.35)
	midi_sb.set_border_width_all(1)
	midi_sb.set_corner_radius_all(999)
	midi_sb.anti_aliasing = true
	midi_sb.content_margin_left = 9
	midi_sb.content_margin_right = 9
	midi_sb.content_margin_top = 5
	midi_sb.content_margin_bottom = 5
	_midi_pill.add_theme_stylebox_override("panel", midi_sb)

	var midi_hb := HBoxContainer.new()
	midi_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	midi_hb.add_theme_constant_override("separation", 5)
	_midi_pill.add_child(midi_hb)

	var midi_dot := PanelContainer.new()
	midi_dot.custom_minimum_size = Vector2(8, 8)
	midi_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	midi_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = UITheme.GREEN
	dot_sb.set_corner_radius_all(4)
	dot_sb.anti_aliasing = true
	midi_dot.add_theme_stylebox_override("panel", dot_sb)
	midi_hb.add_child(midi_dot)

	_midi_lbl = Label.new()
	_midi_lbl.text = "MIDI"
	_midi_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_midi_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_midi_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_midi_lbl.add_theme_font_override("font", UITheme.get_display_font())
	_midi_lbl.add_theme_font_size_override("font_size", 12)
	_midi_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW)
	midi_hb.add_child(_midi_lbl)

	_midi_pill.visible = MidiInputEngine.has_connected_device()
	_top_hb.add_child(_midi_pill)

	# Daily Goal XP pill
	var xp_pack := _make_hud_pill("xp", UITheme.YELLOW_SHADOW, "0/50 XP", UITheme.GOLD_TINT, UITheme.TEXT_DARK)
	_xp_pill = xp_pack["pill"] as PanelContainer
	_xp_icon = xp_pack["icon"] as NavIconWidget
	_xp_lbl = xp_pack["label"] as Label
	_top_hb.add_child(_xp_pill)

	# Streak pill
	var st_pack := _make_hud_pill("streak", UITheme.ORANGE, "0", Color("#FDF1E8"), UITheme.ORANGE_SHADOW)
	_streak_pill = st_pack["pill"] as PanelContainer
	_streak_icon = st_pack["icon"] as NavIconWidget
	_streak_lbl = st_pack["label"] as Label
	_top_hb.add_child(_streak_pill)

	# Gems pill (hidden on compact mobile < 640px for zero crowding)
	var gm_pack := _make_hud_pill("gems", UITheme.BLUE, "25", UITheme.SKY_TINT, UITheme.BLUE_SHADOW)
	_gems_pill = gm_pack["pill"] as PanelContainer
	_gems_icon = gm_pack["icon"] as NavIconWidget
	_gems_lbl = gm_pack["label"] as Label
	_top_hb.add_child(_gems_pill)

	# Sound toggle icon button (40x40 tablet/desktop, 38x38 mobile)
	_mute_btn = Button.new()
	_mute_btn.text = ""
	_mute_btn.tooltip_text = "Toggle Sound"
	_mute_btn.custom_minimum_size = Vector2(40, 40)
	_mute_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_mute_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13, 12)
	_mute_btn.pressed.connect(_toggle_mute)
	_top_hb.add_child(_mute_btn)

	var mute_center := CenterContainer.new()
	mute_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mute_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mute_btn.add_child(mute_center)

	_mute_icon = NavIconWidget.new()
	_mute_icon.set_icon("sound_off" if AudioEngine.is_muted() else "sound_on", UITheme.TEXT_MUTED if AudioEngine.is_muted() else UITheme.TEXT_DARK, 18.0)
	mute_center.add_child(_mute_icon)


func _make_side_rail_style() -> StyleBoxFlat:
	var rail_sb := StyleBoxFlat.new()
	rail_sb.bg_color = UITheme.BG_SURFACE
	rail_sb.border_color = UITheme.BORDER_HAIRLINE
	rail_sb.border_width_right = 1
	rail_sb.content_margin_left = 12 + int(round(float(_safe_insets.get("left", 0.0))))
	rail_sb.content_margin_right = 12
	rail_sb.content_margin_top = 16 + int(round(float(_safe_insets.get("top", 0.0))))
	rail_sb.content_margin_bottom = 14 + int(round(float(_safe_insets.get("bottom", 0.0))))
	return rail_sb


func _make_top_bar_style(mobile: bool, rail_visible: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.BG_SURFACE
	sb.border_color = UITheme.BORDER_HAIRLINE
	sb.border_width_bottom = 1
	var safe_l: int = 0 if rail_visible else int(round(float(_safe_insets.get("left", 0.0))))
	var safe_r: int = int(round(float(_safe_insets.get("right", 0.0))))
	var safe_t: int = int(round(float(_safe_insets.get("top", 0.0))))
	sb.content_margin_left = (8 if mobile else 14) + safe_l
	sb.content_margin_right = (8 if mobile else 14) + safe_r
	sb.content_margin_top = (6 if mobile else 7) + safe_t
	sb.content_margin_bottom = 6 if mobile else 7
	return sb


func _make_bottom_bar_style() -> StyleBoxFlat:
	var bot_sb := StyleBoxFlat.new()
	bot_sb.bg_color = UITheme.BG_SURFACE
	bot_sb.border_color = UITheme.BORDER_HAIRLINE
	bot_sb.border_width_top = 1
	bot_sb.content_margin_left = 6 + int(round(float(_safe_insets.get("left", 0.0))))
	bot_sb.content_margin_right = 6 + int(round(float(_safe_insets.get("right", 0.0))))
	bot_sb.content_margin_top = 6
	bot_sb.content_margin_bottom = 6 + int(round(float(_safe_insets.get("bottom", 0.0))))
	return bot_sb


func _make_hud_pill(icon_id: String, icon_col: Color, text: String, bg: Color, text_col: Color) -> Dictionary:
	var pc := PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(icon_col.r, icon_col.g, icon_col.b, 0.22)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(999)
	sb.anti_aliasing = true
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	pc.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	pc.add_child(hb)

	var ic := NavIconWidget.new()
	ic.set_icon(icon_id, icon_col, 15.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_override("font", UITheme.get_display_font())
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", text_col)
	hb.add_child(lbl)

	return {"pill": pc, "icon": ic, "label": lbl}


func _build_content_area(parent: Control) -> void:
	# --- SCROLLABLE CONTENT AREA ---
	_content_scroll = ScrollContainer.new()
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.clip_contents = true
	# SHOW_NEVER prevents a wide child screen from inflating main_v and shoving Top/Bottom bars off-screen on mobile!
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	UITheme.configure_touch_scroll(_content_scroll)
	parent.add_child(_content_scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_scroll.add_child(center)

	_content_margin = MarginContainer.new()
	_content_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_margin.add_theme_constant_override("margin_left", 14)
	_content_margin.add_theme_constant_override("margin_right", 14)
	_content_margin.add_theme_constant_override("margin_top", 12)
	_content_margin.add_theme_constant_override("margin_bottom", 18)
	center.add_child(_content_margin)

	var screens_box := VBoxContainer.new()
	screens_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screens_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_margin.add_child(screens_box)

	# 1. Learn
	_learn_screen = LearnPathScreen.new()
	_learn_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_learn_screen.start_lesson.connect(_launch_lesson)
	_learn_screen.start_daily_pitch.connect(func(): _launch_daily_pitch("mixed"))
	_learn_screen.open_song_milestone.connect(_on_open_song_milestone)
	_learn_screen.smart_review_requested.connect(_launch_smart_review)
	screens_box.add_child(_learn_screen)

	# 2. Songs Hub (Songbook + Pop Band + Karaoke + Duet)
	_songs_hub = SongsHubScreen.new()
	_songs_hub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_songs_hub.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_songs_hub)
	_songbook_screen = _songs_hub.songbook_screen
	_pop_screen = _songs_hub.pop_screen
	_karaoke_screen = _songs_hub.karaoke_screen
	_duet_screen = _songs_hub.duet_screen

	_songbook_screen.choose_song_requested.connect(func(cur_id: String):
		_picker_target = "songbook"
		_song_picker_dialog.open_for_songbook(cur_id)
	)
	_songbook_screen.import_sheet_requested.connect(func():
		_songs_hub.stop_all()
		_open_import_dialog_tab("omr")
	)
	_songbook_screen.record_melody_requested.connect(func():
		_songs_hub.stop_all()
		_open_import_dialog_tab("record")
	)
	_pop_screen.choose_song_requested.connect(func(cur_id: String):
		_picker_target = "pop"
		_song_picker_dialog.open_for_pop(cur_id)
	)
	_duet_screen.choose_duet_requested.connect(func(cur_id: String):
		_picker_target = "duet"
		_song_picker_dialog.open_for_duet(cur_id)
	)

	# 3. Practice Hub (Daily Pitch + Sight-Read Sprint + Free Studio)
	_practice_hub = PracticeHubScreen.new()
	_practice_hub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_hub.launch_daily_pitch.connect(_launch_daily_pitch)
	_practice_hub.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_practice_hub)
	_daily_screen = _practice_hub.daily_screen
	_sprint_screen = _practice_hub.sprint_screen
	_studio_screen = _practice_hub.studio_screen

	# 4. Create (Theory Track + World Cultural Scales + Melody Composer)
	_theory_screen = TheoryScreen.new()
	_theory_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_theory_screen.start_theory_lesson.connect(_launch_lesson)
	_theory_screen.choose_world_scale_requested.connect(func(cur_id: String):
		_picker_target = "world"
		_song_picker_dialog.open_for_world_scales(cur_id)
	)
	if _theory_screen.has_signal("open_composed_song_requested"):
		_theory_screen.connect("open_composed_song_requested", func(song_id: String):
			_on_open_song_milestone("songbook", song_id)
		)
	_theory_screen.celebration_requested.connect(func(): _confetti.burst())
	screens_box.add_child(_theory_screen)

	# 5. Progress (Badges, Daily Rhythm & Instrument Mastery)
	_badges_screen = BadgesScreen.new()
	_badges_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _badges_screen.has_signal("open_profile_requested"):
		_badges_screen.connect("open_profile_requested", _open_profile_screen)
	if _badges_screen.has_signal("practice_instrument_requested"):
		_badges_screen.connect("practice_instrument_requested", _on_practice_instrument_requested)
	if _badges_screen.has_signal("smart_review_requested"):
		_badges_screen.connect("smart_review_requested", _launch_smart_review)
	screens_box.add_child(_badges_screen)


func _build_bottom_bar(parent: Control) -> void:
	_bottom_bar = PanelContainer.new()
	_bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_bar.add_theme_stylebox_override("panel", _make_bottom_bar_style())
	parent.add_child(_bottom_bar)

	var nav_hb := HBoxContainer.new()
	nav_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hb.add_theme_constant_override("separation", 4)
	_bottom_bar.add_child(nav_hb)

	for raw_item in NAV_DESTINATIONS:
		var item: Dictionary = raw_item
		var nid: String = str(item["id"])
		var icon_id: String = str(item["icon"])

		var b := Button.new()
		b.text = ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(func(): _select_nav(nid))
		nav_hb.add_child(b)

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 3)
		b.add_child(vb)

		var ic := NavIconWidget.new()
		ic.set_icon(icon_id, UITheme.TEXT_MUTED, 24.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(ic)

		var lbl := Label.new()
		lbl.text = str(item["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", UITheme.get_display_font())
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		vb.add_child(lbl)

		var entry: Dictionary = _nav_btns[nid]
		entry["bot_btn"] = b
		entry["bot_icon"] = ic
		entry["bot_lbl"] = lbl


func _build_instrument_popover() -> void:
	_inst_popover = Control.new()
	_inst_popover.visible = false
	add_child(_inst_popover)
	_inst_popover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.14, 0.12, 0.10, 0.30)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_inst_popover.visible = false
	)
	_inst_popover.add_child(backdrop)

	_inst_popover_card = PanelContainer.new()
	_inst_popover_card.position = Vector2(180, 58)
	_inst_popover_card.add_theme_stylebox_override(
		"panel",
		UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 18, true)
	)
	_inst_popover.add_child(_inst_popover_card)

	var pop_v := VBoxContainer.new()
	pop_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_v.add_theme_constant_override("separation", 8)
	_inst_popover_card.add_child(pop_v)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	pop_v.add_child(hdr_row)

	_inst_popover_hdr_lbl = UITheme.make_heading("Switch Instrument", 16, UITheme.TEXT_DARK)
	_inst_popover_hdr_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_inst_popover_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_popover_hdr_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_row.add_child(_inst_popover_hdr_lbl)

	var count_pill := UITheme.make_pill("%d Instruments" % InstrumentRegistry.get_all_modules().size(), UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 11)
	count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inst_popover_count_lbl = count_pill.get_child(0) as Label
	hdr_row.add_child(count_pill)

	_inst_popover_scroll = ScrollContainer.new()
	_inst_popover_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_popover_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inst_popover_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	pop_v.add_child(_inst_popover_scroll)

	_inst_popover_list = GridContainer.new()
	_inst_popover_list.columns = 2
	_inst_popover_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inst_popover_list.add_theme_constant_override("h_separation", 8)
	_inst_popover_list.add_theme_constant_override("v_separation", 8)
	_inst_popover_scroll.add_child(_inst_popover_list)


func _build_overlays() -> void:
	_lesson_safe_bg = ColorRect.new()
	_lesson_safe_bg.color = UITheme.BG_MAIN
	_lesson_safe_bg.visible = false
	_lesson_safe_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lesson_safe_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_lesson_safe_bg)

	_lesson_overlay = LessonSessionScreen.new()
	_lesson_overlay.visible = false
	_lesson_overlay.visibility_changed.connect(func():
		if _lesson_safe_bg != null:
			_lesson_safe_bg.visible = _lesson_overlay.visible
	)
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
	if _profile_overlay.has_signal("quick_setup_requested"):
		_profile_overlay.connect("quick_setup_requested", _open_onboarding)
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
		_select_nav("songs")
		_songs_hub.select_mode("songbook")
		_songbook_screen._select_song(str(song["id"]))
		_confetti.burst()
	)
	add_child(_import_dialog)

	_onboarding_overlay = OnboardingOverlay.new()
	_onboarding_overlay.completed.connect(func(_inst_id: String):
		_refresh_hud_and_screens()
	)
	_onboarding_overlay.skipped.connect(func():
		_refresh_hud_and_screens()
	)
	add_child(_onboarding_overlay)
	_onboarding_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_confetti = CelebrationParticles.new()
	add_child(_confetti)
	_confetti.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _update_responsive_layout() -> void:
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)

	var is_desktop := UITheme.is_desktop(vp.x)
	var is_compact := UITheme.is_compact(vp.x)
	var is_mobile := UITheme.is_mobile(vp.x)
	var is_phone_top := vp.x < 560.0
	var is_slim_mobile := vp.x < 520.0

	var safe_l: float = float(_safe_insets.get("left", 0.0))
	var safe_r: float = float(_safe_insets.get("right", 0.0))
	var safe_b: float = float(_safe_insets.get("bottom", 0.0))

	# 1. Left Rail vs Bottom Nav Bar
	var rail_w := 0.0
	if _side_rail != null:
		_side_rail.visible = not is_compact
		if not is_compact:
			rail_w = (196.0 if is_desktop else 172.0) + safe_l
			_side_rail.custom_minimum_size = Vector2(rail_w, 0)
			_side_rail.add_theme_stylebox_override("panel", _make_side_rail_style())
	if _bottom_bar != null:
		_bottom_bar.visible = is_compact
		_bottom_bar.add_theme_stylebox_override("panel", _make_bottom_bar_style())

	# 2. Top Bar density & visibility
	if _top_bar != null:
		_top_bar.add_theme_stylebox_override("panel", _make_top_bar_style(is_mobile, not is_compact))
	if _top_hb != null:
		_top_hb.add_theme_constant_override("separation", 8)
	if _profile_btn != null:
		_profile_btn.visible = is_compact
		var show_top_name := is_compact and not is_mobile
		if _top_profile_lbl != null:
			_top_profile_lbl.visible = show_top_name
		if is_mobile:
			_profile_btn.custom_minimum_size = Vector2(46, 46)
		else:
			_profile_btn.custom_minimum_size = Vector2(116 if show_top_name else 40, 40)
	if _inst_btn != null:
		if is_phone_top:
			_inst_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inst_btn.custom_minimum_size = Vector2(140, 46)
		elif is_mobile:
			_inst_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			_inst_btn.custom_minimum_size = Vector2(160, 46)
		else:
			_inst_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			_inst_btn.custom_minimum_size = Vector2(142, 40)
	if _inst_btn_icon != null:
		_inst_btn_icon.custom_minimum_size = Vector2(26, 22) if is_mobile else Vector2(32, 22)
	if _inst_btn_lbl != null:
		_inst_btn_lbl.add_theme_font_size_override("font_size", 16 if is_mobile else 14)
	if _top_spacer != null:
		_top_spacer.visible = not is_phone_top
	if _xp_pill != null:
		_xp_pill.visible = not is_phone_top
	if _gems_pill != null:
		_gems_pill.visible = not is_mobile
	if _streak_pill != null:
		_streak_pill.custom_minimum_size = Vector2(0, 42) if is_mobile else Vector2(0, 0)
	if _streak_icon != null:
		_streak_icon.set_icon("streak", UITheme.ORANGE, 18.0 if is_mobile else 15.0)
	if _mute_btn != null:
		_mute_btn.custom_minimum_size = Vector2(46, 46) if is_mobile else Vector2(40, 40)

	_apply_pill_density(_midi_pill, _midi_lbl, is_mobile, false)
	_apply_pill_density(_xp_pill, _xp_lbl, is_mobile, false)
	_apply_pill_density(_streak_pill, _streak_lbl, is_mobile, true)
	_apply_pill_density(_gems_pill, _gems_lbl, is_mobile, false)

	# 3. Centered Responsive Content Width (leaves safe room for vertical scrollbar & side safe insets!)
	if _content_margin != null:
		var safe_content_l: int = int(round(safe_l)) if is_compact else 0
		var safe_content_r: int = int(round(safe_r))
		var safe_content_b: int = 0 if is_compact else int(round(safe_b))
		var avail_w := maxf(300.0, vp.x - rail_w - float(safe_content_l) - float(safe_content_r))
		if is_slim_mobile:
			_content_margin.add_theme_constant_override("margin_left", 10 + safe_content_l)
			_content_margin.add_theme_constant_override("margin_right", 10 + safe_content_r)
			_content_margin.add_theme_constant_override("margin_top", 8)
			_content_margin.add_theme_constant_override("margin_bottom", 12 + safe_content_b)
			var mob_w := maxf(296.0, avail_w - 12.0)
			_content_margin.custom_minimum_size = Vector2(mob_w, 0)
		elif is_mobile:
			_content_margin.add_theme_constant_override("margin_left", 10 + safe_content_l)
			_content_margin.add_theme_constant_override("margin_right", 10 + safe_content_r)
			_content_margin.add_theme_constant_override("margin_top", 8)
			_content_margin.add_theme_constant_override("margin_bottom", 12 + safe_content_b)
			var mob_w := maxf(296.0, avail_w - 12.0)
			_content_margin.custom_minimum_size = Vector2(mob_w, 0)
		else:
			_content_margin.add_theme_constant_override("margin_left", 14 + safe_content_l)
			_content_margin.add_theme_constant_override("margin_right", 14 + safe_content_r)
			_content_margin.add_theme_constant_override("margin_top", 12)
			_content_margin.add_theme_constant_override("margin_bottom", 18 + safe_content_b)
			var target_w := minf(maxf(320.0, avail_w - 24.0), 1160.0)
			_content_margin.custom_minimum_size = Vector2(target_w, 0)

	# 4. Update nav button label sizing & HUD text formatting
	_update_nav_button_styles()
	_refresh_hud_text_only()

	# 5. Re-fit Instrument Popover if open
	if _inst_popover != null and _inst_popover.visible:
		_rebuild_instrument_popover()
		_position_instrument_popover()


func _apply_pill_density(pill: PanelContainer, lbl: Label, is_mobile: bool, chunky_mobile: bool = false) -> void:
	if pill == null or lbl == null:
		return
	var sb := pill.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		if is_mobile and chunky_mobile:
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
		else:
			sb.content_margin_left = 8 if is_mobile else 10
			sb.content_margin_right = 8 if is_mobile else 10
			sb.content_margin_top = 4 if is_mobile else 5
			sb.content_margin_bottom = 4 if is_mobile else 5
	if is_mobile and chunky_mobile:
		lbl.add_theme_font_size_override("font_size", 15)
	else:
		lbl.add_theme_font_size_override("font_size", 13 if is_mobile else 13)


func _toggle_instrument_popover() -> void:
	_inst_popover.visible = not _inst_popover.visible
	if _inst_popover.visible:
		_rebuild_instrument_popover()
		_position_instrument_popover()


func _position_instrument_popover() -> void:
	if _inst_popover_card == null or _inst_popover_scroll == null:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 800.0)

	var is_mobile := UITheme.is_mobile(vp.x)
	var safe_l: float = float(_safe_insets.get("left", 0.0))
	var safe_r: float = float(_safe_insets.get("right", 0.0))
	var safe_t: float = float(_safe_insets.get("top", 0.0))
	var safe_b: float = float(_safe_insets.get("bottom", 0.0))

	var pop_w: float
	if is_mobile:
		pop_w = maxf(280.0, vp.x - 20.0 - safe_l - safe_r)
	else:
		pop_w = minf(maxf(280.0, vp.x - 24.0 - safe_l - safe_r), 580.0)
	var cols := 2 if pop_w >= 300.0 else 1
	_inst_popover_list.columns = cols

	var min_x := 10.0 + safe_l if is_mobile else 12.0 + safe_l
	var max_x := maxf(min_x, vp.x - pop_w - (10.0 if is_mobile else 12.0) - safe_r)
	var anchor_y := 56.0 + safe_t
	var anchor_x := min_x
	if _inst_btn != null:
		anchor_y = clampf(_inst_btn.global_position.y + _inst_btn.size.y + 8.0, 48.0 + safe_t, maxf(48.0 + safe_t, vp.y - 260.0 - safe_b))
		anchor_x = min_x if is_mobile else clampf(_inst_btn.global_position.x, min_x, max_x)

	var max_card_h := maxf(240.0, minf(vp.y - anchor_y - 16.0 - safe_b, 460.0))
	var mod_count: int = maxi(1, InstrumentRegistry.get_all_modules().size())
	var rows := int(ceil(float(mod_count) / float(cols)))
	var ideal_list_h := float(rows) * 54.0 + float(maxi(0, rows - 1)) * 8.0 + 4.0
	var scroll_h := minf(ideal_list_h, maxf(160.0, max_card_h - 66.0))

	_inst_popover_scroll.custom_minimum_size = Vector2(0, scroll_h)
	_inst_popover_card.custom_minimum_size = Vector2(pop_w, 0)
	_inst_popover_card.size = Vector2(pop_w, scroll_h + 64.0)
	_inst_popover_card.position = Vector2(anchor_x, anchor_y)


func _rebuild_instrument_popover() -> void:
	for c in _inst_popover_list.get_children():
		_inst_popover_list.remove_child(c)
		c.queue_free()

	var mods: Array[InstrumentModule] = InstrumentRegistry.get_all_modules()
	if _inst_popover_count_lbl != null:
		_inst_popover_count_lbl.text = "%d Instruments" % mods.size()

	var vp := size
	if vp.x <= 1.0:
		vp = get_viewport_rect().size
	if vp.x <= 1.0:
		vp = Vector2(1280.0, 800.0)
	var is_mobile := UITheme.is_mobile(vp.x)
	var safe_l: float = float(_safe_insets.get("left", 0.0))
	var safe_r: float = float(_safe_insets.get("right", 0.0))

	if _inst_popover_card != null:
		var card_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_SOFT, 18, true)
		if is_mobile:
			card_sb.content_margin_left = 12
			card_sb.content_margin_right = 12
			card_sb.content_margin_top = 12
			card_sb.content_margin_bottom = 12
		_inst_popover_card.add_theme_stylebox_override("panel", card_sb)
	if _inst_popover_hdr_lbl != null:
		_inst_popover_hdr_lbl.add_theme_font_size_override("font_size", 18 if is_mobile else 16)

	var pop_w: float
	if is_mobile:
		pop_w = maxf(280.0, vp.x - 20.0 - safe_l - safe_r)
	else:
		pop_w = minf(maxf(280.0, vp.x - 24.0 - safe_l - safe_r), 580.0)
	var cols := 2 if pop_w >= 300.0 else 1
	_inst_popover_list.columns = cols

	# Compute exact safe text width per column so desktop taglines truncate cleanly with ellipsis
	var card_pad_x := 24.0 if is_mobile else 36.0
	var inner_card_w := pop_w - card_pad_x - (12.0 if cols == 1 else 0.0)
	var col_w := (inner_card_w - float(cols - 1) * 8.0) / float(cols)
	var active_inst := AppState.get_active_instrument()
	var tag_font := UITheme.get_body_font()

	for mod in mods:
		var inst_key: String = mod.get_id()
		var info: Dictionary = mod.get_metadata()
		var inst_col: Color = info.get("color", mod.get_color()) as Color
		var is_sel: bool = (inst_key == active_inst)

		var row_btn := Button.new()
		row_btn.text = ""
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.custom_minimum_size = Vector2(0, 54)
		if is_sel:
			var sel_bg := inst_col.lerp(UITheme.BG_SURFACE, 0.88)
			UITheme.style_button(row_btn, sel_bg, inst_col, UITheme.TEXT_DARK, 15 if is_mobile else 14, 14)
		else:
			UITheme.style_outline_button(row_btn, UITheme.BORDER_HAIRLINE, UITheme.TEXT_DARK, 15 if is_mobile else 14)

		var mg := MarginContainer.new()
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override("margin_left", 8 if is_mobile else 10)
		mg.add_theme_constant_override("margin_right", 8 if is_mobile else 10)
		mg.add_theme_constant_override("margin_top", 2)
		mg.add_theme_constant_override("margin_bottom", 4)
		row_btn.add_child(mg)

		var hb := HBoxContainer.new()
		hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8 if is_mobile else 10)
		mg.add_child(hb)

		var ic := InstrumentIconWidget.new()
		ic.set_instrument(inst_key)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)
		ic.custom_minimum_size = Vector2(28, 22) if is_mobile else Vector2(34, 24)

		if is_mobile:
			var nm := Label.new()
			nm.text = str(info.get("name", mod.get_display_name()))
			nm.autowrap_mode = TextServer.AUTOWRAP_OFF
			nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
			nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nm.add_theme_font_override("font", UITheme.get_display_font())
			nm.add_theme_font_size_override("font_size", 15)
			nm.add_theme_color_override("font_color", inst_col.darkened(0.22) if is_sel else UITheme.TEXT_DARK)
			hb.add_child(nm)

			if is_sel:
				var chk_ic := NavIconWidget.new()
				chk_ic.set_icon("check", inst_col, 16.0)
				chk_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				chk_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hb.add_child(chk_ic)
		else:
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_theme_constant_override("separation", 1)
			hb.add_child(tv)

			var nm := Label.new()
			nm.text = str(info.get("name", mod.get_display_name()))
			nm.autowrap_mode = TextServer.AUTOWRAP_OFF
			nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nm.add_theme_font_override("font", UITheme.get_display_font())
			nm.add_theme_font_size_override("font_size", 14)
			nm.add_theme_color_override("font_color", UITheme.TEXT_DARK)
			tv.add_child(nm)

			var badge_reserve := 66.0 if is_sel else 0.0
			var max_tag_w := maxf(80.0, col_w - 20.0 - 34.0 - 10.0 - badge_reserve - 6.0)
			var tag := Label.new()
			tag.text = _ellipsize(str(info.get("tagline", mod.get_tagline())), tag_font, 11, max_tag_w)
			tag.autowrap_mode = TextServer.AUTOWRAP_OFF
			tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_theme_font_override("font", tag_font)
			tag.add_theme_font_size_override("font_size", 11)
			tag.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			tv.add_child(tag)

			if is_sel:
				var chk := UITheme.make_pill("ACTIVE", inst_col, Color.WHITE, 10)
				chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hb.add_child(chk)

		var chosen_id: String = inst_key
		var chosen_timbre: String = str(info.get("timbre", mod.get_timbre()))
		var demo_notes: Array[int] = mod.get_studio_demo_notes()
		var sample_midi: int = demo_notes[demo_notes.size() / 2] if not demo_notes.is_empty() else 60
		row_btn.pressed.connect(func():
			AppState.set_active_instrument(chosen_id)
			AudioEngine.play_note(sample_midi, 0.45, chosen_timbre)
			_inst_popover.visible = false
			if _active_nav == "practice" and _practice_hub.get_active_mode() == "studio":
				_studio_screen.select_studio_tab(chosen_id)
			_refresh_hud_and_screens()
		)
		_inst_popover_list.add_child(row_btn)


func _select_nav(nav_id: String) -> void:
	if _inst_popover != null:
		_inst_popover.visible = false
	_stop_all_screens()

	# Normalize legacy & new destination IDs into the 5 canonical hubs
	var dest := nav_id
	var songs_submode := ""
	var practice_submode := ""
	match nav_id:
		"learn":
			dest = "learn"
		"songs", "pop":
			dest = "songs"
		"karaoke":
			dest = "songs"
			songs_submode = "karaoke"
		"duet":
			dest = "songs"
			songs_submode = "duet"
		"practice", "daily":
			dest = "practice"
			practice_submode = "daily"
		"sprint":
			dest = "practice"
			practice_submode = "sprint"
		"studio":
			dest = "practice"
			practice_submode = "studio"
		"create", "theory":
			dest = "create"
		"progress", "badges":
			dest = "progress"
		_:
			dest = "learn"

	_active_nav = dest

	_learn_screen.visible = (dest == "learn")
	_songs_hub.visible = (dest == "songs")
	_practice_hub.visible = (dest == "practice")
	_theory_screen.visible = (dest == "create")
	_badges_screen.visible = (dest == "progress")

	if dest == "songs":
		if not songs_submode.is_empty():
			_songs_hub.select_mode(songs_submode)
		else:
			_songs_hub.refresh()
	elif dest == "practice":
		if not practice_submode.is_empty():
			_practice_hub.select_mode(practice_submode)
		if _practice_hub.get_active_mode() == "studio":
			_studio_screen.select_studio_tab(AppState.get_active_instrument())

	if _content_scroll != null:
		_content_scroll.scroll_vertical = 0

	_update_nav_button_styles()
	_refresh_hud_and_screens()


func _update_nav_button_styles() -> void:
	var vp_w := size.x if size.x > 1.0 else get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0
	var bot_lbl_size: int = 13 if vp_w >= 400.0 else 12

	for key in _nav_btns.keys():
		var nid: String = str(key)
		var entry: Dictionary = _nav_btns[nid]
		var active := (nid == _active_nav)
		var accent: Color = entry["accent"] as Color
		var icon_id: String = str(entry["icon_id"])
		var fg_col := accent.darkened(0.18) if active else UITheme.TEXT_MUTED
		var icon_col := accent if active else UITheme.TEXT_MUTED

		var rail_btn: Button = entry["rail_btn"] as Button
		var rail_icon: NavIconWidget = entry["rail_icon"] as NavIconWidget
		var rail_lbl: Label = entry["rail_lbl"] as Label
		if rail_btn != null:
			UITheme.style_nav_button(rail_btn, active, accent)
			if not active:
				var r_norm := rail_btn.get_theme_stylebox("normal") as StyleBoxFlat
				if r_norm != null:
					r_norm.set_border_width_all(0)
		if rail_icon != null:
			rail_icon.set_icon(icon_id, icon_col, 20.0)
		if rail_lbl != null:
			rail_lbl.add_theme_color_override("font_color", fg_col)
			rail_lbl.add_theme_font_override("font", UITheme.get_display_font() if active else UITheme.get_display_medium_font())

		var bot_btn: Button = entry["bot_btn"] as Button
		var bot_icon: NavIconWidget = entry["bot_icon"] as NavIconWidget
		var bot_lbl: Label = entry["bot_lbl"] as Label
		if bot_btn != null:
			UITheme.style_nav_button(bot_btn, active, accent)
			# Tighter horizontal padding on mobile bottom tabs so 5 labels fit cleanly at 360px
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb := bot_btn.get_theme_stylebox(st_name) as StyleBoxFlat
				if sb != null:
					sb.content_margin_left = 4
					sb.content_margin_right = 4
					sb.content_margin_top = 4
					sb.content_margin_bottom = 4
					if not active and st_name == "normal":
						sb.set_border_width_all(0)
		if bot_icon != null:
			bot_icon.set_icon(icon_id, icon_col, 24.0)
		if bot_lbl != null:
			bot_lbl.add_theme_color_override("font_color", fg_col)
			bot_lbl.add_theme_font_override("font", UITheme.get_display_font())
			bot_lbl.add_theme_font_size_override("font_size", bot_lbl_size)


func _refresh_hud_text_only() -> void:
	var p := AppState.get_active_profile()
	var player_name := str(p.get("name", "Player"))
	var av_id := str(p.get("avatar", "pip"))
	var inst_id: String = AppState.get_active_instrument()
	var inst_mod: InstrumentModule = InstrumentRegistry.get_module(inst_id)
	var inst_info: Dictionary = inst_mod.get_metadata()
	var inst_col: Color = inst_info.get("color", inst_mod.get_color()) as Color

	var vp_w := size.x if size.x > 1.0 else get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0
	var is_mobile := UITheme.is_mobile(vp_w)
	var is_desktop := UITheme.is_desktop(vp_w)

	if _rail_avatar != null:
		_rail_avatar.set_avatar(av_id, 32.0)
	if _rail_profile_lbl != null:
		var max_rail_name_w := 102.0 if is_desktop else 76.0
		_rail_profile_lbl.text = _ellipsize(player_name, UITheme.get_display_font(), 14, max_rail_name_w)

	if _top_avatar != null:
		_top_avatar.set_avatar(av_id, 38.0 if is_mobile else 28.0)
	if _top_profile_lbl != null:
		_top_profile_lbl.text = _ellipsize(player_name, UITheme.get_display_font(), 13, 66.0)

	if _inst_btn_icon != null:
		_inst_btn_icon.set_instrument(inst_id)
	if _inst_btn_lbl != null:
		_inst_btn_lbl.text = "%s ▾" % str(inst_info["name"])
		_inst_btn_lbl.add_theme_font_size_override("font_size", 16 if is_mobile else 14)
	if _inst_btn != null:
		UITheme.style_outline_button(_inst_btn, inst_col, UITheme.TEXT_DARK, 16 if is_mobile else 14)

	var today_xp := AppState.get_today_xp()
	var daily_goal := AppState.get_daily_xp_goal()
	var goal_done := AppState.is_daily_goal_complete()
	if _xp_lbl != null:
		_xp_lbl.text = ("%d/%d" % [today_xp, daily_goal]) if is_mobile else ("%d/%d XP" % [today_xp, daily_goal])
	if _xp_icon != null and _xp_pill != null:
		var xp_col := UITheme.GREEN if goal_done else UITheme.YELLOW_SHADOW
		var xp_bg := UITheme.SAGE_TINT if goal_done else UITheme.GOLD_TINT
		_xp_icon.set_icon("check" if goal_done else "xp", xp_col, 15.0)
		var xp_sb := _xp_pill.get_theme_stylebox("panel") as StyleBoxFlat
		if xp_sb != null:
			xp_sb.bg_color = xp_bg
			xp_sb.border_color = Color(xp_col.r, xp_col.g, xp_col.b, 0.28)
		_xp_lbl.add_theme_color_override("font_color", UITheme.GREEN_SHADOW if goal_done else UITheme.TEXT_DARK)

	if _streak_lbl != null:
		_streak_lbl.text = "%d" % int(p.get("streak", 0))
	if _gems_lbl != null:
		_gems_lbl.text = "%d" % int(p.get("gems", 0))

	_refresh_midi_pill()
	_refresh_mute_icon()


func _refresh_hud_and_screens() -> void:
	_apply_display_scale_and_safe_area()
	_refresh_hud_text_only()

	if _learn_screen != null:
		_learn_screen.refresh()
	if _songs_hub != null:
		_songs_hub.refresh()
	if _practice_hub != null:
		_practice_hub.refresh()
	if _theory_screen != null:
		_theory_screen.refresh_theory_path()
	if _badges_screen != null:
		_badges_screen.refresh()
	_configure_all_scroll_containers(self)


func _refresh_mute_icon() -> void:
	if _mute_icon == null or _mute_btn == null:
		return
	var vp_w := size.x if size.x > 1.0 else get_viewport_rect().size.x
	if vp_w <= 1.0:
		vp_w = 1280.0
	var is_mobile := UITheme.is_mobile(vp_w)
	var muted := AudioEngine.is_muted()
	_mute_icon.set_icon("sound_off" if muted else "sound_on", UITheme.RED if muted else UITheme.TEXT_DARK, 22.0 if is_mobile else 18.0)
	UITheme.style_soft_button(
		_mute_btn,
		Color("#FCEEEA") if muted else UITheme.BG_SUBTLE,
		UITheme.RED if muted else UITheme.TEXT_DARK,
		13,
		12
	)


func _stop_all_screens() -> void:
	if _songs_hub != null:
		_songs_hub.stop_all()
	if _practice_hub != null:
		_practice_hub.stop_all()
	if _theory_screen != null:
		_theory_screen.stop_all()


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


func _on_practice_instrument_requested(instrument_id: String) -> void:
	if InstrumentRegistry.has_module(instrument_id) or MusicTheory.INSTRUMENTS.has(instrument_id):
		AppState.set_active_instrument(instrument_id)
	_select_nav("learn")


func _open_import_dialog_tab(tab_id: String = "omr") -> void:
	if _import_dialog == null:
		return
	_import_dialog.open_dialog()
	if not tab_id.is_empty() and _import_dialog.has_method("select_import_tab"):
		_import_dialog.call("select_import_tab", tab_id)


func _on_open_song_milestone(mode: String, song_id: String) -> void:
	_select_nav("songs")
	if mode == "pop":
		_songs_hub.select_mode("pop")
		if _pop_screen != null:
			_pop_screen._select_song(song_id)
	elif mode == "karaoke":
		_songs_hub.select_mode("karaoke")
		if _karaoke_screen != null and _karaoke_screen.has_method("select_song_by_id"):
			_karaoke_screen.call("select_song_by_id", song_id)
	else:
		_songs_hub.select_mode("songbook")
		if _songbook_screen != null:
			_songbook_screen._select_song(song_id)


func _on_midi_devices_signal(devices: PackedStringArray) -> void:
	var connected: bool = not devices.is_empty()
	var newly_plugged: bool = connected and not _midi_was_connected
	_midi_was_connected = connected
	# Fresh USB/Bluetooth MIDI keyboard plug-in: switch Practice Setup to MIDI automatically,
	# unless the learner explicitly chose Mic or switched away from MIDI earlier this session.
	if newly_plugged and _midi_auto_mode_allowed and AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_TOUCH:
		_last_seen_practice_mode = AppState.PRACTICE_MODE_MIDI
		_midi_auto_switched = true
		AppState.set_practice_input_mode(AppState.PRACTICE_MODE_MIDI)
	elif not connected and _midi_auto_switched:
		# Keyboard unplugged: gracefully fall back to On-Screen Touch if we switched automatically.
		_midi_auto_switched = false
		if AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_MIDI:
			_last_seen_practice_mode = AppState.PRACTICE_MODE_TOUCH
			AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	_on_midi_devices_changed(devices)


func _track_practice_mode_opt_out() -> void:
	var mode: String = AppState.get_practice_input_mode()
	if _last_seen_practice_mode == AppState.PRACTICE_MODE_MIDI and mode != AppState.PRACTICE_MODE_MIDI and MidiInputEngine.has_connected_device():
		_midi_auto_mode_allowed = false
		_midi_auto_switched = false
	_last_seen_practice_mode = mode


func _on_midi_devices_changed(devices: PackedStringArray) -> void:
	if _midi_pill == null:
		return
	var connected: bool = not devices.is_empty()
	_midi_pill.visible = connected
	var midi_mode: bool = (AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_MIDI)
	if _midi_lbl != null:
		_midi_lbl.text = "MIDI ✓" if (connected and midi_mode) else "MIDI"
	if connected:
		var names: Array[String] = []
		for i in range(devices.size()):
			names.append(str(devices[i]))
		_midi_pill.tooltip_text = "MIDI Connected: %s · Practice Setup: %s" % [", ".join(names), AppState.get_practice_input_mode_label()]
	else:
		_midi_pill.tooltip_text = "MIDI Keyboard"


func _refresh_midi_pill() -> void:
	_track_practice_mode_opt_out()
	_on_midi_devices_changed(MidiInputEngine.get_device_names())


func _open_profile_screen() -> void:
	_stop_all_screens()
	_profile_overlay.refresh()
	_profile_overlay.visible = true


func _open_onboarding() -> void:
	_stop_all_screens()
	if _profile_overlay != null:
		_profile_overlay.visible = false
	if _onboarding_overlay != null:
		_onboarding_overlay.open()


func _toggle_mute() -> void:
	AudioEngine.set_muted(not AudioEngine.is_muted())
	_refresh_mute_icon()


func _launch_lesson(lesson: Dictionary) -> void:
	_stop_all_screens()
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
	_stop_all_screens()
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


func _launch_smart_review() -> void:
	_stop_all_screens()
	var inst_id := AppState.get_active_instrument()
	var exs := ExerciseGenerator.generate_smart_review_session(inst_id, AppState.get_vocal_range_id(), 5)
	_lesson_overlay.visible = true
	_lesson_overlay.start_session(
		"smart_review_" + inst_id,
		"Smart Review",
		exs,
		false,
		35,
		15,
		inst_id
	)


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
