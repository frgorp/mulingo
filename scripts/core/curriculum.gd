class_name Curriculum
extends RefCounted

# Progressive Duolingo-style curriculum across all selectable instruments:
# - Instrument Learn Path: hands-on fundamentals -> First Octave -> Simple Melodies ->
#   Instrument Technique -> First-Octave Scales & Songs -> Pop Bootcamp -> World Melodies -> Multi-Octave!
# - Dedicated Music Theory Path (Create -> Theory Path): Ear Training, Intervals, Staff Reading drills,
#   Rhythm Theory, Harmony, and Songwriting / Composition!

static func get_units_for_instrument(instrument_id: String) -> Array[Dictionary]:
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return _get_voice_units()

	var units: Array[Dictionary] = []

	# 1. Instrument Fundamentals, First Octave & Simple Melodies (+ Milestone Song)
	units.append(_unit_instrument_fundamentals(instrument_id))

	# 2. Instrument Technique & Lab (+ Milestone Song)
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var spotlight: Dictionary = mod.get_spotlight_unit().duplicate(true)
	# Ear-to-Instrument Echo opens Unit 2 so it is the 4th guided lesson (right after
	# basics_simple_melodies) while Unit 1 stays purely hands-on (notes -> octave -> melodies).
	_insert_ear_echo_lesson(spotlight, 0, _make_ear_echo_lesson(instrument_id))
	if not spotlight.has("song_milestone"):
		spotlight["song_milestone"] = {
			"mode": "songbook",
			"song_id": "hot_cross_groove",
			"title": "Milestone Song: Hot Cross Groove",
		}
	units.append(spotlight)

	# 3. First-Octave Scales, Simple Songs & Mastery
	units.append(_unit_scales_and_chords(instrument_id))
	# 4. Pop Music Bootcamp
	units.append(_unit_pop_music_bootcamp(instrument_id))
	# 5. World Melodies & Cultural Scales
	units.append(_unit_world_scales(instrument_id))
	# 6. Multi-Octave Mastery & Extended Range
	units.append(_unit_multi_octave_mastery(instrument_id))

	return units


# Flagship 6-Unit Vocal-First Singing Course (zero guitar capo/strumming bloat,
# progressive vocal sirens, solfege, agility runs, pop chorus hooks, world vocals & register bridges!)
static func _get_voice_units() -> Array[Dictionary]:
	var mod: InstrumentModule = InstrumentRegistry.get_module(MusicTheory.INSTRUMENT_VOICE)
	var spotlight_raw: Dictionary = mod.get_spotlight_unit().duplicate(true)

	# Unit 2 draws directly from VoiceModule.get_spotlight_unit() while avoiding duplicating sing_sirens (already in Unit 1)
	var unit2_lessons: Array = []
	for raw_l in (spotlight_raw.get("lessons", []) as Array):
		var ld: Dictionary = raw_l
		if str(ld.get("id", "")) != "sing_sirens":
			unit2_lessons.append(ld)
	unit2_lessons.insert(mini(2, unit2_lessons.size()), _make_ear_echo_lesson(MusicTheory.INSTRUMENT_VOICE))
	var unit2: Dictionary = {
		"id": str(spotlight_raw.get("id", "unit_singing")),
		"title": "Unit 2: Pitch Control, Solfège & Acoustic Tone",
		"subtitle": "Lock steady pitches in the green zone, climb Do–Re–Mi steps, nail vocal leaps & polish your tone!",
		"color": Color("#6D5B8F"),
		"song_milestone": {
			"mode": "songbook",
			"song_id": "hot_cross_groove",
			"title": "Milestone Song: Hot Cross Groove",
		},
		"lessons": unit2_lessons,
	}

	var unit1: Dictionary = {
		"id": "unit_basics",
		"title": "Unit 1: Breath, Sirens & Find Your Voice",
		"subtitle": "Relax your breath, glide through glowing vocal sirens, master your home octave & sing your first melodies!",
		"color": Color("#B85D7A"),
		"song_milestone": {
			"mode": "karaoke",
			"song_id": "twinkle",
			"title": "Karaoke Milestone: Twinkle Starlight",
		},
		"lessons": [
			{
				"id": "basics_notes",
				"title": mod.get_basics_lesson_title(),
				"subtitle": "Get comfortable matching your core starter notes with live pitch tracking!",
				"xp": 30,
				"gems": 12,
				"icon": "1ST",
				"generator": "basics_notes",
			},
			{
				"id": "sing_sirens",
				"title": "Vocal Sirens & Smooth Pitch Glides",
				"subtitle": "Warm up your breath and trace smooth glowing siren curves from low to high and back home!",
				"xp": 35,
				"gems": 15,
				"icon": "GLD",
				"generator": "sing_sirens",
			},
			{
				"id": "basics_first_octave",
				"title": "Master Your Home Octave",
				"subtitle": "Build up all 8 notes of your comfortable vocal octave smoothly — up and back home!",
				"xp": 35,
				"gems": 15,
				"icon": "1-8",
				"generator": "basics_first_octave",
			},
			{
				"id": "basics_simple_melodies",
				"title": "Sing Simple Melodies",
				"subtitle": "Sing Hot Cross Buns, Mary Had a Little Lamb, Twinkle & Ode to Joy in your home octave!",
				"xp": 40,
				"gems": 18,
				"icon": "MLD",
				"generator": "basics_simple_melodies",
			},
		],
	}

	var unit3: Dictionary = {
		"id": "unit_scales_chords",
		"title": "Unit 3: Vocal Agility, Scales & Harmony",
		"subtitle": "Sing Major & Minor scales, crisp pentatonic runs, nimble arpeggios & conquer your Vocal Mastery Boss!",
		"color": Color("#E3A845"),
		"song_milestone": {
			"mode": "karaoke",
			"song_id": "ode_to_joy",
			"title": "Karaoke Milestone: Ode to Joy Sing-Along",
		},
		"lessons": [
			{
				"id": "scales_major_play",
				"title": "Major Scale Vocal Workout",
				"subtitle": "Climb the bright Major Scale smoothly across your home octave!",
				"xp": 40,
				"gems": 18,
				"icon": "MAJ",
				"generator": "scales_major_play",
			},
			{
				"id": "scales_minor_play",
				"title": "Minor Scale Vocal Workout",
				"subtitle": "Explore the expressive Natural Minor Scale with warm resonance!",
				"xp": 40,
				"gems": 18,
				"icon": "MIN",
				"generator": "scales_minor_play",
			},
			{
				"id": "sing_agility_runs",
				"title": "Vocal Agility, Pentatonic Runs & Arpeggios",
				"subtitle": "Flow lightly through Do–Mi–Sol arpeggios, pop pentatonic runs & descending riffs!",
				"xp": 45,
				"gems": 20,
				"icon": "RUN",
				"generator": "sing_agility_runs",
			},
			{
				"id": "scales_chord_boss",
				"title": "Vocal Mastery Boss",
				"subtitle": "Final scale, ear & melody challenge for your singing voice!",
				"xp": 55,
				"gems": 25,
				"icon": "BOS",
				"generator": "scales_chord_boss",
			},
		],
	}

	var unit4: Dictionary = {
		"id": "unit_pop_bootcamp",
		"title": "Unit 4: Pop Vocals, Hooks & Karaoke Phrasing",
		"subtitle": "Sing catchy pop chorus hooks, lock into vocal grooves & master the 4-chord pop song formula!",
		"color": Color("#C84B4B"),
		"song_milestone": {
			"mode": "karaoke",
			"song_id": "starlight_chorus",
			"title": "Karaoke Milestone: Starlight Pop Chorus",
		},
		"lessons": [
			{
				"id": "sing_pop_hooks",
				"title": "Pop Chorus Hooks & Phrasing",
				"subtitle": "Sing catchy I–V–vi–IV chorus hooks with energized breath & bright resonance!",
				"xp": 45,
				"gems": 20,
				"icon": "POP",
				"generator": "sing_pop_hooks",
			},
			{
				"id": "sing_rhythm_phrasing",
				"title": "Vocal Groove & Timing",
				"subtitle": "Lock onto pop backbeats and phrase vocal melodies right in the pocket!",
				"xp": 45,
				"gems": 20,
				"icon": "GRV",
				"generator": "sing_rhythm_phrasing",
			},
			{
				"id": "pop_four_chord_formula",
				"title": "The 4-Chord Pop Formula (I – V – vi – IV)",
				"subtitle": "Decode Nashville numbers & sing catchy phrases over the #1 progression in pop music!",
				"xp": 45,
				"gems": 20,
				"icon": "I-V",
				"generator": "pop_four_chord_formula",
			},
		],
	}

	var unit5: Dictionary = {
		"id": "unit_world_scales",
		"title": "Unit 5: World Vocal Traditions",
		"subtitle": "Sing serene East Asian pentatonics, expressive Indian Ragas & Maqam Hijaz, and soulful Blues & Celtic melodies!",
		"color": Color("#4A9894"),
		"lessons": [
			{
				"id": "world_east_asian",
				"title": "East Asian Vocals: Chinese Gong & Japanese Hirajoshi",
				"subtitle": "Sing serene Chinese pentatonic & Japanese Hirajoshi / Yo vocal lines!",
				"xp": 45,
				"gems": 20,
				"icon": "EAS",
				"generator": "world_east_asian",
			},
			{
				"id": "world_hijaz_raga",
				"title": "Indian Ragas, Maqam Hijaz & Andalusian Melodies",
				"subtitle": "Explore expressive augmented-2nd vocal scales across India, Middle East & Spain!",
				"xp": 50,
				"gems": 22,
				"icon": "RAG",
				"generator": "world_hijaz_raga",
			},
			{
				"id": "world_blues_celtic",
				"title": "Soulful Blues & Celtic Irish Dorian Vocals",
				"subtitle": "Nail the expressive 'Blue Note' (b5) and lively Celtic vocal ornaments!",
				"xp": 50,
				"gems": 22,
				"icon": "BLU",
				"generator": "world_blues_celtic",
			},
		],
	}

	var unit6: Dictionary = {
		"id": "unit_multi_octave",
		"title": "Unit 6: Extended Vocal Range & Register Bridges",
		"subtitle": "Connect warm chest voice to floating head voice smoothly and expand beyond a single octave!",
		"color": Color("#6D5B8F"),
		"lessons": [
			{
				"id": "sing_register_bridge",
				"title": "Chest-to-Head Voice Smooth Bridge",
				"subtitle": "Glide effortlessly across your vocal passaggio with a relaxed throat & buoyant breath!",
				"xp": 50,
				"gems": 22,
				"icon": "BRG",
				"generator": "sing_register_bridge",
			},
			{
				"id": "multi_oct_range_explorer",
				"title": "Extended Vocal Range Explorer",
				"subtitle": "Connect warm low tones and bright high head-voice notes cleanly!",
				"xp": 45,
				"gems": 20,
				"icon": "2X8",
				"generator": "multi_oct_range_explorer",
			},
			{
				"id": "multi_oct_2oct_scales",
				"title": "Extended Arpeggios & Wide Vocal Scales",
				"subtitle": "Sing wide arpeggios & extended 1.5-octave agility patterns!",
				"xp": 55,
				"gems": 24,
				"icon": "2OC",
				"generator": "multi_oct_2oct_scales",
			},
		],
	}

	return [unit1, unit2, unit3, unit4, unit5, unit6]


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
			"id": "unit_theory_ear_intervals",
			"title": "Theory Lab 1: Ear Training & Intervals",
			"subtitle": "Train your musical ear on high vs. low, Major vs. Minor moods, steps, skips, and hero leaps!",
			"color": Color("#5973A3"),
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
					"id": "basics_pitch_match",
					"title": "Pitch Match Magic",
					"subtitle": "Match the note with your ear or microphone!",
					"xp": 35,
					"gems": 15,
					"icon": "MIC",
					"generator": "basics_pitch_match",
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
		},
		{
			"id": "unit_staff",
			"title": "Theory Lab 2: Reading Sheet Music & Notation",
			"subtitle": "Decode Treble & Bass clefs, key signatures, sharps, flats, and ledger lines!",
			"color": Color("#4A9894"),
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
		},
		_unit_rhythm_lab(),
		{
			"id": "unit_theory_core",
			"title": "Theory Lab 4: How Music Works (Harmony & World Ears)",
			"subtitle": "Master steps, moods, home notes, harmony, and global scale traditions!",
			"color": Color("#4E89AE"),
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
		},
		{
			"id": "unit_theory_compose",
			"title": "Theory Lab 5: Compose Your Own Music!",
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


# "Ear-to-Instrument Echo" Call-and-Response lesson (generator handled by ExerciseGenerator).
static func _make_ear_echo_lesson(instrument_id: String) -> Dictionary:
	if instrument_id == MusicTheory.INSTRUMENT_VOICE:
		return {
			"id": "ear_echo_play",
			"title": "Echo Back What You Hear!",
			"subtitle": "Listen to short phrases, feel which way they move, then sing them right back by ear!",
			"xp": 40,
			"gems": 18,
			"icon": "EAR",
			"generator": "ear_echo_play",
		}
	var dname: String = InstrumentRegistry.get_module(instrument_id).get_display_name()
	return {
		"id": "ear_echo_play",
		"title": "Ear-to-Instrument Echo",
		"subtitle": "Hear a short phrase, picture its shape, then play it back on your %s by ear!" % dname,
		"xp": 40,
		"gems": 18,
		"icon": "EAR",
		"generator": "ear_echo_play",
	}


static func _insert_ear_echo_lesson(unit: Dictionary, at_index: int, lesson: Dictionary) -> void:
	var lessons: Array = (unit.get("lessons", []) as Array).duplicate()
	for raw_l in lessons:
		if str((raw_l as Dictionary).get("id", "")) == str(lesson.get("id", "")):
			return
	lessons.insert(clampi(at_index, 0, lessons.size()), lesson)
	unit["lessons"] = lessons


static func _unit_instrument_fundamentals(instrument_id: String) -> Dictionary:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var dname: String = mod.get_display_name()
	var note_lesson_title: String = mod.get_basics_lesson_title()

	var oct_label := "C4 – C5"
	match instrument_id:
		MusicTheory.INSTRUMENT_GUITAR:
			oct_label = "C3 – C4 (Open Position)"
		MusicTheory.INSTRUMENT_VIOLIN:
			oct_label = "D4 – D5 (1st Position)"
		MusicTheory.INSTRUMENT_CELLO:
			oct_label = "C3 – C4 (1st Position)"
		MusicTheory.INSTRUMENT_FLUTE:
			oct_label = "G4 – G5 (First Octave)"
		MusicTheory.INSTRUMENT_DIZI:
			oct_label = "D5 – D6 (Home Octave)"
		MusicTheory.INSTRUMENT_TRUMPET:
			oct_label = "Bb3 – Bb4 (Written C–C)"
		MusicTheory.INSTRUMENT_VOICE:
			oct_label = "Your Home Octave"

	return {
		"id": "unit_basics",
		"title": "Unit 1: %s Fundamentals & First Octave" % dname,
		"subtitle": "Build core %s technique, master your first octave (%s), and play your first real melodies!" % [dname, oct_label],
		"color": Color("#5A9367"),
		"song_milestone": {
			"mode": "songbook",
			"song_id": "hot_cross_groove",
			"title": "Milestone Song: Hot Cross Groove",
		},
		"lessons": [
			{
				"id": "basics_notes",
				"title": note_lesson_title,
				"subtitle": "Get comfortable with your %s's essential starter notes!" % dname,
				"xp": 30,
				"gems": 12,
				"icon": "1ST",
				"generator": "basics_notes",
			},
			{
				"id": "basics_first_octave",
				"title": "Master the First Octave (%s)" % oct_label,
				"subtitle": "Build up all 8 notes of your first octave smoothly — up and back home!",
				"xp": 35,
				"gems": 15,
				"icon": "1-8",
				"generator": "basics_first_octave",
			},
			{
				"id": "basics_simple_melodies",
				"title": "Play Simple Melodies",
				"subtitle": "Play Hot Cross Buns, Mary Had a Little Lamb, Twinkle & Ode to Joy in your first octave!",
				"xp": 40,
				"gems": 18,
				"icon": "MLD",
				"generator": "basics_simple_melodies",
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
		],
	}


static func _unit_scales_and_chords(instrument_id: String) -> Dictionary:
	var scale_sub := "Play Major & Natural Minor scales, read first-octave melodies, and conquer your Mastery Boss!"
	if instrument_id == MusicTheory.INSTRUMENT_VIOLIN or instrument_id == MusicTheory.INSTRUMENT_CELLO:
		scale_sub = "Play Major & Minor scales and melodies in tune with live teacher feedback & metronome!"
	elif instrument_id == MusicTheory.INSTRUMENT_VOICE:
		scale_sub = "Sing Major & Minor scales and melodies smoothly on the live vocal pitch lane!"

	return {
		"id": "unit_scales_chords",
		"title": "First-Octave Scales & Simple Songs",
		"subtitle": scale_sub,
		"color": Color("#E3A845"),
		"song_milestone": {
			"mode": "songbook",
			"song_id": "ode_to_joy_song",
			"title": "Milestone Song: Ode to Joy",
		},
		"lessons": [
			{
				"id": "scales_major_play",
				"title": "Major Scale Workout",
				"subtitle": "Climb the bright Major Scale cleanly across the first octave!",
				"xp": 40,
				"gems": 18,
				"icon": "MAJ",
				"generator": "scales_major_play",
			},
			{
				"id": "scales_minor_play",
				"title": "Minor Scale Workout",
				"subtitle": "Explore the expressive Natural Minor Scale across the first octave!",
				"xp": 40,
				"gems": 18,
				"icon": "MIN",
				"generator": "scales_minor_play",
			},
			{
				"id": "staff_play_first_notes",
				"title": "Play Simple Melodies From the Staff",
				"subtitle": "Read black-ink notes on the staff and play short first-octave phrases!",
				"xp": 40,
				"gems": 16,
				"icon": "PLY",
				"generator": "staff_play_first_notes",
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
		"title": "Theory Lab 3: Rhythm, Rests & Grooves",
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
