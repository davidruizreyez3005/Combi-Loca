class_name CityMap
extends Node3D
## The whole municipality of Neza, from OpenStreetMap data. Chunks load around the player in a
## worker thread and enter the scene one piece per frame, to avoid stutter.

const DATA_PATH := "res://data/world/neza/"
const LOAD_DISTANCE := 320.0
const DROP_DISTANCE := 400.0
## At high speed, streets up to this much farther ahead load too. Must fit inside DROP_DISTANCE.
const LOOK_AHEAD := 60.0
## Pieces that enter the scene each second. A slow phone puts in more per frame, up to PIECES_MOST,
## or the streets would come too late for a fast vehicle.
const PIECES_PER_SECOND := 60.0
const PIECES_MOST := 3
const PIECE_MILLISECONDS := 7
## Detail distance for low, medium and high graphics.
const DETAIL := [0.75, 1.0, 1.45]
## Landmarks are seen from this many times their size.
const LANDMARK_VIEW := 9.0
## Landmarks that are only seen up to this distance get a simple version from STATUE_CLOSE on.
const STATUE_VIEW := 230.0
const STATUE_CLOSE := 34.0
## Outlines of houses, trees and props are not worth drawing farther away.
const OUTLINE_VIEW := 95.0
const SIGN_DISTANCE := 60.0
const SIGNS_SHOWN := 3

var spawn := Transform3D.IDENTITY
var potholes: Array[Vector3] = []
var pothole_depth := 0.14
var vertex_count := 0
## How much of the start is done, from 0 to 1, for the loading screen.
var progress := 0.0
## What the player drives. Chunks follow it.
var focus: ArcadeVehicle
var crowd := Crowd.new()
## The people of the tianguis, in the same form.
var more_people := Callable()

var _index := {}
var _stock := ModelStock.new()
var _known := {}
## Vector2i -> Node3D for chunks that are in the scene.
var _chunks := {}
var _builders := {}
var _task := -1
var _task_key := Vector2i.ZERO
var _task_builder: ChunkBuilder
## Pieces that wait to enter the scene, as [chunk node, what to do].
var _queue: Array = []
var _sign_labels: Array[Node3D] = []
var _sign_timer := 0.0
var _look := 0.0


func build(after_step: Callable) -> void:
	add_to_group("settings")
	_index = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH + "index.json"))
	for kind: String in CitySound.SOURCES:
		_stock.loud.append((_index.prop_kinds as Array).find(kind))
	for key: Array in _index.chunks:
		_known[Vector2i(int(key[0]), int(key[1]))] = true
	var start: Array = _index.spawn
	spawn = Transform3D(Basis(Vector3.UP, deg_to_rad(start[2])), Vector3(start[0], 0.4, start[1]))
	while not _stock.build_step(_index.prop_kinds):
		progress = 0.35 * _stock.done(_index.prop_kinds)
		await after_step.call()
	add_child(crowd)
	for kind: String in _index.people_kinds:
		crowd.add_kind(ModelLibrary.build_mesh(kind, true))
		await after_step.call()
	for info: Dictionary in _index.landmarks:
		_build_landmark(info)
		progress += 0.25 / _index.landmarks.size()
		await after_step.call()
	add_child(StreetKit.sky())
	for i in SIGNS_SHOWN:
		_sign_labels.append(_make_sign())
	await load_around(spawn.origin, func() -> void:
		# About nine chunks are close enough to load. Each has some pieces that wait in the queue.
		progress = minf(0.6 + 0.4 * _chunks.size() / 9.0 - 0.0005 * _queue.size(), 0.99)
		await after_step.call())


func _process(delta: float) -> void:
	if focus == null:
		return
	var at := focus.global_position
	# Pieces that wait come one per frame. Looking for new ones is slower and can wait.
	_look -= delta
	if not _queue.is_empty() or _look <= 0.0:
		_look = 0.12
		var ahead := focus.linear_velocity * Vector3(1, 0, 1) * 1.5
		_update_chunks(at, false, at + ahead.limit_length(LOOK_AHEAD), clampi(ceili(delta * PIECES_PER_SECOND - 0.3), 1, PIECES_MOST))
	crowd.update(delta, at, _people_near, focus)
	_sign_timer -= delta
	if _sign_timer <= 0.0:
		_sign_timer = 0.3
		_update_signs(at)


## Load everything near a place, as fast as possible.
func load_around(at: Vector3, after_step: Callable) -> void:
	set_process(false)
	while not _update_chunks(at, true):
		await after_step.call()
	set_process(true)


## Trees in the squares around a place.
func trees_near(at: Vector3) -> int:
	var count := 0
	var step := ChunkBuilder.SIZE / ChunkBuilder.NEAR_CELLS
	var middle := Vector2i(floori(at.x / step), floori(at.z / step))
	for x in range(middle.x - 1, middle.x + 2):
		for z in range(middle.y - 1, middle.y + 2):
			var key := Vector2i(floori(float(x) / ChunkBuilder.NEAR_CELLS), floori(float(z) / ChunkBuilder.NEAR_CELLS))
			if _builders.has(key):
				var inside := Vector2i(x, z) - key * ChunkBuilder.NEAR_CELLS
				count += (_builders[key] as ChunkBuilder).tree_count[inside.x + inside.y * ChunkBuilder.NEAR_CELLS]
	return count


## Position of the closest thing that makes a sound, or null.
func closest_source(at: Vector3, kind: String, reach: float) -> Variant:
	var number := (_index.prop_kinds as Array).find(kind)
	var found: Variant = null
	for key: Vector2i in _builders:
		if _distance(key, at) > reach:
			continue
		for source: Array in (_builders[key] as ChunkBuilder).sources:
			if source[1] == number and at.distance_to(source[0]) < reach:
				reach = at.distance_to(source[0])
				found = source[0]
	return found


## True when the streets at a position are in the scene.
func is_loaded(at: Vector2) -> bool:
	return _chunks.has(_key(Vector3(at.x, 0, at.y)))


## Also its walls and posts are in the scene.
func is_settled(at: Vector2) -> bool:
	var chunk: Node3D = _chunks.get(_key(Vector3(at.x, 0, at.y)))
	return chunk != null and not _queue.any(func(piece: Array) -> bool: return piece[0] == chunk)


## Take everything away, to build it again: another day has other streets with a tianguis.
func forget_everything() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_task_builder = null
	_queue.clear()
	for key: Vector2i in _chunks:
		(_chunks[key] as Node3D).queue_free()
	_chunks.clear()
	_builders.clear()
	_collect_potholes()


## Meters of street that are ready in the direction of travel, up to 300.
func street_ahead(at: Vector3, velocity: Vector3) -> float:
	var way := Vector2(velocity.x, velocity.z).normalized()
	var here := Vector2(at.x, at.z)
	var away := 0.0
	while away < 300.0 and (is_loaded(here + way * away) or not _known.has(_key(at + Vector3(way.x, 0, way.y) * away))):
		away += 10.0
	return away


## The posts of the traffic lights around a place.
func lights_near(at: Vector3, reach: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for key: Vector2i in _builders:
		if _distance(key, at) < reach:
			for post in (_builders[key] as ChunkBuilder).lights:
				if post.origin.distance_to(at) < reach:
					out.append(post)
	return out


## Position of a landmark, or null.
func landmark_at(id: String) -> Variant:
	for info: Dictionary in _index.landmarks:
		if info.id == id:
			return Vector3(info.x, StreetKit.CURB, info.z)
	return null


## Names of the models of the people, in the order of the crowd.
func people_kinds() -> Array:
	return _index.people_kinds


## Landmarks that the player can jump to.
func places() -> Array:
	return _index.landmarks


## Where to stop for a landmark: on the closest street.
static func stop_of(place: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(place.stop[2])), Vector3(place.stop[0], 0.4, place.stop[1]))


func _people_near() -> Dictionary:
	var out := {}
	for key: Vector2i in _builders:
		if _distance(key, focus.global_position) < Crowd.FORGET:
			var people: Array = (_builders[key] as ChunkBuilder).people
			for i in people.size():
				# Chunk coordinates stay below 1000.
				out[Vector2i(key.x * 1000 + key.y, i)] = people[i]
	if more_people.is_valid():
		var more: Dictionary = more_people.call()
		crowd.crowded = not more.is_empty()
		out.merge(more)
	return out


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func apply_settings() -> void:
	for item: MeshInstance3D in get_tree().get_nodes_in_group("detail"):
		item.visibility_range_end = float(item.get_meta("detail")) * DETAIL[GameSettings.quality]


## Chunks that are in the scene now.
func loaded_count() -> int:
	return _chunks.size()


## Name of the street at a position, or an empty text.
func street_at(at: Vector3) -> String:
	var builder: ChunkBuilder = _builders.get(_key(at))
	if builder == null:
		return ""
	var here := Vector2(at.x, at.z)
	var best := ""
	var closest := 3.0
	for street: Array in builder.data.names:
		var line: Array = street[2]
		for i in range(0, line.size() - 3, 2):
			var from := Vector2(line[i], line[i + 1])
			var point := Geometry2D.get_closest_point_to_segment(here, from, Vector2(line[i + 2], line[i + 3]))
			var distance := here.distance_to(point) - float(street[1]) * 0.5
			if distance < closest:
				closest = distance
				best = street[0]
	return best


static func _key(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / ChunkBuilder.SIZE), floori(at.z / ChunkBuilder.SIZE))


static func _distance(key: Vector2i, at: Vector3) -> float:
	var corner := Vector2(key) * ChunkBuilder.SIZE
	var nearest := Vector2(at.x, at.z).clamp(corner, corner + Vector2.ONE * ChunkBuilder.SIZE)
	return nearest.distance_to(Vector2(at.x, at.z))


## One step of streaming. "ahead" is where the vehicle will be soon, and "pieces" is how many can
## enter the scene now. Returns true when everything near is in the scene.
func _update_chunks(at: Vector3, hurry := false, ahead := at, pieces := 1) -> bool:
	# While loading there is time for many pieces; while driving, for few.
	var stop := Time.get_ticks_msec() + (12 if hurry else PIECE_MILLISECONDS)
	while not _queue.is_empty() and (hurry or pieces > 0):
		(_queue.pop_front()[1] as Callable).call()
		pieces -= 1
		if Time.get_ticks_msec() >= stop:
			break
	for key: Vector2i in _chunks.keys():
		if _distance(key, at) > DROP_DISTANCE:
			var gone: Node3D = _chunks[key]
			_queue = _queue.filter(func(piece: Array) -> bool: return piece[0] != gone)
			gone.queue_free()
			_chunks.erase(key)
			_builders.erase(key)
			_collect_potholes()
			return false
	# The next chunk gets ready in its thread while the last one enters the scene.
	if _task >= 0:
		if _queue.is_empty() and WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			if _task_builder.data == null:
				_known.erase(_task_key)
			else:
				_insert(_task_key, _task_builder)
			_task_builder = null
		if _task >= 0:
			return false
	var next := Vector2i.ZERO
	var closest := LOAD_DISTANCE
	var middle := _key(at)
	for x in range(middle.x - 2, middle.x + 3):
		for z in range(middle.y - 2, middle.y + 3):
			var key := Vector2i(x, z)
			if _known.has(key) and not _chunks.has(key):
				var away := minf(_distance(key, ahead), _distance(key, at) + LOOK_AHEAD * 0.5)
				if away < closest:
					closest = away
					next = key
	if closest == LOAD_DISTANCE:
		return _queue.is_empty()
	_task_key = next
	_task_builder = ChunkBuilder.new()
	var path := DATA_PATH + "chunk_%d_%d.bin" % [next.x, next.y]
	_task = WorkerThreadPool.add_task(
			_task_builder.build.bind(path, Vector2(next) * ChunkBuilder.SIZE, _stock), false, "Map chunk")
	return false


## Queue the pieces of a finished chunk. Collision comes first.
func _insert(key: Vector2i, builder: ChunkBuilder) -> void:
	var holder := Node3D.new()
	holder.name = "Chunk_%d_%d" % [key.x, key.y]
	holder.position = Vector3(key.x, 0, key.y) * ChunkBuilder.SIZE
	add_child(holder)
	_chunks[key] = holder
	_builders[key] = builder
	_collect_potholes()
	_queue.append([holder, _add_floor.bind(holder)])
	for solid: Array in [[ArcadeVehicle.LAYER_GROUND, builder.ground_faces],
			[ArcadeVehicle.LAYER_WALL, builder.wall_faces], [ArcadeVehicle.LAYER_POST, builder.post_faces]]:
		if not solid[1].is_empty():
			_queue.append([holder, _add_solid.bind(holder, solid[0], solid[1])])
	for part in builder.parts:
		_queue.append([holder, _add_part.bind(holder, part)])
	# The nodes own the data now.
	builder.parts = []
	builder.ground_faces = PackedVector3Array()
	builder.wall_faces = PackedVector3Array()
	builder.post_faces = PackedVector3Array()


func _add_solid(holder: Node3D, layer: int, faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = surface
	body.add_child(shape)
	holder.add_child(body)


func _add_part(holder: Node3D, part: ChunkBuilder.Part) -> void:
	var node := MeshInstance3D.new()
	node.mesh = MeshBuilder.mesh_from(part.arrays)
	node.material_override = {"world": Toon.world(), "ground": Toon.ground(), "shadow": Toon.shadow()}[part.kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var nodes: Array[MeshInstance3D] = [node]
	if not part.hull.is_empty():
		var lines := MeshBuilder.outline_node(MeshBuilder.mesh_from(part.hull))
		node.add_child(lines)
		nodes.append(lines)
	if part.distance > 0.0:
		for item in nodes:
			# Thin lines are not worth drawing far away.
			var distance := part.distance if item == node else minf(part.distance, OUTLINE_VIEW)
			item.set_meta("detail", distance)
			item.visibility_range_end = distance * DETAIL[GameSettings.quality]
			item.add_to_group("detail")
	vertex_count += (part.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	holder.add_child(node)


## The vehicle keeps a reference to this array, so change it in place.
func _collect_potholes() -> void:
	potholes.clear()
	for builder: ChunkBuilder in _builders.values():
		potholes.append_array(builder.potholes)


## Flat ground under every chunk. Neza is a drained lake bed, so flat is right.
func _add_floor(holder: Node3D) -> void:
	var half := ChunkBuilder.SIZE * 0.5
	var ground := StaticBody3D.new()
	ground.collision_layer = ArcadeVehicle.LAYER_GROUND
	ground.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2.0, 2, half * 2.0)
	shape.shape = box
	shape.position = Vector3(half, -1, half)
	ground.add_child(shape)
	holder.add_child(ground)


func _build_landmark(info: Dictionary) -> void:
	var node := LandmarkModels.build(info.id).to_node(Toon.world())
	node.name = "Landmark_" + info.id
	node.position = Vector3(info.x, StreetKit.CURB, info.z)
	node.rotation.y = info.turn
	var distance := clampf(node.get_aabb().size.length() * LANDMARK_VIEW, 160.0, 900.0)
	node.visibility_range_end = distance
	for lines: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		lines.visibility_range_end = distance * 0.5
	if distance <= STATUE_VIEW:
		# Statues have many small parts, so from far away a simple version takes their place.
		var far := LandmarkModels.build(info.id, true)
		var simple := MeshInstance3D.new()
		simple.mesh = far.build()
		simple.material_override = Toon.world()
		simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		simple.visibility_range_begin = STATUE_CLOSE
		simple.visibility_range_end = distance
		node.visibility_range_end = STATUE_CLOSE
		for lines: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			lines.visibility_range_end = STATUE_CLOSE
		simple.transform = node.transform
		add_child(simple)
	vertex_count += (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	add_child(node)
	var faces := PackedVector3Array()
	for wall in LandmarkModels.solids(info.id):
		for i in wall.size():
			var a := Vector3(wall[i].x, -1, wall[i].y)
			var b := Vector3(wall[(i + 1) % wall.size()].x, -1, wall[(i + 1) % wall.size()].y)
			var up := Vector3.UP * 9.0
			faces.append_array([a, b + up, b, a, a + up, b + up])
	_add_solid(node, ArcadeVehicle.LAYER_POST, faces)


## Labels for one corner: two streets, readable from both sides.
func _make_sign() -> Node3D:
	var holder := Node3D.new()
	for i in 4:
		var label := Label3D.new()
		label.font = UiStyle.FONT
		label.font_size = 40
		label.pixel_size = 0.0055
		label.outline_size = 0
		label.modulate = UiStyle.CREAM
		label.double_sided = false
		label.width = 1.8 / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		holder.add_child(label)
	holder.hide()
	add_child(holder)
	return holder


func _update_signs(at: Vector3) -> void:
	var near := []
	for key: Vector2i in _chunks:
		if _distance(key, at) > SIGN_DISTANCE:
			continue
		var corner := Vector3(key.x, 0, key.y) * ChunkBuilder.SIZE
		for post: Array in (_builders[key] as ChunkBuilder).data.signs:
			var where := corner + Vector3(post[0], StreetKit.CURB, post[1])
			var distance := where.distance_to(at)
			if distance < SIGN_DISTANCE:
				near.append([distance, where, post[2]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in SIGNS_SHOWN:
		var holder := _sign_labels[i]
		holder.visible = i < near.size()
		if not holder.visible:
			continue
		holder.position = near[i][1]
		for k in 4:
			var label := holder.get_child(k) as Label3D
			var street: Array = near[i][2][k / 2]
			var turn := float(street[1]) + PI / 2 + (PI if k % 2 == 1 else 0.0)
			label.text = short_name(street[0])
			label.basis = Basis(Vector3.UP, turn)
			label.position = Vector3(0, 2.75 - (k / 2) * 0.42, 0) + label.basis.z * 0.03
			# Squeeze long names onto the plate.
			var width := UiStyle.FONT.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
			label.scale.x = minf(1.0, 1.75 / (width * label.pixel_size))


## Street names the way the plates write them.
static func short_name(street: String) -> String:
	return street.replace("Avenida ", "Av. ").replace("Calle ", "").replace("Cerrada ", "Cda. ")
