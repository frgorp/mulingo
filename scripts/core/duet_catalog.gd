class_name DuetCatalog
extends RefCounted

# Standalone 2-Player Duet Mode song catalog (separate from lesson plans!).
# Supports two simultaneous instruments where EACH player chooses their own instrument
# and their own independent difficulty ("easy", "medium", "hard").

const DIFFICULTY_ORDER := ["easy", "medium", "hard"]

const DIFFICULTIES := {
	"easy": {
		"id": "easy",
		"label": "Easy",
		"window_beats": 0.65,
		"color": Color("#5A9367"),
		"shadow": Color("#3F6F4A"),
		"desc": "Half/whole notes, forgiving rhythm window & glowing guides",
	},
	"medium": {
		"id": "medium",
		"label": "Medium",
		"window_beats": 0.44,
		"color": Color("#E3A845"),
		"shadow": Color("#B67F24"),
		"desc": "Full duet melody & steady beat accompaniment",
	},
	"hard": {
		"id": "hard",
		"label": "Hard",
		"window_beats": 0.29,
		"color": Color("#C84B4B"),
		"shadow": Color("#9A3232"),
		"desc": "Ornamented runs, active harmony patterns & tight timing",
	},
}

const SONGS := [
	{
		"id": "koriko_waltz",
		"title": "Koriko Seaside Waltz",
		"subtitle": "3/4 Storybook Waltz (C Major)",
		"bpm": 96,
		"beats_per_bar": 3,
		"total_beats": 24.0,
		"is_free_jam": false,
		"chords_preview": ["C", "G", "Am", "F", "C", "G", "C"],
		# Part 1: Lead Melody (3/4 time, 8 bars = 24 beats)
		"p1_easy": [
			{"beat": 0.0, "dur": 3.0, "midi": 64, "chord": "C"},
			{"beat": 3.0, "dur": 3.0, "midi": 67, "chord": "G"},
			{"beat": 6.0, "dur": 3.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 3.0, "midi": 65, "chord": "F"},
			{"beat": 12.0, "dur": 3.0, "midi": 64, "chord": "C"},
			{"beat": 15.0, "dur": 3.0, "midi": 62, "chord": "G"},
			{"beat": 18.0, "dur": 3.0, "midi": 64, "chord": "C"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 2.0, "midi": 71, "chord": "G"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "G"},
			{"beat": 6.0, "dur": 2.0, "midi": 72, "chord": "Am"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 2.0, "midi": 69, "chord": "F"},
			{"beat": 11.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 14.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 15.0, "dur": 2.0, "midi": 62, "chord": "G"},
			{"beat": 17.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 18.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 20.0, "dur": 1.0, "midi": 62, "chord": "C"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "G"},
			{"beat": 5.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 6.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 7.0, "dur": 1.0, "midi": 72, "chord": "Am"},
			{"beat": 8.0, "dur": 1.0, "midi": 71, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 11.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 12.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 13.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 14.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 15.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 16.0, "dur": 1.0, "midi": 65, "chord": "G"},
			{"beat": 17.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 18.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 19.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 20.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
		# Part 2: Waltz Accompaniment / Harmony
		"p2_easy": [
			{"beat": 0.0, "dur": 3.0, "midi": 60, "chord": "C"},
			{"beat": 3.0, "dur": 3.0, "midi": 67, "chord": "G"},
			{"beat": 6.0, "dur": 3.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 3.0, "midi": 65, "chord": "F"},
			{"beat": 12.0, "dur": 3.0, "midi": 60, "chord": "C"},
			{"beat": 15.0, "dur": 3.0, "midi": 67, "chord": "G"},
			{"beat": 18.0, "dur": 3.0, "midi": 60, "chord": "C"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 1.5, "midi": 60, "chord": "C"},
			{"beat": 1.5, "dur": 1.5, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 1.5, "midi": 67, "chord": "G"},
			{"beat": 4.5, "dur": 1.5, "midi": 62, "chord": "G"},
			{"beat": 6.0, "dur": 1.5, "midi": 69, "chord": "Am"},
			{"beat": 7.5, "dur": 1.5, "midi": 64, "chord": "Am"},
			{"beat": 9.0, "dur": 1.5, "midi": 65, "chord": "F"},
			{"beat": 10.5, "dur": 1.5, "midi": 69, "chord": "F"},
			{"beat": 12.0, "dur": 1.5, "midi": 60, "chord": "C"},
			{"beat": 13.5, "dur": 1.5, "midi": 64, "chord": "C"},
			{"beat": 15.0, "dur": 1.5, "midi": 67, "chord": "G"},
			{"beat": 16.5, "dur": 1.5, "midi": 71, "chord": "G"},
			{"beat": 18.0, "dur": 1.5, "midi": 60, "chord": "C"},
			{"beat": 19.5, "dur": 1.5, "midi": 67, "chord": "G"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 5.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 6.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 7.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 11.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 12.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 13.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 14.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 15.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 16.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 17.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 18.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 19.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 20.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 21.0, "dur": 3.0, "midi": 60, "chord": "C"},
		],
	},
	{
		"id": "twinkle_harmony",
		"title": "Twinkle Twinkle Harmony",
		"subtitle": "4/4 Classic Duet (C Major)",
		"bpm": 92,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": false,
		"chords_preview": ["C", "F", "C", "G", "C"],
		"p1_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "F"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 13.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 5.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 6.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 7.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 13.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_easy": [
			{"beat": 0.0, "dur": 4.0, "midi": 60, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 6.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 6.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 7.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 13.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
	},
	{
		"id": "ode_to_joy",
		"title": "Ode to Joy Duet",
		"subtitle": "Beethoven Melody & Counter-Harmony",
		"bpm": 98,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": false,
		"chords_preview": ["C", "G", "C", "G", "C"],
		"p1_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 6.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 8.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 65, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 5.0, "dur": 1.0, "midi": 65, "chord": "G"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 7.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 9.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 10.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.5, "midi": 64, "chord": "C"},
			{"beat": 13.5, "dur": 0.5, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 62, "chord": "G"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 5.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 7.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 9.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 10.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 12.0, "dur": 1.5, "midi": 62, "chord": "G"},
			{"beat": 13.5, "dur": 0.5, "midi": 60, "chord": "C"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_easy": [
			{"beat": 0.0, "dur": 4.0, "midi": 60, "chord": "C"},
			{"beat": 4.0, "dur": 4.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 4.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 5.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 6.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 7.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 9.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 10.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 11.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 12.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 13.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
	},
	{
		"id": "canon_in_c",
		"title": "Sunny Canon in C",
		"subtitle": "Flowing Melody & Classic Ostinato",
		"bpm": 88,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": false,
		"chords_preview": ["C", "G", "Am", "Em", "F", "C", "F", "G"],
		"p1_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 72, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 71, "chord": "G"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "Em"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 14.0, "dur": 2.0, "midi": 67, "chord": "G"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 67, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 13.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 14.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 15.0, "dur": 1.0, "midi": 71, "chord": "G"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 74, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 72, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 67, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 13.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 14.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 15.0, "dur": 1.0, "midi": 72, "chord": "C"},
		],
		"p2_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 14.0, "dur": 2.0, "midi": 67, "chord": "G"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 67, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 60, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 13.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 14.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 15.0, "dur": 1.0, "midi": 62, "chord": "G"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 3.0, "dur": 1.0, "midi": 71, "chord": "G"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 72, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 13.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 14.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 15.0, "dur": 1.0, "midi": 62, "chord": "G"},
		],
	},
	{
		"id": "sakura_duet",
		"title": "Sakura Blossom Duet (Japan)",
		"subtitle": "Japanese Hirajoshi 2-Part Harmony",
		"bpm": 82,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": false,
		"chords_preview": ["Am", "Em", "F", "Dm", "Em"],
		"p1_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 2.0, "dur": 2.0, "midi": 71, "chord": "Em"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 71, "chord": "Em"},
			{"beat": 8.0, "dur": 2.0, "midi": 72, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 12.0, "dur": 2.0, "midi": 65, "chord": "Dm"},
			{"beat": 14.0, "dur": 2.0, "midi": 64, "chord": "Em"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 1.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 2.0, "dur": 2.0, "midi": 71, "chord": "Em"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 71, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 10.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 11.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 12.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 13.0, "dur": 1.0, "midi": 65, "chord": "Dm"},
			{"beat": 14.0, "dur": 2.0, "midi": 64, "chord": "Em"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 1.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 2.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 3.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 10.0, "dur": 1.0, "midi": 72, "chord": "F"},
			{"beat": 11.0, "dur": 1.0, "midi": 71, "chord": "Em"},
			{"beat": 12.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 13.0, "dur": 1.0, "midi": 65, "chord": "Dm"},
			{"beat": 14.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 15.0, "dur": 1.0, "midi": 60, "chord": "Am"},
		],
		"p2_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 64, "chord": "Am"},
			{"beat": 2.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 4.0, "dur": 2.0, "midi": 60, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 12.0, "dur": 2.0, "midi": 62, "chord": "Dm"},
			{"beat": 14.0, "dur": 2.0, "midi": 64, "chord": "Em"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "Am"},
			{"beat": 2.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 4.0, "dur": 2.0, "midi": 60, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 8.0, "dur": 2.0, "midi": 65, "chord": "F"},
			{"beat": 10.0, "dur": 2.0, "midi": 64, "chord": "Em"},
			{"beat": 12.0, "dur": 2.0, "midi": 62, "chord": "Dm"},
			{"beat": 14.0, "dur": 2.0, "midi": 59, "chord": "Em"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "Am"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 2.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 3.0, "dur": 1.0, "midi": 59, "chord": "Em"},
			{"beat": 4.0, "dur": 1.0, "midi": 60, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 7.0, "dur": 1.0, "midi": 59, "chord": "Em"},
			{"beat": 8.0, "dur": 1.0, "midi": 65, "chord": "F"},
			{"beat": 9.0, "dur": 1.0, "midi": 69, "chord": "F"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "Em"},
			{"beat": 11.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 12.0, "dur": 1.0, "midi": 62, "chord": "Dm"},
			{"beat": 13.0, "dur": 1.0, "midi": 65, "chord": "Dm"},
			{"beat": 14.0, "dur": 2.0, "midi": 64, "chord": "Em"},
		],
	},
	{
		"id": "jasmine_duet",
		"title": "Jasmine Flower Duet (China)",
		"subtitle": "Chinese Gong Pentatonic Dizi/Flute Duet",
		"bpm": 88,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": false,
		"chords_preview": ["C", "Am", "G", "C"],
		"p1_easy": [
			{"beat": 0.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 67, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 72, "chord": "C"},
			{"beat": 6.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 8.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 10.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 12.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p1_medium": [
			{"beat": 0.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 3.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 5.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 12.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 13.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p1_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 3.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 74, "chord": "G"},
			{"beat": 5.0, "dur": 1.0, "midi": 72, "chord": "C"},
			{"beat": 6.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 7.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 10.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 12.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 13.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_easy": [
			{"beat": 0.0, "dur": 4.0, "midi": 60, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 10.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_medium": [
			{"beat": 0.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 2.0, "dur": 2.0, "midi": 64, "chord": "C"},
			{"beat": 4.0, "dur": 2.0, "midi": 69, "chord": "Am"},
			{"beat": 6.0, "dur": 2.0, "midi": 67, "chord": "G"},
			{"beat": 8.0, "dur": 2.0, "midi": 64, "chord": "Am"},
			{"beat": 10.0, "dur": 2.0, "midi": 60, "chord": "C"},
			{"beat": 12.0, "dur": 2.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
		"p2_hard": [
			{"beat": 0.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 1.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 2.0, "dur": 1.0, "midi": 67, "chord": "C"},
			{"beat": 3.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 4.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 5.0, "dur": 1.0, "midi": 64, "chord": "Am"},
			{"beat": 6.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 7.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 8.0, "dur": 1.0, "midi": 69, "chord": "Am"},
			{"beat": 9.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 10.0, "dur": 1.0, "midi": 60, "chord": "C"},
			{"beat": 11.0, "dur": 1.0, "midi": 64, "chord": "C"},
			{"beat": 12.0, "dur": 1.0, "midi": 67, "chord": "G"},
			{"beat": 13.0, "dur": 1.0, "midi": 62, "chord": "G"},
			{"beat": 14.0, "dur": 2.0, "midi": 60, "chord": "C"},
		],
	},
	{
		"id": "free_jam",
		"title": "Free Jam Duet",
		"subtitle": "Improvise on Any Two Instruments!",
		"bpm": 96,
		"beats_per_bar": 4,
		"total_beats": 16.0,
		"is_free_jam": true,
		"chords_preview": ["C", "G", "Am", "F"],
		"p1_easy": [],
		"p1_medium": [],
		"p1_hard": [],
		"p2_easy": [],
		"p2_medium": [],
		"p2_hard": [],
	},
]


static func get_song(song_id: String) -> Dictionary:
	for s in SONGS:
		if str(s["id"]) == song_id:
			return s
	return SONGS[0]


static func get_difficulty_info(diff_id: String) -> Dictionary:
	return DIFFICULTIES.get(diff_id, DIFFICULTIES["medium"])


static func adapt_midi_for_instrument(midi: int, instrument_id: String) -> int:
	var m := midi
	match instrument_id:
		MusicTheory.INSTRUMENT_CELLO:
			while m > 60:
				m -= 12
			while m < 38:
				m += 12
		MusicTheory.INSTRUMENT_GUITAR:
			while m > 64:
				m -= 12
			while m < 40:
				m += 12
		MusicTheory.INSTRUMENT_UKULELE:
			while m > 74:
				m -= 12
			while m < 60:
				m += 12
		MusicTheory.INSTRUMENT_VIOLIN:
			while m < 55:
				m += 12
			while m > 79:
				m -= 12
		MusicTheory.INSTRUMENT_FLUTE:
			while m < 62:
				m += 12
			while m > 84:
				m -= 12
		MusicTheory.INSTRUMENT_DIZI:
			while m < 69:
				m += 12
			while m > 86:
				m -= 12
		MusicTheory.INSTRUMENT_TRUMPET:
			while m < 58:
				m += 12
			while m > 77:
				m -= 12
		MusicTheory.INSTRUMENT_VOICE:
			while m > 72:
				m -= 12
			while m < 60:
				m += 12
		_:
			# Piano half-screen keyboard spans G3 (55) .. E5 (76) (~2 octaves)
			while m > 76:
				m -= 12
			while m < 55:
				m += 12
	return m


static func is_chord_instrument(instrument_id: String) -> bool:
	return (
		instrument_id == MusicTheory.INSTRUMENT_GUITAR
		or instrument_id == MusicTheory.INSTRUMENT_UKULELE
	)


static func build_part_events(
	song_id: String,
	player_num: int,
	difficulty: String,
	instrument_id: String
) -> Array[Dictionary]:
	var song := get_song(song_id)
	var diff_key := difficulty if DIFFICULTIES.has(difficulty) else "medium"
	var field := "p%d_%s" % [1 if player_num == 1 else 2, diff_key]
	var raw: Array = song.get(field, [])
	var out: Array[Dictionary] = []
	var use_chord_label := is_chord_instrument(instrument_id)
	for item in raw:
		var base_midi := int(item.get("midi", 60))
		var adapted := adapt_midi_for_instrument(base_midi, instrument_id)
		var ch := str(item.get("chord", "C"))
		var lbl := ch if use_chord_label else MusicTheory.midi_to_full_name(adapted)
		out.append({
			"beat": float(item.get("beat", 0.0)),
			"dur": float(item.get("dur", 1.0)),
			"midi": adapted,
			"chord": ch,
			"label": lbl,
			"hit": false,
			"missed": false,
			"guide_played": false,
		})
	return out
