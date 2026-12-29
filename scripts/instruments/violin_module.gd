class_name ViolinModule
extends InstrumentModule

# Self-contained InstrumentModule plugin for Violin (Treble Clef, Fretless Bowed String).
# Enforces 3-tier notation policy: NOTATION_STAFF_AND_THIN_PITCH (always pairs sheet music
# with a sleek 44px thin PitchMeterWidget and interactive Suzuki-tape BowedStringWidget).


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_VIOLIN


func get_display_name() -> String:
	return "Violin"


func get_tagline() -> String:
	return "Intonation tuner, finger tapes & metronome play-along"


func get_color() -> Color:
	return UITheme.RED


func get_accent_color() -> Color:
	return UITheme.RED_SHADOW


func get_timbre() -> String:
	return "violin"


func get_category() -> String:
	return "bowed"


# ==============================================================================
# 2. 3-TIER NOTATION POLICY & CAPABILITIES
# ==============================================================================

func get_notation_mode() -> String:
	return MusicTheory.NOTATION_STAFF_AND_THIN_PITCH


func get_default_clef() -> String:
	return "treble"


func uses_mic_by_default() -> bool:
	return true


# ==============================================================================
# 3. PLAYABLE RANGES & TRANSPOSITION
# ==============================================================================

func get_songbook_shift(_raw_notes: Array) -> int:
	return 0


func get_pop_melody_shift() -> int:
	return 0


func get_duet_range() -> Vector2i:
	return Vector2i(55, 79)


func get_sprint_range() -> Vector2i:
	return Vector2i(55, 79)


func get_studio_demo_notes() -> Array[int]:
	return [55, 62, 69, 76]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	# Mini violin + diagonal bow
	canvas.draw_line(Vector2(cx - 10.0, cy - 6.0), Vector2(cx + 10.0, cy + 6.0), Color("#FFF3D1"), 1.6)
	canvas.draw_line(Vector2(cx, cy - 9.0), Vector2(cx, cy + 8.0), Color("#3D1E1E"), 2.2)
	canvas.draw_circle(Vector2(cx, cy + 3.5), 4.6, Color("#FFE2D6"))
	canvas.draw_circle(Vector2(cx, cy - 1.5), 3.4, Color("#FFE2D6"))
	canvas.draw_line(Vector2(cx - 2.0, cy + 2.5), Vector2(cx + 2.0, cy + 2.5), Color("#3D1E1E"), 1.2)


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
# ==============================================================================

func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, _rng: RandomNumberGenerator) -> float:
	# Bowed violin synthesis: smooth bow onset, rich bright harmonics, lyrical vibrato
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.09)
	var release: float = 1.0
	if age > dur - 0.14:
		release = maxf(0.0, (dur - age) / 0.14)
	var env: float = attack * release
	var vib: float = 1.0
	if age > 0.22:
		vib += 0.0045 * sin(TAU * 5.6 * (age - 0.22))
	var s: float = sin(phase) * 0.52
	s += sin(phase * 2.0) * 0.26
	s += sin(phase * 3.0) * 0.18
	s += sin(phase * 4.0) * 0.09
	s += sin(phase * 5.0) * 0.06
	voice["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
	return s * env * 0.88


# ==============================================================================
# 6. ACOUSTIC TONE COACH & INTONATION ADVICE
# ==============================================================================

func evaluate_technique(_target_midi: int, ctx: Dictionary) -> Dictionary:
	var rms: float = float(ctx.get("rms", 0.0))
	var clip_ratio: float = float(ctx.get("clip_ratio", 0.0))
	var noise_ratio: float = float(ctx.get("noise_ratio", 1.0))
	var aperiodicity: float = float(ctx.get("aperiodicity", 0.0))
	var pitch_std_cents: float = float(ctx.get("pitch_std_cents", 0.0))
	var rms_cv: float = float(ctx.get("rms_cv", 0.0))

	if rms >= 0.22 and (aperiodicity >= 0.18 or noise_ratio >= 2.2 or clip_ratio >= 0.015):
		return AcousticCoach._make_result(
			"bow_too_hard",
			"warn",
			"LIGHTER BOW",
			"Pressing a bit hard — lighten your bow weight for a smooth, warm tone!",
			UITheme.RED
		)
	if rms >= AcousticCoach.SILENCE_RMS_GATE and rms < 0.045 and (noise_ratio >= 1.9 or aperiodicity >= 0.16):
		return AcousticCoach._make_result(
			"bow_too_light",
			"hint",
			"SINK BOW",
			"A bit airy — sink gentle arm weight into the string!",
			UITheme.BLUE
		)
	if pitch_std_cents > 18.0 or rms_cv >= 0.32:
		return AcousticCoach._make_result(
			"unsteady_bow",
			"hint",
			"STEADY BOW",
			"Keep a smooth, even bow speed from frog to tip!",
			UITheme.ORANGE
		)
	return {}


func get_intonation_tip(cents_err: float, tolerance: float = 20.0) -> Dictionary:
	if absf(cents_err) <= tolerance:
		return {
			"status": "in_tune",
			"color": UITheme.GREEN,
			"headline": "IN TUNE! (%+dc)" % int(round(cents_err)),
			"tip": "Lovely clear pitch! Hold it steady!",
		}
	if cents_err > 0.0:
		return {
			"status": "sharp",
			"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
			"headline": "A bit SHARP (%+dc)" % int(round(cents_err)),
			"tip": "Teacher tip: Slide your finger slightly back toward the scroll/nut.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "A bit FLAT (%+dc)" % int(round(cents_err)),
		"tip": "Teacher tip: Roll your finger slightly forward toward the bridge.",
	}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "Violin Open Strings (G-D-A-E)"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_violin",
		"title": "Violin Studio: Intonation & Teacher Play-Along",
		"subtitle": "Live pitch meter, Suzuki finger tapes, teacher tips & optional metronome!",
		"color": Color("#C84B4B"),
		"lessons": [
			{
				"id": "violin_open_strings",
				"title": "Tune & Bow Open Strings",
				"subtitle": "Check your G, D, A, and E strings with live intonation feedback!",
				"xp": 35,
				"gems": 15,
				"icon": "GDA",
				"generator": "violin_open_strings",
			},
			{
				"id": "violin_first_pos",
				"title": "1st Position Finger Tapes",
				"subtitle": "Play D–E–F#–G–A with instant sharp/flat teacher feedback!",
				"xp": 45,
				"gems": 18,
				"icon": "1ST",
				"generator": "violin_first_pos",
			},
			{
				"id": "violin_play_along",
				"title": "Twinkle Play-Along (Metronome)",
				"subtitle": "Play a real melody in tune — toggle Metronome mode anytime!",
				"xp": 55,
				"gems": 25,
				"icon": "MET",
				"generator": "violin_play_along",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"violin_virtuoso": {
			"title": "Violin Virtuoso",
			"desc": "Complete a Violin intonation or play-along lesson.",
			"color": Color("#C84B4B"),
			"icon": "VLN",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	if session_id.begins_with("violin_"):
		return ["violin_virtuoso"]
	return []


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"violin_open_strings",
		"violin_first_pos",
		"violin_play_along",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"violin_open_strings":
			var opens: Array[int] = [55, 62, 69, 76]
			return [
				_make_bowed_ex(
					[opens[0], opens[1]],
					"Violin Open Strings: Bow %s then %s right in the green!" % [
						MusicTheory.midi_to_full_name(opens[0]),
						MusicTheory.midi_to_full_name(opens[1]),
					],
					false,
					68
				),
				_make_bowed_ex(
					[opens[2], opens[3]],
					"Violin Open Strings: Bow %s then %s smoothly!" % [
						MusicTheory.midi_to_full_name(opens[2]),
						MusicTheory.midi_to_full_name(opens[3]),
					],
					false,
					68
				),
				_make_bowed_ex(
					[opens[0], opens[1], opens[2], opens[3]],
					"All 4 Open Strings in a row! Try toggling Metronome mode!",
					true,
					72
				),
			]
		"violin_first_pos":
			return [
				_make_bowed_ex([62, 64, 66, 67], "Violin D String (1st Position): D – E – F# – G!", false, 72),
				_make_bowed_ex([69, 71, 73, 74], "Violin A String (1st Position): A – B – C# – D!", false, 72),
				_make_bowed_ex([62, 64, 66, 67, 69], "Climb cleanly across to open A: D – E – F# – G – A!", true, 76),
			]
		"violin_play_along":
			return [
				_make_bowed_ex([62, 62, 69, 69, 71, 71, 69], "Violin Play-Along: Twinkle (Part 1) — try Metronome mode!", true, 78),
				_make_bowed_ex([67, 67, 66, 66, 64, 64, 62], "Violin Play-Along: Twinkle (Part 2) — watch F# & E intonation!", true, 78),
				_make_bowed_ex([66, 66, 67, 69, 69, 67, 66, 64], "Violin Play-Along: Ode to Joy in D Major!", true, 80),
			]
		_:
			return []


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	return [55, 62, 69, 76]


func get_scale_root_midi(scale_id: String, two_octave: bool = false) -> int:
	if two_octave:
		return 57 if scale_id == "minor" else 55
	return 69 if scale_id == "minor" else 62


func _make_bowed_ex(notes: Array[int], prompt: String, metronome_default: bool, bpm: int) -> Dictionary:
	return {
		"type": "bowed_play_along",
		"instrument_id": MusicTheory.INSTRUMENT_VIOLIN,
		"prompt": prompt,
		"hint": "Keep the needle in the green zone! Use the Metronome toggle for play-along rhythm, or tap the fingerboard in Quiet Mode.",
		"target_midis": notes,
		"clef": "treble",
		"metronome_default": metronome_default,
		"bpm": bpm,
		"timbre": "violin",
	}


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
	var inst_id: String = get_id()
	var clef: String = get_default_clef()
	var open_midis: Array[int] = [55, 62, 69, 76]
	var default_midi: int = open_midis[1] # D4
	var state: Dictionary = {"midi": default_midi, "mic_on": false}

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
		"Turn on Live Tuner Mic to check Violin intonation, or tap any finger tape to hear the reference pitch!",
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(info_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	var mic_btn := Button.new()
	mic_btn.text = "Start Live Intonation Mic"
	mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(mic_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	ctrl_row.add_child(mic_btn)

	var free_tuner_btn := Button.new()
	free_tuner_btn.text = "Chromatic Free Tuner"
	free_tuner_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(free_tuner_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	ctrl_row.add_child(free_tuner_btn)

	# Variable bowed string: Treble Staff notation + sleek 44px THIN pitch bar!
	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = AppState.get_color_keys_enabled()
	staff.show_notes([default_midi], clef)
	cv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 114)

	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.tolerance_cents = 20.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)
	meter.set_target_midi(default_midi, inst_id)

	var mid_row := BoxContainer.new()
	mid_row.vertical = false
	mid_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_row.add_theme_constant_override("separation", 12)
	cv.add_child(mid_row)

	var board := BowedStringWidget.new()
	board.set_instrument(inst_id)
	board.set_target_note(default_midi)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.note_tapped.connect(func(midi: int):
		state["midi"] = midi
		board.set_target_note(midi)
		meter.set_target_midi(midi, inst_id)
		staff.show_notes([midi], clef)
		var fp: Dictionary = MusicTheory.bowed_finger_position(inst_id, midi)
		info_lbl.text = "Target: %s — %s" % [MusicTheory.midi_to_full_name(midi), str(fp["label"])]
	)
	mid_row.add_child(board)
	board.custom_minimum_size = Vector2(250, 200)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	mid_row.add_child(right_v)
	right_v.add_child(UITheme.make_heading("Open String & Scale Reference Notes", 15, UITheme.TEXT_DARK))

	var strings_flow := HFlowContainer.new()
	strings_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strings_flow.add_theme_constant_override("h_separation", 8)
	strings_flow.add_theme_constant_override("v_separation", 8)
	right_v.add_child(strings_flow)

	for om in open_midis:
		var m: int = om
		var b := Button.new()
		b.text = "Open %s" % MusicTheory.midi_to_full_name(m)
		b.custom_minimum_size = Vector2(0, 42)
		UITheme.style_button(b, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
		b.pressed.connect(func():
			state["midi"] = m
			AudioEngine.play_note(m, 1.3, "violin", 0.85)
			board.set_target_note(m)
			meter.set_target_midi(m, inst_id)
			staff.show_notes([m], clef)
			info_lbl.text = "Tuning target: Open %s (%.1f Hz)" % [
				MusicTheory.midi_to_full_name(m),
				MusicTheory.midi_to_freq(float(m)),
			]
		)
		strings_flow.add_child(b)

	var sc_btn := Button.new()
	sc_btn.text = "Hear Major Scale"
	sc_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_soft_button(sc_btn, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14)
	sc_btn.pressed.connect(func():
		var sc: Array[int] = MusicTheory.get_scale_midis(62, "major", false)
		staff.show_notes(sc, clef)
		AudioEngine.play_melody(sc, 0.42, "violin", 0.38)
	)
	strings_flow.add_child(sc_btn)

	free_tuner_btn.pressed.connect(func():
		state["midi"] = -1
		meter.set_target_midi(-1, inst_id)
		info_lbl.text = "Chromatic Tuner — play any string or note to see exact cents sharp/flat!"
	)

	var on_toggle_mic: Callable = ctx.get("on_toggle_mic", Callable())
	mic_btn.pressed.connect(func():
		state["mic_on"] = not bool(state["mic_on"])
		mic_btn.text = "Stop Mic" if bool(state["mic_on"]) else "Start Live Intonation Mic"
		if on_toggle_mic.is_valid():
			on_toggle_mic.call(inst_id, bool(state["mic_on"]))
	)

	return {
		"root": pane,
		"staff": staff,
		"meter": meter,
		"bowed": board,
		"on_activate": func():
			staff.color_notes = AppState.get_color_keys_enabled()
			var cur_m: int = int(state["midi"])
			meter.set_target_midi(cur_m, inst_id)
			if cur_m >= 0:
				board.set_target_note(cur_m)
				staff.show_notes([cur_m], clef)
			staff.queue_redraw(),
		"on_deactivate": func():
			state["mic_on"] = false
			mic_btn.text = "Start Live Intonation Mic",
		"on_mic_pitch": func(info: Dictionary):
			if not bool(state["mic_on"]):
				return
			meter.feed_pitch(info)
			board.feed_live_pitch(info),
		"on_resize": func(w: float):
			var stack: bool = (w < 720.0)
			mid_row.vertical = stack
			board.custom_minimum_size.x = 0.0 if stack else 250.0,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())
	var inst_id: String = get_id()

	# Variable bowed string: Sheet music above + THIN 44px pitch bar + fingerboard!
	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)

	var bowed := BowedStringWidget.new()
	bowed.set_instrument(inst_id)
	bowed.show_finger_tapes = guided_cues
	bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bowed.note_tapped.connect(func(midi: int):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	parent.add_child(bowed)
	bowed.custom_minimum_size = Vector2(0, 172)

	return {
		"meter": meter,
		"bowed": bowed,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var staff_colors: bool = bool(ctx.get("staff_colors", guided_cues and AppState.get_color_keys_enabled()))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())
	var inst_id: String = get_id()

	# Variable bowed string: Treble Staff notation + THIN 44px pitch bar + fingerboard!
	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 8)
	hb.add_child(lv)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	lv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 134)

	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)

	var bowed := BowedStringWidget.new()
	bowed.set_instrument(inst_id)
	bowed.show_finger_tapes = guided_cues
	bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bowed.note_tapped.connect(func(_m: int):
		if on_groove_hit.is_valid():
			on_groove_hit.call("D")
	)
	hb.add_child(bowed)
	bowed.custom_minimum_size = Vector2(0, 200)

	return {
		"staff": staff,
		"meter": meter,
		"bowed": bowed,
		"stage_split": hb,
		"stage_side": bowed,
		"side_w": 240.0,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p.get("num", 1))
	var inst_id: String = get_id()

	# Variable bowed string: Notes on Treble Staff + THIN 44px pitch bar + Bowed Fingerboard!
	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = AppState.get_color_keys_enabled()
	staff.show_notes([62], "treble")
	parent.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 96)
	p["staff"] = staff

	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.tolerance_cents = 28.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)
	p["meter"] = meter

	var bw := BowedStringWidget.new()
	bw.set_instrument(inst_id)
	bw.show_finger_tapes = (str(p.get("diff", "medium")) != "hard")
	bw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bw.note_tapped.connect(func(midi: int):
		if on_note_input.is_valid():
			on_note_input.call(pnum, midi, "")
	)
	parent.add_child(bw)
	bw.custom_minimum_size = Vector2(0, 172)
	p["bowed"] = bw
