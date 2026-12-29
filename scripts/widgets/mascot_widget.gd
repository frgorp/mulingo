class_name MascotWidget
extends Control

# Warm Studio Ghibli-inspired animated musical companion widget!
# Features 6 original hand-painted watercolor companions:
#   - "pip": Pip the Little Black Music Cat (red scarf + gold note charm)
#   - "bramble": Bramble the Woodland Melody Spirit (acorn beret + ribbon)
#   - "sootie": Sootie the Star-Dust Sprite (fluffy charcoal dust puff + star candies)
#   - "ember": Ember the Hearth Flame (cozy crackling fireplace music spirit)
#   - "mochi": Mochi the Rain-Leaf Guardian (mossy woodland guardian + ocarina)
#   - "koda": Koda the Forest Echo Spirit (porcelain echo spirit + chime bell)
# Tap/click the mascot anytime to cycle companions with a playful hop & chime!
# Also supports custom drop-in PNGs in user://custom_mascot/.
#
# True 0%-idle low-processor friendly: sleeps completely (_process disabled, 0 draws/sec)
# whenever idle/resting or hidden, and wakes smoothly (~30 fps) ONLY during taps,
# character swaps, celebrations ("excited"), singing ("singing"), or oops reactions!

const CHARACTER_ORDER := ["pip", "bramble", "sootie", "ember", "mochi", "koda"]
const ACTIVE_REDRAW_INTERVAL := 1.0 / 30.0
const SINGING_REDRAW_INTERVAL := 1.0 / 20.0

var character: String = "pip"
var mood: String = "idle"     # "idle", "happy", "excited", "thinking", "oops", "singing"
var accent_color: Color = UITheme.GREEN

var _t := 0.0
var _bounce := 0.0
var _wiggle := 0.0
var _redraw_accum := 0.0
var _textures: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Tap to swap between Pip, Bramble, Sootie, Ember, Mochi & Koda!"
	_load_sprites()
	_sync_processing()


func _needs_animation() -> bool:
	if not is_visible_in_tree():
		return false
	return _bounce > 0.001 or _wiggle > 0.001 or mood == "excited" or mood == "singing" or mood == "oops"


func _sync_processing() -> void:
	var active := _needs_animation()
	set_process(active)
	if not active:
		_t = 0.0
		_redraw_accum = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_sync_processing()
		if is_visible_in_tree():
			queue_redraw()
	elif what == NOTIFICATION_EXIT_TREE:
		set_process(false)


func _load_sprites() -> void:
	for ch in CHARACTER_ORDER:
		for m in ["idle", "happy", "excited", "singing", "thinking", "oops"]:
			var key := "%s_%s" % [ch, m]
			var custom_path := "user://custom_mascot/%s.png" % key
			if FileAccess.file_exists(custom_path):
				var cim := Image.load_from_file(ProjectSettings.globalize_path(custom_path))
				if cim != null and not cim.is_empty():
					_textures[key] = ImageTexture.create_from_image(cim)
					continue
			var res_path := "res://assets/mascot/%s.png" % key
			if ResourceLoader.exists(res_path):
				_textures[key] = load(res_path)


func set_character(char_id: String) -> void:
	character = char_id if CHARACTER_ORDER.has(char_id) else "pip"
	_bounce = 1.0
	_wiggle = 0.9
	_redraw_accum = 0.0
	_sync_processing()
	if is_visible_in_tree():
		queue_redraw()


func set_robot_mode(use_alt: bool) -> void:
	set_character("bramble" if use_alt else "pip")


func _get_active_texture() -> Texture2D:
	var primary := "%s_%s" % [character, mood]
	if _textures.has(primary):
		return _textures[primary]
	if mood == "happy" and _textures.has("%s_idle" % character):
		return _textures["%s_idle" % character]
	if mood == "oops" and _textures.has("%s_thinking" % character):
		return _textures["%s_thinking" % character]
	if _textures.has("%s_idle" % character):
		return _textures["%s_idle" % character]
	if _textures.has("pip_idle"):
		return _textures["pip_idle"]
	return null


func set_mood(new_mood: String) -> void:
	mood = new_mood
	_bounce = 1.0 if new_mood != "idle" else 0.0
	if new_mood == "excited":
		_wiggle = 1.3
	elif new_mood == "oops":
		_wiggle = 0.9
	elif new_mood == "idle":
		_wiggle = 0.0
	_redraw_accum = 0.0
	_sync_processing()
	if is_visible_in_tree():
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var idx := CHARACTER_ORDER.find(character)
		character = CHARACTER_ORDER[(idx + 1) % CHARACTER_ORDER.size()]
		_bounce = 1.0
		_wiggle = 1.1
		_redraw_accum = 0.0
		_sync_processing()
		match character:
			"bramble":
				AudioEngine.play_note(74, 0.14, "voice", 0.6)
				AudioEngine.play_note(81, 0.18, "voice", 0.55)
			"sootie":
				AudioEngine.play_note(76, 0.10, "marimba", 0.58)
				AudioEngine.play_note(83, 0.14, "marimba", 0.52)
			"ember":
				AudioEngine.play_note(69, 0.13, "trumpet", 0.45)
				AudioEngine.play_note(76, 0.16, "marimba", 0.52)
			"mochi":
				AudioEngine.play_note(72, 0.15, "flute", 0.55)
				AudioEngine.play_note(79, 0.20, "flute", 0.52)
			"koda":
				AudioEngine.play_note(79, 0.14, "dizi", 0.48)
				AudioEngine.play_note(86, 0.18, "marimba", 0.50)
			_:
				AudioEngine.play_note(72, 0.12, "marimba", 0.6)
				AudioEngine.play_note(79, 0.16, "marimba", 0.55)
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	_t += delta
	if _bounce > 0.0:
		_bounce = maxf(0.0, _bounce - delta * 2.8)
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 1.4)

	var is_energetic := _bounce > 0.001 or _wiggle > 0.001 or mood == "excited" or mood == "oops"
	if not is_energetic and mood != "singing":
		# Animation settled — redraw cleanly at rest and sleep completely (0% idle GPU!)
		_t = 0.0
		_redraw_accum = 0.0
		queue_redraw()
		set_process(false)
		return

	var interval := ACTIVE_REDRAW_INTERVAL if is_energetic else SINGING_REDRAW_INTERVAL
	_redraw_accum += delta
	if _redraw_accum >= interval:
		_redraw_accum = fmod(_redraw_accum, interval)
		queue_redraw()


func _draw() -> void:
	var tex := _get_active_texture()
	var s := minf(size.x, size.y)
	var cx := size.x * 0.5
	var cy := size.y * 0.52

	# Gentle storybook squash-and-stretch & cozy sway
	var spd := 9.5 if mood == "excited" else (5.0 if mood == "singing" else 3.0)
	var hop := absf(sin(_t * spd)) * (s * 0.065 if mood == "excited" else s * 0.020) + sin(_bounce * PI) * (s * 0.085)
	var rot := sin(_t * (8.5 if mood == "excited" else 3.0)) * (0.10 if (mood == "excited" or _wiggle > 0.05) else (0.05 if mood == "singing" else 0.022))
	if mood == "oops":
		rot = sin(_t * 18.0) * 0.08 * maxf(0.25, _wiggle)

	var stretch := 1.0 + sin(_bounce * PI) * 0.08 + (sin(_t * spd * 2.0) * 0.025 if mood == "excited" else 0.0)
	var squash := 1.0 / stretch

	var sh_k := clampf(1.0 - hop / maxf(1.0, s * 0.3), 0.68, 1.0)
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * float(i) / 18.0
		pts.append(Vector2(cx + cos(a) * s * 0.28 * sh_k, size.y * 0.92 + sin(a) * s * 0.052 * sh_k))
	draw_colored_polygon(pts, Color(0.24, 0.18, 0.14, 0.13))

	if tex != null:
		var draw_side := s * 0.94
		var pivot := Vector2(cx, cy - hop)
		draw_set_transform(pivot, rot, Vector2(squash, stretch))
		draw_texture_rect(tex, Rect2(-draw_side * 0.5, -draw_side * 0.5, draw_side, draw_side), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2(cx, cy - hop), s * 0.34, accent_color)
