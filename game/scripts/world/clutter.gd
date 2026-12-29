class_name Clutter
extends Node3D
## Things that fly when you hit them: the buckets and crates that keep a parking place, cones of
## a street repair, and barrels. The map does not have them, so they are placed along the real
## streets, always the same ones. One MultiMesh per kind, and only flying things cost time.

signal smashed(kind: String, at: Vector3)

const KINDS := ["cubeta", "huacal", "cono", "tambo"]
const MOST := 26
const SEE := 130.0
const FORGET := 165.0
const OUTLINE_VIEW := 38.0
const GRAVITY := 17.0
const CELL_LOOK := 0.35

class Item:
	var kind := 0
	var at := Vector3.ZERO
	var basis := Basis.IDENTITY
	var speed := Vector3.ZERO
	var axis := Vector3.RIGHT
	var spin := 0.0
	var flying := false
	var hit := false
	## Which place this is, so it does not come back while the player is near.
	var key := 0

var items: Array[Item] = []

var _graph: RoadGraph
var _city: CityMap
var _player: ArcadeVehicle
var _meshes: Array[MultiMeshInstance3D] = []
var _lines: Array[MultiMeshInstance3D] = []
var _look := 0.0
var _dirty := true
var _taken := {}
var _ray := PhysicsRayQueryParameters3D.new()


func setup(city: CityMap, graph: RoadGraph, player: ArcadeVehicle) -> void:
	_city = city
	_graph = graph
	_player = player
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL | ArcadeVehicle.LAYER_POST | ArcadeVehicle.LAYER_PROP
	_ray.hit_from_inside = true
	for kind: String in KINDS:
		var mesh := _model(kind)
		_meshes.append(_many(mesh.build(), Toon.world()))
		_lines.append(_many(mesh.build_hull(), Toon.outline()))


func reset() -> void:
	items.clear()
	_taken.clear()
	_look = 0.0
	_dirty = true


func _physics_process(delta: float) -> void:
	if _graph == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = CELL_LOOK
		_refresh()
		_dirty = true
	var here := _player.global_position
	var speed := _player.linear_velocity
	var into := _player.global_transform.affine_inverse()
	var half := _player.spec.collision_size * 0.5
	for item in items:
		if item.flying:
			_fly(item, delta)
			_dirty = true
		elif item.at.distance_squared_to(here) < 14.0:
			var local := into * item.at
			if absf(local.x) < half.x + 0.3 and absf(local.z) < half.z + 0.3 and local.y > -1.4 and local.y < 1.6:
				if speed.length() > 1.5:
					_hit(item, speed, local)
				else:
					# Slowly it only shoves them aside.
					var over := half.x + 0.3 - absf(local.x)
					var behind := half.z + 0.3 - absf(local.z)
					var out := Vector3(signf(local.x) * over, 0, 0) if over < behind else Vector3(0, 0, signf(local.z) * behind)
					out = _player.global_basis * out
					item.at += Vector3(out.x, 0, out.z)
					_dirty = true
	if _dirty:
		_draw_all()
		_dirty = false


func _hit(item: Item, speed: Vector3, local: Vector3) -> void:
	var side := _player.global_basis.x * (signf(local.x) if absf(local.x) > 0.1 else (1.0 if randf() < 0.5 else -1.0))
	item.speed = speed * randf_range(0.9, 1.35) + side * randf_range(0.5, 4.5) + Vector3.UP * randf_range(3.5, 6.0 + speed.length() * 0.18)
	item.axis = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized()
	item.spin = randf_range(6.0, 17.0)
	item.flying = true
	if not item.hit:
		item.hit = true
		smashed.emit(KINDS[item.kind], item.at)


## Another car runs over it. No points for the player.
func knock(item: Item, speed: Vector3, side: Vector3) -> void:
	item.speed = speed * randf_range(0.6, 1.0) + side * randf_range(1.0, 3.0) + Vector3.UP * randf_range(2.0, 3.5 + speed.length() * 0.12)
	item.axis = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized()
	item.spin = randf_range(5.0, 12.0)
	item.flying = true


func _fly(item: Item, delta: float) -> void:
	item.speed.y -= GRAVITY * delta
	item.at += item.speed * delta
	item.basis = Basis(item.axis, item.spin * delta) * item.basis
	if item.at.y < 0.12 and item.speed.y < 0.0:
		item.at.y = 0.12
		item.speed = Vector3(item.speed.x * 0.55, -item.speed.y * 0.42, item.speed.z * 0.55)
		item.spin *= 0.55
		if item.speed.length() < 1.2:
			item.flying = false
			item.basis = item.basis.orthonormalized()


## Forget what is far, and put things where the player is going.
func _refresh() -> void:
	var here := _player.global_position
	for i in range(items.size() - 1, -1, -1):
		if items[i].at.distance_to(here) > FORGET:
			items.remove_at(i)
			_dirty = true
	var middle := Vector2i(floori(here.x / RoadGraph.CELL), floori(here.z / RoadGraph.CELL))
	for x in range(middle.x - 1, middle.x + 2):
		for z in range(middle.y - 1, middle.y + 2):
			for edge in _graph.edges_in(Vector2i(x, z)):
				if not _taken.has(edge):
					_fill(edge, here)
	for edge: int in _taken.keys():
		if (_taken[edge] as Vector2).distance_to(Vector2(here.x, here.z)) > SEE * 2.6:
			_taken.erase(edge)


func _fill(edge: int, here: Vector3) -> void:
	var line := _graph.line_of(edge * 2)
	if _graph.length[edge] < 45.0 or _graph.kind[edge] <= RoadGraph.Kind.LINK or _graph.closed[edge] == 1:
		_taken[edge] = line[0]
		return
	var center := line[line.size() / 2]
	if center.distance_to(Vector2(here.x, here.z)) > SEE or not _city.is_loaded(center):
		return
	_taken[edge] = center
	var rng := RandomNumberGenerator.new()
	rng.seed = edge * 7919 + 13
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var walked := rng.randf_range(16.0, 30.0)
	var small := _graph.kind[edge] >= RoadGraph.Kind.STREET
	while walked < _graph.length[edge] - 16.0:
		if rng.randf() < (0.75 if small else 0.55):
			_group(edge, line, walked, side, small, rng)
		if rng.randf() < 0.5:
			side = -side
		walked += rng.randf_range(20.0, 42.0)


func _group(edge: int, line: PackedVector2Array, walked: float, side: float, small: bool, rng: RandomNumberGenerator) -> void:
	var kinds: Array = []
	var gap := 1.1
	match rng.randi() % 4:
		0: kinds = [0, 1, 0] if small else [2, 2, 2, 2, 3]
		1: kinds = [1, 1, 1]
		2: kinds = [0, 1] if small else [3, 2, 3]
		3: kinds = [2, 3, 2] if small else [2, 2, 2]
	if not small or kinds.has(2):
		gap = 2.6
	var away := side * (_graph.width[edge] * 0.5 - 0.65)
	for i in kinds.size():
		var pose := _along(line, walked + i * gap)
		var right := (pose[1] as Vector2).orthogonal() * -1.0
		var spot: Vector2 = pose[0] + right * (away - side * (0.0 if kinds[0] != 2 else i * 0.25))
		_add(kinds[i], Vector3(spot.x, 0.0, spot.y), rng, edge)
		if kinds[i] == 1 and i == 1:
			# A second crate on top.
			_add(1, Vector3(spot.x, 0.34, spot.y), rng, edge)


static func _along(line: PackedVector2Array, meters: float) -> Array:
	for i in range(1, line.size()):
		var piece := line[i - 1].distance_to(line[i])
		if meters <= piece or i == line.size() - 1:
			return [line[i - 1].lerp(line[i], clampf(meters / maxf(piece, 0.01), 0.0, 1.0)), line[i - 1].direction_to(line[i])]
		meters -= piece
	return [line[0], Vector2.UP]


func _add(kind: int, at: Vector3, rng: RandomNumberGenerator, edge: int) -> void:
	var many := 0
	for item in items:
		many += int(item.kind == kind)
	if many >= MOST:
		return
	# Not inside a parked car or a post.
	_ray.from = at + Vector3.UP * 3.0
	_ray.to = at + Vector3.UP * 0.4
	if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		return
	var item := Item.new()
	item.kind = kind
	item.at = at
	item.key = edge
	item.basis = Basis(Vector3.UP, rng.randf() * TAU)
	items.append(item)
	_dirty = true


func _draw_all() -> void:
	var here := _player.global_position
	for kind in KINDS.size():
		var used := 0
		var near := 0
		for item in items:
			if item.kind != kind or used >= MOST:
				continue
			var pose := Transform3D(item.basis, item.at)
			_meshes[kind].multimesh.set_instance_transform(used, pose)
			used += 1
			# Far away nobody sees the outlines.
			if item.at.distance_squared_to(here) < OUTLINE_VIEW * OUTLINE_VIEW:
				_lines[kind].multimesh.set_instance_transform(near, pose)
				near += 1
		_meshes[kind].multimesh.visible_instance_count = used
		_meshes[kind].visible = used > 0
		_lines[kind].multimesh.visible_instance_count = near
		_lines[kind].visible = near > 0 and GameSettings.quality != GameSettings.Quality.LOW


func _many(mesh: ArrayMesh, material: Material) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = MOST
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9000, -1, -9000), Vector3(18000, 30, 18000))
	node.hide()
	add_child(node)
	return node


static func _model(kind: String) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	match kind:
		"cubeta":
			# A paint bucket with a broomstick and a rag: this place is taken.
			mesh.cylinder(Vector3.ZERO, Vector3(0, 0.42, 0), 0.17, 8, Color("f4f0e6"), 0.22, Color("8a8f99"), true)
			mesh.box(Vector3(0.03, 0.85, 0), Vector3(0.04, 1.1, 0.04), Color("b98146"))
			mesh.box(Vector3(-0.02, 1.32, 0), Vector3(0.34, 0.24, 0.03), Color("ff4f6d"), true)
		"huacal":
			for level in 3:
				var y := 0.06 + level * 0.12
				for turn in 2:
					for way: float in [-1.0, 1.0]:
						var place := Vector3(0, y, way * 0.2) if turn == 0 else Vector3(way * 0.29, y, 0)
						mesh.box(place, Vector3(0.62, 0.085, 0.03) if turn == 0 else Vector3(0.03, 0.085, 0.4), Color("d9a45f") if level != 1 else Color("c78d49"))
			mesh.box(Vector3(0, 0.03, 0), Vector3(0.56, 0.03, 0.38), Color("9c6b34"))
			mesh.hull_box(Vector3(0, 0.17, 0), Vector3(0.64, 0.34, 0.43))
		"cono":
			mesh.box(Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), Color("e8561f"))
			mesh.cylinder(Vector3(0, 0.06, 0), Vector3(0, 0.34, 0), 0.19, 8, Color("ff6a2b"), 0.125, Color("ff6a2b"), true)
			mesh.cylinder(Vector3(0, 0.34, 0), Vector3(0, 0.52, 0), 0.125, 8, Color("fff3d6"), 0.085, Color("fff3d6"), true)
			mesh.cylinder(Vector3(0, 0.52, 0), Vector3(0, 0.78, 0), 0.085, 8, Color("ff6a2b"), 0.03, Color("ff6a2b"), true)
		"tambo":
			mesh.cylinder(Vector3.ZERO, Vector3(0, 0.3, 0), 0.29, 10, Color("ff8a3d"), 0.29, Color("ff8a3d"), true)
			mesh.cylinder(Vector3(0, 0.3, 0), Vector3(0, 0.56, 0), 0.31, 10, Color("fff3d6"), 0.31, Color("fff3d6"), true)
			mesh.cylinder(Vector3(0, 0.56, 0), Vector3(0, 0.88, 0), 0.29, 10, Color("ff8a3d"), 0.29, Color("4a3340"), true)
	return mesh
