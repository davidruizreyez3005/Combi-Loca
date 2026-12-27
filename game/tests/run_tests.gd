extends SceneTree
## Headless test runner. Run it with tools/build/run_tests.sh, which also fails
## the build on script errors that would not change the exit code.

const STRINGS := "res://data/i18n/strings.csv"
const PRESETS := "res://export_presets.cfg"

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_project_settings()
	_test_translations()
	_test_presets()
	_test_build_info()
	await _test_boot_scene()
	if _failures == 0:
		print("ALL TESTS PASSED (%d checks)" % _checks)
	else:
		printerr("%d of %d checks failed" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


func _test_project_settings() -> void:
	var version := Engine.get_version_info()
	_check(version.major == 4 and version.minor == 8, "engine is Godot 4.8")
	_check(version.status == "stable", "engine is a stable release")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "mobile",
			"Mobile renderer on phones")
	_check(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3") == true,
			"Compatibility fallback is on")
	_check(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc") == true,
			"ETC2/ASTC textures are imported")


func _test_translations() -> void:
	var file := FileAccess.open(STRINGS, FileAccess.READ)
	_check(file != null, "strings.csv opens")
	if file == null:
		return
	var header := file.get_csv_line()
	_check(header == PackedStringArray(["keys", "es", "en"]), "strings.csv header")
	var seen := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		_check(row.size() == 3, "row has 3 columns: " + ",".join(row))
		if row.size() != 3:
			continue
		var key := row[0]
		_check(not seen.has(key), "unique key " + key)
		seen[key] = true
		_check(not row[1].is_empty() and not row[2].is_empty(), "both languages for " + key)
		_check(row[1].count("%") == row[2].count("%"), "same placeholders in " + key)
		for column in [1, 2]:
			TranslationServer.set_locale(header[column])
			_check(str(TranslationServer.translate(key)) == row[column],
					"%s is loaded in %s" % [key, header[column]])


func _test_presets() -> void:
	var config := ConfigFile.new()
	_check(config.load(PRESETS) == OK, "export_presets.cfg loads")
	for section in config.get_sections():
		if not section.ends_with(".options"):
			continue
		_check(config.get_value(section, "architectures/arm64-v8a") == true, section + " builds arm64")
		for kind in ["debug", "release"]:
			for field in ["", "_user", "_password"]:
				_check(str(config.get_value(section, "keystore/" + kind + field, "")).is_empty(),
						"%s has no committed keystore/%s%s" % [section, kind, field])


func _test_build_info() -> void:
	var info := BuildInfo.read()
	_check(info.has_all(["version", "code", "commit", "date"]), "build info is complete")
	_check(not BuildInfo.label().is_empty(), "build label has text")


func _test_boot_scene() -> void:
	var packed := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		return
	var boot := packed.instantiate()
	root.add_child(boot)
	await process_frame
	var title: Label = boot.get_node("%Title")
	var tagline: Label = boot.get_node("%Tagline")
	var button: Button = boot.get_node("%Language")
	_check(title.text == "NEZA: Puro Barrio", "title is shown")
	_check(not (boot.get_node("%Info") as Label).text.contains("-"), "no invalid numbers in the device report")
	var spanish := tagline.text
	button.pressed.emit()
	_check(tagline.text != spanish, "language button changes the text")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	boot._input(touch)
	_check((boot.get_node("%Taps") as Label).text.ends_with("1"), "a tap is counted")
	boot.queue_free()
	await process_frame
