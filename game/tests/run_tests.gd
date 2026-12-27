extends SceneTree
## Headless test runner. Run it with tools/build/run_tests.sh, which also fails
## the build on script errors that would not change the exit code.

const STRINGS := "res://data/i18n/strings.csv"
const PRESETS := "res://export_presets.cfg"

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_project_settings()
	_test_translations()
	_test_presets()
	_test_build_info()
	_test_settings()
	_test_controls()
	await _test_game()
	if _failures == 0:
		print("ALL TESTS PASSED (%d checks)" % _checks)
	else:
		printerr("%d of %d checks failed" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


func _test_project_settings() -> void:
	var version := Engine.get_version_info()
	_check(version.major == 4 and version.minor == 8, "engine is Godot 4.8")
	_check(version.status == "stable", "engine is a stable release")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "gl_compatibility",
			"Compatibility renderer on phones")
	_check(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc") == true,
			"ETC2/ASTC textures are imported")


func _test_translations() -> void:
	var file := FileAccess.open(STRINGS, FileAccess.READ)
	_check(file != null, "strings.csv opens")
	if file == null:
		return
	var header := file.get_csv_line()
	_check(header == PackedStringArray(["keys", "es", "en"]), "strings.csv header")
	var seen := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		_check(row.size() == 3, "row has 3 columns: " + ",".join(row))
		if row.size() != 3:
			continue
		var key := row[0]
		_check(not seen.has(key), "unique key " + key)
		seen[key] = true
		_check(not row[1].is_empty() and not row[2].is_empty(), "both languages for " + key)
		_check(row[1].count("%") == row[2].count("%"), "same placeholders in " + key)
		for column in [1, 2]:
			TranslationServer.set_locale(header[column])
			_check(str(TranslationServer.translate(key)) == row[column],
					"%s is loaded in %s" % [key, header[column]])


func _test_presets() -> void:
	var config := ConfigFile.new()
	_check(config.load(PRESETS) == OK, "export_presets.cfg loads")
	for section in config.get_sections():
		if not section.ends_with(".options"):
			continue
		_check(config.get_value(section, "architectures/arm64-v8a") == true, section + " builds arm64")
		for kind in ["debug", "release"]:
			for field in ["", "_user", "_password"]:
				_check(str(config.get_value(section, "keystore/" + kind + field, "")).is_empty(),
						"%s has no committed keystore/%s%s" % [section, kind, field])


func _test_build_info() -> void:
	var info := BuildInfo.read()
	_check(info.has_all(["version", "code", "commit", "date"]), "build info is complete")
	_check(not BuildInfo.label().is_empty(), "build label has text")


func _test_settings() -> void:
	var path := "user://test_settings.cfg"
	GameSettings.quality = GameSettings.Quality.HIGH
	GameSettings.steering = GameSettings.Steering.ARROWS
	GameSettings.sound = false
	GameSettings.save_file(path)
	GameSettings.quality = GameSettings.Quality.LOW
	GameSettings.steering = GameSettings.Steering.PAD
	GameSettings.sound = true
	GameSettings.load_file(path)
	_check(GameSettings.quality == GameSettings.Quality.HIGH and not GameSettings.sound
			and GameSettings.steering == GameSettings.Steering.ARROWS, "settings survive a restart")
	DirAccess.remove_absolute(path)
	GameSettings.quality = GameSettings.Quality.MEDIUM
	GameSettings.steering = GameSettings.Steering.PAD
	GameSettings.sound = true


func _test_controls() -> void:
	Controls.register_actions()
	for action: String in ["steer_left", "steer_right", "gas", "brake", "drift", "horn", "pause"]:
		var pad := false
		for event in InputMap.action_get_events(action):
			pad = pad or event is InputEventJoypadButton or event is InputEventJoypadMotion
		_check(pad, action + " works on a gamepad")
	_check(Controls.tilt_to_steer(Vector3(4, -8, 0)) > 0.5, "tilt right steers right")
	_check(Controls.tilt_to_steer(Vector3(0, -9.8, 0)) == 0.0, "a level phone goes straight")
	_check(DeviceReport.physical_memory() > 0 and DeviceReport.used_memory() > 0, "memory can be measured")


func _finger(touch: TouchControls, index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	touch._input(event)


func _test_game() -> void:
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		return
	var main := packed.instantiate()
	root.add_child(main)
	for i in 600:
		if main.ready_to_play:
			break
		await process_frame
	_check(main.ready_to_play, "the world finishes loading")
	if not main.ready_to_play:
		return
	var touch: TouchControls = main.get_node("UI/TouchControls")
	var gas: Vector2 = touch._buttons.gas[0]
	var drift: Vector2 = touch._buttons.drift[0]
	_finger(touch, 0, gas, true)
	_finger(touch, 1, Vector2(200, 500), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(260, 500)
	touch._input(drag)
	_check(Controls.strength("gas") == 1.0 and Controls.steer() > 0.4, "gas and steering at the same time")
	_check(not Controls.held("drift") and not Controls.held("brake"), "gas alone presses nothing else")
	_finger(touch, 0, gas, false)
	_finger(touch, 1, Vector2.ZERO, false)
	_finger(touch, 2, gas.lerp(drift, 0.55), true)
	_check(Controls.held("gas") and Controls.held("drift"), "one thumb can press gas and drift")
	_finger(touch, 2, gas, false)
	_check(not Controls.held("gas") and Controls.steer() == 0.0, "lifting the fingers releases everything")

	# From here the test drives the vehicle itself.
	main.set_physics_process(false)
	await _test_driving(main.get_node("Vehicle"), main.get_node("World"))

	var menu: PauseMenu = main.get_node("UI/PauseMenu")
	main._set_paused(true)
	_check(paused and menu.visible and not touch.visible, "pause opens the menu")
	main._set_paused(false)
	_check(not paused and touch.visible, "resume closes the menu")
	main.queue_free()
	await process_frame


func _drive(car: ArcadeVehicle, seconds: float, throttle: float, brake := 0.0, steer := 0.0,
		drift := false) -> void:
	car.throttle = throttle
	car.brake = brake
	car.steer = steer
	car.drift = drift
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _put(car: ArcadeVehicle, x: float, z: float, heading_degrees: float) -> void:
	car.place(Transform3D(Basis(Vector3.UP, deg_to_rad(heading_degrees)), Vector3(x, 0.5, z)))
	await _drive(car, 0.8, 0.0)


func _test_driving(car: ArcadeVehicle, world: TestBlock) -> void:
	await _put(car, world.spawn.origin.x, world.spawn.origin.z, 0)
	_check(car.grounded_wheels == 4 and car.linear_velocity.length() < 0.2, "the combi rests on 4 wheels")
	_check(absf(car.global_position.y) < 0.15, "it rests at road height")

	var start := car.global_position
	await _drive(car, 3.0, 1.0)
	print("  3 s of gas: %.0f km/h, %.0f m" % [car.forward_speed * 3.6, start.distance_to(car.global_position)])
	_check(car.forward_speed > 14.0 and car.forward_speed < 25.5, "gas accelerates")
	_check(absf(car.global_position.x - start.x) < 0.5, "it goes straight")
	await _drive(car, 1.8, 0.0, 1.0)
	_check(car.forward_speed < 1.0, "the brake stops it")
	await _drive(car, 1.5, 0.0, 1.0)
	_check(car.forward_speed < -3.0, "holding the brake reverses")

	await _put(car, 5.5, 60, 0)
	await _drive(car, 1.0, 1.0)
	await _drive(car, 0.6, 0.6, 0.0, 1.0)
	_check(car.global_rotation.y < -0.3 and absf(car.global_basis.x.y) < 0.25, "steering right turns right")
	var grip_slip := absf(car.slip_speed)

	await _put(car, 5.5, 60, 0)
	await _drive(car, 1.8, 1.0)
	await _drive(car, 0.7, 1.0, 0.0, -1.0, true)
	print("  slip: %.1f m/s with grip, %.1f m/s in a drift" % [grip_slip, absf(car.slip_speed)])
	_check(car.is_drifting and absf(car.slip_speed) > grip_slip + 1.5, "drifting slides much more than turning")
	_check(car.global_rotation.y > 0.4, "drifting left turns left")

	# Two topes at speed, on the outer street.
	await _put(car, 116, 60, 0)
	var highest := 0.0
	car.throttle = 1.0
	for i in 60 * 8:
		await physics_frame
		highest = maxf(highest, car.global_position.y)
		if car.global_position.z < -45.0:
			break
	_check(car.global_position.z < -40.0 and car.global_basis.y.y > 0.8, "it survives the topes")
	_check(highest > 0.12, "topes are felt")
	print("  topes: highest %.2f m" % highest)

	# The ramp.
	await _put(car, 15, -69, 90)
	var air := 0
	highest = 0.0
	car.throttle = 1.0
	for i in 60 * 4:
		await physics_frame
		highest = maxf(highest, car.global_position.y)
		air += 1 if car.grounded_wheels == 0 else 0
	print("  ramp: %.2f m high, %.2f s in the air" % [highest, air / 60.0])
	_check(air > 12 and highest > 1.0, "the ramp makes it jump")
	_check(car.global_basis.y.y > 0.8, "it lands on its wheels")

	# Full speed into a wall.
	await _put(car, 60, 23, 0)
	await _drive(car, 2.0, 1.0)
	_check(car.global_position.z > 16.0 and car.global_position.z < 24.0, "walls stop it")
	_check(car.global_basis.y.y > 0.7, "it stays upright after a crash")

	# Upside down.
	car.place(Transform3D(Basis(Vector3.FORWARD, PI), Vector3(5.5, 2.5, 40)))
	await _drive(car, 5.0, 0.0)
	_check(car.global_basis.y.y > 0.9 and car.grounded_wheels == 4, "it recovers from its roof")

	for hole in world.potholes:
		_check(absf(hole.x) < TestBlock.EDGE_X and absf(hole.y) < TestBlock.EDGE_Z, "pothole is inside the area")
