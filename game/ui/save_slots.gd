class_name SaveSlots
extends RefCounted
## Six character slots under user://saves (docs/systems/14). View and app
## only; never the sim. An older user://save.cfg is copied into the first
## empty slot once, named Rena, so existing progress is not lost. Tests point
## `dir`, `legacy_path` and `migrated_flag` at scratch files.

const SLOT_COUNT: int = 6

static var dir: String = "user://saves"
static var legacy_path: String = SaveGame.PATH
static var migrated_flag: String = "user://saves/.migrated_v1"


static func path_for(index: int) -> String:
	return "%s/slot_%d.cfg" % [dir, index + 1]


static func ensure_dir() -> Error:
	var abs_dir: String = ProjectSettings.globalize_path(dir)
	if DirAccess.dir_exists_absolute(abs_dir):
		return OK
	return DirAccess.make_dir_recursive_absolute(abs_dir)


## Loads every slot; a missing file is a fresh (empty) SaveGame.
static func load_all() -> Array[SaveGame]:
	ensure_dir()
	migrate_legacy()
	var slots: Array[SaveGame] = []
	for i: int in SLOT_COUNT:
		slots.append(SaveGame.load_from(path_for(i)))
	return slots


## Copies a readable pre-slot save into the first empty slot, named Rena.
## The original file is left in place. Runs once.
static func migrate_legacy() -> bool:
	if FileAccess.file_exists(migrated_flag):
		return false
	if not SaveGame.exists(legacy_path):
		_write_flag()
		return false
	var legacy: SaveGame = SaveGame.load_from(legacy_path)
	# A v1 file (or a v2 with no name) still has the wallet and dungeon
	# records. An unreadable or unknown-version file is not migrated and
	# the flag is left unset so a later successful load can still be copied.
	if legacy.rejected:
		return false
	ensure_dir()
	for i: int in SLOT_COUNT:
		var path: String = path_for(i)
		if SaveGame.exists(path):
			continue
		if not SaveGame.is_valid_name(legacy.character_name):
			legacy.character_name = "Rena"
		var error: Error = legacy.save_to(path)
		if error != OK:
			push_warning("SaveSlots: could not migrate %s into %s (error %d)" % [legacy_path, path, error])
			return false
		_write_flag()
		return true
	_write_flag()
	return false


static func _write_flag() -> void:
	ensure_dir()
	var file: FileAccess = FileAccess.open(migrated_flag, FileAccess.WRITE)
	if file == null:
		push_warning("SaveSlots: could not write %s" % migrated_flag)
		return
	file.store_string("1")
	file.close()


## Deletes the slot file (and leftover .tmp / .new). Returns the error.
static func delete_slot(index: int) -> Error:
	var path: String = path_for(index)
	var error: Error = OK
	for suffix: String in ["", ".tmp", ".new"]:
		var candidate: String = path + suffix
		if FileAccess.file_exists(candidate):
			var removed: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
			if removed != OK:
				error = removed
	return error


## Restores the default folder (tests call this in after_each).
static func reset_paths() -> void:
	dir = "user://saves"
	legacy_path = SaveGame.PATH
	migrated_flag = "user://saves/.migrated_v1"
