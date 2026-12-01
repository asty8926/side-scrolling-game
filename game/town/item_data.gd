@tool
class_name ItemData
extends Resource
## One item a shop sells (docs/systems/11 "Shops"). App data only; items are
## kept in the save but do nothing in the sim yet.

enum Kind { CONSUMABLE, WEAPON, ACCESSORY }

@export var id: StringName = &""
@export var display_name: String = ""
@export var kind: Kind = Kind.CONSUMABLE
@export_range(1, 10000000, 1, "suffix:ED") var price: int = 100
@export_multiline var description: String = ""


## Problems with this item, or an empty list.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if id == &"" or display_name.strip_edges() == "":
		problems.append("an item needs an id and a name")
	if price < 1:
		problems.append("item %s needs a price >= 1" % id)
	return problems
