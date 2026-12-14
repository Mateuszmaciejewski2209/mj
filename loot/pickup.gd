class_name Pickup
extends Node2D
## Przedmiot do podniesienia. Z szafki "wyskakuje" na podłogę, potem przyciąga się do
## gracza z bliska. Łupy z wrogów (homing) same lecą do gracza, nawet przez ściany.

var kind := "deski"
var amount := 1
var bonus_id := ""
var lvl := 0
var homing := false

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _pop := 1.0
var _age := 0.0
var _alive_t := 0.0
var _fly := false
var _vel := 0.0


func setup(item: Dictionary, level: int, from: Vector2, to: Vector2, is_homing := false) -> void:
	kind = item["kind"]
	amount = item.get("amount", 1)
	bonus_id = item.get("bonus", "")
	lvl = level
	homing = is_homing
	_from = from
	_to = to
	position = from
	_pop = 1.0 if from.is_equal_approx(to) else 0.0
	_age = randf() * 3.0


func _physics_process(delta: float) -> void:
	_age += delta
	_alive_t += delta
	var game := Game.inst
	var player := game.player
	if _pop < 1.0:
		_pop = minf(1.0, _pop + delta / 0.35)
		position = _from.lerp(_to, _pop) + Vector2(0, -sin(_pop * PI) * 16.0)
	else:
		if not _fly:
			if homing:
				_fly = _alive_t > 0.5
			elif player.lvl == lvl and position.distance_to(player.global_position) < player.magnet:
				_fly = true
		if _fly and not player.dead:
			_vel = minf(_vel + 1000.0 * delta, 560.0)
			var diff := player.global_position - position
			if diff.length() < 12.0:
				game.collect(self)
				queue_free()
				return
			position += diff.normalized() * minf(_vel * delta, diff.length())
	visible = homing or _fly or lvl == game.house.view_floor
	queue_redraw()


func _draw() -> void:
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
