class_name CompositionEvaluator
extends RefCounted

# Music-theory-grounded evaluator and storage for learner melody composition challenges:
# Happy Melody, Sad Melody, Festive Celebration Melody, Spooky Mystery Melody, and Free Songwriter!

const COMP_DIR := "user://compositions"

const CHALLENGES := {
	"happy": {
		"id": "happy",
		"title": "Compose a Happy Melody!",
		"subtitle": "Use the bright C Major scale (highlighted rows) with cheerful upward movement.",
		"scale_midis": [60, 62, 64, 65, 67, 69, 71, 72],
		"color_notes": [64, 67, 72], # E, G, high C give bright sunny Major feel
		"bpm": 112.0,
		"backing": [
			[48, 52, 55], # C
			[55, 59, 62], # G
			[57, 60, 64], # Am
			[53, 57, 60], # F
		],
		"accent": Color("#E3A845"),
		"starter": [60, 64, 67, -1, 69, 67, -1, -1],
		"theory_tip": "Happy melodies love the Major Scale (all white keys in C Major!), bouncy skips up to E & G, and finishing on home note C!",
	},
	"sad": {
		"id": "sad",
		"title": "Compose a Sad Melody!",
		"subtitle": "Use the gentle C Natural Minor scale — try the lowered Eb, Ab, and Bb notes!",
		"scale_midis": [60, 62, 63, 65, 67, 68, 70, 72],
		"color_notes": [63, 68, 70], # Eb, Ab, Bb create wistful Minor mood
		"bpm": 78.0,
		"backing": [
			[48, 51, 55], # Cm
			[56, 60, 63], # Ab
			[51, 55, 58], # Eb
			[58, 62, 65], # Bb
		],
		"accent": Color("#5973A3"),
		"starter": [67, 65, 63, -1, 62, 60, -1, -1],
		"theory_tip": "Lowering the 3rd note from E to Eb (Minor 3rd!) instantly creates a cozy, wistful, or sad mood — slow gentle steps sound super expressive!",
	},
	"festive": {
		"id": "festive",
		"title": "Compose a Festive Melody!",
		"subtitle": "Make a joyful party fanfare! Use lively Major leaps (3rds, 4ths & 5ths like C->E->G->C)!",
		"scale_midis": [60, 62, 64, 65, 67, 69, 71, 72],
		"color_notes": [60, 64, 67, 72],
		"bpm": 128.0,
		"backing": [
			[48, 52, 55], # C
			[53, 57, 60], # F
			[55, 59, 62], # G
			[48, 52, 55], # C
		],
		"accent": Color("#C84B4B"),
		"starter": [60, 64, 67, 72, -1, 67, -1, -1],
		"theory_tip": "Festive melodies feel like bells and trumpets! Use brisk tempo, lots of lively notes, and exciting triad jumps (Do -> Mi -> Sol -> High Do)!",
	},
	"spooky": {
		"id": "spooky",
		"title": "Compose a Spooky Melody!",
		"subtitle": "Creep along using Minor notes and tiny spooky half-steps (like F#->G or Ab->G)!",
		"scale_midis": [60, 62, 63, 65, 66, 67, 68, 71, 72],
		"color_notes": [63, 66, 68, 71], # Eb, F#, Ab, B
		"bpm": 88.0,
		"backing": [
			[48, 51, 55], # Cm
			[48, 51, 55], # Cm
			[55, 59, 62], # G
			[48, 51, 55], # Cm
		],
		"accent": Color("#6D5B8F"),
		"starter": [60, 63, 66, 67, -1, 68, 67, -1],
		"theory_tip": "Tiny 1-semitone half-steps (like F# creeping to G, or Ab creeping to G) give movies their spooky, mysterious sound!",
	},
	"free": {
		"id": "free",
		"title": "Free Songwriter Sandbox",
		"subtitle": "Write any original melody you imagine, try backing chords, and save your song!",
		"scale_midis": [60, 62, 64, 65, 67, 69, 71, 72],
		"color_notes": [60, 64, 67, 72],
		"bpm": 108.0,
		"backing": [
			[48, 52, 55], # C
			[55, 59, 62], # G
			[57, 60, 64], # Am
			[53, 57, 60], # F
		],
		"accent": Color("#5A9367"),
		"starter": [],
		"theory_tip": "Mix steps (neighboring notes) with occasional skips, leave a rest or two for breath, and end on a note that feels satisfying!",
	},
}

const CHALLENGE_ORDER := ["happy", "sad", "festive", "spooky", "free"]

# --- Composition -> Songbook bridge (auto-key + diatonic auto-harmony) ---
const SHARP_NAMES := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
const FLAT_NAMES := ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]
const MAJOR_STEPS := [0, 2, 4, 5, 7, 9, 11]
# Candidate Major keys for Free Songwriter auto-key detection (fewest accidentals first).
const AUTO_MAJOR_KEYS := ["C", "G", "F", "D", "Bb", "A", "Eb"]
const KEY_TONIC_PC := {"C": 0, "G": 7, "F": 5, "D": 2, "Bb": 10, "A": 9, "Eb": 3, "Cm": 0}
const KEY_PREFERS_FLATS := {"C": false, "G": false, "D": false, "A": false, "F": true, "Bb": true, "Eb": true, "Cm": true}
# Diatonic chord candidates as [root offset from tonic, quality ("" = major, "m" = minor)],
# listed in harmonic preference order (tonic first so ties resolve home).
const MAJOR_CHORD_DEGREES := [[0, ""], [7, ""], [5, ""], [9, "m"], [2, "m"]] # I V IV vi ii
const NATURAL_MINOR_CHORD_DEGREES := [[0, "m"], [8, ""], [3, ""], [10, ""], [5, "m"]] # i VI III VII iv
const HARMONIC_MINOR_CHORD_DEGREES := [[0, "m"], [7, ""], [5, "m"], [8, ""]] # i V iv VI
const SONG_BEATS_PER_BAR := 4
const BEATS_PER_CHORD := 2


# Pitch classes (0..11) belonging to a challenge's scale (Free Songwriter = C Major).
static func get_scale_pitch_classes(challenge_id: String) -> Array[int]:
	var ch: Dictionary = CHALLENGES.get(challenge_id, CHALLENGES["free"])
	var out: Array[int] = []
	for raw_m in ch["scale_midis"]:
		var pc: int = posmod(int(raw_m), 12)
		if not out.has(pc):
			out.append(pc)
	out.sort()
	return out


# Snaps a MIDI pitch to the nearest in-scale pitch (ties resolve downward), clamped to [lo, hi].
static func snap_to_scale(midi: int, pcs: Array[int], lo: int = 0, hi: int = 127) -> int:
	if pcs.is_empty() or pcs.has(posmod(midi, 12)):
		return clampi(midi, lo, hi)
	for dist in range(1, 7):
		var down := midi - dist
		if down >= lo and pcs.has(posmod(down, 12)):
			return down
		var up := midi + dist
		if up <= hi and pcs.has(posmod(up, 12)):
			return up
	return clampi(midi, lo, hi)


# Picks the key signature for a composition: fixed for mood challenges, auto-detected for Free Songwriter.
static func detect_key_signature(steps: Array, challenge_id: String) -> String:
	if challenge_id == "sad" or challenge_id == "spooky":
		return "Cm"
	if challenge_id != "free":
		return "C"
	var active: Array[int] = []
	for s in steps:
		if int(s) >= 0:
			active.append(int(s))
	if active.is_empty():
		return "C"
	var best_key := "C"
	var best_score := -INF
	for raw_k in AUTO_MAJOR_KEYS:
		var k: String = str(raw_k)
		var tonic: int = int(KEY_TONIC_PC[k])
		var score := 0.0
		for m in active:
			if MAJOR_STEPS.has(posmod(m - tonic, 12)):
				score += 10.0
		if posmod(active[active.size() - 1], 12) == tonic:
			score += 3.0
		if posmod(active[0], 12) == tonic:
			score += 1.0
		if score > best_score + 0.001:
			best_score = score
			best_key = k
	return best_key


static func _chord_name(root_pc: int, quality: String, prefer_flats: bool) -> String:
	var names: Array = FLAT_NAMES if prefer_flats else SHARP_NAMES
	return str(names[posmod(root_pc, 12)]) + quality


# Harmonizes an 8-step melody with one diatonic chord per BEATS_PER_CHORD steps.
static func harmonize_steps(steps: Array, challenge_id: String, key_sig: String = "") -> Array[String]:
	var key := key_sig if not key_sig.is_empty() else detect_key_signature(steps, challenge_id)
	var tonic: int = int(KEY_TONIC_PC.get(key, 0))
	var flats: bool = bool(KEY_PREFERS_FLATS.get(key, false))
	var degrees: Array = MAJOR_CHORD_DEGREES
	if challenge_id == "spooky":
		degrees = HARMONIC_MINOR_CHORD_DEGREES
	elif challenge_id == "sad" or key == "Cm":
		degrees = NATURAL_MINOR_CHORD_DEGREES

	var seg_count: int = maxi(1, int(ceil(float(steps.size()) / float(BEATS_PER_CHORD))))
	var out: Array[String] = []
	var tonic_name := _chord_name(tonic, str(degrees[0][1]), flats)
	for seg in range(seg_count):
		var seg_notes: Array[int] = []
		var strong_note := -1
		for j in range(BEATS_PER_CHORD):
			var idx := seg * BEATS_PER_CHORD + j
			if idx < steps.size() and int(steps[idx]) >= 0:
				seg_notes.append(int(steps[idx]))
				if j == 0:
					strong_note = int(steps[idx])
		if seg_notes.is_empty():
			# Resting segments sustain the previous chord, but a silent ending resolves home.
			if seg == seg_count - 1 or out.is_empty():
				out.append(tonic_name)
			else:
				out.append(out[out.size() - 1])
			continue
		var best_name := tonic_name
		var best_score := -INF
		for d_i in range(degrees.size()):
			var deg: Array = degrees[d_i]
			var root: int = posmod(tonic + int(deg[0]), 12)
			var quality: String = str(deg[1])
			var tones: Array[int] = [root, posmod(root + (3 if quality == "m" else 4), 12), posmod(root + 7, 12)]
			var score := 0.0
			for m in seg_notes:
				if tones.has(posmod(m, 12)):
					score += 2.0
			if strong_note >= 0 and tones.has(posmod(strong_note, 12)):
				score += 1.0
			if d_i == 0 and (seg == 0 or seg == seg_count - 1):
				score += 1.5 if seg == 0 else 2.5
			score -= float(d_i) * 0.01 # Stable tie-break by harmonic preference order
			if score > best_score:
				best_score = score
				best_name = _chord_name(root, quality, flats)
		out.append(best_name)
	return out


# Converts the composer's 8-step melody (-1 = rest) into a SongbookCatalog / imported-songs
# compatible dictionary (quarter-note steps in 4/4, merged rests, auto-key, diatonic chords)
# so it plays in Scroll View, Page View, Two-Hand Piano (auto bass LH) on all 9 instruments.
# Returns {} when the melody has no notes.
static func build_songbook_song(title: String, steps: Array, challenge_id: String, bpm: int = 96) -> Dictionary:
	var cid := challenge_id if CHALLENGES.has(challenge_id) else "free"
	var has_note := false
	for s in steps:
		if int(s) >= 0:
			has_note = true
			break
	if not has_note:
		return {}

	var key_sig := detect_key_signature(steps, cid)
	var chords := harmonize_steps(steps, cid, key_sig)
	var notes: Array = []
	var i := 0
	while i < steps.size():
		var m := int(steps[i])
		var chord: String = chords[mini(chords.size() - 1, floori(float(i) / float(BEATS_PER_CHORD)))]
		if m >= 0:
			notes.append({"midi": m, "beat": float(i), "beats": 1.0, "dur": 1.0, "chord": chord, "is_rest": false})
			i += 1
			continue
		# Merge consecutive rests into clean quarter / half / whole rests aligned to the bar.
		var run := 0
		while i + run < steps.size() and int(steps[i + run]) < 0:
			run += 1
		var pos := i
		var end := i + run
		while pos < end:
			var in_bar := pos % SONG_BEATS_PER_BAR
			var left := mini(end - pos, SONG_BEATS_PER_BAR - in_bar)
			var len_r := 1
			if in_bar == 0 and left >= 4:
				len_r = 4
			elif in_bar % 2 == 0 and left >= 2:
				len_r = 2
			var r_chord: String = chords[mini(chords.size() - 1, floori(float(pos) / float(BEATS_PER_CHORD)))]
			notes.append({"midi": -1, "beat": float(pos), "beats": float(len_r), "dur": float(len_r), "chord": r_chord, "is_rest": true})
			pos += len_r
		i = end

	var ch: Dictionary = CHALLENGES[cid]
	var clean := title.strip_edges()
	if clean.is_empty():
		clean = "My %s Song" % ("Original" if cid == "free" else cid.capitalize())
	var key_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
	return {
		"id": "composed_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999],
		"title": clean,
		"culture": "My Composition",
		"region": "imported",
		"level": 1,
		"bpm": clampi(bpm, 56, 140),
		"key_signature": key_sig,
		"time_signature": "4/4",
		"beats_per_bar": SONG_BEATS_PER_BAR,
		"groove": "pop_four",
		"scale_tag": "My Composition (%s)" % str(key_info.get("label", key_sig)),
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "%s — composed by you in the Mulingo Melody Composer! %s" % [str(ch["title"]), str(ch["theory_tip"])],
		"chords": chords,
		"notes": notes,
		"mood": cid,
		"imported": true,
	}


# Evaluates an array of step notes (-1 = rest, >= 0 = MIDI pitch) against a target mood challenge!
static func evaluate(steps: Array, challenge_id: String) -> Dictionary:
	var ch: Dictionary = CHALLENGES.get(challenge_id, CHALLENGES["happy"])
	var scale: Array = ch["scale_midis"]
	var color_notes: Array = ch["color_notes"]

	var active: Array[int] = []
	for s in steps:
		var m := int(s)
		if m >= 0:
			active.append(m)

	if active.size() < 4:
		return {
			"passed": false,
			"score": 25,
			"headline": "Add a few more notes!",
			"feedback": "Place at least 4 notes across the grid so your melody tells a musical story!",
		}

	var unique_notes: Array[int] = []
	var in_scale := 0
	var color_hits := 0
	for m in active:
		if not unique_notes.has(m):
			unique_notes.append(m)
		if scale.has(m):
			in_scale += 1
		if color_notes.has(m):
			color_hits += 1

	if unique_notes.size() < 3:
		return {
			"passed": false,
			"score": 45,
			"headline": "Try moving up or down!",
			"feedback": "Use at least 3 different notes so your melody climbs, dips, and feels alive!",
		}

	var scale_ratio := float(in_scale) / float(active.size())
	var leaps := 0
	var half_steps := 0
	var smooth_steps := 0
	for i in range(1, active.size()):
		var diff := absi(active[i] - active[i - 1])
		if diff == 1:
			half_steps += 1
			smooth_steps += 1
		elif diff <= 2:
			smooth_steps += 1
		elif diff >= 3:
			leaps += 1

	var resolved_home := (active[active.size() - 1] == 60 or active[active.size() - 1] == 72)

	if challenge_id == "free":
		var msg := "Awesome original composition with %d notes and %d distinct pitches!" % [active.size(), unique_notes.size()]
		if resolved_home:
			msg += " Ending on C gives it a super satisfying finish!"
		return {"passed": true, "score": 100, "headline": "Original Song Created!", "feedback": msg}

	if scale_ratio < 0.72:
		return {
			"passed": false,
			"score": 60,
			"headline": "Almost there — check the highlighted scale rows!",
			"feedback": "Keep most of your notes on the bright highlighted %s scale rows so the %s mood shines through!" % [
				"Minor" if challenge_id in ["sad", "spooky"] else "Major", challenge_id
			],
		}

	if challenge_id == "sad":
		if color_hits == 0:
			return {
				"passed": false,
				"score": 70,
				"headline": "Add a Minor Mood Note!",
				"feedback": "Try adding Eb (D#), Ab (G#), or Bb (A#) — those special Minor scale notes create that gentle, wistful sad feeling!",
			}
		var msg := "Beautiful sad melody! Using the Minor color notes (%d hits) creates a deeply expressive, wistful mood." % color_hits
		if smooth_steps >= 2:
			msg += " Those gentle stepwise moves feel like a real movie score!"
		if resolved_home:
			msg += " Lovely resolution back to C!"
		return {"passed": true, "score": 100, "headline": "Expressive Sad Melody!", "feedback": msg}

	if challenge_id == "festive":
		if active.size() < 5 or leaps < 2:
			return {
				"passed": false,
				"score": 72,
				"headline": "Make it bouncier & more celebratory!",
				"feedback": "Festive fanfares love energy! Use at least 5 notes and 2 joyful leaps (like jumping C -> E -> G -> C)!",
			}
		var msg := "Woohoo! That sounds like a real celebration fanfare with %d lively leaps in C Major!" % leaps
		if resolved_home:
			msg += " And landing on C finishes it like fireworks!"
		return {"passed": true, "score": 100, "headline": "Festive Fanfare Nailed!", "feedback": msg}

	if challenge_id == "spooky":
		if half_steps == 0 and color_hits == 0:
			return {
				"passed": false,
				"score": 70,
				"headline": "Needs more mysterious spice!",
				"feedback": "Try creeping by a tiny half-step (like F# -> G or Ab -> G) or using Eb for a spooky vibe!",
			}
		return {
			"passed": true,
			"score": 100,
			"headline": "Spooky Mystery Masterpiece!",
			"feedback": "Oooooh! Those dark Minor intervals and half-step creeps create awesome movie suspense!",
		}

	# Happy melody
	if color_hits == 0:
		return {
			"passed": false,
			"score": 72,
			"headline": "Brighten it up!",
			"feedback": "Try landing on bright E (Mi), G (Sol), or High C to make your Major melody really beam with happiness!",
		}
	var hmsg := "Sunny & joyful! Your C Major melody uses bright Major tones with great melodic shape."
	if resolved_home:
		hmsg += " Coming home to C makes it feel complete!"
	return {"passed": true, "score": 100, "headline": "Happy Melody Composed!", "feedback": hmsg}


static func save_composition(title: String, challenge_id: String, steps: Array, timbre: String, bpm: float) -> Dictionary:
	var abs_dir := ProjectSettings.globalize_path(COMP_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var clean := title.strip_edges()
	if clean.is_empty():
		clean = "%s Melody" % challenge_id.capitalize()
	var comp_id := "comp_%d_%d" % [Time.get_unix_time_from_system(), randi() % 999]
	var data := {
		"id": comp_id,
		"title": clean,
		"mood": challenge_id,
		"steps": steps,
		"timbre": timbre,
		"bpm": bpm,
	}
	var path := COMP_DIR.path_join(comp_id + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
	return data


static func list_compositions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var abs_dir := ProjectSettings.globalize_path(COMP_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return out
	var d := DirAccess.open(COMP_DIR)
	if d == null:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while not fn.is_empty():
		if fn.ends_with(".json"):
			var f := FileAccess.open(COMP_DIR.path_join(fn), FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("steps"):
					out.append(parsed)
		fn = d.get_next()
	return out
