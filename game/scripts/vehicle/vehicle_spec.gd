class_name VehicleSpec
extends RefCounted
## Tuning values of one vehicle, read from data/vehicles/<id>.json.
## Units are meters, seconds, kilograms and radians.

var name_key := ""
var mass := 0.0
var collision_size := Vector3.ZERO
var collision_height := 0.0
var wheel_radius := 0.0
var wheel_half_track := 0.0
var wheel_front_z := 0.0
var wheel_rear_z := 0.0
var wheel_anchor_height := 0.0
var suspension_length := 0.0
var suspension_frequency := 0.0
var suspension_damping := 0.0
var max_speed := 0.0
var reverse_speed := 0.0
var acceleration := 0.0
## Speed at the end of each gear, and how strong each one pulls.
var gears := []
var gear_pull := []
## Seconds without push while the gear changes, and with extra push after it.
var shift_time := 0.0
var shift_kick := 0.0
## Seconds that the engine coughs after flooring it from a stop.
var stall_time := 0.0
## With El Sonido at full power.
var boost_speed := 0.0
var boost_acceleration := 0.0
var brake_deceleration := 0.0
var coast_deceleration := 0.0
var turn_radius := 0.0
var steer_response := 0.0
var yaw_response := 0.0
var grip := 0.0
var max_lateral_acceleration := 0.0
## Speed needed to start a drift.
var drift_min_speed := 0.0
## Slide angle with the wheel centered, and how much steering changes it.
var drift_angle := 0.0
var drift_angle_range := 0.0
## How quickly the body swings to the wanted angle.
var drift_response := 0.0
## Sideways pull of a drift: how tightly the path bends.
var drift_pull := 0.0
## Speed lost while sliding, in m/s per second.
var drift_drag := 0.0
## The kick at the start: turn speed and a small hop.
var drift_kick := 0.0
var drift_hop := 0.0
## Seconds for the tires to let go and to bite again.
var drift_enter_time := 0.0
var drift_exit_time := 0.0
var extra_gravity := 0.0
var body_roll := 0.0
var body_pitch := 0.0
var body_squash := 0.0
var body_spring := 0.0
var body_spring_damping := 0.0


static func load_id(id: String) -> VehicleSpec:
	var path := "res://data/vehicles/%s.json" % id
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Cannot read " + path)
		return null
	var spec := VehicleSpec.new()
	for property in spec.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		if not data.has(property.name):
			push_error("%s has no value for %s" % [path, property.name])
			return null
		var value: Variant = data[property.name]
		if property.type == TYPE_VECTOR3:
			value = Vector3(value[0], value[1], value[2])
		spec.set(property.name, value)
	return spec


## Wheel anchors in order: front left, front right, rear left, rear right.
func wheel_anchors() -> Array[Vector3]:
	return [
		Vector3(-wheel_half_track, wheel_anchor_height, wheel_front_z),
		Vector3(wheel_half_track, wheel_anchor_height, wheel_front_z),
		Vector3(-wheel_half_track, wheel_anchor_height, wheel_rear_z),
		Vector3(wheel_half_track, wheel_anchor_height, wheel_rear_z),
	]
