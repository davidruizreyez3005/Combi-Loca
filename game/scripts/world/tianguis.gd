class_name Tianguis
extends Node3D
## The street markets of Neza, on their real streets and their real day of the week. Two rows of
## stalls leave an aisle in the middle. The rest of the traffic goes around, but the player may
## pass. A stall that gets hit flies away, and the colonia does not like that.
## The places are in tianguis.json, written by tools/osm/tianguis.py.

signal wrecked(at: Vector3)
## The player drives into one, or out of it (then the name is empty).
signal entered(name: String)

const PATH := "res://data/world/neza/tianguis.json"
const KINDS := ["stall_fruit", "stall_clothes", "taco_stand", "stall_stuff"]
## Of ten stalls, which kind.
const MIX := [0, 1, 3, 0, 1, 2, 0, 3, 1, 0]
const SEE := 150.0
const FORGET := 210.0
const DETAIL := 33.0
const OUTLINES := 18.0
const MOST_NEAR := 40
const MOST_FAR := 90
const LOOK := 0.35
## Half of the aisle and half of a stall, from the middle of the street, at least.
const CLOSEST := 2.9
const PITCH := 3.95
const GAP := 1.7
## Clear street at each crossing.
const CROSSING := 8.0
const GRAVITY := 17.0
const PEOPLE := ["senora", "tamalero", "don", "chava", "mama", "taquero", "abuelita", "chavo", "senora", "morrita"]
const PARKED_CELL := 4.0

class Market:
	var name := ""
	var day := 0
	var at := Vector2.ZERO
	var edges := PackedInt32Array()

class Stall:
	var kind := 0
	var at := Vector3.ZERO
	var basis := Basis.IDENTITY
	## Nobody has looked yet whether there is a tree or a wall.
	var checked := false
	var blocked := false
	var hit := false
	var flying := false
	var speed := Vector3.ZERO
	var axis := Vector3.RIGHT
	var spin := 0.0

class Row:
	var stalls: Array[Stall] = []
	## Like the people of a chunk: [position, heading, kind, walking distance].
	var people := []

## Squares of 4 m with a market today, so the map builder leaves out the parked cars. The builder
## runs in a thread and only reads it.
static var _covered := {}

var markets: Array[Market] = []
var here := ""

var _graph: RoadGraph
var _city: CityMap
var _player: ArcadeVehicle
## The market of each edge of today.
var _today := {}
## Streets that the story closes.
var _also := []
var _rows := {}
var _close: Array[Stall] = []
var _look := 0.0
## Right after a jump everything has to be there at once.
var _fresh := true
var _near: Array[MultiMeshInstance3D] = []
var _hulls: Array[MultiMeshInstance3D] = []
var _far: Array[MultiMeshInstance3D] = []
var _box := PhysicsShapeQueryParameters3D.new()
var _kinds := PackedInt32Array()


static func load_markets() -> Array[Market]:
	var out: Array[Market] = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for info: Dictionary in data.tianguis:
		var market := Market.new()
		market.name = info.name
		market.day = int(info.day)
		market.at = Vector2(info.x, info.z)
		market.edges = PackedInt32Array(info.edges)
		out.append(market)
	return out


## A parked vehicle would stand in the middle of the market.
static func is_covered(at: Vector2) -> bool:
	return _covered.has(Vector2i(floori(at.x / PARKED_CELL), floori(at.y / PARKED_CELL)))


static func _cover(covered: Dictionary, graph: RoadGraph, edge: int) -> void:
	var line := graph.line_of(edge * 2)
	var reach := graph.width[edge] * 0.5 + 0.6
	for k in range(1, line.size()):
		var steps := ceili(line[k - 1].distance_to(line[k]) / 2.0)
		var side := line[k - 1].direction_to(line[k]).orthogonal()
		for step in steps + 1:
			var middle := line[k - 1].lerp(line[k], float(step) / maxi(steps, 1))
			for part in 7:
				var at := middle + side * reach * (part / 3.0 - 1.0)
				covered[Vector2i(floori(at.x / PARKED_CELL), floori(at.y / PARKED_CELL))] = true


## Before the city is built: which streets are closed today.
func prepare(graph: RoadGraph) -> void:
	_graph = graph
	if markets.is_empty():
		markets = load_markets()
	_today.clear()
	var covered := {}
	for i in markets.size():
		if markets[i].day != Calendar.today():
			continue
		for edge in markets[i].edges:
			_today[edge] = i
			_cover(covered, graph, edge)
	# Nobody parks where the baile will be.
	_cover(covered, graph, Baile.edge_of(graph))
	_covered = covered
	graph.set_closed(_today.keys() + _also)


## The story needs a street for itself, or gives it back.
func close_also(edges: Array) -> void:
	_also = edges
	_graph.set_closed(_today.keys() + _also)


func setup(city: CityMap, player: ArcadeVehicle) -> void:
	_city = city
	_player = player
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	city.more_people = people_near
	for id: String in PEOPLE:
		_kinds.append(city.people_kinds().find(id))
	for i in KINDS.size():
		var mesh := StreetProps.build(KINDS[i], true)
		_near.append(_many(mesh.build(), Toon.world(), MOST_NEAR))
		_hulls.append(_many(mesh.build_hull(), Toon.outline(), MOST_NEAR))
		_far.append(_many(StreetProps.far_stall(KINDS[i]).build(), Toon.world(), MOST_FAR))
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.9, 1.5, 1.5)
	_box.shape = shape
	_box.collision_mask = ArcadeVehicle.LAYER_WALL | ArcadeVehicle.LAYER_POST | ArcadeVehicle.LAYER_PROP


## Another day, or another part of the city.
func reset() -> void:
	_rows.clear()
	_close.clear()
	_look = 0.0
	_fresh = true


## The markets of the day.
func today() -> Array[Market]:
	return markets.filter(func(market: Market) -> bool: return market.day == Calendar.today())


## The streets of a market, as pieces of line.
func lines_of(market: Market) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for edge in market.edges:
		out.append(_graph.line_of(edge * 2))
	return out


func people_near() -> Dictionary:
	var out := {}
	for edge: int in _rows:
		var people: Array = (_rows[edge] as Row).people
		for i in people.size():
			# Chunks use the numbers above this.
			out[Vector2i(-1000000 - edge, i)] = people[i]
	return out


func _physics_process(delta: float) -> void:
	if _city == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_refresh()
	if _close.is_empty():
		return
	var at := _player.global_position
	var speed := _player.linear_velocity
	var into := _player.global_transform.affine_inverse()
	var half := _player.spec.collision_size * 0.5
	var moved := false
	for stall in _close:
		if stall.flying:
			_fly(stall, delta)
			moved = true
		elif not stall.hit and stall.at.distance_squared_to(at) < 36.0:
			var local := into * stall.at
			if absf(local.x) < half.x + 0.72 and absf(local.z) < half.z + 1.2 and absf(local.y) < 2.0:
				_wreck(stall, speed, local)
				moved = true
	if moved:
		_draw_near(at)


func _wreck(stall: Stall, speed: Vector3, local: Vector3) -> void:
	stall.hit = true
	stall.flying = true
	var side := _player.global_basis.x * (signf(local.x) if local.x != 0.0 else 1.0)
	stall.speed = speed * randf_range(0.7, 1.0) + side * randf_range(2.0, 5.0) + Vector3.UP * randf_range(4.0, 6.0 + speed.length() * 0.12)
	stall.axis = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized()
	stall.spin = randf_range(4.0, 9.0)
	# A tricycle feels it more than a bus.
	_player.linear_velocity = speed * (1.0 - clampf(170.0 / _player.spec.mass, 0.05, 0.4))
	wrecked.emit(stall.at + Vector3.UP * 1.4)


func _fly(stall: Stall, delta: float) -> void:
	stall.speed.y -= GRAVITY * delta
	stall.at += stall.speed * delta
	stall.basis = Basis(stall.axis, stall.spin * delta) * stall.basis
	if stall.at.y < 0.25 and stall.speed.y < 0.0:
		stall.at.y = 0.25
		stall.speed = Vector3(stall.speed.x * 0.5, -stall.speed.y * 0.35, stall.speed.z * 0.5)
		stall.spin *= 0.5
		if stall.speed.length() < 1.2:
			stall.flying = false
			stall.basis = stall.basis.orthonormalized()


## Three times a second: which stalls are near, and which of them have details.
func _refresh() -> void:
	var at := _player.global_position
	var flat := Vector2(at.x, at.z)
	var middle := Vector2i(floori(flat.x / RoadGraph.CELL), floori(flat.y / RoadGraph.CELL))
	var found := {}
	for x in range(middle.x - 1, middle.x + 2):
		for y in range(middle.y - 1, middle.y + 2):
			for edge: int in _graph.edges_in(Vector2i(x, y)):
				if _today.has(edge):
					found[edge] = true
					if not _rows.has(edge):
						_rows[edge] = _plan(edge)
	for edge: int in _rows.keys():
		if not found.has(edge) and Geometry2D.get_closest_point_to_segment(flat, _graph.nodes[_graph.from[edge]], _graph.nodes[_graph.to[edge]]).distance_to(flat) > FORGET:
			_rows.erase(edge)
	var used := PackedInt32Array()
	used.resize(KINDS.size())
	_close.clear()
	var closest := 14.0
	var now := ""
	var checks := 1000 if _fresh else 14
	_fresh = false
	for edge: int in _rows:
		for stall in (_rows[edge] as Row).stalls:
			var away := stall.at.distance_to(at)
			if away > SEE or stall.blocked:
				continue
			if not stall.checked:
				if checks <= 0 or not _city.is_settled(Vector2(stall.at.x, stall.at.z)):
					continue
				checks -= 1
				stall.checked = true
				_box.transform = Transform3D(stall.basis, stall.at + Vector3.UP * 1.1)
				stall.blocked = not get_world_3d().direct_space_state.intersect_shape(_box, 1).is_empty()
				if stall.blocked:
					continue
			if away < closest:
				closest = away
				now = markets[_today[edge]].name
			if away < DETAIL:
				_close.append(stall)
			elif used[stall.kind] < MOST_FAR:
				_far[stall.kind].multimesh.set_instance_transform(used[stall.kind], Transform3D(stall.basis, stall.at))
				used[stall.kind] += 1
	for i in KINDS.size():
		_far[i].multimesh.visible_instance_count = used[i]
		_far[i].visible = used[i] > 0
	_draw_near(at)
	if now != here:
		here = now
		entered.emit(here)


func _draw_near(at: Vector3) -> void:
	var used := PackedInt32Array()
	var lines := PackedInt32Array()
	used.resize(KINDS.size())
	lines.resize(KINDS.size())
	for stall in _close:
		var kind := stall.kind
		if used[kind] >= MOST_NEAR:
			continue
		var pose := Transform3D(stall.basis, stall.at)
		_near[kind].multimesh.set_instance_transform(used[kind], pose)
		used[kind] += 1
		if stall.at.distance_squared_to(at) < OUTLINES * OUTLINES:
			_hulls[kind].multimesh.set_instance_transform(lines[kind], pose)
			lines[kind] += 1
	for i in KINDS.size():
		_near[i].multimesh.visible_instance_count = used[i]
		_near[i].visible = used[i] > 0
		_hulls[i].multimesh.visible_instance_count = lines[i]
		_hulls[i].visible = lines[i] > 0 and GameSettings.quality != GameSettings.Quality.LOW


## Two rows of stalls, in pairs. In the gaps stand the people who buy, and the ones who sell stand
## behind their table. Always the same ones.
func _plan(edge: int) -> Row:
	var row := Row.new()
	var line := _graph.line_of(edge * 2)
	var out := maxf(_graph.width[edge] * 0.5 - 0.6, CLOSEST)
	var random := RandomNumberGenerator.new()
	random.seed = edge * 6151 + 3
	for side: float in [-1.0, 1.0]:
		var walked := CROSSING + PITCH * 0.5
		var pair := 0
		while walked < _graph.length[edge] - CROSSING - PITCH * 0.5:
			var pose := Clutter._along(line, walked)
			var right := (pose[1] as Vector2).orthogonal() * -1.0 * side
			var spot: Vector2 = pose[0] + right * out
			var yaw := atan2(-right.x, -right.y)
			var stall := Stall.new()
			stall.kind = MIX[random.randi() % MIX.size()]
			stall.at = Vector3(spot.x, 0.0, spot.y)
			stall.basis = Basis(Vector3.UP, yaw)
			row.stalls.append(stall)
			if stall.kind == 0:
				row.people.append([stall.at + stall.basis * Vector3(0, 0, -0.86), yaw + PI, _somebody(random), 0.0])
			walked += PITCH
			pair += 1
			if pair % 2 == 0:
				pose = Clutter._along(line, walked - PITCH * 0.5 + GAP * 0.5)
				spot = pose[0] + right * (out - 0.1)
				row.people.append([Vector3(spot.x, 0.0, spot.y), yaw + PI + random.randf_range(-1.3, 1.3), _somebody(random), 0.0])
				walked += GAP
	return row


func _somebody(random: RandomNumberGenerator) -> int:
	return _kinds[random.randi() % _kinds.size()]


func _many(mesh: ArrayMesh, material: Material, most: int) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = most
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9000, -1, -9000), Vector3(18000, 30, 18000))
	node.hide()
	add_child(node)
	return node
