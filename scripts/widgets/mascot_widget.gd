class_name MascotWidget
extends Control

# Animated illustrated cartoon mascot widget supporting BOTH Dog-Suit Mode and Shiny Robot-Suit Mode!
# - Loads bundled sprites from res://assets/mascot/<mood>.png and res://assets/mascot/robot_<mood>.png
# - Also supports drop-in user custom sprites in user://custom_mascot/
# - Click/tap the mascot anytime to toggle between Dog-Suit and Shiny Robot-Suit with a bounce & squeak!

var mood: String = "idle" # "idle", "happy", "excited", "thinking", "oops", "singing"
var robot_mode: bool = false
var accent_color: Color = Color("#7BE82E")

var _t := 0.0
var _bounce := 0.0
var _wiggle := 0.0
var _textures: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Tap me to toggle Dog-Suit / Robot-Suit!"
	_load_sprites()


func _load_sprites() -> void:
	var keys := [
		"idle", "happy", "excited", "singing", "thinking", "oops",
		"robot_idle", "robot_happy", "robot_excited", "robot_singing", "robot_thinking", "robot_oops",
	]
	for k in keys:
		var custom_path := "user://custom_mascot/%s.png" % k
		if FileAccess.file_exists(custom_path):
			var cim := Image.load_from_file(ProjectSettings.globalize_path(custom_path))
			if cim != null and not cim.is_empty():
				_textures[k] = ImageTexture.create_from_image(cim)
				continue
		var res_path := "res://assets/mascot/%s.png" % k
		if ResourceLoader.exists(res_path):
			_textures[k] = load(res_path)


func set_robot_mode(enabled: bool) -> void:
	robot_mode = enabled
	_bounce = 1.0
	_wiggle = 1.0
	queue_redraw()


func _get_active_texture() -> Texture2D:
	var prefix := "robot_" if robot_mode else ""
	var primary := prefix + mood
	if _textures.has(primary):
		return _textures[primary]
	if mood == "happy" and _textures.has(prefix + "idle"):
		return _textures[prefix + "idle"]
	if mood == "oops" and _textures.has(prefix + "thinking"):
		return _textures[prefix + "thinking"]
	if _textures.has(prefix + "idle"):
		return _textures[prefix + "idle"]
	if _textures.has(mood):
		return _textures[mood]
	if _textures.has("idle"):
		return _textures["idle"]
	return null


func set_mood(new_mood: String) -> void:
	mood = new_mood
	_bounce = 1.0
	if new_mood == "excited":
		_wiggle = 1.4
	elif new_mood == "oops":
		_wiggle = 1.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		robot_mode = not robot_mode
		_bounce = 1.0
		_wiggle = 1.2
		if robot_mode:
			AudioEngine.play_note(79, 0.10, "marimba", 0.65)
			AudioEngine.play_note(88, 0.14, "marimba", 0.6)
		else:
			AudioEngine.play_note(76, 0.10, "marimba", 0.65)
			AudioEngine.play_note(84, 0.14, "marimba", 0.55)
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

	var spd := 12.0 if mood == "excited" else (6.0 if mood == "singing" else 3.4)
	var hop := absf(sin(_t * spd)) * (s * 0.08 if mood == "excited" else s * 0.025) + sin(_bounce * PI) * (s * 0.10)
	var rot := sin(_t * (11.0 if mood == "excited" else 3.5)) * (0.14 if (mood == "excited" or _wiggle > 0.05) else (0.07 if mood == "singing" else 0.03))
	if mood == "oops":
		rot = sin(_t * 24.0) * 0.10 * maxf(0.25, _wiggle)

	var stretch := 1.0 + sin(_bounce * PI) * 0.10 + (sin(_t * spd * 2.0) * 0.035 if mood == "excited" else 0.0)
	var squash := 1.0 / stretch

	var sh_k := clampf(1.0 - hop / maxf(1.0, s * 0.3), 0.65, 1.0)
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * float(i) / 18.0
		pts.append(Vector2(cx + cos(a) * s * 0.28 * sh_k, size.y * 0.92 + sin(a) * s * 0.055 * sh_k))
	draw_colored_polygon(pts, Color(0.1, 0.14, 0.22, 0.13))

	if tex != null:
		var draw_side := s * 0.94
		var pivot := Vector2(cx, cy - hop)
		draw_set_transform(pivot, rot, Vector2(squash, stretch))
		draw_texture_rect(tex, Rect2(-draw_side * 0.5, -draw_side * 0.5, draw_side, draw_side), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2(cx, cy - hop), s * 0.34, accent_color)
