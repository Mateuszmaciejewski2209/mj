class_name Net
extends Node
## Warstwa sieciowa coopa (GD-Sync).
## - Host liczy świat: wrogów, fale, barykady, szafki, łupy na ziemi.
## - Każdy gracz steruje swoją postacią i ma własny ekwipunek (deski, naboje, złom, apteczki).
## - Trafienia we wrogów liczy strzelający i zgłasza je hostowi.
## W trybie SOLO nic nie jest wysyłane, a gra działa jak host bez innych graczy.

enum Mode { SOLO, LAN, ONLINE }

const SNAPSHOT_RATE := 15.0
const STATE_RATE := 20.0

## Ustawiane przez menu, przetrwają przeładowanie sceny.
static var mode: Mode = Mode.SOLO
static var lobby_name := "dom"
static var menu_message := ""
## Lokacja wybrana przez hosta (przychodzi do klientów w menu lobby, zanim ruszy gra).
static var host_location := ""
static var inst: Net

var _snap_t := 0.0
var _state_t := 0.0
var _host := 0


func _enter_tree() -> void:
	inst = self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not online():
		return
	for f in [rpc_snapshot, rpc_phase, rpc_enemy_died, rpc_pickup_spawn, rpc_pickup_fly,
			rpc_pickup_remove, rpc_stash, rpc_game_over, rpc_restart, rpc_refund_plank, rpc_full_sync,
			rpc_player_state, rpc_shot, rpc_req_hit, rpc_req_plank, rpc_req_stash, rpc_req_skip,
			rpc_req_sync, rpc_look, rpc_swing]:
		GDSync.expose_func(f)
	_host = GDSync.get_host()
	GDSync.client_left.connect(_on_client_left)
	GDSync.disconnected.connect(_on_disconnected)
	GDSync.host_changed.connect(_on_host_changed)


## Klient prosi hosta o pełny stan (łupy, szafki, faza) – po wczytaniu sceny.
func request_sync() -> void:
	if online() and not is_host():
		GDSync.call_func(rpc_req_sync)


static func online() -> bool:
	return mode != Mode.SOLO


func is_host() -> bool:
	return not online() or GDSync.is_host()


func my_id() -> int:
	return GDSync.get_client_id() if online() else 0


func host_id() -> int:
	return _host


## Wszyscy gracze w lobby, host pierwszy, reszta wg ID (ta sama kolejność u wszystkich).
func client_ids() -> Array:
	if not online():
		return [0]
	var ids: Array = GDSync.lobby_get_all_clients().duplicate()
	if not ids.has(my_id()):
		ids.append(my_id())
	ids.sort()
	var h := host_id()
	if ids.has(h):
		ids.erase(h)
		ids.push_front(h)
	return ids


func leave_to_menu(message := "") -> void:
	menu_message = message
	if online():
		GDSync.lobby_leave()
		GDSync.stop_multiplayer()
	mode = Mode.SOLO
	get_tree().paused = false
	get_tree().change_scene_to_file("res://game/menu.tscn")


func _process(delta: float) -> void:
	if not online():
		return
	var game := Game.inst
	if game == null or game.player == null:
		return
	_state_t -= delta
	if _state_t <= 0.0:
		_state_t = 1.0 / STATE_RATE
		_send_fast(rpc_player_state, [game.player.pack_state()])
	if is_host():
		_snap_t -= delta
		if _snap_t <= 0.0:
			_snap_t = 1.0 / SNAPSHOT_RATE
			_send_fast(rpc_snapshot, [game.phase, game.time_left, game.wave,
				game.enemies_left(), game.kills, _pack_enemies(game), _pack_entrances(game.house)])


## Częste wiadomości (pozycje, migawki, strzały). W LAN idą kanałem niezawodnym:
## GD-Sync podpisuje zawodny kanał kluczem API, którego w trybie lokalnym nie ma
## (każda wiadomość sypałaby błędem "Key must not be empty").
func _send_fast(fn: Callable, args: Array) -> void:
	if mode == Mode.LAN:
		GDSync.call_func.callv([fn] + args)
	else:
		GDSync.call_func_unreliable.callv([fn] + args)


func _on_client_left(id: int) -> void:
	if id == _host:
		leave_to_menu("Host opuścił grę.")
		return
	if Game.inst != null:
		Game.inst.remove_remote_player(id)


func _on_host_changed(_is_host: bool, new_host_id: int) -> void:
	if new_host_id != _host:
		leave_to_menu("Host opuścił grę.")


func _on_disconnected() -> void:
	leave_to_menu("Utracono połączenie.")


# --- wysyłanie (wołane przez grę) ----------------------------------------------

func send_phase(phase: int, wave: int, time_left: float) -> void:
	if online():
		GDSync.call_func(rpc_phase, phase, wave, time_left)


func send_enemy_died(id: int, killer: int) -> void:
	if online():
		GDSync.call_func(rpc_enemy_died, id, killer)


func send_pickup_spawn(p: Pickup) -> void:
	if online():
		GDSync.call_func(rpc_pickup_spawn, p.pack())


func send_pickup_fly(id: int, target: int) -> void:
	if online():
		GDSync.call_func(rpc_pickup_fly, id, target)


func send_pickup_remove(id: int) -> void:
	if online():
		GDSync.call_func(rpc_pickup_remove, id)


func send_stash(idx: int) -> void:
	if online():
		GDSync.call_func(rpc_stash, idx)


func send_game_over() -> void:
	if online():
		GDSync.call_func(rpc_game_over)


func send_restart() -> void:
	if online():
		GDSync.call_func(rpc_restart)


func send_shot(data: PackedFloat32Array) -> void:
	if online():
		_send_fast(rpc_shot, [data])


# Prośby do hosta idą do wszystkich (obsługuje je tylko host), a odpowiedzi niosą id
# adresata. Powód: w trybie LAN GD-Sync losuje 32-bitowe id klientów, a call_func_on
# obcina adres do 30 bitów – wiadomość do konkretnego gracza zwykle by przepadła.
func request_hit(enemy_id: int, amount: float, dir: Vector2) -> void:
	GDSync.call_func(rpc_req_hit, enemy_id, amount, dir.x, dir.y)


func request_plank(idx: int, hp_value: float) -> void:
	GDSync.call_func(rpc_req_plank, idx, hp_value)


func request_stash(idx: int) -> void:
	GDSync.call_func(rpc_req_stash, idx)


func request_skip() -> void:
	GDSync.call_func(rpc_req_skip)


# --- odbiór: host -> klienci ---------------------------------------------------

func rpc_snapshot(phase: int, time_left: float, wave: int, left: int, kills: int,
		enemies: PackedByteArray, ents: PackedByteArray) -> void:
	var game := Game.inst
	if game == null or is_host():
		return
	game.apply_snapshot(phase, time_left, wave, left, kills)
	_apply_enemies(game, enemies)
	_apply_entrances(game.house, ents)


func rpc_phase(phase: int, wave: int, time_left: float) -> void:
	if Game.inst != null and not is_host():
		Game.inst.enter_phase(phase, wave, time_left)


func rpc_enemy_died(id: int, killer := -1) -> void:
	if Game.inst != null and not is_host():
		Game.inst.remove_puppet(id, true, killer)


func rpc_pickup_spawn(data: Array) -> void:
	if Game.inst != null and not is_host():
		Game.inst.spawn_pickup_from_net(data)


func rpc_pickup_fly(id: int, target: int) -> void:
	var p: Pickup = Game.inst.pickups.get(id) if Game.inst != null else null
	if p != null:
		p.fly_to(target)


func rpc_pickup_remove(id: int) -> void:
	if Game.inst != null:
		Game.inst.remove_pickup(id)


func rpc_stash(idx: int) -> void:
	var game := Game.inst
	if game != null and idx < game.house.stashes.size():
		var s := game.house.stashes[idx]
		s.searched = true
		game.house.stash_changed(s)
		game.puff(game.house.tile_center(s.tile), Color("e3c26b"), 5)


func rpc_game_over() -> void:
	if Game.inst != null:
		Game.inst.game_over()


func rpc_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func rpc_refund_plank(target: int) -> void:
	if target != my_id():
		return
	if Game.inst != null:
		Game.inst.planks += 1


func rpc_full_sync(target: int, phase: int, wave: int, time_left: float, searched: Array, pickups: Array) -> void:
	if target != my_id():
		return
	var game := Game.inst
	if game == null:
		return
	game.enter_phase(phase, wave, time_left, false)
	for idx in searched:
		rpc_stash(idx)
	for data in pickups:
		game.spawn_pickup_from_net(data)


# --- odbiór: wszyscy -----------------------------------------------------------

func rpc_player_state(data: PackedFloat32Array) -> void:
	if Game.inst != null:
		Game.inst.apply_player_state(GDSync.get_sender_id(), data)


func rpc_shot(data: PackedFloat32Array) -> void:
	var game := Game.inst
	if game == null or data.size() < 7:
		return
	var pos := Vector2(data[0], data[1])
	var lvl := int(data[2])
	var speed := data[3]
	var life := data[4]
	var i := 5
	while i + 1 < data.size():
		var d := Vector2(data[i], data[i + 1])
		game.bullets.spawn(pos + d * 8.0, d * speed, 0.0, lvl, 0, life, false)
		i += 2


# --- odbiór: klienci -> host ---------------------------------------------------

func rpc_req_hit(enemy_id: int, amount: float, dx: float, dy: float) -> void:
	var game := Game.inst
	if game == null or not is_host():
		return
	var e: Enemy = game.enemy_by_id.get(enemy_id)
	if e != null and is_instance_valid(e) and e.alive:
		e.hit(amount, Vector2(dx, dy), GDSync.get_sender_id())


func rpc_req_plank(idx: int, hp_value: float) -> void:
	var game := Game.inst
	if game == null or not is_host():
		return
	var sender := GDSync.get_sender_id()
	if idx < 0 or idx >= game.house.entrances.size() or not game.house.entrances[idx].can_add_plank():
		GDSync.call_func(rpc_refund_plank, sender)
		return
	game.apply_plank(game.house.entrances[idx], hp_value)


func rpc_req_stash(idx: int) -> void:
	var game := Game.inst
	if game == null or not is_host() or idx < 0 or idx >= game.house.stashes.size():
		return
	game.open_stash(game.house.stashes[idx], GDSync.get_sender_id())


func rpc_req_skip() -> void:
	if Game.inst != null and is_host():
		Game.inst.skip_phase()


func rpc_req_sync() -> void:
	var game := Game.inst
	if game == null or not is_host():
		return
	var searched: Array = []
	for i in game.house.stashes.size():
		if game.house.stashes[i].searched:
			searched.append(i)
	var pickups: Array = []
	for p: Pickup in game.pickups.values():
		pickups.append(p.pack())
	GDSync.call_func(rpc_full_sync, GDSync.get_sender_id(), game.phase, game.wave, game.time_left,
		searched, pickups)


# --- pakowanie stanu -----------------------------------------------------------
# Wróg: id u16, rodzaj u8 (EnemyTypes.IDS), piętro u8, flagi u8 (atak, kierunek, umiejętność),
# x u16, y u16, hp u16 (zaokrąglone w górę) = 11 bajtów.

func _pack_enemies(game: Game) -> PackedByteArray:
	var list := game.enemies_root.get_children()
	var b := PackedByteArray()
	b.resize(list.size() * 11)
	var o := 0
	for e: Enemy in list:
		if not e.alive:
			continue
		b.encode_u16(o, e.net_id & 0xFFFF)
		b.encode_u8(o + 2, EnemyTypes.IDS.find(e.kind))
		b.encode_u8(o + 3, e.lvl)
		b.encode_u8(o + 4, (1 if e.attacking else 0) | (2 if e.face > 0.0 else 0) | (4 if e.ability else 0))
		b.encode_u16(o + 5, clampi(int(e.position.x), 0, 65535))
		b.encode_u16(o + 7, clampi(int(e.position.y), 0, 65535))
		b.encode_u16(o + 9, clampi(ceili(e.hp), 0, 65535))
		o += 11
	b.resize(o)
	return b


func _apply_enemies(game: Game, b: PackedByteArray) -> void:
	var seen := {}
	var o := 0
	while o + 11 <= b.size():
		var id := b.decode_u16(o)
		seen[id] = true
		var flags := b.decode_u8(o + 4)
		game.update_puppet(id, EnemyTypes.IDS[b.decode_u8(o + 2)], b.decode_u8(o + 3),
			Vector2(b.decode_u16(o + 5), b.decode_u16(o + 7)), float(b.decode_u16(o + 9)),
			flags & 1 != 0, 1.0 if flags & 2 != 0 else -1.0, flags & 4 != 0)
		o += 11
	for id in game.enemy_by_id.keys():
		if not seen.has(id):
			game.remove_puppet(id, false)


# Wejście: baza*10 u16, liczba desek u8, 4 x deska*10 u16 = 11 bajtów.

func _pack_entrances(house: House) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(house.entrances.size() * 11)
	for i in house.entrances.size():
		var e := house.entrances[i]
		var o := i * 11
		b.encode_u16(o, int(e.base_left * 10.0))
		b.encode_u8(o + 2, e.plank_hp.size())
		for k in 4:
			b.encode_u16(o + 3 + k * 2, int(e.plank_hp[k] * 10.0) if k < e.plank_hp.size() else 0)
	return b


func _apply_entrances(house: House, b: PackedByteArray) -> void:
	for i in mini(house.entrances.size(), b.size() / 11):
		var e := house.entrances[i]
		var o := i * 11
		var planks: Array[float] = []
		for k in b.decode_u8(o + 2):
			planks.append(b.decode_u16(o + 3 + k * 2) / 10.0)
		house.set_entrance_state(e, b.decode_u16(o) / 10.0, planks)


# --- wygląd postaci i cięcia bronią białą ------------------------------------------

## Mój wygląd i nick dla innych. Wysyłany po wczytaniu gry i w odpowiedzi na cudzy wygląd
## (kto wczyta się później, i tak dostanie wygląd wszystkich).
func send_look(look: Dictionary) -> void:
	if online():
		GDSync.call_func(rpc_look, look)


func rpc_look(look: Dictionary) -> void:
	if Game.inst != null:
		Game.inst.apply_look(GDSync.get_sender_id(), look)


## Cięcie: x, y, piętro, kąt, łuk, zasięg, numer broni (Weapons.IDS).
func send_swing(data: PackedFloat32Array) -> void:
	if online():
		_send_fast(rpc_swing, [data])


func rpc_swing(data: PackedFloat32Array) -> void:
	if Game.inst != null and data.size() >= 7:
		Game.inst.remote_swing(GDSync.get_sender_id(), data)
