class_name CharacterPreview
extends Control
## Duży podgląd postaci w kreatorze: stoi albo chodzi, można ją obracać.

const FACINGS := [Vector2.DOWN, Vector2(1, 0.1), Vector2.UP, Vector2(-1, 0.1)]

var look: Dictionary = {}
var walking := true
var pixel := 6.0
var _dir := 0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func turn(step: int) -> void:
	_dir = posmod(_dir + step, FACINGS.size())


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if look.is_empty():
		return
	var feet := Vector2(size.x * 0.5, size.y * 0.82)
	# podest
	draw_rect(Rect2(feet.x - 90, feet.y + 10, 180, 18), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(feet.x - 70, feet.y + 6, 140, 10), Color(1, 0.92, 0.65, 0.08))
	var facing: Vector2 = FACINGS[_dir]
	var aim := Vector2(facing.x if absf(facing.x) > 0.5 else 1.0, 0.35).normalized()
	# bohater ze sprite'a – ten sam co w grze (chód, przód/tył, broń w dłoni)
	var hero := Sprites.hero(facing.y < -0.5)
	if not hero.is_empty():
		var base := Transform2D(0.0, Vector2(pixel, pixel), 0.0, feet - Vector2(0, Sprites.HERO_FEET * pixel))
		var t: Texture2D = hero["tex"]
		var flip := aim.x < 0.0
		var pose := Sprites.walk_pose(t.get_size().y, _t * 4.0, 1.0 if walking else 0.0, _t)
		var hand := Sprites.hero_hand(hero, flip, pose["body"])
		Sprites.draw_shadow(self, Vector2(0, Sprites.HERO_FEET - 1.0), 8.0, 0.3, base)
		var back := facing.y < -0.5
		if back:
			Sprites.draw_weapon(self, "pistol", hand, aim, flip, base)
		Sprites.draw_walker(self, t, Vector2(0, Sprites.HERO_FEET), Vector2(-1.0 if flip else 1.0, 1.0),
			pose["body"], pose["legs"], Color.WHITE, base)
		if not back:
			Sprites.draw_weapon(self, "pistol", hand, aim, flip, base)
			draw_set_transform_matrix(base)
			Sprites.draw_grip(self, hand, hero["skin"])
		draw_set_transform(Vector2.ZERO)
		return
	var phase := 0
	if walking:
		phase = 1 if int(_t * 5.0) % 2 == 0 else -1
	var bob := roundf(sin(_t * 10.0)) if walking else 0.0
	draw_set_transform(feet + Vector2(0, bob * pixel * 0.5), 0.0, Vector2(pixel, pixel))
	HumanoidArt.draw(self, Profile.palette(look), facing, phase, false)
	var weapon: String = look.get("weapon", "pistol")
	var hand := HumanoidArt.hand(aim)
	if Weapons.is_melee(weapon):
		HumanoidArt.draw_melee(self, weapon, hand, Vector2.from_angle(aim.angle() - 0.9))
	else:
		var length: float = {"pistol": 14.0, "shotgun": 18.0, "rifle": 22.0}.get(weapon, 14.0)
		var col: Color = {"shotgun": Color("6b4a2f"), "rifle": Color("3d4a3a")}.get(weapon, Color("55555f"))
		draw_line(hand, hand + aim * (length + 1.0), HumanoidArt.OUTLINE, 5.0)
		draw_line(hand, hand + aim * length, col, 3.0)
	HumanoidArt.draw_fist(self, hand, Color(look["skin"]))
	draw_set_transform(Vector2.ZERO)
