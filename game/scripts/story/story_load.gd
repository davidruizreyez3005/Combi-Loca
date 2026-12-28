class_name StoryLoad
extends Node3D
## What the vehicle carries in a mission: a cake, speakers, a gas cylinder, and the family. All of
## it swings with the vehicle.

class Item:
	var node: Node3D
	var at := Vector3.ZERO
	var turn := 0.0
	var size := 1.0
	## How much it leans in a corner.
	var leans := 1.0

var _vehicle: ArcadeVehicle
var _fares: FareGame
var _items: Array[Item] = []
var _riders := 0
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _pace := 0.0
var _time := 0.0


func setup(vehicle: ArcadeVehicle, fares: FareGame) -> void:
	_vehicle = vehicle
	_fares = fares
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func riders() -> int:
	return _riders


func put(info: Dictionary) -> void:
	var mesh := speakers() if info.model == "speakers" else StreetProps.build(info.model)
	_add(mesh.to_node(Toon.world()), Vector3(info.at[0], info.at[1], info.at[2]), 0.0, info.size, info.get("leans", 0.35))


## Another person who holds on somewhere. "seats" has rows of [x, y, z, turn in degrees].
func seat(kind: String, seats: Array) -> void:
	var where: Array = seats[_riders % seats.size()]
	_riders += 1
	_add(_fares._make_figure(kind), Vector3(where[0], where[1], where[2]), deg_to_rad(where[3]), 0.78, 0.6)


func _add(node: Node3D, at: Vector3, turn: float, size: float, leans: float) -> void:
	var item := Item.new()
	item.node = node
	item.at = at
	item.turn = turn
	item.size = size
	item.leans = leans
	add_child(node)
	_items.append(item)
	_place(item)


func take_off() -> void:
	for item in _items:
		item.node.queue_free()
	_items.clear()
	_riders = 0


## A hit that everybody sees.
func shake(strength: float) -> void:
	_lean_speed += Vector2.from_angle(randf() * TAU) * clampf(strength, 1.0, 7.0)


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	_time += delta
	delta = minf(delta, 0.03)
	var push := (_vehicle.forward_speed - _pace) / maxf(delta, 0.001)
	_pace = lerpf(_pace, _vehicle.forward_speed, minf(delta * 8.0, 1.0))
	var wanted := Vector2(clampf(_vehicle.slip_speed * 0.07, -0.5, 0.5) - _vehicle.steer_angle * clampf(_vehicle.forward_speed / 18.0, 0.0, 1.0) * 0.4,
			clampf(push * 0.002, -0.35, 0.35))
	_lean_speed += ((wanted - _lean) * 80.0 - _lean_speed * 5.0) * delta
	_lean = (_lean + _lean_speed * delta).limit_length(0.8)
	for item in _items:
		_place(item)


func _place(item: Item) -> void:
	var pose := _vehicle.get_global_transform_interpolated()
	var shake_now := sin(_time * 21.0 + item.at.z * 3.0) * 0.015 * clampf(_vehicle.forward_speed / 12.0, 0.0, 1.0)
	var lean := _lean * item.leans
	var turned := Basis(Vector3.FORWARD, lean.x + shake_now) * Basis(Vector3.RIGHT, lean.y) * Basis(Vector3.UP, item.turn)
	item.node.global_transform = pose * Transform3D(turned.scaled(Vector3.ONE * item.size), item.at + Vector3(0, absf(shake_now), 0))


## Six speakers of a street sonido, strapped together.
static func speakers() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var dark := Color("2a1f33")
	for x: float in [-0.56, 0.56]:
		for row in 3:
			var at := Vector3(x, 0.52 + row * 1.06, 0)
			var color: Color = [UiStyle.PINK, UiStyle.TEAL, Color("7a45c9")][(row + int(x > 0)) % 3]
			mesh.box(at, Vector3(1.08, 1.04, 0.9), color, true)
			for side: float in [-1.0, 1.0]:
				var face := at + Vector3(0, -0.06, side * 0.45)
				mesh.cylinder(face, face + Vector3(0, 0, side * 0.04), 0.38, 12, dark)
				mesh.cylinder(face, face + Vector3(0, 0, side * 0.09), 0.17, 8, UiStyle.YELLOW)
	for x: float in [-0.75, 0.75]:
		mesh.box(Vector3(x, 1.6, 0), Vector3(0.09, 3.24, 1.02), UiStyle.YELLOW)
	return mesh
