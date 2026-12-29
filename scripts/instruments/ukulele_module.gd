class_name UkuleleModule
extends InstrumentModule

# Self-contained 4-string Hawaiian Koa Ukulele instrument plugin module.
# Set-pitch fretted chord instrument:
#   - 3-tier notation policy: MusicTheory.NOTATION_STAFF_ONLY (NEVER renders a pitch bar)
#   - Chord instrument + Capo transposition support
#   - Bright Karplus-Strong plucked nylon synthesis + fret-buzz / finger-squeeze coaching


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_UKULELE


func get_display_name() -> String:
	return "Ukulele"


func get_tagline() -> String:
	return "4 strings, easy island chords, combos & scales"


func get_color() -> Color:
	return UITheme.TEAL


func get_accent_color() -> Color:
	return UITheme.TEAL_SHADOW


func get_timbre() -> String:
	return "ukulele"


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
	return MusicTheory.UKULELE_CHORDS


func get_capo_suggestion(target_semitones_from_c: int) -> Dictionary:
	return MusicTheory.capo_suggestion(target_semitones_from_c, MusicTheory.INSTRUMENT_UKULELE)


# ==============================================================================
# 3. PLAYABLE RANGES & TRANSPOSITION
# ==============================================================================

func get_songbook_shift(_raw_notes: Array) -> int:
	return 0


func get_pop_melody_shift() -> int:
	return 0


func get_duet_range() -> Vector2i:
	return Vector2i(60, 74)


func get_sprint_range() -> Vector2i:
	return Vector2i(60, 76)


func get_sprint_clef() -> String:
	return "treble"


func get_studio_demo_notes() -> Array[int]:
	return [67, 60, 64, 69, 72]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	canvas.draw_line(Vector2(cx - 6.0, cy + 5.0), Vector2(cx + 9.0, cy - 6.0), Color("#5A3018"), 2.2)
	canvas.draw_circle(Vector2(cx - 4.0, cy + 3.5), 4.6, Color("#FFE8B6"))
	canvas.draw_circle(Vector2(cx - 0.5, cy + 0.8), 3.2, Color("#FFE8B6"))
	canvas.draw_circle(Vector2(cx - 3.0, cy + 2.8), 1.5, Color("#5A3018"))
	canvas.draw_circle(Vector2(cx + 9.5, cy - 6.5), 2.0, Color("#5A3018"))


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (Karplus-Strong Bright Nylon String)
# ==============================================================================

func init_voice(voice: Dictionary, freq: float, mix_rate: float, rng: RandomNumberGenerator) -> void:
	var safe_freq: float = maxf(20.0, freq)
	var period: int = maxi(8, int(round(mix_rate / safe_freq)))
	var buf := PackedFloat32Array()
	buf.resize(period)
	var prev: float = 0.0
	var bright: float = 0.70
	for i in range(period):
		var r: float = rng.randf_range(-1.0, 1.0)
		prev = bright * r + (1.0 - bright) * prev
		buf[i] = prev
	voice["ks_buf"] = buf
	voice["ks_idx"] = 0
	voice["ks_len"] = period
	voice["ks_decay"] = clampf(0.9925 - (safe_freq / 45000.0), 0.980, 0.997)


func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, rng: RandomNumberGenerator) -> float:
	if not voice.has("ks_buf"):
		init_voice(voice, float(voice.get("freq", 440.0)), 1.0 / maxf(1e-6, dt), rng)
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
	return "Ukulele Open Strings (G-C-E-A)"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_ukulele",
		"title": "Ukulele Lab: 4 Strings, Chords & Combos",
		"subtitle": "Learn G–C–E–A strings, easy 1-finger chords, and breezy island progressions!",
		"color": UITheme.TEAL,
		"lessons": [
			{
				"id": "ukulele_strings",
				"title": "Meet the 4 Strings (G-C-E-A)",
				"subtitle": "Good Cats Eat Apples — pluck all 4 ukulele strings!",
				"xp": 30,
				"gems": 12,
				"icon": "GCE",
				"generator": "ukulele_strings",
			},
			{
				"id": "ukulele_chords_1",
				"title": "Easy 1- & 2-Finger Chords",
				"subtitle": "Build & strum C, Am, and F Major in seconds!",
				"xp": 40,
				"gems": 18,
				"icon": "C-F",
				"generator": "ukulele_chords_1",
			},
			{
				"id": "ukulele_chords_2",
				"title": "Island Chord Shapes",
				"subtitle": "Master G, G7, Dm, and A chords by sight and ear!",
				"xp": 45,
				"gems": 20,
				"icon": "G7",
				"generator": "ukulele_chords_2",
			},
			{
				"id": "ukulele_chord_combos",
				"title": "Ukulele Chord Combinations",
				"subtitle": "Practice real song progressions (C–Am–F–C & C–G–Am–F)!",
				"xp": 55,
				"gems": 25,
				"icon": "CMB",
				"generator": "ukulele_chord_combos",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"ukulele_star": {
			"title": "Island Strummer",
			"desc": "Complete a Ukulele track lesson.",
			"color": UITheme.TEAL,
			"icon": "UKE",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	if session_id.begins_with("ukulele_"):
		return ["ukulele_star"]
	return []


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"ukulele_strings",
		"ukulele_chords_1",
		"ukulele_chords_2",
		"ukulele_chord_combos",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"ukulele_strings":
			return _gen_ukulele_strings()
		"ukulele_chords_1":
			return _gen_ukulele_chords(["C", "Am", "F"] as Array[String])
		"ukulele_chords_2":
			return _gen_ukulele_chords(["G", "G7", "Dm", "A"] as Array[String])
		"ukulele_chord_combos":
			return _gen_chord_combos()
		_:
			return []


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	return [67, 60, 64, 69]


func get_scale_root_midi(scale_id: String, two_octave: bool = false) -> int:
	if two_octave:
		return 60
	return 69 if scale_id == "minor" else 60


func _make_ukulele_string_ex(string_idx: int, prompt: String) -> Dictionary:
	return {
		"type": "ukulele_string_find",
		"prompt": prompt,
		"hint": "From left to right: G – C – E – A (Good Cats Eat Apples)!",
		"target_string": string_idx,
		"target_fret": 0,
		"timbre": "ukulele",
	}


func _make_ukulele_chord_ex(chord_symbol: String, show_guide: bool) -> Dictionary:
	var chord: Dictionary = MusicTheory.UKULELE_CHORDS[chord_symbol]
	return {
		"type": "ukulele_chord_build",
		"prompt": "Build & Strum %s (%s) on the Ukulele!" % [str(chord["name"]), chord_symbol],
		"hint": str(chord["hint"]),
		"chord_symbol": chord_symbol,
		"show_guide": show_guide,
		"timbre": "ukulele",
	}


func _gen_ukulele_strings() -> Array[Dictionary]:
	return [
		_make_ukulele_string_ex(0, "Pluck String 4 — Top G string (Good)!"),
		_make_ukulele_string_ex(1, "Pluck String 3 — Thickest C string (Cats)!"),
		_make_ukulele_string_ex(2, "Pluck String 2 — E string (Eat)!"),
		_make_ukulele_string_ex(3, "Pluck String 1 — High A string (Apples)!"),
	]


func _gen_ukulele_chords(symbols: Array[String]) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		exs.append(_make_ukulele_chord_ex(symbols[i], i < 2))
	var quiz_sym: String = symbols[0]
	var choices: Array[String] = []
	for sym in symbols:
		choices.append(str(MusicTheory.UKULELE_CHORDS[sym]["name"]))
	if choices.size() < 3:
		choices.append("G Major")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Look at this Ukulele Chord Diagram and hear it strummed! Which chord is it?",
		"hint": str(MusicTheory.UKULELE_CHORDS[quiz_sym]["hint"]),
		"ukulele_diagram": quiz_sym,
		"audio_ukulele_chord": quiz_sym,
		"timbre": "ukulele",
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
			"instrument_id": MusicTheory.INSTRUMENT_UKULELE,
			"progression_id": pid,
			"prompt": "Chord Combo: Play %s in order!" % str(prog["name"]),
			"hint": str(prog["tip_ukulele"]),
			"chords": prog["chords"],
			"bpm": 72,
			"timbre": "ukulele",
		})
	return exs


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
		"Tap any string/fret to pluck, or pick a Ukulele Chord & hit STRUM!",
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(info_lbl)

	# Responsive 2-column layout: 4-String Koa Fretboard on left, Chord Library on right
	var u_split := BoxContainer.new()
	u_split.vertical = false
	u_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_split.add_theme_constant_override("separation", 16)
	cv.add_child(u_split)

	var u_left := VBoxContainer.new()
	u_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_left.custom_minimum_size.x = 300.0
	u_left.add_theme_constant_override("separation", 10)
	u_split.add_child(u_left)

	var ukulele := UkuleleFretboardWidget.new()
	ukulele.mode = "free_play"
	ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ukulele.string_fret_tapped.connect(func(s_idx: int, fret: int, midi: int):
		info_lbl.text = "String %s Fret %d → %s (%s)" % [
			str(MusicTheory.UKULELE_STRING_NAMES[s_idx]),
			fret,
			MusicTheory.midi_to_full_name(midi),
			MusicTheory.midi_to_solfege(midi),
		]
	)
	u_left.add_child(ukulele)
	ukulele.custom_minimum_size = Vector2(0, 260)

	var act_row := HFlowContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.alignment = FlowContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("h_separation", 8)
	act_row.add_theme_constant_override("v_separation", 8)
	u_left.add_child(act_row)

	var strum_btn := Button.new()
	strum_btn.text = "STRUM UKULELE!"
	strum_btn.custom_minimum_size = Vector2(164, 46)
	UITheme.style_button(strum_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 15)
	strum_btn.pressed.connect(func(): ukulele.strum_current())
	act_row.add_child(strum_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Open"
	clear_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14)
	clear_btn.pressed.connect(func():
		ukulele.chord_title = "Open Strings (G C E A)"
		ukulele.set_fret_window(1, 4)
		ukulele.clear_frets()
		ukulele.strum_current()
	)
	act_row.add_child(clear_btn)

	var uneck_btn := Button.new()
	uneck_btn.text = "Frets 5–11"
	uneck_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(uneck_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
	uneck_btn.pressed.connect(func():
		if ukulele.start_fret == 1:
			ukulele.set_fret_window(5, 7)
			ukulele.chord_title = "Upper Neck (Frets 5–11)"
			uneck_btn.text = "Frets 1–4"
		else:
			ukulele.set_fret_window(1, 4)
			ukulele.chord_title = "Open Position (Frets 1–4)"
			uneck_btn.text = "Frets 5–11"
	)
	act_row.add_child(uneck_btn)

	var u_right := VBoxContainer.new()
	u_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_right.add_theme_constant_override("separation", 10)
	u_split.add_child(u_right)

	u_right.add_child(UITheme.make_heading("Ukulele Chord Library (tap to load & strum)", 16, UITheme.TEXT_DARK))
	var uflow := HFlowContainer.new()
	uflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uflow.add_theme_constant_override("h_separation", 8)
	uflow.add_theme_constant_override("v_separation", 8)
	u_right.add_child(uflow)

	var chord_syms: Array[String] = ["C", "Am", "F", "G", "G7", "Dm", "Em", "A", "D"]
	for sym in chord_syms:
		var ch: Dictionary = MusicTheory.UKULELE_CHORDS[sym]
		var ub := Button.new()
		ub.text = "%s\n(%s)" % [sym, str(ch["quality"]).capitalize()]
		ub.custom_minimum_size = Vector2(96, 56)
		var is_maj: bool = str(ch["quality"]) == "major"
		UITheme.style_button(
			ub,
			UITheme.TEAL if is_maj else UITheme.BLUE,
			UITheme.TEAL_SHADOW if is_maj else UITheme.BLUE_SHADOW,
			Color.WHITE,
			14
		)
		var usym: String = sym
		ub.pressed.connect(func():
			ukulele.load_chord_diagram(usym, false)
			ukulele.strum_current()
			var cdata: Dictionary = MusicTheory.UKULELE_CHORDS[usym]
			info_lbl.text = "%s (%s): %s" % [str(cdata["name"]), usym, str(cdata["hint"])]
		)
		uflow.add_child(ub)

	return {
		"root": pane,
		"ukulele": ukulele,
		"on_activate": func(): ukulele.queue_redraw(),
		"on_deactivate": func(): pass,
		"on_mic_pitch": func(_info: Dictionary): pass,
		"on_resize": func(w: float):
			var stack_splits: bool = (w < 720.0)
			if is_instance_valid(u_split):
				u_split.vertical = stack_splits
			if is_instance_valid(u_left):
				u_left.custom_minimum_size.x = 0.0 if stack_splits else 300.0,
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

	var ukulele := UkuleleFretboardWidget.new()
	ukulele.mode = "free_play"
	ukulele.show_string_names = guided_cues
	ukulele.set_fret_window(1, 5)
	ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ukulele.string_fret_tapped.connect(func(_s: int, _f: int, midi: int):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	hb.add_child(ukulele)
	ukulele.custom_minimum_size = Vector2(0, 195)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 10)
	hb.add_child(rv)

	rv.add_child(UITheme.make_label(
		"Read the sheet music above — pluck any fret or strum the ukulele chord!",
		13,
		UITheme.TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	))

	var strum_b := Button.new()
	strum_b.text = "STRUM CURRENT UKULELE CHORD"
	strum_b.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(strum_b, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
	strum_b.pressed.connect(func():
		if on_strum_chord.is_valid():
			on_strum_chord.call()
		elif get_target_midi.is_valid():
			ukulele.strum_current()
			var tm: int = int(get_target_midi.call())
			if tm >= 0 and on_note_played.is_valid():
				on_note_played.call(tm)
	)
	rv.add_child(strum_b)

	return {
		"ukulele": ukulele,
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

	var ukulele := UkuleleFretboardWidget.new()
	ukulele.mode = "diagram_view"
	ukulele.show_string_names = guided_cues
	ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ukulele)
	ukulele.custom_minimum_size = Vector2(0, 196)

	var uv := VBoxContainer.new()
	uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uv.add_theme_constant_override("separation", 8)
	hb.add_child(uv)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	uv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 112)

	var brow := BoxContainer.new()
	brow.vertical = false
	brow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_theme_constant_override("separation", 10)
	uv.add_child(brow)

	var strum_down_btn := Button.new()
	strum_down_btn.text = "↓ DOWN STRUM (Space)"
	strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strum_down_btn.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(strum_down_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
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
		"ukulele": ukulele,
		"staff": staff,
		"stage_split": hb,
		"stage_side": ukulele,
		"side_w": 260.0,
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

	var uf := UkuleleFretboardWidget.new()
	uf.mode = "diagram_view"
	uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uf.load_chord_diagram(active_chord, false)
	hb.add_child(uf)
	uf.custom_minimum_size = Vector2(0, 184)
	p["ukulele"] = uf

	var side_v := VBoxContainer.new()
	side_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_v.add_theme_constant_override("separation", 6)
	hb.add_child(side_v)
	p["chord_side"] = side_v

	var strum := Button.new()
	strum.text = "STRUM %s" % active_chord
	strum.custom_minimum_size = Vector2(0, 48)
	UITheme.style_button(strum, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
	strum.pressed.connect(func():
		uf.strum_current()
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
			uf.load_chord_diagram(csym, false)
			uf.strum_current()
			strum.text = "STRUM %s" % csym
			if on_note_input.is_valid():
				on_note_input.call(pnum, -1, csym)
		)
		cbtns[csym] = cb
		cgrid.add_child(cb)
	p["chord_btns"] = cbtns
