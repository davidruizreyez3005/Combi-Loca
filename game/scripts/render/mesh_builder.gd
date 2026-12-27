class_name MeshBuilder
extends RefCounted
## Collects low-poly shapes into one mesh, plus an optional outline hull.
## Corners are given counterclockwise as seen from outside:
## bottom left, bottom right, top right, top left.

var transform := Transform3D.IDENTITY

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _indices := PackedInt32Array()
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
	var first := _vertices.size()
	for i in 4:
		_vertices.append(transform * corners[i])
		_normals.append((transform.basis * normals[i]).normalized())
		_colors.append(color)
	_uvs.append(Vector2(uv.position.x, uv.end.y))
	_uvs.append(uv.end)
	_uvs.append(Vector2(uv.end.x, uv.position.y))
	_uvs.append(uv.position)
	# Godot treats clockwise triangles as front faces.
	_indices.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var first := _vertices.size()
	var normal := (transform.basis * (b - a).cross(c - a)).normalized()
	for corner: Vector3 in [a, b, c]:
		_vertices.append(transform * corner)
		_normals.append(normal)
		_colors.append(color)
		_uvs.append(Toon.UV_WHITE.get_center())
	_indices.append_array([first, first + 2, first + 1])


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
		if end_radius > 0.0:
			triangle(to, top[i], top[j], cap_color)
		triangle(from, bottom[j], bottom[i], cap_color)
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


## A thin flat ribbon that faces the given direction, visible from both sides.
func ribbon(from: Vector3, to: Vector3, width: Vector3, color: Color) -> void:
	var h := width * 0.5
	quad(from - h, to - h, to + h, from + h, color)
	quad(to - h, from - h, from + h, to + h, color)


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The outline mesh, or null when no shape asked for one.
func build_hull() -> ArrayMesh:
	if _hull_vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _hull_vertices
	arrays[Mesh.ARRAY_NORMAL] = _hull_normals
	arrays[Mesh.ARRAY_INDEX] = _hull_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Make a node with the mesh and its outline as a child in the "outlines" group.
func to_node(material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = build()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hull := build_hull()
	if hull != null:
		var lines := MeshInstance3D.new()
		lines.name = "Outline"
		lines.mesh = hull
		lines.material_override = Toon.outline()
		lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lines.extra_cull_margin = 0.2
		node.add_child(lines)
	return node


func _hull_quad(a: int, b: int, c: int, d: int) -> void:
	_hull_indices.append_array([a, c, b, a, d, c])
