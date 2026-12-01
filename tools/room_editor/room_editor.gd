@tool
class_name RoomEditor
extends Node2D
## First version of the room editor (roadmap M2). Open
## tools/room_editor/room_editor.tscn, pick a RoomLayout (data/rooms/*.tres),
## press "Load", drag the platforms, monsters, barriers, door and spawn in the
## 2D view, then press "Save". 1 px = 10 sub; platforms snap to tiers.
## Adding or removing pieces: duplicate or delete a handle node, then Save.
## A new door handle needs its Door (a DoorData, e.g. data/doors/*.tres) set
## in the inspector; Save reports a problem until it has one.

## Editor pixels per sub-unit.
const PX_PER_SUB: float = 0.1
## x positions snap to this many sub-units.
const SNAP_SUB: int = 50

@export var layout: RoomLayout
@export var movement: MovementParams = preload("res://data/characters/ranger_movement.tres")
@export_tool_button("Load", "Load") var load_button: Callable = load_layout
@export_tool_button("Save", "Save") var save_button: Callable = save_layout

## The layout the handles were last loaded from. Save refuses to write any
## other layout (no Load yet, a failed Load, or a different layout picked).
var _loaded: RoomLayout = null
## The tier height the handles were placed with. If movement tuning changes
## it, handle heights no longer map to the authored tiers: Load again first.
var _loaded_tier: int = 0


## Rebuilds the handles from `layout`.
func load_layout() -> void:
	_loaded = null
	if layout == null or movement == null:
		return
	var movement_problems: Array[String] = movement.validate()
	if not movement_problems.is_empty():
		push_error("RoomEditor: the movement params are invalid: %s" % "; ".join(movement_problems))
		return
	if layout.platforms.has(null) or layout.monsters.has(null):
		push_error("RoomEditor: %s has an empty platform or monster entry; fix it in the inspector first" % layout.resource_path)
		return
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var tier: int = layout.tier_height(movement)
	for platform: RoomPlatform in layout.platforms:
		var handle: RoomEditorHandle = _add(RoomEditorHandle.Kind.PLATFORM, platform.x, layout.floor_y + platform.tier * tier)
		handle.width_sub = platform.width
		handle.thickness_sub = platform.thickness
	for spawn: MonsterSpawn in layout.monsters:
		var monster: RoomEditorHandle = _add(RoomEditorHandle.Kind.MONSTER, spawn.x, layout.floor_y)
		monster.character = spawn.character
	for x: int in layout.barriers:
		_add(RoomEditorHandle.Kind.BARRIER, x, layout.floor_y)
	if layout.door != null:
		_add(RoomEditorHandle.Kind.DOOR, layout.door_x, layout.floor_y).door = layout.door
	_add(RoomEditorHandle.Kind.SPAWN, layout.spawn_x, layout.floor_y)
	_loaded = layout
	_loaded_tier = tier
	queue_redraw()


## Writes the handles back into `layout` (in memory). Returns the layout's
## problems; an empty list means it is valid.
func apply_to_layout() -> Array[String]:
	if layout == null or movement == null:
		return ["no layout or movement"] as Array[String]
	if _loaded != layout:
		return ["press Load for this layout first"] as Array[String]
	var movement_problems: Array[String] = movement.validate()
	if not movement_problems.is_empty():
		return movement_problems
	var tier: int = layout.tier_height(movement)
	if tier != _loaded_tier:
		return ["the tier height changed since Load (movement or tier tuning); press Load again"] as Array[String]
	var platforms: Array[RoomPlatform] = []
	var monsters: Array[MonsterSpawn] = []
	var barriers: PackedInt32Array = PackedInt32Array()
	var door: DoorData = null
	var door_problems: Array[String] = []
	for handle: RoomEditorHandle in _handles():
		var x: int = snap_x(handle.position.x)
		match handle.kind:
			RoomEditorHandle.Kind.PLATFORM:
				var platform: RoomPlatform = RoomPlatform.new()
				platform.x = x
				platform.width = handle.width_sub
				platform.thickness = handle.thickness_sub
				platform.tier = maxi(1, roundi((-handle.position.y / PX_PER_SUB - layout.floor_y) / float(tier)))
				platforms.append(platform)
			RoomEditorHandle.Kind.MONSTER:
				var spawn: MonsterSpawn = MonsterSpawn.new()
				spawn.character = handle.character
				spawn.x = x
				monsters.append(spawn)
			RoomEditorHandle.Kind.BARRIER:
				barriers.append(x)
			RoomEditorHandle.Kind.DOOR:
				door_problems.append_array(door_problems_of(handle.door))
				door = handle.door
				layout.door_x = x
			RoomEditorHandle.Kind.SPAWN:
				layout.spawn_x = x
	barriers.sort()
	if not door_problems.is_empty():
		return door_problems
	layout.door = door
	layout.platforms = platforms
	layout.monsters = monsters
	layout.barriers = barriers
	return layout.validate(movement)


## apply_to_layout, then saves the layout file if it is valid.
func save_layout() -> void:
	var problems: Array[String] = apply_to_layout()
	if not problems.is_empty():
		push_warning("RoomEditor: not saved, the room is invalid: %s" % "; ".join(problems))
		return
	var error: Error = ResourceSaver.save(layout)
	if error != OK:
		push_error("RoomEditor: could not save %s (error %d)" % [layout.resource_path, error])
	else:
		print("RoomEditor: saved %s" % layout.resource_path)


## Checks a door handle's DoorData by its fields (DoorData and CharacterData
## are not tool scripts, so their validate() cannot run in the editor).
static func door_problems_of(door: DoorData) -> Array[String]:
	if door == null:
		return ["the door handle needs a DoorData (set its Door in the inspector)"] as Array[String]
	var problems: Array[String] = []
	if door.id == &"":
		problems.append("the door's DoorData needs an id")
	if door.hurtbox == null:
		problems.append("the door's DoorData needs a hurtbox")
	if door.max_hp <= 0:
		problems.append("the door's DoorData needs max_hp > 0")
	if door.resource_path == "" or door.resource_path.contains("::"):
		problems.append("pick a saved door (data/doors/*.tres), not a new embedded DoorData")
	return problems


## Editor x (pixels) to snapped sub-units.
static func snap_x(px: float) -> int:
	return roundi(px / PX_PER_SUB / SNAP_SUB) * SNAP_SUB


func _handles() -> Array[RoomEditorHandle]:
	var out: Array[RoomEditorHandle] = []
	for child: Node in get_children():
		if child is RoomEditorHandle and not child.is_queued_for_deletion():
			out.append(child as RoomEditorHandle)
	return out


func _add(kind: RoomEditorHandle.Kind, x: int, y: int) -> RoomEditorHandle:
	var handle: RoomEditorHandle = RoomEditorHandle.new()
	handle.kind = kind
	var kind_name: String = RoomEditorHandle.Kind.keys()[kind]
	handle.name = "%s%d" % [kind_name.capitalize(), get_child_count()]
	handle.position = Vector2(x * PX_PER_SUB, -y * PX_PER_SUB)
	add_child(handle)
	if Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root != null:
		handle.owner = get_tree().edited_scene_root
	return handle


func _draw() -> void:
	if layout == null:
		return
	var left: float = layout.left * PX_PER_SUB
	var right: float = layout.right * PX_PER_SUB
	var floor_px: float = -layout.floor_y * PX_PER_SUB
	var top_px: float = -layout.top * PX_PER_SUB
	draw_rect(Rect2(left, top_px, right - left, floor_px - top_px), Color(0.2, 0.3, 0.25, 0.25))
	draw_line(Vector2(left, floor_px), Vector2(right, floor_px), Color(0.9, 0.9, 0.9), 4.0)
