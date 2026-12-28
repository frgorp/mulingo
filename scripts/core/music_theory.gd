class_name MusicTheory
extends RefCounted

const INSTRUMENT_PIANO := "piano"
const INSTRUMENT_GUITAR := "guitar"
const INSTRUMENT_UKULELE := "ukulele"
const INSTRUMENT_VIOLIN := "violin"
const INSTRUMENT_CELLO := "cello"
const INSTRUMENT_VOICE := "voice"

const INSTRUMENT_ORDER := [
	INSTRUMENT_PIANO,
	INSTRUMENT_GUITAR,
	INSTRUMENT_UKULELE,
	INSTRUMENT_VIOLIN,
	INSTRUMENT_CELLO,
	INSTRUMENT_VOICE,
]

const INSTRUMENTS := {
	INSTRUMENT_PIANO: {
		"id": INSTRUMENT_PIANO,
		"name": "Piano",
		"tagline": "Keys, chord combos, scales & sight reading",
		"color": Color("#4E89AE"),
		"accent": Color("#356585"),
		"timbre": "piano",
		"category": "chord",
	},
	INSTRUMENT_GUITAR: {
		"id": INSTRUMENT_GUITAR,
		"name": "Guitar",
		"tagline": "Fretboard, chord combos, strumming & scales",
		"color": Color("#D97E4A"),
		"accent": Color("#AD5B2D"),
		"timbre": "guitar",
		"category": "chord",
	},
	INSTRUMENT_UKULELE: {
		"id": INSTRUMENT_UKULELE,
		"name": "Ukulele",
		"tagline": "4 strings, easy island chords, combos & scales",
		"color": Color("#4A9894"),
		"accent": Color("#33706D"),
		"timbre": "ukulele",
		"category": "chord",
	},
	INSTRUMENT_VIOLIN: {
		"id": INSTRUMENT_VIOLIN,
		"name": "Violin",
		"tagline": "Intonation tuner, finger tapes & metronome play-along",
		"color": Color("#C84B4B"),
		"accent": Color("#9A3232"),
		"timbre": "violin",
		"category": "bowed",
	},
	INSTRUMENT_CELLO: {
		"id": INSTRUMENT_CELLO,
		"name": "Cello",
		"tagline": "Deep strings, intonation coach & bass clef play-along",
		"color": Color("#6D5B8F"),
		"accent": Color("#4D3D6C"),
		"timbre": "cello",
		"category": "bowed",
	},
	INSTRUMENT_VOICE: {
		"id": INSTRUMENT_VOICE,
		"name": "Singing",
		"tagline": "Karaoke pitch coach, warm-ups & YouTube sing-along",
		"color": Color("#B85D7A"),
		"accent": Color("#8D3F58"),
		"timbre": "voice",
		"category": "voice",
	},
}

const NOTE_NAMES := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
const SOLFEGE_NAMES := ["Do", "Di", "Re", "Ri", "Mi", "Fa", "Fi", "Sol", "Si", "La", "Li", "Ti"]

# Warm watercolor storybook Boomwhacker note colors per pitch class (0 = C .. 11 = B)
const NOTE_COLORS := [
	Color("#C84B4B"), # C - Kiki Crimson
	Color("#D2654A"), # C#
	Color("#D97E4A"), # D - Bakery Apricot
	Color("#DF9446"), # D#
	Color("#E3A845"), # E - Sunlit Honey Gold
	Color("#5A9367"), # F - Meadow Sage
	Color("#4A9894"), # F# - Seafoam Teal
	Color("#4E89AE"), # G - Koriko Sky Blue
	Color("#5973A3"), # G#
	Color("#6D5B8F"), # A - Twilight Plum
	Color("#915C86"), # A#
	Color("#B85D7A"), # B - Dusty Rose
]

const PITCH_CLASS_TO_DIATONIC := [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
const PITCH_CLASS_IS_SHARP := [false, true, false, true, false, false, true, false, true, false, true, false]

const INTERVALS := {
	0: {"name": "Unison", "short": "P1", "kid_hint": "Same exact note!"},
	1: {"name": "Minor 2nd", "short": "m2", "kid_hint": "Tiny half-step (Jaws!)"},
	2: {"name": "Major 2nd", "short": "M2", "kid_hint": "One whole step (Happy Birthday)"},
	3: {"name": "Minor 3rd", "short": "m3", "kid_hint": "Cozy / mysterious skip"},
	4: {"name": "Major 3rd", "short": "M3", "kid_hint": "Bright happy skip (Oh When the Saints)"},
	5: {"name": "Perfect 4th", "short": "P4", "kid_hint": "Here Comes the Bride jump"},
	6: {"name": "Tritone", "short": "TT", "kid_hint": "Dramatic cartoon leap (The Simpsons!)"},
	7: {"name": "Perfect 5th", "short": "P5", "kid_hint": "Twinkle Twinkle / Star Wars leap!"},
	8: {"name": "Minor 6th", "short": "m6", "kid_hint": "Bittersweet soaring leap"},
	9: {"name": "Major 6th", "short": "M6", "kid_hint": "My Bonnie wide leap"},
	10: {"name": "Minor 7th", "short": "m7", "kid_hint": "Bold Star Trek / jazzy leap"},
	11: {"name": "Major 7th", "short": "M7", "kid_hint": "Dreamy wide leap just below the octave!"},
	12: {"name": "Octave", "short": "P8", "kid_hint": "Same note name, one floor up!"},
	14: {"name": "Major 9th", "short": "M9", "kid_hint": "One octave + one whole step!"},
	16: {"name": "Major 10th", "short": "M10", "kid_hint": "One octave + a bright Major 3rd!"},
	19: {"name": "Perfect 12th", "short": "P12", "kid_hint": "One octave + a Perfect 5th!"},
	24: {"name": "Double Octave", "short": "P15", "kid_hint": "Same note name, TWO full octaves apart!"},
}

const SCALES := {
	"major": {
		"name": "Major Scale",
		"semitones": [0, 2, 4, 5, 7, 9, 11, 12],
		"formula": "W – W – H – W – W – W – H",
		"mood": "Bright & Happy",
	},
	"minor": {
		"name": "Natural Minor Scale",
		"semitones": [0, 2, 3, 5, 7, 8, 10, 12],
		"formula": "W – H – W – W – H – W – W",
		"mood": "Dreamy & Moody",
	},
	"pentatonic": {
		"name": "Major Pentatonic",
		"semitones": [0, 2, 4, 7, 9, 12],
		"formula": "5 joyful notes",
		"mood": "Playful 5-Note Scale",
	},
}

const PIANO_CHORDS := {
	"C": {"name": "C Major", "symbol": "C", "quality": "major", "midis": [60, 64, 67], "hint": "C - E - G (all white keys!)"},
	"Dm": {"name": "D Minor", "symbol": "Dm", "quality": "minor", "midis": [62, 65, 69], "hint": "D - F - A (cozy minor triad)"},
	"Em": {"name": "E Minor", "symbol": "Em", "quality": "minor", "midis": [64, 67, 71], "hint": "E - G - B (all white keys!)"},
	"F": {"name": "F Major", "symbol": "F", "quality": "major", "midis": [65, 69, 72], "hint": "F - A - C (bright & strong)"},
	"G": {"name": "G Major", "symbol": "G", "quality": "major", "midis": [67, 71, 74], "hint": "G - B - D (wants to go home to C)"},
	"Am": {"name": "A Minor", "symbol": "Am", "quality": "minor", "midis": [69, 72, 76], "hint": "A - C - E (relative minor of C)"},
	"D": {"name": "D Major", "symbol": "D", "quality": "major", "midis": [62, 66, 69], "hint": "D - F# - A (one black key in the middle!)"},
	"E": {"name": "E Major", "symbol": "E", "quality": "major", "midis": [64, 68, 71], "hint": "E - G# - B (one black key in the middle!)"},
	"A": {"name": "A Major", "symbol": "A", "quality": "major", "midis": [69, 73, 76], "hint": "A - C# - E (bright pop chord)"},
	"G7": {"name": "G7 (Pop Dominant)", "symbol": "G7", "quality": "major", "midis": [67, 71, 74, 77], "hint": "G - B - D - F (classic pop pull back to C!)"},
	"Fmaj7": {"name": "F Major 7", "symbol": "Fmaj7", "quality": "major", "midis": [65, 69, 72, 76], "hint": "F - A - C - E (dreamy modern pop ballad chord!)"},
	"Am7": {"name": "A Minor 7", "symbol": "Am7", "quality": "minor", "midis": [69, 72, 76, 79], "hint": "A - C - E - G (all white keys — warm pop sound!)"},
	"Em7": {"name": "E Minor 7", "symbol": "Em7", "quality": "minor", "midis": [64, 67, 71, 74], "hint": "E - G - B - D (smooth modern pop minor 7th!)"},
	"Cadd9": {"name": "C add 9", "symbol": "Cadd9", "quality": "major", "midis": [60, 64, 67, 74], "hint": "C - E - G - D (sparkly acoustic pop color!)"},
	"Dsus4": {"name": "D sus 4", "symbol": "Dsus4", "quality": "major", "midis": [62, 67, 69], "hint": "D - G - A (floating suspense that resolves to D!)"},
	"G_inv": {"name": "G/B (Smooth Inversion)", "symbol": "G/B", "quality": "major", "midis": [59, 62, 67], "hint": "B - D - G! Just 1-finger move from C Major (C-E-G)!"},
	"F_inv": {"name": "F/C (Smooth Inversion)", "symbol": "F/C", "quality": "major", "midis": [60, 65, 69], "hint": "C - F - A! Keep your thumb on C for silky pop transitions!"},
}

# Standard guitar tuning: Low E2, A2, D3, G3, B3, High E4
const GUITAR_OPEN_MIDI := [40, 45, 50, 55, 59, 64]
const GUITAR_STRING_NAMES := ["E", "A", "D", "G", "B", "e"]

const GUITAR_CHORDS := {
	"Em": {
		"name": "E Minor", "symbol": "Em", "quality": "minor",
		"frets": [0, 2, 2, 0, 0, 0], "fingers": [0, 2, 3, 0, 0, 0],
		"hint": "Just 2 fingers on fret 2 — easiest beginner guitar chord!",
	},
	"C": {
		"name": "C Major", "symbol": "C", "quality": "major",
		"frets": [-1, 3, 2, 0, 1, 0], "fingers": [0, 3, 2, 0, 1, 0],
		"hint": "Diagonal staircase across frets 1, 2, and 3 (skip low E).",
	},
	"G": {
		"name": "G Major", "symbol": "G", "quality": "major",
		"frets": [3, 2, 0, 0, 0, 3], "fingers": [2, 1, 0, 0, 0, 3],
		"hint": "Big ringing 6-string chord with frets 3, 2, and high 3.",
	},
	"D": {
		"name": "D Major", "symbol": "D", "quality": "major",
		"frets": [-1, -1, 0, 2, 3, 2], "fingers": [0, 0, 0, 1, 3, 2],
		"hint": "Little triangle on the top 3 strings (strum top 4 strings).",
	},
	"Am": {
		"name": "A Minor", "symbol": "Am", "quality": "minor",
		"frets": [-1, 0, 2, 2, 1, 0], "fingers": [0, 0, 2, 3, 1, 0],
		"hint": "Warm minor shape on strings 2, 3, and 4 (skip low E).",
	},
	"E": {
		"name": "E Major", "symbol": "E", "quality": "major",
		"frets": [0, 2, 2, 1, 0, 0], "fingers": [0, 2, 3, 1, 0, 0],
		"hint": "Same as Em, just add your index finger on G string fret 1!",
	},
	"A": {
		"name": "A Major", "symbol": "A", "quality": "major",
		"frets": [-1, 0, 2, 2, 2, 0], "fingers": [0, 0, 1, 2, 3, 0],
		"hint": "Three fingers lined up together on fret 2.",
	},
	"Dm": {
		"name": "D Minor", "symbol": "Dm", "quality": "minor",
		"frets": [-1, -1, 0, 2, 3, 1], "fingers": [0, 0, 0, 2, 3, 1],
		"hint": "Strum the top 4 strings for a gentle minor sound.",
	},
	"F": {
		"name": "F Major (Easy)", "symbol": "F", "quality": "major",
		"frets": [-1, -1, 3, 2, 1, 1], "fingers": [0, 0, 3, 2, 1, 1],
		"hint": "Kid-friendly 4-string F shape — no full barre needed yet!",
	},
	"Fmaj7": {
		"name": "F Major 7 (Pop)", "symbol": "Fmaj7", "quality": "major",
		"frets": [-1, -1, 3, 2, 1, 0], "fingers": [0, 0, 3, 2, 1, 0],
		"hint": "Easier than F Major — leave the high e string open for a dreamy pop ring!",
	},
	"Cadd9": {
		"name": "C add 9 (Pop)", "symbol": "Cadd9", "quality": "major",
		"frets": [-1, 3, 2, 0, 3, 3], "fingers": [0, 2, 1, 0, 3, 4],
		"hint": "Move just your top 2 fingers down from G Major — the #1 acoustic pop trick!",
	},
	"Em7": {
		"name": "E Minor 7 (Pop)", "symbol": "Em7", "quality": "minor",
		"frets": [0, 2, 2, 0, 3, 3], "fingers": [0, 1, 2, 0, 3, 4],
		"hint": "Keep fingers 3 & 4 anchored on fret 3 — switches effortlessly with G & Cadd9!",
	},
	"Am7": {
		"name": "A Minor 7", "symbol": "Am7", "quality": "minor",
		"frets": [-1, 0, 2, 0, 1, 0], "fingers": [0, 0, 2, 0, 1, 0],
		"hint": "Just 2 fingers! Lift finger 3 off Am for a warm pop ballad vibe!",
	},
	"G7": {
		"name": "G7 (Pop Dominant)", "symbol": "G7", "quality": "major",
		"frets": [3, 2, 0, 0, 0, 1], "fingers": [3, 2, 0, 0, 0, 1],
		"hint": "Wide stretch from low G (3) to high F (1) — loves resolving to C!",
	},
	"Dsus4": {
		"name": "D sus 4 (Pop)", "symbol": "Dsus4", "quality": "major",
		"frets": [-1, -1, 0, 2, 3, 3], "fingers": [0, 0, 0, 1, 3, 4],
		"hint": "Add your pinky on high e fret 3 to D Major for instant pop sparkle!",
	},
}

# Standard re-entrant Ukulele tuning: G4, C4, E4, A4 ("My Dog Has Fleas!")
const UKULELE_OPEN_MIDI := [67, 60, 64, 69]
const UKULELE_STRING_NAMES := ["G", "C", "E", "A"]

const UKULELE_CHORDS := {
	"C": {
		"name": "C Major", "symbol": "C", "quality": "major",
		"frets": [0, 0, 0, 3], "fingers": [0, 0, 0, 3],
		"hint": "Just 1 finger on fret 3 of the A string — easiest ukulele chord!",
	},
	"Am": {
		"name": "A Minor", "symbol": "Am", "quality": "minor",
		"frets": [2, 0, 0, 0], "fingers": [2, 0, 0, 0],
		"hint": "Just 1 finger on fret 2 of the top G string!",
	},
	"F": {
		"name": "F Major", "symbol": "F", "quality": "major",
		"frets": [2, 0, 1, 0], "fingers": [2, 0, 1, 0],
		"hint": "Start with Am (G fret 2) and add finger 1 on E-string fret 1!",
	},
	"G": {
		"name": "G Major", "symbol": "G", "quality": "major",
		"frets": [0, 2, 3, 2], "fingers": [0, 1, 3, 2],
		"hint": "Cute triangle across C, E, and A strings (G string stays open)!",
	},
	"G7": {
		"name": "G7 Chord", "symbol": "G7", "quality": "major",
		"frets": [0, 2, 1, 2], "fingers": [0, 2, 1, 3],
		"hint": "Pointy reverse triangle — wants to jump right back to C!",
	},
	"Dm": {
		"name": "D Minor", "symbol": "Dm", "quality": "minor",
		"frets": [2, 2, 1, 0], "fingers": [2, 3, 1, 0],
		"hint": "Start from F and tuck finger 3 onto C-string fret 2!",
	},
	"Em": {
		"name": "E Minor", "symbol": "Em", "quality": "minor",
		"frets": [0, 4, 3, 2], "fingers": [0, 3, 2, 1],
		"hint": "Diagonal staircase stepping down frets 2, 3, and 4!",
	},
	"A": {
		"name": "A Major", "symbol": "A", "quality": "major",
		"frets": [2, 1, 0, 0], "fingers": [2, 1, 0, 0],
		"hint": "Two easy fingers on G fret 2 and C fret 1!",
	},
	"D": {
		"name": "D Major", "symbol": "D", "quality": "major",
		"frets": [2, 2, 2, 0], "fingers": [1, 2, 3, 0],
		"hint": "Three fingers lined up together on fret 2 (leave A string open)!",
	},
	"Am7": {
		"name": "A Minor 7 (All Open!)", "symbol": "Am7", "quality": "minor",
		"frets": [0, 0, 0, 0], "fingers": [0, 0, 0, 0],
		"hint": "Zero fingers! Strum all 4 open ukulele strings for an instant pop Am7!",
	},
	"Em7": {
		"name": "E Minor 7 (Easy Pop)", "symbol": "Em7", "quality": "minor",
		"frets": [0, 2, 0, 2], "fingers": [0, 1, 0, 2],
		"hint": "Just 2 fingers on fret 2 (C & A strings) — way easier than Em!",
	},
	"Fmaj7": {
		"name": "F Major 7 (Dreamy)", "symbol": "Fmaj7", "quality": "major",
		"frets": [2, 4, 1, 3], "fingers": [2, 4, 1, 3],
		"hint": "Lush, dreamy pop ballad chord!",
	},
	"Cadd9": {
		"name": "C add 9 (Sparkle)", "symbol": "Cadd9", "quality": "major",
		"frets": [0, 2, 0, 3], "fingers": [0, 1, 0, 3],
		"hint": "Start on C (A fret 3) and add finger 1 on C-string fret 2!",
	},
	"Dsus4": {
		"name": "D sus 4", "symbol": "Dsus4", "quality": "major",
		"frets": [2, 2, 3, 0], "fingers": [1, 2, 3, 0],
		"hint": "Bright floating acoustic pop suspense!",
	},
}

# Chord combinations / progressions for Piano & Guitar practice!
const CHORD_PROGRESSIONS := {
	"pop_classic": {
		"id": "pop_classic",
		"name": "Pop 4-Chord Classic (I – V – vi – IV)",
		"chords": ["C", "G", "Am", "F"],
		"tip_piano": "Watch how C and Am share C & E! Smooth small hand moves!",
		"tip_guitar": "Keep your index finger hovering near B-string fret 1 for C, Am, and F!",
		"tip_ukulele": "Am -> F only adds 1 finger! This 4-chord combo plays hundreds of songs!",
	},
	"campfire": {
		"id": "campfire",
		"name": "Campfire Folk Groove (G – D – Em – C)",
		"chords": ["G", "D", "Em", "C"],
		"tip_piano": "G and Em share G & B — move just one finger between them!",
		"tip_guitar": "Move cleanly from G -> D -> Em -> C; try keeping a steady strum!",
		"tip_ukulele": "End on easy 1-finger C Major — keep your strumming hand breezy!",
	},
	"two_chord_jam": {
		"id": "two_chord_jam",
		"name": "Easy Switch Jam (C – Am – F – C)",
		"chords": ["C", "Am", "F", "C"],
		"tip_piano": "All white keys! Great for building chord memory fast.",
		"tip_guitar": "Focus on smooth finger landings between C, Am, and F!",
		"tip_ukulele": "Super beginner-friendly! Only 1 or 2 fingers per chord!",
	},
	"minor_story": {
		"id": "minor_story",
		"name": "Cozy Minor Story (Am – Dm – Em – Am)",
		"chords": ["Am", "Dm", "Em", "Am"],
		"tip_piano": "Every chord here is a natural minor white-key triad!",
		"tip_guitar": "Notice how Am and Dm move your triangle one string thinner!",
		"tip_ukulele": "Keep finger 2 anchored on G-string fret 2 when moving Am -> Dm!",
	},
	"rock_power": {
		"id": "rock_power",
		"name": "Sunny Rock Combo (A – D – G – C)",
		"chords": ["A", "D", "G", "C"],
		"tip_piano": "Bright upbeat major chords!",
		"tip_guitar": "Classic strumming combo — keep your wrist relaxed!",
		"tip_ukulele": "Cheerful island rhythm — keep all 4 strings ringing bright!",
	},
}

# Iconic Pop Strumming & Piano Comping Grooves (8 eighth-note slots: 1, &, 2, &, 3, &, 4, &)
const POP_GROOVES := {
	"island_strum": {
		"id": "island_strum",
		"name": "Island Pop Strum (D – D U – U D U)",
		"slots": ["D", "", "D", "U", "", "U", "D", "U"],
		"piano_slots": ["B", "", "C", "C", "", "C", "B", "C"],
		"beat_hits": [0.0, 1.0, 1.5, 2.5, 3.0, 3.5],
		"tip": "The #1 acoustic pop strum! Keep your wrist swinging down-up steadily and skip beat 3!",
	},
	"pop_four": {
		"id": "pop_four",
		"name": "Modern Pop Pulse (1 – 2 – 3 – 4 &)",
		"slots": ["D", "", "D", "", "D", "", "D", "U"],
		"piano_slots": ["B", "", "C", "", "B", "", "C", "C"],
		"beat_hits": [0.0, 1.0, 2.0, 3.0, 3.5],
		"tip": "Strong quarter-note pop pulse with an upbeat lift right on '4-and'!",
	},
	"ballad_pulse": {
		"id": "ballad_pulse",
		"name": "Pop Ballad Groove (1 – 2 – 3 – 4)",
		"slots": ["D", "", "D", "", "D", "", "D", ""],
		"piano_slots": ["B", "", "C", "", "C", "", "C", ""],
		"beat_hits": [0.0, 1.0, 2.0, 3.0],
		"tip": "Warm, steady pop ballad chords — let each chord ring smoothly!",
	},
	"upbeat_bounce": {
		"id": "upbeat_bounce",
		"name": "Upbeat Pop Bounce (1 – 2 & 3 – 4 &)",
		"slots": ["D", "", "D", "U", "D", "", "D", "U"],
		"piano_slots": ["B", "", "C", "C", "B", "", "C", "C"],
		"beat_hits": [0.0, 1.0, 1.5, 2.0, 3.0, 3.5],
		"tip": "Energetic synth-pop & rock groove — emphasize beats 2 and 4!",
	},
}

const POP_KEYS := [
	{"name": "C", "semis": 0, "label": "Key of C (Original Easy)"},
	{"name": "D", "semis": 2, "label": "Key of D (+2 / Capo 2)"},
	{"name": "Eb", "semis": 3, "label": "Key of Eb (+3 / Capo 3)"},
	{"name": "F", "semis": 5, "label": "Key of F (+5 / Capo 5)"},
	{"name": "G", "semis": 7, "label": "Key of G (Guitar Favorite)"},
	{"name": "A", "semis": 9, "label": "Key of A (+2 from G)"},
	{"name": "Bb", "semis": 10, "label": "Key of Bb (Capo 3 w/ G)"},
]


static func transpose_chord_symbol(symbol: String, semitones: int) -> String:
	if symbol.is_empty():
		return ""
	var flat_names := ["C", "Db", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
	var root_len := 1
	if symbol.length() >= 2 and (symbol[1] == "#" or symbol[1] == "b"):
		root_len = 2
	var root_str := symbol.substr(0, root_len)
	var suffix := symbol.substr(root_len)
	var pc := -1
	var map := {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
	if map.has(root_str):
		pc = int(map[root_str])
	if pc < 0:
		return symbol
	var new_pc := posmod(pc + semitones, 12)
	return str(flat_names[new_pc]) + suffix


# Suggests the easiest Capo fret for Guitar/Ukulele to play a target key using C or G shapes!
static func capo_suggestion(target_semitones_from_c: int, instrument_id: String = INSTRUMENT_GUITAR) -> Dictionary:
	var t := posmod(target_semitones_from_c, 12)
	if t == 0:
		return {"capo": 0, "shape_key": "C", "shape_offset": 0, "text": "No Capo needed — play easy Key of C shapes!"}
	if instrument_id == INSTRUMENT_GUITAR:
		# Prefer G shapes (root = 7) if capo is 0..5, else C shapes
		var capo_from_g := posmod(t - 7, 12)
		if capo_from_g <= 5:
			if capo_from_g == 0:
				return {"capo": 0, "shape_key": "G", "shape_offset": 7, "text": "No Capo needed — play Guitar-friendly Key of G shapes!"}
			return {
				"capo": capo_from_g,
				"shape_key": "G",
				"shape_offset": 7,
				"text": "Capo Fret %d -> play easy Key of G shapes (G, D, Em, C)!" % capo_from_g,
			}
	return {
		"capo": t,
		"shape_key": "C",
		"shape_offset": 0,
		"text": "Capo Fret %d -> play easy Key of C shapes (C, G, Am, F)!" % t,
	}


# Builds playable MIDI notes for ANY transposed chord symbol (for backing band / piano)
static func chord_symbol_to_midis(symbol: String, base_octave: int = 4) -> Array[int]:
	if PIANO_CHORDS.has(symbol):
		var out: Array[int] = []
		for m in PIANO_CHORDS[symbol]["midis"]:
			out.append(int(m))
		return out
	var root_len := 1
	if symbol.length() >= 2 and (symbol[1] == "#" or symbol[1] == "b"):
		root_len = 2
	var root_str := symbol.substr(0, root_len)
	var suffix := symbol.substr(root_len)
	var map := {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
	var pc := int(map.get(root_str, 0))
	var root := (base_octave + 1) * 12 + pc
	if suffix.begins_with("m7"):
		return [root, root + 3, root + 7, root + 10]
	if suffix.begins_with("maj7"):
		return [root, root + 4, root + 7, root + 11]
	if suffix.begins_with("m"):
		return [root, root + 3, root + 7]
	if suffix.begins_with("7"):
		return [root, root + 4, root + 7, root + 10]
	if suffix.begins_with("sus4"):
		return [root, root + 5, root + 7]
	if suffix.begins_with("add9"):
		return [root, root + 4, root + 7, root + 14]
	return [root, root + 4, root + 7]


# Bowed string standard tunings
const BOWED_TUNINGS := {
	INSTRUMENT_VIOLIN: {
		"open_midis": [55, 62, 69, 76], # G3, D4, A4, E5
		"string_names": ["G", "D", "A", "E"],
		"clef": "treble",
		"label": "Violin (G3 – D4 – A4 – E5)",
		# Standard Suzuki first-position finger tapes in semitones above open string:
		# Finger 1 = +2, High 2 = +4 (Low 2 = +3), Finger 3 = +5, Finger 4 = +7
		"tapes": [2, 4, 5, 7],
	},
	INSTRUMENT_CELLO: {
		"open_midis": [36, 43, 50, 57], # C2, G2, D3, A3
		"string_names": ["C", "G", "D", "A"],
		"clef": "bass",
		"label": "Cello (C2 – G2 – D3 – A3)",
		# First-position cello tapes: Finger 1 = +2, Finger 2 = +3, Finger 3 = +4, Finger 4 = +5
		"tapes": [2, 3, 4, 5],
	},
}

const VOCAL_RANGES := {
	"kids": {
		"id": "kids",
		"name": "Kids / Soprano",
		"label": "C4 – C5",
		"min_midi": 60,
		"max_midi": 72,
		"home_midi": 60,
	},
	"alto": {
		"id": "alto",
		"name": "Mid / Alto",
		"label": "G3 – G4",
		"min_midi": 55,
		"max_midi": 67,
		"home_midi": 55,
	},
	"low": {
		"id": "low",
		"name": "Low / Tenor-Bass",
		"label": "C3 – C4",
		"min_midi": 48,
		"max_midi": 60,
		"home_midi": 48,
	},
}

# Built-in kid-friendly Karaoke songs (offsets relative to vocal range home_midi so every voice sings comfortably!)
const KARAOKE_SONGS := [
	{
		"id": "twinkle",
		"title": "Twinkle, Twinkle, Little Star",
		"artist": "Traditional",
		"bpm": 96,
		"notes": [
			{"semi": 0, "beats": 1.0, "lyric": "Twin-"},
			{"semi": 0, "beats": 1.0, "lyric": "kle"},
			{"semi": 7, "beats": 1.0, "lyric": "twin-"},
			{"semi": 7, "beats": 1.0, "lyric": "kle"},
			{"semi": 9, "beats": 1.0, "lyric": "lit-"},
			{"semi": 9, "beats": 1.0, "lyric": "tle"},
			{"semi": 7, "beats": 2.0, "lyric": "star,"},
			{"semi": 5, "beats": 1.0, "lyric": "how"},
			{"semi": 5, "beats": 1.0, "lyric": "I"},
			{"semi": 4, "beats": 1.0, "lyric": "won-"},
			{"semi": 4, "beats": 1.0, "lyric": "der"},
			{"semi": 2, "beats": 1.0, "lyric": "what"},
			{"semi": 2, "beats": 1.0, "lyric": "you"},
			{"semi": 0, "beats": 2.0, "lyric": "are!"},
		],
	},
	{
		"id": "ode_to_joy",
		"title": "Ode to Joy (Sing-Along)",
		"artist": "Beethoven",
		"bpm": 100,
		"notes": [
			{"semi": 4, "beats": 1.0, "lyric": "Joy-"},
			{"semi": 4, "beats": 1.0, "lyric": "ful,"},
			{"semi": 5, "beats": 1.0, "lyric": "joy-"},
			{"semi": 7, "beats": 1.0, "lyric": "ful"},
			{"semi": 7, "beats": 1.0, "lyric": "we"},
			{"semi": 5, "beats": 1.0, "lyric": "sing"},
			{"semi": 4, "beats": 1.0, "lyric": "to-"},
			{"semi": 2, "beats": 1.0, "lyric": "day,"},
			{"semi": 0, "beats": 1.0, "lyric": "mu-"},
			{"semi": 0, "beats": 1.0, "lyric": "sic"},
			{"semi": 2, "beats": 1.0, "lyric": "lights"},
			{"semi": 4, "beats": 1.0, "lyric": "our"},
			{"semi": 4, "beats": 1.5, "lyric": "hap-"},
			{"semi": 2, "beats": 0.5, "lyric": "py"},
			{"semi": 2, "beats": 2.0, "lyric": "way!"},
		],
	},
	{
		"id": "row_boat",
		"title": "Row, Row, Row Your Boat",
		"artist": "Traditional",
		"bpm": 92,
		"notes": [
			{"semi": 0, "beats": 1.5, "lyric": "Row,"},
			{"semi": 0, "beats": 1.5, "lyric": "row,"},
			{"semi": 0, "beats": 1.0, "lyric": "row"},
			{"semi": 2, "beats": 0.5, "lyric": "your"},
			{"semi": 4, "beats": 1.5, "lyric": "boat,"},
			{"semi": 4, "beats": 1.0, "lyric": "gent-"},
			{"semi": 2, "beats": 0.5, "lyric": "ly"},
			{"semi": 4, "beats": 1.0, "lyric": "down"},
			{"semi": 5, "beats": 0.5, "lyric": "the"},
			{"semi": 7, "beats": 2.0, "lyric": "stream!"},
		],
	},
	{
		"id": "happy_birthday",
		"title": "Happy Birthday Warm-Up",
		"artist": "Traditional",
		"bpm": 90,
		"notes": [
			{"semi": 0, "beats": 0.75, "lyric": "Hap-"},
			{"semi": 0, "beats": 0.75, "lyric": "py"},
			{"semi": 2, "beats": 1.5, "lyric": "birth-"},
			{"semi": 0, "beats": 1.5, "lyric": "day"},
			{"semi": 5, "beats": 1.5, "lyric": "to"},
			{"semi": 4, "beats": 2.5, "lyric": "you!"},
			{"semi": 0, "beats": 0.75, "lyric": "Hap-"},
			{"semi": 0, "beats": 0.75, "lyric": "py"},
			{"semi": 2, "beats": 1.5, "lyric": "birth-"},
			{"semi": 0, "beats": 1.5, "lyric": "day"},
			{"semi": 7, "beats": 1.5, "lyric": "to"},
			{"semi": 5, "beats": 2.5, "lyric": "you!"},
		],
	},
]


static func midi_to_freq(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func freq_to_midi_float(freq: float) -> float:
	if freq <= 0.0:
		return -1.0
	return 69.0 + 12.0 * (log(freq / 440.0) / log(2.0))


static func midi_to_note_name(midi: int) -> String:
	var pc := posmod(midi, 12)
	return NOTE_NAMES[pc]


static func midi_to_full_name(midi: int) -> String:
	var pc := posmod(midi, 12)
	var octave := int(floor(float(midi) / 12.0)) - 1
	return "%s%d" % [NOTE_NAMES[pc], octave]


static func midi_to_solfege(midi: int) -> String:
	return SOLFEGE_NAMES[posmod(midi, 12)]


static func midi_to_color(midi: int) -> Color:
	return NOTE_COLORS[posmod(midi, 12)]


static func is_black_key(midi: int) -> bool:
	return PITCH_CLASS_IS_SHARP[posmod(midi, 12)]


static func freq_to_note_info(freq: float) -> Dictionary:
	if freq <= 0.0:
		return {
			"valid": false,
			"frequency": 0.0,
			"midi_float": -1.0,
			"midi_nearest": -1,
			"note_name": "",
			"full_name": "",
			"solfege": "",
			"cents": 0.0,
		}
	var midi_f := freq_to_midi_float(freq)
	var nearest := int(round(midi_f))
	var cents := (midi_f - float(nearest)) * 100.0
	return {
		"valid": true,
		"frequency": freq,
		"midi_float": midi_f,
		"midi_nearest": nearest,
		"note_name": midi_to_note_name(nearest),
		"full_name": midi_to_full_name(nearest),
		"solfege": midi_to_solfege(nearest),
		"cents": cents,
	}


static func midi_to_staff_step(midi: int, clef: String = "treble") -> Dictionary:
	var pc := posmod(midi, 12)
	var octave := int(floor(float(midi) / 12.0)) - 1
	var diatonic_index: int = octave * 7 + int(PITCH_CLASS_TO_DIATONIC[pc])
	var bottom_line_index := 4 * 7 + 2 # E4 for treble
	if clef == "bass":
		bottom_line_index = 2 * 7 + 4 # G2 for bass
	return {
		"step": diatonic_index - bottom_line_index,
		"accidental": "#" if PITCH_CLASS_IS_SHARP[pc] else "",
	}


static func guitar_midi_at(string_idx: int, fret: int) -> int:
	if string_idx < 0 or string_idx >= GUITAR_OPEN_MIDI.size() or fret < 0:
		return -1
	return int(GUITAR_OPEN_MIDI[string_idx]) + fret


static func guitar_chord_midis(chord_symbol: String) -> Array[int]:
	var result: Array[int] = []
	if not GUITAR_CHORDS.has(chord_symbol):
		return result
	var frets: Array = GUITAR_CHORDS[chord_symbol]["frets"]
	for i in range(frets.size()):
		var f: int = int(frets[i])
		if f >= 0:
			result.append(int(GUITAR_OPEN_MIDI[i]) + f)
	return result


static func ukulele_midi_at(string_idx: int, fret: int) -> int:
	if string_idx < 0 or string_idx >= UKULELE_OPEN_MIDI.size() or fret < 0:
		return -1
	return int(UKULELE_OPEN_MIDI[string_idx]) + fret


static func ukulele_chord_midis(chord_symbol: String) -> Array[int]:
	var result: Array[int] = []
	if not UKULELE_CHORDS.has(chord_symbol):
		return result
	var frets: Array = UKULELE_CHORDS[chord_symbol]["frets"]
	for i in range(frets.size()):
		var f: int = int(frets[i])
		if f >= 0:
			result.append(int(UKULELE_OPEN_MIDI[i]) + f)
	return result


# Maps a MIDI note onto Violin or Cello string + finger instruction (1st through 3rd/4th position!)
static func bowed_finger_position(instrument_id: String, midi: int) -> Dictionary:
	var tuning: Dictionary = BOWED_TUNINGS.get(instrument_id, BOWED_TUNINGS[INSTRUMENT_VIOLIN])
	var opens: Array = tuning["open_midis"]
	var names: Array = tuning["string_names"]

	var chosen_s := 0
	for s in range(opens.size()):
		if midi >= int(opens[s]):
			chosen_s = s
	var offset: int = clampi(midi - int(opens[chosen_s]), 0, 12)

	var finger := 0
	var label := "Open %s string" % names[chosen_s]
	if instrument_id == INSTRUMENT_CELLO:
		match offset:
			0: finger = 0; label = "Open %s" % names[chosen_s]
			1: finger = 1; label = "Low 1st finger (%s)" % names[chosen_s]
			2: finger = 1; label = "1st finger (%s)" % names[chosen_s]
			3: finger = 2; label = "2nd finger (%s)" % names[chosen_s]
			4: finger = 3; label = "3rd finger (%s)" % names[chosen_s]
			5: finger = 4; label = "4th finger (%s)" % names[chosen_s]
			6: finger = 1; label = "3rd pos 1st finger (%s)" % names[chosen_s]
			7: finger = 1; label = "4th pos 1st finger (%s)" % names[chosen_s]
			8: finger = 2; label = "4th pos 2nd finger (%s)" % names[chosen_s]
			9: finger = 3; label = "4th pos 3rd finger (%s)" % names[chosen_s]
			10: finger = 4; label = "4th pos 4th finger (%s)" % names[chosen_s]
			_: finger = 3; label = "High pos (%s)" % names[chosen_s]
	else:
		match offset:
			0: finger = 0; label = "Open %s" % names[chosen_s]
			1: finger = 1; label = "Low 1st finger (%s)" % names[chosen_s]
			2: finger = 1; label = "1st finger (%s)" % names[chosen_s]
			3: finger = 2; label = "Low 2nd finger (%s)" % names[chosen_s]
			4: finger = 2; label = "High 2nd finger (%s)" % names[chosen_s]
			5: finger = 3; label = "3rd finger (%s)" % names[chosen_s]
			6: finger = 3; label = "High 3rd finger (%s)" % names[chosen_s]
			7: finger = 4; label = "4th finger (%s)" % names[chosen_s]
			8: finger = 2; label = "3rd pos 2nd finger (%s)" % names[chosen_s]
			9: finger = 3; label = "3rd pos 3rd finger (%s)" % names[chosen_s]
			10: finger = 3; label = "3rd pos high 3rd (%s)" % names[chosen_s]
			11: finger = 4; label = "3rd pos 4th finger (%s)" % names[chosen_s]
			_: finger = 4; label = "High pos 4th (%s)" % names[chosen_s]

	return {
		"string_idx": chosen_s,
		"string_name": str(names[chosen_s]),
		"semitone_offset": offset,
		"finger": finger,
		"label": label,
	}


static func get_scale_midis(
	root_midi: int,
	scale_id: String = "major",
	include_descending: bool = false,
	octaves: int = 1
) -> Array[int]:
	var result: Array[int] = []
	var sc: Dictionary = SCALES.get(scale_id, SCALES["major"])
	var semis: Array = sc["semitones"]
	var oct_count := clampi(octaves, 1, 3)
	for oct in range(oct_count):
		var start_idx := 0 if oct == 0 else 1
		for i in range(start_idx, semis.size()):
			result.append(root_midi + oct * 12 + int(semis[i]))
	if include_descending:
		for i in range(result.size() - 2, -1, -1):
			result.append(result[i])
	return result


static func get_vocal_range(range_id: String) -> Dictionary:
	return VOCAL_RANGES.get(range_id, VOCAL_RANGES["kids"])


static func interval_name(semitones: int) -> String:
	var abs_s: int = absi(semitones)
	if INTERVALS.has(abs_s):
		return INTERVALS[abs_s]["name"]
	return "%d semitones" % abs_s


static func pitch_matches_target(detected_midi_float: float, target_midi: int, tolerance_cents: float = 45.0, allow_octave_equiv: bool = false) -> bool:
	if detected_midi_float < 0.0:
		return false
	var diff_cents: float = absf(detected_midi_float - float(target_midi)) * 100.0
	if diff_cents <= tolerance_cents:
		return true
	if allow_octave_equiv:
		var pc_diff: float = absf(fposmod(detected_midi_float - float(target_midi) + 6.0, 12.0) - 6.0)
		if pc_diff * 100.0 <= tolerance_cents:
			return true
	return false


static func signed_cents_error(detected_midi_float: float, target_midi: int) -> float:
	if detected_midi_float < 0.0:
		return 0.0
	return (detected_midi_float - float(target_midi)) * 100.0


# Teacher-style intonation advice tailored to Violin, Cello, or Singing!
static func get_intonation_tip(instrument_id: String, cents_err: float, tolerance: float = 20.0) -> Dictionary:
	if absf(cents_err) <= tolerance:
		return {
			"status": "in_tune",
			"color": UITheme.GREEN,
			"headline": "IN TUNE! (%+dc)" % int(round(cents_err)),
			"tip": "Lovely clear pitch! Hold it steady!",
		}
	var is_sharp := cents_err > 0.0
	if instrument_id == INSTRUMENT_VIOLIN or instrument_id == INSTRUMENT_CELLO:
		if is_sharp:
			return {
				"status": "sharp",
				"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
				"headline": "A bit SHARP (%+dc)" % int(round(cents_err)),
				"tip": "Teacher tip: Slide your finger slightly back toward the scroll/nut.",
			}
		return {
			"status": "flat",
			"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
			"headline": "A bit FLAT (%+dc)" % int(round(cents_err)),
			"tip": "Teacher tip: Roll your finger slightly forward toward the bridge.",
		}
	# Singing / general advice
	if is_sharp:
		return {
			"status": "sharp",
			"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
			"headline": "Slightly HIGH / Sharp (%+dc)" % int(round(cents_err)),
			"tip": "Relax your throat and aim slightly lower into the green zone.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "Slightly LOW / Flat (%+dc)" % int(round(cents_err)),
		"tip": "Take a nice breath, lift your eyebrows, and aim a touch higher!",
	}


# Builds a timed karaoke chart (seconds + absolute MIDI) from one of KARAOKE_SONGS
static func build_karaoke_chart(song_dict: Dictionary, vocal_range_id: String = "kids") -> Dictionary:
	var vr := get_vocal_range(vocal_range_id)
	var home: int = int(vr["home_midi"])
	var bpm: float = float(song_dict.get("bpm", 96.0))
	var sec_per_beat := 60.0 / maxf(40.0, bpm)
	var events: Array[Dictionary] = []
	var t := 1.0 # 1 second lead-in
	for item in song_dict.get("notes", []):
		var dur := float(item.get("beats", 1.0)) * sec_per_beat
		var midi := home + int(item.get("semi", 0))
		events.append({
			"start": t,
			"duration": dur,
			"midi": midi,
			"lyric": str(item.get("lyric", "La")),
		})
		t += dur
	return {
		"id": str(song_dict.get("id", "custom")),
		"title": str(song_dict.get("title", "Song")),
		"artist": str(song_dict.get("artist", "")),
		"bpm": bpm,
		"total_duration": t + 0.8,
		"events": events,
	}
