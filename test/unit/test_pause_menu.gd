extends GutTest
## Pause menu (Esc), saved fullscreen setting, controls list.

const TMP_SETTINGS: String = "user://test_settings.cfg"


func after_each() -> void:
	if FileAccess.file_exists(TMP_SETTINGS):
		DirAccess.remove_absolute(TMP_SETTINGS)


func _key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _menu() -> Array:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	add_child_autofree(driver)
	var display: DisplayMode = DisplayMode.new()
	display.settings_path = TMP_SETTINGS
	add_child_autofree(display)
	var menu: PauseMenu = PauseMenu.new()
	menu.driver = driver
	menu.display_mode = display
	add_child_autofree(menu)
	return [driver, display, menu]


func test_esc_pauses_the_sim_and_esc_again_resumes() -> void:
	var parts: Array = _menu()
	var driver: SimDriver = parts[0]
	var menu: PauseMenu = parts[2]
	await get_tree().process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	assert_true(menu.is_open())
	assert_true(driver.paused, "the sim stops while the menu is open")
	var tick: int = driver.world.tick
	await wait_physics_frames(3)
	assert_eq(driver.world.tick, tick, "no ticks while paused")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	assert_false(menu.is_open())
	assert_false(driver.paused, "resumes")


func test_a_press_made_in_the_menu_does_not_reach_the_sim() -> void:
	var parts: Array = _menu()
	var driver: SimDriver = parts[0]
	var menu: PauseMenu = parts[2]
	await get_tree().process_frame
	menu.open()
	_key(KEY_UP, true)
	_key(KEY_UP, false)
	await get_tree().process_frame
	menu.close()
	driver.paused = true
	driver.step_once()
	assert_true(driver.world.fighters[0].is_grounded(), "↑ in the menu did not become a jump")


func test_fullscreen_is_saved_and_loaded() -> void:
	var parts: Array = _menu()
	var display: DisplayMode = parts[1]
	var menu: PauseMenu = parts[2]
	await get_tree().process_frame
	var before: bool = display.is_fullscreen()
	menu.toggle_fullscreen()
	assert_ne(display.is_fullscreen(), before)
	assert_eq(GameSettings.load_from(TMP_SETTINGS).fullscreen, not before, "saved")
	var button: Button = menu.find_child("FullscreenButton", true, false) as Button
	assert_eq(button.text, "Fullscreen: %s" % ("On" if not before else "Off"))


func test_invalid_settings_keep_the_default() -> void:
	var file: FileAccess = FileAccess.open(TMP_SETTINGS, FileAccess.WRITE)
	file.store_string("[display]\nfullscreen=\"maybe\"\n")
	file.close()
	assert_true(GameSettings.load_from(TMP_SETTINGS).fullscreen, "an invalid value keeps the default")
	assert_true(GameSettings.load_from("user://does_not_exist.cfg").fullscreen, "no file: defaults")


func test_the_controls_list_shows_the_bound_keys() -> void:
	var text: String = PauseMenu.controls_text()
	assert_string_contains(text, "Z      kick")
	assert_string_contains(text, "X      arrows")
	assert_string_contains(text, "A      skill 1")
	assert_string_contains(text, "F5")
