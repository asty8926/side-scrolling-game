class_name SkillWindow
extends CanvasLayer
## Assign unlocked Special Actives to the four skill keys (A/S/D/C). Opened
## from the pause menu or the skill_menu key (K). Writes the current
## character slot and updates SimSetup.skill_loadout so the next (and
## current) session uses the new assignment.

const LAYER: int = 35
const SLOT_ACTIONS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4"]

@export var driver: SimDriver
@export var character_select: CharacterSelectView

var _root: Control
var _title: Label
var _slot_labels: Array[Label] = []
var _skill_labels: Array[Label] = []
var _hint: Label
var _error: Label
var _focus_col: int = 1
var _slot_index: int = 0
var _skill_index: int = 0
var _level: int = 1
var _slots: Array[StringName] = []
var _path: String = ""
## Tests set this false: set_input_as_handled is invalid outside a real input frame.
var swallow_input: bool = true


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func is_open() -> bool:
	return visible


func open() -> void:
	if is_open():
		return
	if character_select != null and character_select.visible:
		return
	_load_from_save()
	_focus_col = 1
	_slot_index = 0
	_skill_index = 0
	_error.text = ""
	visible = true
	_refresh()
	if driver != null:
		driver.hold_pause(&"skills", true)
		driver.discard_buffered_input()


func close() -> void:
	if not is_open():
		return
	visible = false
	if driver != null:
		driver.hold_pause(&"skills", false)
		driver.discard_buffered_input()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if not event.is_pressed():
		return
	if _is_skill_menu(event):
		if is_open():
			close()
		else:
			open()
		_swallow()
		return
	if not is_open():
		return
	if (InputMap.has_action("pause_menu") and event.is_action("pause_menu")) or event.is_action("ui_cancel"):
		close()
		_swallow()
		return
	if event.is_action("up"):
		_move(-1)
		_swallow()
	elif event.is_action("down"):
		_move(1)
		_swallow()
	elif event.is_action("left"):
		_focus_col = 0
		_refresh()
		_swallow()
	elif event.is_action("right"):
		_focus_col = 1
		_refresh()
		_swallow()
	elif event.is_action("attack_z") or event.is_action("interact") or event.is_action("ui_accept"):
		_assign()
		_swallow()
	elif event.is_action("attack_x"):
		_clear_slot()
		_swallow()


func _is_skill_menu(event: InputEvent) -> bool:
	if event.is_action("skill_menu"):
		return true
	# Physical K even if the action is not on the InputMap yet (older tests).
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		return key.physical_keycode == KEY_K
	return false


func _swallow() -> void:
	if swallow_input:
		get_viewport().set_input_as_handled()


func _move(delta: int) -> void:
	if _focus_col == 0:
		_slot_index = posmod(_slot_index + delta, SkillBook.SLOT_COUNT)
	else:
		_skill_index = posmod(_skill_index + delta, SkillBook.ORDER.size())
	_error.text = ""
	_refresh()


func _assign() -> void:
	if _recording_blocks_edits():
		return
	var id: StringName = SkillBook.ORDER[_skill_index]
	if not SkillBook.is_unlocked(_level, id):
		_error.text = "Unlocks at level %d." % SkillBook.unlock_level(id)
		_refresh()
		return
	if _slots[_slot_index] == id:
		_error.text = ""
		_refresh()
		return
	for i: int in SkillBook.SLOT_COUNT:
		if i != _slot_index and _slots[i] == id:
			_error.text = "Already assigned to another key."
			_refresh()
			return
	if _slot_cooling(_slot_index):
		_error.text = "That key is still cooling down."
		_refresh()
		return
	_slots[_slot_index] = id
	_commit()


func _clear_slot() -> void:
	if _recording_blocks_edits():
		return
	if _slot_cooling(_slot_index):
		_error.text = "That key is still cooling down."
		_refresh()
		return
	_slots[_slot_index] = &""
	_commit()


func _recording_blocks_edits() -> bool:
	if ReplayRecorder.is_active():
		_error.text = "Can't change skills while recording."
		_refresh()
		return true
	return false


## Remaining cooldown ticks on a slot, or 0 when no live fighter is wired.
func _slot_cooling(slot: int) -> bool:
	if driver == null or driver.world == null or driver.world.fighters.is_empty():
		return false
	return driver.world.fighters[0].skill_cooldown(slot) > 0


func _commit() -> void:
	_slots = SkillBook.sanitize(_slots, _level)
	SimSetup.set_skill_loadout(_slots)
	if _path != "":
		var save: SaveGame = SaveGame.load_from(_path)
		save.skill_slots = _slots
		var error: Error = save.save_to(_path)
		if error != OK:
			_error.text = "Could not save the skill slots."
		else:
			_error.text = ""
	else:
		_error.text = ""
	_refresh()


func _load_from_save() -> void:
	_path = ""
	_level = 99
	_slots = SkillBook.default_slots(_level)
	var path: String = CharacterSelectView.chosen_path
	if path == "":
		path = SaveGame.default_path
	if path != "" and FileAccess.file_exists(path):
		var save: SaveGame = SaveGame.load_from(path)
		if save.is_playable():
			_path = path
			_level = save.level
			_slots = SkillBook.effective(save.skill_slots, save.level)
	if ReplayRecorder.is_active():
		# Opening must not change the live loadout a recording is using.
		if SimSetup.skill_loadout.size() == SkillBook.SLOT_COUNT:
			_slots = SimSetup.skill_loadout.duplicate()
		return
	SimSetup.set_skill_loadout(_slots)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420
	panel.offset_top = -280
	panel.offset_right = 420
	panel.offset_bottom = 280
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Label.new()
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 32)
	column.add_child(_title)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	column.add_child(body)
	var slots_col: VBoxContainer = VBoxContainer.new()
	slots_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_col.add_theme_constant_override("separation", 6)
	body.add_child(slots_col)
	var slots_head: Label = Label.new()
	slots_head.text = "Slots"
	slots_head.add_theme_font_size_override("font_size", 22)
	slots_col.add_child(slots_head)
	for i: int in SkillBook.SLOT_COUNT:
		var label: Label = Label.new()
		label.name = "Slot%d" % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		slots_col.add_child(label)
		_slot_labels.append(label)
	var list_col: VBoxContainer = VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 6)
	body.add_child(list_col)
	var list_head: Label = Label.new()
	list_head.text = "Skills"
	list_head.add_theme_font_size_override("font_size", 22)
	list_col.add_child(list_head)
	for i: int in SkillBook.ORDER.size():
		var label: Label = Label.new()
		label.name = "Skill%d" % (i + 1)
		label.add_theme_font_size_override("font_size", 20)
		list_col.add_child(label)
		_skill_labels.append(label)
	_error = Label.new()
	_error.name = "Error"
	_error.add_theme_font_size_override("font_size", 18)
	_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.38))
	column.add_child(_error)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.78, 0.74))
	column.add_child(_hint)


func _refresh() -> void:
	_title.text = "Skills    Lv. %d" % _level
	for i: int in SkillBook.SLOT_COUNT:
		var key: String = KeyLabel.for_action(SLOT_ACTIONS[i]) if InputMap.has_action(SLOT_ACTIONS[i]) else "?"
		var id: StringName = _slots[i] if i < _slots.size() else &""
		var name_text: String = SkillBook.label(id) if id != &"" else "—"
		var mp_text: String = "  %d MP" % SkillBook.mp_cost(id) if id != &"" else ""
		_slot_labels[i].text = "[%s]  %s%s" % [key, name_text, mp_text]
		_paint(_slot_labels[i], _focus_col == 0 and i == _slot_index, false)
	for i: int in SkillBook.ORDER.size():
		var id: StringName = SkillBook.ORDER[i]
		var locked: bool = not SkillBook.is_unlocked(_level, id)
		var text: String = "%s    %d MP" % [SkillBook.label(id), SkillBook.mp_cost(id)]
		if locked:
			text += "    Lv. %d" % SkillBook.unlock_level(id)
		_skill_labels[i].text = text
		_paint(_skill_labels[i], _focus_col == 1 and i == _skill_index, locked)
	var assign: String = KeyLabel.for_action(&"attack_z") if InputMap.has_action(&"attack_z") else "Z"
	var clear: String = KeyLabel.for_action(&"attack_x") if InputMap.has_action(&"attack_x") else "X"
	_hint.text = "%s assign    %s clear    Esc close" % [assign, clear]


func _paint(label: Label, selected: bool, locked: bool) -> void:
	if selected:
		label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	elif locked:
		label.add_theme_color_override("font_color", Color(0.48, 0.50, 0.56))
	else:
		label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
