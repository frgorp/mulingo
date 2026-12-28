class_name SheetMusicScanner
extends RefCounted

# Offline Optical Music Recognition (OMR) Sheet Music Photo Scanner & Imported Song Storage!
# Scans PNG/JPG/WEBP sheet music photos directly in pure GDScript:
#   1. Adaptive grayscale luminance thresholding (handles warm/uneven phone camera lighting)
#   2. Horizontal ink-projection staff-line detection (clusters of 5 evenly spaced lines)
#   3. Staff-line suppression + connected-component notehead blob detection
#   4. Diatonic staff-step -> MIDI pitch mapping (Treble or Bass clef + Key signature)
#   5. Saves verified songs to user://imported_songs.json so they appear in the Global Songbook!

const IMPORTED_PATH := "user://imported_songs.json"

# Key signature accidental adjustments by diatonic letter (0=C, 1=D, 2=E, 3=F, 4=G, 5=A, 6=B)
const KEY_SIGNATURES := {
	"C": {"label": "C Major / A Minor (0)", "adj": [0, 0, 0, 0, 0, 0, 0]},
	"G": {"label": "G Major / E Minor (1# F#)", "adj": [0, 0, 0, 1, 0, 0, 0]},
	"D": {"label": "D Major / B Minor (2# F#, C#)", "adj": [1, 0, 0, 1, 0, 0, 0]},
	"F": {"label": "F Major / D Minor (1b Bb)", "adj": [0, 0, 0, 0, 0, 0, -1]},
	"Bb": {"label": "Bb Major / G Minor (2b Bb, Eb)", "adj": [0, 0, -1, 0, 0, 0, -1]},
}

const DIATONIC_SEMITONES := [0, 2, 4, 5, 7, 9, 11]


static func scan_image_file(file_path: String, clef: String = "treble", key_sig: String = "C") -> Dictionary:
	var img := Image.new()
	var err := img.load(file_path)
	if err != OK or img.is_empty():
		return {
			"ok": false,
			"error": "Could not load image file (use PNG, JPG, or WEBP).",
			"notes": [],
			"staves_found": 0,
			"overlay_image": null,
		}
	return scan_image(img, clef, key_sig)


static func scan_image(src_img: Image, clef: String = "treble", key_sig: String = "C") -> Dictionary:
	var img := src_img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)

	# Normalize to comfortable processing resolution (max 960px wide for snappy scanning)
	var orig_w := img.get_width()
	var orig_h := img.get_height()
	if orig_w > 960:
		var scale := 960.0 / float(orig_w)
		img.resize(960, maxi(64, int(round(float(orig_h) * scale))), Image.INTERPOLATE_BILINEAR)

	var w := img.get_width()
	var h := img.get_height()
	if w < 40 or h < 40:
		return {"ok": false, "error": "Image is too small to scan.", "notes": [], "staves_found": 0, "overlay_image": img}

	# Step 1: Luminance map + adaptive threshold (mean - 0.18 * spread, clamped nicely)
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	var lum_sum := 0.0
	var lum_min := 1.0
	var lum_max := 0.0
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var l := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			lum[y * w + x] = l
			lum_sum += l
			if l < lum_min:
				lum_min = l
			if l > lum_max:
				lum_max = l

	var mean_l := lum_sum / float(w * h)
	var thresh := clampf(minf(mean_l * 0.78, lum_min + (lum_max - lum_min) * 0.52), 0.22, 0.72)

	var dark := PackedByteArray()
	dark.resize(w * h)
	var row_counts := PackedInt32Array()
	row_counts.resize(h)

	for y in range(h):
		var rc := 0
		var row_off := y * w
		for x in range(w):
			if lum[row_off + x] < thresh:
				dark[row_off + x] = 1
				rc += 1
		row_counts[y] = rc

	# Step 2: Detect horizontal staff lines (rows with high horizontal ink coverage)
	var line_thresh := int(float(w) * 0.34)
	var staff_line_ys: Array[float] = []
	var y_idx := 0
	while y_idx < h:
		if row_counts[y_idx] >= line_thresh:
			var run_start := y_idx
			while y_idx < h and row_counts[y_idx] >= line_thresh:
				y_idx += 1
			var run_end := y_idx - 1
			var run_h := run_end - run_start + 1
			if run_h <= maxi(6, int(float(h) * 0.025)):
				staff_line_ys.append(float(run_start + run_end) * 0.5)
		else:
			y_idx += 1

	# Cluster detected lines into 5-line musical staves
	var staves: Array[Dictionary] = []
	var li := 0
	while li + 4 < staff_line_ys.size():
		var g0 := staff_line_ys[li + 1] - staff_line_ys[li]
		var g1 := staff_line_ys[li + 2] - staff_line_ys[li + 1]
		var g2 := staff_line_ys[li + 3] - staff_line_ys[li + 2]
		var g3 := staff_line_ys[li + 4] - staff_line_ys[li + 3]
		var avg_gap := (g0 + g1 + g2 + g3) * 0.25
		if avg_gap >= 4.0 and avg_gap <= float(h) * 0.14:
			var max_dev := maxf(maxf(absf(g0 - avg_gap), absf(g1 - avg_gap)), maxf(absf(g2 - avg_gap), absf(g3 - avg_gap)))
			if max_dev <= maxf(2.5, avg_gap * 0.32):
				staves.append({
					"top_y": staff_line_ys[li],
					"bottom_y": staff_line_ys[li + 4],
					"gap": avg_gap,
					"lines": [
						staff_line_ys[li],
						staff_line_ys[li + 1],
						staff_line_ys[li + 2],
						staff_line_ys[li + 3],
						staff_line_ys[li + 4],
					],
				})
				li += 5
				continue
		li += 1

	# Create visual annotation overlay image so the user sees detected staves & noteheads!
	var overlay := img.duplicate() as Image
	var detected_notes: Array[Dictionary] = []

	for st in staves:
		var top_y: float = float(st["top_y"])
		var bot_y: float = float(st["bottom_y"])
		var gap: float = float(st["gap"])
		var lines: Array = st["lines"]

		# Draw subtle teal indicator along detected staff lines on preview overlay
		for ly_f in lines:
			var ly := clampi(int(round(float(ly_f))), 0, h - 1)
			for x in range(0, w, 3):
				overlay.set_pixel(x, ly, Color("#4A9894"))

		# Build a clean staff-removed vertical-thickness mask inside this staff band (including 3 ledger lines above/below)
		var band_top := maxi(0, int(floor(top_y - gap * 3.0)))
		var band_bot := mini(h - 1, int(ceil(bot_y + gap * 3.0)))
		var min_thick := maxi(3, int(round(gap * 0.42)))
		var max_thick := maxi(min_thick + 3, int(round(gap * 1.35)))
		var min_w := maxi(4, int(round(gap * 0.50)))
		var max_w := maxi(min_w + 6, int(round(gap * 1.9)))

		# Skip left clef area (~12% of width, or left-most dense block)
		var scan_x_start := int(float(w) * 0.11)
		var scan_x_end := int(float(w) * 0.96)

		# Mark pixels belonging to thick vertical runs (noteheads are thicker than thin 1-3px staff lines!)
		var blob_mask := PackedByteArray()
		blob_mask.resize(w * h)
		for x in range(scan_x_start, scan_x_end):
			var y := band_top
			while y <= band_bot:
				if dark[y * w + x] == 1:
					var rs := y
					while y <= band_bot and dark[y * w + x] == 1:
						y += 1
					var run_len := y - rs
					if run_len >= min_thick and run_len <= max_thick:
						for ry in range(rs, y):
							blob_mask[ry * w + x] = 1
				else:
					y += 1

		# Connected-component flood fill on blob_mask to isolate individual noteheads
		var visited := PackedByteArray()
		visited.resize(w * h)
		var staff_candidates: Array[Dictionary] = []

		for y in range(band_top, band_bot + 1):
			for x in range(scan_x_start, scan_x_end):
				var idx := y * w + x
				if blob_mask[idx] == 1 and visited[idx] == 0:
					var q: Array[int] = [idx]
					visited[idx] = 1
					var min_x := x
					var max_x := x
					var min_y := y
					var max_y := y
					var sum_x := 0.0
					var sum_y := 0.0
					var count := 0
					var head := 0
					while head < q.size():
						var cur := q[head]
						head += 1
						var cy_i := int(cur / w)
						var cx_i := cur % w
						min_x = mini(min_x, cx_i)
						max_x = maxi(max_x, cx_i)
						min_y = mini(min_y, cy_i)
						max_y = maxi(max_y, cy_i)
						sum_x += float(cx_i)
						sum_y += float(cy_i)
						count += 1
						for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
							var nx := cx_i + int(d[0])
							var ny := cy_i + int(d[1])
							if nx >= scan_x_start and nx < scan_x_end and ny >= band_top and ny <= band_bot:
								var nidx := ny * w + nx
								if blob_mask[nidx] == 1 and visited[nidx] == 0:
									visited[nidx] = 1
									q.append(nidx)

					var bw := max_x - min_x + 1
					var bh := max_y - min_y + 1
					if bw >= min_w and bw <= max_w and bh >= min_thick and bh <= max_thick:
						var area := float(bw * bh)
						var fill_ratio := float(count) / maxf(1.0, area)
						if fill_ratio >= 0.30:
							var cx := sum_x / float(count)
							var cy := sum_y / float(count)
							var step := int(round((bot_y - cy) / (gap * 0.5)))
							var midi := staff_step_to_midi(step, clef, key_sig)
							var dur := 2.0 if fill_ratio < 0.52 else 1.0
							staff_candidates.append({
								"x": cx,
								"y": cy,
								"midi": midi,
								"beats": dur,
								"chord": _guess_chord_for_midi(midi),
								"bbox": Rect2i(min_x, min_y, bw, bh),
							})

		# Sort left-to-right and merge accidental near-duplicate hits closer than 0.65 * gap
		staff_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["x"]) < float(b["x"])
		)
		var last_x := -999.0
		for cand in staff_candidates:
			var cx: float = float(cand["x"])
			if cx - last_x < gap * 0.65:
				continue
			last_x = cx
			detected_notes.append({
				"midi": int(cand["midi"]),
				"beats": float(cand["beats"]),
				"chord": str(cand["chord"]),
			})
			_draw_overlay_box(overlay, cand["bbox"] as Rect2i, UITheme.GREEN)

	return {
		"ok": not detected_notes.is_empty(),
		"error": "" if not detected_notes.is_empty() else (
			"Found %d staff(s), but no clear noteheads. Try a brighter, flat photo — or add/edit notes directly on the right!" % staves.size()
		),
		"notes": detected_notes,
		"staves_found": staves.size(),
		"overlay_image": overlay,
	}


static func staff_step_to_midi(step: int, clef: String = "treble", key_sig: String = "C") -> int:
	# Bottom line: E4 (octave 4, diatonic 2) for treble; G2 (octave 2, diatonic 4) for bass
	var bottom_diatonic := (4 * 7 + 2) if clef != "bass" else (2 * 7 + 4)
	var diatonic_idx := bottom_diatonic + step
	var oct := int(floor(float(diatonic_idx) / 7.0))
	var deg := posmod(diatonic_idx, 7)
	var ks: Dictionary = KEY_SIGNATURES.get(key_sig, KEY_SIGNATURES["C"])
	var adj: int = int((ks["adj"] as Array)[deg])
	var midi := (oct + 1) * 12 + int(DIATONIC_SEMITONES[deg]) + adj
	return clampi(midi, 36, 88)


static func _guess_chord_for_midi(midi: int) -> String:
	match posmod(midi, 12):
		0, 4: return "C"
		2, 7, 11: return "G"
		5: return "F"
		9: return "Am"
		_: return "C"


static func _draw_overlay_box(img: Image, r: Rect2i, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var x1 := clampi(r.position.x - 2, 0, w - 1)
	var y1 := clampi(r.position.y - 2, 0, h - 1)
	var x2 := clampi(r.end.x + 2, 0, w - 1)
	var y2 := clampi(r.end.y + 2, 0, h - 1)
	for x in range(x1, x2 + 1):
		img.set_pixel(x, y1, col)
		img.set_pixel(x, y2, col)
		if y1 + 1 < h:
			img.set_pixel(x, y1 + 1, col)
		if y2 - 1 >= 0:
			img.set_pixel(x, y2 - 1, col)
	for y in range(y1, y2 + 1):
		img.set_pixel(x1, y, col)
		img.set_pixel(x2, y, col)
		if x1 + 1 < w:
			img.set_pixel(x1 + 1, y, col)
		if x2 - 1 >= 0:
			img.set_pixel(x2 - 1, y, col)


# Generates a clean sample sheet-music Image in memory so users can test scanning immediately!
static func generate_sample_sheet_image(midis: Array, clef: String = "treble") -> Image:
	var w := 760
	var h := 220
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#FAF6EC")) # Warm sheet-music paper!

	var ink := Color("#1B1918")
	var pad_x := 36
	var gap := 20
	var top_y := 68
	var bot_y := top_y + gap * 4

	# Draw 5 crisp horizontal staff lines (2px thick)
	for i in range(5):
		var ly := top_y + i * gap
		for x in range(pad_x, w - pad_x):
			img.set_pixel(x, ly, ink)
			img.set_pixel(x, ly + 1, ink)

	# Draw left clef block indicator
	for y in range(top_y - 10, bot_y + 10):
		for x in range(pad_x + 14, pad_x + 20):
			img.set_pixel(x, y, ink)

	# Draw oval filled noteheads + thin 2px stems for each note
	var start_x := 130.0
	var usable_w := float(w - pad_x - 160)
	var n := maxi(1, midis.size())
	var rx := 9.0
	var ry := 7.0
	for i in range(midis.size()):
		var m: int = int(midis[i])
		var info := MusicTheory.midi_to_staff_step(m, clef)
		var step: int = int(info["step"])
		var cx := int(round(start_x + usable_w * (float(i) + 0.5) / float(n)))
		var cy := int(round(float(bot_y) - float(step) * (float(gap) * 0.5)))

		# Ledger line if needed
		if step <= -2:
			var s := -2
			while s >= step:
				var ly := int(round(float(bot_y) - float(s) * (float(gap) * 0.5)))
				for lx in range(cx - 14, cx + 15):
					if lx >= 0 and lx < w and ly >= 0 and ly < h:
						img.set_pixel(lx, ly, ink)
				s -= 2

		# Solid notehead oval
		for dy in range(-int(ry) - 1, int(ry) + 2):
			for dx in range(-int(rx) - 1, int(rx) + 2):
				var norm := (float(dx * dx) / (rx * rx)) + (float(dy * dy) / (ry * ry))
				if norm <= 1.0:
					var px := cx + dx
					var py := cy + dy
					if px >= 0 and px < w and py >= 0 and py < h:
						img.set_pixel(px, py, ink)

		# Thin 2px stem (thin enough to not confuse oval notehead width check!)
		var stem_x := cx + 8 if step < 4 else cx - 8
		var y_a := cy - 46 if step < 4 else cy
		var y_b := cy if step < 4 else cy + 46
		for sy in range(maxi(0, y_a), mini(h, y_b)):
			if stem_x >= 0 and stem_x + 1 < w:
				img.set_pixel(stem_x, sy, ink)
				img.set_pixel(stem_x + 1, sy, ink)

	return img


# --- Imported Songs Persistence (user://imported_songs.json) ---

static func load_imported_songs(path: String = IMPORTED_PATH) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_ARRAY:
		for item in parsed:
			if typeof(item) == TYPE_DICTIONARY and item.has("id") and item.has("notes"):
				out.append(item)
	return out


static func save_imported_song(
	title: String,
	notes: Array,
	bpm: int = 96,
	clef: String = "treble",
	path: String = IMPORTED_PATH
) -> Dictionary:
	var clean_title := title.strip_edges()
	if clean_title.is_empty():
		clean_title = "My Sheet Music Song"
	var sid := "imported_%d_%d" % [Time.get_unix_time_from_system(), randi() % 9999]
	var clean_notes: Array = []
	for n in notes:
		clean_notes.append({
			"midi": int(n.get("midi", 60)),
			"beats": float(n.get("beats", 1.0)),
			"chord": str(n.get("chord", _guess_chord_for_midi(int(n.get("midi", 60))))),
		})
	var song := {
		"id": sid,
		"title": clean_title,
		"culture": "My Sheet Photo",
		"region": "imported",
		"level": 2,
		"bpm": clampi(bpm, 56, 140),
		"beats_per_bar": 4,
		"groove": "pop_four",
		"scale_tag": "Scanned Sheet Music (%s Clef)" % clef.capitalize(),
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "Imported from your own sheet music photo via Mulingo OMR Scanner!",
		"notes": clean_notes,
	}
	var all := load_imported_songs(path)
	all.insert(0, song)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "\t"))
		f.close()
	return song


static func delete_imported_song(song_id: String, path: String = IMPORTED_PATH) -> bool:
	var all := load_imported_songs(path)
	var kept: Array[Dictionary] = []
	var removed := false
	for s in all:
		if str(s.get("id", "")) == song_id:
			removed = true
		else:
			kept.append(s)
	if removed:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(kept, "\t"))
			f.close()
	return removed
