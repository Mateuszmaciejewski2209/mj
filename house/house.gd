class_name House
extends Node2D
## Dom zbudowany z HouseLayout: siatka kafli dla każdego piętra, kolizje gracza,
## nawigacja wrogów (AStarGrid2D), barykady (Entrance) i schowki (Stash).
## Sam węzeł rysuje podwórko, a każde piętro rysuje FloorView + FloorOverlay.

enum T { OUT, FLOOR, WALL, WINDOW, DOOR, STAIRS, STASH, TABLE }

const TILE := 32
const WINDOW_BASE_HP := 20.0
const DOOR_BASE_HP := 80.0
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const DIRS8: Array[Vector2i] = [
	Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT,
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]

var w: int = HouseLayout.MAP_W
var h: int = HouseLayout.MAP_H
var floor_count := 0
var house_rect := Rect2i()
var grids: Array[PackedByteArray] = []
var astars: Array[AStarGrid2D] = []
var entrances: Array[Entrance] = []
var entrance_at: Dictionary = {}
var stashes: Array[Stash] = []
var stairs_tiles: Array = []
var loose_spots: Array[Dictionary] = []
var player_start_tile := Vector2i.ZERO
var shop_tile := Vector2i.ZERO
var nav_version := 0
var view_floor := 0

var _views: Array[FloorView] = []
var _overlays: Array[FloorOverlay] = []


func build() -> void:
	var rows0: Array = HouseLayout.FLOORS[0]
	house_rect = Rect2i(HouseLayout.HOUSE_OFFSET, Vector2i((rows0[0] as String).length(), rows0.size()))
	floor_count = HouseLayout.FLOORS.size()
	for f in floor_count:
		_parse_floor(f, HouseLayout.FLOORS[f])
	_find_entrances()
	for f in floor_count:
		_build_collision(f)
		_build_nav(f)
		var view := FloorView.new()
		view.setup(self, f)
		add_child(view)
		_views.append(view)
		var overlay := FloorOverlay.new()
		overlay.setup(self, f)
		add_child(overlay)
		_overlays.append(overlay)
	set_view_floor(0)
	queue_redraw()


# --- budowanie -----------------------------------------------------------------

func _parse_floor(f: int, rows: Array) -> void:
	var g := PackedByteArray()
	g.resize(w * h)
	g.fill(T.OUT)
	var stairs: Array[Vector2i] = []
	for ry in rows.size():
		var row: String = rows[ry]
		if row.length() != house_rect.size.x:
			push_error("HouseLayout: piętro %d, wiersz %d ma długość %d" % [f, ry, row.length()])
		for rx in row.length():
			var c := Vector2i(rx, ry) + house_rect.position
			var ch := row[rx]
			var t: int = T.FLOOR
			match ch:
				"#": t = T.WALL
				"W": t = T.WINDOW
				"D": t = T.DOOR
				"S": t = T.STAIRS
				"T": t = T.TABLE
				"C": t = T.STASH
			g[c.y * w + c.x] = t
			match ch:
				"C": stashes.append(Stash.new(f, c))
				"S": stairs.append(c)
				"L": loose_spots.append({"lvl": f, "tile": c})
				"P": player_start_tile = c
				"K": shop_tile = c
	grids.append(g)
	stairs_tiles.append(stairs)


func _find_entrances() -> void:
	for y in range(house_rect.position.y, house_rect.end.y):
		for x in range(house_rect.position.x, house_rect.end.x):
			var c := Vector2i(x, y)
			var t := tile(0, c)
			if t != T.WINDOW and t != T.DOOR:
				continue
			var e := Entrance.new()
			e.tile = c
			e.kind = Entrance.Kind.DOOR if t == T.DOOR else Entrance.Kind.WINDOW
			for d in DIRS:
				var n := tile(0, c + d)
				if n == T.OUT:
					e.outside_tile = c + d
				elif n == T.FLOOR or n == T.STAIRS:
					e.inside_tile = c + d
			e.setup(DOOR_BASE_HP if t == T.DOOR else WINDOW_BASE_HP)
			e.label = _side_name(c)
			entrances.append(e)
			entrance_at[c] = e


func _side_name(c: Vector2i) -> String:
	if c.y == house_rect.position.y:
		return "północ"
	if c.y == house_rect.end.y - 1:
		return "południe"
	if c.x == house_rect.position.x:
		return "zachód"
	return "wschód"


func _player_solid(t: int) -> bool:
	return t == T.WALL or t == T.WINDOW or t == T.DOOR or t == T.STASH or t == T.TABLE


func _build_collision(f: int) -> void:
	var body := StaticBody2D.new()
	body.name = "Collision%d" % f
	body.collision_layer = 1 << f
	body.collision_mask = 0
	add_child(body)
	for y in h:
		var x := 0
		while x < w:
			if not _player_solid(tile(f, Vector2i(x, y))):
				x += 1
				continue
			var start := x
			while x < w and _player_solid(tile(f, Vector2i(x, y))):
				x += 1
			var shape := RectangleShape2D.new()
			shape.size = Vector2((x - start) * TILE, TILE)
			var cs := CollisionShape2D.new()
			cs.shape = shape
			cs.position = Vector2(start * TILE + (x - start) * TILE * 0.5, y * TILE + TILE * 0.5)
			body.add_child(cs)


func _build_nav(f: int) -> void:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, w, h)
	a.cell_size = Vector2(TILE, TILE)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if _enemy_solid(f, c):
				a.set_point_solid(c, true)
	astars.append(a)


func _enemy_solid(f: int, c: Vector2i) -> bool:
	var t := tile(f, c)
	match t:
		T.FLOOR, T.STAIRS:
			return false
		T.OUT:
			return f != 0
		T.WINDOW, T.DOOR:
			if f != 0:
				return true
			var e: Entrance = entrance_at.get(c)
			return e == null or e.is_intact()
	return true


# --- zapytania ---------------------------------------------------------------

func tile(f: int, c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return T.WALL
	return grids[f][c.y * w + c.x]


func world_to_tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func tile_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * TILE + TILE * 0.5, c.y * TILE + TILE * 0.5)


func map_size_px() -> Vector2:
	return Vector2(w * TILE, h * TILE)


func is_outside(p: Vector2) -> bool:
	return tile(0, world_to_tile(p)) == T.OUT


func is_sealed() -> bool:
	for e in entrances:
		if not e.is_intact():
			return false
	return true


func enemy_can_stand(f: int, p: Vector2) -> bool:
	var c := world_to_tile(p)
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return false
	return not astars[f].is_point_solid(c)


func blocks_bullet(f: int, c: Vector2i) -> bool:
	var t := tile(f, c)
	if t == T.WALL:
		return true
	if t == T.DOOR:
		var e: Entrance = entrance_at.get(c)
		return e != null and e.is_intact()
	return false


func has_los(f: int, a: Vector2, b: Vector2) -> bool:
	var steps := int(ceil(a.distance_to(b) / (TILE * 0.25)))
	for i in range(1, steps):
		if blocks_bullet(f, world_to_tile(a.lerp(b, float(i) / steps))):
			return false
	return true


func find_path(f: int, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	var a := astars[f]
	if not a.is_in_boundsv(from) or not a.is_in_boundsv(to) or a.is_point_solid(to):
		return empty
	if a.is_point_solid(from):
		for d in DIRS8:
			if a.is_in_boundsv(from + d) and not a.is_point_solid(from + d):
				return a.get_id_path(from + d, to)
		return empty
	return a.get_id_path(from, to)


func nearest_stairs(f: int, p: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := INF
	for c: Vector2i in stairs_tiles[f]:
		var d := p.distance_squared_to(tile_center(c))
		if d < best_d:
			best_d = d
			best = c
	return best


func pick_siege_entrance(p: Vector2) -> Entrance:
	var options: Array = []
	for e in entrances:
		if e.is_intact():
			options.append([p.distance_squared_to(tile_center(e.outside_tile)), e])
	if options.is_empty():
		return null
	options.sort_custom(func(a, b): return a[0] < b[0])
	if options.size() > 1 and randf() < 0.3:
		return options[1][1]
	return options[0][1]


func free_tiles_around(f: int, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS8:
		if tile(f, c + d) == T.FLOOR:
			out.append(c + d)
	return out


# --- zmiany stanu --------------------------------------------------------------

func damage_entrance(e: Entrance, amount: float) -> void:
	var was_intact := e.is_intact()
	e.damage(amount)
	e.last_hit = Time.get_ticks_msec() / 1000.0
	if was_intact and not e.is_intact():
		Game.inst.on_entrance_broken(e)
	_refresh_entrance(e)


func add_plank(e: Entrance, hp_value: float) -> void:
	e.add_plank(hp_value)
	_refresh_entrance(e)


## Klient coopa: stan wejścia z migawki hosta.
func set_entrance_state(e: Entrance, base_left: float, planks: Array[float]) -> void:
	var before := e.total_hp()
	var was_intact := e.is_intact()
	e.base_left = base_left
	e.plank_hp = planks
	if e.total_hp() < before - 0.05:
		e.last_hit = Time.get_ticks_msec() / 1000.0
	if was_intact and not e.is_intact():
		Game.inst.on_entrance_broken(e)
	_refresh_entrance(e)


func stash_changed(s: Stash) -> void:
	_overlays[s.lvl].queue_redraw()


func _refresh_entrance(e: Entrance) -> void:
	var solid := e.is_intact()
	if astars[0].is_point_solid(e.tile) != solid:
		astars[0].set_point_solid(e.tile, solid)
		nav_version += 1
	_overlays[0].queue_redraw()


func set_view_floor(f: int) -> void:
	view_floor = f
	for i in _views.size():
		_views[i].visible = i == f
		_overlays[i].visible = i == f


# --- rysowanie podwórka ------------------------------------------------------

func _draw() -> void:
	var grass := Color("4f8c3c")
	var grass2 := Color("57963f")
	var blade := Color("3d7431")
	var blade_light := Color("6db04e")
	var path := Color("a08058")
	var path_dark := Color("86694a")
	var path_light := Color("b59468")
	draw_rect(Rect2(Vector2.ZERO, map_size_px()), grass)
	var paths := _path_tiles()
	for y in h:
		for x in w:
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			var n := absi(hash(Vector2i(x, y)))
			if paths.has(Vector2i(x, y)):
				draw_rect(r, path)
				draw_rect(Rect2(r.position + Vector2(4 + n % 9, 7), Vector2(5, 3)), path_dark)
				draw_rect(Rect2(r.position + Vector2(17, 19 + n % 7), Vector2(6, 3)), path_dark)
				draw_rect(Rect2(r.position + Vector2(11, 3 + n % 10), Vector2(4, 2)), path_light)
				continue
			if n % 3 == 0:
				draw_rect(r, grass2)
			if n % 4 == 0:
				_tuft(r.position + Vector2(n % 20 + 4, (n / 20) % 18 + 8), blade, blade_light)
			if n % 9 == 0:
				_tuft(r.position + Vector2((n / 7) % 20 + 4, (n / 29) % 18 + 8), blade, blade_light)
			if n % 23 == 0:
				_flower(r.position + Vector2((n / 11) % 20 + 6, (n / 13) % 20 + 6), Color("f4e9a1") if n % 2 == 0 else Color("f0a6c8"))
	# płot wokół działki
	var fence := Color("7a5533")
	var fence_dark := Color("4e3520")
	var size := map_size_px()
	for rail in [Rect2(4, 10, size.x - 8, 3), Rect2(4, size.y - 14, size.x - 8, 3)]:
		draw_rect(rail.grow(1.0), fence_dark)
		draw_rect(rail, fence)
	for rail in [Rect2(10, 4, 3, size.y - 8), Rect2(size.x - 14, 4, 3, size.y - 8)]:
		draw_rect(rail.grow(1.0), fence_dark)
		draw_rect(rail, fence)
	for x in range(0, int(size.x), TILE):
		for py in [6.0, size.y - 18.0]:
			draw_rect(Rect2(x + 12, py - 1, 6, 12), fence_dark)
			draw_rect(Rect2(x + 13, py, 4, 10), fence)
	# cień domu
	var hr := Rect2(Vector2(house_rect.position * TILE), Vector2(house_rect.size * TILE))
	draw_rect(Rect2(hr.position + Vector2(8, hr.size.y), Vector2(hr.size.x, 8)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(hr.position + Vector2(hr.size.x, 8), Vector2(8, hr.size.y)), Color(0, 0, 0, 0.25))


func _tuft(p: Vector2, dark: Color, light: Color) -> void:
	draw_rect(Rect2(p + Vector2(0, -4), Vector2(2, 5)), dark)
	draw_rect(Rect2(p + Vector2(3, -7), Vector2(2, 8)), dark)
	draw_rect(Rect2(p + Vector2(6, -3), Vector2(2, 4)), dark)
	draw_rect(Rect2(p + Vector2(3, -7), Vector2(1, 3)), light)


func _flower(p: Vector2, col: Color) -> void:
	draw_rect(Rect2(p + Vector2(1, 4), Vector2(1, 4)), Color("3d7431"))
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(3, 3)), col)
	draw_rect(Rect2(p + Vector2(-2, 2), Vector2(2, 1)), col)
	draw_rect(Rect2(p + Vector2(3, 2), Vector2(2, 1)), col)
	draw_rect(Rect2(p + Vector2(1, 2), Vector2(1, 1)), Color("e8b030"))


func _path_tiles() -> Dictionary:
	var out := {}
	for e in entrances:
		if not e.is_door():
			continue
		var d := e.outside_tile - e.tile
		var c := e.outside_tile
		while c.x >= 0 and c.y >= 0 and c.x < w and c.y < h:
			out[c] = true
			c += d
	return out
