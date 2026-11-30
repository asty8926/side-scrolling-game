extends GutTest
## M1 air commands for base Rena (ElWiki command list, docs/systems/01):
## ↑Z, ↑X (short hang), >>↑Z, >>↑XXX, ↑↑Z (dive + landing shockwave) and the
## ground launcher ZZZ↑Z. One air attack per jump; the double jump gives one
## more. Air attacks keep their momentum and end on landing.

const Z: int = InputFrame.Z
const X: int = InputFrame.X
const U: int = InputFrame.UP
const R: int = InputFrame.RIGHT

var _previous: int = 0
var _started: PackedStringArray = PackedStringArray()
var _events: PackedStringArray = PackedStringArray()


func before_each() -> void:
	_previous = 0
	_started.clear()
	_events.clear()


## Plays [held, ticks] segments on fighter 0, recording move starts and events.
func _play(world: SimWorld, script: Array[Array]) -> void:
	for segment: Array in script:
		var held: int = segment[0]
		for _i: int in segment[1]:
			world.step([InputFrame.from_held(0, _previous, held)] as Array[InputFrame])
			_previous = held
			for event: SimEvent in world.events:
				_events.append(String(event.type))
				if event.type == &"move_start" and event.actor == world.fighters[0].id:
					_started.append(String(event.move_id))


## Open floor (no platform overhead, no dummy in the way).
func _open() -> SimWorld:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	world.fighters[0].x = -10500
	return world


func test_jump_z_kicks_in_the_air_keeps_momentum_and_ends_on_landing() -> void:
	var world: SimWorld = _open()
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[R, 4], [R | U, 1], [R, 4]])
	var vx: int = ranger.vx
	assert_gt(vx, 0, "walking jump")
	_play(world, [[R | Z, 1]])
	assert_eq(_started, PackedStringArray(["ranger_air_z"]))
	assert_false(ranger.is_grounded())
	assert_eq(ranger.vx, vx, "the air kick keeps the jump's momentum")
	_play(world, [[0, 60]])
	assert_true(ranger.is_grounded())
	assert_eq(ranger.move, SimFighter.NO_MOVE, "landing ends the air kick")


func test_one_air_attack_per_jump_and_the_double_jump_allows_another() -> void:
	var world: SimWorld = _open()
	_play(world, [[U, 1], [0, 3], [Z, 1], [0, 23], [Z, 1]])
	assert_eq(_started, PackedStringArray(["ranger_air_z"]), "a second press in the same jump does nothing: %s" % [_started])
	assert_false(world.fighters[0].is_grounded(), "still in the air")
	var world2: SimWorld = _open()
	_started.clear()
	_previous = 0
	_play(world2, [[U, 1], [0, 3], [Z, 1], [0, 10], [U, 1], [0, 3], [Z, 1], [0, 60]])
	assert_has(_events, "double_jump", "the double jump cancels ↑Z's recovery")
	assert_eq(_started, PackedStringArray(["ranger_air_z", "ranger_double_z", "ranger_double_z_land"]), "↑Z, then ↑↑Z dives and lands into the shockwave: %s" % [_started])


func test_jump_x_hangs_briefly_and_fires_an_arrow() -> void:
	var world: SimWorld = _open()
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 5], [X, 1]])
	assert_eq(_started, PackedStringArray(["ranger_air_x"]))
	var y: int = ranger.y
	_play(world, [[0, 6]])
	assert_eq(ranger.y, y, "↑X holds its height for a few ticks")
	assert_has(_events, "projectile")
	_play(world, [[0, 40]])
	assert_true(ranger.is_grounded())


func test_dash_jump_z_and_dash_jump_xxx() -> void:
	var world: SimWorld = _open()
	_play(world, [[R, 1], [0, 1], [R, 6], [R | U, 1], [R, 3], [R | Z, 1], [R, 40]])
	assert_eq(_started, PackedStringArray(["ranger_dash_air_z"]), ">>↑Z: %s" % [_started])
	var world2: SimWorld = _open()
	_started.clear()
	_previous = 0
	_play(world2, [[R, 1], [0, 1], [R, 6], [R | U, 1], [R, 2], [X, 1], [0, 9], [X, 1], [0, 9], [X, 1], [0, 40]])
	assert_eq(_started, PackedStringArray(["ranger_dash_air_x1", "ranger_dash_air_x2", "ranger_dash_air_x3"]), ">>↑XXX: %s" % [_started])


func test_double_jump_z_dives_down_and_forward() -> void:
	var world: SimWorld = _open()
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 10], [U, 1], [0, 4], [Z, 1]])
	assert_eq(_started, PackedStringArray(["ranger_double_z"]))
	assert_lt(ranger.vy, 0, "dives")
	assert_gt(ranger.vx, 0, "forward")


func test_zzz_up_z_launches_and_zzzz_still_knocks_down() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var dummy: SimFighter = world.fighters[1]
	_play(world, [[Z, 1], [0, 8], [Z, 1], [0, 8], [Z, 1], [0, 4], [U, 3], [U | Z, 1], [0, 12]])
	assert_eq(_started, PackedStringArray(["ranger_z1", "ranger_z2", "ranger_z3", "ranger_z_up"]), "ZZZ↑Z: %s" % [_started])
	assert_false(dummy.is_grounded(), "the upper kick launches")
	assert_false(dummy.is_down(), "a launch is not a knockdown")
	assert_gt(SimCombat.kd_limit(world.characters[dummy.character], dummy), 130, "LA3 raises the KD cap")
	assert_true(world.fighters[0].is_grounded(), "holding ↑ during the string does not jump")


func test_a_launched_target_can_be_juggled_with_jump_z() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var dummy: SimFighter = world.fighters[1]
	ranger.x = dummy.x - 700
	var moves: MoveSet = world.characters[ranger.character].moveset
	SimCombat._take_hit(world, 1, dummy, moves.moves[moves.index_of(&"ranger_z_up")], 10)
	_play(world, [[U, 1], [0, 6], [Z, 1], [0, 10]])
	var hits: int = _events.count("hit")
	assert_eq(_started, PackedStringArray(["ranger_air_z"]))
	assert_eq(hits, 1, "the air kick catches the launched dummy")
	assert_eq(dummy.juggle, 1, "one air hit in this juggle")


func test_a_dive_from_far_up_still_ends_in_the_shockwave() -> void:
	# CodeRabbit #94: a dive from above a tier-3 jump outlasted the move's 31
	# ticks and lost its landing shockwave. It now holds its last active tick.
	var world: SimWorld = _open()
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 10], [U, 1], [0, 4]])
	ranger.y = 30000  # far higher than any reachable jump: the longest fall
	_play(world, [[Z, 1], [0, 240]])
	assert_eq(_started, PackedStringArray(["ranger_double_z", "ranger_double_z_land"]))
	assert_true(ranger.is_grounded())


func test_the_dive_hold_is_on_its_last_active_tick() -> void:
	var world: SimWorld = _open()
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 10], [U, 1], [0, 4]])
	ranger.y = 30000  # a long fall: well past the move's 31 ticks
	_play(world, [[Z, 1], [0, 34]])
	var dive: MoveData = SimCombat.current_move(world, ranger)
	assert_eq(dive.id, &"ranger_double_z", "still diving after 35 ticks")
	# Between ticks move_tick is one past the tick just simulated: the last
	# active tick is replayed (hitbox checked) on every airborne tick.
	assert_eq(ranger.move_tick, dive.startup + dive.active, "held on the last active tick")
	_play(world, [[0, 5]])
	assert_eq(ranger.move_tick, dive.startup + dive.active, "still held five ticks later")


func test_after_a_dash_jump_and_a_double_jump_z_is_the_dive() -> void:
	# CodeRabbit #94: dash_dir stays set in the air, so >>↑↑Z picked >>↑Z.
	var world: SimWorld = _open()
	_play(world, [[R, 1], [0, 1], [R, 6], [R | U, 1], [R, 8], [R | U, 1], [R, 4], [R | Z, 1], [R, 60]])
	assert_eq(_started[0], "ranger_double_z", ">>↑↑Z: %s" % [_started])
	assert_true(_started.has("ranger_double_z_land"), "with its landing shockwave")
