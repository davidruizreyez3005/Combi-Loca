class_name CityMap
extends Node3D
## The real streets, from OpenStreetMap data. Chunks load around the player in a
## worker thread and enter the scene one piece per frame, to avoid stutter.

const DATA_PATH := "res://data/world/coyote/"
const LOAD_DISTANCE := 320.0
const DROP_DISTANCE := 400.0
## Detail distance for low, medium and high graphics.
const DETAIL := [0.75, 1.0, 1.45]
const SIGN_DISTANCE := 60.0
const SIGNS_SHOWN := 3

var spawn := Transform3D.IDENTITY
var potholes: Array[Vector3] = []
var pothole_depth := 0.14
var vertex_count := 0
## What the player drives. Chunks follow it.
var focus: Node3D

var _index := {}
var _stock := ModelStock.new()
var _known := {}
## Vector2i -> Node3D for chunks that are in the scene.
var _chunks := {}
var _builders := {}
var _task := -1
var _task_key := Vector2i.ZERO
var _task_builder: ChunkBuilder
var _queue: Array[Callable] = []
var _sign_labels: Array[Node3D] = []
var _sign_timer := 0.0


func build(after_step: Callable) -> void:
	add_to_group("settings")
	_index = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH + "index.json"))
	for key: Array in _index.chunks:
		_known[Vector2i(int(key[0]), int(key[1]))] = true
	var start: Array = _index.spawn
	spawn = Transform3D(Basis(Vector3.UP, deg_to_rad(start[2])), Vector3(start[0], 0.4, start[1]))
	while not _stock.build_step(_index.prop_kinds):
		await after_step.call()
	_build_floor()
	for info: Dictionary in _index.landmarks:
		_build_landmark(info)
		await after_step.call()
	add_child(StreetKit.sky())
	for i in SIGNS_SHOWN:
		_sign_labels.append(_make_sign())
	while not _update_chunks(spawn.origin):
		await after_step.call()


func _process(delta: float) -> void:
	if focus == null:
		return
	var at := focus.global_position
	_update_chunks(at)
	_sign_timer -= delta
	if _sign_timer <= 0.0:
		_sign_timer = 0.3
		_update_signs(at)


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


## One step of streaming. Returns true when everything near is in the scene.
func _update_chunks(at: Vector3) -> bool:
	if not _queue.is_empty():
		# While loading there is time for many pieces; while driving, one per frame.
		var stop := Time.get_ticks_msec() + (0 if focus != null else 12)
		while not _queue.is_empty():
			(_queue.pop_front() as Callable).call()
			if Time.get_ticks_msec() >= stop:
				break
		return false
	for key: Vector2i in _chunks.keys():
		if _distance(key, at) > DROP_DISTANCE:
			(_chunks[key] as Node3D).queue_free()
			_chunks.erase(key)
			_builders.erase(key)
			_collect_potholes()
			return false
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			if _task_builder.data == null:
				_known.erase(_task_key)
			else:
				_insert(_task_key, _task_builder)
			_task_builder = null
		return false
	var next := Vector2i.ZERO
	var closest := LOAD_DISTANCE
	var middle := _key(at)
	for x in range(middle.x - 2, middle.x + 3):
		for z in range(middle.y - 2, middle.y + 3):
			var key := Vector2i(x, z)
			if _known.has(key) and not _chunks.has(key) and _distance(key, at) < closest:
				closest = _distance(key, at)
				next = key
	if closest == LOAD_DISTANCE:
		return true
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
	for solid: Array in [[ArcadeVehicle.LAYER_GROUND, builder.ground_faces],
			[ArcadeVehicle.LAYER_WALL, builder.wall_faces], [ArcadeVehicle.LAYER_POST, builder.post_faces]]:
		if not solid[1].is_empty():
			_queue.append(_add_solid.bind(holder, solid[0], solid[1]))
	for part in builder.parts:
		_queue.append(_add_part.bind(holder, part))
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
			var distance := part.distance if item == node else minf(part.distance, 130.0)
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


## Flat ground under everything and invisible walls at the edge. Neza is a drained
## lake bed, so flat is right.
func _build_floor() -> void:
	var limit: float = _index.playable
	var ground := StaticBody3D.new()
	ground.collision_layer = ArcadeVehicle.LAYER_GROUND
	_add_box(ground, Vector3(0, -1, 0), Vector3(limit * 4.0, 2, limit * 4.0))
	add_child(ground)
	var walls := StaticBody3D.new()
	walls.collision_layer = ArcadeVehicle.LAYER_POST
	for side: float in [-1.0, 1.0]:
		_add_box(walls, Vector3(side * (limit + 5.0), 10, 0), Vector3(10, 20, limit * 2.0 + 20.0))
		_add_box(walls, Vector3(0, 10, side * (limit + 5.0)), Vector3(limit * 2.0 + 20.0, 20, 10))
	add_child(walls)


func _build_landmark(info: Dictionary) -> void:
	var node := LandmarkModels.coyote(info.height).to_node(Toon.world())
	node.name = "Landmark_" + info.id
	node.position = Vector3(info.x, StreetKit.CURB, info.z)
	add_child(node)
	var body := StaticBody3D.new()
	body.collision_layer = ArcadeVehicle.LAYER_POST
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = LandmarkModels.COYOTE_BASE
	cylinder.height = 6.0
	shape.shape = cylinder
	shape.position.y = 3.0
	body.add_child(shape)
	node.add_child(body)


static func _add_box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)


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
