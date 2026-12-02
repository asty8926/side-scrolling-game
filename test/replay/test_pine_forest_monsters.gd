extends GutTest
## Two more Pine Hollow monsters (all values [ours]): the Tree Knight (a
## melee fairy-knight with a stick slash and a lunge; Elwiki, White Mist
## Swamp) and the Apple Mong (keeps its distance and throws apples that fly
## through other monsters; Elwiki, Tree of El).


func _room_with(path: String, offset: int) -> SimWorld:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	SimSetup.add_monster_at(world, path, world.room.spawn_x + offset)
	return world


func _run(world: SimWorld, ticks: int, events: Array[SimEvent] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)


func test_both_monsters_have_valid_data() -> void:
	for path: String in [SimSetup.TREE_KNIGHT, SimSetup.APPLE_MONG]:
		var data: CharacterData = load(path) as CharacterData
		assert_not_null(data, path)
		assert_eq(data.validate(), [] as Array[String], path)
		assert_eq(data.ai, CharacterData.AiKind.WALKER)
	var mong: CharacterData = load(SimSetup.APPLE_MONG) as CharacterData
	assert_eq(mong.ai_retreat_range, 4200)
	assert_eq(mong.ai_stop_range, 4500)
	var knight: CharacterData = load(SimSetup.TREE_KNIGHT) as CharacterData
	assert_eq(knight.ai_retreat_range, 0)
	var slinger: CharacterData = load("res://data/characters/slinger_phoru.tres") as CharacterData
	assert_eq(slinger.ai_retreat_range, 0, "the Slinger still stands in its pocket")


func test_pine_hollow_spawns_the_new_monsters() -> void:
	var kinds: Dictionary[StringName, int] = {}
	for setup: StringName in [&"pine_1", &"pine_2", &"pine_3"]:
		var world: SimWorld = SimSetup.create(setup, 1)
		for fighter: SimFighter in world.fighters:
			if not world.is_monster(fighter):
				continue
			var id: StringName = world.characters[fighter.character].id
			if kinds.has(id):
				kinds[id] += 1
			else:
				kinds[id] = 1
	assert_true(kinds.has(&"tree_knight"))
	assert_true(kinds.has(&"apple_mong"))
	assert_true(kinds.has(&"phoru_chief"))


func test_the_tree_knight_lunges_from_farther_than_its_slash() -> void:
	var world: SimWorld = _room_with(SimSetup.TREE_KNIGHT, 3500)
	var events: Array[SimEvent] = []
	var start_x: int = world.fighters[1].x
	_run(world, 180, events)
	var used_leap: bool = false
	for event: SimEvent in events:
		if event.type == &"move_start" and event.move_id == &"tree_knight_leap":
			used_leap = true
	assert_true(used_leap, "uses the lunge when the ranger is outside slash range")
	assert_lt(world.fighters[1].x, start_x, "the lunge carries it forward")


func test_the_apple_mong_keeps_its_distance_and_hits_with_an_apple() -> void:
	var world: SimWorld = _room_with(SimSetup.APPLE_MONG, 7000)
	var events: Array[SimEvent] = []
	var ranger: SimFighter = world.fighters[0]
	var hp: int = ranger.hp
	var apple_style: StringName = &""
	for _i: int in 240:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)
		if apple_style == &"" and not world.projectiles.is_empty():
			apple_style = ProjectileView.style_of(world, world.projectiles[0])
	var mong: SimFighter = world.fighters[1]
	assert_gte(absi(mong.x - ranger.x), 3500, "stays back")
	var thrown: int = 0
	var hits: int = 0
	for event: SimEvent in events:
		if event.type == &"projectile" and event.actor == mong.id:
			thrown += 1
		elif event.type == &"hit" and event.actor == mong.id and event.target == ranger.id:
			hits += 1
	assert_gt(thrown, 0, "throws")
	assert_gt(hits, 0, "the apple lands")
	assert_lt(ranger.hp, hp)
	assert_eq(apple_style, &"apple")


func test_the_apple_mong_walks_away_when_the_player_steps_in() -> void:
	var world: SimWorld = _room_with(SimSetup.APPLE_MONG, 1500)
	var ranger: SimFighter = world.fighters[0]
	var mong: SimFighter = world.fighters[1]
	var start: int = absi(mong.x - ranger.x)
	assert_lt(start, 2000)
	_run(world, 180)
	var distance: int = absi(mong.x - ranger.x)
	assert_gt(distance, start, "backs off")
	assert_gte(distance, 3500, "returns to its pocket")
	assert_eq(mong.facing, SimFighter.LEFT if mong.x > ranger.x else SimFighter.RIGHT, "faces the player while backing off")
	var settled: int = mong.x
	_run(world, 20)
	assert_eq(mong.x, settled, "the pocket has a stationary band, so it does not jitter")


func test_an_apple_flies_through_another_monster() -> void:
	var world: SimWorld = _room_with(SimSetup.APPLE_MONG, 4500)
	var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, world.room.spawn_x + 2500)
	var phoru_hp: int = phoru.hp
	var events: Array[SimEvent] = []
	_run(world, 140, events)
	var mong_id: int = world.fighters[1].id
	var hit_ranger: bool = false
	for event: SimEvent in events:
		if event.type == &"hit" and event.actor == mong_id:
			assert_eq(event.target, world.fighters[0].id, "only the player is hit")
			hit_ranger = true
	assert_true(hit_ranger)
	assert_eq(phoru.hp, phoru_hp, "the Phoru in the way is untouched")


func _assert_deterministic(path: String, offset: int) -> void:
	var a: SimWorld = _room_with(path, offset)
	var b: SimWorld = _room_with(path, offset)
	var previous: int = 0
	var mismatch: int = -1
	for i: int in 600:
		var held: int = InputFrame.Z if i % 37 == 0 else (InputFrame.X if i % 53 == 0 else 0)
		var frame: Array[InputFrame] = [InputFrame.from_held(0, previous, held)] as Array[InputFrame]
		a.step(frame)
		b.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		if mismatch < 0 and a.state_hash() != b.state_hash():
			mismatch = i
	assert_eq(mismatch, -1, "%s: hashes agree on every tick" % path)
	assert_lt(a.fighters[0].hp, a.characters[0].max_hp, "%s reached and hit the ranger" % path)


func test_the_tree_knight_is_deterministic() -> void:
	_assert_deterministic(SimSetup.TREE_KNIGHT, 3500)


func test_the_apple_mong_is_deterministic() -> void:
	_assert_deterministic(SimSetup.APPLE_MONG, 6000)
