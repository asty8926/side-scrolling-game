extends GutTest
## M1 step 6 polish: sparks per hit type, knockdown / down / death / respawn
## FX, the enemy HP bar and the F5 KD gauge. All view-only.


func _hit_event(world: SimWorld, move_id: StringName, hit_type: int, on_down: bool = false) -> SimEvent:
	var event: SimEvent = SimEvent.new(world.tick, &"hit", world.fighters[0].id, world.fighters[1].id, move_id)
	event.damage = 10
	event.hit_type = hit_type
	event.on_down = on_down
	return event


func test_each_hit_type_has_its_own_spark_style() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var kick: CombatFx.SparkStyle = CombatFx.spark_style(_hit_event(world, &"ranger_z1", MoveData.HitType.NORMAL))
	var arrow: CombatFx.SparkStyle = CombatFx.spark_style(_hit_event(world, &"ranger_x1", MoveData.HitType.NORMAL))
	var knock: CombatFx.SparkStyle = CombatFx.spark_style(_hit_event(world, &"ranger_z4", MoveData.HitType.KNOCKDOWN))
	var launch: CombatFx.SparkStyle = CombatFx.spark_style(_hit_event(world, &"ranger_dash_zz", MoveData.HitType.LAUNCH))
	var otg: CombatFx.SparkStyle = CombatFx.spark_style(_hit_event(world, &"ranger_z1", MoveData.HitType.NORMAL, true))
	assert_eq([kick.kind, arrow.kind, knock.kind, launch.kind, otg.kind], [&"normal", &"normal", &"knockdown", &"launch", &"down"])
	assert_ne(kick.color, arrow.color, "kicks gold, arrows blue")
	assert_gt(knock.size, kick.size, "a knockdown hit bursts bigger")
	assert_gt(launch.up, 0.5, "launch sparks shoot upward")
	assert_lt(otg.size, kick.size, "a hit on a downed target is muted")


func test_the_sim_tags_hit_events_with_the_hit_type_and_down_state() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var dummy: SimFighter = world.fighters[1]
	var moves: MoveSet = world.characters[0].moveset
	var z4: MoveData = moves.moves[moves.index_of(&"ranger_z4")]
	var contact: SimCombat.PendingHit = SimCombat.PendingHit.new()
	contact.attacker = world.fighters[0]
	contact.dir = 1
	contact.target = dummy
	contact.move = z4
	world.pending_hits.append(contact)
	SimCombat.apply_hits(world)
	assert_eq(world.events[0].hit_type, MoveData.HitType.KNOCKDOWN)
	assert_false(world.events[0].on_down)
	world.events.clear()
	world.pending_hits.append(contact)
	SimCombat.apply_hits(world)
	assert_true(world.events[0].on_down, "the second hit lands on a downed target")


func test_knockdown_death_and_respawn_events_spawn_fx() -> void:
	var world: SimWorld = SimSetup.create(&"training", 1)
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	var id: int = world.fighters[1].id
	for type: StringName in [&"knockdown", &"down", &"death", &"respawn"]:
		world.events.clear()
		world.events.append(SimEvent.new(world.tick, type, id))
		var before: int = fx.active_count()
		fx.present(world)
		assert_gt(fx.active_count(), before, "%s spawns an effect" % type)
	world.events.clear()
	world.events.append(_hit_event(world, &"ranger_z4", MoveData.HitType.KNOCKDOWN))
	fx.present(world)
	assert_not_null(fx.find_child("KnockdownFlash", false, false), "a knockdown hit flashes")


func test_the_enemy_hp_bar_shows_the_monster_the_player_hits() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"arena"
	driver.paused = true
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var hud: TrainingHud = TrainingHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await wait_physics_frames(1)
	var panel: ColorRect = hud.get_node("EnemyPanel") as ColorRect
	assert_false(panel.visible, "hidden before any exchange")
	var world: SimWorld = driver.world
	var phoru: SimFighter = world.fighters[2]
	world.fighters[0].facing = SimFighter.LEFT
	phoru.x = world.fighters[0].x - 700
	world.step([InputFrame.from_held(0, 0, InputFrame.Z)] as Array[InputFrame])
	driver.ticked.emit(world.tick)
	for _i: int in 10:
		driver.step_once()
	assert_true(panel.visible, "shown after the kick lands")
	var label: Label = hud.get_node("EnemyPanel/EnemyLabel") as Label
	assert_string_contains(label.text, "Phoru")
	assert_string_contains(label.text, "/ 4000")
	world.fighters[0].x = 9000  # out of the Phoru's aggro range: no more exchanges
	for _i: int in TrainingHud.ENEMY_BAR_TICKS + 10:
		driver.step_once()
		if not panel.visible:
			break
	assert_false(panel.visible, "fades out after a few seconds without hits")


func test_f5_toggles_the_kd_gauges_and_they_read_the_sim() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var view: KdGaugeView = KdGaugeView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	assert_false(view.visible, "off by default")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F5
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await get_tree().process_frame
	assert_true(view.visible, "F5 shows the gauges")
	var key_up: InputEventKey = InputEventKey.new()
	key_up.physical_keycode = KEY_F5
	key_up.pressed = false
	Input.parse_input_event(key_up)
	Input.flush_buffered_events()
	var dummy: SimFighter = driver.world.fighters[1]
	dummy.kd = 65
	view.refresh(driver.world)
	assert_eq(view.gauge_count(), 2)
	assert_almost_eq(KdGaugeView.fill_ratio(driver.world, dummy), 0.5, 0.01)
	assert_eq(view.gauge_label(1).text, "KD 65 / 130")
	dummy.kd = 140
	assert_string_contains(KdGaugeView.caption(driver.world, dummy), "NEXT HIT DOWN")
	dummy.down_state = SimFighter.DOWN_LYING
	assert_eq(KdGaugeView.caption(driver.world, dummy), "DOWN")
	dummy.down_state = SimFighter.STANDING
	dummy.kd = 0
	dummy.kd_bonus = 44
	dummy.kd_bonus_ticks = 1800
	assert_string_contains(KdGaugeView.caption(driver.world, dummy), "(+44 launch)")
