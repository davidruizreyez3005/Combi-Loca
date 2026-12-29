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
signal credits_pressed
signal day_pressed
signal story_pressed

## The text of the story button.
var story_text := func() -> String: return ""

var _title: Label
var _buttons := {}
var _heads := {}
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
	column.add_theme_constant_override("separation", 5)
	center.add_child(column)
	_title = UiStyle.label(42, UiStyle.YELLOW)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	var left := VBoxContainer.new()
	var middle := VBoxContainer.new()
	var right := VBoxContainer.new()
	for side: VBoxContainer in [left, middle, right]:
		side.add_theme_constant_override("separation", 8)
		row.add_child(side)
	for side: Array in [[left, "play"], [middle, "street"], [right, "settings"]]:
		var head := UiStyle.label(23, UiStyle.CREAM)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side[0].add_child(head)
		_heads[side[1]] = head
	var gold := UiStyle.YELLOW.darkened(0.25)
	_add(left, "resume", UiStyle.PINK, resume_pressed.emit)
	_add(left, "story", UiStyle.PINK, story_pressed.emit)
	_add(left, "city_map", gold, city_map_pressed.emit)
	_add(left, "garage", gold, garage_pressed.emit)
	_add(left, "places", gold, places_pressed.emit)
	_add(left, "radio", UiStyle.TEAL, Radio.turn_dial)
	_add(middle, "recover", UiStyle.PINK, recover_pressed.emit)
	_add(middle, "restart", UiStyle.PINK, restart_pressed.emit)
	_add(middle, "day", gold, func() -> void:
		day_pressed.emit()
		apply_settings())
	_add(middle, "weather", gold, func() -> void: GameSettings.weather = (GameSettings.weather + 1) % 3)
	_add(middle, "map", gold, map_pressed.emit)
	_add(middle, "models", gold, models_pressed.emit)
	_add(right, "language", UiStyle.TEAL, func() -> void:
		GameSettings.language = "en" if GameSettings.language == "es" else "es")
	_add(right, "steering", UiStyle.TEAL, func() -> void:
		GameSettings.steering = (GameSettings.steering + 1) % 3 as GameSettings.Steering)
	_add(right, "sound", UiStyle.TEAL, func() -> void: GameSettings.sound = not GameSettings.sound)
	_add(right, "vibration", UiStyle.TEAL, func() -> void:
		GameSettings.vibration = not GameSettings.vibration
		Buzz.now(80, 0.6))
	_add(right, "quality", UiStyle.TEAL, func() -> void:
		GameSettings.quality = (GameSettings.quality + 1) % 3 as GameSettings.Quality)
	_add(right, "stats", UiStyle.TEAL, func() -> void: GameSettings.show_stats = not GameSettings.show_stats)
	# Not for every day, so they are small and under the rest.
	var last := HBoxContainer.new()
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(last)
	last.add_theme_constant_override("separation", 18)
	_add(last, "test", UiStyle.INK.lightened(0.15), test_pressed.emit)
	_add(last, "credits", UiStyle.INK.lightened(0.15), credits_pressed.emit)
	_record = UiStyle.label(22, UiStyle.YELLOW)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_record)
	_info = UiStyle.label(18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 1140
	column.add_child(_info)
	# The license of the map data asks for this credit.
	_credit = UiStyle.label(16)
	_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credit.custom_minimum_size.x = 1140
	column.add_child(_credit)
	apply_settings()


func open() -> void:
	show()
	apply_settings()
	_info.text = DeviceReport.text().replace("\n", "   ")
	(_buttons.resume as Button).grab_focus()


func apply_settings() -> void:
	_title.text = tr("MENU_TITLE")
	for head: String in _heads:
		(_heads[head] as Label).text = tr("MENU_HEAD_" + head.to_upper())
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
		"credits": tr("MENU_CREDITS"),
		"story": story_text.call(),
		"day": tr("MENU_DAY") % tr(Calendar.name_key()),
		"weather": tr("MENU_WEATHER") % tr(["WEATHER_SOMETIMES", "WEATHER_RAIN", "WEATHER_DRY"][GameSettings.weather]),
		"map": tr("MENU_TO_CITY" if GameSettings.practice else "MENU_TO_PRACTICE"),
		"models": tr("MENU_MODELS"),
		"stats": tr("MENU_STATS") % (on if GameSettings.show_stats else off),
		"quality": tr("MENU_QUALITY") % tr(["QUALITY_LOW", "QUALITY_MEDIUM", "QUALITY_HIGH"][GameSettings.quality]),
		"steering": tr("MENU_STEERING") % tr(["STEER_PAD", "STEER_ARROWS", "STEER_TILT"][GameSettings.steering]),
		"sound": tr("MENU_SOUND") % (on if GameSettings.sound else off),
		"vibration": tr("MENU_VIBRATION") % (on if GameSettings.vibration else off),
		"radio": tr("MENU_RADIO") % (tr(Radio.name_key(GameSettings.station)).get_slice(" · ", 0) if GameSettings.radio else off),
		"language": tr("MENU_LANGUAGE"),
	}
	for key: String in texts:
		(_buttons[key] as Button).text = texts[key]
	_record.text = tr("MENU_RECORD") % [SaveGame.trips, SaveGame.best_trip, SaveGame.best_streak, SaveGame.best_combo]
	for key: String in ["places", "city_map", "test", "garage", "day", "story", "weather"]:
		(_buttons[key] as Button).visible = not GameSettings.practice
	if visible:
		_info.text = DeviceReport.text().replace("\n", "   ")


func _add(parent: Control, key: String, color: Color, action: Callable) -> void:
	var button := UiStyle.button(23, color)
	button.custom_minimum_size = Vector2(372, 52)
	button.pressed.connect(func() -> void:
		action.call()
		if key in ["stats", "quality", "steering", "sound", "radio", "language", "weather", "vibration"]:
			GameSettings.apply(get_tree())
			GameSettings.save_file())
	parent.add_child(button)
	_buttons[key] = button
