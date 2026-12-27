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


static func _head(mesh: MeshBuilder, at: Vector3, skin: Color, hair: Color) -> void:
	_limb(mesh, [at + Vector3(0, -0.42, -0.04), at + Vector3(0, -0.15, 0)] as Array[Vector3], [0.13, 0.12] as Array[float], skin)
	mesh.ball(at, Vector3(0.4, 0.54, 0.46), skin, 10, 7)
	mesh.ball(at + Vector3(0, -0.13, 0.07), Vector3(0.3, 0.26, 0.34), skin, 8, 5, false)
	mesh.loft([PackedVector3Array([at + Vector3(-0.06, -0.07, 0.2), at + Vector3(0.06, -0.07, 0.2), at + Vector3(0, -0.06, 0.32)]),
			PackedVector3Array([at + Vector3(-0.025, 0.1, 0.2), at + Vector3(0.025, 0.1, 0.2), at + Vector3(0, 0.1, 0.235)])] as Array[PackedVector3Array], skin, false, false)
	mesh.box(at + Vector3(0, 0.1, 0.21), Vector3(0.3, 0.045, 0.06), hair)
	mesh.box(at + Vector3(0, -0.13, 0.235), Vector3(0.13, 0.03, 0.05), hair)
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


## Nezahualcóyotl on the plaza: green bronze, a robe over one shoulder down to the feet, a
## painted book in one hand and a quill in the other, and a knotted headdress.
static func fountain(mesh: MeshBuilder) -> void:
	var patina := Color("5fae92")
	var cloth := Color("7cc4a4")
	var dark := Color("3f7f72")
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.7, 0), 2.9, 14, LAVA, 2.6, GRAY, true)
	mesh.loft([_square(0, 0.7, 1.5), _square(0, 0.95, 1.5), _square(0, 1.0, 1.25), _square(0, 3.3, 1.12), _square(0, 3.35, 1.32), _square(0, 3.6, 1.32)] as Array[PackedVector3Array], Color("5c6670"))
	mesh.box(Vector3(0, 2.2, 1.2), Vector3(1.4, 0.8, 0.08), GOLD)
	mesh.box(Vector3(0, 2.32, 1.25), Vector3(1.1, 0.07, 0.02), DARK)
	mesh.box(Vector3(0, 2.1, 1.25), Vector3(0.8, 0.07, 0.02), DARK)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.6), Vector3(0, 3.6, 0))
	for side: float in [-1.0, 1.0]:
		_foot(mesh, Vector3(side * 0.17, 0, 0.32 if side < 0 else 0.22), dark)
	# The robe: deep pleats that swing to one side.
	_body(mesh, [[0.03, 0.44, 0.38, 0.0], [0.5, 0.38, 0.33, 0.03], [1.0, 0.39, 0.3, 0.02], [1.5, 0.34, 0.25, 0.0], [1.62, 0.31, 0.23, 0.0]], cloth, 18, 0.07)
	_body(mesh, [[1.5, 0.3, 0.2, 0], [1.8, 0.33, 0.22, 0.02], [2.1, 0.42, 0.25, 0.02], [2.28, 0.35, 0.19, 0], [2.36, 0.14, 0.12, 0]], patina)
	# Folds that cross the belly, and the sash over the left shoulder.
	for i in 4:
		var y := 1.55 - i * 0.24
		_limb(mesh, [Vector3(-0.38, y - 0.22, 0.08), Vector3(-0.1, y - 0.3, 0.32), Vector3(0.24, y - 0.1, 0.3), Vector3(0.4, y + 0.12, 0.02)] as Array[Vector3], [0.03, 0.055, 0.055, 0.03] as Array[float], cloth.lightened(0.12), 5)
	_limb(mesh, [Vector3(-0.34, 1.55, 0.06), Vector3(-0.05, 1.8, 0.27), Vector3(0.26, 2.16, 0.24), Vector3(0.36, 2.34, -0.02), Vector3(0.28, 2.0, -0.28), Vector3(0.12, 1.4, -0.32), Vector3(0.1, 0.5, -0.4)] as Array[Vector3],
			[0.1, 0.13, 0.15, 0.15, 0.15, 0.15, 0.12] as Array[float], cloth, 6)
	# Arms bent in front, with an arm ring on the bare one.
	_limb(mesh, [Vector3(-0.4, 2.16, 0.0), Vector3(-0.56, 1.72, 0.1), Vector3(-0.3, 1.66, 0.48)] as Array[Vector3], [0.15, 0.115, 0.075] as Array[float], patina)
	mesh.cylinder(Vector3(-0.47, 1.98, 0.03), Vector3(-0.5, 1.88, 0.05), 0.155, 8, GOLD)
	_limb(mesh, [Vector3(0.4, 2.16, 0.0), Vector3(0.52, 1.68, 0.1), Vector3(0.24, 1.5, 0.44)] as Array[Vector3], [0.15, 0.12, 0.08] as Array[float], patina)
	mesh.ball(Vector3(-0.28, 1.67, 0.52), Vector3(0.15, 0.15, 0.15), patina, 6, 4)
	mesh.ball(Vector3(0.2, 1.49, 0.48), Vector3(0.15, 0.13, 0.15), patina, 6, 4)
	# The book opens toward him, and the quill points up.
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.6), Vector3(0, 3.6, 0)) * Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, 0.15), Vector3(0.05, 1.5, 0.62))
	mesh.box(Vector3.ZERO, Vector3(0.56, 0.42, 0.07), dark, true)
	mesh.box(Vector3(0, 0.0, -0.045), Vector3(0.5, 0.36, 0.03), CREAM)
	for i in 3:
		mesh.box(Vector3(-0.16 + i * 0.16, 0, 0.04), Vector3(0.1, 0.26, 0.02), [GOLD, RED, cloth][i])
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.6), Vector3(0, 3.6, 0))
	_limb(mesh, [Vector3(-0.27, 1.6, 0.55), Vector3(-0.36, 1.98, 0.6), Vector3(-0.5, 2.16, 0.58)] as Array[Vector3], [0.015, 0.075, 0.01] as Array[float], CREAM, 5)
	_head(mesh, Vector3(0, 2.76, 0.04), patina, dark)
	mesh.cylinder(Vector3(0, 2.84, 0.0), Vector3(0, 2.95, -0.02), 0.25, 10, GOLD, 0.24)
	# The knot behind the head opens like a fan, with one feather straight up.
	for side: float in [-1.0, 1.0]:
		mesh.loft([PackedVector3Array([Vector3(0, 2.95, -0.24), Vector3(0, 3.02, -0.24), Vector3(0, 3.02, -0.18), Vector3(0, 2.95, -0.18)]),
				PackedVector3Array([Vector3(side * 0.42, 2.86, -0.34), Vector3(side * 0.38, 3.2, -0.34), Vector3(side * 0.38, 3.2, -0.24), Vector3(side * 0.42, 2.86, -0.24)])] as Array[PackedVector3Array], cloth)
	mesh.loft([PackedVector3Array([Vector3(-0.07, 2.95, -0.16), Vector3(0.07, 2.95, -0.16), Vector3(0.06, 2.95, -0.24), Vector3(-0.06, 2.95, -0.24)]),
			PackedVector3Array([Vector3(-0.13, 3.25, -0.18), Vector3(0.13, 3.25, -0.18), Vector3(0.12, 3.25, -0.25), Vector3(-0.12, 3.25, -0.25)]),
			PackedVector3Array([Vector3(0, 3.5, -0.22), Vector3(0, 3.5, -0.22), Vector3(0, 3.5, -0.22), Vector3(0, 3.5, -0.22)])] as Array[PackedVector3Array], cloth)
	mesh.transform = Transform3D.IDENTITY
	# Water: thin arcs without an outline that break into drops, and foam where they land.
	var foam := Color("f2fdff")
	var water := Color("a8e4f4")
	for i in 12:
		var angle := TAU * (i + 0.5) / 12
		var out := Vector3(cos(angle), 0, sin(angle))
		var arc := func(t: float) -> Vector3: return out * lerpf(6.4, 3.7, t) + Vector3(0, sin(t * PI) * 1.9 + 0.15, 0)
		for k in 7:
			var a: Vector3 = arc.call(k / 7.0)
			var b: Vector3 = arc.call((k + 0.86) / 7.0)
			mesh.cylinder(a, b, 0.05 + k * 0.012, 4, foam if k % 2 == 0 else water, 0.06 + k * 0.012)
		mesh.lathe(arc.call(1.0) + Vector3(0, -0.12, 0), [Vector2(0.5, 0), Vector2(0.28, 0.16), Vector2(0.0, 0.34)] as Array[Vector2], 6, foam, false)
		mesh.lathe(out * 6.4, [Vector2(0.2, 0), Vector2(0.12, 0.2)] as Array[Vector2], 6, LAVA, false)
	for i in 16:
		var angle := TAU * i / 16
		mesh.ball(Vector3(cos(angle) * 2.15, 0.85, sin(angle) * 2.15), Vector3(0.62, 0.5, 0.62), FLOWERS[i % 5] if i % 2 == 0 else Color("3f9a6b"), 6, 4, false)


## Cuauhtémoc rests on a carved stone block on the plaza: spear in the raised hand, a round
## shield with an eagle at his side, and an eagle helmet with feathers that sweep back.
static func cuauhtemoc(mesh: MeshBuilder) -> void:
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
	mesh.cylinder(Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), 0.78, 18, shade, 0.74, bronze, true)
	var rim: Array[Vector3] = []
	var thick: Array[float] = []
	for i in 19:
		rim.append(Vector3(cos(TAU * i / 18) * 0.74, sin(TAU * i / 18) * 0.74, 0.05))
		thick.append(0.045)
	_limb(mesh, rim, thick, light, 5)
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
	mesh.loft([PackedVector3Array([head + Vector3(-0.2, 0.22, 0.14), head + Vector3(0.2, 0.22, 0.14), head + Vector3(0.1, 0.4, 0.1), head + Vector3(-0.1, 0.4, 0.1)]),
			PackedVector3Array([head + Vector3(-0.1, 0.26, 0.36), head + Vector3(0.1, 0.26, 0.36), head + Vector3(0.05, 0.42, 0.34), head + Vector3(-0.05, 0.42, 0.34)]),
			PackedVector3Array([head + Vector3(-0.02, 0.18, 0.54), head + Vector3(0.02, 0.18, 0.54), head + Vector3(0.02, 0.24, 0.54), head + Vector3(-0.02, 0.24, 0.54)])] as Array[PackedVector3Array], light)
	for side: float in [-1.0, 1.0]:
		mesh.ball(head + Vector3(side * 0.21, 0.26, 0.12), Vector3(0.1, 0.1, 0.1), GOLD, 6, 4, false)
		mesh.box(head + Vector3(side * 0.24, -0.12, 0.05), Vector3(0.08, 0.3, 0.2), bronze, true)
	for i in 9:
		var fan := (i - 4) / 4.0
		var from := head + Vector3(fan * 0.24, 0.24 - absf(fan) * 0.1, -0.24)
		_limb(mesh, [from, from + Vector3(fan * 0.35, 0.12 - absf(fan) * 0.2, -0.45), from + Vector3(fan * 0.6, -0.22 - absf(fan) * 0.25, -1.0)] as Array[Vector3], [0.05, 0.08, 0.02] as Array[float], [bronze, shade][i % 2], 5)
	mesh.transform = Transform3D.IDENTITY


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
