class_name Night
extends Node2D
## Pora dnia. W przygotowaniu i przerwie jest dzień (widać wszystko), pod koniec zapada zmrok,
## w czasie fali jest noc. W nocy widać tylko stożek latarki (w stronę kursora) i mały krąg
## wokół gracza. Ściany i zamknięte drzwi zatrzymują światło, okna je przepuszczają.
## Widać też światła innych graczy, a z ciemności błyskają oczy wrogów.
##
## Jak to działa: każde światło to wachlarz promieni do pierwszej ściany. Wachlarze rysujemy
## do maski w SubViewport (w połowie rozdzielczości, żeby światło miało grube piksele),
## a ten węzeł kładzie na świat ciemność z dziurami tam, gdzie maska świeci.

## Ile sekund przed końcem dnia zaczyna się ściemniać.
const DUSK_TIME := 12.0
## Ile sekund po fali robi się jasno.
const DAWN_TIME := 3.0
## Jak szybko ciemność dogania porę dnia (pełna zmiana w ~1,4 s, np. po [Enter]).
const FADE_SPEED := 0.7
## Krycie ciemności w pełnej nocy (1 = całkiem czarno).
const MAX_DARK := 1.0
## Od tej ciemności strzela się tylko w świetle własnej latarki.
const NIGHT_AT := 0.5
const MASK_SCALE := 2.0
## Jasność przy graczu; >1 daje pełne światło przez ~45% zasięgu, potem spadek.
const GAIN := 1.8
const RAY_STEP := 6.0
## Światło wchodzi trochę w ścianę, żeby było widać jej lico.
const WALL_BITE := 8.0
const DUSK_TINT := Color(0.16, 0.07, 0.05)
const NIGHT_TINT := Color(0.01, 0.01, 0.03)

const SHADER := """
shader_type canvas_item;
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform float darkness = 0.0;
uniform vec3 tint = vec3(0.02, 0.02, 0.07);
uniform float steps = 5.0;
void fragment() {
	float l = clamp(texture(mask, SCREEN_UV).r, 0.0, 1.0);
	l = ceil(l * steps) / steps;
	COLOR = vec4(tint, darkness * (1.0 - l));
}
"""

## 0 = dzień, 1 = noc.
var darkness := 0.0

var _mask_vp: SubViewport
var _mask: _Mask
var _eyes: _Eyes
var _mat: ShaderMaterial
var _view := Rect2()
var _dusk_said := false


func _ready() -> void:
	z_index = 45
	# po kamerze, żeby maska nie spóźniała się o klatkę względem świata
	process_priority = 1000
	_mask_vp = SubViewport.new()
	_mask_vp.transparent_bg = true
	_mask_vp.disable_3d = true
	_mask_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mask_vp)
	_mask = _Mask.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mask.material = add
	_mask_vp.add_child(_mask)
	var shader := Shader.new()
	shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("mask", _mask_vp.get_texture())
	material = _mat
	_eyes = _Eyes.new()
	_eyes.z_index = 1
	add_child(_eyes)
	visible = false


func is_night() -> bool:
	return darkness >= NIGHT_AT


func _process(delta: float) -> void:
	var game := Game.inst
	if game == null or game.house == null:
		return
	darkness = move_toward(darkness, _target_darkness(game), delta * FADE_SPEED)
	_announce_dusk(game)
	var on := darkness > 0.01
	visible = on
	_mask_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var vp := get_viewport()
	var rect := vp.get_visible_rect()
	var want := Vector2i((rect.size / MASK_SCALE).ceil())
	if _mask_vp.size != want:
		_mask_vp.size = want
	var ct := vp.get_canvas_transform()
	_mask_vp.canvas_transform = ct.scaled(Vector2.ONE / MASK_SCALE)
	_view = (ct.affine_inverse() * rect).grow(64.0)
	_mat.set_shader_parameter("darkness", darkness * MAX_DARK)
	_mat.set_shader_parameter("tint", DUSK_TINT.lerp(NIGHT_TINT, darkness))
	_mask.fans = _collect_lights(game)
	_mask.queue_redraw()
	_eyes.alpha = clampf((darkness - 0.3) / 0.6, 0.0, 1.0) * 0.85
	_eyes.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_rect(_view, Color.WHITE)


func _target_darkness(game: Game) -> float:
	match game.phase:
		Game.Phase.PREP:
			return _dusk(game.time_left)
		Game.Phase.WAVE:
			return 1.0
		Game.Phase.BREAK:
			var dawn := 1.0 - clampf((Game.BREAK_TIME - game.time_left) / DAWN_TIME, 0.0, 1.0)
			return maxf(dawn, _dusk(game.time_left))
	return darkness


func _dusk(time_left: float) -> float:
	return smoothstep(DUSK_TIME, 0.0, time_left)


func _announce_dusk(game: Game) -> void:
	var dusk := (game.phase == Game.Phase.PREP or game.phase == Game.Phase.BREAK) and game.time_left <= DUSK_TIME
	if dusk and not _dusk_said:
		game.hud.alert("Zapada zmrok – fala tuż-tuż!")
	_dusk_said = dusk


# --- światła ---------------------------------------------------------------------

func _collect_lights(game: Game) -> Array:
	var fans := []
	var house := game.house
	for p: Player in game.players.values():
		if not p.is_local and not p.visible:
			continue
		var o := p.global_position
		fans.append(fan(house, p.lvl, o, 0.0, TAU, p.light_aura))
		if not p.dead:
			fans.append(fan(house, p.lvl, o, p.light_dir.angle(), p.light_angle, p.light_range))
	return fans


## Wachlarz światła: promienie od o w kierunku dir_angle, w szerokości angle, do pierwszej ściany.
## Zwraca [punkty, kolory] – punkt 0 to środek.
static func fan(house: House, f: int, o: Vector2, dir_angle: float, angle: float, reach: float) -> Array:
	var full := angle >= TAU - 0.001
	var rays := maxi(10, ceili(rad_to_deg(angle) / 2.5))
	var pts := PackedVector2Array([o])
	var cols := PackedColorArray([Color(GAIN, GAIN, GAIN)])
	for i in rays + 1:
		var t := float(i) / rays
		var a := dir_angle - angle * 0.5 + angle * t
		var dir := Vector2.from_angle(a)
		var d := _ray(house, f, o, dir, reach)
		# miękkie brzegi stożka latarki
		var edge := 1.0 if full else lerpf(0.55, 1.0, sin(t * PI))
		var v := GAIN * (1.0 - d / reach) * edge
		pts.append(o + dir * d)
		cols.append(Color(v, v, v))
	return [pts, cols]


static func _ray(house: House, f: int, o: Vector2, dir: Vector2, reach: float) -> float:
	var d := RAY_STEP
	while d < reach:
		if house.blocks_bullet(f, house.world_to_tile(o + dir * d)):
			return minf(d + WALL_BITE, reach)
		d += RAY_STEP
	return reach


## Maska świateł (rysowana w SubViewport, w układzie świata).
class _Mask extends Node2D:
	var fans: Array = []

	func _draw() -> void:
		var ci := get_canvas_item()
		for fan_data in fans:
			var pts: PackedVector2Array = fan_data[0]
			var cols: PackedColorArray = fan_data[1]
			var idx := PackedInt32Array()
			for i in range(1, pts.size() - 1):
				idx.append_array([0, i, i + 1])
			RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)


## Świecące oczy wrogów w ciemności.
class _Eyes extends Node2D:
	var alpha := 0.0

	func _draw() -> void:
		if alpha <= 0.0:
			return
		for e: Enemy in Game.inst.enemies_root.get_children():
			if not e.alive or not e.visible:
				continue
			# od czasu do czasu mrugają
			if sin(e._anim * 1.7 + e.net_id * 2.3) > 0.96:
				continue
			var col := Color(1.0, 0.25, 0.18, alpha)
			for pt in e.eye_points():
				draw_rect(Rect2(e.position + pt - Vector2(1, 1), Vector2(3, 3)), col)
