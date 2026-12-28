class_name SongsHubScreen
extends VBoxContainer

# Unified "Songs" Hub combining:
#  1. Global Songbook (18 fun songs across Levels 1–4 & 8+ world cultures, Wait-For-Me or Band Play-Along!)
#  2. Pop Band & Capo Jam (Verse/Chorus backing band, Island Strum & Capo Transposer!)

signal celebration_requested

var songbook_screen: SongbookScreen
var pop_screen: PopStageScreen

var _mode_btns: Dictionary = {}
var _active_mode: String = "songbook"


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)

	for m in [
		{"id": "songbook", "label": "Global Songbook (18 Songs · Lv 1–4)", "col": UITheme.RED, "sh": UITheme.RED_SHADOW},
		{"id": "pop", "label": "Pop Band & Capo Jam (Verse / Chorus)", "col": UITheme.YELLOW, "sh": UITheme.YELLOW_SHADOW},
	]:
		var mid: String = str(m["id"])
		var b := Button.new()
		b.text = str(m["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): select_mode(mid))
		_mode_btns[mid] = {"btn": b, "col": m["col"], "sh": m["sh"]}
		bar.add_child(b)

	songbook_screen = SongbookScreen.new()
	songbook_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(songbook_screen)

	pop_screen = PopStageScreen.new()
	pop_screen.celebration_requested.connect(func(): celebration_requested.emit())
	add_child(pop_screen)

	select_mode("songbook")


func select_mode(mode_id: String) -> void:
	stop_all()
	_active_mode = mode_id
	songbook_screen.visible = (mode_id == "songbook")
	pop_screen.visible = (mode_id == "pop")

	for mid in _mode_btns.keys():
		var e: Dictionary = _mode_btns[mid]
		var b: Button = e["btn"]
		if mid == mode_id:
			var tcol := UITheme.TEXT_DARK if mid == "pop" else Color.WHITE
			UITheme.style_button(b, e["col"], e["sh"], tcol, 14)
		else:
			UITheme.style_outline_button(b, UITheme.BORDER_SOFT, UITheme.TEXT_DARK, 14)

	refresh()


func refresh() -> void:
	if songbook_screen != null:
		songbook_screen.refresh()
	if pop_screen != null:
		pop_screen.refresh()


func stop_all() -> void:
	if songbook_screen != null:
		songbook_screen.stop_song()
	if pop_screen != null:
		pop_screen.stop_pop_jam()
