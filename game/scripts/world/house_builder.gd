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
## "far" gets a simple version for the distance and "fine" the small things that only
## matter close by. Without "floors" it is random. "shop" is a business on an avenue, and
## "far_windows" are the windows of the far house, which can end before the house does.
## "brand" leaves its sign out, because the map says which one goes there.
static func add(mesh: MeshBuilder, place: Transform3D, width: float, depth: float,
		rng: RandomNumberGenerator, floors := 0, far: MeshBuilder = null, fine: MeshBuilder = null, shop := false, brand := false, far_windows: MeshBuilder = null) -> float:
	mesh.transform = place
	if fine == null:
		fine = mesh
	fine.transform = place
	if floors == 0:
		floors = 2 + (1 if rng.randf() < 0.45 else 0) + (1 if rng.randf() < 0.12 else 0)
	var height := floors * FLOOR_HEIGHT + rng.randf_range(0.0, 0.5)
	var paint: Color = PAINTS[rng.randi() % PAINTS.size()]
	var trim := paint.darkened(0.35) if rng.randf() < 0.6 else Color("fff7ea")
	var unfinished := rng.randf() < (0.2 if shop else 0.4)
	var painted := height - FLOOR_HEIGHT if unfinished else height
	var back := -depth * 0.5

	mesh.box(Vector3(0, painted * 0.5, back), Vector3(width, painted, depth), paint, false, CONCRETE)
	if unfinished:
		mesh.box(Vector3(0, painted + FLOOR_HEIGHT * 0.5, back), Vector3(width, FLOOR_HEIGHT, depth),
				BLOCK_GRAY, false, CONCRETE)
	mesh.hull_box(Vector3(0, height * 0.5, back), Vector3(width, height, depth))
	_panel(mesh, 0, 0.0, width, 0.9, 0.02, trim)
	# A dark joint at both ends, because the outline hides inside the house next door.
	for side: float in [-1.0, 1.0]:
		_panel(fine, side * (width * 0.5 - 0.02), 0.0, 0.05, height, 0.03, DARK)

	if shop:
		_storefront(mesh, fine, width, height, rng, far, brand)
	elif rng.randf() < 0.16:
		_shop(mesh, fine, width, rng)
	else:
		_ground_floor(mesh, fine, width, rng)
	for level in range(1, floors):
		if shop and level == 1:
			continue
		_upper_floor(mesh, fine, level, width, trim, unfinished and level == floors - 1, rng)
	_roof(mesh, fine, width, depth, height, unfinished, rng)
	fine.transform = Transform3D.IDENTITY
	if far != null:
		# A little smaller, so it hides inside the detailed house when that appears.
		var gap := 0.14
		far.box(Vector3(0, (height - gap) * 0.5, back), Vector3(width - gap * 2.0, height - gap, depth - gap * 2.0),
				paint, false, CONCRETE)
		if unfinished:
			_panel(far, 0, painted, width - gap * 2.0, FLOOR_HEIGHT - gap, 0.03 - gap, BLOCK_GRAY)
		for level in range(1, floors):
			for x: float in [-width * 0.25, width * 0.25]:
				_panel(far if far_windows == null else far_windows, x, level * FLOOR_HEIGHT + 0.9, 1.6, 1.25, 0.08 - gap, GLASS)
	return height


## A flat rectangle on the front wall.
static func _panel(mesh: MeshBuilder, x: float, y: float, w: float, h: float, out: float,
		color: Color, uv := Toon.UV_WHITE) -> void:
	mesh.quad(Vector3(x - w * 0.5, y, out), Vector3(x + w * 0.5, y, out),
			Vector3(x + w * 0.5, y + h, out), Vector3(x - w * 0.5, y + h, out), color, uv)


static func _ground_floor(mesh: MeshBuilder, fine: MeshBuilder, width: float, rng: RandomNumberGenerator) -> void:
	var gate: Color = GATES[rng.randi() % GATES.size()]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * width * 0.2
	_panel(mesh, x, 0.0, 3.1, 2.35, 0.04, gate.darkened(0.4))
	_panel(mesh, x, 0.05, 2.9, 2.2, 0.06, gate)
	for i in 5:
		_panel(fine, x - 1.16 + i * 0.58, 0.15, 0.06, 2.0, 0.08, gate.lightened(0.25))
	for y: float in [0.75, 1.5]:
		_panel(fine, x, y, 2.8, 0.06, 0.085, gate.lightened(0.12))
	# The small door inside the gate, with its handle.
	fine.box(Vector3(x + 0.3, 1.05, 0.1), Vector3(0.07, 0.24, 0.08), Color("ffc53d"))
	var door := -side * width * 0.3
	_panel(mesh, door, 0.0, 0.95, 2.1, 0.04, gate.darkened(0.15))
	_panel(fine, door, 1.25, 0.6, 0.6, 0.06, GLASS)
	_panel(fine, door, 0.25, 0.6, 0.75, 0.06, gate.lightened(0.1))
	# House number, light meter, lamp and a pot with a plant.
	_panel(fine, door + side * 0.78, 1.5, 0.34, 0.22, 0.05, Color("1f5fa8"))
	fine.box(Vector3(door - side * 0.72, 1.35, 0.08), Vector3(0.24, 0.4, 0.16), Color("8c93a8"))
	fine.box(Vector3(door, 2.35, 0.14), Vector3(0.2, 0.26, 0.24), Color("fff7b8"))
	if rng.randf() < 0.5:
		var pot := Vector3(door + side * 0.8, 0, 0.24)
		fine.cylinder(pot, pot + Vector3(0, 0.34, 0), 0.13, 6, Color("c9603f"), 0.18)
		fine.cylinder(pot + Vector3(0, 0.34, 0), pot + Vector3(0, 0.8, 0), 0.24, 6, Color("4fa85a"), 0.05)


## A business on an avenue: shutters, a long awning and signs on every level.
static func _storefront(mesh: MeshBuilder, fine: MeshBuilder, width: float, height: float,
		rng: RandomNumberGenerator, far: MeshBuilder, brand: bool) -> void:
	var w := width - 0.5
	var bays := 2
	var bay := w / bays
	for i in bays:
		var x := (i - (bays - 1) * 0.5) * bay
		if rng.randf() < 0.3:
			# Closed: a steel shutter.
			var steel: Color = GATES[rng.randi() % GATES.size()].lightened(0.15)
			_panel(mesh, x, 0.0, bay - 0.4, 2.45, 0.04, steel)
			for k in 7:
				_panel(fine, x, 0.25 + k * 0.32, bay - 0.5, 0.05, 0.055, steel.darkened(0.25))
			continue
		_panel(mesh, x, 0.0, bay - 0.4, 2.45, 0.04, DARK)
		_panel(mesh, x - bay * 0.16, 0.0, bay * 0.5, 0.95, 0.07, Color("f4e3c0"))
		for k in 3:
			for row in 2:
				_panel(fine, x - bay * 0.16 + (k - 1) * bay * 0.16, 1.05 + row * 0.62, bay * 0.12, 0.42, 0.06, CLOTHES[rng.randi() % CLOTHES.size()])
		_panel(fine, x + bay * 0.28, 1.5, 0.5, 0.7, 0.06, Color("fff7b8"))
	var awning: Color = CLOTHES[rng.randi() % CLOTHES.size()]
	var stripes := 6
	for i in stripes:
		var from := -w * 0.5 + w * i / stripes
		awning(mesh, from, from + w / stripes, awning if i % 2 == 0 else Color("fff7ea"), 1.0)
	if brand:
		return
	var sign := minf(w, 7.6)
	_panel(mesh, 0, 2.95, sign, sign * 0.25, 0.12, Color.WHITE, Toon.sign_uv(rng.randi() % Toon.SIGN_COUNT))
	mesh.box(Vector3(0, 2.9 + sign * 0.125 + 0.05, 0.05), Vector3(sign + 0.2, sign * 0.25 + 0.2, 0.1), DARK)
	# A sign that sticks out over the sidewalk, high enough to walk under.
	var roll := rng.randf()
	var edge := (width * 0.5 - 0.35) * (-1.0 if rng.randf() < 0.5 else 1.0)
	if roll < 0.4:
		var logo := Toon.logo_uv(rng.randi() % Toon.LOGO_COUNT)
		blade(mesh, Vector3(edge, 3.7, 0.85), Vector2(1.1, 1.1), logo)
	elif roll < 0.62:
		blade(mesh, Vector3(edge, 4.9, 0.7), Vector2(0.85, 3.4), Toon.totem_uv(rng.randi() % Toon.TOTEM_COUNT))
	if rng.randf() < 0.14:
		# A billboard on the roof, seen from far away.
		for part: MeshBuilder in ([mesh] if far == null else [mesh, far]):
			var out := -0.5 if part == mesh else -0.62
			var at := Vector3(0, height + 2.9, out)
			_board(part, at, Vector2(7.2, 3.6), rng.randi() % Toon.BOARD_COUNT if part == mesh else -1)
		for x: float in [-3.0, 0.0, 3.0]:
			mesh.box(Vector3(x, height + 0.55, -0.7), Vector3(0.14, 1.2, 0.14), DARK)


static func _board(mesh: MeshBuilder, at: Vector3, size: Vector2, picture: int) -> void:
	mesh.box(at, Vector3(size.x, size.y, 0.24), DARK, picture >= 0)
	if picture >= 0:
		var x := Vector3(size.x * 0.5 - 0.1, 0, 0)
		var y := Vector3(0, size.y * 0.5 - 0.1, 0)
		var front := at + Vector3(0, 0, 0.14)
		mesh.quad(front - x - y, front + x - y, front + x + y, front - x + y, Color.WHITE, Toon.board_uv(picture))
	else:
		# From far away only a colored board is visible.
		mesh.box(at + Vector3(0, 0, 0.1), Vector3(size.x - 0.4, size.y - 0.4, 0.1), Color("ff8ab8"))


## A sign seen from both directions of the street.
static func blade(mesh: MeshBuilder, center: Vector3, size: Vector2, uv: Rect2) -> void:
	mesh.box(center, Vector3(0.14, size.y + 0.1, size.x + 0.1), DARK, true)
	mesh.box(Vector3(center.x, center.y, (center.z - size.x * 0.5) * 0.5), Vector3(0.08, 0.08, center.z - size.x * 0.5), DARK)
	for side: float in [-1.0, 1.0]:
		var x := Vector3(0, 0, -side * size.x * 0.5)
		var y := Vector3(0, size.y * 0.5, 0)
		var at := center + Vector3(side * 0.08, 0, 0)
		mesh.quad(at - x - y, at + x - y, at + x + y, at - x + y, Color.WHITE, uv)


## One stripe of cloth over the sidewalk.
static func awning(mesh: MeshBuilder, from: float, to: float, color: Color, reach: float) -> void:
	var a := Vector3(from, 2.45, reach)
	var b := Vector3(to, 2.45, reach)
	var c := Vector3(to, 2.85, 0.05)
	var d := Vector3(from, 2.85, 0.05)
	mesh.quad(a, b, c, d, color)
	mesh.quad(b, a, d, c, color.darkened(0.35))


static func _shop(mesh: MeshBuilder, fine: MeshBuilder, width: float, rng: RandomNumberGenerator) -> void:
	var w := minf(width - 1.4, 6.0)
	_panel(mesh, 0, 0.0, w, 2.15, 0.04, DARK)
	# Counter with goods.
	mesh.box(Vector3(-w * 0.18, 0.5, 0.15), Vector3(w * 0.5, 1.0, 0.3), Color("f4e3c0"))
	for i in 4:
		var color: Color = CLOTHES[rng.randi() % CLOTHES.size()]
		_panel(fine, -w * 0.36 + i * w * 0.12, 1.25, w * 0.09, 0.5, 0.06, color)
	# Striped awning.
	var stripes := 8
	var awning: Color = CLOTHES[rng.randi() % CLOTHES.size()]
	for i in stripes:
		var from := -w * 0.5 + w * i / stripes
		var to := from + w / stripes
		awning(mesh, from, to, awning if i % 2 == 0 else Color("fff7ea"), 1.0)
	_panel(mesh, 0, 2.95, minf(w, 5.4), 1.3, 0.1, Color.WHITE, Toon.sign_uv(rng.randi() % Toon.SIGN_COUNT))


static func _upper_floor(mesh: MeshBuilder, fine: MeshBuilder, level: int, width: float, trim: Color,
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
		_panel(fine, x, y, 0.08, 1.25, 0.06, Color("f3edf6"))
		_panel(fine, x - 0.45, y + 0.1, 0.5, 1.1, 0.055, Color("ffe9c9") if level % 2 == 0 else Color("c9e2f5"))
		# Window bars, like in every house of the barrio.
		if level < 3:
			for i in 4:
				_panel(fine, x - 0.72 + i * 0.48, y - 0.05, 0.06, 1.35, 0.13, trim.darkened(0.45))
			for bar: float in [0.6]:
				_panel(fine, x, y + bar, 1.55, 0.07, 0.135, trim.darkened(0.45))
	if not bare and rng.randf() < 0.25 and level > 1:
		mesh.box(Vector3(0, y - 0.35, 0.45), Vector3(width * 0.85, 0.16, 0.9), trim)
		mesh.box(Vector3(0, y + 0.42, 0.86), Vector3(width * 0.85, 0.09, 0.08), trim.darkened(0.3))
		for i in 11:
			var x := (i / 10.0 - 0.5) * width * 0.83
			fine.ribbon(Vector3(x, y - 0.28, 0.86), Vector3(x, y + 0.42, 0.86), Vector3(-0.06, 0, 0), trim.darkened(0.3))


static func _roof(mesh: MeshBuilder, fine: MeshBuilder, width: float, depth: float, height: float,
		unfinished: bool, rng: RandomNumberGenerator) -> void:
	if unfinished:
		# Columns with rebar: "por si le echamos otro piso".
		for x: float in [-width * 0.5 + 0.25, 0.0, width * 0.5 - 0.25]:
			mesh.box(Vector3(x, height + 0.2, -0.25), Vector3(0.32, 0.4, 0.32), BLOCK_GRAY)
			for offset: float in [-0.1, 0.1]:
				var foot := Vector3(x + offset, height + 0.4, -0.25)
				var tip := foot + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.7, 1.1), rng.randf_range(-0.1, 0.1))
				fine.quad(foot - Vector3(0.03, 0, 0), foot + Vector3(0.03, 0, 0), tip + Vector3(0.03, 0, 0), tip - Vector3(0.03, 0, 0), RUST)
				fine.quad(foot + Vector3(0, 0, 0.03), foot - Vector3(0, 0, 0.03), tip - Vector3(0, 0, 0.03), tip + Vector3(0, 0, 0.03), RUST)
	else:
		mesh.box(Vector3(0, height + 0.25, -0.1), Vector3(width, 0.5, 0.2), CONCRETE)
		mesh.hull_box(Vector3(0, height + 0.25, -0.1), Vector3(width, 0.5, 0.2))
	# Tinaco on its base.
	var at := Vector3(rng.randf_range(-0.3, 0.3) * width, height, -rng.randf_range(2.0, depth * 0.45))
	mesh.box(at + Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 1.3), BLOCK_GRAY)
	var tank: Array[Vector2] = [Vector2(0.58, 0.6), Vector2(0.58, 1.65), Vector2(0.22, 1.95), Vector2(0.0, 1.96)]
	mesh.lathe(at, tank, 7, TINACO if rng.randf() < 0.7 else Color("3f78c9"), false)
	if rng.randf() < 0.45:
		# A dish that points at the sky.
		var dish := Vector3(rng.randf_range(-0.35, 0.35) * width, height + 0.9, -0.7)
		fine.ribbon(dish - Vector3(0, 0.9, 0), dish, Vector3(0.08, 0, 0), DARK)
		fine.cylinder(dish, dish + Vector3(0.12, 0.16, 0.22), 0.1, 6, Color("d9d3e0"), 0.42, Color("b9b0c4"))
	if rng.randf() < 0.35:
		_clothesline(fine, width, height, rng)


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
