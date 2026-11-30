extends GutTest
## TrainingHud is view-only chrome on top of the existing hint / rec labels.


func test_the_hud_titles_the_room_and_adds_a_player_bar() -> void:
	var hud: TrainingHud = TrainingHud.new()
	var title: Label = Label.new()
	title.name = "Title"
	title.text = "side-scrolling-game M0 - test room"
	hud.add_child(title)
	add_child_autofree(hud)
	await wait_physics_frames(1)
	assert_eq(title.text, "Training Room")
	assert_not_null(hud.get_node_or_null("PlayerPanel"), "a player HP plate is added")
	assert_not_null(hud.get_node_or_null("PlayerPanel/HpBack/HpFill"))
	var combo: Label = hud.get_node_or_null("ComboLabel") as Label
	assert_not_null(combo)
	assert_eq(combo.visible, false, "combo stays hidden at zero")


func test_the_combo_label_follows_the_dummy_and_clears_on_reset() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var hud: TrainingHud = TrainingHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await wait_physics_frames(1)
	var combo: Label = hud.get_node("ComboLabel") as Label
	assert_not_null(combo)
	assert_eq(combo.visible, false, "combo stays hidden before any hit")
	var dummy: SimFighter = driver.world.fighters[1]
	var previous: int = 0
	for i: int in 48:
		var held: int = InputFrame.Z if i % 6 == 0 else 0
		driver.world.step([InputFrame.from_held(0, previous, held)] as Array[InputFrame])
		previous = held
		if dummy.combo >= 2:
			break
	assert_gte(dummy.combo, 2, "two kicks landed on the dummy")
	assert_eq(driver.world.fighters[0].combo, 0, "the player did not receive the hits")
	hud._refresh()
	assert_true(combo.visible, "the HUD shows the dummy's combo")
	assert_eq(combo.text, "COMBO  %d" % dummy.combo)
	driver.world.reset_dummies()
	hud._refresh()
	assert_eq(dummy.combo, 0)
	assert_eq(combo.visible, false, "resetting the dummy hides the combo")



func test_the_hud_shows_mp_and_a_ko_banner() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var hud: TrainingHud = TrainingHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await wait_physics_frames(1)
	var ranger: SimFighter = driver.world.fighters[0]
	ranger.mp = 150 * SimFighter.MP_UNIT
	driver.step_once()
	var mp_label: Label = hud.get_node("PlayerPanel/MpLabel") as Label
	assert_string_contains(mp_label.text, "MP  150 / 300")
	var fill: ColorRect = hud.get_node("PlayerPanel/MpBack/MpFill") as ColorRect
	assert_almost_eq(fill.size.x, 150.0, 1.0)
	var ko: Label = hud.get_node("KoLabel") as Label
	assert_false(ko.visible)
	ranger.hp = 0
	ranger.down_state = SimFighter.DEAD
	ranger.down_ticks = 120
	driver.step_once()
	assert_true(ko.visible)
	assert_string_contains(ko.text, "KO")


func test_the_skill_slot_shows_cost_cooldown_and_flashes_when_denied() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	await wait_physics_frames(1)
	var hud: TrainingHud = TrainingHud.new()
	hud.driver = driver
	add_child_autofree(hud)
	await wait_physics_frames(1)
	var ranger: SimFighter = driver.world.fighters[0]
	driver.step_once()
	var slot: Label = hud.get_node("PlayerPanel/SkillLabel") as Label
	assert_eq(slot.text, "[A]  Rail Stinger  100 MP")
	assert_eq(slot.get_theme_color("font_color"), Color(0.55, 0.58, 0.64), "greyed out without MP")
	ranger.mp = 300 * SimFighter.MP_UNIT
	driver.step_once()
	assert_eq(slot.get_theme_color("font_color"), Color(0.98, 0.88, 0.45), "lit when ready")
	ranger.set_skill_cooldown(0, 210)
	driver.step_once()
	assert_string_contains(slot.text, "3.5 s")
	driver.world.emit_event(&"skill_denied", ranger.id, 0, &"ranger_rail_stinger")
	hud.call("_refresh")
	assert_eq(slot.get_theme_color("font_color"), Color(1.0, 0.36, 0.30), "denied flash")
