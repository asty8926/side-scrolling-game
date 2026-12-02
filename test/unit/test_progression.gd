extends GutTest
## Levels and EXP (Progression) and kill awards in a dungeon.


const PATH: String = "user://test_progression.cfg"


func after_each() -> void:
	SimDriver.setup_override = &""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	SaveGame.default_path = SaveGame.PATH
	SaveGame.invalidate()
	ProgressTracker.reset_run()
	ProgressTracker.last_drop_roll = -1
	SimSetup.reset_gear_bonus()
	ProgressTracker.reset_pending()


func test_the_exp_curve_and_kill_values() -> void:
	assert_eq(Progression.exp_to_next(1), 120)
	assert_eq(Progression.exp_to_next(2), 160)
	assert_eq(Progression.exp_to_next(99), 0)
	assert_eq(Progression.kill_exp(&"phoru"), 10)
	assert_eq(Progression.kill_exp(&"tree_knight"), 18)
	assert_eq(Progression.kill_exp(&"apple_mong"), 15)
	assert_eq(Progression.kill_exp(&"phoru_chief"), 40)
	assert_eq(Progression.kill_exp(&"phoru_king"), 80)
	assert_eq(Progression.kill_exp(&"dummy"), 0)
	assert_eq(Progression.kill_exp(&"door_small"), 0)
	assert_eq(Progression.clear_exp(0), 100)
	assert_eq(Progression.clear_exp(4), 40)


func test_grant_levels_up_and_keeps_remainder() -> void:
	var save: SaveGame = SaveGame.new()
	assert_eq(save.level, 1)
	assert_eq(save.exp, 0)
	assert_eq(Progression.grant(save, 120 + 30), 1)
	assert_eq(save.level, 2)
	assert_eq(save.exp, 30)
	assert_eq(Progression.grant(save, 200), 1)
	assert_eq(save.level, 3)
	assert_eq(save.exp, 70)


func test_a_dungeon_kill_is_saved_on_the_active_slot() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	assert_not_null(world)
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	monster.hp = 0
	SimCombat._die(world, monster, data)
	driver.ticked.emit(world.tick)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.exp, Progression.kill_exp(data.id))
	assert_eq(loaded.level, 1)


func test_a_dungeon_kill_counts_toward_an_active_hunt() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_true(QuestBook.accept(save, QuestBook.PHORU_HUNT))
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	assert_true(QuestBook.entry(QuestBook.PHORU_HUNT).targets.has(data.id), data.id)
	monster.hp = 0
	SimCombat._die(world, monster, data)
	driver.ticked.emit(world.tick)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.quest_id, QuestBook.PHORU_HUNT)
	assert_eq(loaded.quest_count, 1)
	assert_eq(loaded.exp, Progression.kill_exp(data.id))


func test_results_include_kill_exp_and_level_ups() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.exp = 110
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	monster.hp = 0
	SimCombat._die(world, monster, data)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.run_start_level, 1)
	assert_eq(ProgressTracker.run_kill_exp, Progression.kill_exp(data.id))
	var mid: SaveGame = SaveGame.load_from(PATH)
	assert_eq(mid.level, 2)
	var screen: ResultsScreen = ResultsScreen.new()
	screen.save_path = PATH
	add_child_autofree(screen)
	var run: DungeonRun = DungeonRun.new()
	run.ticks = 60
	screen.show_run(run)
	var exp_line: Label = screen.find_child("ExpGained", true, false) as Label
	assert_not_null(exp_line)
	var total: int = Progression.kill_exp(data.id) + Progression.clear_exp(screen.overall)
	assert_string_contains(exp_line.text, "+%d EXP" % total)
	assert_string_contains(exp_line.text, "level up")
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.level, 2)
	assert_false(ProgressTracker.has_run())


func test_kill_exp_is_kept_across_dungeon_stages() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	monster.hp = 0
	SimCombat._die(world, monster, data)
	driver.ticked.emit(world.tick)
	var first: int = Progression.kill_exp(data.id)
	assert_eq(ProgressTracker.run_kill_exp, first)
	world.events.clear()
	driver.setup = &"dungeon_2"
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.run_kill_exp, first, "a later stage does not drop earlier kills")
	assert_eq(ProgressTracker.run_start_level, 1)


func test_leaving_the_dungeon_clears_run_exp() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	monster.hp = 0
	SimCombat._die(world, monster, world.characters[monster.character])
	driver.ticked.emit(world.tick)
	assert_gt(ProgressTracker.run_kill_exp, 0)
	world.events.clear()
	driver.setup = &"town"
	driver.ticked.emit(world.tick)
	assert_false(ProgressTracker.has_run())
	assert_eq(ProgressTracker.run_kill_exp, 0)


func test_a_failed_kill_save_is_retried_and_not_double_counted() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	monster.hp = 0
	SimCombat._die(world, monster, data)
	# Block the write the way other tests do: a directory where the staged file should go.
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.run_kill_exp, 0, "a failed write is not shown as awarded")
	assert_eq(ProgressTracker.pending_kill_exp, Progression.kill_exp(data.id))
	assert_eq(SaveGame.load_from(PATH).exp, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	world.events.clear()
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, 0)
	assert_eq(ProgressTracker.run_kill_exp, Progression.kill_exp(data.id))
	assert_eq(SaveGame.load_from(PATH).exp, Progression.kill_exp(data.id))



func test_a_pending_kill_is_kept_after_leaving_the_dungeon() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	var amount: int = Progression.kill_exp(world.characters[monster.character].id)
	monster.hp = 0
	SimCombat._die(world, monster, world.characters[monster.character])
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, amount)
	driver.change_setup(&"town")
	driver.ticked.emit(driver.world.tick)
	assert_false(ProgressTracker.has_run(), "leaving the dungeon clears the results totals")
	assert_eq(ProgressTracker.pending_kill_exp, amount, "the pending award is kept")
	assert_eq(SaveGame.load_from(PATH).exp, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	driver.ticked.emit(driver.world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, 0)
	assert_eq(SaveGame.load_from(PATH).exp, amount)
	assert_eq(ProgressTracker.run_kill_exp, 0, "a late write does not appear on a later results screen")


func test_a_pending_kill_is_not_given_to_another_character() -> void:
	var first: SaveGame = SaveGame.new()
	first.character_name = "Asty"
	assert_eq(first.save_to(PATH), OK)
	var other: String = PATH + ".b"
	var second: SaveGame = SaveGame.new()
	second.character_name = "Asty"
	assert_eq(second.save_to(other), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await wait_physics_frames(1)
	var world: SimWorld = driver.world
	assert_not_null(world)
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var amount: int = Progression.kill_exp(world.characters[monster.character].id)
	monster.hp = 0
	SimCombat._die(world, monster, world.characters[monster.character])
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_path, PATH)
	tracker.save_path = other
	world.events.clear()
	driver.ticked.emit(world.tick)
	# The blocked first path still cannot be written; the new slot is untouched.
	assert_eq(ProgressTracker.pending_kill_exp, amount)
	assert_eq(ProgressTracker.pending_path, PATH)
	assert_eq(SaveGame.load_from(other).exp, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, 0)
	assert_eq(SaveGame.load_from(PATH).exp, amount)
	assert_eq(SaveGame.load_from(other).exp, 0, "the pending award stays on the original slot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(other))



func test_a_pending_kill_is_not_shown_on_a_later_run_of_the_same_slot() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await wait_physics_frames(1)
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	var amount: int = Progression.kill_exp(world.characters[monster.character].id)
	monster.hp = 0
	SimCombat._die(world, monster, world.characters[monster.character])
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, amount)
	driver.change_setup(&"town")
	driver.ticked.emit(driver.world.tick)
	assert_false(ProgressTracker.has_run())
	assert_eq(ProgressTracker.pending_kill_exp, amount)
	driver.change_setup(&"dungeon")
	driver.ticked.emit(driver.world.tick)
	assert_true(ProgressTracker.has_run())
	assert_eq(ProgressTracker.run_kill_exp, 0, "the new run has not counted the old pending yet")
	assert_eq(ProgressTracker.pending_kill_exp, amount)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	driver.ticked.emit(driver.world.tick)
	assert_eq(ProgressTracker.pending_kill_exp, 0)
	assert_eq(SaveGame.load_from(PATH).exp, amount)
	assert_eq(ProgressTracker.run_kill_exp, 0, "a write from a previous run is not shown on this run")


func test_kills_before_the_hunt_are_not_queued_for_it() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	monster.hp = 0
	SimCombat._die(world, monster, data)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_quest_kills, [] as Array[StringName])
	assert_eq(ProgressTracker.pending_quest_id, &"")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	# Accept the hunt only after those kills, then retry the failed write.
	save = SaveGame.load_from(PATH)
	assert_true(QuestBook.accept(save, QuestBook.PHORU_HUNT))
	assert_eq(save.save_to(PATH), OK)
	world.events.clear()
	driver.ticked.emit(world.tick)
	var loaded: SaveGame = SaveGame.load_from(PATH)
	assert_eq(loaded.quest_id, QuestBook.PHORU_HUNT)
	assert_eq(loaded.quest_count, 0, "kills from before the hunt stay uncounted")


func test_a_failed_hunt_kill_save_is_retried_on_the_same_quest() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_true(QuestBook.accept(save, QuestBook.PHORU_HUNT))
	assert_eq(save.save_to(PATH), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = PATH
	add_child_autofree(tracker)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var monster: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			monster = f
			break
	assert_not_null(monster)
	var data: CharacterData = world.characters[monster.character]
	assert_true(QuestBook.entry(QuestBook.PHORU_HUNT).targets.has(data.id), data.id)
	monster.hp = 0
	SimCombat._die(world, monster, data)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".new")), OK)
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_quest_kills, [data.id] as Array[StringName])
	assert_eq(ProgressTracker.pending_quest_id, QuestBook.PHORU_HUNT)
	assert_eq(SaveGame.load_from(PATH).quest_count, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	world.events.clear()
	driver.ticked.emit(world.tick)
	assert_eq(ProgressTracker.pending_quest_kills, [] as Array[StringName])
	assert_eq(SaveGame.load_from(PATH).quest_count, 1)

