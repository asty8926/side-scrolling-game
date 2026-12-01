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


## Loads `path` (default PATH); defaults for anything missing or invalid.
static func load_from(path: String = PATH) -> SaveGame:
	var save: SaveGame = SaveGame.new()
	if not FileAccess.file_exists(path):
		return save
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		push_warning("SaveGame: cannot read %s, starting fresh" % path)
		return save
	var version: Variant = config.get_value("save", "version", VERSION)
	if not (version is int) or version != VERSION:
		push_warning("SaveGame: unknown save version in %s, starting fresh" % path)
		return save
	var clears_value: Variant = config.get_value("dungeon", "clears", 0)
	if clears_value is int and clears_value >= 0:
		save.clears = clears_value
	else:
		push_warning("SaveGame: dungeon/clears must be a whole number >= 0 in %s" % path)
	var rank_value: Variant = config.get_value("dungeon", "best_rank", -1)
	if rank_value is int and rank_value >= -1 and rank_value < RankRules.LETTERS.size():
		save.best_rank = rank_value
	else:
		push_warning("SaveGame: dungeon/best_rank must be -1 to %d in %s" % [RankRules.LETTERS.size() - 1, path])
	var ticks_value: Variant = config.get_value("dungeon", "best_ticks", 0)
	if ticks_value is int and ticks_value >= 0:
		save.best_ticks = ticks_value
	else:
		push_warning("SaveGame: dungeon/best_ticks must be a whole number >= 0 in %s" % path)
	return save


## Writes the progress to `path` (default PATH). Returns the error code.
func save_to(path: String = PATH) -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", VERSION)
	config.set_value("dungeon", "clears", clears)
	config.set_value("dungeon", "best_rank", best_rank)
	config.set_value("dungeon", "best_ticks", best_ticks)
	return config.save(path)


## Counts a finished run. Returns true when the rank or the time is a new best.
func record_clear(rank: int, ticks: int) -> bool:
	clears += 1
	var better: bool = false
	if best_rank < 0 or rank < best_rank:
		best_rank = rank
		better = true
	if ticks > 0 and (best_ticks == 0 or ticks < best_ticks):
		best_ticks = ticks
		better = true
	return better


## "A  1:23" for the results screen, or "-" before the first clear.
func best_text() -> String:
	if best_rank < 0:
		return "-"
	var seconds: int = best_ticks / 60
	return "%s  %d:%02d" % [RankRules.LETTERS[best_rank], seconds / 60, seconds % 60]
