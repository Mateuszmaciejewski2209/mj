class_name Profile
## Profil gracza: nick, wygląd postaci i wybrane miejsce gry (każdy zaczyna z pistoletem). Zapis w user://profil.cfg
## (na Windows: %APPDATA%/Godot/app_userdata/MJ). Kolory trzymamy jako tekst "rrggbb",
## żeby dało się je wysłać przez sieć i zapisać bez konwersji.

const PATH := "user://profil.cfg"
const MAX_NAME := 16

const SKINS := ["f5d7c0", "f2c59b", "e0ac7e", "c68e5e", "a56a43", "7b4a2c"]
const CLOTH_COLORS := ["3f6fb5", "2f4a7a", "3fa3a8", "4f9a45", "6b7a3a", "c9a227", "e07a2f", "b5443f",
	"7a2f35", "d9739a", "7a4fa0", "8a5a2b", "5a5f6a", "2b2f45", "1f1f24", "e0e0e0"]
const HAIR_COLORS := ["1f1a18", "3b2618", "5a3522", "8a5a2b", "c98a3a", "e3c26b", "d0d0d0", "b5443f",
	"4f6fd0", "d9739a", "4f9a45"]
const SHOE_COLORS := ["3a2a22", "1f1f24", "5a5f6a", "e0e0e0", "8a5a2b", "b5443f"]

static var _look: Dictionary = {}
static var _location := "dom"


static func default_look() -> Dictionary:
	return {"name": "Gracz", "skin": "f2c59b", "hair_style": "krotkie", "hair": "5a3522",
		"top_style": "bluza", "top": "3f6fb5", "pants_style": "spodnie", "pants": "2b2f45",
		"shoes": "3a2a22"}


## Aktualny wygląd (wczytany z dysku przy pierwszym użyciu).
static func look() -> Dictionary:
	if _look.is_empty():
		load_profile()
	return _look


static func set_look(new_look: Dictionary) -> void:
	_look = sanitize(new_look)
	save_profile()


static func load_profile() -> void:
	var l := default_look()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in l.keys():
			l[k] = cfg.get_value("postac", k, l[k])
		_location = str(cfg.get_value("ustawienia", "lokacja", _location))
	if not HouseLayout.LOCATIONS.has(_location):
		_location = "dom"
	_look = sanitize(l)


static func save_profile() -> void:
	var cfg := ConfigFile.new()
	for k in _look.keys():
		cfg.set_value("postac", k, _look[k])
	cfg.set_value("ustawienia", "lokacja", _location)
	cfg.save(PATH)


## Wybrana lokacja (HouseLayout.LOCATIONS); w coopie liczy się wybór hosta.
static func location() -> String:
	if _look.is_empty():
		load_profile()
	return _location


static func set_location(loc: String) -> void:
	if _look.is_empty():
		load_profile()
	_location = loc if HouseLayout.LOCATIONS.has(loc) else "dom"
	save_profile()


## Poprawia wygląd z dysku albo z sieci: nieznane typy i złe kolory zastępuje domyślnymi.
static func sanitize(l: Dictionary) -> Dictionary:
	var d := default_look()
	var out := {}
	for k in d.keys():
		out[k] = str(l.get(k, d[k]))
	out["name"] = out["name"].strip_edges().left(MAX_NAME)
	if out["name"] == "":
		out["name"] = d["name"]
	if not HumanoidArt.HAIR_STYLES.has(out["hair_style"]):
		out["hair_style"] = d["hair_style"]
	if not HumanoidArt.TOP_STYLES.has(out["top_style"]):
		out["top_style"] = d["top_style"]
	if not HumanoidArt.PANTS_STYLES.has(out["pants_style"]):
		out["pants_style"] = d["pants_style"]
	for k in ["skin", "hair", "top", "pants", "shoes"]:
		if not Color.html_is_valid(out[k]):
			out[k] = d[k]
	return out


static func random_look(name: String) -> Dictionary:
	return sanitize({"name": name, "skin": SKINS.pick_random(),
		"hair_style": HumanoidArt.HAIR_STYLES.pick_random(), "hair": HAIR_COLORS.pick_random(),
		"top_style": HumanoidArt.TOP_STYLES.pick_random(), "top": CLOTH_COLORS.pick_random(),
		"pants_style": HumanoidArt.PANTS_STYLES.pick_random(), "pants": CLOTH_COLORS.pick_random(),
		"shoes": SHOE_COLORS.pick_random()})


## Paleta do HumanoidArt.draw.
static func palette(l: Dictionary) -> Dictionary:
	var s := sanitize(l)
	return {"skin": Color(s["skin"]), "shirt": Color(s["top"]), "pants": Color(s["pants"]),
		"hair": Color(s["hair"]), "shoes": Color(s["shoes"]), "top_style": s["top_style"],
		"hair_style": s["hair_style"], "pants_style": s["pants_style"]}
