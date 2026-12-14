class_name Entrance
extends RefCounted
## Okno albo drzwi na parterze. Deski są zewnętrzną warstwą: wrogowie niszczą je pierwsze,
## potem samą szybę/drzwi. Gdy nic nie zostanie, wejście jest otwarte dla wrogów.

enum Kind { WINDOW, DOOR }

const PLANK_HP := 40.0

var kind: Kind = Kind.WINDOW
var tile := Vector2i.ZERO
var outside_tile := Vector2i.ZERO
var inside_tile := Vector2i.ZERO
var label := ""
var base_max := 20.0
var base_left := 20.0
var plank_hp: Array[float] = []
var last_hit := -100.0


func setup(base_hp: float) -> void:
	base_max = base_hp
	base_left = base_hp


func max_planks() -> int:
	return 4 if kind == Kind.DOOR else 3


func planks() -> int:
	return plank_hp.size()


func can_add_plank() -> bool:
	return plank_hp.size() < max_planks()


func add_plank(hp_value: float) -> void:
	if can_add_plank():
		plank_hp.append(hp_value)


func is_intact() -> bool:
	return base_left > 0.0 or not plank_hp.is_empty()


func is_door() -> bool:
	return kind == Kind.DOOR


func total_hp() -> float:
	var sum := base_left
	for v in plank_hp:
		sum += v
	return sum


func hp_ratio() -> float:
	return clampf(total_hp() / (base_max + max_planks() * PLANK_HP), 0.0, 1.0)


func damage(amount: float) -> void:
	while amount > 0.0 and not plank_hp.is_empty():
		var top: float = plank_hp[plank_hp.size() - 1]
		if top > amount:
			plank_hp[plank_hp.size() - 1] = top - amount
			amount = 0.0
		else:
			amount -= top
			plank_hp.pop_back()
	if amount > 0.0:
		base_left = maxf(0.0, base_left - amount)


func display_name() -> String:
	return ("Drzwi" if is_door() else "Okno") + " (" + label + ")"
