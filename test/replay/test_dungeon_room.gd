extends GutTest
## The first dungeon stage (docs/systems/09-dungeons.md): Phorus that stay
## dead, a gate on the right that opens once they are all down, and a
## door_enter event when the player walks into the open gate.


func after_each() -> void:
	SimDriver.setup_override = &""


func _dungeon() -> SimWorld:
	return SimSetup.create(&"dungeon", 1)


func _monsters(world: SimWorld) -> Array[SimFighter]:
	var out: Array[SimFighter] = []
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			out.append(f)
	return out


func _kill(world: SimWorld, f: SimFighter) -> void:
	f.hp = 0
	SimCombat._die(world, f, world.characters[f.character])


func _idle(world: SimWorld, ticks: int, events: Array[StringName] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			events.append(event.type)


func test_the_dungeon_has_a_gate_and_six_monsters_and_no_dummy() -> void:
	var world: SimWorld = _dungeon()
	assert_not_null(world)
	assert_true(world.room.has_door)
	assert_false(world.room.monsters_respawn)
	assert_eq(world.room.validate(world.movement), [] as Array[String])
	assert_eq(_monsters(world).size(), 6)
	assert_eq(world.fighters.size(), 7, "the ranger and six monsters")
	assert_eq(world.monsters_left(), 6)


func test_the_gate_stays_shut_while_a_monster_stands() -> void:
	var world: SimWorld = _dungeon()
	var monsters: Array[SimFighter] = _monsters(world)
	for i: int in 5:
		_kill(world, monsters[i])
	assert_false(world.door_open())
	var ranger: SimFighter = world.fighters[0]
	ranger.x = world.room.door_x
	var events: Array[StringName] = []
	_idle(world, 2, events)
	assert_false(events.has(&"door_enter"), "a shut gate does not let you through")


func test_dungeon_monsters_stay_dead_and_the_last_one_opens_the_gate() -> void:
	var world: SimWorld = _dungeon()
	var events: Array[StringName] = []
	for f: SimFighter in _monsters(world):
		_kill(world, f)
		for event: SimEvent in world.events:
			events.append(event.type)
	assert_eq(events.count(&"door_open"), 1, "only the last death opens it")
	assert_true(world.door_open())
	var phoru: CharacterData = world.characters[_monsters(world)[0].character]
	_idle(world, phoru.respawn_ticks + 60)
	assert_eq(world.monsters_left(), 0, "no respawn in a dungeon room")
	assert_true(world.door_open())


func test_walking_into_the_open_gate_raises_door_enter() -> void:
	var world: SimWorld = _dungeon()
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	var ranger: SimFighter = world.fighters[0]
	var events: Array[StringName] = []
	_idle(world, 2, events)
	assert_false(events.has(&"door_enter"), "not at the gate yet")
	ranger.x = world.room.door_x - world.room.door_width / 2
	_idle(world, 1, events)
	assert_true(events.has(&"door_enter"))


func test_a_gate_outside_the_room_fails_validation() -> void:
	var world: SimWorld = _dungeon()
	var room: RoomLayout = world.room.duplicate() as RoomLayout
	room.door_x = room.right
	assert_false(room.validate(world.movement).is_empty())


func test_change_setup_swaps_the_world_in_place_when_reloading_is_off() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"arena"
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	await get_tree().process_frame
	assert_false(driver.world.room.has_door)
	driver.change_setup(&"dungeon")
	assert_eq(driver.setup, &"dungeon")
	assert_eq(SimDriver.setup_override, &"dungeon", "kept for the scene reload")
	assert_true(driver.world.room.has_door)


func test_stage_two_ends_with_the_phoru_chief() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon_2", 1)
	assert_not_null(world)
	assert_true(world.room.has_door)
	assert_eq(world.room.validate(world.movement), [] as Array[String])
	var last: SimFighter = world.fighters[world.fighters.size() - 1]
	assert_eq(world.characters[last.character].id, &"phoru_chief")
	assert_eq(last.hp, 12000)
	assert_eq(SimSetup.next_stage(&"dungeon"), &"dungeon_2")
	assert_eq(SimSetup.next_stage(&"dungeon_2"), &"")
	assert_eq(TrainingHud.room_title(&"dungeon_2"), "Dungeon  -  Stage 2")


func test_the_chief_hits_hard_and_knocks_down() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, world.room.spawn_x + 1500)
	var ranger: SimFighter = world.fighters[0]
	var hp: int = ranger.hp
	var knocked: bool = false
	for _i: int in 120:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			knocked = knocked or (event.type == &"knockdown" and event.actor == ranger.id)
	assert_eq(hp - ranger.hp, 450, "one slam: 100% of attack 450")
	assert_true(world.is_monster(chief))
	assert_true(knocked or ranger.kd > 0, "the slam builds KD (40)")
