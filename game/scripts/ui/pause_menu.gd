class_name PauseMenu
extends Control
## The menu during the game.

signal resume_pressed
signal recover_pressed
signal restart_pressed
signal places_pressed
signal city_map_pressed
signal garage_pressed
signal story_pressed
signal options_pressed
signal title_pressed

## The text of the story button.
var story_text := func() -> String: return ""
## Returns false during a mission, which brings its own vehicle.
var has_garage := func() -> bool: return true
## Returns false where one cannot leave to the main menu, for example on the stage.
var can_leave := func() -> bool: return true

var _title: Label
var _buttons := {}
var _heads := {}
var _record: Label
var _credit: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("settings")
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	_title = UiStyle.label(48, UiStyle.YELLOW)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for side: Array in [[left, "play"], [right, "street"]]:
		side[0].add_theme_constant_override("separation", 10)
		row.add_child(side[0])
		var head := UiStyle.label(24, UiStyle.CREAM)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side[0].add_child(head)
		_heads[side[1]] = head
	var gold := UiStyle.YELLOW.darkened(0.25)
	_add(left, "resume", UiStyle.PINK, resume_pressed.emit)
	_add(left, "story", gold, story_pressed.emit)
	_add(left, "city_map", gold, city_map_pressed.emit)
	_add(left, "garage", gold, garage_pressed.emit)
	_add(left, "places", gold, places_pressed.emit)
	_add(right, "recover", UiStyle.PINK, recover_pressed.emit)
	_add(right, "restart", UiStyle.PINK, restart_pressed.emit)
	_add(right, "radio", UiStyle.TEAL, func() -> void:
		Radio.turn_dial()
		GameSettings.apply(get_tree())
		GameSettings.save_file())
	_add(right, "options", UiStyle.TEAL, options_pressed.emit)
	_add(right, "title", UiStyle.INK.lightened(0.15), title_pressed.emit)
	_record = UiStyle.label(22, UiStyle.YELLOW)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_record)
	# The license of the map data asks for this credit.
	_credit = UiStyle.label(16)
	_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credit.custom_minimum_size.x = 900
	column.add_child(_credit)
	apply_settings()


func open() -> void:
	show()
	apply_settings()
	(_buttons.resume as Button).grab_focus()


func apply_settings() -> void:
	_title.text = tr("MENU_TITLE")
	for head: String in _heads:
		(_heads[head] as Label).text = tr("MENU_HEAD_" + head.to_upper())
	_credit.text = tr("CREDIT_MAP")
	var texts := {
		"resume": tr("MENU_RESUME"),
		"recover": tr("MENU_RECOVER"),
		"restart": tr("MENU_RESTART"),
		"places": tr("MENU_PLACES"),
		"city_map": tr("MENU_CITY_MAP"),
		"garage": tr("MENU_GARAGE"),
		"story": story_text.call(),
		"radio": tr("MENU_RADIO") % (tr(Radio.name_key(GameSettings.station)).get_slice(" · ", 0) if GameSettings.radio else tr("OFF")),
		"options": tr("OPTIONS_TITLE"),
		"title": tr("MENU_TO_TITLE"),
	}
	for key: String in texts:
		(_buttons[key] as Button).text = texts[key]
	_record.text = tr("MENU_RECORD") % [SaveGame.trips, SaveGame.best_trip, SaveGame.best_streak, SaveGame.best_combo]
	for key: String in ["places", "city_map", "garage", "story"]:
		(_buttons[key] as Button).visible = not GameSettings.practice
	(_buttons.garage as Button).disabled = not has_garage.call()
	(_buttons.title as Button).visible = not GameSettings.practice and can_leave.call()


func _add(parent: Control, key: String, color: Color, action: Callable) -> void:
	var button := UiStyle.button(25, color)
	button.custom_minimum_size = Vector2(460, 62)
	button.pressed.connect(action)
	parent.add_child(button)
	_buttons[key] = button
