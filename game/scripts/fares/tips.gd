class_name Tips
extends Node
## Short advice for new drivers, one piece at a time and each of them only once. What they already
## found out by themselves is not explained.

## In this order. The texts are TIP_ and the name.
const ALL := ["drift", "sonido", "near", "story", "garage", "map", "water", "workshop"]
const WHO := "TIP_WHO"
## Seconds between two of them, and before the first one.
const PAUSE := 28.0
const FIRST := 9.0

var _fares: FareGame
var _story: StoryGame
var _respeto: Respeto
var _hud: FareHud
var _wait := FIRST


func setup(fares: FareGame, story: StoryGame, respeto: Respeto, hud: FareHud) -> void:
	_fares = fares
	_story = story
	_respeto = respeto
	_hud = hud
	fares.style.scored.connect(func(kind: String, _points: int) -> void:
		if kind.begins_with("STYLE_DRIFT"):
			_learned("drift")
		elif kind.begins_with("STYLE_NEAR"):
			_learned("near"))
	fares.sonido.started.connect(_learned.bind("sonido"))


static func _learned(tip: String) -> void:
	if not tip in SaveGame.tips:
		SaveGame.tips.append(tip)


func _process(delta: float) -> void:
	_wait -= delta
	# Not in a mission, and not while somebody talks.
	if _wait > 0.0 or _story.is_active() or _hud.talking():
		return
	_wait = 1.0
	for tip: String in ALL:
		if not tip in SaveGame.tips and is_time(tip):
			if _hud.say(WHO, "TIP_" + tip.to_upper(), "", 1):
				_hud.talk_for(6.5)
				_learned(tip)
				SaveGame.save_file()
				_wait = PAUSE
			return


func is_time(tip: String) -> bool:
	match tip:
		"drift": return _fares.ride != null
		"sonido": return _fares.sonido.can_start()
		"near": return _fares.ride != null and SaveGame.trips >= 1
		"story": return _fares.ride == null and SaveGame.trips >= 2 and SaveGame.story.is_empty()
		"garage": return _fares.ride == null and _can_buy()
		"map": return _fares.ride == null and SaveGame.trips >= 4
		"workshop": return _fares.ride == null and SaveGame.trips >= 3 and SaveGame.upgrades.is_empty() and SaveGame.money >= Workshop.cheapest(SaveGame.vehicle)
		"water": return _fares.rain != null and _fares.rain.is_flooded()
	return false


func _can_buy() -> bool:
	for id: String in VehicleSpec.IDS:
		if not id in SaveGame.garage:
			var spec := VehicleSpec.load_id(id)
			return SaveGame.money >= spec.price and _respeto.stars() >= spec.stars
	return false
