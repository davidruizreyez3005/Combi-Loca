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
const UV_WHITE := Rect2(0.52, 0.4, 0.06, 0.06)
const UV_PLAQUE := Rect2(0.627, 0.377, 0.371, 0.121)
const UV_NEZA := Rect2(0.0, 0.884, 0.5, 0.114)
const SIGN_COUNT := 7

static var _materials := {}


static func sign_uv(index: int) -> Rect2:
	return Rect2((index % 2) * 0.5 + 0.001, floorf(index / 2.0) * 0.125 + 0.001, 0.498, 0.123)


static func mural_uv(index: int) -> Rect2:
	return Rect2((index % 2) * 0.5 + 0.001, 0.501, 0.498, 0.498)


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
