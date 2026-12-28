class_name Ramps
extends Node3D
## Homemade plank ramps in one lane of the wide avenues, always in the direction of the traffic.
## Everyone can fly from them: the player, and the cars that did not see them in time.

const DATA_PATH := "res://data/traffic/ramps.json"
const POOL := 3
const SEE := 210.0
const FORGET := 260.0

class Ramp:
	var body: StaticBody3D
	var edge := -1
	var at := Vector2.ZERO
	## The way up.
	var facing := Vector2.UP

var size := Vector3(3.3, 1.75, 7.0)
var ramps: Array[Ramp] = []

var _data := {}
var _graph: RoadGraph
var _city: CityMap
var _player: ArcadeVehicle
var _look := 0.0


func setup(city: CityMap, graph: RoadGraph, player: ArcadeVehicle) -> void:
	_city = city
	_graph = graph
	_player = player
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	size = Vector3(_data.size[0], _data.size[1], _data.size[2])
	var mesh := _model()
	var looks := mesh.build()
	var hull := mesh.build_hull()
	var shape := ConvexPolygonShape3D.new()
	var half := size * 0.5
	shape.points = PackedVector3Array([Vector3(-half.x, 0, half.z), Vector3(half.x, 0, half.z), Vector3(-half.x, 0, -half.z),
			Vector3(half.x, 0, -half.z), Vector3(-half.x, size.y, -half.z), Vector3(half.x, size.y, -half.z)])
	for i in POOL:
		var ramp := Ramp.new()
		ramp.body = StaticBody3D.new()
		ramp.body.collision_layer = ArcadeVehicle.LAYER_GROUND
		ramp.body.collision_mask = 0
		var solid := CollisionShape3D.new()
		solid.shape = shape
		ramp.body.add_child(solid)
		var view := MeshInstance3D.new()
		view.mesh = looks
		view.material_override = Toon.world()
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.add_child(MeshBuilder.outline_node(hull))
		ramp.body.add_child(view)
		add_child(ramp.body)
		_hide(ramp)
		ramps.append(ramp)


func reset() -> void:
	for ramp in ramps:
		_hide(ramp)
	_look = 0.0


func _physics_process(delta: float) -> void:
	if _graph == null:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var free: Array[Ramp] = []
	var used := []
	for ramp in ramps:
		if ramp.edge >= 0 and ramp.at.distance_to(here) > FORGET:
			_hide(ramp)
		if ramp.edge < 0:
			free.append(ramp)
		else:
			used.append(ramp.edge)
	if free.is_empty():
		return
	var best := []
	var middle := Vector2i(floori(here.x / RoadGraph.CELL), floori(here.y / RoadGraph.CELL))
	for x in range(middle.x - 2, middle.x + 3):
		for z in range(middle.y - 2, middle.y + 3):
			for edge: int in _graph.edges_in(Vector2i(x, z)):
				if edge in used or not has_ramp(edge):
					continue
				var pose := pose_on(edge)
				var away := (pose[0] as Vector2).distance_to(here)
				if away < SEE and away > 35.0 and _city.is_loaded(pose[0]):
					best.append([away, edge, pose])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if not best.is_empty():
		_put(free[0], best[0][1], best[0][2])


## Only wide and long streets, and only some of them. Always the same ones.
func has_ramp(edge: int) -> bool:
	if _graph.closed[edge] == 1:
		return false
	var kind := _graph.kind[edge]
	if kind < RoadGraph.Kind.PRIMARY or kind > RoadGraph.Kind.TERTIARY or _graph.length[edge] < float(_data.shortest_street):
		return false
	return posmod(hash(edge * 31 + 7), int(_data.one_in)) == 0 and (_graph.lanes(edge * 2) >= 2 or _graph.lanes(edge * 2 + 1) >= 2)


## Place and direction of the ramp of a street.
func pose_on(edge: int) -> Array:
	var way := edge * 2 if _graph.lanes(edge * 2) >= 2 else edge * 2 + 1
	var lane := posmod(hash(edge), 2) * (_graph.lanes(way) - 1)
	var pose := Clutter._along(_graph.line_of(way), _graph.length[edge] * 0.42)
	var right := (pose[1] as Vector2).orthogonal() * -1.0
	return [pose[0] + right * _graph.lane_offset(way, lane), pose[1]]


func _put(ramp: Ramp, edge: int, pose: Array) -> void:
	ramp.edge = edge
	ramp.at = pose[0]
	ramp.facing = pose[1]
	ramp.body.transform = Transform3D(Basis(Vector3.UP, atan2(-ramp.facing.x, -ramp.facing.y)), Vector3(ramp.at.x, 0, ramp.at.y))
	ramp.body.show()
	ramp.body.reset_physics_interpolation()


func _hide(ramp: Ramp) -> void:
	ramp.edge = -1
	ramp.at = Vector2.INF
	ramp.body.position = Vector3(0, -60, 0)
	ramp.body.hide()


## Height of the ground for the cars, which are not rigid bodies.
func height_at(at: Vector2) -> float:
	for ramp in ramps:
		if ramp.edge < 0 or absf(at.x - ramp.at.x) > 6.0 or absf(at.y - ramp.at.y) > 6.0:
			continue
		var away := at - ramp.at
		var along := away.dot(ramp.facing) / size.z + 0.5
		if along > 0.0 and along < 1.0 and absf(away.cross(ramp.facing)) < size.x * 0.6:
			return along * size.y
	return 0.0


## Planks on oil drums, with arrows painted on them.
func _model() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var half := size * 0.5
	var planks := 6
	for i in planks:
		var from := -half.x + size.x * i / planks + 0.03
		var to := -half.x + size.x * (i + 1) / planks - 0.03
		var color := Color("c98f4e") if i % 2 == 0 else Color("b87c3e")
		var low := 0.03 + (i % 3) * 0.012
		mesh.quad(Vector3(from, low, half.z), Vector3(to, low, half.z), Vector3(to, size.y + low, -half.z), Vector3(from, size.y + low, -half.z), color)
		mesh.quad(Vector3(to, size.y - 0.12, -half.z), Vector3(from, size.y - 0.12, -half.z), Vector3(from, size.y + low, -half.z), Vector3(to, size.y + low, -half.z), color.darkened(0.3))
	# Two big arrows.
	var up := Vector3(0, size.y, -size.z).normalized()
	var lift := Vector3(0, 0.07, 0)
	for k in 2:
		var tip := Vector3(0, size.y * (0.42 + k * 0.4), half.z - size.z * (0.42 + k * 0.4)) + lift
		for side: float in [-1.0, 1.0]:
			var out := Vector3(side * 1.05, 0, 0) - up * 1.0
			var a := tip + out
			var b := tip + out - up * 0.65
			var c := tip - up * 0.65
			if side > 0.0:
				mesh.quad(c, b, a, tip, UiStyle.PINK if k == 0 else UiStyle.YELLOW)
			else:
				mesh.quad(b, c, tip, a, UiStyle.PINK if k == 0 else UiStyle.YELLOW)
	for side: float in [-1.0, 1.0]:
		var x := side * half.x
		var wall := [Vector3(x, 0, half.z), Vector3(x, 0, -half.z), Vector3(x, size.y, -half.z)]
		if side > 0.0:
			mesh.triangle(wall[0], wall[1], wall[2], Color("7a4f2a"))
		else:
			mesh.triangle(wall[1], wall[0], wall[2], Color("7a4f2a"))
	for i in 3:
		var x := (i - 1) * 1.05
		mesh.cylinder(Vector3(x, 0, -half.z + 0.42), Vector3(x, size.y - 0.14, -half.z + 0.42), 0.42, 10, [UiStyle.TEAL, UiStyle.PINK, UiStyle.TEAL][i])
	# The back.
	mesh.quad(Vector3(half.x, 0, -half.z + 0.86), Vector3(-half.x, 0, -half.z + 0.86), Vector3(-half.x, size.y - 0.2, -half.z + 0.86), Vector3(half.x, size.y - 0.2, -half.z + 0.86), Color("5b3a22"))
	var flat: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-half.x, 0, half.z), Vector3(half.x, 0, half.z), Vector3(half.x, 0, -half.z), Vector3(-half.x, 0, -half.z)]),
		PackedVector3Array([Vector3(-half.x, 0.05, half.z), Vector3(half.x, 0.05, half.z), Vector3(half.x, size.y, -half.z), Vector3(-half.x, size.y, -half.z)])]
	var out: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]),
		PackedVector3Array([Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)])]
	mesh.hull_rings(flat, out)
	return mesh
