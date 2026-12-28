class_name SaveGame
extends RefCounted
## What the player earned, saved on the phone.

const PATH := "user://partida.cfg"
const FIELDS := ["money", "trips", "best_trip", "best_combo", "best_streak"]

static var money := 0
static var trips := 0
static var best_trip := 0
static var best_combo := 0
static var best_streak := 0
## Points of respeto for each colonia, by its id.
static var respeto := {}
static var garage: Array = ["bicitaxi", "combi"]
static var vehicle := "combi"
## Landmarks that the player has visited.
static var postcards: Array = []
## Missions of the story that are done.
static var story: Array = []
## Advice that was given already.
static var tips: Array = []


static func load_file(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	money = _read(file, "money", money)
	trips = _read(file, "trips", trips)
	best_trip = _read(file, "best_trip", best_trip)
	best_combo = _read(file, "best_combo", best_combo)
	best_streak = _read(file, "best_streak", best_streak)
	var known: Variant = file.get_value("barrio", "respeto", {})
	respeto = {}
	if known is Dictionary:
		for id: Variant in known:
			if id is String and (known[id] is int or known[id] is float):
				respeto[id] = maxi(int(known[id]), 0)
	garage = ["bicitaxi", "combi"]
	for id: Variant in _list(file, "garage"):
		if id in VehicleSpec.IDS and not id in garage:
			garage.append(id)
	vehicle = str(file.get_value("barrio", "vehicle", "combi"))
	if not vehicle in garage:
		vehicle = "combi"
	postcards = _list(file, "postcards")
	story = _list(file, "story")
	tips = _list(file, "tips")


static func _list(file: ConfigFile, field: String) -> Array:
	var found: Variant = file.get_value("barrio", field, [])
	return (found as Array).filter(func(item: Variant) -> bool: return item is String) if found is Array else []


static func save_file(path := PATH) -> void:
	var file := ConfigFile.new()
	for field: String in FIELDS:
		file.set_value("partida", field, {"money": money, "trips": trips, "best_trip": best_trip,
				"best_combo": best_combo, "best_streak": best_streak}[field])
	file.set_value("barrio", "respeto", respeto)
	file.set_value("barrio", "garage", garage)
	file.set_value("barrio", "vehicle", vehicle)
	file.set_value("barrio", "postcards", postcards)
	file.set_value("barrio", "story", story)
	file.set_value("barrio", "tips", tips)
	if file.save(path) != OK:
		push_warning("The game could not be saved")


static func _read(file: ConfigFile, field: String, value: int) -> int:
	var found: Variant = file.get_value("partida", field, value)
	return maxi(int(found), 0) if found is int or found is float else value
