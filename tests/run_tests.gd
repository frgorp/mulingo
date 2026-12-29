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
	var k_chart := MusicTheory.build_karaoke_chart(MusicTheory.KARAOKE_SONGS[0], "kids")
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
	_assert(profs.size() == 3, "CloudSync merge preserves all 3 distinct kid profiles")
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
				var exs := ExerciseGenerator.generate_for_lesson(lesson, inst, "kids")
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

	var p2: String = str(st.create_profile("Leo", "fox", MusicTheory.INSTRUMENT_VIOLIN, "kids"))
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
