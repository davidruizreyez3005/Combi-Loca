class_name StoryMenu
extends Control
## The chapters of every act: what happened, what comes next, and what is still missing for it.

## Go to the person who gives this mission.
signal chosen(id: String)
## Play a mission that is not open yet, without saving. Only in test builds.
signal tried(id: String)
signal quit_pressed
signal closed

var picked := ""

var _story: StoryGame
var _buttons := {}
var _tabs: Array[Button] = []
var _act_about: Label
var _list: VBoxContainer
var _title: Label
var _about: Label
var _need: Label
var _reward: Label
var _go: Button


func setup(story: StoryGame) -> void:
	_story = story
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	column.add_child(tabs)
	for number: int in story.data.acts.size():
		var tab := _button(tabs, UiStyle.TEAL, show_act.bind(number))
		tab.text = tr(story.data.acts[number].title)
		_tabs.append(tab)
	_act_about = _text(20, 1130, "")
	_act_about.custom_minimum_size.y = 54
	column.add_child(_act_about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	column.add_child(row)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.y = 426
	_list.add_theme_constant_override("separation", 8)
	row.add_child(_list)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 690
	right.add_theme_constant_override("separation", 14)
	row.add_child(right)
	_title = UiStyle.label(36, UiStyle.YELLOW)
	right.add_child(_title)
	_about = _text(23, 690, "")
	_about.custom_minimum_size.y = 96
	right.add_child(_about)
	_reward = UiStyle.label(22, UiStyle.TEAL.lightened(0.45))
	right.add_child(_reward)
	_need = _text(22, 690, "")
	_need.add_theme_color_override("font_color", UiStyle.PINK.lightened(0.3))
	_need.custom_minimum_size.y = 58
	right.add_child(_need)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	right.add_child(actions)
	_go = _button(actions, UiStyle.PINK, _act)
	var leave := _button(actions, UiStyle.TEAL, closed.emit)
	leave.text = tr("PLACES_BACK")
	leave.grab_focus()
	# The act where the player is, or the last one when all is done.
	var now: Dictionary = story.mission if story.is_active() else story.next
	show_act(now.get("act", story.data.acts.size() - 1))


## The missions of one act on the left side.
func show_act(number: int) -> void:
	var act: Dictionary = _story.data.acts[number]
	_act_about.text = tr(act.about)
	for i in _tabs.size():
		_tabs[i].modulate.a = 1.0 if i == number else 0.5
	for button: Button in _buttons.values():
		button.queue_free()
	_buttons.clear()
	var wanted: String = act.missions[0].id
	for item: Dictionary in act.missions:
		var now: Dictionary = _story.mission if _story.is_active() else _story.next
		if item.id == now.get("id", ""):
			wanted = item.id
		var color := UiStyle.TEAL if item.id in SaveGame.story else UiStyle.PINK if item.id == _story.next.get("id", "") else Color("5d4a69")
		var button := _button(_list, color, pick.bind(item.id))
		button.text = "%d. %s" % [_buttons.size() + 1, title_of(item)]
		_buttons[item.id] = button
	pick(wanted)


static func title_of(item: Dictionary) -> String:
	return TranslationServer.translate("STORY_%s_TITLE" % (item.id as String).to_upper())


## What the player still needs, in words, or an empty text.
static func need_text(story: StoryGame, item: Dictionary) -> String:
	var missing := story.missing(item)
	var parts := PackedStringArray()
	if missing[0] > 0:
		parts.append(TranslationServer.translate("STORY_NEED_STARS") % missing[0])
	if missing[1] > 0:
		parts.append(TranslationServer.translate("STORY_NEED_MONEY") % FareHud.thousands(missing[1]))
	return "" if parts.is_empty() else TranslationServer.translate("STORY_NEED") % " + ".join(parts)


func pick(id: String) -> void:
	picked = id
	var item := _story.find(id)
	var done := id in SaveGame.story
	_title.text = title_of(item)
	_about.text = tr("STORY_%s_ABOUT" % id.to_upper())
	_reward.text = tr("STORY_REWARD") % [FareHud.thousands(int(item.pay)), tr(VehicleSpec.load_id(item.vehicle).name_key)]
	if _story.is_active():
		_go.text = tr("STORY_QUIT")
		_go.visible = _story.mission.id == id
		_need.text = ""
		return
	_go.text = tr("STORY_AGAIN" if done else "STORY_GO")
	var may_try := not _story.is_open(item) and BuildInfo.is_test()
	_go.visible = _story.is_open(item) or may_try
	if may_try:
		_go.text = tr("STORY_TRY")
	if done:
		_need.text = ""
	elif id != _story.next.get("id", ""):
		_need.text = tr("STORY_LOCKED")
	else:
		var need := need_text(_story, item)
		_need.text = need if need != "" else tr("STORY_FREE")
	if may_try:
		_need.text += "\n" + tr("STORY_TRY_NOTE")


func _act() -> void:
	if _story.is_active():
		quit_pressed.emit()
	elif not _story.is_open(_story.find(picked)):
		tried.emit(picked)
	else:
		chosen.emit(picked)


func _text(size: int, wide: float, text: String) -> Label:
	var label := UiStyle.label(size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = wide
	label.text = text
	return label


func _button(parent: Control, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(23, color)
	button.custom_minimum_size = Vector2(330, 54)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
