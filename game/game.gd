class_name Game
extends Node2D
## Główny węzeł gry: fazy (przygotowanie -> fala -> przerwa -> fala ...), zasoby,
## spawn wrogów, łupy. Wszystko tworzone z kodu – scena main.tscn ma tylko ten skrypt.
## W coopie (Net) host liczy fazy, wrogów i łupy; klienci dostają ich stan z sieci.

enum Phase { PREP, WAVE, BREAK, OVER }

const PREP_TIME := 60.0
const BREAK_TIME := 120.0
const MAX_ALIVE := 140
const REVIVE_HP := 0.5

static var inst: Game

var phase: Phase = Phase.PREP
var time_left := PREP_TIME
var wave := 0
var kills := 0

## Ekwipunek lokalnego gracza (w coopie każdy ma własny).
var planks := 0
var ammo := 60
var scrap := 0
var medkits := 0

var net: Net
var house: House
## Lokalny gracz (ten, którym sterujemy).
var player: Player
## Wszyscy gracze: id klienta -> Player.
var players: Dictionary = {}
var shopkeeper: Shopkeeper
var bullets: Bullets
var hud: Hud
var pickups_root: Node2D
## Padający zabici wrogowie – osobna warstwa pod żywymi (enemies_root liczy żywych do końca fali).
var corpses_root: Node2D
var enemies_root: Node2D
var fx_root: Node2D
var night: Night
## Wrogowie i łupy wg identyfikatora sieciowego (ten sam u hosta i klientów).
var enemy_by_id: Dictionary = {}
var pickups: Dictionary = {}

var _to_spawn := 0
## Boss, który ma jeszcze wejść w tej fali ("" = brak).
var _boss_pending := ""
var _spawn_cd := 0.0
var _spawn_interval := 1.0
var _next_enemy_id := 1
var _next_pickup_id := 1
var _net_left := 0

## Statystyki tej gry (zapis w Stats po zakończeniu).
var run_time := 0.0
var run_kills := 0
var run_bosses := 0
var run_weapon_kills: Dictionary = {}
var waves_done := 0
var run_mode := "solo"
var _stats_saved := false


func _enter_tree() -> void:
	inst = self


func _ready() -> void:
	randomize()
	run_mode = ["solo", "LAN", "online"][Net.mode]
	_setup_input()
	net = Net.new()
	net.name = "Net"
	add_child(net)
	house = House.new()
	house.name = "House"
	add_child(house)
	# lokacja: w coopie wybór hosta (przyszedł w lobby), solo z ustawień; rozmiar wg liczby graczy
	var location := Profile.location()
	if Net.online():
		location = Net.host_location if Net.host_location != "" else location
	house.build(HouseLayout.pick(location, net.client_ids().size()))
	pickups_root = _layer("Pickups")
	shopkeeper = Shopkeeper.new()
	shopkeeper.name = "Shopkeeper"
	shopkeeper.position = house.tile_center(house.shop_tile)
	add_child(shopkeeper)
	shopkeeper.leave()
	corpses_root = _layer("Corpses")
	enemies_root = _layer("Enemies")
	var ids := net.client_ids()
	for i in ids.size():
		_add_player(ids[i], i)
	bullets = Bullets.new()
	bullets.name = "Bullets"
	add_child(bullets)
	fx_root = _layer("Fx")
	night = Night.new()
	night.name = "Night"
	add_child(night)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	if net.is_host():
		_spawn_loose_loot(1.0)
	hud.announce("Masz 60 sekund do zmroku! Zbieraj i barykaduj.")
	net.request_sync()
	net.send_look(player.look)


func _layer(n: String) -> Node2D:
	var node := Node2D.new()
	node.name = n
	add_child(node)
	return node


func _add_player(id: int, slot: int) -> Player:
	var p := Player.new()
	p.net_id = id
	p.slot = slot
	p.is_local = id == net.my_id()
	p.name = "Player%d" % slot
	var offsets := [0, 1, -1, 2]
	p.position = house.tile_center(house.player_start_tile + Vector2i(offsets[slot % 4], 0))
	if p.is_local:
		p.look = Profile.look().duplicate()
	add_child(p)
	players[id] = p
	if p.is_local:
		player = p
	return p


## Coop: wygląd i nick innego gracza. Na pierwszy wygląd od kogoś odsyłamy swój,
## żeby dostał go też ten, kto wczytał grę później.
func apply_look(id: int, look: Dictionary) -> void:
	var p: Player = players.get(id)
	if p == null or p.is_local:
		return
	var first := p.nick == ""
	p.set_look(Profile.sanitize(look))
	if first:
		net.send_look(player.look)


## Cięcie bronią białą: ślad na ekranie; własne wysyłamy innym.
func slash(pos: Vector2, lvl: int, angle: float, arc: float, reach: float, weapon: String, local: bool) -> void:
	var s := Slash.new()
	s.position = pos
	s.lvl = lvl
	s.angle = angle
	s.arc = arc
	s.reach = reach
	s.color = Color("ffd9a0") if weapon == "axe" else Color("e8f0ff")
	fx_root.add_child(s)
	if local:
		net.send_swing(PackedFloat32Array([pos.x, pos.y, lvl, angle, arc, reach, Weapons.IDS.find(weapon)]))


func remote_swing(id: int, d: PackedFloat32Array) -> void:
	var wi := int(d[6])
	var weapon: String = Weapons.IDS[wi] if wi >= 0 and wi < Weapons.IDS.size() else "sword"
	var p: Player = players.get(id)
	if p != null and not p.is_local:
		p.show_swing(weapon, d[3], d[4], d[5])
	slash(Vector2(d[0], d[1]), int(d[2]), d[3], d[4], d[5], weapon, false)


# --- statystyki ----------------------------------------------------------------

func _record_kill(e: Enemy) -> void:
	run_kills += 1
	var w := e.last_weapon if e.last_weapon != "" else player._held_weapon()
	run_weapon_kills[w] = int(run_weapon_kills.get(w, 0)) + 1


## Zapis gry do statystyk (raz na grę; krótkich prób poniżej 20 s bez fali nie liczymy).
func save_stats(died: bool) -> void:
	if _stats_saved or player == null:
		return
	if waves_done == 0 and run_time < 20.0:
		return
	_stats_saved = true
	var names := PackedStringArray()
	for w in player.weapons:
		names.append("%s %d" % [Weapons.name_of(w["id"]), w["level"]])
	Stats.record({"date": Time.get_datetime_string_from_system(false, true),
		"mode": run_mode, "players": players.size(), "wave": waves_done,
		"kills": run_kills, "team_kills": kills, "time": run_time, "bosses": run_bosses, "died": died,
		"weapon_kills": run_weapon_kills, "weapons": ", ".join(names), "name": player.nick,
		"place": HouseLayout.NAMES.get(house.layout, "")})


func _exit_tree() -> void:
	save_stats(false)


func _process(delta: float) -> void:
	if phase != Phase.OVER:
		run_time += delta
	if Input.is_action_just_pressed("skip_phase") and not hud.is_shop_open():
		if net.is_host():
			skip_phase()
		else:
			net.request_skip()
	if not net.is_host():
		if phase == Phase.PREP or phase == Phase.BREAK:
			time_left = maxf(0.0, time_left - delta)
		return
	match phase:
		Phase.PREP:
			time_left -= delta
			if time_left <= 0.0:
				_start_wave()
		Phase.WAVE:
			_process_spawning(delta)
			if _to_spawn <= 0 and _boss_pending == "" and enemies_root.get_child_count() == 0:
				_start_break()
		Phase.BREAK:
			time_left -= delta
			if time_left <= 0.0:
				_start_wave()
	if phase != Phase.OVER and all_players_dead():
		game_over()


# --- fazy ----------------------------------------------------------------------

func skip_phase() -> void:
	if phase == Phase.PREP or phase == Phase.BREAK:
		_start_wave()


func _start_wave() -> void:
	var next := wave + 1
	_to_spawn = 8 + next * 6
	_boss_pending = EnemyTypes.boss_for_wave(next)
	if _boss_pending != "":
		# fala z bossem: mniej zwykłych wrogów, boss wchodzi pierwszy
		_to_spawn = int(_to_spawn * 0.6)
	var duration := 16.0 + next * 4.0
	_spawn_interval = duration / float(_to_spawn) * 2.0
	_spawn_cd = 1.0
	enter_phase(Phase.WAVE, wave + 1, 0.0)
	net.send_phase(phase, wave, time_left)


func _start_break() -> void:
	enter_phase(Phase.BREAK, wave, BREAK_TIME)
	net.send_phase(phase, wave, time_left)
	_spawn_loose_loot(0.5)


## Zmiana fazy po stronie każdego gracza (UI, sklepikarz, odrodzenie).
func enter_phase(p: int, w: int, t: float, show := true) -> void:
	if p == Phase.OVER:
		game_over()
		return
	var changed := p != phase or w != wave
	phase = p as Phase
	wave = w
	time_left = t
	if not changed:
		return
	match phase:
		Phase.WAVE:
			shopkeeper.leave()
			hud.close_shop()
			var boss := EnemyTypes.boss_for_wave(wave)
			if show and boss != "":
				hud.announce("FALA %d – BOSS: %s!" % [wave, EnemyTypes.display_name(boss)])
			elif show:
				hud.announce("FALA %d" % wave)
		Phase.BREAK:
			waves_done = maxi(waves_done, wave)
			shopkeeper.arrive()
			if player.dead:
				player.revive(player.max_hp * REVIVE_HP)
			if show:
				hud.announce("Fala %d przetrwana! Sklepikarz czeka na parterze." % wave)


func apply_snapshot(p: int, t: float, w: int, left: int, k: int) -> void:
	if p != phase or w != wave:
		enter_phase(p, w, t)
	if p == Phase.PREP or p == Phase.BREAK:
		time_left = t
	_net_left = left
	kills = k


func game_over() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	hud.close_shop()
	if net.is_host():
		net.send_game_over()
	save_stats(true)
	get_tree().paused = true


func restart() -> void:
	if not net.is_host():
		return
	net.send_restart()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _process_spawning(delta: float) -> void:
	if _to_spawn <= 0 and _boss_pending == "":
		return
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	_spawn_cd = _spawn_interval * randf_range(0.7, 1.3)
	var map := house.map_size_px()
	if _boss_pending != "":
		spawn_enemy(_boss_pending, _random_edge_point())
		hud.alert("%s nadchodzi!" % EnemyTypes.display_name(_boss_pending))
		_boss_pending = ""
		return
	if enemies_root.get_child_count() >= MAX_ALIVE:
		return
	var group := mini(_to_spawn, randi_range(1, 3))
	var origin := _random_edge_point()
	for i in group:
		var p := origin + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		spawn_enemy(EnemyTypes.roll_normal(wave), p.clamp(Vector2(40, 40), map - Vector2(40, 40)))
	_to_spawn -= group


## Host: nowy wróg (zwykły albo boss) w podanym miejscu.
func spawn_enemy(kind: String, pos: Vector2, lvl := 0) -> Enemy:
	var e := EnemyTypes.create(kind)
	e.setup(kind, maxi(wave, 1), players.size())
	e.net_id = _next_enemy_id
	_next_enemy_id = _next_enemy_id % 65535 + 1
	e.position = pos
	e.lvl = lvl
	enemies_root.add_child(e)
	enemy_by_id[e.net_id] = e
	return e


## Żywy boss (do paska HP w HUD) albo null.
func current_boss() -> Enemy:
	for e: Enemy in enemies_root.get_children():
		if e.alive and e.is_boss():
			return e
	return null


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


# --- gracze ----------------------------------------------------------------------

func apply_player_state(id: int, data: PackedFloat32Array) -> void:
	if id == net.my_id():
		return
	var p: Player = players.get(id)
	if p == null:
		p = _add_player(id, players.size())
	p.apply_state(data)


func remove_remote_player(id: int) -> void:
	var p: Player = players.get(id)
	if p == null or p.is_local:
		return
	players.erase(id)
	p.queue_free()
	hud.alert("Gracz %d opuścił grę" % (p.slot + 1))
	for pk: Pickup in pickups.values():
		if pk.target_id == id:
			pk.fly_to(-1)


func all_players_dead() -> bool:
	for p: Player in players.values():
		if not p.dead:
			return false
	return not players.is_empty()


## Najbliższy żywy gracz – ten sam poziom ma pierwszeństwo.
func nearest_player(pos: Vector2, lvl: int) -> Player:
	var best: Player = null
	var best_d := INF
	for p: Player in players.values():
		if p.dead:
			continue
		var d := pos.distance_to(p.global_position) + (0.0 if p.lvl == lvl else 4000.0)
		if d < best_d:
			best_d = d
			best = p
	return best


# --- wrogowie ------------------------------------------------------------------

func enemies_left() -> int:
	if not net.is_host():
		return _net_left
	return _to_spawn + (1 if _boss_pending != "" else 0) + enemies_root.get_child_count()


## Klient: wróg z migawki hosta (marionetka).
func update_puppet(id: int, kind: String, lvl: int, pos: Vector2, hp: float, attacking: bool, face: float,
		in_ability := false) -> void:
	var e: Enemy = enemy_by_id.get(id)
	if e == null or not is_instance_valid(e):
		e = EnemyTypes.create(kind)
		e.setup(kind, maxi(wave, 1), players.size())
		e.puppet = true
		e.net_id = id
		e.position = pos
		e.lvl = lvl
		enemies_root.add_child(e)
		enemy_by_id[id] = e
		if e.is_boss():
			hud.alert("%s nadchodzi!" % EnemyTypes.display_name(kind))
	e.net_update(lvl, pos, hp, attacking, face, in_ability)


func remove_puppet(id: int, killed: bool, killer := -1) -> void:
	var e: Enemy = enemy_by_id.get(id)
	enemy_by_id.erase(id)
	if e == null or not is_instance_valid(e):
		return
	if killed:
		puff(e.position + Vector2(0, -e.radius * 1.2), e.color, 12)
		spawn_corpse(e)
		if killer == net.my_id():
			_record_kill(e)
		if e.is_boss():
			run_bosses += 1
			hud.announce("%s pokonany!" % EnemyTypes.display_name(e.kind))
	e.queue_free()


func on_enemy_killed(e: Enemy, killer: int) -> void:
	kills += 1
	enemy_by_id.erase(e.net_id)
	if not players.has(killer):
		var np := nearest_player(e.position, e.lvl)
		killer = np.net_id if np != null else net.my_id()
	net.send_enemy_died(e.net_id, killer)
	if killer == net.my_id():
		_record_kill(e)
	puff(e.position + Vector2(0, -e.radius * 1.2), e.color, 12)
	spawn_corpse(e)
	if e.is_boss():
		run_bosses += 1
		_drop_boss_loot(e, killer)
		return
	spawn_pickup({"kind": "zlom", "amount": randi_range(e.scrap.x, e.scrap.y)}, e.lvl, e.position, e.position, killer)
	if randf() < 0.12:
		spawn_pickup({"kind": "amunicja", "amount": 6}, e.lvl, e.position, e.position + Vector2(12, 0), killer)
	if randf() < 0.06:
		spawn_pickup({"kind": "deski", "amount": 1}, e.lvl, e.position, e.position + Vector2(-12, 0), killer)


## Łupy po bossie: złom dla zabójcy, a na ziemi bonus, apteczka, deski i naboje dla każdego.
func _drop_boss_loot(e: Enemy, killer: int) -> void:
	hud.announce("%s pokonany!" % EnemyTypes.display_name(e.kind))
	spawn_pickup({"kind": "zlom", "amount": randi_range(e.scrap.x, e.scrap.y)}, e.lvl, e.position, e.position, killer)
	var drops := [
		{"kind": "bonus", "amount": 1, "bonus": Loot.BONUSES.keys().pick_random()},
		{"kind": "apteczka", "amount": 1},
		{"kind": "deski", "amount": 3},
		{"kind": "amunicja", "amount": 24},
	]
	for i in drops.size():
		var to: Vector2 = e.position + Vector2.from_angle(TAU * i / drops.size()) * 40.0
		spawn_pickup(drops[i], e.lvl, e.position, to)


func on_entrance_broken(e: Entrance) -> void:
	hud.alert("Wyłamali: %s!" % e.display_name())


func enemy_on_tile(c: Vector2i, lvl: int) -> bool:
	for e: Enemy in enemies_root.get_children():
		if e.alive and e.lvl == lvl and house.world_to_tile(e.position) == c:
			return true
	return false


# --- zasoby i łupy -----------------------------------------------------------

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


## Łup doleciał do lokalnego gracza.
func collect(p: Pickup) -> void:
	if p.kind == "bonus":
		Loot.apply_bonus(p.bonus_id, player)
		var b: Dictionary = Loot.BONUSES[p.bonus_id]
		hud.announce("%s: %s" % [b["name"], b["desc"]])
		popup_text(player.global_position + Vector2(0, -52), b["name"], Color("d9a6ff"))
	else:
		add_resource(p.kind, p.amount, player.global_position)
	remove_pickup(p.net_id)
	net.send_pickup_remove(p.net_id)


## Host: nowy łup. target = id gracza, do którego od razu poleci (łupy z wrogów).
func spawn_pickup(item: Dictionary, lvl: int, from: Vector2, to: Vector2, target := -1) -> void:
	var p := Pickup.new()
	p.net_id = _next_pickup_id
	_next_pickup_id += 1
	p.setup(item, lvl, from, to, target)
	pickups_root.add_child(p)
	pickups[p.net_id] = p
	net.send_pickup_spawn(p)


func spawn_pickup_from_net(data: Array) -> void:
	if pickups.has(int(data[0])):
		return
	var p := Pickup.from_pack(data)
	pickups_root.add_child(p)
	pickups[p.net_id] = p


func remove_pickup(id: int) -> void:
	var p: Pickup = pickups.get(id)
	pickups.erase(id)
	if p != null and is_instance_valid(p):
		p.queue_free()


func _spawn_loose_loot(chance: float) -> void:
	for spot in house.loose_spots:
		if randf() < chance:
			var c := house.tile_center(spot["tile"]) + Vector2(randf_range(-6, 6), randf_range(-6, 6))
			spawn_pickup(Loot.roll_item(), spot["lvl"], c, c)


## Gracz skończył przeszukiwać szafkę.
func request_open_stash(s: Stash) -> void:
	if net.is_host():
		open_stash(s, net.my_id())
		return
	s.searched = true
	house.stash_changed(s)
	net.request_stash(house.stashes.find(s))


## Host: otwiera szafkę i rozrzuca łupy.
func open_stash(s: Stash, _opener: int) -> void:
	if s.searched:
		return
	s.searched = true
	house.stash_changed(s)
	net.send_stash(house.stashes.find(s))
	var from := house.tile_center(s.tile)
	var spots := house.free_tiles_around(s.lvl, s.tile)
	for item in Loot.roll_stash():
		var to := from + Vector2(randf_range(-16, 16), 24)
		if not spots.is_empty():
			to = house.tile_center(spots.pick_random()) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		spawn_pickup(item, s.lvl, from, to)
	puff(from, Color("e3c26b"), 5)


## Gracz przybija deskę (zużywa własną deskę, barykadę liczy host).
func place_plank(e: Entrance) -> void:
	if planks <= 0 or not e.can_add_plank():
		return
	planks -= 1
	var hp_value := Entrance.PLANK_HP * player.barricade_mult
	if net.is_host():
		apply_plank(e, hp_value)
	else:
		net.request_plank(house.entrances.find(e), hp_value)
		puff(house.tile_center(e.tile), Color("b07a3e"), 4)


func apply_plank(e: Entrance, hp_value: float) -> void:
	house.add_plank(e, hp_value)
	puff(house.tile_center(e.tile), Color("b07a3e"), 4)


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


## Zabity wróg przewraca się i znika (tylko ze sprite'em; placeholder znika od razu).
func spawn_corpse(e: Enemy) -> void:
	var c := Corpse.new()
	if c.setup(e):
		corpses_root.add_child(c)
	else:
		c.free()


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
	_bind("to_menu", [KEY_M])
	_bind("shop_reroll", [KEY_F])
	_bind("shop_1", [KEY_1])
	_bind("shop_2", [KEY_2])
	_bind("shop_3", [KEY_3])
	_bind("shop_4", [KEY_4])
	_bind("shop_5", [KEY_5])
	_bind("weapon_1", [KEY_1])
	_bind("weapon_2", [KEY_2])
	_bind("weapon_3", [KEY_3])
	_bind("attack", [KEY_SPACE])
	if InputMap.action_get_events("attack").size() < 2:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", click)
	_bind("fullscreen", [KEY_F11])


static func _bind(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
