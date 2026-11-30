extends GutTest
## Drives the same path Asty uses: InputEventKey with physical_keycode through
## Input.parse_input_event, then SimDriver.step_once() (the same method
## _physics_process calls). Earlier >>W tests only injected InputFrame into
## world.step(), so they could not catch sampler or body-collision issues.


func after_each() -> void:
	_release_all()


func _release_all() -> void:
	for key: Key in [KEY_RIGHT, KEY_LEFT, KEY_Z, KEY_X, KEY_UP]:
		_key(key, false)
	for action: StringName in InputSampler.ACTIONS:
		Input.action_release(action)


func _key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _driver(setup: StringName = &"training") -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = setup
	driver.paused = true
	add_child_autofree(driver)
	return driver


func _move_id(world: SimWorld) -> StringName:
	var move: MoveData = SimCombat.current_move(world, world.fighters[0])
	return move.id if move != null else &""


func _collect_starts(world: SimWorld, started: PackedStringArray) -> void:
	for event: SimEvent in world.events:
		if event.type == &"move_start" and event.actor == world.fighters[0].id:
			started.append(String(event.move_id))


func test_mid_run_physical_w_starts_the_slide_on_that_tick_or_the_next() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	assert_not_null(driver.world)
	# Double-tap → to start a run, then hold it.
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	driver.step_once()
	_key(KEY_RIGHT, false)
	await get_tree().process_frame
	driver.step_once()
	driver.step_once()
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	driver.step_once()
	for _i: int in 8:
		driver.step_once()
	assert_eq(driver.world.fighters[0].dash_dir, SimFighter.RIGHT, "still running")
	var tick_before: int = driver.world.tick
	var x_before: int = driver.world.fighters[0].x
	# Physical Z is W on AZERTY, mid-run.
	_key(KEY_Z, true)
	await get_tree().process_frame
	driver.step_once()
	# One more tick covers a press that lands at the end of the frame.
	if _move_id(driver.world) != &"ranger_dash_z":
		driver.step_once()
	assert_eq(_move_id(driver.world), &"ranger_dash_z", "run converts to the slide immediately")
	assert_lte(driver.world.tick - tick_before, 2, "the slide starts on the press tick or the next")
	# Hold nothing else; let the slide play (including hit-stop against the dummy).
	_key(KEY_Z, false)
	await get_tree().process_frame
	for _j: int in 40:
		driver.step_once()
	var travelled: int = driver.world.fighters[0].x - x_before
	assert_gt(travelled, 1200, "the slide still travels well over 2 CW even with the dummy in front (got %d sub)" % travelled)


func test_www_left_right_loops_from_the_keyboard() -> void:
	# ZZZ<<>Z through physical keys: the 4th kick never starts, Z1 starts again.
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	for _kick: int in 3:
		_key(KEY_Z, true)
		await get_tree().process_frame
		driver.step_once()
		_collect_starts(driver.world, started)
		_key(KEY_Z, false)
		await get_tree().process_frame
		for _wait: int in 12:
			driver.step_once()
			_collect_starts(driver.world, started)
	# After the third kick's recovery is open, double-tap left then right (`<<>`).
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_LEFT, false)
	await get_tree().process_frame
	driver.step_once()
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_LEFT, false)
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_RIGHT, false)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_Z, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_Z, false)
	await get_tree().process_frame
	assert_eq(started[0], "ranger_z1")
	assert_eq(started[1], "ranger_z2")
	assert_eq(started[2], "ranger_z3")
	assert_true(started.has("ranger_z1"), "the string resets to the first kick")
	assert_false(started.has("ranger_z4"), "the 4th kick was cancelled")
	assert_eq(started[3], "ranger_z1", "the next Z after <<> is the first kick again: %s" % [started])


func test_xxx_left_right_loops_from_the_keyboard() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	for _shot: int in 3:
		_key(KEY_X, true)
		await get_tree().process_frame
		driver.step_once()
		_collect_starts(driver.world, started)
		_key(KEY_X, false)
		await get_tree().process_frame
		for _wait: int in 22:
			driver.step_once()
			_collect_starts(driver.world, started)
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_LEFT, false)
	await get_tree().process_frame
	driver.step_once()
	driver.step_once()
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_LEFT, false)
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_RIGHT, false)
	await get_tree().process_frame
	driver.step_once()
	_key(KEY_X, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(KEY_X, false)
	await get_tree().process_frame
	assert_eq(started[0], "ranger_x1")
	assert_eq(started[1], "ranger_x2")
	assert_eq(started[2], "ranger_x3")
	assert_false(started.has("ranger_x4"), "the 4th arrow was cancelled: %s" % [started])
	assert_eq(started[3], "ranger_x1", "the next X after <<> is the first arrow again: %s" % [started])


func test_www_left_right_www_left_left_ends_running_left_from_the_keyboard() -> void:
	var driver: SimDriver = _driver(&"test_room")
	await get_tree().process_frame
	for _cycle: int in 2:
		for _kick: int in 3:
			_key(KEY_Z, true)
			await get_tree().process_frame
			driver.step_once()
			_key(KEY_Z, false)
			await get_tree().process_frame
			for _wait: int in 12:
				driver.step_once()
		# First cycle: <<> (double-tap left, then right cancels the run).
		# Second cycle: << and keep holding left so the run continues.
		_key(KEY_LEFT, true)
		await get_tree().process_frame
		driver.step_once()
		_key(KEY_LEFT, false)
		await get_tree().process_frame
		driver.step_once()
		driver.step_once()
		_key(KEY_LEFT, true)
		await get_tree().process_frame
		driver.step_once()
		if _cycle == 0:
			_key(KEY_LEFT, false)
			_key(KEY_RIGHT, true)
			await get_tree().process_frame
			driver.step_once()
			_key(KEY_RIGHT, false)
			await get_tree().process_frame
			driver.step_once()
	for _hold: int in 14:
		driver.step_once()
	var ranger: SimFighter = driver.world.fighters[0]
	assert_eq(ranger.dash_dir, SimFighter.LEFT, "WWW<<>WWW<< ends running left (dash_dir=%d)" % ranger.dash_dir)
	assert_eq(ranger.facing, SimFighter.LEFT)


func test_www_left_right_flips_in_place_from_the_keyboard() -> void:
	# WWW<<> at the right timing must flip facing with no run-and-return.
	var driver: SimDriver = _driver(&"test_room")
	await get_tree().process_frame
	for _kick: int in 3:
		_key(KEY_Z, true)
		await get_tree().process_frame
		driver.step_once()
		_key(KEY_Z, false)
		await get_tree().process_frame
		for _wait: int in 12:
			driver.step_once()
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	_key(KEY_LEFT, false)
	await get_tree().process_frame
	driver.step_once()
	driver.step_once()
	_key(KEY_LEFT, true)
	await get_tree().process_frame
	driver.step_once()
	var ranger: SimFighter = driver.world.fighters[0]
	var x_at_queue: int = ranger.x
	assert_eq(ranger.queued_dash_dir, SimFighter.LEFT)
	assert_eq(ranger.dash_dir, 0)
	_key(KEY_LEFT, false)
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	driver.step_once()
	_key(KEY_RIGHT, false)
	await get_tree().process_frame
	driver.step_once()
	driver.step_once()
	assert_eq(ranger.facing, SimFighter.RIGHT, "quick > flips facing in place")
	assert_eq(ranger.dash_dir, 0, "no run starts")
	assert_eq(ranger.x, x_at_queue, "WWW<<> does not run the other way")


## Taps `key` for one tick, then steps `idle` more ticks with nothing held.
func _tap(driver: SimDriver, key: Key, idle: int, started: PackedStringArray) -> void:
	_key(key, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	_key(key, false)
	await get_tree().process_frame
	for _i: int in idle:
		driver.step_once()
		_collect_starts(driver.world, started)


func test_xxx_left_right_x_at_human_speed_from_the_keyboard() -> void:
	# t25u: the `<<>` comes while X3 is still in its backflip (startup +
	# active = 16 ticks). It used to be dropped so the next X became X4.
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	await _tap(driver, KEY_X, 16, started)
	await _tap(driver, KEY_X, 16, started)
	await _tap(driver, KEY_X, 5, started)
	await _tap(driver, KEY_LEFT, 2, started)
	await _tap(driver, KEY_LEFT, 0, started)
	await _tap(driver, KEY_RIGHT, 2, started)
	await _tap(driver, KEY_X, 30, started)
	assert_eq(started, PackedStringArray(["ranger_x1", "ranger_x2", "ranger_x3", "ranger_x1"]), "XXX<<>X ends on X1, got %s" % [started])
	assert_eq(driver.world.fighters[0].facing, SimFighter.RIGHT)
	assert_eq(driver.world.fighters[0].dash_dir, 0, "no run")


func test_w_wait_w_continues_the_string_from_the_keyboard() -> void:
	var driver: SimDriver = _driver(&"test_room")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	# z1 is 22 ticks; the second press comes 12 ticks after it ended.
	await _tap(driver, KEY_Z, 33, started)
	await _tap(driver, KEY_Z, 30, started)
	assert_eq(started, PackedStringArray(["ranger_z1", "ranger_z2"]), "a short pause still continues: %s" % [started])
	# Long pause: the next press restarts the string.
	await _tap(driver, KEY_Z, 22 + driver.world.input_settings.combo_continue_ticks + 30, started)
	await _tap(driver, KEY_Z, 10, started)
	assert_eq(started[started.size() - 1], "ranger_z1", "past the window it restarts: %s" % [started])


func test_double_tap_in_the_air_does_not_run_from_the_keyboard() -> void:
	var driver: SimDriver = _driver(&"test_room")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	await _tap(driver, KEY_UP, 4, started)
	await _tap(driver, KEY_RIGHT, 1, started)
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	for _i: int in 60:
		driver.step_once()
	var ranger: SimFighter = driver.world.fighters[0]
	assert_true(ranger.is_grounded(), "landed")
	assert_eq(ranger.dash_dir, 0, "the air double-tap never became a run")
	assert_eq(ranger.vx, driver.world.movement.walk_speed, "holding right after landing walks")
	_key(KEY_RIGHT, false)


func test_zzzz_from_the_keyboard_knocks_the_dummy_down() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	for _i: int in 4:
		await _tap(driver, KEY_Z, 7, started)
	var knocked: bool = false
	for _i: int in 30:
		driver.step_once()
		knocked = knocked or driver.world.fighters[1].is_down()
	assert_eq(started, PackedStringArray(["ranger_z1", "ranger_z2", "ranger_z3", "ranger_z4"]))
	assert_true(knocked or driver.world.fighters[1].is_down(), "the 4th kick (type KD) knocks the dummy down")


func test_dash_zz_from_the_keyboard_launches_the_dummy() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	var world: SimWorld = driver.world
	world.fighters[0].x = world.fighters[1].x - 2400
	await _tap(driver, KEY_RIGHT, 1, started)
	_key(KEY_RIGHT, true)
	await get_tree().process_frame
	for _i: int in 3:
		driver.step_once()
	await _tap(driver, KEY_Z, 6, started)
	_key(KEY_RIGHT, false)
	var lifted: int = 0
	for _round: int in 3:
		await _tap(driver, KEY_Z, 6, started)
		for _i: int in 6:
			driver.step_once()
			_collect_starts(world, started)
			lifted = maxi(lifted, world.fighters[1].y)
	assert_has(started, "ranger_dash_zz", ">>ZZ played: %s" % [started])
	assert_gt(lifted, 600, "the dummy was launched into the air")


func test_up_z_from_the_keyboard_kicks_in_the_air() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	driver.world.fighters[0].x = -10500
	await _tap(driver, KEY_UP, 3, started)
	await _tap(driver, KEY_Z, 1, started)
	assert_eq(started, PackedStringArray(["ranger_air_z"]), "↑Z: %s" % [started])
	assert_false(driver.world.fighters[0].is_grounded())


func test_zzz_up_z_from_the_keyboard_plays_the_upper_kick() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	await _tap(driver, KEY_Z, 8, started)
	await _tap(driver, KEY_Z, 8, started)
	await _tap(driver, KEY_Z, 4, started)
	_key(KEY_UP, true)
	await get_tree().process_frame
	driver.step_once()
	_collect_starts(driver.world, started)
	await _tap(driver, KEY_Z, 10, started)
	_key(KEY_UP, false)
	await get_tree().process_frame
	var lifted: int = 0
	for _i: int in 20:
		driver.step_once()
		_collect_starts(driver.world, started)
		lifted = maxi(lifted, driver.world.fighters[1].y)
	assert_eq(started, PackedStringArray(["ranger_z1", "ranger_z2", "ranger_z3", "ranger_z_up"]), "ZZZ↑Z: %s" % [started])
	assert_gt(lifted, 600, "the dummy is launched")


func test_kicking_the_phoru_from_the_keyboard_damages_it() -> void:
	var driver: SimDriver = _driver(&"arena")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	var world: SimWorld = driver.world
	var phoru: SimFighter = world.fighters[2]
	world.fighters[0].facing = SimFighter.LEFT
	phoru.x = world.fighters[0].x - 700
	var hp: int = phoru.hp
	await _tap(driver, KEY_Z, 10, started)
	assert_eq(started, PackedStringArray(["ranger_z1"]))
	assert_lt(phoru.hp, hp, "the kick lands on the monster")


func test_a_kick_from_the_keyboard_fills_the_mp_meter() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	var ranger: SimFighter = driver.world.fighters[0]
	driver.world.fighters[1].x = ranger.x + 700
	await _tap(driver, KEY_Z, 12, started)
	assert_eq(started, PackedStringArray(["ranger_z1"]))
	assert_gte(ranger.mp_points(), driver.world.characters[0].mp_on_hit, "MP after a landed kick")


func test_rail_stinger_from_the_keyboard_skill_key() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	driver.world.fighters[0].mp = 100 * SimFighter.MP_UNIT
	await _tap(driver, KEY_A, 2, started)
	assert_eq(started, PackedStringArray(["ranger_rail_stinger"]), "physical A (Q on AZERTY) is skill 1")
	assert_lt(driver.world.fighters[0].mp_points(), 10, "100 MP spent")


func test_breaking_the_dungeon_door_with_physical_z() -> void:
	var driver: SimDriver = _driver(&"dungeon")
	await get_tree().process_frame
	var world: SimWorld = driver.world
	var door: SimFighter = world.door_fighter()
	world.fighters[0].x = door.x - 800
	world.fighters[0].facing = SimFighter.RIGHT
	var started: PackedStringArray = PackedStringArray()
	await _tap(driver, KEY_Z, 30, started)
	assert_eq(door.hp, world.characters[door.character].max_hp, "locked while monsters stand")
	for f: SimFighter in world.fighters:
		if world.is_monster(f):
			f.hp = 0
			SimCombat._die(world, f, world.characters[f.character])
	var broke: bool = false
	var exited: bool = false
	for _i: int in 40:
		await _tap(driver, KEY_Z, 10, started)
		for event: SimEvent in world.events:
			broke = broke or event.type == &"door_break"
		if world.door_broken():
			break
	assert_true(world.door_broken(), "physical Z kicks it down")
	for _i: int in (world.characters[door.character] as DoorData).break_delay_ticks + 2:
		driver.step_once()
		for event: SimEvent in world.events:
			exited = exited or event.type == &"stage_exit"
	assert_true(exited, "then the stage ends")
	SimDriver.setup_override = &""


func test_assault_kick_from_the_keyboard_skill_key() -> void:
	var driver: SimDriver = _driver(&"training")
	await get_tree().process_frame
	var started: PackedStringArray = PackedStringArray()
	driver.world.fighters[0].mp = 70 * SimFighter.MP_UNIT
	await _tap(driver, KEY_S, 40, started)
	assert_eq(started, PackedStringArray(["ranger_assault_kick", "ranger_assault_kick_rise", "ranger_assault_kick_wave"]), "physical S is skill 2")
