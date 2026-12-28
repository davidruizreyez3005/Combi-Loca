class_name StoryBot
extends RefCounted
## Plays the missions of the story with the controls of the player. Only for tests and balancing.

var driver: AutoDriver
var story: StoryGame
var fares: FareGame
## How fast it takes corners with a cake on board.
var care := 0.75
var _trip: RoadGraph.Trip
var _wait := 0.0
var _time := 0.0
var _last_back := 0.0


func _init(main: Node) -> void:
	story = main.story
	fares = main.fares
	driver = AutoDriver.new(main.get_node("Vehicle"), fares.graph, main.traffic)


func step(delta: float) -> void:
	var car := driver.car
	_time += delta
	if story.state != StoryGame.State.STEP:
		car.throttle = 0.0
		car.brake = 1.0 if car.forward_speed > 1.0 else 0.0
		car.drift = false
		return
	var now := story.step
	# Someone with a cake drives like someone with a cake.
	driver.nerve = care if now.has("fragile") else 1.0
	driver.top_speed = 11.5 if now.kind == "announce" else 27.0
	driver.bold = now.has("mood") or now.kind in ["race", "paint"] or now.has("racer") or now.has("hunter")
	match now.kind:
		"tricks":
			# Round and round with the tail out.
			car.throttle = 1.0
			car.brake = 0.0
			car.steer = 1.0 if car.forward_speed > 4.5 else 0.0
			car.drift = car.forward_speed > 5.0
			return
		"dance":
			_dance(delta)
			return
		"shove":
			_shove(delta)
			return
		"catch":
			_wait -= delta
			var at := story._guest.at
			if _wait <= 0.0 or _trip == null:
				_wait = 1.5
				_trip = fares.graph.trip_to(at)
			var goal := Vector3(at.x, 0, at.y)
			# Not into it: behind it.
			if goal.distance_to(car.global_position) < 11.0:
				goal = car.global_position - car.global_basis.z * 3.0
			driver.drive(delta, _trip, goal)
		_:
			if fares.errand == null:
				return
			driver.drive(delta, fares.errand.trip, FareGame._ring_of(fares.errand.goal, fares.errand.goal_turn))
			if now.has("mood"):
				# Tail out in the corners, short enough to stay off the walls.
				car.drift = absf(car.steer) > 0.45 and car.forward_speed > 8.0
				# Not right before the goal: it would fly past.
				if story.meter < 0.7 and fares.meters_left > 380.0:
					fares.sonido.start()


## Like somebody with a feeling for it: most notes, a bit early or late.
func _dance(_delta: float) -> void:
	var baile := story.baile
	for note in baile.notes:
		if note.at > baile.time + 0.05:
			break
		if note.grade < 0 and baile.time > note.at + randf_range(-0.05, 0.2) and randf() < 0.75:
			baile.press(note.lane)


## Take a run-up and hit the closest truck, then back off.
func _shove(delta: float) -> void:
	var car := driver.car
	var truck := story._closest_truck()
	if truck == null:
		return
	var here := Vector2(car.global_position.x, car.global_position.z)
	if fares.graph.nearest(here).edge != Baile.edge_of(fares.graph) and here.distance_to(truck.at) > 22.0:
		driver.drive(delta, fares.errand.trip, Vector3(truck.at.x, 0, truck.at.y))
		return
	var facing := Vector2(-car.global_basis.z.x, -car.global_basis.z.z).normalized()
	var turn := facing.angle_to(truck.at - here)
	_wait -= delta
	car.drift = false
	if _wait > 0.0:
		car.throttle = 0.0
		car.brake = 1.0
		car.steer = -signf(turn) * 0.6 if absf(turn) > 0.2 else 0.0
		return
	car.brake = 0.0
	car.throttle = 1.0
	car.steer = clampf(turn * 2.4, -1.0, 1.0)
	if (absf(turn) > 1.2 and here.distance_to(truck.at) < 14.0) or absf(car.forward_speed) < 0.6 and _time > _last_back + 2.5:
		_wait = 1.7
		_last_back = _time + 1.7
