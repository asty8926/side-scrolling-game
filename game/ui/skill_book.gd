class_name SkillBook
extends RefCounted
## Rena's Special Actives: unlock levels, default slot order, and sanitizing
## a saved loadout (docs/systems/14). View and app only; the sim reads the
## resulting four ids from SimSetup.skill_loadout.

const SLOT_COUNT: int = 4
## Slot order for a new character (empty trailing slots stay empty until
## assigned). Unlock levels are [ours].
const RAIL_STINGER: StringName = &"ranger_rail_stinger"
const ASSAULT_KICK: StringName = &"ranger_assault_kick"
const PERFECT_STORM: StringName = &"ranger_perfect_storm"
const CRESCENT_KICK: StringName = &"ranger_crescent_kick"
const ORDER: Array[StringName] = [RAIL_STINGER, ASSAULT_KICK, PERFECT_STORM, CRESCENT_KICK]
## Unlock level for each Special Active [ours].
const UNLOCK: Dictionary = {
	RAIL_STINGER: 1,
	ASSAULT_KICK: 1,
	PERFECT_STORM: 5,
	CRESCENT_KICK: 10,
}

static func is_known(id: StringName) -> bool:
	return UNLOCK.has(id)


static func unlock_level(id: StringName) -> int:
	match id:
		RAIL_STINGER, ASSAULT_KICK:
			return 1
		PERFECT_STORM:
			return 5
		CRESCENT_KICK:
			return 10
	return 99


static func is_unlocked(level: int, id: StringName) -> bool:
	return is_known(id) and level >= unlock_level(id)


static func label(id: StringName) -> String:
	match id:
		RAIL_STINGER:
			return "Rail Stinger"
		ASSAULT_KICK:
			return "Assault Kick"
		PERFECT_STORM:
			return "Perfect Storm"
		CRESCENT_KICK:
			return "Crescent Kick"
	return String(id)


static func mp_cost(id: StringName) -> int:
	match id:
		RAIL_STINGER:
			return 100
		ASSAULT_KICK:
			return 70
		PERFECT_STORM:
			return 200
		CRESCENT_KICK:
			return 180
	return 0


## First-available unlocked skills, in ORDER, padded to SLOT_COUNT with empties.
static func default_slots(level: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ORDER:
		if is_unlocked(level, id) and out.size() < SLOT_COUNT:
			out.append(id)
	while out.size() < SLOT_COUNT:
		out.append(&"")
	return out


## Four slots: known, unlocked, no duplicates; unknown or locked become empty.
static func sanitize(slots: Array[StringName], level: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var used: Dictionary = {}
	var count: int = mini(slots.size(), SLOT_COUNT)
	for i: int in count:
		var id: StringName = slots[i]
		if id != &"" and is_unlocked(level, id) and not used.has(id):
			out.append(id)
			used[id] = true
		else:
			out.append(&"")
	while out.size() < SLOT_COUNT:
		out.append(&"")
	return out


## Saved slots if they were set, otherwise the defaults for `level`.
static func effective(slots: Array[StringName], level: int) -> Array[StringName]:
	if slots.is_empty():
		return default_slots(level)
	return sanitize(slots, level)
