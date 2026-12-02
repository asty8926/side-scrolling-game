class_name TownView
extends Node3D
## The town's view side (docs/systems/11): NPC placeholders with name and role
## labels, a "talk" prompt near an NPC, a dialogue box (one line per press;
## the sim pauses while it is open), and the dungeon gate at the east end, which opens the dungeon-select list.
## Only active in the town setup; never writes to the sim.

@export var driver: SimDriver
## Town data (NPCs, gate); tests may swap it.
@export var town: TownData

const TOWN_PATH: String = SimSetup.TOWN

var _npc_root: Node3D
var _gate: MeshInstance3D
var _ui: CanvasLayer
var _prompt: Label
var _box: PanelContainer
var _speaker: Label
var _line: Label
var _talking: NpcData = null
var _line_index: int = 0
var _runner: DialogueRunner = null
var _shop: ShopView
var _select: DungeonSelectView
## Where shop purchases are saved (tests point it at a scratch file).
var save_path: String = ""
var _choice: int = 0
## Dialogue flags set this session (set_flag actions); shared by every NPC.
var flags: Dictionary[StringName, bool] = {}
## The gate started a transition that has not failed (no second attempt).
var _gate_used: bool = false
## After a failed transition, the player must step off the gate before it
## tries again (no retry every tick while standing on it).
var _gate_wait_exit: bool = false
## Quest accept or turn-in writes that have not landed yet, keyed by save path
## (retried each frame; reapplied on a fresh load so a later purchase is kept).
var _pending_quest_actions: Dictionary[String, StringName] = {}
var _pending_quest_ids: Dictionary[String, StringName] = {}


func _ready() -> void:
	if driver == null:
		return
	if not driver.is_node_ready():
		await driver.ready
	if driver.setup != &"town":
		return
	if town == null:
		town = load(TOWN_PATH) as TownData
	if town == null or not town.validate().is_empty():
		push_error("TownView: invalid town data %s: %s" % [TOWN_PATH, "; ".join(town.validate() if town != null else ["missing"])])
		town = null
		return
	_build()
	driver.ticked.connect(_on_ticked)
	driver.setup_change_failed.connect(_on_setup_change_failed)
	_on_ticked(driver.world.tick)


## The NPC being talked to, or null (public for tests).
func talking_to() -> NpcData:
	return _talking


## The dialogue line on screen ("" when closed).
func shown_line() -> String:
	return _line.text if _talking != null else ""


## The prompt under the player ("" when hidden).
func prompt_text() -> String:
	return _prompt.text if _prompt.visible else ""


## The highlighted choice while a choice is on screen (public for tests).
func choice_index() -> int:
	return _choice


## Moves the choice highlight by `step`, wrapping around.
func move_choice(step: int) -> void:
	if _runner == null or _runner.current() == null or _runner.current().kind != DialogueNode.Kind.CHOICE:
		return
	var count: int = _runner.current().choices.size()
	_choice = posmod(_choice + step, count)
	_show_node()


## Talks to the nearby NPC, or shows the next line (or picks the highlighted
## choice), or closes the box.
func interact() -> void:
	if town == null:
		return
	if select_open():
		confirm_dungeon()
		return
	if _shop != null and _shop.is_open():
		_shop.confirm()
		if not _shop.is_open():
			_close()
		return
	if _runner != null:
		_runner.advance(_choice)
		_choice = 0
		if _runner.is_done():
			var requests: PackedStringArray = _runner.requests
			_close()
			_apply_requests(requests)
		else:
			_show_node()
		return
	if _talking != null:
		_line_index += 1
		if _line_index >= _talking.lines.size():
			_close()
		else:
			_line.text = _talking.lines[_line_index]
		return
	var npc: NpcData = town.npc_near(_player_x())
	if npc == null:
		return
	if npc.dialogue != null:
		_sync_quest_flags()
		var runner: DialogueRunner = DialogueRunner.new(npc.dialogue, flags)
		if runner.is_done():
			return
		_runner = runner
		_choice = 0
	_talking = npc
	_line_index = 0
	_speaker.text = "%s  -  %s" % [npc.display_name, NpcData.role_name(npc.role)]
	if _runner != null:
		_show_node()
	else:
		_line.text = npc.lines[0]
	_box.visible = true
	_prompt.visible = false
	driver.hold_pause(&"talk", true)


## The shop window (public for tests).
func shop_view() -> ShopView:
	return _shop


## The dungeon-select window (public for tests).
func dungeon_select() -> DungeonSelectView:
	return _select


## Whether the dungeon-select list is on screen.
func select_open() -> bool:
	return _select != null and _select.is_open()


## Opens the dungeon list; the sim waits while it is open.
func open_dungeon_select() -> void:
	var dungeons: Array[DungeonData] = SimSetup.list_dungeons()
	if dungeons.is_empty():
		push_warning("TownView: no dungeons to enter")
		# Same retry rule as a failed transition: step off before trying again,
		# so a missing catalog does not warn every tick while standing on the gate.
		_gate_wait_exit = true
		return
	_select.open(dungeons)
	_prompt.visible = false
	driver.hold_pause(&"talk", true)


## Confirms the highlighted dungeon and starts its first stage.
func confirm_dungeon() -> bool:
	if not select_open():
		return false
	_retry_quest_write()
	if _pending_quest_actions.has(_slot_path()):
		push_warning("TownView: cannot enter a dungeon until the hunt is saved")
		return false
	var dungeon: DungeonData = _select.current()
	if dungeon == null or dungeon.first_stage() == &"":
		return false
	_select.close()
	_gate_used = true
	driver.hold_pause(&"talk", false)
	driver.discard_buffered_input()
	driver.change_setup(dungeon.first_stage())
	return true


## Closes the list without entering; the player must step off the gate first.
func close_dungeon_select() -> void:
	if not select_open():
		return
	_select.close()
	_gate_wait_exit = true
	driver.hold_pause(&"talk", false)
	driver.discard_buffered_input()


func _slot_path() -> String:
	return save_path if save_path != "" else SaveGame.default_path


func _slot_save() -> SaveGame:
	if not SaveGame.exists(_slot_path()):
		return SaveGame.new()
	return SaveGame.load_from(_slot_path())


func _retry_quest_write() -> void:
	for path: String in _pending_quest_actions.keys():
		_retry_quest_write_path(path)


func _retry_quest_write_path(path: String) -> void:
	if not _pending_quest_actions.has(path):
		return
	var action: StringName = _pending_quest_actions[path]
	var quest_id: StringName = _pending_quest_ids[path]
	var save: SaveGame = SaveGame.load_from(path)
	if save.rejected or not save.is_playable():
		push_warning("TownView: cannot write quest to %s" % path)
		return
	var applied: bool = false
	if action == &"accept_quest":
		applied = QuestBook.accept(save, quest_id) or QuestBook.is_active(save, quest_id)
	elif action == &"turn_in_quest":
		applied = QuestBook.turn_in(save, quest_id) or QuestBook.is_done(save, quest_id)
	if not applied:
		push_warning("TownView: cannot apply pending quest %s to %s" % [quest_id, path])
		return
	if save.save_to(path) != OK:
		push_warning("TownView: cannot write quest to %s" % path)
		return
	_pending_quest_actions.erase(path)
	_pending_quest_ids.erase(path)


func _process(_delta: float) -> void:
	_retry_quest_write()


func _exit_tree() -> void:
	_retry_quest_write()


func _sync_quest_flags() -> void:
	_retry_quest_write()
	var path: String = _slot_path()
	if _pending_quest_actions.has(path):
		var pending: SaveGame = SaveGame.load_from(path)
		if not pending.rejected and pending.is_playable():
			var action: StringName = _pending_quest_actions[path]
			var quest_id: StringName = _pending_quest_ids[path]
			if action == &"accept_quest":
				QuestBook.accept(pending, quest_id)
			elif action == &"turn_in_quest":
				QuestBook.turn_in(pending, quest_id)
			QuestBook.sync_flags(pending, flags)
		return
	var save: SaveGame = _slot_save()
	if save.rejected or not save.is_playable():
		return
	QuestBook.sync_flags(save, flags)


func _apply_requests(requests: PackedStringArray) -> void:
	var wrote: bool = false
	var path: String = _slot_path()
	var save: SaveGame = _slot_save()
	var quest_action: StringName = &""
	var quest_id: StringName = &""
	for request: String in requests:
		if request.begins_with("open_shop:"):
			open_shop(StringName(request.trim_prefix("open_shop:")))
			continue
		if ReplayRecorder.is_active():
			continue
		if save.rejected or not save.is_playable():
			continue
		if request.begins_with("accept_quest:"):
			quest_id = StringName(request.trim_prefix("accept_quest:"))
			if QuestBook.accept(save, quest_id):
				wrote = true
				quest_action = &"accept_quest"
		elif request.begins_with("turn_in_quest:"):
			quest_id = StringName(request.trim_prefix("turn_in_quest:"))
			if QuestBook.turn_in(save, quest_id):
				wrote = true
				quest_action = &"turn_in_quest"
	if wrote:
		if save.save_to(path) != OK:
			_pending_quest_actions[path] = quest_action
			_pending_quest_ids[path] = quest_id
			push_warning("TownView: cannot write quest to %s" % path)
			QuestBook.sync_flags(save, flags)
		else:
			_pending_quest_actions.erase(path)
			_pending_quest_ids.erase(path)
			_sync_quest_flags()


## Opens the shop `id` (data/shops/<id>.tres); the sim waits while it is open.
func open_shop(id: StringName) -> void:
	var stock: ShopData = ShopData.for_id(id)
	if stock == null or not stock.validate().is_empty():
		push_warning("TownView: cannot open shop %s" % id)
		return
	_shop.save_path = save_path
	_shop.open(stock)
	_prompt.visible = false
	driver.hold_pause(&"talk", true)


func _show_node() -> void:
	var shown: DialogueNode = _runner.current()
	var text: String = shown.text
	if shown.kind == DialogueNode.Kind.CHOICE:
		for i: int in shown.choices.size():
			text += "\n%s %s" % ["▶" if i == _choice else "  ", shown.choices[i]]
	_line.text = text


func _on_shop_closed() -> void:
	# Automatic close (a character switch) must also release the talk pause.
	_close()


func _close() -> void:
	_talking = null
	_runner = null
	_box.visible = false
	driver.hold_pause(&"talk", false)
	# The press that closed the box must not kick on the next tick.
	driver.discard_buffered_input()


func _unhandled_input(event: InputEvent) -> void:
	if town == null or event.is_echo():
		return
	if driver.is_paused_by(&"menu"):
		return  # the pause menu is open: nothing reaches the talk below it
	if select_open():
		var handled: bool = true
		if event.is_action_pressed(&"up") or event.is_action_pressed(&"down"):
			_select.move(-1 if event.is_action_pressed(&"up") else 1)
		elif event.is_action_pressed(&"attack_x"):
			close_dungeon_select()
		elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack_z") or event.is_action_pressed(&"ui_accept"):
			confirm_dungeon()
		else:
			handled = false
		if handled:
			get_viewport().set_input_as_handled()
		return
	if _shop != null and _shop.is_open():
		var handled: bool = true
		if event.is_action_pressed(&"up") or event.is_action_pressed(&"down"):
			_shop.move(-1 if event.is_action_pressed(&"up") else 1)
		elif event.is_action_pressed(&"attack_x"):
			_shop.close()
			_close()
		elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"attack_z") or event.is_action_pressed(&"ui_accept"):
			interact()
		else:
			handled = false
		if handled:
			get_viewport().set_input_as_handled()
		return
	if _runner != null and (event.is_action_pressed(&"up") or event.is_action_pressed(&"down")):
		move_choice(-1 if event.is_action_pressed(&"up") else 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact") or (_talking != null and (event.is_action_pressed(&"attack_z") or event.is_action_pressed(&"ui_accept"))):
		interact()
		get_viewport().set_input_as_handled()


func _player_x() -> int:
	var fighters: Array[SimFighter] = driver.world.fighters
	return fighters[0].x if not fighters.is_empty() else 0


func _on_ticked(_tick: int) -> void:
	var x: int = _player_x()
	var npc: NpcData = town.npc_near(x)
	var busy: bool = _talking != null or (_shop != null and _shop.is_open()) or select_open()
	_prompt.visible = not busy and (npc != null or town.at_gate(x))
	if npc != null:
		_prompt.text = "[%s]  Talk to %s" % [KeyLabel.for_action(&"interact"), npc.display_name]
	elif town.at_gate(x):
		_prompt.text = "Dungeon gate"
	if not town.at_gate(x):
		_gate_wait_exit = false
	if town.at_gate(x) and not _gate_used and not _gate_wait_exit and not select_open():
		# Walking into the gate opens the dungeon list.
		open_dungeon_select()


## A failed gate transition re-arms the gate once the player steps off it.
func _on_setup_change_failed(_next: StringName) -> void:
	if _gate_used:
		_gate_used = false
		_gate_wait_exit = true


## True when walking into the gate opens dungeon select (public for tests).
func gate_armed() -> bool:
	return not _gate_used and not _gate_wait_exit


func _build() -> void:
	_npc_root = Node3D.new()
	_npc_root.name = "Npcs"
	add_child(_npc_root)
	for npc: NpcData in town.npcs:
		var body: MeshInstance3D = MeshInstance3D.new()
		body.name = "Npc_%s" % npc.display_name.replace(" ", "_")
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = 0.32
		capsule.height = 1.6
		body.mesh = capsule
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = npc.color
		body.material_override = material
		body.position = Vector3(SimUnits.to_meters(npc.x), SimUnits.to_meters(town.room.floor_y) + 0.8, -0.8)
		_npc_root.add_child(body)
		var label: Label3D = Label3D.new()
		label.name = "Label"
		label.text = "%s\n%s" % [npc.display_name, NpcData.role_name(npc.role)]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 40
		label.outline_size = 10
		label.position = Vector3(0, 1.3, 0)
		body.add_child(label)
	_gate = MeshInstance3D.new()
	_gate.name = "Gate"
	var portal: BoxMesh = BoxMesh.new()
	portal.size = Vector3(1.2, 3.0, 0.2)
	_gate.mesh = portal
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.albedo_color = Color(0.75, 1.0, 0.8, 0.55)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gate.material_override = glow
	_gate.position = Vector3(SimUnits.to_meters(town.gate_x), SimUnits.to_meters(town.room.floor_y) + 1.5, -0.6)
	add_child(_gate)
	_ui = CanvasLayer.new()
	_ui.name = "TownUi"
	_ui.layer = 5
	add_child(_ui)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -300.0
	_prompt.offset_right = 300.0
	_prompt.offset_top = -150.0
	_prompt.offset_bottom = -120.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.visible = false
	_ui.add_child(_prompt)
	_box = PanelContainer.new()
	_box.name = "Dialogue"
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -480.0
	_box.offset_right = 480.0
	_box.offset_top = -260.0
	_box.offset_bottom = -110.0
	_box.visible = false
	_ui.add_child(_box)
	_shop = ShopView.new()
	_shop.closed.connect(_on_shop_closed)
	_ui.add_child(_shop)
	_select = DungeonSelectView.new()
	_ui.add_child(_select)
	var rows: VBoxContainer = VBoxContainer.new()
	_box.add_child(rows)
	_speaker = Label.new()
	_speaker.name = "Speaker"
	_speaker.add_theme_font_size_override("font_size", 22)
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	rows.add_child(_speaker)
	_line = Label.new()
	_line.name = "Line"
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(920, 60)
	_line.add_theme_font_size_override("font_size", 22)
	rows.add_child(_line)
	var hint: Label = Label.new()
	hint.name = "Hint"
	hint.text = "%s / %s  -  next     %s / %s  -  choose" % [KeyLabel.for_action(&"interact"), KeyLabel.for_action(&"attack_z"), KeyLabel.for_action(&"up"), KeyLabel.for_action(&"down")]
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	rows.add_child(hint)
