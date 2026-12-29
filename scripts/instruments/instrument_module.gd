class_name InstrumentModule
extends RefCounted

# Base plugin contract for every Mulingo instrument module.
#
# To add a brand-new instrument to Mulingo (e.g., Saxophone, Clarinet, Erhu, Banjo, Harp):
#   1. Create `scripts/instruments/<id>_module.gd` extending `InstrumentModule`.
#   2. Override metadata (`get_id`, `get_display_name`, `get_color`, etc.) and any
#      custom audio synth, acoustic coaching, icon, curriculum, or stage widgets you want.
#   3. Register it in `InstrumentRegistry` (one line in `scripts/instruments/instrument_registry.gd`)
#      or dynamically at runtime via `InstrumentRegistry.register_module(MyModule.new())`.
#
# Every method below provides a clean musical default so even a minimal 40-line module
# immediately works across:
#   - Top-bar Instrument Switcher, Onboarding, Profile & Badges
#   - MusicTheory notation policy, ranges, clefs & intonation tips
#   - Procedural AudioEngine synthesis & real-time AcousticCoach mic feedback
#   - Curriculum Learn Path, ExerciseGenerator & 60s Sight-Reading Sprint
#   - Global Songbook, Pop Song Workshop, Duet Mode & Free-Play Practice Studio
#   - Local persistence (AppState) & modular Firebase Firestore v2 sync (CloudSync)


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return "custom"


func get_display_name() -> String:
	return "Instrument"


func get_tagline() -> String:
	return "Play melodies, scales & sight-reading"


func get_color() -> Color:
	return UITheme.BLUE


func get_accent_color() -> Color:
	return UITheme.BLUE_SHADOW


func get_timbre() -> String:
	return get_id()


func get_category() -> String:
	return "melody" # "chord" | "bowed" | "wind" | "brass" | "voice" | "melody"


func get_metadata() -> Dictionary:
	return {
		"id": get_id(),
		"name": get_display_name(),
		"tagline": get_tagline(),
		"color": get_color(),
		"accent": get_accent_color(),
		"timbre": get_timbre(),
		"category": get_category(),
		"notation_mode": get_notation_mode(),
		"default_clef": get_default_clef(),
	}


# ==============================================================================
# 2. 3-TIER NOTATION POLICY & CAPABILITIES
# ==============================================================================

# Must return one of:
#   MusicTheory.NOTATION_STAFF_ONLY           (Set-pitch: Piano, Guitar, Ukulele, Winds, Brass)
#   MusicTheory.NOTATION_STAFF_AND_THIN_PITCH (Variable fretless strings: Violin, Cello)
#   MusicTheory.NOTATION_PITCH_BAR_ONLY       (Singing / Voice ONLY)
func get_notation_mode() -> String:
	return MusicTheory.NOTATION_STAFF_ONLY


func get_default_clef() -> String:
	return "treble" # "treble" | "bass" | "grand"


func supports_grand_staff() -> bool:
	return false


func supports_two_hand() -> bool:
	return false


func is_chord_instrument() -> bool:
	return false


func uses_mic_by_default() -> bool:
	return false


func supports_capo() -> bool:
	return false


# ==============================================================================
# 3. PLAYABLE RANGES & TRANSPOSITION
# ==============================================================================

# Returns octave shift (usually -12, 0, or +12) for Songbook melodies based on raw note list.
func get_songbook_shift(_raw_notes: Array) -> int:
	return 0


# Returns semitone shift applied to Pop Song Workshop melodies (e.g. -12 for Bass-clef Cello).
func get_pop_melody_shift() -> int:
	return 0


# Comfortable MIDI range for Duet Mode part adaptation [min_midi, max_midi].
func get_duet_range() -> Vector2i:
	return Vector2i(55, 76)


func adapt_duet_midi(midi: int) -> int:
	var rng: Vector2i = get_duet_range()
	var m: int = midi
	while m > rng.y:
		m -= 12
	while m < rng.x:
		m += 12
	return m


# Default range & clef for the 60-Second Sight-Reading Sprint & Weak-Notes Trainer.
func get_sprint_range() -> Vector2i:
	return Vector2i(60, 79)


func get_sprint_clef() -> String:
	return get_default_clef()


# Default playable MIDI notes for generic Practice Studio & quick auditions.
func get_studio_demo_notes() -> Array[int]:
	return [60, 62, 64, 65, 67, 69, 71, 72]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	# Clean default musical eighth-note glyph so any new module renders crisply immediately!
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	canvas.draw_circle(Vector2(cx - 2.5, cy + 4.0), 3.4, Color.WHITE)
	canvas.draw_line(Vector2(cx + 0.6, cy + 4.0), Vector2(cx + 0.6, cy - 6.5), Color.WHITE, 2.0)
	canvas.draw_line(Vector2(cx + 0.6, cy - 6.5), Vector2(cx + 6.0, cy - 3.8), Color.WHITE, 2.0)


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
# ==============================================================================

# Optional per-voice initialization (e.g. Karplus-Strong delay buffers for plucked strings).
func init_voice(_voice: Dictionary, _freq: float, _mix_rate: float, _rng: RandomNumberGenerator) -> void:
	pass


# Synthesizes one mono PCM sample in [-1, 1] and advances voice["phase"].
func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, _rng: RandomNumberGenerator) -> float:
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.025)
	var release: float = 1.0
	if age > dur - 0.10:
		release = maxf(0.0, (dur - age) / 0.10)
	var env: float = attack * (0.45 + 0.55 * exp(-age * 2.2)) * release
	var s: float = sin(phase) * 0.72 + sin(phase * 2.0) * 0.20 + sin(phase * 3.0) * 0.08
	voice["phase"] = fmod(phase + TAU * freq * dt, TAU * 12.0)
	return s * env * 0.90


# ==============================================================================
# 6. ACOUSTIC TONE COACH & INTONATION ADVICE
# ==============================================================================

# Evaluates real-time DSP features for this instrument.
# Return an empty Dictionary `{}` if tone is healthy (AcousticCoach falls back to CLEAR TONE / READY).
# Or return `AcousticCoach._make_result(issue, severity, badge, tip, color)`.
func evaluate_technique(_target_midi: int, ctx: Dictionary) -> Dictionary:
	var clip_ratio: float = float(ctx.get("clip_ratio", 0.0))
	if clip_ratio >= 0.02:
		return {
			"issue": "too_loud",
			"severity": "warn",
			"badge": "SOFTER TONE",
			"tip": "Very loud/clipping — ease up slightly for a warm, clear tone!",
			"color": UITheme.ORANGE,
		}
	return {}


func get_intonation_tip(cents_err: float, tolerance: float = 20.0) -> Dictionary:
	if absf(cents_err) <= tolerance:
		return {
			"status": "in_tune",
			"color": UITheme.GREEN,
			"headline": "IN TUNE! (%+dc)" % int(round(cents_err)),
			"tip": "Lovely clear pitch! Hold it steady!",
		}
	var is_sharp: bool = cents_err > 0.0
	if is_sharp:
		return {
			"status": "sharp",
			"color": UITheme.ORANGE if cents_err < 45.0 else UITheme.RED,
			"headline": "Slightly HIGH / Sharp (%+dc)" % int(round(cents_err)),
			"tip": "Relax slightly and aim a touch lower into the green zone.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "Slightly LOW / Flat (%+dc)" % int(round(cents_err)),
		"tip": "Support your air or finger position and aim a touch higher!",
	}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "Meet the Notes (%s)" % get_display_name()


# Unit 2 Instrument Spotlight Unit shown on the Learn Path.
func get_spotlight_unit() -> Dictionary:
	var inst_id: String = get_id()
	var dname: String = get_display_name()
	return {
		"id": "unit_" + inst_id,
		"title": "%s Lab: Core Notes & Melodies" % dname,
		"subtitle": "Build tone, pitch accuracy, and real melodies on %s!" % dname,
		"color": get_color(),
		"lessons": [
			{
				"id": inst_id + "_core_notes",
				"title": "%s Core Notes" % dname,
				"subtitle": "Hear, read, and play your first %s notes." % dname,
				"xp": 35,
				"gems": 15,
				"icon": dname.substr(0, mini(3, dname.length())).to_upper(),
				"generator": "basics_notes",
			},
			{
				"id": inst_id + "_pitch_groove",
				"title": "%s Melody Match" % dname,
				"subtitle": "Play short musical phrases with real-time feedback!",
				"xp": 45,
				"gems": 20,
				"icon": "PLY",
				"generator": "staff_play_first_notes",
			},
		],
	}


# Module-owned badge definitions merged dynamically into AppState.get_badge_catalog().
func get_badge_definitions() -> Dictionary:
	var inst_id: String = get_id()
	var dname: String = get_display_name()
	return {
		inst_id + "_explorer": {
			"title": "%s Explorer" % dname,
			"desc": "Complete a %s track lesson." % dname,
			"color": get_color(),
			"icon": dname.substr(0, mini(3, dname.length())).to_upper(),
		},
	}


# Returns badge IDs unlocked by completing a session on this instrument.
func get_unlocked_badges_for_session(session_id: String, instrument_used: String) -> Array[String]:
	var inst_id: String = get_id()
	if session_id.begins_with(inst_id + "_") or instrument_used == inst_id:
		var defs: Dictionary = get_badge_definitions()
		var out: Array[String] = []
		for k in defs.keys():
			out.append(str(k))
		return out
	return []


# Lesson generator IDs directly owned by this module (dispatched via generate_lesson_exercises).
func get_supported_generators() -> PackedStringArray:
	return PackedStringArray()


func generate_lesson_exercises(_gen_id: String, _home_midi: int) -> Array[Dictionary]:
	return []


# Optional declarative hints for shared ExerciseGenerator lessons (Staff Reading, Scales, Pop, Multi-Octave).
func get_basics_notes_pool(home_midi: int) -> Array[int]:
	var rng: Vector2i = get_sprint_range()
	var root: int = clampi(home_midi, rng.x, rng.y - 7)
	return [root, root + 2, root + 4, root + 5, root + 7]


func get_scale_root_midi(scale_id: String, _two_octave: bool = false) -> int:
	var rng: Vector2i = get_sprint_range()
	if scale_id == "minor":
		return clampi(69 if rng.x >= 55 else 45, rng.x, maxi(rng.x, rng.y - 12))
	return clampi(60 if rng.x >= 55 else 48, rng.x, maxi(rng.x, rng.y - 12))


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================
# Each builder returns a lightweight handle Dictionary so screens never need
# hardcoded 9-instrument `match` blocks, while any brand-new module gets a
# polished, fully interactive UI out of the box!

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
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
		"%s Studio — tap notes below to hear & see %s notation, or turn on your mic!" % [get_display_name(), get_default_clef().capitalize()],
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(info_lbl)

	var nmode: String = get_notation_mode()
	var staff: StaffWidget = null
	var meter: PitchMeterWidget = null
	var vocal_lane: VocalPitchLaneWidget = null
	var tone_pill: ToneCoachPill = null
	var target_state := {"midi": get_studio_demo_notes()[0] if not get_studio_demo_notes().is_empty() else 60, "mic_on": false}

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	var mic_btn := Button.new()
	mic_btn.text = "Start Live Mic"
	mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(mic_btn, get_color(), get_accent_color(), Color.WHITE, 14)
	ctrl_row.add_child(mic_btn)

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		vocal_lane = VocalPitchLaneWidget.new()
		vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vocal_lane.custom_minimum_size = Vector2(0, 172)
		cv.add_child(vocal_lane)

		meter = PitchMeterWidget.new()
		meter.instrument_id = get_id()
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.custom_minimum_size = Vector2(0, 126)
		cv.add_child(meter)
	else:
		staff = StaffWidget.new()
		staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		staff.show_notes([int(target_state["midi"])], get_default_clef())
		staff.custom_minimum_size = Vector2(0, 142)
		cv.add_child(staff)

		if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
			meter = PitchMeterWidget.new()
			meter.instrument_id = get_id()
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(0, 44)
			cv.add_child(meter)
		else:
			tone_pill = ToneCoachPill.new()
			tone_pill.auto_hide_when_good = false
			tone_pill.visible = false
			tone_pill.set_idle()
			cv.add_child(tone_pill)

	var notes_flow := HFlowContainer.new()
	notes_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_flow.add_theme_constant_override("h_separation", 8)
	notes_flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(notes_flow)

	var inst_id: String = get_id()
	var timbre: String = get_timbre()
	var clef: String = get_default_clef()
	for mv in get_studio_demo_notes():
		var nb := Button.new()
		nb.text = "%s (%s)" % [MusicTheory.midi_to_full_name(mv), MusicTheory.midi_to_solfege(mv)]
		nb.custom_minimum_size = Vector2(72, 42)
		UITheme.style_button(nb, get_color(), get_accent_color(), Color.WHITE, 13)
		var note_m: int = mv
		nb.pressed.connect(func():
			target_state["midi"] = note_m
			AudioEngine.play_note(note_m, 0.95, timbre, 0.88)
			if staff != null:
				staff.show_notes([note_m], clef)
			if meter != null:
				meter.set_target_midi(note_m, inst_id)
			if vocal_lane != null:
				vocal_lane.configure_targets([note_m], 0.8, false)
			info_lbl.text = "%s: %s (%s) — %.1f Hz" % [
				get_display_name(),
				MusicTheory.midi_to_full_name(note_m),
				MusicTheory.midi_to_solfege(note_m),
				MusicTheory.midi_to_freq(float(note_m)),
			]
		)
		notes_flow.add_child(nb)

	var on_toggle_mic: Callable = ctx.get("on_toggle_mic", Callable())
	mic_btn.pressed.connect(func():
		target_state["mic_on"] = not bool(target_state["mic_on"])
		mic_btn.text = "Stop Mic" if bool(target_state["mic_on"]) else "Start Live Mic"
		if tone_pill != null:
			tone_pill.reset()
			tone_pill.visible = bool(target_state["mic_on"])
		if on_toggle_mic.is_valid():
			on_toggle_mic.call(inst_id, bool(target_state["mic_on"]))
	)

	return {
		"root": pane,
		"on_activate": func():
			if staff != null:
				staff.color_notes = AppState.get_color_keys_enabled()
				staff.queue_redraw()
			if meter != null:
				meter.set_target_midi(int(target_state["midi"]), inst_id)
			if vocal_lane != null:
				vocal_lane.configure_targets([int(target_state["midi"])], 0.8, false),
		"on_deactivate": func():
			target_state["mic_on"] = false
			mic_btn.text = "Start Live Mic"
			if tone_pill != null:
				tone_pill.reset()
				tone_pill.visible = false,
		"on_mic_pitch": func(info: Dictionary):
			if not bool(target_state["mic_on"]):
				return
			if vocal_lane != null:
				vocal_lane.feed_pitch(info, 0.05)
			if meter != null:
				meter.feed_pitch(info)
			if tone_pill != null:
				tone_pill.feed_pitch(inst_id, int(target_state["midi"]), info)
			if staff != null and bool(info.get("detected", false)):
				var hm: int = int(round(float(info.get("midi_float", 60.0))))
				staff.show_notes([hm], clef)
				info_lbl.text = "Mic heard: %s (%s) — %.1f Hz" % [
					str(info.get("full_name", "--")),
					MusicTheory.midi_to_solfege(hm),
					float(info.get("frequency", 0.0)),
				],
		"on_resize": func(_w: float): pass,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	# Clean universal Songbook stage obeying the 3-tier notation policy for ANY custom module!
	var guided_cues: bool = bool(ctx.get("guided_cues", true))
	var on_note_played: Callable = ctx.get("on_note_played", Callable())
	var get_target_midi: Callable = ctx.get("get_target_midi", Callable())
	var nmode: String = get_notation_mode()
	var inst_id: String = get_id()
	var timbre: String = get_timbre()

	var meter: PitchMeterWidget = null
	var piano: PianoWidget = null

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		meter = PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.tolerance_cents = 30.0
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(meter)
		meter.custom_minimum_size = Vector2(0, 126)
	elif nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		meter = PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(0, 44)

	if nmode != MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var rng: Vector2i = get_sprint_range()
		piano = PianoWidget.new()
		piano.set_range(clampi(rng.x, 36, 60), clampi(rng.y, 60, 84))
		piano.custom_minimum_size = Vector2(0, 148)
		piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piano.color_keys = guided_cues and AppState.get_color_keys_enabled()
		piano.show_labels = guided_cues
		piano.keyboard_input_enabled = true
		piano.note_pressed.connect(func(midi: int):
			AudioEngine.play_note(midi, 0.75, timbre, 0.85)
			if on_note_played.is_valid():
				on_note_played.call(midi)
		)
		parent.add_child(piano)
	else:
		var vrow := HFlowContainer.new()
		vrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vrow.alignment = FlowContainer.ALIGNMENT_CENTER
		vrow.add_theme_constant_override("h_separation", 10)
		parent.add_child(vrow)

		var tap_btn := Button.new()
		tap_btn.text = "Quiet Room: Advance Note"
		tap_btn.custom_minimum_size = Vector2(0, 44)
		UITheme.style_soft_button(tap_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13)
		tap_btn.pressed.connect(func():
			if get_target_midi.is_valid():
				var tm: int = int(get_target_midi.call())
				if tm >= 0:
					AudioEngine.play_note(tm, 0.65, timbre, 0.85)
					if on_note_played.is_valid():
						on_note_played.call(tm)
		)
		vrow.add_child(tap_btn)

	return {
		"piano": piano,
		"meter": meter,
	}


func build_pop_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	# Clean universal Pop Band stage obeying the 3-tier notation policy for ANY custom module!
	var staff_colors: bool = bool(ctx.get("staff_colors", true))
	var on_groove_hit: Callable = ctx.get("on_groove_hit", Callable())
	var nmode: String = get_notation_mode()
	var inst_id: String = get_id()

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var vlane := VocalPitchLaneWidget.new()
		vlane.compact_mode = true
		vlane.allow_octave_equiv = true
		vlane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(vlane)
		vlane.custom_minimum_size = Vector2(0, 120)

		var meter := PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(0, 44)
		return {"vocal_lane": vlane, "meter": meter}

	var hb := BoxContainer.new()
	hb.vertical = false
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 6)
	hb.add_child(left_v)

	var staff := StaffWidget.new()
	staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staff.color_notes = staff_colors
	left_v.add_child(staff)
	staff.custom_minimum_size = Vector2(0, 138)

	var meter: PitchMeterWidget = null
	if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		meter = PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_v.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(0, 44)

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 8)
	hb.add_child(side)

	var play_b := Button.new()
	play_b.text = "PLAY %s GROOVE" % get_display_name().to_upper()
	play_b.custom_minimum_size = Vector2(0, 50)
	UITheme.style_button(play_b, get_color(), get_accent_color(), Color.WHITE, 14)
	play_b.pressed.connect(func():
		if on_groove_hit.is_valid():
			on_groove_hit.call("D")
	)
	side.add_child(play_b)

	return {
		"staff": staff,
		"meter": meter,
		"stage_split": hb,
		"stage_side": side,
		"side_w": 220.0,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	# Clean universal Duet stage obeying the 3-tier notation policy for ANY custom module!
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p["num"])
	var nmode: String = get_notation_mode()
	var inst_id: String = get_id()
	var timbre: String = get_timbre()

	if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var vlane := VocalPitchLaneWidget.new()
		vlane.compact_mode = true
		vlane.allow_octave_equiv = true
		vlane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(vlane)
		vlane.custom_minimum_size = Vector2(0, 104)
		p["vocal_lane"] = vlane

		var meter := PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.tolerance_cents = 35.0
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(0, 44)
		p["meter"] = meter
		return

	if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		var meter := PitchMeterWidget.new()
		meter.instrument_id = inst_id
		meter.tolerance_cents = 28.0
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(meter)
		meter.set_thin_mode(true)
		meter.custom_minimum_size = Vector2(0, 44)
		p["meter"] = meter

	var rng: Vector2i = get_duet_range()
	var piano := PianoWidget.new()
	piano.set_range(clampi(rng.x, 36, 60), clampi(rng.y, 60, 84))
	piano.custom_minimum_size = Vector2(0, 152)
	piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piano.color_keys = AppState.get_color_keys_enabled()
	piano.show_labels = (str(p.get("diff", "medium")) != "hard")
	piano.keyboard_input_enabled = false
	piano.note_pressed.connect(func(midi: int):
		AudioEngine.play_note(midi, 0.72, timbre, 0.82)
		if on_note_input.is_valid():
			on_note_input.call(pnum, midi, "")
	)
	parent.add_child(piano)
	p["piano"] = piano
