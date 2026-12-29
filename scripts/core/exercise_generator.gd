class_name ExerciseGenerator
extends RefCounted

# Generates structured interactive exercises across all 5 instruments:
#   Piano, Guitar, Violin, Cello, Singing
# Supported exercise types:
#   - "multiple_choice", "piano_find", "piano_chord_build", "guitar_string_find",
#     "guitar_chord_build", "rhythm_tap", "mic_pitch_match", "mic_melody_sing",
#     "bowed_play_along" (Violin/Cello teacher intonation + optional metronome!),
#     "chord_progression" (Piano/Guitar chord combinations trainer!),
#     "scale_play" (Major & Minor scales adapted to active instrument!),
#     "echo_play" (Call-and-Response "Play Back What You Hear" — see generate_echo_play_exercise),
#   + Smart Daily Review spaced-repetition sessions (generate_smart_review_session).


static func generate_for_lesson(
	lesson: Dictionary,
	instrument_id: String,
	vocal_range_id: String = "soprano"
) -> Array[Dictionary]:
	var gen_id: String = str(lesson.get("generator", "basics_high_low"))
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var vrange: Dictionary = MusicTheory.get_vocal_range(vocal_range_id)
	var home: int = int(vrange["home_midi"])

	var gen_mod: InstrumentModule = InstrumentRegistry.find_module_for_generator(gen_id)
	if gen_mod != null:
		var mod_exs: Array[Dictionary] = gen_mod.generate_lesson_exercises(gen_id, home)
		if not mod_exs.is_empty():
			return mod_exs

	match gen_id:
		"basics_high_low":
			return _gen_high_low(timbre)
		"basics_notes":
			return _gen_basics_notes(instrument_id, timbre, home)
		"basics_first_octave":
			return _gen_basics_first_octave(instrument_id, timbre, home)
		"basics_simple_melodies":
			return _gen_basics_simple_melodies(instrument_id, timbre, home)
		"basics_pitch_match":
			return _gen_pitch_match_mix(instrument_id, timbre, home)
		"ear_echo_play":
			return _gen_ear_echo_play(instrument_id, vocal_range_id)
		"world_east_asian":
			return _gen_world_scale_lesson(["chinese_gong", "japanese_hirajoshi", "japanese_yo"], instrument_id, timbre)
		"world_hijaz_raga":
			return _gen_world_scale_lesson(["indian_bhairav", "arabic_hijaz", "spanish_flamenco"], instrument_id, timbre)
		"world_blues_celtic":
			return _gen_world_scale_lesson(["blues_scale", "celtic_dorian", "indian_yaman"], instrument_id, timbre)
		"world_ear_explorer":
			return _gen_world_ear_quiz()
		"scales_major_play":
			return _gen_scale_lesson("major", instrument_id, home)
		"scales_minor_play":
			return _gen_scale_lesson("minor", instrument_id, home)
		"staff_treble_spaces":
			return _gen_staff_notes(
				[65, 69, 72, 76],
				"treble",
				timbre,
				{
					"title": "Meet the Treble Spaces: F – A – C – E",
					"body": "The 4 spaces between the Treble staff lines spell F-A-C-E from bottom to top. Tap Listen to hear them climb!",
					"clef": "treble",
					"midis": [65, 69, 72, 76],
					"key_signature": "C",
					"time_signature": "",
					"rhythm_symbol": "",
					"timbre": timbre,
				}
			)
		"staff_treble_lines":
			return _gen_staff_notes(
				[64, 67, 71, 74, 77],
				"treble",
				timbre,
				{
					"title": "Meet the Treble Lines: E – G – B – D – F",
					"body": "The 5 Treble lines spell Every Good Boy Does Fine from bottom to top. Tap Listen to hear all 5 line notes!",
					"clef": "treble",
					"midis": [64, 67, 71, 74, 77],
					"key_signature": "C",
					"time_signature": "",
					"rhythm_symbol": "",
					"timbre": timbre,
				}
			)
		"staff_play_first_notes":
			return _gen_staff_play_first_notes(instrument_id, timbre, home)
		"staff_bass_basics":
			return _gen_staff_notes(
				[43, 45, 47, 48, 50, 52, 55],
				"bass",
				timbre,
				{
					"title": "Meet the Bass Clef: Low Notes (G – B – D – F – A)",
					"body": "The two Bass Clef dots frame the F3 line! Bass lines are G-B-D-F-A (Good Boys Do Fine Always) and spaces are A-C-E-G.",
					"clef": "bass",
					"midis": [43, 47, 50, 53, 57],
					"key_signature": "C",
					"time_signature": "",
					"rhythm_symbol": "",
					"timbre": timbre,
				}
			)
		"staff_keys_accidentals":
			return _gen_staff_keys_accidentals(instrument_id, timbre)
		"staff_ledger_lines":
			return _gen_staff_ledger_and_grand(timbre, false)
		"multi_oct_range_explorer":
			return _gen_multi_oct_range_explorer(instrument_id, timbre, home)
		"multi_oct_2oct_scales":
			return _gen_multi_oct_2oct_scales(instrument_id, timbre, home)
		"multi_oct_ledger_grand":
			return _gen_staff_ledger_and_grand(timbre, true)
		"multi_oct_wide_intervals":
			return _gen_wide_intervals(timbre)
		"pop_four_chord_formula":
			return _gen_pop_four_chord_formula(instrument_id, timbre, home)
		"pop_grooves_strumming":
			return _gen_pop_grooves_strumming()
		"pop_color_chords":
			return _gen_pop_color_chords(instrument_id, timbre, home)
		"pop_keys_and_capo":
			return _gen_pop_keys_and_capo(timbre)
		"rhythm_values":
			return _gen_rhythm_values()
		"rhythm_rests_ties":
			return _gen_rhythm_rests_ties()
		"rhythm_tap_steady":
			return _gen_rhythm_taps(false)
		"rhythm_tap_groove":
			return _gen_rhythm_taps(true)
		"intervals_steps_skips":
			return _gen_intervals([2, 3, 4], timbre)
		"intervals_fifths_octaves":
			return _gen_intervals([5, 7, 12, 4], timbre)
		"scales_major_minor":
			return _gen_major_minor(timbre)
		"scales_chord_boss":
			return _gen_boss(instrument_id, timbre, home)
		"theory_steps_accidentals":
			return _gen_theory_steps(timbre)
		"theory_moods_major_minor":
			return _gen_theory_moods(timbre)
		"theory_tension_home":
			return _gen_theory_tension(timbre)
		"theory_chords_harmony":
			return _gen_theory_harmony(timbre)
		"compose_happy_sad":
			return _gen_compose_happy_sad()
		"compose_festive_spooky":
			return _gen_compose_festive_spooky()
		_:
			return _gen_high_low(timbre)


static func generate_daily_pitch(
	mode: String, # "mixed", "ear", "mic"
	instrument_id: String,
	vocal_range_id: String = "soprano"
) -> Array[Dictionary]:
	var timbre: String = InstrumentRegistry.get_module(instrument_id).get_timbre()
	var vrange: Dictionary = MusicTheory.get_vocal_range(vocal_range_id)
	var home: int = int(vrange["home_midi"])
	var exs: Array[Dictionary] = []

	if mode == "ear":
		exs.append(_make_high_low_ex(60, 67, timbre))
		exs.append(_make_ear_note_ex(64, [60, 62, 64, 67], timbre))
		exs.append(_make_interval_ex(60, 7, timbre))
		exs.append(_make_ear_note_ex(67, [62, 65, 67, 71], timbre))
		exs.append(_make_major_minor_ex(60, "major", timbre))
		exs.append(_make_interval_ex(62, 4, timbre))
		return exs

	if mode == "mic":
		if instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 64, 66, 67], "Daily Violin Intonation: D – E – F# – G!", false, 72))
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [69, 71, 73, 74], "A-String Intonation Check: A – B – C# – D!", true, 76))
			exs.append(_make_mic_note_ex(69, "Tune your Violin A4 (440 Hz) right into the green zone!", "violin"))
			exs.append(_make_mic_note_ex(62, "Hold open D4 steady!", "violin"))
			exs.append(_make_mic_note_ex(66, "Nail High 2nd finger F#4 on D string!", "violin"))
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 66, 69, 74], "D Major Arpeggio Play-Along!", true, 76))
			return exs
		if instrument_id == MusicTheory.INSTRUMENT_CELLO:
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [43, 45, 47, 48], "Daily Cello Intonation: G – A – B – C!", false, 68))
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 52, 54, 55], "D-String Intonation: D – E – F# – G!", true, 72))
			exs.append(_make_mic_note_ex(57, "Tune Cello A3 right in the green zone!", "cello"))
			exs.append(_make_mic_note_ex(50, "Hold open D3 steady!", "cello"))
			exs.append(_make_mic_note_ex(43, "Resonant open G2 — check your pitch meter!", "cello"))
			exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [48, 52, 55, 60], "C Major Arpeggio Play-Along!", true, 72))
			return exs

		exs.append(_make_mic_note_ex(home, "Warm up! Sing or play %s (%s)" % [MusicTheory.midi_to_full_name(home), MusicTheory.midi_to_solfege(home)], timbre))
		exs.append(_make_mic_note_ex(home + 4, "Match this bright note: %s (%s)" % [MusicTheory.midi_to_full_name(home + 4), MusicTheory.midi_to_solfege(home + 4)], timbre))
		exs.append(_make_mic_note_ex(home + 7, "Climb up to %s (%s)!" % [MusicTheory.midi_to_full_name(home + 7), MusicTheory.midi_to_solfege(home + 7)], timbre))
		exs.append(_make_mic_melody_ex([home, home + 2, home + 4], "Sing Do – Re – Mi along the pitch lane!", "voice"))
		exs.append(_make_mic_melody_ex([home + 4, home + 2, home], "Now glide back down: Mi – Re – Do!", "voice"))
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7], "Sing a bright Major Triad jump!", "voice"))
		return exs

	# Mixed Daily Pitch Training
	exs.append(_make_high_low_ex(62, 57, timbre))
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 64, 66, 67], "Daily Violin Check: Play D – E – F# – G in tune!", false, 72))
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [48, 50, 52, 53], "Daily Cello Check: Play C – D – E – F in tune!", false, 68))
	else:
		exs.append(_make_mic_note_ex(home, "Sing or play this target note into your mic!", timbre))
	exs.append(_make_interval_ex(60, 7, timbre))
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_GUITAR, "two_chord_jam"))
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_UKULELE, "two_chord_jam"))
	elif instrument_id == MusicTheory.INSTRUMENT_PIANO:
		exs.append(_make_piano_find_ex(67, "Listen closely & tap this note on the piano!", true))
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		exs.append(_make_major_minor_ex(62, "major", timbre))
	else:
		exs.append(_make_mic_melody_ex([home, home + 2, home + 4], "Vocal Pitch Lane: Sing Do – Re – Mi!", "voice"))
	exs.append(_make_major_minor_ex(65, "minor", timbre))
	exs.append(_make_mic_note_ex(home + 4, "Final Daily Pitch! Hold %s steady!" % MusicTheory.midi_to_full_name(home + 4), timbre))
	return exs


static func generate_sight_reading_sprint(
	instrument_id: String,
	weak_midis: Array = [],
	count: int = 12
) -> Array[Dictionary]:
	var target_count: int = maxi(1, count)
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var clef: String = mod.get_sprint_clef()
	var sprint_range: Vector2i = mod.get_sprint_range()
	var key_sig: String = "D" if instrument_id == MusicTheory.INSTRUMENT_DIZI else "C"
	var prefer_flats: bool = false
	var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
	var ks_acc: Dictionary = ks_info.get("accidentals", {})

	var lo_m: int = mini(sprint_range.x, sprint_range.y)
	var hi_m: int = maxi(sprint_range.x, sprint_range.y)
	var pool: Array[int] = []
	for m in range(lo_m, hi_m + 1):
		var pc: int = posmod(m, 12)
		var in_key: bool = false
		for d in range(7):
			var letter_d: String = str(MusicTheory.DIATONIC_LETTERS[d])
			var sig_alt: int = int(ks_acc.get(letter_d, 0))
			if posmod(int(MusicTheory.DIATONIC_NATURAL_PC[d]) + sig_alt, 12) == pc:
				in_key = true
				break
		if in_key:
			pool.append(m)
	if pool.is_empty():
		pool = [clampi(lo_m, 36, 84)]

	# Sanitize weak_midis into unique playable integers
	var clean_weak: Array[int] = []
	for raw_w in weak_midis:
		var wm: int = int(raw_w)
		if wm >= 24 and wm <= 108 and not clean_weak.has(wm):
			clean_weak.append(wm)

	# Build a fast-paced queue biased toward weak_midis (~60% when available) with no consecutive duplicates
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var selected_midis: Array[int] = []
	var selected_weak_flags: Array[bool] = []
	var weak_cursor: int = 0
	var pool_cursor: int = rng.randi() % pool.size()
	var prev_midi: int = -1

	for i in range(target_count):
		var use_weak: bool = (not clean_weak.is_empty()) and (i % 5 != 1 and i % 5 != 3)
		var picked: int = pool[0]
		if use_weak:
			picked = clean_weak[weak_cursor % clean_weak.size()]
			weak_cursor += 1
			if picked == prev_midi and clean_weak.size() > 1:
				picked = clean_weak[weak_cursor % clean_weak.size()]
				weak_cursor += 1
			elif picked == prev_midi:
				use_weak = false
		if not use_weak:
			var step_skip: int = 1 + (rng.randi() % maxi(1, mini(3, pool.size() - 1)))
			pool_cursor = (pool_cursor + step_skip) % pool.size()
			picked = pool[pool_cursor]
			if picked == prev_midi and pool.size() > 1:
				pool_cursor = (pool_cursor + 1) % pool.size()
				picked = pool[pool_cursor]
		selected_midis.append(picked)
		selected_weak_flags.append(clean_weak.has(picked))
		prev_midi = picked

	var all_letters := ["C", "D", "E", "F", "G", "A", "B"]
	var clef_title: String = "Grand" if clef == "grand" else clef.capitalize()
	var out: Array[Dictionary] = []

	for i in range(selected_midis.size()):
		var m: int = selected_midis[i]
		var correct_name: String = MusicTheory.midi_to_note_name(m)
		var choices: Array[String] = [correct_name]
		for raw_c in all_letters:
			var c_str: String = str(raw_c)
			if c_str != correct_name and choices.size() < 4:
				choices.append(c_str)
		var shift: int = (i + m) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		out.append({
			"type": "sight_read_note",
			"prompt": "Sight-Read Sprint: Name or play this %s Staff note!" % clef_title,
			"hint": "Read the note's line or space position in classic black ink!",
			"target_midi": m,
			"note_name": correct_name,
			"full_name": MusicTheory.midi_to_full_name(m),
			"solfege": MusicTheory.midi_to_solfege(m),
			"clef": clef,
			"staff_clef": clef,
			"staff_midis": [m],
			"key_signature": key_sig,
			"prefer_flats": prefer_flats,
			"force_black_ink": true,
			"is_weak_review": selected_weak_flags[i],
			"instrument_id": instrument_id,
			"timbre": timbre,
			"audio_note": m,
			"choices": rotated,
			"correct_index": rotated.find(correct_name),
		})
	return out


# --- Lesson Generators ---

static func _gen_high_low(timbre: String) -> Array[Dictionary]:
	return [
		_make_high_low_ex(60, 69, timbre),
		_make_high_low_ex(71, 60, timbre),
		_make_high_low_ex(58, 65, timbre),
		_make_high_low_ex(67, 62, timbre),
		_make_high_low_ex(60, 72, timbre),
	]


static func _gen_basics_notes(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		return [
			_make_guitar_string_ex(0, "Tap the thickest string: Low E!"),
			_make_guitar_string_ex(1, "Now pluck the A string (2nd from left)!"),
			_make_guitar_string_ex(2, "Pluck the warm open D string!"),
			_make_guitar_string_ex(3, "Pluck the open G string!"),
			_make_guitar_string_ex(5, "Tap the thinnest, highest string: High e!"),
		]
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var direct_gen_map: Dictionary = {
		MusicTheory.INSTRUMENT_UKULELE: "ukulele_strings",
		MusicTheory.INSTRUMENT_VIOLIN: "violin_open_strings",
		MusicTheory.INSTRUMENT_CELLO: "cello_open_strings",
		MusicTheory.INSTRUMENT_FLUTE: "flute_first_notes",
		MusicTheory.INSTRUMENT_DIZI: "dizi_open_holes",
		MusicTheory.INSTRUMENT_TRUMPET: "trumpet_valve_basics",
	}
	if direct_gen_map.has(instrument_id):
		var delegated: Array[Dictionary] = mod.generate_lesson_exercises(str(direct_gen_map[instrument_id]), home)
		if not delegated.is_empty():
			return delegated
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return [
			_make_mic_note_ex(home, "Sing 'Do' (%s) — watch the Pitch Meter turn green!" % MusicTheory.midi_to_full_name(home), "voice"),
			_make_mic_note_ex(home + 2, "Now step up to 'Re' (%s)!" % MusicTheory.midi_to_full_name(home + 2), "voice"),
			_make_mic_note_ex(home + 4, "Bright 'Mi' (%s) — hold it steady!" % MusicTheory.midi_to_full_name(home + 4), "voice"),
			_make_mic_melody_ex([home, home + 2, home + 4], "Put them together: Sing Do – Re – Mi!", "voice"),
		]
	if instrument_id == MusicTheory.INSTRUMENT_PIANO:
		return [
			_make_piano_find_ex(60, "Find Middle C (Red Do) on the piano!", false),
			_make_piano_find_ex(62, "Find D (Orange Re) — right between the 2 black keys!", false),
			_make_piano_find_ex(64, "Find E (Yellow Mi) on the keyboard!", false),
			_make_piano_find_ex(67, "Find G (Teal Sol) on the piano!", false),
			_make_piano_find_ex(65, "Mystery Ear Note! Listen and tap the matching key!", true),
		]

	# Custom registered InstrumentModule fallback
	var dname: String = mod.get_display_name()
	var pool: Array[int] = mod.get_basics_notes_pool(home)
	if pool.size() < 4:
		var sr: Vector2i = mod.get_sprint_range()
		var base_m: int = clampi(sr.x, 36, 72)
		pool = [base_m, base_m + 2, base_m + 4, base_m + 5, base_m + 7]
	var clef: String = mod.get_default_clef()
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		return [
			_make_mic_note_ex(pool[0], "%s: Hold %s (%s) steady!" % [dname, MusicTheory.midi_to_full_name(pool[0]), MusicTheory.midi_to_solfege(pool[0])], timbre),
			_make_mic_note_ex(pool[1], "%s: Step up to %s (%s)!" % [dname, MusicTheory.midi_to_full_name(pool[1]), MusicTheory.midi_to_solfege(pool[1])], timbre),
			_make_mic_note_ex(pool[2], "%s: Match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(pool[2]), MusicTheory.midi_to_solfege(pool[2])], timbre),
			_make_mic_melody_ex([pool[0], pool[1], pool[2]], "%s: Play Do – Re – Mi in order!" % dname, timbre),
		]
	return [
		_make_mic_note_ex(pool[0], "%s Basics: Hear & match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(pool[0]), MusicTheory.midi_to_solfege(pool[0])], timbre),
		_make_mic_note_ex(pool[1], "%s Basics: Play %s (%s) cleanly!" % [dname, MusicTheory.midi_to_full_name(pool[1]), MusicTheory.midi_to_solfege(pool[1])], timbre),
		_make_mic_note_ex(pool[2], "%s Basics: Match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(pool[2]), MusicTheory.midi_to_solfege(pool[2])], timbre),
		_make_ear_note_ex(pool[mini(3, pool.size() - 1)], pool.slice(0, mini(4, pool.size())), timbre, clef),
	]


static func _get_first_octave_root(instrument_id: String, home: int) -> int:
	match instrument_id:
		MusicTheory.INSTRUMENT_PIANO:
			return 60 # C4 - C5
		MusicTheory.INSTRUMENT_GUITAR:
			return 48 # C3 - C4 (open position frets 0-3)
		MusicTheory.INSTRUMENT_UKULELE:
			return 60 # C4 - C5 (open position frets 0-3)
		MusicTheory.INSTRUMENT_VIOLIN:
			return 62 # D4 - D5 (D & A strings 1st position)
		MusicTheory.INSTRUMENT_CELLO:
			return 48 # C3 - C4 (1st position)
		MusicTheory.INSTRUMENT_FLUTE:
			return 67 # G4 - G5 (comfortable starter register)
		MusicTheory.INSTRUMENT_DIZI:
			return 74 # D5 - D6 (D-key Dizi home octave)
		MusicTheory.INSTRUMENT_TRUMPET:
			return 58 # Concert Bb3 - Bb4 (written C4 - C5)
		MusicTheory.INSTRUMENT_VOICE:
			return home
		_:
			var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
			return mod.get_scale_root_midi("major", false)


static func _make_instrument_phrase_ex(
	instrument_id: String,
	notes: Array,
	prompt: String,
	timbre: String,
	bpm: int = 72
) -> Dictionary:
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return _make_bowed_ex(instrument_id, notes, prompt, false, bpm)
	if instrument_id == MusicTheory.INSTRUMENT_FLUTE or instrument_id == MusicTheory.INSTRUMENT_DIZI or instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		return _make_wind_brass_ex(instrument_id, notes, prompt)
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return _make_mic_melody_ex(notes, prompt, "voice")
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		return _make_mic_melody_ex(notes, prompt, timbre)
	return _make_scale_play_ex(instrument_id, notes, prompt, "major")


# Unit 1 Lesson 2: Hands-on First Octave Mastery (step-by-step lower 5 -> upper 4 -> full octave up & down!)
static func _gen_basics_first_octave(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var dname: String = mod.get_display_name()
	var root: int = _get_first_octave_root(instrument_id, home)
	var asc: Array[int] = MusicTheory.get_scale_midis(root, "major", false)
	var up_down: Array[int] = MusicTheory.get_scale_midis(root, "major", true)
	var lower_five: Array[int] = asc.slice(0, 5)
	var upper_four: Array[int] = asc.slice(4, 8)
	var r_lo: String = MusicTheory.midi_to_full_name(asc[0])
	var r_mid: String = MusicTheory.midi_to_full_name(asc[4])
	var r_hi: String = MusicTheory.midi_to_full_name(asc[7])
	return [
		_make_instrument_phrase_ex(
			instrument_id,
			lower_five,
			"%s First Octave (Part 1): Climb the first 5 notes (%s -> %s)!" % [dname, r_lo, r_mid],
			timbre,
			68
		),
		_make_instrument_phrase_ex(
			instrument_id,
			upper_four,
			"%s First Octave (Part 2): Climb from %s up to high %s!" % [dname, r_mid, r_hi],
			timbre,
			68
		),
		_make_instrument_phrase_ex(
			instrument_id,
			asc,
			"%s Full First Octave: Play all 8 notes from %s to %s!" % [dname, r_lo, r_hi],
			timbre,
			72
		),
		_make_instrument_phrase_ex(
			instrument_id,
			up_down,
			"%s First Octave Mastery: Climb Up to %s and Walk Back Home to %s!" % [dname, r_hi, r_lo],
			timbre,
			74
		),
	]


# Unit 1 Lesson 3: Play Simple Beginner Melodies right inside the instrument's first octave!
static func _gen_basics_simple_melodies(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var dname: String = mod.get_display_name()
	var root: int = _get_first_octave_root(instrument_id, home)
	var sc: Array[int] = MusicTheory.get_scale_midis(root, "major", false)
	# Scale degrees: 0=Do, 1=Re, 2=Mi, 3=Fa, 4=Sol, 5=La, 6=Ti, 7=High Do
	var hot_cross: Array[int] = [sc[2], sc[1], sc[0], sc[2], sc[1], sc[0]]
	var mary_lamb: Array[int] = [sc[2], sc[1], sc[0], sc[1], sc[2], sc[2], sc[2]]
	var twinkle: Array[int] = [sc[0], sc[0], sc[4], sc[4], sc[5], sc[5], sc[4]]
	var ode_joy: Array[int] = [sc[2], sc[2], sc[3], sc[4], sc[4], sc[3], sc[2], sc[1], sc[0]]
	return [
		_make_instrument_phrase_ex(
			instrument_id,
			hot_cross,
			"%s Simple Melody 1: Hot Cross Buns (Mi – Re – Do)!" % dname,
			timbre,
			72
		),
		_make_instrument_phrase_ex(
			instrument_id,
			mary_lamb,
			"%s Simple Melody 2: Mary Had a Little Lamb!" % dname,
			timbre,
			74
		),
		_make_instrument_phrase_ex(
			instrument_id,
			twinkle,
			"%s Simple Melody 3: Twinkle, Twinkle, Little Star!" % dname,
			timbre,
			74
		),
		_make_instrument_phrase_ex(
			instrument_id,
			ode_joy,
			"%s Simple Melody 4: Ode to Joy (First-Octave Finale)!" % dname,
			timbre,
			76
		),
	]


static func _gen_pitch_match_mix(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 64, 66], "Play D – E – F# in tune (watch the teacher pitch meter!)", false, 72),
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [69, 71, 73], "Play A – B – C# on the A string!", false, 72),
			_make_ear_note_ex(69, [62, 66, 69, 74], "violin"),
		]
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [43, 45, 47], "Play G – A – B on the G string in tune!", false, 68),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 52, 54], "Play D – E – F# on the D string!", false, 68),
			_make_ear_note_ex(50, [43, 47, 50, 55], "cello"),
		]
	if not MusicTheory.INSTRUMENTS.has(instrument_id):
		var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
		var pool: Array[int] = mod.get_basics_notes_pool(home)
		if pool.size() < 4:
			var sr: Vector2i = mod.get_sprint_range()
			var base_m: int = clampi(sr.x, 36, 72)
			pool = [base_m, base_m + 2, base_m + 4, base_m + 5, base_m + 7]
		var n0: int = pool[0]
		var n2: int = pool[mini(2, pool.size() - 1)]
		var n4: int = pool[mini(4, pool.size() - 1)]
		var clef: String = mod.get_default_clef()
		var custom_exs: Array[Dictionary] = [
			_make_mic_note_ex(n0, "Play %s into your mic!" % MusicTheory.midi_to_full_name(n0), timbre),
			_make_mic_note_ex(n2, "Can you match %s? Hold it steady!" % MusicTheory.midi_to_full_name(n2), timbre),
			_make_mic_note_ex(n4, "Leap up and match %s!" % MusicTheory.midi_to_full_name(n4), timbre),
			_make_ear_note_ex(pool[mini(3, pool.size() - 1)], pool.slice(0, mini(4, pool.size())), timbre, clef),
		]
		if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			custom_exs.append(_make_mic_melody_ex([n0, n2, n4], "Match the rising triad pattern!", timbre))
		return custom_exs

	var exs: Array[Dictionary] = [
		_make_mic_note_ex(home, "Sing or play %s into your mic!" % MusicTheory.midi_to_full_name(home), timbre),
		_make_mic_note_ex(home + 4, "Can you match %s? Hold it steady!" % MusicTheory.midi_to_full_name(home + 4), timbre),
		_make_mic_note_ex(home + 7, "Leap up and match %s!" % MusicTheory.midi_to_full_name(home + 7), timbre),
		_make_ear_note_ex(65, [60, 64, 65, 69], timbre),
	]
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7], "Sing the rising Do – Mi – Sol pattern!", "voice"))
	return exs


# --- Major & Minor Scales Generator (ALL instruments + custom InstrumentModules!) ---

static func _gen_scale_lesson(scale_id: String, instrument_id: String, home: int) -> Array[Dictionary]:
	var sc_info: Dictionary = MusicTheory.SCALES[scale_id]
	var sc_name: String = str(sc_info["name"])
	var formula: String = str(sc_info["formula"])

	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		var root1 := 62 if scale_id == "major" else 69 # D Major or A Minor
		var root2 := 55 if scale_id == "major" else 62 # G Major or D Minor
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(root1, scale_id, false), "Violin %s (%s): Play ascending in tune!" % [MusicTheory.midi_to_note_name(root1), sc_name], false, 72),
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(root1, scale_id, true), "Violin %s (%s): Up & Down with Metronome!" % [MusicTheory.midi_to_note_name(root1), sc_name], true, 76),
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(root2, scale_id, false), "Challenge Scale: %s %s!" % [MusicTheory.midi_to_note_name(root2), sc_name], true, 74),
		]

	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		var c_root1 := 48 if scale_id == "major" else 45 # C Major or A Minor
		var c_root2 := 43 if scale_id == "major" else 50 # G Major or D Minor
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(c_root1, scale_id, false), "Cello %s (%s): Bow ascending cleanly!" % [MusicTheory.midi_to_note_name(c_root1), sc_name], false, 68),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(c_root1, scale_id, true), "Cello %s (%s): Up & Down with Metronome!" % [MusicTheory.midi_to_note_name(c_root1), sc_name], true, 72),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(c_root2, scale_id, false), "Challenge Scale: %s %s!" % [MusicTheory.midi_to_note_name(c_root2), sc_name], true, 70),
		]

	if instrument_id == MusicTheory.INSTRUMENT_FLUTE:
		var f_root := 62 if scale_id == "major" else 69 # D Major or A Minor
		return [
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, MusicTheory.get_scale_midis(f_root, scale_id, false), "Flute %s %s (%s)" % [MusicTheory.midi_to_note_name(f_root), sc_name, formula]),
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, MusicTheory.get_scale_midis(f_root, scale_id, true), "Flute %s %s Up & Down!" % [MusicTheory.midi_to_note_name(f_root), sc_name]),
			_make_major_minor_ex(62, scale_id, "flute"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		var d_root := 74 if scale_id == "major" else 69 # D5 Major or A4 Minor on D-key Dizi
		return [
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, MusicTheory.get_scale_midis(d_root, scale_id, false), "Dizi %s %s (%s)" % [MusicTheory.midi_to_note_name(d_root), sc_name, formula]),
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, MusicTheory.get_world_scale_midis("chinese_gong", 74, true), "Bonus: Dizi Chinese Pentatonic Scale (Up & Down)!"),
			_make_major_minor_ex(74, scale_id, "dizi"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		var t_root := 58 if scale_id == "major" else 60 # Concert Bb3 Major (Written C4!) or Concert C4 Minor
		return [
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.get_scale_midis(t_root, scale_id, false), "Trumpet %s %s (%s)" % [MusicTheory.midi_to_note_name(t_root), sc_name, formula]),
			_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.get_scale_midis(t_root, scale_id, true), "Trumpet %s %s Up & Down!" % [MusicTheory.midi_to_note_name(t_root), sc_name]),
			_make_major_minor_ex(60, scale_id, "trumpet"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		var asc := MusicTheory.get_scale_midis(home, scale_id, false)
		return [
			_make_mic_melody_ex(asc.slice(0, 5), "Sing the first 5 notes of %s (%s)!" % [sc_name, formula], "voice"),
			_make_mic_melody_ex(asc.slice(4, 8), "Sing the top half of %s up to the Octave!" % sc_name, "voice"),
			_make_mic_melody_ex(asc, "Full 1-Octave %s Sing-Through!" % sc_name, "voice"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		var g_root := 48 if scale_id == "major" else 52 # C3 Major or E3 Minor
		var g_scale := MusicTheory.get_scale_midis(g_root, scale_id, false)
		return [
			_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, g_scale, "Guitar %s %s (%s)" % [MusicTheory.midi_to_note_name(g_root), sc_name, formula], scale_id),
			_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_scale_midis(55 if scale_id == "major" else 57, scale_id, false), "High-String %s %s!" % [MusicTheory.midi_to_note_name(55 if scale_id == "major" else 57), sc_name], scale_id),
			_make_major_minor_ex(60, scale_id, "guitar"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		var u_root := 60 if scale_id == "major" else 69 # C4 Major or A4 Minor
		var u_scale := MusicTheory.get_scale_midis(u_root, scale_id, false)
		return [
			_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, u_scale, "Ukulele %s %s (%s)!" % [MusicTheory.midi_to_note_name(u_root), sc_name, formula], scale_id),
			_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, MusicTheory.get_scale_midis(60, scale_id, false), "Play %s %s on Ukulele frets!" % [MusicTheory.midi_to_note_name(60), sc_name], scale_id),
			_make_major_minor_ex(60, scale_id, "ukulele"),
		]

	if instrument_id == MusicTheory.INSTRUMENT_PIANO:
		var p_root1 := 60 if scale_id == "major" else 69 # C Major or A Minor (all white keys first!)
		var p_root2 := 62 if scale_id == "major" else 62 # D Major / D Minor
		if p_root1 == 69:
			p_root1 = 60 # keep within PianoWidget range C4-E5 using C Minor or D Minor (62)
			if scale_id == "minor":
				p_root1 = 62 # D Natural Minor (D4..D5) fits C4..E5 cleanly!
				p_root2 = 64 # E Natural Minor (E4..E5) fits C4..E5 cleanly!
		else:
			p_root2 = 62 # D Major (D4..D5)
		return [
			_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(p_root1, scale_id, false), "Play the %s %s ascending (%s)!" % [MusicTheory.midi_to_note_name(p_root1), sc_name, formula], scale_id),
			_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(p_root1, scale_id, true), "Now play %s %s Up AND Down!" % [MusicTheory.midi_to_note_name(p_root1), sc_name], scale_id),
			_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(p_root2, scale_id, false), "Bonus Key: Play the %s %s!" % [MusicTheory.midi_to_note_name(p_root2), sc_name], scale_id),
		]

	# Custom registered InstrumentModule fallback
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var dname: String = mod.get_display_name()
	var c_root: int = mod.get_scale_root_midi(scale_id, false)
	var c_asc: Array[int] = MusicTheory.get_scale_midis(c_root, scale_id, false)
	var c_ud: Array[int] = MusicTheory.get_scale_midis(c_root, scale_id, true)
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		return [
			_make_mic_melody_ex(c_asc.slice(0, 5), "%s: Match the first 5 notes of %s (%s)!" % [dname, sc_name, formula], timbre),
			_make_mic_melody_ex(c_asc.slice(4, 8), "%s: Climb the top half of %s!" % [dname, sc_name], timbre),
			_make_mic_melody_ex(c_asc, "%s: Full 1-Octave %s!" % [dname, sc_name], timbre),
		]
	return [
		_make_scale_play_ex(instrument_id, c_asc, "%s %s %s (%s)!" % [dname, MusicTheory.midi_to_note_name(c_root), sc_name, formula], scale_id),
		_make_scale_play_ex(instrument_id, c_ud, "%s %s %s Up & Down!" % [dname, MusicTheory.midi_to_note_name(c_root), sc_name], scale_id),
		_make_major_minor_ex(c_root, scale_id, timbre),
	]


# --- Staff / Rhythm / Intervals / Boss ---


static func _gen_staff_notes(midis: Array, clef: String, timbre: String, teach_card: Dictionary = {}) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	var all_choices := ["C", "D", "E", "F", "G", "A", "B"]
	for i in range(mini(5, midis.size())):
		var m: int = int(midis[i])
		var correct := MusicTheory.midi_to_note_name(m)
		var choices: Array[String] = [correct]
		for raw_c in all_choices:
			var c: String = str(raw_c)
			if c != correct and choices.size() < 4:
				choices.append(c)
		var shift: int = (i + m) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		var correct_idx := rotated.find(correct)
		var hint := "Treble spaces spell F-A-C-E; lines are E-G-B-D-F." if clef == "treble" else "Bass lines are G-B-D-F-A; spaces are A-C-E-G."
		var ex: Dictionary = {
			"type": "multiple_choice",
			"prompt": "Which note is shown on the %s staff?" % clef.capitalize(),
			"hint": hint,
			"staff_clef": clef,
			"staff_midis": [m],
			"key_signature": "C",
			"force_black_ink": true,
			"audio_note": m,
			"timbre": timbre,
			"choices": rotated,
			"correct_index": correct_idx,
		}
		if i == 0 and not teach_card.is_empty():
			ex["teach_card"] = teach_card
		exs.append(ex)
	return exs


static func _make_staff_play_phrase_ex(
	instrument_id: String,
	timbre: String,
	clef: String,
	key_sig: String,
	time_sig: String,
	notes: Array,
	durations: Array,
	prompt: String,
	hint: String,
	prefer_flats: bool = false,
	teach_card: Dictionary = {}
) -> Dictionary:
	var clean_notes: Array[int] = []
	for raw_n in notes:
		clean_notes.append(int(raw_n))
	var clean_durs: Array[float] = []
	for i in range(clean_notes.size()):
		var d: float = float(durations[i]) if i < durations.size() else 1.0
		clean_durs.append(d)
	var ex: Dictionary = {
		"type": "staff_play_phrase",
		"prompt": prompt,
		"hint": hint,
		"clef": clef,
		"staff_clef": clef,
		"key_signature": key_sig,
		"time_signature": time_sig,
		"prefer_flats": prefer_flats,
		"notes": clean_notes,
		"target_midis": clean_notes,
		"audio_melody": clean_notes,
		"durations": clean_durs,
		"force_black_ink": true,
		"instrument_id": instrument_id,
		"timbre": timbre,
	}
	if not teach_card.is_empty():
		ex["teach_card"] = teach_card
	return ex


static func _gen_staff_play_first_notes(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var clef: String = "treble"
	var key_sig: String = "C"
	var prefer_flats: bool = false
	var intro_midis: Array[int] = [60, 62, 64, 65, 67]
	var phrases: Array[Dictionary] = [
		{"notes": [60, 62, 64], "durs": [1.0, 1.0, 2.0], "prompt": "Read & Play from the Staff: Step up C – D – E!"},
		{"notes": [64, 62, 60], "durs": [1.0, 1.0, 2.0], "prompt": "Hot Cross Buns from Black-Ink Staff: Play E – D – C!"},
		{"notes": [64, 64, 65, 67], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Opening: Read & play E – E – F – G!"},
		{"notes": [67, 65, 64, 62, 60], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Melody Walk Home: Read G – F – E – D – C!"},
	]
	var teach_title: String = "Read & Play Your First 5 Staff Notes (C – D – E – F – G)"
	var teach_body: String = "Watch how notes alternate Line → Space → Line → Space as they climb! Read the black-ink noteheads from left to right and tap Listen first."

	match instrument_id:
		MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE:
			pass
		MusicTheory.INSTRUMENT_CELLO:
			clef = "bass"
			intro_midis = [48, 50, 52, 53, 55]
			phrases = [
				{"notes": [48, 50, 52], "durs": [1.0, 1.0, 2.0], "prompt": "Bass Staff Play-Along: Step up C3 – D3 – E3!"},
				{"notes": [52, 50, 48], "durs": [1.0, 1.0, 2.0], "prompt": "Hot Cross Buns in Bass Clef: Play E3 – D3 – C3!"},
				{"notes": [52, 52, 53, 55], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Opening in Bass Clef: E3 – E3 – F3 – G3!"},
				{"notes": [55, 53, 52, 50, 48], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Bass Walk Home: G3 – F3 – E3 – D3 – C3!"},
			]
			teach_title = "Read & Play Your First 5 Bass Staff Notes (C3 – G3)"
			teach_body = "C3 sits in the 2nd Bass space, D3 on the middle line, then E3, F3, and G3 climb right up! Read the black-ink notes left to right."
		MusicTheory.INSTRUMENT_VIOLIN:
			intro_midis = [62, 64, 65, 67, 69]
			phrases = [
				{"notes": [62, 64, 65], "durs": [1.0, 1.0, 2.0], "prompt": "Violin Staff Reading: Play D4 – E4 – F4 from the staff!"},
				{"notes": [65, 64, 62], "durs": [1.0, 1.0, 2.0], "prompt": "Step Down on D String: Read & play F4 – E4 – D4!"},
				{"notes": [64, 64, 65, 67], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Motif on Violin: Read E4 – E4 – F4 – G4!"},
				{"notes": [69, 67, 65, 64, 62], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "D-to-A Staff Walk Home: A4 – G4 – F4 – E4 – D4!"},
			]
			teach_title = "Read & Play Your First 5 Violin Staff Notes (D4 – A4)"
			teach_body = "D4 sits right below the bottom line, E4 is Line 1, F4 is Space 1, G4 is Line 2, and A4 is Space 2! Read the black-ink notes left to right."
		MusicTheory.INSTRUMENT_FLUTE:
			intro_midis = [67, 69, 71, 72, 74]
			phrases = [
				{"notes": [67, 69, 71], "durs": [1.0, 1.0, 2.0], "prompt": "Flute Staff Reading: Step up G4 – A4 – B4!"},
				{"notes": [71, 69, 67], "durs": [1.0, 1.0, 2.0], "prompt": "Hot Cross Buns on Flute: Read B4 – A4 – G4!"},
				{"notes": [71, 71, 72, 74], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Motif on Flute: Read B4 – B4 – C5 – D5!"},
				{"notes": [74, 72, 71, 69, 67], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Flute Walk Home: D5 – C5 – B4 – A4 – G4!"},
			]
			teach_title = "Read & Play Your First 5 Flute Staff Notes (G4 – D5)"
			teach_body = "G4 sits on Line 2 (where the Treble Clef curls!), A4 is Space 2, B4 is the middle line, C5 is Space 3, and D5 is Line 4."
		MusicTheory.INSTRUMENT_DIZI:
			key_sig = "D"
			intro_midis = [74, 76, 78, 79, 81]
			phrases = [
				{"notes": [74, 76, 78], "durs": [1.0, 1.0, 2.0], "prompt": "Dizi Staff Reading (Key of D): Play D5 – E5 – F#5 (Do–Re–Mi)!"},
				{"notes": [78, 76, 74], "durs": [1.0, 1.0, 2.0], "prompt": "Step Down on Dizi: Read F#5 – E5 – D5 (Mi–Re–Do)!"},
				{"notes": [78, 78, 79, 81], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Motif on Dizi: Read F#5 – F#5 – G5 – A5!"},
				{"notes": [81, 79, 78, 76, 74], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Dizi Walk Home: A5 – G5 – F#5 – E5 – D5!"},
			]
			teach_title = "Read & Play Your First 5 Dizi Staff Notes (D5 – A5)"
			teach_body = "In Key of D (2 sharps: F# and C#), D5 is Line 4, E5 is Space 4, F#5 is the top line, G5 sits on top, and A5 is the first ledger line!"
		MusicTheory.INSTRUMENT_TRUMPET:
			key_sig = "Bb"
			prefer_flats = true
			intro_midis = [58, 60, 62, 63, 65]
			phrases = [
				{"notes": [58, 60, 62], "durs": [1.0, 1.0, 2.0], "prompt": "Trumpet Staff Reading (Key of Bb): Play Bb3 – C4 – D4!"},
				{"notes": [62, 60, 58], "durs": [1.0, 1.0, 2.0], "prompt": "Hot Cross Buns on Trumpet: Read D4 – C4 – Bb3!"},
				{"notes": [62, 62, 63, 65], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Motif on Trumpet: Read D4 – D4 – Eb4 – F4!"},
				{"notes": [65, 63, 62, 60, 58], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Trumpet Walk Home: F4 – Eb4 – D4 – C4 – Bb3!"},
			]
			teach_title = "Read & Play Your First 5 Trumpet Notes (Bb3 – F4)"
			teach_body = "Read each black-ink note on the staff in Key of Bb (2 flats: Bb and Eb) and match your 3 brass valves + breath!"
		MusicTheory.INSTRUMENT_VOICE:
			if home <= 52:
				clef = "bass"
				intro_midis = [48, 50, 52, 53, 55]
				phrases = [
					{"notes": [48, 50, 52], "durs": [1.0, 1.0, 2.0], "prompt": "Read & Sing from Bass Staff: Do – Re – Mi (C3 – D3 – E3)!"},
					{"notes": [52, 50, 48], "durs": [1.0, 1.0, 2.0], "prompt": "Read & Sing Down: Mi – Re – Do (E3 – D3 – C3)!"},
					{"notes": [52, 52, 53, 55], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Singing Motif: E3 – E3 – F3 – G3!"},
					{"notes": [55, 53, 52, 50, 48], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note Scale Walk Home: Sol – Fa – Mi – Re – Do!"},
				]
		_:
			var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
			clef = mod.get_default_clef()
			var pool: Array[int] = mod.get_basics_notes_pool(home)
			if pool.size() >= 5:
				intro_midis = pool.slice(0, 5)
			else:
				var sr: Vector2i = mod.get_sprint_range()
				var r0: int = clampi(sr.x, 36, 72)
				intro_midis = [r0, r0 + 2, r0 + 4, r0 + 5, r0 + 7]
			var dname: String = mod.get_display_name()
			var n0: int = intro_midis[0]
			var n1: int = intro_midis[1]
			var n2: int = intro_midis[2]
			var n3: int = intro_midis[3]
			var n4: int = intro_midis[4]
			phrases = [
				{"notes": [n0, n1, n2], "durs": [1.0, 1.0, 2.0], "prompt": "%s Staff Reading: Step up %s – %s – %s!" % [dname, MusicTheory.midi_to_full_name(n0), MusicTheory.midi_to_full_name(n1), MusicTheory.midi_to_full_name(n2)]},
				{"notes": [n2, n1, n0], "durs": [1.0, 1.0, 2.0], "prompt": "Step Down on %s: Read & play %s – %s – %s!" % [dname, MusicTheory.midi_to_full_name(n2), MusicTheory.midi_to_full_name(n1), MusicTheory.midi_to_full_name(n0)]},
				{"notes": [n2, n2, n3, n4], "durs": [1.0, 1.0, 1.0, 1.0], "prompt": "Ode to Joy Motif on %s: Read %s – %s – %s – %s!" % [dname, MusicTheory.midi_to_full_name(n2), MusicTheory.midi_to_full_name(n2), MusicTheory.midi_to_full_name(n3), MusicTheory.midi_to_full_name(n4)]},
				{"notes": [n4, n3, n2, n1, n0], "durs": [1.0, 1.0, 1.0, 1.0, 2.0], "prompt": "5-Note %s Walk Home!" % dname},
			]
			teach_title = "Read & Play Your First 5 %s Staff Notes (%s – %s)" % [dname, MusicTheory.midi_to_full_name(n0), MusicTheory.midi_to_full_name(n4)]
			teach_body = "Read each black-ink note on the %s staff from left to right and tap Listen first!" % clef.capitalize()

	var teach_card: Dictionary = {
		"title": teach_title,
		"body": teach_body,
		"clef": clef,
		"midis": intro_midis,
		"key_signature": key_sig,
		"time_signature": "4/4",
		"rhythm_symbol": "",
		"timbre": timbre,
	}

	var exs: Array[Dictionary] = []
	for i in range(phrases.size()):
		var ph: Dictionary = phrases[i]
		var hint_txt: String = "Read each black-ink notehead from left to right — tap Listen if you want to hear the tune first!"
		exs.append(_make_staff_play_phrase_ex(
			instrument_id,
			timbre,
			clef,
			key_sig,
			"4/4",
			ph["notes"],
			ph["durs"],
			str(ph["prompt"]),
			hint_txt,
			prefer_flats,
			teach_card if i == 0 else {}
		))
	return exs


static func _gen_staff_keys_accidentals(instrument_id: String, timbre: String) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var is_bass: bool = (mod.get_default_clef() == "bass")
	var clef: String = "bass" if is_bass else "treble"
	var g_scale_midis: Array[int] = [67, 69, 71, 72, 74, 76, 78, 79]
	if is_bass:
		g_scale_midis = [43, 45, 47, 48, 50, 52, 54, 55]

	var teach_card: Dictionary = {
		"title": "Key Signatures: Sharps (♯), Flats (♭) & Naturals (♮)",
		"body": "A Key Signature right next to the clef changes notes for the whole piece! 1 Sharp (♯) = G Major (every F is F#). 1 Flat (♭) = F Major (every B is Bb). A Natural sign (♮) cancels a sharp or flat!",
		"clef": clef,
		"midis": g_scale_midis,
		"key_signature": "G",
		"time_signature": "4/4",
		"rhythm_symbol": "",
		"timbre": timbre,
	}

	var phrase_key: String = "G"
	var phrase_flats: bool = false
	var phrase_notes: Array[int] = [62, 64, 66, 67]
	var phrase_prompt: String = "Play in G Major (1♯): Read D – E – F# – G from the staff!"
	var phrase_hint: String = "Remember the 1 Sharp in G Major — the note on the F space is played as F#!"
	if is_bass:
		phrase_notes = [50, 52, 54, 55]
		phrase_prompt = "Play in G Major (1♯ Bass Clef): Read D3 – E3 – F#3 – G3!"
	elif instrument_id == MusicTheory.INSTRUMENT_DIZI:
		phrase_notes = [74, 76, 78, 79]
		phrase_prompt = "Play in G Major (1♯ on Dizi): Read D5 – E5 – F#5 – G5!"
	elif instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		phrase_key = "F"
		phrase_flats = true
		phrase_notes = [65, 67, 69, 70]
		phrase_prompt = "Play in F Major (1♭ on Trumpet): Read F4 – G4 – A4 – Bb4!"
		phrase_hint = "Watch the 1 Flat in F Major — the note on the B line is played as Bb!"

	return [
		{
			"type": "multiple_choice",
			"prompt": "Look at this Key Signature with 1 Sharp (♯ on the F line). Which key is it?",
			"hint": "1 Sharp on F means G Major — every F in the piece automatically becomes F#!",
			"staff_clef": clef,
			"staff_midis": [54] if is_bass else [66],
			"key_signature": "G",
			"time_signature": "4/4",
			"prefer_flats": false,
			"force_black_ink": true,
			"audio_melody": g_scale_midis,
			"timbre": timbre,
			"choices": [
				"G Major (every F is F#)",
				"C Major (no sharps or flats)",
				"F Major (every B is Bb)",
				"Bb Major (Bb and Eb)",
			],
			"correct_index": 0,
			"teach_card": teach_card,
		},
		{
			"type": "multiple_choice",
			"prompt": "This staff is in F Major (1 Flat ♭ on the B line). What pitch do you play for a note on the B line?",
			"hint": "The flat in the F Major key signature lowers every B down 1 half-step to Bb!",
			"staff_clef": clef,
			"staff_midis": [46] if is_bass else [70],
			"key_signature": "F",
			"prefer_flats": true,
			"force_black_ink": true,
			"audio_note": 46 if is_bass else 70,
			"timbre": timbre,
			"choices": ["B Natural", "Bb (B-Flat!)", "F# (F-Sharp)", "C Natural"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "Many pop, jazz, and brass songs use Bb Major (2 Flats ♭). Which TWO notes are flat in Bb Major?",
			"hint": "Order of flats starts B – E – A – D, so 2 flats are always Bb and Eb!",
			"staff_clef": clef,
			"staff_midis": [46, 51] if is_bass else [70, 75],
			"key_signature": "Bb",
			"prefer_flats": true,
			"force_black_ink": true,
			"audio_melody": [46, 48, 50, 51, 53] if is_bass else [70, 72, 74, 75, 77],
			"timbre": timbre,
			"choices": ["F# and C#", "Bb and Eb", "Ab and Db", "C# and G#"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "In G Major (1♯ F#), you spot a Natural sign (♮) right before an F note! What does it tell you?",
			"hint": "A Natural sign (♮) cancels the sharp or flat for the rest of that bar!",
			"staff_clef": clef,
			"staff_midis": [54, 53] if is_bass else [66, 65],
			"key_signature": "G",
			"prefer_flats": false,
			"force_black_ink": true,
			"audio_melody": [54, 53] if is_bass else [66, 65],
			"timbre": timbre,
			"choices": [
				"Play F Natural (cancels the F#)",
				"Play it an octave higher",
				"Skip the note as a rest",
				"Play F# twice as loud",
			],
			"correct_index": 0,
		},
		_make_staff_play_phrase_ex(
			instrument_id,
			timbre,
			clef,
			phrase_key,
			"4/4",
			phrase_notes,
			[1.0, 1.0, 1.0, 2.0],
			phrase_prompt,
			phrase_hint,
			phrase_flats
		),
	]


static func _gen_rhythm_values() -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "How many beats does a Quarter Note get in 4/4 time?",
			"hint": "Think of steady footsteps: 1 - 2 - 3 - 4!",
			"rhythm_symbol": "quarter",
			"choices": ["1 beat", "2 beats", "4 beats", "Half a beat"],
			"correct_index": 0,
			"teach_card": {
				"title": "Beat Values: Whole, Half, Quarter & Eighth Notes",
				"body": "Every note shape tells you how long to hold a beat: Whole = 4 beats, Half = 2 beats, Quarter = 1 beat, and Two Eighth Notes = 1 beat (ti-ti)!",
				"clef": "treble",
				"midis": [60, 60, 60, 60],
				"key_signature": "C",
				"time_signature": "4/4",
				"rhythm_symbol": "quarter",
				"timbre": "piano",
			},
		},
		{
			"type": "multiple_choice",
			"prompt": "How many beats does a Half Note hold?",
			"hint": "A Half Note is hollow with a stem — twice as long as a quarter note!",
			"rhythm_symbol": "half",
			"choices": ["1 beat", "2 beats", "3 beats", "4 beats"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "How many beats does a Whole Note hold?",
			"hint": "It fills the WHOLE 4-beat measure!",
			"rhythm_symbol": "whole",
			"choices": ["2 beats", "3 beats", "4 beats", "8 beats"],
			"correct_index": 2,
		},
		{
			"type": "multiple_choice",
			"prompt": "Two Eighth Notes together equal how many beats?",
			"hint": "Half + Half = 1 full beat (ti-ti)!",
			"rhythm_symbol": "eighth_pair",
			"choices": ["1 beat", "2 beats", "3 beats", "4 beats"],
			"correct_index": 0,
		},
	]


static func _gen_rhythm_rests_ties() -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "You spot this Quarter Rest in sheet music. How many beats do you stay silent?",
			"hint": "A Quarter Rest equals 1 silent beat — whisper 'Shh!' inside your head!",
			"rhythm_symbol": "quarter_rest",
			"choices": ["1 silent beat", "2 silent beats", "4 silent beats", "Play twice as fast"],
			"correct_index": 0,
			"teach_card": {
				"title": "Rests, Dotted Notes & Pop Syncopation",
				"body": "Silence gives music its groove! A Quarter Rest = 1 silent beat, a Half Rest = 2 silent beats (sits like a hat on line 3), and a Dot adds HALF of a note's beats (Dotted Half = 3 beats)!",
				"clef": "treble",
				"midis": [60, -1, 64, -1],
				"key_signature": "C",
				"time_signature": "4/4",
				"rhythm_symbol": "quarter_rest",
				"timbre": "piano",
			},
		},
		{
			"type": "multiple_choice",
			"prompt": "This Half Rest sits on top of the middle line like a tiny hat. How many silent beats is it?",
			"hint": "Just like a Half Note holds 2 beats of sound, a Half Rest holds 2 beats of silence!",
			"rhythm_symbol": "half_rest",
			"choices": ["1 beat", "2 beats", "3 beats", "4 beats"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "A dot after a note adds HALF its length! How many beats does a Dotted Half Note get?",
			"hint": "Half Note (2 beats) + Dot (1 beat) = 3 beats — the classic 3/4 waltz rhythm!",
			"rhythm_symbol": "dotted_half",
			"choices": ["2 beats", "3 beats", "4 beats", "1.5 beats"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "Look at the three accidental symbols (♯, ♭, ♮). Which symbol CANCELS a sharp or flat?",
			"hint": "Sharp (♯) raises, Flat (♭) lowers, and Natural (♮) resets the note back to plain!",
			"rhythm_symbol": "sharp_flat_natural",
			"choices": ["Sharp (♯)", "Flat (♭)", "Natural (♮)", "Quarter Rest"],
			"correct_index": 2,
		},
		{
			"type": "rhythm_tap",
			"prompt": "Pop Rest & Syncopation Groove: Tap 1, (REST on 2!), 2-and, 3, 4!",
			"hint": "Keep Beat 2 completely silent, then bounce right onto the 'and' of 2!",
			"bpm": 86,
			"beats": [0.0, 1.5, 2.0, 3.0],
			"rest_beats": [1.0],
			"total_beats": 4.0,
		},
	]


static func _gen_rhythm_taps(advanced: bool) -> Array[Dictionary]:
	if not advanced:
		return [
			{
				"type": "rhythm_tap",
				"prompt": "Tap 4 steady Quarter Beats in time!",
				"hint": "Watch the glowing dots and tap the drum pad on beats 1, 2, 3, 4.",
				"bpm": 84,
				"beats": [0.0, 1.0, 2.0, 3.0],
				"total_beats": 4.0,
			},
			{
				"type": "rhythm_tap",
				"prompt": "Tap two Half Notes (Beat 1 and Beat 3)!",
				"hint": "Tap on 1, rest on 2, tap on 3, rest on 4.",
				"bpm": 88,
				"beats": [0.0, 2.0],
				"total_beats": 4.0,
			},
			{
				"type": "rhythm_tap",
				"prompt": "Tap Quarter – Quarter – Half (Beats 1, 2, 3)!",
				"hint": "Tap, tap, hold!",
				"bpm": 88,
				"beats": [0.0, 1.0, 2.0],
				"total_beats": 4.0,
			},
		]
	return [
		{
			"type": "rhythm_tap",
			"prompt": "Tap the Double-Beat Groove: 1, 2, 3-and, 4!",
			"hint": "Quick double-tap on beat 3!",
			"bpm": 86,
			"beats": [0.0, 1.0, 2.0, 2.5, 3.0],
			"total_beats": 4.0,
		},
		{
			"type": "rhythm_tap",
			"prompt": "Pop Clap Pattern: 1, 2-and, 3, 4!",
			"hint": "Feel the bounce right after beat 2!",
			"bpm": 88,
			"beats": [0.0, 1.0, 1.5, 2.0, 3.0],
			"total_beats": 4.0,
		},
		{
			"type": "rhythm_tap",
			"prompt": "Rhythm Boss: 1-and, 2, 3-and, 4!",
			"hint": "Ti-ti, Ta, Ti-ti, Ta!",
			"bpm": 84,
			"beats": [0.0, 0.5, 1.0, 2.0, 2.5, 3.0],
			"total_beats": 4.0,
		},
	]


static func _gen_intervals(semis_list: Array, timbre: String) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	var roots := [60, 62, 64, 65, 67]
	for i in range(semis_list.size()):
		exs.append(_make_interval_ex(roots[i % roots.size()], int(semis_list[i]), timbre))
	return exs


static func _gen_major_minor(timbre: String) -> Array[Dictionary]:
	return [
		_make_major_minor_ex(60, "major", timbre),
		_make_major_minor_ex(62, "minor", timbre),
		_make_major_minor_ex(65, "major", timbre),
		_make_major_minor_ex(64, "minor", timbre),
		_make_major_minor_ex(67, "major", timbre),
	]


static func _gen_boss(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var exs: Array[Dictionary] = [
		_make_major_minor_ex(60, "major", timbre),
		_make_interval_ex(60, 7, timbre),
	]
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_GUITAR, "pop_classic"))
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_UKULELE, "pop_classic"))
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(62, "major", false), "Violin Boss: D Major Scale in tune!", true, 78))
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(48, "major", false), "Cello Boss: C Major Scale in tune!", true, 72))
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7, home + 12], "Singing Boss: Full Major Arpeggio to High Do!", "voice"))
	elif instrument_id == MusicTheory.INSTRUMENT_PIANO:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_PIANO, "pop_classic"))
	else:
		var dname: String = mod.get_display_name()
		var root_m: int = mod.get_scale_root_midi("major", false)
		if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			exs.append(_make_mic_melody_ex([root_m, root_m + 4, root_m + 7, root_m + 12], "%s Boss: Full Major Arpeggio!" % dname, timbre))
		else:
			exs.append(_make_scale_play_ex(instrument_id, MusicTheory.get_scale_midis(root_m, "major", false), "%s Boss: %s Major Scale Challenge!" % [dname, MusicTheory.midi_to_note_name(root_m)], "major"))

	var is_bass: bool = (mod.get_default_clef() == "bass")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Read this %s Clef note to win the Boss Trophy!" % ("Bass" if is_bass else "Treble"),
		"hint": "Count lines and spaces carefully!",
		"staff_clef": "bass" if is_bass else "treble",
		"staff_midis": [50 if is_bass else 72],
		"audio_note": 50 if is_bass else 72,
		"timbre": timbre,
		"choices": ["A", "C", "D", "G"],
		"correct_index": 2 if is_bass else 1,
	})
	return exs


# --- Exercise Builders ---

static func _make_high_low_ex(n1: int, n2: int, timbre: String) -> Dictionary:
	return {
		"type": "multiple_choice",
		"prompt": "Listen to two notes! Is the SECOND note Higher or Lower?",
		"hint": "Higher notes sound like birds chirping; lower notes sound like a bear!",
		"audio_melody": [n1, n2],
		"timbre": timbre,
		"choices": ["Higher (Going Up!)", "Lower (Going Down!)"],
		"correct_index": 0 if n2 > n1 else 1,
	}


static func _make_ear_note_ex(target_midi: int, pool: Array, timbre: String, clef: String = "") -> Dictionary:
	var choices: Array[String] = []
	var correct_idx := 0
	for i in range(pool.size()):
		var m := int(pool[i])
		choices.append("%s (%s)" % [MusicTheory.midi_to_note_name(m), MusicTheory.midi_to_solfege(m)])
		if m == target_midi:
			correct_idx = i
	var resolved_clef: String = clef
	if resolved_clef.is_empty():
		var tmod: InstrumentModule = InstrumentRegistry.get_module_by_timbre(timbre)
		resolved_clef = tmod.get_default_clef() if tmod != null else ("bass" if timbre == "cello" else "treble")
	return {
		"type": "multiple_choice",
		"prompt": "Listen carefully! Which note did you hear?",
		"hint": "Tap Listen Again to compare the pitch.",
		"audio_note": target_midi,
		"staff_clef": resolved_clef,
		"staff_midis": [target_midi],
		"timbre": timbre,
		"choices": choices,
		"correct_index": correct_idx,
	}


static func _make_interval_ex(root: int, semitones: int, timbre: String) -> Dictionary:
	var correct_name := MusicTheory.interval_name(semitones)
	var all_semis := [2, 3, 4, 5, 7, 12]
	var choices: Array[String] = [correct_name]
	for s in all_semis:
		var nm := MusicTheory.interval_name(s)
		if nm != correct_name and choices.size() < 4:
			choices.append(nm)
	var shift := (root + semitones) % choices.size()
	var rotated: Array[String] = []
	for k in range(choices.size()):
		rotated.append(choices[(k + shift) % choices.size()])
	return {
		"type": "multiple_choice",
		"prompt": "Listen to this musical jump! What interval is it?",
		"hint": MusicTheory.INTERVALS.get(semitones, {}).get("kid_hint", "Count how far apart the two notes sound!"),
		"audio_melody": [root, root + semitones],
		"staff_clef": "treble",
		"staff_midis": [root, root + semitones],
		"timbre": timbre,
		"choices": rotated,
		"correct_index": rotated.find(correct_name),
	}


static func _make_major_minor_ex(root: int, quality: String, timbre: String) -> Dictionary:
	var midis := [root, root + (4 if quality == "major" else 3), root + 7]
	return {
		"type": "multiple_choice",
		"prompt": "Listen to this chord! Does it sound Major (bright) or Minor (cozy/moody)?",
		"hint": "Major chords feel sunny and triumphant; Minor chords feel gentle or mysterious.",
		"audio_chord": midis,
		"timbre": timbre,
		"choices": ["Major (Bright & Happy)", "Minor (Cozy & Moody)"],
		"correct_index": 0 if quality == "major" else 1,
	}


static func _make_piano_find_ex(
	target_midi: int,
	prompt: String,
	ear_only: bool,
	piano_start: int = 60,
	piano_end: int = 76,
	exact_octave: bool = false
) -> Dictionary:
	return {
		"type": "piano_find",
		"prompt": prompt,
		"hint": "Look for C3, C4, and C5 landmarks right before each group of 2 black keys!",
		"target_midi": target_midi,
		"ear_only": ear_only,
		"piano_start_midi": piano_start,
		"piano_end_midi": piano_end,
		"exact_octave": exact_octave,
		"timbre": "piano",
	}


static func _make_guitar_string_ex(string_idx: int, prompt: String) -> Dictionary:
	return {
		"type": "guitar_string_find",
		"prompt": prompt,
		"hint": "Strings go from thickest on the left (E - A - D - G - B - e) to thinnest on the right!",
		"target_string": string_idx,
		"target_fret": 0,
		"timbre": "guitar",
	}


static func _make_guitar_chord_ex(chord_symbol: String, show_guide: bool) -> Dictionary:
	var chord: Dictionary = MusicTheory.GUITAR_CHORDS[chord_symbol]
	return {
		"type": "guitar_chord_build",
		"prompt": "Build & Strum %s (%s) on the Guitar Fretboard!" % [chord["name"], chord_symbol],
		"hint": chord["hint"],
		"chord_symbol": chord_symbol,
		"show_guide": show_guide,
		"timbre": "guitar",
	}


static func _make_ukulele_string_ex(string_idx: int, prompt: String) -> Dictionary:
	return {
		"type": "ukulele_string_find",
		"prompt": prompt,
		"hint": "From left to right: G – C – E – A (Good Cats Eat Apples)!",
		"target_string": string_idx,
		"target_fret": 0,
		"timbre": "ukulele",
	}


static func _make_ukulele_chord_ex(chord_symbol: String, show_guide: bool) -> Dictionary:
	var chord: Dictionary = MusicTheory.UKULELE_CHORDS[chord_symbol]
	return {
		"type": "ukulele_chord_build",
		"prompt": "Build & Strum %s (%s) on the Ukulele!" % [chord["name"], chord_symbol],
		"hint": chord["hint"],
		"chord_symbol": chord_symbol,
		"show_guide": show_guide,
		"timbre": "ukulele",
	}


static func _make_chord_progression_ex(instrument_id: String, prog_id: String) -> Dictionary:
	var prog: Dictionary = MusicTheory.CHORD_PROGRESSIONS.get(prog_id, MusicTheory.CHORD_PROGRESSIONS["pop_classic"])
	var tip_key := "tip_piano"
	var timbre := "piano"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		tip_key = "tip_guitar"
		timbre = "guitar"
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		tip_key = "tip_ukulele"
		timbre = "ukulele"
	return {
		"type": "chord_progression",
		"instrument_id": instrument_id,
		"progression_id": prog_id,
		"prompt": "Chord Combo: Play %s in order!" % str(prog["name"]),
		"hint": str(prog.get(tip_key, prog["tip_piano"])),
		"chords": prog["chords"],
		"bpm": 72,
		"timbre": timbre,
	}


static func _make_bowed_ex(instrument_id: String, notes: Array, prompt: String, metronome_default: bool, bpm: int) -> Dictionary:
	return {
		"type": "bowed_play_along",
		"instrument_id": instrument_id,
		"prompt": prompt,
		"hint": "Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.",
		"target_midis": notes,
		"clef": "bass" if instrument_id == MusicTheory.INSTRUMENT_CELLO else "treble",
		"metronome_default": metronome_default,
		"bpm": bpm,
		"timbre": instrument_id,
	}


static func _make_scale_play_ex(
	instrument_id: String,
	notes: Array,
	prompt: String,
	scale_id: String,
	start_fret: int = 1,
	num_frets: int = 4
) -> Dictionary:
	var formula: String = str(MusicTheory.SCALES.get(scale_id, MusicTheory.SCALES["major"])["formula"])
	var timbre: String = InstrumentRegistry.get_module(instrument_id).get_timbre()
	var lo: int = 60
	var hi: int = 76
	if not notes.is_empty():
		lo = int(notes[0])
		hi = int(notes[0])
		for m in notes:
			lo = mini(lo, int(m))
			hi = maxi(hi, int(m))
	var p_start := clampi(lo - posmod(lo, 12), 36, 60)
	var p_end := clampi(maxi(p_start + 16, hi + (12 - posmod(hi, 12)) % 12), 60, 84)
	return {
		"type": "scale_play",
		"instrument_id": instrument_id,
		"scale_id": scale_id,
		"prompt": prompt,
		"hint": "Scale step pattern: %s. Follow each note cleanly across the octaves!" % formula,
		"target_midis": notes,
		"piano_start_midi": p_start,
		"piano_end_midi": p_end,
		"start_fret": start_fret,
		"num_frets": num_frets,
		"timbre": timbre,
	}


# --- Multi-Octave Progression Generators (2+ Octaves, Ledger Lines, Grand Staff, Compound Intervals) ---

static func _gen_multi_oct_range_explorer(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	match instrument_id:
		MusicTheory.INSTRUMENT_VIOLIN:
			return [
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [55, 59, 62, 67, 71, 74, 79], "All 4 Strings Crossing: G3 -> B3 -> D4 -> G4 -> B4 -> D5 -> G5 (2 full octaves!)", false, 72),
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [69, 71, 73, 74, 76, 78, 80, 81], "High A & E String Climb: A4 up to high A5!", false, 74),
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [76, 78, 80, 81, 83, 84], "3rd Position Peak: Climb up the E string to C6!", false, 70),
			]
		MusicTheory.INSTRUMENT_CELLO:
			return [
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [36, 40, 43, 48, 52, 55, 60], "All 4 Strings Crossing: C2 -> E2 -> G2 -> C3 -> E3 -> G3 -> C4 (2 full octaves!)", false, 66),
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 52, 54, 55, 57, 59, 60, 62], "D & A String Climb: D3 up to D4!", false, 68),
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [57, 59, 60, 62, 64, 65], "4th Position Intro: Shift up the A string to F4!", false, 64),
			]
		MusicTheory.INSTRUMENT_GUITAR:
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, [40, 45, 50, 55, 59, 64, 67, 69], "Across All 6 Strings (E2 -> A4, Frets 0–5): Over 2 octaves!", "major", 1, 7),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, [45, 48, 50, 52, 55, 57, 60, 64, 67, 69], "Up-the-Neck Position 5 (Frets 5–8): 2-Octave A Minor Pentatonic!", "pentatonic", 5, 5),
				_make_ear_note_ex(69, [45, 57, 64, 69], "guitar"),
			]
		MusicTheory.INSTRUMENT_UKULELE:
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, [60, 62, 64, 65, 67, 69, 71, 72, 74, 76], "Extended Ukulele Climb (C4 -> E5, Frets 0–7)!", "major", 1, 7),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, [69, 71, 72, 74, 76, 77, 79, 81], "High-Neck Ukulele (Frets 5–12): A4 up to high A5!", "minor", 5, 8),
				_make_ear_note_ex(76, [64, 69, 72, 76], "ukulele"),
			]
		MusicTheory.INSTRUMENT_VOICE:
			var low_start := maxi(48, home - 3)
			return [
				_make_mic_melody_ex([low_start, home, home + 4, home + 7, home + 12], "Register Bridge: Warm low %s up to high %s!" % [MusicTheory.midi_to_full_name(low_start), MusicTheory.midi_to_full_name(home + 12)], "voice"),
				_make_mic_melody_ex([home, home + 4, home + 7, home + 12, home + 14, home + 12], "Extended Head Voice Peak: Reach up to %s!" % MusicTheory.midi_to_full_name(home + 14), "voice"),
				_make_mic_melody_ex([home + 12, home + 7, home + 4, home, low_start], "Smooth 1.5-Octave Descending Glide!", "voice"),
			]
		MusicTheory.INSTRUMENT_PIANO:
			# Piano: 2-Octave C3-C5 & High C4-C6 exact-octave navigation!
			return [
				_make_piano_find_ex(48, "Find Low C3 (Left-Hand Bass Octave) on the 2-Octave Piano!", false, 48, 72, true),
				_make_piano_find_ex(60, "Now jump up to Middle C4!", false, 48, 72, true),
				_make_piano_find_ex(72, "Now leap to High C5 (top of the 2-Octave keyboard)!", false, 48, 72, true),
				_make_piano_find_ex(55, "Find Bass G3 in the lower octave!", false, 48, 72, true),
				_make_piano_find_ex(84, "High Treble Explorer: Find High C6 (2 octaves above Middle C)!", false, 60, 84, true),
			]
		_:
			var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
			var sr: Vector2i = mod.get_sprint_range()
			var lo: int = clampi(sr.x, 36, 72)
			var hi: int = clampi(sr.y, lo + 7, 86)
			var mid: int = lo + int((hi - lo) / 2)
			var oct_top: int = mini(hi, lo + 12)
			var dname: String = mod.get_display_name()
			var clef: String = mod.get_default_clef()
			if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
				return [
					_make_mic_note_ex(lo, "%s Low Register: Hold %s steady!" % [dname, MusicTheory.midi_to_full_name(lo)], timbre),
					_make_mic_note_ex(mid, "%s Middle Register: Hold %s steady!" % [dname, MusicTheory.midi_to_full_name(mid)], timbre),
					_make_mic_note_ex(oct_top, "%s Upper Register: Hold %s steady!" % [dname, MusicTheory.midi_to_full_name(oct_top)], timbre),
					_make_mic_melody_ex([lo, lo + 4, lo + 7, oct_top], "%s Range Explorer: Climb from %s to %s!" % [dname, MusicTheory.midi_to_full_name(lo), MusicTheory.midi_to_full_name(oct_top)], timbre),
					_make_mic_melody_ex([oct_top, lo + 7, lo + 4, lo], "%s Smooth Descending Glide!" % dname, timbre),
				]
			return [
				_make_scale_play_ex(instrument_id, [lo, lo + 2, lo + 4, lo + 7, oct_top], "%s Range Explorer (%s – %s): Climb cleanly!" % [dname, MusicTheory.midi_to_full_name(lo), MusicTheory.midi_to_full_name(hi)], "major"),
				_make_mic_note_ex(lo, "%s Low-Range Target: Match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(lo), MusicTheory.midi_to_solfege(lo)], timbre),
				_make_mic_note_ex(mid, "%s Mid-Range Target: Match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(mid), MusicTheory.midi_to_solfege(mid)], timbre),
				_make_mic_note_ex(oct_top, "%s Upper-Range Target: Match %s (%s)!" % [dname, MusicTheory.midi_to_full_name(oct_top), MusicTheory.midi_to_solfege(oct_top)], timbre),
				_make_ear_note_ex(hi, [lo, lo + 4, mid, hi], timbre, clef),
			]


static func _gen_multi_oct_2oct_scales(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	match instrument_id:
		MusicTheory.INSTRUMENT_VIOLIN:
			return [
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(55, "major", false, 2), "Violin 2-Octave G Major Scale (G3 -> G5 across all 4 strings!)", false, 76),
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.get_scale_midis(57, "minor", false, 2), "Violin 2-Octave A Natural Minor Scale (A3 -> A5)!", true, 78),
				_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [55, 59, 62, 67, 71, 74, 79, 74, 71, 67, 62, 59, 55], "2-Octave G Major Arpeggio (Up & Down)!", true, 76),
			]
		MusicTheory.INSTRUMENT_CELLO:
			return [
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(36, "major", false, 2), "Cello 2-Octave C Major Scale (C2 -> C4 across all 4 strings!)", false, 70),
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, MusicTheory.get_scale_midis(43, "major", false, 2), "Cello 2-Octave G Major Scale (G2 -> G4)!", true, 72),
				_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [36, 40, 43, 48, 52, 55, 60, 55, 52, 48, 43, 40, 36], "2-Octave C Major Arpeggio (Up & Down)!", true, 70),
			]
		MusicTheory.INSTRUMENT_GUITAR:
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_scale_midis(40, "minor", false, 2), "Guitar 2-Octave E Natural Minor Scale (E2 -> E4, all 6 strings!)", "minor", 1, 5),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_scale_midis(43, "major", false, 2), "Guitar 2-Octave G Major Scale (G2 -> G4, Frets 1–7)!", "major", 1, 7),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, [40, 43, 47, 52, 55, 59, 64], "2-Octave E Minor Arpeggio across all 6 strings!", "minor", 1, 5),
			]
		MusicTheory.INSTRUMENT_UKULELE:
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79], "Extended Ukulele C Major (C4 -> G5, Frets 0–10)!", "major", 1, 9),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_UKULELE, [60, 64, 67, 72, 76, 79], "Extended C Major Arpeggio (1.5 Octaves up the neck)!", "major", 1, 9),
				_make_major_minor_ex(72, "major", "ukulele"),
			]
		MusicTheory.INSTRUMENT_VOICE:
			var sc := MusicTheory.get_scale_midis(home, "major", false, 1)
			sc.append(home + 14)
			sc.append(home + 16)
			return [
				_make_mic_melody_ex([home, home + 4, home + 7, home + 12, home + 16], "Extended Arpeggio Climb (1.3 Octaves: Do-Mi-Sol-Do-Mi)!", "voice"),
				_make_mic_melody_ex(sc, "Extended Major Scale Past the Octave!", "voice"),
				_make_mic_melody_ex([home + 12, home + 11, home + 9, home + 7, home + 5, home + 4, home + 2, home], "Full Descending Octave Control!", "voice"),
			]
		MusicTheory.INSTRUMENT_PIANO:
			# Piano 2-Octave Scales & Arpeggios!
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(48, "major", false, 2), "2-Octave C Major Scale (C3 -> C5 across Bass & Treble!)", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(55, "major", false, 2), "2-Octave G Major Scale (G3 -> G5 — watch F# in both octaves!)", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, [48, 52, 55, 60, 64, 67, 72], "2-Octave C Major Arpeggio (C3–E3–G3–C4–E4–G4–C5)!", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(57, "minor", false, 2), "2-Octave A Natural Minor Scale (A3 -> A5)!", "minor"),
			]
		_:
			var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
			var sr: Vector2i = mod.get_sprint_range()
			var dname: String = mod.get_display_name()
			var maj_root: int = mod.get_scale_root_midi("major", true)
			var min_root: int = mod.get_scale_root_midi("minor", true)
			var maj_octs: int = 2 if (sr.y - maj_root) >= 24 else 1
			var min_octs: int = 2 if (sr.y - min_root) >= 24 else 1
			var maj_sc: Array[int] = MusicTheory.get_scale_midis(maj_root, "major", false, maj_octs)
			var min_sc: Array[int] = MusicTheory.get_scale_midis(min_root, "minor", false, min_octs)
			var arp: Array[int] = [maj_root, maj_root + 4, maj_root + 7, maj_root + 12]
			if maj_root + 19 <= sr.y:
				arp.append(maj_root + 16)
				arp.append(maj_root + 19)
			var min_arp: Array[int] = [min_root, min_root + 3, min_root + 7, min_root + 12]
			if min_root + 19 <= sr.y:
				min_arp.append(min_root + 15)
				min_arp.append(min_root + 19)
			if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
				return [
					_make_mic_melody_ex(maj_sc, "%s Extended Major Scale!" % dname, timbre),
					_make_mic_melody_ex(arp, "%s Extended Major Arpeggio!" % dname, timbre),
					_make_mic_melody_ex(min_sc, "%s Extended Minor Scale!" % dname, timbre),
					_make_mic_melody_ex(min_arp, "%s Extended Minor Arpeggio!" % dname, timbre),
				]
			return [
				_make_scale_play_ex(instrument_id, maj_sc, "%s %s Major Scale (%s)!" % [dname, MusicTheory.midi_to_note_name(maj_root), "2 Octaves" if maj_octs == 2 else "Full Range"], "major"),
				_make_scale_play_ex(instrument_id, arp, "%s Extended Major Arpeggio!" % dname, "major"),
				_make_scale_play_ex(instrument_id, min_sc, "%s %s Natural Minor Scale!" % [dname, MusicTheory.midi_to_note_name(min_root)], "minor"),
				_make_scale_play_ex(instrument_id, min_arp, "%s Extended Minor Arpeggio!" % dname, "minor"),
			]


static func _gen_staff_ledger_and_grand(timbre: String, include_grand: bool) -> Array[Dictionary]:
	var items := [
		{"midi": 57, "clef": "treble", "prompt": "Ledger Lines Below Treble: Which low note sits 2 ledger lines under Treble?"},
		{"midi": 81, "clef": "treble", "prompt": "Ledger Lines Above Treble: Which high note sits on the first ledger line above Treble?"},
		{"midi": 84, "clef": "treble", "prompt": "High Treble Ledger Line: Identify this soaring note (2 octaves above Middle C)!"},
		{"midi": 36, "clef": "bass", "prompt": "Ledger Lines Below Bass: Which deep note sits 2 ledger lines under Bass Clef?"},
		{"midi": 64, "clef": "bass", "prompt": "Ledger Lines Above Bass: Which note climbs above the Bass staff?"},
	]
	if include_grand:
		items = [
			{"midi": 48, "clef": "grand", "prompt": "Grand Staff (2-Octave Reading): Name this Bass-staff note!"},
			{"midi": 72, "clef": "grand", "prompt": "Grand Staff (2-Octave Reading): Name this high Treble-staff note!"},
			{"midi": 81, "clef": "grand", "prompt": "Grand Staff + Ledger Lines: Identify this high note above the Treble staff!"},
			{"midi": 43, "clef": "grand", "prompt": "Grand Staff (Low Bass): Name this low note on the bottom line of Bass Clef!"},
			{"midi": 84, "clef": "grand", "prompt": "Grand Staff Boss: Spot High C6 two octaves above Middle C!"},
		]

	var all_choices := ["C", "D", "E", "F", "G", "A", "B"]
	var exs: Array[Dictionary] = []
	for i in range(items.size()):
		var it: Dictionary = items[i]
		var m: int = int(it["midi"])
		var cl: String = str(it["clef"])
		var correct := MusicTheory.midi_to_full_name(m) if include_grand else MusicTheory.midi_to_note_name(m)
		var choices: Array[String] = [correct]
		var oct := int(floor(float(m) / 12.0)) - 1
		for c in all_choices:
			var cand: String = ("%s%d" % [str(c), oct]) if include_grand else str(c)
			if cand != correct and choices.size() < 4:
				choices.append(cand)
		var shift := (i + m) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		exs.append({
			"type": "multiple_choice",
			"prompt": str(it["prompt"]),
			"hint": "Count step-by-step from the top/bottom staff line onto each ledger line!",
			"staff_clef": cl,
			"staff_midis": [m],
			"force_black_ink": true,
			"audio_note": m,
			"timbre": timbre,
			"choices": rotated,
			"correct_index": rotated.find(correct),
		})
	return exs


static func _gen_wide_intervals(timbre: String) -> Array[Dictionary]:
	var pairs := [
		{"root": 55, "semi": 9},  # Major 6th (G3 -> E4)
		{"root": 53, "semi": 11}, # Major 7th (F3 -> E4)
		{"root": 55, "semi": 14}, # Major 9th (G3 -> A4)
		{"root": 48, "semi": 16}, # Major 10th (C3 -> E4)
		{"root": 48, "semi": 24}, # Double Octave (C3 -> C5!)
	]
	var pool_semis := [8, 9, 10, 11, 12, 14, 16, 19, 24]
	var exs: Array[Dictionary] = []
	for i in range(pairs.size()):
		var root: int = int(pairs[i]["root"])
		var semi: int = int(pairs[i]["semi"])
		var correct_name := MusicTheory.interval_name(semi)
		var choices: Array[String] = [correct_name]
		for s in pool_semis:
			var nm := MusicTheory.interval_name(s)
			if nm != correct_name and choices.size() < 4:
				choices.append(nm)
		var shift := (root + semi) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		exs.append({
			"type": "multiple_choice",
			"prompt": "Wide & Compound Interval! Listen & read the Grand Staff — what jump is this?",
			"hint": MusicTheory.INTERVALS.get(semi, {}).get("kid_hint", "Compare to 1 Octave (12 semitones) or 2 Octaves (24 semitones)!"),
			"audio_melody": [root, root + semi],
			"staff_clef": "grand",
			"staff_midis": [root, root + semi],
			"timbre": timbre,
			"choices": rotated,
			"correct_index": rotated.find(correct_name),
		})
	return exs


# --- Pop Music Bootcamp Generators (4-Chord Formula, Grooves, 7th/Sus/Inversions, Capo & Transposition) ---

static func _gen_pop_four_chord_formula(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var exs: Array[Dictionary] = [
		{
			"type": "multiple_choice",
			"prompt": "In Pop Music's Nashville Number System, why is 'vi' written in lowercase while 'I', 'IV', and 'V' are UPPERCASE?",
			"hint": "Look at C, F, G (bright Major) vs. Am (cozy Minor)!",
			"audio_chord": [69, 72, 76],
			"timbre": timbre,
			"choices": ["Lowercase = Minor chord, UPPERCASE = Major chord!", "Lowercase means play quieter", "Lowercase means skip that bar"],
			"correct_index": 0,
			"teach_card": {
				"title": "The 4-Chord Pop Formula: I – V – vi – IV",
				"body": "Hundreds of hit pop songs use the same 4-chord recipe! UPPERCASE numbers (I, IV, V) are bright Major chords (C, F, G), while lowercase (vi) is a warm Minor chord (Am).",
				"clef": "treble",
				"midis": [60, 64, 67],
				"key_signature": "C",
				"time_signature": "4/4",
				"rhythm_symbol": "",
				"timbre": timbre,
			},
		},
		{
			"type": "multiple_choice",
			"prompt": "In the key of C Major, which 4 chords are the famous Pop Chorus progression I – V – vi – IV?",
			"hint": "Count up C(1), D(2), E(3), F(4), G(5), A(6)!",
			"audio_chord": [60, 64, 67],
			"timbre": timbre,
			"choices": ["C – G – Am – F", "C – D – E – F", "Am – Bm – Cm – Dm"],
			"correct_index": 0,
		},
	]
	if instrument_id in [MusicTheory.INSTRUMENT_PIANO, MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE]:
		exs.append(_make_chord_progression_ex(instrument_id, "pop_classic"))
		exs.append(_make_chord_progression_ex(instrument_id, "campfire"))
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [72, 71, 69, 65, 67, 72], "Pop Chorus Hook on Violin (over I – V – vi – IV)!", true, 92))
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		exs.append(_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [48, 43, 45, 41, 48], "Pop Bassline on Cello (C – G – A – F -> C)!", true, 84))
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs.append(_make_mic_melody_ex([home + 7, home + 7, home + 9, home + 7, home + 4], "Sing this catchy Pop Chorus hook!", "voice"))
	else:
		var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
		var dname: String = mod.get_display_name()
		var root_m: int = mod.get_scale_root_midi("major", false)
		var hook: Array[int] = [root_m + 7, root_m + 7, root_m + 9, root_m + 7, root_m + 4]
		if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			exs.append(_make_mic_melody_ex(hook, "%s: Play this catchy Pop Chorus hook!" % dname, timbre))
		else:
			exs.append(_make_staff_play_phrase_ex(
				instrument_id,
				timbre,
				mod.get_default_clef(),
				"C",
				"4/4",
				hook,
				[1.0, 1.0, 1.0, 1.0, 2.0],
				"Pop Chorus Hook on %s (over I – V – vi – IV)!" % dname,
				"Read & play this catchy pop hook over the 4-chord progression!"
			))
	return exs


static func _gen_pop_grooves_strumming() -> Array[Dictionary]:
	return [
		{
			"type": "rhythm_tap",
			"prompt": "Pop Backbeat Pulse: Lock into beats 1, 2, 3, 4 & (the modern pop lift)!",
			"hint": "Four steady hits plus a quick upbeat bounce right before the next bar!",
			"bpm": 92,
			"beats": [0.0, 1.0, 2.0, 3.0, 3.5],
			"total_beats": 4.0,
		},
		{
			"type": "rhythm_tap",
			"prompt": "THE ISLAND STRUM (D – D U – U D U): Tap the #1 acoustic pop rhythm!",
			"hint": "Notice the sneaky rest on Beat 3 — tap 1, 2-and, (rest 3), and-4-and!",
			"bpm": 86,
			"beats": [0.0, 1.0, 1.5, 2.5, 3.0, 3.5],
			"total_beats": 4.0,
		},
		{
			"type": "rhythm_tap",
			"prompt": "Upbeat Synth-Pop Bounce (1, 2-and, 3, 4-and)!",
			"hint": "Feel that bouncy pop chorus energy!",
			"bpm": 96,
			"beats": [0.0, 1.0, 1.5, 2.0, 3.0, 3.5],
			"total_beats": 4.0,
		},
		{
			"type": "multiple_choice",
			"prompt": "Why does the Island Strum (D – D U – U D U) sound so groovy in pop songs?",
			"hint": "Watch what happens on Beat 3!",
			"choices": ["Skipping Beat 3 creates a catchy syncopated bounce!", "It has no tempo", "You only play one note"],
			"correct_index": 0,
		},
	]


static func _gen_pop_color_chords(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var is_bass: bool = (mod.get_default_clef() == "bass")
	var color_teach_card: Dictionary = {
		"title": "Pop Color Chords: 7ths, Add9 & Sus4",
		"body": "Adding one extra sparkle note transforms plain triads into dreamy modern pop chords: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), Cadd9, and floating Dsus4!",
		"clef": "bass" if is_bass else "treble",
		"midis": [41, 45, 48, 52] if is_bass else [65, 69, 72, 76],
		"key_signature": "C",
		"time_signature": "4/4",
		"rhythm_symbol": "",
		"timbre": timbre,
	}
	var exs: Array[Dictionary] = []
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		exs = [
			_make_guitar_chord_ex("Fmaj7", true),
			_make_guitar_chord_ex("Cadd9", true),
			_make_guitar_chord_ex("Em7", true),
			_make_guitar_chord_ex("Dsus4", true),
		]
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		exs = [
			_make_ukulele_chord_ex("Am7", true),
			_make_ukulele_chord_ex("Em7", true),
			_make_ukulele_chord_ex("Cadd9", true),
			_make_ukulele_chord_ex("G7", true),
		]
	elif instrument_id == MusicTheory.INSTRUMENT_PIANO:
		for sym in ["Fmaj7", "Am7", "G_inv", "F_inv"]:
			var ch: Dictionary = MusicTheory.PIANO_CHORDS[sym]
			exs.append({
				"type": "piano_chord_build",
				"prompt": "Pop Piano Voicing: Build %s (%s)!" % [ch["name"], ch["symbol"]],
				"hint": ch["hint"],
				"chord_symbol": sym,
				"target_midis": ch["midis"],
				"show_guide": true,
				"timbre": "piano",
			})
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		exs = [
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [65, 69, 72, 76], "Pop Fmaj7 Arpeggio on Violin (F – A – C – E)!", false, 76),
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [69, 72, 76, 79], "Pop Am7 Arpeggio on Violin (A – C – E – G)!", false, 76),
			_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [67, 71, 74, 77], "Pop G7 Tension Arpeggio (G – B – D – F)!", true, 78),
		]
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		exs = [
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [41, 45, 48, 52], "Pop Fmaj7 Arpeggio on Cello (F – A – C – E)!", false, 72),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [45, 48, 52, 55], "Pop Am7 Arpeggio on Cello (A – C – E – G)!", false, 72),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [43, 47, 50, 53], "Pop G7 Arpeggio on Cello (G – B – D – F)!", true, 74),
		]
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs = [
			_make_mic_melody_ex([home, home + 4, home + 7, home + 11], "Sing a dreamy Pop Major 7th Arpeggio!", "voice"),
			_make_mic_melody_ex([home, home + 3, home + 7, home + 10], "Sing a smooth Pop Minor 7th Arpeggio!", "voice"),
			_make_major_minor_ex(65, "major", timbre),
		]
	else:
		var dname: String = mod.get_display_name()
		var sr: Vector2i = mod.get_sprint_range()
		var root_c: int = clampi(mod.get_scale_root_midi("major", false), sr.x, maxi(sr.x, sr.y - 11))
		if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			exs = [
				_make_mic_melody_ex([root_c, root_c + 4, root_c + 7, root_c + 11], "%s: Dreamy Pop Major 7th Arpeggio!" % dname, timbre),
				_make_mic_melody_ex([root_c, root_c + 3, root_c + 7, root_c + 10], "%s: Smooth Pop Minor 7th Arpeggio!" % dname, timbre),
				_make_major_minor_ex(root_c, "major", timbre),
			]
		else:
			exs = [
				_make_scale_play_ex(instrument_id, [root_c, root_c + 4, root_c + 7, root_c + 11], "%s Pop Major 7th Arpeggio!" % dname, "major"),
				_make_scale_play_ex(instrument_id, [root_c, root_c + 3, root_c + 7, root_c + 10], "%s Pop Minor 7th Arpeggio!" % dname, "minor"),
				_make_major_minor_ex(root_c, "major", timbre),
			]
	if not exs.is_empty():
		exs[0]["teach_card"] = color_teach_card
	return exs


static func _gen_pop_keys_and_capo(timbre: String) -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "A hit pop song is in Key of D Major (2 semitones higher than C). Where do you put a Capo to play easy Key of C shapes?",
			"hint": "Every fret on a guitar/ukulele raises the pitch by 1 semitone! C -> C# (1) -> D (2)!",
			"audio_melody": [60, 62],
			"timbre": timbre,
			"choices": ["Capo Fret 2", "Capo Fret 5", "Capo Fret 7"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "You're playing I – V – vi – IV in Key of G Major instead of C Major. What are the 4 chords now?",
			"hint": "Count up the G Major scale: G(1), A(2), B(3), C(4), D(5), E(6)!",
			"audio_chord": [67, 71, 74],
			"timbre": timbre,
			"choices": ["G – D – Em – C", "G – A – B – C", "D – A – Bm – G"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "A singer says a pop song is too high for their voice! What should you do?",
			"hint": "You can move the entire chord progression to a lower key while keeping the same Roman numerals!",
			"audio_melody": [67, 60],
			"timbre": timbre,
			"choices": ["Transpose the song DOWN to a comfortable key", "Play twice as fast", "Only play drum beats"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "A song is in Bb Major (3 semitones above G). If you put a Guitar Capo on Fret 3, which easy chord shapes do you play?",
			"hint": "G + 3 frets = G# (1) -> A (2) -> Bb (3)!",
			"audio_chord": [70, 74, 77],
			"timbre": timbre,
			"choices": ["Easy Key of G shapes (G – D – Em – C)!", "All barre chords", "Only open strings"],
			"correct_index": 0,
		},
	]


# --- World Cultural Scales & Wind/Brass Helper ---

static func _make_wind_brass_ex(instrument_id: String, notes: Array, prompt: String, interactive_valves: bool = false) -> Dictionary:
	var hint := "Match each note in the green pitch-meter zone, or tap the instrument to practice fingerings quietly!"
	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		hint = "Follow the 6 bamboo finger holes (● closed, ○ open) and watch for Overblow in the bright upper octave!"
	elif instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		hint = "Press the matching Brass Valves (1, 2, 3) and match your lip buzz partial — or blow into your mic!"
	return {
		"type": "wind_brass_play",
		"instrument_id": instrument_id,
		"prompt": prompt,
		"hint": hint,
		"target_midis": notes,
		"interactive_valves": interactive_valves,
		"timbre": InstrumentRegistry.get_module(instrument_id).get_timbre(),
	}


static func _gen_world_scale_lesson(scale_ids: Array, instrument_id: String, timbre: String) -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var is_bass: bool = (mod.get_default_clef() == "bass")
	var exs: Array[Dictionary] = []
	for sid_raw in scale_ids:
		var sid: String = str(sid_raw)
		var ws: Dictionary = MusicTheory.WORLD_SCALES[sid]
		var root_m: int = int(ws["root_midi"])
		if is_bass:
			root_m -= 12
		elif instrument_id == MusicTheory.INSTRUMENT_DIZI and root_m < 69:
			root_m += 12
		var midis := MusicTheory.get_world_scale_midis(sid, root_m, false)
		var prompt := "%s — %s (%s)!" % [str(ws["culture"]), str(ws["name"]), str(ws["formula"])]

		if instrument_id in [MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI, MusicTheory.INSTRUMENT_TRUMPET]:
			exs.append(_make_wind_brass_ex(instrument_id, midis, prompt, false))
		elif instrument_id in [MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO]:
			exs.append(_make_bowed_ex(instrument_id, midis, prompt, false, 72))
		elif mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			exs.append(_make_mic_melody_ex(midis.slice(0, mini(6, midis.size())), prompt, timbre))
		elif instrument_id in [MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE]:
			exs.append(_make_scale_play_ex(instrument_id, midis, prompt, "minor", 1, 7))
		else:
			exs.append(_make_scale_play_ex(instrument_id, midis, prompt, "minor"))
	# Add a quick listening reflection question at the end
	var first_ws: Dictionary = MusicTheory.WORLD_SCALES[str(scale_ids[0])]
	exs.append({
		"type": "multiple_choice",
		"prompt": "Listen to this cultural phrase! Which musical tradition does it come from?",
		"hint": str(first_ws["story"]),
		"audio_melody": first_ws["sample_melody"],
		"timbre": InstrumentRegistry.get_module(str(first_ws["signature_inst"])).get_timbre(),
		"choices": [
			"%s (%s)" % [str(first_ws["culture"]), str(first_ws["name"]).split(" (")[0]],
			"Standard Western Chromatic",
			"Single Repeated Drum Note",
		],
		"correct_index": 0,
	})
	return exs


static func _gen_world_ear_quiz() -> Array[Dictionary]:
	var quiz_ids := ["chinese_gong", "japanese_hirajoshi", "indian_bhairav", "spanish_flamenco", "blues_scale", "celtic_dorian"]
	var exs: Array[Dictionary] = []
	for i in range(quiz_ids.size()):
		var sid: String = quiz_ids[i]
		var ws: Dictionary = MusicTheory.WORLD_SCALES[sid]
		var correct := "%s — %s" % [str(ws["culture"]), str(ws["name"]).split(" (")[0]]
		var choices: Array[String] = [correct]
		for other_id in quiz_ids:
			if other_id != sid and choices.size() < 4:
				var ows: Dictionary = MusicTheory.WORLD_SCALES[other_id]
				choices.append("%s — %s" % [str(ows["culture"]), str(ows["name"]).split(" (")[0]])
		var shift := (i * 2 + 1) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		exs.append({
			"type": "multiple_choice",
			"prompt": "World Scales Ear Explorer: Listen to this melody & scale — which culture's scale is it?",
			"hint": str(ws["story"]),
			"audio_melody": ws["sample_melody"],
			"staff_clef": "treble",
			"staff_midis": MusicTheory.get_world_scale_midis(sid),
			"timbre": InstrumentRegistry.get_module(str(ws["signature_inst"])).get_timbre(),
			"choices": rotated,
			"correct_index": rotated.find(correct),
		})
	return exs


static func _make_mic_note_ex(target_midi: int, prompt: String, timbre: String) -> Dictionary:
	return {
		"type": "mic_pitch_match",
		"prompt": prompt,
		"hint": "Tap Listen Again, then sing or play into your mic! Watch the green zone on the Pitch Meter.",
		"target_midi": target_midi,
		"hold_seconds": 0.72,
		"timbre": timbre,
	}


static func _make_mic_melody_ex(midis: Array, prompt: String, timbre: String) -> Dictionary:
	return {
		"type": "mic_melody_sing",
		"prompt": prompt,
		"hint": "Listen to the melody first, then sing each glowing pitch bar in order!",
		"target_midis": midis,
		"hold_per_note": 0.55,
		"timbre": timbre,
	}


# --- Dedicated Music Theory & Composition Generators ---

static func _gen_theory_steps(timbre: String) -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "Listen to C -> C# (the very next key with nothing in between). What size step is that?",
			"hint": "The smallest distance between two adjacent notes is a Half Step (1 semitone)!",
			"audio_melody": [60, 61],
			"timbre": timbre,
			"choices": ["Half Step (1 semitone)", "Whole Step (2 semitones)", "Octave (12 semitones)"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "What does a Sharp symbol (#) do to a musical note?",
			"hint": "Think of stepping onto something sharp — you jump UP slightly!",
			"staff_clef": "treble",
			"staff_midis": [66],
			"audio_note": 66,
			"timbre": timbre,
			"choices": ["Raises it by 1 Half Step", "Lowers it by 1 Half Step", "Makes it twice as fast"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "What does a Flat symbol (b) do to a musical note?",
			"hint": "A flat tire goes DOWN slightly — lower by 1 half step!",
			"audio_melody": [64, 63],
			"timbre": timbre,
			"choices": ["Raises it by 1 Half Step", "Lowers it by 1 Half Step", "Repeats it twice"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "How many Half Steps equal 1 Whole Step (like C -> D)?",
			"hint": "C -> C# (1) -> D (2)!",
			"audio_melody": [60, 62],
			"timbre": timbre,
			"choices": ["1 Half Step", "2 Half Steps", "4 Half Steps"],
			"correct_index": 1,
		},
	]


static func _gen_theory_moods(timbre: String) -> Array[Dictionary]:
	return [
		_make_major_minor_ex(60, "major", timbre),
		_make_major_minor_ex(60, "minor", timbre),
		{
			"type": "multiple_choice",
			"prompt": "Which single note changes C Major (C–E–G) into C Minor (C–Eb–G) to make it sound sad?",
			"hint": "Lowering the middle 3rd note by just 1 half-step changes the entire mood!",
			"audio_chord": [60, 63, 67],
			"timbre": timbre,
			"choices": ["Lowering the 3rd (E -> Eb)", "Changing C to D", "Playing louder"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "If you want to compose a FESTIVE celebration song, which scale & feel works best?",
			"hint": "Celebrations love bright Major scales and lively bouncy leaps!",
			"audio_melody": [60, 64, 67, 72],
			"timbre": timbre,
			"choices": ["Bright Major scale + bouncy leaps", "Slow tiny creeping half-steps", "One single repeated note"],
			"correct_index": 0,
		},
	]


static func _gen_theory_tension(timbre: String) -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "Listen to this scale stop right on B (Ti)... Which note feels like 'Home' to finish it?",
			"hint": "Ti pulls strongly up by a half-step to High Do (C)!",
			"audio_melody": [60, 62, 64, 65, 67, 69, 71],
			"timbre": timbre,
			"choices": ["C (Home / Tonic!)", "F# (Far away)", "D#"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "In songwriting, what is the 'Tonic' (Do) of a key?",
			"hint": "Most melodies feel complete and relaxed when they land back on the Tonic!",
			"audio_note": 60,
			"timbre": timbre,
			"choices": ["The 'Home' note the song resolves to", "The loudest drum", "The fastest tempo"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "Listen to this musical phrase ending on G (Sol) then resolving to C (Do). Which feels more finished?",
			"hint": "Sol asks a musical question; Do gives the peaceful answer!",
			"audio_melody": [64, 65, 67, 60],
			"timbre": timbre,
			"choices": ["Ending on Do (C) feels finished!", "Ending on Ti feels finished", "Neither note matters"],
			"correct_index": 0,
		},
	]


static func _gen_theory_harmony(timbre: String) -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "How many notes make a standard triad chord (like C – E – G)?",
			"hint": "Tri-ad means THREE (like triangle or tricycle)!",
			"audio_chord": [60, 64, 67],
			"timbre": timbre,
			"choices": ["2 notes", "3 notes", "5 notes"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "In the key of C Major, which chord is the 'I' (Home) chord?",
			"hint": "Chord I is always built right on the home note of the key!",
			"audio_chord": [60, 64, 67],
			"timbre": timbre,
			"choices": ["C Major", "G Major", "A Minor"],
			"correct_index": 0,
		},
		{
			"type": "multiple_choice",
			"prompt": "Why do C -> G -> Am -> F sound so awesome together in hundreds of pop songs?",
			"hint": "They all live inside the C Major scale and balance bright Major + warm Minor!",
			"audio_chord": [60, 64, 67],
			"timbre": timbre,
			"choices": ["They share the C Major scale & blend Major + Minor!", "They are random notes", "They only use black keys"],
			"correct_index": 0,
		},
	]


static func _gen_compose_happy_sad() -> Array[Dictionary]:
	return [
		{
			"type": "compose_melody",
			"challenge_id": "happy",
			"prompt": "Composition Challenge 1: Create a HAPPY Melody!",
			"hint": CompositionEvaluator.CHALLENGES["happy"]["theory_tip"],
		},
		{
			"type": "compose_melody",
			"challenge_id": "sad",
			"prompt": "Composition Challenge 2: Now create a SAD Melody!",
			"hint": CompositionEvaluator.CHALLENGES["sad"]["theory_tip"],
		},
		_make_major_minor_ex(60, "minor", "piano"),
	]


static func _gen_compose_festive_spooky() -> Array[Dictionary]:
	return [
		{
			"type": "compose_melody",
			"challenge_id": "festive",
			"prompt": "Composition Challenge 1: Create a FESTIVE Celebration Melody!",
			"hint": CompositionEvaluator.CHALLENGES["festive"]["theory_tip"],
		},
		{
			"type": "compose_melody",
			"challenge_id": "spooky",
			"prompt": "Composition Challenge 2: Create a SPOOKY Mystery Melody!",
			"hint": CompositionEvaluator.CHALLENGES["spooky"]["theory_tip"],
		},
		{
			"type": "compose_melody",
			"challenge_id": "free",
			"prompt": "Songwriter Finale: Compose ANY original melody you love!",
			"hint": CompositionEvaluator.CHALLENGES["free"]["theory_tip"],
		},
	]


# ==============================================================================
# SMART DAILY REVIEW (Spaced Repetition) + CALL-AND-RESPONSE "ECHO PLAY" CARDS
# ==============================================================================
# skill_concept schema (maps 1:1 onto AppState.record_skill_attempt):
#   {"concept_id": String, "kind": "note"|"chord"|"interval"|"rhythm"|"vocal"|"echo",
#    "label": String, "meta": Dictionary}
# Concept id conventions: note_<midi>, chord_<symbol>, interval_<semis>, rhythm_<id>,
#   vocal_<midi>, echo_<m1>_<m2>_...

const REVIEW_RHYTHM_PATTERNS := [
	{"id": "steady_quarters", "prompt": "Tap 4 steady Quarter Beats in time!", "hint": "Tap on beats 1, 2, 3, 4 — nice and even.", "bpm": 84, "beats": [0.0, 1.0, 2.0, 3.0]},
	{"id": "half_notes", "prompt": "Tap two Half Notes (Beat 1 and Beat 3)!", "hint": "Tap on 1, rest on 2, tap on 3, rest on 4.", "bpm": 88, "beats": [0.0, 2.0]},
	{"id": "quarter_quarter_half", "prompt": "Tap Quarter – Quarter – Half (Beats 1, 2, 3)!", "hint": "Tap, tap, hold!", "bpm": 88, "beats": [0.0, 1.0, 2.0]},
	{"id": "double_beat", "prompt": "Tap the Double-Beat Groove: 1, 2, 3-and, 4!", "hint": "Quick double-tap on beat 3!", "bpm": 86, "beats": [0.0, 1.0, 2.0, 2.5, 3.0]},
	{"id": "pop_clap", "prompt": "Pop Clap Pattern: 1, 2-and, 3, 4!", "hint": "Feel the bounce right after beat 2!", "bpm": 88, "beats": [0.0, 1.0, 1.5, 2.0, 3.0]},
]


# Comfortable playing/singing window for an instrument (Singing honors the personal calibrated range).
static func get_comfort_range(instrument_id: String, vocal_range_id: String = "") -> Vector2i:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var rid: String = vocal_range_id
		if rid.is_empty():
			rid = AppState.get_vocal_range_id()
		var vr: Dictionary = MusicTheory.get_vocal_range(rid)
		var v_lo: int = int(vr.get("min_midi", 60))
		var v_hi: int = int(vr.get("max_midi", 72))
		var pr: Dictionary = AppState.get_personal_vocal_range()
		if bool(pr.get("calibrated", false)):
			v_lo = int(pr.get("low", v_lo))
			v_hi = int(pr.get("high", v_hi))
		var lo_v: int = mini(v_lo, v_hi)
		var hi_v: int = maxi(maxi(v_lo, v_hi), lo_v + 7)
		return Vector2i(lo_v, hi_v)
	var sr: Vector2i = mod.get_sprint_range()
	var s_lo: int = mini(sr.x, sr.y)
	var s_hi: int = maxi(sr.x, sr.y)
	if s_hi - s_lo < 7:
		s_hi = s_lo + 12
	return Vector2i(s_lo, s_hi)


static func _fit_midi_into_range(m: int, rng: Vector2i) -> int:
	var out: int = m
	var guard: int = 0
	while out < rng.x and guard < 10:
		out += 12
		guard += 1
	while out > rng.y and guard < 20:
		out -= 12
		guard += 1
	return clampi(out, rng.x, rng.y)


# Shifts a whole phrase by octaves (preserving its contour) into the comfortable window.
static func _fit_phrase_into_range(midis: Array[int], rng: Vector2i) -> Array[int]:
	var out: Array[int] = []
	if midis.is_empty():
		return out
	var lo: int = midis[0]
	var hi: int = midis[0]
	for m in midis:
		lo = mini(lo, m)
		hi = maxi(hi, m)
	var shift: int = 0
	var guard: int = 0
	while lo + shift < rng.x and guard < 10:
		shift += 12
		guard += 1
	while hi + shift > rng.y and lo + shift - 12 >= rng.x and guard < 20:
		shift -= 12
		guard += 1
	for m in midis:
		var shifted: int = m + shift
		if shifted < rng.x or shifted > rng.y:
			shifted = _fit_midi_into_range(shifted, rng)
		out.append(shifted)
	return out


static func _diatonic_step_below(m: int) -> int:
	var pc: int = posmod(m, 12)
	if pc == 0 or pc == 5 or pc in [1, 3, 6, 8, 10]:
		return m - 1
	return m - 2


static func _diatonic_step_above(m: int) -> int:
	var pc: int = posmod(m, 12)
	if pc == 4 or pc == 11 or pc in [1, 3, 6, 8, 10]:
		return m + 1
	return m + 2


static func _review_root(instrument_id: String, vocal_range_id: String, rng: Vector2i) -> int:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var hi_root: int = maxi(rng.x, rng.y - 7)
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var vr: Dictionary = MusicTheory.get_vocal_range(vocal_range_id)
		var home_v: int = int(vr.get("home_midi", rng.x))
		var pr: Dictionary = AppState.get_personal_vocal_range()
		if bool(pr.get("calibrated", false)):
			home_v = int(pr.get("low", rng.x)) + 2
		return clampi(home_v, rng.x, hi_root)
	return clampi(_get_first_octave_root(instrument_id, 60), rng.x, hi_root)


static func _make_skill_concept(concept_id: String, kind: String, label: String, meta: Dictionary = {}) -> Dictionary:
	return {
		"concept_id": concept_id,
		"kind": kind,
		"label": label,
		"meta": meta.duplicate(true),
	}


# Guided Curriculum "Ear-to-Instrument Echo" lesson: 4 progressive Call-and-Response cards
# (2-note step -> 3-note stepwise motif -> 3-note triad arpeggio -> 4-note melody phrase),
# anchored on the active instrument's comfortable home root (or the singer's vocal range).
# Card 0 carries a Teach-First micro-card; Voice cards NEVER carry a staff "clef" (3-Tier Policy).
static func _gen_ear_echo_play(instrument_id: String, vocal_range_id: String = "soprano") -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var is_voice: bool = (mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	var rng: Vector2i = get_comfort_range(instrument_id, vocal_range_id)
	var root: int = _review_root(instrument_id, vocal_range_id, rng)
	var sc: Array[int] = MusicTheory.get_scale_midis(root, "major", false)
	while sc.size() < 8:
		sc.append(root + 12)
	var verb: String = "sing" if is_voice else "play"
	var where: String = "with your voice" if is_voice else "on your %s" % mod.get_display_name()

	var plans: Array[Dictionary] = [
		{
			"notes": [sc[0], sc[1]] as Array[int],
			"prompt": "Echo 1: Step Up! Listen to 2 notes, then %s them back %s!" % [verb, where],
			"hint": "The 2nd note is one small step HIGHER than the first (Do → Re). Picture a tiny stair going up!",
		},
		{
			"notes": [sc[2], sc[1], sc[0]] as Array[int],
			"prompt": "Echo 2: Walk Down Home! Listen to 3 stepping notes, then %s them back!" % verb,
			"hint": "Three neighbor steps sliding DOWN to home (Mi → Re → Do) — just like Hot Cross Buns!",
		},
		{
			"notes": [sc[0], sc[2], sc[4]] as Array[int],
			"prompt": "Echo 3: Triad Skips! Listen to 3 notes leaping up, then %s them back!" % verb,
			"hint": "These notes SKIP upward (Do → Mi → Sol) — a bright Major triad. Each jump skips one note!",
		},
		{
			"notes": [sc[4], sc[2], sc[1], sc[0]] as Array[int],
			"prompt": "Echo 4: Melody Phrase! Listen to the 4-note tune, then %s it back %s!" % [verb, where],
			"hint": "Starts high, skips down, then steps home (Sol → Mi → Re → Do). Hum it once in your head first!",
		},
	]

	var out: Array[Dictionary] = []
	for i in range(plans.size()):
		var plan: Dictionary = plans[i]
		var p_notes: Array[int] = plan["notes"]
		var ex: Dictionary = _build_echo_play_ex(instrument_id, p_notes, str(plan["prompt"]), str(plan["hint"]), rng)
		ex["echo_stage"] = i
		# Tonal home (Do) after any octave fitting — used by the Singing "Key Anchor" button.
		var fitted: Array = ex["target_midis"] as Array
		ex["home_midi"] = root + (int(fitted[0]) - p_notes[0]) if not fitted.is_empty() else root
		if is_voice:
			ex.erase("clef")
		out.append(ex)

	if not out.is_empty():
		var demo: Array = (out[2]["target_midis"] as Array).duplicate()
		var teach: Dictionary = {
			"title": "Train Your Ear: Listen, Picture the Direction, Then Echo Back!",
			"body": (
				"Great musicians copy what they hear! First listen closely, then ask: did the notes go UP, DOWN, or stay the same? Do they STEP to a neighbor or SKIP? Then %s it right back %s — tap Replay any time!" % [verb, where]
			),
			"midis": demo,
			"key_signature": "C" if is_voice else _echo_key_for_root(int(demo[0])),
			"time_signature": "",
			"rhythm_symbol": "",
			"timbre": timbre,
		}
		if not is_voice:
			teach["clef"] = mod.get_default_clef()
		out[0]["teach_card"] = teach
	return out


static func _echo_key_for_root(root_midi: int) -> String:
	var by_pc: Dictionary = {0: "C", 7: "G", 2: "D", 9: "A", 5: "F", 10: "Bb", 3: "Eb"}
	var k: String = str(by_pc.get(posmod(root_midi, 12), "C"))
	return k if MusicTheory.KEY_SIGNATURES.has(k) else "C"


# Builds a clean Call-and-Response "Play Back What You Hear" card (2–4 notes, comfortable range).
static func generate_echo_play_exercise(instrument_id: String, midis: Array[int], prompt: String = "", hint: String = "") -> Dictionary:
	return _build_echo_play_ex(instrument_id, midis, prompt, hint, get_comfort_range(instrument_id))


static func _build_echo_play_ex(instrument_id: String, midis: Array[int], prompt: String, hint: String, rng: Vector2i) -> Dictionary:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var is_voice: bool = (mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)

	var src: Array[int] = []
	for raw_m in midis:
		var mv: int = int(raw_m)
		if mv >= 24 and mv <= 108:
			src.append(mv)
		if src.size() >= 4:
			break
	if src.is_empty():
		src.append(_review_root(instrument_id, AppState.get_vocal_range_id(), rng))
	while src.size() < 2:
		src.append(src[src.size() - 1] + 2)
	var notes: Array[int] = _fit_phrase_into_range(src, rng)

	var id_parts := PackedStringArray()
	var names := PackedStringArray()
	for nm in notes:
		id_parts.append(str(nm))
		names.append(MusicTheory.midi_to_full_name(nm))

	var final_prompt: String = prompt
	if final_prompt.is_empty():
		if is_voice:
			final_prompt = "Echo Back! Listen to this %d-note phrase, then sing it right back!" % notes.size()
		else:
			final_prompt = "Echo Back! Listen to this %d-note phrase, then play it back on your %s!" % [notes.size(), mod.get_display_name()]
	var final_hint: String = hint
	if final_hint.is_empty():
		final_hint = "Hum it once in your head first, then match each note in order. Tap Replay Melody any time!"

	return {
		"type": "echo_play",
		"prompt": final_prompt,
		"hint": final_hint,
		"target_midis": notes,
		"audio_melody": notes.duplicate(),
		"instrument_id": instrument_id,
		"timbre": timbre,
		"clef": mod.get_default_clef(),
		"skill_concept": _make_skill_concept(
			"echo_" + "_".join(id_parts),
			"echo",
			"Echo: " + " – ".join(names),
			{"midis": notes.duplicate()}
		),
	}


# Smart Daily Review: due/rusty SRS concepts first, then weak notes + ear/echo fundamentals
# so the session is ALWAYS full & playable (even on Day 1). Always contains >= 1 "echo_play" card.
static func generate_smart_review_session(instrument_id: String, vocal_range_id: String = "soprano", count: int = 5) -> Array[Dictionary]:
	var target_count: int = maxi(1, count)
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var timbre: String = mod.get_timbre()
	var rng: Vector2i = get_comfort_range(instrument_id, vocal_range_id)
	var root: int = _review_root(instrument_id, vocal_range_id, rng)
	var out: Array[Dictionary] = []
	var used_ids: Dictionary = {}
	var has_echo: bool = false
	var echo_seed: int = -1

	# 1. Due / rusty concepts from per-instrument skill memory (most urgent first)
	var due: Array[Dictionary] = AppState.get_due_review_skills(target_count, instrument_id)
	for skill in due:
		if out.size() >= target_count:
			break
		var ex: Dictionary = _make_review_ex_for_skill(skill, instrument_id, timbre, rng, root, out.size())
		if ex.is_empty():
			continue
		var sc: Dictionary = ex.get("skill_concept", {})
		used_ids[str(sc.get("concept_id", ""))] = true
		if str(ex.get("type", "")) == "echo_play":
			has_echo = true
		if echo_seed < 0 and str(sc.get("kind", "")) == "note":
			echo_seed = _concept_midi(str(sc.get("concept_id", "")), sc.get("meta", {}) as Dictionary, -1)
		out.append(ex)

	var weak: Array[int] = AppState.get_weak_notes(instrument_id, 4)
	if echo_seed < 0 and not weak.is_empty():
		echo_seed = weak[0]

	# 2. Guarantee at least 1 Call-and-Response Echo card (placed early as a musical warm-up)
	if not has_echo:
		var echo_notes: Array[int] = []
		if echo_seed >= 0:
			var s: int = _fit_midi_into_range(echo_seed, rng)
			echo_notes.append(s)
			if s - 4 >= rng.x:
				var s_dn: int = _diatonic_step_below(s)
				echo_notes.append(s_dn)
				echo_notes.append(_diatonic_step_below(s_dn))
			else:
				var s_up: int = _diatonic_step_above(s)
				echo_notes.append(s_up)
				echo_notes.append(_diatonic_step_above(s_up))
		else:
			echo_notes.append(root)
			echo_notes.append(root + 2)
			echo_notes.append(root + 4)
		var echo_ex: Dictionary = _build_echo_play_ex(instrument_id, echo_notes, "", "", rng)
		_finalize_review_ex(echo_ex, instrument_id, "Call & Response warm-up")
		used_ids[str((echo_ex["skill_concept"] as Dictionary).get("concept_id", ""))] = true
		if out.size() >= target_count:
			out.remove_at(out.size() - 1)
		out.insert(mini(1, out.size()), echo_ex)
		has_echo = true

	# 3. Day-1 friendly fill: weakest notes from note_mastery (capped so ear/echo variety remains)
	var weak_cap: int = maxi(1, int(ceil(float(target_count - out.size()) / 2.0)))
	var weak_added: int = 0
	for wm in weak:
		if out.size() >= target_count or weak_added >= weak_cap:
			break
		var w_cid: String = "note_%d" % wm
		if used_ids.has(w_cid):
			continue
		var w_ex: Dictionary = _make_review_ex_for_skill(
			{"concept_id": w_cid, "kind": "note", "label": MusicTheory.midi_to_full_name(wm), "meta": {"midi": wm}},
			instrument_id, timbre, rng, root, out.size()
		)
		if w_ex.is_empty():
			continue
		used_ids[w_cid] = true
		out.append(w_ex)
		weak_added += 1

	# 4. Musical ear & echo fundamentals (cycled safely until the session is full)
	var fundamentals: Array[Dictionary] = [
		{"concept_id": "interval_7", "kind": "interval", "label": "Perfect 5th", "meta": {"semitones": 7, "root": root}},
		{"concept_id": "rhythm_steady_quarters", "kind": "rhythm", "label": "Steady Quarter Beats", "meta": {"pattern_id": "steady_quarters"}},
		{"concept_id": "echo_fund_arp", "kind": "echo", "label": "Echo: Major Arpeggio", "meta": {"midis": [root, root + 4, root + 7]}},
		{"concept_id": "note_%d" % (root + 4), "kind": "note", "label": MusicTheory.midi_to_full_name(root + 4), "meta": {"midi": root + 4}},
		{"concept_id": "interval_4", "kind": "interval", "label": "Major 3rd", "meta": {"semitones": 4, "root": root}},
		{"concept_id": "echo_fund_down", "kind": "echo", "label": "Echo: Mi – Re – Do", "meta": {"midis": [root + 4, root + 2, root]}},
		{"concept_id": "note_%d" % (root + 7), "kind": "note", "label": MusicTheory.midi_to_full_name(root + 7), "meta": {"midi": root + 7}},
		{"concept_id": "interval_12", "kind": "interval", "label": "Octave", "meta": {"semitones": 12, "root": root}},
	]
	var guard: int = 0
	var f_idx: int = 0
	while out.size() < target_count and guard < target_count * 4 + fundamentals.size():
		guard += 1
		var fund: Dictionary = fundamentals[f_idx % fundamentals.size()]
		f_idx += 1
		var f_cid: String = str(fund.get("concept_id", ""))
		if used_ids.has(f_cid) and f_idx <= fundamentals.size():
			continue
		# Fundamentals intervals stay ear quizzes (even slot) — dedicated Echo cards already cover call & response
		var f_slot: int = 0 if str(fund.get("kind", "")) == "interval" else out.size()
		var f_ex: Dictionary = _make_review_ex_for_skill(fund, instrument_id, timbre, rng, root, f_slot)
		if f_ex.is_empty():
			continue
		used_ids[f_cid] = true
		out.append(f_ex)
	return out


static func _concept_midi(concept_id: String, meta: Dictionary, fallback: int) -> int:
	for key in ["midi", "target_midi", "note"]:
		if meta.has(key):
			var mv: int = int(meta[key])
			if mv >= 24 and mv <= 108:
				return mv
	var parts: PackedStringArray = concept_id.split("_")
	if parts.size() >= 2:
		var tail: String = parts[parts.size() - 1]
		if tail.is_valid_int():
			var tv: int = int(tail)
			if tv >= 24 and tv <= 108:
				return tv
	return fallback


static func _concept_semitones(concept_id: String, meta: Dictionary) -> int:
	for key in ["semitones", "semis", "interval"]:
		if meta.has(key) and str(meta[key]).is_valid_int():
			return clampi(int(meta[key]), 1, 12)
	if concept_id.begins_with("interval_"):
		var tail: String = concept_id.substr(9)
		if tail.is_valid_int():
			return clampi(int(tail), 1, 12)
	return 7


static func _concept_midis(concept_id: String, meta: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if meta.has("midis") and typeof(meta["midis"]) == TYPE_ARRAY:
		for raw_m in (meta["midis"] as Array):
			var mv: int = int(raw_m)
			if mv >= 24 and mv <= 108:
				out.append(mv)
	if out.is_empty() and concept_id.begins_with("echo_"):
		for part in concept_id.substr(5).split("_"):
			if part.is_valid_int():
				var pv: int = int(part)
				if pv >= 24 and pv <= 108:
					out.append(pv)
	return out


static func _finalize_review_ex(ex: Dictionary, instrument_id: String, reason: String) -> void:
	ex["is_smart_review"] = true
	ex["review_reason"] = reason
	# 3-Tier Notation Policy: Singing NEVER shows a sheet music staff — pitch bar only!
	if InstrumentRegistry.get_module(instrument_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		ex.erase("staff_clef")
		ex.erase("staff_midis")


static func _make_review_ex_for_skill(
	skill: Dictionary,
	instrument_id: String,
	timbre: String,
	rng: Vector2i,
	root: int,
	slot: int
) -> Dictionary:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var is_voice: bool = (mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY)
	var kind: String = str(skill.get("kind", "note")).strip_edges().to_lower()
	var cid: String = str(skill.get("concept_id", "")).strip_edges()
	var label: String = str(skill.get("label", cid))
	var meta: Dictionary = {}
	if typeof(skill.get("meta")) == TYPE_DICTIONARY:
		meta = (skill["meta"] as Dictionary).duplicate(true)
	var struggling: bool = int(skill.get("misses", 0)) > int(skill.get("hits", 0))
	var ex: Dictionary = {}
	var reason: String = "Rusty — time for a quick refresh!"

	match kind:
		"note":
			var m: int = _concept_midi(cid, meta, -1)
			if m < 0:
				return {}
			if is_voice or m < rng.x - 7 or m > rng.y + 7:
				m = _fit_midi_into_range(m, rng)
			if cid.is_empty():
				cid = "note_%d" % m
			label = MusicTheory.midi_to_full_name(m)
			meta["midi"] = m
			ex = _make_note_review_ex(instrument_id, timbre, m, slot)
		"vocal":
			var vm: int = _fit_midi_into_range(_concept_midi(cid, meta, root), rng)
			if is_voice and meta.has("peak_midi"):
				var g_start: int = _fit_midi_into_range(int(meta.get("start_midi", vm)), rng)
				var g_peak: int = _fit_midi_into_range(int(meta.get("peak_midi", vm + 7)), rng)
				var g_end: int = _fit_midi_into_range(int(meta.get("end_midi", g_start)), rng)
				ex = {
					"type": "mic_vocal_glide",
					"prompt": "Smart Review: Siren Glide %s → %s → %s!" % [MusicTheory.midi_to_full_name(g_start), MusicTheory.midi_to_full_name(g_peak), MusicTheory.midi_to_full_name(g_end)],
					"hint": "Slide smoothly like a siren — no steps, just one curved line of sound!",
					"start_midi": g_start,
					"peak_midi": g_peak,
					"end_midi": g_end,
					"timbre": "voice",
				}
			else:
				ex = _make_note_review_ex(instrument_id, timbre, vm, slot)
			if cid.is_empty():
				cid = "vocal_%d" % vm
		"chord":
			var sym: String = str(meta.get("chord_symbol", meta.get("symbol", "")))
			if sym.is_empty() and cid.begins_with("chord_"):
				sym = cid.substr(6)
			if sym.is_empty():
				return {}
			if cid.is_empty():
				cid = "chord_" + sym
			ex = _make_chord_review_ex(instrument_id, timbre, sym, rng, struggling)
		"interval":
			var semis: int = _concept_semitones(cid, meta)
			var i_root: int = _fit_midi_into_range(int(meta.get("root", root)), Vector2i(rng.x, maxi(rng.x, rng.y - semis)))
			if cid.is_empty():
				cid = "interval_%d" % semis
			if slot % 2 == 1:
				var jump: Array[int] = []
				jump.append(i_root)
				jump.append(i_root + semis)
				ex = _build_echo_play_ex(
					instrument_id,
					jump,
					"Echo the Jump! Listen to this %s, then %s it back!" % [MusicTheory.interval_name(semis), "sing" if is_voice else "play"],
					str(MusicTheory.INTERVALS.get(semis, {}).get("kid_hint", "Feel how far the second note leaps from the first!")),
					rng
				)
			else:
				ex = _make_interval_ex(i_root, semis, "voice" if is_voice else timbre)
		"rhythm":
			ex = _make_rhythm_review_ex(cid, meta)
			if cid.is_empty():
				cid = "rhythm_%s" % str(ex.get("pattern_id", "steady_quarters"))
		"echo":
			var e_midis: Array[int] = _concept_midis(cid, meta)
			if e_midis.size() < 2:
				e_midis.clear()
				e_midis.append(root)
				e_midis.append(root + 2)
				e_midis.append(root + 4)
			ex = _build_echo_play_ex(instrument_id, e_midis, "", "", rng)
			reason = "Call & Response ear training"
		_:
			var fm: int = _concept_midi(cid, meta, -1)
			if fm < 0:
				return {}
			kind = "note"
			cid = "note_%d" % fm
			ex = _make_note_review_ex(instrument_id, timbre, _fit_midi_into_range(fm, Vector2i(rng.x - 7, rng.y + 7)), slot)

	if ex.is_empty():
		return {}
	if struggling:
		reason = "You missed this recently — let's lock it in!"
	ex["skill_concept"] = _make_skill_concept(cid, kind, label, meta)
	_finalize_review_ex(ex, instrument_id, reason)
	return ex


static func _make_note_review_ex(instrument_id: String, timbre: String, m: int, slot: int) -> Dictionary:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var full_name: String = MusicTheory.midi_to_full_name(m)
	var solf: String = MusicTheory.midi_to_solfege(m)
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var v_ex: Dictionary = _make_mic_note_ex(m, "Smart Review: Sing %s (%s) and hold it steady!" % [full_name, solf], "voice" if instrument_id == MusicTheory.INSTRUMENT_VOICE else timbre)
		v_ex["hint"] = "Hear the target first, then glide your voice dot into the glowing %s bar." % full_name
		return v_ex

	var clef: String = mod.get_default_clef()
	if clef == "grand" or (mod.supports_two_hand() and clef == "treble" and m < 57):
		clef = "bass" if m < 60 else "treble"

	if slot % 2 == 1:
		# Identify the exact note from black-ink staff notation
		var correct: String = MusicTheory.midi_to_note_name(m)
		var choices: Array[String] = [correct]
		for raw_c in ["C", "D", "E", "F", "G", "A", "B"]:
			var c_str: String = str(raw_c)
			if c_str != correct and choices.size() < 4:
				choices.append(c_str)
		var shift: int = (slot + m) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		return {
			"type": "multiple_choice",
			"prompt": "Smart Review: Which note is this on the %s staff?" % clef.capitalize(),
			"hint": "Treble spaces spell F-A-C-E; lines are E-G-B-D-F." if clef == "treble" else "Bass lines are G-B-D-F-A; spaces are A-C-E-G.",
			"staff_clef": clef,
			"staff_midis": [m],
			"key_signature": "C",
			"force_black_ink": true,
			"audio_note": m,
			"timbre": timbre,
			"choices": rotated,
			"correct_index": rotated.find(correct),
		}

	# Play the exact rusty note inside a tiny read-from-staff phrase
	var below: int = _diatonic_step_below(m)
	return _make_staff_play_phrase_ex(
		instrument_id,
		timbre,
		clef,
		"C",
		"4/4",
		[m, below, m],
		[1.0, 1.0, 2.0],
		"Smart Review: Read & play this short phrase from the staff!",
		"The phrase starts and ends on your review note %s (%s) — find it first!" % [full_name, solf]
	)


static func _make_chord_review_ex(instrument_id: String, timbre: String, sym: String, rng: Vector2i, show_guide: bool) -> Dictionary:
	if instrument_id == MusicTheory.INSTRUMENT_PIANO and MusicTheory.PIANO_CHORDS.has(sym):
		var pc: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		return {
			"type": "piano_chord_build",
			"prompt": "Smart Review: Build %s (%s) on the piano!" % [str(pc["name"]), sym],
			"hint": str(pc["hint"]),
			"chord_symbol": sym,
			"target_midis": pc["midis"],
			"show_guide": show_guide,
			"timbre": "piano",
		}
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR and MusicTheory.GUITAR_CHORDS.has(sym):
		var g_ex: Dictionary = _make_guitar_chord_ex(sym, show_guide)
		g_ex["prompt"] = "Smart Review: " + str(g_ex["prompt"])
		return g_ex
	if instrument_id == MusicTheory.INSTRUMENT_UKULELE and MusicTheory.UKULELE_CHORDS.has(sym):
		var u_ex: Dictionary = _make_ukulele_chord_ex(sym, show_guide)
		u_ex["prompt"] = "Smart Review: " + str(u_ex["prompt"])
		return u_ex

	var raw_ch: Array[int] = MusicTheory.chord_symbol_to_midis(sym, 4)
	if raw_ch.is_empty():
		return {}
	var arp: Array[int] = _fit_phrase_into_range(raw_ch, rng)
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var a_prompt: String = "Smart Review: Play the %s chord as a rising arpeggio!" % sym
	if mod.get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		return _make_mic_melody_ex(arp, "Smart Review: Sing the %s chord arpeggio, note by note!" % sym, "voice" if instrument_id == MusicTheory.INSTRUMENT_VOICE else timbre)
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return _make_bowed_ex(instrument_id, arp, a_prompt, false, 72)
	if instrument_id in [MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI, MusicTheory.INSTRUMENT_TRUMPET]:
		return _make_wind_brass_ex(instrument_id, arp, a_prompt)
	var is_minor: bool = sym.length() >= 2 and sym.substr(1).begins_with("m") and not sym.substr(1).begins_with("maj")
	return _make_major_minor_ex(arp[0], "minor" if is_minor else "major", timbre)


static func _make_rhythm_review_ex(concept_id: String, meta: Dictionary) -> Dictionary:
	var pat: Dictionary = REVIEW_RHYTHM_PATTERNS[0]
	var wanted: String = str(meta.get("pattern_id", ""))
	if wanted.is_empty() and concept_id.begins_with("rhythm_"):
		wanted = concept_id.substr(7)
	var found: bool = false
	for raw_p in REVIEW_RHYTHM_PATTERNS:
		var p: Dictionary = raw_p
		if str(p["id"]) == wanted:
			pat = p
			found = true
			break
	if not found and not concept_id.is_empty():
		pat = REVIEW_RHYTHM_PATTERNS[absi(hash(concept_id)) % REVIEW_RHYTHM_PATTERNS.size()]
	var beats: Array = pat["beats"]
	if meta.has("beats") and typeof(meta["beats"]) == TYPE_ARRAY and not (meta["beats"] as Array).is_empty():
		beats = meta["beats"]
	return {
		"type": "rhythm_tap",
		"prompt": "Smart Review: " + str(pat["prompt"]),
		"hint": str(pat["hint"]),
		"bpm": int(meta.get("bpm", pat["bpm"])),
		"beats": beats.duplicate(),
		"total_beats": float(meta.get("total_beats", 4.0)),
		"pattern_id": str(pat["id"]),
	}
