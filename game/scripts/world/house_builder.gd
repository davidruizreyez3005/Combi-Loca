class_name HouseBuilder
extends RefCounted
## Procedural houses in the style of the barrio: 2 to 4 floors, bright paint, metal
## gates, painted signs, tinacos, and rebar waiting for the next floor.
## Local space: the front is at z = 0 and faces +Z; the lot goes back toward -Z.

const PAINTS := [
	Color("ff7f6e"), Color("ffb347"), Color("ffe08a"), Color("7fd6a8"), Color("5cc0d6"),
	Color("8fa8ff"), Color("d78be0"), Color("ff8fb8"), Color("f7efe0"), Color("c9e265"),
	Color("e8674f"), Color("49b89e"),
]
const GATES := [Color("5a3550"), Color("2f5d8a"), Color("2d6b57"), Color("8a3434"), Color("454052"), Color("e9e2ee")]
const CLOTHES := [Color("ff5d73"), Color("fff7e6"), Color("4aa3ff"), Color("ffd23f"), Color("8b5cf6")]
const BLOCK_GRAY := Color("b9b0b4")
const CONCRETE := Color("cfc5c2")
const GLASS := Color("4a5a86")
const DARK := Color("2b1e36")
const RUST := Color("a4532f")
const TINACO := Color("33303d")
const FLOOR_HEIGHT := 2.75


## Add one house to the mesh and return its height, which the shadows need.
## "far" gets a simple version for the distance. Without "floors" it is random.
static func add(mesh: MeshBuilder, place: Transform3D, width: float, depth: float,
		rng: RandomNumberGenerator, floors := 0, far: MeshBuilder = null) -> float:
	mesh.transform = place
	if floors == 0:
		floors = 2 + (1 if rng.randf() < 0.45 else 0) + (1 if rng.randf() < 0.12 else 0)
	var height := floors * FLOOR_HEIGHT + rng.randf_range(0.0, 0.5)
	var paint: Color = PAINTS[rng.randi() % PAINTS.size()]
	var trim := paint.darkened(0.35) if rng.randf() < 0.6 else Color("fff7ea")
	var unfinished := rng.randf() < 0.4
	var painted := height - FLOOR_HEIGHT if unfinished else height
	var back := -depth * 0.5

	mesh.box(Vector3(0, painted * 0.5, back), Vector3(width, painted, depth), paint, false, CONCRETE)
	if unfinished:
		mesh.box(Vector3(0, painted + FLOOR_HEIGHT * 0.5, back), Vector3(width, FLOOR_HEIGHT, depth),
				BLOCK_GRAY, false, CONCRETE)
	mesh.hull_box(Vector3(0, height * 0.5, back), Vector3(width, height, depth))
	_panel(mesh, 0, 0.0, width, 0.9, 0.02, trim)

	if rng.randf() < 0.3:
		_shop(mesh, width, rng)
	else:
		_ground_floor(mesh, width, rng)
	for level in range(1, floors):
		_upper_floor(mesh, level, width, trim, unfinished and level == floors - 1, rng)
	_roof(mesh, width, depth, height, unfinished, rng)
	if far != null:
		# A little smaller, so it hides inside the detailed house when that appears.
		var gap := 0.14
		far.box(Vector3(0, (height - gap) * 0.5, back), Vector3(width - gap * 2.0, height - gap, depth - gap * 2.0),
				paint, false, CONCRETE)
		if unfinished:
			_panel(far, 0, painted, width - gap * 2.0, FLOOR_HEIGHT - gap, 0.03 - gap, BLOCK_GRAY)
		for level in range(1, floors):
			for x: float in [-width * 0.25, width * 0.25]:
				_panel(far, x, level * FLOOR_HEIGHT + 0.9, 1.6, 1.25, 0.08 - gap, GLASS)
	return height


## A flat rectangle on the front wall.
static func _panel(mesh: MeshBuilder, x: float, y: float, w: float, h: float, out: float,
		color: Color, uv := Toon.UV_WHITE) -> void:
	mesh.quad(Vector3(x - w * 0.5, y, out), Vector3(x + w * 0.5, y, out),
			Vector3(x + w * 0.5, y + h, out), Vector3(x - w * 0.5, y + h, out), color, uv)


static func _ground_floor(mesh: MeshBuilder, width: float, rng: RandomNumberGenerator) -> void:
	var gate: Color = GATES[rng.randi() % GATES.size()]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * width * 0.2
	_panel(mesh, x, 0.0, 3.1, 2.35, 0.04, gate.darkened(0.4))
	_panel(mesh, x, 0.05, 2.9, 2.2, 0.06, gate)
	for i in 3:
		_panel(mesh, x - 0.75 + i * 0.75, 0.15, 0.07, 2.0, 0.08, gate.lightened(0.25))
	_panel(mesh, -side * width * 0.3, 0.0, 0.95, 2.1, 0.04, gate.darkened(0.15))


static func _shop(mesh: MeshBuilder, width: float, rng: RandomNumberGenerator) -> void:
	var w := minf(width - 1.4, 6.0)
	_panel(mesh, 0, 0.0, w, 2.15, 0.04, DARK)
	# Counter with goods.
	mesh.box(Vector3(-w * 0.18, 0.5, 0.25), Vector3(w * 0.5, 1.0, 0.5), Color("f4e3c0"))
	for i in 4:
		var color: Color = CLOTHES[rng.randi() % CLOTHES.size()]
		_panel(mesh, -w * 0.36 + i * w * 0.12, 1.25, w * 0.09, 0.5, 0.06, color)
	# Striped awning.
	var stripes := 8
	var awning: Color = CLOTHES[rng.randi() % CLOTHES.size()]
	for i in stripes:
		var from := -w * 0.5 + w * i / stripes
		var to := from + w / stripes
		var color := awning if i % 2 == 0 else Color("fff7ea")
		var low := Vector3(0, 2.2, 1.2)
		var high := Vector3(0, 2.62, 0.05)
		var a := low + Vector3(from, 0, 0)
		var b := low + Vector3(to, 0, 0)
		var c := high + Vector3(to, 0, 0)
		var d := high + Vector3(from, 0, 0)
		mesh.quad(a, b, c, d, color)
		mesh.quad(b, a, d, c, color.darkened(0.35))
	_panel(mesh, 0, 2.72, minf(w, 5.6), 1.35, 0.1, Color.WHITE, Toon.sign_uv(rng.randi() % Toon.SIGN_COUNT))


static func _upper_floor(mesh: MeshBuilder, level: int, width: float, trim: Color,
		bare: bool, rng: RandomNumberGenerator) -> void:
	var y := level * FLOOR_HEIGHT + 0.85
	# Leave room for a shop sign on the first upper floor.
	if level == 1:
		y += 0.5
	for x: float in [-width * 0.25, width * 0.25]:
		if bare:
			_panel(mesh, x, y, 1.5, 1.2, 0.03, DARK)
			continue
		_panel(mesh, x, y - 0.1, 1.75, 1.45, 0.03, trim)
		_panel(mesh, x, y, 1.5, 1.25, 0.05, GLASS)
		_panel(mesh, x, y, 0.08, 1.25, 0.07, Color("f3edf6"))
	if not bare and rng.randf() < 0.25 and level > 1:
		mesh.box(Vector3(0, y - 0.35, 0.45), Vector3(width * 0.85, 0.16, 0.9), trim)
		mesh.box(Vector3(0, y + 0.1, 0.86), Vector3(width * 0.85, 0.75, 0.06), trim.darkened(0.2))


static func _roof(mesh: MeshBuilder, width: float, depth: float, height: float,
		unfinished: bool, rng: RandomNumberGenerator) -> void:
	if unfinished:
		# Columns with rebar: "por si le echamos otro piso".
		for x: float in [-width * 0.5 + 0.25, 0.0, width * 0.5 - 0.25]:
			mesh.box(Vector3(x, height + 0.2, -0.25), Vector3(0.32, 0.4, 0.32), BLOCK_GRAY)
			for offset: float in [-0.1, 0.1]:
				var foot := Vector3(x + offset, height + 0.4, -0.25)
				var tip := foot + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.7, 1.1), rng.randf_range(-0.1, 0.1))
				mesh.quad(foot - Vector3(0.03, 0, 0), foot + Vector3(0.03, 0, 0), tip + Vector3(0.03, 0, 0), tip - Vector3(0.03, 0, 0), RUST)
				mesh.quad(foot + Vector3(0, 0, 0.03), foot - Vector3(0, 0, 0.03), tip - Vector3(0, 0, 0.03), tip + Vector3(0, 0, 0.03), RUST)
	else:
		mesh.box(Vector3(0, height + 0.25, -0.1), Vector3(width, 0.5, 0.2), CONCRETE)
	# Tinaco on its base.
	var at := Vector3(rng.randf_range(-0.3, 0.3) * width, height, -rng.randf_range(2.0, depth * 0.45))
	mesh.box(at + Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 1.3), BLOCK_GRAY)
	var tank: Array[Vector2] = [Vector2(0.58, 0.6), Vector2(0.58, 1.65), Vector2(0.22, 1.95), Vector2(0.0, 1.96)]
	mesh.lathe(at, tank, 7, TINACO, false)
	if rng.randf() < 0.35:
		_clothesline(mesh, width, height, rng)


static func _clothesline(mesh: MeshBuilder, width: float, height: float, rng: RandomNumberGenerator) -> void:
	var z := -1.2
	var half := width * 0.38
	for x: float in [-half, half]:
		mesh.box(Vector3(x, height + 0.95, z), Vector3(0.07, 1.9, 0.07), RUST)
	mesh.ribbon(Vector3(-half, height + 1.8, z), Vector3(half, height + 1.8, z), Vector3(0, 0.03, 0), DARK)
	for i in 5:
		var x := -half + (i + 0.6) * half * 2.0 / 5.4
		var drop := rng.randf_range(0.6, 1.0)
		mesh.ribbon(Vector3(x - 0.27, height + 1.8 - drop * 0.5, z), Vector3(x + 0.27, height + 1.8 - drop * 0.5, z),
				Vector3(0, drop, 0), CLOTHES[rng.randi() % CLOTHES.size()])
