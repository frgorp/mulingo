class_name SongPlayAlongWidget
extends Control

# Adaptive Play-Along Notation & Vocal Pitch Bar for the Global Songbook!
# Follows Mulingo's 3-tier instrument notation policy:
#  - Set-pitch instruments (Piano, Guitar, Ukulele, Flute, Dizi, Trumpet)
#    AND Variable string instruments (Violin, Cello):
#      Draws REAL SCROLLING SHEET MUSIC NOTATION (Treble, Bass, or Grand Staff with
#      authentic key signatures, time signatures, sharps/flats/naturals, rests, ties,
#      beamed eighth-note groups, quarter/half/whole/dotted noteheads, ledger lines,
#      two-hand LH bass accompaniment, measure barlines, chord symbols, 3-stage cue
#      fading, and a smooth gold playhead)!
#  - Singing (Voice) ONLY:
#      Draws the scrolling Vocal Pitch Bar lane + live vocal pitch trail, while always
#      prominently displaying the current target note & heard note!

var instrument_id: String = MusicTheory.INSTRUMENT_PIANO
var events: Array[Dictionary] = []
var lh_events: Array[Dictionary] = [] # Optional bass-clef Left-Hand events for Grand Staff piano
var active_idx: int = 0
var current_beat: float = 0.0
var beats_per_bar: int = 4
var is_running: bool = false
var wait_mode: bool = true
var hide_cues: bool = false
var color_notes: bool = true
var cue_stage: int = 0 # 0 = Guided (Colors + Labels), 1 = Bridge (Black-Ink, No Labels), 2 = Sight-Read
var key_signature: String = "C"
var time_signature: String = "4/4"
var prefer_flats: bool = false
var level_num: int = 1
var culture_text: String = "Japan"
var hits: int = 0
var combo: int = 0
var count_in_num: int = 0
var hit_flash: float = 0.0

# Combined Pitch + Rhythm Timing feedback pill (ON BEAT! / EARLY / LATE) shown in Tempo mode
const TIMING_PILL_SEC := 1.1
var _timing_label: String = ""
var _timing_color: Color = UITheme.GREEN
var _timing_timer: float = 0.0

var _live_pitch_info: Dictionary = {}
var _pitch_trail: Array[Dictionary] = []
var _smooth_voice_midi: float = -1.0
var _target_voice_midi: float = -1.0
var _voice_alpha: float = 0.0
var _voice_pulse: float = 0.0
const MAX_TRAIL := 72
const NARROW_BREAKPOINT := 560.0
const INK_COLOR := Color("#2E3545")
const PAPER_COLOR := Color("#FFFDF7")


func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(260, 168)


func is_narrow_layout() -> bool:
	return size.x < NARROW_BREAKPOINT


func set_cue_stage(stage: int) -> void:
	cue_stage = clampi(stage, 0, 2)
	color_notes = (cue_stage == 0)
	hide_cues = (cue_stage >= 2)
	queue_redraw()


func get_effective_cue_stage() -> int:
	if hide_cues:
		return 2
	return clampi(cue_stage, 0, 2)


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
	# If caller kept default "4/4" but changed beats_per_bar (e.g. 3/4 waltz), stay visually consistent!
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


func get_layout_metrics() -> Dictionary:
	var narrow := is_narrow_layout()
	var is_mob := size.x < 520.0
	var is_vocal: bool = InstrumentRegistry.get_module(instrument_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY
	if is_vocal:
		var top_h := (36.0 if is_mob else 30.0) if narrow else 0.0
		var left_w := 0.0 if narrow else 172.0
		var track_x := 8.0 if narrow else left_w
		var track_w := maxf(140.0, size.x - track_x - (8.0 if narrow else 12.0))
		var lead_in := 0.85 if narrow else 1.45
		var vis_beats := clampf(track_w / 82.0, 3.15, 4.4) if narrow else minf(7.5, maxf(4.4, track_w / 74.0))
		var px_per_beat := track_w / maxf(1.0, vis_beats)
		var future_beats := maxf(1.5, vis_beats - lead_in)
		return {
			"is_narrow": narrow,
			"top_strip_h": top_h,
			"left_w": left_w,
			"track_x": track_x,
			"track_w": track_w,
			"lead_in_beats": lead_in,
			"visible_beats": vis_beats,
			"future_beats": future_beats,
			"px_per_beat": px_per_beat,
		}
	else:
		var top_h := (28.0 if is_mob else 24.0) if narrow else 0.0
		var left_w := 0.0 if narrow else 146.0
		var staff_left := 10.0 if narrow else (left_w + 14.0)
		var staff_right := size.x - (8.0 if narrow else 16.0)
		var ks_count: int = int(MusicTheory.get_key_signature_info(key_signature).get("count", 0))
		var resolved_ts: String = _get_resolved_time_signature()
		var has_ts: bool = (not resolved_ts.is_empty()) and resolved_ts.contains("/")
		var clef_zone_w: float = 34.0
		if narrow:
			var ks_w: float = (float(ks_count) * 7.2 + 3.0) if ks_count > 0 else 0.0
			var ts_w: float = 18.0 if has_ts else 0.0
			clef_zone_w = minf(74.0, 32.0 + ks_w + ts_w)
		else:
			var ks_w: float = (float(ks_count) * 11.0 + 5.0) if ks_count > 0 else 0.0
			var ts_w: float = 24.0 if has_ts else 0.0
			clef_zone_w = 46.0 + ks_w + ts_w
		var track_x := staff_left + clef_zone_w
		var track_w := maxf(140.0, staff_right - track_x)
		var lead_in := 0.45 if narrow else 0.95
		# On narrow phones (< 560px), show ~2.5-3.2 beats ahead so eighth notes stay >= 34px apart!
		var vis_beats := clampf(track_w / 84.0, 2.95, 3.65) if narrow else minf(7.5, maxf(4.2, track_w / 74.0))
		var px_per_beat := track_w / maxf(1.0, vis_beats)
		if narrow and px_per_beat < 72.0:
			px_per_beat = 72.0
			vis_beats = track_w / px_per_beat
		var future_beats := maxf(1.5, vis_beats - lead_in)
		return {
			"is_narrow": narrow,
			"top_strip_h": top_h,
			"left_w": left_w,
			"staff_left": staff_left,
			"staff_right": staff_right,
			"clef_zone_w": clef_zone_w,
			"track_x": track_x,
			"track_w": track_w,
			"lead_in_beats": lead_in,
			"visible_beats": vis_beats,
			"future_beats": future_beats,
			"px_per_beat": px_per_beat,
		}


func set_instrument(inst_id: String) -> void:
	instrument_id = inst_id
	_pitch_trail.clear()
	_smooth_voice_midi = -1.0
	_target_voice_midi = -1.0
	_voice_alpha = 0.0
	queue_redraw()


func feed_live_pitch(info: Dictionary) -> void:
	_live_pitch_info = info
	if InstrumentRegistry.get_module(instrument_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		var det: bool = bool(info.get("detected", false))
		var mf: float = float(info.get("midi_float", -1.0))
		var on_t: bool = false
		var dir: int = 0
		if det:
			if _smooth_voice_midi < 0.0 or _voice_alpha < 0.06 or absf(mf - _smooth_voice_midi) > 6.5:
				_smooth_voice_midi = mf
			else:
				_smooth_voice_midi = lerpf(_smooth_voice_midi, mf, 0.58)
			_target_voice_midi = mf
			_voice_alpha = 1.0
			if not events.is_empty():
				var aidx: int = clampi(active_idx, 0, events.size() - 1)
				if not _is_rest_event(events[aidx]):
					var tm: int = int(events[aidx].get("midi", 60))
					on_t = MusicTheory.pitch_matches_target(mf, tm, 42.0, true)
					if not on_t:
						var cmp: float = mf
						while cmp < float(tm) - 6.0:
							cmp += 12.0
						while cmp > float(tm) + 6.0:
							cmp -= 12.0
						dir = -1 if cmp < float(tm) else 1
		_pitch_trail.append({
			"detected": det,
			"midi": _smooth_voice_midi if det else -1.0,
			"on_target": on_t,
			"dir": dir,
		})
		if _pitch_trail.size() > MAX_TRAIL:
			_pitch_trail.remove_at(0)
		queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	_voice_pulse += delta
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 3.5)
		dirty = true
	if _timing_timer > 0.0:
		_timing_timer = maxf(0.0, _timing_timer - delta)
		if is_visible_in_tree():
			dirty = true
	if InstrumentRegistry.get_module(instrument_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		if bool(_live_pitch_info.get("detected", false)) and _target_voice_midi >= 0.0:
			_smooth_voice_midi = lerpf(_smooth_voice_midi, _target_voice_midi, clampf(delta * 20.0, 0.0, 1.0))
			_voice_alpha = minf(1.0, _voice_alpha + delta * 12.0)
			dirty = true
		elif _voice_alpha > 0.0:
			_voice_alpha = maxf(0.0, _voice_alpha - delta * 2.6)
			dirty = true
	if dirty or is_running:
		queue_redraw()


func trigger_hit() -> void:
	hit_flash = 1.0
	queue_redraw()


# Shows a brief floating timing pill (e.g. "ON BEAT!", "EARLY", "LATE") that fades out smoothly.
func trigger_timing_feedback(label: String, col: Color) -> void:
	_timing_label = label
	_timing_color = col
	_timing_timer = TIMING_PILL_SEC if not label.is_empty() else 0.0
	queue_redraw()


func get_timing_feedback_label() -> String:
	return _timing_label if _timing_timer > 0.0 else ""


# Draws the timing pill right-aligned so its right edge sits at right_x, vertically centred on
# center_y. Lives in the info strips (never over noteheads or chord symbols).
func _draw_timing_pill(font: Font, right_x: float, center_y: float, fs: int, max_w: float) -> void:
	if _timing_timer <= 0.0 or _timing_label.is_empty() or font == null:
		return
	var fade: float = clampf(_timing_timer / 0.3, 0.0, 1.0)
	var pop: float = clampf((TIMING_PILL_SEC - _timing_timer) / 0.12, 0.0, 1.0)
	var txt_w: float = font.get_string_size(_timing_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w: float = minf(max_w, txt_w + 18.0)
	var pill_h: float = float(fs) + 10.0 + 2.0 * pop
	var r := Rect2(right_x - pill_w, center_y - pill_h * 0.5, pill_w, pill_h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(_timing_color.r, _timing_color.g, _timing_color.b, 0.94 * fade)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.85 * fade)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(pill_h * 0.5))
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	var base_y: float = r.position.y + r.size.y * 0.5 + float(fs) * 0.36
	draw_string(font, Vector2(r.position.x, base_y), _timing_label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1.0, 1.0, 1.0, fade))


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


func _draw() -> void:
	var font: Font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	if InstrumentRegistry.get_module(instrument_id).get_notation_mode() == MusicTheory.NOTATION_PITCH_BAR_ONLY:
		_draw_vocal_pitch_bar(font)
	else:
		_draw_scrolling_sheet_music(font)


# ==============================================================================
# 1. REAL SCROLLING SHEET MUSIC NOTATION (Piano, Guitar, Ukulele, Winds, Brass, Violin, Cello)
# ==============================================================================
func _draw_scrolling_sheet_music(font: Font) -> void:
	# Warm hand-crafted parchment sheet-music surface
	draw_rect(Rect2(Vector2.ZERO, size), PAPER_COLOR, true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER_SOFT, false, 2.5)

	var metrics := get_layout_metrics()
	var is_narrow: bool = bool(metrics["is_narrow"])
	var is_mob: bool = size.x < 520.0
	var top_strip_h: float = float(metrics["top_strip_h"])
	var left_w: float = float(metrics["left_w"])
	var lvl_col := UITheme.GREEN if level_num == 1 else (UITheme.BLUE if level_num == 2 else (UITheme.ORANGE if level_num == 3 else UITheme.RED))
	var clef := get_active_clef()
	var eff_stage: int = get_effective_cue_stage()
	var use_color_cues: bool = color_notes and (eff_stage == 0)
	var show_note_labels: bool = (eff_stage == 0)
	var resolved_ts: String = _get_resolved_time_signature()
	var has_ts: bool = (not resolved_ts.is_empty()) and resolved_ts.contains("/")

	if is_narrow:
		# Sleek compact top metadata strip giving the scrolling staff almost the FULL width!
		draw_rect(Rect2(3.0, 3.0, size.x - 6.0, top_strip_h), Color("#F4ECDC"), true)
		draw_rect(Rect2(3.0, 3.0, 5.0, top_strip_h), lvl_col, true)
		draw_line(Vector2(3.0, 3.0 + top_strip_h), Vector2(size.x - 3.0, 3.0 + top_strip_h), UITheme.BORDER_SOFT, 1.2)
		if font != null:
			var meta_fs: int = 13 if is_mob else 11
			var meta_y: float = 21.5 if is_mob else 19.0
			var clef_short := "GRAND" if clef == "grand" else ("BASS" if clef == "bass" else "TREBLE")
			var left_meta := "Lv %d · Hits %d/%d" % [level_num, hits, events.size()]
			if combo >= 2:
				left_meta += " · x%d!" % combo
			draw_string(font, Vector2(14.0, meta_y), left_meta, HORIZONTAL_ALIGNMENT_LEFT, size.x - 92.0, meta_fs, UITheme.TEXT_DARK)
			if _timing_timer > 0.0 and not _timing_label.is_empty():
				# Timing pill temporarily takes the clef tag's slot in the compact top strip
				_draw_timing_pill(font, size.x - 8.0, 3.0 + top_strip_h * 0.5, 12 if is_mob else 11, 80.0)
			else:
				draw_string(font, Vector2(size.x - 84.0, meta_y), clef_short, HORIZONTAL_ALIGNMENT_RIGHT, 74.0, meta_fs, UITheme.BLUE_SHADOW)
	else:
		# Left Storybook Info Strip
		draw_rect(Rect2(4.0, 4.0, left_w - 8.0, size.y - 8.0), Color("#F4ECDC"), true)
		draw_rect(Rect2(4.0, 4.0, 6.0, size.y - 8.0), lvl_col, true)
		draw_line(Vector2(left_w, 6.0), Vector2(left_w, size.y - 6.0), UITheme.BORDER_SOFT, 1.5)

		if font != null:
			draw_string(font, Vector2(18.0, 26.0), "LEVEL %d" % level_num, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, lvl_col.darkened(0.15))
			draw_string(font, Vector2(18.0, 45.0), culture_text, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.TEXT_DARK)
			draw_string(font, Vector2(18.0, 74.0), "Hits: %d / %d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, UITheme.GREEN_SHADOW)
			if combo >= 2:
				draw_string(font, Vector2(18.0, 96.0), "Combo x%d!" % combo, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 13, UITheme.ORANGE_SHADOW)
			elif eff_stage == 1:
				draw_string(font, Vector2(18.0, 96.0), "Bridge Ink", HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.PURPLE_SHADOW)
			elif eff_stage >= 2:
				draw_string(font, Vector2(18.0, 96.0), "Sight-Read", HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.PURPLE_SHADOW)
			else:
				draw_string(font, Vector2(18.0, 96.0), "Wait Mode" if wait_mode else "Band Mode", HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 12, UITheme.TEXT_MUTED)
			var clef_tag := "GRAND STAFF" if clef == "grand" else ("BASS CLEF" if clef == "bass" else "TREBLE CLEF")
			draw_string(font, Vector2(18.0, size.y - 16.0), clef_tag, HORIZONTAL_ALIGNMENT_LEFT, left_w - 24.0, 11, UITheme.BLUE_SHADOW)
			# Timing pill sits in the left info strip between the mode line and the clef tag
			var pill_cy: float = minf(122.0, size.y - 46.0)
			if pill_cy >= 110.0:
				_draw_timing_pill(font, left_w - 10.0, pill_cy, 13, left_w - 26.0)

	# Sheet Music Canvas Geometry
	var canvas_top := (3.0 + top_strip_h) if is_narrow else 0.0
	var canvas_h := maxf(104.0, size.y - canvas_top)
	var staff_left: float = float(metrics["staff_left"])
	var staff_right: float = float(metrics["staff_right"])
	var track_x: float = float(metrics["track_x"])
	var ink := INK_COLOR

	var is_grand := (clef == "grand")
	var line_gap := 12.0
	if is_mob:
		line_gap = clampf(canvas_h * 0.064, 10.0, 11.5) if is_grand else clampf(canvas_h * 0.095, 11.0, 14.5)
	elif is_narrow:
		line_gap = clampf(canvas_h * 0.056, 8.5, 10.0) if is_grand else clampf(canvas_h * 0.088, 10.5, 13.5)
	else:
		line_gap = clampf(size.y * 0.068, 8.5, 11.5) if is_grand else clampf(size.y * 0.088, 11.5, 15.0)
	var staff_h := line_gap * 4.0
	var top_treble := 0.0
	var bot_treble := 0.0
	var top_bass := 0.0
	var bot_bass := 0.0
	var top_single := 0.0
	var bot_single := 0.0
	var chord_y := (canvas_top + (18.0 if is_mob else 15.0)) if is_narrow else 15.0
	var clef_cx := staff_left + (11.0 if is_narrow else 18.0)
	var ks_x0 := staff_left + (33.0 if is_narrow else 44.0)
	var ks_dx := 7.0 if is_narrow else 11.0
	var ts_pad := 8.5 if is_narrow else 11.5

	if is_grand:
		var gap_between := line_gap * (1.75 if is_mob else (2.2 if (is_narrow or size.y < 196.0) else 2.6))
		var total_h := staff_h * 2.0 + gap_between
		var avail_top := chord_y + (4.0 if is_mob else (6.0 if is_narrow else 8.0))
		var avail_bot := size.y - ((30.0 if is_mob else 22.0) if show_note_labels else 10.0)
		top_treble = avail_top + maxf(0.0, (avail_bot - avail_top - total_h) * (0.38 if is_mob else 0.5))
		bot_treble = top_treble + staff_h
		top_bass = bot_treble + gap_between
		bot_bass = top_bass + staff_h

		# Left Grand Staff Brace & Double Barline
		draw_line(Vector2(staff_left, top_treble), Vector2(staff_left, bot_bass), ink, 2.6)
		draw_line(Vector2(staff_left - 4.5, top_treble + 2.0), Vector2(staff_left - 4.5, bot_bass - 2.0), UITheme.PURPLE, 2.0)
		draw_line(Vector2(staff_left - 4.5, top_treble + 2.0), Vector2(staff_left, top_treble + 2.0), UITheme.PURPLE, 2.0)
		draw_line(Vector2(staff_left - 4.5, bot_bass - 2.0), Vector2(staff_left, bot_bass - 2.0), UITheme.PURPLE, 2.0)

		for i in range(5):
			var ty := top_treble + float(i) * line_gap
			var by := top_bass + float(i) * line_gap
			draw_line(Vector2(staff_left, ty), Vector2(staff_right, ty), Color(ink.r, ink.g, ink.b, 0.72), 1.6 if is_mob else 1.4)
			draw_line(Vector2(staff_left, by), Vector2(staff_right, by), Color(ink.r, ink.g, ink.b, 0.72), 1.6 if is_mob else 1.4)

		_draw_clef_glyph(clef_cx, top_treble, line_gap, "treble")
		_draw_clef_glyph(clef_cx, top_bass, line_gap, "bass")

		# Key Signature & Time Signature on BOTH Grand Staff staves
		var after_ks_t: float = StaffWidget.draw_key_signature(self, "treble", key_signature, ks_x0, bot_treble, line_gap, ink, ks_dx)
		var after_ks_b: float = StaffWidget.draw_key_signature(self, "bass", key_signature, ks_x0, bot_bass, line_gap, ink, ks_dx)
		var after_ks: float = maxf(after_ks_t, after_ks_b)
		if has_ts:
			var ts_cx: float = minf(track_x - (9.0 if is_narrow else 12.0), after_ks + ts_pad)
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_treble, line_gap, ink)
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_bass, line_gap, ink)
	else:
		var avail_top := chord_y + (8.0 if is_narrow else 10.0)
		var avail_bot := size.y - ((28.0 if is_mob else 24.0) if show_note_labels else 14.0)
		top_single = avail_top + maxf(0.0, (avail_bot - avail_top - staff_h) * 0.44)
		bot_single = top_single + staff_h
		draw_line(Vector2(staff_left, top_single), Vector2(staff_left, bot_single), ink, 2.8 if is_mob else 2.6)
		for i in range(5):
			var ly := top_single + float(i) * line_gap
			draw_line(Vector2(staff_left, ly), Vector2(staff_right, ly), Color(ink.r, ink.g, ink.b, 0.76), 1.7 if is_mob else 1.5)
		_draw_clef_glyph(clef_cx, top_single, line_gap, clef)

		var after_ks: float = StaffWidget.draw_key_signature(self, clef, key_signature, ks_x0, bot_single, line_gap, ink, ks_dx)
		if has_ts:
			var ts_cx: float = minf(track_x - (9.0 if is_narrow else 12.0), after_ks + ts_pad)
			StaffWidget.draw_time_signature(self, resolved_ts, ts_cx, top_single, line_gap, ink)

	if events.is_empty() and lh_events.is_empty():
		return

	var visible_beats: float = float(metrics["visible_beats"])
	var px_per_beat: float = float(metrics["px_per_beat"])
	var lead_in_beats: float = float(metrics["lead_in_beats"])
	var hit_x := track_x + px_per_beat * lead_in_beats
	var display_beat := current_beat
	if wait_mode and active_idx < events.size():
		display_beat = float(events[active_idx]["beat"])

	var bar_top := top_treble if is_grand else top_single
	var bar_bot := bot_bass if is_grand else bot_single

	# Vertical Measure Barlines
	var bpb: int = _get_resolved_beats_per_bar()
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < track_x or bx > staff_right:
			continue
		if b % bpb == 0:
			draw_line(Vector2(bx, bar_top), Vector2(bx, bar_bot), Color(ink.r, ink.g, ink.b, 0.55), 1.8)
		else:
			draw_line(Vector2(bx, bar_top), Vector2(bx, bar_bot), Color(ink.r, ink.g, ink.b, 0.12), 1.0)

	# Glowing Gold Playhead Cursor (subtle vertical guide behind the active note)
	var playhead_pad := 9.0 if is_narrow else 12.0
	draw_line(Vector2(hit_x, bar_top - playhead_pad), Vector2(hit_x, bar_bot + playhead_pad), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.28 + hit_flash * 0.45), 10.0 + hit_flash * 8.0)
	draw_line(Vector2(hit_x, bar_top - playhead_pad), Vector2(hit_x, bar_bot + playhead_pad), Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.85), 2.2)

	# Draw Right-Hand / Primary Events (with beamed eighths, ties, rests, flats/naturals & chords!)
	var has_lh: bool = is_grand and (not lh_events.is_empty())
	var label_y := size.y - 5.0 if is_grand else minf(size.y - 5.0, maxf(bar_bot + 26.0, size.y - 7.0))
	_draw_event_stream(
		events,
		false,
		has_lh,
		clef,
		is_grand,
		top_single,
		bot_single,
		top_treble,
		bot_treble,
		top_bass,
		bot_bass,
		track_x,
		staff_right,
		hit_x,
		display_beat,
		px_per_beat,
		line_gap,
		bpb,
		resolved_ts,
		use_color_cues,
		show_note_labels,
		is_narrow,
		chord_y,
		label_y,
		font
	)

	# Draw Left-Hand Bass Staff Accompaniment Events simultaneously on Grand Staff!
	if has_lh:
		_draw_event_stream(
			lh_events,
			true,
			true,
			"bass",
			true,
			top_bass,
			bot_bass,
			top_treble,
			bot_treble,
			top_bass,
			bot_bass,
			track_x,
			staff_right,
			hit_x,
			display_beat,
			px_per_beat,
			line_gap,
			bpb,
			resolved_ts,
			use_color_cues,
			false,
			is_narrow,
			chord_y,
			label_y,
			font
		)

	_draw_count_in_overlay(font)


func _draw_event_stream(
	ev_list: Array[Dictionary],
	is_lh_stream: bool,
	has_lh: bool,
	clef: String,
	is_grand: bool,
	top_single: float,
	bot_single: float,
	top_treble: float,
	bot_treble: float,
	top_bass: float,
	bot_bass: float,
	track_x: float,
	staff_right: float,
	hit_x: float,
	display_beat: float,
	px_per_beat: float,
	line_gap: float,
	bpb: int,
	resolved_ts: String,
	use_color_cues: bool,
	show_note_labels: bool,
	is_narrow: bool,
	chord_y: float,
	label_y: float,
	font: Font
) -> void:
	if ev_list.is_empty():
		return

	var ink := INK_COLOR
	var is_mob := size.x < 520.0
	var note_font_sz := 14 if is_mob else (12 if is_narrow else 11)
	var chord_font_sz := 14 if is_mob else 12
	var last_chord_drawn := ""
	var last_chord_end_x := -9999.0
	var last_label_end_x := -9999.0
	var key_uses_flats: bool = prefer_flats or bool(MusicTheory.get_key_signature_info(key_signature).get("prefer_flats", false))

	# 1. Pre-build metadata for each event so beaming & ties can inspect neighbors cleanly!
	var items: Array[Dictionary] = []
	for i in range(ev_list.size()):
		var ev: Dictionary = ev_list[i]
		var eb: float = float(ev.get("beat", 0.0))
		var dur: float = _event_dur(ev)
		var nx: float = hit_x + (eb - display_beat) * px_per_beat
		var visible_on_staff: bool = (nx >= track_x + 4.0 and nx <= staff_right - 10.0)
		var is_rest: bool = _is_rest_event(ev)

		var midis: Array[int] = []
		if not is_rest:
			if ev.has("midis"):
				var raw_midis: Array = ev["midis"]
				for rm in raw_midis:
					var mv: int = int(rm)
					if mv >= 0:
						midis.append(mv)
			if midis.is_empty():
				var sm: int = int(ev.get("midi", 60))
				if sm >= 0:
					midis.append(sm)
			midis.sort()
			if midis.is_empty():
				is_rest = true

		var primary_midi: int = midis[0] if not midis.is_empty() else -1
		var target_clef: String = clef
		var t_y: float = top_single
		var b_y: float = bot_single
		if is_lh_stream:
			target_clef = "bass"
			t_y = top_bass
			b_y = bot_bass
		elif is_grand:
			if has_lh:
				# Two-hand Grand Staff: keep Right Hand on Treble staff so RH & LH never collide
				target_clef = "treble"
				t_y = top_treble
				b_y = bot_treble
			else:
				if is_rest or primary_midi >= 60:
					target_clef = "treble"
					t_y = top_treble
					b_y = bot_treble
				else:
					target_clef = "bass"
					t_y = top_bass
					b_y = bot_bass

		var is_cur: bool = (not is_lh_stream and i == active_idx) or (is_lh_stream and absf(eb - display_beat) < 0.08 and not bool(ev.get("hit", false)))
		var is_hit: bool = bool(ev.get("hit", false))
		var is_missed: bool = bool(ev.get("missed", false))

		var note_col: Color = ink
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
			"nx": nx,
			"ny": ny,
			"visible": visible_on_staff,
			"is_rest": is_rest,
			"midis": midis,
			"midi": primary_midi,
			"step": step,
			"acc": acc,
			"disp_name": disp_name,
			"target_clef": target_clef,
			"top_y": t_y,
			"bottom_y": b_y,
			"col": note_col,
			"is_cur": is_cur,
			"is_hit": is_hit,
			"tied_to_next": bool(ev.get("tied_to_next", false)),
			"beamed": false,
			"stem_dir": -1.0 if step < 4 else 1.0,
		})

	# 2. Identify Beamed Eighth-Note Groups (adjacent visible non-rest single eighths in same beat-group & measure!)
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
		var m_first: int = int(floor(b_first / float(bpb)))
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
			var m_nxt: int = int(floor(b_nxt / float(bpb)))
			var sub_nxt: int = int(floor(fposmod(b_nxt, float(bpb)) / group_span))
			if str(nxt["target_clef"]) != clef_first or m_nxt != m_first or sub_nxt != sub_first:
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

	# 3. Draw Ties connecting tied notes to the next non-rest note on the same staff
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
		var x1: float = float(cur["nx"])
		var x2: float = float(nxt["nx"])
		if x2 < track_x + 4.0 or x1 > staff_right - 6.0:
			continue
		var rx: float = line_gap * 0.54
		var ry: float = line_gap * 0.40
		var curve_dir: float = -float(cur["stem_dir"]) # Curve away from the stem!
		var tx1: float = clampf(x1 + rx * 0.55, track_x + 4.0, staff_right - 6.0)
		var tx2: float = clampf(x2 - rx * 0.55, track_x + 4.0, staff_right - 6.0)
		var ty1: float = float(cur["ny"]) + curve_dir * ry * 1.10
		var ty2: float = float(nxt["ny"]) + curve_dir * ry * 1.10
		var tie_col: Color = cur["col"]
		StaffWidget.draw_tie(self, Vector2(tx1, ty1), Vector2(tx2, ty2), curve_dir, line_gap, tie_col)

	# 4. Draw Visible Chords, Notes, Rests, Labels & Chord Symbols
	for item in items:
		if not bool(item["visible"]):
			continue
		var ev: Dictionary = item["ev"]
		var nx: float = float(item["nx"])
		var dur: float = float(item["dur"])
		var col: Color = item["col"]
		var is_cur: bool = bool(item["is_cur"])
		var is_hit: bool = bool(item["is_hit"])

		# Chord symbol neatly above the staff (RH/primary stream only, collision-guarded!)
		if not is_lh_stream and font != null:
			var ch := str(ev.get("chord", ""))
			if not ch.is_empty() and ch != last_chord_drawn and nx >= track_x:
				var ch_w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, chord_font_sz).x
				var ch_x := clampf(nx - 8.0, track_x + 2.0, staff_right - ch_w - 4.0)
				if ch_x >= last_chord_end_x + 6.0 and nx <= staff_right - 12.0:
					last_chord_drawn = ch
					last_chord_end_x = ch_x + ch_w
					draw_string(font, Vector2(ch_x, chord_y), ch, HORIZONTAL_ALIGNMENT_LEFT, ch_w + 6.0, chord_font_sz, UITheme.BLUE_SHADOW)

		if bool(item["is_rest"]):
			if is_cur:
				var rest_cy: float = float(item["top_y"]) + line_gap * 2.0
				draw_circle(Vector2(nx, rest_cy), line_gap * 1.05, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.28))
			StaffWidget.draw_rest(self, dur, nx, float(item["top_y"]), line_gap, col)
			continue

		var midis: Array[int] = item["midis"]
		if midis.size() >= 2:
			_draw_staff_chord(midis, dur, str(item["target_clef"]), nx, float(item["bottom_y"]), line_gap, col, is_cur, is_lh_stream)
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
				is_lh_stream
			)

		# Compact note name below the staff ONLY in Guided mode (cue_stage == 0, hidden in Bridge & Sight-Read!)
		if show_note_labels and not is_lh_stream and font != null and nx >= track_x + 4.0 and nx <= staff_right - 10.0:
			var raw_lbl := str(ev.get("label", ""))
			var m_val: int = int(item["midi"])
			var ntxt: String = raw_lbl
			if ntxt.is_empty() or ((key_uses_flats or key_signature != "C") and ntxt == MusicTheory.midi_to_full_name(m_val)):
				ntxt = str(item["disp_name"])
			var lbl_w := maxf(24.0, font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, note_font_sz).x + 2.0)
			var lx := clampf(nx - lbl_w * 0.5, track_x + 2.0, staff_right - lbl_w)
			if lx >= last_label_end_x + 3.0 or is_cur:
				last_label_end_x = lx + lbl_w
				var lcol := UITheme.ORANGE_SHADOW if is_cur else (UITheme.GREEN_SHADOW if is_hit else UITheme.TEXT_MUTED)
				draw_string(font, Vector2(lx, label_y), ntxt, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, note_font_sz, lcol)

	# 5. Draw Beamed Eighth-Note Stems & Connecting Slanted Beams
	for grp in beam_groups:
		var first_it: Dictionary = items[int(grp[0])]
		var last_it: Dictionary = items[int(grp[grp.size() - 1])]
		var stem_dir: float = float(first_it["stem_dir"])
		var rx: float = line_gap * 0.54
		var sx_first: float = float(first_it["nx"]) + (-stem_dir) * rx * 0.88
		var sx_last: float = float(last_it["nx"]) + (-stem_dir) * rx * 0.88
		var ny_first: float = float(first_it["ny"])
		var ny_last: float = float(last_it["ny"])

		var base_len: float = line_gap * 2.85
		var min_len: float = line_gap * 2.05
		var t0: float = ny_first + stem_dir * base_len
		var t1: float = ny_last + stem_dir * base_len
		var max_dy: float = line_gap * 1.15
		if absf(t1 - t0) > max_dy:
			var mid_t: float = (t0 + t1) * 0.5
			var sgn: float = 1.0 if t1 > t0 else -1.0
			t0 = mid_t - sgn * max_dy * 0.5
			t1 = mid_t + sgn * max_dy * 0.5

		# Guarantee every note in the group maintains crisp minimum stem height to the beam line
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
			draw_line(Vector2(sx_k, float(it["ny"])), Vector2(sx_k, by_k), col_k, 2.0, true)

		var beam_col: Color = first_col if all_same_col else ink
		var beam_thick: float = clampf(line_gap * 0.34, 3.0, 4.8)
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
	skip_stem: bool = false,
	soft_halo: bool = false
) -> void:
	var info := MusicTheory.midi_to_staff_step_in_key(midi, target_clef, key_signature, prefer_flats)
	var step: int = int(info["step"])
	var acc: String = str(info["accidental"])
	var ny := bottom_y - float(step) * (line_gap * 0.5)
	var ink := INK_COLOR

	# Active note soft gold spotlight halo
	if is_active:
		var halo_a: float = 0.22 if soft_halo else 0.34
		draw_circle(Vector2(nx, ny), line_gap * 1.15, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, halo_a))
		draw_arc(Vector2(nx, ny), line_gap * 1.15, 0.0, TAU, 24, UITheme.ORANGE if not soft_halo else UITheme.YELLOW_SHADOW, 1.6 if soft_halo else 2.0, true)

	# Ledger lines below staff (step <= -2)
	if step <= -2:
		var s := -2
		while s >= step:
			var ly := bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ink, 1.6)
			s -= 2

	# Ledger lines above staff (step >= 10)
	if step >= 10:
		var s2 := 10
		while s2 <= step:
			var ly := bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.92, ly), Vector2(nx + line_gap * 0.92, ly), ink, 1.6)
			s2 += 2

	# Rhythm-accurate notehead: hollow for half (>=1.75b) / whole (>=3.5b), filled for quarter/eighth
	var is_whole := dur >= 3.5
	var is_hollow := dur >= 1.75
	var is_eighth := dur <= 0.62
	var is_dotted := (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15) or (absf(dur - 0.75) < 0.1)

	var rx := line_gap * ((0.68 if is_whole else 0.60) if size.x < 520.0 else (0.62 if is_whole else 0.54))
	var ry := line_gap * (0.45 if size.x < 520.0 else 0.40)
	_draw_notehead_oval(Vector2(nx, ny), rx, ry, col, not is_hollow)

	# Stem & Eighth-note Flag (omitted on whole notes or beamed groups)
	if not is_whole and not skip_stem:
		var stem_len := line_gap * 2.85
		var stem_w := 2.3 if size.x < 520.0 else 2.0
		if step < 4:
			var sx := nx + rx * 0.88
			var tip := Vector2(sx, ny - stem_len)
			draw_line(Vector2(sx, ny), tip, col, stem_w, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, -1.0, line_gap, col)
		else:
			var sx := nx - rx * 0.88
			var tip := Vector2(sx, ny + stem_len)
			draw_line(Vector2(sx, ny), tip, col, stem_w, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, 1.0, line_gap, col)

	# Augmentation dot (dotted quarter / dotted half / dotted eighth)
	if is_dotted:
		var dot_y := ny - line_gap * 0.22 if (posmod(step, 2) == 0) else ny
		draw_circle(Vector2(nx + rx + clampf(line_gap * 0.36, 3.8, 5.5), dot_y), clampf(line_gap * 0.17, 1.9, 2.6), col)

	# Crisp procedural vector accidental (#, b, n)
	if not acc.is_empty():
		StaffWidget.draw_accidental(self, acc, Vector2(nx - line_gap * 1.15, ny), line_gap * 1.02, col)


func _draw_staff_chord(
	midis: Array[int],
	dur: float,
	target_clef: String,
	nx: float,
	bottom_y: float,
	line_gap: float,
	col: Color,
	is_active: bool,
	soft_halo: bool
) -> void:
	var ink := INK_COLOR
	var is_whole := dur >= 3.5
	var is_hollow := dur >= 1.75
	var is_eighth := dur <= 0.62
	var is_dotted := (absf(dur - 1.5) < 0.15) or (absf(dur - 3.0) < 0.15) or (absf(dur - 0.75) < 0.1)
	var rx := line_gap * ((0.68 if is_whole else 0.60) if size.x < 520.0 else (0.62 if is_whole else 0.54))
	var ry := line_gap * (0.45 if size.x < 520.0 else 0.40)

	var notes_info: Array[Dictionary] = []
	var min_step: int = 999
	var max_step: int = -999
	var sum_step: float = 0.0
	for m in midis:
		var info := MusicTheory.midi_to_staff_step_in_key(m, target_clef, key_signature, prefer_flats)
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

	# Active spotlight spanning the chord
	if is_active:
		var mid_ny: float = (float(notes_info[0]["ny"]) + float(notes_info[notes_info.size() - 1]["ny"])) * 0.5
		var halo_r: float = maxf(line_gap * 1.15, absf(float(notes_info[0]["ny"]) - float(notes_info[notes_info.size() - 1]["ny"])) * 0.5 + line_gap * 0.7)
		draw_circle(Vector2(nx, mid_ny), halo_r, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.18 if soft_halo else 0.28))

	# Ledger lines below & above
	if min_step <= -2:
		var s := -2
		while s >= min_step:
			var ly := bottom_y - float(s) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), ink, 1.5)
			s -= 2
	if max_step >= 10:
		var s2 := 10
		while s2 <= max_step:
			var ly := bottom_y - float(s2) * (line_gap * 0.5)
			draw_line(Vector2(nx - line_gap * 0.95, ly), Vector2(nx + line_gap * 0.95, ly), ink, 1.5)
			s2 += 2

	# Draw noteheads (offsetting adjacent seconds cleanly) + dots + staggered accidentals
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
			var dot_y := ny - line_gap * 0.22 if (posmod(st, 2) == 0) else ny
			draw_circle(Vector2(maxf(nx, head_x) + rx + clampf(line_gap * 0.36, 3.8, 5.5), dot_y), clampf(line_gap * 0.16, 1.8, 2.5), col)
		var acc: String = str(ni["acc"])
		if not acc.is_empty():
			if abs(st - last_acc_step) < 4:
				acc_slot += 1
			else:
				acc_slot = 0
			last_acc_step = st
			var acc_x: float = nx - line_gap * (1.15 + float(acc_slot) * 0.85)
			StaffWidget.draw_accidental(self, acc, Vector2(acc_x, ny), line_gap * 0.98, col)

	# Unified chord stem connecting bottom notehead through top notehead
	if not is_whole:
		var stem_len := line_gap * 2.65
		var y_bot: float = bottom_y - float(min_step) * (line_gap * 0.5)
		var y_top: float = bottom_y - float(max_step) * (line_gap * 0.5)
		if stem_up:
			var sx := nx + rx * 0.88
			var tip := Vector2(sx, y_top - stem_len)
			draw_line(Vector2(sx, y_bot), tip, col, 2.0, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, -1.0, line_gap, col)
		else:
			var sx := nx - rx * 0.88
			var tip := Vector2(sx, y_bot + stem_len)
			draw_line(Vector2(sx, y_top), tip, col, 2.0, true)
			if is_eighth:
				StaffWidget.draw_eighth_flag(self, tip, 1.0, line_gap, col)


func _draw_notehead_oval(center: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	var segs := 18
	var tilt := -0.25
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		var px := cos(a) * rx
		var py := sin(a) * ry
		var rx_p := px * cos(tilt) - py * sin(tilt)
		var ry_p := px * sin(tilt) + py * cos(tilt)
		pts.append(center + Vector2(rx_p, ry_p))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		# Cream interior so staff lines don't cut through hollow half/whole notes
		draw_colored_polygon(pts, PAPER_COLOR)
		pts.append(pts[0])
		draw_polyline(pts, col, 2.5, true)


func _draw_clef_glyph(cx: float, top_y: float, gap: float, clef_kind: String) -> void:
	var badge_col := UITheme.BLUE_SHADOW if clef_kind == "treble" else UITheme.PURPLE_SHADOW
	var center_y := top_y + gap * 2.0
	if clef_kind == "treble":
		var g_y := top_y + gap * 3.0
		draw_line(Vector2(cx, top_y - gap * 0.55), Vector2(cx, top_y + gap * 4.45), badge_col, 2.4, true)
		draw_arc(Vector2(cx, g_y), gap * 0.64, 0.0, TAU, 22, badge_col, 2.4, true)
		draw_arc(Vector2(cx + gap * 0.18, top_y + gap * 0.8), gap * 0.66, -PI * 0.6, PI * 0.65, 18, badge_col, 2.4, true)
	else:
		var f_y := top_y + gap
		draw_circle(Vector2(cx - gap * 0.38, f_y), clampf(gap * 0.34, 2.8, 4.2), badge_col)
		draw_arc(Vector2(cx - gap * 0.14, center_y), gap * 1.02, -PI * 0.6, PI * 0.45, 20, badge_col, 2.5, true)
		draw_circle(Vector2(cx + gap * 0.88, f_y - gap * 0.42), clampf(gap * 0.21, 1.8, 2.6), badge_col)
		draw_circle(Vector2(cx + gap * 0.88, f_y + gap * 0.42), clampf(gap * 0.21, 1.8, 2.6), badge_col)


# ==============================================================================
# 2. VOCAL PITCH BAR (Singing ONLY — displays note name + solfege clearly!)
# ==============================================================================
func _draw_vocal_pitch_bar(font: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#262233"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4E4563"), false, 2.5)

	var metrics := get_layout_metrics()
	var is_narrow: bool = bool(metrics["is_narrow"])
	var is_mob: bool = size.x < 520.0
	var top_strip_h: float = float(metrics["top_strip_h"])
	var left_w: float = float(metrics["left_w"])
	var track_x: float = float(metrics["track_x"])
	var track_w: float = float(metrics["track_w"])
	var lvl_col := UITheme.GREEN if level_num == 1 else (UITheme.BLUE if level_num == 2 else (UITheme.ORANGE if level_num == 3 else UITheme.RED))
	var eff_stage: int = get_effective_cue_stage()

	var cur_note_str := "--"
	var cur_solf_str := ""
	if not events.is_empty():
		var idx := clampi(active_idx, 0, events.size() - 1)
		if _is_rest_event(events[idx]):
			cur_note_str = "REST"
			cur_solf_str = "Breath"
		else:
			var cm := int(events[idx].get("midi", 60))
			cur_note_str = MusicTheory.midi_to_full_name(cm)
			cur_solf_str = MusicTheory.midi_to_solfege(cm)
	var heard_str := str(_live_pitch_info.get("full_name", "--")) if bool(_live_pitch_info.get("detected", false)) else "--"

	var lane := Rect2(track_x, 8.0, track_w, size.y - 16.0)
	if is_narrow:
		# Prominent top vocal metadata strip preserving big NOTE + Solfege & HEARD readout!
		draw_rect(Rect2(4.0, 4.0, size.x - 8.0, top_strip_h), Color("#342D45"), true)
		draw_rect(Rect2(4.0, 4.0, 5.0, top_strip_h), lvl_col, true)
		if font != null:
			var hdr_fs: int = 15 if is_mob else 13
			var hdr_y: float = 4.0 + top_strip_h * 0.5 + 5.5
			var note_txt := "NOTE: %s (%s)" % [cur_note_str, cur_solf_str]
			draw_string(font, Vector2(13.0, hdr_y), note_txt, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.48, hdr_fs, Color("#FFE28A"))
			draw_string(font, Vector2(size.x * 0.48, hdr_y), "HEARD: %s" % heard_str, HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.34, hdr_fs, Color("#B9E3C6"))
			if _timing_timer > 0.0 and not _timing_label.is_empty():
				_draw_timing_pill(font, size.x - 8.0, 4.0 + top_strip_h * 0.5, 12 if is_mob else 11, minf(80.0, size.x * 0.2))
			else:
				draw_string(font, Vector2(size.x - 58.0, hdr_y), "%d/%d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_RIGHT, 48.0, 13 if is_mob else 12, Color("#EFE6D5"))
		lane = Rect2(track_x, 4.0 + top_strip_h + 4.0, track_w, maxf(84.0, size.y - top_strip_h - 14.0))
	else:
		# Left Info Strip (Always displays the active singing Note + Solfege!)
		draw_rect(Rect2(6.0, 6.0, left_w - 12.0, size.y - 12.0), Color("#342D45"), true)
		draw_rect(Rect2(6.0, 6.0, 6.0, size.y - 12.0), lvl_col, true)

		if font != null:
			draw_string(font, Vector2(18.0, 24.0), "LEVEL %d · %s" % [level_num, culture_text], HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, lvl_col.lightened(0.25))
			# Prominent Target Note Card inside the Pitch Bar panel!
			var badge_r := Rect2(16.0, 34.0, left_w - 28.0, 44.0)
			draw_rect(badge_r, Color("#241F32"), true)
			draw_rect(badge_r, UITheme.YELLOW, false, 2.0)
			draw_string(font, Vector2(22.0, 52.0), "NOTE: %s (%s)" % [cur_note_str, cur_solf_str], HORIZONTAL_ALIGNMENT_LEFT, badge_r.size.x - 10.0, 14, Color("#FFE28A"))
			draw_string(font, Vector2(22.0, 70.0), "HEARD: %s" % heard_str, HORIZONTAL_ALIGNMENT_LEFT, badge_r.size.x - 10.0, 12, Color("#B9E3C6"))

			draw_string(font, Vector2(18.0, 102.0), "Hits: %d / %d" % [hits, events.size()], HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, Color("#EFE6D5"))
			if combo >= 2:
				draw_string(font, Vector2(18.0, 122.0), "Combo x%d!" % combo, HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 13, UITheme.YELLOW)
			else:
				draw_string(font, Vector2(18.0, 122.0), "Wait Mode" if wait_mode else "Band Mode", HORIZONTAL_ALIGNMENT_LEFT, left_w - 26.0, 12, Color("#B5ACC9"))
			var v_pill_cy: float = minf(146.0, size.y - 22.0)
			if v_pill_cy >= 142.0:
				_draw_timing_pill(font, left_w - 12.0, v_pill_cy, 13, left_w - 28.0)

	draw_rect(lane, Color("#1D1A28"), true)

	if events.is_empty():
		return

	var visible_beats: float = float(metrics["visible_beats"])
	var px_per_beat: float = float(metrics["px_per_beat"])
	var lead_in_beats: float = float(metrics["lead_in_beats"])
	var hit_x := track_x + px_per_beat * lead_in_beats
	var display_beat := current_beat
	if wait_mode and active_idx < events.size():
		display_beat = float(events[active_idx]["beat"])

	var bpb := _get_resolved_beats_per_bar()
	var min_b := int(floor(display_beat - 2.0))
	var max_b := int(ceil(display_beat + visible_beats + 1.0))
	for b in range(min_b, max_b + 1):
		if b < 0:
			continue
		var bx := hit_x + (float(b) - display_beat) * px_per_beat
		if bx < lane.position.x or bx > lane.end.x:
			continue
		var is_bar := (b % bpb == 0)
		draw_line(Vector2(bx, lane.position.y), Vector2(bx, lane.end.y), Color(1.0, 0.96, 0.88, 0.25 if is_bar else 0.09), 2.0 if is_bar else 1.0)

	var lo_m := 999
	var hi_m := 0
	for ev in events:
		if _is_rest_event(ev):
			continue
		var mv: int = int(ev.get("midi", 60))
		lo_m = mini(lo_m, mv)
		hi_m = maxi(hi_m, mv)
	if lo_m > hi_m:
		lo_m = 60
		hi_m = 72
	var lo_f := float(lo_m - 2)
	var hi_f := float(hi_m + 2)
	var span := maxf(8.0, hi_f - lo_f)

	var chord_y := lane.position.y + (18.0 if is_mob else 15.0)
	var notes_top := lane.position.y + (26.0 if is_mob else 22.0)
	var notes_h := maxf(54.0, lane.size.y - (32.0 if is_mob else 28.0))
	var block_h := 30.0 if is_mob else 24.0
	var chord_fs: int = 15 if is_mob else 12
	var bar_lbl_fs: int = 15 if is_mob else 12
	var axis_fs: int = 13 if is_mob else 9
	var axis_gap: float = 20.0 if is_mob else 16.0
	var last_chord_drawn := ""
	var last_chord_end_x := -9999.0

	# Natural-note horizontal pitch ruler so rising & falling voice height is crystal clear!
	var last_grid_y := 99999.0
	for gm in range(int(ceil(lo_f)), int(floor(hi_f)) + 1):
		if MusicTheory.is_black_key(gm):
			continue
		var gy := _vocal_midi_to_y(float(gm), lo_f, span, notes_top, notes_h, block_h)
		var is_c := (posmod(gm, 12) == 0)
		draw_line(
			Vector2(lane.position.x, gy),
			Vector2(lane.end.x, gy),
			Color(1.0, 0.97, 0.90, 0.16 if is_c else 0.08),
			1.0
		)
		if font != null and absf(gy - last_grid_y) >= axis_gap:
			last_grid_y = gy
			var axis_col := Color("#D7E1F7") if (is_mob and is_c) else (Color("#A6B4D2") if is_mob else Color(0.72, 0.76, 0.88, 0.55))
			draw_string(font, Vector2(lane.position.x + 4.0, gy + 4.5), MusicTheory.midi_to_full_name(gm), HORIZONTAL_ALIGNMENT_LEFT, 36.0, axis_fs, axis_col)

	var active_target_y: float = -1.0
	var active_target_midi: int = -1

	for i in range(events.size()):
		var ev: Dictionary = events[i]
		if _is_rest_event(ev):
			continue
		var eb: float = float(ev.get("beat", 0.0))
		var dur: float = _event_dur(ev)
		var x1 := hit_x + (eb - display_beat) * px_per_beat
		var bw := maxf(32.0 if is_mob else (28.0 if is_narrow else 34.0), dur * px_per_beat - 5.0)
		var x2 := x1 + bw
		if x2 < lane.position.x or x1 > lane.end.x:
			continue

		var cx1 := maxf(lane.position.x + 2.0, x1)
		var cx2 := minf(lane.end.x - 2.0, x2)
		var cw := cx2 - cx1
		if cw <= 4.0:
			continue

		var ch := str(ev.get("chord", ""))
		if font != null and not ch.is_empty() and ch != last_chord_drawn and x1 >= lane.position.x:
			var ch_w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, chord_fs).x
			if cx1 + 2.0 >= last_chord_end_x + 6.0 and cx1 + 2.0 + ch_w <= lane.end.x - 4.0:
				last_chord_drawn = ch
				last_chord_end_x = cx1 + 2.0 + ch_w
				draw_string(font, Vector2(cx1 + 2.0, chord_y), ch, HORIZONTAL_ALIGNMENT_LEFT, ch_w + 6.0, chord_fs, Color("#F3D78B"))

		var m: int = int(ev.get("midi", 60))
		var center_y := _vocal_midi_to_y(float(m), lo_f, span, notes_top, notes_h, block_h)
		var by := center_y - block_h * 0.5

		var fill := UITheme.PURPLE if (eff_stage >= 1 or not color_notes) else MusicTheory.midi_to_color(m)
		if bool(ev.get("hit", false)):
			fill = UITheme.GREEN
		elif bool(ev.get("missed", false)):
			fill = Color("#575066")

		var br := Rect2(cx1, by, cw, block_h)
		draw_rect(br, fill, true)
		var is_cur := (i == active_idx)
		if is_cur:
			active_target_y = center_y
			active_target_midi = m
		draw_rect(br, UITheme.YELLOW if is_cur else Color(1, 1, 1, 0.65), false, 3.0 if is_cur else 1.5)

		if font != null and cw >= 26.0:
			var txt := str(ev.get("label", MusicTheory.midi_to_full_name(m)))
			var lbl_x := br.position.x + 5.0
			if is_cur and _voice_alpha > 0.05 and absf(br.position.x - hit_x) < 16.0:
				var cleared_x := hit_x + (15.0 if is_mob else 11.0)
				if cleared_x + 22.0 < br.end.x:
					lbl_x = cleared_x
			draw_string(font, Vector2(lbl_x, br.position.y + (20.5 if is_mob else 17.0)), txt, HORIZONTAL_ALIGNMENT_LEFT, maxf(16.0, br.end.x - lbl_x - 3.0), bar_lbl_fs, Color.WHITE)

	# Glowing Gold Target / Playhead Line (drawn behind live voice dot so the dot always shines clearly on top!)
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.30 + hit_flash * 0.45), 6.5 + hit_flash * 6.0)
	draw_line(Vector2(hit_x, lane.position.y), Vector2(hit_x, lane.end.y), UITheme.YELLOW, 2.8 if is_mob else 2.4)

	# Live Glowing Voice Pitch Line & Rising/Falling Dot right at the playhead!
	var curve_glow_w: float = 9.5 if is_mob else 7.5
	var curve_core_w: float = 4.0 if is_mob else 3.2
	var n_trail := _pitch_trail.size()
	if n_trail >= 2:
		var trail_w := clampf(hit_x - lane.position.x - 6.0, 44.0, 190.0)
		var dx := trail_w / float(MAX_TRAIL - 1)
		for i in range(1, n_trail):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			if not bool(a["detected"]) or not bool(b["detected"]):
				continue
			var age_a := float(n_trail - 1 - (i - 1))
			var age_b := float(n_trail - 1 - i)
			var x1 := hit_x - age_a * dx
			var x2 := hit_x - age_b * dx
			if x2 < lane.position.x:
				continue
			var y1 := _vocal_midi_to_y(float(a["midi"]), lo_f, span, notes_top, notes_h, block_h)
			var y2 := _vocal_midi_to_y(float(b["midi"]), lo_f, span, notes_top, notes_h, block_h)
			var fade := clampf(1.0 - (age_b / float(MAX_TRAIL)) * 0.68, 0.25, 1.0)
			var b_on := bool(b.get("on_target", false))
			var b_dir := int(b.get("dir", 0))
			var seg_col := Color("#6EEB83") if b_on else (Color("#FFB86C") if b_dir > 0 else Color("#7CE8FF"))
			draw_line(Vector2(maxf(lane.position.x, x1), y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.30 * fade), curve_glow_w, true)
			draw_line(Vector2(maxf(lane.position.x, x1), y1), Vector2(x2, y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.98 * fade), curve_core_w, true)

	if _voice_alpha > 0.02 and _smooth_voice_midi >= 0.0:
		var py := _vocal_midi_to_y(_smooth_voice_midi, lo_f, span, notes_top, notes_h, block_h)
		var on_cur := false
		var dir_cur := 0
		if active_target_midi >= 0:
			on_cur = MusicTheory.pitch_matches_target(_smooth_voice_midi, active_target_midi, 42.0, true)
			if not on_cur:
				var cmp2: float = _smooth_voice_midi
				while cmp2 < float(active_target_midi) - 6.0:
					cmp2 += 12.0
				while cmp2 > float(active_target_midi) + 6.0:
					cmp2 -= 12.0
				dir_cur = -1 if cmp2 < float(active_target_midi) else 1
		var v_col := Color("#6EEB83") if on_cur else (Color("#FFB86C") if dir_cur > 0 else Color("#7CE8FF"))
		var av := _voice_alpha

		# Subtle horizontal voice-level guide line across the active note zone
		var hx_end := minf(lane.end.x - 4.0, hit_x + px_per_beat * 1.4)
		var hx := maxf(lane.position.x + 4.0, hit_x - 28.0)
		while hx < hx_end:
			draw_line(Vector2(hx, py), Vector2(minf(hx_end, hx + 6.0), py), Color(v_col.r, v_col.g, v_col.b, 0.36 * av), 1.8 if is_mob else 1.5)
			hx += 11.0

		# Vertical tether + arrow toward target note bar when off-pitch
		if active_target_y >= 0.0 and not on_cur and absf(py - active_target_y) > 8.0:
			draw_line(Vector2(hit_x, py), Vector2(hit_x, active_target_y), Color(v_col.r, v_col.g, v_col.b, 0.45 * av), 2.4 if is_mob else 2.0, true)
			var adir := -1.0 if active_target_y < py else 1.0
			var tip_y := py + adir * (17.0 if is_mob else 13.5)
			var arrow_tri := PackedVector2Array([
				Vector2(hit_x, tip_y + adir * 6.0),
				Vector2(hit_x - 5.0, tip_y),
				Vector2(hit_x + 5.0, tip_y),
			])
			draw_colored_polygon(arrow_tri, Color(v_col.r, v_col.g, v_col.b, 0.92 * av))

		# Luminous Live Voice Dot
		var dot_r: float = 11.0 if is_mob else 7.2
		var core_r: float = 4.8 if is_mob else 3.4
		var halo_r := (16.5 if is_mob else 11.5) + 1.8 * sin(_voice_pulse * 8.0)
		draw_circle(Vector2(hit_x, py), halo_r, Color(v_col.r, v_col.g, v_col.b, 0.32 * av))
		draw_circle(Vector2(hit_x, py), dot_r, Color(v_col.r, v_col.g, v_col.b, 0.98 * av))
		draw_circle(Vector2(hit_x, py), core_r, Color(1.0, 1.0, 1.0, 0.98 * av))

	_draw_count_in_overlay(font)


func _vocal_midi_to_y(midi_f: float, lo_f: float, span: float, notes_top: float, notes_h: float, block_h: float) -> float:
	var norm := clampf((midi_f - lo_f) / maxf(1.0, span), 0.0, 1.0)
	return notes_top + block_h * 0.5 + (1.0 - norm) * maxf(1.0, notes_h - block_h)


func _draw_count_in_overlay(font: Font) -> void:
	if count_in_num > 0 and font != null:
		var cr := Rect2(size.x * 0.5 - 95.0, size.y * 0.5 - 22.0, 190.0, 44.0)
		draw_rect(cr, Color(UITheme.YELLOW.r, UITheme.YELLOW.g, UITheme.YELLOW.b, 0.95), true)
		draw_rect(cr, Color.WHITE, false, 2.5)
		draw_string(font, Vector2(cr.position.x, cr.position.y + 29.0), "GET READY: %d" % count_in_num, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, UITheme.TEXT_DARK)
