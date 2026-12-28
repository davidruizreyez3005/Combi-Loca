class_name BotDriver
extends RefCounted
## Drives the combi along the real streets, with the same controls as the player. It is careful:
## it brakes for corners and for traffic, and does not drift. Only for tests and balancing.

var car: ArcadeVehicle
var fares: FareGame
var traffic: Traffic
## 1 is careful, more takes corners faster.
var nerve := 1.0
## Plays for fun: El Sonido on the straights, and does not brake for traffic.
var wild := false

var _trip: RoadGraph.Trip
var _person: FareGame.Ride
var _stuck := 0.0
var _back := 0.0


func _init(main: Node) -> void:
	car = main.get_node("Vehicle")
	fares = main.fares
	traffic = main.traffic


func step(delta: float) -> void:
	var graph := fares.graph
	var goal := Vector3.INF
	var trip: RoadGraph.Trip
	if fares.ride != null:
		trip = fares.ride.trip
		goal = FareGame._ring_of(fares.ride.goal, fares.ride.goal_turn)
		_person = null
	elif not fares.waiting.is_empty():
		if _person == null or _person not in fares.waiting:
			_person = fares.waiting[0]
			for other in fares.waiting:
				if other.stop.distance_to(car.global_position) < _person.stop.distance_to(car.global_position):
					_person = other
			_trip = graph.trip_to(Vector2(_person.stop.x, _person.stop.z))
		trip = _trip
		goal = FareGame._ring_of(_person.stop, _person.turn)
	if trip == null:
		_pedals(0.0, 0.0)
		return
	var at := Vector2(car.global_position.x, car.global_position.z)
	var spot := graph.nearest(at)
	var speed := car.forward_speed
	var target := Vector2(goal.x, goal.z)
	var away := at.distance_to(target)
	var fast := 32.0 if wild else 27.0
	var straight := true
	if away > 26.0 and spot.edge >= 0:
		var route := graph.route_points(trip, spot, 50.0)
		var look := 7.0 + maxf(speed, 0.0) * 0.45
		var walked := 0.0
		target = route[route.size() - 1]
		var found := false
		for i in range(1, route.size()):
			var piece := route[i].distance_to(route[i - 1])
			if not found and walked + piece > look:
				target = route[i - 1].lerp(route[i], (look - walked) / piece)
				found = true
			walked += piece
			if i < route.size() - 1:
				var bend := absf(route[i - 1].direction_to(route[i]).angle_to(route[i].direction_to(route[i + 1])))
				if bend > 0.2:
					straight = false
					fast = minf(fast, sqrt(pow(lerpf(18.0, 6.5, clampf(bend / 1.4, 0.0, 1.0)) * nerve, 2.0) + 2.0 * 9.0 * maxf(walked - 6.0, 0.0)))
	else:
		fast = sqrt(2.0 * 6.0 * maxf(away - 2.0, 0.0))
		straight = false
	var facing := Vector2(-car.global_basis.z.x, -car.global_basis.z.z).normalized()
	for other: Traffic.Car in ([] as Array[Traffic.Car]) if wild else traffic.cars:
		var to := other.at - at
		var ahead := to.dot(facing)
		if ahead > 0.0 and ahead < 9.0 + speed * 1.3 and absf(to.dot(facing.orthogonal())) < 2.1:
			fast = minf(fast, maxf(other.speed * other.facing.dot(facing), 0.0) + maxf(ahead - 8.0, 0.0) * 0.9)
	var turn := facing.angle_to(target - at)
	car.steer = clampf(turn * 2.4, -1.0, 1.0)
	car.drift = false
	if absf(turn) > 1.9 and speed < 6.0:
		fast = minf(fast, 4.0)
	if wild and straight and away > 130.0 and speed > 8.0:
		fares.sonido.start()
	# Backwards out of a corner when nothing moves.
	_stuck = _stuck + delta if absf(speed) < 0.7 and away > 8.0 else maxf(_stuck - delta, 0.0)
	if _stuck > 2.5:
		_stuck = 0.0
		_back = 1.5
	if _back > 0.0:
		_back -= delta
		car.steer = -car.steer
		_pedals(0.0, 1.0)
	elif speed < fast - 0.5 or car.boost:
		_pedals(1.0, 0.0)
	elif speed > fast + 0.5:
		_pedals(0.0, clampf((speed - fast) * 0.4, 0.2, 1.0))
	else:
		_pedals(0.0, 0.0)


func _pedals(gas: float, brake: float) -> void:
	car.throttle = gas
	car.brake = brake
