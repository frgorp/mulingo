class_name TrumpetModule
extends InstrumentModule

# Self-contained InstrumentModule for 3-Valve Bb Brass Trumpet.
# Set-pitch brass instrument: NOTATION_STAFF_ONLY (Treble clef, NEVER a pitch bar!).
# Uses live mic + ToneCoachPill for lip-partial/air-support coaching in Practice Studio.


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_TRUMPET


func get_display_name() -> String:
	return "Trumpet"


func get_tagline() -> String:
	return "3 brass valves, lip partials, pop hooks & blues scales"


func get_color() -> Color:
	return Color("#D4952A")


func get_accent_color() -> Color:
	return Color("#9E6B15")


func get_timbre() -> String:
	return "trumpet"


func get_category() -> String:
	return "brass"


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
	return Vector2i(58, 77)


func get_sprint_range() -> Vector2i:
	return Vector2i(58, 77)


func get_sprint_clef() -> String:
	return "treble"


func get_studio_demo_notes() -> Array[int]:
	var notes: Array[int] = [58, 60, 62, 63, 65, 67, 69, 70, 72, 74, 77]
	return notes


static func get_valves(concert_midi: int) -> Dictionary:
	return MusicTheory.trumpet_valves(concert_midi)


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	# Golden brass trumpet bell + 3 valves
	canvas.draw_line(Vector2(cx - 11.0, cy + 1.0), Vector2(cx + 6.0, cy + 1.0), Color("#FFF1B8"), 2.6)
	var bell := PackedVector2Array([
		Vector2(cx + 4.0, cy - 0.5),
		Vector2(cx + 12.0, cy - 6.0),
		Vector2(cx + 12.0, cy + 7.5),
		Vector2(cx + 4.0, cy + 2.5),
	])
	canvas.draw_colored_polygon(bell, Color("#FFF1B8"))
	var valve_xs: Array[float] = [-4.0, -1.0, 2.0]
	for vx in valve_xs:
		canvas.draw_line(Vector2(cx + vx, cy - 4.5), Vector2(cx + vx, cy + 4.5), Color("#7D4E08"), 1.6)


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
# ==============================================================================

func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, _rng: RandomNumberGenerator) -> float:
	# Brass Trumpet: crisp lip-buzz onset + golden harmonic bloom
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.032)
	var release: float = 1.0
	if age > dur - 0.09:
		release = maxf(0.0, (dur - age) / 0.09)
	var env: float = attack * release
	var bright: float = clampf(age / 0.08, 0.35, 1.0)
	var vib: float = 1.0
	if age > 0.28:
		vib += 0.003 * sin(TAU * 5.0 * (age - 0.28))
	var s: float = sin(phase) * 0.42
	s += sin(phase * 2.0) * 0.30 * bright
	s += sin(phase * 3.0) * 0.22 * bright
	s += sin(phase * 4.0) * 0.14 * bright
	s += sin(phase * 5.0) * 0.08 * bright
	s += sin(phase * 6.0) * 0.04 * bright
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
	var aperiodicity: float = float(ctx.get("aperiodicity", 0.0))
	var harmonic_brightness: float = float(ctx.get("harmonic_brightness", 0.0))

	if detected and target_midi >= 0 and midi_float >= 0.0:
		var semi_above: float = midi_float - float(target_midi)
		if semi_above >= 4.2 and semi_above <= 13.5:
			return AcousticCoach._make_result(
				"high_partial",
				"warn",
				"RELAX LIPS",
				"High harmonic partial — loosen your lips and blow warmer air!",
				UITheme.ORANGE
			)
	if clip_ratio >= 0.015 or (rms >= 0.26 and harmonic_brightness >= 1.8):
		return AcousticCoach._make_result(
			"blowing_too_hard",
			"warn",
			"EASE UP",
			"Blasting a bit hard — relax your embouchure for a rich golden brass tone!",
			UITheme.RED
		)
	if rms >= AcousticCoach.SILENCE_RMS_GATE and rms < 0.05 and aperiodicity >= 0.16:
		return AcousticCoach._make_result(
			"weak_buzz",
			"hint",
			"STEADY AIR",
			"Support your lip buzz with a steady tummy breath!",
			UITheme.BLUE
		)
	return {}


func get_intonation_tip(cents_err: float, tolerance: float = 20.0) -> Dictionary:
	if absf(cents_err) <= tolerance:
		return {
			"status": "in_tune",
			"color": UITheme.GREEN,
			"headline": "IN TUNE! (%+dc)" % int(round(cents_err)),
			"tip": "Golden centered brass tone! Hold your buzz steady!",
		}
	if cents_err > 0.0:
		return {
			"status": "sharp",
			"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
			"headline": "Slightly HIGH / Sharp (%+dc)" % int(round(cents_err)),
			"tip": "Relax your lip corners slightly and use warm, open air.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "Slightly LOW / Flat (%+dc)" % int(round(cents_err)),
		"tip": "Firm your embouchure corners and support with faster, steady air!",
	}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "First Trumpet Notes & Valves"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_trumpet",
		"title": "Trumpet Brass Studio: 3 Valves, Buzz & Pop Hooks",
		"subtitle": "Interactive 3-valve piston trainer, lip partials, live pitch meter, fanfares & Blues!",
		"color": Color("#D4952A"),
		"lessons": [
			{
				"id": "trumpet_valve_basics",
				"title": "3 Brass Valves & First 5 Notes",
				"subtitle": "Master Open (0), 1–3, 1–2, 1 & 2 valve combinations!",
				"xp": 35,
				"gems": 15,
				"icon": "123",
				"generator": "trumpet_valve_basics",
			},
			{
				"id": "trumpet_lip_partials",
				"title": "Lip Buzz Partials (Play Higher with 0 Valves!)",
				"subtitle": "Jump between C, G, C5 & E5 using air speed and lip buzz!",
				"xp": 45,
				"gems": 20,
				"icon": "BUZ",
				"generator": "trumpet_lip_partials",
			},
			{
				"id": "trumpet_fanfare_blues",
				"title": "Trumpet Fanfare, Pop Hooks & Blues!",
				"subtitle": "Play bold brass pop lines & soulful Blues scale phrases!",
				"xp": 55,
				"gems": 25,
				"icon": "TPT",
				"generator": "trumpet_fanfare_blues",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"brass_hero": {
			"title": "Trumpet Brass Hero",
			"desc": "Complete a Trumpet valve & brass lesson!",
			"color": Color("#D4952A"),
			"icon": "TPT",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	var out: Array[String] = []
	if session_id.begins_with("trumpet_"):
		out.append("brass_hero")
	return out


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"trumpet_valve_basics",
		"trumpet_lip_partials",
		"trumpet_fanfare_blues",
	])


func generate_lesson_exercises(gen_id: String, _home_midi: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match gen_id:
		"trumpet_valve_basics":
			out.append(_make_trumpet_ex([58, 60, 62, 63, 65], "Trumpet First 5 Notes (Concert Bb3–F4 / Written C4–G4): Press the brass valves!", true))
			out.append(_make_trumpet_ex([58, 62, 65, 62, 58], "Trumpet Open & 1-2 Fanfare (Written C – E – G – E – C)!", true))
			out.append({
				"type": "multiple_choice",
				"prompt": "How many piston valves does a standard Bb Trumpet use to play every chromatic note?",
				"hint": "Combined with different lip-buzz partials, just a few valves cover over 2.5 octaves!",
				"audio_melody": [58, 65, 70],
				"timbre": "trumpet",
				"choices": [
					"3 valves + lip buzz partials!",
					"12 valves",
					"88 keys",
				],
				"correct_index": 0,
			})
		"trumpet_lip_partials":
			out.append(_make_trumpet_ex([58, 65, 70, 74], "Zero-Valve Lip Slurs! Play Concert Bb3 -> F4 -> Bb4 -> D5 ALL OPEN!", false))
			out.append(_make_trumpet_ex([65, 67, 69, 70, 72], "Upper-Middle Trumpet Climb (Written G4 up to D5)!", true))
			out.append(_make_trumpet_ex([70, 65, 62, 58], "Bold Brass Descending Arpeggio (Bb4 -> F4 -> D4 -> Bb3)!", false))
		"trumpet_fanfare_blues":
			var blues_sc: Array[int] = MusicTheory.get_world_scale_midis("blues_scale", 60, false)
			out.append(_make_trumpet_ex(blues_sc, "Soulful Trumpet Blues Scale (C – Eb – F – F# Blue Note – G – Bb – C)!", false))
			out.append(_make_trumpet_ex([58, 65, 65, 70, 70, 74, 70], "Hero Brass Pop Fanfare Hook!", false))
			out.append(_make_trumpet_ex([60, 63, 65, 66, 67, 65, 63, 60], "Jazz & Pop Trumpet Blues Riff!", false))
	return out


func _make_trumpet_ex(notes: Array, prompt: String, interactive_valves: bool) -> Dictionary:
	return {
		"type": "wind_brass_play",
		"instrument_id": MusicTheory.INSTRUMENT_TRUMPET,
		"prompt": prompt,
		"hint": "Press the matching Brass Valves (1, 2, 3) and match your lip buzz partial — or blow into your mic!",
		"target_midis": notes,
		"interactive_valves": interactive_valves,
		"timbre": "trumpet",
	}


func get_basics_notes_pool(_home_midi: int) -> Array[int]:
	var pool: Array[int] = [58, 60, 62, 63, 65]
	return pool


func get_scale_root_midi(scale_id: String, _two_octave: bool = false) -> int:
	return 58 if scale_id == "major" else 60


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
	# Set-pitch brass studio: Standard Treble Staff + 3-Valve Bb Trumpet diagram (NO pitch bar!)
	# Calm 1-line ToneCoachPill appears while Live Note Mic is active for lip-partial/air coaching.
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

	var state: Dictionary = {
		"target_midi": 65,
		"mic_on": false,
	}

	var info_lbl := UITheme.make_label(
		"Tap any concert note below to read it on the staff and see exact 3-Valve Bb Trumpet fingerings!",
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
	UITheme.style_button(mic_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
	ctrl_row.add_child(mic_btn)

	var blues_btn := Button.new()
	blues_btn.text = "Hear Blues Scale on Trumpet"
	blues_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(blues_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	ctrl_row.add_child(blues_btn)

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

	var trumpet_widget := TrumpetValveWidget.new()
	trumpet_widget.mode = "diagram"
	trumpet_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trumpet_widget.set_target_note(int(state["target_midi"]), true)
	cv.add_child(trumpet_widget)
	trumpet_widget.custom_minimum_size = Vector2(0, 162)

	blues_btn.pressed.connect(func():
		var sc: Array[int] = MusicTheory.get_world_scale_midis("blues_scale", 60, true)
		staff.show_notes(sc, "treble")
		AudioEngine.play_melody(sc, 0.36, "trumpet", 0.34)
	)

	var notes_flow := HFlowContainer.new()
	notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_flow.add_theme_constant_override("h_separation", 8)
	notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(notes_flow)

	var demo_notes: Array[int] = get_studio_demo_notes()
	for mv in demo_notes:
		var note_m: int = mv
		var b := Button.new()
		b.text = MusicTheory.midi_to_full_name(note_m)
		b.custom_minimum_size = Vector2(54, 42)
		UITheme.style_button(b, get_color(), get_accent_color(), Color.WHITE, 14)
		b.pressed.connect(func():
			AudioEngine.play_note(note_m, 0.95, "trumpet", 0.9)
			state["target_midi"] = note_m
			trumpet_widget.set_target_note(note_m, true)
			staff.show_notes([note_m], "treble")
			info_lbl.text = "Concert %s (%s) — %.1f Hz" % [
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
		"trumpet": trumpet_widget,
		"tone_pill": tone_pill,
		"mic_btn": mic_btn,
		"info_lbl": info_lbl,
		"on_activate": func():
			staff.color_notes = AppState.get_color_keys_enabled()
			var cur_m: int = int(state["target_midi"])
			trumpet_widget.set_target_note(cur_m, true)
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
	# Set-pitch brass instrument: Sheet music above + 3-valve diagram (NO pitch bar!)
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())

	var trumpet := TrumpetValveWidget.new()
	trumpet.mode = "diagram"
	trumpet.show_guide = guided_cues
	trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trumpet.note_blown.connect(func(midi: int, _v: Array):
		if on_note_played.is_valid():
			on_note_played.call(midi)
	)
	parent.add_child(trumpet)
	trumpet.custom_minimum_size = Vector2(0, 162)

	return {
		"trumpet": trumpet,
		"meter": null,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	# Set-pitch brass instrument: 3-valve diagram + normal Treble Staff (NO pitch bar!)
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var staff_colors: bool = bool(ctx.get("staff_colors", guided_cues and AppState.get_color_keys_enabled()))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var trumpet := TrumpetValveWidget.new()
	trumpet.mode = "diagram"
	trumpet.show_guide = guided_cues
	trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trumpet.note_blown.connect(func(_m: int, _v: Array):
		if on_groove_hit.is_valid():
			on_groove_hit.call("D")
	)
	hb.add_child(trumpet)
	trumpet.custom_minimum_size = Vector2(0, 156)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	hb.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 140)

	return {
		"trumpet": trumpet,
		"staff": staff,
		"meter": null,
		"stage_split": hb,
		"stage_side": staff,
		"side_w": 300.0,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	# Set-pitch brass instrument: Treble Staff notation + 3-valve diagram (NO pitch bar!)
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p.get("num", 1))

	var staff_t := StaffWidget.new()
	staff_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff_t.color_notes = AppState.get_color_keys_enabled()
	staff_t.show_notes([65], "treble")
	parent.add_child(staff_t)
	staff_t.custom_minimum_size = Vector2(0, 96)
	p["staff"] = staff_t

	var tw := TrumpetValveWidget.new()
	tw.mode = "diagram"
	tw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tw.note_blown.connect(func(midi: int, _v: Array):
		if on_note_input.is_valid():
			on_note_input.call(pnum, midi, "")
	)
	parent.add_child(tw)
	tw.custom_minimum_size = Vector2(0, 144)
	p["trumpet"] = tw
