extends GutTest
## Recovery drops (ElWiki Power-ups, "Recovery Items"): monsters may drop
## food (HP %) or fruit (MP) on death; walking over it recovers the player.


func _world() -> SimWorld:
	return SimSetup.create(&"test_room", 7)


func _kill(world: SimWorld, f: SimFighter) -> void:
	f.hp = 0
	SimCombat._die(world, f, world.characters[f.character])


func _idle(world: SimWorld, ticks: int, events: Array[StringName] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			events.append(event.type)


func test_the_pickup_and_monster_drop_data_are_valid() -> void:
	for id: String in ["egg", "seasoned_chicken", "blueberry", "pear"]:
		var data: PickupData = load("res://data/pickups/%s.tres" % id) as PickupData
		assert_eq(data.validate(), [] as Array[String], id)
	var phoru: CharacterData = load(SimSetup.PHORU) as CharacterData
	assert_eq(phoru.drops.size(), 2)
	assert_eq(phoru.drop_chance_pct, 35)
	var chief: CharacterData = load(SimSetup.PHORU_CHIEF) as CharacterData
	assert_eq(chief.drop_chance_pct, 100)
	var bad: CharacterData = phoru.duplicate() as CharacterData
	bad.drop_chance_pct = 101
	assert_false(bad.validate().is_empty())


func test_the_chief_always_drops_where_it_died() -> void:
	var world: SimWorld = _world()
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, 3000)
	_kill(world, chief)
	assert_eq(world.pickups.size(), 1)
	var pickup: SimPickup = world.pickups[0]
	assert_eq(pickup.x, 3000)
	assert_true([&"seasoned_chicken", &"pear"].has(world.pickup_data(pickup).id))
	var drop: bool = false
	for event: SimEvent in world.events:
		drop = drop or event.type == &"drop"
	assert_true(drop)


func _drop_of(world: SimWorld, id: StringName, x: int) -> SimPickup:
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, x)
	var data: CharacterData = world.characters[chief.character]
	var pickup: SimPickup = SimPickup.new()
	pickup.id = world.take_id()
	pickup.character = chief.character
	for i: int in data.drops.size():
		if data.drops[i].id == id:
			pickup.index = i
	pickup.x = x
	pickup.y = 0
	pickup.ticks_left = SimWorld.PICKUP_LIFETIME_TICKS
	world.pickups.append(pickup)
	chief.x = x + 20000  # out of the way
	chief.home_x = chief.x
	return pickup


func test_walking_over_food_heals_a_share_of_max_hp() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var max_hp: int = world.characters[ranger.character].max_hp
	ranger.hp = max_hp / 2
	_drop_of(world, &"seasoned_chicken", ranger.x + 1500)
	var events: Array[StringName] = []
	_idle(world, 2, events)
	assert_eq(world.pickups.size(), 1, "not in reach yet")
	for _i: int in 60:
		world.step([InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT)] as Array[InputFrame])
		for event: SimEvent in world.events:
			events.append(event.type)
	assert_true(events.has(&"pickup"))
	assert_eq(world.pickups.size(), 0)
	assert_eq(ranger.hp, max_hp / 2 + max_hp * 25 / 100)


func test_fruit_restores_mp_up_to_the_cap() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var max_mp: int = world.characters[ranger.character].max_mp
	ranger.mp = (max_mp - 30) * SimFighter.MP_UNIT
	_drop_of(world, &"pear", ranger.x)
	_idle(world, 1)
	assert_eq(ranger.mp_points(), max_mp, "pear +100 capped")


func test_food_never_heals_past_max_hp() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	_drop_of(world, &"seasoned_chicken", ranger.x)
	_idle(world, 1)
	assert_eq(ranger.hp, world.characters[ranger.character].max_hp)


func test_pickups_vanish_after_their_lifetime() -> void:
	var world: SimWorld = _world()
	var pickup: SimPickup = _drop_of(world, &"egg", world.fighters[0].x + 9000)
	pickup.ticks_left = 3
	_idle(world, 2)
	assert_eq(world.pickups.size(), 1)
	_idle(world, 1)
	assert_eq(world.pickups.size(), 0)


func test_drops_are_seeded_and_about_their_chance() -> void:
	var counts: Array[int] = []
	for run: int in 2:
		var world: SimWorld = _world()
		var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, 20000)
		var drops: int = 0
		for i: int in 200:
			world.pickups.clear()
			phoru.down_state = SimFighter.STANDING
			_kill(world, phoru)
			drops += world.pickups.size()
		counts.append(drops)
	assert_eq(counts[0], counts[1], "same seed, same drops")
	assert_between(counts[0], 40, 100, "about 35% of 200")


func test_pickups_cap_at_the_snapshot_limit() -> void:
	var world: SimWorld = _world()
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, 20000)
	for i: int in SimWorld.MAX_PICKUPS + 5:
		_kill(world, chief)
	assert_eq(world.pickups.size(), SimWorld.MAX_PICKUPS)


func test_pickups_survive_a_snapshot_round_trip_and_bad_data_is_refused() -> void:
	var world: SimWorld = _world()
	var chief: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_CHIEF, 20000)
	_kill(world, chief)
	var data: PackedByteArray = world.snapshot()
	var copy: SimWorld = _world()
	SimSetup.add_monster_at(copy, SimSetup.PHORU_CHIEF, 20000)
	assert_eq(copy.restore(data), OK)
	assert_eq(copy.pickups.size(), 1)
	assert_eq(copy.state_hash(), world.state_hash())
	world.pickups[0].index = 9
	var bad: PackedByteArray = world.snapshot()
	var before: String = copy.state_hash()
	assert_eq(copy.restore(bad), ERR_INVALID_DATA)
	assert_push_error_count(1, "the bad pickup is reported")
	assert_eq(copy.state_hash(), before, "a bad snapshot leaves the state alone")


func test_the_pickup_view_draws_each_item_and_drops_it_when_taken() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"dungeon"
	driver.paused = true
	add_child_autofree(driver)
	var view: PickupView = PickupView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var phoru: SimFighter = null
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			phoru = f
			break
	var pickup: SimPickup = SimPickup.new()
	pickup.id = world.take_id()
	pickup.character = phoru.character
	pickup.x = world.fighters[0].x + 1500
	pickup.ticks_left = SimWorld.PICKUP_LIFETIME_TICKS
	world.pickups.append(pickup)
	driver.step_once()
	assert_eq(view.shown_ids(), [pickup.id] as Array[int])
	pickup.x = world.fighters[0].x
	driver.step_once()
	assert_eq(view.shown_ids(), [] as Array[int])


func test_a_hot_reload_keeps_each_pickup_its_item() -> void:
	var world: SimWorld = _world()
	var pickup: SimPickup = _drop_of(world, &"seasoned_chicken", world.fighters[0].x + 5000)
	var old: CharacterData = world.characters[pickup.character]
	assert_gt(old.drops.size(), 1, "the Chief drops more than one item")
	var swapped: CharacterData = old.duplicate() as CharacterData
	var reversed: Array[PickupData] = old.drops.duplicate()
	reversed.reverse()
	swapped.drops = reversed
	assert_eq(world.replace_character(pickup.character, swapped), [] as Array[String])
	assert_eq(world.pickups.size(), 1)
	assert_eq(world.pickup_data(world.pickups[0]).id, &"seasoned_chicken", "same item after a reorder")
	var without: CharacterData = old.duplicate() as CharacterData
	var others: Array[PickupData] = []
	for item: PickupData in old.drops:
		if item.id != &"seasoned_chicken":
			others.append(item)
	without.drops = others
	assert_eq(world.replace_character(pickup.character, without), [] as Array[String])
	assert_true(world.pickups.is_empty(), "the item no longer exists")


func test_a_dying_player_cannot_take_a_pickup() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.hp = 0
	ranger.down_state = SimFighter.DOWN_LYING
	ranger.down_ticks = 30
	_drop_of(world, &"seasoned_chicken", ranger.x)
	_idle(world, 2)
	assert_eq(ranger.hp, 0, "a lethal hit is not undone")
	assert_eq(world.pickups.size(), 1, "left for a living player")
