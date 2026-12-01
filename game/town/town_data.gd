class_name TownData
extends Resource
## The town (docs/systems/11): its room, NPCs and the dungeon gate. View and
## app data; the sim only sees the room layout.

@export var title: String = "Town"
## The walkable room (platforms allowed, no monsters, no door).
@export var room: RoomLayout
@export var npcs: Array[NpcData] = []
## The gate to the dungeon: walking into it starts stage 1.
@export_range(-100000, 100000, 100, "suffix:sub") var gate_x: int = 0
## How close the player must stand to talk to an NPC or use the gate.
@export_range(100, 5000, 100, "suffix:sub") var talk_range: int = 1200


## Problems with the town data, or an empty list.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if room == null:
		problems.append("the town needs a room")
		return problems
	if not room.monsters.is_empty() or room.door != null or not room.barriers.is_empty():
		problems.append("the town room has no monsters, door or barriers")
	if gate_x <= room.left or gate_x >= room.right:
		problems.append("the gate must be inside the room")
	if npcs.size() < 3 or npcs.size() > 4:
		problems.append("the town has 3-4 NPCs (docs/systems/11)")
	for npc: NpcData in npcs:
		if npc == null:
			problems.append("an empty NPC slot")
			continue
		problems.append_array(npc.validate())
		if npc.x <= room.left or npc.x >= room.right:
			problems.append("%s stands outside the room" % npc.display_name)
	return problems


## The NPC within talk_range of `x` (the closest), or null.
func npc_near(x: int) -> NpcData:
	var best: NpcData = null
	var best_distance: int = talk_range + 1
	for npc: NpcData in npcs:
		var distance: int = absi(npc.x - x)
		if distance <= talk_range and distance < best_distance:
			best = npc
			best_distance = distance
	return best


## Whether `x` is at the dungeon gate.
func at_gate(x: int) -> bool:
	return absi(x - gate_x) <= talk_range / 2
