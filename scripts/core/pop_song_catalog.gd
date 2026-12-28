class_name PopSongCatalog
extends RefCounted

# Full Multi-Section Pop Song Blueprints (Verse -> Pre-Chorus -> Chorus)
# built around the real-world chord formulas, grooves, and melodies that unlock hundreds of pop hits!
# Every song is authored in Key of C (transposable to ANY key with automatic Capo guidance!).

const SONGS := [
	{
		"id": "starlight_anthem",
		"title": "Starlight Anthem",
		"vibe": "Stadium Pop Hit (I – V – vi – IV)",
		"bpm": 106,
		"groove_id": "pop_four",
		"tip": "The world's most famous 4-chord pop progression! Used in hundreds of pop choruses!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{"chord": "C", "roman": "I", "melody": [64, 64, 67, 64]},
					{"chord": "G", "roman": "V", "melody": [62, 62, 67, 62]},
					{"chord": "Am", "roman": "vi", "melody": [64, 64, 69, 67]},
					{"chord": "F", "roman": "IV", "melody": [65, 65, 64, 60]},
				],
			},
			{
				"id": "prechorus",
				"name": "Pre-Chorus",
				"bars": [
					{"chord": "Dm", "roman": "ii", "melody": [65, 69, 65, 62]},
					{"chord": "Am", "roman": "vi", "melody": [64, 69, 67, 64]},
					{"chord": "F", "roman": "IV", "melody": [65, 69, 72, 69]},
					{"chord": "G", "roman": "V", "melody": [67, 71, 74, 71]},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{"chord": "C", "roman": "I", "melody": [72, 72, 74, 72]},
					{"chord": "G", "roman": "V", "melody": [71, 71, 74, 71]},
					{"chord": "Am", "roman": "vi", "melody": [69, 69, 72, 69]},
					{"chord": "F", "roman": "IV", "melody": [69, 67, 65, 64]},
				],
			},
		],
	},
	{
		"id": "seaside_summer",
		"title": "Seaside Summer",
		"vibe": "Acoustic Island Pop (Island Strum D-D-U-U-D-U)",
		"bpm": 98,
		"groove_id": "island_strum",
		"tip": "Master the Island Strum on C – G – Am – Fmaj7 to unlock countless acoustic & ukulele pop hits!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{"chord": "C", "roman": "I", "melody": [64, 67, 64, 60]},
					{"chord": "G", "roman": "V", "melody": [62, 67, 62, 59]},
					{"chord": "Am7", "roman": "vi7", "melody": [64, 67, 69, 67]},
					{"chord": "Fmaj7", "roman": "IVmaj7", "melody": [64, 65, 69, 67]},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{"chord": "Cadd9", "roman": "Iadd9", "melody": [74, 72, 67, 64]},
					{"chord": "G", "roman": "V", "melody": [71, 69, 67, 62]},
					{"chord": "Am", "roman": "vi", "melody": [72, 69, 64, 67]},
					{"chord": "F", "roman": "IV", "melody": [69, 65, 64, 60]},
				],
			},
		],
	},
	{
		"id": "sunset_boulevard",
		"title": "Sunset Boulevard",
		"vibe": "Emotional Pop Ballad (vi – IV – I – V)",
		"bpm": 82,
		"groove_id": "ballad_pulse",
		"tip": "Starting on the Minor vi chord creates that dramatic, emotional modern pop ballad feel!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{"chord": "Am", "roman": "vi", "melody": [69, 64, 67, 64]},
					{"chord": "Fmaj7", "roman": "IVmaj7", "melody": [69, 65, 64, 60]},
					{"chord": "C", "roman": "I", "melody": [67, 64, 62, 60]},
					{"chord": "G", "roman": "V", "melody": [67, 62, 64, 62]},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{"chord": "Am", "roman": "vi", "melody": [72, 72, 71, 69]},
					{"chord": "F", "roman": "IV", "melody": [72, 72, 69, 65]},
					{"chord": "C", "roman": "I", "melody": [72, 74, 76, 72]},
					{"chord": "G", "roman": "V", "melody": [74, 71, 69, 67]},
				],
			},
		],
	},
	{
		"id": "neon_dancefloor",
		"title": "Neon Dancefloor",
		"vibe": "Upbeat Synth-Pop (I – vi – IV – V)",
		"bpm": 114,
		"groove_id": "upbeat_bounce",
		"tip": "The timeless doo-wop & retro-pop groove — super fun on piano, guitar, ukulele, or strings!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{"chord": "C", "roman": "I", "melody": [67, 64, 67, 72]},
					{"chord": "Am", "roman": "vi", "melody": [69, 64, 69, 72]},
					{"chord": "F", "roman": "IV", "melody": [69, 65, 69, 72]},
					{"chord": "G7", "roman": "V7", "melody": [71, 67, 71, 74]},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{"chord": "C", "roman": "I", "melody": [76, 74, 72, 67]},
					{"chord": "Am7", "roman": "vi7", "melody": [76, 74, 72, 69]},
					{"chord": "F", "roman": "IV", "melody": [72, 74, 76, 72]},
					{"chord": "G", "roman": "V", "melody": [74, 74, 71, 67]},
				],
			},
		],
	},
	{
		"id": "midnight_rain",
		"title": "Midnight Rain",
		"vibe": "Indie Acoustic Pop (vi – V – IV – V)",
		"bpm": 92,
		"groove_id": "island_strum",
		"tip": "Stepping smoothly down from Am -> G -> F -> G gives an effortless indie-pop lift!",
		"sections": [
			{
				"id": "verse",
				"name": "Verse",
				"bars": [
					{"chord": "Am", "roman": "vi", "melody": [64, 69, 67, 64]},
					{"chord": "G", "roman": "V", "melody": [62, 67, 64, 62]},
					{"chord": "Fmaj7", "roman": "IVmaj7", "melody": [60, 64, 65, 64]},
					{"chord": "G", "roman": "V", "melody": [62, 67, 71, 67]},
				],
			},
			{
				"id": "chorus",
				"name": "Chorus",
				"bars": [
					{"chord": "Am7", "roman": "vi7", "melody": [72, 69, 67, 69]},
					{"chord": "Em7", "roman": "iii7", "melody": [71, 67, 64, 67]},
					{"chord": "F", "roman": "IV", "melody": [69, 65, 64, 65]},
					{"chord": "G", "roman": "V", "melody": [67, 71, 74, 71]},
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


# Flattens the selected song (or a single looped section) into transposed playable bars!
static func build_chart(song_id: String, transpose_semis: int = 0, section_filter: String = "all") -> Array[Dictionary]:
	var song := get_song(song_id)
	var out: Array[Dictionary] = []
	for sec in song.get("sections", []):
		var sec_id := str(sec["id"])
		if section_filter != "all" and sec_id != section_filter:
			continue
		var sec_name := str(sec["name"])
		for bar in sec.get("bars", []):
			var base_chord := str(bar["chord"])
			var display_chord := MusicTheory.transpose_chord_symbol(base_chord, transpose_semis)
			var mel: Array[int] = []
			for m in bar.get("melody", []):
				mel.append(int(m) + transpose_semis)
			out.append({
				"section_id": sec_id,
				"section_name": sec_name,
				"base_chord": base_chord,
				"chord": display_chord,
				"roman": str(bar["roman"]),
				"melody": mel,
				"hit": false,
			})
	return out
