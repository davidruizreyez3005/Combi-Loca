class_name CivicModels
extends RefCounted
## The landmarks of version 0.10: buildings for sport and culture, and monuments.
## docs/VERIFY.md says which ones are shaped after photos and which are only a guess.
## The front faces +Z.

const WHITE := Color("fbf3ea")
const CONCRETE := Color("b9b4c0")
const GRAY := Color("cfc5c2")
const GLASS := Color("4a5a86")
const DARK := Color("2a1c33")
const GOLD := Color("f0b83c")
const GREEN := Color("4fa85a")
const PINK := Color("ec2f8c")
const FLOWERS := [Color("f0508c"), Color("ffc53d"), Color("8b5cf6"), Color("ff7a3d"), Color("fff3d6")]

## The ground plan of the theater on the map: x to the right, y to the front.
const THEATER_HALL := [Vector2(-22.4, 18.9), Vector2(21.8, 18.9), Vector2(21.5, -17.6), Vector2(-22.4, -17.5)]
const THEATER_TIP := [Vector2(14.0, 23.0), Vector2(34.3, 4.6), Vector2(21.6, 4.6), Vector2(14.0, 18.0)]


static func _prism(mesh: MeshBuilder, outline: Array, low: float, high: float, color: Color, top := GRAY, hull := true) -> void:
	var bottom := PackedVector3Array()
	var upper := PackedVector3Array()
	for p: Vector2 in outline:
		bottom.append(Vector3(p.x, low, p.y))
		upper.append(Vector3(p.x, high, p.y))
	mesh.prism(bottom, upper, color, hull, top)


## The university theater: a long hall, a higher stage behind it, and a glass lobby under a
## pointed roof. The ground plan is real, the walls are a guess in the style of the campus.
static func theater(mesh: MeshBuilder) -> void:
	_prism(mesh, THEATER_HALL, 0.0, 8.2, WHITE)
	_prism(mesh, [Vector2(-18, -4), Vector2(17, -4), Vector2(17, -16.4), Vector2(-18, -16.4)], 8.2, 13.6, CONCRETE)
	_prism(mesh, [Vector2(-25.8, 16.1), Vector2(-22.4, 16.1), Vector2(-22.4, 6.0), Vector2(-25.8, 6.0)], 0.0, 4.4, CONCRETE)
	# The lobby: glass below, a heavy concrete roof above that ends in the point.
	_prism(mesh, THEATER_TIP, 0.0, 4.3, GLASS, GRAY, false)
	_prism(mesh, [Vector2(13.4, 23.8), Vector2(35.6, 4.0), Vector2(21.4, 4.0), Vector2(13.4, 18.0)], 4.3, 6.1, CONCRETE)
	for i in 5:
		var at := Vector2(15.4, 21.9).lerp(Vector2(32.8, 6.1), i / 4.0)
		mesh.cylinder(Vector3(at.x, 0, at.y), Vector3(at.x, 4.3, at.y), 0.28, 8, WHITE)
	# Concrete ribs that run up the walls, like the columns of the classrooms next door.
	for i in 12:
		mesh.box(Vector3(-20.6 + i * 3.0, 4.3, 19.1), Vector3(0.7, 8.6, 0.7), CONCRETE, i % 3 == 0)
	for i in 10:
		for side: float in [-1.0, 1.0]:
			mesh.box(Vector3(side * 22.2, 4.3, 2.5 - i * 2.2), Vector3(0.7, 8.6, 0.6), CONCRETE)
	mesh.box(Vector3(-0.3, 8.5, 19.1), Vector3(44.6, 0.7, 1.0), CONCRETE, true)
	LandmarkModels._sign(mesh, Vector2(-16.5, 5.2), Vector2(4.5, 7.9), 19.52, "theater")
	for x: float in [-13.5, -4.5]:
		LandmarkModels._band(mesh, Vector3(x, 2.0, 19.0), 4.6, 3.2, 4, CONCRETE)
	mesh.box(Vector3(-6, 0.12, 21.6), Vector3(34, 0.24, 4.4), GRAY)
	for x: float in [-20.0, 8.6]:
		mesh.box(Vector3(x, 0.5, 21.4), Vector3(3.4, 1.0, 1.8), CONCRETE, true, StreetKit.GRASS)
		for i in 4:
			mesh.ball(Vector3(x - 1.2 + i * 0.8, 1.2, 21.4), Vector3(0.8, 0.8, 0.8), FLOWERS[i], 6, 4, false)


## Two students in bronze who hold up an atom together, on a round base with waves of the
## old lake. Behind them stand five columns. The real one is 4.80 m tall, by Mario Rendón Lozano.
static func students(mesh: MeshBuilder) -> void:
	var bronze := Color("8a5a3c")
	var light := Color("b07a4c")
	var shade := Color("54362c")
	var stone := Color("8f8796")
	mesh.lathe(Vector3.ZERO, [Vector2(3.6, 0), Vector2(3.6, 0.22), Vector2(2.8, 0.22)] as Array[Vector2], 20, GRAY)
	for i in 12:
		var turn := TAU * (i + 0.5) / 12
		mesh.ball(Vector3(cos(turn) * 3.15, 0.4, sin(turn) * 3.15), Vector3(0.8, 0.55, 0.8), GREEN if i % 2 == 0 else FLOWERS[2], 6, 4, false)
	mesh.lathe(Vector3.ZERO, [Vector2(2.6, 0.1), Vector2(2.6, 1.1), Vector2(0.0, 1.12)] as Array[Vector2], 18, stone)
	for i in 5:
		mesh.transform = Transform3D(Basis(Vector3.UP, TAU * i / 5), Vector3.ZERO)
		if i == 0:
			mesh.box(Vector3(0, 0.62, 2.56), Vector3(1.5, 0.66, 0.14), light, true)
			for k in 2:
				mesh.box(Vector3(0, 0.72 - k * 0.24, 2.65), Vector3(1.1 - k * 0.3, 0.08, 0.03), shade)
		else:
			for k in 3:
				mesh.box(Vector3(0, 0.36 + k * 0.24, 2.5), Vector3(1.5 - k * 0.1, 0.07, 0.24), Color("c9c1cc"))
		mesh.transform = Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / 5), Vector3.ZERO)
		mesh.box(Vector3(0, 0.62, 2.5), Vector3(0.62, 1.16, 0.62), stone, true)
	# The upper block is cut like a cluster of crystals.
	mesh.transform = Transform3D.IDENTITY
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in 10:
		var turn := -TAU * i / 10
		var reach := 1.75 if i % 2 == 0 else 1.42
		low.append(Vector3(cos(turn) * reach, 1.1, sin(turn) * reach))
		high.append(Vector3(cos(turn) * reach * 0.86, 1.78, sin(turn) * reach * 0.86))
	mesh.prism(low, high, Color("756d80"), true, stone)
	for side: float in [-1.0, 1.0]:
		mesh.transform = Transform3D(Basis(Vector3.UP, side * -0.35).scaled(Vector3.ONE * 1.35), Vector3(side * 0.42, 1.76, side * 0.12))
		var woman := side > 0.0
		for leg: float in [-1.0, 1.0]:
			MonumentModels._limb(mesh, [Vector3(leg * 0.13, 0.08, leg * 0.1), Vector3(leg * 0.14, 0.5, leg * 0.06), Vector3(leg * 0.1, 0.98, 0)] as Array[Vector3], [0.12, 0.13, 0.16] as Array[float], bronze, 7)
			MonumentModels._foot(mesh, Vector3(leg * 0.13, 0, leg * 0.1), shade)
		MonumentModels._body(mesh, [[0.88, 0.24, 0.17, 0], [1.1, 0.21, 0.15, 0], [1.4, 0.27, 0.17, 0], [1.6, 0.22, 0.14, 0], [1.68, 0.1, 0.1, 0]], light if woman else bronze, 10)
		var head := Vector3(0, 1.94, 0.02)
		mesh.ball(head, Vector3(0.28, 0.36, 0.32), light, 9, 6)
		mesh.ball(head + Vector3(0, 0.06, -0.05), Vector3(0.33, 0.33, 0.33), shade, 9, 6, false)
		if woman:
			MonumentModels._limb(mesh, [head + Vector3(0, 0.0, -0.14), head + Vector3(0, -0.24, -0.2), head + Vector3(0, -0.5, -0.17)] as Array[Vector3], [0.13, 0.12, 0.04] as Array[float], shade, 7)
		# One arm hangs down, the inner one reaches for the atom.
		MonumentModels._limb(mesh, [Vector3(side * 0.25, 1.52, 0), Vector3(side * 0.36, 1.2, 0.02), Vector3(side * 0.33, 0.9, 0.1)] as Array[Vector3], [0.09, 0.075, 0.055] as Array[float], light, 6)
		MonumentModels._limb(mesh, [Vector3(side * -0.22, 1.54, 0), Vector3(side * -0.27, 1.95, 0.04), Vector3(side * -0.24, 2.36, 0.02)] as Array[Vector3], [0.09, 0.075, 0.055] as Array[float], light, 6)
	mesh.transform = Transform3D.IDENTITY
	var atom := Vector3(0, 5.35, 0)
	mesh.ball(atom, Vector3.ONE * 0.5, GOLD, 9, 6)
	for i in 3:
		var tilt := Basis(Vector3.BACK, PI * i / 3) * Basis(Vector3.RIGHT, 0.35)
		for k in 14:
			var a := tilt * Vector3(cos(TAU * k / 14) * 0.95, sin(TAU * k / 14) * 0.34, 0)
			var b := tilt * Vector3(cos(TAU * (k + 1) / 14) * 0.95, sin(TAU * (k + 1) / 14) * 0.34, 0)
			mesh.cylinder(atom + a, atom + b, 0.045, 4, GOLD)
	for i in 5:
		mesh.cylinder(Vector3(-2.4 + i * 1.2, 0, -5.2), Vector3(-2.4 + i * 1.2, 3.2, -5.2), 0.42, 10, stone, -1.0, GRAY, true)
		mesh.cylinder(Vector3(-2.4 + i * 1.2, 2.5, -5.2), Vector3(-2.4 + i * 1.2, 2.66, -5.2), 0.44, 10, FLOWERS[i])
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 5.3, 0.3, -1.2), Vector3(0.7, 0.6, 5.0), CONCRETE, true)


## The letters in the park of Valle de Aragón. Their colors are a guess.
static func north_letters(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.3, 0), Vector3(11.4, 0.6, 1.9), CONCRETE, true)
	var starts := [-5.05, -2.45, -0.15, 2.4]
	var colors := [Color("ec2f8c"), Color("ff8a2b"), Color("19b5a5"), Color("7a3fc0")]
	for i in 4:
		MonumentModels.letter(mesh, i, Vector2(starts[i], 0.6), 0.9, 0.0, 0.7, colors[i], WHITE)
	for x: float in [-6.6, 6.6]:
		mesh.ball(Vector3(x, 0.5, 0), Vector3(1.4, 1.1, 1.4), GREEN, 7, 5)
		mesh.ball(Vector3(x, 1.0, 0.2), Vector3(0.7, 0.5, 0.7), FLOWERS[1], 6, 4, false)


## The Olympic pool: a gray concrete wall, a band of glass over it, and a white roof that
## moves like a wave. Footprint on the map: 65 by 41 m.
static func pool(mesh: MeshBuilder) -> void:
	var wall := Color("a9b4c6")
	var roof := Color("f4f6fb")
	mesh.box(Vector3(0, 3.7, 0), Vector3(64.6, 7.4, 41.4), wall, true, GRAY)
	mesh.box(Vector3(0, 3.85, 20.75), Vector3(64.6, 0.16, 0.14), GRAY)
	for i in 13:
		mesh.box(Vector3(-32.0 + i * 5.33, 3.7, 20.76), Vector3(0.34, 7.4, 0.2), GRAY)
	var wave := func(x: float) -> float: return 10.6 + sin(x * TAU / 43.0 - 0.6) * 1.9
	var steps := 24
	for i in steps:
		var a := -32.6 + i * 65.2 / steps
		var b := a + 65.2 / steps
		var ya: float = wave.call(a)
		var yb: float = wave.call(b)
		for side: float in [1.0, -1.0]:
			var z := side * 20.2
			var glass := GLASS if i % 3 != 1 else GLASS.lightened(0.18)
			var c := [Vector3(a, 7.4, z), Vector3(b, 7.4, z), Vector3(b, yb, z), Vector3(a, ya, z)]
			if side < 0.0:
				c = [c[1], c[0], c[3], c[2]]
			mesh.quad(c[0], c[1], c[2], c[3], glass)
			mesh.box(Vector3(a, (7.4 + ya) * 0.5, z), Vector3(0.18, ya - 7.4, 0.24), WHITE)
	# The roof is one long sheet, thick at its edge.
	var rings: Array[PackedVector3Array] = []
	for i in steps + 1:
		var x := -33.2 + i * 66.4 / steps
		var y: float = wave.call(x)
		rings.append(PackedVector3Array([Vector3(x, y - 0.2, 21.6), Vector3(x, y + 1.3, 21.6), Vector3(x, y + 1.9, 0), Vector3(x, y + 1.3, -21.6), Vector3(x, y - 0.2, -21.6)]))
	mesh.loft(rings, roof, false, true, [roof, Color("dfe6f2"), Color("cfd8e8"), roof, GRAY] as Array[Color])
	for side: float in [-1.0, 1.0]:
		var y: float = wave.call(side * 32.3)
		mesh.box(Vector3(side * 32.1, (7.4 + y) * 0.5, 0), Vector3(0.3, y - 7.4, 40.4), GLASS)
	LandmarkModels._sign(mesh, Vector2(-22.0, 4.3), Vector2(-4.0, 7.0), 20.9, "pool")
	# The door, small windows, and the red racks for bicycles.
	mesh.box(Vector3(9.4, 1.75, 20.8), Vector3(7.4, 3.5, 0.3), Color("5f8f96"), true)
	mesh.box(Vector3(9.4, 3.75, 20.86), Vector3(7.4, 0.6, 0.3), WHITE)
	mesh.box(Vector3(10.2, 1.3, 21.0), Vector3(2.8, 2.6, 0.1), WHITE)
	for x: float in [9.5, 10.9]:
		mesh.box(Vector3(x, 1.3, 21.08), Vector3(1.1, 2.3, 0.06), DARK.lightened(0.15))
	for x: float in [-29.3, -24.0, -18.6, -13.3, -8.0, -2.7, 17.3, 22.6, 28.0]:
		mesh.box(Vector3(x, 2.9, 20.8), Vector3(3.2, 0.7, 0.2), WHITE)
		mesh.box(Vector3(x, 2.9, 20.86), Vector3(2.9, 0.45, 0.2), DARK)
	for i in 6:
		var x := 1.0 + i * 0.7
		mesh.cylinder(Vector3(x, 0, 22.1), Vector3(x, 0.9, 22.1), 0.06, 5, Color("c8323a"))
		mesh.box(Vector3(x + 0.17, 0.95, 22.1), Vector3(0.45, 0.1, 0.12), Color("c8323a"))


## The founding tree: a wide old crown over a stone ring with a plaque. Only its place is
## known; its kind is a guess.
static func founder_tree(mesh: MeshBuilder) -> void:
	var bark := Color("7a5238")
	mesh.lathe(Vector3.ZERO, [Vector2(2.1, 0), Vector2(2.1, 0.55), Vector2(1.75, 0.55), Vector2(1.75, 0.4), Vector2(0.0, 0.42)] as Array[Vector2], 12, Color("c9b6a6"))
	mesh.lathe(Vector3.ZERO, [Vector2(1.7, 0.43), Vector2(0.0, 0.5)] as Array[Vector2], 12, StreetKit.GRASS, false)
	mesh.lathe(Vector3.ZERO, [Vector2(0.95, 0.4), Vector2(0.62, 1.1), Vector2(0.6, 1.5)] as Array[Vector2], 9, WHITE)
	MonumentModels._limb(mesh, [Vector3(0, 1.4, 0), Vector3(0.1, 2.8, 0.05), Vector3(0.0, 4.4, 0)] as Array[Vector3], [0.6, 0.5, 0.42] as Array[float], bark, 9)
	var limbs := [Vector3(2.6, 6.6, 0.8), Vector3(-2.5, 6.9, 0.4), Vector3(0.5, 7.2, -2.2), Vector3(-0.4, 6.7, 2.4)]
	for tip: Vector3 in limbs:
		MonumentModels._limb(mesh, [Vector3(0, 3.9, 0), Vector3(tip.x * 0.5, 5.3, tip.z * 0.5), tip] as Array[Vector3], [0.36, 0.26, 0.14] as Array[float], bark, 6)
	for clump: Array in [[Vector3(0, 8.6, 0), 5.6], [Vector3(2.7, 7.3, 0.9), 4.0], [Vector3(-2.7, 7.6, 0.5), 4.2], [Vector3(0.5, 7.7, -2.5), 3.9], [Vector3(-0.5, 7.2, 2.6), 3.7], [Vector3(1.2, 10.0, 0.4), 3.6]]:
		var size: float = clump[1]
		mesh.ball(clump[0], Vector3(size, size * 0.72, size), GREEN if size > 4.0 else Color("6cbf55"), 9, 6)
	mesh.transform = Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.72, 1.95))
	mesh.box(Vector3.ZERO, Vector3(1.1, 0.7, 0.1), GOLD, true)
	for i in 3:
		mesh.box(Vector3(0, 0.18 - i * 0.18, 0.06), Vector3([0.8, 0.9, 0.5][i], 0.06, 0.02), DARK)
	mesh.transform = Transform3D.IDENTITY


## The Christ on the roundabout of the cemetery: white stone, open arms, flowers at his feet.
## Only its place is known; the figure is a guess.
static func christ(mesh: MeshBuilder) -> void:
	var stone := Color("fff8ee")
	var shade := Color("d6c8cc")
	for i in 3:
		mesh.lathe(Vector3.ZERO, [Vector2(4.2 - i * 0.8, i * 0.3), Vector2(4.2 - i * 0.8, i * 0.3 + 0.3), Vector2(0.0, i * 0.3 + 0.3)] as Array[Vector2], 16, Color("e3cdbd") if i % 2 == 0 else GRAY)
	mesh.loft([MonumentModels._square(0, 0.9, 1.1), MonumentModels._square(0, 3.2, 0.85)] as Array[PackedVector3Array], WHITE)
	mesh.box(Vector3(0, 3.3, 0), Vector3(2.1, 0.24, 2.1), GRAY, true)
	mesh.box(Vector3(0, 2.0, 1.02), Vector3(1.0, 0.7, 0.08), Color("8f8796"))
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(0, 3.42, 0))
	MonumentModels._body(mesh, [[0.0, 0.42, 0.34, 0], [0.7, 0.33, 0.27, 0], [1.25, 0.28, 0.21, 0], [1.75, 0.38, 0.24, 0], [2.0, 0.3, 0.18, 0], [2.1, 0.12, 0.12, 0]], stone, 14, 0.05)
	for side: float in [-1.0, 1.0]:
		MonumentModels._limb(mesh, [Vector3(side * 0.28, 1.93, 0), Vector3(side * 0.75, 1.78, 0.08), Vector3(side * 1.2, 1.86, 0.2)] as Array[Vector3], [0.15, 0.17, 0.2] as Array[float], stone, 8)
		mesh.ball(Vector3(side * 1.32, 1.88, 0.23), Vector3(0.24, 0.12, 0.2), shade, 6, 4, false)
	mesh.loft([PackedVector3Array([Vector3(-0.4, 1.95, 0.16), Vector3(-0.24, 1.98, 0.24), Vector3(-0.2, 1.9, 0.1)]),
			PackedVector3Array([Vector3(0.12, 1.2, 0.26), Vector3(0.32, 1.26, 0.22), Vector3(0.28, 1.2, 0.08)]),
			PackedVector3Array([Vector3(0.16, 0.4, 0.33), Vector3(0.36, 0.5, 0.26), Vector3(0.34, 0.4, 0.1)])] as Array[PackedVector3Array], shade)
	mesh.ball(Vector3(0, 2.36, 0.03), Vector3(0.34, 0.46, 0.38), stone, 9, 6)
	mesh.ball(Vector3(0, 2.4, -0.06), Vector3(0.42, 0.5, 0.36), shade, 9, 6, false)
	mesh.ball(Vector3(0, 2.2, 0.14), Vector3(0.22, 0.24, 0.16), shade, 7, 5, false)
	mesh.transform = Transform3D.IDENTITY
	for i in 10:
		var turn := TAU * (i + 0.5) / 10
		mesh.ball(Vector3(cos(turn) * 2.25, 1.05, sin(turn) * 2.25), Vector3(0.55, 0.45, 0.55), Color("ff9a2b") if i % 2 == 0 else Color("fff3d6"), 6, 4, false)


## Casa de Cultura Metropolitana "Maestro Roberto Ruiz": bright pink, with a tall fin over a
## tiled porch, blue frames, and a stone bust between the cypresses.
static func culture_house(mesh: MeshBuilder) -> void:
	var deep := PINK.darkened(0.18)
	var blue := Color("2f86d0")
	var tile := Color("e8703a")
	mesh.box(Vector3(0, 1.9, -1.0), Vector3(16, 3.8, 10), PINK, true, GRAY)
	mesh.box(Vector3(0, 5.2, -3.0), Vector3(12.4, 2.8, 6), PINK, true, GRAY)
	for i in 5:
		var x := -5.0 + i * 2.5
		mesh.box(Vector3(x, 5.3, 0.04), Vector3(1.7, 1.5, 0.14), blue)
		mesh.box(Vector3(x, 5.3, 0.1), Vector3(1.4, 1.2, 0.14), GLASS)
	# A railing around the terrace on the lower roof.
	for y: float in [4.25, 4.7]:
		mesh.box(Vector3(0, y, 3.8), Vector3(16, 0.09, 0.09), CONCRETE)
	for i in 9:
		mesh.box(Vector3(-7.9 + i * 1.975, 4.25, 3.8), Vector3(0.12, 0.95, 0.12), CONCRETE)
	# Two fins of different height, the taller one with a carved jug.
	mesh.box(Vector3(-1.9, 3.9, 4.2), Vector3(1.5, 7.8, 0.5), PINK, true)
	mesh.box(Vector3(1.9, 3.4, 4.2), Vector3(0.6, 6.8, 0.5), PINK, true)
	for i in 12:
		var a := Vector2.from_angle(TAU * i / 12)
		var b := Vector2.from_angle(TAU * (i + 1) / 12)
		mesh.quad(Vector3(-1.9 + a.x * 0.42, 6.4 + a.y * 0.62, 4.47), Vector3(-1.9 + a.x * 0.52, 6.4 + a.y * 0.72, 4.47), Vector3(-1.9 + b.x * 0.52, 6.4 + b.y * 0.72, 4.47), Vector3(-1.9 + b.x * 0.42, 6.4 + b.y * 0.62, 4.47), WHITE)
	mesh.box(Vector3(-1.9, 7.25, 4.47), Vector3(0.5, 0.1, 0.02), WHITE)
	# The porch.
	for x: float in [-2.1, 2.1]:
		mesh.box(Vector3(x, 1.5, 5.6), Vector3(0.4, 3.0, 0.4), deep, true)
	mesh.box(Vector3(0, 3.1, 5.0), Vector3(5.2, 0.24, 2.6), WHITE, true)
	mesh.prism(PackedVector3Array([Vector3(-2.7, 3.22, 6.4), Vector3(2.7, 3.22, 6.4), Vector3(2.7, 3.22, 4.4), Vector3(-2.7, 3.22, 4.4)]),
			PackedVector3Array([Vector3(-2.4, 4.0, 4.7), Vector3(2.4, 4.0, 4.7), Vector3(2.4, 4.0, 4.45), Vector3(-2.4, 4.0, 4.45)]), tile, true, tile)
	mesh.box(Vector3(0, 1.4, 4.05), Vector3(3.2, 2.8, 0.12), blue)
	for x: float in [-0.7, 0.7]:
		mesh.box(Vector3(x, 1.3, 4.13), Vector3(1.25, 2.5, 0.08), DARK.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var x := side * (3.9 + i * 2.5)
			mesh.box(Vector3(x, 1.6, 4.04), Vector3(1.7, 2.3, 0.12), blue)
			mesh.box(Vector3(x, 1.6, 4.1), Vector3(1.4, 2.0, 0.12), GLASS)
	LandmarkModels._sign(mesh, Vector2(3.0, 2.95), Vector2(7.8, 3.6), 4.12, "culture")
	# Garden: cypresses, hedges and the bust of a king with a headdress.
	for x: float in [-7.0, -4.6, 8.8]:
		mesh.cylinder(Vector3(x, 0, 7.6), Vector3(x, 1.0, 7.6), 0.16, 6, Color("7a5238"))
		mesh.lathe(Vector3(x, 0.8, 7.6), [Vector2(0.3, 0), Vector2(0.75, 0.9), Vector2(0.6, 3.0), Vector2(0.0, 5.4)] as Array[Vector2], 8, Color("2f7a4a"))
	for x: float in [-5.4, 4.6]:
		LandmarkModels._hedge(mesh, Vector3(x, 0.4, 6.2), Vector3(4.0, 0.8, 0.9))
	var stone := Color("d99a9a")
	mesh.box(Vector3(-3.1, 0.5, 7.6), Vector3(0.8, 1.0, 0.8), Color("e3cdbd"), true)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.2), Vector3(-3.1, 1.0, 7.6))
	MonumentModels._body(mesh, [[0.0, 0.26, 0.2, 0], [0.35, 0.36, 0.2, 0], [0.5, 0.14, 0.13, 0]], stone, 10)
	MonumentModels._head(mesh, Vector3(0, 0.85, 0.03), stone, stone.darkened(0.35))
	mesh.lathe(Vector3(0, 1.05, -0.02), [Vector2(0.25, 0), Vector2(0.2, 0.2), Vector2(0.27, 0.32), Vector2(0.0, 0.42)] as Array[Vector2], 8, stone)
	mesh.transform = Transform3D.IDENTITY


## "Las Torres" by Mathias Goeritz, 1982: nine towers of three sides that make a star. The point
## of each one looks out in dark gray, and the side to the middle is orange. After a photo and
## the elevation in the university's own book: 18 m tall, 9.3 m across below and 7.2 m on top.
static func towers(mesh: MeshBuilder) -> void:
	for i in 9:
		var out := Vector2.from_angle(PI / 2 + TAU * i / 9)
		var side := out.orthogonal() * 0.5
		var rings: Array[PackedVector3Array] = []
		for level: Array in [[0.0, 4.65], [18.0, 3.6]]:
			var y: float = level[0]
			var tip := out * float(level[1])
			var a := out * 2.0 + side
			var b := out * 2.0 - side
			rings.append(PackedVector3Array([Vector3(a.x, y, a.y), Vector3(tip.x, y, tip.y), Vector3(b.x, y, b.y)]))
		mesh.prism(rings[0], rings[1], Color("7d7480"), true, Color("9a909c"))
		# The orange side, a finger in front of the concrete.
		var near := out * 1.97
		var edge := side * 0.97
		mesh.quad(Vector3(near.x + edge.x, 0, near.y + edge.y), Vector3(near.x - edge.x, 0, near.y - edge.y),
				Vector3(near.x - edge.x, 17.95, near.y - edge.y), Vector3(near.x + edge.x, 17.95, near.y + edge.y), Color("ff5a2b"))
		# A lamp at the foot of every tower.
		var lamp := out.rotated(TAU / 18) * 5.2
		mesh.box(Vector3(lamp.x, 0.16, lamp.y), Vector3(0.45, 0.32, 0.45), DARK.lightened(0.15))
