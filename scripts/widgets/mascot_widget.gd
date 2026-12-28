class_name MascotWidget
extends Control

# Goofy, hyperactive green dog-suit robot mascot with chaotic cartoon animations!
# Features:
#  - Lime-green stitched dog hoodie with giant floppy bouncing ears & black belly zipper
#  - Expressive moods: idle (derpy tongue-out), thinking (mismatched googly eyes + chin scratch),
#    singing (huge opera mouth + floating notes + sway), happy (arms up + big grin),
#    excited (full chaos hop + flailing arms + glowing cyan robot eyes + orbiting stars!),
#    oops (shocked jaw-drop + dizzy spiral eyes + flailing panic arms!)
#  - Click/tap the mascot anytime for a goofy wiggle & squeak!

var mood: String = "idle" # "idle", "happy", "excited", "thinking", "oops", "singing"
var accent_color: Color = Color("#6CE620") # Classic bright cartoon lime-green dog suit
var _t := 0.0
var _bounce := 0.0
var _wiggle := 0.0
var _robot_flash := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_mood(new_mood: String) -> void:
	mood = new_mood
	_bounce = 1.0
	if new_mood == "excited":
		_wiggle = 1.4
		_robot_flash = 0.8
	elif new_mood == "oops":
		_wiggle = 1.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_bounce = 1.0
		_wiggle = 1.2
		_robot_flash = 0.45
		AudioEngine.play_note(76, 0.14, "marimba", 0.65)
		AudioEngine.play_note(84, 0.16, "marimba", 0.55)
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _bounce > 0.0:
		_bounce = maxf(0.0, _bounce - delta * 3.0)
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 1.4)
	if _robot_flash > 0.0:
		_robot_flash = maxf(0.0, _robot_flash - delta * 1.6)
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var cx := size.x * 0.5
	var speed := 14.0 if mood == "excited" else (7.0 if mood == "singing" else 4.2)
	var hop := absf(sin(_t * speed)) * (7.0 if mood == "excited" else 2.2) + sin(_bounce * PI) * 10.0
	var tilt := sin(_t * (12.0 if mood == "excited" else 4.0)) * (0.16 if (mood == "excited" or _wiggle > 0.0) else 0.05)
	var cy := size.y * 0.54 - hop

	var suit_col := accent_color
	var suit_dark := suit_col.darkened(0.24)
	var belly_col := Color("#C9F9B4")
	var ink := Color("#1E242B")
	var cyan_glow := Color("#2CF6FF")

	# Floor shadow shrinks when hopping
	var sh_scale := clampf(1.0 - hop * 0.03, 0.65, 1.0)
	_draw_ellipse(Vector2(cx, size.y * 0.91), s * 0.25 * sh_scale, s * 0.055 * sh_scale, Color(0, 0, 0, 0.13))

	# Wagging stubby dog tail behind body
	var tail_wag := sin(_t * (22.0 if mood in ["happy", "excited"] else 9.0)) * 7.0
	var tail_base := Vector2(cx + s * 0.16, cy + s * 0.22)
	var tail_tip := tail_base + Vector2(s * 0.15, -s * 0.07 + tail_wag)
	draw_line(tail_base, tail_tip, ink, 7.0)
	draw_line(tail_base, tail_tip, suit_col, 4.0)

	# --- BODY (chunky cute dog hoodie torso) ---
	var body_top := cy + s * 0.07
	var body_w := s * 0.34
	var body_h := s * 0.27
	var body_rect := Rect2(cx - body_w * 0.5, body_top, body_w, body_h)
	_draw_rounded_box(body_rect, 8.0, suit_col, ink, 2.5)

	# Pale mint belly patch + BLACK ZIPPER down the front!
	var belly_rect := Rect2(cx - body_w * 0.31, body_top + 4.0, body_w * 0.62, body_h - 8.0)
	_draw_rounded_box(belly_rect, 5.0, belly_col, Color.TRANSPARENT, 0.0)
	draw_line(Vector2(cx, body_top + 2.0), Vector2(cx, body_rect.end.y - 3.0), ink, 2.2)
	# Zipper teeth dashes & silver pull tab
	for z in range(4):
		var zy := body_top + 6.0 + float(z) * (body_h * 0.18)
		draw_line(Vector2(cx - 2.5, zy), Vector2(cx + 2.5, zy), ink, 1.4)
	draw_circle(Vector2(cx, body_top + 7.0), 3.0, Color("#B7C4D4"))
	draw_arc(Vector2(cx, body_top + 7.0), 3.0, 0.0, TAU, 12, ink, 1.3)

	# Little stubby feet (kicking wildly when excited!)
	var kick := sin(_t * 18.0) * (5.0 if mood == "excited" else 0.0)
	_draw_ellipse(Vector2(cx - body_w * 0.28, body_rect.end.y + 3.0 - kick), s * 0.075, s * 0.048, suit_dark)
	_draw_ellipse(Vector2(cx + body_w * 0.28, body_rect.end.y + 3.0 + kick), s * 0.075, s * 0.048, suit_dark)

	# --- GOOFY FLAILING ARMS ---
	var arm_l_start := Vector2(body_rect.position.x + 2.0, body_top + 6.0)
	var arm_r_start := Vector2(body_rect.end.x - 2.0, body_top + 6.0)
	var arm_l_end := arm_l_start + Vector2(-s * 0.14, s * 0.10)
	var arm_r_end := arm_r_start + Vector2(s * 0.14, s * 0.10)

	if mood == "excited" or _wiggle > 0.1:
		var flail_l := sin(_t * 24.0) * s * 0.14
		var flail_r := cos(_t * 24.0) * s * 0.14
		arm_l_end = arm_l_start + Vector2(-s * 0.16, -s * 0.12 + flail_l)
		arm_r_end = arm_r_start + Vector2(s * 0.16, -s * 0.12 + flail_r)
	elif mood == "happy" or mood == "oops":
		arm_l_end = arm_l_start + Vector2(-s * 0.15, -s * 0.16)
		arm_r_end = arm_r_start + Vector2(s * 0.15, -s * 0.16)
	elif mood == "thinking":
		arm_r_end = Vector2(cx + s * 0.09, cy + s * 0.04) # Scratching chin!
	elif mood == "singing":
		var sway := sin(_t * 7.0) * 6.0
		arm_l_end = arm_l_start + Vector2(-s * 0.16, -s * 0.05 + sway)
		arm_r_end = arm_r_start + Vector2(s * 0.16, -s * 0.05 - sway)

	draw_line(arm_l_start, arm_l_end, ink, 8.5)
	draw_line(arm_l_start, arm_l_end, suit_col, 4.5)
	draw_line(arm_r_start, arm_r_end, ink, 8.5)
	draw_line(arm_r_start, arm_r_end, suit_col, 4.5)

	# --- GIANT FLOPPY STITCHED DOG EARS (springy cartoon flop!) ---
	var head_c := Vector2(cx + tilt * 14.0, cy - s * 0.11)
	var head_w := s * 0.48
	var head_h := s * 0.40
	var ear_flop := sin(_t * (16.0 if mood == "excited" else 5.5) - 0.7) * (10.0 if mood == "excited" else 4.0)

	# Left big floppy dog ear
	var ear_l_pts := PackedVector2Array([
		head_c + Vector2(-head_w * 0.44, -head_h * 0.34),
		head_c + Vector2(-head_w * 0.96, -head_h * 0.56 - ear_flop),
		head_c + Vector2(-head_w * 1.02, -head_h * 0.10 - ear_flop * 1.1),
		head_c + Vector2(-head_w * 0.46, -head_h * 0.04),
	])
	draw_colored_polygon(ear_l_pts, suit_col)
	var ear_l_out := ear_l_pts.duplicate()
	ear_l_out.append(ear_l_pts[0])
	draw_polyline(ear_l_out, ink, 2.4)
	# Cute black stitches on left ear
	draw_line(head_c + Vector2(-head_w * 0.74, -head_h * 0.40 - ear_flop * 0.6), head_c + Vector2(-head_w * 0.68, -head_h * 0.25 - ear_flop * 0.6), ink, 1.8)

	# Right big floppy dog ear (slightly lopsided for goofy charm!)
	var ear_r_pts := PackedVector2Array([
		head_c + Vector2(head_w * 0.44, -head_h * 0.34),
		head_c + Vector2(head_w * 0.98, -head_h * 0.42 + ear_flop),
		head_c + Vector2(head_w * 0.94, head_h * 0.06 + ear_flop * 1.1),
		head_c + Vector2(head_w * 0.46, -head_h * 0.02),
	])
	draw_colored_polygon(ear_r_pts, suit_col)
	var ear_r_out := ear_r_pts.duplicate()
	ear_r_out.append(ear_r_pts[0])
	draw_polyline(ear_r_out, ink, 2.4)
	# Cute black stitch on right ear
	draw_line(head_c + Vector2(head_w * 0.72, -head_h * 0.24 + ear_flop * 0.6), head_c + Vector2(head_w * 0.67, -head_h * 0.10 + ear_flop * 0.6), ink, 1.8)

	# --- HEAD (blocky-round iconic cartoon dog hood!) ---
	var head_rect := Rect2(head_c.x - head_w * 0.5, head_c.y - head_h * 0.5, head_w, head_h)
	_draw_rounded_box(head_rect, 11.0, suit_col, ink, 2.6)

	# Little forehead stitch seam
	draw_line(Vector2(head_c.x, head_rect.position.y + 1.0), Vector2(head_c.x, head_rect.position.y + 8.0), ink, 1.8)
	draw_line(Vector2(head_c.x - 3.0, head_rect.position.y + 5.0), Vector2(head_c.x + 3.0, head_rect.position.y + 5.0), ink, 1.5)

	# --- GIANT GOOFY EYES ---
	var eye_y := head_c.y - head_h * 0.06
	var eye_dx := head_w * 0.24
	var eye_r_l := head_h * (0.28 if mood != "thinking" else 0.31)
	var eye_r_r := head_h * (0.25 if mood != "thinking" else 0.19) # Mismatched derpy sizing!

	var eye_bg := cyan_glow if (mood == "excited" or _robot_flash > 0.05) else Color.WHITE
	var el := Vector2(head_c.x - eye_dx, eye_y)
	var er := Vector2(head_c.x + eye_dx, eye_y)

	draw_circle(el, eye_r_l, eye_bg)
	draw_arc(el, eye_r_l, 0.0, TAU, 22, ink, 2.4)
	draw_circle(er, eye_r_r, eye_bg)
	draw_arc(er, eye_r_r, 0.0, TAU, 22, ink, 2.4)

	var blink := fmod(_t, 3.8) > 3.66 and mood == "idle"
	if mood == "oops":
		# Dizzy spiral eyes!
		_draw_spiral(el, eye_r_l * 0.62, ink, _t * 9.0)
		_draw_spiral(er, eye_r_r * 0.62, ink, -_t * 9.0)
	elif blink:
		draw_line(el + Vector2(-eye_r_l * 0.7, 0), el + Vector2(eye_r_l * 0.7, 0), ink, 2.8)
		draw_line(er + Vector2(-eye_r_r * 0.7, 0), er + Vector2(eye_r_r * 0.7, 0), ink, 2.8)
	else:
		# Googly pupils! Cross-eyed when thinking, bouncing wild when excited!
		var pl_off := Vector2(eye_r_l * 0.28, 0.0) if mood == "thinking" else Vector2(sin(_t * 2.1) * 1.8, cos(_t * 1.7) * 1.2)
		var pr_off := Vector2(-eye_r_r * 0.28, 0.0) if mood == "thinking" else Vector2(cos(_t * 2.4) * 1.8, sin(_t * 1.9) * 1.2)
		var p_rad := eye_r_r * (0.36 if mood != "excited" else 0.26)
		draw_circle(el + pl_off, p_rad, ink)
		draw_circle(er + pr_off, p_rad, ink)
		# Big anime shine glints
		draw_circle(el + Vector2(-eye_r_l * 0.30, -eye_r_l * 0.30), eye_r_l * 0.22, Color.WHITE)
		draw_circle(er + Vector2(-eye_r_r * 0.30, -eye_r_r * 0.30), eye_r_r * 0.22, Color.WHITE)

	# Tiny black dog button nose
	_draw_ellipse(Vector2(head_c.x, head_c.y + head_h * 0.14), 3.4, 2.2, ink)

	# --- GOOFY MOUTH & WAGGING TONGUE ---
	var mouth_y := head_c.y + head_h * 0.28
	if mood == "singing":
		# HUGE opera-singing oval mouth + vibrating pink tongue!
		var open_r := head_h * (0.20 + 0.04 * sin(_t * 18.0))
		_draw_ellipse(Vector2(head_c.x, mouth_y), head_w * 0.17, open_r, Color("#5A1424"))
		draw_arc(Vector2(head_c.x, mouth_y), head_w * 0.17, 0.0, TAU, 18, ink, 2.0)
		_draw_ellipse(Vector2(head_c.x, mouth_y + open_r * 0.45), head_w * 0.10, open_r * 0.42, Color("#FF6B9D"))
	elif mood == "oops":
		# Dramatic wobbly shock mouth + sweat drop
		_draw_ellipse(Vector2(head_c.x, mouth_y + 1.0), head_w * 0.14, head_h * 0.15, Color("#5A1424"))
		draw_circle(Vector2(head_rect.end.x - 2.0, head_rect.position.y + 8.0), 4.0, UITheme.BLUE)
	elif mood == "thinking":
		# Squiggly puzzled mouth
		var pts := PackedVector2Array([
			Vector2(head_c.x - 8.0, mouth_y),
			Vector2(head_c.x - 2.0, mouth_y - 3.0),
			Vector2(head_c.x + 3.0, mouth_y + 2.0),
			Vector2(head_c.x + 9.0, mouth_y - 2.0),
		])
		draw_polyline(pts, ink, 2.4)
	else:
		# Big happy goofy grin + PINK TONGUE STICKING OUT!
		var grin_w := head_w * (0.28 if mood == "excited" else 0.24)
		var grin_h := head_h * (0.20 if mood == "excited" else 0.14)
		var grin_pts := PackedVector2Array([
			Vector2(head_c.x - grin_w, mouth_y - 2.0),
			Vector2(head_c.x + grin_w, mouth_y - 2.0),
			Vector2(head_c.x + grin_w * 0.72, mouth_y + grin_h),
			Vector2(head_c.x - grin_w * 0.72, mouth_y + grin_h),
		])
		draw_colored_polygon(grin_pts, Color("#5A1424"))
		# Goofy wagging pink tongue sticking out the side!
		var tongue_wag := sin(_t * (18.0 if mood == "excited" else 6.0)) * 2.5
		var t_pos := Vector2(head_c.x + grin_w * 0.42, mouth_y + grin_h * 0.75 + tongue_wag * 0.5)
		_draw_ellipse(t_pos, 5.5, 6.8, Color("#FF6B9D"))
		draw_line(t_pos + Vector2(0, -3.0), t_pos + Vector2(0, 3.0), Color("#D63E72"), 1.3)

	# --- FLOATING CHAOS EXTRAS (Musical notes when singing, Orbiting stars when excited!) ---
	if mood == "singing":
		var n_off := fmod(_t * 22.0, 22.0)
		var np := Vector2(head_rect.end.x + 2.0 + sin(_t * 4.0) * 4.0, head_rect.position.y + 10.0 - n_off * 0.6)
		draw_circle(np, 3.8, UITheme.PURPLE)
		draw_line(np + Vector2(3.0, 0), np + Vector2(3.0, -11.0), UITheme.PURPLE, 2.0)
		draw_line(np + Vector2(3.0, -11.0), np + Vector2(9.0, -9.0), UITheme.PURPLE, 2.0)
	elif mood == "excited":
		for k in range(3):
			var a := _t * 4.5 + float(k) * (TAU / 3.0)
			var sp := head_c + Vector2(cos(a) * head_w * 0.75, sin(a) * head_h * 0.65 - 6.0)
			draw_circle(sp, 3.5, UITheme.YELLOW if k % 2 == 0 else cyan_glow)


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * float(i) / 18.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_rounded_box(r: Rect2, rad: float, fill: Color, stroke: Color, stroke_w: float) -> void:
	var cr := minf(rad, minf(r.size.x, r.size.y) * 0.45)
	var pts := PackedVector2Array()
	var corners := [
		Vector2(r.position.x + cr, r.position.y + cr),
		Vector2(r.end.x - cr, r.position.y + cr),
		Vector2(r.end.x - cr, r.end.y - cr),
		Vector2(r.position.x + cr, r.end.y - cr),
	]
	var angles := [PI, PI * 1.5, 0.0, PI * 0.5]
	for c_i in range(4):
		var c: Vector2 = corners[c_i]
		var a0: float = angles[c_i]
		for step in range(5):
			var a := a0 + (PI * 0.5) * (float(step) / 4.0)
			pts.append(c + Vector2(cos(a) * cr, sin(a) * cr))
	draw_colored_polygon(pts, fill)
	if stroke_w > 0.0 and stroke.a > 0.0:
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, stroke, stroke_w)


func _draw_spiral(center: Vector2, max_r: float, col: Color, phase: float) -> void:
	var pts := PackedVector2Array()
	for i in range(18):
		var t := float(i) / 17.0
		var a := phase + t * TAU * 1.75
		var rr := t * max_r
		pts.append(center + Vector2(cos(a) * rr, sin(a) * rr))
	draw_polyline(pts, col, 2.0)
