class_name CelebrationParticles
extends Control

# Lightweight procedural confetti & star burst overlay for joyful learner feedback.

var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

const COLORS := [
	Color("#C84B4B"), # Kiki Crimson
	Color("#E3A845"), # Honey Gold
	Color("#5A9367"), # Meadow Sage
	Color("#4E89AE"), # Koriko Sky
	Color("#D97E4A"), # Terracotta
	Color("#B85D7A"), # Dusty Rose
]


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func burst(origin: Vector2 = Vector2(-1, -1), count: int = 38) -> void:
	var pos := origin
	if pos.x < 0.0:
		pos = size * Vector2(0.5, 0.35)
	for _i in range(count):
		var angle := _rng.randf_range(0.0, TAU)
		var speed := _rng.randf_range(120.0, 390.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed - 150.0),
			"size": _rng.randf_range(5.0, 11.0),
			"col": COLORS[_rng.randi() % COLORS.size()],
			"life": _rng.randf_range(0.8, 1.6),
			"max_life": 1.6,
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-8.0, 8.0),
		})
	queue_redraw()


func _process(delta: float) -> void:
	if _particles.is_empty():
		return
	var i := _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			vel.y += 480.0 * delta
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector2) + vel * delta
			p["rot"] = float(p["rot"]) + float(p["vrot"]) * delta
		i -= 1
	queue_redraw()


func _draw() -> void:
	for p in _particles:
		var alpha := clampf(float(p["life"]) / 0.5, 0.0, 1.0)
		var col: Color = p["col"]
		col.a = alpha
		var pos: Vector2 = p["pos"]
		var sz: float = float(p["size"])
		draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.35), Vector2(sz, sz * 0.7)), col, true)
