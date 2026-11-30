extends GutTest
## M1 step 5: player HP, hurt, death and respawn; the MP meter fills by
## landing hits, taking hits and standing still (no skills spend it yet).

var _previous: int = 0


func before_each() -> void:
	_previous = 0


func _step(world: SimWorld, held: int = 0, ticks: int = 1) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
		_previous = held


func _mp(f: SimFighter) -> int:
	return f.mp_points()


func test_rena_has_300_mp_and_starts_empty() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var data: CharacterData = world.characters[0]
	assert_eq(data.max_mp, 300)
	assert_eq(world.fighters[0].mp, 0)


func test_a_landed_kick_gives_mp_and_the_dummy_has_none() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	world.fighters[1].x = ranger.x + 700
	_step(world, InputFrame.Z)
	var hit: bool = false
	for _i: int in 12:
		_step(world, 0)
		for event: SimEvent in world.events:
			hit = hit or event.type == &"hit"
		if hit:
			break
	assert_true(hit)
	assert_eq(_mp(ranger), world.characters[0].mp_on_hit, "5 MP per landed hit (plus regen steps)")
	assert_eq(world.fighters[1].mp, 0, "no MP for the dummy")


func test_an_arrow_hit_gives_mp_too() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var hit: bool = false
	_step(world, InputFrame.X)
	for _i: int in 40:
		_step(world, 0)
		for event: SimEvent in world.events:
			hit = hit or event.type == &"hit"
		if hit:
			break
	assert_true(hit, "the arrow reaches the dummy")
	assert_gte(_mp(ranger), world.characters[0].mp_on_hit)


func test_taking_a_scratch_hurts_flinches_and_gives_mp() -> void:
	var world: SimWorld = SimSetup.create(&"arena", 1)
	var ranger: SimFighter = world.fighters[0]
	var phoru: SimFighter = world.fighters[2]
	var data: CharacterData = world.characters[0]
	var hp: int = ranger.hp
	for _i: int in 400:
		_step(world, 0)
		var got_hit: bool = false
		for event: SimEvent in world.events:
			got_hit = got_hit or (event.type == &"hit" and event.actor == phoru.id)
		if got_hit:
			break
	assert_eq(ranger.hp, hp - world.characters[phoru.character].attack)
	assert_true(ranger.is_incapacitated(), "hurt reaction (hitstun)")
	assert_gte(_mp(ranger), data.mp_when_hit, "MP for being hit")


func test_mp_regenerates_slowly_and_faster_when_standing_still() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	var data: CharacterData = world.characters[0]
	_step(world, InputFrame.RIGHT, 120)
	assert_eq(_mp(ranger), 2 * data.mp_regen, "walking: 1 MP/s")
	_step(world, 0, 120)
	# 1 s to enter the stance (1 MP/s), then 1 s at 5 MP/s.
	assert_between(_mp(ranger), 2 * data.mp_regen + data.mp_regen + data.mp_still_regen - 1, 2 * data.mp_regen + data.mp_regen + data.mp_still_regen + 1)
	_step(world, 0, 60 * 70)
	assert_eq(_mp(ranger), data.max_mp, "capped at max MP")


func test_the_player_dies_at_zero_hp_and_respawns_at_the_spawn() -> void:
	var world: SimWorld = SimSetup.create(&"arena", 1)
	var ranger: SimFighter = world.fighters[0]
	var phoru: SimFighter = world.fighters[2]
	var data: CharacterData = world.characters[0]
	ranger.hp = 100
	var died: int = -1
	var respawned: int = -1
	var hits_while_dead: int = 0
	for _i: int in 900:
		_step(world, 0)
		for event: SimEvent in world.events:
			if event.type == &"death" and event.actor == ranger.id:
				died = world.tick
			if event.type == &"respawn" and event.actor == ranger.id:
				respawned = world.tick
			if event.type == &"hit" and event.target == ranger.id and ranger.is_dead():
				hits_while_dead += 1
		if respawned > 0:
			break
	assert_gt(died, 0, "a scratch at 100 HP knocks Rena down and she dies")
	assert_eq(respawned - died, data.respawn_ticks, "back after respawn_ticks")
	assert_eq(hits_while_dead, 0, "the Phoru does not hit a dead player")
	assert_eq(ranger.hp, data.max_hp)
	assert_almost_eq(ranger.x, ranger.home_x, world.movement.half_width, "at the spawn (body push from a Phoru standing there)")
	assert_true(ranger.is_invulnerable(), "briefly invulnerable after the respawn")
	assert_ne(phoru.hp, 0)
