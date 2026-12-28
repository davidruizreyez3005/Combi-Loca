class_name RevCounter
extends Control
## The gear and a row of lights for the engine speed. The yellow ones are the best moment to
## let go of the brake. It is only drawn again when something changes.

const LIGHTS := 12

var vehicle: ArcadeVehicle
var _shown := -1


func _process(_delta: float) -> void:
	if vehicle == null or vehicle.gearbox == null:
		return
	var box := vehicle.gearbox
	var state := clampi(roundi(box.rpm * LIGHTS), 0, LIGHTS) + (box.gear + 1) * 100 + int(box.revving) * 1000 + int(vehicle.forward_speed < -0.5) * 2000
	if state != _shown:
		_shown = state
		queue_redraw()


func _draw() -> void:
	if vehicle == null or vehicle.gearbox == null:
		return
	var box := vehicle.gearbox
	var lit := clampi(roundi(box.rpm * LIGHTS), 0, LIGHTS)
	for i in LIGHTS:
		var part := float(i + 1) / LIGHTS
		var color := UiStyle.TEAL if part < Gearbox.BEST_FROM else (UiStyle.YELLOW if part <= Gearbox.BEST_TO else UiStyle.PINK)
		var tall := 10.0 + 12.0 * part
		draw_rect(Rect2(46 + i * 13, 30 - tall, 10, tall), color if i < lit else Color(UiStyle.INK, 0.55))
	var gear := "R" if vehicle.forward_speed < -0.5 else str(box.gear + 1)
	draw_string_outline(UiStyle.FONT, Vector2(4, 36), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, 10, UiStyle.INK)
	draw_string(UiStyle.FONT, Vector2(4, 36), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, UiStyle.CREAM)
