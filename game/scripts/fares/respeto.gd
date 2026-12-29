class_name Respeto
extends Node
## What every colonia thinks of the player. Trips, dares and tricks earn points there, and
## points become stars. Stars pay: better fares, more bass, discounts, shortcuts and new vehicles.
## Who wrecks things makes the colonia angry: first the prices rise, then the doors close.

signal entered(colonia: int)
signal gained(colonia: int, points: int)
signal ranked(colonia: int, rank: int)
## The colonia is upset now, or has closed its doors, or is friendly again.
signal mood_changed(colonia: int, mood: Mood)

enum Mood { FRIENDLY, UPSET, CLOSED }

const DATA_PATH := "res://data/respeto/respeto.json"
const TITLES := ["RESPETO_0", "RESPETO_1", "RESPETO_2", "RESPETO_3", "RESPETO_4"]
## Seconds on the other side of a border before it counts.
const SETTLE := 0.8

var rules := {}
var colonias: Colonias
## The colonia where the player is, or -1.
var here := -1

var _vehicle: Node3D
var _look := 0.0
var _new := -1
var _since := 0.0


func _init() -> void:
	rules = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	colonias = Colonias.load_file()


func setup(vehicle: Node3D) -> void:
	_vehicle = vehicle


func _physics_process(delta: float) -> void:
	_look -= delta
	if _vehicle == null or _look > 0.0:
		return
	_look = 0.2
	var now := at(_vehicle.global_position)
	if now != _new:
		_new = now
		_since = 0.0
	_since += 0.2
	if now != here and _since > SETTLE:
		here = now
		entered.emit(here)


func at(place: Vector3) -> int:
	return colonias.at(Vector2(place.x, place.z))


func points(colonia: int) -> int:
	return int(SaveGame.respeto.get(colonias.all[colonia].id, 0)) if colonia >= 0 else 0


## From 0 to 4 stars.
func rank(colonia: int) -> int:
	return rank_of(points(colonia))


func rank_of(value: int) -> int:
	var out := 0
	for need: float in rules.ranks:
		out += int(value >= int(need))
	return out


## How far it is to the next star, from 0 to 1.
func progress(colonia: int) -> float:
	var mine := rank(colonia)
	if mine >= rules.ranks.size():
		return 1.0
	var from := 0.0 if mine == 0 else float(rules.ranks[mine - 1])
	return (points(colonia) - from) / (float(rules.ranks[mine]) - from)


## All the stars of the city together.
func stars() -> int:
	var sum := 0
	for id: String in SaveGame.respeto:
		sum += rank_of(int(SaveGame.respeto[id]))
	return sum


func gain(colonia: int, amount: float) -> void:
	var change := roundi(amount)
	if colonia < 0 or change == 0:
		return
	var before := rank(colonia)
	var least := 0 if before == 0 else int(rules.ranks[before - 1])
	SaveGame.respeto[colonias.all[colonia].id] = maxi(points(colonia) + change, least)
	gained.emit(colonia, change)
	if rank(colonia) > before:
		ranked.emit(colonia, rank(colonia))


func anger(colonia: int) -> int:
	return int(SaveGame.anger.get(colonias.all[colonia].id, 0)) if colonia >= 0 else 0


func mood(colonia: int) -> Mood:
	var now := anger(colonia)
	if now >= int(rules.anger.closed):
		return Mood.CLOSED
	return Mood.UPSET if now >= int(rules.anger.upset) else Mood.FRIENDLY


## Something was broken here.
func offend(colonia: int, amount: float) -> void:
	_set_anger(colonia, anger(colonia) + roundi(amount))


## Somebody from here got home in time.
func calm(colonia: int) -> void:
	_set_anger(colonia, anger(colonia) - int(rules.anger.calm))


func _set_anger(colonia: int, amount: int) -> void:
	if colonia < 0:
		return
	var before := mood(colonia)
	SaveGame.anger[colonias.all[colonia].id] = clampi(amount, 0, int(rules.anger.most))
	if amount <= 0:
		SaveGame.anger.erase(colonias.all[colonia].id)
	if mood(colonia) != before:
		mood_changed.emit(colonia, mood(colonia))


## How many good trips until the doors open again.
func trips_to_open(colonia: int) -> int:
	return maxi(ceili(float(anger(colonia) - int(rules.anger.closed) + 1) / float(rules.anger.calm)), 0)


## Factor for fares: 0.08 more for each star, and less when they are angry.
func pay_factor(colonia: int) -> float:
	return (1.0 + rank(colonia) * float(rules.pay_per_rank)) * (float(rules.anger.fare) if mood(colonia) != Mood.FRIENDLY else 1.0)


## Factor for what the player buys here: a discount for each star, and more when they are angry.
func price_factor(colonia: int) -> float:
	return (1.0 - rank(colonia) * float(rules.discount_per_rank)) * (float(rules.anger.price) if mood(colonia) != Mood.FRIENDLY else 1.0)


## The neighbors let the player use their streets.
func opens_shortcuts(colonia: int) -> bool:
	return rank(colonia) >= int(rules.shortcut_rank) and mood(colonia) != Mood.CLOSED


func charge_share() -> float:
	return 1.0 + rank(here) * float(rules.charge_per_rank)
