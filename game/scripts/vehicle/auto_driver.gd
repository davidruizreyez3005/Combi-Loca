class_name AutoDriver
extends RefCounted
## Drives along the real streets to a place, with the same controls as the player. It brakes for
## corners and for traffic, and does not drift. For the phone test, the tests and balancing.

var car: ArcadeVehicle
var graph: RoadGraph
var traffic: Traffic
## 1 is careful, more takes corners faster.
var nerve := 1.0
var top_speed := 27.0
## Drives through traffic instead of braking.
var bold := false
## A long straight street ahead, for El Sonido.
var open_road := false

var _stuck := 0.0
var _back := 0.0


func _init(vehicle: ArcadeVehicle, roads: RoadGraph, others: Traffic) -> void:
	car = vehicle
	graph = roads
	traffic = others


## One step toward a place. "trip" leads to its street.
func drive(delta: float, trip: RoadGraph.Trip, goal: Vector3) -> void:
	open_road = false
	if trip == null:
		_pedals(0.0, 0.0)
		return
	var at := Vector2(car.global_position.x, car.global_position.z)
	var spot := graph.nearest(at)
	var speed := car.forward_speed
	var target := Vector2(goal.x, goal.z)
	var away := at.distance_to(target)
	var fast := top_speed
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
	for other: Traffic.Car in ([] as Array[Traffic.Car]) if bold else traffic.cars:
		var to := other.at - at
		var ahead := to.dot(facing)
		if ahead > 0.0 and ahead < 9.0 + speed * 1.3 and absf(to.dot(facing.orthogonal())) < 2.1:
			fast = minf(fast, maxf(other.speed * other.facing.dot(facing), 0.0) + maxf(ahead - 8.0, 0.0) * 0.9)
	var turn := facing.angle_to(target - at)
	car.steer = clampf(turn * 2.4, -1.0, 1.0)
	car.drift = false
	if absf(turn) > 1.9 and speed < 6.0:
		fast = minf(fast, 4.0)
	open_road = straight and away > 130.0 and speed > 8.0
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
