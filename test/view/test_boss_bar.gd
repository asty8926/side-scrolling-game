extends GutTest
## The boss HP gauge: stacked layers with an "x N" count, only while a boss lives.


func _driver(setup: StringName) -> SimDriver:
	var driver: SimDriver = SimDriver.new()
	driver.setup = setup
	driver.paused = true
	driver.reload_on_change = false
	add_child_autofree(driver)
	return driver


func _bar(driver: SimDriver) -> BossBar:
	var bar: BossBar = BossBar.new()
	bar.driver = driver
	add_child_autofree(bar)
	return bar


func test_layers_split_the_hp() -> void:
	assert_eq(BossBar.layers_left(30000), 10, "the King starts with 10 layers")
	assert_eq(BossBar.layers_left(29999), 10)
	assert_eq(BossBar.layers_left(27000), 9)
	assert_eq(BossBar.layers_left(1), 1)
	assert_eq(BossBar.layers_left(0), 0)
	assert_almost_eq(BossBar.top_fill(28500), 0.5, 0.001)
	assert_eq(BossBar.top_fill(27000), 1.0)
	assert_ne(BossBar.layer_color(2), BossBar.layer_color(1), "neighboring layers differ")


func test_hidden_without_a_boss() -> void:
	var bar: BossBar = _bar(_driver(&"dungeon"))
	await get_tree().process_frame
	assert_false(bar.visible)


func test_the_boss_room_shows_the_king_and_counts_down() -> void:
	var driver: SimDriver = _driver(&"dungeon_3")
	var bar: BossBar = _bar(driver)
	await get_tree().process_frame
	assert_true(bar.visible)
	var king: SimFighter = bar.boss()
	assert_eq(driver.world.characters[king.character].id, &"phoru_king")
	assert_eq(bar.count_text(), "x10")
	king.hp -= 4000
	driver.step_once()
	assert_eq(bar.count_text(), "x9")
	king.hp = 0
	SimCombat._die(driver.world, king, driver.world.characters[king.character])
	driver.step_once()
	assert_false(bar.visible, "gone once the boss is down")
