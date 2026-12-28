class_name StarRow
extends Control
## The stars of respeto, drawn by hand because the font has none.

const MOST := 4

var filled := 0:
	set(value):
		if value != filled:
			filled = value
			queue_redraw()
var radius := 13.0


static func star(at: Vector2, size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(at + Vector2.UP.rotated(TAU * i / 10.0) * size * (1.0 if i % 2 == 0 else 0.46))
	return out


static func draw_on(item: CanvasItem, middle: Vector2, size: float, lit: int, most := MOST) -> void:
	for i in most:
		var at := middle + Vector2((i - (most - 1) * 0.5) * size * 2.15, 0)
		item.draw_colored_polygon(star(at, size * 1.38), UiStyle.INK)
		item.draw_colored_polygon(star(at, size), UiStyle.YELLOW if i < lit else Color("6d5b78"))


func _draw() -> void:
	draw_on(self, size * 0.5, radius, filled)
