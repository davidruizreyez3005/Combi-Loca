class_name ChaseCamera
extends Camera3D
## Follows the vehicle smoothly, widens with speed and stays out of walls.

@export var distance := 7.6
@export var height := 3.5
@export var look_height := 1.5
@export var base_fov := 58.0
@export var speed_fov := 14.0

var target: ArcadeVehicle

var _heading := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func follow(vehicle: ArcadeVehicle) -> void:
	target = vehicle
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL
	vehicle.crashed.connect(func(impact: float) -> void: _shake = clampf(impact * 0.03, 0.1, 0.4))
	snap()


## Jump straight behind the vehicle, for example after a reset.
func snap() -> void:
	_heading = target.global_rotation.y
	_focus = target.global_position
	_update(1.0)


func _process(delta: float) -> void:
	if target != null:
		_update(delta)


func _update(delta: float) -> void:
	var pose := target.get_global_transform_interpolated()
	var speed := target.linear_velocity.length()
	var wanted := pose.basis.get_euler().y
	# In a drift, look partly toward where the vehicle is really going.
	if speed > 5.0 and target.forward_speed > 0.0:
		var course := atan2(-target.linear_velocity.x, -target.linear_velocity.z)
		wanted = lerp_angle(wanted, course, 0.45)
	_heading = lerp_angle(_heading, wanted, 1.0 - exp(-5.0 * delta))
	_focus.x = pose.origin.x
	_focus.z = pose.origin.z
	_focus.y = lerpf(_focus.y, pose.origin.y, 1.0 - exp(-7.0 * delta))

	var back := Vector3(sin(_heading), 0, cos(_heading))
	var look := _focus + Vector3.UP * look_height
	var eye := _focus + back * distance + Vector3.UP * height
	_ray.from = look
	_ray.to = eye
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		eye = look.lerp(hit.position, 0.9)
	_shake = move_toward(_shake, 0.0, delta)
	if _shake > 0.0:
		eye += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.5
	look_at_from_position(eye, look - back * 2.0)
	fov = lerpf(fov, base_fov + speed_fov * clampf(speed / 25.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
