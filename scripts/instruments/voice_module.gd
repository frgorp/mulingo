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
		"subtitle": "Sing into your mic, ride the glowing pitch lane & sirens, and tune every phrase!",
		"color": Color("#6D5B8F"),
		"song_milestone": {
			"mode": "karaoke",
			"song_id": "twinkle",
			"title": "Karaoke Milestone: Twinkle Starlight",
		},
		"lessons": [
			{
				"id": "sing_sirens",
				"title": "Vocal Sirens & Smooth Pitch Glides",
				"subtitle": "Warm up your breath and glide smoothly up and back down glowing siren curves!",
				"xp": 35,
				"gems": 15,
				"icon": "GLD",
				"generator": "sing_sirens",
			},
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
		"vocal_glide_pro": {
			"title": "Siren Glider",
			"desc": "Master smooth Vocal Sirens or Chest-to-Head Register Bridges!",
			"color": Color("#9B5DE5"),
			"icon": "GLD",
		},
	}


func get_unlocked_badges_for_session(session_id: String, _instrument_used: String) -> Array[String]:
	var badges: Array[String] = []
	if session_id.begins_with("sing_"):
		badges.append("songbird")
	if session_id == "sing_sirens" or session_id == "sing_register_bridge":
		badges.append("vocal_glide_pro")
	return badges


func get_supported_generators() -> PackedStringArray:
	return PackedStringArray([
		"sing_warmup",
		"sing_solfege",
		"sing_intervals",
		"sing_melodies",
		"sing_sirens",
		"sing_agility_runs",
		"sing_pop_hooks",
		"sing_rhythm_phrasing",
		"sing_register_bridge",
	])


func generate_lesson_exercises(gen_id: String, home_midi: int) -> Array[Dictionary]:
	match gen_id:
		"sing_sirens":
			var m0: String = MusicTheory.midi_to_full_name(home_midi)
			var m4: String = MusicTheory.midi_to_full_name(home_midi + 4)
			var m7: String = MusicTheory.midi_to_full_name(home_midi + 7)
			var m12: String = MusicTheory.midi_to_full_name(home_midi + 12)
			var siren_teach: Dictionary = {
				"title": "Relaxed Breath & Smooth Vocal Sirens",
				"body": "Stand or sit tall, drop your shoulders, and take a calm belly breath! Hum 'Nnnn-oooo' like a gentle breeze — slide smoothly up to the peak and float back home without pushing your throat.",
				"midis": [home_midi, home_midi + 4, home_midi + 7, home_midi + 4, home_midi],
				"key_signature": "C",
				"time_signature": "",
				"rhythm_symbol": "",
				"timbre": "voice",
			}
			return [
				_make_mic_glide_ex(
					home_midi,
					home_midi + 4,
					home_midi,
					"Gentle 3rd Siren: Hum smoothly from %s up to %s and glide back home!" % [m0, m4],
					"Keep your jaw loose and hum 'Mmmm-oooo' — follow the glowing curve through Start → Peak → Home!",
					siren_teach
				),
				_make_mic_glide_ex(
					home_midi,
					home_midi + 7,
					home_midi,
					"5th Vocal Rollercoaster: Glide from %s up to %s and float smoothly down!" % [m0, m7],
					"Stay light and airy as you climb to the peak — imagine your voice floating upward like a kite!"
				),
				_make_mic_glide_ex(
					home_midi,
					home_midi + 12,
					home_midi,
					"Full Octave Siren! Sweep effortlessly from %s up to high %s and back home!" % [m0, m12],
					"Don't get louder at the top — lighten your voice and let a smooth stream of air carry you over the octave!"
				),
				_make_mic_note_ex(
					home_midi,
					"Warm-Up Home Lock: Settle into a calm, steady %s ('Laaa')!" % m0
				),
			]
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
		"sing_agility_runs":
			var agility_teach: Dictionary = {
				"title": "Vocal Agility: Pentatonic Runs & Crisp Arpeggios",
				"body": "Great pop & R&B runs feel light, bouncy, and clean — never heavy! Keep your breath flowing steadily while tapping each note cleanly like stepping stones.",
				"midis": [home_midi, home_midi + 4, home_midi + 7, home_midi + 4, home_midi],
				"key_signature": "C",
				"time_signature": "",
				"rhythm_symbol": "",
				"timbre": "voice",
			}
			var ex0: Dictionary = _make_mic_melody_ex(
				[home_midi, home_midi + 4, home_midi + 7, home_midi + 4, home_midi],
				"Crisp Arpeggio Bounce: Sing Do – Mi – Sol – Mi – Do!",
				0.44,
				"Keep each note clean and buoyant on 'La' — imagine bouncing lightly across stones!"
			)
			ex0["teach_card"] = agility_teach
			return [
				ex0,
				_make_mic_melody_ex(
					[home_midi, home_midi + 2, home_midi + 4, home_midi + 7, home_midi + 9, home_midi + 7],
					"Pop Pentatonic Climb: Flow smoothly up Do – Re – Mi – Sol – La – Sol!",
					0.42,
					"Connect all 6 pentatonic notes in ONE smooth breath without squeezing your throat!"
				),
				_make_mic_melody_ex(
					[home_midi + 9, home_midi + 7, home_midi + 4, home_midi + 2, home_midi],
					"Smooth Descending Riff: Cascade down La – Sol – Mi – Re – Do!",
					0.42,
					"Keep your posture tall even as the pitch descends — don't drop your chin!"
				),
				_make_mic_melody_ex(
					[home_midi, home_midi + 4, home_midi + 7, home_midi + 12, home_midi + 7, home_midi + 4, home_midi],
					"Star Octave Arpeggio: Do – Mi – Sol – High Do – Sol – Mi – Do!",
					0.42,
					"Lighten up right before High Do so the top note rings bright and effortless!"
				),
			]
		"sing_pop_hooks":
			var pop_teach: Dictionary = {
				"title": "Pop Chorus Hooks: Breath & Bright Resonance",
				"body": "Modern pop hooks soar over the I – V – vi – IV progression! Take a silent catch-breath before each hook, smile slightly with your cheekbones for bright resonance, and land cleanly on the target bars.",
				"midis": [home_midi + 4, home_midi + 7, home_midi + 9, home_midi + 7, home_midi + 4],
				"key_signature": "C",
				"time_signature": "",
				"rhythm_symbol": "",
				"timbre": "voice",
			}
			var p0: Dictionary = _make_mic_melody_ex(
				[home_midi + 4, home_midi + 7, home_midi + 9, home_midi + 7, home_midi + 4],
				"Pop Hook 1 (Over I – V): Sing the Starlight Chorus lift (Mi – Sol – La – Sol – Mi)!",
				0.48,
				"Bright forward resonance! Imagine your voice ringing out toward the back of the room!"
			)
			p0["teach_card"] = pop_teach
			return [
				p0,
				_make_mic_melody_ex(
					[home_midi + 5, home_midi + 7, home_midi + 9, home_midi + 12],
					"Pop Hook 2 (Pre-Chorus Build): Lift smoothly up Fa – Sol – La – High Do!",
					0.48,
					"Take a full, quiet breath first and let the air carry the energy up to High Do!"
				),
				_make_mic_melody_ex(
					[home_midi + 9, home_midi + 7, home_midi + 5, home_midi + 4, home_midi + 2],
					"Pop Hook 3 (Expressive vi – IV): Sing this smooth heartfelt chorus line!",
					0.48,
					"Keep your tone warm and connected — smooth legato vowels make pop melodies shine!"
				),
				_make_mic_melody_ex(
					[home_midi + 7, home_midi + 9, home_midi + 7, home_midi + 4, home_midi + 2, home_midi],
					"Pop Chorus Finale: Sing the anthem hook and land right on home Do!",
					0.46,
					"Support the final note with steady breath so it stays centered in the green zone!"
				),
			]
		"sing_rhythm_phrasing":
			return [
				{
					"type": "rhythm_tap",
					"prompt": "Vocal Groove 1: Feel the Pop Backbeat — tap steady beats 1, 2, 3, 4!",
					"hint": "Nod your head gently with the click and lock right onto every glowing beat!",
					"bpm": 92,
					"beats": [0.0, 1.0, 2.0, 3.0],
					"total_beats": 4.0,
					"timbre": "voice",
				},
				_make_mic_melody_ex(
					[home_midi, home_midi + 4, home_midi + 4, home_midi + 7],
					"Vocal Phrase 1: Sing a punchy on-the-beat pop hook (Do – Mi – Mi – Sol)!",
					0.45,
					"Start each note cleanly right with your breath — crisp entrances lock you into the groove!"
				),
				{
					"type": "rhythm_tap",
					"prompt": "Vocal Groove 2: Syncopated Pop Chorus Bounce (1 – 2 & – 3 – 4)!",
					"hint": "Feel the quick upbeat lift right after beat 2 — just like a real pop chorus!",
					"bpm": 90,
					"beats": [0.0, 1.0, 1.5, 2.0, 3.0],
					"total_beats": 4.0,
					"timbre": "voice",
				},
				_make_mic_melody_ex(
					[home_midi + 7, home_midi + 7, home_midi + 4, home_midi + 2, home_midi],
					"Vocal Phrase 2: Sing the groovy chorus turnaround home (Sol – Sol – Mi – Re – Do)!",
					0.45,
					"Keep your breath buoyant and land warmly on the final home note!"
				),
			]
		"sing_register_bridge":
			var m0: String = MusicTheory.midi_to_full_name(home_midi)
			var m2: String = MusicTheory.midi_to_full_name(home_midi + 2)
			var m9: String = MusicTheory.midi_to_full_name(home_midi + 9)
			var m12: String = MusicTheory.midi_to_full_name(home_midi + 12)
			var m14: String = MusicTheory.midi_to_full_name(home_midi + 14)
			var bridge_teach: Dictionary = {
				"title": "Smooth Chest-to-Head Voice Bridge (Passaggio)",
				"body": "Every singer has a natural bridge between warm low Chest Voice and bright floating Head Voice! Instead of pushing louder as you climb, round your lips into a soft 'Oooo' and let your voice thin out smoothly like silk.",
				"midis": [home_midi, home_midi + 7, home_midi + 12, home_midi + 7, home_midi],
				"key_signature": "C",
				"time_signature": "",
				"rhythm_symbol": "",
				"timbre": "voice",
			}
			return [
				_make_mic_glide_ex(
					home_midi + 2,
					home_midi + 9,
					home_midi + 2,
					"Middle Bridge Glide: Float gently on 'Oooo' from %s up to %s and back!" % [m2, m9],
					"Relax your tongue & jaw — soften slightly in the middle so there's zero vocal crack!",
					bridge_teach
				),
				_make_mic_glide_ex(
					home_midi,
					home_midi + 12,
					home_midi,
					"Chest-to-Head Octave Bridge: Glide seamlessly from warm %s into floating %s and back!" % [m0, m12],
					"Imagine humming through a straw — steady gentle airflow bridges chest and head voice effortlessly!"
				),
				_make_mic_melody_ex(
					[home_midi, home_midi + 7, home_midi + 12, home_midi + 7, home_midi],
					"Bridge Leaps: Sing Do – Sol – High Do – Sol – Do with a relaxed throat!",
					0.48,
					"Lift your soft palate (like the start of a tiny yawn) before jumping up to High Do!"
				),
				_make_mic_glide_ex(
					home_midi + 2,
					home_midi + 14,
					home_midi + 2,
					"Extended Head-Voice Float: Siren lightly from %s up to soaring %s and back down!" % [m2, m14],
					"Keep the top note light, effortless, and floating — zero neck tension!"
				),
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


func _make_mic_melody_ex(
	midis: Array[int],
	prompt: String,
	hold_per_note: float = 0.55,
	hint_text: String = "Listen to the melody first, then sing each glowing pitch bar in order!"
) -> Dictionary:
	return {
		"type": "mic_melody_sing",
		"prompt": prompt,
		"hint": hint_text,
		"target_midis": midis,
		"hold_per_note": hold_per_note,
		"timbre": "voice",
	}


func _make_mic_glide_ex(
	start_midi: int,
	peak_midi: int,
	end_midi: int,
	prompt: String,
	hint_text: String,
	teach_card: Dictionary = {}
) -> Dictionary:
	var ex: Dictionary = {
		"type": "mic_vocal_glide",
		"prompt": prompt,
		"hint": hint_text,
		"start_midi": start_midi,
		"peak_midi": peak_midi,
		"end_midi": end_midi,
		"timbre": "voice",
	}
	if not teach_card.is_empty():
		ex["teach_card"] = teach_card
	return ex


# ==============================================================================
# 8. POLYMORPHIC UI STAGE BUILDERS (Studio, Songbook, Pop Band, Duet)
# ==============================================================================
# INVARIANT: Voice NEVER creates or renders a StaffWidget — always VocalPitchLaneWidget
# (with rising/falling pitch curve & glowing Voice Dot) + PitchMeterWidget!

func build_studio_pane(parent: Control, ctx: Dictionary) -> Dictionary:
	var inst_id: String = get_id()
	var state: Dictionary = {"mic_on": false, "free_tuner": false, "siren_mode": false, "siren_span_idx": 0}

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
		"Turn on the mic, pick a Solfège target note, or tap Siren Glide Warm-Up to warm up your voice!",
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

	var siren_btn := Button.new()
	siren_btn.text = "Siren Glide Warm-Up"
	siren_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(siren_btn, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 14)
	ctrl_row.add_child(siren_btn)

	# 1-tap home-key ear anchor so the singer locks onto Do before singing
	var anchor_btn := Button.new()
	anchor_btn.text = "Key Anchor (Do-Mi-Sol-Do)"
	anchor_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_soft_button(anchor_btn, UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 14)
	anchor_btn.pressed.connect(func():
		var vr_a: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		var root_a: int = int(vr_a["home_midi"])
		VocalCoachAnalyzer.play_tonal_anchor(root_a)
		target_lbl.text = "Key Anchor: %s home key (Do–Mi–Sol–Do) — now sing your home Do!" % MusicTheory.midi_to_full_name(root_a)
	)
	ctrl_row.add_child(anchor_btn)

	# Live Vocal Coach (stability / scoop / drift) feeding a subtle badge inside the pitch lane
	var coach := VocalCoachAnalyzer.new()
	var coach_state: Dictionary = {"tick": 0.0, "last_us": 0}

	# Singing ONLY: Vocal Pitch Lane + Pitch Meter (NO staff!)
	var vocal_lane := VocalPitchLaneWidget.new()
	vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(vocal_lane)
	vocal_lane.custom_minimum_size = Vector2(0, 172)

	var meter := PitchMeterWidget.new()
	meter.instrument_id = inst_id
	meter.tolerance_cents = 28.0
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(meter)
	meter.custom_minimum_size = Vector2(0, 126)

	vocal_lane.target_note_locked.connect(func(step_idx: int):
		if vocal_lane.is_glide_mode() and step_idx + 1 < vocal_lane.target_midis.size():
			meter.set_target_midi(vocal_lane.target_midis[step_idx + 1], inst_id)
	)
	vocal_lane.all_targets_completed.connect(func():
		AudioEngine.play_sfx_correct()
		if vocal_lane.is_glide_mode():
			target_lbl.text = "SMOOTH SIREN! Voice warmed up — tap Siren Glide Warm-Up again for the next span!"
		else:
			target_lbl.text = "AWESOME! You held that note right in tune! Pick another note below!"
	)

	var init_vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var init_home: int = int(init_vr["home_midi"])
	vocal_lane.configure_targets([init_home], 0.8, false)
	meter.set_target_midi(init_home, inst_id)

	var on_toggle_mic: Callable = ctx.get("on_toggle_mic", Callable())

	free_btn.pressed.connect(func():
		state["free_tuner"] = true
		state["siren_mode"] = false
		coach.reset()
		vocal_lane.clear_coach_hint()
		var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		vocal_lane.configure_targets([int(vr["min_midi"]), int(vr["max_midi"])], 0.6, true)
		meter.set_target_midi(-1, inst_id)
		target_lbl.text = "Free Vocal Tuner — sing any note or try a vocal siren glide up and down!"
	)

	siren_btn.pressed.connect(func():
		state["free_tuner"] = false
		state["siren_mode"] = true
		coach.reset()
		vocal_lane.clear_coach_hint()
		var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
		var hm: int = int(vr["home_midi"])
		var spans: Array[int] = [4, 7, 12]
		var idx: int = int(state["siren_span_idx"]) % spans.size()
		var span: int = spans[idx]
		state["siren_span_idx"] = idx + 1
		vocal_lane.configure_glide(hm, hm + span, hm)
		meter.set_target_midi(hm, inst_id)
		AudioEngine.play_melody([hm, hm + span, hm], 0.24, "voice", 0.22)
		target_lbl.text = "Siren Glide Warm-Up (%s → %s → %s) — hum smoothly along the glowing curve!" % [
			MusicTheory.midi_to_full_name(hm),
			MusicTheory.midi_to_full_name(hm + span),
			MusicTheory.midi_to_full_name(hm),
		]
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
		sb.custom_minimum_size = Vector2(64, 44)
		var step_semi: int = scale_steps[i]
		var col: Color = MusicTheory.midi_to_color(60 + step_semi)
		UITheme.style_button(sb, col, col.darkened(0.2), Color.WHITE, 14)
		sb.pressed.connect(func():
			state["free_tuner"] = false
			state["siren_mode"] = false
			coach.reset()
			vocal_lane.clear_coach_hint()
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

	mic_btn.pressed.connect(func():
		state["mic_on"] = not bool(state["mic_on"])
		mic_btn.text = "Stop Mic" if bool(state["mic_on"]) else "Start Live Singing Mic"
		coach.reset()
		vocal_lane.clear_coach_hint()
		if on_toggle_mic.is_valid():
			on_toggle_mic.call(inst_id, bool(state["mic_on"]))
	)

	return {
		"root": pane,
		"vocal_lane": vocal_lane,
		"meter": meter,
		"siren_btn": siren_btn,
		"anchor_btn": anchor_btn,
		"coach": coach,
		"on_activate": func():
			state["free_tuner"] = false
			state["siren_mode"] = false
			coach.reset()
			vocal_lane.clear_coach_hint()
			var vr: Dictionary = MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
			var hm: int = int(vr["home_midi"])
			vocal_lane.configure_targets([hm], 0.8, false)
			meter.set_target_midi(hm, inst_id),
		"on_deactivate": func():
			state["mic_on"] = false
			coach.reset()
			vocal_lane.clear_coach_hint()
			mic_btn.text = "Start Live Singing Mic",
		"on_mic_pitch": func(info: Dictionary):
			if not bool(state["mic_on"]):
				return
			vocal_lane.feed_pitch(info, 0.05)
			meter.feed_pitch(info)
			# Live Vocal Coach: targeted notes use the active bar, Free Tuner uses hysteresis hold
			var now_us: int = Time.get_ticks_usec()
			var last_us: int = int(coach_state["last_us"])
			var dt: float = clampf(float(now_us - last_us) / 1000000.0, 0.01, 0.12) if last_us > 0 else 0.05
			coach_state["last_us"] = now_us
			if bool(state["siren_mode"]):
				return
			var det: bool = bool(info.get("detected", false))
			var mf: float = float(info.get("midi_float", -1.0)) if det else -1.0
			var rms_v: float = float(info.get("rms", -1.0))
			if bool(state["free_tuner"]) or vocal_lane.free_tuner_mode:
				coach.feed_free_sample(mf, rms_v, dt)
			elif vocal_lane.current_step < vocal_lane.target_midis.size():
				var tgt: int = vocal_lane.target_midis[vocal_lane.current_step]
				var cents_v: float = MusicTheory.signed_cents_error(mf, tgt) if det else 0.0
				coach.feed_sample(tgt, mf, cents_v, rms_v, dt, vocal_lane.current_step)
			coach_state["tick"] = float(coach_state["tick"]) + dt
			if float(coach_state["tick"]) >= 0.5:
				coach_state["tick"] = 0.0
				var hint: Dictionary = coach.get_live_hint()
				var badge: String = str(hint.get("badge", ""))
				if badge.is_empty():
					vocal_lane.clear_coach_hint()
				else:
					vocal_lane.set_coach_hint(badge, hint.get("color", Color.WHITE) as Color),
		"on_resize": func(w: float):
			var compact_m: bool = w > 1.0 and w < 560.0
			meter.set_thin_mode(compact_m)
			meter.custom_minimum_size = Vector2(0, 44 if compact_m else 126),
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
