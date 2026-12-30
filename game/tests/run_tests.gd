extends SceneTree
## Headless test runner. Groups: basics, driving, city, models, whole, fares, barrio, story,
## missions, crew, yard, stage, baile, rain, vecinos. Without a group it
## runs all of them. Run it with tools/build/run_tests.sh, which also fails
## the build on script errors that would not change the exit code.

const STRINGS := "res://data/i18n/strings.csv"
const PRESETS := "res://export_presets.cfg"

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Mondays have tianguis too, and the result must not depend on the real day.
	Calendar.set_day(1)
	# The weather neither. The rain has its own group.
	GameSettings.weather = Rain.Weather.DRY
	# Straight to the street. The main menu has its own test.
	GameSettings.title = false
	var asked := OS.get_cmdline_user_args()
	var runs := func(group: String) -> bool: return asked.is_empty() or group in asked
	if runs.call("basics"):
		_test_project_settings()
		_test_translations()
		_test_presets()
		_test_build_info()
		_test_settings()
		_test_controls()
	if runs.call("menu"):
		_test_turns()
		await _test_title()
	if runs.call("models"):
		_test_models()
		_test_map_data()
	if runs.call("driving"):
		await _test_game()
	if runs.call("city"):
		await _test_city()
	if runs.call("whole"):
		await _test_whole_city()
	if runs.call("fares"):
		_test_style()
		_test_save()
		_test_speech()
		_test_road_graph()
		_test_gearbox()
		_test_voices()
		await _test_radio()
		_test_pacer()
		await _test_fares()
	if runs.call("barrio"):
		_test_calendar()
		_test_vehicles()
		_test_colonias()
		_test_postcard_texts()
		_test_markets()
		await _test_barrio()
	if runs.call("story"):
		_test_story_data()
		await _test_story(["bici", "pastel", "gas"], 1)
	if runs.call("missions"):
		await _test_story(["bafles", "ruta", "pozole", "permiso"], 2)
	if runs.call("crew"):
		await _test_story(["chispazo", "rotulos", "grua"], 3)
	if runs.call("yard"):
		await _test_story(["tocada", "arrancones", "faena", "banda"], 4)
	if runs.call("stage"):
		await _test_story(["tarima", "perifoneo", "planta"], 5)
	if runs.call("baile"):
		await _test_story(["olla", "estorbos", "banderas", "baile"], 6)
	if runs.call("vecinos"):
		_test_workshop()
		_test_anger()
		_test_shortcut_data()
		_test_dj_lines()
		await _test_vecinos()
	if runs.call("room"):
		await _test_room()
	if runs.call("rain"):
		_test_rain_data()
		await _test_rain()
	_check(_checks > 0, "some tests ran")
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
	GameSettings.vibration = false
	GameSettings.weather = Rain.Weather.POURING
	GameSettings.save_file(path)
	GameSettings.quality = GameSettings.Quality.LOW
	GameSettings.steering = GameSettings.Steering.PAD
	GameSettings.sound = true
	GameSettings.vibration = true
	GameSettings.weather = Rain.Weather.DRY
	GameSettings.load_file(path)
	_check(not GameSettings.vibration and GameSettings.weather == Rain.Weather.POURING, "rain and vibration survive a restart")
	_check(not Buzz.now(20, 0.5), "without vibration the phone stays still")
	GameSettings.vibration = true
	GameSettings.weather = Rain.Weather.DRY
	_check(Buzz.now(20, 0.5) and not Buzz.now(20, 0.5), "two hits at once are one vibration")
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


## Start the game and wait until it is playable. Returns null when it fails.
func _start_game(practice: bool) -> Node:
	GameSettings.practice = practice
	Controls.register_actions()
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		return null
	var main := packed.instantiate()
	root.add_child(main)
	var stop := Time.get_ticks_msec() + 60000
	while not main.ready_to_play and Time.get_ticks_msec() < stop:
		await process_frame
	_check(main.ready_to_play, "the world finishes loading")
	for i in 3:
		await process_frame
	var eye: Vector3 = main._camera.global_position - main._vehicle.global_position
	_check(eye.y > 1.0 and eye.length() < 14.0, "the first picture is behind the vehicle, not under the street: %s" % eye)
	return main if main.ready_to_play else null


func _test_game() -> void:
	var main := await _start_game(true)
	if main == null:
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
	await _drive(car, 0.45, 1.0, 0.0, -1.0, true)
	print("  slip: %.1f m/s with grip, %.1f m/s in a drift" % [grip_slip, absf(car.slip_speed)])
	_check(car.is_drifting and absf(car.slip_speed) > grip_slip + 1.5, "drifting slides much more than turning")
	_check(car.global_rotation.y > 0.3, "drifting left turns left")

	await _test_drift(car)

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


## Loose but controllable: easy to start, held with the wheel, fast, and clean at the end.
func _test_drift(car: ArcadeVehicle) -> void:
	# Holding a drift in the open crossing would hit houses, so use an empty plane far away.
	var plane := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	plane.add_child(shape)
	plane.position = Vector3(2000, -1, 0)
	root.add_child(plane)

	await _put(car, 2000, 0, 0)
	await _drive(car, 2.2, 1.0)
	var entry := car.linear_velocity.length()
	await _drive(car, 0.35, 1.0, 0.0, -0.3, true)
	_check(car.is_drifting and absf(car.slide_angle) > 0.15, "a light touch of the wheel starts a drift")
	await _drive(car, 1.6, 1.0, 0.0, -1.0, true)
	var deep := absf(car.slide_angle)
	var fast := car.linear_velocity.length()
	await _drive(car, 0.8, 1.0, 0.0, 0.0, true)
	var middle := absf(car.slide_angle)
	await _drive(car, 0.8, 1.0, 0.0, 0.5, true)
	var shallow := absf(car.slide_angle)
	print("  drift angle: %.0f in, %.0f center, %.0f out; speed %.0f to %.0f km/h" % [rad_to_deg(deep),
			rad_to_deg(middle), rad_to_deg(shallow), entry * 3.6, fast * 3.6])
	_check(deep > middle + 0.1 and middle > shallow + 0.05, "the wheel controls the drift angle")
	_check(deep < 1.2, "it does not spin out")
	_check(fast > entry * 0.75, "a drift keeps most of the speed")
	_check(car.drift_side == -1.0, "a soft counter-steer keeps the same drift")
	await _drive(car, 0.9, 1.0, 0.0, 1.0, true)
	_check(car.drift_side == 1.0 and car.slide_angle > 0.1, "a hard counter-steer flips into the other side")
	var before := car.linear_velocity.length()
	await _drive(car, 0.9, 1.0)
	print("  after letting go: slip %.1f m/s, speed %.0f to %.0f km/h" % [car.slip_speed, before * 3.6, car.linear_velocity.length() * 3.6])
	_check(not car.is_drifting and absf(car.slip_speed) < 1.2, "letting go ends the slide")
	_check(car.linear_velocity.length() > before * 0.9, "letting go does not brake")
	plane.queue_free()


func _test_models() -> void:
	for id: String in ["fuente_neza", "cuauhtemoc", "cuitlahuac", "morelos", "pulpo"]:
		var full := LandmarkModels.build(id).vertex_count()
		var far := LandmarkModels.build(id, true).vertex_count()
		_check(far < full * 0.8, "%s is simpler from far away (%d of %d)" % [id, far, full])
	for id in ModelLibrary.all():
		var mesh := ModelLibrary.build_mesh(id)
		_check(mesh.vertex_count() > 0 and mesh.vertex_count() < 9000, "%s has a sensible size (%d)" % [id, mesh.vertex_count()])
		var box := mesh.build().get_aabb()
		_check(box.is_finite() and box.size.x < 220.0 and box.position.y > -0.3, id + " stands on the ground")
		var key := "MODEL_" + id.to_upper()
		_check(str(TranslationServer.translate(key)) != key, key + " has a name")
	for id: String in PersonModels.LOOKS:
		_check(ModelLibrary.group_of(id) == "PEOPLE", id + " is in the viewer")


func _test_map_data() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CityMap.DATA_PATH + "index.json"))
	_check("OpenStreetMap contributors" in index.attribution, "the map data carries its credit")
	_check(index.chunks.size() > 1300, "chunks cover the whole municipality (%d)" % index.chunks.size())
	var used := {}
	var bad := 0
	var streets := {}
	var houses := 0
	var signs := {}
	var station := index.prop_kinds.find("gas_station") as int
	var roofs := 0
	for key: Array in index.chunks:
		var chunk := ChunkData.load_file(CityMap.DATA_PATH + "chunk_%d_%d.bin" % [key[0], key[1]])
		if chunk == null:
			bad += 1
			continue
		for street: Array in chunk.names:
			streets[street[0]] = true
		houses += chunk.rows("lots").size()
		var inside := true
		for row in chunk.rows("props"):
			used[index.prop_kinds[int(row[3])]] = true
			roofs += 1 if int(row[3]) == station else 0
		for row in chunk.rows("places"):
			signs[int(row[3])] = true
		for row in chunk.rows("people"):
			used[index.people_kinds[int(row[3])]] = true
		if not chunk.rows("signals").is_empty():
			used["traffic_light"] = true
		for layer: String in ["lots", "poles", "trees", "props", "signals", "people"]:
			for row in chunk.rows(layer):
				inside = inside and row[0] >= -0.1 and row[0] <= 250.1 and row[1] >= -0.1 and row[1] <= 250.1
		bad += 0 if inside and chunk.points("walk").size() % 3 == 0 else 1
	_check(bad == 0, "every chunk loads and keeps its things inside (%d bad)" % bad)
	for name: String in ["Avenida Adolfo López Mateos", "Avenida Pantitlán", "Calle Coatepec", "Calle Tenancingo",
			"Avenida Chimalhuacán", "Avenida General Lázaro Cárdenas", "Avenida Vicente Villada"]:
		_check(streets.has(name), name + " is on the map")
	_check(houses > 150000, "the blocks have houses")
	_check(streets.has("Calle Juan Cristomo Bonilla"), "the street to the Cabeza de Juárez is on the map")
	for info: Dictionary in index.landmarks:
		if info.id == "cabeza_juarez":
			_check(Vector2(info.x, info.z).distance_to(Vector2(info.stop[0], info.stop[1])) < 130.0, "you can stop next to the Cabeza de Juárez")
	# Android stretches this layer over the screen while the app starts.
	var back := (load("res://assets/icons/icon_background_432.png") as Texture2D).get_image()
	var plain := true
	for i in range(0, 432, 27):
		plain = plain and back.get_pixel(i, i).is_equal_approx(back.get_pixel(0, 0)) and back.get_pixel(431 - i, i).is_equal_approx(back.get_pixel(0, 0))
	_check(plain, "the background of the icon is one plain color")
	_check(ResourceLoader.exists(ProjectSettings.get_setting("application/boot_splash/image")), "the start picture exists")
	_check(roofs >= 40, "gas stations have a roof (%d)" % roofs)
	for sign: int in [23, 37]:  # Banco Maya and Xoox, by their number in tools/osm/places.json.
		_check(signs.has(sign), "parody sign %d is on the map" % sign)
	_check(signs.keys().max() < Toon.SIGN_COUNT + Toon.PLACE_COUNT, "every sign has a picture")
	for info: Dictionary in index.landmarks:
		used[info.id] = true
		_check(not LandmarkModels.solids(info.id).is_empty(), info.id + " is solid")
	# Some only appear in the story.
	var story := StoryGame.load_data()
	for who: String in story.people:
		used[story.people[who].figure] = true
	for item: Dictionary in story.missions:
		for step: Dictionary in item.steps:
			used[step.get("hunter", {}).get("model", "")] = true
	for id in ModelLibrary.all():
		_check(used.has(id) != (id in LandmarkModels.UNPLACED), id + " is on the map, or waits for its place")
	for info: Dictionary in index.landmarks:
		if info.id != "estadio":  # Its ground is the field around it.
			_check(_corners_on_grass(info) == 0, info.id + " stands on concrete, not on grass")
	# Positions from OpenStreetMap, to notice if the projection ever changes.
	for place: Array in [["coyote", 0, 1], ["palacio", 1108, -961], ["catedral", 2949, -1010], ["estadio", 4384, -635], ["mexico_86", 2384, -180]]:
		for info: Dictionary in index.landmarks:
			if info.id == place[0]:
				_check(Vector2(info.x - place[1], info.z - place[2]).length() < 25.0, info.id + " is where OpenStreetMap puts it")
	_check(absf(LandmarkModels.build("coyote").build().get_aabb().end.y - 40.0) < 1.5, "the Coyote is 40 m tall")
	_check(absf(LandmarkModels.build("catedral").build().get_aabb().end.y - 20.0) < 2.0, "the Cathedral is about 20 m tall")
	_test_camellones()


## Corners of a landmark, and of the ground 30 cm around it, that touch the grass of the map.
func _corners_on_grass(info: Dictionary) -> int:
	var pose := Transform3D(Basis(Vector3.UP, info.turn), Vector3(info.x, 0, info.z))
	var grass := {}
	var bad := 0
	for outline in LandmarkModels.solids(info.id):
		var middle := Vector2.ZERO
		for corner in outline:
			middle += corner / outline.size()
		for corner in outline:
			var out := corner + (corner - middle).normalized() * 0.3
			var at := pose * Vector3(out.x, 0, out.y)
			var key := Vector2i(floori(at.x / 250.0), floori(at.z / 250.0))
			if not grass.has(key):
				var path := CityMap.DATA_PATH + "chunk_%d_%d.bin" % [key.x, key.y]
				grass[key] = ChunkData.load_file(path).points("grass") if FileAccess.file_exists(path) else PackedVector3Array()
			var points: PackedVector3Array = grass[key]
			var here := Vector2(at.x - key.x * 250.0, at.z - key.y * 250.0)
			for i in range(0, points.size(), 3):
				# Rounding leaves a few triangles without any area.
				if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).length() < 0.001:
					continue
				if Geometry2D.point_is_inside_triangle(here, Vector2(points[i].x, points[i].z), Vector2(points[i + 1].x, points[i + 1].z), Vector2(points[i + 2].x, points[i + 2].z)):
					bad += 1
					break
	return bad


## Both camellones of López Mateos exist all the way, with openings only at crossings.
func _test_camellones() -> void:
	var trees := []
	for i in range(-3, 3):
		for j in range(-3, 3):
			for row in ChunkData.load_file(CityMap.DATA_PATH + "chunk_%d_%d.bin" % [i, j]).rows("trees"):
				trees.append(Vector2(row[0] + i * 250.0, row[1] + j * 250.0))
	# Points on the central road, from OpenStreetMap way 620117611 to way 860864591.
	for part: Array in [[Vector2(14, -23), Vector2(363, -655)], [Vector2(-25, 41), Vector2(-118, 209)]]:
		var from: Vector2 = part[0]
		var along: Vector2 = (part[1] - from).normalized()
		for side: float in [-1.0, 1.0]:
			var steps := []
			for tree: Vector2 in trees:
				var away := absf((tree - from).dot(along.orthogonal()) * side - 9.5)
				var step := (tree - from).dot(along)
				if away < 4.0 and step > 0.0 and step < from.distance_to(part[1]):
					steps.append(step)
			steps.sort()
			var gap := 0.0
			for i in range(1, steps.size()):
				gap = maxf(gap, steps[i] - steps[i - 1])
			_check(steps.size() > 15 and gap < 40.0, "a camellón of López Mateos is continuous (%d plants, widest opening %.0f m)" % [steps.size(), gap])


## Someone with their back to a house: they may jump over the combi, never into the wall.
func _test_dodging_at_walls(city: CityMap, car: ArcadeVehicle) -> void:
	var crowd := city.crowd
	var space := car.get_world_3d().direct_space_state
	var half := car.spec.collision_size * 0.5
	var tried := 0
	var bad := 0
	for step in 40:
		var at := car.global_position + Vector3(0, 0.7, 0)
		var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.FORWARD.rotated(Vector3.UP, step * 0.5) * 60.0, ArcadeVehicle.LAYER_WALL)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var wall: Vector3 = hit.position
		var out: Vector3 = hit.normal
		if out.dot(at - wall) < 0.0:
			out = -out
		# The vehicle drives along the wall and the person stands in between.
		var person := wall + out * 0.5 - Vector3(0, 0.7, 0)
		var pose := Transform3D(Basis(out.cross(Vector3.UP), Vector3.UP, -out).orthonormalized(), person)
		var along := pose.basis.x
		var turn := Basis(out, Vector3.UP, out.cross(Vector3.UP)).orthonormalized()
		car.global_transform = Transform3D(turn, person + out * (half.x - 0.2) + along * 0.5)
		var local := car.global_transform.affine_inverse() * person
		var leap := crowd._landing(person, local, half, car)
		tried += 1
		var end := person + leap
		var crossed := (end - person).dot(-out) > 0.2
		if crossed or leap.length() < 0.5:
			bad += 1
	_check(tried > 5 and bad == 0, "nobody jumps into a wall (%d of %d)" % [bad, tried])
	await city.get_parent().move_to(city.spawn)
	city.get_parent().set_physics_process(false)


## Sculptures and letters stand on a curb, not on the asphalt.
func _test_small_landmarks(main: Node, city: CityMap) -> void:
	await main.move_to(CityMap.stop_of(city.places()[0]))
	_check(city.trees_near(CityMap.stop_of(city.places()[0]).origin) > 3, "birds find the trees by the Coyote")
	_check(city.landmark_at("catedral") != null and city.landmark_at("nothing") == null, "the bells know where the Cathedral is")
	for place: Dictionary in city.places():
		if not place.id in ["coyote", "letras_neza", "estatua_neza", "mexico_86", "cuauhtemoc", "fuente_neza",
				"cuitlahuac", "hidalgo", "morelos", "sor_juana", "zarco", "antimonumenta", "pulpo", "barquito", "castillito", "cabeza_juarez",
				"estudiantes", "letras_norte", "arbol_fundador", "cristo", "las_torres"]:
			continue
		var pose := Transform3D(Basis(Vector3.UP, place.turn), Vector3(place.x, 0, place.z))
		await main.move_to(CityMap.stop_of(place))
		main.set_physics_process(false)
		await physics_frame
		await physics_frame
		var on_road := 0
		for outline in LandmarkModels.solids(place.id):
			for corner in outline:
				var at := pose * Vector3(corner.x, 0, corner.y)
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at - Vector3.UP, ArcadeVehicle.LAYER_GROUND)
				var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(ray) if main is Node3D else city.get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or (hit.position as Vector3).y < 0.1:
					on_road += 1
		_check(on_road == 0, "%s is not in the road (%d corners)" % [place.id, on_road])


## No person inside a thing and no tree through it, in the busiest part of the map.
func _test_nothing_overlaps() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CityMap.DATA_PATH + "index.json"))
	var things := 0
	var inside := 0
	var bars := 0
	for key: Array in index.chunks:
		if key[0] < -4 or key[0] > 18 or key[1] < -6 or key[1] > 4:
			continue
		var chunk := ChunkData.load_file(CityMap.DATA_PATH + "chunk_%d_%d.bin" % [key[0], key[1]])
		bars += chunk.rows("bars").size()
		var points: Array[Vector2] = []
		for layer: String in ["people", "trees", "poles"]:
			for row in chunk.rows(layer):
				points.append(Vector2(row[0], row[1]))
		for row in chunk.rows("props"):
			var place := Transform2D(-row[2], Vector2(row[0], row[1])).affine_inverse()
			things += 1
			for point in points:
				var local := (place * point).abs()
				if local.x < row[5] * 0.5 and local.y < row[6] * 0.5:
					inside += 1
	_check(things > 1000 and inside == 0, "nothing stands inside something else (%d of %d)" % [inside, things])
	_check(bars > 20, "the campus and the stadium have fences (%d pieces)" % bars)


func _test_city() -> void:
	var main := await _start_game(false)
	if main == null:
		return
	main.set_physics_process(false)
	var city: CityMap = main.get_node("World")
	var car: ArcadeVehicle = main.get_node("Vehicle")
	await _drive(car, 1.0, 0.0)
	_check(car.grounded_wheels == 4, "the combi rests on the avenue")
	_check(city.street_at(car.global_position) == "Avenida Pantitlán", "the street name is known")
	var start := car.global_position
	await _drive(car, 3.0, 1.0)
	_check(car.global_position.length() < start.length() - 20.0, "the start drives toward the Coyote")

	# Cross the whole area and watch the chunks.
	var most := city.loaded_count()
	var walls := 0
	for corner: Vector2 in [Vector2(450, 450), Vector2(-450, 450), Vector2(-450, -450), Vector2(450, -450)]:
		car.freeze = true
		car.place(Transform3D(Basis.IDENTITY, Vector3(corner.x, 20, corner.y)))
		var stop := Time.get_ticks_msec() + 30000
		while not city._update_chunks(car.global_position) and Time.get_ticks_msec() < stop:
			await process_frame
		most = maxi(most, city.loaded_count())
		_check(Time.get_ticks_msec() < stop, "chunks finish loading at %s" % str(corner))
		await physics_frame
		await physics_frame
		var ray := PhysicsRayQueryParameters3D.create(Vector3(corner.x, 5, corner.y), Vector3(corner.x + 40, 5, corner.y), ArcadeVehicle.LAYER_WALL)
		walls += 0 if car.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else 1
		_check(city.potholes.size() < 150, "far potholes are forgotten")
	print("  most chunks at once: %d" % most)
	_check(most <= 16, "old chunks leave the scene")
	_check(walls >= 3, "houses are solid in the corners")
	car.freeze = false

	# Drive straight at people. They must always get out of the way.
	await main.move_to(city.spawn)
	main.set_physics_process(false)
	var crowd := city.crowd
	await create_timer(0.6).timeout
	var shown := crowd.figures.filter(func(f: Crowd.Figure) -> bool: return f.used)
	_check(shown.size() >= 3 and shown.size() <= Crowd.COUNT[2], "people are near the start (%d)" % shown.size())
	var closest := 99.0
	var before := crowd.jumps
	for figure: Crowd.Figure in shown.slice(0, 4):
		figure.walk = 0.0
		figure.home = car.global_position - car.global_basis.z * 24.0
		figure.home.y = 0.0
		figure.away = Vector3.ZERO
		car.steer = 0.0
		car.throttle = 1.0
		var stop := Time.get_ticks_msec() + 2600
		while Time.get_ticks_msec() < stop:
			await process_frame
			var local := car.global_transform.affine_inverse() * figure.node.position
			var half := car.spec.collision_size * 0.5
			if absf(local.z) < half.z:
				closest = minf(closest, absf(local.x) - half.x)
		car.throttle = 0.0
	_check(crowd.jumps > before and closest > 0.2 and closest < 50.0, "people jump out of the way (closest %.2f m)" % closest)

	await _test_dodging_at_walls(city, car)
	await _test_small_landmarks(main, city)
	_test_nothing_overlaps()

	# Jump to a landmark on the other side of town.
	for place: Dictionary in city.places():
		if place.id == "estadio":
			main._set_paused(true)
			main._open_places()
			await main._travel(place)
	main.set_physics_process(false)
	await _drive(car, 1.5, 0.0)
	_check(car.global_position.distance_to(Vector3(4384, 0, -635)) < 250.0 and car.grounded_wheels == 4, "the place menu goes to the stadium")
	_check(city.street_at(car.global_position) == "Avenida General Lázaro Cárdenas", "the street there has its name")
	main._recover()
	main._set_paused(true)
	main._open_viewer()
	main._viewer.show_model(-1)
	_check(main._viewer._name.text == tr("MODEL_LAS_TORRES"), "the model viewer opens and goes around")
	main._close_viewer()
	_check(main._menu.visible and main._world.visible, "the viewer goes back to the menu")
	main._set_paused(false)
	main.queue_free()
	await process_frame


# Fares and traffic --------------------------------------------------------------

func _test_style() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FareGame.DATA_PATH)).style
	var style := StyleMeter.new(rules)
	var banked := []
	style.banked.connect(func(points: int, _tricks: int) -> void: banked.append(points))
	style.add("STYLE_NEAR", 4)
	style.add("STYLE_NEAR", 4)
	_check(style.pot == 12 and style.multiplier() == 2, "the second trick counts double")
	style.tick(float(rules.combo_time) - 0.1, false)
	_check(banked.is_empty(), "the combo waits for the next trick")
	style.tick(5.0, true)
	_check(banked.is_empty(), "a drift keeps the combo alive")
	style.tick(0.2, false)
	_check(banked == [12] and style.chain == 0, "the pot becomes a tip")
	for i in 30:
		style.add("STYLE_NEAR", 1)
	_check(style.multiplier() == int(rules.most), "the multiplier has a limit")
	style.crash()
	style.tick(9.0, false)
	_check(banked.size() == 1 and style.pot == 0, "a crash loses the pot")


func _test_save() -> void:
	var path := "user://test_partida.cfg"
	var before := [SaveGame.money, SaveGame.trips, SaveGame.best_trip]
	SaveGame.money = 1234
	SaveGame.trips = 7
	SaveGame.save_file(path)
	SaveGame.money = 0
	SaveGame.trips = 0
	SaveGame.load_file(path)
	_check(SaveGame.money == 1234 and SaveGame.trips == 7, "money and trips are saved")
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("[partida]\nmoney=\"many\"\ntrips=-4\n")
	broken.close()
	SaveGame.load_file(path)
	_check(SaveGame.money == 1234 and SaveGame.trips == 0, "a damaged save does no harm")
	SaveGame.respeto = {"evolucion": 130}
	SaveGame.garage = ["bicitaxi", "combi", "taxi"]
	SaveGame.vehicle = "taxi"
	SaveGame.postcards = ["coyote"]
	SaveGame.story = ["bici"]
	SaveGame.anger = {"evolucion": 4}
	SaveGame.upgrades = {"bafles": 2, "motor:combi": 1}
	SaveGame.save_file(path)
	SaveGame.anger = {}
	SaveGame.upgrades = {}
	SaveGame.respeto = {}
	SaveGame.garage = []
	SaveGame.vehicle = ""
	SaveGame.postcards = []
	SaveGame.story = []
	SaveGame.load_file(path)
	_check(SaveGame.story == ["bici"], "the story is saved")
	_check(SaveGame.anger == {"evolucion": 4} and SaveGame.upgrades == {"bafles": 2, "motor:combi": 1}, "the workshop and the anger are saved")
	SaveGame.story = []
	_check(SaveGame.respeto == {"evolucion": 130} and SaveGame.garage == ["bicitaxi", "combi", "taxi"]
			and SaveGame.vehicle == "taxi" and SaveGame.postcards == ["coyote"], "respeto, vehicles and postcards are saved")
	broken = FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("[barrio]\nrespeto=[1, 2]\nanger=\"no\"\nupgrades={\"bafles\": \"mil\"}\ngarage={\"a\": 4}\nvehicle=\"cohete\"\npostcards=7\n")
	broken.close()
	SaveGame.load_file(path)
	_check(SaveGame.anger.is_empty() and SaveGame.upgrades.is_empty(), "a damaged save has no parts")
	_check(SaveGame.respeto.is_empty() and SaveGame.garage == ["bicitaxi", "combi"] and SaveGame.vehicle == "combi"
			and SaveGame.postcards.is_empty(), "a damaged save of the barrio does no harm")
	DirAccess.remove_absolute(path)
	SaveGame.money = before[0]
	SaveGame.trips = before[1]
	SaveGame.best_trip = before[2]
	_check(FareHud.thousands(1234567) == "1,234,567" and FareHud.thousands(12) == "12", "money is easy to read")


func _test_speech() -> void:
	for kind: String in ["LINE_HELLO", "LINE_NEAR", "LINE_DRIFT", "LINE_CRASH", "LINE_SHORTCUT", "LINE_HURRY", "LINE_LATE", "LINE_FAST", "LINE_BYE"]:
		_check(Speech.keys(kind).size() >= 3, kind + " has some variety")
	for key in Speech.keys("LINE_HELLO"):
		_check(Speech.spanish(key).contains("%s"), key + " says where to go")
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FareGame.DATA_PATH))
	for kind: String in rules.passengers:
		_check(tr("MODEL_" + kind.to_upper()) != "MODEL_" + kind.to_upper(), kind + " has a name")
		for key in Speech.keys("LINE_HELLO_" + kind.to_upper()):
			_check(Speech.spanish(key).contains("%s"), key + " says where to go")
	for station: Dictionary in Radio.stations():
		var name := Radio.name_key(station.id)
		_check(Speech.spanish(name).contains(" · ") and Speech.spanish(name + "_KIND") != name + "_KIND", name + " has a name, a host and a kind of music")
		_check(Speech.keys(name + "_LINE").size() >= 5, name + ": the host has things to say")
		_check(Speech.keys(name + "_SONG").size() == station.songs.size() and station.songs.size() >= 3, name + ": every song has its announcement")
		for file: String in station.songs + [station.jingle, "tuning"]:
			_check(ResourceLoader.exists(Radio.MUSIC_PATH % file), file + " exists")


func _test_road_graph() -> void:
	var graph := RoadGraph.load_file()
	_check(graph.nodes.size() > 5000, "the street network has its crossings")
	var closed := 0
	for node in graph.nodes.size():
		if graph.ways_from(node).is_empty():
			closed += 1
	_check(closed == 0, "no crossing is a trap")
	# From the Coyote to the Cathedral, following only allowed directions.
	var target := Vector2(2926, -929)
	var trip := graph.trip_to(target)
	var spot := graph.nearest(Vector2(-110, -3))
	var meters := graph.remaining(trip, spot)
	_check(meters > 3000.0 and meters < 7000.0, "the route to the Cathedral is %d m" % meters)
	var route := graph.route_points(trip, spot, meters + 50.0)
	var broken := 0
	for i in range(1, route.size()):
		if route[i].distance_to(route[i - 1]) > 400.0:
			broken += 1
	_check(broken == 0 and route[route.size() - 1].distance_to(target) < 90.0, "the route arrives without jumps")
	for direction: Vector2 in [Vector2(0, -1), Vector2(1, 0)]:
		var colors := {}
		for second in 60:
			colors[RoadGraph.light(direction, second)] = true
			var other := RoadGraph.light(direction.orthogonal(), second)
			if RoadGraph.light(direction, second) == 2 and other == 2:
				colors["both"] = true
		_check(colors.has(0) and colors.has(2) and not colors.has("both"), "the lights change, and never green for both")


## Traffic, passengers, and a careful driver who has to deliver someone in time.
## The engine nearly dies on a careless start, climbs through all the gears, and launches.
func _test_gearbox() -> void:
	var spec := VehicleSpec.load_id("combi")
	_check(spec.gears.size() == spec.gear_pull.size() and is_equal_approx(spec.gears[-1], spec.max_speed), "every gear has a speed and a pull")
	var box := Gearbox.new(spec)
	var heard := {"up": 0, "stall": 0, "launch": 0.0}
	box.shifted.connect(func(up: bool) -> void: heard.up += int(up))
	box.stalled.connect(func() -> void: heard.stall += 1)
	box.launched.connect(func(quality: float) -> void: heard.launch = quality)
	var step := 1.0 / 60.0
	for i in 60:
		box.update(step, 0.0, 0.0, 0.0, true, false)
	_check(absf(box.rpm - Gearbox.IDLE) < 0.05, "the engine idles")
	var speed := 0.0
	var pause := 0
	var highest := 0.0
	for i in 60 * 12:
		var pull := box.update(step, speed, 1.0, 0.0, true, false)
		pause += int(pull == 0.0)
		highest = maxf(highest, box.rpm)
		speed += pull * spec.acceleration * (1.0 - pow(speed / spec.max_speed, 3.0)) * step
	_check(heard.stall == 1, "it coughs once at a careless start")
	_check(heard.up == spec.gears.size() - 1, "it goes through all the gears (%d shifts)" % heard.up)
	_check(pause > 30 and highest > 0.85, "the push pauses at each shift")
	_check(speed > 27.0, "it reaches more than 100 km/h (%.0f)" % (speed * 3.6))
	box.reset()
	for i in 45:
		box.update(step, 0.0, 1.0, 1.0, true, false)
	_check(box.revving and box.rpm > Gearbox.BEST_FROM, "brake and gas rev the engine")
	box.update(step, 0.0, 1.0, 0.0, true, false)
	_check(heard.launch == 1.0 and heard.stall == 1, "letting go of the brake launches without a stall")


## The dial goes through every station, then off, and then to the first one again.
## The vehicles dance on the beat of each song.
func _test_groove(radio: Radio) -> void:
	for station: Dictionary in Radio.stations():
		for song: String in station.songs:
			_check(radio._beats.has(song) and radio._beats[song][0] >= 60 and int(radio._beats[song][1]) in [1, 2, 3], "%s has its beats" % song)
	var beat: Array = radio._beats[radio.current_song().get_file().get_basename()]
	radio._playing_song = true
	radio._music.play()
	radio._heard = 60.0 / float(beat[0]) * float(beat[1]) * 5.0
	_check(absf(radio.groove() - 5.0) < 0.01, "five bounces after five beats (%.2f)" % radio.groove())
	radio.hushed = true
	_check(radio.groove() < 0.0, "nobody dances without music")
	radio.hushed = false


func _test_radio() -> void:
	var was := [GameSettings.radio, GameSettings.station]
	GameSettings.radio = true
	GameSettings.station = "polvareda"
	var radio := Radio.new()
	var heard := []
	var said := []
	radio.tuned.connect(func(id: String) -> void: heard.append(id))
	radio.spoke.connect(func(who: String, _key: String) -> void: said.append(who))
	root.add_child(radio)
	for i in 8:
		Radio.turn_dial()
		radio.apply_settings()
		for frame in 90:
			await process_frame
			if not GameSettings.radio or radio._playing_song:
				break
			# The noise does not end by itself without a sound card.
			radio._music.stop()
		if GameSettings.radio:
			_check(radio._playing_song and radio.current_song().get_file().get_basename() in radio._station.songs, "%s plays one of its songs" % GameSettings.station)
			_check(radio._music.stream.get_length() > 50.0, "%s is a whole song" % radio.current_song())
	_check(heard == ["banqueta", "azotea", "barda", "estrobo", "comadre", "fuelle", "", "polvareda"] or heard == ["banqueta", "azotea", "barda", "estrobo", "comadre", "fuelle", ""], "the dial goes around: %s" % [heard])
	_check(GameSettings.radio and GameSettings.station == "polvareda", "after the silence comes the first station")
	_test_groove(radio)
	radio.queue_free()
	GameSettings.radio = was[0]
	GameSettings.station = was[1]


func _test_voices() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FareGame.DATA_PATH))
	for kind: String in rules.passengers:
		_check(rules.voices.has(kind) and rules.voices[kind][0] in ["hombre", "mujer", "don", "dona"], "%s has a voice" % kind)
	for wish: Dictionary in rules.wishes:
		var key := "WISH_" + str(wish.trick).trim_prefix("STYLE_")
		_check(tr(key) != key, "%s has a text" % key)
	var lines: Array = []
	for station: Dictionary in Radio.stations():
		lines.append_array(Speech.keys(Radio.name_key(station.id) + "_LINE") + Speech.keys(Radio.name_key(station.id) + "_SONG"))
	for key: String in lines:
		_check(ResourceLoader.exists(Radio.VOICE_PATH % key.to_lower()), "the host speaks %s" % key)
	for kind: String in ["NEAR", "DRIFT", "CRASH", "SHORTCUT", "HURRY", "LATE", "FAST", "BYE", "FLY", "HIT", "WISH_DONE"]:
		for key in Speech.keys("LINE_" + kind):
			for voice: String in ["hombre", "mujer", "don", "dona"]:
				_check(ResourceLoader.exists(PassengerVoice.PATH % [key.to_lower(), voice]), "%s in the voice %s" % [key, voice])


## Ramps, things to smash, El Sonido and the dares, all in the real streets.
func _test_madness(main: Node) -> void:
	var car: ArcadeVehicle = main.get_node("Vehicle")
	var fares: FareGame = main.fares
	var ramps: Ramps = main.ramps
	var clutter: Clutter = main.clutter
	var ramp: Ramps.Ramp = null
	# Go near the ramp that is closest to where the test drive ended.
	var here := Vector2(car.global_position.x, car.global_position.z)
	var nearest := Vector2.INF
	for edge in fares.graph.kind.size():
		if ramps.has_ramp(edge):
			var at: Vector2 = ramps.pose_on(edge)[0]
			if at.distance_to(here) < nearest.distance_to(here):
				nearest = at
	await main.move_to(Transform3D(Basis.IDENTITY, Vector3(nearest.x, 0.5, nearest.y + 60.0)))
	main.set_physics_process(false)
	for wait in 60 * 8:
		await physics_frame
		OS.delay_usec(100)
		for one in ramps.ramps:
			if one.edge >= 0:
				ramp = one
		if ramp != null:
			break
	_check(ramp != null, "there is a ramp near the start")
	if ramp != null:
		var graph := fares.graph
		_check(graph.nearest(ramp.at).distance < graph.width[ramp.edge] * 0.5, "the ramp is on the road")
		var facing := Vector3(ramp.facing.x, 0, ramp.facing.y)
		main.traffic.cars.clear()
		car.place(Transform3D(Basis(Vector3.UP, atan2(-facing.x, -facing.z)), Vector3(ramp.at.x, 0.4, ramp.at.y) - facing * 22.0))
		car.steer = 0.0
		car.brake = 0.0
		car.throttle = 1.0
		car.linear_velocity = facing * 21.0
		var air := 0.0
		var highest := 0.0
		for i in 60 * 3:
			await physics_frame
			air = maxf(air, car.air_time)
			highest = maxf(highest, car.global_position.y)
		_check(air > 0.6 and highest > 1.6, "the ramp makes it fly (%.1f s, %.1f m high)" % [air, highest])
		_check(car.global_basis.y.y > 0.7, "it lands on its wheels")
	Engine.time_scale = 1.0
	# Things to smash.
	var item: Clutter.Item = null
	for one in clutter.items:
		if not one.flying and one.at.y < 0.1:
			item = one
			break
	_check(item != null, "there are things to smash (%d)" % clutter.items.size())
	if item != null:
		var broken := [0]
		clutter.smashed.connect(func(_kind: String, _at: Vector3) -> void: broken[0] += 1)
		var spot := fares.graph.nearest(Vector2(item.at.x, item.at.z))
		var way := fares.graph.heading(spot.edge * 2, false)
		var along := Vector3(way.x, 0, way.y)
		car.place(Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.z)), item.at - along * 7.0 + Vector3.UP * 0.3))
		car.linear_velocity = along * 12.0
		for i in 50:
			await physics_frame
		_check(broken[0] > 0 and item.hit, "a bucket flies away")
	# El Sonido.
	fares.sonido.stop()
	fares.sonido.charge = 0.0
	_check(not fares.sonido.start(), "an empty Sonido does not start")
	fares._trick("STYLE_NEAR", 60)
	_check(fares.sonido.charge > 0.5 and fares.sonido.start() and car.boost, "tricks charge it, and it pushes")
	for i in 60 * 7:
		await physics_frame
	_check(not fares.sonido.active and not car.boost, "it ends when it is empty")
	# A dare.
	if not fares.waiting.is_empty() or fares.ride != null:
		if fares.ride == null:
			fares._board(fares.waiting[0])
		fares.time_left = 500.0
		fares.ride.wish = "STYLE_HIT"
		fares.ride.wish_count = 2
		fares.ride.wish_done = 0
		fares._on_bumped(9.0, car.global_position)
		var before := fares.time_left
		fares._on_bumped(9.0, car.global_position)
		_check(fares.ride.wish_done == 2 and fares.time_left > before + 4.0, "a dare gives more time")
		var pot := fares.style.pot
		fares._on_crash(20.0)
		_check(pot > 0 and fares.style.pot == pot, "hitting a car does not lose the combo")
	fares.reset()


func _test_fares() -> void:
	GameSettings.practice = false
	seed(4)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	main.set_physics_process(false)
	var traffic: Traffic = main.traffic
	var fares: FareGame = main.fares
	traffic._rng.seed = 4
	var paid := []
	fares.delivered.connect(func(ride: FareGame.Ride, pay: Dictionary) -> void: paid.append([ride, pay]))
	var money := SaveGame.money
	var bot := BotDriver.new(main)
	var samples := 0
	var off_road := 0
	var touching := 0
	var moving := 0
	for i in 60 * 260:
		await physics_frame
		bot.step(1.0 / 60.0)
		if i % 6 == 0:
			# The streets load in other threads, which need real time.
			OS.delay_usec(300)
		if i % 30 == 0:
			for car in traffic.cars:
				samples += 1
				moving += int(car.speed > 1.0)
				var spot := traffic.graph.nearest(car.at)
				off_road += int(spot.distance > traffic.graph.width[spot.edge] * 0.5 + 1.5)
				for other in traffic.cars:
					if other.get_instance_id() > car.get_instance_id() \
							and Traffic._overlap(other.at - car.at, car.facing, car.model.half, other.facing, other.model.half) != Vector2.ZERO:
						touching += 1
		if paid.size() == 2:
			break
	_check(samples > 500, "there is traffic (%d samples)" % samples)
	_check(moving > samples * 0.6, "traffic moves (%d of %d)" % [moving, samples])
	_check(off_road < samples * 0.03, "traffic stays on the road (%d of %d outside)" % [off_road, samples])
	_check(touching < samples * 0.03, "cars do not drive through each other (%d of %d)" % [touching, samples])
	_check(not paid.is_empty(), "a careful driver delivers a passenger in time")
	var sum := 0
	for pair: Array in paid:
		var pay: Dictionary = pair[1]
		sum += pay.total
		_check(pay.price > 0 and pay.total >= pay.price + pay.speed + pay.style, "the pay adds up: %s" % pay)
	_check(SaveGame.money >= money + sum, "the money arrives in the wallet")
	# An empty clock ends the ride.
	fares.reset()
	_check(fares.ride == null and fares.waiting.is_empty(), "a jump to another place starts again")
	for i in 60 * 20:
		await physics_frame
		OS.delay_usec(50)
		if not fares.waiting.is_empty():
			break
	_check(not fares.waiting.is_empty(), "new people wait")
	if not fares.waiting.is_empty():
		fares._board(fares.waiting[0])
		fares.streak = 5
		fares.time_left = 0.01
		for i in 5:
			await physics_frame
		_check(fares.ride == null and fares.streak == 0, "too late: the passenger gets off and the streak ends")
	await _test_madness(main)
	_test_tips(main)
	_test_menu_fits(main)
	main.queue_free()
	await process_frame


## The 3D resolution only goes down when that makes the phone faster.
func _test_pacer() -> void:
	var pacer := FramePacer.new()
	root.add_child(pacer)
	var best := GameSettings.resolution()
	for saves: float in [0.0, 0.2]:
		pacer.apply_settings()
		pacer.fps = 40.0
		for look in 12:
			var sharp := root.scaling_3d_scale > best - 0.01
			pacer.fps = 40.0 if sharp else 40.0 / (1.0 - saves)
			pacer._adapt()
			if look > 5 and pacer._tries.is_empty():
				break
		if saves == 0.0:
			_check(is_equal_approx(pacer.scale, best), "the picture stays sharp when fewer pixels do not help")
			_check(is_equal_approx(root.scaling_3d_scale, best), "a useless try goes back to the sharp picture")
		else:
			_check(pacer.scale < best, "fewer pixels when they help")
	GameSettings.apply(self)
	pacer.queue_free()


## Milestone 4: one connected city, streets that are always ready, the map and the phone test.
func _test_whole_city() -> void:
	GameSettings.practice = false
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	main.set_physics_process(false)
	var graph: RoadGraph = main.fares.graph
	var city: CityMap = main._world
	var car: ArcadeVehicle = main._vehicle
	var parts := {}
	for number in graph.part:
		parts[number] = true
	_check(parts.size() == 1, "every street of Neza connects to every other (%d networks)" % parts.size())
	# From the Coyote to the far north and back, by the rules of the road.
	for ends: Array in [[Vector2(-110, -3), Vector2(-2375, -9875)], [Vector2(-2375, -9875), Vector2(-110, -3)]]:
		var trip := graph.trip_to(ends[1])
		var meters := graph.remaining(trip, graph.nearest(ends[0]))
		_check(meters > 9000.0 and meters < 22000.0, "a legal route joins north and south (%.1f km)" % (meters / 1000.0))
		var route := graph.route_points(trip, graph.nearest(ends[0]), 40000.0)
		_check(route[route.size() - 1].distance_to(ends[1]) < 90.0, "the route arrives")
		var missing := 0
		for point in route:
			missing += int(not city._known.has(CityMap._key(Vector3(point.x, 0, point.y))))
		_check(missing == 0, "the whole route is inside the map (%d points outside)" % missing)

	# A slow phone at full turbo speed through the heaviest part of the city.
	var from := Vector2(3625, 1375)
	var way := Vector2(-0.43, -0.9).normalized()
	await main.move_to(Transform3D(Basis.IDENTITY, Vector3(from.x, 0.5, from.y)))
	car.freeze = true
	car.process_mode = Node.PROCESS_MODE_DISABLED
	city.set_process(false)
	main.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var speed := 44.0
	var least := 999.0
	for i in 20 * 14:
		var at := from + way * speed * i / 20.0
		car.global_position = Vector3(at.x, 0.5, at.y)
		car.linear_velocity = Vector3(way.x, 0, way.y) * speed
		var ahead := car.global_position + Vector3(way.x, 0, way.y) * CityMap.LOOK_AHEAD
		city._update_chunks(car.global_position, false, ahead, CityMap.PIECES_MOST)
		least = minf(least, city.street_ahead(car.global_position, Vector3(way.x, 0, way.y)))
		OS.delay_msec(50)
	_check(least >= 200.0, "at 158 km/h and 20 FPS the streets are ready (%d m ahead)" % roundi(least))
	city.set_process(true)
	car.process_mode = Node.PROCESS_MODE_INHERIT
	car.freeze = false
	main.traffic.process_mode = Node.PROCESS_MODE_INHERIT

	# From 80 km/h on, the camera sees the street over the speakers.
	var camera: ChaseCamera = main._camera
	await main.move_to(city.spawn)
	var facing := -car.global_basis.z
	for i in 150:
		await physics_frame
		car.linear_velocity = facing * 23.0
	var eye := camera.global_position - car.global_position
	var back := Vector2(eye.x, eye.z).length()
	# The speakers end 2.95 m over the street.
	var hidden := back * 2.95 / maxf(eye.y - 2.95, 0.01)
	_check(hidden < 14.0, "the speakers hide only the first %.0f m of the street" % hidden)
	var horizon := camera.unproject_position(car.global_position + facing * 900.0).y / camera.get_viewport().get_visible_rect().size.y
	_check(horizon > 0.25 and horizon < 0.45, "the horizon is on the upper half of the screen (%.2f)" % horizon)

	# The map screen.
	main._open_map()
	var map: MapScreen = main._map
	_check(map != null and paused, "the map opens and the game waits")
	while map._task >= 0:
		await process_frame
	_check(map._streets.size() == MapScreen.LAYERS.size() + 1, "the map draws the streets and the tianguis")
	_check(map._colonias.texture != null, "the map paints the colonias")
	var segments := 0
	for mesh in MapScreen._meshes:
		segments += (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 6
	var wanted := 0
	for many in graph.count:
		wanted += many - 1
	_check(segments == wanted, "every street is on the map (%d of %d)" % [segments, wanted])
	map.size = Vector2(1600, 720)
	var place: Dictionary = city.places()[3]
	map.zoom = 0.4
	map.middle = Vector2(place.x, place.z)
	map._update_view()
	var fixed := map.to_map(Vector2(300, 200))
	map._zoom_at(Vector2(300, 200), 1.5)
	_check(map.to_map(Vector2(300, 200)).distance_to(fixed) < 0.5, "the map zooms around the finger")
	map._tap(map.to_screen(Vector2(place.x, place.z)))
	_check(map.picked.get("id", "") == place.id, "a tap picks a landmark")
	map.show_everything()
	_check(Rect2(Vector2.ZERO, map.size).encloses(Rect2(map.to_screen(map._land_low), (map._land_high - map._land_low) * map.zoom)), "all of Neza fits on the screen")
	main._close_map()
	_check(not paused, "the game goes on after the map")

	# The phone test, only a second for each place.
	main.set_physics_process(true)
	main.test_seconds = 1.0
	main._start_test()
	while main._results == null:
		await process_frame
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PhoneTest.PATH))
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(PhoneTest.SAVED))
	_check(saved is Dictionary and saved.results.size() == plan.places.size(), "the phone test visits every place")
	for result: Dictionary in saved.results:
		_check(result.place != "" and result.memory > 0, "numbers for %s" % result.place)
	main._close_results()
	main._set_paused(false)
	_check(main._test == null and not paused, "the game goes on after the phone test")
	main.queue_free()
	await process_frame


func _test_calendar() -> void:
	var day := Calendar.today()
	for i in 7:
		Calendar.set_day(i)
		_check(tr(Calendar.name_key()) != Calendar.name_key(), "day %d has a name" % i)
	Calendar.set_day(7)
	_check(Calendar.today() == 0, "Sunday comes after Saturday")
	Calendar.set_day(day)


func _test_vehicles() -> void:
	var price := -1
	for id: String in VehicleSpec.IDS:
		var spec := VehicleSpec.load_id(id)
		_check(spec.id == id and tr(spec.name_key) != spec.name_key, id + " has a name")
		_check(tr("GARAGE_" + id.to_upper()) != "GARAGE_" + id.to_upper(), id + " has a description")
		_check(VehicleModels.WHEELS.has(spec.model), id + " has wheels")
		_check(spec.gears.size() == spec.gear_pull.size() and is_equal_approx(spec.gears[-1], spec.max_speed), id + " reaches its top speed")
		var size := VehicleModels.player_body(spec.model).build().get_aabb().size
		_check(absf(size.x - spec.collision_size.x) < 0.75 and absf(size.z - spec.collision_size.z) < 0.9,
				"%s is as big as it looks (%s, %s)" % [id, size, spec.collision_size])
		var row: Array = VehicleModels.WHEELS[spec.model][0]
		_check(is_equal_approx(row[2], spec.wheel_radius), id + " rolls on wheels of the right size")
		if id in ["bicitaxi", "combi"]:
			_check(spec.price == 0 and spec.stars == 0, id + " is there from the start")
		else:
			_check(spec.price > price and spec.stars > 0, id + " has to be earned")
			price = spec.price


func _test_colonias() -> void:
	var colonias := Colonias.load_file()
	_check(colonias.all.size() == 60, "60 colonias")
	var ids := {}
	var strange := 0
	for i in colonias.all.size():
		ids[colonias.all[i].id] = true
		strange += int(colonias.at(colonias.all[i].middle) != i)
	_check(ids.size() == colonias.all.size(), "every colonia has its own id")
	_check(strange <= 3, "names stand inside their colonia (%d do not)" % strange)
	_check(colonias.at(Vector2(90000, 0)) == -1 and colonias.at(Vector2(-90000, -90000)) == -1, "far away there is no colonia")
	_check(colonias.at(Vector2(0, 0)) >= 0, "the Coyote is in a colonia")
	_check(colonias.find("nowhere") == -1, "an unknown colonia is not found")
	# Points and stars.
	var before := SaveGame.respeto
	SaveGame.respeto = {}
	var respeto := Respeto.new()
	var up := []
	respeto.ranked.connect(func(_colonia: int, rank: int) -> void: up.append(rank))
	respeto.gain(2, -50)
	_check(respeto.points(2) == 0, "respeto does not go below zero")
	respeto.gain(2, 39)
	_check(respeto.rank(2) == 0 and respeto.pay_factor(2) == 1.0, "39 points are not a star yet")
	respeto.gain(2, 100)
	_check(respeto.rank(2) == 2 and up == [2] and respeto.stars() == 2, "139 points are two stars")
	respeto.gain(2, -500)
	_check(respeto.points(2) == 120 and respeto.rank(2) == 2, "a star is never lost")
	_check(respeto.progress(2) == 0.0 and respeto.pay_factor(2) > 1.1 and respeto.price_factor(2) < 0.95, "stars pay")
	respeto.gain(2, 5000)
	_check(respeto.rank(2) == 4 and respeto.progress(2) == 1.0, "four stars are the most")
	respeto.gain(-1, 50)
	_check(respeto.stars() == 4, "outside the colonias there is nothing to earn")
	respeto.free()
	SaveGame.respeto = before


func _test_postcard_texts() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CityMap.DATA_PATH + "index.json"))
	for place: Dictionary in index.landmarks:
		var key := "POSTCARD_" + str(place.id).to_upper()
		_check(tr(key) != key, "%s has a fact" % place.id)
	for key in Speech.keys("LINE_TIANGUIS"):
		for voice: String in ["hombre", "mujer", "don", "dona"]:
			_check(ResourceLoader.exists(MarketVoice.PATH % [key.to_lower(), voice]), "%s is recorded (%s)" % [key, voice])


func _test_markets() -> void:
	var graph := RoadGraph.load_file()
	var markets := Tianguis.load_markets()
	_check(markets.size() == 60, "60 tianguis")
	var days := {}
	for market in markets:
		days[market.day] = days.get(market.day, 0) + 1
		_check(not market.edges.is_empty(), market.name + " has a street")
		var far := 0.0
		for edge in market.edges:
			_check(edge >= 0 and edge < graph.kind.size(), "%s: street %d exists" % [market.name, edge])
			far = maxf(far, graph.nodes[graph.from[edge]].distance_to(market.at))
		_check(far < 2400.0, "%s is in one place" % market.name)
	_check(days.size() == 7, "there is a tianguis every day")
	# Routes go around, but only when it is not much longer.
	var market := markets[0]
	var edge := market.edges[market.edges.size() / 2]
	var trip := graph.trip_to(graph.nodes[graph.from[edge]])
	var spot := graph.nearest(graph.nodes[graph.to[edge]])
	var open := graph.remaining(trip, spot)
	graph.set_closed(Array(market.edges))
	var around := graph.remaining(graph.trip_to(graph.nodes[graph.from[edge]]), spot)
	_check(around > open and around <= open * RoadGraph.CLOSED_EFFORT + 1.0, "a tianguis makes the way longer (%d to %d m)" % [open, around])
	graph.set_closed([])
	_check(is_equal_approx(graph.remaining(graph.trip_to(graph.nodes[graph.from[edge]]), spot), open), "the next day the street is open again")


func _pose_on(graph: RoadGraph, edge: int, part: float) -> Transform3D:
	var pose := Clutter._along(graph.line_of(edge * 2), graph.length[edge] * part)
	return Transform3D(Basis(Vector3.UP, atan2(-pose[1].x, -pose[1].y)), Vector3(pose[0].x, 0.4, pose[0].y))


func _longest(graph: RoadGraph, market: Tianguis.Market) -> int:
	var best := market.edges[0]
	for edge in market.edges:
		if graph.length[edge] > graph.length[best] and graph.width[edge] > 6.0:
			best = edge
	return best


## Cars must not go through each other, and not through cones either. The streets of the second
## place are so narrow that both directions share one lane.
func _test_room() -> void:
	GameSettings.practice = false
	seed(3)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	var traffic: Traffic = main.traffic
	var graph: RoadGraph = main.fares.graph
	var clutter: Clutter = main.clutter
	traffic._rng.seed = 3
	var together := 0
	var through := 0
	var stuck := 0
	var looks := 0
	var driven := 0.0
	for place: Vector2 in [Vector2(2200, -2400), Vector2(600, 900), Vector2(1200, -900)]:
		var spot := graph.nearest(place, 300.0)
		await main.move_to(Transform3D(Basis(Vector3.UP, atan2(-spot.direction.x, -spot.direction.y)), Vector3(spot.point.x, 0.5, spot.point.y)))
		main.set_physics_process(false)
		# Above the street, so that it is not in the way.
		main._vehicle.freeze = true
		main._vehicle.global_position.y = 6.0
		for i in 60 * 40:
			await physics_frame
			if i % 6 != 0:
				continue
			for a in traffic.cars.size():
				var car := traffic.cars[a]
				if car.dazed > 0.0:
					continue
				looks += 1
				driven += car.speed
				if car.stuck > 4.0:
					stuck += 1
				for b in range(a + 1, traffic.cars.size()):
					var other := traffic.cars[b]
					if car.at.distance_squared_to(other.at) < 100.0 and Traffic._overlap(other.at - car.at, car.facing, car.model.half, other.facing, other.model.half).length() > 0.15:
						together += 1
				for item in clutter.items:
					var away := Vector2(item.at.x, item.at.z) - car.at
					if not item.flying and absf(away.dot(car.facing)) < car.model.half.y and absf(away.cross(car.facing)) < car.model.half.x:
						through += 1
	_check(looks > 3000, "there is traffic to look at (%d)" % looks)
	# A tenth of a second is one look. Before 0.15.0 there were 54 and 83.
	_check(together <= 5, "cars do not go through each other (%d of %d looks)" % [together, looks])
	_check(through <= 8, "cars do not go through cones (%d of %d looks)" % [through, looks])
	_check(stuck < looks * 0.05, "nobody waits forever (%d of %d looks)" % [stuck, looks])
	_check(driven / looks > 5.0, "the traffic flows (%.1f m/s)" % (driven / looks))
	await _test_nose_to_nose(main)
	# The cars dance to the radio of the player, but only on the spot: they stay in their lane.
	main.set_process(false)
	var dancer := traffic.cars[0]
	dancer.at = Vector2(main._vehicle.global_position.x, main._vehicle.global_position.z)
	traffic.groove = 3.5
	traffic._show(dancer)
	var up := dancer.node.global_position.y
	traffic.groove = 4.0
	traffic._show(dancer)
	_check(up > dancer.node.global_position.y + 0.02, "the cars bounce to the beat")
	main.queue_free()
	await process_frame


## Two cars that stand nose to nose in a street with one lane for both directions get past each
## other. They used to wait forever, and the player behind them too.
func _test_nose_to_nose(main: Node) -> void:
	var traffic: Traffic = main.traffic
	var graph: RoadGraph = main.fares.graph
	var here := Vector2(main._vehicle.global_position.x, main._vehicle.global_position.z)
	var streets: Array[int] = []
	for edge in graph.length.size():
		var line := graph.line_of(edge * 2)
		if graph.is_shared(edge) and line.size() == 2 and graph.length[edge] > 60.0 and line[0].distance_to(here) < 900.0:
			streets.append(edge)
	var passed := 0
	var touching := 0
	var tried := mini(12, streets.size())
	for i in tried:
		var line := graph.line_of(streets[i * streets.size() / tried] * 2)
		var course := line[0].direction_to(line[1])
		var spot := graph.nearest(line[0].lerp(line[1], 0.5))
		for car in traffic.cars.duplicate():
			traffic._remove(car)
		var one := traffic.add_guest("taxi", spot, graph.trip_to(line[1] - course * 4.0), 1.0, false)
		var two := traffic.add_guest("microbus", spot, graph.trip_to(line[0] + course * 4.0), 1.0, i % 2 == 0)
		# They stand already, with a meter between them.
		one.at = line[0].lerp(line[1], 0.5) - course * (one.model.half.y + 0.5)
		two.at = line[0].lerp(line[1], 0.5) + course * (two.model.half.y + 0.5)
		for k in 60 * 12:
			await physics_frame
			if Traffic._overlap(two.at - one.at, one.facing, one.model.half, two.facing, two.model.half).length() > 0.25:
				touching += 1
			if (two.at - one.at).dot(course) < -3.0:
				passed += 1
				break
	_check(tried == 12 and passed == tried, "nose to nose in a narrow street, both get past (%d of %d)" % [passed, tried])
	_check(touching <= 3, "and not through each other (%d frames)" % touching)
	traffic.refill()


func _test_barrio() -> void:
	GameSettings.practice = false
	seed(4)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	main.set_physics_process(false)
	var car: ArcadeVehicle = main._vehicle
	var fares: FareGame = main.fares
	var tianguis: Tianguis = main.tianguis
	var graph := fares.graph
	SaveGame.respeto = {}
	SaveGame.garage = ["bicitaxi", "combi"]
	SaveGame.vehicle = "combi"
	SaveGame.money = 0
	SaveGame.postcards = []
	# A market of today: stalls, people, nobody else drives there, and there is room in the middle.
	var market := tianguis.today()[2]
	var edge := _longest(graph, market)
	await main.move_to(_pose_on(graph, edge, 0.12))
	for i in 70:
		await physics_frame
	_check(tianguis.here == market.name, "the player is in the tianguis (%s)" % tianguis.here)
	_check(tianguis._close.size() >= 8, "there are stalls (%d)" % tianguis._close.size())
	_check(main._world.crowd.crowded, "there are more people")
	var wrecked := [0]
	tianguis.wrecked.connect(func(_at: Vector3) -> void: wrecked[0] += 1)
	var start := car.global_position
	car.throttle = 0.5
	var goal := _pose_on(graph, edge, 0.9).origin
	for i in 60 * 20:
		await physics_frame
		var local := car.global_transform.affine_inverse() * _pose_on(graph, edge, clampf(0.12 + (car.global_position.distance_to(start) + 9.0) / graph.length[edge], 0.0, 0.98)).origin
		car.steer = clampf(local.x * 0.25, -1.0, 1.0)
		if car.global_position.distance_to(goal) < 8.0:
			break
	_check(car.global_position.distance_to(goal) < 8.0, "one can drive through the middle (%d m left)" % car.global_position.distance_to(goal))
	_check(wrecked[0] == 0, "without touching a stall (%d)" % wrecked[0])
	var inside := 0
	for other in main.traffic.cars:
		inside += graph.closed[other.way / 2]
	_check(inside <= 1, "the traffic goes around (%d cars inside)" % inside)
	car.throttle = 0.0
	# Into a stall: it flies, and people remember.
	main.respeto.here = main.respeto.at(car.global_position)
	main.respeto.gain(main.respeto.here, 30)
	var points: int = main.respeto.points(main.respeto.here)
	var target: Tianguis.Stall = null
	for stall in tianguis._close:
		if not stall.hit and (target == null or stall.at.distance_to(car.global_position) < target.at.distance_to(car.global_position)):
			target = stall
	_check(target != null, "a stall to hit")
	if target != null:
		car.global_position = target.at + Vector3(0, 0.4, 0) - target.basis * Vector3(0, 0, -2.6)
		car.linear_velocity = target.basis * Vector3(0, 0, -6)
		for i in 20:
			await physics_frame
		_check(wrecked[0] > 0 and target.hit, "a stall flies away")
		_check(main.respeto.points(main.respeto.here) < points, "and that costs respeto")
	# Another day: the stalls are gone and the street is open.
	Calendar.set_day(2)
	main._set_paused(true)
	await main._set_paused(false)
	for i in 60:
		await physics_frame
	_check(graph.closed[edge] == int(tianguis._today.has(edge)) and tianguis.today().all(func(m: Tianguis.Market) -> bool: return m.day == 2), "Tuesday has other tianguis")
	_check(tianguis.here != market.name, "the stalls of Monday are gone")
	_check(main._world.is_settled(Vector2(car.global_position.x, car.global_position.z)) and car.grounded_wheels == 4, "the city is there again")
	Calendar.set_day(1)
	# Nobody waits with a mission around here.
	for item: Dictionary in main.story.data.missions:
		SaveGame.story.append(item.id)
	main.story._choose_next()
	# All the vehicles, in the same place.
	for id: String in VehicleSpec.IDS:
		main._drive(id)
		await main.move_to(main._world.spawn)
		for i in 60:
			await physics_frame
		_check(car.spec.id == id and car.grounded_wheels == 4 and car.global_basis.y.y > 0.97, id + " stands on its wheels")
		var visual: VehicleVisual = main._visual
		var lowest := INF
		for i in visual._wheels.size():
			lowest = minf(lowest, visual._wheels[i].global_position.y - visual._rows[i][2])
		_check(absf(lowest) < 0.12, "%s: the wheels touch the street (%.2f)" % [id, lowest])
		car.throttle = 1.0
		var top := 0.0
		for i in 60 * 5:
			await physics_frame
			top = maxf(top, car.forward_speed)
		_check(top > minf(car.spec.max_speed * 0.55, 13.0), "%s gets going (%.1f m/s)" % [id, top])
		car.throttle = 0.0
	# A borrowed vehicle goes back.
	main._drive("microbus")
	main.trial = 0.05
	main.set_physics_process(true)
	for i in 20:
		await physics_frame
	_check(car.spec.id == "combi", "a borrowed vehicle goes back")
	SaveGame.story = []
	main.set_physics_process(false)
	# The garage: too expensive first, then not.
	main._set_paused(true)
	main._open_garage()
	var garage: GarageMenu = main._garage
	garage.pick("mototaxi")
	garage._act()
	_check(not "mototaxi" in SaveGame.garage and main._garage != null, "without money there is no mototaxi")
	SaveGame.money = 5000
	SaveGame.respeto = {"evolucion": 150}
	garage.pick("mototaxi")
	garage._act()
	await process_frame
	_check("mototaxi" in SaveGame.garage and SaveGame.money == 5000 - VehicleSpec.load_id("mototaxi").price and car.spec.id == "mototaxi", "a mototaxi is bought")
	# Postcards.
	var place: Dictionary = main._world.places()[12]
	await main.move_to(CityMap.stop_of(place), true)
	for i in 60:
		await physics_frame
	_check(not place.id in SaveGame.postcards, "a jump does not earn a postcard")
	await main.move_to(main._world.spawn)
	for i in 60:
		await physics_frame
	var money := SaveGame.money
	await main.move_to(CityMap.stop_of(place))
	for i in 60:
		await physics_frame
	_check(place.id in SaveGame.postcards and SaveGame.money >= money, "a visit does")
	Calendar.set_day(1)
	main.queue_free()
	await process_frame


## Every line of the story has a text in both languages and a voice, and every place is a real corner.
func _test_story_data() -> void:
	var data := StoryGame.load_data()
	var graph := RoadGraph.load_file()
	var known := func(key: String) -> bool: return Speech.spanish(key) != key
	for who: String in data.people:
		_check(known.call("STORY_WHO_" + who.to_upper()), who + " has a name")
		_check(known.call("MODEL_" + (data.people[who].figure as String).to_upper()), who + " has a figure")
	for id: String in data.places:
		var at := Vector2(data.places[id][0], data.places[id][1])
		var near := graph.stops_near(at, 90.0)
		_check(not near.is_empty(), "%s is on a corner" % id)
	for item: Dictionary in data.missions:
		var lines: Array = item.intro + item.outro + [item.lose]
		for part: String in ["_TITLE", "_ABOUT"]:
			_check(known.call("STORY_" + (item.id as String).to_upper() + part), item.id + part)
		_check(item.vehicle in VehicleSpec.IDS and data.places.has(item.at) and data.people.has(item.giver), item.id + " can start")
		for step: Dictionary in item.steps:
			lines += step.get("lines", []) + step.get("shouts", [])
			_check(known.call(step.goal), step.goal + " has a text")
			_check((step.get("places", []) as Array).all(func(name: String) -> bool: return data.places.has(name)), step.goal + " has its places")
			_check(step.get("riders", []).is_empty() and step.kind not in ["race", "gather"] or data.seats.has(item.vehicle), step.goal + " has seats")
		for line: Array in lines:
			_check(data.people.has(line[0]) and known.call(line[1]), "%s has a speaker and a text" % line[1])
			_check(ResourceLoader.exists(StoryGame.VOICE_PATH % [(line[1] as String).to_lower(), data.people[line[0]].voice[0]]), "%s has a voice" % line[1])


## What is new in act 3: a mission that is only tried, a street for the story, and the dance.
func _test_baile(main: Node) -> void:
	var story: StoryGame = main.story
	var baile := story.baile
	var car: ArcadeVehicle = main._vehicle
	var street := Baile.edge_of(main.fares.graph)
	_check(main.fares.graph.name_of(main.fares.graph.street[street]) == "Calle Monumento a la Revolución", "the baile has its street")
	_check(baile.level == 0 and baile._parts.is_empty(), "an ordinary day has no stage")
	_check(not story.is_open(story.find("baile")), "the baile is still closed")
	var saved := SaveGame.story.duplicate()
	var money := SaveGame.money
	await main._start_mission("baile", true)
	main.set_physics_process(false)
	_check(baile.level == 4 and baile.friends.size() >= 5 and baile.friends[0].id in ["evolucion", "benito_juarez", "maravillas"], "the colonias that know the player come to the baile (%s)" % ", ".join(baile.friends.map(func(one: Colonias.Colonia) -> String: return one.id)))
	var behind := baile.global_transform * Vector3(0, 0, -25)
	var front := story.place("stage").at
	var way: float = main.fares.graph.remaining(main.fares.graph.trip_to(Vector2(front.x, front.z)), main.fares.graph.nearest(Vector2(behind.x, behind.z)))
	_check(way > 150.0 and way < 5000.0, "the way to the baile goes around the stage (%.0f m)" % way)
	for i in 60 * 40:
		await physics_frame
		story._hud.be_quiet()
		story._queue.clear()
		if story.state == StoryGame.State.STEP:
			break
	# A car that only crosses at the corner is up to 2 m inside.
	var inside := 0.0
	for other: Traffic.Car in main.traffic.cars:
		var spot: RoadGraph.Spot = main.fares.graph.nearest(other.at)
		if not other.guest and spot.edge == street:
			inside = maxf(inside, minf(spot.along, main.fares.graph.length[street] - spot.along))
	_check(inside < 6.0, "no traffic on the street of the baile (%.1f m inside)" % inside)
	for i in 3:
		story._pick_up(story._left[0])
		await physics_frame
	_check(story.step_number == 1 and story._friends.size() == 3 and story._friends.all(func(friend: Array) -> bool: return friend[3]), "three friends join the caravan")
	for i in 60 * 6:
		await physics_frame
	_check(story._friends.filter(func(friend: Array) -> bool: return friend[0] != null).size() >= 2, "and drive with the player")
	story._next_step()
	_check(baile.dancing and car.freeze and story._friends.is_empty() and main.radio.hushed, "the combi goes up on the stage")
	# Nobody touches a button.
	for i in 60 * 60:
		await physics_frame
		if not baile.dancing:
			break
	_check(story.reason == "STORY_FAIL_QUIET" and baile.time > 12.0, "without music the people go home (after %.0f s)" % baile.time)
	story.abandon()
	await physics_frame
	_check(not car.freeze and not main.radio.hushed and baile.level == 0 and main.get_viewport().get_camera_3d() == main._camera, "and the player drives again")
	_check(SaveGame.story == saved and SaveGame.money == money, "trying a mission saves nothing")
	# The notes: right on the beat, a bit late, and the wrong button.
	baile.start_dance()
	baile.set_process(false)
	var note := baile.notes[0]
	baile.time = note.at + 0.02
	_check(baile.press((note.lane + 1) % 3) <= 0 and note.grade == -1, "the wrong button hits nothing")
	_check(baile.press(note.lane) == 2 and baile.combo == 1, "right on the beat")
	note = baile.notes[1]
	baile.time = note.at + 0.2
	_check(baile.press(note.lane) == 1, "a bit late still counts")
	baile.set_process(true)
	story.abandon()
	baile.close()
	_check(absf(baile._song.stream.get_length() - baile._end) < 4.0, "the notes are as long as the song")
	for colonia: Colonias.Colonia in main.respeto.colonias.all:
		_check(ResourceLoader.exists(Baile.CHEER_PATH % colonia.id), "a greeting for " + colonia.name)


## What is new in act 2: the signs, the tow trucks and the man who wants to be first.
func _test_crew(main: Node) -> void:
	var story: StoryGame = main.story
	var car: ArcadeVehicle = main._vehicle
	var begin := func(id: String) -> void:
		await main._start_mission(id)
		main.set_physics_process(false)
		story._hud.be_quiet()
		story._queue.clear()
		for i in 60 * 30:
			await physics_frame
			if story.state == StoryGame.State.STEP:
				return
			story._hud.be_quiet()
			story._queue.clear()
	await begin.call("rotulos")
	_check(story._left.size() == 6 and story._left.all(func(goal: StoryGame.Place) -> bool: return goal.board != null), "six gray signs wait")
	var first: StoryGame.Place = story._left[0]
	car.freeze = true
	car.global_position = FareGame._ring_of(first.at, first.turn) + Vector3.UP * 0.4
	for i in 60 * 5:
		await physics_frame
		if story.count == 1:
			break
	_check(story.count == 1 and story._painted == [first] and not first in story._left, "stopping next to a sign paints it")
	_check(story._guest_goal == first or story._painted.has(story._guest_goal), "the gray truck goes for the color")
	story._guest_goal = first
	var ring := FareGame._ring_of(first.at, first.turn)
	car.global_position += Vector3(30, 0, 30)
	story._guest.at = Vector2(ring.x, ring.z)
	for i in 60 * 4:
		await physics_frame
		story._guest.at = Vector2(ring.x, ring.z)
		if story.count == 0:
			break
	_check(story.count == 0 and first in story._left and story._painted.is_empty(), "and paints it gray again")
	car.freeze = false
	story.abandon()
	await process_frame
	_check(first.board == null and story._guest == null, "nothing stays on the sidewalk")
	await begin.call("grua")
	_check(story._hunters.size() == 1 and story.load.riders() == 1, "the tow truck is on its way")
	car.freeze = true
	for i in 60 * 60:
		await physics_frame
		if story.state != StoryGame.State.STEP:
			break
	car.freeze = false
	_check(story.reason == "STORY_FAIL_TOWED" and story._hunters.is_empty(), "whoever stands still gets towed (%s)" % story.reason)
	story.abandon()
	await begin.call("arrancones")
	_check(story._guest != null and car.spec.id == "taxi", "El Veloz is at the start")
	story._guest.at = Vector2(story._target.at.x, story._target.at.z)
	for i in 3:
		await physics_frame
	_check(story.reason == "STORY_FAIL_BEATEN", "whoever arrives second loses")
	story.abandon()
	for id: String in ["rotulos", "grua", "arrancones"]:
		_check(not id in SaveGame.story, id + " was not won")


## A driver with the controls of the player plays the missions.
func _test_story(ids: Array, part: int) -> void:
	var first := part == 1
	GameSettings.practice = false
	seed(4)
	SaveGame.story = []
	SaveGame.trips = 0
	SaveGame.money = 0
	SaveGame.respeto = {}
	SaveGame.garage = ["bicitaxi", "combi"]
	SaveGame.vehicle = "combi"
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	main.set_physics_process(false)
	var story: StoryGame = main.story
	var fares: FareGame = main.fares
	var car: ArcadeVehicle = main._vehicle
	if first:
		_check(story.next.id == "bici" and fares.beacon.distance_to(car.global_position) < 90.0, "the story starts around the corner")
		_check(not story.is_open(story.find("gas")), "the chapters come one after the other")
		# Nobody has to choose it from a menu.
		await main.move_to(story.pose_at(story.giver))
		for i in 60 * 10:
			await physics_frame
			var ring := FareGame._ring_of(story.giver.at, story.giver.turn) if story.giver != null else car.global_position
			car.throttle = 0.35 if ring.distance_to(car.global_position) > 5.0 else 0.0
			if story.is_active():
				break
		_check(story.is_active() and story.mission.id == "bici" and car.spec.id == "bicitaxi", "stopping next to Don Chema starts the first mission")
		_check(fares.on_mission and fares.waiting.is_empty(), "nobody else asks for a ride")
		# Too late.
		for i in 60 * 40:
			await physics_frame
			if story.state == StoryGame.State.STEP:
				break
		_check(story.state == StoryGame.State.STEP and story.clock > 20.0 and story.load.riders() == 1, "Doña Cuca gets in and the clock runs")
		story.clock = 0.01
		for i in 60 * 15:
			await physics_frame
			if main._card != null:
				break
		_check(main._card != null and story.reason == "STORY_FAIL_LATE" and SaveGame.story.is_empty(), "too late: a card, and nothing is won")
		if main._card != null:
			main._close_card()
		_check(not story.is_active() and not fares.on_mission and story.load.riders() == 0, "after the card life goes on")
		# A cake that takes too many hits.
		await main._start_mission("pastel")
		main.set_physics_process(false)
		for i in 60 * 30:
			await physics_frame
			if story.state == StoryGame.State.STEP:
				break
		story._next_step()
		car.crashed.emit(12.0)
		_check(story.meter < 0.8 and story.meter > 0.3, "a crash hurts the cake (%.2f left)" % story.meter)
		for i in 5:
			story._harm_wait = 0.0
			car.crashed.emit(12.0)
			await physics_frame
		_check(story.state == StoryGame.State.OUTRO and story.reason == "STORY_FAIL_BROKEN", "and enough of them end it")
		story.abandon()
	elif part >= 3:
		for item: Dictionary in story.data.missions:
			if item.id == ids[0]:
				break
			SaveGame.story.append(item.id)
		story._choose_next()
		SaveGame.respeto = {"evolucion": 400, "benito_juarez": 400, "maravillas": 400}
		if part == 3:
			await _test_crew(main)
		if part == 6:
			await _test_baile(main)
	else:
		for id: String in ["bici", "pastel", "gas"]:
			SaveGame.story.append(id)
		story._choose_next()
		_check(story.missing(story.next)[0] > 0, "El Rolas wants to see some respeto first")
		await main.move_to(story.pose_at(story.giver))
		car.global_position = FareGame._ring_of(story.giver.at, story.giver.turn) + Vector3.UP * 0.4
		for i in 40:
			await physics_frame
		_check(not story.is_active(), "without it the mission does not start")
		SaveGame.respeto = {"evolucion": 400, "benito_juarez": 130}
	SaveGame.money = 3000
	for id: String in ids:
		var money := SaveGame.money
		var won := false
		var out := [null]
		var tries := []
		var note := func(_mission: Dictionary, good: bool, _pay: Dictionary) -> void: out[0] = good
		story.ended.connect(note)
		# The driver gets stuck in a corner now and then, so it may try again, like everybody.
		for attempt in 6:
			seed(7 + attempt)
			main.traffic._rng.seed = 7 + attempt
			out[0] = null
			await main._start_mission(id)
			main.set_physics_process(false)
			var bot := StoryBot.new(main)
			# Longer than the clocks of all the steps together, so only the game ends a mission.
			for i in 60 * 1200:
				await physics_frame
				bot.step(1.0 / 60.0)
				if i % 8 == 0:
					OS.delay_usec(300)
				if out[0] != null:
					break
			won = out[0] == true
			tries.append("%s, step %d, %d in, %.0f s left, at %s" % [story.reason, story.step_number, story.count, story.clock, car.global_position.round()])
			if main._card != null:
				main._close_card()
			if won:
				break
		story.ended.disconnect(note)
		print("  %s: try %d of 6, %s" % [id, tries.size(), tries])
		var item := story.find(id)
		_check(won and id in SaveGame.story, "a careful driver finishes %s %s" % [id, "" if won else str(tries)])
		_check(SaveGame.money > money - int(item.get("cost", 0)) + int(item.pay) * 0.4, "%s pays" % id)
		_check(not fares.on_mission and main.traffic.cars.all(func(other: Traffic.Car) -> bool: return not other.guest), "%s leaves nothing behind" % id)
	if first:
		_check("mototaxi" in SaveGame.garage, "the mototaxi stays with the player")
		_check(story.next.id == "bafles", "the next chapter waits")
	elif part == 2:
		_check(story.next.id == "chispazo" and story.next.act == 1, "act 1 is complete, and act 2 begins")
	elif part == 3:
		_check("taxi" in SaveGame.garage, "the taxi stays with the player")
	elif part == 4:
		_check(story.next.id == "tarima" and story.next.act == 2, "act 2 is complete, and act 3 begins")
	elif part == 6:
		_check(story.next.is_empty() and story.giver == null, "the story is complete")
		_check("microbus" in SaveGame.garage, "the microbús stays with the player")
		_check(car.global_position.distance_to(story.baile.global_position) < 60.0 and not car.freeze and story.baile._night_wanted == 0.0, "after the baile it is an ordinary day in the same street")
	SaveGame.story = []
	main.queue_free()
	await process_frame


func _test_rain_data() -> void:
	var zones := Rain.load_zones()
	_check(zones.size() == 14, "the 14 flood zones of the city atlas are on the map")
	var graph := RoadGraph.load_file()
	for zone in zones:
		_check(zone.depth >= 0.2 and zone.depth <= 0.5, "%s: the depth is one of the atlas" % zone.name)
		_check(not zone.edges.is_empty(), "%s has streets" % zone.name)
		var lost := 0
		for edge in zone.edges:
			lost += int(not zone.box.grow(320.0).has_point(graph.points[graph.first[edge]]))
		_check(lost == 0, "%s: its streets are there (%d are not)" % [zone.name, lost])
		_check(Geometry2D.is_point_in_polygon(zone.middle, zone.outline), "%s has a middle" % zone.name)
		var wide := Rain._offset(zone.outline, Rain.SHORE_OUT)
		var narrow := Rain._offset(zone.outline, -Rain.SHORE_IN)
		for i in zone.outline.size():
			_check(not Geometry2D.is_point_in_polygon(wide[i], zone.outline), "%s: the shore begins outside" % zone.name)
			_check(Geometry2D.is_point_in_polygon(narrow[i], zone.outline), "%s: and it ends inside" % zone.name)
	for id: String in VehicleSpec.IDS:
		_check(VehicleSpec.load_id(id).wade > 0.2, id + " can cross water")
	_check(VehicleSpec.load_id("microbus").wade > VehicleSpec.load_id("combi").wade and VehicleSpec.load_id("combi").wade > VehicleSpec.load_id("taxi").wade,
			"a tall vehicle goes better through water")


## The best speed after some seconds on the longest street of a zone, inside of the zone.
func _speed_on(main: Node, zone: Rain.Zone, edge: int, id: String) -> float:
	var car: ArcadeVehicle = main._vehicle
	car.change(VehicleSpec.load_id(id))
	car.place(_pose_on(main.fares.graph, edge, 0.2))
	car.throttle = 1.0
	var best := 0.0
	for i in 60 * 7:
		await physics_frame
		if Rain._shore(zone, Vector2(car.global_position.x, car.global_position.z)) == 1.0 and i > 60:
			best = maxf(best, car.forward_speed)
	car.throttle = 0.0
	return best


func _test_rain() -> void:
	seed(6)
	var main := await _start_game(false)
	if main == null:
		return
	main.set_physics_process(false)
	var rain: Rain = main.rain
	var graph: RoadGraph = main.fares.graph
	var car: ArcadeVehicle = main._vehicle
	var zone: Rain.Zone = rain.zones[5]
	var middle := Vector3(zone.middle.x, 0.0, zone.middle.y)
	_check(zone.name == "Agua Azul", "the sixth zone is Agua Azul")
	_check(rain.depth_at(middle) == 0.0 and car.wet == 0.0 and not rain._drops.visible, "without rain the streets are dry")
	# The longest street of the zone, with and without water.
	var edge := zone.edges[0]
	for other in zone.edges:
		if graph.length[other] > graph.length[edge]:
			edge = other
	await main.move_to(_pose_on(graph, edge, 0.2))
	main.set_physics_process(false)
	main.traffic.set_physics_process(false)
	for guest in main.traffic.cars.duplicate():
		main.traffic._remove(guest)
	var dry := {}
	for id: String in ["taxi", "combi", "microbus"]:
		dry[id] = await _speed_on(main, zone, edge, id)
	var before := graph.effort[edge]
	rain.pour_now()
	GameSettings.weather = Rain.Weather.POURING
	_check(absf(rain.depth_at(middle) - zone.depth) < 0.01, "the water is as deep as the atlas says")
	_check(rain.depth_at(middle + Vector3.UP * 1.5) == 0.0, "there is no water on a ramp")
	_check(rain.depth_at(Vector3(zone.box.end.x + 50.0, 0, zone.middle.y)) == 0.0, "there is no water next to the zone")
	var last := 0.0
	var smooth := true
	for i in 40:
		var now := rain.depth_at(Vector3(lerpf(zone.box.position.x - 5.0, zone.middle.x, i / 39.0), 0, zone.middle.y))
		smooth = smooth and now >= last - 0.001 and now - last < 0.25
		last = now
	_check(smooth and last > 0.3, "at the shore it gets deeper bit by bit")
	_check(graph.flooded[edge] > 0.0 and graph.effort[edge] > before * 1.5, "routes would rather go around")
	_check(rain.is_flooded() and rain.depths().size() > 500, "the map can show %d flooded streets" % rain.depths().size())
	var waves := []
	rain.splashed.connect(func(_at: Vector3, first: bool) -> void: waves.append(first))
	var wet := {}
	for id: String in ["taxi", "combi", "microbus"]:
		wet[id] = await _speed_on(main, zone, edge, id)
	print("Speeds dry and in the water: ", dry, " ", wet)
	_check(wet.combi > 7.0 and wet.combi < dry.combi * 0.72, "water slows the combi down, but it gets through")
	_check(wet.taxi > 5.0 and wet.taxi / dry.taxi < wet.microbus / dry.microbus, "the microbus does better than the taxi")
	_check(waves.size() > 3 and waves.has(true) and waves.has(false), "fast through the water makes waves (%d)" % waves.size())
	_check(car.wet > 0.9 and car.water > 0.1, "the vehicle knows about the water")
	_check(rain._drops.visible and zone.surface.visible, "one can see rain and water")
	_check(rain.zones.filter(func(z: Rain.Zone) -> bool: return z.surface.visible).size() <= 4, "far water is not drawn")
	await _test_detour(main, zone)
	_test_rain_pay(main)
	# A mission begins: dry, but not in one second.
	rain.is_held = func() -> bool: return true
	for i in 60 * 14:
		await physics_frame
	_check(rain.fall == 0.0 and rain.water == 0.0 and graph.flooded[edge] == 0.0 and absf(graph.effort[edge] - before) < 0.001, "a mission gets dry streets")
	rain.is_held = func() -> bool: return false
	GameSettings.weather = Rain.Weather.SOMETIMES
	rain.pouring = false
	rain._wait = 0.5
	var news := []
	rain.began.connect(func() -> void: news.append("began"))
	rain.ended.connect(func() -> void: news.append("ended"))
	for i in 60 * 14:
		await physics_frame
	_check(rain.pouring and rain.water > 0.0, "sometimes it rains by itself")
	rain._wait = 0.2
	for i in 60:
		await physics_frame
	_check(news == ["began", "ended"], "and then it stops: %s" % [news])
	GameSettings.weather = Rain.Weather.DRY
	rain.stop_now()
	_check(Toon.rain == 0.0, "the sun is back")
	# The wet street makes the way to a stop longer.
	var ways := []
	for damp: float in [0.0, 1.0]:
		car.change(VehicleSpec.load_id("combi"))
		car.place(_pose_on(graph, edge, 0.2))
		for i in 30:
			await physics_frame
		car.linear_velocity = -car.global_basis.z * 20.0
		var from := car.global_position
		car.brake = 1.0
		for i in 60 * 3:
			car.wet = damp
			await physics_frame
			if car.forward_speed < 0.6:
				break
		car.brake = 0.0
		ways.append(car.global_position.distance_to(from))
	_check(ways[1] > ways[0] * 1.1, "a wet street is slippery: %.1f m to stop, dry %.1f m" % [ways[1], ways[0]])
	main.queue_free()
	await process_frame


## A passenger on board when the water comes: another way, and the time for it.
func _test_detour(main: Node, zone: Rain.Zone) -> void:
	var rain: Rain = main.rain
	var fares: FareGame = main.fares
	var graph := fares.graph
	rain.stop_now()
	var side := (zone.outline[2] - zone.outline[1]).normalized()
	var from := graph.nearest(zone.middle - side * 450.0, 200.0)
	var to := graph.nearest(zone.middle + side * 450.0, 200.0)
	var wet_meters := func(trip: RoadGraph.Trip) -> float:
		var sum := 0.0
		var line := graph.route_points(trip, from, 6000.0)
		for i in range(1, line.size()):
			if Geometry2D.is_point_in_polygon(line[i].lerp(line[i - 1], 0.5), zone.outline):
				sum += line[i].distance_to(line[i - 1])
		return sum
	var ride := FareGame.Ride.new()
	ride.kind = "don"
	ride.goal = Vector3(to.point.x, 0, to.point.y)
	ride.trip = graph.trip_to(to.point)
	ride.time = 100.0
	ride.price = 40
	var dry: float = wet_meters.call(ride.trip)
	var old := ride.trip
	var left := graph.remaining(old, from)
	main._vehicle.place(Transform3D(Basis.IDENTITY, Vector3(from.point.x, 0.4, from.point.y)))
	fares.ride = ride
	fares.time_left = 100.0
	rain.pour_now()
	_check(absf(graph.remaining(old, from) - left) < 0.01, "a route that was measured before the rain stays right")
	for i in 240:
		await physics_frame
		OS.delay_usec(500)
		if ride.trip != old:
			break
	_check(ride.trip != old, "the water makes a new route")
	var wet: float = wet_meters.call(ride.trip)
	print("Meters through the water: %.0f before, %.0f after; clock %.1f" % [dry, wet, fares.time_left])
	_check(dry > 100.0 and wet < dry * 0.6, "the new route avoids the water")
	_check(fares.time_left > 100.0 - 4.5, "the clock gives time for it")
	fares.reset()


func _test_rain_pay(main: Node) -> void:
	var fares: FareGame = main.fares
	var graph := fares.graph
	var here := Vector2(main._vehicle.global_position.x, main._vehicle.global_position.z)
	var rows := graph.stops_near(here, 200.0)
	_check(not rows.is_empty(), "there is a corner for a passenger")
	if rows.is_empty():
		return
	var prices := []
	for hard: float in [0.0, 1.0]:
		main.rain.fall = hard
		var person := FareGame.Ride.new()
		person.kind = "don"
		person.stop = Vector3(graph.stops[rows[0]], 0, graph.stops[rows[0] + 1])
		person.goal = person.stop + Vector3(420, 0, 0)
		person.trip = graph.trip_to(Vector2(person.goal.x, person.goal.z))
		var many := fares.waiting.size()
		fares._accept(person)
		if fares.waiting.size() > many:
			prices.append([person.price, person.time])
	_check(prices.size() == 2 and prices[1][0] > prices[0][0] * 1.15 and prices[1][1] > prices[0][1], "in the rain they pay more and wait longer: %s" % [prices])
	fares.reset()


func _test_tips(main: Node) -> void:
	var tips: Tips = main.find_children("*", "Tips", true, false)[0]
	for tip in Tips.ALL:
		_check(Speech.spanish("TIP_" + tip.to_upper()) != "TIP_" + tip.to_upper(), "there is a text for the tip " + tip)
	main.fares.reset()
	main.fares.sonido.stop()
	main.fares.sonido.charge = 0.0
	SaveGame.tips = []
	SaveGame.trips = 3
	SaveGame.story = []
	SaveGame.money = 0
	main.fare_hud.be_quiet()
	tips._wait = 0.0
	tips._process(0.1)
	_check(SaveGame.tips == ["story"] and main.fare_hud.talking(), "a new driver hears about the story: %s" % [SaveGame.tips])
	tips._process(5.0)
	_check(SaveGame.tips.size() == 1, "the next advice waits")
	main.fare_hud.be_quiet()
	tips._process(100.0)
	_check(SaveGame.tips.size() == 1, "nothing is said twice")
	SaveGame.trips = 0


func _test_menu_fits(main: Node) -> void:
	for language: String in ["es", "en"]:
		TranslationServer.set_locale(language)
		main._set_paused(true)
		var menu: PauseMenu = main._menu
		var column := menu._title.get_parent() as Control
		_check(column.get_combined_minimum_size().y <= 700.0 and column.get_combined_minimum_size().x < 1300.0,
				"the pause menu fits on the screen in %s: %s" % [language, column.get_combined_minimum_size()])
		main._set_paused(false)
	TranslationServer.set_locale("es")


## The minimap has to know the next turn, and how far the street goes on.
func _test_turns() -> void:
	var corner := PackedVector2Array([Vector2(0, 0), Vector2(0, -60), Vector2(0, -120), Vector2(80, -120)])
	var found := Minimap.first_turn(corner)
	_check(is_equal_approx(found[0], 120.0) and found[1] > 1.4, "a right turn after 120 m: %s" % [found])
	found = Minimap.first_turn(PackedVector2Array([Vector2(0, 0), Vector2(0, -50), Vector2(-90, -52)]))
	_check(is_equal_approx(found[0], 50.0) and found[1] < -1.4, "a left turn after 50 m: %s" % [found])
	found = Minimap.first_turn(PackedVector2Array([Vector2(0, 0), Vector2(6, -100), Vector2(20, -200)]))
	_check(found[1] == 0.0 and found[0] > 200.0, "a soft bend is no turn")
	# A corner in short pieces, like at a camellón.
	found = Minimap.first_turn(PackedVector2Array([Vector2(0, 0), Vector2(0, -80), Vector2(3, -85), Vector2(8, -88), Vector2(90, -88)]))
	_check(found[1] > 0.6 and absf(found[0] - 80.0) < 8.0, "a round corner is one turn: %s" % [found])
	_check(Minimap.wanted_view(20.0) == Minimap.NEAREST and Minimap.wanted_view(5000.0) == Minimap.FARTHEST, "close before a turn, far on a long street")
	_check(Minimap.wanted_view(150.0) > 150.0 and Minimap.wanted_view(150.0) < 260.0, "the next turn is inside of the picture")


## The main menu, everything one can open from it, and the way to the street and back.
func _test_title() -> void:
	SaveGame.story = []
	SaveGame.vehicle = "combi"
	GameSettings.title = true
	GameSettings.practice = false
	Controls.register_actions()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	GameSettings.title = false
	var title: TitleScreen = main._title
	_check(main.at_title and title.visible and not main._hud.visible and not main._touch.visible and not paused, "the game starts with the main menu")
	_check(main._title_camera.current, "with its own picture of the street")
	for i in 120:
		await process_frame
	var car: ArcadeVehicle = main._vehicle
	_check(car.linear_velocity.length() < 0.5 and main.fares.ride == null, "nobody drives behind the menu")
	_check(main.traffic.cars.any(func(other: Traffic.Car) -> bool: return other.speed > 1.0), "but the city lives on")
	for language: String in ["es", "en"]:
		TranslationServer.set_locale(language)
		title.apply_settings()
		for key: String in title._buttons:
			var button: Button = title._buttons[key]
			_check(button.get_minimum_size().x <= button.size.x + 0.5, "the text of %s fits in %s" % [key, language])
			_check(Rect2(Vector2.ZERO, title.size).encloses(button.get_rect()), "the button %s is on the screen" % key)
	TranslationServer.set_locale("es")
	# Every screen goes back to the main menu.
	for each: Array in [[main._open_story, main._close_story], [main._open_garage, main._close_garage], [main._open_map, main._close_map], [main._open_options, main._close_options], [main._open_credits, main._close_credits]]:
		each[0].call()
		await process_frame
		_check(not title.visible and not main._menu.visible, "another screen covers the main menu")
		each[1].call()
		_check(title.visible and main.at_title and not main._menu.visible and not paused, "and leads back to it")
		await process_frame
	main._open_options()
	for language: String in ["es", "en"]:
		TranslationServer.set_locale(language)
		main._options.apply_settings()
		var column := main._options._title.get_parent() as Control
		_check(column.get_combined_minimum_size().y <= 700.0 and column.get_combined_minimum_size().x < 1300.0, "the settings fit in %s: %s" % [language, column.get_combined_minimum_size()])
	TranslationServer.set_locale("es")
	main._open_viewer()
	main._close_viewer()
	_check(title.visible and main._title_camera.current, "the models lead back too")
	main._set_paused(true)
	_check(main.at_title and not paused, "a phone that goes to sleep does not start the game")
	title.play_pressed.emit()
	await process_frame
	_check(not main.at_title and not title.visible and main._hud.visible and main._touch.visible and main._camera.current, "play goes to the street")

	# The minimap on the street.
	var map: Minimap = main._hud.minimap
	for i in 90:
		await process_frame
	_check(map.is_visible_in_tree() and map._streets.mesh != null and map._streets.mesh.get_surface_count() == 1, "the minimap has streets")
	var trip: RoadGraph.Trip = main.fares.graph.trip_to(Vector2(2600, 1500))
	main.fares.send_to(Vector3(trip.spot.point.x, 0, trip.spot.point.y), 0.0, trip)
	main.fares.on_mission = true
	for i in 60:
		await process_frame
	_check(map._on_route and map._route.visible and map.next_turn < Minimap.LOOK + 1.0, "and shows the route")
	var up := map.to_window(Vector2(car.global_position.x, car.global_position.z) + Vector2(-car.global_basis.z.x, -car.global_basis.z.z) * 50.0)
	_check(up.y < map.size.y * 0.5 + Minimap.VEHICLE_AT.y - 5.0 and absf(up.x - map.size.x * 0.5) < 4.0, "the street ahead points up")
	map.next_turn = 30.0
	map._look = 99.0
	for i in 240:
		await process_frame
	_check(absf(map.view - Minimap.NEAREST) < 4.0, "it comes closer before a turn: %.0f m" % map.view)
	map.next_turn = 600.0
	map._look = 99.0
	for i in 600:
		await process_frame
	_check(map.view > Minimap.FARTHEST - 12.0, "and goes away on a long street: %.0f m" % map.view)
	GameSettings.minimap = false
	GameSettings.apply(self)
	_check(not map.visible, "one can switch it off")
	GameSettings.minimap = true
	GameSettings.apply(self)

	# A route in progress waits behind the main menu.
	var errand: FareGame.Ride = main.fares.errand
	main._set_paused(true)
	main._menu.title_pressed.emit()
	await process_frame
	_check(main.at_title and not paused and title.visible and main.fares.errand == errand, "back to the main menu, and nothing is lost")
	main._set_paused(false)
	_check(not main.at_title and main.fares.errand == errand and main.fares.can_process(), "and on again")
	main.fares.end_mission()
	main.queue_free()
	await process_frame


## Parts cost money, get better, and do not break any vehicle.
func _test_workshop() -> void:
	SaveGame.upgrades = {}
	SaveGame.garage = VehicleSpec.IDS.duplicate()
	SaveGame.money = 0
	_check(not Workshop.buy("bafles", "combi"), "without money there are no speakers")
	for item: Dictionary in Workshop.parts():
		_check(item.prices.size() == Workshop.LEVELS, "%s has three prices" % item.id)
		_check(tr("WORKSHOP_" + str(item.id).to_upper()) != "WORKSHOP_" + str(item.id).to_upper(), "%s has a name" % item.id)
	SaveGame.money = 100000
	var first := Workshop.price("bafles", "combi")
	_check(Workshop.price("bafles", "combi", 0.8) < first and Workshop.price("motor", "microbus") > Workshop.price("motor", "bicitaxi"), "a discount, and big engines cost more")
	_check(Workshop.buy("bafles", "combi") and SaveGame.money == 100000 - first and Workshop.level("bafles", "taxi") == 1, "the speakers go along to every vehicle")
	_check(Workshop.buy("motor", "combi") and Workshop.level("motor", "taxi") == 0, "an engine does not")
	for id: String in VehicleSpec.IDS:
		for item: Dictionary in Workshop.parts():
			while Workshop.price(item.id, id) >= 0:
				if not Workshop.buy(item.id, id):
					break
		var plain := VehicleSpec.load_id(id)
		var best := Workshop.tuned(id)
		_check(best.max_speed > plain.max_speed and best.max_speed < plain.max_speed * 1.15, "%s is faster, but not a rocket" % id)
		_check(is_equal_approx(best.gears[-1], best.max_speed) and best.boost_speed > best.max_speed, "%s: the gears and El Sonido still fit" % id)
		var size := VehicleModels.player_body(plain.model, 3).build().get_aabb()
		_check(size.size.x < VehicleModels.player_body(plain.model).build().get_aabb().size.x + 0.75, "%s: the speakers do not stick out" % id)
		_check(size.end.y < VehicleModels.player_body(plain.model).build().get_aabb().end.y + 0.3, "%s: nor hide the road" % id)
	_check(SaveGame.money >= 0 and Workshop.price("bafles", "combi") == -1, "after three levels there is nothing left to buy")
	SaveGame.garage = ["bicitaxi", "combi"]
	_check(Workshop.tuned("taxi").max_speed == VehicleSpec.load_id("taxi").max_speed, "a borrowed vehicle has no parts")
	SaveGame.upgrades = {}
	SaveGame.money = 0


## Wrecked stalls raise the prices and close the doors, and good trips open them.
func _test_anger() -> void:
	SaveGame.respeto = {}
	SaveGame.anger = {}
	var respeto := Respeto.new()
	var heard := []
	respeto.mood_changed.connect(func(_colonia: int, mood: Respeto.Mood) -> void: heard.append(mood))
	respeto.gain(3, 150)
	_check(respeto.opens_shortcuts(3) and not respeto.opens_shortcuts(4), "two stars open the shortcuts")
	var price := respeto.price_factor(3)
	for i in 5:
		respeto.offend(3, respeto.rules.anger.stall)
	_check(respeto.mood(3) == Respeto.Mood.UPSET and respeto.price_factor(3) > price and respeto.mood(4) == Respeto.Mood.FRIENDLY, "five stalls raise the prices")
	for i in 30:
		respeto.offend(3, respeto.rules.anger.stall)
	_check(respeto.mood(3) == Respeto.Mood.CLOSED and not respeto.opens_shortcuts(3), "more of them close the doors")
	var trips := respeto.trips_to_open(3)
	_check(trips >= 1 and trips <= 3, "it takes %d trips to open them" % trips)
	for i in trips:
		_check(respeto.mood(3) == Respeto.Mood.CLOSED, "still closed")
		respeto.calm(3)
	_check(respeto.mood(3) == Respeto.Mood.UPSET, "the doors are open again")
	for i in 5:
		respeto.calm(3)
	_check(respeto.mood(3) == Respeto.Mood.FRIENDLY and SaveGame.anger.is_empty(), "and all is forgiven")
	_check(heard == [1, 2, 1, 0], "everything was announced: %s" % [heard])
	SaveGame.respeto = {}
	respeto.free()


func _test_shortcut_data() -> void:
	var graph := RoadGraph.load_file()
	var colonias := Colonias.load_file()
	var ways := Shortcuts.load_ways()
	_check(ways.size() > 50, "there are shortcuts (%d)" % ways.size())
	var south := 0
	for way in ways:
		_check(Shortcuts.pose_of(way, 1)[0].distance_to(Shortcuts.pose_of(way, 0)[0]) > 5.0, "its barriers are apart")
		_check(way.length > 30.0 and way.points.size() >= 2 and way.width >= 2.0, "a shortcut is a street")
		_check(way.colonia >= 0 and way.colonia < colonias.all.size(), "it is in a colonia")
		for end in 2:
			var tip := way.points[0 if end == 0 else way.points.size() - 1]
			_check(graph.nearest(tip, 12.0).edge >= 0 and graph.nearest(tip, 12.0).distance < 1.5, "it begins at a street of the map: %s" % tip)
		south += int(way.points[0].y > -2500.0)
	_check(south >= 8, "also in the south (%d)" % south)


## Every kind of passenger gets a greeting, with a voice.
func _test_dj_lines() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FareGame.DATA_PATH))
	var all: Array = Speech.keys("DJ_CREW").duplicate()
	for kind: String in rules.passengers:
		all.append("DJ_" + kind.to_upper())
	for key: String in all:
		_check(Speech.spanish(key) != key, key + " has a text")
		_check(ResourceLoader.exists(Dj.PATH % key.to_lower()), key + " has a voice")


func _test_vecinos() -> void:
	SaveGame.respeto = {}
	SaveGame.anger = {}
	SaveGame.upgrades = {}
	SaveGame.money = 0
	SaveGame.vehicle = "combi"
	SaveGame.garage = ["bicitaxi", "combi"]
	SaveGame.save_file()
	seed(9)
	var main := await _start_game(false)
	if main == null:
		return
	main.set_physics_process(false)
	var car: ArcadeVehicle = main._vehicle
	var fares: FareGame = main.fares
	var shortcuts: Shortcuts = main.shortcuts
	var respeto: Respeto = main.respeto
	await _test_shortcut(main, car, fares, shortcuts, respeto)
	# The greeting after a combo.
	var dj: Dj = main.dj
	var greeted := []
	dj.greeted.connect(func(key: String) -> void: greeted.append(key))
	fares.style.banked.emit(10, 2)
	main.fare_hud.be_quiet()
	for i in 30:
		await process_frame
	_check(greeted.is_empty(), "a small combo gets no greeting")
	var charge := fares.sonido.charge
	fares.style.banked.emit(200, 7)
	for i in 60:
		main.fare_hud.be_quiet()
		await process_frame
		if not greeted.is_empty():
			break
	_check(greeted.size() == 1 and fares.sonido.charge > charge, "a big one does, and it charges El Sonido: %s" % [greeted])
	fares.style.banked.emit(200, 7)
	for i in 30:
		await process_frame
	_check(greeted.size() == 1, "but not all the time")
	# A plane lands.
	var planes: Planes = main.planes
	planes.start()
	planes.left = 3000.0
	for i in 3:
		await process_frame
	_check(planes._node.visible and planes.place.y > 120.0 and planes.place.y < 220.0, "3 km before the runway it is %d m high" % planes.place.y)
	_check(planes._node.global_position.distance_to(main._camera.global_position) <= Planes.SEEN_AT + 1.0, "the camera can see it")
	planes._runway = Vector3(planes.rules.runways[1][0], 0, planes.rules.runways[1][1])
	planes.left = 1500.0
	await process_frame
	_check(respeto.colonias.at(Vector2(planes.place.x, planes.place.z)) >= 0, "it flies over Ciudad Lago")
	planes.left = 5.0
	for i in 10:
		await process_frame
	_check(planes.left < 0.0 and not planes._node.visible, "and then it is gone")
	# The workshop, from the pause menu.
	respeto.here = respeto.at(car.global_position)
	SaveGame.money = 5000
	main._set_paused(true)
	main._open_garage()
	main._garage.workshop_pressed.emit("combi")
	var shop: WorkshopMenu = main._workshop
	_check(shop != null and main._garage == null, "the workshop opens")
	var seconds: float = fares.sonido.rules.seconds
	var before := SaveGame.money
	shop.buy("bafles")
	shop.buy("motor")
	_check(SaveGame.money < before and fares.sonido.rules.seconds > seconds and car.spec.max_speed > VehicleSpec.load_id("combi").max_speed, "the new parts work at once: $ %d of %d, %s, %s, %.1f s, %s" % [SaveGame.money, before, car.spec.id, SaveGame.upgrades, fares.sonido.rules.seconds, SaveGame.garage])
	SaveGame.anger = {respeto.colonias.all[respeto.here].id: 14}
	before = SaveGame.money
	shop.buy("consola")
	_check(SaveGame.money == before and shop.is_closed(), "an angry colonia sells nothing")
	SaveGame.anger = {}
	for language: String in ["es", "en"]:
		TranslationServer.set_locale(language)
		shop._refresh()
		await process_frame
		var column := shop._mood.get_parent() as Control
		_check(column.get_combined_minimum_size().y <= 700.0 and column.get_combined_minimum_size().x < 1300.0, "the workshop fits on the screen in %s: %s" % [language, column.get_combined_minimum_size()])
	TranslationServer.set_locale("es")
	main._close_workshop()
	main._close_garage()
	main._open_credits()
	await process_frame
	_check(main._credits != null and main._credits._scroll.get_child(0).get_child_count() > 25, "the credits have texts")
	_check(Engine.get_license_text().contains("Juan Linietsky") and CreditsScreen.engine_parts().length() > 1000, "and the licenses of Godot")
	main._close_credits()
	main._set_paused(false)
	_check(not paused and main._touch.visible, "back on the street")
	SaveGame.upgrades = {}
	SaveGame.money = 0
	main.queue_free()
	await process_frame


## Through a barrier that is down, and then with two stars and the arrow.
func _test_shortcut(main: Node, car: ArcadeVehicle, fares: FareGame, shortcuts: Shortcuts, respeto: Respeto) -> void:
	var way: Shortcuts.Way = null
	for other in shortcuts.ways:
		if other.points.size() == 2 and other.length < 70.0 and other.width >= 2.0 and (way == null or other.length > way.length):
			way = other
	var into := (way.points[1] - way.points[0]).normalized()
	var start := way.points[0] - into * 3.0
	var pose := Transform3D(Basis(Vector3.UP, atan2(-into.x, -into.y)), Vector3(start.x, 0.5, start.y))
	for story: Dictionary in main.story.data.missions:
		SaveGame.story.append(story.id)
	main.story._choose_next()
	SaveGame.respeto = {respeto.colonias.all[way.colonia].id: 60}
	var broken := [0]
	shortcuts.broken.connect(func(_at: Vector3) -> void: broken[0] += 1)
	for round in 2:
		if round == 1:
			respeto.gain(way.colonia, 100)
			SaveGame.anger = {}
		await main.move_to(pose)
		for i in 30:
			await physics_frame
		var gate: Shortcuts.Gate = null
		for other in shortcuts._gates:
			if other.way == way and other.end == 0:
				gate = other
		_check(gate != null and gate.boom.visible, "there is a barrier")
		_check(gate != null and is_equal_approx(gate.up, float(round)), "it is %s" % ["down", "up"][round])
		if round == 1:
			# The arrow: a ride to the street at the other end.
			var goal := way.points[1]
			var trip := fares.graph.trip_to(goal)
			var here := Vector2(car.global_position.x, car.global_position.z)
			var left := fares.graph.remaining(trip, fares.graph.nearest(here))
			var aim: Variant = shortcuts.guide(trip, left, here)
			_check(aim != null and (aim as Vector3).distance_to(Vector3(way.points[0].x, 0, way.points[0].y)) < 20.0, "the arrow knows the shortcut (%d m around it, %d m long): %s, it begins at %s, the car is at %s" % [left, way.length, aim, way.points[0], here])
			SaveGame.respeto = {}
			_check(shortcuts.guide(trip, left, here) == null, "but only for friends")
			respeto.gain(way.colonia, 160)
		var points := respeto.points(way.colonia)
		broken[0] = 0
		car.throttle = 0.7
		for i in 60 * 9:
			await physics_frame
			var local := car.global_transform.affine_inverse() * Vector3(way.points[1].x + into.x * 6.0, 0, way.points[1].y + into.y * 6.0)
			car.steer = clampf(local.x * 0.15, -1.0, 1.0)
			if local.z > -6.0:
				break
		car.throttle = 0.0
		_check(Vector2(car.global_position.x, car.global_position.z).distance_to(way.points[1]) < 9.0, "one can drive through")
		if round == 0:
			_check(broken[0] >= 1 and respeto.points(way.colonia) < points, "breaking a barrier costs respeto (%d)" % broken[0])
			_check(respeto.anger(way.colonia) > 0, "and makes people angry")
		else:
			_check(broken[0] == 0, "nothing breaks when it is open")
	SaveGame.respeto = {}
	SaveGame.anger = {}
	SaveGame.story = []
	main.story._choose_next()
	await main.move_to(main._world.spawn)
