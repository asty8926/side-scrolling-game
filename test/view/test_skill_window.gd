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
	for action: StringName in [&"up", &"down", &"left", &"right", &"attack_z", &"attack_x"]:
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
