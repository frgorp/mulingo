class_name WindFingeringWidget
extends Control

# Custom-drawn interactive Concert Silver Flute & Chinese Bamboo Dizi (笛子) Fingering Diagram!
# - Concert Flute: Silver body + lip plate + Thumb, L1-L3, R1-R3, Eb pinky keys + register breath tip.
# - Bamboo Dizi: Golden bamboo tube with node rings, crimson silk tassel, blow hole,
#   shimmering dimo membrane hole, 6 traditional finger holes (closed / half / open) & Jianpu degree!
# Tap/click the instrument to hear the exact target note synthesized cleanly!

signal note_played(midi: int)

@export var instrument_id: String = MusicTheory.INSTRUMENT_FLUTE # "flute" or "dizi"
var target_midi: int = 74 # D5 default
var show_fingering: bool = true # Set false in Sight-Reading mode to hide fingering guide!

var _play_flash: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(360, 152)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_instrument(inst_id: String) -> void:
	instrument_id = MusicTheory.INSTRUMENT_DIZI if inst_id == MusicTheory.INSTRUMENT_DIZI else MusicTheory.INSTRUMENT_FLUTE
	queue_redraw()


func set_target_note(midi: int) -> void:
	target_midi = midi
	queue_redraw()


func _process(delta: float) -> void:
	if _play_flash > 0.0:
		_play_flash = maxf(0.0, _play_flash - delta * 3.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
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
	var holes: Array = info["holes"]
	var overblow: bool = bool(info["overblow"])

	if font != null:
		var hdr := "Chinese Bamboo Dizi (Key of D)  —  " + (str(info["label"]) if show_fingering else "Sight-Reading Mode")
		draw_string(font, Vector2(14.0, 22.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 14, UITheme.TEXT_DARK)

	var pad_x := 36.0
	var tube_y := size.y * 0.52
	var tube_h := 28.0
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
	for frac in [0.06, 0.25, 0.44, 0.88]:
		var rx: float = pad_x + tube_w * float(frac)
		draw_rect(Rect2(rx - 3.0, tube_rect.position.y - 1.5, 6.0, tube_h + 3.0), Color("#8E2C2C"), true)

	# Blow hole (Chui Kong) + Dimo membrane hole (Mo Kong)
	var blow_x := pad_x + tube_w * 0.14
	var dimo_x := pad_x + tube_w * 0.33
	draw_circle(Vector2(blow_x, tube_y), 7.5, Color("#3B250F"))
	draw_arc(Vector2(blow_x, tube_y), 7.5, 0.0, TAU, 20, Color("#F8E5BC"), 1.6)
	# Shimmering white dimo rice-paper membrane!
	draw_circle(Vector2(dimo_x, tube_y), 7.0, Color("#FFF7E6"))
	draw_arc(Vector2(dimo_x, tube_y), 7.0, 0.0, TAU, 20, Color("#C28A3A"), 1.8)
	if font != null:
		draw_string(font, Vector2(blow_x - 16.0, tube_rect.position.y - 8.0), "Blow", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.TEXT_MUTED)
		draw_string(font, Vector2(dimo_x - 18.0, tube_rect.position.y - 8.0), "Dimo", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.ORANGE_SHADOW)

	# 6 Traditional Finger Holes (Left hand 1-3, Right hand 4-6)
	var start_h := pad_x + tube_w * 0.49
	var end_h := pad_x + tube_w * 0.84
	for i in range(6):
		var hx := lerpf(start_h, end_h, float(i) / 5.0)
		var state: int = int(holes[i]) if show_fingering else 0
		var r := 9.0
		if state == 2:
			# Fully closed finger hole
			draw_circle(Vector2(hx, tube_y), r, Color("#3A2D28"))
			draw_arc(Vector2(hx, tube_y), r, 0.0, TAU, 20, Color("#FFFDF7"), 2.0)
		elif state == 1:
			# Half-hole (chromatic)
			draw_circle(Vector2(hx, tube_y), r, Color("#FFFDF7"))
			draw_rect(Rect2(hx - r, tube_y - r, r, r * 2.0), Color("#3A2D28"), true)
			draw_arc(Vector2(hx, tube_y), r, 0.0, TAU, 20, Color("#3A2D28"), 2.0)
		else:
			# Open hole
			draw_circle(Vector2(hx, tube_y), r, Color("#FFFDF7"))
			draw_arc(Vector2(hx, tube_y), r, 0.0, TAU, 20, Color("#6E4816"), 2.0)
		if font != null:
			draw_string(font, Vector2(hx - 4.0, tube_rect.end.y + 18.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT_DARK)

	if font != null:
		var foot := "● = Closed   ◐ = Half-hole   ○ = Open   |   Tap Dizi to hear %s!" % MusicTheory.midi_to_full_name(target_midi)
		if overblow and show_fingering:
			foot = "★ OVERBLOW (Faster air for bright high octave!)   |   " + foot
		draw_string(font, Vector2(12.0, size.y - 10.0), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 12, UITheme.RED if (overblow and show_fingering) else UITheme.TEXT_MUTED)


func _draw_flute(font: Font) -> void:
	var info := MusicTheory.flute_fingering(target_midi)
	var left: Array = info["left"]
	var right: Array = info["right"]
	var thumb: bool = bool(info["thumb"])
	var pinky: bool = bool(info["pinky"])

	if font != null:
		var hdr := "Concert Silver Flute  —  " + (str(info["label"]) if show_fingering else "Sight-Reading Mode")
		draw_string(font, Vector2(14.0, 22.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, 14, UITheme.TEXT_DARK)

	var pad_x := 36.0
	var tube_y := size.y * 0.50
	var tube_h := 24.0
	var tube_w := maxf(240.0, size.x - pad_x * 2.0)
	var tube_rect := Rect2(pad_x, tube_y - tube_h * 0.5, tube_w, tube_h)

	# Sleek silver flute body + metallic shine
	draw_rect(tube_rect, Color("#C6D4E1"), true)
	draw_rect(Rect2(tube_rect.position.x, tube_rect.position.y + 3.0, tube_rect.size.x, 5.0), Color("#F0F6FC"), true)
	draw_rect(tube_rect, Color("#566C80"), false, 2.0)

	# Embouchure lip plate
	var lip_x := pad_x + tube_w * 0.14
	draw_rect(Rect2(lip_x - 14.0, tube_y - 9.0, 28.0, 18.0), Color("#DCE8F2"), true)
	draw_rect(Rect2(lip_x - 14.0, tube_y - 9.0, 28.0, 18.0), Color("#566C80"), false, 1.8)
	draw_circle(Vector2(lip_x, tube_y), 5.0, Color("#2E3B4A"))

	# Left thumb key (slightly above left hand)
	var thumb_x := pad_x + tube_w * 0.34
	var thumb_y := tube_y - 24.0
	_draw_key_pad(Vector2(thumb_x, thumb_y), 8.5, thumb if show_fingering else false, "T", font, true)

	# Left hand keys (1, 2, 3)
	for i in range(3):
		var kx := pad_x + tube_w * (0.37 + float(i) * 0.085)
		_draw_key_pad(Vector2(kx, tube_y), 10.0, bool(left[i]) if show_fingering else false, "L%d" % (i + 1), font, false)

	# Right hand keys (1, 2, 3) + Eb pinky key
	for i in range(3):
		var kx := pad_x + tube_w * (0.64 + float(i) * 0.085)
		_draw_key_pad(Vector2(kx, tube_y), 10.0, bool(right[i]) if show_fingering else false, "R%d" % (i + 1), font, false)

	var pk_x := pad_x + tube_w * 0.90
	_draw_key_pad(Vector2(pk_x, tube_y + 16.0), 8.0, pinky if show_fingering else false, "Eb", font, false)

	if font != null:
		var foot := "Blue Key = Press Down   White Key = Open   |   Tap Flute to hear %s!" % MusicTheory.midi_to_full_name(target_midi)
		draw_string(font, Vector2(12.0, size.y - 10.0), foot, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 12, UITheme.TEXT_MUTED)


func _draw_key_pad(pos: Vector2, radius: float, pressed: bool, lbl: String, font: Font, label_above: bool) -> void:
	draw_circle(pos, radius, UITheme.BLUE if pressed else Color("#FFFFFF"))
	draw_arc(pos, radius, 0.0, TAU, 20, UITheme.BLUE_SHADOW if pressed else Color("#566C80"), 2.0)
	if font != null:
		var ly := pos.y - radius - 4.0 if label_above else pos.y + radius + 15.0
		draw_string(font, Vector2(pos.x - 8.0, ly), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.TEXT_DARK)
