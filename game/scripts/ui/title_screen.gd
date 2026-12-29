class_name TitleScreen
extends Control
## The main menu. Behind it the city lives on, and the vehicle of the player dances to the radio.

signal play_pressed
signal story_pressed
signal garage_pressed
signal map_pressed
signal options_pressed
signal credits_pressed
signal radio_pressed
signal quit_pressed

const LOGO := "res://assets/splash/logo.png"
const LOGO_SIZE := Vector2(548, 241)
const FLAGS := [UiStyle.PINK, UiStyle.TEAL, UiStyle.YELLOW, Color("ff7eb0"), UiStyle.CREAM]
const FLAG_COUNT := 21

## Bounces since the song began, or less than 0 without music.
var groove := -1.0
var story_text := func() -> String: return ""
## Returns false during a mission, which brings its own vehicle.
var has_garage := func() -> bool: return true

var _logo := TextureRect.new()
var _flags := Control.new()
var _buttons := {}
var _progress: Label
var _credit: Label
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("settings")
	# Dark at the left, where the buttons are, and clear at the right, where the street is.
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.gradient.colors = PackedColorArray([Color(UiStyle.INK, 0.88), Color(UiStyle.INK, 0.6), Color(UiStyle.INK, 0.0)])
	fade.width = 128
	fade.height = 4
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.anchor_right = 0.58
	shade.anchor_bottom = 1.0
	add_child(shade)
	_flags.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flags.draw.connect(_draw_flags)
	add_child(_flags)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	var gold := UiStyle.YELLOW.darkened(0.25)
	_add("play", 44, UiStyle.PINK, play_pressed.emit)
	_add("story", 25, gold, story_pressed.emit)
	_add("garage", 25, gold, garage_pressed.emit)
	_add("map", 25, gold, map_pressed.emit)
	_add("options", 25, UiStyle.TEAL, options_pressed.emit)
	_add("credits", 25, UiStyle.TEAL, credits_pressed.emit)
	_add("quit", 25, UiStyle.INK.lightened(0.15), quit_pressed.emit)
	_add("radio", 21, UiStyle.INK.lightened(0.1), radio_pressed.emit)
	_progress = UiStyle.label(24, UiStyle.YELLOW)
	_credit = UiStyle.label(15)
	for label: Label in [_progress, _credit]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(label)
	resized.connect(_layout)
	hide()


func open() -> void:
	_logo.texture = load(LOGO)
	show()
	apply_settings()
	(_buttons.play as Button).grab_focus()


## The picture is big, so it goes away with the menu.
func close() -> void:
	hide()
	_logo.texture = null


func apply_settings() -> void:
	if not visible:
		return
	for key: String in ["play", "garage", "map", "options", "credits", "quit"]:
		(_buttons[key] as Button).text = tr("TITLE_" + key.to_upper())
	(_buttons.garage as Button).disabled = not has_garage.call()
	(_buttons.story as Button).text = tr("TITLE_STORY")
	(_buttons.radio as Button).text = tr("MENU_RADIO") % (tr(Radio.name_key(GameSettings.station)).get_slice(" · ", 0) if GameSettings.radio else tr("OFF"))
	var lines := PackedStringArray()
	lines.append(tr("TITLE_PROGRESS") % [FareHud.thousands(SaveGame.money), SaveGame.trips, SaveGame.postcards.size()])
	lines.append(story_text.call())
	_progress.text = "\n".join(lines)
	_credit.text = "%s %s  ·  © OpenStreetMap contributors" % [tr("TITLE_VERSION"), ProjectSettings.get_setting("application/config/version")]
	_layout()


func _add(key: String, letters: int, color: Color, action: Callable) -> void:
	var button := UiStyle.button(letters, color)
	button.pressed.connect(action)
	add_child(button)
	_buttons[key] = button


func _layout() -> void:
	var safe := UiStyle.safe_margins(get_viewport())
	var left := safe.x + 40.0
	_logo.size = LOGO_SIZE
	_logo.pivot_offset = LOGO_SIZE * 0.5
	_logo.position = Vector2(left - 26.0, safe.y + 40.0)
	var wide := 508.0
	var top := _logo.position.y + LOGO_SIZE.y + 14.0
	var row := 66.0
	_place("play", Rect2(left, top, wide, 92))
	top += 104.0
	var half := (wide - 12.0) * 0.5
	var names := [["story", "garage"], ["map", "options"], ["credits", "quit"]]
	for y in names.size():
		for x in 2:
			_place(names[y][x], Rect2(left + x * (half + 12.0), top + y * (row + 10.0), half, row))
	_place("radio", Rect2(size.x - safe.z - 340.0, size.y - safe.w - 166.0, 340, 54))
	_progress.size = Vector2(700, 70)
	_progress.position = Vector2(size.x - safe.z - 700.0, size.y - safe.w - 104.0)
	_credit.size = Vector2(700, 22)
	_credit.position = Vector2(size.x - safe.z - 700.0, size.y - safe.w - 24.0)


func _place(key: String, box: Rect2) -> void:
	var button: Button = _buttons[key]
	button.position = box.position
	button.size = box.size


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# The logo hops with the vehicle.
	var hop := absf(sin(groove * PI)) if groove >= 0.0 else 0.0
	_logo.scale = Vector2(1.0 + 0.012 * hop, 1.0 + 0.025 * hop)
	_logo.rotation = sin(_time * 0.9) * 0.012
	_flags.queue_redraw()


## Papel picado over the street.
func _draw_flags() -> void:
	var step := size.x / (FLAG_COUNT - 1)
	var string := PackedVector2Array()
	for i in FLAG_COUNT:
		# Three arcs from side to side.
		var hang := absf(sin(PI * 3.0 * i / (FLAG_COUNT - 1.0)))
		string.append(Vector2(i * step, 4.0 + 26.0 * hang))
	_flags.draw_polyline(string, UiStyle.INK, 3.0)
	for i in FLAG_COUNT:
		if i % 7 == 0:
			continue
		var swing := sin(_time * 2.1 + i * 0.9) * 0.16
		var shape := PackedVector2Array()
		for corner: Vector2 in [Vector2(-25, 0), Vector2(25, 0), Vector2(22, 42), Vector2(13, 34), Vector2(4, 42), Vector2(-4, 34), Vector2(-13, 42), Vector2(-22, 34)]:
			shape.append(string[i] + corner.rotated(swing))
		_flags.draw_colored_polygon(shape, FLAGS[i % FLAGS.size()])
