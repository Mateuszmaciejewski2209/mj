class_name Bullets
extends Node2D
## Wszystkie pociski w jednym węźle (tanio przy dużej liczbie). Ściany i zamknięte drzwi
## zatrzymują pociski, okna i meble nie. Pocisk z piętra trafia tylko wrogów na tym
## piętrze albo na zewnątrz domu (strzelanie przez okna z góry).

var _list: Array[Dictionary] = []


## local = false: cudzy pocisk z coopa (tylko wygląd, obrażenia liczy jego właściciel).
func spawn(pos: Vector2, vel: Vector2, dmg: float, lvl: int, pierce: int, life: float, local := true) -> void:
	_list.append({"pos": pos, "prev": pos, "vel": vel, "dmg": dmg, "lvl": lvl, "pierce": pierce, "life": life, "hit": [], "local": local})


func _physics_process(delta: float) -> void:
	var game := Game.inst
	var house := game.house
	var enemies := game.enemies_root.get_children()
	var i := _list.size() - 1
	while i >= 0:
		var b := _list[i]
		var dead := false
		b["life"] -= delta
		var np: Vector2 = b["pos"] + b["vel"] * delta
		if b["life"] <= 0.0 or house.blocks_bullet(b["lvl"], house.world_to_tile(np)):
			if b["life"] > 0.0:
				game.puff(np, Color("d8d0c0"), 2)
			dead = true
		else:
			b["prev"] = b["pos"]
			b["pos"] = np
			for e: Enemy in enemies:
				if not e.alive or not (e.outside or e.lvl == b["lvl"]):
					continue
				var hits: Array = b["hit"]
				var id := e.get_instance_id()
				if hits.has(id):
					continue
				var rr: float = e.radius + 4.0
				if np.distance_squared_to(e.position + Vector2(0, -e.radius * 1.2)) <= rr * rr:
					hits.append(id)
					if b["local"]:
						e.hit(b["dmg"], (b["vel"] as Vector2).normalized())
					if b["pierce"] <= 0:
						dead = true
						break
					b["pierce"] -= 1
		if dead:
			_list.remove_at(i)
		i -= 1
	queue_redraw()


func clear() -> void:
	_list.clear()


func _draw() -> void:
	for b in _list:
		var p: Vector2 = b["pos"]
		var prev: Vector2 = b["prev"]
		draw_line(prev, p, Color(1.0, 0.85, 0.4, 0.5), 2.0)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), HumanoidArt.OUTLINE)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("fff1a8"))
