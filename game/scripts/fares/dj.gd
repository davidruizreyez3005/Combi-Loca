class_name Dj
extends AudioStreamPlayer
## After a good combo El Rolas grabs the microphone: a greeting for whoever is on board, or for the
## crew. It comes out of the speakers on the roof, and it charges El Sonido a little.

signal greeted(key: String)

const PATH := "res://assets/audio/voices/%s.ogg"
const WHO := "STORY_WHO_ROLAS"
## He waits for the others to finish, but a greeting that comes too late is no good.
const PATIENCE := 8.0

var rules := {}

var _fares: FareGame
var _hud: FareHud
var _wait := 0.0
var _key := ""
var _late := 0.0


func setup(fares: FareGame, hud: FareHud) -> void:
	_fares = fares
	_hud = hud
	volume_db = -3.0
	refit()
	fares.style.banked.connect(_on_banked)


## After a visit to the workshop.
func refit() -> void:
	rules = Workshop.improved(_fares.rules.dj, "dj")


func _on_banked(points: int, tricks: int) -> void:
	if _wait > 0.0 or _key != "" or tricks < int(rules.tricks) or points < int(rules.points):
		return
	_key = Speech.pick("DJ_CREW")
	if _fares.ride != null and randf() > float(rules.crew):
		var own := "DJ_" + _fares.ride.kind.to_upper()
		if Speech.spanish(own) != own:
			_key = own
	_late = PATIENCE


func _process(delta: float) -> void:
	_wait -= delta
	if _key == "":
		return
	_late -= delta
	if _late <= 0.0:
		_key = ""
	elif not _hud.talking():
		_greet()


func _greet() -> void:
	var key := _key
	_key = ""
	_wait = float(rules.pause)
	_hud.say(WHO, key, "", 2)
	var path := PATH % key.to_lower()
	if ResourceLoader.exists(path):
		stream = load(path)
		play()
		_hud.talk_for(stream.get_length() + 0.3)
	if not _fares.sonido.active:
		_fares.sonido.charge = minf(_fares.sonido.charge + float(rules.charge), 1.0)
	greeted.emit(key)
