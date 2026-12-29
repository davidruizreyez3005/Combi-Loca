class_name CreditsScreen
extends Control
## Who made what, and the licenses that ask to be shown. The text about the game is in the text
## file; the part about Godot comes from the engine itself, so it is always the right one.

signal closed

const SPEED := 46.0
const LINES := ["GAME", "MAP", "INEGI", "CITY", "MUSIC", "VOICES", "FONTS", "PARODY", "THANKS"]

var _scroll := ScrollContainer.new()
var _at := 0.0
## The text moves by itself until somebody touches it.
var _moves := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = 230
	_scroll.offset_right = -230
	_scroll.offset_top = 20
	_scroll.offset_bottom = -20
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_theme_constant_override("separation", 12)
	_scroll.add_child(column)
	_write(column, "NEZA: Puro Barrio", 60, UiStyle.YELLOW)
	_write(column, BuildInfo.label(), 22, UiStyle.CREAM)
	for line: String in LINES:
		_write(column, tr("CREDITS_" + line), 30, UiStyle.PINK.lightened(0.15))
		_write(column, tr("CREDITS_%s_TEXT" % line), 23, UiStyle.CREAM)
	_write(column, "Godot Engine", 30, UiStyle.PINK.lightened(0.15))
	_write(column, tr("CREDITS_GODOT_TEXT"), 23, UiStyle.CREAM)
	_write(column, Engine.get_license_text(), 16, UiStyle.CREAM)
	_write(column, tr("CREDITS_PARTS"), 23, UiStyle.TEAL.lightened(0.45))
	_write(column, engine_parts(), 15, UiStyle.CREAM)
	var texts := Engine.get_license_info()
	for name: String in texts:
		_write(column, name, 20, UiStyle.TEAL.lightened(0.45))
		_write(column, texts[name], 13, UiStyle.CREAM)
	var leave := UiStyle.button(25, UiStyle.PINK)
	leave.text = tr("PLACES_BACK")
	leave.custom_minimum_size = Vector2(190, 58)
	leave.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	leave.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leave.offset_right = -20
	leave.offset_top = 20
	leave.pressed.connect(closed.emit)
	add_child(leave)
	leave.grab_focus()


## The libraries inside the engine, with the people who wrote them.
static func engine_parts() -> String:
	var out := PackedStringArray()
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part.parts:
			out.append("%s: © %s (%s)" % [part.name, ", © ".join(piece.copyright), piece.license])
	return "\n".join(out)


func _write(column: Control, text: String, letters: int, color: Color) -> void:
	var label := UiStyle.label(letters, color)
	# Thousands of small letters are easier to read, and to draw, without the thick outline.
	if letters < 20:
		label.remove_theme_font_override("font")
		label.remove_theme_constant_override("outline_size")
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if letters >= 20 else HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(label)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_moves = false


func _process(delta: float) -> void:
	if not _moves:
		return
	_at += delta * SPEED
	_scroll.scroll_vertical = maxi(int(_at - 60.0), 0)
