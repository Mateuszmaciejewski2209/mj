class_name Sprites
## Grafiki pixel art (styl Metal Slug) z res://art/sprites/<kategoria>/<nazwa>.png.
## Sprite'y są zapisane w docelowym rozmiarze gry (1:1, kafel = 32 px), rysujemy je bez skalowania.
## Każda funkcja zwraca false, gdy pliku nie ma – wtedy kod rysuje stary placeholder,
## więc brak grafiki nigdy nie psuje gry.

const DIR := "res://art/sprites/"

## Wrogowie: plik sprite'a dla rodzaju z EnemyTypes.
const ENEMY := {
	"light": "wrogowie/ork_lekki", "medium": "wrogowie/ork_sredni", "heavy": "wrogowie/ork_ciezki",
	"brute": "wrogowie/boss_niszczyciel", "brood": "wrogowie/boss_matka_roju",
}
## Warianty zwykłych orków: każdy wróg dostaje jeden z nich wg net_id (w coopie wszyscy
## widzą tego samego). Brakujące pliki są pomijane; gdy nie ma żadnego – sprite z ENEMY.
const ENEMY_VARIANTS := {
	"light": ["orki/lekki_lucznik", "orki/lekki_zwiadowca", "orki/lekki_oszczepnik", "orki/lekki_procarz"],
	"medium": ["orki/sredni_miecz_tarcza", "orki/sredni_topor", "orki/sredni_bulawa", "orki/sredni_wlocznia"],
	"heavy": ["orki/ciezki_tarcza_mlot", "orki/ciezki_topor", "orki/ciezki_maczuga", "orki/ciezki_tasak"],
}
## Oczy na sprite'ach wrogów (świecą w nocy): (środek x, wysokość y, połowa rozstawu x),
## ułamki szerokości/wysokości sprite'a, liczone od lewego górnego rogu. Klucz: ścieżka sprite'a.
const EYES := {
	"wrogowie/ork_lekki": Vector3(0.50, 0.07, 0.08), "wrogowie/ork_sredni": Vector3(0.52, 0.12, 0.06),
	"wrogowie/ork_ciezki": Vector3(0.48, 0.08, 0.07), "wrogowie/boss_niszczyciel": Vector3(0.58, 0.23, 0.04),
	"wrogowie/boss_matka_roju": Vector3(0.52, 0.19, 0.07),
	"orki/lekki_lucznik": Vector3(0.58, 0.17, 0.07), "orki/lekki_zwiadowca": Vector3(0.50, 0.20, 0.08),
	"orki/lekki_oszczepnik": Vector3(0.52, 0.14, 0.08), "orki/lekki_procarz": Vector3(0.50, 0.08, 0.08),
	"orki/sredni_miecz_tarcza": Vector3(0.43, 0.10, 0.06), "orki/sredni_topor": Vector3(0.52, 0.14, 0.05),
	"orki/sredni_bulawa": Vector3(0.50, 0.13, 0.08), "orki/sredni_wlocznia": Vector3(0.47, 0.24, 0.05),
	"orki/ciezki_tarcza_mlot": Vector3(0.48, 0.08, 0.06), "orki/ciezki_topor": Vector3(0.58, 0.37, 0.05),
	"orki/ciezki_maczuga": Vector3(0.52, 0.07, 0.06), "orki/ciezki_tasak": Vector3(0.35, 0.21, 0.04),
}
## Łupy: rodzaj (Pickup.kind albo id bonusu z Loot.BONUSES) -> sprite.
const LOOT := {
	"deski": "lupy/deski", "amunicja": "lupy/amunicja", "zlom": "lupy/zlom", "apteczka": "lupy/apteczka",
	"gwozdzie": "lupy/gwozdzie", "lornetka": "lupy/lornetka", "kawa": "lupy/kawa",
	"rekawice": "lupy/rekawice", "magazynek": "lupy/magazynek", "kamizelka": "lupy/kamizelka",
	"bateria": "lupy/bateria", "helm": "lupy/helm",
}
## Bronie w ręku. Każda grafika jest narysowana inaczej, więc zapisujemy (w pikselach tekstury):
## fwd – w którą stronę na obrazku patrzy lufa/ostrze, grip – gdzie trzyma ręka,
## tip – wylot lufy albo czubek ostrza (tam rysujemy błysk wystrzału).
const WEAPON := {
	"pistol": {"path": "bronie/pistolet", "fwd": Vector2.LEFT, "grip": Vector2(13.5, 6.5), "tip": Vector2(0, 1)},
	"shotgun": {"path": "bronie/strzelba", "fwd": Vector2.RIGHT, "grip": Vector2(6.5, 5.5), "tip": Vector2(18, 1.5)},
	"rifle": {"path": "bronie/karabin", "fwd": Vector2.RIGHT, "grip": Vector2(7.5, 8.5), "tip": Vector2(19, 7)},
	"sword": {"path": "bronie/miecz", "fwd": Vector2.DOWN, "grip": Vector2(4, 4), "tip": Vector2(4, 25)},
	"axe": {"path": "bronie/topor", "fwd": Vector2.UP, "grip": Vector2(4.5, 20), "tip": Vector2(5, 1)},
}

## Bohater: przód i tył. hand – dłoń, w której trzyma broń (piksele tekstury, prawa ręka
## na obrazku; przy celowaniu w lewo sprite jest odbity), skin – piksel skóry (kolor pięści na broni).
const HERO := {
	"front": {"path": "postacie/bohater_przod", "hand": Vector2(11.5, 19.5), "skin": Vector2i(1, 19)},
	"back": {"path": "postacie/bohater_tyl", "hand": Vector2(14.5, 23.5), "skin": Vector2i(9, 5)},
}
## Stopy bohatera są tyle pikseli pod środkiem postaci (jak w starym rysunku kodem).
const HERO_FEET := 6.0
## Nogi na sprite'ach postaci: dolna część obrazka (ułamek wysokości), animowana osobno.
const LEGS_FROM := 0.74

static var _cache := {}
static var _variants := {}


## Sprite wroga danego rodzaju; variant_seed (np. net_id) wybiera wariant orka.
static func enemy_path(kind: String, variant_seed: int) -> String:
	if not _variants.has(kind):
		var ok: Array[String] = []
		for v: String in ENEMY_VARIANTS.get(kind, []):
			if tex(v):
				ok.append(v)
		_variants[kind] = ok
	var list: Array[String] = _variants[kind]
	if list.is_empty():
		return ENEMY.get(kind, "")
	return list[absi(variant_seed * 7919 + 13) % list.size()]


## Poza chodu postaci ze sprite'a (wspólna dla graczy i wrogów): step – faza kroku liczona
## z przebytej drogi, walk – jak bardzo idzie (0..1), anim – czas (oddech w miejscu).
## body – przesunięcie tułowia, legs – uniesienie lewej (x) i prawej (y) nogi.
static func walk_pose(h: float, step: float, walk: float, anim: float) -> Dictionary:
	var lift := maxf(1.0, roundf(h / 16.0))
	var s := sin(step * PI)
	var legs := Vector2(roundf(maxf(0.0, s) * lift * walk), roundf(maxf(0.0, -s) * lift * walk))
	# w kroku tułów lekko w górę i na bok (przenosi ciężar); w miejscu – powolny oddech
	var breath := roundf((0.5 + 0.5 * sin(anim * 2.6)) * (1.0 - walk))
	var body := Vector2(roundf(-s * walk * lift * 0.5), -roundf(absf(s) * walk * lift * 0.5) - breath)
	return {"body": body, "legs": legs}


## Postać z jednego obrazka animowana po kawałku: nogi (lewa/prawa połowa dołu) unoszą się
## na zmianę, tułów na wierzchu zachodzi 2 px na nogi (przy podskoku nie ma szpary).
## Stopy stoją w origin; scale.x < 0 odbija postać; base – transformacja nadrzędna (np. powiększenie).
static func draw_walker(ci: CanvasItem, t: Texture2D, origin: Vector2, scale: Vector2, body: Vector2,
		legs: Vector2, mod := Color.WHITE, base := Transform2D.IDENTITY) -> void:
	var w := t.get_size().x
	var h := t.get_size().y
	var x0 := -floorf(w * 0.5)
	var split := roundf(h * LEGS_FROM)
	var half := floorf(w * 0.5)
	var lh := h - split
	ci.draw_set_transform_matrix(base * Transform2D(0.0, scale, 0.0, origin))
	ci.draw_texture_rect_region(t, Rect2(x0, split - h - legs.x, half, lh), Rect2(0, split, half, lh), mod)
	ci.draw_texture_rect_region(t, Rect2(x0 + half, split - h - legs.y, w - half, lh), Rect2(half, split, w - half, lh), mod)
	ci.draw_texture_rect_region(t, Rect2(Vector2(x0, -h) + body, Vector2(w, split + 2.0)), Rect2(0, 0, w, split + 2.0), mod)
	ci.draw_set_transform_matrix(base)


## Miękki cień (elipsa) pod stopami.
static func draw_shadow(ci: CanvasItem, at: Vector2, radius: float, alpha := 0.3, base := Transform2D.IDENTITY) -> void:
	ci.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(1.0, 0.32), 0.0, at))
	ci.draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, alpha))
	ci.draw_set_transform_matrix(base)


## Bohater: przód albo tył (gdy idzie w górę). Zwraca słownik z teksturą i punktami albo {}.
static func hero(back: bool) -> Dictionary:
	var key := "#bohater_" + ("tyl" if back else "przod")
	if _cache.has(key):
		return _cache[key]
	var d: Dictionary = HERO["back" if back else "front"]
	var t := unshadowed(d["path"])
	var out := {}
	if t:
		var img := t.get_image()
		var sk: Vector2i = d["skin"]
		out = {"tex": t, "hand": d["hand"], "skin": img.get_pixel(sk.x, sk.y) if img else Color("e0ac7e")}
	_cache[key] = out
	return out


## Dłoń bohatera (lokalnie, względem środka postaci) dla danej pozy: prawa dłoń na obrazku,
## po stronie celowania (sprite odbity przy celowaniu w lewo).
static func hero_hand(h: Dictionary, flip: bool, body: Vector2) -> Vector2:
	var t: Texture2D = h["tex"]
	var p: Vector2 = h["hand"]
	var local := Vector2(-floorf(t.get_size().x * 0.5) + p.x, -t.get_size().y + p.y) + body
	return Vector2(-local.x if flip else local.x, local.y + HERO_FEET)


## Tekstura albo null (wynik zapamiętujemy, także brak pliku).
static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var full := DIR + path + ".png"
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_cache[path] = t
	return t


## Sprite bez cienia wtopionego w obrazek (szare piksele w dolnych rzędach). Postacie animujemy
## po kawałku (nogi osobno), więc taki cień skakałby razem z nogami – rysujemy własny pod spodem.
static func unshadowed(path: String) -> Texture2D:
	var key := path + "#bez_cienia"
	if _cache.has(key):
		return _cache[key]
	var t := tex(path)
	var out: Texture2D = t
	var img := t.get_image() if t else null
	if img:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var h := img.get_height()
		for y in range(h - maxi(6, ceili(h * 0.15)), h):
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0 and c.s < 0.14 and c.v > 0.3 and c.v < 0.72:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
		out = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


## Kafel 32x32 (albo dowolny prostokąt). flip_seed != 0 losowo odbija kafel w poziomie,
## żeby powtarzalna tekstura (podłoga, trawa) nie układała się w widoczną siatkę.
static func draw_tile(ci: CanvasItem, path: String, rect: Rect2, flip_seed := 0, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	var r := rect
	if flip_seed != 0 and absi(flip_seed) % 2 == 1:
		# ujemna szerokość = odbicie w miejscu (Godot nie przesuwa prostokąta)
		r = Rect2(rect.position, Vector2(-rect.size.x, rect.size.y))
	ci.draw_texture_rect(t, r, false, mod)
	return true


## Fragment tekstury kafla rozciągnięty na prostokąt (np. sam front ściany).
static func draw_tile_part(ci: CanvasItem, path: String, rect: Rect2, src: Rect2, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	ci.draw_texture_rect_region(t, rect, src, mod)
	return true


## Sprite postaci/obiektu: dół na środku stoi w punkcie feet (1:1), flip = odbicie w poziomie.
static func draw_feet(ci: CanvasItem, path: String, feet: Vector2, flip := false, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	var s := t.get_size()
	var pos := (feet - Vector2(s.x * 0.5, s.y)).round()
	var r := Rect2(pos, s)
	if flip:
		r = Rect2(pos, Vector2(-s.x, s.y))
	ci.draw_texture_rect(t, r, false, mod)
	return true


## Sprite wyśrodkowany w punkcie (łupy, przedmioty).
static func draw_centered(ci: CanvasItem, path: String, center: Vector2, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	ci.draw_texture(t, (center - t.get_size() * 0.5).round(), mod)
	return true


## Broń w ręku: chwyt (grip) ląduje w punkcie at, a lufa/ostrze (fwd) wskazuje kierunek dir.
## mirror odbija broń wzdłuż jej osi – palna przy celowaniu w lewo nie jest wtedy do góry nogami.
## Zwraca wylot lufy / czubek ostrza (lokalnie), a Vector2.INF, gdy nie ma grafiki.
static func draw_weapon(ci: CanvasItem, id: String, at: Vector2, dir: Vector2, mirror := false,
		base := Transform2D.IDENTITY) -> Vector2:
	var w: Dictionary = WEAPON.get(id, {})
	var t := tex(w.get("path", ""))
	if t == null:
		return Vector2.INF
	var fwd: Vector2 = w["fwd"]
	var angle := dir.angle() - fwd.angle()
	var sc := Vector2.ONE
	if mirror:
		# odbicie w poprzek osi broni: dla broni poziomej w pionie, dla pionowej w poziomie
		sc = Vector2(1, -1) if absf(fwd.x) > absf(fwd.y) else Vector2(-1, 1)
	var grip: Vector2 = w["grip"]
	ci.draw_set_transform_matrix(base * Transform2D(angle, sc, 0.0, at))
	ci.draw_texture(t, -grip)
	ci.draw_set_transform_matrix(base)
	var tip: Vector2 = w["tip"]
	return at + ((tip - grip) * sc).rotated(angle)


## Wysokość sprite'a w pikselach (0, gdy brak).
static func height(path: String) -> float:
	var t := tex(path)
	return t.get_size().y if t else 0.0


## Kolor "błysku" po trafieniu: modulate > 1 rozjaśnia sprite prawie do bieli.
const FLASH := Color(6, 6, 6, 1)


## Palce zaciśnięte na rękojeści broni trzymanej przez sprite (mała plamka skóry z cieniem).
static func draw_grip(ci: CanvasItem, at: Vector2, skin: Color) -> void:
	var p := (at - Vector2(1, 1)).round()
	ci.draw_rect(Rect2(p, Vector2(3, 2)), skin)
	ci.draw_rect(Rect2(p + Vector2(0, 2), Vector2(3, 1)), skin.darkened(0.35))
