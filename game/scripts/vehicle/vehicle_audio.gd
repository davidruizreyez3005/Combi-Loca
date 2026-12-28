class_name VehicleAudio
extends Node
## Engine, skid, horn and bump sounds. All files are labeled placeholders.

const ENGINE: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_loop.wav")
const ENGINE_LOAD: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_load_loop.wav")
const SKID: AudioStreamWAV = preload("res://assets/audio/placeholder_skid_loop.wav")
const HORN: AudioStreamWAV = preload("res://assets/audio/placeholder_horn.wav")
const THUMP: AudioStreamWAV = preload("res://assets/audio/placeholder_thump.wav")
const GEARS := 4

var _vehicle: ArcadeVehicle
var _engine: AudioStreamPlayer
var _load: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _thump: AudioStreamPlayer
var _pitch := 0.7
var _effort := 0.0


func setup(vehicle: ArcadeVehicle) -> void:
	_vehicle = vehicle
	for loop: AudioStreamWAV in [ENGINE, ENGINE_LOAD, SKID]:
		CitySound.make_loop(loop)
	_engine = _player(ENGINE, -14.0)
	_load = _player(ENGINE_LOAD, -60.0)
	_skid = _player(SKID, -60.0)
	_horn = _player(HORN, -5.0)
	_thump = _player(THUMP, -4.0)
	_engine.play()
	_load.play()
	_skid.play()
	vehicle.crashed.connect(func(_impact: float) -> void: _thump.play())
	vehicle.landed.connect(func(_time: float) -> void: _thump.play())


func honk() -> void:
	if not _horn.playing:
		_horn.play()


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	# Fake gears: the pitch climbs, drops, and climbs again.
	var ratio := clampf(absf(_vehicle.forward_speed) / _vehicle.spec.max_speed, 0.0, 0.999)
	var gear := floorf(ratio * GEARS)
	var rev := ratio * GEARS - gear
	var target := 0.7 + 0.55 * _vehicle.throttle * 0.4 + rev * 0.7 + gear * 0.12
	_pitch = lerpf(_pitch, target, 1.0 - exp(-8.0 * delta))
	_engine.pitch_scale = _pitch
	# The rough sound takes over when the driver steps on it.
	_effort = move_toward(_effort, _vehicle.throttle, delta * 4.0)
	_load.pitch_scale = _pitch
	set_volume(_engine, linear_to_db(0.2 - 0.08 * _effort))
	set_volume(_load, linear_to_db(maxf(0.22 * _effort, 0.001)))
	var slide := 0.0
	if _vehicle.grounded_wheels >= 2 and absf(_vehicle.forward_speed) > 3.0:
		slide = clampf((absf(_vehicle.slip_speed) - 1.5) / 5.0, 0.0, 1.0)
	set_volume(_skid, linear_to_db(maxf(slide * 0.4, 0.001)))
	_skid.pitch_scale = 0.9 + slide * 0.2


## Change a volume only when one can hear the difference. Every change costs memory in the
## audio engine, and the audio thread may still be reading the old value.
static func set_volume(player: AudioStreamPlayer, volume: float) -> void:
	if absf(player.volume_db - volume) > 0.7:
		player.volume_db = volume


func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player
