class_name TestBlock
extends Node3D
## An invented practice area: six blocks, an avenue with a camellón, topes, potholes,
## a ramp and props to knock over. It is not a map of a real place.

const DATA_PATH := "res://data/world/test_block.json"
const AVENUE_HALF := 11.0
const BLOCK_LENGTH := 100.0
const BLOCK_DEPTH := 36.0
const STREET := 10.0
const SIDEWALK := 1.5
const CURB := 0.15
const EDGE_X := AVENUE_HALF + BLOCK_LENGTH + STREET
const EDGE_Z := BLOCK_DEPTH * 1.5 + STREET * 2.0
const LOTS := 12
const ASPHALT := Color("6d6580")
const SIDEWALK_COLOR := Color("e3cdbd")
const CURB_COLOR := Color("ffd23f")
const PAINT := Color("fff3d6")
const GRASS := Color("8fc74e")
const POLE := Color("a89a9a")
const WIRE := Color("33263d")

var spawn := Transform3D.IDENTITY
var potholes: Array[Vector3] = []
var pothole_depth := 0.0
var vertex_count := 0

var _data := {}
var _rng := RandomNumberGenerator.new()
var _sidewalks: Array[Rect2] = []


## Build in steps, so the loading screen can draw between them.
func build(after_step: Callable) -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_rng.seed = int(_data.seed)
	spawn.origin = Vector3(_data.spawn[0], _data.spawn[1], _data.spawn[2])
	pothole_depth = _data.pothole_depth
	for hole: Array in _data.potholes:
		potholes.append(Vector3(hole[0], hole[1], hole[2]))
	_build_ground()
	await after_step.call()
	for row in 3:
		for side: float in [-1.0, 1.0]:
			_build_block(side, (row - 1) * (BLOCK_DEPTH + STREET))
			await after_step.call()
	_build_edges()
	await after_step.call()
	_build_street_details()
	_build_props()
	_build_sky()


func _build_ground() -> void:
	var mesh := MeshBuilder.new()
	var x := EDGE_X + 12.0
	var z := EDGE_Z + 12.0
	# Tiles, so fog computed per corner stays correct.
	var tiles := 10
	for i in tiles:
		for j in tiles:
			var a := Vector3(lerpf(-x, x, float(i) / tiles), 0, lerpf(z, -z, float(j) / tiles))
			var c := Vector3(lerpf(-x, x, (i + 1.0) / tiles), 0, lerpf(z, -z, (j + 1.0) / tiles))
			mesh.quad(a, Vector3(c.x, 0, a.z), c, Vector3(a.x, 0, c.z), ASPHALT)
	_add(mesh)
	var ground := _static_body(ArcadeVehicle.LAYER_GROUND)
	_box_shape(ground, Vector3(0, -1, 0), Vector3(x * 2, 2, z * 2))


func _build_block(side: float, z: float) -> void:
	var center := Vector3(side * (AVENUE_HALF + BLOCK_LENGTH * 0.5), 0, z)
	_sidewalk(Rect2(center.x - BLOCK_LENGTH * 0.5, z - BLOCK_DEPTH * 0.5, BLOCK_LENGTH, BLOCK_DEPTH))
	var length := BLOCK_LENGTH - SIDEWALK * 2.0
	var depth := BLOCK_DEPTH * 0.5 - SIDEWALK
	var lot := length / LOTS
	var shadows: Array[PackedVector2Array] = []
	# Two meshes per block, so the camera can cull half of it.
	for half in 2:
		var mesh := MeshBuilder.new()
		for i in range(half * LOTS / 2, (half + 1) * LOTS / 2):
			for facing: float in [-1.0, 1.0]:
				var x := center.x - length * 0.5 + (i + 0.5) * lot
				var front := z + facing * (BLOCK_DEPTH * 0.5 - SIDEWALK)
				var turn := Basis.IDENTITY if facing > 0 else Basis(Vector3.UP, PI)
				var height := HouseBuilder.add(mesh, Transform3D(turn, Vector3(x, CURB, front)), lot, depth, _rng)
				var min_z := minf(front, front - facing * depth)
				shadows.append(_shadow_outline(Rect2(x - lot * 0.5, min_z, lot, depth), height))
		mesh.transform = Transform3D.IDENTITY
		if half == (0 if side > 0 else 1):
			_murals(mesh, side, z)
		_add(mesh)
	_ground_shadows(shadows)
	var body := _static_body(ArcadeVehicle.LAYER_WALL)
	_box_shape(body, center + Vector3.UP * 6, Vector3(length, 12, depth * 2.0))


## Two murals on the end wall that faces the avenue.
func _murals(mesh: MeshBuilder, side: float, z: float) -> void:
	var x := side * (AVENUE_HALF + SIDEWALK - 0.04)
	for i in 2:
		var middle := z + (i * 2 - 1) * 8.0
		var left := Vector3(x, CURB + 0.05, middle - side * 2.7)
		var right := Vector3(x, CURB + 0.05, middle + side * 2.7)
		mesh.quad(left, right, right + Vector3.UP * 5.2, left + Vector3.UP * 5.2, Color.WHITE,
				Toon.mural_uv(i))


## Rows of houses around the outside, facing in.
func _build_edges() -> void:
	var long := (EDGE_X + SIDEWALK) * 2.0
	var short := (EDGE_Z + SIDEWALK) * 2.0
	for facing: float in [-1.0, 1.0]:
		_edge(Vector3(0, 0, facing * EDGE_Z), 0.0 if facing < 0 else PI, long, 28)
		_edge(Vector3(facing * EDGE_X, 0, 0), PI / 2 if facing < 0 else -PI / 2, short, 18)


func _edge(at: Vector3, turn: float, length: float, lots: int) -> void:
	var facing := Basis(Vector3.UP, turn)
	var lot := length / lots
	var depth := 9.0
	var wall := at + facing * Vector3(0, 0, -SIDEWALK)
	var walk := (facing * Vector3(length, 0, SIDEWALK)).abs()
	var middle := at + facing * Vector3(0, 0, -SIDEWALK * 0.5)
	_sidewalk(Rect2(middle.x - walk.x * 0.5, middle.z - walk.z * 0.5, walk.x, walk.z))
	var shadows: Array[PackedVector2Array] = []
	for part in 2:
		var mesh := MeshBuilder.new()
		for i in range(part * lots / 2, (part + 1) * lots / 2):
			var front := wall + facing * Vector3(-length * 0.5 + (i + 0.5) * lot, CURB, 0)
			var height := HouseBuilder.add(mesh, Transform3D(facing, front), lot, depth, _rng)
			var size := (facing * Vector3(lot, 0, depth)).abs()
			var middle_lot := front + facing * Vector3(0, 0, -depth * 0.5)
			shadows.append(_shadow_outline(Rect2(middle_lot.x - size.x * 0.5, middle_lot.z - size.z * 0.5, size.x, size.z), height))
		_add(mesh)
	_ground_shadows(shadows)
	var body := _static_body(ArcadeVehicle.LAYER_WALL)
	body.transform = Transform3D(facing, wall)
	_box_shape(body, Vector3(0, 10, -depth * 0.5), Vector3(length + depth * 2.0, 20, depth))


func _sidewalk(area: Rect2) -> void:
	_sidewalks.append(area)
	var mesh := MeshBuilder.new()
	var center := area.get_center()
	mesh.box(Vector3(center.x, CURB * 0.5, center.y), Vector3(area.size.x, CURB, area.size.y),
			CURB_COLOR, false, SIDEWALK_COLOR)
	_add(mesh)
	var body := _static_body(ArcadeVehicle.LAYER_GROUND)
	_box_shape(body, Vector3(center.x, CURB * 0.5, center.y), Vector3(area.size.x, CURB, area.size.y))


## The footprint of a building swept along the sun direction.
func _shadow_outline(footprint: Rect2, height: float) -> PackedVector2Array:
	var shift := -Vector2(Toon.SUN.x, Toon.SUN.z) / Toon.SUN.y * height
	var points := PackedVector2Array()
	for corner: Vector2 in [footprint.position, Vector2(footprint.end.x, footprint.position.y),
			footprint.end, Vector2(footprint.position.x, footprint.end.y)]:
		points.append(corner)
		points.append(corner + shift)
	return Geometry2D.convex_hull(points)


## Merge the outlines, so overlaps do not get darker, and lay them on road and sidewalk.
func _ground_shadows(outlines: Array[PackedVector2Array]) -> void:
	var merged: Array[PackedVector2Array] = []
	for outline in outlines:
		# convex_hull repeats the first point; merging needs an open, slightly grown shape.
		var shape := outline.slice(0, outline.size() - 1)
		var grown := Geometry2D.offset_polygon(shape, 0.02)
		if not grown.is_empty():
			shape = grown[0]
		var rest: Array[PackedVector2Array] = []
		for other in merged:
			var union := Geometry2D.merge_polygons(shape, other)
			var outer: Array[PackedVector2Array] = []
			for polygon in union:
				if not Geometry2D.is_polygon_clockwise(polygon):
					outer.append(polygon)
			if outer.size() == 1:
				shape = outer[0]
			else:
				rest.append(other)
		rest.append(shape)
		merged = rest
	var vertices := PackedVector3Array()
	for polygon in merged:
		_flat(vertices, polygon, 0.025)
		for area in _sidewalks:
			var walk := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y),
					area.end, Vector2(area.position.x, area.end.y)])
			for piece in Geometry2D.intersect_polygons(polygon, walk):
				_flat(vertices, piece, CURB + 0.02)
	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Toon.shadow()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _flat(vertices: PackedVector3Array, polygon: PackedVector2Array, y: float) -> void:
	for index in Geometry2D.triangulate_polygon(polygon):
		vertices.append(Vector3(polygon[index].x, y, polygon[index].y))


func _build_street_details() -> void:
	var paint := MeshBuilder.new()
	var solids := MeshBuilder.new()
	var solid_body := _static_body(ArcadeVehicle.LAYER_WALL)
	var ground_body := _static_body(ArcadeVehicle.LAYER_GROUND)
	# Lane dashes on the cross streets and the outer streets.
	for street_z: float in [-69.0, -23.0, 23.0, 69.0]:
		var x := -108.0
		while x < 108.0:
			if absf(x) > 16.0:
				_mark(paint, Vector3(x, 0, street_z), Vector2(2.4, 0.16))
			x += 6.0
		for side: float in [-1.0, 1.0]:
			if absf(street_z) < 30.0:
				for i in 8:
					_mark(paint, Vector3(side * 9.0, 0, street_z - 4.2 + i * 1.2), Vector2(2.6, 0.6))
	for street_x: float in [-116.0, 116.0]:
		var z := -60.0
		while z < 62.0:
			_mark(paint, Vector3(street_x, 0, z), Vector2(0.16, 2.4))
			z += 6.0
	for tope: Dictionary in _data.topes:
		_tope(solids, ground_body, tope)
	for hole in potholes:
		_pothole(paint, hole)
	for ramp: Dictionary in _data.ramps:
		_ramp(solids, ground_body, ramp)
	# Camellón with trees.
	for row in 3:
		var z := (row - 1) * (BLOCK_DEPTH + STREET)
		var size := Vector3(3.0, 0.3, BLOCK_DEPTH - 2.0)
		solids.box(Vector3(0, 0.15, z), size, CURB_COLOR, true, GRASS)
		_box_shape(solid_body, Vector3(0, 0.6, z), Vector3(size.x, 1.2, size.z))
		for i in 4:
			_tree(solids, Vector3(0, 0.3, z - 13.0 + i * 8.6))
	for side: float in [-1.0, 1.0]:
		_wires(solids, solid_body, side * (AVENUE_HALF + 0.5))
	_papel_picado(solids)
	_add(paint)
	_add(solids)


func _mark(mesh: MeshBuilder, at: Vector3, size: Vector2, color := PAINT, y := 0.012) -> void:
	var h := size * 0.5
	mesh.quad(at + Vector3(-h.x, y, h.y), at + Vector3(h.x, y, h.y),
			at + Vector3(h.x, y, -h.y), at + Vector3(-h.x, y, -h.y), color)


func _tope(mesh: MeshBuilder, body: StaticBody3D, tope: Dictionary) -> void:
	var turn := Basis.IDENTITY if tope.across_x else Basis(Vector3.UP, PI / 2)
	var place := Transform3D(turn, Vector3(tope.position[0], 0, tope.position[1]))
	var height := 0.17
	var foot := 1.1
	var flat := 0.35
	var half := STREET * 0.5 - 0.2
	mesh.transform = place
	var stripes := 8
	for i in stripes:
		var a := -half + half * 2.0 * i / stripes
		var b := a + half * 2.0 / stripes
		var color := Color("ffd23f") if i % 2 == 0 else Color("3a2b45")
		mesh.quad(Vector3(a, 0, foot), Vector3(b, 0, foot), Vector3(b, height, flat), Vector3(a, height, flat), color)
		mesh.quad(Vector3(a, height, flat), Vector3(b, height, flat), Vector3(b, height, -flat), Vector3(a, height, -flat), color)
		mesh.quad(Vector3(a, height, -flat), Vector3(b, height, -flat), Vector3(b, 0, -foot), Vector3(a, 0, -foot), color)
	mesh.transform = Transform3D.IDENTITY
	var points := PackedVector3Array()
	for x: float in [-half, half]:
		for corner: Vector2 in [Vector2(0, foot), Vector2(height, flat), Vector2(height, -flat), Vector2(0, -foot)]:
			points.append(place * Vector3(x, corner.x, corner.y))
	_convex_shape(body, points)


func _pothole(mesh: MeshBuilder, hole: Vector3) -> void:
	for ring: Array in [[1.25, Color("544c66"), 0.013], [1.0, Color("2f2740"), 0.018], [0.55, Color("7ea6c9"), 0.023]]:
		var previous := Vector3.ZERO
		for i in 10:
			var angle := TAU * i / 9
			var wobble := 1.0 + 0.14 * sin(i % 9 * 2.7 + hole.x)
			var point := Vector3(hole.x + cos(angle) * hole.z * ring[0] * wobble, ring[2],
					hole.y - sin(angle) * hole.z * ring[0] * wobble)
			if i > 0:
				mesh.triangle(Vector3(hole.x, ring[2], hole.y), previous, point, ring[1])
			previous = point


## A plank ramp that rises toward its -Z side.
func _ramp(mesh: MeshBuilder, body: StaticBody3D, ramp: Dictionary) -> void:
	var size := Vector3(ramp.size[0], ramp.size[1], ramp.size[2])
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(ramp.heading_degrees)),
			Vector3(ramp.position[0], 0, ramp.position[1]))
	mesh.transform = place
	var h := size * 0.5
	var planks := 6
	for i in planks:
		var a := -h.x + size.x * i / planks
		var b := a + size.x / planks
		var color := Color("d99a5b") if i % 2 == 0 else Color("c17f43")
		mesh.quad(Vector3(a, 0, h.z), Vector3(b, 0, h.z), Vector3(b, size.y, -h.z), Vector3(a, size.y, -h.z), color)
	mesh.quad(Vector3(h.x, 0, -h.z), Vector3(-h.x, 0, -h.z), Vector3(-h.x, size.y, -h.z), Vector3(h.x, size.y, -h.z), Color("8a5a33"))
	mesh.triangle(Vector3(h.x, 0, h.z), Vector3(h.x, 0, -h.z), Vector3(h.x, size.y, -h.z), Color("a86c3a"))
	mesh.triangle(Vector3(-h.x, 0, -h.z), Vector3(-h.x, 0, h.z), Vector3(-h.x, size.y, -h.z), Color("a86c3a"))
	mesh.transform = Transform3D.IDENTITY
	var points := PackedVector3Array()
	for x: float in [-h.x, h.x]:
		points.append(place * Vector3(x, 0, h.z))
		points.append(place * Vector3(x, 0, -h.z))
		points.append(place * Vector3(x, size.y, -h.z))
	_convex_shape(body, points)


func _tree(mesh: MeshBuilder, at: Vector3) -> void:
	var tall := _rng.randf_range(2.2, 3.0)
	mesh.cylinder(at, at + Vector3(0, tall, 0), 0.16, 6, Color("fff3e0"))
	var green: Color = [Color("4fa85a"), Color("6cbf4b"), Color("3f9a6b")][_rng.randi() % 3]
	var middle := at + Vector3(0, tall + 0.7, 0)
	mesh.cylinder(middle - Vector3(0, 1.1, 0), middle, 0.7, 7, green, 1.5)
	mesh.cylinder(middle, middle + Vector3(0, 1.3, 0), 1.5, 7, green, 0.5)
	# One outline around both halves of the crown.
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for ring: Vector3 in [Vector3(0.0, -1.1, -1), Vector3(0.7, -1.1, -1), Vector3(1.5, 0, 0), Vector3(0.5, 1.3, 1), Vector3(0.0, 1.3, 1)]:
		var row := PackedVector3Array()
		var out := PackedVector3Array()
		for i in 7:
			# Same corner order as MeshBuilder.cylinder with an upward axis.
			var around := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * i / 7)
			row.append(middle + around * ring.x + Vector3(0, ring.y, 0))
			out.append((around * signf(ring.x) + Vector3(0, ring.z, 0)).normalized())
		points.append(row)
		normals.append(out)
	mesh.hull_rings(points, normals)


## Poles along the avenue with sagging wires.
func _wires(mesh: MeshBuilder, body: StaticBody3D, x: float) -> void:
	var last := Vector3.INF
	for z: float in [-60.0, -32.0, -14.0, 14.0, 32.0, 60.0]:
		var foot := Vector3(x, CURB, z)
		mesh.cylinder(foot, foot + Vector3(0, 8.4, 0), 0.16, 6, POLE, 0.11)
		mesh.box(foot + Vector3(0, 7.8, 0), Vector3(1.8, 0.12, 0.12), Color("8a5a33"))
		if int(z) % 32 == 0:
			mesh.cylinder(foot + Vector3(0.35, 6.2, 0), foot + Vector3(0.35, 7.2, 0), 0.32, 8, Color("8c93a8"))
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.18
		cylinder.height = 6.0
		shape.shape = cylinder
		shape.position = foot + Vector3(0, 3, 0)
		body.add_child(shape)
		if last != Vector3.INF:
			for wire: Vector3 in [Vector3(-0.8, 7.9, 0), Vector3(0.0, 7.9, 0), Vector3(0.8, 7.9, 0), Vector3(0.15, 6.0, 0)]:
				_hang(mesh, last + wire, foot + wire, 0.7 if wire.y > 7 else 1.1, 0.05)
		last = foot


func _hang(mesh: MeshBuilder, from: Vector3, to: Vector3, sag: float, width: float) -> void:
	var previous := from
	for i in range(1, 7):
		var t := i / 6.0
		var point := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		mesh.ribbon(previous, point, Vector3(0, width, 0), WIRE)
		previous = point


## Strings of papel picado across the avenue.
func _papel_picado(mesh: MeshBuilder) -> void:
	var colors := [Color("ff4f8b"), Color("ffd23f"), Color("2ec4b6"), Color("8b5cf6"), Color("ff7f3f")]
	for z: float in [-9.0, 0.0, 9.0]:
		var from := Vector3(-AVENUE_HALF - 1.4, 6.6, z)
		var to := Vector3(AVENUE_HALF + 1.4, 6.6, z)
		_hang(mesh, from, to, 0.9, 0.03)
		for i in 22:
			var t := (i + 0.5) / 22.0
			var top := from.lerp(to, t) + Vector3.DOWN * 0.9 * 4.0 * t * (1.0 - t)
			mesh.ribbon(top + Vector3(-0.42, -0.34, 0), top + Vector3(0.42, -0.34, 0), Vector3(0, 0.62, 0), colors[i % 5])


func _build_props() -> void:
	var cone := MeshBuilder.new()
	cone.box(Vector3(0, 0.04, 0), Vector3(0.5, 0.08, 0.5), Color("ff6a2b"), true)
	cone.cylinder(Vector3(0, 0.08, 0), Vector3(0, 0.75, 0), 0.19, 8, Color("ff6a2b"), 0.04, Color("ff6a2b"), true)
	cone.cylinder(Vector3(0, 0.34, 0), Vector3(0, 0.5, 0), 0.155, 8, Color("fff3d6"), 0.115)
	var crate := MeshBuilder.new()
	crate.box(Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.9), Color("e0a565"), true)
	for z: float in [-0.46, 0.46]:
		crate.box(Vector3(0, 0.45, z), Vector3(0.9, 0.14, 0.02), Color("b97a3c"))
	for at: Array in _data.cones:
		_prop(cone, at, Vector3(0.4, 0.75, 0.4), 4.0)
	for at: Array in _data.crates:
		_prop(crate, at, Vector3(0.9, 0.9, 0.9), 14.0)


func _prop(mesh: MeshBuilder, at: Array, size: Vector3, weight: float) -> void:
	var body := RigidBody3D.new()
	body.mass = weight
	body.collision_layer = ArcadeVehicle.LAYER_PROP
	body.collision_mask = ArcadeVehicle.LAYER_GROUND | ArcadeVehicle.LAYER_WALL | ArcadeVehicle.LAYER_PROP | 8
	body.position = Vector3(at[0], 0.02, at[1])
	body.add_child(mesh.to_node(Toon.world()))
	_box_shape(body, Vector3(0, size.y * 0.5, 0), size)
	add_child(body)


func _build_sky() -> void:
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 250.0
	sphere.height = 500.0
	sphere.radial_segments = 24
	sphere.rings = 12
	dome.mesh = sphere
	dome.material_override = Toon.sky()
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.name = "Sky"
	add_child(dome)


func _add(mesh: MeshBuilder) -> void:
	vertex_count += mesh.vertex_count()
	add_child(mesh.to_node(Toon.world()))


func _static_body(layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body


func _box_shape(body: PhysicsBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)


func _convex_shape(body: StaticBody3D, points: PackedVector3Array) -> void:
	var shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = points
	shape.shape = convex
	body.add_child(shape)
