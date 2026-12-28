class_name ArcadeVehicle
extends RigidBody3D
## Arcade driving: four ray-cast springs hold the body up, and steering, grip and
## engine act on the whole body. Forward is -Z. All tuning is in data/vehicles.

signal landed(impact: float)
signal crashed(impact: float)
signal drift_started
## The driver changed to another vehicle.
signal changed

const LAYER_GROUND := 1
const LAYER_WALL := 2
const LAYER_PROP := 4
const LAYER_POST := 16
const FLIP_SECONDS := 1.5
const FLIP_DRIFT_SECONDS := 0.3
## How hard water holds the vehicle back, for each (m/s)², and the most it can do.
const WATER_DRAG := 0.038
const WATER_MOST := 13.0

var spec: VehicleSpec
## Driver input: throttle and brake 0..1, steer -1 (left) to 1 (right).
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var drift := false
## El Sonido pushes: faster, and nothing slows the vehicle down much.
var boost := false

var gearbox: Gearbox
var forward_speed := 0.0
var slip_speed := 0.0
var steer_angle := 0.0
var is_drifting := false
var drift_side := 1.0
## Angle between where the vehicle points and where it goes. Positive: sliding left.
var slide_angle := 0.0
var grounded_wheels := 0
var ground_normal := Vector3.UP
## Distance from each wheel anchor down to the wheel center.
var wheel_drop: Array[float] = [0.0, 0.0, 0.0, 0.0]
var local_acceleration := Vector3.ZERO
## Potholes as Vector3(x, z, radius); set by the world.
var potholes: Array[Vector3] = []
var pothole_depth := 0.16

## Set by the rain: how wet the street is, from 0 to 1, and how deep the water here, in meters.
var wet := 0.0
var water := 0.0

var _box := BoxShape3D.new()
var _shape := CollisionShape3D.new()
var _anchors: Array[Vector3] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _last_velocity := Vector3.ZERO
## Seconds since the wheels left the ground.
var air_time := 0.0
var _flipped_time := 0.0
var _drift_blend := 0.0
var _flip_time := 0.0
var _safe_transform := Transform3D.IDENTITY


func setup(vehicle_spec: VehicleSpec) -> void:
	gearbox = Gearbox.new(vehicle_spec)
	gearbox.launched.connect(_on_launch)
	can_sleep = false
	collision_layer = 8
	collision_mask = LAYER_GROUND | LAYER_WALL | LAYER_PROP | LAYER_POST
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.45, 0)
	contact_monitor = true
	max_contacts_reported = 4
	var surface := PhysicsMaterial.new()
	surface.friction = 0.05
	surface.bounce = 0.15
	physics_material_override = surface
	_shape.shape = _box
	add_child(_shape)
	_ray.collision_mask = LAYER_GROUND
	_ray.exclude = [get_rid()]
	_fit(vehicle_spec)


## Drive something else from now on, in the same place.
func change(vehicle_spec: VehicleSpec) -> void:
	_fit(vehicle_spec)
	is_drifting = false
	_drift_blend = 0.0
	changed.emit()


func _fit(vehicle_spec: VehicleSpec) -> void:
	spec = vehicle_spec
	_anchors = spec.wheel_anchors()
	gearbox.fit(spec)
	mass = spec.mass
	_box.size = spec.collision_size
	_shape.position.y = spec.collision_height


## Put the vehicle somewhere, standing still.
func place(where: Transform3D) -> void:
	global_transform = where
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	_flipped_time = 0.0
	_drift_blend = 0.0
	is_drifting = false
	air_time = 0.0
	if gearbox != null:
		gearbox.reset()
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
	var pull := gearbox.update(delta, forward_speed, throttle, brake, grounded_wheels >= 2, is_drifting)
	if grounded_wheels >= 2:
		if air_time > 0.25:
			landed.emit(air_time)
		air_time = 0.0
		_drive(delta, pull)
	else:
		air_time += delta
		# A small hop must not end a drift.
		if air_time > 0.35:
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


## The start after revving with the brake on.
func _on_launch(quality: float) -> void:
	linear_velocity += -global_basis.z * lerpf(1.5, 6.5, quality)


## "pull" is the strength of the gear, or zero between two gears.
func _drive(delta: float, pull: float) -> void:
	var forward := (-global_basis.z).slide(ground_normal).normalized()
	var right := forward.cross(ground_normal)
	forward_speed = linear_velocity.dot(forward)
	slip_speed = linear_velocity.dot(right)

	# Engine, brake and reverse.
	var push := 0.0
	if throttle > 0.0:
		var top := spec.boost_speed if boost else spec.max_speed
		var ratio := clampf(forward_speed / top, 0.0, 1.2)
		if boost:
			push += spec.boost_acceleration * (1.0 - ratio * ratio)
		else:
			push += throttle * spec.acceleration * pull * (1.0 - ratio * ratio * ratio)
		if forward_speed < 0.0:
			push += spec.brake_deceleration * 0.5
	if gearbox.revving:
		# Brake and gas together: hold still and let the engine scream.
		push = -signf(forward_speed) * minf(spec.brake_deceleration, absf(forward_speed) / delta)
	elif brake > 0.0:
		if forward_speed > 0.5:
			push -= brake * minf(spec.brake_deceleration * (1.0 - 0.25 * wet), forward_speed / delta)
		elif forward_speed > -spec.reverse_speed:
			push -= brake * spec.acceleration * 0.7
	if throttle == 0.0 and brake == 0.0:
		push -= signf(forward_speed) * minf(spec.coast_deceleration, absf(forward_speed) / delta)
	if water > 0.02:
		push -= signf(forward_speed) * minf(WATER_DRAG * clampf(water / spec.wade, 0.0, 1.6) * forward_speed * forward_speed, WATER_MOST)
	apply_central_force(forward * push * mass)

	_update_drift(delta)
	var loose := _drift_blend

	# Tires cancel sideways speed, up to a limit.
	var wanted := slip_speed * (1.0 - exp(-spec.grip * (1.0 - 0.35 * wet) * delta))
	var limit := spec.max_lateral_acceleration * (1.0 - 0.22 * wet) * delta
	apply_central_impulse(-right * clampf(wanted, -limit, limit) * mass * (1.0 - loose))

	# Steering sets a turn rate: tight when slow, limited by grip when fast.
	steer_angle = move_toward(steer_angle, steer, spec.steer_response * delta)
	var speed := absf(forward_speed)
	var turn_rate := minf(speed / spec.turn_radius, spec.max_lateral_acceleration * 0.8 / maxf(speed, 1.0))
	var target := -steer_angle * turn_rate * signf(forward_speed)
	var response := spec.yaw_response

	var flat := linear_velocity.slide(ground_normal)
	var travel := flat.length()
	if loose > 0.0 and travel > 1.0:
		var course := flat / travel
		slide_angle = forward.signed_angle_to(course, ground_normal)
		# The path bends toward the inside of the drift. Steering in tightens it,
		# steering out opens it. Turning the speed, not braking it, keeps it flowing.
		var inward := clampf(steer * drift_side, -1.0, 1.0)
		var bend := -drift_side * spec.drift_pull * (0.6 + 0.4 * inward) / maxf(travel, 5.0)
		if not is_drifting:
			# Let the speed follow the nose while the tires bite again.
			bend = -slide_angle * 5.0
		var drag := spec.drift_drag * (1.0 if is_drifting else 0.3)
		var turned := course.rotated(ground_normal, bend * loose * delta) * maxf(travel - drag * loose * delta, 0.0)
		apply_central_impulse((turned - flat) * mass)
		if is_drifting:
			# The nose swings to an angle that the player holds with the wheel;
			# gas opens the angle a little, lifting closes it.
			var angle := spec.drift_angle + spec.drift_angle_range * inward + 0.1 * (throttle - 0.5) + 0.12 * brake
			var swing := bend - (drift_side * angle - slide_angle) * spec.drift_response
			target = lerpf(target, swing, loose)
			response = lerpf(response, 11.0, loose)
	else:
		slide_angle = 0.0
	var current := angular_velocity.dot(ground_normal)
	angular_velocity += ground_normal * (target - current) * (1.0 - exp(-response * delta))


## Start, keep, flip or end a drift. drift_side is 1 for a right-hand drift.
func _update_drift(delta: float) -> void:
	var wants := drift and forward_speed > spec.drift_min_speed * (0.6 if is_drifting else 1.0)
	if is_drifting:
		is_drifting = wants
		# Holding the wheel hard the other way swings into the opposite drift.
		_flip_time = _flip_time + delta if steer * drift_side < -0.75 else 0.0
		if _flip_time > FLIP_DRIFT_SECONDS:
			_start_drift(-drift_side)
	elif wants and absf(steer) > 0.12:
		_start_drift(signf(steer))
	var time := spec.drift_enter_time if is_drifting else spec.drift_exit_time
	_drift_blend = move_toward(_drift_blend, 1.0 if is_drifting else 0.0, delta / time)


func _start_drift(side: float) -> void:
	is_drifting = true
	drift_side = side
	_flip_time = 0.0
	angular_velocity += ground_normal * -side * spec.drift_kick
	linear_velocity += ground_normal * spec.drift_hop
	drift_started.emit()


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
