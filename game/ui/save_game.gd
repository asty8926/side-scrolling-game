class_name SaveGame
extends RefCounted
## Player progress saved in user://save.cfg (view and app only, never the sim;
## docs/systems/09 "Rank"): dungeon clears, the best overall rank and the
## fastest clear. Validated at load like GameSettings: a missing or invalid
## file or value keeps the default, with a warning, and never crashes.

const PATH: String = "user://save.cfg"
const VERSION: int = 1

## Where the game saves (tests point it at a scratch file).
static var default_path: String = PATH

## Dungeon runs finished (results screen shown).
var clears: int = 0
## Best overall rank as an index into RankRules.LETTERS (0 = best); -1 = none yet.
var best_rank: int = -1
## Fastest clear in sim ticks; 0 = none yet.
var best_ticks: int = 0
## ED (the currency) earned and not spent.
var ed: int = 0
## Items bought: item id -> count (>= 1).
var items: Dictionary[StringName, int] = {}


## Set by load_from when a field was invalid and replaced by its default.
var rejected: bool = false


## Loads `path` (default PATH); defaults for anything missing or invalid.
static func load_from(path: String = PATH) -> SaveGame:
	var save: SaveGame = SaveGame.new()
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".tmp"):
		# A replacement that failed after the old file was removed (possible
		# on Windows) leaves the verified new save in the temporary file.
		path += ".tmp"
	if not FileAccess.file_exists(path):
		return save
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		push_warning("SaveGame: cannot read %s, starting fresh" % path)
		return save
	# A file without a version is not trusted: its fields may mean anything.
	var version: Variant = config.get_value("save", "version") if config.has_section_key("save", "version") else null
	if not (version is int) or version != VERSION:
		push_warning("SaveGame: unknown save version in %s, starting fresh" % path)
		return save
	var clears_value: Variant = config.get_value("dungeon", "clears", 0)
	if clears_value is int and clears_value >= 0:
		save.clears = clears_value
	else:
		save.rejected = true
		push_warning("SaveGame: dungeon/clears must be a whole number >= 0 in %s" % path)
	var rank_value: Variant = config.get_value("dungeon", "best_rank", -1)
	if rank_value is int and rank_value >= -1 and rank_value < RankRules.LETTERS.size():
		save.best_rank = rank_value
	else:
		save.rejected = true
		push_warning("SaveGame: dungeon/best_rank must be -1 to %d in %s" % [RankRules.LETTERS.size() - 1, path])
	var ticks_value: Variant = config.get_value("dungeon", "best_ticks", 0)
	if ticks_value is int and ticks_value >= 0:
		save.best_ticks = ticks_value
	else:
		save.rejected = true
		push_warning("SaveGame: dungeon/best_ticks must be a whole number >= 0 in %s" % path)
	var ed_value: Variant = config.get_value("wallet", "ed", 0)
	if ed_value is int and ed_value >= 0:
		save.ed = ed_value
	else:
		save.rejected = true
		push_warning("SaveGame: wallet/ed must be a whole number >= 0 in %s" % path)
	if config.has_section("items"):
		for key: String in config.get_section_keys("items"):
			var count: Variant = config.get_value("items", key)
			if count is int and count >= 1:
				save.items[StringName(key)] = count
			else:
				save.rejected = true
				push_warning("SaveGame: items/%s must be a whole number >= 1 in %s" % [key, path])
	return save


## Whether `path` is a readable save of this VERSION with every field valid
## (anything else is backed up before it is replaced).
static func is_current_save(path: String) -> bool:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK or not config.has_section_key("save", "version"):
		return false
	var version: Variant = config.get_value("save", "version")
	return version is int and version == VERSION and not load_from(path).rejected


## Writes the progress to `path` (default PATH). Returns the error code. The
## new file is written next to it, read back and checked, then renamed over
## the old one, so a failed write never loses the previous save.
func save_to(path: String = PATH) -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", VERSION)
	config.set_value("dungeon", "clears", clears)
	config.set_value("dungeon", "best_rank", best_rank)
	config.set_value("dungeon", "best_ticks", best_ticks)
	config.set_value("wallet", "ed", ed)
	for id: StringName in items:
		config.set_value("items", String(id), items[id])
	# Staged writes go to <path>.new and only a verified save is ever kept as
	# <path>.tmp, so load_from()'s .tmp fallback never shows an interrupted
	# first write as saved.
	var staged: String = path + ".new"
	var temp: String = path + ".tmp"
	if not FileAccess.file_exists(path) and FileAccess.file_exists(temp):
		# The last save only survives in the temporary file (see load_from):
		# promote it first, so it is the primary file again.
		var promoted: Error = DirAccess.rename_absolute(temp, path)
		if promoted != OK:
			push_warning("SaveGame: could not restore %s from %s (error %d); nothing written" % [path, temp, promoted])
			return promoted
	var error: Error = config.save(staged)
	if error == OK:
		var check: SaveGame = SaveGame.load_from(staged)
		if check.clears != clears or check.best_rank != best_rank or check.best_ticks != best_ticks or check.ed != ed or check.items != items:
			error = ERR_FILE_CORRUPT
	if error != OK:
		push_warning("SaveGame: could not save %s (error %d); the previous save is kept" % [path, error])
		if FileAccess.file_exists(staged):
			DirAccess.remove_absolute(staged)
		return error
	if FileAccess.file_exists(path) and not is_current_save(path):
		# An unreadable, other-version or partly invalid save is never
		# overwritten without a copy: keep it as the next free <path>.bak[.N]
		# for repair (by hand; nothing restores it automatically).
		var backup_file: String = backup_path(path)
		var backup: Error = DirAccess.copy_absolute(path, backup_file)
		if backup == OK and FileAccess.get_file_as_bytes(backup_file) != FileAccess.get_file_as_bytes(path):
			# copy_absolute can report OK after a failed last write or close:
			# only a byte-identical copy counts as a backup.
			backup = ERR_FILE_CANT_WRITE
		if backup != OK:
			push_warning("SaveGame: cannot back up %s (error %d); nothing written" % [path, backup])
			DirAccess.remove_absolute(staged)
			return backup
	# Make the verified save readable as <path>.tmp before the primary is
	# touched: some platforms remove the destination before moving, and a
	# crash in between must still leave a copy load_from() reads.
	error = DirAccess.rename_absolute(staged, temp)
	if error != OK:
		push_warning("SaveGame: could not stage %s (error %d); the previous save is kept" % [temp, error])
		DirAccess.remove_absolute(staged)
		return error
	error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		if not FileAccess.file_exists(path) and FileAccess.file_exists(temp):
			# The old save is gone and the verified one is <path>.tmp, which
			# load_from() reads (and the next save_to() promotes): saved.
			push_warning("SaveGame: could not replace %s (error %d); the new save stays in %s" % [path, error, temp])
			return OK
		push_warning("SaveGame: could not replace %s (error %d); the previous save is kept" % [path, error])
		DirAccess.remove_absolute(temp)
	return error


## Where the next backup of `path` goes: <path>.bak, then .bak.2 ... .bak.9
## (the last one is reused once all exist), so a backup never replaces an
## earlier one until nine are kept.
static func backup_path(path: String) -> String:
	var candidate: String = path + ".bak"
	for n: int in range(2, 10):
		if not FileAccess.file_exists(candidate):
			return candidate
		candidate = "%s.bak.%d" % [path, n]
	return candidate


## Counts a finished run and adds `payout` ED (RankRules.clear_payout).
## Returns true when the rank or the time is a new best.
func record_clear(rank: int, ticks: int, payout: int = 0) -> bool:
	clears += 1
	ed += maxi(0, payout)
	var better: bool = false
	if best_rank < 0 or rank < best_rank:
		best_rank = rank
		better = true
	if ticks > 0 and (best_ticks == 0 or ticks < best_ticks):
		best_ticks = ticks
		better = true
	return better


## Buys one `item` if the ED cover it. Returns true when bought.
func buy(item: ItemData) -> bool:
	if item == null or item.price > ed:
		return false
	ed -= item.price
	items[item.id] = items.get(item.id, 0) + 1
	return true


## "A  1:23" for the results screen, or "-" before the first clear.
func best_text() -> String:
	if best_rank < 0:
		return "-"
	var seconds: int = best_ticks / 60
	return "%s  %d:%02d" % [RankRules.LETTERS[best_rank], seconds / 60, seconds % 60]
