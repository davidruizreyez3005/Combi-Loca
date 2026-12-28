class_name Radio
extends Node
## A radio station: jingle, the host says something, the name of the song, the song, and again.
## The songs are original. The host has one sound file for each of his lines.

## The host talks. The key is a line of the text file.
signal spoke(who: String, key: String)

const DATA_PATH := "res://data/radio/polvareda.json"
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
var _station := {}
var _music := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
var _order: Array = []
var _song := {}
var _steps: Array[String] = []
var _pause := 0.6
var _waited := 0.0
var _chat := 45.0
var _playing_song := false
var _volume := MUSIC_VOLUME


func _ready() -> void:
	add_to_group("settings")
	_station = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_music.volume_db = MUSIC_VOLUME
	_voice.volume_db = VOICE_VOLUME
	add_child(_music)
	add_child(_voice)
	apply_settings()


func apply_settings() -> void:
	if not GameSettings.radio:
		_music.stop()
		_voice.stop()
		_steps.clear()
		_playing_song = false
		_pause = 0.6


func current_song() -> String:
	return str(_song.get("file", "")) if _playing_song else ""


func _process(delta: float) -> void:
	if not GameSettings.radio:
		return
	# The music goes down while the host or a passenger talks.
	var quiet: bool = _voice.playing or is_busy.call()
	var wanted := BOOST_VOLUME if boost else MUSIC_VOLUME - (7.0 if quiet else 0.0)
	_volume = move_toward(_volume, wanted, delta * (60.0 if boost else 20.0))
	VehicleAudio.set_volume(_music, _volume)
	if _music.playing:
		_chat -= delta
		if _playing_song and _chat <= 0.0 and not boost and not is_busy.call() and _music.stream.get_length() - _music.get_playback_position() > 14.0:
			_chat = randf_range(CHAT_EVERY[0], CHAT_EVERY[1])
			_talk(Speech.pick(_station.lines))
		return
	if _voice.playing:
		return
	_pause -= delta
	if _pause > 0.0:
		return
	if _steps.is_empty():
		_steps = ["jingle", "line", "song"]
		_next_song()
	if _steps[0] == "line" and is_busy.call() and _waited < PATIENCE:
		_waited += delta
		return
	_waited = 0.0
	_pause = 0.35
	_playing_song = false
	match _steps.pop_front():
		"jingle": _play(_station.jingle)
		"line": _talk(Speech.pick(_station.lines))
		"song":
			_playing_song = true
			_chat = randf_range(CHAT_EVERY[0], CHAT_EVERY[1])
			_play(_song.file)
			# He talks over the first bars, like on a real station.
			_talk(_song.line)


func _next_song() -> void:
	if _order.is_empty():
		_order = _station.songs.duplicate()
		_order.shuffle()
		if _order.size() > 1 and _order[0] == _song:
			_order.push_back(_order.pop_front())
	_song = _order.pop_front()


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
	spoke.emit(_station.name_key, key)
