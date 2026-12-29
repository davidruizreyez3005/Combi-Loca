class_name Workshop
extends RefCounted
## The parts that the player buys: better vehicles, and a bigger Sonido. What they cost and what
## they change is in data/respeto/workshop.json.

const DATA_PATH := "res://data/respeto/workshop.json"
const LEVELS := 3

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data


static func parts() -> Array:
	return data().parts


static func part(id: String) -> Dictionary:
	for item: Dictionary in parts():
		if item.id == id:
			return item
	return {}


## The name in the save file.
static func _slot(item: Dictionary, vehicle: String) -> String:
	return "%s:%s" % [item.id, vehicle] if item.vehicle else str(item.id)


static func level(id: String, vehicle := "") -> int:
	return mini(int(SaveGame.upgrades.get(_slot(part(id), vehicle), 0)), LEVELS)


## The price of the next level in pesos, or -1 when there is none. "factor" is what the colonia
## thinks of the player.
static func price(id: String, vehicle: String, factor := 1.0) -> int:
	var item := part(id)
	var now := level(id, vehicle)
	if now >= LEVELS:
		return -1
	var size := float(data().size.get(vehicle, 1.0)) if item.vehicle else 1.0
	return roundi(float(item.prices[now]) * size * factor / 10.0) * 10


## Returns false when there is not enough money.
static func buy(id: String, vehicle: String, factor := 1.0) -> bool:
	var cost := price(id, vehicle, factor)
	if cost < 0 or SaveGame.money < cost:
		return false
	SaveGame.money -= cost
	SaveGame.upgrades[_slot(part(id), vehicle)] = level(id, vehicle) + 1
	SaveGame.save_file()
	return true


## The cheapest thing that is still missing, for the advice.
static func cheapest(vehicle: String) -> int:
	var best := -1
	for item: Dictionary in parts():
		var cost := price(item.id, vehicle)
		if cost >= 0 and (best < 0 or cost < best):
			best = cost
	return best


## A vehicle with all its parts. A borrowed one has none.
static func tuned(id: String) -> VehicleSpec:
	var spec := VehicleSpec.load_id(id)
	if spec == null or not id in SaveGame.garage:
		return spec
	for item: Dictionary in parts():
		var now := level(item.id, id)
		if now == 0:
			continue
		for value: String in item.get("spec", {}):
			var factor := 1.0 + now * float(item.spec[value])
			spec.set(value, float(spec.get(value)) * factor)
			if value == "max_speed":
				spec.gears = spec.gears.map(func(top: float) -> float: return top * factor)
	return spec


## The rules of El Sonido or of the DJ with the parts of the player.
static func improved(rules: Dictionary, group: String) -> Dictionary:
	var out := rules.duplicate()
	for item: Dictionary in parts():
		for value: String in item.get(group, {}):
			out[value] = float(out[value]) * (1.0 + level(item.id) * float(item[group][value]))
	return out
