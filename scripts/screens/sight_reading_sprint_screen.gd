class_name SightReadingSprintScreen
extends VBoxContainer

# 60-Second Sight-Reading Sprint & Weak-Notes Focus Trainer!
# Enforces Mulingo's 3-Tier Instrument Notation Policy:
#   - Set-Pitch Instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet):
#       Classic black-ink StaffWidget ONLY (NEVER a pitch bar!).
#   - Variable-Pitch Bowed Strings (Violin, Cello):
#       Classic black-ink StaffWidget + sleek 44px thin PitchMeterWidget.
#   - Singing (Voice):
#       VocalPitchLaneWidget + clear Target/Heard Note Display (NO staff!).
#
# Supports 4 seamless answer inputs:
#   1. Responsive 7-letter Note Pad (+ Flat / Natural / Sharp modifier) OR Interactive Instrument Underneath
#      (Piano Keys, Guitar/Ukulele Neck, Violin/Cello Fingerboard, Dizi Clickable Holes, Flute Keys, Trumpet Valves!)
#   2. Native USB / Bluetooth MIDI keyboard (MidiInputEngine.note_on)
#   3. Live Microphone pitch detection (MicPitchEngine.pitch_updated)
#   4. PC keyboard shortcuts (A..G note letters, [ / ] accidentals, Space to hear, Enter to blow wind/brass)

signal celebration_requested

const SPRINT_DURATION_SEC := 60.0
const WEAK_DRILL_COUNT := 12
const SMALL_MOBILE_BREAKPOINT := 560.0
const NOTE_LETTERS := ["C", "D", "E", "F", "G", "A", "B"]
const LETTER_TO_PC := {
	"C": 0,
	"D": 2,
	"E": 4,
	"F": 5,
	"G": 7,
	"A": 9,
	"B": 11,
}

# Header controls
var _hdr_card: PanelContainer
var _header_top: BoxContainer
var _title_lbl: Label
var _mode_tray: PanelContainer
var _mode_btns: Dictionary = {} # "sprint" | "weak" -> {btn, color}
var _start_btn: Button
var _mastered_pill: PanelContainer
var _mastered_lbl: Label
var _best_pill: PanelContainer
var _best_lbl: Label
var _weak_pill: PanelContainer
var _weak_lbl: Label
var _midi_pill: PanelContainer
var _midi_lbl: Label

# Stage card & HUD
var _stage_card: PanelContainer
var _hud_box: BoxContainer
var _tools_flow: HFlowContainer
var _timer_pill: PanelContainer
var _timer_lbl: Label
var _score_pill: PanelContainer
var _score_lbl: Label
var _speed_pill: PanelContainer
var _speed_lbl: Label
var _streak_pill: PanelContainer
var _streak_lbl: Label
var _hear_btn: Button
var _mic_btn: Button
var _piano_toggle_btn: Button
var _progress_bar: ProgressBar

# Notation slot (rebuilt cleanly per instrument to strictly obey 3-Tier Policy)
var _notation_slot: VBoxContainer
var _staff: StaffWidget = null
var _pitch_meter: PitchMeterWidget = null
var _vocal_lane: VocalPitchLaneWidget = null
var _tone_pill: ToneCoachPill = null
var _voice_note_panel: PanelContainer = null
var _voice_target_lbl: Label = null
var _voice_heard_lbl: Label = null

# Feedback & answer input controls
var _feedback_panel: PanelContainer
var _feedback_lbl: Label
var _input_box: VBoxContainer
var _note_pad_box: VBoxContainer
var _acc_btns: Dictionary = {} # -1 | 0 | 1 -> Button
var _note_grid: GridContainer
var _note_btns: Dictionary = {} # "C".."B" -> Button
var _instrument_box: VBoxContainer
var _piano: PianoWidget = null
var _guitar: GuitarFretboardWidget = null
var _ukulele: UkuleleFretboardWidget = null
var _bowed: BowedStringWidget = null
var _wind: WindFingeringWidget = null
var _trumpet: TrumpetValveWidget = null
var _wind_breath_btn: Button = null
var _wind_clear_btn: Button = null
var _wind_blow_btn: Button = null
var _trumpet_clear_btn: Button = null
var _trumpet_blow_btn: Button = null
var _active_instrument_widget: Control = null

# End-of-sprint summary banner
var _summary_card: PanelContainer
var _summary_title_lbl: Label
var _summary_new_best_pill: PanelContainer
var _summary_stats_flow: HFlowContainer
var _summary_weak_lbl: Label
var _summary_weak_btn: Button
var _summary_again_btn: Button

# Session state
var _mode: String = "sprint" # "sprint" or "weak"
var _is_running: bool = false
var _time_remaining: float = SPRINT_DURATION_SEC
var _elapsed_sec: float = 0.0
var _cards: Array[Dictionary] = []
var _card_idx: int = 0
var _score: int = 0
var _attempts: int = 0
var _streak: int = 0
var _best_streak: int = 0
var _best_scores: Dictionary = {} # instrument_id -> int
var _missed_counts: Dictionary = {} # midi -> miss count in current run
var _accidental_mod: int = 0 # -1 flat, 0 natural, +1 sharp
var _use_piano_input: bool = false
var _mic_enabled: bool = false
var _mic_hold_sec: float = 0.0
var _mic_cooldown: float = 0.0
var _flash_timer: float = 0.0
var _flash_kind: String = "" # "hit" | "miss" | ""
var _built_instrument: String = ""
var _current_target_midi: int = 60


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()

	if not MidiInputEngine.note_on.is_connected(_on_midi_note_on):
		MidiInputEngine.note_on.connect(_on_midi_note_on)
	if not MidiInputEngine.devices_changed.is_connected(_on_midi_devices_changed):
		MidiInputEngine.devices_changed.connect(_on_midi_devices_changed)
	if not MicPitchEngine.pitch_updated.is_connected(_on_mic_pitch_updated):
		MicPitchEngine.pitch_updated.connect(_on_mic_pitch_updated)

	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	refresh()


func _exit_tree() -> void:
	if MidiInputEngine.note_on.is_connected(_on_midi_note_on):
		MidiInputEngine.note_on.disconnect(_on_midi_note_on)
	if MidiInputEngine.devices_changed.is_connected(_on_midi_devices_changed):
		MidiInputEngine.devices_changed.disconnect(_on_midi_devices_changed)
	if MicPitchEngine.pitch_updated.is_connected(_on_mic_pitch_updated):
		MicPitchEngine.pitch_updated.disconnect(_on_mic_pitch_updated)
	if _mic_enabled:
		_mic_enabled = false
		MicPitchEngine.stop_listening()


func _build_ui() -> void:
	# --- HEADER CARD ---
	_hdr_card = PanelContainer.new()
	_hdr_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(_hdr_card)

	var hdr_v := VBoxContainer.new()
	hdr_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_v.add_theme_constant_override("separation", 10)
	_hdr_card.add_child(hdr_v)

	_header_top = BoxContainer.new()
	_header_top.vertical = false
	_header_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_top.add_theme_constant_override("separation", 12)
	hdr_v.add_child(_header_top)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_v.add_theme_constant_override("separation", 6)
	_header_top.add_child(title_v)

	var title_row := HFlowContainer.new()
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_theme_constant_override("h_separation", 12)
	title_row.add_theme_constant_override("v_separation", 6)
	title_v.add_child(title_row)

	_title_lbl = UITheme.make_heading("Sight-Reading Sprint", 21, UITheme.TEXT_DARK)
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_title_lbl)

	# Compact segmented mode toggle: 60s Sprint | Weak Notes Focus
	_mode_tray = PanelContainer.new()
	_mode_tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mt_sb := StyleBoxFlat.new()
	mt_sb.bg_color = Color("#EDE4D5")
	mt_sb.border_color = UITheme.BORDER_HAIRLINE
	mt_sb.set_border_width_all(1)
	mt_sb.set_corner_radius_all(13)
	mt_sb.anti_aliasing = true
	mt_sb.content_margin_left = 4
	mt_sb.content_margin_right = 4
	mt_sb.content_margin_top = 4
	mt_sb.content_margin_bottom = 4
	_mode_tray.add_theme_stylebox_override("panel", mt_sb)
	title_row.add_child(_mode_tray)

	var mode_hb := HBoxContainer.new()
	mode_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_hb.add_theme_constant_override("separation", 4)
	_mode_tray.add_child(mode_hb)

	var mode_defs := [
		{"id": "sprint", "label": "60s Sprint", "color": UITheme.ORANGE},
		{"id": "weak", "label": "Weak Notes Focus", "color": UITheme.TEAL},
	]
	for raw_md in mode_defs:
		var md: Dictionary = raw_md
		var mid: String = str(md["id"])
		var mcol: Color = md["color"] as Color
		var mb := Button.new()
		mb.text = str(md["label"])
		mb.custom_minimum_size = Vector2(0, 34)
		mb.pressed.connect(func(): _select_sprint_mode(mid))
		_mode_btns[mid] = {"btn": mb, "color": mcol}
		mode_hb.add_child(mb)

	_start_btn = Button.new()
	_start_btn.text = "START SPRINT"
	_start_btn.custom_minimum_size = Vector2(158, 46)
	_start_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_start_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15)
	_start_btn.pressed.connect(_on_start_stop_pressed)
	_header_top.add_child(_start_btn)

	# Compact Stats Strip
	var stats_flow := HFlowContainer.new()
	stats_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_flow.add_theme_constant_override("h_separation", 8)
	stats_flow.add_theme_constant_override("v_separation", 6)
	hdr_v.add_child(stats_flow)

	_best_pill = UITheme.make_pill("Best: 0", UITheme.GOLD_TINT, UITheme.YELLOW_SHADOW, 12)
	_best_lbl = _best_pill.get_child(0) as Label
	stats_flow.add_child(_best_pill)

	_weak_pill = UITheme.make_pill("Focus: C4 · D4 · E4", Color("#FBF0E6"), UITheme.ORANGE_SHADOW, 12)
	_weak_lbl = _weak_pill.get_child(0) as Label
	stats_flow.add_child(_weak_pill)

	_midi_pill = UITheme.make_pill("MIDI Connected", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 12)
	_midi_lbl = _midi_pill.get_child(0) as Label
	_midi_pill.visible = false
	stats_flow.add_child(_midi_pill)

	# --- ACTIVE READING STAGE CARD ---
	_stage_card = PanelContainer.new()
	_stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())
	add_child(_stage_card)

	var stage_v := VBoxContainer.new()
	stage_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_v.add_theme_constant_override("separation", 10)
	_stage_card.add_child(stage_v)

	# Top Sprint HUD Strip
	_hud_box = BoxContainer.new()
	_hud_box.vertical = false
	_hud_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_box.add_theme_constant_override("separation", 8)
	stage_v.add_child(_hud_box)

	var metrics_flow := HFlowContainer.new()
	metrics_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	metrics_flow.add_theme_constant_override("h_separation", 8)
	metrics_flow.add_theme_constant_override("v_separation", 6)
	_hud_box.add_child(metrics_flow)

	_timer_pill = UITheme.make_pill("60s", UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 14)
	_timer_lbl = _timer_pill.get_child(0) as Label
	metrics_flow.add_child(_timer_pill)

	_score_pill = UITheme.make_pill("Score: 0", UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13)
	_score_lbl = _score_pill.get_child(0) as Label
	metrics_flow.add_child(_score_pill)

	# Live Mastered-notes pill (updates after every answer; synced with SRS note mastery)
	_mastered_pill = UITheme.make_pill("Mastered: 0", Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13)
	_mastered_lbl = _mastered_pill.get_child(0) as Label
	metrics_flow.add_child(_mastered_pill)

	_speed_pill = UITheme.make_pill("0 /min", UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13)
	_speed_lbl = _speed_pill.get_child(0) as Label
	metrics_flow.add_child(_speed_pill)

	_streak_pill = UITheme.make_pill("x2 Streak!", UITheme.ORANGE, Color.WHITE, 13)
	_streak_lbl = _streak_pill.get_child(0) as Label
	_streak_pill.visible = false
	metrics_flow.add_child(_streak_pill)

	_tools_flow = HFlowContainer.new()
	_tools_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tools_flow.add_theme_constant_override("h_separation", 6)
	_tools_flow.add_theme_constant_override("v_separation", 6)
	_hud_box.add_child(_tools_flow)

	_hear_btn = Button.new()
	_hear_btn.text = "Hear Note"
	_hear_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_soft_button(_hear_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13, 12)
	_hear_btn.pressed.connect(_play_current_target_note)
	_tools_flow.add_child(_hear_btn)

	_mic_btn = Button.new()
	_mic_btn.text = "Mic: OFF"
	_mic_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_soft_button(_mic_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 13, 12)
	_mic_btn.pressed.connect(_toggle_mic_listen)
	_tools_flow.add_child(_mic_btn)

	_piano_toggle_btn = Button.new()
	_piano_toggle_btn.text = "Piano Keys"
	_piano_toggle_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_soft_button(_piano_toggle_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13, 12)
	_piano_toggle_btn.pressed.connect(_toggle_piano_input)
	_tools_flow.add_child(_piano_toggle_btn)

	# Countdown / Drill Progress Bar
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 8)
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_progress_bar(_progress_bar, UITheme.ORANGE)
	stage_v.add_child(_progress_bar)

	# Notation Slot (rebuilt dynamically per active instrument 3-Tier Policy)
	_notation_slot = VBoxContainer.new()
	_notation_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notation_slot.add_theme_constant_override("separation", 8)
	stage_v.add_child(_notation_slot)

	# Feedback / Mnemonic Hint Banner
	_feedback_panel = PanelContainer.new()
	_feedback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_feedback_visual(UITheme.BG_SUBTLE, UITheme.BORDER_HAIRLINE, UITheme.TEXT_MUTED)
	stage_v.add_child(_feedback_panel)

	_feedback_lbl = UITheme.make_label(
		"Press START SPRINT (or tap a note) — answer with Note Pad, A–G keys, USB/BT MIDI, or Mic!",
		14,
		UITheme.TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_panel.add_child(_feedback_lbl)

	# End-of-Sprint Summary Banner (shown inside stage card on finish)
	_build_summary_card(stage_v)

	# Multi-Input Answer Container
	_input_box = VBoxContainer.new()
	_input_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_box.add_theme_constant_override("separation", 8)
	stage_v.add_child(_input_box)

	# 1. Responsive 7-Letter Note Pad + Accidental Modifiers
	_note_pad_box = VBoxContainer.new()
	_note_pad_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_pad_box.add_theme_constant_override("separation", 8)
	_input_box.add_child(_note_pad_box)

	var acc_center := HFlowContainer.new()
	acc_center.alignment = FlowContainer.ALIGNMENT_CENTER
	acc_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acc_center.add_theme_constant_override("h_separation", 8)
	acc_center.add_theme_constant_override("v_separation", 6)
	_note_pad_box.add_child(acc_center)

	var acc_defs := [
		{"val": -1, "label": "♭ Flat"},
		{"val": 0, "label": "Natural"},
		{"val": 1, "label": "♯ Sharp"},
	]
	for raw_ad in acc_defs:
		var ad: Dictionary = raw_ad
		var aval: int = int(ad["val"])
		var ab := Button.new()
		ab.text = str(ad["label"])
		ab.custom_minimum_size = Vector2(86, 36)
		ab.pressed.connect(func(): _set_accidental_mod(aval))
		_acc_btns[aval] = ab
		acc_center.add_child(ab)

	_note_grid = GridContainer.new()
	_note_grid.columns = 7
	_note_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_grid.add_theme_constant_override("h_separation", 8)
	_note_grid.add_theme_constant_override("v_separation", 8)
	_note_pad_box.add_child(_note_grid)

	for raw_l in NOTE_LETTERS:
		var letter: String = str(raw_l)
		var nb := Button.new()
		nb.text = letter
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.custom_minimum_size = Vector2(0, 52)
		UITheme.style_outline_button(nb, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 19)
		nb.pressed.connect(func(): _on_letter_button_pressed(letter))
		_note_btns[letter] = nb
		_note_grid.add_child(nb)

	# 2. Interactive Instrument Underneath (Piano, Guitar, Ukulele, Violin, Cello, Flute, Dizi, Trumpet!)
	_instrument_box = VBoxContainer.new()
	_instrument_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_instrument_box.add_theme_constant_override("separation", 8)
	_instrument_box.visible = false
	_input_box.add_child(_instrument_box)

	_refresh_mode_styles()
	_refresh_accidental_styles()


func _build_summary_card(parent: Control) -> void:
	_summary_card = PanelContainer.new()
	_summary_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_card.visible = false
	_summary_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_TINT, UITheme.YELLOW, 18, false))
	parent.add_child(_summary_card)

	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 10)
	_summary_card.add_child(sv)

	var top_hb := HFlowContainer.new()
	top_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_theme_constant_override("h_separation", 10)
	top_hb.add_theme_constant_override("v_separation", 6)
	sv.add_child(top_hb)

	_summary_title_lbl = UITheme.make_heading("60s Sprint Complete!", 20, UITheme.TEXT_DARK)
	_summary_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_hb.add_child(_summary_title_lbl)

	_summary_new_best_pill = UITheme.make_pill("NEW BEST!", UITheme.ORANGE, Color.WHITE, 12)
	_summary_new_best_pill.visible = false
	top_hb.add_child(_summary_new_best_pill)

	_summary_stats_flow = HFlowContainer.new()
	_summary_stats_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_stats_flow.add_theme_constant_override("h_separation", 8)
	_summary_stats_flow.add_theme_constant_override("v_separation", 6)
	sv.add_child(_summary_stats_flow)

	_summary_weak_lbl = UITheme.make_label("", 14, UITheme.TEXT_DARK)
	sv.add_child(_summary_weak_lbl)

	var cta_flow := HFlowContainer.new()
	cta_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cta_flow.add_theme_constant_override("h_separation", 10)
	cta_flow.add_theme_constant_override("v_separation", 8)
	sv.add_child(cta_flow)

	_summary_weak_btn = Button.new()
	_summary_weak_btn.text = "Drill Weak Notes"
	_summary_weak_btn.custom_minimum_size = Vector2(150, 44)
	UITheme.style_button(_summary_weak_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
	_summary_weak_btn.pressed.connect(func(): start_sprint("weak"))
	cta_flow.add_child(_summary_weak_btn)

	_summary_again_btn = Button.new()
	_summary_again_btn.text = "Play Again"
	_summary_again_btn.custom_minimum_size = Vector2(138, 44)
	UITheme.style_button(_summary_again_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_summary_again_btn.pressed.connect(func(): start_sprint("sprint"))
	cta_flow.add_child(_summary_again_btn)


# ==============================================================================
# PUBLIC API
# ==============================================================================

func get_mode() -> String:
	return _mode


func is_running() -> bool:
	return _is_running


func get_score() -> int:
	return _score


func get_streak() -> int:
	return _streak


func get_mastered_pill_text() -> String:
	return _mastered_lbl.text if _mastered_lbl != null else ""


func is_using_instrument_input() -> bool:
	return _use_piano_input and _supports_instrument_underneath(AppState.get_active_instrument())


func set_use_instrument_input(enabled: bool) -> void:
	_use_piano_input = enabled and _supports_instrument_underneath(AppState.get_active_instrument())
	_refresh_input_mode()


func get_active_instrument_widget() -> Control:
	return _active_instrument_widget


func _supports_instrument_underneath(inst: String) -> bool:
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	return mod.get_notation_mode() != MusicTheory.NOTATION_PITCH_BAR_ONLY


func _instrument_toggle_label(inst: String) -> String:
	match inst:
		MusicTheory.INSTRUMENT_PIANO: return "Piano Keys"
		MusicTheory.INSTRUMENT_GUITAR: return "Guitar Neck"
		MusicTheory.INSTRUMENT_UKULELE: return "Ukulele Neck"
		MusicTheory.INSTRUMENT_VIOLIN: return "Violin Board"
		MusicTheory.INSTRUMENT_CELLO: return "Cello Board"
		MusicTheory.INSTRUMENT_FLUTE: return "Flute Keys"
		MusicTheory.INSTRUMENT_DIZI: return "Dizi Holes"
		MusicTheory.INSTRUMENT_TRUMPET: return "Trumpet Valves"
		_: return "Instrument"


func refresh() -> void:
	var inst: String = AppState.get_active_instrument()
	var inst_changed: bool = (inst != _built_instrument)
	if inst_changed:
		if _is_running:
			stop_sprint()
		_built_instrument = inst
		if not _supports_instrument_underneath(inst):
			_use_piano_input = false
		_rebuild_notation_for_instrument(inst)
		_rebuild_instrument_input(inst)
		_prepare_preview_queue(inst)
		_display_current_card()

	if _piano_toggle_btn != null:
		_piano_toggle_btn.visible = _supports_instrument_underneath(inst)
	_refresh_input_mode()
	_refresh_header_stats(inst)
	_refresh_hud_pills()
	_update_responsive_layout()


func start_sprint(mode: String = "sprint") -> void:
	var clean_mode: String = "weak" if mode == "weak" else "sprint"
	_mode = clean_mode
	_refresh_mode_styles()

	var inst: String = AppState.get_active_instrument()
	if inst != _built_instrument:
		_built_instrument = inst
		_rebuild_notation_for_instrument(inst)
		_rebuild_instrument_input(inst)

	_is_running = true
	_time_remaining = SPRINT_DURATION_SEC
	_elapsed_sec = 0.0
	_score = 0
	_attempts = 0
	_streak = 0
	_best_streak = 0
	_missed_counts.clear()
	_accidental_mod = 0
	_mic_hold_sec = 0.0
	_mic_cooldown = 0.0
	_flash_timer = 0.0
	_flash_kind = ""
	_refresh_accidental_styles()

	var weak_midis: Array[int] = AppState.get_weak_notes(inst, 6)
	var card_count: int = WEAK_DRILL_COUNT if _mode == "weak" else 24
	_cards = ExerciseGenerator.generate_sight_reading_sprint(inst, weak_midis, card_count)
	_card_idx = 0

	_summary_card.visible = false
	_input_box.visible = true
	_style_start_btn()
	_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())

	_display_current_card()
	_refresh_header_stats(inst)
	_refresh_hud_pills()

	if _mode == "weak":
		_set_feedback(
			"Weak Notes Focus — take your time and build rock-solid recognition!",
			UITheme.SKY_TINT,
			UITheme.BLUE,
			UITheme.BLUE_SHADOW
		)
	else:
		_set_feedback(
			"Go! Read each black-ink note as fast as you can — tap, press A–G, or play MIDI!",
			UITheme.SAGE_TINT,
			UITheme.GREEN,
			UITheme.GREEN_SHADOW
		)
	AudioEngine.play_sfx_tap()


func stop_sprint() -> void:
	_is_running = false
	_flash_timer = 0.0
	_flash_kind = ""
	_mic_hold_sec = 0.0
	if _mic_enabled:
		_mic_enabled = false
		MicPitchEngine.stop_listening()
		_refresh_mic_button()
	if _start_btn != null:
		_style_start_btn()
	if _stage_card != null:
		_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())
	_refresh_hud_pills()


# ==============================================================================
# INTERNAL NOTATION & LAYOUT
# ==============================================================================

func _rebuild_notation_for_instrument(inst: String) -> void:
	for c in _notation_slot.get_children():
		c.queue_free()
	_staff = null
	_pitch_meter = null
	_vocal_lane = null
	_tone_pill = null
	_voice_note_panel = null
	_voice_target_lbl = null
	_voice_heard_lbl = null

	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	var notation_mode: String = mod.get_notation_mode()

	if notation_mode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		# Singing (Voice) ONLY: Vocal Pitch Bar + prominent Target/Heard Note Display, NO staff!
		_voice_note_panel = PanelContainer.new()
		_voice_note_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vsb := StyleBoxFlat.new()
		vsb.bg_color = Color("#F9EEF2")
		vsb.border_color = UITheme.ROSE
		vsb.set_border_width_all(1)
		vsb.set_corner_radius_all(14)
		vsb.anti_aliasing = true
		vsb.content_margin_left = 14
		vsb.content_margin_right = 14
		vsb.content_margin_top = 8
		vsb.content_margin_bottom = 8
		_voice_note_panel.add_theme_stylebox_override("panel", vsb)
		_notation_slot.add_child(_voice_note_panel)

		var v_row := HFlowContainer.new()
		v_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_row.add_theme_constant_override("h_separation", 14)
		v_row.add_theme_constant_override("v_separation", 4)
		_voice_note_panel.add_child(v_row)

		_voice_target_lbl = UITheme.make_heading("NOTE: C4 (Do)", 17, UITheme.ROSE_SHADOW)
		_voice_target_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		v_row.add_child(_voice_target_lbl)

		_voice_heard_lbl = UITheme.make_label("HEARD: --", 15, UITheme.TEXT_MUTED)
		_voice_heard_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		v_row.add_child(_voice_heard_lbl)

		_vocal_lane = VocalPitchLaneWidget.new()
		var small_mob_v: bool = _is_small_mobile()
		_vocal_lane.custom_minimum_size = Vector2(220, 200 if small_mob_v else 168)
		_vocal_lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_vocal_lane.allow_octave_equiv = true
		_vocal_lane.all_targets_completed.connect(_on_vocal_lane_locked)
		_notation_slot.add_child(_vocal_lane)
		return

	# Set-Pitch (NOTATION_STAFF_ONLY) & Bowed Strings (NOTATION_STAFF_AND_THIN_PITCH):
	# Classic black-ink StaffWidget!
	_staff = StaffWidget.new()
	_staff.color_notes = false
	_staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_grand: bool = mod.supports_grand_staff()
	if notation_mode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		_staff.custom_minimum_size = Vector2(0, 126)
	elif is_grand:
		_staff.custom_minimum_size = Vector2(0, 174)
	else:
		_staff.custom_minimum_size = Vector2(0, 138)
	_notation_slot.add_child(_staff)

	if notation_mode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
		# Violin & Cello: sleek 44px thin pitch bar alongside black-ink staff!
		_pitch_meter = PitchMeterWidget.new()
		_pitch_meter.set_thin_mode(true)
		_pitch_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pitch_meter.custom_minimum_size = Vector2(0, 44)
		_notation_slot.add_child(_pitch_meter)
	else:
		# Set-Pitch: NEVER a pitch bar! Optional calm ToneCoachPill only when mic detects a tip.
		_tone_pill = ToneCoachPill.new()
		_tone_pill.auto_hide_when_good = true
		_tone_pill.set_idle()
		_notation_slot.add_child(_tone_pill)


func _prepare_preview_queue(inst: String) -> void:
	var weak_midis: Array[int] = AppState.get_weak_notes(inst, 6)
	_cards = ExerciseGenerator.generate_sight_reading_sprint(inst, weak_midis, WEAK_DRILL_COUNT)
	_card_idx = 0


func _get_current_card() -> Dictionary:
	if _cards.is_empty():
		_prepare_preview_queue(AppState.get_active_instrument())
	if _card_idx >= _cards.size():
		var inst: String = AppState.get_active_instrument()
		var weak_midis: Array[int] = AppState.get_weak_notes(inst, 6)
		var more: Array[Dictionary] = ExerciseGenerator.generate_sight_reading_sprint(inst, weak_midis, 16)
		for raw_c in more:
			_cards.append(raw_c)
	return _cards[_card_idx]


func _display_current_card() -> void:
	var card: Dictionary = _get_current_card()
	var inst: String = AppState.get_active_instrument()
	var mod: InstrumentModule = InstrumentRegistry.get_module(inst)
	var midi: int = int(card.get("target_midi", 60))
	var clef: String = str(card.get("clef", mod.get_default_clef()))
	var key_sig: String = str(card.get("key_signature", "C"))
	var use_flats: bool = bool(card.get("prefer_flats", false))
	_current_target_midi = midi

	if _staff != null:
		_staff.color_notes = false
		_staff.show_phrase([midi], [1.0], clef, key_sig, "", use_flats)
		_staff.set_phrase_progress(0, 0)

	if _pitch_meter != null:
		_pitch_meter.set_target_midi(midi, inst)

	if _vocal_lane != null:
		_vocal_lane.configure_targets([midi], 0.35, false)
	if _voice_target_lbl != null:
		_voice_target_lbl.text = "NOTE: %s (%s)" % [MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)]

	_sync_instrument_widget_for_target(midi)


func _rebuild_instrument_input(inst: String) -> void:
	if _instrument_box == null:
		return
	for c in _instrument_box.get_children():
		c.queue_free()
	_piano = null
	_guitar = null
	_ukulele = null
	_bowed = null
	_wind = null
	_trumpet = null
	_wind_breath_btn = null
	_wind_clear_btn = null
	_wind_blow_btn = null
	_trumpet_clear_btn = null
	_trumpet_blow_btn = null
	_active_instrument_widget = null

	if not _supports_instrument_underneath(inst):
		return

	if inst == MusicTheory.INSTRUMENT_GUITAR:
		_guitar = GuitarFretboardWidget.new()
		_guitar.mode = "string_find"
		_guitar.set_fret_window(1, 5)
		_guitar.chord_title = ""
		_guitar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_guitar.string_fret_tapped.connect(_on_fretboard_note_tapped)
		_instrument_box.add_child(_guitar)
		_guitar.custom_minimum_size = Vector2(240, 214)
		_active_instrument_widget = _guitar
	elif inst == MusicTheory.INSTRUMENT_UKULELE:
		_ukulele = UkuleleFretboardWidget.new()
		_ukulele.mode = "string_find"
		_ukulele.set_fret_window(1, 5)
		_ukulele.chord_title = ""
		_ukulele.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ukulele.string_fret_tapped.connect(_on_fretboard_note_tapped)
		_instrument_box.add_child(_ukulele)
		_ukulele.custom_minimum_size = Vector2(220, 214)
		_active_instrument_widget = _ukulele
	elif inst in [MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO]:
		_bowed = BowedStringWidget.new()
		_bowed.set_instrument(inst)
		_bowed.sight_read_mode = true
		_bowed.show_finger_tapes = true
		_bowed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bowed.note_tapped.connect(_on_piano_key_pressed)
		_instrument_box.add_child(_bowed)
		_bowed.custom_minimum_size = Vector2(220, 232)
		_active_instrument_widget = _bowed
	elif inst in [MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI]:
		_wind = WindFingeringWidget.new()
		_wind.set_instrument(inst)
		_wind.interactive_mode = true
		_wind.show_fingering = false
		_wind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wind.fingering_submitted.connect(_on_wind_fingering_submitted)
		_instrument_box.add_child(_wind)
		_wind.custom_minimum_size = Vector2(240, 158)
		_active_instrument_widget = _wind

		var ctrl_flow := HFlowContainer.new()
		ctrl_flow.alignment = FlowContainer.ALIGNMENT_CENTER
		ctrl_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ctrl_flow.add_theme_constant_override("h_separation", 8)
		ctrl_flow.add_theme_constant_override("v_separation", 6)
		_instrument_box.add_child(ctrl_flow)

		if inst == MusicTheory.INSTRUMENT_DIZI:
			_wind_breath_btn = Button.new()
			_wind_breath_btn.custom_minimum_size = Vector2(168, 46 if _is_small_mobile() else 40)
			_wind_breath_btn.pressed.connect(_on_toggle_dizi_breath)
			_refresh_dizi_breath_btn()
			ctrl_flow.add_child(_wind_breath_btn)

		_wind_clear_btn = Button.new()
		_wind_clear_btn.text = "Clear Holes" if inst == MusicTheory.INSTRUMENT_DIZI else "Clear Keys"
		_wind_clear_btn.custom_minimum_size = Vector2(118, 46 if _is_small_mobile() else 40)
		UITheme.style_soft_button(_wind_clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if _is_small_mobile() else 13, 12)
		_wind_clear_btn.pressed.connect(func():
			if _wind != null:
				_wind.clear_user_fingering()
				_refresh_dizi_breath_btn()
		)
		ctrl_flow.add_child(_wind_clear_btn)

		_wind_blow_btn = Button.new()
		_wind_blow_btn.text = "BLOW & CHECK"
		_wind_blow_btn.custom_minimum_size = Vector2(168, 48 if _is_small_mobile() else 42)
		UITheme.style_button(_wind_blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if _is_small_mobile() else 14)
		_wind_blow_btn.pressed.connect(func():
			if not _is_running:
				start_sprint(_mode)
			if _wind != null:
				_wind.blow_and_check()
		)
		ctrl_flow.add_child(_wind_blow_btn)
	elif inst == MusicTheory.INSTRUMENT_TRUMPET:
		_trumpet = TrumpetValveWidget.new()
		_trumpet.mode = "interactive"
		_trumpet.show_guide = false
		_trumpet.hide_target_name = true
		_trumpet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_trumpet.note_blown.connect(_on_trumpet_blown)
		_instrument_box.add_child(_trumpet)
		_trumpet.custom_minimum_size = Vector2(240, 168)
		_active_instrument_widget = _trumpet

		var t_flow := HFlowContainer.new()
		t_flow.alignment = FlowContainer.ALIGNMENT_CENTER
		t_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_flow.add_theme_constant_override("h_separation", 8)
		t_flow.add_theme_constant_override("v_separation", 6)
		_instrument_box.add_child(t_flow)

		_trumpet_clear_btn = Button.new()
		_trumpet_clear_btn.text = "Release Valves"
		_trumpet_clear_btn.custom_minimum_size = Vector2(130, 46 if _is_small_mobile() else 40)
		UITheme.style_soft_button(_trumpet_clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if _is_small_mobile() else 13, 12)
		_trumpet_clear_btn.pressed.connect(func():
			if _trumpet != null:
				_trumpet.clear_valves()
		)
		t_flow.add_child(_trumpet_clear_btn)

		_trumpet_blow_btn = Button.new()
		_trumpet_blow_btn.text = "BLOW TRUMPET & CHECK"
		_trumpet_blow_btn.custom_minimum_size = Vector2(204, 48 if _is_small_mobile() else 42)
		UITheme.style_button(_trumpet_blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if _is_small_mobile() else 14)
		_trumpet_blow_btn.pressed.connect(func():
			if not _is_running:
				start_sprint(_mode)
			if _trumpet != null:
				_trumpet.blow_current()
		)
		t_flow.add_child(_trumpet_blow_btn)
	else:
		_piano = PianoWidget.new()
		_piano.custom_minimum_size = Vector2(0, 136)
		_piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_piano.start_midi = 48
		_piano.end_midi = 79
		_piano.color_keys = false
		_piano.show_labels = false
		_piano.keyboard_input_enabled = false
		_piano.note_pressed.connect(_on_piano_key_pressed)
		_instrument_box.add_child(_piano)
		_active_instrument_widget = _piano


func _sync_instrument_widget_for_target(midi: int) -> void:
	_update_piano_range_for_target(midi)
	if _bowed != null:
		_bowed.set_target_note(midi)
	if _wind != null:
		_wind.set_target_note(midi, true)
		_refresh_dizi_breath_btn()
	if _trumpet != null:
		_trumpet.set_target_note(midi, false)
	if _guitar != null:
		# Adjust fret window automatically for high notes while keeping open strings reachable
		_guitar.set_fret_window(1, 7 if midi >= 68 else 5)
	if _ukulele != null:
		_ukulele.set_fret_window(1, 7 if midi >= 74 else 5)


func _on_toggle_dizi_breath() -> void:
	if _wind == null:
		return
	_wind.set_user_overblow(not _wind.user_overblow)
	_refresh_dizi_breath_btn()
	AudioEngine.play_sfx_tap()


func _refresh_dizi_breath_btn() -> void:
	if _wind_breath_btn == null or _wind == null:
		return
	var small_mob: bool = _is_small_mobile()
	var fs: int = 15 if small_mob else 13
	_wind_breath_btn.custom_minimum_size = Vector2(168, 46 if small_mob else 40)
	if _wind.user_overblow:
		_wind_breath_btn.text = "Breath: Overblow (High)"
		UITheme.style_button(_wind_breath_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, fs, 12)
	else:
		_wind_breath_btn.text = "Breath: Gentle (Mid)"
		UITheme.style_soft_button(_wind_breath_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, fs, 12)


func _on_fretboard_note_tapped(_s: int, _f: int, midi: int) -> void:
	if not _is_running:
		start_sprint(_mode)
	_grade_midi_answer(midi, false)


func _on_wind_fingering_submitted(matched: bool, detail: Dictionary) -> void:
	if not _is_running:
		start_sprint(_mode)
	var inst: String = AppState.get_active_instrument()
	var hint_lbl: String = str(detail.get("hint_label", ""))
	if matched:
		var extra: String = "  ·  %s" % hint_lbl if not hint_lbl.is_empty() else ""
		_apply_grade_result(true, hint_lbl, extra)
	else:
		var wrong_lbl: String = "that fingering"
		if inst == MusicTheory.INSTRUMENT_DIZI and bool(detail.get("holes_match", false)) and not bool(detail.get("register_match", true)):
			var need_ob: bool = bool(detail.get("target_overblow", false))
			wrong_lbl = "wrong breath (holes matched — try %s!)" % ("Overblow High" if need_ob else "Gentle Mid")
		else:
			wrong_lbl = "that fingering (try %s)" % hint_lbl
		_apply_grade_result(false, wrong_lbl, "")


func _on_trumpet_blown(_midi: int, _valves: Array) -> void:
	if _trumpet == null:
		return
	if not _is_running:
		start_sprint(_mode)
	var matched: bool = _trumpet.matches_target()
	var combo: String = str(MusicTheory.trumpet_valves(_current_target_midi).get("combo", "OPEN"))
	if matched:
		_apply_grade_result(true, combo, "  ·  %s" % combo)
	else:
		_apply_grade_result(false, "those valves (try %s)" % combo, "")


func _update_piano_range_for_target(midi: int) -> void:
	if _piano == null:
		return
	var w: float = _effective_width()
	if w >= 640.0:
		if _piano.start_midi != 48 or _piano.end_midi != 79:
			_piano.set_range(48, 79)
	else:
		if midi < 60:
			_piano.set_range(48, 64)
		else:
			_piano.set_range(60, 76)
	_piano.color_keys = AppState.should_use_color_notes()
	_piano.show_labels = (AppState.get_cue_stage() == AppState.CUE_STAGE_GUIDED)
	_piano.queue_redraw()


func _effective_width() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if size.x > 1.0:
		return minf(size.x, vp_w)
	return vp_w


func _is_small_mobile() -> bool:
	return _effective_width() < SMALL_MOBILE_BREAKPOINT


func _style_start_btn() -> void:
	if _start_btn == null:
		return
	var w: float = _effective_width()
	var narrow: bool = (w < 640.0)
	var small_mob: bool = (w < SMALL_MOBILE_BREAKPOINT)
	var fs: int = 17 if small_mob else 15
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	_start_btn.custom_minimum_size = Vector2(0 if narrow else 158, 54 if small_mob else 46)
	if _is_running:
		_start_btn.text = "STOP"
		UITheme.style_button(_start_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, fs)
	else:
		_start_btn.text = "START SPRINT" if _mode == "sprint" else "START DRILL"
		UITheme.style_button(_start_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, fs)


func _make_stage_card_style(bg_col: Color = UITheme.BG_SURFACE, border_col: Color = UITheme.BORDER_HAIRLINE) -> StyleBoxFlat:
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	var ssb := UITheme.make_card_style(bg_col, border_col, 18 if small_mob else 20, true)
	if small_mob:
		ssb.content_margin_left = 10
		ssb.content_margin_right = 10
		ssb.content_margin_top = 10
		ssb.content_margin_bottom = 10
	return ssb


func _sync_flow_min_width(flow: HFlowContainer, single_row: bool) -> void:
	if flow == null:
		return
	if not single_row:
		flow.custom_minimum_size.x = 0.0
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var h_sep: int = flow.get_theme_constant("h_separation")
	var total_w: float = 0.0
	var count: int = 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _update_responsive_layout() -> void:
	var w: float = _effective_width()
	var narrow: bool = (w < 640.0)
	var small_mob: bool = (w < SMALL_MOBILE_BREAKPOINT)

	add_theme_constant_override("separation", 8 if small_mob else 12)
	if _hdr_card != null:
		var hsb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18 if small_mob else 20, true)
		if small_mob:
			hsb.content_margin_left = 10
			hsb.content_margin_right = 10
			hsb.content_margin_top = 10
			hsb.content_margin_bottom = 10
		_hdr_card.add_theme_stylebox_override("panel", hsb)
	if _stage_card != null and _flash_timer <= 0.0:
		_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())

	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 21)

	if _mode_tray != null:
		_mode_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
	if _mode_btns.has("weak"):
		var weak_btn: Button = (_mode_btns["weak"] as Dictionary)["btn"] as Button
		if weak_btn != null:
			weak_btn.text = "Weak Notes" if small_mob else "Weak Notes Focus"
	_refresh_mode_styles()

	if _header_top != null:
		_header_top.vertical = narrow
	_style_start_btn()

	# Header & Sprint stat pills
	var hdr_pill_fs: int = 13 if small_mob else 12
	for h_lbl in [_best_lbl, _weak_lbl, _midi_lbl]:
		if h_lbl != null:
			h_lbl.add_theme_font_size_override("font_size", hdr_pill_fs)

	var stat_pill_fs: int = 15 if small_mob else 13
	if _timer_lbl != null:
		_timer_lbl.add_theme_font_size_override("font_size", 15 if small_mob else 14)
	for s_lbl in [_score_lbl, _mastered_lbl, _speed_lbl, _streak_lbl]:
		if s_lbl != null:
			s_lbl.add_theme_font_size_override("font_size", stat_pill_fs)

	if _hud_box != null:
		_hud_box.vertical = narrow
	if _hear_btn != null:
		_hear_btn.custom_minimum_size = Vector2(0, 46 if small_mob else 36)
		UITheme.style_soft_button(_hear_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 15 if small_mob else 13, 12)
		if small_mob:
			_set_btn_h_pad(_hear_btn, 10)
	_refresh_mic_button()
	_refresh_input_mode()
	_sync_flow_min_width(_tools_flow, not narrow)

	if _voice_note_panel != null:
		var vsb := StyleBoxFlat.new()
		vsb.bg_color = Color("#F9EEF2")
		vsb.border_color = UITheme.ROSE
		vsb.set_border_width_all(1)
		vsb.set_corner_radius_all(12 if small_mob else 14)
		vsb.anti_aliasing = true
		vsb.content_margin_left = 10 if small_mob else 14
		vsb.content_margin_right = 10 if small_mob else 14
		vsb.content_margin_top = 8
		vsb.content_margin_bottom = 8
		_voice_note_panel.add_theme_stylebox_override("panel", vsb)
	if _voice_target_lbl != null:
		_voice_target_lbl.add_theme_font_size_override("font_size", 17)
	if _voice_heard_lbl != null:
		_voice_heard_lbl.add_theme_font_size_override("font_size", 15)
	if _vocal_lane != null:
		_vocal_lane.custom_minimum_size = Vector2(220, 200 if small_mob else 168)

	if _feedback_lbl != null:
		_feedback_lbl.add_theme_font_size_override("font_size", 15 if small_mob else 14)

	_refresh_accidental_styles()
	if _note_grid != null:
		_note_grid.columns = 7 if w >= 500.0 else 4
		_note_grid.add_theme_constant_override("h_separation", 6 if small_mob else 8)
		_note_grid.add_theme_constant_override("v_separation", 6 if small_mob else 8)
	for raw_nl in _note_btns.keys():
		var nb: Button = _note_btns[raw_nl] as Button
		if nb != null:
			nb.custom_minimum_size = Vector2(0, 54 if small_mob else 52)
			UITheme.style_outline_button(nb, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 18 if small_mob else 19)
			nb.add_theme_font_override("font", UITheme.get_display_font())

	if _wind_breath_btn != null:
		_refresh_dizi_breath_btn()
	if _wind_clear_btn != null:
		_wind_clear_btn.custom_minimum_size = Vector2(118, 46 if small_mob else 40)
		UITheme.style_soft_button(_wind_clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)
	if _wind_blow_btn != null:
		_wind_blow_btn.custom_minimum_size = Vector2(168, 48 if small_mob else 42)
		UITheme.style_button(_wind_blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _trumpet_clear_btn != null:
		_trumpet_clear_btn.custom_minimum_size = Vector2(130, 46 if small_mob else 40)
		UITheme.style_soft_button(_trumpet_clear_btn, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 15 if small_mob else 13, 12)
	if _trumpet_blow_btn != null:
		_trumpet_blow_btn.custom_minimum_size = Vector2(204, 48 if small_mob else 42)
		UITheme.style_button(_trumpet_blow_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _summary_weak_btn != null:
		_summary_weak_btn.custom_minimum_size = Vector2(150, 48 if small_mob else 44)
		UITheme.style_button(_summary_weak_btn, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _summary_again_btn != null:
		_summary_again_btn.custom_minimum_size = Vector2(138, 48 if small_mob else 44)
		UITheme.style_button(_summary_again_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 15 if small_mob else 14)

	_update_piano_range_for_target(_current_target_midi)


# ==============================================================================
# SPRINT LOOP & GRADING
# ==============================================================================

func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _stage_card != null:
			_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())

	if _mic_cooldown > 0.0:
		_mic_cooldown = maxf(0.0, _mic_cooldown - delta)

	if not _is_running:
		return

	_elapsed_sec += delta
	if _mode == "sprint":
		_time_remaining = maxf(0.0, _time_remaining - delta)
		_refresh_hud_pills()
		if _time_remaining <= 0.0:
			_finish_sprint()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_running or not is_visible_in_tree():
		return
	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo or kev.ctrl_pressed or kev.alt_pressed or kev.meta_pressed:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return

	match kev.keycode:
		KEY_C:
			_submit_letter_answer("C")
			get_viewport().set_input_as_handled()
		KEY_D:
			_submit_letter_answer("D")
			get_viewport().set_input_as_handled()
		KEY_E:
			_submit_letter_answer("E")
			get_viewport().set_input_as_handled()
		KEY_F:
			_submit_letter_answer("F")
			get_viewport().set_input_as_handled()
		KEY_G:
			_submit_letter_answer("G")
			get_viewport().set_input_as_handled()
		KEY_A:
			_submit_letter_answer("A")
			get_viewport().set_input_as_handled()
		KEY_B:
			_submit_letter_answer("B")
			get_viewport().set_input_as_handled()
		KEY_Z:
			_submit_letter_answer("C")
			get_viewport().set_input_as_handled()
		KEY_X:
			_submit_letter_answer("D")
			get_viewport().set_input_as_handled()
		KEY_V:
			_submit_letter_answer("F")
			get_viewport().set_input_as_handled()
		KEY_N:
			_submit_letter_answer("A")
			get_viewport().set_input_as_handled()
		KEY_M:
			_submit_letter_answer("B")
			get_viewport().set_input_as_handled()
		KEY_BRACKETLEFT, KEY_MINUS:
			_set_accidental_mod(-1 if _accidental_mod != -1 else 0)
			get_viewport().set_input_as_handled()
		KEY_BRACKETRIGHT, KEY_EQUAL:
			_set_accidental_mod(1 if _accidental_mod != 1 else 0)
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			_play_current_target_note()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if is_using_instrument_input():
				if _wind != null:
					_wind.blow_and_check()
					get_viewport().set_input_as_handled()
				elif _trumpet != null:
					_trumpet.blow_current()
					get_viewport().set_input_as_handled()


func _on_letter_button_pressed(letter: String) -> void:
	if not _is_running:
		start_sprint(_mode)
	_submit_letter_answer(letter)


func _submit_letter_answer(letter: String) -> void:
	if not _is_running or not LETTER_TO_PC.has(letter):
		return
	var base_pc: int = int(LETTER_TO_PC[letter])
	var ans_pc: int = posmod(base_pc + _accidental_mod, 12)
	var acc_label: String = "♯" if _accidental_mod > 0 else ("♭" if _accidental_mod < 0 else "")
	var ans_display: String = letter + acc_label
	_accidental_mod = 0
	_refresh_accidental_styles()
	_grade_pitch_class(ans_pc, ans_display)


func _on_piano_key_pressed(midi: int) -> void:
	if not _is_running:
		start_sprint(_mode)
	_grade_midi_answer(midi, false)


func _on_midi_note_on(midi: int, velocity: float, _channel: int) -> void:
	if not _is_running or not is_visible_in_tree():
		return
	var inst: String = AppState.get_active_instrument()
	var timbre: String = InstrumentRegistry.get_module(inst).get_timbre()
	AudioEngine.play_note(midi, 0.35, timbre, clampf(velocity, 0.35, 1.0))
	if _piano != null and _piano.visible:
		_piano.flash_note(midi, 0.25)
	_grade_midi_answer(midi, true)


func _on_midi_devices_changed(_devices: PackedStringArray) -> void:
	_refresh_midi_pill()


func _on_mic_pitch_updated(info: Dictionary) -> void:
	if not _mic_enabled or not is_visible_in_tree():
		return
	var inst: String = AppState.get_active_instrument()
	if _pitch_meter != null:
		_pitch_meter.feed_pitch(info)
	if _bowed != null and _bowed.is_visible_in_tree():
		_bowed.feed_live_pitch(info)
	if _tone_pill != null:
		_tone_pill.feed_pitch(inst, _current_target_midi, info)
	if _vocal_lane != null:
		_vocal_lane.feed_pitch(info, MicPitchEngine.ANALYSIS_INTERVAL)
	if _voice_heard_lbl != null:
		var detected_v: bool = bool(info.get("detected", false))
		_voice_heard_lbl.text = "HEARD: %s" % str(info.get("full_name", "--")) if detected_v else "HEARD: --"

	if not _is_running or _mic_cooldown > 0.0:
		return
	# VocalPitchLaneWidget handles its own hold lock via all_targets_completed
	if _vocal_lane != null:
		return

	var detected: bool = bool(info.get("detected", false))
	if not detected:
		_mic_hold_sec = maxf(0.0, _mic_hold_sec - MicPitchEngine.ANALYSIS_INTERVAL * 0.6)
		return

	var midi_f: float = float(info.get("midi_float", -1.0))
	var matched: bool = MusicTheory.pitch_matches_target(midi_f, _current_target_midi, 42.0, true)
	if matched:
		_mic_hold_sec += MicPitchEngine.ANALYSIS_INTERVAL
		if _mic_hold_sec >= 0.22:
			_mic_hold_sec = 0.0
			_mic_cooldown = 0.45
			_grade_midi_answer(_current_target_midi, false)
	else:
		_mic_hold_sec = maxf(0.0, _mic_hold_sec - MicPitchEngine.ANALYSIS_INTERVAL * 0.4)


func _on_vocal_lane_locked() -> void:
	if not _is_running:
		return
	_mic_cooldown = 0.45
	_grade_midi_answer(_current_target_midi, false)


func _grade_midi_answer(played_midi: int, from_midi: bool) -> void:
	if not _is_running:
		return
	var card: Dictionary = _get_current_card()
	var target_midi: int = int(card.get("target_midi", 60))
	var hit: bool = (played_midi == target_midi) or (posmod(played_midi, 12) == posmod(target_midi, 12))
	var octave_note: String = ""
	if hit and played_midi != target_midi and from_midi:
		octave_note = " (octave match)"
	_apply_grade_result(hit, MusicTheory.midi_to_full_name(played_midi), octave_note)


func _grade_pitch_class(ans_pc: int, ans_display: String) -> void:
	if not _is_running:
		return
	var card: Dictionary = _get_current_card()
	var target_midi: int = int(card.get("target_midi", 60))
	var target_pc: int = posmod(target_midi, 12)
	var hit: bool = (ans_pc == target_pc)
	_apply_grade_result(hit, ans_display, "")


func _apply_grade_result(hit: bool, given_label: String, extra_tag: String) -> void:
	var card: Dictionary = _get_current_card()
	var mod: InstrumentModule = InstrumentRegistry.get_module(AppState.get_active_instrument())
	var target_midi: int = int(card.get("target_midi", 60))
	var clef: String = str(card.get("clef", mod.get_default_clef()))
	var timbre: String = str(card.get("timbre", mod.get_timbre()))
	var full_name: String = MusicTheory.midi_to_full_name(target_midi)
	var solfege: String = MusicTheory.midi_to_solfege(target_midi)

	_attempts += 1
	var inst_id: String = AppState.get_active_instrument()
	AppState.record_note_attempt(target_midi, hit, inst_id)
	# Every Sight-Reading answer also strengthens the learner's Spaced Repetition memory
	AppState.record_skill_attempt("note_%d" % target_midi, "note", full_name, hit, {"midi": target_midi}, inst_id)

	if hit:
		_score += 1
		_streak += 1
		_best_streak = maxi(_best_streak, _streak)
		AudioEngine.play_note(target_midi, 0.32, timbre, 0.78)
		AudioEngine.play_sfx_correct()
		_trigger_stage_flash("hit")
		var combo_str: String = "  ·  x%d Streak!" % _streak if _streak >= 2 else ""
		_set_feedback(
			"Nice! %s (%s)%s%s" % [full_name, solfege, extra_tag, combo_str],
			UITheme.SAGE_TINT,
			UITheme.GREEN,
			UITheme.GREEN_SHADOW
		)
	else:
		_streak = 0
		_missed_counts[target_midi] = int(_missed_counts.get(target_midi, 0)) + 1
		AudioEngine.play_sfx_wrong()
		_trigger_stage_flash("miss")
		var mnem: String = _note_mnemonic(target_midi, clef)
		_set_feedback(
			"Not %s — that was %s (%s). %s" % [given_label, full_name, solfege, mnem],
			Color("#FCEEEA"),
			UITheme.ORANGE,
			UITheme.ORANGE_SHADOW
		)

	_card_idx += 1
	if _mode == "weak" and _card_idx >= WEAK_DRILL_COUNT:
		_finish_sprint()
		return

	_display_current_card()
	_refresh_header_stats(AppState.get_active_instrument())
	_refresh_hud_pills()


func _finish_sprint() -> void:
	_is_running = false
	var inst: String = AppState.get_active_instrument()
	var acc: float = float(_score) / float(maxi(1, _attempts))
	var mins: float = maxf(0.1, _elapsed_sec / 60.0)
	var npm: float = float(_score) / mins
	var xp_earned: int = clampi(12 + _score * 2 + int(round(acc * 18.0)), 15, 70)
	var gems_earned: int = 12 if acc >= 0.85 else 8

	var prev_best: int = int(_best_scores.get(inst, 0))
	var is_new_best: bool = (_mode == "sprint" and _score > prev_best and _score > 0)
	if _mode == "sprint" and _score > prev_best:
		_best_scores[inst] = _score

	if _attempts > 0:
		AppState.record_session_complete("sight_read_sprint_" + inst, false, acc, xp_earned, gems_earned, inst)

	if _mic_enabled:
		_mic_enabled = false
		MicPitchEngine.stop_listening()
		_refresh_mic_button()

	_style_start_btn()
	_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style())

	_summary_title_lbl.text = "60s Sprint Complete!" if _mode == "sprint" else "Weak Notes Drill Complete!"
	_summary_new_best_pill.visible = is_new_best

	for c in _summary_stats_flow.get_children():
		c.queue_free()
	_summary_stats_flow.add_child(UITheme.make_pill("Score: %d / %d" % [_score, _attempts], UITheme.SAGE_TINT, UITheme.GREEN_SHADOW, 13))
	_summary_stats_flow.add_child(UITheme.make_pill("Accuracy: %d%%" % int(round(acc * 100.0)), UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 13))
	_summary_stats_flow.add_child(UITheme.make_pill("Speed: %.0f /min" % npm, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 13))
	if _best_streak >= 2:
		_summary_stats_flow.add_child(UITheme.make_pill("Best Streak: x%d" % _best_streak, Color("#FBF0E6"), UITheme.ORANGE_SHADOW, 13))
	if _attempts > 0:
		_summary_stats_flow.add_child(UITheme.make_pill("+%d XP" % xp_earned, UITheme.YELLOW, UITheme.TEXT_DARK, 13))

	# Weakest notes summary
	var weak_list: Array[String] = []
	if not _missed_counts.is_empty():
		var pairs: Array[Dictionary] = []
		for raw_m in _missed_counts.keys():
			pairs.append({"midi": int(raw_m), "misses": int(_missed_counts[raw_m])})
		pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["misses"]) > int(b["misses"])
		)
		for i in range(mini(5, pairs.size())):
			weak_list.append(MusicTheory.midi_to_full_name(int(pairs[i]["midi"])))
		_summary_weak_lbl.text = "Weakest Notes Detected: %s — tap 'Drill Weak Notes' to master them!" % " · ".join(weak_list)
	else:
		var next_weak: Array[int] = AppState.get_weak_notes(inst, 4)
		for m in next_weak:
			weak_list.append(MusicTheory.midi_to_full_name(m))
		_summary_weak_lbl.text = "Clean run! Suggested next focus notes: %s" % " · ".join(weak_list)

	_summary_card.visible = true
	_input_box.visible = false
	_refresh_header_stats(inst)
	_refresh_hud_pills()

	if _attempts > 0 and (acc >= 0.70 or _score >= 5):
		AudioEngine.play_sfx_fanfare()
		celebration_requested.emit()


# ==============================================================================
# UI HELPERS & INTERACTION HANDLERS
# ==============================================================================

func _select_sprint_mode(mode_id: String) -> void:
	if _mode == mode_id and not _is_running:
		return
	if _is_running:
		stop_sprint()
	_mode = "weak" if mode_id == "weak" else "sprint"
	_summary_card.visible = false
	_input_box.visible = true
	_style_start_btn()
	_refresh_mode_styles()
	_refresh_hud_pills()
	AudioEngine.play_sfx_tap()


func _on_start_stop_pressed() -> void:
	if _is_running:
		stop_sprint()
	else:
		start_sprint(_mode)


func _play_current_target_note() -> void:
	var inst: String = AppState.get_active_instrument()
	var timbre: String = InstrumentRegistry.get_module(inst).get_timbre()
	AudioEngine.play_note(_current_target_midi, 0.75, timbre, 0.85)


func _toggle_mic_listen() -> void:
	_mic_enabled = not _mic_enabled
	if _mic_enabled:
		MicPitchEngine.start_listening()
	else:
		MicPitchEngine.stop_listening()
		if _tone_pill != null:
			_tone_pill.reset()
	_refresh_mic_button()


func _set_btn_h_pad(btn: Button, pad_x: int) -> void:
	for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := btn.get_theme_stylebox(st_name) as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = pad_x
			sb.content_margin_right = pad_x


func _refresh_mic_button() -> void:
	if _mic_btn == null:
		return
	var small_mob: bool = _is_small_mobile()
	var fs: int = 15 if small_mob else 13
	_mic_btn.custom_minimum_size = Vector2(0, 46 if small_mob else 36)
	if _mic_enabled:
		_mic_btn.text = "Mic: ON"
		UITheme.style_button(_mic_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, fs, 12)
	else:
		_mic_btn.text = "Mic: OFF"
		UITheme.style_soft_button(_mic_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, fs, 12)
	if small_mob:
		_set_btn_h_pad(_mic_btn, 10)


func _toggle_piano_input() -> void:
	_use_piano_input = not _use_piano_input
	_refresh_input_mode()
	AudioEngine.play_sfx_tap()


func _refresh_input_mode() -> void:
	var inst: String = AppState.get_active_instrument()
	var can_use_inst: bool = _supports_instrument_underneath(inst)
	var show_inst: bool = can_use_inst and _use_piano_input
	var small_mob: bool = _is_small_mobile()
	var fs: int = 15 if small_mob else 13
	if _note_pad_box != null:
		_note_pad_box.visible = not show_inst
	if _instrument_box != null:
		_instrument_box.visible = show_inst
	if _piano_toggle_btn != null:
		_piano_toggle_btn.visible = can_use_inst
		_piano_toggle_btn.custom_minimum_size = Vector2(0, 46 if small_mob else 36)
		_piano_toggle_btn.text = "Note Pad" if show_inst else _instrument_toggle_label(inst)
		if show_inst:
			UITheme.style_segmented_button(_piano_toggle_btn, true, UITheme.PURPLE, fs)
		else:
			UITheme.style_soft_button(_piano_toggle_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, fs, 12)
		if small_mob:
			_set_btn_h_pad(_piano_toggle_btn, 10)


func _set_accidental_mod(val: int) -> void:
	_accidental_mod = clampi(val, -1, 1)
	_refresh_accidental_styles()
	AudioEngine.play_sfx_tap()


func _refresh_accidental_styles() -> void:
	var small_mob: bool = _is_small_mobile()
	var acc_fs: int = 15 if small_mob else 13
	var acc_h: float = 46.0 if small_mob else 36.0
	var acc_w: float = 86.0 if small_mob else 86.0
	for raw_k in _acc_btns.keys():
		var k: int = int(raw_k)
		var btn: Button = _acc_btns[k] as Button
		var accent: Color = UITheme.BLUE if k < 0 else (UITheme.RED if k > 0 else UITheme.GREEN)
		btn.custom_minimum_size = Vector2(acc_w, acc_h)
		UITheme.style_segmented_button(btn, k == _accidental_mod, accent, acc_fs)
		if small_mob:
			btn.add_theme_font_override("font", UITheme.get_display_font())
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb := btn.get_theme_stylebox(st_name) as StyleBoxFlat
				if sb != null:
					sb.content_margin_left = 10
					sb.content_margin_right = 10

	var suffix: String = "♯" if _accidental_mod > 0 else ("♭" if _accidental_mod < 0 else "")
	for raw_l in NOTE_LETTERS:
		var letter: String = str(raw_l)
		if _note_btns.has(letter):
			var nb: Button = _note_btns[letter] as Button
			nb.text = letter + suffix


func _refresh_mode_styles() -> void:
	var small_mob: bool = _is_small_mobile()
	var fs: int = 15 if small_mob else 13
	var btn_h: float = 46.0 if small_mob else 34.0
	var pad_x: int = 10 if small_mob else 14
	for raw_k in _mode_btns.keys():
		var mid: String = str(raw_k)
		var entry: Dictionary = _mode_btns[mid]
		var btn: Button = entry["btn"] as Button
		var col: Color = entry["color"] as Color
		var active: bool = (mid == _mode)
		btn.custom_minimum_size = Vector2(0, btn_h)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
		UITheme.style_segmented_button(btn, active, col, fs)
		if small_mob:
			btn.add_theme_font_override("font", UITheme.get_display_font())
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := btn.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = pad_x
				sb.content_margin_right = pad_x
				if not active and st_name == "normal":
					sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
					sb.set_border_width_all(0)


func _refresh_header_stats(inst: String) -> void:
	if _mastered_lbl != null:
		var mastered: int = AppState.get_mastered_note_count(inst)
		_mastered_lbl.text = "Mastered: %d" % mastered

	if _best_lbl != null:
		var best: int = int(_best_scores.get(inst, 0))
		_best_lbl.text = "Best: %d" % best

	if _weak_lbl != null:
		var weak: Array[int] = AppState.get_weak_notes(inst, 4)
		var names: Array[String] = []
		for m in weak:
			names.append(MusicTheory.midi_to_full_name(m))
		_weak_lbl.text = "Focus: %s" % (" · ".join(names) if not names.is_empty() else "All Clear")

	_refresh_midi_pill()


func _refresh_midi_pill() -> void:
	if _midi_pill == null or _midi_lbl == null:
		return
	var has_midi: bool = MidiInputEngine.has_connected_device()
	_midi_pill.visible = has_midi
	if has_midi:
		var devs: PackedStringArray = MidiInputEngine.get_device_names()
		if not devs.is_empty():
			var dname: String = str(devs[0])
			if dname.length() > 18:
				dname = dname.substr(0, 17).strip_edges() + "…"
			_midi_lbl.text = "MIDI: %s" % dname
		else:
			_midi_lbl.text = "MIDI Connected"


func _refresh_hud_pills() -> void:
	if _timer_lbl == null:
		return
	if _mode == "sprint":
		var secs: int = int(ceil(_time_remaining))
		_timer_lbl.text = "%ds" % secs
		var t_bg: Color = UITheme.BG_SUBTLE
		var t_fg: Color = UITheme.TEXT_DARK
		if _is_running and secs <= 6:
			t_bg = UITheme.RED
			t_fg = Color.WHITE
		elif _is_running and secs <= 15:
			t_bg = UITheme.ORANGE
			t_fg = Color.WHITE
		elif _is_running:
			t_bg = UITheme.GOLD_TINT
			t_fg = UITheme.ORANGE_SHADOW
		_style_pill(_timer_pill, _timer_lbl, t_bg, t_fg)

		var npm: float = (float(_score) / maxf(0.15, _elapsed_sec / 60.0)) if _elapsed_sec > 1.0 else 0.0
		_speed_lbl.text = "%.0f /min" % npm
		if _progress_bar != null:
			_progress_bar.value = clampf((_time_remaining / SPRINT_DURATION_SEC) * 100.0, 0.0, 100.0)
			UITheme.style_progress_bar(_progress_bar, UITheme.RED if (_is_running and secs <= 10) else UITheme.ORANGE)
	else:
		var shown_idx: int = WEAK_DRILL_COUNT if (_summary_card != null and _summary_card.visible) else mini(WEAK_DRILL_COUNT, _card_idx + (1 if _is_running else 0))
		_timer_lbl.text = "Card %d / %d" % [maxi(1, shown_idx), WEAK_DRILL_COUNT]
		_style_pill(_timer_pill, _timer_lbl, UITheme.SKY_TINT, UITheme.BLUE_SHADOW)
		var acc_pct: int = int(round((float(_score) / float(maxi(1, _attempts))) * 100.0)) if _attempts > 0 else 100
		_speed_lbl.text = "Acc: %d%%" % acc_pct
		if _progress_bar != null:
			var pct: float = 100.0 if (_summary_card != null and _summary_card.visible) else ((float(mini(_card_idx, WEAK_DRILL_COUNT)) / float(WEAK_DRILL_COUNT)) * 100.0 if _is_running else 0.0)
			_progress_bar.value = pct
			UITheme.style_progress_bar(_progress_bar, UITheme.TEAL)

	_score_lbl.text = "Score: %d" % _score
	if _streak_pill != null:
		_streak_pill.visible = (_streak >= 2)
		if _streak >= 2:
			_streak_lbl.text = "x%d!" % _streak


func _style_pill(pill: PanelContainer, lbl: Label, bg: Color, fg: Color) -> void:
	if pill == null or lbl == null:
		return
	var sb := pill.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		var dup := sb.duplicate() as StyleBoxFlat
		dup.bg_color = bg
		pill.add_theme_stylebox_override("panel", dup)
	lbl.add_theme_color_override("font_color", fg)


func _trigger_stage_flash(kind: String) -> void:
	_flash_kind = kind
	_flash_timer = 0.28 if kind == "hit" else 0.36
	if _stage_card == null:
		return
	if kind == "hit":
		_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style(UITheme.SAGE_TINT, UITheme.GREEN))
	else:
		_stage_card.add_theme_stylebox_override("panel", _make_stage_card_style(Color("#FDF3EF"), UITheme.ORANGE))


func _set_feedback(text: String, bg: Color, border: Color, fg: Color) -> void:
	_set_feedback_visual(bg, border, fg)
	if _feedback_lbl != null:
		_feedback_lbl.text = text


func _set_feedback_visual(bg: Color, border: Color, fg: Color) -> void:
	if _feedback_panel != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(12)
		sb.anti_aliasing = true
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		_feedback_panel.add_theme_stylebox_override("panel", sb)
	if _feedback_lbl != null:
		_feedback_lbl.add_theme_color_override("font_color", fg)


static func _note_mnemonic(midi: int, clef: String) -> String:
	var use_bass: bool = (clef == "bass") or (clef == "grand" and midi < 60)
	if use_bass:
		match midi:
			43: return "Bass Line 1 (Good Boys Do Fine Always -> G)."
			45: return "Bass Space 1 (All Cows Eat Grass -> A)."
			47: return "Bass Line 2 (Good Boys Do Fine Always -> B)."
			48: return "Bass Space 2 (All Cows Eat Grass -> C)."
			50: return "Bass Line 3 (Good Boys Do Fine Always -> D)."
			52: return "Bass Space 3 (All Cows Eat Grass -> E)."
			53: return "Bass Line 4 (between the Bass clef dots -> F)."
			55: return "Bass Space 4 (All Cows Eat Grass -> G)."
			57: return "Bass Line 5 (top line -> A)."
			59: return "Just above the top Bass line -> B3."
			_: return "Count from F3 (line 4 between the Bass dots)!"
	match midi:
		60: return "Middle C sits on its own ledger line below Treble!"
		62: return "D4 hangs just below the bottom Treble line (E4)."
		64: return "Treble Line 1 (Every Good Boy Does Fine -> E)."
		65: return "Treble Space 1 (F-A-C-E -> F)."
		67: return "Treble Line 2 (G-clef swirl -> G)."
		69: return "Treble Space 2 (F-A-C-E -> A)."
		71: return "Treble Line 3 (Every Good Boy Does Fine -> B)."
		72: return "Treble Space 3 (F-A-C-E -> C)."
		74: return "Treble Line 4 (Every Good Boy Does Fine -> D)."
		76: return "Treble Space 4 (F-A-C-E -> E)."
		77: return "Treble Line 5 (Every Good Boy Does Fine -> F)."
		79: return "G5 sits right on top of the 5th Treble line!"
		81: return "A5 sits on the first ledger line above Treble!"
		_: return "Use Treble spaces F-A-C-E and lines E-G-B-D-F!"
