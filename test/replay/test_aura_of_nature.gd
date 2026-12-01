extends GutTest
## Perfect Storm's Aura of Nature (ElWiki): a stationary area left where the
## tornado appears that recovers 5% HP and MP about every second for 3 s.


func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _shot(world: SimWorld) -> ProjectileData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(&"ranger_perfect_storm")].projectiles[0]


func _cast(world: SimWorld) -> void:
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	world.step([InputFrame.from_held(0, 0, InputFrame.SKILL_3)] as Array[InputFrame])


func _idle(world: SimWorld, ticks: int, events: Array[SimEvent] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)


func test_the_aura_data_matches_elwiki() -> void:
	var shot: ProjectileData = _shot(_world())
	assert_eq(shot.aura_ticks, 180, "3 s")
	assert_eq(shot.aura_hp_pct, 5)
	assert_eq(shot.aura_mp_pct, 5)
	assert_lt(shot.aura_period, 60, "a little faster than every second")


func test_the_cast_leaves_a_stationary_aura_where_the_tornado_appears() -> void:
	var world: SimWorld = _world()
	_cast(world)
	_idle(world, 20)
	assert_eq(world.auras.size(), 1)
	assert_eq(world.projectiles.size(), 1)
	var aura_x: int = world.auras[0].x
	_idle(world, 30)
	assert_eq(world.auras[0].x, aura_x, "the aura stays put while the tornado drifts on")
	assert_ne(world.projectiles[0].x, aura_x)


func test_a_player_inside_recovers_hp_and_mp_each_pulse_then_it_ends() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	_cast(world)
	_idle(world, 20)
	var aura: SimAura = world.auras[0]
	ranger.x = aura.x
	ranger.hp = 5000
	ranger.mp = 0
	var events: Array[SimEvent] = []
	_idle(world, 200, events)
	var heals: int = 0
	for event: SimEvent in events:
		if event.type == &"aura_heal" and event.actor == ranger.id:
			heals += 1
	assert_eq(heals, 3, "180 ticks / 55 = 3 pulses")
	assert_eq(ranger.hp, 5000 + 3 * 500, "5% of 10000 per pulse")
	assert_gte(ranger.mp_points(), 3 * 15, "5% of 300 MP per pulse (plus regen)")
	assert_true(world.auras.is_empty(), "gone after 3 s")


func test_a_player_outside_gets_nothing() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	_cast(world)
	_idle(world, 20)
	ranger.x = world.auras[0].x - 5000
	ranger.hp = 5000
	_idle(world, 100)
	assert_eq(ranger.hp, 5000)


func test_bad_aura_settings_are_refused() -> void:
	var shot: ProjectileData = ProjectileData.new()
	shot.aura_ticks = 60
	shot.aura_width = 0
	assert_string_contains("; ".join(shot.validate(0, 0)), "aura")


func test_recovery_percentages_must_be_0_to_100() -> void:
	var shot: ProjectileData = ProjectileData.new()
	assert_eq(shot.validate(shot.spawn_tick, shot.spawn_tick), [] as Array[String], "0 is fine (an aura may restore only one resource)")
	shot.aura_hp_pct = -5
	assert_string_contains("; ".join(shot.validate(0, 0)), "aura_hp_pct")
	shot.aura_hp_pct = 5
	shot.aura_mp_pct = 101
	assert_string_contains("; ".join(shot.validate(0, 0)), "aura_mp_pct")


func test_a_player_at_0_hp_is_not_healed() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	_cast(world)
	_idle(world, 20)
	ranger.x = world.auras[0].x
	ranger.hp = 0
	var events: Array[SimEvent] = []
	_idle(world, 120, events)
	assert_eq(ranger.hp, 0, "a dying player stays at 0")
	for event: SimEvent in events:
		assert_ne(event.type, &"aura_heal")


func test_an_aura_survives_a_snapshot() -> void:
	var world: SimWorld = _world()
	_cast(world)
	_idle(world, 30)
	var copy: SimWorld = _world()
	assert_eq(copy.restore(world.snapshot()), OK)
	assert_eq(copy.auras.size(), 1)
	_idle(world, 60)
	_idle(copy, 60)
	assert_eq(copy.state_hash(), world.state_hash())


func test_the_view_draws_the_aura() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var view: AuraView = AuraView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	_cast(driver.world)
	for _i: int in 20:
		driver.step_once()
	assert_eq(view.shown_ids(), [driver.world.auras[0].id] as Array[int])



func test_the_view_follows_an_aura_size_change() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var view: AuraView = AuraView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	_cast(driver.world)
	for _i: int in 20:
		driver.step_once()
	var shot: ProjectileData = driver.world.aura_data(driver.world.auras[0])
	var width: int = shot.aura_width
	shot.aura_width = width * 2
	driver.step_once()
	var size: Vector2 = view.mesh_size(driver.world.auras[0].id)
	shot.aura_width = width
	assert_almost_eq(size.x, SimUnits.to_meters(width * 2), 0.001, "the column is rebuilt to the new width")
