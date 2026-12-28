class_name StreetKit
extends RefCounted
## Street pieces shared by the practice block and the real map.

const CURB := 0.15
const TOPE_HEIGHT := 0.17
const TOPE_FOOT := 1.1
const TOPE_FLAT := 0.35
const ASPHALT := Color("6d6580")
const SIDEWALK_COLOR := Color("e3cdbd")
const CURB_COLOR := Color("ffd23f")
const PAINT := Color("fff3d6")
const GRASS := Color("8fc74e")
const POLE := Color("a89a9a")
const WIRE := Color("33263d")
const DARK := Color("2a1c33")
## Where the three boxes of a traffic light hang.
const LIGHT_BOXES: Array[Vector3] = [Vector3(-5.4, 5.3, 0), Vector3(-3.0, 5.05, 0), Vector3(-0.28, 3.1, 0)]
const FLAGS := [Color("ff4f8b"), Color("ffd23f"), Color("2ec4b6"), Color("8b5cf6"), Color("ff7f3f")]


## A painted rectangle on the ground.
static func mark(mesh: MeshBuilder, at: Vector3, size: Vector2, color := PAINT, y := 0.012) -> void:
	var h := size * 0.5
	mesh.quad(at + Vector3(-h.x, y, h.y), at + Vector3(h.x, y, h.y),
			at + Vector3(h.x, y, -h.y), at + Vector3(-h.x, y, -h.y), color)


## A striped speed bump across a street that runs along the local Z axis.
static func tope(mesh: MeshBuilder, place: Transform3D, width: float) -> void:
	mesh.transform = place
	var half := width * 0.5 - 0.2
	var stripes := 8
	for i in stripes:
		var a := -half + half * 2.0 * i / stripes
		var b := a + half * 2.0 / stripes
		var color := CURB_COLOR if i % 2 == 0 else Color("3a2b45")
		var h := TOPE_HEIGHT
		mesh.quad(Vector3(a, 0, TOPE_FOOT), Vector3(b, 0, TOPE_FOOT), Vector3(b, h, TOPE_FLAT), Vector3(a, h, TOPE_FLAT), color)
		mesh.quad(Vector3(a, h, TOPE_FLAT), Vector3(b, h, TOPE_FLAT), Vector3(b, h, -TOPE_FLAT), Vector3(a, h, -TOPE_FLAT), color)
		mesh.quad(Vector3(a, h, -TOPE_FLAT), Vector3(b, h, -TOPE_FLAT), Vector3(b, 0, -TOPE_FOOT), Vector3(a, 0, -TOPE_FOOT), color)
	mesh.transform = Transform3D.IDENTITY


## Corners of the bump: left side from front to back, then right side.
static func tope_points(place: Transform3D, width: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var half := width * 0.5 - 0.2
	for x: float in [-half, half]:
		for corner: Vector2 in [Vector2(0, TOPE_FOOT), Vector2(TOPE_HEIGHT, TOPE_FLAT),
				Vector2(TOPE_HEIGHT, -TOPE_FLAT), Vector2(0, -TOPE_FOOT)]:
			points.append(place * Vector3(x, corner.x, corner.y))
	return points


## A pothole with a puddle, as Vector3(x, z, radius).
static func pothole(mesh: MeshBuilder, hole: Vector3) -> void:
	for ring: Array in [[1.25, Color("544c66"), 0.013], [1.0, Color("2f2740"), 0.018], [0.55, Color("7ea6c9"), 0.023]]:
		var previous := Vector3.ZERO
		for i in 10:
			var angle := TAU * i / 9
			var wobble := 1.0 + 0.14 * sin(i % 9 * 2.7 + hole.x)
			var point := Vector3(hole.x + cos(angle) * hole.z * ring[0] * wobble, ring[2],
					hole.y - sin(angle) * hole.z * ring[0] * wobble)
			if i > 0:
				mesh.triangle(Vector3(hole.x, ring[2], hole.y), previous, point, ring[1])
			previous = point


static func tree(mesh: MeshBuilder, at: Vector3, size: float, shade: float, crown := 1.0) -> void:
	var tall := lerpf(2.2, 3.0, size) * (1.0 + (crown - 1.0) * 0.9)
	mesh.cylinder(at, at + Vector3(0, tall, 0), 0.16 * crown, 6, Color("fff3e0"))
	var green: Color = [Color("4fa85a"), Color("6cbf4b"), Color("3f9a6b")][int(shade * 2.99)]
	var middle := at + Vector3(0, tall + 0.7 * crown, 0)
	mesh.cylinder(middle - Vector3(0, 1.1 * crown, 0), middle, 0.7 * crown, 7, green, 1.5 * crown)
	mesh.cylinder(middle, middle + Vector3(0, 1.3 * crown, 0), 1.5 * crown, 7, green, 0.5 * crown)
	# One outline around both halves of the crown.
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for ring: Vector3 in [Vector3(0.0, -1.1, -1), Vector3(0.7, -1.1, -1), Vector3(1.5, 0, 0), Vector3(0.5, 1.3, 1), Vector3(0.0, 1.3, 1)]:
		var row := PackedVector3Array()
		var out := PackedVector3Array()
		for i in 7:
			# Same corner order as MeshBuilder.cylinder with an upward axis.
			var around := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * i / 7)
			row.append(middle + (around * ring.x + Vector3(0, ring.y, 0)) * crown)
			out.append((around * signf(ring.x) + Vector3(0, ring.z, 0)).normalized())
		points.append(row)
		normals.append(out)
	mesh.hull_rings(points, normals)


## A date palm like those on the camellones: a thick trunk and a full round crown.
## "fine" gets the upper leaves and the rings of the trunk, for a close look.
static func palm(mesh: MeshBuilder, at: Vector3, size: float, shade: float, fine: MeshBuilder = null) -> void:
	var tall := 5.6 * size
	var lean := Vector3(sin(shade * 40.0), 0, cos(shade * 40.0)) * 0.25
	var top := at + Vector3(0, tall, 0) + lean
	mesh.cylinder(at, top, 0.4, 6, Color("a98468"), 0.3, Color("a98468"), true)
	if fine != null:
		for i in 3:
			var from := at.lerp(top, 0.16 + i * 0.26)
			fine.cylinder(from, from + Vector3(0, 0.2, 0), 0.41 - i * 0.024, 6, Color("8a6850"), 0.48 - i * 0.024)
		# The ball under the leaves, where old ones were cut.
		fine.cylinder(top - Vector3(0, 0.75, 0), top + Vector3(0, 0.15, 0), 0.32, 7, Color("c9903f"), 0.62)
		for i in 6:
			var up := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 6 + shade * 6.0)
			var across := up.cross(Vector3.UP) * 0.42 * size
			var knee := top + (up * 0.95 + Vector3(0, 1.15, 0)) * size
			var end := top + (up * 1.95 + Vector3(0, 0.95, 0)) * size
			var bright := Color("6cbf4b")
			fine.quad(top - across * 0.3, top + across * 0.3, knee + across, knee - across, bright)
			fine.quad(top + across * 0.3, top - across * 0.3, knee - across, knee + across, bright.darkened(0.25))
			fine.triangle(knee - across, knee + across, end, bright)
			fine.triangle(knee + across, knee - across, end, bright.darkened(0.25))
	for i in 8:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8 + shade * 6.0)
		var wide := out.cross(Vector3.UP) * 0.62 * size
		var bend := top + (out * 1.35 + Vector3(0, 0.55, 0)) * size
		var tip := top + (out * 2.5 + Vector3(0, -0.75 - (i % 2) * 0.35, 0)) * size
		var green := Color("4fa85a") if i % 2 == 0 else Color("3f9a6b")
		# Seen from above and from below.
		mesh.quad(top - wide * 0.3, top + wide * 0.3, bend + wide, bend - wide, green)
		mesh.quad(top + wide * 0.3, top - wide * 0.3, bend - wide, bend + wide, green.darkened(0.22))
		mesh.triangle(bend - wide, bend + wide, tip, green)
		mesh.triangle(bend + wide, bend - wide, tip, green.darkened(0.22))


## A low bed of flowers or a trimmed shrub.
static func bush(mesh: MeshBuilder, at: Vector3, size: float, shade: float) -> void:
	var color: Color = [Color("f0508c"), Color("b8d63a"), Color("4fa85a"), Color("ff8ab8")][int(shade * 3.99)]
	mesh.cylinder(at, at + Vector3(0, 0.55 * size, 0), 1.25 * size, 7, color, 0.95 * size, color, true)


## A cable that sags between two points.
static func hang(mesh: MeshBuilder, from: Vector3, to: Vector3, sag: float, width: float) -> void:
	var previous := from
	for i in range(1, 6):
		var t := i / 5.0
		var point := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		mesh.ribbon(previous, point, Vector3(0, width, 0), WIRE)
		previous = point


## A concrete pole. The street runs along the local Z axis.
static func pole(mesh: MeshBuilder, place: Transform3D, transformer: bool) -> void:
	mesh.transform = place
	mesh.cylinder(Vector3.ZERO, Vector3(0, 8.4, 0), 0.16, 6, POLE, 0.11)
	mesh.box(Vector3(0, 7.8, 0), Vector3(1.8, 0.12, 0.12), Color("8a5a33"))
	if transformer:
		mesh.cylinder(Vector3(0.4, 6.2, 0), Vector3(0.4, 7.2, 0), 0.32, 8, Color("8c93a8"))
	else:
		_lamp_arm(mesh, Vector3(0, 6.7, 0), 1.0)
	mesh.transform = Transform3D.IDENTITY


## An arm with a lamp, toward local X.
static func _lamp_arm(mesh: MeshBuilder, from: Vector3, side: float) -> void:
	var tip := from + Vector3(side * 1.7, 0.55, 0)
	mesh.cylinder(from, tip, 0.05, 4, POLE)
	mesh.box(tip + Vector3(side * 0.25, 0, 0), Vector3(0.7, 0.14, 0.26), Color("ffc53d"), true)


## The tall lamp of a camellón, with an arm over each roadway.
static func street_lamp(mesh: MeshBuilder) -> void:
	mesh.cylinder(Vector3.ZERO, Vector3(0, 0.5, 0), 0.2, 6, Color("e9e2ee"), 0.14)
	mesh.cylinder(Vector3(0, 0.5, 0), Vector3(0, 8.6, 0), 0.1, 6, Color("8c93a8"), 0.07, Color("8c93a8"), true)
	for side: float in [-1.0, 1.0]:
		_lamp_arm(mesh, Vector3(0, 8.4, 0), side)


## A fence of steel bars on a low wall, from a to b. The bars go to "fine".
static func bar_fence(mesh: MeshBuilder, fine: MeshBuilder, a: Vector3, b: Vector3, color: Color) -> void:
	var length := a.distance_to(b)
	if length < 0.3:
		return
	var along := (b - a) / length
	var turn := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), a)
	mesh.transform = turn
	mesh.box(Vector3(length * 0.5, 0.3, 0), Vector3(length, 0.6, 0.24), Color("e3cdbd"))
	mesh.ribbon(Vector3(0, 2.25, 0), Vector3(length, 2.25, 0), Vector3(0, 0.09, 0), color)
	mesh.ribbon(Vector3(0, 0.85, 0), Vector3(length, 0.85, 0), Vector3(0, 0.09, 0), color)
	var panels := maxi(1, roundi(length / 3.0))
	for i in panels + 1:
		mesh.box(Vector3(length * i / panels, 1.25, 0), Vector3(0.16, 2.5, 0.16), color)
	fine.transform = turn
	var bars := int(length / 0.42)
	for i in bars:
		var x := (i + 0.5) * length / bars
		fine.ribbon(Vector3(x, 0.6, 0), Vector3(x, 2.42, 0), Vector3(-0.055, 0, 0), color)
	mesh.transform = Transform3D.IDENTITY
	fine.transform = Transform3D.IDENTITY

## A traffic light with an arm that reaches over the street, toward local -X.
static func traffic_light(mesh: MeshBuilder, place: Transform3D) -> void:
	mesh.transform = place
	var yellow := Color("f2b632")
	mesh.cylinder(Vector3.ZERO, Vector3(0, 5.4, 0), 0.11, 6, yellow, 0.08)
	mesh.cylinder(Vector3(0, 5.3, 0), Vector3(-5.6, 5.9, 0), 0.07, 5, yellow)
	for at in LIGHT_BOXES:
		mesh.box(at, Vector3(0.36, 1.05, 0.3), DARK, true)
		for side: float in [-1.0, 1.0]:
			for i in 3:
				# Unlit glass. Traffic draws the light that is on.
				var color: Color = [Color("7a2f3a"), Color("7a6230"), Color("2c6147")][i]
				var lamp := at + Vector3(0, 0.33 - i * 0.33, side * 0.15)
				mesh.cylinder(lamp, lamp + Vector3(0, 0, side * 0.04), 0.12, 8, color)
	mesh.transform = Transform3D.IDENTITY


## A post for two street name plates. The names themselves are drawn as labels.
static func sign_post(mesh: MeshBuilder, at: Vector3, headings: Array) -> void:
	mesh.transform = Transform3D(Basis.IDENTITY, at)
	mesh.cylinder(Vector3.ZERO, Vector3(0, 3.05, 0), 0.05, 5, Color("e9e2ee"))
	for i in headings.size():
		# A plate runs along its street.
		mesh.transform = Transform3D(Basis(Vector3.UP, headings[i] + PI / 2), at + Vector3(0, 2.75 - i * 0.42, 0))
		mesh.box(Vector3.ZERO, Vector3(1.9, 0.36, 0.05), Color("1f7a5c"), true)
	mesh.transform = Transform3D.IDENTITY


## Striped barriers across a street, where the playable area ends.
static func barrier(mesh: MeshBuilder, place: Transform3D, width: float) -> void:
	mesh.transform = place
	var count := maxi(2, int(width / 2.4))
	for i in count:
		var x := (i + 0.5) * width / count - width * 0.5
		for part in 5:
			var color := Color("ff6a2b") if part % 2 == 0 else PAINT
			mesh.box(Vector3(x - 0.8 + part * 0.4, 0.85, 0), Vector3(0.4, 0.34, 0.08), color)
		mesh.hull_box(Vector3(x, 0.85, 0), Vector3(2.0, 0.34, 0.08))
		for side: float in [-0.75, 0.75]:
			mesh.box(Vector3(x + side, 0.5, 0), Vector3(0.09, 1.0, 0.5), Color("fff3d6"))
	mesh.transform = Transform3D.IDENTITY


## One string of papel picado across a street that runs along the local Z axis.
static func paper_flags(mesh: MeshBuilder, place: Transform3D, width: float) -> void:
	mesh.transform = place
	var half := width * 0.5 + 1.2
	var from := Vector3(-half, 5.6, 0)
	var to := Vector3(half, 5.6, 0)
	hang(mesh, from, to, 0.5, 0.03)
	var count := int(half * 2.0)
	for i in count:
		var t := (i + 0.5) / count
		var top := from.lerp(to, t) + Vector3.DOWN * 2.0 * t * (1.0 - t)
		mesh.ribbon(top + Vector3(-0.42, -0.34, 0), top + Vector3(0.42, -0.34, 0), Vector3(0, 0.62, 0), FLAGS[i % 5])
	mesh.transform = Transform3D.IDENTITY


static func sky() -> MeshInstance3D:
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 250.0
	sphere.height = 500.0
	sphere.radial_segments = 24
	sphere.rings = 12
	dome.mesh = sphere
	dome.material_override = Toon.sky()
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.name = "Sky"
	return dome
