class_name DisplayMode
extends Node
## View only: 1920x1080 base, launches fullscreen or windowed as saved in
## GameSettings (fullscreen by default); Alt+Enter, F11 or the pause menu
## toggle it and save the choice. Not part of the sim.

## After every mode change (F11, Alt+Enter or the pause menu).
signal fullscreen_changed(on: bool)

const WINDOWED_SIZE: Vector2i = Vector2i(1920, 1080)

## Where the choice is saved (tests point it at a temporary file).
@export var settings_path: String = GameSettings.PATH

## Result of the last settings save (OK, or why the choice was not saved).
var last_save_error: Error = OK

## Headless runs have no real window mode; remember the requested one.
var _headless_fullscreen: bool = true


func _ready() -> void:
	# project.godot stays windowed so headless CI is safe. The playable
	# build fills the screen on launch; Alt+Enter / F11 toggles windowed.
	if DisplayServer.get_name() == "headless" or OS.has_feature("headless"):
		return
	set_fullscreen(GameSettings.load_from(settings_path).fullscreen, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null:
		return
	var toggle: bool = key.physical_keycode == KEY_F11
	if not toggle and key.physical_keycode == KEY_ENTER and key.alt_pressed:
		toggle = true
	if not toggle:
		return
	set_fullscreen(not is_fullscreen())
	get_viewport().set_input_as_handled()


func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return _headless_fullscreen
	var mode: Window.Mode = get_window().mode
	return mode == Window.MODE_FULLSCREEN or mode == Window.MODE_EXCLUSIVE_FULLSCREEN


## Applies the mode; saves it to GameSettings unless `save` is false.
func set_fullscreen(on: bool, save: bool = true) -> void:
	var win: Window = get_window()
	_headless_fullscreen = on
	if DisplayServer.get_name() != "headless":
		if on:
			win.mode = Window.MODE_FULLSCREEN
		else:
			win.mode = Window.MODE_WINDOWED
			win.size = WINDOWED_SIZE
	if save:
		var settings: GameSettings = GameSettings.load_from(settings_path)
		settings.fullscreen = on
		last_save_error = settings.save_to(settings_path)
		if last_save_error != OK:
			# The window keeps the new mode; only the saved preference is stale.
			push_warning("DisplayMode: could not save %s (%s); fullscreen=%s lasts until restart" % [settings_path, error_string(last_save_error), on])
	fullscreen_changed.emit(on)
