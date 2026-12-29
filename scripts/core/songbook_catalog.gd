class_name SongbookCatalog
extends RefCounted

# Curated Global Songbook: 22 fun playable songs across 4 progressive skill levels,
# authentic key/time signatures, two-hand Piano accompaniment (explicit & auto-synthesized!),
# and diverse world musical traditions (China, Japan, Korea, India, Middle East,
# Spain, Mexico, Ireland/Celtic, France, Germany, England, USA Jazz/Pop & Ghibli-inspired!).
# Designed to break up scale drills with real, joyful music on ALL 9 instruments!

const LEVEL_NAMES := {
	1: "Lv 1: First Songs",
	2: "Lv 2: Folk & Fun",
	3: "Lv 3: World & Pop",
	4: "Lv 4: Showpieces",
}

const REGION_FILTERS := [
	{"id": "all", "label": "All Cultures"},
	{"id": "imported", "label": "My Sheet Photos"},
	{"id": "east_asia", "label": "East Asia"},
	{"id": "europe_celtic", "label": "Europe & Celtic"},
	{"id": "latin_spain", "label": "Spain & Latin"},
	{"id": "india_mideast", "label": "India & Mid-East"},
	{"id": "jazz_pop", "label": "Jazz, Blues & Pop"},
]

const SONGS := [
	# ==================== LEVEL 1: FIRST SONGS ====================
	{
		"id": "hot_cross_groove",
		"title": "Hot Cross Groove",
		"culture": "England / Classic",
		"region": "europe_celtic",
		"level": 1,
		"bpm": 96,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "pop_four",
		"scale_tag": "3-Note Major Starter",
		"recommended_inst": MusicTheory.INSTRUMENT_FLUTE,
		"story": "The ultimate 3-note beginner classic — jazzed up with a lively pop backing drumbeat!",
		"notes": [
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "sakura_blossoms",
		"title": "Sakura, Sakura (さくら)",
		"culture": "Japan",
		"region": "east_asia",
		"level": 1,
		"bpm": 82,
		"beats_per_bar": 4,
		"key_signature": "Am",
		"time_signature": "4/4",
		"groove": "ballad_pulse",
		"scale_tag": "Japanese Hirajoshi / In",
		"recommended_inst": MusicTheory.INSTRUMENT_FLUTE,
		"story": "Japan's beloved cherry blossom song! Uses only 5 notes with haunting half-steps — easy and magical on Flute, Dizi, Piano, or Guitar!",
		"notes": [
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 2.0, "chord": "Em"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 2.0, "chord": "Em"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 1.0, "chord": "Em"},
			{"midi": 72, "beats": 1.0, "chord": "F"},
			{"midi": 71, "beats": 1.0, "chord": "Em"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 0.5, "chord": "Em"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 65, "beats": 2.0, "chord": "Dm"},
			{"midi": 64, "beats": 1.0, "chord": "Em"},
			{"midi": 60, "beats": 1.0, "chord": "Am"},
			{"midi": 64, "beats": 1.0, "chord": "Em"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "Em"},
			{"midi": 64, "beats": 0.5, "chord": "Em"},
			{"midi": 60, "beats": 0.5, "chord": "Am"},
			{"midi": 59, "beats": 2.0, "chord": "Em"},
		],
	},
	{
		"id": "twinkle_starlight",
		"title": "Twinkle, Twinkle, Little Star",
		"culture": "France / Traditional",
		"region": "europe_celtic",
		"level": 1,
		"bpm": 96,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "pop_four",
		"scale_tag": "C Major (Perfect 5th Leap!)",
		"recommended_inst": MusicTheory.INSTRUMENT_VIOLIN,
		"story": "The world's favorite first violin & piano tune — teaches that sparkling Do -> Sol Perfect 5th jump!",
		"notes": [
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 2.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "frere_jacques",
		"title": "Frère Jacques (Brother John)",
		"culture": "France",
		"region": "europe_celtic",
		"level": 1,
		"bpm": 104,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "island_strum",
		"scale_tag": "C Major Folk Round",
		"recommended_inst": MusicTheory.INSTRUMENT_UKULELE,
		"story": "Cheerful French folk round — fun and super catchy with steady quarter & eighth notes!",
		"notes": [
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 2.0, "chord": "C"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "F"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 55, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},

	# ==================== LEVEL 2: FOLK & CULTURAL ADVENTURES ====================
	{
		"id": "minuet_in_g",
		"title": "Minuet in G (Bach)",
		"culture": "Germany / Baroque Classic",
		"region": "europe_celtic",
		"level": 2,
		"bpm": 104,
		"beats_per_bar": 3,
		"key_signature": "G",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "G Major (1#) · Two-Hand Waltz",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "One of the world's most beloved piano melodies from Bach's Notebook for Anna Magdalena — sparkling 3/4 waltz with a real Left-Hand bass accompaniment!",
		"notes": [
			# Bar 1 (G)
			{"midi": 74, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "G"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 72, "beats": 0.5, "chord": "G"},
			# Bar 2 (G)
			{"midi": 74, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			# Bar 3 (C)
			{"midi": 76, "beats": 1.0, "chord": "C"},
			{"midi": 72, "beats": 0.5, "chord": "C"},
			{"midi": 74, "beats": 0.5, "chord": "C"},
			{"midi": 76, "beats": 0.5, "chord": "C"},
			{"midi": 78, "beats": 0.5, "chord": "C"},
			# Bar 4 (G)
			{"midi": 79, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			# Bar 5 (C)
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 74, "beats": 0.5, "chord": "C"},
			{"midi": 72, "beats": 0.5, "chord": "C"},
			{"midi": 71, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "C"},
			# Bar 6 (G)
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 72, "beats": 0.5, "chord": "G"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "G"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			# Bar 7 (D)
			{"midi": 69, "beats": 1.0, "chord": "D"},
			{"midi": 71, "beats": 0.5, "chord": "D"},
			{"midi": 69, "beats": 0.5, "chord": "D"},
			{"midi": 67, "beats": 0.5, "chord": "D"},
			{"midi": 66, "beats": 0.5, "chord": "D"},
			# Bar 8 (G)
			{"midi": 67, "beats": 2.0, "chord": "G"},
			{"midi": -1, "beats": 1.0, "is_rest": true, "chord": "G"},
		],
		"lh_notes": [
			# Bar 1: G2+D3 half, E3 quarter
			{"midis": [43, 50], "beats": 2.0},
			{"midi": 52, "beats": 1.0},
			# Bar 2: B2+G3 half, D3 quarter
			{"midis": [47, 55], "beats": 2.0},
			{"midi": 50, "beats": 1.0},
			# Bar 3: C3+G3 dotted half
			{"midis": [48, 55], "beats": 3.0},
			# Bar 4: B2+G3 half, D3 quarter
			{"midis": [47, 55], "beats": 2.0},
			{"midi": 50, "beats": 1.0},
			# Bar 5: C3 – E3 – G3 waltz bass
			{"midi": 48, "beats": 1.0},
			{"midi": 52, "beats": 1.0},
			{"midi": 55, "beats": 1.0},
			# Bar 6: G2 – B2 – D3 waltz bass
			{"midi": 43, "beats": 1.0},
			{"midi": 47, "beats": 1.0},
			{"midi": 50, "beats": 1.0},
			# Bar 7: D3 – F#3 – A2 dominant cadence
			{"midi": 50, "beats": 1.0},
			{"midi": 54, "beats": 1.0},
			{"midi": 45, "beats": 1.0},
			# Bar 8: G2+D3+G3 resolving chord + quarter rest
			{"midis": [43, 50, 55], "beats": 2.0},
			{"midi": -1, "beats": 1.0, "is_rest": true},
		],
	},
	{
		"id": "moonlight_pop_ballad",
		"title": "Moonlight Cinema Ballad",
		"culture": "Modern Pop Ballad",
		"region": "jazz_pop",
		"level": 2,
		"bpm": 88,
		"beats_per_bar": 4,
		"key_signature": "F",
		"time_signature": "4/4",
		"prefer_flats": true,
		"groove": "ballad_pulse",
		"scale_tag": "F Major (1b Bb) · Syncopated Pop Ballad",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "A warm cinema pop ballad in Key of F with real flats, beamed eighth-note hooks, breath rests, ties, and a glowing Left-Hand piano accompaniment!",
		"notes": [
			# Bar 1 (F) — tied anticipation into Bar 2
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 72, "beats": 0.5, "chord": "F"},
			{"midi": 69, "beats": 0.5, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "F"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 69, "beats": 0.5, "chord": "F", "tied_to_next": true},
			# Bar 2 (C) — tied landing + crisp eighth rest pickup
			{"midi": 69, "beats": 1.0, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "C"},
			# Bar 3 (Dm) — expressive Bb4 -> A4 -> F4 dotted quarter
			{"midi": 70, "beats": 0.5, "chord": "Dm"},
			{"midi": 69, "beats": 0.5, "chord": "Dm"},
			{"midi": 65, "beats": 1.5, "chord": "Dm"},
			{"midi": 62, "beats": 0.5, "chord": "Dm"},
			{"midi": 65, "beats": 1.0, "chord": "Dm"},
			# Bar 4 (Bb) — breath quarter rest
			{"midi": 67, "beats": 1.5, "chord": "Bb"},
			{"midi": 65, "beats": 0.5, "chord": "Bb"},
			{"midi": 65, "beats": 1.0, "chord": "Bb"},
			{"midi": -1, "beats": 1.0, "is_rest": true, "chord": "Bb"},
			# Bar 5 (F) — soaring phrase with cross-bar tie
			{"midi": 72, "beats": 1.0, "chord": "F"},
			{"midi": 74, "beats": 0.5, "chord": "F"},
			{"midi": 72, "beats": 0.5, "chord": "F"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 67, "beats": 0.5, "chord": "F", "tied_to_next": true},
			# Bar 6 (C)
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 70, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "C"},
			# Bar 7 (Dm -> Bb)
			{"midi": 69, "beats": 1.0, "chord": "Dm"},
			{"midi": 65, "beats": 0.5, "chord": "Dm"},
			{"midi": 67, "beats": 0.5, "chord": "Dm"},
			{"midi": 70, "beats": 1.0, "chord": "Bb"},
			{"midi": 74, "beats": 0.5, "chord": "Bb"},
			{"midi": 72, "beats": 0.5, "chord": "Bb"},
			# Bar 8 (Bbm -> F) — cinematic borrowed minor IV (Db5 flat accidental!) -> F
			{"midi": 73, "beats": 1.0, "chord": "Bbm"},
			{"midi": 72, "beats": 0.5, "chord": "Bbm"},
			{"midi": 69, "beats": 0.5, "chord": "Bbm"},
			{"midi": 65, "beats": 2.0, "chord": "F"},
		],
		"lh_notes": [
			# Bar 1 (F)
			{"midi": 41, "beats": 1.0},
			{"midi": 48, "beats": 1.0},
			{"midis": [53, 57], "beats": 2.0},
			# Bar 2 (C)
			{"midi": 48, "beats": 1.0},
			{"midi": 55, "beats": 1.0},
			{"midis": [52, 55], "beats": 2.0},
			# Bar 3 (Dm)
			{"midi": 50, "beats": 1.0},
			{"midi": 57, "beats": 1.0},
			{"midis": [53, 57], "beats": 2.0},
			# Bar 4 (Bb)
			{"midi": 46, "beats": 1.0},
			{"midi": 53, "beats": 1.0},
			{"midis": [50, 53], "beats": 1.0},
			{"midi": -1, "beats": 1.0, "is_rest": true},
			# Bar 5 (F)
			{"midi": 41, "beats": 1.0},
			{"midi": 48, "beats": 1.0},
			{"midis": [53, 57], "beats": 2.0},
			# Bar 6 (C)
			{"midi": 48, "beats": 1.0},
			{"midi": 55, "beats": 1.0},
			{"midis": [52, 55], "beats": 2.0},
			# Bar 7 (Dm -> Bb)
			{"midis": [50, 57], "beats": 2.0},
			{"midis": [46, 53], "beats": 2.0},
			# Bar 8 (Bbm -> F)
			{"midis": [46, 53], "beats": 2.0},
			{"midis": [41, 48, 53], "beats": 2.0},
		],
	},
	{
		"id": "mo_li_hua",
		"title": "Mo Li Hua — Jasmine Flower (茉莉花)",
		"culture": "China",
		"region": "east_asia",
		"level": 2,
		"bpm": 88,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "ballad_pulse",
		"scale_tag": "Chinese Gong Pentatonic",
		"recommended_inst": MusicTheory.INSTRUMENT_DIZI,
		"story": "One of China's most famous folk melodies! Pure Gong Pentatonic notes that sing effortlessly on Bamboo Dizi, Flute, or Piano!",
		"notes": [
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 72, "beats": 0.5, "chord": "C"},
			{"midi": 72, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 67, "beats": 1.5, "chord": "G"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "ode_to_joy_song",
		"title": "Ode to Joy Anthem",
		"culture": "Germany / Classical Pop",
		"region": "europe_celtic",
		"level": 2,
		"bpm": 106,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "pop_four",
		"scale_tag": "C Major Anthem",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "Beethoven's joyful melody over a modern pop groove — sounds triumphant on every single instrument!",
		"notes": [
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 64, "beats": 1.0, "chord": "Am"},
			{"midi": 64, "beats": 1.5, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 62, "beats": 2.0, "chord": "G"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "saints_marching",
		"title": "When the Saints Go Marching In",
		"culture": "USA / New Orleans Jazz",
		"region": "jazz_pop",
		"level": 2,
		"bpm": 116,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "upbeat_bounce",
		"scale_tag": "New Orleans Brass Major",
		"recommended_inst": MusicTheory.INSTRUMENT_TRUMPET,
		"story": "The ultimate New Orleans parade classic! Sounds electric on Brass Trumpet, Piano, Guitar, and Ukulele!",
		"notes": [
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 2.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 2.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 2.0, "chord": "G7"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G7"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "scarborough_fair",
		"title": "Scarborough Fair",
		"culture": "England / Celtic",
		"region": "europe_celtic",
		"level": 2,
		"bpm": 92,
		"beats_per_bar": 3,
		"key_signature": "C",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "Dorian Folk Mode (3/4)",
		"recommended_inst": MusicTheory.INSTRUMENT_GUITAR,
		"story": "A hauntingly beautiful English folk ballad in Dorian mode — listen for that bright raised 6th note!",
		"notes": [
			{"midi": 62, "beats": 2.0, "chord": "Dm"},
			{"midi": 62, "beats": 1.0, "chord": "Dm"},
			{"midi": 69, "beats": 2.0, "chord": "Dm"},
			{"midi": 69, "beats": 1.0, "chord": "Dm"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 3.0, "chord": "Dm"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 74, "beats": 1.0, "chord": "Dm"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 69, "beats": 1.0, "chord": "Dm"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 69, "beats": 2.0, "chord": "Dm"},
		],
	},
	{
		"id": "la_cucaracha",
		"title": "La Cucaracha Fiesta",
		"culture": "Mexico / Latin Folk",
		"region": "latin_spain",
		"level": 2,
		"bpm": 116,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "island_strum",
		"scale_tag": "Sunny Latin Major",
		"recommended_inst": MusicTheory.INSTRUMENT_TRUMPET,
		"story": "Super energetic Mexican folk fiesta favorite — full of snappy rhythms that shine on Trumpet, Guitar & Ukulele!",
		"notes": [
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 1.5, "chord": "F"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 1.5, "chord": "F"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 62, "beats": 0.5, "chord": "G"},
			{"midi": 60, "beats": 1.5, "chord": "C"},
		],
	},

	# ==================== LEVEL 3: WORLD & POP CLASSICS ====================
	{
		"id": "fur_elise_theme",
		"title": "Für Elise Theme (Beethoven)",
		"culture": "Germany / Classical Favorite",
		"region": "europe_celtic",
		"level": 3,
		"bpm": 112,
		"beats_per_bar": 3,
		"key_signature": "Am",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "A Minor (3/4) · Iconic Two-Hand Piano",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "Beethoven's instantly recognizable E–D#–E–D#–E–B–D–C–A melody with authentic rests and flowing Left-Hand bass arpeggios!",
		"notes": [
			# Bar 1: half rest + iconic E5-D#5 pickup
			{"midi": -1, "beats": 2.0, "is_rest": true, "chord": "Am"},
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 75, "beats": 0.5, "chord": "Am"},
			# Bar 2: E5-D#5-E5-B4-D5-C5
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 75, "beats": 0.5, "chord": "Am"},
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 71, "beats": 0.5, "chord": "Am"},
			{"midi": 74, "beats": 0.5, "chord": "Am"},
			{"midi": 72, "beats": 0.5, "chord": "Am"},
			# Bar 3: A4 + eighth rest + C4-E4-A4
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
			{"midi": 60, "beats": 0.5, "chord": "Am"},
			{"midi": 64, "beats": 0.5, "chord": "Am"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			# Bar 4: B4 + eighth rest + E4-G#4-B4
			{"midi": 71, "beats": 1.0, "chord": "E"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "E"},
			{"midi": 64, "beats": 0.5, "chord": "E"},
			{"midi": 68, "beats": 0.5, "chord": "E"},
			{"midi": 71, "beats": 0.5, "chord": "E"},
			# Bar 5: C5 + eighth rest + E4-E5-D#5
			{"midi": 72, "beats": 1.0, "chord": "Am"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
			{"midi": 64, "beats": 0.5, "chord": "Am"},
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 75, "beats": 0.5, "chord": "Am"},
			# Bar 6: E5-D#5-E5-B4-D5-C5
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 75, "beats": 0.5, "chord": "Am"},
			{"midi": 76, "beats": 0.5, "chord": "Am"},
			{"midi": 71, "beats": 0.5, "chord": "Am"},
			{"midi": 74, "beats": 0.5, "chord": "Am"},
			{"midi": 72, "beats": 0.5, "chord": "Am"},
			# Bar 7: A4 + eighth rest + C4-E4-A4
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
			{"midi": 60, "beats": 0.5, "chord": "Am"},
			{"midi": 64, "beats": 0.5, "chord": "Am"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			# Bar 8: B4-E4-C5-B4 -> A4 resolving home
			{"midi": 71, "beats": 0.5, "chord": "E"},
			{"midi": 64, "beats": 0.5, "chord": "E"},
			{"midi": 72, "beats": 0.5, "chord": "E"},
			{"midi": 71, "beats": 0.5, "chord": "E"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
		],
		"lh_notes": [
			# Bars 1-2: RH solo pickup
			{"midi": -1, "beats": 3.0, "is_rest": true},
			{"midi": -1, "beats": 3.0, "is_rest": true},
			# Bar 3: A2 – E3 – A3 arpeggio
			{"midi": 45, "beats": 0.5},
			{"midi": 52, "beats": 0.5},
			{"midi": 57, "beats": 0.5},
			{"midi": -1, "beats": 1.5, "is_rest": true},
			# Bar 4: E2 – E3 – G#3 arpeggio
			{"midi": 40, "beats": 0.5},
			{"midi": 52, "beats": 0.5},
			{"midi": 56, "beats": 0.5},
			{"midi": -1, "beats": 1.5, "is_rest": true},
			# Bar 5: A2 – E3 – A3 arpeggio
			{"midi": 45, "beats": 0.5},
			{"midi": 52, "beats": 0.5},
			{"midi": 57, "beats": 0.5},
			{"midi": -1, "beats": 1.5, "is_rest": true},
			# Bar 6: RH motif solo
			{"midi": -1, "beats": 3.0, "is_rest": true},
			# Bar 7: A2 – E3 – A3 arpeggio
			{"midi": 45, "beats": 0.5},
			{"midi": 52, "beats": 0.5},
			{"midi": 57, "beats": 0.5},
			{"midi": -1, "beats": 1.5, "is_rest": true},
			# Bar 8: E2 – G#2 -> A2+E3 cadence
			{"midi": 40, "beats": 1.0},
			{"midi": 44, "beats": 1.0},
			{"midis": [45, 52], "beats": 1.0},
		],
	},
	{
		"id": "canon_in_d_piano",
		"title": "Canon in D — Pop Piano (Pachelbel)",
		"culture": "Baroque / Pop Piano",
		"region": "jazz_pop",
		"level": 3,
		"bpm": 84,
		"beats_per_bar": 4,
		"key_signature": "D",
		"time_signature": "4/4",
		"groove": "ballad_pulse",
		"scale_tag": "D Major (2# F#, C#) · Two-Hand Canon",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "Pachelbel's timeless Canon in its original Key of D — pairing a soaring expressive melody with the legendary descending D–A–B–F#–G–D–G–A Left-Hand bassline!",
		"notes": [
			# Bar 1 (D -> A)
			{"midi": 78, "beats": 1.5, "chord": "D"},
			{"midi": 76, "beats": 0.5, "chord": "D"},
			{"midi": 76, "beats": 1.0, "chord": "A"},
			{"midi": 73, "beats": 1.0, "chord": "A"},
			# Bar 2 (Bm -> F#m)
			{"midi": 74, "beats": 1.5, "chord": "Bm"},
			{"midi": 71, "beats": 0.5, "chord": "Bm"},
			{"midi": 73, "beats": 1.0, "chord": "F#m"},
			{"midi": 69, "beats": 1.0, "chord": "F#m"},
			# Bar 3 (G -> D)
			{"midi": 71, "beats": 1.5, "chord": "G"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 1.5, "chord": "D"},
			{"midi": 66, "beats": 0.5, "chord": "D"},
			# Bar 4 (G -> A) + breath rest
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 69, "beats": 1.5, "chord": "A"},
			{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "A"},
			# Bar 5 (D -> A) flowing eighth variation
			{"midi": 78, "beats": 0.5, "chord": "D"},
			{"midi": 76, "beats": 0.5, "chord": "D"},
			{"midi": 78, "beats": 0.5, "chord": "D"},
			{"midi": 74, "beats": 0.5, "chord": "D"},
			{"midi": 76, "beats": 0.5, "chord": "A"},
			{"midi": 73, "beats": 0.5, "chord": "A"},
			{"midi": 76, "beats": 1.0, "chord": "A"},
			# Bar 6 (Bm -> F#m)
			{"midi": 74, "beats": 0.5, "chord": "Bm"},
			{"midi": 71, "beats": 0.5, "chord": "Bm"},
			{"midi": 74, "beats": 1.0, "chord": "Bm"},
			{"midi": 73, "beats": 0.5, "chord": "F#m"},
			{"midi": 69, "beats": 0.5, "chord": "F#m"},
			{"midi": 69, "beats": 1.0, "chord": "F#m"},
			# Bar 7 (G -> D)
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "G"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "D"},
			{"midi": 67, "beats": 0.5, "chord": "D"},
			{"midi": 66, "beats": 1.0, "chord": "D"},
			# Bar 8 (G -> A -> D)
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "A"},
			{"midi": 73, "beats": 0.5, "chord": "A"},
			{"midi": 74, "beats": 2.0, "chord": "D"},
		],
		"lh_notes": [
			# Iconic descending Canon bass: D – A – B – F# – G – D – G – A
			{"midis": [50, 57], "beats": 2.0},
			{"midis": [45, 52], "beats": 2.0},
			{"midis": [47, 54], "beats": 2.0},
			{"midis": [42, 49], "beats": 2.0},
			{"midis": [43, 50], "beats": 2.0},
			{"midis": [50, 57], "beats": 2.0},
			{"midis": [43, 50], "beats": 2.0},
			{"midis": [45, 52], "beats": 2.0},
			# Second cycle: moving quarter-note bass accompaniment
			{"midi": 50, "beats": 1.0},
			{"midi": 57, "beats": 1.0},
			{"midi": 45, "beats": 1.0},
			{"midi": 52, "beats": 1.0},
			{"midi": 47, "beats": 1.0},
			{"midi": 54, "beats": 1.0},
			{"midi": 42, "beats": 1.0},
			{"midi": 49, "beats": 1.0},
			{"midi": 43, "beats": 1.0},
			{"midi": 50, "beats": 1.0},
			{"midi": 50, "beats": 1.0},
			{"midi": 54, "beats": 1.0},
			{"midi": 43, "beats": 1.0},
			{"midi": 45, "beats": 1.0},
			{"midis": [50, 54, 57], "beats": 2.0},
		],
	},
	{
		"id": "arirang_korea",
		"title": "Arirang (Korean Folk Anthem)",
		"culture": "Korea",
		"region": "east_asia",
		"level": 3,
		"bpm": 86,
		"beats_per_bar": 3,
		"key_signature": "C",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "Korean Pentatonic Waltz (3/4)",
		"recommended_inst": MusicTheory.INSTRUMENT_DIZI,
		"story": "Korea's cherished folk anthem in gentle 3/4 swaying rhythm — lyrical and heartfelt on Dizi, Flute, Violin, or Singing!",
		"notes": [
			{"midi": 60, "beats": 1.5, "chord": "C"},
			{"midi": 62, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.5, "chord": "G"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 3.0, "chord": "G"},
			{"midi": 67, "beats": 1.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "F"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "andalusian_flamenco",
		"title": "Andalusian Sunset (Flamenco)",
		"culture": "Spain",
		"region": "latin_spain",
		"level": 3,
		"bpm": 106,
		"beats_per_bar": 4,
		"key_signature": "Am",
		"time_signature": "4/4",
		"groove": "island_strum",
		"scale_tag": "Spanish Phrygian Dominant",
		"recommended_inst": MusicTheory.INSTRUMENT_GUITAR,
		"story": "Fiery Andalusian Guitar riff using the signature E – F – G# – A Flamenco scale!",
		"notes": [
			{"midi": 64, "beats": 1.0, "chord": "E"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 68, "beats": 1.0, "chord": "E"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 68, "beats": 1.0, "chord": "E"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "E"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 68, "beats": 1.0, "chord": "E"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 1.0, "chord": "E"},
			{"midi": 72, "beats": 1.0, "chord": "F"},
			{"midi": 71, "beats": 0.5, "chord": "E"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 68, "beats": 1.0, "chord": "E"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 2.0, "chord": "E"},
		],
	},
	{
		"id": "midnight_hijaz_dance",
		"title": "Midnight Oasis (Maqam Hijaz)",
		"culture": "Middle East",
		"region": "india_mideast",
		"level": 3,
		"bpm": 104,
		"beats_per_bar": 4,
		"key_signature": "Dm",
		"time_signature": "4/4",
		"groove": "upbeat_bounce",
		"scale_tag": "Arabic Maqam Hijaz",
		"recommended_inst": MusicTheory.INSTRUMENT_FLUTE,
		"story": "Lively Middle Eastern dance tune built on Maqam Hijaz (D – Eb – F# – G – A) — dramatic, warm, and super fun to groove!",
		"notes": [
			{"midi": 62, "beats": 1.0, "chord": "D"},
			{"midi": 63, "beats": 0.5, "chord": "Dm"},
			{"midi": 66, "beats": 1.0, "chord": "D"},
			{"midi": 67, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 1.0, "chord": "D"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 66, "beats": 1.0, "chord": "D"},
			{"midi": 63, "beats": 1.0, "chord": "Dm"},
			{"midi": 62, "beats": 1.0, "chord": "D"},
			{"midi": 69, "beats": 1.0, "chord": "D"},
			{"midi": 70, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "D"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 66, "beats": 1.0, "chord": "D"},
			{"midi": 63, "beats": 1.0, "chord": "Dm"},
			{"midi": 62, "beats": 2.0, "chord": "D"},
		],
	},
	{
		"id": "koriko_bakery_waltz",
		"title": "Koriko Bakery Waltz",
		"culture": "Storybook Pop Waltz",
		"region": "jazz_pop",
		"level": 3,
		"bpm": 98,
		"beats_per_bar": 3,
		"key_signature": "C",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "Whimsical 3/4 Pop Waltz",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "A breezy seaside-bakery 3/4 waltz inspired by animated storybook soundtracks — gliding over C – G – Am – F!",
		"notes": [
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 71, "beats": 2.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 72, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 1.0, "chord": "Am"},
			{"midi": 69, "beats": 2.0, "chord": "F"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 62, "beats": 1.0, "chord": "G"},
			{"midi": 60, "beats": 3.0, "chord": "C"},
		],
	},
	{
		"id": "greensleeves_folk",
		"title": "Greensleeves",
		"culture": "England / Renaissance",
		"region": "europe_celtic",
		"level": 3,
		"bpm": 92,
		"beats_per_bar": 3,
		"key_signature": "Am",
		"time_signature": "3/4",
		"groove": "ballad_pulse",
		"scale_tag": "A Minor Melodic Ballad",
		"recommended_inst": MusicTheory.INSTRUMENT_VIOLIN,
		"story": "Timeless Tudor melody that sounds stunning on Violin, Cello, Flute, Guitar, and Piano!",
		"notes": [
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 72, "beats": 2.0, "chord": "Am"},
			{"midi": 74, "beats": 1.0, "chord": "Am"},
			{"midi": 76, "beats": 1.5, "chord": "C"},
			{"midi": 77, "beats": 0.5, "chord": "C"},
			{"midi": 76, "beats": 1.0, "chord": "C"},
			{"midi": 74, "beats": 2.0, "chord": "G"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "Am"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 72, "beats": 2.0, "chord": "Am"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 69, "beats": 1.5, "chord": "Am"},
			{"midi": 68, "beats": 0.5, "chord": "E"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 71, "beats": 2.0, "chord": "E"},
		],
	},

	# ==================== LEVEL 4: SHOWPIECES & VIRTUOSO FUN ====================
	{
		"id": "celtic_meadow_jig",
		"title": "Swallowtail Meadow (Celtic Jig)",
		"culture": "Ireland & Scotland",
		"region": "europe_celtic",
		"level": 4,
		"bpm": 118,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "upbeat_bounce",
		"scale_tag": "Irish Dorian Dance",
		"recommended_inst": MusicTheory.INSTRUMENT_FLUTE,
		"story": "Spirited Celtic fiddle & flute dance tune full of bouncing Dorian leaps!",
		"notes": [
			{"midi": 62, "beats": 0.5, "chord": "Dm"},
			{"midi": 65, "beats": 0.5, "chord": "Dm"},
			{"midi": 69, "beats": 0.5, "chord": "Dm"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "Dm"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 69, "beats": 0.5, "chord": "Dm"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 74, "beats": 1.5, "chord": "Dm"},
			{"midi": 72, "beats": 0.5, "chord": "C"},
			{"midi": 71, "beats": 0.5, "chord": "G"},
			{"midi": 69, "beats": 0.5, "chord": "Dm"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "Dm"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 62, "beats": 2.0, "chord": "Dm"},
		],
	},
	{
		"id": "raga_bhairav_sunrise",
		"title": "Sunrise Over Jaipur (Raga Bhairav)",
		"culture": "India",
		"region": "india_mideast",
		"level": 4,
		"bpm": 92,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"prefer_flats": true,
		"groove": "ballad_pulse",
		"scale_tag": "Hindustani Raga Bhairav",
		"recommended_inst": MusicTheory.INSTRUMENT_VIOLIN,
		"story": "An expressive Hindustani dawn melody using Raga Bhairav's signature komal Re (Db) and komal Dha (Ab) intervals!",
		"notes": [
			{"midi": 60, "beats": 1.0, "chord": "C"},
			{"midi": 61, "beats": 1.0, "chord": "C"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.5, "chord": "C"},
			{"midi": 68, "beats": 0.5, "chord": "F"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 72, "beats": 2.0, "chord": "C"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 68, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 64, "beats": 0.5, "chord": "C"},
			{"midi": 61, "beats": 1.0, "chord": "C"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "blues_trumpet_shuffle",
		"title": "French Quarter Blues Shuffle",
		"culture": "USA / Jazz-Blues",
		"region": "jazz_pop",
		"level": 4,
		"bpm": 108,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"prefer_flats": true,
		"groove": "upbeat_bounce",
		"scale_tag": "C Blues Hexatonic (b5 Blue Note!)",
		"recommended_inst": MusicTheory.INSTRUMENT_TRUMPET,
		"story": "Funky 12-bar-style Blues hook packing the juicy F# Blue Note — irresistible on Trumpet, Guitar & Piano!",
		"notes": [
			{"midi": 60, "beats": 0.5, "chord": "C"},
			{"midi": 63, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 66, "beats": 0.5, "chord": "F"},
			{"midi": 67, "beats": 1.5, "chord": "C"},
			{"midi": 63, "beats": 0.5, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 66, "beats": 0.5, "chord": "F"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 70, "beats": 1.0, "chord": "G7"},
			{"midi": 72, "beats": 1.5, "chord": "C"},
			{"midi": 70, "beats": 0.5, "chord": "G7"},
			{"midi": 67, "beats": 0.5, "chord": "C"},
			{"midi": 66, "beats": 0.5, "chord": "F"},
			{"midi": 65, "beats": 0.5, "chord": "F"},
			{"midi": 63, "beats": 0.5, "chord": "C"},
			{"midi": 60, "beats": 2.0, "chord": "C"},
		],
	},
	{
		"id": "pachelbel_pop_canon",
		"title": "Pop Canon Crossover (2 Octaves)",
		"culture": "Baroque / Modern Pop",
		"region": "jazz_pop",
		"level": 4,
		"bpm": 92,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove": "pop_four",
		"scale_tag": "2-Octave C Major Pop Crossover",
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "The famous Canon progression behind dozens of modern pop songs — stretching cleanly across Bass & Treble octaves!",
		"notes": [
			{"midi": 72, "beats": 1.0, "chord": "C"},
			{"midi": 67, "beats": 1.0, "chord": "C"},
			{"midi": 71, "beats": 1.0, "chord": "G"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 69, "beats": 1.0, "chord": "Am"},
			{"midi": 64, "beats": 1.0, "chord": "Am"},
			{"midi": 67, "beats": 1.0, "chord": "Em"},
			{"midi": 64, "beats": 1.0, "chord": "Em"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 60, "beats": 1.0, "chord": "F"},
			{"midi": 64, "beats": 1.0, "chord": "C"},
			{"midi": 55, "beats": 1.0, "chord": "C"},
			{"midi": 65, "beats": 1.0, "chord": "F"},
			{"midi": 69, "beats": 1.0, "chord": "F"},
			{"midi": 67, "beats": 1.0, "chord": "G"},
			{"midi": 72, "beats": 2.0, "chord": "C"},
		],
	},
]


static func get_all_songs() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for imp in SheetMusicScanner.load_imported_songs():
		all.append(imp)
	for s in SONGS:
		all.append(s)
	return all


static func get_song(song_id: String) -> Dictionary:
	for s in get_all_songs():
		if str(s["id"]) == song_id:
			return s
	return SONGS[0]


static func filter_songs(level_filter: int = 0, region_filter: String = "all") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in get_all_songs():
		if level_filter > 0 and int(s["level"]) != level_filter:
			continue
		if region_filter != "all" and str(s["region"]) != region_filter:
			continue
		out.append(s)
	return out


# Builds a playable timed event array adapted cleanly into the active instrument's natural range!
# Preserves rests (midi = -1, is_rest = true), ties (tied_to_next), beats/dur, chords & 0-indexed bars.
static func build_playable_events(song_id: String, instrument_id: String) -> Array[Dictionary]:
	var song: Dictionary = get_song(song_id)
	var raw: Array = song.get("notes", [])
	var bpb: int = maxi(2, int(song.get("beats_per_bar", 4)))

	# Compute octave shift from pitched notes ONLY (skip rests so midi = -1 never biases range!)
	var shift: int = 0
	if instrument_id == MusicTheory.INSTRUMENT_CELLO:
		shift = -12
	elif instrument_id == MusicTheory.INSTRUMENT_DIZI:
		var lo: int = 999
		for raw_n in raw:
			var n_d: Dictionary = raw_n
			if bool(n_d.get("is_rest", false)) or int(n_d.get("midi", -1)) < 0:
				continue
			lo = mini(lo, int(n_d["midi"]))
		if lo < 69 and lo < 999:
			shift = 12
	elif instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		var hi: int = 0
		for raw_n in raw:
			var n_d: Dictionary = raw_n
			if bool(n_d.get("is_rest", false)) or int(n_d.get("midi", -1)) < 0:
				continue
			hi = maxi(hi, int(n_d["midi"]))
		if hi > 72:
			shift = -12

	var out: Array[Dictionary] = []
	var beat_cursor: float = 0.0
	for raw_n in raw:
		var n: Dictionary = raw_n
		var ev_beat: float = float(n["beat"]) if n.has("beat") else beat_cursor
		var dur: float = float(n.get("beats", n.get("dur", 1.0)))
		var is_rest: bool = bool(n.get("is_rest", false)) or (int(n.get("midi", -1)) < 0 and not n.has("midis"))
		var bar_idx: int = int(floor(maxf(0.0, ev_beat) / float(bpb)))
		var chord_str: String = str(n.get("chord", "C"))
		var tied: bool = bool(n.get("tied_to_next", false))

		if is_rest:
			out.append({
				"beat": ev_beat,
				"beats": dur,
				"dur": dur,
				"midi": -1,
				"is_rest": true,
				"tied_to_next": false,
				"chord": chord_str,
				"bar": bar_idx,
				"label": "Rest",
				"hit": false,
				"missed": false,
				"guide_played": false,
			})
		else:
			var m: int = clampi(int(n.get("midi", 60)) + shift, 36, 86)
			var item: Dictionary = {
				"beat": ev_beat,
				"beats": dur,
				"dur": dur,
				"midi": m,
				"is_rest": false,
				"tied_to_next": tied,
				"chord": chord_str,
				"bar": bar_idx,
				"label": MusicTheory.midi_to_full_name(m),
				"hit": false,
				"missed": false,
				"guide_played": false,
			}
			if n.has("midis"):
				var adapted_midis: Array[int] = []
				var raw_ms: Array = n["midis"]
				for rm in raw_ms:
					var mv: int = int(rm)
					if mv >= 0:
						adapted_midis.append(clampi(mv + shift, 36, 86))
				if not adapted_midis.is_empty():
					adapted_midis.sort()
					item["midis"] = adapted_midis
					item["midi"] = adapted_midis[adapted_midis.size() - 1]
					item["label"] = MusicTheory.midi_to_full_name(int(item["midi"]))
			out.append(item)
		beat_cursor = ev_beat + dur
	return out


# Builds Bass-Clef Left-Hand events for Two-Hand Piano Mode!
# Uses explicit "lh_notes" when authored (or imported via MusicXML/MIDI), or automatically
# synthesizes a musical Bass-Clef accompaniment (C2..G3) from bar-by-bar chord symbols so
# EVERY song in Mulingo works seamlessly in Two-Hand Piano Mode!
static func build_lh_events(song_id: String, instrument_id: String = MusicTheory.INSTRUMENT_PIANO) -> Array[Dictionary]:
	var song: Dictionary = get_song(song_id)
	var bpb: int = maxi(2, int(song.get("beats_per_bar", 4)))
	var raw_lh: Array = song.get("lh_notes", [])
	var out: Array[Dictionary] = []

	if not raw_lh.is_empty():
		var beat_cursor: float = 0.0
		for raw_n in raw_lh:
			var n: Dictionary = raw_n
			var ev_beat: float = float(n["beat"]) if n.has("beat") else beat_cursor
			var dur: float = float(n.get("beats", n.get("dur", 1.0)))
			var bar_idx: int = int(floor(maxf(0.0, ev_beat) / float(bpb)))
			var tied: bool = bool(n.get("tied_to_next", false))
			var is_rest: bool = bool(n.get("is_rest", false))

			var midis: Array[int] = []
			if not is_rest:
				if n.has("midis"):
					var raw_ms: Array = n["midis"]
					for rm in raw_ms:
						var mv: int = int(rm)
						if mv >= 0:
							midis.append(clampi(mv, 28, 62))
				if midis.is_empty():
					var sm: int = int(n.get("midi", -1))
					if sm >= 0:
						midis.append(clampi(sm, 28, 62))
				midis.sort()
				if midis.is_empty():
					is_rest = true

			var primary_midi: int = -1 if is_rest else midis[0]
			out.append({
				"beat": ev_beat,
				"beats": dur,
				"dur": dur,
				"midi": primary_midi,
				"midis": midis,
				"is_rest": is_rest,
				"tied_to_next": false if is_rest else tied,
				"bar": bar_idx,
				"label": "Rest" if is_rest else MusicTheory.midi_to_full_name(primary_midi),
				"hit": false,
				"missed": false,
				"guide_played": false,
			})
			beat_cursor = ev_beat + dur
		return out

	# Auto-synthesize warm Bass-Clef LH accompaniment (C2=36 .. G3=55) from chord progression!
	var rh_ev: Array[Dictionary] = build_playable_events(song_id, instrument_id)
	if rh_ev.is_empty():
		return out

	var max_end: float = 0.0
	for ev in rh_ev:
		max_end = maxf(max_end, float(ev["beat"]) + float(ev["dur"]))
	var total_bars: int = maxi(1, int(ceil(maxf(0.001, max_end - 0.001) / float(bpb))))

	for b in range(total_bars):
		var bar_start: float = float(b * bpb)
		var ch0: String = _chord_at_beat(rh_ev, bar_start)
		var v0: Dictionary = _bass_voicing_for_chord(ch0)
		var root0: int = int(v0["root"])
		var dyad0: Array[int] = v0["open_fifth"]
		var upper0: Array[int] = v0["upper_pair"]

		if bpb == 3:
			# Warm 3/4 waltz accompaniment: Bass root on beat 1, chord on beats 2 & 3!
			if b == total_bars - 1:
				_append_lh_ev(out, bar_start, 3.0, dyad0, b)
			else:
				_append_lh_ev(out, bar_start, 1.0, [root0] as Array[int], b)
				var ch1: String = _chord_at_beat(rh_ev, bar_start + 1.0)
				var v1: Dictionary = _bass_voicing_for_chord(ch1)
				_append_lh_ev(out, bar_start + 1.0, 1.0, v1["upper_pair"], b)
				var ch2: String = _chord_at_beat(rh_ev, bar_start + 2.0)
				var v2: Dictionary = _bass_voicing_for_chord(ch2)
				_append_lh_ev(out, bar_start + 2.0, 1.0, v2["upper_pair"], b)
		elif bpb == 2:
			_append_lh_ev(out, bar_start, 1.0, [root0] as Array[int], b)
			var ch_b1: String = _chord_at_beat(rh_ev, bar_start + 1.0)
			var v_b1: Dictionary = _bass_voicing_for_chord(ch_b1)
			_append_lh_ev(out, bar_start + 1.0, 1.0, v_b1["upper_pair"], b)
		else:
			# Warm 4/4 accompaniment: Bass root+5th on Beat 1 (half), chord/new bass on Beat 3 (half)!
			_append_lh_ev(out, bar_start, 2.0, dyad0, b)
			var beat3: float = bar_start + 2.0
			var ch_half: String = _chord_at_beat(rh_ev, beat3)
			if ch_half != ch0:
				var vh: Dictionary = _bass_voicing_for_chord(ch_half)
				_append_lh_ev(out, beat3, 2.0, vh["open_fifth"], b)
			else:
				_append_lh_ev(out, beat3, 2.0, upper0, b)
	return out


static func _append_lh_ev(out: Array[Dictionary], ev_beat: float, dur: float, midis_in: Array[int], bar_idx: int) -> void:
	var sorted: Array[int] = midis_in.duplicate()
	sorted.sort()
	var primary: int = sorted[0] if not sorted.is_empty() else 48
	out.append({
		"beat": ev_beat,
		"beats": dur,
		"dur": dur,
		"midi": primary,
		"midis": sorted,
		"is_rest": false,
		"tied_to_next": false,
		"bar": bar_idx,
		"label": MusicTheory.midi_to_full_name(primary),
		"hit": false,
		"missed": false,
		"guide_played": false,
	})


static func _chord_at_beat(events_list: Array[Dictionary], target_beat: float) -> String:
	var found: String = ""
	for ev in events_list:
		var eb: float = float(ev.get("beat", 0.0))
		var ch: String = str(ev.get("chord", ""))
		if eb <= target_beat + 0.05:
			if not ch.is_empty():
				found = ch
		else:
			break
	if found.is_empty():
		for ev2 in events_list:
			var ch2: String = str(ev2.get("chord", ""))
			if not ch2.is_empty():
				return ch2
		return "C"
	return found


# Produces comfortable Bass-Clef voicings strictly within C2 (36) .. G3 (55)
static func _bass_voicing_for_chord(chord_sym: String) -> Dictionary:
	var raw_m: Array[int] = MusicTheory.chord_symbol_to_midis(chord_sym, 2)
	var root: int = raw_m[0] if not raw_m.is_empty() else 48
	while root > 48:
		root -= 12
	while root < 36:
		root += 12

	var third_iv: int = 4
	if raw_m.size() >= 2:
		var diff: int = posmod(raw_m[1] - raw_m[0], 12)
		if diff == 3 or diff == 4 or diff == 5:
			third_iv = diff

	var fifth: int = clampi(root + 7, 36, 55)
	var third: int = clampi(root + third_iv, 36, 55)
	var open_fifth: Array[int] = [root, fifth]
	var upper_pair: Array[int] = [root, fifth]
	if third != fifth:
		upper_pair = [third, fifth]
	return {
		"root": root,
		"open_fifth": open_fifth,
		"upper_pair": upper_pair,
	}
