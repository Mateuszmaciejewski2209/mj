class_name Loot
## Tabele łupów, bonusy znajdowane w domu i oferta sklepikarza.

const BONUSES := {
	"gwozdzie": {"name": "Gwoździe", "desc": "Nowe deski +50% wytrzymałości"},
	"lornetka": {"name": "Lornetka", "desc": "Zasięg +25%"},
	"kawa": {"name": "Kawa", "desc": "Szybkość +15%"},
	"rekawice": {"name": "Rękawice", "desc": "Barykadujesz i szukasz 40% szybciej"},
	"magazynek": {"name": "Magazynek", "desc": "Szybkostrzelność +20%"},
	"kamizelka": {"name": "Kamizelka", "desc": "Max HP +25"},
}

const SHOP_ITEMS := [
	{"id": "deski", "name": "Paczka desek", "desc": "+5 desek", "price": 14},
	{"id": "amunicja", "name": "Skrzynka naboi", "desc": "+30 naboi", "price": 12},
	{"id": "apteczka", "name": "Apteczka", "desc": "+1 apteczka (Q)", "price": 18},
	{"id": "dmg", "name": "Cięższe kule", "desc": "Obrażenia +20%", "price": 24},
	{"id": "rate", "name": "Szybki spust", "desc": "Szybkostrzelność +15%", "price": 24},
	{"id": "range", "name": "Celownik", "desc": "Zasięg +15%", "price": 16},
	{"id": "speed", "name": "Lekkie buty", "desc": "Szybkość +10%", "price": 16},
	{"id": "hp", "name": "Hełm", "desc": "Max HP +20", "price": 20},
	{"id": "pierce", "name": "Przebijające kule", "desc": "Pocisk przebija +1 wroga", "price": 34},
	{"id": "multi", "name": "Druga lufa", "desc": "+1 pocisk na strzał", "price": 45},
	{"id": "nails", "name": "Gwoździe", "desc": "Nowe deski +30% wytrzymałości", "price": 26},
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
			p.shoot_range *= 1.25
		"kawa":
			p.speed *= 1.15
		"rekawice":
			p.work_speed *= 1.4
		"magazynek":
			p.fire_interval *= 0.8
		"kamizelka":
			p.max_hp += 25.0
			p.hp += 25.0


static func shop_price(item: Dictionary, wave: int) -> int:
	return int(round(item["price"] * (1.0 + 0.12 * maxi(0, wave - 1))))


static func roll_shop_offers(count: int) -> Array[Dictionary]:
	var pool := SHOP_ITEMS.duplicate()
	pool.shuffle()
	var offers: Array[Dictionary] = []
	for i in mini(count, pool.size()):
		offers.append(pool[i])
	var has_basic := false
	for o in offers:
		if o["id"] == "deski" or o["id"] == "amunicja":
			has_basic = true
	if not has_basic and not offers.is_empty():
		offers[offers.size() - 1] = SHOP_ITEMS[randi() % 2]
	return offers


static func apply_shop_item(id: String, game: Game) -> void:
	var p := game.player
	match id:
		"deski":
			game.planks += 5
		"amunicja":
			game.ammo += 30
		"apteczka":
			game.medkits += 1
		"dmg":
			p.damage *= 1.2
		"rate":
			p.fire_interval *= 0.87
		"range":
			p.shoot_range *= 1.15
		"speed":
			p.speed *= 1.1
		"hp":
			p.max_hp += 20.0
			p.hp += 20.0
		"pierce":
			p.pierce += 1
		"multi":
			p.projectiles += 1
		"nails":
			p.barricade_mult += 0.3
