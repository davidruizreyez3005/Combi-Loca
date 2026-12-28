class_name UiStyle
extends RefCounted
## Fonts and colors shared by the interface.

const FONT: Font = preload("res://assets/fonts/LilitaOne-Regular.ttf")
const CLICK: AudioStreamWAV = preload("res://assets/audio/placeholder_click.wav")
const INK := Color("21122a")
const CREAM := Color("fff3d6")
const PINK := Color("f0437a")
const TEAL := Color("17b0a4")
const YELLOW := Color("ffc53d")


static var _disc: Texture2D


## A white circle with soft edges. Everything round uses it, so the phone can draw it all at once.
static func disc() -> Texture2D:
	if _disc == null:
		var size := 128
		var image := Image.create_empty(size, size, true, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var away := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length()
				image.set_pixel(x, y, Color(1, 1, 1, clampf(size * 0.5 - 1.0 - away, 0.0, 1.0)))
		image.generate_mipmaps()
		_disc = ImageTexture.create_from_image(image)
	return _disc


static func label(size: int, color := CREAM) -> Label:
	var node := Label.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_outline_color", INK)
	node.add_theme_constant_override("outline_size", maxi(6, size / 5))
	return node


## A dark strip behind a line of text, so it can be read in front of the sky and the signs.
static func strip(node: Label) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.6)
	box.set_corner_radius_all(12)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	node.add_theme_stylebox_override("normal", box)


## Write on a label and keep it around the middle, as wide as the text.
static func write(node: Label, text: String, middle: float, top: float) -> void:
	if node.text == text and node.position.y == top:
		return
	node.text = text
	node.reset_size()
	node.position = Vector2(roundf(middle - node.size.x * 0.5), top)


static func button(size: int, color := TEAL) -> Button:
	var node := Button.new()
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", size)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, CREAM)
	node.add_theme_stylebox_override("normal", _box(color))
	node.add_theme_stylebox_override("disabled", _box(color.darkened(0.45)))
	node.add_theme_stylebox_override("hover", _box(color))
	node.add_theme_stylebox_override("pressed", _box(color.darkened(0.25)))
	var focus := _box(Color.TRANSPARENT)
	focus.border_color = YELLOW
	node.add_theme_stylebox_override("focus", focus)
	var click := AudioStreamPlayer.new()
	click.stream = CLICK
	click.volume_db = -8.0
	node.add_child(click)
	node.pressed.connect(func() -> void:
		if click.is_inside_tree():
			click.play())
	return node


static func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = INK
	box.set_border_width_all(5)
	box.set_corner_radius_all(16)
	box.set_content_margin_all(12)
	return box


## Space to keep free around the edges for camera holes and round corners,
## as left, top, right, bottom in viewport units.
static func safe_margins(viewport: Viewport) -> Vector4:
	var margins := Vector4(28, 20, 28, 20)
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if OS.get_name() != "Android" or window.x <= 0 or safe.size.x <= 0:
		return margins
	var scale := viewport.get_visible_rect().size / window
	margins.x = maxf(margins.x, safe.position.x * scale.x + 8)
	margins.y = maxf(margins.y, safe.position.y * scale.y + 8)
	margins.z = maxf(margins.z, (window.x - safe.end.x) * scale.x + 8)
	margins.w = maxf(margins.w, (window.y - safe.end.y) * scale.y + 8)
	return margins
