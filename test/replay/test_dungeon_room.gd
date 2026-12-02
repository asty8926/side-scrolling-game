extends GutTest
## Dungeon stages (docs/systems/09-dungeons.md): sub-rooms split by white
## barriers that open once their monsters are dead, and a door at the end
## that must be broken (locked until every monster is down); the stage ends
## `break_delay_ticks` after it breaks.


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


func _door(world: SimWorld) -> SimFighter:
	return world.door_fighter()


func _press(world: SimWorld, held: int, ticks: int, events: Array[StringName] = []) -> void:
	var previous: int = 0
	for i: int in ticks:
		var now: int = held if i % 2 == 0 else 0
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		for event: SimEvent in world.events:
			events.append(event.type)


func test_the_dungeon_has_three_sub_rooms_six_monsters_and_a_small_door() -> void:
	var world: SimWorld = _dungeon()
	assert_not_null(world)
	assert_eq(world.room.barriers, PackedInt32Array([9000, 19000]))
	assert_false(world.room.monsters_respawn)
	assert_eq(world.room.validate(world.movement), [] as Array[String])
	assert_eq(_monsters(world).size(), 6)
	assert_eq(world.fighters.size(), 8, "the ranger, six monsters and the door")
	var door: SimFighter = _door(world)
	assert_not_null(door)
	assert_false(world.is_monster(door), "the door is not counted as a monster")
	assert_eq(door.x, world.room.door_x)
	assert_eq((world.characters[door.character] as DoorData).size, DoorData.Size.SMALL)
	var sections: Array[int] = []
	for f: SimFighter in _monsters(world):
		sections.append(world.section_of(f.home_x))
	assert_eq(sections, [0, 0, 1, 1, 2, 2] as Array[int], "two monsters per sub-room")


func test_both_door_sizes_are_valid_and_the_large_one_needs_more_damage() -> void:
	var small: DoorData = load("res://data/doors/door_small.tres") as DoorData
	var large: DoorData = load("res://data/doors/door_large.tres") as DoorData
	assert_eq(small.validate(), [] as Array[String])
	assert_eq(large.validate(), [] as Array[String])
	assert_gt(large.max_hp, small.max_hp)
	assert_gt(large.hurtbox.width, small.hurtbox.width)
	assert_gt(large.hurtbox.height, small.hurtbox.height)


func test_a_closed_barrier_stops_the_player_until_its_sub_room_is_cleared() -> void:
	var world: SimWorld = _dungeon()
	var ranger: SimFighter = world.fighters[0]
	var bx: int = world.room.barriers[0]
	for f: SimFighter in _monsters(world).slice(0, 2):
		f.x = world.room.left + 600  # out of the way; their homes keep the barrier shut
	ranger.x = bx - 2000
	var events: Array[StringName] = []
	for _i: int in 90:
		world.step([InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT)] as Array[InputFrame])
	assert_true(world.barrier_closed(0))
	assert_eq(ranger.x, bx - world.movement.half_width, "pressed against the wall")
	var monsters: Array[SimFighter] = _monsters(world)
	_kill(world, monsters[0])
	assert_true(world.barrier_closed(0), "one monster of the sub-room still stands")
	_kill(world, monsters[1])
	for event: SimEvent in world.events:
		events.append(event.type)
	assert_eq(events.count(&"barrier_open"), 1)
	assert_false(world.barrier_closed(0))
	assert_true(world.barrier_closed(1), "the next barrier waits for the next sub-room")
	for _i: int in 60:
		world.step([InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT)] as Array[InputFrame])
	assert_gt(ranger.x, bx, "walks through once it opens")


func test_monsters_behind_a_closed_barrier_wait_and_cannot_be_pushed_through() -> void:
	var world: SimWorld = _dungeon()
	var ranger: SimFighter = world.fighters[0]
	var bx: int = world.room.barriers[0]
	var waiting: SimFighter = _monsters(world)[2]
	ranger.x = bx - 400
	_idle(world, 60)
	assert_eq(waiting.x, waiting.home_x, "a later sub-room does not aggro through the wall")
	waiting.x = bx - 3000
	world.clamp_to_barriers()
	assert_eq(waiting.x, bx + world.movement.half_width, "stays on its own side")


func test_the_door_cannot_be_hurt_while_monsters_stand() -> void:
	var world: SimWorld = _dungeon()
	var door: SimFighter = _door(world)
	var ranger: SimFighter = world.fighters[0]
	ranger.x = door.x - 800
	ranger.facing = SimFighter.RIGHT
	assert_true(world.door_locked(door))
	_press(world, InputFrame.Z, 40)
	assert_eq(door.hp, world.characters[door.character].max_hp, "locked: no damage")


func test_with_every_monster_down_the_door_takes_hits_but_never_reacts() -> void:
	var world: SimWorld = _dungeon()
	var events: Array[StringName] = []
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	for event: SimEvent in world.events:
		events.append(event.type)
	assert_eq(events.count(&"door_unlock"), 1, "the last death unlocks it")
	assert_eq(events.count(&"barrier_open"), 2)
	var door: SimFighter = _door(world)
	assert_false(world.door_locked(door))
	var ranger: SimFighter = world.fighters[0]
	ranger.x = door.x - 800
	ranger.facing = SimFighter.RIGHT
	_press(world, InputFrame.Z, 40)
	assert_lt(door.hp, world.characters[door.character].max_hp, "kicks hurt it")
	assert_eq(door.x, world.room.door_x, "no pushback")
	assert_eq(door.kd, 0, "no KD")
	assert_eq(door.hitstun, 0, "no hitstun")
	assert_true(door.is_grounded())


func test_arrows_break_doors_too() -> void:
	var world: SimWorld = _dungeon()
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	var door: SimFighter = _door(world)
	var ranger: SimFighter = world.fighters[0]
	ranger.x = door.x - 3000
	ranger.facing = SimFighter.RIGHT
	_press(world, InputFrame.X, 40)
	assert_lt(door.hp, world.characters[door.character].max_hp)


func test_a_broken_door_ends_the_stage_after_its_delay() -> void:
	var world: SimWorld = _dungeon()
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	var door: SimFighter = _door(world)
	var data: DoorData = world.characters[door.character] as DoorData
	door.hp = 1
	var ranger: SimFighter = world.fighters[0]
	ranger.x = door.x - 800
	ranger.facing = SimFighter.RIGHT
	var broke_at: int = -1
	var exits: Array[int] = []
	var previous: int = 0
	for i: int in 240:
		var now: int = InputFrame.Z if i == 0 else 0
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		for event: SimEvent in world.events:
			if event.type == &"door_break":
				broke_at = world.tick
			elif event.type == &"stage_exit":
				exits.append(world.tick)
	assert_gt(broke_at, 0, "one kick breaks it")
	assert_true(world.door_broken())
	assert_false(SimCombat.can_be_hit(door), "a broken door is gone")
	assert_eq(exits.size(), 1, "the stage ends once")
	# The breaking hit's hit-stop pauses the count (a couple of ticks).
	assert_between(exits[0] - broke_at, data.break_delay_ticks, data.break_delay_ticks + 6, "after the break delay")
	world.reset_dummies()
	assert_true(world.door_broken(), "F4 does not rebuild the door")


func test_a_one_tick_delay_exits_on_the_next_tick() -> void:
	var world: SimWorld = _dungeon()
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	var door: SimFighter = _door(world)
	var quick: DoorData = (world.characters[door.character] as DoorData).duplicate() as DoorData
	quick.break_delay_ticks = 1
	world.characters[door.character] = quick
	door.hp = 1
	SimCombat._take_hit(world, SimFighter.RIGHT, door, world.characters[0].moveset.moves[0], 5)
	assert_true(door.is_dead())
	var exits: int = 0
	world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
	for event: SimEvent in world.events:
		exits += 1 if event.type == &"stage_exit" else 0
	assert_eq(exits, 1, "exactly one tick after the break")


func test_a_long_dash_attack_cannot_cross_a_closed_barrier() -> void:
	var world: SimWorld = _dungeon()
	var ranger: SimFighter = world.fighters[0]
	var bx: int = world.room.barriers[0]
	ranger.x = bx - world.movement.half_width
	var start_x: PackedInt64Array = PackedInt64Array()
	for f: SimFighter in world.fighters:
		start_x.append(f.x)
	ranger.x = bx + 300  # as if one 580-unit root-motion step jumped the wall
	world.clamp_to_barriers(start_x)
	assert_eq(ranger.x, bx - world.movement.half_width, "back on the side it started")


func test_a_respawn_goes_home_even_from_beyond_a_closed_barrier() -> void:
	var world: SimWorld = _dungeon()
	var ranger: SimFighter = world.fighters[0]
	var bx: int = world.room.barriers[0]
	var data: CharacterData = world.characters[ranger.character]
	assert_gt(data.respawn_ticks, 0, "players respawn")
	assert_lt(ranger.home_x, bx)
	ranger.x = bx + 2000  # died beyond the barrier
	ranger.hp = 0
	ranger.down_state = SimFighter.DEAD
	ranger.down_ticks = 1
	assert_true(world.barrier_closed(0))
	_idle(world, 1)
	assert_eq(ranger.hp, data.max_hp, "respawned this tick")
	assert_true(world.barrier_closed(0))
	assert_eq(ranger.x, ranger.home_x, "home, not the barrier's far face")


func test_carry_moves_do_not_drag_the_door() -> void:
	var world: SimWorld = _dungeon()
	var door: SimFighter = _door(world)
	var ranger: SimFighter = world.fighters[0]
	var door_x: int = door.x
	var carry: MoveData = null
	var moves: MoveSet = world.characters[0].moveset
	for move: MoveData in moves.moves:
		if move.carries_at(1):
			carry = move
	assert_not_null(carry, "the ranger has a carrying move")
	ranger.move = moves.index_of(carry.id)
	ranger.move_tick = 1
	ranger.hit_keys.append(door.id)
	SimCombat._carry(world, ranger, 500)
	assert_eq(door.x, door_x, "the door stays put")


func test_door_and_barrier_placement_is_validated() -> void:
	var world: SimWorld = _dungeon()
	var room: RoomLayout = world.room.duplicate() as RoomLayout
	room.door_x = room.right
	assert_false(room.validate(world.movement).is_empty(), "door outside the room")
	room = world.room.duplicate() as RoomLayout
	room.barriers = PackedInt32Array([19000, 9000])
	assert_false(room.validate(world.movement).is_empty(), "barriers out of order")
	room = world.room.duplicate() as RoomLayout
	room.door_x = 8000
	assert_false(room.validate(world.movement).is_empty(), "door left of a barrier")
	var bad: DoorData = (load("res://data/doors/door_small.tres") as DoorData).duplicate() as DoorData
	bad.break_delay_ticks = 0
	assert_false(bad.validate().is_empty())


func test_a_door_run_is_deterministic() -> void:
	var a: SimWorld = _dungeon()
	var b: SimWorld = _dungeon()
	for world: SimWorld in [a, b]:
		for f: SimFighter in _monsters(world):
			_kill(world, f)
		world.fighters[0].x = world.door_fighter().x - 800
	var previous: int = 0
	for i: int in 400:
		var now: int = InputFrame.Z if i % 3 == 0 else (InputFrame.X if i % 7 == 0 else 0)
		a.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		b.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		assert_eq(a.state_hash(), b.state_hash())
		if a.state_hash() != b.state_hash():
			break


func test_change_setup_swaps_the_world_in_place_when_reloading_is_off() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"arena"
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	await get_tree().process_frame
	assert_null(driver.world.room.door)
	driver.change_setup(&"dungeon")
	assert_eq(driver.setup, &"dungeon")
	assert_eq(SimDriver.setup_override, &"dungeon", "kept for the scene reload")
	assert_not_null(driver.world.door_fighter())


func test_stage_two_ends_with_the_phoru_chief() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon_2", 1)
	assert_not_null(world)
	assert_eq((world.characters[world.door_fighter().character] as DoorData).size, DoorData.Size.LARGE)
	assert_eq(world.room.validate(world.movement), [] as Array[String])
	var last: SimFighter = _monsters(world)[_monsters(world).size() - 1]
	assert_eq(world.characters[last.character].id, &"phoru_chief")
	assert_eq(last.hp, 12000)
	assert_eq(SimSetup.next_stage(&"dungeon"), &"dungeon_2")
	assert_eq(SimSetup.next_stage(&"dungeon_2"), &"dungeon_3")
	assert_eq(SimSetup.next_stage(&"dungeon_3"), &"", "the boss room is the last")
	assert_eq(TrainingHud.room_title(&"dungeon_2"), "Forest Road  -  Stage 2")


func test_the_chief_hits_hard_and_knocks_down() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, world.room.spawn_x + 1100)
	var ranger: SimFighter = world.fighters[0]
	var hp: int = ranger.hp
	var knocked: bool = false
	var max_kd: int = 0
	for _i: int in 120:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			knocked = knocked or (event.type == &"knockdown" and event.actor == ranger.id)
		max_kd = maxi(max_kd, ranger.kd)
	assert_eq(hp - ranger.hp, 450, "one slam: 100% of attack 450")
	assert_true(world.is_monster(chief))
	assert_true(knocked or max_kd > 0, "the slam builds KD (40)")


func test_nobody_walks_past_a_standing_door() -> void:
	var world: SimWorld = _dungeon()
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	var door: SimFighter = _door(world)
	var ranger: SimFighter = world.fighters[0]
	ranger.x = door.x - 2000
	for _i: int in 120:
		world.step([InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT)] as Array[InputFrame])
	assert_eq(ranger.x, door.x - world.characters[door.character].hurtbox.width / 2, "stopped at its face")


func test_the_boss_room_has_no_door_and_no_barriers_and_the_king() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon_3", 1)
	assert_not_null(world)
	assert_null(world.room.door)
	assert_null(world.door_fighter())
	assert_eq(world.room.barriers.size(), 0)
	assert_eq(world.room.validate(world.movement), [] as Array[String])
	var king: SimFighter = null
	for f: SimFighter in _monsters(world):
		if world.characters[f.character].id == &"phoru_king":
			king = f
	assert_not_null(king)
	assert_eq(king.hp, 30000)
	assert_eq(world.monsters_left(), 3)
	assert_eq(TrainingHud.room_title(&"dungeon_3"), "Forest Road  -  Boss")
	assert_eq(StageBanner.status_text(world), "BOSS  -  monsters left: 3")
	for f: SimFighter in _monsters(world):
		_kill(world, f)
	_idle(world, 400)
	assert_eq(world.monsters_left(), 0, "the boss stays down")
