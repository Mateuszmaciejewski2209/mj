class_name Game
extends Node2D
## Główny węzeł gry: fazy (przygotowanie -> fala -> przerwa -> fala ...), zasoby,
## spawn wrogów, łupy. Wszystko tworzone z kodu – scena main.tscn ma tylko ten skrypt.

enum Phase { PREP, WAVE, BREAK, OVER }

const PREP_TIME := 60.0
const BREAK_TIME := 25.0
const MAX_ALIVE := 140

static var inst: Game

var phase: Phase = Phase.PREP
var time_left := PREP_TIME
var wave := 0
var kills := 0

var planks := 0
var ammo := 60
var scrap := 0
var medkits := 0

var house: House
var player: Player
var shopkeeper: Shopkeeper
var bullets: Bullets
var hud: Hud
var pickups_root: Node2D
var enemies_root: Node2D
var fx_root: Node2D

var _to_spawn := 0
var _spawn_cd := 0.0
var _spawn_interval := 1.0


func _enter_tree() -> void:
	inst = self


func _ready() -> void:
	randomize()
	_setup_input()
	house = House.new()
	house.name = "House"
	add_child(house)
	house.build()
	pickups_root = _layer("Pickups")
	shopkeeper = Shopkeeper.new()
	shopkeeper.name = "Shopkeeper"
	shopkeeper.position = house.tile_center(house.shop_tile)
	add_child(shopkeeper)
	shopkeeper.leave()
	enemies_root = _layer("Enemies")
	player = Player.new()
	player.name = "Player"
	player.position = house.tile_center(house.player_start_tile)
	add_child(player)
	bullets = Bullets.new()
	bullets.name = "Bullets"
	add_child(bullets)
	fx_root = _layer("Fx")
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	_spawn_loose_loot(1.0)
	hud.announce("Masz 60 sekund! Zbieraj i barykaduj.")


func _layer(n: String) -> Node2D:
	var node := Node2D.new()
	node.name = n
	add_child(node)
	return node


func _process(delta: float) -> void:
	match phase:
		Phase.PREP:
			time_left -= delta
			if time_left <= 0.0 or Input.is_action_just_pressed("skip_phase"):
				_start_wave()
		Phase.WAVE:
			_process_spawning(delta)
			if _to_spawn <= 0 and enemies_root.get_child_count() == 0:
				_start_break()
		Phase.BREAK:
			time_left -= delta
			if time_left <= 0.0 or Input.is_action_just_pressed("skip_phase"):
				_start_wave()


# --- fazy ----------------------------------------------------------------------

func _start_wave() -> void:
	wave += 1
	phase = Phase.WAVE
	_to_spawn = 8 + wave * 6
	var duration := 16.0 + wave * 4.0
	_spawn_interval = duration / float(_to_spawn) * 2.0
	_spawn_cd = 1.0
	shopkeeper.leave()
	hud.close_shop()
	hud.announce("FALA %d" % wave)


func _start_break() -> void:
	phase = Phase.BREAK
	time_left = BREAK_TIME
	shopkeeper.arrive()
	_spawn_loose_loot(0.5)
	hud.announce("Fala %d przetrwana! Sklepikarz czeka na parterze." % wave)


func game_over() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	hud.close_shop()
	get_tree().paused = true


func _process_spawning(delta: float) -> void:
	if _to_spawn <= 0:
		return
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	_spawn_cd = _spawn_interval * randf_range(0.7, 1.3)
	if enemies_root.get_child_count() >= MAX_ALIVE:
		return
	var group := mini(_to_spawn, randi_range(1, 3))
	var origin := _random_edge_point()
	var map := house.map_size_px()
	for i in group:
		var e := Enemy.new()
		e.setup(_roll_enemy_kind(), wave)
		var p := origin + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		e.position = p.clamp(Vector2(40, 40), map - Vector2(40, 40))
		enemies_root.add_child(e)
	_to_spawn -= group


func _random_edge_point() -> Vector2:
	var map := house.map_size_px()
	var m := 48.0
	match randi() % 4:
		0:
			return Vector2(randf_range(m, map.x - m), m)
		1:
			return Vector2(randf_range(m, map.x - m), map.y - m)
		2:
			return Vector2(m, randf_range(m, map.y - m))
	return Vector2(map.x - m, randf_range(m, map.y - m))


func _roll_enemy_kind() -> String:
	var pool := [["zwykly", 1.0]]
	if wave >= 2:
		pool.append(["szybki", 0.25 + 0.05 * wave])
	if wave >= 3:
		pool.append(["taran", 0.08 + 0.03 * wave])
	var total := 0.0
	for p in pool:
		total += p[1]
	var r := randf() * total
	for p in pool:
		r -= p[1]
		if r <= 0.0:
			return p[0]
	return "zwykly"


# --- zasoby i łupy -----------------------------------------------------------

func enemies_left() -> int:
	return _to_spawn + enemies_root.get_child_count()


func use_ammo(n: int) -> void:
	ammo = maxi(0, ammo - n)


func add_resource(kind: String, amount: int, at: Vector2) -> void:
	var label := ""
	var col := Color.WHITE
	match kind:
		"deski":
			planks += amount
			label = "Deski"
			col = Color("e0a96a")
		"amunicja":
			ammo += amount
			label = "Naboje"
			col = Color("ffd45a")
		"zlom":
			scrap += amount
			label = "Złom"
			col = Color("c8d2dc")
		"apteczka":
			medkits += amount
			label = "Apteczka"
			col = Color("ff8a8a")
	popup_text(at + Vector2(0, -40), "+%d %s" % [amount, label], col)


func collect(p: Pickup) -> void:
	if p.kind == "bonus":
		Loot.apply_bonus(p.bonus_id, player)
		var b: Dictionary = Loot.BONUSES[p.bonus_id]
		hud.announce("%s: %s" % [b["name"], b["desc"]])
		popup_text(player.global_position + Vector2(0, -52), b["name"], Color("d9a6ff"))
	else:
		add_resource(p.kind, p.amount, player.global_position)


func spawn_pickup(item: Dictionary, lvl: int, from: Vector2, to: Vector2, homing := false) -> void:
	var p := Pickup.new()
	p.setup(item, lvl, from, to, homing)
	pickups_root.add_child(p)


func _spawn_loose_loot(chance: float) -> void:
	for spot in house.loose_spots:
		if randf() < chance:
			var c := house.tile_center(spot["tile"]) + Vector2(randf_range(-6, 6), randf_range(-6, 6))
			spawn_pickup(Loot.roll_item(), spot["lvl"], c, c)


func open_stash(s: Stash) -> void:
	s.searched = true
	house.stash_changed(s)
	var from := house.tile_center(s.tile)
	var spots := house.free_tiles_around(s.lvl, s.tile)
	for item in Loot.roll_stash():
		var to := player.global_position
		if not spots.is_empty():
			to = house.tile_center(spots.pick_random()) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		spawn_pickup(item, s.lvl, from, to)
	puff(from, Color("e3c26b"), 5)


func place_plank(e: Entrance) -> void:
	if planks <= 0 or not e.can_add_plank():
		return
	planks -= 1
	house.add_plank(e, Entrance.PLANK_HP * player.barricade_mult)
	puff(house.tile_center(e.tile), Color("b07a3e"), 4)


func on_enemy_killed(e: Enemy) -> void:
	kills += 1
	puff(e.position + Vector2(0, -e.radius * 1.2), e.color, 12)
	spawn_pickup({"kind": "zlom", "amount": randi_range(e.scrap.x, e.scrap.y)}, e.lvl, e.position, e.position, true)
	if randf() < 0.12:
		spawn_pickup({"kind": "amunicja", "amount": 6}, e.lvl, e.position, e.position + Vector2(12, 0), true)
	if randf() < 0.06:
		spawn_pickup({"kind": "deski", "amount": 1}, e.lvl, e.position, e.position + Vector2(-12, 0), true)


func on_entrance_broken(e: Entrance) -> void:
	hud.alert("Wyłamali: %s!" % e.display_name())


func enemy_on_tile(c: Vector2i, lvl: int) -> bool:
	for e: Enemy in enemies_root.get_children():
		if e.alive and e.lvl == lvl and house.world_to_tile(e.position) == c:
			return true
	return false


# --- efekty -------------------------------------------------------------------

func popup_text(at: Vector2, text: String, col: Color) -> void:
	var t := FloatingText.new()
	t.text = text
	t.color = col
	t.position = at
	fx_root.add_child(t)


func puff(at: Vector2, col: Color, n: int) -> void:
	var p := Puff.new()
	p.setup(col, n)
	p.position = at
	fx_root.add_child(p)


# --- sterowanie --------------------------------------------------------------

func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("interact", [KEY_E])
	_bind("use_medkit", [KEY_Q])
	_bind("skip_phase", [KEY_ENTER, KEY_KP_ENTER])
	_bind("pause", [KEY_ESCAPE])
	_bind("restart", [KEY_R])
	_bind("shop_reroll", [KEY_F])
	_bind("shop_1", [KEY_1])
	_bind("shop_2", [KEY_2])
	_bind("shop_3", [KEY_3])
	_bind("shop_4", [KEY_4])
	_bind("fullscreen", [KEY_F11])


func _bind(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
