extends Node

# Comprehensive headless test suite for Mulingo (runs with real autoloads active!).
# Run with:
#   godot --headless --path /path/to/mulingo res://tests/test_runner.tscn

var _passed := 0
var _failed := 0


func _ready() -> void:
	print("=== Mulingo Headless Test Suite ===")
	call_deferred("_run_all")


func _run_all() -> void:
	_test_music_theory()
	_test_yin_detector()
	_test_curriculum_and_exercises()
	_test_app_state_and_streaks()
	_test_audio_and_mic_engines()
	_test_widgets_and_main_scene()

	print("")
	print("===================================")
	print("Tests Passed: %d | Failed: %d" % [_passed, _failed])
	print("===================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _assert_near(a: float, b: float, eps: float, msg: String) -> void:
	_assert(absf(a - b) <= eps, "%s (got %.4f, expected %.4f +/- %.4f)" % [msg, a, b, eps])


func _test_music_theory() -> void:
	print("-- Testing MusicTheory --")
	_assert_near(MusicTheory.midi_to_freq(69), 440.0, 0.01, "A4 should be 440 Hz")
	_assert_near(MusicTheory.midi_to_freq(60), 261.6256, 0.05, "C4 should be ~261.63 Hz")
	_assert_near(MusicTheory.freq_to_midi_float(440.0), 69.0, 0.001, "440 Hz should map to MIDI 69")
	_assert(MusicTheory.midi_to_full_name(60) == "C4", "MIDI 60 is C4")
	_assert(MusicTheory.midi_to_solfege(64) == "Mi", "MIDI 64 (E) is Mi")

	# Staff positions
	var e4 := MusicTheory.midi_to_staff_step(64, "treble")
	_assert(int(e4["step"]) == 0, "E4 is bottom line (step 0) of treble staff")
	var c4 := MusicTheory.midi_to_staff_step(60, "treble")
	_assert(int(c4["step"]) == -2, "C4 is ledger line below treble staff (step -2)")
	var g2 := MusicTheory.midi_to_staff_step(43, "bass")
	_assert(int(g2["step"]) == 0, "G2 is bottom line (step 0) of bass staff")

	# Guitar chord MIDI verification
	var em_midis := MusicTheory.guitar_chord_midis("Em")
	_assert(em_midis.size() == 6, "Em chord rings all 6 strings")
	_assert(em_midis[0] == 40 and em_midis[1] == 47, "Em low E=40, A-fret-2=47")
	var c_midis := MusicTheory.guitar_chord_midis("C")
	_assert(c_midis.size() == 5, "C open chord mutes low E and rings 5 strings")
	_assert(c_midis[0] == 48, "C chord lowest sounding note is C3 (48)")

	# Pitch matching tolerance
	_assert(MusicTheory.pitch_matches_target(60.2, 60, 45.0), "+20 cents matches within 45c")
	_assert(not MusicTheory.pitch_matches_target(60.8, 60, 45.0), "+80 cents fails 45c tolerance")


func _test_yin_detector() -> void:
	print("-- Testing YinDetector (synthetic voice & guitar tones) --")
	var sr := 44100.0
	var n := 2048

	# Silence rejection
	var silence := PackedFloat32Array()
	silence.resize(n)
	silence.fill(0.0)
	var res_silent := YinDetector.detect(silence, sr)
	_assert(not bool(res_silent["detected"]), "Silence should not trigger pitch detection")

	# Synthetic notes spanning Guitar Low E2 up to Kids C5 with harmonics
	var test_freqs := [82.41, 196.0, 261.63, 329.63, 440.0, 523.25]
	for target_f in test_freqs:
		var buf := PackedFloat32Array()
		buf.resize(n)
		for i in range(n):
			var t := float(i) / sr
			buf[i] = 0.65 * sin(TAU * target_f * t) + 0.25 * sin(TAU * target_f * 2.0 * t) + 0.10 * sin(TAU * target_f * 3.0 * t)
		var res := YinDetector.detect(buf, sr)
		_assert(bool(res["detected"]), "YIN should detect %.2f Hz" % target_f)
		var detected_f := float(res["frequency"])
		var cents_err := absf(1200.0 * (log(detected_f / target_f) / log(2.0)))
		_assert(cents_err <= 8.0, "YIN accuracy for %.2f Hz should be <= 8 cents (got %.2f Hz, err %.2f c)" % [target_f, detected_f, cents_err])


func _test_curriculum_and_exercises() -> void:
	print("-- Testing Curriculum & ExerciseGenerator across Piano, Guitar, Singing --")
	for inst in [MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_VOICE]:
		var units := Curriculum.get_units_for_instrument(inst)
		_assert(units.size() >= 6, "Instrument %s should have at least 6 curriculum units" % inst)
		var total_lessons := 0
		for u in units:
			for lesson in u["lessons"]:
				total_lessons += 1
				var exs := ExerciseGenerator.generate_for_lesson(lesson, inst, "kids")
				_assert(exs.size() >= 3, "Lesson %s (%s) should generate >= 3 exercises" % [lesson["id"], inst])
				for ex in exs:
					_assert(ex.has("type") and ex.has("prompt"), "Exercise has type & prompt")
		_assert(total_lessons >= 16, "Instrument %s should expose >= 16 lessons" % inst)

		for mode in ["mixed", "ear", "mic"]:
			var daily := ExerciseGenerator.generate_daily_pitch(mode, inst, "alto")
			_assert(daily.size() == 6, "Daily pitch (%s, %s) should generate 6 exercises" % [mode, inst])


func _test_app_state_and_streaks() -> void:
	print("-- Testing AppState multi-profile, streaks & badges --")
	var state_script := load("res://scripts/autoload/app_state.gd")
	var st = state_script.new()
	st.save_path = "user://mulingo_unit_test_save.json"
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.save_path))
	st.load_state()

	_assert(st.get_profiles().size() == 1, "Starts with 1 default profile")
	var p2: String = str(st.create_profile("Maya", "cat", MusicTheory.INSTRUMENT_GUITAR, "kids"))
	_assert(st.get_profiles().size() == 2, "Second kid profile created")
	_assert(st.get_active_instrument() == MusicTheory.INSTRUMENT_GUITAR, "Active instrument matches new profile")

	# Day 1: guitar lesson
	st.today_override = "2026-12-20"
	var r1: Dictionary = st.record_session_complete("guitar_chords_1", false, 1.0, 40, 15, MusicTheory.INSTRUMENT_GUITAR)
	_assert(int(r1["streak"]) == 1, "Day 1 streak is 1")
	_assert(int(r1["stars"]) == 3, "100% accuracy awards 3 stars")
	_assert((r1["new_badges"] as Array).has("guitar_hero"), "Guitar lesson unlocks guitar_hero badge")
	_assert((r1["new_badges"] as Array).has("pitch_perfect"), "100% unlocks pitch_perfect badge")

	# Day 2: singing lesson
	st.today_override = "2026-12-21"
	var r2: Dictionary = st.record_session_complete("sing_warmup", false, 0.85, 35, 12, MusicTheory.INSTRUMENT_VOICE)
	_assert(int(r2["streak"]) == 2, "Consecutive day increments streak to 2")
	_assert((r2["new_badges"] as Array).has("songbird"), "Singing lesson unlocks songbird badge")
	_assert((r2["new_badges"] as Array).has("multi_instrument"), "2nd instrument unlocks multi_instrument badge")

	# Day 3: daily pitch
	st.today_override = "2026-12-22"
	var r3: Dictionary = st.record_session_complete("daily_pitch_mixed", true, 0.9, 50, 20, MusicTheory.INSTRUMENT_VOICE)
	_assert(int(r3["streak"]) == 3, "Day 3 streak hits 3")
	_assert((r3["new_badges"] as Array).has("streak_3"), "3-day streak unlocks streak_3 badge")
	_assert(st.is_daily_pitch_done_today(), "Daily pitch marked completed today")

	# Day 6 (missed 2 days -> streak resets to 1)
	st.today_override = "2026-12-25"
	var r4: Dictionary = st.record_session_complete("piano_keys_1", false, 0.8, 30, 10, MusicTheory.INSTRUMENT_PIANO)
	_assert(int(r4["streak"]) == 1, "Missing days resets current streak to 1")
	_assert(int(st.get_active_profile()["best_streak"]) == 3, "Best streak preserved at 3")

	_assert(st.delete_profile(p2), "Can delete extra profile")
	_assert(st.get_profiles().size() == 1, "Back to 1 profile")
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.save_path))
	st.free()


func _test_audio_and_mic_engines() -> void:
	print("-- Testing AudioEngine & MicPitchEngine autoloads --")
	AudioEngine.play_note(60, 0.3, "piano")
	AudioEngine.play_guitar_chord("G", 0.5)
	AudioEngine.play_note(64, 0.3, "voice")
	_assert(AudioEngine.is_playing_audio(), "AudioEngine activates voices cleanly")
	AudioEngine.stop_all()
	_assert(not AudioEngine.is_playing_audio(), "AudioEngine stops cleanly")

	MicPitchEngine.start_listening()
	_assert(MicPitchEngine.is_listening(), "MicPitchEngine starts listening cleanly")
	MicPitchEngine.inject_simulated_midi(69.0, 0.5)
	MicPitchEngine.stop_listening()
	_assert(not MicPitchEngine.is_listening(), "MicPitchEngine stops cleanly")


func _test_widgets_and_main_scene() -> void:
	print("-- Testing Widgets, Lessons & Full Main Scene --")
	# GuitarFretboardWidget chord matching
	var gf := GuitarFretboardWidget.new()
	gf.load_chord_diagram("C", true)
	_assert(not gf.matches_chord("C"), "Empty chord guide does not yet match C")
	gf.load_chord_diagram("C", false)
	_assert(gf.matches_chord("C"), "Loaded C diagram matches C chord")
	gf.free()

	# VocalPitchLaneWidget pitch locking & melody completion
	var lane := VocalPitchLaneWidget.new()
	var sig_state := {"locked": 0, "completed": false}
	lane.target_note_locked.connect(func(_s): sig_state["locked"] = int(sig_state["locked"]) + 1)
	lane.all_targets_completed.connect(func(): sig_state["completed"] = true)
	lane.configure_targets([60, 64], 0.3, false)
	var c4_info := MusicTheory.freq_to_note_info(MusicTheory.midi_to_freq(60))
	c4_info["detected"] = true
	for _i in range(8):
		lane.feed_pitch(c4_info, 0.05)
	_assert(int(sig_state["locked"]) == 1, "Holding C4 locks step 1 on VocalPitchLaneWidget")
	var e4_info := MusicTheory.freq_to_note_info(MusicTheory.midi_to_freq(64))
	e4_info["detected"] = true
	for _i in range(8):
		lane.feed_pitch(e4_info, 0.05)
	_assert(int(sig_state["locked"]) == 2 and bool(sig_state["completed"]), "Holding E4 completes vocal melody on VocalPitchLaneWidget")
	lane.free()

	# Instantiate full Main scene inside tree & exercise screens + lessons
	var packed := load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Main scene loads cleanly")
	if packed != null:
		var main_node := packed.instantiate()
		add_child(main_node)
		_assert(main_node.get_child_count() > 0, "Main scene builds UI tree cleanly")

		# Switch navigation tabs & studio instruments
		main_node._select_nav("daily")
		main_node._select_nav("studio")
		main_node._studio_screen.select_studio_tab(MusicTheory.INSTRUMENT_GUITAR)
		main_node._studio_screen.select_studio_tab(MusicTheory.INSTRUMENT_VOICE)
		main_node._studio_screen.select_studio_tab(MusicTheory.INSTRUMENT_PIANO)
		main_node._select_nav("badges")
		main_node._select_nav("learn")

		# Launch a Piano chord lesson, a Guitar chord lesson, and a Singing lesson!
		var p_lesson := Curriculum.find_lesson("piano_chords_major", MusicTheory.INSTRUMENT_PIANO)
		main_node._launch_lesson(p_lesson)
		_assert(main_node._lesson_overlay.visible, "Piano chord lesson opens cleanly")
		main_node._lesson_overlay._exit_session()

		var g_lesson := Curriculum.find_lesson("guitar_chords_1", MusicTheory.INSTRUMENT_GUITAR)
		main_node._launch_lesson(g_lesson)
		_assert(main_node._lesson_overlay.visible, "Guitar chord lesson opens cleanly")
		main_node._lesson_overlay._exit_session()

		var s_lesson := Curriculum.find_lesson("sing_melodies", MusicTheory.INSTRUMENT_VOICE)
		main_node._launch_lesson(s_lesson)
		_assert(main_node._lesson_overlay.visible, "Singing melody lesson opens cleanly")
		main_node._lesson_overlay._exit_session()

		remove_child(main_node)
		main_node.free()
