class_name ExerciseGenerator
extends RefCounted

# Generates structured interactive exercises across all 5 instruments:
#   Piano, Guitar, Violin, Cello, Singing
# Supported exercise types:
#   - "multiple_choice", "piano_find", "piano_chord_build", "guitar_string_find",
#     "guitar_chord_build", "rhythm_tap", "mic_pitch_match", "mic_melody_sing",
#     "bowed_play_along" (Violin/Cello teacher intonation + optional metronome!),
#     "chord_progression" (Piano/Guitar chord combinations trainer!),
#     "scale_play" (Major & Minor scales adapted to active instrument!)


static func generate_for_lesson(
	lesson: Dictionary,
	instrument_id: String,
	vocal_range_id: String = "kids"
) -> Array[Dictionary]:
	var gen_id: String = str(lesson.get("generator", "basics_high_low"))
	var timbre: String = str(MusicTheory.INSTRUMENTS.get(instrument_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])["timbre"])
	var vrange := MusicTheory.get_vocal_range(vocal_range_id)
	var home: int = int(vrange["home_midi"])

	match gen_id:
		"basics_high_low":
			return _gen_high_low(timbre)
		"basics_notes":
			return _gen_basics_notes(instrument_id, timbre, home)
		"basics_pitch_match":
			return _gen_pitch_match_mix(instrument_id, timbre, home)
		"piano_keys":
			return _gen_piano_keys()
		"piano_chords_major":
			return _gen_piano_chords(["C", "F", "G"])
		"piano_chords_minor":
			return _gen_piano_chords(["Am", "Dm", "Em", "C"])
		"piano_chord_combos":
			return _gen_chord_combos(MusicTheory.INSTRUMENT_PIANO)
		"guitar_strings":
			return _gen_guitar_strings()
		"guitar_chords_1":
			return _gen_guitar_chords(["Em", "C", "G"])
		"guitar_chords_2":
			return _gen_guitar_chords(["D", "Am", "E", "A"])
		"guitar_chord_combos":
			return _gen_chord_combos(MusicTheory.INSTRUMENT_GUITAR)
		"guitar_flamenco_world":
			return _gen_guitar_flamenco_world()
		"flute_first_notes":
			return _gen_flute_first_notes()
		"flute_fingerings_2oct":
			return _gen_flute_2oct()
		"flute_celtic_play_along":
			return _gen_flute_celtic()
		"dizi_open_holes":
			return _gen_dizi_open_holes()
		"dizi_pentatonic_melody":
			return _gen_dizi_pentatonic()
		"dizi_overblow_2oct":
			return _gen_dizi_overblow()
		"trumpet_valve_basics":
			return _gen_trumpet_valves()
		"trumpet_lip_partials":
			return _gen_trumpet_partials()
		"trumpet_fanfare_blues":
			return _gen_trumpet_fanfare_blues()
		"world_east_asian":
			return _gen_world_scale_lesson(["chinese_gong", "japanese_hirajoshi", "japanese_yo"], instrument_id, timbre)
		"world_hijaz_raga":
			return _gen_world_scale_lesson(["indian_bhairav", "arabic_hijaz", "spanish_flamenco"], instrument_id, timbre)
		"world_blues_celtic":
			return _gen_world_scale_lesson(["blues_scale", "celtic_dorian", "indian_yaman"], instrument_id, timbre)
		"world_ear_explorer":
			return _gen_world_ear_quiz()
		"ukulele_strings":
			return _gen_ukulele_strings()
		"ukulele_chords_1":
			return _gen_ukulele_chords(["C", "Am", "F"])
		"ukulele_chords_2":
			return _gen_ukulele_chords(["G", "G7", "Dm", "A"])
		"ukulele_chord_combos":
			return _gen_chord_combos(MusicTheory.INSTRUMENT_UKULELE)
		"violin_open_strings":
			return _gen_bowed_open_strings(MusicTheory.INSTRUMENT_VIOLIN)
		"violin_first_pos":
			return _gen_bowed_first_pos(MusicTheory.INSTRUMENT_VIOLIN)
		"violin_play_along":
			return _gen_bowed_play_along_pieces(MusicTheory.INSTRUMENT_VIOLIN)
		"cello_open_strings":
			return _gen_bowed_open_strings(MusicTheory.INSTRUMENT_CELLO)
		"cello_first_pos":
			return _gen_bowed_first_pos(MusicTheory.INSTRUMENT_CELLO)
		"cello_play_along":
			return _gen_bowed_play_along_pieces(MusicTheory.INSTRUMENT_CELLO)
		"sing_warmup":
			return _gen_sing_warmup(home)
		"sing_solfege":
			return _gen_sing_solfege(home)
		"sing_intervals":
			return _gen_sing_intervals(home)
		"sing_melodies":
			return _gen_sing_melodies(home)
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
	vocal_range_id: String = "kids"
) -> Array[Dictionary]:
	var timbre: String = str(MusicTheory.INSTRUMENTS.get(instrument_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])["timbre"])
	var vrange := MusicTheory.get_vocal_range(vocal_range_id)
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
	var inst_info: Dictionary = MusicTheory.INSTRUMENTS.get(instrument_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])
	var timbre: String = str(inst_info["timbre"])

	var clef: String = "treble"
	var key_sig: String = "C"
	var prefer_flats: bool = false
	var pool: Array[int] = [60, 62, 64, 65, 67, 69, 71, 72, 74, 76]

	match instrument_id:
		MusicTheory.INSTRUMENT_PIANO:
			clef = "grand"
			pool = [48, 50, 52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79]
		MusicTheory.INSTRUMENT_CELLO:
			clef = "bass"
			pool = [36, 38, 40, 41, 43, 45, 47, 48, 50, 52, 53, 55, 57, 59, 60]
		MusicTheory.INSTRUMENT_VIOLIN:
			clef = "treble"
			pool = [55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81]
		MusicTheory.INSTRUMENT_GUITAR:
			clef = "treble"
			pool = [52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72]
		MusicTheory.INSTRUMENT_UKULELE:
			clef = "treble"
			pool = [60, 62, 64, 65, 67, 69, 71, 72, 74, 76]
		MusicTheory.INSTRUMENT_FLUTE:
			clef = "treble"
			pool = [62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81, 83, 84]
		MusicTheory.INSTRUMENT_DIZI:
			clef = "treble"
			key_sig = "D"
			pool = [69, 71, 74, 76, 78, 79, 81, 83, 86]
		MusicTheory.INSTRUMENT_TRUMPET:
			clef = "treble"
			pool = [60, 62, 64, 65, 67, 69, 71, 72, 74]
		MusicTheory.INSTRUMENT_VOICE:
			clef = "treble"
			pool = [60, 62, 64, 65, 67, 69, 71, 72]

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
			_make_guitar_string_ex(3, "Pluck the open G string!"),
			_make_guitar_string_ex(5, "Tap the thinnest, highest string: High e!"),
			_make_ear_note_ex(64, [60, 62, 64, 67], timbre),
		]
	if instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		return _gen_ukulele_strings()
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		return _gen_bowed_open_strings(MusicTheory.INSTRUMENT_VIOLIN)
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return _gen_bowed_open_strings(MusicTheory.INSTRUMENT_CELLO)
	if instrument_id == MusicTheory.INSTRUMENT_FLUTE:
		return _gen_flute_first_notes()
	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		return _gen_dizi_open_holes()
	if instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		return _gen_trumpet_valves()
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return [
			_make_mic_note_ex(home, "Sing 'Do' (%s) — watch the Pitch Meter turn green!" % MusicTheory.midi_to_full_name(home), "voice"),
			_make_mic_note_ex(home + 2, "Now step up to 'Re' (%s)!" % MusicTheory.midi_to_full_name(home + 2), "voice"),
			_make_mic_note_ex(home + 4, "Bright 'Mi' (%s) — hold it steady!" % MusicTheory.midi_to_full_name(home + 4), "voice"),
			_make_mic_melody_ex([home, home + 2, home + 4], "Put them together: Sing Do – Re – Mi!", "voice"),
		]
	return [
		_make_piano_find_ex(60, "Find Middle C (Red Do) on the piano!", false),
		_make_piano_find_ex(62, "Find D (Orange Re) — right between the 2 black keys!", false),
		_make_piano_find_ex(64, "Find E (Yellow Mi) on the keyboard!", false),
		_make_piano_find_ex(67, "Find G (Teal Sol) on the piano!", false),
		_make_piano_find_ex(65, "Mystery Ear Note! Listen and tap the matching key!", true),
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
	var exs: Array[Dictionary] = [
		_make_mic_note_ex(home, "Sing or play %s into your mic!" % MusicTheory.midi_to_full_name(home), timbre),
		_make_mic_note_ex(home + 4, "Can you match %s? Hold it steady!" % MusicTheory.midi_to_full_name(home + 4), timbre),
		_make_mic_note_ex(home + 7, "Leap up and match %s!" % MusicTheory.midi_to_full_name(home + 7), timbre),
		_make_ear_note_ex(65, [60, 64, 65, 69], timbre),
	]
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7], "Sing the rising Do – Mi – Sol pattern!", "voice"))
	return exs


static func _gen_piano_keys() -> Array[Dictionary]:
	return [
		_make_piano_find_ex(60, "Tap C4 (just left of the group of 2 black keys)!", false),
		_make_piano_find_ex(65, "Tap F4 (just left of the group of 3 black keys)!", false),
		_make_piano_find_ex(69, "Tap A4 on the piano!", false),
		_make_piano_find_ex(71, "Tap B4 (just right of the 3 black keys)!", false),
		_make_piano_find_ex(64, "Ear Test: Listen and tap the matching piano key!", true),
	]


static func _gen_piano_chords(symbols: Array) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		var sym: String = str(symbols[i])
		var chord: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		exs.append({
			"type": "piano_chord_build",
			"prompt": "Build the %s (%s) chord on the piano!" % [chord["name"], sym],
			"hint": chord["hint"],
			"chord_symbol": sym,
			"target_midis": chord["midis"],
			"show_guide": i < 2,
			"timbre": "piano",
		})
	var target_sym: String = str(symbols[0])
	var target_chord: Dictionary = MusicTheory.PIANO_CHORDS[target_sym]
	var choices: Array[String] = []
	for s in symbols:
		choices.append(str(MusicTheory.PIANO_CHORDS[s]["name"]))
	if choices.size() < 3:
		choices.append("A Minor")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Listen to this piano chord! Which chord is it?",
		"hint": "Tap Listen Again if you want another hear.",
		"audio_chord": target_chord["midis"],
		"timbre": "piano",
		"choices": choices,
		"correct_index": 0,
	})
	return exs


static func _gen_guitar_strings() -> Array[Dictionary]:
	return [
		_make_guitar_string_ex(0, "Pluck String 6 — Low E (thickest string)!"),
		_make_guitar_string_ex(1, "Pluck String 5 — A string!"),
		_make_guitar_string_ex(2, "Pluck String 4 — D string!"),
		_make_guitar_string_ex(3, "Pluck String 3 — G string!"),
		_make_guitar_string_ex(4, "Pluck String 2 — B string!"),
		_make_guitar_string_ex(5, "Pluck String 1 — High e (thinnest string)!"),
	]


static func _gen_guitar_chords(symbols: Array) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		var sym: String = str(symbols[i])
		exs.append(_make_guitar_chord_ex(sym, i < 2))
	var quiz_sym: String = str(symbols[0])
	var choices: Array[String] = []
	for s in symbols:
		choices.append(str(MusicTheory.GUITAR_CHORDS[s]["name"]))
	if choices.size() < 3:
		choices.append("D Major")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Look at this Guitar Chord Diagram and hear it strummed! Which chord is it?",
		"hint": MusicTheory.GUITAR_CHORDS[quiz_sym]["hint"],
		"guitar_diagram": quiz_sym,
		"audio_guitar_chord": quiz_sym,
		"timbre": "guitar",
		"choices": choices,
		"correct_index": 0,
	})
	return exs


static func _gen_chord_combos(instrument_id: String) -> Array[Dictionary]:
	return [
		_make_chord_progression_ex(instrument_id, "two_chord_jam"),
		_make_chord_progression_ex(instrument_id, "pop_classic"),
		_make_chord_progression_ex(instrument_id, "campfire"),
		_make_chord_progression_ex(instrument_id, "minor_story"),
	]


static func _gen_ukulele_strings() -> Array[Dictionary]:
	return [
		_make_ukulele_string_ex(0, "Pluck String 4 — Top G string (Good)!"),
		_make_ukulele_string_ex(1, "Pluck String 3 — Thickest C string (Cats)!"),
		_make_ukulele_string_ex(2, "Pluck String 2 — E string (Eat)!"),
		_make_ukulele_string_ex(3, "Pluck String 1 — High A string (Apples)!"),
	]


static func _gen_ukulele_chords(symbols: Array) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		var sym: String = str(symbols[i])
		exs.append(_make_ukulele_chord_ex(sym, i < 2))
	var quiz_sym: String = str(symbols[0])
	var choices: Array[String] = []
	for s in symbols:
		choices.append(str(MusicTheory.UKULELE_CHORDS[s]["name"]))
	if choices.size() < 3:
		choices.append("G Major")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Look at this Ukulele Chord Diagram and hear it strummed! Which chord is it?",
		"hint": MusicTheory.UKULELE_CHORDS[quiz_sym]["hint"],
		"ukulele_diagram": quiz_sym,
		"audio_ukulele_chord": quiz_sym,
		"timbre": "ukulele",
		"choices": choices,
		"correct_index": 0,
	})
	return exs


# --- Violin & Cello Bowed String Generators ---

static func _gen_bowed_open_strings(instrument_id: String) -> Array[Dictionary]:
	var is_violin := instrument_id == MusicTheory.INSTRUMENT_VIOLIN
	var opens: Array = MusicTheory.BOWED_TUNINGS[instrument_id]["open_midis"]
	var label := "Violin" if is_violin else "Cello"
	return [
		_make_bowed_ex(instrument_id, [int(opens[0]), int(opens[1])], "%s Open Strings: Bow %s then %s right in the green!" % [label, MusicTheory.midi_to_full_name(int(opens[0])), MusicTheory.midi_to_full_name(int(opens[1]))], false, 68),
		_make_bowed_ex(instrument_id, [int(opens[2]), int(opens[3])], "%s Open Strings: Bow %s then %s smoothly!" % [label, MusicTheory.midi_to_full_name(int(opens[2])), MusicTheory.midi_to_full_name(int(opens[3]))], false, 68),
		_make_bowed_ex(instrument_id, [int(opens[0]), int(opens[1]), int(opens[2]), int(opens[3])], "All 4 Open Strings in a row! Try toggling Metronome mode!", true, 72),
	]


static func _gen_bowed_first_pos(instrument_id: String) -> Array[Dictionary]:
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [43, 45, 47, 48], "Cello G String (1st Position): G – A – B – C!", false, 68),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 52, 54, 55], "Cello D String (1st Position): D – E – F# – G!", false, 68),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 52, 54, 55, 57], "Climb up to open A string: D – E – F# – G – A!", true, 72),
		]
	return [
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 64, 66, 67], "Violin D String (1st Position): D – E – F# – G!", false, 72),
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [69, 71, 73, 74], "Violin A String (1st Position): A – B – C# – D!", false, 72),
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 64, 66, 67, 69], "Climb cleanly across to open A: D – E – F# – G – A!", true, 76),
	]


static func _gen_bowed_play_along_pieces(instrument_id: String) -> Array[Dictionary]:
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		return [
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [54, 54, 55, 57, 57, 55, 54, 52], "Cello Play-Along: Ode to Joy (Part 1) — turn on Metronome!", true, 76),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [50, 50, 52, 54, 54, 52, 52], "Cello Play-Along: Ode to Joy (Part 2) — listen for clean intonation!", true, 76),
			_make_bowed_ex(MusicTheory.INSTRUMENT_CELLO, [43, 43, 50, 50, 52, 52, 50], "Cello Play-Along: Twinkle Theme on G & D strings!", true, 74),
		]
	return [
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [62, 62, 69, 69, 71, 71, 69], "Violin Play-Along: Twinkle (Part 1) — try Metronome mode!", true, 78),
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [67, 67, 66, 66, 64, 64, 62], "Violin Play-Along: Twinkle (Part 2) — watch F# & E intonation!", true, 78),
		_make_bowed_ex(MusicTheory.INSTRUMENT_VIOLIN, [66, 66, 67, 69, 69, 67, 66, 64], "Violin Play-Along: Ode to Joy in D Major!", true, 80),
	]


# --- Major & Minor Scales Generator (for ALL 5 instruments!) ---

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

	# Piano default: play 1-octave scales step-by-step on the keyboard!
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


# --- Singing / Staff / Rhythm / Intervals / Boss ---

static func _gen_sing_warmup(home: int) -> Array[Dictionary]:
	return [
		_make_mic_note_ex(home, "Deep breath! Sing and hold %s ('Laaa')" % MusicTheory.midi_to_full_name(home), "voice"),
		_make_mic_note_ex(home + 2, "Step gently up and hold %s ('Laaa')" % MusicTheory.midi_to_full_name(home + 2), "voice"),
		_make_mic_note_ex(home + 4, "Smile bright and hold %s ('Miii')" % MusicTheory.midi_to_full_name(home + 4), "voice"),
		_make_mic_note_ex(home + 5, "Hold %s steady until the star ring fills!" % MusicTheory.midi_to_full_name(home + 5), "voice"),
	]


static func _gen_sing_solfege(home: int) -> Array[Dictionary]:
	return [
		_make_mic_melody_ex([home, home + 2, home + 4], "Climb the steps: Sing Do – Re – Mi!", "voice"),
		_make_mic_melody_ex([home + 4, home + 2, home], "Slide back down: Sing Mi – Re – Do!", "voice"),
		_make_mic_melody_ex([home, home + 2, home + 4, home + 5], "Go one step higher: Do – Re – Mi – Fa!", "voice"),
		_make_mic_melody_ex([home + 7, home + 5, home + 4, home], "Gentle vocal wave: Sol – Fa – Mi – Do!", "voice"),
	]


static func _gen_sing_intervals(home: int) -> Array[Dictionary]:
	return [
		_make_mic_melody_ex([home, home + 4], "Sing a Happy Major 3rd jump (Do -> Mi)!", "voice"),
		_make_mic_melody_ex([home, home + 7], "Sing a Hero Perfect 5th jump (Do -> Sol)!", "voice"),
		_make_mic_melody_ex([home, home + 5, home + 7], "Step & leap: Do -> Fa -> Sol!", "voice"),
		_make_mic_melody_ex([home, home + 12], "Big Octave Leap! Jump from low Do to high Do!", "voice"),
	]


static func _gen_sing_melodies(home: int) -> Array[Dictionary]:
	return [
		_make_mic_melody_ex([home, home, home + 7, home + 7], "Twinkle Twinkle opening: Do – Do – Sol – Sol!", "voice"),
		_make_mic_melody_ex([home + 4, home + 2, home, home + 2], "Mary Had a Little Lamb: Mi – Re – Do – Re!", "voice"),
		_make_mic_melody_ex([home, home + 2, home + 4, home], "Frère Jacques: Do – Re – Mi – Do!", "voice"),
		_make_mic_melody_ex([home, home + 4, home + 7, home + 4], "Happy Songbird Arpeggio: Do – Mi – Sol – Mi!", "voice"),
	]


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
	var is_cello: bool = (instrument_id == MusicTheory.INSTRUMENT_CELLO)
	var clef: String = "bass" if is_cello else "treble"
	var g_scale_midis: Array[int] = [67, 69, 71, 72, 74, 76, 78, 79]
	if is_cello:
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
	if is_cello:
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
			"staff_midis": [54] if is_cello else [66],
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
			"staff_midis": [46] if is_cello else [70],
			"key_signature": "F",
			"prefer_flats": true,
			"force_black_ink": true,
			"audio_note": 46 if is_cello else 70,
			"timbre": timbre,
			"choices": ["B Natural", "Bb (B-Flat!)", "F# (F-Sharp)", "C Natural"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "Many pop, jazz, and brass songs use Bb Major (2 Flats ♭). Which TWO notes are flat in Bb Major?",
			"hint": "Order of flats starts B – E – A – D, so 2 flats are always Bb and Eb!",
			"staff_clef": clef,
			"staff_midis": [46, 51] if is_cello else [70, 75],
			"key_signature": "Bb",
			"prefer_flats": true,
			"force_black_ink": true,
			"audio_melody": [46, 48, 50, 51, 53] if is_cello else [70, 72, 74, 75, 77],
			"timbre": timbre,
			"choices": ["F# and C#", "Bb and Eb", "Ab and Db", "C# and G#"],
			"correct_index": 1,
		},
		{
			"type": "multiple_choice",
			"prompt": "In G Major (1♯ F#), you spot a Natural sign (♮) right before an F note! What does it tell you?",
			"hint": "A Natural sign (♮) cancels the sharp or flat for the rest of that bar!",
			"staff_clef": clef,
			"staff_midis": [54, 53] if is_cello else [66, 65],
			"key_signature": "G",
			"prefer_flats": false,
			"force_black_ink": true,
			"audio_melody": [54, 53] if is_cello else [66, 65],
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
	else:
		exs.append(_make_chord_progression_ex(MusicTheory.INSTRUMENT_PIANO, "pop_classic"))
	exs.append({
		"type": "multiple_choice",
		"prompt": "Read this %s Clef note to win the Boss Trophy!" % ("Bass" if instrument_id == MusicTheory.INSTRUMENT_CELLO else "Treble"),
		"hint": "Count lines and spaces carefully!",
		"staff_clef": "bass" if instrument_id == MusicTheory.INSTRUMENT_CELLO else "treble",
		"staff_midis": [50 if instrument_id == MusicTheory.INSTRUMENT_CELLO else 72],
		"audio_note": 50 if instrument_id == MusicTheory.INSTRUMENT_CELLO else 72,
		"timbre": timbre,
		"choices": ["A", "C", "D", "G"],
		"correct_index": 2 if instrument_id == MusicTheory.INSTRUMENT_CELLO else 1,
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


static func _make_ear_note_ex(target_midi: int, pool: Array, timbre: String) -> Dictionary:
	var choices: Array[String] = []
	var correct_idx := 0
	for i in range(pool.size()):
		var m := int(pool[i])
		choices.append("%s (%s)" % [MusicTheory.midi_to_note_name(m), MusicTheory.midi_to_solfege(m)])
		if m == target_midi:
			correct_idx = i
	return {
		"type": "multiple_choice",
		"prompt": "Listen carefully! Which note did you hear?",
		"hint": "Tap Listen Again to compare the pitch.",
		"audio_note": target_midi,
		"staff_clef": "bass" if timbre == "cello" else "treble",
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
	var timbre := "piano"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		timbre = "guitar"
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		timbre = "ukulele"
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
		_:
			# Piano: 2-Octave C3-C5 & High C4-C6 exact-octave navigation!
			return [
				_make_piano_find_ex(48, "Find Low C3 (Left-Hand Bass Octave) on the 2-Octave Piano!", false, 48, 72, true),
				_make_piano_find_ex(60, "Now jump up to Middle C4!", false, 48, 72, true),
				_make_piano_find_ex(72, "Now leap to High C5 (top of the 2-Octave keyboard)!", false, 48, 72, true),
				_make_piano_find_ex(55, "Find Bass G3 in the lower octave!", false, 48, 72, true),
				_make_piano_find_ex(84, "High Treble Explorer: Find High C6 (2 octaves above Middle C)!", false, 60, 84, true),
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
		_:
			# Piano 2-Octave Scales & Arpeggios!
			return [
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(48, "major", false, 2), "2-Octave C Major Scale (C3 -> C5 across Bass & Treble!)", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(55, "major", false, 2), "2-Octave G Major Scale (G3 -> G5 — watch F# in both octaves!)", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, [48, 52, 55, 60, 64, 67, 72], "2-Octave C Major Arpeggio (C3–E3–G3–C4–E4–G4–C5)!", "major"),
				_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, MusicTheory.get_scale_midis(57, "minor", false, 2), "2-Octave A Natural Minor Scale (A3 -> A5)!", "minor"),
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
	else:
		exs.append(_make_mic_melody_ex([home + 7, home + 7, home + 9, home + 7, home + 4], "Sing this catchy Pop Chorus hook!", "voice"))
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
	var is_cello: bool = (instrument_id == MusicTheory.INSTRUMENT_CELLO)
	var color_teach_card: Dictionary = {
		"title": "Pop Color Chords: 7ths, Add9 & Sus4",
		"body": "Adding one extra sparkle note transforms plain triads into dreamy modern pop chords: Fmaj7 (F–A–C–E), Am7 (A–C–E–G), Cadd9, and floating Dsus4!",
		"clef": "bass" if is_cello else "treble",
		"midis": [41, 45, 48, 52] if is_cello else [65, 69, 72, 76],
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
	else:
		exs = [
			_make_mic_melody_ex([home, home + 4, home + 7, home + 11], "Sing a dreamy Pop Major 7th Arpeggio!", "voice"),
			_make_mic_melody_ex([home, home + 3, home + 7, home + 10], "Sing a smooth Pop Minor 7th Arpeggio!", "voice"),
			_make_major_minor_ex(65, "major", timbre),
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


# --- Flute, Dizi, Trumpet, Flamenco Guitar & World Cultural Scales Generators ---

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
		"timbre": instrument_id,
	}


static func _gen_flute_first_notes() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [71, 69, 67], "Flute Starter Trio: Play B4 -> A4 -> G4 with smooth, warm breath!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [71, 69, 67, 69, 71, 71, 71], "Hot Cross Buns & Mary Phrase on Concert Flute!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [67, 69, 71, 72], "Add High C5 (just Left Index + Pinky Eb key!): G -> A -> B -> C!"),
	]


static func _gen_flute_2oct() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [62, 64, 66, 67, 69, 71, 73, 74], "Lower Register Flute: D4 Major Scale up to D5!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [74, 76, 78, 79, 81, 83, 84], "Upper Register Flute: Focus faster air from D5 up to soaring C6!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, [62, 74, 67, 79, 72, 84], "Flute Octave Slurs: Leap smoothly between Low & High registers!"),
	]


static func _gen_flute_celtic() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, MusicTheory.get_world_scale_midis("celtic_dorian", 62, false), "Irish Celtic Dorian Scale on Flute (D – E – F – G – A – B – C – D)!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, MusicTheory.WORLD_SCALES["japanese_yo"]["sample_melody"], "Japanese Yo Folk Flute Melody (Bright Ghibli meadow vibe!)"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_FLUTE, MusicTheory.WORLD_SCALES["japanese_hirajoshi"]["sample_melody"], "Japanese Hirajoshi Flute Phrase (Peaceful temple scale!)"),
	]


static func _gen_dizi_open_holes() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [74, 76, 78], "Dizi Key of D Basics: Top 3 holes closed = Do(D5) -> Re(E5) -> Mi(F#5)!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [69, 71, 74, 76, 78], "All 6 Holes Closed = Low Sol(A4)! Climb A4 -> B4 -> D5 -> E5 -> F#5!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [74, 76, 78, 79, 81], "Forked Finger 4(G5) & Sol(A5): Play Do – Re – Mi – Fa – Sol on Dizi!"),
	]


static func _gen_dizi_pentatonic() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, MusicTheory.get_world_scale_midis("chinese_gong", 74, false), "Chinese Gong Pentatonic on Dizi (D5 – E5 – F#5 – A5 – B5 – D6)!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [74, 76, 78, 81, 83, 81, 78, 76, 74], "Lyrical Dizi Folk Phrase (Jasmine Flower pentatonic contours!)"),
		{
			"type": "multiple_choice",
			"prompt": "What gives the Chinese Bamboo Dizi its signature bright, singing, slightly reedy buzz?",
			"hint": "Look at the extra hole between the blow hole and the 6 finger holes!",
			"audio_melody": [74, 76, 78, 81],
			"timbre": "dizi",
			"choices": ["The shimmering Dimo (rice-paper bamboo membrane)!", "Steel guitar strings", "Three brass valves"],
			"correct_index": 0,
		},
	]


static func _gen_dizi_overblow() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [69, 81, 71, 83, 74, 86], "Dizi Overblow Practice: Same fingers, faster focused air leaps an octave!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, [69, 71, 74, 76, 78, 81, 83, 86], "Full 1.5-Octave Chinese Pentatonic Climb on Dizi (A4 -> D6)!"),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_DIZI, MusicTheory.WORLD_SCALES["japanese_yo"]["sample_melody"], "Bonus East Asian Tune: Japanese Yo Scale on Dizi!"),
	]


static func _gen_trumpet_valves() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [58, 60, 62, 63, 65], "Trumpet First 5 Notes (Concert Bb3–F4 / Written C4–G4): Press the brass valves!", true),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [58, 62, 65, 62, 58], "Trumpet Open & 1-2 Fanfare (Written C – E – G – E – C)!", true),
		{
			"type": "multiple_choice",
			"prompt": "How many piston valves does a standard Bb Trumpet use to play every chromatic note?",
			"hint": "Combined with different lip-buzz partials, just a few valves cover over 2.5 octaves!",
			"audio_melody": [58, 65, 70],
			"timbre": "trumpet",
			"choices": ["3 valves + lip buzz partials!", "12 valves", "88 keys"],
			"correct_index": 0,
		},
	]


static func _gen_trumpet_partials() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [58, 65, 70, 74], "Zero-Valve Lip Slurs! Play Concert Bb3 -> F4 -> Bb4 -> D5 ALL OPEN!", false),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [65, 67, 69, 70, 72], "Upper-Middle Trumpet Climb (Written G4 up to D5)!", true),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [70, 65, 62, 58], "Bold Brass Descending Arpeggio (Bb4 -> F4 -> D4 -> Bb3)!", false),
	]


static func _gen_trumpet_fanfare_blues() -> Array[Dictionary]:
	return [
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.get_world_scale_midis("blues_scale", 60, false), "Soulful Trumpet Blues Scale (C – Eb – F – F# Blue Note – G – Bb – C)!", false),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [58, 65, 65, 70, 70, 74, 70], "Hero Brass Pop Fanfare Hook!", false),
		_make_wind_brass_ex(MusicTheory.INSTRUMENT_TRUMPET, [60, 63, 65, 66, 67, 65, 63, 60], "Jazz & Pop Trumpet Blues Riff!", false),
	]


static func _gen_guitar_flamenco_world() -> Array[Dictionary]:
	return [
		_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_world_scale_midis("spanish_flamenco", 52, false), "Spanish Flamenco Guitar Scale (E Phrygian Dominant: E – F – G# – A – B – C – D – E)!", "minor", 1, 5),
		_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_world_scale_midis("blues_scale", 40, false), "Guitar Blues Scale on Low E String (E – G – A – Bb Blue Note – B – D – E)!", "minor", 1, 5),
		_make_scale_play_ex(MusicTheory.INSTRUMENT_GUITAR, MusicTheory.get_world_scale_midis("japanese_hirajoshi", 50, false), "Japanese Hirajoshi on Guitar (D string up the neck)!", "minor", 1, 5),
	]


static func _gen_world_scale_lesson(scale_ids: Array, instrument_id: String, timbre: String) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for sid_raw in scale_ids:
		var sid: String = str(sid_raw)
		var ws: Dictionary = MusicTheory.WORLD_SCALES[sid]
		var root_m: int = int(ws["root_midi"])
		if instrument_id == MusicTheory.INSTRUMENT_CELLO:
			root_m -= 12
		elif instrument_id == MusicTheory.INSTRUMENT_DIZI and root_m < 69:
			root_m += 12
		var midis := MusicTheory.get_world_scale_midis(sid, root_m, false)
		var prompt := "%s — %s (%s)!" % [str(ws["culture"]), str(ws["name"]), str(ws["formula"])]

		if instrument_id in [MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI, MusicTheory.INSTRUMENT_TRUMPET]:
			exs.append(_make_wind_brass_ex(instrument_id, midis, prompt, false))
		elif instrument_id in [MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO]:
			exs.append(_make_bowed_ex(instrument_id, midis, prompt, false, 72))
		elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
			exs.append(_make_mic_melody_ex(midis.slice(0, mini(6, midis.size())), prompt, "voice"))
		elif instrument_id in [MusicTheory.INSTRUMENT_GUITAR, MusicTheory.INSTRUMENT_UKULELE]:
			exs.append(_make_scale_play_ex(instrument_id, midis, prompt, "minor", 1, 7))
		else:
			exs.append(_make_scale_play_ex(MusicTheory.INSTRUMENT_PIANO, midis, prompt, "minor"))
	# Add a quick listening reflection question at the end
	var first_ws: Dictionary = MusicTheory.WORLD_SCALES[str(scale_ids[0])]
	exs.append({
		"type": "multiple_choice",
		"prompt": "Listen to this cultural phrase! Which musical tradition does it come from?",
		"hint": str(first_ws["story"]),
		"audio_melody": first_ws["sample_melody"],
		"timbre": str(MusicTheory.INSTRUMENTS[str(first_ws["signature_inst"])]["timbre"]),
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
			"timbre": str(MusicTheory.INSTRUMENTS[str(ws["signature_inst"])]["timbre"]),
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
