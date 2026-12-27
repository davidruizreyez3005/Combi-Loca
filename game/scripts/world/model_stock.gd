class_name ModelStock
extends RefCounted
## Ready-made houses and street props that chunks copy. Made once while loading,
## then only read, so worker threads can share it.

const WIDTH := 8.5
const DEPTH := 17.0
## Floors -> how many different ones. Shops of the avenues have SHOP added to
## their floors, and those with a name from the map have it twice.
const VARIANTS := {2: 20, 3: 16, 4: 8, 12: 14, 13: 14, 14: 6, 22: 6, 23: 6, 24: 4}
const SHOP := 10

## floors -> array of [detailed, far, small things for a close look, windows of the far one]
var houses := {}
## Prop meshes in the order of "prop_kinds" in the map index.
var props: Array[MeshBuilder] = []
## The number of the only prop you can drive through.
var gas_station := -1
## The numbers of the props that make a sound.
var loud: Array[int] = []


## How much is built, from 0 to 1.
func done(prop_kinds: Array) -> float:
	var all := prop_kinds.size()
	var built := props.size()
	for floors: int in VARIANTS:
		all += VARIANTS[floors]
		built += (houses.get(floors, []) as Array).size()
	return minf(float(built) / all, 1.0)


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
				var fine := MeshBuilder.new()
				var windows := MeshBuilder.new()
				HouseBuilder.add(near, Transform3D.IDENTITY, WIDTH, DEPTH, rng, floors % SHOP, far, fine, floors > SHOP, floors > SHOP * 2, windows)
				list.append([near, far, fine, windows])
			return false
	gas_station = prop_kinds.find("gas_station")
	if props.size() < prop_kinds.size():
		props.append(ModelLibrary.build_mesh(prop_kinds[props.size()], true))
		return false
	return true
