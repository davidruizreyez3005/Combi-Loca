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


static func load_file(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	money = _read(file, "money", money)
	trips = _read(file, "trips", trips)
	best_trip = _read(file, "best_trip", best_trip)
	best_combo = _read(file, "best_combo", best_combo)
	best_streak = _read(file, "best_streak", best_streak)


static func save_file(path := PATH) -> void:
	var file := ConfigFile.new()
	for field: String in FIELDS:
		file.set_value("partida", field, {"money": money, "trips": trips, "best_trip": best_trip,
				"best_combo": best_combo, "best_streak": best_streak}[field])
	if file.save(path) != OK:
		push_warning("The game could not be saved")


static func _read(file: ConfigFile, field: String, value: int) -> int:
	var found: Variant = file.get_value("partida", field, value)
	return maxi(int(found), 0) if found is int or found is float else value
