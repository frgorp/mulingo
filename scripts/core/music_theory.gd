class_name MusicTheory
extends RefCounted

const INSTRUMENT_PIANO := "piano"
const INSTRUMENT_GUITAR := "guitar"
const INSTRUMENT_VOICE := "voice"

const INSTRUMENTS := {
	INSTRUMENT_PIANO: {
		"id": INSTRUMENT_PIANO,
		"name": "Piano",
		"tagline": "Keys, chords & sight reading",
		"color": Color("#1CB0F6"),
		"accent": Color("#0D8ECF"),
		"timbre": "piano",
	},
	INSTRUMENT_GUITAR: {
		"id": INSTRUMENT_GUITAR,
		"name": "Guitar",
		"tagline": "Fretboard, open chords & strumming",
		"color": Color("#FF9600"),
		"accent": Color("#D97700"),
		"timbre": "guitar",
	},
	INSTRUMENT_VOICE: {
		"id": INSTRUMENT_VOICE,
		"name": "Singing",
		"tagline": "Mic pitch lanes, warm-ups & melodies",
		"color": Color("#CE82FF"),
		"accent": Color("#A55EEA"),
		"timbre": "voice",
	},
}

const NOTE_NAMES := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
const SOLFEGE_NAMES := ["Do", "Di", "Re", "Ri", "Mi", "Fa", "Fi", "Sol", "Si", "La", "Li", "Ti"]

# Kid-friendly Boomwhacker-inspired colors per pitch class (0 = C .. 11 = B)
const NOTE_COLORS := [
	Color("#FF4B4B"), # C - Red
	Color("#FF7043"), # C#
	Color("#FF9600"), # D - Orange
	Color("#FFB703"), # D#
	Color("#FFC800"), # E - Yellow
	Color("#58CC02"), # F - Light Green
	Color("#2EC4B6"), # F#
	Color("#00B4D8"), # G - Teal/Cyan
	Color("#1CB0F6"), # G#
	Color("#5A67D8"), # A - Indigo
	Color("#9B5DE5"), # A#
	Color("#E040FB"), # B - Magenta
]

# Diatonic step index (0..6 for C..B) and whether pitch class is sharp
const PITCH_CLASS_TO_DIATONIC := [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
const PITCH_CLASS_IS_SHARP := [false, true, false, true, false, false, true, false, true, false, true, false]

const INTERVALS := {
	0: {"name": "Unison", "short": "P1", "kid_hint": "Same exact note!"},
	1: {"name": "Minor 2nd", "short": "m2", "kid_hint": "Tiny half-step (Jaws!)"},
	2: {"name": "Major 2nd", "short": "M2", "kid_hint": "One whole step (Happy Birthday)"},
	3: {"name": "Minor 3rd", "short": "m3", "kid_hint": "Cozy / mysterious skip"},
	4: {"name": "Major 3rd", "short": "M3", "kid_hint": "Bright happy skip (Oh When the Saints)"},
	5: {"name": "Perfect 4th", "short": "P4", "kid_hint": "Here Comes the Bride jump"},
	7: {"name": "Perfect 5th", "short": "P5", "kid_hint": "Twinkle Twinkle / Star Wars leap!"},
	9: {"name": "Major 6th", "short": "M6", "kid_hint": "My Bonnie wide leap"},
	12: {"name": "Octave", "short": "P8", "kid_hint": "Same note name, one floor up!"},
}

const SCALES := {
	"major": {"name": "Major Scale", "semitones": [0, 2, 4, 5, 7, 9, 11, 12], "mood": "Bright & Happy"},
	"minor": {"name": "Natural Minor Scale", "semitones": [0, 2, 3, 5, 7, 8, 10, 12], "mood": "Dreamy & Moody"},
	"pentatonic": {"name": "Major Pentatonic", "semitones": [0, 2, 4, 7, 9, 12], "mood": "Playful 5-Note Scale"},
}

# Piano chords centered around middle C (C4 = 60)
const PIANO_CHORDS := {
	"C": {"name": "C Major", "symbol": "C", "quality": "major", "midis": [60, 64, 67], "hint": "C - E - G (all white keys!)"},
	"Dm": {"name": "D Minor", "symbol": "Dm", "quality": "minor", "midis": [62, 65, 69], "hint": "D - F - A (cozy minor triad)"},
	"Em": {"name": "E Minor", "symbol": "Em", "quality": "minor", "midis": [64, 67, 71], "hint": "E - G - B (all white keys!)"},
	"F": {"name": "F Major", "symbol": "F", "quality": "major", "midis": [65, 69, 72], "hint": "F - A - C (bright & strong)"},
	"G": {"name": "G Major", "symbol": "G", "quality": "major", "midis": [67, 71, 74], "hint": "G - B - D (wants to go home to C)"},
	"Am": {"name": "A Minor", "symbol": "Am", "quality": "minor", "midis": [69, 72, 76], "hint": "A - C - E (relative minor of C)"},
	"D": {"name": "D Major", "symbol": "D", "quality": "major", "midis": [62, 66, 69], "hint": "D - F# - A (one black key in the middle!)"},
	"A": {"name": "A Major", "symbol": "A", "quality": "major", "midis": [69, 73, 76], "hint": "A - C# - E (bright pop chord)"},
}

# Standard guitar tuning: Low E2, A2, D3, G3, B3, High E4
const GUITAR_OPEN_MIDI := [40, 45, 50, 55, 59, 64]
const GUITAR_STRING_NAMES := ["E", "A", "D", "G", "B", "e"]

# Guitar open chords: frets array from Low E (index 0) to High e (index 5); -1 = muted, 0 = open
const GUITAR_CHORDS := {
	"Em": {
		"name": "E Minor",
		"symbol": "Em",
		"quality": "minor",
		"frets": [0, 2, 2, 0, 0, 0],
		"fingers": [0, 2, 3, 0, 0, 0],
		"hint": "Just 2 fingers on fret 2 — easiest beginner guitar chord!",
	},
	"C": {
		"name": "C Major",
		"symbol": "C",
		"quality": "major",
		"frets": [-1, 3, 2, 0, 1, 0],
		"fingers": [0, 3, 2, 0, 1, 0],
		"hint": "Diagonal staircase across frets 1, 2, and 3 (skip low E).",
	},
	"G": {
		"name": "G Major",
		"symbol": "G",
		"quality": "major",
		"frets": [3, 2, 0, 0, 0, 3],
		"fingers": [2, 1, 0, 0, 0, 3],
		"hint": "Big ringing 6-string chord with frets 3, 2, and high 3.",
	},
	"D": {
		"name": "D Major",
		"symbol": "D",
		"quality": "major",
		"frets": [-1, -1, 0, 2, 3, 2],
		"fingers": [0, 0, 0, 1, 3, 2],
		"hint": "Little triangle on the top 3 strings (strum top 4 strings).",
	},
	"Am": {
		"name": "A Minor",
		"symbol": "Am",
		"quality": "minor",
		"frets": [-1, 0, 2, 2, 1, 0],
		"fingers": [0, 0, 2, 3, 1, 0],
		"hint": "Warm minor shape on strings 2, 3, and 4 (skip low E).",
	},
	"E": {
		"name": "E Major",
		"symbol": "E",
		"quality": "major",
		"frets": [0, 2, 2, 1, 0, 0],
		"fingers": [0, 2, 3, 1, 0, 0],
		"hint": "Same as Em, just add your index finger on G string fret 1!",
	},
	"A": {
		"name": "A Major",
		"symbol": "A",
		"quality": "major",
		"frets": [-1, 0, 2, 2, 2, 0],
		"fingers": [0, 0, 1, 2, 3, 0],
		"hint": "Three fingers lined up together on fret 2.",
	},
	"Dm": {
		"name": "D Minor",
		"symbol": "Dm",
		"quality": "minor",
		"frets": [-1, -1, 0, 2, 3, 1],
		"fingers": [0, 0, 0, 2, 3, 1],
		"hint": "Strum the top 4 strings for a gentle minor sound.",
	},
	"F": {
		"name": "F Major (Easy)",
		"symbol": "F",
		"quality": "major",
		"frets": [-1, -1, 3, 2, 1, 1],
		"fingers": [0, 0, 3, 2, 1, 1],
		"hint": "Kid-friendly 4-string F shape — no full barre needed yet!",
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


# Returns diatonic steps relative to bottom line of staff:
# Treble clef bottom line = E4 (step 0). Middle C (C4) = -2.
# Bass clef bottom line = G2 (step 0). Middle C (C4) = +10.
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
	return GUITAR_OPEN_MIDI[string_idx] + fret


static func guitar_chord_midis(chord_symbol: String) -> Array[int]:
	var result: Array[int] = []
	if not GUITAR_CHORDS.has(chord_symbol):
		return result
	var frets: Array = GUITAR_CHORDS[chord_symbol]["frets"]
	for i in range(frets.size()):
		var f: int = frets[i]
		if f >= 0:
			result.append(GUITAR_OPEN_MIDI[i] + f)
	return result


static func get_scale_midis(root_midi: int, scale_id: String = "major") -> Array[int]:
	var result: Array[int] = []
	var sc: Dictionary = SCALES.get(scale_id, SCALES["major"])
	for semi in sc["semitones"]:
		result.append(root_midi + int(semi))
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
