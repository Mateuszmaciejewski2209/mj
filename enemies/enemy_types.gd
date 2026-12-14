class_name EnemyTypes
## Wszystkie rodzaje wrogów w jednym miejscu – tu stroimy balans.
## Zwykli wrogowie dzielą się na klasy wagi: lekki (szybki, słaby), średni, ciężki (wolny taran).
## Bossowie przychodzą co BOSS_EVERY fal, na zmianę wg kolejności w BOSS_ORDER.
##
## Pola: hp, speed (px/s), dmg (obrażenia przy dotyku), siege (obrażenia barykad na sekundę),
## radius (px), color, scrap (min, max złomu), weight (klasa wagi – tylko zwykli).

const BOSS_EVERY := 5

const NORMAL := {
	"light": {"name": "Lekki", "hp": 12.0, "speed": 144.0, "dmg": 6.0, "siege": 3.0, "radius": 8.0,
		"color": Color("d9a441"), "scrap": Vector2i(1, 2)},
	"medium": {"name": "Średni", "hp": 24.0, "speed": 88.0, "dmg": 10.0, "siege": 6.0, "radius": 10.0,
		"color": Color("6f9b4a"), "scrap": Vector2i(1, 2)},
	"heavy": {"name": "Ciężki", "hp": 90.0, "speed": 60.0, "dmg": 20.0, "siege": 22.0, "radius": 14.0,
		"color": Color("8e3b46"), "scrap": Vector2i(4, 7)},
}

const BOSSES := {
	## Wielki taran: błyskawicznie łamie barykady, co kilka sekund szarżuje na gracza.
	"brute": {"name": "Niszczyciel", "hp": 600.0, "speed": 58.0, "dmg": 30.0, "siege": 60.0, "radius": 22.0,
		"color": Color("6b2a3a"), "scrap": Vector2i(20, 30)},
	## Matka roju: wolna, ale co kilka sekund wypuszcza lekkich wrogów.
	"brood": {"name": "Matka roju", "hp": 450.0, "speed": 48.0, "dmg": 15.0, "siege": 20.0, "radius": 20.0,
		"color": Color("6a3f8f"), "scrap": Vector2i(20, 30)},
}

const BOSS_ORDER := ["brute", "brood"]

## Stała kolejność wszystkich rodzajów – numer rodzaju idzie przez sieć.
const IDS := ["medium", "light", "heavy", "brute", "brood"]


static func data(kind: String) -> Dictionary:
	if BOSSES.has(kind):
		return BOSSES[kind]
	return NORMAL.get(kind, NORMAL["medium"])


static func is_boss(kind: String) -> bool:
	return BOSSES.has(kind)


static func display_name(kind: String) -> String:
	return data(kind)["name"]


## Boss danej fali albo "" (fale 5, 10, 15… – bossowie na zmianę).
static func boss_for_wave(wave: int) -> String:
	if wave <= 0 or wave % BOSS_EVERY != 0:
		return ""
	return BOSS_ORDER[(wave / BOSS_EVERY - 1) % BOSS_ORDER.size()]


## Mnożnik HP: zwykli +12% na falę; bossowie +50% przy każdym kolejnym pojawieniu
## i +50% za każdego dodatkowego gracza w coopie.
static func hp_mult(kind: String, wave: int, players: int) -> float:
	if is_boss(kind):
		var appearance := maxi(1, wave / BOSS_EVERY)
		return (1.0 + 0.5 * (appearance - 1)) * (1.0 + 0.5 * (maxi(players, 1) - 1))
	return 1.0 + 0.12 * (wave - 1)


## Losowanie zwykłego wroga: średni zawsze, lekki od fali 2, ciężki od fali 3.
static func roll_normal(wave: int) -> String:
	var pool := [["medium", 1.0]]
	if wave >= 2:
		pool.append(["light", 0.25 + 0.05 * wave])
	if wave >= 3:
		pool.append(["heavy", 0.08 + 0.03 * wave])
	var total := 0.0
	for p in pool:
		total += p[1]
	var r := randf() * total
	for p in pool:
		r -= p[1]
		if r <= 0.0:
			return p[0]
	return "medium"


## Nowy węzeł wroga właściwej klasy (Boss dla bossów).
static func create(kind: String) -> Enemy:
	return Boss.new() if is_boss(kind) else Enemy.new()
