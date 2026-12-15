class_name FloorOverlay
extends Node2D
## Zmienne elementy piętra (32 px): szafki (przeszukane/nie), drzwi, zbite szyby,
## deski barykad i paski HP.

const OUTLINE := Color("1e1b24")
const PLANK := Color("b9844a")
const PLANK_DARK := Color("6e4521")
const NAIL := Color("c8ccd4")
const DOOR := Color("6b4226")
const DOOR_LIGHT := Color("85552f")
const HOLE := Color("1d1714")
const GOLD := Color("e3c26b")
const CABINET := Color("8b5a2b")
const CABINET_LIGHT := Color("a8703a")
const CABINET_DARK := Color("5e3d1f")
const BARN_DOOR := Color("9c3328")
const BARN_TRIM := Color("e8e0d0")

var house: House
var lvl := 0


func setup(h: House, level: int) -> void:
	house = h
	lvl = level


func _process(_delta: float) -> void:
	if lvl == 0 and visible:
		queue_redraw()


func _draw() -> void:
	for s in house.stashes:
		if s.lvl == lvl:
			_draw_stash(s)
	if lvl != 0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for e in house.entrances:
		_draw_entrance(e, now)


func _draw_stash(s: Stash) -> void:
	var p := Vector2(s.tile * House.TILE)
	var body := Rect2(p + Vector2(4, 2), Vector2(24, 25))
	draw_rect(Rect2(p + Vector2(4, 27), Vector2(24, 4)), Color(0, 0, 0, 0.3))
	if Sprites.tex("dom/szafka"):
		# przeszukana szafka: przyciemniona, z otwartą pustą szufladą
		Sprites.draw_feet(self, "dom/szafka", p + Vector2(16, 30), false,
			Color.WHITE if not s.searched else Color(0.55, 0.5, 0.5))
		if s.searched:
			var drawer := Rect2(p + Vector2(9, 17), Vector2(14, 6))
			draw_rect(drawer.grow(1.0), OUTLINE)
			draw_rect(drawer, HOLE)
		return
	draw_rect(body.grow(1.0), OUTLINE)
	if not s.searched:
		draw_rect(body, CABINET)
		draw_rect(Rect2(body.position, Vector2(24, 5)), CABINET_LIGHT)
		draw_rect(Rect2(body.position + Vector2(0, 5), Vector2(24, 1)), CABINET_DARK)
		draw_rect(Rect2(body.position + Vector2(11, 7), Vector2(2, 15)), CABINET_DARK)
		draw_rect(Rect2(body.position + Vector2(7, 12), Vector2(2, 4)), GOLD)
		draw_rect(Rect2(body.position + Vector2(15, 12), Vector2(2, 4)), GOLD)
		draw_rect(Rect2(body.position + Vector2(0, 22), Vector2(24, 3)), CABINET_DARK)
	else:
		draw_rect(body, CABINET_DARK)
		draw_rect(Rect2(body.position + Vector2(3, 7), Vector2(18, 14)), HOLE)
		draw_rect(Rect2(body.position + Vector2(-6, 6), Vector2(7, 17)).grow(1.0), OUTLINE)
		draw_rect(Rect2(body.position + Vector2(-6, 6), Vector2(7, 17)), CABINET)


func _draw_entrance(e: Entrance, now: float) -> void:
	var p := Vector2(e.tile * House.TILE)
	var horiz := e.outside_tile.y != e.tile.y
	if e.is_door():
		var d := Rect2(p + Vector2(2, 2), Vector2(28, 28))
		draw_rect(d.grow(1.0), OUTLINE)
		if e.base_left > 0.0 and house.barn and Sprites.tex("farma/wrota") == null \
				and Sprites.draw_tile(self, "dom/drzwi", d, 0, Color(1.25, 0.62, 0.55)):
			# stodoła nie ma jeszcze własnych wrót – te same drzwi co w domu, w kolorze czerwonych desek
			pass
		elif e.base_left > 0.0 and Sprites.draw_tile(self, "farma/wrota" if house.barn else "dom/drzwi", d):
			pass
		elif e.base_left > 0.0:
			draw_rect(d, DOOR)
			if horiz:
				draw_rect(Rect2(p + Vector2(6, 6), Vector2(20, 8)), DOOR_LIGHT)
				draw_rect(Rect2(p + Vector2(6, 18), Vector2(20, 8)), DOOR_LIGHT)
			else:
				draw_rect(Rect2(p + Vector2(6, 6), Vector2(8, 20)), DOOR_LIGHT)
				draw_rect(Rect2(p + Vector2(18, 6), Vector2(8, 20)), DOOR_LIGHT)
			draw_rect(Rect2(p + Vector2(23, 15), Vector2(3, 3)), GOLD)
			if house.barn:
				# wrota stodoły: czerwone z białą ramą i krzyżem
				draw_rect(d, BARN_DOOR)
				draw_rect(d, BARN_TRIM, false, 2.0)
				draw_line(d.position + Vector2(2, 2), d.end - Vector2(2, 2), BARN_TRIM, 2.0)
				draw_line(Vector2(d.position.x + 2, d.end.y - 2), Vector2(d.end.x - 2, d.position.y + 2), BARN_TRIM, 2.0)
		else:
			draw_rect(d, HOLE)
			draw_rect(Rect2(p + Vector2(4, 4), Vector2(4, 7)), DOOR)
			draw_rect(Rect2(p + Vector2(21, 20), Vector2(7, 5)), DOOR)
	elif e.base_left <= 0.0:
		var g := Rect2(p + Vector2(6, 10), Vector2(20, 18)) if horiz else Rect2(p + Vector2(10, 4), Vector2(12, 24))
		draw_rect(g, HOLE)
		draw_rect(Rect2(g.position + Vector2(1, 1), Vector2(2, 5)), Color("8fd3ff"))
		draw_rect(Rect2(g.end - Vector2(4, 6), Vector2(2, 4)), Color("8fd3ff"))
		draw_rect(Rect2(g.position + Vector2(g.size.x - 5, 1), Vector2(3, 3)), Color("8fd3ff"))

	var n := e.planks()
	var spacing := 28.0 / float(e.max_planks())
	for i in n:
		var tilt := 3.0 if i % 2 == 0 else -3.0
		var a: Vector2
		var b: Vector2
		if horiz:
			var y := p.y + 2.0 + spacing * (i + 0.5)
			a = Vector2(p.x - 4, y + tilt)
			b = Vector2(p.x + 36, y - tilt)
		else:
			var x := p.x + 2.0 + spacing * (i + 0.5)
			a = Vector2(x + tilt, p.y - 4)
			b = Vector2(x - tilt, p.y + 36)
		draw_line(a, b, OUTLINE, 8.0)
		draw_line(a, b, PLANK, 6.0)
		var side := (b - a).normalized().orthogonal() * 1.5
		draw_line(a + side, b + side, PLANK_DARK, 2.0)
		var n1 := a.lerp(b, 0.15)
		var n2 := a.lerp(b, 0.85)
		draw_rect(Rect2(n1 - Vector2(1, 1), Vector2(2, 2)), NAIL)
		draw_rect(Rect2(n2 - Vector2(1, 1), Vector2(2, 2)), NAIL)

	if now - e.last_hit < 2.0:
		var ratio := e.hp_ratio()
		draw_rect(Rect2(p + Vector2(0, -12), Vector2(32, 6)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(2, -10), Vector2(28.0 * ratio, 2)), Color.RED.lerp(Color.GREEN, ratio))
