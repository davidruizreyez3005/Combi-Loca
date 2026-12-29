class_name CitySound
extends Node3D
## The city around the vehicle: far traffic, birds near trees, dogs, street sellers, the gas
## truck, the bells of the Cathedral and the cumbia of the speaker walls. All files are labeled placeholders.

const CITY: AudioStreamWAV = preload("res://assets/audio/placeholder_city_loop.wav")
const BIRDS: AudioStreamWAV = preload("res://assets/audio/placeholder_birds_loop.wav")
const CUMBIA: AudioStreamOggVorbis = preload("res://assets/audio/radio/speaker_wall_loop.ogg")
const DOG: AudioStreamWAV = preload("res://assets/audio/placeholder_dog.wav")
const CAMOTES: AudioStreamWAV = preload("res://assets/audio/placeholder_camotes.wav")
const PALETAS: AudioStreamWAV = preload("res://assets/audio/placeholder_paletas.wav")
const GAS: AudioStreamOggVorbis = preload("res://assets/audio/voices/story_gas_shout_gasero.ogg")
const CHURCH: AudioStreamWAV = preload("res://assets/audio/placeholder_church.wav")
## Things of the map that make a sound, by the name of their model.
const SOURCES := ["sound_wall", "paletas_cart"]
const MUSIC_REACH := 95.0
const BELL_REACH := 260.0
const CART_REACH := 60.0
const TRUCK_REACH := 95.0
## This many trees around the vehicle is a full choir.
const MANY_TREES := 14.0

## The gas truck is one of the cars.
var traffic: Traffic

var _city: CityMap
var _vehicle: ArcadeVehicle
var _hum: AudioStreamPlayer
var _birds: AudioStreamPlayer
var _birds_volume := -66.0
var _music: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _bell: AudioStreamPlayer3D
var _green := 0.0
var _look := 0.0
var _next := 4.0
var _next_bell := 2.0


func setup(city: CityMap, vehicle: ArcadeVehicle) -> void:
	_city = city
	_vehicle = vehicle
	_hum = _flat(CITY, -19.0)
	_birds = _flat(BIRDS, -60.0)
	_music = _placed(14.0, MUSIC_REACH)
	var wall: AudioStreamOggVorbis = CUMBIA
	wall.loop = true
	_music.stream = wall
	_voice = _placed(16.0, 110.0)
	_bell = _placed(45.0, BELL_REACH)
	_bell.stream = CHURCH
	_hum.play()
	_birds.play()


## WAV files loop only when told so.
static func make_loop(stream: AudioStreamWAV) -> AudioStreamWAV:
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func _process(delta: float) -> void:
	if _city == null:
		return
	var at := _vehicle.global_position
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_green = clampf(_city.trees_near(at) / MANY_TREES, 0.0, 1.0)
		_follow_music(_city.closest_source(at, "sound_wall", MUSIC_REACH))
	# The birds are quiet when the engine is loud, and in the rain.
	var calm := 1.0 - 0.6 * clampf(absf(_vehicle.forward_speed) / 15.0, 0.0, 1.0)
	var volume := linear_to_db(maxf(_green * calm * 0.16 * (1.0 - Toon.rain), 0.0005))
	_birds_volume = move_toward(_birds_volume, volume, delta * 24.0)
	VehicleAudio.set_volume(_birds, _birds_volume)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(6.0, 15.0)
		_call_out(at)
	_next_bell -= delta
	if _next_bell <= 0.0:
		_next_bell = 24.0
		var church: Variant = _city.landmark_at("catedral")
		if church != null and at.distance_to(church) < BELL_REACH:
			_bell.global_position = church + Vector3.UP * 14.0
			_bell.play()


func _follow_music(source: Variant) -> void:
	if source == null:
		_music.stop()
		return
	_music.global_position = source + Vector3.UP * 2.0
	if not _music.playing:
		_music.play()


## Someone on the street makes a sound: a cart that is really there, a dog, or the camotes.
func _call_out(at: Vector3) -> void:
	var cart: Variant = _city.closest_source(at, "paletas_cart", CART_REACH)
	var where := at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(18.0, 40.0) + Vector3.UP
	_voice.stream = DOG
	_voice.pitch_scale = randf_range(0.8, 1.25)
	if cart != null and randf() < 0.6:
		_voice.stream = PALETAS
		where = cart + Vector3.UP
		_voice.pitch_scale = 1.0
	elif randf() < 0.25:
		_voice.stream = CAMOTES
		_voice.pitch_scale = randf_range(0.95, 1.05)
	var truck := _gas_truck(at)
	if truck != null and randf() < 0.75:
		# Everybody knows this call, two streets away.
		_voice.stream = GAS
		_voice.pitch_scale = randf_range(0.92, 1.0)
		where = truck.node.global_position + Vector3.UP * 3.0
		_next = randf_range(4.0, 8.0)
	_voice.global_position = where
	_voice.play()


func _gas_truck(at: Vector3) -> Traffic.Car:
	if traffic != null:
		for car in traffic.cars:
			if car.model.id == "gas_truck" and car.dazed <= 0.0 and car.node.global_position.distance_to(at) < TRUCK_REACH:
				return car
	return null


func _flat(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = make_loop(stream)
	player.volume_db = volume
	add_child(player)
	return player


func _placed(size: float, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = size
	player.max_distance = reach
	player.max_db = 0.0
	player.volume_db = -6.0
	add_child(player)
	return player
