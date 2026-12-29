class_name StoryGame
extends Node3D
## The story: people of the barrio who need something, and the missions they give. Every mission is
## a list of steps in data/story, one file for each act, and every line that somebody says is in
## the text file.
##
## Kinds of steps:
##   go      drive to one place before the clock runs out
##   gather  stop at several places, in any order
##   race    pick up more people than the rival
##   catch   stay close to a vehicle that drives away
##   tricks  do some tricks, wherever
##   paint   stop next to gray signs until they have color, faster than the truck that paints them gray
##   announce  drive slowly through streets that have not heard the loudspeaker yet
##   shove   push parked trucks until they leave
##   dance   the big baile, see Baile
## A step can also have a "racer" who wants to be the first one there, a "hunter" who tows the
## player away when it stays close for too long, and a "caravan" of friends who join on the way.

signal started(mission: Dictionary)
signal step_changed
## Time for the card with the result.
signal ended(mission: Dictionary, won: bool, pay: Dictionary)
## The person of the next mission does not need the player yet.
signal refused(mission: Dictionary)
## Something happened to the load, or somebody got in.
signal news(text: String, good: bool)
## The dance begins or ends: the player does not drive.
signal dance_changed

enum State { FREE, INTRO, STEP, OUTRO }

const ACTS := ["res://data/story/act1.json", "res://data/story/act2.json", "res://data/story/act3.json"]
const VOICE_PATH := "res://assets/audio/voices/%s_%s.ogg"
const RANK := 5
## Who drives away does not want to hear the rest.
const SKIP_TALK := 30.0
const GIVER_VIEW := 260.0
const RIVAL_REACH := 13.0
const RACER_REACH := 24.0
## The tow truck looks for its way through this many meters, and starts again behind the player
## when it is farther away than the second number.
const HUNT_WAY := 500.0
const HUNT_LOST := 170.0
const HUNT_BEHIND := 60.0
## Nobody gets towed in the first seconds.
const HUNT_GRACE := 11.0
const CARAVAN_BEHIND := 34.0
const CARAVAN_LOST := 150.0
## Colonias this close to the baile can send a flag.
const FLAG_REACH := 1100.0

## A place of the story, on a real corner.
class Place:
	var id := ""
	var at := Vector3.ZERO
	var turn := 0.0
	var trip: RoadGraph.Trip
	## The people who wait there, and the ring in front of them.
	var people: Array[Node3D] = []
	var marker: Node3D
	## A sign to paint.
	var board: Node3D
	## The colonia of a flag.
	var name := ""

## What a step needs, measured before it starts.
class Plan:
	var places: Array[Place] = []
	var meters := 0.0

var data := {}
var state := State.FREE
var mission := {}
var step := {}
var step_number := 0
var clock := 0.0
## Of the cake or of the party, from 0 to 1. Or how close the chase is to its end.
var meter := -1.0
var count := 0
var rival_count := 0
## How close the tow truck is to taking the vehicle, from 0 to 1.
var heat := 0.0
## Meters that the racer still has to go.
var rival_left := 0.0
var replay := false
## Only to try a mission that is not open yet: nothing is saved.
var trying := false
var baile := Baile.new()
## Neighbors who heard the loudspeaker, and whether it goes too fast for them now.
var too_fast := false
## Why the last mission failed: a text key.
var reason := ""
## The mission that waits for the player, or an empty one.
var next := {}
var giver: Place
var load := StoryLoad.new()
## Gets the id of a vehicle.
var change_vehicle := Callable()
## Gets the streets that nobody else may use, or none.
var close_streets := Callable()

var _fares: FareGame
var _traffic: Traffic
var _vehicle: ArcadeVehicle
var _respeto: Respeto
var _hud: FareHud
var _graph: RoadGraph
var _voice := AudioStreamPlayer.new()
var _shout := AudioStreamPlayer3D.new()
var _shout_wait := 0.0
## Lines that wait: [who, key].
var _queue: Array = []
var _plans: Array[Plan] = []
var _task := -1
var _places := {}
var _left: Array[Place] = []
var _target: Place
var _guest: Traffic.Car
var _guest_goal: Place
var _guest_stop := 0.0
var _hunters: Array[Traffic.Car] = []
var _hunt_look := 0.0
var _hunt_time := 0.0
## Signs that have color now, and the seconds of work on the next one.
var _painted: Array[Place] = []
var _work := 0.0
var _began_at := Vector3.ZERO
var _look := 0.0
var _met := false
var _pay := {}
var _won := false
var _last_climb := 0.0
var _time := 0.0
var _harm_wait := 0.0
## How the mission went: the state of the load at the end.
var _care := 1.0
var _city: CityMap
## The caravan: [car or null, model, name, did the player pick them up?].
var _friends: Array = []
var _friend_look := 0.0
## Trucks to push: [car, where it stood].
var _trucks: Array = []
## Streets around the loudspeaker, and the pieces of them that heard it.
var _streets := PackedInt32Array()
var _heard := {}
var _next_shout := 0
var _speak_wait := 0.0


func setup(fares: FareGame, traffic: Traffic, vehicle: ArcadeVehicle, respeto: Respeto, hud: FareHud, city: CityMap) -> void:
	_city = city
	_fares = fares
	_traffic = traffic
	_vehicle = vehicle
	_respeto = respeto
	_hud = hud
	_graph = fares.graph
	data = load_data()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_voice.volume_db = -2.0
	add_child(_voice)
	_shout.unit_size = 14.0
	_shout.max_distance = 160.0
	_shout.volume_db = 2.0
	add_child(_shout)
	add_child(load)
	load.setup(vehicle, fares)
	add_child(baile)
	baile.setup(city, _graph, vehicle)
	baile.danced.connect(_on_danced)
	vehicle.crashed.connect(func(impact: float) -> void: _harm((impact - 2.0) * float(data.rules.harm_crash)))
	vehicle.landed.connect(func(air: float) -> void: _harm(air * float(data.rules.harm_landing)))
	fares.style.scored.connect(_on_trick)
	_choose_next()


static func load_data() -> Dictionary:
	var out := {"acts": [], "missions": [], "people": {}, "seats": {}, "places": {}, "rules": {}}
	for path: String in ACTS:
		var act: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for part: String in ["people", "seats", "places", "rules"]:
			(out[part] as Dictionary).merge(act.get(part, {}))
		for item: Dictionary in act.missions:
			item.act = out.acts.size()
		out.missions.append_array(act.missions)
		out.acts.append({"title": act.title, "about": act.about, "missions": act.missions})
	return out


func _exit_tree() -> void:
	_wait_for_plan()


func _wait_for_plan() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func is_active() -> bool:
	return state != State.FREE


func find(id: String) -> Dictionary:
	for item: Dictionary in data.missions:
		if item.id == id:
			return item
	return {}


func act_of(item: Dictionary) -> Dictionary:
	return data.acts[item.get("act", 0)]


## The bar below the goal: [from 0 to 1, text key, going well], or nothing.
func gauge() -> Array:
	if state != State.STEP:
		return []
	if heat > 0.02:
		return [heat, "STORY_METER_TOW", heat < 0.4]
	if meter < 0.0:
		return []
	if step.has("fragile"):
		return [meter, "STORY_METER_CAKE" + _cargo(), meter > 0.35]
	if step.kind == "announce":
		return [float(count) / float(step.need), "STORY_METER_FAST" if too_fast else "STORY_METER_HEARD", not too_fast]
	if step.has("mood") or step.kind == "dance":
		return [meter, "STORY_METER_MOOD", meter > 0.35]
	return [meter, "STORY_METER_PAINT" if step.kind == "paint" else "STORY_METER_CHASE", true]


## Which words the things on board need: a pot of pozole is not a cake.
func _cargo() -> String:
	return "_" + (step.cargo as String).to_upper() if step.has("cargo") else ""


## The corner where a place of the story is.
func place(id: String) -> Place:
	return _place_at(id, Vector2(data.places[id][0], data.places[id][1]))


func _place_at(id: String, spot: Vector2) -> Place:
	if not _places.has(id):
		var best := -1
		for row in _graph.stops_near(spot, 260.0):
			if best < 0 or spot.distance_to(Vector2(_graph.stops[row], _graph.stops[row + 1])) < spot.distance_to(Vector2(_graph.stops[best], _graph.stops[best + 1])):
				best = row
		var out := Place.new()
		out.id = id
		out.at = Vector3(_graph.stops[best], StreetKit.CURB, _graph.stops[best + 1])
		out.turn = _graph.stops[best + 2]
		_places[id] = out
	return _places[id]


## The colonias near the baile where the player has the most respeto. On the first day of a new
## player these are just the closest ones.
func best_colonias(many: int) -> Array:
	var all := _respeto.colonias
	var found := []
	for i in all.all.size():
		var away := all.all[i].middle.distance_to(Baile.BLOCK)
		if away < FLAG_REACH and not _graph.stops_near(all.all[i].middle, 240.0).is_empty():
			found.append([_respeto.points(i) - away * 0.01, all.all[i]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return found.slice(0, many).map(func(item: Array) -> Colonias.Colonia: return item[1])


func _places_of(item: Dictionary) -> Array[Place]:
	var out: Array[Place] = []
	for name: String in item.get("places", []):
		out.append(place(name))
	if item.has("respected"):
		for colonia: Colonias.Colonia in best_colonias(int(item.respected)):
			var goal := _place_at("flag_" + colonia.id, colonia.middle)
			goal.name = colonia.name
			out.append(goal)
	return out


## The block of the baile belongs to the story in some missions.
func prepare_street(item: Dictionary) -> void:
	if close_streets.is_valid():
		close_streets.call([Baile.edge_of(_graph)] if item.has("stage") else [])
	# Nobody drives through the stage, so the ways to all the places can be other ones now.
	var stage := _graph.nearest(Vector2(baile.position.x, baile.position.z))
	_graph.wall_edge = stage.edge if int(item.get("stage", 0)) > 0 else -1
	_graph.wall_along = stage.along
	for id: String in _places:
		(_places[id] as Place).trip = null


## On the street in front of a place, in the direction of its lane.
func pose_at(where: Place) -> Transform3D:
	var ring := FareGame._ring_of(where.at, where.turn)
	var spot := _graph.nearest(Vector2(ring.x, ring.z))
	var way := spot.edge * 2
	var right := Vector2(where.at.x - spot.point.x, where.at.z - spot.point.y)
	# The curb is on the right side of the driver.
	if _graph.lanes(way) == 0 or (_graph.lanes(way ^ 1) > 0 and spot.direction.cross(right) < 0.0):
		way ^= 1
	var ahead := spot.direction if way % 2 == 0 else -spot.direction
	var back := ahead * -9.0
	return Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.y)), Vector3(spot.point.x + back.x, 0.4, spot.point.y + back.y))


# The next mission ---------------------------------------------------------------

func _choose_next() -> void:
	_drop_people(giver)
	giver = null
	next = {}
	for item: Dictionary in data.missions:
		if not item.id in SaveGame.story:
			next = item
			break
	_met = false
	_fares.beacon = Vector3.INF
	if next.is_empty():
		return
	giver = place(next.at)
	_add_people(giver, [data.people[next.giver].figure], UiStyle.PINK, UiStyle.CREAM)
	# On the very first day the arrow shows where the story starts.
	if SaveGame.story.is_empty() and SaveGame.trips == 0:
		_fares.beacon = giver.at


## What is missing for a mission: [stars, pesos].
func missing(item: Dictionary) -> Array:
	return [maxi(int(item.get("stars", 0)) - _respeto.stars(), 0), maxi(int(item.get("cost", 0)) - SaveGame.money, 0)]


func is_open(item: Dictionary) -> bool:
	return item.id in SaveGame.story or (item.id == next.get("id", "") and missing(item) == [0, 0])


# From start to end --------------------------------------------------------------

func begin(id: String, only_try := false) -> void:
	abandon()
	trying = only_try
	mission = find(id)
	replay = id in SaveGame.story
	change_vehicle.call(mission.vehicle)
	_fares.start_mission()
	prepare_street(mission)
	baile.invite(best_colonias(8))
	baile.show_level(int(mission.get("stage", 0)))
	baile.night(1.0 if mission.get("night", false) else 0.0)
	if giver != null:
		_show_people(giver, false)
	state = State.INTRO
	step = {}
	step_number = -1
	clock = 0.0
	meter = -1.0
	reason = ""
	_care = 1.0
	_pay = {}
	_queue = (mission.intro as Array).duplicate()
	_began_at = _vehicle.global_position
	# Measuring the streets takes a moment, and meanwhile people talk.
	_plans = []
	for item: Dictionary in mission.steps:
		var plan := Plan.new()
		plan.places = _places_of(item)
		if item.has("leave_to"):
			plan.places.append(place(item.leave_to))
		_plans.append(plan)
	var from := place(mission.at)
	_task = WorkerThreadPool.add_task(_measure.bind(from), false, "Story routes")
	started.emit(mission)
	step_changed.emit()


## Runs in a thread, and only reads the streets.
func _measure(from: Place) -> void:
	var last := from
	for plan in _plans:
		for goal in plan.places:
			if goal.trip == null:
				goal.trip = _graph.trip_to(Vector2(goal.at.x, goal.at.z))
			plan.meters += _graph.remaining(goal.trip, _graph.nearest(Vector2(last.at.x, last.at.z)))
			last = goal


func _next_step() -> void:
	_clear_step()
	step_number += 1
	if step_number >= mission.steps.size():
		_finish(true)
		return
	step = mission.steps[step_number]
	state = State.STEP
	var plan := _plans[step_number]
	count = 0
	rival_count = 0
	heat = 0.0
	if step.has("seconds"):
		clock = step.seconds
	elif not plan.places.is_empty():
		var meters := plan.meters
		if step_number > 0 and step.kind == "go":
			# After a hunt, or stops in any order, the way can be a lot longer than planned.
			meters = maxf(meters, _graph.remaining(plan.places[0].trip, _graph.nearest(Vector2(_vehicle.global_position.x, _vehicle.global_position.z))))
		clock = float(data.rules.time_base) * plan.places.size() + meters / (float(_fares.rules.pace) * _vehicle.spec.pace) * float(step.get("slack", 1.0))
	else:
		clock = 0.0
	_queue.append_array(step.get("lines", []))
	if step.has("load"):
		load.put(step.load)
	for rider: String in step.get("riders", []):
		load.seat(rider, data.seats[_vehicle.spec.id])
	if not step.get("same", false):
		meter = 1.0 if step.has("fragile") else float(data.rules.mood_start) if step.has("mood") else -1.0
	match step.kind:
		"go":
			_target = plan.places[0]
			_add_people(_target, step.get("people", []))
			_fares.send_to(_target.at, _target.turn, _target.trip)
			if step.has("racer"):
				_invite_racer()
		"paint":
			for goal in plan.places:
				_set_board(goal, false)
				_add_people(goal, [], UiStyle.TEAL, UiStyle.YELLOW)
				_left.append(goal)
			_work = 0.0
			_aim_at_closest()
			_invite_painter(plan)
		"gather", "race":
			for i in plan.places.size():
				_add_people(plan.places[i], [step.people[i % step.people.size()]], UiStyle.TEAL, UiStyle.YELLOW)
				_left.append(plan.places[i])
			_aim_at_closest()
			if step.kind == "race":
				_invite_rival()
			if step.has("caravan"):
				for i in plan.places.size():
					var info: Dictionary = step.caravan[i % step.caravan.size()]
					_friends.append([null, info.model, info.who, false])
		"catch":
			meter = 0.0
			_invite_runner(plan)
		"announce":
			meter = 0.0
			_find_streets()
		"shove":
			_park_trucks(plan.places[-1])
		"dance":
			_start_dance()
	if step.has("hunter"):
		_hunt_look = 0.0
		_hunt_time = 0.0
		for i in int(step.hunter.get("many", 1)):
			_send_hunter(i)
	step_changed.emit()


func _clear_step() -> void:
	for goal in _left:
		_drop_people(goal)
	_left.clear()
	if _target != null:
		_drop_people(_target)
		_target = null
	_fares.clear_errand()
	if _guest != null:
		_drop_sign(_guest)
		_traffic.release_guest(_guest)
		_guest = null
		_guest_goal = null
	for car in _hunters:
		_drop_sign(car)
		_traffic.release_guest(car)
	_hunters.clear()
	heat = 0.0
	_painted.clear()
	for truck: Array in _trucks:
		_drop_sign(truck[0])
		_traffic.release_guest(truck[0])
	_trucks.clear()
	too_fast = false
	if not step.get("keep", false):
		load.take_off()
		_send_friends_home()


func _finish(won: bool, why := "") -> void:
	if state != State.STEP:
		return
	_won = won
	reason = why
	state = State.OUTRO
	_queue = (mission.outro if won else [mission.lose] as Array).duplicate()
	if won:
		_reward()
		if mission.has("builds"):
			baile.show_level(int(mission.builds))
	else:
		_clear_step()
	step_changed.emit()


func _reward() -> void:
	if trying:
		_pay = {"money": 0, "respeto": 0, "gift": "", "cost": 0, "care": _care, "cargo": _cargo()}
		return
	var share := float(data.rules.replay_share) if replay else 1.0
	_pay = {"money": roundi(float(mission.pay) * share * lerpf(0.5, 1.0, _care)), "respeto": 0, "gift": "", "cost": 0, "care": _care, "cargo": _cargo()}
	if not replay:
		_pay.cost = int(mission.get("cost", 0))
		SaveGame.story.append(mission.id)
		_pay.respeto = int(mission.respeto)
		var there := {}
		there[_respeto.at(place(mission.at).at)] = true
		there[_respeto.at(_vehicle.global_position)] = true
		for colonia: int in there:
			_respeto.gain(colonia, mission.respeto)
		var gift: String = mission.get("gift", "")
		if gift != "" and not gift in SaveGame.garage:
			_pay.gift = gift
			SaveGame.garage.append(gift)
	SaveGame.money = maxi(SaveGame.money + _pay.money - _pay.cost, 0)
	SaveGame.save_file()


## After the card: back to the usual life.
func close() -> void:
	abandon()


## Stop whatever runs. Nothing is won and nothing is lost.
func abandon() -> void:
	if state == State.FREE:
		return
	_wait_for_plan()
	_queue.clear()
	_voice.stop()
	_shout.stop()
	if _is_talking():
		_hud.be_quiet()
	step = {}
	_clear_step()
	load.take_off()
	for plan in _plans:
		for goal in plan.places:
			_set_board(goal, false, true)
	state = State.FREE
	mission = {}
	meter = -1.0
	trying = false
	var up := baile.is_on_stage()
	baile.close()
	prepare_street({})
	if up:
		_leave_stage()
	_fares.end_mission()
	_choose_next()
	step_changed.emit()


# Every frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_wave(giver)
	for goal in _left:
		_wave(goal)
	_wave(_target)
	if not _trucks.is_empty() and _fares.errand != null:
		var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
		_fares.move_errand(_closest_truck().node.get_global_transform_interpolated().origin, _graph.nearest(here).edge == Baile.edge_of(_graph))
	if _guest != null and _fares.errand != null and step.get("kind", "") == "catch":
		_fares.move_errand(_guest.node.get_global_transform_interpolated().origin)
	if _queue.is_empty() or _hud == null or _is_talking():
		return
	var line: Array = _queue.pop_front()
	_speak(line[0], line[1])


## The text stays as long as the voice, so the text is enough to know.
func _is_talking() -> bool:
	return _hud.talking() and _hud.talk_rank() >= RANK


func _has_left() -> bool:
	return _vehicle.global_position.distance_to(_began_at) > SKIP_TALK


func _speak(who: String, key: String) -> void:
	var person: Dictionary = data.people[who]
	_hud.say("STORY_WHO_" + who.to_upper(), key, "", RANK)
	var path := VOICE_PATH % [key.to_lower(), person.voice[0]]
	if ResourceLoader.exists(path):
		_voice.stream = ResourceLoader.load(path)
		_voice.pitch_scale = person.voice[1]
		_voice.play()
		_hud.talk_for(_voice.stream.get_length() / _voice.pitch_scale + 0.5)


func _physics_process(delta: float) -> void:
	if _fares == null:
		return
	match state:
		State.FREE:
			_meet_giver()
		State.INTRO:
			if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
				_wait_for_plan()
			if _has_left():
				_queue.clear()
			if _queue.is_empty() and _task < 0 and (not _is_talking() or _has_left()):
				_next_step()
		State.STEP:
			_run_step(delta)
		State.OUTRO:
			if _queue.is_empty() and not _is_talking():
				# Only once.
				if not mission.is_empty() and not mission.has("shown"):
					mission = mission.duplicate()
					mission.shown = true
					ended.emit(mission, _won, _pay)


func _meet_giver() -> void:
	if giver == null or _fares.ride != null:
		return
	var close_by := giver.at.distance_to(_vehicle.global_position)
	_show_people(giver, close_by < GIVER_VIEW)
	if close_by > 25.0:
		_met = false
	elif not _met and _fares._is_stopped_at(giver.at):
		_met = true
		if missing(next) == [0, 0]:
			begin(next.id)
		else:
			refused.emit(next)


func _run_step(delta: float) -> void:
	if clock > 0.0:
		clock = maxf(clock - delta, 0.0)
		if clock <= 0.0:
			_finish(false, "STORY_FAIL_LATE")
			return
	if step.has("fragile"):
		_watch_load(delta)
	elif step.has("mood"):
		meter -= float(step.mood) * delta
		if _fares.sonido.active:
			meter += float(data.rules.mood_sonido) * delta
		_fares.sonido.fill(float(data.rules.mood_charge) * delta)
		meter = clampf(meter, 0.0, 1.0)
		if meter <= 0.0:
			_finish(false, "STORY_FAIL_QUIET")
	if state == State.STEP and not _hunters.is_empty():
		_run_hunt(delta)
	if not _friends.is_empty():
		_run_caravan(delta)
	if state != State.STEP:
		return
	match step.kind:
		"announce":
			_run_announce(delta)
		"shove":
			_run_shove()
		"go":
			if _fares._is_stopped_at(_target.at):
				if step.has("fragile"):
					_care = meter
				_next_step()
			elif step.has("racer"):
				_run_racer(delta)
		"paint":
			_run_paint(delta)
		"gather", "race":
			_look -= delta
			if _look <= 0.0:
				_look = 0.4
				_aim_at_closest()
			for goal in _left:
				if _fares._is_stopped_at(goal.at):
					_pick_up(goal)
					break
			if state == State.STEP and step.kind == "race":
				_run_rival(delta)
		"catch":
			_run_chase(delta)


func _pick_up(goal: Place) -> void:
	count += 1
	var plan := _plans[step_number]
	if step.has("stack"):
		var thing: Dictionary = (step.stack[(count - 1) % step.stack.size()] as Dictionary).duplicate()
		if goal.name != "":
			thing.text = goal.name
		load.put(thing)
	elif step.has("caravan"):
		_friends[plan.places.find(goal)][3] = true
		_friend_look = 0.0
	else:
		load.seat(step.people[plan.places.find(goal) % step.people.size()], data.seats[_vehicle.spec.id])
	news.emit(tr("STORY_NEWS_ITEM" if step.has("stack") else "STORY_NEWS_CARAVAN" if step.has("caravan") else "STORY_NEWS_IN") % [count, int(step.get("need", plan.places.size()))], true)
	_left.erase(goal)
	_drop_people(goal)
	if count >= int(step.get("need", plan.places.size())):
		_next_step()
	else:
		_aim_at_closest()


## Several places wait: the arrow shows the one with the shortest way.
func _aim_at_closest() -> void:
	var best := _closest_to(Vector2(_vehicle.global_position.x, _vehicle.global_position.z))
	if best == null or (_target == best and _fares.errand != null):
		return
	# Changing all the time would be confusing.
	if _target != null and _target in _left and _way_to(_target, _vehicle.global_position) < _way_to(best, _vehicle.global_position) + 60.0:
		return
	if _target != null and _target in _left:
		_target.marker.show()
	_target = best
	best.marker.hide()
	_fares.send_to(best.at, best.turn, best.trip)


func _way_to(goal: Place, from: Vector3) -> float:
	return _graph.remaining(goal.trip, _graph.nearest(Vector2(from.x, from.z)))


func _closest_to(at: Vector2) -> Place:
	var best: Place = null
	var least := INF
	var spot := _graph.nearest(at)
	for goal in _left:
		var way := _graph.remaining(goal.trip, spot) if spot.edge >= 0 else INF
		if best == null or way < least:
			least = way
			best = goal
	return best


# The rival and the runner -------------------------------------------------------

func _invite_rival() -> void:
	var from := place(step.rival.at)
	var spot := _graph.nearest(Vector2(from.at.x, from.at.z))
	_guest_goal = _closest_to(spot.point)
	_guest = _traffic.add_guest(step.rival.model, spot, _guest_goal.trip, step.rival.speed, true)
	_add_sign(_guest, tr("STORY_SIGN_RIVAL"), Color("b18cff"))
	_guest_stop = 0.0


## The rival plays by the same rule: stop next to the person.
func _run_rival(delta: float) -> void:
	if _guest_goal == null or not _guest_goal in _left:
		_guest_goal = _closest_to(_guest.at)
		_guest_stop = 0.0
		if _guest_goal == null:
			return
		_guest.trip = _guest_goal.trip
	var ring := FareGame._ring_of(_guest_goal.at, _guest_goal.turn)
	if _guest.at.distance_to(Vector2(ring.x, ring.z)) > RIVAL_REACH:
		return
	_guest.pause = 0.3
	_guest_stop += delta
	if _guest_stop > float(step.rival.stop):
		rival_count += 1
		news.emit(tr("STORY_NEWS_RIVAL") % rival_count, false)
		_left.erase(_guest_goal)
		_drop_people(_guest_goal)
		if rival_count >= int(step.need):
			_finish(false, "STORY_FAIL_LOST")
		else:
			_aim_at_closest()


func _invite_runner(plan: Plan) -> void:
	var from := plan.places[0]
	_guest_goal = plan.places[1]
	_guest = _traffic.add_guest(step.runner.model, _graph.nearest(Vector2(from.at.x, from.at.z)), _guest_goal.trip, step.runner.speed, true)
	_add_sign(_guest, tr(step.runner.get("sign", "STORY_SIGN_RUNNER")), UiStyle.YELLOW)
	if step.runner.has("carries"):
		var info: Dictionary = step.runner.carries
		var thing := StoryLoad.generator().to_node(Toon.world())
		thing.position = Vector3(info.at[0], info.at[1], info.at[2])
		thing.scale = Vector3.ONE * float(info.size)
		_guest.node.add_child(thing)
	_fares.send_to(Vector3(_guest.at.x, 0, _guest.at.y), 0.0, null)
	_shout_wait = 1.5


func _run_chase(delta: float) -> void:
	var places := _plans[step_number].places
	if _guest.at.distance_to(Vector2(_guest_goal.at.x, _guest_goal.at.z)) < 30.0:
		_guest_goal = places[(places.find(_guest_goal) + 1) % places.size()]
		_guest.trip = _guest_goal.trip
	var away := _guest.at.distance_to(Vector2(_vehicle.global_position.x, _vehicle.global_position.z))
	meter = clampf(meter + (delta if away < float(step.runner.reach) else -delta * 0.25) / float(step.runner.hold), 0.0, 1.0)
	_shout.global_position = Vector3(_guest.at.x, 2.5, _guest.at.y)
	_shout_wait -= delta
	if _shout_wait <= 0.0 and not _shout.playing:
		_shout_wait = 5.0
		var path := VOICE_PATH % [(step.runner.shout as String).to_lower(), step.runner.voice]
		if ResourceLoader.exists(path):
			_shout.stream = ResourceLoader.load(path)
			_shout.play()
	if meter >= 1.0:
		_guest.pause = 6.0
		_next_step()


# Who gets there first -----------------------------------------------------------

func _invite_racer() -> void:
	var from := place(step.racer.at)
	_guest_goal = _target
	_guest = _traffic.add_guest(step.racer.model, _graph.nearest(Vector2(from.at.x, from.at.z)), _target.trip, step.racer.speed, true)
	_add_sign(_guest, tr("STORY_WHO_" + (step.racer.who as String).to_upper()), Color("b18cff"))
	_look = 0.0


func _run_racer(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		var spot := _graph.nearest(_guest.at)
		if spot.edge >= 0:
			rival_left = _graph.remaining(_target.trip, spot)
		# Whoever is behind tries harder, so it stays a race until the end.
		_guest.model.speed = float(step.racer.speed) * clampf(1.0 + (rival_left - _fares.meters_left) / 300.0, 0.7, 1.5)
	if _guest.at.distance_to(Vector2(_target.at.x, _target.at.z)) < RACER_REACH:
		_guest.pause = 8.0
		_finish(false, "STORY_FAIL_BEATEN")


# The signs ----------------------------------------------------------------------

## A new sign in gray or in color, or none.
func _set_board(where: Place, painted: bool, gone := false) -> void:
	if where.board != null:
		where.board.queue_free()
		where.board = null
	if gone:
		return
	where.board = StoryLoad.board(painted)
	# People look along -Z and the sign along +Z.
	where.board.position = where.at
	where.board.rotation.y = where.turn + PI
	add_child(where.board)


func _invite_painter(plan: Plan) -> void:
	_guest_goal = plan.places[-1]
	var from := place(step.painter.at)
	_guest = _traffic.add_guest(step.painter.model, _graph.nearest(Vector2(from.at.x, from.at.z)), _guest_goal.trip, step.painter.speed, true)
	_add_sign(_guest, tr("STORY_SIGN_PAINTER"), Color("d6d1dc"))
	_guest_stop = 0.0


func _run_paint(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_aim_at_closest()
	var here: Place = null
	for goal in _left:
		if _fares._is_stopped_at(goal.at):
			here = goal
	_work = _work + delta if here != null else 0.0
	meter = _work / float(step.hold) if here != null else -1.0
	if meter >= 1.0:
		_work = 0.0
		meter = -1.0
		count += 1
		_left.erase(here)
		_painted.append(here)
		_drop_people(here)
		_set_board(here, true)
		news.emit(tr("STORY_NEWS_PAINT") % [count, int(step.need)], true)
		if count >= int(step.need):
			_next_step()
			return
		_aim_at_closest()
	_run_painter(delta)


## The other truck drives to a sign with color, stops there and paints it gray.
func _run_painter(delta: float) -> void:
	var places := _plans[step_number].places
	if not _guest_goal in _painted:
		var best: Place = null
		for goal in _painted:
			if best == null or _guest.at.distance_to(Vector2(goal.at.x, goal.at.z)) < _guest.at.distance_to(Vector2(best.at.x, best.at.z)):
				best = goal
		if best != null:
			_guest_goal = best
			_guest_stop = 0.0
	var ring := FareGame._ring_of(_guest_goal.at, _guest_goal.turn)
	_guest.trip = _guest_goal.trip
	if _guest.at.distance_to(Vector2(ring.x, ring.z)) > RIVAL_REACH:
		return
	if not _guest_goal in _painted:
		# Nothing to cover here: a round through the neighborhood.
		_guest_goal = places[(places.find(_guest_goal) + 1) % places.size()]
		return
	_guest.pause = 0.3
	_guest_stop += delta
	if _guest_stop > float(step.painter.stop):
		_guest_stop = 0.0
		count -= 1
		_painted.erase(_guest_goal)
		_left.append(_guest_goal)
		_set_board(_guest_goal, false)
		_add_people(_guest_goal, [], UiStyle.TEAL, UiStyle.YELLOW)
		news.emit(tr("STORY_NEWS_GRAY"), false)
		_aim_at_closest()


# The tow trucks -----------------------------------------------------------------

func _send_hunter(number: int) -> void:
	var way := _way_here()
	var spot := _spot_behind(way, HUNT_BEHIND, number * 60.0)
	if spot == null:
		return
	var car := _traffic.add_guest(step.hunter.model, spot, way, step.hunter.speed, true)
	_add_sign(car, tr("STORY_SIGN_HUNTER"), UiStyle.PINK)
	_hunters.append(car)


## Behind the player, on the street with the shortest way to them.
func _spot_behind(way: RoadGraph.Trip, meters: float, more := 0.0) -> RoadGraph.Spot:
	var spot: RoadGraph.Spot = null
	var shortest := INF
	for side: float in [0.0, -0.5, 0.5, -1.0, 1.0, -1.5, 1.5]:
		var at := _vehicle.global_position + _vehicle.global_basis.z.rotated(Vector3.UP, side) * (meters + more)
		var here := _graph.nearest(Vector2(at.x, at.z))
		if here.edge < 0 or here.point.distance_to(Vector2(_vehicle.global_position.x, _vehicle.global_position.z)) < meters * 0.6:
			continue
		var left := _graph.remaining(way, here) + absf(side) * 15.0
		if spot == null or left < shortest:
			spot = here
			shortest = left
	return spot


func _way_here() -> RoadGraph.Trip:
	return _graph.trip_to(Vector2(_vehicle.global_position.x, _vehicle.global_position.z), HUNT_WAY)


func _run_hunt(delta: float) -> void:
	var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	_hunt_look -= delta
	_hunt_time += delta
	if _hunt_look <= 0.0:
		_hunt_look = 1.3
		var way := _way_here()
		for i in range(_hunters.size() - 1, -1, -1):
			var car := _hunters[i]
			car.trip = way
			car.model.speed = float(step.hunter.speed) * remap(clampf(car.at.distance_to(here), 20.0, 70.0), 20.0, 70.0, 1.0, 1.7)
			if car.at.distance_to(here) > HUNT_LOST or car.stuck > 5.0 and car.at.distance_to(here) > 60.0:
				_hunters.remove_at(i)
				_traffic.dismiss(car)
				_send_hunter(i)
	var close_by := _hunt_time > HUNT_GRACE and _hunters.any(func(car: Traffic.Car) -> bool: return car.at.distance_to(here) < float(step.hunter.reach))
	heat = clampf(heat + (delta if close_by else -delta * 0.6) / float(step.hunter.hold), 0.0, 1.0)
	if heat >= 1.0:
		_finish(false, "STORY_FAIL_TOWED")


# The caravan --------------------------------------------------------------------

## Every friend waits a few meters past the ring where the player stops, with the engine on. The
## side depends on where the player comes from: on the other side they would be in the way.
func _park_friend(friend: Array, goal: Place, spot: RoadGraph.Spot, left: float) -> void:
	var route := _graph.route_points(goal.trip, spot, left + 1.0)
	var way := place("stage").trip
	if route.size() < 2 or way == null:
		return
	var ring := FareGame._ring_of(goal.at, goal.turn)
	var there := Vector2(ring.x, ring.z) + route[-2].direction_to(route[-1]) * 13.0
	var car := _traffic.add_guest(friend[1], _graph.nearest(there), way, 1.0, true)
	car.pause = 3.0
	_add_sign(car, tr("STORY_WHO_" + (friend[2] as String).to_upper()), UiStyle.TEAL.lightened(0.45))
	friend[0] = car


## Friends in front of the player drive the same way and wait for the player. The others follow,
## and whoever gets lost finds a shortcut.
func _run_caravan(delta: float) -> void:
	_friend_look -= delta
	if _friend_look > 0.0 or _target == null or _target.trip == null:
		return
	_friend_look = 0.5
	var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var spot := _graph.nearest(here)
	var mine := _graph.remaining(_target.trip, spot) if spot.edge >= 0 else INF
	var behind: RoadGraph.Trip = null
	# Backwards, because whoever arrives leaves the list.
	for i in range(_friends.size() - 1, -1, -1):
		var friend: Array = _friends[i]
		var car: Traffic.Car = friend[0]
		if not friend[3]:
			if car != null:
				car.pause = 3.0
			elif step.has("caravan") and _target == _plans[step_number].places[i] and mine < 140.0:
				_park_friend(friend, _target, spot, mine)
			continue
		if car != null and (car.at.distance_to(here) > CARAVAN_LOST or (car.stuck > 4.0 and car.at.distance_to(here) > 45.0)):
			_drop_sign(car)
			_traffic.dismiss(car)
			car = null
		if car != null:
			var left := _graph.remaining(_target.trip, _graph.nearest(car.at))
			var lead := mine - left
			if lead > 0.0 and lead < CARAVAN_LOST:
				if left < 75.0:
					# Not into the ring of the player: on to the next one, or to a parking space.
					var others := _left.filter(func(goal: Place) -> bool: return goal != _target)
					if not others.is_empty():
						car.trip = (others[0] as Place).trip
					elif step.kind == "gather":
						car.trip = _plans[step_number + 1].places[0].trip
					else:
						_drop_sign(car)
						_traffic.release_guest(car)
						_friends.remove_at(i)
				else:
					car.trip = _target.trip
				car.model.speed = remap(clampf(lead, 16.0 + i * 12.0, 80.0), 16.0 + i * 12.0, 80.0, 2.7, 0.5)
				if lead > 85.0:
					car.pause = 0.8
				continue
		if behind == null:
			behind = _way_here()
		if car == null:
			var start := _spot_behind(behind, CARAVAN_BEHIND, i * 14.0)
			# One car after the other needs some street.
			if start == null or _friends.any(func(other: Array) -> bool: return other[0] != null and (other[0] as Traffic.Car).at.distance_to(start.point) < 11.0):
				friend[0] = null
				continue
			car = _traffic.add_guest(friend[1], start, behind, 1.2, true)
			_add_sign(car, tr("STORY_WHO_" + (friend[2] as String).to_upper()), UiStyle.TEAL.lightened(0.45))
			friend[0] = car
		car.trip = behind
		car.model.speed = remap(clampf(car.at.distance_to(here), 14.0 + i * 9.0, 90.0), 14.0 + i * 9.0, 90.0, 0.75, 2.6)
		if car.at.distance_to(here) < 9.0 + i * 8.0 and _vehicle.linear_velocity.length() < 3.0:
			car.pause = 1.2


func _send_friends_home() -> void:
	for friend: Array in _friends:
		if friend[0] != null:
			_drop_sign(friend[0])
			_traffic.release_guest(friend[0])
	_friends.clear()


# The loudspeaker ----------------------------------------------------------------

## All the streets near the place where the announcement starts.
func _find_streets() -> void:
	var middle := place(step.around).at
	var center := Vector2(middle.x, middle.z)
	var reach := float(step.within)
	_heard.clear()
	_streets.clear()
	_speak_wait = 0.0
	_look = 0.0
	var cells := ceili(reach / RoadGraph.CELL)
	var home := Vector2i(floori(center.x / RoadGraph.CELL), floori(center.y / RoadGraph.CELL))
	var seen := {}
	for x in range(home.x - cells, home.x + cells + 1):
		for y in range(home.y - cells, home.y + cells + 1):
			for edge: int in _graph.edges_in(Vector2i(x, y)):
				if seen.has(edge):
					continue
				seen[edge] = true
				var half := (_graph.nodes[_graph.from[edge]] + _graph.nodes[_graph.to[edge]]) * 0.5
				if _graph.kind[edge] > RoadGraph.Kind.LINK and _graph.length[edge] > 40.0 and half.distance_to(center) < reach:
					_streets.append(edge)


func _run_announce(delta: float) -> void:
	var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var speed := _vehicle.linear_velocity.length()
	too_fast = speed > float(data.rules.announce_fast)
	var spot := _graph.nearest(here, 14.0)
	if spot.edge >= 0 and not too_fast and speed > float(data.rules.announce_slow):
		var piece := Vector2i(spot.edge, int(spot.along / float(data.rules.announce_piece)))
		if not _heard.has(piece):
			_heard[piece] = true
			# Always the same people in the same street.
			var few := int(data.rules.neighbors[0])
			count = mini(count + few + absi(hash(piece)) % (int(data.rules.neighbors[1]) - few + 1), int(step.need))
			if count >= int(step.need):
				_next_step()
				return
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_aim_at_silence(here)
	# The recording goes round and round, but it lets people talk.
	_speak_wait -= delta
	if _speak_wait <= 0.0 and _queue.is_empty() and not _is_talking():
		_speak_wait = 3.0
		_queue.append(step.shouts[_next_shout % step.shouts.size()])
		_next_shout += 1


## The arrow shows a street that has not heard anything, best one straight ahead.
func _aim_at_silence(here: Vector2) -> void:
	if _target != null and here.distance_to(Vector2(_target.at.x, _target.at.z)) > 30.0 and _fares.errand != null and not _fares.meters_left > 450.0:
		return
	var facing := Vector2(-_vehicle.global_basis.z.x, -_vehicle.global_basis.z.z).normalized()
	var best := Vector2.INF
	var least := INF
	for edge in _streets:
		var many := int(_graph.length[edge] / float(data.rules.announce_piece))
		var open := 0
		for i in many:
			open += int(not _heard.has(Vector2i(edge, i)))
		if open < many * 0.6 or many == 0:
			continue
		var line := _graph.line_of(edge * 2)
		var middle: Vector2 = Clutter._along(line, _graph.length[edge] * 0.5)[0]
		var away := middle - here
		var cost := away.length() * (1.6 - 0.6 * facing.dot(away.normalized()))
		if cost < least and away.length() > 34.0:
			least = cost
			best = middle
	if best == Vector2.INF:
		return
	_target = Place.new()
	_target.at = Vector3(best.x, 0, best.y)
	_target.trip = _graph.trip_to(best, 900.0)
	_fares.send_to(_target.at, 0.0, _target.trip)


# The trucks that sleep in the way -----------------------------------------------

func _park_trucks(goal: Place) -> void:
	var edge := Baile.edge_of(_graph)
	var line := _graph.line_of(edge * 2)
	if line[0].distance_to(Baile.OPEN_END) < line[-1].distance_to(Baile.OPEN_END):
		line.reverse()
	for i: int in step.trucks.size():
		var pose := Clutter._along(line, Baile.STAGE_AT + 72.0 - i * 13.0)
		var car := _traffic.add_guest(step.trucks[i], _graph.nearest(pose[0]), goal.trip, 1.0, true)
		var side := 1.0 if i % 2 == 0 else -1.0
		car.at = (pose[0] as Vector2) + (pose[1] as Vector2).orthogonal() * side * 1.1
		car.facing = (pose[1] as Vector2).rotated(side * 0.75)
		car.pause = 5.0
		_add_sign(car, tr("STORY_SIGN_ASLEEP"), Color("d6d1dc"))
		_trucks.append([car, car.at])
	# The arrow follows the streets until the player is with them.
	var first: Vector2 = _trucks[0][0].at
	_fares.send_to(Vector3(first.x, 0, first.y), 0.0, _graph.trip_to(first, 1500.0))


## Whoever got pushed far enough wakes up and drives away.
func _run_shove() -> void:
	for truck: Array in _trucks.duplicate():
		var car: Traffic.Car = truck[0]
		if car.dazed <= 0.0 and car.at.distance_to(truck[1]) < float(step.far):
			# Still asleep.
			car.pause = 5.0
			continue
		if car.dazed > 0.0:
			continue
		_trucks.erase(truck)
		count += 1
		car.pause = 0.0
		car.model.speed = 2.2
		_drop_sign(car)
		_add_sign(car, tr("STORY_SIGN_AWAKE"), UiStyle.YELLOW)
		get_tree().create_timer(5.0, false).timeout.connect(func() -> void:
			if car in _traffic.cars:
				_drop_sign(car))
		_traffic.release_guest(car)
		# Away from here, and quickly.
		car.trip = _plans[step_number].places[-1].trip
		car.reckless = true
		news.emit(tr("STORY_NEWS_SHOVE") % [count, int(step.need)], true)
		if count >= int(step.need):
			_next_step()
			return


func _closest_truck() -> Traffic.Car:
	var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var best: Traffic.Car = null
	for truck: Array in _trucks:
		if best == null or here.distance_to(truck[0].at) < here.distance_to(best.at):
			best = truck[0]
	return best


# The dance ----------------------------------------------------------------------

## The vehicle goes up on the stage, between the speakers.
func _start_dance() -> void:
	_fares.sonido.stop()
	_send_friends_home()
	# Nobody sees the traffic from here, so the phone can rest.
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	_vehicle.place(baile.stage_pose())
	_vehicle.freeze = true
	baile.start_dance()
	meter = baile.mood
	dance_changed.emit()


func _on_danced(won: bool) -> void:
	if state != State.STEP or step.kind != "dance":
		return
	_care = baile.score()
	if won:
		_next_step()
	else:
		_finish(false, "STORY_FAIL_QUIET")
	dance_changed.emit()


## From the stage back to the street in front of it.
func _leave_stage() -> void:
	_traffic.process_mode = Node.PROCESS_MODE_INHERIT
	_vehicle.freeze = false
	_vehicle.place(pose_at(place("stage")))
	dance_changed.emit()


# The load -----------------------------------------------------------------------

## A cake does not like potholes, topes, walls or drifts.
func _watch_load(delta: float) -> void:
	_harm_wait -= delta
	var climb := _vehicle.linear_velocity.y
	var jolt := absf(climb - _last_climb)
	_last_climb = climb
	if jolt > float(data.rules.jolt_from):
		_harm((jolt - float(data.rules.jolt_from)) * float(data.rules.harm_jolt))
	var slide := absf(_vehicle.slip_speed)
	if slide > float(data.rules.slide_from):
		meter -= (slide - float(data.rules.slide_from)) * float(data.rules.harm_slide) * delta
	if meter <= 0.0:
		meter = 0.0
		_finish(false, "STORY_FAIL_BROKEN" + _cargo())


func _harm(amount: float) -> void:
	if state != State.STEP or not step.has("fragile") or amount < 0.02 or _harm_wait > 0.0:
		return
	_harm_wait = 0.4
	amount *= float(step.fragile)
	meter = maxf(meter - amount, 0.0)
	load.shake(amount * 14.0)
	news.emit(tr("STORY_NEWS_HARM" + _cargo()) % ceili(amount * 100.0), false)


func _on_trick(_kind: String, points: int) -> void:
	if state != State.STEP:
		return
	if step.has("mood"):
		meter = minf(meter + points * float(data.rules.mood_per_point), 1.0)
	elif step.kind == "tricks":
		count += 1
		if count >= int(step.need):
			_next_step()


# People and signs ---------------------------------------------------------------

func _add_people(where: Place, kinds: Array, color := UiStyle.PINK, second := UiStyle.YELLOW) -> void:
	_drop_people(where)
	for i in kinds.size():
		var figure := _fares._make_figure(kinds[i])
		# Side by side along the curb.
		var along := Vector3(cos(where.turn), 0, -sin(where.turn)) * ((i + 1) / 2 * (1.0 if i % 2 else -1.0) * 1.15)
		figure.position = where.at + along
		figure.rotation.y = where.turn
		add_child(figure)
		where.people.append(figure)
	where.marker = _fares._make_marker(color, second)
	where.marker.position = FareGame._ring_of(where.at, where.turn)
	add_child(where.marker)
	if where == _target:
		where.marker.hide()


func _show_people(where: Place, seen: bool) -> void:
	for figure in where.people:
		figure.visible = seen
	if where.marker != null:
		where.marker.visible = seen


func _drop_people(where: Place) -> void:
	if where == null:
		return
	for figure in where.people:
		figure.queue_free()
	where.people.clear()
	if where.marker != null:
		where.marker.queue_free()
		where.marker = null


func _wave(where: Place) -> void:
	if where == null:
		return
	for i in where.people.size():
		var beat := absf(sin(_time * 5.0 + i * 1.9))
		var figure := where.people[i]
		figure.position.y = where.at.y + beat * 0.16
		figure.rotation.z = sin(_time * 5.0 + i * 1.9) * 0.08
	if where.marker != null and where.marker.visible:
		_fares._bounce(where.marker)


func _add_sign(car: Traffic.Car, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.name = "StorySign"
	label.font = UiStyle.FONT
	label.font_size = 96
	label.pixel_size = 0.012
	label.outline_size = 28
	label.modulate = color
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.text = text
	label.position = Vector3(0, 4.2, 0)
	# Right behind it, the name would fill the screen.
	label.visibility_range_begin = 11.0
	car.node.add_child(label)


func _drop_sign(car: Traffic.Car) -> void:
	if is_instance_valid(car.node) and car.node.has_node("StorySign"):
		car.node.get_node("StorySign").queue_free()
