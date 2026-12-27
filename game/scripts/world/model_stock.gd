class_name ModelStock
extends RefCounted
## Ready-made houses and street props that chunks copy. Made once while loading,
## then only read, so worker threads can share it.

const WIDTH := 8.5
const DEPTH := 17.0
const VARIANTS := {2: 20, 3: 16, 4: 8}

## floors -> array of [detailed, far]
var houses := {}
## Prop meshes in the order of "prop_kinds" in the map index.
var props: Array[MeshBuilder] = []


## Build a few per call, so the loading screen stays alive. Returns true when done.
func build_step(prop_kinds: Array) -> bool:
	for floors: int in VARIANTS:
		var list: Array = houses.get_or_add(floors, [])
		if list.size() < VARIANTS[floors]:
			for i in 4:
				var rng := RandomNumberGenerator.new()
				rng.seed = floors * 1000 + list.size()
				var near := MeshBuilder.new()
				var far := MeshBuilder.new()
				HouseBuilder.add(near, Transform3D.IDENTITY, WIDTH, DEPTH, rng, floors, far)
				list.append([near, far])
			return false
	if props.size() < prop_kinds.size():
		props.append(ModelLibrary.build_mesh(prop_kinds[props.size()], true))
		return false
	return true
