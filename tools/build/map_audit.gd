extends SceneTree
## Builds every chunk of the map like the game does and shows how heavy they are, to find the
## places for the phone test (game/data/world/phone_test.json). It takes about a minute:
##   .toolchain/godot/Godot_v4.8-stable_linux.x86_64 --headless --path game --script "$PWD/tools/build/map_audit.gd"

const FOLDER := "res://data/world/neza/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "index.json"))
	var stock := ModelStock.new()
	while not stock.build_step(index.prop_kinds):
		pass
	var found := {}
	var rows := []
	for pair: Array in index.chunks:
		var key := Vector2i(int(pair[0]), int(pair[1]))
		var builder := ChunkBuilder.new()
		var started := Time.get_ticks_usec()
		builder.build(FOLDER + "chunk_%d_%d.bin" % [key.x, key.y], Vector2(key) * ChunkBuilder.SIZE, stock)
		var row := [(Time.get_ticks_usec() - started) / 1000.0, 0, 0, builder.parts.size(),
				(builder.wall_faces.size() + builder.ground_faces.size() + builder.post_faces.size()) / 3]
		for part in builder.parts:
			row[1] += _triangles(part.arrays) + (0 if part.hull.is_empty() else _triangles(part.hull))
			row[2] += (part.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		found[key] = row
		rows.append(row)
	print("%d chunks" % rows.size())
	for column: Array in [["build time ms", 0], ["triangles", 1], ["vertices", 2], ["pieces", 3], ["collision triangles", 4]]:
		var values := rows.map(func(row: Array) -> float: return row[column[1]])
		values.sort()
		print("%-20s middle %9.1f   95%% %9.1f   most %9.1f" % [column[0], values[values.size() / 2], values[int(values.size() * 0.95)], values.back()])
	# What is loaded at the same time around a place.
	var around := []
	for key: Vector2i in found:
		var sum := 0
		for x in 3:
			for z in 3:
				sum += (found.get(key + Vector2i(x - 1, z - 1), [0, 0]) as Array)[1]
		around.append([sum, (Vector2(key) + Vector2(0.5, 0.5)) * ChunkBuilder.SIZE])
	around.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("Heaviest places, triangles of 3 x 3 chunks (middle place: %d)" % around[around.size() / 2][0])
	for i in 8:
		print("  %d at %s" % around[i])
	quit()


func _triangles(arrays: Array) -> int:
	var order: Variant = arrays[Mesh.ARRAY_INDEX]
	return (order.size() if order != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
