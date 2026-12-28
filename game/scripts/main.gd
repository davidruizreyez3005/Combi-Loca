extends Node3D
## Drive the combi on the real streets around the Coyote, or on the practice block.

@onready var _vehicle: ArcadeVehicle = $Vehicle
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $UI/Hud
@onready var _touch: TouchControls = $UI/TouchControls
@onready var _menu: PauseMenu = $UI/PauseMenu
@onready var _loading: LoadingScreen = $UI/Loading

var ready_to_play := false
var _places: PlacesMenu
## A CityMap or a TestBlock. Both have build, spawn, potholes and pothole_depth.
var _world: Node3D
var _viewer: ModelViewer
var _sound := VehicleAudio.new()
## Only in the real city.
var traffic: Traffic
var fares: FareGame
var fare_hud: FareHud
var clutter: Clutter
var ramps: Ramps
var radio: Radio
var _visual: VehicleVisual
var _pacer: FramePacer


func _ready() -> void:
	GameSettings.load_file()
	SaveGame.load_file()
	Controls.register_actions()
	get_tree().quit_on_go_back = false
	_menu.hide()
	_touch.hide()
	_hud.hide()
	GameSettings.apply(get_tree())
	var started := Time.get_ticks_msec()
	await get_tree().process_frame
	_world = TestBlock.new() if GameSettings.practice else CityMap.new()
	_world.name = "World"
	add_child(_world)
	move_child(_world, 0)
	await _world.build(func() -> void:
		_loading.show_progress(_world.progress)
		await get_tree().process_frame)

	_vehicle.setup(VehicleSpec.load_id("combi"))
	_vehicle.potholes = _world.potholes
	_vehicle.pothole_depth = _world.pothole_depth
	_vehicle.place(_world.spawn)
	_visual = VehicleVisual.new()
	_vehicle.add_child(_visual)
	_visual.setup(_vehicle, CombiModel.build_body(), CombiModel.build_wheel)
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
		var roads := RoadGraph.load_file()
		traffic = Traffic.new()
		add_child(traffic)
		traffic.setup(_world, roads, _vehicle)
		ramps = Ramps.new()
		add_child(ramps)
		ramps.setup(_world, roads, _vehicle)
		traffic.ramps = ramps
		clutter = Clutter.new()
		add_child(clutter)
		clutter.setup(_world, roads, _vehicle)
		traffic.refill()
		_start_fares(roads)

	_hud.pause_pressed.connect(_set_paused.bind(true))
	_menu.resume_pressed.connect(_set_paused.bind(false))
	_menu.recover_pressed.connect(_recover)
	_menu.restart_pressed.connect(_restart)
	_menu.places_pressed.connect(_open_places)
	_menu.map_pressed.connect(_change_map)
	_menu.models_pressed.connect(_open_viewer)
	GameSettings.apply(get_tree())
	_loading.close()
	_hud.show()
	if fare_hud != null:
		fare_hud.show()
	_touch.show()
	ready_to_play = true
	_pacer.may_change = true
	print("World ready in %d ms, %d vertices" % [Time.get_ticks_msec() - started, _world.vertex_count])


func _start_fares(roads: RoadGraph) -> void:
	fares = FareGame.new()
	add_child(fares)
	fares.setup(_world, roads, _vehicle, _camera, traffic)
	fares.ramps = ramps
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
	_hud.fares = fares
	radio = Radio.new()
	add_child(radio)
	radio.is_busy = fare_hud.talking
	radio.spoke.connect(func(who: String, key: String) -> void: fare_hud.say(who, key))


func _process(_delta: float) -> void:
	# The world does not exist yet on the first loading frame.
	if _world == null:
		return
	var sky := _world.get_node_or_null("Sky") as Node3D
	if sky != null:
		sky.global_position = _camera.global_position
	if fares != null:
		_visual.beat = fares.sonido.beat
		radio.boost = fares.sonido.active


func _physics_process(_delta: float) -> void:
	if not ready_to_play:
		return
	# Nothing should let the vehicle through the ground, but the city is big.
	if _vehicle.global_position.y < -5.0:
		_recover()
	# On a roof, or on its side: no wheel on the street and no way out.
	if _vehicle.air_time > 2.2 and _vehicle.linear_velocity.length() < 3.0:
		_recover()
	_vehicle.steer = Controls.steer()
	_vehicle.throttle = Controls.strength("gas")
	_vehicle.brake = Controls.strength("brake")
	_vehicle.drift = Controls.held("drift")
	if fares != null and Controls.held("sonido"):
		fares.sonido.start()
	if Controls.held("horn"):
		_sound.honk()


func _unhandled_input(event: InputEvent) -> void:
	if ready_to_play and event.is_action_pressed("pause"):
		_set_paused(true)
	elif ready_to_play and event.is_action_pressed("recover"):
		_recover()
	elif ready_to_play and event.is_action_pressed("radio"):
		GameSettings.radio = not GameSettings.radio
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
		else:
			_set_paused(not get_tree().paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_set_paused(true)


func _set_paused(paused: bool) -> void:
	if _viewer != null or _places != null:
		return
	_touch.release_all()
	_touch.visible = not paused
	_hud.visible = not paused
	if fare_hud != null:
		fare_hud.visible = not paused
	get_tree().paused = paused
	if fares != null and paused:
		fares.pops.stop()
	if paused:
		_menu.open()
	else:
		_menu.hide()


func _recover() -> void:
	_vehicle.recover()
	_camera.snap()
	_set_paused(false)


func _restart() -> void:
	if _world is CityMap:
		await move_to(_world.spawn)
	else:
		_vehicle.place(_world.spawn)
		_camera.snap()
	_set_paused(false)


func _change_map() -> void:
	GameSettings.practice = not GameSettings.practice
	GameSettings.save_file()
	ready_to_play = false
	_pacer.may_change = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _open_places() -> void:
	_menu.hide()
	_places = PlacesMenu.new()
	$UI.add_child(_places)
	_places.setup(_world.places())
	_places.chosen.connect(_travel)
	_places.closed.connect(_close_places)


func _close_places() -> void:
	_places.queue_free()
	_places = null
	_menu.open()


## Jump to a landmark: load the streets there first, then put the vehicle down.
func _travel(place: Dictionary) -> void:
	_places.queue_free()
	_places = null
	await move_to(CityMap.stop_of(place))
	_set_paused(false)


func move_to(where: Transform3D) -> void:
	ready_to_play = false
	_pacer.may_change = false
	_loading.open()
	_vehicle.freeze = true
	_vehicle.place(where)
	await _world.load_around(where.origin, func() -> void: await get_tree().process_frame)
	_vehicle.freeze = false
	_vehicle.place(where)
	_camera.snap()
	if traffic != null:
		traffic.refill()
		fares.reset()
		ramps.reset()
		clutter.reset()
	_loading.close()
	ready_to_play = true
	_pacer.may_change = true


## Look at every model. The game stays paused behind it.
func _open_viewer() -> void:
	_menu.hide()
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
	_camera.make_current()
	_menu.open()
