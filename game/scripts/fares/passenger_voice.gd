class_name PassengerVoice
extends AudioStreamPlayer
## The reactions of the passengers, spoken. The files are named after the line in the text file.
## Lines with a place in them have no recording and stay on the screen only.

const PATH := "res://assets/audio/voices/%s_%s.ogg"

var _voices := {}


func setup(game: FareGame) -> void:
	_voices = game.rules.voices
	volume_db = -4.0
	game.said.connect(func(who: String, key: String, _place: String) -> void: speak(who, key))


func speak(who: String, key: String) -> void:
	var voice: Array = _voices.get(who, ["m", 1.0])
	var path := PATH % [key.to_lower(), voice[0]]
	if not ResourceLoader.exists(path):
		path = PATH % [key.to_lower(), "f" if voice[0] == "m" else "m"]
		if not ResourceLoader.exists(path):
			return
	stream = load(path)
	# One voice for everybody would be strange, so each one is a bit higher or lower.
	pitch_scale = float(voice[1])
	play()
