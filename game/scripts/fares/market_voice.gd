class_name MarketVoice
extends AudioStreamPlayer3D
## The people who sell in the tianguis call out while the player drives by. They are recordings of
## computer voices, one for each line LINE_TIANGUIS of the text file.

const PATH := "res://assets/audio/voices/%s_%s.ogg"

var _tianguis: Tianguis
var _vehicle: Node3D
var _wait := 0.0
var _last := -1


func setup(tianguis: Tianguis, vehicle: Node3D) -> void:
	_tianguis = tianguis
	_vehicle = vehicle
	unit_size = 14.0
	max_distance = 70.0
	volume_db = -2.0


func _process(delta: float) -> void:
	_wait -= delta
	if _tianguis.here == "" or _wait > 0.0 or playing:
		return
	_wait = randf_range(1.5, 4.0)
	var lines := Speech.keys("LINE_TIANGUIS")
	var pick := randi() % lines.size()
	if pick == _last:
		pick = (pick + 1) % lines.size()
	_last = pick
	var path := PATH % [lines[pick].to_lower(), ["hombre", "mujer", "don", "dona"].pick_random()]
	if not ResourceLoader.exists(path):
		return
	global_position = _vehicle.global_position + Vector3(randf_range(-7, 7), 1.5, randf_range(-14, 14))
	stream = load(path)
	pitch_scale = randf_range(0.93, 1.07)
	play()
