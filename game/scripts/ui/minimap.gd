class_name Minimap
extends Control
## The round map in the corner. The street ahead always points up. It comes closer before a turn
## and shows more of the city on a long straight street.

const RADIUS := 108.0
## The vehicle is under the middle, because the way ahead matters more than the way behind.
const VEHICLE_AT := Vector2(0, 42)
## How many meters fit between the vehicle and the upper edge, at the closest and the farthest.
const NEAREST := 80.0
const FARTHEST := 430.0
## The streets around are made up to this far, and again after this many meters.
const REACH := 640.0
const RENEW := 140.0
## How far it looks for the next turn, in meters.
const LOOK := 640.0
## A bend of less than this is still straight ahead.
const BEND := deg_to_rad(36.0)
const LOOK_TIME := 0.25
const SHADER: Shader = preload("res://shaders/minimap.gdshader")
## Half width in meters and color by the kind of street.
const STREET := [3.6, Color("9a82a3")]
const TERTIARY := [5.4, Color("d9c3b0")]
const AVENUE := [7.5, Color("fff3d6")]
const FAST := [8.0, Color("f2a154")]

## Meters to the next turn, or INF. "turn" is its angle: to the right is positive.
var next_turn := INF
var turn := 0.0
## Meters that fit ahead of the vehicle now.
var view := 160.0

var _graph: RoadGraph
var _vehicle: ArcadeVehicle
var _fares: FareGame
var _story: StoryGame
var _streets := MeshInstance2D.new()
var _route := MeshInstance2D.new()
var _paints: Array[ShaderMaterial] = []
var _front := Control.new()
var _task := -1
var _made: Array = []
## Where the streets of the mesh are centered. Small numbers stay sharp on every phone.
var _origin := Vector2.INF
var _made_at := Vector2.INF
var _stale := false
var _look := 0.0
var _heading := 0.0
var _on_route := false


func setup(graph: RoadGraph, vehicle: ArcadeVehicle, fares: FareGame, story: StoryGame) -> void:
	_graph = graph
	_vehicle = vehicle
	_fares = fares
	_story = story
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * (RADIUS + 6.0) * 2.0
	# The route stays wide enough to see when the city is small.
	for look: Array in [[_streets, 0.45], [_route, 2.4]]:
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		paint.set_shader_parameter("window", RADIUS)
		paint.set_shader_parameter("least", look[1])
		look[0].material = paint
		add_child(look[0])
		_paints.append(paint)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_heading = _facing()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The water or the tianguis have changed: draw the streets again.
func renew() -> void:
	_stale = true


func _here() -> Vector2:
	var at := _vehicle.get_global_transform_interpolated().origin
	return Vector2(at.x, at.z)


## The direction of the vehicle on the map. Up is 0.
func _facing() -> float:
	return -_vehicle.get_global_transform_interpolated().basis.get_euler().y


# What comes next ----------------------------------------------------------------

## The first bend of a line, as [meters, angle]. The angle is 0 when there is none.
static func first_turn(line: PackedVector2Array) -> Array:
	var ends := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		ends.append(ends[i - 1] + line[i].distance_to(line[i - 1]))
	var total := ends[ends.size() - 1]
	for i in range(1, line.size() - 1):
		# A corner may have several short pieces, so this compares the way before with the way after.
		var before := _on_line(line, ends, ends[i] - 14.0).direction_to(line[i])
		var after := line[i].direction_to(_on_line(line, ends, ends[i] + 16.0))
		var angle := before.angle_to(after)
		if absf(angle) > BEND:
			return [ends[i], angle]
	return [total, 0.0]


static func _on_line(line: PackedVector2Array, ends: PackedFloat32Array, meters: float) -> Vector2:
	if meters <= 0.0:
		return line[0]
	for i in range(1, line.size()):
		if ends[i] >= meters:
			return line[i - 1].lerp(line[i], (meters - ends[i - 1]) / maxf(ends[i] - ends[i - 1], 0.001))
	return line[line.size() - 1]


## How many meters the street goes on without a turn, when nobody waits for the vehicle.
static func straight_on(graph: RoadGraph, spot: RoadGraph.Spot, ahead: Vector2, most: float) -> float:
	if spot.edge < 0:
		return INF
	var way := spot.edge * 2 + (0 if spot.direction.dot(ahead) >= 0.0 else 1)
	var meters := graph.length[spot.edge] - spot.along if way % 2 == 0 else spot.along
	while meters < most:
		var course := graph.heading(way, true)
		var best := -1
		var least := BEND
		for next in graph.ways_from(graph.end_of(way)):
			if next == way ^ 1 or graph.lanes(next) == 0:
				continue
			var angle := absf(course.angle_to(graph.heading(next, false)))
			if angle < least:
				least = angle
				best = next
		if best < 0:
			return meters
		way = best
		meters += maxf(graph.length[way / 2], 1.0)
	return most


## So much of the street ahead should be in the window.
static func wanted_view(meters: float) -> float:
	# The turn itself, and a bit of the street behind it.
	return clampf(meters * 1.15 + 32.0, NEAREST, FARTHEST)


func _look_ahead() -> void:
	var here := Vector2(_vehicle.global_position.x, _vehicle.global_position.z)
	var spot := _graph.nearest(here)
	var course := _fares.course()
	_on_route = false
	turn = 0.0
	next_turn = INF
	var line := PackedVector2Array()
	if course != null and course.trip != null and spot.edge >= 0 and _graph.remaining(course.trip, spot) != INF:
		line = _graph.route_points(course.trip, spot, LOOK)
	if line.size() > 1:
		_on_route = true
		var found := first_turn(line)
		next_turn = found[0]
		turn = found[1]
	elif course != null:
		next_turn = here.distance_to(Vector2(course.goal.x, course.goal.z))
	else:
		next_turn = straight_on(_graph, spot, Vector2.UP.rotated(_heading), FARTHEST)
	_route.visible = _on_route
	if _on_route:
		var builder := Lines.new(_origin)
		builder.add(line, 9.0, UiStyle.INK)
		builder.add(line, 3.4, UiStyle.PINK.lightened(0.1))
		_route.mesh = builder.mesh()


# The streets --------------------------------------------------------------------

## Collects lines for one mesh. What comes later is on top.
class Lines:
	var origin := Vector2.ZERO
	var points := PackedVector2Array()
	var sides := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func _init(at: Vector2) -> void:
		origin = at

	func add(line: PackedVector2Array, half: float, color: Color) -> void:
		for i in range(1, line.size()):
			var a := line[i - 1] - origin
			var b := line[i] - origin
			var along := a.direction_to(b) * half * 0.6
			var side := along.orthogonal() / 0.6
			var base := points.size()
			points.append_array([a, a, b, b])
			sides.append_array([side - along, -side - along, side + along, -side + along])
			colors.append_array([color, color, color, color])
			indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])

	func arrays() -> Array:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = points
		out[Mesh.ARRAY_TEX_UV] = sides
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_INDEX] = indices
		return out

	func mesh() -> ArrayMesh:
		return to_mesh(arrays())

	static func to_mesh(out: Array) -> ArrayMesh:
		var made := ArrayMesh.new()
		if not (out[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		return made


## The streets around a place. Runs in a thread, and only reads what never changes.
static func make_streets(graph: RoadGraph, at: Vector2, special: Dictionary) -> Array:
	var found := {}
	for x in range(floori((at.x - REACH) / RoadGraph.CELL), floori((at.x + REACH) / RoadGraph.CELL) + 1):
		for y in range(floori((at.y - REACH) / RoadGraph.CELL), floori((at.y + REACH) / RoadGraph.CELL) + 1):
			for edge: int in graph.edges_in(Vector2i(x, y)):
				found[edge] = true
	var layers := [[], [], [], []]
	for edge: int in found:
		var kind := graph.kind[edge]
		var layer := 3 if kind <= RoadGraph.Kind.LINK else 2 if kind <= RoadGraph.Kind.SECONDARY else 1 if kind == RoadGraph.Kind.TERTIARY else 0
		(layers[layer] as Array).append(edge)
	var builder := Lines.new(at)
	for layer in 4:
		var look: Array = [STREET, TERTIARY, AVENUE, FAST][layer]
		for edge: int in layers[layer]:
			builder.add(graph.points.slice(graph.first[edge], graph.first[edge] + graph.count[edge]), look[0], special.get(edge, look[1]))
	return builder.arrays()


## Streets that look different today: water, and the tianguis.
func _special() -> Dictionary:
	var out := {}
	if _fares.tianguis != null:
		for market in _fares.tianguis.today():
			for edge: int in market.edges:
				out[edge] = MapScreen.TIANGUIS
	if _fares.rain != null and _fares.rain.is_flooded():
		for edge: int in _fares.rain.depths():
			out[edge] = MapScreen.FLOODED
	return out


func _renew_streets(here: Vector2) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_streets.mesh = Lines.to_mesh(_made)
		_made = []
		_origin = _made_at
		# The route is measured from the same place.
		_look = 0.0
	elif _stale or here.distance_to(_origin) > RENEW or not _origin.is_finite():
		_stale = false
		_made_at = here
		var special := _special()
		_task = WorkerThreadPool.add_task(func() -> void: _made = make_streets(_graph, here, special), false, "Minimap")


# Drawing ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _graph == null or not is_visible_in_tree():
		return
	var here := _here()
	_renew_streets(here)
	if not _origin.is_finite():
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_TIME
		_look_ahead()
	_heading = lerp_angle(_heading, _facing(), 1.0 - exp(-7.0 * delta))
	# Closer in a moment, and slowly away again.
	var wanted := wanted_view(minf(next_turn, FARTHEST))
	view = exp(lerpf(log(view), log(wanted), 1.0 - exp((-2.6 if wanted < view else -1.1) * delta)))
	var zoom := pixels_per_meter()
	var center := size * 0.5
	var pose := Transform2D(-_heading, Vector2.ONE * zoom, 0.0, center + VEHICLE_AT) * Transform2D(0.0, _origin - here)
	_streets.transform = pose
	_route.transform = pose
	for paint in _paints:
		paint.set_shader_parameter("zoom", zoom)
		paint.set_shader_parameter("middle", here - _origin - (VEHICLE_AT / zoom).rotated(_heading))
	_front.queue_redraw()


func pixels_per_meter() -> float:
	return (RADIUS + VEHICLE_AT.y) / view


## From the map of the city to a place in the window.
func to_window(at: Vector2) -> Vector2:
	return (at - _here()).rotated(-_heading) * pixels_per_meter() + size * 0.5 + VEHICLE_AT


## The ground, under the streets.
func _draw() -> void:
	_disc(self, size * 0.5, RADIUS + 6.0, UiStyle.INK)
	_disc(self, size * 0.5, RADIUS, MapScreen.LAND)


static func _disc(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(UiStyle.disc(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A place on the map. "holds" keeps it at the edge when it is farther away.
func _mark(at: Vector3, radius: float, color: Color, holds: bool) -> void:
	var middle := size * 0.5
	var away := to_window(Vector2(at.x, at.z)) - middle
	var most := RADIUS - radius * 0.4
	if away.length() > most:
		if not holds:
			return
		away = away.limit_length(most)
	_disc(_front, middle + away, radius + 3.0, UiStyle.INK)
	_disc(_front, middle + away, radius, color)


func _draw_front() -> void:
	if not _origin.is_finite():
		return
	var middle := size * 0.5
	var course := _fares.course()
	if course == null and not _fares.on_mission:
		for person in _fares.waiting:
			_mark(person.stop, 6.5, UiStyle.YELLOW, false)
	if _story != null and _story.giver != null and not _story.is_active() and _fares.ride == null:
		_mark(_story.giver.at, 8.0, UiStyle.TEAL.lightened(0.2), true)
	if course != null:
		_mark(course.goal, 9.0, UiStyle.PINK.lightened(0.1), true)
	# The vehicle.
	var me := middle + VEHICLE_AT
	var lean := _facing() - _heading
	for look: Array in [[1.0, UiStyle.INK], [0.66, UiStyle.YELLOW]]:
		var shape := PackedVector2Array()
		for corner: Vector2 in [Vector2(0, -19), Vector2(14, 14), Vector2(0, 7), Vector2(-14, 14)]:
			shape.append(me + (corner * look[0]).rotated(lean))
		_front.draw_colored_polygon(shape, look[1])
	# Where north is.
	var north := middle + Vector2.UP.rotated(-_heading) * (RADIUS + 1.0)
	_disc(_front, north, 11.0, UiStyle.INK)
	_front.draw_string(UiStyle.FONT, north + Vector2(-5.5, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.CREAM)
	if _on_route:
		_draw_turn(Vector2(middle.x, size.y - 2.0))


## The next turn: an arrow and the meters to it.
func _draw_turn(at: Vector2) -> void:
	var text := FareHud.distance_text(maxf(next_turn, 10.0))
	var wide := 124.0
	for look: Array in [[19.0, UiStyle.INK], [15.0, UiStyle.PINK.darkened(0.12)]]:
		var half: float = look[0]
		_disc(_front, at - Vector2(wide * 0.5 - 15.0, 0), half, look[1])
		_disc(_front, at + Vector2(wide * 0.5 - 15.0, 0), half, look[1])
		_front.draw_rect(Rect2(at - Vector2(wide * 0.5 - 15.0, half - 1.0), Vector2(wide - 30.0, half * 2.0 - 2.0)), look[1])
	var foot := at + Vector2(-wide * 0.5 + 18.0, 0)
	if turn == 0.0 and next_turn < LOOK - 5.0:
		# No more turns: there it is.
		_disc(_front, foot, 7.0, UiStyle.YELLOW)
	else:
		var line := PackedVector2Array([foot + Vector2(0, 10), foot + Vector2(0, -9)])
		if turn != 0.0:
			var side := signf(turn)
			line = PackedVector2Array([foot + Vector2(-6 * side, 10), foot + Vector2(-6 * side, -3), foot + Vector2(6 * side, -3)])
		var tip := line[line.size() - 1]
		var course := line[line.size() - 2].direction_to(tip)
		_front.draw_polyline(line, UiStyle.CREAM, 5.0)
		_front.draw_colored_polygon(PackedVector2Array([tip + course * 7.0, tip + course.orthogonal() * 7.5, tip - course.orthogonal() * 7.5]), UiStyle.CREAM)
	_front.draw_string(UiStyle.FONT, at + Vector2(-22, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.CREAM)
