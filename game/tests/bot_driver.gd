class_name BotDriver
extends RefCounted
## Plays the fare game: goes to the closest passenger and takes them where they want to go.
## Only for tests and balancing.

var driver: AutoDriver
var fares: FareGame
## 1 is careful, more takes corners faster.
var nerve := 1.0:
	set(value):
		nerve = value
		driver.nerve = value
## Plays for fun: El Sonido on the straights, and does not brake for traffic.
var wild := false

var _trip: RoadGraph.Trip
var _person: FareGame.Ride


func _init(main: Node) -> void:
	fares = main.fares
	driver = AutoDriver.new(main.get_node("Vehicle"), fares.graph, main.traffic)


func step(delta: float) -> void:
	var goal := Vector3.INF
	var trip: RoadGraph.Trip
	if fares.ride != null:
		trip = fares.ride.trip
		goal = FareGame._ring_of(fares.ride.goal, fares.ride.goal_turn)
		_person = null
	elif not fares.waiting.is_empty():
		var at := driver.car.global_position
		if _person == null or _person not in fares.waiting:
			_person = fares.waiting[0]
			for other in fares.waiting:
				if other.stop.distance_to(at) < _person.stop.distance_to(at):
					_person = other
			_trip = fares.graph.trip_to(Vector2(_person.stop.x, _person.stop.z))
		trip = _trip
		goal = FareGame._ring_of(_person.stop, _person.turn)
	driver.bold = wild
	driver.top_speed = 32.0 if wild else 27.0
	driver.drive(delta, trip, goal)
	if wild and driver.open_road:
		fares.sonido.start()
