extends GutTest
## M1 step 4: the first monster (Phoru, SimAI WALKER) walks up, telegraphs,
## scratches, takes hits and KD, dies, and respawns (timer or F4).

const Z: int = InputFrame.Z

var _previous: int = 0
var _seen: Array[SimEvent] = []


func before_each() -> void:
	_previous = 0
	_seen.clear()


func _arena() -> SimWorld:
	return SimSetup.create(&"arena", 1)


func _phoru(world: SimWorld) -> SimFighter:
	return world.fighters[2]


func _step(world: SimWorld, held: int = 0, ticks: int = 1) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
		_previous = held
		_seen.append_array(world.events)


func _events_of(type: StringName, actor: int = -1) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for event: SimEvent in _seen:
		if event.type == type and (actor < 0 or event.actor == actor):
			out.append(event)
	return out


## Steps until the Phoru starts its scratch (at most `limit` ticks); returns the tick.
func _until_scratch(world: SimWorld, limit: int = 400) -> int:
	var phoru: SimFighter = _phoru(world)
	for _i: int in limit:
		_step(world)
		for event: SimEvent in world.events:
			if event.type == &"move_start" and event.actor == phoru.id:
				return world.tick
	return -1


func test_phoru_data_is_valid_and_the_arena_has_one() -> void:
	var data: CharacterData = load(SimSetup.PHORU) as CharacterData
	assert_eq(data.validate(), [] as Array[String])
	var world: SimWorld = _arena()
	assert_eq(world.fighters.size(), 3, "ranger, dummy, phoru")
	assert_eq(world.characters[_phoru(world).character].id, &"phoru")
	assert_lt(_phoru(world).x, world.fighters[0].x, "on the other side from the dummy")


func test_it_walks_up_to_the_player_and_stops_in_reach() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	var data: CharacterData = world.characters[phoru.character]
	var start: int = phoru.x
	_step(world, 0, 10)
	assert_eq(phoru.x - start, 10 * data.walk_speed, "walks at its own speed toward the ranger")
	assert_eq(phoru.facing, SimFighter.RIGHT)
	var tick: int = _until_scratch(world)
	assert_gt(tick, 0, "it attacks once in reach")
	var gap: int = world.fighters[0].x - phoru.x
	assert_between(gap, data.ai_stop_range - data.walk_speed, data.ai_attack_range, "stops in reach: %d" % gap)


func test_the_scratch_is_telegraphed_then_hits_the_player() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	var ranger: SimFighter = world.fighters[0]
	_until_scratch(world)
	var move: MoveData = SimCombat.current_move(world, phoru)
	assert_eq(move.id, &"phoru_scratch")
	assert_gte(move.startup, 24, "a long, readable wind-up")
	var hp: int = ranger.hp
	_step(world, 0, move.startup - 2)
	assert_eq(ranger.hp, hp, "nothing lands during the wind-up")
	_step(world, 0, 6)
	var hits: Array[SimEvent] = _events_of(&"hit", phoru.id)
	assert_eq(hits.size(), 1, "one scratch hit")
	assert_eq(ranger.hp, hp - world.characters[phoru.character].attack, "100% of its attack")
	assert_true(ranger.is_incapacitated(), "the ranger flinches")


func test_it_waits_for_its_cooldown_between_attacks() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	var first: int = _until_scratch(world)
	var second: int = _until_scratch(world)
	assert_gte(second - first, world.characters[phoru.character].ai_cooldown_ticks)


func test_it_takes_hits_and_kd_and_never_hits_the_dummy() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	var dummy: SimFighter = world.fighters[1]
	phoru.x = dummy.x - 600
	phoru.home_x = phoru.x
	world.fighters[0].x = -9000
	_step(world, 0, 200)
	assert_eq(_events_of(&"hit").size(), 0, "the ranger is out of aggro range; the dummy is never a target")
	var moves: MoveSet = world.characters[0].moveset
	var hp: int = phoru.hp
	SimCombat._take_hit(world, 1, phoru, moves.moves[moves.index_of(&"ranger_z1")], 163)
	assert_eq(phoru.hp, hp - 163)
	assert_eq(phoru.kd, 7)
	assert_gt(phoru.hitstun, 0)


func test_it_dies_after_lying_down_then_respawns_at_home() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	var data: CharacterData = world.characters[phoru.character]
	var moves: MoveSet = world.characters[0].moveset
	world.fighters[0].x = -9000
	phoru.x = -4000
	phoru.hp = 100
	SimCombat._take_hit(world, 1, phoru, moves.moves[moves.index_of(&"ranger_z1")], 163)
	assert_eq(phoru.hp, 0)
	assert_true(phoru.is_down(), "HP 0 knocks down")
	var died: int = -1
	for _i: int in data.down_ticks + 60:
		_step(world)
		if phoru.is_dead():
			died = world.tick
			break
	assert_gt(died, 0, "dead once it has lain down")
	assert_eq(_events_of(&"death", phoru.id).size(), 1)
	assert_false(SimCombat.can_be_hit(phoru), "a dead monster cannot be hit")
	_step(world, 0, data.respawn_ticks - 1)
	assert_true(phoru.is_dead(), "still dead one tick before the timer ends")
	_step(world)
	assert_false(phoru.is_dead())
	assert_eq(_events_of(&"respawn", phoru.id).size(), 1)
	assert_eq(phoru.hp, data.max_hp)
	assert_true(phoru.is_invulnerable(), "a short invulnerability after the respawn")
	assert_almost_eq(phoru.x, phoru.home_x, data.walk_speed, "back home")


func test_the_debug_reset_revives_a_dead_monster() -> void:
	var world: SimWorld = _arena()
	var phoru: SimFighter = _phoru(world)
	phoru.hp = 0
	phoru.down_state = SimFighter.DEAD
	phoru.down_ticks = 200
	world.reset_dummies()
	assert_false(phoru.is_dead())
	assert_eq(phoru.hp, world.characters[phoru.character].max_hp)


func test_a_defeated_player_respawns_on_its_timer() -> void:
	var world: SimWorld = _arena()
	var ranger: SimFighter = world.fighters[0]
	var data: CharacterData = world.characters[ranger.character]
	assert_gt(data.respawn_ticks, 0, "the F4 reset skips players, so the ranger needs a timer")
	_phoru(world).x = ranger.x - 20000
	_phoru(world).home_x = _phoru(world).x
	ranger.hp = 100
	var moves: MoveSet = data.moveset
	SimCombat._take_hit(world, -1, ranger, moves.moves[moves.index_of(&"ranger_z1")], 163)
	assert_eq(ranger.hp, 0)
	for _i: int in data.down_ticks + 60:
		_step(world)
		if ranger.is_dead():
			break
	assert_true(ranger.is_dead(), "the ranger lies down, then is defeated")
	_step(world, 0, data.respawn_ticks)
	assert_false(ranger.is_dead(), "back after respawn_ticks")
	assert_eq(ranger.hp, data.max_hp)
	assert_eq(_events_of(&"respawn", ranger.id).size(), 1)


func test_ai_attack_move_must_not_share_its_button_with_another_neutral_move() -> void:
	var data: CharacterData = (load(SimSetup.PHORU) as CharacterData).duplicate(true) as CharacterData
	var clone: MoveData = data.moveset.moves[data.moveset.index_of(data.ai_attack_move)].duplicate() as MoveData
	clone.id = &"phoru_scratch_twin"
	data.moveset.moves.append(clone)
	var problems: Array[String] = data.validate()
	assert_true(problems.any(func(p: String) -> bool: return p.contains("shares its button")), str(problems))


func test_validate_reports_an_empty_move_slot_instead_of_crashing() -> void:
	var data: CharacterData = (load(SimSetup.PHORU) as CharacterData).duplicate(true) as CharacterData
	data.moveset.moves.append(null)
	var problems: Array[String] = data.validate()
	assert_true(problems.any(func(p: String) -> bool: return p.contains("is empty")), str(problems))


func test_the_ai_is_deterministic() -> void:
	var a: SimWorld = _arena()
	var b: SimWorld = _arena()
	for world: SimWorld in [a, b]:
		_previous = 0
		for i: int in 600:
			var held: int = Z if i % 37 == 0 else 0
			world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
			_previous = held
	assert_eq(a.snapshot(), b.snapshot())
	assert_lt(a.fighters[0].hp, a.characters[0].max_hp, "the Phoru reached and scratched the ranger")
