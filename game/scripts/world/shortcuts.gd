class_name Shortcuts
extends Node3D
## Closed streets and walkways between the blocks, from shortcuts.json (written by
## tools/osm/shortcuts.py). A barrier at each end keeps strangers out. When the colonia respects
## the player the barriers go up, and the arrow knows the way through. Whoever breaks a barrier
## gets through as well, but the neighbors do not forget it.

signal broken(at: Vector3)
## Close to a barrier that is still down, for the first time.
signal refused(colonia: int)

const PATH := "res://data/world/neza/shortcuts.json"
const GATES := 8
const SEE := 125.0
const LOOK := 0.4
## The barrier stands this far behind the edge of the street.
const INSIDE := 1.5
const BOOM := 3.4
const GRAVITY := 17.0
## Meters around an entrance where the arrow may turn to it, and what it has to save at least.
const REACH := 70.0
const WORTH := 60.0

class Way:
	var colonia := -1
	var name := ""
	var points := PackedVector2Array()
	var length := 0.0
	var width := 3.0
	## The place of both ends on the public streets.
	var spots: Array[RoadGraph.Spot] = [null, null]
	## Meters from each end to its barrier.
	var inside := [6.0, 6.0]
	var is_broken := [false, false]

class Gate:
	var way: Way
	var end := 0
	var at := Vector3.ZERO
	var base: MeshInstance3D
	var boom: MeshInstance3D
	var label: Label3D
	## 0 is closed, 1 is open.
	var up := 0.0
	var flying := false
	var speed := Vector3.ZERO
	var spin := Vector3.ZERO

var ways: Array[Way] = []

var _graph: RoadGraph
var _player: ArcadeVehicle
var _respeto: Respeto
var _gates: Array[Gate] = []
var _look := 0.0
var _told := {}


static func load_ways() -> Array[Way]:
	var out: Array[Way] = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for info: Dictionary in data.shortcuts:
		var way := Way.new()
		way.colonia = int(info.colonia)
		way.name = info.name
		way.width = info.width
		for point: Array in info.points:
			way.points.append(Vector2(point[0], point[1]))
		for i in range(1, way.points.size()):
			way.length += way.points[i].distance_to(way.points[i - 1])
		out.append(way)
	return out


func setup(graph: RoadGraph, player: ArcadeVehicle, respeto: Respeto) -> void:
	_graph = graph
	_player = player
	_respeto = respeto
	ways = load_ways()
	for way in ways:
		for end in 2:
			way.spots[end] = graph.nearest(way.points[0 if end == 0 else way.points.size() - 1], 12.0)
			if way.spots[end].edge >= 0:
				way.inside[end] = minf(graph.width[way.spots[end].edge] * 0.5 + INSIDE, way.length * 0.35)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var base := _base_model()
	var looks := [base.build(), base.build_hull()]
	var boom := _boom_model()
	var bar := [boom.build(), boom.build_hull()]
	for i in GATES:
		var gate := Gate.new()
		gate.base = _part(looks)
		gate.boom = _part(bar)
		gate.label = Label3D.new()
		gate.label.font = UiStyle.FONT
		gate.label.font_size = 84
		gate.label.outline_size = 26
		gate.label.pixel_size = 0.0105
		gate.label.outline_modulate = UiStyle.INK
		gate.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		gate.label.visibility_range_end = 60.0
		add_child(gate.label)
		_gates.append(gate)
		_hide(gate)


func _part(meshes: Array) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = meshes[0]
	node.material_override = Toon.world()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(MeshBuilder.outline_node(meshes[1]))
	add_child(node)
	return node


## Another part of the city. The neighbors have put up new barriers.
func reset() -> void:
	for gate in _gates:
		_hide(gate)
	for way in ways:
		way.is_broken = [false, false]
	_look = 0.0


func is_open(way: Way) -> bool:
	return _respeto.opens_shortcuts(way.colonia)


## How many of them a colonia has.
func count_in(colonia: int) -> int:
	return ways.filter(func(way: Way) -> bool: return way.colonia == colonia).size()


## Where the barrier stands, and the direction into the passage.
static func pose_of(way: Way, end: int) -> Array:
	var line := way.points
	if end == 1:
		line = line.duplicate()
		line.reverse()
	return Clutter._along(line, way.inside[end])


# The arrow ----------------------------------------------------------------------

## The point to drive to when a shortcut is worth it, or null. "left" is what remains without it.
func guide(trip: RoadGraph.Trip, left: float, at: Vector2) -> Variant:
	var best := left - WORTH
	var out: Variant = null
	for way in ways:
		var close := minf(way.points[0].distance_to(at), way.points[way.points.size() - 1].distance_to(at))
		if close > maxf(REACH, way.length) or not is_open(way):
			continue
		var inside := _place_in(way, at)
		for end in 2:
			# "end" is where the player goes in.
			var after := _graph.remaining(trip, way.spots[1 - end])
			if after == INF:
				continue
			if inside >= 0.0:
				var more := way.length - inside if end == 0 else inside
				if more + after < best + WORTH:
					best = more + after - WORTH
					out = _along(way, inside + (16.0 if end == 0 else -16.0), end)
				continue
			var entrance := way.points[0] if end == 0 else way.points[way.points.size() - 1]
			var to := entrance.distance_to(at)
			if to >= REACH:
				continue
			# There may be houses in between: then the way to the entrance along the streets is longer.
			var road := to
			if left < INF and to > 25.0:
				road = maxf(to, absf(left - _graph.remaining(trip, way.spots[end])))
			if road < REACH * 1.5 and road + way.length + after < best:
				best = road + way.length + after
				out = _along(way, 0.0 if end == 0 else way.length, end) if to > 14.0 else _along(way, 14.0 if end == 0 else way.length - 14.0, end)
	return out


## Meters from the first point, or -1 when the player is not inside.
func _place_in(way: Way, at: Vector2) -> float:
	var walked := 0.0
	for i in range(1, way.points.size()):
		var a := way.points[i - 1]
		var b := way.points[i]
		var close := Geometry2D.get_closest_point_to_segment(at, a, b)
		if close.distance_to(at) < way.width * 0.5 + 1.0:
			var along := walked + a.distance_to(close)
			return along if along > 1.0 and along < way.length - 1.0 else -1.0
		walked += a.distance_to(b)
	return -1.0


## A point of the passage. After its end it goes on straight ahead.
func _along(way: Way, meters: float, end: int) -> Vector3:
	var pose := Clutter._along(way.points, clampf(meters, 0.0, way.length))
	var over := maxf(meters - way.length, -minf(meters, 0.0))
	var point: Vector2 = pose[0] + (pose[1] as Vector2) * over * (1.0 if end == 0 else -1.0)
	return Vector3(point.x, 0, point.y)


# The barriers -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _graph == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_refresh()
	var into := _player.global_transform.affine_inverse()
	var half := _player.spec.collision_size * 0.5
	for gate in _gates:
		if gate.way == null:
			continue
		if gate.flying:
			_fly(gate, delta)
			continue
		var open := is_open(gate.way)
		if not gate.way.is_broken[gate.end]:
			var wanted := 1.0 if open else 0.0
			if gate.up != wanted:
				gate.up = move_toward(gate.up, wanted, delta * 1.4)
				_swing(gate)
			if gate.up < 0.3:
				var local := into * (gate.at + Vector3.UP)
				if absf(local.x) < half.x + BOOM * 0.45 and absf(local.z) < half.z + 0.3 and absf(local.y) < 2.4:
					_break(gate)


func _break(gate: Gate) -> void:
	gate.way.is_broken[gate.end] = true
	gate.flying = true
	gate.label.hide()
	var speed := _player.linear_velocity
	gate.speed = speed * 0.9 + Vector3.UP * (4.0 + speed.length() * 0.15)
	gate.spin = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-7, 7))
	_player.linear_velocity = speed * 0.9
	broken.emit(gate.at + Vector3.UP * 1.4)


func _fly(gate: Gate, delta: float) -> void:
	gate.speed.y -= GRAVITY * delta
	gate.boom.global_position += gate.speed * delta
	gate.boom.global_basis = Basis.from_euler(gate.spin * delta) * gate.boom.global_basis
	if gate.boom.global_position.y < -1.0:
		gate.flying = false
		gate.boom.hide()


## The closest ends of all the shortcuts around here.
func _refresh() -> void:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var near := []
	for way in ways:
		for end in 2:
			var away := (way.points[0] if end == 0 else way.points[way.points.size() - 1]).distance_to(at)
			if away < SEE:
				near.append([away, way, end])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), GATES))
	for gate in _gates:
		if gate.way == null or gate.flying:
			continue
		var stays := near.find_custom(func(row: Array) -> bool: return row[1] == gate.way and row[2] == gate.end)
		if stays >= 0:
			near.remove_at(stays)
		else:
			_hide(gate)
	for gate in _gates:
		if gate.way == null and not near.is_empty():
			var row: Array = near.pop_front()
			_show(gate, row[1], row[2])
	for gate in _gates:
		if gate.way == null:
			continue
		var open := is_open(gate.way)
		gate.label.text = tr("SHORTCUT_SIGN") if open else tr("SHORTCUT_CLOSED_SIGN")
		gate.label.modulate = UiStyle.TEAL.lightened(0.4) if open else UiStyle.YELLOW
		if not open and not _told.has(gate.way) and gate.at.distance_to(_player.global_position) < 26.0:
			_told[gate.way] = true
			refused.emit(gate.way.colonia)


func _show(gate: Gate, way: Way, end: int) -> void:
	gate.way = way
	gate.end = end
	var pose := pose_of(way, end)
	var facing: Vector2 = pose[1]
	gate.at = Vector3(pose[0].x, StreetKit.CURB, pose[0].y)
	gate.up = 1.0 if is_open(way) else 0.0
	gate.base.global_transform = Transform3D(Basis(Vector3.UP, atan2(-facing.x, -facing.y)), gate.at)
	gate.base.show()
	gate.boom.visible = not way.is_broken[end]
	gate.label.visible = gate.boom.visible
	gate.label.global_position = gate.at + Vector3.UP * 3.3
	_swing(gate)


func _swing(gate: Gate) -> void:
	var turn := Basis(Vector3.BACK, deg_to_rad(82.0) * smoothstep(0.0, 1.0, gate.up))
	gate.boom.global_transform = gate.base.global_transform * Transform3D(turn, Vector3(-BOOM * 0.5 - 0.1, 1.05, 0))


func _hide(gate: Gate) -> void:
	gate.way = null
	gate.flying = false
	gate.base.hide()
	gate.boom.hide()
	gate.label.hide()


## A painted oil drum full of concrete, the way neighbors build it, and a fork for the other end.
static func _base_model() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var x := BOOM * 0.5 + 0.1
	mesh.cylinder(Vector3(-x, 0, 0), Vector3(-x, 0.85, 0), 0.3, 10, UiStyle.TEAL, 0.3, Color("b9aec4"), true)
	mesh.cylinder(Vector3(-x, 0.3, 0), Vector3(-x, 0.55, 0), 0.315, 10, UiStyle.CREAM)
	mesh.box(Vector3(-x, 1.0, 0.0), Vector3(0.16, 0.5, 0.16), Color("4b3458"))
	mesh.cylinder(Vector3(x, 0, 0), Vector3(x, 0.95, 0), 0.06, 6, Color("4b3458"), 0.06, Color("4b3458"), true)
	mesh.box(Vector3(x, 0.98, 0), Vector3(0.12, 0.08, 0.34), Color("4b3458"))
	return mesh


## Striped, with a bucket of concrete at the short end. It turns around its beginning.
static func _boom_model() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	for i in 7:
		var from := i * BOOM / 7.0
		mesh.box(Vector3(from + BOOM / 14.0, 0, 0), Vector3(BOOM / 7.0, 0.13, 0.1), UiStyle.PINK if i % 2 == 0 else UiStyle.CREAM)
	mesh.hull_box(Vector3(BOOM * 0.5, 0, 0), Vector3(BOOM, 0.13, 0.1))
	mesh.box(Vector3(-0.42, 0, 0), Vector3(0.84, 0.1, 0.08), Color("4b3458"))
	mesh.box(Vector3(-0.75, -0.08, 0), Vector3(0.34, 0.36, 0.34), Color("b9aec4"), true)
	return mesh
