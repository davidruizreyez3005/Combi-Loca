class_name LandmarkModels
extends RefCounted
## Landmarks of Neza as simple original cartoon models, shaped after photos of the real
## places. docs/VERIFY.md lists the sources and doubts. The front faces +Z.
const COYOTE_HEIGHT := 40.0
## Models with parts that no photo confirmed yet.
const DRAFTS: Array[String] = ["teatro", "letras_norte", "arbol_fundador", "cristo"]
## Real monuments that wait for someone to tell us where they stand.
const UNPLACED: Array[String] = ["juarez"]
const RED := Color("e0242f")
const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const GLASS := Color("4a5a86")
const STONE := Color("e3cdbd")
const GRAY := Color("cfc5c2")
const MAROON := Color("8a2b4a")
const LAVA := Color("5a4a5e")


## "coarse" makes the version for far away, with fewer corners and without the tiny parts.
static func build(id: String, coarse := false) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	if coarse:
		mesh.max_sides = 5
		mesh.min_size = 0.3
	match id:
		"coyote":
			MonumentModels.coyote(mesh, COYOTE_HEIGHT)
			MonumentModels.coyote_garden(mesh)
		"palacio": _palace(mesh)
		"catedral": _cathedral(mesh)
		"estadio": _stadium(mesh)
		"utn": _university(mesh)
		"parque_pueblo": _park_gate(mesh)
		"ciudad_jardin": _garden_city(mesh)
		"estatua_neza": StatueModels.poet_king(mesh)
		"fuente_neza": MonumentModels.fountain(mesh)
		"cuauhtemoc": MonumentModels.cuauhtemoc(mesh)
		"letras_neza": MonumentModels.letters(mesh)
		"mexico_86": MonumentModels.mexico_86(mesh)
		"pluricultural": _cultural_center(mesh)
		"cuitlahuac": MonumentModels.cuitlahuac(mesh)
		"hidalgo": MonumentModels.hidalgo(mesh)
		"morelos": MonumentModels.morelos(mesh)
		"sor_juana": MonumentModels.sor_juana(mesh)
		"zarco": StatueModels.zarco(mesh)
		"juarez": StatueModels.juarez(mesh)
		"antimonumenta": MonumentModels.antimonumenta(mesh)
		"pulpo": PlaygroundModels.octopus(mesh)
		"barquito": PlaygroundModels.ship(mesh)
		"castillito": PlaygroundModels.castle(mesh)
		"cabeza_juarez": GiantHeadModel.build(mesh)
		"locomotora": PlaygroundModels.locomotive(mesh)
		"teatro": CivicModels.theater(mesh)
		"estudiantes": CivicModels.students(mesh)
		"letras_norte": CivicModels.north_letters(mesh)
		"alberca": CivicModels.pool(mesh)
		"arbol_fundador": CivicModels.founder_tree(mesh)
		"cristo": CivicModels.christ(mesh)
		"casa_cultura": CivicModels.culture_house(mesh)
		"las_torres": CivicModels.towers(mesh)
	return mesh


## Outlines on the ground that stop a car, as (x, z), counterclockwise from above.
static func solids(id: String) -> Array[PackedVector2Array]:
	match id:
		"coyote": return [_oval(8.5, 9.5)]
		"palacio": return [_rect(0, -0.5, 80, 39), _rect(18, 30, 6, 6)]
		"catedral": return [_rect(0, -2.5, 47, 49)]
		"estadio": return [_oval(94, 76), _rect(0, 86, 9, 3), _rect(24, 86, 23, 1.2)]
		"utn": return [_rect(9, 6, 68, 1.6), _rect(-34, 8, 11, 2.5), _rect(5.6, 3.2, 2.4, 2.4)]
		"parque_pueblo": return [_rect(-6, -0.5, 56, 6), _rect(18, -22, 22, 22)]
		"ciudad_jardin": return [_rect(-1, -9, 82, 21), _rect(-6, 3.5, 0.8, 0.8), _rect(6, 3.5, 0.8, 0.8)]
		"estatua_neza": return [_rect(0, 0, 3.0, 3.0)]
		"fuente_neza": return [_oval(6.6, 6.6)]
		"cuauhtemoc": return [_rect(0, 0, 6, 6)]
		"letras_neza": return [_rect(0, 0, 11.4, 1.9)]
		"mexico_86": return [_rect(0, 0, 11.2, 5.2), _rect(-6.2, 2.6, 4, 0.9)]
		"pluricultural": return [_rect(0, 0, 57.8, 49.4)]
		"cuitlahuac": return [_rect(0, 0, 6, 6)]
		"hidalgo": return [_rect(0, 0, 4.0, 5.8)]
		"morelos": return [_oval(4.3, 4.3)]
		"sor_juana": return [_oval(5.3, 5.3)]
		"zarco": return [_rect(0, -0.25, 6.6, 1.6)]
		"juarez": return [_oval(6.3, 6.3)]
		"antimonumenta": return [_rect(0, 0, 1.0, 0.5), _rect(6.4, -0.5, 0.5, 0.5), _rect(9.0, 0.2, 0.5, 0.5), _rect(11.6, -0.5, 0.5, 0.5)]
		"pulpo": return [_oval(7.0, 7.0), _rect(-4.4, 9.6, 4.6, 0.3), _rect(4.4, 9.6, 4.6, 0.3)]
		"barquito": return [_rect(0, 0, 5.6, 12.6), _rect(4.6, 6.4, 0.5, 0.5), _rect(4.2, -12.6, 2.2, 2.2)]
		"castillito": return [_rect(0, -0.5, 23.2, 10), _rect(0, 4.5, 4.8, 2.2)]
		"cabeza_juarez": return [_rect(0, 0, 15.9, 6.0)]
		"locomotora": return [_rect(0, -0.3, 2.6, 16.4)]
		"teatro": return [_rect(-0.3, 0.7, 44.4, 36.8), _rect(-24.1, 11, 3.4, 10), PackedVector2Array(CivicModels.THEATER_TIP)]
		"estudiantes": return [_oval(2.8, 2.8), _rect(0, -5.2, 5.8, 0.9), _rect(-5.3, -1.2, 0.7, 5.0), _rect(5.3, -1.2, 0.7, 5.0)]
		"letras_norte": return [_rect(0, 0, 11.4, 1.9)]
		"alberca": return [_rect(0, 0, 64.8, 41.6)]
		"arbol_fundador": return [_oval(2.1, 2.1)]
		"cristo": return [_oval(4.2, 4.2)]
		"casa_cultura": return [_rect(0, -1.0, 16.2, 10.2), _rect(-2.1, 5.6, 0.5, 0.5), _rect(2.1, 5.6, 0.5, 0.5), _rect(-3.1, 7.6, 0.9, 0.9)]
		"las_torres": return [_oval(4.6, 4.6)]
	return []


static func _rect(x: float, z: float, width: float, depth: float) -> PackedVector2Array:
	var h := Vector2(width, depth) * 0.5
	return PackedVector2Array([Vector2(x - h.x, z + h.y), Vector2(x + h.x, z + h.y), Vector2(x + h.x, z - h.y), Vector2(x - h.x, z - h.y)])


static func _oval(width: float, depth: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(Vector2(cos(TAU * i / 20) * width, -sin(TAU * i / 20) * depth))
	return out


## A flat picture or sign on a wall that faces +Z, between two corners.
static func _sign(mesh: MeshBuilder, low: Vector2, high: Vector2, z: float, id: String, color := Color.WHITE) -> void:
	_picture(mesh, low, high, z, Toon.mark_uv(id), color)


static func _picture(mesh: MeshBuilder, low: Vector2, high: Vector2, z: float, uv: Rect2, color := Color.WHITE) -> void:
	mesh.quad(Vector3(low.x, low.y, z), Vector3(high.x, low.y, z), Vector3(high.x, high.y, z), Vector3(low.x, high.y, z), color, uv)


## A flat shape of one color on a wall that faces +Z.
static func _patch(mesh: MeshBuilder, points: PackedVector2Array, z: float, color: Color) -> void:
	var index := Geometry2D.triangulate_polygon(points)
	for i in range(0, index.size(), 3):
		var a := points[index[i]]
		var b := points[index[i + 1]]
		var c := points[index[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var swap := b
			b = c
			c = swap
		mesh.triangle(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), color)


## A flag on a pole that waves in the wind. "colors" are the stripes from the pole outward.
static func _flag(mesh: MeshBuilder, at: Vector3, height: float, colors: Array, size: float, pole := GRAY) -> void:
	mesh.cylinder(at, at + Vector3(0, height, 0), 0.02 * height, 8, pole, 0.01 * height, pole, true)
	mesh.ball(at + Vector3(0, height + 0.012 * height, 0), Vector3.ONE * 0.035 * height, Color("f0b83c"), 6, 4, false)
	var parts := 2 if colors.size() > 1 else 3
	var tall := size * (1.7 if colors.size() > 1 else 1.2)
	for i in colors.size() * parts:
		var place := func(k: int) -> Vector3:
			var t := k / float(parts)
			return at + Vector3(0.012 * height + t * size, height - tall * 0.56 - sin(t * 1.5) * size * 0.32, sin(t * 2.6) * size * 0.28)
		var color: Color = colors[i / parts]
		mesh.ribbon(place.call(i), place.call(i + 1), Vector3(0, tall, 0), color if i % 2 == 0 else color.darkened(0.12))


## A block whose walls lean: "front" and "sides" are how much smaller the top is.
static func _leaning(mesh: MeshBuilder, center: Vector3, size: Vector3, front: float, sides: float, color: Color, top_color := GRAY) -> void:
	var h := size * 0.5
	var low := PackedVector3Array([center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z),
			center + Vector3(h.x, -h.y, -h.z), center + Vector3(-h.x, -h.y, -h.z)])
	var high := PackedVector3Array([center + Vector3(-h.x + sides, h.y, h.z - front), center + Vector3(h.x - sides, h.y, h.z - front),
			center + Vector3(h.x - sides, h.y, -h.z), center + Vector3(-h.x + sides, h.y, -h.z)])
	mesh.prism(low, high, color, true, top_color)


## A long window with bars, slightly in front of a wall that faces +Z.
static func _band(mesh: MeshBuilder, center: Vector3, width: float, height: float, bars: int, frame: Color, glass := GLASS) -> void:
	mesh.box(center, Vector3(width + 0.4, height + 0.4, 0.3), frame)
	mesh.box(center + Vector3(0, 0, 0.08), Vector3(width, height, 0.3), glass)
	# A slanted stripe of light keeps the glass from looking like a hole.
	for i in bars:
		var x := center.x - width * 0.5 + (i + 0.5) * width / bars
		if i % 3 == 1:
			var w := width / bars * 0.3
			var low := center.y - height * 0.5
			mesh.quad(Vector3(x - w, low, center.z + 0.29), Vector3(x, low, center.z + 0.29), Vector3(x + w, low + height, center.z + 0.29), Vector3(x, low + height, center.z + 0.29), glass.lightened(0.3))
		if i > 0:
			mesh.box(Vector3(x - width / bars * 0.5, center.y, center.z + 0.16), Vector3(0.16, height, 0.34), frame)


static func _lamp(mesh: MeshBuilder, at: Vector3, height: float, color: Color) -> void:
	mesh.cylinder(at, at + Vector3(0, height, 0), 0.16, 6, color, 0.1, color, true)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(at + Vector3(0, height - 0.2, 0), at + Vector3(side * 0.9, height + 0.2, 0), 0.06, 4, color)
		mesh.lathe(at + Vector3(side * 0.9, height - 0.1, 0), [Vector2(0.0, 0.0), Vector2(0.38, 0.12), Vector2(0.42, 0.3), Vector2(0.0, 0.5)] as Array[Vector2], 7, Color("fff0b8"))


static func _hedge(mesh: MeshBuilder, center: Vector3, size: Vector3) -> void:
	mesh.box(center, size, Color("3f9a4f"), true, Color("8fc74e"))


## Town hall: white upper floors that lean over a dark ground floor, a wide canopy with the
## name in gold, maroon roof steps, a small bell tower and a huge flag on the plaza.
## Footprint on the map: 70 by 35 m.
static func _palace(mesh: MeshBuilder) -> void:
	var white := Color("fbf4ea")
	var steel := Color("3c4668")
	var brick := Color("c9785e")
	mesh.box(Vector3(0, 0.1, 12), Vector3(84, 0.2, 62), STONE)
	for i in 9:
		mesh.quad(Vector3(-36 + i * 9 - 0.15, 0.24, 43), Vector3(-36 + i * 9 + 0.15, 0.24, 43), Vector3(-36 + i * 9 + 0.15, 0.24, 21), Vector3(-36 + i * 9 - 0.15, 0.24, 21), Color("c9b2a6"))
	for side: float in [-1.0, 1.0]:
		# A dark ground floor behind white slanted braces, then a white floor that leans out.
		mesh.box(Vector3(side * 23.5, 1.7, -2), Vector3(22, 3.4, 30), LAVA)
		for i in 5:
			mesh.box(Vector3(side * (14.6 + i * 4.4), 1.5, 13.1), Vector3(3.2, 1.8, 0.2), GLASS)
			mesh.cylinder(Vector3(side * (12.8 + i * 5.3), 0.2, 14.0), Vector3(side * (12.8 + i * 5.3), 3.4, 15.4), 0.32, 4, white)
		_leaning(mesh, Vector3(side * 23.5, 5.6, -1), Vector3(24, 4.6, 33), -1.6, 0.4, white)
		var lean := Transform3D(Basis(Vector3.RIGHT, 0.335), Vector3(side * 23.5, 5.7, 16.35))
		mesh.transform = lean
		_band(mesh, Vector3.ZERO, 21.5, 1.9, 9, steel, Color("3a4a78"))
		mesh.box(Vector3(0, -2.1, 0.02), Vector3(23.6, 0.5, 0.3), MAROON)
		mesh.transform = Transform3D.IDENTITY
		# Broad steps up to the terrace at the outer ends.
		for i in 6:
			mesh.box(Vector3(side * (37.6 - i * 0.5), 0.3 + i * 0.55, 3), Vector3(5.6 - i * 0.9, 0.6, 24 - i * 0.3), GRAY.lerp(STONE, i / 6.0), i == 0)
		for x: float in [15.0, 21.5, 28.0]:
			_hedge(mesh, Vector3(side * x, 1.25, 17.6), Vector3(3.4, 2.3, 2.6))
	# Upper floors: raw concrete on the left, white and lower on the right.
	_leaning(mesh, Vector3(-23.5, 10.1, -4), Vector3(22, 4.6, 24), -0.8, 0.0, Color("b9b0ae"))
	for i in 3:
		_band(mesh, Vector3(-30.2 + i * 6.7, 10.6, 8.75), 4.6, 1.1, 3, white)
	mesh.box(Vector3(21.5, 9.2, -5), Vector3(20, 2.8, 20), white, true, GRAY)
	_band(mesh, Vector3(21.5, 9.2, 5.1), 17, 1.2, 7, MAROON)
	# The middle: glass doors at the back of a deep shade.
	mesh.box(Vector3(0, 3.7, -4), Vector3(26, 7.4, 28), Color("453652"))
	for i in 5:
		mesh.box(Vector3(-7.6 + i * 3.8, 3.2, 10.1), Vector3(3.3, 3.0, 0.3), Color("ffc98a") if i % 2 == 0 else Color("7a6ea8"))
	mesh.box(Vector3(0, 9.6, -5), Vector3(24, 4.4, 20), white, true, GRAY)
	_band(mesh, Vector3(0, 9.9, 5.1), 21, 2.0, 7, MAROON)
	# The canopy with the name on it, on maroon posts.
	mesh.box(Vector3(0, 6.75, 14.4), Vector3(28, 3.1, 9.4), white, true, GRAY)
	_sign(mesh, Vector2(-10.6, 5.75), Vector2(-0.1, 7.85), 19.22, "town_hall_1")
	_sign(mesh, Vector2(0.1, 5.75), Vector2(10.6, 7.85), 19.22, "town_hall_2")
	for side: float in [-1.0, 1.0]:
		_sign(mesh, Vector2(side * 12.3 - 1.15, 5.6), Vector2(side * 12.3 + 1.15, 8.0), 19.22, "shield")
	mesh.box(Vector3(0, 5.15, 19.0), Vector3(28.3, 0.3, 0.6), steel)
	_leaning(mesh, Vector3(0, 9.1, 14.4), Vector3(28.6, 1.6, 9.8), 1.8, 0.3, MAROON, STONE)
	for x: float in [-12.6, -6.4, 6.4, 12.6]:
		mesh.box(Vector3(x, 2.6, 18.2), Vector3(0.7, 5.2, 0.7), MAROON, true)
		mesh.box(Vector3(x, 0.45, 18.2), Vector3(1.1, 0.6, 1.1), STONE)
	# Brick stairs between white walls that slope down.
	for i in 7:
		mesh.box(Vector3(0, 0.3 + i * 0.14, 20.6 - i * 0.8), Vector3(12, 0.24 + i * 0.28, 0.85), brick.lightened(0.12 if i % 2 == 0 else 0.0))
	for side: float in [-1.0, 1.0]:
		mesh.prism(PackedVector3Array([Vector3(side * 6.3 - 0.25, 0.2, 21.2), Vector3(side * 6.3 + 0.25, 0.2, 21.2), Vector3(side * 6.3 + 0.25, 0.2, 14.6), Vector3(side * 6.3 - 0.25, 0.2, 14.6)]),
				PackedVector3Array([Vector3(side * 6.3 - 0.25, 0.9, 21.2), Vector3(side * 6.3 + 0.25, 0.9, 21.2), Vector3(side * 6.3 + 0.25, 2.9, 14.6), Vector3(side * 6.3 - 0.25, 2.9, 14.6)]), white, true)
	# Terrace: planters, and an open roof of dark beams.
	for i in 12:
		mesh.box(Vector3(-13.2 + i * 2.4, 12.35, 10.6), Vector3(0.22, 0.32, 9.6), steel)
	for z: float in [6.6, 14.6]:
		mesh.box(Vector3(0, 12.05, z), Vector3(28.4, 0.34, 0.34), steel)
	for i in 5:
		mesh.box(Vector3(-13.2 + i * 6.6, 11.0, 14.6), Vector3(0.28, 2.2, 0.28), steel)
		mesh.ball(Vector3(-11 + i * 5.5, 10.4, 15.4), Vector3(2.2, 1.0, 1.0), Color("4fa85a") if i % 2 == 0 else Color("8fc74e"), 7, 4, false)
	# Maroon roof steps with the bell tower on top.
	mesh.box(Vector3(0, 12.9, 4.4), Vector3(27, 2.0, 1.4), MAROON, true)
	mesh.box(Vector3(0, 14.5, 3.8), Vector3(15, 1.5, 1.4), MAROON, true)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 1.55, 16.6, 3.6), Vector3(0.8, 3.6, 1.8), MAROON, true)
		mesh.box(Vector3(side * 17.5, 12.0, 3.0), Vector3(8, 1.2, 1.2), MAROON, true)
	mesh.box(Vector3(0, 18.6, 3.6), Vector3(4.4, 0.7, 2.2), MAROON, true)
	mesh.lathe(Vector3(0, 15.9, 3.6), [Vector2(0.95, 0), Vector2(0.72, 0.35), Vector2(0.55, 1.2), Vector2(0.0, 1.6)] as Array[Vector2], 10, Color("ffc53d"))
	mesh.cylinder(Vector3(0, 17.4, 3.6), Vector3(0, 18.3, 3.6), 0.12, 4, DARK)
	mesh.lathe(Vector3(0, 18.95, 3.6), [Vector2(1.5, 0), Vector2(1.25, 1.4), Vector2(1.5, 1.4), Vector2(1.3, 2.8), Vector2(0.0, 3.3)] as Array[Vector2], 8, white)
	for x: float in [-10.0, 9.0, 19.0]:
		for i in 5:
			mesh.cylinder(Vector3(x, 11 + i * 3.4, -8), Vector3(x, 14.4 + i * 3.4, -8), 0.2 - i * 0.03, 4, RED if i % 2 == 0 else CREAM)
		for i in 3:
			mesh.box(Vector3(x, 19 + i * 3, -8), Vector3(1.3 - i * 0.3, 0.1, 0.1), CREAM)
	# The flag on a dark mast, with a railing around its foot.
	var foot := Vector3(18, 0.2, 30)
	mesh.lathe(foot, [Vector2(2.8, 0), Vector2(2.8, 0.45), Vector2(1.4, 0.45), Vector2(1.1, 2.6), Vector2(0.7, 3.4)] as Array[Vector2], 10, Color("55618a"))
	for i in 12:
		var a := foot + Vector3(cos(TAU * i / 12) * 2.7, 0.9, sin(TAU * i / 12) * 2.7)
		var b := foot + Vector3(cos(TAU * (i + 1) / 12) * 2.7, 0.9, sin(TAU * (i + 1) / 12) * 2.7)
		mesh.box(a, Vector3(0.12, 1.1, 0.12), CREAM)
		mesh.ribbon(a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0), Vector3(0, 0.12, 0), CREAM)
	_flag(mesh, foot, 30.0, [Color("1f9a5f"), CREAM, RED], 3.6, steel)
	for x: float in [-34.0, -21.0, 34.0]:
		_lamp(mesh, Vector3(x, 0.2, 27), 7.0, steel)


## Cream walls that rise in steps, two square bell towers with wide hats and clocks,
## a round window in a stepped stone frame and a long timber porch.
static func _cathedral(mesh: MeshBuilder) -> void:
	var wall := Color("ffeecb")
	var stone := Color("cbb6a4")
	var pink := Color("d9a890")
	var tile := Color("e0764c")
	var wood := Color("8a5a33")
	mesh.box(Vector3(0, 0.1, -1), Vector3(54, 0.2, 56), STONE)
	mesh.box(Vector3(0, 6.2, -6), Vector3(32, 12.4, 42), wall, true, GRAY)
	# Side walls: pillars with lattice windows between them.
	for side: float in [-1.0, 1.0]:
		for i in 6:
			_leaning(mesh, Vector3(side * 16.6, 4.6, 4 - i * 6.2), Vector3(1.6, 9.2, 1.4), 0.1, 0.3, stone)
		mesh.transform = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO)
		for i in 5:
			_sign(mesh, Vector2(side * (-0.9 + i * 6.2) - 1.4, 5.6), Vector2(side * (-0.9 + i * 6.2) + 1.4, 8.4), 16.1, "lattice")
		mesh.transform = Transform3D.IDENTITY
	# The front rises in steps with a stone edge.
	for step: Array in [[25.0, 12.4, 0.9], [16.0, 13.3, 1.7]]:
		mesh.box(Vector3(0, step[1] + step[2] * 0.5, 14.3), Vector3(step[0], step[2], 1.6), wall)
		mesh.box(Vector3(0, step[1] + step[2] + 0.12, 14.3), Vector3(step[0] + 0.5, 0.28, 2.1), pink, true)
	for side: float in [-1.0, 1.0]:
		var x := side * 17.5
		_leaning(mesh, Vector3(x, 8.9, 12), Vector3(10, 17.8, 10), 0.6, 0.6, wall)
		# A wide thin hat: beam ends, then four slopes of tile.
		var top := Vector3(x, 17.8, 11.7)
		mesh.box(top + Vector3(0, 0.12, 0), Vector3(11.6, 0.24, 11.6), wood)
		mesh.box(top + Vector3(0, 0.42, 0), Vector3(13.0, 0.4, 13.0), pink, true)
		for face in 4:
			mesh.transform = Transform3D(Basis(Vector3.UP, face * PI / 2), top)
			mesh.quad(Vector3(-6.7, 0.6, 6.7), Vector3(6.7, 0.6, 6.7), Vector3(0.6, 3.0, 0.6), Vector3(-0.6, 3.0, 0.6), tile, Toon.mark_uv("tiles"))
			for i in 7:
				mesh.box(Vector3(-5.4 + i * 1.8, 0.02, 5.9), Vector3(0.35, 0.35, 1.0), wood)
			# A clock and a window on each side of the tower.
			if face != 2:
				_sign(mesh, Vector2(-1.5, -4.1), Vector2(1.5, -1.1), 4.98, "clock")
			mesh.transform = Transform3D.IDENTITY
		mesh.lathe(top + Vector3(0, 2.9, 0), [Vector2(0.9, 0), Vector2(0.5, 0.5), Vector2(0.0, 0.9)] as Array[Vector2], 6, pink)
		_sign(mesh, Vector2(x - 1.5, 7.9), Vector2(x + 1.5, 10.9), 17.05, "lattice")
	# The stepped stone frame of the round window.
	for size: Array in [[7.6, 3.6], [6.6, 5.2], [5.2, 6.6], [3.6, 7.4]]:
		mesh.box(Vector3(0, 10.2, 15.1), Vector3(size[0], size[1], 0.4), stone)
	_sign(mesh, Vector2(-2.6, 7.6), Vector2(2.6, 12.8), 15.4, "rose")
	mesh.box(Vector3(0, 17.0, 14.3), Vector3(0.3, 3.6, 0.3), DARK, true)
	mesh.box(Vector3(0, 17.7, 14.3), Vector3(1.8, 0.3, 0.3), DARK, true)
	# Porch: a deep shade with lit doors, and a roof of timber and tile on round columns.
	mesh.box(Vector3(0, 2.9, 15.05), Vector3(17, 5.4, 0.3), DARK)
	for i in 4:
		mesh.box(Vector3(-5.1 + i * 3.4, 2.2, 15.25), Vector3(2.9, 3.8, 0.2), Color("ffb866") if i in [1, 2] else Color("6a4a4a"))
		mesh.box(Vector3(-5.1 + i * 3.4, 2.2, 15.38), Vector3(0.16, 3.8, 0.1), wood)
	mesh.prism(PackedVector3Array([Vector3(-24.5, 5.7, 22.6), Vector3(24.5, 5.7, 22.6), Vector3(24.5, 6.6, 17), Vector3(-24.5, 6.6, 17)]),
			PackedVector3Array([Vector3(-24.5, 6.0, 22.6), Vector3(24.5, 6.0, 22.6), Vector3(24.5, 7.3, 17), Vector3(-24.5, 7.3, 17)]), wood, true, tile)
	for i in 7:
		var x := -24.5 + i * 7.0
		mesh.quad(Vector3(x, 6.05, 22.62), Vector3(x + 7, 6.05, 22.62), Vector3(x + 7, 7.35, 17), Vector3(x, 7.35, 17), tile, Toon.mark_uv("tiles"))
	for i in 17:
		mesh.box(Vector3(-24 + i * 3, 5.72, 20.2), Vector3(0.34, 0.4, 5.6), wood)
	mesh.box(Vector3(0, 5.35, 21), Vector3(48.4, 0.55, 0.7), wood.darkened(0.15), true)
	for x: float in [-22.5, -15.5, -11.0, 11.0, 15.5, 22.5]:
		_leaning(mesh, Vector3(x, 1.0, 21), Vector3(2.4, 2.0, 2.4), 0.3, 0.3, stone, stone)
		mesh.cylinder(Vector3(x, 1.9, 20.9), Vector3(x, 4.7, 20.9), 0.78, 10, stone, 0.62, stone, true)
		mesh.box(Vector3(x, 4.9, 20.9), Vector3(2.4, 0.5, 1.4), stone, true)
	# Two banners hang in the porch.
	for side: float in [-1.0, 1.0]:
		var color := Color("2f7fd0") if side < 0 else Color("b8234f")
		mesh.box(Vector3(side * 13.2, 3.4, 20.6), Vector3(1.9, 3.2, 0.1), color, true)
		mesh.box(Vector3(side * 13.2, 3.9, 20.68), Vector3(1.2, 1.2, 0.06), Color("ffe08a"))
		mesh.box(Vector3(side * 13.2, 2.6, 20.68), Vector3(1.4, 0.22, 0.06), CREAM)
		_lamp(mesh, Vector3(side * 9.0, 0.2, 25.6), 7.4, Color("5a3a35"))
	for i in 5:
		mesh.ball(Vector3(-6 + i * 2.7, 0.42, 24.6 + (i % 2) * 1.3), Vector3(0.24, 0.26, 0.42), Color("8a86a8"), 6, 4, false)


## A low oval bowl with two tiers of blue, red and worn gray seats, a white walkway between
## them, a brown roof over the front side and a blue tower with the letters of NEZA.
## Footprint on the map: 195 by 158 m.
static func _stadium(mesh: MeshBuilder) -> void:
	var oval := Vector2(97.5, 79.0)
	var sides := 32
	var blue := Color("2f52b8")
	var concrete := Color("e2d6c8")
	var at := func(i: float, radius: float, y: float) -> Vector3:
		return Vector3(cos(TAU * i / sides) * oval.x * radius, y, -sin(TAU * i / sides) * oval.y * radius)
	# Outside wall, rim, and the leaning columns that hold it.
	mesh.lathe(Vector3.ZERO, [Vector2(0.88, 0.0), Vector2(0.9, 5.0), Vector2(1.0, 9.6), Vector2(1.0, 11.4)] as Array[Vector2], sides, concrete, true, oval)
	mesh.lathe(Vector3.ZERO, [Vector2(1.004, 10.2), Vector2(1.004, 11.6), Vector2(0.965, 11.6)] as Array[Vector2], sides, RED, false, oval)
	for i in sides:
		mesh.cylinder(at.call(i, 0.92, 0.8), at.call(i, 0.99, 9.8), 1.0, 4, CREAM, 0.7)
		# Painted panels between the columns, with a dark tunnel at every fourth one.
		var color: Color = [blue, CREAM, RED, CREAM][i % 4]
		if i % 4 == 2:
			mesh.quad(at.call(i + 0.2, 0.884, 0.1), at.call(i + 0.8, 0.884, 0.1), at.call(i + 0.8, 0.899, 3.7), at.call(i + 0.2, 0.899, 3.7), DARK)
		else:
			mesh.quad(at.call(i + 0.14, 0.892, 1.2), at.call(i + 0.86, 0.892, 1.2), at.call(i + 0.86, 0.908, 4.4), at.call(i + 0.14, 0.908, 4.4), color)
		# The red battlement along the rim.
		for k: float in [0.25, 0.75]:
			if i < 20 or i > 27:
				var spot: Vector3 = at.call(i + k, 0.985, 12.0)
				mesh.box(spot, Vector3(2.4, 1.0, 2.4), RED, false, Color("ff6a5a"))
	# Tiers of seats in three steps: [outer radius, height, inner radius, height].
	for tier: Array in [[0.965, 11.4, 0.83, 6.4, 0], [0.80, 5.0, 0.68, 1.4, 1]]:
		for i in sides:
			var block: int = (i + int(tier[4]) * 2) / 2
			var color: Color = blue if block % 2 == 0 else RED
			if i > 3 and i < 14:  # The far side lost its paint to the sun.
				color = [Color("a9a4b4"), Color("938ea2"), Color("b8ae9e")][block % 3]
			for row in 3:
				var a := row / 3.0
				var b := (row + 1) / 3.0
				var r0 := lerpf(tier[2], tier[0], a)
				var r1 := lerpf(tier[2], tier[0], b)
				var y0 := lerpf(tier[3], tier[1], a)
				var y1 := lerpf(tier[3], tier[1], b)
				mesh.quad(at.call(i + 1, r0, y0), at.call(i, r0, y0), at.call(i, r1, y1), at.call(i + 1, r1, y1), color.lightened(row * 0.1))
			if i % 2 == 0:
				mesh.quad(at.call(i + 0.09, tier[2], tier[3] + 0.18), at.call(i - 0.09, tier[2], tier[3] + 0.18),
						at.call(i - 0.09, tier[0], tier[1] + 0.18), at.call(i + 0.09, tier[0], tier[1] + 0.18), Color("ffe08a"))
	for band: Array in [[0.80, 5.0, 0.83, 6.4], [0.665, 0.2, 0.68, 1.4]]:
		for i in sides:
			mesh.quad(at.call(i + 1, band[0], band[1]), at.call(i, band[0], band[1]),
					at.call(i, band[2], band[3]), at.call(i + 1, band[2], band[3]), CREAM)
	# Pitch with mowed bands and white lines.
	for i in sides / 2:
		var stripe := StreetKit.GRASS if i % 2 == 0 else Color("7cb844")
		mesh.quad(at.call(i + 1, 0.67, 0.2), at.call(sides - i - 1, 0.67, 0.2), at.call(sides - i, 0.67, 0.2), at.call(i, 0.67, 0.2), stripe)
	var lines := [[0.0, 0.0, 0.4, 68.0], [-52.5, 0.0, 0.4, 68.0], [52.5, 0.0, 0.4, 68.0], [0.0, 34.0, 105.0, 0.4], [0.0, -34.0, 105.0, 0.4]]
	for side: float in [-1.0, 1.0]:
		lines.append_array([[side * 36.0, 0.0, 0.4, 40.0], [side * 44.2, 20.0, 16.5, 0.4], [side * 44.2, -20.0, 16.5, 0.4]])
	for line: Array in lines:
		mesh.box(Vector3(line[0], 0.24, line[1]), Vector3(line[2], 0.12, line[3]), CREAM)
	for i in 20:
		var a := Vector3(cos(TAU * i / 20) * 9.0, 0.3, sin(TAU * i / 20) * 9.0)
		var b := Vector3(cos(TAU * (i + 1) / 20) * 9.0, 0.3, sin(TAU * (i + 1) / 20) * 9.0)
		mesh.quad(a * Vector3(1.05, 1, 1.05), a, b, b * Vector3(1.05, 1, 1.05), CREAM)
	# The roof over the stands on the front side: brown sheets between white beams.
	var rust := Color("9a5248")
	for i in range(20, 28):
		for half in 2:
			var u := i + half * 0.5
			var a: Vector3 = at.call(u, 1.03, 14.2)
			var b: Vector3 = at.call(u + 0.5, 1.03, 14.2)
			var c: Vector3 = at.call(u + 0.5, 0.71, 18.0)
			var d: Vector3 = at.call(u, 0.71, 18.0)
			var lift := Vector3(0, 0.3, 0)
			mesh.quad(a + lift, b + lift, c + lift, d + lift, rust if half == 0 else rust.lightened(0.12))
			mesh.quad(b, a, d, c, rust.darkened(0.45))
			mesh.quad(a, b, b + lift, a + lift, CREAM)
			mesh.quad(c, d, d + lift, c + lift, CREAM)
			mesh.cylinder(at.call(u, 0.695, 18.9), at.call(u, 1.05, 14.9), 0.55, 4, CREAM)
		mesh.cylinder(at.call(i, 1.0, 9.0), at.call(i, 1.01, 14.6), 0.7, 5, CREAM)
	# Scoreboard on the far side.
	for x: float in [-7.0, 7.0]:
		mesh.box(Vector3(x, 13.5, -77.5), Vector3(0.8, 7.0, 0.8), GRAY)
	mesh.box(Vector3(0, 18.4, -77), Vector3(20, 7.0, 1.2), DARK, true)
	mesh.box(Vector3(0, 20.8, -76.3), Vector3(18, 1.4, 0.2), RED)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 5.0, 17.6, -76.3), Vector3(3.0, 3.6, 0.2), Color("ffc53d"))
		mesh.box(Vector3(side * 5.0, 17.6, -76.2), Vector3(1.4, 2.0, 0.2), DARK)
	# The tower: a blue slab and a red fin, with the four letters down its face.
	mesh.box(Vector3(0, 13.0, 86), Vector3(6.4, 26, 3.6), blue, true)
	_leaning(mesh, Vector3(4.6, 11.0, 85.6), Vector3(2.6, 22, 2.6), 0.4, 0.3, RED, RED)
	_leaning(mesh, Vector3(-4.2, 8.0, 85.6), Vector3(1.8, 16, 2.4), 0.4, 0.3, CREAM, CREAM)
	for i in 4:
		MonumentModels.letter(mesh, i, Vector2(-1.8, 19.4 - i * 5.8), 1.6, 87.95, 0.6, [Color("ffd23f"), CREAM, CREAM, Color("ffd23f")][i], DARK)
	# The name over the main entrance, on gate posts, with ticket windows and flags.
	mesh.box(Vector3(24, 6.6, 86), Vector3(24, 6.4, 1.0), blue, true)
	_picture(mesh, Vector2(12.8, 3.9), Vector2(35.2, 9.4), 86.6, Toon.wall_uv(Toon.WALL_STADIUM))
	for x: float in [13.0, 24.0, 35.0]:
		mesh.box(Vector3(x, 1.7, 86), Vector3(1.0, 3.4, 1.2), CREAM, true)
	for i in 10:
		if i != 4 and i != 5:
			mesh.box(Vector3(14.6 + i * 2.05, 1.3, 86), Vector3(0.14, 2.6, 0.14), CREAM)
	for i in 5:
		_flag(mesh, Vector3(-11 - i * 4.0, 0, 86), 12.0, [[blue, RED, Color("ffd23f")][i % 3]], 1.1)
	# Goals with their nets, and the two benches.
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.66, 3.66]:
			mesh.box(Vector3(side * 52.5, 1.5, z), Vector3(0.24, 2.6, 0.24), Color.WHITE, true)
			mesh.ribbon(Vector3(side * 53.6, 0.9, z), Vector3(side * 52.5, 1.5, z), Vector3(0, 1.8, 0), Color("e9e2ee"))
		mesh.box(Vector3(side * 52.5, 2.7, 0), Vector3(0.24, 0.24, 7.6), Color.WHITE, true)
		mesh.box(Vector3(side * 54.2, 1.1, 0), Vector3(0.1, 1.9, 7.2), Color("e9e2ee"))
		mesh.box(Vector3(side * 12.0, 1.2, 40.5), Vector3(9.0, 1.6, 1.4), Color("4a5a86"))
		mesh.box(Vector3(side * 12.0, 2.1, 40.2), Vector3(9.6, 0.3, 2.4), RED if side > 0 else blue, true)


## The teal wall with its gates, and the tall steel sail beside it.
## The classrooms are not here: the map has their real footprints.
static func _university(mesh: MeshBuilder) -> void:
	var teal := Color("1f9a92")
	var deep := Color("17786f")
	mesh.box(Vector3(6, 0.05, -1), Vector3(84, 0.1, 16), StreetKit.GRASS)
	mesh.box(Vector3(6, 0.08, 9), Vector3(84, 0.16, 5), STONE)
	mesh.box(Vector3(-8, 2.2, 6), Vector3(34, 4.4, 1.0), teal, true, deep)
	mesh.box(Vector3(-8, 0.35, 6.1), Vector3(34.2, 0.7, 1.1), deep)
	_picture(mesh, Vector2(-24, 0.9), Vector2(-11.2, 4.1), 6.62, Toon.wall_uv(Toon.WALL_UNIVERSITY))
	# Posters between the name and the gates.
	for i in 3:
		var x := -7.6 + i * 4.6
		mesh.box(Vector3(x, 2.4, 6.55), Vector3(3.4, 2.7, 0.14), CREAM, true)
		mesh.box(Vector3(x, 3.1, 6.64), Vector3(2.8, 0.7, 0.1), [RED, Color("8b5cf6"), Color("ff8a3d")][i])
		for k in 3:
			mesh.box(Vector3(x - 0.2 * k, 2.35 - k * 0.38, 6.64), Vector3(2.6 - k * 0.4, 0.14, 0.1), GLASS)
	# The gate house: three pillars and a beam with the name, over white crossed bars.
	mesh.box(Vector3(18, 6.1, 6), Vector3(19.6, 2.2, 1.8), teal, true, deep)
	mesh.box(Vector3(18, 7.35, 6), Vector3(20.4, 0.3, 2.3), CREAM, true)
	_picture(mesh, Vector2(14.0, 5.1), Vector2(22.0, 7.1), 6.98, Toon.wall_uv(Toon.WALL_UNIVERSITY))
	for x: float in [9.2, 18.0, 26.8]:
		mesh.box(Vector3(x, 2.5, 6), Vector3(1.8, 5.0, 1.8), teal, true)
		mesh.box(Vector3(x, 0.35, 6), Vector3(2.1, 0.7, 2.1), deep)
	for gate: float in [13.6, 22.4]:
		for i in 6:
			var x := gate - 3.1 + i * 1.24
			mesh.cylinder(Vector3(x - 0.45, 0.2, 6), Vector3(x + 0.45, 2.6, 6), 0.07, 4, CREAM)
			mesh.cylinder(Vector3(x + 0.45, 0.2, 6), Vector3(x - 0.45, 2.6, 6), 0.07, 4, CREAM)
			mesh.cylinder(Vector3(x - 0.45, 2.6, 6), Vector3(x + 0.45, 4.9, 6), 0.07, 4, CREAM)
			mesh.cylinder(Vector3(x + 0.45, 2.6, 6), Vector3(x - 0.45, 4.9, 6), 0.07, 4, CREAM)
		for y: float in [0.2, 2.6, 4.9]:
			mesh.box(Vector3(gate, y, 6), Vector3(7.0, 0.16, 0.2), CREAM)
	# Guard booth between the wall and the gates.
	mesh.box(Vector3(5.6, 1.5, 3.2), Vector3(2.6, 3.0, 2.6), CREAM, true)
	mesh.box(Vector3(5.6, 3.15, 3.2), Vector3(3.3, 0.3, 3.3), RED, true)
	mesh.box(Vector3(5.6, 1.8, 4.5), Vector3(1.9, 1.1, 0.1), GLASS)
	mesh.box(Vector3(35, 3.0, 6), Vector3(15, 6.0, 1.0), teal, true, deep)
	mesh.box(Vector3(35, 0.35, 6.1), Vector3(15.2, 0.7, 1.1), deep)
	_picture(mesh, Vector2(28.2, 1.4), Vector2(41.8, 4.8), 6.62, Toon.wall_uv(Toon.WALL_UNIVERSITY))
	for i in 3:
		_flag(mesh, Vector3(30 + i * 4, 0, 8.5), 11.0, [StreetKit.FLAGS[i]], 1.0)
	for i in 6:
		StreetKit.tree(mesh, Vector3(-18 + i * 11, 0, -3.5 - (i % 2) * 3), 1.0, 0.9, 1.7)
	# The sail: a curved mast, a straight mast with a red top, and webs cut between them.
	var steel := Color("2d8f86")
	var foot := Vector2(-34, 0)
	var left := func(t: float) -> Vector2: return foot + Vector2(-4.6 - sin(t * PI) * 1.4 + pow(t, 3.2) * 11.0, t * 27.0)
	var right := func(t: float) -> Vector2: return foot + Vector2(3.4 + sin(t * PI) * 1.7 + t * 3.0, t * 27.0)
	var beam := func(points: Array, width: float, depth: float, color: Color) -> void:
		var rings: Array[PackedVector3Array] = []
		for i in points.size():
			var along: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
			var side := along.orthogonal() * width * 0.5
			var p: Vector2 = points[i]
			rings.append(PackedVector3Array([Vector3(p.x + side.x, p.y + side.y, 8 + depth), Vector3(p.x - side.x, p.y - side.y, 8 + depth),
					Vector3(p.x - side.x, p.y - side.y, 8 - depth), Vector3(p.x + side.x, p.y + side.y, 8 - depth)]))
		mesh.loft(rings, color)
	var curve := func(side: Callable, from: float, to: float) -> Array:
		var out := []
		for i in 7:
			out.append(side.call(lerpf(from, to, i / 6.0)))
		return out
	beam.call(curve.call(left, 0.0, 1.0), 1.3, 0.8, steel)
	beam.call(curve.call(right, 0.0, 0.52), 1.3, 0.8, steel)
	beam.call(curve.call(right, 0.52, 0.99), 1.3, 0.8, RED)
	# Each web bends, so that the holes look like leaves.
	for web: Array in [[0.02, 0.2, 1], [0.2, 0.08, -1], [0.22, 0.42, 1], [0.44, 0.24, -1], [0.44, 0.64, 1], [0.66, 0.46, -1], [0.66, 0.84, 1], [0.84, 0.68, -1]]:
		var a: Vector2 = left.call(web[0])
		var b: Vector2 = right.call(web[1])
		var bend: Vector2 = (b - a).orthogonal() * 0.13 * web[2]
		beam.call([a, a.lerp(b, 0.25) + bend * 0.75, a.lerp(b, 0.5) + bend, a.lerp(b, 0.75) + bend * 0.75, b], 0.62, 0.45, steel.lightened(0.1))
	mesh.box(Vector3(-34.2, 0.5, 8), Vector3(12, 1.0, 3.4), GRAY, true)


## The entrance under a long concrete roof with lava stone walls, and the glass pyramid.
static func _park_gate(mesh: MeshBuilder) -> void:
	var green := Color("2d7a4f")
	mesh.box(Vector3(0, 0.05, 4), Vector3(50, 0.1, 18), STONE)
	mesh.prism(PackedVector3Array([Vector3(-22, 4.2, 3.2), Vector3(22, 4.2, 3.2), Vector3(22, 4.2, -4), Vector3(-22, 4.2, -4)]),
			PackedVector3Array([Vector3(-22.6, 6.0, 4.2), Vector3(22.6, 6.0, 4.2), Vector3(22.6, 5.6, -4.6), Vector3(-22.6, 5.6, -4.6)]), Color("f3ede4"), true, GRAY)
	# The words lean with the edge of the roof.
	var lean := Transform3D(Basis(Vector3.RIGHT, 0.507), Vector3(0, 5.1, 3.76))
	mesh.transform = lean
	_sign(mesh, Vector2(9.6, -0.95), Vector2(17.2, 0.95), 0.06, "welcome")
	mesh.transform = Transform3D.IDENTITY
	# Walls and pillars of lava stone.
	for x: float in [-9.0, -3.0, 3.0, 9.0]:
		mesh.box(Vector3(x, 2.1, 0), Vector3(1.8, 4.2, 2.4), LAVA, true)
		_sign(mesh, Vector2(x - 0.9, 0.1), Vector2(x + 0.9, 4.2), 1.27, "lava")
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 15.5, 2.1, -0.5), Vector3(11.2, 4.2, 1.0), LAVA)
		for i in 2:
			_sign(mesh, Vector2(side * 15.5 - 5.6 + i * 5.6, 0.1), Vector2(side * 15.5 + i * 5.6, 4.2), 0.07, "lava")
		mesh.box(Vector3(side * 15.5, 0.55, 1.5), Vector3(9.0, 1.0, 1.6), Color("d8a79c"), true)
		for i in 5:
			mesh.ball(Vector3(side * 15.5 - 3.6 + i * 1.8, 1.3, 1.5), Vector3(1.5, 1.0, 1.2), [Color("4fa85a"), Color("f0508c"), Color("8fc74e"), Color("ffc53d"), Color("4fa85a")][i], 6, 4, false)
	for i in 24:
		if absf(i - 11.5) > 2.0:
			mesh.box(Vector3(-8.0 + i * 0.7, 1.9, 0), Vector3(0.11, 3.8, 0.11), green)
	for part: Array in [[-5.6, 5.0], [5.6, 5.0]]:
		for y: float in [0.5, 3.4]:
			mesh.box(Vector3(part[0], y, 0), Vector3(part[1], 0.16, 0.16), green)
	# The painted wall of an elder, and the banner over the gate.
	mesh.box(Vector3(-28.4, 2.6, -0.3), Vector3(12, 5.2, 0.6), CREAM, true)
	_sign(mesh, Vector2(-34.0, 0.3), Vector2(-22.8, 5.0), 0.08, "elder")
	mesh.box(Vector3(-28.4, 5.3, -0.3), Vector3(12.4, 0.3, 1.0), LAVA)
	mesh.box(Vector3(-4, 7.3, 3.4), Vector3(13, 3.3, 0.24), Color("ffd23f"), true)
	_sign(mesh, Vector2(-10.4, 5.7), Vector2(2.4, 8.9), 3.58, "park")
	for x: float in [-9.5, 1.5]:
		mesh.cylinder(Vector3(x, 5.8, 1.6), Vector3(x, 8.6, 3.2), 0.08, 4, DARK)
	# An information board with a round top.
	mesh.cutout(PackedVector2Array([Vector2(-13.1, 0.1), Vector2(-10.7, 0.1), Vector2(-10.7, 2.7), Vector2(-11.1, 3.25), Vector2(-11.9, 3.5), Vector2(-12.7, 3.25), Vector2(-13.1, 2.7)]), 3.6, 0.2, Color("ffd97a"), green)
	mesh.box(Vector3(-11.9, 1.7, 3.72), Vector3(1.9, 1.9, 0.06), Color("4f9a6a"))
	for i in 3:
		mesh.box(Vector3(-11.9, 2.2 - i * 0.45, 3.76), Vector3(1.5 - i * 0.2, 0.14, 0.06), CREAM)
	# A stall under a pink tent, and a bunch of balloons.
	var stall := Vector3(14.5, 0.1, 7.6)
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.4, 1.4]:
			mesh.cylinder(stall + Vector3(x, 0, z), stall + Vector3(x, 2.5, z), 0.06, 4, CREAM)
		mesh.box(stall + Vector3(x * 0.5, 1.4, -1.35), Vector3(1.4, 1.9, 0.08), StreetKit.FLAGS[2 if x < 0 else 3])
	mesh.loft([PackedVector3Array([stall + Vector3(-1.9, 2.2, 1.7), stall + Vector3(1.9, 2.2, 1.7), stall + Vector3(1.9, 2.2, -1.7), stall + Vector3(-1.9, 2.2, -1.7)]),
			PackedVector3Array([stall + Vector3(-1.85, 2.6, 1.65), stall + Vector3(1.85, 2.6, 1.65), stall + Vector3(1.85, 2.6, -1.65), stall + Vector3(-1.85, 2.6, -1.65)]),
			PackedVector3Array([stall + Vector3(-0.1, 3.6, 0.1), stall + Vector3(0.1, 3.6, 0.1), stall + Vector3(0.1, 3.6, -0.1), stall + Vector3(-0.1, 3.6, -0.1)])] as Array[PackedVector3Array], Color("ff9ac0"))
	mesh.box(stall + Vector3(0, 0.5, 0.6), Vector3(2.8, 1.0, 0.9), Color("8b5cf6"), true, CREAM)
	for i in 5:
		mesh.ball(stall + Vector3(-1.1 + i * 0.55, 1.16, 0.6), Vector3(0.34, 0.34, 0.34), StreetKit.FLAGS[i], 6, 4, false)
	for i in 11:
		var spot := Vector3(5.6 + sin(i * 2.4) * 0.75, 2.5 + (i % 4) * 0.42, 6 + cos(i * 2.4) * 0.6)
		mesh.ball(spot, Vector3(0.55, 0.66, 0.55), StreetKit.FLAGS[i % 5], 7, 5)
		if i % 3 == 0:
			mesh.cylinder(Vector3(5.6, 1.1, 6), spot, 0.02, 3, DARK)
	mesh.box(Vector3(5.6, 0.6, 6), Vector3(0.9, 0.9, 0.6), Color("ffd23f"), true)
	# The museum: a glass pyramid in a dark frame.
	var top := Vector3(18, 12, -22)
	var base: Array[Vector3] = [Vector3(8, 1, -12), Vector3(28, 1, -12), Vector3(28, 1, -32), Vector3(8, 1, -32)]
	mesh.box(Vector3(18, 0.5, -22), Vector3(22, 1.0, 22), STONE, true)
	for i in 4:
		var a := base[i]
		var b := base[(i + 1) % 4]
		# Panes in two blues, row by row.
		for row in 5:
			var l0 := a.lerp(top, row / 5.0)
			var r0 := b.lerp(top, row / 5.0)
			var l1 := a.lerp(top, (row + 1) / 5.0)
			var r1 := b.lerp(top, (row + 1) / 5.0)
			var count := 5 - row
			for k in count:
				mesh.triangle(l0.lerp(r0, k / float(count)), l0.lerp(r0, (k + 1) / float(count)), l1.lerp(r1, k / maxf(count - 1, 1)), GLASS.lightened(0.14 * ((k + row) % 3)))
				if k < count - 1:
					mesh.triangle(l0.lerp(r0, (k + 1) / float(count)), l1.lerp(r1, (k + 1) / float(count - 1)), l1.lerp(r1, k / float(count - 1)), Color("7fb0d8") if (k + row) % 2 == 0 else GLASS)
		mesh.cylinder(a, top, 0.3, 4, DARK, -1.0, DARK, true)
		for k in range(1, 5):
			var t := k / 5.0
			mesh.cylinder(a.lerp(top, t), b.lerp(top, t), 0.13, 4, DARK)
			mesh.cylinder(a.lerp(b, t), a.lerp(top, t), 0.13, 4, DARK)
			mesh.cylinder(a.lerp(b, t), b.lerp(top, 1.0 - t), 0.13, 4, DARK)
	mesh.box(Vector3(18, 2.2, -12.4), Vector3(4.0, 2.6, 2.4), CREAM, true)
	mesh.box(Vector3(18, 2.0, -11.18), Vector3(2.4, 2.0, 0.1), DARK)
	for i in 6:
		StreetKit.tree(mesh, Vector3(-24 + i * 6.5, 0, -9 - (i % 2) * 5), 1.0, i / 6.0, 1.8 + (i % 3) * 0.4)


## The entrance of the plaza: cream blocks with awnings, a glass hall under a white truss, a
## column that opens like a Y, an orange fin, and a corner block with orange tiles.
static func _garden_city(mesh: MeshBuilder) -> void:
	var cream := Color("fbe3bd")
	var pale := Color("fff4e2")
	var orange := Color("f0a052")
	mesh.box(Vector3(0, 0.05, 6), Vector3(90, 0.1, 40), Color("a898a8"))
	mesh.box(Vector3(0, 0.15, 2), Vector3(84, 0.3, 10), STONE)
	for i in 14:
		mesh.box(Vector3(-39 + i * 6, 0.18, 7.1), Vector3(6, 0.34, 0.4), Color("ffd23f") if i % 2 == 0 else CREAM)
	# Left: a low block with awnings and shop signs, and a taller one behind.
	mesh.box(Vector3(-24, 8.2, -11), Vector3(22, 16.4, 18), pale, true, GRAY)
	mesh.box(Vector3(-29, 6, -8), Vector3(26, 12, 22), cream, true, GRAY)
	mesh.box(Vector3(-29, 12.1, -8), Vector3(26.5, 0.5, 22.5), pale, true)
	for i in 2:
		var x := -35.0 + i * 12.0
		mesh.box(Vector3(x, 3.0, 3.1), Vector3(9.4, 5.2, 0.4), pale)
		_band(mesh, Vector3(x, 2.2, 3.35), 8.4, 3.6, 4, orange, Color("4f8f9a"))
		mesh.prism(PackedVector3Array([Vector3(x - 5, 5.0, 6.2), Vector3(x + 5, 5.0, 6.2), Vector3(x + 5, 5.6, 3.1), Vector3(x - 5, 5.6, 3.1)]),
				PackedVector3Array([Vector3(x - 5, 5.2, 6.2), Vector3(x + 5, 5.2, 6.2), Vector3(x + 5, 5.8, 3.1), Vector3(x - 5, 5.8, 3.1)]), CREAM, true)
		mesh.box(Vector3(x, 8.6, 3.1), Vector3(9.4, 2.7, 0.4), DARK, true)
		_picture(mesh, Vector2(x - 4.5, 7.45), Vector2(x + 4.5, 9.75), 3.4, Toon.sign_uv(Toon.SIGN_COUNT + [36, 38][i]))
	# The hall: teal glass over open doors.
	mesh.box(Vector3(0, 5.8, -10), Vector3(28, 11.6, 16), pale, true, GRAY)
	mesh.box(Vector3(0, 2.0, -1.9), Vector3(24, 3.8, 0.4), DARK)
	for i in 6:
		mesh.box(Vector3(-10 + i * 4, 1.9, -1.72), Vector3(3.3, 3.2, 0.2), Color("ffd9a0") if i in [2, 3] else GLASS)
	for i in 8:
		for j in 3:
			mesh.quad(Vector3(-12 + i * 3, 4.2 + j * 1.9, -1.7), Vector3(-9 + i * 3, 4.2 + j * 1.9, -1.7), Vector3(-9 + i * 3, 6.1 + j * 1.9, -1.7), Vector3(-12 + i * 3, 6.1 + j * 1.9, -1.7),
					Color("5fc0b0").lightened(0.13 * ((i * 2 + j) % 4)))
	for i in 9:
		mesh.box(Vector3(-12 + i * 3, 7.05, -1.65), Vector3(0.2, 5.7, 0.2), CREAM)
	for y: float in [4.2, 6.1, 8.0, 9.9]:
		mesh.box(Vector3(0, y, -1.65), Vector3(24.2, 0.2, 0.22), CREAM)
	# White truss: two rails and a zigzag between them.
	for z: float in [2.6, -1.0]:
		mesh.box(Vector3(0, 10.5, z), Vector3(27, 0.3, 0.3), CREAM, true)
	mesh.box(Vector3(0, 11.5, 1.0), Vector3(27, 0.3, 0.3), CREAM, true)
	for i in 12:
		mesh.cylinder(Vector3(-13 + i * 2.17, 10.5, 2.6), Vector3(-11.9 + i * 2.17, 11.5, 1.0), 0.09, 4, CREAM)
		mesh.cylinder(Vector3(-11.9 + i * 2.17, 11.5, 1.0), Vector3(-10.8 + i * 2.17, 10.5, 2.6), 0.09, 4, CREAM)
	# The orange fin and the orange portal.
	mesh.prism(PackedVector3Array([Vector3(-15.8, 0, 1.2), Vector3(-13.2, 0, 1.2), Vector3(-13.2, 0, -4), Vector3(-15.8, 0, -4)]),
			PackedVector3Array([Vector3(-15.8, 17.6, 1.2), Vector3(-13.2, 15.4, 1.2), Vector3(-13.2, 15.4, -4), Vector3(-15.8, 17.6, -4)]), orange, true)
	mesh.box(Vector3(17.5, 4.7, -4), Vector3(9, 9.4, 12), orange, true, GRAY)
	_band(mesh, Vector3(17.5, 2.2, 2.1), 6.6, 3.6, 3, CREAM)
	mesh.box(Vector3(17.5, 6.6, 2.1), Vector3(7.6, 2.1, 0.3), DARK, true)
	_picture(mesh, Vector2(13.9, 5.7), Vector2(21.1, 7.5), 2.35, Toon.sign_uv(Toon.SIGN_COUNT + 40))
	for x: float in [-6.0, 6.0]:
		mesh.cylinder(Vector3(x, 0.3, 3.5), Vector3(x, 6.0, 3.5), 0.4, 8, CREAM, 0.34, CREAM, true)
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(x, 5.8, 3.5), Vector3(x + side * 2.6, 10.5, 2.6), 0.26, 6, CREAM, 0.2, CREAM, true)
	# The corner block widens toward the top, with tiles scattered like loose pixels.
	mesh.transform = Transform3D(Basis(Vector3.UP, -0.3), Vector3(31, 0, -4))
	_leaning(mesh, Vector3(0, 2.0, 0), Vector3(17.5, 4.0, 14.4), -0.8, -0.8, pale)
	_leaning(mesh, Vector3(0, 9.6, 0), Vector3(19.2, 11.2, 16), -0.9, -0.5, cream)
	var tilt := Transform3D(Basis(Vector3.UP, -0.3), Vector3(31, 0, -4)) * Transform3D(Basis(Vector3.RIGHT, 0.0802), Vector3(0, 9.6, 8.45))
	mesh.transform = tilt
	var tiles := [Color("a8522a"), Color("e08a3d"), Color("8a4a33"), Color("f2c078"), Color.WHITE]
	for i in 11:
		for j in 7:
			# Dense and brown below, loose and light above.
			var dice := absi(hash(Vector2i(i, j))) % 100
			if dice > 104 - j * 13:
				continue
			var x := -8.8 + i * 1.6
			var y := -4.6 + j * 1.35
			mesh.quad(Vector3(x, y, 0.1), Vector3(x + 1.52, y, 0.1), Vector3(x + 1.52, y + 1.27, 0.1), Vector3(x, y + 1.27, 0.1), tiles[(dice / 3 + j) % (3 if j < 3 else 5)])
	mesh.transform = Transform3D.IDENTITY
	for i in 5:
		var x := -36.0 + i * 18.0
		mesh.cylinder(Vector3(x, 0.05, 13), Vector3(x, 0.75, 13), 1.3, 8, Color("d8a79c"), 1.5, StreetKit.GRASS, true)
		StreetKit.palm(mesh, Vector3(x, 0.6, 13), 0.8, i * 0.21)


## A big orange box covered with large slanted shapes in red, plum, lilac and white, and a
## red corner behind a canopy on plum posts. Footprint on the map: 58 by 49 m.
static func _cultural_center(mesh: MeshBuilder) -> void:
	var size := Vector3(57.8, 14.0, 49.4)
	var orange := Color("ffa043")
	var red := Color("e0312f")
	var plum := Color("7a2b52")
	mesh.box(Vector3(0, 7, 0), size, orange, true, GRAY)
	mesh.box(Vector3(0, 14.15, 0), Vector3(size.x + 0.6, 0.5, size.z + 0.6), plum, true, GRAY)
	mesh.box(Vector3(0, 0.45, 0), Vector3(size.x + 0.5, 0.9, size.z + 0.5), LAVA)
	for i in 3:
		mesh.prism(PackedVector3Array([Vector3(-20 + i * 14, 14.4, -2), Vector3(-10 + i * 14, 14.4, -2), Vector3(-10 + i * 14, 14.4, -14), Vector3(-20 + i * 14, 14.4, -14)]),
				PackedVector3Array([Vector3(-20 + i * 14, 14.9, -2), Vector3(-10 + i * 14, 14.9, -2), Vector3(-10 + i * 14, 17.0, -14), Vector3(-20 + i * 14, 17.0, -14)]), CREAM, true, GLASS)
	# Shapes as shares of the wall: x goes left to right and y goes up. Later ones lie on top.
	var shapes := [
		[red, [0.0, 0.0, 0.22, 0.0, 0.14, 0.55, 0.0, 0.72]], [plum, [0.0, 0.72, 0.14, 0.55, 0.3, 0.8, 0.24, 1.0, 0.0, 1.0]],
		[Color("c79be8"), [0.22, 0.0, 0.4, 0.0, 0.31, 0.5, 0.18, 0.28]], [CREAM, [0.31, 0.5, 0.4, 0.0, 0.53, 0.32, 0.44, 0.76]],
		[Color("b8234f"), [0.3, 0.8, 0.44, 0.76, 0.56, 1.0, 0.24, 1.0]], [red, [0.53, 0.32, 0.72, 0.18, 0.66, 0.7, 0.5, 0.66]],
		[plum, [0.6, 0.0, 0.8, 0.0, 0.72, 0.18, 0.56, 0.3]], [Color("ffd07a"), [0.66, 0.7, 0.78, 0.44, 0.88, 0.86, 0.74, 1.0, 0.6, 1.0]],
		[Color("c79be8"), [0.78, 0.44, 0.9, 0.2, 1.0, 0.5, 1.0, 0.7, 0.88, 0.86]], [CREAM, [0.8, 0.0, 1.0, 0.0, 1.0, 0.24, 0.9, 0.2]],
		[Color("b8234f"), [1.0, 0.7, 1.0, 1.0, 0.84, 1.0, 0.88, 0.86]],
	]
	for face in 4:
		var wide := size.x if face % 2 == 0 else size.z
		var front := (size.z if face % 2 == 0 else size.x) * 0.5
		mesh.transform = Transform3D(Basis(Vector3.UP, face * PI / 2), Vector3.ZERO)
		for shape: Array in shapes:
			var points := PackedVector2Array()
			for k in range(0, shape[1].size(), 2):
				var u: float = shape[1][k] if face % 2 == 0 else 1.0 - shape[1][k]
				points.append(Vector2((u - 0.5) * wide, 0.95 + shape[1][k + 1] * 12.9))
			_patch(mesh, points, front + 0.1, shape[0])
		# Windows: a long one, and slanted slits.
		_band(mesh, Vector3(-wide * 0.2, 6.6, front + 0.1), wide * 0.3, 1.9, 6, plum)
		for i in 5:
			var x := -wide * 0.42 + i * wide * 0.13
			_patch(mesh, PackedVector2Array([Vector2(x, 1.3), Vector2(x + 1.5, 1.3), Vector2(x + 2.4, 4.3), Vector2(x + 0.9, 4.3)]), front + 0.16, GLASS)
	mesh.transform = Transform3D.IDENTITY
	# The entrance: a red wall crossed by white lines, under a flat canopy on plum posts.
	mesh.box(Vector3(17, 7.4, 25.1), Vector3(20, 14.8, 1.0), red, true)
	for line: Array in [[8, 1, 15, 14], [12, 14, 20, 5], [18, 1, 26, 13], [9, 9, 26, 7.6]]:
		mesh.cylinder(Vector3(line[0], line[1], 25.7), Vector3(line[2], line[3], 25.7), 0.18, 4, CREAM)
	_band(mesh, Vector3(17, 2.3, 25.65), 8, 4.0, 4, CREAM, Color("ffc98a"))
	mesh.box(Vector3(17, 6.7, 28.4), Vector3(20, 0.5, 6.6), CREAM, true, GRAY)
	mesh.box(Vector3(17, 6.7, 31.75), Vector3(20.2, 0.7, 0.2), plum)
	for i in 4:
		mesh.box(Vector3(8.5 + i * 5.7, 3.2, 30.8), Vector3(0.8, 6.4, 0.8), plum, true)
	mesh.box(Vector3(17, 0.15, 29), Vector3(22, 0.3, 8), STONE)
