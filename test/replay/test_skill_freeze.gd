extends GutTest
## Special Active blackout (docs/systems/05-game-feel.md): a per-skill world
## freeze, the caster stays invulnerable and keeps playing the move, and a
## well-timed cast dodges an incoming hit.

const A: int = InputFrame.SKILL_1
const S: int = InputFrame.SKILL_2


func after_each() -> void:
	Input.action_release(&"skill_1")
	Input.action_release(&"skill_2")
	Input.action_release(&"awaken")


func _step(world: SimWorld, held: int = 0, previous: int = 0) -> void:
	world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])


func _move_id(world: SimWorld, f: SimFighter) -> StringName:
	var move: MoveData = SimCombat.current_move(world, f)
	return move.id if move != null else &""


func _world_with_phoru(mp: int = 200) -> Array:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = mp * SimFighter.MP_UNIT
	var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, ranger.x + 700)
	return [world, ranger, phoru]


func test_special_actives_have_per_skill_freeze_and_assault_kick_still_freezes() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var moves: MoveSet = world.characters[0].moveset
	assert_eq(moves.moves[moves.index_of(&"ranger_rail_stinger")].skill_freeze_ticks, 18)
	assert_eq(moves.moves[moves.index_of(&"ranger_assault_kick")].skill_freeze_ticks, 16, "70 MP Tenacity still freezes")
	assert_eq(moves.moves[moves.index_of(&"ranger_crescent_kick")].skill_freeze_ticks, 20)
	assert_eq(moves.moves[moves.index_of(&"ranger_perfect_storm")].skill_freeze_ticks, 24)
	assert_eq(moves.moves[moves.index_of(&"ranger_assault_kick_rise")].skill_freeze_ticks, 0, "follow-ups do not start a new freeze")
	assert_eq(world.characters[0].validate().size(), 0)


func test_a_cast_freezes_regular_monsters_not_the_caster_and_grants_invuln() -> void:
	var setup: Array = _world_with_phoru()
	var world: SimWorld = setup[0]
	var ranger: SimFighter = setup[1]
	var phoru: SimFighter = setup[2]
	_step(world, A)
	assert_eq(_move_id(world, ranger), &"ranger_rail_stinger")
	assert_eq(ranger.hitstop, 0, "the caster is not frozen")
	assert_true(SimCombat.is_skill_blackout_caster(world, ranger), "the caster is invulnerable")
	assert_eq(phoru.hitstop, 18, "the Phoru is frozen for the skill's ticks")
	var move_tick: int = ranger.move_tick
	_step(world, 0, A)
	assert_eq(_move_id(world, ranger), &"ranger_rail_stinger")
	assert_gt(ranger.move_tick, move_tick, "the caster keeps playing during the freeze")
	assert_gt(phoru.hitstop, 0)


func test_a_seventy_mp_special_active_also_freezes() -> void:
	var setup: Array = _world_with_phoru()
	var world: SimWorld = setup[0]
	var phoru: SimFighter = setup[2]
	_step(world, S)
	var ranger: SimFighter = setup[1]
	assert_eq(_move_id(world, ranger), &"ranger_assault_kick")
	assert_eq(phoru.hitstop, 16)


func test_a_stoic_boss_is_not_frozen() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	world.fighters[0].mp = 200 * SimFighter.MP_UNIT
	var king: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_KING, world.fighters[0].x + 4000)
	_step(world, A)
	assert_eq(king.hitstop, 0, "bosses have been immune to blackout since 2015-04-28")
	assert_true(SimCombat.is_skill_blackout_caster(world, world.fighters[0]))


func test_the_first_hit_ends_the_freeze_early() -> void:
	var setup: Array = _world_with_phoru()
	var world: SimWorld = setup[0]
	var ranger: SimFighter = setup[1]
	var phoru: SimFighter = setup[2]
	phoru.x = ranger.x + 400  # close enough for a melee skill to connect
	_step(world, S)
	assert_eq(phoru.hitstop, 16)
	var assault: MoveData = SimCombat.current_move(world, ranger)
	var unfreeze_tick: int = -1
	var impact_hitstop: int = -1
	for _i: int in 20:
		_step(world)
		if world.skill_blackout_ticks == 0:
			unfreeze_tick = ranger.move_tick
			impact_hitstop = phoru.hitstop
			break
	assert_eq(world.skill_blackout_ticks, 0, "a landing hit clears the blackout")
	assert_eq(impact_hitstop, assault.hitstop_ticks, "the target keeps the move's own hit-stop")
	assert_between(unfreeze_tick, 1, 15, "it ended before the full freeze elapsed")
	assert_false(SimCombat.is_skill_blackout_caster(world, ranger), "blackout invuln ends with the freeze")
	assert_eq(ranger.invuln_ticks, 0, "Assault Kick has no leftover independent invuln")


func test_a_freeze_on_a_non_skill_is_rejected() -> void:
	var move: MoveData = MoveData.new()
	move.id = &"bad"
	move.start = MoveData.Start.NEUTRAL
	move.skill_freeze_ticks = 10
	assert_string_contains("; ".join(move.validate()), "skill_freeze_ticks")



func test_a_door_is_frozen() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon", 1)
	world.fighters[0].mp = 200 * SimFighter.MP_UNIT
	var door: SimFighter = null
	for fighter: SimFighter in world.fighters:
		if world.is_door(fighter):
			door = fighter
			break
	assert_not_null(door)
	_step(world, A)
	assert_eq(door.hitstop, 18, "doors count as enemies and still freeze")


func test_a_well_timed_cast_dodges_an_incoming_hit_from_the_keyboard() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"test_room"
	driver.paused = true
	add_child_autofree(driver)
	var world: SimWorld = driver.world
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 200 * SimFighter.MP_UNIT
	var start_hp: int = ranger.hp
	var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, ranger.x + 700)
	# Wait until the scratch is one tick from hitting.
	var reached: bool = false
	for _i: int in 200:
		driver.step_once()
		if _move_id(world, phoru) == &"phoru_scratch" and phoru.move_tick >= 29:
			reached = true
			break
	assert_true(reached, "the Phoru reached the last startup tick")
	var press: InputEventKey = InputEventKey.new()
	press.physical_keycode = KEY_A
	press.pressed = true
	press.echo = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	driver.step_once()
	var release: InputEventKey = InputEventKey.new()
	release.physical_keycode = KEY_A
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	Input.action_release(&"skill_1")
	assert_eq(_move_id(world, ranger), &"ranger_rail_stinger", "A starts Rail Stinger")
	assert_true(SimCombat.is_skill_blackout_caster(world, ranger))
	for _i: int in 40:
		driver.step_once()
	assert_eq(ranger.hp, start_hp, "the well-timed cast dodged the scratch")


func test_a_well_timed_awakening_dodges_an_incoming_hit_from_the_keyboard() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"test_room"
	driver.paused = true
	add_child_autofree(driver)
	var world: SimWorld = driver.world
	var ranger: SimFighter = world.fighters[0]
	ranger.awk_beads = 2
	var start_hp: int = ranger.hp
	var phoru: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU, ranger.x + 700)
	var reached: bool = false
	for _i: int in 200:
		driver.step_once()
		if _move_id(world, phoru) == &"phoru_scratch" and phoru.move_tick >= 29:
			reached = true
			break
	assert_true(reached, "the Phoru reached the last startup tick")
	# The binding is Left Ctrl (physical KEY_CTRL, location LEFT).
	var template: InputEventKey = InputMap.action_get_events(&"awaken")[0] as InputEventKey
	var press: InputEventKey = template.duplicate() as InputEventKey
	press.pressed = true
	press.echo = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	driver.step_once()
	var release: InputEventKey = template.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	Input.action_release(&"awaken")
	assert_true(ranger.is_awakened(), "Ctrl awakens")
	assert_eq(ranger.awk_stacks, 2)
	assert_eq(ranger.hitstop, world.characters[ranger.character].awk_freeze_ticks)
	assert_gt(ranger.invuln_ticks, 0)
	for _i: int in 40:
		driver.step_once()
	assert_eq(ranger.hp, start_hp, "the well-timed Awakening dodged the scratch")

func test_assault_kick_starts_its_rise_during_the_blackout() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	world.fighters[0].mp = 200 * SimFighter.MP_UNIT
	_step(world, S)
	assert_eq(world.skill_blackout_ticks, 16)
	var started_rise: bool = false
	for _i: int in 20:
		if world.skill_blackout_ticks <= 0:
			break
		_step(world)
		if _move_id(world, world.fighters[0]) == &"ranger_assault_kick_rise":
			started_rise = world.skill_blackout_ticks > 0
			break
	assert_true(started_rise, "the next part starts before the blackout ends")


func test_ordinary_hitstop_does_not_advance_an_unrelated_move() -> void:
	var setup: Array = _world_with_phoru()
	var world: SimWorld = setup[0]
	var phoru: SimFighter = setup[2]
	for _i: int in 200:
		_step(world)
		if _move_id(world, phoru) == &"phoru_scratch" and phoru.move_tick >= 10:
			break
	assert_eq(_move_id(world, phoru), &"phoru_scratch")
	var tick: int = phoru.move_tick
	var x: int = phoru.x
	world.fighters[0].hitstop = 3
	assert_eq(world.skill_blackout_ticks, 0)
	_step(world)
	assert_eq(phoru.move_tick, tick, "ordinary hit-stop pauses everyone mid-move")
	assert_eq(phoru.x, x)


func test_a_later_same_tick_cast_keeps_its_caster_playing() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var first: SimFighter = world.fighters[0]
	first.mp = 200 * SimFighter.MP_UNIT
	assert_gt(world.add_fighter(1, first.character), 0)
	var second: SimFighter = world.fighters[world.fighters.size() - 1]
	second.x = first.x - 2000
	second.mp = 200 * SimFighter.MP_UNIT
	world.step([
		InputFrame.from_held(0, 0, A),
		InputFrame.from_held(1, 0, A),
	] as Array[InputFrame])
	assert_eq(_move_id(world, first), &"ranger_rail_stinger")
	assert_eq(_move_id(world, second), &"ranger_rail_stinger")
	assert_eq(world.skill_blackout_caster, second.id, "the later cast overwrites")
	assert_eq(second.hitstop, 0, "the later caster is not frozen")
	assert_gt(first.hitstop, 0, "the earlier caster is frozen")
	var second_tick: int = second.move_tick
	var first_tick: int = first.move_tick
	world.step([InputFrame.from_held(0, A, 0), InputFrame.from_held(1, A, 0)] as Array[InputFrame])
	assert_gt(second.move_tick, second_tick, "the later caster keeps playing")
	assert_eq(first.move_tick, first_tick, "the earlier caster stays frozen")


func test_a_stoic_boss_keeps_acting_during_a_blackout() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	world.fighters[0].mp = 200 * SimFighter.MP_UNIT
	var king: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_KING, world.fighters[0].x + 4000)
	var start_x: int = king.x
	_step(world, A)
	assert_eq(king.hitstop, 0)
	assert_gt(world.skill_blackout_ticks, 0)
	for _i: int in 10:
		_step(world)
	assert_true(king.x != start_x or king.is_in_move(), "the boss still acts during the blackout")


func test_a_blackout_cannot_carry_the_caster_through_a_closed_barrier() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 300 * SimFighter.MP_UNIT
	for fighter: SimFighter in world.fighters:
		if fighter != ranger:
			fighter.x = world.room.left + 600
	var bx: int = world.room.barriers[0]
	ranger.x = bx + 400
	ranger.facing = SimFighter.RIGHT  # backflip goes left, toward the barrier
	assert_true(world.barrier_closed(0))
	_step(world, InputFrame.SKILL_3)
	assert_eq(_move_id(world, ranger), &"ranger_perfect_storm")
	for _i: int in 24:
		_step(world)
	assert_gte(ranger.x, bx + world.movement.half_width, "the backflip stops at the barrier")

func test_the_caster_stays_invulnerable_on_the_last_freeze_tick() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 200 * SimFighter.MP_UNIT
	var start_hp: int = ranger.hp
	# Keep the King behind the ranger so Rail Stinger cannot hit and end the
	# freeze early while we wait for the last tick.
	var king: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_KING, ranger.x - 8000)
	_step(world, A)
	assert_gt(world.skill_blackout_ticks, 1)
	while world.skill_blackout_ticks > 1:
		_step(world)
	assert_eq(world.skill_blackout_ticks, 1)
	# A stoic slam overlapping the caster on the last freeze tick must miss.
	king.x = ranger.x + 400
	king.facing = SimFighter.LEFT
	king.hp = world.characters[king.character].max_hp
	var slam: int = world.characters[king.character].moveset.index_of(&"phoru_king_slam")
	assert_gte(slam, 0)
	king.move = slam
	king.move_tick = 36  # first active tick (startup 36)
	king.hit_keys.clear()
	assert_false(SimCombat.can_be_hit_in(world, ranger), "still protected on the last freeze tick")
	_step(world)
	assert_eq(ranger.hp, start_hp, "a stoic hit on the last freeze tick is dodged")


func test_a_frozen_monster_projectile_stays_put() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 200 * SimFighter.MP_UNIT
	var slinger: SimFighter = SimSetup.add_monster_at(world, SimSetup.SLINGER_PHORU, ranger.x + 2500)
	slinger.facing = SimFighter.LEFT
	var appeared: bool = false
	for _i: int in 200:
		_step(world)
		if not world.projectiles.is_empty():
			appeared = true
			break
	assert_true(appeared, "the slinger loosed a stone")
	var shot: SimProjectile = world.projectiles[0]
	var x: int = shot.x
	var left: int = shot.ticks_left
	ranger.mp = 200 * SimFighter.MP_UNIT
	_step(world, A)
	assert_gt(world.skill_blackout_ticks, 0)
	assert_eq(_move_id(world, ranger), &"ranger_rail_stinger")
	# The cast tick itself is live, so the stone may have moved once. Snapshot
	# after that tick; later blackout ticks must leave it frozen.
	var slinger_shot: SimProjectile = null
	for projectile: SimProjectile in world.projectiles:
		if projectile.owner == slinger.id:
			slinger_shot = projectile
			break
	assert_not_null(slinger_shot)
	x = slinger_shot.x
	left = slinger_shot.ticks_left
	_step(world)
	slinger_shot = null
	for projectile: SimProjectile in world.projectiles:
		if projectile.owner == slinger.id:
			slinger_shot = projectile
			break
	assert_not_null(slinger_shot)
	assert_eq(slinger_shot.x, x, "a frozen shot does not move")
	assert_eq(slinger_shot.ticks_left, left, "a frozen shot does not age")


func test_frozen_shots_stay_put_when_the_caster_has_hitstop() -> void:
	# A caster who already has impact hit-stop is not in blackout_casters, so
	# finish_blackout would pass an empty owner list. That must still pause
	# frozen monsters' shots, not treat the list as "everyone".
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.mp = 200 * SimFighter.MP_UNIT
	var slinger: SimFighter = SimSetup.add_monster_at(world, SimSetup.SLINGER_PHORU, ranger.x + 2500)
	slinger.facing = SimFighter.LEFT
	var appeared: bool = false
	for _i: int in 200:
		_step(world)
		if not world.projectiles.is_empty():
			appeared = true
			break
	assert_true(appeared, "the slinger loosed a stone")
	ranger.mp = 200 * SimFighter.MP_UNIT
	_step(world, A)
	assert_gt(world.skill_blackout_ticks, 0)
	var slinger_shot: SimProjectile = null
	for projectile: SimProjectile in world.projectiles:
		if projectile.owner == slinger.id:
			slinger_shot = projectile
			break
	assert_not_null(slinger_shot)
	var x: int = slinger_shot.x
	var left: int = slinger_shot.ticks_left
	ranger.hitstop = 4
	_step(world)
	slinger_shot = null
	for projectile: SimProjectile in world.projectiles:
		if projectile.owner == slinger.id:
			slinger_shot = projectile
			break
	assert_not_null(slinger_shot)
	assert_eq(slinger_shot.x, x, "an empty owner list must not unfreeze shots")
	assert_eq(slinger_shot.ticks_left, left)


func test_shared_tick_impact_keeps_the_longer_hitstop() -> void:
	# Caster hits the boss (Rail, 4 ticks), then the boss hits another
	# fighter (slam, default 2). The later event must not overwrite the
	# boss's longer freeze.
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	var king: SimFighter = SimSetup.add_monster_at(world, SimSetup.PHORU_KING, ranger.x + 4000)
	var dummy: SimFighter = SimSetup.add_dummy_at(world, ranger.x + 2000)
	var rail: MoveData = null
	var slam: MoveData = null
	for move: MoveData in world.characters[ranger.character].moveset.moves:
		if move.id == &"ranger_rail_stinger":
			rail = move
			break
	for move: MoveData in world.characters[king.character].moveset.moves:
		if move.id == &"phoru_king_slam":
			slam = move
			break
	assert_not_null(rail)
	assert_not_null(slam)
	assert_gt(rail.hitstop_ticks, slam.hitstop_ticks)
	world.emit_event(&"hit", ranger.id, king.id, rail.id)
	world.emit_event(&"hit", king.id, dummy.id, slam.id)
	var casters: Array[SimFighter] = [ranger]
	SimCombat._apply_impact_hitstop(world, casters)
	assert_eq(king.hitstop, rail.hitstop_ticks, "the boss keeps the longer freeze")
	assert_eq(dummy.hitstop, slam.hitstop_ticks)
	assert_eq(ranger.hitstop, rail.hitstop_ticks)


func test_a_hit_on_the_cast_tick_ends_the_blackout() -> void:
	# A shot already in flight that lands on the tick a new Special Active
	# starts must end the new blackout (the live path never calls finish_blackout).
	var pack: Array = _world_with_phoru()
	var world: SimWorld = pack[0]
	var ranger: SimFighter = pack[1]
	var phoru: SimFighter = pack[2]
	var moveset: MoveSet = world.characters[ranger.character].moveset
	var rail_index: int = moveset.index_of(&"ranger_rail_stinger")
	assert_gt(rail_index, -1)
	var shot: SimProjectile = SimProjectile.new()
	shot.id = world.take_id()
	shot.owner = ranger.id
	shot.character = ranger.character
	shot.move = rail_index
	shot.index = 0
	shot.x = phoru.x
	shot.y = phoru.y
	shot.dir = ranger.facing
	shot.ticks_left = 10
	world.projectiles.append(shot)
	ranger.mp = 200 * SimFighter.MP_UNIT
	_step(world, S)
	assert_eq(_move_id(world, ranger), &"ranger_assault_kick")
	assert_eq(world.skill_blackout_ticks, 0, "a landing hit on the cast tick ends the freeze")
	assert_eq(world.skill_blackout_caster, -1)
	var hit: bool = false
	for event: SimEvent in world.events:
		if event.type == &"hit" and event.actor == ranger.id:
			hit = true
			break
	assert_true(hit, "the earlier shot still lands")
	var rail: MoveData = moveset.moves[rail_index]
	assert_eq(phoru.hitstop, rail.hitstop_ticks, "the target keeps the shot's own hit-stop")
