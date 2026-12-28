class_name PauseMenu
extends Control
## Pause screen with settings and the phone report.

signal resume_pressed
signal recover_pressed
signal restart_pressed
signal map_pressed
signal places_pressed
signal models_pressed
signal city_map_pressed
signal test_pressed
signal garage_pressed
signal day_pressed

var _title: Label
var _buttons := {}
var _record: Label
var _info: Label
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
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)
	_title = UiStyle.label(48, UiStyle.YELLOW)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	column.add_child(row)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for side: VBoxContainer in [left, right]:
		side.add_theme_constant_override("separation", 7)
		row.add_child(side)
	_add(left, "resume", UiStyle.PINK, resume_pressed.emit)
	_add(left, "city_map", UiStyle.YELLOW.darkened(0.25), city_map_pressed.emit)
	_add(left, "garage", UiStyle.YELLOW.darkened(0.25), garage_pressed.emit)
	_add(left, "recover", UiStyle.TEAL, recover_pressed.emit)
	_add(left, "restart", UiStyle.TEAL, restart_pressed.emit)
	_add(left, "places", UiStyle.YELLOW.darkened(0.25), places_pressed.emit)
	_add(left, "map", UiStyle.PINK, map_pressed.emit)
	_add(left, "models", UiStyle.PINK, models_pressed.emit)
	_add(right, "day", UiStyle.YELLOW.darkened(0.25), func() -> void:
		day_pressed.emit()
		apply_settings())
	_add(right, "stats", UiStyle.TEAL, func() -> void: GameSettings.show_stats = not GameSettings.show_stats)
	_add(right, "quality", UiStyle.TEAL, func() -> void:
		GameSettings.quality = (GameSettings.quality + 1) % 3 as GameSettings.Quality)
	_add(right, "steering", UiStyle.TEAL, func() -> void:
		GameSettings.steering = (GameSettings.steering + 1) % 3 as GameSettings.Steering)
	_add(right, "sound", UiStyle.TEAL, func() -> void: GameSettings.sound = not GameSettings.sound)
	_add(right, "radio", UiStyle.TEAL, func() -> void: GameSettings.radio = not GameSettings.radio)
	_add(right, "language", UiStyle.TEAL, func() -> void:
		GameSettings.language = "en" if GameSettings.language == "es" else "es")
	_add(right, "test", UiStyle.PINK, test_pressed.emit)
	_record = UiStyle.label(22, UiStyle.YELLOW)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_record)
	_info = UiStyle.label(18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 868
	column.add_child(_info)
	# The license of the map data asks for this credit.
	_credit = UiStyle.label(16)
	_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credit.custom_minimum_size.x = 868
	column.add_child(_credit)
	apply_settings()


func open() -> void:
	show()
	apply_settings()
	_info.text = DeviceReport.text().replace("\n", "   ")
	(_buttons.resume as Button).grab_focus()


func apply_settings() -> void:
	_title.text = tr("MENU_TITLE")
	_credit.text = tr("CREDIT_MAP")
	var on := tr("ON")
	var off := tr("OFF")
	var texts := {
		"resume": tr("MENU_RESUME"),
		"recover": tr("MENU_RECOVER"),
		"restart": tr("MENU_RESTART"),
		"places": tr("MENU_PLACES"),
		"city_map": tr("MENU_CITY_MAP"),
		"test": tr("MENU_TEST"),
		"garage": tr("MENU_GARAGE"),
		"day": tr("MENU_DAY") % tr(Calendar.name_key()),
		"map": tr("MENU_TO_CITY" if GameSettings.practice else "MENU_TO_PRACTICE"),
		"models": tr("MENU_MODELS"),
		"stats": tr("MENU_STATS") % (on if GameSettings.show_stats else off),
		"quality": tr("MENU_QUALITY") % tr(["QUALITY_LOW", "QUALITY_MEDIUM", "QUALITY_HIGH"][GameSettings.quality]),
		"steering": tr("MENU_STEERING") % tr(["STEER_PAD", "STEER_ARROWS", "STEER_TILT"][GameSettings.steering]),
		"sound": tr("MENU_SOUND") % (on if GameSettings.sound else off),
		"radio": tr("MENU_RADIO") % (on if GameSettings.radio else off),
		"language": tr("MENU_LANGUAGE"),
	}
	for key: String in texts:
		(_buttons[key] as Button).text = texts[key]
	_record.text = tr("MENU_RECORD") % [SaveGame.trips, SaveGame.best_trip, SaveGame.best_streak, SaveGame.best_combo]
	for key: String in ["places", "city_map", "test", "garage", "day"]:
		(_buttons[key] as Button).visible = not GameSettings.practice
	if visible:
		_info.text = DeviceReport.text().replace("\n", "   ")


func _add(parent: Control, key: String, color: Color, action: Callable) -> void:
	var button := UiStyle.button(26, color)
	button.custom_minimum_size = Vector2(420, 48)
	button.pressed.connect(func() -> void:
		action.call()
		if key in ["stats", "quality", "steering", "sound", "radio", "language"]:
			GameSettings.apply(get_tree())
			GameSettings.save_file())
	parent.add_child(button)
	_buttons[key] = button
