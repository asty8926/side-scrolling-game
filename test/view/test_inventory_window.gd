extends GutTest
## Inventory window: equip, unequip, and persist on the character slot.

const ROOT: String = "user://test_inventory_window"


func before_each() -> void:
	SaveSlots.dir = ROOT
	SaveSlots.legacy_path = ROOT + "/legacy.cfg"
	SaveSlots.migrated_flag = ROOT + "/.migrated_v1"
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	SimSetup.reset_gear_bonus()
	_wipe()


func after_each() -> void:
	_wipe()
	SaveSlots.reset_paths()
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	SimSetup.reset_gear_bonus()
	for action: StringName in [&"up", &"down", &"left", &"right", &"attack_z", &"attack_x"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _wipe() -> void:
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


func _view() -> InventoryWindow:
	var view: InventoryWindow = InventoryWindow.new()
	view.swallow_input = false
	add_child_autofree(view)
	view.open()
	return view


func _press(view: InventoryWindow, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	view._unhandled_input(event)


func _make_save() -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.items[GearBook.PINE_BOW] = 1
	save.items[GearBook.FOREST_VEST] = 1
	assert_eq(save.save_to(SaveSlots.path_for(0)), OK)
	CharacterSelectView.chosen_path = SaveSlots.path_for(0)
	SaveGame.default_path = SaveSlots.path_for(0)


func test_equip_writes_the_weapon_slot() -> void:
	_make_save()
	var view: InventoryWindow = _view()
	assert_true(view.visible)
	# Bag is sorted by id: forest_vest, pine_bow.
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_eq(view._save.equipped_weapon, GearBook.PINE_BOW)
	var loaded: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(loaded.equipped_weapon, GearBook.PINE_BOW)
	assert_eq(SimSetup.bonus_attack, 12)


func test_unequip_clears_the_selected_slot() -> void:
	_make_save()
	var view: InventoryWindow = _view()
	_press(view, &"down")
	_press(view, &"attack_z")
	_press(view, &"left")
	_press(view, &"attack_x")
	assert_eq(view._save.equipped_weapon, &"")
	assert_eq(SimSetup.bonus_attack, 0)
	var loaded: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(loaded.equipped_weapon, &"")


func test_a_recoverable_tmp_save_still_fills_the_bag() -> void:
	_make_save()
	var path: String = SaveSlots.path_for(0)
	assert_eq(DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".tmp")), OK)
	var view: InventoryWindow = _view()
	assert_true(view._bag.has(GearBook.PINE_BOW))
	assert_eq(view._path, path)


func test_opening_the_inventory_releases_pause_menu_focus() -> void:
	var pause: PauseMenu = PauseMenu.new()
	add_child_autofree(pause)
	await get_tree().process_frame
	pause.open()
	assert_true(pause.is_open())
	var resume: Button = pause._resume_button
	assert_not_null(resume)
	assert_true(resume.has_focus())
	var view: InventoryWindow = InventoryWindow.new()
	view.swallow_input = false
	view.pause_menu = pause
	add_child_autofree(view)
	view.open()
	assert_true(view.is_open())
	assert_false(resume.has_focus(), "Enter must not activate Resume under the inventory")
	view.close()
	assert_true(resume.has_focus(), "focus returns to Resume when pause stays open")


func test_equipping_applies_the_bonus_to_the_live_world() -> void:
	_make_save()
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"training"
	add_child_autofree(driver)
	await get_tree().process_frame
	var original: CharacterData = load("res://data/characters/ranger.tres") as CharacterData
	assert_eq(driver.world.characters[0].attack, original.attack)
	var view: InventoryWindow = InventoryWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	view.open()
	# Bag is sorted by id: forest_vest, pine_bow.
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_eq(view._save.equipped_weapon, GearBook.PINE_BOW)
	assert_eq(SimSetup.bonus_attack, 12)
	assert_eq(driver.world.characters[0].attack, original.attack + 12)


func test_equipment_cannot_change_while_recording() -> void:
	_make_save()
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"training"
	var recorder: ReplayRecorder = ReplayRecorder.new()
	driver.add_child(recorder)
	add_child_autofree(driver)
	await get_tree().process_frame
	recorder.start()
	var view: InventoryWindow = InventoryWindow.new()
	view.swallow_input = false
	view.driver = driver
	add_child_autofree(view)
	view.open()
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_eq(view._save.equipped_weapon, &"")
	assert_string_contains(view._error.text, "recording")
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).equipped_weapon, &"")
	recorder.abort()


func test_equipping_keeps_a_later_skill_edit() -> void:
	_make_save()
	var path: String = SaveSlots.path_for(0)
	var view: InventoryWindow = _view()
	var latest: SaveGame = SaveGame.load_from(path)
	latest.skill_slots = SkillBook.default_slots(latest.level)
	latest.skill_slots[0] = SkillBook.ASSAULT_KICK
	assert_eq(latest.save_to(path), OK)
	_press(view, &"down")
	_press(view, &"attack_z")
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_eq(loaded.equipped_weapon, GearBook.PINE_BOW)
	assert_eq(loaded.skill_slots[0], SkillBook.ASSAULT_KICK)


func test_character_select_does_not_force_show_the_inventory() -> void:
	var inventory: InventoryWindow = InventoryWindow.new()
	inventory.swallow_input = false
	var select: CharacterSelectView = CharacterSelectView.new()
	select.swallow_input = false
	var root: Node = Node.new()
	add_child_autofree(root)
	root.add_child(select)
	root.add_child(inventory)
	await get_tree().process_frame
	assert_false(inventory.is_open())
	select.open()
	select._set_chrome_visible(true)
	assert_false(inventory.is_open())
	assert_false(inventory.visible)


func test_a_failed_save_does_not_show_the_new_item() -> void:
	_make_save()
	var view: InventoryWindow = _view()
	var path: String = SaveSlots.path_for(0)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[save]\nversion=9999\n")
	file.close()
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_eq(view._save.equipped_weapon, &"")
	assert_string_contains(view._error.text, "Could not save")
	assert_eq(SimSetup.bonus_attack, 0)
