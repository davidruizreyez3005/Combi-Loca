class_name MeshBuilder
extends RefCounted
## Collects low-poly shapes into one mesh, plus an optional outline hull.
## Corners are given counterclockwise as seen from outside:
## bottom left, bottom right, top right, top left.
## Every shape is stored as quads, so all meshes share one index pattern and
## whole meshes can be copied with fast array operations.

var transform := Transform3D.IDENTITY
## Lower this for simple versions of round models.
var max_sides := 99
## Round parts smaller than this are left out, for models seen from far away.
var min_size := 0.0

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _hull_vertices := PackedVector3Array()
var _hull_normals := PackedVector3Array()
var _hull_indices := PackedInt32Array()


func vertex_count() -> int:
	return _vertices.size()


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color,
		uv := Toon.UV_WHITE) -> void:
	var normal := (b - a).cross(d - a).normalized()
	quad_smooth([a, b, c, d], [normal, normal, normal, normal], color, uv)


func quad_smooth(corners: Array[Vector3], normals: Array[Vector3], color: Color,
		uv := Toon.UV_WHITE) -> void:
	for i in 4:
		_vertices.append(transform * corners[i])
		_normals.append((transform.basis * normals[i]).normalized())
		_colors.append(color)
	_uvs.append(Vector2(uv.position.x, uv.end.y))
	_uvs.append(uv.end)
	_uvs.append(Vector2(uv.end.x, uv.position.y))
	_uvs.append(uv.position)


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (transform.basis * (b - a).cross(c - a)).normalized()
	for corner: Vector3 in [a, b, c, c]:
		_vertices.append(transform * corner)
		_normals.append(normal)
		_colors.append(color)
		_uvs.append(Toon.UV_WHITE.get_center())


## A box without its bottom. Set "hull" to give it an outline.
func box(center: Vector3, size: Vector3, color: Color, hull := false, top_color := color) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for sy: float in [-1.0, 1.0]:
		p.append(center + Vector3(-h.x, sy * h.y, h.z))
		p.append(center + Vector3(h.x, sy * h.y, h.z))
		p.append(center + Vector3(h.x, sy * h.y, -h.z))
		p.append(center + Vector3(-h.x, sy * h.y, -h.z))
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], color)
	quad(p[4], p[5], p[6], p[7], top_color)
	if hull:
		hull_box(center, size)


func hull_box(center: Vector3, size: Vector3) -> void:
	var first := _hull_vertices.size()
	for i in 8:
		var corner := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		_hull_vertices.append(transform * (center + corner * size * 0.5))
		_hull_normals.append((transform.basis * corner).normalized())
	for face: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
		_hull_quad(first + face[0], first + face[1], first + face[2], first + face[3])


## Hull from a grid of points: rows of closed rings, bottom to top.
func hull_rings(points: Array[PackedVector3Array], normals: Array[PackedVector3Array]) -> void:
	var first := _hull_vertices.size()
	var count := points[0].size()
	for row in points.size():
		for i in count:
			_hull_vertices.append(transform * points[row][i])
			_hull_normals.append((transform.basis * normals[row][i]).normalized())
	for row in points.size() - 1:
		for i in count:
			var a := first + row * count + i
			var b := first + row * count + (i + 1) % count
			_hull_quad(a, b, b + count, a + count)


## A closed cylinder or cone between two points.
func cylinder(from: Vector3, to: Vector3, radius: float, sides: int, color: Color,
		end_radius := -1.0, cap_color := color, hull := false) -> void:
	sides = mini(sides, max_sides)
	if end_radius < 0.0:
		end_radius = radius
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var other := axis.cross(side)
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var around := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var out := side * cos(angle) + other * sin(angle)
		around.append(out)
		bottom.append(from + out * radius)
		top.append(to + out * end_radius)
	for i in sides:
		var j := (i + 1) % sides
		quad_smooth([bottom[i], bottom[j], top[j], top[i]], [around[i], around[j], around[j], around[i]], color)
	bottom.reverse()
	_fan(bottom, -axis, cap_color)
	if end_radius > 0.0:
		_fan(top, axis, cap_color)
	bottom.reverse()
	if hull:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for out in around:
			low.append(out - axis)
			high.append(out + axis)
		var from_center := PackedVector3Array()
		var to_center := PackedVector3Array()
		var down := PackedVector3Array()
		var up := PackedVector3Array()
		for i in sides:
			from_center.append(from)
			to_center.append(to)
			down.append(-axis)
			up.append(axis)
		hull_rings([from_center, bottom, top, to_center], [down, low, high, up])


## A flat many-sided face, with one quad for every two corners.
func _fan(points: PackedVector3Array, normal: Vector3, color: Color) -> void:
	var last := points.size() - 1
	for i in range(1, last, 2):
		quad_smooth([points[0], points[i], points[i + 1], points[mini(i + 2, last)]],
				[normal, normal, normal, normal], color)


## A round shape from a profile of (radius, height) points, bottom to top.
## Good for heads, skirts, tanks and domes. "stretch" makes it oval.
func lathe(base: Vector3, profile: Array[Vector2], sides: int, color: Color, hull := true,
		stretch := Vector2.ONE) -> void:
	sides = mini(sides, max_sides)
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for row in profile.size():
		var slope := profile[mini(row + 1, profile.size() - 1)] - profile[maxi(row - 1, 0)]
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var around := Vector3(cos(angle), 0, -sin(angle))
			ring.append(base + Vector3(around.x * stretch.x, 0, around.z * stretch.y) * profile[row].x
					+ Vector3.UP * profile[row].y)
			var normal := around * slope.y + Vector3.DOWN * slope.x
			if profile[row].x < 0.001:
				normal = Vector3.UP if row > 0 else Vector3.DOWN
			out.append(normal.normalized())
		points.append(ring)
		normals.append(out)
	for row in profile.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			quad_smooth([points[row][i], points[row][j], points[row + 1][j], points[row + 1][i]],
					[normals[row][i], normals[row][j], normals[row + 1][j], normals[row + 1][i]], color)
	if hull:
		hull_rings(points, normals)


## A solid between two closed rings with the same number of corners, for leaning walls
## and cut shapes. Rings are counterclockwise from above, starting front left.
func prism(low: PackedVector3Array, high: PackedVector3Array, color: Color, hull := false, top_color := color) -> void:
	var count := low.size()
	var middle := Vector3.ZERO
	for point in high:
		middle += point / count
	for i in count:
		var j := (i + 1) % count
		quad(low[i], low[j], high[j], high[i], color)
		triangle(middle, high[i], high[j], top_color)
	if hull:
		var rows: Array[PackedVector3Array] = [low, high]
		var normals: Array[PackedVector3Array] = []
		var tip := PackedVector3Array()
		tip.resize(count)
		tip.fill(middle)
		rows.append(tip)
		for ring in 3:
			var out := PackedVector3Array()
			for i in count:
				var away := (rows[ring][i] - middle) * Vector3(1, 0, 1)
				out.append((away.normalized() + Vector3.UP * [-0.5, 0.7, 1.0][ring]).normalized())
			normals.append(out)
		hull_rings(rows, normals)


## An egg or ball: a lathe with a round profile.
func ball(center: Vector3, size: Vector3, color: Color, sides := 10, rows := 6, hull := true) -> void:
	if maxf(size.x, maxf(size.y, size.z)) < min_size:
		return
	rows = mini(rows, max_sides)
	var profile: Array[Vector2] = []
	for i in rows + 1:
		var angle := PI * i / rows - PI / 2
		profile.append(Vector2(maxf(cos(angle), 0.0), sin(angle) * size.y * 0.5))
	lathe(center, profile, sides, color, hull, Vector2(size.x, size.z) * 0.5)


## A skin over closed rings with the same number of corners: limbs, robes, folded steel.
## The direction of the rings does not matter. "tints" gives each side its own color.
func loft(rings: Array[PackedVector3Array], color: Color, smooth := false, hull := true, tints: Array[Color] = []) -> void:
	var count := rings[0].size()
	var last := rings.size() - 1
	var centers := PackedVector3Array()
	for ring in rings:
		var sum := Vector3.ZERO
		for point in ring:
			sum += point
		centers.append(sum / count)
	var facing := 0.0
	for row in last:
		for i in count:
			var j := (i + 1) % count
			facing += (rings[row + 1][j] - rings[row][i]).cross(rings[row + 1][i] - rings[row][j]).dot(
					rings[row][i] + rings[row + 1][j] - centers[row] - centers[row + 1])
	var rows: Array[PackedVector3Array] = []
	for ring in rings:
		var copy := ring.duplicate()
		if facing < 0.0:
			copy.reverse()
		rows.append(copy)
	var normals: Array[PackedVector3Array] = []
	for row in rows.size():
		var axis := (centers[mini(row + 1, last)] - centers[maxi(row - 1, 0)]).normalized()
		var out := PackedVector3Array()
		for point in rows[row]:
			var away := point - centers[row]
			away -= axis * away.dot(axis)
			out.append(away.normalized() if away.length() > 0.001 else axis * (1.0 if row > 0 else -1.0))
		normals.append(out)
	for row in last:
		for i in count:
			var j := (i + 1) % count
			var corners: Array[Vector3] = [rows[row][i], rows[row][j], rows[row + 1][j], rows[row + 1][i]]
			var flat := (corners[2] - corners[0]).cross(corners[3] - corners[1]).normalized()
			var tint := color
			if not tints.is_empty():
				tint = tints[(posmod(count - 2 - i, count) if facing < 0.0 else i) % tints.size()]
			if smooth:
				quad_smooth(corners, [normals[row][i], normals[row][j], normals[row + 1][j], normals[row + 1][i]], tint)
			else:
				quad_smooth(corners, [flat, flat, flat, flat], tint)
	for row: int in [0, last]:
		if rows[row][0].distance_to(centers[row]) < 0.001:
			continue
		for i in count:
			var j := (i + 1) % count
			if row == 0:
				triangle(centers[row], rows[row][j], rows[row][i], color)
			else:
				triangle(centers[row], rows[row][i], rows[row][j], color)
	if hull:
		var ends: Array[PackedVector3Array] = []
		var tips: Array[PackedVector3Array] = []
		for row: int in [0, last]:
			var end := PackedVector3Array()
			var tip := PackedVector3Array()
			end.resize(count)
			tip.resize(count)
			end.fill(centers[row])
			tip.fill((centers[row] - centers[1 if row == 0 else last - 1]).normalized())
			ends.append(end)
			tips.append(tip)
			for i in count:
				normals[row][i] = (normals[row][i] + tip[i] * 0.7).normalized()
		hull_rings([ends[0]] as Array[PackedVector3Array] + rows + ([ends[1]] as Array[PackedVector3Array]),
				[tips[0]] as Array[PackedVector3Array] + normals + ([tips[1]] as Array[PackedVector3Array]))


## A flat shape with thickness, cut out of a sheet that stands and faces +Z.
func cutout(points: PackedVector2Array, z: float, depth: float, color: Color, side_color := color, hull := true) -> void:
	var shape := points.duplicate()
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	# Godot counts y downward, so "clockwise" there is counterclockwise here.
	var area := 0.0
	for i in shape.size():
		area += shape[i].cross(shape[(i + 1) % shape.size()])
	if area < 0.0:
		shape.reverse()
	var count := shape.size()
	var index := Geometry2D.triangulate_polygon(shape)
	var low := z - depth * 0.5
	var high := z + depth * 0.5
	var at := func(p: Vector2, level: float) -> Vector3: return Vector3(p.x, p.y, level)
	for i in range(0, index.size(), 3):
		var a := shape[index[i]]
		var b := shape[index[i + 1]]
		var c := shape[index[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var swap := b
			b = c
			c = swap
		triangle(at.call(a, high), at.call(b, high), at.call(c, high), color)
		triangle(at.call(a, low), at.call(c, low), at.call(b, low), color)
	for i in count:
		var a := shape[i]
		var b := shape[(i + 1) % count]
		quad(at.call(a, low), at.call(b, low), at.call(b, high), at.call(a, high), side_color)
	if not hull:
		return
	var first := _hull_vertices.size()
	for level: float in [low, high]:
		for i in count:
			var before := (shape[i] - shape[posmod(i - 1, count)]).normalized()
			var after := (shape[(i + 1) % count] - shape[i]).normalized()
			var out := Vector2(before.y + after.y, -before.x - after.x).normalized()
			_hull_vertices.append(transform * (at.call(shape[i], level) as Vector3))
			_hull_normals.append((transform.basis * Vector3(out.x, out.y, 0.8 if level == high else -0.8)).normalized())
	for i in count:
		var j := (i + 1) % count
		_hull_quad(first + i, first + j, first + count + j, first + count + i)
	for i in range(0, index.size(), 3):
		var t := [index[i], index[i + 1], index[i + 2]]
		if (shape[t[1]] - shape[t[0]]).cross(shape[t[2]] - shape[t[0]]) < 0.0:
			t = [t[0], t[2], t[1]]
		_hull_quad(first + count + t[0], first + count + t[1], first + count + t[2], first + count + t[2])
		_hull_quad(first + t[0], first + t[2], first + t[1], first + t[1])


## A chiseled plate, mirrored on both sides of x. Points are (forward, up), and
## counterclockwise when forward points right. The shape must be convex.
func slab(points: PackedVector2Array, x: float, half_edge: float, half_face: float, inset: float,
		color: Color, side_color := color, hull := true) -> void:
	var count := points.size()
	var middle := Vector2.ZERO
	for point in points:
		middle += point / count
	var at := func(point: Vector2, side: float) -> Vector3: return Vector3(x + side, point.y, -point.x)
	var inner := PackedVector2Array()
	for point in points:
		inner.append(point.lerp(middle, inset))
	for i in count:
		var j := (i + 1) % count
		quad(at.call(points[i], -half_edge), at.call(points[j], -half_edge),
				at.call(points[j], half_edge), at.call(points[i], half_edge), color)
		quad(at.call(points[i], half_edge), at.call(points[j], half_edge),
				at.call(inner[j], half_face), at.call(inner[i], half_face), side_color)
		quad(at.call(points[j], -half_edge), at.call(points[i], -half_edge),
				at.call(inner[i], -half_face), at.call(inner[j], -half_face), side_color)
		triangle(at.call(middle, half_face), at.call(inner[i], half_face), at.call(inner[j], half_face), side_color)
		triangle(at.call(middle, -half_face), at.call(inner[j], -half_face), at.call(inner[i], -half_face), side_color)
	if not hull:
		return
	var rows: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for step: Array in [[-half_face, 1.0], [-half_face, inset], [-half_edge, 0.0], [half_edge, 0.0], [half_face, inset], [half_face, 1.0]]:
		var row := PackedVector3Array()
		var out := PackedVector3Array()
		for i in count:
			row.append(at.call(points[i].lerp(middle, step[1]), step[0]))
			var away := (points[i] - middle).normalized() * (0.0 if step[1] == 1.0 else 1.0)
			out.append(Vector3(signf(step[0]), away.y, -away.x).normalized())
		rows.append(row)
		normals.append(out)
	hull_rings(rows, normals)


## A thin flat ribbon that faces the given direction, visible from both sides.
func ribbon(from: Vector3, to: Vector3, width: Vector3, color: Color) -> void:
	var h := width * 0.5
	quad(from - h, to - h, to + h, from + h, color)
	quad(to - h, from - h, from + h, to + h, color)


## Copy another mesh in, moved and scaled. Fast enough for hundreds of houses.
func append(other: MeshBuilder, place: Transform3D) -> void:
	var turn := Transform3D(place.basis.orthonormalized(), Vector3.ZERO)
	_vertices.append_array(place * other._vertices)
	_normals.append_array(turn * other._normals)
	_colors.append_array(other._colors)
	_uvs.append_array(other._uvs)
	var first := _hull_vertices.size()
	_hull_vertices.append_array(place * other._hull_vertices)
	_hull_normals.append_array(turn * other._hull_normals)
	for index in other._hull_indices:
		_hull_indices.append(first + index)


func build() -> ArrayMesh:
	return mesh_from(arrays())


## The outline mesh, or null when no shape asked for one.
func build_hull() -> ArrayMesh:
	return null if _hull_vertices.is_empty() else mesh_from(hull_arrays())


static func mesh_from(arrays_in: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not arrays_in.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_in)
	return mesh


## Surface arrays, safe to make in a worker thread. Empty without shapes.
func arrays() -> Array:
	if _vertices.is_empty():
		return []
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = _vertices
	out[Mesh.ARRAY_NORMAL] = _normals
	out[Mesh.ARRAY_COLOR] = _colors
	out[Mesh.ARRAY_TEX_UV] = _uvs
	out[Mesh.ARRAY_INDEX] = quad_indices(_vertices.size() / 4)
	return out


func hull_arrays() -> Array:
	if _hull_vertices.is_empty():
		return []
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = _hull_vertices
	out[Mesh.ARRAY_NORMAL] = _hull_normals
	out[Mesh.ARRAY_INDEX] = _hull_indices
	return out


## Two clockwise triangles per quad, which Godot treats as front faces.
static func quad_indices(quads: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(quads * 6)
	for i in quads:
		var first := i * 4
		var at := i * 6
		out[at] = first
		out[at + 1] = first + 2
		out[at + 2] = first + 1
		out[at + 3] = first
		out[at + 4] = first + 3
		out[at + 5] = first + 2
	return out


## Make a node with the mesh and its outline as a child in the "outlines" group.
func to_node(material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = build()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hull := build_hull()
	if hull != null:
		node.add_child(outline_node(hull))
	return node


static func outline_node(hull: ArrayMesh) -> MeshInstance3D:
	var lines := MeshInstance3D.new()
	lines.name = "Outline"
	lines.mesh = hull
	lines.material_override = Toon.outline()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.extra_cull_margin = 0.2
	lines.add_to_group("outlines")
	lines.visible = GameSettings.quality != GameSettings.Quality.LOW
	return lines


func _hull_quad(a: int, b: int, c: int, d: int) -> void:
	_hull_indices.append_array([a, c, b, a, d, c])
