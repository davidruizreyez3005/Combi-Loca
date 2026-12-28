class_name MissionCard
extends Control
## How a mission ended: the pay, what it brought, and what comes next.

signal closed
signal retry_pressed


func setup(story: StoryGame, won: bool, pay: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("3a2447")
	box.border_color = UiStyle.YELLOW if won else UiStyle.PINK
	box.set_border_width_all(6)
	box.set_corner_radius_all(24)
	box.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_line(column, tr("STORY_CARD_WON" if won else "STORY_CARD_LOST"), 56, UiStyle.YELLOW if won else UiStyle.PINK)
	_line(column, StoryMenu.title_of(story.mission), 32)
	if won:
		if pay.care < 1.0:
			_line(column, tr("STORY_CARD_CARE" + pay.get("cargo", "")) % ceili(pay.care * 100.0), 26, UiStyle.TEAL.lightened(0.45))
		if story.trying:
			_line(column, tr("STORY_CARD_TRY"), 26, UiStyle.PINK.lightened(0.3))
		else:
			_line(column, tr("STORY_CARD_PAY") % FareHud.thousands(pay.money), 30, UiStyle.YELLOW)
		if pay.cost > 0:
			_line(column, tr("STORY_CARD_COST") % FareHud.thousands(pay.cost), 26, UiStyle.PINK.lightened(0.3))
		if pay.respeto > 0:
			_line(column, tr("STORY_CARD_RESPETO") % pay.respeto, 26, UiStyle.TEAL.lightened(0.45))
		if pay.gift != "":
			_line(column, tr("STORY_CARD_GIFT") % tr(VehicleSpec.load_id(pay.gift).name_key), 30, UiStyle.PINK.lightened(0.3))
		if story.mission.get("last", false):
			_line(column, tr("STORY_%s_CARD" % (story.mission.id as String).to_upper()), 25)
		for item: Dictionary in story.data.missions:
			if not story.trying and not item.id in SaveGame.story:
				var need := StoryMenu.need_text(story, item)
				_line(column, tr("STORY_CARD_UPCOMING") % StoryMenu.title_of(item) + ("" if need == "" else "\n" + need), 24)
				break
	else:
		_line(column, tr(story.reason), 30, UiStyle.YELLOW)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	if won:
		_button(row, "STORY_CARD_NEXT", UiStyle.PINK, closed.emit).grab_focus()
	else:
		_button(row, "STORY_CARD_RETRY", UiStyle.PINK, retry_pressed.emit).grab_focus()
		_button(row, "STORY_CARD_LATER", UiStyle.TEAL, closed.emit)


func _line(parent: Control, text: String, size: int, color := UiStyle.CREAM) -> void:
	var label := UiStyle.label(size, color)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 740
	parent.add_child(label)


func _button(parent: Control, key: String, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(30, color)
	button.text = tr(key)
	button.custom_minimum_size = Vector2(280, 72)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
