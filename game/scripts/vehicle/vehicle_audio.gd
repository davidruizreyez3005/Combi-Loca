class_name VehicleAudio
extends Node
## Engine, skid, horn and bump sounds. All files are labeled placeholders.

const ENGINE: AudioStreamWAV = preload("res://assets/audio/placeholder_engine_loop.wav")
const SKID: AudioStreamWAV = preload("res://assets/audio/placeholder_skid_loop.wav")
const HORN: AudioStreamWAV = preload("res://assets/audio/placeholder_horn.wav")
const THUMP: AudioStreamWAV = preload("res://assets/audio/placeholder_thump.wav")
const GEARS := 4

var _vehicle: ArcadeVehicle
var _engine: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _thump: AudioStreamPlayer
var _pitch := 0.7


func setup(vehicle: ArcadeVehicle) -> void:
	_vehicle = vehicle
	for loop: AudioStreamWAV in [ENGINE, SKID]:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_engine = _player(ENGINE, -14.0)
	_skid = _player(SKID, -60.0)
	_horn = _player(HORN, -5.0)
	_thump = _player(THUMP, -4.0)
	_engine.play()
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
	_engine.volume_db = lerpf(-17.0, -10.0, _vehicle.throttle)
	var slide := 0.0
	if _vehicle.grounded_wheels >= 2 and absf(_vehicle.forward_speed) > 3.0:
		slide = clampf((absf(_vehicle.slip_speed) - 1.5) / 5.0, 0.0, 1.0)
	_skid.volume_db = linear_to_db(maxf(slide * 0.4, 0.001))
	_skid.pitch_scale = 0.9 + slide * 0.2


func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player
