extends Node3D
## Drive the combi on the real streets around the Coyote, or on the practice block.

@onready var _vehicle: ArcadeVehicle = $Vehicle
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $UI/Hud
@onready var _touch: TouchControls = $UI/TouchControls
@onready var _menu: PauseMenu = $UI/PauseMenu
@onready var _loading: LoadingScreen = $UI/Loading

## A borrowed vehicle goes back after this many seconds.
const TRIAL_TIME := 120.0

var ready_to_play := false
var _places: PlacesMenu
var _map: MapScreen
var _test: PhoneTest
var _test_label: Label
var _results: TestResults
## A CityMap or a TestBlock. Both have build, spawn, potholes and pothole_depth.
var _world: Node3D
var _viewer: ModelViewer
var _garage: GarageMenu
var _workshop: WorkshopMenu
var _credits: CreditsScreen
var _options: OptionsMenu
var _title: TitleScreen
var _title_camera: TitleCamera
## The main menu is open, and the game waits behind it.
var at_title := false
## The parts that wait while the main menu is open.
var _players: Array[Node] = []
var _sound := VehicleAudio.new()
## Only in the real city.
var traffic: Traffic
var fares: FareGame
var fare_hud: FareHud
var clutter: Clutter
var ramps: Ramps
var radio: Radio
var respeto: Respeto
var tianguis: Tianguis
var rain: Rain
var shortcuts: Shortcuts
var planes: Planes
var dj: Dj
var postcards: Postcards
var barrio_hud: BarrioHud
var story: StoryGame
var story_hud: StoryHud
var dance_hud: DanceHud
var _story_menu: StoryMenu
var _card: MissionCard
## Seconds left with a vehicle that is only borrowed.
var trial := 0.0
## The day that the streets show now.
var _day := -1
var _visual: VehicleVisual
var _pacer: FramePacer
## Only the automatic checks change this, to make the phone test shorter.
var test_seconds := -1.0


func _ready() -> void:
	GameSettings.load_file()
	SaveGame.load_file()
	Controls.register_actions()
	get_tree().quit_on_go_back = false
	_menu.hide()
	_touch.hide()
	_hud.hide()
	# There is no street under it yet.
	_vehicle.freeze = true
	GameSettings.apply(get_tree())
	var started := Time.get_ticks_msec()
	await get_tree().process_frame
	_world = TestBlock.new() if GameSettings.practice else CityMap.new()
	_world.name = "World"
	var roads: RoadGraph
	if _world is CityMap:
		roads = RoadGraph.load_file()
		tianguis = Tianguis.new()
		tianguis.prepare(roads)
		_day = Calendar.today()
	add_child(_world)
	move_child(_world, 0)
	await _world.build(func() -> void:
		_loading.show_progress(_world.progress)
		await get_tree().process_frame)

	_vehicle.setup(VehicleSpec.load_id("combi") if GameSettings.practice else Workshop.tuned(SaveGame.vehicle))
	_vehicle.potholes = _world.potholes
	_vehicle.pothole_depth = _world.pothole_depth
	_vehicle.freeze = false
	_vehicle.place(_world.spawn)
	_visual = VehicleVisual.new()
	_vehicle.add_child(_visual)
	_visual.setup(_vehicle)
	Buzz.follow(_vehicle)
	add_child(_sound)
	_sound.setup(_vehicle)
	_camera.follow(_vehicle)
	_hud.vehicle = _vehicle
	_pacer = FramePacer.new()
	add_child(_pacer)
	_hud.pacer = _pacer
	var lines := SpeedLines.new()
	lines.vehicle = _vehicle
	$UI.add_child(lines)
	$UI.move_child(lines, 0)
	if _world is CityMap:
		_world.focus = _vehicle
		_hud.city = _world
		var around := CitySound.new()
		add_child(around)
		around.setup(_world, _vehicle)
		traffic = Traffic.new()
		add_child(traffic)
		traffic.setup(_world, roads, _vehicle)
		around.traffic = traffic
		planes = Planes.new()
		add_child(planes)
		planes.setup(_camera)
		ramps = Ramps.new()
		add_child(ramps)
		ramps.setup(_world, roads, _vehicle)
		traffic.ramps = ramps
		clutter = Clutter.new()
		add_child(clutter)
		clutter.setup(_world, roads, _vehicle)
		traffic.clutter = clutter
		add_child(tianguis)
		tianguis.setup(_world, _vehicle)
		traffic.refill()
		_start_fares(roads)

	_hud.pause_pressed.connect(_set_paused.bind(true))
	_menu.resume_pressed.connect(_set_paused.bind(false))
	_menu.recover_pressed.connect(_recover)
	_menu.restart_pressed.connect(_restart)
	_menu.places_pressed.connect(_open_places)
	_menu.city_map_pressed.connect(_open_map)
	_menu.garage_pressed.connect(_open_garage)
	_menu.options_pressed.connect(_open_options)
	_menu.title_pressed.connect(_open_title)
	_menu.can_leave = func() -> bool: return not is_on_stage()
	_menu.story_pressed.connect(_open_story)
	_hud.map_pressed.connect(_open_map)
	_hud.radio_pressed.connect(_turn_dial)
	GameSettings.apply(get_tree())
	if _world is CityMap:
		_make_title()
	_loading.close()
	if _title != null and GameSettings.title:
		_open_title()
	else:
		_show_game(true)
	ready_to_play = true
	_pacer.may_change = true
	print("World ready in %d ms, %d vertices" % [Time.get_ticks_msec() - started, _world.vertex_count])


func _make_title() -> void:
	_title_camera = TitleCamera.new()
	add_child(_title_camera)
	_title_camera.setup(_vehicle)
	_title = TitleScreen.new()
	_title.story_text = _menu.story_text
	$UI.add_child(_title)
	$UI.move_child(_title, _loading.get_index())
	_title.play_pressed.connect(_set_paused.bind(false))
	_title.story_pressed.connect(_open_story)
	_title.garage_pressed.connect(_open_garage)
	_title.map_pressed.connect(_open_map)
	_title.options_pressed.connect(_open_options)
	_title.credits_pressed.connect(_open_credits)
	_title.radio_pressed.connect(_turn_dial)
	_title.quit_pressed.connect(_quit)
	# A mission brings its own vehicle.
	_title.has_garage = func() -> bool: return not story.is_active()
	_menu.has_garage = _title.has_garage


## Another screen opens in front of the menu.
func _hide_menu() -> void:
	_menu.hide()
	if _title != null:
		_title.close()


## The numbers and buttons over the street.
func _show_game(seen: bool) -> void:
	_hud.visible = seen
	_touch.visible = seen and not is_on_stage()
	if fare_hud != null:
		fare_hud.visible = seen
		barrio_hud.visible = seen and not is_on_stage()
		story_hud.visible = seen


## The main menu. The streets live on behind it, but the clock, the passenger and the mission wait
## until the player comes back.
func _open_title() -> void:
	_menu.hide()
	at_title = true
	_touch.release_all()
	_show_game(false)
	for part in _players:
		part.process_mode = Node.PROCESS_MODE_DISABLED
	fares.pops.stop()
	_vehicle.linear_velocity = Vector3.ZERO
	_vehicle.angular_velocity = Vector3.ZERO
	_vehicle.steer = 0.0
	_vehicle.throttle = 0.0
	_vehicle.brake = 0.0
	_vehicle.drift = false
	get_tree().paused = false
	_title.open()
	_title_camera.start()


func _leave_title() -> void:
	at_title = false
	_title.close()
	for part in _players:
		part.process_mode = Node.PROCESS_MODE_INHERIT
	_camera.make_current()
	_camera.snap()
	_show_game(true)


## Back to the menu where the player came from.
func _back_to_menu() -> void:
	if at_title:
		_title.open()
		_title_camera.make_current()
	else:
		_menu.open()


func _quit() -> void:
	SaveGame.save_file()
	get_tree().quit()


func _start_fares(roads: RoadGraph) -> void:
	fares = FareGame.new()
	add_child(fares)
	fares.setup(_world, roads, _vehicle, _camera, traffic)
	fares.ramps = ramps
	respeto = Respeto.new()
	add_child(respeto)
	respeto.setup(_vehicle)
	fares.respeto = respeto
	fares.tianguis = tianguis
	postcards = Postcards.new()
	add_child(postcards)
	postcards.setup(_world.places(), _vehicle, respeto)
	tianguis.wrecked.connect(fares.on_wrecked)
	tianguis.wrecked.connect(func(_at: Vector3) -> void: _sound.smash())
	clutter.smashed.connect(fares.on_smashed)
	clutter.smashed.connect(func(_kind: String, _at: Vector3) -> void: _sound.smash())
	traffic.bumped.connect(func(strength: float, _at: Vector3) -> void: _sound.bang(strength))
	fares.sonido.started.connect(_sound.drop)
	var voice := PassengerVoice.new()
	add_child(voice)
	voice.setup(fares)
	_touch.sonido = fares.sonido
	fare_hud = FareHud.new()
	$UI.add_child(fare_hud)
	$UI.move_child(fare_hud, _hud.get_index() + 1)
	fare_hud.setup(fares)
	$UI.add_child(fares.pops)
	$UI.move_child(fares.pops, 1)
	fare_hud.hide()
	barrio_hud = BarrioHud.new()
	$UI.add_child(barrio_hud)
	$UI.move_child(barrio_hud, fare_hud.get_index())
	barrio_hud.setup(respeto, tianguis, postcards)
	barrio_hud.is_busy = fare_hud.showing_result
	barrio_hud.is_aside = func() -> bool: return fares.course() != null
	fares.is_covered = barrio_hud.is_in_middle
	fares.delivered.connect(func(_ride: FareGame.Ride, _pay: Dictionary) -> void: Buzz.now(60, 0.5))
	fares.sonido.started.connect(func() -> void: Buzz.now(220, 0.7))
	barrio_hud.hide()
	postcards.won.connect(func(id: String, _pay: int) -> void: fare_hud.say("MODEL_" + id.to_upper(), "POSTCARD_" + id.to_upper(), "", 3))
	dj = Dj.new()
	add_child(dj)
	dj.setup(fares, fare_hud)
	_start_shortcuts(roads)
	var shouts := MarketVoice.new()
	add_child(shouts)
	shouts.setup(tianguis, _vehicle)
	_hud.fares = fares
	_start_story()
	_start_rain()
	radio = Radio.new()
	add_child(radio)
	radio.is_busy = fare_hud.talking
	radio.tuned.connect(func(id: String) -> void:
		if id == "":
			barrio_hud.tell(tr("RADIO_OFF"), "", -1, UiStyle.TEAL.lightened(0.45), true)
		else:
			var name := tr(Radio.name_key(id))
			barrio_hud.tell(name.get_slice(" · ", 0), tr(Radio.name_key(id) + "_KIND"), -1, UiStyle.TEAL.lightened(0.45), true))
	radio.spoke.connect(func(who: String, key: String) -> void: fare_hud.say(who, key))
	var tips := Tips.new()
	add_child(tips)
	tips.setup(fares, story, respeto, fare_hud)
	_players = [fares, story, respeto, postcards, tianguis, shortcuts, dj, shouts, voice, tips]
	var minimap := Minimap.new()
	minimap.setup(roads, _vehicle, fares, story)
	rain.flooded_changed.connect(func(_depths: Dictionary) -> void: minimap.renew())
	_hud.show_minimap(minimap)


func _start_shortcuts(roads: RoadGraph) -> void:
	shortcuts = Shortcuts.new()
	add_child(shortcuts)
	shortcuts.setup(roads, _vehicle, respeto)
	fares.shortcuts = shortcuts
	shortcuts.broken.connect(fares.on_barrier)
	shortcuts.broken.connect(func(_at: Vector3) -> void: _sound.smash())
	shortcuts.refused.connect(func(colonia: int) -> void:
		var angry := respeto.mood(colonia) == Respeto.Mood.CLOSED
		barrio_hud.tell(tr("SHORTCUT_CLOSED"), tr("SHORTCUT_ANGRY_HINT" if angry else "SHORTCUT_CLOSED_HINT") % barrio_hud.name_of(colonia), -1, UiStyle.TEAL.lightened(0.35), true))
	fares.knows_shortcut.connect(func() -> void:
		barrio_hud.tell(tr("SHORTCUT_NOW"), tr("SHORTCUT_NOW_HINT"), -1, UiStyle.TEAL.lightened(0.35), true))
	respeto.ranked.connect(func(colonia: int, rank: int) -> void:
		var many := shortcuts.count_in(colonia)
		if rank == int(respeto.rules.shortcut_rank) and many > 0:
			barrio_hud.tell(tr("SHORTCUT_OPENED"), tr("SHORTCUT_OPENED_HINT") % [barrio_hud.name_of(colonia), many], -1, UiStyle.TEAL.lightened(0.35)))
	respeto.mood_changed.connect(func(colonia: int, mood: Respeto.Mood) -> void:
		var key := "MOOD_%d" % mood
		barrio_hud.tell(tr(key) % barrio_hud.name_of(colonia), tr(key + "_HINT"), -1, UiStyle.TEAL.lightened(0.35) if mood == Respeto.Mood.FRIENDLY else UiStyle.PINK.lightened(0.15)))


func _start_rain() -> void:
	rain = Rain.new()
	add_child(rain)
	# The missions were made for dry streets, and the numbers of the phone test too.
	rain.is_held = func() -> bool: return story.is_active() or _test != null
	rain.flooded_changed.connect(func(depths: Dictionary) -> void:
		fares.finish_search()
		fares.graph.set_flooded(depths)
		fares.find_detour())
	rain.setup(_vehicle, _camera)
	rain.began.connect(func() -> void: barrio_hud.tell(tr("RAIN_BEGAN"), tr("RAIN_BEGAN_HINT"), -1, Color("9fd8ff")))
	rain.ended.connect(func() -> void:
		if not rain.is_held.call():
			barrio_hud.tell(tr("RAIN_ENDED"), tr("RAIN_ENDED_HINT") if rain.water > 0.2 else "", -1, UiStyle.YELLOW, true))
	rain.entered.connect(func(name: String, depth: float) -> void:
		if name != "":
			barrio_hud.tell(tr("FLOOD_NAME") % name, tr("FLOOD_HINT") % roundi(depth * 100.0), -1, Color("9fd8ff"), true))
	rain.entered.connect(fares.on_flooded)
	rain.splashed.connect(fares.on_splashed)
	fares.rain = rain


func _start_story() -> void:
	story = StoryGame.new()
	add_child(story)
	story.change_vehicle = _drive
	story.close_streets = func(edges: Array) -> void:
		fares.finish_search()
		tianguis.close_also(edges)
	story.setup(fares, traffic, _vehicle, respeto, fare_hud, _world)
	dance_hud = DanceHud.new()
	$UI.add_child(dance_hud)
	$UI.move_child(dance_hud, fare_hud.get_index())
	dance_hud.setup(story.baile)
	story.dance_changed.connect(_on_dance_changed)
	story_hud = StoryHud.new()
	$UI.add_child(story_hud)
	$UI.move_child(story_hud, fare_hud.get_index() + 1)
	story_hud.setup(story)
	story_hud.hide()
	story.started.connect(func(mission: Dictionary) -> void:
		trial = 0.0
		_hud.show_trial(0.0)
		barrio_hud.tell(StoryMenu.title_of(mission), tr(story.act_of(mission).title), -1, UiStyle.PINK.lightened(0.15)))
	story.refused.connect(func(mission: Dictionary) -> void:
		barrio_hud.tell(StoryMenu.title_of(mission), StoryMenu.need_text(story, mission), -1, UiStyle.PINK.lightened(0.15)))
	story.ended.connect(_show_card)
	_menu.story_text = func() -> String:
		var now: Dictionary = story.mission if story.is_active() else story.next
		return tr("STORY_MENU_DONE") if now.is_empty() else tr("STORY_MENU") % StoryMenu.title_of(now)


func _process(_delta: float) -> void:
	# The world does not exist yet on the first loading frame.
	if _world == null:
		return
	var sky := _world.get_node_or_null("Sky") as Node3D
	if sky != null:
		sky.global_position = _camera.global_position
	if fares != null:
		_visual.beat = maxf(fares.sonido.beat, story.baile.beat * 0.8)
		radio.boost = fares.sonido.active
		_visual.groove = radio.groove()
		if at_title:
			_title.groove = _visual.groove
		_visual.groove_size = 1.5 if fares.sonido.active else 1.0
		traffic.groove = _visual.groove


func _physics_process(_delta: float) -> void:
	if not ready_to_play:
		return
	# Nothing should let the vehicle through the ground, but the city is big.
	if _vehicle.global_position.y < -5.0:
		_recover()
	# On a roof, or on its side: no wheel on the street and no way out.
	if _vehicle.air_time > 2.2 and _vehicle.linear_velocity.length() < 3.0:
		_recover()
	if _test != null or is_on_stage() or at_title:
		return
	if trial > 0.0:
		trial = maxf(trial - _delta, 0.0)
		_hud.show_trial(trial)
	elif _vehicle.spec.id != SaveGame.vehicle and fares != null and fares.ride == null and not story.is_active():
		_drive(SaveGame.vehicle)
	_vehicle.steer = Controls.steer()
	_vehicle.throttle = Controls.strength("gas")
	_vehicle.brake = Controls.strength("brake")
	_vehicle.drift = Controls.held("drift")
	if fares != null and Controls.held("sonido"):
		fares.sonido.start()
	if Controls.held("horn"):
		_sound.honk()


func _input(event: InputEvent) -> void:
	# Any touch or button ends the phone test.
	if _test != null and _test.running and event.is_pressed() and not event is InputEventMouseMotion:
		_test.stop()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if at_title:
		return
	if ready_to_play and event.is_action_pressed("pause"):
		_set_paused(true)
	elif ready_to_play and event.is_action_pressed("map"):
		_open_map()
	elif ready_to_play and event.is_action_pressed("recover"):
		_recover()
	elif ready_to_play and event.is_action_pressed("radio"):
		_turn_dial()


func _turn_dial() -> void:
	if not ready_to_play or radio == null:
		return
	Radio.turn_dial()
	GameSettings.save_file()
	get_tree().call_group("settings", "apply_settings")


func _notification(what: int) -> void:
	if not ready_to_play:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _viewer != null:
			_close_viewer()
		elif _places != null:
			_close_places()
		elif _map != null:
			_close_map()
		elif _results != null:
			_close_results()
		elif _workshop != null:
			_close_workshop()
		elif _credits != null:
			_close_credits()
		elif _options != null:
			_close_options()
		elif _garage != null:
			_close_garage()
		elif _story_menu != null:
			_close_story()
		elif _card != null:
			_close_card()
		elif at_title:
			_quit()
		else:
			_set_paused(not get_tree().paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_set_paused(true)


## The combi stands between the speakers, and the camera looks at it from the crowd.
func is_on_stage() -> bool:
	return story != null and story.baile.is_on_stage()


func _on_dance_changed() -> void:
	var up := is_on_stage()
	_touch.release_all()
	_touch.visible = not up and not get_tree().paused
	barrio_hud.visible = _touch.visible
	_hud.show_driving(not up)
	radio.hushed = up
	if not up:
		_camera.make_current()
		_camera.snap()


func _set_paused(paused: bool) -> void:
	if _viewer != null or _places != null or _map != null or _results != null or _garage != null or _story_menu != null or _card != null or _workshop != null or _credits != null or _options != null:
		return
	# From the main menu there is nothing to pause, and "go on" means: play.
	if at_title:
		if paused:
			return
		_leave_title()
	# Another day: other streets have a tianguis, so the city is built again.
	if not paused and _day >= 0 and _day != Calendar.today():
		_hide_menu()
		var facing := -_vehicle.global_basis.z
		await move_to(Transform3D(Basis(Vector3.UP, atan2(-facing.x, -facing.z)), Vector3(_vehicle.global_position.x, 0.4, _vehicle.global_position.z)))
	# The phone went to sleep, or someone called: the numbers would be wrong.
	if paused and _test != null:
		_test.stop()
	_touch.release_all()
	_show_game(not paused)
	get_tree().paused = paused
	if fares != null and paused:
		fares.pops.stop()
	if paused:
		_menu.open()
	else:
		_hide_menu()


func _recover() -> void:
	if is_on_stage():
		_set_paused(false)
		return
	_vehicle.recover()
	if at_title:
		return
	_camera.snap()
	_set_paused(false)


func _restart() -> void:
	if _world is CityMap:
		await move_to(_world.spawn)
	else:
		_vehicle.place(_world.spawn)
		_camera.snap()
	_set_paused(false)


func _open_options() -> void:
	_hide_menu()
	_options = OptionsMenu.new()
	_options.closed.connect(_close_options)
	_options.practice_pressed.connect(_change_map)
	_options.models_pressed.connect(_open_viewer)
	_options.test_pressed.connect(_start_test)
	_options.day_pressed.connect(func() -> void: Calendar.set_day(Calendar.today() + 1))
	$UI.add_child(_options)


func _drop_options() -> void:
	if _options != null:
		_options.queue_free()
		_options = null


func _close_options() -> void:
	_drop_options()
	_back_to_menu()


func _change_map() -> void:
	GameSettings.practice = not GameSettings.practice
	GameSettings.save_file()
	ready_to_play = false
	_pacer.may_change = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _open_places() -> void:
	_hide_menu()
	_places = PlacesMenu.new()
	$UI.add_child(_places)
	_places.setup(_world.places())
	_places.chosen.connect(_travel)
	_places.closed.connect(_close_places)


func _close_places() -> void:
	_places.queue_free()
	_places = null
	_back_to_menu()


## The map of the whole city. The game stays paused behind it.
func _open_map() -> void:
	if not _world is CityMap or _map != null or _test != null:
		return
	if not get_tree().paused and not at_title:
		_set_paused(true)
	_hide_menu()
	_map = MapScreen.new()
	$UI.add_child(_map)
	if story.giver != null and not story.is_active():
		_map.story_at = story.giver.at
	_map.setup(_world.places(), fares.graph, _vehicle, fares)
	_map.chosen.connect(func(place: Dictionary) -> void:
		_map.queue_free()
		_map = null
		await move_to(CityMap.stop_of(place), true)
		_set_paused(false))
	_map.closed.connect(_close_map)


func _close_map() -> void:
	_map.queue_free()
	_map = null
	if at_title:
		_back_to_menu()
	else:
		_set_paused(false)


## The game drives by itself through the heaviest places and shows how this phone does.
func _start_test() -> void:
	if not _world is CityMap or _test != null:
		return
	_drop_options()
	await _set_paused(false)
	_touch.hide()
	fare_hud.hide()
	barrio_hud.hide()
	story_hud.hide()
	story.abandon()
	rain.stop_now()
	# The sharpness of the settings, also when the game lowered it before.
	_pacer.may_change = false
	GameSettings.apply(get_tree())
	_test_label = UiStyle.label(26, UiStyle.YELLOW)
	_test_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_test_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_test_label.offset_top = 70
	$UI.add_child(_test_label)
	_test = PhoneTest.new()
	add_child(_test)
	_test.setup(self)
	_test.progressed.connect(func(number: int, total: int) -> void:
		_test_label.text = tr("TEST_RUNNING") % [number, total])
	_test.finished.connect(_show_results)
	_test.run(test_seconds)


func _show_results(results: Array) -> void:
	_test.queue_free()
	_test = null
	_test_label.queue_free()
	_set_paused(true)
	_hide_menu()
	_results = TestResults.new()
	$UI.add_child(_results)
	_results.setup(results)
	_results.closed.connect(_close_results)


func _close_results() -> void:
	_results.queue_free()
	_results = null
	_back_to_menu()


## Jump to a landmark: load the streets there first, then put the vehicle down.
func _travel(place: Dictionary) -> void:
	_places.queue_free()
	_places = null
	await move_to(CityMap.stop_of(place), true)
	_set_paused(false)


## A "jump" is a trip that the player did not drive.
func move_to(where: Transform3D, jump := false) -> void:
	ready_to_play = false
	if story != null:
		story.abandon()
	if jump and postcards != null:
		postcards.jumped(where.origin)
	_pacer.may_change = false
	_loading.open()
	_vehicle.freeze = true
	_vehicle.place(where)
	if _day >= 0 and _day != Calendar.today():
		_day = Calendar.today()
		fares.finish_search()
		tianguis.prepare(fares.graph)
		_hud.minimap.renew()
		_world.forget_everything()
	await _world.load_around(where.origin, func() -> void: await get_tree().process_frame)
	_vehicle.freeze = false
	_vehicle.place(where)
	_camera.snap()
	if traffic != null:
		traffic.refill()
		fares.reset()
		ramps.reset()
		clutter.reset()
		tianguis.reset()
		shortcuts.reset()
	_loading.close()
	ready_to_play = true
	_pacer.may_change = _test == null


## The chapters. From here one can go straight to the next one.
func _open_story() -> void:
	_hide_menu()
	_story_menu = StoryMenu.new()
	$UI.add_child(_story_menu)
	_story_menu.setup(story)
	_story_menu.closed.connect(_close_story)
	_story_menu.quit_pressed.connect(func() -> void:
		story.abandon()
		_drop_story_menu()
		_set_paused(false))
	_story_menu.chosen.connect(func(id: String) -> void:
		_drop_story_menu()
		await _start_mission(id))
	_story_menu.tried.connect(func(id: String) -> void:
		_drop_story_menu()
		await _start_mission(id, true))


func _drop_story_menu() -> void:
	_story_menu.queue_free()
	_story_menu = null


func _close_story() -> void:
	_drop_story_menu()
	_back_to_menu()


## Next to the person who gives the mission.
func _start_mission(id: String, only_try := false) -> void:
	story.abandon()
	rain.stop_now()
	# Before the ramps and the buckets look for a street.
	story.prepare_street(story.find(id))
	await move_to(story.pose_at(story.place(story.find(id).at)), true)
	_set_paused(false)
	story.begin(id, only_try)


func _show_card(_mission: Dictionary, won: bool, pay: Dictionary) -> void:
	_set_paused(true)
	_hide_menu()
	_card = MissionCard.new()
	$UI.add_child(_card)
	_card.setup(story, won, pay)
	_card.closed.connect(_close_card)
	_card.retry_pressed.connect(func() -> void:
		var id: String = story.mission.id
		var only_try := story.trying
		_drop_card()
		await _start_mission(id, only_try))


func _drop_card() -> void:
	_card.queue_free()
	_card = null


func _close_card() -> void:
	_drop_card()
	story.close()
	_set_paused(false)


## The vehicles of the player.
func _open_garage() -> void:
	# A mission brings its own vehicle.
	if story.is_active():
		return
	_hide_menu()
	_garage = GarageMenu.new()
	$UI.add_child(_garage)
	_garage.setup(respeto, _vehicle.spec.id)
	_garage.closed.connect(_close_garage)
	_garage.workshop_pressed.connect(_open_workshop)
	_garage.chosen.connect(func(id: String, borrowed: bool) -> void:
		_garage.queue_free()
		_garage = null
		trial = TRIAL_TIME if borrowed else 0.0
		_hud.show_trial(trial)
		if not borrowed:
			SaveGame.vehicle = id
			SaveGame.save_file()
		_drive(id)
		if at_title:
			_back_to_menu()
		else:
			_set_paused(false))


func _close_garage() -> void:
	_garage.queue_free()
	_garage = null
	_back_to_menu()


## Parts for one of the vehicles, or for El Sonido.
func _open_workshop(id: String) -> void:
	_garage.queue_free()
	_garage = null
	_workshop = WorkshopMenu.new()
	$UI.add_child(_workshop)
	_workshop.setup(respeto, id)
	_workshop.closed.connect(_close_workshop)
	_workshop.bought.connect(_refit)


func _close_workshop() -> void:
	_workshop.queue_free()
	_workshop = null
	_open_garage()


## The new parts work right away. The passenger stays on board.
func _refit() -> void:
	fares.sonido.rules = Workshop.improved(fares.rules.sonido, "sonido")
	dj.refit()
	_vehicle.change(Workshop.tuned(_vehicle.spec.id))


func _open_credits() -> void:
	_hide_menu()
	_credits = CreditsScreen.new()
	_credits.closed.connect(_close_credits)
	$UI.add_child(_credits)


func _close_credits() -> void:
	_credits.queue_free()
	_credits = null
	_back_to_menu()


## Get into another vehicle, right here. A passenger gets off.
func _drive(id: String) -> void:
	if _vehicle.spec.id == id:
		return
	fares.reset()
	_vehicle.change(Workshop.tuned(id))
	_vehicle.recover()
	_camera.snap()


## Look at every model. The game stays paused behind it.
func _open_viewer() -> void:
	_hide_menu()
	_drop_options()
	_world.hide()
	_vehicle.hide()
	_viewer = ModelViewer.new()
	_viewer.closed.connect(_close_viewer)
	add_child(_viewer)


func _close_viewer() -> void:
	_viewer.queue_free()
	_viewer = null
	_world.show()
	_vehicle.show()
	if is_on_stage():
		story.baile.look()
	else:
		_camera.make_current()
	_back_to_menu()
