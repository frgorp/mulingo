class_name Curriculum
extends RefCounted

# Defines the progressive Duolingo-style curriculum with both:
# 1. Instrument-specific spotlight units (Piano Chords, Guitar Chords & Fretboard, Singing Lessons)
# 2. Core progressive music theory units (Sound & Pitch -> Staff -> Rhythm -> Intervals -> Scales & Chords)

static func get_units_for_instrument(instrument_id: String) -> Array[Dictionary]:
	var units: Array[Dictionary] = []

	# Always put the active instrument's dedicated hands-on unit right near the top
	# (after Unit 1 basics, or right at the top for Singing/Guitar/Piano spotlight!)
	units.append(_unit_sound_and_pitch(instrument_id))

	if instrument_id == MusicTheory.INSTRUMENT_PIANO:
		units.append(_unit_piano_spotlight())
	elif instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		units.append(_unit_guitar_spotlight())
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		units.append(_unit_singing_spotlight())

	units.append(_unit_staff_reading(instrument_id))
	units.append(_unit_rhythm_lab())
	units.append(_unit_intervals(instrument_id))
	units.append(_unit_scales_and_chords(instrument_id))

	# Also include a bonus Singing Warm-Up unit if the user is on Piano/Guitar so everyone can sing!
	if instrument_id != MusicTheory.INSTRUMENT_VOICE:
		units.append(_unit_singing_spotlight())

	return units


static func find_lesson(lesson_id: String, instrument_id: String) -> Dictionary:
	for unit in get_units_for_instrument(instrument_id):
		for lesson in unit["lessons"]:
			if lesson["id"] == lesson_id:
				return lesson
	# Search across all instruments as fallback
	for inst in MusicTheory.INSTRUMENTS.keys():
		for unit in get_units_for_instrument(inst):
			for lesson in unit["lessons"]:
				if lesson["id"] == lesson_id:
					return lesson
	return {}


static func _unit_sound_and_pitch(instrument_id: String) -> Dictionary:
	var note_lesson_title := "Meet the Notes (C–G)"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		note_lesson_title = "Open Strings & Pitch"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		note_lesson_title = "Find Your Singing Voice"

	return {
		"id": "unit_basics",
		"title": "Unit 1: Sound & Pitch Explorer",
		"subtitle": "Hear high vs. low, meet musical notes, and train your ear!",
		"color": Color("#58CC02"),
		"lessons": [
			{
				"id": "basics_high_low",
				"title": "High vs. Low",
				"subtitle": "Tell which musical note climbs higher!",
				"xp": 25,
				"gems": 10,
				"icon": "HL",
				"generator": "basics_high_low",
			},
			{
				"id": "basics_notes",
				"title": note_lesson_title,
				"subtitle": "Play or sing C, D, E, F, and G!",
				"xp": 30,
				"gems": 12,
				"icon": "C-G",
				"generator": "basics_notes",
			},
			{
				"id": "basics_pitch_match",
				"title": "Pitch Match Magic",
				"subtitle": "Match the note with your ear or mic!",
				"xp": 35,
				"gems": 15,
				"icon": "MIC",
				"generator": "basics_pitch_match",
			},
		],
	}


static func _unit_piano_spotlight() -> Dictionary:
	return {
		"id": "unit_piano",
		"title": "Piano Lab: Keys & Chords",
		"subtitle": "Master the keyboard layout and play real piano chords!",
		"color": Color("#1CB0F6"),
		"lessons": [
			{
				"id": "piano_keys_1",
				"title": "White Keys Safari",
				"subtitle": "Find C, D, E, F, G, A, B across the piano.",
				"xp": 30,
				"gems": 12,
				"icon": "KEY",
				"generator": "piano_keys",
			},
			{
				"id": "piano_chords_major",
				"title": "Happy Piano Chords",
				"subtitle": "Build C, F, and G Major triads on the keys!",
				"xp": 40,
				"gems": 18,
				"icon": "C-G",
				"generator": "piano_chords_major",
			},
			{
				"id": "piano_chords_minor",
				"title": "Cozy Minor Chords",
				"subtitle": "Build Am, Dm, and Em and hear Major vs. Minor.",
				"xp": 45,
				"gems": 20,
				"icon": "Am",
				"generator": "piano_chords_minor",
			},
		],
	}


static func _unit_guitar_spotlight() -> Dictionary:
	return {
		"id": "unit_guitar",
		"title": "Guitar Lab: Fretboard & Chords",
		"subtitle": "Learn the 6 strings, read chord diagrams, and strum open chords!",
		"color": Color("#FF9600"),
		"lessons": [
			{
				"id": "guitar_strings",
				"title": "Meet the 6 Strings",
				"subtitle": "Elephants And Donkeys Grow Big Ears (E-A-D-G-B-e).",
				"xp": 30,
				"gems": 12,
				"icon": "6ST",
				"generator": "guitar_strings",
			},
			{
				"id": "guitar_chords_1",
				"title": "First Open Chords",
				"subtitle": "Place fingers & strum Em, C, and G Major!",
				"xp": 40,
				"gems": 18,
				"icon": "Em",
				"generator": "guitar_chords_1",
			},
			{
				"id": "guitar_chords_2",
				"title": "Campfire Chord Jam",
				"subtitle": "Master D, Am, E, and A chords by sight and ear!",
				"xp": 45,
				"gems": 20,
				"icon": "G-D",
				"generator": "guitar_chords_2",
			},
		],
	}


static func _unit_singing_spotlight() -> Dictionary:
	return {
		"id": "unit_singing",
		"title": "Singing Studio: Voice & Pitch",
		"subtitle": "Sing into your mic and ride the live pitch lane!",
		"color": Color("#CE82FF"),
		"lessons": [
			{
				"id": "sing_warmup",
				"title": "Steady Note Warm-Up",
				"subtitle": "Hold clear, steady pitches in your singing range.",
				"xp": 35,
				"gems": 15,
				"icon": "LA",
				"generator": "sing_warmup",
			},
			{
				"id": "sing_solfege",
				"title": "Do – Re – Mi Steps",
				"subtitle": "Sing stepping patterns up and down the pitch lane!",
				"xp": 40,
				"gems": 18,
				"icon": "DO",
				"generator": "sing_solfege",
			},
			{
				"id": "sing_intervals",
				"title": "Vocal Jumps & Leaps",
				"subtitle": "Hit 3rds, 5ths, and octaves with your voice!",
				"xp": 45,
				"gems": 20,
				"icon": "JMP",
				"generator": "sing_intervals",
			},
			{
				"id": "sing_melodies",
				"title": "Mini Song Sing-Along",
				"subtitle": "Sing playful mini-melodies note by note!",
				"xp": 50,
				"gems": 25,
				"icon": "SNG",
				"generator": "sing_melodies",
			},
		],
	}


static func _unit_staff_reading(_instrument_id: String) -> Dictionary:
	return {
		"id": "unit_staff",
		"title": "Reading Sheet Music",
		"subtitle": "Decode notes on the Treble and Bass musical staves!",
		"color": Color("#2EC4B6"),
		"lessons": [
			{
				"id": "staff_treble_spaces",
				"title": "Treble Spaces (F-A-C-E)",
				"subtitle": "The spaces spell FACE — spot them fast!",
				"xp": 30,
				"gems": 14,
				"icon": "FCE",
				"generator": "staff_treble_spaces",
			},
			{
				"id": "staff_treble_lines",
				"title": "Treble Lines (E-G-B-D-F)",
				"subtitle": "Every Good Boy Does Fine on the lines!",
				"xp": 35,
				"gems": 15,
				"icon": "EGB",
				"generator": "staff_treble_lines",
			},
			{
				"id": "staff_bass_basics",
				"title": "Bass Clef Explorer",
				"subtitle": "Read low notes on the Bass staff!",
				"xp": 40,
				"gems": 16,
				"icon": "BAS",
				"generator": "staff_bass_basics",
			},
		],
	}


static func _unit_rhythm_lab() -> Dictionary:
	return {
		"id": "unit_rhythm",
		"title": "Rhythm & Beat Lab",
		"subtitle": "Feel the groove, count beats, and tap along in time!",
		"color": Color("#FF4B4B"),
		"lessons": [
			{
				"id": "rhythm_values",
				"title": "Beat Values Quiz",
				"subtitle": "Quarter, Half, Whole, and Eighth notes.",
				"xp": 30,
				"gems": 12,
				"icon": "1-4",
				"generator": "rhythm_values",
			},
			{
				"id": "rhythm_tap_steady",
				"title": "Tap the Steady Beat",
				"subtitle": "Tap the drum pad right on the glowing beats!",
				"xp": 35,
				"gems": 15,
				"icon": "TAP",
				"generator": "rhythm_tap_steady",
			},
			{
				"id": "rhythm_tap_groove",
				"title": "Groove Patterns",
				"subtitle": "Clap fun syncopated & double-beat rhythms!",
				"xp": 40,
				"gems": 18,
				"icon": "GRV",
				"generator": "rhythm_tap_groove",
			},
		],
	}


static func _unit_intervals(_instrument_id: String) -> Dictionary:
	return {
		"id": "unit_intervals",
		"title": "Intervals & Super Ears",
		"subtitle": "Recognize musical jumps by ear and on the staff!",
		"color": Color("#5A67D8"),
		"lessons": [
			{
				"id": "intervals_steps_skips",
				"title": "Steps vs. Skips",
				"subtitle": "Hear the difference between neighbors and jumps.",
				"xp": 35,
				"gems": 15,
				"icon": "2-3",
				"generator": "intervals_steps_skips",
			},
			{
				"id": "intervals_fifths_octaves",
				"title": "Hero Leaps (4th, 5th, 8ve)",
				"subtitle": "Master the boldest intervals in music!",
				"xp": 40,
				"gems": 18,
				"icon": "P5",
				"generator": "intervals_fifths_octaves",
			},
		],
	}


static func _unit_scales_and_chords(instrument_id: String) -> Dictionary:
	var chord_subtitle := "Build & identify Major and Minor chords!"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		chord_subtitle = "Hear Major vs. Minor & strum chords on Guitar!"
	elif instrument_id == MusicTheory.INSTRUMENT_PIANO:
		chord_subtitle = "Hear Major vs. Minor & play triads on Piano!"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		chord_subtitle = "Hear Major vs. Minor & sing chord arpeggios!"

	return {
		"id": "unit_scales_chords",
		"title": "Scales & Chords Mastery",
		"subtitle": chord_subtitle,
		"color": Color("#FFC800"),
		"lessons": [
			{
				"id": "scales_major_minor",
				"title": "Major vs. Minor Moods",
				"subtitle": "Bright happy Major or dreamy cozy Minor?",
				"xp": 35,
				"gems": 15,
				"icon": "M/m",
				"generator": "scales_major_minor",
			},
			{
				"id": "scales_chord_boss",
				"title": "Chord & Scale Boss",
				"subtitle": "Final instrument challenge with chords & melodies!",
				"xp": 55,
				"gems": 25,
				"icon": "BOS",
				"generator": "scales_chord_boss",
			},
		],
	}
