class_name StatueModels
extends RefCounted
## Statues shaped after close photos: the poet king by the Coyote, the stone Benito Juárez and
## the bust of Francisco Zarco. docs/VERIFY.md lists the photos. The front faces +Z.
const WHITE := Color("fbf6ea")
const CONCRETE := Color("cfc8c0")
const YELLOW := Color("f7c81e")
const BLACK := Color("241f28")
const GOLD := Color("d9b25a")


## Nezahualcóyotl beside the Coyote: one arm high over the avenue, a written scroll in the
## other hand, a feather skirt, feathers on his shins and a heavy cloak down one side.
static func poet_king(mesh: MeshBuilder) -> void:
	var bronze := Color("4f5c5a")
	var light := Color("71807a")
	var shade := Color("36403f")
	mesh.loft([_square(0, 1.75), _square(0.2, 1.75)] as Array[PackedVector3Array], CONCRETE)
	mesh.loft([_square(0.2, 0.86), _square(1.75, 0.8)] as Array[PackedVector3Array], WHITE)
	# The wide yellow slab gets thinner toward the pedestal.
	mesh.loft([_square(1.7, 0.84), _square(2.05, 1.5), _square(2.5, 1.5)] as Array[PackedVector3Array], YELLOW)
	mesh.box(Vector3(0, 1.1, 0.85), Vector3(0.95, 0.6, 0.06), BLACK)
	for i in 3:
		mesh.box(Vector3(0, 1.26 - i * 0.16, 0.89), Vector3(0.72 - i * 0.12, 0.045, 0.02), GOLD)
	mesh.lathe(Vector3(0, 2.5, 0), [Vector2(0.98, 0), Vector2(0.92, 0.1), Vector2(0.0, 0.12)] as Array[Vector2], 12, shade)
	var place := Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(0, 2.6, 0))
	mesh.transform = place
	for side: float in [-1.0, 1.0]:
		var ahead := 0.22 if side < 0 else -0.1
		var foot := Vector3(side * 0.2, 0, ahead)
		var knee := Vector3(side * 0.2, 0.76, ahead * 0.8 + 0.08)
		MonumentModels._limb(mesh, [Vector3(side * 0.15, 1.36, 0), knee.lerp(Vector3(side * 0.15, 1.36, 0), 0.4), knee, foot + Vector3(0, 0.1, 0)] as Array[Vector3], [0.19, 0.175, 0.13, 0.085] as Array[float], light, 8)
		MonumentModels._foot(mesh, foot, shade)
		# Rows of feathers from the knee to the ankle.
		for i in 3:
			var top := foot.lerp(knee, 0.88 - i * 0.24)
			mesh.lathe(Vector3(top.x, 0, top.z), [Vector2(0.18 - i * 0.008, top.y - 0.2), Vector2(0.135, top.y)] as Array[Vector2], 8, [bronze, light, bronze][i], false)
	# Skirt of feathers in three rows, with a knot in front.
	for i in 3:
		MonumentModels._body(mesh, [[1.0 + i * 0.16, 0.38 - i * 0.02, 0.3 - i * 0.02, 0], [1.24 + i * 0.13, 0.31, 0.23, 0]], [bronze, light, bronze][i], 14, 0.035)
	mesh.box(Vector3(-0.05, 1.12, 0.3), Vector3(0.2, 0.6, 0.06), shade, true)
	MonumentModels._body(mesh, [[1.46, 0.3, 0.21, 0], [1.78, 0.32, 0.22, 0.01], [2.06, 0.43, 0.26, 0.02], [2.25, 0.38, 0.2, 0], [2.36, 0.14, 0.12, 0]], light)
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.17, 2.06, 0.19), Vector3(0.32, 0.22, 0.16), light, 8, 5, false)
	# The cloak hangs over his left shoulder and back, and its hem flares at the ground.
	mesh.transform = place * Transform3D(Basis(Vector3.UP, -0.75), Vector3(0.1, 0, -0.05))
	MonumentModels._cloak(mesh, [[0.03, 0.92, 1.35, 1.4], [0.28, 0.74, 1.35, 1.2], [0.95, 0.56, 1.4, 1.0], [1.7, 0.5, 1.4, 0.7], [2.2, 0.46, 1.2, 0.2], [2.36, 0.27, 0.8, 0.0]], bronze)
	mesh.transform = place
	# Its front edge is a thick roll from the knot across the chest down to the left foot.
	MonumentModels._limb(mesh, [Vector3(-0.2, 2.3, 0.17), Vector3(-0.04, 2.0, 0.33), Vector3(0.1, 1.5, 0.38), Vector3(0.28, 0.9, 0.46), Vector3(0.5, 0.12, 0.58)] as Array[Vector3], [0.1, 0.1, 0.11, 0.14, 0.17] as Array[float], bronze, 7)
	MonumentModels._limb(mesh, [Vector3(0.12, 2.28, 0.19), Vector3(0.14, 1.9, 0.33), Vector3(0.3, 1.3, 0.38), Vector3(0.56, 0.4, 0.48)] as Array[Vector3], [0.09, 0.09, 0.1, 0.12] as Array[float], shade, 6)
	mesh.ball(Vector3(-0.17, 2.32, 0.18), Vector3(0.24, 0.22, 0.18), bronze, 8, 5)
	# Right arm high, with an open hand and feathers above the elbow.
	MonumentModels._limb(mesh, [Vector3(-0.36, 2.16, 0.02), Vector3(-0.84, 2.36, 0.14), Vector3(-1.24, 2.82, 0.3)] as Array[Vector3], [0.15, 0.12, 0.075] as Array[float], light, 8)
	mesh.cylinder(Vector3(-0.56, 2.24, 0.07), Vector3(-0.7, 2.3, 0.105), 0.19, 8, bronze, 0.15)
	mesh.cylinder(Vector3(-1.08, 2.64, 0.236), Vector3(-1.17, 2.74, 0.272), 0.115, 8, bronze)
	mesh.ball(Vector3(-1.29, 2.9, 0.32), Vector3(0.16, 0.2, 0.1), light, 7, 5)
	for i in 4:
		var spread := (i - 1.5) * 0.055
		MonumentModels._limb(mesh, [Vector3(-1.31 + spread, 2.96, 0.32), Vector3(-1.36 + spread * 2.2, 3.16 - absf(spread) * 0.6, 0.35)] as Array[Vector3], [0.03, 0.02] as Array[float], light, 4)
	MonumentModels._limb(mesh, [Vector3(-1.23, 2.88, 0.34), Vector3(-1.12, 2.99, 0.4)] as Array[Vector3], [0.032, 0.022] as Array[float], light, 4)
	# Left arm forward, holding the rod of the scroll.
	MonumentModels._limb(mesh, [Vector3(0.38, 2.14, 0.02), Vector3(0.72, 1.78, 0.12), Vector3(0.98, 1.74, 0.5)] as Array[Vector3], [0.15, 0.12, 0.08] as Array[float], light, 8)
	mesh.ball(Vector3(1.02, 1.76, 0.56), Vector3(0.2, 0.18, 0.2), light, 7, 5)
	mesh.cylinder(Vector3(0.5, 1.8, 0.56), Vector3(1.52, 1.68, 0.56), 0.055, 7, shade, 0.055, shade, true)
	var sheet: Array[PackedVector3Array] = []
	for i in 6:
		var t := i / 5.0
		var z := 0.58 + sin(t * 5.0) * 0.07 + t * t * 0.1
		var low := 1.74 - t * 1.15
		sheet.append(PackedVector3Array([Vector3(0.56 + 0.03 * sin(t * 9.0), low + 0.04, z), Vector3(1.42 + 0.05 * sin(t * 8.0) + t * t * 0.22, low - 0.07, z + 0.03),
				Vector3(1.42 + 0.05 * sin(t * 8.0) + t * t * 0.22, low - 0.07, z - 0.03), Vector3(0.56 + 0.03 * sin(t * 9.0), low + 0.04, z - 0.05)]))
	mesh.loft(sheet, bronze)
	for i in 5:
		var t := 0.16 + i * 0.15
		mesh.box(Vector3(0.98, 1.72 - t * 1.15, 0.63 + sin(t * 5.0) * 0.07 + t * t * 0.1), Vector3(0.62 - (i % 2) * 0.12, 0.04, 0.03), Color("a8b5a8"))
	# He looks up, under a helmet with a crest of feathers at the back.
	mesh.transform = place * Transform3D(Basis(Vector3.RIGHT, -0.24) * Basis(Vector3.UP, -0.2), Vector3(0, 2.72, 0.03))
	MonumentModels._head(mesh, Vector3.ZERO, light, shade)
	mesh.ball(Vector3(0, 0.12, -0.05), Vector3(0.52, 0.5, 0.54), bronze, 10, 6)
	mesh.box(Vector3(0, 0.2, 0.2), Vector3(0.4, 0.08, 0.1), light, true)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.23, -0.05, 0.03), Vector3(0.07, 0.3, 0.2), bronze, true)
		mesh.cylinder(Vector3(side * 0.24, 0.02, 0.04), Vector3(side * 0.3, 0.02, 0.04), 0.08, 8, light)
	for i in 4:
		MonumentModels._limb(mesh, [Vector3(-0.08 + i * 0.05, 0.3, -0.14), Vector3(-0.12 + i * 0.08, 0.32 - i * 0.02, -0.4), Vector3(-0.14 + i * 0.1, 0.08, -0.62)] as Array[Vector3], [0.05, 0.06, 0.02] as Array[float], [bronze, shade][i % 2], 5)
	mesh.transform = Transform3D.IDENTITY


## Benito Juárez in gray stone, on a fountain of round bowls with yellow edges, inside a ring
## of white columns. Nobody has told us yet where it is, so it only stands in the viewer.
static func juarez(mesh: MeshBuilder) -> void:
	var stone := Color("a3948a")
	var light := Color("b8aa9e")
	var shade := Color("6e625e")
	var bowl := Color("a9b0bd")
	var marble := Color("6f7a78")
	var teal := Color("2f9aa0")
	mesh.lathe(Vector3.ZERO, [Vector2(7.6, 0), Vector2(7.5, 0.14), Vector2(0.0, 0.15)] as Array[Vector2], 24, CONCRETE)
	mesh.lathe(Vector3.ZERO, [Vector2(4.0, 0.1), Vector2(4.0, 0.62), Vector2(3.7, 0.62), Vector2(3.7, 0.36)] as Array[Vector2], 24, bowl)
	mesh.lathe(Vector3.ZERO, [Vector2(3.7, 0.36), Vector2(0.0, 0.37)] as Array[Vector2], 24, teal, false)
	mesh.loft([_square(0.3, 1.25), _square(1.5, 0.98)] as Array[PackedVector3Array], marble)
	mesh.loft([_square(1.7, 1.0), _square(3.0, 0.74)] as Array[PackedVector3Array], marble)
	for row: Array in [[1.35, 2.35], [2.85, 1.65]]:
		var y: float = row[0]
		var r: float = row[1]
		mesh.lathe(Vector3.ZERO, [Vector2(0.7, y), Vector2(r - 0.25, y), Vector2(r, y + 0.1), Vector2(r + 0.05, y + 0.36)] as Array[Vector2], 24, bowl)
		mesh.lathe(Vector3.ZERO, [Vector2(r + 0.05, y + 0.36), Vector2(r + 0.05, y + 0.46), Vector2(r - 0.2, y + 0.46), Vector2(r - 0.2, y + 0.38)] as Array[Vector2], 24, YELLOW, false)
		mesh.lathe(Vector3.ZERO, [Vector2(r - 0.2, y + 0.38), Vector2(0.0, y + 0.39)] as Array[Vector2], 24, teal if y < 2.0 else CONCRETE, false)
	for x: float in [-0.26, 0.0, 0.26]:
		mesh.cylinder(Vector3(x, 0.3, 1.5), Vector3(x, 1.4, 1.5), 0.06, 6, WHITE)
	mesh.transform = Transform3D(Basis(Vector3.RIGHT, -0.19), Vector3(0, 2.32, 0.93))
	mesh.box(Vector3.ZERO, Vector3(1.0, 0.66, 0.05), Color("dfe3e6"), true)
	mesh.box(Vector3(0, 0.02, 0.03), Vector3(0.78, 0.1, 0.02), BLACK)
	for i in 2:
		mesh.box(Vector3(0, 0.2 - i * 0.32, 0.03), Vector3(0.62, 0.035, 0.02), shade)
	mesh.box(Vector3(0, -0.24, 0.03), Vector3(0.9, 0.03, 0.02), Color("c8323a"))
	mesh.transform = Transform3D.IDENTITY
	# White columns, two by two, under short beams.
	for i in 6:
		mesh.transform = Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / 6), Vector3.ZERO)
		for x: float in [-1.15, 1.15]:
			mesh.cylinder(Vector3(x, 0.1, 6.0), Vector3(x, 3.0, 6.0), 0.2, 9, WHITE, 0.17, WHITE, true)
			mesh.box(Vector3(x, 3.04, 6.0), Vector3(0.5, 0.12, 0.5), WHITE)
		mesh.box(Vector3(0, 3.28, 6.0), Vector3(3.3, 0.38, 0.5), WHITE, true)
	# The figure, straight and heavy as cut from one block.
	var place := Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3(0, 3.24, 0))
	mesh.transform = place
	for side: float in [-1.0, 1.0]:
		mesh.transform = place * Transform3D(Basis.IDENTITY, Vector3(side * 0.165, 0, 0))
		MonumentModels._body(mesh, [[0.0, 0.17, 0.24, 0.05], [0.13, 0.155, 0.17, 0.0], [0.7, 0.165, 0.17, 0.0], [1.3, 0.2, 0.2, 0.0]], stone, 8)
		mesh.transform = place
	MonumentModels._body(mesh, [[1.2, 0.36, 0.25, 0], [1.5, 0.35, 0.24, 0.01], [1.95, 0.42, 0.25, 0.01], [2.18, 0.36, 0.2, 0], [2.28, 0.15, 0.13, 0]], light, 12)
	# Open coat: two halves with wide lapels, long at the back.
	for side: float in [-1.0, 1.0]:
		mesh.loft([PackedVector3Array([Vector3(side * 0.3, 0.86, 0.2), Vector3(side * 0.42, 0.86, 0.05), Vector3(side * 0.36, 0.86, -0.26), Vector3(0, 0.86, -0.3), Vector3(0, 0.86, -0.18)]),
				PackedVector3Array([Vector3(side * 0.24, 1.5, 0.28), Vector3(side * 0.44, 1.5, 0.08), Vector3(side * 0.38, 1.5, -0.24), Vector3(0, 1.5, -0.27), Vector3(0, 1.5, -0.1)]),
				PackedVector3Array([Vector3(side * 0.17, 2.0, 0.3), Vector3(side * 0.5, 2.0, 0.06), Vector3(side * 0.42, 2.0, -0.22), Vector3(0, 2.0, -0.26), Vector3(0, 2.0, -0.1)]),
				PackedVector3Array([Vector3(side * 0.1, 2.3, 0.14), Vector3(side * 0.3, 2.24, 0.02), Vector3(side * 0.24, 2.26, -0.14), Vector3(0, 2.3, -0.17), Vector3(0, 2.3, -0.08)])] as Array[PackedVector3Array], stone)
		mesh.loft([PackedVector3Array([Vector3(side * 0.12, 1.66, 0.31), Vector3(side * 0.24, 1.7, 0.28), Vector3(side * 0.18, 1.7, 0.24)]),
				PackedVector3Array([Vector3(side * 0.16, 2.02, 0.35), Vector3(side * 0.36, 2.04, 0.26), Vector3(side * 0.24, 2.04, 0.2)]),
				PackedVector3Array([Vector3(side * 0.08, 2.28, 0.19), Vector3(side * 0.22, 2.3, 0.1), Vector3(side * 0.14, 2.3, 0.08)])] as Array[PackedVector3Array], light)
	for i in 4:
		for x: float in [-0.06, 0.06]:
			mesh.ball(Vector3(x, 1.5 + i * 0.13, 0.27), Vector3(0.05, 0.05, 0.05), shade, 5, 3, false)
	mesh.box(Vector3(0, 2.2, 0.2), Vector3(0.2, 0.08, 0.08), shade)
	# Right arm down, left hand on the belt with a book under the arm.
	MonumentModels._limb(mesh, [Vector3(-0.42, 2.08, 0), Vector3(-0.56, 1.6, 0.0), Vector3(-0.5, 1.16, 0.12)] as Array[Vector3], [0.17, 0.15, 0.11] as Array[float], stone, 8)
	mesh.ball(Vector3(-0.47, 1.06, 0.15), Vector3(0.18, 0.24, 0.2), light, 7, 5)
	MonumentModels._limb(mesh, [Vector3(0.42, 2.08, 0), Vector3(0.58, 1.6, 0.04), Vector3(0.26, 1.5, 0.34)] as Array[Vector3], [0.17, 0.15, 0.11] as Array[float], stone, 8)
	mesh.ball(Vector3(0.18, 1.49, 0.38), Vector3(0.24, 0.17, 0.16), light, 7, 5)
	mesh.box(Vector3(0.36, 1.76, 0.3), Vector3(0.34, 0.3, 0.1), light, true)
	# His face: strong jaw, wide nose, hair parted at one side.
	mesh.transform = place * Transform3D(Basis.from_scale(Vector3(1.02, 0.98, 1.0)), Vector3(0, 2.62, 0.04))
	MonumentModels._head(mesh, Vector3.ZERO, stone, shade, shade, false)
	mesh.ball(Vector3(0.07, 0.17, 0.05), Vector3(0.32, 0.2, 0.32), shade, 8, 5, false)
	mesh.transform = Transform3D.IDENTITY


## The bust of the journalist Francisco Zarco, against the white wall of the open-air forum.
static func zarco(mesh: MeshBuilder) -> void:
	var bronze := Color("5d5350")
	var light := Color("7d706a")
	var shade := Color("352e30")
	mesh.box(Vector3(0, 1.6, -0.9), Vector3(6.4, 3.2, 0.3), WHITE, true)
	mesh.box(Vector3(0, 3.24, -0.9), Vector3(6.6, 0.12, 0.42), CONCRETE)
	mesh.box(Vector3(0, 2.74, -0.72), Vector3(2.9, 0.5, 0.06), BLACK, true)
	for edge: float in [-1.0, 1.0]:
		mesh.box(Vector3(0, 2.74 + edge * 0.2, -0.68), Vector3(2.72, 0.03, 0.02), GOLD)
	# Letters too small to read from the street, as short golden strokes.
	for i in 14:
		if i != 4 and i != 10:
			mesh.box(Vector3(-1.16 + i * 0.145, 2.74, -0.68), Vector3(0.09, 0.19, 0.02), GOLD)
	mesh.ball(Vector3(1.1, 2.78, -0.68), Vector3(0.18, 0.22, 0.04), WHITE, 7, 5, false)
	mesh.ball(Vector3(1.1, 2.85, -0.69), Vector3(0.24, 0.16, 0.04), shade, 7, 4, false)
	mesh.box(Vector3(0, 0.62, -0.1), Vector3(3.2, 1.24, 1.3), WHITE, true, CONCRETE)
	mesh.box(Vector3(0, 0.66, 0.57), Vector3(1.5, 0.72, 0.05), BLACK)
	for i in 3:
		mesh.box(Vector3(0, 0.82 - i * 0.15, 0.6), Vector3([0.95, 1.2, 0.62][i], 0.05, 0.02), GOLD)
	mesh.box(Vector3(0, 1.33, -0.1), Vector3(1.05, 0.2, 0.85), WHITE, true)
	mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3(0, 1.42, -0.1))
	# Cut at the chest, with a jacket, a bow tie and hair down to the collar.
	MonumentModels._body(mesh, [[0.0, 0.16, 0.13, 0.0], [0.1, 0.3, 0.17, 0.0], [0.26, 0.38, 0.19, 0.0], [0.36, 0.28, 0.16, 0.0], [0.43, 0.13, 0.12, 0.0]], bronze, 12)
	for side: float in [-1.0, 1.0]:
		mesh.loft([PackedVector3Array([Vector3(side * 0.03, 0.06, 0.17), Vector3(side * 0.1, 0.08, 0.17), Vector3(side * 0.07, 0.08, 0.1)]),
				PackedVector3Array([Vector3(side * 0.12, 0.28, 0.2), Vector3(side * 0.25, 0.28, 0.16), Vector3(side * 0.16, 0.28, 0.1)]),
				PackedVector3Array([Vector3(side * 0.08, 0.42, 0.13), Vector3(side * 0.16, 0.42, 0.08), Vector3(side * 0.1, 0.42, 0.04)])] as Array[PackedVector3Array], light)
		mesh.ball(Vector3(side * 0.06, 0.36, 0.17), Vector3(0.1, 0.07, 0.05), shade, 6, 4, false)
	var head := Vector3(0, 0.74, 0.04)
	MonumentModels._head(mesh, head, light, shade)
	for side: float in [-1.0, 1.0]:
		mesh.ball(head + Vector3(side * 0.23, -0.02, -0.05), Vector3(0.16, 0.4, 0.34), shade, 8, 6)
		mesh.ball(head + Vector3(side * 0.24, -0.18, -0.03), Vector3(0.17, 0.18, 0.24), bronze, 7, 5, false)
		MonumentModels._limb(mesh, [head + Vector3(0, -0.09, 0.255), head + Vector3(side * 0.09, -0.12, 0.235), head + Vector3(side * 0.12, -0.21, 0.2)] as Array[Vector3], [0.03, 0.03, 0.012] as Array[float], shade, 5)
	mesh.ball(head + Vector3(0, -0.23, 0.18), Vector3(0.13, 0.16, 0.12), shade, 6, 5, false)
	mesh.transform = Transform3D.IDENTITY


static func _square(y: float, half: float) -> PackedVector3Array:
	return MonumentModels._square(0, y, half)
