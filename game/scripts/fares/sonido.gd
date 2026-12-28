class_name Sonido
extends Node3D
## El Sonido: the speakers on the roof. Tricks charge it. At full power it pushes the vehicle
## with pure bass: faster, cars fly out of the way, and the whole body jumps to the beat.

signal started
signal stopped

const RINGS := 3

var rules := {}
## From 0 to 1.
var charge := 0.35
var active := false
var beat := 0.0

var _vehicle: ArcadeVehicle
var _rings: Array[MeshInstance3D] = []
var _time := 0.0


func setup(vehicle: ArcadeVehicle, numbers: Dictionary) -> void:
	_vehicle = vehicle
	rules = numbers
	charge = rules.at_start
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Sound waves: thin rings that stand up and face the camera.
	var mesh := MeshBuilder.new()
	for i in 24:
		var a := Vector3(sin(TAU * i / 24.0), cos(TAU * i / 24.0), 0)
		var b := Vector3(sin(TAU * (i + 1) / 24.0), cos(TAU * (i + 1) / 24.0), 0)
		mesh.quad(a * 0.93, b * 0.93, b, a, UiStyle.YELLOW if i % 2 == 0 else UiStyle.PINK)
	var looks := mesh.build()
	for i in RINGS:
		var ring := MeshInstance3D.new()
		ring.mesh = looks
		ring.material_override = Toon.world()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.hide()
		add_child(ring)
		_rings.append(ring)


func fill(points: float) -> void:
	if not active:
		charge = minf(charge + points * float(rules.charge_per_point), 1.0)


func can_start() -> bool:
	return not active and charge >= float(rules.least)


func start() -> bool:
	if not can_start():
		return false
	active = true
	_time = 0.0
	_vehicle.boost = true
	# The first beat is a kick in the back.
	_vehicle.linear_velocity += -_vehicle.global_basis.z * float(rules.kick) + Vector3.UP * 1.2
	started.emit()
	return true


func stop() -> void:
	if active:
		active = false
		_vehicle.boost = false
		for ring in _rings:
			ring.hide()
		stopped.emit()


func _physics_process(delta: float) -> void:
	if not active:
		return
	charge -= delta / float(rules.seconds)
	if charge <= 0.0:
		charge = 0.0
		stop()


func _process(delta: float) -> void:
	if not active:
		beat = 0.0
		return
	_time += delta
	# 196 beats a minute: twice the tempo of the cumbia.
	var phase := fposmod(_time * 3.27, 1.0)
	beat = pow(1.0 - phase, 3.0)
	var pose := _vehicle.get_global_transform_interpolated()
	for i in RINGS:
		var age := fposmod(_time * 1.64 + float(i) / RINGS, 1.0)
		var size := 0.5 + age * 2.6
		_rings[i].visible = age < 0.9
		_rings[i].global_transform = Transform3D(pose.basis.scaled_local(Vector3(size, size, 1.0)), pose * Vector3(0, _vehicle.spec.rings_height, 0.6 + age * 2.4))
