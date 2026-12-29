class_name FareGame
extends Node3D
## The fare loop: people wait at the curb, one gets in, the clock runs, and driving with style
## earns a tip. All the numbers are in data/fares/fares.json.

signal boarded(ride: Ride)
## "pay" has the parts: price, speed, style, streak, total.
signal delivered(ride: Ride, pay: Dictionary)
signal gave_up(ride: Ride)
## A combo gave the passenger patience.
signal time_won(seconds: float)
## The passenger asked for something crazy, or got it.
signal wish_changed
## Someone says something. The key is a line of the text file.
signal said(who: String, key: String, place: String)

const DATA_PATH := "res://data/fares/fares.json"
const LOOK_TIME := 0.2
const HOP_TIME := 0.45
const FORGET := 330.0
const PRICE_VIEW := 130.0
## Seconds between two remarks of a passenger.
const REMARK_TIME := 5.0

class Ride:
	var kind := ""
	var stop := Vector3.ZERO
	var turn := 0.0
	var goal := Vector3.ZERO
	var goal_turn := 0.0
	## The destination in both languages, as [text key or text, street].
	var place := ""
	var place_key := ""
	var trip: RoadGraph.Trip
	var meters := 0.0
	var price := 0
	var time := 0.0
	var figure: Node3D
	var marker: Node3D
	## A dare: which trick, how many times, and how many are done.
	var wish := ""
	var wish_count := 0
	var wish_done := 0

## The passenger on board, or null.
var ride: Ride
## A story mission runs: nobody else asks for a ride.
var on_mission := false
## Where the mission sends the player. It uses the same arrow and the same ring as a ride.
var errand: Ride
## Where the arrow points while nothing else goes on, for example to the person who starts the story.
var beacon := Vector3.INF
var waiting: Array[Ride] = []
var time_left := 0.0
## Meters to the destination by the rules of the road.
var meters_left := 0.0
var streak := 0
var tip := 0
var rules := {}
var style: StyleMeter
var graph: RoadGraph

var _city: CityMap
var _vehicle: ArcadeVehicle
var _camera: Camera3D
var _task := -1
var _next: Ride
var _look := 0.0
var _search := 0.0
var _arrow: MeshInstance3D
var _arrow_turn := 0.0
## The arrow rests while the pay is on the screen.
var _arrow_rest := 0.0
## Returns true while news stand where the arrow is.
var is_covered := func() -> bool: return false
var _aim := Vector3.ZERO
var _goal_marker: Node3D
var _best_left := INF
var _since_best := 0.0
var _last_at := Vector3.ZERO
var _drift_time := 0.0
var _remark_wait := 0.0
var _warned := false
var _time := 0.0
## Figures that hop in or out: [node, from, to or null for the vehicle, time, ends small].
var _hops: Array = []
var sonido := Sonido.new()
var pops := Pops.new()
var ramps: Ramps
var respeto: Respeto
var tianguis: Tianguis
var rain: Rain
## The way of the ride, measured again because of the water.
var _detour := -1
var _detour_trip: RoadGraph.Trip
var _detour_ride: Ride
var _soaked := 0.0
var _bumped := -10
var _wall_hit := 0.0
var _smash_wait := 0.0
var _was_fast := false
var _flight_shown := false
## The arrow shows the way through a closed street.
signal knows_shortcut
var shortcuts: Shortcuts
var _on_shortcut := false
## The passenger who hangs out of the door.
var _rider: Node3D
var _lean := 0.0
var _lean_speed := 0.0


func setup(city: CityMap, roads: RoadGraph, vehicle: ArcadeVehicle, camera: Camera3D, traffic: Traffic) -> void:
	_city = city
	graph = roads
	_vehicle = vehicle
	_camera = camera
	rules = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	style = StyleMeter.new(rules.style)
	style.banked.connect(_on_banked)
	style.lost.connect(func(_points: int) -> void: _remark("LINE_CRASH"))
	vehicle.crashed.connect(_on_crash)
	vehicle.landed.connect(_on_landed)
	traffic.near_miss.connect(_on_near_miss)
	traffic.bumped.connect(_on_bumped)
	vehicle.gearbox.launched.connect(func(quality: float) -> void:
		if quality == 1.0:
			_trick("STYLE_LAUNCH", rules.style.launch)
			pops.pop(_vehicle.global_position + Vector3.UP * 2.0, tr("POP_LAUNCH"), UiStyle.YELLOW))
	add_child(sonido)
	sonido.setup(vehicle, Workshop.improved(rules.sonido, "sonido"))
	pops.camera = camera
	_make_arrow()
	_goal_marker = _make_marker(UiStyle.PINK, UiStyle.YELLOW)
	_goal_marker.hide()
	add_child(_goal_marker)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_last_at = vehicle.global_position


func _exit_tree() -> void:
	if not pops.is_inside_tree():
		pops.free()
	finish_search()


## Before the streets change, for example on another day: nobody may be measuring a route.
func finish_search() -> void:
	if _detour >= 0:
		WorkerThreadPool.wait_for_task_completion(_detour)
		_detour = -1
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_next = null


## The streets have changed: measure the way of this ride again. If it is longer now, the
## passenger understands, and the clock gives the time back.
func find_detour() -> void:
	if ride == null or ride.trip == null or _detour >= 0:
		return
	_detour_ride = ride
	var goal := Vector2(ride.goal.x, ride.goal.z)
	_detour = WorkerThreadPool.add_task(func() -> void: _detour_trip = graph.trip_to(goal), false, "Detour")


func _take_detour() -> void:
	if not WorkerThreadPool.is_task_completed(_detour):
		return
	WorkerThreadPool.wait_for_task_completion(_detour)
	_detour = -1
	if ride == null or ride != _detour_ride:
		return
	var spot := graph.nearest(Vector2(_vehicle.global_position.x, _vehicle.global_position.z))
	var before := graph.remaining(ride.trip, spot)
	var after := graph.remaining(_detour_trip, spot)
	if after == INF:
		return
	ride.trip = _detour_trip
	_best_left = INF
	_since_best = 0.0
	_look = 0.0
	if before != INF and after > before + 60.0:
		var more := (after - before) / (float(rules.pace) * _vehicle.spec.pace)
		time_left += more
		time_won.emit(more)


## A story mission begins: everybody who waits goes home.
func start_mission() -> void:
	reset()
	on_mission = true


func end_mission() -> void:
	on_mission = false
	clear_errand()


## Show the way to a place. Without a trip the arrow points straight at it.
func send_to(goal: Vector3, turn: float, trip: RoadGraph.Trip) -> void:
	errand = Ride.new()
	errand.goal = goal
	errand.goal_turn = turn
	errand.trip = trip
	meters_left = _vehicle.global_position.distance_to(goal)
	_goal_marker.position = _ring_of(goal, turn)
	_goal_marker.show()
	_start_course()


## The errand is a vehicle that moves. The arrow points at it, or along the streets to it.
func move_errand(at: Vector3, direct := true) -> void:
	errand.goal = at
	_goal_marker.position = at
	if not direct:
		return
	_aim = at
	meters_left = _vehicle.global_position.distance_to(at)


func clear_errand() -> void:
	errand = null
	if ride == null:
		_goal_marker.hide()


## The ride, or else the errand of the mission.
func course() -> Ride:
	return ride if ride != null else errand


func _start_course() -> void:
	_best_left = INF
	_since_best = 0.0
	_last_at = _vehicle.global_position
	_aim = _goal_marker.position
	_on_shortcut = false
	_look = 0.0


## Forget the passenger and everyone who waits, for example after a jump to another place.
func reset() -> void:
	if ride != null:
		ride = null
		streak = 0
		_drop_rider()
	sonido.stop()
	pops.stop()
	errand = null
	_goal_marker.hide()
	style.clear()
	for person in waiting:
		_drop(person)
	waiting.clear()
	for hop: Array in _hops:
		(hop[0] as Node3D).queue_free()
	_hops.clear()
	_last_at = _vehicle.global_position
	_search = 0.0


func _physics_process(delta: float) -> void:
	if graph == null:
		return
	_time += delta
	_search -= delta
	if _search <= 0.0:
		_search = 0.25
		_find_people()
	if _detour >= 0:
		_take_detour()
	_soaked -= delta
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_TIME
		if course() != null and course().trip != null:
			_watch_route()
	_since_best += Vector2(_vehicle.global_position.x - _last_at.x, _vehicle.global_position.z - _last_at.z).length()
	_last_at = _vehicle.global_position
	_stunts(delta)
	if ride != null:
		_ride(delta)
	else:
		for person in waiting:
			if _is_stopped_at(person.stop):
				_board(person)
				break


func _process(delta: float) -> void:
	if graph == null:
		return
	_animate(delta)
	_turn_arrow(delta)
	if _rider != null:
		_move_rider(delta)


# People who wait ----------------------------------------------------------------

func _find_people() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if not on_mission:
			_accept(_next)
		_next = null
	if on_mission:
		return
	# During a ride, the next ones wait around the destination.
	var around := ride.goal if ride != null else _vehicle.global_position
	for person in waiting.duplicate():
		if person.stop.distance_to(around) > FORGET:
			waiting.erase(person)
			_drop(person)
	if waiting.size() >= int(rules.waiting_people):
		return
	var here := Vector2(around.x, around.z)
	var rows := graph.stops_near(here, rules.waiting_to)
	if rows.is_empty():
		return
	var row := _best_stop(rows, here) if ride == null else rows[randi() % rows.size()]
	var person := Ride.new()
	person.stop = Vector3(graph.stops[row], StreetKit.CURB, graph.stops[row + 1])
	person.turn = graph.stops[row + 2]
	if person.stop.distance_to(around) < float(rules.waiting_from):
		return
	for other in waiting:
		if other.stop.distance_to(person.stop) < 55.0:
			return
	if not _choose_goal(person):
		return
	person.kind = rules.passengers[randi() % rules.passengers.size()]
	_choose_wish(person)
	_next = person
	# Measuring the streets takes a moment on a phone, so it does not happen in this frame.
	_task = WorkerThreadPool.add_task(func() -> void: person.trip = graph.trip_to(Vector2(person.goal.x, person.goal.z)), false, "Fare route")


## Of a few corners, the one that is the easiest to reach: ahead, and on the right side of the street.
func _best_stop(rows: Array[int], here: Vector2) -> int:
	var facing := Vector2(-_vehicle.global_basis.z.x, -_vehicle.global_basis.z.z).normalized()
	var best := rows[0]
	var best_score := -INF
	for attempt in 5:
		var row: int = rows[randi() % rows.size()]
		var way := Vector2(graph.stops[row], graph.stops[row + 1]) - here
		var turn := graph.stops[row + 2]
		# A person faces the street, and the lane next to them goes to their right.
		var side := -Vector2(-sin(turn), -cos(turn)).orthogonal()
		var score := way.normalized().dot(facing) * 1.5 + side.dot(facing) - absf(way.length() - 110.0) / 110.0
		if score > best_score:
			best_score = score
			best = row
	return best


## "17" is a street in Neza, but nobody would understand it without the word.
func street_name(index: int) -> String:
	var street := CityMap.short_name(graph.name_of(index))
	return "Calle " + street if street.left(1).is_valid_int() else street


## A place at the right distance, on the same side of town.
func _choose_goal(person: Ride) -> bool:
	var from := Vector2(person.stop.x, person.stop.z)
	var home := _part_at(from)
	var reach := trip_range()
	if randf() < float(rules.to_tianguis) and _choose_tianguis(person, from, reach, home):
		return true
	var roll := randf()
	var layer := graph.stops
	var landmark := false
	if roll < float(rules.to_landmark) + float(rules.to_business):
		layer = graph.places
		landmark = roll < float(rules.to_landmark)
	for attempt in 220:
		var row := (randi() % (layer.size() / 5)) * 5
		var at := Vector2(layer[row], layer[row + 1])
		var away := at.distance_to(from)
		if away < reach.x or away > reach.y:
			continue
		if layer == graph.places and landmark != (layer[row + 4] < 0.0) and attempt < 180:
			continue
		if _part_at(at) != home:
			continue
		person.goal = Vector3(at.x, StreetKit.CURB, at.y)
		person.goal_turn = layer[row + 2]
		var street := street_name(int(layer[row + 3]))
		var what := int(layer[row + 4])
		if layer == graph.stops:
			person.place = street
			if what >= 0:
				person.place = "%s y %s" % [street, street_name(what)]
		elif what >= 0:
			person.place = "%s, %s" % [graph.signs[what], street]
		else:
			person.place_key = "MODEL_" + str(_city.places()[-1 - what].id).to_upper()
		return true
	return false


## To one of the markets of today: a corner next to it.
func _choose_tianguis(person: Ride, from: Vector2, reach: Vector2, home: int) -> bool:
	if tianguis == null:
		return false
	for market in tianguis.today():
		var away := market.at.distance_to(from)
		if away < reach.x or away > reach.y or _part_at(market.at) != home:
			continue
		var rows := graph.stops_near(market.at, 90.0)
		if rows.is_empty():
			continue
		var row: int = rows[randi() % rows.size()]
		person.goal = Vector3(graph.stops[row], StreetKit.CURB, graph.stops[row + 1])
		person.goal_turn = graph.stops[row + 2]
		person.place = "Tianguis " + market.name
		return true
	return false


## Straight distances of the next trips. They grow with the streak. Nobody crosses the whole
## city in a bicitaxi.
func trip_range() -> Vector2:
	var grown := clampf(streak * float(rules.trip_growth), 0.0, 1.0)
	return _vehicle.spec.reach * Vector2(lerpf(rules.trip_first[0], rules.trip_later[0], grown), lerpf(rules.trip_first[1], rules.trip_later[1], grown))


func _part_at(at: Vector2) -> int:
	var spot := graph.nearest(at)
	return graph.part[graph.from[spot.edge]] if spot.edge >= 0 else -1


func _accept(person: Ride) -> void:
	if person == null or person.trip == null:
		return
	var spot := graph.nearest(Vector2(person.stop.x, person.stop.z))
	if spot.edge < 0:
		return
	person.meters = graph.remaining(person.trip, spot)
	if person.meters > trip_range().y * 2.6 or person.meters < 150.0:
		return
	var share := _vehicle.spec.pay * (respeto.pay_factor(respeto.at(person.stop)) if respeto != null else 1.0)
	var raining := rain != null and rain.fall > 0.5
	if raining:
		share *= float(rules.rain_pay)
	person.price = roundi((float(rules.price_base) + float(rules.price_per_km) * person.meters / 1000.0) * share)
	var pace := float(rules.pace) * _vehicle.spec.pace * minf(1.0 + streak * float(rules.pace_per_streak), rules.pace_most)
	if raining:
		pace *= float(rules.rain_pace)
	person.time = float(rules.time_base) + person.meters / pace
	person.figure = _make_figure(person.kind)
	person.figure.position = person.stop
	person.figure.rotation.y = person.turn
	add_child(person.figure)
	person.marker = _make_marker(UiStyle.TEAL, UiStyle.YELLOW)
	person.marker.position = _ring_of(person.stop, person.turn)
	var label := Label3D.new()
	label.font = UiStyle.FONT
	label.font_size = 96
	label.pixel_size = 0.0145
	label.outline_size = 28
	label.modulate = UiStyle.YELLOW
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = "$%d" % person.price
	label.position = Vector3(0, 3.7, 0)
	label.visibility_range_end = PRICE_VIEW
	person.marker.add_child(label)
	add_child(person.marker)
	waiting.append(person)
	person.figure.visible = ride == null
	person.marker.visible = ride == null


func _drop(person: Ride) -> void:
	if person.figure != null:
		person.figure.queue_free()
	if person.marker != null:
		person.marker.queue_free()


## The middle of the ring: on the street, next to the person.
static func _ring_of(at: Vector3, turn: float) -> Vector3:
	return Vector3(at.x - sin(turn) * 3.2, 0.0, at.z - cos(turn) * 3.2)


func _is_stopped_at(at: Vector3) -> bool:
	var away := _vehicle.global_position - at
	return Vector2(away.x, away.z).length() < float(rules.ring_radius) + 2.0 and _vehicle.linear_velocity.length() < float(rules.stop_speed)


# The ride -----------------------------------------------------------------------

func _board(person: Ride) -> void:
	ride = person
	waiting.erase(person)
	for other in waiting:
		_drop(other)
	waiting.clear()
	time_left = person.time
	meters_left = person.meters
	tip = 0
	_warned = false
	_remark_wait = REMARK_TIME
	person.marker.queue_free()
	person.marker = null
	_hops.append([person.figure, person.figure.position, null, 0.0])
	_goal_marker.position = _ring_of(person.goal, person.goal_turn)
	_goal_marker.show()
	_start_course()
	_hang_rider(person.kind)
	boarded.emit(person)
	var own := "LINE_HELLO_" + person.kind.to_upper()
	if rain != null and rain.fall > 0.4 and randf() < 0.55:
		_say("LINE_RAIN")
		return
	_say(own if randf() < 0.7 and not Speech.keys(own).is_empty() else "LINE_HELLO")


func _ride(delta: float) -> void:
	time_left -= delta
	_remark_wait -= delta
	if _is_stopped_at(ride.goal):
		_deliver()
	elif time_left <= 0.0:
		_give_up()
	elif time_left < float(rules.hurry_at) and not _warned:
		_warned = true
		_say("LINE_HURRY")


## Five times a second: where to go now, and was there a shortcut?
func _watch_route() -> void:
	var at := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var spot := graph.nearest(at)
	var through: Variant = null
	if shortcuts != null:
		through = shortcuts.guide(course().trip, graph.remaining(course().trip, spot) if spot.edge >= 0 else INF, at)
		if through != null and not _on_shortcut:
			knows_shortcut.emit()
		_on_shortcut = through != null
	if spot.edge < 0:
		_aim = through if through != null else _goal_marker.position
		return
	var left := graph.remaining(course().trip, spot)
	if left == INF:
		_aim = _goal_marker.position
		return
	meters_left = maxf(left, at.distance_to(Vector2(_goal_marker.position.x, _goal_marker.position.z)))
	if left < 45.0 or at.distance_to(course().trip.target) < 32.0:
		_aim = _goal_marker.position
	else:
		var ahead := graph.ahead_on_route(course().trip, spot, 38.0)
		_aim = through if through != null else Vector3(ahead.x, 0, ahead.y)
	# The rules of the road said it was farther than what was driven: a shortcut.
	if left < _best_left:
		var saved := _best_left - left - _since_best * 1.4 - 15.0
		if _best_left != INF and saved > float(rules.style.shortcut_from):
			_trick("STYLE_SHORTCUT", float(rules.style.shortcut) + saved * float(rules.style.shortcut_per_meter))
			_remark("LINE_SHORTCUT")
		_best_left = left
		_since_best = 0.0


func _deliver() -> void:
	style.bank()
	var done := ride
	var spare := clampf(time_left / done.time, 0.0, 1.0)
	streak += 1
	var pay := {"price": done.price, "speed": roundi(done.price * spare * float(rules.fast_bonus) * 2.0), "style": tip}
	pay.wish = roundi(done.price * float(rules.wish_pay)) if done.wish != "" and done.wish_done >= done.wish_count else 0
	var sum: int = pay.price + pay.speed + pay.style + pay.wish
	var share := minf((streak - 1) * float(rules.streak_bonus), rules.streak_bonus_most)
	pay.streak = roundi(sum * share)
	pay.total = sum + pay.streak
	_earn_respeto(done, spare, pay.wish > 0)
	SaveGame.money += pay.total
	SaveGame.trips += 1
	SaveGame.best_trip = maxi(SaveGame.best_trip, pay.total)
	SaveGame.best_streak = maxi(SaveGame.best_streak, streak)
	SaveGame.save_file()
	var own := "LINE_BYE_" + done.kind.to_upper()
	if randf() < 0.5 and not Speech.keys(own).is_empty():
		_say(own)
	else:
		_say("LINE_FAST" if spare > 0.35 else "LINE_BYE")
	_end_ride(done.goal, done.goal_turn)
	delivered.emit(done, pay)


func _earn_respeto(done: Ride, spare: float, wished: bool) -> void:
	if respeto == null:
		return
	respeto.gain(respeto.at(done.stop), respeto.rules.fare_from)
	respeto.calm(respeto.at(done.stop))
	if respeto.at(done.goal) != respeto.at(done.stop):
		respeto.calm(respeto.at(done.goal))
	respeto.gain(respeto.at(done.goal), float(respeto.rules.fare_to) + (float(respeto.rules.wish) if wished else 0.0)
			+ (float(respeto.rules.fast) if spare > 0.35 else 0.0))


func _give_up() -> void:
	if respeto != null:
		respeto.gain(respeto.at(ride.stop), respeto.rules.late)
	style.clear()
	var angry := ride
	streak = 0
	_say("LINE_LATE")
	var side := _vehicle.global_basis.x * 3.4
	_end_ride(_vehicle.global_position + Vector3(side.x, 0, side.z), _vehicle.global_rotation.y)
	gave_up.emit(angry)


func _end_ride(to: Vector3, turn: float) -> void:
	var figure := _make_figure(ride.kind)
	figure.rotation.y = turn
	figure.scale = Vector3.ONE * 0.3
	add_child(figure)
	_hops.append([figure, null, to, 0.0])
	ride = null
	_drop_rider()
	_arrow_rest = _time + 2.4
	_goal_marker.hide()
	for person in waiting:
		person.figure.show()
		person.marker.show()


# Style and remarks --------------------------------------------------------------

## Everything crazy goes through here: the combo, El Sonido and the dare of the passenger.
func _trick(kind: String, points: float, grows := true) -> void:
	points *= _vehicle.spec.style
	style.add(kind, points, grows)
	sonido.fill(points * (respeto.charge_share() if respeto != null else 1.0))
	if ride != null and ride.wish == kind and ride.wish_done < ride.wish_count:
		ride.wish_done += 1
		wish_changed.emit()
		if ride.wish_done >= ride.wish_count:
			time_left += float(rules.wish_time)
			time_won.emit(float(rules.wish_time))
			_say("LINE_WISH_DONE")


func _on_banked(points: int, tricks: int) -> void:
	SaveGame.best_combo = maxi(SaveGame.best_combo, points)
	# The colonia talks about a good combo.
	if respeto != null and points >= 20:
		respeto.gain(respeto.here, minf(points * float(respeto.rules.combo_share), respeto.rules.combo_most))
	if ride == null:
		# People on the street throw coins.
		SaveGame.money += roundi(points * float(rules.free_share))
		return
	tip += points
	if tricks > 1:
		var more := minf(tricks * float(rules.seconds_per_trick), rules.seconds_most)
		time_left += more
		time_won.emit(more)


## Tricks that take time: drifts, flights, top speed.
func _stunts(delta: float) -> void:
	_wall_hit -= delta
	_smash_wait -= delta
	var sliding := _vehicle.is_drifting and _vehicle.grounded_wheels >= 2
	if sliding:
		var before := _drift_time
		_drift_time += delta
		var every := float(rules.style.drift_every)
		if floorf(_drift_time / every) > floorf(before / every):
			_trick("STYLE_DRIFT", rules.style.drift, before < every)
			if _drift_time > every * 2.0:
				_remark("LINE_DRIFT")
	else:
		_drift_time = 0.0
	var fast := _vehicle.linear_velocity.length()
	if fast > 27.8 and not _was_fast:
		_was_fast = true
		_trick("STYLE_FAST", rules.style.smash)
	elif fast < 21.0:
		_was_fast = false
	# High in the air: enjoy it.
	var flying := _vehicle.air_time > 0.28 and _vehicle.global_position.y > 1.7
	if flying and not _flight_shown:
		_flight_shown = true
		pops.slow_motion(0.55)
		_remark("LINE_FLY")
	elif _vehicle.air_time <= 0.0:
		_flight_shown = false
	style.tick(delta, sliding or _vehicle.air_time > 0.2)


func _on_near_miss(gap: float) -> void:
	# Closer is better.
	_trick("STYLE_NEAR", float(rules.style.near_miss) * (1.5 if gap < 0.5 else 1.0))
	_remark("LINE_NEAR")


func _on_landed(air: float) -> void:
	if air > float(rules.style.jump_air):
		_trick("STYLE_JUMP", float(rules.style.jump) + air * float(rules.style.jump_per_second))
		pops.pop(_vehicle.global_position + Vector3.UP * 2.4, "%.1f s" % air, UiStyle.TEAL.lightened(0.3), 1.2)


## Bumping a car is fun, not a crash. It still costs speed.
func _on_bumped(strength: float, at: Vector3) -> void:
	_bumped = Engine.get_physics_frames()
	if strength < 4.0:
		return
	pops.pop(at, tr("POP_HIT_%d" % (1 + randi() % 5)), UiStyle.PINK, clampf(strength / 12.0, 0.8, 1.6))
	_trick("STYLE_HIT", float(rules.style.hit) * (2.0 if sonido.active else 1.0))
	_remark("LINE_HIT")


func on_smashed(_kind: String, at: Vector3) -> void:
	_trick("STYLE_SMASH", rules.style.smash, _smash_wait <= 0.0)
	if _smash_wait <= 0.0:
		pops.pop(at + Vector3.UP, tr("POP_SMASH_%d" % (1 + randi() % 4)), UiStyle.YELLOW, 0.8)
	_smash_wait = 0.35


## A stall of the tianguis. It looks great and it makes a lot of noise, but people remember it.
func on_wrecked(at: Vector3) -> void:
	_trick("STYLE_SMASH", rules.style.smash, _smash_wait <= 0.0)
	if _smash_wait <= 0.0:
		pops.pop(at, tr("POP_STALL_%d" % (1 + randi() % 4)), UiStyle.PINK, 1.1)
	_smash_wait = 0.35
	if respeto != null:
		respeto.gain(respeto.here, respeto.rules.stall)
		if not on_mission:
			respeto.offend(respeto.here, respeto.rules.anger.stall)


## The barrier of a closed street. It works, but it is not the way to make friends.
func on_barrier(at: Vector3) -> void:
	_trick("STYLE_SMASH", rules.style.smash)
	pops.pop(at, tr("POP_BARRIER_%d" % (1 + randi() % 3)), UiStyle.PINK, 1.1)
	if respeto != null and not on_mission:
		respeto.gain(respeto.at(at), respeto.rules.barrier)
		respeto.offend(respeto.at(at), respeto.rules.anger.barrier)


## A wave to both sides. People on the sidewalk do not like that part.
func on_splashed(at: Vector3, first: bool) -> void:
	_trick("STYLE_SPLASH", rules.style.splash, first)
	if first:
		pops.pop(at + Vector3.UP * 1.8, tr("POP_SPLASH_%d" % (1 + randi() % 3)), Color("9fd8ff"), 1.2)
		_remark("LINE_SPLASH")
	if _soaked > 0.0:
		return
	for figure in _city.crowd.figures:
		if figure.used and figure.node.global_position.distance_to(at) < float(rain.rules.soak_reach):
			_soaked = rain.rules.soak_pause
			pops.pop(figure.node.global_position + Vector3.UP * 2.0, tr("POP_SOAK_%d" % (1 + randi() % 3)), UiStyle.PINK, 0.9)
			if respeto != null:
				respeto.gain(respeto.here, respeto.rules.soak)
			return


func on_flooded(name: String, _depth: float) -> void:
	if name != "" and ride != null:
		_say("LINE_FLOOD")


func _on_crash(impact: float) -> void:
	if Engine.get_physics_frames() - _bumped < 3 or sonido.active and impact < 14.0:
		return
	if impact > float(rules.style.crash) and _wall_hit <= 0.0:
		_wall_hit = 0.8
		pops.pop(_vehicle.global_position + Vector3.UP * 1.6 - _vehicle.global_basis.z * 2.0, tr("POP_CRASH"), UiStyle.CREAM, 1.4)
		if style.chain > 0:
			style.crash()
		else:
			_remark("LINE_CRASH")


# Dares --------------------------------------------------------------------------

func _choose_wish(person: Ride) -> void:
	if randf() > float(rules.wish_chance):
		return
	var wish: Dictionary = rules.wishes[randi() % rules.wishes.size()]
	if wish.trick == "STYLE_JUMP" and (ramps == null or not ramps.ramps.any(func(r: Ramps.Ramp) -> bool: return r.edge >= 0)):
		wish = rules.wishes[0]
	person.wish = wish.trick
	person.wish_count = int(wish.count)


## They ride "de mosca": standing in the open door, holding on with one hand.
func _hang_rider(kind: String) -> void:
	_drop_rider()
	_rider = _make_figure(kind)
	add_child(_rider)
	_rider.hide()


func _drop_rider() -> void:
	if _rider != null:
		_rider.queue_free()
		_rider = null


func _move_rider(delta: float) -> void:
	# The hop into the van comes first.
	_rider.visible = _hops.is_empty()
	var force := clampf(_vehicle.slip_speed * 0.09, -0.75, 0.75) - _vehicle.steer_angle * clampf(_vehicle.forward_speed / 25.0, 0.0, 1.0) * 0.35
	var flying := _vehicle.air_time > 0.15
	var wanted := -0.38 - force * 0.8 if not flying else -1.15
	var spec := _vehicle.spec
	var size := Vector3.ONE * spec.rider_size
	_lean_speed += ((wanted - _lean) * 70.0 - _lean_speed * 6.0) * minf(delta, 0.03)
	_lean = clampf(_lean + _lean_speed * minf(delta, 0.03), -1.35, 0.05)
	var pose := _vehicle.get_global_transform_interpolated()
	var shake := sin(_time * 23.0) * 0.02 * clampf(_vehicle.forward_speed / 15.0, 0.0, 1.0)
	_rider.global_transform = pose * Transform3D(Basis(Vector3.FORWARD, -_lean * spec.rider_leans + shake) * Basis(Vector3.UP, (-0.5 + sin(_time * 1.7) * 0.3) * spec.rider_leans), spec.rider_at + Vector3(0, shake, 0)).scaled_local(size)


## A passenger does not talk all the time.
func _remark(kind: String) -> void:
	if ride != null and _remark_wait <= 0.0 and randf() < 0.75:
		_say(kind)


func _say(kind: String) -> void:
	_remark_wait = REMARK_TIME
	var key := Speech.pick(kind)
	if key != "":
		said.emit(ride.kind, key, ride.place if ride.place_key == "" else ride.place_key)


# Drawing ------------------------------------------------------------------------

func _make_figure(kind: String) -> Node3D:
	var body := MeshInstance3D.new()
	var meshes := _city.crowd.meshes_of(_city.people_kinds().find(kind))
	body.mesh = meshes[0]
	body.material_override = Toon.world()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lines := MeshBuilder.outline_node(meshes[1])
	body.add_child(lines)
	return body


## A ring on the ground and a big pin that bounces above it.
func _make_marker(color: Color, second: Color) -> Node3D:
	var mesh := MeshBuilder.new()
	var radius := float(rules.ring_radius) - 1.6
	var parts := 20
	for i in parts:
		if i % 5 == 4:
			continue
		var a := Vector3(sin(TAU * i / parts), 0, cos(TAU * i / parts))
		var b := Vector3(sin(TAU * (i + 1) / parts), 0, cos(TAU * (i + 1) / parts))
		# A band that stands up, because the camera is low. It is visible from both sides.
		var low := Vector3(0, 0.12, 0)
		var high := Vector3(0, 0.75, 0)
		var paint := color if i % 2 == 0 else second
		mesh.quad(a * radius + low, b * radius + low, b * radius + high, a * radius + high, paint)
		mesh.quad(b * radius + low, a * radius + low, a * radius + high, b * radius + high, paint)
	var ring := MeshInstance3D.new()
	ring.mesh = mesh.build()
	ring.material_override = Toon.world()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.name = "Ring"
	var pin := MeshBuilder.new()
	pin.cylinder(Vector3(0, 0, 0), Vector3(0, 1.1, 0), 0.02, 4, second, 0.62, color, true)
	pin.cylinder(Vector3(0, 1.1, 0), Vector3(0, 1.75, 0), 0.62, 4, color, 0.3, second, true)
	var drop := pin.to_node(Toon.world())
	drop.scale = Vector3.ONE * 1.9
	drop.name = "Pin"
	drop.position.y = 5.2
	var holder := Node3D.new()
	holder.add_child(ring)
	holder.add_child(drop)
	return holder


## A fat hand-painted arrow at the top of the screen.
func _make_arrow() -> void:
	var mesh := MeshBuilder.new()
	var shape := PackedVector2Array([Vector2(-0.17, -0.55), Vector2(0.17, -0.55), Vector2(0.17, 0.08),
			Vector2(0.44, 0.08), Vector2(0.0, 0.62), Vector2(-0.44, 0.08), Vector2(-0.17, 0.08)])
	mesh.cutout(shape, 0.0, 0.16, UiStyle.YELLOW, UiStyle.PINK)
	_arrow = mesh.to_node(Toon.world())
	_arrow.top_level = true
	_arrow.hide()
	add_child(_arrow)


func _turn_arrow(delta: float) -> void:
	var to := _aim
	if course() == null and beacon != Vector3.INF:
		to = beacon
	elif course() == null:
		var closest := INF
		for person in waiting:
			var away := person.stop.distance_to(_vehicle.global_position)
			if away < closest:
				closest = away
				to = person.stop
		if closest == INF:
			_arrow.hide()
			return
	var view := _camera.global_transform
	# Close to the target the pin shows the way, and the arrow would only cover it.
	var there := _goal_marker.position if course() != null else to
	var near := Vector2(there.x - _vehicle.global_position.x, there.z - _vehicle.global_position.z)
	var ahead := near.normalized().dot(Vector2(-view.basis.z.x, -view.basis.z.z).normalized())
	_arrow.visible = not (near.length() < 42.0 and ahead > 0.6) and _time > _arrow_rest and not (course() == null and is_covered.call())
	var way := to - _vehicle.global_position
	var wanted := atan2(-way.x, -way.z) - view.basis.get_euler().y
	_arrow_turn = lerp_angle(_arrow_turn, wanted, 1.0 - exp(-9.0 * delta))
	# The same place on the screen, whatever the camera lens does.
	var high := tan(deg_to_rad(_camera.fov * 0.5)) * 1.5
	# Smaller and higher at speed, because it stands in front of the road.
	var fast := smoothstep(9.0, 22.0, _vehicle.linear_velocity.length())
	var size := high * lerpf(0.34, 0.22, fast) * (1.0 + 0.05 * sin(_time * 6.0)) * (1.0 if course() != null else 0.72)
	# The arrow is drawn standing up. Lay it back, so that it points into the picture.
	var pose := Basis(Vector3.RIGHT, deg_to_rad(46.0)) * Basis(Vector3.UP, _arrow_turn) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	_arrow.global_transform = view.orthonormalized() * Transform3D(pose * Basis.from_scale(Vector3.ONE * size), Vector3(0, high * lerpf(0.37, 0.45, fast), -1.5))


func _animate(delta: float) -> void:
	for person in waiting:
		# Waving at every combi that passes.
		var beat := absf(sin(_time * 5.0 + person.stop.x))
		person.figure.position.y = person.stop.y + beat * 0.16
		person.figure.scale = Vector3(1.0 - beat * 0.05, 1.0 + beat * 0.08, 1.0 - beat * 0.05)
		person.figure.rotation.z = sin(_time * 5.0 + person.stop.x) * 0.08
		_bounce(person.marker)
	if course() != null:
		_bounce(_goal_marker)
	for hop: Array in _hops.duplicate():
		hop[3] += delta
		var t := clampf(hop[3] / HOP_TIME, 0.0, 1.0)
		var figure := hop[0] as Node3D
		var car := _vehicle.global_position + Vector3.UP * 0.9
		var from: Vector3 = car if hop[1] == null else hop[1]
		var to: Vector3 = car if hop[2] == null else hop[2]
		figure.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 1.5
		if hop[2] == null:
			figure.scale = Vector3.ONE * lerpf(1.0, 0.3, t)
			if t >= 1.0:
				figure.queue_free()
				_hops.erase(hop)
		else:
			figure.scale = Vector3.ONE * lerpf(0.3, 1.0, t)
			if t >= 1.0:
				# They wave goodbye for a moment.
				figure.position.y = to.y + absf(sin(_time * 7.0)) * 0.2
			if hop[3] > 4.0:
				figure.queue_free()
				_hops.erase(hop)


func _bounce(marker: Node3D) -> void:
	(marker.get_node("Ring") as Node3D).rotation.y = _time * 0.7
	var pin := marker.get_node("Pin") as Node3D
	pin.position.y = 5.0 + absf(sin(_time * 3.2)) * 0.8
	pin.rotation.y = _time * 1.8
