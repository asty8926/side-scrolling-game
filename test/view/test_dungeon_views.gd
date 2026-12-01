extends GutTest
## Dungeon views: one view per monster, the stage gate (bars, then a glow),
## the stage banner and the move to the next stage, and the pause menu room buttons.


func after_each() -> void:
	SimDriver.setup_override = &""


func _driver(setup: StringName) -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = setup
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	return driver


func _kill_all(world: SimWorld) -> void:
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			f.hp = 0
			SimCombat._die(world, f, world.characters[f.character])


func test_the_spawner_builds_a_view_per_non_player_fighter() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var views: Array[FighterView] = spawner.views()
	assert_eq(views.size(), 6)
	for view: FighterView in views:
		assert_true(view is MonsterView)
	spawner.spawn()
	assert_eq(spawner.views().size(), 6, "spawning again adds nothing")


func test_in_the_arena_the_dummy_gets_a_readout_view_and_the_phoru_a_monster_view() -> void:
	var driver: SimDriver = _driver(&"arena")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var views: Array[FighterView] = spawner.views()
	assert_eq(views.size(), 2)
	assert_false(views[0] is MonsterView)
	assert_true(views[0].show_readout)
	assert_true(views[1] is MonsterView)


func test_the_gate_shows_bars_then_opens() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var room: RoomView = RoomView.new()
	room.driver = driver
	add_child_autofree(room)
	await get_tree().process_frame
	assert_not_null(room.stage_gate())
	room._process(0.016)
	assert_false(room.gate_shown_open())
	assert_true((room.stage_gate().get_node("Bars") as Node3D).visible)
	_kill_all(driver.world)
	room._process(0.016)
	assert_true(room.gate_shown_open())
	assert_false((room.stage_gate().get_node("Bars") as Node3D).visible)


func test_a_room_without_a_gate_draws_none() -> void:
	var driver: SimDriver = _driver(&"arena")
	var room: RoomView = RoomView.new()
	room.driver = driver
	add_child_autofree(room)
	await get_tree().process_frame
	assert_null(room.stage_gate())


func test_the_banner_counts_monsters_then_clears_and_loads_stage_two() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	var status: Label = banner.get_node("Status") as Label
	assert_true(status.visible)
	assert_eq(status.text, "Monsters left: 6")
	_kill_all(driver.world)
	driver.step_once()
	assert_string_contains(status.text, "Gate open")
	var ranger: SimFighter = driver.world.fighters[0]
	ranger.x = driver.world.room.door_x
	ranger.hp = 4321
	ranger.mp = 55 * SimFighter.MP_UNIT
	driver.step_once()
	assert_true(banner.is_cleared())
	var clear: Label = banner.get_node("Clear") as Label
	assert_true(clear.visible)
	assert_eq(clear.text, "STAGE CLEAR")
	banner._process(StageBanner.CLEAR_SECONDS + 0.1)
	assert_eq(driver.setup, &"dungeon_2", "on to stage 2")
	assert_eq(driver.world.tick, 0)
	assert_eq(driver.world.fighters[0].hp, 4321, "HP carries over")
	assert_eq(driver.world.fighters[0].mp_points(), 55, "MP carries over")
	assert_eq(SimDriver.carry.size(), 0, "carry is used once")


func test_the_banner_hides_in_rooms_without_a_gate() -> void:
	var driver: SimDriver = _driver(&"arena")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	assert_false((banner.get_node("Status") as Label).visible)


func test_the_pause_menu_jumps_to_the_dungeon() -> void:
	var driver: SimDriver = _driver(&"arena")
	var menu: PauseMenu = PauseMenu.new()
	menu.driver = driver
	add_child_autofree(menu)
	await get_tree().process_frame
	menu.open()
	var button: Button = menu.get_node("Menu/Panel").find_child("Room_dungeon", true, false) as Button
	assert_not_null(button)
	button.pressed.emit()
	assert_false(menu.is_open())
	assert_eq(driver.setup, &"dungeon")
	assert_eq(TrainingHud.room_title(driver.setup), "Dungeon  -  Stage 1")


func test_clearing_the_last_stage_says_dungeon_clear_and_returns_to_the_arena() -> void:
	var driver: SimDriver = _driver(&"dungeon_2")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	_kill_all(driver.world)
	driver.world.fighters[0].x = driver.world.room.door_x
	driver.step_once()
	assert_eq((banner.get_node("Clear") as Label).text, "DUNGEON CLEAR")
	banner._process(StageBanner.CLEAR_SECONDS + 0.1)
	assert_eq(driver.setup, &"arena")


func test_the_chief_view_is_bigger_and_red() -> void:
	var driver: SimDriver = _driver(&"dungeon_2")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var chief: FighterView = spawner.views()[spawner.views().size() - 1]
	assert_true(chief is MonsterView)
	assert_gt(chief.scale.y, 1.2)
	assert_eq(chief.body_color, FighterSpawner.MONSTER_COLORS[&"phoru_chief"])


func test_a_failed_stage_change_drops_the_carried_hp_and_mp() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	driver.world.fighters[0].hp = 1234
	driver.advance_stage(&"no_such_stage")
	assert_push_error_count(1)
	assert_eq(SimDriver.carry.size(), 0, "nothing is carried after a failed change")
	driver.change_setup(&"arena")
	assert_eq(driver.world.fighters[0].hp, driver.world.characters[driver.world.fighters[0].character].max_hp, "the arena starts at full HP")


func test_a_driver_that_cannot_build_its_world_drops_the_carry() -> void:
	SimDriver.carry = PackedInt64Array([1234, 5000])
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"no_such_setup"
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	assert_push_error_count(1)
	assert_eq(SimDriver.carry.size(), 0, "a failed reload never leaves HP/MP for a later setup")
