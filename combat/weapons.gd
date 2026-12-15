class_name Weapons
## Wszystkie bronie w jednym miejscu – tu stroimy balans. Każdy zaczyna z pistoletem; nowe bronie
## i ich ulepszenia kupuje się u sklepikarza. Gracz nosi do MAX_SLOTS broni, w ręku ma jedną
## (1–3 / kółko myszy) i atakuje nią ręcznie: celuje myszą, strzela LPM albo spacją.
##
## Broń palna ("gun"): pocisk leci tam, gdzie celujesz, zużywa naboje.
## Broń biała ("melee"): cięcie łukiem w stronę kursora, trafia wszystkich w łuku i zasięgu ręki.
## Nie zużywa naboi i działa też w ciemności.
##
## Pola: dmg (obrażenia), interval (s między atakami), range (px, palna), speed (px/s pocisku),
## count (pocisków na strzał), spread (rad między pociskami), pierce (ilu wrogów przebija),
## reach (px, biała), arc (stopnie łuku), knock (odrzut w px), price (nowa broń w sklepie).

const MAX_SLOTS := 3
const MAX_LEVEL := 5
## Każdy poziom ponad pierwszy: obrażenia ×LEVEL_DMG, plus własny bonus broni z LEVELS.
const LEVEL_DMG := 1.15

const DATA := {
	"pistol": {"name": "Pistolet", "type": "gun", "desc": "Pewny i celny, średni zasięg.",
		"dmg": 10.0, "interval": 0.38, "range": 340.0, "speed": 620.0, "count": 1, "spread": 0.16, "pierce": 0,
		"price": 26},
	"shotgun": {"name": "Strzelba", "type": "gun", "desc": "Wachlarz śrutu z bliska – kilku wrogów naraz.",
		"dmg": 7.0, "interval": 0.95, "range": 210.0, "speed": 560.0, "count": 6, "spread": 0.11, "pierce": 0,
		"price": 34},
	"rifle": {"name": "Karabin", "type": "gun", "desc": "Daleko i mocno, kula przebija 2 wrogów.",
		"dmg": 24.0, "interval": 0.8, "range": 480.0, "speed": 950.0, "count": 1, "spread": 0.0, "pierce": 2,
		"price": 38},
	"sword": {"name": "Miecz", "type": "melee", "desc": "Szybkie cięcie łukiem 120° przed tobą.",
		"dmg": 18.0, "interval": 0.6, "reach": 58.0, "arc": 120.0, "knock": 10.0, "price": 30},
	"axe": {"name": "Topór", "type": "melee", "desc": "Ciężki zamach łukiem 160°, mocno odrzuca. Ulepszenia poszerzają zamach aż do pełnego obrotu.",
		"dmg": 30.0, "interval": 1.1, "reach": 64.0, "arc": 160.0, "knock": 18.0, "price": 36},
}

## Stała kolejność – numer broni idzie przez sieć, nowe dopisujemy na końcu.
const IDS := ["pistol", "shotgun", "rifle", "sword", "axe"]

## Ścieżka ulepszeń: co daje poziom 2, 3, 4 i 5 danej broni (oprócz obrażeń ×LEVEL_DMG).
## interval, range, spread i dmg mnożą; count, pierce, arc, reach i knock dodają.
const LEVELS := {
	"pistol": [
		{"desc": "Szybszy spust", "interval": 0.85},
		{"desc": "Kula przebija 1 wroga", "pierce": 1},
		{"desc": "Druga kula na strzał", "count": 1},
		{"desc": "Szybszy spust, cięższe kule", "interval": 0.85, "dmg": 1.2},
	],
	"shotgun": [
		{"desc": "+1 śrut", "count": 1},
		{"desc": "Dalszy zasięg (+20%)", "range": 1.2},
		{"desc": "+2 śruty, węższy wachlarz", "count": 2, "spread": 0.8},
		{"desc": "Śrut przebija 1 wroga", "pierce": 1},
	],
	"rifle": [
		{"desc": "Szybsze przeładowanie", "interval": 0.85},
		{"desc": "Przebija +1 wroga", "pierce": 1},
		{"desc": "Cięższa kula (+25%)", "dmg": 1.25},
		{"desc": "Przebija +1 wroga, szybciej", "pierce": 1, "interval": 0.85},
	],
	"sword": [
		{"desc": "Szerszy łuk (145°)", "arc": 25.0},
		{"desc": "Dłuższe ostrze (+10 px)", "reach": 10.0},
		{"desc": "Szybsze cięcia", "interval": 0.85},
		{"desc": "Łuk 180°, dłuższe ostrze", "arc": 35.0, "reach": 8.0},
	],
	"axe": [
		{"desc": "Szerszy zamach (210°)", "arc": 50.0},
		{"desc": "Zamach 260°, dłuższy trzonek", "arc": 50.0, "reach": 8.0},
		{"desc": "Zamach 310°, mocniejszy odrzut", "arc": 50.0, "knock": 6.0},
		{"desc": "Pełny obrót 360°", "arc": 50.0},
	],
}

const _MULT := ["interval", "range", "spread", "dmg"]


static func name_of(id: String) -> String:
	return DATA[id]["name"]


static func is_melee(id: String) -> bool:
	return DATA[id]["type"] == "melee"


## Statystyki broni na danym poziomie (bez bonusów gracza ze sklepu).
static func stats(id: String, level: int) -> Dictionary:
	var s: Dictionary = DATA[id].duplicate()
	var steps: Array = LEVELS[id]
	for i in clampi(level, 1, MAX_LEVEL) - 1:
		s["dmg"] *= LEVEL_DMG
		var u: Dictionary = steps[i]
		for k: String in u:
			if k == "desc":
				continue
			if _MULT.has(k):
				s[k] *= u[k]
			else:
				s[k] += u[k]
	if s.has("arc"):
		s["arc"] = minf(s["arc"], 360.0)
	return s


## Oferty broni w sklepie (do n): najpierw ulepszenie broni w ręku (albo innej posiadanej),
## potem nowa broń, jeśli jest wolne miejsce (inaczej ulepszenie kolejnej posiadanej).
static func shop_offers(p: Player, n: int) -> Array[Dictionary]:
	var held: Dictionary = {}
	var others: Array[Dictionary] = []
	for i in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		if w["level"] >= MAX_LEVEL:
			continue
		var next: int = w["level"] + 1
		var o := {"id": "weapon:" + w["id"], "name": "%s – poziom %d" % [name_of(w["id"]), next],
			"desc": upgrade_desc(w["id"], next), "price": 18 + 8 * w["level"]}
		if i == p.active:
			held = o
		else:
			others.append(o)
	others.shuffle()
	var news: Array[Dictionary] = []
	if p.weapons.size() < MAX_SLOTS:
		for id in IDS:
			if not p.has_weapon(id):
				news.append({"id": "weapon:" + id, "name": "Nowa broń: " + name_of(id),
					"desc": DATA[id]["desc"], "price": DATA[id]["price"]})
	news.shuffle()
	var out: Array[Dictionary] = []
	if not held.is_empty():
		out.append(held)
	elif not others.is_empty():
		out.append(others.pop_back())
	if not news.is_empty():
		out.append(news[0])
	elif not others.is_empty():
		out.append(others.pop_back())
	return out.slice(0, n)


## Opis ulepszenia na dany poziom (2–5).
static func upgrade_desc(id: String, level: int) -> String:
	var u: Dictionary = LEVELS[id][clampi(level, 2, MAX_LEVEL) - 2]
	return "%s; obrażenia +%d%%" % [u["desc"], roundi((LEVEL_DMG - 1.0) * 100.0)]
