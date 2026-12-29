class_name Planes
extends Node3D
## Planes on their way to the airport of Mexico City. They come in low along the north of Neza, on
## the real line of the runway, and one can see them from far away in the south.

const DATA_PATH := "res://data/traffic/planes.json"
const SOUND: AudioStreamWAV = preload("res://assets/audio/placeholder_plane_loop.wav")
## The camera sees 320 m. What is farther away is drawn smaller and closer, which looks the same.
const SEEN_AT := 240.0
const WHEELS_DOWN := 14.0

var rules := {}
## Meters to the runway, or less than 0 without a plane.
var left := -1.0
## Where the plane really is.
var place := Vector3.ZERO

var _camera: Camera3D
var _wait := 0.0
var _way := Vector3.ZERO
var _runway := Vector3.ZERO
var _looks: Array[ArrayMesh] = []
var _node := MeshInstance3D.new()
var _jet := AudioStreamPlayer.new()


func setup(camera: Camera3D) -> void:
	_camera = camera
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rules = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var heading := deg_to_rad(float(rules.heading))
	_way = Vector3(sin(heading), 0, -cos(heading))
	for paint: Array in rules.paints:
		_looks.append(model(Color(str(paint[0])), Color(str(paint[1]))).build())
	_node.material_override = Toon.sky_things()
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.hide()
	add_child(_node)
	_jet.stream = CitySound.make_loop(SOUND)
	add_child(_jet)
	_wait = float(rules.first)


func start() -> void:
	left = float(rules.from)
	var runway: Array = rules.runways[randi() % rules.runways.size()]
	_runway = Vector3(runway[0], 0, runway[1])
	_node.mesh = _looks[randi() % _looks.size()]


func _process(delta: float) -> void:
	if _camera == null:
		return
	if left < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(rules.every[0], rules.every[1])
			start()
		return
	left -= float(rules.speed) * delta
	if left < 0.0:
		_node.hide()
		_jet.stop()
		return
	place = _runway - _way * left + Vector3.UP * (left * tan(deg_to_rad(float(rules.slope))) + WHEELS_DOWN)
	var eye := _camera.global_position
	var away := place - eye
	var far := maxf(away.length(), 1.0)
	var closer := minf(SEEN_AT / far, 1.0)
	_node.visible = true
	# The nose points a bit up while it goes down.
	var pose := Basis.looking_at(_way) * Basis(Vector3.RIGHT, deg_to_rad(3.0))
	_node.global_transform = Transform3D(pose.scaled(Vector3.ONE * closer * float(rules.size)), eye + away * closer)
	_listen(away, far, delta)


func _listen(away: Vector3, far: float, delta: float) -> void:
	var heard := float(rules.heard)
	if far > heard:
		_jet.stop()
		return
	# Loud above the roofs, and only a murmur two kilometers away.
	var loud := -5.0 - 20.0 * log(maxf(far, 130.0) / 130.0) / log(10.0)
	loud -= 24.0 * clampf(far / heard * 2.0 - 1.0, 0.0, 1.0)
	if not _jet.playing:
		_jet.volume_db = loud
		_jet.play()
	_jet.volume_db = move_toward(_jet.volume_db, loud, delta * 12.0)
	# Higher while it comes, lower when it leaves.
	_jet.pitch_scale = 1.0 - 0.16 * away.normalized().dot(_way)


## A small jet with an invented paint. The nose points to -Z.
static func model(body: Color, tail: Color) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var steel := Color("8c93a8")
	var glass := Color("33405e")
	mesh.cylinder(Vector3(0, 0, 13), Vector3(0, 0, -13), 1.95, 10, body)
	mesh.cylinder(Vector3(0, 0, -13), Vector3(0, -0.35, -17.4), 1.95, 10, body, 0.45)
	mesh.cylinder(Vector3(0, 0, 13), Vector3(0, 1.1, 20), 1.95, 10, body, 0.35)
	mesh.box(Vector3(0, 0.85, -15.0), Vector3(1.7, 0.55, 1.2), glass)
	for side: float in [-1.0, 1.0]:
		# The windows, and a stripe under them.
		mesh.box(Vector3(side * 1.86, 0.55, 0), Vector3(0.18, 0.42, 23), glass)
		mesh.box(Vector3(side * 1.92, -0.1, 0), Vector3(0.12, 0.38, 25), tail)
		_wing(mesh, side, Vector3(1.4, -0.9, 0), 17.0, 6.4, 1.9, 7.4, 1.3, body.darkened(0.12))
		_wing(mesh, side, Vector3(0.4, 1.1, 16.6), 6.4, 3.2, 1.3, 3.0, 0.4, tail)
		mesh.cylinder(Vector3(side * 5.8, -2.0, 1.4), Vector3(side * 5.8, -2.0, -2.8), 0.95, 8, steel, 1.15, glass)
		mesh.box(Vector3(side * 2.4, -3.0, 2.2), Vector3(0.8, 1.7, 1.2), glass)
	mesh.box(Vector3(0, -2.9, -11.5), Vector3(0.6, 1.6, 0.9), glass)
	# The fin.
	mesh.prism(PackedVector3Array([Vector3(-0.22, 1.2, 20), Vector3(0.22, 1.2, 20), Vector3(0.22, 1.6, 13.2), Vector3(-0.22, 1.6, 13.2)]),
			PackedVector3Array([Vector3(-0.12, 8.2, 21.6), Vector3(0.12, 8.2, 21.6), Vector3(0.12, 8.2, 18.8), Vector3(-0.12, 8.2, 18.8)]), tail)
	return mesh


## One wing, swept back, with a flat top and bottom.
static func _wing(mesh: MeshBuilder, side: float, root: Vector3, long: float, deep: float, tip: float, back: float, up: float, color: Color) -> void:
	var base := Vector3(root.x * side, root.y, root.z)
	var a := base + Vector3(0, 0, -deep * 0.5)
	var b := base + Vector3(0, 0, deep * 0.5)
	var c := base + Vector3(side * long, up, back - deep * 0.5 + tip)
	var d := base + Vector3(side * long, up, back - deep * 0.5)
	var thick := Vector3(0, 0.3, 0)
	if side > 0.0:
		mesh.quad(b + thick, c + thick, d + thick, a + thick, color)
		mesh.quad(a - thick, d - thick, c - thick, b - thick, color.darkened(0.2))
	else:
		mesh.quad(a + thick, d + thick, c + thick, b + thick, color)
		mesh.quad(b - thick, c - thick, d - thick, a - thick, color.darkened(0.2))
