class_name CombiModel
extends RefCounted
## The combi, modeled in code. An original design, not a copy of a real van.

const TEAL := Color("17b0a4")
const CREAM := Color("fff1d2")
const PINK := Color("f0437a")
const GLASS := Color("33406b")
const DARK := Color("2a1c33")
const CHROME := Color("d9d3e0")
const YELLOW := Color("ffc53d")
const RED := Color("e8323f")

## Body rings from bottom to top: height, half width, front z, rear z, corner radius.
const RINGS := [
	[0.36, 0.86, -2.18, 2.2, 0.2],
	[0.55, 0.94, -2.32, 2.3, 0.24],
	[1.06, 0.96, -2.31, 2.31, 0.26],
	[1.18, 0.94, -2.25, 2.28, 0.26],
	[1.80, 0.83, -1.92, 2.15, 0.28],
	[1.99, 0.76, -1.74, 2.05, 0.34],
	[2.07, 0.58, -1.5, 1.85, 0.34],
]
## Split points along a side (rear to front) and across the front or rear.
const SIDE_CUTS := [0.0, 0.03, 0.235, 0.27, 0.475, 0.51, 0.715, 0.75, 0.985, 1.0]
const END_CUTS := [0.0, 0.03, 0.49, 0.51, 0.97, 1.0]


static func build_body() -> MeshInstance3D:
	return body_mesh().to_node(Toon.paint())


static func body_mesh() -> MeshBuilder:
	var mesh := MeshBuilder.new()
	CarShell.add(mesh, RINGS, [DARK, TEAL, PINK, CREAM, CREAM, CREAM], SIDE_CUTS, END_CUTS, 3, GLASS, 0.03)
	_details(mesh)
	return mesh


static func build_wheel(radius: float) -> MeshInstance3D:
	return VehicleModels.wheel(radius, 0.26, CREAM, PINK).to_node(Toon.world())


static func _details(mesh: MeshBuilder) -> void:
	# Bumpers, plates and lights.
	mesh.box(Vector3(0, 0.5, -2.36), Vector3(1.7, 0.17, 0.16), CHROME, true)
	mesh.box(Vector3(0, 0.5, 2.35), Vector3(1.7, 0.17, 0.16), CHROME, true)
	mesh.box(Vector3(0, 0.72, -2.32), Vector3(0.8, 0.1, 0.05), DARK)
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(side * 0.62, 0.84, -2.27)
		mesh.cylinder(lamp, lamp + Vector3(0, 0, -0.09), 0.18, 12, CHROME, -1.0, CHROME, true)
		mesh.cylinder(lamp + Vector3(0, 0, -0.09), lamp + Vector3(0, 0, -0.11), 0.14, 12, Color("fff7b8"))
		mesh.box(Vector3(side * 0.62, 1.12, -2.29), Vector3(0.2, 0.07, 0.06), YELLOW)
		mesh.box(Vector3(side * 0.74, 0.86, 2.31), Vector3(0.18, 0.34, 0.06), RED)
		mesh.box(Vector3(side * 0.74, 0.64, 2.31), Vector3(0.18, 0.1, 0.06), YELLOW)
		# Mirrors.
		mesh.box(Vector3(side * 1.06, 1.36, -1.72), Vector3(0.2, 0.26, 0.1), PINK, true)
		CarShell.wheel_arch(mesh, side * 0.966, 0.37, -1.45, 0.47)
		CarShell.wheel_arch(mesh, side * 0.966, 0.37, 1.4, 0.47)
		# Hand-painted name on the side, between the wheels.
		var x := side * 0.972
		var from := Vector3(x, 0.6, side * 0.72)
		var to := Vector3(x, 0.6, side * -0.72)
		var rise := Vector3(0, 0.42, 0)
		mesh.quad(from, to, to + rise, from + rise, Color.WHITE, Toon.UV_NEZA)
		# Door seams.
		for z: float in [-0.88, 0.82]:
			mesh.box(Vector3(side * 0.95, 0.84, z), Vector3(0.03, 0.56, 0.025), DARK)
	# Route sign above the windshield, lettered on both faces.
	mesh.box(Vector3(0, 2.2, -1.36), Vector3(1.24, 0.42, 0.14), YELLOW, true)
	mesh.quad(Vector3(0.58, 2.03, -1.44), Vector3(-0.58, 2.03, -1.44), Vector3(-0.58, 2.37, -1.44),
			Vector3(0.58, 2.37, -1.44), Color.WHITE, Toon.UV_PLAQUE)
	# El Sonido: two speakers on a roof rack, facing back.
	mesh.box(Vector3(0, 2.13, 0.95), Vector3(1.4, 0.08, 1.3), DARK, true)
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * 0.36, 2.47, 1.12)
		mesh.box(center, Vector3(0.64, 0.6, 0.62), PINK if side < 0 else YELLOW, true)
		var cone := center + Vector3(0, -0.05, 0.31)
		mesh.cylinder(cone, cone + Vector3(0, 0, 0.03), 0.2, 12, DARK)
		mesh.cylinder(cone, cone + Vector3(0, 0, 0.06), 0.09, 8, CREAM)
		var horn := center + Vector3(0, 0, -0.31)
		mesh.cylinder(horn, horn + Vector3(0, 0, -0.03), 0.2, 12, DARK)
		mesh.cylinder(horn, horn + Vector3(0, 0, -0.06), 0.09, 8, CREAM)
