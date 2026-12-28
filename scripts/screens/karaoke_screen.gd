class_name KaraokeScreen
extends VBoxContainer

# Singing Karaoke Mode with:
# - Live scrolling Pitch Lane + synchronized Lyrics
# - Precision PitchMeterWidget showing exact cents error (-50c Flat ... 0c IN TUNE ... +50c Sharp)
# - Vocal Trouble-Note Coach: detects notes the singer struggled with and launches a slow-loop coaching drill!
# - YouTube URL Importer (lyrics + pitch extraction via yt-dlp/ffmpeg) + LRC/VTT/Plain lyrics paste!

signal celebration_requested

var _chart: Dictionary = {}
var _events: Array = []
var _playing: bool = false
var _play_time: float = 0.0
var _speed: float = 1.0
var _guide_voice: bool = true
var _last_triggered_idx: int = -1
var _pitch_trail: Array[Dictionary] = [] # [{t: float, midi: float, on_target: bool}]
var _event_stats: Array[Dictionary] = [] # per-event {hits, samples, sum_cents}
var _coaching_mode: bool = false
var _coach_trouble_list: Array[Dictionary] = []

var _song_flow: HFlowContainer
var _mascot: MascotWidget
var _canvas: Control
var _lyric_curr_lbl: Label
var _lyric_next_lbl: Label
var _pitch_meter: PitchMeterWidget
var _play_btn: Button
var _speed_btn: Button
var _guide_btn: Button
var _coach_card: PanelContainer
var _coach_summary_lbl: Label
var _coach_drill_btn: Button
var _import_panel: PanelContainer
var _yt_url_input: LineEdit
var _paste_title_input: LineEdit
var _paste_text_input: TextEdit
var _import_status_lbl: Label
var _pitch_only_check: CheckBox

const WINDOW_PAST := 1.2
const WINDOW_FUTURE := 4.0


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_build_ui()
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	_load_builtin_song(0)


func _build_ui() -> void:
	# Header row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	add_child(hdr)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(72, 72)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mascot.set_character("bramble")
	_mascot.set_mood("singing")
	hdr.add_child(_mascot)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(tv)
	tv.add_child(UITheme.make_label("Singing Karaoke & Vocal Coach", 24, UITheme.TEXT_DARK))
	tv.add_child(UITheme.make_label("Sing along with live pitch tracking, a precision pitch meter, and automatic trouble-note coaching!", 14, UITheme.TEXT_MUTED))

	var import_toggle := Button.new()
	import_toggle.text = "+ YouTube / Lyrics"
	import_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(import_toggle, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	import_toggle.pressed.connect(func(): _import_panel.visible = not _import_panel.visible)
	hdr.add_child(import_toggle)

	# Collapsible YouTube / Lyrics Import Panel
	_import_panel = PanelContainer.new()
	_import_panel.visible = false
	_import_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#FBF1EE"), UITheme.RED, 16, 2, 3))
	add_child(_import_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	_import_panel.add_child(iv)
	iv.add_child(UITheme.make_label("Import a Song from YouTube URL (Desktop yt-dlp) or Paste Lyrics", 16, UITheme.TEXT_DARK))

	var yt_row := HBoxContainer.new()
	yt_row.add_theme_constant_override("separation", 8)
	iv.add_child(yt_row)

	_yt_url_input = LineEdit.new()
	_yt_url_input.placeholder_text = "Paste YouTube URL (https://www.youtube.com/watch?v=...)..."
	_yt_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yt_url_input.custom_minimum_size = Vector2(0, 40)
	yt_row.add_child(_yt_url_input)

	var yt_btn := Button.new()
	yt_btn.text = "Import YouTube"
	UITheme.style_button(yt_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	yt_btn.pressed.connect(_on_import_youtube)
	yt_row.add_child(yt_btn)

	_pitch_only_check = CheckBox.new()
	_pitch_only_check.text = "Extract melody pitch from audio (uses ffmpeg + built-in YIN pitch detector)"
	_pitch_only_check.button_pressed = true
	_pitch_only_check.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	iv.add_child(_pitch_only_check)

	iv.add_child(UITheme.make_label("Or Paste Lyrics Offline (Plain text, LRC [00:12.50], or WebVTT):", 14, UITheme.TEXT_MUTED))
	_paste_title_input = LineEdit.new()
	_paste_title_input.placeholder_text = "Song Title..."
	iv.add_child(_paste_title_input)

	_paste_text_input = TextEdit.new()
	_paste_text_input.placeholder_text = "[00:01.00] Paste timestamped LRC/VTT lyrics or plain song lines here..."
	_paste_text_input.custom_minimum_size = Vector2(0, 72)
	iv.add_child(_paste_text_input)

	var paste_row := HBoxContainer.new()
	paste_row.add_theme_constant_override("separation", 10)
	iv.add_child(paste_row)

	var paste_btn := Button.new()
	paste_btn.text = "Create Karaoke Track"
	UITheme.style_button(paste_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	paste_btn.pressed.connect(_on_create_from_paste)
	paste_row.add_child(paste_btn)

	_import_status_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_import_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_row.add_child(_import_status_lbl)

	# Song Picker Row
	_song_flow = HFlowContainer.new()
	_song_flow.add_theme_constant_override("h_separation", 8)
	_song_flow.add_theme_constant_override("v_separation", 8)
	add_child(_song_flow)
	_rebuild_song_buttons()

	# Main Karaoke Stage Card
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BG_CARD, UITheme.ROSE, 18, 2, 4))
	add_child(stage)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	stage.add_child(sv)

	# Big Karaoke Lyrics Banner (Warm Koriko Twilight)
	var lyr_panel := PanelContainer.new()
	lyr_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#2D263C"), UITheme.PURPLE, 14, 2, 0))
	sv.add_child(lyr_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	lyr_panel.add_child(lv)
	_lyric_curr_lbl = UITheme.make_label("Press SING KARAOKE to start!", 22, Color("#F3CB76"), HORIZONTAL_ALIGNMENT_CENTER)
	lv.add_child(_lyric_curr_lbl)
	_lyric_next_lbl = UITheme.make_label("", 14, Color("#C9C2E6"), HORIZONTAL_ALIGNMENT_CENTER)
	lv.add_child(_lyric_next_lbl)

	# Scrolling Pitch + Lyric Canvas
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(320, 188)
	_canvas.draw.connect(_draw_karaoke_canvas)
	sv.add_child(_canvas)

	# Precision Pitch Meter right under the scrolling lane!
	_pitch_meter = PitchMeterWidget.new()
	_pitch_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	_pitch_meter.tolerance_cents = 28.0
	sv.add_child(_pitch_meter)

	# Transport Controls
	var ctrl := HFlowContainer.new()
	ctrl.add_theme_constant_override("h_separation", 10)
	ctrl.add_theme_constant_override("v_separation", 8)
	sv.add_child(ctrl)

	_play_btn = Button.new()
	_play_btn.text = "SING KARAOKE!"
	_play_btn.custom_minimum_size = Vector2(170, 48)
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	_play_btn.pressed.connect(_toggle_play)
	ctrl.add_child(_play_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "Speed: 1.0x"
	UITheme.style_outline_button(_speed_btn, UITheme.BLUE, UITheme.BLUE_SHADOW, 14)
	_speed_btn.pressed.connect(_toggle_speed)
	ctrl.add_child(_speed_btn)

	_guide_btn = Button.new()
	_guide_btn.text = "Guide Voice: ON"
	UITheme.style_outline_button(_guide_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, 14)
	_guide_btn.pressed.connect(func():
		_guide_voice = not _guide_voice
		_guide_btn.text = "Guide Voice: ON" if _guide_voice else "Guide Voice: OFF"
	)
	ctrl.add_child(_guide_btn)

	# Vocal Coach Trouble-Note Feedback Card
	_coach_card = PanelContainer.new()
	_coach_card.visible = false
	_coach_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#F6FFF0"), UITheme.GREEN, 16, 2, 3))
	add_child(_coach_card)

	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 12)
	_coach_card.add_child(chb)

	_coach_summary_lbl = UITheme.make_label("", 15, UITheme.TEXT_DARK)
	_coach_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chb.add_child(_coach_summary_lbl)

	_coach_drill_btn = Button.new()
	_coach_drill_btn.text = "Coach Tricky Notes!"
	_coach_drill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_coach_drill_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)
	_coach_drill_btn.pressed.connect(_start_trouble_note_coach)
	chb.add_child(_coach_drill_btn)


func _rebuild_song_buttons() -> void:
	for c in _song_flow.get_children():
		c.queue_free()

	for i in range(MusicTheory.KARAOKE_SONGS.size()):
		var s: Dictionary = MusicTheory.KARAOKE_SONGS[i]
		var b := Button.new()
		b.text = str(s["title"])
		UITheme.style_outline_button(b, UITheme.PURPLE, UITheme.TEXT_DARK, 14)
		var idx := i
		b.pressed.connect(func(): _load_builtin_song(idx))
		_song_flow.add_child(b)

	for saved in YouTubeImporter.list_saved_songs():
		var b := Button.new()
		b.text = "[YT] " + str(saved.get("title", "Imported"))
		UITheme.style_outline_button(b, UITheme.RED, UITheme.RED_SHADOW, 14)
		var chart_copy := saved
		b.pressed.connect(func(): load_chart(chart_copy))
		_song_flow.add_child(b)


func _load_builtin_song(idx: int) -> void:
	var s: Dictionary = MusicTheory.KARAOKE_SONGS[clampi(idx, 0, MusicTheory.KARAOKE_SONGS.size() - 1)]
	load_chart(MusicTheory.build_karaoke_chart(s, AppState.get_vocal_range_id()))


func load_chart(chart: Dictionary, is_coach_drill: bool = false) -> void:
	stop_karaoke()
	_chart = chart
	_events = chart.get("events", [])
	_coaching_mode = is_coach_drill
	_play_time = 0.0
	_last_triggered_idx = -1
	_pitch_trail.clear()
	_reset_stats()
	_coach_card.visible = false
	_lyric_curr_lbl.text = "%s — Press SING KARAOKE!" % str(chart.get("title", "Song"))
	_lyric_next_lbl.text = "Vocal Coach Drill (slow & steady!)" if is_coach_drill else str(chart.get("artist", ""))
	if not _events.is_empty():
		_pitch_meter.set_target_midi(int(_events[0]["midi"]), MusicTheory.INSTRUMENT_VOICE)
	_canvas.queue_redraw()


func _reset_stats() -> void:
	_event_stats.clear()
	for _ev in _events:
		_event_stats.append({"hits": 0, "samples": 0, "sum_cents": 0.0})


func stop_karaoke() -> void:
	_playing = false
	MicPitchEngine.stop_listening()
	AudioEngine.stop_all()
	if _play_btn != null:
		_play_btn.text = "SING KARAOKE!"
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)


func _toggle_play() -> void:
	if _playing:
		stop_karaoke()
	else:
		if _events.is_empty():
			return
		_playing = true
		_play_time = 0.0
		_last_triggered_idx = -1
		_pitch_trail.clear()
		_reset_stats()
		_coach_card.visible = false
		_play_btn.text = "STOP"
		UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 16)
		MicPitchEngine.start_listening()


func _toggle_speed() -> void:
	if _speed > 0.85:
		_speed = 0.72
		_speed_btn.text = "Speed: 0.72x (Slow)"
	else:
		_speed = 1.0
		_speed_btn.text = "Speed: 1.0x"


func _process(delta: float) -> void:
	if not _playing:
		return
	_play_time += delta * _speed

	var active_idx := _find_active_event_index(_play_time)
	if active_idx >= 0:
		var ev: Dictionary = _events[active_idx]
		var midi := int(ev["midi"])
		_pitch_meter.set_target_midi(midi, MusicTheory.INSTRUMENT_VOICE)
		if active_idx != _last_triggered_idx:
			_last_triggered_idx = active_idx
			if _guide_voice:
				AudioEngine.play_note(midi, minf(1.6, float(ev["duration"]) / _speed), "voice", 0.65)
		_lyric_curr_lbl.text = "%s   [%s]" % [str(ev["lyric"]), MusicTheory.midi_to_full_name(midi)]
		if active_idx + 1 < _events.size():
			_lyric_next_lbl.text = "Next: " + str(_events[active_idx + 1]["lyric"])
		else:
			_lyric_next_lbl.text = "Finish strong!"
	elif _play_time < 1.0:
		_lyric_curr_lbl.text = "Get ready to sing..."
		_lyric_next_lbl.text = str(_events[0]["lyric"]) if not _events.is_empty() else ""

	_canvas.queue_redraw()

	var total_dur := float(_chart.get("total_duration", 10.0))
	if _play_time >= total_dur:
		_finish_karaoke_run()


func _find_active_event_index(t: float) -> int:
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var s := float(ev["start"])
		var d := float(ev["duration"])
		if t >= s and t <= s + d:
			return i
	return -1


func _on_mic_pitch(info: Dictionary) -> void:
	if not is_visible_in_tree():
		return
	_pitch_meter.feed_pitch(info)
	if not _playing:
		return

	var detected := bool(info.get("detected", false))
	var midi_f := float(info.get("midi_float", -1.0))
	var active_idx := _find_active_event_index(_play_time)
	var on_target := false

	if active_idx >= 0 and detected:
		var target_m := int(_events[active_idx]["midi"])
		var cents := MusicTheory.signed_cents_error(midi_f, target_m)
		on_target = absf(cents) <= 45.0
		var st: Dictionary = _event_stats[active_idx]
		st["samples"] = int(st["samples"]) + 1
		st["sum_cents"] = float(st["sum_cents"]) + cents
		if on_target:
			st["hits"] = int(st["hits"]) + 1

	if detected:
		_pitch_trail.append({"t": _play_time, "midi": midi_f, "on_target": on_target})
		if _pitch_trail.size() > 240:
			_pitch_trail.remove_at(0)


func _finish_karaoke_run() -> void:
	stop_karaoke()
	_coach_trouble_list.clear()

	var total_notes := _events.size()
	var nailed := 0
	var tricky_notes_desc: Array[String] = []

	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var st: Dictionary = _event_stats[i]
		var samples := int(st["samples"])
		var hits := int(st["hits"])
		var ratio := float(hits) / maxf(1.0, float(samples))
		if samples >= 2 and ratio >= 0.45:
			nailed += 1
		else:
			var avg_c := 0.0 if samples == 0 else float(st["sum_cents"]) / float(samples)
			var reason := "missed" if samples < 2 else ("sharp (%+dc)" % int(round(avg_c)) if avg_c > 0.0 else "flat (%+dc)" % int(round(avg_c)))
			_coach_trouble_list.append(ev)
			if tricky_notes_desc.size() < 4:
				tricky_notes_desc.append("'%s' (%s: %s)" % [str(ev["lyric"]), MusicTheory.midi_to_full_name(int(ev["midi"])), reason])

	var acc := float(nailed) / maxf(1.0, float(total_notes))
	AppState.record_session_complete("karaoke_" + str(_chart.get("id", "song")), false, maxf(0.5, acc), 40, 15, MusicTheory.INSTRUMENT_VOICE)

	if _coach_trouble_list.is_empty():
		AudioEngine.play_sfx_fanfare()
		celebration_requested.emit()
		_coach_summary_lbl.text = "SUPERSTAR! You sang %d/%d notes right in tune! (+40 XP)" % [nailed, total_notes]
		_coach_drill_btn.visible = false
	else:
		AudioEngine.play_sfx_correct()
		_coach_summary_lbl.text = "Score: %d/%d notes in tune (+40 XP)! Coach spotted tricky notes: %s" % [
			nailed, total_notes, ", ".join(tricky_notes_desc)
		]
		_coach_drill_btn.visible = true
	_coach_card.visible = true


func _start_trouble_note_coach() -> void:
	if _coach_trouble_list.is_empty():
		return
	var drill_events: Array[Dictionary] = []
	var t := 0.8
	# Repeat each tricky note twice slowly with clear sustain so the singer nails it!
	for i in range(mini(5, _coach_trouble_list.size())):
		var ev: Dictionary = _coach_trouble_list[i]
		for _rep in range(2):
			drill_events.append({
				"start": t,
				"duration": 1.6,
				"midi": int(ev["midi"]),
				"lyric": str(ev["lyric"]) + " (hold!)",
			})
			t += 2.0
	var drill_chart := {
		"id": "coach_drill",
		"title": "Vocal Coach: Tricky Notes Practice",
		"artist": "Slowed down with louder guide tone — aim for green!",
		"bpm": 72.0,
		"total_duration": t + 0.6,
		"events": drill_events,
	}
	_speed = 0.85
	_speed_btn.text = "Speed: 0.85x (Coach)"
	_guide_voice = true
	_guide_btn.text = "Guide Voice: ON"
	load_chart(drill_chart, true)
	_toggle_play()


func _on_import_youtube() -> void:
	var url := _yt_url_input.text.strip_edges()
	_import_status_lbl.text = "Importing from YouTube..."
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var res := YouTubeImporter.import_from_youtube(url, _pitch_only_check.button_pressed, int(vr["home_midi"]))
	_import_status_lbl.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		_rebuild_song_buttons()
		load_chart(res["chart"])
		_import_panel.visible = false


func _on_create_from_paste() -> void:
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var res := YouTubeImporter.create_chart_from_pasted_text(_paste_title_input.text, _paste_text_input.text, int(vr["home_midi"]))
	_import_status_lbl.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		_rebuild_song_buttons()
		load_chart(res["chart"])
		_import_panel.visible = false


func _draw_karaoke_canvas() -> void:
	var s := _canvas.size
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color("#252B3D"), true)
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color("#46506D"), false, 2.0)

	if _events.is_empty():
		return

	var lo := 999
	var hi := -999
	for ev in _events:
		var m := int(ev["midi"])
		lo = mini(lo, m)
		hi = maxi(hi, m)
	var min_m := float(lo - 3)
	var max_m := float(hi + 3)
	if max_m - min_m < 10.0:
		var mid := (min_m + max_m) * 0.5
		min_m = mid - 5.0
		max_m = mid + 5.0

	var left_pad := 48.0
	var top_pad := 16.0
	var bot_pad := 24.0
	var plot := Rect2(left_pad, top_pad, maxf(80.0, s.x - left_pad - 14.0), maxf(60.0, s.y - top_pad - bot_pad))

	# Playhead line ("NOW") at 24% across plot
	var now_x := plot.position.x + plot.size.x * (WINDOW_PAST / (WINDOW_PAST + WINDOW_FUTURE))
	var px_per_sec := plot.size.x / (WINDOW_PAST + WINDOW_FUTURE)

	# Pitch gridlines
	for m in range(int(ceil(min_m)), int(floor(max_m)) + 1):
		if MusicTheory.is_black_key(m):
			continue
		var gy := lerpf(plot.end.y, plot.position.y, (float(m) - min_m) / maxf(1.0, max_m - min_m))
		_canvas.draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), Color(1, 1, 1, 0.08), 1.0)
		if font != null:
			_canvas.draw_string(font, Vector2(8.0, gy + 4.0), MusicTheory.midi_to_full_name(m), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 11, Color("#8F9EC0"))

	# Draw scrolling melody + lyric bars
	var bar_h := 22.0
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var st := float(ev["start"])
		var dur := float(ev["duration"])
		var bx := now_x + (st - _play_time) * px_per_sec
		var bw := maxf(24.0, dur * px_per_sec - 3.0)
		if bx + bw < plot.position.x or bx > plot.end.x:
			continue

		var m := int(ev["midi"])
		var by := lerpf(plot.end.y, plot.position.y, (float(m) - min_m) / maxf(1.0, max_m - min_m))
		var is_active := _play_time >= st and _play_time <= st + dur
		var col := UITheme.PURPLE if is_active else Color("#4F6496")
		if i < _event_stats.size() and int(_event_stats[i]["hits"]) >= 2:
			col = UITheme.GREEN

		var vis_x := maxf(plot.position.x, bx)
		var vis_end := minf(plot.end.x, bx + bw)
		if vis_end > vis_x:
			_canvas.draw_rect(Rect2(vis_x, by - bar_h * 0.5, vis_end - vis_x, bar_h), Color(col.r, col.g, col.b, 0.42), true)
			_canvas.draw_rect(Rect2(vis_x, by - bar_h * 0.5, vis_end - vis_x, bar_h), col, false, 2.0)
			if font != null and vis_end - vis_x > 26.0:
				_canvas.draw_string(font, Vector2(vis_x + 5.0, by + 4.0), str(ev["lyric"]), HORIZONTAL_ALIGNMENT_LEFT, vis_end - vis_x - 8.0, 12, Color.WHITE)

	# Draw live sung pitch trail
	if _pitch_trail.size() >= 2:
		for i in range(1, _pitch_trail.size()):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			var x1 := now_x + (float(a["t"]) - _play_time) * px_per_sec
			var x2 := now_x + (float(b["t"]) - _play_time) * px_per_sec
			if x2 < plot.position.x or x1 > plot.end.x:
				continue
			var y1 := lerpf(plot.end.y, plot.position.y, clampf((float(a["midi"]) - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0))
			var y2 := lerpf(plot.end.y, plot.position.y, clampf((float(b["midi"]) - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0))
			_canvas.draw_line(Vector2(x1, y1), Vector2(x2, y2), UITheme.GREEN if bool(b["on_target"]) else UITheme.YELLOW, 3.5)

	# Vertical NOW playhead
	_canvas.draw_line(Vector2(now_x, plot.position.y), Vector2(now_x, plot.end.y), UITheme.YELLOW, 2.5)
	if font != null:
		_canvas.draw_string(font, Vector2(now_x - 14.0, s.y - 6.0), "NOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.YELLOW)
