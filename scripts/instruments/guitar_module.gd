class_name GuitarModule
extends InstrumentModule

# Self-contained 6-string Acoustic Guitar instrument plugin module.
# Set-pitch fretted chord instrument:
#   - 3-tier notation policy: MusicTheory.NOTATION_STAFF_ONLY (NEVER renders a pitch bar)
#   - Chord instrument + Capo transposition support
#   - Karplus-Strong plucked acoustic string synthesis + fret-buzz / finger-squeeze coaching


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_GUITAR


func get_display_name() -> String:
	return "Guitar"


func get_tagline() -> String:
	return "Fretboard, chord combos, strumming & scales"


func get_color() -> Color:
	return UITheme.ORANGE


func get_accent_color() -> Color:
	return UITheme.ORANGE_SHADOW


func get_timbre() -> String:
	return "guitar"


func get_category() -> String:
	return "chord"


# ==============================================================================
# 2. 3-TIER NOTATION POLICY & CAPABILITIES
# ==============================================================================

func get_notation_mode() -> String:
	return MusicTheory.NOTATION_STAFF_ONLY


func get_default_clef() -> String:
	return "treble"


func supports_grand_staff() -> bool:
	return false


func supports_two_hand() -> bool:
	return false


func is_chord_instrument() -> bool:
	return true


func uses_mic_by_default() -> bool:
	return false


func supports_capo() -> bool:
	return true


func get_chord_catalog() -> Dictionary:
	return MusicTheory.GUITAR_CHORDS


func get_capo_suggestion(target_semitones_from_c: int) -> Dictionary:
	return MusicTheory.capo_suggestion(target_semitones_from_c, MusicTheory.INSTRUMENT_GUITAR)


# ==============================================================================
# 3. PLAYABLE RANGES & TRANSPOSITION
# ==============================================================================

func get_songbook_shift(raw_notes: Array) -> int:
	var hi: int = 0
	for raw_n in raw_notes:
		if raw_n is Dictionary:
			var n_d: Dictionary = raw_n
			if bool(n_d.get("is_rest", false)) or int(n_d.get("midi", -1)) < 0:
				continue
			hi = maxi(hi, int(n_d["midi"]))
		elif raw_n is int:
			var mv: int = int(raw_n)
			if mv >= 0:
				hi = maxi(hi, mv)
	return -12 if hi > 72 else 0


func get_pop_melody_shift() -> int:
	return 0


func get_duet_range() -> Vector2i:
	return Vector2i(40, 64)


func get_sprint_range() -> Vector2i:
	return Vector2i(40, 67)


func get_sprint_clef() -> String:
	return "treble"


func get_studio_demo_notes() -> Array[int]:
	return [40, 45, 50, 55, 59, 64]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	canvas.draw_line(Vector2(cx - 8.0, cy + 7.0), Vector2(cx + 10.0, cy - 7.0), Color("#4A2C16"), 2.6)
	canvas.draw_circle(Vector2(cx - 5.0, cy + 4.0), 5.2, Color("#FFF4E0"))
	canvas.draw_circle(Vector2(cx - 1.0, cy + 1.0), 3.8, Color("#FFF4E0"))
	canvas.draw_circle(Vector2(cx - 4.0, cy + 3.0), 1.8, Color("#4A2C16"))


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (Karplus-Strong Plucked Acoustic String)
# ==============================================================================

func init_voice(voice: Dictionary, freq: float, mix_rate: float, rng: RandomNumberGenerator) -> void:
	var safe_freq: float = maxf(20.0, freq)
	var period: int = maxi(8, int(round(mix_rate / safe_freq)))
	var buf := PackedFloat32Array()
	buf.resize(period)
	var prev: float = 0.0
	var bright: float = 0.55
	for i in range(period):
		var r: float = rng.randf_range(-1.0, 1.0)
		prev = bright * r + (1.0 - bright) * prev
		buf[i] = prev
	voice["ks_buf"] = buf
	voice["ks_idx"] = 0
	voice["ks_len"] = period
	voice["ks_decay"] = clampf(0.9965 - (safe_freq / 45000.0), 0.980, 0.997)


func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, rng: RandomNumberGenerator) -> float:
	if not voice.has("ks_buf"):
		init_voice(voice, float(voice.get("freq", 220.0)), 1.0 / maxf(1e-6, dt), rng)
	var buf: PackedFloat32Array = voice["ks_buf"]
	var k_idx: int = int(voice["ks_idx"])
	var k_len: int = int(voice["ks_len"])
	var next_idx: int = (k_idx + 1) % k_len
	var out: float = buf[k_idx]
	buf[k_idx] = 0.5 * (out + buf[next_idx]) * float(voice["ks_decay"])
	voice["ks_idx"] = next_idx
	var rel: float = 1.0
	var fade_len: float = minf(0.15, dur * 0.25)
	if age > dur - fade_len:
		rel = maxf(0.0, (dur - age) / maxf(1e-5, fade_len))
	return out * rel * 1.15


# ==============================================================================
# 6. ACOUSTIC TONE COACH
# ==============================================================================

func evaluate_technique(target_midi: int, ctx: Dictionary) -> Dictionary:
	var detected: bool = bool(ctx.get("detected", false))
	var midi_float: float = float(ctx.get("midi_float", -1.0))
	var rms: float = float(ctx.get("rms", 0.0))
	var noise_ratio: float = float(ctx.get("noise_ratio", 0.0))
	var aperiodicity: float = float(ctx.get("aperiodicity", 0.0))
	var cents: float = float(ctx.get("cents", 0.0))
	if not ctx.has("cents") and detected and target_midi >= 0 and midi_float >= 0.0:
		cents = MusicTheory.signed_cents_error(midi_float, target_midi)

	if aperiodicity >= 0.18 and noise_ratio >= 2.0 and rms >= AcousticCoach.SILENCE_RMS_GATE:
		return {
			"issue": "fret_buzz",
			"severity": "warn",
			"badge": "FRET BUZZ",
			"tip": "Hearing string buzz — press firmly right behind the fret wire!",
			"color": UITheme.RED,
		}
	if detected and target_midi >= 0 and midi_float >= 0.0 and cents >= 16.0 and cents <= 45.0 and rms >= 0.06:
		return {
			"issue": "pressing_too_hard",
			"severity": "hint",
			"badge": "LIGHTER FINGER",
			"tip": "Pressing a bit too hard (bent sharp) — relax your fretting finger!",
			"color": UITheme.ORANGE,
		}
	return {}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "Open Strings & Pitch"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_guitar",
		"title": "Guitar Lab: Fretboard & Chord Combos",
		"subtitle": "Learn the 6 strings, strum open chords, and practice real chord switches!",
		"color": UITheme.ORANGE,
		"lessons": [
			{
				"id": "guitar_strings",
				"title": "Meet the 6 Strings",
				"subtitle": "Elephants And Donkeys Grow Big Ears (E-A-D-G-B-e).",
				"xp": 30,
				"gems": 12,
				"icon": "6ST",
				"generator": "guitar_strings",
			},
			{
				"id": "guitar_chords_1",
				"title": "First Open Chords",
				"subtitle": "Place fingers & strum Em, C, and G Major!",
				"xp": 40,
				"gems": 18,
				"icon": "Em",
				"generator": "guitar_chords_1",
			},
			{
				"id": "guitar_chords_2",
				"title": "Campfire Chord Shapes",
				"subtitle": "Master D, Am, E, and A chords by sight and ear!",
				"xp": 45,
				"gems": 20,
				"icon": "G-D",
				"generator": "guitar_chords_2",
			},
			{
				"id": "guitar_chord_combos",
				"title": "Guitar Chord Combinations",
				"subtitle": "Switch smoothly between Em–C–G–C, G–D–Em–C & C–G–Am–F!",
				"xp": 55,
				"gems": 25,
				"icon": "CMB",
				"generator": "guitar_chord_combos",
			},
			{
				"id": "guitar_flamenco_world",
				"title": "Flamenco & Blues Guitar Scales",
				"subtitle": "Play Spanish Phrygian Dominant & Blues riffs on the fretboard!",
				"xp": 55,
				"gems": 25,
				"icon": "FLM",
				"generator": "guitar_flamenco_world",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"guitar_hero": {
			"title": "Guitar Strummer",
			"desc": "Complete a Guitar track lesson.",
			"color": UITheme.ORANGE,
			"icon": "GTR",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	if session_id.begins_with("guitar_"):
		return ["guitar_hero"]
	return []


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"guitar_strings",
		"guitar_chords_1",
		"guitar_chords_2",
		"guitar_chord_combos",
		"guitar_flamenco_world",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"guitar_strings":
			return _gen_guitar_strings()
		"guitar_chords_1":
			return _gen_guitar_chords(["Em", "C", "G"] as Array[String])
		"guitar_chords_2":
			return _gen_guitar_chords(["D", "Am", "E", "A"] as Array[String])
		"guitar_chord_combos":
			return _gen_chord_combos()
		"guitar_flamenco_world":
			return _gen_guitar_flamenco_world()
		_:
			return []


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	return [40, 45, 50, 55, 59, 64]


func get_scale_root_midi(scale_id: String, two_octave: bool = false) -> int:
	if two_octave:
		return 40 if scale_id == "minor" else 43
	return 52 if scale_id == "minor" else 48


func _make_guitar_string_ex(string_idx: int, prompt: String) -> Dictionary:
	return {
		"type": "guitar_string_find",
		"prompt": prompt,
		"hint": "Strings go from thickest on the left (E - A - D - G - B - e) to thinnest on the right!",
		"target_string": string_idx,
		"target_fret": 0,
		"timbre": "guitar",
	}


func _make_guitar_chord_ex(chord_symbol: String, show_guide: bool) -> Dictionary:
	var chord: Dictionary = MusicTheory.GUITAR_CHORDS[chord_symbol]
	return {
		"type": "guitar_chord_build",
		"prompt": "Build & Strum %s (%s) on the Guitar Fretboard!" % [str(chord["name"]), chord_symbol],
		"hint": str(chord["hint"]),
		"chord_symbol": chord_symbol,
		"show_guide": show_guide,
		"timbre": "guitar",
	}


func _gen_guitar_strings() -> Array[Dictionary]:
	return [
		_make_guitar_string_ex(0, "Pluck String 6 — Low E (thickest string)!"),
		_make_guitar_string_ex(1, "Pluck String 5 — A string!"),
		_make_guitar_string_ex(2, "Pluck String 4 — D string!"),
		_make_guitar_string_ex(3, "Pluck String 3 — G string!"),
		_make_guitar_string_ex(4, "Pluck String 2 — B string!"),
		_make_guitar_string_ex(5, "Pluck String 1 — High e (thinnest string)!"),
	]


func _gen_guitar_chords(symbols: Array[String]) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		exs.append(_make_guitar_chord_ex(symbols[i], i < 2))
	var quiz_sym: String = symbols[0]
	var choices: Array[String] = []
	for sym in symbols:
		choices.append(str(MusicTheory.GUITAR_CHORDS[sym]["name"]))
	if choices.size() < 3:
		choices.append("D Major")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Look at this Guitar Chord Diagram and hear it strummed! Which chord is it?",
		"hint": str(MusicTheory.GUITAR_CHORDS[quiz_sym]["hint"]),
		"guitar_diagram": quiz_sym,
		"audio_guitar_chord": quiz_sym,
		"timbre": "guitar",
		"choices": choices,
		"correct_index": 0,
	})
	return exs


func _gen_chord_combos() -> Array[Dictionary]:
	var prog_ids: Array[String] = ["two_chord_jam", "pop_classic", "campfire", "minor_story"]
	var exs: Array[Dictionary] = []
	for pid in prog_ids:
		var prog: Dictionary = MusicTheory.CHORD_PROGRESSIONS.get(pid, MusicTheory.CHORD_PROGRESSIONS["pop_classic"])
		exs.append({
			"type": "chord_progression",
			"instrument_id": MusicTheory.INSTRUMENT_GUITAR,
			"progression_id": pid,
			"prompt": "Chord Combo: Play %s in order!" % str(prog["name"]),
			"hint": str(prog["tip_guitar"]),
			"chords": prog["chords"],
			"bpm": 72,
			"timbre": "guitar",
		})
	return exs


func _make_scale_play_ex(notes: Array[int], prompt: String, scale_id: String, start_fret: int = 1, num_frets: int = 5) -> Dictionary:
	var formula: String = str(MusicTheory.SCALES.get(scale_id, MusicTheory.SCALES["major"])["formula"])
	var lo: int = 60
	var hi: int = 76
	if not notes.is_empty():
		lo = notes[0]
		hi = notes[0]
		for m in notes:
			lo = mini(lo, m)
			hi = maxi(hi, m)
	var p_start: int = clampi(lo - posmod(lo, 12), 36, 60)
	var p_end: int = clampi(maxi(p_start + 16, hi + (12 - posmod(hi, 12)) % 12), 60, 84)
	return {
		"type": "scale_play",
		"instrument_id": MusicTheory.INSTRUMENT_GUITAR,
		"scale_id": scale_id,
		"prompt": prompt,
		"hint": "Scale step pattern: %s. Follow each note cleanly across the octaves!" % formula,
		"target_midis": notes,
		"piano_start_midi": p_start,
		"piano_end_midi": p_end,
		"start_fret": start_fret,
		"num_frets": num_frets,
		"timbre": "guitar",
	}


func _gen_guitar_flamenco_world() -> Array[Dictionary]:
	return [
		_make_scale_play_ex(
			MusicTheory.get_world_scale_midis("spanish_flamenco", 52, false),
			"Spanish Flamenco Guitar Scale (E Phrygian Dominant: E – F – G# – A – B – C – D – E)!",
			"minor",
			1,
			5
		),
		_make_scale_play_ex(
			MusicTheory.get_world_scale_midis("blues_scale", 40, false),
			"Guitar Blues Scale on Low E String (E – G – A – Bb Blue Note – B – D – E)!",
			"minor",
			1,
			5
		),
		_make_scale_play_ex(
			MusicTheory.get_world_scale_midis("japanese_hirajoshi", 50, false),
			"Japanese Hirajoshi on Guitar (D string up the neck)!",
			"minor",
			1,
			5
		),
	]


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================

func build_studio_pane(parent: Control, _ctx: Dictionary) -> Dictionary:
	var pane := VBoxContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_theme_constant_override("separation", 10)
	parent.add_child(pane)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	pane.add_child(card)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	var info_lbl := UITheme.make_label(
		"Tap any string/fret to pluck, or pick a Guitar Open Chord & hit STRUM!",
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(info_lbl)

	# Responsive 2-column layout: Fretboard + Strum on left, Chord Library on right
	var g_split := BoxContainer.new()
	g_split.vertical = false
	g_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_split.add_theme_constant_override("separation", 16)
	cv.add_child(g_split)

	var g_left := VBoxContainer.new()
	g_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_left.custom_minimum_size.x = 320.0
	g_left.add_theme_constant_override("separation", 10)
	g_split.add_child(g_left)

	var guitar := GuitarFretboardWidget.new()
	guitar.mode = "free_play"
	guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guitar.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		info_lbl.text = "String %s Fret %d → %s (%s)" % [
			str(MusicTheory.GUITAR_STRING_NAMES[s_idx]),
			fret,
			MusicTheory.midi_to_full_name(midi),
			MusicTheory.midi_to_solfege(midi),
		]
	)
	g_left.add_child(guitar)
	guitar.custom_minimum_size = Vector2(0, 260)

	var act_row := HFlowContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.alignment = FlowContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("h_separation", 8)
	act_row.add_theme_constant_override("v_separation", 8)
	g_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM GUITAR!"
	strum_btn.custom_minimum_size = Vector2(160, 46)
	UITheme.style_button(strum_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)
	strum_btn.pressed.connect(func(): guitar.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	clear_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14)
	clear_btn.pressed.connect(func():
		guitar.chord_title = "Open Strings (E A D G B e)"
		guitar.locked_muted.clear()
		guitar.set_fret_window(1, 4)
		guitar.clear_frets()
		guitar.strum_current()
	)
	act_row.add_child(clear_btn)

	var neck_btn := Button.new()
	neck_btn.text = "Frets 5–11"
	neck_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(neck_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
	neck_btn.pressed.connect(func():
		if guitar.start_fret == 1:
			guitar.set_fret_window(5, 7)
			guitar.chord_title = "Upper Neck (Frets 5–11)"
			neck_btn.text = "Frets 1–4"
		else:
			guitar.set_fret_window(1, 4)
			guitar.chord_title = "Open Position (Frets 1–4)"
			neck_btn.text = "Frets 5–11"
	)
	act_row.add_child(neck_btn)

	var g_right := VBoxContainer.new()
	g_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_right.add_theme_constant_override("separation", 10)
	g_split.add_child(g_right)

	g_right.add_child(UITheme.make_heading("Guitar Open Chord Library (tap to load & strum)", 16, UITheme.TEXT_DARK))
	var gflow := HFlowContainer.new()
	gflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gflow.add_theme_constant_override("h_separation", 8)
	gflow.add_theme_constant_override("v_separation", 8)
	g_right.add_child(gflow)

	var chord_syms: Array[String] = ["Em", "C", "G", "D", "Am", "E", "A", "Dm", "F"]
	for sym in chord_syms:
		var ch: Dictionary = MusicTheory.GUITAR_CHORDS[sym]
		var gb := Button.new()
		gb.text = "%s\n(%s)" % [sym, str(ch["quality"]).capitalize()]
		gb.custom_minimum_size = Vector2(96, 56)
		var is_maj: bool = str(ch["quality"]) == "major"
		UITheme.style_button(
			gb,
			UITheme.ORANGE if is_maj else UITheme.TEAL,
			UITheme.ORANGE_SHADOW if is_maj else UITheme.TEAL_SHADOW,
			Color.WHITE,
			14
		)
		var gsym: String = sym
		gb.pressed.connect(func():
			guitar.load_chord_diagram(gsym, false)
			guitar.strum_current()
			var cdata: Dictionary = MusicTheory.GUITAR_CHORDS[gsym]
			info_lbl.text = "%s (%s): %s" % [str(cdata["name"]), gsym, str(cdata["hint"])]
		)
		gflow.add_child(gb)

	return {
		"root": pane,
		"guitar": guitar,
		"on_activate": func(): guitar.queue_redraw(),
		"on_deactivate": func(): pass,
		"on_mic_pitch": func(_info: Dictionary): pass,
		"on_resize": func(w: float):
			var stack_splits: bool = (w < 720.0)
			if is_instance_valid(g_split):
				g_split.vertical = stack_splits
			if is_instance_valid(g_left):
				g_left.custom_minimum_size.x = 0.0 if stack_splits else 320.0,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())
	var on_strum_chord: Callable = ctx.get("on_strum_chord", ctx.get("on_strum", Callable()))
	var get_target_midi: Callable = ctx.get("get_target_midi", Callable())

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var guitar := GuitarFretboardWidget.new()
	guitar.mode = "free_play"
	guitar.show_string_names = guided_cues
	guitar.set_fret_window(1, 5)
	guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guitar.string_fret_tapped.connect(func(_s: int, _f: int, midi: int):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	hb.add_child(guitar)
	guitar.custom_minimum_size = Vector2(0, 195)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 10)
	hb.add_child(rv)

	rv.add_child(UITheme.make_label(
		"Read the sheet music above — pluck any fret or strum the chord!",
		13,
		UITheme.TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	))

	var strum_b := Button.new()
	strum_b.text = "STRUM CURRENT CHORD / ADVANCE"
	strum_b.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(strum_b, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	strum_b.pressed.connect(func():
		if on_strum_chord.is_valid():
			on_strum_chord.call()
		elif get_target_midi.is_valid():
			guitar.strum_current()
			var tm: int = int(get_target_midi.call())
			if tm >= 0 and on_note_played.is_valid():
				on_note_played.call(tm)
	)
	rv.add_child(strum_b)

	return {
		"guitar": guitar,
		"stage_split": hb,
		"stage_side": rv,
		"side_w": 250.0,
		"strum_btn": strum_b,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var staff_colors: bool = bool(ctx.get("staff_colors", guided_cues and AppState.get_color_keys_enabled()))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 14)
	parent.add_child(hb)

	var guitar := GuitarFretboardWidget.new()
	guitar.mode = "diagram_view"
	guitar.show_string_names = guided_cues
	guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(guitar)
	guitar.custom_minimum_size = Vector2(0, 196)

	var gv := VBoxContainer.new()
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.add_theme_constant_override("separation", 8)
	hb.add_child(gv)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	gv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 112)

	var brow := BoxContainer.new()
	brow.vertical = false
	brow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_theme_constant_override("separation", 10)
	gv.add_child(brow)

	var strum_down_btn := Button.new()
	strum_down_btn.text = "↓ DOWN STRUM (Space)"
	strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strum_down_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(strum_down_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	strum_down_btn.pressed.connect(func():
		if on_groove_hit.is_valid():
			on_groove_hit.call("D")
	)
	brow.add_child(strum_down_btn)

	var strum_up_btn := Button.new()
	strum_up_btn.text = "↑ UP STRUM (Up Arrow)"
	strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strum_up_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(strum_up_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	strum_up_btn.pressed.connect(func():
		if on_groove_hit.is_valid():
			on_groove_hit.call("U")
	)
	brow.add_child(strum_up_btn)

	return {
		"guitar": guitar,
		"staff": staff,
		"stage_split": hb,
		"stage_side": guitar,
		"side_w": 280.0,
		"strum_down_btn": strum_down_btn,
		"strum_up_btn": strum_up_btn,
		"strum_row": brow,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var palette_raw: Variant = ctx.get("chord_palette", ["C", "G", "Am", "F", "Dm", "Em", "D"])
	var palette: Array = palette_raw if palette_raw is Array else ["C", "G", "Am", "F", "Dm", "Em", "D"]
	var pnum: int = int(p.get("num", 1))
	var active_chord: String = str(p.get("active_chord", "C"))

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)
	parent.add_child(hb)
	p["chord_split"] = hb

	var gf := GuitarFretboardWidget.new()
	gf.mode = "diagram_view"
	gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gf.load_chord_diagram(active_chord, false)
	hb.add_child(gf)
	gf.custom_minimum_size = Vector2(0, 184)
	p["guitar"] = gf

	var side_v := VBoxContainer.new()
	side_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_v.add_theme_constant_override("separation", 6)
	hb.add_child(side_v)
	p["chord_side"] = side_v

	var strum := Button.new()
	strum.text = "STRUM %s" % active_chord
	strum.custom_minimum_size = Vector2(0, 48)
	UITheme.style_button(strum, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	strum.pressed.connect(func():
		gf.strum_current()
		if on_note_input.is_valid():
			on_note_input.call(pnum, -1, str(p.get("active_chord", "C")))
	)
	side_v.add_child(strum)
	p["strum_btn"] = strum

	var cgrid := GridContainer.new()
	cgrid.columns = 2
	cgrid.add_theme_constant_override("h_separation", 5)
	cgrid.add_theme_constant_override("v_separation", 5)
	side_v.add_child(cgrid)

	var cbtns: Dictionary = {}
	for ch in palette:
		var csym: String = str(ch)
		var cb := Button.new()
		cb.text = csym
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 36)
		UITheme.style_soft_button(cb, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
		cb.pressed.connect(func():
			p["active_chord"] = csym
			gf.load_chord_diagram(csym, false)
			gf.strum_current()
			strum.text = "STRUM %s" % csym
			if on_note_input.is_valid():
				on_note_input.call(pnum, -1, csym)
		)
		cbtns[csym] = cb
		cgrid.add_child(cb)
	p["chord_btns"] = cbtns
