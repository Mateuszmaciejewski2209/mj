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
## Bronie w ręku. Palne narysowane lufą w prawo, białe ostrzem do góry.
const WEAPON := {
	"pistol": "bronie/pistolet", "shotgun": "bronie/strzelba", "rifle": "bronie/karabin",
	"sword": "bronie/miecz", "axe": "bronie/topor",
}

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


## Tekstura albo null (wynik zapamiętujemy, także brak pliku).
static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var full := DIR + path + ".png"
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_cache[path] = t
	return t


## Kafel 32x32 (albo dowolny prostokąt). flip_seed != 0 losowo odbija kafel w poziomie,
## żeby powtarzalna tekstura (podłoga, trawa) nie układała się w widoczną siatkę.
static func draw_tile(ci: CanvasItem, path: String, rect: Rect2, flip_seed := 0, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	var r := rect
	if flip_seed != 0 and absi(flip_seed) % 2 == 1:
		r = Rect2(rect.position + Vector2(rect.size.x, 0), Vector2(-rect.size.x, rect.size.y))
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
		r = Rect2(pos + Vector2(s.x, 0), Vector2(-s.x, s.y))
	ci.draw_texture_rect(t, r, false, mod)
	return true


## Sprite wyśrodkowany w punkcie (łupy, przedmioty).
static func draw_centered(ci: CanvasItem, path: String, center: Vector2, mod := Color.WHITE) -> bool:
	var t := tex(path)
	if t == null:
		return false
	ci.draw_texture(t, (center - t.get_size() * 0.5).round(), mod)
	return true


## Sprite obrócony wokół punktu chwytu: pivot to punkt na teksturze (w pikselach),
## który ląduje w at, a oś X tekstury wskazuje kierunek dir. flip_y odbija w pionie
## (broń palna przy celowaniu w lewo, żeby nie była do góry nogami).
static func draw_rotated(ci: CanvasItem, path: String, at: Vector2, dir: Vector2, pivot: Vector2, flip_y := false) -> bool:
	var t := tex(path)
	if t == null:
		return false
	var sy := -1.0 if flip_y else 1.0
	ci.draw_set_transform(at, dir.angle(), Vector2(1.0, sy))
	ci.draw_texture(t, -pivot)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Wysokość sprite'a w pikselach (0, gdy brak).
static func height(path: String) -> float:
	var t := tex(path)
	return t.get_size().y if t else 0.0


## Kolor "błysku" po trafieniu: modulate > 1 rozjaśnia sprite prawie do bieli.
const FLASH := Color(6, 6, 6, 1)
