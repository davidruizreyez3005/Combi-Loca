class_name ChaseCamera
extends Camera3D
## Follows the vehicle smoothly and stays out of walls. At speed it climbs and looks far ahead,
## over the speakers on the roof, so the player always sees the road that comes.

@export var distance := 7.6
@export var height := 3.9
@export var look_height := 1.5
## Added at full speed, in meters.
@export var fast_distance := 1.7
@export var fast_height := 1.9
@export var fast_look := 10.0
@export var base_fov := 58.0
@export var speed_fov := 12.0
@export var boost_fov := 7.0
## The climb is complete at this speed in m/s. 22 is 80 km/h.
@export var fast_from := 9.0
@export var fast_at := 22.0

var target: ArcadeVehicle

var _heading := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0
var _flight := 0.0
var _climb := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func follow(vehicle: ArcadeVehicle) -> void:
	target = vehicle
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL
	vehicle.crashed.connect(func(impact: float) -> void: _shake = clampf(impact * 0.035, 0.1, 0.55))
	vehicle.landed.connect(func(air: float) -> void: _shake = maxf(_shake, clampf(air * 0.35, 0.0, 0.45)))
	vehicle.changed.connect(_fit)
	_fit()


## A bus needs more room in the picture than a bicycle.
func _fit() -> void:
	distance = target.spec.camera_distance
	height = target.spec.camera_height
	snap()


## Jump straight behind the vehicle, for example after a reset.
func snap() -> void:
	_heading = target.global_rotation.y
	_focus = target.global_position
	_climb = 0.0
	_flight = 0.0
	# The smooth pose still knows the old place, so this takes the real one.
	_update(1.0, target.global_transform)


func _process(delta: float) -> void:
	if target != null:
		_update(delta, target.get_global_transform_interpolated())


func _update(delta: float, pose: Transform3D) -> void:
	var speed := target.linear_velocity.length()
	var wanted := pose.basis.get_euler().y
	# In a drift, look partly toward where the vehicle is really going.
	if speed > 5.0 and target.forward_speed > 0.0:
		var course := atan2(-target.linear_velocity.x, -target.linear_velocity.z)
		wanted = lerp_angle(wanted, course, 0.65)
	_heading = lerp_angle(_heading, wanted, 1.0 - exp(-5.0 * delta))
	_focus.x = pose.origin.x
	_focus.z = pose.origin.z
	_focus.y = lerpf(_focus.y, pose.origin.y, 1.0 - exp(-7.0 * delta))

	var back := Vector3(sin(_heading), 0, cos(_heading))
	var look := _focus + Vector3.UP * look_height
	# In the air it drops down and looks up at the belly.
	var fast := clampf(speed / 32.0, 0.0, 1.0)
	_climb = lerpf(_climb, smoothstep(fast_from, fast_at, speed), 1.0 - exp(-2.6 * delta))
	_flight = move_toward(_flight, clampf((target.air_time - 0.2) * 3.0, 0.0, 1.0), delta * 3.0)
	var eye := _focus + back * (distance + fast_distance * _climb + 1.2 * _flight) \
			+ Vector3.UP * (height + fast_height * _climb - 1.6 * _flight)
	_ray.from = look
	_ray.to = eye
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		eye = look.lerp(hit.position, 0.9)
	_shake = move_toward(_shake, 0.0, delta)
	var tremble := maxf(_shake, 0.03 if target.boost else 0.0)
	if tremble > 0.0:
		eye += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * tremble * 0.5
	look_at_from_position(eye, look - back * (2.0 + fast_look * _climb))
	fov = lerpf(fov, base_fov + speed_fov * fast * fast + (boost_fov if target.boost else 0.0), 1.0 - exp(-5.0 * delta))
