class_name MapScreen
extends Control
## The whole municipality on one screen, with every real street. Drag to move, two fingers to
## zoom, tap a landmark to go there. North is up.

signal chosen(place: Dictionary)
signal closed

const OUTLINES := "res://data/world/neza/overview.json"
const LINE_SHADER: Shader = preload("res://shaders/map_line.gdshader")
const START_ZOOM := 0.22
const CLOSEST := 1.6
## Streets of the barrio only appear from this zoom on, in pixels per meter.
const STREETS_FROM := 0.055
const NAMES_FROM := 0.42
const FINGER := 46.0
const TIANGUIS := Color("ff6f91")
const FLOODED := Color("2f9bff")
## What a colonia looks like with 0 to 4 stars.
const RESPETO := [Color("5a4168"), Color("6b4a63"), Color("86544f"), Color("a7653f"), Color("c98a2c")]
const BORDER := Color("33203f")
const LAND := Color("4b3458")
const GREEN := Color("3f8f5f")
const WATER := Color("4fb3cf")
## Rows of [first kind, last kind, half width in meters, thinnest half width in pixels, color].
const LAYERS := [
	[RoadGraph.Kind.STREET, RoadGraph.Kind.LANE, 3.6, 0.42, Color("8d7596")],
	[RoadGraph.Kind.TERTIARY, RoadGraph.Kind.TERTIARY, 6.0, 0.75, Color("d9c3b0")],
	[RoadGraph.Kind.PRIMARY, RoadGraph.Kind.SECONDARY, 8.0, 1.3, Color("fff3d6")],
	[RoadGraph.Kind.FAST, RoadGraph.Kind.LINK, 7.0, 1.3, Color("f2a154")],
]

## Pixels per meter, and the map position in the middle of the screen.
var zoom := START_ZOOM
var middle := Vector2.ZERO
var picked := {}
## Where the story goes on.
var story_at := Vector3.INF

## The same for the whole game, because it takes a moment to make.
static var _meshes: Array[ArrayMesh] = []
static var _names: Array = []

var _task := -1
var _made: Array = []
var _painted: Image
var _colonias: Sprite2D
var _graph: RoadGraph
var _vehicle: ArcadeVehicle
var _fares: FareGame
var _places: Array = []
var _world := Node2D.new()
var _streets: Array[MeshInstance2D] = []
var _marks := Control.new()
var _route := PackedVector2Array()
var _fingers := {}
var _dragged := 0.0
var _whole := 0.05
var _panel: PanelContainer
var _panel_name: Label
var _go: Button
var _title: Label
var _zoom_button: Button
var _wait: Label


func setup(places: Array, graph: RoadGraph, vehicle: ArcadeVehicle, fares: FareGame) -> void:
	_places = places
	_graph = graph
	_vehicle = vehicle
	_fares = fares
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	var back := ColorRect.new()
	back.color = UiStyle.INK
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	add_child(_world)
	_add_land()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_add_colonias()
	_add_buttons()
	if _fares != null and _fares.course() != null and _fares.course().trip != null:
		var spot := graph.nearest(_here())
		if spot.edge >= 0:
			_route = graph.route_points(_fares.course().trip, spot, 40000.0)
	center_on_player()
	var first := _meshes.is_empty()
	if first:
		_wait.show()
	else:
		_add_streets()
	var colors: Array[Color] = []
	var grid: Colonias = fares.respeto.colonias if fares != null and fares.respeto != null else null
	if grid != null:
		for i in grid.all.size():
			# Neighbors with the same stars still look a bit different.
			colors.append((RESPETO[fares.respeto.rank(i)] as Color).lightened(0.025 * (i * 7 % 5)))
	_task = WorkerThreadPool.add_task(func() -> void:
		if grid != null:
			_painted = grid.picture(colors, BORDER)
		if first:
			_made = make_lines(graph), false, "Map lines")


## Vertex arrays for every layer of streets, and the places for the names. Runs in a thread.
static func make_lines(graph: RoadGraph) -> Array:
	var layers := []
	for look: Array in LAYERS:
		layers.append(_line_arrays(graph, range(graph.kind.size()).filter(func(edge: int) -> bool:
			return graph.kind[edge] >= look[0] and graph.kind[edge] <= look[1]), look[2]))
	return [layers, _place_names(graph)]


static func _line_arrays(graph: RoadGraph, edges: Array, half: float) -> Array:
	var points := PackedVector2Array()
	var sides := PackedVector2Array()
	var indices := PackedInt32Array()
	for edge: int in edges:
		var start := graph.first[edge]
		for i in range(start, start + graph.count[edge] - 1):
			var a := graph.points[i]
			var b := graph.points[i + 1]
			var along := a.direction_to(b) * half * 0.6
			var side := along.orthogonal() / 0.6
			var base := points.size()
			points.append_array([a, a, b, b])
			sides.append_array([side - along, -side - along, side + along, -side + along])
			indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = sides
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


static func _to_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


## Rows of [position, angle, name, kind]. The same name comes again every 900 m or so.
static func _place_names(graph: RoadGraph) -> Array:
	var order := range(graph.kind.size())
	order.sort_custom(func(a: int, b: int) -> bool: return graph.length[a] > graph.length[b])
	var out := []
	var used := {}
	for edge: int in order:
		var name := graph.street[edge]
		if name < 0 or graph.length[edge] < 40.0:
			continue
		var at := graph.points[graph.first[edge]].lerp(graph.points[graph.first[edge] + graph.count[edge] - 1], 0.5)
		var near: Array = used.get_or_add(name, [])
		if near.any(func(other: Vector2) -> bool: return other.distance_to(at) < 900.0):
			continue
		near.append(at)
		var direction := graph.points[graph.first[edge]].direction_to(graph.points[graph.first[edge] + graph.count[edge] - 1])
		# Text never stands on its head.
		if direction.x < 0.0:
			direction = -direction
		out.append([at, direction.angle(), CityMap.short_name(graph.name_of(name)), graph.kind[edge]])
	# Avenues first: when there is no room, they win.
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return out


func center_on_player() -> void:
	zoom = START_ZOOM
	middle = _here()
	_update_view()


func show_everything() -> void:
	zoom = _whole
	middle = (_land_low + _land_high) * 0.5
	_update_view()


## How many shapes are the ground.
var _lands := 0
var _land_low := Vector2.INF
var _land_high := -Vector2.INF


func _here() -> Vector2:
	return Vector2(_vehicle.global_position.x, _vehicle.global_position.z)


func to_screen(at: Vector2) -> Vector2:
	return (at - middle) * zoom + size * 0.5


func to_map(at: Vector2) -> Vector2:
	return (at - size * 0.5) / zoom + middle


func _add_land() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUTLINES))
	for layer: Array in [["border", LAND], ["green", GREEN], ["water", WATER]]:
		for flat: Array in data[layer[0]]:
			var line := PackedVector2Array()
			for i in range(0, flat.size(), 2):
				line.append(Vector2(flat[i], flat[i + 1]))
			var shape := Polygon2D.new()
			shape.polygon = line
			shape.color = layer[1]
			_world.add_child(shape)
			if layer[0] == "border":
				_lands += 1
				for point in line:
					_land_low = _land_low.min(point)
					_land_high = _land_high.max(point)


func _add_streets() -> void:
	_wait.hide()
	for i in LAYERS.size():
		_add_layer(_meshes[i], LAYERS[i][3], LAYERS[i][4])
	if _fares != null and _fares.tianguis != null:
		var edges := []
		for market in _fares.tianguis.today():
			edges.append_array(Array(market.edges))
		if not edges.is_empty():
			_add_layer(_to_mesh(_line_arrays(_graph, edges, 11.0)), 2.6, TIANGUIS)
	if _fares != null and _fares.rain != null and _fares.rain.is_flooded():
		_add_layer(_to_mesh(_line_arrays(_graph, _fares.rain.depths().keys(), 11.0)), 2.2, FLOODED)
		var note := UiStyle.label(24, FLOODED.lightened(0.45))
		note.text = tr("MAP_FLOODS")
		note.position = _title.position + Vector2(0, 54)
		add_child(note)
	_update_view()


func _add_layer(mesh: ArrayMesh, thinnest: float, color: Color) -> void:
	var node := MeshInstance2D.new()
	node.mesh = mesh
	node.modulate = color
	var paint := ShaderMaterial.new()
	paint.shader = LINE_SHADER
	paint.set_shader_parameter("thinnest", thinnest)
	node.material = paint
	_world.add_child(node)
	_streets.append(node)


## The colonias lie between the ground and the parks.
func _add_colonias() -> void:
	_colonias = Sprite2D.new()
	_colonias.centered = false
	_colonias.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world.add_child(_colonias)
	_world.move_child(_colonias, _lands)


func _add_buttons() -> void:
	var safe := UiStyle.safe_margins(get_viewport()) if is_inside_tree() else Vector4(28, 20, 28, 20)
	_title = UiStyle.label(40, UiStyle.YELLOW)
	_title.text = tr("MAP_TITLE")
	_title.position = Vector2(safe.x, safe.y)
	add_child(_title)
	_wait = UiStyle.label(34)
	_wait.text = tr("MAP_WAIT")
	_wait.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_wait.hide()
	add_child(_wait)
	var credit := UiStyle.label(16)
	credit.text = "© OpenStreetMap contributors"
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	credit.offset_left = safe.x
	credit.offset_top = -safe.w - 24
	add_child(credit)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.offset_right = -safe.z
	column.offset_top = safe.y
	add_child(column)
	var leave := _button(column, "MAP_BACK", UiStyle.PINK, closed.emit)
	_button(column, "MAP_ME", UiStyle.TEAL, center_on_player)
	_zoom_button = _button(column, "MAP_ALL", UiStyle.TEAL, show_everything)
	leave.grab_focus()
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiStyle.INK, 0.92)
	box.border_color = UiStyle.YELLOW
	box.set_border_width_all(4)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -safe.w - 8
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_panel.add_child(row)
	_panel_name = UiStyle.label(28)
	row.add_child(_panel_name)
	_go = _button(row, "MAP_GO", UiStyle.TEAL, func() -> void: chosen.emit(picked))
	_panel.hide()


func _button(parent: Control, key: String, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(26, color)
	button.text = tr(key)
	button.custom_minimum_size = Vector2(210, 62)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _painted != null:
			var grid := _fares.respeto.colonias
			_colonias.texture = ImageTexture.create_from_image(_painted)
			_colonias.position = grid.corner
			_colonias.scale = Vector2(grid.cell, grid.cell)
		if not _made.is_empty():
			_names = _made[1]
			for arrays: Array in _made[0]:
				_meshes.append(_to_mesh(arrays))
			_made = []
			_add_streets()
	# Gamepad and keyboard: the driving controls move the map.
	var push := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if push.length() > 0.25:
		_pan(-push * 700.0 * delta)
	var closer := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if absf(closer) > 0.15:
		_zoom_at(size * 0.5, exp(closer * 1.6 * delta))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _fingers.is_empty():
				_dragged = 0.0
			_fingers[event.index] = event.position
		else:
			if _fingers.size() == 1 and _dragged < 14.0:
				_tap(event.position)
			_fingers.erase(event.index)
		accept_event()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var before: Vector2 = _fingers[event.index]
		_dragged += before.distance_to(event.position)
		if _fingers.size() == 1:
			_pan(event.position - before)
		else:
			for other: int in _fingers:
				if other != event.index:
					var fixed: Vector2 = _fingers[other]
					_zoom_at(fixed, maxf(fixed.distance_to(event.position), 20.0) / maxf(fixed.distance_to(before), 20.0))
					break
		_fingers[event.index] = event.position
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
		accept_event()


func _pan(by: Vector2) -> void:
	middle = (middle - by / zoom).clamp(_land_low, _land_high)
	_update_view()


## The map position under the finger stays under the finger.
func _zoom_at(at: Vector2, times: float) -> void:
	var fixed := to_map(at)
	zoom = clampf(zoom * times, _whole, CLOSEST)
	middle = (fixed - (at - size * 0.5) / zoom).clamp(_land_low, _land_high)
	_update_view()


func _tap(at: Vector2) -> void:
	picked = {}
	var closest := FINGER
	for place: Dictionary in _places:
		var away := to_screen(Vector2(place.x, place.z)).distance_to(at)
		if away < closest:
			closest = away
			picked = place
	_panel.visible = not picked.is_empty()
	if not picked.is_empty():
		_panel_name.text = "%s · %.1f km" % [tr("MODEL_" + str(picked.id).to_upper()), Vector2(picked.x, picked.z).distance_to(_here()) / 1000.0]
		_panel.reset_size()
	_marks.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _land_low.is_finite():
		_update_view()


func _update_view() -> void:
	if size.x <= 0.0:
		return
	var land := _land_high - _land_low
	_whole = minf(size.x / land.x, size.y / land.y) * 0.94
	zoom = maxf(zoom, _whole)
	_world.scale = Vector2(zoom, zoom)
	_world.position = size * 0.5 - middle * zoom
	for i in _streets.size():
		(_streets[i].material as ShaderMaterial).set_shader_parameter("zoom", zoom)
	if not _streets.is_empty():
		_streets[0].visible = zoom > STREETS_FROM
	_marks.queue_redraw()


func _draw_marks() -> void:
	var view := Rect2(Vector2.ZERO, size)
	var taken: Array[Vector3] = []
	# No names behind the title and the buttons.
	for corner: Control in [_title, _zoom_button.get_parent()]:
		var box := corner.get_global_rect()
		for i in 7:
			taken.append(Vector3(box.position.x + box.size.x * i / 6.0, box.get_center().y, box.size.y * 0.5 + 6.0))
	if _route.size() > 1:
		var line := PackedVector2Array()
		for point in _route:
			line.append(to_screen(point))
		_marks.draw_polyline(line, UiStyle.INK, 11.0)
		_marks.draw_polyline(line, UiStyle.PINK, 6.0)
	if _fares != null and _fares.shortcuts != null and zoom > 0.1:
		for way in _fares.shortcuts.ways:
			if view.has_point(to_screen(way.points[0])):
				var line := PackedVector2Array()
				for point in way.points:
					line.append(to_screen(point))
				var open := _fares.shortcuts.is_open(way)
				_marks.draw_polyline(line, UiStyle.INK, 9.0)
				_marks.draw_polyline(line, UiStyle.TEAL.lightened(0.45) if open else Color("a08fb0"), 5.0)
	for place: Dictionary in _places:
		var at := to_screen(Vector2(place.x, place.z))
		if view.has_point(at):
			var chosen_one: bool = picked.get("id", "") == place.id
			_dot(at, 13.0 if chosen_one else 9.0, UiStyle.YELLOW if chosen_one else (UiStyle.TEAL if place.id in SaveGame.postcards else UiStyle.CREAM))
			taken.append(Vector3(at.x, at.y, 14))
	if _fares != null:
		if _fares.course() != null:
			_dot(to_screen(Vector2(_fares.course().goal.x, _fares.course().goal.z)), 15.0, UiStyle.PINK)
		else:
			for person in _fares.waiting:
				_dot(to_screen(Vector2(person.stop.x, person.stop.z)), 9.0, UiStyle.YELLOW)
	var font := UiStyle.FONT
	if story_at != Vector3.INF:
		var at := to_screen(Vector2(story_at.x, story_at.z))
		_star(at, 24.0, UiStyle.INK)
		_star(at, 17.0, UiStyle.PINK)
		_text(font, at + Vector2(0, -30), 0.0, tr("STORY_MARK"), 20, UiStyle.PINK.lightened(0.4), taken)
	if zoom > 0.16:
		for place: Dictionary in _places:
			var at := to_screen(Vector2(place.x, place.z))
			if view.grow(100).has_point(at):
				_text(font, at + Vector2(0, -20), 0.0, tr("MODEL_" + str(place.id).to_upper()), 17, UiStyle.YELLOW, taken)
	if _fares != null and _fares.tianguis != null and zoom > 0.1:
		for market in _fares.tianguis.today():
			var at := to_screen(market.at)
			if view.grow(100).has_point(at):
				_text(font, at + Vector2(0, -16), 0.0, "Tianguis " + market.name, 17, TIANGUIS.lightened(0.3), taken)
	if _fares != null and _fares.respeto != null and zoom < 0.7:
		for i in _fares.respeto.colonias.all.size():
			var colonia := _fares.respeto.colonias.all[i]
			var at := to_screen(colonia.middle)
			if view.has_point(at) and _text(font, at, 0.0, colonia.name, 15 if zoom < 0.13 else 20, Color("ffb5d2"), taken) and zoom > 0.1:
				StarRow.draw_on(_marks, at + Vector2(0, 22), 7.0, _fares.respeto.rank(i))
	for row: Array in _names:
		if row[3] > (RoadGraph.Kind.LANE if zoom > NAMES_FROM else RoadGraph.Kind.TERTIARY if zoom > 0.12 else RoadGraph.Kind.SECONDARY):
			break
		var at := to_screen(row[0])
		if view.has_point(at):
			_text(font, at, row[1], row[2], 15 if row[3] >= RoadGraph.Kind.TERTIARY else 18, UiStyle.CREAM, taken)
			if taken.size() > 260:
				break
	# You are here.
	var ahead := Vector2(-_vehicle.global_basis.z.x, -_vehicle.global_basis.z.z).normalized()
	var me := to_screen(_here())
	for grow: float in [1.0, 0.68]:
		_marks.draw_colored_polygon(PackedVector2Array([me + ahead * 27.0 * grow, me + ahead.rotated(2.5) * 23.0 * grow,
			me - ahead * 8.0 * grow, me + ahead.rotated(-2.5) * 23.0 * grow]), UiStyle.INK if grow == 1.0 else UiStyle.PINK.lightened(0.25))


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * radius * (1.0 if i % 2 == 0 else 0.5))
	_marks.draw_colored_polygon(points, color)


func _dot(at: Vector2, radius: float, color: Color) -> void:
	for ring: Array in [[radius + 4.0, UiStyle.INK], [radius, color]]:
		var half := Vector2(ring[0], ring[0])
		_marks.draw_texture_rect(UiStyle.disc(), Rect2(at - half, half * 2.0), false, ring[1])


## Write a name when nothing else is there. "taken" has circles: x, y, radius.
func _text(font: Font, at: Vector2, angle: float, text: String, letters: int, color: Color, taken: Array[Vector3]) -> bool:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var along := Vector2.from_angle(angle)
	var circles: Array[Vector3] = []
	var step := letters * 1.1
	var many := ceili(width / step)
	for i in many + 1:
		var point := at + along * (float(i) / many - 0.5) * width
		for other in taken:
			if Vector2(other.x, other.y).distance_to(point) < other.z + letters * 0.75:
				return false
		circles.append(Vector3(point.x, point.y, letters * 0.75))
	taken.append_array(circles)
	_marks.draw_set_transform(at, angle)
	var start := Vector2(-width * 0.5, letters * 0.35)
	_marks.draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 6, UiStyle.INK)
	_marks.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
	_marks.draw_set_transform(Vector2.ZERO)
	return true
