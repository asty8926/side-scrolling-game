@tool
class_name MonsterSpawn
extends Resource
## One monster placed in a dungeon room (RoomLayout.monsters): which monster
## and where it stands on the floor. It faces the room's spawn.

## The monster's data (data/characters/*.tres).
@export var character: CharacterData
## Floor x where it starts (and returns to). # ours
@export_range(-100000, 100000, 100, "suffix:sub") var x: int = 0


func validate() -> Array[String]:
	var problems: Array[String] = []
	if character == null:
		problems.append("character is missing")
	return problems
