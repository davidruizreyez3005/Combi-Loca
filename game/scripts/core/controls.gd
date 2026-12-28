class_name Controls
extends RefCounted
## One place for driver input: touch, tilt, gamepad and keyboard.

const DEAD_ZONE := 0.15
## Tilt of the phone, in gravity units, for full steering.
const TILT_FULL := 0.42

# Written by TouchControls.
static var touch_steer := 0.0
static var touch_held := {}


static func register_actions() -> void:
	_action("steer_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_action("steer_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_action("gas", [KEY_UP, KEY_W], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_action("brake", [KEY_DOWN, KEY_S], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_action("drift", [KEY_SPACE], [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER])
	_action("horn", [KEY_H], [JOY_BUTTON_X, JOY_BUTTON_LEFT_STICK])
	_action("sonido", [KEY_SHIFT, KEY_E], [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER])
	_action("recover", [KEY_R], [JOY_BUTTON_Y])
	_action("radio", [KEY_T], [JOY_BUTTON_DPAD_UP])
	_action("map", [KEY_M], [JOY_BUTTON_BACK])
	_action("pause", [KEY_ESCAPE], [JOY_BUTTON_START])


static func release_touch() -> void:
	touch_steer = 0.0
	touch_held.clear()


static func steer() -> float:
	var value := Input.get_axis("steer_left", "steer_right") + touch_steer
	if GameSettings.steering == GameSettings.Steering.TILT:
		value += tilt_to_steer(Input.get_gravity())
	return clampf(value, -1.0, 1.0)


## In landscape, tilting the phone like a steering wheel moves gravity along X.
static func tilt_to_steer(gravity: Vector3) -> float:
	if gravity.length() < 1.0:
		return 0.0
	var tilt := gravity.normalized().x / TILT_FULL
	return clampf(signf(tilt) * maxf(absf(tilt) - 0.08, 0.0), -1.0, 1.0)


static func strength(action: String) -> float:
	return 1.0 if touch_held.has(action) else Input.get_action_strength(action)


static func held(action: String) -> bool:
	return touch_held.has(action) or Input.is_action_pressed(action)


static func _action(name: String, keys: Array, buttons: Array, axis := JOY_AXIS_INVALID,
		direction := 0.0) -> void:
	if InputMap.has_action(name):
		return
	InputMap.add_action(name, DEAD_ZONE)
	for key: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(name, event)
	for button: JoyButton in buttons:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = button
		InputMap.action_add_event(name, event)
	if axis != JOY_AXIS_INVALID:
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = axis
		event.axis_value = direction
		InputMap.action_add_event(name, event)
