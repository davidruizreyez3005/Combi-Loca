class_name GarageMenu
extends Control
## The five vehicles: from the bicitaxi to the microbús. Buying needs pesos and stars of respeto.
## Any of them can be tried for a while for free.

signal chosen(id: String, trial: bool)
signal closed

const BARS := ["GARAGE_SPEED", "GARAGE_START", "GARAGE_TURN", "GARAGE_PAY"]

var picked := ""

var _respeto: Respeto
var _driving := ""
var _specs := {}
var _buttons := {}
var _name: Label
var _about: Label
var _need: Label
var _money: Label
var _bars: Array[ColorRect] = []
var _main_button: Button
var _try_button: Button
var _table := Node3D.new()


func setup(respeto: Respeto, driving: String) -> void:
	_respeto = respeto
	_driving = driving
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
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := UiStyle.label(46, UiStyle.YELLOW)
	title.text = tr("GARAGE_TITLE")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_money = UiStyle.label(30)
	head.add_child(_money)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	column.add_child(row)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	row.add_child(list)
	for id: String in VehicleSpec.IDS:
		_specs[id] = VehicleSpec.load_id(id)
		_buttons[id] = _button(list, UiStyle.TEAL, pick.bind(id))
	var leave := _button(list, UiStyle.PINK, closed.emit)
	leave.text = tr("PLACES_BACK")
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = 720
	row.add_child(right)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	right.add_child(top)
	top.add_child(_stage())
	var bars := VBoxContainer.new()
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(bars)
	for key: String in BARS:
		var label := UiStyle.label(20)
		label.text = tr(key)
		bars.add_child(label)
		var back := ColorRect.new()
		back.color = Color("4b3458")
		back.custom_minimum_size = Vector2(290, 16)
		bars.add_child(back)
		var bar := ColorRect.new()
		bar.color = UiStyle.YELLOW
		back.add_child(bar)
		_bars.append(bar)
	_name = UiStyle.label(34, UiStyle.YELLOW)
	right.add_child(_name)
	_about = UiStyle.label(21)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(720, 58)
	right.add_child(_about)
	_need = UiStyle.label(23, UiStyle.TEAL.lightened(0.45))
	right.add_child(_need)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	right.add_child(actions)
	_main_button = _button(actions, UiStyle.PINK, _act)
	_try_button = _button(actions, UiStyle.YELLOW.darkened(0.25), func() -> void: chosen.emit(picked, true))
	_try_button.text = tr("GARAGE_TRY")
	pick(driving)
	(_buttons[driving] as Button).grab_focus()


func _button(parent: Control, color: Color, action: Callable) -> Button:
	var button := UiStyle.button(25, color)
	button.custom_minimum_size = Vector2(340, 62)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## A little room of its own for the model, on a turntable.
func _stage() -> Control:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(400, 270)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = Vector2i(400, 270)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	frame.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 26
	# First from the front and the side.
	_table.rotation.y = 2.5
	camera.look_at_from_position(Vector3(0, 2.6, 8.4), Vector3(0, 1.15, 0))
	view.add_child(camera)
	view.add_child(_table)
	return frame


func pick(id: String) -> void:
	picked = id
	var spec: VehicleSpec = _specs[id]
	for old in _table.get_children():
		_table.remove_child(old)
		old.queue_free()
	var body := VehicleModels.player_body(spec.model).to_node(Toon.paint())
	var size := 6.1 / maxf(body.get_aabb().size.length(), 4.2)
	for i in (VehicleModels.WHEELS[spec.model] as Array).size():
		var place: Array = VehicleModels.WHEELS[spec.model][i]
		var wheel := VehicleModels.wheel_of(spec.model, i).to_node(Toon.world())
		wheel.position = Vector3(place[0], place[2], place[1])
		body.add_child(wheel)
	body.scale = Vector3.ONE * size
	_table.add_child(body)
	_refresh()


func _refresh() -> void:
	var stars := _respeto.stars()
	_money.text = tr("GARAGE_MONEY") % [FareHud.thousands(SaveGame.money), stars]
	for id: String in _buttons:
		var owned := id in SaveGame.garage
		var button: Button = _buttons[id]
		button.text = tr((_specs[id] as VehicleSpec).name_key) + ("  ·  " + tr("GARAGE_NOW") if id == _driving else "")
		button.modulate = Color.WHITE if owned else Color(0.72, 0.68, 0.78)
	var spec: VehicleSpec = _specs[picked]
	var mine := picked in SaveGame.garage
	_name.text = tr(spec.name_key)
	_about.text = tr("GARAGE_" + picked.to_upper())
	_need.text = tr("GARAGE_MINE") if mine else tr("GARAGE_NEED") % [FareHud.thousands(spec.price), spec.stars]
	_main_button.text = tr("GARAGE_DRIVE" if mine else "GARAGE_BUY")
	_main_button.disabled = not mine and not can_buy(spec)
	_main_button.modulate.a = 0.7 if _main_button.disabled else 1.0
	_try_button.visible = not mine
	var values := [spec.max_speed / 36.0, spec.acceleration / 8.0, 3.0 / spec.turn_radius, spec.pay / 2.2]
	for i in _bars.size():
		_bars[i].size = Vector2(290.0 * clampf(values[i], 0.05, 1.0), 16)


func can_buy(spec: VehicleSpec) -> bool:
	return SaveGame.money >= spec.price and _respeto.stars() >= spec.stars


func _act() -> void:
	var spec: VehicleSpec = _specs[picked]
	if not picked in SaveGame.garage:
		if not can_buy(spec):
			return
		SaveGame.money -= spec.price
		SaveGame.garage.append(picked)
	chosen.emit(picked, false)


func _process(delta: float) -> void:
	_table.rotation.y += delta * 0.7
