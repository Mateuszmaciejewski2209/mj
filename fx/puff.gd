class_name Puff
extends Node2D
## Mały wybuch pikseli: trafienie w ścianę, drzazgi z barykady, śmierć wroga.

const LIFE := 0.35

var color := Color.WHITE
var _parts: Array = []
var _t := 0.0


func setup(c: Color, n: int) -> void:
	color = c
	for i in n:
		_parts.append([Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(40.0, 120.0)])


func _ready() -> void:
	z_index = 40


func _process(delta: float) -> void:
	_t += delta
	for p in _parts:
		p[0] += p[1] * delta
		p[1] *= 0.9
	if _t >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var c := Color(color, 1.0 - _t / LIFE)
	for p in _parts:
		draw_rect(Rect2(p[0] - Vector2(2, 2), Vector2(4, 4)), c)
