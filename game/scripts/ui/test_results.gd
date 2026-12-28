class_name TestResults
extends Control
## The numbers of the phone test in one table, for a screenshot.

signal closed

const COLUMNS := ["TEST_PLACE", "TEST_FPS", "TEST_SLOW", "TEST_MS", "TEST_DRAWS", "TEST_TRIANGLES", "TEST_MEMORY", "TEST_LOAD", "TEST_STREET"]


func setup(results: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	_text(column, tr("TEST_TITLE"), 42, UiStyle.YELLOW)
	var grid := GridContainer.new()
	grid.columns = COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for key: String in COLUMNS:
		_text(grid, tr(key), 19, UiStyle.TEAL.lightened(0.4))
	for result: Dictionary in results:
		var fps := roundi(result.fps)
		_text(grid, result.place + (" (%s)" % tr("TEST_TURBO") if result.turbo else ""), 22)
		_text(grid, str(fps), 26, UiStyle.TEAL.lightened(0.3) if fps >= 45 else UiStyle.YELLOW if fps >= 30 else UiStyle.PINK)
		_text(grid, str(roundi(result.slow)), 22)
		_text(grid, "%.1f / %.1f / %.1f" % [result.physics, result.logic, result.drawing], 22)
		_text(grid, str(result.draws), 22)
		_text(grid, tr("TEST_THOUSAND") % (result.triangles / 1000), 22)
		_text(grid, "%d MB" % result.memory, 22)
		_text(grid, "%.1f s" % (result.load / 1000.0), 22)
		_text(grid, "%d m" % roundi(result.street), 22)
	var info := _text(column, DeviceReport.text().replace("\n", "   ") + "   3D: %d%%" % roundi(GameSettings.resolution() * 100.0), 18)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 1000
	_text(column, tr("TEST_PLEASE"), 24, UiStyle.YELLOW)
	var back := UiStyle.button(28, UiStyle.PINK)
	back.text = tr("MAP_BACK")
	back.custom_minimum_size = Vector2(300, 60)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(closed.emit)
	column.add_child(back)
	back.grab_focus()


func _text(parent: Control, text: String, letters: int, color := UiStyle.CREAM) -> Label:
	var label := UiStyle.label(letters, color)
	label.text = text
	parent.add_child(label)
	return label
