class_name WallKit
extends RefCounted
## Facades for the buildings, house sides and plot walls of the map. Each wall is drawn in its own
## space: x runs left to right as seen from outside, y is up and +Z points away from the wall.

## How a wall looks. The same numbers are in tools/osm/bake.py.
enum Look { BLIND, OPEN_ROOF, HOME, SCHOOL, MARKET, WAREHOUSE, CHURCH, NICHES }

const COLORS := [Color("ff8fb8"), Color("ffb347"), Color("7fd6a8"), Color("5cc0d6"),
	Color("ffe08a"), Color("d78be0"), Color("ff7f6e"), Color("8fa8ff")]
## Schools and offices are painted in calmer pairs: wall and lower band.
const CALM := [[Color("fff3d6"), Color("c8553d")], [Color("f3ead8"), Color("2f7fa8")], [Color("fbe9c6"), Color("3f8f5f")], [Color("f1e4ee"), Color("8a3f78")]]
const CREAM := Color("fff7ea")
const GLASS := HouseBuilder.GLASS
const DARK := HouseBuilder.DARK
const WARM := Color("ffe9a8")
const PLOT := Color("c9b3b8")
const FLOOR := 3.0


## One wall of a mapped building, from [x, z, x, z, height, color, look, half width of its sign].
## "ground" is always visible, "middle" up to 190 m and "near" only close by.
static func building(ground: MeshBuilder, middle: MeshBuilder, near: MeshBuilder, row: PackedFloat32Array) -> void:
	var length := Vector2(row[2] - row[0], row[3] - row[1]).length()
	if length < 0.05:
		return
	var place := _place(row)
	var height := row[4]
	var roll := int(row[5])
	var look := int(row[6]) as Look
	var paint: Color = COLORS[roll % COLORS.size()]
	var band := paint.darkened(0.35)
	if look == Look.SCHOOL:
		paint = CALM[roll % CALM.size()][0]
		band = CALM[roll % CALM.size()][1]
	elif look == Look.WAREHOUSE:
		paint = paint.lerp(Color("cfc9d6"), 0.55)
		band = paint.darkened(0.3)
	elif look == Look.CHURCH:
		paint = paint.lerp(CREAM, 0.6)
		band = Color("a8705a")
	elif look == Look.NICHES:
		paint = Color("e6dcd2")
		band = Color("b9a9a6")
	for mesh: MeshBuilder in [ground, middle, near]:
		mesh.transform = place
	var center := length * 0.5
	ground.quad(Vector3.ZERO, Vector3(length, 0, 0), Vector3(length, height, 0), Vector3(0, height, 0), paint)
	if look != Look.BLIND:
		var low := 1.3 if look == Look.SCHOOL else 0.95
		_panel(ground, center, 0.1, length, low, 0.03, band)
		_panel(ground, center, height - 0.45, length, 0.45, 0.05, band if look == Look.SCHOOL else CREAM)
		if length > 3.0:
			near.hull_box(Vector3(center, height * 0.5, -0.2), Vector3(length, height, 0.4))
			match look:
				Look.SCHOOL: _school(middle, near, length, height, band, roll)
				Look.MARKET: _market(middle, near, length, height, roll, row[7])
				Look.WAREHOUSE: _warehouse(middle, near, length, height, band, roll, row[7])
				Look.CHURCH: _church(middle, near, length, height, band)
				Look.NICHES: _niches(middle, near, length, height, band, roll)
				_: _home(middle, near, length, height, roll, row[7])
	for mesh: MeshBuilder in [ground, middle, near]:
		mesh.transform = Transform3D.IDENTITY


static func _place(row: PackedFloat32Array) -> Transform3D:
	var along := Vector3(row[2] - row[0], 0, row[3] - row[1]).normalized()
	return Transform3D(Basis(along, Vector3.UP, Vector3(-along.z, 0, along.x)), Vector3(row[0], 0, row[1]))


## The walls of a cemetery: rows of niches with their stone, and flowers in some of them.
static func _niches(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, band: Color, roll: int) -> void:
	var y := 1.15
	while y < height - 0.6:
		_panel(middle, length * 0.5, y, length - 0.4, 0.09, 0.04, band)
		y += 0.8
	var many := int((length - 0.4) / 1.6)
	for i in range(1, many):
		_panel(near, 0.2 + i * (length - 0.4) / many, 1.15, 0.09, height - 1.75, 0.05, band)
		if (i * 7 + roll) % 4 == 0:
			_panel(near, 0.2 + (i + 0.5) * (length - 0.4) / many, 1.3, 0.3, 0.22, 0.08, [Color("ff9f43"), CREAM, Color("e65a8a")][i % 3])


static func _panel(mesh: MeshBuilder, x: float, y: float, w: float, h: float, out: float, color: Color, uv := Toon.UV_WHITE) -> void:
	mesh.quad(Vector3(x - w * 0.5, y, out), Vector3(x + w * 0.5, y, out), Vector3(x + w * 0.5, y + h, out), Vector3(x - w * 0.5, y + h, out), color, uv)


## A window with a frame, and with two panes and a sill for a close look.
static func _window(middle: MeshBuilder, near: MeshBuilder, x: float, y: float, w: float, h: float, frame: Color) -> void:
	_panel(middle, x, y - 0.1, w + 0.2, h + 0.2, 0.04, frame)
	_panel(middle, x, y, w, h, 0.06, GLASS)
	_panel(near, x, y, 0.07, h, 0.075, frame)
	near.box(Vector3(x, y - 0.12, 0.09), Vector3(w + 0.36, 0.1, 0.18), frame.darkened(0.12))


## A gate of steel sheet, with its two leaves.
static func _gate(middle: MeshBuilder, near: MeshBuilder, x: float, w: float, h: float, color: Color) -> void:
	_panel(middle, x, 0.1, w + 0.24, h + 0.12, 0.05, color.darkened(0.45))
	_panel(middle, x, 0.1, w, h, 0.07, color)
	_panel(near, x, 0.1, 0.07, h, 0.085, color.darkened(0.45))
	for y: float in [0.35, 0.68]:
		_panel(near, x, h * y, w, 0.08, 0.085, color.lightened(0.2))


## A roller shutter.
static func _shutter(middle: MeshBuilder, near: MeshBuilder, x: float, w: float, h: float, color: Color) -> void:
	_panel(middle, x, 0.1, w + 0.2, h + 0.1, 0.045, color.darkened(0.5))
	_panel(middle, x, 0.1, w, h, 0.06, color)
	var lines := int(h / 0.45)
	for i in range(1, lines):
		_panel(near, x, 0.1 + h * i / lines, w, 0.06, 0.07, color.darkened(0.22))


## True when a window here would hide behind the big sign in the middle of the wall.
static func _under_sign(x: float, half_width: float, top: float, length: float, height: float, sign: float) -> bool:
	return sign > 0.0 and absf(x - length * 0.5) < sign + half_width + 0.2 and top > height - 0.65 - sign * 0.5


## Apartments and offices: windows on every floor and a door.
static func _home(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, roll: int, sign: float) -> void:
	var floors := clampi(roundi(height / FLOOR), 1, 14)
	var rise := height / floors
	var bays := maxi(1, int(length / 3.4))
	var frame := CREAM if roll % 2 == 0 else Color("4a3a5c")
	for i in bays:
		var x := (i + 0.5) * length / bays
		for level in floors:
			var y := level * rise + 1.05
			if level == 0 and (i == bays / 2 if bays < 5 else i % 5 == 2):
				_gate(middle, near, x, 1.3 if roll % 3 else 2.4, 2.15, HouseBuilder.GATES[(roll + i) % 6])
			elif not _under_sign(x, 0.8, y + 1.3, length, height, sign):
				_window(middle, near, x, y, 1.45, minf(1.25, rise - 1.5), frame)
	for level in range(1, floors):
		_panel(near, length * 0.5, level * rise - 0.06, length, 0.12, 0.035, frame.lerp(Color.WHITE, 0.2))


## Schools, clinics and public offices: long rows of glass between columns.
static func _school(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, band: Color, roll: int) -> void:
	var floors := clampi(roundi(height / FLOOR), 1, 10)
	var rise := height / floors
	var bays := maxi(1, int(length / 3.6))
	var bay := length / bays
	for level in floors:
		for i in bays:
			var x := (i + 0.5) * bay
			if level == 0 and i % 4 == roll % 4 and bay > 2.0:
				_gate(middle, near, x, 1.2, 2.2, band)
				continue
			var w := bay - 0.6
			_panel(middle, x, level * rise + 1.45, w, rise - 2.1, 0.05, GLASS)
			_panel(near, x, level * rise + 1.45, 0.08, rise - 2.1, 0.07, CREAM)
			_panel(near, x, level * rise + 1.38, w, 0.09, 0.075, CREAM)
			# Some have the blinds down.
			if (i * 7 + level * 3 + roll) % 5 == 0:
				_panel(near, x + w * 0.25, level * rise + 1.45, w * 0.46, rise - 2.1, 0.06, WARM)
		if level > 0:
			_panel(middle, length * 0.5, level * rise - 0.1, length, 0.24, 0.045, band)
	for i in bays + 1:
		near.box(Vector3(clampf(i * bay, 0.14, length - 0.14), height * 0.5, 0.06), Vector3(0.28, height - 0.1, 0.18), CREAM)


## Shops and markets: shutters and open stalls under a long awning, small windows above.
static func _market(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, roll: int, sign: float) -> void:
	var bays := maxi(1, int(length / 3.8))
	var bay := length / bays
	var top := minf(2.5, height - 1.4)
	for i in bays:
		var x := (i + 0.5) * bay
		var tint: Color = HouseBuilder.CLOTHES[(i + roll) % 5]
		if (i * 5 + roll) % 3 == 0 or bay < 2.0:
			_shutter(middle, near, x, bay - 0.7, top, HouseBuilder.GATES[(i + roll) % 6].lightened(0.15))
		else:
			_panel(middle, x, 0.1, bay - 0.5, top, 0.05, DARK)
			_panel(middle, x, 0.1, bay - 0.9, 0.95, 0.07, Color("f4e3c0"))
			for k in 4:
				_panel(near, x + (k - 1.5) * (bay - 1.1) * 0.25, 1.15, (bay - 1.1) * 0.19, 0.5, 0.075, HouseBuilder.CLOTHES[(k + i) % 5])
		if height > 3.6:
			HouseBuilder.awning(near, x - bay * 0.46, x, tint, 0.9)
			HouseBuilder.awning(near, x, x + bay * 0.46, CREAM, 0.9)
		var y := 3.5
		while y + 1.0 < height - 0.5:
			if not _under_sign(x, 0.9, y + 0.8, length, height, sign):
				_window(middle, near, x, y, minf(1.7, bay - 0.9), 0.8, CREAM)
			y += FLOOR


## Factories, bodegas and halls: concrete columns, high glass and wide shutters.
static func _warehouse(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, band: Color, roll: int, sign: float) -> void:
	var bays := maxi(1, int(length / 5.4))
	var bay := length / bays
	var tall := minf(3.6, height - 1.6)
	for i in bays:
		var x := (i + 0.5) * bay
		if i % 4 == roll % 4 and bay > 3.4:
			_shutter(middle, near, x, minf(3.8, bay - 1.0), tall, HouseBuilder.GATES[(i + roll) % 6].lightened(0.1))
		elif i % 4 == (roll + 2) % 4 and bay > 2.4:
			_gate(middle, near, x + bay * 0.2, 1.0, 2.1, HouseBuilder.GATES[(i + roll) % 6])
		var y := height - 1.75
		if y > tall + 0.2 and not _under_sign(x, bay * 0.4, y + 0.8, length, height, sign):
			_panel(middle, x, y, bay - 1.2, 0.85, 0.05, GLASS)
			for k in 3:
				_panel(near, x + (k - 1) * (bay - 1.2) * 0.25, y, 0.07, 0.85, 0.065, CREAM)
	for i in bays + 1:
		_panel(middle, clampf(i * bay, 0.2, length - 0.2), 0.1, 0.4, height - 0.55, 0.045, band)
	# Seams of the steel sheet.
	for i in bays * 4:
		if i % 4 != 0:
			_panel(near, i * bay / 4.0, 1.05, 0.05, height - 1.5, 0.02, band.lerp(Color.WHITE, 0.25))


## Churches: tall windows of colored glass, with a point on top.
static func _church(middle: MeshBuilder, near: MeshBuilder, length: float, height: float, band: Color) -> void:
	var bays := maxi(1, int(length / 4.2))
	var tall := maxf(1.2, height - 3.4)
	for i in bays:
		var x := (i + 0.5) * length / bays
		if bays % 2 == 1 and i == bays / 2 and length < 16.0:
			_gate(middle, near, x, 1.9, 2.7, Color("7a4632"))
			continue
		for part: Array in [[middle, 0.62, 0.04, band], [middle, 0.45, 0.06, Color("5a78c8")], [near, 0.2, 0.075, Color("ffc53d")]]:
			var mesh: MeshBuilder = part[0]
			_panel(mesh, x, 1.7, part[1] * 2.0, tall - 0.6, part[2], part[3])
			mesh.triangle(Vector3(x - part[1], 1.1 + tall, part[2]), Vector3(x + part[1], 1.1 + tall, part[2]), Vector3(x, 1.1 + tall + part[1] * 1.2, part[2]), part[3])


## The side of a house that looks at a street or an open plot:
## [x, z, x, z, floors, variant, 1 when it is on a street].
static func side(mesh: MeshBuilder, fine: MeshBuilder, row: PackedFloat32Array) -> void:
	var length := Vector2(row[2] - row[0], row[3] - row[1]).length()
	var floors := int(row[4])
	var roll := int(row[5])
	var height := floors * HouseBuilder.FLOOR_HEIGHT
	mesh.transform = _place(row).translated(Vector3.UP * StreetKit.CURB)
	fine.transform = mesh.transform
	var center := length * 0.5
	var band: Color = HouseBuilder.GATES[roll % 5]
	_panel(mesh, center, 0.0, length, 0.95, 0.025, band)
	for level in range(1, floors):
		_panel(mesh, center, level * HouseBuilder.FLOOR_HEIGHT - 0.1, length, 0.2, 0.025, HouseBuilder.CONCRETE)
	# Floors where a picture takes the place of the windows.
	var taken := []
	if row[6] > 0.5 and length > 7.0:
		var pick := roll % 8
		if pick < 2 and height > 7.0:
			# A mural over two floors.
			var size := minf(length - 1.0, minf(6.2, height - 2.1))
			_panel(mesh, center, 1.7, size + 0.24, size + 0.24, 0.035, CREAM)
			_panel(mesh, center, 1.82, size, size, 0.05, Color.WHITE, Toon.mural_uv((roll / 8) % 2))
			taken = [0, 1, 2]
		elif pick < 5:
			# An ad painted on the wall, high enough to be seen over a plot wall.
			var width := minf(length - 0.8, 7.2)
			_panel(mesh, center, 2.95, width, width * 0.25, 0.04, Color.WHITE, Toon.wall_uv((roll / 8) % Toon.WALL_COUNT))
			taken = [1]
	var spots := [0.24, 0.72] if length > 9.0 else [0.5]
	for level in floors:
		if taken.has(level):
			continue
		for k in spots.size():
			if (roll >> (level * 2 + k)) % 3 == 0:
				continue
			var x: float = length * spots[k]
			var y := level * HouseBuilder.FLOOR_HEIGHT + 1.15
			_panel(mesh, x, y - 0.09, 1.38, 1.13, 0.03, CREAM)
			_panel(mesh, x, y, 1.2, 0.95, 0.05, GLASS)
			_panel(fine, x, y, 0.07, 0.95, 0.06, CREAM)
			fine.box(Vector3(x, y - 0.1, 0.08), Vector3(1.5, 0.09, 0.16), HouseBuilder.CONCRETE)
	# The rain pipe.
	mesh.box(Vector3(length * 0.93, height * 0.5, 0.07), Vector3(0.12, height, 0.12), band.lightened(0.25))
	mesh.transform = Transform3D.IDENTITY
	fine.transform = Transform3D.IDENTITY


## Base, columns, cap and outline of a plain wall around a plot.
static func plot(mesh: MeshBuilder, row: PackedFloat32Array, height: float) -> void:
	var length := Vector2(row[2] - row[0], row[3] - row[1]).length()
	mesh.transform = _place(row)
	var center := length * 0.5
	mesh.box(Vector3(center, height + 0.03, -0.05), Vector3(length, 0.16, 0.3), PLOT.lightened(0.45))
	_panel(mesh, center, 0.1, length, 0.36, 0.05, PLOT.darkened(0.3))
	# The back, for those who look over an open plot. Without it the outline would be a black wall.
	mesh.quad(Vector3(length, 0, -0.06), Vector3(0, 0, -0.06), Vector3(0, height, -0.06), Vector3(length, height, -0.06), PLOT)
	mesh.box(Vector3(0.0, height * 0.5 + 0.08, 0.0), Vector3(0.36, height + 0.2, 0.3), PLOT.lightened(0.2), true)
	mesh.hull_box(Vector3(center, height * 0.5, -0.05), Vector3(length, height + 0.22, 0.3))
	mesh.transform = Transform3D.IDENTITY
