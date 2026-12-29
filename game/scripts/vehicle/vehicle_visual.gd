class_name VehicleVisual
extends Node3D
## Cartoon motion on top of the physics: lean, squash, wheels, dust, tire marks
## and the ground shadow. It never changes how the vehicle drives.

const MARK_COUNT := 160
const MARK_SPACING := 0.45
const DRY_DUST := Color("fff0dc")
const WET_DUST := Color("cfdcee")

var _vehicle: ArcadeVehicle
var _body: Node3D
var _wheels: Array[Node3D] = []
## Rows of VehicleModels.WHEELS: x, z, radius, width.
var _rows: Array = []
var _spin := 0.0
## 0 to 1, from the speakers on the roof.
var beat := 0.0
## The bounces of the song on the radio, or less than 0. See Radio.groove().
var groove := -1.0
## How much it dances: 1 is normal, more with El Sonido.
var groove_size := 1.0
var _dance := 0.0
var _phase := 0.0
# Springs: x = pitch, y = squash, z = roll.
var _spring := Vector3.ZERO
var _spring_speed := Vector3.ZERO
var _shadow: MeshInstance3D
var _dust: CPUParticles3D
var _marks: MultiMeshInstance3D
var _next_mark := 0
var _last_mark := Vector3.INF
var _ray := PhysicsRayQueryParameters3D.new()


func setup(vehicle: ArcadeVehicle) -> void:
	_vehicle = vehicle
	_make_shadow()
	_make_dust()
	_make_marks()
	_ray.collision_mask = ArcadeVehicle.LAYER_GROUND
	_build()
	vehicle.changed.connect(_build)
	vehicle.landed.connect(_on_landed)
	vehicle.crashed.connect(_on_crashed)
	vehicle.gearbox.shifted.connect(func(up: bool) -> void: _spring_speed.x += -1.1 if up else 0.7)
	vehicle.gearbox.stalled.connect(func() -> void: _spring_speed.x += 1.6)
	vehicle.gearbox.launched.connect(func(quality: float) -> void: _spring_speed.x += 2.2 * quality)
	vehicle.drift_started.connect(func() -> void: _spring_speed += Vector3(0, 1.0, -_vehicle.drift_side * 1.4))


## The looks of what the player drives now.
func _build() -> void:
	if _body != null:
		_body.queue_free()
	for wheel in _wheels:
		wheel.queue_free()
	_wheels.clear()
	var spec := _vehicle.spec
	_body = VehicleModels.player_body(spec.model, Workshop.level("bafles")).to_node(Toon.paint())
	add_child(_body)
	_rows = VehicleModels.WHEELS[spec.model]
	for i in _rows.size():
		var wheel := VehicleModels.wheel_of(spec.model, i).to_node(Toon.world())
		add_child(wheel)
		_wheels.append(wheel)
	(_shadow.mesh as PlaneMesh).size = spec.shadow
	_dust.position.z = spec.wheel_rear_z + 0.2
	_dust.emission_box_extents.x = spec.wheel_half_track + 0.07
	_spring = Vector3.ZERO
	_spring_speed = Vector3.ZERO
	_last_mark = Vector3.INF


## How far a wheel hangs down. A single wheel in front has the average of both sides.
func _drop(row: Array) -> float:
	var first := 0 if row[1] < 0.0 else 2
	if row[0] == 0.0:
		return (_vehicle.wheel_drop[first] + _vehicle.wheel_drop[first + 1]) * 0.5
	return _vehicle.wheel_drop[first + (0 if row[0] < 0.0 else 1)]


func _physics_process(delta: float) -> void:
	if _vehicle == null:
		return
	var spec := _vehicle.spec
	var push := _vehicle.local_acceleration.limit_length(30.0)
	if _vehicle.grounded_wheels == 0:
		push = Vector3.ZERO
	var target := Vector3(-push.z * spec.body_pitch, 0.0, push.x * spec.body_roll)
	target.y = -clampf(push.y, -12.0, 20.0) * 0.12 * spec.body_squash
	_spring_speed += ((target - _spring) * spec.body_spring - _spring_speed * spec.body_spring_damping) * delta
	_spring += _spring_speed * delta
	_spring = _spring.clamp(Vector3(-0.2, -0.22, -0.3), Vector3(0.2, 0.22, 0.3))
	# The body dances on its springs, the wheels stay on the street.
	if groove >= 0.0:
		_phase = groove
	_dance = move_toward(_dance, groove_size if groove >= 0.0 and _vehicle.grounded_wheels >= 2 else 0.0, delta * 2.5)
	# It squats on the beat and jumps up after it. Left, right, left, right.
	var hop := absf(sin(_phase * PI)) * _dance
	var squat := exp(-12.0 * fposmod(_phase, 1.0)) * _dance
	var sway := sin(_phase * PI) * _dance
	var stretch := 1.0 + _spring.y + beat * 0.13 + hop * 0.035 - squat * 0.045
	_body.position.y = hop * 0.055
	if _vehicle.gearbox.revving or _vehicle.gearbox.is_stalling():
		# The whole van shakes.
		_spring_speed.z += randf_range(-1.0, 1.0) * 0.5
	_body.basis = Basis.from_euler(Vector3(_spring.x + hop * 0.008, 0, _spring.z + sway * 0.022)) \
			.scaled(Vector3(1.0 - _spring.y * 0.5, stretch, 1.0 - _spring.y * 0.5))

	_spin = wrapf(_spin - _vehicle.forward_speed / spec.wheel_radius * delta, -PI, PI)
	for i in _rows.size():
		var row: Array = _rows[i]
		var front: bool = row[1] < 0.0
		var turn := -_vehicle.steer_angle * 0.5 if front else 0.0
		if front and _vehicle.is_drifting:
			# Opposite lock: the front wheels point where the vehicle is going.
			turn = clampf(_vehicle.slide_angle, -0.6, 0.6)
		_wheels[i].position = Vector3(row[0], spec.wheel_anchor_height - _drop(row), row[1])
		_wheels[i].basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _spin)

	var sliding := _vehicle.grounded_wheels >= 2 \
			and (_vehicle.is_drifting or absf(_vehicle.slip_speed) > 3.0) \
			and _vehicle.linear_velocity.length() > 4.0
	_dust.emitting = sliding or _vehicle.gearbox.revving or (_vehicle.boost and _vehicle.grounded_wheels >= 2)
	(_dust.material_override as StandardMaterial3D).albedo_color = DRY_DUST.lerp(WET_DUST, _vehicle.wet)
	# Water leaves no marks, and there is no dust in it.
	_dust.emitting = _dust.emitting and _vehicle.water < 0.05
	if sliding and _vehicle.water < 0.05:
		_add_marks()
	else:
		_last_mark = Vector3.INF
	_place_shadow()


func _on_landed(air_time: float) -> void:
	_spring_speed.y -= clampf(air_time * 4.0, 0.6, 3.2)


func _on_crashed(impact: float) -> void:
	_spring_speed.x += clampf(impact * 0.15, 0.3, 1.6)
	_spring_speed.y += clampf(impact * 0.12, 0.2, 1.2)


func _make_shadow() -> void:
	_shadow = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	_shadow.mesh = plane
	_shadow.material_override = Toon.blob_shadow()
	_shadow.top_level = true
	add_child(_shadow)


func _place_shadow() -> void:
	var origin := _vehicle.global_position
	_ray.from = origin + Vector3.UP
	_ray.to = origin + Vector3.DOWN * 12.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	_shadow.visible = not hit.is_empty()
	if hit.is_empty():
		return
	var normal: Vector3 = hit.normal
	var forward := (-_vehicle.global_basis.z).slide(normal).normalized()
	if forward.is_zero_approx():
		return
	var height := maxf(origin.y - hit.position.y, 0.0)
	# The sun is low, so the shadow falls to one side and slides away in a jump.
	var offset := -Vector3(Toon.SUN.x, 0, Toon.SUN.z) * (0.45 + height)
	_shadow.global_transform = Transform3D(
			Basis(forward.cross(normal), normal, -forward), hit.position + normal * 0.045 + offset.slide(normal))


func _make_dust() -> void:
	_dust = CPUParticles3D.new()
	var puff := MeshBuilder.new()
	var octagon: Array[Vector3] = []
	for i in 8:
		octagon.append(Vector3(cos(TAU * i / 8), sin(TAU * i / 8), 0) * 0.5)
	for i in 8:
		puff.triangle(Vector3.ZERO, octagon[i], octagon[(i + 1) % 8], Color.WHITE)
	_dust.mesh = puff.build()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = DRY_DUST
	material.billboard_keep_scale = true
	_dust.material_override = material
	_dust.amount = 18
	_dust.lifetime = 0.55
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.95, 0.05, 0.1)
	_dust.position = Vector3(0, 0.25, 1.6)
	_dust.direction = Vector3(0, 1, 0.6)
	_dust.initial_velocity_min = 0.8
	_dust.initial_velocity_max = 2.0
	_dust.gravity = Vector3(0, 1.5, 0)
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.1
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.35))
	fade.add_point(Vector2(0.35, 1))
	fade.add_point(Vector2(1, 0))
	_dust.scale_amount_curve = fade
	_dust.emitting = false
	add_child(_dust)


func _make_marks() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.22, MARK_SPACING + 0.12)
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.mesh = plane
	marks.instance_count = MARK_COUNT
	for i in MARK_COUNT:
		marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 50))
	_marks = MultiMeshInstance3D.new()
	_marks.multimesh = marks
	_marks.material_override = Toon.shadow()
	_marks.top_level = true
	_marks.custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 30, 1000))
	_marks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_marks)


func _add_marks() -> void:
	var here := _vehicle.global_position
	if _last_mark == Vector3.INF:
		_last_mark = here
		return
	var travel := here - _last_mark
	if travel.length() < MARK_SPACING:
		return
	_last_mark = here
	var normal := _vehicle.ground_normal
	var direction := travel.slide(normal).normalized()
	if direction.is_zero_approx():
		return
	var basis_on_ground := Basis(direction.cross(normal), normal, -direction)
	for side: float in [-1.0, 1.0]:
		var contact := _vehicle.global_transform * Vector3(side * _vehicle.spec.wheel_half_track,
				_vehicle.spec.wheel_anchor_height - _vehicle.wheel_drop[2 if side < 0.0 else 3] - _vehicle.spec.wheel_radius, _vehicle.spec.wheel_rear_z)
		_marks.multimesh.set_instance_transform(_next_mark,
				Transform3D(basis_on_ground, contact + normal * 0.05))
		_next_mark = (_next_mark + 1) % MARK_COUNT
