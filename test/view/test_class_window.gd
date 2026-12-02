extends GutTest
## Class window: pick a first job at level 15 and persist it on the slot.

const ROOT: String = "user://test_class_window"
const SLOT: String = "user://test_class_window/slot_0.cfg"


func before_each() -> void:
	SaveSlots.dir = ROOT
	SaveSlots.legacy_path = ROOT + "/legacy.cfg"
	SaveSlots.migrated_flag = ROOT + "/.migrated_v1"
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	_wipe()


func after_each() -> void:
	_wipe()
	SaveSlots.reset_paths()
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	for action: StringName in [&"up", &"down", &"attack_z", &"attack_x"]:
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


func _view() -> ClassWindow:
	var view: ClassWindow = ClassWindow.new()
	view.swallow_input = false
	view.auto_offer = false
	add_child_autofree(view)
	view.open()
	return view


func _press(view: ClassWindow, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	view._unhandled_input(event)


func _make_save(level: int, class_id: StringName = ClassBook.RANGER) -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Asty"
	save.level = level
	save.class_id = class_id
	assert_eq(save.save_to(SaveSlots.path_for(0)), OK)
	CharacterSelectView.chosen_path = SaveSlots.path_for(0)
	SaveGame.default_path = SaveSlots.path_for(0)


func test_below_level_15_the_jobs_stay_locked() -> void:
	_make_save(14)
	var view: ClassWindow = _view()
	assert_string_contains(view._body.text, "level 15")
	_press(view, &"attack_z")
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).class_id, ClassBook.RANGER)
	assert_false(view.is_open(), "Z closes the locked window")


func test_a_job_is_chosen_on_the_second_confirm() -> void:
	_make_save(15)
	var view: ClassWindow = _view()
	assert_true(view.is_open())
	assert_string_contains(view._body.text, "first job")
	assert_string_contains(view._job_labels[0].text, "Combat Ranger")
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_true(view.is_open())
	assert_string_contains(view._body.text, "Sniping Ranger")
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).class_id, ClassBook.RANGER, "first Z only asks")
	_press(view, &"attack_z")
	assert_eq(view.chosen_id(), ClassBook.SNIPING_RANGER)
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).class_id, ClassBook.SNIPING_RANGER)
	assert_string_contains(view._body.text, "You are a Sniping Ranger")


func test_x_on_the_confirm_step_goes_back_without_saving() -> void:
	_make_save(20)
	var view: ClassWindow = _view()
	_press(view, &"attack_z")
	assert_string_contains(view._body.text, "cannot be undone")
	_press(view, &"attack_x")
	assert_true(view.is_open())
	assert_string_contains(view._body.text, "first job")
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).class_id, ClassBook.RANGER)


func test_an_already_chosen_job_cannot_be_changed() -> void:
	_make_save(20, ClassBook.TRAPPING_RANGER)
	var view: ClassWindow = _view()
	assert_string_contains(view._body.text, "You are a Trapping Ranger")
	_press(view, &"down")
	_press(view, &"attack_z")
	assert_eq(SaveGame.load_from(SaveSlots.path_for(0)).class_id, ClassBook.TRAPPING_RANGER)
	assert_false(view.is_open())


func test_town_offers_the_window_once_when_eligible() -> void:
	_make_save(15)
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"town"
	driver.paused = true
	add_child_autofree(driver)
	var view: ClassWindow = ClassWindow.new()
	view.swallow_input = false
	view.auto_offer = true
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	assert_false(view.is_open(), "does not open before a tick")
	driver.ticked.emit(0)
	assert_true(view.is_open(), "offers on the first town tick")
	view.close()
	driver.ticked.emit(1)
	assert_false(view.is_open(), "does not offer again in the same visit")
	driver.setup = &"training"
	driver.ticked.emit(2)
	driver.setup = &"town"
	driver.ticked.emit(3)
	assert_true(view.is_open(), "offers again on a later town visit")


func test_a_rejected_save_is_not_overwritten_on_confirm() -> void:
	_make_save(15)
	var view: ClassWindow = _view()
	_press(view, &"attack_z")
	var path: String = SaveSlots.path_for(0)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[save]\nversion=9999\n")
	file.close()
	_press(view, &"attack_z")
	assert_string_contains(view._error.text, "Could not save")
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_true(loaded.rejected)
	assert_eq(loaded.class_id, ClassBook.RANGER)
	assert_eq(loaded.character_name, "")


func test_a_job_can_be_saved_from_a_recoverable_tmp() -> void:
	_make_save(15)
	var path: String = SaveSlots.path_for(0)
	assert_eq(DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".tmp")), OK)
	var view: ClassWindow = _view()
	assert_true(view.is_open())
	assert_string_contains(view._body.text, "first job")
	_press(view, &"attack_z")
	_press(view, &"attack_z")
	assert_eq(SaveGame.load_from(path).class_id, ClassBook.COMBAT_RANGER)
	assert_eq(SaveGame.load_from(path).character_name, "Asty")


func test_town_offers_each_eligible_character_once() -> void:
	_make_save(15)
	SaveSlots.ensure_dir()
	var other: SaveGame = SaveGame.new()
	other.character_name = "Rena"
	other.level = 15
	other.class_id = ClassBook.RANGER
	assert_eq(other.save_to(SaveSlots.path_for(1)), OK)
	var driver: SimDriver = SimDriver.new()
	driver.setup = &"town"
	driver.paused = true
	add_child_autofree(driver)
	var view: ClassWindow = ClassWindow.new()
	view.swallow_input = false
	view.auto_offer = true
	view.driver = driver
	add_child_autofree(view)
	await get_tree().process_frame
	driver.ticked.emit(0)
	assert_true(view.is_open(), "offers the first character")
	view.close()
	CharacterSelectView.chosen_path = SaveSlots.path_for(1)
	SaveGame.default_path = SaveSlots.path_for(1)
	driver.ticked.emit(1)
	assert_true(view.is_open(), "a second character in the same visit still gets an offer")
	view.close()
	driver.ticked.emit(2)
	assert_false(view.is_open(), "does not offer that character again in the same visit")
