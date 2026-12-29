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
	var spotlight: Dictionary
	match instrument_id:
		MusicTheory.INSTRUMENT_PIANO:
			spotlight = _unit_piano_spotlight()
		MusicTheory.INSTRUMENT_GUITAR:
			spotlight = _unit_guitar_spotlight()
		MusicTheory.INSTRUMENT_UKULELE:
			spotlight = _unit_ukulele_spotlight()
		MusicTheory.INSTRUMENT_VIOLIN:
			spotlight = _unit_violin_spotlight()
		MusicTheory.INSTRUMENT_CELLO:
			spotlight = _unit_cello_spotlight()
		MusicTheory.INSTRUMENT_FLUTE:
			spotlight = _unit_flute_spotlight()
		MusicTheory.INSTRUMENT_DIZI:
			spotlight = _unit_dizi_spotlight()
		MusicTheory.INSTRUMENT_TRUMPET:
			spotlight = _unit_trumpet_spotlight()
		MusicTheory.INSTRUMENT_VOICE:
			spotlight = _unit_singing_spotlight()
		_:
			spotlight = _unit_piano_spotlight()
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
		units.append(_unit_singing_spotlight())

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
	for inst in MusicTheory.INSTRUMENT_ORDER:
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
	var note_lesson_title := "Meet the Notes (C–G)"
	if instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		note_lesson_title = "Open Strings & Pitch"
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		note_lesson_title = "Ukulele Open Strings (G-C-E-A)"
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		note_lesson_title = "Violin Open Strings (G-D-A-E)"
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		note_lesson_title = "Cello Open Strings (C-G-D-A)"
	elif instrument_id == MusicTheory.INSTRUMENT_FLUTE:
		note_lesson_title = "First Flute Notes (B-A-G)"
	elif instrument_id == MusicTheory.INSTRUMENT_DIZI:
		note_lesson_title = "First Bamboo Dizi Notes (Do-Re-Mi)"
	elif instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		note_lesson_title = "First Trumpet Notes & Valves"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		note_lesson_title = "Find Your Singing Voice"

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


static func _unit_piano_spotlight() -> Dictionary:
	return {
		"id": "unit_piano",
		"title": "Piano Lab: Keys, Chords & Combos",
		"subtitle": "Master keys, build triads, and switch smoothly through chord progressions!",
		"color": Color("#4E89AE"),
		"lessons": [
			{
				"id": "piano_keys_1",
				"title": "White Keys Safari",
				"subtitle": "Find C, D, E, F, G, A, B across the keyboard.",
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
			{
				"id": "piano_chord_combos",
				"title": "Piano Chord Combinations",
				"subtitle": "Practice real song progressions (C–G–Am–F & G–D–Em–C)!",
				"xp": 50,
				"gems": 24,
				"icon": "CMB",
				"generator": "piano_chord_combos",
			},
		],
	}


static func _unit_guitar_spotlight() -> Dictionary:
	return {
		"id": "unit_guitar",
		"title": "Guitar Lab: Fretboard & Chord Combos",
		"subtitle": "Learn the 6 strings, strum open chords, and practice real chord switches!",
		"color": Color("#D97E4A"),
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
				"title": "Campfire Chord Shapes",
				"subtitle": "Master D, Am, E, and A chords by sight and ear!",
				"xp": 45,
				"gems": 20,
				"icon": "G-D",
				"generator": "guitar_chords_2",
			},
			{
				"id": "guitar_chord_combos",
				"title": "Guitar Chord Combinations",
				"subtitle": "Switch smoothly between Em–C–G–C, G–D–Em–C & C–G–Am–F!",
				"xp": 55,
				"gems": 25,
				"icon": "CMB",
				"generator": "guitar_chord_combos",
			},
			{
				"id": "guitar_flamenco_world",
				"title": "Flamenco & Blues Guitar Scales",
				"subtitle": "Play Spanish Phrygian Dominant & Blues riffs on the fretboard!",
				"xp": 55,
				"gems": 25,
				"icon": "FLM",
				"generator": "guitar_flamenco_world",
			},
		],
	}


static func _unit_ukulele_spotlight() -> Dictionary:
	return {
		"id": "unit_ukulele",
		"title": "Ukulele Lab: 4 Strings, Chords & Combos",
		"subtitle": "Learn G–C–E–A strings, easy 1-finger chords, and breezy island progressions!",
		"color": Color("#4A9894"),
		"lessons": [
			{
				"id": "ukulele_strings",
				"title": "Meet the 4 Strings (G-C-E-A)",
				"subtitle": "Good Cats Eat Apples — pluck all 4 ukulele strings!",
				"xp": 30,
				"gems": 12,
				"icon": "GCE",
				"generator": "ukulele_strings",
			},
			{
				"id": "ukulele_chords_1",
				"title": "Easy 1- & 2-Finger Chords",
				"subtitle": "Build & strum C, Am, and F Major in seconds!",
				"xp": 40,
				"gems": 18,
				"icon": "C-F",
				"generator": "ukulele_chords_1",
			},
			{
				"id": "ukulele_chords_2",
				"title": "Island Chord Shapes",
				"subtitle": "Master G, G7, Dm, and A chords by sight and ear!",
				"xp": 45,
				"gems": 20,
				"icon": "G7",
				"generator": "ukulele_chords_2",
			},
			{
				"id": "ukulele_chord_combos",
				"title": "Ukulele Chord Combinations",
				"subtitle": "Practice real song progressions (C–Am–F–C & C–G–Am–F)!",
				"xp": 55,
				"gems": 25,
				"icon": "CMB",
				"generator": "ukulele_chord_combos",
			},
		],
	}


static func _unit_violin_spotlight() -> Dictionary:
	return {
		"id": "unit_violin",
		"title": "Violin Studio: Intonation & Teacher Play-Along",
		"subtitle": "Live pitch meter, Suzuki finger tapes, teacher tips & optional metronome!",
		"color": Color("#C84B4B"),
		"lessons": [
			{
				"id": "violin_open_strings",
				"title": "Tune & Bow Open Strings",
				"subtitle": "Check your G, D, A, and E strings with live intonation feedback!",
				"xp": 35,
				"gems": 15,
				"icon": "GDA",
				"generator": "violin_open_strings",
			},
			{
				"id": "violin_first_pos",
				"title": "1st Position Finger Tapes",
				"subtitle": "Play D–E–F#–G–A with instant sharp/flat teacher feedback!",
				"xp": 45,
				"gems": 18,
				"icon": "1ST",
				"generator": "violin_first_pos",
			},
			{
				"id": "violin_play_along",
				"title": "Twinkle Play-Along (Metronome)",
				"subtitle": "Play a real melody in tune — toggle Metronome mode anytime!",
				"xp": 55,
				"gems": 25,
				"icon": "MET",
				"generator": "violin_play_along",
			},
		],
	}


static func _unit_cello_spotlight() -> Dictionary:
	return {
		"id": "unit_cello",
		"title": "Cello Studio: Intonation & Teacher Play-Along",
		"subtitle": "Deep C–G–D–A strings, bass clef, finger tapes & optional metronome!",
		"color": Color("#6D5B8F"),
		"lessons": [
			{
				"id": "cello_open_strings",
				"title": "Tune & Bow Open Strings",
				"subtitle": "Play resonant C, G, D, and A open strings right in tune!",
				"xp": 35,
				"gems": 15,
				"icon": "CGD",
				"generator": "cello_open_strings",
			},
			{
				"id": "cello_first_pos",
				"title": "1st Position Finger Tapes",
				"subtitle": "Play C–D–E–F–G with teacher sharp/flat intonation guidance!",
				"xp": 45,
				"gems": 18,
				"icon": "1ST",
				"generator": "cello_first_pos",
			},
			{
				"id": "cello_play_along",
				"title": "Ode to Joy Play-Along (Metronome)",
				"subtitle": "Play along in Bass Clef with optional metronome & teacher report!",
				"xp": 55,
				"gems": 25,
				"icon": "MET",
				"generator": "cello_play_along",
			},
		],
	}


static func _unit_flute_spotlight() -> Dictionary:
	return {
		"id": "unit_flute",
		"title": "Concert Flute Studio: Silver Keys & Breath Tone",
		"subtitle": "Interactive key fingerings, breath-register coaching, live pitch meter & Celtic melodies!",
		"color": Color("#5B8FA8"),
		"lessons": [
			{
				"id": "flute_first_notes",
				"title": "First Flute Notes (B – A – G – C)",
				"subtitle": "Learn left-hand silver keys & hold clear, steady flute tone!",
				"xp": 35,
				"gems": 15,
				"icon": "BAG",
				"generator": "flute_first_notes",
			},
			{
				"id": "flute_fingerings_2oct",
				"title": "Lower & Upper Flute Registers (2 Octaves)",
				"subtitle": "Smooth air-speed transitions from warm D4 up to soaring D6!",
				"xp": 45,
				"gems": 20,
				"icon": "2OC",
				"generator": "flute_fingerings_2oct",
			},
			{
				"id": "flute_celtic_play_along",
				"title": "Celtic & Japanese Flute Play-Along",
				"subtitle": "Play expressive Dorian & Yo folk melodies right in tune!",
				"xp": 55,
				"gems": 25,
				"icon": "FLT",
				"generator": "flute_celtic_play_along",
			},
		],
	}


static func _unit_dizi_spotlight() -> Dictionary:
	return {
		"id": "unit_dizi",
		"title": "Dizi Bamboo Flute Studio (笛子): 6 Holes & Dimo Tone",
		"subtitle": "Authentic Key-of-D Dizi fingerings (全按作5), Jianpu notation, overblow & Chinese pentatonic tunes!",
		"color": Color("#C28A3A"),
		"lessons": [
			{
				"id": "dizi_open_holes",
				"title": "Meet the 6 Bamboo Holes (Do–Re–Mi–Sol–La)",
				"subtitle": "Learn traditional D-key Dizi fingerings (top 3 holes = Do)!",
				"xp": 35,
				"gems": 15,
				"icon": "6HL",
				"generator": "dizi_open_holes",
			},
			{
				"id": "dizi_pentatonic_melody",
				"title": "Chinese Pentatonic Melody (Jasmine Style)",
				"subtitle": "Play lyrical Chinese Gong pentatonic phrases with shimmering dimo tone!",
				"xp": 45,
				"gems": 20,
				"icon": "五声",
				"generator": "dizi_pentatonic_melody",
			},
			{
				"id": "dizi_overblow_2oct",
				"title": "Dizi Overblow & Upper Octave (A4 – D6)",
				"subtitle": "Focus your airstream to leap gracefully into the bright upper register!",
				"xp": 55,
				"gems": 25,
				"icon": "OVB",
				"generator": "dizi_overblow_2oct",
			},
		],
	}


static func _unit_trumpet_spotlight() -> Dictionary:
	return {
		"id": "unit_trumpet",
		"title": "Trumpet Brass Studio: 3 Valves, Buzz & Pop Hooks",
		"subtitle": "Interactive 3-valve piston trainer, lip partials, live pitch meter, fanfares & Blues!",
		"color": Color("#D4952A"),
		"lessons": [
			{
				"id": "trumpet_valve_basics",
				"title": "3 Brass Valves & First 5 Notes",
				"subtitle": "Master Open (0), 1–3, 1–2, 1 & 2 valve combinations!",
				"xp": 35,
				"gems": 15,
				"icon": "123",
				"generator": "trumpet_valve_basics",
			},
			{
				"id": "trumpet_lip_partials",
				"title": "Lip Buzz Partials (Play Higher with 0 Valves!)",
				"subtitle": "Jump between C, G, C5 & E5 using air speed and lip buzz!",
				"xp": 45,
				"gems": 20,
				"icon": "BUZ",
				"generator": "trumpet_lip_partials",
			},
			{
				"id": "trumpet_fanfare_blues",
				"title": "Trumpet Fanfare, Pop Hooks & Blues!",
				"subtitle": "Play bold brass pop lines & soulful Blues scale phrases!",
				"xp": 55,
				"gems": 25,
				"icon": "TPT",
				"generator": "trumpet_fanfare_blues",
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


static func _unit_singing_spotlight() -> Dictionary:
	return {
		"id": "unit_singing",
		"title": "Singing Studio: Voice, Pitch Meter & Melodies",
		"subtitle": "Sing into your mic, ride the pitch lane, and check the precision pitch meter!",
		"color": Color("#6D5B8F"),
		"lessons": [
			{
				"id": "sing_warmup",
				"title": "Steady Note Warm-Up",
				"subtitle": "Hold clear, steady pitches inside the green pitch-meter zone.",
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
