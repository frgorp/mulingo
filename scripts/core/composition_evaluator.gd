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
