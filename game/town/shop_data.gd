@tool
class_name ShopData
extends Resource
## A shop's stock (docs/systems/11 "Shops"): opened by a dialogue's
## `open_shop` action whose arg is the file name in data/shops.

const DIR: String = "res://data/shops/"

@export var title: String = ""
@export var items: Array[ItemData] = []
## The merchant sells no MP potions (doc 11: MP comes from combat).
@export var allows_mp_potions: bool = false


## data/shops/<id>.tres, or null.
static func for_id(id: StringName) -> ShopData:
	var path: String = DIR + String(id) + ".tres"
	return load(path) as ShopData if ResourceLoader.exists(path) else null


## Problems with this shop, or an empty list.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if title.strip_edges() == "":
		problems.append("a shop needs a title")
	if items.is_empty():
		problems.append("shop %s sells nothing" % title)
	var seen: Dictionary[StringName, bool] = {}
	for item: ItemData in items:
		if item == null:
			problems.append("shop %s has an empty item slot" % title)
			continue
		problems.append_array(item.validate())
		if seen.has(item.id):
			problems.append("shop %s lists %s twice" % [title, item.id])
		seen[item.id] = true
		if not allows_mp_potions and String(item.id).contains("mana_potion"):
			problems.append("shop %s must not sell MP potions (%s)" % [title, item.id])
	return problems
