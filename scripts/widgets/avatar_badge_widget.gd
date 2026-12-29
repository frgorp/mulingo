class_name AvatarBadgeWidget
extends Control

# Circular storybook avatar portrait medallion for Mulingo profiles & HUD.
# - "pip" & "bramble": cleanly framed circular portraits from hand-painted mascot art.
# - "coro" (owl), "lulu" (seagull), "momo" (twilight moon): warm vector emblems.
# - Fallback: clean colored medallion with bold display monogram.

@export var avatar_id: String = "pip"
@export var badge_size: float = 36.0

const _PORTRAIT_SPECS := {
	"pip": {
		"path": "res://assets/mascot/pip_idle.png",
		"bg": Color("#FCEEE9"),
		"ring": Color("#C84B4B"),
		"crop": Rect2(0.18, 0.00, 0.74, 0.74),
	},
	"bramble": {
		"path": "res://assets/mascot/bramble_idle.png",
		"bg": Color("#EAF4EC"),
		"ring": Color("#5A9367"),
		"crop": Rect2(0.10, 0.01, 0.80, 0.80),
	},
	"sootie": {
		"path": "res://assets/mascot/sootie_idle.png",
		"bg": Color("#F1ECF8"),
		"ring": Color("#6D5B8F"),
		"crop": Rect2(0.06, 0.04, 0.88, 0.88),
	},
	"ember": {
		"path": "res://assets/mascot/ember_idle.png",
		"bg": Color("#FDF0E4"),
		"ring": Color("#D97E4A"),
		"crop": Rect2(0.08, 0.04, 0.84, 0.84),
	},
	"mochi": {
		"path": "res://assets/mascot/mochi_idle.png",
		"bg": Color("#E9F4F2"),
		"ring": Color("#4A9894"),
		"crop": Rect2(0.08, 0.02, 0.84, 0.84),
	},
	"koda": {
		"path": "res://assets/mascot/koda_idle.png",
		"bg": Color("#EBF3F8"),
		"ring": Color("#4E89AE"),
		"crop": Rect2(0.08, 0.02, 0.84, 0.84),
	},
}

static var _portrait_cache: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(badge_size, badge_size)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(badge_size, badge_size)


func set_avatar(p_avatar_id: String, p_badge_size: float = 36.0) -> void:
	avatar_id = p_avatar_id.strip_edges().to_lower()
	if avatar_id.is_empty():
		avatar_id = "pip"
	badge_size = maxf(16.0, p_badge_size)
	custom_minimum_size = Vector2(badge_size, badge_size)
	queue_redraw()


static func _get_circular_portrait(aid: String) -> Texture2D:
	if _portrait_cache.has(aid):
		return _portrait_cache[aid] as Texture2D

	if not _PORTRAIT_SPECS.has(aid):
		return null

	var spec: Dictionary = _PORTRAIT_SPECS[aid]
	var res_path: String = spec["path"]
	if not ResourceLoader.exists(res_path):
		return null

	var tex := load(res_path) as Texture2D
	if tex == null:
		return null

	var src := tex.get_image()
	if src == null or src.is_empty():
		_portrait_cache[aid] = tex
		return tex

	if src.is_compressed():
		src.decompress()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)

	var sw := src.get_width()
	var sh := src.get_height()
	var crop_norm: Rect2 = spec["crop"]
	var rx := clampi(int(round(crop_norm.position.x * float(sw))), 0, maxi(0, sw - 2))
	var ry := clampi(int(round(crop_norm.position.y * float(sh))), 0, maxi(0, sh - 2))
	var rw := clampi(int(round(crop_norm.size.x * float(sw))), 2, sw - rx)
	var rh := clampi(int(round(crop_norm.size.y * float(sh))), 2, sh - ry)
	var side := mini(rw, rh)
	var cropped := src.get_region(Rect2i(rx, ry, side, side))

	# Normalize to crisp 128x128 medallion texture with smooth circular alpha clip
	var out_side := 128
	cropped.resize(out_side, out_side, Image.INTERPOLATE_LANCZOS)
	var bg_col: Color = spec["bg"]
	var out_img := Image.create(out_side, out_side, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(out_side) * 0.5 - 0.5, float(out_side) * 0.5 - 0.5)
	var rad := float(out_side) * 0.5 - 1.0

	for y in range(out_side):
		for x in range(out_side):
			var d := Vector2(float(x), float(y)).distance_to(center)
			if d > rad + 1.0:
				out_img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var mask_a := clampf(rad + 0.5 - d, 0.0, 1.0)
			var fg := cropped.get_pixel(x, y)
			var blended := Color(
				lerpf(bg_col.r, fg.r, fg.a),
				lerpf(bg_col.g, fg.g, fg.a),
				lerpf(bg_col.b, fg.b, fg.a),
				mask_a
			)
			out_img.set_pixel(x, y, blended)

	var masked_tex := ImageTexture.create_from_image(out_img)
	if masked_tex != null:
		_portrait_cache[aid] = masked_tex
		return masked_tex

	_portrait_cache[aid] = tex
	return tex


func _draw() -> void:
	var side := minf(size.x, size.y)
	if side <= 1.0:
		side = badge_size
	var c := size * 0.5
	if size.x <= 1.0 or size.y <= 1.0:
		c = Vector2(badge_size * 0.5, badge_size * 0.5)

	var r := side * 0.46
	var ring_w := clampf(side * 0.055, 1.8, 2.8)

	# Subtle warm drop shadow beneath medallion
	draw_circle(c + Vector2(0.0, maxf(1.0, side * 0.035)), r, Color(0.24, 0.18, 0.12, 0.11))

	if _PORTRAIT_SPECS.has(avatar_id):
		var spec: Dictionary = _PORTRAIT_SPECS[avatar_id]
		var ring_col: Color = spec["ring"]
		var bg_col: Color = spec["bg"]
		draw_circle(c, r, bg_col)
		var portrait := _get_circular_portrait(avatar_id)
		if portrait != null:
			var draw_r := r - ring_w * 0.35
			draw_texture_rect(
				portrait,
				Rect2(c.x - draw_r, c.y - draw_r, draw_r * 2.0, draw_r * 2.0),
				false
			)
		else:
			_draw_monogram_emblem(c, r, ring_col, avatar_id.substr(0, 1).to_upper())
		# Crisp inner cream highlight + warm accent ring
		draw_arc(c, r - ring_w * 0.5, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.72), maxf(1.0, ring_w * 0.55), true)
		draw_arc(c, r, 0.0, TAU, 40, ring_col, ring_w, true)
		return

	match avatar_id:
		"coro":
			_draw_coro_owl(c, r, ring_w)
		"lulu":
			_draw_lulu_seagull(c, r, ring_w)
		"momo":
			_draw_momo_twilight(c, r, ring_w)
		_:
			var accent := _lookup_accent_color(avatar_id)
			var letter := avatar_id.substr(0, 1).to_upper() if not avatar_id.is_empty() else "M"
			_draw_monogram_emblem(c, r, accent, letter)
			draw_arc(c, r - ring_w * 0.45, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.65), maxf(1.0, ring_w * 0.5), true)
			draw_arc(c, r, 0.0, TAU, 40, accent, ring_w, true)


func _draw_coro_owl(c: Vector2, r: float, ring_w: float) -> void:
	# Coro Bakery Owl — warm terracotta & honey gold
	var accent := UITheme.ORANGE
	draw_circle(c, r, Color("#FDF1E5"))

	# Round feathered owl body/head + little ear tufts
	var head_c := c + Vector2(0.0, r * 0.08)
	var head_r := r * 0.62
	var ear_l := PackedVector2Array([
		head_c + Vector2(-head_r * 0.85, -head_r * 0.35),
		head_c + Vector2(-head_r * 0.78, -head_r * 1.10),
		head_c + Vector2(-head_r * 0.20, -head_r * 0.78),
	])
	var ear_r := PackedVector2Array([
		head_c + Vector2(head_r * 0.85, -head_r * 0.35),
		head_c + Vector2(head_r * 0.78, -head_r * 1.10),
		head_c + Vector2(head_r * 0.20, -head_r * 0.78),
	])
	draw_colored_polygon(ear_l, accent)
	draw_colored_polygon(ear_r, accent)
	draw_circle(head_c, head_r, accent)

	# Soft cream facial disc around eyes
	var eye_dx := head_r * 0.36
	var eye_y := head_c.y - head_r * 0.06
	draw_circle(Vector2(head_c.x - eye_dx, eye_y), head_r * 0.36, Color("#FFF7E8"))
	draw_circle(Vector2(head_c.x + eye_dx, eye_y), head_r * 0.36, Color("#FFF7E8"))

	# Warm espresso eyes + bright catchlights
	draw_circle(Vector2(head_c.x - eye_dx, eye_y), head_r * 0.19, UITheme.TEXT_DARK)
	draw_circle(Vector2(head_c.x + eye_dx, eye_y), head_r * 0.19, UITheme.TEXT_DARK)
	var gleam_r := maxf(1.0, head_r * 0.07)
	draw_circle(Vector2(head_c.x - eye_dx - head_r * 0.06, eye_y - head_r * 0.06), gleam_r, Color.WHITE)
	draw_circle(Vector2(head_c.x + eye_dx - head_r * 0.06, eye_y - head_r * 0.06), gleam_r, Color.WHITE)

	# Honey gold beak
	var beak := PackedVector2Array([
		Vector2(head_c.x, eye_y + head_r * 0.06),
		Vector2(head_c.x + head_r * 0.16, eye_y + head_r * 0.24),
		Vector2(head_c.x, eye_y + head_r * 0.44),
		Vector2(head_c.x - head_r * 0.16, eye_y + head_r * 0.24),
	])
	draw_colored_polygon(beak, UITheme.YELLOW)

	draw_arc(c, r - ring_w * 0.45, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.65), maxf(1.0, ring_w * 0.5), true)
	draw_arc(c, r, 0.0, TAU, 40, accent, ring_w, true)


func _draw_lulu_seagull(c: Vector2, r: float, ring_w: float) -> void:
	# Lulu Sea Gull — Koriko seaside sky blue & crisp storybook seagull
	var accent := UITheme.BLUE
	draw_circle(c, r, Color("#C6E2F5"))

	# Gentle deep seaside wave in lower third
	var wave_pts := PackedVector2Array()
	for i in range(17):
		var a := 0.16 * PI + float(i) * (0.68 * PI) / 16.0
		wave_pts.append(c + Vector2(cos(a) * r * 0.94, sin(a) * r * 0.94))
	wave_pts.append(c + Vector2(-r * 0.78, r * 0.34))
	wave_pts.append(c + Vector2(0.0, r * 0.26))
	wave_pts.append(c + Vector2(r * 0.78, r * 0.34))
	draw_colored_polygon(wave_pts, Color("#4E89AE"))

	# Charming perched/gliding white gull silhouette with coastal slate-blue wing
	var body_c := c + Vector2(-r * 0.06, r * 0.14)
	_draw_ellipse_poly(body_c, r * 0.42, r * 0.28, UITheme.BG_SURFACE)

	var wing := PackedVector2Array([
		body_c + Vector2(-r * 0.44, -r * 0.04),
		body_c + Vector2(-r * 0.02, -r * 0.16),
		body_c + Vector2(r * 0.14, r * 0.06),
		body_c + Vector2(-r * 0.30, r * 0.14),
	])
	draw_colored_polygon(wing, Color("#6C9FC0"))

	# Friendly round white head + honey-gold beak + cheerful dark eye
	var head_c := c + Vector2(r * 0.18, -r * 0.16)
	draw_circle(head_c, r * 0.28, UITheme.BG_SURFACE)
	var beak := PackedVector2Array([
		head_c + Vector2(r * 0.20, -r * 0.08),
		head_c + Vector2(r * 0.54, r * 0.01),
		head_c + Vector2(r * 0.18, r * 0.10),
	])
	draw_colored_polygon(beak, UITheme.YELLOW)
	draw_circle(head_c + Vector2(r * 0.07, -r * 0.04), maxf(1.4, r * 0.08), UITheme.TEXT_DARK)
	draw_circle(head_c + Vector2(r * 0.04, -r * 0.07), maxf(0.8, r * 0.03), Color.WHITE)

	draw_arc(c, r - ring_w * 0.45, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.65), maxf(1.0, ring_w * 0.5), true)
	draw_arc(c, r, 0.0, TAU, 40, accent, ring_w, true)


func _draw_momo_twilight(c: Vector2, r: float, ring_w: float) -> void:
	# Momo Twilight — dreamy Kiki indigo-plum sky with honey-gold crescent moon & stars
	var accent := UITheme.PURPLE
	var night_bg := Color("#544375")
	draw_circle(c, r, night_bg)

	# Smooth crescent moon constructed via outer & inner arcs
	var moon_c := c + Vector2(-r * 0.06, r * 0.02)
	var moon_r := r * 0.54
	var cut_c := moon_c + Vector2(r * 0.24, -r * 0.12)
	var cut_r := r * 0.44
	draw_circle(moon_c, moon_r, Color("#F6CC6B"))
	draw_circle(cut_c, cut_r, night_bg)

	# Twinkling cream-gold stars
	_draw_mini_star(c + Vector2(r * 0.38, -r * 0.32), r * 0.18, Color("#FFF6D6"))
	_draw_mini_star(c + Vector2(r * 0.48, r * 0.14), r * 0.11, Color("#FFF6D6"))
	draw_circle(c + Vector2(-r * 0.44, -r * 0.38), maxf(1.0, r * 0.055), Color("#FFF6D6"))

	draw_arc(c, r - ring_w * 0.45, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.45), maxf(1.0, ring_w * 0.5), true)
	draw_arc(c, r, 0.0, TAU, 40, accent.lightened(0.18), ring_w, true)


func _draw_monogram_emblem(c: Vector2, r: float, accent: Color, letter: String) -> void:
	draw_circle(c, r, accent.lerp(UITheme.BG_SURFACE, 0.80))
	var font := UITheme.get_display_font()
	var font_sz := maxi(10, int(round(r * 1.05)))
	var text_sz := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, font_sz)
	var baseline := Vector2(c.x - text_sz.x * 0.5, c.y + font.get_ascent(font_sz) * 0.36)
	draw_string(font, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, accent.darkened(0.16))


func _draw_ellipse_poly(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw_mini_star(center: Vector2, rad: float, color: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -rad),
		center + Vector2(rad * 0.26, -rad * 0.26),
		center + Vector2(rad, 0.0),
		center + Vector2(rad * 0.26, rad * 0.26),
		center + Vector2(0.0, rad),
		center + Vector2(-rad * 0.26, rad * 0.26),
		center + Vector2(-rad, 0.0),
		center + Vector2(-rad * 0.26, -rad * 0.26),
	])
	draw_colored_polygon(pts, color)


func _lookup_accent_color(aid: String) -> Color:
	var fallback_colors := {
		"pip": UITheme.RED,
		"bramble": UITheme.GREEN,
		"coro": UITheme.ORANGE,
		"lulu": UITheme.BLUE,
		"momo": UITheme.PURPLE,
	}
	if fallback_colors.has(aid):
		return fallback_colors[aid] as Color
	if is_inside_tree():
		var app_state := get_node_or_null("/root/AppState")
		if app_state != null and app_state.has_method("get_avatar_info"):
			var info: Dictionary = app_state.call("get_avatar_info", aid)
			if info.has("color") and info["color"] is Color:
				return info["color"] as Color
	var palette: Array[Color] = [UITheme.TEAL, UITheme.ROSE, UITheme.BLUE, UITheme.GREEN, UITheme.ORANGE, UITheme.PURPLE]
	return palette[absi(aid.hash()) % palette.size()]
