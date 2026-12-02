extends GutTest
## Character slots and SaveGame v2 fields (name, class, level).

const ROOT: String = "user://test_save_slots"
const LEGACY: String = "user://test_save_slots_legacy.cfg"


func before_each() -> void:
	SaveSlots.dir = ROOT
	SaveSlots.legacy_path = LEGACY
	SaveSlots.migrated_flag = ROOT + "/.migrated_v1"
	_wipe()


func after_each() -> void:
	_wipe()
	SaveSlots.reset_paths()
	SaveGame.default_path = SaveGame.PATH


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

func test_a_version_1_file_loads_and_saves_as_version_2() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", 1)
	config.set_value("dungeon", "clears", 2)
	config.set_value("wallet", "ed", 400)
	assert_eq(config.save(LEGACY), OK)
	var loaded: SaveGame = SaveGame.load_from(LEGACY)
	assert_false(loaded.rejected)
	assert_eq(loaded.clears, 2)
	assert_eq(loaded.ed, 400)
	assert_eq(loaded.character_name, "")
	assert_eq(loaded.level, 1)
	assert_eq(loaded.class_id, SaveGame.CLASS_RANGER)
	loaded.character_name = "Asty"
	assert_eq(loaded.save_to(LEGACY), OK)
	var round_trip: SaveGame = SaveGame.load_from(LEGACY)
	assert_eq(round_trip.character_name, "Asty")
	assert_eq(round_trip.ed, 400)


func test_names_and_playable_slots() -> void:
	assert_true(SaveGame.is_valid_name("Rena"))
	assert_true(SaveGame.is_valid_name("Asty-2"))
	assert_true(SaveGame.is_valid_name("O'Hara"))
	assert_false(SaveGame.is_valid_name("A"))
	assert_false(SaveGame.is_valid_name("123"))
	assert_false(SaveGame.is_valid_name("WayTooLongName"))
	assert_false(SaveGame.is_valid_name("bad!"))
	var save: SaveGame = SaveGame.new()
	assert_false(save.is_playable())
	save.character_name = "Rena"
	assert_true(save.is_playable())
	assert_eq(SaveGame.class_label(SaveGame.CLASS_RANGER), "Rena")


func test_character_fields_round_trip() -> void:
	var save: SaveGame = SaveGame.new()
	save.character_name = "Lena"
	save.level = 7
	save.exp = 1200
	save.last_setup = &"town"
	save.ed = 80
	var path: String = SaveSlots.path_for(0)
	SaveSlots.ensure_dir()
	assert_eq(save.save_to(path), OK)
	var loaded: SaveGame = SaveGame.load_from(path)
	assert_eq(loaded.character_name, "Lena")
	assert_eq(loaded.level, 7)
	assert_eq(loaded.exp, 1200)
	assert_eq(loaded.last_setup, &"town")
	assert_eq(loaded.ed, 80)
	assert_true(loaded.is_playable())


func test_a_legacy_save_moves_into_the_first_empty_slot() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("save", "version", 1)
	legacy.set_value("dungeon", "clears", 4)
	legacy.set_value("wallet", "ed", 1500)
	assert_eq(legacy.save(LEGACY), OK)
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_eq(slots.size(), SaveSlots.SLOT_COUNT)
	assert_true(slots[0].is_playable())
	assert_eq(slots[0].character_name, "Rena")
	assert_eq(slots[0].clears, 4)
	assert_eq(slots[0].ed, 1500)
	assert_false(slots[1].is_playable())
	# The original file is kept, and a second load does not copy again.
	assert_true(FileAccess.file_exists(LEGACY))
	assert_true(FileAccess.file_exists(SaveSlots.migrated_flag))
	var again: Array[SaveGame] = SaveSlots.load_all()
	assert_eq(again[0].clears, 4)
	assert_false(again[1].is_playable())


func test_delete_slot_removes_the_file() -> void:
	SaveSlots.ensure_dir()
	var save: SaveGame = SaveGame.new()
	save.character_name = "Mira"
	assert_eq(save.save_to(SaveSlots.path_for(2)), OK)
	assert_true(FileAccess.file_exists(SaveSlots.path_for(2)))
	assert_eq(SaveSlots.delete_slot(2), OK)
	assert_false(FileAccess.file_exists(SaveSlots.path_for(2)))
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_false(slots[2].is_playable())


func test_a_legacy_tmp_file_is_migrated() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("save", "version", 1)
	legacy.set_value("dungeon", "clears", 2)
	legacy.set_value("wallet", "ed", 800)
	assert_eq(legacy.save(LEGACY + ".tmp"), OK)
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_eq(slots[0].clears, 2)
	assert_eq(slots[0].ed, 800)
	assert_eq(slots[0].character_name, "Rena")
	assert_true(FileAccess.file_exists(SaveSlots.migrated_flag))


func test_a_slot_tmp_is_not_overwritten_by_migration() -> void:
	SaveSlots.ensure_dir()
	var existing: SaveGame = SaveGame.new()
	existing.character_name = "Mira"
	existing.ed = 50
	var slot_path: String = SaveSlots.path_for(0)
	assert_eq(existing.save_to(slot_path), OK)
	# Leave only the recoverable temporary file.
	assert_eq(DirAccess.rename_absolute(ProjectSettings.globalize_path(slot_path), ProjectSettings.globalize_path(slot_path + ".tmp")), OK)
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("save", "version", 1)
	legacy.set_value("wallet", "ed", 1500)
	assert_eq(legacy.save(LEGACY), OK)
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_eq(slots[0].character_name, "Mira")
	assert_eq(slots[0].ed, 50)
	assert_eq(slots[1].ed, 1500)
	assert_eq(slots[1].character_name, "Rena")


func test_an_unreadable_legacy_file_is_not_migrated() -> void:
	var file: FileAccess = FileAccess.open(LEGACY, FileAccess.WRITE)
	file.store_string("this is not a config file")
	file.close()
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_false(slots[0].is_playable())
	assert_false(FileAccess.file_exists(SaveSlots.migrated_flag))
	assert_eq(slots[0].character_name, "")


func test_an_unknown_version_legacy_file_is_not_migrated() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("save", "version", 99)
	legacy.set_value("wallet", "ed", 1500)
	assert_eq(legacy.save(LEGACY), OK)
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_false(slots[0].is_playable())
	assert_false(FileAccess.file_exists(SaveSlots.migrated_flag))
	assert_eq(SaveGame.load_from(LEGACY).rejected, true)


func test_a_legacy_file_with_one_bad_field_is_still_migrated() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("save", "version", 1)
	legacy.set_value("wallet", "ed", 1500)
	legacy.set_value("dungeon", "clears", 4)
	legacy.set_value("dungeon", "best_rank", -2)
	assert_eq(legacy.save(LEGACY), OK)
	var loaded: SaveGame = SaveGame.load_from(LEGACY)
	assert_true(loaded.repaired)
	assert_false(loaded.rejected)
	assert_eq(loaded.ed, 1500)
	assert_eq(loaded.clears, 4)
	assert_eq(loaded.best_rank, -1, "the invalid rank is reset to the default")
	var slots: Array[SaveGame] = SaveSlots.load_all()
	assert_true(FileAccess.file_exists(SaveSlots.migrated_flag))
	assert_eq(slots[0].ed, 1500)
	assert_eq(slots[0].clears, 4)
	assert_eq(slots[0].character_name, "Rena")
	assert_eq(slots[0].best_rank, -1)
	assert_true(FileAccess.file_exists(ProjectSettings.globalize_path(LEGACY)), "the original file is kept")
