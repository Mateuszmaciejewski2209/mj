class_name Corpse
extends Node2D
## Zabity wróg (ze sprite'a): błyska na biało, przewraca się na plecy i znika.
## Bez tego wróg po prostu znikał z ekranu w środku kroku.

const TIME := 0.5

var lvl := 0
var path := ""
## Kierunek, w którym patrzył – pada do tyłu, odwrotnie niż szedł.
var face := 1.0
var _t := 0.0


## false, gdy wróg nie ma grafiki (wtedy wystarcza zwykły obłoczek).
func setup(e: Enemy) -> bool:
	path = Sprites.ENEMY.get(e.kind, "")
	face = e.face
	lvl = e.lvl
	position = e.position
	return Sprites.tex(path) != null


func _process(delta: float) -> void:
	_t += delta
	if _t >= TIME:
		queue_free()
		return
	var house := Game.inst.house
	visible = lvl == house.view_floor or (lvl == 0 and house.is_outside(position))
	queue_redraw()


func _draw() -> void:
	var t := Sprites.unshadowed(path)
	if t == null:
		return
	var k := _t / TIME
	var w := t.get_size().x
	var h := t.get_size().y
	# cień gaśnie razem z ciałem
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, w * 0.36, Color(0, 0, 0, 0.3 * (1.0 - k)))
	# przewraca się wokół stóp (przyspiesza jak przy upadku), potem blednie
	var fall := ease(minf(k / 0.55, 1.0), 2.2) * 1.45
	var fade := 1.0 - clampf((k - 0.55) / 0.45, 0.0, 1.0)
	var mod := Sprites.FLASH if _t < 0.06 else Color(1.0, 0.82, 0.82, fade)
	draw_set_transform(Vector2(0, 4), -fall * face, Vector2(face, 1.0))
	draw_texture(t, Vector2(-floorf(w * 0.5), -h), mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
