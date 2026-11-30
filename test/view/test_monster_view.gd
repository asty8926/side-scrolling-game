extends GutTest
## MonsterView: red wind-up telegraph, hidden while dead.


func _arena_driver() -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"arena"
	driver.paused = true
	add_child_autofree(driver)
	return driver


func test_the_wind_up_glows_and_grows_then_stops_on_the_scratch() -> void:
	var driver: SimDriver = _arena_driver()
	await get_tree().process_frame
	var view: MonsterView = MonsterView.new()
	view.driver = driver
	view.fighter_index = 2
	add_child_autofree(view)
	await get_tree().process_frame
	var phoru: SimFighter = driver.world.fighters[2]
	var seen: Array[float] = []
	for _i: int in 400:
		driver.step_once()
		if SimCombat.current_move(driver.world, phoru) != null:
			seen.append(view.telegraph_amount())
			if seen.size() > 40:
				break
	assert_gt(seen.size(), 30, "the Phoru attacked")
	assert_gt(seen[0], 0.0, "glows from the first wind-up tick")
	assert_gt(seen[20], seen[5], "the glow grows toward the scratch")
	assert_eq(seen[-1], 0.0, "no telegraph once the scratch is out")


func test_a_dead_monster_is_hidden_and_shows_again_on_respawn() -> void:
	var driver: SimDriver = _arena_driver()
	await get_tree().process_frame
	var view: MonsterView = MonsterView.new()
	view.driver = driver
	view.fighter_index = 2
	add_child_autofree(view)
	await get_tree().process_frame
	var phoru: SimFighter = driver.world.fighters[2]
	phoru.hp = 0
	phoru.down_state = SimFighter.DEAD
	phoru.down_ticks = 3
	driver.step_once()
	assert_false(view.visible, "hidden while dead")
	assert_true(view.is_shown_dead())
	for _i: int in 3:
		driver.step_once()
	assert_false(phoru.is_dead())
	assert_true(view.visible, "back after the respawn")
