class_name ChunkData
extends RefCounted
## One baked map chunk. The format is written by tools/osm/bake.py.
## Positions are local to the chunk corner.

const MAGIC := "NEZA"
const VERSION := 2

## Streets as [name, width, [x, z, x, z, ...]] in map meters.
var names: Array = []
## Corner signs as [x, z, [[name, heading], ...]].
var signs: Array = []

var _layers := {}
var _blob := PackedByteArray()


static func load_file(path: String) -> ChunkData:
	var file := FileAccess.get_file_as_bytes(path)
	if file.size() < 12 or file.slice(0, 4).get_string_from_ascii() != MAGIC or file.decode_u32(4) != VERSION:
		push_error("Bad map chunk: " + path)
		return null
	var payload := file.slice(12).decompress(file.decode_u32(8), FileAccess.COMPRESSION_DEFLATE)
	if payload.size() < 4:
		push_error("Damaged map chunk: " + path)
		return null
	var length := payload.decode_u32(0)
	var header: Variant = JSON.parse_string(payload.slice(4, 4 + length).get_string_from_utf8())
	if not header is Dictionary:
		push_error("Damaged map chunk: " + path)
		return null
	var chunk := ChunkData.new()
	chunk.names = header.names
	chunk.signs = header.signs
	chunk._layers = header.layers
	chunk._blob = payload.slice(4 + length)
	return chunk


## Rows of a layer, each a small array of numbers.
func rows(layer: String) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	if _layers.has(layer):
		var width := int(_layers[layer][2])
		var values := _bytes(layer).to_float32_array()
		for i in range(0, values.size(), width):
			out.append(values.slice(i, i + width))
	return out


## A whole layer as one row of numbers.
func flat(layer: String) -> PackedFloat32Array:
	return _bytes(layer).to_float32_array() if _layers.has(layer) else PackedFloat32Array()


## A layer of 3D points, such as triangles.
func points(layer: String) -> PackedVector3Array:
	return _bytes(layer).to_vector3_array() if _layers.has(layer) else PackedVector3Array()


func _bytes(layer: String) -> PackedByteArray:
	var from := int(_layers[layer][0])
	return _blob.slice(from, from + int(_layers[layer][1]))
