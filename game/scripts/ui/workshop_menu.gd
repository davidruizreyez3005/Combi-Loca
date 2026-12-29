class_name WorkshopMenu
extends Control
## The workshop: parts for the vehicle and for El Sonido. The colonia where the player stands
## decides about the price, and about whether anybody opens at all.

signal bought
signal closed

var _respeto: Respeto
var _vehicle := ""
var _colonia := -1
var _money: Label
var _mood: Label
var _stage: Turntable
var _rows := {}


class Row:
	var title: Label
	var about: Label
	var pips: Label
	var button: Button


func setup(respeto: Respeto, vehicle: String) -> void:
	_respeto = respeto
	_vehicle = vehicle
	_colonia = respeto.here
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
	var title := UiStyle.label(44, UiStyle.YELLOW)
	title.text = tr("WORKSHOP_TITLE")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_money = UiStyle.label(30)
	head.add_child(_money)
	_mood = UiStyle.label(22)
	_mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mood.custom_minimum_size = Vector2(1160, 30)
	column.add_child(_mood)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	_stage = Turntable.new(Vector2i(380, 300))
	_stage.show_back()
	left.add_child(_stage)
	var leave := UiStyle.button(25, UiStyle.PINK)
	leave.text = tr("PLACES_BACK")
	leave.custom_minimum_size = Vector2(340, 62)
	leave.pressed.connect(closed.emit)
	left.add_child(leave)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	row.add_child(list)
	for item: Dictionary in Workshop.parts():
		_rows[item.id] = _add(list, item)
	_refresh()
	leave.grab_focus()


func _add(list: Control, item: Dictionary) -> Row:
	var out := Row.new()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	list.add_child(line)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 510
	words.add_theme_constant_override("separation", 0)
	line.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	words.add_child(top)
	out.title = UiStyle.label(27, UiStyle.YELLOW)
	top.add_child(out.title)
	out.pips = UiStyle.label(27, UiStyle.TEAL.lightened(0.45))
	top.add_child(out.pips)
	out.about = UiStyle.label(18)
	out.about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.about.custom_minimum_size = Vector2(510, 46)
	words.add_child(out.about)
	out.button = UiStyle.button(25, UiStyle.TEAL if item.vehicle else UiStyle.YELLOW.darkened(0.25))
	out.button.custom_minimum_size = Vector2(220, 66)
	out.button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.button.pressed.connect(buy.bind(item.id))
	line.add_child(out.button)
	return out


func is_closed() -> bool:
	return _respeto.mood(_colonia) == Respeto.Mood.CLOSED


func buy(id: String) -> void:
	if is_closed() or not Workshop.buy(id, _vehicle, _respeto.price_factor(_colonia)):
		return
	bought.emit()
	_refresh()


func _refresh() -> void:
	_money.text = "$ " + FareHud.thousands(SaveGame.money)
	var factor := _respeto.price_factor(_colonia)
	var place: String = _respeto.colonias.all[_colonia].name if _colonia >= 0 else "Neza"
	var percent := roundi(absf(1.0 - factor) * 100.0)
	_mood.add_theme_color_override("font_color", UiStyle.PINK.lightened(0.3) if factor > 1.0 or is_closed() else UiStyle.TEAL.lightened(0.45))
	if is_closed():
		_mood.text = tr("WORKSHOP_CLOSED") % [place, _respeto.trips_to_open(_colonia)]
	elif factor > 1.0:
		_mood.text = tr("WORKSHOP_UPSET") % [place, percent]
	elif factor < 1.0:
		_mood.text = tr("WORKSHOP_DISCOUNT") % [place, percent]
	else:
		_mood.text = tr("WORKSHOP_PLAIN") % place
	_stage.show_vehicle(VehicleSpec.load_id(_vehicle).model, Workshop.level("bafles"))
	for id: String in _rows:
		var row: Row = _rows[id]
		var name := "WORKSHOP_" + id.to_upper()
		# The bicycle has a chain where the others have an engine.
		if id == "motor" and _vehicle == "bicitaxi":
			name = "WORKSHOP_CADENA"
		row.title.text = tr(name)
		row.about.text = tr(name + "_ABOUT")
		var level := Workshop.level(id, _vehicle)
		row.pips.text = "%d/%d" % [level, Workshop.LEVELS]
		var cost := Workshop.price(id, _vehicle, factor)
		row.button.text = tr("WORKSHOP_FULL") if cost < 0 else "$ " + FareHud.thousands(cost)
		row.button.disabled = cost < 0 or SaveGame.money < cost or is_closed()
		row.button.modulate.a = 0.7 if row.button.disabled else 1.0
