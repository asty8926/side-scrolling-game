extends GutTest
## Levels and EXP (Progression) and kill awards in a dungeon.


const PATH: String = "user://test_progression.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".new"))
	SaveGame.default_path = SaveGame.PATH


func test_the_exp_curve_and_kill_values() -> void:
	assert_eq(Progression.exp_to_next(1), 120)
	assert_eq(Progression.exp_to_next(2), 160)
	assert_eq(Progression.exp_to_next(99), 0)
	assert_eq(Progression.kill_exp(&"phoru"), 10)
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
