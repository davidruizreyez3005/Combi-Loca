class_name PlaygroundModels
extends RefCounted
## The big toys every child of Neza knows, and the old locomotive of the park, as original
## cartoon models shaped after photos. docs/VERIFY.md lists the sources. The front faces +Z.

const CREAM := Color("fff3d6")
const DARK := Color("2a1c33")
const GRAY := Color("cfc5c2")
const GOLD := Color("f0b83c")
const ORANGE := Color("e8623a")
const GREEN := Color("1f9a5f")
const POOL := Color("8fdcf0")
const WOOD := Color("9a6a48")


## A yellow parasol over a round table, as in all these parks.
static func _parasol(mesh: MeshBuilder, at: Vector3) -> void:
	mesh.cylinder(at, at + Vector3(0, 2.6, 0), 0.06, 5, CREAM)
	mesh.lathe(at + Vector3(0, 2.4, 0), [Vector2(1.5, 0.0), Vector2(0.7, 0.35), Vector2(0.0, 0.7)] as Array[Vector2], 6, Color("ffc53d"))
	mesh.cylinder(at + Vector3(0, 0.7, 0), at + Vector3(0, 0.78, 0), 0.6, 8, CREAM)


## El Pulpo: a tan octopus with worried eyes on a high platform. Its arms are slides and legs
## with rings painted on them.
static func octopus(mesh: MeshBuilder) -> void:
	var tan_color := Color("d2a878")
	var shade := Color("a8794f")
	var ring := Color("b8552f")
	var chute := Color("dfe6ee")
	mesh.lathe(Vector3.ZERO, [Vector2(8.2, 0.0), Vector2(8.2, 0.05), Vector2(0.0, 0.06)] as Array[Vector2], 20, Color("ee9a90"), false)
	mesh.box(Vector3(0, 0.05, 6.2), Vector3(2.6, 0.05, 6.6), CREAM)
	# Platform, eight pillars and the head on top of them.
	mesh.lathe(Vector3.ZERO, [Vector2(1.5, 2.9), Vector2(2.0, 3.1), Vector2(2.05, 3.45), Vector2(1.7, 3.5)] as Array[Vector2], 16, shade)
	mesh.lathe(Vector3.ZERO, [Vector2(0.95, 3.45), Vector2(1.0, 5.6)] as Array[Vector2], 10, DARK, false)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8
		var out := Vector3(cos(angle), 0, sin(angle))
		MonumentModels._limb(mesh, [out * 1.72 + Vector3(0, 3.4, 0), out * 1.68 + Vector3(0, 4.4, 0), out * 1.62 + Vector3(0, 5.4, 0)] as Array[Vector3], [0.36, 0.3, 0.52] as Array[float], tan_color, 6)
	mesh.lathe(Vector3.ZERO, [Vector2(1.35, 5.15), Vector2(1.98, 5.25), Vector2(2.02, 5.9), Vector2(1.85, 6.8), Vector2(1.35, 7.6), Vector2(0.7, 8.05), Vector2(0.0, 8.2)] as Array[Vector2], 18, tan_color)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.72, 6.1, 1.78)
		mesh.ball(eye, Vector3(0.62, 0.86, 0.34), CREAM, 10, 7)
		mesh.ball(eye + Vector3(side * 0.03, 0.14, 0.16), Vector3(0.32, 0.4, 0.12), DARK, 8, 5, false)
		mesh.ball(eye + Vector3(side * 0.09, 0.24, 0.22), Vector3(0.1, 0.12, 0.05), Color.WHITE, 5, 3, false)
		MonumentModels._limb(mesh, [eye + Vector3(-side * 0.32, 0.68, -0.06), eye + Vector3(side * 0.05, 0.78, -0.12), eye + Vector3(side * 0.36, 0.6, -0.3)] as Array[Vector3], [0.03, 0.05, 0.03] as Array[float], shade, 5)
	# Four slides and, between them, four legs.
	for i in 8:
		var angle := TAU * i / 8 + PI / 2
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-out.z, 0, out.x)
		var path: Array[Vector3] = []
		if i % 2 == 0:
			for p: Vector2 in [Vector2(1.7, 3.1), Vector2(2.7, 2.72), Vector2(4.2, 1.6), Vector2(5.7, 0.62), Vector2(6.8, 0.3), Vector2(7.6, 0.28)]:
				path.append(out * p.x + Vector3(0, p.y, 0))
			MonumentModels._limb(mesh, path, [0.34, 0.36, 0.36, 0.34, 0.32, 0.2] as Array[float], tan_color, 6)
			for k in path.size() - 1:
				var a := path[k] + Vector3(0, 0.36, 0)
				var b := path[k + 1] + Vector3(0, 0.36 if k < 4 else 0.24, 0)
				mesh.quad(a - across * 0.42, a + across * 0.42, b + across * 0.42, b - across * 0.42, chute if k % 2 == 0 else chute.darkened(0.06))
				for side: float in [-1.0, 1.0]:
					mesh.ribbon(a + across * side * 0.44, b + across * side * 0.44, Vector3(0, 0.26, 0), tan_color.lightened(0.1))
		else:
			var curl := 0.7 if i % 4 == 1 else -0.7
			for p: Vector3 in [Vector3(1.6, 3.15, 0), Vector3(2.9, 2.5, 0), Vector3(4.2, 1.3, 0.1), Vector3(5.4, 0.45, 0.5), Vector3(6.4, 0.28, 1.2), Vector3(6.7, 0.24, 2.1)]:
				path.append(out * p.x + across * p.z * curl + Vector3(0, p.y, 0))
			MonumentModels._limb(mesh, path, [0.42, 0.42, 0.38, 0.32, 0.24, 0.1] as Array[float], tan_color, 6)
			for k in 5:
				var t := 0.35 + k * 0.7
				var at := path[int(t)].lerp(path[int(t) + 1], t - int(t))
				for side: float in [-1.0, 1.0]:
					var spot := at + across * side * (0.37 - k * 0.02)
					mesh.cylinder(spot, spot + across * side * 0.05, 0.19 - k * 0.016, 6, ring)
					mesh.cylinder(spot + across * side * 0.02, spot + across * side * 0.075, 0.1 - k * 0.008, 5, tan_color.lightened(0.2))
	_parasol(mesh, Vector3(-5.6, 0, -9.0))
	_parasol(mesh, Vector3(5.6, 0, -9.0))
	# The red gate posts of the entrance.
	for side: float in [-1.0, 1.0]:
		for i in 6:
			mesh.cylinder(Vector3(side * (2.2 + i * 0.85), 0, 9.6), Vector3(side * (2.2 + i * 0.85), 3.2 if i == 0 else 1.7, 9.6), 0.11, 6, Color("d8504a"), -1.0, Color("f0887c"))
		mesh.box(Vector3(side * 4.4, 0.5, 9.6), Vector3(4.6, 0.12, 0.08), Color("d8504a"))


## El Barquito: a white ship with a green stripe and gray sails in a shallow pool. The bow is
## at +Z. The hull follows the outline in the map, about 15 m long.
static func ship(mesh: MeshBuilder) -> void:
	var white := Color("f7f3ea")
	mesh.box(Vector3(0, 0.05, 0), Vector3(15.4, 0.1, 32), CREAM)
	mesh.box(Vector3(0, 0.08, 0.6), Vector3(14.6, 0.1, 29), POOL)
	mesh.box(Vector3(0, 0.1, -12.2), Vector3(14.6, 0.1, 6.4), Color("e58a70"))
	# One ring of the hull. The bow climbs and reaches forward with height.
	var level := func(y: float) -> PackedVector3Array:
		var wide := 2.0 + minf(y, 3.0) * 0.3
		var tip := 4.4 + y * 1.0
		var out := PackedVector3Array()
		for p: Vector2 in [Vector2(0.72, -6.0 - y * 0.12), Vector2(1.0, -4.2), Vector2(1.0, -1.0), Vector2(0.92, 1.4), Vector2(0.62, tip * 0.68), Vector2(0.0, tip),
				Vector2(-0.62, tip * 0.68), Vector2(-0.92, 1.4), Vector2(-1.0, -1.0), Vector2(-1.0, -4.2), Vector2(-0.72, -6.0 - y * 0.12)]:
			var lift := 1.0 + 0.62 * pow(maxf(p.y, 0.0) / tip, 2.0)
			out.append(Vector3(p.x * wide, y * lift, p.y))
		return out
	var bands := [[0.0, 0.7, ORANGE], [0.7, 1.5, white], [1.5, 2.3, GREEN], [2.3, 3.5, white]]
	for band: Array in bands:
		mesh.loft([level.call(band[0]), level.call(band[1])] as Array[PackedVector3Array], band[2], false, true)
	# Rails of orange posts around the deck.
	var edge: PackedVector3Array = level.call(3.5)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		if absf(a.z) > 5.9 and absf(b.z) > 5.9 and a.z < 0:
			continue
		for up: float in [0.35, 0.7]:
			mesh.ribbon(a + Vector3(0, up, 0), b + Vector3(0, up, 0), Vector3(0, 0.08, 0), ORANGE)
		for k in 3:
			var at := a.lerp(b, k / 3.0)
			mesh.box(at + Vector3(0, 0.38, 0), Vector3(0.08, 0.76, 0.08), ORANGE)
	# The green cabin leans out over the stern, with three round-topped windows.
	mesh.prism(PackedVector3Array([Vector3(-1.9, 2.6, -3.0), Vector3(1.9, 2.6, -3.0), Vector3(1.75, 2.6, -6.4), Vector3(-1.75, 2.6, -6.4)]),
			PackedVector3Array([Vector3(-2.2, 5.6, -2.8), Vector3(2.2, 5.6, -2.8), Vector3(2.3, 5.9, -7.2), Vector3(-2.3, 5.9, -7.2)]), GREEN, true, CREAM)
	for i in 3:
		var arch := PackedVector2Array()
		for k in 7:
			arch.append(Vector2(cos(PI * k / 6) * 0.42, 0.45 + sin(PI * k / 6) * 0.42))
		arch.append(Vector2(-0.42, -0.6))
		arch.append(Vector2(0.42, -0.6))
		mesh.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.24), Vector3((i - 1) * 1.15, 4.3, -6.86))
		mesh.cutout(arch, 0.02, 0.1, CREAM, ORANGE, false)
		mesh.box(Vector3(0, 0.05, 0.08), Vector3(0.06, 1.3, 0.03), ORANGE)
		mesh.box(Vector3(0, 0.1, 0.08), Vector3(0.8, 0.06, 0.03), ORANGE)
	mesh.transform = Transform3D.IDENTITY
	for x: float in [-2.2, 2.2]:
		mesh.ribbon(Vector3(x, 6.2, -2.8), Vector3(x, 6.5, -7.1), Vector3(0, 0.09, 0), ORANGE)
		for i in 5:
			mesh.box(Vector3(x, 5.95 + i * 0.07, -2.9 - i * 1.03), Vector3(0.08, 0.65, 0.08), ORANGE)
	mesh.ribbon(Vector3(-2.2, 6.5, -7.1), Vector3(2.2, 6.5, -7.1), Vector3(0, 0.09, 0), ORANGE)
	# The mast with three full sails, a lookout and a flag.
	mesh.cylinder(Vector3(0, 3.4, -0.6), Vector3(0, 15.6, -0.6), 0.14, 7, WOOD, 0.09, WOOD, true)
	var sails := [[4.9, 3.2, 5.8], [8.2, 2.8, 4.8], [11.1, 2.3, 3.6]]
	for sail: Array in sails:
		var low: float = sail[0]
		var tall: float = sail[1]
		var wide: float = sail[2]
		mesh.cylinder(Vector3(-wide * 0.5, low + tall, -0.45), Vector3(wide * 0.5, low + tall, -0.45), 0.07, 5, WOOD)
		mesh.cylinder(Vector3(-wide * 0.54, low, -0.45), Vector3(wide * 0.54, low, -0.45), 0.07, 5, WOOD)
		for i in 6:
			for k in 3:
				var bulge := func(u: float, v: float) -> Vector3:
					return Vector3((u - 0.5) * wide * lerpf(1.08, 0.98, v), low + v * tall, -0.4 + sin(v * PI) * 0.85)
				var a: Vector3 = bulge.call(i / 6.0, k / 3.0)
				var b: Vector3 = bulge.call((i + 1) / 6.0, k / 3.0)
				var c: Vector3 = bulge.call((i + 1) / 6.0, (k + 1) / 3.0)
				var d: Vector3 = bulge.call(i / 6.0, (k + 1) / 3.0)
				var tint := Color("f0f4f8") if i % 2 == 0 else Color("dde5ee")
				mesh.quad(a, b, c, d, tint)
				mesh.quad(b, a, d, c, tint.darkened(0.12))
	mesh.cylinder(Vector3(0, 14.2, -0.6), Vector3(0, 15.1, -0.6), 0.5, 9, GOLD, 0.6, CREAM, true)
	mesh.ribbon(Vector3(0, 15.5, -0.6), Vector3(0, 15.3, 0.6), Vector3(0, 0.6, 0), Color("ffe04a"))
	# Stairs on one side and a yellow slide on the other.
	for i in 9:
		mesh.box(Vector3(2.9, 0.35 + i * 0.36, -0.4 - i * 0.36), Vector3(1.1, 0.12, 0.4), DARK)
	for x: float in [2.4, 3.4]:
		mesh.ribbon(Vector3(x, 0.9, -0.2), Vector3(x, 4.2, -3.5), Vector3(0, 0.12, 0), DARK)
	mesh.quad(Vector3(-5.6, 0.25, 0.4), Vector3(-5.6, 0.25, 1.4), Vector3(-2.7, 3.0, 1.4), Vector3(-2.7, 3.0, 0.4), Color("ffc53d"))
	for z: float in [0.4, 1.4]:
		mesh.ribbon(Vector3(-5.6, 0.25, z), Vector3(-2.7, 3.0, z), Vector3(0, 0.35, 0), GOLD)
	# Hoops that spray water, and a tall mushroom shower.
	for i in 5:
		var hoop: Array[Vector3] = []
		var thick: Array[float] = []
		for k in 13:
			var angle := PI * k / 12
			hoop.append(Vector3(-4.8 + cos(angle) * 1.3, sin(angle) * 2.5, 7.5 + i * 1.1))
			thick.append(0.09)
		MonumentModels._limb(mesh, hoop, thick, [Color("57b947"), Color("e8623a"), Color("d84a8a"), Color("f0b83c"), Color("7a4fd0")][i], 5)
	mesh.cylinder(Vector3(4.6, 0, 6.4), Vector3(4.6, 4.2, 6.4), 0.16, 7, CREAM, -1.0, CREAM, true)
	mesh.lathe(Vector3(4.6, 3.6, 6.4), [Vector2(0.5, 0.0), Vector2(1.0, 0.1), Vector2(1.0, 0.3), Vector2(0.75, 0.32), Vector2(0.75, 1.2), Vector2(1.1, 1.22), Vector2(0.0, 1.95)] as Array[Vector2], 10, ORANGE)
	for i in 8:
		var angle := TAU * i / 8
		var at := Vector3(4.6 + cos(angle) * 0.95, 0.1, 6.4 + sin(angle) * 0.95)
		mesh.cylinder(at, at + Vector3(0, 3.6, 0), 0.03, 3, Color("e8fbff"))
	# A palapa of dry palm leaves behind the ship.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(4.2 + x, 0, -12.6 + z), Vector3(4.2 + x, 2.6, -12.6 + z), 0.12, 6, WOOD)
	mesh.lathe(Vector3(4.2, 2.2, -12.6), [Vector2(2.7, 0.0), Vector2(2.6, 0.25), Vector2(1.6, 1.3), Vector2(0.6, 2.3), Vector2(0.0, 2.6)] as Array[Vector2], 11, Color("c9a878"))
	for i in 11:
		var angle := TAU * (i + 0.5) / 11
		mesh.triangle(Vector3(4.2 + cos(angle - 0.2) * 2.7, 2.3, -12.6 + sin(angle - 0.2) * 2.7), Vector3(4.2 + cos(angle) * 2.8, 1.8, -12.6 + sin(angle) * 2.8), Vector3(4.2 + cos(angle + 0.2) * 2.7, 2.3, -12.6 + sin(angle + 0.2) * 2.7), Color("a88458"))
	_parasol(mesh, Vector3(-4.4, 0.1, -12.8))


## El Castillito: gray blocks, two round towers with teal crowns and pointed roofs, brick
## teeth on the walls, and a painted dragon and ogre that are my own drawings.
static func castle(mesh: MeshBuilder) -> void:
	var stone := Color("cfd0d8")
	var brick := Color("b8503a")
	var teal := Color("4f8c9a")
	var blocks := Toon.mark_uv("blocks")
	mesh.box(Vector3(0, 3.1, -1), Vector3(20, 6.2, 9), stone, true, GRAY)
	# Painted stones on all sides, a hand in front of the wall.
	for i in 2:
		mesh.quad(Vector3(10 - i * 10, 0, -5.53), Vector3(-i * 10.0, 0, -5.53), Vector3(-i * 10.0, 6.2, -5.53), Vector3(10 - i * 10, 6.2, -5.53), Color.WHITE, blocks)
		mesh.quad(Vector3(i * 10 - 10, 0, 3.52), Vector3(i * 10, 0, 3.52), Vector3(i * 10, 6.2, 3.52), Vector3(i * 10 - 10, 6.2, 3.52), Color.WHITE, blocks)
	mesh.quad(Vector3(10.03, 0, 3.5), Vector3(10.03, 0, -5.5), Vector3(10.03, 6.2, -5.5), Vector3(10.03, 6.2, 3.5), Color.WHITE, blocks)
	mesh.quad(Vector3(-10.03, 0, -5.5), Vector3(-10.03, 0, 3.5), Vector3(-10.03, 6.2, 3.5), Vector3(-10.03, 6.2, -5.5), Color.WHITE, blocks)
	LandmarkModels._sign(mesh, Vector2(-8.0, 0.4), Vector2(-2.3, 4.9), 3.55, "dragon")
	LandmarkModels._sign(mesh, Vector2(3.1, 0), Vector2(7.0, 4.8), 3.55, "ogre")
	for i in 13:
		for z: float in [3.2, -5.2]:
			mesh.box(Vector3(-8.7 + i * 1.45, 6.5, z), Vector3(0.75, 0.65, 0.6), brick, z > 0)
	for i in 5:
		for x: float in [-9.7, 9.7]:
			mesh.box(Vector3(x, 6.5, 1.6 - i * 1.5), Vector3(0.6, 0.65, 0.75), brick)
	# Towers at the front corners.
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 9.6, 0, 2.6)
		mesh.lathe(at, [Vector2(2.1, 0), Vector2(1.95, 7.2), Vector2(2.4, 7.7)] as Array[Vector2], 14, stone)
		for row in 9:
			mesh.lathe(at, [Vector2(2.13 - row * 0.016, 0.75 + row * 0.75), Vector2(2.13 - row * 0.016, 0.82 + row * 0.75)] as Array[Vector2], 14, Color("8d8fa0"), false)
		mesh.lathe(at, [Vector2(2.4, 7.7), Vector2(2.5, 7.8), Vector2(2.5, 8.9), Vector2(2.1, 8.95)] as Array[Vector2], 14, teal)
		for i in 8:
			var angle := TAU * i / 8
			mesh.box(at + Vector3(cos(angle) * 2.25, 9.15, sin(angle) * 2.25), Vector3(0.55, 0.5, 0.55), brick)
		mesh.lathe(at, [Vector2(2.0, 8.9), Vector2(1.0, 11.0), Vector2(0.0, 13.2)] as Array[Vector2], 12, Color("e6bf94"))
		mesh.cylinder(at + Vector3(0, 13.0, 0), at + Vector3(0, 14.2, 0), 0.05, 4, DARK)
		mesh.box(at + Vector3(side * 0.2, 5.4, 2.02), Vector3(0.9, 1.5, 0.12), DARK)
		mesh.box(at + Vector3(side * 0.2, 5.4, 2.1), Vector3(0.06, 1.5, 0.05), GOLD)
	# The rounded gate house in the middle.
	var plan := PackedVector2Array([Vector2(-2.6, 3.5), Vector2(-2.1, 4.9), Vector2(-1.3, 5.6), Vector2(1.3, 5.6), Vector2(2.1, 4.9), Vector2(2.6, 3.5)])
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for p in plan:
		low.append(Vector3(p.x, 0, p.y))
		high.append(Vector3(p.x, 3.9, p.y))
	low.append_array(PackedVector3Array([Vector3(2.6, 0, 2.6), Vector3(-2.6, 0, 2.6)]))
	high.append_array(PackedVector3Array([Vector3(2.6, 3.9, 2.6), Vector3(-2.6, 3.9, 2.6)]))
	mesh.prism(low, high, stone, true, GRAY)
	LandmarkModels._sign(mesh, Vector2(-1.3, 0), Vector2(1.3, 3.9), 5.63, "castle_door")
	for row in 5:
		var y := 0.75 + row * 0.72
		for i: int in [0, 1, 3, 4]:
			var a := Vector3(plan[i].x, y, plan[i].y)
			var b := Vector3(plan[i + 1].x, y, plan[i + 1].y)
			var away := Vector3(a.z - b.z, 0, b.x - a.x).normalized() * 0.02
			if away.z < 0:
				away = -away
			mesh.quad(a + away, b + away, b + away + Vector3(0, 0.06, 0), a + away + Vector3(0, 0.06, 0), Color("8d8fa0"))
	for p: Vector2 in [Vector2(-2.3, 4.2), Vector2(-1.7, 5.1), Vector2(-0.7, 5.45), Vector2(0.7, 5.45), Vector2(1.7, 5.1), Vector2(2.3, 4.2)]:
		mesh.box(Vector3(p.x, 4.15, p.y), Vector3(0.6, 0.55, 0.5), brick)
	for side: float in [-1.0, 1.0]:
		LandmarkModels._hedge(mesh, Vector3(side * 5.4, 0.3, 4.3), Vector3(3.4, 0.6, 0.8))


## Locomotive 272, a small coal burner with eight driving wheels that now rests in the park.
## The nose is at +Z.
static func locomotive(mesh: MeshBuilder) -> void:
	var black := Color("4a4358")
	var steel := Color("8b8798")
	var red := Color("d8263f")
	mesh.box(Vector3(0, 0.12, 0), Vector3(4.2, 0.24, 18), Color("b9a89a"), false, GRAY)
	for i in 18:
		mesh.box(Vector3(0, 0.3, -8.3 + i * 0.98), Vector3(2.3, 0.14, 0.3), WOOD)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.62, 0.44, 0), Vector3(0.12, 0.16, 17.8), steel)
	var wheel := func(side: float, z: float, radius: float) -> void:
		var x := side * 0.62
		mesh.cylinder(Vector3(x, 0.52 + radius, z), Vector3(x + side * 0.16, 0.52 + radius, z), radius, 14, black, -1.0, red, true)
		mesh.cylinder(Vector3(x + side * 0.1, 0.52 + radius, z), Vector3(x + side * 0.2, 0.52 + radius, z), radius * 0.36, 8, CREAM)
		for k in 4:
			var angle := PI * k / 4
			var way := Vector3(0, cos(angle), sin(angle)) * radius * 0.82
			var middle := Vector3(x + side * 0.175, 0.52 + radius, z)
			mesh.quad(middle - way - way.cross(Vector3.RIGHT).normalized() * 0.04 * side, middle - way + way.cross(Vector3.RIGHT).normalized() * 0.04 * side, middle + way + way.cross(Vector3.RIGHT).normalized() * 0.04 * side, middle + way - way.cross(Vector3.RIGHT).normalized() * 0.04 * side, CREAM)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			wheel.call(side, 3.3 - i * 1.12, 0.5)
		wheel.call(side, 5.6, 0.33)
		for z: float in [-4.6, -5.5, -7.0, -7.9]:
			wheel.call(side, z, 0.33)
		# Rods, and the cylinder that pushes them.
		mesh.box(Vector3(side * 0.95, 1.0, 1.6), Vector3(0.07, 0.14, 3.6), steel)
		mesh.box(Vector3(side * 1.0, 1.08, 3.4), Vector3(0.07, 0.1, 2.6), CREAM)
		mesh.cylinder(Vector3(side * 0.98, 1.12, 4.6), Vector3(side * 0.98, 1.12, 5.7), 0.34, 10, black, -1.0, red, true)
		mesh.box(Vector3(side * 1.05, 1.75, 2.0), Vector3(0.5, 0.08, 6.4), red)
		mesh.cylinder(Vector3(side * 0.84, 2.75, 0.2), Vector3(side * 0.84, 2.75, 5.8), 0.04, 5, GOLD)
	mesh.box(Vector3(0, 1.25, 1.4), Vector3(0.9, 0.7, 8.2), black)
	# Boiler with golden bands, chimney, bell, domes and lamp.
	mesh.cylinder(Vector3(0, 2.4, -0.6), Vector3(0, 2.4, 6.2), 0.86, 14, black, -1.0, steel, true)
	for z: float in [0.4, 1.9, 3.4, 4.9]:
		mesh.cylinder(Vector3(0, 2.4, z), Vector3(0, 2.4, z + 0.09), 0.885, 14, GOLD)
	mesh.cylinder(Vector3(0, 2.4, 6.2), Vector3(0, 2.4, 6.3), 0.68, 12, red, -1.0, black)
	mesh.lathe(Vector3(0, 3.1, 5.5), [Vector2(0.3, 0), Vector2(0.24, 0.3), Vector2(0.27, 1.1), Vector2(0.42, 1.2), Vector2(0.42, 1.36), Vector2(0.3, 1.36)] as Array[Vector2], 10, black)
	for z: float in [3.9, 1.4]:
		mesh.lathe(Vector3(0, 3.1, z), [Vector2(0.44, 0), Vector2(0.42, 0.5), Vector2(0.26, 0.78), Vector2(0.0, 0.86)] as Array[Vector2], 10, black if z > 2 else GOLD)
	mesh.cylinder(Vector3(0, 3.2, 2.7), Vector3(0, 3.75, 2.7), 0.04, 4, steel)
	mesh.lathe(Vector3(0, 3.42, 2.7), [Vector2(0.24, 0), Vector2(0.16, 0.12), Vector2(0.12, 0.32), Vector2(0.0, 0.38)] as Array[Vector2], 8, GOLD)
	mesh.box(Vector3(0, 3.5, 6.0), Vector3(0.5, 0.55, 0.5), black, true)
	mesh.cylinder(Vector3(0, 3.5, 6.25), Vector3(0, 3.5, 6.33), 0.2, 10, Color("fff0b8"))
	# Cowcatcher.
	mesh.box(Vector3(0, 1.25, 6.5), Vector3(2.2, 0.3, 0.3), red, true)
	for i in 9:
		var x := (i - 4) / 4.0
		mesh.cylinder(Vector3(x, 1.15, 6.6), Vector3(x * 0.95, 0.5, 7.9 - absf(x) * 0.9), 0.05, 4, red)
	mesh.cylinder(Vector3(-1, 0.52, 7.0), Vector3(0, 0.52, 7.95), 0.06, 4, red)
	mesh.cylinder(Vector3(1, 0.52, 7.0), Vector3(0, 0.52, 7.95), 0.06, 4, red)
	# Cab with its number.
	mesh.box(Vector3(0, 2.5, -1.7), Vector3(2.5, 2.3, 2.2), black, true)
	mesh.box(Vector3(0, 3.85, -1.8), Vector3(2.9, 0.2, 2.9), red, true)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 1.24, 3.05, -1.7), Vector3(0.06, 0.9, 1.3), Color("ffc98a"))
		mesh.box(Vector3(side * 1.27, 3.05, -1.7), Vector3(0.06, 0.95, 0.08), black)
		var a := Vector3(side * 1.28, 1.6, -1.7 + side * 0.8)
		var b := Vector3(side * 1.28, 1.6, -1.7 - side * 0.8)
		mesh.quad(a, b, b + Vector3(0, 0.8, 0), a + Vector3(0, 0.8, 0), Color.WHITE, Toon.mark_uv("number_272"))
	# The tender, full of coal.
	mesh.box(Vector3(0, 1.95, -6.2), Vector3(2.3, 1.6, 4.4), black, true)
	mesh.box(Vector3(0, 1.32, -6.2), Vector3(2.4, 0.16, 4.6), red)
	mesh.box(Vector3(0, 2.7, -6.2), Vector3(2.36, 0.1, 4.46), GOLD)
	for i in 9:
		mesh.ball(Vector3(-0.7 + (i % 3) * 0.7, 2.8, -4.9 - (i / 3) * 1.1), Vector3(0.95, 0.7, 1.2), DARK if i % 2 == 0 else black, 5, 3, false)
