class_name OptionsMenu
extends Control
## Everything one can set, and the report about this phone.

signal closed
signal practice_pressed
signal models_pressed
signal test_pressed
signal day_pressed

var _title: Label
var _buttons := {}
var _heads := {}
var _info: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("settings")
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	_title = UiStyle.label(42, UiStyle.YELLOW)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	var sides := {}
	for key: String in ["drive", "picture", "city"]:
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 10)
		row.add_child(side)
		sides[key] = side
		var head := UiStyle.label(24, UiStyle.CREAM)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(head)
		_heads[key] = head
	var gold := UiStyle.YELLOW.darkened(0.25)
	_add(sides.drive, "language", UiStyle.TEAL, func() -> void:
		GameSettings.language = "en" if GameSettings.language == "es" else "es")
	_add(sides.drive, "steering", UiStyle.TEAL, func() -> void:
		GameSettings.steering = (GameSettings.steering + 1) % 3 as GameSettings.Steering)
	_add(sides.drive, "minimap", UiStyle.TEAL, func() -> void: GameSettings.minimap = not GameSettings.minimap)
	_add(sides.drive, "vibration", UiStyle.TEAL, func() -> void:
		GameSettings.vibration = not GameSettings.vibration
		Buzz.now(80, 0.6))
	_add(sides.picture, "sound", UiStyle.TEAL, func() -> void: GameSettings.sound = not GameSettings.sound)
	_add(sides.picture, "radio", UiStyle.TEAL, Radio.turn_dial)
	_add(sides.picture, "quality", UiStyle.TEAL, func() -> void:
		GameSettings.quality = (GameSettings.quality + 1) % 3 as GameSettings.Quality)
	_add(sides.picture, "stats", UiStyle.TEAL, func() -> void: GameSettings.show_stats = not GameSettings.show_stats)
	_add(sides.city, "day", gold, day_pressed.emit)
	_add(sides.city, "weather", gold, func() -> void: GameSettings.weather = (GameSettings.weather + 1) % 3)
	_add(sides.city, "map", gold, practice_pressed.emit)
	_add(sides.city, "models", gold, models_pressed.emit)
	var last := HBoxContainer.new()
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	last.add_theme_constant_override("separation", 18)
	column.add_child(last)
	_add(last, "test", UiStyle.INK.lightened(0.15), test_pressed.emit)
	_add(last, "back", UiStyle.PINK, closed.emit)
	_info = UiStyle.label(18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 1140
	column.add_child(_info)
	apply_settings()
	(_buttons.back as Button).grab_focus()


func apply_settings() -> void:
	_title.text = tr("OPTIONS_TITLE")
	for head: String in _heads:
		(_heads[head] as Label).text = tr("OPTIONS_" + head.to_upper())
	var on := tr("ON")
	var off := tr("OFF")
	var texts := {
		"language": tr("MENU_LANGUAGE"),
		"steering": tr("MENU_STEERING") % tr(["STEER_PAD", "STEER_ARROWS", "STEER_TILT"][GameSettings.steering]),
		"minimap": tr("MENU_MINIMAP") % (on if GameSettings.minimap else off),
		"vibration": tr("MENU_VIBRATION") % (on if GameSettings.vibration else off),
		"sound": tr("MENU_SOUND") % (on if GameSettings.sound else off),
		"radio": tr("MENU_RADIO") % (tr(Radio.name_key(GameSettings.station)).get_slice(" · ", 0) if GameSettings.radio else off),
		"quality": tr("MENU_QUALITY") % tr(["QUALITY_LOW", "QUALITY_MEDIUM", "QUALITY_HIGH"][GameSettings.quality]),
		"stats": tr("MENU_STATS") % (on if GameSettings.show_stats else off),
		"day": tr("MENU_DAY") % tr(Calendar.name_key()),
		"weather": tr("MENU_WEATHER") % tr(["WEATHER_SOMETIMES", "WEATHER_RAIN", "WEATHER_DRY"][GameSettings.weather]),
		"map": tr("MENU_TO_CITY" if GameSettings.practice else "MENU_TO_PRACTICE"),
		"models": tr("MENU_MODELS"),
		"test": tr("MENU_TEST"),
		"back": tr("OPTIONS_BACK"),
	}
	for key: String in texts:
		(_buttons[key] as Button).text = texts[key]
	for key: String in ["test", "day", "weather", "minimap"]:
		(_buttons[key] as Button).visible = not GameSettings.practice
	_info.text = DeviceReport.text().replace("\n", "   ")


func _add(parent: Control, key: String, color: Color, action: Callable) -> void:
	var button := UiStyle.button(23, color)
	button.custom_minimum_size = Vector2(372, 58)
	button.pressed.connect(func() -> void:
		action.call()
		# These open something else.
		if key not in ["back", "map", "models", "test"]:
			GameSettings.apply(get_tree())
			GameSettings.save_file())
	parent.add_child(button)
	_buttons[key] = button
