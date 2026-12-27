extends Node3D
## Milestone 0 screen. It proves that 3D, touch, translations and accented text
## work on the phone, and shows the device facts needed to set performance goals.

const SPIN_SPEED := 0.8
const REFRESH_SECONDS := 0.5

var _touches := 0
var _since_refresh := 0.0

@onready var _block: Node3D = $Block
@onready var _title: Label = %Title
@onready var _tagline: Label = %Tagline
@onready var _info: Label = %Info
@onready var _hint: Label = %Hint
@onready var _taps: Label = %Taps
@onready var _language: Button = %Language


func _ready() -> void:
	TranslationServer.set_locale("es")
	_language.pressed.connect(_toggle_language)
	_refresh_text()


func _process(delta: float) -> void:
	_block.rotate_y(SPIN_SPEED * delta)
	_since_refresh += delta
	if _since_refresh >= REFRESH_SECONDS:
		_since_refresh = 0.0
		_info.text = _device_report()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_touches += 1
		_taps.text = tr("BOOT_TOUCHES") % _touches


func _toggle_language() -> void:
	var next := "en" if TranslationServer.get_locale().begins_with("es") else "es"
	TranslationServer.set_locale(next)
	_refresh_text()


func _refresh_text() -> void:
	_title.text = tr("BOOT_TITLE")
	_tagline.text = tr("BOOT_TAGLINE")
	_hint.text = tr("BOOT_HINT")
	_language.text = tr("BOOT_LANGUAGE")
	_taps.text = tr("BOOT_TOUCHES") % _touches
	_info.text = _device_report()


## Godot does not report the memory size on every Android phone, so ask the kernel.
func _physical_memory() -> int:
	var file := FileAccess.open("/proc/meminfo", FileAccess.READ)
	if file != null:
		var line := file.get_line()
		if line.begins_with("MemTotal:"):
			return line.to_int() * 1024
	return int(OS.get_memory_info().get("physical", -1))


func _device_report() -> String:
	var physical := _physical_memory()
	var memory := "?" if physical <= 0 else "%.1f GB" % (physical / 1073741824.0)
	var screen := DisplayServer.screen_get_size()
	# Some systems do not report a refresh rate; Godot then returns -1 or NaN.
	var refresh := DisplayServer.screen_get_refresh_rate()
	var hertz := str(roundi(refresh)) if refresh > 0.0 else "?"
	var rows: Array[PackedStringArray] = [
		[tr("INFO_PHONE"), OS.get_model_name()],
		[tr("INFO_ANDROID"), "%s %s" % [OS.get_name(), OS.get_version()]],
		[tr("INFO_GPU"), RenderingServer.get_video_adapter_name()],
		[tr("INFO_RENDERER"), "%s / %s" % [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(),
		]],
		[tr("INFO_MEMORY"), memory],
		[tr("INFO_SCREEN"), "%d x %d @ %s Hz" % [screen.x, screen.y, hertz]],
		[tr("INFO_FPS"), str(roundi(Engine.get_frames_per_second()))],
		[tr("INFO_BUILD"), BuildInfo.label()],
	]
	var lines := PackedStringArray()
	for row in rows:
		lines.append("%s: %s" % [row[0], row[1]])
	return "\n".join(lines)
