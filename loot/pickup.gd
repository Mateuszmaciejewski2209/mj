class_name Pickup
extends Node2D
## Przedmiot do podniesienia. Z szafki "wyskakuje" na podłogę, potem przyciąga się do
## gracza z bliska. Łupy z wrogów (homing) same lecą do gracza, nawet przez ściany.

var kind := "deski"
var amount := 1
var bonus_id := ""
var lvl := 0
var homing := false
## Coop: identyfikator sieciowy i gracz, do którego łup leci (-1 = leży).
## O tym, kto dostaje łup, decyduje host; zbiera go dopiero komputer tego gracza.
var net_id := 0
var target_id := -1

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _pop := 1.0
var _age := 0.0
var _alive_t := 0.0
var _fly := false
var _vel := 0.0
var _arrived_t := 0.0


func setup(item: Dictionary, level: int, from: Vector2, to: Vector2, target := -1) -> void:
	kind = item["kind"]
	amount = item.get("amount", 1)
	bonus_id = item.get("bonus", "")
	lvl = level
	homing = target >= 0
	target_id = target
	_from = from
	_to = to
	position = from
	_pop = 1.0 if from.is_equal_approx(to) else 0.0
	_age = randf() * 3.0


func pack() -> Array:
	return [net_id, kind, amount, bonus_id, lvl, _from.x, _from.y, _to.x, _to.y, target_id, 1 if _fly else 0]


static func from_pack(d: Array) -> Pickup:
	var p := Pickup.new()
	p.net_id = int(d[0])
	p.setup({"kind": d[1], "amount": int(d[2]), "bonus": d[3]}, int(d[4]),
		Vector2(d[5], d[6]), Vector2(d[7], d[8]), int(d[9]))
	if int(d[10]) == 1:
		p._fly = true
		p._pop = 1.0
		p.position = p._to
	return p


## Host przydziela łup graczowi (albo -1: odłóż).
func fly_to(target: int) -> void:
	target_id = target
	_fly = target >= 0
	_vel = 0.0


func _physics_process(delta: float) -> void:
	_age += delta
	_alive_t += delta
	var game := Game.inst
	if _pop < 1.0:
		_pop = minf(1.0, _pop + delta / 0.35)
		position = _from.lerp(_to, _pop) + Vector2(0, -sin(_pop * PI) * 16.0)
	else:
		if not _fly:
			if homing and target_id >= 0:
				_fly = _alive_t > 0.5
			elif game.net.is_host():
				_try_assign(game)
		if _fly:
			var target: Player = game.players.get(target_id)
			if target == null or not is_instance_valid(target):
				fly_to(-1)
			elif not target.dead:
				_vel = minf(_vel + 1000.0 * delta, 560.0)
				var diff := target.global_position - position
				if diff.length() < 12.0:
					if target.is_local:
						game.collect(self)
						return
					# łup cudzego gracza: czekamy, aż jego komputer potwierdzi zebranie
					_arrived_t += delta
					visible = false
					if _arrived_t > 3.0:
						game.remove_pickup(net_id)
					return
				position += diff.normalized() * minf(_vel * delta, diff.length())
	visible = homing or _fly or lvl == game.house.view_floor
	queue_redraw()


## Host: łup leży – przyciąga go najbliższy gracz w zasięgu magnesu.
func _try_assign(game: Game) -> void:
	var best: Player = null
	var best_d := INF
	for p: Player in game.players.values():
		if p.dead or p.lvl != lvl:
			continue
		var d := position.distance_to(p.global_position)
		if d < p.magnet and d < best_d:
			best_d = d
			best = p
	if best != null:
		fly_to(best.net_id)
		game.net.send_pickup_fly(net_id, best.net_id)


func _draw() -> void:
	if _draw_sprite():
		return
	# ikonki rysowane w siatce 16 px i powiększone x2 (placeholder)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	var y := -2.0 if _fly or _pop < 1.0 else roundf(sin(_age * 4.0)) - 2.0
	draw_rect(Rect2(-3, 2, 6, 1), Color(0, 0, 0, 0.3))
	match kind:
		"deski":
			draw_rect(Rect2(-4, y - 3, 8, 2), Color("b07a3e"))
			draw_rect(Rect2(-4, y, 8, 2), Color("9a6532"))
			draw_rect(Rect2(-4, y - 1, 8, 1), Color("6e4521"))
		"amunicja":
			draw_rect(Rect2(-3, y - 3, 6, 5), Color("c9a227"))
			draw_rect(Rect2(-3, y - 1, 6, 1), Color("7d6418"))
			draw_rect(Rect2(-2, y - 3, 1, 1), Color("fff1a8"))
		"zlom":
			draw_rect(Rect2(-2, y - 3, 4, 4), Color("b8c0c8"))
			draw_rect(Rect2(-1, y - 4, 2, 6), Color("b8c0c8"))
			draw_rect(Rect2(-1, y - 2, 1, 1), Color("ffffff"))
		"apteczka":
			draw_rect(Rect2(-3, y - 4, 7, 6), Color("f0f0f0"))
			draw_rect(Rect2(0, y - 3, 1, 4), Color("d02c2c"))
			draw_rect(Rect2(-1, y - 2, 3, 2), Color("d02c2c"))
		"bonus":
			var glow := 0.6 + 0.4 * sin(_age * 6.0)
			draw_rect(Rect2(-1, y - 5, 2, 8), Color(0.8, 0.5, 1.0, glow))
			draw_rect(Rect2(-4, y - 2, 8, 2), Color(0.8, 0.5, 1.0, glow))
			draw_rect(Rect2(-1, y - 2, 2, 2), Color.WHITE)


## Łup ze sprite'a (16 px). Bonusy dostają pulsującą poświatę, żeby było widać, że są cenne.
func _draw_sprite() -> bool:
	var key := bonus_id if kind == "bonus" else kind
	var path: String = Sprites.LOOT.get(key, "")
	if Sprites.tex(path) == null:
		return false
	var y := -4.0 if _fly or _pop < 1.0 else roundf(sin(_age * 4.0) * 2.0) - 4.0
	draw_rect(Rect2(-6, 4, 12, 2), Color(0, 0, 0, 0.3))
	if kind == "bonus":
		var glow := 0.35 + 0.25 * sin(_age * 6.0)
		draw_circle(Vector2(0, y), 11.0, Color(0.8, 0.5, 1.0, glow * 0.5))
		draw_circle(Vector2(0, y), 7.0, Color(0.9, 0.7, 1.0, glow * 0.6))
	Sprites.draw_centered(self, path, Vector2(0, y))
	return true

