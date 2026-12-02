@tool
class_name DungeonData
extends Resource
## One dungeon (docs/systems/09): an ordered list of stage setups, shown in
## the town's dungeon-select list. The last stage is the boss room.
## View and app data; the sim still builds each stage through SimSetup.

@export var id: StringName = &""
@export var display_name: String = ""
## Recommended player level, shown on the select screen. [ours]
@export_range(1, 99, 1) var recommended_level: int = 1
## SimSetup names in order; the last one is the boss stage (no door).
@export var stages: Array[StringName] = []


func first_stage() -> StringName:
	return stages[0] if not stages.is_empty() else &""


func stage_index(setup: StringName) -> int:
	return stages.find(setup)


func is_last_stage(setup: StringName) -> bool:
	var i: int = stages.find(setup)
	return i >= 0 and i == stages.size() - 1


func validate() -> Array[String]:
	var problems: Array[String] = []
	if String(id).is_empty():
		problems.append("id is missing")
	if display_name.strip_edges().is_empty():
		problems.append("display_name is missing")
	if recommended_level < 1:
		problems.append("recommended_level must be >= 1")
	if stages.is_empty():
		problems.append("a dungeon needs at least one stage")
	else:
		var seen: Dictionary[StringName, bool] = {}
		for i: int in stages.size():
			var setup: StringName = stages[i]
			if setup == &"":
				problems.append("stage %d is empty" % (i + 1))
			elif not SimSetup.has_setup(setup):
				problems.append("stage %s is not a known setup" % setup)
			elif seen.has(setup):
				problems.append("stage %s is listed twice" % setup)
			else:
				seen[setup] = true
	return problems
