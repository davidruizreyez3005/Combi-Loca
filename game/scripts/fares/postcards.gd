class_name Postcards
extends Node
## The first visit to a landmark earns a postcard: a true fact about the place, some money and
## the respeto of the colonia. A jump from the map does not count: one has to drive there.

signal won(id: String, pay: int)

## A memorial and a cemetery are not a prize.
const QUIET := ["antimonumenta", "cristo"]

var _places: Array = []
var _vehicle: Node3D
var _respeto: Respeto
var _look := 0.0
## Meters since the game began. The first postcard waits until the player drives.
var _driven := 0.0
const FIRST_AFTER := 25.0
## Places where the player landed with a jump.
var _skipped := {}


func setup(places: Array, vehicle: Node3D, respeto: Respeto) -> void:
	_places = places
	_vehicle = vehicle
	_respeto = respeto


func total() -> int:
	return _places.size()


## After a jump: what is close now does not count until the player has left.
func jumped(to: Vector3) -> void:
	_skipped.clear()
	for place: Dictionary in _places:
		if _near(place, to, 25.0):
			_skipped[place.id] = true


func _near(place: Dictionary, spot: Vector3, more := 0.0) -> bool:
	var at := Vector2(spot.x, spot.z)
	return at.distance_to(Vector2(place.x, place.z)) < float(_respeto.rules.postcard_near) + more \
			or at.distance_to(Vector2(place.stop[0], place.stop[1])) < 16.0 + more


func _physics_process(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.4
	var here := _vehicle.global_position
	if _driven < FIRST_AFTER:
		_driven += (_vehicle as RigidBody3D).linear_velocity.length() * 0.4
		return
	for place: Dictionary in _places:
		if place.id in SaveGame.postcards:
			continue
		if _skipped.has(place.id):
			if not _near(place, here, 25.0):
				_skipped.erase(place.id)
		elif _near(place, here):
			_win(place)
			return


func _win(place: Dictionary) -> void:
	SaveGame.postcards.append(place.id)
	var pay := 0 if place.id in QUIET else int(_respeto.rules.postcard_pay)
	SaveGame.money += pay
	_respeto.gain(_respeto.colonias.at(Vector2(place.stop[0], place.stop[1])), _respeto.rules.postcard)
	SaveGame.save_file()
	won.emit(place.id, pay)
