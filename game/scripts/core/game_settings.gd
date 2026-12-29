class_name GameSettings
extends RefCounted
## Player settings, saved on the phone. Nodes in the "settings" group get
## apply_settings() after every change.

enum Quality { LOW, MEDIUM, HIGH }
enum Steering { PAD, ARROWS, TILT }

const PATH := "user://settings.cfg"

static var quality := Quality.MEDIUM
static var steering := Steering.PAD
static var language := "es"
static var sound := true
static var radio := true
## The id of a station of data/radio/stations.json.
static var station := "polvareda"
static var show_stats := true
static var vibration := true
static var minimap := true
## Start with the main menu. The automatic checks go straight to the street.
static var title := true
## Rain.Weather: it rains now and then, all the time, or never.
static var weather := 0
## The practice block instead of the real streets.
static var practice := false


static func load_file(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	quality = clampi(int(file.get_value("video", "quality", quality)), 0, 2) as Quality
	steering = clampi(int(file.get_value("input", "steering", steering)), 0, 2) as Steering
	language = "en" if file.get_value("game", "language", language) == "en" else "es"
	sound = bool(file.get_value("audio", "sound", sound))
	radio = bool(file.get_value("audio", "radio", radio))
	station = str(file.get_value("audio", "station", station))
	weather = clampi(int(file.get_value("game", "weather", weather)), 0, 2)
	practice = bool(file.get_value("game", "practice", practice))
	vibration = bool(file.get_value("input", "vibration", vibration))
	minimap = bool(file.get_value("video", "minimap", minimap))
	show_stats = bool(file.get_value("video", "show_stats", show_stats))


static func save_file(path := PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("video", "quality", int(quality))
	file.set_value("video", "show_stats", show_stats)
	file.set_value("video", "minimap", minimap)
	file.set_value("input", "steering", int(steering))
	file.set_value("input", "vibration", vibration)
	file.set_value("game", "language", language)
	file.set_value("game", "practice", practice)
	file.set_value("game", "weather", weather)
	file.set_value("audio", "sound", sound)
	file.set_value("audio", "radio", radio)
	file.set_value("audio", "station", station)
	if file.save(path) != OK:
		push_warning("Settings could not be saved")


## Size of the 3D picture compared to the screen.
static func resolution() -> float:
	return [0.6, 0.8, 1.0][quality]


static func apply(tree: SceneTree) -> void:
	TranslationServer.set_locale(language)
	AudioServer.set_bus_mute(0, not sound)
	var view := tree.root
	view.scaling_3d_scale = resolution()
	view.msaa_3d = Viewport.MSAA_2X if quality == Quality.HIGH else Viewport.MSAA_DISABLED
	for lines: Node3D in tree.get_nodes_in_group("outlines"):
		lines.visible = quality != Quality.LOW
	tree.call_group("settings", "apply_settings")
