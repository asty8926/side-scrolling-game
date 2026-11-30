extends GutTest
## FighterView shows the knockdown state (view only): lean onto the back while
## down, stand back up, blink while invulnerable, and say why in the readout.


func _view() -> FighterView:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var view: FighterView = FighterView.new()
	view.driver = driver
	view.fighter_index = 1
	add_child_autofree(view)
	return view


func _knock_down(view: FighterView) -> SimFighter:
	var dummy: SimFighter = view.driver.world.fighters[1]
	var move: MoveData = MoveData.new()
	move.id = &"test_kd"
	move.hit_type = MoveData.HitType.KNOCKDOWN
	SimCombat._take_hit(view.driver.world, 1, dummy, move, 10)
	return dummy


func test_a_knocked_down_fighter_lies_on_its_back_then_stands() -> void:
	var view: FighterView = _view()
	await get_tree().process_frame
	var dummy: SimFighter = _knock_down(view)
	view.driver.step_once()
	view._update_feel(0.5)
	assert_almost_eq(view.tilt_amount(), 1.0, 0.001, "lying flat")
	var body: Node3D = view.get_node("Body") as Node3D
	var capsule: CapsuleMesh = (body.get_node("Capsule") as MeshInstance3D).mesh as CapsuleMesh
	assert_almost_eq(body.position.y, capsule.radius, 0.001, "lifted by a radius so the capsule rests on the floor")
	dummy.down_state = SimFighter.STANDING
	view.driver.step_once()
	view._update_feel(0.2)
	assert_lt(view.tilt_amount(), 1.0, "standing back up")
	view._update_feel(1.0)
	assert_almost_eq(view.tilt_amount(), 0.0, 0.001, "upright")
	assert_almost_eq(body.position.y, 0.0, 0.001, "feet back on the floor")


func test_an_invulnerable_fighter_blinks() -> void:
	var view: FighterView = _view()
	await get_tree().process_frame
	var dummy: SimFighter = view.driver.world.fighters[1]
	dummy.invuln_ticks = 30
	view.driver.step_once()
	var hidden: bool = false
	for _i: int in 10:
		view._update_feel(0.03)
		hidden = hidden or not (view.get_node("Body") as Node3D).visible
	assert_true(hidden, "the body blinks while hits pass through")


func test_the_readout_shows_the_kd_limit_and_the_down_timer() -> void:
	var view: FighterView = _view()
	await get_tree().process_frame
	var dummy: SimFighter = _knock_down(view)
	var text: String = FighterView.readout_text(dummy, 130)
	assert_string_contains(text, "KD 0 / 130")
	assert_string_contains(text, "DOWN %d" % dummy.down_ticks)
	dummy.down_state = SimFighter.GETTING_UP
	assert_string_contains(FighterView.readout_text(dummy, 130), "GETTING UP")


func test_a_half_tilted_capsule_still_touches_the_floor() -> void:
	var view: FighterView = _view()
	await get_tree().process_frame
	_knock_down(view)
	view.driver.step_once()
	view._tilt = 0.5
	view._flinch = 0.0
	view._update_feel(0.0)
	var body: Node3D = view.get_node("Body") as Node3D
	var radius: float = ((body.get_node("Capsule") as MeshInstance3D).mesh as CapsuleMesh).radius
	var angle: float = body.rotation.z
	assert_almost_eq(angle, PI * 0.25, 0.001)
	# Lowest point of the rotated capsule: the bottom hemisphere's center sits
	# `radius` up the body axis, so it is at radius*cos(angle) - radius + lift.
	assert_almost_eq(body.position.y + radius * cos(angle) - radius, 0.0, 0.0001, "bottom on the floor, not above it")


func test_the_floor_lift_handles_tilt_and_flinch_squash() -> void:
	var r: float = 0.3
	assert_almost_eq(FighterView.floor_lift(r, 1.8, 0.0, 1.0, 1.0), 0.0, 0.0001, "upright: none")
	assert_almost_eq(FighterView.floor_lift(r, 1.8, PI * 0.5, 1.0, 1.0), r, 0.0001, "flat: one radius")
	assert_almost_eq(FighterView.floor_lift(r, 1.8, PI * 0.25, 1.0, 1.0), r * (1.0 - cos(PI * 0.25)), 0.0001)
	# Squashed mid-tilt: sample the rotated, scaled bottom hemisphere and check
	# its lowest point sits on the floor.
	var sx: float = 1.05
	var sy: float = 0.95
	var angle: float = PI * 0.25
	var lift: float = FighterView.floor_lift(r, 1.8, angle, sx, sy)
	var lowest: float = INF
	for i: int in 721:
		var t: float = TAU * float(i) / 720.0
		var local: Vector2 = Vector2(r * sx * cos(t), r * sy + r * sy * sin(t))
		lowest = minf(lowest, local.x * sin(angle) + local.y * cos(angle) + lift)
	assert_almost_eq(lowest, 0.0, 0.0005, "the squashed capsule touches the floor")


func test_past_horizontal_the_head_end_rests_on_the_floor() -> void:
	# CodeRabbit #91: a hit while lying adds a flinch lean beyond 90 degrees,
	# so the head-end cap is the lower one.
	var r: float = 0.3
	var h: float = 1.8
	var angle: float = PI * 0.5 + 0.18
	var lift: float = FighterView.floor_lift(r, h, angle, 1.05, 0.95)
	var lowest: float = INF
	for center: float in [r, h - r]:
		for i: int in 721:
			var t: float = TAU * float(i) / 720.0
			var local: Vector2 = Vector2(r * 1.05 * cos(t), (center + r * sin(t)) * 0.95)
			lowest = minf(lowest, local.x * sin(angle) + local.y * cos(angle) + lift)
	assert_almost_eq(lowest, 0.0, 0.0005, "the lower (head) cap touches the floor")
