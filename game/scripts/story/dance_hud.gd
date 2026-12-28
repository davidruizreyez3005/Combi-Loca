class_name DanceHud
extends Control
## The three lanes of the dance. The notes come to the circles. The whole left, middle and right of
## the screen are the three buttons, so nobody has to look at their thumbs.

const TRAVEL := 1.75
const LANE := 160.0
const ACTIONS := ["horn", "sonido", "drift"]
const TEXTS := ["BTN_HORN", "BTN_SONIDO", "BTN_DRIFT"]
const COLORS := [Color("ffc53d"), Color("2ec4b6"), Color("f0437a")]
const FONT_SIZE := 32

var baile: Baile

var _flash := [0.0, 0.0, 0.0]
var _grade := -1
var _grade_left := 0.0
var _cheer := ""
var _cheer_left := 0.0


func setup(party: Baile) -> void:
	baile = party
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	party.judged.connect(func(lane: int, grade: int) -> void:
		_grade = grade
		_grade_left = 0.5
		if grade > 0:
			_flash[lane] = 1.0)
	party.cheered.connect(func(name: String) -> void:
		_cheer = name
		_cheer_left = 3.0)


## Which third of the screen this is.
func lane_at(at: Vector2) -> int:
	return clampi(floori(at.x / size.x * 3.0), 0, 2)


func _input(event: InputEvent) -> void:
	if baile == null or not baile.dancing or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch and event.pressed and event.position.y > size.y * 0.2:
		_press(lane_at(event.position))
		return
	for lane in 3:
		if event.is_action_pressed(ACTIONS[lane]):
			_press(lane)


func _press(lane: int) -> void:
	_flash[lane] = maxf(_flash[lane], 0.45)
	baile.press(lane)


func _process(delta: float) -> void:
	visible = baile != null and baile.dancing
	if not visible:
		return
	for lane in 3:
		_flash[lane] = maxf(_flash[lane] - delta * 4.0, 0.0)
	_grade_left -= delta
	_cheer_left -= delta
	queue_redraw()


## The lanes lie on the street like a road, so they cover the people and not the stage.
## 0 is at the circles and 1 is where the notes come from.
func _spot(lane: float, away: float) -> Array:
	var goal := size.y - 100.0
	var vanish := size.y * 0.2
	var grow := 1.0 / (1.0 + 1.15 * away)
	return [Vector2(size.x * 0.5 + (lane - 1.0) * LANE * grow, vanish + (goal - vanish) * grow), grow]


func _strip(from: float, to: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([_spot(from, 1.0)[0], _spot(to, 1.0)[0], _spot(to, -0.13)[0], _spot(from, -0.13)[0]]), color)


func _draw() -> void:
	_strip(-0.5, 2.5, Color(UiStyle.INK, 0.45))
	for lane in 3:
		if _flash[lane] > 0.0:
			_strip(lane - 0.5, lane + 0.5, Color(COLORS[lane], 0.35 * _flash[lane]))
		var goal: Vector2 = _spot(lane, 0.0)[0]
		_disc(goal, 60.0 + _flash[lane] * 9.0, Color(UiStyle.CREAM, 0.9))
		_disc(goal, 54.0 + _flash[lane] * 9.0, Color(COLORS[lane].darkened(0.55 * (1.0 - _flash[lane])), 0.95))
	for line in 4:
		draw_line(_spot(line - 0.5, 1.0)[0], _spot(line - 0.5, -0.13)[0], Color(UiStyle.CREAM, 0.35), 3.0)
	for lane in 3:
		_text(tr(TEXTS[lane]), (_spot(lane, 0.0)[0] as Vector2) + Vector2(0, 10), 0.8, UiStyle.CREAM)
	for i in range(baile.notes.size() - 1, -1, -1):
		var note := baile.notes[i]
		var away := (note.at - baile.time) / TRAVEL
		if away > 1.0 or away < -0.12 or note.grade > 0:
			continue
		var spot := _spot(note.lane, away)
		var grow: float = spot[1]
		var seen := clampf((1.0 - away) * 6.0, 0.0, 1.0) * (0.3 if note.grade == 0 else 1.0)
		_disc(spot[0], 50.0 * grow, Color(UiStyle.INK, seen))
		_disc(spot[0], 44.0 * grow, Color(COLORS[note.lane], seen))
		_disc(spot[0], 18.0 * grow, Color(UiStyle.CREAM, seen))
	var side := Vector2(size.x * 0.5 + LANE * 1.5 + 190.0, size.y - 250.0)
	if _grade_left > 0.0:
		_text(tr(["BAILE_MISS", "BAILE_GOOD", "BAILE_PERFECT"][_grade]), side, 1.6 + _grade_left, [UiStyle.PINK, UiStyle.CREAM, UiStyle.YELLOW][_grade])
	if baile.combo > 3:
		_text("x%d" % baile.combo, side + Vector2(0, 80), 1.8, UiStyle.TEAL.lightened(0.45))
	if _cheer_left > 0.0:
		_text(tr("BAILE_CHEER") % _cheer.to_upper(), Vector2(size.x * 0.5, size.y * 0.31), minf(1.7, 0.4 + (3.0 - _cheer_left) * 8.0), UiStyle.YELLOW)


func _disc(center: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(UiStyle.disc(), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## One font size for everything, made bigger or smaller. It never leaves the screen.
func _text(text: String, at: Vector2, grow: float, color: Color) -> void:
	var wide := UiStyle.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	grow = minf(grow, (size.x - 60.0) / maxf(wide, 1.0))
	draw_set_transform(at, 0.0, Vector2.ONE * grow)
	var start := Vector2(-wide * 0.5, 0)
	draw_string_outline(UiStyle.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 12, UiStyle.INK)
	draw_string(UiStyle.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	draw_set_transform(Vector2.ZERO)
