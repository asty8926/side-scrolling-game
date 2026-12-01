extends GutTest
## The room editor (tools/room_editor) round-trips a RoomLayout through
## draggable handles and writes moved pieces back into the layout.


func _editor(path: String = SimSetup.DUNGEON_ROOM) -> RoomEditor:
	var editor: RoomEditor = (load("res://tools/room_editor/room_editor.tscn") as PackedScene).instantiate() as RoomEditor
	add_child_autofree(editor)
	editor.layout = (load(path) as RoomLayout).duplicate(true) as RoomLayout
	editor.load_layout()
	return editor


func _of(editor: RoomEditor, kind: RoomEditorHandle.Kind) -> Array[RoomEditorHandle]:
	var out: Array[RoomEditorHandle] = []
	for child: Node in editor.get_children():
		if child is RoomEditorHandle and (child as RoomEditorHandle).kind == kind:
			out.append(child as RoomEditorHandle)
	return out


func test_loading_makes_a_handle_per_piece() -> void:
	var editor: RoomEditor = _editor()
	var room: RoomLayout = editor.layout
	assert_eq(_of(editor, RoomEditorHandle.Kind.PLATFORM).size(), room.platforms.size())
	assert_eq(_of(editor, RoomEditorHandle.Kind.MONSTER).size(), room.monsters.size())
	assert_eq(_of(editor, RoomEditorHandle.Kind.BARRIER).size(), room.barriers.size())
	assert_eq(_of(editor, RoomEditorHandle.Kind.DOOR).size(), 1)
	assert_eq(_of(editor, RoomEditorHandle.Kind.SPAWN).size(), 1)


func test_saving_unchanged_handles_keeps_the_room() -> void:
	var editor: RoomEditor = _editor()
	var before: RoomLayout = (load(SimSetup.DUNGEON_ROOM) as RoomLayout)
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	var room: RoomLayout = editor.layout
	assert_eq(room.barriers, before.barriers)
	assert_eq(room.door_x, before.door_x)
	assert_eq(room.spawn_x, before.spawn_x)
	for i: int in room.platforms.size():
		assert_eq(room.platforms[i].x, before.platforms[i].x)
		assert_eq(room.platforms[i].tier, before.platforms[i].tier)
		assert_eq(room.platforms[i].width, before.platforms[i].width)
	for i: int in room.monsters.size():
		assert_eq(room.monsters[i].x, before.monsters[i].x)
		assert_eq(room.monsters[i].character, before.monsters[i].character)


func test_moved_pieces_are_written_back_snapped() -> void:
	var editor: RoomEditor = _editor()
	var monster: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.MONSTER)[0]
	monster.position.x = 412.0
	var platform: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.PLATFORM)[0]
	var tier: int = editor.layout.tier_height(editor.movement)
	platform.position.y = -(editor.layout.floor_y + 2 * tier) * RoomEditor.PX_PER_SUB - 3.0
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	assert_eq(editor.layout.monsters[0].x, 4100, "412 px = 4120 sub, snapped to 50")
	assert_eq(editor.layout.platforms[0].tier, 2, "snaps to the nearest tier")


func test_an_invalid_room_is_reported() -> void:
	var editor: RoomEditor = _editor()
	var monster: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.MONSTER)[0]
	monster.position.x = (editor.layout.door_x + 1000) * RoomEditor.PX_PER_SUB
	assert_string_contains("; ".join(editor.apply_to_layout()), "left of the door")


func test_a_deleted_handle_removes_the_piece() -> void:
	var editor: RoomEditor = _editor(SimSetup.DUNGEON_ROOM_3)
	var count: int = editor.layout.monsters.size()
	var monster: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.MONSTER)[1]
	editor.remove_child(monster)
	monster.free()
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	assert_eq(editor.layout.monsters.size(), count - 1)


func test_platform_thickness_survives_load_and_save() -> void:
	var editor: RoomEditor = _editor()
	editor.layout.platforms[0].thickness = 650
	editor.load_layout()
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	assert_eq(editor.layout.platforms[0].thickness, 650)


func test_deleting_the_door_handle_removes_the_door() -> void:
	var editor: RoomEditor = _editor()
	var door: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.DOOR)[0]
	editor.remove_child(door)
	door.free()
	editor.apply_to_layout()
	assert_null(editor.layout.door, "no door handle, no door")


func test_a_room_with_an_empty_entry_is_not_loaded() -> void:
	var editor: RoomEditor = _editor()
	var handles: int = editor.get_child_count()
	editor.layout.platforms.append(null)
	editor.load_layout()
	assert_push_error("empty platform or monster entry")
	assert_eq(editor.get_child_count(), handles, "the old handles stay, so Save cannot drop pieces")


func test_the_resources_the_editor_calls_are_tool_scripts() -> void:
	for script: Script in [RoomLayout, RoomPlatform, MovementParams, MonsterSpawn] as Array[Script]:
		assert_true(script.is_tool(), "%s must be @tool so the editor can call it" % script.resource_path)


func test_save_before_load_changes_nothing() -> void:
	var editor: RoomEditor = (load("res://tools/room_editor/room_editor.tscn") as PackedScene).instantiate() as RoomEditor
	add_child_autofree(editor)
	editor.layout = (load(SimSetup.DUNGEON_ROOM) as RoomLayout).duplicate(true) as RoomLayout
	var platforms: int = editor.layout.platforms.size()
	assert_false(editor.apply_to_layout().is_empty(), "no Load yet, so no save")
	assert_eq(editor.layout.platforms.size(), platforms)
	assert_not_null(editor.layout.door)


func test_save_after_a_failed_load_of_another_layout_changes_nothing() -> void:
	var editor: RoomEditor = _editor()
	var other: RoomLayout = (load(SimSetup.DUNGEON_ROOM) as RoomLayout).duplicate(true) as RoomLayout
	other.monsters.append(null)
	var monsters: int = other.monsters.size()
	editor.layout = other
	editor.load_layout()
	assert_push_error("empty platform or monster entry")
	assert_false(editor.apply_to_layout().is_empty(), "the old handles must not be written into the new layout")
	assert_eq(other.monsters.size(), monsters)


func test_picking_another_layout_needs_a_new_load() -> void:
	var editor: RoomEditor = _editor()
	editor.layout = (load(SimSetup.DUNGEON_ROOM) as RoomLayout).duplicate(true) as RoomLayout
	assert_false(editor.apply_to_layout().is_empty())
	editor.load_layout()
	assert_eq(editor.apply_to_layout(), [] as Array[String])


func test_invalid_movement_is_refused_before_anything_changes() -> void:
	var editor: RoomEditor = _editor()
	var handles: int = editor.get_child_count()
	var broken: MovementParams = editor.movement.duplicate() as MovementParams
	broken.gravity = 0
	editor.movement = broken
	editor.load_layout()
	assert_push_error("movement params are invalid")
	assert_eq(editor.get_child_count(), handles, "Load keeps the handles")
	assert_false(editor.apply_to_layout().is_empty(), "Save refuses too")


func test_the_door_handle_carries_the_room_door() -> void:
	var editor: RoomEditor = _editor()
	var door: DoorData = editor.layout.door
	assert_eq(_of(editor, RoomEditorHandle.Kind.DOOR)[0].door, door)
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	assert_eq(editor.layout.door, door)


func test_a_new_door_handle_without_data_is_a_problem() -> void:
	var editor: RoomEditor = _editor()
	var handle: RoomEditorHandle = _of(editor, RoomEditorHandle.Kind.DOOR)[0]
	handle.door = null
	assert_false(editor.apply_to_layout().is_empty(), "a door handle needs its DoorData")
	var large: DoorData = load("res://data/doors/door_large.tres") as DoorData
	handle.door = large
	assert_eq(editor.apply_to_layout(), [] as Array[String])
	assert_eq(editor.layout.door, large, "Save applies the handle's door")


func test_a_tier_height_change_needs_a_new_load() -> void:
	var editor: RoomEditor = _editor()
	var tiers: Array[int] = []
	for platform: RoomPlatform in editor.layout.platforms:
		tiers.append(platform.tier)
	var lower: MovementParams = editor.movement.duplicate() as MovementParams
	lower.jump_velocity = editor.movement.jump_velocity / 2
	editor.movement = lower
	assert_false(editor.apply_to_layout().is_empty(), "handle heights no longer match the tiers")
	for i: int in tiers.size():
		assert_eq(editor.layout.platforms[i].tier, tiers[i], "the authored tiers are untouched")
	editor.load_layout()
	assert_eq(editor.apply_to_layout(), [] as Array[String], "a fresh Load maps them again")


func test_a_new_empty_door_data_is_a_problem() -> void:
	var editor: RoomEditor = _editor()
	_of(editor, RoomEditorHandle.Kind.DOOR)[0].door = DoorData.new()
	var problems: String = "; ".join(editor.apply_to_layout())
	assert_string_contains(problems, "needs an id")
	assert_string_contains(problems, "needs a hurtbox")


func test_the_shipped_doors_pass_the_editor_check() -> void:
	for path: String in ["res://data/doors/door_small.tres", "res://data/doors/door_large.tres"]:
		assert_eq(RoomEditor.door_problems_of(load(path) as DoorData), [] as Array[String], path)
