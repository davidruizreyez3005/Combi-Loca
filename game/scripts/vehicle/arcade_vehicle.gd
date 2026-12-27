class_name ArcadeVehicle
extends RigidBody3D
## Arcade driving: four ray-cast springs hold the body up, and steering, grip and
## engine act on the whole body. Forward is -Z. All tuning is in data/vehicles.

signal landed(impact: float)
signal crashed(impact: float)

const LAYER_GROUND := 1
const LAYER_WALL := 2
const LAYER_PROP := 4
const FLIP_SECONDS := 1.5

var spec: VehicleSpec
## Driver input: throttle and brake 0..1, steer -1 (left) to 1 (right).
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var drift := false

var forward_speed := 0.0
var slip_speed := 0.0
var steer_angle := 0.0
var is_drifting := false
var grounded_wheels := 0
var ground_normal := Vector3.UP
## Distance from each wheel anchor down to the wheel center.
var wheel_drop: Array[float] = [0.0, 0.0, 0.0, 0.0]
var local_acceleration := Vector3.ZERO
## Potholes as Vector3(x, z, radius); set by the world.
var potholes: Array[Vector3] = []
var pothole_depth := 0.16

var _anchors: Array[Vector3] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _last_velocity := Vector3.ZERO
var _air_time := 0.0
var _flipped_time := 0.0
var _safe_transform := Transform3D.IDENTITY


func setup(vehicle_spec: VehicleSpec) -> void:
	spec = vehicle_spec
	_anchors = spec.wheel_anchors()
	mass = spec.mass
	can_sleep = false
	collision_layer = 8
	collision_mask = LAYER_GROUND | LAYER_WALL | LAYER_PROP
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.45, 0)
	contact_monitor = true
	max_contacts_reported = 4
	var surface := PhysicsMaterial.new()
	surface.friction = 0.05
	surface.bounce = 0.15
	physics_material_override = surface
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = spec.collision_size
	shape.shape = box
	shape.position.y = spec.collision_height
	add_child(shape)
	_ray.collision_mask = LAYER_GROUND
	_ray.exclude = [get_rid()]


## Put the vehicle somewhere, standing still.
func place(where: Transform3D) -> void:
	global_transform = where
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	_flipped_time = 0.0
	_safe_transform = where
	reset_physics_interpolation()


## Put the vehicle back on its wheels at the last good position.
func recover() -> void:
	var heading := _safe_transform.basis.get_euler().y
	place(Transform3D(Basis(Vector3.UP, heading), _safe_transform.origin + Vector3.UP * 0.4))


func _physics_process(delta: float) -> void:
	if spec == null:
		return
	var acceleration := (linear_velocity - _last_velocity) / delta
	local_acceleration = global_basis.inverse() * acceleration
	var hit := Vector2(acceleration.x, acceleration.z).length() * delta
	if hit > 3.0 and get_contact_count() > 0:
		crashed.emit(hit)
	_last_velocity = linear_velocity

	_update_suspension()
	apply_central_force(Vector3.DOWN * spec.extra_gravity * mass)
	if grounded_wheels >= 2:
		if _air_time > 0.25:
			landed.emit(_air_time)
		_air_time = 0.0
		_drive(delta)
	else:
		_air_time += delta
		is_drifting = false
	_stay_upright(delta)
	_check_flipped(delta)


func _update_suspension() -> void:
	var up := global_basis.y
	var space := get_world_3d().direct_space_state
	var reach := spec.suspension_length + spec.wheel_radius
	# Spring rate from the frequency the body should bounce at.
	var omega := TAU * spec.suspension_frequency
	var stiffness := mass * 0.25 * omega * omega
	var damping := 2.0 * spec.suspension_damping * mass * 0.25 * omega
	var normals := Vector3.ZERO
	grounded_wheels = 0
	for i in 4:
		var origin := global_transform * _anchors[i]
		_ray.from = origin + up * 0.3
		_ray.to = origin - up * (reach + pothole_depth)
		var hit := space.intersect_ray(_ray)
		var length := reach
		if not hit.is_empty():
			length = origin.distance_to(hit.position) * signf((origin - hit.position).dot(up))
			length += _pothole_at(hit.position)
		if length >= reach:
			wheel_drop[i] = spec.suspension_length
			continue
		grounded_wheels += 1
		normals += hit.normal
		var arm: Vector3 = hit.position - global_position
		var point_velocity := linear_velocity + angular_velocity.cross(arm - global_basis * center_of_mass)
		var push := stiffness * (reach - length) - damping * point_velocity.dot(up)
		if push > 0.0:
			apply_force(up * minf(push, mass * 40.0), arm)
		wheel_drop[i] = maxf(length - spec.wheel_radius, -0.05)
	ground_normal = normals.normalized() if grounded_wheels > 0 else Vector3.UP


func _pothole_at(point: Vector3) -> float:
	for hole in potholes:
		if Vector2(point.x - hole.x, point.z - hole.y).length_squared() < hole.z * hole.z:
			return pothole_depth
	return 0.0


func _drive(delta: float) -> void:
	var forward := (-global_basis.z).slide(ground_normal).normalized()
	var right := forward.cross(ground_normal)
	forward_speed = linear_velocity.dot(forward)
	slip_speed = linear_velocity.dot(right)

	# Engine, brake and reverse.
	var push := 0.0
	if throttle > 0.0:
		var ratio := clampf(forward_speed / spec.max_speed, 0.0, 1.0)
		push += throttle * spec.acceleration * (1.0 - ratio * ratio)
		if forward_speed < 0.0:
			push += spec.brake_deceleration * 0.5
	if brake > 0.0:
		if forward_speed > 0.5:
			push -= brake * minf(spec.brake_deceleration, forward_speed / delta)
		elif forward_speed > -spec.reverse_speed:
			push -= brake * spec.acceleration * 0.7
	if throttle == 0.0 and brake == 0.0:
		push -= signf(forward_speed) * minf(spec.coast_deceleration, absf(forward_speed) / delta)
	apply_central_force(forward * push * mass)

	# A drift starts with the button and a turn, and ends when the slide is over.
	if drift and forward_speed > spec.drift_min_speed and absf(steer) > 0.2:
		is_drifting = true
	elif forward_speed < spec.drift_min_speed * 0.6 or (not drift and absf(slip_speed) < 1.2):
		is_drifting = false

	# Tires cancel sideways speed, up to a limit.
	var grip := spec.drift_grip if is_drifting else spec.grip
	var wanted := slip_speed * (1.0 - exp(-grip * delta))
	var limit := spec.max_lateral_acceleration * delta
	apply_central_impulse(-right * clampf(wanted, -limit, limit) * mass)

	# Steering sets a turn rate: tight when slow, limited by grip when fast.
	steer_angle = move_toward(steer_angle, steer, spec.steer_response * delta)
	var speed := absf(forward_speed)
	var turn_rate := minf(speed / spec.turn_radius, spec.max_lateral_acceleration * 0.8 / maxf(speed, 1.0))
	if is_drifting:
		turn_rate *= spec.drift_turn_boost
	var target := -steer_angle * turn_rate * signf(forward_speed)
	var current := angular_velocity.dot(ground_normal)
	angular_velocity += ground_normal * (target - current) * (1.0 - exp(-spec.yaw_response * delta))


## Lean the body back toward the ground normal, so it rarely rolls over.
func _stay_upright(delta: float) -> void:
	var tilt := global_basis.y.cross(ground_normal)
	var spin := angular_velocity - ground_normal * angular_velocity.dot(ground_normal)
	var strength := 6.0 if grounded_wheels >= 2 else 14.0
	angular_velocity += (tilt * strength - spin * 2.5) * delta


func _check_flipped(delta: float) -> void:
	if global_position.y < -20.0:
		recover()
		return
	if global_basis.y.y < 0.4 and linear_velocity.length() < 3.0:
		_flipped_time += delta
		if _flipped_time > FLIP_SECONDS:
			recover()
	else:
		_flipped_time = 0.0
		if grounded_wheels == 4 and global_basis.y.y > 0.95:
			_safe_transform = global_transform
