class_name RoadGraph
extends RefCounted
## The streets of Neza as a network, from roads.bin (written by tools/osm/graph.py).
## A piece of street between two crossings is an "edge". A "way" is an edge in one
## direction: edge * 2 follows the points of the map, edge * 2 + 1 goes back.
## Positions are Vector2(x, z) in map meters.

enum Kind { FAST, LINK, PRIMARY, SECONDARY, TERTIARY, STREET, LANE }

const PATH := "res://data/world/neza/roads.bin"
const CELL := 125.0
## Routes prefer avenues a little, because the streets of the barrio have topes.
const EFFORT := [1.0, 1.0, 1.0, 1.0, 1.0, 1.15, 1.4]
## Streets with a tianguis today: routes go around them when that is not much longer.
const CLOSED_EFFORT := 2.6
## More for each meter of water: 40 cm make a street 3 times as long. Whoever goes through
## anyway may find a shortcut.
const WATER_EFFORT := 5.0
## The streets of Neza run in two directions, 27 degrees off the compass.
const GRID_TURN := deg_to_rad(27.0)
const GREEN_TIME := 9.0
const YELLOW_TIME := 2.0
const ALL_RED_TIME := 1.5

## The closest point of the network to some place.
class Spot:
	var edge := -1
	## Meters from the first point of the edge.
	var along := 0.0
	var point := Vector2.ZERO
	var direction := Vector2.ZERO
	var distance := INF

## All the distances to one destination, so any position knows how far it is.
class Trip:
	var spot: Spot
	var target := Vector2.ZERO
	var cost := PackedFloat32Array()
	## The effort of the streets when this was measured. The rain changes it later.
	var effort := PackedFloat32Array()

var nodes := PackedVector2Array()
var lights := PackedByteArray()
## The north and the south of the municipality are separate networks.
var part := PackedByteArray()
var points := PackedVector2Array()
var from := PackedInt32Array()
var to := PackedInt32Array()
var first := PackedInt32Array()
var count := PackedInt32Array()
var ahead := PackedInt32Array()
var back := PackedInt32Array()
var kind := PackedInt32Array()
var width := PackedFloat32Array()
var length := PackedFloat32Array()
var street := PackedInt32Array()
var names: Array = []
## Names of the parody signs.
var signs: Array = []
## Rows of [x, z, turn, street, cross street], and [x, z, turn, street, sign or landmark].
var stops := PackedFloat32Array()
var places := PackedFloat32Array()

## 1 for a street that has a tianguis today.
var closed := PackedByteArray()
## Meters of water on each street, from the rain.
var flooded := PackedFloat32Array()
## A street with something across it that nobody can pass, and where on the street it stands.
var wall_edge := -1
var wall_along := 0.0
## What a meter of each street costs on a route.
var effort := PackedFloat32Array()

var _ways_start := PackedInt32Array()
var _ways := PackedInt32Array()
var _cells := {}
var _stop_cells := {}


static func load_file(path := PATH) -> RoadGraph:
	var data := ChunkData.load_file(path)
	if data == null:
		return null
	var graph := RoadGraph.new()
	graph.names = data.names
	graph.signs = data.signs
	var values := data.flat("points")
	graph.points.resize(values.size() / 2)
	for i in graph.points.size():
		graph.points[i] = Vector2(values[i * 2], values[i * 2 + 1])
	values = data.flat("nodes")
	for i in range(0, values.size(), 4):
		graph.nodes.append(Vector2(values[i], values[i + 1]))
		graph.lights.append(int(values[i + 2]))
		graph.part.append(int(values[i + 3]))
	values = data.flat("edges")
	for i in range(0, values.size(), 9):
		graph._add_edge(values, i)
	graph.stops = data.flat("stops")
	graph.places = data.flat("places")
	for i in range(0, graph.stops.size(), 5):
		var cell := Vector2i(floori(graph.stops[i] / CELL), floori(graph.stops[i + 1] / CELL))
		(graph._stop_cells.get_or_add(cell, []) as Array).append(i)
	graph._link()
	graph.set_closed([])
	return graph


func _add_edge(values: PackedFloat32Array, i: int) -> void:
	var edge := from.size()
	from.append(int(values[i]))
	to.append(int(values[i + 1]))
	var start := int(values[i + 2])
	var many := int(values[i + 3])
	first.append(start)
	count.append(many)
	ahead.append(int(values[i + 4]))
	back.append(int(values[i + 5]))
	kind.append(int(values[i + 6]))
	width.append(values[i + 7])
	street.append(int(values[i + 8]))
	var total := 0.0
	var low := points[start]
	var high := low
	for k in range(start + 1, start + many):
		total += points[k].distance_to(points[k - 1])
		low = low.min(points[k])
		high = high.max(points[k])
	length.append(total)
	for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
		for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
			(_cells.get_or_add(Vector2i(x, y), []) as Array).append(edge)


## Routes are measured in a thread, so nobody may be measuring one now.
func set_closed(edges: Array) -> void:
	closed.resize(kind.size())
	closed.fill(0)
	for edge: int in edges:
		closed[edge] = 1
	_update_effort()


## Meters of water by street, or nothing when it is dry. Again, nobody may be measuring a route.
func set_flooded(depths: Dictionary) -> void:
	flooded.resize(kind.size())
	flooded.fill(0.0)
	for edge: int in depths:
		flooded[edge] = depths[edge]
	_update_effort()


func _update_effort() -> void:
	flooded.resize(kind.size())
	effort.resize(kind.size())
	for edge in kind.size():
		effort[edge] = EFFORT[kind[edge]] * (CLOSED_EFFORT if closed[edge] == 1 else 1.0) * (1.0 + WATER_EFFORT * flooded[edge])


## For every crossing, the ways that leave it, also those against the arrow.
func _link() -> void:
	var many := PackedInt32Array()
	many.resize(nodes.size() + 1)
	for edge in from.size():
		many[from[edge]] += 1
		many[to[edge]] += 1
	_ways_start.resize(nodes.size() + 1)
	var sum := 0
	for node in nodes.size() + 1:
		_ways_start[node] = sum
		sum += many[node]
	_ways.resize(sum)
	var next := _ways_start.duplicate()
	for edge in from.size():
		_ways[next[from[edge]]] = edge * 2
		next[from[edge]] += 1
		_ways[next[to[edge]]] = edge * 2 + 1
		next[to[edge]] += 1


func ways_from(node: int) -> PackedInt32Array:
	return _ways.slice(_ways_start[node], _ways_start[node + 1])


func degree(node: int) -> int:
	return _ways_start[node + 1] - _ways_start[node]


func start_of(way: int) -> int:
	return from[way / 2] if way % 2 == 0 else to[way / 2]


func end_of(way: int) -> int:
	return to[way / 2] if way % 2 == 0 else from[way / 2]


## Lanes in this direction. 0 means that the street is one-way the other way.
func lanes(way: int) -> int:
	return ahead[way / 2] if way % 2 == 0 else back[way / 2]


## A street of the barrio: one shared lane between parked cars.
func is_shared(edge: int) -> bool:
	return back[edge] > 0 and (width[edge] < 7.4 or kind[edge] >= Kind.STREET)


## The points of a way, in the direction of travel.
func line_of(way: int) -> PackedVector2Array:
	var edge := way / 2
	var line := points.slice(first[edge], first[edge] + count[edge])
	if way % 2 == 1:
		line.reverse()
	return line


## Direction of travel at the start or at the end of a way.
func heading(way: int, at_end: bool) -> Vector2:
	var edge := way / 2
	var begin := first[edge]
	var last := begin + count[edge] - 1
	var out := points[begin].direction_to(points[begin + 1])
	if (way % 2 == 0) == at_end:
		out = points[last - 1].direction_to(points[last])
	return out if way % 2 == 0 else -out


## How far a lane is to the right of the middle of the street.
func lane_offset(way: int, lane: int) -> float:
	var edge := way / 2
	if is_shared(edge):
		return 0.0
	var many := lanes(way)
	if back[edge] == 0:
		return (lane + 0.5) * width[edge] / many - width[edge] * 0.5
	return (lane + 0.5) * width[edge] * 0.5 / many


func edges_in(cell: Vector2i) -> Array:
	return _cells.get(cell, [])


func nearest(at: Vector2, reach := 90.0) -> Spot:
	var best := Spot.new()
	var here := Vector2i(floori(at.x / CELL), floori(at.y / CELL))
	var closest := reach * reach
	for x in range(here.x - 1, here.x + 2):
		for y in range(here.y - 1, here.y + 2):
			# Skip the squares around this one that are farther than what was found.
			var corner := Vector2(x, y) * CELL
			if at.distance_squared_to(at.clamp(corner, corner + Vector2(CELL, CELL))) > closest:
				continue
			for edge: int in edges_in(Vector2i(x, y)):
				var start := first[edge]
				for i in range(start, start + count[edge] - 1):
					var point := Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1])
					var away := at.distance_squared_to(point)
					if away < closest:
						closest = away
						best.edge = edge
						best.point = point
						best.along = i
	if best.edge < 0:
		return best
	best.distance = sqrt(closest)
	var index := int(best.along)
	best.direction = points[index].direction_to(points[index + 1])
	best.along = points[index].distance_to(best.point)
	for i in range(first[best.edge] + 1, index + 1):
		best.along += points[i].distance_to(points[i - 1])
	return best


## Rows of "stops" in the square around a place.
func stops_near(at: Vector2, reach: float) -> Array[int]:
	var out: Array[int] = []
	for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for y in range(floori((at.y - reach) / CELL), floori((at.y + reach) / CELL) + 1):
			for i: int in _stop_cells.get(Vector2i(x, y), []):
				if at.distance_to(Vector2(stops[i], stops[i + 1])) < reach:
					out.append(i)
	return out


## The name of a street, or an empty text.
func name_of(index: int) -> String:
	return names[index] if index >= 0 else ""


# Routes -------------------------------------------------------------------------

## Measure the way to a place from everywhere, by the rules of the road. It takes a moment, so
## the game does this in a worker thread. It only reads the network.
## "most" stops the search at that many meters, which makes it quick.
func trip_to(target: Vector2, most := INF) -> Trip:
	var trip := Trip.new()
	trip.target = target
	trip.effort = effort
	trip.spot = nearest(target)
	trip.cost.resize(nodes.size())
	trip.cost.fill(INF)
	if trip.spot.edge < 0:
		return trip
	var edge := trip.spot.edge
	var each := trip.effort[edge]
	# Waves of 20 m: the closest crossings first.
	var waves := {}
	if ahead[edge] > 0 and not (edge == wall_edge and trip.spot.along > wall_along):
		_reach(trip, waves, from[edge], trip.spot.along * each)
	if back[edge] > 0 and not (edge == wall_edge and trip.spot.along < wall_along):
		_reach(trip, waves, to[edge], (length[edge] - trip.spot.along) * each)
	var wave := 0
	var empty := 0
	while empty < 200 and wave * 20.0 < most:
		if not waves.has(wave):
			wave += 1
			empty += 1
			continue
		empty = 0
		var todo: Array = waves[wave]
		waves.erase(wave)
		for node: int in todo:
			var here := trip.cost[node]
			for i in range(_ways_start[node], _ways_start[node + 1]):
				var way := _ways[i]
				# This way leaves the crossing, so the other direction arrives.
				if lanes(way ^ 1) > 0 and way / 2 != wall_edge:
					_reach(trip, waves, end_of(way), here + length[way / 2] * trip.effort[way / 2])
	return trip


func _reach(trip: Trip, waves: Dictionary, node: int, cost: float) -> void:
	if cost < trip.cost[node] - 0.01:
		trip.cost[node] = cost
		(waves.get_or_add(int(cost / 20.0), []) as Array).append(node)


## Meters from a point of the network to the destination, by the rules of the road.
func remaining(trip: Trip, spot: Spot) -> float:
	return minf(_remaining_on(trip, spot, spot.edge * 2), _remaining_on(trip, spot, spot.edge * 2 + 1))


func _remaining_on(trip: Trip, spot: Spot, way: int) -> float:
	if spot.edge < 0 or lanes(way) == 0:
		return INF
	var edge := way / 2
	var each := trip.effort[edge]
	var left := length[edge] - spot.along if way % 2 == 0 else spot.along
	var out := left * each + trip.cost[end_of(way)]
	if edge == wall_edge and (spot.along < wall_along) == (way % 2 == 0):
		out = INF
	if edge == trip.spot.edge and not (edge == wall_edge and (spot.along < wall_along) != (trip.spot.along < wall_along)):
		var straight := trip.spot.along - spot.along if way % 2 == 0 else spot.along - trip.spot.along
		if straight >= 0.0:
			out = minf(out, straight * each)
	return out


## The point of the route some meters ahead, for the arrow.
func ahead_on_route(trip: Trip, spot: Spot, meters: float) -> Vector2:
	var route := route_points(trip, spot, meters)
	return route[route.size() - 1]


## The next meters of the route as a line. The first point is on the street next to the vehicle.
func route_points(trip: Trip, spot: Spot, meters: float) -> PackedVector2Array:
	var out := PackedVector2Array([spot.point])
	var way := spot.edge * 2
	if _remaining_on(trip, spot, way + 1) < _remaining_on(trip, spot, way):
		way += 1
	var skip := spot.along if way % 2 == 0 else length[spot.edge] - spot.along
	var left := meters
	for step in 400:
		var last := way / 2 == trip.spot.edge and (step > 0 or _is_before(trip, spot, way))
		var stop := INF
		if last:
			stop = trip.spot.along if way % 2 == 0 else length[way / 2] - trip.spot.along
		var line := line_of(way)
		var walked := 0.0
		for i in range(1, line.size()):
			var piece := line[i - 1].distance_to(line[i])
			var end := walked + piece
			if end > skip:
				var goal := minf(minf(end, stop), maxf(skip, walked) + left)
				out.append(line[i - 1].lerp(line[i], (goal - walked) / maxf(piece, 0.001)))
				left -= goal - maxf(skip, walked)
				if left <= 0.01 or goal >= stop:
					return out
			walked = end
		skip = 0.0
		way = next_way(trip, end_of(way))
		if way < 0:
			return out
	return out


func _is_before(trip: Trip, spot: Spot, way: int) -> bool:
	return trip.spot.along >= spot.along if way % 2 == 0 else trip.spot.along <= spot.along


func next_way(trip: Trip, node: int) -> int:
	var best := -1
	var cheapest := INF
	for i in range(_ways_start[node], _ways_start[node + 1]):
		var way := _ways[i]
		if lanes(way) == 0:
			continue
		var edge := way / 2
		var cost: float = trip.cost[end_of(way)] + length[edge] * trip.effort[edge]
		if edge == wall_edge:
			cost = INF
		if edge == trip.spot.edge and not (edge == wall_edge and (way % 2 == 0) != (trip.spot.along < wall_along)):
			cost = minf(cost, (trip.spot.along if way % 2 == 0 else length[edge] - trip.spot.along) * trip.effort[edge])
		if cost < cheapest:
			cheapest = cost
			best = way
	return best


# Traffic lights -----------------------------------------------------------------

## 0 is red, 1 is yellow, 2 is green, for someone who drives in this direction. All the lights
## of the city follow one clock, so the two halves of a divided avenue always agree.
static func light(direction: Vector2, clock: float) -> int:
	var turn := fposmod(atan2(direction.y, direction.x) - GRID_TURN + PI * 0.25, PI)
	var half := GREEN_TIME + YELLOW_TIME + ALL_RED_TIME
	var time := fposmod(clock + (half if turn < PI * 0.5 else 0.0), half * 2.0)
	if time < GREEN_TIME:
		return 2
	return 1 if time < GREEN_TIME + YELLOW_TIME else 0
