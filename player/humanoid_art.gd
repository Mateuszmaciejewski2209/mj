class_name HumanoidArt
## Placeholder postaci ludzkiej w skali 32 px (ok. 22 x 42 px), obrysowany jak w Necesse.
## Używa go gracz i sklepikarz. Do podmiany na AnimatedSprite2D, gdy będą sprite'y.

const OUTLINE := Color("1e1b24")


## phase: 0 = stoi, 1 / -1 = kolejne klatki chodu
static func draw(ci: CanvasItem, pal: Dictionary, facing: Vector2, phase: int, flash: bool) -> void:
	var skin: Color = Color.WHITE if flash else pal["skin"]
	var shirt: Color = Color.WHITE if flash else pal["shirt"]
	var pants: Color = Color.WHITE if flash else pal["pants"]
	var hair: Color = Color.WHITE if flash else pal["hair"]
	var shoes: Color = Color.WHITE if flash else pal["shoes"]

	# cień
	ci.draw_rect(Rect2(-10, 4, 20, 6), Color(0, 0, 0, 0.3))

	# nogi
	var left_h := 9.0 - (3.0 if phase == 1 else 0.0)
	var right_h := 9.0 - (3.0 if phase == -1 else 0.0)
	var left := Rect2(-6, -4, 5, left_h)
	var right := Rect2(1, -4, 5, right_h)
	for leg in [left, right]:
		ci.draw_rect(leg.grow(1.0), OUTLINE)
		ci.draw_rect(leg, pants)
		ci.draw_rect(Rect2(leg.position.x, leg.end.y - 2.0, leg.size.x, 2), shoes)

	# ręce
	var arm_l := Rect2(-11, -17, 3, 10)
	var arm_r := Rect2(8, -17, 3, 10)
	for arm in [arm_l, arm_r]:
		ci.draw_rect(arm.grow(1.0), OUTLINE)
		ci.draw_rect(arm, shirt.darkened(0.15))
		ci.draw_rect(Rect2(arm.position.x, arm.end.y - 3.0, 3, 3), skin)

	# tułów
	var torso := Rect2(-8, -19, 16, 15)
	ci.draw_rect(torso.grow(1.0), OUTLINE)
	ci.draw_rect(torso, shirt)
	ci.draw_rect(Rect2(4, -19, 4, 15), shirt.darkened(0.15))
	ci.draw_rect(Rect2(-8, -19, 16, 2), shirt.lightened(0.15))
	ci.draw_rect(Rect2(-8, -7, 16, 2), shirt.darkened(0.4))

	# głowa
	var head := Rect2(-7, -31, 14, 12)
	ci.draw_rect(Rect2(-8, -34, 16, 16).grow(1.0), OUTLINE)
	ci.draw_rect(head, skin)
	ci.draw_rect(Rect2(3, -31, 4, 12), skin.darkened(0.08))
	if facing.y < -0.5:
		ci.draw_rect(Rect2(-8, -34, 16, 14), hair)
	else:
		ci.draw_rect(Rect2(-8, -34, 16, 6), hair)
		ci.draw_rect(Rect2(-8, -29, 2, 6), hair)
		ci.draw_rect(Rect2(6, -29, 2, 6), hair)
		var fx := 0.0 if absf(facing.x) < 0.3 else signf(facing.x) * 2.0
		ci.draw_rect(Rect2(-4 + fx, -26, 2, 3), OUTLINE)
		ci.draw_rect(Rect2(2 + fx, -26, 2, 3), OUTLINE)
		ci.draw_rect(Rect2(-6 + fx, -22, 2, 1), skin.darkened(0.15))

	if pal.has("hat"):
		var hat: Color = Color.WHITE if flash else pal["hat"]
		ci.draw_rect(Rect2(-11, -36, 22, 4).grow(1.0), OUTLINE)
		ci.draw_rect(Rect2(-11, -36, 22, 4), hat)
		ci.draw_rect(Rect2(-7, -43, 14, 7).grow(1.0), OUTLINE)
		ci.draw_rect(Rect2(-7, -43, 14, 7), hat)
		ci.draw_rect(Rect2(-7, -38, 14, 2), hat.darkened(0.35))
