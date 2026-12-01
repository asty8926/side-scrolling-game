class_name SimSetup
extends RefCounted
## Named ways to build a SimWorld (static data + initial entities), shared by
## the game (SimDriver) and replays, so a replay always rebuilds the same world.
##
## - empty: no room, no fighters (sim core tests).
## - test_room: data/rooms/test_room.tres + data/characters/ranger_movement.tres
##   + data/input_settings.tres, one ranger (data/characters/ranger.tres) for
##   player 0 at the spawn.
## - training: test_room plus a training dummy (data/characters/dummy.tres)
##   standing DUMMY_OFFSET in front of the spawn, facing the player.
## - arena: training plus one Phoru monster (data/characters/phoru.tres) at
##   PHORU_OFFSET. The game starts here.
## - dungeon: data/rooms/dungeon_1.tres, the first dungeon stage: three
##   sub-rooms split by barriers, the DUNGEON_MONSTERS (Phorus, Thief Phorus,
##   Slinger Phorus) that stay dead, and a small door to break at the end.
## - dungeon_2: data/rooms/dungeon_2.tres, stage 2: three sub-rooms, the
##   Phoru Chief in the last one, and a large door.
## - dungeon_3: data/rooms/dungeon_3.tres, the boss room: no barriers and no
##   door; the Phoru King (a placeholder boss) and two Phorus. Beating them
##   ends the dungeon.

const SETUPS: Array[StringName] = [&"empty", &"test_room", &"training", &"arena", &"dungeon", &"dungeon_2", &"dungeon_3"]
## Dungeon stages in order; clearing one loads the next (the last returns to the arena).
const STAGES: Array[StringName] = [&"dungeon", &"dungeon_2", &"dungeon_3"]
const TEST_ROOM: String = "res://data/rooms/test_room.tres"
const DUNGEON_ROOM: String = "res://data/rooms/dungeon_1.tres"
const DUNGEON_ROOM_2: String = "res://data/rooms/dungeon_2.tres"
const PHORU_CHIEF: String = "res://data/characters/phoru_chief.tres"
const DUNGEON_ROOM_3: String = "res://data/rooms/dungeon_3.tres"
const PHORU_KING: String = "res://data/characters/phoru_king.tres"
const THIEF_PHORU: String = "res://data/characters/thief_phoru.tres"
const SLINGER_PHORU: String = "res://data/characters/slinger_phoru.tres"
## Monsters of the first dungeon stage, left to right: [character path, x].
## Sub-rooms (barriers at 9000 and 19000): two, two, then two before the
## door. # ours
const DUNGEON_MONSTERS: Array[Array] = [
	[PHORU, 3000],
	[THIEF_PHORU, 6500],
	[SLINGER_PHORU, 14000],
	[PHORU, 16000],
	[THIEF_PHORU, 23000],
	[SLINGER_PHORU, 26000],
]
## Stage 2 (barriers at 7000 and 16000): two Thief Phorus, a Phoru and a
## Slinger, then a Slinger and the Phoru Chief before the large door. # ours
const DUNGEON_2_MONSTERS: Array[Array] = [
	[THIEF_PHORU, 2000],
	[THIEF_PHORU, 4500],
	[PHORU, 10000],
	[SLINGER_PHORU, 13500],
	[SLINGER_PHORU, 19500],
	[PHORU_CHIEF, 18000],
]
## The boss room: the Phoru King (placeholder boss) with two Phorus. # ours
const DUNGEON_3_MONSTERS: Array[Array] = [
	[PHORU_KING, 10000],
	[PHORU, 4000],
	[PHORU, 15000],
]
const RANGER_MOVEMENT: String = "res://data/characters/ranger_movement.tres"
const INPUT_SETTINGS: String = "res://data/input_settings.tres"
const RANGER: String = "res://data/characters/ranger.tres"
const DUMMY: String = "res://data/characters/dummy.tres"
const PHORU: String = "res://data/characters/phoru.tres"
## Phoru x relative to the spawn in the arena setup. # ours
const PHORU_OFFSET: int = -6000
## Dummy x relative to the spawn. # proposal, tune
const DUMMY_OFFSET: int = 1000


static func has_setup(setup: StringName) -> bool:
	return SETUPS.has(setup)


## Builds a world for `setup`, or null (with an error) when unknown or invalid.
static func create(setup: StringName, world_seed: int) -> SimWorld:
	match setup:
		&"empty":
			return SimWorld.new(world_seed)
		&"test_room":
			return _test_room(world_seed)
		&"training":
			return _training(world_seed)
		&"arena":
			return _arena(world_seed)
		&"dungeon":
			return _dungeon(world_seed)
		&"dungeon_2":
			return _dungeon(world_seed, DUNGEON_ROOM_2, DUNGEON_2_MONSTERS)
		&"dungeon_3":
			return _dungeon(world_seed, DUNGEON_ROOM_3, DUNGEON_3_MONSTERS)
	push_error("SimSetup: unknown setup '%s'" % setup)
	return null


static func _test_room(world_seed: int, room_path: String = TEST_ROOM) -> SimWorld:
	var room: RoomLayout = load(room_path) as RoomLayout
	var movement: MovementParams = load(RANGER_MOVEMENT) as MovementParams
	var settings: InputSettings = load(INPUT_SETTINGS) as InputSettings
	if room == null or movement == null or settings == null:
		push_error("SimSetup: cannot load %s, %s or %s" % [room_path, RANGER_MOVEMENT, INPUT_SETTINGS])
		return null
	var world: SimWorld = SimWorld.new(world_seed)
	var problems: Array[String] = world.configure(room, movement, settings)
	if not problems.is_empty():
		push_error("SimSetup: invalid test room data: %s" % "; ".join(problems))
		return null
	var ranger: int = world.add_character(load(RANGER) as CharacterData)
	if ranger < 0 or world.add_fighter(0, ranger) < 0:
		push_error("SimSetup: cannot add the ranger from %s" % RANGER)
		return null
	world.fighters[0].home_x = world.fighters[0].x  # respawn point
	return world


static func _training(world_seed: int) -> SimWorld:
	var world: SimWorld = _test_room(world_seed)
	if world == null:
		return null
	var dummy: int = world.add_character(load(DUMMY) as CharacterData)
	var id: int = world.add_fighter(SimFighter.NO_PLAYER, dummy) if dummy >= 0 else -1
	if id < 0:
		push_error("SimSetup: cannot add the training dummy from %s" % DUMMY)
		return null
	var fighter: SimFighter = world.fighters[world.fighters.size() - 1]
	fighter.x = world.room.spawn_x + DUMMY_OFFSET
	fighter.home_x = fighter.x
	fighter.facing = SimFighter.LEFT
	return world


## The training room plus one Phoru (the first monster, SimAI WALKER) to the
## left of the spawn (the dummy is on the right). It walks up, telegraphs, scratches, dies and respawns.
static func _arena(world_seed: int) -> SimWorld:
	var world: SimWorld = _training(world_seed)
	if world == null:
		return null
	if add_monster_at(world, PHORU, world.room.spawn_x + PHORU_OFFSET) == null:
		push_error("SimSetup: cannot add the Phoru from %s" % PHORU)
		return null
	return world


## The stage after `setup` in STAGES, or &"" after the last (or outside a dungeon).
static func next_stage(setup: StringName) -> StringName:
	var i: int = STAGES.find(setup)
	return STAGES[i + 1] if i >= 0 and i + 1 < STAGES.size() else &""


## A dungeon stage: clear each sub-room (its barrier opens), then break the
## door at the end.
static func _dungeon(world_seed: int, room_path: String = DUNGEON_ROOM, monsters: Array[Array] = DUNGEON_MONSTERS) -> SimWorld:
	var world: SimWorld = _test_room(world_seed, room_path)
	if world == null:
		return null
	for entry: Array in monsters:
		var path: String = entry[0]
		var x: int = entry[1]
		if add_monster_at(world, path, x) == null:
			push_error("SimSetup: cannot add a monster from %s" % path)
			return null
	if world.room.door != null and add_door(world) == null:
		push_error("SimSetup: cannot add the door of %s" % room_path)
		return null
	return world


## Adds the room's door (RoomLayout.door) at door_x, facing the spawn.
static func add_door(world: SimWorld) -> SimFighter:
	var index: int = world.add_character(world.room.door)
	if index < 0 or world.add_fighter(SimFighter.NO_PLAYER, index) < 0:
		return null
	var door: SimFighter = world.fighters[world.fighters.size() - 1]
	door.x = world.room.door_x
	door.home_x = door.x
	door.facing = SimFighter.LEFT
	return door


## Adds the monster from `path` at `x`, facing the spawn. Returns it or null.
static func add_monster_at(world: SimWorld, path: String, x: int) -> SimFighter:
	var data: CharacterData = load(path) as CharacterData
	if world == null or data == null:
		return null
	var index: int = -1
	for i: int in world.characters.size():
		if world.characters[i].id == data.id:
			index = i
			break
	if index < 0:
		index = world.add_character(data)
	if index < 0 or world.add_fighter(SimFighter.NO_PLAYER, index) < 0:
		return null
	var fighter: SimFighter = world.fighters[world.fighters.size() - 1]
	fighter.x = x
	fighter.home_x = x
	fighter.facing = SimFighter.LEFT if x > world.room.spawn_x else SimFighter.RIGHT
	return fighter


## Places another training dummy at `x` (facing the spawn). Used by tests for
## multi-target `>>WX`. Returns the new fighter, or null on failure.
static func add_dummy_at(world: SimWorld, x: int) -> SimFighter:
	if world == null or world.characters.is_empty():
		return null
	var dummy_index: int = -1
	for i: int in world.characters.size():
		if world.characters[i].id == &"dummy":
			dummy_index = i
			break
	if dummy_index < 0:
		dummy_index = world.add_character(load(DUMMY) as CharacterData)
	if dummy_index < 0 or world.add_fighter(SimFighter.NO_PLAYER, dummy_index) < 0:
		return null
	var fighter: SimFighter = world.fighters[world.fighters.size() - 1]
	fighter.x = x
	fighter.home_x = x
	fighter.facing = SimFighter.LEFT if x > world.room.spawn_x else SimFighter.RIGHT
	return fighter
