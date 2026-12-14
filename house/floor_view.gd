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
	# parter: schody w górę (jaśniej u góry), piętro: w dół (ciemniej u dołu)
	var going_up := lvl == 0
	for step in 8:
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


func _draw_table(r: Rect2, c: Vector2i) -> void:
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
