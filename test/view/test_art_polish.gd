extends GutTest
## Placeholder art polish: monsters get ears and eyes; projectiles look like
## what fired them (plain arrow, glowing skill arrow with a trail, a stone).


func _step_until_projectile(world: SimWorld, held_first: int, limit: int) -> SimProjectile:
	var previous: int = 0
	for i: int in limit:
		var held: int = held_first if i == 0 else 0
		world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		if not world.projectiles.is_empty():
			return world.projectiles[0]
	return null


func test_monsters_get_ears_and_eyes() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"arena"
	driver.paused = true
	add_child_autofree(driver)
	var view: MonsterView = MonsterView.new()
	view.driver = driver
	view.fighter_index = 2
	add_child_autofree(view)
	await get_tree().process_frame
	for part: String in ["EarLeft", "EarRight", "EyeLeft", "EyeRight"]:
		assert_not_null(view.get_node_or_null("Body/%s" % part), part)


func test_a_plain_arrow_a_skill_arrow_and_a_stone_look_different() -> void:
	var world: SimWorld = SimSetup.create(&"test_room", 1)
	var arrow: SimProjectile = _step_until_projectile(world, InputFrame.X, 30)
	assert_not_null(arrow)
	assert_eq(ProjectileView.style_of(world, arrow), &"arrow")

	world = SimSetup.create(&"test_room", 1)
	world.fighters[0].mp = 100 * SimFighter.MP_UNIT
	var rail: SimProjectile = _step_until_projectile(world, InputFrame.SKILL_1, 30)
	assert_not_null(rail)
	assert_eq(ProjectileView.style_of(world, rail), &"skill")

	world = SimSetup.create(&"test_room", 1)
	SimSetup.add_monster_at(world, "res://data/characters/slinger_phoru.tres", world.room.spawn_x + 4500)
	var stone: SimProjectile = _step_until_projectile(world, 0, 120)
	assert_not_null(stone)
	assert_eq(ProjectileView.style_of(world, stone), &"stone")


func test_the_view_draws_the_skill_arrow_with_a_trail() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"test_room"
	driver.paused = true
	add_child_autofree(driver)
	var view: ProjectileView = ProjectileView.new()
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	driver.world.fighters[0].mp = 100 * SimFighter.MP_UNIT
	driver.world.step([InputFrame.from_held(0, 0, InputFrame.SKILL_1)] as Array[InputFrame])
	for _i: int in 14:
		driver.step_once()
		if view.drawn_count() > 0:
			break
	assert_eq(view.drawn_count(), 1)
	var styles: Dictionary[int, StringName] = view.styles()
	assert_eq(styles.values(), [&"skill"])
	var mesh: Node = view.get_child(view.get_child_count() - 1)
	assert_not_null(mesh.get_node_or_null("Trail"))
