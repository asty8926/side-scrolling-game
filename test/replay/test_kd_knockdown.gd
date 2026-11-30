extends GutTest
## M1 KD gauge (docs/systems/02-kd-knockdown.md, ElWiki Knockdown): hits add
## KD; a KNOCKDOWN-type hit, or any hit landing at the cap, knocks down; the
## target lies down, gets up invulnerable, then stands with brief
## invulnerability. Launches raise the cap for a while instead.

const Z: int = InputFrame.Z
const L: int = InputFrame.LEFT
const R: int = InputFrame.RIGHT

## Event types seen by _idle since the test started.
var _seen: PackedStringArray = PackedStringArray()


func before_each() -> void:
	_seen.clear()
	_previous = 0
	_hits = 0


func _world() -> SimWorld:
	return SimSetup.create(&"training", 1)


func _dummy(world: SimWorld) -> SimFighter:
	return world.fighters[1]


func _dummy_data(world: SimWorld) -> CharacterData:
	return world.characters[_dummy(world).character]


func _hit(kd: int, hit_type: MoveData.HitType = MoveData.HitType.NORMAL) -> MoveData:
	var move: MoveData = MoveData.new()
	move.id = &"test_hit"
	move.kd = kd
	move.hit_type = hit_type
	move.hitstun_ticks = 30
	move.pushback = 0
	return move


## Steps the world with no input `ticks` times.
func _idle(world: SimWorld, ticks: int) -> void:
	for _i: int in ticks:
		world.step([InputFrame.from_held(0, 0, 0)] as Array[InputFrame])
		for event: SimEvent in world.events:
			_seen.append(String(event.type))


func test_eighteen_hits_of_seven_fit_and_the_twentieth_knocks_down() -> void:
	# ElWiki: PvE cap 130, so ~18 basic hits of ~7 KD fit before the forced
	# knockdown. The hit that crosses the cap still lands normally; the next
	# hit (landing at or above the cap) knocks down.
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	var seven: MoveData = _hit(7)
	for i: int in 19:
		SimCombat._take_hit(world, 1, dummy, seven, 10)
		assert_false(dummy.is_down(), "hit %d does not knock down (kd %d)" % [i + 1, dummy.kd])
	assert_eq(dummy.kd, 133, "19 x 7 = 133: over the cap, not yet down")
	SimCombat._take_hit(world, 1, dummy, seven, 10)
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING, "the 20th hit lands at the cap and knocks down")
	assert_eq(dummy.kd, 0, "a knockdown resets the gauge")
	assert_eq(dummy.hitstun, 0)


func test_a_knockdown_hit_always_knocks_down() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	SimCombat._take_hit(world, 1, dummy, _hit(0, MoveData.HitType.KNOCKDOWN), 10)
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING, "type KD knocks down at KD 0")
	assert_has(_event_types(world), "knockdown")


func test_negative_kd_lowers_the_gauge_but_not_below_zero() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	SimCombat._take_hit(world, 1, dummy, _hit(30), 10)
	SimCombat._take_hit(world, 1, dummy, _hit(-20), 10)
	assert_eq(dummy.kd, 10, "ElWiki Kick: -20 KD")
	SimCombat._take_hit(world, 1, dummy, _hit(-20), 10)
	assert_eq(dummy.kd, 0)


func test_a_launch_raises_the_cap_and_the_bonus_fades() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	var data: CharacterData = _dummy_data(world)
	SimCombat._take_hit(world, 1, dummy, _hit(0, MoveData.HitType.LAUNCH), 10)
	assert_false(dummy.is_down())
	assert_eq(SimCombat.kd_limit(data, dummy), 130 + 44, "ElWiki: +34% of 130 (174.2 on the wiki)")
	dummy.kd = 150
	SimCombat._take_hit(world, 1, dummy, _hit(7), 10)
	assert_false(dummy.is_down(), "150 is under the raised cap")
	dummy.kd_bonus_ticks = data.launch_bonus_ticks / 2
	assert_eq(SimCombat.kd_limit(data, dummy), 130 + 22, "half the bonus left halfway through")
	dummy.kd_bonus_ticks = 1
	_idle(world, 1)
	assert_eq(SimCombat.kd_limit(data, dummy), 130, "the bonus is gone")
	assert_eq(dummy.kd_bonus, 0)


func test_down_lie_get_up_and_invulnerable_timings() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	var data: CharacterData = _dummy_data(world)
	SimCombat._take_hit(world, 1, dummy, _hit(0, MoveData.HitType.KNOCKDOWN), 10)
	_idle(world, data.down_ticks - 1)
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING, "still lying")
	assert_true(SimCombat.can_be_hit(dummy), "a lying target can still be hit")
	_idle(world, 1)
	assert_eq(dummy.down_state, SimFighter.GETTING_UP)
	assert_false(SimCombat.can_be_hit(dummy), "getting up is invulnerable")
	_idle(world, data.getup_ticks)
	assert_eq(dummy.down_state, SimFighter.STANDING, "standing again")
	assert_eq(dummy.invuln_ticks, data.getup_invuln_ticks)
	assert_false(SimCombat.can_be_hit(dummy), "brief invulnerability after standing")
	_idle(world, data.getup_invuln_ticks)
	assert_true(SimCombat.can_be_hit(dummy))
	assert_has(_seen, "getup")
	assert_has(_seen, "stand")


func test_hits_on_a_lying_target_do_half_damage_and_no_kd() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	SimCombat._take_hit(world, 1, dummy, _hit(0, MoveData.HitType.KNOCKDOWN), 10)
	var kick: MoveData = _hit(7)
	kick.damage_percent = 100
	var damage: int = SimCombat.hit_damage(world, 0, dummy, kick)
	assert_eq(damage, world.characters[0].attack / 2, "down_damage_pct 50")
	var ticks_left: int = dummy.down_ticks
	SimCombat._take_hit(world, 1, dummy, kick, damage)
	assert_eq(dummy.kd, 0, "no KD on a down hit")
	assert_eq(dummy.hitstun, 0, "no hitstun on a down hit")
	assert_eq(dummy.down_ticks, ticks_left, "the down timer keeps running")


func test_an_airborne_knockdown_falls_fast_then_lies() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	dummy.y = 2000
	dummy.vy = 120
	dummy.ground = SimFighter.IN_AIR
	SimCombat._take_hit(world, 1, dummy, _hit(0, MoveData.HitType.KNOCKDOWN), 10)
	assert_eq(dummy.down_state, SimFighter.DOWN_FALLING)
	assert_eq(dummy.vy, 0, "a knockdown stops the rise")
	_idle(world, 1)
	assert_eq(dummy.vy, -_dummy_data(world).down_fall_gravity, "falls with down_fall_gravity")
	_idle(world, 20)
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING, "lands and lies down")


func test_invulnerable_targets_are_not_hit_by_kicks() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	dummy.invuln_ticks = 20
	var hits: int = 0
	var previous: int = 0
	for tick: int in 12:
		var held: int = Z if tick == 0 else 0
		world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		for event: SimEvent in world.events:
			if event.type == &"hit":
				hits += 1
	assert_eq(hits, 0, "the kick passes through an invulnerable dummy")


## Event types emitted on the world's last step plus earlier direct calls.
func _event_types(world: SimWorld) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for event: SimEvent in world.events:
		out.append(String(event.type))
	return out



var _previous: int = 0
var _hits: int = 0


## Steps one tick holding `held`; counts hits and records event types.
## Returns whether an event of `type` happened this tick.
func _tick(world: SimWorld, held: int, type: StringName = &"") -> bool:
	world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
	_previous = held
	var seen: bool = false
	for event: SimEvent in world.events:
		if event.type == &"hit":
			_hits += 1
		if event.type == type:
			seen = true
		_seen.append(String(event.type))
	return seen


## Presses `held` for one tick, then idles until `type` happens (at most 40 ticks).
func _press_until(world: SimWorld, held: int, type: StringName) -> void:
	if _tick(world, held, type):
		return
	for _i: int in 40:
		if _tick(world, 0, type):
			return


## One `WWW<<>` pass at human cadence: each Z a few ticks after the previous
## kick starts, `<<>` during the third kick (read early, applied at recovery).
func _www_turn_pass(world: SimWorld) -> void:
	for _kick: int in 3:
		_press_until(world, Z, &"move_start")
		for _i: int in 4:
			_tick(world, 0)
	_tick(world, L)
	_tick(world, 0)
	_tick(world, L)
	_press_until(world, R, &"turn_cancel")


func test_www_turn_loop_five_times_without_knockdown_then_the_cap_forces_it() -> void:
	var world: SimWorld = _world()
	var dummy: SimFighter = _dummy(world)
	# Against the wall, so pushback cannot carry the dummy out of reach.
	dummy.x = world.room.right - world.movement.half_width
	world.fighters[0].x = dummy.x - 700
	for pass_index: int in 5:
		_www_turn_pass(world)
		assert_gt(dummy.hitstun, 0, "still in hitstun after pass %d" % [pass_index + 1])
	assert_eq(_hits, 15, "WWW<<> x5 lands 15 kicks")
	assert_eq(dummy.kd, 105, "15 x 7 KD")
	assert_false(_seen.has("knockdown"), "no knockdown before the cap")
	assert_eq(dummy.combo, 15, "one unbroken combo")
	_www_turn_pass(world)
	assert_eq(dummy.kd, 126, "18 kicks: 126, still under 130")
	assert_false(dummy.is_down())
	_press_until(world, Z, &"hit")
	assert_false(dummy.is_down(), "the 19th kick crosses the cap but lands normally")
	_press_until(world, Z, &"knockdown")
	assert_eq(_hits, 20, "the 20th kick (landing at 133 >= 130) knocks down")
	assert_eq(dummy.down_state, SimFighter.DOWN_LYING)
	assert_eq(dummy.kd, 0)
