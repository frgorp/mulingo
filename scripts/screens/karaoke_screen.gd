class_name KaraokeScreen
extends VBoxContainer

# Singing Karaoke Mode with:
# - Live scrolling Pitch Lane + synchronized Lyrics (Pitch Bar Only — 3-tier notation policy)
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
var _pitch_trail: Array[Dictionary] = [] # [{t: float, midi: float, on_target: bool, dir: int}]
var _smooth_voice_midi: float = -1.0
var _target_voice_midi: float = -1.0
var _voice_alpha: float = 0.0
var _voice_pulse: float = 0.0
var _last_voice_on_target: bool = false
var _last_voice_dir: int = 0
var _last_voice_name: String = ""
var _last_mic_detected: bool = false
var _event_stats: Array[Dictionary] = [] # per-event {hits, samples, sum_cents}
var _coaching_mode: bool = false
var _coach_trouble_list: Array[Dictionary] = []
var _song_entries: Array[Dictionary] = [] # [{kind: "builtin"|"saved", idx: int, chart: Dictionary}]

const SMALL_MOBILE_BREAKPOINT := 560.0

var _hdr_box: BoxContainer
var _hdr_left: HBoxContainer
var _hdr_actions: HBoxContainer
var _title_lbl: Label
var _subtitle_lbl: Label
var _song_opt: OptionButton
var _import_toggle_btn: Button
var _import_title_lbl: Label
var _mascot: MascotWidget
var _stage_card: PanelContainer
var _stage_vbox: VBoxContainer
var _lyr_panel: PanelContainer
var _canvas: Control
var _lyric_curr_lbl: Label
var _lyric_next_lbl: Label
var _pitch_meter: PitchMeterWidget
var _ctrl_box: BoxContainer
var _ctrl_secondary_row: HBoxContainer
var _play_btn: Button
var _speed_btn: Button
var _guide_btn: Button
var _coach_card: PanelContainer
var _coach_row: BoxContainer
var _coach_summary_lbl: Label
var _coach_drill_btn: Button
var _import_panel: PanelContainer
var _yt_row: BoxContainer
var _paste_row: BoxContainer
var _paste_btn: Button
var _yt_url_input: LineEdit
var _paste_title_input: LineEdit
var _paste_text_input: TextEdit
var _import_status_lbl: Label
var _pitch_only_check: CheckBox
var _last_vocal_range_id: String = ""
var _current_builtin_idx: int = 0
var _is_current_builtin: bool = true

const WINDOW_PAST := 1.2
const WINDOW_FUTURE := 4.0


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	MicPitchEngine.pitch_updated.connect(_on_mic_pitch)
	resized.connect(_update_responsive_layout)
	_load_builtin_song(0)
	_update_responsive_layout()


func _build_ui() -> void:
	# Calm responsive header: Mascot + Title on left, compact Song Dropdown + Import on right
	_hdr_box = BoxContainer.new()
	_hdr_box.vertical = false
	_hdr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_box.add_theme_constant_override("separation", 12)
	add_child(_hdr_box)

	_hdr_left = HBoxContainer.new()
	_hdr_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_left.add_theme_constant_override("separation", 10)
	_hdr_box.add_child(_hdr_left)

	_mascot = MascotWidget.new()
	_mascot.custom_minimum_size = Vector2(60, 60)
	_mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mascot.set_character("bramble")
	_mascot.set_mood("singing")
	_hdr_left.add_child(_mascot)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	_hdr_left.add_child(tv)
	_title_lbl = UITheme.make_heading("Singing Karaoke & Vocal Coach", 22, UITheme.TEXT_DARK)
	tv.add_child(_title_lbl)
	_subtitle_lbl = UITheme.make_label("Sing along with live pitch tracking, a precision pitch meter, and trouble-note coaching!", 13, UITheme.TEXT_MUTED)
	tv.add_child(_subtitle_lbl)

	_hdr_actions = HBoxContainer.new()
	_hdr_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hdr_actions.add_theme_constant_override("separation", 8)
	_hdr_box.add_child(_hdr_actions)

	_song_opt = OptionButton.new()
	_song_opt.custom_minimum_size = Vector2(180, 44)
	_song_opt.clip_text = true
	_song_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_song_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_option_button(_song_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)
	_song_opt.item_selected.connect(_on_song_option_selected)
	_hdr_actions.add_child(_song_opt)

	_import_toggle_btn = Button.new()
	_import_toggle_btn.text = "+ YouTube / Lyrics"
	_import_toggle_btn.custom_minimum_size = Vector2(0, 44)
	_import_toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_soft_button(_import_toggle_btn, Color("#FBECE9"), UITheme.RED_SHADOW, 14)
	_import_toggle_btn.pressed.connect(func(): _import_panel.visible = not _import_panel.visible)
	_hdr_actions.add_child(_import_toggle_btn)

	_rebuild_song_options()

	# Collapsible YouTube / Lyrics Import Panel
	_import_panel = PanelContainer.new()
	_import_panel.visible = false
	_import_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Color("#FBF4F1"), UITheme.RED.lerp(UITheme.BORDER_HAIRLINE, 0.45), 18, true))
	add_child(_import_panel)

	var iv := VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.add_theme_constant_override("separation", 8)
	_import_panel.add_child(iv)
	_import_title_lbl = UITheme.make_heading("Import from YouTube URL or Paste Lyrics", 16, UITheme.TEXT_DARK)
	iv.add_child(_import_title_lbl)

	_yt_row = BoxContainer.new()
	_yt_row.vertical = false
	_yt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yt_row.add_theme_constant_override("separation", 8)
	iv.add_child(_yt_row)

	_yt_url_input = LineEdit.new()
	_yt_url_input.placeholder_text = "Paste YouTube URL (https://www.youtube.com/watch?v=...)..."
	_yt_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yt_url_input.custom_minimum_size = Vector2(0, 44)
	_style_text_input(_yt_url_input)
	_yt_row.add_child(_yt_url_input)

	var yt_btn := Button.new()
	yt_btn.text = "Import YouTube"
	yt_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(yt_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, 14)
	yt_btn.pressed.connect(_on_import_youtube)
	_yt_row.add_child(yt_btn)

	_pitch_only_check = CheckBox.new()
	_pitch_only_check.text = "Extract melody pitch from audio (uses ffmpeg + built-in YIN pitch detector)"
	_pitch_only_check.button_pressed = true
	_pitch_only_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pitch_only_check.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_pitch_only_check.add_theme_color_override("font_pressed_color", UITheme.TEXT_DARK)
	_pitch_only_check.add_theme_color_override("font_hover_color", UITheme.TEXT_DARK)
	_pitch_only_check.add_theme_color_override("font_hover_pressed_color", UITheme.TEXT_DARK)
	_pitch_only_check.add_theme_color_override("font_focus_color", UITheme.TEXT_DARK)
	iv.add_child(_pitch_only_check)

	iv.add_child(UITheme.make_label("Or Paste Lyrics Offline (Plain text, LRC [00:12.50], or WebVTT):", 13, UITheme.TEXT_MUTED))
	_paste_title_input = LineEdit.new()
	_paste_title_input.placeholder_text = "Song Title..."
	_paste_title_input.custom_minimum_size = Vector2(0, 40)
	_style_text_input(_paste_title_input)
	iv.add_child(_paste_title_input)

	_paste_text_input = TextEdit.new()
	_paste_text_input.placeholder_text = "[00:01.00] Paste timestamped LRC/VTT lyrics or plain song lines here..."
	_paste_text_input.custom_minimum_size = Vector2(0, 72)
	_style_text_input(_paste_text_input)
	iv.add_child(_paste_text_input)

	_paste_row = BoxContainer.new()
	_paste_row.vertical = false
	_paste_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paste_row.add_theme_constant_override("separation", 10)
	iv.add_child(_paste_row)

	_paste_btn = Button.new()
	_paste_btn.text = "Create Karaoke Track"
	_paste_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_button(_paste_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 14)
	_paste_btn.pressed.connect(_on_create_from_paste)
	_paste_row.add_child(_paste_btn)

	_import_status_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_import_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paste_row.add_child(_import_status_lbl)

	# Main Karaoke Stage Card (calm unified cream stage with twilight pitch lane inside)
	_stage_card = PanelContainer.new()
	_stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 20, true))
	add_child(_stage_card)

	_stage_vbox = VBoxContainer.new()
	_stage_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_vbox.add_theme_constant_override("separation", 10)
	_stage_card.add_child(_stage_vbox)
	var sv: VBoxContainer = _stage_vbox

	# Big Karaoke Lyrics Banner (Warm Koriko Twilight)
	_lyr_panel = PanelContainer.new()
	_lyr_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lyr_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#2D263C"), UITheme.PURPLE, 14, 1, 0))
	sv.add_child(_lyr_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	_lyr_panel.add_child(lv)
	_lyric_curr_lbl = UITheme.make_heading("Press SING KARAOKE to start!", 20, Color("#F3CB76"), HORIZONTAL_ALIGNMENT_CENTER)
	lv.add_child(_lyric_curr_lbl)
	_lyric_next_lbl = UITheme.make_label("", 13, Color("#C9C2E6"), HORIZONTAL_ALIGNMENT_CENTER)
	lv.add_child(_lyric_next_lbl)

	# Scrolling Pitch + Lyric Canvas (generous 188px height for smooth live pitch contour!)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(0, 188)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.draw.connect(_draw_karaoke_canvas)
	sv.add_child(_canvas)

	# Precision Pitch Meter right under the scrolling lane (44px thin on mobile < 560px, 126px full on tablet/desktop!)
	_pitch_meter = PitchMeterWidget.new()
	_pitch_meter.instrument_id = MusicTheory.INSTRUMENT_VOICE
	_pitch_meter.tolerance_cents = 28.0
	_pitch_meter.custom_minimum_size = Vector2(0, 126)
	_pitch_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_child(_pitch_meter)

	# Transport Controls:
	# - Narrow mobile (< 560px): Row 1 full-width 54px SING KARAOKE CTA, Row 2 equal-width 46px Speed + Guide
	# - Tablet / Desktop (>= 560px): Clean single horizontal row
	_ctrl_box = BoxContainer.new()
	_ctrl_box.vertical = false
	_ctrl_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ctrl_box.add_theme_constant_override("separation", 10)
	sv.add_child(_ctrl_box)

	_play_btn = Button.new()
	_play_btn.text = "SING KARAOKE!"
	_play_btn.custom_minimum_size = Vector2(168, 48)
	UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, 16)
	_play_btn.pressed.connect(_toggle_play)
	_ctrl_box.add_child(_play_btn)

	_ctrl_secondary_row = HBoxContainer.new()
	_ctrl_secondary_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ctrl_secondary_row.add_theme_constant_override("separation", 10)
	_ctrl_box.add_child(_ctrl_secondary_row)

	_speed_btn = Button.new()
	_speed_btn.text = "Speed: 1.0x"
	_speed_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_soft_button(_speed_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, 14)
	_speed_btn.pressed.connect(_toggle_speed)
	_ctrl_secondary_row.add_child(_speed_btn)

	_guide_btn = Button.new()
	_guide_btn.text = "Guide Voice: ON"
	_guide_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_soft_button(_guide_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, 14)
	_guide_btn.pressed.connect(func():
		_guide_voice = not _guide_voice
		_refresh_guide_btn(_effective_width() < SMALL_MOBILE_BREAKPOINT)
	)
	_ctrl_secondary_row.add_child(_guide_btn)

	# Vocal Coach Trouble-Note Feedback Card
	_coach_card = PanelContainer.new()
	_coach_card.visible = false
	_coach_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coach_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.SAGE_TINT, UITheme.GREEN.lerp(UITheme.BORDER_HAIRLINE, 0.45), 18, true))
	add_child(_coach_card)

	_coach_row = BoxContainer.new()
	_coach_row.vertical = false
	_coach_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coach_row.add_theme_constant_override("separation", 12)
	_coach_card.add_child(_coach_row)

	_coach_summary_lbl = UITheme.make_label("", 15, UITheme.TEXT_DARK)
	_coach_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coach_row.add_child(_coach_summary_lbl)

	_coach_drill_btn = Button.new()
	_coach_drill_btn.text = "Coach Tricky Notes!"
	_coach_drill_btn.custom_minimum_size = Vector2(0, 46)
	_coach_drill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_coach_drill_btn, UITheme.ORANGE, UITheme.ORANGE_SHADOW, Color.WHITE, 15)
	_coach_drill_btn.pressed.connect(_start_trouble_note_coach)
	_coach_row.add_child(_coach_drill_btn)


func _style_text_input(ctrl: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.BG_SURFACE
	sb.border_color = UITheme.BORDER_SOFT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	var focus_sb := sb.duplicate() as StyleBoxFlat
	focus_sb.border_color = UITheme.RED
	ctrl.add_theme_stylebox_override("normal", sb)
	ctrl.add_theme_stylebox_override("focus", focus_sb)
	ctrl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	ctrl.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	ctrl.add_theme_color_override("caret_color", UITheme.TEXT_DARK)
	ctrl.add_theme_font_override("font", UITheme.get_body_font())
	ctrl.add_theme_font_size_override("font_size", 14)


func _effective_width() -> float:
	var vp := get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1280.0
	if size.x > 1.0:
		return minf(size.x, vp_w)
	return vp_w


func refresh() -> void:
	var cur_vr: String = AppState.get_vocal_range_id()
	if not _last_vocal_range_id.is_empty() and cur_vr != _last_vocal_range_id and not _playing and _is_current_builtin and not _coaching_mode:
		_load_builtin_song(_current_builtin_idx)
	_update_responsive_layout()


func select_song_by_id(song_id: String) -> bool:
	var clean_id: String = song_id.strip_edges()
	if clean_id.is_empty():
		return false
	for i in range(MusicTheory.KARAOKE_SONGS.size()):
		var s: Dictionary = MusicTheory.KARAOKE_SONGS[i] as Dictionary
		if str(s.get("id", "")) == clean_id:
			_load_builtin_song(i)
			return true
	for j in range(_song_entries.size()):
		var entry: Dictionary = _song_entries[j] as Dictionary
		if str(entry.get("kind", "")) == "saved":
			var ch: Dictionary = entry.get("chart", {}) as Dictionary
			if str(ch.get("id", "")) == clean_id:
				if _song_opt != null and j < _song_opt.item_count:
					_song_opt.select(j)
				_is_current_builtin = false
				load_chart(ch)
				return true
	return false


func _fit_text_width(font: Font, text: String, font_size: int, max_w: float) -> String:
	if font == null or text.is_empty() or max_w <= 12.0:
		return text
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
		return text
	var trimmed := text
	while trimmed.length() > 3:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		var cand := trimmed.strip_edges() + "…"
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
			return cand
	return trimmed


func _sync_song_option_labels(small_mob: bool, eff_w: float) -> void:
	if _song_opt == null or _song_entries.is_empty():
		return
	var opt_font: Font = UITheme.get_display_font() if small_mob else UITheme.get_display_medium_font()
	var opt_fs: int = 15 if small_mob else 14
	# Reserve room for "+ Lyrics" button (~88px), row separation (8px), dropdown arrow & L/R padding
	var max_txt_w: float = maxf(110.0, eff_w - 134.0)
	for i in range(mini(_song_entries.size(), _song_opt.item_count)):
		var full_t: String = str((_song_entries[i] as Dictionary).get("full_title", ""))
		var disp_t: String = _fit_text_width(opt_font, full_t, opt_fs, max_txt_w) if small_mob else full_t
		_song_opt.set_item_text(i, disp_t)


func _refresh_play_btn(small_mob: bool) -> void:
	if _play_btn == null:
		return
	var btn_h: float = 54.0 if small_mob else 48.0
	var btn_w: float = 0.0 if small_mob else 168.0
	var fs: int = 17 if small_mob else 16
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
	if _playing:
		_play_btn.text = "■ STOP SINGING" if small_mob else "STOP"
		_play_btn.custom_minimum_size = Vector2(btn_w, btn_h)
		UITheme.style_button(_play_btn, UITheme.RED, UITheme.RED_SHADOW, Color.WHITE, fs)
	else:
		_play_btn.text = "▶ SING KARAOKE" if small_mob else "SING KARAOKE!"
		_play_btn.custom_minimum_size = Vector2(btn_w, btn_h)
		UITheme.style_button(_play_btn, UITheme.GREEN, UITheme.GREEN_SHADOW, Color.WHITE, fs)


func _refresh_speed_btn(small_mob: bool) -> void:
	if _speed_btn == null:
		return
	var fs: int = 15 if small_mob else 14
	_speed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
	_speed_btn.custom_minimum_size = Vector2(0, 46)
	if absf(_speed - 0.85) < 0.02:
		_speed_btn.text = "Speed: 0.85x" if small_mob else "Speed: 0.85x (Coach)"
	elif _speed < 0.85:
		_speed_btn.text = "Speed: 0.72x" if small_mob else "Speed: 0.72x (Slow)"
	else:
		_speed_btn.text = "Speed: 1.0x"
	UITheme.style_soft_button(_speed_btn, UITheme.SKY_TINT, UITheme.BLUE_SHADOW, fs)
	if small_mob:
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := _speed_btn.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = 10
				sb.content_margin_right = 10


func _refresh_guide_btn(small_mob: bool) -> void:
	if _guide_btn == null:
		return
	var fs: int = 15 if small_mob else 14
	_guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
	_guide_btn.custom_minimum_size = Vector2(0, 46)
	if small_mob:
		_guide_btn.text = "Guide: ON" if _guide_voice else "Guide: OFF"
	else:
		_guide_btn.text = "Guide Voice: ON" if _guide_voice else "Guide Voice: OFF"
	if _guide_voice:
		UITheme.style_soft_button(_guide_btn, Color("#F1ECF7"), UITheme.PURPLE_SHADOW, fs)
	else:
		UITheme.style_soft_button(_guide_btn, UITheme.BG_SUBTLE, UITheme.TEXT_MUTED, fs)
	if small_mob:
		for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := _guide_btn.get_theme_stylebox(st_name) as StyleBoxFlat
			if sb != null:
				sb.content_margin_left = 10
				sb.content_margin_right = 10


func _refresh_idle_lyrics(small_mob: bool) -> void:
	if _playing or _chart.is_empty() or _lyric_curr_lbl == null or _lyric_next_lbl == null:
		return
	var title: String = str(_chart.get("title", "Song"))
	if small_mob:
		_lyric_curr_lbl.text = title
		_lyric_next_lbl.text = "Vocal Coach Drill — slow & steady!" if _coaching_mode else "Tap ▶ SING KARAOKE to start!"
	else:
		_lyric_curr_lbl.text = "%s — Press SING KARAOKE!" % title
		_lyric_next_lbl.text = "Vocal Coach Drill (slow & steady!)" if _coaching_mode else str(_chart.get("artist", ""))


func _update_responsive_layout() -> void:
	var w: float = _effective_width()
	var small_mob: bool = (w < SMALL_MOBILE_BREAKPOINT)
	var hide_yt: bool = (w < 520.0)
	var compact_hdr: bool = (w < 640.0)

	add_theme_constant_override("separation", 6 if small_mob else 12)
	if _hdr_box != null:
		_hdr_box.vertical = compact_hdr
		_hdr_box.add_theme_constant_override("separation", 6 if small_mob else 12)
	if _hdr_left != null:
		_hdr_left.visible = not small_mob
	if _mascot != null:
		_mascot.visible = not small_mob
	if _title_lbl != null:
		_title_lbl.text = "Singing Karaoke" if small_mob else "Singing Karaoke & Vocal Coach"
		_title_lbl.add_theme_font_size_override("font_size", 18 if small_mob else 22)
	if _subtitle_lbl != null:
		_subtitle_lbl.visible = not small_mob
	if _hdr_actions != null:
		_hdr_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact_hdr else Control.SIZE_SHRINK_END
		_hdr_actions.add_theme_constant_override("separation", 8)
	if _song_opt != null:
		_song_opt.clip_text = small_mob
		_song_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if small_mob else TextServer.OVERRUN_NO_TRIMMING
		_song_opt.custom_minimum_size = Vector2(130 if small_mob else 190, 48 if small_mob else 44)
		_song_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact_hdr else Control.SIZE_SHRINK_END
		UITheme.style_option_button(_song_opt, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 15 if small_mob else 14)
		if small_mob:
			_song_opt.add_theme_font_override("font", UITheme.get_display_font())
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var osb := _song_opt.get_theme_stylebox(st_name) as StyleBoxFlat
				if osb != null:
					osb.content_margin_left = 10
					osb.content_margin_right = 10
		_sync_song_option_labels(small_mob, w)
	if _import_toggle_btn != null:
		_import_toggle_btn.text = "+ Lyrics" if small_mob else "+ YouTube / Lyrics"
		_import_toggle_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 44)
		UITheme.style_soft_button(_import_toggle_btn, Color("#FBECE9"), UITheme.RED_SHADOW, 15 if small_mob else 14)
		if small_mob:
			for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
				var isb := _import_toggle_btn.get_theme_stylebox(st_name) as StyleBoxFlat
				if isb != null:
					isb.content_margin_left = 12
					isb.content_margin_right = 12

	# Hide desktop-only YouTube yt-dlp row on narrow phones (< 520px), keeping Paste Lyrics clean
	if _yt_row != null:
		_yt_row.visible = not hide_yt
		_yt_row.vertical = (w < 600.0)
	if _pitch_only_check != null:
		_pitch_only_check.visible = not hide_yt
	if _import_title_lbl != null:
		_import_title_lbl.text = "Paste Lyrics" if hide_yt else "Import from YouTube URL or Paste Lyrics"
		_import_title_lbl.add_theme_font_size_override("font_size", 18 if small_mob else 16)
	if _paste_btn != null:
		_paste_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 44)
		UITheme.style_button(_paste_btn, UITheme.PURPLE, UITheme.PURPLE_SHADOW, Color.WHITE, 15 if small_mob else 14)
	if _paste_row != null:
		_paste_row.vertical = (w < 600.0)
	if _coach_row != null:
		_coach_row.vertical = (w < 600.0)
	if _coach_drill_btn != null:
		_coach_drill_btn.custom_minimum_size = Vector2(0, 48 if small_mob else 46)

	# Spacious Karaoke stage card & bold lyrics banner tuned to fit 100% above the fold on 360x740
	if _stage_card != null:
		var sc_sb := UITheme.make_card_style(UITheme.BG_SURFACE, UITheme.BORDER_HAIRLINE, 18 if small_mob else 20, true)
		sc_sb.content_margin_left = 10 if small_mob else 18
		sc_sb.content_margin_right = 10 if small_mob else 18
		sc_sb.content_margin_top = 8 if small_mob else 16
		sc_sb.content_margin_bottom = 8 if small_mob else 16
		_stage_card.add_theme_stylebox_override("panel", sc_sb)
	if _stage_vbox != null:
		_stage_vbox.add_theme_constant_override("separation", 6 if small_mob else 10)
	if _lyr_panel != null:
		var l_sb := UITheme.make_panel_style(Color("#2D263C"), UITheme.PURPLE, 14, 1, 0)
		l_sb.content_margin_left = 12 if small_mob else 16
		l_sb.content_margin_right = 12 if small_mob else 16
		l_sb.content_margin_top = 8 if small_mob else 10
		l_sb.content_margin_bottom = 8 if small_mob else 10
		_lyr_panel.add_theme_stylebox_override("panel", l_sb)
	if _lyric_curr_lbl != null:
		_lyric_curr_lbl.add_theme_font_size_override("font_size", 19 if small_mob else 20)
	if _lyric_next_lbl != null:
		_lyric_next_lbl.add_theme_font_size_override("font_size", 13)
	_refresh_idle_lyrics(small_mob)
	if _canvas != null:
		_canvas.custom_minimum_size = Vector2(0, 215 if small_mob else 188)
	if _pitch_meter != null:
		if _pitch_meter.thin_mode != small_mob:
			_pitch_meter.set_thin_mode(small_mob)
		_pitch_meter.custom_minimum_size = Vector2(0, 54 if small_mob else 126)
	if _ctrl_box != null:
		_ctrl_box.vertical = small_mob
		_ctrl_box.add_theme_constant_override("separation", 7 if small_mob else 10)
	if _ctrl_secondary_row != null:
		_ctrl_secondary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if small_mob else Control.SIZE_SHRINK_BEGIN
		_ctrl_secondary_row.add_theme_constant_override("separation", 8 if small_mob else 10)
	_refresh_play_btn(small_mob)
	_refresh_speed_btn(small_mob)
	_refresh_guide_btn(small_mob)


func _rebuild_song_options() -> void:
	if _song_opt == null:
		return
	_song_opt.clear()
	_song_entries.clear()

	for i in range(MusicTheory.KARAOKE_SONGS.size()):
		var s: Dictionary = MusicTheory.KARAOKE_SONGS[i]
		var full_t: String = str(s["title"])
		_song_opt.add_item(full_t, _song_entries.size())
		_song_entries.append({"kind": "builtin", "idx": i, "full_title": full_t})

	for saved in YouTubeImporter.list_saved_songs():
		var saved_dict: Dictionary = saved
		var full_s: String = "[YT] " + str(saved_dict.get("title", "Imported"))
		_song_opt.add_item(full_s, _song_entries.size())
		_song_entries.append({"kind": "saved", "chart": saved_dict, "full_title": full_s})

	_update_responsive_layout()


func _on_song_option_selected(idx: int) -> void:
	if idx < 0 or idx >= _song_entries.size():
		return
	var entry: Dictionary = _song_entries[idx]
	if str(entry["kind"]) == "builtin":
		_load_builtin_song(int(entry["idx"]))
	else:
		_is_current_builtin = false
		load_chart(entry["chart"])


func _load_builtin_song(idx: int) -> void:
	var clamped := clampi(idx, 0, MusicTheory.KARAOKE_SONGS.size() - 1)
	_current_builtin_idx = clamped
	_is_current_builtin = true
	_last_vocal_range_id = AppState.get_vocal_range_id()
	if _song_opt != null and clamped < _song_opt.item_count:
		_song_opt.select(clamped)
	var s: Dictionary = MusicTheory.KARAOKE_SONGS[clamped]
	load_chart(MusicTheory.build_karaoke_chart(s, _last_vocal_range_id))


func load_chart(chart: Dictionary, is_coach_drill: bool = false) -> void:
	stop_karaoke()
	_chart = chart
	_events = chart.get("events", [])
	_coaching_mode = is_coach_drill
	_play_time = 0.0
	_last_triggered_idx = -1
	_pitch_trail.clear()
	_smooth_voice_midi = -1.0
	_target_voice_midi = -1.0
	_voice_alpha = 0.0
	_last_voice_on_target = false
	_last_voice_dir = 0
	_last_voice_name = ""
	_last_mic_detected = false
	_reset_stats()
	_coach_card.visible = false
	_refresh_idle_lyrics(_effective_width() < SMALL_MOBILE_BREAKPOINT)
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
	_refresh_play_btn(_effective_width() < SMALL_MOBILE_BREAKPOINT)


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
		_refresh_play_btn(_effective_width() < SMALL_MOBILE_BREAKPOINT)
		MicPitchEngine.start_listening()


func _toggle_speed() -> void:
	if _speed > 0.85:
		_speed = 0.72
	else:
		_speed = 1.0
	_refresh_speed_btn(_effective_width() < SMALL_MOBILE_BREAKPOINT)


func _process(delta: float) -> void:
	_voice_pulse += delta
	var voice_dirty := false
	if _last_mic_detected and _target_voice_midi >= 0.0:
		_smooth_voice_midi = lerpf(_smooth_voice_midi, _target_voice_midi, clampf(delta * 20.0, 0.0, 1.0))
		_voice_alpha = minf(1.0, _voice_alpha + delta * 12.0)
		voice_dirty = true
	elif _voice_alpha > 0.0:
		_voice_alpha = maxf(0.0, _voice_alpha - delta * 2.6)
		voice_dirty = true

	if not _playing:
		if voice_dirty and _canvas != null:
			_canvas.queue_redraw()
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
		_lyric_curr_lbl.text = "%s   [%s · %s]" % [str(ev["lyric"]), MusicTheory.midi_to_full_name(midi), MusicTheory.midi_to_solfege(midi)]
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

	var detected := bool(info.get("detected", false))
	_last_mic_detected = detected
	var midi_f := float(info.get("midi_float", -1.0))
	var active_idx := _find_active_event_index(_play_time)
	var on_target := false
	var dir := 0

	if detected:
		if _smooth_voice_midi < 0.0 or _voice_alpha < 0.06 or absf(midi_f - _smooth_voice_midi) > 6.5:
			_smooth_voice_midi = midi_f
		else:
			_smooth_voice_midi = lerpf(_smooth_voice_midi, midi_f, 0.58)
		_target_voice_midi = midi_f
		_voice_alpha = 1.0
		_last_voice_name = str(info.get("full_name", ""))
		if _last_voice_name.is_empty():
			_last_voice_name = MusicTheory.midi_to_full_name(int(round(midi_f)))

	if not _playing:
		if detected and _canvas != null:
			_canvas.queue_redraw()
		return

	if active_idx >= 0 and detected:
		var target_m := int(_events[active_idx]["midi"])
		var cents := MusicTheory.signed_cents_error(midi_f, target_m)
		on_target = absf(cents) <= 45.0
		if not on_target:
			dir = -1 if cents < 0.0 else 1
		var st: Dictionary = _event_stats[active_idx]
		st["samples"] = int(st["samples"]) + 1
		st["sum_cents"] = float(st["sum_cents"]) + cents
		if on_target:
			st["hits"] = int(st["hits"]) + 1

	if detected:
		_last_voice_on_target = on_target
		_last_voice_dir = dir
		_pitch_trail.append({"t": _play_time, "midi": _smooth_voice_midi, "on_target": on_target, "dir": dir})
		if _pitch_trail.size() > 260:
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
	_guide_voice = true
	var small_mob: bool = (_effective_width() < SMALL_MOBILE_BREAKPOINT)
	_refresh_speed_btn(small_mob)
	_refresh_guide_btn(small_mob)
	load_chart(drill_chart, true)
	_toggle_play()


func _on_import_youtube() -> void:
	var url := _yt_url_input.text.strip_edges()
	_import_status_lbl.text = "Importing from YouTube..."
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var res := YouTubeImporter.import_from_youtube(url, _pitch_only_check.button_pressed, int(vr["home_midi"]))
	_import_status_lbl.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		_rebuild_song_options()
		if _song_opt != null and _song_opt.item_count > 0:
			_song_opt.select(_song_opt.item_count - 1)
		load_chart(res["chart"])
		_import_panel.visible = false


func _on_create_from_paste() -> void:
	var vr := MusicTheory.get_vocal_range(AppState.get_vocal_range_id())
	var res := YouTubeImporter.create_chart_from_pasted_text(_paste_title_input.text, _paste_text_input.text, int(vr["home_midi"]))
	_import_status_lbl.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		_rebuild_song_options()
		if _song_opt != null and _song_opt.item_count > 0:
			_song_opt.select(_song_opt.item_count - 1)
		load_chart(res["chart"])
		_import_panel.visible = false


func _draw_karaoke_canvas() -> void:
	var s := _canvas.size
	var font: Font = UITheme.get_body_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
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

	var is_mob_canvas: bool = s.x < 520.0
	var left_pad := 50.0 if is_mob_canvas else 48.0
	var top_pad := 18.0 if is_mob_canvas else 16.0
	var bot_pad := 28.0 if is_mob_canvas else 24.0
	var plot := Rect2(left_pad, top_pad, maxf(80.0, s.x - left_pad - 12.0), maxf(60.0, s.y - top_pad - bot_pad))

	# Playhead line ("NOW") at 24% across plot
	var now_x := plot.position.x + plot.size.x * (WINDOW_PAST / (WINDOW_PAST + WINDOW_FUTURE))
	var px_per_sec := plot.size.x / (WINDOW_PAST + WINDOW_FUTURE)

	# Pitch gridlines (with label spacing guard so semitone-adjacent B/C and E/F never crowd)
	var axis_fs: int = 13 if is_mob_canvas else 11
	var axis_min_gap: float = 18.0 if is_mob_canvas else 13.0
	var last_lbl_y := 99999.0
	for m in range(int(ceil(min_m)), int(floor(max_m)) + 1):
		if MusicTheory.is_black_key(m):
			continue
		var gy := lerpf(plot.end.y, plot.position.y, (float(m) - min_m) / maxf(1.0, max_m - min_m))
		var is_c := (posmod(m, 12) == 0)
		_canvas.draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), Color(1, 1, 1, 0.16 if is_c else 0.09), 1.0)
		if font != null and absf(gy - last_lbl_y) >= axis_min_gap:
			last_lbl_y = gy
			_canvas.draw_string(font, Vector2(6.0, gy + 4.5), MusicTheory.midi_to_full_name(m), HORIZONTAL_ALIGNMENT_LEFT, left_pad - 8.0, axis_fs, Color("#D7E1F7") if is_c else Color("#9EAECE"))

	# Draw scrolling melody + lyric bars
	var bar_h := 30.0 if is_mob_canvas else 22.0
	var lyric_fs: int = 15 if is_mob_canvas else 12
	var active_target_y := -1.0
	for i in range(_events.size()):
		var ev: Dictionary = _events[i]
		var st := float(ev["start"])
		var dur := float(ev["duration"])
		var bx := now_x + (st - _play_time) * px_per_sec
		var bw := maxf(30.0 if is_mob_canvas else 24.0, dur * px_per_sec - 3.0)
		if bx + bw < plot.position.x or bx > plot.end.x:
			continue

		var m := int(ev["midi"])
		var by := lerpf(plot.end.y, plot.position.y, (float(m) - min_m) / maxf(1.0, max_m - min_m))
		var is_active := _play_time >= st and _play_time <= st + dur
		if is_active:
			active_target_y = by
		var col := UITheme.PURPLE if is_active else Color("#4F6496")
		if i < _event_stats.size() and int(_event_stats[i]["hits"]) >= 2:
			col = UITheme.GREEN

		var vis_x := maxf(plot.position.x, bx)
		var vis_end := minf(plot.end.x, bx + bw)
		if vis_end > vis_x:
			_canvas.draw_rect(Rect2(vis_x, by - bar_h * 0.5, vis_end - vis_x, bar_h), Color(col.r, col.g, col.b, 0.50 if is_mob_canvas else 0.42), true)
			_canvas.draw_rect(Rect2(vis_x, by - bar_h * 0.5, vis_end - vis_x, bar_h), col, false, 2.2 if is_mob_canvas else 2.0)
			if font != null and vis_end - vis_x > 24.0:
				var lyr_txt := _fit_text_width(font, str(ev["lyric"]), lyric_fs, vis_end - vis_x - 10.0)
				_canvas.draw_string(font, Vector2(vis_x + 5.0, by + (5.5 if is_mob_canvas else 4.0)), lyr_txt, HORIZONTAL_ALIGNMENT_LEFT, vis_end - vis_x - 8.0, lyric_fs, Color.WHITE)

	# Vertical NOW playhead (behind glowing voice dot so dot shines clearly on top!)
	_canvas.draw_line(Vector2(now_x, plot.position.y), Vector2(now_x, plot.end.y), UITheme.YELLOW, 2.8 if is_mob_canvas else 2.4)
	if font != null:
		var now_fs: int = 13 if is_mob_canvas else 11
		_canvas.draw_string(font, Vector2(now_x - 18.0, s.y - 7.0), "NOW", HORIZONTAL_ALIGNMENT_LEFT, -1, now_fs, UITheme.YELLOW)

	# Draw live sung pitch curve (breaks cleanly across silence/breaths > 0.25s!)
	var curve_glow_w: float = 9.5 if is_mob_canvas else 7.5
	var curve_core_w: float = 4.0 if is_mob_canvas else 3.2
	if _pitch_trail.size() >= 2:
		for i in range(1, _pitch_trail.size()):
			var a: Dictionary = _pitch_trail[i - 1]
			var b: Dictionary = _pitch_trail[i]
			if float(b["t"]) - float(a["t"]) > 0.25:
				continue
			var x1 := now_x + (float(a["t"]) - _play_time) * px_per_sec
			var x2 := now_x + (float(b["t"]) - _play_time) * px_per_sec
			if x2 < plot.position.x or x1 > plot.end.x:
				continue
			var y1 := lerpf(plot.end.y, plot.position.y, clampf((float(a["midi"]) - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0))
			var y2 := lerpf(plot.end.y, plot.position.y, clampf((float(b["midi"]) - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0))
			var b_on := bool(b.get("on_target", false))
			var b_dir := int(b.get("dir", 0))
			var seg_col := Color("#6EEB83") if b_on else (Color("#FFB86C") if b_dir > 0 else Color("#7CE8FF"))
			_canvas.draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(minf(plot.end.x, x2), y2), Color(seg_col.r, seg_col.g, seg_col.b, 0.30), curve_glow_w, true)
			_canvas.draw_line(Vector2(maxf(plot.position.x, x1), y1), Vector2(minf(plot.end.x, x2), y2), seg_col, curve_core_w, true)

	# Live Rising & Falling Voice Dot + Horizontal Level Line right at the NOW playhead!
	if _voice_alpha > 0.02 and _smooth_voice_midi >= 0.0:
		var vy := lerpf(plot.end.y, plot.position.y, clampf((_smooth_voice_midi - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0))
		var v_col := Color("#6EEB83") if _last_voice_on_target else (Color("#FFB86C") if _last_voice_dir > 0 else Color("#7CE8FF"))
		var av := _voice_alpha

		# Subtle horizontal voice-height guide line across the active lyric window
		var hx := maxf(plot.position.x, now_x - 36.0)
		var hx_end := minf(plot.end.x, now_x + px_per_sec * 1.4)
		while hx < hx_end:
			_canvas.draw_line(Vector2(hx, vy), Vector2(minf(hx_end, hx + 6.0), vy), Color(v_col.r, v_col.g, v_col.b, 0.34 * av), 1.8 if is_mob_canvas else 1.5)
			hx += 11.0

		# Vertical tether + directional arrow toward active lyric bar
		if active_target_y >= 0.0 and not _last_voice_on_target and absf(vy - active_target_y) > 8.0:
			_canvas.draw_line(Vector2(now_x, vy), Vector2(now_x, active_target_y), Color(v_col.r, v_col.g, v_col.b, 0.45 * av), 2.4 if is_mob_canvas else 2.0, true)
			var adir := -1.0 if active_target_y < vy else 1.0
			var tip_y := vy + adir * (17.0 if is_mob_canvas else 14.0)
			var arrow_tri := PackedVector2Array([
				Vector2(now_x, tip_y + adir * 6.0),
				Vector2(now_x - 5.0, tip_y),
				Vector2(now_x + 5.0, tip_y),
			])
			_canvas.draw_colored_polygon(arrow_tri, Color(v_col.r, v_col.g, v_col.b, 0.92 * av))

		# Glowing Voice Dot (outer halo + luminous orb + crisp white core)
		var dot_r: float = 11.0 if is_mob_canvas else 7.5
		var core_r: float = 4.8 if is_mob_canvas else 3.6
		var halo_r := (16.5 if is_mob_canvas else 12.0) + 1.8 * sin(_voice_pulse * 8.0)
		_canvas.draw_circle(Vector2(now_x, vy), halo_r, Color(v_col.r, v_col.g, v_col.b, 0.32 * av))
		_canvas.draw_circle(Vector2(now_x, vy), dot_r, Color(v_col.r, v_col.g, v_col.b, 0.98 * av))
		_canvas.draw_circle(Vector2(now_x, vy), core_r, Color(1.0, 1.0, 1.0, 0.98 * av))

		# Floating live pitch pill beside the Voice Dot
		if font != null and not _last_voice_name.is_empty():
			var pill_fs: int = 14 if is_mob_canvas else 10
			var tag_txt := _last_voice_name + (" ✓" if _last_voice_on_target else (" ▲" if _last_voice_dir < 0 else (" ▼" if _last_voice_dir > 0 else "")))
			var tag_w := clampf(font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, pill_fs).x + (16.0 if is_mob_canvas else 12.0), 50.0 if is_mob_canvas else 34.0, 92.0 if is_mob_canvas else 68.0)
			var tag_h := 24.0 if is_mob_canvas else 18.0
			var tag_x := minf(plot.end.x - tag_w - 2.0, now_x + (16.0 if is_mob_canvas else 14.0))
			var tag_y := clampf(vy - tag_h * 0.5, plot.position.y + 2.0, plot.end.y - tag_h - 2.0)
			_canvas.draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(0.11, 0.14, 0.22, 0.92 * av), true)
			_canvas.draw_rect(Rect2(tag_x, tag_y, tag_w, tag_h), Color(v_col.r, v_col.g, v_col.b, 0.90 * av), false, 1.8 if is_mob_canvas else 1.5)
			_canvas.draw_string(font, Vector2(tag_x, tag_y + (17.5 if is_mob_canvas else 13.0)), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, tag_w, pill_fs, Color(1.0, 1.0, 1.0, av))
