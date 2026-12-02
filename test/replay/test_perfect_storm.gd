extends GutTest
## Rena's third skill, Perfect Storm (ElWiki): a tornado that drifts slowly
## forward and hits up to 7 times; Rena is invincible while casting.


func _training() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _storm(world: SimWorld) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(&"ranger_perfect_storm")]


func _cast(world: SimWorld, ticks: int, events: Array[SimEvent] = []) -> void:
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	var previous: int = 0
	for i: int in ticks:
		var now: int = InputFrame.SKILL_3 if i == 0 else 0
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		events.append_array(world.events)


func _dummy(world: SimWorld) -> SimFighter:
	return world.fighters[1]


func test_the_skill_data_matches_elwiki() -> void:
	var world: SimWorld = _training()
	var storm: MoveData = _storm(world)
	assert_eq(storm.validate(), [] as Array[String])
	assert_eq(storm.button, MoveData.AttackButton.SKILL_3)
	assert_eq(storm.mp_cost, 200)
	assert_eq(storm.cooldown_ticks, 780, "13 s")
	assert_eq(storm.damage_percent, 640)
	assert_eq(storm.projectiles[0].max_hits, 7)


func test_the_tornado_hits_the_dummy_seven_times_and_spends_200_mp() -> void:
	var world: SimWorld = _training()
	var events: Array[SimEvent] = []
	_cast(world, 1, events)
	assert_eq(world.fighters[0].mp_points(), 300 - 200, "200 MP spent on the cast tick")
	_cast_idle_collect(world, 239, events)
	var hits: int = 0
	var started: bool = false
	for event: SimEvent in events:
		if event.type == &"hit" and event.move_id == &"ranger_perfect_storm":
			hits += 1
		started = started or (event.type == &"move_start" and event.move_id == &"ranger_perfect_storm")
	assert_true(started, "physical D casts it")
	assert_eq(hits, 7, "seven hits, then it is spent")


func test_the_tornado_drifts_forward_slowly_and_passes_through() -> void:
	var world: SimWorld = _training()
	_cast(world, 20)
	assert_eq(world.projectiles.size(), 1)
	var start_x: int = world.projectiles[0].x
	_cast_idle(world, 30)
	assert_eq(world.projectiles.size(), 1, "still there after hitting the dummy")
	assert_between(world.projectiles[0].x - start_x, 25 * 10, 30 * 10, "10 sub per tick (hit-stop pauses it)")


func _cast_idle(world: SimWorld, ticks: int) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])


func test_rena_is_invincible_while_casting_and_backflips() -> void:
	var world: SimWorld = _training()
	var ranger: SimFighter = world.fighters[0]
	var x: int = ranger.x
	_cast(world, 2)
	assert_true(ranger.is_invulnerable() or SimCombat.is_skill_blackout_caster(world, ranger), "invincible during the cast")
	assert_false(SimCombat.can_be_hit_in(world, ranger))
	# Invuln lasts for the 24-tick blackout, a little longer than the 17-tick
	# invincible_to window of the move itself.
	_cast_idle(world, 30)
	assert_lt(ranger.x, x, "the backflip moves her back")
	assert_true(SimCombat.can_be_hit_in(world, ranger), "not after the blackout")


func test_a_second_cast_waits_for_the_cooldown() -> void:
	var world: SimWorld = _training()
	_cast(world, 60)
	var denied: bool = false
	var events: Array[SimEvent] = []
	_cast(world, 2, events)
	for event: SimEvent in events:
		denied = denied or event.type == &"skill_denied"
	assert_true(denied)


func test_multi_hit_settings_are_validated() -> void:
	var shot: ProjectileData = ProjectileData.new()
	shot.spawn_tick = 0
	shot.max_hits = 3
	shot.rehit_ticks = 0
	assert_false(shot.validate(0, 0).is_empty(), "multi-hit needs a rehit delay")


func test_the_view_draws_a_tornado() -> void:
	var world: SimWorld = _training()
	_cast(world, 20)
	assert_eq(ProjectileView.style_of(world, world.projectiles[0]), &"storm")


func test_a_storm_is_deterministic_and_survives_a_snapshot() -> void:
	var world: SimWorld = _training()
	_cast(world, 50)
	var data: PackedByteArray = world.snapshot()
	var copy: SimWorld = _training()
	assert_eq(copy.restore(data), OK)
	assert_eq(copy.projectiles[0].hits, world.projectiles[0].hits)
	for _i: int in 100:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		copy.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
	assert_eq(copy.state_hash(), world.state_hash())


func test_the_hud_lists_the_third_skill() -> void:
	var world: SimWorld = _training()
	var skills: Array[MoveData] = TrainingHud.skills_of(world, world.fighters[0])
	assert_eq(skills.size(), 4, "A, S, D and C (Crescent Kick)")
	assert_eq(TrainingHud.skill_text(skills[2], world.fighters[0]), "[D]  Perfect Storm  200 MP")


func _cast_idle_collect(world: SimWorld, ticks: int, events: Array[SimEvent]) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)


func test_pulses_are_exactly_the_rehit_gap_apart() -> void:
	var world: SimWorld = _training()
	var shot: ProjectileData = _storm(world).projectiles[0]
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	var previous: int = 0
	var pulses: int = 0
	for i: int in 240:
		var now: int = InputFrame.SKILL_3 if i == 0 else 0
		var before: int = world.projectiles[0].rehit_left if world.projectiles.size() == 1 else -1
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		var hit: bool = false
		for event: SimEvent in world.events:
			hit = hit or (event.type == &"hit" and event.move_id == &"ranger_perfect_storm")
		if hit:
			pulses += 1
			assert_eq(before, 0, "a pulse only when the timer has run out")
			if world.projectiles.size() == 1:
				assert_eq(world.projectiles[0].rehit_left, shot.rehit_ticks - 1, "this step plus rehit_ticks - 1 waiting steps = rehit_ticks")
	assert_eq(pulses, shot.max_hits)
