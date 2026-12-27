class_name DeviceReport
extends RefCounted
## Facts about the phone, for test reports.

static var _memory := -1


static func text() -> String:
	var screen := DisplayServer.screen_get_size()
	# Some systems do not report a refresh rate; Godot then returns -1 or NaN.
	var refresh := DisplayServer.screen_get_refresh_rate()
	var hertz := str(roundi(refresh)) if refresh > 0.0 else "?"
	var memory := physical_memory()
	var rows: Array[PackedStringArray] = [
		[TranslationServer.translate("INFO_PHONE"), OS.get_model_name()],
		[TranslationServer.translate("INFO_ANDROID"), "%s %s" % [OS.get_name(), OS.get_version()]],
		[TranslationServer.translate("INFO_GPU"), RenderingServer.get_video_adapter_name()],
		[TranslationServer.translate("INFO_RENDERER"), RenderingServer.get_current_rendering_method()],
		[TranslationServer.translate("INFO_MEMORY"), "?" if memory <= 0 else "%.1f GB" % (memory / 1073741824.0)],
		[TranslationServer.translate("INFO_SCREEN"), "%d x %d @ %s Hz" % [screen.x, screen.y, hertz]],
		[TranslationServer.translate("INFO_BUILD"), BuildInfo.label()],
	]
	var lines := PackedStringArray()
	for row in rows:
		lines.append("%s: %s" % [row[0], row[1]])
	return "\n".join(lines)


## Memory of the phone in bytes, or -1 when unknown.
static func physical_memory() -> int:
	if _memory == -1:
		_memory = _kernel_value("/proc/meminfo", "MemTotal:")
		if _memory <= 0:
			_memory = int(OS.get_memory_info().get("physical", 0))
	return _memory


## Memory used by the game in bytes, or 0 when unknown. This starts a small
## program, so do not call it every frame.
static func used_memory() -> int:
	return _kernel_value("/proc/%d/status" % OS.get_process_id(), "VmRSS:")


## Android does not let Godot open /proc files directly, but "cat" can read them.
static func _kernel_value(path: String, field: String) -> int:
	if OS.get_name() not in ["Android", "Linux"]:
		return 0
	var output := []
	if OS.execute("cat", [path], output) != 0 or output.is_empty():
		return 0
	for line: String in str(output[0]).split("\n"):
		if line.begins_with(field):
			return line.trim_prefix(field).strip_edges().to_int() * 1024
	return 0
