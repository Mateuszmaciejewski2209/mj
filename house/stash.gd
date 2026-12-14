class_name Stash
extends RefCounted
## Szafka/skrzynia do przeszukania. Po przeszukaniu wyrzuca 1–2 przedmioty.

var lvl := 0
var tile := Vector2i.ZERO
var searched := false


func _init(level: int, t: Vector2i) -> void:
	lvl = level
	tile = t
