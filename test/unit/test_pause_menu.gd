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


func _menu() -> Array[Node]:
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
	return [driver, display, menu] as Array[Node]


func test_esc_pauses_the_sim_and_esc_again_resumes() -> void:
	var parts: Array[Node] = _menu()
	var driver: SimDriver = parts[0] as SimDriver
	var menu: PauseMenu = parts[2] as PauseMenu
	await get_tree().process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	assert_true(menu.is_open())
	assert_true(driver.menu_paused, "the sim stops while the menu is open")
	var tick: int = driver.world.tick
	await wait_physics_frames(3)
	assert_eq(driver.world.tick, tick, "no ticks while paused")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await get_tree().process_frame
	assert_false(menu.is_open())
	assert_false(driver.menu_paused, "resumes")
	assert_false(driver.paused, "the debug pause was never touched")


func test_a_press_made_in_the_menu_does_not_reach_the_sim() -> void:
	var parts: Array[Node] = _menu()
	var driver: SimDriver = parts[0] as SimDriver
	var menu: PauseMenu = parts[2] as PauseMenu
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
	var parts: Array[Node] = _menu()
	var display: DisplayMode = parts[1] as DisplayMode
	var menu: PauseMenu = parts[2] as PauseMenu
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
	assert_string_contains(text, "kick (Z strings)")
	assert_string_contains(text, "arrows (X strings)")
	assert_string_contains(text, "skill 1")
	assert_string_contains(text, "F5")
	assert_string_contains(text, "Start")
	assert_string_contains(text, "LB")


func test_debug_pause_and_step_cannot_run_the_sim_behind_the_menu() -> void:
	var parts: Array[Node] = _menu()
	var driver: SimDriver = parts[0] as SimDriver
	var menu: PauseMenu = parts[2] as PauseMenu
	await get_tree().process_frame
	menu.open()
	var tick: int = driver.world.tick
	for key: Key in [KEY_F2, KEY_F3, KEY_F2]:
		_key(key, true)
		_key(key, false)
		await wait_physics_frames(2)
	assert_eq(driver.world.tick, tick, "F2/F3 are ignored while the menu is open")
	assert_false(driver.paused, "and leave the debug pause alone")
	menu.close()
	await wait_physics_frames(2)
	assert_gt(driver.world.tick, tick, "runs again after closing")


func test_f11_refreshes_the_open_menu_label() -> void:
	var parts: Array[Node] = _menu()
	var display: DisplayMode = parts[1] as DisplayMode
	var menu: PauseMenu = parts[2] as PauseMenu
	await get_tree().process_frame
	menu.open()
	var button: Button = menu.find_child("FullscreenButton", true, false) as Button
	var before: bool = display.is_fullscreen()
	_key(KEY_F11, true)
	_key(KEY_F11, false)
	await get_tree().process_frame
	assert_ne(display.is_fullscreen(), before, "F11 reaches DisplayMode with the menu open")
	assert_eq(button.text, "Fullscreen: %s" % ("On" if display.is_fullscreen() else "Off"))


func test_a_failed_save_is_reported_and_the_mode_still_changes() -> void:
	var display: DisplayMode = DisplayMode.new()
	display.settings_path = "user://no_such_dir/deeper/settings.cfg"
	add_child_autofree(display)
	var before: bool = display.is_fullscreen()
	display.set_fullscreen(not before)
	assert_ne(display.last_save_error, OK, "the failed save is reported")
	assert_eq(display.is_fullscreen(), not before, "the mode still changes")


func test_views_hold_the_last_tick_while_the_menu_is_open() -> void:
	var parts: Array[Node] = _menu()
	var driver: SimDriver = parts[0] as SimDriver
	var menu: PauseMenu = parts[2] as PauseMenu
	await get_tree().process_frame
	menu.open()
	assert_eq(SimDriver.view_fraction(driver), 1.0, "no interpolation drift behind the menu")
	menu.close()
	assert_eq(SimDriver.view_fraction(driver), 1.0, "closing between ticks keeps the last-tick picture")
	driver.step_once()
	assert_eq(SimDriver.view_fraction(driver), Engine.get_physics_interpolation_fraction(), "normal after the first resumed tick")


func test_a_fighter_view_never_steps_back_when_the_menu_closes_between_ticks() -> void:
	var parts: Array[Node] = _menu()
	var driver: SimDriver = parts[0] as SimDriver
	var menu: PauseMenu = parts[2] as PauseMenu
	var view: FighterView = FighterView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	driver.step_once()
	driver.world.fighters[0].x += 500
	driver.step_once()
	assert_ne(view._previous, view._current, "the view is between two different ticks")
	menu.open()
	view._process(0.0)
	var held: Vector3 = view.position
	menu.close()
	view._process(0.0)
	assert_eq(view.position, held, "same picture until a new tick")
	assert_eq(held, view._current, "the picture is the last tick")



func test_class_opens_the_class_window() -> void:
	var parts: Array[Node] = _menu()
	var menu: PauseMenu = parts[2] as PauseMenu
	var window: ClassWindow = ClassWindow.new()
	window.swallow_input = false
	window.auto_offer = false
	add_child_autofree(window)
	menu.class_window = window
	await get_tree().process_frame
	menu.open()
	var button: Button = menu.find_child("ClassButton", true, false) as Button
	assert_not_null(button)
	assert_eq(button.text, "Class")
	menu.open_class_window()
	assert_false(menu.is_open())
	assert_true(window.is_open())
