extends GutTest
## Unlock table, default slots, and sanitizing a saved loadout.


func test_unlock_levels_and_defaults() -> void:
	assert_eq(SkillBook.unlock_level(SkillBook.RAIL_STINGER), 1)
	assert_eq(SkillBook.unlock_level(SkillBook.ASSAULT_KICK), 1)
	assert_eq(SkillBook.unlock_level(SkillBook.PERFECT_STORM), 5)
	assert_eq(SkillBook.unlock_level(SkillBook.CRESCENT_KICK), 10)
	assert_true(SkillBook.is_unlocked(1, SkillBook.RAIL_STINGER))
	assert_false(SkillBook.is_unlocked(4, SkillBook.PERFECT_STORM))
	assert_true(SkillBook.is_unlocked(5, SkillBook.PERFECT_STORM))
	assert_eq(
		SkillBook.default_slots(1),
		[SkillBook.RAIL_STINGER, SkillBook.ASSAULT_KICK, &"", &""] as Array[StringName]
	)
	assert_eq(
		SkillBook.default_slots(5),
		[SkillBook.RAIL_STINGER, SkillBook.ASSAULT_KICK, SkillBook.PERFECT_STORM, &""] as Array[StringName]
	)
	assert_eq(
		SkillBook.default_slots(10),
		[
			SkillBook.RAIL_STINGER,
			SkillBook.ASSAULT_KICK,
			SkillBook.PERFECT_STORM,
			SkillBook.CRESCENT_KICK,
		] as Array[StringName]
	)


func test_sanitize_drops_locked_unknown_and_duplicates() -> void:
	var dirty: Array[StringName] = [
		SkillBook.CRESCENT_KICK,
		SkillBook.RAIL_STINGER,
		SkillBook.RAIL_STINGER,
		&"not_a_skill",
	]
	assert_eq(
		SkillBook.sanitize(dirty, 1),
		[&"", SkillBook.RAIL_STINGER, &"", &""] as Array[StringName]
	)
	assert_eq(
		SkillBook.sanitize(dirty, 10),
		[SkillBook.CRESCENT_KICK, SkillBook.RAIL_STINGER, &"", &""] as Array[StringName]
	)
	assert_eq(SkillBook.effective([] as Array[StringName], 1), SkillBook.default_slots(1))


func test_save_round_trip_keeps_assigned_slots() -> void:
	var path: String = "user://test_skill_slots.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.level = 10
	save.skill_slots = [
		SkillBook.CRESCENT_KICK,
		SkillBook.RAIL_STINGER,
		&"",
		SkillBook.PERFECT_STORM,
	]
	assert_eq(save.save_to(path), OK)
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_eq(loaded.skill_slots, save.skill_slots)
	assert_eq(loaded.level, 10)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".new"))
