class_name MascotWidget
extends Control

# Cute procedurally drawn musical owl mascot ("Melo") with lively expressions & bounce animations!

var mood: String = "idle" # "idle", "happy", "excited", "thinking", "oops", "singing"
var accent_color: Color = UITheme.GREEN
var _t := 0.0
var _bounce := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)


func set_mood(new_mood: String) -> void:
	mood = new_mood
	_bounce = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _bounce > 0.0:
		_bounce = maxf(0.0, _bounce - delta * 3.2)
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var cx := size.x * 0.5
	var bob := sin(_t * 3.5) * 3.0 - sin(_bounce * PI) * 10.0
	var cy := size.y * 0.54 + bob
	var r := minf(size.x, size.y) * 0.36

	# Soft floor shadow
	draw_ellipse_approx(Vector2(cx, size.y * 0.90), r * 0.72, r * 0.16, Color(0, 0, 0, 0.10))

	# Musical-note feather tuft on top of head
	var tuft_base := Vector2(cx + r * 0.08, cy - r * 0.92)
	var tuft_top := tuft_base + Vector2(6.0, -r * 0.45)
	draw_line(tuft_base, tuft_top, accent_color.darkened(0.2), 4.0)
	draw_line(tuft_top, tuft_top + Vector2(12.0, -4.0), accent_color.darkened(0.2), 4.0)
	draw_circle(tuft_base + Vector2(-4.0, 2.0), r * 0.14, UITheme.YELLOW)

	# Wings (flap when excited or singing!)
	var flap := 0.0
	if mood == "excited" or mood == "happy":
		flap = sin(_t * 14.0) * 10.0
	elif mood == "singing":
		flap = sin(_t * 7.0) * 6.0
	draw_circle(Vector2(cx - r * 0.92, cy + r * 0.08 - flap), r * 0.34, accent_color.darkened(0.12))
	draw_circle(Vector2(cx + r * 0.92, cy + r * 0.08 - flap), r * 0.34, accent_color.darkened(0.12))

	# Main round body
	draw_circle(Vector2(cx, cy), r, accent_color)
	# Soft cream tummy
	draw_circle(Vector2(cx, cy + r * 0.28), r * 0.62, Color("#FFF7E6"))

	# Cute little feet
	draw_circle(Vector2(cx - r * 0.32, cy + r * 0.95), r * 0.16, UITheme.ORANGE)
	draw_circle(Vector2(cx + r * 0.32, cy + r * 0.95), r * 0.16, UITheme.ORANGE)

	# Big expressive eyes
	var eye_y := cy - r * 0.18
	var eye_dx := r * 0.34
	var eye_r := r * 0.28
	draw_circle(Vector2(cx - eye_dx, eye_y), eye_r, Color.WHITE)
	draw_circle(Vector2(cx + eye_dx, eye_y), eye_r, Color.WHITE)

	var blink := fmod(_t, 4.2) > 4.05 and mood == "idle"
	if blink or mood == "happy" or mood == "excited":
		# Happy curved arcs for eyes
		draw_arc(Vector2(cx - eye_dx, eye_y + 2.0), eye_r * 0.55, PI * 1.1, PI * 1.9, 12, UITheme.TEXT_DARK, 3.0)
		draw_arc(Vector2(cx + eye_dx, eye_y + 2.0), eye_r * 0.55, PI * 1.1, PI * 1.9, 12, UITheme.TEXT_DARK, 3.0)
	else:
		var look_x := 2.0 if mood == "thinking" else 0.0
		var pupil_r := eye_r * 0.48
		draw_circle(Vector2(cx - eye_dx + look_x, eye_y), pupil_r, UITheme.TEXT_DARK)
		draw_circle(Vector2(cx + eye_dx + look_x, eye_y), pupil_r, UITheme.TEXT_DARK)
		draw_circle(Vector2(cx - eye_dx + look_x - 2.0, eye_y - 2.0), pupil_r * 0.35, Color.WHITE)
		draw_circle(Vector2(cx + eye_dx + look_x - 2.0, eye_y - 2.0), pupil_r * 0.35, Color.WHITE)

	# Beak / Mouth
	var beak_y := cy + r * 0.06
	if mood == "singing":
		draw_circle(Vector2(cx, beak_y + 3.0), r * 0.16, UITheme.ORANGE)
		draw_circle(Vector2(cx, beak_y + 4.0), r * 0.09, Color("#7A2E1D"))
	elif mood == "oops":
		var pts := PackedVector2Array([
			Vector2(cx - r * 0.14, beak_y),
			Vector2(cx + r * 0.14, beak_y),
			Vector2(cx, beak_y + r * 0.18),
		])
		draw_colored_polygon(pts, UITheme.ORANGE)
		# Little sweat drop
		draw_circle(Vector2(cx + r * 0.72, cy - r * 0.45), r * 0.11, UITheme.BLUE)
	else:
		var pts := PackedVector2Array([
			Vector2(cx - r * 0.15, beak_y - 2.0),
			Vector2(cx + r * 0.15, beak_y - 2.0),
			Vector2(cx, beak_y + r * 0.22),
		])
		draw_colored_polygon(pts, UITheme.ORANGE)

	# Rosy cheeks when happy/excited/singing
	if mood in ["happy", "excited", "singing"]:
		draw_circle(Vector2(cx - r * 0.56, cy + r * 0.08), r * 0.13, Color(1.0, 0.45, 0.55, 0.45))
		draw_circle(Vector2(cx + r * 0.56, cy + r * 0.08), r * 0.13, Color(1.0, 0.45, 0.55, 0.45))


func draw_ellipse_approx(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * float(i) / 18.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
