class_name Hud
extends Control
## Speed, a status line with performance numbers, and the pause button.

signal pause_pressed
signal map_pressed
signal radio_pressed

const WINDOW_SECONDS := 5.0

var vehicle: ArcadeVehicle
## Set only on the real map, to show the street name and the map credit.
var city: CityMap
## Also only there. During a ride the combo shows the drifts.
var fares: FareGame

var minimap: Minimap

var _speed: Label
var _driving := true
var _state: Label
var _stats: Label
var _pause: Button
var _map: Button
var _radio: Button
var _street: Label
var _credit: Label
var _trial: Label
var _trial_shown := 0
var _revs := RevCounter.new()
var _shown_speed := -1
var _street_timer := 0.0
var pacer: FramePacer
var _refresh := 0.0
var _memory_refresh := 0.0
var _memory := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("settings")
	_stats = UiStyle.label(16)
	_speed = UiStyle.label(64, UiStyle.YELLOW)
	_state = UiStyle.label(48, UiStyle.PINK)
	_pause = UiStyle.button(30, UiStyle.INK)
	_pause.text = "II"
	_pause.focus_mode = Control.FOCUS_NONE
	_pause.pressed.connect(pause_pressed.emit)
	_map = UiStyle.button(20, UiStyle.INK)
	_map.text = tr("HUD_MAP")
	_map.focus_mode = Control.FOCUS_NONE
	_map.pressed.connect(map_pressed.emit)
	_radio = UiStyle.button(20, UiStyle.INK)
	_radio.focus_mode = Control.FOCUS_NONE
	_radio.pressed.connect(radio_pressed.emit)
	_street = UiStyle.label(30)
	_street.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credit = UiStyle.label(14)
	_credit.text = "© OpenStreetMap contributors"
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_revs)
	_trial = UiStyle.label(24, UiStyle.TEAL.lightened(0.45))
	_trial.hide()
	for node: Control in [_trial, _stats, _speed, _state, _pause, _map, _radio, _street, _credit]:
		add_child(node)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_layout)
	_layout()
	apply_settings()


func apply_settings() -> void:
	_stats.visible = GameSettings.show_stats
	_state.text = tr("HUD_DRIFT")
	_map.text = tr("HUD_MAP")
	_map.visible = not GameSettings.practice
	_radio.text = tr("HUD_RADIO")
	_radio.modulate.a = 1.0 if GameSettings.radio else 0.55
	_radio.visible = not GameSettings.practice
	if minimap != null:
		minimap.visible = GameSettings.minimap and _driving
	_layout()


## The round map goes to the upper left corner.
func show_minimap(map: Minimap) -> void:
	minimap = map
	add_child(map)
	apply_settings()


func _layout() -> void:
	var area := get_viewport_rect().size
	var safe := UiStyle.safe_margins(get_viewport())
	_stats.position = Vector2(safe.x, safe.y)
	if minimap != null:
		minimap.position = Vector2(safe.x - 8.0, safe.y - 6.0)
		if minimap.visible:
			_stats.position.x += minimap.size.x + 4.0
	_pause.size = Vector2(84, 76)
	_pause.position = Vector2(area.x - safe.z - 84, safe.y)
	_map.size = Vector2(96, 76)
	_map.position = Vector2(area.x - safe.z - 84 - 106, safe.y)
	_radio.size = Vector2(190, 58)
	_radio.position = Vector2(area.x - safe.z - 190, safe.y + 86)
	# Beside the vehicle, never in front of it.
	_speed.size = Vector2(310, 80)
	_speed.position = Vector2(area.x * 0.5 - 440, area.y - safe.w - 128)
	_revs.size = Vector2(210, 40)
	_revs.position = Vector2(area.x * 0.5 - 390, area.y - safe.w - 48)
	_credit.size = Vector2(400, 20)
	_credit.position = Vector2(area.x * 0.5 - 200, area.y - safe.w - 18)
	_street.size = Vector2(640, 40)
	_street.position = Vector2(area.x * 0.5 - 320, safe.y)
	_trial.position = Vector2(area.x * 0.5 - 390, area.y - safe.w - 158)
	_state.size = Vector2(400, 60)
	_state.position = Vector2(area.x * 0.5 - 200, area.y * 0.16)


## On the stage nobody needs the speed or the radio.
func show_driving(seen: bool) -> void:
	_driving = seen
	if minimap != null:
		minimap.visible = seen and GameSettings.minimap
	for node: Control in [_speed, _revs, _map, _street]:
		node.visible = seen
	_radio.visible = seen and not GameSettings.practice


## The seconds that are left with a borrowed vehicle.
func show_trial(seconds: float) -> void:
	var whole := ceili(seconds)
	if whole != _trial_shown:
		_trial_shown = whole
		_trial.visible = whole > 0
		_trial.text = tr("GARAGE_TRIAL") % [whole / 60, whole % 60]


func _process(delta: float) -> void:
	if vehicle == null:
		return
	_revs.vehicle = vehicle
	var speed := roundi(vehicle.linear_velocity.length() * 3.6)
	if speed != _shown_speed:
		_shown_speed = speed
		_speed.text = "%d km/h" % speed
	_state.visible = vehicle.is_drifting and (fares == null or fares.ride == null)
	_credit.visible = city != null
	_street_timer -= delta
	if city != null and _street_timer <= 0.0:
		_street_timer = 0.25
		_street.text = city.street_at(vehicle.global_position)
	_refresh += delta
	_memory_refresh -= delta
	if _refresh < 0.5 or not _stats.visible or pacer == null:
		return
	_refresh = 0.0
	if _memory_refresh <= 0.0:
		_memory_refresh = 10.0
		_memory = DeviceReport.used_memory()
	# In a narrow column beside the round map.
	_stats.text = _report().replace("  ", "\n")


func _report() -> String:
	# The last few seconds of frames.
	var total := 0.0
	var first := pacer.frames.size()
	while first > 0 and total < WINDOW_SECONDS:
		first -= 1
		total += pacer.frames[first]
	var sorted := pacer.frames.slice(first)
	sorted.sort()
	if sorted.is_empty():
		return ""
	var average := sorted.size() / maxf(total, 0.001)
	# 95 of 100 frames were at least this fast.
	var slow := 1.0 / maxf(sorted[int((sorted.size() - 1) * 0.95)], 0.001)
	return "%s\n%s\n%s" % [
		tr("HUD_FPS") % [roundi(average), roundi(slow)],
		tr("HUD_LOAD") % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			_memory / 1048576,
		],
		tr("HUD_TIMES") % [
			pacer.physics, pacer.logic, pacer.drawing, roundi(pacer.scale * 100.0),
		],
	]
