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
const CORNER_STEPS := 3


static func build_body() -> MeshInstance3D:
	var mesh := MeshBuilder.new()
	_shell(mesh)
	_details(mesh)
	return mesh.to_node(Toon.paint())


static func build_wheel(radius: float) -> MeshInstance3D:
	var mesh := MeshBuilder.new()
	var width := 0.13
	mesh.cylinder(Vector3(-width, 0, 0), Vector3(width, 0, 0), radius, 14, DARK, -1.0, DARK, true)
	for side: float in [-1.0, 1.0]:
		var face := Vector3(side * width, 0, 0)
		mesh.cylinder(face, face + Vector3(side * 0.015, 0, 0), radius * 0.62, 10, CREAM)
		mesh.cylinder(face, face + Vector3(side * 0.04, 0, 0), radius * 0.26, 6, PINK)
	return mesh.to_node(Toon.world())


static func _ring(values: Array, glass: PackedByteArray) -> PackedVector3Array:
	var y: float = values[0]
	var w: float = values[1]
	var front: float = values[2]
	var rear: float = values[3]
	var r: float = values[4]
	var points := PackedVector3Array()
	glass.clear()
	# Right side, front, left side, rear; each run is followed by its corner.
	var runs := [
		[Vector3(w, y, rear - r), Vector3(w, y, front + r), SIDE_CUTS],
		[Vector3(w - r, y, front), Vector3(-w + r, y, front), END_CUTS],
		[Vector3(-w, y, front + r), Vector3(-w, y, rear - r), SIDE_CUTS],
		[Vector3(-w + r, y, rear), Vector3(w - r, y, rear), END_CUTS],
	]
	var centers := [
		Vector3(w - r, y, front + r), Vector3(-w + r, y, front + r),
		Vector3(-w + r, y, rear - r), Vector3(w - r, y, rear - r),
	]
	for i in 4:
		var cuts: Array = runs[i][2]
		for k in cuts.size():
			# The left side runs front to rear, so mirror its cuts.
			var t: float = 1.0 - cuts[cuts.size() - 1 - k] if i == 2 else cuts[k]
			points.append((runs[i][0] as Vector3).lerp(runs[i][1], t))
			var segment := cuts.size() - 2 - k if i == 2 else k
			glass.append(1 if k < cuts.size() - 1 and segment % 2 == 1 else 0)
		for k in range(1, CORNER_STEPS):
			var angle := (i + float(k) / CORNER_STEPS) * PI / 2
			points.append(centers[i] + Vector3(cos(angle), 0, -sin(angle)) * r)
			glass.append(0)
	return points


static func _shell(mesh: MeshBuilder) -> void:
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var glass := PackedByteArray()
	for values: Array in RINGS:
		rings.append(_ring(values, glass))
	var count := rings[0].size()
	for row in rings.size():
		var line := PackedVector3Array()
		var below := rings[maxi(row - 1, 0)]
		var above := rings[mini(row + 1, rings.size() - 1)]
		for i in count:
			var along := rings[row][(i + 1) % count] - rings[row][(i - 1 + count) % count]
			line.append(along.cross(above[i] - below[i]).normalized())
		normals.append(line)
	var bands := [DARK, TEAL, PINK, CREAM, CREAM, CREAM]
	for row in rings.size() - 1:
		for i in count:
			var j := (i + 1) % count
			var color: Color = GLASS if row == 3 and glass[i] == 1 else bands[row]
			mesh.quad_smooth(
					[rings[row][i], rings[row][j], rings[row + 1][j], rings[row + 1][i]],
					[normals[row][i], normals[row][j], normals[row + 1][j], normals[row + 1][i]], color)
	var roof := Vector3(0, 2.1, 0.17)
	var floor_center := Vector3(0, 0.36, 0)
	for i in count:
		var j := (i + 1) % count
		mesh.triangle(roof, rings[-1][i], rings[-1][j], CREAM)
		mesh.triangle(floor_center, rings[0][j], rings[0][i], DARK)
	# Close the outline hull at the roof and the floor.
	var caps_low := PackedVector3Array()
	var caps_high := PackedVector3Array()
	var down := PackedVector3Array()
	var up := PackedVector3Array()
	for i in count:
		caps_low.append(floor_center)
		caps_high.append(roof)
		down.append(Vector3.DOWN)
		up.append(Vector3.UP)
	rings.push_front(caps_low)
	rings.push_back(caps_high)
	normals.push_front(down)
	normals.push_back(up)
	mesh.hull_rings(rings, normals)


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
		_wheel_arch(mesh, side, -1.45)
		_wheel_arch(mesh, side, 1.4)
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


static func _wheel_arch(mesh: MeshBuilder, side: float, z: float) -> void:
	var center := Vector3(side * 0.966, 0.37, z)
	var last := Vector3.ZERO
	for i in 9:
		var angle := PI * i / 8
		var point := center + Vector3(0, sin(angle), -side * -cos(angle)) * 0.47
		if i > 0:
			mesh.triangle(center, last, point, DARK)
		last = point
