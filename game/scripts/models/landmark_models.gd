class_name LandmarkModels
extends RefCounted
## Landmarks of Neza as simple original cartoon models, shaped after photos of the real
## places. docs/VERIFY.md lists the sources and doubts. The front faces +Z.
const COYOTE_HEIGHT := 40.0
## Models with parts that no photo confirmed yet.
const DRAFTS := ["estatua_neza", "fuente_neza"]
const RED := Color("e0242f")
const RED_SHADE := Color("b81a35")
const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const GLASS := Color("4a5a86")
const STONE := Color("e3cdbd")
const GRAY := Color("cfc5c2")
const MAROON := Color("8a2b4a")
const BRONZE := Color("4d4a63")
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
		"estatua_neza": _statue(mesh)
		"fuente_neza": _fountain(mesh)
		"cuauhtemoc": _cuauhtemoc(mesh)
		"letras_neza": _letters(mesh)
		"mexico_86": _mexico_86(mesh)
		"pluricultural": _cultural_center(mesh)
	return mesh


## Outlines on the ground that stop a car, as (x, z), counterclockwise from above.
static func solids(id: String) -> Array[PackedVector2Array]:
	match id:
		"coyote": return [_oval(8.5, 9.5)]
		"palacio": return [_rect(0, -3, 80, 34), _rect(0, 16, 25, 7), _rect(18, 30, 1.6, 1.6)]
		"catedral": return [_rect(0, -2.5, 47, 49)]
		"estadio": return [_oval(94, 76), _rect(0, 86, 9, 3), _rect(24, 86, 23, 1.2)]
		"utn": return [_rect(9, 6, 68, 1.6), _rect(-34, 8, 11, 2.5), _rect(5.6, 3.2, 2.4, 2.4)]
		"parque_pueblo": return [_rect(-6, -0.5, 56, 6), _rect(18, -22, 22, 22)]
		"ciudad_jardin": return [_rect(-1, -9, 82, 21), _rect(-6, 3.5, 0.8, 0.8), _rect(6, 3.5, 0.8, 0.8)]
		"estatua_neza": return [_oval(2.4, 2.4)]
		"fuente_neza": return [_oval(2.6, 2.6)]
		"cuauhtemoc": return [_rect(0, 0, 6, 6)]
		"letras_neza": return [_rect(0, 0, 11, 1.6)]
		"mexico_86": return [_rect(0, 0, 9, 4)]
		"pluricultural": return [_rect(0, 0, 57.8, 49.4)]
	return []


static func _rect(x: float, z: float, width: float, depth: float) -> PackedVector2Array:
	var h := Vector2(width, depth) * 0.5
	return PackedVector2Array([Vector2(x - h.x, z + h.y), Vector2(x + h.x, z + h.y), Vector2(x + h.x, z - h.y), Vector2(x - h.x, z - h.y)])


static func _oval(width: float, depth: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(Vector2(cos(TAU * i / 20) * width, -sin(TAU * i / 20) * depth))
	return out


## Coyote en Ayuno: a 21 m base that opens toward the ground, and a 19 m head with
## open jaws and two round ears, all in red folded steel.
static func coyote(height: float) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	# Designed 40 units tall with forward toward -Z, then turned to face +Z.
	var turn := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * height / COYOTE_HEIGHT), Vector3.ZERO)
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
	mesh.box(Vector3(0, 0.1, -1), Vector3(54, 0.2, 56), STONE)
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
	# The name over the main entrance, between two gate posts.
	mesh.box(Vector3(24, 6.6, 86), Vector3(24, 6.4, 1.0), blue, true)
	mesh.quad(Vector3(12.8, 3.9, 86.56), Vector3(35.2, 3.9, 86.56), Vector3(35.2, 9.4, 86.56), Vector3(12.8, 9.4, 86.56), Color.WHITE, Toon.wall_uv(Toon.WALL_STADIUM))
	for x: float in [13.0, 24.0, 35.0]:
		mesh.box(Vector3(x, 1.7, 86), Vector3(1.0, 3.4, 1.2), CREAM, true)
	# Dark openings that lead to the stands, and the rail along the rim.
	for i in sides:
		if i % 4 == 2:
			mesh.quad(at.call(i - 0.32, 0.885, 0.1), at.call(i + 0.32, 0.885, 0.1), at.call(i + 0.32, 0.91, 3.6), at.call(i - 0.32, 0.91, 3.6), DARK)
		mesh.ribbon(at.call(i, 0.985, 12.4), at.call(i + 1, 0.985, 12.4), Vector3(0, 0.14, 0), CREAM)
		mesh.box(at.call(i, 0.985, 12.0), Vector3(0.14, 1.0, 0.14), CREAM)
		mesh.ribbon(at.call(i, 0.672, 1.9), at.call(i + 1, 0.672, 1.9), Vector3(0, 0.12, 0), CREAM)
	# Goal nets and the two benches.
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 53.6, 1.3, 0), Vector3(1.8, 2.2, 7.0), Color("e9e2ee"))
		mesh.box(Vector3(side * 12.0, 1.0, 39.5), Vector3(9.0, 2.0, 1.8), RED if side > 0 else blue, true)


## The teal wall with its gates, and the tall steel sculpture beside it.
## The classrooms are not here: the map has their real footprints.
static func _university(mesh: MeshBuilder) -> void:
	var teal := Color("1f9a92")
	mesh.box(Vector3(6, 0.05, -1), Vector3(84, 0.1, 16), StreetKit.GRASS)
	mesh.box(Vector3(-8, 2.0, 6), Vector3(34, 4.0, 1.0), teal, true)
	mesh.quad(Vector3(-24, 0.6, 6.56), Vector3(-11.2, 0.6, 6.56), Vector3(-11.2, 3.8, 6.56), Vector3(-24, 3.8, 6.56), Color.WHITE, Toon.wall_uv(Toon.WALL_UNIVERSITY))
	mesh.quad(Vector3(28.2, 1.4, 6.56), Vector3(41.8, 1.4, 6.56), Vector3(41.8, 4.8, 6.56), Vector3(28.2, 4.8, 6.56), Color.WHITE, Toon.wall_uv(Toon.WALL_UNIVERSITY))
	# Guard booth between the gates.
	mesh.box(Vector3(5.6, 1.4, 3.2), Vector3(2.4, 2.8, 2.4), CREAM, true, teal)
	mesh.box(Vector3(5.6, 1.7, 4.42), Vector3(1.7, 1.0, 0.06), GLASS)
	mesh.box(Vector3(18, 5.7, 6), Vector3(19, 1.8, 1.6), teal, true)
	for x: float in [9.2, 18.0, 26.8]:
		mesh.box(Vector3(x, 2.5, 6), Vector3(1.6, 5.0, 1.6), teal, true)
	for i in 14:
		if i != 6 and i != 7:
			mesh.box(Vector3(10.6 + i * 1.14, 2.4, 6), Vector3(0.16, 4.8, 0.16), CREAM)
	mesh.box(Vector3(35, 3.0, 6), Vector3(15, 6.0, 1.0), teal, true)
	for i in 3:
		_flag(mesh, Vector3(30 + i * 4, 0, 8.5), 11.0, [StreetKit.FLAGS[i]], 2.2)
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


## A strong figure in dark bronze, looking toward +Z, about 3 units tall when standing.
static func _figure(mesh: MeshBuilder, place: Transform3D, seated: bool) -> void:
	mesh.transform = place
	var shade := BRONZE.darkened(0.25)
	var hip := 0.95 if seated else 1.35
	for side: float in [-1.0, 1.0]:
		var top := Vector3(side * 0.24, hip, 0.05)
		var knee := Vector3(side * 0.42, hip + 0.12, 0.85) if seated else Vector3(side * 0.28, hip * 0.5, 0.1)
		var foot := Vector3(side * 0.4, 0.08, 0.8) if seated else Vector3(side * 0.3, 0.08, 0.0)
		mesh.cylinder(top, knee, 0.24, 7, BRONZE, 0.2, BRONZE, true)
		mesh.cylinder(knee, foot, 0.19, 7, BRONZE, 0.13, BRONZE, true)
		mesh.box(foot + Vector3(0, 0, 0.12), Vector3(0.24, 0.16, 0.46), shade)
	mesh.lathe(Vector3(0, hip - 0.15, 0), [Vector2(0, 0), Vector2(0.4, 0.05), Vector2(0.36, 0.45), Vector2(0.52, 0.95), Vector2(0.46, 1.15),
			Vector2(0.16, 1.28), Vector2(0, 1.3)] as Array[Vector2], 10, BRONZE, true, Vector2(1.0, 0.7))
	var chest := Vector3(0, hip + 0.85, 0)
	# A cape that falls behind.
	mesh.prism(PackedVector3Array([Vector3(-0.72, 0.25, -0.3), Vector3(0.72, 0.25, -0.3), Vector3(0.72, 0.25, -0.55), Vector3(-0.72, 0.25, -0.55)]),
			PackedVector3Array([chest + Vector3(-0.5, 0.2, -0.1), chest + Vector3(0.5, 0.2, -0.1), chest + Vector3(0.5, 0.2, -0.4), chest + Vector3(-0.5, 0.2, -0.4)]),
			shade, true)
	# Right arm up with a spear, left arm down with a round shield.
	var hand := chest + Vector3(-0.95, 0.75, 0.35)
	mesh.cylinder(chest + Vector3(-0.45, 0.1, 0), chest + Vector3(-0.95, 0.02, 0.2), 0.17, 6, BRONZE, 0.14, BRONZE, true)
	mesh.cylinder(chest + Vector3(-0.95, 0.02, 0.2), hand, 0.14, 6, BRONZE, 0.1, BRONZE, true)
	mesh.ball(hand, Vector3(0.26, 0.26, 0.26), BRONZE, 6, 4)
	mesh.cylinder(Vector3(hand.x, 0.1, hand.z), Vector3(hand.x, hand.y + 1.5, hand.z), 0.06, 5, shade, 0.06, shade, true)
	mesh.lathe(Vector3(hand.x, hand.y + 1.4, hand.z), [Vector2(0.12, 0), Vector2(0.16, 0.3), Vector2(0.0, 1.0)] as Array[Vector2], 5, BRONZE)
	mesh.cylinder(chest + Vector3(0.45, 0.1, 0), chest + Vector3(0.7, -0.6, 0.2), 0.17, 6, BRONZE, 0.12, BRONZE, true)
	mesh.cylinder(chest + Vector3(0.78, -0.65, 0.2), chest + Vector3(0.92, -0.62, 0.22), 0.55, 10, shade, 0.5, BRONZE, true)
	# Head, eagle helmet with a beak, and feathers that sweep back.
	var head := chest + Vector3(0, 0.72, 0.04)
	mesh.ball(head, Vector3(0.52, 0.62, 0.56), BRONZE, 8, 6)
	mesh.box(head + Vector3(0, -0.04, 0.29), Vector3(0.1, 0.18, 0.14), BRONZE)
	mesh.ball(head + Vector3(0, 0.16, -0.06), Vector3(0.62, 0.52, 0.62), shade, 8, 5)
	mesh.cylinder(head + Vector3(0, 0.34, 0.12), head + Vector3(0, 0.2, 0.52), 0.15, 5, shade, 0.03, shade, true)
	for i in 7:
		var fan := (i - 3) * 0.24
		mesh.cylinder(head + Vector3(fan * 0.4, 0.2, -0.2), head + Vector3(fan * 1.5, 0.75 - absf(fan) * 0.6, -1.0), 0.07, 4, shade, 0.03, shade, true)
	mesh.transform = Transform3D.IDENTITY


## Nezahualcóyotl beside the Coyote. The map has the statue; no close photo was found.
static func _statue(mesh: MeshBuilder) -> void:
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.4, 0), 2.6, 12, STONE, 2.5, STONE, true)
	mesh.box(Vector3(0, 1.2, 0), Vector3(1.9, 1.7, 1.9), LAVA, true, GRAY)
	mesh.box(Vector3(0, 1.3, 0.96), Vector3(1.2, 0.7, 0.06), Color("ffc53d"))
	_figure(mesh, Transform3D(Basis.IDENTITY, Vector3(0, 2.05, 0)), false)


## Nezahualcóyotl in the pond of the plaza, with jets around.
static func _fountain(mesh: MeshBuilder) -> void:
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.7, 0), 2.8, 12, LAVA, 2.5, GRAY, true)
	mesh.box(Vector3(0, 1.5, 0), Vector3(1.9, 1.8, 1.9), STONE, true)
	_figure(mesh, Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0)), false)
	var foam := Color("e8f8fb")
	for i in 8:
		var at := Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8)) * 4.6
		mesh.lathe(at, [Vector2(0.7, 0.05), Vector2(0.3, 0.25), Vector2(0.16, 1.1), Vector2(0.26, 1.7), Vector2(0.0, 2.1)] as Array[Vector2], 6, foam)


## Cuauhtémoc sits with spear, shield and eagle helmet on a stepped stone base.
static func _cuauhtemoc(mesh: MeshBuilder) -> void:
	for i in 4:
		_leaning(mesh, Vector3(0, 0.45 + i * 0.9, 0), Vector3(6.0 - i * 0.9, 0.9, 6.0 - i * 0.9), 0.2, 0.2, STONE if i % 2 == 0 else Color("cbb0a4"), STONE)
	mesh.box(Vector3(0, 4.2, -0.35), Vector3(1.5, 1.2, 1.2), LAVA, true)
	_figure(mesh, Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(0, 3.6, 0)), true)


## The four letters by the Coyote: yellow, white, white and pale blue.
static func _letters(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.25, 0), Vector3(11, 0.5, 1.6), Color("f6efe8"), true, GRAY)
	var strokes := [
		[[0, 0, 0, 3], [0, 3, 1.7, 0], [1.7, 0, 1.7, 3]],
		[[0, 0, 0, 3], [0, 0.26, 1.7, 0.26], [0, 1.5, 1.4, 1.5], [0, 2.74, 1.7, 2.74]],
		[[-0.2, 0.26, 1.8, 0.26], [0.0, 0.3, 1.6, 2.7], [-0.2, 2.74, 1.8, 2.74]],
		[[-0.1, 0, 0.85, 3], [1.8, 0, 0.85, 3], [0.3, 0.95, 1.4, 0.95]],
	]
	var colors := [Color("ffd23f"), CREAM, CREAM, Color("8fc7ea")]
	for letter in 4:
		for line: Array in strokes[letter]:
			var from := Vector2(line[0], line[1])
			var to := Vector2(line[2], line[3])
			var along := to - from
			var middle := (from + to) * 0.5
			mesh.transform = Transform3D(Basis(Vector3.BACK, along.angle()), Vector3(-4.7 + letter * 2.6 + middle.x, 0.5 + middle.y, 0))
			mesh.box(Vector3.ZERO, Vector3(along.length(), 0.52, 0.7), colors[letter], true)
	mesh.transform = Transform3D.IDENTITY


## A green ring of rough stone with a golden bird in relief, and four white poles.
static func _mexico_86(mesh: MeshBuilder) -> void:
	var green := Color("1f8a6a")
	var gold := Color("e8b23a")
	mesh.box(Vector3(0, 0.4, 0), Vector3(10, 0.8, 4.4), LAVA, true, StreetKit.GRASS)
	var center := Vector3(0, 4.7, 0)
	var ring := func(inner: float, outer: float, half: float, color: Color, hull: bool) -> void:
		mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), center)
		var corners := [Vector2(inner, -half), Vector2(outer, -half), Vector2(outer, half), Vector2(inner, half), Vector2(inner, -half)]
		var profile: Array[Vector2] = []
		for i in 4:
			profile.append(corners[i])
			profile.append(corners[i + 1])
		mesh.lathe(Vector3.ZERO, profile, 24, color, hull)
	ring.call(1.75, 4.1, 1.1, green, true)
	ring.call(1.85, 2.55, 1.2, gold, false)
	# Feathers, wing, head and tail of the bird around the ring.
	for side: float in [1.0, -1.0]:
		var turned := Basis(Vector3.UP, 0.0 if side > 0 else PI)
		var bar := func(angle: float, radius: float, size: Vector2) -> void:
			mesh.transform = Transform3D(turned, center) * Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(radius, 0, 1.13))
			mesh.box(Vector3.ZERO, Vector3(size.x, size.y, 0.14), gold)
		for i in 9:
			bar.call(-0.75 + i * 0.13, 3.35, Vector2(0.9, 0.2))
		for i in 6:
			bar.call(0.75 + i * 0.17, 3.0 + i * 0.12, Vector2(0.34, 0.62))
		for i in 5:
			bar.call(2.1 + i * 0.14, 3.3 - i * 0.08, Vector2(1.1 - i * 0.16, 0.3))
		for i in 5:
			bar.call(3.75 + i * 0.2, 3.1, Vector2(0.26, 0.6))
	mesh.transform = Transform3D.IDENTITY
	for i in 4:
		mesh.cylinder(Vector3(-7.5 + i * 0.9, 0, 2.6), Vector3(-7.5 + i * 0.9, 10, 2.6), 0.09, 6, CREAM, 0.06)


## A big box of orange, red, plum and white panels, with a red corner and a canopy.
## Footprint on the map: 58 by 49 m.
static func _cultural_center(mesh: MeshBuilder) -> void:
	var size := Vector3(57.8, 14.0, 49.4)
	var orange := Color("ffa043")
	mesh.box(Vector3(0, 7, 0), size, orange, true, GRAY)
	var tints := [Color("e0312f"), Color("7a2b52"), Color("f6efe8"), Color("c79be8"), Color("b8234f"), Color("ffc05c")]
	for face in 4:
		var wide := size.x if face % 2 == 0 else size.z
		var deep := size.z if face % 2 == 0 else size.x
		mesh.transform = Transform3D(Basis(Vector3.UP, face * PI / 2), Vector3.ZERO)
		var columns := int(wide / 3.0)
		var step := wide / columns
		for i in columns:
			for j in 6:
				var dice := absi(hash(Vector3i(face, i, j))) % 17
				if j == 0 or dice >= 11:
					continue
				var x := -wide * 0.5 + i * step
				var y := 1.0 + j * 2.1
				var a := Vector3(x, y, deep * 0.5 + 0.05)
				if dice % 4 == 3:  # Some panels are cut from corner to corner.
					mesh.triangle(a, a + Vector3(step, 0, 0), a + Vector3(0, 2.1, 0), tints[dice % 6])
				else:
					mesh.quad(a, a + Vector3(step, 0, 0), a + Vector3(step, 2.1, 0), a + Vector3(0, 2.1, 0), tints[dice % 6])
		mesh.box(Vector3(-wide * 0.18, 6.2, deep * 0.5), Vector3(wide * 0.3, 2.0, 0.3), GLASS)
		for i in 4:
			mesh.box(Vector3(-wide * 0.4 + i * wide * 0.22, 1.6, deep * 0.5), Vector3(2.2, 3.0, 0.3), GLASS)
	mesh.transform = Transform3D.IDENTITY
	# The entrance: a red wall crossed by white lines, under a flat canopy on plum posts.
	mesh.box(Vector3(17, 6.4, 24.9), Vector3(20, 12.8, 0.7), Color("e0312f"), true)
	for line: Array in [[8, 1, 15, 12], [12, 12, 20, 5], [18, 1, 26, 11], [9, 8, 26, 7]]:
		mesh.cylinder(Vector3(line[0], line[1], 25.3), Vector3(line[2], line[3], 25.3), 0.14, 4, CREAM)
	mesh.box(Vector3(17, 2.0, 25.3), Vector3(7, 4.0, 0.3), GLASS)
	mesh.box(Vector3(17, 6.6, 28), Vector3(19, 0.35, 6), GRAY, true)
	for i in 4:
		mesh.box(Vector3(8.5 + i * 5.7, 3.2, 30.5), Vector3(0.8, 6.4, 0.8), Color("7a2b52"), true)
