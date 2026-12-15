class_name HumanoidArt
## Placeholder postaci ludzkiej w skali 32 px (ok. 22 x 42 px), obrysowany jak w Necesse.
## Używa go gracz, sklepikarz i podgląd w kreatorze postaci. Do podmiany na sprite'y.
##
## pal: kolory skin, shirt (góra), pants, hair, shoes oraz typy top_style, hair_style,
## pants_style (listy niżej); opcjonalnie hat (kapelusz sklepikarza).

const OUTLINE := Color("1e1b24")
## Koszula pod kurtką i kamizelką.
const INNER := Color("e8e4dc")

const TOP_STYLES := ["koszulka", "bluza", "kurtka", "kamizelka", "plaszcz"]
const HAIR_STYLES := ["krotkie", "dlugie", "kucyk", "irokez", "afro", "czapka", "lysy"]
const PANTS_STYLES := ["spodnie", "dresy", "szorty", "spodnica"]
const NAMES := {
	"koszulka": "Koszulka", "bluza": "Bluza z kapturem", "kurtka": "Kurtka", "kamizelka": "Kamizelka",
	"plaszcz": "Płaszcz", "krotkie": "Krótkie", "dlugie": "Długie", "kucyk": "Kucyk", "irokez": "Irokez",
	"afro": "Afro", "czapka": "Czapka", "lysy": "Łysy", "spodnie": "Długie spodnie", "dresy": "Dresy",
	"szorty": "Szorty", "spodnica": "Spódnica",
}


## phase: 0 = stoi, 1 / -1 = kolejne klatki chodu
static func draw(ci: CanvasItem, pal: Dictionary, facing: Vector2, phase: int, flash: bool) -> void:
	var skin: Color = Color.WHITE if flash else pal["skin"]
	var top: Color = Color.WHITE if flash else pal["shirt"]
	var pants: Color = Color.WHITE if flash else pal["pants"]
	var hair: Color = Color.WHITE if flash else pal["hair"]
	var shoes: Color = Color.WHITE if flash else pal["shoes"]
	var ts: String = pal.get("top_style", "kurtka")
	var back := facing.y < -0.5

	# cień
	ci.draw_rect(Rect2(-10, 4, 20, 6), Color(0, 0, 0, 0.3))
	_legs(ci, pal.get("pants_style", "spodnie"), pants, skin, shoes, phase)
	_arms(ci, ts, top, skin)
	_torso(ci, ts, top, back)
	_head(ci, pal.get("hair_style", "krotkie"), hair, skin, facing, back)

	if pal.has("hat"):
		var hat: Color = Color.WHITE if flash else pal["hat"]
		ci.draw_rect(Rect2(-11, -36, 22, 4).grow(1.0), OUTLINE)
		ci.draw_rect(Rect2(-11, -36, 22, 4), hat)
		ci.draw_rect(Rect2(-7, -43, 14, 7).grow(1.0), OUTLINE)
		ci.draw_rect(Rect2(-7, -43, 14, 7), hat)
		ci.draw_rect(Rect2(-7, -38, 14, 2), hat.darkened(0.35))


static func _legs(ci: CanvasItem, ps: String, pants: Color, skin: Color, shoes: Color, phase: int) -> void:
	var left_h := 9.0 - (3.0 if phase == 1 else 0.0)
	var right_h := 9.0 - (3.0 if phase == -1 else 0.0)
	var legs := [Rect2(-6, -4, 5, left_h), Rect2(1, -4, 5, right_h)]
	for leg: Rect2 in legs:
		ci.draw_rect(leg.grow(1.0), OUTLINE)
	for i in legs.size():
		var leg: Rect2 = legs[i]
		match ps:
			"szorty":
				ci.draw_rect(leg, skin)
				ci.draw_rect(Rect2(leg.position, Vector2(leg.size.x, 4)), pants)
			"spodnica":
				ci.draw_rect(leg, skin.darkened(0.08))
			_:
				ci.draw_rect(leg, pants)
				if ps == "dresy":
					var sx := leg.position.x if i == 0 else leg.end.x - 1.0
					ci.draw_rect(Rect2(sx, leg.position.y, 1, leg.size.y - 2.0), pants.lightened(0.65))
		ci.draw_rect(Rect2(leg.position.x, leg.end.y - 2.0, leg.size.x, 2), shoes)
	if ps == "spodnica":
		var skirt := Rect2(-8, -6, 16, 6)
		ci.draw_rect(skirt.grow(1.0), OUTLINE)
		ci.draw_rect(skirt, pants)
		ci.draw_rect(Rect2(-8, -2, 16, 2), pants.darkened(0.25))


static func _arms(ci: CanvasItem, ts: String, top: Color, skin: Color) -> void:
	var arms := [Rect2(-11, -17, 3, 10), Rect2(8, -17, 3, 10)]
	var long_sleeve := ts in ["bluza", "kurtka", "plaszcz"]
	for a: Rect2 in arms:
		ci.draw_rect(a.grow(1.0), OUTLINE)
	for a: Rect2 in arms:
		if long_sleeve:
			ci.draw_rect(a, top.darkened(0.15))
		else:
			ci.draw_rect(a, skin)
			ci.draw_rect(Rect2(a.position, Vector2(3, 4)), INNER if ts == "kamizelka" else top.darkened(0.15))
		ci.draw_rect(Rect2(a.position.x, a.end.y - 3.0, 3, 3), skin)


static func _torso(ci: CanvasItem, ts: String, top: Color, back: bool) -> void:
	var torso := Rect2(-8, -19, 16, 19 if ts == "plaszcz" else 15)
	ci.draw_rect(torso.grow(1.0), OUTLINE)
	if ts == "kamizelka" and not back:
		ci.draw_rect(torso, INNER)
		ci.draw_rect(Rect2(-8, -19, 6, 15), top)
		ci.draw_rect(Rect2(2, -19, 6, 15), top)
	else:
		ci.draw_rect(torso, top)
	ci.draw_rect(Rect2(4, -19, 4, torso.size.y), top.darkened(0.15))
	ci.draw_rect(Rect2(-8, -19, 16, 2), top.lightened(0.15))
	match ts:
		"koszulka":
			ci.draw_rect(Rect2(-8, -7, 16, 2), top.darkened(0.4))
		"bluza":
			if back:
				ci.draw_rect(Rect2(-7, -20, 14, 6), top.darkened(0.25))
			else:
				ci.draw_rect(Rect2(-8, -19, 16, 2), top.darkened(0.25))
				ci.draw_rect(Rect2(-5, -11, 10, 4), top.darkened(0.2))
				ci.draw_rect(Rect2(-3, -17, 1, 4), top.lightened(0.5))
				ci.draw_rect(Rect2(2, -17, 1, 4), top.lightened(0.5))
			ci.draw_rect(Rect2(-8, -6, 16, 2), top.darkened(0.3))
		"kurtka":
			if not back:
				ci.draw_rect(Rect2(-2, -19, 4, 13), INNER)
				ci.draw_rect(Rect2(-8, -19, 4, 3), top.darkened(0.3))
				ci.draw_rect(Rect2(4, -19, 4, 3), top.darkened(0.3))
			ci.draw_rect(Rect2(-8, -6, 16, 2), top.darkened(0.35))
		"kamizelka":
			if not back:
				ci.draw_rect(Rect2(-7, -11, 4, 2), top.darkened(0.3))
				ci.draw_rect(Rect2(3, -11, 4, 2), top.darkened(0.3))
		"plaszcz":
			ci.draw_rect(Rect2(-8, -9, 16, 2), top.darkened(0.45))
			if not back:
				ci.draw_rect(Rect2(-1, -7, 1, 7), OUTLINE)
				ci.draw_rect(Rect2(-3, -16, 1, 1), top.lightened(0.5))
				ci.draw_rect(Rect2(-3, -13, 1, 1), top.lightened(0.5))
			ci.draw_rect(Rect2(-8, -2, 16, 2), top.darkened(0.25))


static func _head(ci: CanvasItem, hs: String, hair: Color, skin: Color, facing: Vector2, back: bool) -> void:
	# ext: włosy wystające poza głowę (z obrysem), inner: włosy na głowie (bez obrysu)
	var ext: Array = []
	var inner: Array = []
	var short_front: Array = [Rect2(-8, -34, 16, 6), Rect2(-8, -29, 2, 6), Rect2(6, -29, 2, 6)]
	var full_back: Array = [Rect2(-8, -34, 16, 14)]
	match hs:
		"krotkie":
			inner = full_back if back else short_front
		"dlugie":
			if back:
				ext = [Rect2(-9, -34, 18, 17)]
			else:
				ext = [Rect2(-9, -30, 3, 12), Rect2(6, -30, 3, 12)]
				inner = [Rect2(-8, -34, 16, 6), Rect2(-8, -29, 2, 4), Rect2(6, -29, 2, 4)]
		"kucyk":
			inner = full_back if back else short_front
			if back:
				ext = [Rect2(-2, -22, 4, 9)]
			else:
				ext = [Rect2(-10, -31, 3, 7)] if facing.x < -0.3 else [Rect2(7, -31, 3, 7)]
		"irokez":
			ext = [Rect2(-2, -39, 4, 7)]
			inner = [Rect2(-2, -34, 4, 14)] if back else [Rect2(-2, -34, 4, 4)]
		"afro":
			ext = [Rect2(-11, -39, 22, 14)]
			inner = [Rect2(-8, -34, 16, 15)] if back else [Rect2(-8, -34, 16, 5), Rect2(-8, -29, 2, 5), Rect2(6, -29, 2, 5)]
		"czapka":
			ext = [Rect2(-9, -37, 18, 8), Rect2(-2, -40, 4, 3)]
			inner = [Rect2(-8, -34, 16, 8)] if back else []
	for r: Rect2 in ext:
		ci.draw_rect(r.grow(1.0), OUTLINE)
	ci.draw_rect(Rect2(-8, -34, 16, 16).grow(1.0), OUTLINE)
	for r: Rect2 in ext:
		ci.draw_rect(r, hair)
	if hs == "irokez" or hs == "lysy":
		# skóra na czubku głowy (bez włosów)
		ci.draw_rect(Rect2(-7, -33, 14, 3), skin.darkened(0.12 if hs == "irokez" else 0.0))
		if back:
			ci.draw_rect(Rect2(-7, -31, 14, 12), skin.darkened(0.12 if hs == "irokez" else 0.05))
	ci.draw_rect(Rect2(-7, -31, 14, 12), skin if not back else skin.darkened(0.05))
	ci.draw_rect(Rect2(3, -31, 4, 12), skin.darkened(0.08))
	for r: Rect2 in inner:
		ci.draw_rect(r, hair)
	if hs == "czapka":
		ci.draw_rect(Rect2(-9, -31, 18, 2), hair.darkened(0.3))
	if hs == "lysy" and not back:
		ci.draw_rect(Rect2(-4, -33, 3, 1), skin.lightened(0.25))
	if back:
		return
	var fx := 0.0 if absf(facing.x) < 0.3 else signf(facing.x) * 2.0
	ci.draw_rect(Rect2(-4 + fx, -26, 2, 3), OUTLINE)
	ci.draw_rect(Rect2(2 + fx, -26, 2, 3), OUTLINE)
	ci.draw_rect(Rect2(-6 + fx, -22, 2, 1), skin.darkened(0.15))


## Broń biała w ręku: dir = kierunek ostrza.
static func draw_melee(ci: CanvasItem, id: String, hand: Vector2, dir: Vector2) -> void:
	var perp := dir.orthogonal()
	if id == "axe":
		var end := hand + dir * 20.0
		ci.draw_line(hand - dir * 2.0, end, OUTLINE, 5.0)
		ci.draw_line(hand - dir * 2.0, end, Color("6b4a2f"), 3.0)
		ci.draw_line(end - dir * 3.0 - perp * 2.0, end - dir * 3.0 + perp * 8.0, OUTLINE, 9.0)
		ci.draw_line(end - dir * 3.0 - perp * 1.0, end - dir * 3.0 + perp * 7.0, Color("b8bcc6"), 6.0)
		ci.draw_line(end - dir * 1.0 + perp * 6.0, end - dir * 5.0 + perp * 6.0, Color("e8ecf4"), 2.0)
		return
	var tip := hand + dir * 24.0
	ci.draw_line(hand + dir * 2.0, tip, OUTLINE, 5.0)
	ci.draw_line(hand + dir * 3.0, tip - dir * 1.0, Color("d8dce6"), 3.0)
	ci.draw_line(hand + dir * 5.0, tip - dir * 3.0, Color("ffffff"), 1.0)
	ci.draw_line(hand + dir * 3.0 - perp * 4.0, hand + dir * 3.0 + perp * 4.0, OUTLINE, 4.0)
	ci.draw_line(hand + dir * 3.0 - perp * 3.0, hand + dir * 3.0 + perp * 3.0, Color("b08a3a"), 2.0)
	ci.draw_line(hand - dir * 2.0, hand + dir * 2.0, Color("4a3020"), 3.0)


## Dłoń, która trzyma broń: prawa przy celowaniu w prawo, lewa w lewo (koniec rękawa z _arms).
static func hand(aim: Vector2) -> Vector2:
	return Vector2(9.5 if aim.x >= 0.0 else -9.5, -8.5)


## Pięść zaciśnięta na rękojeści – rysowana na broni, żeby broń była w ręku.
static func draw_fist(ci: CanvasItem, pos: Vector2, skin: Color) -> void:
	var r := Rect2(pos - Vector2(2, 2), Vector2(4, 4))
	ci.draw_rect(r.grow(1.0), OUTLINE)
	ci.draw_rect(r, skin)
