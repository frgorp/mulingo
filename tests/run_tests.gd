extends Node

# Comprehensive headless test suite for Mulingo (all 5 instruments + Karaoke + YouTube Importer!).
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
	_test_youtube_importer()
	_test_composition_evaluator()
	_test_cloud_sync_merge()
	_test_duet_catalog()
	_test_pop_music_features()
	_test_world_scales_and_winds_brass()
	_test_songbook_catalog()
	_test_sheet_music_scanner()
	_test_curriculum_and_exercises()
	_test_app_state_and_streaks()
	_test_audio_and_mic_engines()
	_test_widgets_karaoke_and_main_scene()
	_test_design_system_widgets()
	_test_progression_and_onboarding()
	_test_acoustic_coach()
	_test_responsive_5tab_shell()
	_test_notation_and_literacy()
	_test_page_view_twohand_and_pop()
	_test_midi_musicxml_and_sprint()
	_test_shell_milestone_and_picker_wiring()
	_test_singing_pitch_contour_and_license()
	_test_local_secrets_config()
	_test_modular_instrument_plugins_and_firebase_v2()
	_test_melody_transcriber_and_record_tab()
	_test_sight_read_instrument_underneath()
	_test_audio_multisamples_and_low_processor()
	_test_flagship_singing_course()
	_test_small_mobile_ux_and_lesson_widgets()
	_test_gemini_omr_and_offline_backup()
	_test_mobile_hidpi_scaling_and_redesign()
	_test_learning_upgrades_chords_singing_srs()
	_test_android_stability_and_wave2_learning()
	_test_wave3_karaoke_composer_studio_tools()

	AudioEngine.stop_all()
	MicPitchEngine.stop_listening()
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
	print("-- Testing MusicTheory (Notes, Chords, Scales, Violin/Cello, Intonation Tips) --")
	_assert_near(MusicTheory.midi_to_freq(69), 440.0, 0.01, "A4 should be 440 Hz")
	_assert_near(MusicTheory.midi_to_freq(60), 261.6256, 0.05, "C4 should be ~261.63 Hz")
	_assert_near(MusicTheory.freq_to_midi_float(440.0), 69.0, 0.001, "440 Hz should map to MIDI 69")
	_assert(MusicTheory.midi_to_full_name(60) == "C4", "MIDI 60 is C4")
	_assert(MusicTheory.midi_to_solfege(64) == "Mi", "MIDI 64 (E) is Mi")

	# Staff positions
	_assert(int(MusicTheory.midi_to_staff_step(64, "treble")["step"]) == 0, "E4 is bottom line of treble staff")
	_assert(int(MusicTheory.midi_to_staff_step(60, "treble")["step"]) == -2, "C4 is ledger line below treble")
	_assert(int(MusicTheory.midi_to_staff_step(43, "bass")["step"]) == 0, "G2 is bottom line of bass staff")

	# Guitar & Ukulele chord MIDI verification
	var em_midis := MusicTheory.guitar_chord_midis("Em")
	_assert(em_midis.size() == 6 and em_midis[0] == 40, "Em rings all 6 strings from E2")
	var c_midis := MusicTheory.guitar_chord_midis("C")
	_assert(c_midis.size() == 5 and c_midis[0] == 48, "C rings 5 strings from C3")
	var uke_c := MusicTheory.ukulele_chord_midis("C")
	_assert(uke_c.size() == 4 and uke_c == [67, 60, 64, 72], "Ukulele C chord is G4-C4-E4-C5")
	var uke_f := MusicTheory.ukulele_chord_midis("F")
	_assert(uke_f.size() == 4 and uke_f == [69, 60, 65, 69], "Ukulele F chord is A4-C4-F4-A4")

	# Violin & Cello finger positions
	var v_fsharp := MusicTheory.bowed_finger_position(MusicTheory.INSTRUMENT_VIOLIN, 66) # F#4 on D string
	_assert(str(v_fsharp["string_name"]) == "D" and int(v_fsharp["finger"]) == 2, "Violin F#4 is 2nd finger on D string")
	var c_e3 := MusicTheory.bowed_finger_position(MusicTheory.INSTRUMENT_CELLO, 52) # E3 on D string
	_assert(str(c_e3["string_name"]) == "D" and int(c_e3["finger"]) == 1, "Cello E3 is 1st finger on D string")

	# Teacher intonation feedback
	var tip_ok := MusicTheory.get_intonation_tip(MusicTheory.INSTRUMENT_VIOLIN, 6.0, 20.0)
	_assert(str(tip_ok["status"]) == "in_tune", "+6c is in tune")
	var tip_sharp := MusicTheory.get_intonation_tip(MusicTheory.INSTRUMENT_VIOLIN, 35.0, 20.0)
	_assert(str(tip_sharp["status"]) == "sharp" and str(tip_sharp["tip"]).contains("scroll"), "Violin sharp tip mentions scroll")
	var tip_flat := MusicTheory.get_intonation_tip(MusicTheory.INSTRUMENT_CELLO, -30.0, 20.0)
	_assert(str(tip_flat["status"]) == "flat" and str(tip_flat["tip"]).contains("bridge"), "Cello flat tip mentions bridge")

	# Major & Natural Minor scales (1-octave AND 2-octave!)
	var c_maj_up_down := MusicTheory.get_scale_midis(60, "major", true)
	_assert(c_maj_up_down.size() == 15 and c_maj_up_down[7] == 72 and c_maj_up_down[14] == 60, "C Major up & down has 15 notes")
	var c_maj_2oct := MusicTheory.get_scale_midis(48, "major", false, 2)
	_assert(c_maj_2oct.size() == 15 and c_maj_2oct[0] == 48 and c_maj_2oct[7] == 60 and c_maj_2oct[14] == 72, "2-Octave C Major spans C3 -> C4 -> C5 (15 notes)")
	var c_maj_2oct_ud := MusicTheory.get_scale_midis(48, "major", true, 2)
	_assert(c_maj_2oct_ud.size() == 29 and c_maj_2oct_ud[14] == 72 and c_maj_2oct_ud[28] == 48, "2-Octave up & down has 29 notes")
	var a_min := MusicTheory.get_scale_midis(57, "minor", false)
	_assert(a_min.size() == 8 and a_min[2] == 60 and a_min[5] == 65, "A Natural Minor has C and F")
	_assert(MusicTheory.interval_name(16) == "Major 10th" and MusicTheory.interval_name(24) == "Double Octave", "Compound & double-octave intervals supported")
	var v_3rd := MusicTheory.bowed_finger_position(MusicTheory.INSTRUMENT_VIOLIN, 84) # C6 on E string (3rd pos)
	_assert(str(v_3rd["string_name"]) == "E" and str(v_3rd["label"]).contains("3rd pos"), "Violin 3rd position fingerings work up to C6")
	var c_4th := MusicTheory.bowed_finger_position(MusicTheory.INSTRUMENT_CELLO, 64) # E4 on A string (4th pos)
	_assert(str(c_4th["string_name"]) == "A" and str(c_4th["label"]).contains("4th pos"), "Cello 4th position fingerings work up to E4")

	# Built-in Karaoke song charts
	var k_chart := MusicTheory.build_karaoke_chart(MusicTheory.KARAOKE_SONGS[0], "soprano")
	_assert((k_chart["events"] as Array).size() >= 10, "Built-in Twinkle karaoke chart has >= 10 timed lyric events")


func _test_yin_detector() -> void:
	print("-- Testing YinDetector (Cello, Guitar, Violin & Singing frequencies) --")
	var sr := 44100.0
	var n := 2048

	var silence := PackedFloat32Array()
	silence.resize(n)
	silence.fill(0.0)
	_assert(not bool(YinDetector.detect(silence, sr)["detected"]), "Silence rejected")

	# Span Cello G2 (98Hz), Guitar E2 (82.41Hz), Voice C4 (261.63Hz), Violin A4 (440Hz), Violin E5 (659.25Hz)
	var test_freqs := [82.41, 98.0, 196.0, 261.63, 440.0, 659.25]
	for target_f in test_freqs:
		var buf := PackedFloat32Array()
		buf.resize(n)
		for i in range(n):
			var t := float(i) / sr
			buf[i] = 0.62 * sin(TAU * target_f * t) + 0.26 * sin(TAU * target_f * 2.0 * t) + 0.12 * sin(TAU * target_f * 3.0 * t)
		var res := YinDetector.detect(buf, sr)
		_assert(bool(res["detected"]), "YIN detects %.2f Hz" % target_f)
		var detected_f := float(res["frequency"])
		var cents_err := absf(1200.0 * (log(detected_f / target_f) / log(2.0)))
		_assert(cents_err <= 8.0, "YIN accuracy for %.2f Hz <= 8c (got %.2fc)" % [target_f, cents_err])


func _test_youtube_importer() -> void:
	print("-- Testing YouTubeImporter (URL parsing, VTT, LRC, Pitch/Lyric merge) --")
	_assert(YouTubeImporter.extract_video_id("https://www.youtube.com/watch?v=dQw4w9WgXcQ") == "dQw4w9WgXcQ", "Standard YT watch URL")
	_assert(YouTubeImporter.extract_video_id("https://youtu.be/abcDEF12345?t=12") == "abcDEF12345", "Short youtu.be URL")
	_assert(YouTubeImporter.extract_video_id("https://youtube.com/shorts/999aaaBBB11") == "999aaaBBB11", "YT Shorts URL")
	_assert(YouTubeImporter.extract_video_id("not a url") == "", "Invalid URL returns empty")

	var vtt := "WEBVTT\n\n00:00:01.000 --> 00:00:03.000\n<c>Hello</c> music world\n\n00:00:03.500 --> 00:00:05.500\nSing in tune!\n"
	var vtt_ev := YouTubeImporter.parse_vtt_lyrics(vtt)
	_assert(vtt_ev.size() == 2 and str(vtt_ev[0]["lyric"]) == "Hello music world", "VTT parser strips tags & parses timestamps")

	var lrc := "[00:01.50] Twinkle twinkle\n[00:04.00] Little star\n"
	var lrc_ev := YouTubeImporter.parse_lrc_lyrics(lrc)
	_assert(lrc_ev.size() == 2 and absf(float(lrc_ev[0]["start"]) - 1.5) < 0.01, "LRC parser parses timestamps")

	var mock_pitches: Array[Dictionary] = [
		{"start": 1.6, "duration": 1.0, "midi": 64},
		{"start": 4.1, "duration": 1.0, "midi": 67},
	]
	var merged := YouTubeImporter.merge_lyrics_and_pitches(lrc_ev, mock_pitches, 60)
	_assert(merged.size() == 2 and int(merged[0]["midi"]) == 64 and int(merged[1]["midi"]) == 67, "Merged lyrics snap to detected pitch")
	var pitch_only := YouTubeImporter.merge_lyrics_and_pitches([], mock_pitches, 60)
	_assert(pitch_only.size() == 2 and str(pitch_only[0]["lyric"]).contains("E"), "Pitch-only merge works without captions")


func _test_composition_evaluator() -> void:
	print("-- Testing CompositionEvaluator (Happy, Sad, Festive, Spooky melodies) --")
	var too_short := CompositionEvaluator.evaluate([60, 64, -1, -1, -1, -1, -1, -1], "happy")
	_assert(not bool(too_short["passed"]), "Too few notes fails gracefully")

	var happy_ok := CompositionEvaluator.evaluate([60, 64, 67, 69, 67, 64, 62, 60], "happy")
	_assert(bool(happy_ok["passed"]), "Bright C Major melody passes Happy challenge")

	var sad_fail_major := CompositionEvaluator.evaluate([60, 62, 64, 65, 67, 65, 64, 60], "sad")
	_assert(not bool(sad_fail_major["passed"]), "Pure Major melody without Minor tones fails Sad challenge")

	var sad_ok := CompositionEvaluator.evaluate([67, 65, 63, 62, 60, 63, 62, 60], "sad")
	_assert(bool(sad_ok["passed"]), "Expressive C Minor melody with Eb passes Sad challenge")

	var festive_ok := CompositionEvaluator.evaluate([60, 64, 67, 72, 67, 69, 71, 72], "festive")
	_assert(bool(festive_ok["passed"]), "Bouncy Major fanfare melody passes Festive challenge")

	var spooky_ok := CompositionEvaluator.evaluate([60, 63, 66, 67, 68, 67, 63, 60], "spooky")
	_assert(bool(spooky_ok["passed"]), "Chromatic half-step minor melody passes Spooky challenge")


func _test_cloud_sync_merge() -> void:
	print("-- Testing CloudSync offline-first conflict-free merge --")
	var local_d := {
		"version": 1,
		"active_profile_id": "p1",
		"profiles": [
			{
				"id": "p1",
				"name": "Maya",
				"xp": 180,
				"gems": 40,
				"streak": 3,
				"best_streak": 4,
				"last_active_date": "2026-12-27",
				"badges": ["first_lesson", "piano_pro"],
				"daily_pitch_dates": ["2026-12-26"],
				"instruments_played": ["piano"],
				"completed_lessons": {
					"piano_1": {"stars": 2, "best_accuracy": 0.8, "completions": 1},
				},
			},
			{
				"id": "p_local_only",
				"name": "Leo",
				"xp": 50,
				"gems": 25,
				"streak": 1,
				"best_streak": 1,
				"last_active_date": "2026-12-27",
				"badges": [],
				"daily_pitch_dates": [],
				"instruments_played": ["ukulele"],
				"completed_lessons": {},
			},
		],
	}
	var remote_d := {
		"version": 1,
		"active_profile_id": "p1",
		"profiles": [
			{
				"id": "p1",
				"name": "Maya",
				"xp": 260,
				"gems": 35,
				"streak": 5,
				"best_streak": 5,
				"last_active_date": "2026-12-28",
				"badges": ["first_lesson", "duet_partner"],
				"daily_pitch_dates": ["2026-12-28"],
				"instruments_played": ["ukulele"],
				"completed_lessons": {
					"piano_1": {"stars": 3, "best_accuracy": 1.0, "completions": 2},
					"duet_koriko_waltz": {"stars": 3, "best_accuracy": 0.95, "completions": 1},
				},
			},
			{
				"id": "p_remote_only",
				"name": "Sam",
				"xp": 90,
				"gems": 30,
				"streak": 2,
				"best_streak": 2,
				"last_active_date": "2026-12-28",
				"badges": ["first_lesson"],
				"daily_pitch_dates": [],
				"instruments_played": ["violin"],
				"completed_lessons": {},
			},
		],
	}
	var merged := CloudSync.merge_save_data(local_d, remote_d)
	var profs: Array = merged.get("profiles", [])
	_assert(profs.size() == 3, "CloudSync merge preserves all 3 distinct learner profiles")
	var mp1: Dictionary = {}
	for pr in profs:
		if str(pr["id"]) == "p1":
			mp1 = pr
	_assert(int(mp1["xp"]) == 260 and int(mp1["gems"]) == 40, "Merge takes max XP and max Gems")
	_assert((mp1["badges"] as Array).size() == 3 and (mp1["badges"] as Array).has("duet_partner"), "Merge unions badges")
	_assert((mp1["daily_pitch_dates"] as Array).size() == 2, "Merge unions daily pitch dates")
	_assert(int(mp1["completed_lessons"]["piano_1"]["stars"]) == 3, "Merge takes best lesson stars")
	_assert(mp1["completed_lessons"].has("duet_koriko_waltz"), "Merge retains remote-only lessons")


func _test_duet_catalog() -> void:
	print("-- Testing DuetCatalog (All Songs x Easy/Medium/Hard x All 6 Instruments) --")
	_assert(DuetCatalog.SONGS.size() >= 5, "DuetCatalog provides >= 5 duet pieces (including Free Jam)")
	for s in DuetCatalog.SONGS:
		var sid: String = str(s["id"])
		if bool(s.get("is_free_jam", false)):
			continue
		for diff in DuetCatalog.DIFFICULTY_ORDER:
			for inst in MusicTheory.INSTRUMENT_ORDER:
				var e1 := DuetCatalog.build_part_events(sid, 1, diff, inst)
				var e2 := DuetCatalog.build_part_events(sid, 2, diff, inst)
				_assert(e1.size() >= 5 and e2.size() >= 5, "Duet %s (%s, %s) generates both player parts" % [sid, diff, inst])
		# Verify hard has >= easy event density
		var p1_e := DuetCatalog.build_part_events(sid, 1, "easy", MusicTheory.INSTRUMENT_PIANO)
		var p1_h := DuetCatalog.build_part_events(sid, 1, "hard", MusicTheory.INSTRUMENT_PIANO)
		_assert(p1_h.size() >= p1_e.size(), "Hard difficulty has >= events than Easy for %s" % sid)
	# Cello adaptation stays in bass range
	var cello_m := DuetCatalog.adapt_midi_for_instrument(72, MusicTheory.INSTRUMENT_CELLO)
	_assert(cello_m >= 38 and cello_m <= 60, "Cello duet note adapted into playable cello range")


func _test_pop_music_features() -> void:
	print("-- Testing Pop Music Features (Chords, Transposer, Capo, Backing Band & PopSongCatalog) --")
	# Pop color chords & inversions exist on Piano, Guitar, Ukulele
	for sym in ["Fmaj7", "Am7", "Em7", "G7", "Cadd9", "Dsus4"]:
		_assert(MusicTheory.PIANO_CHORDS.has(sym), "Piano supports pop chord %s" % sym)
		_assert(MusicTheory.GUITAR_CHORDS.has(sym), "Guitar supports pop chord %s" % sym)
	_assert(MusicTheory.PIANO_CHORDS.has("G_inv") and MusicTheory.PIANO_CHORDS.has("F_inv"), "Smooth piano inversions defined")
	_assert(MusicTheory.UKULELE_CHORDS.has("Am7") and MusicTheory.UKULELE_CHORDS.has("Cadd9"), "Ukulele supports pop chords")

	# Transposition & Capo helper
	_assert(MusicTheory.transpose_chord_symbol("C", 7) == "G", "Transpose C +7 -> G")
	_assert(MusicTheory.transpose_chord_symbol("Am7", 2) == "Bm7", "Transpose Am7 +2 -> Bm7")
	_assert(MusicTheory.transpose_chord_symbol("Fmaj7", 7) == "Cmaj7", "Transpose Fmaj7 +7 -> Cmaj7")
	var cap_bb := MusicTheory.capo_suggestion(10, MusicTheory.INSTRUMENT_GUITAR) # Bb Major
	_assert(int(cap_bb["capo"]) == 3 and str(cap_bb["shape_key"]) == "G", "Bb Major on Guitar recommends Capo 3 with G shapes")
	var cap_d := MusicTheory.capo_suggestion(2, MusicTheory.INSTRUMENT_UKULELE)
	_assert(int(cap_d["capo"]) == 2 and str(cap_d["shape_key"]) == "C", "D Major on Ukulele recommends Capo 2 with C shapes")

	# Backing band drums & bass synthesis
	AudioEngine.play_drum("kick", 0.8)
	AudioEngine.play_drum("snare", 0.7)
	AudioEngine.play_drum("hihat", 0.5)
	AudioEngine.play_note(36, 0.3, "bass", 0.8)
	_assert(AudioEngine.is_playing_audio(), "Backing band drums & bass synth activate cleanly")
	AudioEngine.stop_all()

	# PopSongCatalog charts across songs, keys & section loops
	_assert(PopSongCatalog.SONGS.size() >= 5, "PopSongCatalog provides >= 5 multi-section pop songs")
	for s in PopSongCatalog.SONGS:
		var sid := str(s["id"])
		var full_c := PopSongCatalog.build_chart(sid, 0, "all")
		var chorus_c := PopSongCatalog.build_chart(sid, 7, "chorus")
		_assert(full_c.size() >= 8, "Pop song %s has >= 8 bars across sections" % sid)
		_assert(chorus_c.size() >= 4, "Pop song %s chorus loop builds >= 4 transposed bars" % sid)


func _test_world_scales_and_winds_brass() -> void:
	print("-- Testing World Cultural Scales + Flute, Dizi & Trumpet Synthesis & Fingerings --")
	_assert(MusicTheory.INSTRUMENT_ORDER.size() == 9, "All 9 instruments registered (incl. Flute, Dizi, Trumpet)")
	_assert(MusicTheory.WORLD_SCALE_ORDER.size() >= 9, "At least 9 cultural world scales available")
	for wid in MusicTheory.WORLD_SCALE_ORDER:
		var midis := MusicTheory.get_world_scale_midis(wid)
		_assert(midis.size() >= 6, "World scale %s generates >= 6 notes" % wid)

	# Authentic Flute, Dizi & Trumpet fingerings
	var fl := MusicTheory.flute_fingering(74)
	_assert(bool(fl["high_oct"]), "Flute D5 uses focused upper register")
	var dz_low := MusicTheory.dizi_fingering(69)
	_assert(str(dz_low["jianpu"]) == "5" and not bool(dz_low["overblow"]), "Dizi A4 is Jianpu 5 (all 6 holes closed)")
	var dz_hi := MusicTheory.dizi_fingering(86)
	_assert(bool(dz_hi["overblow"]), "Dizi D6 triggers Overblow high register")
	var tp_open := MusicTheory.trumpet_valves(58) # Concert Bb3 = Written C4 (Open!)
	_assert(str(tp_open["combo"]) == "OPEN (0)", "Trumpet Concert Bb3 (Written C4) is Open (0 valves)")
	var tp_e := MusicTheory.trumpet_valves(62) # Concert D4 = Written E4 (Valves 1-2!)
	_assert(str(tp_e["combo"]) == "Valves 1-2", "Trumpet Concert D4 (Written E4) is Valves 1-2")

	# Synthesis check for Flute, Dizi & Trumpet
	AudioEngine.play_note(74, 0.25, "flute")
	AudioEngine.play_note(74, 0.25, "dizi")
	AudioEngine.play_note(65, 0.25, "trumpet")
	_assert(AudioEngine.is_playing_audio(), "Flute, Dizi & Trumpet timbres synthesize cleanly")
	AudioEngine.stop_all()

	# Widget smoke tests
	var wf := WindFingeringWidget.new()
	wf.set_instrument(MusicTheory.INSTRUMENT_DIZI)
	wf.set_target_note(74)
	_assert(wf.instrument_id == MusicTheory.INSTRUMENT_DIZI, "WindFingeringWidget configures Dizi cleanly")
	wf.free()

	var tw := TrumpetValveWidget.new()
	tw.mode = "interactive"
	tw.set_target_note(62, false)
	tw.pressed_valves = [true, true, false]
	_assert(tw.matches_target(), "TrumpetValveWidget validates 1-2 valve fingering for Concert D4")
	tw.free()


func _test_songbook_catalog() -> void:
	print("-- Testing Global Songbook (18 Songs x 4 Levels x World Cultures x All 9 Instruments) --")
	_assert(SongbookCatalog.SONGS.size() >= 18, "SongbookCatalog provides >= 18 playable songs")
	for lv in [1, 2, 3, 4]:
		var by_lv := SongbookCatalog.filter_songs(lv, "all")
		_assert(by_lv.size() >= 4, "Level %d has >= 4 fun songs" % lv)
	for reg in ["east_asia", "europe_celtic", "latin_spain", "india_mideast", "jazz_pop"]:
		var by_reg := SongbookCatalog.filter_songs(0, reg)
		_assert(by_reg.size() >= 2, "Region %s has >= 2 cultural songs" % reg)
	for s in SongbookCatalog.SONGS:
		var sid := str(s["id"])
		var ev_p := SongbookCatalog.build_playable_events(sid, MusicTheory.INSTRUMENT_PIANO)
		var ev_d := SongbookCatalog.build_playable_events(sid, MusicTheory.INSTRUMENT_DIZI)
		var ev_c := SongbookCatalog.build_playable_events(sid, MusicTheory.INSTRUMENT_CELLO)
		_assert(ev_p.size() >= 12 and ev_d.size() == ev_p.size() and ev_c.size() == ev_p.size(), "Song %s adapts cleanly across instruments" % sid)


func _test_sheet_music_scanner() -> void:
	print("-- Testing SheetMusicScanner (Offline OMR Photo Scanner & Imported Songs) --")
	# 1. Treble clef end-to-end Image -> OMR -> exact MIDI detection!
	var expected_treble := [64, 65, 67, 69, 71, 72]
	var t_img := SheetMusicScanner.generate_sample_sheet_image(expected_treble, "treble")
	var t_res := SheetMusicScanner.scan_image(t_img, "treble", "C")
	_assert(bool(t_res["ok"]) and int(t_res["staves_found"]) == 1, "OMR detects Treble staff cleanly")
	var t_notes: Array = t_res["notes"]
	_assert(t_notes.size() == expected_treble.size(), "OMR detects all 6 Treble noteheads (got %d)" % t_notes.size())
	for i in range(mini(expected_treble.size(), t_notes.size())):
		_assert(int(t_notes[i]["midi"]) == expected_treble[i], "OMR Treble note %d matches MIDI %d (got %d)" % [i, expected_treble[i], int(t_notes[i]["midi"])])

	# 2. Key Signature (G Major raises F -> F#!)
	var g_res := SheetMusicScanner.scan_image(t_img, "treble", "G")
	var g_notes: Array = g_res["notes"]
	_assert(g_notes.size() >= 2 and int(g_notes[1]["midi"]) == 66, "G Major key signature sharpens F4 -> F#4 (66)")

	# 3. Bass clef end-to-end Image -> OMR -> exact MIDI detection!
	var expected_bass := [43, 45, 47, 48, 50]
	var b_img := SheetMusicScanner.generate_sample_sheet_image(expected_bass, "bass")
	var b_res := SheetMusicScanner.scan_image(b_img, "bass", "C")
	var b_notes: Array = b_res["notes"]
	_assert(bool(b_res["ok"]) and b_notes.size() == expected_bass.size(), "OMR detects all 5 Bass noteheads (got %d)" % b_notes.size())
	for i in range(mini(expected_bass.size(), b_notes.size())):
		_assert(int(b_notes[i]["midi"]) == expected_bass[i], "OMR Bass note %d matches MIDI %d (got %d)" % [i, expected_bass[i], int(b_notes[i]["midi"])])

	# 4. Imported song local save/load/delete persistence
	var test_path := "user://test_imported_songs.json"
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	var saved := SheetMusicScanner.save_imported_song("My Photo Song", t_notes, 100, "treble", test_path)
	var loaded := SheetMusicScanner.load_imported_songs(test_path)
	_assert(loaded.size() == 1 and str(loaded[0]["title"]) == "My Photo Song", "Imported sheet song persists cleanly")
	_assert(SheetMusicScanner.delete_imported_song(str(saved["id"]), test_path), "Deleting imported song works cleanly")
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))


func _test_curriculum_and_exercises() -> void:
	print("-- Testing Curriculum & ExerciseGenerator across ALL 5 instruments --")
	for inst in MusicTheory.INSTRUMENT_ORDER:
		var units := Curriculum.get_units_for_instrument(inst)
		_assert(units.size() >= 6, "Instrument %s has >= 6 units" % inst)
		var total_lessons := 0
		for u in units:
			for lesson in u["lessons"]:
				total_lessons += 1
				var exs := ExerciseGenerator.generate_for_lesson(lesson, inst, "soprano")
				_assert(exs.size() >= 3, "Lesson %s (%s) generates >= 3 exercises" % [lesson["id"], inst])
				for ex in exs:
					_assert(ex.has("type") and ex.has("prompt"), "Exercise has type & prompt")
		_assert(total_lessons >= 18, "Instrument %s has >= 18 lessons" % inst)

		for mode in ["mixed", "ear", "mic"]:
			var daily := ExerciseGenerator.generate_daily_pitch(mode, inst, "alto")
			_assert(daily.size() == 6, "Daily pitch (%s, %s) has 6 exercises" % [mode, inst])


func _test_app_state_and_streaks() -> void:
	print("-- Testing AppState multi-profile, streaks & new badges --")
	var state_script := load("res://scripts/autoload/app_state.gd")
	var st = state_script.new()
	st.save_path = "user://mulingo_unit_test_save.json"
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.save_path))
	st.load_state()

	var p2: String = str(st.create_profile("Leo", "fox", MusicTheory.INSTRUMENT_VIOLIN, "soprano"))
	_assert(st.get_active_instrument() == MusicTheory.INSTRUMENT_VIOLIN, "Violin profile active")

	st.today_override = "2026-12-20"
	var r1: Dictionary = st.record_session_complete("violin_play_along", false, 1.0, 55, 20, MusicTheory.INSTRUMENT_VIOLIN)
	_assert((r1["new_badges"] as Array).has("violin_virtuoso"), "Violin lesson unlocks violin_virtuoso badge")

	st.today_override = "2026-12-21"
	var r2: Dictionary = st.record_session_complete("cello_open_strings", false, 0.9, 35, 15, MusicTheory.INSTRUMENT_CELLO)
	_assert((r2["new_badges"] as Array).has("cello_champ"), "Cello lesson unlocks cello_champ badge")
	_assert((r2["new_badges"] as Array).has("multi_instrument"), "2nd instrument unlocks multi_instrument")

	st.today_override = "2026-12-22"
	var r3: Dictionary = st.record_session_complete("karaoke_twinkle", false, 0.85, 40, 15, MusicTheory.INSTRUMENT_VOICE)
	_assert((r3["new_badges"] as Array).has("karaoke_star"), "Karaoke unlocks karaoke_star badge")
	_assert(int(r3["streak"]) == 3, "3-day streak tracked")

	var r4: Dictionary = st.record_session_complete("piano_chord_combos", false, 0.95, 50, 20, MusicTheory.INSTRUMENT_PIANO)
	_assert((r4["new_badges"] as Array).has("chord_combo_pro"), "Chord combo unlocks chord_combo_pro badge")

	var r5: Dictionary = st.record_session_complete("scales_major_play", false, 0.9, 40, 15, MusicTheory.INSTRUMENT_PIANO)
	_assert((r5["new_badges"] as Array).has("scale_master"), "Scale lesson unlocks scale_master badge")

	var r6: Dictionary = st.record_session_complete("duet_koriko_waltz", false, 0.92, 50, 20, MusicTheory.INSTRUMENT_PIANO)
	_assert((r6["new_badges"] as Array).has("duet_partner"), "Duet session unlocks duet_partner badge")

	var r7: Dictionary = st.record_session_complete("multi_oct_2oct_scales", false, 0.96, 55, 24, MusicTheory.INSTRUMENT_PIANO)
	_assert((r7["new_badges"] as Array).has("multi_octave_pro"), "Multi-octave lesson unlocks multi_octave_pro badge")

	var r8: Dictionary = st.record_session_complete("pop_starlight_anthem", false, 0.95, 55, 24, MusicTheory.INSTRUMENT_GUITAR)
	_assert((r8["new_badges"] as Array).has("pop_star"), "Pop Song Workshop unlocks pop_star badge")

	var r9: Dictionary = st.record_session_complete("dizi_pentatonic_melody", false, 0.95, 45, 20, MusicTheory.INSTRUMENT_DIZI)
	_assert((r9["new_badges"] as Array).has("wind_virtuoso"), "Dizi lesson unlocks wind_virtuoso badge")

	var r10: Dictionary = st.record_session_complete("trumpet_valve_basics", false, 0.92, 35, 15, MusicTheory.INSTRUMENT_TRUMPET)
	_assert((r10["new_badges"] as Array).has("brass_hero"), "Trumpet lesson unlocks brass_hero badge")

	var r11: Dictionary = st.record_session_complete("world_east_asian", false, 0.96, 45, 20, MusicTheory.INSTRUMENT_FLUTE)
	_assert((r11["new_badges"] as Array).has("world_traveler"), "World Scales lesson unlocks world_traveler badge")

	var r12: Dictionary = st.record_session_complete("songbook_mo_li_hua", false, 0.94, 50, 20, MusicTheory.INSTRUMENT_DIZI)
	_assert((r12["new_badges"] as Array).has("songbook_star"), "Songbook performance unlocks songbook_star badge")

	_assert(not st.get_hide_visual_cues(), "Sight-Reading hide visual cues defaults to false")
	st.set_hide_visual_cues(true)
	_assert(st.get_hide_visual_cues(), "Sight-Reading hide visual cues toggles and persists")
	st.set_hide_visual_cues(false)

	_assert(st.delete_profile(p2), "Cleanup profile works")
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(st.save_path))
	st.free()


func _test_audio_and_mic_engines() -> void:
	print("-- Testing AudioEngine (Piano, Guitar, Violin, Cello, Voice) & MicPitchEngine --")
	AudioEngine.play_note(60, 0.25, "piano")
	AudioEngine.play_guitar_chord("G", 0.35)
	AudioEngine.play_ukulele_chord("C", 0.35)
	AudioEngine.play_note(69, 0.3, "violin")
	AudioEngine.play_note(48, 0.3, "cello")
	AudioEngine.play_note(64, 0.25, "voice")
	_assert(AudioEngine.is_playing_audio(), "All 5 instrument timbres activate cleanly")
	AudioEngine.stop_all()
	_assert(not AudioEngine.is_playing_audio(), "AudioEngine stops cleanly")


func _test_widgets_karaoke_and_main_scene() -> void:
	print("-- Testing New Widgets, Karaoke Coach & Full Main Scene --")
	# PitchMeterWidget & BowedStringWidget
	var pm := PitchMeterWidget.new()
	pm.set_target_midi(69, MusicTheory.INSTRUMENT_VIOLIN)
	var a4 := MusicTheory.freq_to_note_info(440.0)
	a4["detected"] = true
	pm.feed_pitch(a4)
	_assert(pm._headline.contains("IN TUNE"), "PitchMeter shows IN TUNE for 440 Hz on A4")
	pm.free()

	var bs := BowedStringWidget.new()
	bs.set_instrument(MusicTheory.INSTRUMENT_CELLO)
	bs.set_target_note(52)
	_assert(bs.target_midi == 52, "BowedStringWidget configures cleanly")
	bs.free()

	# Full Main Scene with all 5 tabs + new exercises!
	var packed := load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Main scene loads cleanly")
	if packed != null:
		var main_node := packed.instantiate()
		add_child(main_node)

		main_node._select_nav("karaoke")
		main_node._select_nav("pop")
		main_node._songs_hub.select_mode("songbook")
		main_node._song_picker_dialog.open_for_songbook("mo_li_hua")
		_assert(main_node._song_picker_dialog.visible and main_node._song_picker_dialog._cards_grid.get_child_count() >= 18, "Song Picker modal dialog opens & lists all songs")
		main_node._song_picker_dialog.visible = false
		main_node._import_dialog.open_dialog()
		_assert(main_node._import_dialog.visible and main_node._import_dialog._notes.size() >= 10, "Sheet Music Photo Import modal scans sample sheet cleanly")
		main_node._import_dialog.visible = false
		main_node._songbook_screen._select_song("sakura_blossoms")
		main_node._songbook_screen.start_song()
		_assert(main_node._songbook_screen._is_playing, "Global Songbook starts play-along cleanly")
		main_node._songbook_screen.stop_song()

		# Verify 3-tier instrument notation policy (Set-pitch = Staff only; Violin/Cello = Staff + Thin Pitch Bar; Singing = Pitch Bar only + Note display)!
		for sp_id in [MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE, MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI, MusicTheory.INSTRUMENT_TRUMPET]:
			_assert(MusicTheory.get_notation_mode(sp_id) == MusicTheory.NOTATION_STAFF_ONLY, "%s uses STAFF_ONLY notation mode" % sp_id)
			AppState.set_active_instrument(sp_id)
			main_node._songbook_screen.refresh()
			_assert(main_node._songbook_screen._meter == null, "Songbook shows NO pitch bar for set-pitch instrument %s" % sp_id)
		for vs_id in [MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO]:
			_assert(MusicTheory.get_notation_mode(vs_id) == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH, "%s uses STAFF_AND_THIN_PITCH notation mode" % vs_id)
			AppState.set_active_instrument(vs_id)
			main_node._songbook_screen.refresh()
			_assert(main_node._songbook_screen._meter != null and main_node._songbook_screen._meter.thin_mode, "Songbook shows THIN pitch bar alongside notes for %s" % vs_id)
		_assert(MusicTheory.get_notation_mode(MusicTheory.INSTRUMENT_VOICE) == MusicTheory.NOTATION_PITCH_BAR_ONLY, "Singing uses PITCH_BAR_ONLY notation mode")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
		main_node._songbook_screen.refresh()
		_assert(main_node._songbook_screen._staff == null and main_node._songbook_screen._meter != null, "Songbook Singing uses Pitch Bar only (no staff)")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		main_node._songbook_screen.refresh()
		main_node._songbook_screen._select_song("pachelbel_pop_canon")
		_assert(main_node._songbook_screen._play_lane.get_active_clef() == "grand", "Multi-octave Piano song automatically uses Grand Staff")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_CELLO)
		main_node._songbook_screen.refresh()
		_assert(main_node._songbook_screen._play_lane.get_active_clef() == "bass", "Cello songbook automatically uses Bass Clef")
		AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
		main_node._songbook_screen.refresh()
		main_node._songs_hub.select_mode("pop")
		main_node._pop_screen._select_song("seaside_summer")
		main_node._pop_screen._select_key(10)
		main_node._pop_screen.start_pop_jam()
		_assert(main_node._pop_screen._is_playing, "Pop Song Workshop starts backing band cleanly")
		main_node._pop_screen.stop_pop_jam()
		main_node._select_nav("theory")
		main_node._theory_screen.select_subtab("track")
		main_node._theory_screen.select_subtab("world")
		main_node._theory_screen._select_world_scale("spanish_flamenco")
		main_node._theory_screen._select_world_scale("indian_bhairav")
		main_node._theory_screen.select_subtab("compose")
		main_node._select_nav("duet")
		main_node._duet_screen._p1["inst"] = MusicTheory.INSTRUMENT_VIOLIN
		main_node._duet_screen._p1["diff"] = "hard"
		main_node._duet_screen._p1["hide_cues"] = true
		main_node._duet_screen._on_player_config_changed(1)
		_assert(main_node._duet_screen._p1.get("staff") != null and main_node._duet_screen._p1.get("bowed") == null, "Duet P1 Hide Keys switches to Staff-Only sight reading")
		main_node._duet_screen._p2["inst"] = MusicTheory.INSTRUMENT_CELLO
		main_node._duet_screen._p2["diff"] = "easy"
		main_node._duet_screen._on_player_config_changed(2)
		main_node._duet_screen.start_duet()
		_assert(main_node._duet_screen._is_playing, "Duet mode starts playback cleanly")
		main_node._duet_screen.stop_duet()
		main_node._select_nav("studio")
		for iid in MusicTheory.INSTRUMENT_ORDER:
			main_node._studio_screen.select_studio_tab(iid)
		main_node._select_nav("learn")
		main_node._toggle_instrument_popover()
		_assert(main_node._inst_popover.visible and main_node._inst_popover_list.get_child_count() == 9, "Compact instrument picker popover lists all 9 instruments")
		main_node._toggle_instrument_popover()

		# Launch Violin Play-Along, Cello Play-Along, Piano/Guitar/Ukulele Chord Combos, Major/Minor Scale!
		var test_cases := [
			["violin_play_along", MusicTheory.INSTRUMENT_VIOLIN],
			["cello_play_along", MusicTheory.INSTRUMENT_CELLO],
			["piano_chord_combos", MusicTheory.INSTRUMENT_PIANO],
			["guitar_chord_combos", MusicTheory.INSTRUMENT_GUITAR],
			["ukulele_chords_1", MusicTheory.INSTRUMENT_UKULELE],
			["ukulele_chord_combos", MusicTheory.INSTRUMENT_UKULELE],
			["scales_major_play", MusicTheory.INSTRUMENT_PIANO],
			["scales_minor_play", MusicTheory.INSTRUMENT_VIOLIN],
			["staff_ledger_lines", MusicTheory.INSTRUMENT_PIANO],
			["multi_oct_range_explorer", MusicTheory.INSTRUMENT_PIANO],
			["multi_oct_2oct_scales", MusicTheory.INSTRUMENT_PIANO],
			["multi_oct_2oct_scales", MusicTheory.INSTRUMENT_VIOLIN],
			["multi_oct_2oct_scales", MusicTheory.INSTRUMENT_CELLO],
			["multi_oct_2oct_scales", MusicTheory.INSTRUMENT_GUITAR],
			["multi_oct_2oct_scales", MusicTheory.INSTRUMENT_UKULELE],
			["multi_oct_ledger_grand", MusicTheory.INSTRUMENT_PIANO],
			["multi_oct_wide_intervals", MusicTheory.INSTRUMENT_PIANO],
			["pop_four_chord_formula", MusicTheory.INSTRUMENT_PIANO],
			["pop_grooves_strumming", MusicTheory.INSTRUMENT_GUITAR],
			["pop_color_chords", MusicTheory.INSTRUMENT_GUITAR],
			["pop_color_chords", MusicTheory.INSTRUMENT_PIANO],
			["pop_color_chords", MusicTheory.INSTRUMENT_UKULELE],
			["pop_keys_and_capo", MusicTheory.INSTRUMENT_GUITAR],
			["guitar_flamenco_world", MusicTheory.INSTRUMENT_GUITAR],
			["flute_first_notes", MusicTheory.INSTRUMENT_FLUTE],
			["dizi_pentatonic_melody", MusicTheory.INSTRUMENT_DIZI],
			["trumpet_valve_basics", MusicTheory.INSTRUMENT_TRUMPET],
			["world_east_asian", MusicTheory.INSTRUMENT_DIZI],
			["world_hijaz_raga", MusicTheory.INSTRUMENT_GUITAR],
			["world_blues_celtic", MusicTheory.INSTRUMENT_TRUMPET],
			["world_ear_explorer", MusicTheory.INSTRUMENT_FLUTE],
			["theory_moods_major_minor", MusicTheory.INSTRUMENT_PIANO],
			["compose_happy_sad", MusicTheory.INSTRUMENT_PIANO],
			["compose_festive_spooky", MusicTheory.INSTRUMENT_PIANO],
		]
		for tc in test_cases:
			var lid: String = tc[0]
			var iid: String = tc[1]
			AppState.set_active_instrument(iid)
			var lesson := Curriculum.find_lesson(lid, iid)
			main_node._launch_lesson(lesson)
			_assert(main_node._lesson_overlay.visible, "Lesson %s (%s) opens cleanly" % [lid, iid])
			main_node._lesson_overlay._exit_session()

		# Verify Sight-Reading Mode (Hide Keyboard & Visual Cues) inside LessonSessionScreen!
		AppState.set_hide_visual_cues(true)
		var sr_lesson := Curriculum.find_lesson("scales_major_play", MusicTheory.INSTRUMENT_PIANO)
		main_node._launch_lesson(sr_lesson)
		_assert(main_node._lesson_overlay.visible, "Lesson launches cleanly with Hide Visual Cues enabled")
		_assert(main_node._lesson_overlay._active_piano == null or not main_node._lesson_overlay._active_piano.visible, "On-screen piano is hidden in Sight-Reading Mode")
		main_node._lesson_overlay._exit_session()
		AppState.set_hide_visual_cues(false)

		remove_child(main_node)
		main_node.free()


func _test_design_system_widgets() -> void:
	print("-- Testing Design System Widgets (UITheme, NavIconWidget x14, AvatarBadgeWidget) --")
	# UITheme responsive breakpoints
	_assert(UITheme.is_mobile(390.0) and UITheme.is_mobile(412.0), "390/412px are mobile")
	_assert(not UITheme.is_mobile(640.0) and UITheme.is_compact(640.0), "640px is compact non-mobile")
	_assert(not UITheme.is_compact(880.0) and not UITheme.is_desktop(880.0), "880px is tablet landscape")
	_assert(not UITheme.is_compact(1280.0) and UITheme.is_desktop(1280.0), "1280px >= 1240 is desktop")
	_assert(UITheme.is_desktop(1440.0), "1440px is desktop")

	# UITheme bundled typography & fallbacks
	_assert(UITheme.get_display_font() != null, "Display bold font loads")
	_assert(UITheme.get_display_medium_font() != null, "Display medium font loads")
	_assert(UITheme.get_body_font() != null, "Body regular font loads")
	_assert(UITheme.get_body_bold_font() != null, "Body bold font loads")
	_assert(UITheme.get_fallback_fonts().size() >= 4, "Multi-script fallback font chain populated")

	# UITheme style helpers
	var card_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true)
	_assert(card_sb.corner_radius_top_left == 20 and card_sb.shadow_size > 0, "Elevated card style configured")
	var flat_sb := UITheme.make_card_style(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, 14, false)
	_assert(flat_sb.shadow_size == 0, "Non-elevated card style has zero shadow")

	var test_btn := Button.new()
	UITheme.style_button(test_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	_assert(test_btn.get_theme_stylebox("normal") is StyleBoxFlat, "style_button applies StyleBoxFlat")
	UITheme.style_outline_button(test_btn, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15)
	_assert(test_btn.get_theme_color("font_color") == UITheme.TEXT_DARK, "style_outline_button sets dark ink")
	UITheme.style_soft_button(test_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14)
	_assert((test_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == UITheme.SAGE_TINT, "style_soft_button applies tint bg")
	UITheme.style_segmented_button(test_btn, true, UITheme.BLUE, 14)
	_assert((test_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == UITheme.BLUE, "Active segmented button uses accent fill")
	UITheme.style_segmented_button(test_btn, false, UITheme.BLUE, 14)
	_assert(test_btn.get_theme_color("font_color") == UITheme.TEXT_MUTED, "Inactive segmented button uses muted ink")
	UITheme.style_nav_button(test_btn, true, UITheme.RED)
	_assert(test_btn.get_theme_stylebox("normal") is StyleBoxFlat, "Active nav button styled")
	UITheme.style_nav_button(test_btn, false, UITheme.RED)
	_assert((test_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a == 0.0, "Inactive nav button has transparent bg")
	test_btn.free()

	var opt := OptionButton.new()
	opt.add_item("Piano", 0)
	UITheme.style_option_button(opt, UITheme.BLUE, UITheme.TEXT_DARK, 14)
	_assert(opt.get_theme_color("font_color") == UITheme.TEXT_DARK, "style_option_button sets dark ink")
	opt.free()

	var cb := CheckButton.new()
	UITheme.style_check_button(cb, UITheme.TEXT_DARK, 14)
	_assert(cb.get_theme_color("font_pressed_color") == UITheme.TEXT_DARK, "style_check_button keeps checked text dark")
	cb.free()

	var bar := ProgressBar.new()
	UITheme.style_progress_bar(bar, UITheme.GREEN)
	_assert((bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color == UITheme.GREEN, "style_progress_bar sets fill color")
	bar.free()

	var hd := UITheme.make_heading("Storybook Heading", 20, UITheme.TEXT_DARK)
	_assert(hd.text == "Storybook Heading" and hd.get_theme_font_size("font_size") == 20, "make_heading configures text and size")
	hd.free()

	var pill := UITheme.make_pill("50 XP", UITheme.GOLD_TINT, UITheme.TEXT_DARK, 13)
	_assert(pill.get_child_count() == 1 and (pill.get_child(0) as Label).text == "50 XP", "make_pill creates centered pill label")
	pill.free()

	# NavIconWidget — verify all 14 procedural vector icons
	var all_icons: Array[String] = [
		"learn", "songs", "practice", "create", "progress",
		"streak", "xp", "gems", "sound_on", "sound_off",
		"lock", "check", "settings", "play",
	]
	var nav_ic := NavIconWidget.new()
	_assert(nav_ic.mouse_filter == Control.MOUSE_FILTER_IGNORE, "NavIconWidget ignores mouse events")
	for ic_id in all_icons:
		nav_ic.set_icon(ic_id, UITheme.BLUE, 20.0)
		_assert(nav_ic.icon_id == ic_id and nav_ic.custom_minimum_size == Vector2(20.0, 20.0), "NavIconWidget configures icon %s" % ic_id)
	nav_ic.set_color(UITheme.RED)
	_assert(nav_ic.icon_color == UITheme.RED, "NavIconWidget updates color cleanly")
	nav_ic.free()

	# AvatarBadgeWidget — portraits, vector emblems, monogram & empty fallback
	var av := AvatarBadgeWidget.new()
	_assert(av.mouse_filter == Control.MOUSE_FILTER_IGNORE, "AvatarBadgeWidget ignores mouse events")
	for portrait_id in ["pip", "bramble", "sootie", "ember", "mochi", "koda"]:
		var pid: String = str(portrait_id)
		av.set_avatar(pid, 44.0)
		_assert(av.avatar_id == pid and av.custom_minimum_size == Vector2(44.0, 44.0), "AvatarBadgeWidget configures portrait %s" % pid)
		var tex := AvatarBadgeWidget._get_circular_portrait(pid)
		_assert(tex != null, "AvatarBadgeWidget generates circular portrait texture for %s" % pid)
	var mw := MascotWidget.new()
	mw._load_sprites()
	for cid in AppState.COMPANION_IDS:
		var ch: String = str(cid)
		mw.set_character(ch)
		_assert(mw.character == ch, "MascotWidget supports companion %s" % ch)
		for mood in ["idle", "excited", "singing", "thinking"]:
			_assert(mw._textures.has("%s_%s" % [ch, mood]), "MascotWidget loaded sprite %s_%s.png" % [ch, mood])
	mw.free()
	for emblem_id in ["coro", "lulu", "momo", "zoe"]:
		var eid: String = str(emblem_id)
		av.set_avatar(eid, 36.0)
		_assert(av.avatar_id == eid and av.badge_size == 36.0, "AvatarBadgeWidget configures emblem/monogram %s" % eid)
	av.set_avatar("   ", 28.0)
	_assert(av.avatar_id == "pip" and av.badge_size == 28.0, "AvatarBadgeWidget falls back to pip on empty id")
	av.free()


func _test_progression_and_onboarding() -> void:
	print("-- Testing Progression Engine, Daily Goals, CloudSync Merge & OnboardingOverlay --")
	var state_script := load("res://scripts/autoload/app_state.gd")
	var st = state_script.new()
	st.save_path = "user://mulingo_prog_unit_test_save.json"
	var abs_test_save := ProjectSettings.globalize_path(st.save_path)
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(abs_test_save)
	st.load_state()

	# Fresh default profile starts with onboarding_completed == false and default 50 XP goal
	_assert(not st.is_onboarding_completed(), "Fresh default profile requires onboarding")
	_assert(st.get_daily_xp_goal() == AppState.DEFAULT_DAILY_XP_GOAL, "Default daily XP goal is 50")
	_assert(not st.get_free_explore_mode(), "Free Explore defaults to false")

	# Goal clamping & presets
	st.set_daily_xp_goal(30)
	_assert(st.get_daily_xp_goal() == 30, "Daily goal updates to 30 XP")
	st.set_daily_xp_goal(2)
	_assert(st.get_daily_xp_goal() == 10, "Daily goal clamps low bound to 10")
	st.set_daily_xp_goal(999)
	_assert(st.get_daily_xp_goal() == 500, "Daily goal clamps high bound to 500")
	st.set_daily_xp_goal(50)

	# Daily XP accumulation & 7-day history (using Unit 1 hands-on lessons: basics_notes, basics_first_octave, basics_simple_melodies)
	st.today_override = "2026-12-25"
	var out1: Dictionary = st.record_session_complete("basics_notes", false, 1.0, 30, 10, MusicTheory.INSTRUMENT_PIANO)
	_assert(st.get_today_xp() == 30 and not st.is_daily_goal_complete(), "30/50 XP recorded today")
	_assert(not bool(out1["daily_goal_reached"]) and not bool(out1["daily_goal_just_completed"]), "Daily goal not reached at 30 XP")
	_assert_near(st.get_daily_goal_ratio(), 0.6, 0.01, "Daily goal ratio is 0.6")

	var out2: Dictionary = st.record_session_complete("basics_first_octave", false, 0.96, 35, 15, MusicTheory.INSTRUMENT_PIANO)
	_assert(st.get_today_xp() == 65 and st.is_daily_goal_complete(), "65/50 XP completes daily goal")
	_assert(bool(out2["daily_goal_reached"]) and bool(out2["daily_goal_just_completed"]), "daily_goal_just_completed fires on crossing threshold")
	_assert_near(st.get_daily_goal_ratio(), 1.0, 0.001, "Daily goal ratio clamps at 1.0")

	st.today_override = "2026-12-27"
	var out3: Dictionary = st.record_session_complete("basics_simple_melodies", false, 0.9, 45, 15, MusicTheory.INSTRUMENT_PIANO)
	_assert(bool(out3["leveled_up"]) and int(out3["level_after"]) == 2, "Crossing 100 XP triggers level up")
	var days7: Array = st.get_recent_7_days()
	_assert(days7.size() == 7, "get_recent_7_days returns exactly 7 days")
	_assert(str(days7[6]["date"]) == "2026-12-27" and bool(days7[6]["is_today"]) and int(days7[6]["xp"]) == 45, "Day 7 is today with 45 XP")
	_assert(str(days7[4]["date"]) == "2026-12-25" and int(days7[4]["xp"]) == 65 and bool(days7[4]["met_goal"]), "Day 5 shows 65 XP & met_goal")
	_assert(not bool(days7[5]["practiced"]) and int(days7[5]["xp"]) == 0, "Gap day 2026-12-26 shows unpracticed")

	# Unit progress & progression states (locked vs current vs unlocked vs completed + Free Explore)
	var piano_units: Array[Dictionary] = Curriculum.get_units_for_instrument(MusicTheory.INSTRUMENT_PIANO)
	var u0: Dictionary = piano_units[0]
	var u0_prog: Dictionary = st.get_unit_progress(u0)
	_assert(int(u0_prog["completed"]) >= 3 and int(u0_prog["stars"]) >= 8, "Unit 0 tracks completed lessons and stars")

	var next_rec: Dictionary = st.get_next_recommended_lesson(MusicTheory.INSTRUMENT_PIANO)
	var next_id := str(next_rec.get("id", ""))
	_assert(not next_id.is_empty(), "get_next_recommended_lesson returns next uncompleted lesson")
	_assert(st.get_lesson_progression_state("basics_notes", MusicTheory.INSTRUMENT_PIANO) == "completed", "Completed lesson state is 'completed'")
	_assert(st.get_lesson_progression_state(next_id, MusicTheory.INSTRUMENT_PIANO) == "current", "First uncompleted lesson state is 'current'")

	var far_unit: Dictionary = piano_units[piano_units.size() - 1]
	var far_lesson_id := str((far_unit["lessons"] as Array)[0]["id"])
	_assert(st.get_lesson_progression_state(far_lesson_id, MusicTheory.INSTRUMENT_PIANO) == "locked", "Far unit lesson is locked when free_explore_mode is false")
	st.set_free_explore_mode(true)
	_assert(st.get_free_explore_mode(), "Free Explore mode persists")
	_assert(st.get_lesson_progression_state(far_lesson_id, MusicTheory.INSTRUMENT_PIANO) == "unlocked", "Far unit lesson unlocks when free_explore_mode is true")
	st.set_free_explore_mode(false)

	# get_following_lesson across lessons, unit boundaries & daily_pitch
	var fol1: Dictionary = st.get_following_lesson("basics_notes", MusicTheory.INSTRUMENT_PIANO)
	_assert(str(fol1.get("id", "")) == "basics_first_octave", "get_following_lesson advances from basics_notes to basics_first_octave")
	var u0_last_id := str((u0["lessons"] as Array)[(u0["lessons"] as Array).size() - 1]["id"])
	var u1_first_id := str((piano_units[1]["lessons"] as Array)[0]["id"])
	var fol_boundary: Dictionary = st.get_following_lesson(u0_last_id, MusicTheory.INSTRUMENT_PIANO)
	_assert(str(fol_boundary.get("id", "")) == u1_first_id, "get_following_lesson crosses unit boundary")
	_assert(st.get_following_lesson("daily_pitch_mixed", MusicTheory.INSTRUMENT_PIANO).is_empty(), "Daily pitch has no following curriculum lesson")

	# Instrument mastery rank ladder & STRICT per-instrument progress isolation
	var g_mastery: Dictionary = st.get_instrument_mastery(MusicTheory.INSTRUMENT_GUITAR)
	_assert(int(g_mastery["completed"]) == 0 and int(g_mastery["stars"]) == 0 and str(g_mastery["rank_title"]) == "Starter", "Piano progress does NOT bleed into Guitar mastery")
	_assert(st.get_lesson_stars("basics_notes", MusicTheory.INSTRUMENT_PIANO) == 3, "Piano retains 3 stars on basics_notes")
	_assert(st.get_lesson_stars("basics_notes", MusicTheory.INSTRUMENT_GUITAR) == 0, "Guitar has 0 stars on basics_notes until played on Guitar")
	_assert(st.get_lesson_progression_state("basics_notes", MusicTheory.INSTRUMENT_GUITAR) == "current", "Guitar starts fresh at basics_notes as 'current'")
	_assert(str(st.get_next_recommended_lesson(MusicTheory.INSTRUMENT_GUITAR).get("id", "")) == "basics_notes", "Guitar next recommended lesson starts at Unit 1 Lesson 1")
	var guitar_units: Array[Dictionary] = Curriculum.get_units_for_instrument(MusicTheory.INSTRUMENT_GUITAR)
	var gu0_prog: Dictionary = st.get_unit_progress(guitar_units[0], MusicTheory.INSTRUMENT_GUITAR)
	_assert(int(gu0_prog["completed"]) == 0 and int(gu0_prog["stars"]) == 0, "Guitar Unit 0 progress is isolated from Piano")
	st.set_active_instrument(MusicTheory.INSTRUMENT_GUITAR)
	_assert(st.get_lesson_stars("basics_notes") == 0, "Active-instrument default get_lesson_stars reflects Guitar (0 stars)")
	st.record_session_complete("basics_notes", false, 0.8, 25, 10, MusicTheory.INSTRUMENT_GUITAR)
	_assert(st.get_lesson_stars("basics_notes", MusicTheory.INSTRUMENT_GUITAR) == 2, "Guitar records its own 2-star completion independently")
	_assert(st.get_lesson_stars("basics_notes", MusicTheory.INSTRUMENT_PIANO) == 3, "Guitar completion does not overwrite Piano's 3-star record")
	st.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	var p_mastery_before: Dictionary = st.get_instrument_mastery(MusicTheory.INSTRUMENT_PIANO)
	_assert(int(p_mastery_before["completed"]) == 3 and int(p_mastery_before["total"]) >= 18, "Piano mastery tracks completed/total counts")
	_assert(str(st._rank_from_percent(0.0)["title"]) == "Starter", "0% -> Starter")
	_assert(str(st._rank_from_percent(10.0)["title"]) == "Explorer", "10% -> Explorer")
	_assert(str(st._rank_from_percent(25.0)["title"]) == "Apprentice", "25% -> Apprentice")
	_assert(str(st._rank_from_percent(50.0)["title"]) == "Performer", "50% -> Performer")
	_assert(str(st._rank_from_percent(75.0)["title"]) == "Virtuoso", "75% -> Virtuoso")
	_assert(str(st._rank_from_percent(95.0)["title"]) == "Maestro", "95% -> Maestro")

	# Legacy save migration for onboarding_completed
	st.data = {
		"version": 1,
		"active_profile_id": "legacy_vet",
		"profiles": [
			{"id": "legacy_vet", "name": "Veteran", "xp": 120, "completed_lessons": {"basics_high_low": {"stars": 3}}},
			{"id": "legacy_new", "name": "Newbie", "xp": 0, "completed_lessons": {}},
		],
	}
	st._migrate_profiles()
	_assert(bool(st.data["profiles"][0]["onboarding_completed"]), "Legacy experienced profile migrates onboarding_completed=true")
	_assert(not bool(st.data["profiles"][1]["onboarding_completed"]), "Legacy 0-XP profile migrates onboarding_completed=false")
	_assert(int(st.data["profiles"][1]["daily_xp_goal"]) == AppState.DEFAULT_DAILY_XP_GOAL, "Legacy profile migrates default daily_xp_goal")

	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(abs_test_save)
	st.free()

	# CloudSync merge for progression fields (daily_xp_by_date, daily_xp_goal, onboarding_completed, free_explore_mode, companion)
	var loc_prog := {
		"version": 1,
		"active_profile_id": "px",
		"profiles": [{
			"id": "px",
			"name": "Maya",
			"xp": 120,
			"gems": 30,
			"streak": 2,
			"best_streak": 2,
			"last_active_date": "2026-12-26",
			"daily_xp_goal": 50,
			"daily_xp_by_date": {"2026-12-25": 40, "2026-12-26": 60},
			"onboarding_completed": false,
			"free_explore_mode": false,
			"companion": "pip",
			"badges": [],
			"daily_pitch_dates": [],
			"instruments_played": ["piano"],
			"completed_lessons": {},
		}],
	}
	var rem_prog := {
		"version": 1,
		"active_profile_id": "px",
		"profiles": [{
			"id": "px",
			"name": "Maya",
			"xp": 180,
			"gems": 45,
			"streak": 3,
			"best_streak": 3,
			"last_active_date": "2026-12-27",
			"daily_xp_goal": 100,
			"daily_xp_by_date": {"2026-12-25": 75, "2026-12-27": 85},
			"onboarding_completed": true,
			"free_explore_mode": true,
			"companion": "bramble",
			"badges": [],
			"daily_pitch_dates": [],
			"instruments_played": ["violin"],
			"completed_lessons": {},
		}],
	}
	var merged_prog := CloudSync.merge_save_data(loc_prog, rem_prog)
	var mp: Dictionary = (merged_prog["profiles"] as Array)[0]
	var merged_daily: Dictionary = mp["daily_xp_by_date"]
	_assert(int(merged_daily["2026-12-25"]) == 75 and int(merged_daily["2026-12-26"]) == 60 and int(merged_daily["2026-12-27"]) == 85, "CloudSync merges daily_xp_by_date taking per-date max")
	_assert(int(mp["daily_xp_goal"]) == 100, "CloudSync preserves non-default daily_xp_goal")
	_assert(bool(mp["onboarding_completed"]), "CloudSync merges onboarding_completed via logical OR")
	_assert(bool(mp["free_explore_mode"]), "CloudSync merges free_explore_mode from newer active date")
	_assert(str(mp["companion"]) == "bramble", "CloudSync merges companion from newer active date")

	# OnboardingOverlay step transitions, skip, and complete
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted := AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	var ob := OnboardingOverlay.new()
	add_child(ob)
	var got_completed := {"inst": ""}
	var got_skipped := {"flag": false}
	ob.completed.connect(func(inst_id: String): got_completed["inst"] = inst_id)
	ob.skipped.connect(func(): got_skipped["flag"] = true)

	AppState.set_onboarding_completed(false)
	ob.open()
	_assert(ob.visible and ob.get_current_step() == 1, "OnboardingOverlay opens on Step 1")
	ob._on_instrument_picked(MusicTheory.INSTRUMENT_VIOLIN)
	_assert(ob.get_selected_instrument() == MusicTheory.INSTRUMENT_VIOLIN, "Onboarding selects Violin")
	ob._on_primary_pressed()
	_assert(ob.get_current_step() == 2, "Primary button advances Step 1 -> Step 2")
	ob._on_companion_picked("bramble")
	ob._on_goal_picked(100)
	ob._name_input.text = "Aoi"
	_assert(ob.get_selected_companion() == "bramble" and ob.get_selected_daily_goal() == 100, "Step 2 stores Bramble & 100 XP goal")
	ob._on_primary_pressed()
	_assert(not ob.visible and str(got_completed["inst"]) == MusicTheory.INSTRUMENT_VIOLIN, "Completing Step 2 closes modal and emits completed")
	_assert(AppState.is_onboarding_completed() and AppState.get_active_instrument() == MusicTheory.INSTRUMENT_VIOLIN, "Completion persists instrument & onboarding flag")
	_assert(AppState.get_companion_id() == "bramble" and AppState.get_daily_xp_goal() == 100, "Completion persists companion & daily goal")
	_assert(str(AppState.get_active_profile().get("name", "")) == "Aoi", "Completion persists optional learner name")

	# Test skip flow
	AppState.set_onboarding_completed(false)
	ob.open()
	ob._on_skip_pressed()
	_assert(not ob.visible and bool(got_skipped["flag"]) and AppState.is_onboarding_completed(), "Skip closes modal, emits skipped, and marks onboarded")

	remove_child(ob)
	ob.free()
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()


func _synth_pcm(
	sr: float,
	n: int,
	freq: float,
	h1_amp: float,
	h2_amp: float = 0.0,
	h3_amp: float = 0.0,
	noise_amp: float = 0.0,
	clip_gain: float = 1.0
) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 1234567
	for i in range(n):
		var t: float = float(i) / sr
		var val: float = h1_amp * sin(TAU * freq * t)
		if h2_amp != 0.0:
			val += h2_amp * sin(TAU * freq * 2.0 * t)
		if h3_amp != 0.0:
			val += h3_amp * sin(TAU * freq * 3.0 * t)
		if noise_amp > 0.0:
			seed_val = int((seed_val * 1103515245 + 12345) & 0x7fffffff)
			var rnd: float = (float(seed_val) / 1073741824.0) - 1.0
			val += noise_amp * rnd
		buf[i] = clampf(val * clip_gain, -1.0, 1.0)
	return buf


func _build_pitch_info_from_pcm(buf: PackedFloat32Array, sr: float) -> Dictionary:
	var yin: Dictionary = YinDetector.detect(buf, sr, 75.0, 1100.0, 0.16, 0.012)
	var features: Dictionary = AcousticCoach.analyze_frame(buf, sr, yin)
	var info: Dictionary = {
		"active": true,
		"detected": bool(yin["detected"]),
		"frequency": float(yin["frequency"]),
		"midi_float": -1.0,
		"midi_nearest": -1,
		"note_name": "",
		"full_name": "",
		"solfege": "",
		"cents": 0.0,
		"confidence": float(yin["confidence"]),
		"rms": float(features["rms"]),
		"acoustic": features,
		"tone_features": features,
		"acoustic_history": [],
	}
	if bool(yin["detected"]):
		var ni: Dictionary = MusicTheory.freq_to_note_info(float(yin["frequency"]))
		info["midi_float"] = float(ni["midi_float"])
		info["midi_nearest"] = int(ni["midi_nearest"])
		info["note_name"] = str(ni["note_name"])
		info["full_name"] = str(ni["full_name"])
		info["solfege"] = str(ni["solfege"])
		info["cents"] = float(ni["cents"])
	return info


func _test_acoustic_coach() -> void:
	print("-- Testing AcousticCoach DSP Waveforms, MicPitchEngine Sim, PitchMeter & ToneCoachPill --")
	var sr := 44100.0
	var n := 2048

	# 1. Clean Violin A4 -> good
	var clean_vln := _synth_pcm(sr, n, 440.0, 0.22, 0.06, 0.02, 0.0)
	var clean_info := _build_pitch_info_from_pcm(clean_vln, sr)
	var adv_clean := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_VIOLIN, 69, clean_info)
	_assert(bool(clean_info["detected"]) and str(adv_clean["issue"]) == "good" and str(adv_clean["badge"]) == "CLEAR TONE", "Clean Violin A4 PCM evaluates as good / CLEAR TONE")

	# 2. Scratchy Violin bow -> bow_too_hard
	var scratch_vln := _synth_pcm(sr, n, 440.0, 0.35, 0.10, 0.05, 0.55)
	var scratch_info := _build_pitch_info_from_pcm(scratch_vln, sr)
	var adv_scratch := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_VIOLIN, 69, scratch_info)
	_assert(str(adv_scratch["issue"]) == "bow_too_hard" and str(adv_scratch["severity"]) == "warn" and str(adv_scratch["badge"]) == "LIGHTER BOW", "Scratchy Violin PCM triggers bow_too_hard")

	# 3. Overblown Flute/Dizi -> overblow_octave (target D4=62, played D5=74 @ 587.33Hz; target A4=69, played A5=81 @ 880Hz)
	var overblow_fl := _synth_pcm(sr, n, MusicTheory.midi_to_freq(74.0), 0.18, 0.04, 0.01)
	var ob_fl_info := _build_pitch_info_from_pcm(overblow_fl, sr)
	var adv_ob_fl := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_FLUTE, 62, ob_fl_info)
	_assert(str(adv_ob_fl["issue"]) == "overblow_octave" and str(adv_ob_fl["badge"]) == "SOFTER AIR", "Overblown Flute PCM triggers overblow_octave")

	var overblow_dz := _synth_pcm(sr, n, MusicTheory.midi_to_freq(81.0), 0.18, 0.05, 0.01)
	var ob_dz_info := _build_pitch_info_from_pcm(overblow_dz, sr)
	var adv_ob_dz := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_DIZI, 69, ob_dz_info)
	_assert(str(adv_ob_dz["issue"]) == "overblow_octave", "Overblown Dizi PCM triggers overblow_octave")

	# 4. Breathy wind -> breathy_air
	var breathy_pcm := _synth_pcm(sr, n, MusicTheory.midi_to_freq(74.0), 0.05, 0.01, 0.0, 0.12)
	var breathy_info := _build_pitch_info_from_pcm(breathy_pcm, sr)
	var adv_breathy := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_FLUTE, 74, breathy_info)
	_assert(str(adv_breathy["issue"]) == "breathy_air" and str(adv_breathy["badge"]) == "FOCUS AIR", "Breathy wind PCM triggers breathy_air")

	# 5. Guitar fret buzz -> fret_buzz
	var buzz_pcm := _synth_pcm(sr, n, 110.0, 0.10, 0.04, 0.02, 0.16)
	var buzz_info := _build_pitch_info_from_pcm(buzz_pcm, sr)
	var adv_buzz := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_GUITAR, 45, buzz_info)
	_assert(str(adv_buzz["issue"]) == "fret_buzz" and str(adv_buzz["badge"]) == "FRET BUZZ", "Guitar fret buzz PCM triggers fret_buzz")

	# 6. Guitar pressing sharp -> pressing_too_hard (target E3=52, played +28 cents sharp)
	var sharp_gtr := _synth_pcm(sr, n, MusicTheory.midi_to_freq(52.28), 0.18, 0.05, 0.01)
	var sharp_info := _build_pitch_info_from_pcm(sharp_gtr, sr)
	var adv_sharp := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_GUITAR, 52, sharp_info)
	_assert(str(adv_sharp["issue"]) == "pressing_too_hard" and str(adv_sharp["badge"]) == "LIGHTER FINGER", "Guitar bent sharp PCM triggers pressing_too_hard")

	# 7. Trumpet high partial -> high_partial (target Bb3=58, played F4=65)
	var partial_tpt := _synth_pcm(sr, n, MusicTheory.midi_to_freq(65.0), 0.18, 0.08, 0.04)
	var partial_info := _build_pitch_info_from_pcm(partial_tpt, sr)
	var adv_partial := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_TRUMPET, 58, partial_info)
	_assert(str(adv_partial["issue"]) == "high_partial" and str(adv_partial["badge"]) == "RELAX LIPS", "Trumpet high partial PCM triggers high_partial")

	# 8. Singing clipping -> pushing_voice
	var clip_vox := _synth_pcm(sr, n, 261.63, 1.0, 0.25, 0.1, 0.0, 1.65)
	var clip_info := _build_pitch_info_from_pcm(clip_vox, sr)
	var adv_clip := AcousticCoach.evaluate_technique(MusicTheory.INSTRUMENT_VOICE, 60, clip_info)
	_assert(str(adv_clip["issue"]) == "pushing_voice" and str(adv_clip["badge"]) == "EASY BREATH", "Clipped Singing PCM triggers pushing_voice")

	# 9. MicPitchEngine.inject_simulated_acoustic(...)
	MicPitchEngine.start_listening()
	MicPitchEngine.inject_simulated_acoustic(69.0, {"rms": 0.30, "aperiodicity": 0.25, "noise_ratio": 2.6}, 0.5)
	MicPitchEngine._process(0.06)
	var sim_latest: Dictionary = MicPitchEngine.latest_info
	_assert(bool(sim_latest["detected"]) and sim_latest.has("acoustic") and sim_latest.has("tone_features"), "inject_simulated_acoustic populates acoustic & tone_features")
	_assert(absf(float((sim_latest["acoustic"] as Dictionary)["rms"]) - 0.30) < 0.001, "Simulated acoustic RMS preserved")
	_assert((sim_latest["acoustic_history"] as Array).size() >= 1, "Simulated acoustic populates acoustic_history")
	MicPitchEngine.inject_simulated_acoustic(-1.0, {"rms": 0.28, "aperiodicity": 0.9, "noise_ratio": 3.0}, 0.5)
	MicPitchEngine._process(0.06)
	_assert(not bool(MicPitchEngine.latest_info["detected"]) and float(MicPitchEngine.latest_info["rms"]) >= 0.25, "Unpitched simulated acoustic preserves RMS for scratch/breath tips")
	MicPitchEngine.stop_listening()

	# 10. PitchMeterWidget thin & full tone badges
	var pm_thin := PitchMeterWidget.new()
	pm_thin.set_thin_mode(true)
	pm_thin.set_target_midi(69, MusicTheory.INSTRUMENT_VIOLIN)
	pm_thin.feed_pitch(scratch_info)
	var ta_thin: Dictionary = pm_thin.get_tone_advice()
	_assert(bool(ta_thin["active"]) and str(ta_thin["badge"]) == "LIGHTER BOW", "Thin PitchMeter activates LIGHTER BOW badge on bow_too_hard")
	pm_thin.feed_pitch(clean_info)
	pm_thin.feed_pitch(clean_info)
	_assert(not bool(pm_thin.get_tone_advice()["active"]), "Thin PitchMeter clears badge after 2 clean frames")
	pm_thin.free()

	var pm_full := PitchMeterWidget.new()
	pm_full.set_thin_mode(false)
	pm_full.set_target_midi(60, MusicTheory.INSTRUMENT_VOICE)
	pm_full.feed_pitch(clip_info)
	var ta_full: Dictionary = pm_full.get_tone_advice()
	_assert(bool(ta_full["active"]) and str(ta_full["badge"]) == "EASY BREATH", "Full PitchMeter activates EASY BREATH badge on pushing_voice")
	pm_full.free()

	# 11. ToneCoachPill (auto_hide_when_good = true & false)
	var pill_auto := ToneCoachPill.new()
	pill_auto.auto_hide_when_good = true
	pill_auto.set_idle()
	_assert(not pill_auto.visible, "ToneCoachPill with auto_hide_when_good stays hidden when idle")
	pill_auto.feed_pitch(MusicTheory.INSTRUMENT_FLUTE, 62, ob_fl_info)
	_assert(pill_auto.visible and pill_auto.is_issue_active() and pill_auto.get_badge_text() == "SOFTER AIR", "ToneCoachPill appears immediately on strong warning")
	for _i in range(3):
		pill_auto.feed_pitch(MusicTheory.INSTRUMENT_VIOLIN, 69, clean_info)
	_assert(not pill_auto.visible and not pill_auto.is_issue_active(), "ToneCoachPill auto-hides after 3 clean frames")
	pill_auto.free()

	var pill_always := ToneCoachPill.new()
	pill_always.auto_hide_when_good = false
	pill_always.set_idle()
	_assert(pill_always.visible and pill_always.get_badge_text() == "TONE COACH", "Persistent ToneCoachPill shows TONE COACH on idle")
	pill_always.feed_pitch(MusicTheory.INSTRUMENT_VIOLIN, 69, clean_info)
	_assert(pill_always.visible and pill_always.get_badge_text() == "CLEAR TONE", "Persistent ToneCoachPill shows CLEAR TONE on good sound")
	pill_always.feed_pitch(MusicTheory.INSTRUMENT_TRUMPET, 58, partial_info)
	_assert(pill_always.get_badge_text() == "RELAX LIPS", "Persistent ToneCoachPill shows RELAX LIPS on Trumpet high partial")
	pill_always.free()


func _test_responsive_5tab_shell() -> void:
	print("-- Testing Responsive 5-Tab Shell, Hubs, ToneCoachPill Wiring & Narrow Mobile Sheet Music --")
	var packed := load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Main scene loads for 5-tab shell tests")
	if packed == null:
		return

	var main_node := packed.instantiate()
	add_child(main_node)

	# 1. Canonical 5 destinations
	var canon_tabs: Array[String] = ["learn", "songs", "practice", "create", "progress"]
	_assert(main_node._nav_btns.size() == 5, "Main shell exposes exactly 5 top-level destinations")
	for tid in canon_tabs:
		main_node._select_nav(tid)
		_assert(main_node._active_nav == tid, "Canonical nav selects %s" % tid)
	main_node._select_nav("learn")
	_assert(main_node._learn_screen.visible and not main_node._songs_hub.visible, "Learn screen visible exclusively on 'learn'")
	main_node._select_nav("songs")
	_assert(main_node._songs_hub.visible and not main_node._learn_screen.visible, "SongsHub visible exclusively on 'songs'")
	main_node._select_nav("practice")
	_assert(main_node._practice_hub.visible and not main_node._songs_hub.visible, "PracticeHub visible exclusively on 'practice'")
	main_node._select_nav("create")
	_assert(main_node._theory_screen.visible and not main_node._practice_hub.visible, "TheoryScreen visible exclusively on 'create'")
	main_node._select_nav("progress")
	_assert(main_node._badges_screen.visible and not main_node._theory_screen.visible, "BadgesScreen visible exclusively on 'progress'")

	# 2. Legacy aliases map cleanly into the 5 hubs & submodes
	main_node._select_nav("pop")
	_assert(main_node._active_nav == "songs", "Legacy 'pop' maps to 'songs'")
	main_node._select_nav("karaoke")
	_assert(main_node._active_nav == "songs" and main_node._songs_hub.get_active_mode() == "karaoke", "Legacy 'karaoke' maps to songs->karaoke")
	main_node._select_nav("duet")
	_assert(main_node._active_nav == "songs" and main_node._songs_hub.get_active_mode() == "duet", "Legacy 'duet' maps to songs->duet")
	main_node._select_nav("daily")
	_assert(main_node._active_nav == "practice" and main_node._practice_hub.get_active_mode() == "daily", "Legacy 'daily' maps to practice->daily")
	main_node._select_nav("studio")
	_assert(main_node._active_nav == "practice" and main_node._practice_hub.get_active_mode() == "studio", "Legacy 'studio' maps to practice->studio")
	main_node._select_nav("theory")
	_assert(main_node._active_nav == "create", "Legacy 'theory' maps to 'create'")
	main_node._select_nav("badges")
	_assert(main_node._active_nav == "progress", "Legacy 'badges' maps to 'progress'")

	# 3. SongsHubScreen 4 modes & PracticeHubScreen 2 modes
	main_node._select_nav("songs")
	for smode in ["songbook", "pop", "karaoke", "duet"]:
		var sm: String = str(smode)
		main_node._songs_hub.select_mode(sm)
		_assert(main_node._songs_hub.get_active_mode() == sm, "SongsHub switches cleanly to %s" % sm)
	_assert(main_node._songs_hub.duet_screen.visible and not main_node._songs_hub.songbook_screen.visible, "SongsHub shows only selected sub-screen")

	main_node._select_nav("practice")
	for pmode in ["daily", "studio"]:
		var pm_id: String = str(pmode)
		main_node._practice_hub.select_mode(pm_id)
		_assert(main_node._practice_hub.get_active_mode() == pm_id, "PracticeHub switches cleanly to %s" % pm_id)

	# 4. ToneCoachPill live wiring in SongbookScreen, PracticeStudioScreen & LessonSessionScreen (strictly NO pitch bar on set-pitch!)
	main_node._select_nav("songs")
	main_node._songs_hub.select_mode("songbook")
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_FLUTE)
	main_node._songbook_screen.refresh()
	_assert(main_node._songbook_screen._meter == null, "Songbook keeps _meter == null for set-pitch Flute")
	_assert(main_node._songbook_screen._tone_pill != null and not main_node._songbook_screen._tone_pill.visible, "Songbook ToneCoachPill exists and stays hidden at rest")
	main_node._songbook_screen.start_song()
	var sb_target: int = int(main_node._songbook_screen._events[0]["midi"])
	var ob_sim := {
		"active": true,
		"detected": true,
		"midi_float": float(sb_target + 12),
		"full_name": MusicTheory.midi_to_full_name(sb_target + 12),
		"rms": 0.16,
		"confidence": 0.96,
		"acoustic": {"rms": 0.16, "aperiodicity": 0.04, "noise_ratio": 1.0, "clip_ratio": 0.0, "harmonic_brightness": 0.4, "valid": true},
		"acoustic_history": [],
	}
	main_node._songbook_screen._on_mic_pitch(ob_sim)
	_assert(main_node._songbook_screen._tone_pill.visible and main_node._songbook_screen._tone_pill.get_badge_text() == "SOFTER AIR", "Songbook ToneCoachPill activates on Flute overblow")
	main_node._songbook_screen.stop_song()
	_assert(not main_node._songbook_screen._tone_pill.visible, "Songbook ToneCoachPill hides again on stop_song")

	# PracticeStudioScreen Wind & Trumpet ToneCoachPill wiring
	main_node._select_nav("practice")
	main_node._practice_hub.select_mode("studio")
	main_node._studio_screen.select_studio_tab(MusicTheory.INSTRUMENT_FLUTE)
	_assert(main_node._studio_screen._wind_tone_pill != null and not main_node._studio_screen._wind_tone_pill.visible, "Studio Wind ToneCoachPill hidden before mic starts")
	main_node._studio_screen._toggle_wind_mic()
	_assert(main_node._studio_screen._wind_tone_pill.visible and main_node._studio_screen._wind_tone_pill.get_badge_text() == "TONE COACH", "Studio Wind ToneCoachPill shows ready banner when mic starts")
	main_node._studio_screen.stop_all_mics()
	_assert(not main_node._studio_screen._wind_tone_pill.visible, "Studio Wind ToneCoachPill hides when mic stops")

	main_node._studio_screen.select_studio_tab(MusicTheory.INSTRUMENT_TRUMPET)
	main_node._studio_screen._toggle_trumpet_mic()
	_assert(main_node._studio_screen._trumpet_tone_pill.visible, "Studio Trumpet ToneCoachPill shows when mic starts")
	main_node._studio_screen.stop_all_mics()

	# LessonSessionScreen wind/brass ToneCoachPill wiring (still _wb_meter == null!)
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_FLUTE)
	var fl_lesson := Curriculum.find_lesson("flute_first_notes", MusicTheory.INSTRUMENT_FLUTE)
	main_node._launch_lesson(fl_lesson)
	var found_wb := false
	for _step in range(main_node._lesson_overlay._exercises.size()):
		if main_node._lesson_overlay._wb_active:
			found_wb = true
			break
		main_node._lesson_overlay._on_continue()
	_assert(found_wb and main_node._lesson_overlay._wb_meter == null, "Wind/brass lesson preserves _wb_meter == null")
	_assert(main_node._lesson_overlay._active_tone_pill != null and not main_node._lesson_overlay._active_tone_pill.visible, "Wind/brass lesson attaches auto-hiding ToneCoachPill")
	main_node._lesson_overlay._exit_session()
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	# 5. SongPlayAlongWidget narrow-mobile vs wide-tablet spacing layout check
	var lane := SongPlayAlongWidget.new()
	lane.set_instrument(MusicTheory.INSTRUMENT_PIANO)
	lane.events = SongbookCatalog.build_playable_events("mo_li_hua", MusicTheory.INSTRUMENT_PIANO)
	lane.size = Vector2(356.0, 166.0) # Typical 412px phone stage inner width
	var m_mob := lane.get_layout_metrics()
	_assert(lane.is_narrow_layout() and bool(m_mob["is_narrow"]), "356px SongPlayAlongWidget uses narrow layout")
	_assert(float(m_mob["left_w"]) == 0.0 and float(m_mob["top_strip_h"]) >= 20.0, "Narrow layout collapses left sidebar into compact top strip")
	_assert(float(m_mob["track_w"]) >= 260.0, "Narrow layout unlocks wide scrolling staff track (>= 260px)")
	_assert(float(m_mob["future_beats"]) <= 3.5, "Narrow layout scales down future_beats lookahead cleanly")
	_assert(float(m_mob["px_per_beat"]) * 0.5 >= 34.0, "Narrow layout guarantees >= 34px spacing between consecutive eighth notes")

	lane.size = Vector2(1040.0, 166.0) # Tablet landscape
	var m_tab := lane.get_layout_metrics()
	_assert(not lane.is_narrow_layout() and float(m_tab["left_w"]) == 146.0 and absf(float(m_tab["visible_beats"]) - 7.5) < 0.01, "Wide layout preserves left info sidebar and 7.5-beat lookahead")

	lane.set_instrument(MusicTheory.INSTRUMENT_VOICE)
	lane.size = Vector2(356.0, 176.0)
	var m_vox_mob := lane.get_layout_metrics()
	_assert(bool(m_vox_mob["is_narrow"]) and float(m_vox_mob["left_w"]) == 0.0 and float(m_vox_mob["top_strip_h"]) >= 24.0, "Vocal pitch bar collapses left sidebar into compact top note strip on mobile")
	lane.free()

	remove_child(main_node)
	main_node.free()


func _test_notation_and_literacy() -> void:
	print("-- Testing Key Signatures, Engraving, 3-Stage Cues, Note Mastery & Literacy-First Lessons --")
	# 1. MusicTheory.KEY_SIGNATURES & midi_to_staff_step_in_key
	for k_id in ["C", "G", "D", "A", "F", "Bb", "Eb", "Am", "Dm", "Cm"]:
		var ks_key: String = str(k_id)
		_assert(MusicTheory.KEY_SIGNATURES.has(ks_key), "KEY_SIGNATURES includes %s" % ks_key)
	_assert(int(MusicTheory.KEY_SIGNATURES["G"]["count"]) == 1 and str(MusicTheory.KEY_SIGNATURES["G"]["type"]) == "sharp", "G Major has 1 sharp")
	_assert(int(MusicTheory.KEY_SIGNATURES["F"]["count"]) == 1 and bool(MusicTheory.KEY_SIGNATURES["F"]["prefer_flats"]), "F Major has 1 flat & prefer_flats")
	_assert(int(MusicTheory.KEY_SIGNATURES["Cm"]["count"]) == 3 and str(MusicTheory.KEY_SIGNATURES["Cm"]["type"]) == "flat", "C Minor has 3 flats")

	var g_fsharp: Dictionary = MusicTheory.midi_to_staff_step_in_key(66, "treble", "G", false)
	_assert(str(g_fsharp["accidental"]) == "" and str(g_fsharp["letter"]) == "F" and int(g_fsharp["step"]) == 1, "G Major F#4 needs no accidental (in-key)")
	var g_fnat: Dictionary = MusicTheory.midi_to_staff_step_in_key(65, "treble", "G", false)
	_assert(str(g_fnat["accidental"]) == "n" and str(g_fnat["letter"]) == "F" and int(g_fnat["step"]) == 1, "G Major F4 natural gets explicit natural sign")

	var f_bflat: Dictionary = MusicTheory.midi_to_staff_step_in_key(70, "treble", "F", true)
	_assert(str(f_bflat["accidental"]) == "" and str(f_bflat["letter"]) == "B" and int(f_bflat["step"]) == 4, "F Major Bb4 needs no accidental (in-key)")
	var f_bnat: Dictionary = MusicTheory.midi_to_staff_step_in_key(71, "treble", "F", true)
	_assert(str(f_bnat["accidental"]) == "n" and str(f_bnat["letter"]) == "B" and int(f_bnat["step"]) == 4, "F Major B4 natural gets explicit natural sign")

	var cm_eflat: Dictionary = MusicTheory.midi_to_staff_step_in_key(63, "treble", "Cm", true)
	_assert(str(cm_eflat["accidental"]) == "" and str(cm_eflat["letter"]) == "E" and str(cm_eflat["display_name"]) == "Eb4", "C Minor spells MIDI 63 cleanly as in-key Eb4")
	var c_eflat_pref: Dictionary = MusicTheory.midi_to_staff_step_in_key(63, "treble", "C", true)
	_assert(str(c_eflat_pref["accidental"]) == "b" and str(c_eflat_pref["letter"]) == "E", "C Major with prefer_flats spells MIDI 63 as Eb")

	var steps_c: Array[Dictionary] = MusicTheory.get_key_signature_steps("treble", "C")
	var steps_g_t: Array[Dictionary] = MusicTheory.get_key_signature_steps("treble", "G")
	var steps_g_b: Array[Dictionary] = MusicTheory.get_key_signature_steps("bass", "G")
	var steps_f_t: Array[Dictionary] = MusicTheory.get_key_signature_steps("treble", "F")
	var steps_bb_b: Array[Dictionary] = MusicTheory.get_key_signature_steps("bass", "Bb")
	_assert(steps_c.is_empty(), "Key of C has 0 key signature steps")
	_assert(steps_g_t.size() == 1 and int(steps_g_t[0]["step"]) == 8 and str(steps_g_t[0]["type"]) == "#", "Treble G Major sharp sits on F5 (step 8)")
	_assert(steps_g_b.size() == 1 and int(steps_g_b[0]["step"]) == 6 and str(steps_g_b[0]["type"]) == "#", "Bass G Major sharp sits on F3 (step 6)")
	_assert(steps_f_t.size() == 1 and int(steps_f_t[0]["step"]) == 4 and str(steps_f_t[0]["type"]) == "b", "Treble F Major flat sits on B4 (step 4)")
	_assert(steps_bb_b.size() == 2 and int(steps_bb_b[0]["step"]) == 2 and int(steps_bb_b[1]["step"]) == 5, "Bass Bb Major flats sit on B2 (step 2) & E3 (step 5)")

	# 2. StaffWidget show_phrase, set_phrase_progress & new rhythm cards
	var sw := StaffWidget.new()
	sw.show_phrase([62, 64, 66, 67], [1.0, 1.0, 1.0, 2.0], "treble", "G", "4/4", false)
	_assert(sw.note_midis.size() == 4 and sw.note_durations.size() == 4, "StaffWidget.show_phrase stores notes & durations")
	_assert(sw.key_signature == "G" and sw.time_signature == "4/4" and sw.clef == "treble", "StaffWidget.show_phrase stores key, time & clef")
	sw.set_phrase_progress(2, 2)
	_assert(sw.highlight_index == 2 and sw.completed_count == 2, "StaffWidget.set_phrase_progress updates highlight & completed counts")
	for sym in ["dotted_half", "quarter_rest", "half_rest", "eighth_rest", "sharp_flat_natural"]:
		var sym_s: String = str(sym)
		sw.show_rhythm_symbol(sym_s)
		_assert(sw.rhythm_symbol == sym_s and sw.note_midis.is_empty(), "StaffWidget renders rhythm card '%s'" % sym_s)
	sw.free()

	# 3. AppState 3-stage cue_stage + note_mastery + CloudSync merge
	var state_script := load("res://scripts/autoload/app_state.gd")
	var st = state_script.new()
	st.save_path = "user://mulingo_literacy_unit_test_save.json"
	var abs_save := ProjectSettings.globalize_path(st.save_path)
	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(abs_save)
	st.load_state()

	_assert(st.get_cue_stage() == AppState.CUE_STAGE_GUIDED and st.get_cue_stage_label() == "Guided", "Default cue_stage is Guided (0)")
	_assert(st.should_use_color_notes() and not st.get_hide_visual_cues(), "Guided stage enables color notes & shows instrument cues")
	st.set_cue_stage(AppState.CUE_STAGE_BRIDGE)
	_assert(st.get_cue_stage() == AppState.CUE_STAGE_BRIDGE and st.get_cue_stage_label() == "Bridge", "Bridge stage (1) persists cleanly")
	_assert(not st.should_use_color_notes() and not st.get_hide_visual_cues(), "Bridge stage switches to black ink while keeping instrument visible")
	st.set_cue_stage(AppState.CUE_STAGE_SIGHT_READ)
	_assert(st.get_cue_stage() == AppState.CUE_STAGE_SIGHT_READ and st.get_cue_stage_label() == "Sight-Read", "Sight-Read stage (2) persists cleanly")
	_assert(not st.should_use_color_notes() and st.get_hide_visual_cues(), "Sight-Read stage syncs hide_visual_cues = true")
	st.set_hide_visual_cues(false)
	_assert(st.get_cue_stage() == AppState.CUE_STAGE_GUIDED, "set_hide_visual_cues(false) syncs cue_stage back to Guided")
	st.set_hide_visual_cues(true)
	_assert(st.get_cue_stage() == AppState.CUE_STAGE_SIGHT_READ, "set_hide_visual_cues(true) syncs cue_stage to Sight-Read")

	_assert(st.get_note_accuracy(64) < 0.0 and st.get_mastered_note_count() == 0, "Untested note returns -1.0 accuracy and 0 mastered")
	st.record_note_attempt(64, true)
	st.record_note_attempt(64, true)
	st.record_note_attempt(64, true)
	_assert_near(st.get_note_accuracy(64), 1.0, 0.001, "3/3 hits yields 1.0 accuracy on E4")
	_assert(st.get_mastered_note_count() == 1, "3+ hits at >=80% marks note as mastered")
	st.record_note_attempt(65, false)
	st.record_note_attempt(65, false)
	st.record_note_attempt(65, true)
	_assert_near(st.get_note_accuracy(65), 1.0 / 3.0, 0.01, "1/3 hits yields ~0.333 accuracy on F4")
	var weak_piano: Array[int] = st.get_weak_notes(MusicTheory.INSTRUMENT_PIANO, 4)
	_assert(weak_piano.size() == 4 and weak_piano[0] == 65, "get_weak_notes prioritizes missed note F4 first")
	_assert(st.get_note_accuracy(64, MusicTheory.INSTRUMENT_VIOLIN) < 0.0 and st.get_mastered_note_count(MusicTheory.INSTRUMENT_VIOLIN) == 0, "Piano note mastery does NOT bleed into Violin")
	st.set_active_instrument(MusicTheory.INSTRUMENT_VIOLIN)
	_assert(st.get_mastered_note_count() == 0, "Active-instrument mastered note count is isolated per instrument")
	st.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)

	if FileAccess.file_exists(st.save_path):
		DirAccess.remove_absolute(abs_save)
	st.free()

	# CloudSync merge of note_mastery & cue_stage
	var loc_lit := {
		"version": 1,
		"active_profile_id": "p_lit",
		"profiles": [{
			"id": "p_lit",
			"name": "Rin",
			"last_active_date": "2026-12-26",
			"cue_stage": 1,
			"hide_visual_cues": false,
			"note_mastery": {
				"60": {"hits": 4, "misses": 1},
				"64": {"hits": 2, "misses": 0},
			},
		}],
	}
	var rem_lit := {
		"version": 1,
		"active_profile_id": "p_lit",
		"profiles": [{
			"id": "p_lit",
			"name": "Rin",
			"last_active_date": "2026-12-28",
			"cue_stage": 2,
			"hide_visual_cues": true,
			"note_mastery": {
				"60": {"hits": 2, "misses": 3},
				"67": {"hits": 5, "misses": 0},
			},
		}],
	}
	var merged_lit: Dictionary = CloudSync.merge_save_data(loc_lit, rem_lit)
	var m_prof: Dictionary = (merged_lit["profiles"] as Array)[0]
	var m_nm: Dictionary = m_prof["note_mastery"]
	_assert(int(m_nm["60"]["hits"]) == 4 and int(m_nm["60"]["misses"]) == 3, "CloudSync merges note_mastery taking max hits & misses")
	_assert(m_nm.has("64") and m_nm.has("67"), "CloudSync unions note_mastery MIDI keys")
	_assert(int(m_prof["cue_stage"]) == 2 and bool(m_prof["hide_visual_cues"]), "CloudSync merges newer cue_stage & syncs hide_visual_cues")

	# 4. Instrument-first Learn Path (Fundamentals -> First Octave -> Simple Melodies) separated from Music Theory Path!
	var p_units: Array[Dictionary] = Curriculum.get_units_for_instrument(MusicTheory.INSTRUMENT_PIANO)
	_assert(str(p_units[0]["id"]) == "unit_basics", "Instrument path starts with Unit 1 Fundamentals & First Octave")
	var u0_lids: Array[String] = []
	for raw_l in (p_units[0]["lessons"] as Array):
		u0_lids.append(str((raw_l as Dictionary)["id"]))
	_assert(u0_lids == ["basics_notes", "basics_first_octave", "basics_simple_melodies"], "Unit 1 focuses purely on starter notes, first octave & simple melodies (no theory quizzes)")
	_assert(str(p_units[2]["id"]) == "unit_scales_chords", "Unit 3 builds first-octave scales & playable staff melodies")
	_assert(p_units[0].has("song_milestone") and str(p_units[0]["song_milestone"]["mode"]) == "songbook", "Unit 1 exposes Hot Cross Groove milestone")
	_assert(p_units[1].has("song_milestone") and str(p_units[1]["song_milestone"]["mode"]) == "songbook", "Unit 2 (Spotlight) exposes Songbook milestone")
	_assert(p_units[2].has("song_milestone") and str(p_units[2]["song_milestone"]["song_id"]) == "ode_to_joy_song", "Unit 3 (Scales & Songs) exposes Ode to Joy milestone")
	_assert(p_units[3].has("song_milestone") and str(p_units[3]["song_milestone"]["mode"]) == "pop", "Unit 4 (Pop Bootcamp) exposes Pop Stage milestone")

	# Verify pure theory units are separated out of the instrument path into get_theory_and_composition_units()
	var p_unit_ids: Array[String] = []
	for pu in p_units:
		p_unit_ids.append(str(pu["id"]))
	_assert(not p_unit_ids.has("unit_staff") and not p_unit_ids.has("unit_rhythm") and not p_unit_ids.has("unit_intervals"), "Instrument Learn path separates out abstract Staff/Rhythm/Intervals theory labs")
	var th_units: Array[Dictionary] = Curriculum.get_theory_and_composition_units()
	var th_unit_ids: Array[String] = []
	for tu in th_units:
		th_unit_ids.append(str(tu["id"]))
	_assert(th_unit_ids.has("unit_theory_ear_intervals") and th_unit_ids.has("unit_staff") and th_unit_ids.has("unit_rhythm") and th_unit_ids.has("unit_theory_core") and th_unit_ids.has("unit_theory_compose"), "Theory & Composition path hosts all 5 dedicated music theory labs")

	# Verify First Octave & Simple Melodies lessons generate hands-on playable exercises for all 9 instruments
	for inst_id in MusicTheory.INSTRUMENT_ORDER:
		var iid: String = str(inst_id)
		var oct_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("basics_first_octave", iid), iid, "soprano")
		var mel_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("basics_simple_melodies", iid), iid, "soprano")
		_assert(oct_exs.size() == 4 and str(oct_exs[0]["type"]) != "multiple_choice", "First Octave lesson generates 4 hands-on exercises for %s" % iid)
		_assert(mel_exs.size() == 4 and str(mel_exs[0]["type"]) != "multiple_choice", "Simple Melodies lesson generates 4 playable melodies for %s" % iid)

	for tc_lid in ["staff_treble_spaces", "staff_play_first_notes", "staff_keys_accidentals", "rhythm_values", "rhythm_rests_ties"]:
		var lid_s: String = str(tc_lid)
		var l_dict: Dictionary = Curriculum.find_lesson(lid_s, MusicTheory.INSTRUMENT_PIANO)
		var l_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(l_dict, MusicTheory.INSTRUMENT_PIANO, "soprano")
		_assert(not l_exs.is_empty() and l_exs[0].has("teach_card"), "Lesson %s includes Teach-First card on Exercise 0" % lid_s)

	var spaces_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("staff_treble_spaces", MusicTheory.INSTRUMENT_PIANO), MusicTheory.INSTRUMENT_PIANO, "soprano")
	_assert(bool(spaces_exs[0].get("force_black_ink", false)), "Staff quiz enforces force_black_ink = true")

	for inst_id in MusicTheory.INSTRUMENT_ORDER:
		var iid: String = str(inst_id)
		var ph_lesson: Dictionary = Curriculum.find_lesson("staff_play_first_notes", iid)
		var ph_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(ph_lesson, iid, "soprano")
		_assert(ph_exs.size() >= 4 and str(ph_exs[0]["type"]) == "staff_play_phrase", "staff_play_first_notes generates staff_play_phrase for %s" % iid)
		_assert(bool(ph_exs[0].get("force_black_ink", false)) and (ph_exs[0]["notes"] as Array).size() >= 3, "staff_play_phrase is black-ink with >=3 notes for %s" % iid)

	var cello_ph: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("staff_play_first_notes", MusicTheory.INSTRUMENT_CELLO), MusicTheory.INSTRUMENT_CELLO, "soprano")
	_assert(str(cello_ph[0]["clef"]) == "bass", "Cello staff_play_phrase uses Bass Clef")

	# 5. LessonSessionScreen: Teach-First dismiss + staff_play_phrase launch + Mistake Re-Queue
	var saved_app_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted := AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	var lss := LessonSessionScreen.new()
	add_child(lss)
	var staff_l: Dictionary = Curriculum.find_lesson("staff_play_first_notes", MusicTheory.INSTRUMENT_PIANO)
	var staff_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(staff_l, MusicTheory.INSTRUMENT_PIANO, "soprano")
	lss.start_session(str(staff_l["id"]), str(staff_l["title"]), staff_exs, false, 40, 16, MusicTheory.INSTRUMENT_PIANO)
	_assert(lss.is_showing_teach_card(), "LessonSessionScreen displays Teach-First card before Exercise 0")
	lss.dismiss_teach_card()
	_assert(not lss.is_showing_teach_card() and lss._phrase_active, "dismiss_teach_card transitions straight into staff_play_phrase")
	_assert(lss._phrase_staff != null and not lss._phrase_staff.color_notes, "staff_play_phrase mounts black-ink StaffWidget")

	# Mistake Re-Queue verification
	var rq_exs: Array[Dictionary] = [
		{"type": "multiple_choice", "prompt": "Q1", "choices": ["A", "B"], "correct_index": 0, "target_midi": 60},
		{"type": "multiple_choice", "prompt": "Q2", "choices": ["C", "D"], "correct_index": 1, "target_midi": 64},
	]
	lss.start_session("test_requeue", "Mistake Review Test", rq_exs, false, 20, 10, MusicTheory.INSTRUMENT_PIANO)
	lss._handle_answer(false, "Try again!")
	lss._on_continue()
	lss._handle_answer(true, "Correct!")
	lss._on_continue()
	_assert(lss._in_mistake_review and lss._review_pill.visible and lss._exercises.size() == 3, "Missed exercise is re-queued into Quick Review at end of lesson")
	lss._exit_session()
	remove_child(lss)
	lss.free()

	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_app_data
	AppState.save_state()


func _test_page_view_twohand_and_pop() -> void:
	print("-- Testing 22-Song Catalog, Two-Hand Bass LH, SheetPageWidget & Syncopated Pop Charts --")
	# 1. SongbookCatalog 22+ songs, new classics, rests & LH generation
	_assert(SongbookCatalog.SONGS.size() >= 22, "SongbookCatalog now includes >= 22 songs")
	var expected_new := {
		"minuet_in_g": {"key": "G", "time": "3/4"},
		"fur_elise_theme": {"key": "Am", "time": "3/4"},
		"canon_in_d_piano": {"key": "D", "time": "4/4"},
		"moonlight_pop_ballad": {"key": "F", "time": "4/4"},
	}
	for raw_sid in expected_new.keys():
		var sid: String = str(raw_sid)
		var exp: Dictionary = expected_new[sid]
		var song: Dictionary = SongbookCatalog.get_song(sid)
		_assert(str(song["id"]) == sid, "New flagship song '%s' exists in SongbookCatalog" % sid)
		_assert(str(song.get("key_signature", "")) == str(exp["key"]), "%s has key_signature %s" % [sid, exp["key"]])
		_assert(str(song.get("time_signature", "")) == str(exp["time"]), "%s has time_signature %s" % [sid, exp["time"]])
		_assert(song.has("lh_notes") and not (song["lh_notes"] as Array).is_empty(), "%s includes explicit two-hand lh_notes" % sid)

	var minuet_ev: Array[Dictionary] = SongbookCatalog.build_playable_events("minuet_in_g", MusicTheory.INSTRUMENT_PIANO)
	var minuet_has_rest: bool = false
	for ev in minuet_ev:
		if int(ev["midi"]) == -1 and bool(ev["is_rest"]):
			minuet_has_rest = true
			break
	_assert(minuet_has_rest, "build_playable_events preserves rests (midi == -1, is_rest == true) in Minuet in G")

	for raw_s in SongbookCatalog.SONGS:
		var s: Dictionary = raw_s
		var sid: String = str(s["id"])
		var lh_ev: Array[Dictionary] = SongbookCatalog.build_lh_events(sid, MusicTheory.INSTRUMENT_PIANO)
		_assert(not lh_ev.is_empty(), "build_lh_events generates Bass-Clef events for %s" % sid)
		var all_bass: bool = true
		for lev in lh_ev:
			if not bool(lev.get("is_rest", false)) and int(lev.get("midi", 48)) > 62:
				all_bass = false
				break
		_assert(all_bass, "LH events stay in Bass-Clef range (<=62) for %s" % sid)

	# 2. SheetPageWidget API & layout
	var spw := SheetPageWidget.new()
	spw.size = Vector2(960.0, 320.0)
	spw.beats_per_bar = 3
	spw.key_signature = "G"
	spw.time_signature = "3/4"
	spw.events = minuet_ev
	spw.lh_events = SongbookCatalog.build_lh_events("minuet_in_g", MusicTheory.INSTRUMENT_PIANO)
	spw.set_instrument(MusicTheory.INSTRUMENT_PIANO)
	_assert(spw.get_active_clef() == "grand", "SheetPageWidget uses Grand Staff for Two-Hand Piano")
	_assert(spw.get_total_bars() >= 4, "SheetPageWidget computes >= 4 bars for Minuet in G")
	_assert(spw.get_bars_per_system() == 4, "SheetPageWidget renders 4 bars/system on wide tablet/desktop")

	spw.set_instrument(MusicTheory.INSTRUMENT_CELLO)
	_assert(spw.get_active_clef() == "bass", "SheetPageWidget uses Bass Clef for Cello")
	spw.set_instrument(MusicTheory.INSTRUMENT_VIOLIN)
	_assert(spw.get_active_clef() == "treble", "SheetPageWidget uses Treble Clef for Violin")
	spw.set_instrument(MusicTheory.INSTRUMENT_PIANO)

	spw.set_cue_stage(0)
	_assert(spw.color_notes and not spw.hide_cues, "SheetPageWidget cue_stage 0 = Guided")
	spw.set_cue_stage(1)
	_assert(not spw.color_notes and not spw.hide_cues, "SheetPageWidget cue_stage 1 = Bridge black-ink")
	spw.set_cue_stage(2)
	_assert(not spw.color_notes and spw.hide_cues, "SheetPageWidget cue_stage 2 = Sight-Read")

	spw.set_hand_mode("rh")
	_assert(spw.hand_mode == "rh", "SheetPageWidget switches hand_mode to 'rh'")
	spw.set_hand_mode("lh")
	_assert(spw.hand_mode == "lh", "SheetPageWidget switches hand_mode to 'lh'")
	spw.set_hand_mode("both")
	_assert(spw.hand_mode == "both", "SheetPageWidget switches hand_mode to 'both'")

	spw.set_loop_bars(5, 2)
	_assert(spw.loop_start_bar == 2 and spw.loop_end_bar == 5, "SheetPageWidget normalizes A-B loop range 2..5")
	spw.clear_loop()
	_assert(spw.loop_start_bar == -1 and spw.loop_end_bar == -1, "SheetPageWidget.clear_loop resets loop")

	spw.set_trouble_bars([4, 1, 4])
	_assert(spw.trouble_bars == [1, 4], "SheetPageWidget deduplicates & sorts trouble_bars")
	spw.clear_trouble_bars()
	_assert(spw.trouble_bars.is_empty(), "SheetPageWidget.clear_trouble_bars empties trouble bars")

	var page_info: Dictionary = spw.get_page_info()
	var bar_rects: Array = page_info.get("bar_rects", [])
	_assert(not bar_rects.is_empty(), "SheetPageWidget computes interactive bar hit-rects")
	if not bar_rects.is_empty():
		var first_entry: Dictionary = bar_rects[0]
		var first_rect: Rect2 = first_entry["rect"]
		_assert(spw.get_bar_at_position(first_rect.get_center()) == int(first_entry["bar"]), "SheetPageWidget.get_bar_at_position hits bar 0")

	spw.size = Vector2(380.0, 320.0)
	_assert(spw.get_bars_per_system() == 2, "SheetPageWidget adapts to 2 bars/system on narrow mobile")
	spw.free()

	# 3. PopSongCatalog syncopated melody_events (4.0 beats/bar) & transposed_key_signature
	for raw_ps in PopSongCatalog.SONGS:
		var ps: Dictionary = raw_ps
		var psid: String = str(ps["id"])
		var chart_c: Array[Dictionary] = PopSongCatalog.build_chart(psid, 0, "all")
		var all_sum_four: bool = true
		for bar in chart_c:
			var mevs: Array = bar.get("melody_events", [])
			if mevs.is_empty():
				all_sum_four = false
				break
			var total_b: float = 0.0
			for raw_me in mevs:
				var me: Dictionary = raw_me
				total_b += float(me.get("beats", 0.0))
			if absf(total_b - 4.0) > 0.01:
				all_sum_four = false
				break
		_assert(all_sum_four, "PopSongCatalog %s melody_events sum to exactly 4.0 beats/bar" % psid)
		_assert(str(chart_c[0].get("transposed_key_signature", "")) == "C", "PopSongCatalog %s untransposed key is C" % psid)
		var chart_g: Array[Dictionary] = PopSongCatalog.build_chart(psid, 7, "chorus")
		_assert(str(chart_g[0].get("transposed_key_signature", "")) == "G", "PopSongCatalog %s transposed +7 key is G" % psid)
		var chart_f: Array[Dictionary] = PopSongCatalog.build_chart(psid, 5, "verse")
		_assert(str(chart_f[0].get("transposed_key_signature", "")) == "F", "PopSongCatalog %s transposed +5 key is F" % psid)


func _test_midi_musicxml_and_sprint() -> void:
	print("-- Testing MidiInputEngine, SheetFileImporter (MusicXML/MXL/MIDI), Audio Mix & Sight-Reading Sprint --")
	# 1. MidiInputEngine deterministic simulation helpers
	MidiInputEngine.clear_all_notes()
	_assert(MidiInputEngine.get_active_midis().is_empty(), "MidiInputEngine starts clear")
	var midi_log := {"on": 0, "off": 0, "chord": 0}
	var on_cb := func(_m: int, _v: float, _c: int): midi_log["on"] = int(midi_log["on"]) + 1
	var off_cb := func(_m: int, _c: int): midi_log["off"] = int(midi_log["off"]) + 1
	var ch_cb := func(_ms: Array[int]): midi_log["chord"] = int(midi_log["chord"]) + 1
	MidiInputEngine.note_on.connect(on_cb)
	MidiInputEngine.note_off.connect(off_cb)
	MidiInputEngine.chord_changed.connect(ch_cb)

	MidiInputEngine.simulate_note_on(60, 0.8)
	_assert(MidiInputEngine.is_note_active(60) and MidiInputEngine.get_active_midis() == [60], "simulate_note_on activates MIDI 60")
	_assert_near(MidiInputEngine.get_note_velocity(60), 0.8, 0.01, "simulate_note_on preserves velocity")
	MidiInputEngine.simulate_note_off(60)
	_assert(not MidiInputEngine.is_note_active(60) and MidiInputEngine.get_active_midis().is_empty(), "simulate_note_off releases MIDI 60")
	MidiInputEngine.simulate_chord([67, 60, 64], 0.9)
	_assert(MidiInputEngine.get_active_midis() == [60, 64, 67], "simulate_chord tracks sorted polyphonic chord [60, 64, 67]")
	MidiInputEngine.clear_all_notes()
	_assert(MidiInputEngine.get_active_midis().is_empty(), "clear_all_notes releases all active notes")
	_assert(int(midi_log["on"]) == 4 and int(midi_log["off"]) == 4 and int(midi_log["chord"]) >= 4, "MidiInputEngine emits note_on, note_off & chord_changed")
	MidiInputEngine.note_on.disconnect(on_cb)
	MidiInputEngine.note_off.disconnect(off_cb)
	MidiInputEngine.chord_changed.disconnect(ch_cb)

	# 2. SheetFileImporter: MusicXML, MIDI, MXL ZIP round-trip & save_to_songbook
	var sample_xml: String = SheetFileImporter.build_sample_musicxml()
	var xml_res: Dictionary = SheetFileImporter.parse_musicxml_string(sample_xml)
	_assert(bool(xml_res["ok"]), "SheetFileImporter parses sample MusicXML cleanly")
	var xml_song: Dictionary = xml_res["song"]
	_assert(str(xml_song["title"]) == "Koriko Morning Waltz", "MusicXML title parsed as 'Koriko Morning Waltz'")
	_assert(str(xml_song["key_signature"]) == "G" and str(xml_song["time_signature"]) == "3/4", "MusicXML key G & 3/4 time parsed")
	var xml_notes: Array = xml_song["notes"]
	var xml_lh: Array = xml_song["lh_notes"]
	var xml_has_rest: bool = false
	var xml_has_tie: bool = false
	for raw_xn in xml_notes:
		var xn: Dictionary = raw_xn
		if bool(xn.get("is_rest", false)):
			xml_has_rest = true
		if bool(xn.get("tied_to_next", false)):
			xml_has_tie = true
	_assert(xml_notes.size() >= 10 and xml_has_rest and xml_has_tie, "MusicXML parses RH notes, explicit rest & tie")
	_assert(xml_lh.size() >= 4, "MusicXML extracts LH bass accompaniment notes")

	var sample_mid: PackedByteArray = SheetFileImporter.build_sample_midi_bytes()
	var mid_res: Dictionary = SheetFileImporter.parse_midi_bytes(sample_mid)
	_assert(bool(mid_res["ok"]), "SheetFileImporter parses sample SMF MIDI bytes cleanly")
	var mid_song: Dictionary = mid_res["song"]
	_assert(str(mid_song["key_signature"]) == "F" and str(mid_song["time_signature"]) == "4/4", "MIDI key F & 4/4 time parsed")
	var mid_notes: Array = mid_song["notes"]
	var mid_lh: Array = mid_song["lh_notes"]
	var mid_has_rest: bool = false
	for raw_mn in mid_notes:
		var mn: Dictionary = raw_mn
		if bool(mn.get("is_rest", false)):
			mid_has_rest = true
			break
	_assert(mid_notes.size() >= 12 and mid_has_rest and mid_lh.size() >= 4, "MIDI splits RH + LH tracks and detects silent rest gap")

	# Compressed .mxl ZIP round-trip via ZIPPacker -> import_file
	var mxl_path := "user://test_sample_roundtrip.mxl"
	var mxl_abs := ProjectSettings.globalize_path(mxl_path)
	if FileAccess.file_exists(mxl_path):
		DirAccess.remove_absolute(mxl_abs)
	var zp := ZIPPacker.new()
	var zerr: Error = zp.open(mxl_path)
	_assert(zerr == OK, "ZIPPacker creates temp .mxl archive")
	if zerr == OK:
		zp.start_file("META-INF/container.xml")
		zp.write_file('<?xml version="1.0"?><container><rootfiles><rootfile full-path="score.musicxml"/></rootfiles></container>'.to_utf8_buffer())
		zp.close_file()
		zp.start_file("score.musicxml")
		zp.write_file(sample_xml.to_utf8_buffer())
		zp.close_file()
		zp.close()
	var mxl_res: Dictionary = SheetFileImporter.import_file(mxl_path)
	_assert(bool(mxl_res["ok"]) and str(mxl_res["song"]["title"]) == "Koriko Morning Waltz", "import_file unpacks & parses .mxl archive")
	_assert(str(mxl_res["song"]["key_signature"]) == "G" and str(mxl_res["song"].get("source_format", "")) == "mxl", ".mxl sets key G & source_format='mxl'")
	if FileAccess.file_exists(mxl_path):
		DirAccess.remove_absolute(mxl_abs)

	# save_to_songbook persistence round-trip to isolated temp path
	var imp_path := "user://test_sheet_file_imported.json"
	var imp_abs := ProjectSettings.globalize_path(imp_path)
	if FileAccess.file_exists(imp_path):
		DirAccess.remove_absolute(imp_abs)
	var saved_rec: Dictionary = SheetFileImporter.save_to_songbook(xml_song, imp_path)
	var loaded_recs: Array[Dictionary] = SheetMusicScanner.load_imported_songs(imp_path)
	_assert(loaded_recs.size() == 1 and str(loaded_recs[0]["id"]) == str(saved_rec["id"]), "save_to_songbook persists imported MusicXML song")
	_assert(str(loaded_recs[0]["key_signature"]) == "G" and not (loaded_recs[0]["lh_notes"] as Array).is_empty(), "Persisted imported song retains key_signature & lh_notes")
	if FileAccess.file_exists(imp_path):
		DirAccess.remove_absolute(imp_abs)

	# 3. AudioEngine independent mix controls
	var orig_mix: Dictionary = AudioEngine.get_mix_levels()
	AudioEngine.set_melody_volume(0.65)
	AudioEngine.set_backing_volume(0.45)
	AudioEngine.set_metronome_volume(0.25)
	var cur_mix: Dictionary = AudioEngine.get_mix_levels()
	_assert_near(float(cur_mix["melody"]), 0.65, 0.001, "AudioEngine.set_melody_volume persists")
	_assert_near(float(cur_mix["backing"]), 0.45, 0.001, "AudioEngine.set_backing_volume persists")
	_assert_near(float(cur_mix["metronome"]), 0.25, 0.001, "AudioEngine.set_metronome_volume persists")
	AudioEngine.set_melody_volume(-2.0)
	AudioEngine.set_backing_volume(9.0)
	var clamped_mix: Dictionary = AudioEngine.get_mix_levels()
	_assert_near(float(clamped_mix["melody"]), 0.0, 0.001, "AudioEngine clamps negative volume to 0.0")
	_assert_near(float(clamped_mix["backing"]), 1.2, 0.001, "AudioEngine clamps excessive volume to 1.2")
	AudioEngine.set_melody_volume(float(orig_mix["melody"]))
	AudioEngine.set_backing_volume(float(orig_mix["backing"]))
	AudioEngine.set_metronome_volume(float(orig_mix["metronome"]))

	# 4. PracticeHubScreen 3 tabs + SightReadingSprintScreen 3-Tier Policy & Note Pad / MIDI answer flow
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted := AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	var phub := PracticeHubScreen.new()
	add_child(phub)
	for pm in ["daily", "sprint", "studio"]:
		var pm_s: String = str(pm)
		phub.select_mode(pm_s)
		_assert(phub.get_active_mode() == pm_s, "PracticeHubScreen switches cleanly to '%s'" % pm_s)
	phub.select_mode("sprint")
	_assert(phub.sprint_screen.visible and not phub.daily_screen.visible and not phub.studio_screen.visible, "PracticeHubScreen displays SightReadingSprintScreen exclusively")

	# 3-tier notation policy check across Piano / Violin / Voice
	var srs: SightReadingSprintScreen = phub.sprint_screen
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	srs.refresh()
	_assert(srs._staff != null and srs._pitch_meter == null and srs._vocal_lane == null, "Sprint Piano enforces STAFF_ONLY (no pitch bar)")
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VIOLIN)
	srs.refresh()
	_assert(srs._staff != null and srs._pitch_meter != null and srs._pitch_meter.thin_mode, "Sprint Violin enforces STAFF_AND_THIN_PITCH")
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	srs.refresh()
	_assert(srs._staff == null and srs._vocal_lane != null and srs._voice_target_lbl != null, "Sprint Voice enforces PITCH_BAR_ONLY (no staff + note label)")

	# Interactive start_sprint -> Note Pad answer -> MIDI answer -> stop_sprint
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	srs.refresh()
	srs.start_sprint("sprint")
	_assert(srs.is_running() and srs.get_score() == 0, "SightReadingSprintScreen starts sprint cleanly")

	# Answer Card 1 via Note Pad (handles sharps cleanly if any)
	var target1: int = srs._current_target_midi
	var name1: String = MusicTheory.midi_to_note_name(target1)
	if name1.ends_with("#"):
		srs._set_accidental_mod(1)
		srs._on_letter_button_pressed(name1.substr(0, 1))
	else:
		srs._set_accidental_mod(0)
		srs._on_letter_button_pressed(name1)
	_assert(srs.get_score() == 1 and srs.get_streak() == 1, "Note Pad answer scores +1 and increments streak")

	# Answer Card 2 via MidiInputEngine
	var target2: int = srs._current_target_midi
	MidiInputEngine.simulate_note_on(target2, 0.85)
	_assert(srs.get_score() == 2 and srs.get_streak() == 2, "USB/BT MIDI answer scores +1 and increments streak to 2")
	MidiInputEngine.clear_all_notes()

	srs.stop_sprint()
	_assert(not srs.is_running(), "SightReadingSprintScreen stops cleanly")

	remove_child(phub)
	phub.free()
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()


func _test_shell_milestone_and_picker_wiring() -> void:
	print("-- Testing Main Milestone Routing, Sprint Alias, MIDI HUD Pill & SongPickerDialog Hints --")
	var packed := load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Main scene loads for shell wiring test")
	if packed == null:
		return

	var main_node := packed.instantiate()
	add_child(main_node)

	# 1. _select_nav("sprint") alias
	main_node._select_nav("sprint")
	_assert(main_node._active_nav == "practice" and main_node._practice_hub.get_active_mode() == "sprint", "Main _select_nav('sprint') opens Practice -> Sight-Read")
	_assert(main_node._sprint_screen != null and main_node._sprint_screen.visible, "Main exposes visible _sprint_screen on 'sprint' alias")

	# 2. LearnPathScreen open_song_milestone routing (Songbook & Pop modes)
	main_node._learn_screen.open_song_milestone.emit("songbook", "minuet_in_g")
	_assert(main_node._active_nav == "songs" and main_node._songs_hub.get_active_mode() == "songbook", "Songbook milestone switches to Songs -> Songbook")
	_assert(main_node._songbook_screen._song_id == "minuet_in_g", "Songbook milestone selects minuet_in_g")

	main_node._learn_screen.open_song_milestone.emit("pop", "starlight_anthem")
	_assert(main_node._active_nav == "songs" and main_node._songs_hub.get_active_mode() == "pop", "Pop milestone switches to Songs -> Pop Band")
	_assert(main_node._pop_screen._song_id == "starlight_anthem", "Pop milestone selects starlight_anthem")

	# 3. PracticeHub celebration_requested -> Confetti wiring
	_assert(main_node._practice_hub.celebration_requested.get_connections().size() >= 1, "Main connects _practice_hub.celebration_requested to confetti")
	main_node._practice_hub.celebration_requested.emit()

	# 4. Top HUD MIDI Connected pill reacts live to MidiInputEngine.devices_changed
	_assert(main_node._midi_pill != null and not main_node._midi_pill.visible, "MIDI HUD pill hidden when no MIDI device is connected")
	MidiInputEngine.devices_changed.emit(PackedStringArray(["Koriko USB Piano"]))
	_assert(main_node._midi_pill.visible, "MIDI HUD pill lights up when MIDI device connects")
	MidiInputEngine.devices_changed.emit(PackedStringArray())
	_assert(not main_node._midi_pill.visible, "MIDI HUD pill hides when MIDI device disconnects")

	# 5. SongPickerDialog imported filter label & Key/2-Hand subtitle hints
	var picker: SongPickerDialog = main_node._song_picker_dialog
	_assert((picker._region_btns["imported"] as Button).text == "My Sheets & Files", "SongPickerDialog displays 'My Sheets & Files' filter pill")
	picker.open_for_songbook("minuet_in_g")
	_assert(picker._cards_grid.get_child_count() >= 22, "SongPickerDialog lists all >= 22 songs")
	var found_minuet_hint: bool = false
	for card_node in picker._cards_grid.get_children():
		var labels: Array[Node] = []
		_collect_labels(card_node, labels)
		for lbl_n in labels:
			var lbl := lbl_n as Label
			if lbl != null and lbl.text.contains("Key G · 3/4 · 2-Hand"):
				found_minuet_hint = true
				break
		if found_minuet_hint:
			break
	_assert(found_minuet_hint, "SongPickerDialog displays 'Key G · 3/4 · 2-Hand' hint for Minuet in G")
	picker.visible = false

	remove_child(main_node)
	main_node.free()


func _collect_labels(node: Node, out: Array[Node]) -> void:
	if node is Label:
		out.append(node)
	for child in node.get_children():
		_collect_labels(child, out)


func _test_singing_pitch_contour_and_license() -> void:
	print("-- Testing Live Singing Pitch Line/Dot Across All Voice Modes & MIT License --")

	# 1. Verify root MIT LICENSE exists and contains MIT terms
	_assert(FileAccess.file_exists("res://LICENSE"), "Root MIT LICENSE file exists")
	if FileAccess.file_exists("res://LICENSE"):
		var lic_txt: String = FileAccess.get_file_as_string("res://LICENSE")
		_assert(lic_txt.contains("MIT License") and lic_txt.contains("Permission is hereby granted, free of charge"), "LICENSE contains standard MIT license text")

	# 2. VocalPitchLaneWidget smooth rising & falling pitch contour + set_live_target preserves trail
	var vlane := VocalPitchLaneWidget.new()
	add_child(vlane)
	vlane.configure_targets([64], 0.65, false)
	var rise_midis: Array[float] = [60.0, 61.5, 63.0, 64.0, 66.5, 65.0]
	for rm in rise_midis:
		var info: Dictionary = {
			"detected": true,
			"midi_float": rm,
			"full_name": MusicTheory.midi_to_full_name(int(round(rm))),
			"cents": 0.0,
			"rms": 0.14,
		}
		vlane.feed_pitch(info, 0.05)
	_assert(vlane.get_pitch_trail().size() == rise_midis.size(), "VocalPitchLaneWidget records rising/falling voice trail")
	_assert(vlane.get_display_midi() > 63.5 and vlane.get_display_midi() < 67.0, "VocalPitchLaneWidget tracks smoothed voice MIDI height")
	_assert(vlane.get_voice_alpha() > 0.9, "VocalPitchLaneWidget voice dot is visible while singing")

	# Silence gap decays alpha gracefully without crashing
	vlane.feed_pitch({"detected": false, "midi_float": -1.0, "rms": 0.0}, 0.05)
	vlane._process(0.25)
	_assert(vlane.get_voice_alpha() < 0.9, "VocalPitchLaneWidget voice dot fades smoothly during silence")

	# set_live_target updates target WITHOUT wiping trail (for Pop Band & Duet)
	var before_trail: int = vlane.get_pitch_trail().size()
	vlane.set_live_target(67)
	_assert(vlane.target_midis.size() == 1 and vlane.target_midis[0] == 67, "VocalPitchLaneWidget set_live_target updates target MIDI")
	_assert(vlane.get_pitch_trail().size() == before_trail, "set_live_target preserves flowing pitch curve")

	# Free tuner mode auto-expands range if singer glides higher
	vlane.configure_targets([60, 72], 0.5, true)
	vlane.feed_pitch({"detected": true, "midi_float": 79.0, "full_name": "G5", "cents": 0.0, "rms": 0.14}, 0.05)
	_assert(vlane._max_midi >= 80.0, "Free tuner auto-expands vertical axis when voice rises above window")

	remove_child(vlane)
	vlane.free()

	# 3. SongPlayAlongWidget vocal mode pixel-perfect vertical alignment & trail tracking
	var sp := SongPlayAlongWidget.new()
	add_child(sp)
	sp.set_instrument(MusicTheory.INSTRUMENT_VOICE)
	sp.events = SongbookCatalog.build_playable_events("hot_cross_groove", MusicTheory.INSTRUMENT_VOICE)
	var y_center_low: float = sp._vocal_midi_to_y(60.0, 58.0, 14.0, 22.0, 120.0, 24.0)
	var y_center_high: float = sp._vocal_midi_to_y(70.0, 58.0, 14.0, 22.0, 120.0, 24.0)
	_assert(y_center_high < y_center_low, "SongPlayAlongWidget higher pitch maps higher on screen (smaller Y)")
	sp.feed_live_pitch({"detected": true, "midi_float": 64.0, "full_name": "E4", "cents": 0.0, "rms": 0.15})
	sp.feed_live_pitch({"detected": true, "midi_float": 67.0, "full_name": "G4", "cents": 0.0, "rms": 0.15})
	_assert(sp._pitch_trail.size() == 2 and sp._smooth_voice_midi > 64.5, "SongPlayAlongWidget tracks rising voice pitch dot & trail")
	remove_child(sp)
	sp.free()

	# 4. PopStageScreen & DuetScreen Singing modes include compact VocalPitchLaneWidget (and NO StaffWidget!)
	var saved_inst: String = AppState.get_active_instrument()
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	var pop := PopStageScreen.new()
	add_child(pop)
	pop.refresh()
	_assert(pop._vocal_lane != null and pop._vocal_lane.compact_mode, "PopStageScreen Voice mounts compact VocalPitchLaneWidget")
	_assert(pop._staff == null and pop._meter != null and pop._meter.thin_mode, "PopStageScreen Voice obeys PITCH_BAR_ONLY (no staff + thin meter)")
	remove_child(pop)
	pop.free()

	var duet := DuetScreen.new()
	add_child(duet)
	duet._p1["inst"] = MusicTheory.INSTRUMENT_VOICE
	duet._on_player_config_changed(1)
	_assert(duet._p1.get("vocal_lane") != null and duet._p1.get("staff") == null, "DuetScreen Voice mounts VocalPitchLaneWidget with no staff")
	remove_child(duet)
	duet.free()

	AppState.set_active_instrument(saved_inst)


func _test_local_secrets_config() -> void:
	print("-- Testing .env Secret System (make initenv), Supported Gemini Models & Pure Firebase Auth --")

	# 1. Verify .env.example & secrets.example.json templates exist with Active Gemini + Pure Firebase keys
	_assert(FileAccess.file_exists("res://.env.example"), ".env.example template exists")
	if FileAccess.file_exists("res://.env.example"):
		var env_txt: String = FileAccess.get_file_as_string("res://.env.example")
		_assert(env_txt.contains("GEMINI_API_KEY=") and env_txt.contains("GEMINI_MODEL=gemini-3.8-flash"), ".env.example includes GEMINI_API_KEY & active GEMINI_MODEL")
		_assert(env_txt.contains("FIREBASE_API_KEY=") and env_txt.contains("FIREBASE_PROJECT_ID="), ".env.example includes shared pure Firebase keys")
		_assert(env_txt.contains("FIREBASE_ANDROID_API_KEY=") and env_txt.contains("FIREBASE_WINDOWS_API_KEY=") and env_txt.contains("FIREBASE_LINUX_API_KEY=") and env_txt.contains("FIREBASE_MACOS_API_KEY=") and env_txt.contains("FIREBASE_WEB_API_KEY="), ".env.example includes per-platform Firebase setups for Android, Windows, Linux, macOS & Web")
		_assert(not env_txt.contains("GOOGLE_CLIENT_ID") and not env_txt.contains("GOOGLE_CLIENT_SECRET"), ".env.example requires zero Google Cloud OAuth keys")

	_assert(FileAccess.file_exists("res://secrets.example.json"), "secrets.example.json legacy template exists")
	if FileAccess.file_exists("res://secrets.example.json"):
		var ex_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://secrets.example.json"))
		_assert(typeof(ex_raw) == TYPE_DICTIONARY, "secrets.example.json parses as JSON object")
		if typeof(ex_raw) == TYPE_DICTIONARY:
			var ex: Dictionary = ex_raw as Dictionary
			_assert(ex.has("gemini_api_key") and ex.has("gemini_model"), "secrets.example.json includes gemini_api_key & gemini_model")
			_assert(not LocalSecrets.is_deprecated_gemini_model(str(ex["gemini_model"])), "secrets.example.json uses an active non-deprecated Gemini model")
			_assert(str(ex["gemini_model"]) == LocalSecrets.DEFAULT_GEMINI_MODEL, "secrets.example.json matches LocalSecrets.DEFAULT_GEMINI_MODEL")
			_assert(ex.has("firebase") and typeof(ex["firebase"]) == TYPE_DICTIONARY, "secrets.example.json includes firebase section")
			var fb: Dictionary = ex["firebase"] as Dictionary
			_assert(fb.has("api_key") and fb.has("project_id"), "secrets.example.json firebase section has pure Firebase keys (api_key & project_id)")
			_assert(not fb.has("google_client_id") and not fb.has("google_client_secret"), "secrets.example.json requires zero Google Cloud OAuth client keys")

	# 2. Verify .gitignore ignores .env, .env*.local, and secrets.json (so real keys can never be committed)
	_assert(FileAccess.file_exists("res://.gitignore"), ".gitignore exists")
	if FileAccess.file_exists("res://.gitignore"):
		var gi: String = FileAccess.get_file_as_string("res://.gitignore")
		_assert(gi.contains(".env") and gi.contains(".env.*") and gi.contains("!.env.example") and gi.contains("secrets.json"), ".gitignore excludes .env, per-platform .env.* & secrets.json while tracking .env.example")

	# 3. Verify export_presets.cfg bundles per-platform .env.<platform> & Makefile exposes initenv + win64 targets
	_assert(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg exists")
	if FileAccess.file_exists("res://export_presets.cfg"):
		var ep: String = FileAccess.get_file_as_string("res://export_presets.cfg")
		_assert(ep.contains("include_filter=\".env,.env.windows,secrets.json,assets/audio/samples/manifest.json\""), "Windows preset bundles .env, .env.windows, and audio samples manifest")
		_assert(ep.contains("include_filter=\".env,.env.android,secrets.json,assets/audio/samples/manifest.json\""), "Android preset bundles .env, .env.android, and audio samples manifest")
		_assert(ep.contains("include_filter=\".env,.env.linux,secrets.json,assets/audio/samples/manifest.json\""), "Linux preset bundles .env, .env.linux, and audio samples manifest")
		_assert(ep.contains("include_filter=\".env,.env.macos,secrets.json,assets/audio/samples/manifest.json\""), "macOS preset bundles .env, .env.macos, and audio samples manifest")
		_assert(ep.contains("name=\"Windows Desktop\"") and ep.contains("binary_format/architecture=\"x86_64\"") and ep.contains("binary_format/embed_pck=true"), "export_presets.cfg defines self-contained native Win64 (x86_64) target")
	_assert(FileAccess.file_exists("res://Makefile"), "Makefile exists")
	if FileAccess.file_exists("res://Makefile"):
		var mf: String = FileAccess.get_file_as_string("res://Makefile")
		_assert(mf.contains("initenv:") and mf.contains("cp .env.example .env"), "Makefile exposes make initenv target bootstrapping .env from .env.example")
		_assert(mf.contains("win64:") and mf.contains("--export-release \"Windows Desktop\""), "Makefile exposes turnkey make win64 native Windows x86_64 target")

	# 4. Verify LocalSecrets .env parser (comments, export prefix, quotes, CRLF, deprecated model auto-upgrade)
	var sample_dotenv := "# comment line\r\nexport GEMINI_API_KEY=\"gk-quoted-123\"\r\nGEMINI_MODEL='gemini-2.5-flash' # inline comment\r\nFIREBASE_API_KEY=fb-key-999 # trailing note\r\nFIREBASE_PROJECT_ID=mulingo-family\r\nEMPTY_KEY=\r\n"
	var parsed_env: Dictionary = LocalSecrets.parse_dotenv(sample_dotenv)
	_assert(str(parsed_env.get("GEMINI_API_KEY", "")) == "gk-quoted-123", "LocalSecrets.parse_dotenv parses export + double-quoted values")
	_assert(str(parsed_env.get("GEMINI_MODEL", "")) == "gemini-2.5-flash", "LocalSecrets.parse_dotenv parses single-quoted values with inline comments")
	_assert(str(parsed_env.get("FIREBASE_API_KEY", "")) == "fb-key-999", "LocalSecrets.parse_dotenv strips unquoted inline comments")
	_assert(str(parsed_env.get("FIREBASE_PROJECT_ID", "")) == "mulingo-family", "LocalSecrets.parse_dotenv parses CRLF lines cleanly")
	_assert(not parsed_env.has("EMPTY_KEY"), "LocalSecrets.parse_dotenv skips empty values")
	var merged_env: Dictionary = LocalSecrets.merge_dotenv_text({}, sample_dotenv)
	_assert(str(merged_env["gemini_api_key"]) == "gk-quoted-123", "LocalSecrets.merge_dotenv_text maps GEMINI_API_KEY")
	_assert(str(merged_env["gemini_model"]) == "gemini-3.5-flash-lite", "LocalSecrets.merge_dotenv_text auto-upgrades deprecated GEMINI_MODEL")
	var mfb_env: Dictionary = merged_env["firebase"] as Dictionary
	_assert(str(mfb_env["api_key"]) == "fb-key-999" and str(mfb_env["project_id"]) == "mulingo-family", "LocalSecrets.merge_dotenv_text maps pure Firebase keys")

	# 4b. Verify per-platform Firebase resolution (shared fallback + platform-specific overrides + .env.<platform> scope)
	var multi_plat_dotenv := (
		"FIREBASE_API_KEY=shared-key\n"
		+ "FIREBASE_PROJECT_ID=mulingo-shared\n"
		+ "FIREBASE_ANDROID_API_KEY=android-key-1\n"
		+ "FIREBASE_ANDROID_PROJECT_ID=mulingo-android\n"
		+ "FIREBASE_ANDROID_APP_ID=1:111:android:aaa\n"
		+ "FIREBASE_WINDOWS_API_KEY=win64-key-2\n"
		+ "FIREBASE_MACOS_PROJECT_ID=mulingo-mac\n"
	)
	var multi_cfg: Dictionary = LocalSecrets.merge_dotenv_text({}, multi_plat_dotenv)
	multi_cfg = LocalSecrets.merge_dotenv_text(multi_cfg, "FIREBASE_API_KEY=linux-file-key\nFIREBASE_PROJECT_ID=mulingo-linux\n", "linux")
	var fb_android: Dictionary = LocalSecrets.resolve_firebase_for_platform(multi_cfg, "android")
	var fb_win: Dictionary = LocalSecrets.resolve_firebase_for_platform(multi_cfg, "win64")
	var fb_linux: Dictionary = LocalSecrets.resolve_firebase_for_platform(multi_cfg, "linux")
	var fb_mac: Dictionary = LocalSecrets.resolve_firebase_for_platform(multi_cfg, "macos")
	var fb_web: Dictionary = LocalSecrets.resolve_firebase_for_platform(multi_cfg, "web")
	_assert(str(fb_android["api_key"]) == "android-key-1" and str(fb_android["project_id"]) == "mulingo-android" and str(fb_android["app_id"]) == "1:111:android:aaa", "Android resolves its dedicated Firebase project, API key & App ID")
	_assert(str(fb_win["platform"]) == "windows" and str(fb_win["api_key"]) == "win64-key-2" and str(fb_win["project_id"]) == "mulingo-shared", "Windows overrides API key while cleanly inheriting shared project_id")
	_assert(str(fb_linux["api_key"]) == "linux-file-key" and str(fb_linux["project_id"]) == "mulingo-linux", "Platform-scoped .env.linux overrides Linux Firebase config without affecting other platforms")
	_assert(str(fb_mac["api_key"]) == "shared-key" and str(fb_mac["project_id"]) == "mulingo-mac", "macOS overrides project_id while inheriting shared API key")
	_assert(str(fb_web["api_key"]) == "shared-key" and str(fb_web["project_id"]) == "mulingo-shared" and not bool(fb_web["has_platform_override"]), "Web falls back cleanly to shared Firebase defaults when no web override is set")

	# 5. Verify LocalSecrets active Gemini model defaults & automatic upgrade of deprecated models
	_assert(LocalSecrets.DEFAULT_GEMINI_MODEL == "gemini-3.8-flash", "Default Gemini model is active stable gemini-3.8-flash")
	_assert(not LocalSecrets.is_deprecated_gemini_model("gemini-3.8-flash"), "gemini-3.8-flash is active & supported")
	_assert(not LocalSecrets.is_deprecated_gemini_model("gemini-3.5-flash-lite"), "gemini-3.5-flash-lite is active & supported")
	_assert(LocalSecrets.is_deprecated_gemini_model("gemini-2.5-flash"), "gemini-2.5-flash is flagged as deprecated")
	_assert(LocalSecrets.is_deprecated_gemini_model("gemini-2.5-pro"), "gemini-2.5-pro is flagged as deprecated")
	_assert(LocalSecrets.is_deprecated_gemini_model("gemini-2.0-flash"), "gemini-2.0-flash is flagged as deprecated")
	_assert(LocalSecrets.normalize_gemini_model("gemini-2.5-flash") == "gemini-3.5-flash-lite", "Deprecated gemini-2.5-flash auto-upgrades to gemini-3.5-flash-lite")
	_assert(LocalSecrets.normalize_gemini_model("gemini-2.5-pro") == "gemini-3.8-flash", "Deprecated gemini-2.5-pro auto-upgrades to gemini-3.8-flash")

	# 6. Verify LocalSecrets merge & pure Firebase config
	var merged: Dictionary = LocalSecrets.merge_secrets_dict({}, {
		"gemini_api_key": "test-gemini-key",
		"gemini_model": "gemini-3.5-flash-lite",
		"firebase": {
			"api_key": "test-fb-key",
			"project_id": "mulingo-test",
		},
	})
	_assert(str(merged["gemini_api_key"]) == "test-gemini-key", "LocalSecrets merges gemini_api_key")
	_assert(str(merged["gemini_model"]) == "gemini-3.5-flash-lite", "LocalSecrets merges active gemini_model")
	var mfb: Dictionary = merged["firebase"] as Dictionary
	_assert(str(mfb["api_key"]) == "test-fb-key" and str(mfb["project_id"]) == "mulingo-test", "LocalSecrets merges pure firebase fields")
	var merged_dep: Dictionary = LocalSecrets.merge_secrets_dict({}, {"gemini_model": "gemini-2.5-flash"})
	_assert(str(merged_dep["gemini_model"]) == "gemini-3.5-flash-lite", "LocalSecrets upgrades deprecated gemini_model on merge")

	# 7. Verify pure Firebase Google Sign-In ONLY helpers (zero Email/Password & zero Google Cloud OAuth clients!)
	LocalSecrets.clear_cache()
	_assert(not LocalSecrets.get_gemini_model(true).is_empty(), "LocalSecrets returns default gemini_model")
	CloudSync.load_config()
	_assert(CloudSync.CONFIG_RES_PATH == "res://.env", "CloudSync points to unified res://.env")
	var create_uri_pay: Dictionary = CloudSync.build_create_auth_uri_payload("http://localhost:54321/callback")
	_assert(str(create_uri_pay.get("providerId", "")) == "google.com" and str(create_uri_pay.get("authFlowType", "")) == "CODE_FLOW" and str(create_uri_pay.get("continueUri", "")) == "http://localhost:54321/callback", "CloudSync builds pure Firebase createAuthUri Google Sign-In payload")
	var idp_pay: Dictionary = CloudSync.build_sign_in_with_idp_payload("http://localhost:54321/callback?code=abc", "sess_123")
	_assert(str(idp_pay.get("requestUri", "")) == "http://localhost:54321/callback?code=abc" and str(idp_pay.get("sessionId", "")) == "sess_123" and bool(idp_pay.get("returnSecureToken", false)), "CloudSync builds pure Firebase signInWithIdp session exchange payload")
	var id_tok_pay: Dictionary = CloudSync.build_google_id_token_payload("tok_xyz")
	_assert(str(id_tok_pay.get("postBody", "")).contains("providerId=google.com") and bool(id_tok_pay.get("returnSecureToken", false)), "CloudSync builds pure Firebase Google ID token exchange payload")
	_assert(CloudSync.format_firebase_auth_error("CONFIGURATION_NOT_FOUND").contains("Get started"), "CloudSync formats Firebase CONFIGURATION_NOT_FOUND error clearly")
	_assert(CloudSync.format_firebase_auth_error("WEB_CLIENT_IS_DISABLED").contains("Google"), "CloudSync formats Firebase Google disabled error clearly")
	_assert(CloudSync.format_firebase_auth_error("UNAUTHORIZED_DOMAIN").contains("localhost"), "CloudSync formats Firebase UNAUTHORIZED_DOMAIN error clearly")
	_assert(CloudSync.normalize_auth_domain("", "mulingo-demo") == "mulingo-demo.firebaseapp.com", "CloudSync defaults authDomain to <project_id>.firebaseapp.com")
	_assert(CloudSync.normalize_auth_domain("https://custom.auth.example/path", "mulingo-demo") == "custom.auth.example", "CloudSync strips scheme/path from custom authDomain")
	var bridge_html: String = CloudSync.build_local_firebase_login_html("AIzaTestKey", "mulingo-demo", "", "nonce_12345")
	_assert(bridge_html.contains("firebase-auth-compat.js") and bridge_html.contains("GoogleAuthProvider") and bridge_html.contains("signInWithPopup") and bridge_html.contains("mulingo-demo.firebaseapp.com"), "CloudSync builds local Firebase Web SDK Google Sign-In bridge HTML")
	_assert(bridge_html.contains("startAutoClose") and bridge_html.contains("var secs = 5;") and bridge_html.contains("window.close()"), "CloudSync sign-in page auto-closes after 5-second countdown")
	_assert(CloudSync.validate_bridge_payload({"state": "wrong", "idToken": "tok", "localId": "uid1"}, "nonce_12345").is_empty(), "CloudSync rejects bridge callback with mismatched CSRF state")
	var ok_bridge: Dictionary = CloudSync.validate_bridge_payload({"state": "nonce_12345", "idToken": "tok_abc", "refreshToken": "ref_xyz", "localId": "uid_1", "email": "learner@example.com"}, "nonce_12345")
	_assert(str(ok_bridge.get("idToken", "")) == "tok_abc" and str(ok_bridge.get("refreshToken", "")) == "ref_xyz" and str(ok_bridge.get("localId", "")) == "uid_1", "CloudSync accepts valid bridge callback payload")
	_assert(str(ProjectSettings.get_setting("application/config/icon", "")) == "res://assets/icons/mulingo_icon.png", "Project config/icon points to storybook Pip app icon")
	for icon_path in [
		"res://assets/icons/mulingo_icon.png",
		"res://assets/icons/mulingo_icon.ico",
		"res://assets/icons/android_icon_192.png",
		"res://assets/icons/android_adaptive_fg_432.png",
		"res://assets/icons/android_adaptive_bg_432.png",
	]:
		_assert(FileAccess.file_exists(icon_path), "App icon asset exists: %s" % icon_path)
	var cs_src: String = FileAccess.get_file_as_string("res://scripts/autoload/cloud_sync.gd")
	_assert(not cs_src.contains("accounts.google.com") and not cs_src.contains("oauth2.googleapis.com") and not cs_src.contains("google_client_id"), "CloudSync uses 100% pure Firebase Auth with zero Google Cloud OAuth endpoints/keys")
	_assert(not cs_src.contains("signInWithPassword") and not cs_src.contains("sendOobCode") and not cs_src.contains("signInWithEmailLink") and not cs_src.contains("accounts:signUp"), "CloudSync enforces Google Sign-In ONLY with zero email/password or anonymous endpoints")

	# 8. Verify ProfileScreen exposes Google Sign-In ONLY (zero email/password inputs!)
	var prof := ProfileScreen.new()
	add_child(prof)
	_assert(prof._cloud_signin_btn != null and prof._cloud_signin_btn.text == "Sign in with Google", "ProfileScreen exposes Google Sign-In button")
	_assert(prof._cloud_sync_btn != null and prof._cloud_signout_btn != null and prof._cloud_callback_row != null, "ProfileScreen includes Sync, Sign Out & optional fallback callback row")
	prof.refresh()
	_assert(prof._cloud_signin_btn.visible and not prof._cloud_callback_row.visible and not prof._cloud_cancel_btn.visible, "ProfileScreen shows clean Google Sign-In button when signed out")
	var prof_src: String = FileAccess.get_file_as_string("res://scripts/screens/profile_screen.gd")
	_assert(not prof_src.contains("sign_in_with_email") and not prof_src.contains("send_password_reset"), "ProfileScreen has zero email/password UI")
	remove_child(prof)
	prof.free()


class _TestSaxophoneModule extends InstrumentModule:
	func get_id() -> String:
		return "saxophone"

	func get_display_name() -> String:
		return "Alto Sax"

	func get_tagline() -> String:
		return "Smooth jazz melodies, blues licks & breath control"

	func get_color() -> Color:
		return Color("#C68B2C")

	func get_accent_color() -> Color:
		return Color("#8C5E14")

	func get_category() -> String:
		return "wind"

	func get_notation_mode() -> String:
		return MusicTheory.NOTATION_STAFF_ONLY

	func get_default_clef() -> String:
		return "treble"

	func uses_mic_by_default() -> bool:
		return true

	func get_duet_range() -> Vector2i:
		return Vector2i(58, 82)

	func get_sprint_range() -> Vector2i:
		return Vector2i(58, 82)


func _test_modular_instrument_plugins_and_firebase_v2() -> void:
	print("-- Testing Modular Instrument Plugin System (10th Instrument) & Firebase v2 Schema --")

	# 1. All 9 built-in modules registered cleanly in canonical order
	var ids: Array[String] = InstrumentRegistry.get_all_ids()
	_assert(ids.size() == 9, "InstrumentRegistry registers all 9 built-in modules")
	for iid in MusicTheory.INSTRUMENT_ORDER:
		var mod: InstrumentModule = InstrumentRegistry.get_module_or_null(str(iid))
		_assert(mod != null and mod.get_id() == str(iid), "Built-in module '%s' resolves from registry" % str(iid))
		_assert(InstrumentRegistry.get_module_by_timbre(mod.get_timbre()) == mod, "Timbre '%s' resolves to '%s' module" % [mod.get_timbre(), str(iid)])

	# 2. Register a brand-new 10th custom instrument module at runtime!
	var sax := _TestSaxophoneModule.new()
	InstrumentRegistry.register_module(sax)
	_assert(InstrumentRegistry.get_all_ids().size() == 10 and InstrumentRegistry.has_module("saxophone"), "Dynamic 10th module 'saxophone' registers cleanly")
	_assert(MusicTheory.get_instrument_order().has("saxophone"), "MusicTheory.get_instrument_order() exposes dynamic module")
	_assert(MusicTheory.get_notation_mode("saxophone") == MusicTheory.NOTATION_STAFF_ONLY, "Dynamic module notation mode delegates through MusicTheory")
	_assert(InstrumentRegistry.get_module_by_timbre("saxophone") == sax, "AudioEngine timbre lookup finds dynamic module")

	# Verify DSP audio synthesis, AcousticCoach, Curriculum, ExerciseGenerator, Songbook, Duet
	var v_dict := {"freq": 440.0, "phase": 0.0}
	var rng := RandomNumberGenerator.new()
	sax.init_voice(v_dict, 440.0, 22050.0, rng)
	var smp: float = sax.sample_voice(v_dict, 0.05, 0.5, 1.0 / 22050.0, rng)
	_assert(not is_nan(smp) and absf(smp) <= 1.5, "Dynamic module synthesizes valid PCM audio sample")

	var ac_res := AcousticCoach.evaluate_technique("saxophone", 69, {"detected": true, "midi_float": 69.0, "rms": 0.14, "confidence": 0.96, "acoustic": {"valid": true, "rms": 0.14, "clip_ratio": 0.0, "noise_ratio": 1.0, "aperiodicity": 0.04, "harmonic_brightness": 0.4}})
	_assert(str(ac_res.get("issue", "")) == "good", "AcousticCoach evaluates dynamic module cleanly")

	var sax_units := Curriculum.get_units_for_instrument("saxophone")
	_assert(sax_units.size() >= 6 and str(sax_units[1]["id"]) == "unit_saxophone", "Curriculum builds Spotlight Unit automatically for dynamic module")
	var sax_oct := ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("basics_first_octave", "saxophone"), "saxophone", "soprano")
	var sax_mel := ExerciseGenerator.generate_for_lesson(Curriculum.find_lesson("basics_simple_melodies", "saxophone"), "saxophone", "soprano")
	_assert(sax_oct.size() == 4 and sax_mel.size() == 4, "First Octave & Simple Melodies work automatically for dynamic 10th module")
	var sax_sprint := ExerciseGenerator.generate_sight_reading_sprint("saxophone", [], 8)
	_assert(sax_sprint.size() == 8 and int(sax_sprint[0]["target_midi"]) >= 58, "Sight-Reading Sprint generates cards in dynamic module range")
	var sax_song := SongbookCatalog.build_playable_events("hot_cross_groove", "saxophone")
	_assert(not sax_song.is_empty(), "SongbookCatalog builds playable events for dynamic module")
	var sax_duet := DuetCatalog.build_part_events("koriko_waltz", 1, "easy", "saxophone")
	_assert(not sax_duet.is_empty(), "DuetCatalog builds duet parts for dynamic module")

	# Verify UI screens accept dynamic 10th module without crashes or 3-tier violations
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted := AudioEngine.is_muted()
	AudioEngine.set_muted(true)
	AppState.set_active_instrument("saxophone")
	_assert(AppState.get_active_instrument() == "saxophone", "AppState accepts dynamic registered instrument")

	var studio := PracticeStudioScreen.new()
	add_child(studio)
	studio.select_studio_tab("saxophone")
	_assert(studio._active_tab == "saxophone", "PracticeStudioScreen dynamically builds tab for 10th module")
	remove_child(studio)
	studio.free()

	var sb := SongbookScreen.new()
	add_child(sb)
	sb.refresh()
	_assert(sb._meter == null, "SongbookScreen obeys STAFF_ONLY (no pitch bar) for dynamic wind module")
	remove_child(sb)
	sb.free()

	var pop := PopStageScreen.new()
	add_child(pop)
	pop.refresh()
	_assert(pop._staff != null and pop._meter == null, "PopStageScreen builds staff-only stage for dynamic wind module")
	remove_child(pop)
	pop.free()

	var srs := SightReadingSprintScreen.new()
	add_child(srs)
	srs.refresh()
	_assert(srs._staff != null and srs._pitch_meter == null, "SightReadingSprintScreen obeys STAFF_ONLY for dynamic module")
	remove_child(srs)
	srs.free()

	# 3. Modular AppState v2 & Firebase Firestore v2 Schema (per-instrument progress, settings, badges & forward-compat merge!)
	_assert(AppState.SAVE_VERSION == 2, "AppState uses modular SAVE_VERSION 2")
	_assert(AppState.get_badge_catalog().has("saxophone_explorer"), "AppState.get_badge_catalog() dynamically exposes custom module badge")
	AppState.set_instrument_setting("saxophone", "transposition", "Eb")
	_assert(str(AppState.get_instrument_setting("saxophone", "transposition", "C")) == "Eb", "AppState stores arbitrary per-instrument custom_settings")
	AppState.record_note_attempt(69, true, "saxophone")
	var outcome := AppState.record_session_complete("saxophone_core_notes", false, 0.96, 40, 15, "saxophone")
	var sax_prog := AppState.get_instrument_progress("saxophone")
	_assert(int(sax_prog.get("xp", 0)) >= 40 and int(sax_prog.get("sessions", 0)) >= 1, "AppState tracks per-instrument XP & sessions dynamically")
	_assert((outcome.get("new_badges", []) as Array).has("saxophone_explorer"), "Completing dynamic module lesson unlocks module badge")

	# Firestore v2 REST document build & parse roundtrip
	var fs_doc := CloudSync.build_firestore_document(AppState.data)
	var fields: Dictionary = fs_doc.get("fields", {})
	_assert(int(fields.get("schema_version", {}).get("integerValue", "0")) == 2, "Firestore doc writes schema_version = 2")
	_assert(fields.has("registered_instruments") and fields.has("instrument_summaries"), "Firestore doc writes registered_instruments & instrument_summaries")
	var summaries_fields: Dictionary = fields.get("instrument_summaries", {}).get("mapValue", {}).get("fields", {})
	_assert(summaries_fields.has("saxophone"), "Firestore instrument_summaries dynamically indexes custom 'saxophone' module")
	var parsed_back := CloudSync.parse_firestore_document(fs_doc)
	_assert(not parsed_back.is_empty() and int(parsed_back.get("version", 0)) == 2, "CloudSync.parse_firestore_document roundtrips v2 payload")

	# Forward-compatible merge: device without "erhu" module preserves remote "erhu" instrument_progress untouched!
	var local_save: Dictionary = AppState.data.duplicate(true)
	var remote_save: Dictionary = AppState.data.duplicate(true)
	var remote_p: Dictionary = (remote_save["profiles"] as Array)[0]
	var remote_ip: Dictionary = remote_p.get("instrument_progress", {})
	remote_ip["erhu"] = {
		"xp": 120,
		"sessions": 4,
		"last_played_date": "2026-12-29",
		"completed_lessons": {"erhu_bow_1": {"stars": 3, "best_accuracy": 0.98, "completions": 2}},
		"note_mastery": {"62": {"hits": 9, "misses": 1}},
		"custom_settings": {"tuning": "D-A"},
	}
	remote_p["instrument_progress"] = remote_ip
	var merged := CloudSync.merge_save_data(local_save, remote_save)
	var merged_p: Dictionary = (merged["profiles"] as Array)[0]
	var merged_ip: Dictionary = merged_p.get("instrument_progress", {})
	_assert(merged_ip.has("erhu") and int((merged_ip["erhu"] as Dictionary).get("xp", 0)) == 120, "CloudSync merge preserves unknown/future 'erhu' instrument_progress")
	_assert(str(((merged_ip["erhu"] as Dictionary).get("custom_settings", {}) as Dictionary).get("tuning", "")) == "D-A", "CloudSync merge preserves future instrument custom_settings")
	_assert(merged_ip.has("saxophone"), "CloudSync merge preserves local dynamic 'saxophone' instrument_progress")

	# Cleanup dynamic test module & restore state
	InstrumentRegistry.unregister_module("saxophone")
	_assert(InstrumentRegistry.get_all_ids().size() == 9 and not InstrumentRegistry.has_module("saxophone"), "Dynamic module unregisters cleanly")
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()


func _test_melody_transcriber_and_record_tab() -> void:
	print("-- Testing Offline MelodyTranscriber (Record Melody -> Sheet Music) & 3-Tab Import Dialog --")

	# 1. Sample hummed melody transcription (hysteresis, repeated-note RMS split, rest detection, key + chord harmonization)
	var sample_frames: Array[Dictionary] = MelodyTranscriber.build_sample_recording_frames(96.0)
	_assert(sample_frames.size() >= 60, "build_sample_recording_frames produces rich 20Hz pitch trace")
	var res: Dictionary = MelodyTranscriber.transcribe_frames(sample_frames, 96.0, "4/4", "Morning Hum", 0.5)
	_assert(bool(res.get("ok", false)), "MelodyTranscriber transcribes sample hummed melody cleanly")
	_assert(int(res.get("note_count", 0)) >= 8, "Transcribed melody yields >= 8 musical notes")
	var song: Dictionary = res.get("song", {})
	_assert(str(song.get("title", "")) == "Morning Hum", "Transcribed song preserves title")
	_assert(str(song.get("region", "")) == "imported" and str(song.get("source_type", "")) == "recorded", "Transcribed song tagged as imported recorded melody")
	_assert(not str(song.get("key_signature", "")).is_empty(), "MelodyTranscriber auto-detects key signature")
	var notes: Array = song.get("notes", [])
	var has_chord := false
	for raw_n in notes:
		if not str((raw_n as Dictionary).get("chord", "")).is_empty():
			has_chord = true
			break
	_assert(has_chord, "MelodyTranscriber auto-harmonizes melody with diatonic chords")

	# 2. Octave transposition helper preserves rests & shifts pitched notes
	var shifted: Dictionary = MelodyTranscriber.transpose_song_octaves(song, -1)
	var orig_first_m: int = int((notes[0] as Dictionary).get("midi", 67))
	var shift_first_m: int = int(((shifted["notes"] as Array)[0] as Dictionary).get("midi", 67))
	_assert(shift_first_m == clampi(orig_first_m - 12, 36, 86), "transpose_song_octaves shifts pitched notes cleanly by -12")

	# 3. SheetMusicImportDialog 3-tab UI ("photo" | "file" | "record") + Try Sample Hum preview
	var dlg := SheetMusicImportDialog.new()
	add_child(dlg)
	dlg.open_dialog("record")
	_assert(dlg.visible, "SheetMusicImportDialog opens directly on 'record' tab")
	dlg.select_import_tab("record")
	dlg.load_sample_hum()
	_assert(not dlg._recorded_song.is_empty(), "Try Sample Hum generates playable SheetPageWidget preview song")
	dlg._close_dialog()
	_assert(not dlg.visible and not MicPitchEngine.is_listening(), "Closing dialog stops microphone cleanly")
	remove_child(dlg)
	dlg.free()


func _test_sight_read_instrument_underneath() -> void:
	print("-- Testing Interactive Instrument Underneath in Sight-Reading Sprint (All 9 Instruments) --")
	# 1. Interactive Dizi holes & breath register
	var dizi_w := WindFingeringWidget.new()
	dizi_w.set_instrument(MusicTheory.INSTRUMENT_DIZI)
	dizi_w.interactive_mode = true
	dizi_w.show_fingering = false
	dizi_w.set_target_note(74, true) # D5 -> [2, 2, 2, 0, 0, 0], Gentle
	_assert(not dizi_w.matches_target_fingering(), "Empty Dizi holes should not match D5")
	dizi_w.toggle_dizi_hole(0)
	dizi_w.toggle_dizi_hole(1)
	dizi_w.toggle_dizi_hole(2)
	_assert(dizi_w.matches_target_fingering(), "Covering top 3 Dizi holes with Gentle breath matches D5")
	dizi_w.set_user_overblow(true)
	var ob_eval: Dictionary = dizi_w.evaluate_user_fingering()
	_assert(bool(ob_eval["holes_match"]) and not bool(ob_eval["register_match"]), "Wrong breath register reports holes_match=true, register_match=false")
	dizi_w.set_target_note(81, true) # A5 -> all 6 holes closed + Overblow!
	for i in range(6):
		dizi_w.toggle_dizi_hole(i)
	dizi_w.set_user_overblow(true)
	_assert(dizi_w.matches_target_fingering(), "Covering all 6 Dizi holes + Overblow matches A5")
	dizi_w.free()

	# 2. Interactive Concert Flute silver keys
	var flute_w := WindFingeringWidget.new()
	flute_w.set_instrument(MusicTheory.INSTRUMENT_FLUTE)
	flute_w.interactive_mode = true
	flute_w.show_fingering = false
	flute_w.set_target_note(71, true) # B4 -> thumb + L1 + pinky
	_assert(not flute_w.matches_target_fingering(), "Empty Flute keys should not match B4")
	flute_w.toggle_flute_key("thumb")
	flute_w.toggle_flute_key("left", 0)
	flute_w.toggle_flute_key("pinky")
	_assert(flute_w.matches_target_fingering(), "Pressing T + L1 + Eb on Flute matches B4")
	flute_w.free()

	# 3. SightReadingSprintScreen instrument toggle across all 9 instruments
	var prev_inst: String = AppState.get_active_instrument()
	var sprint := SightReadingSprintScreen.new()
	add_child(sprint)

	var expected_types := {
		MusicTheory.INSTRUMENT_PIANO: "PianoWidget",
		MusicTheory.INSTRUMENT_GUITAR: "GuitarFretboardWidget",
		MusicTheory.INSTRUMENT_UKULELE: "UkuleleFretboardWidget",
		MusicTheory.INSTRUMENT_VIOLIN: "BowedStringWidget",
		MusicTheory.INSTRUMENT_CELLO: "BowedStringWidget",
		MusicTheory.INSTRUMENT_FLUTE: "WindFingeringWidget",
		MusicTheory.INSTRUMENT_DIZI: "WindFingeringWidget",
		MusicTheory.INSTRUMENT_TRUMPET: "TrumpetValveWidget",
	}
	for raw_inst in expected_types.keys():
		var inst_id: String = str(raw_inst)
		AppState.set_active_instrument(inst_id)
		sprint.refresh()
		sprint.set_use_instrument_input(true)
		_assert(sprint.is_using_instrument_input(), "%s supports Instrument Underneath in Sight-Read" % inst_id)
		var w := sprint.get_active_instrument_widget()
		_assert(w != null, "%s mounts an interactive widget underneath the staff" % inst_id)
		if inst_id == MusicTheory.INSTRUMENT_VIOLIN or inst_id == MusicTheory.INSTRUMENT_CELLO:
			_assert(w is BowedStringWidget and (w as BowedStringWidget).sight_read_mode, "%s fingerboard enables sight_read_mode (no target spoiler)" % inst_id)
		elif inst_id == MusicTheory.INSTRUMENT_DIZI or inst_id == MusicTheory.INSTRUMENT_FLUTE:
			_assert(w is WindFingeringWidget and (w as WindFingeringWidget).interactive_mode and not (w as WindFingeringWidget).show_fingering, "%s enables interactive hole/key clicking without spoiler" % inst_id)
		elif inst_id == MusicTheory.INSTRUMENT_TRUMPET:
			_assert(w is TrumpetValveWidget and (w as TrumpetValveWidget).mode == "interactive" and (w as TrumpetValveWidget).hide_target_name, "Trumpet enables interactive valves without note-name spoiler")

	# End-to-end Dizi sight-reading answer via clicking holes + blow_and_check!
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_DIZI)
	sprint.refresh()
	sprint.set_use_instrument_input(true)
	sprint.start_sprint("weak")
	var dw := sprint.get_active_instrument_widget() as WindFingeringWidget
	_assert(dw != null, "Dizi WindFingeringWidget active in Sight-Read Sprint")
	var target_info: Dictionary = MusicTheory.dizi_fingering(dw.target_midi)
	var tholes: Array = target_info["holes"]
	for i in range(6):
		var st: int = int(tholes[i])
		if st == 2:
			dw.toggle_dizi_hole(i, false)
		elif st == 1:
			dw.toggle_dizi_hole(i, true)
	dw.set_user_overblow(bool(target_info["overblow"]))
	var before_score: int = sprint.get_score()
	dw.blow_and_check()
	_assert(sprint.get_score() == before_score + 1, "Clicking the matching Dizi holes & blowing scores a point in Sight-Reading Sprint")
	sprint.stop_sprint()

	# Voice stays strictly on 3-Tier Pitch Bar (no staff instrument toggle)
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	sprint.refresh()
	sprint.set_use_instrument_input(true)
	_assert(not sprint.is_using_instrument_input(), "Voice keeps Pitch Bar + Note Pad (respects 3-Tier Notation Policy)")

	remove_child(sprint)
	sprint.free()
	AppState.set_active_instrument(prev_inst)

	# 4. Verify Native Android Auth LocalSecrets & CloudSync REST ID-token exchange payload
	var merged_wcid: Dictionary = LocalSecrets.merge_dotenv_text({}, "FIREBASE_API_KEY=AIzaTestKey\nFIREBASE_PROJECT_ID=demo-proj\nFIREBASE_GOOGLE_WEB_CLIENT_ID=12345-abc.apps.googleusercontent.com\n")
	var resolved_and: Dictionary = LocalSecrets.resolve_firebase_for_platform(merged_wcid, "android")
	_assert(str(resolved_and.get("google_web_client_id", "")) == "12345-abc.apps.googleusercontent.com", "LocalSecrets resolves FIREBASE_GOOGLE_WEB_CLIENT_ID for Android")
	var id_tok_payload: Dictionary = CloudSync.build_google_id_token_payload("eyJhbGciOiJSUzI1NiJ9.demo")
	_assert(str(id_tok_payload.get("postBody", "")).contains("id_token=eyJhbGciOiJSUzI1NiJ9.demo") and str(id_tok_payload.get("postBody", "")).contains("providerId=google.com"), "CloudSync builds valid Firebase signInWithIdp Google ID token payload")
	_assert(CloudSync.get_status().has("native_android_auth"), "CloudSync status reports native_android_auth availability")


func _test_audio_multisamples_and_low_processor() -> void:
	print("-- Testing Low-Processor Mode, Multisampled OGG Audio Bank & Idle Mascot Throttle --")
	# 1. project.godot enables low_processor_mode for battery savings on tablets/phones
	var pg: String = FileAccess.get_file_as_string("res://project.godot")
	_assert(pg.contains("run/low_processor_mode=true"), "project.godot enables run/low_processor_mode=true")
	_assert(FileAccess.file_exists("res://assets/audio/samples/manifest.json"), "Multisample manifest.json exists")

	# 2. All 9 built-in instruments load native OGG multisamples via AudioEngine
	_assert(AudioEngine.get_loaded_sample_count() >= 36, "AudioEngine loads all 36 MIT-licensed OGG multisamples")
	for timbre in ["piano", "guitar", "ukulele", "violin", "cello", "flute", "dizi", "trumpet", "voice"]:
		_assert(AudioEngine.uses_sampled_audio(timbre), "AudioEngine uses native OGG multisamples for %s" % timbre)

	# 3. Sample voice playback, stop_all() cleanup, and seamless procedural fallback for 10th custom timbre
	AudioEngine.stop_all()
	_assert(AudioEngine.get_active_voice_count() == 0, "AudioEngine starts with 0 active voices after stop_all()")
	AudioEngine.play_note(60, 0.35, "piano", 0.8)
	_assert(AudioEngine.get_active_voice_count() >= 1, "Playing sampled piano note activates native sample voice")
	AudioEngine.play_note(64, 0.25, "unregistered_custom_erhu", 0.7)
	_assert(not AudioEngine.uses_sampled_audio("unregistered_custom_erhu"), "Custom timbre without OGG samples uses procedural fallback")
	AudioEngine.stop_all()
	_assert(AudioEngine.get_active_voice_count() == 0, "stop_all() releases both sample and procedural voices cleanly")

	# 4. MascotWidget sleeps completely when idle or hidden (true 0% idle GPU!) and wakes on active moods/taps
	var mascot := MascotWidget.new()
	add_child(mascot)
	_assert(not mascot.is_processing(), "Idle MascotWidget disables _process completely (0% idle GPU)")
	mascot.set_mood("excited")
	_assert(mascot.is_processing(), "Excited MascotWidget wakes _process for smooth celebration animation")
	mascot.visible = false
	_assert(not mascot.is_processing(), "Hidden MascotWidget disables _process completely")
	mascot.visible = true
	_assert(mascot.is_processing(), "Visible excited MascotWidget re-enables _process cleanly")
	mascot.set_mood("idle")
	_assert(not mascot.is_processing(), "Returning MascotWidget to idle puts _process back to sleep")
	remove_child(mascot)
	mascot.free()

	# 5. Early-Exit 2x-Decimated YIN accuracy + speed & MicPitchEngine background worker Thread + idle sleep
	var sr := 44100.0
	var test_buf := PackedFloat32Array()
	test_buf.resize(2048)
	for i in range(2048):
		var t := float(i) / sr
		test_buf[i] = 0.55 * sin(TAU * 329.6276 * t) + 0.24 * sin(TAU * 659.2552 * t + 0.3) + 0.11 * sin(TAU * 988.8828 * t)
	var t_yin0 := Time.get_ticks_usec()
	var yin_e4: Dictionary = YinDetector.detect(test_buf, sr)
	var yin_e4_ms: float = float(Time.get_ticks_usec() - t_yin0) / 1000.0
	_assert(bool(yin_e4["detected"]) and absf(float(yin_e4["frequency"]) - 329.6276) < 2.0, "Early-exit 2x YIN detects Singing E4 accurately (got %.2f Hz)" % float(yin_e4["frequency"]))
	_assert(yin_e4_ms < 25.0, "Early-exit 2x YIN runs rapidly in pure GDScript (%.2f ms < 25 ms)" % yin_e4_ms)

	# Cello C2 low-frequency accuracy (65.41 Hz)
	var cello_buf := PackedFloat32Array()
	cello_buf.resize(2048)
	for i in range(2048):
		var t := float(i) / sr
		cello_buf[i] = 0.65 * sin(TAU * 65.4064 * t) + 0.25 * sin(TAU * 130.8128 * t)
	var yin_c2: Dictionary = YinDetector.detect(cello_buf, sr, 60.0, 1100.0)
	_assert(bool(yin_c2["detected"]) and absf(float(yin_c2["frequency"]) - 65.4064) < 1.5, "Early-exit 2x YIN detects low Cello C2 accurately (got %.2f Hz)" % float(yin_c2["frequency"]))

	# MicPitchEngine idle sleep + background worker Thread lifecycle + synchronous analyzer
	MicPitchEngine.stop_listening()
	_assert(not MicPitchEngine.is_processing() and not MicPitchEngine.is_worker_running(), "MicPitchEngine sleeps _process and worker thread when idle")
	var sync_info: Dictionary = MicPitchEngine.analyze_buffer_sync(test_buf, sr)
	_assert(bool(sync_info["detected"]) and str(sync_info["full_name"]) == "E4", "MicPitchEngine.analyze_buffer_sync detects E4 with acoustic features")
	MicPitchEngine.start_listening()
	_assert(MicPitchEngine.is_processing() and MicPitchEngine.is_worker_running(), "MicPitchEngine activates background DSP worker thread when listening")
	MicPitchEngine.stop_listening()
	_assert(not MicPitchEngine.is_processing() and not MicPitchEngine.is_worker_running(), "MicPitchEngine joins worker thread and sleeps cleanly on stop_listening()")

	# Asset diet verification (Lossy WebP mascot import + duplicate icon exclusion)
	var pip_imp: String = FileAccess.get_file_as_string("res://assets/mascot/pip_idle.png.import")
	_assert(pip_imp.contains("compress/mode=1"), "Mascot sprites use compact Lossy WebP import compression (compress/mode=1)")
	var ep_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert(ep_txt.contains("assets/icons/android_*"), "export_presets.cfg excludes duplicate build-time launcher icons from runtime .pck")


func _test_flagship_singing_course() -> void:
	print("-- Testing Flagship Singing Course (6-Unit Path, Vocal Sirens, 8 Karaoke Songs & Range Detector) --")
	# 1. Expanded 8-song KARAOKE_SONGS catalog & vocal range auto-detector
	_assert(MusicTheory.KARAOKE_SONGS.size() >= 8, "KARAOKE_SONGS expanded to 8+ built-in vocal songs")
	var k_ids: Array[String] = []
	for raw_k in MusicTheory.KARAOKE_SONGS:
		k_ids.append(str((raw_k as Dictionary).get("id", "")))
	for req_id in ["twinkle", "ode_to_joy", "amazing_grace", "happy_celebration", "sakura_vocal", "starlight_chorus"]:
		_assert(k_ids.has(req_id), "KARAOKE_SONGS includes '%s'" % req_id)
	_assert(MusicTheory.detect_vocal_range_for_midi(48.0) == "low", "detect_vocal_range_for_midi(C3=48) -> low")
	_assert(MusicTheory.detect_vocal_range_for_midi(57.0) == "alto", "detect_vocal_range_for_midi(A3=57) -> alto")
	_assert(MusicTheory.detect_vocal_range_for_midi(65.0) == "soprano", "detect_vocal_range_for_midi(F4=65) -> soprano")

	# 2. Dedicated vocal-first 6-unit Singing Curriculum (zero Guitar Capo / strumming clutter)
	var v_units: Array[Dictionary] = Curriculum.get_units_for_instrument(MusicTheory.INSTRUMENT_VOICE)
	_assert(v_units.size() == 6, "Singing course provides a dedicated 6-unit vocal-first path")
	var v_lesson_ids: Array[String] = []
	var has_karaoke_milestone: bool = false
	var has_capo_or_strum: bool = false
	for u in v_units:
		if u.has("song_milestone") and typeof(u["song_milestone"]) == TYPE_DICTIONARY:
			var sm: Dictionary = u["song_milestone"] as Dictionary
			if str(sm.get("mode", "")) == "karaoke":
				has_karaoke_milestone = true
		for raw_l in (u.get("lessons", []) as Array):
			var ld: Dictionary = raw_l as Dictionary
			var lid: String = str(ld.get("id", ""))
			v_lesson_ids.append(lid)
			if lid.contains("capo") or lid.contains("strum") or lid.contains("guitar"):
				has_capo_or_strum = true
	for req_l in ["sing_sirens", "sing_agility_runs", "sing_pop_hooks", "sing_rhythm_phrasing", "sing_register_bridge"]:
		_assert(v_lesson_ids.has(req_l), "Singing curriculum includes flagship lesson '%s'" % req_l)
	_assert(has_karaoke_milestone, "Singing curriculum includes Karaoke song milestones")
	_assert(not has_capo_or_strum, "Singing curriculum excludes Guitar Capo / strumming lessons")

	# 3. All 5 new VoiceModule generators + strict 3-Tier Notation Policy (zero StaffWidget on Teach-First cards)
	var voice_mod: InstrumentModule = InstrumentRegistry.get_module(MusicTheory.INSTRUMENT_VOICE)
	_assert(voice_mod != null, "VoiceModule registered in InstrumentRegistry")
	var v_badges: Dictionary = voice_mod.get_badge_definitions()
	_assert(v_badges.has("vocal_glide_pro"), "VoiceModule registers 'vocal_glide_pro' Siren Glider badge")
	_assert(voice_mod.get_unlocked_badges_for_session("sing_sirens", MusicTheory.INSTRUMENT_VOICE).has("vocal_glide_pro"), "Completing sing_sirens awards vocal_glide_pro badge")
	for gen_id in ["sing_sirens", "sing_agility_runs", "sing_pop_hooks", "sing_rhythm_phrasing", "sing_register_bridge"]:
		var exs: Array[Dictionary] = voice_mod.generate_lesson_exercises(gen_id, 60)
		_assert(exs.size() >= 3, "VoiceModule generator '%s' produces 3+ exercises" % gen_id)
		for ex in exs:
			if ex.has("teach_card"):
				var tc: Dictionary = ex["teach_card"] as Dictionary
				_assert(not tc.has("clef"), "Voice teach_card for '%s' never specifies a staff clef" % gen_id)

	# 4. VocalPitchLaneWidget parabolic Siren Glide progression & completion signal
	var lane := VocalPitchLaneWidget.new()
	add_child(lane)
	lane.configure_glide(60, 67, 60)
	_assert(lane.is_glide_mode() and lane.get_glide_stage() == 0, "VocalPitchLaneWidget enters glide mode at stage 0")
	var glide_done := [false]
	var locked_steps: Array[int] = []
	lane.target_note_locked.connect(func(step_idx: int): locked_steps.append(step_idx))
	lane.all_targets_completed.connect(func(): glide_done[0] = true)
	# Feed Start (60) -> Peak (67) -> Home (60) smoothly
	for _i in range(10):
		lane.feed_pitch({"detected": true, "midi_float": 60.0, "full_name": "C4", "cents": 0.0, "rms": 0.16}, 0.05)
	_assert(lane.get_glide_stage() >= 1, "Glide advances past Start milestone on steady C4")
	for _i in range(12):
		lane.feed_pitch({"detected": true, "midi_float": 67.0, "full_name": "G4", "cents": 0.0, "rms": 0.16}, 0.05)
	_assert(lane.get_glide_stage() >= 2, "Glide advances past Peak milestone on G4")
	for _i in range(12):
		lane.feed_pitch({"detected": true, "midi_float": 60.0, "full_name": "C4", "cents": 0.0, "rms": 0.16}, 0.05)
	_assert(glide_done[0] and locked_steps.size() >= 3, "Vocal Siren glide completes all 3 milestones and emits all_targets_completed")
	remove_child(lane)
	lane.free()

	# 5. DailyPitchScreen Auto-Detect Range & 60s Siren Warm-Up mount cleanly
	var daily := DailyPitchScreen.new()
	add_child(daily)
	daily.refresh()
	_assert(daily.has_method("_toggle_detect_range") and daily.has_method("_toggle_siren_warmup"), "DailyPitchScreen exposes Auto-Detect Range and 60s Siren Warm-Up")
	daily.stop_mic_test()
	remove_child(daily)
	daily.free()


func _test_small_mobile_ux_and_lesson_widgets() -> void:
	print("-- Testing Small-Mobile 360px UX, Extracted Lesson Widgets & Karaoke Milestone Routing --")
	var prev_inst: String = AppState.get_active_instrument()

	# 1. SongsHubScreen hides Duet tab on narrow portrait (< 560px) while keeping select_mode("duet") safe
	var orig_win_sz: Vector2i = get_window().size
	get_window().size = Vector2i(360, 740)
	var shub := SongsHubScreen.new()
	add_child(shub)
	shub.size = Vector2(360, 740)
	shub._update_responsive_bar()
	var duet_entry: Dictionary = shub._mode_btns.get("duet", {}) as Dictionary
	var kar_entry: Dictionary = shub._mode_btns.get("karaoke", {}) as Dictionary
	var duet_btn: Button = duet_entry.get("btn", null) as Button
	var kar_btn: Button = kar_entry.get("btn", null) as Button
	_assert(duet_btn != null and not duet_btn.visible, "SongsHubScreen hides Duet (2P) tab on 360px narrow phone")
	_assert(kar_btn != null and kar_btn.visible, "SongsHubScreen keeps Karaoke tab prominent on 360px phone")
	shub.select_mode("duet")
	_assert(shub.get_active_mode() == "duet", "Programmatic select_mode('duet') stays functional even on narrow phones")
	get_window().size = Vector2i(1280, 800)
	shub.size = Vector2(1280, 800)
	shub._update_responsive_bar()
	_assert(duet_btn.visible, "SongsHubScreen restores Duet (2P) tab on 1280px tablet")
	shub.stop_all()
	remove_child(shub)
	shub.free()
	get_window().size = orig_win_sz

	# 2. SongbookScreen collapses secondary options drawer & uses thin Voice pitch meter on 360px
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	var sb := SongbookScreen.new()
	add_child(sb)
	sb.size = Vector2(360, 740)
	sb._update_responsive_layout()
	_assert(not sb.is_options_expanded(), "SongbookScreen auto-collapses secondary options drawer on 360px phone")
	_assert(sb._meter != null and sb._meter.thin_mode, "SongbookScreen switches Voice PitchMeterWidget to 44px thin_mode on 360px phone")
	sb.set_options_expanded(true)
	_assert(sb.is_options_expanded(), "SongbookScreen allows expanding Options drawer on demand")
	sb.stop_song()
	remove_child(sb)
	sb.free()

	# 3. KaraokeScreen.select_song_by_id() loads expanded 8-song catalog cleanly
	var kar := KaraokeScreen.new()
	add_child(kar)
	_assert(kar.select_song_by_id("starlight_chorus"), "KaraokeScreen.select_song_by_id('starlight_chorus') succeeds")
	_assert(not kar.select_song_by_id("nonexistent_karaoke_xyz"), "KaraokeScreen.select_song_by_id rejects unknown IDs")
	kar.stop_karaoke()
	remove_child(kar)
	kar.free()

	# 4. Extracted LessonTeachCard (strict 3-tier Singing check) & LessonSummaryView + mic_vocal_glide runner
	var tc_card := LessonTeachCard.new()
	add_child(tc_card)
	tc_card.configure(
		{"title": "Breath & Sirens", "body": "Hum gently!", "midis": [60, 67, 60], "timbre": "voice"},
		{"type": "mic_vocal_glide", "timbre": "voice"},
		true,
		true,
		360.0
	)
	_assert(tc_card._staff == null, "LessonTeachCard NEVER instantiates StaffWidget for Singing lessons")
	remove_child(tc_card)
	tc_card.free()

	var sum_view := LessonSummaryView.new()
	add_child(sum_view)
	sum_view.show_summary({
		"title": "Vocal Sirens",
		"stars": 3,
		"accuracy": 1.0,
		"xp_earned": 35,
		"gems_earned": 15,
		"streak": 3,
		"new_badges": ["vocal_glide_pro"],
		"has_next": true,
		"next_title": "Do - Re - Mi Steps",
		"vp_w": 360.0,
	})
	_assert(sum_view.visible and sum_view.get_summary_card() != null, "LessonSummaryView renders celebration summary cleanly at 360px")
	remove_child(sum_view)
	sum_view.free()

	# 5. LessonSessionScreen launches sing_sirens -> Teach Card (no staff!) -> mic_vocal_glide!
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	var siren_lesson: Dictionary = Curriculum.find_lesson("sing_sirens", MusicTheory.INSTRUMENT_VOICE)
	_assert(not siren_lesson.is_empty(), "Curriculum finds sing_sirens lesson for Voice")
	var siren_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(siren_lesson, MusicTheory.INSTRUMENT_VOICE)
	_assert(siren_exs.size() >= 3, "ExerciseGenerator produces 3+ exercises for sing_sirens")
	var sess := LessonSessionScreen.new()
	add_child(sess)
	sess.start_session(
		str(siren_lesson.get("id", "sing_sirens")),
		str(siren_lesson.get("title", "Vocal Sirens")),
		siren_exs,
		false,
		35,
		15,
		MusicTheory.INSTRUMENT_VOICE
	)
	_assert(sess._showing_teach_card, "sing_sirens starts with Teach-First breath & siren card")
	sess.dismiss_teach_card()
	_assert(not sess._showing_teach_card and sess._active_vocal_lane != null and sess._active_vocal_lane.is_glide_mode(), "Dismissing sing_sirens teach card mounts VocalPitchLaneWidget in parabolic glide mode")
	MicPitchEngine.stop_listening()
	remove_child(sess)
	sess.free()
	AppState.set_active_instrument(prev_inst)


func _test_gemini_omr_and_offline_backup() -> void:
	print("-- Testing GeminiOmrClient Multimodal Parser & Offline Save Backup/Restore --")
	# 1. Endpoint URL + deprecated model normalization
	var url: String = GeminiOmrClient.build_endpoint_url("gemini-2.0-pro", "MY_SECRET_TEST_KEY")
	_assert(url.contains("gemini-3.8-flash:generateContent") and url.contains("key=MY_SECRET_TEST_KEY"), "GeminiOmrClient normalizes deprecated model and builds v1beta URL")

	# 2. Request payload structure (base64 inline_data + strict JSON generationConfig)
	var payload: Dictionary = GeminiOmrClient.build_request_payload(PackedByteArray([137, 80, 78, 71]), "image/png")
	var contents: Array = payload.get("contents", []) as Array
	var gen_cfg: Dictionary = payload.get("generationConfig", {}) as Dictionary
	_assert(contents.size() == 1 and str(gen_cfg.get("responseMimeType", "")) == "application/json", "GeminiOmrClient builds structured JSON generationConfig payload")
	var parts: Array = (contents[0] as Dictionary).get("parts", []) as Array
	_assert(parts.size() == 2 and (parts[1] as Dictionary).has("inline_data"), "GeminiOmrClient attaches base64 inline_data image part")

	# 3. Parse Gemini REST envelope with fenced JSON, rests, out-of-range MIDI clamping, duration snapping & LH notes
	var inner_json := "```json\n{\"title\":\"Moonlight Study\",\"key_signature\":\"G major\",\"time_signature\":\"3/4\",\"bpm\":108,\"notes\":[{\"midi\":67,\"beats\":0.9,\"chord\":\"G\"},{\"midi\":-1,\"beats\":1.0,\"is_rest\":true},{\"midi\":99,\"beats\":2.0}],\"lh_notes\":[{\"beat\":0.0,\"midi\":43,\"beats\":2.0}]}\n```"
	var envelope: String = JSON.stringify({
		"candidates": [{
			"content": {
				"parts": [{"text": inner_json}]
			}
		}]
	})
	var parsed: Dictionary = GeminiOmrClient.parse_gemini_response(envelope)
	_assert(bool(parsed.get("ok", false)), "GeminiOmrClient parses fenced JSON inside Gemini REST envelope")
	_assert(str(parsed.get("title", "")) == "Moonlight Study", "GeminiOmrClient preserves song title")
	_assert(str(parsed.get("key_signature", "")) == "G", "GeminiOmrClient normalizes 'G major' -> 'G'")
	_assert(str(parsed.get("time_signature", "")) == "3/4" and int(parsed.get("bpm", 0)) == 108, "GeminiOmrClient preserves time signature and BPM")
	var p_notes: Array = parsed.get("notes", []) as Array
	_assert(p_notes.size() == 3, "GeminiOmrClient parses all 3 melody events (including rest)")
	_assert_near(float((p_notes[0] as Dictionary).get("beats", 0.0)), 1.0, 0.001, "GeminiOmrClient snaps 0.9 beats -> 1.0 beat")
	_assert(bool((p_notes[1] as Dictionary).get("is_rest", false)) and int((p_notes[1] as Dictionary).get("midi", 0)) == -1, "GeminiOmrClient preserves rests cleanly")
	_assert(int((p_notes[2] as Dictionary).get("midi", 0)) == 86, "GeminiOmrClient clamps MIDI > 86 down to 86")
	_assert((parsed.get("lh_notes", []) as Array).size() == 1, "GeminiOmrClient parses left-hand accompaniment events")

	# 4. Graceful error handling on bad JSON & API errors
	var bad_parse: Dictionary = GeminiOmrClient.parse_gemini_response("{not valid json")
	_assert(not bool(bad_parse.get("ok", true)) and not str(bad_parse.get("message", "")).is_empty(), "GeminiOmrClient rejects malformed JSON cleanly")

	# 5. ProfileScreen offline save backup export & conflict-free merge restore
	var orig_data: Dictionary = AppState.data.duplicate(true)
	var prof_scr := ProfileScreen.new()
	add_child(prof_scr)
	var exported: String = prof_scr.export_backup_json()
	_assert(exported.contains("\"profiles\""), "ProfileScreen.export_backup_json exports valid JSON containing profiles")
	var bad_res: Dictionary = prof_scr.merge_backup_json_text("not json")
	_assert(not bool(bad_res.get("ok", true)), "ProfileScreen rejects corrupt backup JSON safely")
	var incoming_backup: String = JSON.stringify({
		"version": AppState.SAVE_VERSION,
		"active_profile_id": "backup_friend",
		"profiles": [{
			"id": "backup_friend",
			"name": "Backup Singer",
			"avatar": "sootie",
			"companion": "sootie",
			"instrument": MusicTheory.INSTRUMENT_VOICE,
			"vocal_range": "soprano",
			"xp": 420,
			"gems": 90,
			"streak": 4,
			"best_streak": 4,
			"completed_lessons": {"sing_sirens": {"stars": 3, "best_accuracy": 1.0, "completions": 1}},
			"badges": ["vocal_glide_pro"],
			"instruments_played": [MusicTheory.INSTRUMENT_VOICE],
		}],
	})
	var merge_res: Dictionary = prof_scr.merge_backup_json_text(incoming_backup)
	_assert(bool(merge_res.get("ok", false)), "ProfileScreen.merge_backup_json_text merges external backup JSON")
	var found_backup_prof: bool = false
	for p in AppState.get_profiles():
		if str((p as Dictionary).get("id", "")) == "backup_friend":
			found_backup_prof = true
	_assert(found_backup_prof, "Merged backup profile is preserved alongside existing local profiles")
	remove_child(prof_scr)
	prof_scr.free()
	AppState.data = orig_data
	AppState.save_state()


func _test_mobile_hidpi_scaling_and_redesign() -> void:
	print("-- Testing Android HiDPI Auto-Scaling, Safe Area Insets, UI Scale & Finger-Playable Mobile Redesign --")
	# 1. Android phone HiDPI scaling -> ~360-395dp logical short edge (never raw 1080px!)
	var pixel8_scale: float = UITheme.compute_auto_scale_factor(Vector2i(1080, 2400), 428, 1.0, true, 1.0)
	var pixel8_w: float = 1080.0 / pixel8_scale
	_assert(pixel8_scale >= 2.7 and pixel8_w >= 360.0 and pixel8_w <= 400.0, "Pixel 8 (1080x2400 @ 428dpi) scales to ~373dp logical width (got scale=%.2f, w=%.0f)" % [pixel8_scale, pixel8_w])

	var s24u_scale: float = UITheme.compute_auto_scale_factor(Vector2i(1440, 3120), 505, 1.0, true, 1.0)
	var s24u_w: float = 1440.0 / s24u_scale
	_assert(s24u_scale >= 3.4 and s24u_w >= 360.0 and s24u_w <= 400.0, "QHD+ phone (1440x3120 @ 505dpi) scales to ~390dp logical width (got scale=%.2f, w=%.0f)" % [s24u_scale, s24u_w])

	var budget720_scale: float = UITheme.compute_auto_scale_factor(Vector2i(720, 1600), 280, 1.0, true, 1.0)
	var budget720_w: float = 720.0 / budget720_scale
	_assert(budget720_scale >= 1.8 and budget720_w >= 360.0 and budget720_w <= 400.0, "720p Android phone scales cleanly to ~380dp logical width")

	var bogus_dpi_scale: float = UITheme.compute_auto_scale_factor(Vector2i(1080, 2400), 0, 1.0, true, 1.0)
	_assert(bogus_dpi_scale >= 2.6 and (1080.0 / bogus_dpi_scale) <= 405.0, "Android phone with bogus dpi=0 falls back via aspect ratio cleanly")

	# 2. Android tablet stays >= 960dp landscape (preserves Left Navigation Rail!)
	var tab_scale: float = UITheme.compute_auto_scale_factor(Vector2i(2560, 1600), 276, 1.0, true, 1.0)
	var tab_w: float = 2560.0 / tab_scale
	_assert(tab_scale >= 1.5 and tab_w >= 1200.0, "Android Pixel Tablet (2560x1600 @ 276dpi) scales to crisp >= 1200dp landscape")

	# 3. Standard desktop / Xvfb stays 1:1 (scale = 1.0)
	var desk_scale: float = UITheme.compute_auto_scale_factor(Vector2i(1280, 800), 96, 1.0, false, 1.0)
	_assert_near(desk_scale, 1.0, 0.001, "Standard 1280x800 desktop preserves 1.0 scale factor")

	# 4. User scale multiplier increases scale safely while guarding >= 348dp logical width
	var xl_scale: float = UITheme.compute_auto_scale_factor(Vector2i(1080, 2400), 428, 1.0, true, 1.22)
	_assert(xl_scale > pixel8_scale and (1080.0 / xl_scale) >= 347.5, "XL user scale bumps scale factor while clamping logical width >= 348dp")

	# 5. Safe Area insets translate physical pixel notch/gesture bars into logical dp
	var insets: Dictionary = UITheme.compute_safe_area_insets(Vector2i(1080, 2400), Rect2i(0, 112, 1080, 2204), 2.8)
	_assert_near(float(insets["top"]), 40.0, 0.1, "Safe Area top inset converts 112px @ 2.8x -> 40.0dp")
	_assert_near(float(insets["bottom"]), 30.0, 0.1, "Safe Area bottom inset converts 84px @ 2.8x -> 30.0dp")
	var empty_insets: Dictionary = UITheme.compute_safe_area_insets(Vector2i(1080, 2400), Rect2i(0, 0, 0, 0), 2.8)
	_assert_near(float(empty_insets["top"]), 0.0, 0.001, "Empty safe_rect returns 0.0 insets safely")

	# 6. AppState ui_scale_mode preference persists cleanly
	var orig_mode: String = AppState.get_ui_scale_mode()
	AppState.set_ui_scale_mode("large")
	_assert(AppState.get_ui_scale_mode() == "large" and AppState.get_ui_scale_multiplier() > 1.05, "AppState stores 'large' UI scale mode")
	AppState.set_ui_scale_mode("xlarge")
	_assert(AppState.get_ui_scale_mode() == "xlarge" and AppState.get_ui_scale_multiplier() >= 1.20, "AppState stores 'xlarge' UI scale mode")
	AppState.set_ui_scale_mode(orig_mode)

	# 7. PitchMeterWidget thin_mode uses generous readable 54px height
	var pm := PitchMeterWidget.new()
	add_child(pm)
	pm.set_thin_mode(true)
	_assert(pm.custom_minimum_size.y >= 52.0, "PitchMeterWidget thin_mode upgraded to readable >= 52px (54px) height")
	remove_child(pm)
	pm.free()

	# 8. PianoWidget finger-playable 1-octave compact window on narrow phones (< 480dp)
	var pw := PianoWidget.new()
	pw.set_range(48, 72) # 2 full octaves C3..C5
	add_child(pw)
	pw.size = Vector2(340, 170)
	pw._rebuild_layout()
	var mob_rng: Vector2i = pw.get_visible_midi_range()
	_assert(mob_rng.y - mob_rng.x <= 13, "Narrow 340dp PianoWidget activates 1-octave finger-playable window (<= 13 semitones)")
	pw.set_guides([48]) # Low C3 should auto-center window down to C3..C4
	var low_rng: Vector2i = pw.get_visible_midi_range()
	_assert(low_rng.x <= 48 and low_rng.y >= 48, "PianoWidget mobile 1-octave window auto-centers on guide note C3")
	pw.size = Vector2(960, 180)
	pw._rebuild_layout()
	var tab_rng: Vector2i = pw.get_visible_midi_range()
	_assert(tab_rng.x == 48 and tab_rng.y == 72, "Tablet-width PianoWidget shows full 2-octave range C3..C5")
	remove_child(pw)
	pw.free()


func _test_learning_upgrades_chords_singing_srs() -> void:
	print("-- Testing Playable Chords, Vocal Coach, Spaced Repetition & Step-by-Step Song Chunking --")
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted: bool = AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	# 1. AppState Practice Input Modes, Personal Vocal Range (bucket + calibrated), and SRS skill_memory
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_MIC)
	_assert(AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_MIC, "AppState persists PRACTICE_MODE_MIC")
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_MIDI)
	_assert(AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_MIDI, "AppState persists PRACTICE_MODE_MIDI")
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	_assert(AppState.get_practice_input_mode() == AppState.PRACTICE_MODE_TOUCH, "AppState persists PRACTICE_MODE_TOUCH")

	AppState.clear_personal_vocal_range()
	AppState.set_vocal_range_id("alto")
	var alto_uncal: Dictionary = AppState.get_personal_vocal_range()
	_assert(not bool(alto_uncal["calibrated"]) and int(alto_uncal["low"]) == 55 and int(alto_uncal["high"]) == 67, "Uncalibrated alto range reads VOCAL_RANGES min_midi/max_midi (G3=55..G4=67)")
	AppState.set_personal_vocal_range(53, 70)
	var cal_rng: Dictionary = AppState.get_personal_vocal_range()
	_assert(bool(cal_rng["calibrated"]) and int(cal_rng["low"]) == 53 and int(cal_rng["high"]) == 70, "Calibrated personal vocal range persists low/high MIDI")

	var t0: int = 1700000000
	AppState.record_skill_attempt("chord_G", "chord", "G Major", false, {"chord": "G"}, MusicTheory.INSTRUMENT_PIANO, t0)
	AppState.record_skill_attempt("note_64", "note", "E4", true, {"midi": 64}, MusicTheory.INSTRUMENT_PIANO, t0)
	var due_now: Array[Dictionary] = AppState.get_due_review_skills(6, MusicTheory.INSTRUMENT_PIANO, t0 + 60)
	_assert(due_now.size() >= 1 and str(due_now[0]["concept_id"]) == "chord_G", "Missed skill 'chord_G' surfaces immediately at top of SRS Smart Review")
	var due_later: Array[Dictionary] = AppState.get_due_review_skills(6, MusicTheory.INSTRUMENT_PIANO, t0 + 86400 * 10)
	var has_note64_later: bool = false
	for item in due_later:
		if str(item["concept_id"]) == "note_64":
			has_note64_later = true
	_assert(has_note64_later, "Hit skill 'note_64' decays and becomes due after 10 days")
	_assert(AppState.get_due_review_skills(6, MusicTheory.INSTRUMENT_GUITAR, t0 + 60).is_empty(), "SRS skill_memory stays strictly isolated per instrument")

	# CloudSync v2 conflict-free merge of skill_memory
	var local_copy: Dictionary = AppState.data.duplicate(true)
	var remote_copy: Dictionary = AppState.data.duplicate(true)
	var rem_p: Dictionary = (remote_copy["profiles"] as Array)[0]
	var rem_ip: Dictionary = rem_p.get("instrument_progress", {})
	var rem_piano: Dictionary = rem_ip.get(MusicTheory.INSTRUMENT_PIANO, {})
	var rem_sm: Dictionary = rem_piano.get("skill_memory", {})
	rem_sm["chord_Am"] = {"kind": "chord", "label": "A Minor", "strength": 0.72, "interval_days": 3.0, "last_ts": t0 + 500, "due_ts": t0 + 500 + 259200, "hits": 3, "misses": 0, "meta": {"chord": "Am"}}
	rem_piano["skill_memory"] = rem_sm
	rem_ip[MusicTheory.INSTRUMENT_PIANO] = rem_piano
	rem_p["instrument_progress"] = rem_ip
	var merged_srs: Dictionary = CloudSync.merge_save_data(local_copy, remote_copy)
	var mp: Dictionary = (merged_srs["profiles"] as Array)[0]
	var m_sm: Dictionary = ((mp.get("instrument_progress", {}) as Dictionary).get(MusicTheory.INSTRUMENT_PIANO, {}) as Dictionary).get("skill_memory", {})
	_assert(m_sm.has("chord_G") and m_sm.has("chord_Am"), "CloudSync v2 merges local and remote SRS skill_memory cleanly")

	# 2. PianoWidget wide-chord mobile auto-framing, multi-touch, and 1-5 finger hints
	var pw := PianoWidget.new()
	pw.set_range(60, 76) # C4..E5
	pw.chord_select_mode = true
	add_child(pw)
	pw.size = Vector2(340, 175)
	pw.set_guides([67, 71, 74]) # G4-B4-D5 crosses C5 octave boundary
	pw.set_finger_hints({67: "1", 71: "3", 74: "5"})
	var g_rng: Vector2i = pw.get_visible_midi_range()
	_assert(g_rng.x <= 67 and g_rng.y >= 74, "Narrow 340dp PianoWidget auto-frames wide G chord (G4..D5) simultaneously on screen")
	_assert(str(pw.finger_hints.get(67, "")) == "1" and str(pw.finger_hints.get(74, "")) == "5", "PianoWidget stores 1-3-5 finger hints cleanly")
	# Multi-touch simultaneous triad (2 fingers on device 0, ignoring emulated device -1)
	var ev_emul := InputEventScreenTouch.new()
	ev_emul.device = -1
	ev_emul.index = 0
	ev_emul.pressed = true
	ev_emul.position = Vector2(100, 120)
	pw._gui_input(ev_emul)
	_assert(pw.selected_midis.is_empty(), "PianoWidget ignores emulated mouse-touch events (device == -1) to prevent double-triggers")
	pw.reset_state()
	_assert(pw.finger_hints.is_empty() and pw.selected_midis.is_empty(), "PianoWidget.reset_state() clears finger_hints and selected_midis")
	remove_child(pw)
	pw.free()

	# 3. LessonSessionScreen chord slots, echo_play & Mic Arpeggio chord check
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_MIC)
	var lss := LessonSessionScreen.new()
	add_child(lss)
	var c_chord_ex: Array[Dictionary] = [{
		"type": "piano_chord_build",
		"prompt": "Build C Major!",
		"chord_symbol": "C",
		"target_midis": [60, 64, 67],
		"show_guide": true,
		"hint": "C + E + G",
	}]
	lss.start_session("test_chord_mic", "Test Chord", c_chord_ex, false, 20, 5, MusicTheory.INSTRUMENT_PIANO)
	_assert(MicPitchEngine.is_listening(), "Mic mode starts MicPitchEngine for Mic Arpeggio Chord Check in piano_chord_build")
	MicPitchEngine.stop_listening()

	# Echo Play exercise across Piano & Voice (3-tier policy respected!)
	var echo_piano: Dictionary = ExerciseGenerator.generate_echo_play_exercise(MusicTheory.INSTRUMENT_PIANO, [60, 62, 64])
	_assert(str(echo_piano.get("type", "")) == "echo_play" and (echo_piano.get("target_midis", []) as Array).size() == 3, "ExerciseGenerator.generate_echo_play_exercise produces valid echo_play card")
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	lss.start_session("test_echo_piano", "Echo Piano", [echo_piano], false, 20, 5, MusicTheory.INSTRUMENT_PIANO)
	_assert(lss._active_piano != null, "echo_play mounts PianoWidget for Piano")

	var echo_voice: Dictionary = ExerciseGenerator.generate_echo_play_exercise(MusicTheory.INSTRUMENT_VOICE, [60, 64, 67])
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	lss.start_session("test_echo_voice", "Echo Voice", [echo_voice], false, 20, 5, MusicTheory.INSTRUMENT_VOICE)
	_assert(lss._active_vocal_lane != null and lss._active_piano == null, "echo_play respects 3-tier policy for Voice (Pitch Lane, no keyboard/staff)")
	MicPitchEngine.stop_listening()
	remove_child(lss)
	lss.free()

	# 4. Smart Review Generator across multiple instruments (including Voice & Piano)
	var sr_piano: Array[Dictionary] = ExerciseGenerator.generate_smart_review_session(MusicTheory.INSTRUMENT_PIANO, "soprano", 5)
	_assert(sr_piano.size() == 5, "Smart Review generates 5 cards for Piano")
	var has_echo_sr: bool = false
	for ex in sr_piano:
		if str(ex.get("type", "")) == "echo_play":
			has_echo_sr = true
	_assert(has_echo_sr, "Smart Review includes at least one Echo Play call-and-response card")
	var sr_voice: Array[Dictionary] = ExerciseGenerator.generate_smart_review_session(MusicTheory.INSTRUMENT_VOICE, "alto", 5)
	_assert(sr_voice.size() == 5, "Smart Review generates 5 vocal-safe cards for Singing")

	# 5. PopStageScreen Smart Chord Pads & validated piano scoring (no free hits for wrong keys!)
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	var pop := PopStageScreen.new()
	add_child(pop)
	pop.size = Vector2(1000, 720)
	pop.refresh()
	_assert(pop._chord_pads_allowed(), "PopStageScreen enables Smart Chord Pads in Touch mode for Piano")
	pop.start_pop_jam()
	pop._count_in_beats = 0.0
	var b0: Dictionary = pop._bars[0]
	var c_sym: String = str(b0["chord"])
	var c_midis: Array[int] = MusicTheory.chord_symbol_to_midis(c_sym, 4)
	# Find a pitch class NOT in the chord or bass
	var wrong_midi: int = 61
	for cand_m in range(60, 72):
		var in_c: bool = false
		for cm in c_midis:
			if posmod(cm, 12) == posmod(cand_m, 12):
				in_c = true
				break
		if not in_c:
			wrong_midi = cand_m
			break
	var hits_before: int = pop._hits
	pop._on_pop_piano_note(wrong_midi)
	_assert(pop._hits == hits_before, "PopStageScreen rejects wrong piano key taps (no fake groove hits)")
	pop._on_pop_piano_note(c_midis[0])
	_assert(pop._hits == hits_before + 1, "PopStageScreen awards groove hit for matching chord tone")
	var hits_after_note: int = pop._hits
	pop._on_chord_pad(c_sym)
	_assert(pop._hits == hits_after_note + 1, "PopStageScreen Smart Chord Pad awards groove hit on matching bar chord")
	pop.stop_pop_jam()
	remove_child(pop)
	pop.free()

	# 6. VocalCoachAnalyzer (onset scoop, flat sustain drift, optimal transpose & tonal anchor)
	var vca := VocalCoachAnalyzer.new()
	# Simulate a sustained note drifting flat (-24c) over 1.2s
	for i in range(24):
		var c_err: float = 2.0 if i < 12 else -24.0
		vca.feed_sample(64, 64.0 + c_err / 100.0, c_err, 0.16, 0.05, 0)
	vca.flush()
	var drift_sum: Dictionary = vca.summarize()
	_assert(bool(drift_sum["valid"]) and str(drift_sum["issue"]) == "flat_drift" and float(drift_sum["drift_cents"]) < -12.0, "VocalCoachAnalyzer detects flat sustain pitch drift")

	var vca_scoop := VocalCoachAnalyzer.new()
	# Simulate 2 notes with sharp upward onset scoop (-48c -> 0c)
	for n_idx in range(2):
		for i in range(12):
			var sc_err: float = -48.0 if i == 0 else (-25.0 if i == 1 else 0.0)
			vca_scoop.feed_sample(67, 67.0 + sc_err / 100.0, sc_err, 0.16, 0.05, n_idx)
	vca_scoop.flush()
	var scoop_sum: Dictionary = vca_scoop.summarize()
	_assert(bool(scoop_sum["valid"]) and int(scoop_sum["scoop_count"]) >= 2 and str(scoop_sum["issue"]) == "onset_scoop", "VocalCoachAnalyzer detects onset scoop reliably")

	var opt_shift: int = VocalCoachAnalyzer.compute_optimal_transpose([64, 67, 69, 72, 74], 55, 67)
	_assert(opt_shift <= -5 and opt_shift >= -7, "VocalCoachAnalyzer.compute_optimal_transpose shifts high melody down into G3-G4 range (got %d)" % opt_shift)
	var anchor_m: Array[int] = VocalCoachAnalyzer.get_tonal_anchor_midis(60)
	_assert(anchor_m == [60, 64, 67, 72], "VocalCoachAnalyzer tonal anchor builds Do-Mi-Sol-Do triad")

	# 7. KaraokeScreen Auto Key Transpose
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	AppState.set_personal_vocal_range(50, 62) # Low singer D3..D4
	var kar := KaraokeScreen.new()
	add_child(kar)
	kar.set_key_mode("auto")
	_assert(kar.get_key_mode() == "auto" and kar.get_transpose_semitones() < 0, "KaraokeScreen Key: Auto transposes song down to fit low personal vocal range")
	kar.set_key_mode("orig")
	_assert(kar.get_transpose_semitones() == 0, "KaraokeScreen Key: Orig restores 0-semitone transposition")
	remove_child(kar)
	kar.free()

	# 8. SongbookScreen Step-by-Step 2-Bar Chunking (70% -> 85% -> 100% auto-ramp) & Mic Stand Mode
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	var sb := SongbookScreen.new()
	add_child(sb)
	sb.refresh()
	sb.set_step_by_step_mode(true)
	var c0: Dictionary = sb.get_step_chunk_info()
	_assert(sb.is_step_by_step_mode() and int(c0["chunk_idx"]) == 0 and absf(float(c0["speed"]) - 0.70) < 0.02, "Songbook Step-by-Step starts Chunk 1 at 70% speed in Wait Mode")
	var step1_res: String = sb.complete_chunk_pass(0.92)
	var c1: Dictionary = sb.get_step_chunk_info()
	_assert(not step1_res.is_empty() and absf(float(c1["speed"]) - 0.85) < 0.02, "Passing chunk at >=85% ramps speed from 70% -> 85%")
	sb.complete_chunk_pass(0.90)
	var c2: Dictionary = sb.get_step_chunk_info()
	_assert(absf(float(c2["speed"]) - 1.00) < 0.02, "Second pass at >=85% ramps speed from 85% -> 100%")
	sb.complete_chunk_pass(0.91)
	var c3: Dictionary = sb.get_step_chunk_info()
	_assert(int(c3["chunk_idx"]) >= 1 or not sb.is_step_by_step_mode(), "Completing 100% chunk advances to next 2-bar chunk (or finishes short song)")
	sb.set_step_by_step_mode(false)
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_MIC)
	sb.refresh()
	_assert(sb.is_mic_stand_mode(), "Songbook enters Mic Stand mode when Practice Setup is Real Instrument (Mic)")
	remove_child(sb)
	sb.free()

	# Restore clean state
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()


func _test_android_stability_and_wave2_learning() -> void:
	print("-- Testing Android Swipe-Down/Safe-Area Fixes & Wave 2 (Swipe Strum, Timing Grade, Echo Path & SRS Insights) --")
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted: bool = AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	# 1. Android non-immersive safe-area double-counting guard (eliminates top white spot!)
	var non_imm: Dictionary = UITheme.compute_safe_area_insets(
		Vector2i(1080, 2204), Rect2i(0, 128, 1080, 2204), 2.8, Vector2i(1080, 2400)
	)
	_assert_near(float(non_imm["top"]), 0.0, 0.001, "Non-immersive Android window (below status bar) returns 0.0 top inset (no white spot!)")
	_assert_near(float(non_imm["bottom"]), 0.0, 0.001, "Non-immersive Android window (above nav bar) returns 0.0 bottom inset")
	var edge_to_edge: Dictionary = UITheme.compute_safe_area_insets(
		Vector2i(1080, 2400), Rect2i(0, 112, 1080, 2204), 2.8, Vector2i(1080, 2400)
	)
	_assert_near(float(edge_to_edge["top"]), 40.0, 0.2, "Edge-to-edge Android window (window == screen) preserves exact 40dp top inset")
	var extreme_cap: Dictionary = UITheme.compute_safe_area_insets(
		Vector2i(1080, 2400), Rect2i(0, 400, 1080, 1900), 2.8, Vector2i(1080, 2400)
	)
	_assert(float(extreme_cap["top"]) <= 56.1, "Safe-area top inset clamps safely <= 56dp even on buggy ROMs")

	var test_sc := ScrollContainer.new()
	UITheme.configure_touch_scroll(test_sc)
	_assert(test_sc.scroll_deadzone >= 14, "UITheme.configure_touch_scroll sets Android-safe scroll_deadzone >= 14")
	test_sc.free()

	# Verify native Android Java plugin exposes exact window inset overlap & warm system-bar tinting
	var java_src: String = FileAccess.get_file_as_string("res://android/mulingo_auth/src/com/mulingo/auth/MulingoAndroidAuthPlugin.java")
	_assert(java_src.contains("get_window_safe_insets") and java_src.contains("style_system_bars"), "MulingoAndroidAuthPlugin.java includes exact window overlap insets & warm system-bar styling")

	# Verify Main shell configures scroll_deadzone, handles Android ACTION_CANCEL touch recovery & wires Badges Smart Review
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main_node: Control = main_scene.instantiate() as Control
	add_child(main_node)
	_assert(main_node._content_scroll.scroll_deadzone >= 14, "Main _content_scroll sets Android-safe scroll_deadzone >= 14")
	var cancel_ev := InputEventScreenTouch.new()
	cancel_ev.index = 0
	cancel_ev.pressed = false
	cancel_ev.canceled = true
	main_node._input(cancel_ev)
	main_node._recover_android_touch_state(true)
	_assert(main_node._badges_screen.is_connected("smart_review_requested", main_node._launch_smart_review), "Main wires BadgesScreen.smart_review_requested to Smart Review launcher")
	remove_child(main_node)
	main_node.free()

	# 2. Guitar & Ukulele Swipe-to-Strum + Pop Band groove integration
	var gf := GuitarFretboardWidget.new()
	gf.mode = "diagram_view"
	gf.load_chord_diagram("C", false)
	add_child(gf)
	var g_dirs: Array[String] = []
	gf.strummed.connect(func(d: String): g_dirs.append(d))
	gf.simulate_swipe_strum("D")
	gf.simulate_swipe_strum("U")
	_assert(g_dirs == ["D", "U"], "GuitarFretboardWidget swipe-to-strum emits directional D and U signals")
	remove_child(gf)
	gf.free()

	var uf := UkuleleFretboardWidget.new()
	uf.mode = "diagram_view"
	uf.load_chord_diagram("C", false)
	add_child(uf)
	var u_dirs: Array[String] = []
	uf.strummed.connect(func(d: String): u_dirs.append(d))
	uf.simulate_swipe_strum("D")
	uf.simulate_swipe_strum("U")
	_assert(u_dirs == ["D", "U"], "UkuleleFretboardWidget swipe-to-strum emits directional D and U signals")
	remove_child(uf)
	uf.free()

	AppState.set_active_instrument(MusicTheory.INSTRUMENT_GUITAR)
	var pop := PopStageScreen.new()
	add_child(pop)
	pop.refresh()
	pop.start_pop_jam()
	pop._count_in_beats = 0.0
	var pop_hits0: int = pop._hits
	if pop._guitar != null:
		pop._guitar.simulate_swipe_strum("D")
	_assert(pop._hits == pop_hits0 + 1, "Swiping Guitar fretboard in Pop Band scores a groove hit cleanly")
	pop.stop_pop_jam()
	remove_child(pop)
	pop.free()

	# 3. Songbook Combined Pitch + Rhythm Timing Grading
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	AppState.set_practice_input_mode(AppState.PRACTICE_MODE_TOUCH)
	var sb := SongbookScreen.new()
	add_child(sb)
	sb.refresh()
	sb._wait_mode = false
	sb.start_song()
	var ev0: Dictionary = sb._events[0]
	sb._current_beat = float(ev0["beat"]) + 0.05 # Within +-0.18 -> ON BEAT
	sb._handle_played_midi(int(ev0["midi"]))
	if sb._events.size() > 1:
		var ev1: Dictionary = sb._events[1]
		sb._current_beat = float(ev1["beat"]) - 0.30 # Early
		sb._handle_played_midi(int(ev1["midi"]))
	var tsum: Dictionary = sb.get_timing_summary()
	_assert(int(tsum.get("total", 0)) >= 2 and int(tsum.get("on_beat", 0)) >= 1 and int(tsum.get("early", 0)) >= 1, "Songbook Tempo mode grades ON BEAT vs EARLY/LATE timing accurately")
	sb.stop_song()
	remove_child(sb)
	sb.free()

	# 4. Embedded Ear-to-Instrument Echo Curriculum + Singing Lesson Key Anchor + Play-From-Staff Beat Guide
	for iid in [MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_VOICE]:
		var echo_lesson: Dictionary = Curriculum.find_lesson("ear_echo_play", iid)
		_assert(not echo_lesson.is_empty(), "Curriculum embeds 'ear_echo_play' lesson for %s" % iid)
		var echo_exs: Array[Dictionary] = ExerciseGenerator.generate_for_lesson(echo_lesson, iid, "soprano")
		_assert(echo_exs.size() == 4 and str(echo_exs[0].get("type", "")) == "echo_play", "ear_echo_play generates 4 progressive echo_play cards for %s" % iid)
		if iid == MusicTheory.INSTRUMENT_VOICE and echo_exs[0].has("teach_card"):
			_assert(not (echo_exs[0]["teach_card"] as Dictionary).has("clef"), "Voice ear_echo_play Teach-First card obeys 3-tier policy (no clef)")

	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	var lss := LessonSessionScreen.new()
	add_child(lss)
	var sing_ex: Array[Dictionary] = [{
		"type": "mic_pitch_match",
		"prompt": "Sing C4!",
		"target_midi": 60,
		"home_midi": 60,
		"timbre": "voice",
	}]
	lss.start_session("test_anchor", "Anchor Test", sing_ex, false, 20, 5, MusicTheory.INSTRUMENT_VOICE)
	_assert(lss.is_key_anchor_visible() and lss.get_key_anchor_root() == 60, "Singing lesson exposes Key Anchor button anchored at C4")
	lss.play_key_anchor()
	MicPitchEngine.stop_listening()

	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	var phrase_ex: Array[Dictionary] = [{
		"type": "staff_play_phrase",
		"prompt": "Read & Play!",
		"target_midis": [60, 62, 64],
		"durations": [1.0, 1.0, 1.0],
		"clef": "treble",
		"timbre": "piano",
	}]
	lss.start_session("test_beat_guide", "Beat Guide Test", phrase_ex, false, 20, 5, MusicTheory.INSTRUMENT_PIANO)
	lss.set_phrase_beat_guide(true)
	_assert(lss.is_phrase_beat_guide_on(), "staff_play_phrase enables optional Beat Guide cleanly")
	_assert(LessonSessionScreen.classify_beat_timing(1.05) == "on_beat" and LessonSessionScreen.classify_beat_timing(0.65) == "early", "Play-From-Staff Beat Guide classifies on_beat vs early timing cleanly")
	remove_child(lss)
	lss.free()

	# 5. LessonSummaryView Skills Strengthened, BadgesScreen Memory Card & Sprint SRS Sync
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	AppState.record_skill_attempt("chord_C", "chord", "C Major", true, {"chord": "C"}, MusicTheory.INSTRUMENT_PIANO)
	AppState.record_skill_attempt("note_67", "note", "G4", false, {"midi": 67}, MusicTheory.INSTRUMENT_PIANO)

	var lsv := LessonSummaryView.new()
	add_child(lsv)
	lsv.show_summary({
		"outcome": {"stars": 3, "streak": 2, "new_badges": []},
		"accuracy": 0.95,
		"total_xp": 40,
		"base_gems": 15,
		"session_title": "Chords",
		"session_id": "piano_chords_major",
		"instrument_id": MusicTheory.INSTRUMENT_PIANO,
		"viewport_width": 360.0,
		"session_skills": [
			{"concept_id": "chord_C", "kind": "chord", "label": "C Major", "correct": true, "strength": 0.84},
			{"concept_id": "note_67", "kind": "note", "label": "G4", "correct": false, "strength": 0.32},
		],
	})
	_assert(lsv.get_skills_card() != null and lsv.get_skills_shown().size() == 2, "LessonSummaryView renders Skills Strengthened sub-card with practiced skills")
	remove_child(lsv)
	lsv.free()

	var bs := BadgesScreen.new()
	add_child(bs)
	bs.refresh()
	var msum: Dictionary = bs.get_memory_summary()
	_assert(int(msum.get("total", 0)) >= 2 and int(msum.get("due", 0)) >= 1, "BadgesScreen Memory Strength card summarizes tracked & due SRS skills")
	remove_child(bs)
	bs.free()

	var srs := SightReadingSprintScreen.new()
	add_child(srs)
	srs.refresh()
	_assert(srs.get_mastered_pill_text().begins_with("Mastered:"), "SightReadingSprintScreen displays live Mastered Notes HUD pill")
	remove_child(srs)
	srs.free()

	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()


func _test_wave3_karaoke_composer_studio_tools() -> void:
	print("-- Testing Wave 3 (Karaoke Phrase Looper, 3-Step Vocal Warm-Up, Composer Scale-Lock & Studio Drone/Metronome) --")
	var saved_data: Dictionary = AppState.data.duplicate(true)
	var saved_muted: bool = AudioEngine.is_muted()
	AudioEngine.set_muted(true)

	# 1. Karaoke Phrase Looper
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	var kar := KaraokeScreen.new()
	add_child(kar)
	_assert(kar.get_phrase_count() >= 2, "KaraokeScreen splits active chart into >= 2 musical phrases")
	kar.set_phrase_loop(true, 0)
	_assert(kar.is_phrase_loop_active() and kar.get_active_phrase_index() == 0, "KaraokeScreen activates Phrase Loop on phrase 0")
	kar.step_phrase(1)
	_assert(kar.get_active_phrase_index() == 1, "KaraokeScreen phrase stepper advances cleanly to phrase 1")
	kar.set_phrase_loop(false)
	_assert(not kar.is_phrase_loop_active(), "KaraokeScreen turns Phrase Loop OFF cleanly")
	remove_child(kar)
	kar.free()

	# 2. Daily Pitch 3-Step Guided Vocal Warm-Up Routine (+25 XP)
	var dp := DailyPitchScreen.new()
	add_child(dp)
	var xp0: int = int(AppState.get_active_profile().get("xp", 0))
	dp.start_guided_warmup()
	_assert(dp.is_guided_warmup_active() and dp.get_warmup_stage() == 1, "DailyPitchScreen starts 3-Step Vocal Warm-Up at stage 1")
	dp.advance_warmup_stage_for_test()
	_assert(dp.get_warmup_stage() == 2, "Guided Warm-Up advances to stage 2 (5-note solfege)")
	dp.advance_warmup_stage_for_test()
	_assert(dp.get_warmup_stage() == 3, "Guided Warm-Up advances to stage 3 (resonance hold)")
	dp.advance_warmup_stage_for_test()
	_assert(not dp.is_guided_warmup_active() and int(AppState.get_active_profile().get("xp", 0)) >= xp0 + 25, "Completing 3-Step Vocal Warm-Up awards +25 XP")
	MicPitchEngine.stop_listening()
	remove_child(dp)
	dp.free()

	# 3. Melody Composer Scale-Lock Glow, Snap to Key & CompositionEvaluator -> Songbook bridge
	var comp := MelodyComposerWidget.new()
	add_child(comp)
	comp.set_snap_to_key(true)
	_assert(comp.is_snap_to_key() and not comp.get_in_scale_pitch_classes().is_empty(), "MelodyComposerWidget enables Snap to Key and exposes in-scale pitch classes")
	var happy_pcs: Array[int] = CompositionEvaluator.get_scale_pitch_classes("happy")
	var snapped_cs: int = CompositionEvaluator.snap_to_scale(61, happy_pcs) # C#4 -> C4 or D4 in C Major
	_assert(snapped_cs == 60 or snapped_cs == 62, "CompositionEvaluator.snap_to_scale snaps C#4 cleanly into C Major (got %d)" % snapped_cs)
	var sb_song: Dictionary = CompositionEvaluator.build_songbook_song("Test Melody", [60, 64, 67, -1, 65, 64, 62, 60], "happy", 96)
	_assert(str(sb_song.get("culture", "")) == "My Composition" and (sb_song.get("notes", []) as Array).size() >= 7 and not (sb_song.get("chords", []) as Array).is_empty(), "CompositionEvaluator.build_songbook_song generates playable Songbook chart with chords & rests")
	comp.steps = [60, 64, 67, -1, 65, 64, 62, 60] as Array[int]
	var built_dict: Dictionary = comp.build_playable_song_dict()
	_assert(built_dict.has("notes") and built_dict.has("key_signature"), "MelodyComposerWidget.build_playable_song_dict() produces valid Songbook dict")
	remove_child(comp)
	comp.free()

	# Verify main.gd wires TheoryScreen.open_composed_song_requested
	var main_ps: PackedScene = load("res://scenes/main.tscn")
	var main_n: Control = main_ps.instantiate() as Control
	add_child(main_n)
	_assert(main_n._theory_screen.has_signal("open_composed_song_requested") and main_n._theory_screen.get_signal_connection_list("open_composed_song_requested").size() >= 1, "Main wires TheoryScreen.open_composed_song_requested to Songbook")
	remove_child(main_n)
	main_n.free()

	# 4. AudioEngine Warm Tonic Drone & PracticeStudioScreen Metronome + Drone Tools Bar
	AudioEngine.stop_all()
	AudioEngine.set_muted(false)
	AudioEngine.start_drone(60, 0.22)
	_assert(AudioEngine.is_drone_active() and AudioEngine.get_drone_midi() == 60, "AudioEngine.start_drone activates sustained C4 tonic drone")
	_assert(AudioEngine.get_active_voice_count() == 0, "AudioEngine tonic drone does not inflate get_active_voice_count()")
	AudioEngine.stop_all()
	_assert(not AudioEngine.is_drone_active() and AudioEngine.get_drone_midi() == -1, "AudioEngine.stop_all() silences tonic drone cleanly")

	var studio := PracticeStudioScreen.new()
	add_child(studio)
	studio.set_studio_metronome(true, 92)
	studio.set_studio_drone(55)
	_assert(studio.is_studio_metronome_on() and studio.get_studio_bpm() == 92 and studio.get_studio_drone_midi() == 55, "PracticeStudioScreen activates metronome (92 BPM) and G3 drone cleanly")
	studio.stop_all()
	_assert(not studio.is_studio_metronome_on() and studio.get_studio_drone_midi() == -1 and not AudioEngine.is_drone_active(), "PracticeStudioScreen.stop_all() cleanly stops both metronome & tonic drone")
	AudioEngine.set_muted(true)
	remove_child(studio)
	studio.free()

	# 5. LessonTeachCard Clickable Note Pills (both Instrument & Voice obeying 3-Tier policy!)
	var tc := LessonTeachCard.new()
	add_child(tc)
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_PIANO)
	tc.configure(
		{"title": "C Major Triad", "body": "Tap each note to hear it!", "midis": [60, 64, 67], "clef": "treble"},
		{"instrument_id": MusicTheory.INSTRUMENT_PIANO, "timbre": "piano"},
		true, false, 1000.0
	)
	_assert(tc.get_note_buttons().size() == 3, "LessonTeachCard builds 3 clickable note pill buttons for C-E-G")
	tc.press_note_pill(1)
	_assert(tc.is_note_pill_lit(1), "Pressing Teach Card note pill highlights and plays that individual note")
	AppState.set_active_instrument(MusicTheory.INSTRUMENT_VOICE)
	tc.configure(
		{"title": "Vocal Do-Mi-Sol", "body": "Tap to hear!", "midis": [60, 64, 67]},
		{"instrument_id": MusicTheory.INSTRUMENT_VOICE, "timbre": "voice"},
		true, true, 360.0
	)
	_assert(tc.get_note_buttons().size() == 3, "Voice LessonTeachCard builds 3 clickable solfege note buttons without a StaffWidget")
	remove_child(tc)
	tc.free()

	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	AudioEngine.set_muted(saved_muted)
	AppState.data = saved_data
	AppState.save_state()
