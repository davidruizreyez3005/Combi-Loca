class_name BarrioHud
extends Control
## Which colonia this is and what it thinks of the player: a small tag, a banner at the border,
## and the news about stars, postcards and the tianguis.

const BANNER_TIME := 2.6

## Returns true while something else is in the middle of the screen.
var is_busy := func() -> bool: return false

## Returns true while the player follows the arrow. Then the banner stays out of the middle.
var is_aside := func() -> bool: return false

var _respeto: Respeto
var _tag: Label
var _stars := StarRow.new()
var _bar := ColorRect.new()
var _bar_back := ColorRect.new()
var _change: Label
var _change_left := 0.0
var _banner := VBoxContainer.new()
var _big: Label
var _small: Label
var _banner_stars := StarRow.new()
var _banner_left := 0.0
var _aside := false
## News that wait for the banner: [big, small, stars or -1, color].
var _news: Array = []
var _fanfare := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag = UiStyle.label(22, UiStyle.CREAM)
	_change = UiStyle.label(22, UiStyle.YELLOW)
	_bar_back.color = Color(UiStyle.INK, 0.7)
	_bar.color = UiStyle.YELLOW
	_stars.radius = 10.0
	for node: Control in [_tag, _stars, _bar_back, _bar, _change, _banner]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
	_big = UiStyle.label(44, UiStyle.YELLOW)
	_small = UiStyle.label(25)
	_banner_stars.custom_minimum_size = Vector2(200, 44)
	_banner_stars.radius = 17.0
	_banner_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in [_big, _small]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for node: Control in [_big, _banner_stars, _small]:
		_banner.add_child(node)
	_banner.hide()
	_change.hide()
	_fanfare.stream = load("res://assets/audio/placeholder_fanfare.wav")
	_fanfare.volume_db = -7.0
	add_child(_fanfare)
	resized.connect(_layout)
	_layout()


func setup(respeto: Respeto, tianguis: Tianguis, postcards: Postcards) -> void:
	_respeto = respeto
	respeto.entered.connect(func(colonia: int) -> void:
		_update()
		if colonia >= 0:
			tell(name_of(colonia), tr(Respeto.TITLES[respeto.rank(colonia)]), respeto.rank(colonia), UiStyle.YELLOW, true))
	respeto.gained.connect(func(colonia: int, points: int) -> void:
		_update()
		if colonia == respeto.here:
			_change.text = "%s%d" % ["+" if points > 0 else "", points]
			_change.modulate = Color.WHITE if points > 0 else UiStyle.PINK
			_change_left = 1.6
			_change.show())
	respeto.ranked.connect(func(colonia: int, rank: int) -> void:
		_fanfare.play()
		tell(tr("RESPETO_UP") % name_of(colonia), tr(Respeto.TITLES[rank]), rank, UiStyle.PINK.lightened(0.15)))
	respeto.mood_changed.connect(func(_colonia: int, _mood: Respeto.Mood) -> void: _update())
	tianguis.entered.connect(func(market: String) -> void:
		if market != "":
			tell(tr("TIANGUIS_NAME") % market, tr("TIANGUIS_HINT"), -1, UiStyle.TEAL.lightened(0.35), true))
	postcards.won.connect(func(id: String, pay: int) -> void:
		if id not in Postcards.QUIET:
			_fanfare.play()
		tell(tr("MODEL_" + id.to_upper()), tr("POSTCARD_WON") % [SaveGame.postcards.size(), postcards.total()] + ("   +$%d" % pay if pay > 0 else ""),
				-1, UiStyle.YELLOW))
	_update()


func name_of(colonia: int) -> String:
	return _respeto.colonias.all[colonia].name


## Put news on the banner. What is "light" gives way to other news.
func tell(big: String, small: String, stars := -1, color := UiStyle.YELLOW, light := false) -> void:
	_news = _news.filter(func(item: Array) -> bool: return not item[4])
	if _news.size() < 4:
		_news.append([big, small, stars, color, light])


func _layout() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	# On the other side of the vehicle than the speed.
	var corner := Vector2(area.x * 0.5 + 150, area.y - safe.w - 92)
	_tag.position = corner
	_tag.size = Vector2(300, 30)
	_stars.position = corner + Vector2(0, 32)
	_stars.size = Vector2(92, 28)
	_bar_back.position = corner + Vector2(104, 41)
	_bar_back.size = Vector2(96, 10)
	_bar.position = _bar_back.position
	_change.position = corner + Vector2(210, 30)
	_place_banner()


func _place_banner() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	_aside = is_aside.call()
	_banner.size = Vector2(900, 10)
	_banner.scale = Vector2.ONE * (0.66 if _aside else 1.0)
	_banner.position = Vector2(safe.x + (236.0 if GameSettings.minimap else 0.0), safe.y + 186.0) if _aside else Vector2(area.x * 0.5 - 450, area.y * 0.23)
	for label: Label in [_big, _small]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _aside else HORIZONTAL_ALIGNMENT_CENTER
	_banner_stars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if _aside else Control.SIZE_SHRINK_CENTER


## The arrow makes room for it.
func is_in_middle() -> bool:
	return _banner_left > 0.0 and not _aside


func _update() -> void:
	var here := _respeto.here
	for node: Control in [_tag, _stars, _bar_back, _bar]:
		node.visible = here >= 0
	if here < 0:
		return
	_tag.text = name_of(here)
	# Pink: they are upset.
	_tag.modulate = Color.WHITE if _respeto.mood(here) == Respeto.Mood.FRIENDLY else UiStyle.PINK.lightened(0.25)
	_stars.filled = _respeto.rank(here)
	_bar.size = Vector2(96.0 * _respeto.progress(here), 10)


func _process(delta: float) -> void:
	if _change_left > 0.0:
		_change_left -= delta
		if _change_left <= 0.0:
			_change.hide()
	if is_busy.call():
		_banner_left = 0.0
		_banner.hide()
		_news = _news.filter(func(item: Array) -> bool: return not item[4])
		return
	if _banner_left > 0.0:
		_banner_left -= delta
		_banner.modulate.a = clampf(minf(_banner_left * 4.0, (BANNER_TIME - _banner_left) * 8.0), 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.hide()
	elif not _news.is_empty():
		var item: Array = _news.pop_front()
		_big.text = item[0]
		_small.text = item[1]
		_banner_stars.visible = item[2] >= 0
		_banner_stars.filled = maxi(item[2], 0)
		_big.add_theme_color_override("font_color", item[3])
		_banner_left = BANNER_TIME
		_place_banner()
		_banner.modulate.a = 0.0
		_banner.show()
