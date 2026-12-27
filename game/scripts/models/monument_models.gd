class_name MonumentModels
extends RefCounted
## The sculptures of Neza as original cartoon models, shaped after photos of the real ones.
## docs/VERIFY.md lists the sources. The front faces +Z.

const RED := Color("e0242f")
const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const STONE := Color("e3cdbd")
const GRAY := Color("cfc5c2")
const LAVA := Color("5a4a5e")
const GOLD := Color("f0b83c")
const FLOWERS := [Color("f0508c"), Color("ffc53d"), Color("8b5cf6"), Color("ff7a3d"), Color("fff3d6")]

## The letters N, E, Z and A as outlines, 3.1 tall.
const LETTERS := [
	[Vector2(0, 0), Vector2(0.66, 0), Vector2(0.66, 1.9), Vector2(1.56, 0), Vector2(2.2, 0), Vector2(2.2, 3.1), Vector2(1.54, 3.1), Vector2(1.54, 1.25), Vector2(0.66, 3.1), Vector2(0, 3.1)],
	[Vector2(0, 0), Vector2(1.95, 0), Vector2(1.95, 0.62), Vector2(0.7, 0.62), Vector2(0.7, 1.26), Vector2(1.7, 1.26), Vector2(1.7, 1.86), Vector2(0.7, 1.86), Vector2(0.7, 2.48), Vector2(1.95, 2.48), Vector2(1.95, 3.1), Vector2(0, 3.1)],
	[Vector2(0, 0), Vector2(2.1, 0), Vector2(2.1, 0.62), Vector2(0.92, 0.62), Vector2(2.1, 2.5), Vector2(2.1, 3.1), Vector2(0.05, 3.1), Vector2(0.05, 2.48), Vector2(1.18, 2.48), Vector2(0, 0.6)],
	[Vector2(0, 0), Vector2(0.7, 0), Vector2(0.86, 0.66), Vector2(1.54, 0.66), Vector2(1.7, 0), Vector2(2.4, 0), Vector2(1.6, 3.1), Vector2(0.8, 3.1)],
]


## Coyote en Ayuno, 40 m tall: a round front and a wide back skirt, two drums that lock into
## each other for chest and neck, long jaws that touch at the tip, and two half-moon ears.
static func coyote(mesh: MeshBuilder, height: float) -> void:
	# Designed 42 units tall with forward toward -Z, then turned to face +Z.
	var turn := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * height / 42.0), Vector3.ZERO)
	mesh.transform = turn
	var bright := Color("ff4a42")
	var deep := Color("cc2038")
	var wine := Color("a81838")
	# Points are (forward, side) for flat rings.
	var ring := func(points: Array, y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p: Vector2 in points:
			out.append(Vector3(p.y, y, -p.x))
		return out
	# The back skirt spreads toward the ground, the front is a round column with a crease between.
	mesh.loft([ring.call([Vector2(0.5, 6.4), Vector2(-6.5, 7.2), Vector2(-11.0, 4.0), Vector2(-11.0, -4.0), Vector2(-6.5, -7.2), Vector2(0.5, -6.4)], 0.0),
			ring.call([Vector2(0.5, 4.8), Vector2(-4.6, 4.9), Vector2(-7.2, 2.6), Vector2(-7.2, -2.6), Vector2(-4.6, -4.9), Vector2(0.5, -4.8)], 12.0),
			ring.call([Vector2(0.5, 3.9), Vector2(-3.8, 3.8), Vector2(-5.6, 1.8), Vector2(-5.6, -1.8), Vector2(-3.8, -3.8), Vector2(0.5, -3.9)], 20.8)] as Array[PackedVector3Array],
			RED, false, true, [deep, RED, bright, RED, deep, wine] as Array[Color])
	var column: Array[PackedVector3Array] = []
	for level: Array in [[0.0, 7.4], [10.0, 6.3], [20.6, 5.5]]:
		var round_front := []
		for i in 13:
			var angle := lerpf(-1.95, 1.95, i / 12.0)
			round_front.append(Vector2(0.9 + cos(angle) * level[1], sin(angle) * level[1]))
		column.append(ring.call(round_front, level[0]))
	mesh.loft(column, RED)
	# A tall red grille over the service door, on the left side toward the back.
	var frame := func(u: float, v: float, out: float) -> Vector3:
		var low := Vector3(-7.05 - out, 0.3, 1.2).lerp(Vector3(-7.4 - out, 0.3, 6.2), u)
		var high := Vector3(-5.72 - out, 8.6, 0.9).lerp(Vector3(-5.75 - out, 8.6, 5.0), u)
		return low.lerp(high, v)
	mesh.quad(frame.call(0, 0, 0.1), frame.call(1, 0, 0.1), frame.call(1, 1, 0.1), frame.call(0, 1, 0.1), wine.darkened(0.35))
	for i in 8:
		mesh.ribbon(frame.call(i / 7.0, 0, 0.2), frame.call(i / 7.0, 1, 0.2), Vector3(0, 0, 0.17), RED)
	for i in 9:
		mesh.ribbon(frame.call(0, i / 8.0, 0.2), frame.call(1, i / 8.0, 0.2), Vector3(0, 0.17, 0), RED)
	# Chest and neck.
	_drum(mesh, Vector2(1.5, 25.6), 5.4, 4.7, 1.9, bright, RED, wine)
	_drum(mesh, Vector2(-2.0, 29.4), 4.9, 4.1, 1.5, RED, deep, wine)
	mesh.loft([_section(-5.4, 20.4, 27.6, 3.3), _section(-6.8, 22.6, 27.2, 2.6)] as Array[PackedVector3Array], RED, false, true, [deep, RED, deep, bright] as Array[Color])
	mesh.loft([_section(-5.5, 20.4, 27.6, 3.4), _section(0.0, 20.4, 27.6, 3.8)] as Array[PackedVector3Array], RED, false, false, [deep, wine, deep, RED] as Array[Color])
	# Lower jaw: a long trough that rises to the tip.
	var side_tints: Array[Color] = [RED, bright, RED, wine]
	mesh.loft([_section(-0.5, 28.2, 32.4, 3.7), _section(5.4, 27.9, 32.8, 3.6), _section(9.4, 29.7, 32.7, 3.2), _section(12.0, 30.9, 34.0, 2.9),
			_slanted(17.3, 33.1, 16.2, 35.7, 2.5)] as Array[PackedVector3Array], RED, false, true, side_tints)
	# Upper jaw, with a tooth that hangs into the gap.
	mesh.loft([_section(0.5, 33.6, 35.6, 3.8), _section(8.2, 34.7, 36.7, 3.2), _section(9.4, 33.5, 36.9, 3.1), _section(11.4, 35.3, 37.3, 2.9),
			_slanted(16.3, 35.8, 15.3, 38.3, 2.5)] as Array[PackedVector3Array], RED, false, true, [RED, bright, RED, deep] as Array[Color])
	# What is inside the mouth, dark so the zigzag reads from the street.
	mesh.loft([_section(1.0, 31.5, 34.2, 3.2), _section(6.6, 31.8, 34.6, 2.9), _section(8.9, 32.4, 33.4, 2.0)] as Array[PackedVector3Array], wine, false, false)
	# Teeth of the lower jaw.
	for i in 2:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * 2.75, 32.5 + i * 0.2, -(7.6 + i * 2.4))
			mesh.loft([PackedVector3Array([foot + Vector3(0, 0, 0.75), foot + Vector3(-side * 0.6, 0, 0), foot + Vector3(0, 0, -0.75)]),
					PackedVector3Array([foot + Vector3(0, 1.3, 0), foot + Vector3(0, 1.3, 0), foot + Vector3(0, 1.3, 0)])] as Array[PackedVector3Array], bright, false, false)
	# The skull: a bowl with a flat top.
	var bowl := [Vector2(3.8, 35.4), Vector2(-8.6, 35.9), Vector2(-8.9, 33.4), Vector2(-7.4, 31.0), Vector2(-4.8, 29.6), Vector2(-1.4, 29.4), Vector2(2.4, 31.0), Vector2(4.4, 33.4)]
	var skull: Array[PackedVector3Array] = []
	for step: Array in [[-3.4, 0.62], [-4.3, 1.0], [4.3, 1.0], [3.4, 0.62]]:
		var row := PackedVector3Array()
		for p: Vector2 in bowl:
			var q := Vector2(-2.6, 33.6).lerp(p, step[1])
			row.append(Vector3(step[0], q.y, -q.x))
		skull.append(row)
	mesh.loft(skull, RED, false, true, [bright, RED, deep, deep, wine, deep, RED, RED] as Array[Color])
	# Eyes are only a fold in the steel.
	for side: float in [-1.0, 1.0]:
		mesh.triangle(Vector3(side * 4.36, 34.6, -2.6), Vector3(side * 4.36, 34.6 - maxf(side, 0.0) * 1.3, 0.6 if side > 0 else 0.6), Vector3(side * 4.36, 34.6 - maxf(-side, 0.0) * 1.3, 0.6), wine)
		# Ears: two half discs that meet at the front edge, with a curved back.
		mesh.transform = turn * Transform3D(Basis(Vector3.UP, side * -0.5) * Basis(Vector3.BACK, side * -0.22) * Basis(Vector3.RIGHT, 0.16), Vector3(side * 3.0, 36.6, 2.6))
		var ear: Array[PackedVector3Array] = []
		for i in 11:
			var angle := PI * i / 10
			var reach := sin(angle) * 5.6
			var y := cos(angle) * 5.6
			ear.append(PackedVector3Array([Vector3(0, y, 0), Vector3(-reach * 0.62, y, reach * 0.8), Vector3(0, y, reach * 1.02), Vector3(reach * 0.62, y, reach * 0.8)]))
		mesh.loft(ear, RED, false, true, [bright, deep, wine, RED] as Array[Color])
		mesh.transform = turn
	mesh.transform = Transform3D.IDENTITY


## A cross section of a beam: bottom and top at one place forward, and half the width.
static func _section(forward: float, low: float, high: float, half: float) -> PackedVector3Array:
	return _slanted(forward, low, forward, high, half)


static func _slanted(low_forward: float, low: float, high_forward: float, high: float, half: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(half, low, -low_forward), Vector3(half * 0.92, high, -high_forward),
			Vector3(-half * 0.92, high, -high_forward), Vector3(-half, low, -low_forward)])


## A wheel that lies across the body. Its sides fold inward to the middle.
static func _drum(mesh: MeshBuilder, center: Vector2, radius: float, half: float, dent: float, rim: Color, face: Color, fold: Color) -> void:
	var count := 18
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in count:
		var p := center + Vector2.from_angle(TAU * i / count) * radius
		left.append(Vector3(-half, p.y, -p.x))
		right.append(Vector3(half, p.y, -p.x))
	var middle := Vector3(0, center.y, -center.x)
	for i in count:
		var j := (i + 1) % count
		var a := (left[i] - middle) * Vector3(0, 1, 1) / radius
		var b := (left[j] - middle) * Vector3(0, 1, 1) / radius
		mesh.quad_smooth([right[j], right[i], left[i], left[j]], [b, a, a, b], rim)
		var tint: Color = [face, fold, face.lerp(rim, 0.6)][(i / 3) % 3]
		mesh.triangle(middle + Vector3(half - dent, 0, 0), right[i], right[j], tint)
		mesh.triangle(middle - Vector3(half - dent, 0, 0), left[j], left[i], tint)
	var rows: Array[PackedVector3Array] = [left, right]
	var normals: Array[PackedVector3Array] = []
	for row in 2:
		var out := PackedVector3Array()
		for point in rows[row]:
			out.append(((point - middle) * Vector3(0, 1, 1) / radius + Vector3.RIGHT * (0.6 if row == 1 else -0.6)).normalized())
		normals.append(out)
	mesh.hull_rings(rows, normals)


## The garden of the roundabout: clipped yellow bushes around the foot of the Coyote.
static func coyote_garden(mesh: MeshBuilder) -> void:
	for i in 14:
		var angle := TAU * (i + 0.5) / 14
		# The path to the statue stays open.
		if i == 3:
			continue
		var at := Vector3(cos(angle) * 11.6, 0, sin(angle) * 12.0)
		var size := 1.0 + (i % 3) * 0.3
		mesh.ball(at + Vector3(0, size * 0.55, 0), Vector3(1.0, 1.1, 1.0) * size, [Color("c8d63a"), Color("e2d23c"), Color("7cb844")][i % 3], 7, 5)


# People in bronze ---------------------------------------------------------------

## A bent tube through points, with a radius at each one: arms, legs, cords.
static func _limb(mesh: MeshBuilder, points: Array[Vector3], radii: Array[float], color: Color, sides := 7) -> void:
	sides = mini(sides, mesh.max_sides)
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.8 else Vector3.UP).normalized()
		var other := along.cross(side)
		var ring := PackedVector3Array()
		for k in sides:
			var angle := TAU * k / sides
			ring.append(points[i] + (side * cos(angle) + other * sin(angle)) * radii[i])
		rings.append(ring)
	mesh.loft(rings, color, true)


## Oval rings from the ground up as (height, half width, half depth, forward). "folds" makes
## pleats like in heavy cloth.
static func _body(mesh: MeshBuilder, rows: Array, color: Color, sides := 12, folds := 0.0) -> void:
	sides = mini(sides, mesh.max_sides + 2)
	var rings: Array[PackedVector3Array] = []
	for row: Array in rows:
		var ring := PackedVector3Array()
		for k in sides:
			var angle := TAU * k / sides
			var pleat := 1.0 + (folds if k % 2 == 0 else -folds)
			ring.append(Vector3(cos(angle) * row[1] * pleat, row[0], sin(angle) * row[2] * pleat + row[3]))
		rings.append(ring)
	mesh.loft(rings, color, folds == 0.0)


## A cloak that hangs from the shoulders and is open in front, as (height, radius, opening).
static func _cloak(mesh: MeshBuilder, rows: Array, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var count := 13
	for row: Array in rows:
		var ring := PackedVector3Array()
		for pass_in in 2:
			for i in count:
				var t := i / float(count - 1)
				if pass_in == 1:
					t = 1.0 - t
				var angle := PI / 2 + lerpf(row[2], TAU - row[2], t)
				var wave := 1.0 + (0.07 if roundi(t * (count - 1)) % 2 == 0 else -0.05) * float(row[3])
				var reach: float = (row[1] - pass_in * 0.07) * wave
				ring.append(Vector3(cos(angle) * reach, row[0], sin(angle) * reach * 0.72))
		rings.append(ring)
	mesh.loft(rings, color)


static func _head(mesh: MeshBuilder, at: Vector3, skin: Color, hair: Color, lips := hair) -> void:
	_limb(mesh, [at + Vector3(0, -0.42, -0.04), at + Vector3(0, -0.15, 0)] as Array[Vector3], [0.13, 0.12] as Array[float], skin)
	mesh.ball(at, Vector3(0.4, 0.54, 0.46), skin, 10, 7)
	mesh.ball(at + Vector3(0, -0.13, 0.07), Vector3(0.3, 0.26, 0.34), skin, 8, 5, false)
	mesh.loft([PackedVector3Array([at + Vector3(-0.06, -0.07, 0.2), at + Vector3(0.06, -0.07, 0.2), at + Vector3(0, -0.06, 0.32)]),
			PackedVector3Array([at + Vector3(-0.025, 0.1, 0.2), at + Vector3(0.025, 0.1, 0.2), at + Vector3(0, 0.1, 0.235)])] as Array[PackedVector3Array], skin, false, false)
	mesh.box(at + Vector3(0, 0.1, 0.21), Vector3(0.3, 0.045, 0.06), hair)
	mesh.box(at + Vector3(0, -0.13, 0.235), Vector3(0.13, 0.03, 0.05), lips)
	for side: float in [-1.0, 1.0]:
		mesh.box(at + Vector3(side * 0.085, 0.045, 0.215), Vector3(0.07, 0.04, 0.03), DARK)
		mesh.ball(at + Vector3(side * 0.2, 0.0, 0.0), Vector3(0.07, 0.15, 0.1), skin, 6, 4, false)
	mesh.ball(at + Vector3(0, 0.09, -0.06), Vector3(0.45, 0.46, 0.46), hair, 10, 6)


static func _foot(mesh: MeshBuilder, at: Vector3, color: Color) -> void:
	mesh.loft([PackedVector3Array([at + Vector3(-0.11, 0, -0.14), at + Vector3(0.11, 0, -0.14), at + Vector3(0.09, 0.16, -0.12), at + Vector3(-0.09, 0.16, -0.12)]),
			PackedVector3Array([at + Vector3(-0.13, 0, 0.28), at + Vector3(0.13, 0, 0.28), at + Vector3(0.1, 0.06, 0.28), at + Vector3(-0.1, 0.06, 0.28)])] as Array[PackedVector3Array], color)


## Nezahualcóyotl beside the Coyote: he stands on a white pedestal in a long cloak that is
## open in front, one arm out over the avenue and the other hand low, holding the cloak.
static func poet_king(mesh: MeshBuilder) -> void:
	var bronze := Color("6b6350")
	var shade := Color("4a4540")
	var light := Color("8a7f63")
	mesh.loft([_square(0, 0, 1.25), _square(0, 0.3, 1.2), _square(0, 0.32, 0.95), _square(0, 0.6, 0.85), _square(0, 2.3, 0.75)] as Array[PackedVector3Array], CREAM)
	mesh.box(Vector3(0, 2.42, 0), Vector3(2.1, 0.26, 2.1), Color("a8405a"), true)
	mesh.box(Vector3(0, 1.5, 0.83), Vector3(0.9, 0.6, 0.06), GOLD)
	for i in 3:
		mesh.box(Vector3(0, 1.32 + i * 0.17, 0.87), Vector3(0.68 - i * 0.1, 0.045, 0.02), shade)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8
		mesh.ball(Vector3(cos(angle) * 1.95, 0.22, sin(angle) * 1.95), Vector3(0.95, 0.8, 0.95), Color("4fa85a") if i % 2 == 0 else FLOWERS[i / 2], 6, 4, false)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(0, 2.55, 0))
	# Legs, one a step ahead.
	for side: float in [-1.0, 1.0]:
		var ahead := 0.16 if side < 0 else -0.06
		_limb(mesh, [Vector3(side * 0.15, 1.35, 0), Vector3(side * 0.18, 0.78, ahead * 0.9 + 0.05), Vector3(side * 0.17, 0.1, ahead)] as Array[Vector3], [0.19, 0.13, 0.085] as Array[float], light)
		_foot(mesh, Vector3(side * 0.18, 0, ahead + 0.02), shade)
		mesh.cylinder(Vector3(side * 0.18, 0.28, ahead * 0.95), Vector3(side * 0.18, 0.46, ahead * 0.95 + 0.02), 0.125, 7, shade)
	# Loincloth with a long front knot.
	_body(mesh, [[1.12, 0.33, 0.25, 0], [1.45, 0.3, 0.22, 0]], shade, 10)
	mesh.box(Vector3(0, 1.02, 0.25), Vector3(0.24, 0.62, 0.06), bronze, true)
	_body(mesh, [[1.4, 0.29, 0.2, 0], [1.75, 0.32, 0.22, 0.02], [2.05, 0.42, 0.25, 0.02], [2.25, 0.36, 0.19, 0], [2.34, 0.14, 0.12, 0]], light)
	# Collar of round beads.
	for i in 7:
		var angle := lerpf(0.25, PI - 0.25, i / 6.0)
		mesh.ball(Vector3(cos(angle) * 0.26, 2.2 - sin(angle) * 0.12, 0.1 + sin(angle) * 0.17), Vector3(0.1, 0.1, 0.08), GOLD, 6, 4, false)
	_cloak(mesh, [[0.16, 0.72, 0.75, 1.0], [0.9, 0.6, 0.8, 1.0], [1.7, 0.53, 0.85, 0.7], [2.2, 0.47, 0.75, 0.2], [2.34, 0.26, 0.5, 0.0]], bronze)
	mesh.ball(Vector3(-0.2, 2.2, 0.24), Vector3(0.2, 0.2, 0.14), GOLD, 8, 5)
	# Right arm out, open hand.
	_limb(mesh, [Vector3(-0.38, 2.12, 0.02), Vector3(-0.8, 1.98, 0.22), Vector3(-1.18, 2.22, 0.48)] as Array[Vector3], [0.15, 0.115, 0.075] as Array[float], light)
	mesh.ball(Vector3(-1.24, 2.27, 0.53), Vector3(0.14, 0.17, 0.12), light, 6, 4)
	for i in 4:
		_limb(mesh, [Vector3(-1.26, 2.32, 0.52 + i * 0.035), Vector3(-1.36 - i * 0.015, 2.47 - i * 0.03, 0.55 + i * 0.05)] as Array[Vector3], [0.03, 0.022] as Array[float], light, 4)
	# Left arm down and a little back, with a fold of the cloak in the hand.
	_limb(mesh, [Vector3(0.38, 2.12, 0.02), Vector3(0.66, 1.72, 0.06), Vector3(0.8, 1.34, 0.3)] as Array[Vector3], [0.15, 0.115, 0.08] as Array[float], light)
	mesh.ball(Vector3(0.82, 1.27, 0.34), Vector3(0.17, 0.2, 0.18), light, 6, 4)
	_limb(mesh, [Vector3(0.8, 1.3, 0.34), Vector3(0.74, 0.85, 0.2), Vector3(0.66, 0.3, 0.08)] as Array[Vector3], [0.07, 0.13, 0.17] as Array[float], bronze, 6)
	_head(mesh, Vector3(0, 2.72, 0.05), light, shade)
	mesh.cylinder(Vector3(0, 2.8, 0.0), Vector3(0, 2.89, -0.01), 0.245, 10, GOLD, 0.24)
	mesh.transform = Transform3D.IDENTITY


static func _square(x: float, y: float, half: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(x - half, y, half), Vector3(x + half, y, half), Vector3(x + half, y, -half), Vector3(x - half, y, -half)])


## Nezahualcóyotl on the plaza, as he looks since the works of 2024: brown skin and green
## cloth, a tall pointed crown, a sheet of amate paper on one arm and a pen in the other hand.
## He stands in the middle of a round fountain of dark stone.
static func fountain(mesh: MeshBuilder) -> void:
	var skin := Color("a8693f")
	var cloth := Color("4fae92")
	var light := Color("7fd0b0")
	var dark := Color("2f7a6c")
	var stone := Color("5d6472")
	var pale := Color("8b93a3")
	var foam := Color("f2fdff")
	var water := Color("7fd4ee")
	# Two rings of dark stone with water between them, and planters outside.
	mesh.lathe(Vector3.ZERO, [Vector2(6.6, 0), Vector2(6.6, 0.55), Vector2(6.0, 0.55), Vector2(6.0, 0.3)] as Array[Vector2], 24, stone)
	mesh.lathe(Vector3.ZERO, [Vector2(6.62, 0.55), Vector2(5.98, 0.56)] as Array[Vector2], 24, pale, false)
	mesh.lathe(Vector3.ZERO, [Vector2(6.0, 0.3), Vector2(0.0, 0.31)] as Array[Vector2], 24, water, false)
	mesh.lathe(Vector3.ZERO, [Vector2(4.3, 0.3), Vector2(4.3, 0.95), Vector2(3.8, 0.95), Vector2(3.8, 0.7)] as Array[Vector2], 20, stone)
	mesh.lathe(Vector3.ZERO, [Vector2(4.32, 0.95), Vector2(3.78, 0.96)] as Array[Vector2], 20, pale, false)
	mesh.lathe(Vector3.ZERO, [Vector2(3.8, 0.7), Vector2(0.0, 0.71)] as Array[Vector2], 20, water.lightened(0.25), false)
	mesh.loft([_square(0, 0.6, 1.45), _square(0, 1.15, 1.45), _square(0, 1.2, 1.12), _square(0, 3.1, 1.02), _square(0, 3.15, 1.3), _square(0, 3.42, 1.3)] as Array[PackedVector3Array], stone)
	mesh.box(Vector3(0, 2.25, 1.08), Vector3(1.0, 1.1, 0.08), DARK)
	for i in 5:
		mesh.box(Vector3(0, 2.62 - i * 0.18, 1.13), Vector3(0.7 - (i % 2) * 0.2, 0.05, 0.02), GOLD)
	var place := Transform3D(Basis.from_scale(Vector3.ONE * 1.55), Vector3(0, 3.42, 0))
	mesh.transform = place
	# Bare legs with bands under the knee, one a step ahead.
	for side: float in [-1.0, 1.0]:
		var ahead := 0.14 if side > 0 else -0.04
		_limb(mesh, [Vector3(side * 0.15, 1.35, 0), Vector3(side * 0.19, 0.76, ahead * 0.8 + 0.04), Vector3(side * 0.2, 0.52, ahead * 0.8), Vector3(side * 0.2, 0.1, ahead)] as Array[Vector3], [0.2, 0.14, 0.13, 0.085] as Array[float], skin, 8)
		_foot(mesh, Vector3(side * 0.2, 0, ahead + 0.02), skin.darkened(0.15))
		mesh.cylinder(Vector3(side * 0.2, 0.5, ahead * 0.85), Vector3(side * 0.195, 0.66, ahead * 0.8 + 0.02), 0.165, 8, light)
		mesh.cylinder(Vector3(side * 0.2, 0.1, ahead), Vector3(side * 0.2, 0.18, ahead), 0.12, 7, cloth)
	# Loincloth, wrapped in folds, with a long pointed front.
	_body(mesh, [[1.08, 0.32, 0.25, 0.0], [1.3, 0.34, 0.26, 0.0], [1.52, 0.29, 0.21, 0.0]], cloth, 12, 0.05)
	mesh.cutout(PackedVector2Array([Vector2(-0.15, 1.42), Vector2(0.15, 1.42), Vector2(0.17, 0.92), Vector2(0.0, 0.62), Vector2(-0.17, 0.92)]), 0.3, 0.05, light, cloth)
	mesh.box(Vector3(0, 1.14, 0.34), Vector3(0.2, 0.04, 0.02), dark)
	mesh.box(Vector3(0, 1.0, 0.34), Vector3(0.2, 0.04, 0.02), dark)
	# Bare chest.
	_body(mesh, [[1.48, 0.28, 0.19, 0], [1.76, 0.31, 0.22, 0.02], [2.05, 0.43, 0.26, 0.02], [2.25, 0.37, 0.19, 0], [2.36, 0.14, 0.12, 0]], skin)
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.17, 2.03, 0.18), Vector3(0.3, 0.22, 0.17), skin.lightened(0.1), 8, 5, false)
	# The cape covers the back, is tied on one shoulder, and swings out at the hem.
	mesh.loft([PackedVector3Array([Vector3(-0.42, 0.06, -0.1), Vector3(-0.3, 0.04, -0.42), Vector3(0.1, 0.04, -0.5), Vector3(0.55, 0.04, -0.4), Vector3(0.6, 0.06, -0.05), Vector3(0.1, 0.06, -0.28)]),
			PackedVector3Array([Vector3(-0.5, 0.95, -0.06), Vector3(-0.36, 0.95, -0.4), Vector3(0.1, 0.95, -0.46), Vector3(0.74, 1.1, -0.36), Vector3(0.84, 1.15, 0.08), Vector3(0.12, 0.95, -0.24)]),
			PackedVector3Array([Vector3(-0.52, 1.75, -0.02), Vector3(-0.36, 1.75, -0.32), Vector3(0.1, 1.75, -0.36), Vector3(0.62, 1.75, -0.28), Vector3(0.7, 1.75, 0.02), Vector3(0.1, 1.75, -0.18)]),
			PackedVector3Array([Vector3(-0.42, 2.3, 0.04), Vector3(-0.3, 2.36, -0.22), Vector3(0.0, 2.4, -0.26), Vector3(0.34, 2.36, -0.2), Vector3(0.46, 2.3, 0.06), Vector3(0.0, 2.32, -0.08)])] as Array[PackedVector3Array], cloth)
	_limb(mesh, [Vector3(-0.42, 2.27, 0.04), Vector3(-0.2, 2.2, 0.22), Vector3(0.1, 2.2, 0.25), Vector3(0.36, 2.32, 0.08)] as Array[Vector3], [0.08, 0.075, 0.08, 0.1] as Array[float], light, 6)
	_limb(mesh, [Vector3(0.32, 2.3, 0.14), Vector3(0.22, 1.98, 0.28), Vector3(0.06, 1.72, 0.27)] as Array[Vector3], [0.1, 0.1, 0.07] as Array[float], light, 6)
	mesh.ball(Vector3(0.33, 2.3, 0.16), Vector3(0.2, 0.2, 0.16), GOLD, 8, 5)
	# His left arm carries the paper, his right hand holds the pen over it.
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(side * 0.49, 1.98, 0.02), Vector3(side * 0.52, 1.84, 0.04), 0.165, 8, light)
	_limb(mesh, [Vector3(0.42, 2.16, 0.0), Vector3(0.58, 1.7, 0.08), Vector3(0.18, 1.6, 0.46)] as Array[Vector3], [0.16, 0.125, 0.08] as Array[float], skin, 8)
	_limb(mesh, [Vector3(-0.42, 2.16, 0.0), Vector3(-0.58, 1.74, 0.14), Vector3(-0.2, 1.86, 0.48)] as Array[Vector3], [0.16, 0.125, 0.08] as Array[float], skin, 8)
	mesh.ball(Vector3(0.12, 1.6, 0.5), Vector3(0.18, 0.14, 0.15), skin, 6, 4)
	mesh.ball(Vector3(-0.14, 1.87, 0.52), Vector3(0.17, 0.15, 0.15), skin, 6, 4)
	mesh.loft([PackedVector3Array([Vector3(-0.42, 1.3, 0.6), Vector3(-0.42, 1.3, 0.56), Vector3(0.0, 1.36, 0.62), Vector3(0.0, 1.36, 0.66)]),
			PackedVector3Array([Vector3(-0.4, 1.66, 0.62), Vector3(-0.4, 1.66, 0.57), Vector3(0.02, 1.7, 0.62), Vector3(0.02, 1.7, 0.67)]),
			PackedVector3Array([Vector3(-0.32, 1.74, 0.36), Vector3(-0.32, 1.7, 0.34), Vector3(0.12, 1.72, 0.36), Vector3(0.12, 1.77, 0.38)])] as Array[PackedVector3Array], light)
	for i in 3:
		mesh.box(Vector3(-0.3 + i * 0.11, 1.46 + i * 0.015, 0.655), Vector3(0.06, 0.2, 0.02), dark)
	_limb(mesh, [Vector3(-0.08, 1.76, 0.6), Vector3(-0.22, 2.02, 0.56), Vector3(-0.46, 2.14, 0.5)] as Array[Vector3], [0.014, 0.05, 0.01] as Array[float], light, 5)
	# Head up, a short beard, big earrings, and the tall crown with a knot behind.
	var head := Vector3(0, 2.76, 0.05)
	_head(mesh, head, skin, dark)
	mesh.lathe(head + Vector3(0, -0.36, 0.17), [Vector2(0.0, 0.0), Vector2(0.06, 0.06), Vector2(0.09, 0.16)] as Array[Vector2], 6, dark, false)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(head + Vector3(side * 0.21, -0.1, 0.03), head + Vector3(side * 0.27, -0.1, 0.03), 0.075, 8, light)
	mesh.cylinder(head + Vector3(0, 0.08, 0.0), head + Vector3(0, 0.18, -0.01), 0.255, 10, GOLD, 0.25)
	mesh.loft([PackedVector3Array([head + Vector3(-0.23, 0.16, 0.14), head + Vector3(0.23, 0.16, 0.14), head + Vector3(0.23, 0.16, -0.16), head + Vector3(-0.23, 0.16, -0.16)]),
			PackedVector3Array([head + Vector3(-0.19, 0.42, 0.15), head + Vector3(0.19, 0.42, 0.15), head + Vector3(0.19, 0.42, -0.1), head + Vector3(-0.19, 0.42, -0.1)]),
			PackedVector3Array([head + Vector3(-0.02, 0.72, 0.1), head + Vector3(0.02, 0.72, 0.1), head + Vector3(0.02, 0.7, 0.0), head + Vector3(-0.02, 0.7, 0.0)])] as Array[PackedVector3Array], cloth, false, true, [light, cloth, dark, cloth] as Array[Color])
	mesh.ball(head + Vector3(0, 0.33, 0.17), Vector3(0.13, 0.15, 0.06), GOLD, 7, 4, false)
	for i in 3:
		mesh.ball(head + Vector3(0.05 * (i - 1), 0.12 - i * 0.12, -0.27), Vector3(0.2, 0.16, 0.16), light, 6, 4)
	mesh.transform = Transform3D.IDENTITY
	# Water that jumps straight up and falls apart.
	for i in 10:
		var angle := TAU * (i + 0.5) / 10
		var at := Vector3(cos(angle) * 5.1, 0.3, sin(angle) * 5.1)
		var tall := 2.6 if i % 2 == 0 else 1.7
		mesh.lathe(at, [Vector2(0.09, 0.0), Vector2(0.12, tall * 0.55), Vector2(0.2, tall * 0.85), Vector2(0.0, tall)] as Array[Vector2], 5, foam, false)
		for k in 2:
			var spin := PI * k + angle
			mesh.ball(at + Vector3(cos(spin) * 0.26, tall * (0.55 + 0.25 * k), sin(spin) * 0.26), Vector3(0.11, 0.17, 0.11), water.lightened(0.5), 4, 3, false)
		mesh.lathe(at, [Vector2(0.5, 0.02), Vector2(0.3, 0.14), Vector2(0.0, 0.2)] as Array[Vector2], 6, foam, false)
	for i in 12:
		var angle := TAU * (i + 0.5) / 12
		# The way to the plaque stays open.
		if i in [2, 3]:
			continue
		mesh.ball(Vector3(cos(angle) * 7.6, 0.35, sin(angle) * 7.6), Vector3(1.5, 1.0, 1.5), FLOWERS[i % 5] if i % 3 == 0 else [Color("3f9a6b"), Color("8fc74e")][i % 2], 6, 4, false)


## Cuauhtémoc rests on a carved stone block on the plaza: spear in the raised hand, a round
## shield with an eagle at his side, and an eagle helmet with feathers that sweep back.
static func cuauhtemoc(mesh: MeshBuilder) -> void:
	_seated_king(mesh, false)


## Cuitláhuac sits next to him in the same way, as a jaguar warrior: his staff is on the other
## side, and he wears the skin with fur at the shoulders and wrists.
static func cuitlahuac(mesh: MeshBuilder) -> void:
	_seated_king(mesh, true)


static func _seated_king(mesh: MeshBuilder, jaguar: bool) -> void:
	var bronze := Color("66648a")
	var light := Color("8583a8")
	var shade := Color("45435e")
	mesh.loft([_square(0, 0, 3.0), _square(0, 0.22, 2.95), _square(0, 0.24, 2.6), _square(0, 0.62, 2.55)] as Array[PackedVector3Array], GRAY)
	var k := 1.75
	var place := Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(0, 0.62, -0.3))
	mesh.transform = place
	# The block narrows toward the seat and has a snake and glyphs on its sides.
	mesh.loft([PackedVector3Array([Vector3(-0.72, 0, 0.42), Vector3(0.72, 0, 0.42), Vector3(0.72, 0, -0.85), Vector3(-0.72, 0, -0.85)]),
			PackedVector3Array([Vector3(-0.58, 1.45, 0.34), Vector3(0.58, 1.45, 0.34), Vector3(0.58, 1.45, -0.72), Vector3(-0.58, 1.45, -0.72)])] as Array[PackedVector3Array], Color("8a8794"))
	for side: float in [-1.0, 1.0]:
		var line := func(z: float, y: float) -> Vector3: return Vector3(side * (0.735 - y * 0.098), y, z)
		_limb(mesh, [line.call(0.12, 1.24), line.call(-0.5, 1.24), line.call(-0.58, 1.1), line.call(-0.5, 0.98), line.call(0.05, 0.98), line.call(0.13, 0.85), line.call(0.05, 0.72), line.call(-0.55, 0.72)] as Array[Vector3],
				[0.035, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.02] as Array[float], light, 5)
		mesh.ball(line.call(0.18, 1.24), Vector3(0.08, 0.14, 0.2), light, 6, 4, false)
		for z: float in [-0.5, -0.08]:
			mesh.box(line.call(z, 0.34), Vector3(0.06, 0.32, 0.3), light)
			mesh.box((line.call(z, 0.34) as Vector3) + Vector3(side * 0.03, 0, 0), Vector3(0.04, 0.16, 0.14), shade)
	# Legs: one foot flat, the other a little ahead. Bands under the knee.
	for side: float in [-1.0, 1.0]:
		var out := 0.12 if side > 0 else 0.0
		var hip := Vector3(side * 0.2, 1.58, 0.05)
		var knee := Vector3(side * (0.34 + out), 1.6 + out * 0.6, 0.78 + out * 0.6)
		var heel := Vector3(side * (0.32 + out), 0.12, 0.72 - out)
		_limb(mesh, [hip, hip.lerp(knee, 0.5) + Vector3(0, 0.05, 0), knee, knee.lerp(heel, 0.3) + Vector3(0, 0, -0.05), heel] as Array[Vector3], [0.22, 0.22, 0.16, 0.16, 0.09] as Array[float], bronze, 8)
		var shin := knee.lerp(heel, 0.34)
		mesh.cylinder(shin + Vector3(0, 0.14, -0.03), shin + Vector3(0, 0.02, -0.03), 0.185, 8, light)
		mesh.cylinder(shin + Vector3(0, -0.05, -0.03), shin + Vector3(0, -0.12, -0.02), 0.18, 8, light)
		_foot(mesh, heel + Vector3(0, -0.12, 0.02), shade)
	# Loincloth between the legs.
	mesh.loft([PackedVector3Array([Vector3(-0.17, 1.66, 0.42), Vector3(0.17, 1.66, 0.42), Vector3(0.17, 1.6, 0.36), Vector3(-0.17, 1.6, 0.36)]),
			PackedVector3Array([Vector3(-0.21, 0.72, 0.56), Vector3(0.21, 0.72, 0.56), Vector3(0.21, 0.72, 0.48), Vector3(-0.21, 0.72, 0.48)])] as Array[PackedVector3Array], shade)
	# Strong chest, leaning back a little.
	_body(mesh, [[1.45, 0.34, 0.27, 0.0], [1.75, 0.3, 0.22, -0.02], [2.05, 0.38, 0.27, -0.03], [2.35, 0.5, 0.3, -0.05], [2.55, 0.42, 0.22, -0.07], [2.66, 0.16, 0.14, -0.07]], bronze)
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.19, 2.3, 0.17), Vector3(0.36, 0.26, 0.2), light, 8, 5, false)
		for i in 2:
			mesh.ball(Vector3(side * 0.09, 2.02 - i * 0.17, 0.2 - i * 0.02), Vector3(0.17, 0.14, 0.1), light, 6, 4, false)
	# Cape behind, tied at the neck.
	mesh.loft([PackedVector3Array([Vector3(-0.72, 0.35, -0.98), Vector3(0, 0.35, -1.12), Vector3(0.72, 0.35, -0.98), Vector3(0.66, 0.35, -0.86), Vector3(-0.66, 0.35, -0.86)]),
			PackedVector3Array([Vector3(-0.64, 1.6, -0.74), Vector3(0, 1.6, -0.86), Vector3(0.64, 1.6, -0.74), Vector3(0.58, 1.6, -0.5), Vector3(-0.58, 1.6, -0.5)]),
			PackedVector3Array([Vector3(-0.5, 2.6, -0.24), Vector3(0, 2.66, -0.36), Vector3(0.5, 2.6, -0.24), Vector3(0.4, 2.62, 0.02), Vector3(-0.4, 2.62, 0.02)])] as Array[PackedVector3Array], shade)
	_limb(mesh, [Vector3(-0.44, 2.58, -0.05), Vector3(-0.2, 2.5, 0.2), Vector3(0.1, 2.52, 0.2), Vector3(0.44, 2.6, -0.05)] as Array[Vector3], [0.08, 0.08, 0.08, 0.08] as Array[float], shade, 6)
	if jaguar:
		_jaguar_parts(mesh, place, bronze, light, shade)
		return
	# Right arm up on the spear, with a wrist guard.
	_limb(mesh, [Vector3(-0.46, 2.42, -0.04), Vector3(-0.86, 2.22, 0.12), Vector3(-0.98, 2.86, 0.3)] as Array[Vector3], [0.18, 0.14, 0.09] as Array[float], bronze, 8)
	mesh.cylinder(Vector3(-0.945, 2.62, 0.235), Vector3(-0.965, 2.78, 0.28), 0.13, 8, light)
	mesh.ball(Vector3(-0.99, 2.95, 0.32), Vector3(0.22, 0.22, 0.24), bronze, 7, 5)
	mesh.cylinder(Vector3(-0.99, 0.02, 0.34), Vector3(-0.99, 3.75, 0.34), 0.05, 6, shade, 0.05, shade, true)
	# The spear head has blades of stone along both edges.
	mesh.cutout(PackedVector2Array([Vector2(-1.05, 3.6), Vector2(-0.93, 3.6), Vector2(-0.84, 3.72), Vector2(-0.92, 3.8), Vector2(-0.83, 3.92), Vector2(-0.91, 4.0), Vector2(-0.84, 4.12), Vector2(-0.92, 4.2),
			Vector2(-0.99, 4.55), Vector2(-1.06, 4.2), Vector2(-1.14, 4.12), Vector2(-1.07, 4.0), Vector2(-1.15, 3.92), Vector2(-1.06, 3.8), Vector2(-1.14, 3.72)]), 0.34, 0.1, light, shade)
	# Left arm down to the shield, which leans on the block.
	_limb(mesh, [Vector3(0.46, 2.42, -0.04), Vector3(0.78, 1.95, -0.02), Vector3(0.98, 1.5, 0.22)] as Array[Vector3], [0.18, 0.14, 0.09] as Array[float], bronze, 8)
	mesh.ball(Vector3(1.0, 1.44, 0.26), Vector3(0.22, 0.2, 0.24), bronze, 7, 5)
	mesh.transform = place * Transform3D(Basis(Vector3.UP, 1.25) * Basis(Vector3.RIGHT, -0.2), Vector3(1.06, 0.78, 0.12))
	_shield(mesh, bronze, light, shade)
	# The eagle on it: body, spread wings and tail.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var angle := 0.15 + i * 0.3
			var tip := Vector2(cos(angle) * side, sin(angle)) * 0.6
			var root := Vector2(side * 0.1, 0.02 + i * 0.03)
			var across := (tip - root).orthogonal().normalized() * 0.055
			mesh.cutout(PackedVector2Array([root - across, tip - across, tip * 1.08, tip + across, root + across]), 0.07, 0.05, light, shade, false)
		mesh.cutout(PackedVector2Array([Vector2(side * 0.02, -0.18), Vector2(side * 0.12, -0.2), Vector2(side * 0.3, -0.52), Vector2(side * 0.1, -0.58)]), 0.07, 0.05, light, shade, false)
	mesh.ball(Vector3(0, 0.0, 0.07), Vector3(0.26, 0.44, 0.12), light, 8, 5, false)
	mesh.ball(Vector3(0.03, 0.3, 0.08), Vector3(0.17, 0.17, 0.12), light, 7, 4, false)
	mesh.transform = place
	# Head up, inside the open beak of an eagle.
	var head := Vector3(0, 3.02, 0.0)
	_head(mesh, head, light, shade)
	mesh.ball(head + Vector3(0, 0.14, -0.07), Vector3(0.6, 0.56, 0.62), bronze, 10, 6)
	var beak: Array[PackedVector3Array] = []
	for row: Array in [[0.16, 0.24, 0.56, 0.1], [0.15, 0.4, 0.55, 0.36], [0.11, 0.38, 0.48, 0.56], [0.07, 0.26, 0.38, 0.68], [0.02, 0.08, 0.14, 0.7]]:
		beak.append(PackedVector3Array([head + Vector3(-row[0], row[1], row[3]), head + Vector3(row[0], row[1], row[3]), head + Vector3(row[0] * 0.5, row[2], row[3]), head + Vector3(-row[0] * 0.5, row[2], row[3])]))
	mesh.loft(beak, light)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(head + Vector3(side * 0.2, 0.3, 0.1), head + Vector3(side * 0.29, 0.31, 0.12), 0.12, 9, light)
		mesh.ball(head + Vector3(side * 0.29, 0.31, 0.12), Vector3(0.06, 0.12, 0.12), GOLD, 6, 4, false)
		mesh.box(head + Vector3(side * 0.24, -0.12, 0.05), Vector3(0.08, 0.3, 0.2), bronze, true)
	for i in 9:
		var fan := (i - 4) / 4.0
		var from := head + Vector3(fan * 0.24, 0.24 - absf(fan) * 0.1, -0.24)
		_limb(mesh, [from, from + Vector3(fan * 0.35, 0.08 - absf(fan) * 0.2, -0.6), from + Vector3(fan * 0.6, -0.28 - absf(fan) * 0.35, -1.35)] as Array[Vector3], [0.05, 0.09, 0.02] as Array[float], [bronze, shade][i % 2], 5)
	mesh.transform = Transform3D.IDENTITY


static func _shield(mesh: MeshBuilder, bronze: Color, light: Color, shade: Color) -> void:
	mesh.cylinder(Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), 0.78, 18, shade, 0.74, bronze, true)
	var rim: Array[Vector3] = []
	var thick: Array[float] = []
	for i in 19:
		rim.append(Vector3(cos(TAU * i / 18) * 0.74, sin(TAU * i / 18) * 0.74, 0.05))
		thick.append(0.045)
	_limb(mesh, rim, thick, light, 5)


## What makes Cuitláhuac different from the neck up and at the arms.
static func _jaguar_parts(mesh: MeshBuilder, place: Transform3D, bronze: Color, light: Color, shade: Color) -> void:
	# His right arm rests on the shield, his left hand holds a tall staff.
	_limb(mesh, [Vector3(-0.46, 2.42, -0.04), Vector3(-0.82, 1.98, 0.0), Vector3(-0.94, 1.55, 0.3)] as Array[Vector3], [0.18, 0.14, 0.09] as Array[float], bronze, 8)
	mesh.ball(Vector3(-0.97, 1.48, 0.34), Vector3(0.24, 0.2, 0.24), bronze, 7, 5)
	_limb(mesh, [Vector3(0.46, 2.42, -0.04), Vector3(0.84, 1.98, 0.1), Vector3(0.98, 1.72, 0.62)] as Array[Vector3], [0.18, 0.14, 0.09] as Array[float], bronze, 8)
	mesh.ball(Vector3(1.0, 1.72, 0.72), Vector3(0.24, 0.24, 0.24), bronze, 7, 5)
	mesh.cylinder(Vector3(1.0, 0.02, 0.74), Vector3(1.0, 3.7, 0.74), 0.05, 6, shade, 0.05, shade, true)
	# Three crowns of spikes and a point on top.
	mesh.lathe(Vector3(1.0, 3.5, 0.74), [Vector2(0.06, 0), Vector2(0.12, 0.05), Vector2(0.12, 0.14), Vector2(0.07, 0.18), Vector2(0.08, 0.7), Vector2(0.0, 1.05)] as Array[Vector2], 7, light)
	for i in 3:
		for k in 5:
			var angle := TAU * (k + i * 0.5) / 5
			var out := Vector3(cos(angle), 0, sin(angle))
			mesh.cylinder(Vector3(1.0, 3.72 + i * 0.19, 0.74) + out * 0.05, Vector3(1.0, 3.8 + i * 0.19, 0.74) + out * (0.23 - i * 0.03), 0.055, 4, light, 0.0)
	# Fur at the wrists and shoulders.
	for side: float in [-1.0, 1.0]:
		var wrist := Vector3(-0.93, 1.62, 0.25) if side < 0 else Vector3(0.95, 1.76, 0.5)
		for i in 5:
			var angle := TAU * i / 5
			mesh.ball(wrist + Vector3(cos(angle) * 0.1, sin(angle) * 0.09, 0), Vector3(0.16, 0.2, 0.16), light, 5, 3, false)
			mesh.ball(Vector3(side * (0.36 + i * 0.05), 2.62 - i * 0.05, 0.13 - absf(i - 2) * 0.08), Vector3(0.18, 0.18, 0.18), light, 5, 3, false)
	mesh.transform = place * Transform3D(Basis(Vector3.UP, -1.0) * Basis(Vector3.RIGHT, -0.2), Vector3(-1.04, 0.78, 0.3))
	_shield(mesh, bronze, light, shade)
	# A tall plant with curls on the shield, as far as the photos show it.
	_limb(mesh, [Vector3(0, -0.55, 0.07), Vector3(0, 0.0, 0.08), Vector3(0, 0.5, 0.07)] as Array[Vector3], [0.09, 0.07, 0.03] as Array[float], light, 5)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var from := Vector3(0, -0.42 + i * 0.32, 0.08)
			_limb(mesh, [from, from + Vector3(side * 0.24, 0.06, 0), from + Vector3(side * 0.33, 0.2, 0), from + Vector3(side * 0.2, 0.27, 0), from + Vector3(side * 0.15, 0.17, 0)] as Array[Vector3],
					[0.05, 0.05, 0.045, 0.035, 0.02] as Array[float], light, 4)
	mesh.transform = place
	# He looks up, and the head of the jaguar opens above his own.
	var head := Vector3(0, 3.02, 0.02)
	_head(mesh, head, light, shade)
	mesh.ball(head + Vector3(0, 0.13, -0.09), Vector3(0.58, 0.6, 0.56), bronze, 10, 6)
	for side: float in [-1.0, 1.0]:
		mesh.loft([PackedVector3Array([head + Vector3(side * 0.2, 0.2, 0.1), head + Vector3(side * 0.31, 0.2, 0.0), head + Vector3(side * 0.24, 0.2, -0.2)]),
				PackedVector3Array([head + Vector3(side * 0.24, -0.42, 0.14), head + Vector3(side * 0.36, -0.42, 0.02), head + Vector3(side * 0.26, -0.42, -0.18)])] as Array[PackedVector3Array], bronze)
		mesh.ball(head + Vector3(side * 0.24, 0.58, -0.12), Vector3(0.2, 0.22, 0.1), bronze, 6, 4)
		mesh.ball(head + Vector3(side * 0.15, 0.49, 0.13), Vector3(0.12, 0.1, 0.1), GOLD, 6, 4, false)
		for i in 2:
			mesh.lathe(head + Vector3(side * (0.06 + i * 0.07), 0.1, 0.4 - i * 0.08), [Vector2(0.0, 0.0), Vector2(0.035, 0.14)] as Array[Vector2], 4, CREAM, false)
	mesh.ball(head + Vector3(0, 0.36, -0.06), Vector3(0.56, 0.42, 0.52), bronze, 10, 6)
	mesh.ball(head + Vector3(0, 0.36, 0.26), Vector3(0.36, 0.24, 0.42), light, 9, 5)
	mesh.box(head + Vector3(0, 0.22, 0.24), Vector3(0.24, 0.04, 0.36), RED.darkened(0.45))
	mesh.ball(head + Vector3(0, 0.43, 0.45), Vector3(0.15, 0.1, 0.1), shade, 6, 4, false)
	for i in 6:
		mesh.ball(head + Vector3(-0.2 + (i % 3) * 0.2, 0.36 - (i / 3) * 0.2, -0.33 - (i % 2) * 0.03), Vector3(0.1, 0.1, 0.05), shade, 5, 3, false)
	mesh.transform = Transform3D.IDENTITY


## Miguel Hidalgo on the camellón in front of the plaza: a dark bronze with the banner up in
## his right hand and a fighter at his side, on a tall blue-gray base.
static func hidalgo(mesh: MeshBuilder) -> void:
	var bronze := Color("66583f")
	var light := Color("8f7b55")
	var shade := Color("3f3830")
	mesh.lathe(Vector3.ZERO, [Vector2(3.0, 0), Vector2(2.9, 0.22), Vector2(0.0, 0.24)] as Array[Vector2], 16, StreetKit.GRASS)
	mesh.loft([_square(0, 0.1, 1.55), _square(0, 3.0, 1.12), _square(0, 3.02, 1.2), _square(0, 3.2, 1.2)] as Array[PackedVector3Array], Color("8fa6c4"))
	mesh.box(Vector3(0, 2.35, 1.2), Vector3(0.95, 0.6, 0.1), GOLD)
	for i in 3:
		mesh.box(Vector3(0, 2.5 - i * 0.16, 1.26), Vector3(0.7 - i * 0.12, 0.05, 0.02), shade)
	# The priest: tall boots and a long coat that opens in the wind.
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3(-0.28, 3.2, 0.1))
	for side: float in [-1.0, 1.0]:
		var ahead := 0.18 if side < 0 else -0.1
		_limb(mesh, [Vector3(side * 0.13, 1.3, 0), Vector3(side * 0.17, 0.72, ahead * 0.8), Vector3(side * 0.18, 0.08, ahead)] as Array[Vector3], [0.18, 0.13, 0.1] as Array[float], light)
		_foot(mesh, Vector3(side * 0.18, 0, ahead + 0.02), shade)
		mesh.cylinder(Vector3(side * 0.18, 0.1, ahead), Vector3(side * 0.17, 0.66, ahead * 0.85), 0.125, 8, shade, 0.155)
	_body(mesh, [[1.2, 0.3, 0.22, 0], [1.5, 0.28, 0.2, 0], [1.8, 0.31, 0.22, 0.02], [2.08, 0.4, 0.24, 0.02], [2.26, 0.34, 0.18, 0], [2.36, 0.13, 0.12, 0]], light)
	_cloak(mesh, [[0.5, 0.62, 0.62, 1.0], [1.2, 0.44, 0.55, 0.8], [1.7, 0.39, 0.45, 0.3], [2.15, 0.46, 0.35, 0.0], [2.36, 0.2, 0.4, 0.0]], bronze)
	mesh.box(Vector3(0, 1.36, 0.23), Vector3(0.5, 0.12, 0.06), shade)
	for i in 4:
		mesh.ball(Vector3(0, 1.6 + i * 0.15, 0.25), Vector3(0.05, 0.05, 0.04), GOLD, 5, 3, false)
	mesh.box(Vector3(0, 2.33, 0.12), Vector3(0.24, 0.1, 0.14), CREAM)
	# Right arm up with the banner.
	_limb(mesh, [Vector3(-0.38, 2.14, 0.02), Vector3(-0.72, 2.2, 0.16), Vector3(-0.92, 2.6, 0.28)] as Array[Vector3], [0.15, 0.12, 0.085] as Array[float], bronze)
	mesh.ball(Vector3(-0.95, 2.68, 0.3), Vector3(0.18, 0.18, 0.18), light, 6, 4)
	mesh.cylinder(Vector3(-0.8, 1.3, 0.24), Vector3(-1.08, 3.9, 0.36), 0.03, 5, shade)
	mesh.transform = mesh.transform * Transform3D(Basis(Vector3.BACK, 0.107), Vector3(-1.02, 3.42, 0.36))
	mesh.box(Vector3(0, 0, 0), Vector3(0.74, 0.86, 0.05), bronze, true)
	mesh.box(Vector3(0, 0, 0.03), Vector3(0.6, 0.72, 0.03), light)
	mesh.ball(Vector3(0, -0.03, 0.05), Vector3(0.26, 0.5, 0.05), GOLD, 8, 5, false)
	mesh.ball(Vector3(0, 0.02, 0.07), Vector3(0.16, 0.4, 0.05), bronze, 7, 4, false)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3(-0.28, 3.2, 0.1))
	_limb(mesh, [Vector3(0.38, 2.14, 0.02), Vector3(0.6, 1.76, 0.2), Vector3(0.44, 1.62, 0.5)] as Array[Vector3], [0.15, 0.12, 0.085] as Array[float], bronze)
	mesh.ball(Vector3(0.41, 1.61, 0.56), Vector3(0.16, 0.15, 0.17), light, 6, 4)
	# Bald on top, with hair around the sides.
	var head := Vector3(0, 2.74, 0.06)
	_head(mesh, head, light, shade)
	mesh.ball(head + Vector3(0, 0.15, -0.0), Vector3(0.41, 0.42, 0.44), light, 10, 6)
	for side: float in [-1.0, 1.0]:
		mesh.ball(head + Vector3(side * 0.19, 0.03, -0.08), Vector3(0.14, 0.3, 0.26), CREAM.darkened(0.25), 6, 4, false)
	mesh.ball(head + Vector3(0, 0.0, -0.2), Vector3(0.36, 0.3, 0.14), CREAM.darkened(0.25), 6, 4, false)
	# The fighter a step behind him, with a wide sash and a machete.
	mesh.transform = Transform3D(Basis(Vector3.UP, 0.45) * Basis.from_scale(Vector3.ONE * 1.22), Vector3(0.72, 3.2, -0.32))
	for side: float in [-1.0, 1.0]:
		_limb(mesh, [Vector3(side * 0.13, 1.3, 0), Vector3(side * 0.2, 0.7, 0.1), Vector3(side * 0.22, 0.08, side * -0.12)] as Array[Vector3], [0.19, 0.15, 0.1] as Array[float], light)
		_foot(mesh, Vector3(side * 0.22, 0, side * -0.12), shade)
	_body(mesh, [[1.15, 0.31, 0.24, 0], [1.4, 0.28, 0.2, 0], [1.8, 0.31, 0.22, 0.02], [2.08, 0.4, 0.24, 0.02], [2.26, 0.34, 0.18, 0], [2.36, 0.13, 0.12, 0]], bronze)
	mesh.cylinder(Vector3(0, 1.3, 0), Vector3(0, 1.46, 0), 0.32, 10, shade, 0.31)
	_limb(mesh, [Vector3(0.38, 2.14, 0.02), Vector3(0.62, 1.7, 0.02), Vector3(0.6, 1.24, 0.24)] as Array[Vector3], [0.15, 0.12, 0.085] as Array[float], bronze)
	mesh.cylinder(Vector3(0.6, 1.2, 0.16), Vector3(0.62, 0.72, 0.8), 0.045, 4, light, 0.02)
	_limb(mesh, [Vector3(-0.38, 2.14, 0.02), Vector3(-0.55, 1.8, 0.24), Vector3(-0.3, 1.86, 0.5)] as Array[Vector3], [0.15, 0.12, 0.085] as Array[float], bronze)
	_head(mesh, Vector3(0, 2.72, 0.05), light, shade)
	mesh.transform = Transform3D.IDENTITY


## Morelos on a horse that lifts one front leg, on a small hill of grass: right arm up with a
## short blade, the scarf on his head, the coat blown back.
static func morelos(mesh: MeshBuilder) -> void:
	var bronze := Color("6c6c84")
	var light := Color("8a8aa2")
	var shade := Color("4a4860")
	mesh.lathe(Vector3.ZERO, [Vector2(4.2, 0), Vector2(3.6, 0.5), Vector2(2.6, 0.9), Vector2(0.0, 1.0)] as Array[Vector2], 16, StreetKit.GRASS)
	for i in 11:
		var angle := TAU * i / 11
		var at := Vector3(cos(angle) * 3.3, 0.55, sin(angle) * 3.3)
		mesh.lathe(at, [Vector2(0.16, 0.0), Vector2(0.32, 0.35), Vector2(0.0, 0.9)] as Array[Vector2], 5, Color("c9c05a") if i % 2 == 0 else Color("6fb04a"), false)
	var place := Transform3D(Basis.from_scale(Vector3.ONE * 1.95), Vector3(0, 0.95, 0))
	mesh.transform = place
	# The horse.
	_limb(mesh, [Vector3(0, 1.32, -1.02), Vector3(0, 1.36, -0.78), Vector3(0, 1.26, -0.2), Vector3(0, 1.32, 0.42), Vector3(0, 1.42, 0.78)] as Array[Vector3], [0.14, 0.4, 0.38, 0.42, 0.24] as Array[float], bronze, 10)
	_limb(mesh, [Vector3(0, 1.4, 0.5), Vector3(0, 1.82, 0.86), Vector3(0, 2.2, 0.96), Vector3(0, 2.4, 0.9)] as Array[Vector3], [0.34, 0.23, 0.17, 0.1] as Array[float], bronze, 9)
	_limb(mesh, [Vector3(0, 2.38, 0.86), Vector3(0, 2.26, 1.08), Vector3(0, 2.02, 1.27), Vector3(0, 1.88, 1.36)] as Array[Vector3], [0.13, 0.16, 0.1, 0.08] as Array[float], light, 8)
	_limb(mesh, [Vector3(0, 2.5, 0.82), Vector3(0, 2.2, 0.72), Vector3(0, 1.88, 0.56), Vector3(0, 1.62, 0.3)] as Array[Vector3], [0.05, 0.13, 0.13, 0.05] as Array[float], shade, 6)
	_limb(mesh, [Vector3(0, 1.45, -1.08), Vector3(0, 1.56, -1.36), Vector3(0, 1.1, -1.6), Vector3(0, 0.42, -1.52)] as Array[Vector3], [0.07, 0.13, 0.15, 0.03] as Array[float], shade, 6)
	for side: float in [-1.0, 1.0]:
		mesh.lathe(Vector3(side * 0.08, 2.42, 0.88), [Vector2(0.05, 0.0), Vector2(0.0, 0.2)] as Array[Vector2], 5, bronze)
		mesh.ball(Vector3(side * 0.13, 2.27, 1.1), Vector3(0.05, 0.07, 0.07), DARK, 5, 3, false)
		var step := side * 0.14
		_limb(mesh, [Vector3(side * 0.2, 1.24, -0.78), Vector3(side * 0.24, 0.8, -0.62 + step), Vector3(side * 0.22, 0.5, -0.92 + step), Vector3(side * 0.22, 0.1, -0.86 + step)] as Array[Vector3], [0.27, 0.15, 0.08, 0.07] as Array[float], bronze, 7)
		mesh.cylinder(Vector3(side * 0.22, 0.0, -0.84 + step), Vector3(side * 0.22, 0.12, -0.86 + step), 0.11, 7, shade, 0.08)
		mesh.ribbon(Vector3(side * 0.12, 2.0, 1.28), Vector3(side * 0.2, 1.82, 0.42), Vector3(0, 0.04, 0), shade)
	_limb(mesh, [Vector3(0.22, 1.2, 0.5), Vector3(0.23, 0.66, 0.58), Vector3(0.22, 0.1, 0.52)] as Array[Vector3], [0.2, 0.09, 0.07] as Array[float], bronze, 7)
	mesh.cylinder(Vector3(0.22, 0.0, 0.54), Vector3(0.22, 0.12, 0.52), 0.11, 7, shade, 0.08)
	_limb(mesh, [Vector3(-0.22, 1.2, 0.55), Vector3(-0.24, 1.02, 1.1), Vector3(-0.23, 0.56, 1.0), Vector3(-0.23, 0.44, 0.84)] as Array[Vector3], [0.2, 0.1, 0.07, 0.08] as Array[float], bronze, 7)
	# Saddle, and the rider with his coat.
	mesh.ball(Vector3(0, 1.66, -0.1), Vector3(0.8, 0.22, 0.8), shade, 9, 4)
	mesh.loft([PackedVector3Array([Vector3(-0.42, 1.5, -0.3), Vector3(0.42, 1.5, -0.3), Vector3(0.36, 1.42, -0.98), Vector3(-0.36, 1.42, -0.98)]),
			PackedVector3Array([Vector3(-0.22, 2.0, -0.12), Vector3(0.22, 2.0, -0.12), Vector3(0.18, 1.86, -0.32), Vector3(-0.18, 1.86, -0.32)])] as Array[PackedVector3Array], shade)
	_body(mesh, [[1.62, 0.22, 0.2, -0.05], [1.95, 0.2, 0.16, -0.04], [2.24, 0.28, 0.18, -0.02], [2.38, 0.2, 0.13, -0.02], [2.46, 0.08, 0.08, -0.02]], bronze, 10)
	for side: float in [-1.0, 1.0]:
		_limb(mesh, [Vector3(side * 0.16, 1.72, 0.0), Vector3(side * 0.46, 1.52, 0.3), Vector3(side * 0.47, 1.1, 0.16), Vector3(side * 0.47, 0.88, 0.14)] as Array[Vector3], [0.15, 0.13, 0.1, 0.08] as Array[float], light, 7)
		mesh.box(Vector3(side * 0.47, 0.83, 0.24), Vector3(0.13, 0.1, 0.32), shade, true)
	_limb(mesh, [Vector3(-0.25, 2.3, -0.02), Vector3(-0.52, 2.42, 0.02), Vector3(-0.5, 2.82, 0.08)] as Array[Vector3], [0.1, 0.085, 0.06] as Array[float], bronze, 7)
	mesh.ball(Vector3(-0.5, 2.9, 0.09), Vector3(0.13, 0.14, 0.13), light, 6, 4)
	mesh.cylinder(Vector3(-0.44, 2.88, 0.09), Vector3(-0.72, 3.12, 0.12), 0.03, 4, light, 0.012, light, true)
	_limb(mesh, [Vector3(0.25, 2.3, -0.02), Vector3(0.4, 2.02, 0.14), Vector3(0.1, 1.9, 0.42)] as Array[Vector3], [0.1, 0.085, 0.06] as Array[float], bronze, 7)
	mesh.transform = place * Transform3D(Basis.from_scale(Vector3.ONE * 0.68), Vector3(0, 2.64, 0.0))
	_head(mesh, Vector3.ZERO, light, shade)
	mesh.ball(Vector3(0, 0.1, -0.03), Vector3(0.47, 0.42, 0.5), bronze, 10, 5)
	_limb(mesh, [Vector3(0.12, 0.02, -0.2), Vector3(0.18, -0.12, -0.36), Vector3(0.2, -0.32, -0.5)] as Array[Vector3], [0.06, 0.07, 0.02] as Array[float], bronze, 5)
	mesh.transform = Transform3D.IDENTITY


## Sor Juana in pale stone, with a book against her chest and the round badge of her order.
## She stands on white columns in the middle of an oval garden.
static func sor_juana(mesh: MeshBuilder) -> void:
	var stone := Color("f1d9b8")
	var shade := Color("c9a98a")
	var veil := Color("d8b898")
	var white := Color("fff8ee")
	mesh.lathe(Vector3.ZERO, [Vector2(4.3, 0), Vector2(4.3, 0.6), Vector2(4.0, 0.6), Vector2(4.0, 0.45)] as Array[Vector2], 22, white)
	mesh.lathe(Vector3.ZERO, [Vector2(4.33, 0.0), Vector2(4.33, 0.12)] as Array[Vector2], 22, GOLD, false)
	mesh.lathe(Vector3.ZERO, [Vector2(4.0, 0.45), Vector2(0.0, 0.5)] as Array[Vector2], 22, StreetKit.GRASS, false)
	for i in 14:
		var angle := TAU * i / 14
		mesh.ball(Vector3(cos(angle) * 3.4, 0.6, sin(angle) * 3.4), Vector3(0.9, 0.6, 0.9), FLOWERS[i % 5] if i % 2 == 0 else Color("6fb84e"), 5, 3, false)
	# Steps, a block of white stone at one side and slim columns at the other.
	mesh.box(Vector3(0, 0.7, 0), Vector3(4.6, 0.5, 3.6), white, true, GRAY)
	mesh.box(Vector3(0, 1.1, -0.1), Vector3(3.4, 0.5, 2.8), white, true, GRAY)
	mesh.prism(PackedVector3Array([Vector3(0.2, 1.2, 0.95), Vector3(1.5, 1.2, 0.95), Vector3(1.5, 1.2, -1.1), Vector3(0.2, 1.2, -1.1)]),
			PackedVector3Array([Vector3(0.45, 3.4, 0.75), Vector3(1.1, 3.4, 0.75), Vector3(1.1, 3.4, -0.9), Vector3(0.45, 3.4, -0.9)]), white, true)
	mesh.box(Vector3(-0.35, 1.75, 0.2), Vector3(1.7, 0.9, 1.5), white, true, GRAY)
	mesh.box(Vector3(-0.35, 1.78, 0.97), Vector3(1.2, 0.6, 0.06), GOLD)
	for i in 3:
		mesh.box(Vector3(-0.35, 1.94 - i * 0.16, 1.01), Vector3(0.9 - (i % 2) * 0.3, 0.05, 0.02), DARK)
	for x: float in [-1.0, -0.35, 0.25]:
		for z: float in [-0.75, 0.65]:
			mesh.cylinder(Vector3(x, 1.3, z), Vector3(x, 3.5, z), 0.15, 8, white, 0.13, white, true)
	mesh.box(Vector3(0, 3.55, 0), Vector3(2.7, 0.3, 2.2), white, true)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(0, 3.7, 0))
	# Habit with heavy pleats, a scapular in front and a cape to the knees.
	_body(mesh, [[0.0, 0.46, 0.4, 0.0], [0.5, 0.4, 0.34, 0.0], [1.2, 0.33, 0.27, 0.0], [1.7, 0.33, 0.24, 0.01], [2.05, 0.4, 0.24, 0.01], [2.25, 0.33, 0.19, 0], [2.36, 0.14, 0.13, 0]], stone, 16, 0.05)
	mesh.loft([PackedVector3Array([Vector3(-0.2, 0.12, 0.42), Vector3(0.2, 0.12, 0.42), Vector3(0.2, 0.12, 0.36), Vector3(-0.2, 0.12, 0.36)]),
			PackedVector3Array([Vector3(-0.17, 1.2, 0.31), Vector3(0.17, 1.2, 0.31), Vector3(0.17, 1.2, 0.24), Vector3(-0.17, 1.2, 0.24)]),
			PackedVector3Array([Vector3(-0.17, 2.1, 0.28), Vector3(0.17, 2.1, 0.28), Vector3(0.17, 2.1, 0.2), Vector3(-0.17, 2.1, 0.2)])] as Array[PackedVector3Array], shade)
	_cloak(mesh, [[0.35, 0.56, 0.95, 0.9], [1.2, 0.48, 0.95, 0.7], [1.9, 0.47, 0.9, 0.2], [2.3, 0.36, 0.7, 0.0]], veil)
	# Arms fold over the book. The badge is under the chin.
	for side: float in [-1.0, 1.0]:
		_limb(mesh, [Vector3(side * 0.4, 2.12, 0.02), Vector3(side * 0.52, 1.66, 0.12), Vector3(side * 0.14, 1.62 + side * 0.1, 0.42)] as Array[Vector3], [0.15, 0.17, 0.12] as Array[float], stone, 7)
		mesh.ball(Vector3(side * 0.08, 1.62 + side * 0.12, 0.46), Vector3(0.17, 0.14, 0.12), stone, 6, 4)
	mesh.box(Vector3(0.06, 1.72, 0.4), Vector3(0.36, 0.46, 0.09), shade, true)
	mesh.box(Vector3(0.06, 1.72, 0.455), Vector3(0.28, 0.38, 0.02), GOLD)
	mesh.cylinder(Vector3(0, 2.18, 0.24), Vector3(0, 2.17, 0.31), 0.15, 12, GOLD)
	mesh.cylinder(Vector3(0, 2.18, 0.28), Vector3(0, 2.17, 0.32), 0.1, 10, white)
	# Face inside a white wimple, with the veil over head and shoulders.
	var head := Vector3(0, 2.72, 0.06)
	mesh.ball(head + Vector3(0, -0.02, -0.05), Vector3(0.54, 0.7, 0.44), white, 10, 7, false)
	_body(mesh, [[2.24, 0.3, 0.2, 0.03], [2.5, 0.2, 0.17, 0.05]], white, 10)
	mesh.ball(head + Vector3(0, 0.01, 0.06), Vector3(0.36, 0.46, 0.4), stone, 10, 6, false)
	for side: float in [-1.0, 1.0]:
		mesh.ball(head + Vector3(side * 0.08, 0.04, 0.235), Vector3(0.065, 0.045, 0.04), DARK, 6, 4, false)
		mesh.box(head + Vector3(side * 0.08, 0.11, 0.235), Vector3(0.09, 0.02, 0.03), shade.darkened(0.3))
	mesh.box(head + Vector3(0, -0.02, 0.255), Vector3(0.045, 0.11, 0.05), stone)
	mesh.box(head + Vector3(0, -0.13, 0.235), Vector3(0.1, 0.028, 0.03), Color("c4604f"))
	mesh.loft([PackedVector3Array([head + Vector3(-0.42, -0.62, 0.16), head + Vector3(0.42, -0.62, 0.16), head + Vector3(0.4, -0.75, -0.3), head + Vector3(-0.4, -0.75, -0.3)]),
			PackedVector3Array([head + Vector3(-0.29, -0.1, 0.1), head + Vector3(0.29, -0.1, 0.1), head + Vector3(0.24, -0.1, -0.3), head + Vector3(-0.24, -0.1, -0.3)]),
			PackedVector3Array([head + Vector3(-0.25, 0.24, 0.13), head + Vector3(0.25, 0.24, 0.13), head + Vector3(0.2, 0.22, -0.26), head + Vector3(-0.2, 0.22, -0.26)]),
			PackedVector3Array([head + Vector3(-0.13, 0.36, 0.06), head + Vector3(0.13, 0.36, 0.06), head + Vector3(0.11, 0.34, -0.14), head + Vector3(-0.11, 0.34, -0.14)])] as Array[PackedVector3Array], veil)
	mesh.transform = Transform3D.IDENTITY


## The Antimonumenta that families put on the camellón on 25 November 2019, with the pink
## crosses next to it. It is a real memorial, so it is drawn with care and nothing breaks it.
static func antimonumenta(mesh: MeshBuilder) -> void:
	var violet := Color("9c2f8e")
	var pink := Color("f0418c")
	var deep := Color("4a1f6e")
	var fist := Color("6d3aa8")
	mesh.box(Vector3(0, 0.04, 1.6), Vector3(5.0, 0.08, 2.2), Color("c9a090"))
	# The sign of Venus with a raised fist inside.
	var center := Vector3(0, 4.15, 0)
	mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), center)
	mesh.lathe(Vector3.ZERO, [Vector2(0.95, -0.2), Vector2(1.42, -0.2), Vector2(1.42, -0.2), Vector2(1.42, 0.2), Vector2(1.42, 0.2), Vector2(0.95, 0.2), Vector2(0.95, 0.2), Vector2(0.95, -0.2)] as Array[Vector2], 24, violet)
	mesh.transform = Transform3D.IDENTITY
	mesh.cutout(PackedVector2Array([Vector2(-0.33, 0.0), Vector2(0.33, 0.0), Vector2(0.33, 1.4), Vector2(0.95, 1.4), Vector2(0.95, 1.95), Vector2(0.33, 1.95), Vector2(0.33, 2.85), Vector2(-0.33, 2.85), Vector2(-0.33, 1.95), Vector2(-0.95, 1.95), Vector2(-0.95, 1.4), Vector2(-0.33, 1.4)]), 0.0, 0.36, violet, deep)
	mesh.cutout(PackedVector2Array([Vector2(-0.24, 3.2), Vector2(0.24, 3.2), Vector2(0.26, 3.75), Vector2(0.46, 4.0), Vector2(0.46, 4.62), Vector2(0.34, 4.74), Vector2(-0.36, 4.74), Vector2(-0.48, 4.6), Vector2(-0.46, 4.0), Vector2(-0.26, 3.75)]), 0.0, 0.3, fist, deep)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			mesh.box(Vector3(-0.21 + i * 0.22, 4.52, side * 0.16), Vector3(0.035, 0.42, 0.03), deep)
		mesh.box(Vector3(0.0, 4.2, side * 0.17), Vector3(0.62, 0.17, 0.08), fist.lightened(0.15))
	for side: float in [-1.0, 1.0]:
		mesh.quad(Vector3(-0.92 * side, 1.45, side * 0.2), Vector3(0.92 * side, 1.45, side * 0.2), Vector3(0.92 * side, 1.9, side * 0.2), Vector3(-0.92 * side, 1.9, side * 0.2), Color.WHITE, Toon.mark_uv("no_more"))
		# Trimmed yellow bushes on both sides.
		mesh.cylinder(Vector3(side * 2.6, 0, -0.4), Vector3(side * 2.6, 0.7, -0.4), 0.07, 5, Color("7a5238"))
		mesh.ball(Vector3(side * 2.6, 1.1, -0.4), Vector3(1.4, 1.2, 1.4), Color("d9c93a"), 8, 5)
		mesh.ball(Vector3(side * 1.4, 0.35, -0.7), Vector3(1.5, 0.9, 1.1), Color("b9c23a"), 7, 4)
	# The words around the ring, one slice of the painted strip after the other.
	var words := Toon.mark_uv("memory")
	for i in 28:
		var part := Rect2(words.position + Vector2(words.size.x * i / 28.0, 0), Vector2(words.size.x / 28.0, words.size.y))
		for side: float in [-1.0, 1.0]:
			var at := func(k: int, radius: float) -> Vector3:
				var angle := deg_to_rad(205.0 - 230.0 * k / 28.0)
				return center + Vector3(cos(angle) * radius * side, sin(angle) * radius, side * 0.22)
			mesh.quad(at.call(i, 1.0), at.call(i + 1, 1.0), at.call(i + 1, 1.37), at.call(i, 1.37), Color.WHITE, part)
	# Three crosses, 5 m tall, with flowers and candles at their feet.
	for i in 3:
		var at := Vector3(6.4 + i * 2.6, 0, -0.5 + (i % 2) * 0.7)
		var tall := 5.0 - i * 0.35
		mesh.box(at + Vector3(0, tall * 0.5, 0), Vector3(0.3, tall, 0.3), pink, true)
		mesh.box(at + Vector3(0, tall * 0.72, 0), Vector3(1.9, 0.3, 0.3), pink, true)
		for k in 3:
			mesh.ball(at + Vector3(-0.4 + k * 0.4, 0.2, 0.42), Vector3(0.42, 0.4, 0.42), FLOWERS[(i + k) % 5], 5, 3, false)
	for i in 4:
		var at := Vector3((1.95 + (i % 2) * 0.3) * (1 if i < 2 else -1), 0, 0.5 + (i % 2) * 0.3)
		mesh.cylinder(at, at + Vector3(0, 0.3, 0), 0.08, 5, CREAM)
		mesh.ball(at + Vector3(0, 0.38, 0), Vector3(0.08, 0.16, 0.08), GOLD, 4, 3, false)


## One letter of NEZA cut out of steel, with its lower left corner at "at".
static func letter(mesh: MeshBuilder, index: int, at: Vector2, size: float, z: float, depth: float, color: Color, side_color: Color) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in LETTERS[index]:
		points.append(p * size + at)
	mesh.cutout(points, z, depth, color, side_color)
	if index == 3:  # The hole of the A is painted dark, on both faces.
		for side: float in [-1.0, 1.0]:
			var face := z + side * (depth * 0.5 + 0.02)
			var hole: Array[Vector3] = []
			for p: Vector2 in [Vector2(1.0, 1.25), Vector2(1.4, 1.25), Vector2(1.2, 2.15)]:
				hole.append(Vector3(p.x * size + at.x, p.y * size + at.y, face))
			mesh.triangle(hole[0], hole[1] if side > 0 else hole[2], hole[2] if side > 0 else hole[1], DARK)


## The four letters by the Coyote: yellow, white, white and pale blue, cut out of steel.
static func letters(mesh: MeshBuilder) -> void:
	mesh.loft([PackedVector3Array([Vector3(-5.7, 0, 1.0), Vector3(5.7, 0, 1.0), Vector3(5.7, 0, -0.9), Vector3(-5.7, 0, -0.9)]),
			PackedVector3Array([Vector3(-5.6, 0.5, 0.75), Vector3(5.6, 0.5, 0.75), Vector3(5.6, 0.5, -0.8), Vector3(-5.6, 0.5, -0.8)])] as Array[PackedVector3Array], Color("d8a79c"))
	var starts := [-5.05, -2.45, -0.15, 2.4]
	var colors := [Color("ffd23f"), Color("fff7ea"), Color("fff7ea"), Color("9fd0f0")]
	var sides := [Color("e08a1f"), Color("d96a8a"), Color("4fb0a0"), Color("5a86d0")]
	for i in 4:
		letter(mesh, i, Vector2(starts[i], 0.5), 1.0, 0.0, 0.85, colors[i], sides[i])
	# Painted flowers on the white letters.
	for spot: Array in [[-2.1, 0.95], [-2.12, 2.6], [-1.0, 3.28], [0.35, 3.28], [1.5, 0.82], [0.95, 2.1]]:
		for i in 5:
			var angle := TAU * i / 5
			mesh.box(Vector3(spot[0] + cos(angle) * 0.13, spot[1] + sin(angle) * 0.13, 0.43), Vector3(0.13, 0.13, 0.03), FLOWERS[int(absf(spot[0]) * 10) % 4])
		mesh.box(Vector3(spot[0], spot[1], 0.44), Vector3(0.1, 0.1, 0.03), GOLD)
	for i in 5:
		mesh.box(Vector3(-4.8 + i * 2.4, 0.56, 0.62), Vector3(0.3, 0.12, 0.2), DARK)
	for x: float in [-6.4, 6.4]:
		mesh.cylinder(Vector3(x, 0, 0), Vector3(x, 0.75, 0), 0.62, 8, LAVA, 0.72, StreetKit.GRASS, true)
		mesh.ball(Vector3(x, 1.05, 0), Vector3(1.2, 0.9, 1.2), FLOWERS[0], 7, 5)


## A green ring of rough stone with a golden eagle that curls around the hole.
static func mexico_86(mesh: MeshBuilder) -> void:
	var green := Color("1f8a6a")
	mesh.loft([PackedVector3Array([Vector3(-5.6, 0, 2.6), Vector3(5.6, 0, 2.6), Vector3(5.6, 0, -2.6), Vector3(-5.6, 0, -2.6)]),
			PackedVector3Array([Vector3(-5.3, 0.7, 2.3), Vector3(5.3, 0.7, 2.3), Vector3(5.3, 0.7, -2.3), Vector3(-5.3, 0.7, -2.3)])] as Array[PackedVector3Array], LAVA)
	mesh.box(Vector3(0, 0.72, 0), Vector3(10.2, 0.08, 4.2), StreetKit.GRASS)
	var center := Vector3(0, 4.9, 0)
	var ring := func(profile: Array, color: Color, hull: bool) -> void:
		mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), center)
		var twice: Array[Vector2] = []
		for i in profile.size() - 1:
			twice.append(profile[i])
			twice.append(profile[i + 1])
		mesh.lathe(Vector3.ZERO, twice, 28, color, hull)
	ring.call([Vector2(1.9, -1.0), Vector2(4.1, -1.25), Vector2(4.35, -1.0), Vector2(4.35, 1.0), Vector2(4.1, 1.25), Vector2(1.9, 1.0), Vector2(1.9, -1.0)], green, true)
	ring.call([Vector2(1.86, -1.3), Vector2(2.6, -1.3), Vector2(2.6, 1.3), Vector2(1.86, 1.3), Vector2(1.86, -1.3)], GOLD, false)
	for side: float in [1.0, -1.0]:
		var turned := Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), center)
		mesh.transform = turned
		# Shapes follow the ring: a list of (angle, inner radius, outer radius).
		var band := func(rows: Array) -> void:
			for i in rows.size() - 1:
				var a: Vector3 = rows[i]
				var b: Vector3 = rows[i + 1]
				var u := Vector2.from_angle(a.x)
				var v := Vector2.from_angle(b.x)
				var z := 1.34
				var face := [Vector3(v.x * b.y, v.y * b.y, z), Vector3(u.x * a.y, u.y * a.y, z), Vector3(u.x * a.z, u.y * a.z, z), Vector3(v.x * b.z, v.y * b.z, z)]
				mesh.quad(face[0], face[1], face[2], face[3], GOLD)
				var back := Vector3(0, 0, 0.22)
				mesh.quad(face[2] - back, face[3] - back, face[3], face[2], GOLD.darkened(0.3))
				mesh.quad(face[0] - back, face[1] - back, face[1], face[0], GOLD.darkened(0.3))
		# A line around the hole, and the long neck over the top.
		band.call([Vector3(-0.9, 2.8, 2.95), Vector3(-0.4, 2.8, 3.0), Vector3(0.1, 2.8, 3.0), Vector3(0.6, 2.8, 3.0), Vector3(1.0, 2.8, 2.95)])
		band.call([Vector3(0.95, 3.0, 3.5), Vector3(1.25, 2.95, 3.7), Vector3(1.55, 2.9, 3.6), Vector3(1.85, 2.85, 3.5), Vector3(2.1, 2.75, 3.6)])
		# Head at the upper left, with a hooked beak and a crest.
		band.call([Vector3(2.1, 2.7, 3.6), Vector3(2.25, 2.65, 3.85), Vector3(2.45, 2.65, 3.9), Vector3(2.62, 2.7, 3.7), Vector3(2.72, 2.8, 3.4)])
		for shape: Array in [[Vector2(-2.75, 1.55), Vector2(-3.25, 1.75), Vector2(-3.75, 1.35), Vector2(-3.95, 0.85), Vector2(-3.8, 0.35), Vector2(-3.6, 0.8), Vector2(-3.0, 0.95)],
				[Vector2(-2.3, 2.6), Vector2(-2.75, 3.1), Vector2(-2.3, 3.3), Vector2(-1.8, 3.5), Vector2(-1.75, 3.0)]]:
			mesh.cutout(PackedVector2Array(shape), 1.27, 0.2, GOLD, GOLD.darkened(0.3), false)
		mesh.box(Vector3(cos(2.42) * 3.35, sin(2.42) * 3.35, 1.37), Vector3(0.24, 0.24, 0.04), DARK)
		# The wing down the right side: a shoulder, then long feathers.
		band.call([Vector3(0.5, 3.1, 3.5), Vector3(0.7, 3.1, 3.85), Vector3(0.9, 3.1, 3.8), Vector3(1.05, 3.1, 3.4)])
		for i in 9:
			var turn := 0.4 - i * 0.145
			band.call([Vector3(turn, 3.1, 4.0 - absf(i - 3) * 0.07), Vector3(turn + 0.095, 3.1, 4.04 - absf(i - 3) * 0.07)])
		# Claws at the bottom and the tail that opens at the lower left.
		for turn: float in [-1.45, -1.25]:
			band.call([Vector3(turn - 0.05, 2.7, 3.5), Vector3(turn, 2.7, 3.8), Vector3(turn + 0.1, 2.7, 3.4)])
		for i in 5:
			band.call([Vector3(-2.75 + i * 0.2, 2.9, 3.9 - i * 0.08), Vector3(-2.61 + i * 0.2, 2.75, 3.95 - i * 0.08)])
	mesh.transform = Transform3D.IDENTITY
	for i in 4:
		mesh.cylinder(Vector3(-7.6 + i * 0.95, 0, 2.6), Vector3(-7.6 + i * 0.95, 11, 2.6), 0.11, 6, CREAM, 0.07, CREAM, true)
	mesh.box(Vector3(-6.2, 0.2, 2.6), Vector3(4.0, 0.4, 0.9), STONE, true)
	for i in 8:
		mesh.ball(Vector3(-4.4 + i * 1.25, 1.0, 1.85), Vector3(0.75, 0.6, 0.6), FLOWERS[i % 4] if i % 2 == 0 else Color("4fa85a"), 6, 4, false)
