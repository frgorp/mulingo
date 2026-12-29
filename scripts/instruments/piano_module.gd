class_name PianoModule
extends InstrumentModule

# Self-contained Piano instrument plugin module.
# Set-pitch keyboard instrument:
#   - 3-tier notation policy: MusicTheory.NOTATION_STAFF_ONLY (NEVER renders a pitch bar)
#   - Supports Grand Staff & Two-Hand (RH / LH / Both) sheet music
#   - Additive hammer-strike procedural synthesis + loud-clipping acoustic coaching


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_PIANO


func get_display_name() -> String:
	return "Piano"


func get_tagline() -> String:
	return "Keys, chord combos, scales & sight reading"


func get_color() -> Color:
	return UITheme.BLUE


func get_accent_color() -> Color:
	return UITheme.BLUE_SHADOW


func get_timbre() -> String:
	return "piano"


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
	return true


func supports_two_hand() -> bool:
	return true


func is_chord_instrument() -> bool:
	return false


func uses_mic_by_default() -> bool:
	return false


func supports_capo() -> bool:
	return false


func get_chord_catalog() -> Dictionary:
	return MusicTheory.PIANO_CHORDS


# ==============================================================================
# 3. PLAYABLE RANGES & TRANSPOSITION
# ==============================================================================

func get_songbook_shift(_raw_notes: Array) -> int:
	return 0


func get_pop_melody_shift() -> int:
	return 0


func get_duet_range() -> Vector2i:
	return Vector2i(55, 76)


func get_sprint_range() -> Vector2i:
	return Vector2i(48, 79)


func get_sprint_clef() -> String:
	return "grand"


func get_studio_demo_notes() -> Array[int]:
	return [48, 52, 55, 60, 62, 64, 65, 67, 69, 71, 72]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var kw: float = icon_size.x - 8.0
	var kh: float = icon_size.y - 8.0
	var kx: float = 4.0
	var ky: float = 4.0
	canvas.draw_rect(Rect2(kx, ky, kw, kh), Color.WHITE, true)
	var step: float = kw / 5.0
	for i in range(1, 5):
		canvas.draw_line(
			Vector2(kx + float(i) * step, ky),
			Vector2(kx + float(i) * step, ky + kh),
			Color("#B8C5DA"),
			1.0
		)
	var black_indices: Array[int] = [0, 1, 3]
	for b_i in black_indices:
		canvas.draw_rect(
			Rect2(kx + (float(b_i) + 0.65) * step, ky, step * 0.68, kh * 0.58),
			Color("#232B3A"),
			true
		)


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (Additive Hammer Piano)
# ==============================================================================

func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, _rng: RandomNumberGenerator) -> float:
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.008)
	var decay: float = exp(-age * 2.8)
	var release: float = 1.0
	if age > dur - 0.08:
		release = maxf(0.0, (dur - age) / 0.08)
	var env: float = attack * (0.25 + 0.75 * decay) * release
	var s: float = sin(phase) * 0.68
	s += sin(phase * 2.0) * 0.24 * exp(-age * 4.5)
	s += sin(phase * 3.0) * 0.11 * exp(-age * 7.5)
	s += sin(phase * 4.0) * 0.05 * exp(-age * 11.0)
	voice["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
	return s * env


# ==============================================================================
# 6. ACOUSTIC TONE COACH
# ==============================================================================

func evaluate_technique(_target_midi: int, ctx: Dictionary) -> Dictionary:
	var clip_ratio: float = float(ctx.get("clip_ratio", 0.0))
	if clip_ratio >= 0.02:
		return {
			"issue": "too_loud",
			"severity": "warn",
			"badge": "SOFTER TOUCH",
			"tip": "Very loud/clipping — try a lighter touch on the keys!",
			"color": UITheme.ORANGE,
		}
	return {}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "Meet the Notes (C–G)"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_piano",
		"title": "Piano Lab: Keys, Chords & Combos",
		"subtitle": "Master keys, build triads, and switch smoothly through chord progressions!",
		"color": UITheme.BLUE,
		"lessons": [
			{
				"id": "piano_keys_1",
				"title": "White Keys Safari",
				"subtitle": "Find C, D, E, F, G, A, B across the keyboard.",
				"xp": 30,
				"gems": 12,
				"icon": "KEY",
				"generator": "piano_keys",
			},
			{
				"id": "piano_chords_major",
				"title": "Happy Piano Chords",
				"subtitle": "Build C, F, and G Major triads on the keys!",
				"xp": 40,
				"gems": 18,
				"icon": "C-G",
				"generator": "piano_chords_major",
			},
			{
				"id": "piano_chords_minor",
				"title": "Cozy Minor Chords",
				"subtitle": "Build Am, Dm, and Em and hear Major vs. Minor.",
				"xp": 45,
				"gems": 20,
				"icon": "Am",
				"generator": "piano_chords_minor",
			},
			{
				"id": "piano_chord_combos",
				"title": "Piano Chord Combinations",
				"subtitle": "Practice real song progressions (C–G–Am–F & G–D–Em–C)!",
				"xp": 50,
				"gems": 24,
				"icon": "CMB",
				"generator": "piano_chord_combos",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"piano_pro": {
			"title": "Piano Explorer",
			"desc": "Complete a Piano track lesson.",
			"color": UITheme.BLUE,
			"icon": "PNO",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	if session_id.begins_with("piano_"):
		return ["piano_pro"]
	return []


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"piano_keys",
		"piano_chords_major",
		"piano_chords_minor",
		"piano_chord_combos",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"piano_keys":
			return _gen_piano_keys()
		"piano_chords_major":
			return _gen_piano_chords(["C", "F", "G"] as Array[String])
		"piano_chords_minor":
			return _gen_piano_chords(["Am", "Dm", "Em", "C"] as Array[String])
		"piano_chord_combos":
			return _gen_chord_combos()
		_:
			return []


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	return [60, 62, 64, 65, 67]


func get_scale_root_midi(scale_id: String, two_octave: bool = false) -> int:
	if two_octave:
		return 57 if scale_id == "minor" else 48
	return 62 if scale_id == "minor" else 60


func _make_piano_find_ex(
	target_midi: int,
	prompt: String,
	ear_only: bool,
	piano_start: int = 60,
	piano_end: int = 76,
	exact_octave: bool = false
) -> Dictionary:
	return {
		"type": "piano_find",
		"prompt": prompt,
		"hint": "Look for C3, C4, and C5 landmarks right before each group of 2 black keys!",
		"target_midi": target_midi,
		"ear_only": ear_only,
		"piano_start_midi": piano_start,
		"piano_end_midi": piano_end,
		"exact_octave": exact_octave,
		"timbre": "piano",
	}


func _gen_piano_keys() -> Array[Dictionary]:
	return [
		_make_piano_find_ex(60, "Tap C4 (just left of the group of 2 black keys)!", false),
		_make_piano_find_ex(65, "Tap F4 (just left of the group of 3 black keys)!", false),
		_make_piano_find_ex(69, "Tap A4 on the piano!", false),
		_make_piano_find_ex(71, "Tap B4 (just right of the 3 black keys)!", false),
		_make_piano_find_ex(64, "Ear Test: Listen and tap the matching piano key!", true),
	]


func _gen_piano_chords(symbols: Array[String]) -> Array[Dictionary]:
	var exs: Array[Dictionary] = []
	for i in range(symbols.size()):
		var sym: String = symbols[i]
		var chord: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		exs.append({
			"type": "piano_chord_build",
			"prompt": "Build the %s (%s) chord on the piano!" % [str(chord["name"]), sym],
			"hint": str(chord["hint"]),
			"chord_symbol": sym,
			"target_midis": chord["midis"],
			"show_guide": i < 2,
			"timbre": "piano",
		})
	var target_sym: String = symbols[0]
	var target_chord: Dictionary = MusicTheory.PIANO_CHORDS[target_sym]
	var choices: Array[String] = []
	for sym in symbols:
		choices.append(str(MusicTheory.PIANO_CHORDS[sym]["name"]))
	if choices.size() < 3:
		choices.append("A Minor")
	exs.append({
		"type": "multiple_choice",
		"prompt": "Listen to this piano chord! Which chord is it?",
		"hint": "Tap Listen Again if you want another hear.",
		"audio_chord": target_chord["midis"],
		"timbre": "piano",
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
			"instrument_id": MusicTheory.INSTRUMENT_PIANO,
			"progression_id": pid,
			"prompt": "Chord Combo: Play %s in order!" % str(prog["name"]),
			"hint": str(prog["tip_piano"]),
			"chords": prog["chords"],
			"bpm": 72,
			"timbre": "piano",
		})
	return exs


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================

# Standard right-hand chord fingering badges for PianoWidget.set_finger_hints (1-3-5 triads, 1-2-3-5 sevenths).
static func chord_finger_hints(midis: Array) -> Dictionary:
	var notes: Array[int] = []
	for m in midis:
		if not notes.has(int(m)):
			notes.append(int(m))
	notes.sort()
	var pattern: Array[String] = []
	if notes.size() == 3:
		pattern = ["1", "3", "5"]
	elif notes.size() == 4:
		pattern = ["1", "2", "3", "5"]
	var out: Dictionary = {}
	for i in range(mini(pattern.size(), notes.size())):
		out[notes[i]] = pattern[i]
	return out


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
		"2-Octave Piano Studio (C3–C5) — shift octaves to explore C2–C7, or tap a chord below!",
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(info_lbl)

	var oct_row := HFlowContainer.new()
	oct_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oct_row.add_theme_constant_override("h_separation", 8)
	oct_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(oct_row)

	var oct_lbl := UITheme.make_pill("Range: C3 – C5 (2 Octaves)", UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	var oct_lbl_txt: Label = oct_lbl.get_child(0) as Label

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.show_notes([60], "grand")
	staff.custom_minimum_size = Vector2(0, 148)

	var piano := PianoWidget.new()
	piano.custom_minimum_size = Vector2(0, 174)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piano.set_range(48, 72) # Full 2-octave C3 -> C5 by default!
	piano.keyboard_input_enabled = true
	piano.note_pressed.connect(func(midi: int):
		piano.selected_midis.clear()
		piano.set_finger_hints({})
		staff.show_notes([midi], "grand")
		info_lbl.text = "Note: %s (%s) — %.1f Hz" % [
			MusicTheory.midi_to_full_name(midi),
			MusicTheory.midi_to_solfege(midi),
			MusicTheory.midi_to_freq(float(midi)),
		]
	)

	var oct_down := Button.new()
	oct_down.text = "◀ Lower Octave"
	oct_down.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(oct_down, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	oct_down.pressed.connect(func():
		var ns: int = maxi(36, piano.start_midi - 12)
		piano.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [
			MusicTheory.midi_to_full_name(ns),
			MusicTheory.midi_to_full_name(ns + 24),
		]
	)
	oct_row.add_child(oct_down)
	oct_row.add_child(oct_lbl)

	var oct_up := Button.new()
	oct_up.text = "Higher Octave ▶"
	oct_up.custom_minimum_size = Vector2(0, 40)
	UITheme.style_soft_button(oct_up, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)
	oct_up.pressed.connect(func():
		var ns: int = mini(72, piano.start_midi + 12)
		piano.set_range(ns, ns + 24)
		oct_lbl_txt.text = "Range: %s – %s (2 Octaves)" % [
			MusicTheory.midi_to_full_name(ns),
			MusicTheory.midi_to_full_name(ns + 24),
		]
	)
	oct_row.add_child(oct_up)

	cv.add_child(staff)
	cv.add_child(piano)

	cv.add_child(UITheme.make_heading("Piano Chord Library (tap to hear & see keys)", 15, UITheme.TEXT_DARK))
	var chord_flow := HFlowContainer.new()
	chord_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chord_flow.add_theme_constant_override("h_separation", 8)
	chord_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(chord_flow)

	var chord_syms: Array[String] = ["C", "F", "G", "Am", "Dm", "Em", "D", "A"]
	for sym in chord_syms:
		var ch: Dictionary = MusicTheory.PIANO_CHORDS[sym]
		var cb := Button.new()
		cb.text = "%s (%s)" % [sym, str(ch["quality"]).capitalize()]
		cb.custom_minimum_size = Vector2(0, 42)
		var is_maj: bool = str(ch["quality"]) == "major"
		UITheme.style_soft_button(
			cb,
			UITheme.SKY_TINT if is_maj else Color("#F1ECF7"),
			UITheme.BLUE_SHADOW if is_maj else UITheme.PURPLE_SHADOW,
			14
		)
		var csym: String = sym
		cb.pressed.connect(func():
			var cdata: Dictionary = MusicTheory.PIANO_CHORDS[csym]
			var midis: Array = cdata["midis"]
			piano.set_selected(midis)
			piano.set_finger_hints(chord_finger_hints(midis))
			staff.show_notes(midis, "treble")
			AudioEngine.play_chord(midis, 1.5, "piano", 0.03)
			info_lbl.text = "%s: %s" % [str(cdata["name"]), str(cdata["hint"])]
		)
		chord_flow.add_child(cb)

	return {
		"root": pane,
		"piano": piano,
		"staff": staff,
		"on_activate": func():
			var use_color: bool = AppState.get_color_keys_enabled()
			piano.color_keys = use_color
			staff.color_notes = use_color
			piano.queue_redraw()
			staff.queue_redraw(),
		"on_deactivate": func(): pass,
		"on_mic_pitch": func(_info: Dictionary): pass,
		"on_resize": func(_w: float): pass,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())

	var piano := PianoWidget.new()
	piano.set_range(48, 76)
	piano.custom_minimum_size = Vector2(0, 168)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piano.color_keys = guided_cues and AppState.get_color_keys_enabled()
	piano.show_labels = guided_cues
	piano.keyboard_input_enabled = true
	piano.note_pressed.connect(func(midi: int):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	parent.add_child(piano)

	return {
		"piano": piano,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var staff_colors: bool = bool(ctx.get("staff_colors", guided_cues and AppState.get_color_keys_enabled()))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())
	# Optional validated key scoring: PopStageScreen checks each played key against the active bar's
	# chord tones (or bass root) so random wrong keys never award fake groove hits.
	var on_piano_note: Callable = ctx.get("on_piano_note", Callable())

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var piano := PianoWidget.new()
	piano.set_range(48, 72) # Full 2-octave C3 -> C5 for Bass + Right-Hand Pop Chords!
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piano.custom_minimum_size = Vector2(0, 174)
	piano.color_keys = staff_colors
	piano.show_labels = guided_cues
	piano.keyboard_input_enabled = true
	piano.note_pressed.connect(func(m: int):
		if on_piano_note.is_valid():
			on_piano_note.call(m)
		elif on_groove_hit.is_valid():
			on_groove_hit.call("C")
	)
	hb.add_child(piano)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	hb.add_child(pv)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	pv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 122)

	var pbtn_row := BoxContainer.new()
	pbtn_row.vertical = false
	pbtn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pbtn_row.add_theme_constant_override("separation", 8)
	pv.add_child(pbtn_row)

	var strum_down_btn := Button.new()
	strum_down_btn.text = "LH Bass + Chord"
	strum_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strum_down_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(strum_down_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 13)
	strum_down_btn.pressed.connect(func():
		if on_groove_hit.is_valid():
			on_groove_hit.call("B")
	)
	pbtn_row.add_child(strum_down_btn)

	var strum_up_btn := Button.new()
	strum_up_btn.text = "RH Comp Hit"
	strum_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strum_up_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(strum_up_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 13)
	strum_up_btn.pressed.connect(func():
		if on_groove_hit.is_valid():
			on_groove_hit.call("C")
	)
	pbtn_row.add_child(strum_up_btn)

	return {
		"piano": piano,
		"staff": staff,
		"stage_split": hb,
		"stage_side": pv,
		"side_w": 295.0,
		"strum_down_btn": strum_down_btn,
		"strum_up_btn": strum_up_btn,
		"strum_row": pbtn_row,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p.get("num", 1))

	var piano := PianoWidget.new()
	piano.set_range(55, 76) # Wide G3 -> E5 range (~2 octaves!) in split-screen
	piano.custom_minimum_size = Vector2(0, 162)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piano.color_keys = AppState.get_color_keys_enabled()
	piano.show_labels = (str(p.get("diff", "medium")) != "hard")
	piano.keyboard_input_enabled = false # Handled per-player by DuetScreen dual keyboard map
	piano.note_pressed.connect(func(midi: int):
		if on_note_input.is_valid():
			on_note_input.call(pnum, midi, "")
	)
	parent.add_child(piano)
	p["piano"] = piano

	var kh: String = "PC Keys: Z X C V B N M ," if pnum == 1 else "PC Keys: Q W E R T Y U I"
	parent.add_child(UITheme.make_label("Tap keys or use %s" % kh, 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
