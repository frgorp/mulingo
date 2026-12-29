class_name DuetScreen
extends VBoxContainer

# Standalone 2-Player Split-Screen Duet Mode (separate from the lesson plans!):
# - Two instruments play at once side-by-side (left = Player 1, right = Player 2)
# - Each player independently chooses their Instrument (all 9 instruments!),
#   their Difficulty (Easy / Medium / Hard), AND whether to Hide Keyboard / Visual Cues
#   to read real sheet music on a Staff!
# - Strictly follows the 3-tier instrument notation policy and adapts smoothly from Tablet to Mobile!

signal celebration_requested
signal choose_duet_requested(current_song_id: String)

const CHORD_PALETTE := ["C", "G", "Am", "F", "Dm", "Em", "D"]
const P1_KEY_MAP := {
	KEY_Z: 60, KEY_X: 62, KEY_C: 64, KEY_V: 65,
	KEY_B: 67, KEY_N: 69, KEY_M: 71, KEY_COMMA: 72,
}
const P2_KEY_MAP := {
	KEY_Q: 60, KEY_W: 62, KEY_E: 64, KEY_R: 65,
	KEY_T: 67, KEY_Y: 69, KEY_U: 71, KEY_I: 72,
}

var _song_id: String = "koriko_waltz"
var _bpm: float = 96.0
var _metronome_on: bool = true
var _guide_audio_on: bool = true

var _is_playing: bool = false
var _current_beat: float = -4.0
var _last_tick_beat: int = -99
var _p1_last_hit_beat: float = -99.0
var _p2_last_hit_beat: float = -99.0

# Per-player state dicts: {inst, diff, hide_cues, events, hits, total, active_chord, widgets...}
var _p1: Dictionary = {}
var _p2: Dictionary = {}

var _hdr_box: BoxContainer
var _hdr_controls: HFlowContainer
var _song_title_lbl: Label
var _choose_duet_btn: Button
var _play_btn: Button
var _bpm_lbl: Label
var _metro_btn: Button
var _guide_btn: Button
var _timeline: DuetTimelineWidget
var _split_box: BoxContainer
var _result_card: PanelContainer
var _result_inner: VBoxContainer
var _shared_mic_lbl: Label


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	var default_hide := AppState.get_hide_visual_cues()
	_p1 = {
		"num": 1,
		"name": "Player 1",
		"role": "Lead Melody",
		"color": UITheme.RED,
		"shadow": UITheme.RED_SHADOW,
		"mascot_char": "pip",
		"inst": MusicTheory.INSTRUMENT_PIANO,
		"diff": "hard",
		"hide_cues": default_hide,
		"events": [] as Array[Dictionary],
		"hits": 0,
		"total": 0,
		"active_chord": "C",
		"mic_cooldown": 0.0,
	}
	_p2 = {
		"num": 2,
		"name": "Player 2",
		"role": "Harmony & Chords",
		"color": UITheme.BLUE,
		"shadow": UITheme.BLUE_SHADOW,
		"mascot_char": "bramble",
		"inst": MusicTheory.INSTRUMENT_UKULELE,
		"diff": "easy",
		"hide_cues": false,
		"events": [] as Array[Dictionary],
		"hits": 0,
		"total": 0,
		"active_chord": "C",
		"mic_cooldown": 0.0,
	}

	_build_ui()
	_select_song(_song_id)
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	resized.connect(_update_responsive_split)
	_update_responsive_split()


func _effective_width() -> float:
	if size.x > 1.0:
		return size.x
	var vp := get_viewport()
	return vp.get_visible_rect().size.x if vp != null else 1280.0


func _sync_flow_min_width(flow: HFlowContainer, single_row: bool) -> void:
	if flow == null:
		return
	if not single_row:
		flow.custom_minimum_size.x = 0.0
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var h_sep := flow.get_theme_constant("h_separation")
	var total_w := 0.0
	var count := 0
	for child in flow.get_children():
		if child is Control and (child as Control).visible:
			if count > 0:
				total_w += float(h_sep)
			total_w += (child as Control).get_combined_minimum_size().x
			count += 1
	flow.custom_minimum_size.x = total_w
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END


func _build_ui() -> void:
	# --- RESPONSIVE DUET TRANSPORT BAR (zero overflow on mobile, crisp 1-row on tablet/desktop!) ---
	var top_card := PanelContainer.new()
	top_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18, true)
	top_sb.content_margin_top = 8
	top_sb.content_margin_bottom = 8
	top_sb.content_margin_left = 14
	top_sb.content_margin_right = 14
	top_card.add_theme_stylebox_override("panel", top_sb)
	add_child(top_card)

	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_box.add_theme_constant_override("separation", 10)
	top_card.add_child(_hdr_box)

	_song_title_lbl = UITheme.make_heading("Duet: Koriko Seaside Waltz", 18, UITheme.TEXT_DARK)
	_song_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_song_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_song_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_box.add_child(_song_title_lbl)

	_hdr_controls = HFlowContainer.new()
	_hdr_controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_controls.add_theme_constant_override("h_separation", 6)
	_hdr_controls.add_theme_constant_override("v_separation", 6)
	_hdr_box.add_child(_hdr_controls)

	_choose_duet_btn = Button.new()
	_choose_duet_btn.text = "Choose Duet (%d) ▾" % DuetCatalog.SONGS.size()
	_choose_duet_btn.custom_minimum_size = Vector2(0, 40)
	_choose_duet_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_choose_duet_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 13)
	_choose_duet_btn.pressed.connect(func(): choose_duet_requested.emit(_song_id))
	_hdr_controls.add_child(_choose_duet_btn)

	var slower := Button.new()
	slower.text = "-8"
	slower.custom_minimum_size = Vector2(38, 38)
	slower.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(slower, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 12)
	slower.pressed.connect(func(): _adjust_bpm(-8.0))
	_hdr_controls.add_child(slower)

	var bpm_pill := UITheme.make_pill("96 BPM", Color("#EDE4D2"), UITheme.TEXT_DARK, 12)
	bpm_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bpm_lbl = bpm_pill.get_child(0) as Label
	_hdr_controls.add_child(bpm_pill)

	var faster := Button.new()
	faster.text = "+8"
	faster.custom_minimum_size = Vector2(38, 38)
	faster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(faster, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 12)
	faster.pressed.connect(func(): _adjust_bpm(8.0))
	_hdr_controls.add_child(faster)

	_metro_btn = Button.new()
	_metro_btn.text = "Metro: ON"
	_metro_btn.custom_minimum_size = Vector2(0, 38)
	_metro_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_metro_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12)
	_metro_btn.pressed.connect(func():
		_metronome_on = not _metronome_on
		_metro_btn.text = "Metro: ON" if _metronome_on else "Metro: OFF"
		if _metronome_on:
			UITheme.style_soft_button(_metro_btn, UITheme.GOLD_TINT, UITheme.ORANGE_SHADOW, 12)
		else:
			UITheme.style_soft_button(_metro_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 12)
	)
	_hdr_controls.add_child(_metro_btn)

	_guide_btn = Button.new()
	_guide_btn.text = "Guide: ON"
	_guide_btn.custom_minimum_size = Vector2(0, 38)
	_guide_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_guide_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, 12)
	_guide_btn.pressed.connect(func():
		_guide_audio_on = not _guide_audio_on
		_guide_btn.text = "Guide: ON" if _guide_audio_on else "Guide: OFF"
		if _guide_audio_on:
			UITheme.style_soft_button(_guide_btn, UITheme.SKY_TINT, UITheme.TEAL_SHADOW, 12)
		else:
			UITheme.style_soft_button(_guide_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 12)
	)
	_hdr_controls.add_child(_guide_btn)

	_play_btn = Button.new()
	_play_btn.text = "▶ START DUET"
	_play_btn.custom_minimum_size = Vector2(142, 40)
	_play_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	_play_btn.pressed.connect(_toggle_play)
	_hdr_controls.add_child(_play_btn)

	# --- SHARED 2-LANE TIMELINE ---
	_timeline = DuetTimelineWidget.new()
	_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_timeline)
	_timeline.custom_minimum_size = Vector2(0, 114)

	# Shared mic hint banner (visible only if both players use live mic instruments)
	_shared_mic_lbl = UITheme.make_label(
		"Tip: Both players selected a mic instrument — Player 1 uses live mic pitch, while Player 2 can tap the fingerboard/guide buttons or take turns!",
		13, UITheme.ORANGE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER
	)
	_shared_mic_lbl.visible = false
	add_child(_shared_mic_lbl)

	# --- END-OF-DUET CELEBRATION BANNER (hidden until song completes) ---
	_result_card = PanelContainer.new()
	_result_card.visible = false
	_result_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FFF9EA"), UITheme.YELLOW, 18, 2, 4))
	add_child(_result_card)

	_result_inner = VBoxContainer.new()
	_result_inner.add_theme_constant_override("separation", 10)
	_result_card.add_child(_result_inner)

	# --- SPLIT-SCREEN DUAL PLAYER PANES (Side-by-side on tablets, stacked vertically on < 840px!) ---
	_split_box = BoxContainer.new()
	_split_box.vertical = false
	_split_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split_box.add_theme_constant_override("separation", 12)
	add_child(_split_box)

	_build_player_pane(_p1)
	_build_player_pane(_p2)


func _update_responsive_split() -> void:
	var w := _effective_width()
	var stack_hdr := (w < 960.0)
	if _hdr_box != null:
		_hdr_box.vertical = stack_hdr
	_sync_flow_min_width(_hdr_controls, not stack_hdr)

	var stack_panes := (w < 840.0)
	if _split_box != null:
		_split_box.vertical = stack_panes

	var pane_w := w if stack_panes else (w - 12.0) * 0.5
	for p in [_p1, _p2]:
		var phdr = p.get("hdr_box")
		var pacts = p.get("hdr_actions")
		var pmasc = p.get("mascot")
		var stack_phdr := (pane_w < 460.0)
		if phdr is BoxContainer:
			(phdr as BoxContainer).vertical = stack_phdr
		if pacts is HFlowContainer:
			_sync_flow_min_width(pacts as HFlowContainer, not stack_phdr)
		if pmasc is Control:
			(pmasc as Control).visible = (pane_w >= 390.0)
		var csplit = p.get("chord_split")
		var cside = p.get("chord_side")
		var stack_chord := (pane_w < 430.0)
		if csplit is BoxContainer and is_instance_valid(csplit):
			(csplit as BoxContainer).vertical = stack_chord
		if cside is Control and is_instance_valid(cside):
			(cside as Control).custom_minimum_size.x = 0.0 if stack_chord else 148.0


func _build_player_pane(p: Dictionary) -> void:
	var pnum: int = int(p["num"])
	var pcol: Color = p["color"]

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_sb := UITheme.make_card_style(UITheme.BG_SURFACE, pcol.lerp(UITheme.BORDER_HAIRLINE, 0.45), 18, true)
	card_sb.content_margin_top = 8
	card_sb.content_margin_bottom = 8
	card_sb.content_margin_left = 12
	card_sb.content_margin_right = 12
	card.add_theme_stylebox_override("panel", card_sb)
	_split_box.add_child(card)
	p["card"] = card

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 8)
	card.add_child(pv)

	# Player Header Row: Mascot + Name + Next Target Pill + Sight-Reading Hide Cues Toggle
	var hdr := BoxContainer.new()
	hdr.vertical = false
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)
	pv.add_child(hdr)
	p["hdr_box"] = hdr

	var hdr_left := HBoxContainer.new()
	hdr_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_left.add_theme_constant_override("separation", 8)
	hdr.add_child(hdr_left)

	var mascot := MascotWidget.new()
	mascot.custom_minimum_size = Vector2(42, 42)
	mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mascot.set_character(str(p["mascot_char"]))
	hdr_left.add_child(mascot)
	p["mascot"] = mascot

	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_theme_constant_override("separation", 1)
	hdr_left.add_child(nv)

	var name_lbl := UITheme.make_heading("%s — %s" % [str(p["name"]), str(p["role"])], 15, pcol)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(name_lbl)

	var status_lbl := UITheme.make_label("Ready to play!", 12, UITheme.TEXT_MUTED)
	nv.add_child(status_lbl)
	p["status_lbl"] = status_lbl

	var hdr_actions := HFlowContainer.new()
	hdr_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_actions.add_theme_constant_override("h_separation", 6)
	hdr_actions.add_theme_constant_override("v_separation", 6)
	hdr.add_child(hdr_actions)
	p["hdr_actions"] = hdr_actions

	var target_pill := UITheme.make_pill("Next: --", pcol, Color.WHITE, 12)
	target_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_actions.add_child(target_pill)
	p["target_lbl"] = target_pill.get_child(0) as Label

	# Sight-Reading / Hide Visual Cues Toggle (per player!)
	var cue_btn := Button.new()
	cue_btn.custom_minimum_size = Vector2(0, 36)
	cue_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cue_btn.pressed.connect(func():
		p["hide_cues"] = not bool(p["hide_cues"])
		_refresh_player_controls(p)
		_rebuild_player_instrument(p)
		_refresh_timeline_meta()
	)
	hdr_actions.add_child(cue_btn)
	p["cue_btn"] = cue_btn

	# Responsive Per-Player Control Strip: Compact Instrument Dropdown + Difficulty Segmented Buttons
	var cfg_row := HFlowContainer.new()
	cfg_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_row.add_theme_constant_override("h_separation", 6)
	cfg_row.add_theme_constant_override("v_separation", 6)
	pv.add_child(cfg_row)

	var inst_opt := OptionButton.new()
	inst_opt.custom_minimum_size = Vector2(134, 38)
	for i in range(MusicTheory.INSTRUMENT_ORDER.size()):
		var iid: String = str(MusicTheory.INSTRUMENT_ORDER[i])
		inst_opt.add_item(str(MusicTheory.INSTRUMENTS[iid]["name"]), i)
	UITheme.style_option_button(inst_opt, pcol, UITheme.TEXT_DARK, 13)
	inst_opt.item_selected.connect(func(idx: int):
		p["inst"] = str(MusicTheory.INSTRUMENT_ORDER[clampi(idx, 0, MusicTheory.INSTRUMENT_ORDER.size() - 1)])
		_on_player_config_changed(pnum)
	)
	cfg_row.add_child(inst_opt)
	p["inst_opt"] = inst_opt

	var diff_btns: Dictionary = {}
	for did in DuetCatalog.DIFFICULTY_ORDER:
		var dkey: String = str(did)
		var dinfo: Dictionary = DuetCatalog.DIFFICULTIES[dkey]
		var db := Button.new()
		db.text = str(dinfo["label"])
		db.custom_minimum_size = Vector2(72, 38)
		db.pressed.connect(func():
			p["diff"] = dkey
			_on_player_config_changed(pnum)
		)
		diff_btns[dkey] = db
		cfg_row.add_child(db)
	p["diff_btns"] = diff_btns

	# Dynamic Instrument Stage Container
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 8)
	pv.add_child(stage)
	p["stage"] = stage

	_refresh_player_controls(p)
	_rebuild_player_instrument(p)


func _refresh_player_controls(p: Dictionary) -> void:
	var inst_id: String = str(p["inst"])
	var diff_id: String = str(p["diff"])
	var hide_cues: bool = bool(p["hide_cues"])

	var inst_opt: OptionButton = p.get("inst_opt")
	if inst_opt != null:
		var idx := MusicTheory.INSTRUMENT_ORDER.find(inst_id)
		if idx >= 0:
			inst_opt.select(idx)

	var diff_btns: Dictionary = p["diff_btns"]
	for did in diff_btns.keys():
		var b: Button = diff_btns[did]
		var dinfo: Dictionary = DuetCatalog.DIFFICULTIES[did]
		UITheme.style_segmented_button(b, did == diff_id, dinfo["color"], 13)

	var cue_btn: Button = p["cue_btn"]
	if hide_cues:
		cue_btn.text = "Staff Only"
		UITheme.style_button(cue_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 12, 10)
	else:
		cue_btn.text = "Hide Keys"
		UITheme.style_soft_button(cue_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, 12)


func _rebuild_player_instrument(p: Dictionary) -> void:
	var stage: VBoxContainer = p["stage"]
	for c in stage.get_children():
		c.queue_free()

	p["piano"] = null
	p["guitar"] = null
	p["ukulele"] = null
	p["bowed"] = null
	p["wind"] = null
	p["trumpet"] = null
	p["meter"] = null
	p["vocal_lane"] = null
	p["staff"] = null
	p["strum_btn"] = null
	p["chord_btns"] = {}
	p["chord_split"] = null
	p["chord_side"] = null

	var pnum: int = int(p["num"])
	var inst_id: String = str(p["inst"])
	var hide_cues: bool = bool(p["hide_cues"])
	var clef := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else "treble"

	# SIGHT-READING MODE: Follows 3-tier notation policy!
	if hide_cues:
		var nmode := MusicTheory.get_notation_mode(inst_id)
		if nmode != MusicTheory.NOTATION_PITCH_BAR_ONLY:
			var staff := StaffWidget.new()
			staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			staff.color_notes = false # Pure black sheet music ink for genuine note reading!
			staff.show_notes([60 if clef == "treble" else 48], clef)
			stage.add_child(staff)
			staff.custom_minimum_size = Vector2(0, 134 if nmode == MusicTheory.NOTATION_STAFF_ONLY else 112)
			p["staff"] = staff

		if nmode == MusicTheory.NOTATION_STAFF_AND_THIN_PITCH:
			var meter := PitchMeterWidget.new()
			meter.instrument_id = inst_id
			meter.tolerance_cents = 28.0
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(meter)
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(0, 44)
			p["meter"] = meter
		elif nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY:
			var vlane := VocalPitchLaneWidget.new()
			vlane.compact_mode = true
			vlane.allow_octave_equiv = true
			vlane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(vlane)
			vlane.custom_minimum_size = Vector2(0, 108)
			p["vocal_lane"] = vlane

			var meter := PitchMeterWidget.new()
			meter.instrument_id = inst_id
			meter.tolerance_cents = 35.0
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(meter)
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(0, 44)
			p["meter"] = meter

		var key_hint := "Z X C V B N M ," if pnum == 1 else "Q W E R T Y U I"
		var tip_txt := "Sing the note shown in the pitch bar via Mic!" if nmode == MusicTheory.NOTATION_PITCH_BAR_ONLY else "Keyboard hidden! Read the staff & play via Mic or PC keys [%s]." % key_hint
		var tip := UITheme.make_label(tip_txt, 12, UITheme.PURPLE_SHADOW, HORIZONTAL_ALIGNMENT_CENTER)
		stage.add_child(tip)
		_sync_player_guides(p)
		_check_shared_mic_hint()
		return

	# STANDARD INTERACTIVE VISUAL INSTRUMENT MODE:
	match inst_id:
		MusicTheory.INSTRUMENT_PIANO:
			var piano := PianoWidget.new()
			piano.set_range(55, 76) # Wide G3 -> E5 range (~2 octaves!) in split-screen
			piano.custom_minimum_size = Vector2(0, 162)
			piano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			piano.color_keys = AppState.get_color_keys_enabled()
			piano.show_labels = (str(p["diff"]) != "hard")
			piano.keyboard_input_enabled = false # Handled per-player by DuetScreen dual keyboard map
			piano.note_pressed.connect(func(midi: int): _on_player_note_input(pnum, midi, ""))
			stage.add_child(piano)
			p["piano"] = piano

			var kh := "PC Keys: Z X C V B N M ," if pnum == 1 else "PC Keys: Q W E R T Y U I"
			stage.add_child(UITheme.make_label("Tap keys or use %s" % kh, 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

		MusicTheory.INSTRUMENT_GUITAR:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 8)
			stage.add_child(hb)
			p["chord_split"] = hb

			var gf := GuitarFretboardWidget.new()
			gf.mode = "diagram_view"
			gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gf.load_chord_diagram(str(p["active_chord"]), false)
			hb.add_child(gf)
			gf.custom_minimum_size = Vector2(0, 184)
			p["guitar"] = gf

			var side_v := VBoxContainer.new()
			side_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side_v.add_theme_constant_override("separation", 6)
			hb.add_child(side_v)
			p["chord_side"] = side_v

			var strum := Button.new()
			strum.text = "STRUM %s" % str(p["active_chord"])
			strum.custom_minimum_size = Vector2(0, 48)
			UITheme.style_button(strum, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 14)
			strum.pressed.connect(func():
				gf.strum_current()
				_on_player_note_input(pnum, -1, str(p["active_chord"]))
			)
			side_v.add_child(strum)
			p["strum_btn"] = strum

			var cgrid := GridContainer.new()
			cgrid.columns = 2
			cgrid.add_theme_constant_override("h_separation", 5)
			cgrid.add_theme_constant_override("v_separation", 5)
			side_v.add_child(cgrid)
			var cbtns: Dictionary = {}
			for ch in CHORD_PALETTE:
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
					_on_player_note_input(pnum, -1, csym)
				)
				cbtns[csym] = cb
				cgrid.add_child(cb)
			p["chord_btns"] = cbtns

		MusicTheory.INSTRUMENT_UKULELE:
			var hb := BoxContainer.new()
			hb.vertical = false
			hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_theme_constant_override("separation", 8)
			stage.add_child(hb)
			p["chord_split"] = hb

			var uf := UkuleleFretboardWidget.new()
			uf.mode = "diagram_view"
			uf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			uf.load_chord_diagram(str(p["active_chord"]), false)
			hb.add_child(uf)
			uf.custom_minimum_size = Vector2(0, 184)
			p["ukulele"] = uf

			var side_v := VBoxContainer.new()
			side_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side_v.add_theme_constant_override("separation", 6)
			hb.add_child(side_v)
			p["chord_side"] = side_v

			var strum := Button.new()
			strum.text = "STRUM %s" % str(p["active_chord"])
			strum.custom_minimum_size = Vector2(0, 48)
			UITheme.style_button(strum, UITheme.TEAL, UITheme.TEAL_SHADOW, Color.WHITE, 14)
			strum.pressed.connect(func():
				uf.strum_current()
				_on_player_note_input(pnum, -1, str(p["active_chord"]))
			)
			side_v.add_child(strum)
			p["strum_btn"] = strum

			var cgrid := GridContainer.new()
			cgrid.columns = 2
			cgrid.add_theme_constant_override("h_separation", 5)
			cgrid.add_theme_constant_override("v_separation", 5)
			side_v.add_child(cgrid)
			var cbtns: Dictionary = {}
			for ch in CHORD_PALETTE:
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
					_on_player_note_input(pnum, -1, csym)
				)
				cbtns[csym] = cb
				cgrid.add_child(cb)
			p["chord_btns"] = cbtns

		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO:
			# Variable strings: Notes on Staff + THIN 44px pitch bar + Bowed Fingerboard!
			var staff := StaffWidget.new()
			staff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			staff.color_notes = AppState.get_color_keys_enabled()
			staff.show_notes([62 if clef == "treble" else 48], clef)
			stage.add_child(staff)
			staff.custom_minimum_size = Vector2(0, 96)
			p["staff"] = staff

			var meter := PitchMeterWidget.new()
			meter.instrument_id = inst_id
			meter.tolerance_cents = 28.0
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(meter)
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(0, 44)
			p["meter"] = meter

			var bw := BowedStringWidget.new()
			bw.set_instrument(inst_id)
			bw.show_finger_tapes = (str(p["diff"]) != "hard")
			bw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bw.note_tapped.connect(func(midi: int): _on_player_note_input(pnum, midi, ""))
			stage.add_child(bw)
			bw.custom_minimum_size = Vector2(0, 172)
			p["bowed"] = bw

		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI:
			# Set-pitch wind instruments: Staff notation + fingering diagram (NO pitch bar!)
			var staff_w := StaffWidget.new()
			staff_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			staff_w.color_notes = AppState.get_color_keys_enabled()
			staff_w.show_notes([74], "treble")
			stage.add_child(staff_w)
			staff_w.custom_minimum_size = Vector2(0, 96)
			p["staff"] = staff_w

			var wf := WindFingeringWidget.new()
			wf.set_instrument(inst_id)
			wf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wf.note_played.connect(func(midi: int): _on_player_note_input(pnum, midi, ""))
			stage.add_child(wf)
			wf.custom_minimum_size = Vector2(0, 136)
			p["wind"] = wf

		MusicTheory.INSTRUMENT_TRUMPET:
			# Set-pitch brass instrument: Staff notation + 3-valve diagram (NO pitch bar!)
			var staff_t := StaffWidget.new()
			staff_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			staff_t.color_notes = AppState.get_color_keys_enabled()
			staff_t.show_notes([65], "treble")
			stage.add_child(staff_t)
			staff_t.custom_minimum_size = Vector2(0, 96)
			p["staff"] = staff_t

			var tw := TrumpetValveWidget.new()
			tw.mode = "diagram"
			tw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tw.note_blown.connect(func(midi: int, _v: Array): _on_player_note_input(pnum, midi, ""))
			stage.add_child(tw)
			tw.custom_minimum_size = Vector2(0, 144)
			p["trumpet"] = tw

		MusicTheory.INSTRUMENT_VOICE:
			# Singing ONLY: Live rising/falling vocal pitch lane + thin meter + tap reference buttons (NO staff!)
			var vlane := VocalPitchLaneWidget.new()
			vlane.compact_mode = true
			vlane.allow_octave_equiv = true
			vlane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(vlane)
			vlane.custom_minimum_size = Vector2(0, 104)
			p["vocal_lane"] = vlane

			var meter := PitchMeterWidget.new()
			meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
			meter.tolerance_cents = 35.0
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stage.add_child(meter)
			meter.set_thin_mode(true)
			meter.custom_minimum_size = Vector2(0, 44)
			p["meter"] = meter

			var note_row := HFlowContainer.new()
			note_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			note_row.alignment = FlowContainer.ALIGNMENT_CENTER
			note_row.add_theme_constant_override("h_separation", 6)
			note_row.add_theme_constant_override("v_separation", 6)
			stage.add_child(note_row)

			for m in [60, 62, 64, 65, 67, 69, 71, 72]:
				var mv: int = int(m)
				var nb := Button.new()
				nb.text = "%s (%s)" % [MusicTheory.midi_to_note_name(mv), MusicTheory.midi_to_solfege(mv)]
				nb.custom_minimum_size = Vector2(0, 40)
				UITheme.style_soft_button(nb, Color("#F9EEF2"), UITheme.ROSE_SHADOW, 13)
				nb.pressed.connect(func():
					AudioEngine.play_note(mv, 0.75, "voice", 0.85)
					_on_player_note_input(pnum, mv, "")
				)
				note_row.add_child(nb)

	_update_responsive_split()
	_sync_player_guides(p)
	_check_shared_mic_hint()


func _uses_mic(p: Dictionary) -> bool:
	var inst := str(p["inst"])
	return bool(p["hide_cues"]) or inst in [
		MusicTheory.INSTRUMENT_VIOLIN, MusicTheory.INSTRUMENT_CELLO,
		MusicTheory.INSTRUMENT_FLUTE, MusicTheory.INSTRUMENT_DIZI,
		MusicTheory.INSTRUMENT_TRUMPET, MusicTheory.INSTRUMENT_VOICE
	]


func _check_shared_mic_hint() -> void:
	if _shared_mic_lbl == null:
		return
	_shared_mic_lbl.visible = _uses_mic(_p1) and _uses_mic(_p2)


func _select_song(song_id: String) -> void:
	stop_duet()
	_song_id = song_id
	var song := DuetCatalog.get_song(song_id)
	_bpm = float(song.get("bpm", 96))
	_bpm_lbl.text = "%d BPM" % int(_bpm)
	_result_card.visible = false
	if _song_title_lbl != null:
		_song_title_lbl.text = "Duet: %s" % str(song["title"])

	_rebuild_charts()


func _adjust_bpm(delta_bpm: float) -> void:
	_bpm = clampf(_bpm + delta_bpm, 56.0, 132.0)
	_bpm_lbl.text = "%d BPM" % int(_bpm)


func _on_player_config_changed(pnum: int) -> void:
	var p := _p1 if pnum == 1 else _p2
	_refresh_player_controls(p)
	_rebuild_player_instrument(p)
	_rebuild_charts()


func _rebuild_charts() -> void:
	var song := DuetCatalog.get_song(_song_id)
	_p1["events"] = DuetCatalog.build_part_events(_song_id, 1, str(_p1["diff"]), str(_p1["inst"]))
	_p2["events"] = DuetCatalog.build_part_events(_song_id, 2, str(_p2["diff"]), str(_p2["inst"]))
	_p1["hits"] = 0
	_p1["total"] = (_p1["events"] as Array).size()
	_p2["hits"] = 0
	_p2["total"] = (_p2["events"] as Array).size()

	_timeline.is_free_jam = bool(song.get("is_free_jam", false))
	_timeline.free_jam_chords = song.get("chords_preview", ["C", "G", "Am", "F"])
	_timeline.beats_per_bar = int(song.get("beats_per_bar", 4))
	_timeline.total_beats = float(song.get("total_beats", 16.0))
	_timeline.p1_events = _p1["events"]
	_timeline.p2_events = _p2["events"]
	_timeline.current_beat = 0.0
	_refresh_timeline_meta()
	_sync_player_guides(_p1)
	_sync_player_guides(_p2)


func _refresh_timeline_meta() -> void:
	var i1 := str(MusicTheory.INSTRUMENTS[str(_p1["inst"])]["name"])
	var d1 := str(DuetCatalog.get_difficulty_info(str(_p1["diff"]))["label"])
	var i2 := str(MusicTheory.INSTRUMENTS[str(_p2["inst"])]["name"])
	var d2 := str(DuetCatalog.get_difficulty_info(str(_p2["diff"]))["label"])

	_timeline.p1_title = "P1: %s (%s)" % [i1, d1]
	_timeline.p2_title = "P2: %s (%s)" % [i2, d2]
	_timeline.p1_score_text = "%d/%d" % [int(_p1["hits"]), int(_p1["total"])]
	_timeline.p2_score_text = "%d/%d" % [int(_p2["hits"]), int(_p2["total"])]
	_timeline.p1_hide_labels = bool(_p1["hide_cues"])
	_timeline.p2_hide_labels = bool(_p2["hide_cues"])
	_timeline.queue_redraw()


func _toggle_play() -> void:
	if _is_playing:
		stop_duet()
	else:
		start_duet()


func start_duet() -> void:
	_result_card.visible = false
	_rebuild_charts()
	var song := DuetCatalog.get_song(_song_id)
	var is_jam := bool(song.get("is_free_jam", false))
	_current_beat = 0.0 if is_jam else -float(int(song.get("beats_per_bar", 4)))
	_last_tick_beat = -99
	_p1_last_hit_beat = -99.0
	_p2_last_hit_beat = -99.0
	_is_playing = true
	_timeline.is_running = true
	_timeline.current_beat = _current_beat
	_play_btn.text = "■ STOP DUET"
	UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)

	(_p1["mascot"] as MascotWidget).set_mood("singing")
	(_p2["mascot"] as MascotWidget).set_mood("singing")
	if _uses_mic(_p1) or _uses_mic(_p2):
		MicPitchEngine.start_listening()


func stop_duet() -> void:
	_is_playing = false
	if _timeline != null:
		_timeline.is_running = false
		_timeline.queue_redraw()
	if _play_btn != null:
		_play_btn.text = "▶ START DUET"
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode
		if P1_KEY_MAP.has(code):
			var m1: int = int(P1_KEY_MAP[code])
			var tim1: String = str(MusicTheory.INSTRUMENTS[str(_p1["inst"])]["timbre"])
			AudioEngine.play_note(m1, 0.75, tim1, 0.85)
			if _p1.get("piano") != null:
				(_p1["piano"] as PianoWidget).flash_note(m1)
			_on_player_note_input(1, m1, "")
			get_viewport().set_input_as_handled()
		elif P2_KEY_MAP.has(code):
			var m2: int = int(P2_KEY_MAP[code])
			var tim2: String = str(MusicTheory.INSTRUMENTS[str(_p2["inst"])]["timbre"])
			AudioEngine.play_note(m2, 0.75, tim2, 0.85)
			if _p2.get("piano") != null:
				(_p2["piano"] as PianoWidget).flash_note(m2)
			_on_player_note_input(2, m2, "")
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _is_playing:
		return

	_p1["mic_cooldown"] = maxf(0.0, float(_p1["mic_cooldown"]) - delta)
	_p2["mic_cooldown"] = maxf(0.0, float(_p2["mic_cooldown"]) - delta)

	var beats_per_sec := _bpm / 60.0
	_current_beat += delta * beats_per_sec
	_timeline.current_beat = _current_beat

	var song := DuetCatalog.get_song(_song_id)
	var bpb: int = int(song.get("beats_per_bar", 4))
	var tick := int(floor(_current_beat))
	if tick > _last_tick_beat:
		_last_tick_beat = tick
		if _metronome_on or _current_beat < 0.0:
			AudioEngine.play_click(posmod(tick, maxi(1, bpb)) == 0)

	if bool(song.get("is_free_jam", false)):
		return

	# Trigger optional soft guide audio + mark missed events
	_update_player_events(_p1)
	_update_player_events(_p2)
	_sync_player_guides(_p1)
	_sync_player_guides(_p2)

	var total_b: float = float(song.get("total_beats", 16.0))
	if _current_beat >= total_b + 1.0:
		_finish_duet()


func _update_player_events(p: Dictionary) -> void:
	var events: Array = p["events"]
	var win: float = float(DuetCatalog.get_difficulty_info(str(p["diff"]))["window_beats"])
	var inst_id: String = str(p["inst"])
	var timbre: String = str(MusicTheory.INSTRUMENTS[inst_id]["timbre"])

	for ev in events:
		var eb: float = float(ev["beat"])
		if _guide_audio_on and not bool(ev["guide_played"]) and _current_beat >= eb:
			ev["guide_played"] = true
			if not bool(ev["hit"]):
				if DuetCatalog.is_chord_instrument(inst_id):
					var sym := str(ev["chord"])
					var mids := MusicTheory.ukulele_chord_midis(sym) if inst_id == MusicTheory.INSTRUMENT_UKULELE else MusicTheory.guitar_chord_midis(sym)
					AudioEngine.play_chord(mids, 0.55, timbre, 0.016)
				else:
					AudioEngine.play_note(int(ev["midi"]), 0.45, timbre, 0.40)
		if not bool(ev["hit"]) and not bool(ev["missed"]) and _current_beat > eb + win:
			ev["missed"] = true
			(p["status_lbl"] as Label).text = "Keep going! Next note coming up!"


func _get_next_pending_events(p: Dictionary, count: int = 4) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in p["events"]:
		if not bool(ev["hit"]) and not bool(ev["missed"]):
			out.append(ev)
			if out.size() >= count:
				break
	return out


func _sync_player_guides(p: Dictionary) -> void:
	var upcoming := _get_next_pending_events(p, 4)
	var target_lbl: Label = p["target_lbl"]
	var hide_cues: bool = bool(p["hide_cues"])
	var inst_id: String = str(p["inst"])

	if upcoming.is_empty():
		target_lbl.text = "Free Jam!" if _timeline.is_free_jam else "Done!"
		return

	var cur := upcoming[0]
	var target_midi: int = int(cur["midi"])
	var target_chord: String = str(cur["chord"])
	target_lbl.text = ("Sing: %s" % str(cur["label"])) if (hide_cues and inst_id == MusicTheory.INSTRUMENT_VOICE) else ("Read Staff!" if hide_cues else ("Next: %s" % str(cur["label"])))

	if p.get("staff") != null:
		var staff: StaffWidget = p["staff"]
		var clef := "bass" if inst_id == MusicTheory.INSTRUMENT_CELLO else "treble"
		var staff_midis: Array[int] = []
		for u in upcoming:
			staff_midis.append(int(u["midi"]))
		staff.show_notes(staff_midis, clef)

	if p.get("meter") != null:
		var meter: PitchMeterWidget = p["meter"]
		meter.set_target_midi(target_midi, inst_id)
	if p.get("vocal_lane") != null:
		(p["vocal_lane"] as VocalPitchLaneWidget).set_live_target(target_midi)

	if p.get("piano") != null:
		var piano: PianoWidget = p["piano"]
		if str(p["diff"]) == "hard":
			piano.set_guides([])
		else:
			piano.set_guides([target_midi])

	if p.get("bowed") != null:
		var bw: BowedStringWidget = p["bowed"]
		bw.set_target_note(target_midi)
	if p.get("wind") != null:
		(p["wind"] as WindFingeringWidget).set_target_note(target_midi)
	if p.get("trumpet") != null:
		(p["trumpet"] as TrumpetValveWidget).set_target_note(target_midi, true)

	# For Easy/Medium Guitar/Ukulele, highlight the next chord button & auto-preview the diagram!
	if DuetCatalog.is_chord_instrument(inst_id):
		if str(p["diff"]) == "easy":
			p["active_chord"] = target_chord
			if p.get("guitar") != null:
				(p["guitar"] as GuitarFretboardWidget).load_chord_diagram(target_chord, false)
			if p.get("ukulele") != null:
				(p["ukulele"] as UkuleleFretboardWidget).load_chord_diagram(target_chord, false)
			if p.get("strum_btn") != null:
				(p["strum_btn"] as Button).text = "STRUM %s" % target_chord
		var cbtns: Dictionary = p.get("chord_btns", {})
		for csym in cbtns.keys():
			var cb: Button = cbtns[csym]
			if csym == target_chord and str(p["diff"]) != "hard":
				UITheme.style_button(cb, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 13, 10)
			elif csym == str(p["active_chord"]):
				UITheme.style_button(cb, p["color"], p["shadow"], Color.WHITE, 13, 10)
			else:
				UITheme.style_soft_button(cb, UITheme.BG_SUBTLE, UITheme.TEXT_DARK, 13)


func _on_player_note_input(pnum: int, midi: int, chord_sym: String) -> void:
	var p := _p1 if pnum == 1 else _p2
	if not _is_playing or _timeline.is_free_jam:
		(p["status_lbl"] as Label).text = "Jamming %s!" % (chord_sym if not chord_sym.is_empty() else MusicTheory.midi_to_full_name(midi))
		(p["mascot"] as MascotWidget).set_mood("happy")
		return

	var win: float = float(DuetCatalog.get_difficulty_info(str(p["diff"]))["window_beats"])
	var inst_id: String = str(p["inst"])
	var best_ev: Dictionary = {}
	var best_diff := 999.0

	for ev in p["events"]:
		if bool(ev["hit"]) or bool(ev["missed"]):
			continue
		var dt := absf(_current_beat - float(ev["beat"]))
		if dt <= win + 0.18 and dt < best_diff:
			best_diff = dt
			best_ev = ev

	if best_ev.is_empty():
		return

	var matched := false
	if not chord_sym.is_empty() and DuetCatalog.is_chord_instrument(inst_id):
		matched = (chord_sym == str(best_ev["chord"]))
	elif midi >= 0:
		matched = (midi == int(best_ev["midi"])) or (posmod(midi, 12) == posmod(int(best_ev["midi"]), 12))

	if matched:
		best_ev["hit"] = true
		p["hits"] = int(p["hits"]) + 1
		(p["status_lbl"] as Label).text = "Nice hit! (%s)" % str(best_ev["label"])
		(p["mascot"] as MascotWidget).set_mood("excited")

		var in_sync := false
		if pnum == 1:
			_p1_last_hit_beat = _current_beat
			in_sync = absf(_p1_last_hit_beat - _p2_last_hit_beat) <= 0.75
		else:
			_p2_last_hit_beat = _current_beat
			in_sync = absf(_p1_last_hit_beat - _p2_last_hit_beat) <= 0.75

		_timeline.trigger_hit(pnum, in_sync)
		_refresh_timeline_meta()
		_sync_player_guides(p)


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree() or not _is_playing:
		return

	# Route live mic to P1 if P1 uses mic, else P2 if P2 uses mic
	var mic_p: Dictionary = {}
	if _uses_mic(_p1):
		mic_p = _p1
	elif _uses_mic(_p2):
		mic_p = _p2
	else:
		return

	if mic_p.get("vocal_lane") != null:
		(mic_p["vocal_lane"] as VocalPitchLaneWidget).feed_pitch(info, 0.05)
	if mic_p.get("meter") != null:
		(mic_p["meter"] as PitchMeterWidget).feed_pitch(info)
	if mic_p.get("bowed") != null:
		(mic_p["bowed"] as BowedStringWidget).feed_live_pitch(info)

	if not bool(info.get("detected", false)) or float(mic_p["mic_cooldown"]) > 0.0:
		return

	var upcoming := _get_next_pending_events(mic_p, 1)
	if upcoming.is_empty():
		return
	var target_midi: int = int(upcoming[0]["midi"])
	var midi_f: float = float(info.get("midi_float", -1.0))
	if MusicTheory.pitch_matches_target(midi_f, target_midi, 42.0, true):
		mic_p["mic_cooldown"] = 0.25
		_on_player_note_input(int(mic_p["num"]), target_midi, "")


func _finish_duet() -> void:
	stop_duet()
	AudioEngine.play_sfx_fanfare()
	celebration_requested.emit()

	var p1_acc := float(int(_p1["hits"])) / maxf(1.0, float(int(_p1["total"])))
	var p2_acc := float(int(_p2["hits"])) / maxf(1.0, float(int(_p2["total"])))
	var combined_acc := (p1_acc + p2_acc) * 0.5

	var outcome := AppState.record_session_complete(
		"duet_" + _song_id,
		false,
		combined_acc,
		50,
		20,
		str(_p1["inst"])
	)

	(_p1["mascot"] as MascotWidget).set_mood("excited")
	(_p2["mascot"] as MascotWidget).set_mood("excited")

	for c in _result_inner.get_children():
		c.queue_free()

	var row := BoxContainer.new()
	row.vertical = (_effective_width() < 640.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_result_inner.add_child(row)

	var m1 := MascotWidget.new()
	m1.custom_minimum_size = Vector2(68, 68)
	m1.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m1.set_character("pip")
	m1.set_mood("excited")
	row.add_child(m1)

	var mid_v := VBoxContainer.new()
	mid_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_v.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_v.add_theme_constant_override("separation", 4)
	row.add_child(mid_v)

	var stars: int = int(outcome.get("stars", 1))
	var star_str := ""
	for i in range(3):
		star_str += "★ " if i < stars else "☆ "
	mid_v.add_child(UITheme.make_heading("Duet Complete!  %s" % star_str.strip_edges(), 20, UITheme.GREEN_SHADOW, HORIZONTAL_ALIGNMENT_CENTER))
	mid_v.add_child(UITheme.make_label(
		"P1 %s (%s): %d%%   |   P2 %s (%s): %d%%   |   +50 XP" % [
			str(MusicTheory.INSTRUMENTS[str(_p1["inst"])]["name"]),
			str(DuetCatalog.get_difficulty_info(str(_p1["diff"]))["label"]),
			int(round(p1_acc * 100.0)),
			str(MusicTheory.INSTRUMENTS[str(_p2["inst"])]["name"]),
			str(DuetCatalog.get_difficulty_info(str(_p2["diff"]))["label"]),
			int(round(p2_acc * 100.0)),
		],
		13, UITheme.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER
	))

	var m2 := MascotWidget.new()
	m2.custom_minimum_size = Vector2(68, 68)
	m2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m2.set_character("bramble")
	m2.set_mood("excited")
	row.add_child(m2)

	var again_btn := Button.new()
	again_btn.text = "PLAY DUET AGAIN"
	again_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(again_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 14)
	again_btn.pressed.connect(start_duet)
	row.add_child(again_btn)

	_result_card.visible = true
