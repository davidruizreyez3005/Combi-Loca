class_name ModelViewer
extends Node3D
## Shows every model on a turntable. Drag to turn, arrows to change.

signal closed

## Models are scaled to one size, so a cake and a stadium both fill the screen.
const VIEW_RADIUS := 3.0
const PLACE := Vector3(0, -300, 0)

var _ids := ModelLibrary.all()
var _index := 0
var _turntable := Node3D.new()
var _camera := Camera3D.new()
var _name: Label
var _note: Label
var _back: Button
var _floor: MeshInstance3D
var _spin := 0.6
var _idle := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = PLACE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_turntable)
	add_child(_camera)
	_camera.fov = 34
	_camera.position = Vector3(0, 3.4, 10.4)
	_camera.look_at(PLACE)
	_camera.make_current()
	_floor = _make_floor()
	add_child(_floor)
	_build_buttons()
	show_model(0)


func show_model(index: int) -> void:
	_index = wrapi(index, 0, _ids.size())
	for old in _turntable.get_children():
		_turntable.remove_child(old)
		old.queue_free()
	var id := _ids[_index]
	var group := ModelLibrary.group_of(id)
	var mesh := ModelLibrary.build_mesh(id)
	var node := mesh.to_node(Toon.paint() if group == "VEHICLES" else Toon.world())
	var box := node.get_aabb()
	var size := VIEW_RADIUS / (box.size.length() * 0.5)
	node.scale = Vector3.ONE * size
	node.position = -Vector3(box.get_center().x, box.position.y + box.size.y * 0.5, box.get_center().z) * size
	_turntable.add_child(node)
	_floor.position.y = -box.size.y * 0.5 * size
	# Vehicles and people face -Z; everything else faces +Z.
	_spin = 0.6 + (PI if group in ["VEHICLES", "PEOPLE"] else 0.0)
	_name.text = tr("MODEL_" + id.to_upper())
	_note.text = tr("VIEWER_COUNT") % [_index + 1, _ids.size()]
	if id in LandmarkModels.DRAFTS:
		_note.text += "  ·  " + tr("VIEWER_DRAFT")
	elif id == "coyote":
		_note.text += "  ·  " + tr("VIEWER_STAND_IN")


func _process(delta: float) -> void:
	_idle += delta
	if _idle > 1.0:
		_spin += delta * 0.5
	_turntable.rotation.y = _spin


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask != 0):
		_spin += event.relative.x * 0.008
		_idle = 0.0
	elif event.is_action_pressed("ui_left"):
		show_model(_index - 1)
	elif event.is_action_pressed("ui_right"):
		show_model(_index + 1)
	elif event.is_action_pressed("ui_cancel"):
		closed.emit()


func _build_buttons() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var area := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	_name = UiStyle.label(52, UiStyle.YELLOW)
	_note = UiStyle.label(24)
	var y := safe.y
	for label: Label in [_name, _note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(0, y)
		label.size = Vector2(area.x, 60)
		frame.add_child(label)
		y += 66
	_button(frame, "<", Rect2(safe.x, area.y * 0.5 - 60, 110, 120), func() -> void: show_model(_index - 1))
	_button(frame, ">", Rect2(area.x - safe.z - 110, area.y * 0.5 - 60, 110, 120), func() -> void: show_model(_index + 1))
	_back = _button(frame, tr("VIEWER_BACK"), Rect2(area.x * 0.5 - 130, area.y - safe.w - 78, 260, 72), closed.emit)
	_back.grab_focus()


func _button(parent: Control, text: String, area: Rect2, action: Callable) -> Button:
	var button := UiStyle.button(32)
	button.text = text
	button.position = area.position
	button.size = area.size
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _make_floor() -> MeshInstance3D:
	var mesh := MeshBuilder.new()
	mesh.cylinder(Vector3(0, -0.25, 0), Vector3(0, -0.01, 0), 3.2, 28, Color("f0437a"), -1.0, Color("ff9d8a"), true)
	return mesh.to_node(Toon.world())
