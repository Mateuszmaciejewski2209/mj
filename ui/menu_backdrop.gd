class_name MenuBackdrop
extends Control
## Animowane tło menu: noc, księżyc, las z czerwonymi oczami, dom z oknami (część
## zabita deskami) i twoja postać z latarką przed domem. Wszystko rysowane kodem.

const SKY_TOP := Color("0b0a1a")
const SKY_LOW := Color("2b1d3c")
const TREES := Color("100d19")
const GROUND := Color("141c17")
const HOUSE := Color("1d1824")
const WARM := Color("ffcf6b")

## Wygląd postaci przed domem (z kreatora); pusty = bez postaci.
var look: Dictionary = {}
## Pozycja postaci jako ułamek szerokości ekranu.
var hero_x := 0.50

var _t := 0.0
var _stars: Array = []
var _eyes: Array = []
var _flies: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.55, rng.randf() * TAU))
	for i in 6:
		_eyes.append(Vector3(rng.randf_range(0.03, 0.5), rng.randf_range(0.66, 0.74), rng.randf() * 10.0))
	for i in 10:
		_flies.append(Vector3(rng.randf(), rng.randf_range(0.62, 0.9), rng.randf() * TAU))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.70
	var ground_y := h * 0.86

	# niebo w pasach (pikselowy gradient)
	var bands := 10
	for i in bands:
		var y0 := horizon * i / bands
		draw_rect(Rect2(0, y0, w, horizon / bands + 1.0), SKY_TOP.lerp(SKY_LOW, float(i) / (bands - 1)))
	draw_rect(Rect2(0, horizon, w, h - horizon), SKY_LOW)

	# gwiazdy
	for s: Vector3 in _stars:
		var a := 0.35 + 0.65 * absf(sin(_t * 0.8 + s.z))
		var sz := 2.0 if s.z > 5.0 else 1.0
		draw_rect(Rect2(roundf(s.x * w), roundf(s.y * horizon), sz, sz), Color(1, 1, 0.9, a))

	# księżyc
	var moon := Vector2(w * 0.82, h * 0.17)
	for i in 3:
		draw_circle(moon, 46.0 - i * 8.0, Color(0.95, 0.9, 0.75, 0.04 + i * 0.03))
	draw_circle(moon, 24.0, Color("efe6c4"))
	draw_circle(moon + Vector2(-7, -5), 5.0, Color("d6cba6"))
	draw_circle(moon + Vector2(8, 6), 4.0, Color("d6cba6"))
	draw_circle(moon + Vector2(2, -10), 2.5, Color("d6cba6"))

	# las w tle
	var x := -10.0
	var k := 0
	while x < w + 20.0:
		var th := 46.0 + 30.0 * absf(sin(k * 1.7)) + 14.0 * absf(sin(k * 0.6))
		var tw := 18.0 + 8.0 * absf(sin(k * 2.3))
		draw_colored_polygon(PackedVector2Array([Vector2(x - tw, horizon + 2), Vector2(x, horizon - th),
			Vector2(x + tw, horizon + 2)]), TREES)
		x += 22.0 + 10.0 * absf(sin(k * 3.1))
		k += 1
	draw_rect(Rect2(0, horizon, w, ground_y - horizon), TREES.lerp(GROUND, 0.5))

	# oczy w lesie (mrugają)
	for e: Vector3 in _eyes:
		var blink := sin(_t * 0.9 + e.z) > 0.92 or sin(_t * 0.37 + e.z * 2.0) < -0.6
		if blink:
			continue
		var p := Vector2(roundf(e.x * w), roundf(e.y * h))
		draw_rect(Rect2(p, Vector2(3, 3)), Color(1, 0.22, 0.16, 0.9))
		draw_rect(Rect2(p + Vector2(8, 0), Vector2(3, 3)), Color(1, 0.22, 0.16, 0.9))

	_draw_house(Rect2(w * 0.56, ground_y - h * 0.40, w * 0.34, h * 0.40))

	# ziemia
	draw_rect(Rect2(0, ground_y, w, h - ground_y), GROUND)
	for i in int(w / 14.0):
		var gx := i * 14.0 + fmod(i * 37.0, 9.0)
		draw_rect(Rect2(gx, ground_y - 2.0, 2, 3), GROUND.lightened(0.12))

	_draw_hero(Vector2(w * hero_x, ground_y + 6.0))

	# świetliki
	for f: Vector3 in _flies:
		var p := Vector2(fmod(f.x * w + sin(_t * 0.3 + f.z) * 40.0 + w, w), f.y * h + sin(_t * 0.9 + f.z) * 10.0)
		var a := 0.4 + 0.6 * absf(sin(_t * 2.0 + f.z))
		draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(1, 0.95, 0.5, a))

	# mgła przy ziemi
	for i in 3:
		var fy := ground_y - 10.0 - i * 14.0
		var off := fmod(_t * (8.0 + i * 5.0), w)
		for j in 3:
			draw_rect(Rect2(off + (j - 1) * w - w * 0.2, fy, w * 0.6, 10), Color(0.6, 0.6, 0.8, 0.035))


func _draw_house(r: Rect2) -> void:
	var outline := HumanoidArt.OUTLINE
	# dach i komin
	var roof := PackedVector2Array([Vector2(r.position.x - 14, r.position.y + 2),
		Vector2(r.get_center().x, r.position.y - r.size.y * 0.32), Vector2(r.end.x + 14, r.position.y + 2)])
	draw_rect(Rect2(r.end.x - r.size.x * 0.25, r.position.y - r.size.y * 0.28, 18, r.size.y * 0.3), HOUSE.darkened(0.2))
	draw_colored_polygon(roof, HOUSE.darkened(0.35))
	draw_rect(r, HOUSE)
	draw_rect(r, outline, false, 2.0)
	# okna: 2 piętra po 3 (na parterze środek to drzwi), część zabita deskami, światło migocze
	var ww := r.size.x * 0.14
	var wh := r.size.y * 0.2
	for row in 2:
		for col in 3:
			if row == 1 and col == 1:
				continue  # tu są drzwi
			var wx := r.position.x + r.size.x * (0.12 + col * 0.31)
			var wy := r.position.y + r.size.y * (0.16 + row * 0.42)
			var win := Rect2(wx, wy, ww, wh)
			var flicker := 0.75 + 0.25 * sin(_t * 7.0 + row * 3.0 + col * 1.7) * sin(_t * 2.3 + col)
			var lit := (row + col) % 3 != 1
			draw_rect(win.grow(2.0), outline)
			draw_rect(win, WARM * flicker if lit else Color("0d0b12"))
			if lit:
				draw_rect(Rect2(win.position.x, win.position.y + wh * 0.45, ww, 2), outline)
				draw_rect(Rect2(win.position.x + ww * 0.45, win.position.y, 2, wh), outline)
			if (row * 3 + col) % 2 == 0:
				for pl in 2:
					var py := win.position.y + wh * (0.25 + pl * 0.45)
					draw_line(Vector2(win.position.x - 4, py + 4), Vector2(win.end.x + 4, py - 4), outline, 6.0)
					draw_line(Vector2(win.position.x - 3, py + 4), Vector2(win.end.x + 3, py - 4), Color("8a5a2b"), 4.0)
			if lit:
				# poświata z okna na ziemię
				draw_rect(Rect2(wx - 6, win.end.y + 2, ww + 12, 6), Color(WARM, 0.05))
	# drzwi na środku parteru (tam nie ma okna): framuga, panele, klamka, schodek i lampka
	var door := Rect2(r.get_center().x - r.size.x * 0.065, r.end.y - r.size.y * 0.34, r.size.x * 0.13, r.size.y * 0.34)
	draw_rect(door.grow(5.0), outline)
	draw_rect(door.grow(3.0), Color("6b4a32"))
	draw_rect(door, Color("4a3020"))
	for pi in 2:
		var panel := Rect2(door.position.x + door.size.x * 0.18, door.position.y + door.size.y * (0.1 + pi * 0.45),
			door.size.x * 0.64, door.size.y * 0.32)
		draw_rect(panel, Color("3a2418"))
		draw_rect(panel, outline, false, 1.0)
	draw_rect(Rect2(door.end.x - 9, door.get_center().y, 3, 3), WARM)
	draw_rect(Rect2(door.position.x - 10, door.end.y - 2, door.size.x + 20, 6), HOUSE.darkened(0.3))
	var lamp := Vector2(door.get_center().x, door.position.y - 12)
	draw_rect(Rect2(lamp - Vector2(3, 3), Vector2(6, 7)), WARM * (0.85 + 0.15 * sin(_t * 5.0)))
	draw_rect(Rect2(lamp - Vector2(16, 0), Vector2(32, 18)), Color(WARM, 0.06))


func _draw_hero(feet: Vector2) -> void:
	if look.is_empty():
		return
	var sc := 3.0
	var base := Transform2D(0.0, Vector2(sc, sc), 0.0, feet)
	# bohater ze sprite'a (jak w grze), patrzy w lewo i trzyma latarkę w dłoni
	var hero := Sprites.hero(false)
	var torch := Vector2(-11, -11)
	var pose := {}
	if not hero.is_empty():
		pose = Sprites.walk_pose((hero["tex"] as Texture2D).get_size().y, 0.0, 0.0, _t)
		torch = Sprites.hero_hand(hero, true, pose["body"])
	# latarka: stożek w stronę lasu
	var origin := base * (torch + Vector2(-4, 0))
	var dir := Vector2(-1, 0.18).normalized()
	var reach := size.x * 0.32
	var half := 0.22 + 0.02 * sin(_t * 1.3)
	var pts := PackedVector2Array([origin])
	var cols := PackedColorArray([Color(1, 0.92, 0.65, 0.32)])
	for i in 9:
		var a := dir.angle() - half + half * 2.0 * i / 8.0
		pts.append(origin + Vector2.from_angle(a) * reach)
		cols.append(Color(1, 0.92, 0.65, 0.0))
	draw_polygon(pts, cols)
	if not hero.is_empty():
		Sprites.draw_shadow(self, Vector2(0, Sprites.HERO_FEET - 1.0), 8.0, 0.3, base)
		Sprites.draw_walker(self, hero["tex"], Vector2(0, Sprites.HERO_FEET), Vector2(-1, 1),
			pose["body"], pose["legs"], Color.WHITE, base)
		draw_rect(Rect2(torch + Vector2(-5, -2), Vector2(6, 4)), HumanoidArt.OUTLINE)
		draw_rect(Rect2(torch + Vector2(-4, -1), Vector2(4, 2)), Color("fff1a8"))
		Sprites.draw_grip(self, torch, hero["skin"])
		draw_set_transform(Vector2.ZERO)
		return
	draw_set_transform(feet, 0.0, Vector2(sc, sc))
	var pal := Profile.palette(look)
	HumanoidArt.draw(self, pal, Vector2(-1, 0.2), 0, false)
	var weapon: String = look.get("weapon", "pistol")
	if Weapons.is_melee(weapon):
		var hand := HumanoidArt.hand(Vector2.RIGHT)
		HumanoidArt.draw_melee(self, weapon, hand, Vector2.from_angle(-1.2))
		HumanoidArt.draw_fist(self, hand, pal["skin"])
	draw_rect(Rect2(-14, -13, 6, 4), HumanoidArt.OUTLINE)
	draw_rect(Rect2(-13, -12, 4, 2), Color("fff1a8"))
	draw_set_transform(Vector2.ZERO)
