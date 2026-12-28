class_name InstrumentIconWidget
extends Control

# Crisp Duolingo-flag-style miniature instrument icon drawn procedurally!
# Supports: piano, guitar, violin, cello, voice

@export var instrument_id: String = MusicTheory.INSTRUMENT_PIANO


func _ready() -> void:
	custom_minimum_size = Vector2(34, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_instrument(inst_id: String) -> void:
	instrument_id = inst_id
	queue_redraw()


func _draw() -> void:
	var info: Dictionary = MusicTheory.INSTRUMENTS.get(instrument_id, MusicTheory.INSTRUMENTS[MusicTheory.INSTRUMENT_PIANO])
	var bg_col: Color = info["color"]
	var border_col: Color = info["accent"]

	# Flag-style rounded pill rectangle
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, bg_col, true)
	draw_rect(r, border_col, false, 2.0)

	var cx := size.x * 0.5
	var cy := size.y * 0.5

	if instrument_id == MusicTheory.INSTRUMENT_PIANO:
		# Mini white/black keyboard
		var kw := size.x - 8.0
		var kh := size.y - 8.0
		var kx := 4.0
		var ky := 4.0
		draw_rect(Rect2(kx, ky, kw, kh), Color.WHITE, true)
		var step := kw / 5.0
		for i in range(1, 5):
			draw_line(Vector2(kx + float(i) * step, ky), Vector2(kx + float(i) * step, ky + kh), Color("#B8C5DA"), 1.0)
		for b_i in [0, 1, 3]:
			draw_rect(Rect2(kx + (float(b_i) + 0.65) * step, ky, step * 0.68, kh * 0.58), Color("#232B3A"), true)
	elif instrument_id == MusicTheory.INSTRUMENT_GUITAR:
		# Angled mini acoustic guitar silhouette
		draw_line(Vector2(cx - 8.0, cy + 7.0), Vector2(cx + 10.0, cy - 7.0), Color("#4A2C16"), 2.6)
		draw_circle(Vector2(cx - 5.0, cy + 4.0), 5.2, Color("#FFF4E0"))
		draw_circle(Vector2(cx - 1.0, cy + 1.0), 3.8, Color("#FFF4E0"))
		draw_circle(Vector2(cx - 4.0, cy + 3.0), 1.8, Color("#4A2C16"))
	elif instrument_id == MusicTheory.INSTRUMENT_UKULELE:
		# Cute compact island ukulele silhouette
		draw_line(Vector2(cx - 6.0, cy + 5.0), Vector2(cx + 9.0, cy - 6.0), Color("#5A3018"), 2.2)
		draw_circle(Vector2(cx - 4.0, cy + 3.5), 4.6, Color("#FFE8B6"))
		draw_circle(Vector2(cx - 0.5, cy + 0.8), 3.2, Color("#FFE8B6"))
		draw_circle(Vector2(cx - 3.0, cy + 2.8), 1.5, Color("#5A3018"))
		draw_circle(Vector2(cx + 9.5, cy - 6.5), 2.0, Color("#5A3018"))
	elif instrument_id == MusicTheory.INSTRUMENT_VIOLIN:
		# Mini violin + diagonal bow
		draw_line(Vector2(cx - 10.0, cy - 6.0), Vector2(cx + 10.0, cy + 6.0), Color("#FFF3D1"), 1.6)
		draw_line(Vector2(cx, cy - 9.0), Vector2(cx, cy + 8.0), Color("#3D1E1E"), 2.2)
		draw_circle(Vector2(cx, cy + 3.5), 4.6, Color("#FFE2D6"))
		draw_circle(Vector2(cx, cy - 1.5), 3.4, Color("#FFE2D6"))
		draw_line(Vector2(cx - 2.0, cy + 2.5), Vector2(cx + 2.0, cy + 2.5), Color("#3D1E1E"), 1.2)
	elif instrument_id == MusicTheory.INSTRUMENT_CELLO:
		# Larger deep cello + endpin
		draw_line(Vector2(cx, cy - 9.0), Vector2(cx, cy + 10.0), Color("#2B1A4A"), 2.4)
		draw_circle(Vector2(cx, cy + 2.5), 5.6, Color("#F3EAFF"))
		draw_circle(Vector2(cx, cy - 2.8), 4.2, Color("#F3EAFF"))
		draw_line(Vector2(cx - 2.5, cy + 2.0), Vector2(cx + 2.5, cy + 2.0), Color("#2B1A4A"), 1.5)
	elif instrument_id == MusicTheory.INSTRUMENT_FLUTE:
		# Sleek silver concert flute tube + keys
		draw_line(Vector2(cx - 12.0, cy + 2.0), Vector2(cx + 12.0, cy - 3.0), Color("#EDF4FA"), 3.2)
		for k in [-5.0, 0.0, 5.0]:
			draw_circle(Vector2(cx + k, cy - k * 0.2), 1.6, Color("#3C6C84"))
	elif instrument_id == MusicTheory.INSTRUMENT_DIZI:
		# Golden Chinese bamboo Dizi flute + crimson silk tassel
		draw_line(Vector2(cx - 12.0, cy + 1.0), Vector2(cx + 11.0, cy - 3.0), Color("#F6DC9B"), 3.4)
		for k in [-4.0, 1.0, 6.0]:
			draw_circle(Vector2(cx + k, cy - k * 0.17 - 0.5), 1.4, Color("#6E4414"))
		draw_line(Vector2(cx - 10.0, cy + 2.0), Vector2(cx - 10.0, cy + 8.5), Color("#C84B4B"), 2.0)
	elif instrument_id == MusicTheory.INSTRUMENT_TRUMPET:
		# Golden brass trumpet bell + 3 valves
		draw_line(Vector2(cx - 11.0, cy + 1.0), Vector2(cx + 6.0, cy + 1.0), Color("#FFF1B8"), 2.6)
		var bell := PackedVector2Array([
			Vector2(cx + 4.0, cy - 0.5),
			Vector2(cx + 12.0, cy - 6.0),
			Vector2(cx + 12.0, cy + 7.5),
			Vector2(cx + 4.0, cy + 2.5),
		])
		draw_colored_polygon(bell, Color("#FFF1B8"))
		for vx in [-4.0, -1.0, 2.0]:
			draw_line(Vector2(cx + vx, cy - 4.5), Vector2(cx + vx, cy + 4.5), Color("#7D4E08"), 1.6)
	else:
		# Singing microphone icon
		draw_circle(Vector2(cx, cy - 3.0), 4.5, Color.WHITE)
		draw_line(Vector2(cx - 4.0, cy - 3.0), Vector2(cx + 4.0, cy - 3.0), Color("#9B5DE5"), 1.2)
		draw_arc(Vector2(cx, cy - 1.0), 6.2, 0.15 * PI, 0.85 * PI, 12, Color.WHITE, 1.8)
		draw_line(Vector2(cx, cy + 5.0), Vector2(cx, cy + 8.5), Color.WHITE, 1.8)
		draw_line(Vector2(cx - 4.0, cy + 8.5), Vector2(cx + 4.0, cy + 8.5), Color.WHITE, 1.8)
