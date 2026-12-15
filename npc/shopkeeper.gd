class_name Shopkeeper
extends Node2D
## Sklepikarz pojawia się na parterze w przerwie między falami.

const PALETTE := {
	"skin": Color("e8b88f"), "shirt": Color("3e7d5a"), "pants": Color("4a3a2e"),
	"hair": Color("8a8a8a"), "shoes": Color("2e241c"), "hat": Color("5a3d2a"),
}

var present := false
var _t := 0.0


func arrive() -> void:
	present = true
	Game.inst.puff(position, Color("e3c26b"), 12)


func leave() -> void:
	present = false
	visible = false


func _process(delta: float) -> void:
	_t += delta
	visible = present and Game.inst.house.view_floor == 0
	if visible:
		queue_redraw()


func _draw() -> void:
	if Sprites.tex("postacie/sklepikarz"):
		draw_rect(Rect2(-12, 2, 24, 6), Color(0, 0, 0, 0.3))
		# lekkie "oddychanie": co chwilę podskok o 1 px
		Sprites.draw_feet(self, "postacie/sklepikarz", Vector2(0, 5 - (1 if sin(_t * 2.5) > 0.6 else 0)))
	else:
		# worek z towarem
		draw_rect(Rect2(8, -14, 12, 14).grow(1.0), HumanoidArt.OUTLINE)
		draw_rect(Rect2(8, -14, 12, 14), Color("c29a5b"))
		draw_rect(Rect2(8, -14, 12, 3), Color("a27c45"))
		HumanoidArt.draw(self, PALETTE, Vector2.DOWN, 0, false)
	# dymek z "$"
	var by := -66.0 + roundf(sin(_t * 3.0) * 2.0)
	draw_rect(Rect2(-10, by, 20, 17).grow(1.0), HumanoidArt.OUTLINE)
	draw_rect(Rect2(-10, by, 20, 17), Color("fff6d8"))
	draw_rect(Rect2(-2, by + 17, 4, 4), Color("fff6d8"))
	draw_string(ThemeDB.fallback_font, Vector2(-10, by + 14), "$", HORIZONTAL_ALIGNMENT_CENTER, 20, 16, Color("3e7d5a"))
