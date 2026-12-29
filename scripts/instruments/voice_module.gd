class_name VoiceModule
extends InstrumentModule

# Self-contained InstrumentModule plugin for Singing (Voice).
# Enforces 3-tier notation policy: NOTATION_PITCH_BAR_ONLY — NEVER renders a StaffWidget,
# always using VocalPitchLaneWidget (with rising/falling live voice pitch line & glowing dot)
# and PitchMeterWidget with prominent target note & solfège labels.


# ==============================================================================
# 1. IDENTITY & METADATA
# ==============================================================================

func get_id() -> String:
	return MusicTheory.INSTRUMENT_VOICE


func get_display_name() -> String:
	return "Singing"


func get_tagline() -> String:
	return "Karaoke pitch coach, warm-ups & YouTube sing-along"


func get_color() -> Color:
	return UITheme.ROSE


func get_accent_color() -> Color:
	return UITheme.ROSE_SHADOW


func get_timbre() -> String:
	return "voice"


func get_category() -> String:
	return "voice"


# ==============================================================================
# 2. 3-TIER NOTATION POLICY & CAPABILITIES
# ==============================================================================

func get_notation_mode() -> String:
	return MusicTheory.NOTATION_PITCH_BAR_ONLY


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
	return Vector2i(60, 72)


func get_sprint_range() -> Vector2i:
	return Vector2i(60, 74)


func get_studio_demo_notes() -> Array[int]:
	return [60, 62, 64, 65, 67, 69, 71, 72]


# ==============================================================================
# 4. MINIATURE FLAG ICON DRAWING (InstrumentIconWidget)
# ==============================================================================

func draw_icon(canvas: Control, icon_size: Vector2) -> void:
	var cx: float = icon_size.x * 0.5
	var cy: float = icon_size.y * 0.5
	# Singing microphone icon
	canvas.draw_circle(Vector2(cx, cy - 3.0), 4.5, Color.WHITE)
	canvas.draw_line(Vector2(cx - 4.0, cy - 3.0), Vector2(cx + 4.0, cy - 3.0), Color("#9B5DE5"), 1.2)
	canvas.draw_arc(Vector2(cx, cy - 1.0), 6.2, 0.15 * PI, 0.85 * PI, 12, Color.WHITE, 1.8)
	canvas.draw_line(Vector2(cx, cy + 5.0), Vector2(cx, cy + 8.5), Color.WHITE, 1.8)
	canvas.draw_line(Vector2(cx - 4.0, cy + 8.5), Vector2(cx + 4.0, cy + 8.5), Color.WHITE, 1.8)


# ==============================================================================
# 5. PROCEDURAL AUDIO SYNTHESIS (AudioEngine)
# ==============================================================================

func sample_voice(voice: Dictionary, age: float, dur: float, dt: float, _rng: RandomNumberGenerator) -> float:
	# Warm sustained singing tone with gentle vibrato for easy pitch matching
	var phase: float = float(voice["phase"])
	var freq: float = float(voice["freq"])
	var attack: float = minf(1.0, age / 0.06)
	var release: float = 1.0
	if age > dur - 0.12:
		release = maxf(0.0, (dur - age) / 0.12)
	var env: float = attack * release
	var vib: float = 1.0
	if age > 0.18:
		vib += 0.0035 * sin(TAU * 5.2 * (age - 0.18))
	var s: float = sin(phase) * 0.74 + sin(phase * 2.0) * 0.20 + sin(phase * 3.0) * 0.06
	voice["phase"] = fmod(phase + TAU * freq * vib * dt, TAU * 12.0)
	return s * env * 0.90


# ==============================================================================
# 6. ACOUSTIC TONE COACH & INTONATION ADVICE
# ==============================================================================

func evaluate_technique(_target_midi: int, ctx: Dictionary) -> Dictionary:
	var rms: float = float(ctx.get("rms", 0.0))
	var clip_ratio: float = float(ctx.get("clip_ratio", 0.0))
	var noise_ratio: float = float(ctx.get("noise_ratio", 1.0))
	var aperiodicity: float = float(ctx.get("aperiodicity", 0.0))
	var harmonic_brightness: float = float(ctx.get("harmonic_brightness", 0.4))
	var pitch_std_cents: float = float(ctx.get("pitch_std_cents", 0.0))

	if clip_ratio >= 0.015 or (rms >= 0.30 and harmonic_brightness >= 1.5):
		return AcousticCoach._make_result(
			"pushing_voice",
			"warn",
			"EASY BREATH",
			"Singing a bit loudly/strained — relax your throat and let the voice float!",
			UITheme.RED
		)
	if rms >= AcousticCoach.SILENCE_RMS_GATE and rms < 0.055 and (noise_ratio >= 2.1 or aperiodicity >= 0.18):
		return AcousticCoach._make_result(
			"breathy_voice",
			"hint",
			"DEEPER BREATH",
			"A bit breathy — take a deeper belly breath for a clear, steady tone!",
			UITheme.BLUE
		)
	if pitch_std_cents > 20.0:
		return AcousticCoach._make_result(
			"shaky_pitch",
			"hint",
			"STEADY TONE",
			"Hold the center of the note smoothly!",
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
			"headline": "Slightly HIGH / Sharp (%+dc)" % int(round(cents_err)),
			"tip": "Relax your throat and aim slightly lower into the green zone.",
		}
	return {
		"status": "flat",
		"color": UITheme.BLUE if cents_err > -45.0 else UITheme.RED,
		"headline": "Slightly LOW / Flat (%+dc)" % int(round(cents_err)),
		"tip": "Take a nice breath, lift your eyebrows, and aim a touch higher!",
	}


# ==============================================================================
# 7. CURRICULUM, BADGES & EXERCISE HOOKS
# ==============================================================================

func get_basics_lesson_title() -> String:
	return "Find Your Singing Voice"


func get_spotlight_unit() -> Dictionary:
	return {
		"id": "unit_singing",
		"title": "Singing Studio: Voice, Pitch Meter & Melodies",
		"subtitle": "Sing into your mic, ride the pitch lane, and check the precision pitch meter!",
		"color": Color("#6D5B8F"),
		"lessons": [
			{
				"id": "sing_warmup",
				"title": "Steady Note Warm-Up",
				"subtitle": "Hold clear, steady pitches inside the green pitch-meter zone.",
				"xp": 35,
				"gems": 15,
				"icon": "LA",
				"generator": "sing_warmup",
			},
			{
				"id": "sing_solfege",
				"title": "Do – Re – Mi Steps",
				"subtitle": "Sing stepping patterns up and down the pitch lane!",
				"xp": 40,
				"gems": 18,
				"icon": "DO",
				"generator": "sing_solfege",
			},
			{
				"id": "sing_intervals",
				"title": "Vocal Jumps & Leaps",
				"subtitle": "Hit 3rds, 5ths, and octaves with your voice!",
				"xp": 45,
				"gems": 20,
				"icon": "JMP",
				"generator": "sing_intervals",
			},
			{
				"id": "sing_melodies",
				"title": "Mini Song Sing-Along",
				"subtitle": "Sing playful mini-melodies note by note!",
				"xp": 50,
				"gems": 25,
				"icon": "SNG",
				"generator": "sing_melodies",
			},
		],
	}


func get_badge_definitions() -> Dictionary:
	return {
		"songbird": {
			"title": "Super Songbird",
			"desc": "Complete a Singing lesson with pitch tracking.",
			"color": Color("#B85D7A"),
			"icon": "VOX",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	if session_id.begins_with("sing_"):
		return ["songbird"]
	return []


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"sing_warmup",
		"sing_solfege",
		"sing_intervals",
		"sing_melodies",
	])


func generate_lesson_exercises(gen_id: String, home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"sing_warmup":
			return [
				_make_mic_note_ex(home_midi, "Deep breath! Sing and hold %s ('Laaa')" % MusicTheory.midi_to_full_name(home_midi)),
				_make_mic_note_ex(home_midi + 2, "Step gently up and hold %s ('Laaa')" % MusicTheory.midi_to_full_name(home_midi + 2)),
				_make_mic_note_ex(home_midi + 4, "Smile bright and hold %s ('Miii')" % MusicTheory.midi_to_full_name(home_midi + 4)),
				_make_mic_note_ex(home_midi + 5, "Hold %s steady until the star ring fills!" % MusicTheory.midi_to_full_name(home_midi + 5)),
			]
		"sing_solfege":
			return [
				_make_mic_melody_ex([home_midi, home_midi + 2, home_midi + 4], "Climb the steps: Sing Do – Re – Mi!"),
				_make_mic_melody_ex([home_midi + 4, home_midi + 2, home_midi], "Slide back down: Sing Mi – Re – Do!"),
				_make_mic_melody_ex([home_midi, home_midi + 2, home_midi + 4, home_midi + 5], "Go one step higher: Do – Re – Mi – Fa!"),
				_make_mic_melody_ex([home_midi + 7, home_midi + 5, home_midi + 4, home_midi], "Gentle vocal wave: Sol – Fa – Mi – Do!"),
			]
		"sing_intervals":
			return [
				_make_mic_melody_ex([home_midi, home_midi + 4], "Sing a Happy Major 3rd jump (Do -> Mi)!"),
				_make_mic_melody_ex([home_midi, home_midi + 7], "Sing a Hero Perfect 5th jump (Do -> Sol)!"),
				_make_mic_melody_ex([home_midi, home_midi + 5, home_midi + 7], "Step & leap: Do -> Fa -> Sol!"),
				_make_mic_melody_ex([home_midi, home_midi + 12], "Big Octave Leap! Jump from low Do to high Do!"),
			]
		"sing_melodies":
			return [
				_make_mic_melody_ex([home_midi, home_midi, home_midi + 7, home_midi + 7], "Twinkle Twinkle opening: Do – Do – Sol – Sol!"),
				_make_mic_melody_ex([home_midi + 4, home_midi + 2, home_midi, home_midi + 2], "Mary Had a Little Lamb: Mi – Re – Do – Re!"),
				_make_mic_melody_ex([home_midi, home_midi + 2, home_midi + 4, home_midi], "Frère Jacques: Do – Re – Mi – Do!"),
				_make_mic_melody_ex([home_midi, home_midi + 4, home_midi + 7, home_midi + 4], "Happy Songbird Arpeggio: Do – Mi – Sol – Mi!"),
			]
		_:
			return []


func get_basics_notes_pool(home_midi: int) -> Array[int]:
	return [home_midi, home_midi + 2, home_midi + 4, home_midi + 5, home_midi + 7]


func get_scale_root_midi(_scale_id: String, _two_octave: bool = false) -> int:
	return 60


func _make_mic_note_ex(target_midi: int, prompt: String) -> Dictionary:
	return {
		"type": "mic_pitch_match",
		"prompt": prompt,
		"hint": "Tap Listen Again, then sing or play into your mic! Watch the green zone on the Pitch Meter.",
		"target_midi": target_midi,
		"hold_seconds": 0.72,
		"timbre": "voice",
	}


func _make_mic_melody_ex(midis: Array[int], prompt: String) -> Dictionary:
	return {
		"type": "mic_melody_sing",
		"prompt": prompt,
		"hint": "Listen to the melody first, then sing each glowing pitch bar in order!",
		"target_midis": midis,
		"hold_per_note": 0.55,
		"timbre": "voice",
	}


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================
# INVARIANT: Voice NEVER creates or renders a StaffWidget — always VocalPitchLaneWidget
# (with rising/falling pitch curve & glowing Voice Dot) + PitchMeterWidget!

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
	var inst_id: String = get_id()
	var state: Dictionary = {"mic_on": false, "free_tuner": false}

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

	var target_lbl := UITheme.make_label(
		"Turn on the mic, pick a Solfège target note, and watch both the Pitch Lane and Pitch Meter!",
		14,
		UITheme.TEXT_MUTED
	)
	cv.add_child(target_lbl)

	var ctrl_row := HFlowContainer.new()
	ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_theme_constant_override("h_separation", 8)
	ctrl_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(ctrl_row)

	var mic_btn := Button.new()
	mic_btn.text = "Start Live Singing Mic"
	mic_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(mic_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	ctrl_row.add_child(mic_btn)

	var free_btn := Button.new()
	free_btn.text = "Free Tuner Mode"
	free_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(free_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	ctrl_row.add_child(free_btn)

	# Singing ONLY: Vocal Pitch Lane + Pitch Meter (NO staff!)
	var vocal_lane := VocalPitchLaneWidget.new()
	vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vocal_lane.all_targets_completed.connect(func():
		AudioEngine.play_sfx_correct()
		target_lbl.text = "AWESOME! You held that note right in tune! Pick another note below!"
	)
	cv.add_child(vocal_lane)
	vocal_lane.custom_minimum_size = Vector2(0, 172)

	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.tolerance_cents = 28.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(meter)
	meter.custom_minimum_size = Vector2(0, 126)

	var init_vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var init_home: int = int(init_vr["home_midi"])
	vocal_lane.configure_targets([init_home], 0.8, false)
	meter.set_target_midi(init_home, inst_id)

	free_btn.pressed.connect(func():
		state["free_tuner"] = true
		var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		vocal_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.6, true)
		meter.set_target_midi(-1, inst_id)
		target_lbl.text = "Free Vocal Tuner — sing any note or try a vocal siren glide up and down!"
	)

	var solf_row := HFlowContainer.new()
	solf_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solf_row.add_theme_constant_override("h_separation", 8)
	solf_row.add_theme_constant_override("v_separation", 8)
	cv.add_child(solf_row)

	var scale_steps: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]
	var solf_labels: Array[String] = ["Do", "Re", "Mi", "Fa", "Sol", "La", "Ti", "High Do"]
	for i in range(scale_steps.size()):
		var sb := Button.new()
		sb.text = solf_labels[i]
		sb.custom_minimum_size = Vector2(68, 44)
		var step_semi: int = scale_steps[i]
		var col: Color = MusicTheory.midi_to_color(60 + step_semi)
		UITheme.style_button(sb, col, col.darkened(0.2), Color.WHITE, 14)
		sb.pressed.connect(func():
			state["free_tuner"] = false
			var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
			var target_m: int = int(vr["home_midi"]) + step_semi
			AudioEngine.play_note(target_m, 1.1, "voice", 0.85)
			vocal_lane.configure_targets([target_m], 0.8, false)
			meter.set_target_midi(target_m, inst_id)
			target_lbl.text = "Target: %s (%s) — sing and center the Pitch Meter!" % [
				MusicTheory.midi_to_full_name(target_m),
				MusicTheory.midi_to_solfege(target_m),
			]
		)
		solf_row.add_child(sb)

	var on_toggle_mic: Callable = ctx.get("on_toggle_mic", Callable())
	mic_btn.pressed.connect(func():
		state["mic_on"] = not bool(state["mic_on"])
		mic_btn.text = "Stop Mic" if bool(state["mic_on"]) else "Start Live Singing Mic"
		if on_toggle_mic.is_valid():
			on_toggle_mic.call(inst_id, bool(state["mic_on"]))
	)

	return {
		"root": pane,
		"vocal_lane": vocal_lane,
		"meter": meter,
		"on_activate": func():
			state["free_tuner"] = false
			var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
			var hm: int = int(vr["home_midi"])
			vocal_lane.configure_targets([hm], 0.8, false)
			meter.set_target_midi(hm, inst_id),
		"on_deactivate": func():
			state["mic_on"] = false
			mic_btn.text = "Start Live Singing Mic",
		"on_mic_pitch": func(info: Dictionary):
			if not bool(state["mic_on"]):
				return
			vocal_lane.feed_pitch(info, 0.05)
			meter.feed_pitch(info),
		"on_resize": func(_w: float): pass,
	}


func build_songbook_stage(parent: Control, ctx: Dictionary) -> Dictionary:
	var on_note_played: Callable = ctx.get("on_note_played", Callable())
	var get_target_midi: Callable = ctx.get("get_target_midi", Callable())
	var inst_id: String = get_id()

	# Singing ONLY: Scrolling vocal pitch bar above (in SongPlayAlongWidget) + PitchMeterWidget (NO staff!)
	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.tolerance_cents = 30.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(meter)
	meter.custom_minimum_size = Vector2(0, 126)

	var vrow := HFlowContainer.new()
	vrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vrow.alignment = FlowContainer.ALIGNMENT_CENTER
	vrow.add_theme_constant_override("h_separation", 10)
	vrow.add_theme_constant_override("v_separation", 8)
	parent.add_child(vrow)

	var ref_btn := Button.new()
	ref_btn.text = "Hear Target Note"
	ref_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(ref_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	ref_btn.pressed.connect(func():
		if get_target_midi.is_valid():
			var tm: int = int(get_target_midi.call())
			if tm >= 0:
				AudioEngine.play_note(tm, 0.9, "voice", 0.9)
	)
	vrow.add_child(ref_btn)

	var tap_btn := Button.new()
	tap_btn.text = "Quiet Room: Advance Note"
	tap_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(tap_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13)
	tap_btn.pressed.connect(func():
		if get_target_midi.is_valid():
			var tm: int = int(get_target_midi.call())
			if tm >= 0:
				AudioEngine.play_note(tm, 0.65, "voice", 0.85)
				if on_note_played.is_valid():
					on_note_played.call(tm)
	)
	vrow.add_child(tap_btn)

	return {
		"meter": meter,
	}


func build_pop_stage(parent: Control, _ctx: Dictionary) -> Dictionary:
	# Singing ONLY: Live rising/falling vocal pitch lane + thin precision meter (NO staff!)
	var vocal_lane := VocalPitchLaneWidget.new()
	vocal_lane.compact_mode = true
	vocal_lane.allow_octave_equiv = true
	vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vocal_lane)
	vocal_lane.custom_minimum_size = Vector2(0, 120)

	var meter := PitchMeterWidget.new()
	meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)

	return {
		"vocal_lane": vocal_lane,
		"meter": meter,
	}


func build_duet_stage(parent: Control, p: Dictionary, ctx: Dictionary) -> void:
	var on_note_input: Callable = ctx.get("on_note_input", Callable())
	var pnum: int = int(p.get("num", 1))

	# Singing ONLY: Live rising/falling vocal pitch lane + thin meter + tap reference buttons (NO staff!)
	var vlane := VocalPitchLaneWidget.new()
	vlane.compact_mode = true
	vlane.allow_octave_equiv = true
	vlane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vlane)
	vlane.custom_minimum_size = Vector2(0, 104)
	p["vocal_lane"] = vlane

	var meter := PitchMeterWidget.new()
	meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	meter.tolerance_cents = 35.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(meter)
	meter.set_thin_mode(true)
	meter.custom_minimum_size = Vector2(0, 44)
	p["meter"] = meter

	var note_row := HFlowContainer.new()
	note_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_row.alignment = FlowContainer.ALIGNMENT_CENTER
	note_row.add_theme_constant_override("h_separation", 6)
	note_row.add_theme_constant_override("v_separation", 6)
	parent.add_child(note_row)

	var duet_notes: Array[int] = [60, 62, 64, 65, 67, 69, 71, 72]
	for mv in duet_notes:
		var nb := Button.new()
		nb.text = "%s (%s)" % [MusicTheory.midi_to_note_name(mv), MusicTheory.midi_to_solfege(mv)]
		nb.custom_minimum_size = Vector2(0, 40)
		UITheme.style_soft_button(nb, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 13)
		var note_m: int = mv
		nb.pressed.connect(func():
			AudioEngine.play_note(note_m, 0.75, "voice", 0.85)
			if on_note_input.is_valid():
				on_note_input.call(pnum, note_m, "")
		)
		note_row.add_child(nb)
