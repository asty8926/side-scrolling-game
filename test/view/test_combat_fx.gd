extends GutTest
## CombatFx and FighterView hit / dash presentation is view-only.


func _training_world() -> SimWorld:
	var world: SimWorld = SimSetup.create(&"training", 1)
	assert_not_null(world, "training setup loads")
	return world


func test_a_hit_event_spawns_a_damage_number_and_sparks() -> void:
	var world: SimWorld = _training_world()
	var target: SimFighter = world.fighters[1]
	var event: SimEvent = SimEvent.new(world.tick, &"hit", world.fighters[0].id, target.id, &"ranger_z2")
	event.damage = 42
	world.events.append(event)
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	fx.present(world)
	assert_gt(fx.active_count(), 8, "sparks plus a damage number")
	var labels: Array[Label3D] = fx.damage_labels()
	assert_eq(labels.size(), 1, "one floating number per hit")
	assert_eq(labels[0].text, "42")


func test_a_dash_event_spawns_dust_at_the_fighters_feet() -> void:
	var world: SimWorld = _training_world()
	world.events.append(SimEvent.new(world.tick, &"dash", world.fighters[0].id))
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	fx.present(world)
	assert_eq(fx.active_count(), CombatFx.DUST_DIRS.size(), "one puff per dust direction")
	assert_eq(fx.damage_labels().size(), 0, "dash dust is not a damage number")


func test_the_dash_trail_is_hidden_by_default() -> void:
	var world: SimWorld = _training_world()
	world.fighters[0].dash_dir = SimFighter.RIGHT
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	assert_false(fx.show_dash_trail, "the trail waits for a future speed pickup")
	for i: int in 6:
		fx.present(world)
	assert_eq(fx.active_count(), 0, "no ghosts while the flag is off")


func test_an_enabled_trail_follows_a_running_fighter_in_white() -> void:
	var world: SimWorld = _training_world()
	world.fighters[0].dash_dir = SimFighter.RIGHT
	var fx: CombatFx = CombatFx.new()
	fx.show_dash_trail = true
	add_child_autofree(fx)
	assert_gt(fx.dash_trail_color.b, 0.9)
	assert_gt(fx.dash_trail_color.r, 0.85, "whitish, not blue")
	assert_almost_eq(fx.dash_trail_color.a, 0.35, 0.001, "same transparency as before")
	fx.present(world)
	var after_first: int = fx.active_count()
	fx.present(world)
	assert_gt(fx.active_count(), after_first, "a ghost is spawned on even trailing ticks")
	var ghosts: int = 0
	for child: Node in fx.get_children():
		var ghost: MeshInstance3D = child as MeshInstance3D
		if ghost == null or not (ghost.mesh is CapsuleMesh):
			continue
		ghosts += 1
		var material: StandardMaterial3D = ghost.mesh.surface_get_material(0) as StandardMaterial3D
		assert_not_null(material, "the ghost has a material")
		assert_true(material.albedo_color.is_equal_approx(fx.dash_trail_color), "the spawned ghost uses the whitish trail color, got %s" % [material.albedo_color])
	assert_gt(ghosts, 0, "a ghost capsule was spawned")


func test_notify_hit_flashes_the_fighter_and_then_fades() -> void:
	var view: FighterView = FighterView.new()
	add_child_autofree(view)
	# _ready builds the placeholder even without a driver.
	await wait_physics_frames(1)
	assert_eq(view.flash_amount(), 0.0)
	view.notify_hit()
	assert_almost_eq(view.flash_amount(), 1.0, 0.0001)
	view._update_feel(0.05)
	assert_lt(view.flash_amount(), 1.0, "the flash decays over time")
	assert_gt(view.flash_amount(), 0.0, "the flash is still visible after a short moment")
	assert_not_null(view.get_node_or_null("GroundShadow"), "fighters get a ground blob")
	var body: Node3D = view.get_node("Body") as Node3D
	assert_not_null(body)
	assert_gt(absf(body.rotation.z), 0.01, "the body flinches on hit")


func test_a_finishing_blow_uses_a_larger_number_and_starts_view_slow() -> void:
	var world: SimWorld = _training_world()
	var target: SimFighter = world.fighters[1]
	target.hp = 0
	var event: SimEvent = SimEvent.new(world.tick, &"hit", world.fighters[0].id, target.id, &"ranger_z4")
	event.damage = 88
	event.finishing = true
	world.events.append(event)
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	fx.present(world)
	var labels: Array[Label3D] = fx.damage_labels()
	assert_eq(labels.size(), 1)
	assert_eq(labels[0].text, "88")
	assert_eq(labels[0].font_size, 92)
	assert_gt(fx.slow_left(), 0.0)
	assert_eq(Engine.time_scale, 1.0, "the sim clock is not slowed")


func test_a_normal_hit_keeps_the_usual_number_and_does_not_slow() -> void:
	var world: SimWorld = _training_world()
	var target: SimFighter = world.fighters[1]
	target.hp = 4000
	var event: SimEvent = SimEvent.new(world.tick, &"hit", world.fighters[0].id, target.id, &"ranger_z2")
	event.damage = 42
	world.events.append(event)
	var fx: CombatFx = CombatFx.new()
	add_child_autofree(fx)
	fx.present(world)
	assert_eq(fx.damage_labels()[0].font_size, 64)
	assert_eq(fx.slow_left(), 0.0)


func test_a_boss_death_pulses_the_camera_and_a_stronger_ring() -> void:
	var world: SimWorld = SimSetup.create(&"dungeon_3", 1)
	assert_not_null(world)
	var king: SimFighter = null
	for fighter: SimFighter in world.fighters:
		if world.characters[fighter.character].id == &"phoru_king":
			king = fighter
			break
	assert_not_null(king)
	king.hp = 0
	world.events.append(SimEvent.new(world.tick, &"death", king.id))
	var camera: SideCamera = SideCamera.new()
	camera.params = CameraParams.new()
	add_child_autofree(camera)
	var fx: CombatFx = CombatFx.new()
	fx.camera = camera
	add_child_autofree(fx)
	fx.present(world)
	assert_gt(camera.shake_amount(), camera.params.shake_amplitude)
	assert_lt(camera.zoom_amount(), 1.0)
	assert_gt(fx.slow_left(), 0.2)
	assert_eq(Engine.time_scale, 1.0)


func test_hitstop_start_punches_the_camera_without_changing_sim_hitstop() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var camera: SideCamera = SideCamera.new()
	camera.params = CameraParams.new()
	camera.driver = driver
	add_child_autofree(camera)
	driver.world.fighters[0].hitstop = 0
	camera._on_sim_ticked(driver.world.tick)
	assert_eq(camera.shake_amount(), 0.0, "no punch while hit-stop is already 0")
	driver.world.fighters[0].hitstop = 8
	camera._on_sim_ticked(driver.world.tick)
	assert_eq(driver.world.fighters[0].hitstop, 8, "the sim hit-stop value is unchanged")
	assert_gt(camera.shake_amount(), 0.0)
	assert_lt(camera.zoom_amount(), 1.0)
	assert_lt(camera.shake_amount(), SideCamera.FINISH_SHAKE, "hit-stop punch is weaker than a finishing blow")
	assert_eq(Engine.time_scale, 1.0)



func test_only_the_lethal_hit_of_a_tick_is_a_finishing_blow() -> void:
	var world: SimWorld = _training_world()
	var dummy: SimFighter = world.fighters[1]
	var ranger: SimFighter = world.fighters[0]
	var moves: MoveSet = world.characters[ranger.character].moveset
	var move: MoveData = moves.moves[moves.index_of(&"ranger_z2")]
	var per_hit: int = world.characters[ranger.character].attack * move.damage_percent / 100
	assert_gt(per_hit, 0)
	dummy.hp = per_hit + per_hit / 2
	for _i: int in 2:
		var contact: SimCombat.PendingHit = SimCombat.PendingHit.new()
		contact.attacker = ranger
		contact.dir = 1
		contact.target = dummy
		contact.move = move
		world.pending_hits.append(contact)
	SimCombat.apply_hits(world)
	var flags: Array[bool] = []
	for event: SimEvent in world.events:
		if event.type == &"hit":
			flags.append(event.finishing)
	assert_eq(flags, [false, true], "the first contact is not lethal; the second is")
	assert_eq(dummy.hp, 0)


func test_a_stronger_camera_pulse_is_kept_over_a_weaker_one() -> void:
	var camera: SideCamera = SideCamera.new()
	camera.params = CameraParams.new()
	add_child_autofree(camera)
	camera.pulse_impact(&"finish")
	assert_eq(camera.shake_amount(), SideCamera.FINISH_SHAKE)
	assert_almost_eq(camera.zoom_amount(), SideCamera.FINISH_ZOOM, 0.0001)
	camera.pulse_impact(&"hitstop")
	assert_eq(camera.shake_amount(), SideCamera.FINISH_SHAKE, "hit-stop does not replace a stronger shake")
	assert_almost_eq(camera.zoom_amount(), SideCamera.FINISH_ZOOM, 0.0001, "or a stronger zoom")



func test_a_later_pulse_can_start_once_the_previous_one_has_eased() -> void:
	var camera: SideCamera = SideCamera.new()
	camera.params = CameraParams.new()
	add_child_autofree(camera)
	camera.pulse_impact(&"finish")
	camera._process(0.20)
	assert_gt(camera.zoom_amount(), 0.98, "the finish punch has almost eased out")
	camera.pulse_impact(&"hitstop")
	assert_almost_eq(camera.zoom_amount(), SideCamera.HITSTOP_ZOOM, 0.0001, "a still-visible later punch can start")
	camera.pulse_impact(&"finish")
	assert_almost_eq(camera.zoom_amount(), SideCamera.FINISH_ZOOM, 0.0001)
