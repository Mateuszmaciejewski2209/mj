class_name StairsMarker
extends Node2D
## Oznaczenie schodów i drabin na oglądanym piętrze: pulsująca złota ramka, podskakująca
## strzałka z nazwą piętra docelowego, a gdy schody są poza ekranem – strzałka przy krawędzi
## ekranu wskazująca najbliższe. Rysowane nad ciemnością nocy, więc widać je też w nocy.

const GOLD := Color("ffd45a")
const OUTLINE := Color("1e1b24")

var house: House
var _t := 0.0


func _ready() -> void:
	z_index = 46


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var game := Game.inst
	if game == null or game.player == null or house.stair_groups.is_empty():
		return
	var f := house.view_floor
	var groups: Array = house.stair_groups[f]
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	var font := ThemeDB.fallback_font
	var word := "Drabina" if house.barn else "Schody"
	for g: Dictionary in groups:
		var r := _px(g["rect"])
		draw_rect(r.grow(3.0), Color(OUTLINE, 0.55), false, 2.0)
		draw_rect(r.grow(1.0), Color(GOLD, 0.35 + 0.45 * pulse), false, 2.0)
		var up: bool = g["up"]
		var bob := roundf(sin(_t * 4.0) * 3.0)
		var tip := Vector2(r.get_center().x, r.position.y - 12.0 + bob)
		_arrow(tip, Vector2.UP if up else Vector2.DOWN, 9.0)
		var label := "%s %s" % ["↑" if up else "↓", house.stairs_target_name(f, up)]
		draw_string_outline(font, tip + Vector2(-60, -14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, 4, Color(0, 0, 0, 0.9))
		draw_string(font, tip + Vector2(-60, -14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, GOLD)
	_draw_offscreen(groups, word)


## Strzałka przy krawędzi ekranu do najbliższych schodów, gdy nie widać ich na ekranie.
func _draw_offscreen(groups: Array, word: String) -> void:
	var p := Game.inst.player
	if p.lvl != house.view_floor or groups.is_empty():
		return
	var best: Dictionary = {}
	var best_d := INF
	for g: Dictionary in groups:
		var d := _px(g["rect"]).get_center().distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = g
	# liczymy na ekranie, żeby strzałka omijała HUD (panel u góry, podpowiedzi na dole)
	var xf := get_viewport().get_canvas_transform()
	var screen := get_viewport_rect()
	var target_s := xf * _px(best["rect"]).get_center()
	if screen.grow(-8.0).has_point(target_s):
		return
	var s := screen.size
	var inner := Rect2(s.x * 0.04, s.y * 0.26, s.x * 0.92, s.y * 0.62)
	var from := inner.get_center()
	var dir := (target_s - from).normalized()
	# punkt na krawędzi bezpiecznego prostokąta w kierunku celu
	var tx := INF if is_zero_approx(dir.x) else ((inner.end.x if dir.x > 0.0 else inner.position.x) - from.x) / dir.x
	var ty := INF if is_zero_approx(dir.y) else ((inner.end.y if dir.y > 0.0 else inner.position.y) - from.y) / dir.y
	var pos := xf.affine_inverse() * (from + dir * minf(tx, ty))
	var a := 0.65 + 0.35 * sin(_t * 4.0)
	_arrow(pos + dir * 4.0, dir, 10.0, a)
	var up: bool = best["up"]
	var label := "%s %s" % [word, "↑" if up else "↓"]
	var lp := pos - dir * 28.0 + Vector2(-50, 4)
	draw_string_outline(ThemeDB.fallback_font, lp, label, HORIZONTAL_ALIGNMENT_CENTER, 100, 11, 4, Color(0, 0, 0, a))
	draw_string(ThemeDB.fallback_font, lp, label, HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(GOLD, a))


func _arrow(tip: Vector2, dir: Vector2, s: float, alpha := 1.0) -> void:
	var side := dir.orthogonal()
	var base := tip - dir * s * 1.4
	var pts := PackedVector2Array([tip, base + side * s, base + side * s * 0.4, base - dir * s * 0.8 + side * s * 0.4,
		base - dir * s * 0.8 - side * s * 0.4, base - side * s * 0.4, base - side * s])
	var outline := PackedVector2Array(pts)
	outline.append(tip)
	draw_polyline(outline, Color(OUTLINE, alpha), 4.0)
	draw_colored_polygon(pts, Color(GOLD, alpha))


func _px(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position * House.TILE), Vector2(r.size * House.TILE))
