class_name ExerciseGenerator
extends RefCounted

# Generates structured interactive exercise dictionaries for every curriculum lesson
# and for Daily Pitch Training (Mixed, Ear Only, or Mic Pitch modes).
#
# Supported exercise types:
#   - "multiple_choice": audio/staff/chord diagram prompt + 2-4 choice buttons
#   - "piano_find": find a target note on interactive PianoWidget
#   - "piano_chord_build": toggle all 3 chord keys on interactive PianoWidget
#   - "guitar_string_find": pluck a target open string / fret on GuitarFretboardWidget
#   - "guitar_chord_build": place chord fingers on GuitarFretboardWidget & strum!
#   - "rhythm_tap": tap the RhythmPadWidget along with a beat pattern
#   - "mic_pitch_match": sing or play a target note into the mic (with 1-tap piano fallback!)
#   - "mic_melody_sing": sing a 2-4 note vocal melody along the live VocalPitchLaneWidget!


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
		"guitar_strings":
			return _gen_guitar_strings()
		"guitar_chords_1":
			return _gen_guitar_chords(["Em", "C", "G"])
		"guitar_chords_2":
			return _gen_guitar_chords(["D", "Am", "E", "A"])
		"sing_warmup":
			return _gen_sing_warmup(home)
		"sing_solfege":
			return _gen_sing_solfege(home)
		"sing_intervals":
			return _gen_sing_intervals(home)
		"sing_melodies":
			return _gen_sing_melodies(home)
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
		exs.append(_make_mic_note_ex(home, "Warm up! Sing or play %s (%s)" % [MusicTheory.midi_to_full_name(home), MusicTheory.midi_to_solfege(home)], timbre))
		exs.append(_make_mic_note_ex(home + 4, "Match this bright note: %s (%s)" % [MusicTheory.midi_to_full_name(home + 4), MusicTheory.midi_to_solfege(home + 4)], timbre))
		exs.append(_make_mic_note_ex(home + 7, "Climb up to %s (%s)!" % [MusicTheory.midi_to_full_name(home + 7), MusicTheory.midi_to_solfege(home + 7)], timbre))
		exs.append(_make_mic_melody_ex([home, home + 2, home + 4], "Sing Do – Re – Mi along the pitch lane!", "voice"))
		exs.append(_make_mic_melody_ex([home + 4, home + 2, home], "Now glide back down: Mi – Re – Do!", "voice"))
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7], "Sing a bright Major Triad jump!", "voice"))
		return exs

	# Mixed Daily Pitch Training (Ear + Instrument + Live Mic!)
	exs.append(_make_high_low_ex(62, 57, timbre))
	exs.append(_make_mic_note_ex(home, "Sing or play this target note into your mic!", timbre))
	exs.append(_make_interval_ex(60, 7, timbre))
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		exs.append(_make_guitar_chord_ex("Em", false))
	elif instrument_id == MusicTheory.INSTRUMENT_PIANO:
		exs.append(_make_piano_find_ex(67, "Listen closely & tap this note on the piano!", true))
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
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return [
			_make_mic_note_ex(home, "Sing 'Do' (%s) — listen first, then sing!" % MusicTheory.midi_to_full_name(home), "voice"),
			_make_mic_note_ex(home + 2, "Now step up to 'Re' (%s)!" % MusicTheory.midi_to_full_name(home + 2), "voice"),
			_make_mic_note_ex(home + 4, "Bright 'Mi' (%s) — keep the pitch bubble inside the bar!" % MusicTheory.midi_to_full_name(home + 4), "voice"),
			_make_mic_melody_ex([home, home + 2, home + 4], "Put them together: Sing Do – Re – Mi!", "voice"),
		]
	# Piano default
	return [
		_make_piano_find_ex(60, "Find Middle C (Red Do) on the piano!", false),
		_make_piano_find_ex(62, "Find D (Orange Re) — right between the 2 black keys!", false),
		_make_piano_find_ex(64, "Find E (Yellow Mi) on the keyboard!", false),
		_make_piano_find_ex(67, "Find G (Teal Sol) on the piano!", false),
		_make_piano_find_ex(65, "Mystery Ear Note! Listen and tap the matching key!", true),
	]


static func _gen_pitch_match_mix(instrument_id: String, timbre: String, home: int) -> Array[Dictionary]:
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
	# Add a chord ear-identification challenge at the end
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
	# Add a visual chord diagram quiz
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
		# Deterministic rotation so correct isn't always index 0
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
		exs.append(_make_guitar_chord_ex("G", false))
		exs.append(_make_guitar_chord_ex("Am", false))
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		exs.append(_make_mic_melody_ex([home, home + 4, home + 7], "Sing a Major Chord Arpeggio!", "voice"))
		exs.append(_make_mic_melody_ex([home, home + 3, home + 7], "Now sing a Minor Chord Arpeggio!", "voice"))
	else:
		exs.append({
			"type": "piano_chord_build",
			"prompt": "Boss Challenge: Build a G Major chord (G - B - D)!",
			"hint": "Start on G, skip a white key to B, skip another to D.",
			"chord_symbol": "G",
			"target_midis": MusicTheory.PIANO_CHORDS["G"]["midis"],
			"show_guide": false,
			"timbre": "piano",
		})
		exs.append({
			"type": "piano_chord_build",
			"prompt": "Boss Challenge: Build an A Minor chord (A - C - E)!",
			"hint": "All white keys starting on A!",
			"chord_symbol": "Am",
			"target_midis": MusicTheory.PIANO_CHORDS["Am"]["midis"],
			"show_guide": false,
			"timbre": "piano",
		})
	exs.append({
		"type": "multiple_choice",
		"prompt": "Read this Treble Clef note to win the Boss Trophy!",
		"hint": "F-A-C-E in the spaces!",
		"staff_clef": "treble",
		"staff_midis": [72],
		"audio_note": 72,
		"timbre": timbre,
		"choices": ["A", "C", "E", "G"],
		"correct_index": 1,
	})
	return exs


# --- Exercise Builders ---

static func _make_high_low_ex(n1: int, n2: int, timbre: String) -> Dictionary:
	var second_higher := n2 > n1
	return {
		"type": "multiple_choice",
		"prompt": "Listen to two notes! Is the SECOND note Higher or Lower?",
		"hint": "Higher notes sound like birds chirping; lower notes sound like a bear!",
		"audio_melody": [n1, n2],
		"timbre": timbre,
		"choices": ["Higher (Going Up!)", "Lower (Going Down!)"],
		"correct_index": 0 if second_higher else 1,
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
		"staff_clef": "treble",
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


static func _make_mic_note_ex(target_midi: int, prompt: String, timbre: String) -> Dictionary:
	return {
		"type": "mic_pitch_match",
		"prompt": prompt,
		"hint": "Tap Hear Note, then sing or play into your microphone! No mic? Tap 'Use Piano Tap Mode' below.",
		"target_midi": target_midi,
		"hold_seconds": 0.75,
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
