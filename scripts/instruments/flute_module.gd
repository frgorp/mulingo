class_name FluteModule
extends InstrumentModule

# Self-contained InstrumentModule for Concert Silver Flute.
# Set-pitch wind instrument: NOTATION_STAFF_ONLY (Treble clef, NEVER a pitch bar!).
# Uses live mic + ToneCoachPill for breath/overblow coaching in Practice Studio.


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_FLUTE


func get_display_name() -> String:
	return "Flute"


func get_tagline() -> String:
	return "Silver keys, breath pitch coach & Celtic / world melodies"


func get_color() -> Color:
	return Color("#5B8FA8")


func get_accent_color() -> Color:
	return Color("#3C6C84")


func get_timbre() -> String:
	return "flute"


func get_category() -> String:
	return "wind"


# ==============================================================================
# 2. 3-TIER NOTATION POLICY & CAPABILITIES
# ==============================================================================

func get_notation_mode() -> String:
	return MusicTheory.NOTATION_STAFF_ONLY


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
	return Vector2i(62, 84)


func get_sprint_range() -> Vector2i:
	return Vector2i(60, 84)


func get_sprint_clef() -> String:
	return "treble"


func get_studio_demo_notes() -> Array[int]:
	var notes: Array[int] = [62, 64, 65, 67, 69, 71, 72, 74, 76, 79, 81, 84]
	return notes


static func get_fingering(midi: int) -> Dictionary:
	return MusicTheory.flute_fingering(midi)


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	# Sleek silver concert flute tube + keys
	canvas.draw_line(Vector2(cx - 12.0, cy + 2.0), Vector2(cx + 12.0, cy - 3.0), Color("#EDF4FA"), 3.2)
	var key_offsets: Array[float] = [-5.0, 0.0, 5.0]
	for k in key_offsets:
		canvas.draw_circle(Vector2(cx + k, cy - k * 0.2), 1.6, Color("#3C6C84"))


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
# ==============================================================================

func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, rng: RandomNumberGenerator) -> float:
	# Concert Silver Flute: pure singing fundamental + soft breath chiff at onset + lyrical vibrato
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.055)
	var release: float = 1.0
	if age > dur - 0.12:
		release = maxf(0.0, (dur - age) / 0.12)
	var env: float = attack * release
	var vib: float = 1.0
	if age > 0.20:
		vib += 0.0042 * sin(TAU * 5.4 * (age - 0.20))
	var noise: float = rng.randf_range(-1.0, 1.0) if rng != null else 0.0
	var chiff: float = noise * 0.16 * exp(-age * 24.0)
	var s: float = sin(phase) * 0.80 + sin(phase * 2.0) * 0.17 + sin(phase * 3.0) * 0.04 + chiff
	voice["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
	return s * env * 0.92


# ==============================================================================
# 6. ACOUSTIC TONE COACH & INTONATION ADVICE
# ==============================================================================

func evaluate_technique(target_midi: int, ctx: Dictionary) -> Dictionary:
	var detected: bool = bool(ctx.get("detected", false))
	var midi_float: float = float(ctx.get("midi_float", -1.0))
	var rms: float = float(ctx.get("rms", 0.0))
	var clip_ratio: float = float(ctx.get("clip_ratio", 0.0))
	var noise_ratio: float = float(ctx.get("noise_ratio", 0.0))
	var aperiodicity: float = float(ctx.get("aperiodicity", 0.0))
	var harmonic_brightness: float = float(ctx.get("harmonic_brightness", 0.0))
	var cents: float = float(ctx.get("cents", 0.0))

	if detected and target_midi >= 0 and midi_float >= 0.0 and absf(midi_float - float(target_midi + 12)) <= 1.2:
		return AcousticCoach._make_result(
			"overblow_octave",
			"warn",
			"SOFTER AIR",
			"Blowing too hard (jumped an octave!) — relax and use a warmer, gentler airstream!",
			UITheme.ORANGE
		)
	if rms >= 0.24 or clip_ratio >= 0.015 or (detected and harmonic_brightness >= 1.45 and cents > 16.0):
		return AcousticCoach._make_result(
			"blowing_too_hard",
			"warn",
			"GENTLER BREATH",
			"Blowing a bit too hard — soften your breath so the note stays warm and in tune!",
			UITheme.RED
		)
	if (noise_ratio >= 2.1 or aperiodicity >= 0.18) and rms >= AcousticCoach.SILENCE_RMS_GATE and rms < 0.16:
		return AcousticCoach._make_result(
			"breathy_air",
			"hint",
			"FOCUS AIR",
			"A bit breathy — aim a narrow, steady airstream across the blow hole!",
			UITheme.BLUE
		)
	return {}


func get_intonation_tip(cents_err: float, tolerance: float = 20.0) -> Dictionary:
	if absf(cents_err) <= tolerance:
		return {
			"status": "in_tune",
			"color": UITheme.GREEN,
			"headline": "IN TUNE! (%+dc)" % int(round(cents_err)),
			"tip": "Pure silver flute tone! Keep your airstream warm and steady!",
		}
	if cents_err > 0.0:
		return {
			"status": "sharp",
			"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
			"headline": "Slightly HIGH / Sharp (%+dc)" % int(round(cents_err)),
			"tip": "Aim your airstream slightly downward or roll the flute gently inward.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "Slightly LOW / Flat (%+dc)" % int(round(cents_err)),
		"tip": "Support your breath and aim your airstream slightly higher across the lip plate!",
	}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "First Flute Notes (B-A-G)"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_flute",
		"title": "Concert Flute Studio: Silver Keys & Breath Tone",
		"subtitle": "Interactive key fingerings, breath-register coaching, live pitch meter & Celtic melodies!",
		"color": Color("#5B8FA8"),
		"lessons": [
			{
				"id": "flute_first_notes",
				"title": "First Flute Notes (B – A – G – C)",
				"subtitle": "Learn left-hand silver keys & hold clear, steady flute tone!",
				"xp": 35,
				"gems": 15,
				"icon": "BAG",
				"generator": "flute_first_notes",
			},
			{
				"id": "flute_fingerings_2oct",
				"title": "Lower & Upper Flute Registers (2 Octaves)",
				"subtitle": "Smooth air-speed transitions from warm D4 up to soaring D6!",
				"xp": 45,
				"gems": 20,
				"icon": "2OC",
				"generator": "flute_fingerings_2oct",
			},
			{
				"id": "flute_celtic_play_along",
				"title": "Celtic & Japanese Flute Play-Along",
				"subtitle": "Play expressive Dorian & Yo folk melodies right in tune!",
				"xp": 55,
				"gems": 25,
				"icon": "FLT",
				"generator": "flute_celtic_play_along",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"wind_virtuoso": {
			"title": "Flute & Dizi Wind Star",
			"desc": "Complete a Concert Flute or Chinese Bamboo Dizi lesson!",
			"color": Color("#5B8FA8"),
			"icon": "WND",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	var out: Array[String] = []
	if session_id.begins_with("flute_"):
		out.append("wind_virtuoso")
	return out


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"flute_first_notes",
		"flute_fingerings_2oct",
		"flute_celtic_play_along",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match gen_id:
		"flute_first_notes":
			out.append(_make_flute_ex([71, 69, 67], "Flute Starter Trio: Play B4 -> A4 -> G4 with smooth, warm breath!"))
			out.append(_make_flute_ex([71, 69, 67, 69, 71, 71, 71], "Hot Cross Buns & Mary Phrase on Concert Flute!"))
			out.append(_make_flute_ex([67, 69, 71, 72], "Add High C5 (just Left Index + Pinky Eb key!): G -> A -> B -> C!"))
		"flute_fingerings_2oct":
			out.append(_make_flute_ex([62, 64, 66, 67, 69, 71, 73, 74], "Lower Register Flute: D4 Major Scale up to D5!"))
			out.append(_make_flute_ex([74, 76, 78, 79, 81, 83, 84], "Upper Register Flute: Focus faster air from D5 up to soaring C6!"))
			out.append(_make_flute_ex([62, 74, 67, 79, 72, 84], "Flute Octave Slurs: Leap smoothly between Low & High registers!"))
		"flute_celtic_play_along":
			var celtic_sc: Array[int] = MusicTheory.get_world_scale_midis("celtic_dorian", 62, false)
			var yo_mel: Array = MusicTheory.WORLD_SCALES["japanese_yo"]["sample_melody"]
			var hira_mel: Array = MusicTheory.WORLD_SCALES["japanese_hirajoshi"]["sample_melody"]
			out.append(_make_flute_ex(celtic_sc, "Irish Celtic Dorian Scale on Flute (D – E – F – G – A – B – C – D)!"))
			out.append(_make_flute_ex(yo_mel, "Japanese Yo Folk Flute Melody (Bright Ghibli meadow vibe!)"))
			out.append(_make_flute_ex(hira_mel, "Japanese Hirajoshi Flute Phrase (Peaceful temple scale!)"))
	return out


func _make_flute_ex(notes: Array, prompt: String) -> Dictionary:
	return {
		"type": "wind_brass_play",
		"instrument_id": MusicTheory.INSTRUMENT_FLUTE,
		"prompt": prompt,
		"hint": "Match each note cleanly with steady breath, or tap the flute to practice fingerings quietly!",
		"target_midis": notes,
		"interactive_valves": false,
		"timbre": "flute",
	}


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	var pool: Array[int] = [67, 69, 71, 72, 74]
	return pool


func get_scale_root_midi(scale_id: String, _two_octave: bool = false) -> int:
	return 62 if scale_id == "major" else 69


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
	# Set-pitch wind studio: Standard Treble Staff + Silver Flute fingering diagram (NO pitch bar!)
	# Calm 1-line ToneCoachPill appears while Live Note Mic is active for breath/overblow coaching.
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

	var demo_notes: Array[int] = get_studio_demo_notes()
	var state: Dictionary = {
		"target_midi": demo_notes[0],
		"mic_on": false,
	}

	var info_lbl := UITheme.make_label(
		"Tap any note below to read it on the staff, see Concert Flute fingerings, and hear the tone!",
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
	mic_btn.text = "Start Live Note Mic"
	mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(mic_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, Color.WHITE, 14)
	ctrl_row.add_child(mic_btn)

	var hear_sc := Button.new()
	hear_sc.text = "Hear Signature Scale"
	hear_sc.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(hear_sc, UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 14)
	ctrl_row.add_child(hear_sc)

	var tone_pill := ToneCoachPill.new()
	tone_pill.auto_hide_when_good = false
	tone_pill.visible = false
	tone_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tone_pill.set_idle()
	cv.add_child(tone_pill)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = AppState.get_color_keys_enabled()
	staff.show_notes([int(state["target_midi"])], "treble")
	cv.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 120)

	var wind_widget := WindFingeringWidget.new()
	wind_widget.set_instrument(MusicTheory.INSTRUMENT_FLUTE)
	wind_widget.set_target_note(int(state["target_midi"]))
	wind_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(wind_widget)
	wind_widget.custom_minimum_size = Vector2(0, 158)

	hear_sc.pressed.connect(func():
		var sc: Array[int] = MusicTheory.get_world_scale_midis("celtic_dorian", 62, true)
		staff.show_notes(sc, "treble")
		AudioEngine.play_melody(sc, 0.36, "flute", 0.34)
	)

	var notes_flow := HFlowContainer.new()
	notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_flow.add_theme_constant_override("h_separation", 8)
	notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(notes_flow)

	var col: Color = get_color()
	var sh: Color = col.darkened(0.22)
	for mv in demo_notes:
		var note_m: int = mv
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(note_m)
		b.custom_minimum_size = Vector2(54, 42)
		UITheme.style_button(b, col, sh, Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(note_m, 1.0, "flute", 0.9)
			state["target_midi"] = note_m
			wind_widget.set_target_note(note_m)
			staff.show_notes([note_m], "treble")
			info_lbl.text = "Note: %s (%s) — %.1f Hz" % [
				MusicTheory.midi_to_full_name(note_m),
				MusicTheory.midi_to_solfege(note_m),
				MusicTheory.midi_to_freq(float(note_m)),
			]
		)
		notes_flow.add_child(b)

	var on_toggle_mic: Callable = ctx.get("on_toggle_mic", Callable())
	var inst_id: String = get_id()
	mic_btn.pressed.connect(func():
		var next_on: bool = not bool(state["mic_on"])
		state["mic_on"] = next_on
		mic_btn.text = "Stop Mic" if next_on else "Start Live Note Mic"
		tone_pill.reset()
		tone_pill.visible = next_on
		if on_toggle_mic.is_valid():
			on_toggle_mic.call(inst_id, next_on)
	)

	return {
		"root": pane,
		"staff": staff,
		"wind": wind_widget,
		"tone_pill": tone_pill,
		"mic_btn": mic_btn,
		"info_lbl": info_lbl,
		"on_activate": func():
			staff.color_notes = AppState.get_color_keys_enabled()
			var cur_m: int = int(state["target_midi"])
			wind_widget.set_target_note(cur_m)
			staff.show_notes([cur_m], "treble")
			staff.queue_redraw(),
		"on_deactivate": func():
			state["mic_on"] = false
			mic_btn.text = "Start Live Note Mic"
			tone_pill.reset()
			tone_pill.visible = false,
		"on_mic_pitch": func(info: Dictionary):
			if not bool(state["mic_on"]):
				return
			tone_pill.feed_pitch(inst_id, int(state["target_midi"]), info)
			if bool(info.get("detected", false)):
				var heard_m: int = int(round(float(info.get("midi_float", 60.0))))
				var freq_hz: float = float(info.get("frequency", info.get("freq", 0.0)))
				staff.show_notes([heard_m], "treble")
				info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [
					str(info.get("full_name", "--")),
					MusicTheory.midi_to_solfege(heard_m),
					freq_hz,
				],
		"on_resize": func(_w: float): pass,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	# Set-pitch wind instrument: Sheet music above + fingering diagram (NO pitch bar!)
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())

	var wind := WindFingeringWidget.new()
	wind.set_instrument(MusicTheory.INSTRUMENT_FLUTE)
	wind.show_fingering = guided_cues
	wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind.note_played.connect(func(midi: int):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	parent.add_child(wind)
	wind.custom_minimum_size = Vector2(0, 158)

	return {
		"wind": wind,
		"meter": null,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	# Set-pitch wind instrument: Fingering diagram + normal Treble Staff (NO pitch bar!)
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var staff_colors: bool = bool(ctx.get("staff_colors", guided_cues and AppState.get_color_keys_enabled()))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var wind := WindFingeringWidget.new()
	wind.set_instrument(MusicTheory.INSTRUMENT_FLUTE)
	wind.show_fingering = guided_cues
	wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind.note_played.connect(func(_m: int):
		if on_groove_hit.is_valid():
			on_groove_hit.call("D")
	)
	hb.add_child(wind)
	wind.custom_minimum_size = Vector2(0, 152)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	hb.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 140)

	return {
		"wind": wind,
		"staff": staff,
		"meter": null,
		"stage_split": hb,
		"stage_side": staff,
		"side_w": 300.0,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	# Set-pitch wind instrument: Treble Staff notation + fingering diagram (NO pitch bar!)
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p.get("num", 1))

	var staff_w := StaffWidget.new()
	staff_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff_w.color_notes = AppState.get_color_keys_enabled()
	staff_w.show_notes([74], "treble")
	parent.add_child(staff_w)
	staff_w.custom_minimum_size = Vector2(0, 96)
	p["staff"] = staff_w

	var wf := WindFingeringWidget.new()
	wf.set_instrument(MusicTheory.INSTRUMENT_FLUTE)
	wf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wf.note_played.connect(func(midi: int):
		if on_note_input.is_valid():
			on_note_input.call(pnum, midi, "")
	)
	parent.add_child(wf)
	wf.custom_minimum_size = Vector2(0, 136)
	p["wind"] = wf
