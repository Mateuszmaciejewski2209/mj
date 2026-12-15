class_name FloorView
extends Node2D
## Statyczny wygląd jednego piętra (podłogi, ściany, okna, schody, meble) w skali 32 px.
## Ściany jako wysokie bloki z widocznym frontem i ciemne obrysy (klimat Necesse).
## Placeholder – później do podmiany na TileMapLayer z grafiką.

const OUTLINE := Color("1e1b24")
const WALL_TOP := Color("3a3442")
const WALL_TOP_LIGHT := Color("4c4457")
const WALL_FACE := Color("a08d7a")
const WALL_FACE_DARK := Color("8f7d6b")
const WALL_FACE_LIGHT := Color("b8a590")
const BASEBOARD := Color("5b4a3d")
const GLASS := Color("8fd3ff")
const GLASS_DARK := Color("62aee0")
const GLASS_LIGHT := Color("e2f6ff")
const FRAME := Color("efe6d4")
const TABLE := Color("8a5a33")
const TABLE_LIGHT := Color("a46e41")
const TABLE_DARK := Color("5e3a1f")
const RAIL := Color("5a3d24")
const FLOOR_COLORS := [Color("a27a50"), Color("b08a60")]
## Wysokość "dachu" ściany. Poniżej widać jej front (gdy pod spodem jest podłoga).
const FACE_Y := 12

var house: House
var lvl := 0


func setup(h: House, level: int) -> void:
	house = h
	lvl = level


func _draw() -> void:
	var r := house.house_rect
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			var rect := Rect2(x * House.TILE, y * House.TILE, House.TILE, House.TILE)
			match house.tile(lvl, c):
				House.T.OUT:
					pass
				House.T.WALL:
					_draw_wall(rect, c)
				House.T.WINDOW:
					_draw_wall(rect, c)
					_draw_window(rect, c)
				House.T.STAIRS:
					_draw_stairs(rect, c)
				House.T.TABLE:
					_draw_floor(rect, c)
					_draw_table(rect, c)
				_:
					_draw_floor(rect, c)


func _is_floorish(t: int) -> bool:
	return t == House.T.FLOOR or t == House.T.STAIRS or t == House.T.STASH or t == House.T.TABLE


func _is_wallish(t: int) -> bool:
	return t == House.T.WALL or t == House.T.WINDOW or t == House.T.DOOR


func _draw_floor(r: Rect2, c: Vector2i) -> void:
	if house.barn:
		_draw_barn_floor(r, c)
		return
	# piętro odrobinę jaśniejsze niż parter, żeby było widać różnicę
	if Sprites.draw_tile(self, "dom/podloga_drewno", r, hash(c), Color(1, 1, 1) if lvl == 0 else Color(1.12, 1.08, 1.02)):
		return
	var base: Color = FLOOR_COLORS[lvl % FLOOR_COLORS.size()]
	var seam := base.darkened(0.22)
	var light := base.lightened(0.07)
	draw_rect(r, base)
	for row in 4:
		var y := r.position.y + row * 8
		draw_rect(Rect2(r.position.x, y, 32, 1), light)
		draw_rect(Rect2(r.position.x, y + 7, 32, 1), seam)
		var sx := (c.x * 11 + c.y * 7 + row * 13) % 32
		draw_rect(Rect2(r.position.x + sx, y + 1, 1, 6), seam)
	if absi(hash(c)) % 7 == 0:
		draw_rect(Rect2(r.position + Vector2(10, 11), Vector2(4, 1)), seam)
		draw_rect(Rect2(r.position + Vector2(11, 12), Vector2(2, 1)), seam)


func _draw_wall(r: Rect2, c: Vector2i) -> void:
	if house.barn:
		_draw_barn_wall(r, c)
		return
	draw_rect(r, WALL_TOP)
	draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(32, 2)), WALL_TOP_LIGHT)
	# obrysy tam, gdzie ściana się kończy
	if not _is_wallish(house.tile(lvl, c + Vector2i.UP)):
		draw_rect(Rect2(r.position, Vector2(32, 1)), OUTLINE)
	if not _is_wallish(house.tile(lvl, c + Vector2i.LEFT)):
		draw_rect(Rect2(r.position, Vector2(1, 32)), OUTLINE)
	if not _is_wallish(house.tile(lvl, c + Vector2i.RIGHT)):
		draw_rect(Rect2(r.position + Vector2(31, 0), Vector2(1, 32)), OUTLINE)
	var below := house.tile(lvl, c + Vector2i.DOWN)
	if _is_floorish(below):
		var f := Rect2(r.position + Vector2(0, FACE_Y), Vector2(32, 32 - FACE_Y))
		if not Sprites.draw_tile_part(self, "dom/sciana", f, Rect2(0, FACE_Y, 32, 32 - FACE_Y)):
			draw_rect(f, WALL_FACE)
			for k in 4:
				draw_rect(Rect2(f.position + Vector2(k * 8 + 3, 3), Vector2(2, f.size.y - 9)), WALL_FACE_DARK)
		draw_rect(Rect2(f.position, Vector2(32, 2)), WALL_FACE_LIGHT)
		draw_rect(Rect2(f.position.x, f.end.y - 5, 32, 5), BASEBOARD)
		draw_rect(Rect2(f.position.x, f.end.y - 5, 32, 1), BASEBOARD.lightened(0.2))
		draw_rect(Rect2(f.position.x, f.position.y - 1, 32, 1), OUTLINE)
		draw_rect(Rect2(f.position.x, f.end.y - 1, 32, 1), OUTLINE)
	elif below == House.T.OUT:
		draw_rect(Rect2(r.position + Vector2(0, 31), Vector2(32, 1)), OUTLINE)


func _draw_window(r: Rect2, c: Vector2i) -> void:
	var horiz := _is_wallish(house.tile(lvl, c + Vector2i.LEFT)) or _is_wallish(house.tile(lvl, c + Vector2i.RIGHT))
	var g: Rect2
	if horiz:
		var face := _is_floorish(house.tile(lvl, c + Vector2i.DOWN))
		g = Rect2(r.position + Vector2(6, 16 if face else 8), Vector2(20, 11))
	else:
		g = Rect2(r.position + Vector2(10, 4), Vector2(12, 24))
	draw_rect(g.grow(3), OUTLINE)
	draw_rect(g.grow(2), FRAME)
	draw_rect(g, GLASS)
	draw_rect(Rect2(g.position.x, g.end.y - 3, g.size.x, 3), GLASS_DARK)
	draw_rect(Rect2(g.position.x + g.size.x * 0.5 - 1, g.position.y, 2, g.size.y), FRAME)
	if not horiz:
		draw_rect(Rect2(g.position.x, g.position.y + g.size.y * 0.5 - 1, g.size.x, 2), FRAME)
	draw_rect(Rect2(g.position + Vector2(2, 2), Vector2(4, 1)), GLASS_LIGHT)
	draw_rect(Rect2(g.position + Vector2(2, 2), Vector2(1, 4)), GLASS_LIGHT)


func _draw_stairs(r: Rect2, c: Vector2i) -> void:
	if house.barn:
		_draw_ladder(r, c)
		return
	# parter: schody w górę (jaśniej u góry), piętro: w dół (ciemniej u dołu)
	var going_up := lvl == 0
	var stairs_tex := Sprites.draw_tile(self, "dom/schody", r, 0, Color.WHITE if going_up else Color(0.7, 0.66, 0.62))
	for step in (0 if stairs_tex else 8):
		var t := float(step) / 7.0
		var col := Color("b8956a").lightened((1.0 - t) * 0.22) if going_up else Color("8a6a49").darkened(t * 0.45)
		draw_rect(Rect2(r.position.x, r.position.y + step * 4, 32, 4), col)
		draw_rect(Rect2(r.position.x, r.position.y + step * 4 + 3, 32, 1), col.darkened(0.3))
	if house.tile(lvl, c + Vector2i.LEFT) != House.T.STAIRS:
		draw_rect(Rect2(r.position, Vector2(5, 32)), OUTLINE)
		draw_rect(Rect2(r.position + Vector2(1, 0), Vector2(3, 32)), RAIL)
	if house.tile(lvl, c + Vector2i.RIGHT) != House.T.STAIRS:
		draw_rect(Rect2(r.position + Vector2(27, 0), Vector2(5, 32)), OUTLINE)
		draw_rect(Rect2(r.position + Vector2(28, 0), Vector2(3, 32)), RAIL)
	# namalowana strzałka kierunku (w górę na parterze, w dół na piętrze)
	var up := lvl + 1 < house.floor_count and house.tile(lvl + 1, c) == House.T.STAIRS
	var m := r.get_center()
	var s := -1.0 if up else 1.0
	var paint := Color(1, 0.95, 0.75, 0.55)
	draw_line(m + Vector2(-6, -3 * s), m + Vector2(0, 3 * s), paint, 2.0)
	draw_line(m + Vector2(6, -3 * s), m + Vector2(0, 3 * s), paint, 2.0)


func _draw_table(r: Rect2, c: Vector2i) -> void:
	if house.barn:
		_draw_hay(r, c)
		return
	# mebel: stół albo kanapa (stałe dla kafla), cień pod spodem
	var furn := "dom/stol" if absi(hash(c)) % 3 else "dom/kanapa"
	if Sprites.tex(furn):
		draw_rect(Rect2(r.position + Vector2(4, 26), Vector2(24, 4)), Color(0, 0, 0, 0.25))
		Sprites.draw_feet(self, furn, r.position + Vector2(16, 30))
		return
	var is_t := func(d: Vector2i) -> bool: return house.tile(lvl, c + d) == House.T.TABLE
	var l := 0 if is_t.call(Vector2i.LEFT) else 2
	var rt := 0 if is_t.call(Vector2i.RIGHT) else 2
	var t := 0 if is_t.call(Vector2i.UP) else 4
	var b := 0 if is_t.call(Vector2i.DOWN) else 9
	var body := Rect2(r.position.x + l, r.position.y + t, 32 - l - rt, 32 - t - b)
	draw_rect(body, TABLE)
	draw_rect(Rect2(body.position.x, r.position.y + 10, body.size.x, 1), TABLE.darkened(0.12))
	draw_rect(Rect2(body.position.x, r.position.y + 21, body.size.x, 1), TABLE.darkened(0.12))
	if t > 0:
		draw_rect(Rect2(body.position.x, body.position.y - 1, body.size.x, 1), OUTLINE)
		draw_rect(Rect2(body.position, Vector2(body.size.x, 2)), TABLE_LIGHT)
	if l > 0:
		draw_rect(Rect2(body.position.x - 1, body.position.y, 1, body.size.y + (6 if b > 0 else 0)), OUTLINE)
	if rt > 0:
		draw_rect(Rect2(body.end.x, body.position.y, 1, body.size.y + (6 if b > 0 else 0)), OUTLINE)
	if b > 0:
		draw_rect(Rect2(body.position.x, body.end.y, body.size.x, 5), TABLE_DARK)
		draw_rect(Rect2(body.position.x, body.end.y + 5, body.size.x, 1), OUTLINE)
		draw_rect(Rect2(body.position.x + 2, body.end.y + 6, body.size.x - 4, 3), Color(0, 0, 0, 0.25))
		if l > 0:
			draw_rect(Rect2(body.position.x + 1, body.end.y + 5, 3, 3), TABLE_DARK)
		if rt > 0:
			draw_rect(Rect2(body.end.x - 4, body.end.y + 5, 3, 3), TABLE_DARK)


# --- stodoła -----------------------------------------------------------------------

const BARN_TOP := Color("4a2a22")
const BARN_TOP_LIGHT := Color("5e362b")
const BARN_RED := Color("a8392e")
const BARN_RED_DARK := Color("86291f")
const BARN_TRIM := Color("e8e0d0")
const DIRT := Color("8f7350")
const STRAW := Color("d9b449")
const LOFT := Color("9a6f45")


func _draw_barn_floor(r: Rect2, c: Vector2i) -> void:
	var n := absi(hash(c))
	if Sprites.draw_tile(self, "farma/podloga_stodoly", r, n, Color.WHITE if lvl == 0 else Color(0.85, 0.75, 0.65)):
		return
	if lvl == 0:
		# klepisko: ubita ziemia z rozsypaną słomą
		draw_rect(r, DIRT if n % 3 else DIRT.lightened(0.04))
		for i in 4:
			var k := (n >> (i * 4)) & 0xFFFF
			var p := r.position + Vector2(k % 26 + 2, (k / 26) % 26 + 2)
			var horiz := k % 2 == 0
			draw_rect(Rect2(p, Vector2(6, 1) if horiz else Vector2(1, 5)), STRAW.darkened(0.1 if i % 2 else 0.0))
		if n % 5 == 0:
			draw_rect(Rect2(r.position + Vector2(n % 20 + 4, 14), Vector2(3, 2)), DIRT.darkened(0.25))
		return
	# strych: szerokie deski
	draw_rect(r, LOFT)
	for row in 2:
		var y := r.position.y + row * 16
		draw_rect(Rect2(r.position.x, y, 32, 1), LOFT.lightened(0.1))
		draw_rect(Rect2(r.position.x, y + 15, 32, 1), LOFT.darkened(0.3))
		var sx := (c.x * 13 + c.y * 5 + row * 17) % 32
		draw_rect(Rect2(r.position.x + sx, y + 1, 1, 14), LOFT.darkened(0.3))
	if n % 4 == 0:
		draw_rect(Rect2(r.position + Vector2(n % 22 + 3, 7), Vector2(6, 1)), STRAW)


func _draw_barn_wall(r: Rect2, c: Vector2i) -> void:
	draw_rect(r, BARN_TOP)
	draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(32, 2)), BARN_TOP_LIGHT)
	if not _is_wallish(house.tile(lvl, c + Vector2i.UP)):
		draw_rect(Rect2(r.position, Vector2(32, 1)), OUTLINE)
	if not _is_wallish(house.tile(lvl, c + Vector2i.LEFT)):
		draw_rect(Rect2(r.position, Vector2(1, 32)), OUTLINE)
	if not _is_wallish(house.tile(lvl, c + Vector2i.RIGHT)):
		draw_rect(Rect2(r.position + Vector2(31, 0), Vector2(1, 32)), OUTLINE)
	if _is_floorish(house.tile(lvl, c + Vector2i.DOWN)):
		# czerwone pionowe deski z białą listwą
		var f := Rect2(r.position + Vector2(0, FACE_Y), Vector2(32, 32 - FACE_Y))
		if not Sprites.draw_tile_part(self, "farma/sciana_stodoly", f, Rect2(0, FACE_Y, 32, 32 - FACE_Y)):
			draw_rect(f, BARN_RED)
			for k in 4:
				draw_rect(Rect2(f.position + Vector2(k * 8 + 7, 0), Vector2(1, f.size.y)), BARN_RED_DARK)
		draw_rect(Rect2(f.position, Vector2(32, 2)), BARN_TRIM)
		draw_rect(Rect2(f.position.x, f.end.y - 3, 32, 3), BARN_RED_DARK)


func _draw_hay(r: Rect2, c: Vector2i) -> void:
	# bela siana; sąsiednie bele tworzą stos
	if Sprites.tex("farma/bela_siana"):
		draw_rect(Rect2(r.position + Vector2(3, 27), Vector2(26, 4)), Color(0, 0, 0, 0.25))
		Sprites.draw_feet(self, "farma/bela_siana", r.position + Vector2(16, 30), absi(hash(c)) % 2 == 1)
		return
	var is_t := func(d: Vector2i) -> bool: return house.tile(lvl, c + d) == House.T.TABLE
	var body := Rect2(r.position + Vector2(1, 3), Vector2(30, 24))
	if is_t.call(Vector2i.LEFT):
		body.position.x -= 1
		body.size.x += 1
	if is_t.call(Vector2i.RIGHT):
		body.size.x += 1
	draw_rect(Rect2(body.position + Vector2(2, body.size.y), Vector2(body.size.x - 2, 4)), Color(0, 0, 0, 0.25))
	draw_rect(body.grow(1.0), OUTLINE)
	draw_rect(body, STRAW)
	draw_rect(Rect2(body.position, Vector2(body.size.x, 6)), STRAW.lightened(0.18))
	draw_rect(Rect2(body.position.x, body.end.y - 4, body.size.x, 4), STRAW.darkened(0.2))
	var n := absi(hash(c))
	for i in 5:
		var x := body.position.x + 3 + ((n >> (i * 3)) % 24)
		draw_rect(Rect2(x, body.position.y + 8 + i * 3 % 10, 4, 1), STRAW.darkened(0.25))
	# sznurki
	draw_rect(Rect2(body.position.x + 8, body.position.y, 2, body.size.y), Color("8a6a2a"))
	draw_rect(Rect2(body.end.x - 10, body.position.y, 2, body.size.y), Color("8a6a2a"))


func _draw_ladder(r: Rect2, c: Vector2i) -> void:
	var up := lvl + 1 < house.floor_count and house.tile(lvl + 1, c) == House.T.STAIRS
	if up:
		# drabina oparta o strych: wystaje ponad kafel
		_draw_barn_floor(r, c)
		var top := r.position.y - 14
		var bottom := r.end.y - 2
		draw_rect(Rect2(r.position.x + 7, bottom - 1, 20, 4), Color(0, 0, 0, 0.3))
		if Sprites.draw_feet(self, "farma/drabina", Vector2(r.position.x + 16, bottom + 1)):
			return
		for x in [r.position.x + 7, r.position.x + 22]:
			draw_rect(Rect2(x - 1, top, 5, bottom - top), OUTLINE)
			draw_rect(Rect2(x, top, 3, bottom - top), Color("a8784a"))
		var y := top + 4
		while y < bottom - 2:
			draw_rect(Rect2(r.position.x + 9, y - 1, 14, 4), OUTLINE)
			draw_rect(Rect2(r.position.x + 9, y, 14, 2), Color("c8955a"))
			y += 7
	else:
		# właz w podłodze strychu z końcem drabiny
		draw_rect(r, LOFT.darkened(0.2))
		var hole := Rect2(r.position + Vector2(4, 4), Vector2(24, 24))
		draw_rect(hole.grow(1.0), OUTLINE)
		draw_rect(hole, Color("1a1410"))
		for x in [hole.position.x + 4, hole.position.x + 17]:
			draw_rect(Rect2(x, hole.position.y, 3, hole.size.y), Color("7a5634"))
		for k in 3:
			draw_rect(Rect2(hole.position.x + 6, hole.position.y + 4 + k * 8, 12, 2), Color("8f6640"))
