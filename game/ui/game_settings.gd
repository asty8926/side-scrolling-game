class_name GameSettings
extends RefCounted
## Player settings saved in user://settings.cfg (view and app only, never the
## sim). Validated at load: a missing or invalid file or value keeps the
## default, with a warning, and never crashes.

const PATH: String = "user://settings.cfg"

## Borderless fullscreen (true) or a 1920x1080 window.
var fullscreen: bool = true
## Sound effects volume, 0 (off) to 100.
var volume: int = 80


## Loads `path` (default PATH); defaults for anything missing or invalid.
static func load_from(path: String = PATH) -> GameSettings:
	var settings: GameSettings = GameSettings.new()
	if not FileAccess.file_exists(path):
		return settings
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		push_warning("GameSettings: cannot read %s, using defaults" % path)
		return settings
	var value: Variant = config.get_value("display", "fullscreen", settings.fullscreen)
	if value is bool:
		settings.fullscreen = value
	else:
		push_warning("GameSettings: display/fullscreen must be true or false in %s, keeping %s" % [path, settings.fullscreen])
	var level: Variant = config.get_value("audio", "volume", settings.volume)
	if level is int and level >= 0 and level <= 100:
		settings.volume = level
	else:
		push_warning("GameSettings: audio/volume must be a whole number from 0 to 100 in %s, keeping %d" % [path, settings.volume])
	return settings


## Writes the settings to `path` (default PATH). Returns the error code.
func save_to(path: String = PATH) -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("audio", "volume", volume)
	return config.save(path)
