class_name ToneCoachPill
extends PanelContainer

# Calm, warm-parchment 1-row Acoustic Tone & Technique Coach pill (~38px tall).
# Displays gentle instrument-specific sound-quality tips (bow weight, breath stream,
# fret buzz, lip partial, vocal strain) while listening on the microphone.
# Intentionally NEVER acts as a pitch bar — safe for ALL 9 instruments under the
# 3-Tier Instrument Notation Policy.

const DEFAULT_IDLE_TEXT := "Tone Coach Ready — listening for clear sound"

@export var auto_hide_when_good: bool = false

var _row: HBoxContainer
var _badge_panel: PanelContainer
var _badge_lbl: Label
var _tip_lbl: Label

var _current_advice: Dictionary = {}
var _pending_issue: String = ""
var _pending_count: int = 0
var _good_streak: int = 0
var _idle_streak: int = 0
var _last_state_key: String = ""
var _built: bool = false


func _init() -> void:
	_ensure_ui()


func _ready() -> void:
	_ensure_ui()


func _ensure_ui() -> void:
	if _built:
		return
	_built = true

	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(200, 38)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_row)

	_badge_panel = PanelContainer.new()
	_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(_badge_panel)

	_badge_lbl = Label.new()
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_badge_lbl.add_theme_font_override("font", UITheme.get_body_bold_font())
	_badge_lbl.add_theme_font_size_override("font_size", 11)
	_badge_panel.add_child(_badge_lbl)

	_tip_lbl = Label.new()
	_tip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tip_lbl.clip_text = true
	_tip_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tip_lbl.add_theme_font_override("font", UITheme.get_body_font())
	_tip_lbl.add_theme_font_size_override("font_size", 13)
	_row.add_child(_tip_lbl)

	set_idle()


func reset() -> void:
	_pending_issue = ""
	_pending_count = 0
	_good_streak = 0
	_idle_streak = 0
	set_idle()


func set_idle(message: String = DEFAULT_IDLE_TEXT) -> void:
	_ensure_ui()
	var msg: String = message if not message.is_empty() else DEFAULT_IDLE_TEXT
	_current_advice = {
		"issue": "idle",
		"severity": "good",
		"badge": "TONE COACH",
		"tip": msg,
		"color": UITheme.TEXT_MUTED,
	}
	_apply_visual("idle", "good", "TONE COACH", msg, UITheme.TEXT_MUTED)
	if auto_hide_when_good:
		visible = false


func feed_pitch(instrument_id: String, target_midi: int, info: Dictionary) -> Dictionary:
	_ensure_ui()
	var hist_raw: Variant = info.get("acoustic_history", [])
	var hist: Array = (hist_raw as Array) if hist_raw is Array else []
	var advice: Dictionary = AcousticCoach.evaluate_technique(instrument_id, target_midi, info, hist)
	var issue: String = str(advice.get("issue", "good"))
	var sev: String = str(advice.get("severity", "good"))

	if sev != "good":
		_good_streak = 0
		_idle_streak = 0
		if issue == _pending_issue:
			_pending_count += 1
		else:
			_pending_issue = issue
			_pending_count = 1
		if AcousticCoach.is_strong_issue(advice) or _pending_count >= 2:
			_current_advice = advice
			var col_raw: Variant = advice.get("color", UITheme.ORANGE)
			var col: Color = (col_raw as Color) if col_raw is Color else UITheme.ORANGE
			_apply_visual(issue, sev, str(advice.get("badge", "TONE TIP")), str(advice.get("tip", "")), col)
			if auto_hide_when_good:
				visible = true
	elif issue == "idle":
		_pending_issue = ""
		_pending_count = 0
		_good_streak = 0
		_idle_streak += 1
		var cur_sev: String = str(_current_advice.get("severity", "good"))
		if (cur_sev != "good" and _idle_streak >= 2) or (cur_sev == "good" and _idle_streak >= 4) or str(_current_advice.get("issue", "idle")) == "idle":
			set_idle()
	else:
		# Healthy "good" tone
		_pending_issue = ""
		_pending_count = 0
		_idle_streak = 0
		_good_streak += 1
		var cur_sev: String = str(_current_advice.get("severity", "good"))
		if cur_sev == "good" or _good_streak >= 3:
			_current_advice = advice
			_apply_visual("good", "good", str(advice.get("badge", "CLEAR TONE")), str(advice.get("tip", "")), UITheme.GREEN)
			if auto_hide_when_good:
				visible = false

	return _current_advice


func get_current_advice() -> Dictionary:
	return _current_advice.duplicate()


func get_badge_text() -> String:
	_ensure_ui()
	return _badge_lbl.text


func get_tip_text() -> String:
	_ensure_ui()
	return _tip_lbl.text


func is_issue_active() -> bool:
	return str(_current_advice.get("severity", "good")) != "good"


func _apply_visual(
	issue: String,
	severity: String,
	badge: String,
	tip: String,
	accent: Color
) -> void:
	var state_key := "%s|%s|%s" % [issue, severity, badge]
	if state_key != _last_state_key:
		_last_state_key = state_key

		var outer := StyleBoxFlat.new()
		outer.set_corner_radius_all(14)
		outer.anti_aliasing = true
		outer.anti_aliasing_size = 1.0
		outer.set_border_width_all(1)
		outer.content_margin_left = 12
		outer.content_margin_right = 12
		outer.content_margin_top = 6
		outer.content_margin_bottom = 6

		var pill := StyleBoxFlat.new()
		pill.set_corner_radius_all(999)
		pill.anti_aliasing = true
		pill.anti_aliasing_size = 1.0
		pill.content_margin_left = 9
		pill.content_margin_right = 9
		pill.content_margin_top = 2
		pill.content_margin_bottom = 2

		if issue == "idle":
			outer.bg_color = UITheme.BG_SUBTLE
			outer.border_color = UITheme.BORDER_HAIRLINE
			pill.bg_color = Color("#EAE0CE")
			_badge_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			_tip_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		elif severity == "good":
			outer.bg_color = UITheme.SAGE_TINT
			outer.border_color = Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.35)
			pill.bg_color = UITheme.GREEN
			_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
			_tip_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		else:
			var blend: float = 0.84 if severity == "warn" else 0.88
			var border_alpha: float = 0.58 if severity == "warn" else 0.42
			outer.bg_color = accent.lerp(UITheme.BG_SURFACE, blend)
			outer.border_color = Color(accent.r, accent.g, accent.b, border_alpha)
			outer.border_width_bottom = 2
			pill.bg_color = accent
			_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
			_tip_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)

		add_theme_stylebox_override("panel", outer)
		_badge_panel.add_theme_stylebox_override("panel", pill)

	_badge_lbl.text = badge
	_tip_lbl.text = tip
