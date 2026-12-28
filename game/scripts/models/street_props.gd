class_name StreetProps
extends RefCounted
## Things on the street and things the missions need. The front faces +Z, like a house.

const DARK := Color("2a1c33")
const CREAM := Color("fff3d6")
const WOOD := Color("c17f43")
const PINK := Color("ff4f8b")
const YELLOW := Color("ffd23f")
const TEAL := Color("2ec4b6")
const VIOLET := Color("8b5cf6")
const STEEL := Color("c2bccb")
const RED := Color("e8323f")
const LEAF := Color("4fa85a")


static func build(id: String, simple := false) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	if simple:
		mesh.max_sides = 6
	match id:
		"stall_fruit": _stall_fruit(mesh)
		"stall_clothes": _stall_clothes(mesh)
		"stall_stuff": _stall_stuff(mesh)
		"taco_stand": _taco_stand(mesh)
		"tamales_cart": _tamales_cart(mesh)
		"sound_wall": _sound_wall(mesh)
		"cake": _cake(mesh)
		"pozole": _pozole(mesh)
		"gas_cylinder": return gas_cylinder(Color("ff8a3d"), true)
		"plants": _plants(mesh)
		"trash_bags": _trash_bags(mesh)
		"tires": _tires(mesh)
		"bench": _bench(mesh)
		"kiosk": _kiosk(mesh)
		"bus_stop": _bus_stop(mesh)
		"street_lamp": StreetKit.street_lamp(mesh)
		"totem": _totem(mesh)
		"gas_station": _gas_station(mesh)
		"paletas_cart": _paletas_cart(mesh)
		"mexibus": _mexibus(mesh)
		"traffic_light": StreetKit.traffic_light(mesh, Transform3D.IDENTITY)
	return mesh


## The islands with pumps, as (x, z, width, depth). Everything else you can drive through.
const PUMP_ISLANDS := [Rect2(-5.6, -0.6, 4.0, 1.2), Rect2(1.6, -0.6, 4.0, 1.2)]


## A roof over two islands with pumps, and lines on the ground.
static func _gas_station(mesh: MeshBuilder) -> void:
	mesh.quad(Vector3(-7, 0.04, 5), Vector3(7, 0.04, 5), Vector3(7, 0.04, -5), Vector3(-7, 0.04, -5), Color("b9b0b4"))
	mesh.box(Vector3(0, 5.1, 0), Vector3(14, 0.9, 9), CREAM, true, Color("cfc5c2"))
	mesh.box(Vector3(0, 5.1, 0), Vector3(14.1, 0.34, 9.1), TEAL)
	for island: Rect2 in PUMP_ISLANDS:
		var center := island.get_center()
		mesh.box(Vector3(center.x, 0.12, center.y), Vector3(island.size.x, 0.24, island.size.y), YELLOW)
		mesh.box(Vector3(center.x, 2.4, center.y), Vector3(0.5, 4.6, 0.5), CREAM, true)
		for x: float in [-1.2, 1.2]:
			mesh.box(Vector3(center.x + x, 1.1, 0), Vector3(0.8, 1.75, 0.6), RED if x < 0 else TEAL, true, CREAM)
			for side: float in [-1.0, 1.0]:
				mesh.box(Vector3(center.x + x, 1.5, side * 0.31), Vector3(0.55, 0.4, 0.03), DARK)
				mesh.box(Vector3(center.x + x + 0.3, 0.95, side * 0.36), Vector3(0.1, 0.3, 0.12), DARK)


## Half a station of the bus line on the avenues: a long platform with glass sides under a gray
## roof that opens like a wing toward the bus lane (+X). 48 m long, as in the map.
static func _mexibus(mesh: MeshBuilder) -> void:
	var gray := Color("7f90b4")
	mesh.box(Vector3(0, 0.45, 0), Vector3(4.6, 0.9, 48), Color("cfc5c2"), true, Color("e3cdbd"))
	mesh.box(Vector3(2.31, 0.78, 0), Vector3(0.05, 0.16, 48), YELLOW)
	for i in 9:
		var z := -23.0 + i * 5.75
		mesh.box(Vector3(-1.9, 2.4, z), Vector3(0.22, 3.0, 0.22), gray)
		mesh.box(Vector3(1.7, 2.75, z), Vector3(0.18, 3.7, 0.18), gray)
	for i in 8:
		var z := -20.1 + i * 5.75
		mesh.box(Vector3(-1.9, 2.0, z), Vector3(0.08, 2.0, 5.3), Color("7fb4d8") if i % 2 == 0 else Color("a8d0e8"))
		if i % 2 == 0:
			mesh.box(Vector3(1.75, 1.9, z), Vector3(0.08, 1.8, 3.2), Color("d3dbe4"))
		else:
			for k in 4:
				mesh.box(Vector3(1.75, 1.15 + k * 0.4, z), Vector3(0.07, 0.07, 5.3), gray)
	# The roof: low at the back, high over the bus lane.
	mesh.loft([PackedVector3Array([Vector3(-2.5, 3.5, 24), Vector3(2.9, 4.6, 24), Vector3(2.9, 4.95, 24), Vector3(-2.5, 4.0, 24)]),
			PackedVector3Array([Vector3(-2.5, 3.5, -24), Vector3(2.9, 4.6, -24), Vector3(2.9, 4.95, -24), Vector3(-2.5, 4.0, -24)])] as Array[PackedVector3Array], Color("aab0c0"), false, true,
			[gray, CREAM, Color("c3c8d4"), Color("c3c8d4")] as Array[Color])
	for side: float in [-1.0, 1.0]:
		for x: float in [-1.6, 0.6]:
			mesh.box(Vector3(x, 1.55, side * 23.4), Vector3(0.5, 1.3, 0.7), DARK if x < 0 else RED, false, CREAM)
	for i in 3:
		var a := Vector3(2.93, 4.62, -13.0 + i * 16.0)
		var b := a - Vector3(0, 0, 6.4)
		mesh.quad(a + Vector3(0, -0.4, 0), b + Vector3(0, -0.4, 0), b + Vector3(0, 0.4, 0), a + Vector3(0, 0.4, 0), Color.WHITE, Toon.mark_uv("mexibus"))
		mesh.quad(b + Vector3(-0.04, -0.4, 0), a + Vector3(-0.04, -0.4, 0), a + Vector3(-0.04, 0.4, 0), b + Vector3(-0.04, 0.4, 0), DARK)


## The cart of the ice pops, with its umbrella.
static func _paletas_cart(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.75, 0), Vector3(1.2, 0.75, 0.8), Color("cdeffc"), true, CREAM)
	mesh.box(Vector3(0, 0.75, 0.41), Vector3(0.9, 0.3, 0.02), PINK)
	mesh.box(Vector3(0.75, 1.0, 0), Vector3(0.4, 0.06, 0.6), DARK)
	for x: float in [-0.4, 0.4]:
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(x, 0.24, side * 0.36), Vector3(x, 0.24, side * 0.44), 0.24, 9, DARK, -1.0, STEEL)
	mesh.cylinder(Vector3(-0.3, 1.1, 0), Vector3(-0.3, 2.3, 0), 0.03, 5, STEEL)
	mesh.cylinder(Vector3(-0.3, 2.05, 0), Vector3(-0.3, 2.5, 0), 1.0, 8, PINK, 0.05, CREAM, true)
	for i in 3:
		mesh.box(Vector3(-0.35 + i * 0.35, 1.22, 0), Vector3(0.12, 0.24, 0.05), [RED, YELLOW, LEAF][i])


## A sign on a tall pole, like those of the big shops on the avenues.
static func _totem(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.2, 0), Vector3(0.9, 0.4, 0.9), Color("cfc5c2"))
	mesh.cylinder(Vector3(0, 0.4, 0), Vector3(0, 8.0, 0), 0.17, 7, Color("e9e2ee"), -1.0, STEEL, true)
	mesh.box(Vector3(0, 9.0, 0), Vector3(3.2, 3.2, 0.4), DARK, true)
	for side: float in [-1.0, 1.0]:
		var x := Vector3(side * 1.5, 0, 0)
		var at := Vector3(0, 9.0, side * 0.22)
		var up := Vector3(0, 1.5, 0)
		mesh.quad(at - x - up, at + x - up, at + x + up, at - x + up, Color.WHITE, Toon.logo_uv(0 if side > 0 else 1))


static func gas_cylinder(color: Color, hull: bool) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var shape: Array[Vector2] = [Vector2(0.2, 0.0), Vector2(0.22, 0.08), Vector2(0.22, 0.78), Vector2(0.13, 0.92), Vector2(0.0, 0.95)]
	mesh.lathe(Vector3.ZERO, shape, 8, color, hull)
	mesh.cylinder(Vector3(0, 0.92, 0), Vector3(0, 1.08, 0), 0.13, 8, color.darkened(0.25), -1.0, DARK)
	return mesh


## Four posts and a colored tarp: the roof of every tianguis.
static func _tarp(mesh: MeshBuilder, size: Vector2, color: Color) -> void:
	var h := size * 0.5
	for x: float in [-h.x, h.x]:
		mesh.cylinder(Vector3(x, 0, h.y), Vector3(x, 2.5, h.y), 0.035, 5, STEEL)
		mesh.cylinder(Vector3(x, 0, -h.y), Vector3(x, 2.2, -h.y), 0.035, 5, STEEL)
	var o := 0.35
	var a := Vector3(-h.x - o, 2.52, h.y + o)
	var b := Vector3(h.x + o, 2.52, h.y + o)
	var c := Vector3(h.x + o, 2.18, -h.y - o)
	var d := Vector3(-h.x - o, 2.18, -h.y - o)
	var sag := Vector3(0, 2.22, 0)
	for edge: Array in [[a, b], [b, c], [c, d], [d, a]]:
		mesh.triangle(edge[0], edge[1], sag, color)
		mesh.triangle(edge[1], edge[0], sag - Vector3(0, 0.02, 0), color.darkened(0.3))
		mesh.ribbon(edge[0] - Vector3(0, 0.1, 0), edge[1] - Vector3(0, 0.1, 0), Vector3(0, 0.2, 0), color.lightened(0.2))


## A pyramid of round things in a crate.
static func _pile(mesh: MeshBuilder, at: Vector3, color: Color, size: float) -> void:
	if mesh.max_sides < 99:
		mesh.lathe(at, [Vector2(0.3, 0.0), Vector2(0.17, 0.2), Vector2(0.0, 0.3)] as Array[Vector2], 6, color, false)
		return
	mesh.box(at + Vector3(0, 0.08, 0), Vector3(0.62, 0.16, 0.62), WOOD, true)
	for layer in 3:
		var count := 3 - layer
		for i in count:
			for k in count:
				var offset := Vector3(i - (count - 1) * 0.5, 0, k - (count - 1) * 0.5) * size
				mesh.ball(at + offset + Vector3(0, 0.2 + layer * size * 0.75, 0), Vector3.ONE * size, color.lightened(0.1 * layer), 5, 3, false)
	mesh.hull_box(at + Vector3(0, 0.3, 0), Vector3(0.45, 0.3, 0.45))


static func _stall_fruit(mesh: MeshBuilder) -> void:
	_tarp(mesh, Vector2(3.2, 2.0), PINK)
	mesh.box(Vector3(0, 0.4, 0.2), Vector3(3.0, 0.8, 1.3), Color("8fa8ff"), true)
	var colors := [Color("ff8a3d"), Color("7ac943"), RED, YELLOW, Color("7a4fd0"), Color("ff5d73"), Color("a8d63b"), Color("ffb347")]
	for i in 8:
		_pile(mesh, Vector3(-1.1 + (i % 4) * 0.73, 0.8, 0.52 - (i / 4) * 0.65), colors[i], 0.17)
	# Price cards and a hanging scale.
	for i in 4:
		mesh.box(Vector3(-1.1 + i * 0.73, 1.0, 0.9), Vector3(0.26, 0.17, 0.02), Color("fff7ea"))
		mesh.box(Vector3(-1.1 + i * 0.73, 1.03, 0.92), Vector3(0.14, 0.05, 0.02), RED)
	mesh.cylinder(Vector3(1.2, 2.2, 0.6), Vector3(1.2, 1.75, 0.6), 0.015, 4, DARK)
	mesh.cylinder(Vector3(1.2, 1.7, 0.54), Vector3(1.2, 1.7, 0.66), 0.14, 10, RED, -1.0, CREAM, true)
	mesh.cylinder(Vector3(1.2, 1.35, 0.6), Vector3(1.2, 1.42, 0.6), 0.12, 10, STEEL, 0.2, STEEL, true)


static func _stall_clothes(mesh: MeshBuilder) -> void:
	_tarp(mesh, Vector2(3.2, 2.0), Color("ffb347"))
	mesh.box(Vector3(0, 0.38, 0.35), Vector3(3.0, 0.76, 0.9), CREAM, true)
	var colors := [PINK, TEAL, YELLOW, VIOLET, Color("ff7f3f"), Color("4aa3ff")]
	for i in 6:
		mesh.box(Vector3(-1.2 + i * 0.48, 0.84, 0.35 + (i % 2) * 0.2), Vector3(0.4, 0.16, 0.45), colors[i], true)
	# Shirts and pants on hangers.
	mesh.cylinder(Vector3(-1.6, 2.02, -0.75), Vector3(1.6, 2.02, -0.75), 0.02, 4, STEEL)
	for i in 7:
		var x := -1.35 + i * 0.45
		var color: Color = colors[(i * 5 + 1) % 6]
		mesh.box(Vector3(x, 1.62, -0.75), Vector3(0.32, 0.55, 0.06), color, true)
		if i % 2 == 0:
			mesh.box(Vector3(x, 1.8, -0.75), Vector3(0.46, 0.16, 0.05), color)
		else:
			for side: float in [-1.0, 1.0]:
				mesh.box(Vector3(x + side * 0.085, 1.2, -0.75), Vector3(0.13, 0.4, 0.05), color.darkened(0.2))


## A bit of everything: radios, toys, balls and tools, on a blue sheet.
static func _stall_stuff(mesh: MeshBuilder) -> void:
	_tarp(mesh, Vector2(3.2, 2.0), Color("4aa3ff"))
	mesh.box(Vector3(0, 0.36, 0.2), Vector3(3.0, 0.72, 1.3), YELLOW, true, Color("3d6fd6"))
	var colors := [RED, TEAL, VIOLET, PINK, Color("7ac943"), Color("ff7f3f")]
	for i in 6:
		var at := Vector3(-1.2 + i * 0.48, 0.72, 0.5 - (i % 2) * 0.55)
		if i % 3 == 0:
			mesh.ball(at + Vector3(0, 0.17, 0), Vector3.ONE * 0.34, colors[i], 7, 5)
		elif i % 3 == 1:
			mesh.box(at + Vector3(0, 0.14, 0), Vector3(0.44, 0.28, 0.2), DARK, true)
			mesh.box(at + Vector3(0.09, 0.15, 0.105), Vector3(0.16, 0.16, 0.02), colors[i])
		else:
			mesh.box(at + Vector3(0, 0.2, 0), Vector3(0.28, 0.4, 0.26), colors[i], true)
	# Bags and masks that hang from the pole.
	mesh.cylinder(Vector3(-1.6, 2.02, -0.75), Vector3(1.6, 2.02, -0.75), 0.02, 4, STEEL)
	for i in 5:
		mesh.box(Vector3(-1.2 + i * 0.6, 1.7, -0.75), Vector3(0.36, 0.42, 0.12), colors[(i * 5 + 2) % 6], true)


## What is left of a stall from far away: the cloth and the table.
static func far_stall(id: String) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var color: Color = {"stall_fruit": PINK, "stall_clothes": Color("ffb347"), "stall_stuff": Color("4aa3ff")}.get(id, RED)
	var a := Vector3(-1.95, 2.52, 1.35)
	var b := Vector3(1.95, 2.52, 1.35)
	var c := Vector3(1.95, 2.18, -1.35)
	var d := Vector3(-1.95, 2.18, -1.35)
	mesh.quad(a, b, c, d, color)
	mesh.quad(d, c, b, a, color.darkened(0.3))
	mesh.ribbon(a - Vector3(0, 0.1, 0), b - Vector3(0, 0.1, 0), Vector3(0, 0.2, 0), color.lightened(0.2))
	mesh.box(Vector3(0, 0.55, 0.2), Vector3(3.0, 1.1, 1.2), CREAM)
	return mesh


static func _taco_stand(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.62, 0.1), Vector3(2.4, 0.95, 1.0), STEEL, true, Color("e9e2ee"))
	mesh.quad(Vector3(-1.1, 0.25, 0.61), Vector3(1.1, 0.25, 0.61), Vector3(1.1, 0.95, 0.61), Vector3(-1.1, 0.95, 0.61),
			Color.WHITE, Toon.sign_uv(0))
	for x: float in [-0.95, 0.95]:
		mesh.cylinder(Vector3(x - 0.04, 0.18, 0.1), Vector3(x + 0.04, 0.18, 0.1), 0.18, 10, DARK)
	# The trompo.
	mesh.cylinder(Vector3(-0.75, 1.1, 0), Vector3(-0.75, 2.05, 0), 0.02, 5, STEEL)
	var meat: Array[Vector2] = [Vector2(0.0, 1.22), Vector2(0.1, 1.24), Vector2(0.15, 1.45), Vector2(0.24, 1.75), Vector2(0.19, 1.85), Vector2(0.0, 1.87)]
	mesh.lathe(Vector3(-0.75, 0, 0), meat, 9, Color("d9502e"))
	mesh.ball(Vector3(-0.75, 1.95, 0), Vector3(0.2, 0.18, 0.2), YELLOW, 7, 5)
	# Griddle, salsas and the drinks bucket.
	mesh.cylinder(Vector3(0.1, 1.1, 0), Vector3(0.1, 1.17, 0), 0.38, 12, DARK, 0.42, Color("5a4a55"), true)
	for i in 5:
		mesh.cylinder(Vector3(0.1 + cos(i * 1.26) * 0.23, 1.17, sin(i * 1.26) * 0.23), Vector3(0.1 + cos(i * 1.26) * 0.23, 1.19, sin(i * 1.26) * 0.23), 0.1, 7, Color("ffe9a8"))
	for i in 3:
		mesh.cylinder(Vector3(0.7 + i * 0.19, 1.1, 0.32), Vector3(0.7 + i * 0.19, 1.24, 0.32), 0.075, 8, CREAM, 0.085, [RED, LEAF, Color("ff8a3d")][i], true)
	for x: float in [-1.15, 1.15]:
		mesh.cylinder(Vector3(x, 1.1, -0.35), Vector3(x, 2.45, -0.35), 0.03, 5, STEEL)
	for i in 6:
		var x := -1.25 + (i + 0.5) * 2.5 / 6
		mesh.box(Vector3(x, 2.48, 0.1), Vector3(2.5 / 6, 0.07, 1.5), RED if i % 2 == 0 else CREAM)
	mesh.hull_box(Vector3(0, 2.48, 0.1), Vector3(2.5, 0.07, 1.5))
	mesh.ball(Vector3(0, 2.3, 0.1), Vector3(0.12, 0.15, 0.12), Color("fff7b8"), 6, 4)


## A tricycle with the steamer, long side to the street.
static func _tamales_cart(mesh: MeshBuilder) -> void:
	for at: Vector3 in [Vector3(-0.7, 0.3, 0.38), Vector3(-0.7, 0.3, -0.38), Vector3(0.75, 0.3, 0)]:
		mesh.append(VehicleModels.wheel(0.3, 0.06, STEEL, PINK), Transform3D(Basis(Vector3.UP, PI / 2), at))
	mesh.box(Vector3(-0.55, 0.62, 0), Vector3(0.95, 0.34, 0.72), TEAL, true)
	mesh.cylinder(Vector3(-0.1, 0.6, 0), Vector3(0.55, 0.85, 0), 0.035, 5, TEAL)
	mesh.cylinder(Vector3(0.75, 0.3, 0), Vector3(0.52, 0.95, 0), 0.03, 5, TEAL)
	mesh.box(Vector3(0.6, 0.93, 0), Vector3(0.28, 0.07, 0.2), DARK, true)
	# The steamer.
	mesh.cylinder(Vector3(-0.72, 0.79, 0), Vector3(-0.72, 1.32, 0), 0.26, 12, STEEL, -1.0, STEEL, true)
	mesh.cylinder(Vector3(-0.72, 1.32, 0), Vector3(-0.72, 1.4, 0), 0.28, 12, Color("e9e2ee"), 0.12, STEEL, true)
	mesh.ball(Vector3(-0.72, 1.44, 0), Vector3(0.1, 0.08, 0.1), DARK, 6, 4)
	mesh.cylinder(Vector3(-0.28, 0.79, 0.12), Vector3(-0.28, 1.15, 0.12), 0.13, 9, Color("ffb347"), -1.0, DARK, true)
	# Umbrella.
	mesh.cylinder(Vector3(-0.35, 0.8, -0.2), Vector3(-0.35, 2.3, -0.2), 0.025, 5, STEEL)
	for i in 8:
		var a := TAU * i / 8
		var b := TAU * (i + 1) / 8
		var tip := Vector3(-0.35, 2.4, -0.2)
		var p := tip + Vector3(cos(a) * 0.95, -0.38, -sin(a) * 0.95)
		var q := tip + Vector3(cos(b) * 0.95, -0.38, -sin(b) * 0.95)
		var color := YELLOW if i % 2 == 0 else PINK
		mesh.triangle(tip, p, q, color)
		mesh.triangle(tip, q, p, color.darkened(0.35))


## El Sonido at full size: the wall of speakers for the final baile.
static func _sound_wall(mesh: MeshBuilder) -> void:
	mesh.box(Vector3(0, 0.45, 0), Vector3(8.4, 0.9, 3.2), Color("3a2b45"), true, Color("d99a5b"))
	for i in 14:
		mesh.box(Vector3(-3.9 + i * 0.6, 0.45, 1.62), Vector3(0.3, 0.5, 0.03), _flag_color(i))
	for side: float in [-1.0, 1.0]:
		for column in 2:
			for row in 3:
				var at := Vector3(side * (2.35 + column * 1.15), 1.45 + row * 1.1, -0.4)
				var color: Color = [VIOLET, TEAL, PINK][(row + column) % 3]
				mesh.box(at, Vector3(1.08, 1.04, 0.9), color, true)
				var face := at + Vector3(0, -0.08, 0.45)
				mesh.cylinder(face, face + Vector3(0, 0, 0.04), 0.38, 14, DARK)
				mesh.cylinder(face, face + Vector3(0, 0, 0.09), 0.17, 10, YELLOW)
				mesh.cylinder(at + Vector3(0.36, 0.38, 0.45), at + Vector3(0.36, 0.38, 0.49), 0.09, 8, CREAM)
	# Lighting truss with colored lamps and the name board.
	for x: float in [-4.0, 4.0]:
		mesh.box(Vector3(x, 2.9, 0.9), Vector3(0.18, 4.0, 0.18), STEEL, true)
	mesh.box(Vector3(0, 4.9, 0.9), Vector3(8.4, 0.22, 0.22), STEEL, true)
	for i in 8:
		var x := -3.5 + i
		mesh.cylinder(Vector3(x, 4.75, 0.9), Vector3(x, 4.4, 1.05), 0.1, 8, DARK, 0.18, _flag_color(i), true)
	mesh.box(Vector3(0, 4.0, -0.3), Vector3(3.1, 0.95, 0.12), DARK, true)
	mesh.quad(Vector3(-1.5, 3.62, -0.23), Vector3(1.5, 3.62, -0.23), Vector3(1.5, 4.38, -0.23), Vector3(-1.5, 4.38, -0.23),
			Color.WHITE, Toon.UV_NEZA)
	# The table with two decks and a mixer.
	mesh.box(Vector3(0, 1.4, 0.3), Vector3(2.4, 1.0, 0.8), PINK, true, DARK)
	for x: float in [-0.7, 0.7]:
		mesh.cylinder(Vector3(x, 1.9, 0.3), Vector3(x, 1.95, 0.3), 0.32, 12, DARK, -1.0, Color("454052"), true)
		mesh.cylinder(Vector3(x, 1.95, 0.3), Vector3(x, 1.97, 0.3), 0.11, 8, RED)
	mesh.box(Vector3(0, 1.98, 0.3), Vector3(0.5, 0.14, 0.5), STEEL, true)


static func _flag_color(i: int) -> Color:
	return StreetKit.FLAGS[i % StreetKit.FLAGS.size()]


## The quinceañera cake. Handle with care.
static func _cake(mesh: MeshBuilder) -> void:
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.05, 0), 0.62, 16, Color("ffc53d"), -1.0, YELLOW, true)
	var y := 0.05
	for tier: Array in [[0.5, 0.3, Color("ff9ecb")], [0.36, 0.27, Color("fff7ea")], [0.23, 0.24, Color("ff9ecb")]]:
		mesh.cylinder(Vector3(0, y, 0), Vector3(0, y + tier[1], 0), tier[0], 16, tier[2], -1.0, (tier[2] as Color).lightened(0.3), true)
		y += tier[1]
		var pearls := int(tier[0] * 30)
		for i in pearls:
			var angle := TAU * i / pearls
			mesh.ball(Vector3(cos(angle) * tier[0], y, sin(angle) * tier[0]), Vector3.ONE * 0.085, CREAM, 5, 3, false)
			if i % 3 == 0:
				mesh.ball(Vector3(cos(angle) * tier[0], y - tier[1] * 0.5, sin(angle) * tier[0]), Vector3.ONE * 0.07, VIOLET, 5, 3, false)
	# A little figure on top.
	var gown: Array[Vector2] = [Vector2(0.13, 0.0), Vector2(0.09, 0.09), Vector2(0.03, 0.15), Vector2(0.045, 0.22), Vector2(0.0, 0.25)]
	mesh.lathe(Vector3(0, y, 0), gown, 9, PINK)
	mesh.ball(Vector3(0, y + 0.29, 0), Vector3(0.1, 0.11, 0.1), Color("a8703f"), 7, 5)
	mesh.ball(Vector3(0, y + 0.31, 0.015), Vector3(0.11, 0.1, 0.11), DARK, 7, 5, false)


static func _pozole(mesh: MeshBuilder) -> void:
	var clay := Color("b5532f")
	var pot: Array[Vector2] = [Vector2(0.0, 0.12), Vector2(0.26, 0.14), Vector2(0.42, 0.36), Vector2(0.42, 0.52), Vector2(0.36, 0.7), Vector2(0.39, 0.76)]
	mesh.lathe(Vector3.ZERO, pot, 14, clay)
	mesh.cylinder(Vector3(0, 0.68, 0), Vector3(0, 0.71, 0), 0.36, 14, clay, -1.0, Color("e0402e"))
	for i in 12:
		var angle := i * 2.4
		var reach := 0.08 + 0.021 * i
		mesh.ball(Vector3(cos(angle) * reach, 0.72, sin(angle) * reach), Vector3(0.07, 0.05, 0.07), CREAM if i % 3 else LEAF, 5, 3, false)
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.44, 0.52, 0), Vector3(0.14, 0.1, 0.18), clay, 7, 4)
	for i in 9:
		mesh.box(Vector3(cos(TAU * i / 9) * 0.41, 0.46, sin(TAU * i / 9) * 0.41), Vector3(0.09, 0.05, 0.09), YELLOW)
	for i in 3:
		mesh.cylinder(Vector3(cos(i * 2.1) * 0.28, 0, sin(i * 2.1) * 0.28), Vector3(-cos(i * 2.1) * 0.2, 0.12, -sin(i * 2.1) * 0.2), 0.05, 5, WOOD)


static func _plants(mesh: MeshBuilder) -> void:
	var pots := [Color("b5532f"), Color("4aa3ff"), Color("fff7ea")]
	for i in 3:
		var x := -0.42 + i * 0.42
		var tall := 0.3 + (i % 2) * 0.12
		mesh.cylinder(Vector3(x, 0, 0), Vector3(x, tall, 0), 0.12, 8, pots[i], 0.17, DARK, true)
		mesh.ball(Vector3(x, tall + 0.2, 0), Vector3(0.4, 0.42, 0.4), [LEAF, Color("6cbf4b"), Color("3f9a6b")][i], 6, 4)
		for k in 3:
			var angle := k * 1.9 + i
			mesh.ball(Vector3(x + cos(angle) * 0.17, tall + 0.24 + (k % 2) * 0.12, sin(angle) * 0.17), Vector3.ONE * 0.09, _flag_color(i + k), 4, 2, false)


static func _trash_bags(mesh: MeshBuilder) -> void:
	for bag: Array in [[-0.3, 0.05, 0.62, "3a3346"], [0.3, -0.05, 0.55, "2f5d8a"], [0.02, 0.28, 0.42, "3a3346"]]:
		var color := Color(bag[3] as String)
		mesh.ball(Vector3(bag[0], bag[2] * 0.42, bag[1]), Vector3(bag[2], bag[2] * 0.9, bag[2]), color, 8, 5)
		mesh.cylinder(Vector3(bag[0], bag[2] * 0.82, bag[1]), Vector3(bag[0] + 0.03, bag[2] * 1.05, bag[1]), 0.05, 5, color.lightened(0.2), 0.1)


static func _tires(mesh: MeshBuilder) -> void:
	for i in 3:
		var y := i * 0.21
		var offset := Vector3(0.04 * (i % 2), 0, 0.03 * i)
		mesh.cylinder(offset + Vector3(0, y, 0), offset + Vector3(0, y + 0.2, 0), 0.36, 12, Color("3a3346"), -1.0, Color("211a2b"), true)
		mesh.cylinder(offset + Vector3(0, y + 0.2, 0), offset + Vector3(0, y + 0.205, 0), 0.2, 10, DARK)
	mesh.cylinder(Vector3(0.0, 0.6, 0.06), Vector3(0.0, 0.64, 0.06), 0.36, 12, CREAM)


static func _bench(mesh: MeshBuilder) -> void:
	var iron := Color("6a7088")
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.2, 0.18]:
			mesh.box(Vector3(x, 0.22, z), Vector3(0.08, 0.44, 0.08), iron)
		mesh.box(Vector3(x, 0.42, -0.01), Vector3(0.1, 0.06, 0.5), iron)
		# One bent iron holds the seat and the back together.
		mesh.cylinder(Vector3(x, 0.4, -0.22), Vector3(x, 0.98, -0.34), 0.045, 5, iron, 0.045, iron, true)
		mesh.cylinder(Vector3(x, 0.68, -0.27), Vector3(x, 0.68, 0.2), 0.035, 5, iron)
		mesh.cylinder(Vector3(x, 0.68, 0.2), Vector3(x, 0.44, 0.2), 0.035, 5, iron)
	for i in 3:
		mesh.box(Vector3(0, 0.47, -0.14 + i * 0.16), Vector3(1.7, 0.06, 0.13), TEAL, true)
	for i in 2:
		mesh.box(Vector3(0, 0.68 + i * 0.2, -0.24 - i * 0.04), Vector3(1.7, 0.15, 0.06), TEAL, true)


## The bandstand of a neighborhood park.
static func _kiosk(mesh: MeshBuilder) -> void:
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.9, 0), 3.4, 8, Color("e3cdbd"), -1.0, Color("d99a5b"), true)
	for i in 4:
		mesh.box(Vector3(0, 0.11 + i * 0.22, 4.2 - i * 0.28), Vector3(1.8, 0.22, 0.32), Color("cfc5c2"), true)
	for i in 8:
		var angle := TAU * i / 8
		var next := TAU * (i + 1) / 8
		var foot := Vector3(cos(angle) * 3.0, 0.9, sin(angle) * 3.0)
		var other := Vector3(cos(next) * 3.0, 0.9, sin(next) * 3.0)
		mesh.cylinder(foot, foot + Vector3(0, 2.8, 0), 0.09, 6, CREAM, -1.0, CREAM, true)
		# Leave the side with the steps open.
		if i != 1 and i != 2:
			for y: float in [0.35, 0.8]:
				mesh.ribbon(foot + Vector3(0, y, 0), other + Vector3(0, y, 0), Vector3(0, 0.09, 0), TEAL)
	var roof: Array[Vector2] = [Vector2(3.6, 3.6), Vector2(3.55, 3.75), Vector2(2.2, 4.5), Vector2(0.8, 5.0), Vector2(0.6, 5.5), Vector2(0.3, 5.9), Vector2(0.0, 6.0)]
	mesh.lathe(Vector3.ZERO, roof, 8, PINK)
	mesh.cylinder(Vector3(0, 3.62, 0), Vector3(0, 3.6, 0), 3.55, 8, CREAM)
	mesh.ball(Vector3(0, 6.2, 0), Vector3(0.4, 0.5, 0.4), YELLOW, 8, 5)


static func _bus_stop(mesh: MeshBuilder) -> void:
	for x: float in [-1.5, 1.5]:
		mesh.box(Vector3(x, 1.2, -0.45), Vector3(0.1, 2.4, 0.1), VIOLET, true)
	mesh.box(Vector3(0, 2.45, -0.05), Vector3(3.5, 0.12, 1.3), YELLOW, true)
	mesh.box(Vector3(0, 1.35, -0.5), Vector3(2.8, 1.5, 0.05), Color("9fc3e8"))
	mesh.quad(Vector3(-1.3, 0.75, -0.46), Vector3(0.2, 0.75, -0.46), Vector3(0.2, 1.95, -0.46), Vector3(-1.3, 1.95, -0.46), Color.WHITE, Toon.mural_uv(1))
	mesh.box(Vector3(0.2, 0.46, -0.2), Vector3(2.2, 0.08, 0.4), PINK, true)
	for x: float in [-0.7, 1.1]:
		mesh.box(Vector3(x, 0.22, -0.2), Vector3(0.08, 0.44, 0.3), DARK)
	mesh.cylinder(Vector3(2.1, 0, 0), Vector3(2.1, 2.7, 0), 0.04, 5, STEEL)
	mesh.cylinder(Vector3(2.1, 2.75, -0.03), Vector3(2.1, 2.75, 0.03), 0.34, 14, Color("4aa3ff"), -1.0, CREAM, true)
	mesh.box(Vector3(2.1, 2.76, 0), Vector3(0.36, 0.22, 0.1), VIOLET)
