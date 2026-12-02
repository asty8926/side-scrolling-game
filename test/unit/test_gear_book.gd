extends GutTest
## Equipment catalog, bonuses, drops, and applying attack/HP to the ranger.


func after_each() -> void:
	SimSetup.reset_gear_bonus()
	ProgressTracker.last_drop_roll = -1
	ProgressTracker.reset_run()


func test_bonuses_sum_equipped_gear() -> void:
	var none: Vector2i = GearBook.bonuses(&"", &"", &"")
	assert_eq(none.x, 0)
	assert_eq(none.y, 0)
	var all_three: Vector2i = GearBook.bonuses(GearBook.PINE_BOW, GearBook.FOREST_VEST, GearBook.WIND_BAND)
	assert_eq(all_three.x, 18)
	assert_eq(all_three.y, 1000)
	assert_eq(GearBook.slot_of(GearBook.PINE_BOW), GearBook.WEAPON)
	assert_eq(GearBook.slot_of(GearBook.FOREST_VEST), GearBook.ARMOR)
	assert_eq(GearBook.label(GearBook.KING_CROWN), "King Crown")


func test_drop_chances_are_deterministic_for_a_fixed_roll() -> void:
	assert_eq(GearBook.roll_drop(&"phoru", 0), GearBook.PINE_BOW)
	assert_eq(GearBook.roll_drop(&"phoru", 2), GearBook.WIND_BAND)
	assert_eq(GearBook.roll_drop(&"phoru", 19), GearBook.FOREST_VEST)
	assert_eq(GearBook.roll_drop(&"phoru", 20), &"")
	assert_eq(GearBook.roll_drop(&"tree_knight", 0), GearBook.PINE_BOW)
	assert_eq(GearBook.roll_drop(&"apple_mong", 19), GearBook.FOREST_VEST)
	assert_eq(GearBook.roll_drop(&"apple_mong", 20), &"")
	assert_eq(GearBook.roll_drop(&"phoru_chief", 10), GearBook.CHIEF_FANG)
	assert_eq(GearBook.roll_drop(&"phoru_king", 10), GearBook.KING_CROWN)
	assert_eq(GearBook.roll_drop(&"dummy", 0), &"")


func test_equipped_gear_round_trips_in_the_save() -> void:
	var path: String = "user://test_gear_save.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.items[GearBook.PINE_BOW] = 1
	save.equipped_weapon = GearBook.PINE_BOW
	assert_eq(save.save_to(path), OK)
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_eq(loaded.equipped_weapon, GearBook.PINE_BOW)
	assert_eq(loaded.items[GearBook.PINE_BOW], 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))


func test_gear_bonus_raises_the_ranger_attack_without_mutating_the_resource() -> void:
	var original: CharacterData = load("res://data/characters/ranger.tres") as CharacterData
	var base_attack: int = original.attack
	SimSetup.set_gear_bonus(12, 800)
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var data: CharacterData = world.characters[ranger.character]
	assert_eq(data.attack, base_attack + 12)
	assert_eq(data.max_hp, original.max_hp + 800)
	assert_eq(ranger.hp, original.max_hp + 800)
	assert_eq(original.attack, base_attack, "the shared tres is not written")
	SimSetup.reset_gear_bonus()


func test_a_forced_drop_is_written_on_a_dungeon_kill() -> void:
	var path: String = "user://test_gear_drop.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	assert_eq(save.save_to(path), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"dungeon"
	add_child_autofree(driver)
	var tracker: ProgressTracker = ProgressTracker.new()
	tracker.driver = driver
	tracker.save_path = path
	ProgressTracker.last_drop_roll = 0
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
	assert_eq(ProgressTracker.last_drops, [GearBook.PINE_BOW] as Array[StringName])
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_eq(loaded.items[GearBook.PINE_BOW], 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".new"))


func test_a_weapon_in_the_armor_slot_does_not_grant_its_bonus() -> void:
	var stacked: Vector2i = GearBook.bonuses(GearBook.PINE_BOW, GearBook.PINE_BOW, GearBook.PINE_BOW)
	assert_eq(stacked.x, 12)
	assert_eq(stacked.y, 0)


func test_a_mismatched_equipment_slot_is_cleared_on_load() -> void:
	var path: String = "user://test_gear_slot.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.equipped_weapon = GearBook.PINE_BOW
	assert_eq(save.save_to(path), OK)
	# A hand-edited save can put a weapon id in every slot.
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(path), OK)
	config.set_value("character", "armor", String(GearBook.PINE_BOW))
	config.set_value("character", "accessory", String(GearBook.PINE_BOW))
	assert_eq(config.save(path), OK)
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_true(loaded.repaired)
	assert_eq(loaded.equipped_weapon, GearBook.PINE_BOW)
	assert_eq(loaded.equipped_armor, &"")
	assert_eq(loaded.equipped_accessory, &"")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))


func test_replacing_gear_bonus_does_not_stack_on_the_same_world() -> void:
	var original: CharacterData = load("res://data/characters/ranger.tres") as CharacterData
	SimSetup.set_gear_bonus(12, 800)
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	assert_eq(world.characters[ranger.character].attack, original.attack + 12)
	SimSetup.set_gear_bonus(0, 0)
	SimSetup.apply_gear_bonus(world)
	assert_eq(world.characters[ranger.character].attack, original.attack)
	assert_eq(world.characters[ranger.character].max_hp, original.max_hp)
	assert_eq(ranger.hp, original.max_hp)


func test_playback_uses_the_recorded_gear_bonus_not_the_process_loadout() -> void:
	var original: CharacterData = load("res://data/characters/ranger.tres") as CharacterData
	var replay: Replay = Replay.new()
	replay.setup = &"training"
	replay.world_seed = 1
	replay.bonus_attack = 12
	replay.bonus_max_hp = 800
	replay.append_frame(InputFrame.from_held(0, 0, 0))
	SimSetup.reset_gear_bonus()
	var result: ReplayRunner.Result = ReplayRunner.run(replay)
	assert_true(result.ok, str(result.problems))
	assert_eq(result.world.characters[0].attack, original.attack + 12)
	assert_eq(result.world.characters[0].max_hp, original.max_hp + 800)
	assert_eq(SimSetup.bonus_attack, 0, "the process bonus is restored")
	var bare: Replay = Replay.new()
	bare.setup = &"training"
	bare.world_seed = 1
	bare.append_frame(InputFrame.from_held(0, 0, 0))
	SimSetup.set_gear_bonus(12, 800)
	var bare_result: ReplayRunner.Result = ReplayRunner.run(bare)
	assert_true(bare_result.ok, str(bare_result.problems))
	assert_eq(bare_result.world.characters[0].attack, original.attack)
	assert_eq(SimSetup.bonus_attack, 12, "the caller's process bonus is restored")
	SimSetup.reset_gear_bonus()


func test_recording_stores_the_worlds_applied_gear_bonus_not_a_pending_loadout() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"training"
	var recorder: ReplayRecorder = ReplayRecorder.new()
	driver.add_child(recorder)
	add_child_autofree(driver)
	await get_tree().process_frame
	SimSetup.set_gear_bonus(12, 800)
	assert_eq(SimSetup.applied_gear_bonus(driver.world), Vector2i.ZERO)
	recorder.start()
	assert_eq(recorder._replay.bonus_attack, 0)
	assert_eq(recorder._replay.bonus_max_hp, 0)
	SimSetup.apply_gear_bonus(driver.world)
	assert_eq(SimSetup.applied_gear_bonus(driver.world), Vector2i(12, 800))
	recorder.abort()
	recorder.start()
	assert_eq(recorder._replay.bonus_attack, 12)
	assert_eq(recorder._replay.bonus_max_hp, 800)
	recorder.abort()
	SimSetup.reset_gear_bonus()
