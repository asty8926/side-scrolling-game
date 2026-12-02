class_name SaveGame
extends RefCounted
## Player progress saved in user://save.cfg or a character slot
## (user://saves/slot_N.cfg; view and app only, never the sim;
## docs/systems/12, 14): the character's name, class, level and EXP, skill
## slots, last room, dungeon clears, the best overall rank and the fastest
## clear, ED and items.
## Validated at load like GameSettings: a missing or invalid file or value
## keeps the default, with a warning, and never crashes. Version 1 files
## still load (no name, level 1) and are written back as version 2.

const PATH: String = "user://save.cfg"
const VERSION: int = 2
## Version 1 has no character section; load_from still accepts it.
const MIN_VERSION: int = 1
## Display name length (letters, digits, space, hyphen, apostrophe) [ours].
const NAME_MIN: int = 2
const NAME_MAX: int = 12
## Base class written on a new character (Rena). First jobs use ClassBook ids.
const CLASS_RANGER: StringName = &"ranger"

## Where the game saves (tests point it at a scratch file).
static var default_path: String = PATH
## Cached load of default_path for the HUD (invalidated on write or path change).
static var _cache: SaveGame = null
static var _cache_path: String = ""


static func current() -> SaveGame:
	if _cache != null and _cache_path == default_path:
		return _cache
	_cache = load_from(default_path)
	_cache_path = default_path
	return _cache


static func invalidate() -> void:
	_cache = null
	_cache_path = ""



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
## The character's display name (empty on a fresh or unplayable save).
var character_name: String = ""
## Playable class: ranger, or a first job from ClassBook after level 15.
var class_id: StringName = CLASS_RANGER
## Level, starting at 1.
var level: int = 1
## EXP toward the next level.
var exp: int = 0
## Last room to load after character select (town until mid-run saves exist).
var last_setup: StringName = &"town"
## Assigned Special Active ids for skill keys 1-4 (empty = defaults for the level).
var skill_slots: Array[StringName] = []
## Equipped gear ids (empty = nothing in that slot).
var equipped_weapon: StringName = &""
var equipped_armor: StringName = &""
var equipped_accessory: StringName = &""
## Active kill quest (empty = none) and how many matching kills are counted.
var quest_id: StringName = &""
var quest_count: int = 0
## Quest ids already turned in.
var quests_done: Array[StringName] = []


## Unreadable file or unknown version: do not migrate or treat as current.
var rejected: bool = false
## A field was invalid and reset to its default. The rest of the save still loads.
var repaired: bool = false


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
		save.rejected = true
		push_warning("SaveGame: cannot read %s, starting fresh" % path)
		return save
	# A file without a version is not trusted: its fields may mean anything.
	# Version 1 is the pre-character format and still loads.
	var version: Variant = config.get_value("save", "version") if config.has_section_key("save", "version") else null
	if not (version is int) or version < MIN_VERSION or version > VERSION:
		save.rejected = true
		push_warning("SaveGame: unknown save version in %s, starting fresh" % path)
		return save
	var clears_value: Variant = config.get_value("dungeon", "clears", 0)
	if clears_value is int and clears_value >= 0:
		save.clears = clears_value
	else:
		save.repaired = true
		push_warning("SaveGame: dungeon/clears must be a whole number >= 0 in %s" % path)
	var rank_value: Variant = config.get_value("dungeon", "best_rank", -1)
	if rank_value is int and rank_value >= -1 and rank_value < RankRules.LETTERS.size():
		save.best_rank = rank_value
	else:
		save.repaired = true
		push_warning("SaveGame: dungeon/best_rank must be -1 to %d in %s" % [RankRules.LETTERS.size() - 1, path])
	var ticks_value: Variant = config.get_value("dungeon", "best_ticks", 0)
	if ticks_value is int and ticks_value >= 0:
		save.best_ticks = ticks_value
	else:
		save.repaired = true
		push_warning("SaveGame: dungeon/best_ticks must be a whole number >= 0 in %s" % path)
	var ed_value: Variant = config.get_value("wallet", "ed", 0)
	if ed_value is int and ed_value >= 0:
		save.ed = ed_value
	else:
		save.repaired = true
		push_warning("SaveGame: wallet/ed must be a whole number >= 0 in %s" % path)
	if config.has_section("items"):
		for key: String in config.get_section_keys("items"):
			var count: Variant = config.get_value("items", key)
			if count is int and count >= 1:
				save.items[StringName(key)] = count
			else:
				save.repaired = true
				push_warning("SaveGame: items/%s must be a whole number >= 1 in %s" % [key, path])
	if version >= 2 or config.has_section("character"):
		var name_value: Variant = config.get_value("character", "name", "")
		if name_value is String:
			var name_text: String = name_value
			if name_text == "" or is_valid_name(name_text):
				save.character_name = name_text.strip_edges()
			else:
				save.repaired = true
				push_warning("SaveGame: character/name must be empty or %d-%d letters in %s" % [NAME_MIN, NAME_MAX, path])
		else:
			save.repaired = true
			push_warning("SaveGame: character/name must be empty or %d-%d letters in %s" % [NAME_MIN, NAME_MAX, path])
		var class_value: Variant = config.get_value("character", "class_id", String(CLASS_RANGER))
		if class_value is String:
			var class_text: String = class_value
			var known: StringName = StringName(class_text)
			if ClassBook.is_known(known):
				save.class_id = known
			else:
				save.repaired = true
				push_warning("SaveGame: character/class_id must be a known class in %s" % path)
		else:
			save.repaired = true
			push_warning("SaveGame: character/class_id must be a known class in %s" % path)
		var level_value: Variant = config.get_value("character", "level", 1)
		if level_value is int:
			var level_n: int = level_value
			if level_n >= 1 and level_n <= 99:
				save.level = level_n
			else:
				save.repaired = true
				push_warning("SaveGame: character/level must be 1 to 99 in %s" % path)
		else:
			save.repaired = true
			push_warning("SaveGame: character/level must be 1 to 99 in %s" % path)
		var exp_value: Variant = config.get_value("character", "exp", 0)
		if exp_value is int:
			var exp_n: int = exp_value
			if exp_n >= 0:
				save.exp = exp_n
			else:
				save.repaired = true
				push_warning("SaveGame: character/exp must be a whole number >= 0 in %s" % path)
		else:
			save.repaired = true
			push_warning("SaveGame: character/exp must be a whole number >= 0 in %s" % path)
		var setup_value: Variant = config.get_value("character", "last_setup", "town")
		if setup_value is String:
			var setup_text: String = setup_value
			if SimSetup.has_setup(StringName(setup_text)):
				save.last_setup = StringName(setup_text)
			else:
				save.repaired = true
				push_warning("SaveGame: character/last_setup must be a known room in %s" % path)
		else:
			save.repaired = true
			push_warning("SaveGame: character/last_setup must be a known room in %s" % path)
		if config.has_section_key("character", "skill_0"):
			var slots: Array[StringName] = []
			for i: int in SkillBook.SLOT_COUNT:
				var key: String = "skill_%d" % i
				var value: Variant = config.get_value("character", key, "")
				if value is String:
					var text: String = value
					var id: StringName = StringName(text)
					if text == "" or SkillBook.is_known(id):
						slots.append(id)
					else:
						slots.append(&"")
						save.repaired = true
						push_warning("SaveGame: character/%s must be a known skill or empty in %s" % [key, path])
				else:
					slots.append(&"")
					save.repaired = true
					push_warning("SaveGame: character/%s must be a skill id in %s" % [key, path])
			save.skill_slots = slots
		save.equipped_weapon = _load_equipped(config, "weapon", path, save)
		save.equipped_armor = _load_equipped(config, "armor", path, save)
		save.equipped_accessory = _load_equipped(config, "accessory", path, save)
		_load_quest(config, path, save)
	return save


static func _load_quest(config: ConfigFile, path: String, save: SaveGame) -> void:
	if config.has_section_key("character", "quest_id"):
		var value: Variant = config.get_value("character", "quest_id", "")
		if value is String:
			var text: String = value
			var id: StringName = StringName(text)
			if text == "" or QuestBook.is_known(id):
				save.quest_id = id
			else:
				save.repaired = true
				push_warning("SaveGame: character/quest_id must be a known quest or empty in %s" % path)
		else:
			save.repaired = true
			push_warning("SaveGame: character/quest_id must be a known quest or empty in %s" % path)
	if config.has_section_key("character", "quest_count"):
		var count_value: Variant = config.get_value("character", "quest_count", 0)
		if count_value is int and count_value >= 0:
			save.quest_count = count_value
		else:
			save.repaired = true
			push_warning("SaveGame: character/quest_count must be a whole number >= 0 in %s" % path)
	if config.has_section_key("character", "quests_done"):
		var done_value: Variant = config.get_value("character", "quests_done", PackedStringArray())
		if done_value is PackedStringArray or done_value is Array:
			var done: Array[StringName] = []
			for each: Variant in done_value:
				if not (each is String):
					save.repaired = true
					push_warning("SaveGame: character/quests_done must be a list of quest ids in %s" % path)
					continue
				var text: String = each
				var id: StringName = StringName(text)
				if QuestBook.is_known(id) and not done.has(id):
					done.append(id)
				else:
					save.repaired = true
					push_warning("SaveGame: character/quests_done must be known quest ids in %s" % path)
			save.quests_done = done
		else:
			save.repaired = true
			push_warning("SaveGame: character/quests_done must be a list of quest ids in %s" % path)
	if save.quest_id != &"" and save.quests_done.has(save.quest_id):
		save.quest_id = &""
		save.quest_count = 0
		save.repaired = true
		push_warning("SaveGame: character/quest_id was already turned in in %s" % path)
	if save.quest_id == &"" and save.quest_count != 0:
		save.quest_count = 0
		save.repaired = true
		push_warning("SaveGame: character/quest_count needs an active quest in %s" % path)


static func _load_equipped(config: ConfigFile, key: String, path: String, save: SaveGame) -> StringName:
	if not config.has_section_key("character", key):
		return &""
	var value: Variant = config.get_value("character", key, "")
	if value is String:
		var text: String = value
		var id: StringName = StringName(text)
		if text == "":
			return &""
		if GearBook.is_known(id) and GearBook.slot_of(id) == StringName(key):
			return id
		if GearBook.is_known(id):
			save.repaired = true
			push_warning("SaveGame: character/%s must be equipment for that slot in %s" % [key, path])
			return &""
		save.rejected = true
		push_warning("SaveGame: character/%s must be known equipment or empty in %s" % [key, path])
		return &""
	save.rejected = true
	push_warning("SaveGame: character/%s must be an item id in %s" % [key, path])
	return &""


## True when `path` or its recoverable `.tmp` sibling exists (an interrupted
## replacement can leave only the temporary file; load_from still reads it).
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")


## Whether `path` is a readable save of this VERSION with every field valid
## (anything else is backed up before it is replaced).
static func is_current_save(path: String) -> bool:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK or not config.has_section_key("save", "version"):
		return false
	var version: Variant = config.get_value("save", "version")
	var loaded: SaveGame = load_from(path)
	return version is int and version == VERSION and not loaded.rejected and not loaded.repaired


## Writes the progress to `path` (default PATH). Returns the error code. The
## new file is written next to it, read back and checked, then renamed over
## the old one, so a failed write never loses the previous save.
func save_to(path: String = PATH) -> Error:
	invalidate()
	var config: ConfigFile = ConfigFile.new()
	config.set_value("save", "version", VERSION)
	config.set_value("dungeon", "clears", clears)
	config.set_value("dungeon", "best_rank", best_rank)
	config.set_value("dungeon", "best_ticks", best_ticks)
	config.set_value("wallet", "ed", ed)
	for id: StringName in items:
		config.set_value("items", String(id), items[id])
	config.set_value("character", "name", character_name)
	config.set_value("character", "class_id", String(class_id))
	config.set_value("character", "level", level)
	config.set_value("character", "exp", exp)
	config.set_value("character", "last_setup", String(last_setup))
	var slots: Array[StringName] = SkillBook.effective(skill_slots, level)
	for i: int in SkillBook.SLOT_COUNT:
		config.set_value("character", "skill_%d" % i, String(slots[i]))
	config.set_value("character", "weapon", String(equipped_weapon))
	config.set_value("character", "armor", String(equipped_armor))
	config.set_value("character", "accessory", String(equipped_accessory))
	config.set_value("character", "quest_id", String(quest_id))
	config.set_value("character", "quest_count", quest_count)
	var done_ids: PackedStringArray = PackedStringArray()
	for id: StringName in quests_done:
		done_ids.append(String(id))
	config.set_value("character", "quests_done", done_ids)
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
		if check.clears != clears or check.best_rank != best_rank or check.best_ticks != best_ticks or check.ed != ed or check.items != items or check.character_name != character_name or check.class_id != class_id or check.level != level or check.exp != exp or check.last_setup != last_setup or check.skill_slots != SkillBook.effective(skill_slots, level) or check.equipped_weapon != equipped_weapon or check.equipped_armor != equipped_armor or check.equipped_accessory != equipped_accessory or check.quest_id != quest_id or check.quest_count != quest_count or check.quests_done != quests_done:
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



## Whether `text` is a usable character name (2-12 letters, digits, spaces,
## hyphens or apostrophes, at least one letter) [ours].
static func is_valid_name(text: String) -> bool:
	var trimmed: String = text.strip_edges()
	if trimmed.length() < NAME_MIN or trimmed.length() > NAME_MAX:
		return false
	var has_letter: bool = false
	for i: int in trimmed.length():
		var code: int = trimmed.unicode_at(i)
		var letter: bool = (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var digit: bool = code >= 48 and code <= 57
		var extra: bool = code == 32 or code == 45 or code == 39
		if not letter and not digit and not extra:
			return false
		if letter:
			has_letter = true
	return has_letter


## Display label for `class_id` (Rena, or the first-job name).
static func class_label(id: StringName) -> String:
	return ClassBook.label(id)


## A slot with a valid name can be selected and played.
func is_playable() -> bool:
	return is_valid_name(character_name)
