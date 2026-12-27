class_name PlacesMenu
extends Control
## A list of landmarks to jump to. The city is 15 km long, so this helps testing.

signal chosen(place: Dictionary)
signal closed

const COLUMNS := 3


func setup(places: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)
	var title := UiStyle.label(48, UiStyle.YELLOW)
	title.text = tr("PLACES_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)
	for place: Dictionary in places:
		_add(grid, tr("MODEL_" + (place.id as String).to_upper()), UiStyle.TEAL, chosen.emit.bind(place))
	var back := _add(grid, tr("PLACES_BACK"), UiStyle.PINK, closed.emit)
	back.grab_focus()


func _add(grid: Control, text: String, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(22, color)
	button.custom_minimum_size = Vector2(370, 70)
	button.text = text
	button.pressed.connect(action)
	grid.add_child(button)
	return button
