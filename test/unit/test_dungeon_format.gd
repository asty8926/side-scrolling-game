extends GutTest
## Dungeon rooms list their monsters in data (RoomLayout.monsters), so a room
## is edited in one .tres file instead of in code.


func _movement() -> MovementParams:
	return load(SimSetup.RANGER_MOVEMENT) as MovementParams


func _spawn(character: CharacterData, x: int) -> MonsterSpawn:
	var spawn: MonsterSpawn = MonsterSpawn.new()
	spawn.character = character
	spawn.x = x
	return spawn


func test_every_dungeon_room_lists_valid_monsters() -> void:
	for path: String in [SimSetup.DUNGEON_ROOM, SimSetup.DUNGEON_ROOM_2, SimSetup.DUNGEON_ROOM_3]:
		var room: RoomLayout = load(path) as RoomLayout
		assert_false(room.monsters.is_empty(), path)
		assert_eq(room.validate(_movement()), [] as Array[String], path)


func test_a_stage_builds_its_monsters_from_the_room_in_order() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon_2", 1)
	var room: RoomLayout = world.room
	var monsters: Array[SimFighter] = []
	for f: SimFighter in world.fighters:
		if f.player == SimFighter.NO_PLAYER and world.characters[f.character] != room.door:
			monsters.append(f)
	assert_eq(monsters.size(), room.monsters.size())
	for i: int in monsters.size():
		assert_eq(world.characters[monsters[i].character].id, room.monsters[i].character.id)
		assert_eq(monsters[i].x, room.monsters[i].x)
		assert_eq(monsters[i].home_x, room.monsters[i].x)


func test_the_boss_room_has_the_king() -> void:
	var room: RoomLayout = load(SimSetup.DUNGEON_ROOM_3) as RoomLayout
	assert_eq(room.monsters[0].character.id, (load(SimSetup.PHORU_KING) as CharacterData).id)


func test_bad_monster_placements_fail_validation() -> void:
	var room: RoomLayout = (load(SimSetup.DUNGEON_ROOM) as RoomLayout).duplicate(true) as RoomLayout
	var phoru: CharacterData = load(SimSetup.PHORU) as CharacterData
	room.monsters = [_spawn(null, 3000)] as Array[MonsterSpawn]
	assert_string_contains("; ".join(room.validate(_movement())), "character is missing")
	room.monsters = [_spawn(phoru, room.right + 5000)] as Array[MonsterSpawn]
	assert_string_contains("; ".join(room.validate(_movement())), "outside the room")
	room.monsters = [_spawn(phoru, room.door_x + 100)] as Array[MonsterSpawn]
	assert_string_contains("; ".join(room.validate(_movement())), "left of the door")
	room.monsters = [null] as Array[MonsterSpawn]
	assert_string_contains("; ".join(room.validate(_movement())), "is null")
