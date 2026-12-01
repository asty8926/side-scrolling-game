extends GutTest
## The dungeon minimap shows barriers, the door, monsters, drops and the player.


func _driver(setup: StringName) -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = setup
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	return driver


func _map(driver: SimDriver) -> Minimap:
	var map: Minimap = Minimap.new()
	map.driver = driver
	add_child_autofree(map)
	return map


func _count(map: Minimap, kind: StringName) -> int:
	var n: int = 0
	for marker: Array in map.markers():
		if marker[0] == kind:
			n += 1
	return n


func test_it_is_hidden_outside_dungeons() -> void:
	var map: Minimap = _map(_driver(&"arena"))
	await get_tree().process_frame
	assert_false(map.visible)


func test_a_stage_shows_the_player_monsters_barriers_and_door() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var map: Minimap = _map(driver)
	await get_tree().process_frame
	assert_true(map.visible)
	var room: RoomLayout = driver.world.room
	assert_eq(_count(map, &"player"), 1)
	assert_eq(_count(map, &"monster"), room.monsters.size())
	assert_eq(_count(map, &"barrier"), room.barriers.size(), "closed barriers show")
	assert_eq(_count(map, &"door"), 1)


func test_dead_monsters_and_open_barriers_leave_the_map() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var map: Minimap = _map(driver)
	await get_tree().process_frame
	for f: SimFighter in driver.world.fighters:
		if driver.world.is_monster(f):
			f.hp = 0
			SimCombat._die(driver.world, f, driver.world.characters[f.character])
	driver.step_once()
	assert_eq(_count(map, &"monster"), 0)
	assert_eq(_count(map, &"barrier"), 0, "cleared sub-rooms open their barriers")


func test_the_boss_room_marks_the_boss() -> void:
	var map: Minimap = _map(_driver(&"dungeon_3"))
	await get_tree().process_frame
	assert_eq(_count(map, &"boss"), 1)
	assert_eq(_count(map, &"door"), 0, "the boss room has no door")


func test_map_positions_span_the_room() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var map: Minimap = _map(driver)
	await get_tree().process_frame
	var room: RoomLayout = driver.world.room
	assert_eq(map.to_map(room.left, room.floor_y), Vector2(0.0, Minimap.MAP_SIZE.y))
	assert_eq(map.to_map(room.right, room.top), Vector2(Minimap.MAP_SIZE.x, 0.0))


func test_markers_follow_the_entity_height() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	var map: Minimap = _map(driver)
	await get_tree().process_frame
	var player: SimFighter = driver.world.fighters[0]
	player.y = driver.world.room.floor_y + 1500
	var found: bool = false
	for marker: Array in map.markers():
		if marker[0] == &"player":
			var y: int = marker[2]
			assert_eq(y, player.y, "a player on a platform is drawn on the platform")
			found = true
	assert_true(found)
