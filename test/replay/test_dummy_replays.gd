extends ReplayTest
## Training dummy (#45): HP, hitstun, KD and combo readout from the sim.

const Z: int = InputFrame.Z


func _dummy(result: ReplayRunner.Result) -> SimFighter:
	return result.world.fighters[1]


func _zzzz() -> ReplayRunner.Result:
	var presses: Dictionary[int, int] = {}
	for tick: int in range(0, 31, 6):
		presses[tick] = Z
	var result: ReplayRunner.Result = ReplayRunner.run(tapped(&"training", 40, presses))
	assert_true(result.ok, "\n".join(result.problems))
	return result


func test_zzzz_on_the_dummy_counts_four_and_the_fourth_knocks_down() -> void:
	var result: ReplayRunner.Result = _zzzz()
	var dummy: SimFighter = _dummy(result)
	assert_eq(events_of(result, "hit").size(), 4)
	var moves: MoveSet = (load(SimSetup.RANGER) as CharacterData).moveset
	var damage_sum: int = 0
	for move_id: StringName in [&"ranger_z1", &"ranger_z2", &"ranger_z3", &"ranger_z4"]:
		damage_sum += moves.moves[moves.index_of(move_id)].damage_percent  # ranger attack = 100
	assert_eq(moves.moves[moves.index_of(&"ranger_z4")].hit_type, MoveData.HitType.KNOCKDOWN, "ZZZZ is type KD (ElWiki)")
	assert_eq(dummy.combo, 4, "combo counter 4: still in hitstun between the hits")
	assert_eq(events_of(result, "knockdown").size(), 1, "the 4th kick knocks down")
	assert_true(dummy.is_down(), "lying down (or getting up) after ZZZZ")
	assert_eq(dummy.kd, 0, "a knockdown resets the gauge")
	# Z1-Z3 earn 1 NF; the Z4 finisher spends it on a 370% explosion (ElWiki).
	var burst: int = (load(SimSetup.RANGER) as CharacterData).nf_burst_pct
	assert_eq(dummy.hp, (load(SimSetup.DUMMY) as CharacterData).max_hp - damage_sum - burst)
	assert_eq(dummy.last_damage, 339 + burst)


func test_kd_and_combo_wear_off_after_hitstun() -> void:
	var presses: Dictionary[int, int] = {0: Z}
	var result: ReplayRunner.Result = ReplayRunner.run(tapped(&"training", 200, presses))
	var dummy: SimFighter = _dummy(result)
	assert_eq(dummy.hitstun, 0)
	assert_eq(dummy.kd, 0, "placeholder rule: KD recovers once out of hitstun")
	var again: ReplayRunner.Result = ReplayRunner.run(tapped(&"training", 200, {0: Z, 120: Z}))
	assert_eq(_dummy(again).combo, 1, "a hit after hitstun ended starts a new combo")


func test_pushback_moves_the_dummy_away() -> void:
	var result: ReplayRunner.Result = _zzzz()
	assert_gt(_dummy(result).x, SimSetup.DUMMY_OFFSET, "pushed away from the attacker")


func test_reset_restores_the_dummy() -> void:
	var result: ReplayRunner.Result = _zzzz()
	var world: SimWorld = result.world
	world.reset_dummies()
	var dummy: SimFighter = _dummy(result)
	assert_eq(dummy.hp, (load(SimSetup.DUMMY) as CharacterData).max_hp)
	assert_eq(dummy.kd, 0)
	assert_eq(dummy.combo, 0)
	assert_eq(dummy.hitstun, 0)
	assert_eq(dummy.x, world.room.spawn_x + SimSetup.DUMMY_OFFSET, "back at its training spot")
	assert_eq(world.fighters[0].hp, (load(SimSetup.RANGER) as CharacterData).max_hp, "the player is untouched")


func test_readout_shows_hp_kd_combo() -> void:
	var text: String = FighterView.readout_text(_dummy(_zzzz()))
	assert_string_contains(text, "Combo 4")
	assert_string_contains(text, "KD ")
	assert_string_contains(text, "HP ")


func test_arrows_hit_the_dummy_from_range_with_hitstun_and_pushback() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var dummy: SimFighter = world.fighters[1]
	dummy.x += 4000  # 5 m away: out of kick range, inside arrow range
	dummy.home_x = dummy.x
	var start_x: int = dummy.x
	var x1: MoveData = world.characters[0].moveset.moves[4]
	var previous: int = 0
	var hit_tick: int = -1
	for tick: int in 40:
		var held: int = InputFrame.X if tick == 0 else 0
		world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		for event: SimEvent in world.events:
			if event.type == &"hit" and hit_tick < 0:
				hit_tick = tick
				assert_eq(dummy.hitstun, x1.hitstun_ticks, "hitstun from the move")
				assert_eq(dummy.kd, x1.kd, "KD from the move")
				assert_eq(dummy.combo, 1)
				assert_eq(dummy.last_damage, world.characters[0].attack * x1.damage_percent / 100)
	assert_gt(hit_tick, x1.projectiles[0].spawn_tick + 1, "the arrow needs time to fly 5 m")
	assert_eq(dummy.x, start_x + x1.pushback, "pushed along the arrow's flight")


func test_negative_kd_recovery_is_refused() -> void:
	var dummy: CharacterData = (load(SimSetup.DUMMY) as CharacterData).duplicate() as CharacterData
	dummy.kd_recovery_per_tick = -1
	assert_string_contains("; ".join(dummy.validate()), "kd_recovery_per_tick must be >= 0")
	dummy.kd_recovery_per_tick = 0
	assert_eq(dummy.validate(), [] as Array[String], "0 disables recovery")


func test_last_hitstun_tick_blocks_walking_too() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.hitstun = 1
	var x: int = ranger.x
	world.step([InputFrame.from_held(0, 0, InputFrame.RIGHT)] as Array[InputFrame])
	assert_eq(ranger.x, x, "no walking on the last hitstun tick")
	assert_eq(ranger.hitstun, 0)
	world.step([InputFrame.from_held(0, InputFrame.RIGHT, InputFrame.RIGHT)] as Array[InputFrame])
	assert_gt(ranger.x, x, "free on the next tick")


func test_trading_kicks_both_land_in_either_fighter_order() -> void:
	for order: int in 2:
		var world: SimWorld = SimSetup.create(&"training", 1)
		var a: SimFighter = world.fighters[0]
		var b: SimFighter = world.fighters[1]
		# Make the dummy a second ranger facing the first one, both mid-z1 on its active tick.
		b.character = a.character
		for f: SimFighter in [a, b]:
			f.move = 0
			f.move_tick = world.characters[0].moveset.moves[0].startup
		if order == 1:
			world.fighters.reverse()
		world.step([InputFrame.new(0)] as Array[InputFrame])
		var hits: int = 0
		for event: SimEvent in world.events:
			if event.type == &"hit":
				hits += 1
		assert_eq(hits, 2, "both hits land (order %d)" % order)
		assert_eq(a.combo, 1)
		assert_eq(b.combo, 1)


func test_hit_on_the_last_blocked_tick_continues_the_combo() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	ranger.move = 0
	ranger.move_tick = world.characters[0].moveset.moves[0].startup  # z1 active now
	dummy.hitstun = 1
	dummy.combo = 1
	world.step([InputFrame.new(0)] as Array[InputFrame])
	assert_eq(dummy.combo, 2, "no free tick between the hits")
	assert_eq(dummy.hitstun, world.characters[0].moveset.moves[0].hitstun_ticks, "new hitstun at full length")
