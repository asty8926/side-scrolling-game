extends GutTest
## GD-6 (t27u): the jump arc matches Rena in the Twilight command footage
## (FqgY37BAtX4, 60 fps; see docs/reference/rena-combo-movement.md):
## a standing jump rises 14-17 frames to ~150-158 px (3.0-3.5 CW) and lands
## 30-33 frames after takeoff [seen]. The old arc (210 / 10) rose for 21
## ticks and stayed up for 42, so it read as slow and floaty.

const U: int = InputFrame.UP
const R: int = InputFrame.RIGHT


## Open floor at the far left of the test room: no platform overhead.
func _open_floor() -> SimWorld:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	world.fighters[0].x = -10500
	return world


## Steps one tick with `held` and returns the new held mask.
func _step(world: SimWorld, previous: int, held: int) -> int:
	world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
	return held


func test_standing_jump_rise_apex_and_airtime_match_footage() -> void:
	var world: SimWorld = _open_floor()
	var ranger: SimFighter = world.fighters[0]
	var previous: int = _step(world, 0, U)
	var apex: int = ranger.y
	var apex_tick: int = 0
	var airtime: int = 1
	while not ranger.is_grounded() and airtime < 120:
		previous = _step(world, previous, 0)
		airtime += 1
		if ranger.y > apex:
			apex = ranger.y
			apex_tick = airtime
	assert_between(apex_tick, 14, 17, "rise to apex in %d ticks (footage 14-17)" % apex_tick)
	assert_between(airtime, 29, 34, "lands %d ticks after takeoff (footage 30-33)" % airtime)
	# 3.0-3.5 CW at 45-50 px per CW = 1800-2100 sub.
	assert_between(apex, 1800, 2100, "apex %d sub (footage 150-158 px, 3.0-3.5 CW)" % apex)
	assert_eq(apex, world.movement.single_jump_height(), "the tier helper sees the same apex")
	assert_eq(ranger.x, -10500, "a standing jump has no carry")


func test_running_jump_carry_stays_a_platform_hop() -> void:
	var world: SimWorld = _open_floor()
	var ranger: SimFighter = world.fighters[0]
	ranger.x = -11500
	var previous: int = 0
	for held: int in [R, 0, R]:
		previous = _step(world, previous, held)
	for _i: int in 6:
		previous = _step(world, previous, R)
	assert_eq(ranger.vx, world.movement.dash_speed, "running")
	var takeoff_x: int = ranger.x
	previous = _step(world, previous, R | U)
	var ticks: int = 1
	while not ranger.is_grounded() and ticks < 120:
		previous = _step(world, previous, R)
		ticks += 1
	var carry: int = ranger.x - takeoff_x
	# Same landing height as takeoff only if no platform caught her; the left
	# platform starts at -9250, so she may land on tier 1, which is shorter.
	assert_between(carry, 3 * 600, 7 * 600, "running-jump carry %d sub (3-7 CW)" % carry)
