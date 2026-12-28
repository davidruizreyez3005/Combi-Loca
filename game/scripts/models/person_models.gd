class_name PersonModels
extends RefCounted
## The people of the barrio, as cartoon figures with big heads. Forward is -Z.
## Everyone is invented. Nobody here is based on a real person.

const DARK := Color("2a1c33")
const CREAM := Color("fff3d6")
const SKIN := [Color("a06a48"), Color("c08455"), Color("d69d6c"), Color("ecc096")]

## skin 0..3, height and width scales, then clothes. "bottom" is pants or skirt.
const LOOKS := {
	"chofer": {"skin": 1, "hair": "2a1c33", "style": "short", "top": "17b0a4", "bottom": "skirtless", "legs": "3b4a7a", "shoes": "fff3d6", "extra": ["cap", "towel", "mustache"]},
	"senora": {"skin": 2, "height": 0.95, "width": 1.25, "hair": "2a1c33", "style": "bun", "top": "ff8fb8", "bottom": "skirt", "legs": "8b5cf6", "shoes": "8a3434", "extra": ["apron", "bag"]},
	"abuelita": {"skin": 1, "height": 0.84, "width": 1.12, "hair": "d9d3e0", "style": "bun", "top": "7a4fd0", "bottom": "skirt", "legs": "454052", "shoes": "2a1c33", "extra": ["shawl", "glasses", "cane"]},
	"don": {"skin": 2, "width": 1.3, "hair": "8c8494", "style": "short", "top": "fff7ea", "bottom": "skirtless", "legs": "8a5a33", "shoes": "5a3550", "extra": ["hat", "mustache", "belt"]},
	"chavo": {"skin": 1, "height": 1.04, "width": 0.92, "hair": "2a1c33", "style": "spiky", "top": "ff5d73", "bottom": "skirtless", "legs": "2f5d8a", "shoes": "fff3d6", "extra": ["hood", "backpack"]},
	"chava": {"skin": 3, "width": 0.9, "hair": "6b2f8a", "style": "long", "top": "ffd23f", "bottom": "skirtless", "legs": "33406b", "shoes": "f0437a", "extra": ["earrings"]},
	"morrita": {"skin": 2, "height": 0.7, "width": 0.95, "hair": "2a1c33", "style": "pigtails", "top": "fff7ea", "bottom": "skirt", "legs": "2d6b57", "shoes": "2a1c33", "extra": ["backpack"]},
	"quinceanera": {"skin": 1, "hair": "3a2030", "style": "long", "top": "ff6fae", "bottom": "gown", "legs": "ff8fc4", "shoes": "fff3d6", "extra": ["tiara", "bouquet"]},
	"sonidero": {"skin": 0, "width": 1.12, "hair": "2a1c33", "style": "short", "top": "8b5cf6", "bottom": "skirtless", "legs": "2a1c33", "shoes": "ffd23f", "extra": ["headphones", "shades", "chain", "microphone"]},
	"tamalero": {"skin": 2, "width": 1.08, "hair": "2a1c33", "style": "short", "top": "5cc0d6", "bottom": "skirtless", "legs": "454052", "shoes": "2a1c33", "extra": ["cap", "apron"]},
	"policia": {"skin": 1, "width": 1.2, "hair": "2a1c33", "style": "short", "top": "2f4a8a", "bottom": "skirtless", "legs": "1b2a4a", "shoes": "2a1c33", "extra": ["badge_cap", "badge", "mustache"]},
	"estudiante": {"skin": 2, "height": 0.86, "hair": "3a2030", "style": "long", "top": "fff7ea", "bottom": "skirt", "legs": "7a1f3a", "shoes": "2a1c33", "extra": ["tie", "backpack"]},
	"skater": {"skin": 2, "width": 0.9, "hair": "ff8a2b", "style": "long", "top": "2a1c33", "bottom": "skirtless", "legs": "8a7a5a", "shoes": "e8323f", "extra": ["skateboard"]},
	"barrendera": {"skin": 0, "width": 1.1, "hair": "2a1c33", "style": "bun", "top": "ff8a2b", "bottom": "skirtless", "legs": "2d6b57", "shoes": "2a1c33", "extra": ["vest", "broom"]},
	"albanil": {"skin": 0, "width": 1.15, "hair": "2a1c33", "style": "short", "top": "e9e2ee", "bottom": "skirtless", "legs": "33406b", "shoes": "a4532f", "extra": ["hardhat", "belt", "mustache"]},
	"enfermera": {"skin": 2, "hair": "6b3f22", "style": "bun", "top": "8fd8d0", "bottom": "skirtless", "legs": "8fd8d0", "shoes": "fff3d6", "extra": ["badge", "glasses"]},
	"taquero": {"skin": 1, "width": 1.22, "hair": "2a1c33", "style": "short", "top": "fff7ea", "bottom": "skirtless", "legs": "454052", "shoes": "2a1c33", "extra": ["chef_hat", "apron", "mustache"]},
	"globero": {"skin": 1, "hair": "8c8494", "style": "short", "top": "e8674f", "bottom": "skirtless", "legs": "8a5a33", "shoes": "2a1c33", "extra": ["hat", "balloons"]},
	"luchador": {"skin": 1, "height": 1.05, "width": 1.35, "hair": "19b5a5", "style": "short", "top": "c08455", "bottom": "skirtless", "legs": "19b5a5", "shoes": "ffd23f", "extra": ["mask", "cape", "belt"]},
	"abuelito": {"skin": 2, "height": 0.9, "hair": "e9e2ee", "style": "short", "top": "8a9a5a", "bottom": "skirtless", "legs": "6b5a4a", "shoes": "5a3550", "extra": ["glasses", "cane", "mustache", "hat"]},
	"mariachi": {"skin": 1, "width": 1.15, "hair": "2a1c33", "style": "short", "top": "2a1c33", "bottom": "skirtless", "legs": "2a1c33", "shoes": "2a1c33", "extra": ["sombrero", "tie", "guitar", "mustache"]},
	"repartidor": {"skin": 2, "hair": "2a1c33", "style": "short", "top": "8b5cf6", "bottom": "skirtless", "legs": "2a1c33", "shoes": "4dffd2", "extra": ["hardhat", "delivery_box"]},
	"mama": {"skin": 2, "hair": "6b2f1a", "style": "long", "top": "5cc0d6", "bottom": "skirtless", "legs": "2f5d8a", "shoes": "fff3d6", "extra": ["baby", "earrings"]},
	"mecanica": {"skin": 1, "width": 1.02, "hair": "2a1c33", "style": "bun", "top": "2f7fd1", "bottom": "skirtless", "legs": "2f7fd1", "shoes": "2a1c33", "extra": ["bandana", "belt", "wrench"]},
	"rotulista": {"skin": 0, "width": 1.12, "hair": "d9d3e0", "style": "short", "top": "ffd23f", "bottom": "skirtless", "legs": "5a4a6e", "shoes": "8a5a33", "extra": ["cap", "apron", "glasses", "mustache", "paintbrush"]},
	"rockero": {"skin": 2, "height": 1.05, "width": 0.98, "hair": "3a2030", "style": "long", "top": "2f4a6e", "bottom": "skirtless", "legs": "2a1c33", "shoes": "2a1c33", "extra": ["shades", "bandana", "guitar"]},
}


static func build(id: String, simple := false) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	if simple:
		mesh.max_sides = 6
	if id == "perro":
		_dog(mesh)
		return mesh
	if id == "gato":
		_cat(mesh)
		return mesh
	var look: Dictionary = LOOKS[id]
	var tall: float = look.get("height", 1.0)
	var wide: float = look.get("width", 1.0)
	var skin: Color = SKIN[look.skin]
	var top := Color(look.top as String)
	var legs := Color(look.legs as String)
	var extra: Array = look.extra
	# Heads keep their size, so short people look younger or older, not farther away.
	mesh.transform = Transform3D(Basis.from_scale(Vector3(tall, tall, tall)), Vector3.ZERO)
	_legs(mesh, look.bottom, legs, Color(look.shoes as String), skin, wide)
	var torso: Array[Vector2] = [Vector2(0.0, 0.66), Vector2(0.19 * wide, 0.68), Vector2(0.2 * wide, 0.85),
		Vector2(0.21 * lerpf(1.0, wide, 0.6), 1.08), Vector2(0.16, 1.22), Vector2(0.07, 1.28), Vector2(0.0, 1.29)]
	mesh.lathe(Vector3.ZERO, torso, 10, top, true, Vector2(1.0, 0.72))
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * (0.14 + 0.05 * wide), 1.16, 0)
		var elbow := shoulder + Vector3(side * 0.09, -0.24, -0.02)
		var hand := elbow + Vector3(side * 0.02, -0.17, -0.12)
		if side > 0 and ("microphone" in extra or "bouquet" in extra or "balloons" in extra or "guitar" in extra or "broom" in extra or "wrench" in extra or "paintbrush" in extra):
			hand = Vector3(0.12, 1.08, -0.3)
			elbow = Vector3(0.34, 0.95, -0.08)
		mesh.cylinder(shoulder, elbow, 0.065, 6, top, 0.055, top, true)
		mesh.cylinder(elbow, hand, 0.05, 6, skin, 0.042, skin, true)
		mesh.ball(hand, Vector3(0.12, 0.12, 0.12), skin, 6, 4)
	mesh.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.27 * tall + 0.21, 0))
	_head(mesh, skin, Color(look.hair as String), look.style, extra)
	mesh.transform = Transform3D(Basis.from_scale(Vector3(tall, tall, tall)), Vector3.ZERO)
	_extras(mesh, extra, wide)
	mesh.transform = Transform3D.IDENTITY
	return mesh


static func _legs(mesh: MeshBuilder, kind: String, color: Color, shoes: Color, skin: Color, wide: float) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 0.1 * lerpf(1.0, wide, 0.7)
		var bare := kind == "skirt"
		mesh.cylinder(Vector3(x, 0.08, 0), Vector3(x, 0.72, 0), 0.06 if bare else 0.075, 7, skin if bare else color,
				0.06 if bare else 0.1 * wide, color, true)
		mesh.ball(Vector3(x, 0.06, -0.05), Vector3(0.15, 0.13, 0.28), shoes, 7, 4)
	var skirt: Array[Vector2] = []
	if kind == "skirt":
		skirt = [Vector2(0.0, 0.33), Vector2(0.27 * wide, 0.32), Vector2(0.22 * wide, 0.6), Vector2(0.17 * wide, 0.8), Vector2(0.0, 0.82)]
	elif kind == "gown":
		skirt = [Vector2(0.0, 0.03), Vector2(0.72, 0.02), Vector2(0.68, 0.16), Vector2(0.6, 0.18), Vector2(0.56, 0.4),
			Vector2(0.45, 0.42), Vector2(0.4, 0.62), Vector2(0.24, 0.78), Vector2(0.17, 0.86), Vector2(0.0, 0.87)]
	if not skirt.is_empty():
		mesh.lathe(Vector3.ZERO, skirt, 14 if kind == "gown" else 10, color)


## The head is centered on the current transform.
static func _head(mesh: MeshBuilder, skin: Color, hair: Color, style: String, extra: Array) -> void:
	mesh.ball(Vector3.ZERO, Vector3(0.42, 0.47, 0.42), skin, 12, 8)
	mesh.ball(Vector3(0, -0.03, -0.22), Vector3(0.09, 0.08, 0.09), skin.darkened(0.12), 6, 4, false)
	mesh.box(Vector3(0, -0.125, -0.187), Vector3(0.12, 0.028, 0.03), Color("7a2438"))
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.21, -0.01, 0), Vector3(0.05, 0.1, 0.08), skin, 6, 4, false)
		if not "shades" in extra:
			mesh.ball(Vector3(side * 0.082, 0.035, -0.185), Vector3(0.1, 0.12, 0.05), Color.WHITE, 8, 4, false)
			mesh.ball(Vector3(side * 0.075, 0.03, -0.207), Vector3(0.05, 0.07, 0.03), DARK, 6, 4, false)
			mesh.box(Vector3(side * 0.085, 0.125, -0.185), Vector3(0.1, 0.022, 0.04), hair)
	# Hair sits higher and farther back than the face.
	mesh.ball(Vector3(0, 0.07, 0.045), Vector3(0.45, 0.42, 0.42), hair, 12, 8)
	match style:
		"bun":
			mesh.ball(Vector3(0, 0.3, 0.12), Vector3(0.2, 0.18, 0.2), hair, 8, 5)
		"long":
			mesh.ball(Vector3(0, -0.1, 0.1), Vector3(0.46, 0.56, 0.28), hair, 10, 6)
		"pigtails":
			for side: float in [-1.0, 1.0]:
				mesh.ball(Vector3(side * 0.27, -0.02, 0.06), Vector3(0.13, 0.28, 0.13), hair, 7, 5)
				mesh.ball(Vector3(side * 0.24, 0.12, 0.05), Vector3(0.09, 0.07, 0.09), Color("ff5d73"), 6, 4)
		"spiky":
			for i in 5:
				var x := -0.14 + i * 0.07
				mesh.cylinder(Vector3(x, 0.2, -0.02), Vector3(x * 1.4, 0.37, -0.08), 0.07, 5, hair, 0.0, hair, true)
	if "cap" in extra:
		var dome: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.235, 0.1), Vector2(0.22, 0.2), Vector2(0.13, 0.3), Vector2(0.0, 0.32)]
		mesh.lathe(Vector3.ZERO, dome, 12, Color("f0437a"))
		mesh.box(Vector3(0, 0.12, -0.29), Vector3(0.3, 0.03, 0.2), Color("ffc53d"), true)
	if "hat" in extra:
		var hat: Array[Vector2] = [Vector2(0.0, 0.15), Vector2(0.38, 0.17), Vector2(0.36, 0.19), Vector2(0.21, 0.19),
			Vector2(0.18, 0.34), Vector2(0.1, 0.36), Vector2(0.0, 0.34)]
		mesh.lathe(Vector3.ZERO, hat, 12, Color("f4e3c0"))
	if "bandana" in extra:
		var band: Array[Vector2] = [Vector2(0.0, 0.08), Vector2(0.232, 0.08), Vector2(0.232, 0.17), Vector2(0.0, 0.17)]
		mesh.lathe(Vector3(0, 0, 0.02), band, 12, Color("e8323f"))
		mesh.box(Vector3(0.05, 0.1, 0.28), Vector3(0.07, 0.16, 0.05), Color("e8323f"))
	if "badge_cap" in extra:
		var crown: Array[Vector2] = [Vector2(0.0, 0.12), Vector2(0.235, 0.12), Vector2(0.24, 0.2), Vector2(0.3, 0.3), Vector2(0.0, 0.34)]
		mesh.lathe(Vector3.ZERO, crown, 12, Color("1b2a4a"))
		mesh.box(Vector3(0, 0.13, -0.27), Vector3(0.3, 0.03, 0.14), DARK, true)
		mesh.box(Vector3(0, 0.23, -0.27), Vector3(0.09, 0.09, 0.03), Color("ffc53d"))
	if "hardhat" in extra:
		var shell: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.31, 0.1), Vector2(0.31, 0.13), Vector2(0.25, 0.14), Vector2(0.23, 0.26), Vector2(0.12, 0.36), Vector2(0.0, 0.37)]
		mesh.lathe(Vector3.ZERO, shell, 12, Color("ffd23f") if not "delivery_box" in extra else Color("4dffd2"))
	if "chef_hat" in extra:
		var paper: Array[Vector2] = [Vector2(0.0, 0.13), Vector2(0.23, 0.13), Vector2(0.23, 0.36), Vector2(0.0, 0.36)]
		mesh.lathe(Vector3.ZERO, paper, 10, Color("fff7ea"))
	if "sombrero" in extra:
		var wide_hat: Array[Vector2] = [Vector2(0.0, 0.14), Vector2(0.56, 0.24), Vector2(0.55, 0.28), Vector2(0.22, 0.19), Vector2(0.16, 0.44), Vector2(0.06, 0.5), Vector2(0.0, 0.48)]
		mesh.lathe(Vector3.ZERO, wide_hat, 14, DARK)
		mesh.cylinder(Vector3(0, 0.2, 0), Vector3(0, 0.25, 0), 0.225, 12, Color("ffc53d"), 0.21)
	if "mask" in extra:
		var cloth := Color("19b5a5")
		mesh.ball(Vector3(0, 0.0, 0.012), Vector3(0.45, 0.5, 0.45), cloth, 12, 8)
		for side: float in [-1.0, 1.0]:
			mesh.ball(Vector3(side * 0.085, 0.04, -0.2), Vector3(0.15, 0.15, 0.06), Color("ffd23f"), 8, 4, false)
			mesh.ball(Vector3(side * 0.08, 0.035, -0.222), Vector3(0.09, 0.09, 0.04), Color.WHITE, 8, 4, false)
			mesh.ball(Vector3(side * 0.075, 0.03, -0.24), Vector3(0.045, 0.06, 0.02), DARK, 6, 4, false)
		mesh.box(Vector3(0, -0.12, -0.215), Vector3(0.16, 0.06, 0.03), Color("ffd23f"))
	if "mustache" in extra:
		mesh.box(Vector3(0, -0.085, -0.2), Vector3(0.17, 0.045, 0.04), hair)
	if "glasses" in extra or "shades" in extra:
		var glass := DARK if "shades" in extra else Color("9fc3e8")
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(side * 0.085, 0.035, -0.205), Vector3(side * 0.085, 0.035, -0.23), 0.075, 8, DARK, -1.0, glass)
		mesh.box(Vector3(0, 0.05, -0.215), Vector3(0.06, 0.02, 0.02), DARK)
	if "headphones" in extra:
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(side * 0.2, 0.0, 0.02), Vector3(side * 0.28, 0.0, 0.02), 0.1, 8, Color("ffd23f"), -1.0, DARK, true)
		for i in 6:
			var a := PI * i / 6
			var b := PI * (i + 1) / 6
			mesh.cylinder(Vector3(cos(a) * 0.25, 0.04 + sin(a) * 0.27, 0.02), Vector3(cos(b) * 0.25, 0.04 + sin(b) * 0.27, 0.02), 0.025, 5, DARK)
	if "earrings" in extra:
		for side: float in [-1.0, 1.0]:
			mesh.ball(Vector3(side * 0.22, -0.11, -0.03), Vector3(0.06, 0.08, 0.06), Color("ffc53d"), 6, 4, false)
	if "tiara" in extra:
		for i in 5:
			var x := -0.12 + i * 0.06
			mesh.cylinder(Vector3(x, 0.23, -0.1), Vector3(x, 0.38 - absf(x) * 0.6, -0.12), 0.035, 4, Color("fff7b8"), 0.0)


static func _extras(mesh: MeshBuilder, extra: Array, wide: float) -> void:
	var front := -0.155 * wide
	if "apron" in extra:
		mesh.quad(Vector3(0.15, 0.42, front - 0.05), Vector3(-0.15, 0.42, front - 0.05), Vector3(-0.13, 1.1, front - 0.012),
				Vector3(0.13, 1.1, front - 0.012), Color("fff7ea"))
		mesh.quad(Vector3(0.08, 0.6, front - 0.06), Vector3(-0.08, 0.6, front - 0.06), Vector3(-0.08, 0.74, front - 0.055),
				Vector3(0.08, 0.74, front - 0.055), Color("ff5d73"))
	if "bag" in extra:
		mesh.box(Vector3(-0.42, 0.45, -0.14), Vector3(0.14, 0.34, 0.36), Color("2ec4b6"), true)
		mesh.box(Vector3(-0.42, 0.5, -0.14), Vector3(0.15, 0.08, 0.37), Color("ffd23f"))
	if "shawl" in extra:
		var shawl: Array[Vector2] = [Vector2(0.3, 0.84), Vector2(0.28, 1.05), Vector2(0.19, 1.24), Vector2(0.1, 1.3)]
		mesh.lathe(Vector3.ZERO, shawl, 10, Color("d8436f"), false, Vector2(1.0, 0.85))
	if "cane" in extra:
		mesh.cylinder(Vector3(0.38, 0, -0.18), Vector3(0.36, 0.78, -0.14), 0.025, 5, Color("8a5a33"), -1.0, Color("8a5a33"), true)
	if "belt" in extra:
		mesh.box(Vector3(0, 0.74, front - 0.03), Vector3(0.12, 0.09, 0.05), Color("ffc53d"), true)
	if "towel" in extra:
		mesh.box(Vector3(0.12, 1.12, -0.1), Vector3(0.09, 0.3, 0.12), Color("ffd23f"), true)
	if "hood" in extra:
		mesh.ball(Vector3(0, 1.2, 0.13), Vector3(0.34, 0.2, 0.2), Color("d23f55"), 8, 5)
		mesh.box(Vector3(0, 0.82, front - 0.01), Vector3(0.2, 0.13, 0.04), Color("d23f55"))
	if "backpack" in extra:
		mesh.box(Vector3(0, 1.0, 0.22), Vector3(0.3, 0.36, 0.16), Color("ffb347"), true)
		mesh.box(Vector3(0, 0.92, 0.31), Vector3(0.2, 0.14, 0.03), Color("e8674f"))
	if "chain" in extra:
		for i in 5:
			var t := i / 4.0
			mesh.ball(Vector3(lerpf(-0.1, 0.1, t), 1.16 - 0.1 * sin(t * PI), -0.15), Vector3(0.05, 0.05, 0.04), Color("ffc53d"), 5, 3, false)
	if "badge" in extra:
		mesh.box(Vector3(-0.09, 1.08, front - 0.005), Vector3(0.07, 0.08, 0.03), Color("ffc53d"))
	if "tie" in extra:
		mesh.box(Vector3(0, 1.2, front + 0.02), Vector3(0.16, 0.07, 0.06), Color("e8323f"), true)
	if "vest" in extra:
		for y: float in [0.86, 1.0]:
			mesh.cylinder(Vector3(0, y, 0), Vector3(0, y + 0.05, 0), 0.235 * wide, 10, Color("ffe45c"))
	if "broom" in extra:
		mesh.cylinder(Vector3(0.16, 0.1, -0.42), Vector3(0.1, 1.35, -0.24), 0.02, 5, Color("c17f43"))
		mesh.cylinder(Vector3(0.17, 0.0, -0.44), Vector3(0.155, 0.3, -0.4), 0.17, 7, Color("ffd23f"), 0.05, Color("ffd23f"), true)
	if "wrench" in extra:
		mesh.cylinder(Vector3(0.12, 0.95, -0.32), Vector3(0.12, 1.42, -0.3), 0.032, 6, Color("d9d3e0"), -1.0, Color("d9d3e0"), true)
		for side: float in [-1.0, 1.0]:
			mesh.box(Vector3(0.12 + side * 0.065, 1.5, -0.3), Vector3(0.05, 0.16, 0.06), Color("d9d3e0"), true)
	if "paintbrush" in extra:
		mesh.cylinder(Vector3(0.12, 0.92, -0.32), Vector3(0.12, 1.3, -0.3), 0.025, 6, Color("c17f43"), -1.0, Color("c17f43"), true)
		mesh.box(Vector3(0.12, 1.34, -0.3), Vector3(0.12, 0.08, 0.06), Color("d9d3e0"), true)
		mesh.box(Vector3(0.12, 1.44, -0.3), Vector3(0.12, 0.14, 0.05), Color("ec2f8c"), true)
	if "skateboard" in extra:
		mesh.box(Vector3(-0.36, 0.62, -0.1), Vector3(0.05, 0.85, 0.22), Color("4dffd2"), true)
		for y: float in [0.35, 0.9]:
			mesh.box(Vector3(-0.42, y, -0.1), Vector3(0.07, 0.07, 0.2), Color("ff4f8b"))
	if "cape" in extra:
		mesh.quad(Vector3(-0.42, 0.25, 0.34), Vector3(0.42, 0.25, 0.34), Vector3(0.2, 1.22, 0.14), Vector3(-0.2, 1.22, 0.14), Color("ffd23f"))
		mesh.quad(Vector3(0.42, 0.25, 0.33), Vector3(-0.42, 0.25, 0.33), Vector3(-0.2, 1.22, 0.13), Vector3(0.2, 1.22, 0.13), Color("c9902b"))
	if "delivery_box" in extra:
		mesh.box(Vector3(0, 1.02, 0.36), Vector3(0.5, 0.52, 0.44), Color("ff4f8b"), true)
		mesh.box(Vector3(0, 1.02, 0.585), Vector3(0.3, 0.16, 0.02), CREAM)
	if "guitar" in extra:
		var wood := Color("c9803f")
		mesh.ball(Vector3(-0.1, 0.86, front - 0.13), Vector3(0.36, 0.36, 0.14), wood, 10, 5)
		mesh.ball(Vector3(0.1, 0.94, front - 0.13), Vector3(0.27, 0.27, 0.13), wood, 10, 5)
		mesh.cylinder(Vector3(0.12, 0.95, front - 0.15), Vector3(0.55, 1.14, front - 0.15), 0.028, 5, DARK)
		mesh.ball(Vector3(0.02, 0.91, front - 0.2), Vector3(0.12, 0.12, 0.03), DARK, 8, 4, false)
	if "balloons" in extra:
		for i in 7:
			var angle := TAU * i / 6
			var spot := Vector3(0.14 + cos(angle) * 0.26, 2.35 + (i % 3) * 0.2, -0.3 + sin(angle) * 0.24) if i < 6 else Vector3(0.14, 2.95, -0.3)
			mesh.ribbon(Vector3(0.12, 1.08, -0.3), spot, Vector3(0.012, 0, 0), DARK)
			mesh.ball(spot, Vector3(0.32, 0.38, 0.32), [Color("e8323f"), Color("ffd23f"), Color("2ec4b6"), Color("8b5cf6"), Color("ff4f8b"), Color("4aa3ff"), Color("a8d63b")][i], 8, 6)
	if "baby" in extra:
		mesh.ball(Vector3(0.05, 1.0, front - 0.13), Vector3(0.3, 0.36, 0.24), Color("fff3d6"), 8, 5)
		mesh.ball(Vector3(0.06, 1.17, front - 0.17), Vector3(0.18, 0.18, 0.17), SKIN[2], 8, 5)
	if "microphone" in extra:
		mesh.cylinder(Vector3(0.12, 1.05, -0.31), Vector3(0.08, 1.24, -0.3), 0.025, 6, DARK)
		mesh.ball(Vector3(0.075, 1.27, -0.3), Vector3(0.1, 0.1, 0.1), Color("d9d3e0"), 7, 5)
	if "bouquet" in extra:
		for i in 6:
			var angle := TAU * i / 6
			mesh.ball(Vector3(0.05 + cos(angle) * 0.07, 1.14 + sin(angle) * 0.07, -0.36), Vector3(0.1, 0.1, 0.1),
					[Color("ffd23f"), CREAM, Color("8b5cf6")][i % 3], 6, 4, i % 2 == 0)


## The cat of the store. It pays no rent.
static func _cat(mesh: MeshBuilder) -> void:
	var fur := Color("ff9f4a")
	mesh.ball(Vector3(0, 0.2, 0.08), Vector3(0.24, 0.3, 0.32), fur, 9, 6)
	mesh.ball(Vector3(0, 0.42, -0.08), Vector3(0.25, 0.22, 0.22), fur, 9, 6)
	mesh.ball(Vector3(0, 0.39, -0.17), Vector3(0.12, 0.08, 0.08), CREAM, 7, 4, false)
	mesh.box(Vector3(0, 0.41, -0.215), Vector3(0.03, 0.02, 0.02), Color("ff5d73"))
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(side * 0.075, 0.49, -0.07), Vector3(side * 0.1, 0.61, -0.07), 0.055, 4, fur, 0.0, fur, true)
		mesh.ball(Vector3(side * 0.055, 0.45, -0.17), Vector3(0.055, 0.06, 0.04), Color("a8d63b"), 6, 4, false)
		mesh.ball(Vector3(side * 0.055, 0.45, -0.19), Vector3(0.02, 0.05, 0.02), DARK, 5, 4, false)
		mesh.cylinder(Vector3(side * 0.06, 0.0, -0.08), Vector3(side * 0.06, 0.2, -0.05), 0.035, 5, fur, 0.04, fur, true)
	for i in 4:
		var a := i / 4.0
		var b := (i + 1) / 4.0
		mesh.cylinder(Vector3(0.1 + sin(a * 5.0) * 0.06, 0.08 + a * 0.42, 0.24), Vector3(0.1 + sin(b * 5.0) * 0.06, 0.08 + b * 0.42, 0.24), 0.03, 5, fur, -1.0, CREAM)


## Every street has one: the dog who thinks it owns the block.
static func _dog(mesh: MeshBuilder) -> void:
	var fur := Color("e0a565")
	var patch := Color("8a5a33")
	mesh.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.38, 0.32))
	var trunk: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.11, 0.03), Vector2(0.12, 0.25), Vector2(0.15, 0.5), Vector2(0.09, 0.64), Vector2(0.0, 0.68)]
	mesh.lathe(Vector3.ZERO, trunk, 9, fur)
	mesh.transform = Transform3D.IDENTITY
	for x: float in [-0.08, 0.08]:
		for z: float in [-0.2, 0.24]:
			mesh.cylinder(Vector3(x, 0, z), Vector3(x, 0.36, z), 0.032, 6, fur, 0.045, fur, true)
			mesh.ball(Vector3(x, 0.03, z - 0.03), Vector3(0.08, 0.06, 0.12), CREAM, 6, 4)
	mesh.cylinder(Vector3(0, 0.42, -0.28), Vector3(0, 0.62, -0.4), 0.08, 7, fur, 0.07, fur, true)
	mesh.ball(Vector3(0, 0.68, -0.44), Vector3(0.24, 0.23, 0.25), fur, 9, 6)
	mesh.ball(Vector3(0, 0.63, -0.58), Vector3(0.13, 0.11, 0.2), CREAM, 8, 5)
	mesh.ball(Vector3(0, 0.665, -0.675), Vector3(0.055, 0.045, 0.045), DARK, 6, 4, false)
	mesh.box(Vector3(0.02, 0.575, -0.63), Vector3(0.05, 0.07, 0.03), Color("ff6f91"))
	for side: float in [-1.0, 1.0]:
		mesh.ball(Vector3(side * 0.06, 0.73, -0.545), Vector3(0.05, 0.06, 0.03), DARK, 6, 4, false)
		mesh.cylinder(Vector3(side * 0.09, 0.76, -0.4), Vector3(side * 0.15, 0.9, -0.42), 0.055, 5, patch, 0.0, patch, true)
	mesh.cylinder(Vector3(0, 0.44, 0.3), Vector3(0.05, 0.68, 0.44), 0.035, 6, patch, 0.02, patch, true)
	mesh.cylinder(Vector3(0, 0.51, -0.335), Vector3(0, 0.54, -0.352), 0.09, 8, Color("e8323f"))
