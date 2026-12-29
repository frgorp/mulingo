class_name MusicTheory
extends RefCounted

const INSTRUMENT_PIANO := "piano"
const INSTRUMENT_GUITAR := "guitar"
const INSTRUMENT_UKULELE := "ukulele"
const INSTRUMENT_VIOLIN := "violin"
const INSTRUMENT_CELLO := "cello"
const INSTRUMENT_FLUTE := "flute"
const INSTRUMENT_DIZI := "dizi"
const INSTRUMENT_TRUMPET := "trumpet"
const INSTRUMENT_VOICE := "voice"

# 3-tier instrument notation policy:
# - Set-pitch instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet): normal sheet music notation ONLY (no pitch bar).
# - Variable-pitch fretless strings (Violin, Cello): normal sheet music notation + a sleek thin pitch bar.
# - Singing (Voice): pitch bar ONLY (while still clearly displaying the target & heard note name).
const NOTATION_STAFF_ONLY := "staff"
const NOTATION_STAFF_AND_THIN_PITCH := "staff_pitch"
const NOTATION_PITCH_BAR_ONLY := "pitch_only"


static func get_instrument_order() -> Array[String]:
	return InstrumentRegistry.get_all_ids()


static func get_instrument_info(instrument_id: String) -> Dictionary:
	return InstrumentRegistry.get_module(instrument_id).get_metadata()


static func get_notation_mode(instrument_id: String) -> String:
	return InstrumentRegistry.get_module(instrument_id).get_notation_mode()


static func uses_staff_notation(instrument_id: String) -> bool:
	return get_notation_mode(instrument_id) != NOTATION_PITCH_BAR_ONLY


static func uses_pitch_bar(instrument_id: String) -> bool:
	return get_notation_mode(instrument_id) != NOTATION_STAFF_ONLY


static func uses_thin_pitch_bar(instrument_id: String) -> bool:
	return get_notation_mode(instrument_id) == NOTATION_STAFF_AND_THIN_PITCH

const INSTRUMENT_ORDER := [
	INSTRUMENT_PIANO,
	INSTRUMENT_GUITAR,
	INSTRUMENT_UKULELE,
	INSTRUMENT_VIOLIN,
	INSTRUMENT_CELLO,
	INSTRUMENT_FLUTE,
	INSTRUMENT_DIZI,
	INSTRUMENT_TRUMPET,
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
	INSTRUMENT_FLUTE: {
		"id": INSTRUMENT_FLUTE,
		"name": "Flute",
		"tagline": "Silver keys, breath pitch coach & Celtic / world melodies",
		"color": Color("#5B8FA8"),
		"accent": Color("#3C6C84"),
		"timbre": "flute",
		"category": "wind",
	},
	INSTRUMENT_DIZI: {
		"id": INSTRUMENT_DIZI,
		"name": "Dizi",
		"tagline": "Chinese bamboo flute (6 holes), dimo tone & pentatonic music",
		"color": Color("#C28A3A"),
		"accent": Color("#8F6220"),
		"timbre": "dizi",
		"category": "wind",
	},
	INSTRUMENT_TRUMPET: {
		"id": INSTRUMENT_TRUMPET,
		"name": "Trumpet",
		"tagline": "3 brass valves, lip partials, pop hooks & blues scales",
		"color": Color("#D4952A"),
		"accent": Color("#9E6B15"),
		"timbre": "trumpet",
		"category": "brass",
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
const DIATONIC_LETTERS := ["C", "D", "E", "F", "G", "A", "B"]
const DIATONIC_NATURAL_PC := [0, 2, 4, 5, 7, 9, 11]
const PITCH_CLASS_TO_DIATONIC_FLAT := [0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6]

# Classical key signature metadata (clean letter-based accidentals + relative minor aliases)
const KEY_SIGNATURES := {
	"C": {"id": "C", "type": "none", "count": 0, "fifths": 0, "letters": [], "accidentals": {}, "prefer_flats": false, "label": "C Major (0)"},
	"G": {"id": "G", "type": "sharp", "count": 1, "fifths": 1, "letters": ["F"], "accidentals": {"F": 1}, "prefer_flats": false, "label": "G Major (1♯)"},
	"D": {"id": "D", "type": "sharp", "count": 2, "fifths": 2, "letters": ["F", "C"], "accidentals": {"F": 1, "C": 1}, "prefer_flats": false, "label": "D Major (2♯)"},
	"A": {"id": "A", "type": "sharp", "count": 3, "fifths": 3, "letters": ["F", "C", "G"], "accidentals": {"F": 1, "C": 1, "G": 1}, "prefer_flats": false, "label": "A Major (3♯)"},
	"E": {"id": "E", "type": "sharp", "count": 4, "fifths": 4, "letters": ["F", "C", "G", "D"], "accidentals": {"F": 1, "C": 1, "G": 1, "D": 1}, "prefer_flats": false, "label": "E Major (4♯)"},
	"B": {"id": "B", "type": "sharp", "count": 5, "fifths": 5, "letters": ["F", "C", "G", "D", "A"], "accidentals": {"F": 1, "C": 1, "G": 1, "D": 1, "A": 1}, "prefer_flats": false, "label": "B Major (5♯)"},
	"F": {"id": "F", "type": "flat", "count": 1, "fifths": -1, "letters": ["B"], "accidentals": {"B": -1}, "prefer_flats": true, "label": "F Major (1♭)"},
	"Bb": {"id": "Bb", "type": "flat", "count": 2, "fifths": -2, "letters": ["B", "E"], "accidentals": {"B": -1, "E": -1}, "prefer_flats": true, "label": "Bb Major (2♭)"},
	"Eb": {"id": "Eb", "type": "flat", "count": 3, "fifths": -3, "letters": ["B", "E", "A"], "accidentals": {"B": -1, "E": -1, "A": -1}, "prefer_flats": true, "label": "Eb Major (3♭)"},
	"Ab": {"id": "Ab", "type": "flat", "count": 4, "fifths": -4, "letters": ["B", "E", "A", "D"], "accidentals": {"B": -1, "E": -1, "A": -1, "D": -1}, "prefer_flats": true, "label": "Ab Major (4♭)"},
	"Db": {"id": "Db", "type": "flat", "count": 5, "fifths": -5, "letters": ["B", "E", "A", "D", "G"], "accidentals": {"B": -1, "E": -1, "A": -1, "D": -1, "G": -1}, "prefer_flats": true, "label": "Db Major (5♭)"},
	# Relative minor aliases
	"Am": {"id": "Am", "type": "none", "count": 0, "fifths": 0, "letters": [], "accidentals": {}, "prefer_flats": false, "label": "A Minor (0)"},
	"Em": {"id": "Em", "type": "sharp", "count": 1, "fifths": 1, "letters": ["F"], "accidentals": {"F": 1}, "prefer_flats": false, "label": "E Minor (1♯)"},
	"Bm": {"id": "Bm", "type": "sharp", "count": 2, "fifths": 2, "letters": ["F", "C"], "accidentals": {"F": 1, "C": 1}, "prefer_flats": false, "label": "B Minor (2♯)"},
	"F#m": {"id": "F#m", "type": "sharp", "count": 3, "fifths": 3, "letters": ["F", "C", "G"], "accidentals": {"F": 1, "C": 1, "G": 1}, "prefer_flats": false, "label": "F# Minor (3♯)"},
	"C#m": {"id": "C#m", "type": "sharp", "count": 4, "fifths": 4, "letters": ["F", "C", "G", "D"], "accidentals": {"F": 1, "C": 1, "G": 1, "D": 1}, "prefer_flats": false, "label": "C# Minor (4♯)"},
	"Dm": {"id": "Dm", "type": "flat", "count": 1, "fifths": -1, "letters": ["B"], "accidentals": {"B": -1}, "prefer_flats": true, "label": "D Minor (1♭)"},
	"Gm": {"id": "Gm", "type": "flat", "count": 2, "fifths": -2, "letters": ["B", "E"], "accidentals": {"B": -1, "E": -1}, "prefer_flats": true, "label": "G Minor (2♭)"},
	"Cm": {"id": "Cm", "type": "flat", "count": 3, "fifths": -3, "letters": ["B", "E", "A"], "accidentals": {"B": -1, "E": -1, "A": -1}, "prefer_flats": true, "label": "C Minor (3♭)"},
	"Fm": {"id": "Fm", "type": "flat", "count": 4, "fifths": -4, "letters": ["B", "E", "A", "D"], "accidentals": {"B": -1, "E": -1, "A": -1, "D": -1}, "prefer_flats": true, "label": "F Minor (4♭)"},
}

# Standard classical key-signature staff step positions (0 = bottom line, 8 = top line)
# Treble sharps: F5, C5, G5, D5, A4, E5, B4 | Bass sharps: F3, C3, G3, D3, A2, E3, B2
# Treble flats:  B4, E5, A4, D5, G4, C5, F4 | Bass flats:  B2, E3, A2, D3, G2, C3, F2
const KEY_SIG_SHARP_STEPS_TREBLE := [8, 5, 9, 6, 3, 7, 4]
const KEY_SIG_SHARP_STEPS_BASS := [6, 3, 7, 4, 1, 5, 2]
const KEY_SIG_FLAT_STEPS_TREBLE := [4, 7, 3, 6, 2, 5, 1]
const KEY_SIG_FLAT_STEPS_BASS := [2, 5, 1, 4, 0, 3, -1]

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

# Authentic World Scales across diverse global musical traditions!
const WORLD_SCALE_ORDER := [
	"chinese_gong",
	"japanese_hirajoshi",
	"japanese_yo",
	"indian_bhairav",
	"indian_yaman",
	"arabic_hijaz",
	"spanish_flamenco",
	"blues_scale",
	"celtic_dorian",
]

const WORLD_SCALES := {
	"chinese_gong": {
		"id": "chinese_gong",
		"name": "Chinese Gong Pentatonic (五声音阶)",
		"culture": "China",
		"root_midi": 62, # D4 (Classic Key of D Dizi!)
		"semitones": [0, 2, 4, 7, 9, 12],
		"formula": "Gong(1) – Shang(2) – Jue(3) – Zhi(5) – Yu(6)",
		"signature_inst": INSTRUMENT_DIZI,
		"color": Color("#C84B4B"),
		"story": "The timeless 5-note foundation of Chinese Dizi, Guzheng, and Erhu music (like Jasmine Flower)! Zero half-steps make every leap sound serene and flowing.",
		"sample_melody": [62, 64, 66, 69, 71, 69, 66, 64, 62],
	},
	"japanese_hirajoshi": {
		"id": "japanese_hirajoshi",
		"name": "Japanese Hirajoshi (平調子)",
		"culture": "Japan",
		"root_midi": 62, # D4
		"semitones": [0, 2, 3, 7, 8, 12],
		"formula": "W – H – Maj3 – H – Maj3",
		"signature_inst": INSTRUMENT_FLUTE,
		"color": Color("#B85D7A"),
		"story": "Classic Japanese Koto & Shakuhachi flute scale! Notice the haunting half-steps paired with wide open leaps — evocative of autumn temples and Ghibli forests.",
		"sample_melody": [62, 64, 65, 69, 70, 69, 65, 64, 62],
	},
	"japanese_yo": {
		"id": "japanese_yo",
		"name": "Japanese Yo Folk Scale (陽音階)",
		"culture": "Japan",
		"root_midi": 62, # D4
		"semitones": [0, 2, 5, 7, 9, 12],
		"formula": "W – Min3 – W – W – Min3",
		"signature_inst": INSTRUMENT_FLUTE,
		"color": Color("#5A9367"),
		"story": "Bright, joyful Japanese festival & folk song scale — widely used in traditional bamboo flute tunes and Studio Ghibli adventure themes!",
		"sample_melody": [62, 64, 67, 69, 71, 74, 71, 69, 67, 62],
	},
	"indian_bhairav": {
		"id": "indian_bhairav",
		"name": "Indian Raga Bhairav (भैरव)",
		"culture": "India",
		"root_midi": 60, # C4
		"semitones": [0, 1, 4, 5, 7, 8, 11, 12],
		"formula": "Sa – komal Re – Ga – Ma – Pa – komal Dha – Ni – Sa",
		"signature_inst": INSTRUMENT_VIOLIN,
		"color": Color("#D97E4A"),
		"story": "One of the oldest Hindustani classical morning ragas! Its two dramatic 3-semitone leaps (komal Re -> Ga and komal Dha -> Ni) evoke the peaceful sunrise.",
		"sample_melody": [60, 61, 64, 65, 67, 68, 71, 72, 68, 67, 64, 61, 60],
	},
	"indian_yaman": {
		"id": "indian_yaman",
		"name": "Indian Raga Yaman (यमन)",
		"culture": "India",
		"root_midi": 60, # C4
		"semitones": [0, 2, 4, 6, 7, 9, 11, 12],
		"formula": "Sa – Re – Ga – tivra Ma(#4) – Pa – Dha – Ni – Sa",
		"signature_inst": INSTRUMENT_FLUTE,
		"color": Color("#E3A845"),
		"story": "A beloved evening raga (sharing notes with Lydian mode!). The raised #4 (Tivra Ma) gives melodies a radiant, floating, starlit beauty.",
		"sample_melody": [60, 62, 64, 66, 67, 69, 71, 72, 69, 66, 64, 60],
	},
	"arabic_hijaz": {
		"id": "arabic_hijaz",
		"name": "Middle Eastern Maqam Hijaz (حجاز)",
		"culture": "Middle East",
		"root_midi": 62, # D4
		"semitones": [0, 1, 4, 5, 7, 8, 10, 12],
		"formula": "H – Aug2(3H) – H – W – H – W – W",
		"signature_inst": INSTRUMENT_FLUTE,
		"color": Color("#6D5B8F"),
		"story": "Iconic Arabic, Turkish & Mediterranean Maqam! That dramatic 3-semitone jump between the 2nd and 3rd notes creates an unmistakable expressive warmth.",
		"sample_melody": [62, 63, 66, 67, 69, 67, 66, 63, 62],
	},
	"spanish_flamenco": {
		"id": "spanish_flamenco",
		"name": "Spanish Flamenco (Phrygian Dominant)",
		"culture": "Spain",
		"root_midi": 52, # E3 (Iconic Open E Guitar Flamenco!)
		"semitones": [0, 1, 4, 5, 7, 8, 10, 12],
		"formula": "E – F – G# – A – B – C – D – E",
		"signature_inst": INSTRUMENT_GUITAR,
		"color": Color("#C84B4B"),
		"story": "The fiery heart of Andalusian Spanish Guitar! Alternating E Major and F Major chords over this scale produces instant Flamenco magic.",
		"sample_melody": [52, 53, 56, 57, 59, 60, 59, 57, 56, 53, 52],
	},
	"blues_scale": {
		"id": "blues_scale",
		"name": "Blues & Jazz Hexatonic Scale",
		"culture": "African-American / Jazz",
		"root_midi": 60, # C4
		"semitones": [0, 3, 5, 6, 7, 10, 12],
		"formula": "1 – b3 – 4 – b5(Blue Note!) – 5 – b7 – 8",
		"signature_inst": INSTRUMENT_TRUMPET,
		"color": Color("#4E89AE"),
		"story": "Born from African-American Blues & Jazz heritage and essential to modern Pop & Rock! Adding the crunchy b5 'Blue Note' makes Trumpet, Guitar & Piano solos sing!",
		"sample_melody": [60, 63, 65, 66, 67, 70, 72, 70, 67, 66, 65, 63, 60],
	},
	"celtic_dorian": {
		"id": "celtic_dorian",
		"name": "Celtic / Irish Dorian Mode",
		"culture": "Ireland & Scotland",
		"root_midi": 62, # D4
		"semitones": [0, 2, 3, 5, 7, 9, 10, 12],
		"formula": "W – H – W – W – W – H – W (Bright 6th!)",
		"signature_inst": INSTRUMENT_FLUTE,
		"color": Color("#4A9894"),
		"story": "The spirited sound of Irish tin whistles, flutes, and fiddles! Like natural minor, except its raised 6th degree gives jigs & reels a hopeful, adventurous sparkle.",
		"sample_melody": [62, 64, 65, 67, 69, 71, 72, 74, 71, 69, 67, 65, 62],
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
		"hint": "Learner-friendly 4-string F shape — no full barre needed yet!",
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
	"soprano": {
		"id": "soprano",
		"name": "High / Soprano",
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

# Built-in learner-friendly Karaoke songs (offsets relative to vocal range home_midi so every voice sings comfortably!)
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
	{
		"id": "amazing_grace",
		"title": "Amazing Grace",
		"artist": "Traditional (3/4 Soulful)",
		"bpm": 74,
		"notes": [
			{"semi": 0, "beats": 1.0, "lyric": "A-"},
			{"semi": 5, "beats": 2.0, "lyric": "maz-"},
			{"semi": 9, "beats": 0.5, "lyric": "ing"},
			{"semi": 5, "beats": 0.5, "lyric": "~"},
			{"semi": 9, "beats": 2.0, "lyric": "grace,"},
			{"semi": 7, "beats": 1.0, "lyric": "how"},
			{"semi": 5, "beats": 2.0, "lyric": "sweet"},
			{"semi": 2, "beats": 1.0, "lyric": "the"},
			{"semi": 0, "beats": 2.0, "lyric": "sound,"},
			{"semi": 0, "beats": 1.0, "lyric": "that"},
			{"semi": 5, "beats": 2.0, "lyric": "saved"},
			{"semi": 9, "beats": 0.5, "lyric": "a"},
			{"semi": 5, "beats": 0.5, "lyric": "~"},
			{"semi": 9, "beats": 2.0, "lyric": "soul"},
			{"semi": 7, "beats": 1.0, "lyric": "like"},
			{"semi": 12, "beats": 3.0, "lyric": "me!"},
		],
	},
	{
		"id": "happy_celebration",
		"title": "Happy Celebration Song",
		"artist": "Mulingo Original (Octave Leap!)",
		"bpm": 106,
		"notes": [
			{"semi": 0, "beats": 1.0, "lyric": "Raise"},
			{"semi": 4, "beats": 1.0, "lyric": "your"},
			{"semi": 7, "beats": 1.0, "lyric": "voice"},
			{"semi": 7, "beats": 1.0, "lyric": "and"},
			{"semi": 9, "beats": 1.5, "lyric": "sing"},
			{"semi": 7, "beats": 0.5, "lyric": "out"},
			{"semi": 4, "beats": 2.0, "lyric": "bright!"},
			{"semi": 0, "beats": 1.0, "lyric": "Jump"},
			{"semi": 12, "beats": 2.0, "lyric": "up"},
			{"semi": 11, "beats": 1.0, "lyric": "high"},
			{"semi": 9, "beats": 1.0, "lyric": "in-"},
			{"semi": 7, "beats": 1.0, "lyric": "to"},
			{"semi": 9, "beats": 1.0, "lyric": "the"},
			{"semi": 12, "beats": 2.0, "lyric": "light!"},
			{"semi": 9, "beats": 1.0, "lyric": "Cel-"},
			{"semi": 7, "beats": 1.0, "lyric": "e-"},
			{"semi": 4, "beats": 1.0, "lyric": "brate"},
			{"semi": 2, "beats": 1.0, "lyric": "to-"},
			{"semi": 0, "beats": 2.0, "lyric": "day!"},
		],
	},
	{
		"id": "sakura_vocal",
		"title": "Sakura, Sakura (Vocal)",
		"artist": "Traditional Japanese",
		"bpm": 80,
		"notes": [
			{"semi": 9, "beats": 1.0, "lyric": "Sa-"},
			{"semi": 9, "beats": 1.0, "lyric": "ku-"},
			{"semi": 11, "beats": 2.0, "lyric": "ra,"},
			{"semi": 9, "beats": 1.0, "lyric": "sa-"},
			{"semi": 9, "beats": 1.0, "lyric": "ku-"},
			{"semi": 11, "beats": 2.0, "lyric": "ra,"},
			{"semi": 9, "beats": 1.0, "lyric": "ya-"},
			{"semi": 11, "beats": 1.0, "lyric": "yo-"},
			{"semi": 12, "beats": 1.0, "lyric": "i"},
			{"semi": 11, "beats": 1.0, "lyric": "no"},
			{"semi": 9, "beats": 1.0, "lyric": "so-"},
			{"semi": 11, "beats": 0.5, "lyric": "ra"},
			{"semi": 9, "beats": 0.5, "lyric": "~"},
			{"semi": 5, "beats": 2.0, "lyric": "wa,"},
			{"semi": 4, "beats": 1.0, "lyric": "mi-"},
			{"semi": 0, "beats": 1.0, "lyric": "wa-"},
			{"semi": 4, "beats": 1.0, "lyric": "ta-"},
			{"semi": 5, "beats": 1.0, "lyric": "su"},
			{"semi": 4, "beats": 1.0, "lyric": "ka-"},
			{"semi": 4, "beats": 1.0, "lyric": "gi-"},
			{"semi": 0, "beats": 2.0, "lyric": "ri!"},
		],
	},
	{
		"id": "starlight_chorus",
		"title": "Starlight Pop Chorus",
		"artist": "Mulingo Pop Studio",
		"bpm": 110,
		"notes": [
			{"semi": 4, "beats": 0.5, "lyric": "We're"},
			{"semi": 7, "beats": 1.0, "lyric": "chas-"},
			{"semi": 7, "beats": 0.5, "lyric": "ing"},
			{"semi": 9, "beats": 1.0, "lyric": "star-"},
			{"semi": 7, "beats": 1.0, "lyric": "light"},
			{"semi": 4, "beats": 1.0, "lyric": "through"},
			{"semi": 2, "beats": 1.0, "lyric": "the"},
			{"semi": 4, "beats": 2.0, "lyric": "sky,"},
			{"semi": 4, "beats": 0.5, "lyric": "turn"},
			{"semi": 7, "beats": 1.0, "lyric": "up"},
			{"semi": 7, "beats": 0.5, "lyric": "the"},
			{"semi": 12, "beats": 1.5, "lyric": "mu-"},
			{"semi": 11, "beats": 0.5, "lyric": "sic,"},
			{"semi": 9, "beats": 1.0, "lyric": "watch"},
			{"semi": 7, "beats": 1.0, "lyric": "us"},
			{"semi": 7, "beats": 2.0, "lyric": "fly!"},
			{"semi": 9, "beats": 1.0, "lyric": "Ev-"},
			{"semi": 9, "beats": 0.5, "lyric": "ry"},
			{"semi": 7, "beats": 0.5, "lyric": "note"},
			{"semi": 5, "beats": 1.0, "lyric": "we"},
			{"semi": 4, "beats": 1.0, "lyric": "sing"},
			{"semi": 2, "beats": 1.0, "lyric": "shines"},
			{"semi": 4, "beats": 1.0, "lyric": "so"},
			{"semi": 0, "beats": 2.0, "lyric": "bright!"},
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


static func get_key_signature_info(key_sig: String) -> Dictionary:
	var norm: String = key_sig.strip_edges().replace("♯", "#").replace("♭", "b")
	if norm.is_empty():
		return KEY_SIGNATURES["C"]
	if KEY_SIGNATURES.has(norm):
		return KEY_SIGNATURES[norm]
	return KEY_SIGNATURES["C"]


static func get_key_signature_steps(clef: String, key_sig: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ks: Dictionary = get_key_signature_info(key_sig)
	var count: int = int(ks.get("count", 0))
	if count <= 0:
		return out
	var ks_type: String = str(ks.get("type", "none"))
	var letters: Array = ks.get("letters", [])
	var is_bass: bool = (clef == "bass")
	var acc_glyph: String = "#" if ks_type == "sharp" else "b"
	var step_table: Array = KEY_SIG_SHARP_STEPS_BASS if (ks_type == "sharp" and is_bass) else (
		KEY_SIG_SHARP_STEPS_TREBLE if ks_type == "sharp" else (
			KEY_SIG_FLAT_STEPS_BASS if is_bass else KEY_SIG_FLAT_STEPS_TREBLE
		)
	)
	var n: int = mini(count, step_table.size())
	for i in range(n):
		var letter: String = str(letters[i]) if i < letters.size() else ""
		out.append({
			"step": int(step_table[i]),
			"type": acc_glyph,
			"letter": letter,
		})
	return out


static func midi_to_staff_step_in_key(
	midi: int,
	clef: String = "treble",
	key_sig: String = "C",
	prefer_flats: bool = false
) -> Dictionary:
	var ks: Dictionary = get_key_signature_info(key_sig)
	var ks_type: String = str(ks.get("type", "none"))
	var ks_acc: Dictionary = ks.get("accidentals", {})
	var pc: int = posmod(midi, 12)
	var base_octave: int = int(floor(float(midi) / 12.0)) - 1
	var bottom_line_index: int = (2 * 7 + 4) if clef == "bass" else (4 * 7 + 2)

	var chosen_diatonic: int = -1
	var chosen_octave: int = base_octave
	var accidental: String = ""
	var sound_alter: int = 0

	# 1. Prefer in-key diatonic spelling so notes belonging to the key signature need NO accidental!
	for d in range(7):
		var letter_d: String = str(DIATONIC_LETTERS[d])
		var sig_alt: int = int(ks_acc.get(letter_d, 0))
		var raw_pc: int = int(DIATONIC_NATURAL_PC[d]) + sig_alt
		if posmod(raw_pc, 12) == pc:
			chosen_diatonic = d
			chosen_octave = base_octave
			if raw_pc < 0:
				chosen_octave += 1
			elif raw_pc >= 12:
				chosen_octave -= 1
			accidental = ""
			sound_alter = sig_alt
			break

	# 2. If out-of-key, check if this is a natural (white-key) pitch class cancelled by a natural sign!
	if chosen_diatonic < 0:
		for d2 in range(7):
			if int(DIATONIC_NATURAL_PC[d2]) == pc:
				chosen_diatonic = d2
				chosen_octave = base_octave
				accidental = "n"
				sound_alter = 0
				break

	# 3. Otherwise it is an out-of-key black key: spell with flat or sharp based on key / preference
	if chosen_diatonic < 0:
		var use_flats: bool = prefer_flats or (ks_type == "flat")
		if use_flats:
			chosen_diatonic = int(PITCH_CLASS_TO_DIATONIC_FLAT[pc])
			chosen_octave = base_octave
			accidental = "b"
			sound_alter = -1
		else:
			chosen_diatonic = int(PITCH_CLASS_TO_DIATONIC[pc])
			chosen_octave = base_octave
			accidental = "#"
			sound_alter = 1

	var letter: String = str(DIATONIC_LETTERS[chosen_diatonic])
	var diatonic_index: int = chosen_octave * 7 + chosen_diatonic
	var suffix: String = "#" if sound_alter > 0 else ("b" if sound_alter < 0 else "")
	var display_name: String = "%s%s%d" % [letter, suffix, chosen_octave]

	return {
		"step": diatonic_index - bottom_line_index,
		"accidental": accidental,
		"letter": letter,
		"display_name": display_name,
		"diatonic": chosen_diatonic,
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


static func get_world_scale_midis(scale_id: String, root_override: int = -1, include_descending: bool = false) -> Array[int]:
	var ws: Dictionary = WORLD_SCALES.get(scale_id, WORLD_SCALES["chinese_gong"])
	var root: int = root_override if root_override > 0 else int(ws["root_midi"])
	var out: Array[int] = []
	for semi in ws["semitones"]:
		out.append(root + int(semi))
	if include_descending:
		for i in range(out.size() - 2, -1, -1):
			out.append(out[i])
	return out


# Authentic Concert Flute fingering chart (C4=60 .. C6=84):
# Returns {thumb: bool, left: [3 bools], right: [3 bools], pinky: bool, octave_hint: String, label: String}
static func flute_fingering(midi: int) -> Dictionary:
	var pc := posmod(midi, 12)
	var high_oct := midi >= 74 # D5+ uses faster focused air stream
	var thumb := true
	var left: Array = [true, true, true]
	var right: Array = [true, true, true]
	var pinky := true # Eb pinky key

	match pc:
		0: # C
			thumb = false if midi >= 72 else true
			left = [true, false, false] if midi >= 72 else [true, true, true]
			right = [false, false, false] if midi >= 72 else [true, true, true]
			pinky = true if midi >= 72 else false
		1: # C# / Db
			thumb = false
			left = [false, false, false]
			right = [false, false, false]
			pinky = true
		2: # D
			thumb = true
			left = [false if high_oct else true, true, true]
			right = [true, true, true]
			pinky = false
		3: # D# / Eb
			thumb = true
			left = [false if high_oct else true, true, true]
			right = [true, true, true]
			pinky = true
		4: # E
			thumb = true
			left = [true, true, true]
			right = [true, true, false]
			pinky = true
		5: # F
			thumb = true
			left = [true, true, true]
			right = [true, false, false]
			pinky = true
		6: # F# / Gb
			thumb = true
			left = [true, true, true]
			right = [false, false, true]
			pinky = true
		7: # G
			thumb = true
			left = [true, true, true]
			right = [false, false, false]
			pinky = true
		8: # G# / Ab
			thumb = true
			left = [true, true, true]
			right = [false, false, false]
			pinky = true
		9: # A
			thumb = true
			left = [true, true, false]
			right = [false, false, false]
			pinky = true
		10: # A# / Bb
			thumb = true
			left = [true, false, false]
			right = [true, false, false]
			pinky = true
		11: # B
			thumb = true
			left = [true, false, false]
			right = [false, false, false]
			pinky = true

	var oct_hint := "Focused fast air (Upper Register)" if high_oct else "Warm gentle air (Lower Register)"
	return {
		"thumb": thumb,
		"left": left,
		"right": right,
		"pinky": pinky,
		"high_oct": high_oct,
		"octave_hint": oct_hint,
		"label": "%s — %s" % [midi_to_full_name(midi), oct_hint],
	}


# Authentic 6-Hole Chinese Bamboo Dizi (Key of D, standard 全按作5 fingering: A4=69 .. D6=86)
# holes: Array of 6 ints (0 = open, 1 = half-hole, 2 = fully closed) from top (near blow hole) to bottom!
static func dizi_fingering(midi: int) -> Dictionary:
	var m := clampi(midi, 62, 86)
	# Map into D-key Dizi comfortable range (A4=69 .. D6=86); transpose lower octave cleanly for finger chart
	var ref_m := m
	while ref_m < 69:
		ref_m += 12
	var rel := ref_m - 69 # 0=A4(5.), 2=B4(6.), 4=C#5(7.), 5=D5(1), 7=E5(2), 9=F#5(3), 10=G5(4), 12=A5(5), 14=B5(6), 17=D6(1')
	var overblow := rel >= 12
	var holes: Array = [2, 2, 2, 2, 2, 2]
	var jianpu := "5"

	match posmod(rel, 12):
		0: holes = [2, 2, 2, 2, 2, 2]; jianpu = "5" # A (All 6 closed!)
		1: holes = [2, 2, 2, 2, 2, 1]; jianpu = "#5"
		2: holes = [2, 2, 2, 2, 2, 0]; jianpu = "6" # B (Bottom 1 open)
		3: holes = [2, 2, 2, 2, 1, 0]; jianpu = "b7"
		4: holes = [2, 2, 2, 2, 0, 0]; jianpu = "7" # C# (Bottom 2 open)
		5: holes = [2, 2, 2, 0, 0, 0]; jianpu = "1" # D (Top 3 closed — Do!)
		6: holes = [2, 2, 1, 0, 0, 0]; jianpu = "#1"
		7: holes = [2, 2, 0, 0, 0, 0]; jianpu = "2" # E (Top 2 closed — Re!)
		8: holes = [2, 1, 0, 0, 0, 0]; jianpu = "b3"
		9: holes = [2, 0, 0, 0, 0, 0]; jianpu = "3" # F# (Top 1 closed — Mi!)
		10: holes = [0, 2, 2, 0, 0, 0]; jianpu = "4" # G (Forked fingering — Fa!)
		11: holes = [0, 0, 0, 0, 0, 0]; jianpu = "#4" # G# (All open)

	var breath_txt := "Overblow (Bright High Octave!)" if overblow else "Gentle Breath (Warm Middle Octave)"
	return {
		"holes": holes,
		"overblow": overblow,
		"jianpu": jianpu + ("'" if overblow else ""),
		"breath_hint": breath_txt,
		"label": "%s (Jianpu %s) — %s" % [midi_to_full_name(m), jianpu + ("'" if overblow else ""), breath_txt],
	}


# Authentic 3-Valve Bb Trumpet fingering & harmonic partial (concert MIDI 54=F#3 .. 82=Bb5)
# Written pitch is +2 semitones above concert pitch!
static func trumpet_valves(concert_midi: int) -> Dictionary:
	var written := clampi(concert_midi + 2, 54, 84)
	var valves: Array = [false, false, false] # [V1, V2, V3]
	var partial := "2nd Partial (Mid-Low)"

	# Standard Bb Trumpet valve table by written MIDI (Middle C written = 60, sounds Bb3 = 58)
	var table := {
		54: [true, true, true],   # Low F#
		55: [true, false, true],  # Low G
		56: [false, true, true],  # Low Ab
		57: [true, true, false],  # Low A
		58: [true, false, false], # Low Bb
		59: [false, true, false], # Low B
		60: [false, false, false],# Written C4 (Open!)
		61: [true, true, true],   # C#4
		62: [true, false, true],  # D4
		63: [false, true, true],  # Eb4
		64: [true, true, false],  # E4
		65: [true, false, false], # F4
		66: [false, true, false], # F#4
		67: [false, false, false],# G4 (Open!)
		68: [false, true, true],  # Ab4
		69: [true, true, false],  # A4
		70: [true, false, false], # Bb4
		71: [false, true, false], # B4
		72: [false, false, false],# C5 (Open!)
		73: [true, true, false],  # C#5
		74: [true, false, false], # D5
		75: [false, true, false], # Eb5
		76: [false, false, false],# E5 (Open!)
		77: [true, false, false], # F5
		78: [false, true, false], # F#5
		79: [false, false, false],# G5 (Open!)
		80: [false, true, true],  # Ab5
		81: [true, true, false],  # A5
		82: [true, false, false], # Bb5
		83: [false, true, false], # B5
		84: [false, false, false],# High C6 (Open!)
	}
	if table.has(written):
		valves = table[written]

	if written < 60:
		partial = "1st Partial (Relaxed Low Buzz)"
	elif written < 67:
		partial = "2nd Partial (Warm Core Buzz)"
	elif written < 72:
		partial = "3rd Partial (Firm Mid-High Buzz)"
	elif written < 76:
		partial = "4th Partial (Bright High Buzz)"
	else:
		partial = "5th+ Partial (Fast Soaring Air!)"

	var pressed_nums: Array[String] = []
	for i in range(3):
		if bool(valves[i]):
			pressed_nums.append(str(i + 1))
	var combo_txt := "OPEN (0)" if pressed_nums.is_empty() else "Valves " + "-".join(pressed_nums)

	return {
		"valves": valves,
		"combo": combo_txt,
		"written_name": midi_to_full_name(written),
		"concert_name": midi_to_full_name(concert_midi),
		"partial": partial,
		"label": "Concert %s (Written %s)  |  %s  |  %s" % [midi_to_full_name(concert_midi), midi_to_full_name(written), combo_txt, partial],
	}


static func get_vocal_range(range_id: String) -> Dictionary:
	return VOCAL_RANGES.get(range_id, VOCAL_RANGES["soprano"])


# Maps a learner's natural comfortable hummed note cleanly to "low", "alto", or "soprano"
static func detect_vocal_range_for_midi(midi_float: float) -> String:
	if midi_float <= 0.0:
		return "soprano"
	if midi_float < 53.5:
		return "low"
	if midi_float < 59.5:
		return "alto"
	return "soprano"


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


# Teacher-style intonation advice delegated to the active InstrumentModule!
static func get_intonation_tip(instrument_id: String, cents_err: float, tolerance: float = 20.0) -> Dictionary:
	return InstrumentRegistry.get_module(instrument_id).get_intonation_tip(cents_err, tolerance)


# Builds a timed karaoke chart (seconds + absolute MIDI) from one of KARAOKE_SONGS
static func build_karaoke_chart(song_dict: Dictionary, vocal_range_id: String = "soprano") -> Dictionary:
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
