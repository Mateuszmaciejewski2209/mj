class_name Player
extends CharacterBody2D
## Gracz: ruch WASD, celowanie myszą (tam świeci latarka), atak bronią w ręku: LPM albo spacja,
## przytrzymanie = seria; broń 1–3 albo kółko. Interakcje pod E (barykady, schowki, schody, sklep),
## apteczka pod Q. Każdy zaczyna z pistoletem, resztę broni kupuje u sklepikarza.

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
## Bronie: [{id, level, cd}] – wszystkie atakują same (statystyki w Weapons).
var weapons: Array[Dictionary] = []
## Bonusy ze sklepu i znalezisk, wspólne dla wszystkich broni.
var damage_mult := 1.0
var rate_mult := 1.0
var range_mult := 1.0
var pierce_bonus := 0
var count_bonus := 0
## Wygląd i nick (z Profile; w coopie przychodzą od innych graczy).
var look: Dictionary = {}
var nick := ""
var barricade_mult := 1.0
var work_speed := 1.0
var magnet := 60.0
## Latarka: szerokość stożka (rad), zasięg (px) i krąg światła wokół gracza (px).
var light_angle := deg_to_rad(45.0)
var light_range := 256.0
var light_aura := 44.0
var light_dir := Vector2.DOWN

var facing := Vector2.DOWN
var aim_dir := Vector2.DOWN
var interact: Dictionary = {}
var hold_progress := 0.0
var dead := false

## Indeks broni w ręku (weapons).
var active := 0
var _attack_buf := 0.0
var _no_ammo_t := 0.0
var _attack_block := false
var _iframes := 0.0
var _muzzle := 0.0
var _hold_obj: Variant = null
var _hold_time := 0.0
var _walk_t := 0.0
## Animacja sprite'a bohatera (jak u wrogów): faza kroku z przebytej drogi, jak bardzo idzie, czas.
var _step := 0.0
var _walk := 0.0
var _anim := 0.0
var _prev_pos := Vector2.INF
var _hero_sprite := false
var _shake := 0.0
var _camera: Camera2D
var _net_pos := Vector2.ZERO
var _net_moving := false
var _net_light_dir := Vector2.DOWN
## Broń w ręku (pierwsza z listy); u innych graczy przychodzi przez sieć.
var _held := "pistol"
var _swing_t := 0.0
var _swing_dir := Vector2.RIGHT
var _swing_arc := 0.0
var _swing_reach := 0.0
var _swing_weapon := ""

const SWING_TIME := 0.18


func _ready() -> void:
	# nad ciemnością nocy (Night, z 45): postać zawsze dobrze widać, też przy ścianie,
	# gdzie światło latarki nie sięga głowy; ślady cięć (47) i napisy (50) są wyżej
	z_index = 46
	if look.is_empty():
		palette = PALETTE.duplicate()
		palette["shirt"] = SLOT_SHIRTS[slot % SLOT_SHIRTS.size()]
		palette["hair"] = SLOT_HAIR[slot % SLOT_HAIR.size()]
	else:
		set_look(look)
	if weapons.is_empty():
		add_weapon("pistol")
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
	_animate(delta)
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
	if not busy:
		var to_mouse := get_global_mouse_position() - global_position
		if to_mouse.length() > 4.0:
			light_dir = to_mouse.normalized()
	_update_weapons(delta, busy)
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
		1.0 if dead else 0.0, magnet, _muzzle, light_dir.x, light_dir.y, light_angle, light_range, light_aura,
		Weapons.IDS.find(_held_weapon())])


func apply_state(d: PackedFloat32Array) -> void:
	if d.size() < 19:
		return
	var wi := int(d[18])
	if wi >= 0 and wi < Weapons.IDS.size():
		_held = Weapons.IDS[wi]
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
	var ld := Vector2(d[13], d[14])
	if ld.length() > 0.5:
		_net_light_dir = ld.normalized()
	light_angle = d[15]
	light_range = d[16]
	light_aura = d[17]


func _remote_process(delta: float) -> void:
	position = position.lerp(_net_pos, 1.0 - exp(-14.0 * delta))
	light_dir = light_dir.slerp(_net_light_dir, 1.0 - exp(-14.0 * delta))
	velocity = facing * speed if _net_moving else Vector2.ZERO
	if _net_moving:
		_walk_t += delta
	_iframes = maxf(0.0, _iframes - delta)
	_muzzle = maxf(0.0, _muzzle - delta)
	_swing_t = maxf(0.0, _swing_t - delta)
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


# --- bronie --------------------------------------------------------------------

func has_weapon(id: String) -> bool:
	for w in weapons:
		if w["id"] == id:
			return true
	return false


## Nowa broń (od razu w ręku) albo poziom wyżej, jeśli już ją mamy.
func add_weapon(id: String) -> void:
	for w in weapons:
		if w["id"] == id:
			w["level"] = mini(w["level"] + 1, Weapons.MAX_LEVEL)
			return
	if weapons.size() < Weapons.MAX_SLOTS:
		weapons.append({"id": id, "level": 1, "cd": 0.0})
		active = weapons.size() - 1


func _held_weapon() -> String:
	if _swing_t > 0.0 and _swing_weapon != "":
		return _swing_weapon
	if not is_local:
		return _held
	return weapons[active]["id"] if active < weapons.size() else _held


## Wybór broni: klawisze 1–3 albo kółko myszy.
func select_weapon(i: int) -> void:
	if i >= 0 and i < weapons.size():
		active = i


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or dead or weapons.size() < 2:
		return
	var game := Game.inst
	if game.hud.is_shop_open() or game.hud.menu_open:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_weapon(posmod(active - 1, weapons.size()))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_weapon(posmod(active + 1, weapons.size()))


## Atak ręczny: celujesz myszą (tam też świeci latarka), atakujesz spacją albo lewym
## przyciskiem myszy; przytrzymanie = atak ciągły w tempie broni. Amunicja jest ograniczona,
## więc to gracz decyduje, kiedy strzelać.
func _update_weapons(delta: float, busy: bool) -> void:
	_swing_t = maxf(0.0, _swing_t - delta)
	_attack_buf = maxf(0.0, _attack_buf - delta)
	_no_ammo_t = maxf(0.0, _no_ammo_t - delta)
	for w in weapons:
		w["cd"] = maxf(0.0, w["cd"] - delta)
	aim_dir = light_dir
	if busy or weapons.is_empty():
		# klik, który zamknął sklep czy menu, nie strzela – trzeba puścić i nacisnąć znowu
		_attack_block = true
		_attack_buf = 0.0
		return
	if _attack_block:
		if Input.is_action_pressed("attack"):
			return
		_attack_block = false
	for i in Weapons.MAX_SLOTS:
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
			select_weapon(i)
	if Input.is_action_just_pressed("attack"):
		_attack_buf = 0.2
	if not (Input.is_action_pressed("attack") or _attack_buf > 0.0):
		return
	var w: Dictionary = weapons[active]
	if w["cd"] > 0.0:
		return
	var s := Weapons.stats(w["id"], w["level"])
	var attacked := _swing(w["id"], s) if s["type"] == "melee" else _fire(w["id"], s)
	if attacked:
		w["cd"] = s["interval"] * rate_mult
		_attack_buf = 0.0


func _fire(id: String, s: Dictionary) -> bool:
	var game := Game.inst
	if game.ammo <= 0:
		if _no_ammo_t <= 0.0:
			_no_ammo_t = 1.2
			game.popup_text(global_position + Vector2(0, -40), "Brak naboi!", Color("ff8a6a"))
		return false
	game.use_ammo(1)
	_muzzle = 0.06
	var reach: float = s["range"] * range_mult
	var speed_px: float = s["speed"]
	var life := reach / speed_px
	var count: int = s["count"] + count_bonus
	var spread: float = maxf(s["spread"], 0.12) if count > 1 else 0.0
	var dir := aim_dir
	var shot := PackedFloat32Array([global_position.x, global_position.y, lvl, speed_px, life])
	for i in count:
		var d := dir.rotated((i - (count - 1) * 0.5) * spread)
		game.bullets.spawn(global_position + d * 8.0, d * speed_px, s["dmg"] * damage_mult, lvl,
			s["pierce"] + pierce_bonus, life, true, global_position, id)
		shot.append(d.x)
		shot.append(d.y)
	game.net.send_shot(shot)
	return true


## Broń biała: cięcie w stronę kursora; trafia wszystkich w łuku i zasięgu ręki
## (topór: dookoła). Działa też w ciemności i nie zużywa amunicji.
func _swing(id: String, s: Dictionary) -> bool:
	var game := Game.inst
	var house := game.house
	var reach: float = s["reach"]
	var dir := aim_dir
	var arc := deg_to_rad(s["arc"])
	for e: Enemy in game.enemies_root.get_children():
		if not e.alive or not (e.outside or e.lvl == lvl):
			continue
		var to := e.position - global_position
		var d := to.length()
		if d - e.radius > reach:
			continue
		if arc < TAU - 0.01 and d > 1.0 and absf(angle_difference(dir.angle(), to.angle())) > arc * 0.5 + atan2(e.radius, d):
			continue
		if not house.has_los(lvl, global_position, e.position):
			continue
		var push: Vector2 = (to / d if d > 1.0 else dir) * (float(s["knock"]) / 4.0)
		e.hit(s["dmg"] * damage_mult, push, -1, id)
	_swing_t = SWING_TIME
	_swing_dir = dir
	_swing_arc = arc
	_swing_reach = reach
	_swing_weapon = id
	game.slash(global_position, lvl, dir.angle(), arc, reach, id, true)
	return true


## Cudze cięcie z coopa (tylko wygląd).
func show_swing(id: String, angle: float, arc: float, reach: float) -> void:
	_swing_t = SWING_TIME
	_swing_dir = Vector2.from_angle(angle)
	_swing_arc = arc
	_swing_reach = reach
	_swing_weapon = id


## Czy punkt (z promieniem r) jest w stożku latarki (bez sprawdzania ścian).
func in_flashlight(p: Vector2, r := 0.0) -> bool:
	var to := p - global_position
	var d := to.length()
	if d > light_range + r:
		return false
	if d < 1.0:
		return true
	var half := light_angle * 0.5 + atan2(r, d)
	return absf(angle_difference(light_dir.angle(), to.angle())) <= half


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
	Game.inst.house.set_view_floor(n)
	Game.inst.popup_text(global_position + Vector2(0, -36), Game.inst.house.floor_names[n], Color("d6f1ff"))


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

## Wygląd z kreatora (Profile) – kolory, typy ubrań i fryzury, nick.
func set_look(new_look: Dictionary) -> void:
	look = new_look
	palette = Profile.palette(look)
	nick = str(look.get("name", ""))
	queue_redraw()


## Chód z faktycznego ruchu (także u innych graczy, których pozycja przychodzi z sieci).
func _animate(delta: float) -> void:
	_anim += delta
	var moved := 0.0
	if _prev_pos != Vector2.INF:
		moved = minf(position.distance_to(_prev_pos), 8.0)
	_prev_pos = position
	var going := clampf(moved / maxf(delta, 0.001) / 30.0, 0.0, 1.0)
	_walk = lerpf(_walk, going, 1.0 - exp(-14.0 * delta))
	_step += moved / 9.0


func _draw() -> void:
	var flash := _iframes > 0.4 and int(_iframes * 30.0) % 2 == 0
	# idzie w górę – widać plecy; broń po stronie celowania (sprite odbity przy celowaniu w lewo)
	var back := facing.y < -0.5
	var hero := Sprites.hero(back)
	_hero_sprite = not hero.is_empty()
	if hero.is_empty():
		var phase := 0
		if velocity.length() > 1.0:
			phase = 1 if int(_walk_t * 8.0) % 2 == 0 else -1
		HumanoidArt.draw(self, palette, facing, phase, flash)
		_draw_weapon(HumanoidArt.hand(aim_dir), palette["skin"])
	else:
		var t: Texture2D = hero["tex"]
		var flip := aim_dir.x < 0.0
		var pose := Sprites.walk_pose(t.get_size().y, _step, _walk, _anim)
		var hand := Sprites.hero_hand(hero, flip, pose["body"])
		Sprites.draw_shadow(self, Vector2(0, Sprites.HERO_FEET - 1.0), 8.0)
		# tyłem: broń przed postacią, więc zasłaniają ją plecy
		if back:
			_draw_weapon(hand, hero["skin"])
		Sprites.draw_walker(self, t, Vector2(0, Sprites.HERO_FEET), Vector2(-1.0 if flip else 1.0, 1.0),
			pose["body"], pose["legs"], Sprites.FLASH if flash else Color.WHITE)
		if not back:
			_draw_weapon(hand, hero["skin"])
	if Net.online():
		var tag := nick if nick != "" else "G%d" % (slot + 1)
		var font := ThemeDB.fallback_font
		draw_string_outline(font, Vector2(-50, -50), tag, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, 4, HumanoidArt.OUTLINE)
		draw_string(font, Vector2(-50, -50), tag, HORIZONTAL_ALIGNMENT_CENTER, 100, 12, palette["shirt"].lightened(0.35))
	if hold_progress > 0.0:
		draw_rect(Rect2(-18, -48, 36, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-16, -46, 32.0 * hold_progress, 2), Color("ffd45a"))


## Broń w dłoni (hand – lokalnie), skin – kolor pięści zaciśniętej na rękojeści.
func _draw_weapon(hand: Vector2, skin: Color) -> void:
	var id := _held_weapon()
	if Weapons.is_melee(id):
		var dir := aim_dir
		if _swing_t > 0.0:
			# ostrze przechodzi przez cały łuk cięcia
			var t := 1.0 - _swing_t / SWING_TIME
			dir = Vector2.from_angle(_swing_dir.angle() - _swing_arc * 0.5 + _swing_arc * t)
		else:
			dir = Vector2.from_angle(aim_dir.angle() - 0.9)
		# ostrze wskazuje dir, rękojeść w dłoni (kierunek ostrza na obrazku zna Sprites.WEAPON)
		if Sprites.draw_weapon(self, id, hand, dir) == Vector2.INF:
			HumanoidArt.draw_melee(self, id, hand, dir)
		_fist(hand, skin)
		return
	var length := 14.0
	var body := Color("55555f")
	var width := 3.0
	match id:
		"shotgun":
			length = 18.0
			body = Color("6b4a2f")
			width = 4.0
		"rifle":
			length = 22.0
			body = Color("3d4a3a")
	# lufa w stronę celownika, chwyt w dłoni; przy celowaniu w lewo odbita, żeby nie była do góry nogami
	var tip := Sprites.draw_weapon(self, id, hand, aim_dir, aim_dir.x < 0.0)
	if tip != Vector2.INF:
		_fist(hand, skin)
	else:
		tip = hand + aim_dir * length
		draw_line(hand, hand + aim_dir * (length + 1.0), HumanoidArt.OUTLINE, width + 2.0)
		draw_line(hand, tip, body, width)
		_fist(hand, skin)
		if id == "shotgun":
			draw_line(hand + aim_dir * 8.0, tip, Color("55555f"), 2.0)
	if _muzzle > 0.0:
		var flash_at := (tip + aim_dir * 3.0).round()
		draw_rect(Rect2(flash_at - Vector2(3, 3), Vector2(6, 6)), Color("fff1a8"))
		draw_rect(Rect2(flash_at - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)


## Dłoń na rękojeści: przy sprite'cie bohatera tylko palce (bez grubego obrysu starego rysunku).
func _fist(hand: Vector2, skin: Color) -> void:
	if _hero_sprite:
		Sprites.draw_grip(self, hand, skin)
	else:
		HumanoidArt.draw_fist(self, hand, skin)
