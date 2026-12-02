extends GutTest
## Forest Road is a valid dungeon; next_stage follows its list; a typo is refused.


func test_forest_road_is_the_listed_dungeon() -> void:
	var dungeons: Array[DungeonData] = SimSetup.list_dungeons()
	assert_eq(dungeons.size(), 1)
	var dungeon: DungeonData = dungeons[0]
	assert_eq(dungeon.validate().size(), 0)
	assert_eq(dungeon.id, &"forest_road")
	assert_eq(dungeon.display_name, "Forest Road")
	assert_eq(dungeon.recommended_level, 1)
	assert_eq(dungeon.stages, [&"dungeon", &"dungeon_2", &"dungeon_3"] as Array[StringName])
	assert_eq(dungeon.first_stage(), &"dungeon")
	assert_true(dungeon.is_last_stage(&"dungeon_3"))
	assert_false(dungeon.is_last_stage(&"dungeon"))
	assert_eq(SimSetup.dungeon_for(&"dungeon_2").id, &"forest_road")
	assert_true(SimSetup.is_dungeon(&"dungeon_3"))
	assert_false(SimSetup.is_dungeon(&"town"))
	assert_eq(SimSetup.next_stage(&"dungeon"), &"dungeon_2")
	assert_eq(SimSetup.next_stage(&"dungeon_2"), &"dungeon_3")
	assert_eq(SimSetup.next_stage(&"dungeon_3"), &"")
	assert_eq(SimSetup.next_stage(&"town"), &"")


func test_a_dungeon_with_an_unknown_stage_is_rejected() -> void:
	var dungeon: DungeonData = DungeonData.new()
	dungeon.id = &"bad"
	dungeon.display_name = "Bad"
	dungeon.stages = [&"dungeon", &"no_such_stage"] as Array[StringName]
	assert_string_contains("; ".join(dungeon.validate()), "no_such_stage")
