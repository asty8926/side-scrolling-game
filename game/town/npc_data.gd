class_name NpcData
extends Resource
## One town NPC (docs/systems/11-town-npcs-shops.md): who stands where and
## what they say. View and app data only, never read by the sim.

enum Role { MERCHANT, BLACKSMITH, ACCESSORIES, STORY }

## Name above the head.
@export var display_name: String = ""
@export var role: Role = Role.STORY
## Where the NPC stands, in sim units on the town floor.
@export_range(-100000, 100000, 100, "suffix:sub") var x: int = 0
## Body color of the placeholder capsule.
@export var color: Color = Color(0.8, 0.8, 0.8)
## Dialogue lines, shown one at a time (used when `dialogue` is not set).
@export var lines: PackedStringArray = PackedStringArray()
## A dialogue graph with choices, flags and actions; replaces `lines`.
@export var dialogue: DialogueGraph


## Role label under the name.
static func role_name(value: Role) -> String:
	match value:
		Role.MERCHANT:
			return "Merchant"
		Role.BLACKSMITH:
			return "Blacksmith"
		Role.ACCESSORIES:
			return "Accessories"
	return "Elder"


## Problems with this NPC, or an empty list.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if display_name.strip_edges() == "":
		problems.append("an NPC needs a name")
	if dialogue != null:
		for problem: String in dialogue.validate():
			problems.append("%s: %s" % [display_name, problem])
	elif lines.is_empty():
		problems.append("%s has no dialogue lines" % display_name)
	return problems
