class_name LandmarkModels
extends RefCounted
## Landmarks of Neza as simple original cartoon models, shaped after photos of the real
## places. docs/VERIFY.md lists the sources and doubts. The front faces +Z, except the
## Coyote, which looks east (+X).

## What a car can hit at the foot of the Coyote.
const COYOTE_BASE := 8.5
const COYOTE_HEIGHT := 40.0
## Models with parts that no photo confirmed yet.
const DRAFTS := ["utn"]
const RED := Color("e0242f")
const RED_SHADE := Color("b81a35")
const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const GLASS := Color("4a5a86")
const STONE := Color("e3cdbd")
const GRAY := Color("cfc5c2")
const MAROON := Color("8a2b4a")
const LAVA := Color("5a4a5e")


static func build(id: String) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	match id:
		"coyote": return coyote(COYOTE_HEIGHT)
		"palacio": _palace(mesh)
		"catedral": _cathedral(mesh)
		"estadio": _stadium(mesh)
		"utn": _university(mesh)
		"parque_pueblo": _park_gate(mesh)
		"ciudad_jardin": _garden_city(mesh)
	return mesh


## Coyote en Ayuno: a 21 m base that opens toward the ground, and a 19 m head with
## open jaws and two round ears, all in red folded steel.
static func coyote(height: float) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	# Designed 40 units tall with forward toward -Z, then turned to face east (+X).
	var turn := Transform3D(Basis(Vector3.UP, -PI / 2).scaled(Vector3.ONE * height / COYOTE_HEIGHT), Vector3.ZERO)
	mesh.transform = turn
	var ring := func(points: Array, y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p: Vector2 in points:
			out.append(Vector3(p.y, y, -p.x))
		return out
	# Points are (forward, side).
	var foot: PackedVector3Array = ring.call([Vector2(-11, -5), Vector2(-11, 5), Vector2(-3, 8.5), Vector2(5, 7.5),
			Vector2(7.5, 2.5), Vector2(7.5, -2.5), Vector2(5, -7.5), Vector2(-3, -8.5)], 0.0)
	var waist: PackedVector3Array = ring.call([Vector2(-5.6, -2.8), Vector2(-5.6, 2.8), Vector2(-2, 5.4), Vector2(3.4, 5.4),
			Vector2(6.0, 2.2), Vector2(6.0, -2.2), Vector2(3.4, -5.4), Vector2(-2, -5.4)], 17.5)
	mesh.prism(foot, waist, RED, true, RED_SHADE)
	var plate := func(points: Array, x: float, edge: float, face: float, inset: float) -> void:
		mesh.slab(PackedVector2Array(points), x, edge, face, inset, RED, RED_SHADE)
	# The round chest, and the fold behind it.
	var chest := []
	for i in 12:
		chest.append(Vector2(1.6, 21.6) + Vector2.from_angle(TAU * i / 12) * 5.9)
	plate.call(chest, 0.0, 2.8, 5.4, 0.55)
	plate.call([Vector2(-5.0, 17.0), Vector2(2.5, 17.0), Vector2(1.0, 24.4), Vector2(-8.0, 22.6)], 0.0, 3.0, 4.8, 0.5)
	# Neck and skull.
	plate.call([Vector2(-4.4, 23.0), Vector2(4.6, 23.6), Vector2(6.0, 28.0), Vector2(-5.4, 30.5)], 0.0, 2.8, 4.2, 0.5)
	plate.call([Vector2(-7.0, 30.0), Vector2(-1.0, 25.4), Vector2(6.0, 28.8), Vector2(5.4, 35.8), Vector2(-3.4, 35.4)], 0.0, 3.0, 5.0, 0.5)
	# Lower and upper jaw, open toward the sky.
	plate.call([Vector2(1.0, 25.2), Vector2(16.6, 31.2), Vector2(15.9, 33.5), Vector2(0.6, 29.6)], 0.0, 3.2, 3.6, 0.35)
	plate.call([Vector2(0.4, 31.6), Vector2(16.0, 37.3), Vector2(14.9, 40.0), Vector2(-2.2, 35.4)], 0.0, 3.2, 3.6, 0.35)
	# The corner of the mouth, and teeth: a zigzag in the gap.
	plate.call([Vector2(3.0, 28.5), Vector2(8.0, 30.2), Vector2(6.8, 33.6), Vector2(3.0, 33.0)], 0.0, 2.4, 2.6, 0.3)
	for i in 2:
		var u := 7.6 + i * 1.8
		var y := 34.0 + i * 0.7
		plate.call([Vector2(u, y), Vector2(u + 0.9, y - 1.6), Vector2(u + 1.8, y + 0.7)], 0.0, 2.6, 2.8, 0.3)
	# The ears are pointed crescents that open outward.
	for side: float in [-1.0, 1.0]:
		var ear := [Vector2(2.4, -1.0), Vector2(1.6, 2.6), Vector2(-0.6, 6.4), Vector2(-3.4, 4.4), Vector2(-4.6, 1.6), Vector2(-4.0, -1.2), Vector2(-1.4, -2.6)]
		mesh.transform = turn * Transform3D(Basis(Vector3.BACK, side * -0.42) * Basis(Vector3.UP, side * 0.35), Vector3(side * 3.3, 33.4, 3.4))
		mesh.slab(PackedVector2Array(ear), 0.0, 0.3, 1.3, 0.6, RED, RED_SHADE)
	mesh.transform = Transform3D.IDENTITY
	return mesh


## Rows of windows on the front and back of a block.
static func _windows(mesh: MeshBuilder, center: Vector3, size: Vector3, floors: int, bays: int, color := GLASS) -> void:
	var step := size.y / floors
	for level in floors:
		for i in bays:
			var x := center.x - size.x * 0.5 + (i + 0.5) * size.x / bays
			var y := center.y - size.y * 0.5 + level * step
			var w := size.x / bays * 0.36
			for side: float in [1.0, -1.0]:
				var z := center.z + side * (size.z * 0.5 + 0.06)
				mesh.quad(Vector3(x - w * side, y + step * 0.3, z), Vector3(x + w * side, y + step * 0.3, z),
						Vector3(x + w * side, y + step * 0.82, z), Vector3(x - w * side, y + step * 0.82, z), color)


static func _flag(mesh: MeshBuilder, at: Vector3, height: float, colors: Array, size: float) -> void:
	mesh.cylinder(at, at + Vector3(0, height, 0), 0.028 * height, 8, GRAY, 0.012 * height, GRAY, true)
	for i in colors.size():
		var from := at + Vector3(i * size, height - size * 1.9 - i * 0.25 * size, 0)
		mesh.ribbon(from, from + Vector3(size, -0.25 * size, (i % 2 - 0.5) * size * 0.4), Vector3(0, size * 1.7, 0), colors[i])


## A block whose walls lean: "top" is how much smaller the top is on each side.
static func _leaning(mesh: MeshBuilder, center: Vector3, size: Vector3, front: float, sides: float, color: Color, top_color := GRAY) -> void:
	var h := size * 0.5
	var low := PackedVector3Array([center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z),
			center + Vector3(h.x, -h.y, -h.z), center + Vector3(-h.x, -h.y, -h.z)])
	var high := PackedVector3Array([center + Vector3(-h.x + sides, h.y, h.z - front), center + Vector3(h.x - sides, h.y, h.z - front),
			center + Vector3(h.x - sides, h.y, -h.z), center + Vector3(-h.x + sides, h.y, -h.z)])
	mesh.prism(low, high, color, true, top_color)


## Low and stepped like a pyramid, white and maroon, with a canopy over the stairs and a
## huge flag on the plaza. Footprint on the map: 70 by 35 m.
static func _palace(mesh: MeshBuilder) -> void:
	var white := Color("f6efe8")
	mesh.box(Vector3(0, 0.1, 12), Vector3(84, 0.2, 62), STONE)
	for side: float in [-1.0, 1.0]:
		# Each wing: a dark ground floor, then a white upper floor that leans out.
		mesh.box(Vector3(side * 23.5, 1.7, -2), Vector3(22, 3.2, 30), LAVA)
		_leaning(mesh, Vector3(side * 23.5, 5.4, -1), Vector3(24, 4.4, 33), -1.6, 0.6, white)
		mesh.box(Vector3(side * 23.5, 5.9, 16.3), Vector3(21, 1.6, 0.4), GLASS)
		# Broad steps up to the terrace at the outer ends.
		for i in 5:
			mesh.box(Vector3(side * (37.0 - i * 0.6), 0.35 + i * 0.65, 4), Vector3(6.0 - i * 1.1, 0.7, 20), GRAY, i == 0)
		mesh.box(Vector3(side * 17.0, 9.0, -6), Vector3(16, 2.6, 18), white, true, GRAY)
		mesh.box(Vector3(side * 17.0, 9.1, 3.1), Vector3(13, 1.2, 0.2), GLASS)
	mesh.box(Vector3(0, 3.7, -4), Vector3(26, 7.4, 26), LAVA)
	mesh.box(Vector3(0, 9.0, -5), Vector3(20, 3.0, 20), MAROON, true, GRAY)
	mesh.box(Vector3(0, 11.6, -7), Vector3(11, 2.4, 10), white, true, GRAY)
	# The canopy with the sign, on maroon posts.
	mesh.box(Vector3(0, 6.5, 14.5), Vector3(27, 2.8, 9), white, true, GRAY)
	mesh.box(Vector3(0, 8.5, 14.3), Vector3(28, 1.4, 9.6), MAROON, true)
	mesh.quad(Vector3(-5.5, 5.4, 19.1), Vector3(5.5, 5.4, 19.1), Vector3(5.5, 7.7, 19.1), Vector3(-5.5, 7.7, 19.1), Color.WHITE, Toon.UV_NEZA)
	for x: float in [-11.5, -4.0, 4.0, 11.5]:
		mesh.box(Vector3(x, 2.6, 18.0), Vector3(0.6, 5.2, 0.6), MAROON)
	for i in 6:
		mesh.box(Vector3(0, 0.3 + i * 0.3, 20.0 - i * 0.7), Vector3(20, 0.3, 0.75), Color("c98a72"))
	# The little bell tower on the roof.
	for x: float in [-1.4, 1.4]:
		mesh.box(Vector3(x, 14.2, -3), Vector3(0.7, 3.0, 1.6), MAROON)
	mesh.box(Vector3(0, 16.0, -3), Vector3(3.6, 0.7, 1.8), MAROON, true)
	mesh.lathe(Vector3(0, 13.6, -3), [Vector2(0.9, 0), Vector2(0.5, 0.9), Vector2(0.0, 1.4)] as Array[Vector2], 8, Color("ffc53d"), false)
	for x: float in [-9.0, 12.0]:
		mesh.cylinder(Vector3(x, 10, -9), Vector3(x, 28, -9), 0.18, 4, RED, 0.08)
	_flag(mesh, Vector3(18, 0.2, 30), 34.0, [Color("1f9a5f"), CREAM, RED], 2.6)


## Cream walls that rise in steps, two square bell towers with wide hats and clocks,
## a round window in a stone frame and a tiled porch.
static func _cathedral(mesh: MeshBuilder) -> void:
	var wall := Color("ffeecb")
	var stone := Color("b9a59a")
	var tile := Color("c9603f")
	mesh.box(Vector3(0, 0.1, 6), Vector3(56, 0.2, 72), STONE)
	mesh.box(Vector3(0, 6.2, -6), Vector3(32, 12.4, 42), wall, true, GRAY)
	mesh.box(Vector3(0, 13.1, 14.4), Vector3(19, 1.6, 1.6), wall, true)
	mesh.box(Vector3(0, 12.6, 14.3), Vector3(31, 0.8, 1.5), wall, true)
	for side: float in [-1.0, 1.0]:
		_leaning(mesh, Vector3(side * 17.5, 8.4, 12), Vector3(10, 16.8, 10), 0.7, 0.7, wall)
		# Hat, clock and windows.
		var top := Vector3(side * 17.5, 16.8, 11.65)
		mesh.box(top + Vector3(0, 0.35, 0), Vector3(12.4, 0.7, 12.4), stone, true)
		_leaning(mesh, top + Vector3(0, 1.6, 0), Vector3(12.4, 1.8, 12.4), 6.0, 6.0, tile, tile)
		mesh.box(Vector3(side * 17.5, 14.2, 16.35), Vector3(3, 3, 0.4), stone)
		mesh.box(Vector3(side * 17.5, 14.2, 16.4), Vector3(2.4, 2.4, 0.4), CREAM)
		mesh.box(Vector3(side * 17.5, 14.6, 16.45), Vector3(0.22, 1.0, 0.4), DARK)
		mesh.box(Vector3(side * 17.5 + 0.35, 14.2, 16.45), Vector3(0.8, 0.22, 0.4), DARK)
		mesh.box(Vector3(side * 17.5, 7.2, 16.75), Vector3(2.8, 2.8, 0.3), stone)
		mesh.box(Vector3(side * 17.5, 7.2, 16.8), Vector3(2.0, 2.0, 0.3), DARK)
	# Round window of colored glass: a dove over rays, in a stepped stone frame.
	mesh.box(Vector3(0, 9.6, 15.05), Vector3(5.4, 3.6, 0.3), stone)
	mesh.box(Vector3(0, 9.6, 15.05), Vector3(3.6, 5.4, 0.3), stone)
	mesh.box(Vector3(0, 9.6, 15.05), Vector3(4.6, 4.6, 0.3), stone)
	var glass := [Color("ffb13d"), Color("8a5fe0"), Color("ff8a3d"), Color("ffc53d"), Color("4a5a86"), Color("ff8a3d"),
			Color("ffc53d"), Color("4a8fe0"), Color("7fd0ff"), CREAM, RED, MAROON]
	for i in 12:
		var a := Vector3(cos(TAU * i / 12), sin(TAU * i / 12), 0) * 2.0
		var b := Vector3(cos(TAU * (i + 1) / 12), sin(TAU * (i + 1) / 12), 0) * 2.0
		var middle := Vector3(0, 9.6, 15.25)
		mesh.triangle(middle, middle + a, middle + b, glass[i])
	mesh.box(Vector3(0, 9.7, 15.3), Vector3(1.0, 0.35, 0.1), CREAM)
	# Porch.
	mesh.box(Vector3(0, 2.8, 15.0), Vector3(16, 5.4, 0.3), DARK)
	var eave := PackedVector3Array([Vector3(-24, 5.4, 22), Vector3(24, 5.4, 22), Vector3(24, 5.4, 15), Vector3(-24, 5.4, 15)])
	var high := PackedVector3Array([Vector3(-24, 5.8, 22), Vector3(24, 5.8, 22), Vector3(24, 7.3, 17), Vector3(-24, 7.3, 17)])
	mesh.prism(eave, high, Color("8a5a33"), true, tile)
	for x: float in [-21.0, -13.0, -8.5, 8.5, 13.0, 21.0]:
		mesh.box(Vector3(x, 0.9, 21), Vector3(2.0, 1.8, 2.0), stone, true)
		mesh.cylinder(Vector3(x, 1.8, 21), Vector3(x, 5.4, 21), 0.65, 8, stone)
	mesh.box(Vector3(0, 15.4, 14.4), Vector3(0.25, 3.0, 0.25), stone)
	mesh.box(Vector3(0, 16.0, 14.4), Vector3(1.4, 0.25, 0.25), stone)


## A low oval bowl with two tiers of blue and red blocks, a white walkway between them,
## a rusty roof over one side and a blue tower. Footprint on the map: 195 by 158 m.
static func _stadium(mesh: MeshBuilder) -> void:
	var oval := Vector2(97.5, 79.0)
	var sides := 32
	var blue := Color("2f52b8")
	var concrete := Color("d9cdc2")
	var at := func(i: float, radius: float, y: float) -> Vector3:
		return Vector3(cos(TAU * i / sides) * oval.x * radius, y, -sin(TAU * i / sides) * oval.y * radius)
	# Outside wall, rim and the leaning columns that hold it.
	mesh.lathe(Vector3.ZERO, [Vector2(0.88, 0.0), Vector2(0.9, 5.0), Vector2(1.0, 9.6), Vector2(1.0, 11.4)] as Array[Vector2], sides, concrete, true, oval)
	mesh.lathe(Vector3.ZERO, [Vector2(1.003, 10.6), Vector2(1.003, 11.6), Vector2(0.965, 11.6)] as Array[Vector2], sides, RED, false, oval)
	for i in sides:
		mesh.cylinder(at.call(i, 0.92, 0.7), at.call(i, 0.985, 9.4), 0.9, 4, CREAM)
	# Tiers: [outer radius, height, inner radius, height].
	for tier: Array in [[0.965, 11.4, 0.83, 6.6, 0], [0.80, 5.0, 0.68, 1.4, 1]]:
		for i in sides:
			var color: Color = RED if ((i + int(tier[4]) * 2) / 4) % 2 == 0 else blue
			if i % 4 == 0:
				color = color.lerp(Color("ffc53d"), 0.35)
			mesh.quad(at.call(i + 1, tier[2], tier[3]), at.call(i, tier[2], tier[3]),
					at.call(i, tier[0], tier[1]), at.call(i + 1, tier[0], tier[1]), color)
	for band: Array in [[0.80, 5.0, 0.83, 6.6], [0.665, 0.2, 0.68, 1.4]]:
		mesh.lathe(Vector3.ZERO, [Vector2(band[0], band[1]), Vector2(band[2], band[3])] as Array[Vector2], sides, CREAM, false, oval)
		for i in sides:
			mesh.quad(at.call(i + 1, band[0], band[1]), at.call(i, band[0], band[1]),
					at.call(i, band[2], band[3]), at.call(i + 1, band[2], band[3]), CREAM)
	# Pitch.
	for i in sides / 2:
		var stripe := StreetKit.GRASS if i % 2 == 0 else Color("7cb844")
		mesh.quad(at.call(i + 1, 0.67, 0.2), at.call(sides - i - 1, 0.67, 0.2), at.call(sides - i, 0.67, 0.2), at.call(i, 0.67, 0.2), stripe)
	for line: Array in [[0.0, 0.0, 0.4, 68.0], [-52.5, 0.0, 0.4, 68.0], [52.5, 0.0, 0.4, 68.0], [0.0, 34.0, 105.0, 0.4], [0.0, -34.0, 105.0, 0.4]]:
		mesh.box(Vector3(line[0], 0.2, line[1]), Vector3(line[2], 0.1, line[3]), CREAM)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 52.5, 1.5, 0), Vector3(0.3, 2.6, 7.4), CREAM, true)
	# The roof covers the stands on the front side.
	var rust := Color("8f4a45")
	for i in range(20, 28):
		var a: Vector3 = at.call(i, 1.02, 14.0)
		var b: Vector3 = at.call(i + 1, 1.02, 14.0)
		var c: Vector3 = at.call(i + 1, 0.72, 17.5)
		var d: Vector3 = at.call(i, 0.72, 17.5)
		var lift := Vector3(0, 0.25, 0)
		mesh.quad(a + lift, b + lift, c + lift, d + lift, rust)
		mesh.quad(b, a, d, c, rust.darkened(0.4))
		mesh.cylinder(at.call(i, 0.71, 18.2), at.call(i, 1.04, 14.8), 0.6, 4, CREAM)
		mesh.cylinder(at.call(i, 1.0, 9.0), at.call(i, 1.0, 14.6), 0.6, 4, CREAM)
	mesh.box(Vector3(0, 11, 86), Vector3(9, 22, 3), blue, true)
	mesh.quad(Vector3(-4.2, 16, 87.6), Vector3(4.2, 16, 87.6), Vector3(4.2, 18.2, 87.6), Vector3(-4.2, 18.2, 87.6), Color.WHITE, Toon.UV_NEZA)


## The teal wall with its gates, and the tall steel sculpture beside it.
## No photo of the classrooms was found, so those are plain brick blocks.
static func _university(mesh: MeshBuilder) -> void:
	var teal := Color("1f9a92")
	mesh.box(Vector3(6, 0.05, -14), Vector3(84, 0.1, 44), StreetKit.GRASS)
	mesh.box(Vector3(-8, 2.0, 6), Vector3(34, 4.0, 1.0), teal, true)
	mesh.quad(Vector3(-23, 1.0, 6.56), Vector3(-12, 1.0, 6.56), Vector3(-12, 3.4, 6.56), Vector3(-23, 3.4, 6.56), Color.WHITE, Toon.UV_NEZA)
	mesh.box(Vector3(18, 5.7, 6), Vector3(19, 1.8, 1.6), teal, true)
	for x: float in [9.2, 18.0, 26.8]:
		mesh.box(Vector3(x, 2.5, 6), Vector3(1.6, 5.0, 1.6), teal, true)
	for i in 14:
		if i != 6 and i != 7:
			mesh.box(Vector3(10.6 + i * 1.14, 2.4, 6), Vector3(0.16, 4.8, 0.16), CREAM)
	mesh.box(Vector3(35, 3.0, 6), Vector3(15, 6.0, 1.0), teal, true)
	for i in 3:
		_flag(mesh, Vector3(30 + i * 4, 0, 11), 11.0, [StreetKit.FLAGS[i]], 2.2)
	for i in 2:
		var center := Vector3(4 + i * 30, 3.6, -16 - i * 6)
		mesh.box(center, Vector3(26, 7.2, 10), Color("c9704f"), true, GRAY)
		_windows(mesh, center, Vector3(26, 7.2, 10), 2, 8)
	for i in 6:
		StreetKit.tree(mesh, Vector3(-18 + i * 11, 0, -3.5 - (i % 2) * 3), 1.0, 0.9, 1.7)
	# The sculpture: a curved sail of crossed beams.
	var steel := Color("2d7f78")
	var foot := Vector3(-34, 0, 8)
	var left := func(t: float) -> Vector3: return foot + Vector3(-5.0 + pow(t, 3.0) * 9.0, t * 26.0, 0)
	var right := func(t: float) -> Vector3: return foot + Vector3(3.0 + t * 2.0 + sin(t * PI) * -1.2, t * 26.0, 0)
	for i in 8:
		var t := i / 8.0
		var next := (i + 1) / 8.0
		mesh.cylinder(left.call(t), left.call(next), 0.55, 5, steel, -1.0, steel, true)
		mesh.cylinder(right.call(t), right.call(next), 0.55, 5, RED if i > 3 else steel, -1.0, steel, true)
		mesh.cylinder(left.call(t), right.call(next), 0.3, 4, steel)
		mesh.cylinder(right.call(t), left.call(next), 0.3, 4, steel)


## The entrance under a long concrete roof with lava stone walls, and the glass pyramid.
static func _park_gate(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.05, 4), Vector3(50, 0.1, 18), STONE)
	var low := PackedVector3Array([Vector3(-22, 4.0, 3), Vector3(22, 4.0, 3), Vector3(22, 4.0, -4), Vector3(-22, 4.0, -4)])
	var high := PackedVector3Array([Vector3(-22, 5.5, 4), Vector3(22, 5.5, 4), Vector3(22, 5.2, -4), Vector3(-22, 5.2, -4)])
	mesh.prism(low, high, Color("e9e2da"), true, GRAY)
	for x: float in [-9.0, -3.0, 3.0, 9.0]:
		mesh.box(Vector3(x, 2.0, 0), Vector3(1.6, 4.0, 2.4), LAVA, true)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 15.5, 2.0, -0.5), Vector3(11, 4.0, 1.0), LAVA)
		for i in 9:
			mesh.box(Vector3(side * (10.8 + (i * 7) % 9 * 1.1), 0.6 + (i % 4) * 0.95, 0.02), Vector3(0.9, 0.6, 0.1), Color("7d6a80"))
	for i in 24:
		if absf(i - 11.5) > 2.0:
			mesh.box(Vector3(-8.0 + i * 0.7, 1.9, 0), Vector3(0.09, 3.8, 0.09), Color("2d6a4f"))
	# A painted wall, and a hand-painted sign on the roof.
	mesh.quad(Vector3(-34, 0.1, 0.1), Vector3(-22, 0.1, 0.1), Vector3(-22, 4.6, 0.1), Vector3(-34, 4.6, 0.1), Color.WHITE, Toon.mural_uv(0))
	mesh.box(Vector3(-28, 2.3, -0.3), Vector3(12, 4.6, 0.6), CREAM, true)
	mesh.box(Vector3(-4, 6.5, 3.6), Vector3(12, 3.2, 0.3), Color("ffc53d"), true)
	for i in 5:
		mesh.box(Vector3(-8.4 + i * 2.2, 6.5, 3.8), Vector3(1.4, 1.6, 0.1), StreetKit.FLAGS[i])
	for i in 5:
		mesh.ball(Vector3(5.0 + sin(i * 2.4) * 0.8, 1.6 + (i % 3) * 0.6, 6 + cos(i * 2.4) * 0.5), Vector3(0.35, 0.42, 0.35), StreetKit.FLAGS[i], 7, 4)
	# The museum: a glass pyramid in a dark frame.
	var top := Vector3(18, 12, -22)
	var base: Array[Vector3] = [Vector3(8, 1, -12), Vector3(28, 1, -12), Vector3(28, 1, -32), Vector3(8, 1, -32)]
	mesh.box(Vector3(18, 0.5, -22), Vector3(22, 1.0, 22), StreetKit.GRASS)
	for i in 4:
		var a := base[i]
		var b := base[(i + 1) % 4]
		mesh.triangle(a, b, top, GLASS)
		mesh.cylinder(a, top, 0.3, 4, DARK)
		for k in range(1, 5):
			var t := k / 5.0
			mesh.cylinder(a.lerp(top, t), b.lerp(top, t), 0.16, 4, DARK)
			mesh.cylinder(a.lerp(b, t), a.lerp(top, t), 0.16, 4, DARK)
			mesh.cylinder(a.lerp(b, t), b.lerp(top, 1.0 - t), 0.16, 4, DARK)
	for i in 6:
		StreetKit.tree(mesh, Vector3(-24 + i * 6.5, 0, -9 - (i % 2) * 5), 1.0, i / 6.0, 1.8 + (i % 3) * 0.4)


## The entrance of the plaza: plain cream blocks, a glass hall between them, white
## columns that open like a Y, and a corner with colored tiles. No shop names.
static func _garden_city(mesh: MeshBuilder) -> void:
	var cream := Color("fbe3bd")
	mesh.box(Vector3(0, 0.05, 6), Vector3(90, 0.1, 40), Color("a898a8"))
	mesh.box(Vector3(0, 0.15, 2), Vector3(84, 0.3, 10), STONE)
	mesh.box(Vector3(-29, 6, -8), Vector3(26, 12, 22), cream, true, GRAY)
	mesh.box(Vector3(-24, 7.5, -10), Vector3(20, 15, 20), Color("fff0d8"), true, GRAY)
	mesh.box(Vector3(0, 5.5, -10), Vector3(28, 11, 16), Color("fff0d8"), true, GRAY)
	mesh.box(Vector3(0, 6.6, -1.9), Vector3(24, 6.0, 0.4), Color("6fc7b8"))
	mesh.box(Vector3(0, 1.9, -1.9), Vector3(24, 3.4, 0.4), GLASS)
	for i in 7:
		mesh.box(Vector3(-12 + i * 4, 5.0, -1.65), Vector3(0.25, 9.6, 0.25), CREAM)
	mesh.box(Vector3(0, 9.9, 0), Vector3(27, 0.6, 5), CREAM, true)
	mesh.box(Vector3(-14.5, 7.5, -1), Vector3(2.4, 15, 4), Color("f0a868"), true)
	mesh.box(Vector3(17.5, 4.5, -4), Vector3(9, 9, 12), Color("f0a868"), true, GRAY)
	for x: float in [-6.0, 6.0]:
		mesh.cylinder(Vector3(x, 0.3, 3.5), Vector3(x, 6.0, 3.5), 0.32, 8, CREAM, 0.28, CREAM, true)
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(x, 6.0, 3.5), Vector3(x + side * 2.6, 9.6, 1.8), 0.22, 6, CREAM)
	# The corner block turns a little, with a checkerboard of tiles.
	var turn := Transform3D(Basis(Vector3.UP, -0.3), Vector3(31, 0, -4))
	mesh.transform = turn
	mesh.box(Vector3(0, 7, 0), Vector3(19, 14, 16), cream, true, GRAY)
	var tiles := [Color("b5622f"), Color("e08a3d"), Color("8a4a33"), Color("f2c078")]
	for i in 8:
		for j in 6:
			if (i * 5 + j * 3) % 4 != 0:
				mesh.box(Vector3(-8.3 + i * 2.37, 3.0 + j * 1.9, 8.0), Vector3(2.3, 1.84, 0.16), tiles[(i * 3 + j * 2) % 4])
	mesh.transform = Transform3D.IDENTITY
	for i in 5:
		StreetKit.palm(mesh, Vector3(-36 + i * 18, 0.1, 13), 0.8, i * 0.21)
