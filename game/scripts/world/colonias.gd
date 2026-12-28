class_name Colonias
extends RefCounted
## The colonias of Neza as a grid of 25 m squares, from colonias.json (written by
## tools/osm/colonias.py from the addresses in INEGI's business directory).

const PATH := "res://data/world/neza/colonias.json"
const NONE := 255

class Colonia:
	var id := ""
	## Names are not translated.
	var name := ""
	## Where to write the name.
	var middle := Vector2.ZERO

var all: Array[Colonia] = []
var wide := 0
var high := 0
var cell := 25.0
var corner := Vector2.ZERO

var _grid := PackedByteArray()


static func load_file() -> Colonias:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var out := Colonias.new()
	out.wide = int(data.wide)
	out.high = int(data.high)
	out.cell = data.cell
	out.corner = Vector2(data.x, data.z)
	for info: Dictionary in data.colonias:
		var colonia := Colonia.new()
		colonia.id = info.id
		colonia.name = info.name
		colonia.middle = Vector2(info.x, info.z)
		out.all.append(colonia)
	out._grid.resize(out.wide * out.high)
	out._grid.fill(NONE)
	for row: int in data.rows.size():
		var at := row * out.wide
		var runs: Array = data.rows[row]
		for i in range(0, runs.size(), 2):
			if runs[i + 1] >= 0:
				for k in int(runs[i]):
					out._grid[at + k] = int(runs[i + 1])
			at += int(runs[i])
	return out


## The number of the colonia at a place, or -1.
func at(place: Vector2) -> int:
	var x := floori((place.x - corner.x) / cell)
	var y := floori((place.y - corner.y) / cell)
	if x < 0 or y < 0 or x >= wide or y >= high:
		return -1
	var found := _grid[y * wide + x]
	return found if found != NONE else -1


func find(id: String) -> int:
	return all.find_custom(func(colonia: Colonia) -> bool: return colonia.id == id)


## One pixel for each square, with a color for each colonia and a dark line between them.
func picture(colors: Array[Color], line: Color) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(wide * high * 4)
	var paints := PackedInt32Array()
	for color in colors:
		paints.append(color.to_abgr32())
	var edge := line.to_abgr32()
	for y in high:
		for x in wide:
			var i := y * wide + x
			var mine := _grid[i]
			if mine == NONE:
				continue
			var border := (x + 1 < wide and _grid[i + 1] != mine) or (y + 1 < high and _grid[i + wide] != mine)
			bytes.encode_u32(i * 4, edge if border else paints[mine])
	return Image.create_from_data(wide, high, false, Image.FORMAT_RGBA8, bytes)
