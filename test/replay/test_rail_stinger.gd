extends GutTest
## Rena's first skill: Rail Stinger on A (skill 1). ElWiki: 100 MP, 7 s
## cooldown, PvE 2305%, pushes the target, 5 MP back per hit [doc].

const A: int = InputFrame.SKILL_1

var _previous: int = 0
var _events: Array[SimEvent] = []


func before_each() -> void:
	_previous = 0
	_events.clear()


func _step(world: SimWorld, held: int = 0, ticks: int = 1) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
		_previous = held
		_events.append_array(world.events)


func _count(type: StringName) -> int:
	var n: int = 0
	for event: SimEvent in _events:
		if event.type == type:
			n += 1
	return n


func _world_with_mp(mp: int) -> SimWorld:
	var world: SimWorld = SimSetup.create(&"training", 1)
	world.fighters[0].mp = mp * SimFighter.MP_UNIT
	return world


func _rail(world: SimWorld) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(&"ranger_rail_stinger")]


func test_rail_stinger_data_matches_elwiki() -> void:
	var world: SimWorld = _world_with_mp(0)
	var rail: MoveData = _rail(world)
	assert_eq(rail.start, MoveData.Start.SKILL)
	assert_eq(rail.button, MoveData.AttackButton.SKILL_1)
	assert_eq(rail.mp_cost, 100)
	assert_eq(rail.cooldown_ticks, 7 * 60)
	assert_eq(rail.damage_percent, 2305)
	assert_eq(rail.validate(), [] as Array[String])


func test_without_enough_mp_the_skill_is_denied_and_nothing_starts() -> void:
	var world: SimWorld = _world_with_mp(99)
	_step(world, A)
	_step(world, 0, 10)
	assert_eq(_count(&"skill_denied"), 1, "reported once, not on every buffered tick")
	assert_eq(world.fighters[0].move, SimFighter.NO_MOVE)
	assert_eq(world.fighters[0].skill_cd_1, 0, "no cooldown for a denied skill")


func test_the_skill_spends_mp_fires_and_hits_hard() -> void:
	var world: SimWorld = _world_with_mp(150)
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var hp: int = dummy.hp
	_step(world, A)
	assert_eq(_count(&"skill"), 1)
	assert_eq(SimCombat.current_move(world, ranger).id, &"ranger_rail_stinger")
	assert_eq(ranger.mp_points(), 50, "100 MP spent")
	assert_eq(ranger.skill_cd_1, 420)
	var x: int = dummy.x
	_step(world, 0, 40)
	assert_eq(hp - dummy.hp, 2305 * world.characters[0].attack / 100, "2305% of attack")
	assert_gt(dummy.x - x, 600, "pushes the target")
	assert_gte(ranger.mp_points(), 55, "5 MP back for the hit")


func test_the_cooldown_blocks_a_second_cast_until_it_ends() -> void:
	var world: SimWorld = _world_with_mp(300)
	_step(world, A)
	_step(world, 0, 60)
	_step(world, A)
	assert_eq(_count(&"skill"), 1)
	assert_eq(_count(&"skill_denied"), 1, "still cooling down")
	_step(world, 0, 420)
	_step(world, A)
	assert_eq(_count(&"skill"), 2, "ready again after 7 s")


func test_a_skill_cancels_a_kick_once_it_is_out() -> void:
	var world: SimWorld = _world_with_mp(150)
	_step(world, InputFrame.Z)
	_step(world, 0, 6)
	_step(world, A)
	_step(world, 0, 2)  # the press waits out the Z1 hit-stop in the buffer
	var started: PackedStringArray = PackedStringArray()
	for event: SimEvent in _events:
		if event.type == &"move_start":
			started.append(String(event.move_id))
	assert_eq(started, PackedStringArray(["ranger_z1", "ranger_rail_stinger"]))


func test_it_also_works_in_the_air() -> void:
	var world: SimWorld = _world_with_mp(150)
	_step(world, InputFrame.UP)
	_step(world, 0, 5)
	_step(world, A)
	assert_eq(_count(&"skill"), 1)
	assert_false(world.fighters[0].is_grounded())


func test_cancelling_a_passing_slash_turns_the_skill_toward_the_target() -> void:
	var world: SimWorld = _world_with_mp(150)
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	var moves: MoveSet = world.characters[0].moveset
	var slash: int = moves.index_of(&"ranger_dash_zx")
	assert_true(moves.moves[slash].turn_at_end, "the passing slash turns at its end")
	ranger.move = slash
	ranger.move_tick = moves.moves[slash].startup + moves.moves[slash].active
	ranger.x = dummy.x + 900
	ranger.facing = SimFighter.RIGHT
	ranger.hit_keys.append(dummy.id)
	_step(world, A)
	assert_eq(_count(&"skill"), 1)
	assert_eq(ranger.facing, SimFighter.LEFT, "faces the dummy it passed")


func test_the_skill_slot_shows_the_bound_key() -> void:
	var world: SimWorld = _world_with_mp(0)
	assert_eq(TrainingHud.skill_key(_rail(world)), KeyLabel.for_action(&"skill_1"))
	assert_string_starts_with(TrainingHud.skill_text(_rail(world), world.fighters[0]), "[%s]" % KeyLabel.for_action(&"skill_1"))


func _hits_on(world: SimWorld, id: int, move_id: StringName) -> int:
	var n: int = 0
	for event: SimEvent in _events:
		if event.type == &"hit" and event.target == id and event.move_id == move_id:
			n += 1
	return n


func test_the_arrow_pierces_one_enemy_and_stops_on_the_second() -> void:
	var world: SimWorld = _world_with_mp(200)
	var first: SimFighter = world.fighters[1]
	var second: SimFighter = SimSetup.add_dummy_at(world, first.x + 1500)
	var third: SimFighter = SimSetup.add_dummy_at(world, first.x + 3000)
	_step(world, A)
	_step(world, 0, 40)
	assert_eq(_rail(world).projectiles[0].pierce, 1, "[doc] ElWiki: pierces 1 enemy")
	assert_eq(_hits_on(world, first.id, &"ranger_rail_stinger"), 1, "the first enemy is hit once")
	assert_eq(_hits_on(world, second.id, &"ranger_rail_stinger"), 1, "it flies on and hits the second")
	assert_eq(_hits_on(world, third.id, &"ranger_rail_stinger"), 0, "then it is spent")
	assert_true(world.projectiles.is_empty())


func test_two_enemies_in_one_sweep_are_both_hit() -> void:
	# Both boxes end at the arrow's start: inside its first sweep (which
	# reaches back half the arrow's width), outside the second. The lower id
	# is hit first; the other must take the pierce in the same sweep.
	var world: SimWorld = _world_with_mp(200)
	var first: SimFighter = world.fighters[1]
	var second: SimFighter = SimSetup.add_dummy_at(world, first.x)
	_step(world, A)
	for _i: int in 30:
		if not world.projectiles.is_empty():
			break
		_step(world)
	assert_false(world.projectiles.is_empty(), "Rail Stinger fires within 30 ticks")
	if world.projectiles.is_empty():
		return
	var arrow: SimProjectile = world.projectiles[0]
	var shot_x: int = arrow.x
	for f: SimFighter in [first, second] as Array[SimFighter]:
		var hurt: HurtboxData = world.characters[f.character].hurtbox
		f.x = shot_x - arrow.dir * (hurt.width / 2) - hurt.offset_x * f.facing
	world.events.clear()
	for _i: int in 2:
		SimCombat.step_projectiles(world)  # sweeps only, no separation in between
	var hit: Array[int] = []
	for event: SimEvent in world.events:
		if event.type == &"hit":
			hit.append(event.target)
	assert_eq(hit, [first.id, second.id] as Array[int])
	assert_true(world.projectiles.is_empty(), "pierce 1: spent after two")


func test_a_plain_arrow_still_stops_on_the_first_enemy() -> void:
	var world: SimWorld = _world_with_mp(0)
	var first: SimFighter = world.fighters[1]
	var second: SimFighter = SimSetup.add_dummy_at(world, first.x + 1500)
	_step(world, InputFrame.X)
	_step(world, 0, 40)
	assert_gte(_hits_on(world, first.id, &"ranger_x1"), 1)
	assert_eq(_hits_on(world, second.id, &"ranger_x1"), 0)


func test_pierce_is_refused_on_a_multi_hit_projectile() -> void:
	var shot: ProjectileData = ProjectileData.new()
	shot.max_hits = 3
	shot.rehit_ticks = 10
	shot.pierce = 1
	assert_string_contains("; ".join(shot.validate(0, 0)), "pierce")


func test_a_piercing_arrow_survives_a_snapshot() -> void:
	var world: SimWorld = _world_with_mp(200)
	var first: SimFighter = world.fighters[1]
	SimSetup.add_dummy_at(world, first.x + 1500)
	_step(world, A)
	for _i: int in 60:
		if not world.projectiles.is_empty() and world.projectiles[0].hits == 1:
			break
		_step(world)
	assert_eq(world.projectiles.size(), 1, "snapshot mid-pierce: the arrow hit once and flies on")
	var copy: SimWorld = SimSetup.create(&"training", 1)
	SimSetup.add_dummy_at(copy, copy.fighters[1].x + 1500)
	assert_eq(copy.restore(world.snapshot()), OK)
	assert_eq(copy.projectiles[0].hits, 1, "hits restored")
	assert_eq(copy.projectiles[0].last_hit, first.id, "last_hit restored")
	for _i: int in 30:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		copy.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
	assert_eq(copy.state_hash(), world.state_hash())


## Same inputs from two fresh worlds: the pierce hits land as expected and both
## runs end on the same state hash (replay determinism).
class PierceRun:
	var hits: Array[int] = []
	var hash: String = ""


func _pierce_run() -> PierceRun:
	var run: PierceRun = PierceRun.new()
	var world: SimWorld = _world_with_mp(200)
	var first: SimFighter = world.fighters[1]
	SimSetup.add_dummy_at(world, first.x + 1500)
	SimSetup.add_dummy_at(world, first.x + 3000)
	var previous: int = 0
	for i: int in 60:
		var held: int = A if i == 0 else 0
		world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		for event: SimEvent in world.events:
			if event.type == &"hit" and event.move_id == &"ranger_rail_stinger":
				run.hits.append(event.target)
	run.hash = world.state_hash()
	return run


func test_a_piercing_shot_replays_identically_from_a_fresh_start() -> void:
	var run_a: PierceRun = _pierce_run()
	var run_b: PierceRun = _pierce_run()
	assert_eq(run_a.hits, [2, 3] as Array[int], "the first dummy, then the one behind it; the third is spared")
	assert_eq(run_b.hits, run_a.hits)
	assert_eq(run_b.hash, run_a.hash)
