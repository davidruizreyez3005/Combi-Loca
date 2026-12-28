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
	var mesh: MeshBuilder
	match info.model:
		"speakers": mesh = speakers()
		"engine": mesh = engine()
		"muffler": mesh = muffler()
		_: mesh = StreetProps.build(info.model)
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


## An old engine that somebody took out of something.
static func engine() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var iron := Color("8c93a8")
	var dark := Color("2a1f33")
	mesh.box(Vector3(0, 0.36, 0), Vector3(0.7, 0.5, 0.86), iron, true)
	mesh.box(Vector3(0, 0.7, 0), Vector3(0.44, 0.22, 0.8), UiStyle.PINK, true)
	mesh.box(Vector3(0, 0.08, 0), Vector3(0.5, 0.16, 0.7), dark, true)
	for i in 4:
		mesh.cylinder(Vector3(0, 0.8, -0.28 + i * 0.19), Vector3(0, 0.94, -0.28 + i * 0.19), 0.045, 6, UiStyle.CREAM)
		mesh.cylinder(Vector3(0.34, 0.5, -0.28 + i * 0.19), Vector3(0.56, 0.3, -0.24 + i * 0.16), 0.06, 6, Color("c98a5a"))
	mesh.cylinder(Vector3(0, 0.36, -0.43), Vector3(0, 0.36, -0.5), 0.2, 10, dark, -1.0, UiStyle.YELLOW, true)
	mesh.cylinder(Vector3(0, 0.96, 0.18), Vector3(0, 1.08, 0.18), 0.2, 10, UiStyle.TEAL, -1.0, UiStyle.TEAL, true)
	return mesh


## An exhaust pipe with its silencer.
static func muffler() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var steel := Color("d9d3e0")
	mesh.cylinder(Vector3(0, 0.2, -1.1), Vector3(0, 0.2, 1.0), 0.06, 7, Color("c98a5a"), -1.0, Color("2a1f33"), true)
	mesh.cylinder(Vector3(0, 0.2, -0.1), Vector3(0, 0.2, 0.7), 0.19, 10, steel, -1.0, steel, true)
	return mesh


## A sign of the route on two legs. Gray, or painted by hand. The front faces +Z.
static func board(painted: bool) -> Node3D:
	var mesh := MeshBuilder.new()
	var face := UiStyle.PINK if painted else Color("b9b4c0")
	for x: float in [-0.95, 0.95]:
		mesh.box(Vector3(x, 1.0, -0.06), Vector3(0.12, 2.0, 0.12), Color("8a5a33"), true)
	mesh.box(Vector3(0, 1.75, 0), Vector3(2.6, 1.5, 0.1), Color("fff3d6") if painted else Color("d6d1dc"), true)
	mesh.box(Vector3(0, 1.75, 0.055), Vector3(2.4, 1.3, 0.02), face)
	if painted:
		# Lines and flowers in the corners, as on the old trucks.
		for y: float in [1.2, 2.3]:
			mesh.box(Vector3(0, y, 0.07), Vector3(1.7, 0.05, 0.02), UiStyle.YELLOW)
		for x: float in [-1.02, 1.02]:
			for y: float in [1.22, 2.28]:
				mesh.ball(Vector3(x, y, 0.07), Vector3(0.2, 0.2, 0.04), UiStyle.TEAL, 8, 4, false)
				mesh.ball(Vector3(x, y, 0.09), Vector3(0.09, 0.09, 0.04), UiStyle.YELLOW, 6, 4, false)
	var node := mesh.to_node(Toon.world())
	var label := Label3D.new()
	label.font = UiStyle.FONT
	label.font_size = 72
	label.pixel_size = 0.0058
	label.outline_size = 20 if painted else 0
	label.modulate = UiStyle.YELLOW if painted else Color("8f8a99")
	label.outline_modulate = UiStyle.INK
	label.text = TranslationServer.translate("STORY_BOARD_COLOR" if painted else "STORY_BOARD_GRAY")
	label.position = Vector3(0, 1.75, 0.09)
	node.add_child(label)
	return node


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
