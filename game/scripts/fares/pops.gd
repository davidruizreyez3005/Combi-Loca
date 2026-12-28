class_name Pops
extends Control
## Comic words that jump out of a hit, and the short slow motion of a big jump. The words are
## part of the interface: always sharp, always the right size, and cheap to draw.

const POOL := 4
const LIFE := 0.7
const SLOW := 0.38
const FONT_SIZE := 58

var camera: Camera3D

var _labels: Array[Label] = []
var _ages: Array[float] = []
var _next := 0
var _slow := 0.0
var _slow_rest := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in POOL:
		var label := UiStyle.label(FONT_SIZE)
		label.add_theme_constant_override("outline_size", 22)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(500, 80)
		label.pivot_offset = label.size * 0.5
		label.hide()
		add_child(label)
		_labels.append(label)
		_ages.append(LIFE)


func pop(at: Vector3, text: String, color: Color, size_factor := 1.0) -> void:
	if camera == null or not camera.is_inside_tree() or camera.is_position_behind(at):
		return
	var area := get_viewport_rect().size
	# Away from the clock at the top and the buttons on the right.
	var spot := camera.unproject_position(at).clamp(area * Vector2(0.24, 0.36), area * Vector2(0.72, 0.62))
	var label := _labels[_next]
	_ages[_next] = 0.0
	_next = (_next + 1) % POOL
	label.text = text
	label.self_modulate = Color.WHITE
	label.modulate = color
	label.position = spot - label.size * 0.5 + Vector2(randf_range(-30, 30), 0)
	label.rotation = randf_range(-0.18, 0.18)
	label.set_meta("size", clampf(size_factor, 0.7, 1.35))
	label.scale = Vector2.ZERO
	label.show()


## Time runs slowly for a moment, but not too often.
func slow_motion(seconds: float) -> void:
	if _slow_rest <= 0.0:
		_slow = seconds
		_slow_rest = 5.0


func stop() -> void:
	_slow = 0.0
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_slow_rest -= real
	_slow -= real
	var wanted := SLOW if _slow > 0.0 else 1.0
	if Engine.time_scale != wanted:
		Engine.time_scale = move_toward(Engine.time_scale, wanted, real * 5.0)
	for i in POOL:
		if _ages[i] >= LIFE:
			continue
		_ages[i] += real
		var t := _ages[i] / LIFE
		var label := _labels[i]
		label.position.y -= real * 90.0 * (1.0 - t)
		# Too big first, then it settles, and at the end it shrinks away.
		var grown := minf(t * 9.0, 1.3) if t < 0.15 else lerpf(1.3, 1.0, minf((t - 0.15) * 6.0, 1.0))
		label.scale = Vector2.ONE * float(label.get_meta("size")) * grown * (1.0 if t < 0.8 else (1.0 - t) * 5.0)
		if _ages[i] >= LIFE:
			label.hide()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
