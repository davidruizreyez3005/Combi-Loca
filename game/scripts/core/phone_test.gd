class_name PhoneTest
extends Node
## Drives by itself through the heaviest places of the city and measures this phone. The results
## are for a screenshot. The 3D resolution stays fixed, so the numbers can be compared.

signal progressed(number: int, total: int)
signal finished(results: Array)

const PATH := "res://data/world/phone_test.json"
const SAVED := "user://phone_test.json"

var results: Array[Dictionary] = []
var running := false

var _main: Node
var _car: ArcadeVehicle
var _city: CityMap
var _driver: AutoDriver
var _trip: RoadGraph.Trip
var _goal := Vector3.ZERO
var _turbo := false
var _reach: Array = []
var _measuring := false
var _frames := PackedFloat32Array()
var _last := 0
var _stopped := false


func setup(main: Node) -> void:
	_main = main
	_car = main.get_node("Vehicle")
	_city = main.fares._city
	_driver = AutoDriver.new(_car, main.fares.graph, main.traffic)
	RenderingServer.frame_post_draw.connect(_on_drawn)


## "seconds" shortens the test for the automatic checks.
func run(seconds := -1.0) -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if seconds > 0.0:
		plan.seconds = seconds
	_reach = plan.trip
	running = true
	results.clear()
	for i in plan.places.size():
		progressed.emit(i + 1, plan.places.size())
		await _measure(plan.places[i], plan)
		if _stopped:
			break
	running = false
	_car.throttle = 0.0
	_car.steer = 0.0
	var file := FileAccess.open(SAVED, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"phone": DeviceReport.text(), "results": results}, "\t"))
	finished.emit(results)


func stop() -> void:
	_stopped = true


func _measure(place: Dictionary, plan: Dictionary) -> void:
	var graph := _driver.graph
	var spot := graph.nearest(Vector2(place.at[0], place.at[1]))
	var facing := spot.direction if graph.ahead[spot.edge] > 0 else -spot.direction
	# The same people and cars every time.
	seed(57)
	var started := Time.get_ticks_msec()
	await _main.move_to(Transform3D(Basis(Vector3.UP, atan2(-facing.x, -facing.y)), Vector3(spot.point.x, 0.4, spot.point.y)))
	var loading := Time.get_ticks_msec() - started
	_choose_trip(_reach)
	_turbo = place.get("turbo", false)
	await _wait(plan.settle)
	_frames.clear()
	_last = 0
	_measuring = true
	var result := {"place": CityMap.short_name(_city.street_at(_car.global_position)), "load": loading, "draws": 0, "triangles": 0,
			"physics": 0.0, "logic": 0.0, "drawing": 0.0, "street": 999.0, "turbo": _turbo}
	if result.place == "":
		result.place = "%d, %d" % [place.at[0], place.at[1]]
	var looks := 0
	var left := float(plan.seconds)
	while left > 0.0 and not _stopped:
		await _wait(0.5)
		left -= 0.5
		looks += 1
		var pacer: FramePacer = _main._pacer
		result.draws = maxi(result.draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		result.triangles = maxi(result.triangles, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		result.physics += pacer.physics
		result.logic += pacer.logic
		result.drawing += pacer.drawing
		result.street = minf(result.street, _city.street_ahead(_car.global_position, _car.linear_velocity))
	_measuring = false
	for part: String in ["physics", "logic", "drawing"]:
		result[part] /= maxi(looks, 1)
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	for frame in sorted:
		total += frame
	result.fps = sorted.size() / total if total > 0.0 else 0.0
	# 95 of 100 frames were at least this fast.
	result.slow = 1.0 / sorted[int((sorted.size() - 1) * 0.95)] if not sorted.is_empty() else 0.0
	result.memory = DeviceReport.used_memory() / 1048576
	results.append(result)


## Real seconds that work in slow motion too.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _choose_trip(reach: Array) -> void:
	var graph := _driver.graph
	var here := Vector2(_car.global_position.x, _car.global_position.z)
	var spot := graph.nearest(here)
	_trip = null
	for attempt in 60:
		var row := (randi() % (graph.stops.size() / 5)) * 5
		var at := here + Vector2.from_angle(randf() * TAU) * randf_range(reach[0], reach[1])
		var near := graph.stops_near(at, 140.0)
		if near.is_empty():
			continue
		row = near[randi() % near.size()]
		at = Vector2(graph.stops[row], graph.stops[row + 1])
		var trip := graph.trip_to(at)
		if graph.remaining(trip, spot) < reach[1] * 2.5:
			_trip = trip
			_goal = Vector3(at.x, 0, at.y)
			return


func _physics_process(delta: float) -> void:
	if not running or not _main.ready_to_play:
		return
	if _trip != null and Vector2(_car.global_position.x, _car.global_position.z).distance_to(Vector2(_goal.x, _goal.z)) < 30.0:
		_choose_trip(_reach)
	_driver.bold = _turbo
	_driver.top_speed = 32.0 if _turbo else 24.0
	_driver.drive(delta, _trip, _goal)
	if _turbo and _driver.open_road and not _car.boost:
		_main.fares.sonido.charge = 1.0
		_main.fares.sonido.start()


func _on_drawn() -> void:
	var now := Time.get_ticks_usec()
	if _measuring and _last != 0:
		_frames.append((now - _last) / 1000000.0)
	_last = now
