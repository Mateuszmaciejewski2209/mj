class_name FloatingText
extends Node2D
## Unoszący się napis: obrażenia, "+2 Deski" itd.

var text := ""
var color := Color.WHITE
var life := 0.8
var _t := 0.0


func _ready() -> void:
	z_index = 50


func _process(delta: float) -> void:
	_t += delta
	position.y -= 28.0 * delta
	modulate.a = clampf(2.0 - 2.0 * _t / life, 0.0, 1.0)
	if _t >= life:
		queue_free()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(-80, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(-80, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, color)
