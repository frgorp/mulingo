class_name PopSongCatalog
extends RefCounted

# Full Multi-Section Pop Song Blueprints (Verse -> Pre-Chorus -> Chorus)
# built around the real-world chord formulas, grooves, and syncopated pop melodies
# that unlock hundreds of pop hits!
# Every song is authored in Key of C (transposable to ANY key with automatic Capo guidance
# and transposed key signatures + syncopated melody_events with beamed eighths, rests & ties!).

const MAJOR_KEYS_BY_PC := ["C", "Db", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
const MINOR_KEYS_BY_PC := ["Cm", "C#m", "Dm", "Ebm", "Em", "Fm", "F#m", "Gm", "Abm", "Am", "Bbm", "Bm"]

const SONGS := [
	{
		"id": "starlight_anthem",
		"title": "Starlight Anthem",
		"vibe": "Stadium Pop Hit (I – V – vi – IV)",
		"bpm": 106,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove_id": "pop_four",
		"tip": "The world's most famous 4-chord pop progression! Used in hundreds of pop choruses!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{
						"chord": "C", "roman": "I", "melody": [64, 64, 67, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 64},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 0.5, "midi": 67},
							{"beat": 2.5, "beats": 0.5, "midi": 64},
							{"beat": 3.0, "beats": 0.5, "midi": 64, "tied_to_next": true},
							{"beat": 3.5, "beats": 0.5, "midi": 64},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [62, 62, 67, 62],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 62},
							{"beat": 1.0, "beats": 0.5, "midi": 62},
							{"beat": 1.5, "beats": 0.5, "midi": 67},
							{"beat": 2.0, "beats": 1.0, "midi": 62},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "Am", "roman": "vi", "melody": [64, 64, 69, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 64},
							{"beat": 0.5, "beats": 0.5, "midi": 64},
							{"beat": 1.0, "beats": 1.5, "midi": 69},
							{"beat": 2.5, "beats": 0.5, "midi": 67},
							{"beat": 3.0, "beats": 1.0, "midi": 67},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [65, 65, 64, 60],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 65},
							{"beat": 1.0, "beats": 0.5, "midi": 65},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 1.5, "midi": 60},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
				],
			},
			{
				"id": "prechorus",
				"name": "Pre-Chorus",
				"bars": [
					{
						"chord": "Dm", "roman": "ii", "melody": [65, 69, 65, 62],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 65},
							{"beat": 0.5, "beats": 0.5, "midi": 69},
							{"beat": 1.0, "beats": 1.0, "midi": 69},
							{"beat": 2.0, "beats": 0.5, "midi": 65},
							{"beat": 2.5, "beats": 1.5, "midi": 62},
						],
					},
					{
						"chord": "Am", "roman": "vi", "melody": [64, 69, 67, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 64},
							{"beat": 0.5, "beats": 0.5, "midi": 69},
							{"beat": 1.0, "beats": 1.5, "midi": 67},
							{"beat": 2.5, "beats": 0.5, "midi": 64},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [65, 69, 72, 69],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 65},
							{"beat": 0.5, "beats": 0.5, "midi": 69},
							{"beat": 1.0, "beats": 1.0, "midi": 72},
							{"beat": 2.0, "beats": 0.5, "midi": 72},
							{"beat": 2.5, "beats": 0.5, "midi": 69},
							{"beat": 3.0, "beats": 1.0, "midi": 69},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [67, 71, 74, 71],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 67},
							{"beat": 0.5, "beats": 0.5, "midi": 71},
							{"beat": 1.0, "beats": 1.5, "midi": 74},
							{"beat": 2.5, "beats": 0.5, "midi": 71},
							{"beat": 3.0, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 3.5, "beats": 0.5, "midi": 72, "tied_to_next": true},
						],
					},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{
						"chord": "C", "roman": "I", "melody": [72, 72, 74, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 72},
							{"beat": 1.5, "beats": 0.5, "midi": 72},
							{"beat": 2.0, "beats": 0.5, "midi": 74},
							{"beat": 2.5, "beats": 0.5, "midi": 72},
							{"beat": 3.0, "beats": 1.0, "midi": 72},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [71, 71, 74, 71],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 71},
							{"beat": 1.5, "beats": 0.5, "midi": 71},
							{"beat": 2.0, "beats": 0.5, "midi": 74},
							{"beat": 2.5, "beats": 0.5, "midi": 71},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "Am", "roman": "vi", "melody": [69, 69, 72, 69],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 69},
							{"beat": 0.5, "beats": 0.5, "midi": 69},
							{"beat": 1.0, "beats": 1.5, "midi": 72},
							{"beat": 2.5, "beats": 0.5, "midi": 69},
							{"beat": 3.0, "beats": 1.0, "midi": 69},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [69, 67, 65, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 69},
							{"beat": 0.5, "beats": 0.5, "midi": 67},
							{"beat": 1.0, "beats": 1.0, "midi": 65},
							{"beat": 2.0, "beats": 1.5, "midi": 64},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
				],
			},
		],
	},
	{
		"id": "seaside_summer",
		"title": "Seaside Summer",
		"vibe": "Acoustic Island Pop (Island Strum D-D-U-U-D-U)",
		"bpm": 98,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove_id": "island_strum",
		"tip": "Master the Island Strum on C – G – Am – Fmaj7 to unlock countless acoustic & ukulele pop hits!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{
						"chord": "C", "roman": "I", "melody": [64, 67, 64, 60],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 64},
							{"beat": 1.0, "beats": 0.5, "midi": 67},
							{"beat": 1.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
							{"beat": 2.0, "beats": 0.5, "midi": 64},
							{"beat": 2.5, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 3.0, "beats": 1.0, "midi": 60},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [62, 67, 62, 59],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 62},
							{"beat": 1.5, "beats": 0.5, "midi": 67},
							{"beat": 2.0, "beats": 0.5, "midi": 62},
							{"beat": 2.5, "beats": 0.5, "midi": 59},
							{"beat": 3.0, "beats": 1.0, "midi": 59},
						],
					},
					{
						"chord": "Am7", "roman": "vi7", "melody": [64, 67, 69, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 64},
							{"beat": 0.5, "beats": 0.5, "midi": 67},
							{"beat": 1.0, "beats": 1.5, "midi": 69},
							{"beat": 2.5, "beats": 0.5, "midi": 67},
							{"beat": 3.0, "beats": 0.5, "midi": 67},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "Fmaj7", "roman": "IVmaj7", "melody": [64, 65, 69, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 64},
							{"beat": 0.5, "beats": 0.5, "midi": 65},
							{"beat": 1.0, "beats": 1.0, "midi": 69},
							{"beat": 2.0, "beats": 1.5, "midi": 67},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{
						"chord": "Cadd9", "roman": "Iadd9", "melody": [74, 72, 67, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 74},
							{"beat": 1.5, "beats": 0.5, "midi": 72},
							{"beat": 2.0, "beats": 0.5, "midi": 67},
							{"beat": 2.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
							{"beat": 3.0, "beats": 1.0, "midi": 64},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [71, 69, 67, 62],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 71},
							{"beat": 0.5, "beats": 0.5, "midi": 69},
							{"beat": 1.0, "beats": 1.5, "midi": 67},
							{"beat": 2.5, "beats": 0.5, "midi": 62},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "Am", "roman": "vi", "melody": [72, 69, 64, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 72},
							{"beat": 1.0, "beats": 0.5, "midi": 69},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 2.5, "beats": 0.5, "midi": 67},
							{"beat": 3.0, "beats": 1.0, "midi": 67},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [69, 65, 64, 60],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 69},
							{"beat": 0.5, "beats": 0.5, "midi": 65},
							{"beat": 1.0, "beats": 1.0, "midi": 64},
							{"beat": 2.0, "beats": 2.0, "midi": 60},
						],
					},
				],
			},
		],
	},
	{
		"id": "sunset_boulevard",
		"title": "Sunset Boulevard",
		"vibe": "Emotional Pop Ballad (vi – IV – I – V)",
		"bpm": 82,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove_id": "ballad_pulse",
		"tip": "Starting on the Minor vi chord creates that dramatic, emotional modern pop ballad feel!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{
						"chord": "Am", "roman": "vi", "melody": [69, 64, 67, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 69},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 1.0, "midi": 67},
							{"beat": 3.0, "beats": 0.5, "midi": 64, "tied_to_next": true},
							{"beat": 3.5, "beats": 0.5, "midi": 64},
						],
					},
					{
						"chord": "Fmaj7", "roman": "IVmaj7", "melody": [69, 65, 64, 60],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 69},
							{"beat": 1.0, "beats": 0.5, "midi": 65},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 1.0, "midi": 60},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "C", "roman": "I", "melody": [67, 64, 62, 60],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 0.5, "beats": 0.5, "midi": 67},
							{"beat": 1.0, "beats": 1.0, "midi": 64},
							{"beat": 2.0, "beats": 0.5, "midi": 62},
							{"beat": 2.5, "beats": 1.5, "midi": 60},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [67, 62, 64, 62],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 67},
							{"beat": 1.5, "beats": 0.5, "midi": 62},
							{"beat": 2.0, "beats": 0.5, "midi": 64},
							{"beat": 2.5, "beats": 0.5, "midi": 62},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{
						"chord": "Am", "roman": "vi", "melody": [72, 72, 71, 69],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 72},
							{"beat": 1.0, "beats": 0.5, "midi": 72},
							{"beat": 1.5, "beats": 0.5, "midi": 71, "tied_to_next": true},
							{"beat": 2.0, "beats": 1.0, "midi": 71},
							{"beat": 3.0, "beats": 1.0, "midi": 69},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [72, 72, 69, 65],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 72},
							{"beat": 1.5, "beats": 0.5, "midi": 72},
							{"beat": 2.0, "beats": 1.0, "midi": 69},
							{"beat": 3.0, "beats": 0.5, "midi": 65},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "C", "roman": "I", "melody": [72, 74, 76, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 72},
							{"beat": 0.5, "beats": 0.5, "midi": 74},
							{"beat": 1.0, "beats": 1.5, "midi": 76},
							{"beat": 2.5, "beats": 0.5, "midi": 72},
							{"beat": 3.0, "beats": 1.0, "midi": 72},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [74, 71, 69, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 74},
							{"beat": 1.0, "beats": 0.5, "midi": 71},
							{"beat": 1.5, "beats": 0.5, "midi": 69},
							{"beat": 2.0, "beats": 2.0, "midi": 67},
						],
					},
				],
			},
		],
	},
	{
		"id": "neon_dancefloor",
		"title": "Neon Dancefloor",
		"vibe": "Upbeat Synth-Pop (I – vi – IV – V)",
		"bpm": 114,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove_id": "upbeat_bounce",
		"tip": "The timeless doo-wop & retro-pop groove — super fun on piano, guitar, ukulele, or strings!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{
						"chord": "C", "roman": "I", "melody": [67, 64, 67, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 67},
							{"beat": 0.5, "beats": 0.5, "midi": 64},
							{"beat": 1.0, "beats": 0.5, "midi": 67},
							{"beat": 1.5, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 2.0, "beats": 0.5, "midi": 67},
							{"beat": 2.5, "beats": 1.5, "midi": 72},
						],
					},
					{
						"chord": "Am", "roman": "vi", "melody": [69, 64, 69, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 69},
							{"beat": 0.5, "beats": 0.5, "midi": 64},
							{"beat": 1.0, "beats": 0.5, "midi": 69},
							{"beat": 1.5, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 2.0, "beats": 1.0, "midi": 69},
							{"beat": 3.0, "beats": 1.0, "midi": 72},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [69, 65, 69, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 69},
							{"beat": 0.5, "beats": 0.5, "midi": 65},
							{"beat": 1.0, "beats": 1.0, "midi": 69},
							{"beat": 2.0, "beats": 0.5, "midi": 69},
							{"beat": 2.5, "beats": 0.5, "midi": 72, "tied_to_next": true},
							{"beat": 3.0, "beats": 1.0, "midi": 72},
						],
					},
					{
						"chord": "G7", "roman": "V7", "melody": [71, 67, 71, 74],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 71},
							{"beat": 0.5, "beats": 0.5, "midi": 67},
							{"beat": 1.0, "beats": 1.0, "midi": 71},
							{"beat": 2.0, "beats": 1.5, "midi": 74},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{
						"chord": "C", "roman": "I", "melody": [76, 74, 72, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 76},
							{"beat": 0.5, "beats": 0.5, "midi": 74},
							{"beat": 1.0, "beats": 0.5, "midi": 72},
							{"beat": 1.5, "beats": 0.5, "midi": 72},
							{"beat": 2.0, "beats": 1.5, "midi": 67},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "Am7", "roman": "vi7", "melody": [76, 74, 72, 69],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 76},
							{"beat": 0.5, "beats": 0.5, "midi": 74},
							{"beat": 1.0, "beats": 1.0, "midi": 72},
							{"beat": 2.0, "beats": 0.5, "midi": 69, "tied_to_next": true},
							{"beat": 2.5, "beats": 1.5, "midi": 69},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [72, 74, 76, 72],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 72},
							{"beat": 0.5, "beats": 0.5, "midi": 74},
							{"beat": 1.0, "beats": 1.5, "midi": 76},
							{"beat": 2.5, "beats": 0.5, "midi": 72},
							{"beat": 3.0, "beats": 1.0, "midi": 72},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [74, 74, 71, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 74},
							{"beat": 0.5, "beats": 0.5, "midi": 74},
							{"beat": 1.0, "beats": 1.0, "midi": 71},
							{"beat": 2.0, "beats": 1.5, "midi": 67},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
				],
			},
		],
	},
	{
		"id": "midnight_rain",
		"title": "Midnight Rain",
		"vibe": "Indie Acoustic Pop (vi – V – IV – V)",
		"bpm": 92,
		"beats_per_bar": 4,
		"key_signature": "C",
		"time_signature": "4/4",
		"groove_id": "island_strum",
		"tip": "Stepping smoothly down from Am -> G -> F -> G gives an effortless indie-pop lift!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{
						"chord": "Am", "roman": "vi", "melody": [64, 69, 67, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": -1, "is_rest": true},
							{"beat": 0.5, "beats": 0.5, "midi": 64},
							{"beat": 1.0, "beats": 1.5, "midi": 69},
							{"beat": 2.5, "beats": 0.5, "midi": 67},
							{"beat": 3.0, "beats": 1.0, "midi": 64},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [62, 67, 64, 62],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 62},
							{"beat": 1.0, "beats": 0.5, "midi": 67},
							{"beat": 1.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
							{"beat": 2.0, "beats": 1.0, "midi": 64},
							{"beat": 3.0, "beats": 1.0, "midi": 62},
						],
					},
					{
						"chord": "Fmaj7", "roman": "IVmaj7", "melody": [60, 64, 65, 64],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 60},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 0.5, "midi": 65},
							{"beat": 2.5, "beats": 0.5, "midi": 64},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [62, 67, 71, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 62},
							{"beat": 0.5, "beats": 0.5, "midi": 67},
							{"beat": 1.0, "beats": 1.5, "midi": 71},
							{"beat": 2.5, "beats": 1.5, "midi": 67},
						],
					},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{
						"chord": "Am7", "roman": "vi7", "melody": [72, 69, 67, 69],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 72},
							{"beat": 1.5, "beats": 0.5, "midi": 69},
							{"beat": 2.0, "beats": 0.5, "midi": 67},
							{"beat": 2.5, "beats": 0.5, "midi": 69, "tied_to_next": true},
							{"beat": 3.0, "beats": 1.0, "midi": 69},
						],
					},
					{
						"chord": "Em7", "roman": "iii7", "melody": [71, 67, 64, 67],
						"melody_events": [
							{"beat": 0.0, "beats": 1.5, "midi": 71},
							{"beat": 1.5, "beats": 0.5, "midi": 67},
							{"beat": 2.0, "beats": 0.5, "midi": 64},
							{"beat": 2.5, "beats": 0.5, "midi": 67},
							{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "F", "roman": "IV", "melody": [69, 65, 64, 65],
						"melody_events": [
							{"beat": 0.0, "beats": 1.0, "midi": 69},
							{"beat": 1.0, "beats": 0.5, "midi": 65},
							{"beat": 1.5, "beats": 0.5, "midi": 64},
							{"beat": 2.0, "beats": 1.5, "midi": 65},
							{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
						],
					},
					{
						"chord": "G", "roman": "V", "melody": [67, 71, 74, 71],
						"melody_events": [
							{"beat": 0.0, "beats": 0.5, "midi": 67},
							{"beat": 0.5, "beats": 0.5, "midi": 71},
							{"beat": 1.0, "beats": 1.0, "midi": 74},
							{"beat": 2.0, "beats": 2.0, "midi": 71},
						],
					},
				],
			},
		],
	},
]


static func get_song(song_id: String) -> Dictionary:
	for s in SONGS:
		if str(s["id"]) == song_id:
			return s
	return SONGS[0]


static func get_transposed_key_signature(base_key: String, transpose_semis: int) -> String:
	var clean: String = base_key.strip_edges()
	if clean.is_empty():
		clean = "C"
	var is_minor: bool = clean.ends_with("m")
	var root_part: String = clean.substr(0, clean.length() - 1) if is_minor else clean
	var pc_map: Dictionary = {
		"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
		"F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11,
	}
	var base_pc: int = int(pc_map.get(root_part, 0))
	var new_pc: int = posmod(base_pc + transpose_semis, 12)
	return str(MINOR_KEYS_BY_PC[new_pc]) if is_minor else str(MAJOR_KEYS_BY_PC[new_pc])


# Flattens the selected song (or a single looped section) into transposed playable bars!
# 100% backward-compatible ("melody": Array[int] preserved) + transposed syncopated
# "melody_events" (preserving rests, ties & beamed eighths) + "transposed_key_signature"!
static func build_chart(song_id: String, transpose_semis: int = 0, section_filter: String = "all") -> Array[Dictionary]:
	var song: Dictionary = get_song(song_id)
	var base_key: String = str(song.get("key_signature", "C"))
	var transposed_key: String = get_transposed_key_signature(base_key, transpose_semis)
	var out: Array[Dictionary] = []

	for raw_sec in song.get("sections", []):
		var sec: Dictionary = raw_sec
		var sec_id: String = str(sec["id"])
		if section_filter != "all" and sec_id != section_filter:
			continue
		var sec_name: String = str(sec["name"])
		for raw_bar in sec.get("bars", []):
			var bar: Dictionary = raw_bar
			var base_chord: String = str(bar["chord"])
			var display_chord: String = MusicTheory.transpose_chord_symbol(base_chord, transpose_semis)
			var mel: Array[int] = []
			for m in bar.get("melody", []):
				mel.append(int(m) + transpose_semis)

			var mel_events: Array[Dictionary] = []
			var raw_events: Array = bar.get("melody_events", [])
			if not raw_events.is_empty():
				var beat_cursor: float = 0.0
				for raw_ev in raw_events:
					var ev: Dictionary = raw_ev
					var ev_beat: float = float(ev["beat"]) if ev.has("beat") else beat_cursor
					var dur: float = float(ev.get("beats", ev.get("dur", 1.0)))
					var is_rest: bool = bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0
					var ev_midi: int = -1 if is_rest else (int(ev["midi"]) + transpose_semis)
					mel_events.append({
						"beat": ev_beat,
						"beats": dur,
						"dur": dur,
						"midi": ev_midi,
						"is_rest": is_rest,
						"tied_to_next": false if is_rest else bool(ev.get("tied_to_next", false)),
						"chord": display_chord,
					})
					beat_cursor = ev_beat + dur
			else:
				for i in range(mel.size()):
					mel_events.append({
						"beat": float(i),
						"beats": 1.0,
						"dur": 1.0,
						"midi": mel[i],
						"is_rest": false,
						"tied_to_next": false,
						"chord": display_chord,
					})

			out.append({
				"section_id": sec_id,
				"section_name": sec_name,
				"base_chord": base_chord,
				"chord": display_chord,
				"roman": str(bar["roman"]),
				"melody": mel,
				"melody_events": mel_events,
				"transposed_key_signature": transposed_key,
				"hit": false,
			})
	return out


# Convenience helper: flattens all bars' transposed syncopated melody_events with global beats & bar indices!
static func build_melody_events(song_id: String, transpose_semis: int = 0, section_filter: String = "all") -> Array[Dictionary]:
	var chart: Array[Dictionary] = build_chart(song_id, transpose_semis, section_filter)
	var out: Array[Dictionary] = []
	for bar_i in range(chart.size()):
		var bar: Dictionary = chart[bar_i]
		var bar_offset: float = float(bar_i * 4)
		var evs: Array = bar.get("melody_events", [])
		for raw_ev in evs:
			var ev: Dictionary = raw_ev
			var is_rest: bool = bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0
			var mv: int = -1 if is_rest else int(ev["midi"])
			out.append({
				"beat": bar_offset + float(ev.get("beat", 0.0)),
				"beats": float(ev.get("beats", 1.0)),
				"dur": float(ev.get("dur", ev.get("beats", 1.0))),
				"midi": mv,
				"is_rest": is_rest,
				"tied_to_next": false if is_rest else bool(ev.get("tied_to_next", false)),
				"chord": str(ev.get("chord", bar.get("chord", "C"))),
				"bar": bar_i,
				"label": "Rest" if is_rest else MusicTheory.midi_to_full_name(mv),
				"hit": false,
				"missed": false,
			})
	return out
