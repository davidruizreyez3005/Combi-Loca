class_name ChunkBuilder
extends RefCounted
## Turns one baked chunk into mesh arrays and collision triangles. It runs in a
## worker thread and touches no nodes.

const SIZE := 250.0
## Close detail is split into small cells and middle detail into bigger ones, so
## each appears only near the camera. Simple boxes for the houses are always there.
const NEAR_CELLS := 4
## Bars, bolts, leaves: only for what is right in front.
const FINE_DISTANCE := 48.0
const NEAR_DISTANCE := 92.0
const MIDDLE_CELLS := 2
const MIDDLE_DISTANCE := 190.0
const FENCE_HEIGHT := 2.5
const WALL_HEIGHT := 9.0
const EDGE_HEIGHT := 30.0
const WATER := Color("5cc0d6")
## Colors of steel fences: university, stadium, others.
const BARS := [Color("1f9a92"), Color("2f52b8"), Color("fff3d6")]
const PATH := Color("cbb7c0")

class Part:
	var kind := "world"
	var arrays := []
	var hull := []
	## Hidden beyond this distance; 0 means always visible.
	var distance := 0.0

var data: ChunkData
var parts: Array[Part] = []
var ground_faces := PackedVector3Array()
var wall_faces := PackedVector3Array()
var post_faces := PackedVector3Array()
var potholes: Array[Vector3] = []
## People who live here, as [position, heading, kind, walking distance].
var people: Array = []
## Posts of the traffic lights, in map meters.
var lights: Array[Transform3D] = []
## Things that make a sound, as [position, number of the prop].
var sources: Array = []
## Trees in each near cell, for the birds.
var tree_count := PackedInt32Array()

var _near: Array[MeshBuilder] = []
var _fine: Array[MeshBuilder] = []
var _middle: Array[MeshBuilder] = []


func build(path: String, corner: Vector2, stock: ModelStock) -> void:
	data = ChunkData.load_file(path)
	if data == null:
		return
	tree_count.resize(NEAR_CELLS * NEAR_CELLS)
	for i in NEAR_CELLS * NEAR_CELLS:
		_near.append(MeshBuilder.new())
		_fine.append(MeshBuilder.new())
	for i in MIDDLE_CELLS * MIDDLE_CELLS:
		_middle.append(MeshBuilder.new())
	_ground()
	_shadows()
	_houses(stock, corner)
	_street(corner)
	_walls_and_fences()
	_places()
	for mesh in _near:
		_add("world", mesh.arrays(), mesh.hull_arrays(), NEAR_DISTANCE)
	for mesh in _fine:
		_add("world", mesh.arrays(), [], FINE_DISTANCE)
	for mesh in _middle:
		_add("world", mesh.arrays(), mesh.hull_arrays(), MIDDLE_DISTANCE)
	for row in data.rows("collision"):
		_wall(wall_faces, row, WALL_HEIGHT)
	# The border of the municipality: nobody drives past it, so it faces inward.
	for row in data.rows("edge"):
		_wall(post_faces, PackedFloat32Array([row[2], row[3], row[0], row[1]]), EDGE_HEIGHT)
	for row in data.rows("people"):
		people.append([Vector3(row[0] + corner.x, StreetKit.CURB, row[1] + corner.y), row[2], int(row[3]), row[4]])


## Two triangles that stop the vehicle, from a segment [x, z, x, z].
func _wall(faces: PackedVector3Array, row: PackedFloat32Array, height: float) -> void:
	var a := Vector3(row[0], 0, row[1])
	var b := Vector3(row[2], 0, row[3])
	var up := Vector3.UP * height
	faces.append_array([a, b + up, b, a, a + up, b + up])


## Painted walls, signs on big buildings, and the steel fences of the campus and the stadium.
func _walls_and_fences() -> void:
	for row in data.rows("bardas"):
		_picture(row, 0.24, 2.36, Toon.wall_uv(int(row[4]) % Toon.WALL_COUNT))
	for row in data.rows("big_signs"):
		var roll := int(row[4])
		_picture(row, row[5], row[5] + Vector2(row[2] - row[0], row[3] - row[1]).length() * 0.25, Toon.sign_uv(roll % Toon.SIGN_COUNT))
	for row in data.rows("bars"):
		var cell := _cell((row[0] + row[2]) * 0.5, (row[1] + row[3]) * 0.5, NEAR_CELLS)
		StreetKit.bar_fence(_near[cell], _fine[cell], Vector3(row[0], StreetKit.CURB, row[1]),
				Vector3(row[2], StreetKit.CURB, row[3]), BARS[int(row[4]) % BARS.size()])
		for side: Array in [[0, 1, 2, 3], [2, 3, 0, 1]]:
			_wall(post_faces, PackedFloat32Array([row[side[0]], row[side[1]], row[side[2]], row[side[3]]]), FENCE_HEIGHT)


## The businesses of the map, with their parody names: x, z, turn, sign, width, height
## above the ground, and how it hangs: 0 on a wall, 1 on a pole, 2 flat on a gas station.
func _places() -> void:
	for row in data.rows("places"):
		var index := int(row[3])
		var width := row[4]
		var place := Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], StreetKit.CURB, row[1]))
		var half := Vector3(width * 0.5, 0, 0)
		var up := Vector3(0, width * 0.125, 0)
		if int(row[6]) == 1:
			var tall := _middle_cell(row[0], row[1])
			tall.transform = place
			var center := Vector3(0, row[5], 0)
			tall.cylinder(Vector3.ZERO, center, 0.15, 6, Color("e9e2ee"), 0.12, Color("e9e2ee"), true)
			tall.box(center, Vector3(width + 0.24, width * 0.25 + 0.24, 0.26), HouseBuilder.DARK, true)
			for side: float in [-1.0, 1.0]:
				var face := center + Vector3(0, 0, side * 0.15)
				tall.quad(face - half * side - up, face + half * side - up, face + half * side + up, face - half * side + up, Color.WHITE, Toon.sign_uv(index))
			tall.transform = Transform3D.IDENTITY
			_block(place, 0.3, 0.3, 5.0)
			continue
		var mesh := _near_cell(row[0], row[1])
		mesh.transform = place
		var middle := Vector3(0, row[5] + up.y, 0.12)
		var lift := Vector3(0, 0, 0.05)
		mesh.box(middle - Vector3(0, 0, 0.05), Vector3(width + 0.2, width * 0.25 + 0.2, 0.1), HouseBuilder.DARK, true)
		mesh.quad(middle + lift - half - up, middle + lift + half - up, middle + lift + half + up, middle + lift - half + up, Color.WHITE, Toon.sign_uv(index))
		if index >= Toon.SIGN_COUNT and row[6] < 0.5:
			HouseBuilder.blade(mesh, Vector3(half.x - 0.1, row[5] + 0.7, 0.95), Vector2(1.2, 1.2), Toon.emblem_uv(index))
		mesh.transform = Transform3D.IDENTITY


## A picture on a wall that runs left to right as seen from the street.
func _picture(row: PackedFloat32Array, low: float, high: float, uv: Rect2) -> void:
	var a := Vector3(row[0], 0, row[1])
	var b := Vector3(row[2], 0, row[3])
	var out := (b - a).cross(Vector3.UP).normalized() * 0.09
	_near_cell((row[0] + row[2]) * 0.5, (row[1] + row[3]) * 0.5).quad(a + out + Vector3.UP * low, b + out + Vector3.UP * low,
			b + out + Vector3.UP * high, a + out + Vector3.UP * high, Color.WHITE, uv)


func _ground() -> void:
	var mesh := MeshBuilder.new()
	mesh.quad(Vector3(0, 0, SIZE), Vector3(SIZE, 0, SIZE), Vector3(SIZE, 0, 0), Vector3.ZERO, StreetKit.ASPHALT)
	for strip: Array in [["curb", 0.0, StreetKit.CURB, StreetKit.CURB_COLOR], ["fence", StreetKit.CURB, FENCE_HEIGHT, WallKit.PLOT]]:
		for row in data.rows(strip[0]):
			var a := Vector3(row[0], strip[1], row[1])
			var b := Vector3(row[2], strip[1], row[3])
			var up := Vector3.UP * (float(strip[2]) - float(strip[1]))
			mesh.quad(a, b, b + up, a + up, strip[3])
	_buildings(mesh)
	var arrays := mesh.arrays()
	for layer: Array in [["walk", StreetKit.SIDEWALK_COLOR], ["grass", StreetKit.GRASS], ["path", PATH], ["water", WATER]]:
		var points := data.points(layer[0])
		if points.is_empty():
			continue
		var normals := PackedVector3Array()
		normals.resize(points.size())
		normals.fill(Vector3.UP)
		ground_faces.append_array(points)
		var colors := PackedColorArray()
		colors.resize(points.size())
		colors.fill(layer[1])
		var first: int = arrays[Mesh.ARRAY_VERTEX].size()
		arrays[Mesh.ARRAY_VERTEX].append_array(points)
		arrays[Mesh.ARRAY_NORMAL].append_array(normals)
		arrays[Mesh.ARRAY_COLOR].append_array(colors)
		var indices := PackedInt32Array()
		indices.resize(points.size())
		for i in points.size():
			indices[i] = first + i
		arrays[Mesh.ARRAY_INDEX].append_array(indices)
	arrays[Mesh.ARRAY_TEX_UV] = null
	_add("ground", arrays)


## Buildings with a real footprint on the map: markets, schools, halls.
func _buildings(mesh: MeshBuilder) -> void:
	for row in data.rows("building_walls"):
		var x := (row[0] + row[2]) * 0.5
		var z := (row[1] + row[3]) * 0.5
		if int(row[6]) == WallKit.Look.OPEN_ROOF:
			# A roof on posts.
			var a := Vector3(row[0], 0, row[1])
			var b := Vector3(row[2], 0, row[3])
			var height := row[4]
			var color: Color = WallKit.COLORS[int(row[5]) % WallKit.COLORS.size()]
			mesh.quad(a + Vector3.UP * (height - 0.6), b + Vector3.UP * (height - 0.6), b + Vector3.UP * height, a + Vector3.UP * height, color)
			mesh.quad(b + Vector3.UP * (height - 0.6), a + Vector3.UP * (height - 0.6), a + Vector3.UP * height, b + Vector3.UP * height, color)
			mesh.box(a + Vector3.UP * height * 0.5, Vector3(0.25, height, 0.25), StreetKit.POLE)
			continue
		WallKit.building(mesh, _middle_cell(x, z), _near_cell(x, z), row)
	var roof := data.points("building_roofs")
	for i in range(0, roof.size(), 3):
		mesh.triangle(roof[i + 2], roof[i + 1], roof[i], HouseBuilder.CONCRETE)
	for row in data.rows("sides"):
		var cell := _cell((row[0] + row[2]) * 0.5, (row[1] + row[3]) * 0.5, NEAR_CELLS)
		WallKit.side(_near[cell], _fine[cell], row)
	for row in data.rows("plots"):
		WallKit.plot(_near_cell((row[0] + row[2]) * 0.5, (row[1] + row[3]) * 0.5), row, FENCE_HEIGHT)


func _shadows() -> void:
	var vertices := data.points("shadow_road")
	vertices.append_array(data.points("shadow_walk"))
	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	_add("shadow", arrays)


func _houses(stock: ModelStock, corner: Vector2) -> void:
	var far := MeshBuilder.new()
	for row in data.rows("lots"):
		var list: Array = stock.houses[int(row[5])]
		var pair: Array = list[int(row[6]) % list.size()]
		var turn := Basis(Vector3.UP, row[2]) * Basis.from_scale(Vector3(row[3] / ModelStock.WIDTH, 1, row[4] / ModelStock.DEPTH))
		var place := Transform3D(turn, Vector3(row[0], StreetKit.CURB, row[1]))
		var cell := _cell(row[0], row[1], NEAR_CELLS)
		_near[cell].append(pair[0], place)
		_fine[cell].append(pair[2], place)
		far.append(pair[1], place)
		_middle_cell(row[0], row[1]).append(pair[3], place)
	_add("world", far.arrays())
	for row in data.rows("props"):
		# No parked cars and no carts where the tianguis is today.
		if Tianguis.is_covered(Vector2(row[0] + corner.x, row[1] + corner.y)):
			continue
		var place := Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], row[4], row[1]))
		_near_cell(row[0], row[1]).append(stock.props[int(row[3])], place)
		if stock.loud.has(int(row[3])):
			sources.append([Vector3(row[0] + corner.x, StreetKit.CURB, row[1] + corner.y), int(row[3])])
		if int(row[3]) == stock.gas_station:
			for island: Rect2 in StreetProps.PUMP_ISLANDS:
				var middle := island.get_center()
				_block(place.translated_local(Vector3(middle.x, 0, middle.y)), island.size.x, island.size.y, 1.6)
			continue
		_block(place, row[5], row[6], 1.6)


func _near_cell(x: float, z: float) -> MeshBuilder:
	return _near[_cell(x, z, NEAR_CELLS)]


func _middle_cell(x: float, z: float) -> MeshBuilder:
	return _middle[_cell(x, z, MIDDLE_CELLS)]


func _cell(x: float, z: float, count: int) -> int:
	var step := SIZE / count
	return clampi(int(x / step), 0, count - 1) + clampi(int(z / step), 0, count - 1) * count


## Paint, topes, potholes, poles, trees, lights and signs.
func _street(corner: Vector2) -> void:
	for row in data.rows("paint"):
		var mesh := _middle_cell(row[0], row[1])
		mesh.transform = _place(row)
		StreetKit.mark(mesh, Vector3.ZERO, Vector2(row[3], row[4]))
	for mesh in _near + _middle:
		mesh.transform = Transform3D.IDENTITY
	for row in data.rows("potholes"):
		StreetKit.pothole(_near_cell(row[0], row[1]), Vector3(row[0], row[1], row[2]))
		potholes.append(Vector3(row[0] + corner.x, row[1] + corner.y, row[2]))
	for row in data.rows("topes"):
		var place := _place(row)
		StreetKit.tope(_near_cell(row[0], row[1]), place, row[3])
		var p := StreetKit.tope_points(place, row[3])
		for i in 3:
			ground_faces.append_array([p[i], p[i + 1], p[i + 5], p[i], p[i + 5], p[i + 4]])
	for row in data.rows("flags"):
		StreetKit.paper_flags(_near_cell(row[0], row[1]), _place(row), row[3])
	for row in data.rows("barriers"):
		var place := _place(row)
		StreetKit.barrier(_middle_cell(row[0], row[1]), place, row[3])
		_block(place, row[3], 0.5, 1.4)
	for row in data.rows("poles"):
		var place := _place(row, StreetKit.CURB)
		StreetKit.pole(_middle_cell(row[0], row[1]), place, row[3] > 0.5)
		_block(place, 0.3, 0.3, 5.0)
	for row in data.rows("wires"):
		var mesh := _near_cell((row[0] + row[2]) * 0.5, (row[1] + row[3]) * 0.5)
		var from := Vector3(row[0], StreetKit.CURB, row[1])
		var to := Vector3(row[2], StreetKit.CURB, row[3])
		var side := (to - from).cross(Vector3.UP).normalized()
		for wire: Vector3 in [side * -0.8 + Vector3.UP * 7.9, side * 0.8 + Vector3.UP * 7.9, side * 0.1 + Vector3.UP * 6.0]:
			StreetKit.hang(mesh, from + wire, to + wire, 0.7 if wire.y > 7 else 1.1, 0.05)
	for row in data.rows("trees"):
		var at := Vector3(row[0], StreetKit.CURB, row[1])
		var mesh := _middle_cell(row[0], row[1])
		if int(row[4]) != 3:
			tree_count[_cell(row[0], row[1], NEAR_CELLS)] += 1
		# The kinds are named in tools/osm/bake.py.
		match int(row[4]):
			0: StreetKit.tree(mesh, at, row[2], row[3])
			1: StreetKit.tree(mesh, at, row[2], row[3], 1.9 * row[2])
			2: StreetKit.palm(mesh, at, 1.25 * row[2], row[3], _fine[_cell(row[0], row[1], NEAR_CELLS)])
			3:
				StreetKit.bush(_near_cell(row[0], row[1]), at, row[2], row[3])
				continue
		_block(Transform3D(Basis.IDENTITY, at), 0.5, 0.5, 2.0)
	for row in data.rows("signals"):
		var place := _place(row, StreetKit.CURB)
		StreetKit.traffic_light(_near_cell(row[0], row[1]), place)
		lights.append(place.translated(Vector3(corner.x, 0, corner.y)))
		_block(place, 0.3, 0.3, 4.0)
	for post: Array in data.signs:
		StreetKit.sign_post(_near_cell(post[0], post[1]), Vector3(post[0], StreetKit.CURB, post[1]), [post[2][0][1], post[2][1][1]])


func _place(row: PackedFloat32Array, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], y, row[1]))


## Four vertical faces that stop the vehicle.
func _block(place: Transform3D, width: float, depth: float, height: float) -> void:
	var corners: Array[Vector3] = [Vector3(-width, 0, depth) * 0.5, Vector3(width, 0, depth) * 0.5,
		Vector3(width, 0, -depth) * 0.5, Vector3(-width, 0, -depth) * 0.5]
	for i in 4:
		var a := place * corners[i]
		var b := place * corners[(i + 1) % 4]
		var up := Vector3.UP * height
		post_faces.append_array([a, b + up, b, a, a + up, b + up])


func _add(kind: String, arrays: Array, hull := [], distance := 0.0) -> void:
	if arrays.is_empty():
		return
	var part := Part.new()
	part.kind = kind
	part.arrays = arrays
	part.hull = hull
	part.distance = distance
	parts.append(part)
