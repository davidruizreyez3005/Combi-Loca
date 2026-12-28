class_name SpeedLines
extends Control
## Cartoon speed lines at the edges of the screen, only at high speed.

const COUNT := 14
const FROM := 21.0

var vehicle: ArcadeVehicle
var _power := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if vehicle == null:
		return
	var fast := clampf((vehicle.linear_velocity.length() - FROM) / 18.0, 0.0, 1.0)
	if vehicle.boost:
		fast = maxf(fast, 0.75)
	_power = move_toward(_power, fast, delta * 2.5)
	visible = _power > 0.03 or fast > 0.03
	if visible:
		queue_redraw()


func _draw() -> void:
	var middle := size * Vector2(0.5, 0.42)
	var color := Color(UiStyle.YELLOW if vehicle.boost else UiStyle.CREAM, 0.16 + 0.3 * _power)
	var points := PackedVector2Array()
	var order := PackedInt32Array()
	var colors := PackedColorArray()
	for i in COUNT:
		var way := Vector2.from_angle(TAU * (i + randf_range(-0.35, 0.35)) / COUNT)
		var far := middle + way * size.x * 0.62
		var near := middle + way * size.x * randf_range(0.42, 0.52) * (1.15 - 0.25 * _power)
		var side := way.orthogonal() * randf_range(3.0, 9.0) * (0.6 + _power)
		for point: Vector2 in [near, far + side, far - side]:
			order.append(points.size())
			points.append(point)
			colors.append(color)
	# All of them in one go, which is much cheaper than one by one.
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, colors)
