class_name MascotWidget
extends Control

# Warm Studio Ghibli-inspired animated musical companion widget!
# Features two original hand-painted companions:
#   - "pip": Pip the Little Black Music Cat (red scarf + gold note charm)
#   - "bramble": Bramble the Woodland Melody Spirit (acorn beret + ocarina)
# Tap/click the mascot anytime to swap companions with a playful hop & chime!
# Also supports custom drop-in PNGs in user://custom_mascot/.

var character: String = "pip" # "pip" or "bramble"
var mood: String = "idle"     # "idle", "happy", "excited", "thinking", "oops", "singing"
var accent_color: Color = UITheme.GREEN

var _t := 0.0
var _bounce := 0.0
var _wiggle := 0.0
var _textures: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Tap to swap between Pip & Bramble!"
	_load_sprites()


func _load_sprites() -> void:
	for ch in ["pip", "bramble"]:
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
	character = "bramble" if char_id == "bramble" else "pip"
	_bounce = 1.0
	_wiggle = 0.9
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
	_bounce = 1.0
	if new_mood == "excited":
		_wiggle = 1.3
	elif new_mood == "oops":
		_wiggle = 0.9
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		character = "bramble" if character == "pip" else "pip"
		_bounce = 1.0
		_wiggle = 1.1
		if character == "bramble":
			AudioEngine.play_note(74, 0.14, "voice", 0.6)
			AudioEngine.play_note(81, 0.18, "voice", 0.55)
		else:
			AudioEngine.play_note(72, 0.12, "marimba", 0.6)
			AudioEngine.play_note(79, 0.16, "marimba", 0.55)
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _bounce > 0.0:
		_bounce = maxf(0.0, _bounce - delta * 2.8)
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 1.4)
	if is_visible_in_tree():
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
