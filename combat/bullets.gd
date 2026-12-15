class_name Bullets
extends Node2D
## Wszystkie pociski w jednym węźle (tanio przy dużej liczbie). Ściany i zamknięte drzwi
## zatrzymują pociski, okna i meble nie. Pocisk z piętra trafia tylko wrogów na tym
## piętrze albo na zewnątrz domu (strzelanie przez okna z góry).
##
## Trafienie liczymy na całym odcinku lotu w danej klatce (nie tylko w punkcie końcowym),
## a pierwszy odcinek zaczyna się w strzelającym – dlatego trafia się też wroga, który
## stoi tuż przy graczu albo na nim.

var _list: Array[Dictionary] = []


## from: skąd liczyć pierwsze trafienie (pozycja strzelającego); pos: gdzie rysować pocisk.
## local = false: cudzy pocisk z coopa (tylko wygląd, obrażenia liczy jego właściciel).
## weapon: id broni (do statystyk zabójstw).
func spawn(pos: Vector2, vel: Vector2, dmg: float, lvl: int, pierce: int, life: float, local := true,
		from := Vector2.INF, weapon := "") -> void:
	var start := pos if from == Vector2.INF else from
	_list.append({"pos": pos, "prev": start, "seg": start, "vel": vel, "dmg": dmg, "lvl": lvl,
		"pierce": pierce, "life": life, "hit": [], "local": local, "weapon": weapon})


func _physics_process(delta: float) -> void:
	var game := Game.inst
	var house := game.house
	var enemies := game.enemies_root.get_children()
	var i := _list.size() - 1
	while i >= 0:
		var b := _list[i]
		var dead := false
		b["life"] -= delta
		if b["life"] <= 0.0:
			dead = true
		else:
			var a: Vector2 = b["seg"]
			var np: Vector2 = b["pos"] + b["vel"] * delta
			b["prev"] = b["pos"]
			b["pos"] = np
			b["seg"] = np
			# najpierw wrogowie, potem ściana: wróg stojący pod ścianą ma tułów
			# nad kaflem ściany i inaczej pocisk zatrzymywał się na niej
			for e: Enemy in enemies:
				if not e.alive or not (e.outside or e.lvl == b["lvl"]):
					continue
				var hits: Array = b["hit"]
				var id := e.get_instance_id()
				if hits.has(id):
					continue
				if hits_body(e, a, np, 4.0):
					hits.append(id)
					if b["local"]:
						e.hit(b["dmg"], (b["vel"] as Vector2).normalized(), -1, b["weapon"])
					if b["pierce"] <= 0:
						dead = true
						break
					b["pierce"] -= 1
			if not dead and house.blocks_bullet(b["lvl"], house.world_to_tile(np)):
				game.puff(np, Color("d8d0c0"), 2)
				dead = true
		if dead:
			_list.remove_at(i)
		i -= 1
	queue_redraw()


## Czy odcinek a-b przechodzi przez ciało wroga (od stóp do piersi) z zapasem pad.
static func hits_body(e: Enemy, a: Vector2, b: Vector2, pad: float) -> bool:
	var c := e.position + Vector2(0, -e.radius * 0.6)
	var rr := e.radius * 1.2 + pad
	return Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) <= rr * rr


func clear() -> void:
	_list.clear()


func _draw() -> void:
	for b in _list:
		var p: Vector2 = b["pos"]
		var prev: Vector2 = b["prev"]
		draw_line(prev, p, Color(1.0, 0.85, 0.4, 0.5), 2.0)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), HumanoidArt.OUTLINE)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("fff1a8"))
