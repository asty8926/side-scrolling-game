class_name ClassBook
extends RefCounted
## Rena's first job (docs/systems/14). Unlock is quest-free at level 15
## [ours]. View and app only; the sim does not branch on class yet.

## Base class written on a new character (Rena).
const RANGER: StringName = &"ranger"
const COMBAT_RANGER: StringName = &"combat_ranger"
const SNIPING_RANGER: StringName = &"sniping_ranger"
const TRAPPING_RANGER: StringName = &"trapping_ranger"
## The three Elsword first jobs, shown in this order in the class window.
const FIRST_JOBS: Array[StringName] = [COMBAT_RANGER, SNIPING_RANGER, TRAPPING_RANGER]
## Quest-free unlock level [ours]. Classic Elsword first job was also 15.
const UNLOCK_LEVEL: int = 15


static func is_known(id: StringName) -> bool:
	return id == RANGER or is_first_job(id)


static func is_first_job(id: StringName) -> bool:
	return FIRST_JOBS.has(id)


static func is_base(id: StringName) -> bool:
	return id == RANGER


## True when this character can pick a first job (base Ranger at the unlock level).
static func can_advance(level: int, id: StringName) -> bool:
	return is_base(id) and level >= UNLOCK_LEVEL


static func label(id: StringName) -> String:
	match id:
		RANGER:
			return "Rena"
		COMBAT_RANGER:
			return "Combat Ranger"
		SNIPING_RANGER:
			return "Sniping Ranger"
		TRAPPING_RANGER:
			return "Trapping Ranger"
	return String(id)


## One-line flavour for the class window [ours], inspired by Elsword's paths.
static func blurb(id: StringName) -> String:
	match id:
		COMBAT_RANGER:
			return "Close-range kicks and aggressive follow-ups."
		SNIPING_RANGER:
			return "Long-range arrows and precise shots."
		TRAPPING_RANGER:
			return "Erendil, the short sword, and traps."
	return ""
