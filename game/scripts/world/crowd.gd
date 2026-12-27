class_name Crowd
extends Node3D
## People near the player. The map says where they stand; a small pool of figures
## moves to the closest places. They stroll, and always jump away from the vehicle:
## nobody can be hit, because they have no collision and keep a distance.

const COUNT := [7, 11, 16]
const SEE := 62.0
const FORGET := 75.0
const OUTLINE_DISTANCE := 28.0
const WALK_SPEED := 1.1
const HOP_TIME := 0.45
## How far from the side of the vehicle people keep, in meters.
const SAFE := 1.5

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
	var hop_from := Vector3.ZERO
	var hop_to := Vector3.ZERO
	var used := false

var figures: Array[Figure] = []
var jumps := 0

var _meshes: Array = []
var _timer := 0.0


## One mesh per kind of person, in the order of "people_kinds" in the map index.
func add_kind(mesh: MeshBuilder) -> void:
	_meshes.append([mesh.build(), mesh.build_hull()])


func kinds() -> int:
	return _meshes.size()


## "people" maps a spot key to [position, heading, kind, walking distance].
func update(delta: float, at: Vector3, people: Callable, vehicle: ArcadeVehicle) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		_choose(at, people.call())
	for figure in figures:
		if figure.used:
			_move(figure, delta, vehicle)


func _choose(at: Vector3, people: Dictionary) -> void:
	var limit: int = COUNT[GameSettings.quality]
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
		figure.node.position = at + Vector3.UP * sin(t * PI) * 0.9
		figure.node.scale = Vector3(1.0 - 0.15 * sin(t * PI), 1.0 + 0.25 * sin(t * PI), 1.0 - 0.15 * sin(t * PI))
	else:
		var bounce := absf(sin(figure.step * (6.5 if walking else 2.2)))
		figure.node.position = at + Vector3.UP * (bounce * 0.07 if walking else 0.0)
		figure.node.scale = Vector3(1.0, 1.0 + bounce * (0.05 if walking else 0.025), 1.0)
	figure.node.rotation = Vector3(0, heading, sin(figure.step * 6.5) * 0.06 if walking else 0.0)
	if vehicle != null:
		_dodge(figure, at, vehicle)


## Jump to the side of the vehicle that is closer.
func _dodge(figure: Figure, at: Vector3, vehicle: ArcadeVehicle) -> void:
	var local := vehicle.global_transform.affine_inverse() * at
	var half := vehicle.spec.collision_size * 0.5
	var ahead := -signf(vehicle.forward_speed) * local.z if absf(vehicle.forward_speed) > 0.5 else absf(local.z)
	var reach := half.z + 1.2 + absf(vehicle.forward_speed) * 0.9
	var danger := absf(local.x) < half.x + SAFE * 0.8 and ahead < reach and ahead > -half.z - 0.8
	if danger and figure.hop <= 0.0:
		var side := signf(local.x) if absf(local.x) > 0.05 else 1.0
		var right := vehicle.global_basis.x * Vector3(1, 0, 1)
		figure.hop_from = figure.away
		figure.hop_to = figure.away + right.normalized() * side * (half.x + SAFE + 0.4 - absf(local.x))
		figure.hop = HOP_TIME
		jumps += 1
	elif not danger and figure.hop <= 0.0 and figure.away != Vector3.ZERO and absf(local.x) + absf(local.z) > 14.0:
		figure.hop_from = figure.away
		figure.hop_to = Vector3.ZERO
		figure.hop = HOP_TIME
	# Last resort, when the vehicle slides or spins into someone.
	if absf(local.x) < half.x + 0.35 and absf(local.z) < half.z + 0.35:
		local.x = (half.x + 0.7) * (signf(local.x) if local.x != 0.0 else 1.0)
		var moved := vehicle.global_transform * local - at
		moved.y = 0.0
		figure.away += moved
		figure.hop_from += moved
		figure.hop_to += moved
		figure.node.position += moved
