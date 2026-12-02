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
##   sub-rooms split by barriers, the room's monsters (Phorus, Thief Phorus,
##   Slinger Phorus) that stay dead, and a small door to break at the end.
##   Every dungeon room lists its monsters in RoomLayout.monsters.
## - dungeon_2: data/rooms/dungeon_2.tres, stage 2: three sub-rooms, the
##   Phoru Chief in the last one, and a large door.
## - dungeon_3: data/rooms/dungeon_3.tres, the boss room: no barriers and no
##   door; the Phoru King and two Phorus. Beating them ends the dungeon.
## - pine_1 / pine_2 / pine_3: Pine Hollow, a second early dungeon that reuses
##   the same monsters. The Phoru Chief is the last-stage boss.
## - town: data/rooms/town.tres with the ranger only; NPCs, dialogue and the
##   dungeon gate come from data/town/town.tres on the view side (TownView).
const SETUPS: Array[StringName] = [&"empty", &"test_room", &"training", &"arena", &"dungeon", &"dungeon_2", &"dungeon_3", &"pine_1", &"pine_2", &"pine_3", &"town"]
## Dungeon stages in order for Forest Road (kept for older callers). Prefer
## DungeonData.stages via list_dungeons() / dungeon_for().
const STAGES: Array[StringName] = [&"dungeon", &"dungeon_2", &"dungeon_3"]
## Dungeon catalog shown at the town gate (docs/systems/09, 11).
const DUNGEON_PATHS: Array[String] = ["res://data/dungeons/forest_road.tres", "res://data/dungeons/pine_hollow.tres"]
## Assigned Special Active ids for skill keys 1-4 (set from the character
## save at play time). Empty: each skill uses the button on its MoveData.
static var skill_loadout: Array[StringName] = []


static func set_skill_loadout(slots: Array[StringName]) -> void:
	skill_loadout = slots.duplicate()


static func reset_skill_loadout() -> void:
	skill_loadout = []


## Attack and max HP added to the ranger from equipped gear (0 = no bonus).
static var bonus_attack: int = 0
static var bonus_max_hp: int = 0


static func set_gear_bonus(attack: int, max_hp: int) -> void:
	bonus_attack = attack
	bonus_max_hp = max_hp


static func reset_gear_bonus() -> void:
	bonus_attack = 0
	bonus_max_hp = 0


## Attack and max HP already added to the ranger in `world` (0 if none).
static func applied_gear_bonus(world: SimWorld) -> Vector2i:
	if world == null:
		return Vector2i.ZERO
	var base: CharacterData = load(RANGER) as CharacterData
	if base == null:
		return Vector2i.ZERO
	for data: CharacterData in world.characters:
		if data.id == &"ranger":
			return Vector2i(data.attack - base.attack, data.max_hp - base.max_hp)
	return Vector2i.ZERO


static func apply_gear_bonus(world: SimWorld) -> void:
	if world == null:
		return
	var base: CharacterData = load(RANGER) as CharacterData
	if base == null:
		return
	for i: int in world.characters.size():
		var data: CharacterData = world.characters[i]
		if data.id != &"ranger":
			continue
		var copy: CharacterData = base.duplicate() as CharacterData
		copy.attack += bonus_attack
		copy.max_hp += bonus_max_hp
		var old_max: int = data.max_hp
		world.characters[i] = copy
		for fighter: SimFighter in world.fighters:
			if fighter.character == i:
				if fighter.hp >= old_max:
					fighter.hp = copy.max_hp
				else:
					fighter.hp = mini(fighter.hp, copy.max_hp)
		return


const TEST_ROOM: String = "res://data/rooms/test_room.tres"
## The town (docs/systems/11): its room alone is the sim; NPCs and the gate are view data.
const TOWN: String = "res://data/town/town.tres"
const TOWN_ROOM: String = "res://data/rooms/town.tres"
const DUNGEON_ROOM: String = "res://data/rooms/dungeon_1.tres"
const DUNGEON_ROOM_2: String = "res://data/rooms/dungeon_2.tres"
const PHORU_CHIEF: String = "res://data/characters/phoru_chief.tres"
const DUNGEON_ROOM_3: String = "res://data/rooms/dungeon_3.tres"
const PINE_ROOM_1: String = "res://data/rooms/pine_1.tres"
const PINE_ROOM_2: String = "res://data/rooms/pine_2.tres"
const PINE_ROOM_3: String = "res://data/rooms/pine_3.tres"
const PHORU_KING: String = "res://data/characters/phoru_king.tres"
const THIEF_PHORU: String = "res://data/characters/thief_phoru.tres"
const SLINGER_PHORU: String = "res://data/characters/slinger_phoru.tres"
const TREE_KNIGHT: String = "res://data/characters/tree_knight.tres"
const APPLE_MONG: String = "res://data/characters/apple_mong.tres"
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
			return _dungeon(world_seed, DUNGEON_ROOM_2)
		&"dungeon_3":
			return _dungeon(world_seed, DUNGEON_ROOM_3)
		&"pine_1":
			return _dungeon(world_seed, PINE_ROOM_1)
		&"pine_2":
			return _dungeon(world_seed, PINE_ROOM_2)
		&"pine_3":
			return _dungeon(world_seed, PINE_ROOM_3)
		&"town":
			return _test_room(world_seed, TOWN_ROOM)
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
	apply_gear_bonus(world)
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


## Every valid dungeon in catalog order.
static func list_dungeons() -> Array[DungeonData]:
	var listed: Array[DungeonData] = []
	for path: String in DUNGEON_PATHS:
		var dungeon: DungeonData = load(path) as DungeonData
		if dungeon == null:
			push_error("SimSetup: cannot load dungeon %s" % path)
			continue
		var problems: Array[String] = dungeon.validate()
		if not problems.is_empty():
			push_error("SimSetup: invalid dungeon %s: %s" % [path, "; ".join(problems)])
			continue
		listed.append(dungeon)
	return listed


## The dungeon that contains `setup`, or null.
static func dungeon_for(setup: StringName) -> DungeonData:
	for dungeon: DungeonData in list_dungeons():
		if dungeon.stage_index(setup) >= 0:
			return dungeon
	return null


## True when `setup` is a dungeon stage.
static func is_dungeon(setup: StringName) -> bool:
	return dungeon_for(setup) != null or STAGES.has(setup)


## 0-based index of `setup` in its dungeon, or -1.
static func stage_index(setup: StringName) -> int:
	var dungeon: DungeonData = dungeon_for(setup)
	if dungeon != null:
		return dungeon.stage_index(setup)
	return STAGES.find(setup)


## The stage after `setup` in its dungeon, or &"" after the last (or outside a dungeon).
static func next_stage(setup: StringName) -> StringName:
	var dungeon: DungeonData = dungeon_for(setup)
	if dungeon != null:
		var i: int = dungeon.stage_index(setup)
		return dungeon.stages[i + 1] if i >= 0 and i + 1 < dungeon.stages.size() else &""
	var i: int = STAGES.find(setup)
	return STAGES[i + 1] if i >= 0 and i + 1 < STAGES.size() else &""


## A dungeon stage: clear each sub-room (its barrier opens), then break the
## door at the end.
static func _dungeon(world_seed: int, room_path: String = DUNGEON_ROOM) -> SimWorld:
	var world: SimWorld = _test_room(world_seed, room_path)
	if world == null:
		return null
	for spawn: MonsterSpawn in world.room.monsters:
		if add_monster(world, spawn.character, spawn.x) == null:
			push_error("SimSetup: cannot add monster %s at %d in %s" % [spawn.character.id if spawn.character != null else &"?", spawn.x, room_path])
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
	return add_monster(world, load(path) as CharacterData, x)


## Adds the monster `data` at `x`, facing the spawn. Returns it or null.
static func add_monster(world: SimWorld, data: CharacterData, x: int) -> SimFighter:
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
