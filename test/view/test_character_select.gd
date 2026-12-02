extends GutTest
## Character select overlay: create, play, delete. Uses scratch slot files.

const ROOT: String = "user://test_character_select"
const LEGACY: String = "user://test_character_select_legacy.cfg"


func before_each() -> void:
	SaveSlots.dir = ROOT
	SaveSlots.legacy_path = LEGACY
	SaveSlots.migrated_flag = ROOT + "/.migrated_v1"
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	_wipe()


func after_each() -> void:
	_wipe()
	SaveSlots.reset_paths()
	CharacterSelectView.chosen_path = ""
	SaveGame.default_path = SaveGame.PATH
	SimSetup.reset_skill_loadout()
	SimSetup.reset_gear_bonus()
	# Do not leave move/attack actions stuck for later tests.
	for action: StringName in [&"up", &"down", &"attack_z", &"attack_x", &"ui_accept", &"ui_cancel", &"ui_up", &"ui_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _wipe() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY))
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

func _view(driver: SimDriver = null) -> CharacterSelectView:
	var view: CharacterSelectView = CharacterSelectView.new()
	view.driver = driver
	view.swallow_input = false
	# _ready skips auto-open (GUT cmdline) and only builds the UI.
	add_child_autofree(view)
	view.open()
	return view


func _press(view: CharacterSelectView, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	view._unhandled_input(event)


func test_an_empty_list_opens_create_and_play_saves_the_slot() -> void:
	var view: CharacterSelectView = _view()
	assert_true(view.visible)
	_press(view, &"attack_z")
	assert_eq(view._mode, "create")
	view._name_edit.text = "Asty"
	view._finish_create()
	assert_false(view.visible)
	assert_true(SaveGame.is_valid_name("Asty"))
	var saved: SaveGame = SaveGame.load_from(SaveSlots.path_for(0))
	assert_eq(saved.character_name, "Asty")
	assert_eq(saved.class_id, SaveGame.CLASS_RANGER)
	assert_eq(SaveGame.default_path, SaveSlots.path_for(0))
	assert_eq(CharacterSelectView.chosen_path, SaveSlots.path_for(0))


func test_a_playable_slot_is_selected_with_z() -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Lena"
	save.last_setup = &"town"
	assert_eq(save.save_to(SaveSlots.path_for(1)), OK)
	var view: CharacterSelectView = _view()
	_press(view, &"ui_down")
	_press(view, &"attack_z")
	assert_false(view.visible)
	assert_eq(SaveGame.default_path, SaveSlots.path_for(1))
	assert_eq(CharacterSelectView.chosen_path, SaveSlots.path_for(1))


func test_delete_requires_confirm() -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Mira"
	assert_eq(save.save_to(SaveSlots.path_for(0)), OK)
	var view: CharacterSelectView = _view()
	_press(view, &"attack_x")
	assert_eq(view._mode, "delete")
	_press(view, &"attack_x")
	assert_eq(view._mode, "list")
	assert_true(FileAccess.file_exists(SaveSlots.path_for(0)))
	_press(view, &"attack_x")
	_press(view, &"attack_z")
	assert_eq(view._mode, "list")
	assert_false(FileAccess.file_exists(SaveSlots.path_for(0)))


func test_an_invalid_name_is_rejected() -> void:
	var view: CharacterSelectView = _view()
	_press(view, &"attack_z")
	view._name_edit.text = "!"
	view._finish_create()
	assert_eq(view._mode, "create")
	assert_true(view.visible)
	assert_false(FileAccess.file_exists(SaveSlots.path_for(0)))


func test_playing_a_slot_in_the_same_room_replaces_gear_bonuses() -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Lena"
	save.last_setup = &"town"
	save.equipped_weapon = GearBook.PINE_BOW
	assert_eq(save.save_to(SaveSlots.path_for(0)), OK)
	var driver: SimDriver = SimDriver.new()
	driver.reload_on_change = false
	driver.paused = true
	driver.setup = &"town"
	add_child_autofree(driver)
	await get_tree().process_frame
	var original: CharacterData = load("res://data/characters/ranger.tres") as CharacterData
	SimSetup.set_gear_bonus(0, 800)
	SimSetup.apply_gear_bonus(driver.world)
	assert_eq(driver.world.characters[0].max_hp, original.max_hp + 800)
	var view: CharacterSelectView = _view(driver)
	view._index = 0
	view._play(save)
	assert_eq(SimSetup.bonus_attack, 12)
	assert_eq(SimSetup.bonus_max_hp, 0)
	assert_eq(driver.world.characters[0].attack, original.attack + 12)
	assert_eq(driver.world.characters[0].max_hp, original.max_hp)
