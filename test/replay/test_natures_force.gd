extends ReplayTest
## Nature's Force (docs/systems/07, ElWiki): +1 NF per 3 Z/X commands landed
## (a multi-hit command counts once), max 5; a string's last command spends
## 1 NF on its first hit for a 370% explosion; each NF adds 10% to arrow MP
## gain.

const Z: int = InputFrame.Z
const X: int = InputFrame.X


func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _move(world: SimWorld, id: StringName) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(id)]


func test_the_ranger_data_matches_elwiki() -> void:
	var data: CharacterData = load(SimSetup.RANGER) as CharacterData
	assert_eq(data.nf_max, 5)
	assert_eq(data.nf_commands_per, 3)
	assert_eq(data.nf_burst_pct, 370)
	assert_eq(data.nf_mp_gain_pct, 10)
	var moves: MoveSet = data.moveset
	for id: StringName in [&"ranger_z4", &"ranger_x4", &"ranger_z_up", &"ranger_dash_zz", &"ranger_dash_air_x3"]:
		var move: MoveData = moves.moves[moves.index_of(id)]
		assert_true(move.nf_finisher, "%s ends a string" % id)
		assert_eq(move.start, MoveData.Start.CHAIN_ONLY, "never a one-command combo")
	assert_false(moves.moves[moves.index_of(&"ranger_z1")].nf_finisher)


func test_three_commands_give_one_nf_and_a_multi_hit_command_counts_once() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var z1: MoveData = _move(world, &"ranger_z1")
	assert_eq(SimCombat._nature_force(world, ranger, dummy, z1, 10), 0)
	assert_eq(SimCombat._nature_force(world, ranger, dummy, z1, 10), 0, "same command again")
	assert_eq(ranger.nf_commands, 1, "a second hit of one command does not count")
	SimCombat._nature_force(world, ranger, dummy, z1, 20)
	SimCombat._nature_force(world, ranger, dummy, z1, 30)
	assert_eq(ranger.nf, 1)
	assert_eq(ranger.nf_commands, 0)


func test_nf_caps_at_five() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var z1: MoveData = _move(world, &"ranger_z1")
	for i: int in 30:
		SimCombat._nature_force(world, ranger, world.fighters[1], z1, i)
	assert_eq(ranger.nf, 5)


func test_skills_and_monsters_do_not_build_nf() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	for i: int in 6:
		SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_rail_stinger"), i)
	assert_eq(ranger.nf_commands, 0, "skills are not commands")
	for i: int in 6:
		SimCombat._nature_force(world, dummy, ranger, _move(world, &"ranger_z1"), i)
	assert_eq(dummy.nf, 0, "no NF without nf_max")


func test_a_finisher_spends_one_nf_for_an_explosion() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.nf = 2
	var bonus: int = SimCombat._nature_force(world, ranger, world.fighters[1], _move(world, &"ranger_z4"), 50)
	assert_eq(bonus, world.characters[0].attack * 370 / 100)
	assert_eq(ranger.nf, 1)
	var bursts: int = 0
	for event: SimEvent in world.events:
		bursts += 1 if event.type == &"nf_burst" else 0
	assert_eq(bursts, 1)
	assert_eq(SimCombat._nature_force(world, ranger, world.fighters[1], _move(world, &"ranger_z4"), 50), 0, "once per command")
	ranger.nf = 0
	assert_eq(SimCombat._nature_force(world, ranger, world.fighters[1], _move(world, &"ranger_x4"), 60), 0, "no NF, no explosion")


func test_zzzz_on_the_dummy_earns_and_spends_an_nf() -> void:
	var presses: Dictionary[int, int] = {}
	for tick: int in range(0, 31, 6):
		presses[tick] = Z
	var result: ReplayRunner.Result = ReplayRunner.run(tapped(&"training", 40, presses))
	assert_true(result.ok, "\n".join(result.problems))
	assert_eq(events_of(result, "nf_gain").size(), 1, "Z3 earns the first NF")
	assert_eq(events_of(result, "nf_burst").size(), 1, "Z4 spends it")
	assert_eq(result.world.fighters[0].nf, 0)


func test_each_nf_adds_ten_percent_to_arrow_mp_gain() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var x1: MoveData = _move(world, &"ranger_x1")
	ranger.mp = 0
	SimCombat._hit_mp(world, ranger.id, world.fighters[1], x1)
	var plain: int = ranger.mp
	ranger.mp = 0
	ranger.nf = 5
	SimCombat._hit_mp(world, ranger.id, world.fighters[1], x1)
	assert_eq(ranger.mp, plain * 150 / 100, "+50% at 5 NF")


func test_nf_survives_a_snapshot() -> void:
	var world: SimWorld = _world()
	world.fighters[0].nf = 3
	world.fighters[0].nf_commands = 2
	world.fighters[0].nf_last_key = 77
	var copy: SimWorld = _world()
	assert_eq(copy.restore(world.snapshot()), OK)
	assert_eq(copy.fighters[0].nf, 3)
	assert_eq(copy.fighters[0].nf_commands, 2)
	assert_eq(copy.fighters[0].nf_last_key, 77)


func test_the_hud_draws_the_orbs() -> void:
	assert_eq(TrainingHud.nf_text(2, 5), "NF  ●●○○○")
	assert_eq(TrainingHud.nf_text(0, 0), "")


func test_skills_spend_nf_by_tier_for_a_bonus_blast() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var attack: int = world.characters[0].attack
	assert_eq(_move(world, &"ranger_rail_stinger").nf_skill_cost, 1, "Tenacity (100 MP)")
	assert_eq(_move(world, &"ranger_assault_kick").nf_skill_cost, 1, "Tenacity (70 MP)")
	assert_eq(_move(world, &"ranger_perfect_storm").nf_skill_cost, 2, "Strength (200 MP)")
	assert_eq(_move(world, &"ranger_crescent_kick").nf_skill_cost, 2, "Strength: ElWiki 'Uses 2 NF on hit'")
	assert_eq(_move(world, &"ranger_crescent_kick_2").nf_skill_cost, 0, "first part only")
	ranger.nf = 3
	var bonus: int = SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_perfect_storm"), 40)
	assert_eq(bonus, attack * 370 * 12 / 10 * 2 / 100, "370% x 1.2 x 2 NF")
	assert_eq(ranger.nf, 1)
	assert_eq(SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_perfect_storm"), 40), 0, "first hit only")
	bonus = SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_crescent_kick"), 80)
	assert_eq(bonus, attack * 370 * 12 / 10 * 1 / 100, "only the NF left is used")
	assert_eq(ranger.nf, 0)
	assert_eq(SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_rail_stinger"), 120), 0, "no NF, no blast")
	assert_eq(ranger.nf_commands, 0, "skills never build NF")


func test_three_bead_awakening_skills_do_not_spend_nf() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.nf = 5
	ranger.awk_ticks = 100
	ranger.awk_stacks = 3
	assert_gt(SimCombat._nature_force(world, ranger, world.fighters[1], _move(world, &"ranger_perfect_storm"), 10), 0)
	assert_eq(ranger.nf, 5)


func test_one_command_still_counts_once_across_hit_stop() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var x3: MoveData = _move(world, &"ranger_x3")
	SimCombat._nature_force(world, ranger, dummy, x3, 100)
	assert_eq(ranger.nf_commands, 1)
	dummy.hitstop = 2
	world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
	# The second arrow's key is one tick later after the frozen tick.
	SimCombat._nature_force(world, ranger, dummy, x3, 101)
	assert_eq(ranger.nf_commands, 1, "both arrows of one X3 are one command")


func test_the_double_jump_z_shockwave_is_the_same_command() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var moves: MoveSet = world.characters[0].moveset
	for _i: int in 20:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
	ranger.move = moves.index_of(&"ranger_double_z")
	ranger.move_tick = 6
	ranger.nf_last_key = world.tick - ranger.move_tick  # the dive already counted
	SimCombat.on_land(world, ranger)
	assert_eq(SimCombat.current_move(world, ranger).id, _move(world, &"ranger_double_z").land_move)
	var before: int = ranger.nf_commands
	SimCombat._nature_force(world, ranger, world.fighters[1], SimCombat.current_move(world, ranger), world.tick - ranger.move_tick)
	assert_eq(ranger.nf_commands, before, "the landing shockwave does not count again")


func test_assault_kick_stages_are_not_commands() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	for id: StringName in [&"ranger_assault_kick_rise", &"ranger_assault_kick_wave"]:
		SimCombat._nature_force(world, ranger, world.fighters[1], _move(world, id), world.tick + ranger.nf_commands + 7)
	assert_eq(ranger.nf_commands, 0, "a skill's later stages do not build NF")


func test_nf_max_must_fit_a_snapshot() -> void:
	var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
	data.nf_max = SimFighter.MAX_NF + 1
	assert_string_contains("; ".join(data.validate()), "nf_max")


func test_a_reload_with_a_smaller_nf_max_clamps_nf() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	ranger.nf = 5
	var smaller: CharacterData = world.characters[0].duplicate() as CharacterData
	smaller.nf_max = 2
	assert_eq(world.replace_character(0, smaller), [] as Array[String])
	assert_eq(ranger.nf, 2)


func test_the_tuning_must_be_usable() -> void:
	var data: CharacterData = (load(SimSetup.RANGER) as CharacterData).duplicate() as CharacterData
	data.nf_commands_per = 0
	assert_string_contains("; ".join(data.validate()), "nf_commands_per")
	data.nf_commands_per = 3
	data.nf_burst_pct = -1
	assert_string_contains("; ".join(data.validate()), "nf_burst_pct")
	data.nf_burst_pct = 370
	data.nf_mp_gain_pct = -1
	assert_string_contains("; ".join(data.validate()), "nf_mp_gain_pct")


func test_the_burst_takes_the_down_reduction_too() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var z4: MoveData = _move(world, &"ranger_z4")
	ranger.nf = 1
	ranger.move = world.characters[0].moveset.index_of(&"ranger_z4")
	ranger.move_tick = 3
	dummy.down_state = SimFighter.DOWN_LYING
	var hit: SimCombat.PendingHit = SimCombat.PendingHit.new()
	hit.attacker = ranger
	hit.target = dummy
	hit.move = z4
	hit.dir = 1
	world.pending_hits.append(hit)
	SimCombat.apply_hits(world)
	var attack: int = world.characters[0].attack
	var whole: int = attack * z4.damage_percent / 100 + attack * 370 / 100
	var damage: int = -1
	for event: SimEvent in world.events:
		if event.type == &"hit":
			damage = event.damage
	assert_eq(ranger.nf, 0, "the burst fired")
	assert_eq(damage, whole * world.characters[dummy.character].down_damage_pct / 100)


func test_a_long_dive_still_counts_its_shockwave_once() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var moves: MoveSet = world.characters[0].moveset
	var dive: MoveData = _move(world, &"ranger_double_z")
	world.tick = 100  # keys are only kept when >= 0
	ranger.ground = SimFighter.IN_AIR
	ranger.move = moves.index_of(&"ranger_double_z")
	ranger.move_tick = dive.startup + dive.active - 1
	ranger.nf_last_key = world.tick - ranger.move_tick  # the dive's hit counted
	var history: InputHistory = InputHistory.new()
	history.push(InputFrame.from_held(0, 0, 0))
	for _i: int in 8:
		# A long fall: the clamp holds move_tick while the world tick runs.
		world.tick += 1
		ranger.move_tick += 1
		SimCombat.begin_tick(world, ranger, history)
		assert_eq(SimCombat.current_move(world, ranger).id, &"ranger_double_z", "still diving")
	assert_eq(ranger.nf_last_key, world.tick - ranger.move_tick, "the counted key follows the clamp")
	ranger.ground = SimFighter.ON_FLOOR
	SimCombat.on_land(world, ranger)
	var before: int = ranger.nf_commands
	SimCombat._nature_force(world, ranger, world.fighters[1], SimCombat.current_move(world, ranger), world.tick - ranger.move_tick)
	assert_eq(ranger.nf_commands, before, "the shockwave after a long fall does not count again")


func test_a_tornado_pulse_after_a_command_hit_does_not_spend_again() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var storm: MoveData = _move(world, &"ranger_perfect_storm")
	ranger.nf = 5
	assert_gt(SimCombat._nature_force(world, ranger, dummy, storm, 40, true), 0, "the first pulse blasts")
	assert_eq(ranger.nf, 3)
	SimCombat._nature_force(world, ranger, dummy, _move(world, &"ranger_z1"), 50)  # a Z lands meanwhile
	assert_eq(SimCombat._nature_force(world, ranger, dummy, storm, 40, false), 0, "a later pulse never spends")
	assert_eq(ranger.nf, 3)


func test_a_skill_first_hit_with_no_nf_is_still_its_first_hit() -> void:
	var world: SimWorld = _world()
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var rail: MoveData = _move(world, &"ranger_rail_stinger")
	ranger.nf = 0
	assert_eq(SimCombat._nature_force(world, ranger, dummy, rail, 60), 0)
	ranger.nf = 5  # e.g. an awakening refill before the next hit
	assert_eq(SimCombat._nature_force(world, ranger, dummy, rail, 60), 0, "the first hit already passed")
	assert_eq(ranger.nf, 5)
