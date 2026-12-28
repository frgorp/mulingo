class_name MascotWidget
extends Control

# Sharp, angular, cel-shaded cartoon green dog-suit robot mascot inspired by early-2000s
# gothic-cute sci-fi animation (crisp dark linework, angular floppy ears, chibi proportions,
# glossy expressive eyes, belly zipper, and lively animations).
# Click/tap the mascot anytime for a playful hop & squeak!

var mood: String = "idle" # "idle", "happy", "excited", "thinking", "oops", "singing"
var accent_color: Color = Color("#7BE82E") # Crisp chartreuse-lime dog suit
var _t := 0.0
var _bounce := 0.0
var _wiggle := 0.0
var _glow := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_mood(new_mood: String) -> void:
	mood = new_mood
	_bounce = 1.0
	if new_mood == "excited":
		_wiggle = 1.4
		_glow = 1.0
	elif new_mood == "oops":
		_wiggle = 0.9
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_bounce = 1.0
		_wiggle = 1.1
		_glow = 0.7
		AudioEngine.play_note(76, 0.12, "marimba", 0.65)
		AudioEngine.play_note(84, 0.14, "marimba", 0.55)
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _bounce > 0.0:
		_bounce = maxf(0.0, _bounce - delta * 3.0)
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 1.4)
	if _glow > 0.0:
		_glow = maxf(0.0, _glow - delta * 1.5)
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var u := s / 100.0
	var cx := size.x * 0.5
	var ink := Color("#14171F")
	var sw := maxf(2.2, 2.8 * u)

	var suit := accent_color
	var suit_shade := suit.darkened(0.20)
	var suit_hi := suit.lightened(0.18)
	var belly := Color("#D8FCC7")
	var cyan := Color("#19F0FF")
	var pink := Color("#FF6B9D")
	var mouth_dark := Color("#4A1424")

	# Playful cartoon motion curves
	var spd := 13.0 if mood == "excited" else (6.5 if mood == "singing" else 3.8)
	var hop := absf(sin(_t * spd)) * (6.5 * u if mood == "excited" else 2.0 * u) + sin(_bounce * PI) * 9.0 * u
	var sway_x := sin(_t * (10.0 if mood == "excited" else 3.5)) * (3.2 * u if mood in ["excited", "singing"] or _wiggle > 0.05 else 0.8 * u)
	var base_y := size.y * 0.56 - hop

	# Ground shadow
	var sh_k := clampf(1.0 - hop / (30.0 * u), 0.68, 1.0)
	_draw_oval(Vector2(cx, size.y * 0.91), 22.0 * u * sh_k, 4.8 * u * sh_k, Color(0.08, 0.1, 0.16, 0.14))

	# --- WAGGING ANGULAR DOG TAIL ---
	var tail_wag := sin(_t * (20.0 if mood in ["happy", "excited"] else 8.0)) * 5.0 * u
	var tail_pts := PackedVector2Array([
		Vector2(cx + 12.0 * u, base_y + 18.0 * u),
		Vector2(cx + 26.0 * u, base_y + 10.0 * u + tail_wag),
		Vector2(cx + 22.0 * u, base_y + 22.0 * u + tail_wag * 0.6),
	])
	_draw_poly_outlined(tail_pts, suit, ink, sw)

	# --- LITTLE STUBBY FEET ---
	var kick := sin(_t * 16.0) * (4.0 * u if mood == "excited" else 0.0)
	var fl := PackedVector2Array([
		Vector2(cx - 12.0 * u, base_y + 24.0 * u),
		Vector2(cx - 4.0 * u, base_y + 24.0 * u),
		Vector2(cx - 5.0 * u, base_y + 33.0 * u - kick),
		Vector2(cx - 14.0 * u, base_y + 33.0 * u - kick),
	])
	var fr := PackedVector2Array([
		Vector2(cx + 4.0 * u, base_y + 24.0 * u),
		Vector2(cx + 12.0 * u, base_y + 24.0 * u),
		Vector2(cx + 14.0 * u, base_y + 33.0 * u + kick),
		Vector2(cx + 5.0 * u, base_y + 33.0 * u + kick),
	])
	_draw_poly_outlined(fl, suit_shade, ink, sw)
	_draw_poly_outlined(fr, suit_shade, ink, sw)

	# --- CHIBI ANGULAR TORSO (onesie trapezoid) ---
	var body_pts := PackedVector2Array([
		Vector2(cx - 13.0 * u, base_y + 3.0 * u),
		Vector2(cx + 13.0 * u, base_y + 3.0 * u),
		Vector2(cx + 16.5 * u, base_y + 26.0 * u),
		Vector2(cx - 16.5 * u, base_y + 26.0 * u),
	])
	_draw_poly_outlined(body_pts, suit, ink, sw)

	# Cel-shade shadow on right side of torso
	var body_sh := PackedVector2Array([
		Vector2(cx + 8.0 * u, base_y + 4.0 * u),
		Vector2(cx + 12.0 * u, base_y + 4.0 * u),
		Vector2(cx + 15.0 * u, base_y + 24.8 * u),
		Vector2(cx + 10.0 * u, base_y + 24.8 * u),
	])
	draw_colored_polygon(body_sh, suit_shade)

	# Pale mint belly + crisp zipper + chunky silver zipper pull
	var belly_pts := PackedVector2Array([
		Vector2(cx - 8.5 * u, base_y + 6.5 * u),
		Vector2(cx + 8.5 * u, base_y + 6.5 * u),
		Vector2(cx + 10.0 * u, base_y + 23.0 * u),
		Vector2(cx - 10.0 * u, base_y + 23.0 * u),
	])
	draw_colored_polygon(belly_pts, belly)
	draw_line(Vector2(cx, base_y + 4.5 * u), Vector2(cx, base_y + 24.5 * u), ink, maxf(1.8, 2.0 * u))
	# Chunky cartoon silver zipper pull
	var pull_r := Rect2(cx - 2.6 * u, base_y + 6.5 * u, 5.2 * u, 6.2 * u)
	draw_rect(pull_r, Color("#CBD5E4"), true)
	draw_rect(pull_r, ink, false, maxf(1.4, 1.6 * u))

	# --- ANGULAR MITTEN ARMS ---
	var al_base := Vector2(cx - 14.0 * u, base_y + 9.0 * u)
	var ar_base := Vector2(cx + 14.0 * u, base_y + 9.0 * u)
	var al_tip := al_base + Vector2(-11.0 * u, 9.0 * u)
	var ar_tip := ar_base + Vector2(11.0 * u, 9.0 * u)

	if mood == "excited" or _wiggle > 0.1:
		var flail := sin(_t * 22.0) * 9.0 * u
		al_tip = al_base + Vector2(-13.0 * u, -11.0 * u + flail)
		ar_tip = ar_base + Vector2(13.0 * u, -11.0 * u - flail)
	elif mood == "happy":
		al_tip = al_base + Vector2(-13.0 * u, -13.0 * u)
		ar_tip = ar_base + Vector2(13.0 * u, -13.0 * u)
	elif mood == "oops":
		al_tip = al_base + Vector2(-12.0 * u, -10.0 * u)
		ar_tip = ar_base + Vector2(12.0 * u, -10.0 * u)
	elif mood == "thinking":
		al_tip = al_base + Vector2(-9.0 * u, 10.0 * u)
		ar_tip = Vector2(cx + 8.0 * u + sway_x, base_y + 3.0 * u)
	elif mood == "singing":
		var swy := sin(_t * 6.5) * 4.0 * u
		al_tip = al_base + Vector2(-13.0 * u, -3.0 * u + swy)
		ar_tip = ar_base + Vector2(13.0 * u, -3.0 * u - swy)

	_draw_arm(al_base, al_tip, 4.4 * u, suit, ink, sw)
	_draw_arm(ar_base, ar_tip, 4.4 * u, suit, ink, sw)

	# --- HEAD CENTER ---
	var hc := Vector2(cx + sway_x, base_y - 16.0 * u)

	# --- LONG ANGULAR DOG EARS (signature sharp gothic-cute ears!) ---
	var e_flap := sin(_t * (15.0 if mood == "excited" else 4.8) - 0.5) * (7.5 * u if mood == "excited" else 2.5 * u)
	var ear_l := PackedVector2Array([
		hc + Vector2(-19.0 * u, -11.0 * u),
		hc + Vector2(-36.0 * u, -21.0 * u - e_flap),
		hc + Vector2(-46.0 * u, -9.0 * u - e_flap * 1.25),
		hc + Vector2(-35.0 * u, -4.0 * u - e_flap * 0.8),
		hc + Vector2(-21.0 * u, -1.0 * u),
	])
	_draw_poly_outlined(ear_l, suit, ink, sw)
	# Crisp inner ear fold shadow
	draw_line(hc + Vector2(-23.0 * u, -7.0 * u), hc + Vector2(-38.0 * u, -11.0 * u - e_flap), suit_shade, maxf(2.0, 2.6 * u))

	var ear_r := PackedVector2Array([
		hc + Vector2(19.0 * u, -11.0 * u),
		hc + Vector2(36.0 * u, -19.0 * u + e_flap),
		hc + Vector2(45.0 * u, -5.0 * u + e_flap * 1.25),
		hc + Vector2(34.0 * u, -1.0 * u + e_flap * 0.8),
		hc + Vector2(21.0 * u, -1.0 * u),
	])
	_draw_poly_outlined(ear_r, suit, ink, sw)
	draw_line(hc + Vector2(23.0 * u, -7.0 * u), hc + Vector2(37.0 * u, -9.0 * u + e_flap), suit_shade, maxf(2.0, 2.6 * u))

	# --- CHIBI ANGULAR HEAD SILHOUETTE (wider cheeks, cute tapered jaw!) ---
	var head_pts := PackedVector2Array([
		hc + Vector2(-19.0 * u, -19.0 * u),
		hc + Vector2(19.0 * u, -19.0 * u),
		hc + Vector2(24.5 * u, -4.0 * u),
		hc + Vector2(22.0 * u, 13.0 * u),
		hc + Vector2(13.0 * u, 20.5 * u),
		hc + Vector2(-13.0 * u, 20.5 * u),
		hc + Vector2(-22.0 * u, 13.0 * u),
		hc + Vector2(-24.5 * u, -4.0 * u),
	])
	_draw_poly_outlined(head_pts, suit, ink, sw)

	# Cel-shade top highlight & right-cheek shadow
	var hi_pts := PackedVector2Array([
		hc + Vector2(-15.5 * u, -16.5 * u),
		hc + Vector2(12.0 * u, -16.5 * u),
		hc + Vector2(10.0 * u, -12.5 * u),
		hc + Vector2(-16.5 * u, -12.5 * u),
	])
	draw_colored_polygon(hi_pts, suit_hi)

	var sh_pts := PackedVector2Array([
		hc + Vector2(16.0 * u, -16.0 * u),
		hc + Vector2(22.5 * u, -4.0 * u),
		hc + Vector2(20.0 * u, 12.0 * u),
		hc + Vector2(12.0 * u, 18.5 * u),
		hc + Vector2(15.5 * u, 8.0 * u),
		hc + Vector2(17.0 * u, -5.0 * u),
	])
	draw_colored_polygon(sh_pts, suit_shade)

	# Subtle hood seam stitch at very top center
	draw_line(hc + Vector2(0.0, -19.0 * u), hc + Vector2(0.0, -12.5 * u), ink, maxf(1.5, 1.8 * u))
	draw_line(hc + Vector2(-2.5 * u, -15.5 * u), hc + Vector2(2.5 * u, -15.5 * u), ink, maxf(1.3, 1.5 * u))

	# --- EXPRESSIVE ANIME-GOTHIC-CUTE EYES ---
	var ey := hc.y - 1.5 * u
	var edx := 11.2 * u
	var el := Vector2(hc.x - edx, ey)
	var er := Vector2(hc.x + edx, ey)
	var blink := fmod(_t, 4.0) > 3.86 and mood == "idle"

	if mood == "happy":
		# Super cute thick happy ^ ^ arcs + rosy cheeks!
		_draw_happy_arc(el, 7.5 * u, ink, sw * 1.2)
		_draw_happy_arc(er, 7.5 * u, ink, sw * 1.2)
		_draw_oval(el + Vector2(-3.0 * u, 7.0 * u), 4.0 * u, 2.2 * u, Color(pink.r, pink.g, pink.b, 0.55))
		_draw_oval(er + Vector2(3.0 * u, 7.0 * u), 4.0 * u, 2.2 * u, Color(pink.r, pink.g, pink.b, 0.55))
	elif mood == "oops":
		# Classic funny cartoon > < wince eyes!
		var wl := PackedVector2Array([
			el + Vector2(-6.0 * u, -5.0 * u),
			el + Vector2(4.0 * u, 0.0),
			el + Vector2(-6.0 * u, 5.0 * u),
		])
		var wr := PackedVector2Array([
			er + Vector2(6.0 * u, -5.0 * u),
			er + Vector2(-4.0 * u, 0.0),
			er + Vector2(6.0 * u, 5.0 * u),
		])
		draw_polyline(wl, ink, sw * 1.2)
		draw_polyline(wr, ink, sw * 1.2)
		# Comic sweat drop
		var sd := hc + Vector2(21.0 * u, -11.0 * u)
		draw_circle(sd, 3.2 * u, UITheme.BLUE)
		draw_colored_polygon(PackedVector2Array([sd + Vector2(-2.8 * u, -1.0 * u), sd + Vector2(2.8 * u, -1.0 * u), sd + Vector2(0, -6.5 * u)]), UITheme.BLUE)
	elif blink:
		draw_line(el + Vector2(-6.8 * u, 0), el + Vector2(6.8 * u, 0), ink, sw * 1.1)
		draw_line(er + Vector2(-6.8 * u, 0), er + Vector2(6.8 * u, 0), ink, sw * 1.1)
	else:
		# HUGE glossy cute eyes with big dark pupils + cyan glow rim + double highlights!
		var use_cyan := (mood == "excited" or _glow > 0.05)
		var iris_col := cyan if use_cyan else Color("#1FC8E8")
		var look := Vector2(2.0 * u, -2.0 * u) if mood == "thinking" else (Vector2(0.0, -1.8 * u) if mood == "singing" else Vector2(sin(_t * 1.8) * 1.0 * u, 0.0))

		_draw_glossy_eye(el, 8.2 * u, 8.8 * u, look, iris_col, ink, sw, use_cyan)
		_draw_glossy_eye(er, 8.2 * u, 8.8 * u, look, iris_col, ink, sw, use_cyan)

		# Cute half-lidded eyebrow on right eye when thinking!
		if mood == "thinking":
			var lid := PackedVector2Array([
				er + Vector2(-9.0 * u, -9.5 * u),
				er + Vector2(9.0 * u, -9.5 * u),
				er + Vector2(9.0 * u, -2.0 * u),
				er + Vector2(-9.0 * u, -5.0 * u),
			])
			draw_colored_polygon(lid, suit)
			draw_line(er + Vector2(-8.8 * u, -5.0 * u), er + Vector2(8.8 * u, -2.0 * u), ink, sw)

	# Cute tiny rounded black button dog nose
	_draw_oval(Vector2(hc.x, hc.y + 6.2 * u), 3.0 * u, 2.0 * u, ink)

	# --- CLEAN EXPRESSIVE CARTOON MOUTHS ---
	var my := hc.y + 12.2 * u
	if mood == "singing":
		# Crisp joyful oval singing mouth + neat pink tongue inside
		var open_ry := (5.8 + 1.1 * sin(_t * 16.0)) * u
		_draw_oval(Vector2(hc.x, my + 0.5 * u), 6.4 * u, open_ry, mouth_dark)
		_draw_oval(Vector2(hc.x, my + open_ry * 0.48), 4.0 * u, open_ry * 0.42, pink)
		_draw_oval_outline(Vector2(hc.x, my + 0.5 * u), 6.4 * u, open_ry, ink, maxf(1.8, 2.0 * u))
	elif mood == "oops":
		# Cute wavy "uh-oh" cartoon mouth
		var wpts := PackedVector2Array([
			Vector2(hc.x - 7.5 * u, my + 1.5 * u),
			Vector2(hc.x - 3.5 * u, my - 1.5 * u),
			Vector2(hc.x, my + 1.5 * u),
			Vector2(hc.x + 3.5 * u, my - 1.5 * u),
			Vector2(hc.x + 7.5 * u, my + 1.5 * u),
		])
		draw_polyline(wpts, ink, sw)
	elif mood == "thinking":
		# Cute little tilted cartoon smirk
		draw_arc(Vector2(hc.x + 2.0 * u, my - 2.0 * u), 5.5 * u, 0.25 * PI, 0.85 * PI, 10, ink, sw)
	elif mood == "happy" or mood == "excited":
		# Big adorable cartoon D-grin with cute pink tongue tucked cleanly inside!
		var gw := (10.5 if mood == "excited" else 9.0) * u
		var gh := (7.0 if mood == "excited" else 5.8) * u
		var mpts := PackedVector2Array([Vector2(hc.x - gw, my - 2.2 * u), Vector2(hc.x + gw, my - 2.2 * u)])
		for i in range(1, 10):
			var a := float(i) / 10.0 * PI
			mpts.append(Vector2(hc.x + cos(a) * gw, my - 2.2 * u + sin(a) * gh))
		draw_colored_polygon(mpts, mouth_dark)
		# Neat pink tongue inside bottom of grin
		_draw_oval(Vector2(hc.x, my + gh * 0.42), gw * 0.52, gh * 0.36, pink)
		# Clean crisp outline
		var mout := mpts.duplicate()
		mout.append(mpts[0])
		draw_polyline(mout, ink, maxf(1.8, 2.1 * u))
	else:
		# Classic cute dog-suit smile (clean "w" curve + tiny happy tongue peek!)
		draw_arc(Vector2(hc.x - 4.0 * u, my - 2.5 * u), 4.2 * u, 0.1 * PI, 0.9 * PI, 10, ink, maxf(1.8, 2.2 * u))
		draw_arc(Vector2(hc.x + 4.0 * u, my - 2.5 * u), 4.2 * u, 0.1 * PI, 0.9 * PI, 10, ink, maxf(1.8, 2.2 * u))
		var t_pos := Vector2(hc.x + 1.5 * u, my + 2.8 * u)
		_draw_oval(t_pos, 3.0 * u, 2.8 * u, pink)
		_draw_oval_outline(t_pos, 3.0 * u, 2.8 * u, ink, maxf(1.3, 1.5 * u))

	# --- CARTOON SPARKLES / FLOATING NOTES ---
	if mood == "singing":
		var ny := fmod(_t * 18.0, 18.0) * u
		var np := hc + Vector2(24.0 * u + sin(_t * 4.0) * 3.0 * u, -10.0 * u - ny * 0.6)
		draw_circle(np, 3.5 * u, UITheme.PURPLE)
		draw_line(np + Vector2(2.8 * u, 0), np + Vector2(2.8 * u, -10.0 * u), UITheme.PURPLE, maxf(1.8, 2.0 * u))
		draw_line(np + Vector2(2.8 * u, -10.0 * u), np + Vector2(8.5 * u, -8.0 * u), UITheme.PURPLE, maxf(1.8, 2.0 * u))
	elif mood == "excited":
		for k in range(3):
			var a := _t * 4.2 + float(k) * (TAU / 3.0)
			var sp := hc + Vector2(cos(a) * 32.0 * u, sin(a) * 23.0 * u - 4.0 * u)
			_draw_four_point_star(sp, 5.2 * u, UITheme.YELLOW if k % 2 == 0 else cyan, ink)


func _draw_glossy_eye(center: Vector2, rx: float, ry: float, look: Vector2, iris_col: Color, ink: Color, sw: float, sparkle_mode: bool) -> void:
	# Clean white sclera
	_draw_oval(center, rx, ry, Color.WHITE)
	# Big lovable glossy dark pupil + bright cyan iris rim (huge pupils = cute, never creepy!)
	var pc := center + look
	_draw_oval(pc, rx * 0.68, ry * 0.70, iris_col)
	_draw_oval(pc, rx * 0.48, ry * 0.50, ink)
	# Double crisp glossy shine dots
	draw_circle(pc + Vector2(-rx * 0.28, -ry * 0.28), rx * 0.25, Color.WHITE)
	draw_circle(pc + Vector2(rx * 0.24, ry * 0.24), rx * 0.12, Color.WHITE)
	if sparkle_mode:
		_draw_four_point_star(pc + Vector2(-rx * 0.24, -ry * 0.24), rx * 0.34, Color.WHITE, Color.TRANSPARENT)
	# Bold outline
	_draw_oval_outline(center, rx, ry, ink, sw)


func _draw_happy_arc(center: Vector2, r: float, col: Color, width: float) -> void:
	draw_arc(center + Vector2(0, r * 0.3), r, PI * 1.15, PI * 1.85, 14, col, width)


func _draw_arm(a: Vector2, b: Vector2, radius: float, fill: Color, ink: Color, sw: float) -> void:
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x) * radius
	var pts := PackedVector2Array([a + perp, b + perp * 0.85, b - perp * 0.85, a - perp])
	draw_colored_polygon(pts, fill)
	draw_circle(b, radius * 0.9, fill)
	draw_line(a + perp, b + perp * 0.85, ink, sw)
	draw_line(a - perp, b - perp * 0.85, ink, sw)
	draw_arc(b, radius * 0.9, 0.0, TAU, 14, ink, sw)


func _draw_poly_outlined(pts: PackedVector2Array, fill: Color, ink: Color, sw: float) -> void:
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, ink, sw)


func _draw_oval(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_oval_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(21):
		var a := TAU * float(i) / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width)


func _draw_four_point_star(center: Vector2, r: float, fill: Color, stroke: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -r),
		center + Vector2(r * 0.28, -r * 0.28),
		center + Vector2(r, 0),
		center + Vector2(r * 0.28, r * 0.28),
		center + Vector2(0, r),
		center + Vector2(-r * 0.28, r * 0.28),
		center + Vector2(-r, 0),
		center + Vector2(-r * 0.28, -r * 0.28),
	])
	draw_colored_polygon(pts, fill)
	if stroke.a > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, stroke, 1.3)
