class_name Turntable
extends SubViewportContainer
## A little room of its own for a vehicle, on a turntable.

var _table := Node3D.new()
var _camera := Camera3D.new()


func _init(area := Vector2i(400, 270)) -> void:
	custom_minimum_size = area
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = area
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	_camera.fov = 26
	# First from the front and the side.
	_table.rotation.y = 2.5
	_camera.look_at_from_position(Vector3(0, 2.6, 8.4), Vector3(0, 1.15, 0))
	view.add_child(_camera)
	view.add_child(_table)


## Look at the back, where the speakers are.
func show_back() -> void:
	_table.rotation.y = -0.6


func show_vehicle(model: String, speakers := 0) -> void:
	for old in _table.get_children():
		_table.remove_child(old)
		old.queue_free()
	var body := VehicleModels.player_body(model, speakers).to_node(Toon.paint())
	var size := 6.1 / maxf(body.get_aabb().size.length(), 4.2)
	for i in (VehicleModels.WHEELS[model] as Array).size():
		var place: Array = VehicleModels.WHEELS[model][i]
		var wheel := VehicleModels.wheel_of(model, i).to_node(Toon.world())
		wheel.position = Vector3(place[0], place[2], place[1])
		body.add_child(wheel)
	body.scale = Vector3.ONE * size
	_table.add_child(body)


func _process(delta: float) -> void:
	_table.rotation.y += delta * 0.7
