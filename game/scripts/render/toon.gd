class_name Toon
extends RefCounted
## Shared materials and light colors. One material for all the world keeps draw calls low.

const SUN := Vector3(-0.5, 0.74, 0.449)
const HORIZON := Color("ffc58a")
const ATLAS: Texture2D = preload("res://assets/textures/atlas.png")
const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")
const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
const SHADOW_SHADER: Shader = preload("res://shaders/ground_shadow.gdshader")
const SKY_SHADER: Shader = preload("res://shaders/sky.gdshader")

## Atlas areas in UV space. The layout is documented in tools/art/build_atlas.js.
const UV_WHITE := Rect2(0.208, 0.1, 0.024, 0.015)
const UV_PLAQUE := Rect2(0.2508, 0.09425, 0.1484, 0.03025)
const UV_NEZA := Rect2(0.0, 0.221, 0.2, 0.0285)
const SIGN_COUNT := 23
## Parody signs come after the others. Their names are in tools/osm/places.json.
const PLACE_COUNT := 64
const LOGO_COUNT := 8
const TOTEM_COUNT := 8
const BOARD_COUNT := 4
## Painted walls for any street. The two after them name the stadium and the university.
const WALL_COUNT := 6
const WALL_STADIUM := 6
const WALL_UNIVERSITY := 7
const _EDGE := 0.0006

static var _materials := {}


static func _cell(x: float, y: float, width: float, height: float) -> Rect2:
	return Rect2(x / 2560.0 + _EDGE, y / 4096.0 + _EDGE * 0.5, width / 2560.0 - _EDGE * 2.0, height / 4096.0 - _EDGE)


## Shop signs, four times as wide as high.
static func sign_uv(index: int) -> Rect2:
	if index >= SIGN_COUNT:
		index -= SIGN_COUNT
		return _cell((index % 4) * 512, 2048 + (index / 4) * 128, 512, 128)
	var place := index if index < 7 else index - 7
	return _cell((0 if index < 7 else 1024) + (place % 2) * 512, (place / 2) * 128, 512, 128)


static func mural_uv(index: int) -> Rect2:
	return _cell((index % 2) * 512, 512, 512, 512)


## Square logos.
static func logo_uv(index: int) -> Rect2:
	return _cell((index % 4) * 256, 1024 + (index / 4) * 256, 256, 256)


## The square emblem of a parody sign.
static func emblem_uv(index: int) -> Rect2:
	index -= SIGN_COUNT
	return _cell((index % 4) * 512, 2048 + (index / 4) * 128, 128, 128)


## Tall signs, four times as high as wide.
static func totem_uv(index: int) -> Rect2:
	return _cell(index * 128, 1536, 128, 512)


## Billboards, twice as wide as high.
static func board_uv(index: int) -> Rect2:
	return _cell(1024 + (index % 2) * 512, 1024 + (index / 2) * 256, 512, 256)


## Walls painted by hand, four times as wide as high.
static func wall_uv(index: int) -> Rect2:
	return _cell(1024 + (index % 2) * 512, 1536 + (index / 2) * 128, 512, 128)


## Lettering and art of the landmarks, in the strip on the right side of the atlas.
static func mark_uv(id: String) -> Rect2:
	var cells := {
		"town_hall_1": [0, 0, 512, 128], "town_hall_2": [0, 128, 512, 128], "welcome": [0, 256, 512, 128],
		"park": [0, 384, 512, 128], "rose": [0, 512, 512, 512], "elder": [0, 1024, 512, 384],
		"lava": [0, 1408, 512, 512], "clock": [0, 1920, 256, 256], "shield": [256, 1920, 256, 256],
		"lattice": [0, 2176, 256, 256], "tiles": [256, 2176, 256, 256],
		"dragon": [0, 2432, 512, 400], "ogre": [0, 2832, 256, 312], "castle_door": [256, 2832, 256, 384],
		"blocks": [0, 3216, 512, 400], "memory": [0, 3616, 512, 64], "mexibus": [0, 3680, 512, 64], "number_272": [0, 3744, 256, 128], "no_more": [256, 3744, 256, 64],
		"pool": [0, 3872, 512, 96], "theater": [0, 3968, 512, 64], "culture": [0, 4032, 512, 64],
	}
	var c: Array = cells[id]
	return _cell(2048.0 + c[0], c[1], c[2], c[3])


static func world() -> ShaderMaterial:
	return _toon("world", 0.0)


## For streets and big walls: no texture, and fog that is right on long triangles.
static func ground() -> ShaderMaterial:
	return _material("ground", GROUND_SHADER, {
		"sun_direction": SUN.normalized(), "lit_tint": Color("fff4dc"), "mid_tint": Color("e6c3bd"),
		"shade_tint": Color("a88bb8"), "fog_color": HORIZON,
	})


static func paint() -> ShaderMaterial:
	return _toon("paint", 1.0)


static func outline() -> ShaderMaterial:
	return _material("outline", OUTLINE_SHADER, {"fog_color": HORIZON})


static func shadow() -> ShaderMaterial:
	return _material("shadow", SHADOW_SHADER, {"blob": 0.0})


static func blob_shadow() -> ShaderMaterial:
	return _material("blob", SHADOW_SHADER, {"blob": 1.0, "strength": 0.5})


static func sky() -> ShaderMaterial:
	return _material("sky", SKY_SHADER, {
		"horizon": HORIZON, "middle": Color("ff9d8a"), "top": Color("6f8fd8"),
		"sun_direction": SUN.normalized(),
	})


static func _toon(key: String, gloss: float) -> ShaderMaterial:
	return _material(key, TOON_SHADER, {
		"atlas": ATLAS, "sun_direction": SUN.normalized(), "gloss": gloss,
		"lit_tint": Color("fff4dc"), "mid_tint": Color("e6c3bd"), "shade_tint": Color("a88bb8"),
		"fog_color": HORIZON,
	})


static func _material(key: String, shader: Shader, parameters: Dictionary) -> ShaderMaterial:
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = shader
		for name: String in parameters:
			material.set_shader_parameter(name, parameters[name])
		_materials[key] = material
	return _materials[key]
