class_name SheetPageWidget
extends Control

# Printed-Style Multi-System Page View Sheet Music Widget!
# Lets learners graduate from the 1-line scrolling ribbon to reading authentic
# multi-line sheet music pages on warm Koriko/Ghibli parchment (#FFFDF7):
#  - Responsive systems: 4 bars/system on Tablet/Desktop (>= 680px), 2 bars/system on Mobile (< 680px)
#  - Auto-paginates cleanly around current_beat / active_idx with "Page X / Y · Bars A–B"
#  - Full vector engraving via StaffWidget helpers (zero font tofu boxes!):
#    Treble / Bass / Grand Staff brace, Key Signature on every system, Time Signature on Bar 1,
#    Measure numbers, Barlines & Final Double Barline, Chord symbols, Rests, Beamed eighth groups,
#    Ties (including cross-system ties), Hollow half/whole notes, Augmentation dots, Flats/Sharps/Naturals
#  - Two-Hand Piano Mode ("both" / "rh" / "lh") dimming the inactive hand to soft parchment ink
#  - Interactive bar clicking (bar_clicked signal) + A–B Loop Bracket + Trouble-Bar highlighting
#  - 3-Stage cue scaffolding (0=Guided, 1=Bridge black-ink, 2=Sight-Read) & honey-gold playhead

signal bar_clicked(bar_index: int)

const PAPER_COLOR := Color("#FFFDF7")
const PAPER_HEADER_BG := Color("#F4ECDC")
const INK_COLOR := Color("#2E3545")
const STAFF_LINE_COLOR := Color(0.18, 0.21, 0.27, 0.66)
const BARLINE_COLOR := Color(0.18, 0.21, 0.27, 0.56)
const MOBILE_BREAKPOINT := 680.0
const SINGLE_MIN_HEIGHT := 234.0
const GRAND_MIN_HEIGHT := 294.0

var events: Array[Dictionary] = []:
	set(value):
		events = value
		_sync_min_height()
		queue_redraw()

var lh_events: Array[Dictionary] = []:
	set(value):
		lh_events = value
		_sync_min_height()
		queue_redraw()

var active_idx: int = 0
var current_beat: float = -4.0
var beats_per_bar: int = 4
var key_signature: String = "C"
var time_signature: String = "4/4"
var prefer_flats: bool = false
var instrument_id: String = MusicTheory.INSTRUMENT_PIANO
var cue_stage: int = 0 # 0 = Guided (Colors + Labels), 1 = Bridge (Black-Ink, No Labels), 2 = Sight-Read
var color_notes: bool = true
var hide_cues: bool = false
var hand_mode: String = "both" # "both", "rh", "lh"
var is_running: bool = false
var wait_mode: bool = false
var loop_start_bar: int = -1 # 0-indexed inclusive; -1 = no loop
var loop_end_bar: int = -1   # 0-indexed inclusive
var trouble_bars: Array[int] = []
var count_in_num: int = 0
var hit_flash: float = 0.0

var _bar_rects: Array[Dictionary] = [] # [{bar: int, rect: Rect2}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sync_min_height()


func _process(delta: float) -> void:
	var dirty: bool = false
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 3.5)
		dirty = true
	if dirty or is_running:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var b_idx: int = get_bar_at_position(mb.position)
			if b_idx >= 0:
				bar_clicked.emit(b_idx)
				accept_event()


func _sync_min_height() -> void:
	var target_h: float = GRAND_MIN_HEIGHT if get_active_clef() == "grand" else SINGLE_MIN_HEIGHT
	custom_minimum_size = Vector2(custom_minimum_size.x, target_h)


# ==============================================================================
# PUBLIC API HELPERS (mirrors SongPlayAlongWidget + Page View controls)
# ==============================================================================

func set_instrument(inst_id: String) -> void:
	instrument_id = inst_id
	_sync_min_height()
	queue_redraw()


func set_cue_stage(stage: int) -> void:
	cue_stage = clampi(stage, 0, 2)
	color_notes = (cue_stage == 0)
	hide_cues = (cue_stage >= 2)
	queue_redraw()


func get_effective_cue_stage() -> int:
	if hide_cues:
		return 2
	return clampi(cue_stage, 0, 2)


func set_hand_mode(mode: String) -> void:
	var m: String = mode.strip_edges().to_lower()
	if m == "rh" or m == "lh" or m == "both":
		hand_mode = m
	else:
		hand_mode = "both"
	queue_redraw()


func set_loop_bars(start_b: int, end_b: int) -> void:
	if start_b < 0 or end_b < 0:
		clear_loop()
		return
	loop_start_bar = mini(start_b, end_b)
	loop_end_bar = maxi(start_b, end_b)
	queue_redraw()


func clear_loop() -> void:
	loop_start_bar = -1
	loop_end_bar = -1
	queue_redraw()


func set_trouble_bars(bars: Array) -> void:
	trouble_bars.clear()
	for raw_b in bars:
		var bi: int = int(raw_b)
		if bi >= 0 and not trouble_bars.has(bi):
			trouble_bars.append(bi)
	trouble_bars.sort()
	queue_redraw()


func clear_trouble_bars() -> void:
	trouble_bars.clear()
	queue_redraw()


func trigger_hit() -> void:
	hit_flash = 1.0
	queue_redraw()


func get_active_clef() -> String:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	if mod.supports_grand_staff():
		if not lh_events.is_empty():
			return "grand"
		var has_low: bool = false
		var has_high: bool = false
		for ev in events:
			if _is_rest_event(ev):
				continue
			var m: int = int(ev.get("midi", 60))
			if m < 60:
				has_low = true
			if m >= 62:
				has_high = true
		if has_low and has_high:
			return "grand"
		if has_low and not has_high:
			return "bass"
	return mod.get_default_clef()


func get_total_bars() -> int:
	if events.is_empty() and lh_events.is_empty():
		return 0
	var bpb: int = _get_resolved_beats_per_bar()
	var max_end: float = 0.0
	for ev in events:
		var eb: float = float(ev.get("beat", 0.0))
		var d: float = _event_dur(ev)
		max_end = maxf(max_end, eb + d)
	for ev_l in lh_events:
		var eb_l: float = float(ev_l.get("beat", 0.0))
		var d_l: float = _event_dur(ev_l)
		max_end = maxf(max_end, eb_l + d_l)
	return maxi(1, int(ceil(maxf(0.001, max_end - 0.001) / float(bpb))))


func get_bars_per_system() -> int:
	var w: float = size.x if size.x > 1.0 else 960.0
	return 4 if w >= MOBILE_BREAKPOINT else 2


func get_bar_at_position(pos: Vector2) -> int:
	var rects: Array[Dictionary] = _bar_rects
	if rects.is_empty():
		var layout: Dictionary = _compute_page_layout()
		rects = layout["bar_rects"]
	for entry in rects:
		var r: Rect2 = entry["rect"]
		if r.has_point(pos):
			return int(entry["bar"])
	return -1


func get_page_info() -> Dictionary:
	return _compute_page_layout()


# ==============================================================================
# INTERNAL HELPERS & LAYOUT CALCULATOR
# ==============================================================================

static func _event_dur(ev: Dictionary) -> float:
	if ev.has("dur"):
		return float(ev["dur"])
	if ev.has("beats"):
		return float(ev["beats"])
	return 1.0


static func _is_rest_event(ev: Dictionary) -> bool:
	if bool(ev.get("is_rest", false)):
		return true
	if ev.has("midis"):
		var arr: Array = ev["midis"]
		if not arr.is_empty():
			return false
	return int(ev.get("midi", -1)) < 0


func _get_resolved_time_signature() -> String:
	var ts: String = time_signature.strip_edges()
	if ts.is_empty():
		return ""
	if ts == "4/4" and beats_per_bar != 4 and beats_per_bar >= 2:
		return "%d/4" % beats_per_bar
	return ts


func _get_resolved_beats_per_bar() -> int:
	var ts: String = _get_resolved_time_signature()
	if ts == "3/4":
		return 3
	if ts == "2/4":
		return 2
	if ts == "6/8":
		return 3 if beats_per_bar == 4 else maxi(2, beats_per_bar)
	return maxi(2, beats_per_bar)


func _get_display_beat() -> float:
	if wait_mode and active_idx >= 0 and active_idx < events.size():
		return float(events[active_idx].get("beat", 0.0))
	if current_beat >= 0.0:
		return current_beat
	if active_idx >= 0 and active_idx < events.size():
		return float(events[active_idx].get("beat", 0.0))
	return 0.0


func _has_valid_loop() -> bool:
	return loop_start_bar >= 0 and loop_end_bar >= loop_start_bar


func _is_bar_in_loop(bar_idx: int) -> bool:
	return _has_valid_loop() and bar_idx >= loop_start_bar and bar_idx <= loop_end_bar


func _is_trouble_bar(bar_idx: int) -> bool:
	return trouble_bars.has(bar_idx)


func _compute_page_layout() -> Dictionary:
	var w: float = size.x if size.x > 1.0 else 960.0
	var h: float = size.y if size.y > 1.0 else (GRAND_MIN_HEIGHT if get_active_clef() == "grand" else SINGLE_MIN_HEIGHT)
	var clef: String = get_active_clef()
	var is_grand: bool = (clef == "grand")
	var is_mobile: bool = (w < MOBILE_BREAKPOINT)
	var bars_per_sys: int = 2 if is_mobile else 4
	var bpb: int = _get_resolved_beats_per_bar()
	var total_bars: int = maxi(1, get_total_bars())
	var total_systems: int = maxi(1, int(ceil(float(total_bars) / float(bars_per_sys))))

	var max_sys_per_page: int = 2
	if is_grand:
		if h >= 420.0 and total_systems >= 3:
			max_sys_per_page = 3
	else:
		if h >= 264.0 and total_systems >= 3:
			max_sys_per_page = 3

	var systems_per_page: int = mini(max_sys_per_page, total_systems)
	var bars_per_page: int = bars_per_sys * systems_per_page
	var total_pages: int = maxi(1, int(ceil(float(total_bars) / float(bars_per_page))))

	var disp_beat: float = _get_display_beat()
	var active_bar: int = clampi(int(floor(maxf(0.0, disp_beat) / float(bpb))), 0, total_bars - 1)
	var cur_page: int = clampi(int(floor(float(active_bar) / float(bars_per_page))), 0, total_pages - 1)
	var page_start_bar: int = cur_page * bars_per_page
	var page_end_bar: int = mini(total_bars - 1, page_start_bar + bars_per_page - 1)
	var page_bar_count: int = page_end_bar - page_start_bar + 1
	var visible_sys_count: int = maxi(1, int(ceil(float(page_bar_count) / float(bars_per_sys))))

	var header_h: float = 26.0
	var pad_left: float = (18.0 if is_grand else 12.0) if is_mobile else (24.0 if is_grand else 18.0)
	var pad_right: float = 12.0 if is_mobile else 18.0
	var pad_bottom: float = 8.0
	var body_top: float = header_h + 4.0
	var body_h: float = maxf(120.0, h - body_top - pad_bottom)
	var sys_slot_h: float = body_h / float(maxi(1, systems_per_page))

	var eff_stage: int = get_effective_cue_stage()
	var show_labels: bool = (eff_stage == 0)
	var top_headroom: float = 33.0
	var bot_headroom: float = (20.0 if show_labels else 12.0) if is_grand else (24.0 if show_labels else 14.0)

	var line_gap: float = 8.0
	var gap_between: float = 0.0
	if is_grand:
		var avail_staff: float = maxf(58.0, sys_slot_h - top_headroom - bot_headroom)
		line_gap = clampf(avail_staff / 10.6, 6.0, 9.4)
		gap_between = line_gap * 2.6
	else:
		var avail_staff_s: float = maxf(32.0, sys_slot_h - top_headroom - bot_headroom)
		line_gap = clampf(avail_staff_s / 5.2, 6.8, 11.2)

	var staff_h: float = line_gap * 4.0
	var total_staff_h: float = (staff_h * 2.0 + gap_between) if is_grand else staff_h

	var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_signature)
	var ks_count: int = int(ks_info.get("count", 0))
	var ks_dx: float = clampf(line_gap * 0.84, 6.6, 10.0)
	var resolved_ts: String = _get_resolved_time_signature()
	var has_ts: bool = (not resolved_ts.is_empty()) and resolved_ts.contains("/")

	var clef_cx: float = pad_left + maxf(10.0, line_gap * 1.25)
	var ks_start_x: float = pad_left + maxf(25.0 if is_mobile else 30.0, line_gap * 3.25)
	var after_ks_x: float = ks_start_x
	if ks_count > 0:
		after_ks_x = ks_start_x + float(ks_count) * ks_dx + clampf(line_gap * 0.35, 3.0, 6.0)

	var systems: Array[Dictionary] = []
	var bar_rects: Array[Dictionary] = []
	var staff_right: float = w - pad_right

	for s_i in range(visible_sys_count):
		var sys_start_bar: int = page_start_bar + s_i * bars_per_sys
		var sys_end_bar: int = mini(page_end_bar, sys_start_bar + bars_per_sys - 1)
		var sys_bars_count: int = sys_end_bar - sys_start_bar + 1

		var sys_top: float = body_top + float(s_i) * sys_slot_h
		var extra_v: float = maxf(0.0, sys_slot_h - top_headroom - bot_headroom - total_staff_h)
		var top_primary: float = sys_top + top_headroom + extra_v * 0.45
		var bot_primary: float = top_primary + staff_h
		var top_bass: float = (bot_primary + gap_between) if is_grand else top_primary
		var bot_bass: float = (top_bass + staff_h) if is_grand else bot_primary

		var show_ts_here: bool = has_ts and (sys_start_bar == 0)
		var ts_cx: float = after_ks_x + maxf(8.5, line_gap * 0.95)
		var measures_x0: float = (ts_cx + maxf(11.0, line_gap * 1.28)) if show_ts_here else (after_ks_x + maxf(4.0, line_gap * 0.55))
		var measures_w: float = maxf(96.0, staff_right - measures_x0)
		var bar_w: float = measures_w / float(bars_per_sys)
		var sys_right_x: float = measures_x0 + float(sys_bars_count) * bar_w

		var bars_info: Array[Dictionary] = []
		for slot in range(sys_bars_count):
			var b_idx: int = sys_start_bar + slot
			var bx0: float = measures_x0 + float(slot) * bar_w
			var bx1: float = bx0 + bar_w
			var inner_l: float = clampf(bar_w * 0.12, 11.0, 20.0)
			var inner_r: float = clampf(bar_w * 0.08, 7.0, 14.0)
			var click_rect := Rect2(bx0, sys_top, bar_w, sys_slot_h)
			bar_rects.append({"bar": b_idx, "rect": click_rect})
			bars_info.append({
				"bar": b_idx,
				"slot": slot,
				"x0": bx0,
				"x1": bx1,
				"inner_x0": bx0 + inner_l,
				"inner_w": maxf(20.0, bar_w - inner_l - inner_r),
				"rect": click_rect,
			})

		systems.append({
			"sys_idx": s_i,
			"start_bar": sys_start_bar,
			"end_bar": sys_end_bar,
			"sys_top": sys_top,
			"sys_h": sys_slot_h,
			"top_treble": top_primary,
			"bot_treble": bot_primary,
			"top_bass": top_bass,
			"bot_bass": bot_bass,
			"staff_left": pad_left,
			"staff_right": sys_right_x,
			"clef_cx": clef_cx,
			"ks_start_x": ks_start_x,
			"ks_dx": ks_dx,
			"show_ts": show_ts_here,
			"ts_cx": ts_cx,
			"measures_x0": measures_x0,
			"bar_w": bar_w,
			"bars": bars_info,
		})

	return {
		"width": w,
		"height": h,
		"clef": clef,
		"is_grand": is_grand,
		"is_mobile": is_mobile,
		"bpb": bpb,
		"resolved_ts": resolved_ts,
		"line_gap": line_gap,
		"header_h": header_h,
		"bars_per_system": bars_per_sys,
		"systems_per_page": systems_per_page,
		"page": cur_page,
		"total_pages": total_pages,
		"total_bars": total_bars,
		"start_bar": page_start_bar,
		"end_bar": page_end_bar,
		"active_bar": active_bar,
		"display_beat": disp_beat,
		"systems": systems,
		"bar_rects": bar_rects,
	}


# ==============================================================================
# MASTER RENDERER
# ==============================================================================

func _draw() -> void:
	var disp_font: Font = UITheme.get_display_font()
	if disp_font == null:
		disp_font = ThemeDB.fallback_font
	var body_bold: Font = UITheme.get_body_bold_font()
	if body_bold == null:
		body_bold = disp_font
	var body_font: Font = UITheme.get_body_font()
	if body_font == null:
		body_font = disp_font

	# Warm Koriko parchment sheet-music paper with hairline sandstone border
	draw_rect(Rect2(Vector2.ZERO, size), PAPER_COLOR, true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.0)

	var layout: Dictionary = _compute_page_layout()
	_bar_rects = layout["bar_rects"]

	var header_h: float = float(layout["header_h"])
	var is_grand: bool = bool(layout["is_grand"])
	var is_mobile: bool = bool(layout["is_mobile"])
	var clef: String = str(layout["clef"])
	var line_gap: float = float(layout["line_gap"])
	var bpb: int = int(layout["bpb"])
	var resolved_ts: String = str(layout["resolved_ts"])
	var total_bars: int = int(layout["total_bars"])
	var cur_page: int = int(layout["page"])
	var total_pages: int = int(layout["total_pages"])
	var page_start_bar: int = int(layout["start_bar"])
	var page_end_bar: int = int(layout["end_bar"])
	var disp_beat: float = float(layout["display_beat"])

	# 1. Top Parchment Page Header Strip
	draw_rect(Rect2(2.0, 2.0, size.x - 4.0, header_h - 2.0), PAPER_HEADER_BG, true)
	draw_line(Vector2(2.0, header_h), Vector2(size.x - 2.0, header_h), UITheme.BORDER_HAIRLINE, 1.2)

	if body_bold != null:
		# Left metadata: Key Signature + Time Signature + Hand Mode badge (if Piano Grand Staff)
		var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_signature)
		var ks_cnt: int = int(ks_info.get("count", 0))
		var ks_sym: String = (" %d#" % ks_cnt) if str(ks_info.get("type", "")) == "sharp" else ((" %db" % ks_cnt) if str(ks_info.get("type", "")) == "flat" else "")
		var meta_left: String = "Key: %s%s" % [str(ks_info.get("id", "C")), ks_sym]
		if not resolved_ts.is_empty():
			meta_left += " · %s" % resolved_ts
		if is_grand:
			var hand_txt: String = "RH + LH" if hand_mode == "both" else ("RH Focus" if hand_mode == "rh" else "LH Focus")
			meta_left += " · %s" % hand_txt
		elif not is_mobile:
			var clef_txt: String = "Bass Clef" if clef == "bass" else "Treble Clef"
			meta_left += " · %s" % clef_txt

		var page_txt: String = "Page %d / %d · Bars %d–%d" % [cur_page + 1, total_pages, page_start_bar + 1, page_end_bar + 1]
		var hdr_fs: int = 10 if is_mobile else 11
		var page_w: float = body_bold.get_string_size(page_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hdr_fs).x + 6.0
		var left_max_w: float = maxf(60.0, size.x - page_w - 22.0)

		draw_string(body_bold, Vector2(10.0, 18.0), meta_left, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, hdr_fs, UITheme.TEXT_DARK)
		draw_string(body_bold, Vector2(size.x - page_w - 8.0, 18.0), page_txt, HORIZONTAL_ALIGNMENT_RIGHT, page_w, hdr_fs, UITheme.BLUE_SHADOW)

	if events.is_empty() and lh_events.is_empty():
		if body_font != null:
			draw_string(body_font, Vector2(0.0, size.y * 0.54), "Select a song to view printed sheet music.", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UITheme.TEXT_MUTED)
		return

	var eff_stage: int = get_effective_cue_stage()
	var use_color_cues: bool = color_notes and (eff_stage == 0)
	var show_note_labels: bool = (eff_stage == 0)
	var has_lh: bool = is_grand and (not lh_events.is_empty())

	var systems: Array = layout["systems"]

	# 2. Draw Every System's Bar Tints, Loop Brackets, Trouble Markers, Staves, Clefs, Key/Time Sigs & Barlines
	for raw_sys in systems:
		var sys: Dictionary = raw_sys
		_draw_system_chrome(sys, clef, is_grand, is_mobile, line_gap, resolved_ts, total_bars, disp_font, body_bold)

	# 3. Draw Smooth Honey-Gold Playhead Bar on the Active Bar
	_draw_playhead(systems, is_grand, bpb, disp_beat, line_gap)

	# 4. Draw Right-Hand / Primary Events across visible systems
	var rh_dimmed: bool = has_lh and (hand_mode == "lh")
	_draw_stream_on_page(
		events,
		false,
		has_lh,
		rh_dimmed,
		systems,
		clef,
		is_grand,
		is_mobile,
		line_gap,
		bpb,
		resolved_ts,
		disp_beat,
		use_color_cues,
		show_note_labels and (not rh_dimmed),
		body_bold,
		body_font
	)

	# 5. Draw Left-Hand Bass Clef Events simultaneously on Grand Staff!
	if has_lh:
		var lh_dimmed: bool = (hand_mode == "rh")
		_draw_stream_on_page(
			lh_events,
			true,
			true,
			lh_dimmed,
			systems,
			"bass",
			true,
			is_mobile,
			line_gap,
			bpb,
			resolved_ts,
			disp_beat,
			use_color_cues,
			show_note_labels and (hand_mode == "lh"),
			body_bold,
			body_font
		)

	# 6. Optional Count-In Overlay (when playing with band count-in)
	if count_in_num > 0 and disp_font != null:
		var cr := Rect2(size.x * 0.5 - 92.0, size.y * 0.5 - 22.0, 184.0, 44.0)
		draw_rect(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.95), true)
		draw_rect(cr, Color.WHITE, false, 2.4)
		draw_string(disp_font, Vector2(cr.position.x, cr.position.y + 29.0), "GET READY: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 18, UITheme.TEXT_DARK)


func _draw_system_chrome(
	sys: Dictionary,
	clef: String,
	is_grand: bool,
	is_mobile: bool,
	line_gap: float,
	resolved_ts: String,
	total_bars: int,
	disp_font: Font,
	body_bold: Font
) -> void:
	var sys_top: float = float(sys["sys_top"])
	var top_t: float = float(sys["top_treble"])
	var bot_t: float = float(sys["bot_treble"])
	var top_b: float = float(sys["top_bass"])
	var bot_b: float = float(sys["bot_bass"])
	var staff_l: float = float(sys["staff_left"])
	var staff_r: float = float(sys["staff_right"])
	var bar_top: float = top_t
	var bar_bot: float = bot_b if is_grand else bot_t
	var start_bar: int = int(sys["start_bar"])
	var bars: Array = sys["bars"]

	# A. Measure Background Highlights (A-B Loop Band & Trouble-Bar Terracotta Tint)
	var band_top: float = bar_top - line_gap * 1.15
	var band_bot: float = bar_bot + line_gap * 1.15
	var band_h: float = band_bot - band_top

	for raw_b in bars:
		var b_info: Dictionary = raw_b
		var b_idx: int = int(b_info["bar"])
		var bx0: float = float(b_info["x0"])
		var bx1: float = float(b_info["x1"])
		var bw: float = bx1 - bx0

		var in_loop: bool = _is_bar_in_loop(b_idx)
		var is_trouble: bool = _is_trouble_bar(b_idx)

		if is_trouble:
			draw_rect(Rect2(bx0 + 1.0, band_top, bw - 2.0, band_h), Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.14), true)
			draw_line(Vector2(bx0 + 2.0, band_bot), Vector2(bx1 - 2.0, band_bot), Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.65), 2.4)

		if in_loop:
			draw_rect(Rect2(bx0 + 1.0, band_top, bw - 2.0, band_h), Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.12), true)
			var bracket_y: float = sys_top + 1.5
			draw_line(Vector2(bx0, bracket_y), Vector2(bx1, bracket_y), UITheme.TEAL, 2.2)
			if b_idx == loop_start_bar:
				draw_line(Vector2(bx0 + 1.0, bracket_y), Vector2(bx0 + 1.0, bracket_y + 10.0), UITheme.TEAL, 2.2)
				_draw_micro_tag(bx0 + 4.0, bracket_y + 1.0, "LOOP A–B" if loop_start_bar == loop_end_bar else "LOOP A", UITheme.TEAL, Color.WHITE, body_bold, 8)
			if b_idx == loop_end_bar:
				draw_line(Vector2(bx1 - 1.0, bracket_y), Vector2(bx1 - 1.0, bracket_y + 10.0), UITheme.TEAL, 2.2)
				if loop_start_bar != loop_end_bar:
					var tag_w: float = 38.0
					_draw_micro_tag(bx1 - tag_w - 4.0, bracket_y + 1.0, "LOOP B", UITheme.TEAL, Color.WHITE, body_bold, 8)

		if is_trouble and body_bold != null:
			# Coral dot + "Practice" marker neatly right-aligned on chord lane (never collides with chord on left or LOOP on top!)
			var p_fs: int = 9
			var p_txt: String = "Practice"
			var p_w: float = body_bold.get_string_size(p_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs).x
			var px: float = bx1 - p_w - 6.0
			var py: float = sys_top + 23.0
			draw_circle(Vector2(px - 5.5, py - 3.2), 3.0, UITheme.ORANGE)
			draw_string(body_bold, Vector2(px, py), p_txt, HORIZONTAL_ALIGNMENT_LEFT, p_w + 4.0, p_fs, UITheme.ORANGE_SHADOW)

	# B. Measure Number at top-left of system (above clef — zero collision with bar 1 chords/tags!)
	if body_bold != null:
		draw_string(body_bold, Vector2(staff_l, sys_top + 12.0), str(start_bar + 1), HORIZONTAL_ALIGNMENT_LEFT, 28.0, 10 if is_mobile else 11, UITheme.TEXT_MUTED)

	# C. Five Staff Lines (Treble / Bass / Grand)
	if is_grand:
		# Left connecting barline + graceful storybook Grand Staff curly brace
		draw_line(Vector2(staff_l, top_t), Vector2(staff_l, bot_b), INK_COLOR, 2.2)
		_draw_grand_brace(staff_l - 3.0, top_t, bot_b, UITheme.PURPLE_SHADOW)
		for i in range(5):
			var ty: float = top_t + float(i) * line_gap
			var by: float = top_b + float(i) * line_gap
			draw_line(Vector2(staff_l, ty), Vector2(staff_r, ty), STAFF_LINE_COLOR, 1.2)
			draw_line(Vector2(staff_l, by), Vector2(staff_r, by), STAFF_LINE_COLOR, 1.2)
	else:
		draw_line(Vector2(staff_l, top_t), Vector2(staff_l, bot_t), INK_COLOR, 2.2)
		for i in range(5):
			var ly: float = top_t + float(i) * line_gap
			draw_line(Vector2(staff_l, ly), Vector2(staff_r, ly), STAFF_LINE_COLOR, 1.3)

	# D. Clefs, Key Signature (every system!) & Time Signature (System 1 Bar 1 only!)
	var clef_cx: float = float(sys["clef_cx"])
	var ks_x0: float = float(sys["ks_start_x"])
	var ks_dx: float = float(sys["ks_dx"])
	var show_ts: bool = bool(sys["show_ts"])
	var ts_cx: float = float(sys["ts_cx"])

	if is_grand:
		_draw_clef_glyph(clef_cx, top_t, line_gap, "treble")
		_draw_clef_glyph(clef_cx, top_b, line_gap, "bass")
		StaffWidget.draw_key_signature(self, "treble", key_signature, ks_x0, bot_t, line_gap, INK_COLOR, ks_dx)
		StaffWidget.draw_key_signature(self, "bass", key_signature, ks_x0, bot_b, line_gap, INK_COLOR, ks_dx)
		if show_ts:
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_t, line_gap, INK_COLOR)
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_b, line_gap, INK_COLOR)
	else:
		_draw_clef_glyph(clef_cx, top_t, line_gap, clef)
		StaffWidget.draw_key_signature(self, clef, key_signature, ks_x0, bot_t, line_gap, INK_COLOR, ks_dx)
		if show_ts:
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_t, line_gap, INK_COLOR)

	# E. Vertical Barlines & Engraved Final Double Barline!
	for raw_b in bars:
		var b_info: Dictionary = raw_b
		var b_idx: int = int(b_info["bar"])
		var bx1: float = float(b_info["x1"])
		if b_idx == total_bars - 1:
			# Authentic Final Double Barline (thin line + thick terminal barline)
			draw_line(Vector2(bx1 - 5.0, bar_top), Vector2(bx1 - 5.0, bar_bot), INK_COLOR, 1.4)
			draw_line(Vector2(bx1 - 1.0, bar_top), Vector2(bx1 - 1.0, bar_bot), INK_COLOR, 3.8)
		else:
			draw_line(Vector2(bx1, bar_top), Vector2(bx1, bar_bot), BARLINE_COLOR, 1.5)


func _draw_micro_tag(x: float, y: float, text: String, bg: Color, fg: Color, font: Font, fs: int = 8) -> void:
	if font == null:
		return
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(x, y, tw + 7.0, 11.0)
	draw_rect(r, bg, true)
	draw_string(font, Vector2(x + 3.5, y + 8.6), text, HORIZONTAL_ALIGNMENT_LEFT, tw + 2.0, fs, fg)


func _draw_grand_brace(x: float, top_y: float, bot_y: float, col: Color) -> void:
	var mid_y: float = (top_y + bot_y) * 0.5
	var h: float = bot_y - top_y
	var bow: float = clampf(h * 0.085, 5.0, 8.5)
	var pts := PackedVector2Array([
		Vector2(x, top_y),
		Vector2(x - bow * 0.72, top_y + h * 0.09),
		Vector2(x - bow * 0.48, top_y + h * 0.28),
		Vector2(x - bow * 0.58, mid_y - h * 0.08),
		Vector2(x - bow * 1.15, mid_y),
		Vector2(x - bow * 0.58, mid_y + h * 0.08),
		Vector2(x - bow * 0.48, bot_y - h * 0.28),
		Vector2(x - bow * 0.72, bot_y - h * 0.09),
		Vector2(x, bot_y),
	])
	draw_polyline(pts, col, 2.1, true)


func _draw_playhead(systems: Array, is_grand: bool, bpb: int, disp_beat: float, line_gap: float) -> void:
	var clamped_beat: float = maxf(0.0, disp_beat)
	var target_bar: int = int(floor(clamped_beat / float(bpb)))
	var local_beat: float = clamped_beat - float(target_bar * bpb)
	var frac: float = clampf(local_beat / float(bpb), 0.0, 0.99)

	for raw_sys in systems:
		var sys: Dictionary = raw_sys
		var bars: Array = sys["bars"]
		for raw_b in bars:
			var b_info: Dictionary = raw_b
			if int(b_info["bar"]) != target_bar:
				continue
			var px: float = float(b_info["inner_x0"]) + frac * float(b_info["inner_w"])
			var top_y: float = float(sys["top_treble"]) - line_gap * 1.1
			var bot_y: float = (float(sys["bot_bass"]) if is_grand else float(sys["bot_treble"])) + line_gap * 1.1
			draw_line(
				Vector2(px, top_y),
				Vector2(px, bot_y),
				Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.28 + hit_flash * 0.42),
				9.0 + hit_flash * 6.0
			)
			draw_line(
				Vector2(px, top_y),
				Vector2(px, bot_y),
				Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.88),
				2.0
			)
			return


# ==============================================================================
# NOTE / REST / BEAM / TIE STREAM ENGRAVING ACROSS SYSTEMS
# ==============================================================================

func _draw_stream_on_page(
	ev_list: Array[Dictionary],
	is_lh_stream: bool,
	has_lh: bool,
	is_dimmed: bool,
	systems: Array,
	clef: String,
	is_grand: bool,
	is_mobile: bool,
	line_gap: float,
	bpb: int,
	resolved_ts: String,
	disp_beat: float,
	use_color_cues: bool,
	show_note_labels: bool,
	body_bold: Font,
	body_font: Font
) -> void:
	if ev_list.is_empty():
		return

	# Build fast bar_idx -> {sys, bar_info} lookup for visible page bars
	var visible_bar_map: Dictionary = {}
	for raw_sys in systems:
		var sys: Dictionary = raw_sys
		var bars: Array = sys["bars"]
		for raw_b in bars:
			var b_info: Dictionary = raw_b
			visible_bar_map[int(b_info["bar"])] = {"sys": sys, "bar_info": b_info}

	var key_uses_flats: bool = prefer_flats or bool(MusicTheory.get_key_signature_info(key_signature).get("prefer_flats", false))
	var dim_ink: Color = INK_COLOR.lerp(PAPER_COLOR, 0.68)
	var items: Array[Dictionary] = []

	for i in range(ev_list.size()):
		var ev: Dictionary = ev_list[i]
		var eb: float = float(ev.get("beat", 0.0))
		var dur: float = _event_dur(ev)
		var b_idx: int = int(floor(maxf(0.0, eb) / float(bpb)))
		var is_rest: bool = _is_rest_event(ev)

		var midis: Array[int] = []
		if not is_rest:
			if ev.has("midis"):
				var raw_m: Array = ev["midis"]
				for rm in raw_m:
					var mv: int = int(rm)
					if mv >= 0:
						midis.append(mv)
			if midis.is_empty():
				var sm: int = int(ev.get("midi", -1))
				if sm >= 0:
					midis.append(sm)
			midis.sort()
			if midis.is_empty():
				is_rest = true

		var primary_midi: int = midis[0] if not midis.is_empty() else -1
		var target_clef: String = clef
		if is_lh_stream:
			target_clef = "bass"
		elif is_grand:
			if has_lh:
				target_clef = "treble"
			else:
				target_clef = "treble" if (is_rest or primary_midi >= 60) else "bass"

		var vis: bool = visible_bar_map.has(b_idx)
		var nx: float = 0.0
		var t_y: float = 0.0
		var b_y: float = 0.0
		var sys_idx: int = -1
		var bar_x0: float = 0.0
		var bar_x1: float = 0.0
		var sys_top: float = 0.0
		var sys_h: float = 0.0
		var bot_of_sys: float = 0.0

		if vis:
			var lookup: Dictionary = visible_bar_map[b_idx]
			var sys: Dictionary = lookup["sys"]
			var b_info: Dictionary = lookup["bar_info"]
			sys_idx = int(sys["sys_idx"])
			sys_top = float(sys["sys_top"])
			sys_h = float(sys["sys_h"])
			bar_x0 = float(b_info["x0"])
			bar_x1 = float(b_info["x1"])
			var local_b: float = clampf(eb - float(b_idx * bpb), 0.0, float(bpb) - 0.01)
			nx = float(b_info["inner_x0"]) + (local_b / float(bpb)) * float(b_info["inner_w"])
			if target_clef == "bass" and is_grand:
				t_y = float(sys["top_bass"])
				b_y = float(sys["bot_bass"])
			else:
				t_y = float(sys["top_treble"])
				b_y = float(sys["bot_treble"])
			bot_of_sys = float(sys["bot_bass"]) if is_grand else float(sys["bot_treble"])

		var is_hit: bool = bool(ev.get("hit", false))
		var is_missed: bool = bool(ev.get("missed", false))
		var is_cur: bool = false
		if not is_dimmed:
			if not is_lh_stream:
				is_cur = (i == active_idx) or (is_running and absf(eb - disp_beat) < 0.08 and not is_hit)
			else:
				is_cur = (absf(eb - disp_beat) < 0.08 and not is_hit)

		var note_col: Color = dim_ink if is_dimmed else INK_COLOR
		if not is_dimmed:
			if is_hit:
				note_col = UITheme.GREEN_SHADOW
			elif is_missed:
				note_col = Color("#9A958A")
			elif not is_rest and use_color_cues:
				note_col = MusicTheory.midi_to_color(primary_midi).darkened(0.12)

		var step: int = 4
		var acc: String = ""
		var disp_name: String = ""
		var ny: float = t_y + line_gap * 2.0
		if not is_rest:
			var info: Dictionary = MusicTheory.midi_to_staff_step_in_key(primary_midi, target_clef, key_signature, prefer_flats)
			step = int(info["step"])
			acc = str(info["accidental"])
			disp_name = str(info["display_name"])
			ny = b_y - float(step) * (line_gap * 0.5)

		items.append({
			"idx": i,
			"ev": ev,
			"beat": eb,
			"dur": dur,
			"bar": b_idx,
			"sys_idx": sys_idx,
			"sys_top": sys_top,
			"sys_h": sys_h,
			"bar_x0": bar_x0,
			"bar_x1": bar_x1,
			"nx": nx,
			"ny": ny,
			"visible": vis,
			"is_rest": is_rest,
			"midis": midis,
			"midi": primary_midi,
			"step": step,
			"acc": acc,
			"disp_name": disp_name,
			"target_clef": target_clef,
			"top_y": t_y,
			"bottom_y": b_y,
			"bot_of_sys": bot_of_sys,
			"col": note_col,
			"is_cur": is_cur,
			"is_hit": is_hit,
			"tied_to_next": bool(ev.get("tied_to_next", false)),
			"beamed": false,
			"stem_dir": -1.0 if step < 4 else 1.0,
		})

	# 1. Identify Beamed Eighth-Note Groups (within same visible system, bar, beat-group & staff!)
	var beam_groups: Array[Array] = []
	var group_span: float = 2.0 if bpb == 4 else (1.5 if resolved_ts == "6/8" else 1.0)
	var g_idx: int = 0
	while g_idx < items.size():
		var first: Dictionary = items[g_idx]
		var can_beam: bool = bool(first["visible"]) and (not bool(first["is_rest"])) and float(first["dur"]) <= 0.55 and (first["midis"] as Array).size() == 1
		if not can_beam:
			g_idx += 1
			continue

		var grp: Array[int] = [g_idx]
		var b_first: float = float(first["beat"])
		var m_first: int = int(first["bar"])
		var sys_first: int = int(first["sys_idx"])
		var sub_first: int = int(floor(fposmod(b_first, float(bpb)) / group_span))
		var clef_first: String = str(first["target_clef"])
		var prev_end: float = b_first + float(first["dur"])

		var k: int = g_idx + 1
		while k < items.size() and grp.size() < 4:
			var nxt: Dictionary = items[k]
			var nxt_ok: bool = bool(nxt["visible"]) and (not bool(nxt["is_rest"])) and float(nxt["dur"]) <= 0.55 and (nxt["midis"] as Array).size() == 1
			if not nxt_ok:
				break
			var b_nxt: float = float(nxt["beat"])
			var m_nxt: int = int(nxt["bar"])
			var sub_nxt: int = int(floor(fposmod(b_nxt, float(bpb)) / group_span))
			if int(nxt["sys_idx"]) != sys_first or str(nxt["target_clef"]) != clef_first or m_nxt != m_first or sub_nxt != sub_first:
				break
			if absf(b_nxt - prev_end) > 0.08:
				break
			grp.append(k)
			prev_end = b_nxt + float(nxt["dur"])
			k += 1

		if grp.size() >= 2:
			var sum_step: float = 0.0
			for gi in grp:
				sum_step += float(items[gi]["step"])
			var unified_dir: float = -1.0 if (sum_step / float(grp.size())) < 4.0 else 1.0
			for gi in grp:
				items[gi]["beamed"] = true
				items[gi]["stem_dir"] = unified_dir
			beam_groups.append(grp)
			g_idx = k
		else:
			g_idx += 1

	# 2. Draw Ties (intra-system full curve + clean cross-system outgoing/incoming tie stubs!)
	for i in range(items.size() - 1):
		var cur: Dictionary = items[i]
		if not bool(cur["tied_to_next"]) or bool(cur["is_rest"]):
			continue
		var nxt_idx: int = i + 1
		while nxt_idx < items.size() and bool(items[nxt_idx]["is_rest"]):
			nxt_idx += 1
		if nxt_idx >= items.size():
			continue
		var nxt: Dictionary = items[nxt_idx]
		if str(nxt["target_clef"]) != str(cur["target_clef"]):
			continue

		var cur_vis: bool = bool(cur["visible"])
		var nxt_vis: bool = bool(nxt["visible"])
		if not cur_vis and not nxt_vis:
			continue

		var rx: float = line_gap * 0.54
		var ry: float = line_gap * 0.40
		var curve_dir: float = -float(cur["stem_dir"])
		var tie_col: Color = cur["col"]

		if cur_vis and nxt_vis and int(cur["sys_idx"]) == int(nxt["sys_idx"]):
			var tx1: float = float(cur["nx"]) + rx * 0.55
			var tx2: float = float(nxt["nx"]) - rx * 0.55
			var ty1: float = float(cur["ny"]) + curve_dir * ry * 1.12
			var ty2: float = float(nxt["ny"]) + curve_dir * ry * 1.12
			StaffWidget.draw_tie(self, Vector2(tx1, ty1), Vector2(tx2, ty2), curve_dir, line_gap, tie_col)
		else:
			# Cross-system or cross-page tie!
			if cur_vis:
				var out_x1: float = float(cur["nx"]) + rx * 0.55
				var out_x2: float = minf(float(cur["bar_x1"]) - 1.5, out_x1 + line_gap * 2.4)
				var out_y: float = float(cur["ny"]) + curve_dir * ry * 1.12
				StaffWidget.draw_tie(self, Vector2(out_x1, out_y), Vector2(out_x2, out_y), curve_dir, line_gap, tie_col)
			if nxt_vis:
				var in_x2: float = float(nxt["nx"]) - rx * 0.55
				var in_x1: float = maxf(float(nxt["bar_x0"]) + 1.5, in_x2 - line_gap * 2.2)
				var in_y: float = float(nxt["ny"]) + curve_dir * ry * 1.12
				StaffWidget.draw_tie(self, Vector2(in_x1, in_y), Vector2(in_x2, in_y), curve_dir, line_gap, tie_col)

	# 3. Draw Chord Symbols (RH stream), Notes, Rests, Chords & Guided Note Labels
	var last_chord_by_bar: Dictionary = {}
	var last_label_end_by_sys: Dictionary = {}
	var chord_fs: int = 10 if is_mobile else 11
	var label_fs: int = 8 if is_mobile else 9

	for item in items:
		if not bool(item["visible"]):
			continue
		var ev: Dictionary = item["ev"]
		var nx: float = float(item["nx"])
		var dur: float = float(item["dur"])
		var col: Color = item["col"]
		var is_cur: bool = bool(item["is_cur"])
		var is_hit: bool = bool(item["is_hit"])
		var b_idx: int = int(item["bar"])
		var sys_idx: int = int(item["sys_idx"])
		var bar_x0: float = float(item["bar_x0"])
		var bar_x1: float = float(item["bar_x1"])

		# Chord Symbol cleanly positioned above each bar (on lane 2 below LOOP bracket!)
		if not is_lh_stream and body_bold != null:
			var ch: String = str(ev.get("chord", ""))
			if not ch.is_empty():
				var prev_ch: String = str(last_chord_by_bar.get(b_idx, ""))
				if ch != prev_ch:
					var ch_w: float = body_bold.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, chord_fs).x
					var max_right: float = (bar_x1 - 60.0) if _is_trouble_bar(b_idx) else (bar_x1 - 4.0)
					var ch_x: float = maxf(bar_x0 + 4.0, nx - 5.0)
					if prev_ch.is_empty():
						ch_x = bar_x0 + 5.0
					if ch_x + ch_w <= max_right:
						last_chord_by_bar[b_idx] = ch
						var ch_col: Color = UITheme.BLUE_SHADOW.lerp(PAPER_COLOR, 0.55) if is_dimmed else UITheme.BLUE_SHADOW
						draw_string(body_bold, Vector2(ch_x, float(item["sys_top"]) + 23.5), ch, HORIZONTAL_ALIGNMENT_LEFT, ch_w + 4.0, chord_fs, ch_col)

		if bool(item["is_rest"]):
			if is_cur:
				var rest_cy: float = float(item["top_y"]) + line_gap * 2.0
				draw_circle(Vector2(nx, rest_cy), line_gap * 1.0, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.25))
			StaffWidget.draw_rest(self, dur, nx, float(item["top_y"]), line_gap, col)
			continue

		var midis: Array[int] = item["midis"]
		if midis.size() >= 2:
			_draw_staff_chord(midis, dur, str(item["target_clef"]), nx, float(item["bottom_y"]), line_gap, col, is_cur, is_lh_stream, is_dimmed)
		else:
			_draw_staff_note(
				int(item["midi"]),
				dur,
				str(item["target_clef"]),
				nx,
				float(item["bottom_y"]),
				line_gap,
				col,
				is_cur,
				bool(item["beamed"]),
				is_lh_stream,
				is_dimmed
			)

		# Compact note name below staff ONLY in Guided mode (cue_stage == 0, never on dimmed hand!)
		if show_note_labels and body_font != null:
			var m_val: int = int(item["midi"])
			var raw_lbl: String = str(ev.get("label", ""))
			var ntxt: String = raw_lbl
			if ntxt.is_empty() or ((key_uses_flats or key_signature != "C") and ntxt == MusicTheory.midi_to_full_name(m_val)):
				ntxt = str(item["disp_name"])
			var lbl_w: float = maxf(18.0, body_font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_fs).x + 2.0)
			var lx: float = clampf(nx - lbl_w * 0.5, bar_x0 + 1.0, bar_x1 - lbl_w - 1.0)
			var prev_end: float = float(last_label_end_by_sys.get(sys_idx, -9999.0))
			if lx >= prev_end + 2.0 or is_cur:
				last_label_end_by_sys[sys_idx] = lx + lbl_w
				var lcol: Color = UITheme.ORANGE_SHADOW if is_cur else (UITheme.GREEN_SHADOW if is_hit else UITheme.TEXT_MUTED)
				var ly: float = minf(float(item["sys_top"]) + float(item["sys_h"]) - 3.5, float(item["bot_of_sys"]) + line_gap * (2.35 if is_grand else 2.25))
				draw_string(body_font, Vector2(lx, ly), ntxt, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, label_fs, lcol)

	# 4. Draw Beamed Eighth-Note Stems & Connecting Slanted Beams
	for grp in beam_groups:
		var first_it: Dictionary = items[int(grp[0])]
		var last_it: Dictionary = items[int(grp[grp.size() - 1])]
		var stem_dir: float = float(first_it["stem_dir"])
		var rx: float = line_gap * 0.54
		var sx_first: float = float(first_it["nx"]) + (-stem_dir) * rx * 0.88
		var sx_last: float = float(last_it["nx"]) + (-stem_dir) * rx * 0.88
		var ny_first: float = float(first_it["ny"])
		var ny_last: float = float(last_it["ny"])

		var base_len: float = line_gap * 2.75
		var min_len: float = line_gap * 1.95
		var t0: float = ny_first + stem_dir * base_len
		var t1: float = ny_last + stem_dir * base_len
		var max_dy: float = line_gap * 1.05
		if absf(t1 - t0) > max_dy:
			var mid_t: float = (t0 + t1) * 0.5
			var sgn: float = 1.0 if t1 > t0 else -1.0
			t0 = mid_t - sgn * max_dy * 0.5
			t1 = mid_t + sgn * max_dy * 0.5

		var span_x: float = maxf(1.0, sx_last - sx_first)
		var shift: float = 0.0
		for gi in grp:
			var it: Dictionary = items[int(gi)]
			var sx_k: float = float(it["nx"]) + (-stem_dir) * rx * 0.88
			var frac: float = clampf((sx_k - sx_first) / span_x, 0.0, 1.0)
			var by_k: float = lerpf(t0, t1, frac)
			var ny_k: float = float(it["ny"])
			if stem_dir < 0.0:
				shift = maxf(shift, by_k - (ny_k - min_len))
			else:
				shift = maxf(shift, (ny_k + min_len) - by_k)
		if shift > 0.0:
			t0 += stem_dir * shift
			t1 += stem_dir * shift

		var all_same_col: bool = true
		var first_col: Color = first_it["col"]
		for gi in grp:
			var it: Dictionary = items[int(gi)]
			var sx_k: float = float(it["nx"]) + (-stem_dir) * rx * 0.88
			var frac: float = clampf((sx_k - sx_first) / span_x, 0.0, 1.0)
			var by_k: float = lerpf(t0, t1, frac)
			var col_k: Color = it["col"]
			if col_k != first_col:
				all_same_col = false
			draw_line(Vector2(sx_k, float(it["ny"])), Vector2(sx_k, by_k), col_k, 1.8, true)

		var beam_col: Color = first_col if all_same_col else (dim_ink if is_dimmed else INK_COLOR)
		var beam_thick: float = clampf(line_gap * 0.34, 2.6, 4.2)
		StaffWidget.draw_beam_quad(self, Vector2(sx_first, t0), Vector2(sx_last, t1), beam_thick, stem_dir, beam_col)


func _draw_staff_note(
	midi: int,
	dur: float,
	target_clef: String,
	nx: float,
	bottom_y: float,
	line_gap: float,
	col: Color,
	is_active: bool,
	skip_stem: bool,
	soft_halo: bool,
	is_dimmed: bool
) -> void:
	var info: Dictionary = MusicTheory.midi_to_staff_step_in_key(midi, target_clef, key_signature, prefer_flats)
	var step: int = int(info["step"])
	var acc: String = str(info["accidental"])
	var ny: float = bottom_y - float(step) * (line_gap * 0.5)
	var ledger_col: Color = INK_COLOR.lerp(PAPER_COLOR, 0.65) if is_dimmed else INK_COLOR

	if is_active and not is_dimmed:
		var halo_a: float = 0.22 if soft_halo else 0.34
		draw_circle(Vector2(nx, ny), line_gap * 1.12, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, halo_a))
		draw_arc(Vector2(nx, ny), line_gap * 1.12, 0.0, TAU, 22, UITheme.YELLOW_SHADOW if soft_halo else UITheme.ORANGE, 1.5 if soft_halo else 1.9, true)

	# Ledger lines below staff (step <= -2)
	if step <= -2:
		var s: int = -2
		while s >= step:
			var ly: float = bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.90, ly), Vector2(nx + line_gap * 0.90, ly), ledger_col, 1.4)
			s -= 2

	# Ledger lines above staff (step >= 10)
	if step >= 10:
		var s2: int = 10
		while s2 <= step:
			var ly: float = bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.90, ly), Vector2(nx + line_gap * 0.90, ly), ledger_col, 1.4)
			s2 += 2

	var is_whole: bool = dur >= 3.5
	var is_hollow: bool = dur >= 1.75
	var is_eighth: bool = dur <= 0.62
	var is_dotted: bool = (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15) or (absf(dur - 0.75) < 0.1)

	var rx: float = line_gap * (0.62 if is_whole else 0.54)
	var ry: float = line_gap * 0.40
	_draw_notehead_oval(Vector2(nx, ny), rx, ry, col, not is_hollow)

	if not is_whole and not skip_stem:
		var stem_len: float = line_gap * 2.75
		if step < 4:
			var sx: float = nx + rx * 0.88
			var tip := Vector2(sx, ny - stem_len)
			draw_line(Vector2(sx, ny), tip, col, 1.8, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, -1.0, line_gap, col)
		else:
			var sx: float = nx - rx * 0.88
			var tip := Vector2(sx, ny + stem_len)
			draw_line(Vector2(sx, ny), tip, col, 1.8, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, 1.0, line_gap, col)

	if is_dotted:
		var dot_y: float = ny - line_gap * 0.22 if (posmod(step, 2) == 0) else ny
		draw_circle(Vector2(nx + rx + clampf(line_gap * 0.36, 3.0, 4.8), dot_y), clampf(line_gap * 0.17, 1.6, 2.3), col)

	if not acc.is_empty():
		StaffWidget.draw_accidental(self, acc, Vector2(nx - line_gap * 1.12, ny), line_gap * 1.0, col)


func _draw_staff_chord(
	midis: Array[int],
	dur: float,
	target_clef: String,
	nx: float,
	bottom_y: float,
	line_gap: float,
	col: Color,
	is_active: bool,
	soft_halo: bool,
	is_dimmed: bool
) -> void:
	var ledger_col: Color = INK_COLOR.lerp(PAPER_COLOR, 0.65) if is_dimmed else INK_COLOR
	var is_whole: bool = dur >= 3.5
	var is_hollow: bool = dur >= 1.75
	var is_eighth: bool = dur <= 0.62
	var is_dotted: bool = (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15) or (absf(dur - 0.75) < 0.1)
	var rx: float = line_gap * (0.62 if is_whole else 0.54)
	var ry: float = line_gap * 0.40

	var notes_info: Array[Dictionary] = []
	var min_step: int = 999
	var max_step: int = -999
	var sum_step: float = 0.0
	for m in midis:
		var info: Dictionary = MusicTheory.midi_to_staff_step_in_key(m, target_clef, key_signature, prefer_flats)
		var st: int = int(info["step"])
		min_step = mini(min_step, st)
		max_step = maxi(max_step, st)
		sum_step += float(st)
		notes_info.append({
			"midi": m,
			"step": st,
			"acc": str(info["accidental"]),
			"ny": bottom_y - float(st) * (line_gap * 0.5),
		})

	var avg_step: float = sum_step / float(maxi(1, notes_info.size()))
	var stem_up: bool = avg_step < 4.0

	if is_active and not is_dimmed:
		var mid_ny: float = (float(notes_info[0]["ny"]) + float(notes_info[notes_info.size() - 1]["ny"])) * 0.5
		var halo_r: float = maxf(line_gap * 1.1, absf(float(notes_info[0]["ny"]) - float(notes_info[notes_info.size() - 1]["ny"])) * 0.5 + line_gap * 0.65)
		draw_circle(Vector2(nx, mid_ny), halo_r, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.18 if soft_halo else 0.28))

	if min_step <= -2:
		var s: int = -2
		while s >= min_step:
			var ly: float = bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ledger_col, 1.4)
			s -= 2
	if max_step >= 10:
		var s2: int = 10
		while s2 <= max_step:
			var ly: float = bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ledger_col, 1.4)
			s2 += 2

	var prev_step: int = -999
	var prev_shifted: bool = false
	var acc_slot: int = 0
	var last_acc_step: int = -999
	for ni in notes_info:
		var st: int = int(ni["step"])
		var ny: float = float(ni["ny"])
		var head_x: float = nx
		if st == prev_step + 1 and not prev_shifted:
			head_x = nx + (rx * 1.72 if stem_up else -rx * 1.72)
			prev_shifted = true
		else:
			prev_shifted = false
		prev_step = st
		_draw_notehead_oval(Vector2(head_x, ny), rx, ry, col, not is_hollow)
		if is_dotted:
			var dot_y: float = ny - line_gap * 0.22 if (posmod(st, 2) == 0) else ny
			draw_circle(Vector2(maxf(nx, head_x) + rx + clampf(line_gap * 0.36, 3.0, 4.8), dot_y), clampf(line_gap * 0.16, 1.6, 2.2), col)
		var acc: String = str(ni["acc"])
		if not acc.is_empty():
			if abs(st - last_acc_step) < 4:
				acc_slot += 1
			else:
				acc_slot = 0
			last_acc_step = st
			var acc_x: float = nx - line_gap * (1.12 + float(acc_slot) * 0.82)
			StaffWidget.draw_accidental(self, acc, Vector2(acc_x, ny), line_gap * 0.96, col)

	if not is_whole:
		var stem_len: float = line_gap * 2.55
		if not stem_up and min_step <= 2:
			stem_len = line_gap * 1.95
		var y_bot: float = bottom_y - float(min_step) * (line_gap * 0.5)
		var y_top: float = bottom_y - float(max_step) * (line_gap * 0.5)
		if stem_up:
			var sx: float = nx + rx * 0.88
			var tip := Vector2(sx, y_top - stem_len)
			draw_line(Vector2(sx, y_bot), tip, col, 1.8, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, -1.0, line_gap, col)
		else:
			var sx: float = nx - rx * 0.88
			var tip := Vector2(sx, y_bot + stem_len)
			draw_line(Vector2(sx, y_top), tip, col, 1.8, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, 1.0, line_gap, col)


func _draw_notehead_oval(center: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	var segs: int = 16
	var tilt: float = -0.25
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		var px: float = cos(a) * rx
		var py: float = sin(a) * ry
		var rx_p: float = px * cos(tilt) - py * sin(tilt)
		var ry_p: float = px * sin(tilt) + py * cos(tilt)
		pts.append(center + Vector2(rx_p, ry_p))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		draw_colored_polygon(pts, PAPER_COLOR)
		pts.append(pts[0])
		draw_polyline(pts, col, 2.2, true)


func _draw_clef_glyph(cx: float, top_y: float, gap: float, clef_kind: String) -> void:
	var badge_col: Color = UITheme.BLUE_SHADOW if clef_kind == "treble" else UITheme.PURPLE_SHADOW
	var center_y: float = top_y + gap * 2.0
	if clef_kind == "treble":
		var g_y: float = top_y + gap * 3.0
		draw_line(Vector2(cx, top_y - gap * 0.52), Vector2(cx, top_y + gap * 4.42), badge_col, 2.1, true)
		draw_arc(Vector2(cx, g_y), gap * 0.62, 0.0, TAU, 20, badge_col, 2.1, true)
		draw_arc(Vector2(cx + gap * 0.16, top_y + gap * 0.8), gap * 0.64, -PI * 0.6, PI * 0.65, 16, badge_col, 2.1, true)
	else:
		var f_y: float = top_y + gap
		draw_circle(Vector2(cx - gap * 0.36, f_y), clampf(gap * 0.32, 2.4, 3.8), badge_col)
		draw_arc(Vector2(cx - gap * 0.12, center_y), gap * 1.0, -PI * 0.6, PI * 0.45, 18, badge_col, 2.2, true)
		draw_circle(Vector2(cx + gap * 0.86, f_y - gap * 0.42), clampf(gap * 0.20, 1.5, 2.4), badge_col)
		draw_circle(Vector2(cx + gap * 0.86, f_y + gap * 0.42), clampf(gap * 0.20, 1.5, 2.4), badge_col)
