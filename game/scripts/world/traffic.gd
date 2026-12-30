class_name Traffic
extends Node3D
## Other vehicles on the real streets around the player. They keep to their lane and to the
## direction of the street, wait at lights and crossings, and brake for whoever is in front.
## They are moved by hand, without rigid bodies: a hit shoves both sides like bumper cars.

## The player passed very close to a vehicle without touching it. The gap is in meters.
signal near_miss(gap: float)
signal bumped(strength: float, at: Vector3)

const DATA_PATH := "res://data/traffic/traffic.json"
const NEAR := 60.0
const FAR := 200.0
const FORGET := 235.0
## In view of the camera, vehicles only appear in the haze.
const SEEN_FROM := 150.0
const OUTLINE_DISTANCE := 50.0
const THINK_TIME := 0.13
## Half the width of a vehicle that does not fit well into a street with one lane for both directions.
const TOO_WIDE := 1.0
const TURN_RATE := 2.4
const SQUEEZE_SPEED := 1.8
const NEAR_MISS := 1.25
const NEAR_MISS_SPEED := 8.0
const LAMPS := 8
const CLOSE := 55.0

class Model:
	var id := ""
	var mesh: ArrayMesh
	var hull: ArrayMesh
	var half := Vector2.ZERO
	var height := 2.0
	var share := 1.0
	var weight := 1000.0
	var speed := 1.0
	var stops := false
	var only_small := false

## A crossing on the way of a car.
class Gate:
	var node := -1
	var way := -1
	var next := -1
	## Distances on the path of the car: the stop line, and the other side.
	var from := 0.0
	var to := 0.0

class Car:
	var node: MeshInstance3D
	var lines: MeshInstance3D
	var model: Model
	var at := Vector2.ZERO
	var facing := Vector2.UP
	var speed := 0.0
	var wanted := 0.0
	## Points to follow, with their distance from the start.
	var path := PackedVector2Array()
	var marks := PackedFloat32Array()
	## Speed allowed on each piece of the path.
	var limits := PackedFloat32Array()
	var index := 0
	## The point it steers to runs in front of it, on the path.
	var lead := 0.0
	var point := Vector2.ZERO
	var way := -1
	var lane := 0
	var gates: Array[Gate] = []
	var holds: Array[int] = []
	var think := 0.0
	var pause := 0.0
	var next_stop := 20.0
	var stuck := 0.0
	var pushy := 0.0
	## Nose to nose with somebody: how long it still creeps past them, on its right.
	var squeeze := 0.0
	## Meters that are missing to the place on the side where it wants to be.
	var short_of_side := 0.0
	var red := false
	## Steps to one side to pass somebody who stands in the way.
	var aside := 0.0
	var aside_wanted := 0.0
	var aside_time := 0.0
	var blocked_by_player := false
	## The car that it waits for, how long it still backs up, and a push away from a car it touches.
	var blocker: Car
	var back := 0.0
	var shove := Vector2.ZERO
	## Cones and buckets close in front of it.
	var things: Array[Clutter.Item] = []
	# After a hit.
	var slide := Vector2.ZERO
	var spin := 0.0
	var hop := 0.0
	var lift := 0.0
	var dazed := 0.0
	# For near misses.
	var beside := false
	var gap := INF
	var touched := 0.0
	## Time that this car has not moved for yet.
	var owed := 0.0
	## A car of the story: it stays, and it follows this trip.
	var guest := false
	var trip: RoadGraph.Trip
	## Does not care about lights and crossings.
	var reckless := false

var graph: RoadGraph
var cars: Array[Car] = []
## Cars fly from these too.
var ramps: Ramps
## They steer around cones and buckets, or send them flying.
var clutter: Clutter
var clock := 0.0
## The bounces of the song that the player hears, or less than 0. The cars around dance to it too.
var groove := -1.0
var hits := 0

var _data := {}
var _models: Array[Model] = []
var _shares := 0.0
var _player: ArcadeVehicle
var _city: CityMap
var _busy := {}
var _spawn_wait := 0.0
var _shadows := MultiMesh.new()
var _lamps := MultiMesh.new()
var _lamp_wait := 0.0
var _horns: Array[AudioStreamPlayer3D] = []
var _horn_wait := 0.0
var _owed := 0.0
var _drawn := -1
var _turn := 0
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func setup(city: CityMap, roads: RoadGraph, player: ArcadeVehicle) -> void:
	_city = city
	graph = roads
	_player = player
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	for info: Dictionary in _data.vehicles:
		var paint := Color(info.paint as String) if info.paint != "" else Color.TRANSPARENT
		var mesh := VehicleModels.whole(info.model, true, paint)
		var model := Model.new()
		model.id = info.model
		model.mesh = mesh.build()
		model.hull = mesh.build_hull()
		var size := model.mesh.get_aabb().size
		# Without the mirrors.
		model.half = Vector2(size.x * 0.46, size.z * 0.49)
		model.height = model.mesh.get_aabb().end.y
		model.share = info.share
		model.weight = info.weight
		model.speed = info.speed
		model.stops = info.get("stops", false)
		model.only_small = info.get("only_small", false)
		_shares += model.share
		_models.append(model)
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL | ArcadeVehicle.LAYER_POST
	_ray.hit_back_faces = true
	_make_shadows()
	_make_lamps()
	for i in 2:
		var horn := AudioStreamPlayer3D.new()
		horn.stream = VehicleAudio.HORN
		horn.unit_size = 12.0
		horn.max_distance = 90.0
		horn.volume_db = -9.0
		add_child(horn)
		_horns.append(horn)


func limit() -> int:
	return int([_data.cars_on_low, _data.cars_on_medium, _data.cars_on_high][GameSettings.quality])


## A car for the story, on the street of this place. The speed is a factor of the usual one.
func add_guest(id: String, spot: RoadGraph.Spot, trip: RoadGraph.Trip, speed: float, reckless: bool) -> Car:
	var car := Car.new()
	var looks := _models[_models.find_custom(func(model: Model) -> bool: return model.id == id)]
	car.model = Model.new()
	car.model.id = id
	car.model.mesh = looks.mesh
	car.model.hull = looks.hull
	car.model.half = looks.half
	car.model.weight = looks.weight
	car.model.speed = speed
	car.guest = true
	car.trip = trip
	car.reckless = reckless
	# In the direction that gets there first.
	var way := spot.edge * 2
	if graph.lanes(way) == 0 or (trip != null and graph._remaining_on(trip, spot, way + 1) < graph._remaining_on(trip, spot, way)):
		way += 1
	_extend(car, way)
	var along := spot.along if way % 2 == 0 else graph.length[spot.edge] - spot.along
	car.lead = clampf(along, 0.1, car.marks[-1] * 0.95)
	_move_point(car, 0.0)
	car.facing = car.path[car.index].direction_to(car.path[car.index + 1])
	car.at = car.point - car.facing * 4.0
	# Whoever stands there makes room.
	for other in cars.duplicate():
		if not other.guest and other.at.distance_to(car.at) < 14.0:
			_remove(other)
	_enter(car)
	return car


## Back to being one of many.
func release_guest(car: Car) -> void:
	car.guest = false
	car.trip = null
	car.reckless = false


## Away with a car that nobody sees.
func dismiss(car: Car) -> void:
	if car in cars:
		_remove(car)


## Start again around the player, for example after a jump to another place.
func refill() -> void:
	for car in cars.duplicate():
		_remove(car)
	for i in 60:
		if cars.size() >= limit():
			break
		_spawn(28.0, FAR, false)


func _physics_process(delta: float) -> void:
	if graph == null:
		return
	# When the phone is slow there are two physics steps per drawn frame. Traffic only needs one.
	_owed += delta
	var drawn := Engine.get_process_frames()
	if drawn == _drawn:
		return
	_drawn = drawn
	delta = minf(_owed, 0.1)
	_owed = 0.0
	_turn += 1
	var here := _flat(_player.global_position)
	clock += delta
	_spawn_wait -= delta
	if _spawn_wait <= 0.0:
		_spawn_wait = 0.25
		_forget()
		if cars.size() < limit():
			_spawn(NEAR, FAR, true)
	_horn_wait -= delta
	for i in cars.size():
		var car := cars[i]
		car.owed += delta
		# Far cars move every third frame, with three times the step.
		if (_turn + i) % 3 != 0 and car.dazed <= 0.0 and car.at.distance_squared_to(here) > CLOSE * CLOSE:
			continue
		var step := car.owed
		car.owed = 0.0
		if car.dazed > 0.0:
			_tumble(car, step)
		else:
			car.think -= step
			if car.think <= 0.0:
				car.think = THINK_TIME
				_think(car)
			_follow(car, step)
			_fly(car, step)
		_meet_player(car, step)
		_show(car)
		_place_shadow(i, car)
	_shadows.visible_instance_count = mini(cars.size(), _shadows.instance_count)
	_lamp_wait -= delta
	if _lamp_wait <= 0.0:
		_lamp_wait = 0.2
		_update_lamps()


# Coming and going ---------------------------------------------------------------

func _forget() -> void:
	var here := _flat(_player.global_position)
	for car in cars.duplicate():
		var away: float = car.at.distance_to(here)
		if car.guest:
			continue
		if away > FORGET or cars.size() > limit() or (car.stuck > 12.0 and not _in_view(car.at)):
			_remove(car)


func _remove(car: Car) -> void:
	_release(car)
	cars.erase(car)
	car.node.queue_free()


func _in_view(at: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(Vector3(at.x, 1.0, at.y))


## Try one random place. Avenues get more traffic than small streets.
func _spawn(near: float, far: float, hide_it: bool) -> void:
	var here := _flat(_player.global_position)
	var guess := here + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(near, far)
	var edges := graph.edges_in(Vector2i(floori(guess.x / RoadGraph.CELL), floori(guess.y / RoadGraph.CELL)))
	if edges.is_empty():
		return
	var edge: int = edges[_rng.randi() % edges.size()]
	if graph.length[edge] < 22.0 or graph.closed[edge] == 1 or _rng.randf() > float(_data.busy_by_street[graph.kind[edge]]):
		return
	var way := edge * 2 + (_rng.randi() % 2)
	if graph.lanes(way) == 0:
		way = way ^ 1
	var car := Car.new()
	car.model = _pick_model(edge)
	car.lane = _rng.randi() % graph.lanes(way)
	_extend(car, way)
	car.lead = _rng.randf_range(0.1, 0.8) * car.marks[-1]
	_move_point(car, 0.0)
	car.facing = car.path[car.index].direction_to(car.path[car.index + 1])
	car.at = car.point - car.facing * 4.0
	var away := car.at.distance_to(here)
	if away < near or away > far or (hide_it and away < SEEN_FROM and _in_view(car.at)) or not _is_free(car) or not _city.is_loaded(car.at):
		return
	car.speed = car.limits[car.index] * 0.8
	car.wanted = car.speed
	car.think = _rng.randf() * THINK_TIME
	car.next_stop = _between(_data.stop_every)
	_enter(car)


func _enter(car: Car) -> void:
	car.node = MeshInstance3D.new()
	car.node.mesh = car.model.mesh
	car.node.material_override = Toon.world()
	car.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.lines = MeshBuilder.outline_node(car.model.hull)
	car.lines.visibility_range_end = OUTLINE_DISTANCE
	car.node.add_child(car.lines)
	add_child(car.node)
	cars.append(car)
	_show(car)
	car.node.reset_physics_interpolation()


func _is_free(car: Car) -> bool:
	for other in cars:
		if other.at.distance_to(car.at) < 13.0:
			return false
		# Nobody comes the other way in a street with one shared lane.
		if other.way / 2 == car.way / 2 and other.way != car.way and graph.is_shared(car.way / 2):
			return false
	return true


func _pick_model(edge: int) -> Model:
	var kind := graph.kind[edge]
	for attempt in 8:
		var pick := _rng.randf() * _shares
		for model in _models:
			pick -= model.share
			# Without a share it only comes for the story.
			if pick <= 0.0 and model.share > 0.0:
				if (model.only_small and kind < RoadGraph.Kind.TERTIARY) or (model.half.x > TOO_WIDE and graph.is_shared(edge)):
					break
				return model
	return _models[0]


func _between(range_of: Array) -> float:
	return _rng.randf_range(range_of[0], range_of[1])


# Finding the way ----------------------------------------------------------------

## Add a street to the end of the path, in the right lane.
func _extend(car: Car, way: int) -> void:
	var edge := way / 2
	var lanes := graph.lanes(way)
	car.lane = clampi(car.lane, 0, lanes - 1)
	var offset := graph.lane_offset(way, car.lane)
	var line := graph.line_of(way)
	# The corners belong to the crossings. A car turns freely between the ends of two streets.
	var cut := minf(_cut(graph.start_of(way), edge), graph.length[edge] * 0.36)
	var cut_end := minf(_cut(graph.end_of(way), edge), graph.length[edge] * 0.36)
	var out := PackedVector2Array()
	var walked := 0.0
	for i in line.size():
		var before := line[maxi(i - 1, 0)].direction_to(line[i]) if i > 0 else line[0].direction_to(line[1])
		var after := line[i].direction_to(line[i + 1]) if i < line.size() - 1 else before
		var right := (before + after).normalized().orthogonal() * -1.0
		var point := line[i] + right * offset
		if i > 0:
			walked += line[i].distance_to(line[i - 1])
		if i == 0:
			point += after * cut
		elif i == line.size() - 1:
			point -= before * cut_end
		elif walked < cut + 0.5 or walked > graph.length[edge] - cut_end - 0.5:
			continue
		out.append(point)
	var fast: float = _data.speed_by_street[graph.kind[edge]]
	if car.path.is_empty():
		car.marks.append(0.0)
		car.path.append(out[0])
		car.limits.append(fast)
	else:
		# Across the crossing: slower the more it turns.
		var turn := absf(graph.heading(car.way, true).angle_to(graph.heading(way, false)))
		var gate := Gate.new()
		gate.node = graph.start_of(way)
		gate.way = car.way
		gate.next = way
		gate.from = car.marks[-1]
		car.limits[-1] = lerpf(fast, 4.2, clampf(turn / 1.3, 0.0, 1.0))
		_append(car, out[0], fast)
		gate.to = car.marks[-1]
		car.gates.append(gate)
	for i in range(1, out.size()):
		_append(car, out[i], fast)
	car.way = way


func _append(car: Car, point: Vector2, fast: float) -> void:
	car.marks.append(car.marks[-1] + car.path[-1].distance_to(point))
	car.path.append(point)
	car.limits.append(fast)


## Half of the widest street at a crossing, and some room for the corner.
func _cut(node: int, edge: int) -> float:
	var widest := 0.0
	var many := 0
	for way in graph.ways_from(node):
		if way / 2 != edge:
			many += 1
			widest = maxf(widest, graph.width[way / 2])
	return widest * 0.5 + 1.8 if many > 1 else 0.6


## Straight on is most likely, and big streets more than small ones.
func _choose_next(car: Car) -> int:
	var node := graph.end_of(car.way)
	if car.trip != null:
		var planned := graph.next_way(car.trip, node)
		if planned >= 0 and planned != (car.way ^ 1):
			return planned
	var came := graph.heading(car.way, true)
	var best := -1
	var score := -INF
	for way in graph.ways_from(node):
		if graph.lanes(way) == 0 or way == (car.way ^ 1):
			continue
		var turn := absf(came.angle_to(graph.heading(way, false)))
		var value := _rng.randf() * 1.6 + float(_data.busy_by_street[graph.kind[way / 2]]) - turn * 0.75
		if turn > 2.6:
			value -= 3.0
		if graph.is_shared(way / 2):
			if _someone_on(way ^ 1):
				value -= 6.0
			# Combis and buses stay on the wide streets when they can.
			if car.model.half.x > TOO_WIDE:
				value -= 4.0
		if graph.closed[way / 2] == 1:
			value -= 9.0
		value -= graph.flooded[way / 2] * 5.0
		if value > score:
			score = value
			best = way
	# The end of the street: turn around.
	return best if best >= 0 else (car.way ^ 1 if graph.lanes(car.way ^ 1) > 0 else -1)


func _someone_on(way: int) -> bool:
	for car in cars:
		if car.way == way:
			return true
		for gate in car.gates:
			if gate.next == way or gate.way == way:
				return true
	return false


## The street where the car is now. "way" is where its path ends.
func _way_here(car: Car) -> int:
	return car.way if car.gates.is_empty() else car.gates[0].way


## Run the point in front of the car along the path.
func _move_point(car: Car, meters: float) -> void:
	car.lead = minf(car.lead + meters, car.marks[-1])
	while car.index < car.path.size() - 2 and car.marks[car.index + 1] <= car.lead:
		car.index += 1
	var piece := car.marks[car.index + 1] - car.marks[car.index]
	car.point = car.path[car.index].lerp(car.path[car.index + 1], (car.lead - car.marks[car.index]) / maxf(piece, 0.01))
	if car.index > 12:
		car.path = car.path.slice(car.index)
		car.marks = car.marks.slice(car.index)
		car.limits = car.limits.slice(car.index)
		car.index = 0


# Driving ------------------------------------------------------------------------

## Eight times a second: decide how fast to go.
func _think(car: Car) -> void:
	if car.marks[-1] - car.lead < 34.0:
		var next := _choose_next(car)
		if next >= 0:
			var many := graph.lanes(next)
			if many > 1 and _rng.randf() < 0.3:
				car.lane = _rng.randi() % many
			_extend(car, next)
	var reach := car.at.distance_to(car.point)
	var front := car.lead - reach + car.model.half.y
	var fast := car.limits[car.index] * car.model.speed
	# Slowly through the water.
	if graph.flooded[_way_here(car) / 2] > 0.0 and not car.guest:
		fast *= 0.55
	# Slow down before a corner, not in it.
	for i in range(car.index + 1, car.limits.size()):
		var gap := maxf(car.marks[i] - front, 0.0)
		if gap > 26.0:
			break
		fast = minf(fast, sqrt(pow(car.limits[i] * car.model.speed, 2.0) + 6.0 * gap))
	car.red = false
	while not car.gates.is_empty() and front - car.model.half.y * 2.0 > car.gates[0].to:
		if _busy.get(car.gates[0].node) == car:
			_busy.erase(car.gates[0].node)
		car.gates.pop_front()
	for i in car.gates.size():
		var gap := car.gates[i].from - front
		if gap > 24.0:
			break
		if gap > -1.0 and not _may_enter(car, i, gap):
			fast = minf(fast, sqrt(maxf(gap - 0.6, 0.0) * 6.0))
			break
	fast = minf(fast, _room_ahead(car))
	if clutter != null:
		fast = minf(fast, _mind_things(car))
	# Microbuses, combis and taxis stop anywhere for a passenger.
	if car.model.stops and car.pause <= 0.0:
		car.next_stop -= THINK_TIME
		if car.next_stop <= 0.0:
			var clear := car.gates.is_empty() or car.gates[0].from - front > 14.0
			if clear and graph.kind[car.way / 2] >= RoadGraph.Kind.SECONDARY:
				car.pause = _between(_data.stop_time)
				car.next_stop = _between(_data.stop_every) + car.pause
	if car.pause > 0.0:
		car.pause -= THINK_TIME
		fast = 0.0
	car.wanted = fast
	if car.speed < 0.4 and not car.red and car.pause <= 0.0:
		car.stuck += THINK_TIME
		if car.stuck > 2.5:
			_honk(car)
		if car.stuck > 1.6 and car.blocked_by_player and car.aside_time <= 0.0:
			_go_around(car)
		if car.stuck > 3.5:
			# Somebody has to go first, and somebody has to make room.
			if car.blocker != null and car.blocker.facing.dot(car.facing) < 0.6 and _rng.randf() < 0.6 and _is_free_behind(car):
				car.back = _rng.randf_range(1.4, 2.4)
				car.pause = car.back + _rng.randf_range(0.8, 2.0)
			else:
				car.pushy = 1.6
			car.stuck = 0.0 if _in_view(car.at) else car.stuck
	else:
		car.stuck = maxf(car.stuck - THINK_TIME * 0.5, 0.0)
	car.pushy = maxf(car.pushy - THINK_TIME, 0.0 if not car.reckless else 0.5)
	car.aside_time = maxf(car.aside_time - THINK_TIME, 0.0)
	car.squeeze = maxf(car.squeeze - THINK_TIME, 0.0)
	if car.aside_time <= 0.0:
		car.aside_wanted = 0.0


func _is_free_behind(car: Car) -> bool:
	for other in cars:
		var away := other.at - car.at
		if other != car and away.dot(car.facing) < 0.0 and away.length() < car.model.half.y + other.model.half.y + 5.0 and absf(away.cross(car.facing)) < 2.6:
			return false
	var here := _flat(_player.global_position) - car.at
	return here.dot(car.facing) > 0.0 or here.length() > car.model.half.y + 8.0


## Go around cones, crates and buckets when the next lane is free. Returns the speed for that.
func _mind_things(car: Car) -> float:
	car.things.clear()
	if car.at.distance_squared_to(_flat(_player.global_position)) > 130.0 * 130.0:
		return INF
	var right := car.facing.orthogonal() * -1.0
	var need := car.model.half.x + 0.42
	var view := car.model.half.y + 7.0 + car.speed * 1.5
	var most_left := 0.0
	var most_right := 0.0
	var close := INF
	for item in clutter.items:
		var away := Vector2(item.at.x, item.at.z) - car.at
		if absf(away.x) > view or absf(away.y) > view or item.flying or item.at.y > 1.4:
			continue
		var forward := away.dot(car.facing)
		if forward < -car.model.half.y - 0.6 or forward > view:
			continue
		var from_lane := away.dot(right) + car.aside
		if absf(from_lane) > need + 1.6:
			continue
		car.things.append(item)
		if absf(from_lane) >= need:
			continue
		close = minf(close, forward - car.model.half.y)
		if from_lane >= 0.0:
			most_left = minf(most_left, from_lane - need)
		else:
			most_right = maxf(most_right, from_lane + need)
	if close == INF or car.aside_time > 0.7:
		return INF
	var goal := most_left if most_right == 0.0 else most_right if most_left == 0.0 else 0.0
	if goal == 0.0 or absf(goal) > 1.7:
		# There is no way around.
		return INF
	for other in cars:
		var away := other.at - car.at
		var forward := away.dot(car.facing)
		if other != car and absf(away.dot(right) - (goal - car.aside)) < car.model.half.x + other.model.half.x + 0.3 \
				and absf(away.dot(right)) > 1.2 and forward > -9.0 and forward < (9.0 if other.facing.dot(car.facing) > 0.0 else 30.0):
			# Wait for a gap, but not long.
			return maxf(close * 0.5, 3.0)
	car.aside_wanted = goal
	car.aside_time = 0.6
	return maxf(6.0, close * 1.2)


## Pass the player on the side with more room.
func _go_around(car: Car) -> void:
	var edge := car.way / 2
	var spot := graph.nearest(car.at, 20.0)
	if spot.edge < 0:
		return
	var side := car.facing.orthogonal() * -1.0
	var mine := (car.at - spot.point).dot(side)
	var theirs := (_flat(_player.global_position) - spot.point).dot(side)
	var space := graph.width[edge] * 0.5 - car.model.half.x
	var need := _player.spec.collision_size.x * 0.5 + car.model.half.x + 0.7
	var best := 0.0
	for goal: float in [theirs - need, theirs + need]:
		var over := maxf(absf(goal) - space, 0.0)
		var free := true
		for other in cars:
			var away := other.at - car.at
			if other != car and absf(away.dot(car.facing)) < 9.0 and absf(away.dot(side) - (goal - mine)) < 2.0:
				free = false
		if free and over < 1.0 and (best == 0.0 or absf(goal - mine) < absf(best)):
			best = goal - mine
	if best != 0.0:
		car.aside_wanted = best
		car.aside_time = 4.5


func _may_enter(car: Car, number: int, gap: float) -> bool:
	var gate := car.gates[number]
	if car.pushy > 0.0 or car.reckless:
		return true
	if graph.lights[gate.node] == 1 and graph.length[gate.way / 2] > 32.0:
		var color := RoadGraph.light(graph.heading(gate.way, true), clock)
		if color == 0 or (color == 1 and gap > car.speed * 0.9):
			car.red = true
			return false
	# The crossings of a divided avenue are a few meters apart. Take all of them or none, so
	# nobody waits in the middle for someone who waits for them.
	var group: Array[Gate] = [gate]
	for i in range(number + 1, car.gates.size()):
		if car.gates[i].from - group[-1].to > 13.0:
			break
		group.append(car.gates[i])
	for item in group:
		if graph.degree(item.node) > 2 and not _is_open(car, item):
			return false
	if gap < 9.0:
		for item in group:
			if graph.degree(item.node) > 2:
				_busy[item.node] = car
	return true


func _is_open(car: Car, gate: Gate) -> bool:
	var holder: Car = _busy.get(gate.node)
	if holder == null or holder == car:
		return true
	# Two that come from the same street can follow each other.
	for other in holder.gates:
		if other.node == gate.node and other.way == gate.way:
			return true
	return false


func _release(car: Car) -> void:
	for node: int in _busy.keys():
		if _busy[node] == car:
			_busy.erase(node)


## The speed that keeps a distance to whoever is in front.
func _room_ahead(car: Car) -> float:
	var look := (car.point - car.at).normalized()
	var ahead := car.facing if look.dot(car.facing) < 0.3 else (car.facing + look).normalized()
	var side := ahead.orthogonal()
	var view := 7.0 + car.speed * 1.7 + car.model.half.y
	var out := INF
	car.blocked_by_player = false
	car.blocker = null
	car.shove = Vector2.ZERO
	var here := _way_here(car)
	var narrow := graph.is_shared(here / 2)
	for other in cars:
		if other == car:
			continue
		var away := other.at - car.at
		if away.length_squared() < 64.0 and absf(car.hop - other.hop) < 1.4:
			var push := _overlap(away, car.facing, car.model.half, other.facing, other.model.half)
			if push != Vector2.ZERO:
				# They touch: each one gives way a bit.
				car.shove -= push * 0.5
		var forward := away.dot(ahead)
		if forward <= 0.0 or forward > view + other.model.half.y:
			continue
		# One lane for both directions: everybody moves over to the right, and slowly past each other.
		if narrow and other.facing.dot(car.facing) < -0.7 and _way_here(other) / 2 == here / 2 and forward < 30.0:
			car.aside_wanted = minf(car.model.half.x + 0.22, graph.width[here / 2] * 0.5 - car.model.half.x)
			car.aside_time = 1.4
			out = minf(out, 3.6 if forward < 16.0 else 5.5)
		# Two that turn into the same lane go one after the other.
		var merges := other.way == car.way and other.lane == car.lane and not car.gates.is_empty() and other.facing.dot(car.facing) > 0.5
		var free := _keep_away(car, ahead, side, away, other.facing, other.model.half, other.speed, 1.5 if merges and absf(away.dot(side)) < 5.0 else 0.0)
		# Everybody makes room for somebody in a real hurry.
		if car.reckless and car.model.speed > 1.3 and free < car.speed and not other.guest and other.facing.dot(car.facing) > 0.7:
			var way := -1.0 if away.dot(side) > 0.0 else 1.0
			other.aside_wanted = way * 1.5
			other.aside_time = 2.5
			car.aside_wanted = way * -1.1
			car.aside_time = 1.2
		if free < 0.5 and free < out:
			car.blocker = other
		# Nose to nose in a narrow street, and nobody moves: both ease over and creep past each other.
		if other.facing.dot(car.facing) < -0.6 and free < SQUEEZE_SPEED and (car.squeeze > 0.0 or car.stuck > 0.8):
			var space := graph.width[here / 2] * 0.5 - car.model.half.x
			car.squeeze = 1.5
			car.aside_wanted = maxf(car.aside_wanted, minf(car.model.half.x + 0.35, space))
			car.aside_time = 1.5
			# First to the side, and forward when there is room, or when there is no more street.
			var apart := absf(away.dot(car.facing.orthogonal()))
			var ready := car.aside > car.aside_wanted - 0.05 and car.short_of_side < 0.15
			if apart > car.model.half.x + other.model.half.x + 0.12 or ready:
				free = SQUEEZE_SPEED
		out = minf(out, free)
	if _player.global_position.y > 3.0:
		return out
	var half := Vector2(_player.spec.collision_size.x, _player.spec.collision_size.z) * 0.5
	var facing := _flat(-_player.global_basis.z).normalized()
	var to_player := _flat(_player.global_position) - car.at
	var room := _keep_away(car, ahead, side, to_player, facing, half, _player.forward_speed)
	car.blocked_by_player = room < 0.5 and room <= out
	if car.aside_time > 0.0 and car.blocked_by_player:
		room = 2.2
	return minf(out, room)


func _keep_away(car: Car, ahead: Vector2, side: Vector2, away: Vector2, facing: Vector2, half: Vector2, speed: float, extra := 0.0) -> float:
	var forward := away.dot(ahead)
	if forward <= 0.0:
		return INF
	var along := absf(facing.dot(ahead))
	var across := absf(facing.dot(side))
	var wide := car.model.half.x + half.x * along + half.y * across + 0.25 + extra
	if absf(away.dot(side)) > wide:
		return INF
	var gap := forward - car.model.half.y - half.y * along - half.x * across - 2.2
	return maxf(speed * facing.dot(ahead), 0.0) + maxf(gap, 0.0) * 0.8 if gap > 0.0 else 0.0


func _follow(car: Car, delta: float) -> void:
	car.at += car.shove * minf(delta * 5.0, 1.0)
	if car.back > 0.0:
		car.back -= delta
		car.speed = 0.0
		car.at -= car.facing * 1.9 * delta
		return
	var push := 9.0 if car.wanted <= car.speed else 6.0 if car.reckless and car.model.speed > 1.3 else 3.2
	car.speed = move_toward(car.speed, car.wanted, push * delta)
	# The point stays a little ahead, farther when the car is fast.
	var reach := 2.6 + car.model.half.y * 0.5 + car.speed * 0.22
	for i in 4:
		var short := reach - car.at.distance_to(car.point)
		if short <= 0.02 or car.lead >= car.marks[-1]:
			break
		_move_point(car, short)
	car.aside = move_toward(car.aside, car.aside_wanted, delta * (1.2 + car.speed * 0.4))
	var goal := car.point
	if car.aside != 0.0:
		goal += car.path[car.index].direction_to(car.path[car.index + 1]).orthogonal() * -car.aside
	if car.squeeze > 0.0:
		# So slowly that steering does not help.
		var right := car.facing.orthogonal() * -1.0
		car.short_of_side = (goal - car.at).dot(right)
		car.at += right * clampf(car.short_of_side, -delta, delta)
	var turn := car.facing.angle_to(goal - car.at)
	var most := TURN_RATE * delta * clampf(car.speed / 3.0, 0.0, 1.0)
	car.facing = car.facing.rotated(clampf(turn, -most, most)).normalized()
	# When the point is behind after a hit, slip around instead of circling it.
	var course := car.facing.slerp((goal - car.at).normalized(), 0.5) if absf(turn) < 2.8 else car.facing
	car.at += course * car.speed * delta
	for item in car.things:
		if not item.flying and car.speed > 0.6:
			var away := Vector2(item.at.x, item.at.z) - car.at
			var to_right := -away.cross(car.facing)
			if absf(away.dot(car.facing)) < car.model.half.y + 0.2 and absf(to_right) < car.model.half.x + 0.2:
				var out := car.facing.orthogonal() * -signf(to_right)
				clutter.knock(item, Vector3(car.facing.x, 0, car.facing.y) * car.speed, Vector3(out.x, 0, out.y))


## Over a ramp: up the planks, and through the air after them.
func _fly(car: Car, delta: float) -> void:
	if ramps == null:
		return
	var ground := ramps.height_at(car.at)
	if ground > car.hop:
		car.lift = clampf((ground - car.hop) / maxf(delta, 0.001), 0.0, car.speed * 0.42 + 1.0)
		car.hop = ground
	elif car.hop > 0.0:
		car.lift -= 13.0 * delta
		car.hop = maxf(car.hop + car.lift * delta, ground)
		if car.hop <= 0.0:
			car.lift = 0.0


func _show(car: Car) -> void:
	var wobble := sin(clock * 17.0 + car.model.share + car.lane * 2.0) * 0.012 * clampf(car.speed / 5.0, 0.3, 1.0)
	var hop := 0.0
	var sway := 0.0
	if groove >= 0.0 and car.dazed <= 0.0:
		var near := clampf(1.4 - car.at.distance_to(_flat(_player.global_position)) / 60.0, 0.0, 1.0)
		hop = absf(sin(groove * PI)) * near
		sway = sin(groove * PI) * near * (0.02 if car.lane % 2 == 0 else -0.02)
		wobble = lerpf(wobble, hop * 0.035 - exp(-12.0 * fposmod(groove, 1.0)) * near * 0.045, near)
	var turned := Basis(Vector3.UP, atan2(-car.facing.x, -car.facing.y))
	if car.dazed > 0.0:
		var tilt := clampf(car.spin * 0.05, -0.25, 0.25) + clampf(car.hop, 0.0, 3.0) * 0.3 * signf(car.spin)
		turned = turned * Basis(Vector3.FORWARD, tilt) * Basis(Vector3.RIGHT, clampf(car.lift * 0.05, -0.4, 0.4))
	elif car.hop > 0.0 or car.lift != 0.0:
		turned = turned * Basis(Vector3.RIGHT, clampf(car.lift * 0.045, -0.3, 0.3))
	# Nobody wants to see a car from the inside.
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var away := _flat(camera.global_position) - car.at
		car.node.visible = car.dazed > 0.0 or camera.global_position.y > car.model.height + 1.2 \
				or absf(away.dot(car.facing)) > car.model.half.y + 1.1 or absf(away.cross(car.facing)) > car.model.half.x + 0.7
	if sway != 0.0:
		turned = turned * Basis(Vector3.BACK, sway)
	car.node.global_transform = Transform3D(turned.scaled_local(Vector3(1.0 - wobble, 1.0 + wobble, 1.0)), Vector3(car.at.x, car.hop + hop * 0.03, car.at.y))


func _honk(car: Car) -> void:
	if _horn_wait > 0.0 or car.at.distance_to(_flat(_player.global_position)) > 60.0:
		return
	_horn_wait = _rng.randf_range(1.2, 3.5)
	for horn in _horns:
		if not horn.playing:
			horn.global_position = Vector3(car.at.x, 1.2, car.at.y)
			horn.pitch_scale = _rng.randf_range(0.75, 1.25) * (0.7 if car.model.weight > 3000.0 else 1.0)
			horn.play()
			return


# Hits and near misses -----------------------------------------------------------

## Slide, spin and hop after a hit, then drive on.
func _tumble(car: Car, delta: float) -> void:
	# It comes down before it drives on.
	car.dazed = maxf(car.dazed - delta, 0.01 if car.hop > 0.02 else 0.0)
	var step := car.slide * delta
	if step.length() > 0.001:
		_ray.from = Vector3(car.at.x, 0.8, car.at.y)
		var nose := step.normalized() * (car.model.half.x + 0.3)
		_ray.to = _ray.from + Vector3(step.x + nose.x, 0, step.y + nose.y)
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if hit.is_empty():
			car.at += step
		else:
			var normal := _flat(hit.normal).normalized()
			if normal.dot(step) > 0.0:
				normal = -normal
			car.slide = car.slide.bounce(normal) * 0.4 if normal != Vector2.ZERO else Vector2.ZERO
	_hit_others(car)
	car.facing = car.facing.rotated(car.spin * delta).normalized()
	# In the air nothing slows it down.
	var rub := 2.4 if car.hop <= 0.05 else 0.4
	car.slide *= exp(-rub * delta)
	car.spin *= exp(-rub * delta)
	car.lift -= 14.0 * delta
	if car.hop <= 0.0 and car.lift < -5.0:
		# It bounces once or twice.
		car.lift = -car.lift * 0.4
	car.hop = maxf(car.hop + car.lift * delta, 0.0)
	if car.dazed <= 0.0:
		car.hop = 0.0
		car.lift = 0.0
		car.speed = 0.0
		car.think = 0.4
		_honk(car)


## A car that slides runs into others, and they slide too.
func _hit_others(car: Car) -> void:
	for other in cars:
		var away := other.at - car.at
		if other == car or away.length_squared() > 64.0 or absf(car.hop - other.hop) > 1.4:
			continue
		var push := _overlap(away, car.facing, car.model.half, other.facing, other.model.half)
		if push == Vector2.ZERO:
			continue
		var out := push.normalized()
		car.at -= push * 0.5
		other.at += push * 0.5
		var theirs := other.slide if other.dazed > 0.0 else other.facing * other.speed
		var closing := (car.slide - theirs).dot(out)
		if closing < 0.5:
			continue
		var impulse := 1.3 * closing / (1.0 / car.model.weight + 1.0 / other.model.weight)
		car.slide -= out * impulse / car.model.weight
		if closing > 2.0 or other.dazed > 0.0:
			other.slide = theirs + out * impulse / other.model.weight
			other.spin += clampf((-away * 0.5).cross(out) * closing * 0.25, -4.0, 4.0)
			other.dazed = maxf(other.dazed, clampf(0.4 + closing * 0.08, 0.5, 1.6))
			other.lift = maxf(other.lift, clampf((closing - 4.0) * 0.3, 0.0, 4.0))
			other.speed = 0.0
			other.pause = 0.0
			other.back = 0.0


func _meet_player(car: Car, delta: float) -> void:
	car.touched = maxf(car.touched - delta, 0.0)
	var center := _flat(_player.global_position)
	if car.at.distance_squared_to(center) > 90.0:
		if car.beside:
			_end_pass(car)
		return
	var facing := _flat(-_player.global_basis.z).normalized()
	var half := Vector2(_player.spec.collision_size.x, _player.spec.collision_size.z) * 0.5
	var away := car.at - center
	# One of them may fly over the other.
	if absf(_player.global_position.y - car.hop) < 1.6:
		var push := _overlap(away, facing, half, car.facing, car.model.half)
		if push != Vector2.ZERO:
			_bump(car, push, away)
			return
	# Side by side, and moving past each other: how close was it?
	var along := absf(away.dot(facing))
	var reach := half.y + car.model.half.y * absf(car.facing.dot(facing)) + car.model.half.x * absf(car.facing.cross(facing))
	if along < reach:
		car.beside = true
		var wide := half.x + car.model.half.x * absf(car.facing.dot(facing)) + car.model.half.y * absf(car.facing.cross(facing))
		car.gap = minf(car.gap, absf(away.cross(facing)) - wide)
	elif car.beside:
		_end_pass(car)


func _end_pass(car: Car) -> void:
	var passing := (_flat(_player.linear_velocity) - car.facing * car.speed).length()
	if car.gap < NEAR_MISS and car.touched <= 0.0 and passing > NEAR_MISS_SPEED and _player.linear_velocity.length() > NEAR_MISS_SPEED:
		near_miss.emit(maxf(car.gap, 0.0))
		if car.gap < 0.6:
			_honk(car)
	car.beside = false
	car.gap = INF


## The shortest way out of an overlap of two turned rectangles, from the first to the second.
static func _overlap(away: Vector2, facing_a: Vector2, half_a: Vector2, facing_b: Vector2, half_b: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var least := INF
	for axis: Vector2 in [facing_a, facing_a.orthogonal(), facing_b, facing_b.orthogonal()]:
		var a := half_a.y * absf(facing_a.dot(axis)) + half_a.x * absf(facing_a.cross(axis))
		var b := half_b.y * absf(facing_b.dot(axis)) + half_b.x * absf(facing_b.cross(axis))
		var offset := away.dot(axis)
		var depth := a + b - absf(offset)
		if depth <= 0.0:
			return Vector2.ZERO
		if depth < least:
			least = depth
			best = axis * signf(offset if offset != 0.0 else 1.0) * depth
	return best


func _bump(car: Car, push: Vector2, away: Vector2) -> void:
	var out := push.normalized()
	# The car gives way, or the player when there is a wall behind it.
	_ray.from = Vector3(car.at.x, 0.8, car.at.y)
	_ray.to = _ray.from + Vector3(out.x, 0, out.y) * (push.length() + car.model.half.x + 0.2)
	if get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		car.at += push
	else:
		_player.linear_velocity -= Vector3(out.x, 0, out.y) * minf(push.length() * 8.0, 4.0)
	var mine := _flat(_player.linear_velocity)
	var other := car.slide if car.dazed > 0.0 else car.facing * car.speed
	var closing := (mine - other).dot(out)
	if closing <= 0.2:
		return
	var weight := car.model.weight
	var impulse := 1.35 * closing / (1.0 / _player.mass + 1.0 / weight)
	# The player loses less than in real life, so a touch does not end the ride.
	var boost := _player.boost
	_player.linear_velocity -= Vector3(out.x, 0, out.y) * impulse / _player.mass * (0.08 if boost else 0.45)
	var thrown := 1.6 if boost else 1.0
	car.slide = other + out * impulse / weight * thrown
	var arm := (_flat(_player.global_position) + away * 0.5) - car.at
	car.spin = clampf(arm.cross(out) * closing * 0.4 * thrown, -9.0, 9.0)
	car.lift = clampf((closing - 2.0) * 0.42 * thrown, 0.0, 9.5)
	car.dazed = clampf(0.5 + closing * 0.1 * thrown, 0.6, 2.6)
	car.speed = 0.0
	car.pause = 0.0
	if car.touched <= 0.0:
		hits += 1
		bumped.emit(closing, Vector3(car.at.x, 1.4, car.at.y))
		if closing > 3.0:
			_player.crashed.emit(closing)
	car.touched = 1.5


# Drawing ------------------------------------------------------------------------

func _make_shadows() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_shadows.transform_format = MultiMesh.TRANSFORM_3D
	_shadows.mesh = plane
	# Some more for the story.
	_shadows.instance_count = int(_data.cars_on_high) + 10
	_shadows.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _shadows
	node.material_override = Toon.blob_shadow()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9000, -1, -9000), Vector3(18000, 3, 18000))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)


func _place_shadow(i: int, car: Car) -> void:
	var turned := Basis(Vector3.UP, atan2(-car.facing.x, -car.facing.y))
	var size := Vector3(car.model.half.x * 3.0, 1.0, car.model.half.y * 2.5)
	var offset := -Vector3(Toon.SUN.x, 0, Toon.SUN.z) * (0.45 + car.hop)
	_shadows.set_instance_transform(i, Transform3D(turned.scaled_local(size), Vector3(car.at.x, 0.045, car.at.y) + offset))


## The lamps that are on, at the closest traffic lights. The posts are part of the map.
func _make_lamps() -> void:
	var disc := MeshBuilder.new()
	disc.cylinder(Vector3.ZERO, Vector3(0, 0, 0.055), 0.155, 8, Color.WHITE)
	_lamps.transform_format = MultiMesh.TRANSFORM_3D
	_lamps.use_colors = true
	_lamps.mesh = disc.build()
	_lamps.instance_count = LAMPS * 6
	_lamps.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _lamps
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	node.material_override = glow
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9000, -1, -9000), Vector3(18000, 12, 18000))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)


func _update_lamps() -> void:
	var here := _flat(_player.global_position)
	var near := []
	for post: Transform3D in _city.lights_near(_player.global_position, 100.0):
		near.append([here.distance_squared_to(_flat(post.origin)), post])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var used := 0
	for item: Array in near.slice(0, LAMPS):
		var post: Transform3D = item[1]
		var state := RoadGraph.light(_flat(post.basis.z), clock)
		var color: Color = [Color("ff3b3b"), Color("ffd23f"), Color("3dff8f")][state]
		for box in StreetKit.LIGHT_BOXES:
			for side: float in [-1.0, 1.0]:
				var lamp := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), box + Vector3(0, 0.33 - state * 0.33, side * 0.15))
				_lamps.set_instance_transform(used, post * lamp)
				_lamps.set_instance_color(used, color)
				used += 1
	_lamps.visible_instance_count = used


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
