extends GutTest


func after_each() -> void:
	for action: StringName in InputSampler.ACTIONS:
		Input.action_release(action)


func test_all_gameplay_bindings_are_physical_only() -> void:
	for action: StringName in InputSampler.ACTIONS:
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		assert_gt(events.size(), 1, "%s also has a gamepad binding" % action)
		var key: InputEventKey = events[0] as InputEventKey
		assert_not_null(key, "%s starts with a physical key" % action)
		assert_ne(key.physical_keycode, 0)
		assert_eq(key.keycode, 0)
		assert_eq(key.unicode, 0)
		var pads: int = 0
		for event: InputEvent in events:
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				pads += 1
		assert_gt(pads, 0, "%s has a joypad event" % action)


func test_primary_is_physical_z_not_a_and_ctrl_is_left() -> void:
	var z: InputEventKey = InputMap.action_get_events(&"attack_z")[0] as InputEventKey
	assert_eq(z.physical_keycode, KEY_Z)
	var ctrl: InputEventKey = InputMap.action_get_events(&"awaken")[0] as InputEventKey
	assert_eq(ctrl.physical_keycode, KEY_CTRL)
	assert_eq(ctrl.location, KEY_LOCATION_LEFT)
	var physical_a: InputEventKey = InputEventKey.new()
	physical_a.physical_keycode = KEY_Q  # French AZERTY's A is physical Q
	physical_a.pressed = true
	assert_false(physical_a.is_action_pressed(&"attack_z"))
	assert_false(physical_a.is_action_pressed(&"left"))


func test_debug_record_is_f9() -> void:
	var key: InputEventKey = InputMap.action_get_events(&"debug_record_replay")[0] as InputEventKey
	assert_eq(key.physical_keycode, KEY_F9)


func test_sampler_builds_edges_only_once_per_tick() -> void:
	var sampler: InputSampler = autofree(InputSampler.new())
	Input.action_press(&"attack_z")
	var a: InputFrame = sampler.sample_tick()
	var b: InputFrame = sampler.sample_tick()
	assert_eq(a.held, InputFrame.Z)
	assert_eq(a.pressed, InputFrame.Z)
	assert_eq(b.pressed, 0)
	Input.action_release(&"attack_z")
	var c: InputFrame = sampler.sample_tick()
	assert_eq(c.held, 0)
	assert_eq(c.released, InputFrame.Z)


func test_sampler_does_not_lose_a_subtick_press_release() -> void:
	var sampler: InputSampler = autofree(InputSampler.new())
	var event: InputEventAction = InputEventAction.new()
	event.action = &"attack_z"
	event.pressed = true
	sampler._input(event)
	event.pressed = false
	sampler._input(event)
	var frame: InputFrame = sampler.sample_tick()
	assert_eq(frame.held, 0)
	assert_eq(frame.pressed, InputFrame.Z)
	assert_eq(frame.released, InputFrame.Z)


func test_key_label_has_headless_fallback() -> void:
	assert_ne(KeyLabel.for_action(&"attack_z"), "?")
	assert_eq(KeyLabel.for_action(&"missing_action"), "?")


func test_debug_keys_f1_to_f4() -> void:
	var expected: Dictionary[StringName, Key] = {&"debug_overlay": KEY_F1, &"debug_pause": KEY_F2, &"debug_step": KEY_F3, &"debug_reset": KEY_F4, &"debug_kd_gauge": KEY_F5, &"pause_menu": KEY_ESCAPE}
	for action: StringName in expected:
		var key: InputEventKey = InputMap.action_get_events(action)[0] as InputEventKey
		assert_eq(key.physical_keycode, expected[action], "%s physical key" % action)



func test_a_gamepad_face_button_kicks_through_the_sampler() -> void:
	var sampler: InputSampler = autofree(InputSampler.new())
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.device = 0
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	assert_true(press.is_action_pressed(&"attack_z"))
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	sampler._input(press)
	var frame: InputFrame = sampler.sample_tick()
	assert_eq(frame.pressed, InputFrame.Z)
	assert_eq(frame.held, InputFrame.Z)
	var release: InputEventJoypadButton = InputEventJoypadButton.new()
	release.device = 0
	release.button_index = JOY_BUTTON_A
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	Input.action_release(&"attack_z")
	var after: InputFrame = sampler.sample_tick()
	assert_eq(after.held, 0)
	assert_eq(after.released, InputFrame.Z)


func test_the_left_stick_and_dpad_both_walk() -> void:
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	assert_true(stick.is_action_pressed(&"left"), "full left tilt is a left walk")
	var dpad: InputEventJoypadButton = InputEventJoypadButton.new()
	dpad.device = 0
	dpad.button_index = JOY_BUTTON_DPAD_RIGHT
	dpad.pressed = true
	assert_true(dpad.is_action_pressed(&"right"))
	assert_false(dpad.is_action_pressed(&"left"))


func test_the_pause_menu_lists_the_gamepad_buttons() -> void:
	var text: String = PauseMenu.controls_text()
	assert_string_contains(text, "A")
	assert_string_contains(text, "Start")
	assert_string_contains(text, "LB")
	assert_ne(KeyLabel.for_action(&"attack_z"), "?", "the kick still has a keyboard label")



func test_a_left_stick_tilt_does_not_release_right() -> void:
	var sampler: InputSampler = autofree(InputSampler.new())
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	sampler._input(stick)
	var frame: InputFrame = sampler.sample_tick()
	assert_eq(frame.pressed & InputFrame.RIGHT, 0)
	assert_eq(frame.released & InputFrame.RIGHT, 0, "tilting left must not invent a right release")
	assert_eq(frame.held & InputFrame.RIGHT, 0)
