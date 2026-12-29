extends Node

# Automated visual verification, multi-device screenshot capture, and programmatic UX layout auditor.
#
# Usage (under Xvfb or desktop display):
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1600x1000x24" godot \
#       --rendering-driver opengl3 --audio-driver Dummy --path . --resolution 1280x800 \
#       res://tools/capture_screenshots.tscn -- --out=/tmp/mulingo_shots --profile=tablet
#
# CLI user args (after `--`):
#   --out=<dir>                       Output directory (default: /tmp/mulingo_shots)
#   --profile=<tablet|desktop|mobile|readme>  Capture profile (default: tablet)
#   --screens=<a,b,c>                 Optional comma-separated screen filter
#   --keep-stretch                    Keep project.godot stretch mode instead of 1:1 logical pixels

const DEMO_SAVE_PATH := "user://mulingo_screenshot_demo.json"

var _out_dir := "/tmp/mulingo_shots"
var _profile := "tablet"
var _screen_filter: Array[String] = []
var _keep_stretch := false
var _scale_factor_override := 0.0

var _main: Control = null
var _report_lines: Array[String] = []
var _report_json: Array[Dictionary] = []
var _total_overflows := 0
var _total_tiny_btns := 0
var _total_clipped_text := 0
var _total_v_overflows := 0


func _ready() -> void:
	_parse_args()
	call_deferred("_run")


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
		elif arg.begins_with("--profile="):
			_profile = arg.substr("--profile=".length()).to_lower()
		elif arg.begins_with("--screens="):
			var raw := arg.substr("--screens=".length())
			for part in raw.split(",", false):
				_screen_filter.append(part.strip_edges())
		elif arg == "--keep-stretch":
			_keep_stretch = true
		elif arg.begins_with("--scale="):
			_scale_factor_override = float(arg.substr("--scale=".length()))


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)

	var win := get_window()
	var init_win_size := win.size
	var init_vis_size := get_viewport().get_visible_rect().size
	var init_scale_mode := win.content_scale_mode
	var init_scale_size := win.content_scale_size

	_log("=== Mulingo Screenshot & Layout Audit ===")
	_log("Profile: %s | Out: %s" % [_profile, _out_dir])
	_log("Initial Window Size: %dx%d | Visible Rect: %.0fx%.0f | ScaleMode: %d | ScaleSize: %dx%d" % [
		init_win_size.x, init_win_size.y,
		init_vis_size.x, init_vis_size.y,
		init_scale_mode,
		init_scale_size.x, init_scale_size.y,
	])

	if _scale_factor_override > 0.05:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		win.content_scale_factor = _scale_factor_override
		await _wait_frames(3)
		var scaled_vis := get_viewport().get_visible_rect().size
		_log("Applied explicit HiDPI scale_factor=%.2f -> physical %dx%d renders at %.0fx%.0f logical dp!" % [
			_scale_factor_override, init_win_size.x, init_win_size.y, scaled_vis.x, scaled_vis.y
		])
	elif init_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED and (absf(init_vis_size.x - float(init_win_size.x)) > 2.0 or absf(init_vis_size.y - float(init_win_size.y)) > 2.0):
		var scale_x := float(init_win_size.x) / maxf(1.0, init_vis_size.x)
		_log("STRETCH WARNING: project.godot stretch mode scales %dx%d window into %.0fx%.0f logical canvas (effective scale %.2fx)!" % [
			init_win_size.x, init_win_size.y, init_vis_size.x, init_vis_size.y, scale_x
		])
		if not _keep_stretch:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			win.content_scale_factor = 1.0
			await _wait_frames(3)
			var new_vis := get_viewport().get_visible_rect().size
			_log("Switched to 1:1 logical viewport (%.0fx%.0f) for responsive layout audit (pass --keep-stretch to inspect raw project.godot scaling)." % [
				new_vis.x, new_vis.y
			])

	# Mute audio so headless/xvfb capture stays silent and fast
	AudioEngine.set_muted(true)

	# Seed realistic demo profile on an isolated save path (never touches user://mulingo_save.json)
	_seed_demo_profile()

	# Load the real main scene so all autoloads & UI wiring run identically to production
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	if main_packed == null:
		printerr("ERROR: Failed to load res://scenes/main.tscn")
		get_tree().quit(1)
		return

	_main = main_packed.instantiate() as Control
	add_child(_main)
	await _wait_frames(5)

	# If an onboarding overlay exists and auto-opened despite onboarding_completed, dismiss it first
	_dismiss_all_overlays()
	await _wait_frames(3)

	# Execute captures
	await _capture_all_screens()

	# Write summary reports
	_log("")
	_log("=== LAYOUT AUDIT SUMMARY (%s @ %.0fx%.0f) ===" % [
		_profile,
		get_viewport().get_visible_rect().size.x,
		get_viewport().get_visible_rect().size.y,
	])
	_log("Total Horizontal Overflows: %d | Vertical Modal Overflows: %d | Tiny Buttons (<32px): %d | Clipped Texts: %d" % [
		_total_overflows, _total_v_overflows, _total_tiny_btns, _total_clipped_text
	])

	_write_reports()
	await _wait_frames(2)
	get_tree().quit(0)


func _seed_demo_profile() -> void:
	AppState.save_path = DEMO_SAVE_PATH
	var abs_save := ProjectSettings.globalize_path(DEMO_SAVE_PATH)
	if FileAccess.file_exists(DEMO_SAVE_PATH):
		DirAccess.remove_absolute(abs_save)

	var today := AppState.get_today_str()
	var yesterday := _offset_date(today, -1)
	var two_days_ago := _offset_date(today, -2)

	var maya := {
		"id": "demo_maya",
		"name": "Maya",
		"avatar": "pip",
		"companion": "pip",
		"instrument": MusicTheory.INSTRUMENT_PIANO,
		"vocal_range": "soprano",
		"color_keys": true,
		"hide_visual_cues": false,
		"xp": 165,
		"gems": 75,
		"streak": 3,
		"best_streak": 5,
		"last_active_date": today,
		"daily_xp_goal": 50,
		"daily_xp_by_date": {
			two_days_ago: 55,
			yesterday: 75,
			today: 35,
		},
		"free_explore_mode": false,
		"onboarding_completed": true,
		"daily_pitch_dates": [two_days_ago, yesterday],
		"completed_lessons": {
			"basics_high_low": {"stars": 3, "best_accuracy": 1.0, "completions": 1},
			"basics_notes": {"stars": 3, "best_accuracy": 0.96, "completions": 1},
			"basics_pitch_match": {"stars": 2, "best_accuracy": 0.85, "completions": 1},
			"piano_keys_1": {"stars": 3, "best_accuracy": 1.0, "completions": 1},
			"violin_open_strings": {"stars": 2, "best_accuracy": 0.84, "completions": 1},
		},
		"badges": [
			"first_lesson",
			"daily_pitch_hero",
			"streak_3",
			"piano_pro",
			"violin_virtuoso",
			"pitch_perfect",
			"multi_instrument",
		],
		"instruments_played": [
			MusicTheory.INSTRUMENT_PIANO,
			MusicTheory.INSTRUMENT_VIOLIN,
		],
	}

	var leo := {
		"id": "demo_leo",
		"name": "Leo",
		"avatar": "bramble",
		"companion": "bramble",
		"instrument": MusicTheory.INSTRUMENT_GUITAR,
		"vocal_range": "soprano",
		"color_keys": true,
		"hide_visual_cues": false,
		"xp": 95,
		"gems": 45,
		"streak": 1,
		"best_streak": 2,
		"last_active_date": yesterday,
		"daily_xp_goal": 30,
		"daily_xp_by_date": {yesterday: 45},
		"free_explore_mode": false,
		"onboarding_completed": true,
		"daily_pitch_dates": [yesterday],
		"completed_lessons": {
			"basics_high_low": {"stars": 3, "best_accuracy": 1.0, "completions": 1},
			"guitar_strings": {"stars": 2, "best_accuracy": 0.82, "completions": 1},
		},
		"badges": ["first_lesson", "guitar_hero"],
		"instruments_played": [MusicTheory.INSTRUMENT_GUITAR],
	}

	AppState.data = {
		"version": AppState.SAVE_VERSION,
		"active_profile_id": "demo_maya",
		"profiles": [maya, leo],
	}
	AppState.save_state()
	AppState.state_changed.emit()


func _offset_date(date_str: String, delta_days: int) -> String:
	var parts := date_str.split("-")
	if parts.size() != 3:
		return date_str
	var dt := {
		"year": int(parts[0]),
		"month": int(parts[1]),
		"day": int(parts[2]),
		"hour": 12,
		"minute": 0,
		"second": 0,
	}
	var unix := Time.get_unix_time_from_datetime_dict(dt) + delta_days * 86400
	var out := Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02d" % [int(out["year"]), int(out["month"]), int(out["day"])]


func _should_capture(screen_key: String) -> bool:
	if _screen_filter.is_empty():
		return true
	return _screen_filter.has(screen_key)


func _capture_all_screens() -> void:
	# 1. Learn Path (Piano)
	if _should_capture("learn_path"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["learn"])
		_reset_scroll()
		await _capture("01_learn_path")

	# 2. Instrument Switcher Popover (on Learn Path)
	if _should_capture("instrument_switcher"):
		_dismiss_all_overlays()
		_select_main_nav(["learn"])
		_reset_scroll()
		if _main.has_method("_toggle_instrument_popover"):
			_main.call("_toggle_instrument_popover")
			await _capture("02_instrument_switcher")
			_dismiss_all_overlays()

	# 3. Songs -> Global Songbook
	if _should_capture("songs_songbook"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		_reset_scroll()
		await _capture("03_songs_songbook")

	# 4. Songs -> Pop Band & Capo Jam
	if _should_capture("songs_pop_band"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_GUITAR)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("pop")
		_reset_scroll()
		await _capture("04_songs_pop_band")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 5. Songs -> Song Picker Dialog
	if _should_capture("songs_picker_dialog"):
		_dismiss_all_overlays()
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		var picker = _main.get("_song_picker_dialog")
		if picker != null and picker.has_method("open_for_songbook"):
			picker.call("open_for_songbook", "mo_li_hua")
			await _capture("05_songs_picker_dialog")
			picker.visible = false

	# 6. Practice -> Daily Pitch
	if _should_capture("daily_pitch"):
		_dismiss_all_overlays()
		_select_main_nav(["practice", "daily"])
		_select_practice_submode("daily")
		_reset_scroll()
		await _capture("06_daily_pitch")

	# 7. Practice -> Free Studio (Piano)
	if _should_capture("practice_studio"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["practice", "studio"])
		_select_practice_submode("studio")
		_reset_scroll()
		await _capture("07_practice_studio")

	# 8. Create -> Melody Composer
	if _should_capture("theory_composer"):
		_dismiss_all_overlays()
		_select_main_nav(["create", "theory"])
		_select_theory_subtab("compose")
		_reset_scroll()
		await _capture("08_theory_composer")

	# 9. Create -> World Scales
	if _should_capture("theory_world_scales"):
		_dismiss_all_overlays()
		_select_main_nav(["create", "theory"])
		_select_theory_subtab("world")
		_reset_scroll()
		await _capture("09_theory_world_scales")

	# 10. Songs -> Duet (2P)
	if _should_capture("duet_mode"):
		_dismiss_all_overlays()
		_select_main_nav(["songs", "duet"])
		_select_songs_submode("duet")
		_reset_scroll()
		await _capture("10_duet_mode")

	# 11. Songs -> Karaoke (with simulated live voice contour glide for visual clarity!)
	if _should_capture("karaoke_mode"):
		_dismiss_all_overlays()
		_select_main_nav(["songs", "karaoke"])
		_select_songs_submode("karaoke")
		var kar = _main.get("_karaoke_screen")
		if kar != null and kar.has_method("_on_mic_pitch"):
			kar.set("_playing", true)
			kar.set("_play_time", 2.48)
			var pm = kar.get("_pitch_meter")
			if pm != null and pm.has_method("set_target_midi"):
				pm.call("set_target_midi", 67, MusicTheory.INSTRUMENT_VOICE)
			var k_trail: Array[Dictionary] = []
			var k_pts: Array[float] = [
				60.0, 60.1, 60.4, 61.1, 62.0, 63.1, 64.3, 65.5, 66.4, 66.9,
				67.1, 67.3, 67.8, 68.1, 67.8, 67.4, 67.1, 67.0, 67.02, 67.0, 67.0
			]
			for ki in range(k_pts.size()):
				var kt: float = 1.28 + float(ki) * 0.06
				var km: float = k_pts[ki]
				k_trail.append({"t": kt, "midi": km, "on_target": absf(km - 67.0) < 0.55, "dir": -1 if km < 66.45 else (1 if km > 67.55 else 0)})
			kar.set("_pitch_trail", k_trail)
			kar.call("_on_mic_pitch", {"detected": true, "midi_float": 67.0, "full_name": "G4", "cents": 0.0, "rms": 0.16})
			kar.set("_playing", false)
			var kc = kar.get("_canvas")
			if kc != null and kc is Control:
				(kc as Control).queue_redraw()
		_reset_scroll()
		await _capture("11_karaoke_mode")

	# 12. Progress / Badges
	if _should_capture("progress_badges"):
		_dismiss_all_overlays()
		_select_main_nav(["progress", "badges"])
		_reset_scroll()
		await _capture("12_progress_badges")

	# 13. Profile & Settings Overlay
	if _should_capture("profile_settings"):
		_dismiss_all_overlays()
		_select_main_nav(["learn"])
		if _main.has_method("_open_profile_screen"):
			_main.call("_open_profile_screen")
			await _capture("13_profile_settings")
			_dismiss_all_overlays()

	# 14. Active Lesson Session: Piano Chords
	if _should_capture("lesson_piano_chords"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		var piano_lesson := Curriculum.find_lesson("piano_chords_major", MusicTheory.INSTRUMENT_PIANO)
		if not piano_lesson.is_empty() and _main.has_method("_launch_lesson"):
			_main.call("_launch_lesson", piano_lesson)
			await _capture("14_lesson_piano_chords")
			_dismiss_all_overlays()

	# 15. Active Lesson Session: Violin Play-Along
	if _should_capture("lesson_violin_play_along"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VIOLIN)
		var violin_lesson := Curriculum.find_lesson("violin_play_along", MusicTheory.INSTRUMENT_VIOLIN)
		if not violin_lesson.is_empty() and _main.has_method("_launch_lesson"):
			_main.call("_launch_lesson", violin_lesson)
			await _capture("15_lesson_violin_play_along")
			_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 16. Optional Onboarding Overlay
	if _should_capture("onboarding"):
		var ob = _main.get("_onboarding_overlay")
		if ob != null and ob is Control:
			_dismiss_all_overlays()
			if ob.has_method("open"):
				ob.call("open")
			else:
				ob.visible = true
			await _capture("16_onboarding")
			ob.visible = false

	if _screen_filter.has("onboarding_step2"):
		var ob2 = _main.get("_onboarding_overlay")
		if ob2 != null and ob2 is Control:
			_dismiss_all_overlays()
			if ob2.has_method("open"):
				ob2.call("open")
			else:
				ob2.visible = true
			if ob2.has_method("set_step"):
				ob2.call("set_step", 2)
			await _capture("16b_onboarding_step2")
			ob2.visible = false

	# Extra README 3-tier notation shots (Cello = Staff + Thin Pitch Bar, Singing = Pitch Bar Only)
	if _profile == "readme" or _screen_filter.has("songbook_cello"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_CELLO)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		_reset_scroll()
		await _capture("17_songbook_cello_thin_pitch")

	if _profile == "readme" or _screen_filter.has("songbook_voice"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		var sb_v = _main.get("_songbook_screen")
		if sb_v != null:
			var lane_v = sb_v.get("_play_lane")
			var meter_v = sb_v.get("_meter")
			if lane_v != null and lane_v.has_method("feed_live_pitch"):
				var glide_pts: Array[float] = [
					60.2, 60.6, 61.1, 61.8, 62.3, 62.8, 63.2, 63.6, 63.9, 64.0,
					64.1, 64.0, 63.7, 63.2, 62.6, 62.1, 62.0, 62.2, 62.7, 63.4,
					63.8, 64.0, 64.05, 64.0
				]
				for gp in glide_pts:
					var gi: Dictionary = {
						"detected": true,
						"midi_float": gp,
						"full_name": MusicTheory.midi_to_full_name(int(round(gp))),
						"cents": (gp - round(gp)) * 100.0,
						"rms": 0.16,
					}
					lane_v.call("feed_live_pitch", gi)
					if meter_v != null and meter_v.has_method("feed_pitch"):
						meter_v.call("feed_pitch", gi)
		_reset_scroll()
		await _capture("18_songbook_singing_pitch_bar")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 19. Practice -> Sight-Reading Sprint (active Grand Staff + Note Pad + Timer)
	if _should_capture("sight_reading_sprint"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["sprint", "practice"])
		_select_practice_submode("sprint")
		var sprint_scr = _main.get("_sprint_screen")
		if sprint_scr == null:
			var phub = _main.get("_practice_hub")
			if phub != null:
				sprint_scr = phub.get("sprint_screen")
		if sprint_scr != null and sprint_scr.has_method("start_sprint"):
			sprint_scr.call("start_sprint", "sprint")
		_reset_scroll()
		await _capture("19_sight_reading_sprint")
		if sprint_scr != null and sprint_scr.has_method("stop_sprint"):
			sprint_scr.call("stop_sprint")

	# 19b. Practice -> Sight-Reading Sprint with Interactive Bamboo Dizi Holes Underneath!
	if _should_capture("sight_reading_dizi"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_DIZI)
		_select_main_nav(["sprint", "practice"])
		_select_practice_submode("sprint")
		var sprint_d = _main.get("_sprint_screen")
		if sprint_d == null:
			var phub_d = _main.get("_practice_hub")
			if phub_d != null:
				sprint_d = phub_d.get("sprint_screen")
		if sprint_d != null:
			if sprint_d.has_method("refresh"):
				sprint_d.call("refresh")
			if sprint_d.has_method("set_use_instrument_input"):
				sprint_d.call("set_use_instrument_input", true)
			if sprint_d.has_method("start_sprint"):
				sprint_d.call("start_sprint", "sprint")
			var dw = sprint_d.call("get_active_instrument_widget") if sprint_d.has_method("get_active_instrument_widget") else null
			if dw is WindFingeringWidget:
				(dw as WindFingeringWidget).toggle_dizi_hole(0)
				(dw as WindFingeringWidget).toggle_dizi_hole(1)
				(dw as WindFingeringWidget).toggle_dizi_hole(2)
		_reset_scroll()
		await _capture("24_sight_reading_dizi_holes")
		if sprint_d != null and sprint_d.has_method("stop_sprint"):
			sprint_d.call("stop_sprint")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 20 & 21. Active Lesson Session: Teach-First Card -> Black-Ink Play-From-Staff Phrase
	if _should_capture("lesson_teach_first") or _should_capture("lesson_staff_phrase"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		var staff_lesson := Curriculum.find_lesson("staff_play_first_notes", MusicTheory.INSTRUMENT_PIANO)
		if not staff_lesson.is_empty() and _main.has_method("_launch_lesson"):
			_main.call("_launch_lesson", staff_lesson)
			if _should_capture("lesson_teach_first"):
				_reset_scroll()
				await _capture("20_lesson_teach_first")
			if _should_capture("lesson_staff_phrase"):
				var lesson_ov = _main.get("_lesson_overlay")
				if lesson_ov != null and lesson_ov.has_method("dismiss_teach_card"):
					lesson_ov.call("dismiss_teach_card")
				_reset_scroll()
				await _capture("21_lesson_staff_phrase")
			_dismiss_all_overlays()

	# 22. Songs -> Songbook Two-Hand Multi-System Page View (Minuet in G on Piano)
	if _should_capture("songbook_page_view"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		var sb_scr = _main.get("_songbook_screen")
		if sb_scr != null:
			if sb_scr.has_method("_select_song"):
				sb_scr.call("_select_song", "minuet_in_g")
			if sb_scr.has_method("set_view_mode"):
				sb_scr.call("set_view_mode", "page")
		_reset_scroll()
		await _capture("22_songbook_page_view")
		if sb_scr != null and sb_scr.has_method("set_view_mode"):
			sb_scr.call("set_view_mode", "scroll")

	# 23. Import Dialog -> Record Melody (Mic) Tab with transcribed sample hum sheet music!
	if _should_capture("record_melody_dialog"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		var imp_dlg = _main.get("_import_dialog")
		if imp_dlg != null and imp_dlg.has_method("open_dialog"):
			imp_dlg.call("open_dialog", "record")
			if imp_dlg.has_method("load_sample_hum"):
				imp_dlg.call("load_sample_hum")
			await _capture("23_record_melody_dialog")
			if imp_dlg.has_method("_close_dialog"):
				imp_dlg.call("_close_dialog")

	# 25. Flagship Singing Course -> 6-Unit Learn Path with Voice Range Pill
	if _should_capture("learn_path_singing"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
		_select_main_nav(["learn"])
		_reset_scroll()
		await _capture("25_learn_path_singing")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 26. Flagship Singing Course -> Active Vocal Siren Glide Lesson (Parabolic Glide Curve!)
	if _should_capture("lesson_vocal_siren_glide"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
		var siren_lesson := Curriculum.find_lesson("sing_sirens", MusicTheory.INSTRUMENT_VOICE)
		if not siren_lesson.is_empty() and _main.has_method("_launch_lesson"):
			_main.call("_launch_lesson", siren_lesson)
			var lesson_ov = _main.get("_lesson_overlay")
			if lesson_ov != null and lesson_ov.has_method("dismiss_teach_card"):
				lesson_ov.call("dismiss_teach_card")
				await _wait_frames(3)
				var vlane = lesson_ov.get("_active_vocal_lane")
				var vmeter = lesson_ov.get("_active_pitch_meter")
				if vlane != null and vlane.has_method("feed_pitch"):
					var pts: Array[float] = [60.0, 60.0, 60.2, 60.7, 61.3, 62.0, 62.8, 63.4, 63.9, 64.0, 64.0, 63.5, 62.9, 62.3]
					for pm in pts:
						var pinfo: Dictionary = {
							"detected": true,
							"midi_float": pm,
							"full_name": MusicTheory.midi_to_full_name(int(round(pm))),
							"cents": (pm - round(pm)) * 100.0,
							"rms": 0.15,
						}
						vlane.call("feed_pitch", pinfo, 0.06)
						if vmeter != null and vmeter.has_method("feed_pitch"):
							vmeter.call("feed_pitch", pinfo)
			_reset_scroll()
			await _capture("26_lesson_vocal_siren_glide")
			_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 27. Daily Pitch -> Auto-Detect Range & 60s Siren Warm-Up
	if _should_capture("daily_pitch_siren_warmup"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
		_select_main_nav(["practice", "daily"])
		_select_practice_submode("daily")
		_reset_scroll()
		await _capture("27_daily_pitch_siren_warmup")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 28. Import Dialog -> Photo OMR + Gemini AI Scan Tab
	if _should_capture("photo_omr_gemini"):
		_dismiss_all_overlays()
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		_select_main_nav(["songs", "pop"])
		_select_songs_submode("songbook")
		var imp_dlg2 = _main.get("_import_dialog")
		if imp_dlg2 != null and imp_dlg2.has_method("open_dialog"):
			imp_dlg2.call("open_dialog", "omr")
			await _capture("28_photo_omr_gemini")
			if imp_dlg2.has_method("_close_dialog"):
				imp_dlg2.call("_close_dialog")


func _select_main_nav(candidates: Array[String]) -> void:
	var nav_btns = _main.get("_nav_btns")
	if typeof(nav_btns) == TYPE_DICTIONARY:
		for cid in candidates:
			if nav_btns.has(cid):
				if _main.has_method("_select_nav"):
					_main.call("_select_nav", cid)
					return
	# Fallback: try calling _select_nav with first candidate
	if not candidates.is_empty() and _main.has_method("_select_nav"):
		_main.call("_select_nav", candidates[0])


func _select_songs_submode(mode_id: String) -> void:
	var songs_hub = _main.get("_songs_hub")
	if songs_hub != null and songs_hub.has_method("select_mode"):
		var mode_btns = songs_hub.get("_mode_btns")
		if typeof(mode_btns) != TYPE_DICTIONARY or mode_btns.has(mode_id):
			songs_hub.call("select_mode", mode_id)


func _select_practice_submode(mode_id: String) -> void:
	for prop in ["_practice_hub", "_studio_hub"]:
		var hub = _main.get(prop)
		if hub != null:
			for meth in ["select_mode", "select_subtab", "select_tab"]:
				if hub.has_method(meth):
					var btns = hub.get("_mode_btns")
					if btns == null:
						btns = hub.get("_tab_btns")
					if typeof(btns) != TYPE_DICTIONARY or btns.has(mode_id):
						hub.call(meth, mode_id)
						return


func _select_theory_subtab(subtab_id: String) -> void:
	var theory = _main.get("_theory_screen")
	if theory != null and theory.has_method("select_subtab"):
		theory.call("select_subtab", subtab_id)


func _dismiss_all_overlays() -> void:
	for prop in ["_inst_popover", "_profile_overlay", "_song_picker_dialog", "_import_dialog", "_onboarding_overlay"]:
		var node = _main.get(prop)
		if node != null and node is Control:
			node.visible = false
	var lesson_ov = _main.get("_lesson_overlay")
	if lesson_ov != null and lesson_ov is Control and lesson_ov.visible:
		if lesson_ov.has_method("_exit_session"):
			lesson_ov.call("_exit_session")
		else:
			lesson_ov.visible = false


func _reset_scroll() -> void:
	var scrolls: Array[Node] = []
	_find_nodes_by_class(_main, "ScrollContainer", scrolls)
	for s in scrolls:
		var sc := s as ScrollContainer
		if sc != null:
			sc.scroll_vertical = 0
			sc.scroll_horizontal = 0


func _find_nodes_by_class(node: Node, cls_name: String, out: Array[Node]) -> void:
	if node.get_class() == cls_name:
		out.append(node)
	for child in node.get_children():
		_find_nodes_by_class(child, cls_name, out)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture(shot_name: String) -> void:
	await _wait_frames(4)
	var vp := get_viewport()
	var vis_rect := vp.get_visible_rect()
	var vp_w := vis_rect.size.x
	var vp_h := vis_rect.size.y

	var img := vp.get_texture().get_image()
	var out_path := _out_dir.path_join(shot_name + ".png")
	var err := img.save_png(out_path)
	if err != OK:
		printerr("ERROR: Failed to save %s (err=%d)" % [out_path, err])

	var audit := _audit_layout(shot_name, vp_w, vp_h)
	_report_json.append(audit)

	var h_ov: Array = audit["h_overflows"]
	var v_ov: Array = audit["v_overflows"]
	var tiny: Array = audit["tiny_buttons"]
	var clip: Array = audit["clipped_texts"]

	_total_overflows += h_ov.size()
	_total_v_overflows += v_ov.size()
	_total_tiny_btns += tiny.size()
	_total_clipped_text += clip.size()

	var status := "PASS"
	if h_ov.size() > 0 or v_ov.size() > 0 or tiny.size() > 0 or clip.size() > 0:
		status = "ISSUES (h_overflow=%d, v_overflow=%d, tiny_btn=%d, clipped_text=%d)" % [
			h_ov.size(), v_ov.size(), tiny.size(), clip.size()
		]
	_log("LAYOUT CHECK: %s [%dx%d png | %.0fx%.0f logical] -> %s" % [
		shot_name, img.get_width(), img.get_height(), vp_w, vp_h, status
	])

	var shown := 0
	for item in h_ov:
		if shown < 8:
			_log("  [H-OVERFLOW] %s" % item)
			shown += 1
	if h_ov.size() > shown:
		_log("  [H-OVERFLOW] ... and %d more" % (h_ov.size() - shown))

	shown = 0
	for item in v_ov:
		if shown < 5:
			_log("  [V-OVERFLOW] %s" % item)
			shown += 1

	shown = 0
	for item in tiny:
		if shown < 5:
			_log("  [TINY-BTN]   %s" % item)
			shown += 1
	if tiny.size() > shown:
		_log("  [TINY-BTN]   ... and %d more" % (tiny.size() - shown))

	shown = 0
	for item in clip:
		if shown < 8:
			_log("  [CLIP-TEXT]  %s" % item)
			shown += 1
	if clip.size() > shown:
		_log("  [CLIP-TEXT]  ... and %d more" % (clip.size() - shown))


func _audit_layout(shot_name: String, vp_w: float, vp_h: float) -> Dictionary:
	var h_overflows: Array[String] = []
	var v_overflows: Array[String] = []
	var tiny_buttons: Array[String] = []
	var clipped_texts: Array[String] = []

	var root_to_audit: Node = _get_active_audit_root()
	_walk_controls(root_to_audit, vp_w, vp_h, false, h_overflows, v_overflows, tiny_buttons, clipped_texts)

	return {
		"screen": shot_name,
		"viewport": [vp_w, vp_h],
		"h_overflows": h_overflows,
		"v_overflows": v_overflows,
		"tiny_buttons": tiny_buttons,
		"clipped_texts": clipped_texts,
	}


func _get_active_audit_root() -> Node:
	# When a full-screen overlay or modal dialog is active, audit only that active layer
	# so obscured background shell nodes don't pollute overlay/dialog reports.
	for prop in ["_onboarding_overlay", "_lesson_overlay", "_profile_overlay", "_import_dialog", "_song_picker_dialog", "_inst_popover"]:
		var node = _main.get(prop)
		if node != null and node is Control and (node as Control).visible:
			return node
	return _main


func _walk_controls(
	node: Node,
	vp_w: float,
	vp_h: float,
	in_scroll: bool,
	h_overflows: Array[String],
	v_overflows: Array[String],
	tiny_buttons: Array[String],
	clipped_texts: Array[String]
) -> void:
	if node is Control:
		var ctrl := node as Control
		if not ctrl.is_visible_in_tree():
			return
		# Skip particle overlay
		if ctrl is CelebrationParticles:
			return

		var rect := ctrl.get_global_rect()
		var right := rect.position.x + rect.size.x
		var bottom := rect.position.y + rect.size.y
		var label_hint := _describe_control(ctrl)

		# 1. Horizontal overflow beyond viewport (only flag leaf/visual controls & panels to reduce container noise)
		var is_interesting_for_overflow := (
			ctrl is Button
			or ctrl is Label
			or ctrl is PanelContainer
			or ctrl is LineEdit
			or ctrl is TextEdit
			or ctrl is ProgressBar
			or ctrl.get_child_count() == 0
		)
		if is_interesting_for_overflow and rect.size.x > 1.0 and rect.size.y > 1.0:
			if right > vp_w + 2.0:
				h_overflows.append("%s right=%.0f (> %.0f by +%.0fpx, w=%.0f)" % [
					label_hint, right, vp_w, right - vp_w, rect.size.x
				])
			elif rect.position.x < -2.0:
				h_overflows.append("%s left=%.0f (< 0 by %.0fpx, w=%.0f)" % [
					label_hint, rect.position.x, -rect.position.x, rect.size.x
				])

		# 2. Non-scrolled vertical overflow (e.g., popovers/modals/bottom bars pushed off-screen)
		if not in_scroll and (ctrl is PanelContainer or ctrl is Button) and rect.size.y > 1.0:
			if bottom > vp_h + 2.0:
				v_overflows.append("%s bottom=%.0f (> %.0f by +%.0fpx, h=%.0f)" % [
					label_hint, bottom, vp_h, bottom - vp_h, rect.size.y
				])

		# 3. Undersized touch target buttons
		if ctrl is BaseButton and rect.size.x > 0.0 and rect.size.y > 0.0:
			if rect.size.y < 32.0 or rect.size.x < 32.0:
				tiny_buttons.append("%s size=%.0fx%.0f" % [label_hint, rect.size.x, rect.size.y])

		# 4. Clipped text on Buttons and Labels
		if ctrl is Button:
			var btn := ctrl as Button
			if not btn.text.is_empty():
				var font := btn.get_theme_font("font")
				var fsize := btn.get_theme_font_size("font_size")
				if font != null and fsize > 0:
					var text_w := font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
					var sb := btn.get_theme_stylebox("normal")
					var pad_x := 0.0
					if sb != null:
						pad_x = maxf(0.0, sb.content_margin_left) + maxf(0.0, sb.content_margin_right)
					var inner_w := rect.size.x - pad_x
					if btn.autowrap_mode == TextServer.AUTOWRAP_OFF and text_w > inner_w + 4.0:
						clipped_texts.append("%s text_w=%.0f > inner_w=%.0f (btn_w=%.0f)" % [
							label_hint, text_w, inner_w, rect.size.x
						])
		elif ctrl is Label:
			var lbl := ctrl as Label
			if not lbl.text.is_empty():
				var font := lbl.get_theme_font("font")
				var fsize := lbl.get_theme_font_size("font_size")
				if font != null and fsize > 0:
					if lbl.autowrap_mode == TextServer.AUTOWRAP_OFF:
						var text_w := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
						if text_w > rect.size.x + 4.0:
							clipped_texts.append("%s text_w=%.0f > lbl_w=%.0f" % [
								label_hint, text_w, rect.size.x
							])
					else:
						var line_h := font.get_height(fsize)
						var lines := lbl.get_line_count()
						var needed_h := float(lines) * line_h
						if lbl.text.length() >= 8 and rect.size.x < 70.0 and lines >= 4:
							clipped_texts.append("CRUSHED %s w=%.0f lines=%d" % [
								label_hint, rect.size.x, lines
							])
						elif lines > 0 and needed_h > rect.size.y + line_h * 0.6 and (lbl.clip_text or lbl.max_lines_visible > 0):
							clipped_texts.append("%s lines=%d needed_h=%.0f > lbl_h=%.0f" % [
								label_hint, lines, needed_h, rect.size.y
							])

	var child_in_scroll := in_scroll or (node is ScrollContainer)
	for child in node.get_children():
		_walk_controls(child, vp_w, vp_h, child_in_scroll, h_overflows, v_overflows, tiny_buttons, clipped_texts)


func _describe_control(ctrl: Control) -> String:
	var cls := ctrl.get_class()
	if ctrl.get_script() != null:
		var sp := str((ctrl.get_script() as Resource).resource_path).get_file().get_basename()
		if not sp.is_empty():
			cls = sp
	var extra := ""
	if ctrl is Button and not (ctrl as Button).text.is_empty():
		var t := (ctrl as Button).text.replace("\n", " ")
		if t.length() > 32:
			t = t.substr(0, 32) + "..."
		extra = " \"%s\"" % t
	elif ctrl is Label and not (ctrl as Label).text.is_empty():
		var t := (ctrl as Label).text.replace("\n", " ")
		if t.length() > 32:
			t = t.substr(0, 32) + "..."
		extra = " \"%s\"" % t
	return "%s(%s)%s" % [cls, ctrl.name, extra]


func _log(line: String) -> void:
	print(line)
	_report_lines.append(line)


func _write_reports() -> void:
	var txt_path := _out_dir.path_join("layout_report.txt")
	var f := FileAccess.open(txt_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_report_lines) + "\n")
		f.close()

	var json_path := _out_dir.path_join("layout_report.json")
	var jf := FileAccess.open(json_path, FileAccess.WRITE)
	if jf != null:
		jf.store_string(JSON.stringify(_report_json, "\t"))
		jf.close()
