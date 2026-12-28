class_name Crowd
extends Node3D
## People near the player. The map says where they stand; a small pool of figures
## moves to the closest places. They stroll, and always jump away from the vehicle:
## nobody can be hit, because they have no collision and keep a distance.

const COUNT := [7, 12, 18]
## More people at a tianguis.
const CROWDED := 1.5
const SEE := 62.0
const FORGET := 75.0
const OUTLINE_DISTANCE := 28.0
## Nobody farther away has to jump.
const CLOSE := 45.0
const WALK_SPEED := 1.1
const HOP_TIME := 0.45
## How far from the side of the vehicle people keep, in meters.
const SAFE := 1.5
## Space around the middle of a person.
const BODY := 0.45
## Of five people, how many have an umbrella with them.
const PREPARED := 3
const UMBRELLAS := [Color("ff5a7a"), Color("ffc93c"), Color("2fb5a8"), Color("7b5cd6"), Color("ff8a3d"), Color("3f7fe0")]

class Figure:
	var node: Node3D
	var kind := -1
	var spot := Vector2i.ZERO  # Which person of the map this is.
	var home := Vector3.ZERO
	var heading := 0.0
	var walk := 0.0
	var step := 0.0
	var pace := 1.0
	## Sideways distance from home after a jump.
	var away := Vector3.ZERO
	var hop := 0.0
	var height := 0.9
	var hop_from := Vector3.ZERO
	var hop_to := Vector3.ZERO
	var used := false
	## Time that has not been drawn yet, for people who are far away.
	var owed := 0.0

var figures: Array[Figure] = []
var jumps := 0
var crowded := false

var _meshes: Array = []
var _umbrellas: MultiMeshInstance3D
var _timer := 0.0
var _turn := 0
var _ray := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL | ArcadeVehicle.LAYER_POST
	# Faces of a wall that point away count too.
	_ray.hit_back_faces = true


## One mesh per kind of person, in the order of "people_kinds" in the map index.
func add_kind(mesh: MeshBuilder) -> void:
	_meshes.append([mesh.build(), mesh.build_hull()])


## The mesh and the outline of a kind of person.
func meshes_of(kind: int) -> Array:
	return _meshes[kind]


func kinds() -> int:
	return _meshes.size()


## "people" maps a spot key to [position, heading, kind, walking distance].
func update(delta: float, at: Vector3, people: Callable, vehicle: ArcadeVehicle) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		_choose(at, people.call())
	_turn += 1
	for i in figures.size():
		var figure := figures[i]
		if not figure.used:
			continue
		figure.owed += delta
		# Far people move every fourth frame.
		if figure.hop <= 0.0 and (_turn + i) % 4 != 0 and figure.node.position.distance_squared_to(at) > CLOSE * CLOSE:
			continue
		_move(figure, figure.owed, vehicle)
		figure.owed = 0.0
	_hold_umbrellas()


## In the rain, over the heads of those who thought of it.
func _hold_umbrellas() -> void:
	if Toon.rain < 0.35:
		if _umbrellas != null:
			_umbrellas.hide()
		return
	if _umbrellas == null:
		_umbrellas = _make_umbrellas()
		add_child(_umbrellas)
	_umbrellas.show()
	var many := 0
	for figure in figures:
		if not figure.used or absi(hash(figure.spot)) % 5 >= PREPARED or many >= _umbrellas.multimesh.instance_count:
			continue
		var head: float = (_meshes[figure.kind][0] as ArrayMesh).get_aabb().end.y
		_umbrellas.multimesh.set_instance_transform(many, figure.node.transform.orthonormalized() * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.12, head + 0.02, -0.1)))
		_umbrellas.multimesh.set_instance_color(many, UMBRELLAS[absi(hash(figure.spot)) / 5 % UMBRELLAS.size()])
		many += 1
	_umbrellas.multimesh.visible_instance_count = many


static func _make_umbrellas() -> MultiMeshInstance3D:
	var mesh := MeshBuilder.new()
	var sides := 8
	for i in sides:
		var a := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var b := Vector3(sin(TAU * (i + 1) / sides), 0, cos(TAU * (i + 1) / sides))
		var tint := Color.WHITE if i % 2 == 0 else Color(0.82, 0.82, 0.86)
		var top := Vector3(0, 0.34, 0)
		mesh.triangle(top, a * 0.62, b * 0.62, tint)
		mesh.triangle(top - Vector3.UP * 0.03, b * 0.62, a * 0.62, Color(0.5, 0.46, 0.58))
	mesh.cylinder(Vector3(0, -0.85, 0), Vector3(0, 0.42, 0), 0.022, 4, Color(0.3, 0.26, 0.36))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh.build()
	many.instance_count = 28
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = Toon.world()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9000, -1, -12000), Vector3(18000, 30, 24000))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return node


func _choose(at: Vector3, people: Dictionary) -> void:
	var limit := int(COUNT[GameSettings.quality] * (CROWDED if crowded else 1.0))
	while figures.size() < limit:
		figures.append(_new_figure())
	var taken := {}
	for i in figures.size():
		var figure := figures[i]
		if figure.used and (i >= limit or not people.has(figure.spot) or figure.home.distance_to(at) > FORGET):
			figure.used = false
			figure.node.hide()
		if figure.used:
			taken[figure.spot] = true
	var free := figures.slice(0, limit).filter(func(f: Figure) -> bool: return not f.used)
	if free.is_empty():
		return
	var near := []
	for spot: Vector2i in people:
		var distance: float = (people[spot][0] as Vector3).distance_to(at)
		if distance < SEE and not taken.has(spot):
			near.append([distance, spot])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(near.size(), free.size()):
		_place(free[i], near[i][1], people[near[i][1]])


func _new_figure() -> Figure:
	var figure := Figure.new()
	var body := MeshInstance3D.new()
	body.material_override = Toon.world()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lines := MeshInstance3D.new()
	lines.material_override = Toon.outline()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.visibility_range_end = OUTLINE_DISTANCE
	body.add_child(lines)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body.hide()
	add_child(body)
	figure.node = body
	return figure


func _place(figure: Figure, spot: Vector2i, info: Array) -> void:
	figure.used = true
	figure.spot = spot
	figure.home = info[0]
	figure.heading = info[1]
	figure.walk = info[3]
	figure.away = Vector3.ZERO
	figure.hop = 0.0
	# Always the same person in the same place, but not all in step.
	figure.step = float(absi(hash(spot)) % 1000) / 100.0
	figure.pace = 0.8 + float(absi(hash(spot)) % 7) * 0.07
	if figure.kind != int(info[2]):
		figure.kind = int(info[2])
		(figure.node as MeshInstance3D).mesh = _meshes[figure.kind][0]
		(figure.node.get_child(0) as MeshInstance3D).mesh = _meshes[figure.kind][1]
	figure.node.show()


func _move(figure: Figure, delta: float, vehicle: ArcadeVehicle) -> void:
	figure.step += delta * figure.pace
	var at := figure.home + figure.away
	var heading := figure.heading
	var walking := figure.walk > 0.0 and figure.hop <= 0.0 and figure.away == Vector3.ZERO
	if figure.walk > 0.0:
		# Up and down the sidewalk. People face -Z.
		var forward := Vector3(-sin(heading), 0, -cos(heading))
		var turn := figure.walk / WALK_SPEED
		var phase := fposmod(figure.step, turn * 2.0)
		at += forward * (phase if phase < turn else turn * 2.0 - phase) * WALK_SPEED
		heading += 0.0 if phase < turn else PI
	if figure.hop > 0.0:
		figure.hop -= delta
		var t := 1.0 - maxf(figure.hop, 0.0) / HOP_TIME
		figure.away = figure.hop_from.lerp(figure.hop_to, 1.0 - (1.0 - t) * (1.0 - t))
		figure.node.position = at + Vector3.UP * sin(t * PI) * figure.height
		figure.node.scale = Vector3(1.0 - 0.15 * sin(t * PI), 1.0 + 0.25 * sin(t * PI), 1.0 - 0.15 * sin(t * PI))
	else:
		var bounce := absf(sin(figure.step * (6.5 if walking else 2.2)))
		figure.node.position = at + Vector3.UP * (bounce * 0.07 if walking else 0.0)
		figure.node.scale = Vector3(1.0, 1.0 + bounce * (0.05 if walking else 0.025), 1.0)
	figure.node.rotation = Vector3(0, heading, sin(figure.step * 6.5) * 0.06 if walking else 0.0)
	if vehicle != null and at.distance_squared_to(vehicle.global_position) < CLOSE * CLOSE:
		_dodge(figure, at, vehicle)


## How far someone can move in a direction before a wall, a post or a stall.
func _room(from: Vector3, toward: Vector3) -> float:
	var length := toward.length()
	if length < 0.01 or not is_inside_tree():
		return length
	_ray.from = from + Vector3.UP * 0.7
	_ray.to = _ray.from + toward / length * (length + BODY)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return length if hit.is_empty() else maxf(0.0, (hit.position as Vector3).distance_to(_ray.from) - BODY)


## Where to land: the closer side, the other side by jumping over the vehicle, or
## forward or back. Never into a wall.
func _landing(at: Vector3, local: Vector3, half: Vector3, vehicle: ArcadeVehicle) -> Vector3:
	var right := (vehicle.global_basis.x * Vector3(1, 0, 1)).normalized()
	var ahead := (vehicle.global_basis.z * Vector3(1, 0, 1)).normalized()
	var side := signf(local.x) if absf(local.x) > 0.05 else 1.0
	var clear := half.x + SAFE + 0.4
	var near := right * side * (clear - absf(local.x))
	if _room(at, near) >= near.length() - 0.01:
		return near
	# Against a wall there may still be enough space beside the vehicle.
	var pressed := near.normalized() * _room(at, near)
	if absf(local.x) + pressed.length() > half.x + 0.55:
		return pressed
	var over := -right * side * (clear + absf(local.x))
	if _room(at, over) >= over.length() - 0.01:
		return over
	var back := ahead * signf(local.z if local.z != 0.0 else 1.0) * (half.z + 2.0)
	return back.normalized() * _room(at, back)


func _dodge(figure: Figure, at: Vector3, vehicle: ArcadeVehicle) -> void:
	var local := vehicle.global_transform.affine_inverse() * at
	var half := vehicle.spec.collision_size * 0.5
	var ahead := -signf(vehicle.forward_speed) * local.z if absf(vehicle.forward_speed) > 0.5 else absf(local.z)
	var reach := half.z + 1.2 + absf(vehicle.forward_speed) * 0.9
	var danger := absf(local.x) < half.x + SAFE * 0.8 and ahead < reach and ahead > -half.z - 0.8
	if danger and figure.hop <= 0.0:
		var leap := _landing(at, local, half, vehicle)
		figure.hop_from = figure.away
		figure.hop_to = figure.away + leap
		figure.hop = HOP_TIME
		# High enough to clear the roof when the only way out is over the vehicle.
		figure.height = 0.9 if leap.length() < half.x + SAFE + 1.0 else half.y * 2.0 + 0.8
		jumps += 1
	elif not danger and figure.hop <= 0.0 and figure.away != Vector3.ZERO and absf(local.x) + absf(local.z) > 14.0:
		figure.hop_from = figure.away
		if _room(at, -figure.away) >= figure.away.length() - 0.01:
			figure.hop_to = Vector3.ZERO
			figure.hop = HOP_TIME
			figure.height = 0.9
	# Last resort, when the vehicle slides or spins into someone.
	if absf(local.x) < half.x + 0.35 and absf(local.z) < half.z + 0.35:
		var side := signf(local.x) if local.x != 0.0 else 1.0
		var target := local
		target.x = (half.x + 0.7) * side
		var moved := (vehicle.global_transform * target - at) * Vector3(1, 0, 1)
		if _room(at, moved) < moved.length() - 0.05:
			# A wall on this side, so slip out on the other.
			target.x = -target.x
			moved = (vehicle.global_transform * target - at) * Vector3(1, 0, 1)
		figure.away += moved
		figure.hop_from += moved
		figure.hop_to += moved
		figure.node.position += moved
