class_name FareHud
extends Control
## The clock, the destination, the money, the combo, and what people say.

const TALK_TIME := 4.6
const RESULT_TIME := 2.8
const WISH_TIME := 7.0
const PANEL_WIDTH := 430.0

var fares: FareGame

var _clock: Label
var _goal: Label
var _money: Label
var _combo: Label
var _trick: Label
var _result: Label
var _streak: Label
var _bar: ColorRect
var _talk: PanelContainer
var _who: Label
var _line: Label
var _subtitle: Label
var _talk_left := 0.0
var _talk_rank := 0
var _result_left := 0.0
var _trick_left := 0.0
var _shown_money := 0.0
var _tick: AudioStreamPlayer
var _sounds := {}
var _last_second := -1
var _wish: Label
var _won: Label
var _won_left := 0.0
var _refresh := 0.0
var _hurry := false
var _wish_step := ""
var _wish_left := 0.0
## Where the line with the goal begins: the middle and the top.
var _line_at := Vector2.ZERO
var _shown_combo := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("settings")
	_clock = UiStyle.label(58)
	_goal = UiStyle.label(25, UiStyle.YELLOW)
	_result = UiStyle.label(36, UiStyle.YELLOW)
	_wish = UiStyle.label(26, UiStyle.TEAL.lightened(0.45))
	_won = UiStyle.label(38, UiStyle.TEAL.lightened(0.3))
	for label: Label in [_clock, _goal, _result, _wish]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money = UiStyle.label(38, UiStyle.YELLOW)
	_streak = UiStyle.label(22, UiStyle.TEAL.lightened(0.35))
	_combo = UiStyle.label(44, UiStyle.PINK.lightened(0.1))
	_trick = UiStyle.label(27)
	for label: Label in [_money, _streak, _combo, _trick]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bar = ColorRect.new()
	_bar.color = UiStyle.PINK
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_clock, _goal, _money, _streak, _combo, _trick, _bar, _result, _wish, _won]:
		add_child(node)
	UiStyle.strip(_goal)
	UiStyle.strip(_wish)
	_make_talk()
	for sound: String in ["cash", "door", "trick", "lost", "tick", "late"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/placeholder_%s.wav" % sound)
		player.volume_db = -9.0
		add_child(player)
		_sounds[sound] = player
	resized.connect(_layout)
	_layout()


func setup(game: FareGame) -> void:
	fares = game
	_shown_money = SaveGame.money
	game.boarded.connect(func(_ride: FareGame.Ride) -> void:
		_result_left = 0.0
		_play("door"))
	game.delivered.connect(_on_delivered)
	game.gave_up.connect(func(_ride: FareGame.Ride) -> void:
		_show_result(tr("FARE_LATE"), UiStyle.PINK)
		_play("late"))
	game.said.connect(func(who: String, key: String, place: String) -> void:
		say("MODEL_" + who.to_upper(), key, place, 2))
	game.style.scored.connect(_on_scored)
	game.style.banked.connect(func(points: int, _tricks: int) -> void:
		_show_trick(tr("STYLE_BANKED") % (points if game.ride != null else roundi(points * float(game.rules.free_share)))))
	game.time_won.connect(func(seconds: float) -> void:
		_won.text = "+%d s" % roundi(seconds)
		_won_left = 1.6)
	game.style.lost.connect(func(points: int) -> void:
		_show_trick(tr("STYLE_LOST") % points)
		_play("lost"))


## Show a line. A lower rank waits for nobody, and does not interrupt a higher one.
func say(who: String, key: String, place := "", rank := 1) -> bool:
	if _talk_left > 0.0 and rank < _talk_rank:
		return false
	var spanish := Speech.spanish(key)
	var subtitle := Speech.subtitle(key)
	if spanish.contains("%s"):
		spanish = spanish % (Speech.spanish(place) if place.begins_with("MODEL_") else place)
	if subtitle.contains("%s"):
		subtitle = subtitle % (tr(place) if place.begins_with("MODEL_") else place)
	_who.text = tr(who)
	_line.text = spanish
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	_talk_rank = rank
	_talk_left = TALK_TIME + spanish.length() * 0.02
	_talk.reset_size()
	_talk.show()
	return true


func talking() -> bool:
	return _talk_left > 0.0


func talk_rank() -> int:
	return _talk_rank


## The voice takes this long, so the text stays at least as long.
func talk_for(seconds: float) -> void:
	_talk_left = maxf(_talk_left, seconds)


func be_quiet() -> void:
	_talk_left = 0.0


func showing_result() -> bool:
	return _result_left > 0.0


func _make_talk() -> void:
	_talk = PanelContainer.new()
	_talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiStyle.INK, 0.78)
	box.border_color = UiStyle.PINK
	box.border_width_left = 7
	box.set_corner_radius_all(14)
	box.set_content_margin_all(12)
	box.content_margin_left = 18
	_talk.add_theme_stylebox_override("panel", box)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	_talk.add_child(column)
	_who = UiStyle.label(18, UiStyle.YELLOW)
	_line = UiStyle.label(25)
	_subtitle = UiStyle.label(18, Color(UiStyle.CREAM, 0.8))
	for label: Label in [_who, _line, _subtitle]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = PANEL_WIDTH - 40.0
		column.add_child(label)
	_talk.hide()
	add_child(_talk)


func apply_settings() -> void:
	_layout()


func _layout() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	var middle := area.x * 0.5
	_clock.size = Vector2(300, 70)
	_clock.position = Vector2(middle - 150, safe.y + 30)
	_line_at = Vector2(middle, safe.y + 96)
	_won.size = Vector2(160, 50)
	_won.position = Vector2(middle + 78, safe.y + 42)
	_result.size = Vector2(760, 120)
	_result.position = Vector2(middle - 380, area.y * 0.24)
	# Right side, under and beside the pause button.
	var right := area.x - safe.z
	_money.size = Vector2(300, 46)
	_money.position = Vector2(right - 84 - 124 - 300, safe.y + 2)
	_streak.size = Vector2(300, 28)
	_streak.position = Vector2(right - 84 - 124 - 300, safe.y + 46)
	_combo.size = Vector2(420, 54)
	# To the left of the radio button.
	_combo.position = Vector2(right - 208 - 420, safe.y + 72)
	_trick.size = Vector2(420, 34)
	_trick.position = Vector2(right - 208 - 420, safe.y + 134)
	_bar.size = Vector2(200, 8)
	_bar.position = Vector2(right - 408, safe.y + 126)
	_talk.position = Vector2(safe.x, safe.y + (280 if GameSettings.minimap else 180 if GameSettings.show_stats else 4))


func _process(delta: float) -> void:
	if fares == null:
		return
	var ride := fares.ride
	var second := ceili(fares.time_left) if ride != null else -1
	if second != _last_second:
		_last_second = second
		_clock.text = "%d:%02d" % [maxi(second, 0) / 60, maxi(second, 0) % 60]
		var hurry := ride != null and fares.time_left < float(fares.rules.hurry_at)
		if hurry:
			_play("tick")
		if hurry != _hurry:
			# Changing a color makes the label start from zero, so only when it is needed.
			_hurry = hurry
			_clock.add_theme_color_override("font_color", UiStyle.PINK if hurry else UiStyle.CREAM)
	_trick_left -= delta
	_result_left -= delta
	_talk_left -= delta
	_won_left -= delta
	_won.visible = _won_left > 0.0
	if _bar.visible:
		_bar.size.x = 200.0 * clampf(fares.style.left / float(fares.style.rules.combo_time), 0.0, 1.0)
		_bar.position.x = _combo.position.x + _combo.size.x - _bar.size.x
	# The rest changes slowly enough for ten times a second.
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.1
		_update(ride)


func _update(ride: FareGame.Ride) -> void:
	_clock.visible = ride != null
	_trick.visible = _trick_left > 0.0
	_result.visible = _result_left > 0.0
	if _talk_left <= 0.0:
		_talk.hide()
	# The first trips need an explanation. When the arrow points to the story, the story explains.
	_goal.visible = ride != null or (SaveGame.trips < 2 and _result_left <= 0.0 and not fares.waiting.is_empty() and fares.beacon == Vector3.INF)
	if _goal.visible:
		# Without a clock there is room right under the name of the street.
		UiStyle.write(_goal, tr("FARE_HINT") if ride == null else "%s · %s" % [place_name(ride), distance_text(fares.meters_left)],
				_line_at.x, _line_at.y - (52.0 if ride == null else 0.0))
	# The dare is told at the beginning and after every step of it. In between, the road is free.
	var step := "" if ride == null else "%s%d%s" % [ride.wish, ride.wish_done, ride.goal]
	if step != _wish_step:
		_wish_step = step
		_wish_left = WISH_TIME
	_wish_left -= 0.1
	_wish.visible = ride != null and ride.wish != "" and _wish_left > 0.0
	if _wish.visible:
		var wish := tr("WISH_" + ride.wish.trim_prefix("STYLE_"))
		UiStyle.write(_wish, "%s  %s" % [wish, tr("WISH_OK") if ride.wish_done >= ride.wish_count else "%d/%d" % [ride.wish_done, ride.wish_count]],
				_line_at.x, _line_at.y + 36.0)
	# The money counts up.
	if roundi(_shown_money) != SaveGame.money or _money.text == "":
		_shown_money = move_toward(_shown_money, SaveGame.money, 0.1 * maxf(absf(SaveGame.money - _shown_money) * 3.0, 20.0))
		_money.text = "$ %s" % thousands(roundi(_shown_money))
	_streak.visible = fares.streak > 0
	_streak.text = tr("FARE_STREAK") % fares.streak
	var style := fares.style
	_combo.visible = style.chain > 0
	_bar.visible = _combo.visible
	if _combo.visible:
		_combo.text = "x%d  $%d" % [style.multiplier(), style.pot]


func place_name(ride: FareGame.Ride) -> String:
	return ride.place if ride.place_key == "" else tr(ride.place_key)


static func distance_text(meters: float) -> String:
	return "%d m" % (roundi(meters / 10.0) * 10) if meters < 950.0 else "%.1f km" % (meters / 1000.0)


static func thousands(value: int) -> String:
	var text := str(value)
	var out := ""
	for i in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += ","
		out += text[i]
	return out


func _on_scored(kind: String, points: int) -> void:
	_show_trick("%s +$%d" % [tr(kind), points])
	var player: AudioStreamPlayer = _sounds.trick
	player.pitch_scale = 1.0 + 0.08 * fares.style.multiplier()
	player.play()


func _on_delivered(_ride: FareGame.Ride, pay: Dictionary) -> void:
	var text := tr("FARE_DONE") % int(pay.total)
	text += "\n" + tr("FARE_PARTS") % [int(pay.price), int(pay.speed), int(pay.style)]
	if pay.wish > 0:
		text += "  " + tr("FARE_WISH_PART") % int(pay.wish)
	if pay.streak > 0:
		text += "  " + tr("FARE_STREAK_PART") % int(pay.streak)
	_show_result(text, UiStyle.YELLOW)
	_play("cash")


func _show_result(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)
	_result_left = RESULT_TIME


func _show_trick(text: String) -> void:
	_trick.text = text
	_trick_left = 1.8


func _play(sound: String) -> void:
	(_sounds[sound] as AudioStreamPlayer).play()
