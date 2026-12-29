class_name Radio
extends Node
## The radio of the vehicle, with several stations: jingle, the host says something, the name of
## the song, the song, and again. The songs are original. The hosts have one sound file for each
## of their lines.

## The host talks. The key is a line of the text file.
signal spoke(who: String, key: String)
## Another station, or none with an empty id.
signal tuned(id: String)

const DATA_PATH := "res://data/radio/stations.json"
const MUSIC_PATH := "res://assets/audio/radio/%s.ogg"
const MUSIC_VOLUME := -6.0
const VOICE_PATH := "res://assets/audio/radio/voice/%s.ogg"
const VOICE_VOLUME := -4.0
## El Sonido turns everything up.
const BOOST_VOLUME := 0.0
## The host waits until the passenger has finished, but not forever.
const PATIENCE := 9.0
## The host also talks over the music now and then.
const CHAT_EVERY := [38.0, 60.0]

## Returns true while someone else talks.
var is_busy := func() -> bool: return false

## Louder while El Sonido pushes.
var boost := false
## Another music plays, for example the one of the baile.
var hushed := false:
	set(value):
		if value and not hushed:
			_silence()
		hushed = value
var _station := {}
var _music := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
var _order: Array = []
## The number of the song in the list of the station, from 1.
var _song := 0
var _steps: Array[String] = []
var _pause := 0.6
var _waited := 0.0
var _chat := 45.0
var _playing_song := false
var _volume := MUSIC_VOLUME


## Seconds of the song that one hears right now. It follows the sound without its little jumps.
var _heard := 0.0
var _latency := 0.0
var _beats: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary).beats


static func stations() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary).stations


## The next station of the dial. After the last one the radio is off, and then it starts again.
static func turn_dial() -> void:
	var all := stations()
	var now := all.find_custom(func(item: Dictionary) -> bool: return item.id == GameSettings.station)
	if not GameSettings.radio:
		GameSettings.radio = true
		GameSettings.station = all[0].id
	elif now + 1 < all.size():
		GameSettings.station = all[now + 1].id
	else:
		GameSettings.radio = false


static func name_key(id: String) -> String:
	return "RADIO_" + id.to_upper()


func _ready() -> void:
	add_to_group("settings")
	_music.volume_db = MUSIC_VOLUME
	_voice.volume_db = VOICE_VOLUME
	add_child(_music)
	add_child(_voice)
	for item: Dictionary in stations():
		if _station.is_empty() or item.id == GameSettings.station:
			_station = item
	GameSettings.station = _station.id
	apply_settings()


func apply_settings() -> void:
	if not GameSettings.radio:
		if _playing_song or _music.playing or _voice.playing:
			tuned.emit("")
		_silence()
	elif GameSettings.station != _station.id:
		_silence()
		_station = stations().filter(func(item: Dictionary) -> bool: return item.id == GameSettings.station)[0]
		_order.clear()
		_song = 0
		# First the noise between two stations, and then a song that has been playing for a while.
		_steps = ["noise", "join"]
		_pause = 0.0
		tuned.emit(_station.id)


func _silence() -> void:
	_music.stop()
	_voice.stop()
	_steps.clear()
	_playing_song = false
	_waited = 0.0
	_pause = 0.6


func current_song() -> String:
	return MUSIC_PATH % _station.songs[_song - 1] if _playing_song else ""


## How many bounces the song is old, for everything that moves with the music. Less than 0 without one.
func groove() -> float:
	if not _playing_song or not _music.playing or hushed:
		return -1.0
	var beat: Array = _beats.get(_station.songs[_song - 1], [100, 1])
	return maxf(_heard, 0.0) * float(beat[0]) / 60.0 / float(beat[1])


func _process(delta: float) -> void:
	if not GameSettings.radio or hushed:
		return
	if _playing_song and _music.playing:
		var now := _music.get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
		_heard += delta
		_heard = now if absf(now - _heard) > 0.09 else lerpf(_heard, now, 0.06)
	# The music goes down while the host or a passenger talks.
	var quiet: bool = _voice.playing or is_busy.call()
	var wanted := BOOST_VOLUME if boost else MUSIC_VOLUME - (7.0 if quiet else 0.0)
	_volume = move_toward(_volume, wanted, delta * (60.0 if boost else 20.0))
	VehicleAudio.set_volume(_music, _volume)
	if _music.playing:
		_chat -= delta
		if _playing_song and _chat <= 0.0 and not boost and not is_busy.call() and _music.stream.get_length() - _music.get_playback_position() > 14.0:
			_chat = randf_range(CHAT_EVERY[0], CHAT_EVERY[1])
			_talk(Speech.pick(name_key(_station.id) + "_LINE"))
		return
	if _voice.playing:
		return
	_pause -= delta
	if _pause > 0.0:
		return
	if _steps.is_empty():
		_steps = ["jingle", "line", "song"]
	if _steps[0] == "line" and is_busy.call() and _waited < PATIENCE:
		_waited += delta
		return
	_waited = 0.0
	_pause = 0.35
	_playing_song = false
	match _steps.pop_front():
		"noise":
			_play(MUSIC_PATH % "tuning")
			_pause = 0.0
		"jingle": _play(MUSIC_PATH % _station.jingle)
		"line": _talk(Speech.pick(name_key(_station.id) + "_LINE"))
		"join":
			_start_song()
			_music.seek(_music.stream.get_length() * randf_range(0.12, 0.5))
			# The host says hello soon.
			_chat = randf_range(3.0, 7.0)
		"song":
			_start_song()
			_chat = randf_range(CHAT_EVERY[0], CHAT_EVERY[1])
			# The host talks over the first bars, like on a real station.
			_talk("%s_SONG_%d" % [name_key(_station.id), _song])


func _start_song() -> void:
	if _order.is_empty():
		_order = range(1, _station.songs.size() + 1)
		_order.shuffle()
		if _order.size() > 1 and _order[0] == _song:
			_order.push_back(_order.pop_front())
	_song = _order.pop_front()
	_playing_song = true
	# Asking for it takes time, so only once for each song.
	_latency = AudioServer.get_output_latency()
	_play(current_song())


func _play(path: String) -> void:
	_music.stream = load(path)
	_music.play()


func _talk(key: String) -> void:
	if key == "":
		return
	var path := VOICE_PATH % key.to_lower()
	if ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.play()
	spoke.emit(name_key(_station.id), key)
