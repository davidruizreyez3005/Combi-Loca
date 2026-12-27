class_name LandmarkModels
extends RefCounted
## Landmarks of Neza as simple original models. Only the size of the footprints comes
## from OpenStreetMap. Everything in DRAFTS has an invented shape, until somebody who
## knows the place corrects it with a photo. The front faces +Z.

const COYOTE_BASE := 5.2
const DRAFTS := ["palacio", "catedral", "estadio", "utn", "parque_pueblo", "ciudad_jardin"]
const RED := Color("e0242f")
const RED_SHADE := Color("b81a35")
const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const GLASS := Color("4a5a86")
const STONE := Color("e3cdbd")


static func build(id: String) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	match id:
		"coyote": return coyote(21.0)
		"palacio": _palace(mesh)
		"catedral": _cathedral(mesh)
		"estadio": _stadium(mesh)
		"utn": _university(mesh)
		"parque_pueblo": _park_gate(mesh)
		"ciudad_jardin": _garden_city(mesh)
	return mesh


## A stand-in for the Coyote en Ayuno: a red faceted head that looks up at the sky,
## toward the east. It is drawn from a written description, not copied from the work.
static func coyote(height: float) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.6, 0), COYOTE_BASE, 16, STONE, -1.0, Color("cfc5c2"), true)
	mesh.cylinder(Vector3(0, 0.6, 0), Vector3(0, 1.5, 0), 4.0, 16, STONE, 3.7, Color("e9dccf"), true)
	# Designed 20 units tall with forward toward -Z, then turned to face east (+X).
	var scale := (height - 1.5) / 20.0
	mesh.transform = Transform3D(Basis(Vector3.UP, -PI / 2).scaled(Vector3.ONE * scale), Vector3(0, 1.5, 0))
	var shape := func(points: Array, x: float, edge: float, face: float, inset: float) -> void:
		mesh.slab(PackedVector2Array(points), x, edge, face, inset, RED, RED_SHADE)
	# Chest and neck.
	shape.call([Vector2(-3.6, 0), Vector2(2.9, 0), Vector2(2.5, 4.2), Vector2(0.9, 8.6), Vector2(-3.4, 9.8), Vector2(-4.4, 5.0)], 0.0, 0.7, 1.9, 0.35)
	# Skull.
	shape.call([Vector2(-3.9, 8.6), Vector2(0.4, 7.4), Vector2(2.8, 10.2), Vector2(2.6, 13.6), Vector2(-0.6, 14.4), Vector2(-3.6, 12.6)], 0.0, 0.8, 2.3, 0.4)
	# Upper snout, raised to the sky.
	shape.call([Vector2(0.6, 11.4), Vector2(3.0, 11.2), Vector2(6.6, 18.4), Vector2(6.0, 20.0), Vector2(4.8, 19.6), Vector2(0.4, 14.0)], 0.0, 0.5, 1.25, 0.3)
	# Lower jaw, open.
	shape.call([Vector2(1.6, 8.6), Vector2(3.0, 9.0), Vector2(7.3, 14.6), Vector2(6.9, 15.4), Vector2(2.6, 11.2)], 0.0, 0.35, 0.95, 0.3)
	for side: float in [-1.0, 1.0]:
		# Ears laid back, and the eye.
		shape.call([Vector2(-2.6, 12.2), Vector2(-0.4, 13.6), Vector2(-4.4, 18.2)], side * 1.7, 0.2, 0.55, 0.45)
		var eye: Array = [Vector2(0.4, 11.6), Vector2(1.5, 12.0), Vector2(1.7, 12.9), Vector2(0.7, 12.6)]
		mesh.slab(PackedVector2Array(eye), side * 1.95, 0.35, 0.38, 0.1, CREAM, Color("ffc53d"), false)
	# Fangs.
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(side * 0.45, 17.0, -6.0), Vector3(side * 0.45, 16.0, -6.6), 0.28, 5, CREAM, 0.0)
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


static func _flag(mesh: MeshBuilder, at: Vector3, height: float, color: Color) -> void:
	mesh.cylinder(at, at + Vector3(0, height, 0), 0.12, 6, Color("e9e2ee"), 0.07)
	mesh.ribbon(at + Vector3(0, height - 1.2, 0), at + Vector3(3.2, height - 1.3, 0.4), Vector3(0, 1.9, 0), color)


## Footprint on the map: 70 by 35 m.
static func _palace(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.6, 0), Vector3(74, 1.2, 38), STONE, true)
	for wing: Array in [[-24.0, 22.0], [24.0, 22.0]]:
		var center := Vector3(wing[0], 6.7, 0)
		mesh.box(center, Vector3(wing[1], 11, 32), CREAM, true, Color("cfc5c2"))
		_windows(mesh, center, Vector3(wing[1], 11, 32), 3, 6)
	mesh.box(Vector3(0, 7.7, -1.5), Vector3(26, 13, 29), Color("ff9d6b"), true, Color("cfc5c2"))
	mesh.box(Vector3(0, 6.5, 13.1), Vector3(20, 10, 0.3), GLASS)
	for i in 6:
		mesh.box(Vector3(-11 + i * 4.4, 6.9, 15.5), Vector3(0.9, 11.4, 0.9), CREAM, true)
	mesh.box(Vector3(0, 13.2, 14.5), Vector3(28, 1.4, 5), RED, true)
	for i in 5:
		mesh.box(Vector3(0, 0.12 + i * 0.24, 21.4 - i * 0.6), Vector3(24, 0.24, 0.7), Color("cfc5c2"))
	for i in 3:
		_flag(mesh, Vector3(-6 + i * 6, 0, 27), 14.0, StreetKit.FLAGS[i])


## Footprint on the map: 102 by 80 m, with its courtyard.
static func _cathedral(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.4, 4), Vector3(80, 0.8, 90), STONE, true)
	var white := Color("fff7ea")
	mesh.box(Vector3(0, 7.8, -6), Vector3(44, 14, 58), white, true)
	# A tall pitched roof.
	var ridge := 27.0
	for side: float in [-1.0, 1.0]:
		var low_front := Vector3(side * 25, 13, 25)
		var low_back := Vector3(side * 25, 13, -37)
		var high_front := Vector3(0, ridge, 25)
		var high_back := Vector3(0, ridge, -37)
		if side > 0:
			mesh.quad(low_front, low_back, high_back, high_front, Color("d9653b"))
		else:
			mesh.quad(low_back, low_front, high_front, high_back, Color("d9653b"))
	mesh.triangle(Vector3(-25, 13, 25), Vector3(25, 13, 25), Vector3(0, ridge, 25), white)
	mesh.triangle(Vector3(25, 13, -37), Vector3(-25, 13, -37), Vector3(0, ridge, -37), white)
	# Round window of colored glass and the doors.
	for i in 12:
		var a := TAU * i / 12
		var b := TAU * (i + 1) / 12
		mesh.triangle(Vector3(0, 18, 25.1), Vector3(cos(a), sin(a), 0) * 4.2 + Vector3(0, 18, 25.1),
				Vector3(cos(b), sin(b), 0) * 4.2 + Vector3(0, 18, 25.1), StreetKit.FLAGS[i % 5])
	for i in 3:
		mesh.box(Vector3(-9 + i * 9, 4.6, 23.2), Vector3(5, 7.6 if i == 1 else 6.0, 0.4), Color("8a5a33"), true)
	# Bell tower.
	mesh.box(Vector3(31, 18, 16), Vector3(9, 35, 9), white, true)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(31, 30, 16 + side * 4.55), Vector3(4, 6, 0.1), DARK)
		mesh.box(Vector3(31 + side * 4.55, 30, 16), Vector3(0.1, 6, 4), DARK)
	mesh.cylinder(Vector3(31, 35.5, 16), Vector3(31, 43, 16), 6.2, 4, Color("d9653b"), 0.0, white, true)
	mesh.box(Vector3(31, 45, 16), Vector3(0.6, 5, 0.6), Color("ffc53d"), true)
	mesh.box(Vector3(31, 45.8, 16), Vector3(2.8, 0.6, 0.6), Color("ffc53d"), true)


## Footprint on the map: 195 by 158 m.
static func _stadium(mesh: MeshBuilder) -> void:
	var oval := Vector2(97.5, 79.0)
	var bowl: Array[Vector2] = [Vector2(0.94, 0.0), Vector2(1.0, 9.0), Vector2(1.0, 14.0), Vector2(0.95, 14.0)]
	mesh.lathe(Vector3.ZERO, bowl, 32, CREAM, true, oval)
	# Rings of seats that step down to the pitch.
	for i in 6:
		var outer := 0.95 - i * 0.05
		var y := 14.0 - i * 2.1
		var ring: Array[Vector2] = [Vector2(outer, y), Vector2(outer - 0.05, y - 2.1)]
		mesh.lathe(Vector3.ZERO, ring, 32, [Color("2f7fd1"), RED, Color("ffc53d")][i % 3], false, oval)
	mesh.cylinder(Vector3(0, 0.2, 0), Vector3(0, 0.25, 0), 1.0, 4, StreetKit.GRASS)
	mesh.box(Vector3(0, 0.7, 0), Vector3(122, 1.4, 92), Color("5fae45"))
	for i in 7:
		mesh.box(Vector3(-45 + i * 15, 0.72, 0), Vector3(7.5, 1.4, 68), StreetKit.GRASS)
	for line: Array in [[0.0, 0.0, 0.5, 68.0], [-52.5, 0.0, 0.5, 68.0], [52.5, 0.0, 0.5, 68.0], [0.0, 34.0, 105.0, 0.5], [0.0, -34.0, 105.0, 0.5]]:
		mesh.box(Vector3(line[0], 0.74, line[1]), Vector3(line[2], 1.4, line[3]), CREAM)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 52.5, 2.7, 0), Vector3(0.3, 2.6, 7.4), CREAM, true)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := Vector3(x * 78, 0, z * 64)
			mesh.cylinder(foot, foot + Vector3(0, 40, 0), 1.0, 6, Color("a89a9a"), 0.6, DARK, true)
			mesh.box(foot + Vector3(0, 42, 0), Vector3(12, 6, 1.4), DARK, true)
			for i in 8:
				mesh.box(foot + Vector3(-4.2 + (i % 4) * 2.8, 40.6 + (i / 4) * 2.8, -z * 0.8), Vector3(2, 2, 0.3), Color("fff7b8"))


static func _university(mesh: MeshBuilder) -> void:
	for i in 3:
		var center := Vector3(0, 6.2, -26 + i * 26)
		var tint: Color = [Color("2d8f6f"), Color("4a8fe0"), Color("ff8a3d")][i]
		mesh.box(center, Vector3(60, 12, 12), CREAM, true, Color("cfc5c2"))
		_windows(mesh, center, Vector3(60, 12, 12), 3, 14)
		for level in 3:
			mesh.box(Vector3(0, 0.6 + level * 4.0, center.z + 7.2), Vector3(60, 0.9, 2.4), tint, true)
		for side: float in [-1.0, 1.0]:
			mesh.box(Vector3(side * 32.5, 7.2, center.z), Vector3(5, 14, 10), tint, true)
	mesh.box(Vector3(0, 0.1, 0), Vector3(74, 0.2, 76), StreetKit.GRASS)
	mesh.box(Vector3(0, 3.0, 44), Vector3(22, 4.4, 1.2), Color("2d8f6f"), true)
	mesh.quad(Vector3(-9, 1.4, 44.7), Vector3(9, 1.4, 44.7), Vector3(9, 4.6, 44.7), Vector3(-9, 4.6, 44.7), Color.WHITE, Toon.UV_NEZA)


static func _park_gate(mesh: MeshBuilder) -> void:
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 7, 4, 0), Vector3(2.2, 8, 2.2), Color("ff8a3d"), true)
		for i in 4:
			mesh.box(Vector3(side * 7, 1.2 + i * 1.9, 1.15), Vector3(1.5, 1.2, 0.15), StreetKit.FLAGS[i])
		mesh.box(Vector3(side * 17, 1.4, 0), Vector3(18, 2.8, 0.5), Color("2ec4b6"), true)
		mesh.box(Vector3(side * 2.8, 1.7, 0), Vector3(0.12, 3.4, 0.12), DARK)
		StreetKit.tree(mesh, Vector3(side * 13, 0, -5), 1.0, 0.3)
		StreetKit.tree(mesh, Vector3(side * 20, 0, -6), 0.7, 0.9)
	# A stepped arch.
	for i in 7:
		var x := -6 + i * 2.0
		mesh.box(Vector3(x, 8.2 + sin((i + 0.5) / 7 * PI) * 2.6, 0), Vector3(2.02, 1.5, 1.8), StreetKit.FLAGS[i % 5], true)
	mesh.quad(Vector3(-5, 6.2, 0.95), Vector3(5, 6.2, 0.95), Vector3(5, 8.4, 0.95), Vector3(-5, 8.4, 0.95), Color.WHITE, Toon.UV_NEZA)


static func _garden_city(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.3, 0), Vector3(50, 0.6, 26), STONE, true)
	for i in 5:
		var x := -18 + i * 9
		var tall := 12.0 + sin(i / 4.0 * PI) * 7.0
		mesh.cylinder(Vector3(x, 0.6, 0), Vector3(x, tall, 0), 0.6, 8, CREAM, 0.35, CREAM, true)
		# Shade sails.
		var color: Color = StreetKit.FLAGS[i]
		var top := Vector3(x, tall, 0)
		var a := Vector3(x - 5, tall - 5.5, 8)
		var b := Vector3(x + 5, tall - 4.0, 8)
		var c := Vector3(x + 5, tall - 5.5, -8)
		var d := Vector3(x - 5, tall - 4.0, -8)
		for edge: Array in [[a, b], [b, c], [c, d], [d, a]]:
			mesh.triangle(edge[0], edge[1], top, color)
			mesh.triangle(edge[1], edge[0], top - Vector3(0, 0.1, 0), color.darkened(0.3))
	for i in 6:
		StreetKit.tree(mesh, Vector3(-20 + i * 8, 0.6, -10 + (i % 2) * 19), 0.6, i / 6.0)
