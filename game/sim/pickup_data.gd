class_name PickupData
extends Resource
## A recovery item a monster can drop in a dungeon (ElWiki Power-ups,
## "Recovery Items": food heals a share of HP, fruit restores MP; they only
## appear in dungeons and fields). The player picks it up by walking over it.

enum Kind {
	## Heals `amount` percent of max HP (Egg 10%, Seasoned Chicken 25%...).
	HP_PERCENT,
	## Restores `amount` MP (Blueberry 50, Pear 100...).
	MP,
}

@export var id: StringName = &""
@export var kind: Kind = Kind.HP_PERCENT
@export_range(1, 1000, 1) var amount: int = 10
## View-only look.
@export var color: Color = Color.WHITE


func validate() -> Array[String]:
	var problems: Array[String] = []
	if id == &"":
		problems.append("pickup id is empty")
	if amount < 1 or (kind == Kind.HP_PERCENT and amount > 100):
		problems.append("pickup amount must be >= 1 (and <= 100 for HP_PERCENT)")
	return problems
