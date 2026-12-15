class_name Stats
## Statystyki gier gracza: sumy, rekordy, zabójstwa każdą bronią i historia ostatnich gier.
## Zapis w user://statystyki.cfg po każdej grze (koniec gry, wyjście do menu, restart).
## W coopie każdy zapisuje swoje: własne zabójstwa i wspólny wynik drużyny.

const PATH := "user://statystyki.cfg"
const HISTORY := 10


static func empty() -> Dictionary:
	return {"games": 0, "kills": 0, "waves": 0, "time": 0.0, "bosses": 0, "deaths": 0,
		"best_wave": 0, "best_kills": 0, "best_time": 0.0, "weapon_kills": {}, "history": []}


static func load_all() -> Dictionary:
	var d := empty()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in d.keys():
			var v: Variant = cfg.get_value("statystyki", k, d[k])
			if typeof(v) == typeof(d[k]) or (d[k] is float and v is int):
				d[k] = v
	return d


## Dopisuje jedną grę. g: date, mode, players, wave, kills, team_kills, time, bosses, died,
## weapon_kills {id: liczba}, weapons [nazwy], name.
static func record(g: Dictionary) -> void:
	var d := load_all()
	d["games"] += 1
	d["kills"] += int(g["kills"])
	d["waves"] += int(g["wave"])
	d["time"] += float(g["time"])
	d["bosses"] += int(g["bosses"])
	d["deaths"] += 1 if g["died"] else 0
	d["best_wave"] = maxi(d["best_wave"], int(g["wave"]))
	d["best_kills"] = maxi(d["best_kills"], int(g["kills"]))
	d["best_time"] = maxf(d["best_time"], float(g["time"]))
	var wk: Dictionary = d["weapon_kills"]
	for w in g["weapon_kills"]:
		wk[w] = int(wk.get(w, 0)) + int(g["weapon_kills"][w])
	var h: Array = d["history"]
	h.push_front(g)
	if h.size() > HISTORY:
		h.resize(HISTORY)
	var cfg := ConfigFile.new()
	for k in d.keys():
		cfg.set_value("statystyki", k, d[k])
	cfg.save(PATH)


static func reset() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


static func format_time(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s % 3600) / 60]
	return "%d:%02d" % [s / 60, s % 60]
