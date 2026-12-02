extends GutTest
## Skill window: assign, clear, and persist on the character slot.

const ROOT: String = "user://test_skill_window"
const SLOT: String = "user://test_skill_window/slot_0.cfg"


func before_each() -> void:
	SaveSlots.dir = ROOT
	SaveSlots.legacy_path = ROOT + "/legacy.cfg"
	SaveSlots.migrated_flag = ROOT + "/.migrated_v1"
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	SimSetup.reset_skill_loadout()
	_wipe()


func after_each() -> void:
	_wipe()
	SaveSlots.reset_paths()
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	SimSetup.reset_skill_loadout()
	for action: StringName in [&"up", &"down", &"left", &"right", &"attack_z", &"attack_x", &"skill_1"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _wipe() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT))
	for i: int in SaveSlots.SLOT_COUNT:
		SaveSlots.delete_slot(i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSlots.migrated_flag))
	var abs_dir: String = ProjectSettings.globalize_path(ROOT)
	if DirAccess.dir_exists_absolute(abs_dir):
		var folder: DirAccess = DirAccess.open(ROOT)
		if folder != null:
			folder.list_dir_begin()
			var entry: String = folder.get_next()
			while entry != "":
				DirAccess.remove_absolute(abs_dir + "/" + entry)
				entry = folder.get_next()
			folder.list_dir_end()
		DirAccess.remove_absolute(abs_dir)


func _view() -> SkillWindow:
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	add_child_autofree(view)
	view.open()
	return view


func _press(view: SkillWindow, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	view._unhandled_input(event)


func _make_save(level: int) -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.level = level
	save.skill_slots = SkillBook.default_slots(level)
	assert_eq(save.save_to(SaveSlots.path_for(0)), OK)
	CharacterSelectView.chosen_path = SaveSlots.path_for(0)
	SaveGame.default_path = SaveSlots.path_for(0)


func test_a_level_one_window_lists_locked_skills_and_starts_with_defaults() -> void:
	_make_save(1)
	var view: SkillWindow = _view()
	assert_true(view.visible)
	assert_eq(view._level, 1)
	assert_eq(view._slots, SkillBook.default_slots(1))
	assert_string_contains(view._skill_labels[2].text, "Lv. 5")
	assert_string_contains(view._slot_labels[0].text, "Rail Stinger")
	assert_string_contains(view._slot_labels[2].text, "—")


func test_assign_rejects_a_duplicate() -> void:
	_make_save(10)
	var view: SkillWindow = _view()
	# Skills list: 0 Rail, 1 Assault, 2 Storm, 3 Crescent. Focus starts on the list.
	_press(view, &"down")
	_press(view, &"down")
	_press(view, &"down")
	_press(view, &"left")
	_press(view, &"attack_z")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	assert_eq(view._slots[3], SkillBook.CRESCENT_KICK)
	assert_string_contains(view._error.text, "Already assigned")
	var loaded: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(loaded.skill_slots[0], SkillBook.RAIL_STINGER)
	assert_eq(SimSetup.skill_loadout[0], SkillBook.RAIL_STINGER)


func test_assign_writes_an_empty_slot() -> void:
	_make_save(1)
	var view: SkillWindow = _view()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(view._slots[0], &"")
	_press(view, &"right")
	_press(view, &"attack_z")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	var loaded: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(loaded.skill_slots[0], SkillBook.RAIL_STINGER)


func test_a_cooling_slot_cannot_be_cleared_or_reassigned() -> void:
	_make_save(1)
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	await get_tree().process_frame
	assert_false(driver.world.fighters.is_empty())
	driver.world.fighters[0].set_skill_cooldown(0, 30)
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	view.open()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	assert_string_contains(view._error.text, "cooling down")
	_press(view, &"attack_x")
	# Clear slot 1 (ready), then try to put Assault on the cooling key.
	_press(view, &"down")
	_press(view, &"attack_x")
	assert_eq(view._slots[1], &"")
	_press(view, &"up")
	_press(view, &"right")
	_press(view, &"down")
	_press(view, &"left")
	_press(view, &"attack_z")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	assert_string_contains(view._error.text, "cooling down")


func test_a_locked_skill_is_not_assigned() -> void:
	_make_save(1)
	var view: SkillWindow = _view()
	_press(view, &"down")
	_press(view, &"down")
	_press(view, &"left")
	_press(view, &"attack_z")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	assert_string_contains(view._error.text, "Unlocks at level 5")


func test_clear_empties_the_selected_slot() -> void:
	_make_save(1)
	var view: SkillWindow = _view()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(view._slots[0], &"")
	var loaded: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(loaded.skill_slots[0], &"")



func test_the_main_scene_wires_the_skill_window() -> void:
	var root: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	var window: SkillWindow = root.get_node("SkillWindow") as SkillWindow
	var driver: SimDriver = root.get_node("SimDriver") as SimDriver
	var select: CharacterSelectView = root.get_node("CharacterSelect") as CharacterSelectView
	var menu: PauseMenu = root.get_node("PauseMenu") as PauseMenu
	assert_eq(window.driver, driver)
	assert_eq(window.character_select, select)
	assert_eq(menu.skill_window, window)
	root.free()


func test_open_pauses_the_sim_and_character_select_blocks_it() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	view.open()
	assert_true(view.is_open())
	assert_true(driver.is_paused_by(&"skills"))
	view.close()
	assert_false(driver.is_paused_by(&"skills"))
	var select: CharacterSelectView = CharacterSelectView.new()
	add_child_autofree(select)
	select.visible = true
	view.character_select = select
	view.open()
	assert_false(view.is_open(), "character select stays in front")
	assert_false(driver.is_paused_by(&"skills"))


func test_the_skills_button_and_k_open_and_pause() -> void:
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	add_child_autofree(driver)
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	var menu: PauseMenu = PauseMenu.new()
	menu.driver = driver
	menu.skill_window = view
	add_child_autofree(menu)
	await get_tree().process_frame
	menu.open()
	menu.open_skill_window()
	assert_false(menu.is_open())
	assert_true(view.is_open())
	assert_true(driver.is_paused_by(&"skills"))
	view.close()
	assert_false(driver.is_paused_by(&"skills"))
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	view._unhandled_input(key)
	assert_true(view.is_open(), "K opens the window")
	assert_true(driver.is_paused_by(&"skills"))



func test_skills_cannot_change_while_recording() -> void:
	_make_save(1)
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	var recorder: ReplayRecorder = ReplayRecorder.new()
	driver.add_child(recorder)
	add_child_autofree(driver)
	await get_tree().process_frame
	recorder.start()
	assert_true(ReplayRecorder.is_active())
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	view.open()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(view._slots[0], SkillBook.RAIL_STINGER)
	assert_string_contains(view._error.text, "recording")
	recorder.abort()
	assert_false(ReplayRecorder.is_active())
	_press(view, &"attack_x")
	assert_eq(view._slots[0], &"")



func test_opening_during_recording_keeps_the_live_loadout() -> void:
	# No playable save: the window would otherwise apply default slots on open.
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	var recorder: ReplayRecorder = ReplayRecorder.new()
	driver.add_child(recorder)
	add_child_autofree(driver)
	await get_tree().process_frame
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	SaveGame.default_path = ROOT + "/absent_save.cfg"
	CharacterSelectView.chosen_path = ""
	view.open()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(SimSetup.skill_loadout[0], &"")
	view.close()
	recorder.start()
	view.open()
	assert_true(view.is_open())
	assert_eq(SimSetup.skill_loadout[0], &"", "open must not restore defaults during a recording")
	assert_eq(view._slots[0], &"")
	recorder.abort()



func test_a_skill_press_during_recording_survives_reopening_the_window() -> void:
	# Clear A, start recording, reopen the window, then press A. Playback must
	# match live: A stays empty, so Rail Stinger must not start.
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	var recorder: ReplayRecorder = ReplayRecorder.new()
	driver.add_child(recorder)
	add_child_autofree(driver)
	await get_tree().process_frame
	driver.world.fighters[0].mp = 300 * SimFighter.MP_UNIT
	var view: SkillWindow = SkillWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	SaveGame.default_path = ROOT + "/absent_save.cfg"
	CharacterSelectView.chosen_path = ""
	view.open()
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(SimSetup.skill_loadout[0], &"")
	view.close()
	recorder.start()
	view.open()
	view.close()
	assert_eq(SimSetup.skill_loadout[0], &"")
	Input.action_press(&"skill_1")
	driver.step_once()
	Input.action_release(&"skill_1")
	driver.step_once()
	var fighter: SimFighter = driver.world.fighters[0]
	var move_id: StringName = &""
	if fighter.move >= 0:
		move_id = driver.world.characters[fighter.character].moveset.moves[fighter.move].id
	assert_ne(move_id, SkillBook.RAIL_STINGER, "A must not start Rail Stinger after reopen")
	var path: String = recorder.stop_and_save()
	assert_ne(path, "", "the live session must replay")
	var replay: Replay = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Replay
	assert_not_null(replay)
	if replay != null:
		var result: ReplayRunner.Result = ReplayRunner.run(replay)
		assert_true(result.ok, "\n".join(result.problems))
		assert_eq(result.final_hash, driver.world.state_hash())
	if path != "":
		DirAccess.remove_absolute(path)



func test_the_wired_main_scene_pauses_for_skills_and_k() -> void:
	SaveGame.default_path = ROOT + "/absent_save.cfg"
	CharacterSelectView.chosen_path = ""
	var root: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	var window: SkillWindow = root.get_node("SkillWindow") as SkillWindow
	window.swallow_input = false
	var driver: SimDriver = root.get_node("SimDriver") as SimDriver
	driver.reload_on_change = false
	driver.paused = true
	var select: CharacterSelectView = root.get_node("CharacterSelect") as CharacterSelectView
	select.swallow_input = false
	var menu: PauseMenu = root.get_node("PauseMenu") as PauseMenu
	add_child_autofree(root)
	await get_tree().process_frame
	if select.visible:
		select.close()
	menu.open()
	menu.open_skill_window()
	assert_true(window.is_open(), "the Skills button opens the wired window")
	assert_true(driver.is_paused_by(&"skills"))
	window.close()
	assert_false(driver.is_paused_by(&"skills"))
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	window._unhandled_input(key)
	assert_true(window.is_open(), "K opens the wired window")
	assert_true(driver.is_paused_by(&"skills"))
	window.close()
	select.visible = true
	window.open()
	assert_false(window.is_open(), "character select in the wired scene stays in front")
	assert_false(driver.is_paused_by(&"skills"))



func test_closing_character_select_does_not_show_the_skill_window() -> void:
	SaveGame.default_path = ROOT + "/absent_save.cfg"
	var root: Node = Node.new()
	add_child_autofree(root)
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"training"
	driver.paused = true
	var window: SkillWindow = SkillWindow.new()
	window.swallow_input = false
	window.driver = driver
	var select: CharacterSelectView = CharacterSelectView.new()
	select.swallow_input = false
	select.driver = driver
	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "Hud"
	root.add_child(driver)
	root.add_child(window)
	root.add_child(select)
	root.add_child(hud)
	await get_tree().process_frame
	window.open()
	assert_true(window.is_open())
	assert_true(driver.is_paused_by(&"skills"))
	select.open()
	assert_false(window.is_open(), "character select closes the skill window")
	assert_false(hud.visible)
	assert_false(driver.is_paused_by(&"skills"))
	select.close()
	assert_false(window.is_open(), "chrome restore must not force-show the skill window")
	assert_true(hud.visible, "gameplay chrome comes back")
	assert_false(driver.is_paused_by(&"skills"))
