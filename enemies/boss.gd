class_name Boss
extends Enemy
## Boss (co EnemyTypes.BOSS_EVERY fal). Chodzi i oblega dom jak zwykły wróg, ale:
## - Niszczyciel ("brute"): po krótkim zamachu szarżuje w stronę gracza, którego widzi;
## - Matka roju ("brood"): co kilka sekund wypuszcza lekkich wrogów.
## Pasek HP bossa rysuje HUD; łupy po bossie: dużo złomu, bonus, apteczka, deski.

const CHARGE_COOLDOWN := 6.0
const CHARGE_WINDUP := 0.6
const CHARGE_TIME := 0.7
const CHARGE_SPEED_MULT := 4.0
const CHARGE_MIN_DIST := 80.0
const CHARGE_MAX_DIST := 360.0

const BROOD_COOLDOWN := 5.0
const BROOD_TELEGRAPH := 0.7
const BROOD_PER_CAST := 2
const BROOD_MAX_TOTAL := 30

var _ability_cd := 3.0
var _windup_t := 0.0
var _charge_t := 0.0
var _charge_dir := Vector2.ZERO
var _spawned := 0


func is_boss() -> bool:
	return true


func _ability(delta: float, game: Game, player: Player, house: House) -> bool:
	match kind:
		"brute":
			return _brute(delta, game, player, house)
		"brood":
			_brood(delta, game, house)
	return false


# --- Niszczyciel: szarża ------------------------------------------------------------

func _brute(delta: float, game: Game, player: Player, house: House) -> bool:
	if _windup_t > 0.0:
		ability = true
		_windup_t -= delta
		if _windup_t <= 0.0:
			_charge_t = CHARGE_TIME
		return true
	if _charge_t > 0.0:
		ability = true
		_charge_t -= delta
		if not _try_move(position + _charge_dir * speed * CHARGE_SPEED_MULT * delta, house):
			_charge_t = 0.0
			game.puff(position + _charge_dir * radius, Color("d8d0c0"), 10)
		return true
	_ability_cd -= delta
	if _ability_cd > 0.0 or _goal != Goal.PLAYER or player.lvl != lvl:
		return false
	var d := position.distance_to(player.global_position)
	if d < CHARGE_MIN_DIST or d > CHARGE_MAX_DIST or not house.has_los(lvl, position, player.global_position):
		return false
	_ability_cd = CHARGE_COOLDOWN
	_windup_t = CHARGE_WINDUP
	_charge_dir = (player.global_position - position).normalized()
	face = signf(_charge_dir.x) if absf(_charge_dir.x) > 0.05 else face
	return true


# --- Matka roju: wypuszcza lekkich wrogów ---------------------------------------------

func _brood(delta: float, game: Game, house: House) -> void:
	_ability_cd -= delta
	ability = _ability_cd < BROOD_TELEGRAPH
	if _ability_cd > 0.0:
		return
	_ability_cd = BROOD_COOLDOWN
	if _spawned >= BROOD_MAX_TOTAL or game.enemies_root.get_child_count() >= Game.MAX_ALIVE:
		return
	for i in BROOD_PER_CAST:
		var p := position + Vector2.from_angle(randf() * TAU) * (radius + 14.0)
		if house.enemy_can_stand(lvl, p):
			game.spawn_enemy("light", p, lvl)
			_spawned += 1
	game.puff(position + Vector2(0, -radius), color.lightened(0.4), 12)


# --- wygląd ---------------------------------------------------------------------------

func _draw() -> void:
	var r := roundf(radius)
	var top := roundf(-r * 2.4) + roundf(sin(_anim * 10.0) * 1.5)
	if ability:
		# ostrzeżenie: pulsujący pierścień pod bossem
		var pulse := 0.5 + 0.5 * sin(_anim * 24.0)
		var ring := r + 8.0
		var bt := Sprites.tex(Sprites.ENEMY.get(kind, ""))
		if bt:
			ring = maxf(ring, bt.get_size().x * 0.45)
		draw_arc(Vector2(0, 2), ring, 0.0, TAU, 32, Color(1.0, 0.3, 0.25, 0.5 + 0.4 * pulse), 3.0)
	super._draw()
	var outline := HumanoidArt.OUTLINE
	var has_sprite := Sprites.tex(Sprites.ENEMY.get(kind, "")) != null
	if has_sprite:
		top = sprite_top() + 10.0
	match "" if has_sprite else kind:
		"brute":
			# wielkie rogi i kolce na barkach
			for sx in [-1.0, 1.0]:
				var hx: float = sx * (r - 4.0)
				draw_rect(Rect2(hx - 4.0, top - 13.0, 8, 14), outline)
				draw_rect(Rect2(hx - 3.0, top - 12.0, 6, 12), Color("e8dcc0"))
				draw_rect(Rect2(hx - 3.0 + sx * 3.0, top - 17.0, 6, 6), outline)
				draw_rect(Rect2(hx - 2.0 + sx * 3.0, top - 16.0, 4, 4), Color("e8dcc0"))
				draw_rect(Rect2(sx * (r + 1.0) - 4.0, top + r * 0.9, 8, 6), outline)
				draw_rect(Rect2(sx * (r + 1.0) - 3.0, top + r * 0.9 + 1.0, 6, 4), Color("b8b0a0"))
		"brood":
			# worki z jajami na grzbiecie i korona kolców
			for i in 3:
				var ex := -r * 0.6 + i * r * 0.6
				var ey := top + r * 1.3 + (i % 2) * 6.0
				draw_rect(Rect2(ex - 5.0, ey - 5.0, 10, 10), outline)
				draw_rect(Rect2(ex - 4.0, ey - 4.0, 8, 8), Color("c9a0e8"))
				draw_rect(Rect2(ex - 2.0, ey - 3.0, 3, 3), Color("f0e0ff"))
			for i in 5:
				var sx := -r + 4.0 + i * (r * 2.0 - 8.0) / 4.0
				draw_rect(Rect2(sx - 2.0, top - 8.0, 5, 9), outline)
				draw_rect(Rect2(sx - 1.0, top - 7.0, 3, 7), Color("e8dcc0"))
	var font := ThemeDB.fallback_font
	var title := EnemyTypes.display_name(kind)
	draw_string_outline(font, Vector2(-60, top - 22.0), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, 4, outline)
	draw_string(font, Vector2(-60, top - 22.0), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color("ff9a8a"))
