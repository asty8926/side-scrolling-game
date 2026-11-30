extends ReplayTest
## Feel pass 4 (t25u): ground-only runs, air steering, the running-jump arc,
## platform reach, and `<<>` read during a move's startup/active ticks
## (XXX<<>X). InputFrame sequences; the keyboard path is in
## test_input_layer_combat.gd.

const Z: int = InputFrame.Z
const X: int = InputFrame.X
const L: int = InputFrame.LEFT
const R: int = InputFrame.RIGHT
const U: int = InputFrame.UP


## Plays [held, ticks] segments and returns the move ids started (plus
## "turn_cancel"), in order.
func _play(world: SimWorld, script: Array[Array]) -> PackedStringArray:
	var ranger: SimFighter = world.fighters[0]
	var previous: int = 0
	var out: PackedStringArray = PackedStringArray()
	for segment: Array in script:
		var held: int = segment[0]
		var ticks: int = segment[1]
		for _i: int in ticks:
			world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
			previous = held
			for event: SimEvent in world.events:
				if event.actor != ranger.id:
					continue
				if event.type == &"move_start":
					out.append(String(event.move_id))
				elif event.type == &"turn_cancel":
					out.append("turn_cancel")
	return out


func _at(x: int, y: int, ground: int) -> SimWorld:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.x = x
	ranger.y = y
	ranger.ground = ground
	return world


func test_xxx_left_right_x_during_the_backflip_turns_and_restarts() -> void:
	# Human cadence: the `<<>` lands during X3's startup/active (16 ticks,
	# two arrows). It used to be dropped, so the next X became X4.
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	var started: PackedStringArray = _play(world, [[X, 1], [0, 16], [X, 1], [0, 16], [X, 1], [0, 5], [L, 1], [0, 2], [L, 1], [R, 1], [0, 2], [X, 1], [0, 30]])
	assert_eq(started, PackedStringArray(["ranger_x1", "ranger_x2", "ranger_x3", "turn_cancel", "ranger_x1"]), "XXX<<>X is x1-x2-x3-turn-x1, got %s" % [started])
	assert_eq(ranger.facing, SimFighter.RIGHT, "faces forward again")
	assert_eq(ranger.dash_dir, 0, "no run")


func test_xxx_left_right_does_not_move_the_ranger_left() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[X, 1], [0, 16], [X, 1], [0, 16], [X, 1], [0, 5], [L, 1], [0, 2], [L, 1], [R, 1]])
	var x_before_cancel: int = ranger.x
	var started: PackedStringArray = _play(world, [[0, 24]])
	assert_true(started.has("turn_cancel"), "the turn resolves at X3's first recovery tick: %s" % [started])
	# X3 still plays its own backflip recoil until recovery; after that the
	# turn adds no run to the left.
	var x3: MoveData = world.characters[ranger.character].moveset.moves[world.characters[ranger.character].moveset.index_of(&"ranger_x3")]
	var recoil_left: int = 0
	for value: int in x3.root_motion:
		recoil_left += mini(value, 0)
	assert_gte(ranger.x, x_before_cancel + recoil_left, "no run-and-return: only the backflip's own recoil")
	assert_eq(ranger.dash_dir, 0)


func test_www_left_right_w_at_mash_speed_turns_and_restarts() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var started: PackedStringArray = _play(world, [[Z, 1], [0, 8], [Z, 1], [0, 8], [Z, 1], [0, 2], [L, 1], [0, 1], [L, 1], [R, 1], [0, 1], [Z, 1], [0, 30]])
	assert_eq(started, PackedStringArray(["ranger_z1", "ranger_z2", "ranger_z3", "turn_cancel", "ranger_z1"]), "fast WWW<<>W, got %s" % [started])


func test_an_explicit_fourth_x_still_plays_x4() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var started: PackedStringArray = _play(world, [[X, 1], [0, 16], [X, 1], [0, 16], [X, 1], [0, 20], [X, 1], [0, 40]])
	assert_eq(started, PackedStringArray(["ranger_x1", "ranger_x2", "ranger_x3", "ranger_x4"]), "XXXX, got %s" % [started])


func test_early_left_left_during_x3_held_still_runs_left() -> void:
	# `<<` read during X3 and held: at recovery the run is queued, then starts.
	var world: SimWorld = SimSetup.create(&"training", 1)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[X, 1], [0, 16], [X, 1], [0, 16], [X, 1], [0, 5], [L, 1], [0, 2], [L, 40]])
	assert_eq(ranger.dash_dir, SimFighter.LEFT, "the held second tap runs")


func test_double_tap_in_the_air_does_not_run() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 5], [R, 1], [0, 1], [R, 1]])
	assert_false(ranger.is_grounded())
	assert_eq(ranger.dash_dir, 0, "no run starts in the air")
	assert_lte(ranger.vx, world.movement.air_max_speed, "air steering only")
	# Still holding right after landing: a walk, not a run.
	_play(world, [[R, 50]])
	assert_true(ranger.is_grounded())
	assert_eq(ranger.dash_dir, 0, "the air double-tap does not buffer into a run on landing")
	assert_eq(ranger.vx, world.movement.walk_speed)


func test_double_tap_on_the_tick_after_a_jump_does_not_run() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [R, 1], [0, 1], [R, 1]])
	assert_eq(ranger.dash_dir, 0, "just jumped: no run")


func test_air_steering_is_limited() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	var m: MovementParams = world.movement
	_play(world, [[U, 1], [R, 1]])
	assert_eq(ranger.vx, m.air_accel, "one tick of steering adds air_accel")
	_play(world, [[R, 30]])
	assert_eq(ranger.vx, m.air_max_speed, "steering tops out at air_max_speed")


func test_running_jump_carries_dash_jump_speed_and_can_be_slowed() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	var m: MovementParams = world.movement
	_play(world, [[R, 1], [0, 1], [R, 10], [R | U, 1]])
	assert_false(ranger.is_grounded())
	assert_eq(ranger.vx, m.dash_jump_speed, "a running jump keeps dash_jump_speed, not the run speed")
	_play(world, [[R, 5]])
	assert_eq(ranger.vx, m.dash_jump_speed, "holding forward keeps the carry")
	# Pressing back during a dash jump is the existing reverse (Elwiki's
	# `>>↑` then `←` high jump): the carry stops, then steering is limited.
	_play(world, [[L, 4]])
	assert_eq(ranger.facing, SimFighter.LEFT)
	assert_eq(ranger.vx, -3 * m.air_accel, "carry stopped on the press, then air_accel per tick")


func test_running_jump_distance_and_height_are_tamed() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var m: MovementParams = world.movement
	assert_lte(m.single_jump_height(), 2200, "apex at most ~1.5 body heights")
	var ranger: SimFighter = world.fighters[0]
	ranger.x = -3000
	_play(world, [[R, 1], [0, 1], [R, 10], [R | U, 1]])
	var take_off: int = ranger.x
	var airtime: int = 0
	var previous: int = R | U
	while not ranger.is_grounded() and airtime < 200:
		world.step([InputFrame.from_held(0, previous, R)] as Array[InputFrame])
		previous = R
		airtime += 1
	var carry_cw: float = float(ranger.x - take_off) / 600.0
	assert_between(carry_cw, 3.0, 8.0, "a running jump carries %.1f CW (was ~11.5)" % carry_cw)


func test_standing_jump_reaches_the_first_platform_tier() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[U, 1], [0, 60]])
	assert_true(ranger.ground >= 0, "landed on a platform")
	assert_eq(ranger.y, world.tier_height, "tier 1")


func test_standing_jump_from_tier_one_reaches_tier_two() -> void:
	var world: SimWorld = _at(0, 1785, 1)
	var ranger: SimFighter = world.fighters[0]
	ranger.y = world.tier_height
	_play(world, [[U, 1], [0, 60]])
	assert_eq(ranger.y, 2 * world.tier_height, "center tier 2")


func test_double_jump_reaches_tier_three_from_tier_one() -> void:
	var world: SimWorld = _at(6000, 0, 2)
	var ranger: SimFighter = world.fighters[0]
	ranger.y = world.tier_height
	_play(world, [[U, 1], [0, 14], [U, 1], [0, 80]])
	assert_eq(ranger.y, 3 * world.tier_height, "right tier 3")


func test_running_jump_reaches_the_next_platform_across_a_gap() -> void:
	# Floor gap between the centre and right tier-1 platforms.
	var world: SimWorld = _at(1300, 0, SimFighter.ON_FLOOR)
	var ranger: SimFighter = world.fighters[0]
	_play(world, [[R, 1], [0, 1], [R, 3], [R | U, 1]])
	var landed: int = SimFighter.IN_AIR
	var previous: int = R | U
	for _i: int in 80:
		world.step([InputFrame.from_held(0, previous, R)] as Array[InputFrame])
		previous = R
		if ranger.is_grounded():
			landed = ranger.ground
			break
	assert_eq(landed, 2, "lands on the right tier-1 platform")
	assert_eq(ranger.y, world.tier_height)


func test_running_jump_from_tier_two_reaches_tier_three() -> void:
	var world: SimWorld = _at(-200, 0, 3)
	var ranger: SimFighter = world.fighters[0]
	ranger.y = 2 * world.tier_height
	_play(world, [[R, 1], [0, 1], [R, 20], [R | U, 1]])
	var previous: int = R | U
	for _i: int in 80:
		world.step([InputFrame.from_held(0, previous, R)] as Array[InputFrame])
		previous = R
		if ranger.is_grounded():
			break
	assert_eq(ranger.ground, 4, "lands on the right tier-3 platform")
	assert_eq(ranger.y, 3 * world.tier_height)
