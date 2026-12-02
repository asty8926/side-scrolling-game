extends GutTest
## The Phoru King's boss kit (docs/systems/02-kd-knockdown.md, 09-dungeons.md):
## Super Armor attacks, a mid-range jump smash, a charge at range, a low-HP
## shockwave, and a Stoic Threshold break-out.


func _arena(king_x: int) -> Array:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var king: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_KING, king_x)
	return [world, king]


func _move_id(world: SimWorld, f: SimFighter) -> StringName:
	var move: MoveData = SimCombat.current_move(world, f)
	return move.id if move != null else &""


func _idle(world: SimWorld, ticks: int, events: Array[StringName] = []) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			events.append(event.type)


func _jab(world: SimWorld) -> MoveData:
	return world.characters[0].moveset.moves[0]


func test_the_king_data_is_valid_and_its_attacks_have_super_armor() -> void:
	var king: CharacterData = load(SimSetup.PHORU_KING) as CharacterData
	assert_eq(king.validate(), [] as Array[String])
	for id: StringName in [&"phoru_king_slam", &"phoru_king_charge", &"phoru_king_roar", &"phoru_king_jump", &"phoru_king_jump_land", &"phoru_king_shockwave"]:
		assert_true(king.moveset.moves[king.moveset.index_of(id)].super_armor, id)
	assert_eq(king.stoic_hits, 12)
	assert_eq(king.ai_mid_move, &"phoru_king_jump")
	assert_eq(king.ai_enrage_move, &"phoru_king_shockwave")
	assert_eq(king.ai_enrage_hp_pct, 50)


func test_close_up_the_king_slams_and_from_afar_it_charges() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	ranger.x = king.x - 1000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_slam", "in reach: the slam")
	setup = _arena(0)
	world = setup[0]
	king = setup[1]
	world.fighters[0].x = king.x - 6000
	var start_x: int = king.x
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_charge", "out of reach: the charge")
	_idle(world, 58)
	assert_lt(king.x, start_x - 3000, "it rushes forward")


func test_super_armor_takes_damage_but_does_not_flinch() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	world.fighters[0].x = king.x - 1000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_slam")
	var tick_before: int = king.move_tick
	var hp: int = king.hp
	var x: int = king.x
	SimCombat._take_hit(world, SimFighter.RIGHT, king, _jab(world), 500)
	assert_eq(king.hp, hp - 500, "damage lands")
	assert_eq(_move_id(world, king), &"phoru_king_slam", "the slam goes on")
	assert_eq(king.move_tick, tick_before)
	assert_eq(king.hitstun, 0)
	assert_eq(king.kd, 0)
	assert_eq(king.x, x, "no pushback")
	assert_eq(king.combo, 0, "armored hits are not a combo")
	SimCombat._take_hit(world, SimFighter.RIGHT, king, _jab(world), 500)
	assert_eq(king.combo, 0)


func test_super_armor_is_not_carried_by_a_dash_kick() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	ranger.x = king.x - 1000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_slam")
	var moves: MoveSet = world.characters[0].moveset
	ranger.move = moves.index_of(&"ranger_dash_z")
	ranger.move_tick = 8
	ranger.hit_keys.append(king.id)
	var x: int = king.x
	SimCombat._carry(world, ranger, 300)
	assert_eq(king.x, x, "armored: not dragged along")


func test_rail_stinger_pushes_the_king_through_super_armor() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	world.fighters[0].x = king.x - 1000
	_idle(world, 2)
	var moves: MoveSet = world.characters[0].moveset
	var rail: MoveData = moves.moves[moves.index_of(&"ranger_rail_stinger")]
	assert_true(rail.pushes_super_armor, "[doc] ElWiki")
	var x: int = king.x
	SimCombat._take_hit(world, SimFighter.RIGHT, king, rail, 500)
	assert_eq(_move_id(world, king), &"phoru_king_slam", "the slam still goes on")
	assert_eq(king.hitstun, 0)
	assert_eq(king.x, x + rail.pushback, "pushed back anyway")


func test_out_of_its_attacks_the_king_flinches() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	SimCombat._take_hit(world, SimFighter.RIGHT, king, _jab(world), 100)
	assert_gt(king.hitstun, 0)


func test_the_stoic_threshold_breaks_out_and_knocks_the_player_down() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	ranger.x = king.x - 1000
	var data: CharacterData = world.characters[king.character]
	for i: int in data.stoic_hits - 1:
		SimCombat._take_hit(world, SimFighter.RIGHT, king, _jab(world), 10)
	assert_eq(king.combo, data.stoic_hits - 1)
	assert_gt(king.hitstun, 0, "still flinching one hit short")
	SimCombat._take_hit(world, SimFighter.RIGHT, king, _jab(world), 10)
	assert_eq(_move_id(world, king), &"phoru_king_roar", "the threshold hit starts the roar")
	assert_eq(king.hitstun, 0)
	assert_eq(king.combo, 0, "the count starts over")
	var events: Array[StringName] = []
	for event: SimEvent in world.events:
		events.append(event.type)
	assert_true(events.has(&"stoic"))
	var knocked: bool = false
	for _i: int in 20:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			knocked = knocked or (event.type == &"knockdown" and event.actor == ranger.id)
	assert_true(knocked or ranger.is_down(), "the roar knocks the player down")


func test_at_mid_range_the_king_jump_smashes_and_lands_a_hit() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	world.fighters[0].x = king.x - 3000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_jump", "mid range: the jump")
	assert_false(king.is_grounded(), "start_vy leaves the ground")
	for _i: int in 40:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		if _move_id(world, king) == &"phoru_king_jump_land":
			break
	assert_eq(_move_id(world, king), &"phoru_king_jump_land", "landing starts the smash")
	assert_true(king.is_grounded())


func test_the_jump_smash_hits_at_the_far_edge_of_mid_range() -> void:
	# The jump travels 2790 sub (start_vx 90, 31 air ticks) and the landing
	# box reaches 1200 sub past that, plus the player's 300-sub hurtbox half
	# width, about 4290. Mid range is 4200 so the far edge still connects.
	# Place the fight on the open floor past the right-hand platform (ends at
	# 8500) so the jump does not land a tier early.
	var setup: Array = _arena(11500)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	var start_hp: int = ranger.hp
	ranger.x = king.x - world.characters[king.character].ai_mid_range
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_jump", "the far edge is still mid range")
	var hit: bool = false
	for _i: int in 60:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			hit = hit or (event.type == &"hit" and event.move_id == &"phoru_king_jump_land")
		if hit:
			break
	assert_true(hit, "the landing smash reaches the far edge of mid range")
	assert_lt(ranger.hp, start_hp)


func test_the_jump_smash_hits_at_the_near_edge_of_mid_range() -> void:
	# A fixed start_vx 90 would land about 2790 sub ahead and overshoot a
	# target just outside slam range (1501). The jump aims its landing smash
	# at the player, so the near edge still connects. Same open floor as the
	# far-edge test.
	var setup: Array = _arena(11500)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	var start_hp: int = ranger.hp
	assert_eq(world.movement.air_ticks_to_land(280), 31)
	ranger.x = king.x - (world.characters[king.character].ai_attack_range + 1)
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_jump", "just outside slam range is mid range")
	var hit: bool = false
	for _i: int in 60:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			hit = hit or (event.type == &"hit" and event.move_id == &"phoru_king_jump_land")
		if hit:
			break
	assert_true(hit, "the aimed landing smash reaches the near edge of mid range")
	assert_lt(ranger.hp, start_hp)


func test_a_jump_in_gets_the_jump_smash() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	ranger.x = king.x - 800
	ranger.ground = SimFighter.IN_AIR
	ranger.y = ranger.y + 800
	ranger.vy = 0
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_jump", "anti-air: the jump smash")


func test_at_half_hp_the_king_uses_the_shockwave() -> void:
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	king.hp = king.hp / 2
	world.fighters[0].x = king.x - 1000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_shockwave", "phase 2 close: the shockwave")
	# Still jumps at a jump-in, even in phase 2.
	setup = _arena(0)
	world = setup[0]
	king = setup[1]
	king.hp = king.hp / 2
	var ranger: SimFighter = world.fighters[0]
	ranger.x = king.x - 800
	ranger.ground = SimFighter.IN_AIR
	ranger.y = ranger.y + 800
	ranger.vy = 0
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_jump", "phase 2 still anti-airs")


func test_the_shockwave_reaches_a_far_target_after_it_travels() -> void:
	# Eight 500-sub slices cover 4000 sub over the 16 active ticks. A target
	# 3900 sub away is only in the last slice (ticks 38-39) and must not be
	# hit when the wave starts (ticks 24-25).
	var setup: Array = _arena(11500)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	var ranger: SimFighter = world.fighters[0]
	king.hp = king.hp / 2
	ranger.x = king.x - 3900
	var start_hp: int = ranger.hp
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_shockwave")
	var early: bool = false
	var hit_tick: int = -1
	for _i: int in 80:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			if event.type == &"hit" and event.move_id == &"phoru_king_shockwave":
				if hit_tick < 0:
					hit_tick = king.move_tick
				if hit_tick <= 31:
					early = true
		if hit_tick >= 0 and _move_id(world, king) != &"phoru_king_shockwave":
			break
	assert_false(early, "a far target is not hit when the wave starts")
	assert_gte(hit_tick, 36, "the last slices reach the far target")
	assert_lt(ranger.hp, start_hp)


func test_far_move_and_stoic_settings_are_validated() -> void:
	var king: CharacterData = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_far_move = &"phoru_king_slam"
	assert_false(king.validate().is_empty(), "same button as the attack move")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	var moves: MoveSet = king.moveset.duplicate() as MoveSet
	var twin: MoveData = moves.moves[moves.index_of(king.ai_far_move)].duplicate() as MoveData
	twin.id = &"phoru_king_twin"
	var list: Array[MoveData] = moves.moves.duplicate()
	list.insert(0, twin)
	moves.moves = list
	king.moveset = moves
	assert_false(king.validate().is_empty(), "another NEUTRAL move on the far move's button")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_far_range = king.ai_attack_range
	assert_false(king.validate().is_empty(), "far range inside the attack range")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.stoic_move = &"nope"
	assert_false(king.validate().is_empty(), "missing stoic move")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_mid_range = king.ai_attack_range
	assert_false(king.validate().is_empty(), "mid range inside the attack range")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_enrage_hp_pct = 0
	assert_false(king.validate().is_empty(), "enrage move with no HP percent")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_enrage_hp_pct = 101
	assert_false(king.validate().is_empty(), "enrage percent above 100")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_enrage_move = &"phoru_king_slam"
	assert_false(king.validate().is_empty(), "enrage move is also the slam")
	king = (load(SimSetup.PHORU_KING) as CharacterData).duplicate() as CharacterData
	king.ai_enrage_range = 0
	assert_false(king.validate().is_empty(), "enrage move with no reach")


func test_a_boss_fight_is_deterministic() -> void:
	var a: Array = _arena(0)
	var b: Array = _arena(0)
	var wa: SimWorld = a[0]
	var wb: SimWorld = b[0]
	wa.fighters[0].x = -3000
	wb.fighters[0].x = -3000
	var previous: int = 0
	for i: int in 600:
		var now: int = InputFrame.Z if i % 4 == 0 else (InputFrame.RIGHT if i % 9 < 3 else 0)
		wa.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		wb.step([InputFrame.from_held(0, previous, now)] as Array[InputFrame])
		previous = now
		if wa.state_hash() != wb.state_hash():
			fail_test("diverged at tick %d" % i)
			return
	pass_test("600 ticks in lockstep")


func test_enrage_uses_its_own_reach_not_the_charge_range() -> void:
	# The shockwave travels 4000 sub. At 6000 the old enrage guard still
	# picked it because the charge range is 9000; the King should charge
	# instead, and only shockwave inside 4000.
	var setup: Array = _arena(0)
	var world: SimWorld = setup[0]
	var king: SimFighter = setup[1]
	king.hp = king.hp / 2
	world.fighters[0].x = king.x - 6000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_charge", "phase 2 past the wave: close in with the charge")
	setup = _arena(0)
	world = setup[0]
	king = setup[1]
	king.hp = king.hp / 2
	world.fighters[0].x = king.x - 3000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"phoru_king_shockwave", "phase 2 inside the wave's reach")
	setup = _arena(0)
	world = setup[0]
	king = setup[1]
	king.hp = king.hp / 2
	world.fighters[0].x = king.x - 10000
	_idle(world, 2)
	assert_eq(_move_id(world, king), &"", "phase 2 past the charge: walk, no shockwave")
