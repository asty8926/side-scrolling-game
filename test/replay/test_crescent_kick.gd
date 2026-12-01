extends GutTest
## Rena's fourth skill, Crescent Kick (ElWiki): three kicks, each sending a
## cutting wind crescent; 180 MP, 15 s; stronger while awakened.

const IDS: Array[StringName] = [&"ranger_crescent_kick", &"ranger_crescent_kick_2", &"ranger_crescent_kick_3"]


func _training() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _move(world: SimWorld, id: StringName) -> MoveData:
	var moves: MoveSet = world.characters[0].moveset
	return moves.moves[moves.index_of(id)]


func _cast(world: SimWorld, ticks: int, events: Array[SimEvent] = []) -> void:
	world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	var previous: int = 0
	for i: int in ticks:
		var now: int = InputFrame.SKILL_4 if i == 0 else 0
		world.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		events.append_array(world.events)


func test_the_skill_data_matches_elwiki() -> void:
	var world: SimWorld = _training()
	var first: MoveData = _move(world, IDS[0])
	assert_eq(first.button, MoveData.AttackButton.SKILL_4, "physical C")
	assert_eq(first.mp_cost, 180)
	assert_eq(first.cooldown_ticks, 900, "15 s")
	assert_eq(first.next_move, IDS[1])
	assert_eq(_move(world, IDS[1]).next_move, IDS[2])
	for i: int in 3:
		var move: MoveData = _move(world, IDS[i])
		assert_eq(move.validate(), [] as Array[String])
		assert_eq(move.damage_percent, 306 if i < 2 else 522)
		assert_eq(move.awakened_damage_percent, 413 if i < 2 else 706)
		assert_eq(move.projectiles.size(), 1)
		assert_eq(move.projectiles[0].max_hits, 4, "about 4 hits per crescent")


func test_three_crescents_fly_out_and_hit_the_dummy() -> void:
	var world: SimWorld = _training()
	var events: Array[SimEvent] = []
	_cast(world, 1, events)
	assert_eq(world.fighters[0].mp_points(), 300 - 180, "180 MP spent on the cast tick")
	_cast_more(world, 120, events)
	var shots: int = 0
	var hits: Dictionary[StringName, int] = {IDS[0]: 0, IDS[1]: 0, IDS[2]: 0}
	for event: SimEvent in events:
		if event.type == &"projectile":
			shots += 1
		if event.type == &"hit":
			if hits.has(event.move_id):
				hits[event.move_id] += 1
	assert_eq(shots, 3, "one crescent per kick")
	for id: StringName in IDS:
		var count: int = hits[id]
		assert_gt(count, 1, "%s hits more than once" % id)
		assert_lte(count, 4)
	assert_eq(world.fighters[0].skill_cooldown(SimCombat.skill_slot(_move(world, IDS[0]))) > 0, true, "on cooldown")


func test_the_final_crescent_hurts_more_while_awakened() -> void:
	var world: SimWorld = _training()
	var ranger: SimFighter = world.fighters[0]
	var third: MoveData = _move(world, IDS[2])
	var base: int = SimCombat.hit_damage(world, ranger.character, world.fighters[1], third)
	assert_eq(SimCombat._awakened_damage(world, ranger, base, third), base)
	ranger.awk_ticks = 60
	ranger.awk_stacks = 1
	assert_eq(SimCombat._awakened_damage(world, ranger, base, third), base * 706 / 522 * 120 / 100)


func test_the_hud_lists_the_fourth_skill() -> void:
	var world: SimWorld = _training()
	var skills: Array[MoveData] = TrainingHud.skills_of(world, world.fighters[0])
	assert_eq(TrainingHud.skill_text(skills[3], world.fighters[0]), "[C]  Crescent Kick  180 MP")


func test_the_view_draws_crescents_not_tornadoes() -> void:
	var world: SimWorld = _training()
	_cast(world, 12)
	assert_eq(world.projectiles.size(), 1)
	assert_eq(ProjectileView.style_of(world, world.projectiles[0]), &"crescent")


func _cast_more(world: SimWorld, ticks: int, events: Array[SimEvent]) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		events.append_array(world.events)


func test_the_crescent_is_an_open_arc_facing_forward() -> void:
	for dir: int in [1, -1]:
		var arc: ArrayMesh = ProjectileView.crescent_mesh(1.0, 1.0, dir)
		var vertices: PackedVector3Array = arc.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top: float = -INF
		var bottom: float = INF
		for v: Vector3 in vertices:
			assert_true(v.x * float(dir) >= -0.0001, "nothing behind the kick: the ring is open")
			top = maxf(top, v.y)
			bottom = minf(bottom, v.y)
		assert_almost_eq(top, 1.0, 0.0001)
		assert_almost_eq(bottom, -1.0, 0.0001)
