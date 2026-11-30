extends GutTest
## M1 hit reactions: launches lift the target (>>ZZ), airborne targets are
## juggled with decaying pops and growing gravity, airborne hitstun holds until
## landing, and KD hits knock the target away in a hop before it lies down.
## Elsword has no wall bounce, so walls only stop the target.

func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _move(id: StringName) -> MoveData:
	var moves: MoveSet = (load(SimSetup.RANGER) as CharacterData).moveset
	return moves.moves[moves.index_of(id)]


func _idle(world: SimWorld, ticks: int) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])


func _air_hit(pop: int) -> MoveData:
	var move: MoveData = MoveData.new()
	move.id = &"test_air_hit"
	move.kd = 0
	move.air_pop_vy = pop
	move.hitstun_ticks = 20
	move.pushback = 0
	return move


func test_dash_zz_launches_the_target_and_raises_the_kd_cap() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	var launch: MoveData = _move(&"ranger_dash_zz")
	SimCombat._take_hit(world, 1, dummy, launch, 10)
	assert_false(dummy.is_grounded(), "launched")
	assert_eq(dummy.vy, launch.launch_vy)
	assert_eq(dummy.vx, launch.launch_vx, "pushed a little away")
	assert_gt(SimCombat.kd_limit(world.characters[dummy.character], dummy), 130, "the launch raised the cap")
	var apex: int = 0
	for _i: int in 80:
		_idle(world, 1)
		apex = maxi(apex, dummy.y)
		if dummy.is_grounded():
			break
	assert_between(apex, 1600, 2400, "a launch lifts about one jump high (apex %d)" % apex)
	assert_true(dummy.is_grounded())
	assert_false(dummy.is_down(), "a launch alone does not knock down")


func test_airborne_hitstun_holds_until_landing() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	SimCombat._take_hit(world, 1, dummy, _move(&"ranger_dash_zz"), 10)
	dummy.hitstun = 3
	_idle(world, 10)
	assert_false(dummy.is_grounded())
	assert_gt(dummy.hitstun, 0, "still helpless in the air")


func test_air_hits_pop_less_each_time_and_gravity_grows() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	var data: CharacterData = world.characters[dummy.character]
	dummy.ground = SimFighter.IN_AIR
	dummy.y = 1500
	var pops: Array[int] = []
	for i: int in 4:
		dummy.vy = -50
		SimCombat._take_hit(world, 1, dummy, _air_hit(100), 10)
		pops.append(dummy.vy)
	assert_eq(pops, [100, 100 - data.juggle_decay_pct, 100 - 2 * data.juggle_decay_pct, 100 - 3 * data.juggle_decay_pct] as Array[int], "juggle decay")
	assert_eq(dummy.juggle, 4)
	var vy_before: int = dummy.vy
	_idle(world, 1)
	assert_eq(vy_before - dummy.vy, world.movement.gravity + 4 * data.juggle_gravity_step, "gravity scaling")


func test_enough_air_hits_stop_popping() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	var data: CharacterData = world.characters[dummy.character]
	dummy.ground = SimFighter.IN_AIR
	dummy.y = 1500
	dummy.juggle = 100 / data.juggle_decay_pct + 1
	dummy.vy = -50
	SimCombat._take_hit(world, 1, dummy, _air_hit(100), 10)
	assert_eq(dummy.vy, -50, "a long juggle no longer keeps the target up")


func test_landing_clears_the_juggle() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	dummy.ground = SimFighter.IN_AIR
	dummy.y = 300
	dummy.juggle = 3
	dummy.vx = 50
	dummy.hitstun = 5
	_idle(world, 10)
	assert_true(dummy.is_grounded())
	assert_eq(dummy.juggle, 0)
	assert_eq(dummy.vx, 0, "a stunned target stops sliding on landing")


func test_the_fourth_kick_knocks_the_target_away_then_it_lies_down() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	var start_x: int = dummy.x
	var kick: MoveData = _move(&"ranger_z4")
	SimCombat._take_hit(world, 1, dummy, kick, 10)
	assert_eq(dummy.down_state, SimFighter.DOWN_FALLING, "knocked away in a hop")
	assert_false(dummy.is_grounded())
	_idle(world, 40)
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING, "lands and lies down")
	assert_gt(dummy.x - start_x, kick.pushback + 600, "slid at least a body width away")


func test_an_airborne_knockdown_without_launch_drops_the_targets_own_drift() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	dummy.ground = SimFighter.IN_AIR
	dummy.y = 2000
	dummy.vx = -100
	var move: MoveData = MoveData.new()
	move.id = &"test_air_kd"
	move.hit_type = MoveData.HitType.KNOCKDOWN
	SimCombat._take_hit(world, 0, dummy, move, 10)
	assert_eq(dummy.down_state, SimFighter.DOWN_FALLING)
	assert_eq(dummy.vx, 0, "launch_vx 0: no drift back toward the attacker")
	var x: int = dummy.x
	_idle(world, 1)
	assert_eq(dummy.x, x, "falls straight down")


func test_negative_reaction_speeds_fail_validation() -> void:
	for field: StringName in [&"launch_vy", &"launch_vx", &"air_pop_vy"]:
		var move: MoveData = MoveData.new()
		move.id = &"test_bad"
		move.set(field, -10)
		assert_false(move.validate().is_empty(), "%s < 0 is rejected" % field)


func test_a_launcher_on_an_airborne_target_decays_with_the_juggle() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = world.fighters[1]
	var data: CharacterData = world.characters[dummy.character]
	var launcher: MoveData = MoveData.new()
	launcher.id = &"test_launcher"
	launcher.launch_vy = 270
	launcher.air_pop_vy = 90
	launcher.hitstun_ticks = 20
	launcher.pushback = 0
	dummy.ground = SimFighter.IN_AIR
	dummy.y = 2000
	dummy.vy = -50
	dummy.juggle = 3
	SimCombat._react(dummy, data, launcher, 1)
	assert_eq(dummy.vy, 270 * maxi(0, 100 - 3 * data.juggle_decay_pct) / 100, "the launch speed decays like an air pop")
	assert_eq(dummy.juggle, 4)
