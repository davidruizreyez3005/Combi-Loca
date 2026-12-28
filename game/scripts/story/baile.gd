class_name Baile
extends Node3D
## The biggest baile in Neza, on a block that the story closes for it. The street is real, the
## party is made up. Mission after mission more of it stands there: the platform, the lights, the
## flags, and at last the wall of speakers with the vehicle of the player in the middle.
## The dance is a rhythm game with three buttons. The notes are in data/story/baile.json.
##
## Here +Z is where the stage looks, and z is 0 at its front.

## Two for right on the beat, one for close, zero for a miss.
signal judged(lane: int, grade: int)
signal cheered(name: String)
signal danced(won: bool)

const PATH := "res://data/story/baile.json"
const SONG_PATH := "res://assets/audio/radio/%s.ogg"
const CHEER_PATH := "res://assets/audio/voices/saludo_%s.ogg"
const LOOP: AudioStreamOggVorbis = preload("res://assets/audio/radio/speaker_wall_loop.ogg")
## The middle of the block, and the end that the stage looks at.
const BLOCK := Vector2(149.5, -91.0)
const OPEN_END := Vector2(96.0, 16.0)
## From the far end of the block to the front of the stage.
const STAGE_AT := 148.0
const HEIGHT := 1.0
const DEPTH := 5.8
const FENCE := 20.5
const STRINGS := [2.5, 13.0, 25.0, 37.0, 49.0, 61.0, 73.0]
const DANCERS := [18, 28, 50]
const KINDS := ["chava", "chavo", "senora", "luchador", "quinceanera", "taquero", "estudiante", "abuelito", "enfermera", "skater"]
## Who stands on the stage: figure, x and z.
const CAST := [["sonidero", -1.45, -0.8], ["abuelita", 1.45, -0.8], ["mecanica", -2.55, -1.3], ["don", 2.55, -1.3], ["rotulista", -3.6, -0.8], ["rockero", 3.6, -0.8]]
const LINES_FROM := 9.0
const LANES := "PSD"
## Seconds around the beat. A phone plays the sound a bit late, so there is a lot of room.
const PERFECT := 0.11
const CLOSE := 0.24
const LEAD_IN := 2.4
const MOOD_START := 0.6
const MOOD := [-0.045, 0.03, 0.05]
const SEEN := 230.0

class Note:
	var at := 0.0
	var lane := 0
	## -1 waits, and then the grade.
	var grade := -1

var level := 0
var dancing := false
## Seconds of the song. It starts below zero.
var time := 0.0
var notes: Array[Note] = []
var mood := MOOD_START
var combo := 0
var best := 0
## Colonias that take part: the ids and the names.
var friends: Array = []
## For the bounce of the vehicle.
var beat := 0.0
## The automatic checks run faster than the music.
var follow_music := DisplayServer.get_name() != "headless"

var _city: CityMap
var _vehicle: ArcadeVehicle
var _tempo := 100.0
var _cheers: Array[float] = []
var _greeted := 0
var _end := 0.0
var _playing := false
## How late the player hears it.
var _lag := 0.0
var _song := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
var _far := AudioStreamPlayer3D.new()
var _camera := Camera3D.new()
var _parts := {}
var _solid := StaticBody3D.new()
var _crowd: Array[MultiMeshInstance3D] = []
var _dancers: Array = []
var _cast: Array[Node3D] = []
var _beams: Array[MeshInstance3D] = []
var _pools: MultiMeshInstance3D
var _headlight: MeshInstance3D
var _sparks: Array[CPUParticles3D] = []
var _names: Array[Label3D] = []
var _steps := 0.0
var _night := 0.0
var _night_wanted := 0.0
var _duck := 0.0
var _on_stage := false


static func edge_of(graph: RoadGraph) -> int:
	return graph.nearest(BLOCK).edge


func setup(city: CityMap, graph: RoadGraph, vehicle: ArcadeVehicle) -> void:
	_city = city
	_vehicle = vehicle
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var line := graph.line_of(edge_of(graph) * 2)
	if line[0].distance_to(OPEN_END) < line[-1].distance_to(OPEN_END):
		line.reverse()
	var pose := Clutter._along(line, STAGE_AT)
	transform = Transform3D(Basis(Vector3.UP, atan2(pose[1].x, pose[1].y)), Vector3(pose[0].x, 0, pose[0].y))
	var chart: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_tempo = chart.tempo
	notes = read_notes(chart)
	for bar: float in chart.cheers:
		_cheers.append(bar * 240.0 / _tempo)
	_end = notes[-1].at + 2.6
	_song.stream = load(SONG_PATH % chart.song)
	_song.volume_db = -1.0
	add_child(_song)
	_voice.volume_db = 1.0
	add_child(_voice)
	var loop := LOOP
	loop.loop = true
	_far.stream = loop
	_far.unit_size = 20.0
	_far.max_distance = 150.0
	_far.position = Vector3(0, 3, 0)
	add_child(_far)
	_camera.fov = 50.0
	_camera.near = 0.3
	# Behind the stage nothing can be seen.
	_camera.far = 75.0
	add_child(_camera)
	_solid.collision_layer = 0
	_solid.collision_mask = 0
	for box: Array in [[Vector3(0, 2.0, -DEPTH * 0.5), Vector3(8.6, 4.0, DEPTH)], [Vector3(0, 0.6, FENCE), Vector3(9.6, 1.2, 0.3)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = box[1]
		shape.position = box[0]
		_solid.add_child(shape)
	add_child(_solid)


static func read_notes(chart: Dictionary) -> Array[Note]:
	var out: Array[Note] = []
	var half := 30.0 / float(chart.tempo)
	for bar: int in chart.bars.size():
		var steps: String = chart.bars[bar]
		for i in steps.length():
			if steps[i] != ".":
				var note := Note.new()
				note.at = (bar * 8 + i) * half
				note.lane = LANES.find(steps[i])
				out.append(note)
	return out


## Where a vehicle stands on the stage, or a point next to it.
func stage_pose() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, HEIGHT + 0.45, -3.0))


# What stands there --------------------------------------------------------------

## 0 is an empty street, 1 the platform, 2 also the lights, 3 also the flags, and 4 everything.
func show_level(number: int) -> void:
	level = number
	if level > 0 and _parts.is_empty():
		_build()
	for i: int in _parts:
		(_parts[i] as Node3D).visible = i <= level
	_solid.collision_layer = ArcadeVehicle.LAYER_WALL if level > 0 else 0
	# Until the party there is no fence.
	(_solid.get_child(1) as CollisionShape3D).disabled = level < 4
	_name_flags()
	if level >= 4 and not _far.playing:
		_far.play()
	elif level < 4:
		_far.stop()


## Who comes to the party: ids and names of colonias.
func invite(colonias: Array) -> void:
	friends = colonias
	_name_flags()


func _name_flags() -> void:
	for i in _names.size():
		StoryLoad.write_flag(_names[i], friends[i % friends.size()].name if not friends.is_empty() else "")


func night(wanted: float, now := false) -> void:
	_night_wanted = wanted
	if now:
		_night = wanted
		_apply_night()


func _apply_night() -> void:
	Toon.set_night(_night)
	var environment := get_world_3d().environment
	if environment != null:
		environment.background_color = Toon.sky_color()
	if _pools != null:
		(_pools.material_override as StandardMaterial3D).albedo_color = Color(_night, _night, _night)
	if _headlight == null:
		_make_headlight()
	(_headlight.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.74, 0.4) * _night * 0.85


func _build() -> void:
	for i in range(1, 5):
		var part := Node3D.new()
		add_child(part)
		_parts[i] = part
	_build_platform(_parts[1])
	_build_lights(_parts[2])
	_build_flags(_parts[3])
	_build_wall(_parts[4])
	_build_crowd(_parts[4])


func _add(parent: Node3D, mesh: MeshBuilder, material: Material) -> void:
	var node := mesh.to_node(material)
	node.visibility_range_end = SEEN
	parent.add_child(node)


func _build_platform(part: Node3D) -> void:
	var mesh := MeshBuilder.new()
	var wood := Color("d99a5b")
	mesh.box(Vector3(0, HEIGHT * 0.5, -DEPTH * 0.5), Vector3(8.6, HEIGHT, DEPTH), Color("3a2b45"), true, wood)
	for i in 9:
		# The boards, one lighter than the other.
		mesh.box(Vector3(0, HEIGHT + 0.012, -0.32 - i * 0.645), Vector3(8.5, 0.02, 0.56), wood.lightened(0.1 * (i % 2)))
	for i in 15:
		mesh.box(Vector3(-4.05 + i * 0.579, HEIGHT * 0.5, 0.02), Vector3(0.3, 0.62, 0.05), StreetKit.FLAGS[i % 5])
	for x: float in [-4.62, 4.62]:
		for i in 3:
			mesh.box(Vector3(x, 0.17 + i * 0.3, -1.4 - i * 0.34), Vector3(0.62, 0.34, 0.36), StreetProps.STEEL, i == 1)
	_add(part, mesh, Toon.party())


func _build_lights(part: Node3D) -> void:
	var glow := MeshBuilder.new()
	var poles := MeshBuilder.new()
	for k in STRINGS.size():
		var last := Vector3.ZERO
		for i in 12:
			var share := i / 11.0
			var at := Vector3(lerpf(-5.0, 5.0, share), 5.7 - 0.9 * sin(share * PI), STRINGS[k])
			if i > 0:
				poles.ribbon(last, at, Vector3(0, 0.035, 0), StreetKit.WIRE)
			glow.ball(at - Vector3(0, 0.12, 0), Vector3(0.2, 0.26, 0.2), [Color("ffe08a"), Color("ff7fb0"), Color("7ff0de"), Color("ffb45c")][(i + k) % 4], 6, 4, false)
			last = at
		for x: float in [-5.0, 5.0]:
			poles.cylinder(Vector3(x, 0, STRINGS[k]), Vector3(x, 5.75, STRINGS[k]), 0.055, 6, StreetProps.STEEL)
	# The generator hums behind the stage.
	poles.append(StoryLoad.generator(), Transform3D(Basis(Vector3.UP, 0.4), Vector3(3.2, 0, -DEPTH - 1.6)))
	_add(part, poles, Toon.party())
	_add(part, glow, _glow())
	_pools = MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var plane := PlaneMesh.new()
	plane.size = Vector2(12.0, 13.0)
	many.mesh = plane
	many.instance_count = STRINGS.size()
	for i in STRINGS.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 0.06, STRINGS[i])))
		many.set_instance_color(i, [Color("a8743c"), Color("8a3c64"), Color("3c7a74")][i % 3])
	_pools.multimesh = many
	_pools.material_override = _light_pool()
	_pools.visibility_range_end = SEEN
	part.add_child(_pools)
	_apply_night()


## Bright whatever the hour is.
func _glow() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


func _light_pool() -> StandardMaterial3D:
	var material := _glow()
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color.BLACK])
	var round_light := GradientTexture2D.new()
	round_light.gradient = fade
	round_light.fill = GradientTexture2D.FILL_RADIAL
	round_light.fill_from = Vector2(0.5, 0.5)
	round_light.fill_to = Vector2(1.0, 0.5)
	round_light.width = 128
	round_light.height = 128
	material.albedo_texture = round_light
	return material


func _make_headlight() -> void:
	_headlight = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.0, 17.0)
	_headlight.mesh = plane
	_headlight.material_override = _light_pool()
	_headlight.top_level = true
	_headlight.hide()
	add_child(_headlight)


func _build_flags(part: Node3D) -> void:
	var mesh := MeshBuilder.new()
	for i in 8:
		var side := -1.0 if i % 2 == 0 else 1.0
		# The pole is always next to the wall, and the cloth hangs over the street.
		var at := Transform3D(Basis(Vector3.UP, side * -0.3), Vector3(side * 4.3, 0, 4.0 + (i / 2) * 5.2))
		mesh.append(StoryLoad.flag(i, side), at)
		var name: Label3D = StoryLoad.flag_label("")
		name.transform = at * name.transform
		name.visibility_range_end = 90.0
		part.add_child(name)
		_names.append(name)
	_add(part, mesh, Toon.party())


func _build_wall(part: Node3D) -> void:
	var mesh := MeshBuilder.new()
	var glow := MeshBuilder.new()
	for side: float in [-1.0, 1.0]:
		for column in 2:
			for row in 4:
				var at := Vector3(side * (2.4 + column * 1.16), HEIGHT + 0.56 + row * 1.1, -3.4)
				mesh.box(at, Vector3(1.1, 1.06, 1.0), [StreetProps.VIOLET, StreetProps.TEAL, StreetProps.PINK][(row + column) % 3], true)
				var face := at + Vector3(0, -0.08, 0.5)
				mesh.cylinder(face, face + Vector3(0, 0, 0.04), 0.38, 12, StreetProps.DARK)
				mesh.cylinder(face, face + Vector3(0, 0, 0.1), 0.17, 8, StreetProps.YELLOW)
		mesh.box(Vector3(side * 4.2, HEIGHT + 2.75, -0.5), Vector3(0.18, 5.5, 0.18), StreetProps.STEEL, true)
	mesh.box(Vector3(0, HEIGHT + 5.5, -0.5), Vector3(8.6, 0.24, 0.24), StreetProps.STEEL, true)
	for i in 8:
		var x := -3.5 + i
		mesh.cylinder(Vector3(x, HEIGHT + 5.4, -0.5), Vector3(x, HEIGHT + 5.05, -0.35), 0.1, 8, StreetProps.DARK, 0.19)
		glow.ball(Vector3(x, HEIGHT + 5.03, -0.34), Vector3(0.32, 0.16, 0.32), StreetKit.FLAGS[i % 5].lightened(0.35), 8, 4, false)
	# The painted board at the back, and the letters above.
	mesh.box(Vector3(0, HEIGHT + 3.75, -4.4), Vector3(3.4, 1.05, 0.12), StreetProps.DARK, true)
	mesh.quad(Vector3(-1.62, HEIGHT + 3.33, -4.32), Vector3(1.62, HEIGHT + 3.33, -4.32), Vector3(1.62, HEIGHT + 4.17, -4.32), Vector3(-1.62, HEIGHT + 4.17, -4.32), Color.WHITE, Toon.UV_NEZA)
	mesh.box(Vector3(0, HEIGHT + 6.25, -0.5), Vector3(7.6, 1.2, 0.14), StreetProps.PINK, true)
	for i in 14:
		for y: float in [5.74, 6.76]:
			glow.ball(Vector3(-3.64 + i * 0.56, HEIGHT + y, -0.42), Vector3.ONE * 0.13, Color("ffe9a0"), 5, 3, false)
	# Fences between the people and the street.
	for i in 5:
		var x := -4.0 + i * 2.0
		for y: float in [0.25, 1.1]:
			mesh.box(Vector3(x, y, FENCE), Vector3(1.86, 0.07, 0.07), StreetProps.STEEL, y > 1.0)
		for k in 7:
			mesh.box(Vector3(x - 0.9 + k * 0.3, 0.6, FENCE), Vector3(0.04, 1.0, 0.04), StreetProps.STEEL)
	_add(part, mesh, Toon.party())
	_add(part, glow, _glow())
	var title := Label3D.new()
	title.font = UiStyle.FONT
	title.font_size = 128
	title.pixel_size = 0.0068
	title.outline_size = 34
	title.modulate = UiStyle.YELLOW
	title.outline_modulate = UiStyle.INK
	title.text = tr("BAILE_TITLE")
	title.position = Vector3(0, HEIGHT + 6.25, -0.4)
	part.add_child(title)
	# Beams that turn over the crowd.
	var beam := MeshBuilder.new()
	beam.triangle(Vector3.ZERO, Vector3(-1.1, -9.0, 0), Vector3(1.1, -9.0, 0), Color.WHITE)
	var looks := beam.build()
	for i in 4:
		var node := MeshInstance3D.new()
		node.mesh = looks
		var material := _glow()
		material.vertex_color_use_as_albedo = false
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.albedo_color = StreetKit.FLAGS[i] * 0.2
		node.material_override = material
		node.position = Vector3(-3.0 + i * 2.0, HEIGHT + 5.0, -0.3)
		node.visibility_range_end = 90.0
		part.add_child(node)
		_beams.append(node)
	for i in 3:
		_sparks.append(_firework(StreetKit.FLAGS[i], Vector3((i - 1) * 7.0, 13.0 + (i % 2) * 2.5, -9.0)))
		part.add_child(_sparks[i])


func _firework(color: Color, at: Vector3) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	var ball := MeshBuilder.new()
	ball.ball(Vector3.ZERO, Vector3.ONE * 0.3, Color.WHITE, 5, 3, false)
	sparks.mesh = ball.build()
	var material := _glow()
	material.vertex_color_use_as_albedo = false
	material.albedo_color = color.lightened(0.25)
	sparks.material_override = material
	sparks.amount = 34
	sparks.lifetime = 1.5
	sparks.one_shot = true
	sparks.explosiveness = 0.97
	sparks.spread = 180.0
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 8.5
	sparks.gravity = Vector3(0, -4.0, 0)
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = fade
	sparks.emitting = false
	sparks.position = at
	return sparks


func fireworks() -> void:
	for i in _sparks.size():
		get_tree().create_timer(i * 0.35, false).timeout.connect(_sparks[i].restart)


## Everybody dances. One MultiMesh for each kind of person.
func _build_crowd(part: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 57
	var many: int = DANCERS[GameSettings.quality]
	_dancers.clear()
	for i in KINDS.size():
		_dancers.append([])
	for i in many:
		# Rows with some space, so nobody stands inside somebody else.
		var row := i / 6
		var gap := minf((FENCE - 5.0) / ceilf(many / 6.0), 2.4)
		var at := Vector3(-3.35 + (i % 6) * 1.34 + random.randf_range(-0.16, 0.16), 0.0, 3.4 + (row + (i % 2) * 0.5) * gap)
		(_dancers[((i % 6) * 3 + row) % KINDS.size()] as Array).append([at, random.randf() * 0.12, random.randf_range(0.8, 1.2), 1.0 if (i + row) % 2 else -1.0])
	for group: Array in _dancers:
		group.sort_custom(func(a: Array, b: Array) -> bool: return a[0].z > b[0].z)
	for i in KINDS.size():
		var meshes := _city.crowd.meshes_of(_city.people_kinds().find(KINDS[i])).duplicate()
		if GameSettings.quality != GameSettings.Quality.HIGH:
			# So many at the same time: rounder shapes would cost more than they show.
			meshes[0] = PersonModels.build(KINDS[i], true).build()
		for k in 2:
			var node := MultiMeshInstance3D.new()
			var group := MultiMesh.new()
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.mesh = meshes[k]
			group.instance_count = (_dancers[i] as Array).size()
			node.multimesh = group
			if k == 1 and GameSettings.quality != GameSettings.Quality.HIGH:
				# In the rows far from the camera nobody sees the lines around the people.
				group.visible_instance_count = (_dancers[i] as Array).filter(func(who: Array) -> bool: return who[0].z > LINES_FROM).size()
			node.material_override = Toon.party() if k == 0 else Toon.outline()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.custom_aabb = AABB(Vector3(-6, -1, 0), Vector3(12, 5, FENCE + 1.0))
			node.visibility_range_end = SEEN if k == 0 else 60.0
			part.add_child(node)
			_crowd.append(node)
	for person: Array in CAST:
		var meshes := _city.crowd.meshes_of(_city.people_kinds().find(person[0]))
		var node := MeshInstance3D.new()
		node.mesh = meshes[0]
		node.material_override = Toon.party()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(MeshBuilder.outline_node(meshes[1]))
		node.position = Vector3(person[1], HEIGHT, person[2])
		node.rotation.y = PI
		part.add_child(node)
		_cast.append(node)


# The dance ----------------------------------------------------------------------

func start_dance() -> void:
	show_level(4)
	night(1.0)
	dancing = true
	time = -LEAD_IN
	mood = MOOD_START
	combo = 0
	best = 0
	_greeted = 0
	_playing = false
	_lag = 0.0
	for note in notes:
		note.grade = -1
	_far.stop()
	_on_stage = true
	_camera.make_current()
	_place_camera()


## The player presses a button. Returns the grade.
func press(lane: int) -> int:
	if not dancing:
		return -1
	var now := time - _lag
	for note in notes:
		if note.grade >= 0 or note.lane != lane:
			continue
		var off := now - note.at
		if off < -CLOSE:
			break
		if off > CLOSE:
			continue
		# Always late by the same time? Then the phone is late, not the player.
		_lag = clampf(_lag + off * 0.15, -0.06, 0.22)
		_judge(note, 2 if absf(off) <= PERFECT else 1)
		return note.grade
	return -1


func _judge(note: Note, grade: int) -> void:
	note.grade = grade
	mood = clampf(mood + MOOD[grade], 0.0, 1.0)
	combo = combo + 1 if grade > 0 else 0
	best = maxi(best, combo)
	if grade == 0:
		_duck = 0.35
	judged.emit(note.lane, grade)
	if mood <= 0.0:
		_stop(false)


## From 0 to 1: how much of the song was right.
func score() -> float:
	var sum := 0.0
	for note in notes:
		sum += [0.0, 0.8, 1.0][maxi(note.grade, 0)]
	return sum / notes.size()


func _stop(won: bool) -> void:
	dancing = false
	_song.stop()
	if won:
		fireworks()
		_far.volume_db = -9.0
		_far.play()
	danced.emit(won)


## Back to an ordinary street.
func close() -> void:
	dancing = false
	_on_stage = false
	_song.stop()
	_voice.stop()
	_far.volume_db = 0.0
	show_level(0)
	night(0.0)


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	if _night != _night_wanted:
		_night = move_toward(_night, _night_wanted, delta / 7.0)
		_apply_night()
	if _headlight != null:
		_headlight.visible = _night > 0.1 and not is_on_stage()
		if _headlight.visible:
			var pose := _vehicle.get_global_transform_interpolated()
			var ahead := -(pose.basis.z * Vector3(1, 0, 1)).normalized()
			_headlight.global_transform = Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)), Vector3(pose.origin.x, 0.09, pose.origin.z) + ahead * 9.5)
	if dancing:
		_run_song(delta)
	else:
		_steps += delta * _tempo / 60.0
	beat = pow(1.0 - fposmod(_steps, 1.0), 2.5) if is_on_stage() else 0.0
	if level >= 4 and _vehicle.global_position.distance_to(global_position) < SEEN:
		_dance()
	if _on_stage:
		_place_camera()


## From the first beat until the street is an ordinary street again.
func is_on_stage() -> bool:
	return _on_stage


func look() -> void:
	_camera.make_current()


func _run_song(delta: float) -> void:
	time += delta
	if time >= 0.0 and not _playing:
		_playing = true
		time = 0.0
		_song.play()
	if follow_music and _song.playing:
		var heard := _song.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var off := heard - time
		time += off if absf(off) > 0.25 else off * minf(delta * 4.0, 1.0)
	_steps = maxf(time, -LEAD_IN) * _tempo / 60.0
	_duck = maxf(_duck - delta, 0.0)
	VehicleAudio.set_volume(_song, -8.0 if _duck > 0.0 else -1.0)
	for note in notes:
		if note.at > time:
			break
		if note.grade < 0 and time - _lag > note.at + CLOSE:
			_judge(note, 0)
			if not dancing:
				return
	if _greeted < _cheers.size() and time >= _cheers[_greeted]:
		_greet(_greeted)
		_greeted += 1
	if time > _end:
		_stop(true)


func _greet(number: int) -> void:
	if friends.is_empty():
		return
	var colonia: Colonias.Colonia = friends[number % friends.size()]
	var path := CHEER_PATH % colonia.id
	if ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.play()
	cheered.emit(colonia.name)


func _place_camera() -> void:
	var sway := sin(_steps * 0.13)
	_camera.look_at_from_position(global_transform * Vector3(sway * 2.4, 5.2 + sin(_steps * 0.09) * 0.35, 17.5), global_transform * Vector3(sway * 0.5, 1.7, -2.0))


## Two steps to one side and two to the other. The better the mood, the higher they jump.
func _dance() -> void:
	var heat := lerpf(0.5, 1.35, mood) if dancing else 0.9
	for i in KINDS.size():
		var group := _dancers[i] as Array
		for k in group.size():
			var who: Array = group[k]
			var phase: float = (_steps - float(who[1])) * PI
			var bounce: float = absf(sin(phase)) * 0.2 * heat * who[2]
			var turned := Basis.from_euler(Vector3(0, PI + sin(phase * 0.25) * 0.7 * who[3], sin(phase * 0.5) * 0.13 * heat))
			var pose := Transform3D(turned.scaled(Vector3(1.0, 1.0 + bounce * 0.35, 1.0)), (who[0] as Vector3) + Vector3(sin(phase * 0.5) * 0.17 * who[3], bounce, 0))
			_crowd[i * 2].multimesh.set_instance_transform(k, pose)
			_crowd[i * 2 + 1].multimesh.set_instance_transform(k, pose)
	for i in _cast.size():
		var phase := (_steps + i * 0.07) * PI
		_cast[i].position.y = HEIGHT + absf(sin(phase)) * 0.14 * heat
		_cast[i].rotation = Vector3(0, PI + sin(phase * 0.5) * 0.35, sin(phase * 0.5) * 0.08)
	for i in _beams.size():
		_beams[i].rotation = Vector3(-0.75 + 0.25 * sin(_steps * 0.4 + i), 0, sin(_steps * 0.5 + i * 1.7) * 0.5)
