class_name LoadingScreen
extends Control
## The cover picture with a progress bar. It looks the same as the picture that Godot shows before
## the first frame (boot_splash in project.godot), so the start is one calm image.

const COVER := "res://assets/splash/cover.png"
const BAR_HEIGHT := 16.0
## Different lines while the city loads, one after the other.
const LINES := 5
const LINE_TIME := 2.4

var _cover := TextureRect.new()
var _bar: ColorRect
var _text: Label
var _progress := 0.0
var _time := 0.0
var _line := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	var back := ColorRect.new()
	back.color = Color(UiStyle.INK, 0.85)
	back.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_top = -BAR_HEIGHT - 5
	back.offset_bottom = 0
	add_child(back)
	_bar = ColorRect.new()
	_bar.color = UiStyle.YELLOW
	_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_bar.offset_top = 5
	back.add_child(_bar)
	_text = UiStyle.label(28, UiStyle.CREAM)
	# At the left, so the combi in the middle stays free.
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_left = 60
	_text.offset_top = -74
	_text.offset_bottom = -30
	add_child(_text)
	open()


func open() -> void:
	_cover.texture = load(COVER)
	_progress = 0.0
	_time = 0.0
	_bar.anchor_right = 0.0
	_line = randi() % LINES
	_say()
	show()


## Hide it and let go of the picture, which is big.
func close() -> void:
	_cover.texture = null
	hide()


## How much is ready, from 0 to 1. The bar never goes back.
func show_progress(amount: float) -> void:
	_progress = maxf(_progress, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	_bar.anchor_right = move_toward(_bar.anchor_right, _progress, maxf(delta, 0.016) * 3.0)
	_time += delta
	if _time > LINE_TIME:
		_time = 0.0
		_line = (_line + 1) % LINES
		_say()


func _say() -> void:
	_text.text = tr("LOADING_%d" % (_line + 1))
