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
			return _gen_staff_notes([65, 69, 72, 76], "treble", timbre)
		"staff_treble_lines":
			return _gen_staff_notes([64, 67, 71, 74, 77], "treble", timbre)
		"staff_bass_basics":
			return _gen_staff_notes([43, 45, 47, 48, 50, 52, 55], "bass", timbre)
		"rhythm_values":
			return _gen_rhythm_values()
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


static func _gen_staff_notes(midis: Array, clef: String, timbre: String) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	var all_choices := ["C", "D", "E", "F", "G", "A", "B"]
	for i in range(mini(5, midis.size())):
		var m := int(midis[i])
		var correct := MusicTheory.midi_to_note_name(m)
		var choices: Array[String] = [correct]
		for c in all_choices:
			if c != correct and choices.size() < 4:
				choices.append(c)
		var shift := (i + m) % choices.size()
		var rotated: Array[String] = []
		for k in range(choices.size()):
			rotated.append(choices[(k + shift) % choices.size()])
		var correct_idx := rotated.find(correct)
		var hint := "Treble spaces spell F-A-C-E; lines are E-G-B-D-F." if clef == "treble" else "Bass lines are G-B-D-F-A; spaces are A-C-E-G."
		exs.append({
			"type": "multiple_choice",
			"prompt": "Which note is shown on the %s staff?" % clef.capitalize(),
			"hint": hint,
			"staff_clef": clef,
			"staff_midis": [m],
			"audio_note": m,
			"timbre": timbre,
			"choices": rotated,
			"correct_index": correct_idx,
		})
	return exs


static func _gen_rhythm_values() -> Array[Dictionary]:
	return [
		{
			"type": "multiple_choice",
			"prompt": "How many beats does a Quarter Note get in 4/4 time?",
			"hint": "Think of steady footsteps: 1 - 2 - 3 - 4!",
			"rhythm_symbol": "quarter",
			"choices": ["1 beat", "2 beats", "4 beats", "Half a beat"],
			"correct_index": 0,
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


static func _make_piano_find_ex(target_midi: int, prompt: String, ear_only: bool) -> Dictionary:
	return {
		"type": "piano_find",
		"prompt": prompt,
		"hint": "Look for the pattern of 2 black keys (C-D-E) and 3 black keys (F-G-A-B)!",
		"target_midi": target_midi,
		"ear_only": ear_only,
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


static func _make_scale_play_ex(instrument_id: String, notes: Array, prompt: String, scale_id: String) -> Dictionary:
	var formula: String = str(MusicTheory.SCALES.get(scale_id, MusicTheory.SCALES["major"])["formula"])
	var timbre := "piano"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		timbre = "guitar"
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		timbre = "ukulele"
	return {
		"type": "scale_play",
		"instrument_id": instrument_id,
		"scale_id": scale_id,
		"prompt": prompt,
		"hint": "Scale step pattern: %s. Follow the glowing dot one note at a time!" % formula,
		"target_midis": notes,
		"timbre": timbre,
	}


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
