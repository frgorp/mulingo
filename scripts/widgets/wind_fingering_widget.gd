class_name WindFingeringWidget
extends Control

# Custom-drawn interactive Concert Silver Flute & Chinese Bamboo Dizi (笛子) Fingering Diagram!
# - Concert Flute: Silver body + lip plate + Thumb, L1-L3, R1-R3, Eb pinky keys + register breath tip.
# - Bamboo Dizi: Golden bamboo tube with node rings, crimson silk tassel, blow hole,
#   shimmering dimo membrane hole, 6 traditional finger holes (closed / half / open) & Jianpu degree!
#
# Modes:
# - interactive_mode = false (default): Fingering diagram — tap anywhere to hear the target note.
# - interactive_mode = true (Sight-Reading / Practice): Click individual Dizi holes (1-6) or
#   Flute keys (T, L1-L3, R1-R3, Eb) to build your fingering, then tap the Blow hole / Lip plate
#   (or call blow_and_check()) to synthesize & grade your fingering!

signal note_played(midi: int)
signal fingering_changed()
signal fingering_submitted(matched: bool, detail: Dictionary)

@export var instrument_id: String = MusicTheory.INSTRUMENT_FLUTE # "flute" or "dizi"
@export var interactive_mode: bool = false
var target_midi: int = 74 # D5 default
var show_fingering: bool = true # Set false in Sight-Reading mode to hide fingering spoiler!

# Interactive learner state (Dizi)
var user_holes: Array[int] = [0, 0, 0, 0, 0, 0] # 0=open, 1=half, 2=closed
var user_overblow: bool = false

# Interactive learner state (Flute)
var user_thumb: bool = false
var user_left: Array[bool] = [false, false, false]
var user_right: Array[bool] = [false, false, false]
var user_pinky: bool = false

var _play_flash: float = 0.0
var _hole_hit_centers: Array[Vector2] = []
var _hole_hit_radius: float = 16.0
var _blow_hit_center: Vector2 = Vector2.ZERO
var _flute_key_hits: Array[Dictionary] = [] # [{pos: Vector2, r: float, kind: String, idx: int}]


func _ready() -> void:
	custom_minimum_size = Vector2(360, 156)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_instrument(inst_id: String) -> void:
	instrument_id = MusicTheory.INSTRUMENT_DIZI if inst_id == MusicTheory.INSTRUMENT_DIZI else MusicTheory.INSTRUMENT_FLUTE
	queue_redraw()


func set_target_note(midi: int, reset_user: bool = false) -> void:
	target_midi = midi
	if reset_user:
		clear_user_fingering()
	else:
		queue_redraw()


func clear_user_fingering() -> void:
	user_holes = [0, 0, 0, 0, 0, 0]
	user_overblow = false
	user_thumb = false
	user_left = [false, false, false]
	user_right = [false, false, false]
	user_pinky = false
	fingering_changed.emit()
	queue_redraw()


func set_user_overblow(overblow: bool) -> void:
	user_overblow = overblow
	fingering_changed.emit()
	queue_redraw()


func toggle_dizi_hole(idx: int, allow_half: bool = false) -> void:
	if idx < 0 or idx >= 6:
		return
	var cur: int = user_holes[idx]
	if allow_half:
		# Right-click cycle: Open (0) -> Half (1) -> Closed (2) -> Open (0)
		user_holes[idx] = 1 if cur == 0 else (2 if cur == 1 else 0)
	else:
		# Primary left-click / tap toggle: Open (0) <-> Closed (2)
		user_holes[idx] = 2 if cur == 0 else 0
	AudioEngine.play_sfx_tap()
	fingering_changed.emit()
	queue_redraw()


func toggle_flute_key(kind: String, idx: int = 0) -> void:
	match kind:
		"thumb":
			user_thumb = not user_thumb
		"left":
			if idx >= 0 and idx < 3:
				user_left[idx] = not user_left[idx]
		"right":
			if idx >= 0 and idx < 3:
				user_right[idx] = not user_right[idx]
		"pinky":
			user_pinky = not user_pinky
	AudioEngine.play_sfx_tap()
	fingering_changed.emit()
	queue_redraw()


func evaluate_user_fingering() -> Dictionary:
	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		var target_info: Dictionary = MusicTheory.dizi_fingering(target_midi)
		var target_holes: Array = target_info["holes"]
		var target_overblow: bool = bool(target_info["overblow"])
		var holes_match := true
		for i in range(6):
			if int(user_holes[i]) != int(target_holes[i]):
				holes_match = false
				break
		var register_match := (user_overblow == target_overblow)
		var matched := holes_match and register_match
		return {
			"matched": matched,
			"holes_match": holes_match,
			"register_match": register_match,
			"target_overblow": target_overblow,
			"user_midi": _estimate_user_midi(),
			"hint_label": _format_dizi_holes(target_holes, target_overblow),
		}

	var f_info: Dictionary = MusicTheory.flute_fingering(target_midi)
	var t_left: Array = f_info["left"]
	var t_right: Array = f_info["right"]
	var core_match := (
		user_thumb == bool(f_info["thumb"])
		and user_left[0] == bool(t_left[0])
		and user_left[1] == bool(t_left[1])
		and user_left[2] == bool(t_left[2])
		and user_right[0] == bool(t_right[0])
		and user_right[1] == bool(t_right[1])
		and user_right[2] == bool(t_right[2])
	)
	var pinky_match := (user_pinky == bool(f_info["pinky"]))
	var matched_f := core_match and pinky_match
	return {
		"matched": matched_f,
		"core_match": core_match,
		"pinky_match": pinky_match,
		"user_midi": _estimate_user_midi(),
		"hint_label": _format_flute_keys(f_info),
	}


func matches_target_fingering() -> bool:
	return bool(evaluate_user_fingering().get("matched", false))


func blow_and_check() -> Dictionary:
	_play_flash = 1.0
	var eval: Dictionary = evaluate_user_fingering()
	var matched: bool = bool(eval.get("matched", false))
	var play_m: int = target_midi if matched else int(eval.get("user_midi", target_midi))
	AudioEngine.play_note(play_m, 0.85, instrument_id, 0.85)
	if matched:
		note_played.emit(target_midi)
	fingering_submitted.emit(matched, eval)
	queue_redraw()
	return eval


func _estimate_user_midi() -> int:
	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		var base_start: int = 81 if user_overblow else 69
		for offset in range(12):
			var cand: int = base_start + offset
			var info: Dictionary = MusicTheory.dizi_fingering(cand)
			var th: Array = info["holes"]
			var ok := true
			for i in range(6):
				if int(th[i]) != int(user_holes[i]):
					ok = false
					break
			if ok:
				return cand
		return base_start + 5
	# Flute: match any note in C4..C6 matching user's pressed keys
	for cand in range(60, 85):
		var fi: Dictionary = MusicTheory.flute_fingering(cand)
		var tl: Array = fi["left"]
		var tr: Array = fi["right"]
		if (
			user_thumb == bool(fi["thumb"])
			and user_left[0] == bool(tl[0]) and user_left[1] == bool(tl[1]) and user_left[2] == bool(tl[2])
			and user_right[0] == bool(tr[0]) and user_right[1] == bool(tr[1]) and user_right[2] == bool(tr[2])
			and user_pinky == bool(fi["pinky"])
		):
			return cand
	return 71


static func _format_dizi_holes(holes: Array, overblow: bool) -> String:
	var syms: PackedStringArray = PackedStringArray()
	for i in range(mini(6, holes.size())):
		var s: int = int(holes[i])
		syms.append("●" if s == 2 else ("◐" if s == 1 else "○"))
	var reg: String = "Overblow" if overblow else "Gentle"
	return "[%s] (%s)" % ["".join(syms), reg]


static func _format_flute_keys(f_info: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if bool(f_info.get("thumb", false)):
		parts.append("T")
	var tl: Array = f_info.get("left", [])
	for i in range(mini(3, tl.size())):
		if bool(tl[i]):
			parts.append("L%d" % (i + 1))
	var tr: Array = f_info.get("right", [])
	for i in range(mini(3, tr.size())):
		if bool(tr[i]):
			parts.append("R%d" % (i + 1))
	if bool(f_info.get("pinky", false)):
		parts.append("Eb")
	return " + ".join(parts) if not parts.is_empty() else "All Open"


func _process(delta: float) -> void:
	if _play_flash > 0.0:
		_play_flash = maxf(0.0, _play_flash - delta * 3.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return

	if interactive_mode:
		if instrument_id == MusicTheory.INSTRUMENT_DIZI:
			for i in range(mini(6, _hole_hit_centers.size())):
				if mb.position.distance_to(_hole_hit_centers[i]) <= _hole_hit_radius:
					toggle_dizi_hole(i, mb.button_index == MOUSE_BUTTON_RIGHT)
					return
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.position.distance_to(_blow_hit_center) <= 22.0:
				blow_and_check()
				return
			return
		else:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				for raw_hit in _flute_key_hits:
					var h: Dictionary = raw_hit
					var pos: Vector2 = h["pos"] as Vector2
					var hr: float = float(h["r"])
					if mb.position.distance_to(pos) <= hr:
						toggle_flute_key(str(h["kind"]), int(h["idx"]))
						return
				if mb.position.distance_to(_blow_hit_center) <= 24.0:
					blow_and_check()
					return
			return

	if mb.button_index == MOUSE_BUTTON_LEFT:
		_play_flash = 1.0
		AudioEngine.play_note(target_midi, 1.0, instrument_id, 0.9)
		note_played.emit(target_midi)
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color("#FFFDF7"), true)
	var border_col := UITheme.YELLOW if _play_flash > 0.1 else UITheme.BORDER_SOFT
	draw_rect(Rect2(Vector2.ZERO, size), border_col, false, 2.5 if _play_flash > 0.1 else 2.0)

	if instrument_id == MusicTheory.INSTRUMENT_DIZI:
		_draw_dizi(font)
	else:
		_draw_flute(font)


func _draw_dizi(font: Font) -> void:
	var info := MusicTheory.dizi_fingering(target_midi)
	var target_holes: Array = info["holes"]
	var target_overblow: bool = bool(info["overblow"])

	if font != null:
		var hdr: String
		if interactive_mode and not show_fingering:
			var reg_lbl := "Overblow (High)" if user_overblow else "Gentle Breath (Mid)"
			hdr = "Bamboo Dizi (Key of D)  —  Click Holes 1–6  |  Breath: %s" % reg_lbl
		elif show_fingering:
			hdr = "Chinese Bamboo Dizi (Key of D)  —  " + str(info["label"])
		else:
			hdr = "Chinese Bamboo Dizi (Key of D)  —  Sight-Reading Mode"
		draw_string(font, Vector2(14.0, 22.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 13, UITheme.TEXT_DARK)

	var pad_x := 36.0
	var tube_y := size.y * 0.52
	var tube_h := 30.0 if interactive_mode else 28.0
	var tube_w := maxf(240.0, size.x - pad_x * 2.0)
	var tube_rect := Rect2(pad_x, tube_y - tube_h * 0.5, tube_w, tube_h)

	# Crimson silk Chinese tassel hanging from left end!
	var tx := pad_x + 10.0
	draw_circle(Vector2(tx, tube_rect.end.y + 4.0), 4.5, UITheme.RED)
	for dx in [-4.0, -1.5, 1.5, 4.0]:
		draw_line(Vector2(tx, tube_rect.end.y + 6.0), Vector2(tx + float(dx), tube_rect.end.y + 28.0), UITheme.RED, 2.0)

	# Golden bamboo body + subtle highlight + bamboo joint rings
	draw_rect(tube_rect, Color("#D6A24C"), true)
	draw_rect(Rect2(tube_rect.position.x, tube_rect.position.y + 3.0, tube_rect.size.x, 6.0), Color("#EFC97D"), true)
	draw_rect(tube_rect, Color("#8A5D1E"), false, 2.2)

	# Decorative dark-red silk binding rings (traditional Dizi bands)
	for frac in [0.06, 0.25, 0.43, 0.89]:
		var rx: float = pad_x + tube_w * float(frac)
		draw_rect(Rect2(rx - 3.0, tube_rect.position.y - 1.5, 6.0, tube_h + 3.0), Color("#8E2C2C"), true)

	# Blow hole (Chui Kong) + Dimo membrane hole (Mo Kong)
	var blow_x := pad_x + tube_w * 0.14
	var dimo_x := pad_x + tube_w * 0.33
	_blow_hit_center = Vector2(blow_x, tube_y)
	draw_circle(_blow_hit_center, 9.0 if interactive_mode else 7.5, UITheme.RED if (interactive_mode and user_overblow) else Color("#3B250F"))
	draw_arc(_blow_hit_center, 9.0 if interactive_mode else 7.5, 0.0, TAU, 20, UITheme.YELLOW if interactive_mode else Color("#F8E5BC"), 2.0)
	# Shimmering white dimo rice-paper membrane!
	draw_circle(Vector2(dimo_x, tube_y), 7.0, Color("#FFF7E6"))
	draw_arc(Vector2(dimo_x, tube_y), 7.0, 0.0, TAU, 20, Color("#C28A3A"), 1.8)
	if font != null:
		draw_string(font, Vector2(blow_x - 16.0, tube_rect.position.y - 8.0), "Blow", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.GREEN_SHADOW if interactive_mode else UITheme.TEXT_MUTED)
		draw_string(font, Vector2(dimo_x - 18.0, tube_rect.position.y - 8.0), "Dimo", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.ORANGE_SHADOW)

	# 6 Traditional Finger Holes (Left hand 1-3, Right hand 4-6)
	_hole_hit_centers.clear()
	var start_h := pad_x + tube_w * 0.48
	var end_h := pad_x + tube_w * 0.85
	var hole_r := 11.0 if interactive_mode else 9.0
	_hole_hit_radius = maxf(16.0, minf(24.0, (end_h - start_h) / 10.5))
	for i in range(6):
		var hx := lerpf(start_h, end_h, float(i) / 5.0)
		var center := Vector2(hx, tube_y)
		_hole_hit_centers.append(center)
		var state: int = int(user_holes[i]) if interactive_mode else (int(target_holes[i]) if show_fingering else 0)
		if interactive_mode and show_fingering and int(target_holes[i]) > 0 and state == 0:
			# Soft gold guide halo only when show_fingering is enabled
			draw_arc(center, hole_r + 3.0, 0.0, TAU, 20, UITheme.YELLOW, 2.0)
		if state == 2:
			# Fully closed finger hole
			draw_circle(center, hole_r, Color("#3A2D28"))
			draw_arc(center, hole_r, 0.0, TAU, 20, Color("#FFFDF7"), 2.2)
		elif state == 1:
			# Half-hole (chromatic)
			draw_circle(center, hole_r, Color("#FFFDF7"))
			draw_rect(Rect2(hx - hole_r, tube_y - hole_r, hole_r, hole_r * 2.0), Color("#3A2D28"), true)
			draw_arc(center, hole_r, 0.0, TAU, 20, Color("#3A2D28"), 2.2)
		else:
			# Open hole
			draw_circle(center, hole_r, Color("#FFFDF7"))
			draw_arc(center, hole_r, 0.0, TAU, 20, Color("#6E4816"), 2.0)
		if font != null:
			draw_string(font, Vector2(hx - 4.0, tube_rect.end.y + 18.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT_DARK)

	if font != null:
		var foot: String
		if interactive_mode:
			foot = "Click Holes 1–6 to cover (●) / uncover (○)   |   Right-click = half-hole (◐)   |   Tap Blow or Check!"
		else:
			foot = "● = Closed   ◐ = Half-hole   ○ = Open   |   Tap Dizi to hear %s!" % MusicTheory.midi_to_full_name(target_midi)
			if target_overblow and show_fingering:
				foot = "★ OVERBLOW (Faster air for bright high octave!)   |   " + foot
		draw_string(font, Vector2(12.0, size.y - 10.0), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 12, UITheme.RED if (not interactive_mode and target_overblow and show_fingering) else UITheme.TEXT_MUTED)


func _draw_flute(font: Font) -> void:
	var info := MusicTheory.flute_fingering(target_midi)
	var left: Array = info["left"]
	var right: Array = info["right"]
	var thumb: bool = bool(info["thumb"])
	var pinky: bool = bool(info["pinky"])

	if font != null:
		var hdr: String
		if interactive_mode and not show_fingering:
			hdr = "Concert Silver Flute  —  Click Keys (T, L1–L3, R1–R3, Eb) & Tap Lip Plate or Blow!"
		elif show_fingering:
			hdr = "Concert Silver Flute  —  " + str(info["label"])
		else:
			hdr = "Concert Silver Flute  —  Sight-Reading Mode"
		draw_string(font, Vector2(14.0, 22.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 13, UITheme.TEXT_DARK)

	var pad_x := 36.0
	var tube_y := size.y * 0.50
	var tube_h := 26.0 if interactive_mode else 24.0
	var tube_w := maxf(240.0, size.x - pad_x * 2.0)
	var tube_rect := Rect2(pad_x, tube_y - tube_h * 0.5, tube_w, tube_h)

	# Sleek silver flute body + metallic shine
	draw_rect(tube_rect, Color("#C6D4E1"), true)
	draw_rect(Rect2(tube_rect.position.x, tube_rect.position.y + 3.0, tube_rect.size.x, 5.0), Color("#F0F6FC"), true)
	draw_rect(tube_rect, Color("#566C80"), false, 2.0)

	# Embouchure lip plate
	var lip_x := pad_x + tube_w * 0.14
	_blow_hit_center = Vector2(lip_x, tube_y)
	draw_rect(Rect2(lip_x - 16.0, tube_y - 10.0, 32.0, 20.0), Color("#DCE8F2"), true)
	draw_rect(Rect2(lip_x - 16.0, tube_y - 10.0, 32.0, 20.0), UITheme.GREEN if interactive_mode else Color("#566C80"), false, 2.0)
	draw_circle(_blow_hit_center, 5.5, Color("#2E3B4A"))

	_flute_key_hits.clear()
	var key_r := 11.5 if interactive_mode else 10.0
	var hit_pad := 7.0

	# Left thumb key (slightly above left hand)
	var thumb_pos := Vector2(pad_x + tube_w * 0.34, tube_y - 25.0)
	var thumb_down: bool = user_thumb if interactive_mode else (thumb if show_fingering else false)
	_draw_key_pad(thumb_pos, 9.5 if interactive_mode else 8.5, thumb_down, "T", font, true)
	_flute_key_hits.append({"pos": thumb_pos, "r": 16.5, "kind": "thumb", "idx": 0})

	# Left hand keys (1, 2, 3)
	for i in range(3):
		var kpos := Vector2(pad_x + tube_w * (0.37 + float(i) * 0.085), tube_y)
		var kdown: bool = user_left[i] if interactive_mode else (bool(left[i]) if show_fingering else false)
		_draw_key_pad(kpos, key_r, kdown, "L%d" % (i + 1), font, false)
		_flute_key_hits.append({"pos": kpos, "r": key_r + hit_pad, "kind": "left", "idx": i})

	# Right hand keys (1, 2, 3) + Eb pinky key
	for i in range(3):
		var kpos := Vector2(pad_x + tube_w * (0.64 + float(i) * 0.085), tube_y)
		var kdown: bool = user_right[i] if interactive_mode else (bool(right[i]) if show_fingering else false)
		_draw_key_pad(kpos, key_r, kdown, "R%d" % (i + 1), font, false)
		_flute_key_hits.append({"pos": kpos, "r": key_r + hit_pad, "kind": "right", "idx": i})

	var pk_pos := Vector2(pad_x + tube_w * 0.90, tube_y + 16.0)
	var pk_down: bool = user_pinky if interactive_mode else (pinky if show_fingering else false)
	_draw_key_pad(pk_pos, 9.5 if interactive_mode else 8.0, pk_down, "Eb", font, false)
	_flute_key_hits.append({"pos": pk_pos, "r": 16.5, "kind": "pinky", "idx": 0})

	if font != null:
		var foot := "Blue Key = Press Down   White Key = Open   |   Click keys & tap Lip Plate or Blow!" if interactive_mode else ("Blue Key = Press Down   White Key = Open   |   Tap Flute to hear %s!" % MusicTheory.midi_to_full_name(target_midi))
		draw_string(font, Vector2(12.0, size.y - 10.0), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 12, UITheme.TEXT_MUTED)


func _draw_key_pad(pos: Vector2, radius: float, pressed: bool, lbl: String, font: Font, label_above: bool) -> void:
	draw_circle(pos, radius, UITheme.BLUE if pressed else Color("#FFFFFF"))
	draw_arc(pos, radius, 0.0, TAU, 20, UITheme.BLUE_SHADOW if pressed else Color("#566C80"), 2.0)
	if font != null:
		var ly := pos.y - radius - 4.0 if label_above else pos.y + radius + 15.0
		draw_string(font, Vector2(pos.x - 8.0, ly), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.TEXT_DARK)
