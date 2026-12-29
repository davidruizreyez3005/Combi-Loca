class_name VehicleModels
extends RefCounted
## Every vehicle except the combi, which has its own file. All are original designs.
## Forward is -Z and the ground is y = 0.

const DARK := Color("2a1c33")
const GLASS := Color("33406b")
const CHROME := Color("d9d3e0")
const CREAM := Color("fff1d2")
const YELLOW := Color("ffc53d")
const RED := Color("e8323f")
const PINK := Color("f0437a")
const TEAL := Color("17b0a4")
const LIME := Color("a8d63b")
const VIOLET := Color("7a4fd0")
const LAMP := Color("fff7b8")

## Wheels per vehicle as [x, z, radius, width].
const WHEELS := {
	"combi": [[-0.88, -1.45, 0.34, 0.26], [0.88, -1.45, 0.34, 0.26], [-0.88, 1.4, 0.34, 0.26], [0.88, 1.4, 0.34, 0.26]],
	"combi_ruta": [[-0.86, -1.5, 0.33, 0.24], [0.86, -1.5, 0.33, 0.24], [-0.86, 1.45, 0.33, 0.24], [0.86, 1.45, 0.33, 0.24]],
	"sedan": [[-0.74, -1.2, 0.3, 0.22], [0.74, -1.2, 0.3, 0.22], [-0.74, 1.2, 0.3, 0.22], [0.74, 1.2, 0.3, 0.22]],
	"taxi": [[-0.78, -1.12, 0.31, 0.2], [0.78, -1.12, 0.31, 0.2], [-0.78, 1.15, 0.31, 0.2], [0.78, 1.15, 0.31, 0.2]],
	"pickup": [[-0.78, -1.45, 0.35, 0.24], [0.78, -1.45, 0.35, 0.24], [-0.78, 1.4, 0.35, 0.24], [0.78, 1.4, 0.35, 0.24]],
	"microbus": [[-0.95, -2.0, 0.44, 0.3], [0.95, -2.0, 0.44, 0.3], [-0.95, 1.9, 0.44, 0.3], [0.95, 1.9, 0.44, 0.3]],
	"gas_truck": [[-0.86, -1.9, 0.42, 0.28], [0.86, -1.9, 0.42, 0.28], [-0.86, 1.6, 0.42, 0.34], [0.86, 1.6, 0.42, 0.34]],
	"grua": [[-0.86, -1.75, 0.42, 0.28], [0.86, -1.75, 0.42, 0.28], [-0.86, 1.45, 0.42, 0.34], [0.86, 1.45, 0.42, 0.34]],
	"mototaxi": [[0.0, -1.05, 0.29, 0.13], [-0.55, 0.75, 0.29, 0.15], [0.55, 0.75, 0.29, 0.15]],
	"bicitaxi": [[0.0, -1.0, 0.36, 0.06], [-0.55, 0.65, 0.36, 0.06], [0.55, 0.65, 0.36, 0.06]],
}


## "paint" is another color for the kinds that have one.
static func body(id: String, paint := Color.TRANSPARENT) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	match id:
		"combi": return CombiModel.body_mesh()
		"combi_ruta": _combi_ruta(mesh)
		"sedan": _sedan(mesh, paint if paint.a > 0.0 else Color("4a8fe0"))
		"taxi": _taxi(mesh)
		"pickup": _pickup(mesh, paint if paint.a > 0.0 else Color("ff8a3d"))
		"microbus": _microbus(mesh)
		"gas_truck": _gas_truck(mesh)
		"grua": _tow_truck(mesh)
		"mototaxi": _mototaxi(mesh, paint if paint.a > 0.0 else Color("ffd23f"))
		"bicitaxi": _bicitaxi(mesh)
	return mesh


## Body and wheels in one mesh, for parked vehicles and the model viewer.
static func whole(id: String, simple := false, paint := Color.TRANSPARENT) -> MeshBuilder:
	var mesh := body(id, paint)
	for at: Array in WHEELS[id]:
		var hub := PINK if id in ["combi", "mototaxi", "bicitaxi"] else CHROME
		mesh.append(wheel(at[2], at[3], CREAM if at[3] > 0.1 else CHROME, hub, simple), Transform3D(Basis.IDENTITY, Vector3(at[0], at[2], at[1])))
	return mesh


## What the player drives: the body, somebody at the handlebars when one can see them, and the
## speakers of El Sonido.
static func player_body(id: String, speakers := 0) -> MeshBuilder:
	var mesh := body(id)
	match id:
		"bicitaxi":
			_driver(mesh, Vector3(0, 1.03, 0.0), Vector3(0.3, 1.08, -0.6), Vector3(0.12, 0.46, -0.27), TEAL)
			_speakers(mesh, Vector3(0, 1.93, 0.62), 0.62, speakers)
		"mototaxi":
			_driver(mesh, Vector3(0, 0.76, 0.02), Vector3(0.4, 1.09, -0.55), Vector3(0.24, 0.42, -0.3), RED)
			_speakers(mesh, Vector3(0, 1.96, 0.75), 0.74, speakers)
		"taxi": _speakers(mesh, Vector3(0, 1.44, 0.52), 0.72, speakers)
		"microbus": _speakers(mesh, Vector3(0, 2.74, 2.0), 1.15, speakers)
		# Its two boxes are part of the model.
		"combi": _more_speakers(mesh, Vector3(0, 2.1, 1.12), 1.0, speakers)
	return mesh


## Four boxes would hide the road, so there are always two, facing back.
static func _speakers(mesh: MeshBuilder, at: Vector3, size: float, level: int) -> void:
	mesh.box(at + Vector3(0, 0.03, 0) * size, Vector3(1.4, 0.08, 0.7) * size, DARK, true)
	for side: float in [-1.0, 1.0]:
		var center := at + Vector3(side * 0.36, 0.37, 0) * size
		mesh.box(center, Vector3(0.64, 0.6, 0.62) * size, PINK if side < 0 else YELLOW, true)
		var cone := center + Vector3(0, -0.05, 0.31) * size
		mesh.cylinder(cone, cone + Vector3(0, 0, 0.03), 0.2 * size, 12, DARK)
		mesh.cylinder(cone, cone + Vector3(0, 0, 0.06), 0.09 * size, 8, CREAM)
	_more_speakers(mesh, at, size, level)


## What the workshop adds. It grows to the sides and to the back, so the road stays visible:
## first horns, then a deep bass between the boxes, and at last a row of colored lamps.
static func _more_speakers(mesh: MeshBuilder, at: Vector3, size: float, level: int) -> void:
	for side: float in [-1.0, 1.0]:
		if level >= 1:
			var horn := at + Vector3(side * 0.86, 0.33, 0.0) * size
			mesh.box(horn, Vector3(0.32, 0.5, 0.5) * size, TEAL, true)
			for up: float in [-0.12, 0.12]:
				mesh.cylinder(horn + Vector3(0, up, 0.25) * size, horn + Vector3(0, up, 0.36) * size, 0.05 * size, 8, DARK, 0.11 * size, CREAM)
		if level >= 3:
			for i in 4:
				var lamp := at + Vector3(side * (0.14 + i * 0.27), 0.73, 0.2) * size
				mesh.ball(lamp, Vector3.ONE * 0.13 * size, [YELLOW, PINK, TEAL, CREAM][i], 6, 4, false)
	if level >= 2:
		var deep := at + Vector3(0, 0.26, 0.48) * size
		mesh.box(deep, Vector3(0.92, 0.5, 0.34) * size, DARK, true)
		mesh.cylinder(deep + Vector3(0, 0, 0.17) * size, deep + Vector3(0, 0, 0.21) * size, 0.22 * size, 12, YELLOW)
		mesh.cylinder(deep + Vector3(0, 0, 0.21) * size, deep + Vector3(0, 0, 0.25) * size, 0.12 * size, 10, PINK)
	if level >= 3:
		mesh.box(at + Vector3(0, 0.69, 0.2) * size, Vector3(2.06, 0.05, 0.12) * size, DARK)


## Somebody who sits, with the hands and the feet where the vehicle needs them. The points are
## for the right side.
static func _driver(mesh: MeshBuilder, seat: Vector3, hand: Vector3, foot: Vector3, shirt: Color) -> void:
	var skin := Color("c98a5e")
	var jeans := Color("3f5a9e")
	var chest := seat + Vector3(0, 0.42, -0.12)
	mesh.cylinder(seat, chest, 0.17, 8, jeans, 0.2, shirt, true)
	mesh.cylinder(seat + Vector3(0, 0.12, -0.03), chest + Vector3(0, 0.05, -0.01), 0.185, 8, shirt, 0.17, shirt, true)
	for side: float in [-1.0, 1.0]:
		var mirror := Vector3(side, 1, 1)
		var shoulder := chest + Vector3(side * 0.2, 0.0, 0.0)
		var elbow := (shoulder + hand * mirror) * 0.5 + Vector3(side * 0.1, -0.09, 0.03)
		mesh.cylinder(shoulder, elbow, 0.07, 6, shirt, 0.06, shirt, true)
		mesh.cylinder(elbow, hand * mirror, 0.052, 6, skin, 0.045, skin, true)
		mesh.ball(hand * mirror, Vector3(0.12, 0.12, 0.12), skin, 6, 4)
		var hip := seat + Vector3(side * 0.1, 0.0, -0.02)
		var knee := (hip + foot * mirror) * 0.5 + Vector3(side * 0.06, 0.14, -0.2)
		mesh.cylinder(hip, knee, 0.09, 6, jeans, 0.075, jeans, true)
		mesh.cylinder(knee, foot * mirror, 0.075, 6, jeans, 0.055, jeans, true)
		mesh.ball(foot * mirror + Vector3(0, 0, -0.05), Vector3(0.13, 0.12, 0.26), CREAM, 7, 4)
	mesh.transform = Transform3D(Basis.IDENTITY, chest + Vector3(0, 0.29, -0.03))
	PersonModels._head(mesh, skin, DARK, "short", ["cap", "mustache"])
	mesh.transform = Transform3D.IDENTITY


## A wheel of the vehicle, by its row in WHEELS.
static func wheel_of(id: String, number: int) -> MeshBuilder:
	var row: Array = WHEELS[id][number]
	return wheel(row[2], row[3], CREAM if row[3] > 0.1 else CHROME, PINK if id in ["combi", "mototaxi", "bicitaxi"] else CHROME)


static func wheel(radius: float, width: float, disc: Color, hub: Color, simple := false) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	var half := width * 0.5
	mesh.cylinder(Vector3(-half, 0, 0), Vector3(half, 0, 0), radius, 8 if simple else 14, DARK, -1.0, DARK, not simple)
	var rim := 0.62 if width > 0.1 else 0.84
	for side: float in [-1.0, 1.0]:
		var face := Vector3(side * half, 0, 0)
		mesh.cylinder(face, face + Vector3(side * 0.015, 0, 0), radius * rim, 6 if simple else 10, disc)
		if simple:
			continue
		mesh.cylinder(face, face + Vector3(side * 0.04, 0, 0), radius * 0.26, 6, hub)
	return mesh


## Lights, bumpers and door lines shared by the cars.
static func _car_details(mesh: MeshBuilder, id: String, half: float, front: float, rear: float, y: float,
		round_lamps: bool) -> void:
	mesh.box(Vector3(0, y - 0.24, front - 0.04), Vector3(half * 1.8, 0.14, 0.14), CHROME, true)
	mesh.box(Vector3(0, y - 0.24, rear + 0.04), Vector3(half * 1.8, 0.14, 0.14), CHROME, true)
	mesh.box(Vector3(0, y, front - 0.01), Vector3(half * 0.8, 0.13, 0.06), DARK)
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(side * half * 0.7, y + 0.03, front + 0.06)
		if round_lamps:
			mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.12), 0.15, 10, CHROME, -1.0, LAMP, true)
		else:
			mesh.box(lamp + Vector3(0, 0, -0.06), Vector3(0.32, 0.17, 0.08), LAMP, true)
		mesh.box(Vector3(side * half * 0.76, y + 0.04, rear - 0.02), Vector3(0.24, 0.18, 0.08), RED)
		for at: Array in WHEELS[id]:
			if signf(at[0]) == side:
				CarShell.wheel_arch(mesh, side * (half + 0.012), at[2] + 0.02, at[1], at[2] + 0.1)
		mesh.box(Vector3(side * half, y + 0.02, 0.18), Vector3(0.03, 0.4, 0.025), DARK)
		mesh.box(Vector3(side * (half + 0.01), y + 0.14, -0.08), Vector3(0.04, 0.04, 0.16), CHROME)


## A square family car from the eighties.
static func _sedan(mesh: MeshBuilder, color: Color) -> void:
	CarShell.add(mesh, [[0.26, 0.74, -1.86, 1.84, 0.16], [0.4, 0.82, -1.95, 1.93, 0.2],
			[0.74, 0.84, -1.95, 1.94, 0.22], [0.87, 0.78, -1.86, 1.87, 0.24]],
			[DARK, color, color.lightened(0.15)], [0.0, 1.0], [0.0, 1.0], -1, GLASS, 0.03)
	CarShell.add(mesh, [[0.85, 0.75, -0.8, 1.3, 0.14], [1.3, 0.62, -0.3, 1.0, 0.16], [1.38, 0.54, -0.18, 0.9, 0.16]],
			[color, color], [0.0, 0.05, 0.47, 0.54, 0.95, 1.0], [0.0, 0.04, 0.96, 1.0], 0, GLASS, 0.03)
	_car_details(mesh, "sedan", 0.84, -1.95, 1.94, 0.62, false)


## An old compact taxi: small, round and stubborn.
static func _taxi(mesh: MeshBuilder) -> void:
	# White with yellow squares, as in the streets of Neza.
	var body_color := Color("fbf6ea")
	CarShell.add(mesh, [[0.26, 0.6, -1.7, 1.68, 0.3], [0.42, 0.72, -1.84, 1.84, 0.42], [0.74, 0.73, -1.8, 1.84, 0.3],
			[0.92, 0.66, -1.55, 1.74, 0.3]], [DARK, body_color, body_color], [0.0, 1.0], [0.0, 1.0], -1, GLASS, 0.05)
	CarShell.add(mesh, [[0.88, 0.7, -0.78, 1.0, 0.2], [1.32, 0.6, -0.42, 0.78, 0.24], [1.44, 0.46, -0.24, 0.6, 0.24]],
			[CREAM, CREAM], [0.0, 0.06, 0.45, 0.54, 0.94, 1.0], [0.0, 0.06, 0.94, 1.0], 0, GLASS, 0.05)
	for at: Array in WHEELS.taxi:
		mesh.ball(Vector3(at[0] * 0.82, 0.42, at[1]), Vector3(0.44, 0.76, 1.12), body_color.lightened(0.06), 10, 6)
	mesh.box(Vector3(0, 1.58, 0.1), Vector3(0.62, 0.2, 0.2), YELLOW, true)
	mesh.box(Vector3(0, 1.58, -0.01), Vector3(0.4, 0.08, 0.03), DARK)
	mesh.box(Vector3(0, 0.42, -1.86), Vector3(1.3, 0.11, 0.12), CHROME, true)
	# A wide grille with three bars.
	mesh.box(Vector3(0, 0.66, -1.79), Vector3(0.62, 0.26, 0.08), CHROME, true)
	for i in 3:
		mesh.box(Vector3(0, 0.58 + i * 0.08, -1.835), Vector3(0.54, 0.035, 0.02), DARK)
	mesh.box(Vector3(0, 0.42, 1.86), Vector3(1.3, 0.11, 0.12), CHROME, true)
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(side * 0.5, 0.7, -1.66)
		mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.14), 0.15, 10, CHROME, -1.0, LAMP, true)
		mesh.box(Vector3(side * 0.56, 0.66, 1.68), Vector3(0.16, 0.22, 0.08), RED)
		CarShell.wheel_arch(mesh, side * 0.856, 0.33, -1.12, 0.38)
		CarShell.wheel_arch(mesh, side * 0.856, 0.33, 1.15, 0.38)
		# Checkered stripe on the doors.
		for i in 8:
			for row in 2:
				var tint := YELLOW if (i + row) % 2 == 0 else CREAM
				var at := Vector3(side * 0.745, 0.58 + row * 0.09, -0.5 + i * 0.14)
				var half := Vector3(0, 0, -side * 0.07)
				mesh.quad(at - half, at + half, at + half + Vector3(0, 0.09, 0), at - half + Vector3(0, 0.09, 0), tint)


## The van of the route: white, with a line of yellow squares and its number.
static func _combi_ruta(mesh: MeshBuilder) -> void:
	var white := Color("fbf6ea")
	CarShell.add(mesh, [[0.36, 0.86, -2.2, 2.25, 0.18], [0.55, 0.93, -2.34, 2.35, 0.2], [1.12, 0.94, -2.26, 2.36, 0.22],
			[1.26, 0.93, -2.12, 2.35, 0.22], [1.92, 0.84, -1.62, 2.28, 0.24], [2.22, 0.74, -1.3, 2.18, 0.3], [2.3, 0.56, -1.05, 2.0, 0.3]],
			[DARK, white, white, white, white, white],
			[0.0, 0.04, 0.3, 0.33, 0.62, 0.65, 0.97, 1.0], [0.0, 0.05, 0.95, 1.0], 3, GLASS, 0.03)
	for z: float in [-2.38, 2.39]:
		mesh.box(Vector3(0, 0.5, z), Vector3(1.7, 0.2, 0.14), DARK, true)
	mesh.box(Vector3(0, 0.86, -2.33), Vector3(0.9, 0.16, 0.05), DARK)
	mesh.box(Vector3(0, 0.72, 2.38), Vector3(0.44, 0.2, 0.04), CHROME)
	mesh.box(Vector3(0.6, 1.0, 2.38), Vector3(0.24, 0.24, 0.03), YELLOW)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.66, 0.88, -2.3), Vector3(0.3, 0.2, 0.08), LAMP, true)
		mesh.box(Vector3(side * 0.8, 1.0, 2.35), Vector3(0.14, 0.42, 0.06), RED)
		mesh.box(Vector3(side * 1.05, 1.36, -1.78), Vector3(0.2, 0.26, 0.1), DARK, true)
		CarShell.wheel_arch(mesh, side * 0.952, 0.36, -1.5, 0.45)
		CarShell.wheel_arch(mesh, side * 0.952, 0.36, 1.45, 0.45)
		for i in 14:
			var at := Vector3(side * 0.956, 0.6 + (i % 2) * 0.1, -0.98 + i * 0.14)
			var half := Vector3(0, 0, -side * 0.07)
			mesh.quad(at - half, at + half, at + half + Vector3(0, 0.1, 0), at - half + Vector3(0, 0.1, 0), YELLOW)
		for z: float in [-0.92, 0.25]:
			mesh.box(Vector3(side * 0.94, 0.9, z), Vector3(0.03, 0.62, 0.025), DARK)
	# The route board behind the windshield.
	mesh.box(Vector3(0, 2.36, -1.0), Vector3(1.16, 0.34, 0.12), YELLOW, true)
	mesh.quad(Vector3(0.54, 2.21, -1.07), Vector3(-0.54, 2.21, -1.07), Vector3(-0.54, 2.51, -1.07), Vector3(0.54, 2.51, -1.07),
			Color.WHITE, Toon.UV_PLAQUE)


static func _pickup(mesh: MeshBuilder, color: Color) -> void:
	CarShell.add(mesh, [[0.32, 0.8, -2.2, 2.25, 0.14], [0.5, 0.88, -2.3, 2.3, 0.18], [0.86, 0.9, -2.28, 2.3, 0.18],
			[0.96, 0.86, -2.2, 2.27, 0.18]], [DARK, color, CREAM], [0.0, 1.0], [0.0, 1.0], -1, GLASS, 0.02)
	CarShell.add(mesh, [[0.94, 0.82, -1.15, 0.45, 0.14], [1.5, 0.7, -0.75, 0.35, 0.16], [1.6, 0.6, -0.62, 0.25, 0.16]],
			[color, color], [0.0, 0.07, 0.93, 1.0], [0.0, 0.05, 0.95, 1.0], 0, GLASS, 0.03)
	# Bed walls, with a load of crates and a mattress.
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.82, 1.1, 1.4), Vector3(0.1, 0.34, 1.75), color, true)
	mesh.box(Vector3(0, 1.1, 2.24), Vector3(1.7, 0.34, 0.1), color, true)
	mesh.box(Vector3(-0.35, 1.2, 0.95), Vector3(0.7, 0.45, 0.6), Color("e0a565"), true)
	mesh.box(Vector3(0.38, 1.12, 1.6), Vector3(0.65, 0.35, 0.9), Color("7fd6a8"), true)
	_car_details(mesh, "pickup", 0.9, -2.29, 2.3, 0.72, false)


## The microbús: bigger, louder and always full.
static func _microbus(mesh: MeshBuilder) -> void:
	CarShell.add(mesh, [[0.44, 0.98, -3.0, 2.9, 0.16], [0.66, 1.06, -3.14, 3.0, 0.2], [1.2, 1.08, -3.14, 3.02, 0.22],
			[1.42, 1.08, -3.08, 3.02, 0.22], [2.25, 1.0, -2.82, 2.96, 0.24], [2.5, 0.95, -2.7, 2.9, 0.28], [2.6, 0.78, -2.5, 2.7, 0.3]],
			[DARK, VIOLET, LIME, CREAM, CREAM, CREAM],
			[0.0, 0.03, 0.17, 0.2, 0.34, 0.37, 0.51, 0.54, 0.68, 0.71, 0.97, 1.0], [0.0, 0.04, 0.96, 1.0], 3, GLASS, 0.04)
	mesh.box(Vector3(0, 0.62, -3.2), Vector3(2.0, 0.24, 0.18), CHROME, true)
	mesh.box(Vector3(0, 0.62, 3.06), Vector3(2.0, 0.24, 0.18), CHROME, true)
	mesh.box(Vector3(0, 1.05, -3.15), Vector3(0.9, 0.24, 0.06), DARK)
	# Route board and a row of lights over the windshield.
	mesh.box(Vector3(0, 2.72, -2.55), Vector3(1.5, 0.4, 0.16), YELLOW, true)
	mesh.quad(Vector3(0.7, 2.56, -2.64), Vector3(-0.7, 2.56, -2.64), Vector3(-0.7, 2.88, -2.64),
			Vector3(0.7, 2.88, -2.64), Color.WHITE, Toon.UV_PLAQUE)
	for i in 5:
		mesh.box(Vector3(-0.8 + i * 0.4, 2.42, -2.84), Vector3(0.14, 0.09, 0.08), YELLOW if i % 2 == 0 else RED)
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(side * 0.76, 1.03, -3.1)
		mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.1), 0.19, 12, CHROME, -1.0, LAMP, true)
		mesh.box(Vector3(side * 0.86, 1.05, 3.03), Vector3(0.18, 0.4, 0.06), RED)
		mesh.box(Vector3(side * 1.22, 1.75, -2.7), Vector3(0.22, 0.42, 0.1), DARK, true)
		CarShell.wheel_arch(mesh, side * 1.1, 0.46, -2.0, 0.56)
		CarShell.wheel_arch(mesh, side * 1.1, 0.46, 1.9, 0.56)
		var from := Vector3(side * 1.1, 0.72, side * 1.05)
		var to := Vector3(side * 1.1, 0.72, side * -1.05)
		mesh.quad(from, to, to + Vector3(0, 0.46, 0), from + Vector3(0, 0.46, 0), Color.WHITE, Toon.UV_NEZA)
	# The open door on the right, with its step.
	mesh.box(Vector3(1.07, 1.35, -2.42 + 0.95), Vector3(0.05, 1.6, 0.75), DARK)
	mesh.box(Vector3(1.14, 0.5, -1.47), Vector3(0.24, 0.08, 0.7), CHROME, true)
	mesh.box(Vector3(0, 2.68, 1.2), Vector3(1.3, 0.12, 2.2), DARK, true)


## The gas truck, with its rack of cylinders and its loudspeaker.
static func _gas_truck(mesh: MeshBuilder) -> void:
	var color := Color("2f7fd1")
	CarShell.add(mesh, [[0.45, 0.9, -2.85, -1.05, 0.16], [0.65, 0.98, -2.98, -1.0, 0.2], [1.25, 0.98, -2.96, -1.0, 0.22],
			[1.95, 0.88, -2.62, -1.02, 0.2], [2.1, 0.78, -2.45, -1.1, 0.24]], [DARK, color, CREAM, CREAM],
			[0.0, 0.12, 0.85, 1.0], [0.0, 0.05, 0.95, 1.0], 2, GLASS, 0.05)
	mesh.box(Vector3(0, 0.66, 1.0), Vector3(1.9, 0.26, 4.0), DARK, true)
	mesh.box(Vector3(0, 0.84, 1.0), Vector3(2.05, 0.1, 4.1), Color("8c93a8"), true)
	var tints := [Color("d9d3e0"), Color("c2bccb"), Color("ff8a3d")]
	for row in 7:
		for column in 3:
			var at := Vector3(-0.66 + column * 0.66, 0.89, -0.72 + row * 0.57)
			mesh.append(StreetProps.gas_cylinder(tints[(row * 2 + column) % 3], false), Transform3D(Basis.IDENTITY, at))
	mesh.hull_box(Vector3(0, 1.42, 1.0), Vector3(1.95, 1.1, 3.95))
	for side: float in [-1.0, 1.0]:
		for y: float in [1.3, 1.75]:
			mesh.box(Vector3(side * 1.0, y, 1.0), Vector3(0.06, 0.09, 4.0), YELLOW)
		for i in 4:
			mesh.box(Vector3(side * 1.0, 1.36, -0.95 + i * 1.3), Vector3(0.09, 1.0, 0.09), YELLOW, true)
		var lamp := Vector3(side * 0.68, 0.98, -2.93)
		mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.1), 0.17, 10, CHROME, -1.0, LAMP, true)
		mesh.box(Vector3(side * 0.85, 0.72, 3.02), Vector3(0.24, 0.16, 0.08), RED)
		CarShell.wheel_arch(mesh, side * 0.99, 0.44, -1.9, 0.54)
	mesh.box(Vector3(0, 0.62, -3.02), Vector3(1.9, 0.2, 0.14), CHROME, true)
	# Loudspeaker horn on the roof.
	mesh.cylinder(Vector3(0, 2.36, -1.55), Vector3(0, 2.4, -2.2), 0.08, 10, CREAM, 0.3, DARK, true)
	mesh.box(Vector3(0, 2.2, -1.6), Vector3(0.12, 0.24, 0.12), DARK)


## The tow truck of Movibién: white and violet, very clean, with a long arm and a hook.
static func _tow_truck(mesh: MeshBuilder) -> void:
	CarShell.add(mesh, [[0.45, 0.9, -2.7, -0.75, 0.16], [0.65, 0.98, -2.83, -0.7, 0.2], [1.25, 0.98, -2.81, -0.7, 0.22],
			[1.95, 0.88, -2.45, -0.72, 0.2], [2.1, 0.78, -2.3, -0.8, 0.24]], [DARK, VIOLET, CREAM, CREAM],
			[0.0, 0.12, 0.85, 1.0], [0.0, 0.05, 0.95, 1.0], 2, GLASS, 0.05)
	mesh.box(Vector3(0, 0.66, 0.95), Vector3(1.8, 0.26, 3.5), DARK, true)
	mesh.box(Vector3(0, 0.95, 0.75), Vector3(2.0, 0.42, 2.9), VIOLET, true, CREAM)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 1.01, 0.95, 0.75), Vector3(0.03, 0.14, 2.7), Color("4dffd2"))
		mesh.box(Vector3(side * 0.62, 1.32, 0.1), Vector3(0.5, 0.36, 0.7), CHROME, true)
		var lamp := Vector3(side * 0.68, 0.98, -2.78)
		mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.1), 0.17, 10, CHROME, -1.0, LAMP, true)
		mesh.box(Vector3(side * 0.85, 0.95, 2.22), Vector3(0.24, 0.16, 0.06), RED)
		CarShell.wheel_arch(mesh, side * 0.99, 0.44, -1.75, 0.54)
		# The arm: two beams that meet behind the truck.
		mesh.cylinder(Vector3(side * 0.42, 1.15, 0.7), Vector3(side * 0.1, 2.45, 2.75), 0.09, 6, YELLOW, -1.0, YELLOW, true)
	mesh.cylinder(Vector3(-0.2, 2.45, 2.75), Vector3(0.2, 2.45, 2.75), 0.13, 8, DARK)
	mesh.cylinder(Vector3(0, 2.42, 2.75), Vector3(0, 1.35, 2.85), 0.025, 5, DARK)
	mesh.cylinder(Vector3(0, 1.35, 2.85), Vector3(0, 1.12, 2.85), 0.07, 6, RED, -1.0, RED, true)
	mesh.box(Vector3(0, 1.08, 2.95), Vector3(0.1, 0.1, 0.28), RED, true)
	mesh.box(Vector3(0, 0.62, -2.88), Vector3(1.9, 0.2, 0.14), CHROME, true)
	# Lights on the roof.
	mesh.box(Vector3(0, 2.17, -1.5), Vector3(1.3, 0.1, 0.3), DARK, true)
	for i in 4:
		mesh.box(Vector3(-0.48 + i * 0.32, 2.29, -1.5), Vector3(0.26, 0.16, 0.26), YELLOW if i % 2 == 0 else Color("ff8a3d"))


## Three wheels, a small engine and a painted cabin.
static func _mototaxi(mesh: MeshBuilder, color: Color) -> void:
	var trim := Color("e8323f")
	# Front end of the motorbike.
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(side * 0.11, 0.3, -1.05), Vector3(side * 0.13, 1.02, -0.72), 0.035, 5, CHROME)
		mesh.cylinder(Vector3(side * 0.1, 1.02, -0.72), Vector3(side * 0.42, 1.08, -0.55), 0.03, 5, DARK)
	mesh.box(Vector3(0, 0.62, -1.05), Vector3(0.2, 0.05, 0.55), trim, true)
	mesh.cylinder(Vector3(0, 0.92, -0.84), Vector3(0, 0.92, -0.98), 0.13, 10, CHROME, -1.0, LAMP, true)
	# Tank, seat and floor.
	mesh.ball(Vector3(0, 0.76, -0.42), Vector3(0.34, 0.3, 0.6), trim, 8, 5)
	mesh.box(Vector3(0, 0.7, 0.02), Vector3(0.32, 0.12, 0.45), DARK, true)
	mesh.box(Vector3(0, 0.34, 0.1), Vector3(0.95, 0.12, 1.9), DARK, true)
	# Passenger cabin.
	mesh.box(Vector3(0, 0.62, 0.95), Vector3(1.15, 0.5, 0.75), color, true)
	mesh.box(Vector3(0, 0.9, 0.78), Vector3(1.0, 0.1, 0.45), trim)
	mesh.box(Vector3(0, 1.2, 1.26), Vector3(1.1, 0.7, 0.08), color, true)
	mesh.box(Vector3(0, 1.3, 1.31), Vector3(0.7, 0.28, 0.02), GLASS)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.53, 1.25, 0.3), Vector3(0.05, 1.2, 0.05), CHROME)
		mesh.box(Vector3(side * 0.53, 1.12, -0.35), Vector3(0.05, 1.45, 0.05), CHROME)
		mesh.box(Vector3(side * 0.58, 0.72, 0.75), Vector3(0.16, 0.08, 0.75), trim, true)
		mesh.box(Vector3(side * 0.42, 0.62, 1.34), Vector3(0.14, 0.14, 0.05), RED)
	# Windshield and roof with a fringe.
	mesh.box(Vector3(0, 1.45, -0.38), Vector3(1.0, 0.55, 0.03), Color("9fc3e8"))
	mesh.box(Vector3(0, 1.9, 0.45), Vector3(1.24, 0.12, 1.85), color, true)
	_fringe(mesh, Vector3(0, 1.8, 0.45), Vector2(1.24, 1.85), [trim, CREAM])


## A pedal taxi with a canopy sewn by somebody's aunt.
static func _bicitaxi(mesh: MeshBuilder) -> void:
	var frame := Color("2ec4b6")
	var fork := Vector3(0, 0.95, -0.72)
	mesh.cylinder(Vector3(0, 0.36, -1.0), fork, 0.035, 5, frame, -1.0, frame, true)
	mesh.cylinder(fork, Vector3(0, 0.42, -0.25), 0.035, 5, frame, -1.0, frame, true)
	mesh.cylinder(Vector3(0, 0.42, -0.25), Vector3(0, 0.95, -0.02), 0.035, 5, frame)
	mesh.cylinder(Vector3(0, 0.88, -0.68), Vector3(0, 0.85, -0.05), 0.035, 5, frame)
	mesh.cylinder(Vector3(0, 0.42, -0.25), Vector3(0, 0.42, 0.65), 0.04, 5, frame)
	mesh.cylinder(Vector3(-0.34, 1.06, -0.62), Vector3(0.34, 1.06, -0.62), 0.025, 5, DARK)
	mesh.box(Vector3(0, 0.99, -0.0), Vector3(0.2, 0.08, 0.3), DARK, true)
	mesh.cylinder(Vector3(-0.03, 0.42, -0.25), Vector3(0.03, 0.42, -0.25), 0.12, 8, CHROME)
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.14, 0.42 + side * 0.14, -0.25), Vector3(0.14, 0.04, 0.09), DARK)
	mesh.cylinder(Vector3(-0.55, 0.36, 0.65), Vector3(0.55, 0.36, 0.65), 0.03, 5, DARK)
	# Bench, back and side panels.
	mesh.box(Vector3(0, 0.62, 0.62), Vector3(0.95, 0.16, 0.5), PINK, true)
	mesh.box(Vector3(0, 0.95, 0.92), Vector3(0.95, 0.55, 0.1), PINK, true)
	mesh.box(Vector3(0, 0.38, 0.28), Vector3(0.9, 0.06, 0.45), Color("d99a5b"))
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(side * 0.5, 0.72, 0.6), Vector3(0.05, 0.36, 0.65), YELLOW, true)
		for z: float in [0.12, 0.98]:
			mesh.box(Vector3(side * 0.48, 1.2, z), Vector3(0.045, 1.3, 0.045), frame)
	mesh.box(Vector3(0, 1.88, 0.5), Vector3(1.15, 0.1, 1.2), VIOLET, true)
	_fringe(mesh, Vector3(0, 1.8, 0.5), Vector2(1.15, 1.2), [YELLOW, PINK])


## Little cloth flags around a canopy.
static func _fringe(mesh: MeshBuilder, center: Vector3, size: Vector2, colors: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var across := int(size.x / 0.2)
		for i in across:
			var x := -size.x * 0.5 + (i + 0.5) * size.x / across
			mesh.ribbon(center + Vector3(x - 0.09, 0, side * size.y * 0.5), center + Vector3(x + 0.09, 0, side * size.y * 0.5),
					Vector3(0, 0.16, 0), colors[i % 2])
		var along := int(size.y / 0.2)
		for i in along:
			var z := -size.y * 0.5 + (i + 0.5) * size.y / along
			mesh.ribbon(center + Vector3(side * size.x * 0.5, 0, z - 0.09), center + Vector3(side * size.x * 0.5, 0, z + 0.09),
					Vector3(0, 0.16, 0), colors[i % 2])
