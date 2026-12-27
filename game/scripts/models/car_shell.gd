class_name CarShell
extends RefCounted
## Rounded vehicle bodies, built from stacked rings.
## Each ring is [height, half width, front z, rear z, corner radius], bottom to top.
## Cuts split the sides (rear to front) and ends; every second piece is a window.

const CORNER_STEPS := 3


static func _ring(values: Array, side_cuts: Array, end_cuts: Array, glass: PackedByteArray) -> PackedVector3Array:
	var y: float = values[0]
	var w: float = values[1]
	var front: float = values[2]
	var rear: float = values[3]
	var r: float = values[4]
	var points := PackedVector3Array()
	glass.clear()
	# Right side, front, left side, rear; each run is followed by its corner.
	var runs := [
		[Vector3(w, y, rear - r), Vector3(w, y, front + r), side_cuts],
		[Vector3(w - r, y, front), Vector3(-w + r, y, front), end_cuts],
		[Vector3(-w, y, front + r), Vector3(-w, y, rear - r), side_cuts],
		[Vector3(-w + r, y, rear), Vector3(w - r, y, rear), end_cuts],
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


static func add(mesh: MeshBuilder, shape: Array, bands: Array, side_cuts: Array, end_cuts: Array,
		glass_row: int, glass_color: Color, rise: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var glass := PackedByteArray()
	for values: Array in shape:
		rings.append(_ring(values, side_cuts, end_cuts, glass))
	var count := rings[0].size()
	for row in rings.size():
		var line := PackedVector3Array()
		var below := rings[maxi(row - 1, 0)]
		var above := rings[mini(row + 1, rings.size() - 1)]
		for i in count:
			var along := rings[row][(i + 1) % count] - rings[row][(i - 1 + count) % count]
			line.append(along.cross(above[i] - below[i]).normalized())
		normals.append(line)
	for row in rings.size() - 1:
		for i in count:
			var j := (i + 1) % count
			var color: Color = glass_color if row == glass_row and glass[i] == 1 else bands[row]
			mesh.quad_smooth(
					[rings[row][i], rings[row][j], rings[row + 1][j], rings[row + 1][i]],
					[normals[row][i], normals[row][j], normals[row + 1][j], normals[row + 1][i]], color)
	var top: Array = shape[-1]
	var roof := Vector3(0, top[0] + rise, (top[2] + top[3]) * 0.5)
	var floor_center := Vector3(0, shape[0][0], (shape[0][2] + shape[0][3]) * 0.5)
	for i in count:
		var j := (i + 1) % count
		mesh.triangle(roof, rings[-1][i], rings[-1][j], bands[-1])
		mesh.triangle(floor_center, rings[0][j], rings[0][i], bands[0])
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


## A dark half circle behind a wheel.
static func wheel_arch(mesh: MeshBuilder, x: float, y: float, z: float, radius: float) -> void:
	var side := signf(x)
	var center := Vector3(x, y, z)
	var last := Vector3.ZERO
	for i in 9:
		var angle := PI * i / 8
		var point := center + Vector3(0, sin(angle), side * cos(angle)) * radius
		if i > 0:
			mesh.triangle(center, last, point, Color("2a1c33"))
		last = point
