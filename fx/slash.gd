class_name Slash
extends Node2D
## Ślad cięcia bronią białą: jasny łuk, który szybko przechodzi i gaśnie.
## Rysowany nad ciemnością nocy, żeby było widać, że cios poszedł.

const TIME := 0.2

var lvl := 0
var angle := 0.0
var arc := PI
var reach := 56.0
var color := Color("e8f0ff")
var _t := 0.0


func _ready() -> void:
	z_index = 47


func _process(delta: float) -> void:
	_t += delta
	if _t >= TIME:
		queue_free()
		return
	var house := Game.inst.house
	visible = lvl == house.view_floor or (lvl == 0 and house.is_outside(position))
	queue_redraw()


func _draw() -> void:
	var p := _t / TIME
	var full := arc >= TAU - 0.01
	var start := angle - arc * 0.5
	var sweep := arc * minf(1.0, p * 1.6)
	var fade := 1.0 - p
	var r := reach - 6.0
	# kilka łuków od zewnątrz do środka, zewnętrzny najjaśniejszy
	for i in 4:
		var rr := r - i * 4.0
		var a := fade * (0.9 - i * 0.2)
		var from := start if not full else angle + TAU * p
		var to := start + sweep if not full else from + PI * 1.2
		draw_arc(Vector2(0, -10), rr, from, to, 24, Color(color, a), 3.0 if i == 0 else 2.0)
