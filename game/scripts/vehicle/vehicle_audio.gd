class_name VehicleAudio
extends Node
## Engine, gearbox, skid, horn and hits. All files are labeled placeholders.
## The engine has a recording for low, middle and high revs, each one idle and working hard.
## They blend, so the pitch never moves far from how it was made.

const LOW: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_low_loop.wav")
const LOW_LOAD: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_low_load_loop.wav")
const MID: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_mid_loop.wav")
const MID_LOAD: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_mid_load_loop.wav")
const HIGH: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_high_loop.wav")
const HIGH_LOAD: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_high_load_loop.wav")
const SKID: AudioStreamWAV = preload("res://assets/audio/placeholder_skid_loop.wav")
const HORN: AudioStreamWAV = preload("res://assets/audio/placeholder_horn.wav")
const THUMP: AudioStreamWAV = preload("res://assets/audio/placeholder_thump.wav")
const STARVE: AudioStreamWAV = preload("res://assets/audio/placeholder_starve.wav")
const GEAR: AudioStreamWAV = preload("res://assets/audio/placeholder_gear.wav")
const POP: AudioStreamWAV = preload("res://assets/audio/placeholder_pop.wav")
const BANG: AudioStreamWAV = preload("res://assets/audio/placeholder_bang.wav")
const SMASH: AudioStreamWAV = preload("res://assets/audio/placeholder_smash.wav")
const PEDALS: AudioStreamWAV = preload("res://assets/audio/placeholder_pedals_loop.wav")
const BELL: AudioStreamWAV = preload("res://assets/audio/placeholder_bell.wav")
const DROP: AudioStreamWAV = preload("res://assets/audio/placeholder_drop.wav")

## Explosions per second in each recording.
const RATES := [40.0, 88.0, 168.0]
## And of the engine when it idles, and at the red line.
const SLOWEST := 14.0
const FASTEST := 186.0
const ENGINE_VOLUME := 0.24

var _vehicle: ArcadeVehicle
## Three bands, each one with its idle and its load player.
var _bands: Array[AudioStreamPlayer] = []
var _skid: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _thump: AudioStreamPlayer
var _starve: AudioStreamPlayer
var _gear: AudioStreamPlayer
var _pop: AudioStreamPlayer
var _bang: AudioStreamPlayer
var _smash: AudioStreamPlayer
var _drop: AudioStreamPlayer
var _pedals: AudioStreamPlayer
var _effort := 0.0


func setup(vehicle: ArcadeVehicle) -> void:
	_vehicle = vehicle
	for loop: AudioStreamWAV in [LOW, LOW_LOAD, MID, MID_LOAD, HIGH, HIGH_LOAD]:
		_bands.append(_loop(loop))
	_pedals = _loop(PEDALS)
	_skid = _loop(SKID)
	_horn = _player(HORN, -5.0)
	_thump = _player(THUMP, -4.0)
	_starve = _player(STARVE, -7.0)
	_gear = _player(GEAR, -11.0)
	_pop = _player(POP, -9.0)
	_bang = _player(BANG, -4.0)
	_smash = _player(SMASH, -7.0)
	_drop = _player(DROP, -5.0)
	vehicle.crashed.connect(func(impact: float) -> void: _once(_thump, clampf(1.25 - impact * 0.03, 0.8, 1.2)))
	vehicle.landed.connect(func(air: float) -> void: _once(_thump, clampf(1.1 - air * 0.3, 0.7, 1.1)))
	vehicle.gearbox.shifted.connect(func(_up: bool) -> void: _once(_gear, randf_range(0.92, 1.1)))
	vehicle.gearbox.stalled.connect(func() -> void: _once(_starve, randf_range(0.95, 1.05)))
	vehicle.gearbox.popped.connect(func() -> void:
		if not _by_foot():
			_once(_pop, randf_range(0.9, 1.15)))
	vehicle.gearbox.launched.connect(func(_quality: float) -> void: _once(_pop, 0.8))
	vehicle.changed.connect(_fit)
	_fit()


## Every vehicle has its own horn, and one has no engine.
func _fit() -> void:
	_horn.stop()
	_horn.stream = BELL if _by_foot() else HORN
	_horn.pitch_scale = _vehicle.spec.horn_pitch


func _by_foot() -> bool:
	return _vehicle.spec.engine == "pedals"


func honk() -> void:
	if not _horn.playing:
		_horn.play()


func bang(strength: float) -> void:
	_once(_bang, clampf(1.25 - strength * 0.02, 0.75, 1.2))


func smash() -> void:
	_once(_smash, randf_range(0.85, 1.25))


func drop() -> void:
	_once(_drop, 1.0)


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	var box := _vehicle.gearbox
	# Between two gears the foot is off the gas.
	var push := 0.0 if box.is_shifting() or box.is_stalling() else maxf(_vehicle.throttle, 1.0 if _vehicle.boost else 0.0)
	_effort = move_toward(_effort, push, delta * 9.0)
	var rate := lerpf(SLOWEST, FASTEST, clampf(box.rpm, 0.08, 1.12))
	# How much of each band, so that together they are always equally loud.
	var up := clampf(inverse_lerp(44.0, 74.0, rate), 0.0, 1.0)
	var top := clampf(inverse_lerp(104.0, 146.0, rate), 0.0, 1.0)
	var parts := [1.0 - up, up * (1.0 - top), top]
	var loud := ENGINE_VOLUME * (0.55 + 0.45 * clampf(box.rpm, 0.0, 1.0)) * (0.0 if _by_foot() else 1.0)
	var pace := absf(_vehicle.forward_speed) / 6.0
	var turning := _by_foot() and pace > 0.12
	if _pedals.stream_paused == turning:
		_pedals.stream_paused = not turning
	if turning:
		_pedals.pitch_scale = clampf(pace, 0.35, 2.6)
		set_volume(_pedals, linear_to_db(0.12 + 0.2 * _effort))
	for band in 3:
		for hard in 2:
			var level: float = sqrt(float(parts[band]) * (_effort if hard == 1 else 1.0 - _effort)) * loud * (1.0 if hard == 1 else 0.7)
			var player := _bands[band * 2 + hard]
			# A silent player costs nothing.
			var silent := level < 0.004
			if player.stream_paused != silent:
				player.stream_paused = silent
			if not silent:
				player.pitch_scale = rate / float(RATES[band]) * _vehicle.spec.engine_pitch
				set_volume(player, linear_to_db(level))
	var slide := 0.0
	if _vehicle.grounded_wheels >= 2 and absf(_vehicle.forward_speed) > 3.0:
		slide = clampf((absf(_vehicle.slip_speed) - 1.5) / 5.0, 0.0, 1.0)
	if box.revving:
		slide = maxf(slide, 0.35 * box.rpm)
	if _skid.stream_paused != (slide < 0.01):
		_skid.stream_paused = slide < 0.01
	if slide >= 0.01:
		set_volume(_skid, linear_to_db(slide * 0.4))
		_skid.pitch_scale = 0.9 + slide * 0.2


## Change a volume only when one can hear the difference. Every change costs memory in the
## audio engine, and the audio thread may still be reading the old value.
static func set_volume(player: AudioStreamPlayer, volume: float) -> void:
	if absf(player.volume_db - volume) > 0.7:
		player.volume_db = volume


func _once(player: AudioStreamPlayer, pitch: float) -> void:
	player.pitch_scale = pitch
	player.play()


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := _player(CitySound.make_loop(stream), -60.0)
	player.play()
	player.stream_paused = true
	return player


func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player
