extends GutTest
## Dungeon views: one view per monster and one for the door, the sub-room
## barriers (white walls that fade), the door (locked, cracked, broken), the
## stage banner with the fade-and-teleport to the next stage, and the pause
## menu room buttons.

const SCRATCH_SAVE: String = "user://test_save_dungeon_views.cfg"


func before_all() -> void:
	SaveGame.default_path = SCRATCH_SAVE


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.default_path))
	SaveGame.default_path = SaveGame.PATH


func after_each() -> void:
	SimDriver.setup_override = &""
	SimDriver.carry = PackedInt64Array()
	StageBanner.fade_in_pending = false
	DungeonRun.active = null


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
	assert_not_null(spawner.door_view(), "the door gets its own view")
	spawner.spawn()
	assert_eq(spawner.views().size(), 6, "spawning again adds nothing")
	assert_eq(spawner.get_child_count(), 7)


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


func test_barriers_show_white_until_their_sub_room_is_cleared() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var room: RoomView = RoomView.new()
	room.driver = driver
	add_child_autofree(room)
	await get_tree().process_frame
	assert_eq(room.barrier_meshes().size(), 2)
	room._process(0.016)
	assert_true(room.barrier_shown_closed(0))
	var world: SimWorld = driver.world
	for f: SimFighter in world.fighters:
		if world.is_monster(f) and world.section_of(f.home_x) == 0:
			f.hp = 0
			SimCombat._die(world, f, world.characters[f.character])
	room._process(RoomView.BARRIER_FADE_SECONDS + 0.05)
	assert_false(room.barrier_shown_closed(0), "faded out")
	assert_false(room.barrier_meshes()[0].visible)
	assert_true(room.barrier_shown_closed(1), "the next one still stands")


func test_a_room_without_barriers_draws_none() -> void:
	var driver: SimDriver = _driver(&"arena")
	var room: RoomView = RoomView.new()
	room.driver = driver
	add_child_autofree(room)
	await get_tree().process_frame
	assert_eq(room.barrier_meshes().size(), 0)


func test_the_door_view_shows_locked_then_cracks_then_breaks() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var view: DoorView = spawner.door_view()
	await get_tree().process_frame
	assert_true(view.is_shown_locked())
	var world: SimWorld = driver.world
	_kill_all(world)
	var door: SimFighter = world.door_fighter()
	door.hp = world.characters[door.character].max_hp / 2
	driver.step_once()
	assert_false(view.is_shown_locked())
	assert_eq(view.cracks_shown(), 1, "half HP: one crack")
	door.hp = 1
	SimCombat._take_hit(world, SimFighter.RIGHT, door, world.characters[0].moveset.moves[0], 5)
	driver.step_once()
	assert_true(view.is_shown_broken())


func test_the_banner_guides_through_sub_rooms_to_the_door() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	var status: Label = banner.get_node("Status") as Label
	assert_true(status.visible)
	assert_eq(status.text, "Monsters left: 2", "the first sub-room's two")
	var world: SimWorld = driver.world
	for f: SimFighter in world.fighters:
		if world.is_monster(f) and world.section_of(f.home_x) == 0:
			f.hp = 0
			SimCombat._die(world, f, world.characters[f.character])
	driver.step_once()
	assert_string_contains(status.text, "Barrier open")
	_kill_all(world)
	driver.step_once()
	assert_string_contains(status.text, "Break the door")


func test_breaking_the_door_fades_and_teleports_to_stage_two_with_hp_and_mp() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	_kill_all(world)
	var door: SimFighter = world.door_fighter()
	var ranger: SimFighter = world.fighters[0]
	ranger.hp = 4321
	ranger.mp = 55 * SimFighter.MP_UNIT
	door.hp = 1
	SimCombat._take_hit(world, SimFighter.RIGHT, door, world.characters[0].moveset.moves[0], 5)
	for _i: int in (world.characters[door.character] as DoorData).break_delay_ticks:
		driver.step_once()
	assert_true(banner.is_cleared(), "the exit starts the fade")
	banner._process(StageBanner.FADE_SECONDS * 0.5)
	assert_gt(banner.fade_amount(), 0.3)
	banner._process(StageBanner.FADE_SECONDS)
	assert_eq(driver.setup, &"dungeon_2", "teleported to stage 2")
	assert_eq(driver.world.tick, 0)
	assert_eq(driver.world.fighters[0].hp, 4321, "HP carries over")
	assert_gte(driver.world.fighters[0].mp_points(), 55, "MP carries over (plus regen during the delay)")
	assert_eq(SimDriver.carry.size(), 0, "carry is used once")
	assert_gt(banner.fade_amount(), 0.9, "still white on arrival")
	banner._process(StageBanner.FADE_SECONDS + 0.05)
	assert_eq(banner.fade_amount(), 0.0, "and fades back in")
	StageBanner.fade_in_pending = true  # what a scene reload leaves behind
	var next_banner: StageBanner = StageBanner.new()
	next_banner.driver = driver
	add_child_autofree(next_banner)
	await get_tree().process_frame
	assert_false(StageBanner.fade_in_pending)
	assert_gt(next_banner.fade_amount(), 0.9)
	next_banner._process(StageBanner.FADE_SECONDS + 0.05)
	assert_eq(next_banner.fade_amount(), 0.0)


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
	assert_eq(TrainingHud.room_title(driver.setup), "Forest Road  -  Stage 1")


func test_breaking_the_stage_two_door_teleports_to_the_boss_room() -> void:
	var driver: SimDriver = _driver(&"dungeon_2")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	_kill_all(world)
	var door: SimFighter = world.door_fighter()
	door.hp = 1
	SimCombat._take_hit(world, SimFighter.RIGHT, door, world.characters[0].moveset.moves[0], 5)
	for _i: int in (world.characters[door.character] as DoorData).break_delay_ticks:
		driver.step_once()
	banner._process(StageBanner.FADE_SECONDS + 0.05)
	assert_eq(driver.setup, &"dungeon_3")


func test_beating_the_boss_room_says_dungeon_clear_and_returns_to_the_arena() -> void:
	var driver: SimDriver = _driver(&"dungeon_3")
	var banner: StageBanner = StageBanner.new()
	banner.driver = driver
	add_child_autofree(banner)
	await get_tree().process_frame
	assert_string_contains((banner.get_node("Status") as Label).text, "BOSS")
	_kill_all(driver.world)
	driver.step_once()
	var clear: Label = banner.get_node("Clear") as Label
	assert_true(clear.visible)
	assert_eq(clear.text, "DUNGEON CLEAR")
	banner._process(StageBanner.CLEAR_SECONDS + 0.1)
	assert_true(banner.results_shown(), "then the results screen")
	assert_eq(driver.setup, &"dungeon_3", "waits for the player")
	var z: InputEventKey = InputEventKey.new()
	z.physical_keycode = KEY_Z
	z.pressed = true
	banner.results()._unhandled_input(z)
	assert_eq(driver.setup, &"arena")
	assert_null(DungeonRun.active, "the run is over")


func test_the_king_view_is_the_biggest_and_gold() -> void:
	var driver: SimDriver = _driver(&"dungeon_3")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	assert_null(spawner.door_view(), "no door in the boss room")
	var king: FighterView = null
	for view: FighterView in spawner.views():
		if driver.world.characters[driver.world.fighters[view.fighter_index].character].id == &"phoru_king":
			king = view
	assert_not_null(king)
	assert_gt(king.scale.y, FighterSpawner.MONSTER_SCALES[&"phoru_chief"])
	assert_eq(king.body_color, FighterSpawner.MONSTER_COLORS[&"phoru_king"])


func test_the_pause_menu_jumps_to_the_boss_room() -> void:
	var driver: SimDriver = _driver(&"arena")
	var menu: PauseMenu = PauseMenu.new()
	menu.driver = driver
	add_child_autofree(menu)
	await get_tree().process_frame
	menu.open()
	var button: Button = menu.get_node("Menu/Panel").find_child("Room_dungeon_3", true, false) as Button
	assert_not_null(button)
	button.pressed.emit()
	assert_eq(driver.setup, &"dungeon_3")


func test_the_chief_view_is_bigger_and_red() -> void:
	var driver: SimDriver = _driver(&"dungeon_2")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var chief: FighterView = null
	for view: FighterView in spawner.views():
		if driver.world.characters[driver.world.fighters[view.fighter_index].character].id == &"phoru_chief":
			chief = view
	assert_true(chief is MonsterView)
	assert_gt(chief.scale.y, 1.2)
	assert_eq(chief.body_color, FighterSpawner.MONSTER_COLORS[&"phoru_chief"])


func test_the_king_shows_a_red_outline_during_super_armor() -> void:
	var driver: SimDriver = _driver(&"dungeon_3")
	var spawner: FighterSpawner = FighterSpawner.new()
	spawner.driver = driver
	add_child_autofree(spawner)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var king: MonsterView = null
	var king_fighter: SimFighter = null
	for view: FighterView in spawner.views():
		var f: SimFighter = world.fighters[view.fighter_index]
		if world.characters[f.character].id == &"phoru_king":
			king = view as MonsterView
			king_fighter = f
	driver.step_once()
	assert_false(king.is_shown_armored())
	world.fighters[0].x = king_fighter.x - 1000
	driver.step_once()
	driver.step_once()
	assert_true(king.is_shown_armored(), "red outline while slamming")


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
