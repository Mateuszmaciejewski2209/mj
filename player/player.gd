class_name Player
extends CharacterBody2D
## Gracz: ruch WASD, automatyczne strzelanie do najbliższego widocznego wroga,
## interakcje pod E (barykady, schowki, schody, sklep), apteczka pod Q.

const RADIUS := 10.0
const PALETTE := {
	"skin": Color("f2c59b"), "shirt": Color("3f6fb5"), "pants": Color("2b2f45"),
	"hair": Color("5a3522"), "shoes": Color("3a2a22"),
}
## Kolory koszulek i włosów kolejnych graczy w coopie.
const SLOT_SHIRTS := [Color("3f6fb5"), Color("b5443f"), Color("4f9a45"), Color("c9a227")]
const SLOT_HAIR := [Color("5a3522"), Color("2a2a30"), Color("c98a3a"), Color("7a3a1a")]

## Coop: id klienta GD-Sync, numer gracza (0 = host) i czy to nasza postać.
var net_id := 0
var slot := 0
var is_local := true
var palette: Dictionary = PALETTE

var lvl := 0
var max_hp := 100.0
var hp := 100.0
var speed := 160.0
var damage := 10.0
var fire_interval := 0.5
var shoot_range := 340.0
var bullet_speed := 600.0
var pierce := 0
var projectiles := 1
var barricade_mult := 1.0
var work_speed := 1.0
var magnet := 60.0

var facing := Vector2.DOWN
var aim_dir := Vector2.DOWN
var interact: Dictionary = {}
var hold_progress := 0.0
var dead := false

var _target: Enemy = null
var _retarget_cd := 0.0
var _fire_cd := 0.0
var _iframes := 0.0
var _muzzle := 0.0
var _hold_obj: Variant = null
var _hold_time := 0.0
var _walk_t := 0.0
var _shake := 0.0
var _camera: Camera2D
var _net_pos := Vector2.ZERO
var _net_moving := false


func _ready() -> void:
	palette = PALETTE.duplicate()
	palette["shirt"] = SLOT_SHIRTS[slot % SLOT_SHIRTS.size()]
	palette["hair"] = SLOT_HAIR[slot % SLOT_HAIR.size()]
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	_net_pos = position
	if not is_local:
		collision_mask = 0
		return
	collision_mask = 1 << lvl
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	var house := Game.inst.house
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(house.map_size_px().x)
	_camera.limit_bottom = int(house.map_size_px().y)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 10.0
	add_child(_camera)
	_camera.make_current()


func _physics_process(delta: float) -> void:
	if not is_local:
		_remote_process(delta)
		return
	if dead:
		return
	var game := Game.inst
	var busy := game.hud.is_shop_open() or game.hud.menu_open
	var dir := Vector2.ZERO if busy else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * speed
	if dir != Vector2.ZERO:
		facing = dir
		_walk_t += delta
	move_and_slide()
	_iframes = maxf(0.0, _iframes - delta)
	_muzzle = maxf(0.0, _muzzle - delta)
	_check_enemy_contact()
	_update_shooting(delta)
	if busy:
		interact = {}
		_reset_hold()
	else:
		_update_interaction(delta)
		if Input.is_action_just_pressed("use_medkit"):
			_use_medkit()
	_update_shake(delta)
	queue_redraw()


## Obrażenia od dotyku wroga liczy właściciel postaci (u siebie, bez opóźnienia sieci).
func _check_enemy_contact() -> void:
	if _iframes > 0.0:
		return
	for e: Enemy in Game.inst.enemies_root.get_children():
		if e.alive and e.lvl == lvl and global_position.distance_to(e.position) < e.radius + RADIUS + 3.0:
			take_damage(e.dmg)
			return


# --- coop: stan postaci ----------------------------------------------------------

func pack_state() -> PackedFloat32Array:
	return PackedFloat32Array([global_position.x, global_position.y, lvl, aim_dir.x, aim_dir.y,
		facing.x, facing.y, 1.0 if velocity.length() > 1.0 else 0.0, hp, max_hp,
		1.0 if dead else 0.0, magnet, _muzzle])


func apply_state(d: PackedFloat32Array) -> void:
	if d.size() < 13:
		return
	var pos := Vector2(d[0], d[1])
	var new_lvl := int(d[2])
	if new_lvl != lvl or position.distance_to(pos) > 128.0:
		position = pos
	lvl = new_lvl
	_net_pos = pos
	aim_dir = Vector2(d[3], d[4])
	facing = Vector2(d[5], d[6])
	_net_moving = d[7] > 0.5
	if d[8] < hp:
		_iframes = 0.6
	hp = d[8]
	max_hp = d[9]
	dead = d[10] > 0.5
	magnet = d[11]
	if d[12] > 0.0:
		_muzzle = d[12]


func _remote_process(delta: float) -> void:
	position = position.lerp(_net_pos, 1.0 - exp(-14.0 * delta))
	velocity = facing * speed if _net_moving else Vector2.ZERO
	if _net_moving:
		_walk_t += delta
	_iframes = maxf(0.0, _iframes - delta)
	_muzzle = maxf(0.0, _muzzle - delta)
	var house := Game.inst.house
	visible = lvl == house.view_floor or (lvl == 0 and house.is_outside(position))
	modulate.a = 0.4 if dead else 1.0
	queue_redraw()


func revive(amount: float) -> void:
	dead = false
	hp = minf(max_hp, amount)
	_iframes = 1.5
	modulate.a = 1.0
	Game.inst.popup_text(global_position + Vector2(0, -36), "Wracasz do gry!", Color("7dff8a"))


# --- strzelanie ----------------------------------------------------------------

func _update_shooting(delta: float) -> void:
	_fire_cd -= delta
	_retarget_cd -= delta
	if not is_instance_valid(_target):
		_target = null
	if _retarget_cd <= 0.0 or not _is_valid_target(_target):
		_retarget_cd = 0.15
		_target = _find_target()
	if _target == null:
		return
	aim_dir = (_target.position - global_position).normalized()
	var game := Game.inst
	if _fire_cd > 0.0 or game.ammo <= 0:
		return
	_fire_cd = fire_interval
	game.use_ammo(1)
	_muzzle = 0.06
	var life := shoot_range / bullet_speed * 1.15
	var shot := PackedFloat32Array([global_position.x, global_position.y, lvl, bullet_speed, life])
	for i in projectiles:
		var d := aim_dir.rotated((i - (projectiles - 1) * 0.5) * 0.16)
		game.bullets.spawn(global_position + d * 8.0, d * bullet_speed, damage, lvl, pierce, life)
		shot.append(d.x)
		shot.append(d.y)
	game.net.send_shot(shot)


func _is_valid_target(e: Enemy) -> bool:
	if e == null or not e.alive:
		return false
	if not (e.outside or e.lvl == lvl):
		return false
	return global_position.distance_to(e.position) <= shoot_range * 1.05


func _find_target() -> Enemy:
	var candidates: Array = []
	var r2 := shoot_range * shoot_range
	for e: Enemy in Game.inst.enemies_root.get_children():
		if not e.alive or not (e.outside or e.lvl == lvl):
			continue
		var d2 := global_position.distance_squared_to(e.position)
		if d2 <= r2:
			candidates.append([d2, e])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	var house := Game.inst.house
	for i in mini(candidates.size(), 8):
		var e: Enemy = candidates[i][1]
		if house.has_los(lvl, global_position, e.position):
			return e
	return null


# --- interakcje ----------------------------------------------------------------

func _update_interaction(delta: float) -> void:
	interact = _find_interaction()
	if interact.is_empty() or not interact.get("ok", false):
		_reset_hold()
		return
	var hold: float = interact.get("hold", 0.0)
	if hold <= 0.0:
		hold_progress = 0.0
		if Input.is_action_just_pressed("interact"):
			_do_interaction(interact)
		return
	if not Input.is_action_pressed("interact"):
		_reset_hold()
		return
	if not is_same(_hold_obj, interact.get("obj")):
		_hold_obj = interact.get("obj")
		_hold_time = 0.0
	_hold_time += delta
	hold_progress = clampf(_hold_time / hold, 0.0, 1.0)
	if _hold_time >= hold:
		_hold_time = 0.0
		_do_interaction(interact)


func _reset_hold() -> void:
	_hold_obj = null
	_hold_time = 0.0
	hold_progress = 0.0


func _find_interaction() -> Dictionary:
	var game := Game.inst
	var house := game.house
	var my_tile := house.world_to_tile(global_position)
	if house.tile(lvl, my_tile) == House.T.STAIRS:
		var up := lvl + 1 < house.floor_count and house.tile(lvl + 1, my_tile) == House.T.STAIRS
		var target := lvl + 1 if up else lvl - 1
		var text := "Wejdź na piętro" if up else "Zejdź na parter"
		return {"kind": "stairs", "obj": "stairs", "target": target, "text": text, "hold": 0.0, "ok": true}

	var best := {}
	var best_d := INF
	if lvl == 0:
		if game.phase == Game.Phase.BREAK and game.shopkeeper.present:
			var d := global_position.distance_to(game.shopkeeper.position)
			if d < 48.0:
				best = {"kind": "shop", "obj": game.shopkeeper, "text": "Handluj ze sklepikarzem", "hold": 0.0, "ok": true}
				best_d = d
		for e in house.entrances:
			var d := global_position.distance_to(house.tile_center(e.tile))
			if d < 44.0 and d < best_d:
				best_d = d
				best = _entrance_action(e)
	for s in house.stashes:
		if s.lvl != lvl or s.searched:
			continue
		var d := global_position.distance_to(house.tile_center(s.tile))
		if d < 42.0 and d < best_d:
			best_d = d
			best = {"kind": "stash", "obj": s, "text": "Przeszukaj szafkę", "hold": 0.7 / work_speed, "ok": true}
	return best


func _entrance_action(e: Entrance) -> Dictionary:
	var what := "drzwi" if e.is_door() else "okno"
	var info := {"kind": "entrance", "obj": e, "hold": 0.6 / work_speed, "ok": false}
	if not e.can_add_plank():
		info["text"] = "Barykada pełna (%s)" % what
	elif Game.inst.planks <= 0:
		info["text"] = "Brak desek – poszukaj w szafkach"
	elif Game.inst.enemy_on_tile(e.tile, 0):
		info["text"] = "Wróg w przejściu!"
	else:
		info["text"] = "Zabarykaduj %s (deska %d/%d)" % [what, e.planks() + 1, e.max_planks()]
		info["ok"] = true
	return info


func _do_interaction(info: Dictionary) -> void:
	var game := Game.inst
	match info["kind"]:
		"stairs":
			change_floor(info["target"])
		"entrance":
			game.place_plank(info["obj"])
		"stash":
			game.request_open_stash(info["obj"])
		"shop":
			game.hud.open_shop()


func change_floor(n: int) -> void:
	lvl = n
	collision_mask = 1 << n
	_target = null
	Game.inst.house.set_view_floor(n)
	Game.inst.popup_text(global_position + Vector2(0, -36), HouseLayout.FLOOR_NAMES[n], Color("d6f1ff"))


# --- zdrowie -----------------------------------------------------------------

func _use_medkit() -> void:
	var game := Game.inst
	if game.medkits <= 0 or hp >= max_hp:
		return
	game.medkits -= 1
	heal(40.0)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	Game.inst.popup_text(global_position + Vector2(0, -36), "+%d HP" % int(amount), Color("7dff8a"))


func take_damage(amount: float) -> void:
	if dead or _iframes > 0.0:
		return
	hp -= amount
	_iframes = 0.6
	_shake = 0.2
	Game.inst.popup_text(global_position + Vector2(0, -36), "-%d" % int(amount), Color("ff5a5a"))
	if hp <= 0.0:
		hp = 0.0
		dead = true
		modulate.a = 0.4
		_reset_hold()
		interact = {}
		queue_redraw()


func _update_shake(delta: float) -> void:
	if _shake > 0.0:
		_shake -= delta
		_camera.offset = Vector2(randf_range(-4, 4), randf_range(-4, 4))
	else:
		_camera.offset = Vector2.ZERO


# --- rysowanie (placeholder pixel art) ----------------------------------------

func _draw() -> void:
	var flash := _iframes > 0.4 and int(_iframes * 30.0) % 2 == 0
	var phase := 0
	if velocity.length() > 1.0:
		phase = 1 if int(_walk_t * 8.0) % 2 == 0 else -1
	HumanoidArt.draw(self, palette, facing, phase, flash)
	if Net.online():
		var tag := "G%d" % (slot + 1)
		var font := ThemeDB.fallback_font
		draw_string_outline(font, Vector2(-20, -50), tag, HORIZONTAL_ALIGNMENT_CENTER, 40, 12, 4, HumanoidArt.OUTLINE)
		draw_string(font, Vector2(-20, -50), tag, HORIZONTAL_ALIGNMENT_CENTER, 40, 12, palette["shirt"].lightened(0.35))

	var gun := Vector2(0, -11)
	draw_line(gun, gun + aim_dir * 15.0, HumanoidArt.OUTLINE, 5.0)
	draw_line(gun, gun + aim_dir * 14.0, Color("55555f"), 3.0)
	if _muzzle > 0.0:
		draw_rect(Rect2(gun + aim_dir * 17.0 - Vector2(3, 3), Vector2(6, 6)), Color("fff1a8"))

	if hold_progress > 0.0:
		draw_rect(Rect2(-18, -48, 36, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-16, -46, 32.0 * hold_progress, 2), Color("ffd45a"))
