class_name PlacesMenu
extends Control
## The landmarks and their postcards. A place that the player has visited tells its fact. One can
## also jump there, which helps testing.

signal chosen(place: Dictionary)
signal closed

const COLUMNS := 4

var picked := {}

var _buttons := {}
var _fact: Label
var _go: Button


func setup(places: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	var title := UiStyle.label(42, UiStyle.YELLOW)
	title.text = tr("PLACES_TITLE") % [SaveGame.postcards.size(), places.size()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 9)
	column.add_child(grid)
	for place: Dictionary in places:
		var won: bool = place.id in SaveGame.postcards
		_buttons[place.id] = _add(grid, tr("MODEL_" + (place.id as String).to_upper()), UiStyle.TEAL if won else Color("5d4a69"), pick.bind(place))
	_fact = UiStyle.label(22)
	_fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fact.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fact.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fact.custom_minimum_size = Vector2(1150, 92)
	column.add_child(_fact)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	_go = _add(row, tr("MAP_GO"), UiStyle.YELLOW.darkened(0.25), func() -> void: chosen.emit(picked))
	var back := _add(row, tr("PLACES_BACK"), UiStyle.PINK, closed.emit)
	back.grab_focus()
	pick({})


func pick(place: Dictionary) -> void:
	picked = place
	_go.visible = not place.is_empty()
	if place.is_empty():
		_fact.text = tr("PLACES_HINT")
	elif place.id in SaveGame.postcards:
		_fact.text = tr("POSTCARD_" + (place.id as String).to_upper())
	else:
		_fact.text = tr("PLACES_LOCKED")


func _add(parent: Control, text: String, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(19, color)
	button.custom_minimum_size = Vector2(285, 56)
	button.text = text
	button.clip_text = true
	button.pressed.connect(action)
	parent.add_child(button)
	return button
