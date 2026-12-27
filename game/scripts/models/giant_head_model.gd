class_name GiantHeadModel
extends RefCounted
## Cabeza de Juárez, the giant steel head of 1976: 13 m of head on a painted base of 12 m. An
## original cartoon model after photos. The rays on the base are our own, not a copy of the mural.
## docs/VERIFY.md lists the sources. The front faces +Z.

const SKIN := Color("8f625e")
const HAIR := Color("6f4a4e")
const PLATE := Color("d8bd7c")
const PLATE_LIGHT := Color("e8d296")
const INK := Color("33232f")
const EYE := Color("565766")
const LIPS := Color("a5605a")
const COAT := Color("8c3f3a")
const RAYS := [Color("d99a3a"), Color("5f9fa6"), Color("fff0cf"), Color("c4762e"), Color("3f7f8c"), Color("e8c066"), Color("8fbcc0"), Color("b5622f")]

## Height, half width, how far the front and the back reach.
const ROWS := [[12.6, 1.9, 1.7, 2.0], [13.3, 2.3, 3.6, 2.6], [14.3, 3.2, 4.2, 3.4], [16.0, 3.9, 4.3, 4.3], [18.0, 4.35, 4.3, 4.8],
	[20.2, 4.5, 4.3, 5.1], [22.2, 4.45, 4.2, 5.1], [24.0, 3.95, 3.6, 4.6], [25.2, 2.9, 2.6, 3.4], [25.9, 1.1, 1.0, 1.3]]
const SQUARE := 2.0 / 2.4


static func build(mesh: MeshBuilder) -> void:
	_base(mesh)
	var rings: Array[PackedVector3Array] = []
	for row: Array in ROWS:
		rings.append(_ring(row, 1.0, 20))
	mesh.loft(rings, SKIN, true)
	# Hair: a cap over the top, the sides and the back.
	var cap: Array[PackedVector3Array] = []
	for row: Array in ROWS.slice(3):
		var ring := PackedVector3Array()
		var y: float = row[0]
		# The hairline is low behind the ears and high over the forehead.
		var limit := lerpf(-0.6, 1.5, clampf((y - 19.0) / 4.0, 0.0, 1.0)) if y < 24.0 else (3.0 if y < 25.0 else 9.0)
		for p in _ring(row, 1.045, 20):
			ring.append(Vector3(p.x, y + 0.05, minf(p.z, limit)))
		cap.append(ring)
	mesh.loft(cap, HAIR, false)
	for side: float in [-1.0, 1.0]:
		_ear(mesh, side)
	# Face plates of yellow steel over the dark skin.
	_plate(mesh, [Vector2(-2.5, 23.6), Vector2(-1.9, 24.4), Vector2(1.9, 24.4), Vector2(2.5, 23.6), Vector2(2.2, 22.85), Vector2(0, 22.6), Vector2(-2.2, 22.85)], 0.28, PLATE_LIGHT)
	_plate(mesh, [Vector2(-1.9, 17.1), Vector2(-2.3, 15.9), Vector2(-1.9, 14.9), Vector2(0, 14.7), Vector2(1.9, 14.9), Vector2(2.3, 15.9), Vector2(1.9, 17.1), Vector2(0, 17.4)], 0.3, PLATE)
	_plate(mesh, [Vector2(-1.7, 14.75), Vector2(-1.35, 13.75), Vector2(0, 13.5), Vector2(1.35, 13.75), Vector2(1.7, 14.75), Vector2(0, 15.0)], 0.6, PLATE_LIGHT)
	for side: float in [-1.0, 1.0]:
		var s := func(points: Array) -> Array:
			return points.map(func(p: Vector2) -> Vector2: return Vector2(p.x * side, p.y))
		# Brow, cheek and jaw.
		_plate(mesh, s.call([Vector2(0.35, 21.6), Vector2(0.75, 22.35), Vector2(2.5, 22.4), Vector2(3.65, 21.6), Vector2(3.75, 20.1), Vector2(2.2, 20.7), Vector2(0.8, 20.6)]), 0.42, PLATE)
		_plate(mesh, s.call([Vector2(1.5, 19.3), Vector2(2.6, 19.6), Vector2(3.8, 19.7), Vector2(4.15, 18.6), Vector2(3.8, 17.2), Vector2(2.7, 16.9), Vector2(1.9, 17.8)]), 0.62, PLATE_LIGHT)
		_plate(mesh, s.call([Vector2(2.5, 16.8), Vector2(3.65, 16.9), Vector2(3.4, 15.0), Vector2(2.6, 14.1), Vector2(2.35, 15.1)]), 0.3, PLATE)
		# Heavy slanted eyebrows over narrow, serious eyes.
		_plate(mesh, s.call([Vector2(0.55, 20.75), Vector2(0.6, 21.45), Vector2(1.6, 21.75), Vector2(3.5, 21.55), Vector2(3.3, 21.2), Vector2(1.9, 21.0), Vector2(0.95, 20.6)]), 0.85, INK)
		_plate(mesh, s.call([Vector2(0.85, 19.9), Vector2(1.5, 20.45), Vector2(2.7, 20.45), Vector2(3.55, 19.95), Vector2(2.6, 19.45), Vector2(1.5, 19.45)]), 0.26, INK)
		_plate(mesh, s.call([Vector2(1.1, 19.95), Vector2(1.6, 20.25), Vector2(2.6, 20.25), Vector2(3.2, 19.95), Vector2(2.5, 19.65), Vector2(1.6, 19.65)]), 0.4, EYE)
		# The deep folds from the nose to the mouth, and the sideburns.
		_plate(mesh, s.call([Vector2(1.0, 19.0), Vector2(1.35, 19.1), Vector2(2.55, 16.6), Vector2(2.6, 15.5), Vector2(2.3, 15.6), Vector2(2.1, 16.6)]), 0.2, INK)
		_plate(mesh, s.call([Vector2(4.0, 18.0), Vector2(4.22, 18.0), Vector2(3.75, 15.4), Vector2(3.35, 14.9)]), 0.16, INK)
	# Lips turned down at the corners.
	_plate(mesh, [Vector2(-1.95, 15.55), Vector2(-1.2, 16.1), Vector2(-0.4, 16.35), Vector2(0, 16.25), Vector2(0.4, 16.35), Vector2(1.2, 16.1), Vector2(1.95, 15.55), Vector2(1.1, 15.55), Vector2(0, 15.65), Vector2(-1.1, 15.55)], 0.62, LIPS)
	_plate(mesh, [Vector2(-2.0, 15.5), Vector2(0, 15.98), Vector2(2.0, 15.5), Vector2(0, 15.84)], 0.7, INK)
	# A straight nose with a flat ridge.
	var nose: Array[PackedVector3Array] = []
	for part: Array in [[17.15, 0.95, 0.62, 5.5], [17.5, 1.05, 0.55, 5.75], [18.6, 0.72, 0.4, 5.25], [20.0, 0.5, 0.34, 4.75], [21.4, 0.42, 0.3, 4.55]]:
		nose.append(PackedVector3Array([Vector3(-part[1], part[0], 4.1), Vector3(-part[2], part[0], part[3]), Vector3(part[2], part[0], part[3]), Vector3(part[1], part[0], 4.1)]))
	mesh.loft(nose, PLATE_LIGHT, false, true, [PLATE, PLATE_LIGHT, PLATE, PLATE] as Array[Color])
	mesh.box(Vector3(0, 17.1, 4.9), Vector3(1.5, 0.16, 0.9), INK)


## A closed ring around the head, a bit squarer than an oval.
static func _ring(row: Array, grow: float, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		var angle := -TAU * i / count
		var x := signf(cos(angle)) * pow(absf(cos(angle)), SQUARE)
		var z := signf(sin(angle)) * pow(absf(sin(angle)), SQUARE)
		out.append(Vector3(x * row[1] * grow, row[0], z * (row[2] if z > 0.0 else row[3]) * grow))
	return out


## The front of the head at a height and a distance from the middle.
static func _front(p: Vector2) -> float:
	for i in ROWS.size() - 1:
		if p.y <= ROWS[i + 1][0]:
			var t := clampf(inverse_lerp(ROWS[i][0], ROWS[i + 1][0], p.y), 0.0, 1.0)
			var half := lerpf(ROWS[i][1], ROWS[i + 1][1], t)
			return lerpf(ROWS[i][2], ROWS[i + 1][2], t) * pow(maxf(0.0, 1.0 - pow(minf(absf(p.x) / half, 1.0), 2.4)), 1.0 / 2.4)
	return 0.0


## A piece of steel that follows the face and rises toward its middle.
static func _plate(mesh: MeshBuilder, outline: Array, rise: float, color: Color) -> void:
	var points := PackedVector2Array(outline)
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	var middle := Vector2.ZERO
	for p in points:
		middle += p / points.size()
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for p in points:
		for i in 3:
			var q := p.lerp(middle, [0.0, 0.14, 0.45][i])
			rings[i].append(Vector3(q.x, q.y, _front(q) + rise * [0.0, 0.75, 1.0][i]))
	var top := Vector3(middle.x, middle.y, _front(middle) + rise)
	for i in points.size():
		var j := (i + 1) % points.size()
		mesh.quad(rings[0][i], rings[0][j], rings[1][j], rings[1][i], color.darkened(0.3))
		mesh.quad(rings[1][i], rings[1][j], rings[2][j], rings[2][i], color)
		mesh.triangle(rings[2][i], rings[2][j], top, color)


static func _ear(mesh: MeshBuilder, side: float) -> void:
	var at := Vector3(side * 4.55, 18.9, -0.5)
	mesh.ball(at, Vector3(1.0, 3.3, 1.9), SKIN, 9, 6)
	mesh.ball(at + Vector3(side * 0.32, 0.25, 0.15), Vector3(0.6, 2.1, 1.0), INK, 8, 5, false)


## The base: a block with sloping shoulders, the collar and rays of color that open from the neck.
static func _base(mesh: MeshBuilder) -> void:
	var half := 7.95
	var deep := 3.0
	var top := 10.2
	for turn: float in [0.0, PI]:
		mesh.transform = Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		var tip := Vector3(0, 12.35, 1.9)
		# Each ray is a line from the neck, first over the shoulder and then down the wall.
		var slopes := [0.0, 0.1, 0.23, 0.38, 0.52, 0.643, 0.86, 1.25, 1.95, half / (12.35 - top)]
		for side: float in [-1.0, 1.0]:
			for i in slopes.size() - 1:
				var ends: Array[Vector3] = []
				for slope: float in [slopes[i], slopes[i + 1]]:
					ends.append(Vector3(side * slope * (12.35 - top), top, deep))
					var x := minf(slope * 12.35, half)
					ends.append(Vector3(side * x, 12.35 - x / maxf(slope, 0.001) if slope > 0.644 else 0.0, deep))
				var color: Color = RAYS[(i * 3 + (4 if side > 0.0 else 0) + (2 if turn > 0.0 else 0)) % RAYS.size()]
				if side > 0.0:
					mesh.quad(ends[1], ends[3], ends[2], ends[0], color)
					mesh.triangle(ends[0], ends[2], tip, color)
				else:
					mesh.quad(ends[3], ends[1], ends[0], ends[2], color)
					mesh.triangle(ends[2], ends[0], tip, color)
				if i % 2 == 1:
					# Dark lines between some of the rays.
					var lift := Vector3(0, 0, 0.05)
					var wide := Vector3(0.12, 0, 0)
					mesh.quad(ends[1] + lift - wide, ends[1] + lift + wide, ends[0] + lift + wide * 0.6, ends[0] + lift - wide * 0.6, INK)
		# The shoulders at the side, in the red of a coat.
		for side: float in [-1.0, 1.0]:
			var corner := Vector3(side * half, top, deep)
			var neck := Vector3(side * 2.1, 12.5, 1.5)
			if side > 0.0:
				mesh.triangle(corner, neck, tip, COAT)
				mesh.quad(corner, Vector3(half, top, -deep), Vector3(2.1, 12.5, -1.5), neck, COAT.darkened(0.12))
			else:
				mesh.triangle(neck, corner, tip, COAT)
		mesh.quad(Vector3(half, 0, deep), Vector3(half, 0, -deep), Vector3(half, top, -deep), Vector3(half, top, deep), Color("c98a4a"))
	mesh.transform = Transform3D.IDENTITY
	var shape: Array[PackedVector3Array] = []
	var out: Array[PackedVector3Array] = []
	for level: Array in [[0.0, half, deep], [top, half, deep], [12.4, 2.1, 1.7]]:
		shape.append(PackedVector3Array([Vector3(-level[1], level[0], level[2]), Vector3(level[1], level[0], level[2]), Vector3(level[1], level[0], -level[2]), Vector3(-level[1], level[0], -level[2])]))
		out.append(PackedVector3Array([Vector3(-1, 0.4, 1), Vector3(1, 0.4, 1), Vector3(1, 0.4, -1), Vector3(-1, 0.4, -1)]))
	mesh.hull_rings(shape, out)
	# The museum inside has its door in the front.
	mesh.box(Vector3(0, 1.25, deep + 0.04), Vector3(2.3, 2.5, 0.14), INK)
	mesh.box(Vector3(0, 1.15, deep + 0.1), Vector3(1.8, 2.2, 0.1), Color("7f8aa0"))
	mesh.box(Vector3(0, 0.12, deep + 1.0), Vector3(4.6, 0.24, 2.0), Color("cfc5c2"), true)
	# White collar, open in front.
	mesh.loft([_ring([12.0, 2.75, 2.5, 2.7], 1.0, 16), _ring([12.95, 2.45, 2.25, 2.5], 1.0, 16)] as Array[PackedVector3Array], Color("fff6e6"), true)
	mesh.triangle(Vector3(-0.55, 13.0, 2.4), Vector3(0, 12.0, 2.62), Vector3(0.55, 13.0, 2.4), COAT.darkened(0.35))
