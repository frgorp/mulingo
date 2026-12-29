class_name Curriculum
extends RefCounted

# Progressive Duolingo-style curriculum across 5 selectable instruments:
#   Piano, Guitar, Violin, Cello, and Singing (Voice)
# Includes instrument-specific labs (Piano/Guitar Chord Combos, Violin/Cello Teacher Play-Along
# with intonation & metronome, Singing pitch lanes) + shared Theory + Major/Minor Scales!

static func get_units_for_instrument(instrument_id: String) -> Array[Dictionary]:
	var units: Array[Dictionary] = []

	# 1. Sound & Pitch Explorer
	units.append(_unit_sound_and_pitch(instrument_id))

	# 2. Instrument Spotlight (+ Milestone Song)
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var spotlight: Dictionary = mod.get_spotlight_unit().duplicate(true)
	if not spotlight.has("song_milestone"):
		spotlight["song_milestone"] = {
			"mode": "songbook",
			"song_id": "hot_cross_groove",
			"title": "Milestone Song: Hot Cross Groove",
		}
	units.append(spotlight)

	# 3. Reading Sheet Music (Literacy-First — early in the journey!)
	units.append(_unit_staff_reading(instrument_id))
	# 4. Rhythm, Rests & Real Grooves
	units.append(_unit_rhythm_lab())
	# 5. Major & Minor Scales + Chords
	units.append(_unit_scales_and_chords(instrument_id))
	# 6. Pop Music Bootcamp
	units.append(_unit_pop_music_bootcamp(instrument_id))
	# 7. World Scales & Cultural Music Explorer
	units.append(_unit_world_scales(instrument_id))
	# 8. Intervals & Super Ears
	units.append(_unit_intervals(instrument_id))
	# 9. Multi-Octave Mastery & Extended Range
	units.append(_unit_multi_octave_mastery(instrument_id))

	# 10. Singing Studio (if non-voice)
	if instrument_id != MusicTheory.INSTRUMENT_VOICE:
		var voice_mod: InstrumentModule = InstrumentRegistry.get_module_or_null(MusicTheory.INSTRUMENT_VOICE)
		if voice_mod != null:
			units.append(voice_mod.get_spotlight_unit().duplicate(true))

	return units


static func find_lesson(lesson_id: String, instrument_id: String) -> Dictionary:
	for unit in get_units_for_instrument(instrument_id):
		for lesson in unit["lessons"]:
			if lesson["id"] == lesson_id:
				return lesson
	for unit in get_theory_and_composition_units():
		for lesson in unit["lessons"]:
			if lesson["id"] == lesson_id:
				return lesson
	for inst in InstrumentRegistry.get_all_ids():
		for unit in get_units_for_instrument(inst):
			for lesson in unit["lessons"]:
				if lesson["id"] == lesson_id:
					return lesson
	return {}


static func get_theory_and_composition_units() -> Array[Dictionary]:
	return [
		{
			"id": "unit_theory_core",
			"title": "Theory Lab 1: How Music Works",
			"subtitle": "Master steps, moods, home notes, and harmony — the building blocks of songwriting!",
			"color": Color("#4A9894"),
			"lessons": [
				{
					"id": "theory_steps_accidentals",
					"title": "Whole Steps, Half Steps & # / b",
					"subtitle": "Learn how every scale and melody moves step by step.",
					"xp": 35,
					"gems": 15,
					"icon": "W/H",
					"generator": "theory_steps_accidentals",
				},
				{
					"id": "theory_moods_major_minor",
					"title": "The Secret of Happy vs. Sad Music",
					"subtitle": "Discover how lowering just ONE note turns Major into Minor!",
					"xp": 40,
					"gems": 16,
					"icon": "M/m",
					"generator": "theory_moods_major_minor",
				},
				{
					"id": "theory_tension_home",
					"title": "Tension & Coming Home (Do–Sol–Do)",
					"subtitle": "Why some notes feel like a question and Do feels like home!",
					"xp": 40,
					"gems": 18,
					"icon": "DO",
					"generator": "theory_tension_home",
				},
				{
					"id": "theory_chords_harmony",
					"title": "Chords & Song Progressions (I–IV–V–vi)",
					"subtitle": "See how pop, folk, and movie songs build chord stories!",
					"xp": 45,
					"gems": 20,
					"icon": "I-V",
					"generator": "theory_chords_harmony",
				},
			],
		},
		{
			"id": "unit_theory_compose",
			"title": "Theory Lab 2: Compose Your Own Music!",
			"subtitle": "Put your theory superpowers to work and write real melodies with mood!",
			"color": Color("#6D5B8F"),
			"lessons": [
				{
					"id": "compose_happy_sad",
					"title": "Write a Happy & a Sad Melody!",
					"subtitle": "Use Major & Minor scales to compose two opposite musical moods.",
					"xp": 55,
					"gems": 25,
					"icon": "CMP",
					"generator": "compose_happy_sad",
				},
				{
					"id": "compose_festive_spooky",
					"title": "Write a Festive Fanfare & Spooky Tune!",
					"subtitle": "Use bouncy celebration leaps and mysterious half-steps!",
					"xp": 60,
					"gems": 28,
					"icon": "FAN",
					"generator": "compose_festive_spooky",
				},
			],
		},
	]


static func _unit_sound_and_pitch(instrument_id: String) -> Dictionary:
	var note_lesson_title: String = InstrumentRegistry.get_module(instrument_id).get_basics_lesson_title()

	return {
		"id": "unit_basics",
		"title": "Unit 1: Sound & Pitch Explorer",
		"subtitle": "Hear high vs. low, tune your ear, and play your first notes!",
		"color": Color("#5A9367"),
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
				"subtitle": "Find & hear your instrument's core notes!",
				"xp": 30,
				"gems": 12,
				"icon": "C-G",
				"generator": "basics_notes",
			},
			{
				"id": "basics_pitch_match",
				"title": "Pitch Match Magic",
				"subtitle": "Match the note with your ear or microphone!",
				"xp": 35,
				"gems": 15,
				"icon": "MIC",
				"generator": "basics_pitch_match",
			},
		],
	}


static func _unit_world_scales(instrument_id: String) -> Dictionary:
	var sub := "Train your ear & fingers on Chinese Pentatonic, Japanese Hirajoshi/Yo, Indian Ragas, Maqam Hijaz, Spanish Flamenco, Blues & Celtic Dorian!"
	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		sub = "Start with Chinese Gong Pentatonic on Dizi, then travel to Japan, India, Middle East & Celtic traditions!"
	elif instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		sub = "Explore Spanish Flamenco Phrygian Dominant, Blues Hexatonic, Maqam Hijaz & East Asian scales on Guitar!"
	elif instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		sub = "Master the Blues Scale, Maqam Hijaz, Indian Raga & Celtic melodies on Brass Trumpet!"
	elif instrument_id == MusicTheory.INSTRUMENT_FLUTE:
		sub = "Journey from Japanese Hirajoshi & Celtic Dorian to Indian Raga Yaman & Maqam Hijaz on Flute!"

	return {
		"id": "unit_world_scales",
		"title": "World Scales & Cultural Music Explorer",
		"subtitle": sub,
		"color": Color("#B85D7A"),
		"lessons": [
			{
				"id": "world_east_asian",
				"title": "East Asian Scales: Chinese Gong & Japanese Hirajoshi",
				"subtitle": "Play serene Chinese pentatonic & Japanese Hirajoshi / Yo scales!",
				"xp": 45,
				"gems": 20,
				"icon": "EAS",
				"generator": "world_east_asian",
			},
			{
				"id": "world_hijaz_raga",
				"title": "Indian Ragas, Maqam Hijaz & Spanish Flamenco",
				"subtitle": "Discover dramatic augmented-2nd intervals across India, Middle East & Spain!",
				"xp": 50,
				"gems": 22,
				"icon": "RAG",
				"generator": "world_hijaz_raga",
			},
			{
				"id": "world_blues_celtic",
				"title": "Blues Hexatonic & Celtic Irish Dorian",
				"subtitle": "Nail the soulful 'Blue Note' (b5) and lively Irish Dorian mode!",
				"xp": 50,
				"gems": 22,
				"icon": "BLU",
				"generator": "world_blues_celtic",
			},
			{
				"id": "world_ear_explorer",
				"title": "Global Scales Listening & Culture Quiz",
				"subtitle": "Hear a melody from around the world and name its scale tradition!",
				"xp": 55,
				"gems": 25,
				"icon": "WLD",
				"generator": "world_ear_explorer",
			},
		],
	}


static func _unit_scales_and_chords(instrument_id: String) -> Dictionary:
	var scale_sub := "Play Major & Natural Minor scales step by step!"
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		scale_sub = "Play Major & Minor scales in tune with live teacher feedback & metronome!"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		scale_sub = "Sing Major & Minor scales smoothly on the live vocal pitch lane!"

	return {
		"id": "unit_scales_chords",
		"title": "Major & Minor Scales + Chords",
		"subtitle": scale_sub,
		"color": Color("#E3A845"),
		"lessons": [
			{
				"id": "scales_major_play",
				"title": "Major Scale Workout",
				"subtitle": "Climb the bright Major Scale (W-W-H-W-W-W-H)!",
				"xp": 40,
				"gems": 18,
				"icon": "MAJ",
				"generator": "scales_major_play",
			},
			{
				"id": "scales_minor_play",
				"title": "Minor Scale Workout",
				"subtitle": "Explore the expressive Natural Minor Scale (W-H-W-W-H-W-W)!",
				"xp": 40,
				"gems": 18,
				"icon": "MIN",
				"generator": "scales_minor_play",
			},
			{
				"id": "scales_major_minor",
				"title": "Major vs. Minor Ear Quiz",
				"subtitle": "Hear bright happy Major vs. dreamy cozy Minor!",
				"xp": 35,
				"gems": 15,
				"icon": "M/m",
				"generator": "scales_major_minor",
			},
			{
				"id": "scales_chord_boss",
				"title": "Instrument Mastery Boss",
				"subtitle": "Final chord, scale & melody challenge for your instrument!",
				"xp": 55,
				"gems": 25,
				"icon": "BOS",
				"generator": "scales_chord_boss",
			},
		],
	}


static func _unit_staff_reading(instrument_id: String) -> Dictionary:
	var sub := "Decode real black-ink notes, key signatures & melodies on the Treble and Bass staves!"
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		sub = "Master Bass Clef (essential for Cello!), key signatures & reading real melodies!"
	elif InstrumentRegistry.get_module(instrument_id).get_default_clef() == "bass":
		sub = "Master Bass Clef, key signatures & reading real melodies on %s!" % InstrumentRegistry.get_module(instrument_id).get_display_name()
	return {
		"id": "unit_staff",
		"title": "Reading Sheet Music",
		"subtitle": sub,
		"color": Color("#4A9894"),
		"song_milestone": {
			"mode": "songbook",
			"song_id": "ode_to_joy_song",
			"title": "Milestone Song: Ode to Joy (Read from Staff!)",
		},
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
				"id": "staff_play_first_notes",
				"title": "Play From the Staff (C–D–E–F–G)",
				"subtitle": "Read real black-ink notes on the staff and play short melodies!",
				"xp": 40,
				"gems": 16,
				"icon": "PLY",
				"generator": "staff_play_first_notes",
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
			{
				"id": "staff_keys_accidentals",
				"title": "Key Signatures, Flats (♭) & Sharps (♯)",
				"subtitle": "Decode G Major (1♯), F Major (1♭), flats & naturals in real sheet music!",
				"xp": 45,
				"gems": 18,
				"icon": "KEY",
				"generator": "staff_keys_accidentals",
			},
			{
				"id": "staff_ledger_lines",
				"title": "Ledger Lines & Grand Staff",
				"subtitle": "Read notes above & below the staff across 2+ octaves!",
				"xp": 45,
				"gems": 20,
				"icon": "LDG",
				"generator": "staff_ledger_lines",
			},
		],
	}


static func _unit_rhythm_lab() -> Dictionary:
	return {
		"id": "unit_rhythm",
		"title": "Rhythm, Rests & Real Grooves",
		"subtitle": "Feel the groove, read rests & dotted notes, and tap real pop rhythms!",
		"color": Color("#C84B4B"),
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
				"id": "rhythm_rests_ties",
				"title": "Rests, Dotted Notes & Pop Syncopation",
				"subtitle": "Read quarter rests, dotted half notes, and real pop rhythms!",
				"xp": 40,
				"gems": 16,
				"icon": "RST",
				"generator": "rhythm_rests_ties",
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
		"color": Color("#5973A3"),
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


static func _unit_multi_octave_mastery(instrument_id: String) -> Dictionary:
	var range_title := "Across the Octaves (C3 – C6)"
	var range_sub := "Navigate Low Bass, Middle & High octaves cleanly!"
	var scale_sub := "Play full 2-octave Major & Minor scales + arpeggios!"

	match instrument_id:
		MusicTheory.INSTRUMENT_VIOLIN:
			range_title = "All 4 Strings & 3rd Position (G3 – B5)"
			range_sub = "Cross smoothly from low G string up to high E string & 3rd position!"
			scale_sub = "Play 2-octave G Major & A Minor scales across all 4 strings!"
		MusicTheory.INSTRUMENT_CELLO:
			range_title = "All 4 Strings & 4th Position (C2 – D4)"
			range_sub = "Cross smoothly from deep C string up to high A string & 4th position!"
			scale_sub = "Play 2-octave C Major & G Major scales across all 4 strings!"
		MusicTheory.INSTRUMENT_GUITAR:
			range_title = "Up the Neck Explorer (Frets 1 – 9)"
			range_sub = "Break out of open position and explore higher frets across 2+ octaves!"
			scale_sub = "Play 2-octave E Minor & G Major scales spanning all 6 strings!"
		MusicTheory.INSTRUMENT_UKULELE:
			range_title = "Up the Neck Island Explorer (Frets 1 – 10)"
			range_sub = "Climb past fret 4 to unlock bright high-octave notes & melodies!"
			scale_sub = "Play extended-range scales & 2-octave-feel arpeggios up the fretboard!"
		MusicTheory.INSTRUMENT_VOICE:
			range_title = "Extended Vocal Range & Register Bridges"
			range_sub = "Connect warm low tones and bright high head-voice notes cleanly!"
			scale_sub = "Sing wide arpeggios & extended 1.5-octave agility patterns!"

	return {
		"id": "unit_multi_octave",
		"title": "Multi-Octave Mastery & Extended Range",
		"subtitle": "Grow beyond a single octave: 2-octave scales, high positions, Grand Staff & compound intervals!",
		"color": Color("#6D5B8F"),
		"lessons": [
			{
				"id": "multi_oct_range_explorer",
				"title": range_title,
				"subtitle": range_sub,
				"xp": 45,
				"gems": 20,
				"icon": "2X8",
				"generator": "multi_oct_range_explorer",
			},
			{
				"id": "multi_oct_2oct_scales",
				"title": "2-Octave Scales & Arpeggios",
				"subtitle": scale_sub,
				"xp": 55,
				"gems": 24,
				"icon": "2OC",
				"generator": "multi_oct_2oct_scales",
			},
			{
				"id": "multi_oct_ledger_grand",
				"title": "Grand Staff & Ledger Sight-Reading",
				"subtitle": "Read low Bass, high Treble & 2-octave leaps like a real musician!",
				"xp": 50,
				"gems": 22,
				"icon": "GRD",
				"generator": "multi_oct_ledger_grand",
			},
			{
				"id": "multi_oct_wide_intervals",
				"title": "Wide & Compound Intervals (6ths – 2 Octaves)",
				"subtitle": "Train your ear on 6ths, 7ths, 9ths, 10ths & Double Octaves!",
				"xp": 55,
				"gems": 25,
				"icon": "M10",
				"generator": "multi_oct_wide_intervals",
			},
		],
	}


static func _unit_pop_music_bootcamp(instrument_id: String) -> Dictionary:
	var chord_sub := "Master Fmaj7, Am7, Cadd9, G7 & smooth 1-finger Piano inversions!"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		chord_sub = "Play effortless pop shapes: Cadd9, Em7, Fmaj7, Am7 & Dsus4!"
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		chord_sub = "Play dreamy pop ukulele chords: Am7 (0 fingers!), Em7, Cadd9 & G7!"
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		chord_sub = "Play pop hooks, chorus melodies & arpeggios over modern chord changes!"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		chord_sub = "Sing catchy pop chorus hooks & riffs over modern progressions!"

	return {
		"id": "unit_pop_bootcamp",
		"title": "Pop Music Bootcamp: Play Real Pop Songs!",
		"subtitle": "Learn the 4-chord pop formula, Island Strum, 7th/Sus color chords & Capo transposition!",
		"color": Color("#C84B4B"),
		"song_milestone": {
			"mode": "pop",
			"song_id": "starlight_anthem",
			"title": "Pop Stage Milestone: Jam Starlight Anthem!",
		},
		"lessons": [
			{
				"id": "pop_four_chord_formula",
				"title": "The 4-Chord Pop Formula (I – V – vi – IV)",
				"subtitle": "Decode Nashville numbers & play the #1 progression in pop music!",
				"xp": 45,
				"gems": 20,
				"icon": "I-V",
				"generator": "pop_four_chord_formula",
			},
			{
				"id": "pop_grooves_strumming",
				"title": "Pop Grooves: Island Strum & Backbeats",
				"subtitle": "Master the iconic D – D U – U D U Island Strum & pop groove rhythms!",
				"xp": 45,
				"gems": 20,
				"icon": "STR",
				"generator": "pop_grooves_strumming",
			},
			{
				"id": "pop_color_chords",
				"title": "Pop Color Chords (7ths, Sus & Inversions)",
				"subtitle": chord_sub,
				"xp": 50,
				"gems": 22,
				"icon": "M7",
				"generator": "pop_color_chords",
			},
			{
				"id": "pop_keys_and_capo",
				"title": "Play Any Song: Keys, Transposing & Capo",
				"subtitle": "Transpose tricky radio keys into easy chord shapes + use a Capo!",
				"xp": 55,
				"gems": 25,
				"icon": "CAP",
				"generator": "pop_keys_and_capo",
			},
		],
	}
