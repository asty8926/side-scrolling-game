extends GutTest
## PracticeHud: always-on input display in the training room.


func after_each() -> void:
	SimDriver.setup_override = &""


func test_the_hud_is_only_shown_in_the_training_room() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"training"
	add_child_autofree(driver)
	var hud: PracticeHud = PracticeHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await wait_physics_frames(1)
	hud._process(0.0)
	assert_true(hud.visible, "shown in practice")
	driver.change_setup(&"town")
	hud._process(0.0)
	assert_false(hud.visible, "hidden in town")
	SimDriver.setup_override = &""


func test_the_input_strip_shows_a_kick() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"training"
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var hud: PracticeHud = PracticeHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await get_tree().process_frame
	driver.world.step([InputFrame.from_held(0, 0, InputFrame.Z)] as Array[InputFrame])
	hud.refresh(driver.world)
	var inputs: Label = hud.get_node("Root/Inputs") as Label
	var move: Label = hud.get_node("Root/Move") as Label
	var title: Label = hud.get_node("Root/Title") as Label
	assert_string_contains(inputs.text, KeyLabel.for_action(&"attack_z"))
	assert_string_contains(move.text, "ranger")
	assert_string_contains(title.text, "Practice")
