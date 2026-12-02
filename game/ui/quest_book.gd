class_name QuestBook
extends RefCounted
## Simple kill quests (docs/systems/11). View and app only; the sim never
## reads them. Counts and rewards are [ours].

const PHORU_HUNT: StringName = &"phoru_hunt"


class Entry:
	var id: StringName
	var title: String
	var blurb: String
	var targets: Array[StringName]
	var count: int
	var ed: int
	var exp: int

	func _init(
		quest_id: StringName,
		quest_title: String,
		quest_blurb: String,
		quest_targets: Array[StringName],
		quest_count: int,
		quest_ed: int,
		quest_exp: int
	) -> void:
		id = quest_id
		title = quest_title
		blurb = quest_blurb
		targets = quest_targets
		count = quest_count
		ed = quest_ed
		exp = quest_exp


static func _catalog() -> Dictionary[StringName, Entry]:
	var catalog: Dictionary[StringName, Entry] = {
		PHORU_HUNT: Entry.new(
			PHORU_HUNT,
			"Forest Road hunt",
			"Defeat 5 Phorus on Forest Road.",
			[&"phoru", &"thief_phoru", &"slinger_phoru"] as Array[StringName],
			5,
			200,
			40
		),
	}
	return catalog


static func is_known(id: StringName) -> bool:
	return _catalog().has(id)


static func entry(id: StringName) -> Entry:
	if not is_known(id):
		return null
	return _catalog()[id]


static func is_active(save: SaveGame, id: StringName = &"") -> bool:
	if save == null or save.quest_id == &"":
		return false
	return id == &"" or save.quest_id == id


static func is_done(save: SaveGame, id: StringName) -> bool:
	return save != null and save.quests_done.has(id)


static func is_ready(save: SaveGame, id: StringName) -> bool:
	var quest: Entry = entry(id)
	return quest != null and is_active(save, id) and save.quest_count >= quest.count


static func accept(save: SaveGame, id: StringName) -> bool:
	if save == null or not is_known(id) or is_done(save, id) or is_active(save):
		return false
	save.quest_id = id
	save.quest_count = 0
	return true


## Counts this kill toward the active quest, if it matches. Returns true when
## the count changed.
static func note_kill(save: SaveGame, monster_id: StringName) -> bool:
	if save == null or save.quest_id == &"":
		return false
	var quest: Entry = entry(save.quest_id)
	if quest == null or not quest.targets.has(monster_id):
		return false
	if save.quest_count >= quest.count:
		return false
	save.quest_count += 1
	return true


static func turn_in(save: SaveGame, id: StringName) -> bool:
	if not is_ready(save, id):
		return false
	var quest: Entry = entry(id)
	save.ed += quest.ed
	Progression.grant(save, quest.exp)
	save.quests_done.append(id)
	save.quest_id = &""
	save.quest_count = 0
	return true


## Dialogue flags derived from the save: quest_active_X, quest_ready_X, quest_done_X.
static func sync_flags(save: SaveGame, flags: Dictionary[StringName, bool]) -> void:
	for id: StringName in _catalog().keys():
		_set_flag(flags, "quest_active_%s" % String(id), is_active(save, id) and not is_ready(save, id))
		_set_flag(flags, "quest_ready_%s" % String(id), is_ready(save, id))
		_set_flag(flags, "quest_done_%s" % String(id), is_done(save, id))


static func _set_flag(flags: Dictionary[StringName, bool], name: String, on: bool) -> void:
	var id: StringName = StringName(name)
	if on:
		flags[id] = true
	else:
		flags.erase(id)
