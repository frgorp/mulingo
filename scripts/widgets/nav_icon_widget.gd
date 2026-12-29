class_name NavIconWidget
extends Control

# Crisp antialiased procedural vector icons for Mulingo's navigation, HUD pills,
# and controls — never relies on system emoji fonts.
#
# Supported icon ids:
#   "learn", "songs", "practice", "create", "progress",
#   "streak", "xp", "gems", "sound_on", "sound_off",
#   "lock", "check", "settings", "play"

@export var icon_id: String = "learn"
@export var icon_color: Color = UITheme.TEXT_DARK
@export var icon_size: float = 22.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(icon_size, icon_size)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(icon_size, icon_size)


func set_icon(p_icon_id: String, color: Color = UITheme.TEXT_DARK, p_icon_size: float = 22.0) -> void:
	icon_id = p_icon_id
	icon_color = color
	icon_size = maxf(8.0, p_icon_size)
	custom_minimum_size = Vector2(icon_size, icon_size)
	queue_redraw()


func set_color(color: Color) -> void:
	icon_color = color
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	if side <= 1.0:
		side = icon_size
	var c := size * 0.5
	if size.x <= 1.0 or size.y <= 1.0:
		c = Vector2(icon_size * 0.5, icon_size * 0.5)
	var r := side * 0.44
	var sw := maxf(1.6, side * 0.088)

	match icon_id:
		"learn":
			_draw_learn_compass(c, r, sw)
		"songs":
			_draw_songs_notes(c, r, sw)
		"practice":
			_draw_practice_metronome(c, r, sw)
		"create":
			_draw_create_sparkle(c, r, sw)
		"progress":
			_draw_progress_trophy(c, r, sw)
		"streak":
			_draw_streak_flame(c, r)
		"xp":
			_draw_xp_star(c, r)
		"gems":
			_draw_gems_diamond(c, r, sw)
		"sound_on":
			_draw_sound(c, r, sw, true)
		"sound_off":
			_draw_sound(c, r, sw, false)
		"lock":
			_draw_lock(c, r, sw)
		"check":
			_draw_check_circle(c, r, sw)
		"settings":
			_draw_settings_gear(c, r, sw)
		"play":
			_draw_play_triangle(c, r)
		_:
			_draw_learn_compass(c, r, sw)


func _draw_learn_compass(c: Vector2, r: float, sw: float) -> void:
	# Storybook compass rose: crisp outer ring + cardinal ticks + tilted diamond needle
	draw_arc(c, r * 0.90, 0.0, TAU, 36, icon_color, sw, true)

	# Subtle cardinal ticks inside ring
	var tick_in := r * 0.72
	var tick_out := r * 0.88
	var tick_w := maxf(1.2, sw * 0.65)
	for i in range(4):
		var a := float(i) * PI * 0.5
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * tick_in, c + dir * tick_out, icon_color, tick_w, true)

	# Angled diamond compass needle (NE solid, SW soft tint)
	var ang := -PI * 0.25
	var fwd := Vector2(cos(ang), sin(ang))
	var side := Vector2(-fwd.y, fwd.x)
	var tip_ne := c + fwd * (r * 0.62)
	var tip_sw := c - fwd * (r * 0.62)
	var mid_l := c + side * (r * 0.24)
	var mid_r := c - side * (r * 0.24)

	var ne_tri := PackedVector2Array([tip_ne, mid_l, mid_r])
	var sw_tri := PackedVector2Array([tip_sw, mid_r, mid_l])
	draw_colored_polygon(ne_tri, icon_color)
	draw_colored_polygon(sw_tri, Color(icon_color.r, icon_color.g, icon_color.b, 0.32))
	draw_polyline(PackedVector2Array([tip_ne, mid_l, tip_sw, mid_r, tip_ne]), icon_color, maxf(1.0, sw * 0.55), true)

	var dot_col := UITheme.TEXT_DARK if icon_color.get_luminance() > 0.72 else UITheme.BG_SURFACE
	draw_circle(c, maxf(1.3, r * 0.11), dot_col)


func _draw_songs_notes(c: Vector2, r: float, sw: float) -> void:
	# Beamed eighth notes with slightly tilted oval noteheads
	var n1 := c + Vector2(-r * 0.44, r * 0.48)
	var n2 := c + Vector2(r * 0.40, r * 0.30)
	var rx := r * 0.30
	var ry := r * 0.22
	_draw_tilted_ellipse(n1, rx, ry, -0.35, icon_color)
	_draw_tilted_ellipse(n2, rx, ry, -0.35, icon_color)

	var stem_w := maxf(1.6, sw * 0.95)
	var s1_bot := n1 + Vector2(rx * 0.78, -ry * 0.20)
	var s1_top := c + Vector2(-r * 0.44 + rx * 0.78, -r * 0.66)
	var s2_bot := n2 + Vector2(rx * 0.78, -ry * 0.20)
	var s2_top := c + Vector2(r * 0.40 + rx * 0.78, -r * 0.84)

	draw_line(s1_bot, s1_top, icon_color, stem_w, true)
	draw_line(s2_bot, s2_top, icon_color, stem_w, true)

	# Angled top beam
	var beam_h := maxf(2.6, r * 0.26)
	var beam := PackedVector2Array([
		s1_top + Vector2(-stem_w * 0.45, 0.0),
		s2_top + Vector2(stem_w * 0.45, 0.0),
		s2_top + Vector2(stem_w * 0.45, beam_h),
		s1_top + Vector2(-stem_w * 0.45, beam_h),
	])
	draw_colored_polygon(beam, icon_color)


func _draw_practice_metronome(c: Vector2, r: float, sw: float) -> void:
	# Clean storybook metronome silhouette with centered pendulum & bob
	var top_l := c + Vector2(-r * 0.28, -r * 0.84)
	var top_r := c + Vector2(r * 0.28, -r * 0.84)
	var bot_r := c + Vector2(r * 0.72, r * 0.82)
	var bot_l := c + Vector2(-r * 0.72, r * 0.82)

	var body := PackedVector2Array([top_l, top_r, bot_r, bot_l, top_l])
	_draw_safe_polygon(PackedVector2Array([top_l, top_r, bot_r, bot_l]), Color(icon_color.r, icon_color.g, icon_color.b, 0.14))
	draw_polyline(body, icon_color, sw, true)

	# Lower shelf line across metronome base
	draw_line(
		c + Vector2(-r * 0.56, r * 0.44),
		c + Vector2(r * 0.56, r * 0.44),
		icon_color,
		maxf(1.2, sw * 0.75),
		true
	)

	# Pendulum rod swinging cleanly up-right past top edge
	var pivot := c + Vector2(0.0, r * 0.44)
	var tip := c + Vector2(r * 0.48, -r * 0.86)
	draw_line(pivot, tip, icon_color, sw, true)
	var bob_pos := pivot.lerp(tip, 0.62)
	draw_circle(bob_pos, maxf(2.2, r * 0.20), icon_color)
	draw_circle(pivot, maxf(1.6, r * 0.12), icon_color)


func _draw_create_sparkle(c: Vector2, r: float, _sw: float) -> void:
	# Main 4-point storybook sparkle + two companion mini sparkles
	_draw_sparkle_star(c + Vector2(-r * 0.14, r * 0.08), r * 0.84, icon_color)
	_draw_sparkle_star(c + Vector2(r * 0.56, -r * 0.48), r * 0.36, icon_color)
	_draw_sparkle_star(c + Vector2(r * 0.52, r * 0.48), r * 0.24, Color(icon_color.r, icon_color.g, icon_color.b, 0.72))


func _draw_progress_trophy(c: Vector2, r: float, sw: float) -> void:
	# Rounded trophy cup with handles, stem, and pedestal
	var cup_pts := PackedVector2Array()
	var rim_y := c.y - r * 0.78
	var cup_w := r * 0.52
	var cup_mid := c.y - r * 0.28
	var cup_bot := c.y + r * 0.16
	cup_pts.append(Vector2(c.x - cup_w, rim_y))
	cup_pts.append(Vector2(c.x + cup_w, rim_y))
	for i in range(13):
		var a := float(i) * PI / 12.0
		cup_pts.append(Vector2(c.x + cos(a) * cup_w, cup_mid + sin(a) * (cup_bot - cup_mid)))
	_draw_safe_polygon(cup_pts, icon_color)

	# Left and right curved handles
	var handle_r := r * 0.26
	var h_sw := maxf(1.5, sw * 0.85)
	draw_arc(Vector2(c.x - cup_w, c.y - r * 0.42), handle_r, PI * 0.5, PI * 1.5, 16, icon_color, h_sw, true)
	draw_arc(Vector2(c.x + cup_w, c.y - r * 0.42), handle_r, -PI * 0.5, PI * 0.5, 16, icon_color, h_sw, true)

	# Stem + pedestal base
	draw_line(Vector2(c.x, cup_bot - 1.0), Vector2(c.x, c.y + r * 0.62), icon_color, maxf(2.2, sw * 1.25), true)
	var base_rect := Rect2(c.x - r * 0.46, c.y + r * 0.58, r * 0.92, maxf(2.4, r * 0.24))
	_draw_rounded_rect(base_rect, maxf(1.2, r * 0.12), icon_color)

	# Subtle gleam highlight on cup
	var gleam_col := Color(1.0, 1.0, 1.0, 0.35)
	draw_line(
		Vector2(c.x - cup_w * 0.52, rim_y + r * 0.20),
		Vector2(c.x - cup_w * 0.46, rim_y + r * 0.52),
		gleam_col,
		maxf(1.2, sw * 0.6),
		true
	)


func _draw_streak_flame(c: Vector2, r: float) -> void:
	# Warm layered storybook flame silhouette
	var outer := PackedVector2Array([
		c + Vector2(0.0, -r * 0.96),
		c + Vector2(r * 0.28, -r * 0.58),
		c + Vector2(r * 0.62, -r * 0.14),
		c + Vector2(r * 0.68, r * 0.28),
		c + Vector2(r * 0.52, r * 0.66),
		c + Vector2(r * 0.22, r * 0.86),
		c + Vector2(-r * 0.18, r * 0.86),
		c + Vector2(-r * 0.54, r * 0.64),
		c + Vector2(-r * 0.68, r * 0.24),
		c + Vector2(-r * 0.54, -r * 0.22),
		c + Vector2(-r * 0.30, -r * 0.44),
		c + Vector2(-r * 0.22, -r * 0.18),
		c + Vector2(-r * 0.08, -r * 0.56),
	])
	_draw_safe_polygon(outer, icon_color)

	# Glowing inner core
	var inner_col := icon_color.lightened(0.55)
	if icon_color.get_luminance() > 0.78:
		inner_col = Color(1.0, 0.96, 0.84, 0.72)
	var inner := PackedVector2Array([
		c + Vector2(r * 0.04, -r * 0.16),
		c + Vector2(r * 0.28, r * 0.18),
		c + Vector2(r * 0.28, r * 0.54),
		c + Vector2(0.0, r * 0.72),
		c + Vector2(-r * 0.26, r * 0.52),
		c + Vector2(-r * 0.24, r * 0.16),
	])
	_draw_safe_polygon(inner, inner_col)


func _draw_xp_star(c: Vector2, r: float) -> void:
	# Plump friendly 5-point star
	var pts := PackedVector2Array()
	var outer_r := r * 0.94
	var inner_r := r * 0.45
	for i in range(10):
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var rad := outer_r if (i % 2 == 0) else inner_r
		pts.append(c + Vector2(cos(a) * rad, sin(a) * rad))
	_draw_safe_polygon(pts, icon_color)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, icon_color, 1.0, true)


func _draw_gems_diamond(c: Vector2, r: float, sw: float) -> void:
	# Faceted storybook gemstone
	var top_l := c + Vector2(-r * 0.46, -r * 0.74)
	var top_r := c + Vector2(r * 0.46, -r * 0.74)
	var mid_r := c + Vector2(r * 0.88, -r * 0.18)
	var bot := c + Vector2(0.0, r * 0.86)
	var mid_l := c + Vector2(-r * 0.88, -r * 0.18)

	var body := PackedVector2Array([top_l, top_r, mid_r, bot, mid_l])
	draw_colored_polygon(body, icon_color)

	# Upper-left highlight facet
	var top_hl := PackedVector2Array([top_l, c + Vector2(0.0, -r * 0.74), c + Vector2(-r * 0.28, -r * 0.18), mid_l])
	draw_colored_polygon(top_hl, Color(1.0, 1.0, 1.0, 0.22))

	# Crisp internal facet lines
	var facet_col := Color(1.0, 1.0, 1.0, 0.52)
	var fw := maxf(1.0, sw * 0.55)
	draw_line(mid_l, mid_r, facet_col, fw, true)
	var f_l := c + Vector2(-r * 0.30, -r * 0.18)
	var f_r := c + Vector2(r * 0.30, -r * 0.18)
	draw_line(top_l, f_l, facet_col, fw, true)
	draw_line(top_r, f_r, facet_col, fw, true)
	draw_line(f_l, bot, facet_col, fw, true)
	draw_line(f_r, bot, facet_col, fw, true)


func _draw_sound(c: Vector2, r: float, sw: float, active: bool) -> void:
	var shift_x := -r * 0.14 if active else -r * 0.16
	var sc := c + Vector2(shift_x, 0.0)
	var cone := PackedVector2Array([
		sc + Vector2(-r * 0.68, -r * 0.28),
		sc + Vector2(-r * 0.26, -r * 0.28),
		sc + Vector2(r * 0.24, -r * 0.70),
		sc + Vector2(r * 0.24, r * 0.70),
		sc + Vector2(-r * 0.26, r * 0.28),
		sc + Vector2(-r * 0.68, r * 0.28),
	])
	draw_colored_polygon(cone, icon_color)

	if active:
		var arc_origin := sc + Vector2(r * 0.28, 0.0)
		draw_arc(arc_origin, r * 0.36, -0.78, 0.78, 16, icon_color, sw, true)
		draw_arc(arc_origin, r * 0.66, -0.82, 0.82, 20, icon_color, sw, true)
	else:
		var xc := sc + Vector2(r * 0.68, 0.0)
		var xr := r * 0.30
		draw_line(xc + Vector2(-xr, -xr), xc + Vector2(xr, xr), icon_color, sw, true)
		draw_line(xc + Vector2(xr, -xr), xc + Vector2(-xr, xr), icon_color, sw, true)


func _draw_lock(c: Vector2, r: float, sw: float) -> void:
	# U-shaped shackle arch
	var shackle_r := r * 0.38
	var shackle_c := c + Vector2(0.0, -r * 0.34)
	draw_arc(shackle_c, shackle_r, PI, TAU, 20, icon_color, sw, true)
	draw_line(
		shackle_c + Vector2(-shackle_r, 0.0),
		c + Vector2(-shackle_r, -r * 0.04),
		icon_color,
		sw,
		true
	)
	draw_line(
		shackle_c + Vector2(shackle_r, 0.0),
		c + Vector2(shackle_r, -r * 0.04),
		icon_color,
		sw,
		true
	)

	# Rounded rectangular lock body
	var body_r := Rect2(c.x - r * 0.66, c.y - r * 0.08, r * 1.32, r * 0.94)
	_draw_rounded_rect(body_r, r * 0.24, icon_color)

	# Keyhole dot + slot
	var kh_col := UITheme.TEXT_DARK if icon_color.get_luminance() > 0.72 else UITheme.BG_SURFACE
	var kh_c := Vector2(c.x, body_r.position.y + body_r.size.y * 0.42)
	draw_circle(kh_c, maxf(1.5, r * 0.14), kh_col)
	draw_line(kh_c, kh_c + Vector2(0.0, r * 0.26), kh_col, maxf(1.4, sw * 0.75), true)


func _draw_check_circle(c: Vector2, r: float, sw: float) -> void:
	draw_circle(c, r * 0.90, icon_color)
	var tick_col := UITheme.TEXT_DARK if icon_color.get_luminance() > 0.72 else Color.WHITE
	var p1 := c + Vector2(-r * 0.42, r * 0.04)
	var p2 := c + Vector2(-r * 0.10, r * 0.36)
	var p3 := c + Vector2(r * 0.46, -r * 0.32)
	draw_polyline(PackedVector2Array([p1, p2, p3]), tick_col, maxf(2.0, sw * 1.15), true)
	draw_circle(p2, maxf(1.0, sw * 0.48), tick_col)


func _draw_settings_gear(c: Vector2, r: float, sw: float) -> void:
	# Truly hollow cogwheel ring + 8 crisp evenly spaced teeth
	var ring_r := r * 0.52
	var ring_w := maxf(2.2, r * 0.30)
	draw_arc(c, ring_r, 0.0, TAU, 32, icon_color, ring_w, true)

	var tooth_in := r * 0.56
	var tooth_out := r * 0.90
	var tooth_half_w := r * 0.15
	for i in range(8):
		var a := float(i) * TAU / 8.0
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var q := PackedVector2Array([
			c + dir * tooth_in - perp * tooth_half_w,
			c + dir * tooth_out - perp * (tooth_half_w * 0.82),
			c + dir * tooth_out + perp * (tooth_half_w * 0.82),
			c + dir * tooth_in + perp * tooth_half_w,
		])
		draw_colored_polygon(q, icon_color)
	# Ensure crisp outer edge smoothing
	var _unused := sw


func _draw_play_triangle(c: Vector2, r: float) -> void:
	# Optically centered play triangle with smooth rounded corners
	var oc := c + Vector2(r * 0.08, 0.0)
	var verts: Array[Vector2] = [
		oc + Vector2(-r * 0.62, -r * 0.78),
		oc + Vector2(r * 0.80, 0.0),
		oc + Vector2(-r * 0.62, r * 0.78),
	]
	var pts := PackedVector2Array()
	var corner_blend := 0.18
	for i in range(3):
		var prev_v: Vector2 = verts[(i + 2) % 3]
		var cur_v: Vector2 = verts[i]
		var next_v: Vector2 = verts[(i + 1) % 3]
		var p_start := cur_v.lerp(prev_v, corner_blend)
		var p_end := cur_v.lerp(next_v, corner_blend)
		for s in range(6):
			var t := float(s) / 5.0
			var omt := 1.0 - t
			pts.append(omt * omt * p_start + 2.0 * omt * t * cur_v + t * t * p_end)
	_draw_safe_polygon(pts, icon_color)


func _draw_tilted_ellipse(center: Vector2, rx: float, ry: float, angle: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var ca := cos(angle)
	var sa := sin(angle)
	for i in range(20):
		var t := TAU * float(i) / 20.0
		var lx := cos(t) * rx
		var ly := sin(t) * ry
		pts.append(center + Vector2(lx * ca - ly * sa, lx * sa + ly * ca))
	draw_colored_polygon(pts, color)


func _draw_sparkle_star(center: Vector2, rad: float, color: Color) -> void:
	# Smooth concave 4-point storybook sparkle
	var pts := PackedVector2Array()
	var steps_per_quad := 6
	for q in range(4):
		var a0 := float(q) * PI * 0.5
		var a1 := float(q + 1) * PI * 0.5
		var p0 := center + Vector2(cos(a0), sin(a0)) * rad
		var p1 := center + Vector2(cos(a1), sin(a1)) * rad
		var ctrl := center + Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * (rad * 0.14)
		for s in range(steps_per_quad):
			var t := float(s) / float(steps_per_quad)
			var omt := 1.0 - t
			pts.append(omt * omt * p0 + 2.0 * omt * t * ctrl + t * t * p1)
	draw_colored_polygon(pts, color)


func _draw_rounded_rect(rect: Rect2, radius: float, color: Color) -> void:
	var cr := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
	var pts := PackedVector2Array()
	var corners: Array[Vector2] = [
		Vector2(rect.end.x - cr, rect.position.y + cr),
		Vector2(rect.end.x - cr, rect.end.y - cr),
		Vector2(rect.position.x + cr, rect.end.y - cr),
		Vector2(rect.position.x + cr, rect.position.y + cr),
	]
	var starts: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
	for idx in range(4):
		var cc: Vector2 = corners[idx]
		var st: float = starts[idx]
		for s in range(6):
			var a := st + (PI * 0.5) * float(s) / 5.0
			pts.append(cc + Vector2(cos(a) * cr, sin(a) * cr))
	_draw_safe_polygon(pts, color)


func _draw_safe_polygon(raw_pts: PackedVector2Array, color: Color) -> void:
	var clean := PackedVector2Array()
	for pt in raw_pts:
		if clean.is_empty() or clean[clean.size() - 1].distance_squared_to(pt) > 0.0025:
			clean.append(pt)
	while clean.size() >= 2 and clean[0].distance_squared_to(clean[clean.size() - 1]) <= 0.0025:
		clean.remove_at(clean.size() - 1)
	if clean.size() >= 3:
		draw_colored_polygon(clean, color)
