class_name TouchControls
extends Control
## Multi-touch driving controls. One finger may press two neighboring buttons,
## so a thumb between GAS and DERRAPE presses both.

const PAD_REACH := 105.0
const PRESS_SCALE := 1.22

## Each button: center, radius, color, text key.
var _buttons := {}
## Finger index -> true when it steers, false when it presses buttons.
var _steer_finger := -1
var _pad_origin := Vector2.ZERO
var _fingers := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("settings")
	resized.connect(_layout)
	_layout()


func apply_settings() -> void:
	release_all()
	_layout()


func release_all() -> void:
	_steer_finger = -1
	_fingers.clear()
	Controls.release_touch()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		release_all()


func _layout() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	var right := area.x - safe.z
	var bottom := area.y - safe.w
	_buttons = {
		"gas": [Vector2(right - 95, bottom - 100), 88.0, UiStyle.TEAL, "BTN_GAS"],
		"drift": [Vector2(right - 82, bottom - 278), 66.0, UiStyle.PINK, "BTN_DRIFT"],
		"brake": [Vector2(right - 300, bottom - 82), 70.0, Color("e8323f"), "BTN_BRAKE"],
		"horn": [Vector2(right - 262, bottom - 252), 54.0, UiStyle.YELLOW, "BTN_HORN"],
	}
	if GameSettings.steering == GameSettings.Steering.ARROWS:
		_buttons["left"] = [Vector2(safe.x + 92, bottom - 100), 86.0, UiStyle.INK, "<"]
		_buttons["right"] = [Vector2(safe.x + 290, bottom - 100), 86.0, UiStyle.INK, ">"]
	_pad_origin = Vector2(safe.x + 170, bottom - 130)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)


func _press(finger: int, at: Vector2) -> void:
	var on_left := at.x < size.x * 0.45 and at.y > size.y * 0.2
	if on_left and GameSettings.steering == GameSettings.Steering.PAD:
		if _steer_finger == -1:
			_steer_finger = finger
			_pad_origin = at
			queue_redraw()
		return
	_fingers[finger] = at
	_update_buttons()


func _move(finger: int, at: Vector2) -> void:
	if finger == _steer_finger:
		var offset := at.x - _pad_origin.x
		# The pad follows a finger that goes past its edge, so turning back is instant.
		if absf(offset) > PAD_REACH:
			_pad_origin.x = at.x - signf(offset) * PAD_REACH
			offset = signf(offset) * PAD_REACH
		Controls.touch_steer = offset / PAD_REACH
		queue_redraw()
	elif _fingers.has(finger):
		_fingers[finger] = at
		_update_buttons()


func _release(finger: int) -> void:
	if finger == _steer_finger:
		_steer_finger = -1
		Controls.touch_steer = 0.0
		_layout()
	elif _fingers.erase(finger):
		_update_buttons()


func _update_buttons() -> void:
	var held := {}
	for at: Vector2 in _fingers.values():
		for action: String in _buttons:
			var info: Array = _buttons[action]
			if at.distance_to(info[0]) <= info[1] * PRESS_SCALE:
				held[action] = true
	Controls.touch_held = held
	if GameSettings.steering == GameSettings.Steering.ARROWS:
		Controls.touch_steer = float(held.has("right")) - float(held.has("left"))
	queue_redraw()


func _draw() -> void:
	for action: String in _buttons:
		var info: Array = _buttons[action]
		var pressed: bool = Controls.touch_held.has(action)
		var color: Color = info[2]
		color.a = 0.95 if pressed else 0.6
		var radius: float = info[1] * (0.94 if pressed else 1.0)
		draw_circle(info[0], radius + 5.0, Color(UiStyle.INK, 0.75))
		draw_circle(info[0], radius, color)
		var text := tr(info[3])
		var font_size := int(radius * (0.42 if text.length() > 1 else 1.0))
		var extent := UiStyle.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		if extent.x > radius * 1.75:
			font_size = int(font_size * radius * 1.75 / extent.x)
			extent = UiStyle.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at: Vector2 = info[0] + Vector2(-extent.x * 0.5, font_size * 0.36)
		draw_string_outline(UiStyle.FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, UiStyle.INK)
		draw_string(UiStyle.FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.CREAM)
	if GameSettings.steering == GameSettings.Steering.PAD:
		var active := _steer_finger != -1
		var half := Vector2(PAD_REACH + 46, 46)
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color(UiStyle.INK, 0.5 if active else 0.35)
		bar.set_corner_radius_all(46)
		draw_style_box(bar, Rect2(_pad_origin - half, half * 2))
		var knob := _pad_origin + Vector2(Controls.touch_steer * PAD_REACH, 0)
		draw_circle(knob, 47, Color(UiStyle.INK, 0.8))
		draw_circle(knob, 42, Color(UiStyle.CREAM, 0.95 if active else 0.6))
