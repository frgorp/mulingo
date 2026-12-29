class_name InstrumentIconWidget
extends Control

# Crisp Duolingo-flag-style miniature instrument icon drawn procedurally via InstrumentModule!

@export var instrument_id: String = MusicTheory.INSTRUMENT_PIANO


func _ready() -> void:
	custom_minimum_size = Vector2(34, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_instrument(inst_id: String) -> void:
	instrument_id = inst_id
	queue_redraw()


func _draw() -> void:
	var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
	var bg_col: Color = mod.get_color()
	var border_col: Color = mod.get_accent_color()

	# Flag-style rounded pill rectangle
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, bg_col, true)
	draw_rect(r, border_col, false, 2.0)

	mod.draw_icon(self, size)
