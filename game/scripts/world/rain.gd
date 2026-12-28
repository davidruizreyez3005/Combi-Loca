class_name Rain
extends Node3D
## The rainy season. The clouds come, the streets get wet, and in the 14 zones where the city says
## that it floods the water rises, as deep as its risk atlas says. It drains after the rain.
## The zones are in floods.json, written by tools/osm/floods.py.

signal began
signal ended
## The water of a zone is high enough to go around it, or gone.
signal flooded_changed(depths: Dictionary)
## The player drives into a flooded zone, or out of it (then the name is empty).
signal entered(name: String, depth: float)
## The player goes fast through deep water. "first" is true for the first splash of a puddle.
signal splashed(at: Vector3, first: bool)

enum Weather { SOMETIMES, POURING, DRY }

const PATH := "res://data/world/neza/floods.json"
const RULES := "res://data/weather/rain.json"
const RAIN_SHADER: Shader = preload("res://shaders/rain.gdshader")
const RAIN: AudioStreamWAV = preload("res://assets/audio/placeholder_rain_loop.wav")
const WADE: AudioStreamWAV = preload("res://assets/audio/placeholder_wade_loop.wav")
const SPLASH: AudioStreamWAV = preload("res://assets/audio/placeholder_splash.wav")
const THUNDER: AudioStreamWAV = preload("res://assets/audio/placeholder_thunder.wav")
## The shore: from this far outside of a zone the water gets deeper, up to this far inside.
const SHORE_OUT := 13.0
const SHORE_IN := 17.0
## How far the surface goes under the street at the shore.
const SINK := 0.05
const SEE := 330.0
const DROPS := [110, 190, 320]
## Share of the full depth from which on routes go around, and below which they come back.
const HIGH := 0.4
const LOW := 0.2

class Zone:
	var name := ""
	var depth := 0.0
	var outline := PackedVector2Array()
	var edges := PackedInt32Array()
	var box := Rect2()
	var middle := Vector2.ZERO
	var surface: MeshInstance3D

var rules := {}
var zones: Array[Zone] = []
## It is raining, or the rain is about to come.
var pouring := false
## How hard it rains, from 0 to 1.
var fall := 0.0
## How high the water stands, from 0 to 1.
var water := 0.0
var here := ""
## Returns true while there may be no rain, for example during a story mission.
var is_held := func() -> bool: return false

var _player: ArcadeVehicle
var _camera: Camera3D
var _wait := 0.0
var _was: int = -1
var _high := false
var _shown := -1.0
var _look := 0.0
var _splash_wait := 0.0
var _splashes := 0
var _thunder_wait := 8.0
var _drops := MeshInstance3D.new()
var _spray: Array[CPUParticles3D] = []
var _wake: MeshInstance3D
var _trail: MeshInstance3D
var _rain_sound: AudioStreamPlayer
var _wade_sound: AudioStreamPlayer
var _splash_sound: AudioStreamPlayer
var _thunder_sound: AudioStreamPlayer
var _last_camera := Vector3.ZERO
var _travel := Vector3.ZERO


static func load_zones() -> Array[Zone]:
	var out: Array[Zone] = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for info: Dictionary in data.zones:
		var zone := Zone.new()
		zone.name = info.name
		zone.depth = info.depth
		zone.edges = PackedInt32Array(info.edges)
		for corner: Array in info.outline:
			zone.outline.append(Vector2(corner[0], corner[1]))
			zone.middle += Vector2(corner[0], corner[1]) / info.outline.size()
		zone.box = Rect2(zone.outline[0], Vector2.ZERO)
		for corner in zone.outline:
			zone.box = zone.box.expand(corner)
		zone.box = zone.box.grow(SHORE_OUT * 2.0)
		out.append(zone)
	return out


func setup(player: ArcadeVehicle, camera: Camera3D) -> void:
	_player = player
	_camera = camera
	rules = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	zones = load_zones()
	_wait = _between(rules.first)
	for zone in zones:
		zone.surface = _make_surface(zone)
		add_child(zone.surface)
	_make_drops()
	_make_spray()
	_make_wake()
	_rain_sound = _loop(RAIN)
	_wade_sound = _loop(WADE)
	_splash_sound = _once(SPLASH, -5.0)
	_thunder_sound = _once(THUNDER, -9.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("settings")
	apply_settings()
	stop_now()


## Dry at once, for example before a story mission or a jump to the stage.
func stop_now() -> void:
	pouring = false
	fall = 0.0
	water = 0.0
	_look = 0.0
	_show()
	_check_water()
	_feel()


## Right away with everything, for pictures and tests.
func pour_now() -> void:
	pouring = true
	_wait = 9999.0
	fall = 1.0
	water = 1.0
	_look = 0.0
	_show()
	_check_water()
	_feel()


func apply_settings() -> void:
	if _was == GameSettings.weather:
		return
	if _was >= 0 and GameSettings.weather == Weather.SOMETIMES:
		_wait = _between(rules.rains if pouring else rules.first)
	_was = GameSettings.weather


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_follow_clouds(delta)
	fall = move_toward(fall, 1.0 if pouring else 0.0, delta / float(rules.fade))
	if pouring and fall > 0.6:
		water = minf(water + delta / float(rules.fill), 1.0)
	elif not pouring:
		water = maxf(water - delta / float(rules.drain) * (12.0 if is_held.call() else 1.0), 0.0)
	_check_water()
	_feel()
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_show()
	_drive_through(delta)


func _follow_clouds(delta: float) -> void:
	var before := pouring
	if is_held.call() or GameSettings.weather == Weather.DRY:
		pouring = false
		_wait = maxf(_wait, 60.0)
	elif GameSettings.weather == Weather.POURING:
		pouring = true
	else:
		_wait -= delta
		if _wait <= 0.0:
			pouring = not pouring
			_wait = _between(rules.rains if pouring else rules.pause)
	if pouring != before:
		if pouring:
			_thunder_wait = 1.5
			began.emit()
		else:
			ended.emit()


## Meters of water at a place. On a ramp or a bridge there is less, or none.
func depth_at(at: Vector3) -> float:
	if water <= 0.0:
		return 0.0
	var flat := Vector2(at.x, at.z)
	for zone in zones:
		if zone.box.has_point(flat):
			var surface := _shore(zone, flat) * (zone.depth * water + SINK) - SINK
			if surface > 0.0:
				return maxf(surface - maxf(at.y, 0.0), 0.0)
	return 0.0


func zone_at(at: Vector3) -> Zone:
	var flat := Vector2(at.x, at.z)
	for zone in zones:
		if zone.box.has_point(flat) and Geometry2D.is_point_in_polygon(flat, zone.outline):
			return zone
	return null


## From 0 at the shore to 1 where it is deep.
static func _shore(zone: Zone, at: Vector2) -> float:
	var inside := Geometry2D.is_point_in_polygon(at, zone.outline)
	var away := INF
	for i in zone.outline.size():
		var close := Geometry2D.get_closest_point_to_segment(at, zone.outline[i], zone.outline[(i + 1) % zone.outline.size()])
		away = minf(away, close.distance_to(at))
	return clampf(((away if inside else -away) + SHORE_OUT) / (SHORE_OUT + SHORE_IN), 0.0, 1.0)


## Routes and traffic learn about the water only when it is high, and when it is gone.
func _check_water() -> void:
	var high := water > (LOW if _high else HIGH)
	if high == _high:
		return
	_high = high
	flooded_changed.emit(depths())


## Meters of water by street.
func depths() -> Dictionary:
	var out := {}
	if _high:
		for zone in zones:
			for edge in zone.edges:
				out[edge] = zone.depth
	return out


func is_flooded() -> bool:
	return _high


func _feel() -> void:
	_player.wet = clampf(maxf(fall, water * 1.5), 0.0, 1.0)
	_player.water = depth_at(_player.global_position)


# What one sees ------------------------------------------------------------------

func _show() -> void:
	if absf(_shown - fall) > 0.02 or (fall in [0.0, 1.0] and _shown != fall):
		_shown = fall
		Toon.set_rain(fall)
		Toon.water().set_shader_parameter("rain", fall)
		_drops.visible = fall > 0.0
		(_drops.material_override as ShaderMaterial).set_shader_parameter("amount", fall)
	var at := _player.global_position
	var flat := Vector2(at.x, at.z)
	var now := ""
	var deep := 0.0
	for zone in zones:
		zone.surface.visible = water > 0.0 and zone.box.grow(SEE).has_point(flat)
		if zone.surface.visible:
			zone.surface.scale.y = zone.depth * water + SINK
	var zone := zone_at(at) if water > 0.15 else null
	if zone != null:
		now = zone.name
		deep = zone.depth * water
	if now != here:
		here = now
		entered.emit(here, deep)


func _process(delta: float) -> void:
	if _player == null:
		return
	var at := _camera.global_position
	# A jump of the camera is not a trip.
	var speed := (at - _last_camera) / maxf(delta, 0.001)
	_last_camera = at
	if speed.length() < 90.0:
		_travel = _travel.lerp(speed, 1.0 - exp(-8.0 * delta))
	if _drops.visible:
		(_drops.material_override as ShaderMaterial).set_shader_parameter("travel", _travel)
	_hear(delta)
	_show_wake()


## Splashes at both sides, and the trick for whoever goes fast.
func _drive_through(delta: float) -> void:
	var fast := absf(_player.forward_speed)
	var deep := _player.water
	var on_street := _player.grounded_wheels >= 2
	var pose := _player.global_transform
	var spec := _player.spec
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# On a wet street the wheels only throw a mist.
		_spray[i].emitting = on_street and ((deep > 0.04 and fast > 4.0) or (fall > 0.4 and fast > 11.0))
		if _spray[i].emitting:
			var strong := clampf(deep / 0.3, 0.12, 1.0) * clampf(fast / 16.0, 0.3, 1.3)
			_spray[i].global_position = pose * Vector3(side * spec.wheel_half_track, 0.1, spec.wheel_front_z * 0.7 if deep > 0.04 else spec.wheel_rear_z)
			var out := (pose.basis.x * side * 1.1 + Vector3.UP * 1.25 - pose.basis.z * 0.5).normalized()
			_spray[i].direction = out
			_spray[i].initial_velocity_min = 3.0 * strong
			_spray[i].initial_velocity_max = 8.5 * strong
			_spray[i].scale_amount_max = 0.4 + 0.95 * strong
	_splash_wait = maxf(_splash_wait - delta, 0.0)
	if deep < 0.08:
		_splashes = 0
	elif fast > float(rules.splash_speed) and on_street and _splash_wait <= 0.0:
		_splash_wait = rules.splash_every
		_splash_sound.pitch_scale = randf_range(0.85, 1.15)
		_splash_sound.play()
		splashed.emit(_player.global_position, _splashes == 0)
		_splashes += 1


func _hear(delta: float) -> void:
	_volume(_rain_sound, fall * 0.3)
	var pace := clampf(absf(_player.forward_speed) / 12.0, 0.0, 1.0)
	_volume(_wade_sound, 0.42 * pace * clampf(_player.water / 0.2, 0.0, 1.0) + 0.1 * fall * pace)
	if fall > 0.3:
		_thunder_wait -= delta
		if _thunder_wait <= 0.0:
			_thunder_wait = _between(rules.thunder)
			_thunder_sound.pitch_scale = randf_range(0.75, 1.1)
			_thunder_sound.play()


## Foam around the vehicle, and two lines behind it.
func _show_wake() -> void:
	var fast := absf(_player.forward_speed)
	_wake.visible = _player.water > 0.05
	if not _wake.visible:
		return
	_trail.visible = fast > 2.5
	var pose := _player.get_global_transform_interpolated()
	var spec := _player.spec
	var forward := (-pose.basis.z * Vector3(1, 0, 1)).normalized()
	var turn := Basis(Vector3.UP, atan2(-forward.x, -forward.z))
	var beat := 1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.012)
	var long := spec.collision_size.z * (0.62 + 0.035 * minf(fast, 16.0))
	_wake.global_transform = Transform3D(turn * Basis.from_scale(Vector3(spec.collision_size.x * 0.66 * beat, 1.0, long)),
			Vector3(pose.origin.x, pose.origin.y + _player.water + 0.02, pose.origin.z))


# Building -----------------------------------------------------------------------

## The surface: a ring that comes up from under the street, and the flat water inside of it.
static func _make_surface(zone: Zone) -> MeshInstance3D:
	var outer := _offset(zone.outline, SHORE_OUT)
	var inner := _offset(zone.outline, -SHORE_IN)
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var many := outer.size()
	for i in many:
		points.append(Vector3(outer[i].x - zone.middle.x, 0.0, outer[i].y - zone.middle.y))
	for i in many:
		points.append(Vector3(inner[i].x - zone.middle.x, 1.0, inner[i].y - zone.middle.y))
	for i in many:
		var j := (i + 1) % many
		indices.append_array([i, j, many + j, i, many + j, many + i])
	for i in range(1, many - 1):
		indices.append_array([many, many + i, many + i + 1])
	# The front is on top, no matter which way the outline goes.
	if (points[indices[2]] - points[indices[0]]).cross(points[indices[1]] - points[indices[0]]).y < 0.0:
		indices.reverse()
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Toon.water()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(zone.middle.x, -SINK, zone.middle.y)
	node.hide()
	return node


## Every side moved outward by some meters, with the corners where the moved sides meet.
static func _offset(outline: PackedVector2Array, meters: float) -> PackedVector2Array:
	var many := outline.size()
	var middle := Vector2.ZERO
	for corner in outline:
		middle += corner / many
	var out := PackedVector2Array()
	for i in many:
		var a := outline[(i + many - 1) % many]
		var b := outline[i]
		var c := outline[(i + 1) % many]
		var first := a.direction_to(b).orthogonal()
		var second := b.direction_to(c).orthogonal()
		first *= signf(first.dot(b - middle))
		second *= signf(second.dot(b - middle))
		var corner: Variant = Geometry2D.line_intersects_line(a + first * meters, b - a, c + second * meters, b - c)
		out.append(corner if corner != null else b + first * meters)
	return out


func _make_drops() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var points := PackedVector3Array()
	var corners := PackedVector2Array()
	# From how much rain on each drop falls.
	var starts := PackedFloat32Array()
	var many: int = DROPS[GameSettings.quality]
	for i in many:
		var at := Vector3(random.randf(), random.randf(), random.randf())
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			points.append(at)
			corners.append(corner)
			starts.append(0.02 + 0.96 * float(i) / many)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_CUSTOM0] = starts
	arrays[Mesh.ARRAY_INDEX] = MeshBuilder.quad_indices(many)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_drops.mesh = mesh
	_drops.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 400, 40000))
	var material := ShaderMaterial.new()
	material.shader = RAIN_SHADER
	material.render_priority = 3
	_drops.material_override = material
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.hide()
	add_child(_drops)


func _make_spray() -> void:
	var puff := MeshBuilder.new()
	for i in 6:
		puff.triangle(Vector3.ZERO, Vector3(cos(TAU * i / 6), sin(TAU * i / 6), 0) * 0.5, Vector3(cos(TAU * (i + 1) / 6), sin(TAU * (i + 1) / 6), 0) * 0.5, Color.WHITE)
	var mesh := puff.build()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.albedo_color = Color("dfe9f7")
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.5))
	shrink.add_point(Vector2(0.3, 1))
	shrink.add_point(Vector2(1, 0))
	for i in 2:
		var spray := CPUParticles3D.new()
		spray.mesh = mesh
		spray.material_override = material
		spray.amount = [10, 16, 24][GameSettings.quality]
		spray.lifetime = 0.6
		spray.local_coords = false
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(0.25, 0.05, 0.25)
		spray.spread = 24.0
		spray.gravity = Vector3(0, -13.0, 0)
		spray.scale_amount_min = 0.2
		spray.scale_amount_curve = shrink
		spray.emitting = false
		add_child(spray)
		_spray.append(spray)


## Foam for a vehicle of 1 m on each side of the middle. The rain scales it.
func _make_wake() -> void:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var rings := 18
	for i in rings:
		var a := TAU * i / rings
		var b := TAU * (i + 1) / rings
		var strong := [0.75, 0.75, 0.0, 0.0]
		var spots := [Vector3(sin(a) * 0.86, 0, cos(a) * 0.86), Vector3(sin(b) * 0.86, 0, cos(b) * 0.86), Vector3(sin(b) * 1.24, 0, cos(b) * 1.12), Vector3(sin(a) * 1.24, 0, cos(a) * 1.12)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			points.append(spots[k])
			colors.append(Color(1, 1, 1, strong[k]))
	_wake = _foam(points, colors)
	add_child(_wake)
	points = PackedVector3Array()
	colors = PackedColorArray()
	for side: float in [-1.0, 1.0]:
		var spots := [Vector3(side * 0.92, 0, 0.5), Vector3(side * 1.05, 0, 0.45), Vector3(side * 2.3, 0, 2.2), Vector3(side * 2.05, 0, 2.2)]
		var strong := [0.55, 0.55, 0.0, 0.0]
		for k: int in [0, 1, 2, 0, 2, 3]:
			points.append(spots[k])
			colors.append(Color(1, 1, 1, strong[k]))
	_trail = _foam(points, colors)
	_wake.add_child(_trail)


static func _foam(points: PackedVector3Array, colors: PackedColorArray) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("e8f0fa")
	material.render_priority = 2
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := _once(CitySound.make_loop(stream), -60.0)
	player.play()
	player.stream_paused = true
	return player


func _once(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


static func _volume(player: AudioStreamPlayer, loud: float) -> void:
	var silent := loud < 0.004
	if player.stream_paused != silent:
		player.stream_paused = silent
	if not silent:
		VehicleAudio.set_volume(player, linear_to_db(loud))


static func _between(range_of: Array) -> float:
	return randf_range(range_of[0], range_of[1])
