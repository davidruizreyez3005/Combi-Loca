class_name StoryHud
extends Control
## The goal, the clock, and the state of the cake, the party or the chase during a mission.

const BAR := Vector2(300, 20)
const NEWS_TIME := 1.8

var story: StoryGame

var _clock: Label
var _goal: Label
var _meter_name: Label
var _back := ColorRect.new()
var _bar := ColorRect.new()
var _news: Label
var _news_left := 0.0
var _hint: Label
var _tick := AudioStreamPlayer.new()
var _good := AudioStreamPlayer.new()
var _bad := AudioStreamPlayer.new()
var _last_second := -1
var _hurry := false
var _refresh := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock = UiStyle.label(58)
	_goal = UiStyle.label(27, UiStyle.YELLOW)
	_meter_name = UiStyle.label(21)
	_news = UiStyle.label(36, UiStyle.YELLOW)
	_hint = UiStyle.label(27, UiStyle.PINK.lightened(0.35))
	for label: Label in [_clock, _goal, _meter_name, _news, _hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back.color = Color(UiStyle.INK, 0.8)
	for box: ColorRect in [_back, _bar]:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_clock, _goal, _back, _bar, _meter_name, _news, _hint]:
		add_child(node)
	for sound: Array in [[_tick, "tick"], [_good, "door"], [_bad, "lost"]]:
		var player: AudioStreamPlayer = sound[0]
		player.stream = load("res://assets/audio/placeholder_%s.wav" % sound[1])
		player.volume_db = -9.0
		add_child(player)
	resized.connect(_layout)
	_layout()


func setup(game: StoryGame) -> void:
	story = game
	game.step_changed.connect(func() -> void: _refresh = 0.0)
	game.news.connect(func(text: String, good: bool) -> void:
		_news.text = text
		_news.add_theme_color_override("font_color", UiStyle.YELLOW if good else UiStyle.PINK)
		_news_left = NEWS_TIME
		(_good if good else _bad).play())


func _layout() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	var middle := area.x * 0.5
	_clock.size = Vector2(300, 70)
	_clock.position = Vector2(middle - 150, safe.y + 30)
	_goal.size = Vector2(700, 36)
	_goal.position = Vector2(middle - 350, safe.y + 96)
	_back.size = BAR + Vector2(8, 8)
	_back.position = Vector2(middle - BAR.x * 0.5 - 4, safe.y + 136)
	_bar.position = _back.position + Vector2(4, 4)
	_meter_name.size = Vector2(BAR.x, 26)
	_meter_name.position = Vector2(middle - BAR.x * 0.5, safe.y + 134)
	_news.size = Vector2(760, 50)
	_news.position = Vector2(middle - 380, area.y * 0.3)
	_hint.size = Vector2(700, 36)
	_hint.position = Vector2(middle - 350, safe.y + 44)


func _process(delta: float) -> void:
	if story == null:
		return
	_news_left -= delta
	var second := ceili(story.clock)
	if second != _last_second:
		_last_second = second
		_clock.text = "%d:%02d" % [second / 60, second % 60]
		var hurry := second > 0 and second <= 10
		if hurry and story.state == StoryGame.State.STEP:
			_tick.play()
		if hurry != _hurry:
			_hurry = hurry
			_clock.add_theme_color_override("font_color", UiStyle.PINK if hurry else UiStyle.CREAM)
	var gauge := story.gauge()
	if not gauge.is_empty() and _back.visible:
		_bar.size = Vector2(BAR.x * float(gauge[0]), BAR.y)
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.1
	var running := story.state == StoryGame.State.STEP
	_clock.visible = running and story.clock > 0.0
	var dancing: bool = running and story.step.kind == "dance"
	# Only until the first notes: then the stage needs the space.
	_goal.visible = running and not (dancing and story.baile.time > 4.5)
	var top := UiStyle.safe_margins(get_viewport()).y
	_goal.position.y = top + (40.0 if dancing else 96.0)
	_back.position.y = top + (8.0 if dancing else 136.0)
	_bar.position.y = _back.position.y + 4.0
	_meter_name.position.y = _back.position.y - 2.0
	_news.visible = _news_left > 0.0
	_hint.visible = story._fares.beacon != Vector3.INF and not story.is_active() and story._fares.ride == null
	if _hint.visible:
		_hint.text = tr("STORY_HINT") % tr("STORY_WHO_" + (story.next.giver as String).to_upper())
	var metered := not gauge.is_empty()
	_back.visible = metered
	_bar.visible = metered
	_meter_name.visible = metered
	if metered:
		_meter_name.text = tr(gauge[1])
		_bar.color = UiStyle.TEAL if gauge[2] else UiStyle.PINK
	if running:
		_goal.text = goal_text()


func goal_text() -> String:
	var out := tr(story.step.goal)
	var need := int(story.step.get("need", story._plans[story.step_number].places.size()))
	match story.step.kind:
		"race": out = tr("STORY_SCORE") % [story.count, story.rival_count]
		"tricks", "gather", "paint", "announce", "shove": out += "  ·  %d/%d" % [story.count, need]
	if story._fares.errand != null:
		out += "  ·  " + FareHud.distance_text(story._fares.meters_left)
	if story.step.has("racer"):
		out = "%s  ·  %s: %s" % [out, tr("STORY_WHO_" + (story.step.racer.who as String).to_upper()), FareHud.distance_text(story.rival_left)]
	return out
