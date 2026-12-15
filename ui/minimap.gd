class_name Minimap
extends Control
## Minimapa domu (3 px na kafel). Wejścia parteru kolorowane wg wytrzymałości barykady,
## wrogowie na czerwono (wyblakli, gdy są na innym piętrze), gracz na biało.

const SCALE := 3.0
const MARGIN := 4

var _textures: Array[ImageTexture] = []
var _region := Rect2i()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var house := Game.inst.house
	_region = house.house_rect.grow(MARGIN)
	size = Vector2(_region.size) * SCALE
	for f in house.floor_count:
		var img := Image.create_empty(_region.size.x, _region.size.y, false, Image.FORMAT_RGBA8)
		for y in _region.size.y:
			for x in _region.size.x:
				var c := _region.position + Vector2i(x, y)
				img.set_pixel(x, y, _tile_color(house.tile(f, c)))
		_textures.append(ImageTexture.create_from_image(img))


func _tile_color(t: int) -> Color:
	match t:
		House.T.OUT:
			return Color("2d4a25")
		House.T.WALL:
			return Color("15131a")
		House.T.WINDOW:
			return Color("7fc8ff")
		House.T.DOOR:
			return Color("8b5a2b")
		House.T.STAIRS:
			return Color("e3c26b")
		House.T.STASH, House.T.TABLE:
			return Color("6b5040")
	return Color("8a7a68")


func _process(_delta: float) -> void:
	position = Vector2(get_viewport_rect().size.x - size.x - 14.0, 14.0)


func _to_map(p: Vector2) -> Vector2:
	var t := p / House.TILE - Vector2(_region.position)
	t = t.clamp(Vector2.ZERO, Vector2(_region.size) - Vector2(0.5, 0.5))
	return t * SCALE


func _draw() -> void:
	var game := Game.inst
	var house := game.house
	draw_rect(Rect2(Vector2(-6, -6), size + Vector2(12, 12)), Color(0.08, 0.06, 0.1, 0.8))
	draw_rect(Rect2(Vector2(-6, -6), size + Vector2(12, 12)), Color("5a4a66"), false, 2.0)
	draw_texture_rect(_textures[house.view_floor], Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.9))
	var blink := int(Time.get_ticks_msec() / 250) % 2 == 0
	for e in house.entrances:
		var col := Color.RED.lerp(Color.GREEN, e.hp_ratio())
		if not e.is_intact():
			col = Color.RED if blink else Color.BLACK
		var mp := Vector2(e.tile - _region.position) * SCALE
		draw_rect(Rect2(mp - Vector2(1, 1), Vector2(5, 5)), col)
	# w nocy wrogów nie widać na mapie – tylko alarmy przy wejściach
	for en: Enemy in game.enemies_root.get_children():
		if game.night.is_night():
			break
		var a := 1.0 if (en.outside or en.lvl == house.view_floor) else 0.35
		draw_rect(Rect2(_to_map(en.position) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 0.2, 0.2, a))
	if game.shopkeeper.present:
		draw_rect(Rect2(_to_map(game.shopkeeper.position) - Vector2(2, 2), Vector2(5, 5)), Color("e3c26b"))
	for mate: Player in game.players.values():
		if mate.is_local or mate.dead:
			continue
		var a := 1.0 if mate.lvl == house.view_floor else 0.45
		draw_rect(Rect2(_to_map(mate.global_position) - Vector2(2.5, 2.5), Vector2(5, 5)),
			Color(mate.palette["shirt"].lightened(0.3), a))
	draw_rect(Rect2(_to_map(game.player.global_position) - Vector2(2.5, 2.5), Vector2(5, 5)), Color.WHITE)
