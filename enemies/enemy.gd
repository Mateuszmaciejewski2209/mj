class_name Enemy
extends Node2D
## Zwykły wróg (lekki / średni / ciężki – statystyki w EnemyTypes). Szuka drogi do gracza
## (A* po kaflach). Gdy dom jest zamknięty, wybiera najbliższe okno/drzwi i niszczy barykadę.
## W środku chodzi też po schodach. Bossowie (Boss) dziedziczą po tej klasie.

enum Goal { NONE, PLAYER, STAIRS, SIEGE }

var kind := "medium"
var max_hp := 24.0
var hp := 24.0
var speed := 34.0
var dmg := 10.0
var siege_dps := 6.0
var radius := 5.0
var color := Color.WHITE
var scrap := Vector2i(1, 2)
var lvl := 0
var outside := true
var alive := true
## Identyfikator sieciowy (ten sam u hosta i klientów).
var net_id := 0
## Klient coopa: tylko kopia wroga z hosta, bez własnej AI.
var puppet := false

var _path: Array[Vector2i] = []
var _path_i := 0
var _goal: Goal = Goal.NONE
var _siege: Entrance = null
var _siege_pos := Vector2.ZERO
var _repath_cd := 0.0
var _nav_ver := -1
var _last_player_tile := Vector2i(-999, -999)
var _jitter := Vector2.ZERO
var _flash := 0.0
var _stairs_t := 0.0
var _anim := 0.0
var face := 1.0
## Animacja sprite'a: faza kroku (liczona z przebytej drogi), jak bardzo idzie (0..1),
## widoczny kierunek (płynnie przechodzi przy obrocie) i "zgniecenie" po trafieniu.
var _step := 0.0
var _walk := 0.0
var _face_vis := 1.0
var _hurt := 0.0
var _prev_pos := Vector2.INF
const HURT_TIME := 0.16
var attacking := false
var _splinter_cd := 0.0
var _tp: Player = null
var _net_pos := Vector2.ZERO
var _doomed_t := 0.0
## Umiejętność w toku (zamach do szarży, wypuszczanie roju) – widać ją też u klientów.
var ability := false
## Broń, którą lokalny gracz trafił tego wroga ostatnio (do statystyk zabójstw).
var last_weapon := ""


func setup(k: String, wave: int, players := 1) -> void:
	kind = k
	var d: Dictionary = EnemyTypes.data(k)
	max_hp = d["hp"] * EnemyTypes.hp_mult(k, wave, players)
	hp = max_hp
	speed = d["speed"] * randf_range(0.9, 1.1)
	dmg = d["dmg"]
	siege_dps = d["siege"]
	radius = d["radius"]
	color = d["color"]
	scrap = d["scrap"]
	_jitter = Vector2(randf_range(-8, 8), randf_range(-8, 8))
	_anim = randf() * 10.0


func _physics_process(delta: float) -> void:
	var game := Game.inst
	var house := game.house
	_anim += delta
	_flash = maxf(0.0, _flash - delta)
	_animate(delta)
	if puppet:
		_puppet_process(delta, house)
		return
	if not alive:
		return
	attacking = false
	outside = lvl == 0 and house.is_outside(position)

	# cel: najbliższy żywy gracz (w coopie może się zmieniać)
	if _tp == null or not is_instance_valid(_tp) or _tp.dead:
		_tp = game.nearest_player(position, lvl)
		_repath_cd = 0.0
		if _tp == null:
			queue_redraw()
			return
	var player := _tp

	_repath_cd -= delta
	var ptile := house.world_to_tile(player.global_position)
	var player_moved := _goal == Goal.PLAYER and ptile != _last_player_tile and _path_i >= _path.size() - 2
	if _repath_cd <= 0.0 or _nav_ver != house.nav_version or player_moved:
		var np := game.nearest_player(position, lvl)
		if np != null:
			player = np
			_tp = np
		_compute_path(house, player)

	ability = false
	if _ability(delta, game, player, house):
		pass
	elif not _near_player(house, player) and _walk_path(delta, house):
		pass
	else:
		match _goal:
			Goal.PLAYER:
				_step_toward(player.global_position, delta, house)
			Goal.STAIRS:
				_use_stairs(delta, player)
			Goal.SIEGE:
				_attack_entrance(delta, house)

	visible = outside or lvl == house.view_floor
	queue_redraw()


func is_boss() -> bool:
	return false


## Umiejętność specjalna (host). Zwraca true, jeśli w tej klatce zastępuje zwykły ruch.
func _ability(_delta: float, _game: Game, _player: Player, _house: House) -> bool:
	return false


func _near_player(house: House, player: Player) -> bool:
	if _goal != Goal.PLAYER or lvl != player.lvl:
		return false
	var a := house.world_to_tile(position)
	var b := house.world_to_tile(player.global_position)
	return absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


func _compute_path(house: House, player: Player) -> void:
	_repath_cd = randf_range(0.5, 0.9)
	_nav_ver = house.nav_version
	_last_player_tile = house.world_to_tile(player.global_position)
	var my := house.world_to_tile(position)
	var path: Array[Vector2i] = []
	var sealed_out := lvl == 0 and outside and house.is_sealed()
	var e: Entrance = null
	if lvl == 0 and outside:
		e = _siege if _siege != null and _siege.is_intact() else house.pick_siege_entrance(position)
	if not sealed_out:
		if lvl == player.lvl:
			_goal = Goal.PLAYER
			path = house.find_path(lvl, my, _last_player_tile)
		else:
			_goal = Goal.STAIRS
			path = house.find_path(lvl, my, house.nearest_stairs(lvl, position))
		# Otwarte wejście jest daleko? Lepiej wyłamać najbliższą barykadę.
		if e != null and not path.is_empty():
			var to_entrance := position.distance_to(house.tile_center(e.outside_tile)) / House.TILE
			if path.size() > to_entrance * 1.5 + 14.0:
				path.clear()
	if path.is_empty() and lvl == 0:
		if e == null:
			e = _siege if _siege != null and _siege.is_intact() else house.pick_siege_entrance(position)
		if e != null:
			if e != _siege:
				var oc := house.tile_center(e.outside_tile)
				var along := (house.tile_center(e.tile) - oc).normalized()
				_siege_pos = oc + along * 6.0 + Vector2(-along.y, along.x) * randf_range(-10.0, 10.0)
			_siege = e
			_goal = Goal.SIEGE
			path = house.find_path(0, my, e.outside_tile)
	if path.is_empty() and _goal != Goal.SIEGE:
		_goal = Goal.NONE
	if _goal != Goal.SIEGE:
		_siege = null
	_path = path
	_path_i = 1 if path.size() > 1 else path.size()


func _walk_path(delta: float, house: House) -> bool:
	while _path_i < _path.size():
		var target := house.tile_center(_path[_path_i]) + _jitter
		if position.distance_to(target) <= 3.0:
			_path_i += 1
			continue
		_step_toward(target, delta, house)
		return true
	return false


func _use_stairs(delta: float, player: Player) -> void:
	_stairs_t += delta
	if _stairs_t < 0.35:
		return
	_stairs_t = 0.0
	if player.lvl != lvl:
		lvl += signi(player.lvl - lvl)
	_repath_cd = 0.0


func _attack_entrance(delta: float, house: House) -> void:
	if _siege == null or not _siege.is_intact():
		_repath_cd = 0.0
		return
	if position.distance_to(_siege_pos) > 3.0:
		_step_toward(_siege_pos, delta, house)
		return
	attacking = true
	house.damage_entrance(_siege, siege_dps * delta)
	_splinter_cd -= delta
	if _splinter_cd <= 0.0:
		_splinter_cd = randf_range(0.4, 0.9)
		Game.inst.puff(house.tile_center(_siege.tile), Color("b07a3e"), 3)


func _step_toward(target: Vector2, delta: float, house: House) -> void:
	var diff := target - position
	var dist := diff.length()
	if dist < 0.01:
		return
	var mv := diff / dist * minf(speed * delta, dist)
	# obrót tylko przy wyraźnej różnicy w poziomie – tuż przy celu wróg nie "migocze" lewo-prawo
	if absf(diff.x) > 6.0:
		face = signf(diff.x)
	if _try_move(position + mv, house):
		return
	if _try_move(position + Vector2(mv.x, 0), house):
		return
	_try_move(position + Vector2(0, mv.y), house)


func _try_move(p: Vector2, house: House) -> bool:
	if house.enemy_can_stand(lvl, p):
		position = p
		return true
	return false


## Trafienie. killer = id gracza, który trafił (dostaje złom); dir = kierunek i siła
## odrzutu (długość 1 = 4 px); weapon = id broni (do statystyk zabójstw).
func hit(amount: float, dir: Vector2, killer := -1, weapon := "") -> void:
	if not alive:
		return
	var game := Game.inst
	hp -= amount
	_flash = 0.1
	_hurt = HURT_TIME
	if killer < 0 or killer == game.net.my_id():
		last_weapon = weapon
		game.popup_text(position + Vector2(0, -radius * 2.4 - 12.0), str(int(round(amount))), Color("ffd45a"))
	if puppet:
		# u klienta: zgłoś hostowi; jeśli wg nas padł, przestań w niego celować
		game.net.request_hit(net_id, amount, dir)
		if hp <= 0.0:
			alive = false
			_doomed_t = 1.0
		return
	_try_move(position + dir * 4.0, game.house)
	if hp <= 0.0:
		alive = false
		game.on_enemy_killed(self, killer if killer >= 0 else game.net.my_id())
		queue_free()


## Klient: nowy stan z migawki hosta.
func net_update(level: int, pos: Vector2, new_hp: float, is_attacking: bool, new_face: float, in_ability := false) -> void:
	if level != lvl or position.distance_to(pos) > 96.0:
		position = pos
	lvl = level
	_net_pos = pos
	attacking = is_attacking
	ability = in_ability
	face = new_face
	if new_hp < hp - 0.01:
		_hurt = HURT_TIME
	hp = new_hp
	if not alive and _doomed_t <= 0.0:
		alive = true


func _puppet_process(delta: float, house: House) -> void:
	if _doomed_t > 0.0:
		_doomed_t -= delta
	position = position.lerp(_net_pos, 1.0 - exp(-12.0 * delta))
	outside = lvl == 0 and house.is_outside(position)
	if attacking:
		_splinter_cd -= delta
		if _splinter_cd <= 0.0:
			_splinter_cd = randf_range(0.4, 0.9)
			Game.inst.puff(position + Vector2(face * radius, -radius), Color("b07a3e"), 3)
	visible = outside or lvl == house.view_floor
	queue_redraw()


## Środki oczu (lokalnie) – te same co w _draw; w nocy świecą z ciemności.
func eye_points() -> Array[Vector2]:
	var sprite := sprite_path()
	var t := Sprites.tex(sprite)
	if t:
		var sz := t.get_size()
		var pose := _pose(sz.y)
		var eye: Vector3 = Sprites.EYES.get(sprite, Vector3(0.5, 0.12, 0.07))
		# oczy siedzą na tułowiu, więc idą za nim (krok, oddech, odbicie przy patrzeniu w lewo)
		var c: Vector2 = Vector2(-floorf(sz.x * 0.5) + eye.x * sz.x, -sz.y + eye.y * sz.y) + pose["body"]
		var dx := Vector2(eye.z * sz.x, 0)
		var o: Vector2 = pose["origin"]
		var sc: Vector2 = pose["scale"]
		return [o + sc * (c - dx), o + sc * (c + dx)]
	var r := roundf(radius)
	var top := roundf(-r * 2.4) + roundf(sin(_anim * 10.0) * 1.5)
	var ey := top + roundf(r * 0.5) + maxf(3.0, roundf(r * 0.4)) * 0.5
	var ex := roundf(face * r * 0.25)
	return [Vector2(ex - roundf(r * 0.5), ey), Vector2(ex + roundf(r * 0.5), ey)]


func _draw() -> void:
	var r := roundf(radius)
	var outline := HumanoidArt.OUTLINE
	var bob := roundf(sin(_anim * 10.0) * 1.5)
	var lunge := roundf(sin(_anim * 18.0) * 3.0) if attacking else 0.0
	if _draw_sprite(r, bob, lunge):
		return
	var body := Color.WHITE if _flash > 0.0 else color
	var dark := body.darkened(0.35)
	var off := Vector2(lunge * face, 0)
	draw_rect(Rect2(-r - 1.0, 3, r * 2.0 + 2.0, 6), Color(0, 0, 0, 0.3))
	var top := roundf(-r * 2.4) + bob
	var rect := Rect2(Vector2(-r, top) + off, Vector2(r * 2.0, -top + 3.0))
	var arm_y := top + r + 2.0
	var arm_l := Rect2(rect.position.x - 4.0, arm_y, 4, r)
	var arm_r := Rect2(rect.end.x, arm_y, 4, r)
	for a in [arm_l, arm_r]:
		draw_rect(a.grow(1.0), outline)
		draw_rect(a, dark)
	draw_rect(rect.grow(1.0), outline)
	draw_rect(rect, body)
	draw_rect(Rect2(rect.position.x + r * 1.3, rect.position.y, r * 0.7, rect.size.y), body.darkened(0.15))
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 2), body.lightened(0.2))
	draw_rect(Rect2(rect.position.x, rect.end.y - 5.0, rect.size.x, 5), dark)
	draw_rect(Rect2(rect.position.x + r - 1.0, rect.end.y - 5.0, 2, 5), outline)
	if kind == "heavy":
		for hx in [rect.position.x + 1.0, rect.end.x - 5.0]:
			draw_rect(Rect2(hx - 1.0, top - 7.0, 6, 8), outline)
			draw_rect(Rect2(hx, top - 6.0, 4, 6), Color("e8dcc0"))
	var es := maxf(3.0, roundf(r * 0.4))
	var ey := top + roundf(r * 0.5)
	var ex := roundf(face * r * 0.25)
	for sx in [-1.0, 1.0]:
		var e := Rect2(off.x + ex + sx * roundf(r * 0.5) - es * 0.5, ey, es, es)
		draw_rect(e, Color.WHITE)
		draw_rect(Rect2(e.position.x + (es - 2.0 if face > 0 else 0.0), e.position.y + es - 2.0, 2, 2), Color("b3202a"))
	draw_rect(Rect2(off.x + ex - r * 0.45, ey + es + 3.0, r * 0.9, 2), outline)
	if hp < max_hp and not is_boss():
		draw_rect(Rect2(-13, top - 12.0, 26, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-11, top - 10.0, 22.0 * hp / max_hp, 2), Color("e04848"))


## Chód z faktycznego ruchu (działa też u klienta, gdzie pozycja przychodzi z sieci):
## stoi – oddycha, idzie – przestawia nogi w tempie zależnym od prędkości.
func _animate(delta: float) -> void:
	var moved := 0.0
	if _prev_pos != Vector2.INF:
		moved = minf(position.distance_to(_prev_pos), 6.0)
	_prev_pos = position
	var going := clampf(moved / maxf(delta, 0.001) / 16.0, 0.0, 1.0)
	_walk = lerpf(_walk, going, 1.0 - exp(-12.0 * delta))
	# jeden krok co kilka pikseli drogi (u większych dłuższy), więc nogi nie "ślizgają się"
	_step += moved / (6.0 + Sprites.height(sprite_path()) * 0.06)
	_face_vis = move_toward(_face_vis, face, delta * 14.0)
	_hurt = maxf(0.0, _hurt - delta)


## Poza w tej klatce (wspólna dla rysowania, oczu i paska życia): origin – gdzie stoją stopy,
## scale – odbicie w lewo/prawo i zgniecenie, body – przesunięcie tułowia, legs – uniesienie nóg.
func _pose(h: float) -> Dictionary:
	var walk := Sprites.walk_pose(h, _step, _walk, _anim)
	var squash := 0.0
	var lunge := 0.0
	if attacking:
		var swing := sin(_anim * 18.0)
		lunge = roundf(swing * 3.0) * face
		squash = maxf(0.0, swing) * 0.07
	squash = maxf(squash, _hurt / HURT_TIME * 0.16)
	return {
		"origin": Vector2(lunge, 4), "scale": Vector2(_face_vis * (1.0 + squash), 1.0 - squash),
		"body": walk["body"], "legs": walk["legs"],
	}


## Wróg ze sprite'a (orki). Zwraca false, gdy brak grafiki – wtedy rysujemy placeholder.
## Jeden obrazek, ale animowany po kawałku: nogi (lewa/prawa połowa dołu) unoszą się na zmianę,
## tułów buja się w rytm kroków, przy obrocie sprite przechodzi płynnie na drugą stronę.
func _draw_sprite(_r: float, _bob: float, _lunge: float) -> bool:
	var t := Sprites.unshadowed(sprite_path())
	if t == null:
		return false
	var w := t.get_size().x
	var h := t.get_size().y
	var pose := _pose(h)
	var o: Vector2 = pose["origin"]
	# cień: miękka elipsa pod stopami (nie podskakuje z nogami)
	Sprites.draw_shadow(self, Vector2(o.x, 4), w * 0.36)
	Sprites.draw_walker(self, t, o, pose["scale"], pose["body"], pose["legs"],
		Sprites.FLASH if _flash > 0.0 else Color.WHITE)
	if hp < max_hp and not is_boss():
		var top := sprite_top()
		draw_rect(Rect2(-13, top - 8.0, 26, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-11, top - 6.0, 22.0 * hp / max_hp, 2), Color("e04848"))
	return true


## Górna krawędź wroga (lokalnie) – do napisów nad głową (boss) i paska życia.
func sprite_top() -> float:
	var h := Sprites.height(sprite_path())
	if h > 0.0:
		var pose := _pose(h)
		return pose["origin"].y + (-h + pose["body"].y) * pose["scale"].y
	return roundf(-roundf(radius) * 2.4) + roundf(sin(_anim * 10.0) * 1.5)


## Sprite tego wroga (wariant orka zależy od net_id, więc w coopie jest wszędzie ten sam).
func sprite_path() -> String:
	return Sprites.enemy_path(kind, net_id)

