class_name Loot
## Tabele łupów, bonusy znajdowane w domu i oferta sklepikarza.

const BONUSES := {
	"gwozdzie": {"name": "Gwoździe", "desc": "Nowe deski +50% wytrzymałości"},
	"lornetka": {"name": "Lornetka", "desc": "Zasięg broni palnej +25%"},
	"kawa": {"name": "Kawa", "desc": "Szybkość +15%"},
	"rekawice": {"name": "Rękawice", "desc": "Barykadujesz i szukasz 40% szybciej"},
	"magazynek": {"name": "Magazynek", "desc": "Wszystkie bronie atakują 20% szybciej"},
	"kamizelka": {"name": "Kamizelka", "desc": "Max HP +25"},
	"bateria": {"name": "Bateria", "desc": "Latarka: zasięg +15%, stożek +10°"},
}

## Ulepszenia latarki – w każdej wizycie u sklepikarza jest co najmniej jedno.
const LIGHT_ITEMS := ["light_wide", "light_range", "light_aura"]
const LIGHT_MAX_ANGLE := 150.0
const LIGHT_MAX_RANGE := 560.0
const LIGHT_MAX_AURA := 140.0

const SHOP_ITEMS := [
	{"id": "deski", "name": "Paczka desek", "desc": "+5 desek", "price": 14},
	{"id": "amunicja", "name": "Skrzynka naboi", "desc": "+30 naboi", "price": 12},
	{"id": "apteczka", "name": "Apteczka", "desc": "+1 apteczka (Q)", "price": 18},
	{"id": "dmg", "name": "Ostrzałka i cięższe kule", "desc": "Obrażenia wszystkich broni +20%", "price": 24},
	{"id": "rate", "name": "Szybki spust", "desc": "Wszystkie bronie atakują 13% szybciej", "price": 24},
	{"id": "range", "name": "Celownik", "desc": "Zasięg broni palnej +15%", "price": 16},
	{"id": "speed", "name": "Lekkie buty", "desc": "Szybkość +10%", "price": 16},
	{"id": "hp", "name": "Hełm", "desc": "Max HP +20", "price": 20},
	{"id": "pierce", "name": "Przebijające kule", "desc": "Pocisk przebija +1 wroga", "price": 34},
	{"id": "multi", "name": "Druga lufa", "desc": "Broń palna: +1 pocisk na strzał", "price": 45},
	{"id": "nails", "name": "Gwoździe", "desc": "Nowe deski +30% wytrzymałości", "price": 26},
	{"id": "light_wide", "name": "Szerszy reflektor", "desc": "Stożek latarki +15°", "price": 18},
	{"id": "light_range", "name": "Mocniejsza żarówka", "desc": "Zasięg latarki +20%", "price": 18},
	{"id": "light_aura", "name": "Lampka czołowa", "desc": "Krąg światła wokół ciebie +50%", "price": 14},
]


static func roll_stash() -> Array[Dictionary]:
	var items: Array[Dictionary] = [roll_item()]
	if randf() < 0.45:
		items.append(roll_item())
	return items


static func roll_item() -> Dictionary:
	var r := randf()
	if r < 0.36:
		return {"kind": "deski", "amount": 2}
	if r < 0.60:
		return {"kind": "amunicja", "amount": 12}
	if r < 0.86:
		return {"kind": "zlom", "amount": randi_range(3, 6)}
	if r < 0.95:
		return {"kind": "apteczka", "amount": 1}
	return {"kind": "bonus", "amount": 1, "bonus": BONUSES.keys().pick_random()}


static func apply_bonus(id: String, p: Player) -> void:
	match id:
		"gwozdzie":
			p.barricade_mult += 0.5
		"lornetka":
			p.range_mult *= 1.25
		"kawa":
			p.speed *= 1.15
		"rekawice":
			p.work_speed *= 1.4
		"magazynek":
			p.rate_mult *= 0.8
		"kamizelka":
			p.max_hp += 25.0
			p.hp += 25.0
		"bateria":
			upgrade_light(p, 1.15, 10.0, 1.0)


## Ulepszenie latarki z limitami: mnożnik zasięgu, dodatkowe stopnie stożka, mnożnik kręgu.
static func upgrade_light(p: Player, range_mult: float, extra_deg: float, aura_mult: float) -> void:
	p.light_range = minf(p.light_range * range_mult, LIGHT_MAX_RANGE)
	p.light_angle = minf(p.light_angle + deg_to_rad(extra_deg), deg_to_rad(LIGHT_MAX_ANGLE))
	p.light_aura = minf(p.light_aura * aura_mult, LIGHT_MAX_AURA)


static func shop_price(item: Dictionary, wave: int) -> int:
	return int(round(item["price"] * (1.0 + 0.12 * maxi(0, wave - 1))))


## Oferta sklepu: zawsze jedno ulepszenie latarki, do dwóch ofert broni (ulepszenie broni
## w ręku i nowa broń) i podstawowy zapas (deski albo naboje); reszta losowa.
static func roll_shop_offers(count: int) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var lights := SHOP_ITEMS.filter(func(it): return LIGHT_ITEMS.has(it["id"]))
	offers.append(lights.pick_random())
	var game := Game.inst
	if game != null and game.player != null:
		offers.append_array(Weapons.shop_offers(game.player, 2))
	var pool := SHOP_ITEMS.filter(func(it): return not LIGHT_ITEMS.has(it["id"]))
	pool.shuffle()
	var basic: Dictionary = SHOP_ITEMS[randi() % 2]
	for it in pool:
		if offers.size() >= count - 1:
			break
		if it["id"] != basic["id"]:
			offers.append(it)
	offers.append(basic)
	return offers


static func apply_shop_item(id: String, game: Game) -> void:
	var p := game.player
	if id.begins_with("weapon:"):
		p.add_weapon(id.trim_prefix("weapon:"))
		return
	match id:
		"deski":
			game.planks += 5
		"amunicja":
			game.ammo += 30
		"apteczka":
			game.medkits += 1
		"dmg":
			p.damage_mult *= 1.2
		"rate":
			p.rate_mult *= 0.87
		"range":
			p.range_mult *= 1.15
		"speed":
			p.speed *= 1.1
		"hp":
			p.max_hp += 20.0
			p.hp += 20.0
		"pierce":
			p.pierce_bonus += 1
		"multi":
			p.count_bonus += 1
		"nails":
			p.barricade_mult += 0.3
		"light_wide":
			upgrade_light(p, 1.0, 15.0, 1.0)
		"light_range":
			upgrade_light(p, 1.2, 0.0, 1.0)
		"light_aura":
			upgrade_light(p, 1.0, 0.0, 1.5)
