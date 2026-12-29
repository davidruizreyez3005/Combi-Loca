class_name TitleCamera
extends Camera3D
## Slow pictures of the vehicle for the main menu. It stays over the street, and in front of walls.

const SHOT_TIME := 9.0
## Every picture is [from, to, look at, field of view], in meters from the vehicle: right, up, back.
## The vehicle stands at the right side of the screen, because the buttons are at the left.
const SHOTS := [
	[Vector3(2.6, 1.3, -6.4), Vector3(1.0, 1.9, -7.4), Vector3(1.5, 1.35, 0.0), 46.0],
	[Vector3(-1.6, 3.4, 8.6), Vector3(-0.4, 5.2, 10.0), Vector3(-1.9, 1.6, 0.0), 50.0],
	[Vector3(-2.4, 0.8, -5.6), Vector3(-2.9, 1.5, -7.2), Vector3(1.6, 1.4, 0.0), 48.0],
]

var _target: Node3D
var _time := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func setup(target: Node3D) -> void:
	_target = target
	far = 320.0
	near = 0.3
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = ArcadeVehicle.LAYER_WALL


func start() -> void:
	_time = 0.0
	make_current()
	_process(0.0)


func _process(delta: float) -> void:
	if _target == null or not current:
		return
	_time += delta
	var shot: Array = SHOTS[int(_time / SHOT_TIME) % SHOTS.size()]
	var part := smoothstep(0.0, 1.0, fmod(_time, SHOT_TIME) / SHOT_TIME)
	# Only the direction: on a tope the picture stays level.
	var pose := Transform3D(Basis(Vector3.UP, _target.global_rotation.y), _target.global_position)
	var from := pose * (Vector3.UP * 1.6)
	var eye := pose * ((shot[0] as Vector3).lerp(shot[1], part))
	_ray.from = from
	_ray.to = eye
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		eye = from.lerp(hit.position, 0.9)
	fov = shot[3]
	look_at_from_position(eye, pose * (shot[2] as Vector3))
